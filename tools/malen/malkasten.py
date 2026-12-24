"""Malkasten für eigene Spieltexturen, nur mit numpy und Pillow.

So entsteht ein Bild: Formen als Höhenbild bauen (0 = tief, 1 = hoch), daraus Licht, Kanten und Schatten berechnen,
das Ergebnis über eine Farbtreppe einfärben (dunkel kühl, hell warm), zum Schluss einzelne Formen von Hand darüber.
Alles läuft am Rand um: jedes Bild passt nahtlos an sich selbst. Fassungen desselben Bildes passen auch aneinander, wenn alles,
was den Rand berührt, aus derselben Zufallszahl kommt (points(), blend_inside(), Canvas.stamps()).
Felder sind numpy-Felder (N, N) mit Werten um 0..1, y zeigt nach unten. Licht kommt von links oben.
"""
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
    f = np.fft.fftfreq(N)[:, None] ** 2 + np.fft.rfftfreq(N)[None, :] ** 2
    kernel = np.exp(-2 * (np.pi * radius * N) ** 2 * f)
    if a.ndim == 3:
        return np.stack([blur(a[..., i], radius) for i in range(a.shape[2])], -1)
    return np.fft.irfft2(np.fft.rfft2(a) * kernel, s=(N, N))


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
    return np.stack([0.5 - dx / n / 2, 0.5 + dy / n / 2, np.broadcast_to(np.asarray(rough, float), (N, N))], -1)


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


def cube_icon(path, top, side, size=128):
    """Block als kleiner Würfel für das Inventar. top, side: Pillow-Bilder (quadratisch), z. B. die erste Fassung aus assets/blocks/."""
    k = 8; n = size * k  # erst groß zeichnen, dann verkleinern: glatte Kanten
    cx, left, right = n / 2, n * 0.09, n * 0.91
    peak, shoulder, middle = n * 0.05, n * 0.275, n * 0.50; drop = n * 0.45
    faces = [  # Ecke oben links im Bild, Ende der oberen Kante, Ende der linken Kante, Helligkeit
        (top, (cx, peak), (right, shoulder), (left, shoulder), 1.08),
        (side, (left, shoulder), (cx, middle), (left, shoulder + drop), 0.88),
        (side, (cx, middle), (right, shoulder), (cx, middle + drop), 0.66)]
    out = Image.new("RGBA", (n, n))
    for picture, o, u, v, shade in faces:
        t = picture.convert("RGB").resize((n // 2, n // 2), Image.LANCZOS); s = n // 2
        m = np.linalg.inv(np.array([[(u[0] - o[0]) / s, (v[0] - o[0]) / s, o[0]], [(u[1] - o[1]) / s, (v[1] - o[1]) / s, o[1]], [0, 0, 1]]))
        skewed = t.transform((n, n), Image.AFFINE, tuple(m[:2].ravel()), Image.BILINEAR)
        skewed = Image.fromarray((to_srgb(to_linear(np.asarray(skewed) / 255) * shade ** 2.2) * 255 + 0.5).astype(np.uint8))
        shape = Image.new("L", (n, n)); w = (u[0] + v[0] - o[0], u[1] + v[1] - o[1])
        ImageDraw.Draw(shape).polygon([o, u, w, v], fill=255)
        out.paste(skewed, (0, 0), shape)
    out.resize((size, size), Image.LANCZOS).save(path, optimize=True)


def seam(image):
    """Prüfzahl: Wie stark springt das Bild am Rand gegenüber innen? Um 1 = nahtlos, ab etwa 2 sieht man die Naht."""
    a = np.asarray(image, float)
    inner = np.abs(np.diff(a, axis=0)).mean() + np.abs(np.diff(a, axis=1)).mean()
    return (np.abs(a[0] - a[-1]).mean() + np.abs(a[:, 0] - a[:, -1]).mean()) / (inner + 1e-9)
