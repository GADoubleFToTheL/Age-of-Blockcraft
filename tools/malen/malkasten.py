"""Malkasten für eigene Spieltexturen, nur mit numpy und Pillow.

So entsteht ein Bild: Formen als Höhenbild bauen (0 = tief, 1 = hoch), daraus Licht, Kanten und Schatten berechnen,
das Ergebnis über eine Farbtreppe einfärben (dunkel kühl, hell warm), zum Schluss einzelne Formen von Hand darüber.
Alles läuft am Rand um: jedes Bild passt nahtlos an sich selbst. Fassungen desselben Bildes passen auch aneinander, wenn alles,
was den Rand berührt, aus derselben Zufallszahl kommt (points(), blend_inside(), Canvas.stamps()).
Doppelblatt (wide=2): Im Spiel stehen gerade und ungerade Fassungen wie auf einem Schachbrett. Darum lassen sich zwei Blöcke nebeneinander malen,
jede Blockreihe rückt um einen Block weiter. So gibt es zwei Randsätze, und Ränder und Ecken wiederholen sich erst nach zwei Blöcken.
Felder sind numpy-Felder (N, N) mit Werten um 0..1, y zeigt nach unten. Licht kommt von links oben.
"""
import copy
import numpy as np
from PIL import Image, ImageDraw

N = 512  # Arbeitsgröße, gespeichert wird mit SIZE
SIZE = 256
_y, _x = np.mgrid[0:N, 0:N] / N


def rng(seed):
    return np.random.default_rng(seed)


# --- Filter -----------------------------------------------------------------------------------------------------------

def blur(a, radius):
    """Weichzeichnen mit Umlauf, radius in Bruchteilen des Bildes (0.01 = 1 %)."""
    f = np.fft.fftfreq(a.shape[0])[:, None] ** 2 + np.fft.rfftfreq(a.shape[1])[None, :] ** 2
    kernel = np.exp(-2 * (np.pi * radius * N) ** 2 * f)
    if a.ndim == 3:
        return np.stack([blur(a[..., i], radius) for i in range(a.shape[2])], -1)
    return np.fft.irfft2(np.fft.rfft2(a) * kernel, s=a.shape)


def sample(a, x, y):
    """Werte an den Stellen x, y (0..1, läuft um), weich zwischen den Bildpunkten."""
    x = (x % 1.0) * N; y = (y % 1.0) * N
    x0 = np.floor(x).astype(int); y0 = np.floor(y).astype(int)
    fx = x - x0; fy = y - y0
    x0 %= N; y0 %= N; x1 = (x0 + 1) % N; y1 = (y0 + 1) % N
    if a.ndim == 3:
        fx = fx[..., None]; fy = fy[..., None]
    return (a[y0, x0] * (1 - fx) + a[y0, x1] * fx) * (1 - fy) + (a[y1, x0] * (1 - fx) + a[y1, x1] * fx) * fy


def warp(a, dx, dy):
    """Verzerren: dx, dy sind Felder in Bruchteilen des Bildes."""
    return sample(a, _x + dx, _y + dy)


def slope(a):
    """Gefälle (nach rechts, nach unten), mal Bildbreite."""
    return (np.roll(a, -1, 1) - np.roll(a, 1, 1)) * N / 2, (np.roll(a, -1, 0) - np.roll(a, 1, 0)) * N / 2


def slope_blur(a, by, strength=0.01, steps=12, mode="min"):
    """Entlang des Gefälles von by verschmieren. mode "min" meißelt Kanten aus (Fels), "mean" verwischt wie ein Pinsel."""
    dx, dy = slope(by)
    out = a.copy()
    x, y = _x.copy(), _y.copy()
    total = a.copy()
    for _ in range(steps):
        x = x + sample(dx, x, y) * strength / steps
        y = y + sample(dy, x, y) * strength / steps
        s = sample(a, x, y)
        if mode == "min": out = np.minimum(out, s)
        elif mode == "max": out = np.maximum(out, s)
        total += s
    return total / (steps + 1) if mode == "mean" else out


def levels(a, low=None, high=None):
    """Auf 0..1 strecken (ohne Angaben: vom kleinsten zum größten Wert)."""
    low = a.min() if low is None else low
    high = a.max() if high is None else high
    return np.clip((a - low) / (high - low + 1e-9), 0, 1)


def smooth(a, low, high):
    t = levels(a, low, high)
    return t * t * (3 - 2 * t)


# --- Muster -----------------------------------------------------------------------------------------------------------

def noise(cells, seed, octaves=3, gain=0.5, stretch=(1, 1)):
    """Weiches Rauschen um 0.5, cells = Flecken über die Bildbreite. stretch=(1, 6): sechsmal feiner in y als in x."""
    out = np.zeros((N, N)); amp = 1.0; total = 0.0
    for o in range(octaves):
        cx, cy = max(1, int(cells * stretch[0] * 2 ** o)), max(1, int(cells * stretch[1] * 2 ** o))
        angle = rng([seed, o]).random((cy, cx)) * 2 * np.pi
        gx, gy = np.cos(angle), np.sin(angle)
        x, y = _x * cx, _y * cy
        x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
        fx, fy = x - x0, y - y0
        ux, uy = fx ** 3 * (fx * (fx * 6 - 15) + 10), fy ** 3 * (fy * (fy * 6 - 15) + 10)
        def corner(ix, iy):
            a, b = (y0 + iy) % cy, (x0 + ix) % cx
            return gx[a, b] * (fx - ix) + gy[a, b] * (fy - iy)
        top = corner(0, 0) * (1 - ux) + corner(1, 0) * ux
        low = corner(0, 1) * (1 - ux) + corner(1, 1) * ux
        out += amp * (top * (1 - uy) + low * uy); total += amp; amp *= gain
    return np.clip(0.5 + out / total * 0.75, 0, 1)


def inside(margin=0.12):
    """1 in der Bildmitte, 0 am Rand: Maske für alles, was nur in einer Fassung vorkommt."""
    d = np.minimum(np.minimum(_x, 1 - _x), np.minimum(_y, 1 - _y))
    return smooth(d, 0.0, margin)


def blend_inside(common, own, margin=0.12):
    """Am Rand das gemeinsame Feld, innen das eigene der Fassung."""
    m = inside(margin)
    return common * (1 - m) + own * m


def points(count, seed, variant=0, margin=0.14, spread=1.0):
    """Gleichmäßig gestreute Punkte (count, 2) in 0..1. Punkte näher als margin am Rand sind in allen Fassungen gleich."""
    def scatter(r, start, wanted, allowed):
        placed = list(start); gap = 0.85 * spread / np.sqrt(count)
        tries = 0
        while len(placed) < wanted and gap > 1e-4:
            p = r.random(2); tries += 1
            if tries % 400 == 0: gap *= 0.93
            if not allowed(p): continue
            if placed:
                d = np.abs(np.array(placed) - p); d = np.minimum(d, 1 - d)
                if (d ** 2).sum(1).min() < gap ** 2: continue
            placed.append(p)
        return placed
    base = scatter(rng([seed, 0]), [], count, lambda p: True)
    if variant == 0: return np.array(base)
    edge = [p for p in base if min(p[0], p[1], 1 - p[0], 1 - p[1]) < margin]
    return np.array(scatter(rng([seed, variant]), edge, count, lambda p: min(p[0], p[1], 1 - p[0], 1 - p[1]) >= margin))


def cells(pts, stretch=(1.0, 1.0), dx=0.0, dy=0.0):
    """Felder um Punkte: (Abstand zum nächsten Punkt, Abstand zur Grenze des Feldes, Nummer des Feldes). Umlaufend.
    stretch > 1 in x: Felder schmaler in x. dx, dy verzerren die Grenzen (Felder in Bruchteilen des Bildes)."""
    best = np.full((N, N), 9.0); second = np.full((N, N), 9.0); index = np.zeros((N, N), int)
    x, y = _x + dx, _y + dy
    for i, p in enumerate(pts):
        ax = np.abs(x - p[0]) % 1.0; ax = np.minimum(ax, 1 - ax) * stretch[0]
        ay = np.abs(y - p[1]) % 1.0; ay = np.minimum(ay, 1 - ay) * stretch[1]
        d = np.sqrt(ax * ax + ay * ay)
        closer = d < best
        second = np.where(closer, best, np.minimum(second, d))
        index = np.where(closer, i, index)
        best = np.where(closer, d, best)
    return best, second - best, index


def per_cell(index, values):
    """Ein Wert je Feld, z. B. eigene Helligkeit oder Neigung."""
    return np.asarray(values)[index]


def offset(pts, index):
    """Lage jedes Bildpunkts zu seinem Feldmittelpunkt (x, y), umlaufend: für schräge Flächen je Feld."""
    ox = (_x - pts[index, 0] + 0.5) % 1.0 - 0.5
    oy = (_y - pts[index, 1] + 0.5) % 1.0 - 0.5
    return ox, oy


# --- Licht aus Höhen --------------------------------------------------------------------------------------------------

def light(height, strength=1.0, angle=135.0, elevation=45.0):
    """Gemaltes Licht 0..1 auf einem Höhenbild, 0.5 = ebene Fläche. angle 135 = von links oben."""
    dx, dy = slope(height * 0.06 * strength)
    a, e = np.radians(angle), np.radians(elevation)
    lx, ly, lz = np.cos(a) * np.cos(e), -np.sin(a) * np.cos(e), np.sin(e)
    n = np.sqrt(dx * dx + dy * dy + 1)
    return np.clip(0.5 + ((-dx * lx - dy * ly + lz) / n - lz) * 0.7, 0, 1)


def hollows(height, radius=0.03):
    """Vertiefungen: 0 offen, 1 tief in einer Ritze (gemalter Umgebungsschatten)."""
    return levels(blur(height, radius) - height, 0.0, 0.35)


def edges(height, radius=0.006):
    """Obere Kanten: 0 Fläche, 1 scharfe Kante (dort sitzt das Glanzlicht)."""
    return levels(height - blur(height, radius), 0.0, 0.08)


def relief(height, strength=1.0, rough=1.0):
    """Relief-Bild für das Spiel: rot und grün = Neigung, blau = Rauheit (Zahl oder Feld)."""
    dx, dy = slope(blur(height, 0.0015) * 0.06 * strength)
    n = np.sqrt(dx * dx + dy * dy + 1)
    return np.stack([0.5 - dx / n / 2, 0.5 + dy / n / 2, np.broadcast_to(np.asarray(rough, float), dx.shape)], -1)


# --- Farbe ------------------------------------------------------------------------------------------------------------

_M1 = np.array([[0.4122214708, 0.5363325363, 0.0514459929], [0.2119034982, 0.6806995451, 0.1073969566], [0.0883024619, 0.2817188376, 0.6299787005]])
_M2 = np.array([[0.2104542553, 0.7936177850, -0.0040720468], [1.9779984951, -2.4285922050, 0.4505937099], [0.0259040371, 0.7827717662, -0.8086757660]])


def to_linear(c):
    c = np.asarray(c, float); return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def to_srgb(c):
    c = np.clip(c, 0, 1); return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def oklab(rgb):
    return np.cbrt(to_linear(rgb) @ _M1.T) @ _M2.T


def from_oklab(lab):
    return to_srgb((lab @ np.linalg.inv(_M2).T) ** 3 @ np.linalg.inv(_M1).T)


def rgb(text):
    text = text.lstrip("#"); return np.array([int(text[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def ramp(value, colours, stops=None):
    """Farbtreppe: value 0..1 wird zu Farben (N, N, 3). colours von dunkel nach hell als "#rrggbb", gemischt in OKLab."""
    labs = np.array([oklab(rgb(c)) for c in colours])
    stops = np.linspace(0, 1, len(colours)) if stops is None else np.asarray(stops, float)
    v = np.clip(value, 0, 1)
    return from_oklab(np.stack([np.interp(v, stops, labs[:, i]) for i in range(3)], -1))


def mix(a, b, mask):
    """Zwei Farbbilder (oder Farbe "#rrggbb") über eine Maske mischen, in OKLab."""
    a = np.broadcast_to(rgb(a), (N, N, 3)) if isinstance(a, str) else a
    b = np.broadcast_to(rgb(b), (N, N, 3)) if isinstance(b, str) else b
    m = np.broadcast_to(np.asarray(mask, float), (N, N))[..., None]
    return from_oklab(oklab(a) * (1 - m) + oklab(b) * m)


def shift(image, lightness=0.0, warmth=0.0, chroma=1.0):
    """Farbbild verschieben: Helligkeit (-1..1), Wärme (+ gelblicher, - bläulicher), Buntheit (1 = gleich). Zahlen oder Felder."""
    lab = oklab(image)
    l, w, c = (np.broadcast_to(np.asarray(v, float), (N, N)) for v in (lightness, warmth, chroma))
    return from_oklab(np.stack([np.clip(lab[..., 0] + l, 0, 1), lab[..., 1] * c + w * 0.2, lab[..., 2] * c + w], -1))


# --- Formen von Hand --------------------------------------------------------------------------------------------------

class Canvas:
    """Leinwand für einzelne gemalte Formen (Halme, Blätter, Kiesel). Alles läuft am Rand um. Koordinaten 0..1.
    Drei Ebenen: colour (Farbe), height (Höhe 0..1) und mask (wo etwas gemalt ist). Später Gemaltes liegt oben."""
    SCALE = 2  # intern doppelt so groß, damit Kanten glatt werden

    def __init__(self):
        self.n = N * self.SCALE
        self._c = Image.new("RGB", (self.n, self.n)); self._h = Image.new("F", (self.n, self.n)); self._m = Image.new("L", (self.n, self.n))
        self._draw = [ImageDraw.Draw(i) for i in (self._c, self._h, self._m)]

    def shape(self, pts, colour, height=1.0):
        """Gefülltes Vieleck. pts: Liste (x, y), colour: "#rrggbb" oder (r, g, b) 0..1."""
        pts = np.asarray(pts, float) * self.n
        c = rgb(colour) if isinstance(colour, str) else np.asarray(colour)
        c = tuple(int(round(v * 255)) for v in np.clip(c, 0, 1))
        low, high = pts.min(0), pts.max(0)
        for ox in (-self.n, 0, self.n):
            for oy in (-self.n, 0, self.n):
                if high[0] + ox < 0 or low[0] + ox > self.n or high[1] + oy < 0 or low[1] + oy > self.n: continue
                moved = [(float(p[0] + ox), float(p[1] + oy)) for p in pts]
                for draw, value in zip(self._draw, (c, float(height), 255)): draw.polygon(moved, fill=value)

    def blade(self, x, y, length, width, angle, colours, bend=0.0, height=1.0, parts=5):
        """Halm oder Pinselstrich: am Fuß (x, y) breit, zur Spitze dünn. angle in Grad (90 = nach oben), bend krümmt.
        colours: Farben vom Fuß zur Spitze, dazwischen gemischt."""
        labs = np.array([oklab(rgb(c) if isinstance(c, str) else np.asarray(c, float)) for c in colours])
        t = np.linspace(0, 1, parts + 1); a = np.radians(angle + bend * t)
        step = length / parts
        px = x + np.concatenate([[0], np.cumsum(np.cos(a[:-1]) * step)]); py = y - np.concatenate([[0], np.cumsum(np.sin(a[:-1]) * step)])
        w = width / 2 * (1 - t ** 1.6)
        left = np.stack([px - np.sin(a) * w, py - np.cos(a) * w], 1); right = np.stack([px + np.sin(a) * w, py + np.cos(a) * w], 1)
        for i in range(parts):
            m = (i + 0.5) / parts * (len(labs) - 1); k = min(int(m), len(labs) - 2)
            lab = labs[k] * (1 - (m - k)) + labs[k + 1] * (m - k) if len(labs) > 1 else labs[0]
            self.shape([left[i], left[i + 1], right[i + 1], right[i]], from_oklab(lab), height * (0.4 + 0.6 * (i + 1) / parts))

    def blob(self, x, y, rx, ry, angle, colour, height=1.0, rough=0.15, seed=0, corners=12):
        """Unregelmäßiger Fleck (Kiesel, Blatt, Klumpen)."""
        r = rng(seed); t = np.linspace(0, 2 * np.pi, corners, endpoint=False)
        k = 1 + (r.random(corners) - 0.5) * 2 * rough
        a = np.radians(angle); ex, ey = np.cos(t) * rx * k, np.sin(t) * ry * k
        self.shape(np.stack([x + ex * np.cos(a) - ey * np.sin(a), y + ex * np.sin(a) + ey * np.cos(a)], 1), colour, height)

    def _down(self, image):
        return np.asarray(image.resize((N, N), Image.BOX), float)

    @property
    def colour(self): return self._down(self._c) / 255

    @property
    def height(self): return self._down(self._h)

    @property
    def mask(self): return self._down(self._m) / 255


# --- Speichern --------------------------------------------------------------------------------------------------------

def _tile(image):
    image = np.clip(image, 0, 1)
    k = N // SIZE
    small = image.reshape(SIZE, k, SIZE, k, -1).mean((1, 3))
    return Image.fromarray((small * 255 + 0.5).astype(np.uint8))


def save(path, tiles):
    """Fassungen untereinander in eine Datei: tiles = Liste von Farbbildern (oder Reliefs) (N, N, 3)."""
    sheet = Image.new("RGB", (SIZE, SIZE * len(tiles)))
    for i, t in enumerate(tiles): sheet.paste(_tile(t), (0, i * SIZE))
    sheet.save(path, optimize=True)


# --- Zeichnen mit Abstandsfeldern (Stil Illustration) -----------------------------------------------------------------
# Jede Form ist eine Funktion f(u, v) -> Abstand zum Umriss (negativ = innen, in Bruchteilen des Blocks), u nach rechts,
# v nach unten. Aus diesem einen Feld entstehen Fläche, Tuschelinie, Schattenseite, Lichtkante und Schlagschatten.

SUN = np.array([-0.62, -0.78])  # dorthin zeigt eine Kante, die Licht bekommt (links oben)


def cover(d, soft=1.0):
    """Deckung 0..1 einer Fläche aus ihrem Abstandsfeld, am Rand über etwa einen Bildpunkt weich."""
    return np.clip(0.5 - d * N / soft, 0, 1)


def step(t, a, b):
    """Weicher Übergang 0..1 zwischen a und b (auch für kleine Ausschnitte und einzelne Zahlen)."""
    t = np.clip((t - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def spindle(length, width, bend=0.0, belly=0.35, root=0.4, tip=1.6):
    """Halm oder Blatt: Fuß bei (0, 0), Spitze bei (length, 0), am breitesten bei belly, bend biegt die Mitte zur Seite."""
    def form(a, b):
        t = np.clip(a / length, 0, 1)
        k = np.where(t < belly, root + (1 - root) * np.sin(np.pi / 2 * np.minimum(t / belly, 1)), 1 - np.maximum((t - belly) / (1 - belly), 0) ** tip)
        side = (np.abs(b - bend * length * t * t) - width / 2 * k) / np.sqrt(1 + (2 * bend * t) ** 2)
        return np.where(a > length, np.hypot(a - length, b - bend * length), np.where(a < 0, np.hypot(a, b) - width / 2 * root, side))
    return form


def turned(form, angle, x=0.0, y=0.0):
    """Form drehen (Grad, 0 = nach rechts, 90 = nach oben) und verschieben."""
    c, s = np.cos(np.radians(angle)), np.sin(np.radians(angle))
    return lambda u, v: form((u - x) * c - (v - y) * s, (u - x) * s + (v - y) * c)


def polygon(pts, r=0.0):
    """Vieleck mit runden Ecken (r). pts: (x, y) der Reihe nach."""
    pts = np.asarray(pts, float)
    def form(u, v):
        shape = np.broadcast_shapes(np.shape(u), np.shape(v)); best = np.full(shape, 9.0); inside_ = np.zeros(shape, bool)
        for (ax, ay), (bx, by) in zip(pts, np.roll(pts, 1, 0)):
            ex, ey = bx - ax, by - ay; wx, wy = u - ax, v - ay
            k = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey + 1e-12), 0, 1)
            best = np.minimum(best, (wx - ex * k) ** 2 + (wy - ey * k) ** 2)
            inside_ ^= ((v >= ay) != (v >= by)) & ((ex * wy > ey * wx) == (ey > 0))
        return np.where(inside_, -1, 1) * np.sqrt(best) - r
    return form


def dab(length, width, seed):
    """Ein Strich mit dem flachen Pinsel, Mitte bei (0, 0), Länge entlang a: gerade Seiten, beide Enden fransen aus."""
    k = 6; hair = rng(seed).normal(size=(2, k)) * length * 0.07
    def form(a, b):
        t = np.clip((b / width + 0.5) * (k - 1), 0, k - 1.001); i = t.astype(int); f = t - i; f = f * f * (3 - 2 * f)
        end = np.where(a > 0, hair[0][i] * (1 - f) + hair[0][i + 1] * f, hair[1][i] * (1 - f) + hair[1][i + 1] * f)
        return np.maximum(np.abs(b) - width / 2, np.abs(a) - length / 2 - end)
    return form


def lump(rx, ry, seed, rough=0.12, waves=5):
    """Runder, leicht unregelmäßiger Fleck (Kiesel, Klumpen)."""
    r = rng(seed); k = np.arange(2, 2 + waves); amp = r.normal(size=waves) * rough / k ** 0.7; phase = r.random(waves) * 2 * np.pi
    def form(u, v):
        a, b = u / rx, v / ry; t = np.arctan2(b, a); q = np.hypot(a, b)
        edge = 1 + sum(amp[i] * np.cos(k[i] * t + phase[i]) for i in range(waves))
        return (q - edge) * np.where(q > 1e-6, np.hypot(u, v) / np.maximum(q, 1e-6), min(rx, ry))
    return form


class Sheet:
    """Zeichenblatt: Farbe (OKLab), Höhe, Rauheit und Rang (wer oben liegt). Alles läuft am Rand um.
    wobble: so stark zittern alle Linien (Bruchteile des Blocks), für alle Fassungen gleich. wide=2: Doppelblatt, siehe oben.
    mark: wo piece() schon etwas hingemalt hat."""
    def __init__(self, ground, wobble=0.004, seed=1, rough=1.0, wide=1):
        size = (N, N * wide); self.wide = wide; self.frame = None
        self.lab = np.broadcast_to(oklab(rgb(ground)) if isinstance(ground, str) else ground, (*size, 3)).copy()
        self.height = np.zeros(size); self.mark = np.zeros(size); self.rough = np.full(size, float(rough)); self.rank = np.full(size, -9.0)
        self.wx, self.wy, self.pen = (np.tile(a, (1, wide)) for a in (*((noise(7, seed * 10 + i, 2) - 0.5) * 4 * wobble for i in (1, 2)), levels(noise(9, seed * 10 + 3, 2), 0.25, 0.75)))  # pen: Druck der Feder 0..1, Linien schwellen an und ab
        self.round = True  # False: oben und unten nicht umlaufen (Grasnarbe)

    def window(self, x, y, rx, ry=None):
        """Ausschnitt um (x, y), rx und ry weit: Feld-Nummern und Lage jedes Bildpunkts zu (x, y)."""
        rx, ry = (min(int(np.ceil(q * N)) + 3, N // 2 - 1) for q in (rx, ry or rx)); cx, cy = int(np.floor(x * N)), int(np.floor(y * N))
        ix, iy = np.arange(cx - rx, cx + rx + 1), np.arange(cy - ry, cy + ry + 1)
        if not self.round: iy = iy[(iy >= 0) & (iy < N)]
        at = tuple(np.broadcast_arrays(iy[:, None] % N, (ix[None, :] + iy[:, None] // N * N) % (N * self.wide)))
        return at, ix[None, :] / N - x + self.wx[at], iy[:, None] / N - y + self.wy[at]

    def lay(self, at, alpha, colour=None, height=None, rough=None, rank=None):
        """Farbe, Höhe, Rauheit mit Deckung alpha auftragen. rank: nur dort, wo nichts Höheres liegt."""
        if rank is not None:
            alpha = alpha * (rank >= self.rank[at]); self.rank[at] = np.where(alpha > 0.5, rank, self.rank[at])
        if colour is not None:
            c = self.lab[at]; self.lab[at] = c + (colour - c) * alpha[..., None]
        if height is not None: h = self.height[at]; self.height[at] = h + (height - h) * alpha
        if rough is not None: h = self.rough[at]; self.rough[at] = h + (rough - h) * alpha

    def ton(self, maske, um, bei=np.s_[:, :]):
        """Farbe unter der Maske um einen OKLab-Schritt verschieben."""
        self.lab[bei] += maske[..., None] * np.asarray(um, float)

    def piece(self, at, d, fill, ink=None, line=(0.0015, 0.005), broken=0.0, shade=None, light=None, cast=None, alpha=1.0, rank=None):
        """Eine Form tuschen. d: ihr Abstandsfeld im Ausschnitt at, fill: Farbe (OKLab) der Fläche.
        line = (Strich ringsum, dazu auf der Schattenseite), broken 0..1: so viel der Linie bleibt offen.
        shade, light, cast = (Farbe, Breite, Deckung): Band innen rechts unten, Band innen links oben, Schlagschatten außen rechts unten.
        Ergebnis: (Deckung der Fläche, Ausrichtung zum Licht -1..1)."""
        gy, gx = np.gradient(d); size = np.hypot(gx, gy) + 1e-9; sun = (gx * SUN[0] + gy * SUN[1]) / size
        dark, lit = np.clip(-sun, 0, 1), np.clip(sun, 0, 1); pen = self.pen[at]; body = cover(d) * alpha; under = None if rank is None else rank - 0.05
        if cast is not None: self.lay(at, cover(d - cast[1] * dark, 3) * cast[2] * alpha, cast[0], rank=under)
        if ink is not None: self.lay(at, cover(d - line[0] - line[1] * dark * (0.4 + 0.9 * pen)) * alpha * (step(pen + dark * 0.5, broken - 0.15, broken + 0.05) if broken else 1), ink, rank=under)
        self.lay(at, body, fill, rank=rank); self.mark[at] = np.maximum(self.mark[at], body)
        if shade is not None: self.lay(at, body * cover(-d - shade[1] * dark) * shade[2], shade[0], rank=rank)
        if light is not None: self.lay(at, body * cover(-d - light[1] * lit * (0.55 + 0.7 * pen)) * step(pen + lit * 0.3, 0.35, 0.5) * light[2], light[0], rank=rank)
        return body, sun

    @property
    def image(self): return from_oklab(self.lab)

    def halves(self):
        """Doppelblatt in gerade und ungerade Fassung zerlegen. frame: ihre Höhen samt RIM Punkten der Nachbarn, die im Spiel daneben stehen."""
        if self.wide == 1: return [self]
        out = []; four = _four(self.height)
        for k in range(2):
            s = copy.copy(self); s.wide = 1; s.frame = four.take(range(-RIM, N + RIM), 0, mode="wrap").take(range(k * N - RIM, (k + 1) * N + RIM), 1, mode="wrap")
            for name in ("lab", "height", "mark", "rough", "rank", "wx", "wy", "pen"): setattr(s, name, getattr(self, name)[:, k * N:(k + 1) * N].copy())
            out.append(s)
        return out

    def bumps(self, strength=1.0, rough=1.0):
        """Relief-Bild. Hat das Blatt einen Rahmen, zählt am Rand die Höhe des Nachbarn statt der gegenüberliegenden Seite."""
        if self.frame is None: return relief(self.height, strength, rough)
        full = self.frame.copy(); full[RIM:-RIM, RIM:-RIM] = self.height; out = relief(full, strength)[RIM:-RIM, RIM:-RIM]; out[..., 2] = rough; return out


RIM = 8


def _four(a):
    """Doppelblatt zu dem Feld aus vier Blöcken ergänzen, das in beide Richtungen umläuft."""
    return np.concatenate([a, np.roll(a, N, 1)])


def apart(dx, dy, wide=1):
    """Kürzester Weg zwischen zwei Stellen, über die Ränder hinweg."""
    rows = np.round(dy); return (dx - rows + wide / 2) % wide - wide / 2, dy - rows


def tone(colour, lightness=0.0, chroma=1.0, hue=0.0):
    """Farbton verschieben: Helligkeit dazu, Buntheit mal, Farbwinkel (Grad) dazu. Ergebnis in OKLab."""
    l, a, b = oklab(rgb(colour)) if isinstance(colour, str) else colour
    c, h = np.hypot(a, b) * chroma, np.arctan2(b, a) + np.radians(hue)
    return np.array([l + lightness, c * np.cos(h), c * np.sin(h)])


def scatter(sizes, seed, variant=0, gap=1.0, rim=0, reach=1.0, tries=1500, edge=0.01, wide=1, most=99, where=None):
    """Kreise streuen, erst große, dann kleine: Liste (x, y, Radius, eigene Zufallszahl, Größenklasse, am Rand).
    sizes: Liste (Anzahl, Radius), gap < 1: sie dürfen sich überdecken. Kreise, die den Rand berühren, sind in allen Fassungen
    gleich, innen ist jede Fassung anders. Größenklassen unter rim berühren den Rand nie: Auffälliges wiederholt sich so nicht.
    reach: so weit reicht die Form wirklich, wichtig für den Rand: Vielfaches des Radius, (waagerecht, senkrecht) oder eine Funktion
    (Radius, Zufallszahl) -> links, oben, rechts, unten. Je genauer, desto weniger ist in allen Fassungen gleich.
    wide=2: für ein Doppelblatt, Anzahl weiter je Block. most: höchstens so viele je Block und Größe liegen auf dem Rand, die übrigen sind frei.
    where(x, y, innen): Wahrscheinlichkeit einer Stelle, für Nester. Mit innen=False gilt sie für den Rand und muss in allen Fassungen gleich sein."""
    def crosses(x, y, q, own):
        rx, ry = reach if isinstance(reach, tuple) else (reach, reach); left, top, right, bottom = reach(q, own) if callable(reach) else (q * rx, q * ry, q * rx, q * ry)
        return x % 1 < left + edge or y < top + edge or 1 - x % 1 < right + edge or 1 - y < bottom + edge
    def fill(r, placed, inside_only):
        for size, (count, radius) in enumerate(sizes):
            have = sum(1 for p in placed if p[4] == size)
            for _ in range(tries):
                if have >= count * wide: break
                x, y = r.random(2) * (wide, 1); own = int(r.integers(1 << 30)); q = radius * (0.85 + 0.3 * r.random())
                if where and r.random() > where(x, y, inside_only): continue
                at_rim = crosses(x, y, q, own)
                if (inside_only or size < rim) and at_rim: continue
                if any(np.hypot(*apart(x - p[0], y - p[1], wide)) < gap * (q + p[2]) for p in placed): continue
                placed.append((x, y, q, own, size, at_rim)); have += 1
        return placed
    common = [p for p in fill(rng([seed, 0]), [], False) if p[5]]
    return fill(rng([seed, 1, variant]), [p for size in range(len(sizes)) for p in [p for p in common if p[4] == size][:most * wide]], True)


def pave(sizes, outline, seed, variant=0, tries=60, wide=1, corners=()):
    """Fläche lückenlos mit Formen belegen, große zuerst, jede dorthin, wo noch am meisten frei ist.
    sizes: Liste (Anzahl, Radius, darf über den Rand), outline(Radius, Zufallszahl) -> Ecken um (0, 0).
    Was den Rand berührt, ist in allen Fassungen gleich. Ergebnis: Liste (x, y, Radius, Zufallszahl, Größenklasse, am Rand).
    wide=2: für ein Doppelblatt, Anzahl weiter je Block. corners: solche Einträge liegen schon, in allen Fassungen."""
    k = 64; gy, gx = np.mgrid[0:k, 0:k * wide] / k + 0.5 / k
    def stamp(pts, x, y):
        u, v = apart(gx - x, gy - y, wide); hit = np.zeros((k, k * wide), bool)
        for (ax, ay), (bx, by) in zip(pts, np.roll(pts, 1, 0)): hit ^= ((v >= ay) != (v >= by)) & (u < (bx - ax) * (v - ay) / (by - ay + 1e-12) + ax)
        return hit
    def fill(r, placed, inside_only):
        free = np.ones((k, k * wide), bool)
        for p in placed: free &= ~stamp(outline(p[2], p[3]), p[0], p[1])
        for size, (count, radius, may_cross) in enumerate(sizes):
            for _ in range(count * wide - sum(p[4] == size for p in placed)):
                best = None
                for _ in range(tries):
                    x, y = r.random(2) * (wide, 1); own = int(r.integers(1 << 30)); q = radius * (0.85 + 0.3 * r.random()); pts = outline(q, own)
                    low, high = pts.min(0) - 0.02, pts.max(0) + 0.036; cross = x % 1 + low[0] < 0 or y + low[1] < 0 or x % 1 + high[0] > 1 or y + high[1] > 1  # rechts unten mehr Platz: dort liegt der Schatten
                    if cross and (inside_only or not may_cross): continue
                    hit = stamp(pts, x, y); score = (hit & free).sum() - 0.35 * (hit & ~free).sum()
                    if best is None or score > best[0]: best = (score, (x, y, q, own, size, cross), hit)
                if best: placed.append(best[1]); free &= ~best[2]
        return placed
    return fill(rng([seed, 1, variant]), [p for p in fill(rng([seed, 0]), list(corners), False) if p[5]], True)


def balance(items, seed, tones, reach=0.32, wide=1):
    """Jeder Form eine Farbstufe geben (0..tones-1): alle Stufen gleich oft, Nachbarn möglichst verschieden."""
    r = rng(seed); marks = []; stage = np.linspace(-1, 1, tones); used = np.zeros(tones)
    for i, p in enumerate(items):
        clash = np.zeros(tones)
        for q, m in zip(items[:i], marks):
            d = np.hypot(*apart(p[0] - q[0], p[1] - q[1], wide))
            clash += max(0.0, 1 - d / reach) * np.maximum(0, 1 - np.abs(stage - stage[m]))
        marks.append(int((clash + used * tones / (i + 1) * 0.6 + r.random(tones) * 0.5).argmin())); used[marks[-1]] += 1
    return marks


def flatten(sheets, radius=0.07, rows=False):
    """Gegen sichtbare Wiederholung: Was alle Fassungen gemeinsam an weichen Flecken haben, wird abgezogen (überall gleich, bleibt nahtlos).
    rows: dazu wird jede Zeile und Spalte gleich hell. Das Auge sammelt entlang gerader Linien und sieht sonst ein Gitter oder Bretter.
    Doppelblätter kommen als einzelne Fassungen zurück, gerade und ungerade im Wechsel und gleich hell (sonst sähe man das Schachbrett)."""
    common = sum(s.lab for s in sheets) / len(sheets); common = blur(common if sheets[0].wide == 1 else _four(common), radius)[:N]; common -= common.mean((0, 1))
    for s in sheets: s.lab -= common
    sheets = [half for s in sheets for half in s.halves()]
    if rows:
        light = blur(sum(s.lab[..., 0] for s in sheets) / len(sheets), 0.010); light = light.mean(0) + light.mean(1)[:, None] - 2 * light.mean()
        for s in sheets: s.lab[..., 0] -= light
    return sheets


def calm(sheets, limit):
    """Staucht, was in einer Fassung als Ganzes heller oder dunkler ist als der Rest: Solche Formen zählt man von weitem. Der Blockrand bleibt, wie er ist."""
    middle = np.mean([s.lab[..., 0].mean() for s in sheets])
    for s in sheets: soft = blur(s.lab[..., 0], 0.055) - middle; s.lab[..., 0] += (limit * np.tanh(soft / limit) - soft) * inside(0.12)
    return sheets


def grid(images):
    """Prüfzahl: So stark steht das Blockgitter in einer Wand aus gemischten Fassungen. Unter 0.004 sieht man es nicht mehr."""
    return float(blur(sum(oklab(i)[..., 0] for i in images) / len(images), 0.05).std())
