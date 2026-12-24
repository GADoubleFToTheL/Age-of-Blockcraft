"""Malt alle Block-Bilder im Stil „Illustration“: klare Farbflächen, getuschte Umrisse in dunkleren Farbtönen, Licht von links oben.
bloecke.py [ordner/] [namen …] (ohne Ordner: assets/blocks/): <name>.png (Farbe) und <name>_n.png (Relief), je 256 breit, Fassungen untereinander.
Ohne Ordner entstehen dazu die Würfel fürs Inventar in assets/items/ (CUBES, gebaut in wuerfel.py)."""
import copy, os, sys, time
from functools import lru_cache
from multiprocessing import Pool
from malkasten import *
from wuerfel import FINGER, ausschnitt, wuerfel

GRASS, DIRT, STONE, BARK, WOOD, LEAF, CLAY, PEBBLE = "#68a044", "#876047", "#959089", "#7a5a45", "#cfa06a", "#3f8a45", "#b27853", "#947b62"
ALL = np.s_[:, :]
Y, X = np.mgrid[0:N, 0:N] / N


def ink(text): return oklab(rgb(text))


def field(count, seed, variant=0, octaves=2, margin=0.22, stretch=(1, 1)):
    """Weiche Flecken 0..1, am Rand in allen Fassungen gleich."""
    a = noise(count, seed, octaves, stretch=stretch)
    return levels(a if variant == 0 else blend_inside(a, noise(count, seed + 100 * variant, octaves, stretch=stretch), margin), 0.28, 0.72)


def at_index(x, y): return int(y * N) % N, int(x * N) % N


def shuffled(items): return sorted(range(len(items)), key=lambda i: items[i][3] % 997)  # Malreihenfolge, am Rand in allen Fassungen gleich


# --- Gras -------------------------------------------------------------------------------------------------------------

def halm(s, x, y, angle, length, width, bend, colour, under=0.42, glow=0.019, foot=0.35):
    """Kurzer, flacher Halm um (x, y) mit klarem Umriss: eine Hälfte im Licht, ein schmaler weicher Schatten darunter, der Fuß läuft in den Boden aus."""
    w = np.radians(angle); c, e = np.cos(w), np.sin(w); reach = 0.02 + abs(bend) * length + width / 2
    at, u, v = s.window(x, y, abs(c) * length / 2 + reach, abs(e) * length / 2 + reach); form = turned(spindle(length, width, bend=bend, belly=0.38, root=0.35, tip=1.8), angle, -c * length / 2, e * length / 2)
    t = np.clip((u * c - v * e) / length + 0.5, 0, 1); across = u * e + v * c - bend * length * t * t; sunny = 1 if np.array([e, c]) @ SUN > 0 else -1; fade = step(t, 0.0, foot)
    s.lay(at, cover(form(u - 0.003, v - 0.006), 3) * fade * under, colour + [-0.045, 0.001, -0.006]); body = cover(form(u, v)) * fade
    s.lay(at, body, colour); s.lab[at] += (body * cover(-sunny * across, 1.5) * step(t, 0.1, 0.5))[..., None] * [glow, 0.0005, glow * 0.25]; s.lay(at, body, height=0.3 + 0.4 * t)


@lru_cache
def grass_sheets():
    """Dichte kurze Halme in ruhigen Tönen, büschelweise gleich gerichtet. Zwei Fassungen sind fast leer, eine davon trägt ein einzelnes Büschel."""
    sheets = []; tones = [tone(GRASS, -0.029, 1.0, 7), tone(GRASS, -0.011, 1.0, 3), tone(GRASS, 0.006), tone(GRASS, 0.025, 1.02, -4)]
    for v, full in enumerate((1.0, 0.8, 0.15, 0.95, 0.3, 0.9)):
        s = Sheet(GRASS, wobble=0.004, seed=11); s.height[:] = 0.3
        for seed, colour in ((61, tone(GRASS, -0.011, 1.0, 3)), (63, tone(GRASS, 0.010, 1.01, -2))): s.lay(ALL, step(field(2, seed, v), 0.58, 0.82) * min(1, 0.3 + full), colour)
        tufts = scatter([(9, 0.15)], 73, v, gap=0.90, reach=1.2); at_rim = np.array([p[5] for p in tufts]); shade = np.where(at_rim, 1, balance(tufts, 3, 3)); tx, ty = np.array(tufts)[:, :2].T
        items = scatter([(190, 0.030)], 72, v, gap=0.80, reach=3.8)
        for i in shuffled(items):
            x, y, q, own, _, crosses = items[i]; r = rng(own); rim = min(x, y, 1 - x, 1 - y)
            if r.random() > max(full, 1 - step(rim, 0.12, 0.36)) and not crosses: continue
            dx, dy = (x - tx + 0.5) % 1 - 0.5, (y - ty + 0.5) % 1 - 0.5; m = int((np.hypot(dx, dy) + (9 * ~at_rim if crosses else 0)).argmin())  # Randhalme richten sich nur nach Randbüscheln
            t = rng([tufts[m][3], 2]); lean = t.uniform(0, 360); a = np.radians(lean); angle = lean - 50 * np.clip((dx[m] * np.sin(a) + dy[m] * np.cos(a)) / 0.15, -1.2, 1.2) + r.normal() * 13; k = 1.0 if crosses or full > 0.5 else 0.6
            colour = tones[min(shade[m] + r.choice([0, 0, 1]), 3)]; halm(s, x, y, angle, r.uniform(0.12, 0.20), r.uniform(0.034, 0.050), t.choice([-1, 1]) * r.uniform(0.02, 0.22), s.lab[at_index(x, y)] * (1 - k) + colour * k + [0.006 * r.normal(), 0, 0], 0.42 * k)
        if v == 4:
            r = rng(171); x, y, n = 0.55, 0.62, 9; at, a, b = s.window(x + 0.01, y + 0.01, 0.16, 0.10); s.lay(at, 0.20 * (1 - step(np.hypot(a / 0.12, b / 0.055), 0.3, 1.0)), tone(GRASS, -0.06, 1.0, 10))
            for j in sorted(range(n), key=lambda j: -abs(j - n // 2)):
                p = j / (n // 2) - 1; length = 0.28 * (1 - 0.35 * abs(p)) * r.uniform(0.9, 1.1); a = np.radians(90 - p * 66)
                halm(s, x + p * 0.03 + np.cos(a) * length / 2, y - np.sin(a) * length / 2, 90 - p * 66, length, 0.042, 0.18 * p, tones[(1, 2, 3, 2)[j % 4]] + [0.004, 0, 0])
        sheets.append(s)
    for s in flatten(sheets): soft = blur(s.lab[..., 0], 0.05); s.lab[..., 0] -= 0.40 * (soft - soft.mean())  # einzelne dunkle Büschel kehren in der Karte sonst als Flecken wieder
    return sheets


def grass_top(v):
    s = grass_sheets()[v]; return s.image, relief(s.height, 0.14, 1.0)


def grass_side(v):
    """Erde, darüber die Grasnarbe: drei Lagen hängender Büschel, darunter ihr Schatten."""
    s = copy.deepcopy(dirt_sheets()[v]); turf = Sheet(GRASS, wobble=0.004, seed=11); turf.round = False
    tones = [tone(GRASS, -0.045, 1.0, 7), tone(GRASS, -0.018, 1.0, 3), tone(GRASS, 0.004), tone(GRASS, 0.024, 1.02, -4)]; line = tone(GRASS, -0.135, 0.95, 14)
    mask = 1 - step(Y + turf.wy, 0.075, 0.080); turf.lay(ALL, mask, height=0.7)
    for layer, (count, low, high, wide) in enumerate(((9, 0.21, 0.33, 0.115), (13, 0.13, 0.26, 0.085), (9, 0.09, 0.17, 0.06))):
        for i in range(count):
            r = rng([82, layer, i] if i == 0 or i == count - 1 else [82, layer, i, v]); x = (i + 0.25 + 0.5 * r.random()) / count
            length = low + (high - low) * r.random() + 0.06; angle = -90 + r.normal() * 7; bend = r.normal() * 0.12
            at, a, b = turf.window(x, length / 2 - 0.06, 0.09 + abs(bend) * length, length / 2 + 0.03); c = tones[min(layer + int(r.random() < 0.4), 3)]
            d = turned(spindle(length, wide * (0.8 + 0.4 * r.random()), bend=bend, belly=0.25, root=0.8, tip=1.8), angle, 0, -length / 2)(a, b)
            body, _ = turf.piece(at, d, c, line if layer < 2 else tones[0], line=(0.0025, 0.007), light=(c + [0.028, -0.002, 0.012], 0.014, 0.9))
            mask[at] = np.maximum(mask[at], body); turf.lay(at, body, height=0.55 + 0.15 * layer + 0.25 * step(-d, 0, 0.03))
    shadow = np.maximum(mask, np.maximum(np.roll(mask, 5, 0), np.roll(np.roll(mask, 14, 0), 5, 1))); shadow[:14] = 1; s.lay(ALL, shadow * 0.55, tone(DIRT, -0.13, 1.0, -18))
    edge = np.maximum.reduce([mask, np.roll(mask, 2, 0), np.roll(mask, 2, 1), np.roll(mask, -1, 1)]); edge[:3] = 1; s.lay(ALL, edge, line); s.lay(ALL, mask, turf.lab, height=turf.height)
    bumps = relief(s.height, 0.3, 1.0); bumps[:4], bumps[-4:] = bumps[4], bumps[-5]  # die Neigung rechnet über den Bildrand hinweg, hier liegt dort aber Gras an Erde
    return s.image, bumps


# --- Erde, Lehm ---------------------------------------------------------------------------------------------------------

@lru_cache
def dirt_sheets():
    """Erde: runde Krumen in drei Größen auf fleckigem Grund, Schatten nur rechts unten, dazu wenige helle Kiesel, die nie am Rand liegen."""
    sheets = []; base, under = ink(DIRT), ink(DIRT) + [-0.105, 0.004, -0.014]; tones = [base + np.array(o) for o in ([-0.024, 0.0018, -0.0030], [-0.008, 0.0006, -0.0010], [0.009, -0.0002, 0.0014], [0.024, -0.0006, 0.0036])]
    for v in range(5):
        s = Sheet(DIRT, wobble=0.006, seed=13); s.height[:] = 0.3; items = scatter([(46, 0.062)], 95, v, gap=0.80, reach=1.5); marks = balance(items, 6, 4)
        for i in shuffled(items):  # Tupfer in alle Richtungen: Der Boden darf nirgends eine Maserung haben
            x, y, q, own, *_ = items[i]; r = rng(own); at, a, b = s.window(x, y, q * 1.5 + 0.02); d = turned(lump(q * r.uniform(1.0, 1.35), q * r.uniform(0.65, 0.9), own, 0.16, 6), r.uniform(0, 180))(a, b)
            s.lay(at, cover(d, 7) * 0.50, tones[marks[i]] + [0.003 * r.normal(), 0, 0]); s.lay(at, cover(d, 8), height=0.28 + 0.06 * r.random())
        items = scatter([(4, 0.095), (6, 0.062), (9, 0.036)], 102, v, gap=1.0, rim=1, reach=1.45); marks = balance(items, 3, 3)
        for i in shuffled(items):
            x, y, q, own, size, crosses = items[i]; r = rng(own); at, a, b = s.window(x, y, q * 1.55 + 0.035); pen = s.pen[at]
            d = (rock(r, q * 0.86, q * 0.76, r.uniform(0, 6.28), q * 0.38, (9, 13))[0] if size < 2 else turned(lump(q * 1.10, q * 0.92, own, 0.10, 4), r.uniform(0, 180)))(a, b)
            gy, gx = np.gradient(d); sun = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); dark = np.clip(-sun, 0, 1); body = cover(d, 1.5); c = tones[1 if crosses else 1 + marks[i]] + [0.010, 0, 0.001]; flat = 0.6 if crosses else 1  # am Rand liegen in jeder Fassung dieselben Krumen: flacher, sonst zeichnen sie von weitem ein Raster
            s.lay(at, cover(d - 0.30 * q * dark, 7) * 0.28 * flat, under); s.lay(at, 0.8 * flat * cover(d - (0.004 + 0.070 * q) * dark * (0.55 + 0.8 * pen)) * step(dark, 0.10, 0.45), under); s.lay(at, body, c)
            s.lab[at] += (body * cover(-d - q * (0.30 + 0.16 * r.random()) * step(dark, 0.05, 0.9), 3))[..., None] * [-0.028, 0.0012, -0.0040]
            glow = turned(lump(q * 0.46, q * 0.30, own + 1, 0.12, 4), 38, -q * 0.26, -q * 0.32)(a, b); s.lab[at] += (flat * body * cover(glow, 4))[..., None] * [0.015, -0.0003, 0.0024]
            s.lay(at, body, height=0.42 + (0.40 if size < 2 else 0.25) * flat * step(-d, 0, q * 0.65))
        for x, y, q, own, *_ in scatter([(2 - v % 2, 0.031)], 97, v, gap=4.0, rim=9, reach=1.9):
            r = rng(own); at, a, b = s.window(x, y, q * 1.7 + 0.03); c = tone(PEBBLE, r.normal() * 0.012); d = rock(r, q * 1.15, q * 0.86, r.uniform(0, 6.28), q * 0.26, (6, 8))[0](a, b); gy, gx = np.gradient(d); sun = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); dark = np.clip(-sun, 0, 1); body = cover(d)
            s.lay(at, cover(d - 0.012 * dark, 4) * 0.45, under); s.lay(at, cover(d - 0.0015 - 0.006 * dark), under + [-0.03, 0, 0]); s.lay(at, body, c); s.lab[at] += (body * cover(-d - q * 0.62 * step(dark, 0.05, 0.9), 1.5))[..., None] * [-0.070, 0.003, -0.004]
            s.lab[at] += (body * cover(turned(lump(q * 0.42, q * 0.24, own + 1, 0.1, 3), 35, -q * 0.28, -q * 0.30)(a, b), 2))[..., None] * [0.022, 0, 0.004]; s.lay(at, body, height=0.6 + 0.35 * step(-d, 0, q * 0.7))
        sheets.append(s)
    return flatten(sheets, rows=True)


def dirt(v):
    s = dirt_sheets()[v]; return s.image, relief(s.height, 0.26, 1.0)


def smear(q, own):
    """Eine Verstreichung: flacher, gebogener Fladen. Ergebnis: Feld (a, b) -> (Abstand, Lauf -1..1 vom Ansatz zum Auslauf) und seine Reichweite."""
    r = rng([own, 3]); length, width, bend, turn = q * r.uniform(2.5, 3.3), q * r.uniform(1.25, 1.60), r.choice([-1, 1]) * r.uniform(0.08, 0.20), r.normal(14, 24); w = np.radians(turn); c, e = np.cos(w), np.sin(w); flip = r.choice([-1, 1])
    p = r.random() * 6.28; f = lambda a, b: ((np.abs(2 * a / length) ** 3.4 + np.abs(2 * b / (width * (1 + 0.10 * np.sin(a * 7 / length + p)))) ** 2.6) ** (1 / 2.9) - 1) * width / 2  # stumpfe Enden, Seiten leicht wellig
    def form(a, b): along, across = a * c - b * e, a * e + b * c; t = 2 * along / length; return f(along, across - bend * length * (t * t - 0.4)), t * flip
    high = width * 0.56 + abs(bend) * length * 0.45; return form, tuple(np.array([length * 0.54 * abs(c) + high * abs(e), length * 0.54 * abs(e) + high * abs(c)] * 2) + 0.012)


@lru_cache
def clay_sheets():
    """Feuchter Lehm, mit der Hand verstrichen: große glatte Fladen in alle Richtungen, jeder mit nur einer weichen Kante und einem Auslauf. Keine Striche."""
    sheets = []; base = ink(CLAY); under = base + [-0.090, 0.004, -0.012]; tones = [base + np.array(o) for o in ([-0.018, 0.0012, -0.0022], [0, 0, 0], [0.016, -0.0012, 0.0016])]
    for v in range(4):
        s = Sheet(CLAY, wobble=0.010, seed=17); s.height[:] = 0.4; items = scatter([(4, 0.200), (4, 0.135)], 21, v, gap=0.66, rim=1, reach=lambda q, own: smear(q, own)[1]); marks = balance(items, 9, 3)
        for i in shuffled(items):
            x, y, q, own, size, crosses = items[i]; r = rng(own); form, box = smear(q, own); at, a, b = s.window(x, y, box[0] + 0.03, box[1] + 0.03); d, t = form(a, b); gy, gx = np.gradient(d); sun = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9)
            dark, lit = np.clip(-sun, 0, 1), np.clip(sun, 0, 1); fade = (1 - step(t, -0.25, 0.95)) * (0.6 if crosses else 1); body = cover(d, 2) * fade; pen = s.pen[at]; c = tones[marks[i]]
            s.lay(at, cover(d - 0.026 * dark, 9) * 0.22 * fade, under); s.lay(at, cover(d - 0.0085 * dark * (0.4 + 0.8 * pen), 2) * step(dark, 0.15, 0.6) * fade * 0.75, under); s.lay(at, body, c)
            s.lab[at] += (body * cover(np.abs(d + 0.017) - 0.009, 6) * step(lit, 0.2, 0.8))[..., None] * [0.022, -0.0008, 0.0020]; s.lab[at] += (body * cover(-d - 0.030 * dark, 9))[..., None] * [-0.012, 0.0004, -0.0012]
            s.lay(at, body, height=0.45 + 0.25 * step(-d, 0, q * 0.5))
        sheets.append(s)
    return flatten(sheets)


def clay(v):
    s = clay_sheets()[v]; return s.image, relief(s.height, 0.28, 0.92)


# --- Stein ------------------------------------------------------------------------------------------------------------

BASE, JOINT = ink(STONE), ink("#4e474d")
GREYS = [BASE + np.array(v) for v in ([-0.048, 0.0036, -0.0105], [-0.018, 0.0012, -0.0036], [0.018, 0.0003, 0.0012], [0.046, 0.0010, 0.0046])]  # dunkel und kühl bis hell und warm
SLABS = {0: 0.8, 10: 0.8, 11: 0.7, 5: 0.8, 46: 0.9, 14: 0.9}  # von Hand ausgesucht. Anordnung: Kraft (die meisten ruhig, eine besonders)


def rock(r, rx, ry, turn=0.0, round_=0.007, corners=(5, 8)):
    """Umriss eines Steins: unregelmäßiges Vieleck. Dazu: wie weit es nach rechts und unten reicht."""
    n = int(r.integers(*corners)); w = (np.arange(n) + (r.random(n) - 0.5) * 0.8) * 2 * np.pi / n + r.random() * 6.28; k = 0.80 + 0.32 * r.random(n)
    ex = np.sign(np.cos(w)) * np.abs(np.cos(w)) ** 0.75 * rx * k; ey = np.sign(np.sin(w)) * np.abs(np.sin(w)) ** 0.75 * ry * k
    pts = np.stack([ex * np.cos(turn) - ey * np.sin(turn), ex * np.sin(turn) + ey * np.cos(turn)], 1)
    return polygon(pts, round_), np.abs(pts).max(0) + 0.03, pts


def slab_shape(q, own):
    """Ecken einer Platte und ihre Drehung."""
    r = rng([own, 5]); pts = rock(r, q * 1.32, q * 0.92)[2]; turn = r.normal() * 0.35; c, e = np.cos(turn), np.sin(turn); return pts @ np.array([[c, e], [-e, c]]), turn


def ridge(m, way1, way2, sign):
    """Knick durch eine Platte über den Punkt m: Feld < 0 auf der Schattenseite."""
    def side(way):
        n = np.array([-np.sin(np.radians(way)), np.cos(np.radians(way))]); n = n if n @ SUN > 0 else -n
        return lambda a, b: (a - m[0]) * n[0] + (b - m[1]) * n[1]
    f, g = side(way1), side(way2)
    return lambda a, b: np.maximum(f(a, b), g(a, b)) if sign > 0 else np.minimum(f(a, b), g(a, b))


def slab(s, p, grey, mood):
    """Eine Steinplatte: Fuge unten rechts, die auf der Hälfte des Umrisses ausläuft, ein Knick, Pinseltöne, Schattenband, manchmal gebrochene helle Oberkante."""
    x, y, q, own, size, seam_ = p; r = rng(own); pts, turn = slab_shape(q, own); at, a, b = s.window(x, y, *(np.abs(pts).max(0) + 0.05)); d = polygon(pts, 0.007)(a, b)
    warm = r.normal() * 0.5; c = BASE + (GREYS[grey] - BASE) * (0.75 if seam_ else mood) * (0.50, 0.95, 0.85)[size] + [0.003 * r.normal(), 0.0008 * warm, 0.0036 * warm]
    gy, gx = np.gradient(d); sun = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); dark, lit = np.clip(-sun, 0, 1), np.clip(sun, 0, 1); way = np.arctan2(b, a); pen = s.pen[at]; body = cover(d)
    run = step(np.sin(way + r.random() * 6.28) + 0.75 * np.sin(2 * way + r.random() * 6.28), -0.45, 0.55); k = 0.72 if seam_ else (1.05, 0.8, 0.6)[size] * (0.75 + 0.25 * mood); soft = min(k, 1); joint = JOINT + [0.045 * step(k, 0.75, 1.0), 0, 0]
    s.lay(at, cover(d - 0.024 * dark * run, 4) * 0.30 * k, joint); s.lay(at, cover(d - (0.001 + 0.0210 * k * dark ** 0.7 * run * (0.45 + 0.8 * pen))), joint); s.lay(at, body, c)
    s.lab[at] += (np.clip((a * SUN[0] + b * SUN[1]) / q, -1, 1) * 0.010 * body)[..., None] * [1, 0, 0.15]
    if size == 0 and not seam_ and grey > 1 and r.random() < 0.6 * mood:
        fold = ridge((r.normal(size=2) * 0.12 - [0.05, 0.10]) * q, r.uniform(-65, -15), r.uniform(120, 165), r.choice([-1, 1]))(a, b)
        s.lab[at] += (body * cover(fold, 1.5))[..., None] * [-0.022, 0.0006, -0.003]; s.lab[at] += (body * cover(np.abs(fold - 0.004) - 0.003 * (0.4 + pen)))[..., None] * [0.020, 0, 0.003]
    brush = np.degrees(-turn) + r.normal() * 8
    for i in range(int(3 + 60 * q * q)):
        g, far = r.random() * 6.28, q * np.sqrt(r.random()) * 0.95
        t = turned(dab(q * (0.7 + 0.7 * r.random()), q * (0.16 + 0.16 * r.random()), own + i), brush + r.normal() * 7, np.cos(g) * far * 1.1, np.sin(g) * far * 0.85)(a, b)
        s.lab[at] += (cover(t, 2.5) * body * r.choice([-1, 1]) * (0.009 + 0.007 * r.random()))[..., None] * [1, 0.02, 0.12]
    s.lab[at] += (body * cover(-d - (0.014 + 0.034 * r.random()) * min(1, q / 0.13) * dark * run, 1.5))[..., None] * [-0.048 * (0.35 + 0.65 * soft), 0.001, -0.007]
    if r.random() < 0.5 * mood and not seam_ and size < 2:
        edge, glow = 0.011 + 0.007 * np.sign(np.sin(way * 7 + r.random() * 6.28)) + 0.0015 * (np.sin(way * 5 + r.random() * 6) + np.sin(way * 9 + r.random() * 6)), [0.045, 0, 0.005]
    else: edge, glow = 0.0065, [0.006 + 0.014 * soft, 0, 0.002]
    s.lab[at] += (body * cover(-d - edge * lit * (0.6 + 0.6 * pen)) * step(pen + lit * 0.35, 0.40, 0.55))[..., None] * glow
    tilt = r.normal(size=2) * (0.4 if seam_ else 1.5); s.lay(at, body, height=0.55 - 0.20 * run * soft * (1 - step(-d, 0, 0.026)) + a * tilt[0] + b * tilt[1])


@lru_cache
def stone_sheets():
    """Fels aus übereinander liegenden Platten in vier Grautönen. Über den Rand ragen nur mittlere Platten: Kleine dort zählt man in jeder Reihe mit."""
    sheets = []
    for v, mood in SLABS.items():
        s = Sheet(STONE, wobble=0.005, seed=12); s.height[:] = 0.35; s.lab[:] = BASE + [-0.012, 0.0005, -0.002]; items = pave([(3, 0.23, False), (6, 0.15, True), (5, 0.09, False)], lambda q, own: slab_shape(q, own)[0], 28, v); greys = balance(items, 7, 4)
        for i in sorted(range(len(items)), key=lambda i: items[i][3] % 997 + (0 if items[i][5] else 299)): slab(s, items[i], greys[i], mood)  # Randplatten eher unten, in allen Fassungen gleich gereiht
        sheets.append(s)
    return flatten(sheets)


def stone(v):
    s = stone_sheets()[v]; return s.image, relief(s.height, 0.22, 1.0)


# --- Holz und Laub ------------------------------------------------------------------------------------------------------

@lru_cache
def bark_sheets():
    """Rinde: senkrechte Farbzungen, darin lange Risse mit Lichtkante."""
    sheets = []
    for v in range(4):
        s = Sheet(BARK, wobble=0.006, seed=15); s.height[:] = 0.7; tones = [tone(BARK, -0.03, 1.03, -5), tone(BARK, 0.0), tone(BARK, 0.028, 1.0, 4)]; line = tone(BARK, -0.175, 1.05, -22)
        f = warp(field(6, 151, v, 2, 0.2, (1, 0.17)), (noise(3, 152, 2) - 0.5) * 0.08, 0); s.lay(ALL, step(f, 0.61, 0.64), tones[2]); s.lay(ALL, 1 - step(f, 0.32, 0.35), tones[0])
        for x, y, q, own, size, _ in scatter([(5, 0.14), (7, 0.095), (6, 0.055)], 112, v, gap=0.74, reach=1.9):
            r = rng(own); L = q * 3.6; W = 0.012 + 0.17 * q; turn = 90 + r.normal() * 5; bend = r.normal() * 0.05; at, a, b = s.window(x, y, W + 0.05 + abs(bend) * L, L / 2 + 0.03); pen = s.pen[at]
            d = turned(spindle(L, W, bend=bend, belly=0.5, root=0.1, tip=2.0), turn, -L / 2 * np.cos(np.radians(turn)), L / 2 * np.sin(np.radians(turn)))(a, b)
            gy, gx = np.gradient(d); right = np.clip(gx / (np.hypot(gx, gy) + 1e-9), -1, 1)
            s.lay(at, cover(d - 0.014 * np.clip(-right, 0, 1)) * 0.9, tones[0] + [-0.035, 0, 0]); s.lay(at, cover(d - 0.013 * np.clip(right, 0, 1) * (0.5 + pen)), tones[2] + [0.035, 0, 0.01]); s.lay(at, cover(d), line, height=0.25)
        for x, y, q, own, size, _ in scatter([(12, 0.04)], 113, v, gap=1.2, reach=2):  # feine Fasern
            r = rng(own); L = q * (1.5 + 2 * r.random()); at, a, b = s.window(x, y, 0.02, L / 2 + 0.02); d = turned(spindle(L, 0.008, belly=0.5, root=0.1), 90 + r.normal() * 6, 0, L / 2)(a, b)
            s.lay(at, cover(d) * (s.height[at] > 0.6), tones[0] + [-0.03, 0, 0] if r.random() < 0.6 else tones[2] + [0.03, 0, 0.008])
        sheets.append(s)
    return flatten(sheets)


def log_side(v):
    s = bark_sheets()[v]; return s.image, relief(s.height, 0.3, 1.0)


@lru_cache
def ring_sheet(v):
    """Schnittfläche: innen runde, außen eckige Jahresringe, Trockenrisse, Rindenrand."""
    r = rng([16, v]); s = Sheet(WOOD, wobble=0.004, seed=16); cx, cy = 0.5 + r.normal(size=2) * 0.018; circle = np.hypot(X - cx, Y - cy)
    square = (np.abs(X - 0.5) ** 7 + np.abs(Y - 0.5) ** 7) ** (1 / 7); far = step(circle, 0.05, 0.48)
    rad = circle * (1 - far) + square * far + (noise(3, 161 + v, 2) - 0.5) * 0.10 * (0.25 + 0.75 * step(circle, 0, 0.3)) * (1 - step(square, 0.40, 0.47))
    s.lay(ALL, cover(rad - 0.27), tone(WOOD, -0.02, 1.05, -3)); s.lay(ALL, cover(rad - 0.14), tone(WOOD, -0.045, 1.08, -6)); light = tone(WOOD, 0.045, 0.95, 5)
    for i, e in enumerate((0.045, 0.085, 0.13, 0.165, 0.215, 0.262, 0.30, 0.345, 0.385)):
        w = (0.0038 + 0.004 * s.pen) * (1.2 if i % 3 == 1 else 0.8); s.lay(ALL, cover(np.abs(rad - e) - w) * step(noise(5, 170 + i + 20 * v, 1), 0.36, 0.46), tone(WOOD, -0.06, 1.1, -7) if i % 3 else tone(WOOD, -0.10, 1.1, -11))
        s.lay(ALL, cover(np.abs(rad - e - 0.012) - 0.0035) * step(noise(5, 190 + i + 20 * v, 1), 0.5, 0.6), light)
    s.lay(ALL, cover(circle - 0.018), tone(WOOD, -0.12, 1.1, -12))
    for i in range(5):  # Trockenrisse
        turn = 72 * (i + r.random() * 0.7); L = 0.10 + 0.13 * r.random(); q = 0.06 + 0.2 * r.random() + L; c, d = np.cos(np.radians(turn)), np.sin(np.radians(turn))
        s.lay(ALL, cover(turned(spindle(L, 0.018, bend=r.normal() * 0.1, belly=0.2, root=0.2), turn + 180, c * q, -d * q)(X - cx + s.wx, Y - cy + s.wy)), tone(WOOD, -0.20, 1.05, -18))
    rim = square + (noise(9, 180, 2) - 0.5) * 0.030 * (1 - step(square, 0.46, 0.5)) - 0.428; s.lay(ALL, cover(-rim - 0.014), light)
    s.lay(ALL, cover(-rim), tone(BARK, -0.175, 1.05, -22)); s.lay(ALL, cover(-rim + 0.010), tone(BARK, 0.0)); s.lay(ALL, cover(-rim + 0.010) * cover(rim - 0.026), tone(BARK, 0.04, 1.0, 4)); s.lay(ALL, cover(-rim + 0.055), tone(BARK, -0.03, 1.03, -5))
    s.height[:] = 0.5 + 0.25 * step(rim, 0, 0.02); return s


def log_top(v):
    s = ring_sheet(v); return s.image, relief(s.height, 0.3, 1.0)


def leaf(s, x, y, angle, length, width, bend, colour, line, split, rib=True):
    """Ein Blatt: zwei Hälften (hell und dunkel), Mittelrippe, Umriss."""
    a = np.radians(angle); c, d = np.cos(a), np.sin(a); reach = 0.025 + abs(bend) * length
    at, u, v = s.window(x + c * length / 2, y - d * length / 2, (abs(c) * length + abs(d) * width) / 2 + reach, (abs(d) * length + abs(c) * width) / 2 + reach)
    u = u + c * length / 2; v = v - d * length / 2; along, across = u * c - v * d, u * d + v * c; t = np.clip(along / length, 0, 1); mid = across - bend * length * t * t
    f = spindle(length, width, bend=bend, belly=0.42, root=0.12, tip=1.7)(along, across); body, _ = s.piece(at, f, colour, line, line=(0.002, 0.009))
    s.lay(at, body * cover(mid * (1 if d * SUN[0] + c * SUN[1] > 0 else -1)), colour + [-split, 0.004, -0.006])  # die Hälfte, die von der Sonne weg zeigt
    if rib: s.lay(at, body * cover(np.abs(mid) - 0.0034 * (1.1 - t)) * step(0.92 - t, 0, 0.1), colour + [0.045, -0.002, 0.012])
    s.lay(at, body, height=0.45 + 0.35 * step(-f, 0, width * 0.4) - 0.1 * cover(np.abs(mid) - 0.004))


def lch(lightness, chroma, hue): return np.array([lightness, chroma * np.cos(np.radians(hue)), chroma * np.sin(np.radians(hue))])


FOLIAGE = [lch(0.396, 0.088, 150), lch(0.462, 0.110, 146), lch(0.528, 0.129, 142), lch(0.593, 0.142, 137)]  # Laub von der Tiefe (kühl) nach vorne (warm)


def twig(q, own):
    """Hängender Zweig aus drei bis fünf Blättern: Liste (x, y, Winkel, Länge, Breite, Biegung) um seine Mitte."""
    r = rng([own, 4]); n = int(r.integers(3, 6)); down = -90 + r.normal() * 42; spread = 40 + 14 * r.random(); out = []
    for j in sorted(range(n), key=lambda j: -abs(j - (n - 1) / 2)):
        p = j - (n - 1) / 2; w = down + p * spread + r.normal() * 7; a, c = np.radians(down), np.radians(w)
        out.append((0.012 * np.cos(c) - 0.07 * np.cos(a), 0.07 * np.sin(a) - 0.012 * np.sin(c), w, 0.200 * (1 - 0.12 * abs(p)) * (0.85 + 0.25 * r.random()), 0.105 * (0.85 + 0.25 * r.random()), r.normal() * 0.12))
    return out


def twig_box(q, own):
    x = []; y = []
    for dx, dy, w, length, width, bend in twig(q, own):
        c, e = np.cos(np.radians(w)), np.sin(np.radians(w))
        for t, k in ((0, 0), (0.4, 0.5), (0.4, -0.5), (0.75, 0.3), (0.75, -0.3), (1, 0)): u, v = t * length, k * width + bend * length * t * t; x.append(dx + u * c + v * e); y.append(dy - u * e + v * c)
    return -min(x), -min(y), max(x) + 0.008, max(y) + 0.012


@lru_cache
def leaf_sheets():
    """Dichtes Laub in drei Lagen: hinten matt und kühl, vorne hell und warm. Am Blockrand geht es unverändert weiter: gleich dicht, gleich hell, gleich
    scharf. Zweige, die über den Rand reichen, sind in allen Fassungen gleich, darüber liegen die eigenen."""
    sheets = []
    for v in range(5):
        s = Sheet(LEAF, wobble=0.004, seed=14); s.lab[:] = FOLIAGE[0]; s.height[:] = 0.2
        for i, (count, size, gap, seed, split, line, vary) in enumerate(((24, 0.115, 0.70, 8041, 0.018, -0.020, 0.016), (12, 0.130, 0.80, 5710, 0.040, -0.045, 0.016), (8, 0.135, 0.84, 6634, 0.046, -0.020, 0.010))):
            items = scatter([(count, size)], seed, v, gap=gap, reach=twig_box); marks = balance(items, 4 + i, 3)
            for k in sorted(shuffled(items), key=lambda k: not items[k][5]):
                x, y, q, own, _, crosses = items[k]; r = rng(own); m = 0 if crosses and i == 2 else marks[k] - 1; colour = FOLIAGE[1 + i] + [vary * m, -0.0015 * m, 0.004 * m]
                for dx, dy, w, length, width, bend in twig(q, own): leaf(s, x + dx, y + dy, w, length, width, bend, colour + [0.008 * r.normal(), 0, 0], FOLIAGE[0] + [line, 0, 0], split, i > 0)
        sheets.append(s)
    for s in flatten(sheets, rows=True): soft = blur(s.lab[..., 0], 0.028); s.lab[..., 0] -= 0.50 * (soft - soft.mean())  # helle Zweige auf dunklem Grund flimmern sonst in der Karte
    return sheets


def leaves(v):
    s = leaf_sheets()[v]; return s.image, relief(s.height, 0.35, 0.95)


# --- Erze: alle im selben Stein, jedes mit eigener Form -------------------------------------------------------------------

DEEP = ink("#463d45")  # Schlagschatten im Stein


def pocket(s, holes):
    """Mulden im Stein, in denen das Erz sitzt: holes = Liste (x, y, rx, ry, Zufallszahl). Schatten liegt links oben, Licht rechts unten."""
    d = np.full((N, N), 9.0)
    for x, y, rx, ry, own in holes: d = np.minimum(d, rock(rng(own), rx, ry, rng(own).normal() * 0.4, 0.012, (6, 9))[0](X - x + s.wx, Y - y + s.wy))
    gy, gx = np.gradient(d); sun = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); lit, dark = np.clip(sun, 0, 1), np.clip(-sun, 0, 1); body = cover(d)
    s.lay(ALL, cover(d - 0.010 * dark), tone(STONE, 0.05, 1.0, 5)); s.lay(ALL, cover(d - 0.0015 - 0.007 * lit), JOINT); s.lay(ALL, body, tone(STONE, -0.085, 1.5, -20), height=0.15); s.lay(ALL, body * cover(-d - 0.030 * lit), tone(STONE, -0.135, 1.6, -30))


def chunk(s, x, y, angle, pts, colour, line, faces=(), width=(0.005, 0.011), cast=0.45, height=0.9, rough=0.3, r=0.004):
    """Kantiges Stück: Umriss pts im eigenen Maß (a = Längsachse, b = quer), faces = [(Feld(a, b) negativ = drin, Farbe)]."""
    ang = np.radians(angle); c, e = np.cos(ang), np.sin(ang); p = np.asarray(pts, float)
    at, u, v = s.window(x, y, np.abs(p[:, 0] * c + p[:, 1] * e).max() + 0.05, np.abs(p[:, 1] * c - p[:, 0] * e).max() + 0.05); a, b = u * c - v * e, u * e + v * c; d = polygon(p, r)(a, b)
    body, _ = s.piece(at, d, colour, line, line=width, cast=(DEEP, 0.03, cast))
    for f, face in faces: s.lay(at, body * cover(f(a, b)), face)
    s.lay(at, body, height=height, rough=rough); return at, a, b, body


def crystal(s, x, y, angle, L, W, own):
    r = rng(own); tip = W * (0.75 + 0.35 * r.random()); k = (r.random() - 0.5) * 0.3 * W; e = W * (0.02 + 0.16 * r.random()); ridge = lambda a, b: b - e * (L - a) / tip - k * (1 - (L - a) / tip)
    at, a, b, body = chunk(s, x, y, angle, [(0, -W * .42), (L - tip, -W * .5), (L, k), (L - tip * 0.72, W * .5), (0, W * .42)], ink("#52c9d9"), ink("#0f5f74"), [
        (lambda a, b: e - b, ink("#2a9db8")), (lambda a, b: b + W * 0.27, ink("#9cecef")), (lambda a, b: np.maximum(ridge(a, b), (L - tip) - a), ink("#d9fcf7")),
        (lambda a, b: np.maximum(-ridge(a, b), (L - tip * (0.95 - 0.23 * (b - e) / (W * .5 - e))) - a), ink("#5fd3e0"))], width=(0.006, 0.011), rough=0.25)
    s.lay(at, body * cover(np.abs(b - e) - 0.003) * cover(a - (L - tip)), ink("#c9f7f4"))


def crystal_ore(v):
    s = copy.deepcopy(stone_sheets()[v]); r = rng([201, v]); x, y = 0.5 + r.normal() * 0.03, 0.76 + r.normal() * 0.01
    s.lay(ALL, 0.5 * np.exp(-((X - x) ** 2 + (Y - y + 0.24) ** 2) / 0.055) * inside(0.1), ink("#63c8d2")); pocket(s, [(x, y - 0.02, 0.33, 0.11, 7 + v)])
    n = 5; angles = np.linspace(152, 28, n) + r.normal(size=n) * 7; sizes = np.array([0.25, 0.36, 0.50, 0.38, 0.27]) * (0.9 + 0.2 * r.random(n))
    if v % 2: angles, sizes = angles + 6, sizes[[1, 0, 2, 4, 3]] * [0.8, 1, 1, 1, 0.9]  # außen kürzer, sonst ragt die Spitze über den Blockrand
    for j in sorted(range(n), key=lambda j: sizes[j] if j != 2 else 9): crystal(s, x + (j - 2) * 0.055, y + abs(j - 2) * 0.012, angles[j], sizes[j], 0.085 + 0.145 * sizes[j], int(r.integers(1 << 30)))
    for j in range(4):  # Splitter am Fuß
        q = 0.022 + 0.014 * r.random(); chunk(s, x + (j - 1.5) * 0.15 + r.normal() * 0.02, y + 0.07 + r.normal() * 0.012, r.random() * 360, [(-q * 1.3, -q * .6), (q * .6, -q * .8), (q * 1.4, q * .1), (0, q * .8)], ink("#52c9d9"), ink("#0f5f74"), [(lambda a, b: b, ink("#a9f0f0"))], width=(0.005, 0.008), rough=0.25)
    return s.image, relief(s.height, 0.22, s.rough)


def flint(v):
    """Drei bis vier große Knollen dicht beieinander: helle Rinde, innen fast schwarz, in Flächen geschlagen."""
    s = copy.deepcopy(stone_sheets()[v]); r = rng([211, v]); n = (4, 3, 4)[v]; turn = r.random() * 6.28; far = 0.215 if n == 4 else 0.185; spots = []
    for j in range(n): w = turn + (j + r.normal() * 0.10) * 6.28 / n; spots.append((0.5 + np.cos(w) * far, 0.5 + np.sin(w) * far * 0.95, (0.190 if n == 4 else 0.225) * r.uniform(0.88, 1.10), int(r.integers(1 << 30))))
    for x, y, q, own in spots:
        r = rng(own); m = int(r.integers(5, 8)); w = (np.arange(m) + (r.random(m) - 0.5) * 0.6) * 2 * np.pi / m + r.random() * 6.28; k = 0.86 + 0.24 * r.random(m); p = np.stack([np.cos(w) * q * 1.12 * k, np.sin(w) * q * 0.92 * k], 1)
        inner = p * r.uniform(0.77, 1.02, m)[:, None] + r.uniform(-0.05, 0.02, 2) * q; top = p * 0.42 + np.array([r.uniform(-0.22, 0.02), r.uniform(-0.20, 0.02)]) * q; faces = [(polygon(inner, 0.002), ink("#23242e"))]
        for a, b, c, d in zip(inner, np.roll(inner, -1, 0), np.roll(top, -1, 0), top):  # schräge Flächen, je nach Richtung hell oder dunkel
            out = np.array([(b - a)[1], -(b - a)[0]]); out = out / np.hypot(*out); out = out if out @ (a + b) > 0 else -out; g = out @ SUN
            faces.append((polygon([a, b, c, d], 0.0005), ink("#23242e") + (ink("#69748a") - ink("#23242e")) * np.clip(g * 0.85 + 0.12 + r.normal() * 0.06, 0, 1) if g > -0.1 else ink("#16161f")))
        plate = polygon(top, 0.002); faces += [(plate, ink("#3a3e4b")), (lambda a, b, plate=plate: np.maximum(plate(a, b), -0.0055 - plate(a, b)) + 0.012 * step(a * 0.6 + b * 0.8, -0.03, 0.02), ink("#8f9bb0"))]
        at, a, b, body = chunk(s, x, y, 0, p, ink("#c6bca8"), ink("#2c2529"), faces, width=(0.006, 0.013), rough=0.9, r=0.008)
        shade = cover(-polygon(p, 0.008)(a, b) - 0.014 * step(a * 0.62 + b * 0.78, 0.0, q * 0.7)) * body * cover(-polygon(inner, 0.002)(a, b)); s.lay(at, shade * 0.85, ink("#948a7b"))
        s.lay(at, body * cover(polygon(inner)(a, b)), rough=0.28)
    return s.image, relief(s.height, 0.22, s.rough)


def copper_ore(v):
    """Pralle Knollen aus gediegenem Kupfer in Mulden, Grünspan nur in den Fugen zwischen den Buckeln."""
    s = copy.deepcopy(stone_sheets()[v]); groups = scatter([(2, 0.200), (1, 0.155), (2, 0.075)], 223, v + 1, gap=0.86, rim=9, reach=1.22); pocket(s, [(x, y, q * 1.28, q * 1.12, own) for x, y, q, own, size, _ in groups if size < 2])
    for x, y, q, own, size, _ in groups:
        r = rng(own); n = [4, 4, 2][size]; turn = r.random() * 6.28; whole = np.zeros((N, N))
        for j in range(n):  # Klumpen, der größte zuletzt
            last = j == n - 1; k = q * (0.68 if last else 0.50) * (0.9 + 0.2 * r.random()); far = 0 if last else q * 0.60; w = turn + j * 6.28 / max(n - 1, 1); px, py = x + np.cos(w) * far, y + np.sin(w) * far * 0.85
            at, a, b = s.window(px, py, k * 1.5 + 0.04); d = turned(lump(k * 1.10, k * 0.92, own + j, 0.09, 4), r.normal() * 40)(a, b)
            body, _ = s.piece(at, d, ink("#ec8a4c"), ink("#4f1d18"), line=(0.005, 0.012), cast=(DEEP, 0.028, 0.5), shade=(ink("#b04a28"), k * 0.62, 1), light=(ink("#ffb878"), k * 0.42, 1)); s.lay(at, body, height=0.6 + 0.4 * step(-d, 0, k * 0.9), rough=0.42)
            whole[at] = np.maximum(whole[at], body); s.lay(at, cover(turned(lump(k * 0.20, k * 0.11, own + 9 + j, 0.05, 2), 35, -k * 0.34, -k * 0.40)(a, b)), ink("#ffe6c4"))
        for j in range([2, 2, 1][size]):
            w = turn + (j * (2 if n > 2 else 1) + 0.5) * 6.28 / max(n - 1, 1); k = q * (0.46, 0.27)[j]; at, a, b = s.window(x + np.cos(w) * q * 0.66, y + np.sin(w) * q * 0.58, k * 1.9 + 0.02); f = turned(lump(k * 1.25, k * 0.62, own + 20 + j, 0.14, 4), -np.degrees(w)); d = f(a, b); on = whole[at]
            s.lay(at, cover(d - 0.007) * on, ink("#1f5a55")); s.lay(at, cover(d) * on, ink("#4fae98"), rough=0.85); s.lay(at, cover(f(a + 0.011, b + 0.014) + k * 0.10) * cover(d) * on, ink("#8edcc0"))
    return s.image, relief(s.height, 0.22, s.rough)


def tin_ore(v):
    s = copy.deepcopy(stone_sheets()[v])
    for x, y, q, own, size, _ in scatter([(3, 0.16), (3, 0.085)], 231, v + 1, gap=1.0, rim=9, reach=1.25):  # Fächer aus kurzen Nadeln
        r = rng(own); n = [5, 3][size]; turn = r.random() * 360; fx, fy = x - np.cos(np.radians(turn)) * q * 0.85, y + np.sin(np.radians(turn)) * q * 0.85
        for j in sorted(range(n), key=lambda j: -abs(j - (n - 1) / 2)):
            p = j - (n - 1) / 2; L = q * 1.75 * (1 - 0.10 * abs(p)) * (0.85 + 0.25 * r.random()); W = 0.032 + 0.095 * q; angle = turn - p * 21 + r.normal() * 4; g = -1 if np.cos(np.radians(angle - 90)) > 0 else 1
            chunk(s, fx, fy, angle, [(L * 0.16, -W * .45), (L - W * .45, -W * .5), (L, -W * .1), (L - W * .2, W * .5), (L * 0.16, W * .45)], ink("#cfd5da"), ink("#484a5c"), [(lambda a, b: g * b + W * 0.05, ink("#f1f2ed")), (lambda a, b: W * 0.24 - g * b, ink("#949cae"))], width=(0.0045, 0.009), rough=0.35, cast=0.4)
    return s.image, relief(s.height, 0.22, s.rough)


#        je Fassung die Adern, je Ader ihre Knoten (x, y, halbe Dicke): alles läuft in eine Hauptrichtung, sonst sieht es nach Tieren oder Zweigen aus
VEINS = ((((0.10, 0.80, 0), (0.22, 0.72, 0.077), (0.35, 0.60, 0.151), (0.47, 0.55, 0.068), (0.61, 0.42, 0.168), (0.75, 0.33, 0.060), (0.89, 0.21, 0)), ((0.17, 0.44, 0), (0.30, 0.34, 0.078), (0.47, 0.20, 0)), ((0.55, 0.78, 0), (0.69, 0.68, 0.068), (0.84, 0.57, 0))),
         (((0.10, 0.15, 0), (0.28, 0.27, 0.066), (0.45, 0.41, 0.165), (0.60, 0.50, 0.066), (0.74, 0.62, 0.118), (0.90, 0.80, 0)), ((0.09, 0.50, 0), (0.24, 0.60, 0.080), (0.38, 0.70, 0.046), (0.53, 0.87, 0)), ((0.55, 0.13, 0), (0.71, 0.25, 0.064), (0.89, 0.43, 0))),
         (((0.29, 0.90, 0), (0.34, 0.77, 0.072), (0.42, 0.60, 0.156), (0.50, 0.45, 0.072), (0.58, 0.30, 0.142), (0.67, 0.10, 0)), ((0.47, 0.53, 0.052), (0.62, 0.49, 0.044), (0.75, 0.40, 0.064), (0.89, 0.29, 0)), ((0.13, 0.58, 0), (0.19, 0.42, 0.072), (0.27, 0.22, 0)), ((0.62, 0.86, 0), (0.70, 0.75, 0.064), (0.81, 0.61, 0))),
         (((0.10, 0.52, 0), (0.24, 0.40, 0.150), (0.40, 0.45, 0.060), (0.55, 0.33, 0.120), (0.70, 0.36, 0.052), (0.90, 0.22, 0)), ((0.24, 0.78, 0), (0.38, 0.70, 0.075), (0.52, 0.74, 0.048), (0.67, 0.62, 0.130), (0.80, 0.62, 0.050), (0.92, 0.52, 0))))
RUST, STEEL = [ink(c) for c in ("#a5513a", "#7d3b2d", "#5b2b25", "#3b1d1b")], [ink(c) for c in ("#b2bec6", "#7c8894")]


def iron_ore(v):
    """Kantige Rostadern, in den Stein eingelassen: dicke Knoten, dünne Hälse, die Spitzen laufen in feine Risse aus. Je Bild zwei bis drei stahlgraue Flächen."""
    s = copy.deepcopy(stone_sheets()[v]); r = rng([(3, 4, 2, 13)[v], v]); U, V = X + s.wx, Y + s.wy; d = np.full((N, N), 9.0); split = d.copy(); facets = []; line = ink("#2c1916"); across = lambda w: np.array([-w[1], w[0]])
    def crack(end, w, long, thick):
        a, b, c = end - w * 0.02, end + w * long * 0.45 + across(w) * r.normal() * long * 0.15, end + w * long + across(w) * r.normal() * long * 0.35; e = across(w) * thick
        return np.minimum(split, polygon([a + e, b + e * 0.7, c, b - e * 0.7, a - e])(U, V))
    for nodes in VEINS[v]:
        p = np.array(nodes); p = np.insert(p, range(1, len(p)), [[*(a + (b - a) * r.uniform(0.40, 0.60))[:2], np.sqrt(max(a[2], 0.012) * max(b[2], 0.012)) * r.uniform(0.85, 1.35)] for a, b in zip(p, p[1:])], 0); m = len(p)
        t = np.gradient(p[:, :2], axis=0); t /= np.hypot(*t.T)[:, None]; n = np.stack([t[:, 1], -t[:, 0]], 1); n *= np.sign((n @ SUN).sum()); wide = p[:, 2:]; lean = t * wide * r.uniform(-0.45, 0.45, (m, 1))
        up, low = (p[:, :2] + (n * wide * r.uniform(0.80, 1.20, (m, 1)) + lean) * k for k in (1, -1)); crest = p[:, :2] + n * wide * np.where(np.arange(m) % 2, 1, -1)[:, None] * r.uniform(0.15, 0.60, (m, 1))  # Kante oben und unten, der Grat springt hin und her
        d = np.minimum(d, polygon(np.r_[up, low[::-1]], 0.001)(U, V)); split = crack(up[-1], t[-1], 0.075, 0.004)
        if not nodes[0][2]: split = crack(up[0], -t[0], 0.075, 0.004)
        for i in range(1, m - 1):  # an den Knoten hin und wieder ein Zacken, spitz zur Laufrichtung
            for edge in (up, low):
                if wide[i] < 0.08 or r.random() < 0.7: continue
                o = (edge[i] - crest[i]) / np.hypot(*(edge[i] - crest[i])); w = o * 0.42 + t[i] * r.choice([-1, 1]); w /= np.hypot(*w); k = np.sign(t[i] @ w); tip = edge[i] + w * r.uniform(0.07, 0.115)
                spike = np.array([edge[i] - o * 0.012 - t[i] * k * 0.014, tip, edge[i] - o * 0.03 + t[i] * k * 0.034]); d = np.minimum(d, polygon(spike, 0.0005)(U, V)); facets.append((spike, o, False)); split = crack(tip, w, 0.05, 0.003)
        for a, b, c, e, f, g in zip(up, up[1:], crest, crest[1:], low, low[1:]): facets += [(np.array(q), away, core) for q, away, core in (([a, b, e], (a + b) / 2 - e, False), ([a, e, c], a - (c + e) / 2, False), ([c, e, f], f - (c + e) / 2, len(nodes) > 3), ([e, g, f], (f + g) / 2 - e, False))]
    s.lay(ALL, np.roll(cover(split), (N // 128, N // 128), (0, 1)) * 0.45, tone(STONE, 0.05, 1.0, 5)); s.lay(ALL, cover(split), JOINT - [0.05, 0, 0], height=0.2)
    gy, gx = np.gradient(d); sun = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); lit, dark = np.clip(sun, 0, 1), np.clip(-sun, 0, 1); body = cover(d)
    s.lay(ALL, cover(d - 0.0095 * dark), tone(STONE, 0.055, 1.0, 5)); s.lay(ALL, cover(d - 0.0022 - 0.005 * lit * (0.4 + 0.9 * s.pen)), line); s.lay(ALL, body, RUST[2], height=0.32, rough=0.6)
    size = [abs((q[1] - q[0]) @ across(q[2] - q[0])) * core for q, _, core in facets]; shiny = []  # Glanz sitzt unter dem Grat der Hauptadern: auf den Spitzen sähe er aus wie Schnee, in einem kleinen Stück wie ein Auge
    for k in np.argsort(size)[::-1]:
        if len(shiny) < 3 and size[k] > 0.4 * max(size) and all(np.hypot(*(facets[k][0] - facets[j][0]).mean(0)) > 0.20 for j in shiny): shiny.append(k)
    for k, (q, away, _) in enumerate(facets):
        on = body * cover(polygon(q, 0.0012)(U, V)); mark = int(np.clip((1 - away @ SUN / np.hypot(*away)) * 1.6 + 0.35 + r.normal() * 0.5, 0, 3)); near, far = np.sort(q @ SUN)[[0, -1]]
        if k in shiny: s.lay(ALL, on, STEEL[1], height=0.45, rough=0.22); s.lay(ALL, on * cover(np.abs(U * SUN[0] + V * SUN[1] - near - (far - near) * 0.62) - (far - near) * 0.17), STEEL[0])
        else: s.lay(ALL, on, RUST[mark] + [r.normal() * 0.006, 0, 0], height=0.45 - 0.05 * mark)
    s.lay(ALL, body * cover(-d - 0.012 * lit) * 0.62, line)  # Schatten der Steinkante, die Ader liegt tiefer
    return s.image, relief(s.height, 0.22, s.rough)


SULFUR = [ink(c) for c in ("#fff270", "#f7e03e", "#debd30", "#b4842a")]  # die dunklen Töne sind Ocker: im blauen Schatten würde reines Gelb oliv
LUMPS = (((2, 0.235), (1, 0.180)), ((3, 0.212),), ((2, 0.245),))  # je Fassung Zahl und Größe der Klumpen


def sulfur_ore(v):
    """Zwei bis drei große Klumpen aus dicken, kantigen Doppelpyramiden, die größte vorn."""
    s = copy.deepcopy(stone_sheets()[v])
    for x, y, q, own, *_ in scatter(LUMPS[v], 254, v + 1, gap=0.95, rim=9, reach=1.08):
        r = rng(own); n = 5 if q > 0.17 else 4; around = r.random() * 6.28 + np.arange(n) * 6.28 / n + r.normal(size=n) * 0.16; parts = []
        for w, far, k in [*sorted(zip(around, r.uniform(0.42, 0.60, n), r.permutation(np.linspace(0.62, 1.10, n))), key=lambda p: p[2]), (r.random() * 6.28, 0.10, 1.12)]:
            angle = -w + r.normal() * 0.35 if far > 0.1 else r.uniform(0.35, 1.2) + 1.57 * r.integers(2); L = q * 1.36 * k; W = L * r.uniform(0.68, 0.82); e = r.uniform(0.86, 1.14, 3); belly = r.uniform(-0.08, 0.10); c, z = np.cos(angle), np.sin(angle)
            parts.append(np.array([(-0.5, -0.04), (-0.40, -0.23), (belly - 0.02, -0.5 * e[0]), (0.40, -0.17 * e[2]), (0.5, 0.06), (belly + 0.05, 0.5 * e[1]), (-0.42, 0.11), (belly + 0.02, 0.04)]) * [L, W] @ [[c, -z], [z, c]] + np.array([np.cos(w), np.sin(w) * 0.92]) * far * q)
        corners = np.concatenate(parts) + (x, y); x, y = (x, y) + np.maximum(0.035 - corners.min(0), 0) - np.maximum(corners.max(0) - 0.950, 0)  # so weit nach innen, dass er den Blockrand nicht berührt
        for p in parts:
            tail, a0, up, blunt, tip, down, a1, mid = p; faces = []
            for q in ([tail, a0, up, mid], [up, blunt, tip, mid], [tail, mid, down, a1], [mid, tip, down]): g = np.mean(q, 0) - mid; faces.append((polygon(q, 0.0006), SULFUR[int(np.clip((1 - g @ SUN / np.hypot(*g)) * 2, 0, 3))]))
            at, a, b, body = chunk(s, x, y, 0, p[:7], SULFUR[2], ink("#5a340f"), faces, width=(0.005, 0.012), rough=0.35, r=0.002)
            ridge = max((tail, up, tip, down), key=lambda c: (c - mid) @ SUN / np.hypot(*(c - mid))); s.lay(at, body * cover(polygon([mid, ridge], 0.0022)(a, b)) * 0.9, ink("#fffbd0"))
    return s.image, relief(s.height, 0.22, s.rough)


# --- Alles malen ----------------------------------------------------------------------------------------------------------

BLOCKS = {"grass_top": (grass_top, 6), "grass_side": (grass_side, 5), "dirt": (dirt, 5), "stone": (stone, len(SLABS)), "log_side": (log_side, 4), "log_top": (log_top, 2), "leaves": (leaves, 5), "clay": (clay, 4),
          "flint": (flint, 3), "copper_ore": (copper_ore, 3), "tin_ore": (tin_ore, 3), "iron_ore": (iron_ore, len(VEINS)), "crystal_ore": (crystal_ore, 3), "sulfur_ore": (sulfur_ore, 3)}
JOBS = [["stone", "flint", "copper_ore", "tin_ore", "iron_ore", "crystal_ore", "sulfur_ore"], ["dirt", "grass_side"], ["leaves"], ["grass_top"], ["log_side", "log_top"], ["clay"]]  # was sich Zwischenstände teilt, malt derselbe Prozess


CUBES = {  # Würfel fürs Inventar: Flächen oben, vorn, rechts als Ausschnitte aus den Blättern des genannten Block-Bilds
    "dirt": ("dirt", lambda: ([ausschnitt(s, wo) for s, wo in zip(dirt_sheets()[2::2] + dirt_sheets()[:1], ((0.615, 0.515), (0.61, 0.495), (0.04, 0.98)))], {})),  # so liegen je zwei Kiesel in jeder Fläche
    "clay": ("clay", lambda: ([ausschnitt(s) for s in clay_sheets()[:3]], dict(kerben=FINGER, tief=0.02, rund=0.13, hell=0.60, hub=0.58, gloss=0.12, tight=6))),
    "stone": ("stone", lambda: ([ausschnitt(s) for s in stone_sheets()[:3]], dict(tief=0.035))),
    "wood": ("log_side", lambda: ([ausschnitt(ring_sheet(0), wie=1.0), ausschnitt(bark_sheets()[0], wie=0.7), ausschnitt(bark_sheets()[2], (0.3, 0.5), 0.7)], dict(tief=0.022, dirt=0.15, hell=0.54, hub=0.62)))}


def paint(job):
    """Block-Bilder malen, die sich Zwischenstände teilen. items: Ordner für die Würfel, die dazu gehören, oder None."""
    folder, items, names = job; out = []
    for name in names:
        make, count = BLOCKS[name]; tiles = [make(v) for v in range(count)]
        save(f"{folder}/{name}.png", [t[0] for t in tiles]); save(f"{folder}/{name}_n.png", [t[1] for t in tiles])
        out.append(f"{name}: {count} Fassungen, Naht {max(seam(t[0]) for t in tiles):.2f}, Gitter {grid([t[0] for t in tiles]):.4f}")
    for cube, (source, sides) in CUBES.items():
        if items and source in names: faces, extra = sides(); wuerfel(f"{items}/{cube}.png", faces, **extra); out.append(f"Würfel {cube}")
    return "\n".join(out)


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__)) + "/../../assets/"; names = sys.argv[1:]; folder = names.pop(0) if names and "/" in names[0] else here + "blocks"; os.makedirs(folder, exist_ok=True); start = time.time()
    jobs = [(folder, here + "items" if folder == here + "blocks" else None, [n for n in job if not names or n in names]) for job in JOBS]
    with Pool(2) as pool:
        for text in pool.imap_unordered(paint, [j for j in jobs if j[2]], chunksize=1): print(text, flush=True)
    print(f"{time.time() - start:.1f} s")
