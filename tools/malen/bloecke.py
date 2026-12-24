"""Malt alle Block-Bilder im Stil „Illustration“: klare Farbflächen, getuschte Umrisse in dunkleren Farbtönen, Licht von links oben.
bloecke.py <ausgabeordner> [namen …]: <name>.png (Farbe) und <name>_n.png (Relief), je 256 breit, Fassungen untereinander."""
import copy, os, sys, time
from functools import lru_cache
from multiprocessing import Pool
from malkasten import *

GRASS, DIRT, STONE, BARK, WOOD, LEAF, CLAY = "#68a044", "#96694a", "#959089", "#7a5a45", "#cfa06a", "#3f8a45", "#cf9b7b"
ALL = np.s_[:, :]
Y, X = np.mgrid[0:N, 0:N] / N


def ink(text): return oklab(rgb(text))


def field(count, seed, variant=0, octaves=2, margin=0.22, stretch=(1, 1)):
    """Weiche Flecken 0..1, am Rand in allen Fassungen gleich."""
    a = noise(count, seed, octaves, stretch=stretch)
    return levels(a if variant == 0 else blend_inside(a, noise(count, seed + 100 * variant, octaves, stretch=stretch), margin), 0.28, 0.72)


def at_point(f, x, y): return f[int(y * N) % N, int(x * N) % N]


def shuffled(items): return sorted(range(len(items)), key=lambda i: items[i][3] % 997)  # Malreihenfolge, am Rand in allen Fassungen gleich


# --- Gras -------------------------------------------------------------------------------------------------------------

def blade(s, x, y, angle, length, width, bend, colour, line, rank, fade=0.35):
    """Ein Grashalm, der Fuß läuft in den Boden aus."""
    a = np.radians(angle); c, d = np.cos(a), np.sin(a); reach = 0.02 + abs(bend) * length
    at, u, v = s.window(x + c * length / 2, y - d * length / 2, abs(c) * length / 2 + reach, abs(d) * length / 2 + reach)
    f = turned(spindle(length, width, bend=bend, belly=0.34, root=0.3), angle, -c * length / 2, d * length / 2)(u, v)
    t = np.clip((u * c - v * d) / length + 0.5, 0, 1); soft = step(t, 0, fade)
    body, _ = s.piece(at, f, colour, line, line=(0.0, 0.0085), alpha=soft, rank=rank + t)
    s.lay(at, body, height=0.10 + 0.32 * t)


@lru_cache
def grass_sheets():
    sheets = []
    for v in range(4):
        s = Sheet(GRASS, wobble=0.004, seed=11)
        for seed, level, colour in ((61, 0.60, tone(GRASS, -0.016, 1.0, 4)), (63, 0.60, tone(GRASS, 0.014, 1.02, -3))): s.lay(ALL, step(field(2, seed, v), level, level + 0.08), colour)
        tones = [tone(GRASS, -0.022, 1.0, 4), tone(GRASS, 0.003), tone(GRASS, 0.024, 1.02, -4)]; line = tone(GRASS, -0.055, 1.0, 9); flow = field(2, 33, v, 1)
        items = scatter([(2, 0.19), (4, 0.13), (5, 0.075)], 72, v, gap=0.98, rim=1, reach=1.4)
        for (x, y, q, own, size), k in zip(items, balance(items, 5, 3)):
            r = rng(own); angle = 90 + (at_point(flow, x, y) - 0.5) * 300 + r.normal() * 8; n = [7, 5, 3][size]; a = np.radians(angle); side = 1 if r.random() < 0.5 else -1
            for j in r.permutation(n):
                p = (j / (n - 1) - 0.5) * 2; length = q * 1.9 * (1 - 0.3 * abs(p) ** 1.5) * (0.8 + 0.4 * r.random()); off, back = p * q * 0.5, q * 0.95 + r.normal() * q * 0.12
                blade(s, x - np.cos(a) * back + np.sin(a) * off, y + np.sin(a) * back + np.cos(a) * off, angle - p * 26 + r.normal() * 4, length, 0.020 + 0.12 * q,
                      0.16 * p + side * 0.16, tones[k] + [0.012 * (j % 2), 0, 0], line, r.random() * 0.05)
        sheets.append(s)
    return flatten(sheets)


def grass_top(v):
    s = grass_sheets()[v]; return s.image, relief(s.height, 0.16, 1.0)


def grass_side(v):
    """Erde, darüber die Grasnarbe: drei Lagen hängender Büschel, darunter ihr Schatten."""
    s = copy.deepcopy(dirt_sheets()[v]); turf = Sheet(GRASS, wobble=0.004, seed=11); turf.round = False
    tones = [tone(GRASS, -0.045, 1.0, 7), tone(GRASS, -0.018, 1.0, 3), tone(GRASS, 0.004), tone(GRASS, 0.024, 1.02, -4)]; line = tone(GRASS, -0.135, 0.95, 14)
    mask = 1 - step(Y + turf.wy, 0.075, 0.080); turf.lay(ALL, mask, height=0.7)
    for layer, (count, low, high, wide) in enumerate(((9, 0.21, 0.33, 0.115), (13, 0.13, 0.26, 0.085), (9, 0.09, 0.17, 0.06))):
        for i in range(count):
            r = rng([77, layer, i] if i == 0 or i == count - 1 else [77, layer, i, v]); x = (i + 0.25 + 0.5 * r.random()) / count
            length = low + (high - low) * r.random() + 0.06; angle = -90 + r.normal() * 7; bend = r.normal() * 0.12
            at, a, b = turf.window(x, length / 2 - 0.06, 0.09 + abs(bend) * length, length / 2 + 0.03); c = tones[min(layer + int(r.random() < 0.4), 3)]
            d = turned(spindle(length, wide * (0.8 + 0.4 * r.random()), bend=bend, belly=0.25, root=0.8, tip=1.8), angle, 0, -length / 2)(a, b)
            body, _ = turf.piece(at, d, c, line if layer < 2 else tones[0], line=(0.0025, 0.007), light=(c + [0.028, -0.002, 0.012], 0.014, 0.9))
            mask[at] = np.maximum(mask[at], body); turf.lay(at, body, height=0.55 + 0.15 * layer + 0.25 * step(-d, 0, 0.03))
    shadow = np.maximum(mask, np.maximum(np.roll(mask, 5, 0), np.roll(np.roll(mask, 14, 0), 5, 1))); shadow[:14] = 1; s.lay(ALL, shadow * 0.55, tone(DIRT, -0.13, 1.0, -18))
    edge = np.maximum.reduce([mask, np.roll(mask, 2, 0), np.roll(mask, 2, 1), np.roll(mask, -1, 1)]); edge[:3] = 1; s.lay(ALL, edge, line); s.lay(ALL, mask, turf.lab, height=turf.height)
    return s.image, relief(s.height, 0.3, 1.0)


# --- Erde, Lehm, Stein --------------------------------------------------------------------------------------------------

@lru_cache
def dirt_sheets():
    sheets = []
    for v in range(4):
        s = Sheet(DIRT, wobble=0.005, seed=13); s.height[:] = 0.3
        tones = [tone(DIRT, -0.020, 1.02, -4), tone(DIRT, 0.002), tone(DIRT, 0.020, 1.0, 3)]; line = tone(DIRT, -0.10, 1.0, -16)
        items = scatter([(3, 0.17), (5, 0.115), (8, 0.065)], 91, v, gap=0.88, rim=1, reach=1.3)
        for (x, y, q, own, size), k in zip(items, balance(items, 6, 3)):  # Erdklumpen
            r = rng(own); at, a, b = s.window(x, y, q * 1.5); d = turned(lump(q * 1.12, q * 0.84, own, 0.09, 4), r.normal() * 35)(a, b); c = tones[k]
            body, _ = s.piece(at, d, c, line, line=(0.0, 0.0105), broken=0.45, shade=(c + [-0.028, 0.003, -0.003], 0.026, 1), light=(c + [0.03, 0, 0.008], 0.014, 0.8))
            s.lay(at, body, height=0.3 + 0.35 * step(-d, 0, q * 0.35))
        for x, y, q, own, _ in scatter([(3, 0.034), (4, 0.022)], 92, v, gap=2.4, reach=1.5):  # Kiesel
            r = rng(own); at, a, b = s.window(x, y, q * 1.6 + 0.02); c = tone("#a98b72", r.normal() * 0.012); d = turned(lump(q * 1.25, q * 0.9, own, 0.09, 4), r.normal() * 40)(a, b)
            body, _ = s.piece(at, d, c, tone(DIRT, -0.12, 1.0, -16), line=(0.0025, 0.007), shade=(tone(c, -0.05, 1.2, -8), q * 0.7, 1), light=(tone(c, 0.04, 1.0, 5), q * 0.4, 1))
            s.lay(at, body, height=0.5 + 0.35 * step(-d, 0, q * 0.8))
        sheets.append(s)
    return flatten(sheets)


def dirt(v):
    s = dirt_sheets()[v]; return s.image, relief(s.height, 0.3, 1.0)


@lru_cache
def clay_sheets():
    """Glatt gestrichener Lehm: große, weich geschwungene Lagen, ein paar Dellen."""
    sheets = []
    for v in range(3):
        s = Sheet(CLAY, wobble=0.007, seed=17); s.height[:] = 0.4
        tones = [tone(CLAY, -0.026, 1.08, -6), tone(CLAY, 0.0), tone(CLAY, 0.022, 0.95, 4)]; line = tone(CLAY, -0.13, 1.25, -16)
        items = scatter([(3, 0.25), (5, 0.17), (5, 0.10)], 122, v, gap=0.58, reach=1.4); marks = balance(items, 9, 3)
        for i in shuffled(items):
            x, y, q, own, size = items[i]; r = rng(own); L, W = q * 2.5, q * 0.95; turn = r.normal() * 14; bend = r.normal() * 0.10; at, a, b = s.window(x, y, L / 2 + 0.03, W * 0.6 + L * 0.3); c = tones[marks[i]]
            d = turned(spindle(L, W, bend=bend, belly=0.45, root=0.12, tip=1.9), turn, -L / 2 * np.cos(np.radians(turn)), L / 2 * np.sin(np.radians(turn)))(a, b)
            body, _ = s.piece(at, d, c, line, line=(0.0, 0.0105), broken=0.3, shade=(c + [-0.026, 0.004, 0.0], 0.034, 1), light=(c + [0.03, -0.001, 0.006], 0.016, 1))
            s.lay(at, body, height=0.4 + 0.35 * step(-d, 0, W * 0.4))
        sheets.append(s)
    return flatten(sheets)


def clay(v):
    s = clay_sheets()[v]; return s.image, relief(s.height, 0.3, 0.92)


def rock(r, rx, ry, turn=0.0, round_=0.007, corners=(5, 8)):
    """Umriss einer Steinplatte: unregelmäßiges Vieleck. Dazu: wie weit es nach rechts und unten reicht."""
    n = int(r.integers(*corners)); w = (np.arange(n) + (r.random(n) - 0.5) * 0.8) * 2 * np.pi / n + r.random() * 6.28; k = 0.80 + 0.32 * r.random(n)
    ex = np.sign(np.cos(w)) * np.abs(np.cos(w)) ** 0.75 * rx * k; ey = np.sign(np.sin(w)) * np.abs(np.sin(w)) ** 0.75 * ry * k
    pts = np.stack([ex * np.cos(turn) - ey * np.sin(turn), ex * np.sin(turn) + ey * np.cos(turn)], 1)
    return polygon(pts, round_), np.abs(pts).max(0) + 0.03


@lru_cache
def stone_sheets():
    """Fels aus übereinander liegenden Platten: breite Schattenflanke rechts unten, feine Lichtkante links oben."""
    sheets = []
    for v in range(4):
        s = Sheet(STONE, wobble=0.005, seed=12); s.height[:] = 0.4
        tones = [tone(STONE, -0.016, 1.15, -4), tone(STONE, 0.0), tone(STONE, 0.014, 1.0, 3)]; line = ink("#5e5458")
        items = scatter([(3, 0.25), (5, 0.165), (7, 0.105)], 82, v, gap=0.62, rim=1, reach=1.35); marks = balance(items, 7, 3)
        for i in shuffled(items):
            x, y, q, own, size = items[i]; r = rng(own); f, reach = rock(r, q * 1.25, q * 0.98, r.normal() * 0.5); at, a, b = s.window(x, y, *reach); d = f(a, b); c = tones[marks[i]]; tilt = r.normal(size=2) * 0.7
            body, _ = s.piece(at, d, c, line, line=(0.0008, 0.0115), broken=0.15, shade=(c + [-0.042, 0.003, -0.005], 0.022 + 0.045 * r.random(), 1), light=(c + [0.036, 0, 0.008], 0.013, 1), cast=(line, 0.020, 0.18))
            s.lay(at, body, height=0.55 - 0.3 * (1 - step(-d, 0, 0.022)) + a * tilt[0] + b * tilt[1])
        sheets.append(s)
    return flatten(sheets)


def stone(v):
    s = stone_sheets()[v]; return s.image, relief(s.height, 0.22, 1.0)


# --- Holz und Laub ------------------------------------------------------------------------------------------------------

@lru_cache
def bark_sheets():
    """Rinde: senkrechte Farbzungen, darin lange Risse mit Lichtkante."""
    sheets = []
    for v in range(3):
        s = Sheet(BARK, wobble=0.006, seed=15); s.height[:] = 0.7; tones = [tone(BARK, -0.03, 1.03, -5), tone(BARK, 0.0), tone(BARK, 0.028, 1.0, 4)]; line = tone(BARK, -0.175, 1.05, -22)
        f = warp(field(6, 151, v, 2, 0.2, (1, 0.17)), (noise(3, 152, 2) - 0.5) * 0.08, 0); s.lay(ALL, step(f, 0.61, 0.64), tones[2]); s.lay(ALL, 1 - step(f, 0.32, 0.35), tones[0])
        for x, y, q, own, size in scatter([(5, 0.14), (7, 0.095), (6, 0.055)], 112, v, gap=0.74, reach=1.9):
            r = rng(own); L = q * 3.6; W = 0.012 + 0.17 * q; turn = 90 + r.normal() * 5; bend = r.normal() * 0.05; at, a, b = s.window(x, y, W + 0.05 + abs(bend) * L, L / 2 + 0.03); pen = s.pen[at]
            d = turned(spindle(L, W, bend=bend, belly=0.5, root=0.1, tip=2.0), turn, -L / 2 * np.cos(np.radians(turn)), L / 2 * np.sin(np.radians(turn)))(a, b)
            gy, gx = np.gradient(d); right = np.clip(gx / (np.hypot(gx, gy) + 1e-9), -1, 1)
            s.lay(at, cover(d - 0.014 * np.clip(-right, 0, 1)) * 0.9, tones[0] + [-0.035, 0, 0]); s.lay(at, cover(d - 0.013 * np.clip(right, 0, 1) * (0.5 + pen)), tones[2] + [0.035, 0, 0.01]); s.lay(at, cover(d), line, height=0.25)
        for x, y, q, own, size in scatter([(12, 0.04)], 113, v, gap=1.2, reach=2):  # feine Fasern
            r = rng(own); L = q * (1.5 + 2 * r.random()); at, a, b = s.window(x, y, 0.02, L / 2 + 0.02); d = turned(spindle(L, 0.008, belly=0.5, root=0.1), 90 + r.normal() * 6, 0, L / 2)(a, b)
            s.lay(at, cover(d) * (s.height[at] > 0.6), tones[0] + [-0.03, 0, 0] if r.random() < 0.6 else tones[2] + [0.03, 0, 0.008])
        sheets.append(s)
    return flatten(sheets)


def log_side(v):
    s = bark_sheets()[v]; return s.image, relief(s.height, 0.3, 1.0)


def log_top(v):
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
    s.height[:] = 0.5 + 0.25 * step(rim, 0, 0.02); return s.image, relief(s.height, 0.3, 1.0)


def leaf(s, x, y, angle, length, width, bend, colour, line, split, rib=True):
    """Ein Blatt: zwei Hälften (hell und dunkel), Mittelrippe, Umriss."""
    a = np.radians(angle); c, d = np.cos(a), np.sin(a); reach = 0.025 + abs(bend) * length
    at, u, v = s.window(x + c * length / 2, y - d * length / 2, (abs(c) * length + abs(d) * width) / 2 + reach, (abs(d) * length + abs(c) * width) / 2 + reach)
    u = u + c * length / 2; v = v - d * length / 2; along, across = u * c - v * d, u * d + v * c; t = np.clip(along / length, 0, 1); mid = across - bend * length * t * t
    f = spindle(length, width, bend=bend, belly=0.42, root=0.12, tip=1.7)(along, across); body, _ = s.piece(at, f, colour, line, line=(0.002, 0.009))
    s.lay(at, body * cover(mid * (1 if d * SUN[0] + c * SUN[1] > 0 else -1)), colour + [-split, 0.004, -0.006])  # die Hälfte, die von der Sonne weg zeigt
    if rib: s.lay(at, body * cover(np.abs(mid) - 0.0034 * (1.1 - t)) * step(0.92 - t, 0, 0.1), colour + [0.045, -0.002, 0.012])
    s.lay(at, body, height=0.45 + 0.35 * step(-f, 0, width * 0.4) - 0.1 * cover(np.abs(mid) - 0.004))


@lru_cache
def leaf_sheets():
    """Dichtes Laub in drei Lagen: hinten dunkel und kühl, vorne hell und warm."""
    sheets = []
    for v in range(4):
        s = Sheet(LEAF, wobble=0.004, seed=14); s.lab[:] = tone(LEAF, -0.155, 0.80, 16)
        for i, (count, light, chroma, hue, split, dark) in enumerate(((10, -0.105, 0.88, 11, 0.02, -0.205), (9, -0.03, 1.0, 4, 0.05, -0.175), (7, 0.045, 1.05, -5), )[:0] or ((10, -0.105, 0.88, 11, 0.02, -0.205), (9, -0.03, 1.0, 4, 0.05, -0.175), (7, 0.045, 1.05, -5, 0.045, -0.15))):
            for x, y, q, own, _ in scatter([(count, 0.15)], 101 + i, v, gap=0.84, reach=1.5):
                r = rng(own); n = int(r.integers(3, 6)); middle = r.random() * 360; spread = 46 + 14 * r.random()
                for j in sorted(range(n), key=lambda j: -abs(j - (n - 1) / 2)):
                    p = j - (n - 1) / 2; angle = middle + p * spread + r.normal() * 7; L = 0.215 * (1 - 0.12 * abs(p)) * (0.85 + 0.25 * r.random())
                    leaf(s, x - 0.07 * np.cos(np.radians(middle)) + 0.012 * np.cos(np.radians(angle)), y + 0.07 * np.sin(np.radians(middle)) - 0.012 * np.sin(np.radians(angle)), angle, L, 0.105 * (0.85 + 0.25 * r.random()),
                         r.normal() * 0.12, tone(LEAF, light + 0.014 * r.normal(), chroma, hue), tone(LEAF, dark, 0.8, 18), split, i > 0)
        sheets.append(s)
    return flatten(sheets)


def leaves(v):
    s = leaf_sheets()[v]; return s.image, relief(s.height, 0.35, 0.95)


# --- Erze: alle im selben Stein, jedes mit eigener Form -------------------------------------------------------------------

DEEP = ink("#463d45")  # Schlagschatten im Stein


def pocket(s, holes):
    """Mulden im Stein, in denen das Erz sitzt: holes = Liste (x, y, rx, ry, Zufallszahl). Schatten liegt links oben, Licht rechts unten."""
    d = np.full((N, N), 9.0)
    for x, y, rx, ry, own in holes: d = np.minimum(d, rock(rng(own), rx, ry, rng(own).normal() * 0.4, 0.012, (6, 9))[0](X - x + s.wx, Y - y + s.wy))
    gy, gx = np.gradient(d); sun = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); lit, dark = np.clip(sun, 0, 1), np.clip(-sun, 0, 1); body = cover(d)
    s.lay(ALL, cover(d - 0.010 * dark), tone(STONE, 0.05, 1.0, 5)); s.lay(ALL, cover(d - 0.0015 - 0.007 * lit), ink("#5e5458")); s.lay(ALL, body, tone(STONE, -0.085, 1.5, -20), height=0.15); s.lay(ALL, body * cover(-d - 0.030 * lit), tone(STONE, -0.135, 1.6, -30))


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
    if v % 2: angles, sizes = angles + 6, sizes[[1, 0, 2, 4, 3]]
    for j in sorted(range(n), key=lambda j: sizes[j] if j != 2 else 9): crystal(s, x + (j - 2) * 0.055, y + abs(j - 2) * 0.012, angles[j], sizes[j], 0.085 + 0.145 * sizes[j], int(r.integers(1 << 30)))
    for j in range(4):  # Splitter am Fuß
        q = 0.022 + 0.014 * r.random(); chunk(s, x + (j - 1.5) * 0.15 + r.normal() * 0.02, y + 0.07 + r.normal() * 0.012, r.random() * 360, [(-q * 1.3, -q * .6), (q * .6, -q * .8), (q * 1.4, q * .1), (0, q * .8)], ink("#52c9d9"), ink("#0f5f74"), [(lambda a, b: b, ink("#a9f0f0"))], width=(0.005, 0.008), rough=0.25)
    return s.image, relief(s.height, 0.22, s.rough)


def flint(v):
    s = copy.deepcopy(stone_sheets()[v])
    for x, y, q, own, size in scatter([(2, 0.165), (2, 0.105), (3, 0.05)], 211, v + 1, gap=0.98, rim=9, reach=1.25):
        r = rng(own); n = 5 + (size < 2); w = (np.arange(n) + (r.random(n) - 0.5) * 0.7) * 2 * np.pi / n + r.random() * 6.28; k = 0.78 + 0.36 * r.random(n); p = np.stack([np.cos(w) * q * 1.2 * k, np.sin(w) * q * 0.88 * k], 1)
        inner = polygon(p * 0.84 + [np.cos(r.random() * 6.28) * q * 0.10, q * 0.05], 0.003); cut = r.random() * 6.28; c1 = (np.cos(cut) * q * 0.95, np.sin(cut) * q * 0.7); c2 = (np.cos(cut + 2.2) * q * 0.9, np.sin(cut + 2.2) * q * 0.8)
        shell = lambda a, b, c1=c1, q=q: np.hypot(a - c1[0], b - c1[1]) - q * 0.95  # Muschelbruch
        at, a, b, body = chunk(s, x, y, r.normal() * 40, p, ink("#d9ccb2"), ink("#2b2730"), [(lambda a, b: inner(a, b) - 0.007, ink("#a8977f")), (inner, ink("#3a3e4a")), (lambda a, b: np.maximum(inner(a, b), shell(a, b)), ink("#565e6e")),
            (lambda a, b: np.maximum(inner(a, b) + 0.004, np.maximum(shell(a, b), -0.018 - shell(a, b))), ink("#8a96a8")), (lambda a, b: np.maximum(inner(a, b), np.hypot(a - c2[0], b - c2[1]) - q * 0.55), ink("#292b35"))], rough=0.9)
        s.lay(at, body * cover(inner(a, b)), rough=0.28)
    return s.image, relief(s.height, 0.22, s.rough)


def copper_ore(v):
    s = copy.deepcopy(stone_sheets()[v]); groups = scatter([(3, 0.165), (3, 0.075)], 221, v + 1, gap=1.0, rim=9, reach=1.3); pocket(s, [(x, y, q * 1.35, q * 1.15, own) for x, y, q, own, size in groups if size == 0])
    for x, y, q, own, size in groups:
        r = rng(own); n = [4, 2][size]; turn = r.random() * 6.28; whole = np.zeros((N, N))
        for j in range(n):  # Klumpen, der größte zuletzt
            last = j == n - 1; k = q * (0.66 if last else 0.48) * (0.9 + 0.2 * r.random()); far = 0 if last else q * 0.60; ang = turn + j * 6.28 / max(n - 1, 1); px, py = x + np.cos(ang) * far, y + np.sin(ang) * far * 0.85
            at, a, b = s.window(px, py, k * 1.5 + 0.04); d = turned(lump(k * 1.10, k * 0.90, own + j, 0.10, 4), r.normal() * 40)(a, b)
            body, _ = s.piece(at, d, ink("#cf6a3b"), ink("#6b2a20"), line=(0.0045, 0.010), cast=(DEEP, 0.028, 0.45), shade=(ink("#a54829"), k * 0.60, 1), light=(ink("#ec9760"), k * 0.40, 1)); s.lay(at, body, height=0.6 + 0.4 * step(-d, 0, k * 0.9), rough=0.42)
            whole[at] = np.maximum(whole[at], body); s.lay(at, cover(turned(lump(k * 0.18, k * 0.10, own + 9 + j, 0.05, 2), 35, -k * 0.34, -k * 0.40)(a, b)), ink("#ffd9ad"))
        for j in range([3, 1][size]):  # Grünspan: Kruste auf dem Metall
            ang = turn + 0.9 + j * 2.1; k = q * (0.34 if size == 0 else 0.42); at, a, b = s.window(x + np.cos(ang) * q * 0.72, y + np.sin(ang) * q * 0.62, k * 1.6 + 0.02); d = lump(k * 1.1, k * 0.85, own + 20 + j, 0.16, 5)(a, b); on = whole[at]
            s.lay(at, cover(d - 0.005) * on, ink("#2d6b62")); s.lay(at, cover(d) * on, ink("#62b39c"), rough=0.85); s.lay(at, cover(d + k * 0.35) * on, ink("#8fd0b8"))
    return s.image, relief(s.height, 0.22, s.rough)


def tin_ore(v):
    s = copy.deepcopy(stone_sheets()[v])
    for x, y, q, own, size in scatter([(3, 0.16), (3, 0.085)], 231, v + 1, gap=1.0, rim=9, reach=1.25):  # Fächer aus kurzen Nadeln
        r = rng(own); n = [5, 3][size]; turn = r.random() * 360; fx, fy = x - np.cos(np.radians(turn)) * q * 0.85, y + np.sin(np.radians(turn)) * q * 0.85
        for j in sorted(range(n), key=lambda j: -abs(j - (n - 1) / 2)):
            p = j - (n - 1) / 2; L = q * 1.75 * (1 - 0.10 * abs(p)) * (0.85 + 0.25 * r.random()); W = 0.032 + 0.095 * q; angle = turn - p * 21 + r.normal() * 4; g = -1 if np.cos(np.radians(angle - 90)) > 0 else 1
            chunk(s, fx, fy, angle, [(L * 0.16, -W * .45), (L - W * .45, -W * .5), (L, -W * .1), (L - W * .2, W * .5), (L * 0.16, W * .45)], ink("#cfd5da"), ink("#484a5c"), [(lambda a, b: g * b + W * 0.05, ink("#f1f2ed")), (lambda a, b: W * 0.24 - g * b, ink("#949cae"))], width=(0.0045, 0.009), rough=0.35, cast=0.4)
    return s.image, relief(s.height, 0.22, s.rough)


def iron_ore(v):
    """Kantige Adern, quer durch den Block, in Stücke gebrochen."""
    s = copy.deepcopy(stone_sheets()[v]); r = rng([241, v]); x, y = X + s.wx, Y + s.wy; lean = r.normal() * 0.05
    for i, (middle, thick) in enumerate(((0.27, 0.075), (0.60, 0.10), (0.86, 0.045))[:: 1 if v % 2 else 1]):
        low, high = 0.06 + 0.09 * r.random(), 0.94 - 0.09 * r.random(); n = 7; knots = np.linspace(low, high, n) + np.r_[0, r.normal(size=n - 2) * 0.02, 0]; path = middle + np.cumsum(r.normal(size=n)) * 0.020 + lean * (knots - 0.5) * 2; path += middle - path.mean()
        size = thick * np.r_[0.18, 0.75 + 0.45 * r.random(n - 2), 0.18]; top = np.interp(x, knots, path - size * (0.8 + 0.3 * r.random(n))); bottom = np.interp(x, knots, path + size * (0.8 + 0.3 * r.random(n)))
        d = np.maximum(np.maximum(top - y, y - bottom) * 0.93, np.maximum(low - x, x - high)); at = np.ix_(np.arange(N), np.arange(N))
        body, _ = s.piece(at, d, ink("#a8532f"), ink("#46211f"), line=(0.005, 0.011), cast=(DEEP, 0.028, 0.42)); cuts = (knots[:-1] + knots[1:]) / 2 + r.normal(size=n - 1) * 0.012; slant = r.normal(size=n - 1) * 0.35
        for j in range(n):  # Stücke in wechselnden Tönen, jedes mit eigener Licht- und Schattenkante
            left = cuts[j - 1] + (y - middle) * slant[j - 1] if j else np.full((N, N), -1.0); right = cuts[j] + (y - middle) * slant[j] if j < n - 1 else np.full((N, N), 2.0); part = np.maximum(d, np.maximum(left - x + 0.0045, x - right + 0.0045)); c = ink(["#a8532f", "#8f4530", "#b8643a"][(j + i + v) % 3])
            gy, gx = np.gradient(part); sun = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); inside_ = cover(part)
            s.lay(at, body * (1 - cover(part - 0.0015)) * cover(np.minimum(np.abs(x - left), np.abs(x - right)) - 0.0045), ink("#46211f")); s.lay(at, inside_, c); s.lay(at, inside_ * cover(-part - 0.030 * np.clip(-sun, 0, 1)), ink("#6d3029")); s.lay(at, inside_ * cover(-part - 0.018 * np.clip(sun, 0, 1)), ink("#dc8b52"))
        s.lay(at, body, height=0.6 + 0.3 * step(-d, 0, 0.03), rough=0.6)
    return s.image, relief(s.height, 0.22, s.rough)


def sulfur_ore(v):
    """Gelbe Krusten mit wolkigem Rand und Körnern darauf."""
    s = copy.deepcopy(stone_sheets()[v])
    for x, y, q, own, size in scatter([(2, 0.19), (3, 0.11), (4, 0.035)], 251, v + 1, gap=0.95, rim=9, reach=1.2):
        r = rng(own); at, a, b = s.window(x, y, q * 1.35 + 0.03); n = [11, 8, 4][size]; turn = r.random() * 6.28; stretch = 0.78 + 0.12 * r.random(); d = np.hypot(a, b / stretch) - q * 0.72
        for j in range(n): ang = turn + (j + 0.5 * r.random()) * 6.28 / n; far = q * (0.62 + 0.20 * r.random()); d = np.minimum(d, np.hypot(a - np.cos(ang) * far, b - np.sin(ang) * far * stretch) - q * (0.26 + 0.12 * r.random()))
        body, _ = s.piece(at, d, ink("#e2bf35"), ink("#6e4f1c"), line=(0.004, 0.010), cast=(DEEP, 0.026, 0.42), shade=(ink("#b98f27"), 0.028, 1), light=(ink("#f6e277"), 0.017, 1)); s.lay(at, body, height=0.6 + 0.25 * step(-d, 0, 0.03), rough=0.75)
        for j in range([8, 4, 0][size]):
            ang, far = r.random() * 6.28, q * 0.62 * np.sqrt(r.random()); k = 0.015 + 0.016 * r.random(); at, a, b = s.window(x + np.cos(ang) * far, y + np.sin(ang) * far * 0.75, k * 2 + 0.02); d = lump(k * 1.1, k * 0.9, own + 50 + j, 0.08, 3)(a, b)
            body, _ = s.piece(at, d, ink("#eed35a"), ink("#9d7420"), line=(0.001, 0.007), light=(ink("#fdf2a4"), k * 0.6, 1)); s.lay(at, body, height=0.95)
    return s.image, relief(s.height, 0.22, s.rough)


# --- Alles malen ----------------------------------------------------------------------------------------------------------

BLOCKS = {"grass_top": (grass_top, 4), "grass_side": (grass_side, 4), "dirt": (dirt, 4), "stone": (stone, 4), "log_side": (log_side, 3), "log_top": (log_top, 2), "leaves": (leaves, 4), "clay": (clay, 3),
          "flint": (flint, 3), "copper_ore": (copper_ore, 3), "tin_ore": (tin_ore, 3), "iron_ore": (iron_ore, 3), "crystal_ore": (crystal_ore, 3), "sulfur_ore": (sulfur_ore, 3)}
JOBS = [["stone", "flint", "copper_ore", "tin_ore", "iron_ore", "crystal_ore", "sulfur_ore"], ["dirt", "grass_side"], ["leaves"], ["grass_top"], ["log_side", "log_top"], ["clay"]]  # was sich Zwischenstände teilt, malt derselbe Prozess


def paint(job):
    folder, names = job; out = []
    for name in names:
        make, count = BLOCKS[name]; tiles = [make(v) for v in range(count)]
        save(f"{folder}/{name}.png", [t[0] for t in tiles]); save(f"{folder}/{name}_n.png", [t[1] for t in tiles])
        out.append(f"{name}: {count} Fassungen, Naht {max(seam(t[0]) for t in tiles):.2f}, Gitter {grid([t[0] for t in tiles]):.4f}")
    return "\n".join(out)


if __name__ == "__main__":
    folder, names = sys.argv[1], sys.argv[2:]; os.makedirs(folder, exist_ok=True); start = time.time()
    jobs = [(folder, [n for n in job if not names or n in names]) for job in JOBS]
    with Pool(2) as pool:
        for text in pool.imap_unordered(paint, [j for j in jobs if j[1]], chunksize=1): print(text, flush=True)
    print(f"{time.time() - start:.1f} s")
