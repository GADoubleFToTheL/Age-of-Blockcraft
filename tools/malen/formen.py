"""Formen: kleine Modelle aus Abstandsformeln, beleuchtet wie im Studio. Daraus entstehen die Bilder der Gegenstände.

So entsteht ein Bild: Teile bauen (ball, box, rod, plate, blade, lathe …), verbinden (melt, cut), jedem Teil ein Material geben,
photo() macht daraus ein Bild mit durchsichtigem Hintergrund, Umriss und weichem Schatten.
Ein Teil ist eine Funktion: Punkte (n, 3) -> Abstand (n). x zeigt nach rechts, y nach oben, z zum Betrachter,
der Gegenstand liegt um (0, 0, 0) und füllt etwa -1..1. Licht kommt immer von links oben: So gehören alle Bilder zusammen.
Farbe entsteht wie bei den Blöcken: Licht wird zu einer Zahl 0..1, die Farbtreppe des Materials macht daraus den Ton.
"""
import numpy as np
from PIL import Image, ImageFilter
from malkasten import from_oklab, oklab, rgb, to_linear, to_srgb

F = np.float32


def _vec(v): return np.asarray(v, F)
def _norm(v): return np.sqrt((v * v).sum(-1))
def _unit(v): return v / (np.sqrt((v * v).sum(-1, keepdims=True)) + 1e-9)


# --- Teile ------------------------------------------------------------------------------------------------------------

def ball(centre, radius):
    c = _vec(centre); r = _vec(radius)
    if r.ndim == 0: return lambda p: _norm(p - c) - r
    def f(p):  # drei Radien: Ei, Linse
        q = p - c; a = _norm(q / r); return a * (a - 1) / (_norm(q / (r * r)) + 1e-9)
    return f


def box(centre, half, rounding=0.03):
    c, h = _vec(centre), _vec(half) - rounding
    def f(p):
        q = np.abs(p - c) - h
        return _norm(np.maximum(q, 0)) + np.minimum(q.max(-1), 0) - rounding
    return f


def rod(a, b, ra, rb=None):
    """Runder Stab von a nach b, an den Enden halbkugelig, auf Wunsch mit zwei Dicken."""
    a, b = _vec(a), _vec(b); rb = ra if rb is None else rb; ba = b - a; l = float(ba @ ba)
    def f(p):
        h = np.clip((p - a) @ ba / l, 0, 1)
        return _norm(p - a - h[:, None] * ba) - (ra + (rb - ra) * h)
    return f


def tube(points, radii):
    """Schlauch, Griff, Seil: runder Strang durch viele Punkte. radii: eine Zahl oder eine je Punkt."""
    pts = np.asarray(points, F); r = np.broadcast_to(np.asarray(radii, F), (len(pts),))
    parts = [rod(pts[i], pts[i + 1], float(r[i]), float(r[i + 1])) for i in range(len(pts) - 1)]
    return union(*parts)


def cylinder(a, b, ra, rb=None, rounding=0.02):
    """Trommel oder Kegelstumpf von a nach b mit gerundeten Kanten."""
    a, b = _vec(a), _vec(b); rb = ra if rb is None else rb; axis = b - a; l = float(_norm(axis)); axis = axis / l
    def f(p):
        q = p - a; y = q @ axis; x = _norm(q - y[:, None] * axis)
        dx = x - (ra + (rb - ra) * np.clip(y / l, 0, 1)) + rounding; dy = np.abs(y - l / 2) - l / 2 + rounding
        return np.sqrt(np.maximum(dx, 0) ** 2 + np.maximum(dy, 0) ** 2) + np.minimum(np.maximum(dx, dy), 0) - rounding
    return f


def ring(centre, axis, radius, thick):
    c, n = _vec(centre), _unit(_vec(axis))
    def f(p):
        q = p - c; h = q @ n; r = _norm(q - h[:, None] * n)
        return np.sqrt((r - radius) ** 2 + h * h) - thick
    return f


def curve(points, closed=True, steps=8):
    """Weiche Linie durch die Punkte (Catmull-Rom). Für Umrisse von plate(), blade(), lathe() und für tube()."""
    p = np.asarray(points, float); n = len(p); out = []
    for i in range(n if closed else n - 1):
        a, b, c, d = (p[(i + k) % n] if closed else p[min(max(i + k, 0), n - 1)] for k in (-1, 0, 1, 2))
        for t in np.linspace(0, 1, steps, endpoint=False):
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed: out.append(p[-1])
    return np.array(out)


class Outline:
    """Abstand zu einem ebenen Umriss (Vieleck), auf einem Raster vorgerechnet und damit schnell. Innen negativ."""
    SPAN, GRID = 1.6, 640

    def __init__(self, points):
        pts = np.asarray(points, float); g = np.linspace(-self.SPAN, self.SPAN, self.GRID)
        x, y = np.meshgrid(g, g); best = np.full(x.shape, 9.0); sign = np.ones(x.shape)
        for i in range(len(pts)):
            a, b = pts[i], pts[(i + 1) % len(pts)]; e = b - a
            wx, wy = x - a[0], y - a[1]; h = np.clip((wx * e[0] + wy * e[1]) / (e @ e + 1e-12), 0, 1)
            best = np.minimum(best, (wx - e[0] * h) ** 2 + (wy - e[1] * h) ** 2)
            c1, c2, c3 = y >= a[1], y < b[1], e[0] * wy > e[1] * wx
            sign = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -sign, sign)
        self.grid = (np.sqrt(best) * sign).astype(F)

    def __call__(self, x, y):
        k = (self.GRID - 1) / (2 * self.SPAN); u = (x + self.SPAN) * k; v = (y + self.SPAN) * k
        cu, cv = np.clip(u, 0, self.GRID - 1.001), np.clip(v, 0, self.GRID - 1.001)
        i, j = cu.astype(np.int32), cv.astype(np.int32); fu, fv = cu - i, cv - j; g = self.grid
        d = (g[j, i] * (1 - fu) + g[j, i + 1] * fu) * (1 - fv) + (g[j + 1, i] * (1 - fu) + g[j + 1, i + 1] * fu) * fv
        return d + np.sqrt((u - cu) ** 2 + (v - cv) ** 2) / k


def plate(points, thick, bevel=0.03, z=0.0):
    """Flaches Stück mit Umriss in x/y und angeschrägten Kanten. thick = ganze Dicke."""
    o = Outline(points)
    def f(p):
        d = o(p[:, 0], p[:, 1]); h = np.abs(p[:, 2] - z) - thick / 2
        flat = np.sqrt(np.maximum(d, 0) ** 2 + np.maximum(h, 0) ** 2) + np.minimum(np.maximum(d, h), 0)
        return np.maximum(flat, (d + h + bevel) * 0.7071)
    return f


def blade(points, thick, grind=0.35, z=0.0):
    """Klinge oder Axtkopf: zur Schneide hin immer dünner. thick = Dicke in der Mitte, grind = Steilheit der Schräge."""
    o = Outline(points); k = 1 / np.sqrt(1 + grind * grind)
    def f(p):
        d = o(p[:, 0], p[:, 1])
        return np.maximum((np.abs(p[:, 2] - z) - np.minimum(thick / 2, -d * grind)) * k, d)
    return f


def lathe(points, centre=(0, 0, 0)):
    """Gedrehtes Stück (Flasche, Topf, Geschoss): Umriss als (Abstand von der Achse, Höhe y)."""
    pts = np.asarray(points, float); o = Outline(np.concatenate([pts, pts[::-1] * [-1, 1]])); c = _vec(centre)
    def f(p):
        q = p - c; return o(np.sqrt(q[:, 0] ** 2 + q[:, 2] ** 2), q[:, 1])
    return f


# --- Verbinden und Bewegen --------------------------------------------------------------------------------------------

def union(*parts):
    def f(p):
        d = parts[0](p)
        for q in parts[1:]: d = np.minimum(d, q(p))
        return d
    return f


def melt(k, *parts):
    """Verschmelzen mit weicher Naht, k = Breite der Naht."""
    def f(p):
        d = parts[0](p)
        for q in parts[1:]:
            e = q(p); h = np.maximum(k - np.abs(d - e), 0) / k; d = np.minimum(d, e) - h * h * k * 0.25
        return d
    return f


def cut(part, *tools):
    def f(p):
        d = part(p)
        for t in tools: d = np.maximum(d, -t(p))
        return d
    return f


def common(a, b): return lambda p: np.maximum(a(p), b(p))
def grow(part, by): return lambda p: part(p) - by
def shell(part, thick): return lambda p: np.abs(part(p)) - thick / 2
def move(part, by): by = _vec(by); return lambda p: part(p - by)
def scale(part, k): return lambda p: part(p / k) * k


def matrix(yaw=0.0, pitch=0.0, roll=0.0):
    """Drehung in Grad: erst roll (in der Bildebene, gegen den Uhrzeiger), dann pitch (nach vorn kippen), dann yaw (um die Hochachse)."""
    a, b, c = np.radians([yaw, pitch, roll])
    y = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    x = np.array([[1, 0, 0], [0, np.cos(b), -np.sin(b)], [0, np.sin(b), np.cos(b)]])
    z = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return (y @ x @ z).astype(F)


def turn(part, yaw=0.0, pitch=0.0, roll=0.0, about=(0, 0, 0)):
    m, c = matrix(yaw, pitch, roll), _vec(about); return lambda p: part((p - c) @ m + c)


def mirror(part, axis=0):
    """Links wie rechts (axis 0), oben wie unten (1) oder vorn wie hinten (2)."""
    def f(p):
        q = p.copy(); q[:, axis] = np.abs(q[:, axis]); return part(q)
    return f


def around(part, count, axis=1):
    """count-mal rund um eine Achse wiederholen (Zahnrad, Nieten auf einem Reif). Das Teil liegt auf der x-Achse (axis 1, 2) oder y (0)."""
    i, j = [(1, 2), (0, 2), (0, 1)][axis]; w = 2 * np.pi / count
    def f(p):
        q = p.copy(); r = np.sqrt(p[:, i] ** 2 + p[:, j] ** 2); a = np.arctan2(p[:, j], p[:, i]); a = (a + w / 2) % w - w / 2
        q[:, i] = r * np.cos(a); q[:, j] = r * np.sin(a); return part(q)
    return f


# --- Unebenheiten -----------------------------------------------------------------------------------------------------

_volumes = {}


def _volume():
    """Vorgerechneter Würfel voller Zufall, läuft in alle Richtungen um."""
    if "noise" not in _volumes: _volumes["noise"] = np.random.default_rng(7).random((32, 32, 32)).astype(F)
    return _volumes["noise"]


def _look(volume, q):
    n = volume.shape[0]; q = (q % 1.0) * n; i = np.floor(q).astype(np.int32); f = q - i; i %= n; j = (i + 1) % n
    out = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (f[:, 0] if a else 1 - f[:, 0]) * (f[:, 1] if b else 1 - f[:, 1]) * (f[:, 2] if c else 1 - f[:, 2])
                out = out + w * volume[(j if a else i)[:, 0], (j if b else i)[:, 1], (j if c else i)[:, 2]]
    return out


def noise(p, size=0.25, octaves=3, stretch=(1, 1, 1), seed=0):
    """Weiches Rauschen 0..1, size = Größe der Flecken. stretch=(1, 0.1, 1): zehnmal länger in y (Holzmaser)."""
    v = _volume(); q = p * _vec(stretch) / (size * 32) + seed * 0.137; out = 0; amp = 1.0; total = 0.0
    for _ in range(octaves): out = out + amp * _look(v, q); total += amp; amp *= 0.5; q = q * 2.03 + 0.31
    return np.clip((out / total - 0.5) * 1.6 + 0.5, 0, 1)


def facets(p, size=0.3, seed=0, stretch=(1, 1, 1)):
    """Ebene Flächen mit klaren Graten, 0..1: gehauener Stein, behauenes Holz. Jede Fläche ist ein Dreieck zwischen zufälligen Höhen."""
    v = _volume(); q = p * _vec(stretch) / size + seed * 3.7
    q = q + 0.55 * np.stack([np.sin(q[:, 1] * 1.7 + q[:, 2]), np.sin(q[:, 2] * 1.9 + q[:, 0]), np.sin(q[:, 0] * 1.6 + q[:, 1])], -1)  # sonst sieht man das Gitter
    i = np.floor(q).astype(np.int32); f = q - i; order = np.argsort(-f, 1); at = i.copy(); rows = np.arange(len(q))
    value = lambda c: v[c[:, 0] % 32, c[:, 1] % 32, c[:, 2] % 32]
    g = np.take_along_axis(f, order, 1); out = value(at) * (1 - g[:, 0])
    for k in range(3):
        at[rows, order[:, k]] += 1; out = out + value(at) * (g[:, k] - (g[:, k + 1] if k < 2 else 0))
    return out


def dents(p, size=0.2, seed=0):
    """Flache Mulden, 0..1: gehämmertes Metall."""
    q = p / size + seed * 3.7; base = np.floor(q).astype(np.int32); v = _volume(); best = np.full(len(q), 9.0, F)
    for o in np.stack(np.meshgrid(*[[-1, 0, 1]] * 3, indexing="ij"), -1).reshape(-1, 3):
        c = base + o; w = [v[(c[:, 0] + s) % 32, (c[:, 1] + 2 * s) % 32, (c[:, 2] + 5 * s) % 32] for s in (0, 11, 17)]
        best = np.minimum(best, ((q - c - np.stack(w, -1)) ** 2).sum(-1))
    return np.clip(best, 0, 1)


def rough(part, field, amount):
    """Oberfläche nach einem Feld 0..1 heben und senken, z. B. rough(teil, lambda p: facets(p, 0.3), 0.05)."""
    return lambda p: part(p) - (field(p) - 0.5) * 2 * amount


# --- Material ---------------------------------------------------------------------------------------------------------

class Material:
    """colours: Farbtreppe von dunkel nach hell. grain(p) 0..1 macht Stellen heller oder dunkler (Maser, Flecken), grain_by wie stark.
    metal: 0 matt … 1 spiegelt das Studio. gloss: Glanzlicht 0..1, tight: klein und scharf (60) oder breit (8).
    edge / dirt: helle Kanten, dunkle Ritzen. glow: leuchtet von selbst. tint(p) kann eine zweite Farbtreppe einmischen."""
    def __init__(self, colours, gloss=0.15, tight=14.0, metal=0.0, edge=0.5, dirt=0.6, grain=None, grain_by=0.25, glow=0.0, second=None, where=None):
        self.labs = np.array([oklab(rgb(c)) for c in colours]); self.second = None if second is None else np.array([oklab(rgb(c)) for c in second])
        self.where = where; self.gloss, self.tight, self.metal = gloss, tight, metal
        self.edge, self.dirt, self.grain, self.grain_by, self.glow = edge, dirt, grain, grain_by, glow

    def colour(self, v, p):
        def ramp(labs): s = np.linspace(0, 1, len(labs)); return np.stack([np.interp(v, s, labs[:, i]) for i in range(3)], -1)
        lab = ramp(self.labs)
        if self.second is not None: w = np.clip(self.where(p), 0, 1)[:, None]; lab = lab * (1 - w) + ramp(self.second) * w
        return lab


# --- Studio -----------------------------------------------------------------------------------------------------------

KEY = _unit(_vec((-0.55, 0.75, 0.62)))  # Hauptlicht: links oben vorn, warm
BACK = _unit(_vec((0.8, 0.25, -0.55)))  # Kantenlicht: rechts hinten, kühl


def _studio(r):
    """Was ein blankes Metall spiegelt: heller Himmel links oben, heller Streifen am Horizont, dunkler Boden mit warmem Schein. 0..1"""
    up = r[:, 1]; sky = np.clip(up * 0.5 + 0.42, 0, 1); lamp = np.clip((r @ KEY - 0.72) / 0.2, 0, 1)
    line = np.exp(-((up - 0.10) / 0.10) ** 2) * 0.35; floor = np.clip(-up, 0, 1) * 0.22
    return np.clip(sky * 0.75 + lamp * 0.55 + line + floor - 0.12, 0, 1.25)


def photo(model, path=None, size=256, yaw=-28.0, pitch=16.0, roll=0.0, zoom=1.0, shift=(0, 0), outline=0.016, shadow=0.35, aa=2, cool=1.0):
    """model: Liste (Teil, Material). Dreht den Gegenstand (roll, dann pitch, dann yaw) und fotografiert ihn. cool: Stärke des kühlen Kantenlichts. Ergebnis: Pillow-Bild RGBA."""
    n = size * aa; m = matrix(yaw, pitch, roll); u = ((np.arange(n) + 0.5) / n * 2 - 1) * 1.12 / zoom
    x, y = np.meshgrid(u - shift[0], -u - shift[1]); far = 7.0
    eye = _vec((0, 0, far)); aim = np.stack([x, y, np.zeros_like(x)], -1).reshape(-1, 3).astype(F); ray = _unit(aim - eye)
    scene = lambda p: union(*[part for part, _ in model])(p @ m)  # p @ m: vom Studio in die Lage des Gegenstands
    t = np.full(n * n, far - 1.9, F); live = np.arange(n * n); hit = np.zeros(n * n, bool)
    for _ in range(110):
        d = scene(eye + ray[live] * t[live, None]); t[live] += d * 0.8
        done = d < 0.0012; hit[live[done]] = True; live = live[~done & (t[live] < far + 1.9)]
        if len(live) == 0: break
    h = np.nonzero(hit)[0]; p = eye + ray[h] * t[h, None]; e = 0.0025
    k = _vec([(1, -1, -1), (-1, -1, 1), (-1, 1, -1), (1, 1, 1)])
    normal = _unit(sum(k[i] * scene(p + k[i] * e)[:, None] for i in range(4)))
    # Umgebungsschatten, Schlagschatten, Kanten und Ritzen direkt aus den Abständen
    ao = 0.0
    for i, s in enumerate((0.03, 0.08, 0.16, 0.30)): ao = ao + (s - np.clip(scene(p + normal * s), 0, s)) / s * (0.9, 0.7, 0.5, 0.35)[i]
    ao = np.clip(1 - ao * 0.42, 0, 1); lit = np.ones(len(h), F); w = np.full(len(h), 0.03, F); start = p + normal * 0.012
    for _ in range(26):
        d = scene(start + KEY * w[:, None]); lit = np.minimum(lit, 9 * d / w); w = w + np.clip(d, 0.02, 0.14)
    lit = np.clip(lit, 0, 1); lit = lit * lit * (3 - 2 * lit)
    axes = np.eye(3, dtype=F); bend = 0.0
    for s in (0.018, 0.045): bend = bend + (sum(scene(p + a * s) + scene(p - a * s) for a in axes) - 6 * scene(p)) / s
    ridge, groove = np.clip(bend * 0.45 - 0.25, 0, 1), np.clip(-bend * 0.45 - 0.10, 0, 1)
    # Licht als Zahl, dann Farbtreppe des Materials
    q = p @ m; which = np.argmin(np.stack([part(q) for part, _ in model]), 0); view = -ray[h]
    nl = normal @ KEY; wrap = np.clip((nl + 0.25) / 1.25, 0, 1) * (0.30 + 0.70 * lit); up = normal[:, 1] * 0.5 + 0.5
    bounce = 2 * (normal * view).sum(-1, keepdims=True) * normal - view; shine = np.clip(((_unit(KEY + view)) * normal).sum(-1), 0, 1)
    rim = cool * np.clip(1 - (normal * view).sum(-1), 0, 1) ** 2.5 * np.clip(normal @ BACK + 0.35, 0, 1)
    lab = np.zeros((len(h), 3)); glow = np.zeros(len(h))
    for i, (_, mat) in enumerate(model):
        s = which == i
        if not s.any(): continue
        matte = 0.16 + 0.60 * wrap[s] + 0.22 * up[s] * ao[s]; v = matte * (1 - mat.metal) + mat.metal * (0.25 * matte + 0.80 * _studio(bounce[s]) * (0.45 + 0.55 * lit[s]))
        v = v * (0.45 + 0.55 * ao[s]) + ridge[s] * mat.edge * 0.38 - groove[s] * mat.dirt * 0.45
        if mat.grain is not None: v = v + (mat.grain(q[s]) - 0.5) * mat.grain_by
        v = v * (1 - mat.glow) + mat.glow * np.clip(0.55 + 0.45 * (1 - rim[s]) * up[s], 0, 1)
        c = mat.colour(np.clip(v, 0, 1), q[s]); c[:, 0] += mat.gloss * shine[s] ** mat.tight * lit[s] * 0.75
        c[:, 0] += rim[s] * 0.30 * (1 - mat.glow); c[:, 2] -= rim[s] * 0.035  # Kantenlicht kühl
        lab[s] = c; glow[s] = mat.glow
    colour = np.zeros((n * n, 3)); colour[h] = to_linear(from_oklab(np.concatenate([np.clip(lab[:, :1], 0, 1), lab[:, 1:]], 1)))
    depth = np.where(hit, t, far + 2).reshape(n, n); ids = np.full(n * n, -1); ids[h] = which; ids = ids.reshape(n, n)
    ink = np.zeros((n, n))  # feine dunkle Linie, wo ein Teil vor dem anderen liegt
    for ax in (0, 1):
        for step in range(1, aa + 1):
            for sign in (1, -1): ink = np.maximum(ink, np.clip((depth - np.roll(depth, sign * step, ax) - 0.035) * 12, 0, 1) * (depth < far + 1.9))
    colour = colour.reshape(n, n, 3) * (1 - 0.55 * ink[..., None])
    return finish(colour, hit.reshape(n, n).astype(float), path, size, outline, shadow)


def finish(colour, alpha, path=None, size=256, outline=0.016, shadow=0.35):
    """Verkleinern, Umriss in der dunklen Eigenfarbe, weicher Schatten nach rechts unten. colour linear (n, n, 3), alpha (n, n)."""
    n = alpha.shape[0]; soft = lambda a, r: np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), float) / 255
    def wide(a, r): return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(int(r) * 2 + 1)), float) / 255
    r = outline * n; near = np.stack([soft(to_srgb(colour[..., i]) * alpha, r * 1.5) for i in range(3)], -1) / (soft(alpha, r * 1.5)[..., None] + 0.02)
    lab = oklab(np.clip(near, 0, 1)); lab[..., 0] = lab[..., 0] * 0.28 + 0.03; line = to_linear(from_oklab(lab))
    grown = np.clip(soft(alpha, r) * 3.2 - 0.25, 0, 1) if outline else alpha
    grown = np.maximum(grown, alpha); rgb_ = colour * alpha[..., None] + line * (1 - alpha[..., None])
    m, y, x = int(n * 0.06), int(n * 0.014), int(n * 0.008); drop = soft(wide(np.pad(grown, m), 1), n * 0.018)[m - y:m - y + n, m - x:m - x + n] * shadow  # Rand ringsum: sonst läuft der Schatten unten hinaus und oben wieder herein
    total = grown + drop * (1 - grown); rgb_ = rgb_ * grown[..., None] / np.maximum(total, 1e-6)[..., None]  # Schatten ist schwarz
    k = n // size; cell = lambda a: a.reshape(size, k, size, k, -1).mean((1, 3)); a = cell(total); c = cell(rgb_ * total[..., None]) / np.maximum(a, 1e-6)
    out = Image.fromarray((np.concatenate([to_srgb(c), a], -1) * 255 + 0.5).astype(np.uint8), "RGBA")
    if path: out.save(path, optimize=True)
    return out


# --- Zusätze des Leitgrafikers: Tempo ---------------------------------------------------------------------------------

def near(part, a, b=None, radius=0.5, margin=0.3):
    """Nur fürs Tempo: Weit weg von der Hülle (Kugel um a oder Stab von a nach b) wird bloß die Hülle gemessen. Das Teil muss ganz hineinpassen."""
    hull = ball(a, radius) if b is None else rod(a, b, radius)
    def f(p):
        d = hull(p); i = np.nonzero(d < margin)[0]
        if len(i): d[i] = part(p[i])
        return d
    return f


def uneven(part, field, amount):
    """Wie rough(), rechnet das Feld aber nur dicht an der Oberfläche aus: vielfach schneller."""
    def f(p):
        d = part(p); i = np.nonzero(np.abs(d) < 2 * amount + 0.06)[0]
        if len(i): d[i] -= (field(p[i]) - 0.5) * 2 * amount
        return d
    return f


# --- Zusätze des Leitgrafikers: Körper --------------------------------------------------------------------------------

def planes(normals, distances, centre=(0, 0, 0), soft=0.03):
    """Körper aus ebenen Schnitten (Bruchstein, Kristall, Barren): normals zeigen nach außen, distances = Abstand von der Mitte, soft = Breite der gebrochenen Kante."""
    n, r, c = _unit(_vec(normals)), _vec(distances), _vec(centre)
    def f(p):
        x = (p - c) @ n.T - r; m = x.max(1)
        return m if soft <= 0 else m + (np.square(np.maximum(1 - (m[:, None] - x) / soft, 0)).sum(1) - 1) * soft / 4
    return f


def sway(part, line):
    """Biegen entlang einer Linie: line = Punkte (y, x) oder (y, x, z), das Teil wird je Höhe y um x (und z) verschoben. Krumme Griffe, Klingen."""
    l = np.asarray(line, float)
    def f(p):
        q = p.copy(); q[:, 0] -= np.interp(p[:, 1], l[:, 0], l[:, 1])
        if l.shape[1] > 2: q[:, 2] -= np.interp(p[:, 1], l[:, 0], l[:, 2])
        return part(q)
    return f


def twist(part, degrees):
    """Verdrehen um die Hochachse, degrees = Grad je Längeneinheit (Seil, gedrehter Griff)."""
    k = np.radians(degrees)
    def f(p):
        a = p[:, 1] * k; c, s = np.cos(a), np.sin(a); q = p.copy()
        q[:, 0] = p[:, 0] * c - p[:, 2] * s; q[:, 2] = p[:, 0] * s + p[:, 2] * c; return part(q)
    return f


def lash(part, centre, axis, thick, count=1, gap=None, wobble=0.25, strands=14, seed=0, sink=0.35):
    """Schnur um ein beliebiges Teil: count Windungen nebeneinander, quer zu axis, schmiegt sich an. wobble = Unregelmäßigkeit, strands = Schläge der Schnur je Umlauf."""
    c, n = _vec(centre), _unit(_vec(axis)); u = _unit(np.cross(n, _vec((0.31, 0.2, 0.93)))); v = np.cross(n, u); gap = thick * 2.05 if gap is None else gap
    r = np.random.default_rng(seed); at = (np.arange(count) - (count - 1) / 2) * gap + (r.random(count) - 0.5) * gap * wobble
    lean = (r.random((count, 2)) - 0.5) * wobble * 0.22; size = thick * (1 + (r.random(count) - 0.5) * wobble)
    def f(p):
        q = p - c; h = q @ n; x, y = q @ u, q @ v; d = part(p) - thick * (1 - 2 * sink); out = np.full(len(p), 9.0, F); turn_ = np.arctan2(y, x) * strands
        for k in range(count):
            e = h - at[k] - lean[k, 0] * x - lean[k, 1] * y; far = np.sqrt(e * e + d * d)
            out = np.minimum(out, far - size[k] * (1 + 0.09 * np.sin(2 * np.arctan2(e, d) + turn_ + k)))
        return out
    return f


def strap(part, centre, axis, width, thick, rounding=0.012):
    """Riemen oder Reif, der sich an ein Teil schmiegt: läuft quer zu axis, width breit, thick dick."""
    c, n = _vec(centre), _unit(_vec(axis))
    def f(p):
        h = np.abs((p - c) @ n) - width / 2 + rounding; d = np.abs(part(p) - thick / 2) - thick / 2 + rounding
        return np.sqrt(np.maximum(h, 0) ** 2 + np.maximum(d, 0) ** 2) + np.minimum(np.maximum(h, d), 0) - rounding
    return f


class Strokes:
    """Abstand zu gezeichneten Linien in x/y (Liste offener Linienzüge), auf einem Raster vorgerechnet: für Nähte, Prägung, Risse, Falten."""
    SPAN, GRID, REACH = 1.6, 800, 0.25

    def __init__(self, lines):
        g = np.linspace(-self.SPAN, self.SPAN, self.GRID); best = np.full((self.GRID, self.GRID), self.REACH ** 2)
        for line in lines:
            line = np.asarray(line, float)
            for a, b in zip(line[:-1], line[1:]):  # jedes Stück nur in seiner Umgebung rechnen
                lo = np.searchsorted(g, np.minimum(a, b) - self.REACH); hi = np.searchsorted(g, np.maximum(a, b) + self.REACH)
                x, y = np.meshgrid(g[lo[0]:hi[0]], g[lo[1]:hi[1]]); e = b - a; w = np.clip(((x - a[0]) * e[0] + (y - a[1]) * e[1]) / (e @ e + 1e-12), 0, 1)
                cell = best[lo[1]:hi[1], lo[0]:hi[0]]; np.minimum(cell, (x - a[0] - e[0] * w) ** 2 + (y - a[1] - e[1] * w) ** 2, out=cell)
        self.grid = np.sqrt(best).astype(F)

    __call__ = Outline.__call__


def dashes(line, length=0.05, gap=0.03, wobble=0.2, seed=0):
    """Eine Linie (Punkte x, y) in kurze Stiche zerlegen, leicht ungleich lang: für stitch()."""
    line = np.asarray(line, float); s = np.concatenate([[0], np.cumsum(np.sqrt((np.diff(line, axis=0) ** 2).sum(1)))]); r = np.random.default_rng(seed); out = []; t = gap / 2
    while t + length < s[-1]:
        w = 1 + (r.random(2) - 0.5) * 2 * wobble; e = min(t + length * w[0], s[-1]); out.append(np.array([[np.interp(k, s, line[:, i]) for i in (0, 1)] for k in (t, e)])); t = e + gap * w[1]
    return out


def stitch(part, strokes, thick, lift=0.3):
    """Fäden, die vorn (z > 0) auf einem Teil liegen: Nähte und aufgelegte Schnüre. strokes = Strokes(…), thick = halbe Fadendicke."""
    def f(p):
        d = part(p) - thick * lift; return np.where(p[:, 2] > 0, np.sqrt(strokes(p[:, 0], p[:, 1]) ** 2 + d * d) - thick, np.abs(d) + 0.2)
    return f


def engrave(part, strokes, width, depth):
    """Linien von vorn (z > 0) eindrücken (depth > 0) oder als Wulst herausheben (depth < 0): Risse, Falten, Prägung."""
    def f(p):
        d = part(p); i = np.nonzero((np.abs(d) < abs(depth) + 0.08) & (p[:, 2] > 0))[0]
        if len(i): w = np.clip(1 - strokes(p[i, 0], p[i, 1]) / width, 0, 1); d[i] += depth * w * w * (3 - 2 * w)
        return d
    return f


def rope(points, thick, strands=22.0):
    """Gedrehte Schnur entlang einer Linie aus Punkten (x, y, z), strands = Schläge je Längeneinheit. Lose Enden, Kordeln, Bogensehne."""
    pts = _vec(points); a, e = pts[:-1], np.diff(pts, axis=0); l = np.maximum((e * e).sum(1), 1e-9); start = np.concatenate([[0], np.cumsum(np.sqrt(l))])[:-1]
    def f(p):
        best = np.full(len(p), 99.0, F); wind = np.zeros(len(p), F)
        for i in range(len(a)):
            q = p - a[i]; h = np.clip(q @ e[i] / l[i], 0, 1); v = q - h[:, None] * e[i]; d = _norm(v); t = e[i] / np.sqrt(l[i])
            u = _unit(np.cross(t, _vec((0.2, 0.3, 0.93)))); w = np.cross(t, u); better = d < best
            wind = np.where(better, 2 * np.arctan2(v @ w, v @ u) + (start[i] + h * np.sqrt(l[i])) * strands * 2 * np.pi / 2, wind); best = np.where(better, d, best)
        return best - thick * (1 + 0.10 * np.sin(wind))
    return f


def waves(p, size=0.4, seed=0, count=7):
    """Ganz weiches Feld 0..1 ohne Gitterspuren, für Beulen und Falten mit uneven(): Leder, Stoff, Decken. noise() ist dafür zu kantig, das ist für Farbe."""
    r = np.random.default_rng(seed); d = r.normal(0, 1, (count, 3)); d = d / np.sqrt((d * d).sum(1, keepdims=True)) * 2 * np.pi / (size * r.uniform(1.4, 3.2, (count, 1)))
    return np.clip(0.5 + np.sin(p @ d.astype(F).T + (r.random(count) * 6.28).astype(F)).sum(1) / (count * 0.9), 0, 1)


# --- Zusätze der Gruppe Ausrüstung ------------------------------------------------------------------------------------

def holm(points, hoch, tief, rund=0.03, z=0.0):
    """Gebogene Leiste entlang einer Linie in x/y mit rechteckigem, gerundetem Querschnitt: Bogenarm, Bügel, Kolben, Beschlag.
    hoch = halbe Breite in der Bildebene, tief = halbe Tiefe in z, je eine Zahl oder eine je Punkt."""
    pts = _vec(points)[:, :2]; n = len(pts); hoch, tief = (np.broadcast_to(np.asarray(v, F), (n,)) for v in (hoch, tief)); a, e = pts[:-1], np.diff(pts, axis=0); l = np.maximum((e * e).sum(1), 1e-9)
    def f(p):
        best = np.full(len(p), 99.0, F); wo = np.zeros(len(p), F)
        for i in range(n - 1):
            q = p[:, :2] - a[i]; h = np.clip(q @ e[i] / l[i], 0, 1); d = _norm(q - h[:, None] * e[i]); m = d < best; best = np.where(m, d, best); wo = np.where(m, i + h, wo)
        s = np.arange(n); u = best - np.interp(wo, s, hoch) + rund; v = np.abs(p[:, 2] - z) - np.interp(wo, s, tief) + rund
        return np.sqrt(np.maximum(u, 0) ** 2 + np.maximum(v, 0) ** 2) + np.minimum(np.maximum(u, v), 0) - rund
    return f


class WeicherUmriss(Outline):
    """Wie Outline, aber mit weichem Übergang zwischen den Rasterpunkten: Runde Körper zeigen dann im Glanz keine Streifen und Kästchen."""
    def __call__(self, x, y):
        k = (self.GRID - 1) / (2 * self.SPAN); u = np.clip((x + self.SPAN) * k, 1, self.GRID - 2.001); v = np.clip((y + self.SPAN) * k, 1, self.GRID - 2.001)
        i, j = np.floor(u + 0.5).astype(np.int32), np.floor(v + 0.5).astype(np.int32); a, b = u - i, v - j; g = self.grid; out = 0
        for m, wy in ((-1, 0.5 * (0.5 - b) ** 2), (0, 0.75 - b * b), (1, 0.5 * (0.5 + b) ** 2)):
            for l, wx in ((-1, 0.5 * (0.5 - a) ** 2), (0, 0.75 - a * a), (1, 0.5 * (0.5 + a) ** 2)): out = out + wx * wy * g[j + m, i + l]
        return out + np.sqrt(((x + self.SPAN) * k - u) ** 2 + ((y + self.SPAN) * k - v) ** 2) / k


def drehteil(points, centre=(0, 0, 0)):
    """Wie lathe(), nur glatt: für große blanke oder pralle Körper (Rakete, Kugel, Beutel, Helm)."""
    pts = np.asarray(points, float); o = WeicherUmriss(np.concatenate([pts, pts[::-1] * [-1, 1]])); c = _vec(centre)
    return lambda p: o(np.sqrt((p[:, 0] - c[0]) ** 2 + (p[:, 2] - c[2]) ** 2), p[:, 1] - c[1])
