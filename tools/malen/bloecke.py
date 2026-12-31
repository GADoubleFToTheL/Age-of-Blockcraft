"""Malt alle Block-Bilder im Stil „Illustration“: klare Farbflächen, getuschte Umrisse in dunkleren Farbtönen, Licht von links oben.
bloecke.py [ordner/] [namen …] (ohne Ordner: assets/blocks/): <name>.png (Farbe) und <name>_n.png (Relief), je 256 breit, Fassungen untereinander.
Ohne Ordner entstehen dazu die Würfel fürs Inventar in assets/items/ (CUBES, gebaut in wuerfel.py)."""
import copy, os, sys, time
from functools import lru_cache
from multiprocessing import Pool
from malkasten import *
from malkasten import _four
from hausblatt import FUGE, STEIN, stein_malen
from werkstoffe import flecken
from wuerfel import FINGER, ausschnitt, wuerfel

GRASS, DIRT, STONE, BARK, WOOD, LEAF, CLAY, PEBBLE = "#68a044", "#876047", "#959089", "#7a5a45", "#cfa06a", "#3f8a45", "#d7af82", "#947b62"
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
    flatten(sheets); mid = sum(s.lab.mean((0, 1)) for s in sheets)[1:] / len(sheets)
    for s in sheets:
        soft = blur(s.lab[..., 0], 0.05); s.lab[..., 0] -= 0.40 * (soft - soft.mean())  # einzelne dunkle Büschel kehren in der Karte sonst als Flecken wieder
        off = s.lab[..., 1:] - mid; far = np.linalg.norm(off, axis=-1, keepdims=True) + 1e-9; s.lab[..., 1:] = mid + off * np.tanh(far / 0.008) * 0.008 / far  # kein Halm sticht blaugrün oder gelb heraus, er zeichnet sonst Reihen
    return sheets


def grass_top(v):
    s = grass_sheets()[v]; return s.image, relief(s.height, 0.14, 1.0)


def hang(v, turf, mask, line):
    """Was über die Blockkante hängt (Gras, Moos), auf die Erde legen: Tuschelinie, dicht darunter ein harter, tiefer ein weicher Schatten, unten bleibt ein
    schmaler Streifen Erde. turf und mask sind ein Doppelblatt. Ergebnis: seine zwei Fassungen als (Bild, Relief)."""
    roll = lambda down, right: np.roll(np.roll(mask, down, 0), right, 1); deep = np.maximum(mask, roll(18, 7)); deep[:18] = 1; over = np.concatenate([np.ones(mask.shape), deep, np.zeros(mask.shape)]); out = []  # kein Umlauf: oben liegt Gras, unten nichts
    f = np.fft.fftfreq(3 * N)[:, None] ** 2 + np.fft.rfftfreq(2 * N)[None, :] ** 2; smear = lambda a, px: np.clip(np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (np.pi * px) ** 2 * f), s=a.shape)[N:2 * N], 0, 1)
    near, far = smear(over, 5), smear(np.roll(over, 22, 0), 20) * (1 - step(np.tile(Y, (1, 2)), 0.78, 1.0)); edge = np.maximum.reduce([mask, roll(2, 0), roll(2, 1), roll(0, 1), roll(0, -1)]); edge[:3] = 1
    for k in range(2):
        s = copy.deepcopy(dirt_sheets()[2 * v + k]); at = np.s_[:, k * N:(k + 1) * N]; s.lab += far[at][..., None] * [-0.060, 0.001, -0.010]; s.lay(ALL, near[at] * 0.60, tone(DIRT, -0.155, 0.90, -8)); s.lay(ALL, edge[at], line); s.lay(ALL, mask[at], turf.lab[at], height=turf.height[at])
        beside = lambda a: np.pad(a.take(range(k * N - RIM, (k + 1) * N + RIM), 1, mode="wrap"), ((RIM, RIM), (0, 0))); s.frame = np.where(beside(mask) > 0, beside(turf.height), s.frame); bumps = s.bumps(0.3); bumps[:4] = bumps[4]  # links und rechts geht der Saum weiter, unten der Grund, oben kommt die Kante
        out.append((s.image, bumps))
    return out


def drape(x, lobes, base, soft=0.0):
    """Unterkante einer Decke, die in breiten Lappen (Mitte, halbe Breite, Tiefe) über die Kante hängt: Tiefe an der Stelle x (0..2). soft: so weit fließen die Lappen ineinander."""
    at = np.arange(2 * N) / N; lobe = lambda middle, half, deep: (deep - base) * (0.5 + 0.5 * np.cos(np.pi * np.clip(np.abs((at - middle + 1) % 2 - 1) / half, 0, 1))) ** 0.5
    line = base + np.maximum.reduce([lobe(*l) for l in lobes]); f = np.fft.rfftfreq(2 * N, 1 / N)
    return np.interp(x, at, np.fft.irfft(np.fft.rfft(line) * np.exp(-2 * (np.pi * soft * f) ** 2)), period=2)


def rimmed(kind, i, x, v, far=0.10): return [kind, i] if abs(x - round(x)) < far else [kind, i, v + 1]  # Zufallszahl einer Form: nahe am Blockrand in allen Fassungen dieselbe


def strand(turf, mask, x, length, width, lean, bend, colour, line, height, ink=(0.0014, 0.0050), cast=(0.018, 0.35), glow=0.024, belly=0.45, tip=1.7):
    """Ein Halm, der über die Kante hängt: Fuß knapp über dem Bild, links im Licht."""
    far = np.sin(np.radians(lean)) * length / 2; at, a, b = turf.window(x + far, length / 2 - 0.06, 0.07 + abs(bend) * length + abs(far), length / 2 + 0.03)
    d = turned(spindle(length, width, bend=bend, belly=belly, root=0.8, tip=tip), lean - 90, -far, -length / 2)(a, b)
    body, _ = turf.piece(at, d, colour, line, line=ink, light=(colour + [glow, -0.001, glow * 0.4], 0.010, 0.9), cast=(tone(GRASS, -0.17, 0.80, 8), *cast))
    mask[at] = np.maximum(mask[at], body); turf.lay(at, body, height=height + 0.25 * step(-d, 0, 0.03))


LOBES = [(1.015, 0.165, 0.82, 1), (1.985, 0.145, 0.74, 2)], [  # Lappen der Grasnarbe (Mitte, halbe Breite, Länge, Zufallszahl): die beiden auf den Blockrändern, dann je Doppelblatt die inneren
    [(0.31, 0.150, 0.74, 11), (0.65, 0.180, 0.92, 12), (1.33, 0.150, 0.90, 13), (1.64, 0.160, 0.72, 14)], [(0.28, 0.130, 0.88, 21), (0.62, 0.190, 0.74, 22), (1.37, 0.175, 0.78, 23), (1.70, 0.125, 0.92, 24)],
    [(0.35, 0.180, 0.86, 31), (0.70, 0.140, 0.72, 32), (1.31, 0.115, 0.70, 33), (1.61, 0.190, 0.88, 34)]]
FRONT = [(1.03, 4, 1), (1.93, 3, 2)], [[(0.24, 3, 11), (0.55, 5, 12), (1.30, 6, 13), (1.66, 3, 14)], [(0.34, 6, 21), (0.74, 3, 22), (1.24, 3, 23), (1.55, 5, 24)], [(0.22, 4, 31), (0.62, 4, 32), (1.40, 5, 33), (1.72, 4, 34)]]  # kurze Halme an der Kante (Mitte, Anzahl, Zufallszahl)


@lru_cache
def turf_sides():
    """Gras hängt über die Kante: hinten ein dunkler Vorhang, davor ungleich lange Lappen aus Halmen, deren Spitzen den Umriss bilden, oben ein paar kurze Halme im Licht."""
    out = []; back = tone(GRASS, -0.120, 0.90, 9); line, inner, fine = tone(GRASS, -0.150, 0.88, 10), tone(GRASS, -0.105, 0.92, 8), tone(GRASS, -0.070, 0.95, 7)
    for v in range(3):
        turf = Sheet(back, wobble=0.005, seed=11, wide=2); turf.round = False; mask = 1 - step(np.tile(Y, (1, 2)) + turf.wy, 0.30, 0.31); turf.lay(ALL, mask, height=0.3)
        for row, (low, high) in enumerate(((0.50, 0.60), (0.56, 0.70))):
            for i in range(48):
                x = (i + 0.25 + 0.5 * row) / 24; r = rng(rimmed(821 + 10 * row, i, x, v)); strand(turf, mask, x + 0.010 * r.normal(), r.uniform(low, high), 0.080, r.normal() * 3, r.normal() * 0.04, back + [0.010 * r.normal(), 0, 0], line, 0.30, cast=(0.015, 0.2), glow=0.012)
        for x, half, length, own in sorted(LOBES[0] + LOBES[1][v], key=lambda l: l[3] % 7):
            r = rng([822, own]); n = int(half / 0.020); peak = r.uniform(-0.4, 0.4); sway = r.uniform(-8, 8); mood = own % 3 - 1; colour = tone(GRASS, -0.016 + 0.013 * mood, 1.0, 3 - 3 * mood)
            for j in sorted(range(n), key=lambda j: -abs(2 * j / (n - 1) - 1 - peak) + 0.5 * r.random()):  # die mittleren liegen vorn und reichen am tiefsten
                p = 2 * j / (n - 1) - 1; q = abs(p - peak) / (1 + abs(peak)); L = length * (1 - 0.40 * q ** 1.9) * r.uniform(0.88, 1.04); w = r.uniform(0.046, 0.088); lean = p * 5 + sway + r.normal() * 3.5; root = x + p * (half - 0.03) + 0.006 * r.normal(); bend = np.clip(-p * 0.05 + sway / 120 + r.normal() * 0.035, -0.10, 0.10)
                strand(turf, mask, root, L + 0.06, w, lean, bend, colour + [0.012 * r.normal() - 0.010 * q, 0.001 * r.normal(), 0.003 * r.normal()], inner if r.random() < 0.6 else line, 0.65 - 0.1 * q, belly=r.uniform(0.35, 0.6), tip=r.uniform(1.3, 2.3))
        for x, n, own in FRONT[0] + FRONT[1][v]:
            r = rng([823, own])
            for j in range(n): p = j - (n - 1) / 2; strand(turf, mask, x + p * 0.038 + 0.01 * r.normal(), r.uniform(0.20, 0.40), r.uniform(0.036, 0.054), p * 5 + r.normal() * 5, r.normal() * 0.09, tone(GRASS, *((0.0,), (0.020, 1.02, -3))[int(r.random() < 0.5)]), fine, 0.8, cast=(0.012, 0.18), glow=0.016)
        turf.lab += (1 - step(np.tile(Y, (1, 2)), 0.0, 0.34))[..., None] * [0.030, -0.002, 0.008]  # oben kommt Licht von der Wiese herunter: Die Kante bleibt weich
        out += hang(v, turf, mask, line)
    return out


def grass_side(v): return turf_sides()[v]


# --- Erde, Lehm ---------------------------------------------------------------------------------------------------------

RIM_NESTS = [(0.02, 0.28, 0.16), (1.38, 0.98, 0.18), (0.97, 0.80, 0.11)]  # Nester auf den Blockrändern, in allen Fassungen dieselben: (x, y, Radius) auf dem Doppelblatt
NESTS = [([(0.52, 0.52, 0.19)], 0.9), ([(1.60, 0.62, 0.12)], 0.6), ([(0.36, 0.60, 0.11), (1.52, 0.36, 0.17)], 1.0)]  # je Doppelblatt die inneren Nester und wie voll es ist


def soft(cells, seed, octaves=2, gain=0.5):
    """Weiches Rauschen um 1 für ein Doppelblatt: läuft über beide Blöcke, die nächste Reihe ist um einen Block versetzt."""
    a = noise(cells, seed, octaves, gain); a = a + np.roll(a, (N // 2, N // 2), (0, 1)); return sample(a, *np.meshgrid(np.arange(2 * N) / N / 2, np.arange(N) / N / 2))


def damp(v):
    """Feuchte Stellen für ein Doppelblatt, 0..1 wie lasiert: über die Blockränder hinweg (dort nur halb so stark), innen je Fassung anders. Die Zufallszahlen
    sind so ausgesucht, dass keine Form heraussticht und keine Zeile oder Spalte dunkler wird. Kräftiger zählt man die Flecken von weitem."""
    common = soft(4, 350, 2, 0.35); keep = np.tile(inside(0.30), (1, 2)); a = common * (1 - keep) + soft(4, (640, 728, 547)[v], 2, 0.35) * keep; return step(a, *np.quantile(common, (0.56, 0.68))) * (0.30 + 0.32 * keep)


@lru_cache
def dirt_sheets():
    """Erde: fleckiger Grund mit breiten feuchten Stellen, darin runde Krumen in ungleichen Nestern (dazwischen Ruhe), Schatten nur rechts unten, wenige helle Kiesel."""
    sheets = []; base, under = ink(DIRT), ink(DIRT) + [-0.105, 0.004, -0.014]; tones = [base + np.array(o) for o in ([-0.024, 0.0018, -0.0030], [-0.008, 0.0006, -0.0010], [0.009, -0.0002, 0.0014], [0.024, -0.0006, 0.0036])]
    for v, (nests, full) in enumerate(NESTS):
        s = Sheet(DIRT, wobble=0.006, seed=13, wide=2); s.height[:] = 0.3; s.wet = wet = damp(v)
        items = scatter([(46, 0.062)], 95, v, gap=0.80, reach=1.5, wide=2); marks = balance(items, 6, 4, wide=2)
        for i in shuffled(items):  # Tupfer in alle Richtungen: Der Boden darf nirgends eine Maserung haben
            x, y, q, own, *_ = items[i]; r = rng(own); at, a, b = s.window(x, y, q * 1.5 + 0.02); d = turned(lump(q * r.uniform(1.0, 1.35), q * r.uniform(0.65, 0.9), own, 0.16, 6), r.uniform(0, 180))(a, b)
            s.lay(at, cover(d, 7) * 0.50, tones[marks[i]] + [0.003 * r.normal(), 0, 0]); s.lay(at, cover(d, 8), height=0.28 + 0.06 * r.random())
        near = lambda x, y, inner: max(0.05, *(np.exp(-(np.hypot(*apart(x - p, y - q, 2)) / w) ** 2) for p, q, w in RIM_NESTS + nests * inner))
        items = scatter([(1, 0.080), (3, 0.058), (7, 0.037), (7, 0.022)], 102, v, gap=0.90, rim=1, reach=1.45, wide=2, where=near); marks = balance(items, 3, 3, wide=2)
        for i in shuffled(items):
            x, y, q, own, size, crosses = items[i]; r = rng(own)
            if not crosses and own % 100 >= 100 * full: continue
            at, a, b = s.window(x, y, q * 1.55 + 0.035); pen = s.pen[at]
            d = (rock(r, q * 0.86, q * 0.76, r.uniform(0, 6.28), q * 0.38, (9, 13))[0] if size < 2 else turned(lump(q * 1.10, q * 0.92, own, 0.10, 4), r.uniform(0, 180)))(a, b)
            gy, gx = np.gradient(d); sun = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); dark = np.clip(-sun, 0, 1); body = cover(d, 1.5); c = tones[1 if crosses or size == 0 else marks[i]] + [0.012, 0, 0.001]; flat = 0.85 if crosses else 1  # auf dem Rand kehren sie wieder: flacher, sonst zählt man von weitem mit
            s.lay(at, cover(d - 0.30 * q * dark, 7) * 0.28 * flat, under); s.lay(at, 0.8 * flat * cover(d - (0.004 + 0.070 * q) * dark * (0.55 + 0.8 * pen)) * step(dark, 0.10, 0.45), under); s.lay(at, body, c)
            s.lab[at] += (body * cover(-d - q * (0.30 + 0.16 * r.random()) * step(dark, 0.05, 0.9), 3))[..., None] * [-0.028, 0.0012, -0.0040]
            glow = turned(lump(q * 0.46, q * 0.30, own + 1, 0.12, 4), 38, -q * 0.26, -q * 0.32)(a, b); s.lab[at] += (flat * body * cover(glow, 4))[..., None] * [0.015, -0.0003, 0.0024]
            s.lay(at, body, height=0.42 + (0.40 if size < 2 else 0.25) * flat * step(-d, 0, q * 0.65)); wet[at] *= 1 - 0.6 * body
        for x, y, q, own, *_ in scatter([((1, 0.5, 0.5)[v], 0.031)], 97, v, gap=4.0, rim=9, reach=1.9, wide=2):
            r = rng(own); at, a, b = s.window(x, y, q * 1.7 + 0.03); c = tone(PEBBLE, r.normal() * 0.012); d = rock(r, q * 1.15, q * 0.86, r.uniform(0, 6.28), q * 0.26, (6, 8))[0](a, b); gy, gx = np.gradient(d); sun = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); dark = np.clip(-sun, 0, 1); body = cover(d)
            s.lay(at, cover(d - 0.012 * dark, 4) * 0.45, under); s.lay(at, cover(d - 0.0015 - 0.006 * dark), under + [-0.03, 0, 0]); s.lay(at, body, c); s.lab[at] += (body * cover(-d - q * 0.62 * step(dark, 0.05, 0.9), 1.5))[..., None] * [-0.070, 0.003, -0.004]
            s.lab[at] += (body * cover(turned(lump(q * 0.42, q * 0.24, own + 1, 0.1, 3), 35, -q * 0.28, -q * 0.30)(a, b), 2))[..., None] * [0.022, 0, 0.004]; s.lay(at, body, height=0.6 + 0.35 * step(-d, 0, q * 0.7))
        sheets.append(s)
    halves = flatten(sheets, rows=True)
    for k, s in enumerate(halves): s.lab += s.wet[:, k % 2 * N:(k % 2 + 1) * N, None] * [-0.042, 0.0022, -0.0050]  # erst nach dem Ausgleich, der nähme die Flecken am Rand wieder weg
    return halves


def dirt(v):
    s = dirt_sheets()[v]; return s.image, s.bumps(0.26)


CLAYS = [([(0.45, 0.30, 0.24)], [(1.50, 0.68, 0.36, 14, 0.26, True)]),  # je Doppelblatt Risse (x, y, Radius) und Handspuren (x, y, halbe Länge, Richtung, Biegung, runder Ansatz).
         ([(1.37, 0.72, 0.22)], [(0.46, 0.35, 0.33, 344, -0.30, False)]),  # von Hand gesetzt: quer zum Licht, sonst sieht man die Rillen nicht, und weg vom Blockrand, sonst zählt man sie
         ([(1.61, 0.62, 0.26)], [(0.52, 0.30, 0.38, 165, 0.24, False)])]


def layers(s, v):
    """Weiche Schichten im Lehm, zweieinhalb je Block und leicht fallend: So liegen sie nie in einer Zeile mit den Blockreihen. Die Kante darunter schwillt an und ab
    und verläuft stellenweise ganz."""
    keep = np.tile(inside(0.16), (1, 2)); own = lambda seed: keep * (soft(4, seed + v) - 1); y, x = np.mgrid[0:N, 0:2 * N] / N
    phase = 2.5 * y - 0.5 * x + 0.85 * soft(2, 341, 3) + 0.80 * own(420); phase += 0.10 * np.sin(2 * np.pi * phase); t = phase % 1; edge = levels(soft(4, 342) - 1 + 1.2 * own(430), -0.09, 0.24)
    tone = 0.026 * (0.45 - t) * step(t, 0, 0.05) + 0.034 * (soft(4, 343) - 1) + edge * (0.022 * step(t, 0, 0.03) * np.exp(-t * 9) - 0.034 * step(t, 0.72, 0.98) - 0.022 * step(t, 0.90, 0.99))
    s.lab += tone[..., None] * [1, -0.08, -0.04]; s.height += 0.10 * edge * (0.5 - t)


def fingers(s, x, y, q, way, bend, tips):
    """Spur einer Hand: drei gebogene Rillen dicht nebeneinander, am Ansatz am tiefsten, dann auslaufend. Der Schatten liegt auf der Lichtseite, gegenüber fängt die Rille Licht: Sonst liest man Wülste."""
    own = int(1000 * x); r = rng([own, 3]); c, e = np.cos(np.radians(way)), np.sin(np.radians(way)); at, a, b = s.window(x, y, q * 1.25); u, side = a * c + b * e, b * c - a * e; deep = np.zeros(u.shape)
    for j in range(3):
        start = -q * (0.95 - 0.15 * abs(j - 0.9) + 0.05 * r.normal()); long = q * r.uniform(1.45, 1.95); t = (u - start) / long; on = np.clip(t, 0, 1); wide = q * 0.205 * (1 - 0.10 * on) * (1 + 0.05 * np.sin(5 * on + own + j))
        d = np.hypot((t - on) * long * 0.9, side - (j - 1) * q * 0.37 * (1 + 0.10 * on) - bend * q * (on * on - 0.3) * 1.4) / wide
        deep = np.maximum(deep, np.clip(1 - d * d, 0, 1) ** 1.3 * (1 - 0.40 * step(t, 0.03, 0.35) if tips else 0.8 * step(t, 0.0, 0.5)) * (1 - step(t, 0.25, 1.0)) * r.uniform(0.85, 1.0))
    gy, gx = np.gradient(deep); sun = (gx * SUN[0] + gy * SUN[1]) * N * q * 0.62
    s.lab[at] += (-0.010 * deep + 0.024 * np.tanh(sun * 1.5) * np.where(sun < 0, 1.25, 0.8) - 0.011 * step(-sun, 0.42, 0.62) * step(deep, 0.15, 0.40))[..., None] * [1, -0.10, -0.06]; s.height[at] -= 0.32 * deep


def dry(s, x, y, q):
    """Trockenrisse: ein feines, verzweigtes Netz zwischen unregelmäßigen Schollen, nach außen immer dünner."""
    r = rng([int(1000 * x), 5]); at, a, b = s.window(x, y, q * 1.3, q); pts = []
    for p in r.uniform(-1.3, 1.3, (4000, 2)) * q:
        if all(np.hypot(*(p - o)) > q * 0.32 for o in pts): pts.append(p)
    far = np.stack([np.hypot(a - p[0], (b - p[1]) * 1.2) for p in pts]); order = np.argsort(far, 0)[:2]; d0, d1 = np.take_along_axis(far, order, 0); i, j = order; gone = r.random((len(pts),) * 2); gone = np.minimum(gone, gone.T)
    w = 0.0038 * (1 - step(np.hypot(a / 1.25, b) / q, 0.10, 0.95)) * (0.4 + 1.2 * s.pen[at]); line = cover((d1 - d0) / 2 - w) * (gone[i, j] > 0.14) * step(w, 0.0002, 0.0014)
    s.lab[at] += np.roll(line, (N // 256,) * 2, (0, 1))[..., None] * [0.018, 0, 0.002]; s.lab[at] += line[..., None] * [-0.095, 0.005, -0.008]; s.height[at] -= 0.25 * line


@lru_cache
def clay_sheets():
    """Lehm: weiche Schichten, in denen Finger Spuren gezogen haben, dazu feine Trockenrisse. Blass, damit er auch bei Rot-Grün-Schwäche nicht aussieht wie Gras, und eher ockergelb als rosa, sonst wird Haut daraus."""
    sheets = []
    for v, (cracks, hands) in enumerate(CLAYS):
        s = Sheet(CLAY, wobble=0.006, seed=17, wide=2); s.height[:] = 0.5; layers(s, v)
        for k in hands: fingers(s, *k)
        for k in cracks: dry(s, *k)
        sheets.append(s)
    return calm(flatten(sheets, rows=True), 0.009)


def clay(v):
    s = clay_sheets()[v]; return s.image, s.bumps(0.36, 0.92)


# --- Sand, Waldboden, Schnee --------------------------------------------------------------------------------------------------

SAND = "#dfc58f"
FORKS = [[((0.36, 0.50), (0.66, 0.40)), ((1.40, 0.30), (1.58, 0.62))], [((0.62, 0.62), (0.34, 0.72))], [((1.34, 0.52), (1.68, 0.44)), ((0.62, 0.30), (0.40, 0.36))]]  # je Doppelblatt: hier gabelt sich eine Welle, dort endet eine


def ripples(s, v):
    """Windwellen, drei je Block, nach rechts leicht steigend: lange Luvseite, am Kamm hell, dahinter die kurze Leeseite im Schatten. Sie gabeln sich, enden und
    verlaufen stellenweise ganz: Gleichmäßige gerade Linien läsen sich als Bretter."""
    keep = np.tile(inside(0.16), (1, 2)); own = lambda seed: keep * (soft(3, seed + v) - 1); y, x = np.mgrid[0:N, 0:2 * N] / N
    phase = 3 * y + x + 0.80 * soft(2, 351, 2) + 0.55 * own((510, 500, 440)[v]); ends = np.ones(x.shape)
    for a, b in FORKS[v]:  # zwei Wirbel: Zwischen ihnen liegt eine Welle mehr. Zum Blockrand hin auf null, sonst gäbe es eine Naht
        turn = np.arctan2(y - a[1], x - a[0]) - np.arctan2(y - b[1], x - b[0]); phase += np.tile(inside(0.24), (1, 2)) * ((turn + np.pi) % (2 * np.pi) - np.pi) / (2 * np.pi)
        for p in (a, b): ends *= step(np.hypot(x - p[0], y - p[1]), 0.02, 0.17)
    t = phase % 1; full = ends * levels(soft(3, 352) - 1 + 1.1 * own(450), -0.16, 0.16); lee = 0.10 + 0.16 * (1 - full)
    high = step(np.minimum(t / (1 - lee), (1 - t) / lee), 0, 1); return t, full, high


def flat_pebble(s, x, y):
    """Ein flacher Kiesel, halb im Sand: links oben liegt der Sand über seinem Rand, rechts unten ein kurzer Schatten."""
    r = rng(1811); at, a, b = s.window(x, y, 0.12, 0.09); d = rock(r, 0.066, 0.038, -0.22, 0.020, (7, 8))[0](a, b); gy, gx = np.gradient(d); sun = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); dark, lit = np.clip(-sun, 0, 1), np.clip(sun, 0, 1)
    c = tone(SAND, -0.022, 0.76, -5); body = cover(d + 0.007 * lit, 1.5); s.lay(at, cover(d - 0.014 * dark, 6) * 0.35, tone(SAND, -0.07, 1.05, -10)); s.lay(at, cover(d - 0.003 * dark) * step(dark, 0.05, 0.4), tone(SAND, -0.105, 0.95, -12)); s.lay(at, body, c)
    s.lab[at] += (body * cover(-d - 0.026 * step(dark, 0.05, 0.9), 2))[..., None] * [-0.022, 0.001, -0.003]; s.lab[at] += (body * cover(turned(lump(0.034, 0.016, 7, 0.12, 4), 12, -0.018, -0.012)(a, b), 3))[..., None] * [0.026, 0, 0.004]
    s.lay(at, body, height=0.50 + 0.05 * step(-d, 0, 0.035))


@lru_cache
def sand_sheets():
    sheets = []
    for v in range(3):
        s = Sheet(SAND, wobble=0.004, seed=18, wide=2); t, full, high = ripples(s, v)
        s.lab += ((0.038 * (high - 0.5) + 0.026 * np.exp(-(1 - t) * 14) - 0.040 * np.exp(-t * 9)) * (0.22 + 0.78 * full))[..., None] * [1, -0.05, 0.03]; s.height[:] = 0.4 + 0.12 * high * full
        sheets.append(s)
    sheets = calm(flatten(sheets, rows=True), 0.008); flat_pebble(sheets[3], 0.44, 0.46); return sheets  # erst nach dem Ausgleich, sonst bekäme er einen hellen Hof


def sand(v):
    s = sand_sheets()[v]; return s.image, s.bumps(0.36, 0.95)


LITTER, MOSS = "#6b603f", "#5c6e3f"


def needle_bundle(s, x, y, r, count=4, k=1.0):
    """Ein Bündel Nadelstreu, wie es vom Ast fällt: Paare aus einer Scheide, fast gleich gerichtet, leicht gegeneinander verschoben."""
    way = r.uniform(0, 360); c, e = np.cos(np.radians(way)), np.sin(np.radians(way))
    for j in range(count):
        off, far = (j - (count - 1) / 2) * 0.026 + r.normal() * 0.006, r.normal() * 0.022; w = way + r.normal() * 13; L = r.uniform(0.095, 0.145); px, py = x + c * far - e * off, y - e * far - c * off; colour = tone(LITTER, r.choice([0.030, 0.050, 0.072]) * k, 1.10, r.choice([-4, 2, 6]))
        at, a, b = s.window(px + np.cos(np.radians(w)) * L / 2, py - np.sin(np.radians(w)) * L / 2, L * 0.55 + 0.015); a, b = a + np.cos(np.radians(w)) * L / 2, b - np.sin(np.radians(w)) * L / 2
        for side in (-1, 1): f = turned(spindle(L * (1 - 0.12 * (side > 0)), 0.0098, bend=side * 0.05, belly=0.35, root=0.7, tip=2.0), w + side * 5); s.lay(at, cover(f(a - 0.003, b - 0.005), 3) * 0.32 * k, tone(LITTER, -0.10, 1.0, -8)); s.lay(at, cover(f(a, b)), colour, height=0.5)


def moss_lump(s, x, y, q, own, colour, k=1.0, flat=0.84):
    """Ein rundes Moospolster: links oben im Licht, rechts unten eine getuschte Schattenkante, auf der Kuppe zwei, drei helle Tupfer."""
    r = rng(own); at, a, b = s.window(x, y, q * 1.2 + 0.03); d = turned(lump(q, q * flat, own, 0.070, 6), r.uniform(-20, 20))(a, b); gy, gx = np.gradient(d); sun = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); dark, lit = np.clip(-sun, 0, 1), np.clip(sun, 0, 1); pen = s.pen[at]; body = cover(d)
    s.lay(at, cover(d - 0.014 * dark, 5) * 0.32 * k, tone(MOSS, -0.13, 0.9, 6)); s.lay(at, cover(d - 0.0050 * dark * (0.4 + 0.9 * pen)) * step(dark, 0.05, 0.4), tone(MOSS, -0.095 * k, 0.95, 10)); s.lay(at, body, colour)
    s.lab[at] += (body * cover(-d - q * 0.30 * step(dark, 0.0, 0.9) * (0.7 + 0.5 * pen), 2))[..., None] * [-0.022 * k, 0.001, -0.004]
    s.lab[at] += (body * cover(turned(lump(q * 0.56, q * 0.36, own + 1, 0.14, 5), 32, -q * 0.24, -q * 0.24)(a, b), 5))[..., None] * [0.016 * k, -0.002, 0.005]
    for _ in range(2 + int(30 * q)): g, far = r.uniform(1.6, 4.9), q * r.uniform(0.25, 0.75); s.lab[at] += (body * cover(turned(lump(0.013, 0.008, int(r.integers(999)), 0.1, 3), r.uniform(0, 180), np.cos(g) * far, np.sin(g) * far * flat - q * 0.1)(a, b)))[..., None] * [0.026 * k, -0.002, 0.007]
    s.lay(at, body, height=0.42 + 0.30 * step(-d, 0, q * 0.5)); return at, body


def moss_island(s, x, y, q, own, colour):
    """Mehrere Polster dicht an dicht: So hat das Moos einen gebuchteten Rand statt einzelner Kissen."""
    r = rng([own, 7]); m = 1 if q < 0.06 else int(3 + 32 * q); turn = r.uniform(0, 6.28); lie = r.uniform(0.6, 1.0); parts = []
    for j in range(m): far = 0.80 * q * np.sqrt((j + 0.15) / m) * (m > 1); g = turn + j * 2.4; parts.append((x + np.cos(g) * far * (1.35 - 0.35 * lie), y + np.sin(g) * far * lie, q * r.uniform(0.40, 0.60) if m > 1 else q, int(r.integers(1 << 20))))
    for px, py, w, o in sorted(parts, key=lambda p: p[1] + 0.4 * p[0]): moss_lump(s, px, py, w, o, colour + [0.005 * rng(o).normal(), 0, 0])


@lru_cache
def forest_sheets():
    """Waldboden: braune Nadelstreu, darauf flache Inseln aus runden Moospolstern. Beide fast gleich hell, sie trennt der Farbton: So bleibt der Boden ruhig."""
    sheets = []; tones = [tone(MOSS, -0.010, 1.0, 3), tone(MOSS, 0.0), tone(MOSS, 0.010, 1.02, -3)]
    for v in range(3):
        s = Sheet(LITTER, wobble=0.004, seed=19, wide=2); s.height[:] = 0.3
        items = scatter([(26, 0.085)], 195, v, gap=0.80, reach=1.4, wide=2); marks = balance(items, 5, 3, wide=2)
        for i in shuffled(items): x, y, q, own, *_ = items[i]; r = rng(own); at, a, b = s.window(x, y, q * 1.5); s.lay(at, cover(turned(lump(q * 1.2, q * 0.8, own, 0.16, 6), r.uniform(0, 180))(a, b), 8) * 0.6, tone(LITTER, (-0.020, 0.0, 0.014)[marks[i]], 1.0, (-6, 0, 5)[marks[i]]))
        for x, y, q, own, *_ in scatter([(12, 0.085)], 196, v, gap=0.95, reach=1.6, wide=2): needle_bundle(s, x, y, rng(own), 3 + own % 3)
        isles = scatter([(1, 0.205), (2, 0.155), (4, 0.090), (2, 0.045)], 197, v, gap=0.86, rim=1, reach=1.45, wide=2); marks = balance(isles, 4, 3, wide=2)
        for i in shuffled(isles): moss_island(s, *isles[i][:4], tones[marks[i]])
        for x, y, q, own, *_ in scatter([(2, 0.09)], 198, v, gap=1.5, rim=9, reach=1.7, wide=2): needle_bundle(s, x, y, rng(own), 2, 1.2)
        sheets.append(s)
    hues = [s.lab[:, k * N:(k + 1) * N, 1:].copy() for s in sheets for k in (0, 1)]; halves = calm(flatten(sheets, rows=True), 0.012)
    for s, hue in zip(halves, hues): s.lab[..., 1:] = hue  # der Ausgleich gilt nur der Helligkeit, sonst schimmerte das Moos der Nachbarn grün durch die Streu
    return halves


def forest_floor_top(v):
    s = forest_sheets()[v]; return s.image, s.bumps(0.24)


PADS = [(1.02, 0.34, 0.74), (2.03, 0.26, 0.64)], [  # Lappen der Moosdecke (Mitte, halbe Breite, Tiefe): die beiden auf den Blockrändern, dann je Doppelblatt die inneren
    [(0.42, 0.36, 0.83), (0.74, 0.16, 0.62), (1.56, 0.38, 0.79)], [(0.52, 0.44, 0.71), (1.38, 0.18, 0.66), (1.67, 0.32, 0.84)], [(0.29, 0.22, 0.65), (0.62, 0.34, 0.82), (1.46, 0.36, 0.69), (1.75, 0.18, 0.76)]]
THREADS = [[(0.52, 0.80, 1), (1.25, 0.76, 2)], [(0.80, 0.82, 3)], [(0.45, 0.84, 4), (1.60, 0.86, 5)]]  # Wurzelfäden zwischen den Lappen (x, bis zu dieser Tiefe, Zufallszahl)


@lru_cache
def moss_sides():
    """Moos quillt über die Kante: eine Decke aus runden Polstern, die in breiten, ungleich tiefen Lappen herunterhängt. Darauf Nadelstreu, darunter ein paar Wurzelfäden."""
    out = []; line = tone(MOSS, -0.15, 0.9, 14)
    for v in range(3):
        turf = Sheet(tone(MOSS, -0.030, 1.0, 5), wobble=0.004, seed=11, wide=2); turf.round = False; x2, y2 = np.tile(X, (1, 2)) + np.repeat([[0, 1]], N, 1), np.tile(Y, (1, 2)); mask = np.zeros(x2.shape)
        for x, deep, own in THREADS[v]: r = rng([194, own]); strand(turf, mask, x, deep + 0.06, 0.013, r.normal() * 5, r.choice([-1, 1]) * r.uniform(0.05, 0.10), tone(LITTER, 0.02), tone(LITTER, -0.10, 1.0, -8), 0.2, cast=(0.012, 0.3), glow=0.02, tip=3.0)
        deep = drape(x2 + turf.wx, PADS[0] + PADS[1][v], 0.52); base = cover(y2 + turf.wy - deep + 0.05); turf.lay(ALL, base, tone(MOSS, -0.030, 1.0, 5), height=0.3); mask = np.maximum(mask, base)
        items = [p for p in scatter([(9, 0.125), (14, 0.088), (16, 0.055)], 193, v, gap=0.62, reach=lambda q, own: (q * 1.2, -1, q * 1.2, -1), wide=2, where=lambda x, y, inner: y < drape(np.array(x), PADS[0] + (PADS[1][v] if inner else []), 0.52) - 0.045) if p[1] < 0.95]
        for x, y, q, own, *_ in sorted(items, key=lambda p: -p[1]):  # von unten nach oben, jedes Polster liegt auf denen darunter
            r = rng([own, 3]); part = step(y, 0.0, 0.8); at, body = moss_lump(turf, x, y, q, own, tone(MOSS, 0.030 - 0.036 * part + 0.007 * r.normal(), 1.03, -4 + 6 * part), 0.7, 0.78); mask[at] = np.maximum(mask[at], body)
        for i, x in enumerate((0.16, 0.48, 0.86, 1.20, 1.52, 1.84)): r = rng([192, i, v]); needle_bundle(turf, x + 0.02 * r.normal(), 0.08 + 0.26 * r.random(), r, 2 + i % 2, 1.0)
        out += hang(v, turf, mask, line)
    return out


def forest_floor_side(v): return moss_sides()[v]


# --- Festgetretene Erde -------------------------------------------------------------------------------------------------

TRODDEN = "#a48562"


@lru_cache
def trodden_sheets():
    """Festgetretene Erde rund um Häuser und auf Pfaden: glatt gelaufen und heller als frische, darin flache Mulden von Schritten, blanke Kiesel, von denen nur die Kuppe
    herausschaut, und ein paar verlorene Strohhalme. Keine Krumen: Daran erkennt man, dass hier jeden Tag jemand geht."""
    sheets = []; tones = [tone(TRODDEN, -0.020, 1.0, -3), tone(TRODDEN, 0.0), tone(TRODDEN, 0.018, 1.0, 3)]; under = tone(TRODDEN, -0.105, 1.0, -9)
    for v in range(3):
        s = Sheet(TRODDEN, wobble=0.006, seed=17, wide=2); s.height[:] = 0.5
        items = scatter([(8, 0.150), (16, 0.085)], 231, v, gap=0.72, reach=1.5, wide=2); marks = balance(items, 5, 3, wide=2)
        for i in shuffled(items):  # blank gelaufene Flächen, weich ineinander
            x, y, q, own, *_ = items[i]; r = rng(own); at, a, b = s.window(x, y, q * 1.5 + 0.02); d = turned(lump(q * r.uniform(1.0, 1.4), q * r.uniform(0.6, 0.85), own, 0.16, 5), r.uniform(0, 180))(a, b); s.lay(at, cover(d, 10) * 0.60, tones[marks[i]] + [0.003 * r.normal(), 0, 0])
        for x, y, q, own, *_ in scatter([(4, 0.095)], 232, v, gap=1.35, rim=1, reach=1.35, wide=2):  # Schritte: Ballen und Absatz, links oben liegt der Rand im Schatten, rechts unten fängt er Licht
            r = rng(own); way = r.uniform(0, 360); at, a, b = s.window(x, y, q * 1.35 + 0.02); ball, heel = turned(lump(q * 0.62, q * 0.44, own, 0.08, 3), way, 0.42 * q * np.cos(np.radians(way)), -0.42 * q * np.sin(np.radians(way))), turned(lump(q * 0.36, q * 0.34, own + 1, 0.06, 3), way, -0.66 * q * np.cos(np.radians(way)), 0.66 * q * np.sin(np.radians(way)))
            for form in (ball, heel):
                d = form(a, b); gy, gx = np.gradient(d); sun = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); body = cover(d, 3); s.lab[at] += (body * 0.5)[..., None] * [-0.020, 0.001, -0.002] + (body * cover(-d - 0.012 * np.clip(sun, 0, 1), 4))[..., None] * [-0.034, 0.002, -0.005] + (cover(d - 0.007, 3) * (1 - body) * np.clip(-sun, 0, 1))[..., None] * [0.024, -0.001, 0.004]; s.lay(at, body, height=0.5 - 0.16 * step(-d, 0, q * 0.25))
        for x, y, q, own, size, crosses in scatter([(2, 0.034), (5, 0.021), (6, 0.013)], 233, v, gap=1.6, rim=1, reach=1.5, wide=2):
            r = rng(own); at, a, b = s.window(x, y, q * 1.6 + 0.03); d = turned(lump(q * 1.1, q * 0.85, own, 0.12, 4), r.uniform(0, 180))(a, b); gy, gx = np.gradient(d); sun = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); dark = np.clip(-sun, 0, 1); body = cover(d, 1.5)
            s.lay(at, cover(d - 0.30 * q * dark, 5) * 0.30, under); s.lay(at, body, tone(PEBBLE, 0.02 + 0.02 * r.normal()) if own % 3 == 0 else tones[2] + [0.018, 0, 0.002]); s.lab[at] += (body * cover(-d - q * 0.45 * step(dark, 0.05, 0.9), 2))[..., None] * [-0.034, 0.001, -0.004]; s.lay(at, body, height=0.52 + 0.14 * step(-d, 0, q * 0.8))
        for x, y, q, own, *_ in scatter([(1, 0.055)], 234, v, gap=1.6, rim=9, reach=1.4, wide=2):  # Stroh
            r = rng(own); L = q * r.uniform(1.4, 2.2); way = r.uniform(0, 180); at, a, b = s.window(x, y, L * 0.6 + 0.015); f = turned(spindle(L, 0.010, bend=r.normal() * 0.06, belly=0.5, root=0.8, tip=3.0), way, -L / 2 * np.cos(np.radians(way)), L / 2 * np.sin(np.radians(way)))
            s.lay(at, cover(f(a - 0.004, b - 0.006), 3) * 0.35, under); s.lay(at, cover(f(a, b)), 0.6 * STRAW[2] + 0.4 * ink(TRODDEN) + [0.03, 0, 0], height=0.60)
        sheets.append(s)
    return calm(flatten(sheets, rows=True), 0.016)


def trodden(v):
    s = trodden_sheets()[v]; return s.image, s.bumps(0.22)


# --- Stein ------------------------------------------------------------------------------------------------------------

BASE, JOINT = ink(STONE), ink("#4e474d")
GREYS = [BASE + np.array(v) for v in ([-0.048, 0.0036, -0.0105], [-0.018, 0.0012, -0.0036], [0.018, 0.0003, 0.0012], [0.046, 0.0010, 0.0046])]  # dunkel und kühl bis hell und warm
SLABS = {0: 0.8, 10: 0.8, 12: 0.9}  # von Hand ausgesucht. Anordnung innen: Kraft
BROAD = [(1.95, 0.06, 0.23, 5, 0, True), (1.05, 0.95, 0.20, 14, 0, True), (1.02, 0.47, 0.21, 23, 0, True), (0.42, 0.985, 0.22, 33, 0, True)]  # große Platten über den Blockecken und zwei Kanten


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
    run = step(np.sin(way + r.random() * 6.28) + 0.75 * np.sin(2 * way + r.random() * 6.28), -0.45, 0.55); k = 0.5 if seam_ else (1.05, 0.8, 0.6)[size] * (0.75 + 0.25 * mood); soft = min(k, 1); joint = JOINT + [0.045 * step(k, 0.75, 1.0), 0, 0]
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
    """Fels aus übereinander liegenden Platten in vier Grautönen. Über jede Blockecke läuft eine große Platte, sonst wirkt die Wand gemauert; Fugen auf
    dem Rand sind halb so dunkel. Doppelblatt: Dieselben Randplatten kommen erst zwei Blöcke weiter wieder."""
    sheets = []
    for v, mood in SLABS.items():
        s = Sheet(STONE, wobble=0.005, seed=12, wide=2); s.height[:] = 0.35; s.lab[:] = BASE + [-0.012, 0.0005, -0.002]; items = pave([(4, 0.22, False), (4, 0.15, True), (6, 0.09, True)], lambda q, own: slab_shape(q, own)[0], 28, v, wide=2, corners=BROAD); greys = balance(items, 7, 4, wide=2)
        for i in sorted(range(len(items)), key=lambda i: items[i][3] % 997 + (-999 if i < len(BROAD) else 0 if items[i][5] else 299)): slab(s, items[i], greys[i], mood)  # Randplatten eher unten, in allen Fassungen gleich gereiht
        sheets.append(s)
    return calm(flatten(sheets, rows=True), 0.013)


def stone(v):
    s = stone_sheets()[v]; return s.image, s.bumps(0.22)


# --- Wasser: ein Bild voller Maße für den Shader --------------------------------------------------------------------------------

def water():
    """512 x 512, läuft in alle Richtungen um. Rot und grün: Neigung runder Wellen (Mitte 0.5). Blau: Netz aus geschwungenen Lichtlinien, wie die Sonne es auf den Grund
    wirft. Alpha: weiche Flecken, aus denen am Ufer Schaum wird."""
    dx, dy = slope(blur(noise(5, 221, 2, 0.35), 0.008)); most = max(np.abs(dx).max(), np.abs(dy).max()); bend = [(noise(4, 222 + i, 2, 0.4) - 0.5) * 0.11 for i in (0, 1)]
    _, border, _ = cells(points(42, 225), dx=bend[0], dy=bend[1]); border = blur(border, 0.0055); pen = levels(noise(6, 226, 2), 0.28, 0.72); wide = 0.0085 + 0.0095 * pen ** 1.5
    net = np.clip((1 - step(border, wide * 0.5, wide * 1.5)) * (0.35 + 0.65 * pen) + 0.30 * np.exp(-border / 0.030) * (0.3 + 0.7 * pen), 0, 1)
    near, _, _ = cells(points(150, 227), dx=bend[0] * 0.4, dy=bend[1] * 0.4); froth = blur(np.clip(1 - near / 0.075, 0, 1) ** 0.8, 0.004) * (0.45 + 0.55 * levels(noise(5, 228, 2), 0.3, 0.7))
    return np.stack([0.5 + 0.5 * dx / most, 0.5 + 0.5 * dy / most, net, levels(froth)], -1)


# --- Schnee -------------------------------------------------------------------------------------------------------

SNOW = "#dfe8ee"; SHADE, BRIGHT = ink("#c0d1e1") - ink(SNOW), ink("#eff4f6") - ink(SNOW)  # so weit gehen Schatten und Licht
DRIFTS = [(0.93, 0.52, 0.72), (1.92, 0.34, 0.60)], [[(0.36, 0.34, 0.58), (1.50, 0.40, 0.68)], [(0.42, 0.44, 0.76), (1.52, 0.30, 0.59)]]  # Wülste der Schneewechte (Mitte, halbe Breite, Tiefe): die auf den Blockrändern, dann je Doppelblatt die inneren. Breit und ungleich, viele schmale sehen aus wie Spitzendeckchen
SNOW_TWIG = [[(0.36, 0.560, 0.270)], [(0.28, 0.500, 0.190), (0.72, 0.625, 0.190)], [(0.60, 0.600, 0.290)], [(0.25, 0.610, 0.165), (0.67, 0.510, 0.230)]]


def drift(s, x, y, length, width, way, bow, k):
    """Flache Schneewehe: links oben der helle Kamm, darunter fällt ein blauer Schatten weich ab. Beide Enden laufen aus."""
    at, a, b = s.window(x, y, length + 0.02, length * 0.45 + width); c, e = np.cos(np.radians(way)), np.sin(np.radians(way)); u, v = (a * c - b * e) / length, a * e + b * c; t = np.clip(1 - u * u, 0, 1); v = v - bow * length * u * u
    s.lab[at] += k * (t ** 0.9)[..., None] * ((step(v, -0.005, 0.007) * (1 - step(v, 0, width * (0.35 + 0.65 * t))))[..., None] * SHADE * 0.62 + (step(-v, -0.006, 0.004) * (1 - step(-v, 0, width * 0.7)))[..., None] * BRIGHT * 0.65)
    s.height[at] += 0.5 * k * t * np.where(v < 0, step(v, -width * 1.3, 0), 1 - step(v, 0, width * 0.8))


@lru_cache
def snow_sheets():
    """Schneedecke: wenige lange Wehen und dazwischen Ruhe. Kein Glitzer, keine Körnung."""
    sheets = []
    for v in range(2):
        s = Sheet(SNOW, wobble=0.008, seed=20, wide=2); s.height[:] = 0.3; s.lab += np.clip((1 - soft(2, 361, 1)) * 2.4, -0.25, 0.25)[..., None] * SHADE
        for d in DRIFTS + OWN_DRIFTS[v]: drift(s, *d)
        sheets.append(s)
    return calm(flatten(sheets, rows=True), 0.010)


def snow_top(v):
    s = snow_sheets()[v]; return s.image, s.bumps(0.30, 0.85) + 1e-4  # ebene Stellen runden sonst mal auf 127, mal auf 128: im Test sieht das aus wie eine Naht


def snow_load(s, base, tongues, melt):
    """Schnee auf einer Blockseite: eine dicke Decke, die in runden Zungen über die Kante hängt, alles in einem einzigen weichen Umriss. melt: so weit fließen die Zungen ineinander."""
    x, y = X + s.wx, Y + s.wy; d = y - base - 0.020 * np.sin(2 * np.pi * x + 0.7) - 0.012 * np.sin(4 * np.pi * x + 3.9); shine = np.zeros((N, N))
    for middle, deep, half in tongues:
        u = (x - middle + 0.5) % 1 - 0.5 + 0.10 * (y - base); end = min(half * 0.95, deep - base * 0.55); e = (np.hypot(u / half, np.maximum(y - deep + end, 0) / end) - 1) * half; m = np.clip(0.5 + 0.5 * (e - d) / melt, 0, 1); d = e * (1 - m) + d * m - melt * m * (1 - m)
        shine = np.maximum(shine, cover(turned(lump(half * 0.55, half * 0.34, int(1000 * middle), 0.12, 3), 12)(u + half * 0.22, y - deep + end * 0.95), 22))
    return snow_coat(s, d, shine)


def snow_coat(s, d, shine):
    """Die Decke mit dem Umriss d malen: Schatten auf dem Grund, blaue Unterkante, runder Bauch."""
    gy, gx = np.gradient(d); dark = np.clip((gx * 0.42 + gy * 0.91) / (np.hypot(gx, gy) + 1e-9), 0, 1); body = cover(d, 1.5)
    s.lay(ALL, (1 - step(np.roll(d, 9, 0), -0.005, 0.065)) * 0.45, ink("#53658a")); s.lay(ALL, cover(d - 0.005 * dark * (0.5 + 0.8 * s.pen)), ink("#8298b7")); s.lay(ALL, body, ink(SNOW) + 0.5 * BRIGHT)
    s.lab += (body * dark * (0.75 * (1 - step(-d, 0.010, 0.080)) + 0.65 * cover(-d - 0.017 * dark * (0.5 + 0.9 * s.pen), 2)))[..., None] * SHADE + (body * shine)[..., None] * BRIGHT * 0.45
    s.lay(ALL, body, height=0.72 + 0.28 * step(-d, 0, 0.07)); return body


@lru_cache
def snow_sides():
    """Wechte: eine dicke Schneedecke, die in weiten Bögen über die Felskante quillt. Oben rundet sie sich ins Licht, unten hängt der Bauch im Schatten: Im Schatten des Hangs trüge sie sonst keine Form."""
    out = []
    for v in range(2):
        lobes = DRIFTS[0] + DRIFTS[1][v]; pair = [copy.deepcopy(s) for s in stone_sheets()[2 * v:2 * v + 2]]; near = []
        for k, s in enumerate(pair):
            x = X + k + s.wx; line = drape(x, lobes, 0.50, 0.045); d = (Y + s.wy - line) / np.hypot(1, np.gradient(line, 1 / N, axis=1)); shine = np.zeros((N, N))
            for middle, half, deep in lobes: shine = np.maximum(shine, (deep > 0.65) * cover(turned(lump(half * 0.42, 0.075, int(1000 * middle), 0.12, 3), 6)((x - middle + 1.05) % 2 - 1, Y - deep + 0.20), 22))
            s.height = np.minimum(s.height, 0.25 + 3 * np.maximum(d, 0)); near.append(d < 0.3)  # unter dem Überhang liegt der Fels tiefer: Sonst blitzen seine Kanten am Saum auf
            body = snow_coat(s, d, shine)
            for far, strong in ((0.17, 0.55), (0.31, 0.42)): e = d + far + 0.018 * (s.pen - 0.5) + 0.04 * np.sin(2 * np.pi * (x + 3 * far)); s.lab += (body * step(e, -0.004, 0.004) * (1 - step(e, 0.0, 0.130)) * strong)[..., None] * SHADE  # der Schnee liegt in Schichten, wie der Wind sie gebracht hat
            s.lab += (body * (1 - step(Y + 0.5 * s.wy, 0.03, 0.17)))[..., None] * BRIGHT * 0.9 + (body * step(d, -0.48, 0.0))[..., None] * SHADE * 0.85
        beside = lambda a: np.pad(np.concatenate([a[1 - k][:, -RIM:], a[k], a[1 - k][:, :RIM]], 1), ((RIM, RIM), (0, 0)))
        for k, s in enumerate(pair): s.frame = np.where(beside(near), beside([p.height for p in pair]), s.frame); bumps = s.bumps(0.26); bumps[:4] = bumps[4]; out.append((s.image, bumps))
    return out


def snow_side(v): return snow_sides()[v]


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


FOLIAGE = [lch(0.448, 0.090, 148), lch(0.505, 0.108, 144), lch(0.558, 0.124, 140), lch(0.574, 0.124, 137)]  # Laub von der Tiefe (kühl) nach vorne (warm)
SUNLIT = lch(0.616, 0.136, 135)  # nur ein Büschel je Block: Sind alle vorderen so hell, verschwimmen die Kanten der Baumkrone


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
    for v in range(6):
        s = Sheet(LEAF, wobble=0.004, seed=14); s.lab[:] = FOLIAGE[0]; s.height[:] = 0.2
        for i, (count, size, gap, seed, split, line, vary) in enumerate(((24, 0.115, 0.70, 8041, 0.018, -0.020, 0.016), (12, 0.130, 0.80, 5710, 0.040, -0.045, 0.016), (8, 0.135, 0.84, 6634, 0.046, -0.020, 0.010))):
            items = scatter([(count, size)], seed, v, gap=gap, reach=twig_box); marks = balance(items, 4 + i, 3); star = max(range(len(items)), key=lambda k: min(items[k][0], 1 - items[k][0], items[k][1], 1 - items[k][1]))  # am weitesten innen
            for k in sorted(shuffled(items), key=lambda k: not items[k][5]):
                x, y, q, own, _, crosses = items[k]; r = rng(own); m = 0 if crosses and i == 2 else marks[k] - 1; colour = (SUNLIT if i == 2 and k == star else FOLIAGE[1 + i]) + [vary * m, -0.0015 * m, 0.004 * m]
                for dx, dy, w, length, width, bend in twig(q, own): leaf(s, x + dx, y + dy, w, length, width, bend, colour + [0.008 * r.normal(), 0, 0], FOLIAGE[0] + [line, 0, 0], split, i > 0)
        sheets.append(s)
    for s in flatten(sheets, rows=True): soft = blur(s.lab[..., 0], 0.028); s.lab[..., 0] -= 0.50 * (soft - soft.mean())  # helle Zweige auf dunklem Grund flimmern sonst in der Karte
    return sheets


def leaves(v):
    s = leaf_sheets()[v]; return s.image, relief(s.height, 0.35, 0.95)


NEEDLE = "#2f6550"


def crown(ground, tones, tuft, box, layers, seed, variants, soften=0.50, vary=(0.016, -0.0015, 0.004)):
    """Dichte Krone aus Büscheln in Lagen, hinten matt, vorne hell, gebaut wie leaf_sheets(). tuft(Blatt, x, y, q, Zufallszahl, Lage, Farbe) malt ein Büschel, box sagt, wie weit es reicht.
    layers: je Lage (Anzahl, Größe, Abstand, Zufallszahl). Der letzte Ton in tones gehört nur dem Büschel in der Mitte."""
    sheets = []
    for v in range(variants):
        s = Sheet(ground, wobble=0.004, seed=seed); s.lab[:] = tones[0]; s.height[:] = 0.2
        for i, (count, size, gap, own_) in enumerate(layers):
            items = scatter([(count, size)], own_, v, gap=gap, reach=box); marks = balance(items, 4 + i, 3); star = max(range(len(items)), key=lambda k: min(items[k][0], 1 - items[k][0], items[k][1], 1 - items[k][1])); last = i == len(layers) - 1
            for k in sorted(shuffled(items), key=lambda k: not items[k][5]):
                x, y, q, own, _, crosses = items[k]; m = 0 if crosses and last else marks[k] - 1; tuft(s, x, y, q, own, i, (tones[-1] if last and k == star else tones[1 + i]) + np.array(vary) * m)
        sheets.append(s)
    for s in flatten(sheets, rows=True): soft_ = blur(s.lab[..., 0], 0.028); s.lab[..., 0] -= soften * (soft_ - soft_.mean())
    return sheets


FIR = [lch(0.355, 0.052, 174), lch(0.425, 0.061, 170), lch(0.480, 0.070, 166), lch(0.510, 0.072, 163), lch(0.550, 0.076, 160)]  # Nadeln: kühler und dunkler als Laub


def fir_twigs(q, own):
    """Tannenbüschel: ein langer Zweig in der Mitte, zwei kürzere daneben, alle hängen aus einem Punkt nach unten: Liste (Winkel, Länge, halbe Breite, Zufallszahl)."""
    r = rng([own, 6]); down = -90 + r.normal() * 26; L = q * r.uniform(1.62, 1.82); out = [(down + side * r.uniform(36, 50), L * r.uniform(0.66, 0.80), q * 0.30, own + 7 + side) for side in (-1, 1)]
    return out + [(down + r.normal() * 5, L, q * 0.35, own)]


def fan_box(q, own):
    x, y = [0.02], [0.02]
    for w, L, W, _ in fir_twigs(q, own):
        c, e = np.cos(np.radians(w)), np.sin(np.radians(w))
        for u, v in ((0.35 * L, W), (0.35 * L, -W), (0.7 * L, 0.8 * W), (0.7 * L, -0.8 * W), (L * 1.03, 0)): x.append(u * c + v * e); y.append(-u * e + v * c)
    y = [v - q * 0.75 for v in y]; return -min(x) + 0.004, -min(y) + 0.004, max(x) + 0.010, max(y) + 0.012


def fir_twig(a, b, L, W, own):
    """Ein Zweig entlang a: Nadeln stehen links und rechts schräg nach vorn. Ergebnis: Abstand zum Umriss, Lage auf der Nadel 0..1, Seite."""
    slant, pitch, side = 0.72, 0.0245, np.where(b < 0, 0, 1); q = np.abs(b); foot = a - q / np.tan(slant); at = foot / pitch + 0.5 * side; k = np.floor(at).astype(int); hair = rng([own, 3]).uniform(0.86, 1.10, (2, 64))[side, np.clip(k, 0, 63)]
    t = np.clip((k + 0.5 - 0.5 * side) * pitch / L, 0, 1); far = np.maximum(W * np.minimum(1, 0.62 + 2.2 * t) * (1 - 0.62 * t ** 2.2) * hair, 0.004); out = q / far; needle = np.abs(at - k - 0.5) * pitch * np.sin(slant) - 0.0088 * np.sqrt(np.clip(1.06 - out ** 2.4, 0, 1))
    d = np.where(out > 1.03, np.maximum(needle, (q - far) * 0.8), needle); d = np.where((foot < 0) | (foot > L * 0.90), 9.0, d)
    core = q - 0.50 * W * np.clip(np.minimum(1, 0.5 + 3 * a / L) * (1 - (np.clip(a, 0, L) / L) ** 2), 0, 1); core = np.where(a < 0, np.hypot(a, b) - 0.006, np.where(a > L * 0.97, 9.0, core)); tip = turned(spindle(L * 0.30, 0.017, belly=0.4, root=0.7, tip=2.0), 0, L * 0.72)(a, b)
    return np.minimum(np.minimum(d, core), tip), np.clip(np.maximum(out, 1.4 * (a / L - 0.62)), 0, 1), side


def fan(s, x, y, q, own, layer, colour):
    """Drei Zweige als ein Büschel. Innen dunkler, die Nadelspitzen werden blaugrün heller, jeder Zweig hat eine Licht- und eine Schattenseite."""
    y = y - q * 0.75; k = (0.55, 1.0, 1.15)[layer]; line = FIR[0] + [(-0.012, -0.045, -0.040)[layer], 0, 0]
    for w, L, W, seed in fir_twigs(q, own):
        c, e = np.cos(np.radians(w)), np.sin(np.radians(w)); at, a, b = s.window(x + c * L / 2, y - e * L / 2, abs(c) * L / 2 + abs(e) * W + 0.025, abs(e) * L / 2 + abs(c) * W + 0.025); a, b = a + c * L / 2, b - e * L / 2
        u, v = a * c - b * e, a * e + b * c; d, out, side = fir_twig(u, v, L, W, seed); body, _ = s.piece(at, d, colour, line, line=(0.0010, 0.0060)); sunny = 1 if e * SUN[0] + c * SUN[1] > 0 else 0
        s.lab[at] += (body * (step(out, 0.25, 1.0) * 0.062 - 0.016))[..., None] * np.array([1, -0.06, 0.02]) * k; s.lab[at] += (body * (side != sunny))[..., None] * [-0.020 * k, 0.001, -0.004]
        if layer: s.lay(at, body * cover(np.abs(v) - 0.0030 * (1 - 0.6 * np.clip(u / L, 0, 1)), 1.5) * step(0.86 - u / L, 0, 0.3) * 0.55, tone(BARK, -0.02, 0.8))
        s.lay(at, body, height=0.40 + 0.14 * layer + 0.20 * step(-d, 0, 0.012))


@lru_cache
def needle_sheets():
    """Tannengrün in drei Lagen: Büschel aus je drei Zweigen, die nach unten hängen."""
    return crown(NEEDLE, FIR, fan, fan_box, ((30, 0.130, 0.56, 8111), (13, 0.140, 0.72, 5811), (8, 0.150, 0.80, 6711)), 21, 6)


def needles(v):
    s = needle_sheets()[v]; return s.image, relief(s.height, 0.35, 0.95)


def snowy_needles(v):
    """Tannengrün, auf dem oben dick der Schnee liegt."""
    s = copy.deepcopy(needle_sheets()[v]); below = np.pad(s.height, RIM, "wrap")[RIM:2 * RIM]; snow_load(s, 0.42, SNOW_TWIG[v], 0.055)
    s.frame = np.pad(s.height, RIM, "wrap"); s.frame[:RIM] = s.frame[RIM]; s.frame[-RIM:] = below; return s.image, s.bumps(0.30, 0.9)  # darunter gehen die Nadeln weiter


OLIVE = [lch(0.505, 0.062, 126), lch(0.588, 0.083, 121), lch(0.640, 0.098, 117), lch(0.668, 0.102, 115), lch(0.698, 0.104, 113)]  # Laub des Schirmbaums: graues Oliv
POPLAR = [lch(0.482, 0.096, 145), lch(0.586, 0.120, 139), lch(0.652, 0.134, 135), lch(0.680, 0.138, 132), lch(0.712, 0.142, 129)]  # Laub der Pappel: gelber und heller als das des Laubbaums


def tufts(leaves):
    """Aus einer Liste von Blättern (dx, dy, Winkel, Länge, Breite) die Reichweite eines Büschels machen."""
    def box(q, own):
        x, y = [], []
        for dx, dy, w, length, width in leaves(q, own):
            c, e = np.cos(np.radians(w)), np.sin(np.radians(w))
            for t, k in ((0, 0.3), (0, -0.3), (0.4, 0.5), (0.4, -0.5), (0.75, 0.35), (0.75, -0.35), (1, 0)): u, v = t * length, k * width; x.append(dx + u * c + v * e); y.append(dy - u * e + v * c)
        return -min(x) + 0.006, -min(y) + 0.006, max(x) + 0.012, max(y) + 0.014
    return box


def sprig(q, own):
    """Zweig des Schirmbaums: kleine runde Blätter abwechselnd links und rechts, eins an der Spitze."""
    r = rng([own, 4]); way = r.uniform(0, 360); c, e = np.cos(np.radians(way)), np.sin(np.radians(way)); n = 4 + own % 3; out = []
    for j in range(n):
        t = (j / (n - 1) - 0.62) * 1.25 * q; side = 0 if j == n - 1 else (-1) ** (j + own); w = way + side * r.uniform(50, 76) + r.normal() * 8; L = q * r.uniform(0.66, 0.84); out.append((c * t, -e * t, w, L, L * r.uniform(0.66, 0.78)))
    return out


def leather(s, x, y, q, own, layer, colour):
    """Runde ledrige Blätter mit breitem mattem Glanz, vorne dazu ein paar blasse Dornen."""
    r = rng([own, 8]); line = OLIVE[0] + [(-0.020, -0.060, -0.060)[layer], 0, 0]; leaves = sprig(q, own)
    if layer:
        (ax, ay, *_), (bx, by, *_) = leaves[0], leaves[-1]; way = np.degrees(np.arctan2(ay - by, bx - ax)); far = np.hypot(bx - ax, by - ay); at, a, b = s.window(x + (ax + bx) / 2, y + (ay + by) / 2, far * 0.6 + 0.01); s.lay(at, cover(turned(spindle(far, 0.0085, belly=0.1, root=1.0, tip=3.0), way, (ax - bx) / 2, (ay - by) / 2)(a, b)), tone(BARK, 0.02, 0.8), height=0.45)  # der Zweig
        for j in range(own % 4 == 0):
            dx, dy, w, L, _ = leaves[1 + 2 * j % (len(leaves) - 1)]; w += r.choice([-1, 1]) * r.uniform(62, 84); at, a, b = s.window(x + dx, y + dy, q * 0.8); thorn = turned(spindle(q * 0.62, 0.0115, belly=0.05, root=1.0, tip=1.0), w); s.lay(at, cover(thorn(a - 0.003, b - 0.004), 2) * 0.6, line); s.lay(at, cover(thorn(a, b)), tone(colour, 0.08, 0.60, -14), height=0.55)
    for dx, dy, w, L, W in sorted(leaves, key=lambda p: p[1]):
        c, e = np.cos(np.radians(w)), np.sin(np.radians(w)); at, a, b = s.window(x + dx + c * L / 2, y + dy - e * L / 2, L * 0.62 + 0.018); fill = colour + [0.010 * r.normal(), 0, 0.002 * r.normal()]; d = turned(spindle(L * 1.04, W, belly=0.52, root=0.30, tip=2.6), w, -c * L / 2, e * L / 2)(a, b)
        body, _ = s.piece(at, d, fill, line, line=(0.0010, 0.0065)); across = a * e + b * c; sunny = 1 if e * SUN[0] + c * SUN[1] > 0 else -1; k = (0.6, 1.0, 1.1)[layer]
        s.lab[at] += (body * cover(-across * sunny, 1.5))[..., None] * [-0.024 * k, 0.001, -0.004]; s.lab[at] += (body * cover(turned(lump(L * 0.26, W * 0.17, own + 1, 0.1, 3), w, -L * 0.10, -L * 0.13)(a, b), 4))[..., None] * [0.034 * k, 0.001, -0.004]
        s.lay(at, body, height=0.38 + 0.15 * layer + 0.20 * step(-d, 0, W * 0.4))


@lru_cache
def dry_sheets():
    """Krone des Schirmbaums: dicht, klein, ledrig."""
    return crown("#7f8a45", OLIVE, leather, tufts(sprig), ((27, 0.122, 0.52, 9111), (17, 0.128, 0.64, 9211), (9, 0.132, 0.80, 9311)), 23, 4, 0.55)


def dry_leaves(v):
    s = dry_sheets()[v]; return s.image, relief(s.height, 0.30, 0.75)


HEART = [(1.0, 0.0), (0.88, 0.075), (0.70, 0.20), (0.50, 0.36), (0.30, 0.48), (0.12, 0.47), (0.00, 0.34), (-0.035, 0.17), (0.05, 0.0)]  # rechte Hälfte des Pappelblatts, Stiel links, Spitze rechts


def hearts(q, own):
    """Vier bis fünf Pappelblätter an einem hängenden Zweig, abwechselnd links und rechts, das letzte an der Spitze."""
    r = rng([own, 5]); n = 4 + own % 2; down = -90 + r.normal() * 38; c, e = np.cos(np.radians(down)), np.sin(np.radians(down)); out = []
    for j in range(n):
        t = (j / (n - 1) * 1.25 - 1.05) * q; side = 0 if j == n - 1 else (-1) ** (j + own); L = q * r.uniform(0.92, 1.16); out.append((c * t, -e * t, down + side * r.uniform(34, 66) + r.normal() * 8, L, L * r.uniform(0.92, 1.02)))
    return out


def flutter(s, x, y, q, own, layer, colour):
    """Herzförmige Blätter mit heller Mittelrippe, jedes für sich zu sehen."""
    r = rng([own, 9]); line = POPLAR[0] + [(-0.015, -0.050, -0.045)[layer], 0, 0]; k = (0.6, 1.0, 1.1)[layer]
    for dx, dy, w, L, W in hearts(q, own):
        c, e = np.cos(np.radians(w)), np.sin(np.radians(w)); at, a, b = s.window(x + dx + c * L / 2, y + dy - e * L / 2, L * 0.62 + 0.018); a, b = a + c * L / 2, b - e * L / 2; half = np.array(HEART) * [L, W]; pts = np.concatenate([half, half[-2:0:-1] * [1, -1]])
        d = turned(polygon(pts, 0.0025), w)(a, b); body, _ = s.piece(at, d, colour + [0.010 * r.normal(), 0, 0], line, line=(0.0012, 0.0070)); along = a * c - b * e; across = a * e + b * c; sunny = 1 if e * SUN[0] + c * SUN[1] > 0 else -1
        s.lab[at] += (body * cover(-across * sunny, 1.5))[..., None] * [-0.026 * k, 0.001, -0.004]
        if layer:
            veins = cover(np.abs(across) - 0.0022 * (1 - np.clip(along / L, 0, 1)))
            for t in (0.10, 0.34): veins = np.maximum(veins, 0.6 * cover(np.abs(np.abs(across) - 0.95 * (along - t * L)) / 1.38 - 0.0009) * step(along, t * L, t * L + 0.004) * step(-d, 0.004, 0.012))
            s.lab[at] += (body * veins)[..., None] * [0.046, -0.002, 0.006]
        s.lay(at, body, height=0.38 + 0.15 * layer + 0.18 * step(-d, 0, W * 0.35))


@lru_cache
def poplar_sheets():
    """Krone der Pappel: lockerer als der Laubbaum, dazwischen bleibt Tiefe."""
    return crown("#5f9440", POPLAR, flutter, tufts(hearts), ((20, 0.108, 0.70, 9411), (10, 0.116, 0.86, 9511), (6, 0.122, 0.98, 9611)), 24, 4, 0.55)


def light_leaves(v):
    s = poplar_sheets()[v]; return s.image, relief(s.height, 0.35, 0.9)


# --- Bretter, Balken, Putz ------------------------------------------------------------------------------------------------------

PLANK, BEAM, PLASTER = "#a67c52", "#6e4a32", "#dccba8"
JOINTS = ((0.157, 0.175), (0.504, 0.486), (0.794, 0.812))  # Fugen zwischen den drei Brettern je Block, Höhe am einen und am anderen Blockrand: Kein Brett ist überall gleich breit
BOARDS = ((0.022, -0.026), (-0.022, 0.014), (0.002, 0.028))  # Ton jedes Bretts an beiden Rändern, dazwischen verläuft er. Das dritte läuft über die Blockkante nach unten weiter
BUTTS, KNOTS = [[(1, 1.40)], [(0, 1.55)]], [[], [(1, 0.58)]]  # je Doppelblatt: hier stoßen zwei Bretter aneinander, dort sitzt ein Ast: (Brett, Stelle)


def across(a, b, x):
    """Von a am einen Blockrand zu b am anderen und wieder zurück, über zwei Blöcke."""
    return (a + b) / 2 + (a - b) / 2 * np.cos(np.pi * x)


def grain(s, x0, x1, line, w, change, k=1.0):
    """Maserlinie von x0 bis x1 entlang line(x), an beiden Enden dünn. change: um so viel anders als das Holz darunter."""
    cx = (x0 + x1) / 2; x = np.linspace(x0, x1, 9); high = line(x); cy = high.mean(); at, a, b = s.window(cx, cy, (x1 - x0) / 2, np.ptp(high) / 2 + w + 0.012); t = np.clip((a + cx - x0) / (x1 - x0), 0, 1)
    s.lab[at] += (k * cover(np.abs(b + cy - line(a + cx)) - w * np.sin(np.pi * t) ** 0.6 * (0.45 + 0.75 * s.pen[at])) * step(np.sin(np.pi * t), 0, 0.15))[..., None] * change


def peg(s, x, y, q, colour):
    """Holznagel: ein runder Kopf aus Hirnholz, der ein wenig vorsteht."""
    at, a, b = s.window(x, y, q + 0.02); d = lump(q, q * 0.94, int(977 * (x % 2) + 31 * y), 0.06, 3)(a, b); s.piece(at, d, tone(colour, 0.035, 0.95, 3), tone(colour, -0.22, 1.0, -12), line=(0.0015, 0.0045), cast=(tone(colour, -0.20, 1.0, -12), 0.012, 0.45), shade=(tone(colour, -0.03), q * 0.8, 0.9), light=(tone(colour, 0.085, 0.9, 6), q * 0.35, 0.9)); s.lay(at, cover(d), height=0.95)


@lru_cache
def plank_sheets():
    """Drei ungleich breite Bretter je Block, die über die Blockgrenzen weiterlaufen. Kaum ein Stoß: Kurze versetzte Bretter wären ein Ziegelverband aus Holz."""
    sheets = []; deep = tone(PLANK, -0.250, 0.95, -16); change = lambda l: tone(PLANK, l, 1.04 if l < 0 else 0.97, 90 * l) - ink(PLANK)
    for v in range(2):
        s = Sheet(PLANK, wobble=0.0035, seed=21, wide=2); y, x = np.mgrid[0:N, 0:2 * N] / N; x, y = x + s.wx, y + s.wy; edge = [lambda q, j=j: across(*j, q) for j in JOINTS]; top = [edge[0], edge[1], edge[2]]; low = [edge[1], edge[2], lambda q: 1 + edge[0](q + 1)]  # die nächste Blockreihe ist um einen Block versetzt
        rows = [(k, x + m, y + m, (y + m > top[k](x + m)) & (y + m <= low[k](x + m))) for k, m in ((0, 0), (1, 0), (2, 0), (2, 1))]
        for k, px, py, on in rows:
            shade = across(*BOARDS[k], px)
            for board, at_x in BUTTS[v]:
                if board == k: c = int(at_x); here = (px % 2 >= c) & (px % 2 < c + 1); shade = np.where(here, np.where(px % 2 < at_x, BOARDS[k][c % 2], BOARDS[k][(c + 1) % 2]), shade)
            q = (py - top[k](px)) / (low[k](px) - top[k](px)); s.lab += (on * (shade + 0.007 * (1 - q * 2)))[..., None] * (change(0.05) / 0.05); s.height += on * (0.62 + 0.03 * k)
        def lines(k, x0, x1, q, w, l, bow=0.006, turn=0.0, bend=0.0, at_x=0.0, strength=1.0):
            f = lambda u: top[k](u) + q * (low[k](u) - top[k](u)) + bow * np.sin(2.3 * np.pi * (u - x0) + turn) + bend * np.exp(-((u - at_x) / 0.085) ** 2); grain(s, x0, x1, f, w, change(l), strength)
        for k in range(3):
            for c in range(2):  # über die Blockgrenze, in allen Fassungen gleich
                r = rng([401, k, c]); lines(k, c - r.uniform(0.25, 0.42), c + r.uniform(0.25, 0.42), r.uniform(0.25, 0.42), 0.0040, -0.055, turn=r.random() * 6); lines(k, c - r.uniform(0.15, 0.40), c + r.uniform(0.20, 0.42), r.uniform(0.62, 0.80), 0.0032, -0.040, turn=r.random() * 6)
                lines(k, c - r.uniform(0.2, 0.45), c + r.uniform(0.2, 0.45), r.uniform(0.35, 0.7), 0.020, 0.012, turn=r.random() * 6); knot = [at_x for board, at_x in KNOTS[v] if board == k and int(at_x) == c]
                r = rng([402, k, c, v if k < 2 else 0])  # innen, je Fassung anders. Nur das Brett über der Blockkante ist überall gleich
                if knot:
                    for q, bend, l in ((0.16, -0.012, -0.045), (0.33, -0.030, -0.060), (0.67, 0.030, -0.060), (0.83, 0.013, -0.045)): lines(k, c + r.uniform(0.16, 0.24), c + r.uniform(0.86, 0.94), q, 0.0038, l, 0.002, 0, bend, knot[0])
                else:
                    for q in ((0.24, 0.55, 0.82), (0.36, 0.70), (0.20, 0.48, 0.76))[(k + c + v) % 3]: lines(k, c + r.uniform(0.08, 0.30), c + r.uniform(0.66, 0.92), q + r.normal() * 0.04, r.uniform(0.0028, 0.0042), r.choice([-0.070, -0.050, 0.030]), turn=r.random() * 6)
                    lines(k, c + r.uniform(0.08, 0.2), c + r.uniform(0.75, 0.92), r.uniform(0.3, 0.7), 0.026, r.choice([-0.014, 0.012]), turn=r.random() * 6)
        for k, at_x in KNOTS[v]:
            at, a, b = s.window(at_x, (top[k](at_x) + low[k](at_x)) / 2, 0.08, 0.06); d = lump(0.054, 0.034, 6, 0.035, 3)(a, b); b = b + 0.25 * a
            for far, l in ((-0.004, -0.060), (0.006, -0.095), (0.014, -0.120), (0.022, -0.185)): s.lay(at, cover(d + far + 0.0015 * np.sin(5 * np.arctan2(b, a) + 90 * far), 1.5), tone(PLANK, l, 1.06, 95 * l), height=0.58 - far * 4)  # Ringe im Ast, innen fast schwarz
            s.lab[at] += (cover(np.abs(d - 0.007) - 0.0024) * step(a * 0.5 + b, -0.01, 0.02))[..., None] * change(0.055); s.lab[at] += (cover(turned(spindle(0.046, 0.0065, belly=0.4, root=0.2), 24, -0.020, 0.010)(a, b)))[..., None] * change(-0.09)
        for k, at_x in BUTTS[v]:
            y0, y1 = top[k](at_x), low[k](at_x); at, a, b = s.window(at_x, (y0 + y1) / 2, 0.05, (y1 - y0) / 2); in_ = cover(np.abs(b) - (y1 - y0) / 2); a = a + 0.10 * b; s.lab[at] += (in_ * cover(np.abs(a + 0.016) - 0.012, 4))[..., None] * change(-0.045); s.lab[at] += (in_ * cover(np.abs(a - 0.010) - 0.0045))[..., None] * change(0.055); s.lay(at, in_ * cover(np.abs(a) - 0.0052), deep, height=0.2)
            for side in (-1, 1):
                for q in (0.27, 0.74): peg(s, at_x + side * 0.050 - 0.1 * (q - 0.5) * (y1 - y0), y0 + q * (y1 - y0), 0.0135, PLANK)
        for f in edge:  # Fugen: oben die Schattenseite des oberen Bretts, darunter die helle Kante des unteren
            far = y - f(x); press = 0.55 + 0.8 * s.pen; s.lab += cover(np.abs(far + 0.016) - 0.012, 5)[..., None] * change(-0.050); s.lab += (cover(np.abs(far - 0.0125) - 0.0050 * press) * step(s.pen, 0.10, 0.35))[..., None] * change(0.055); s.lay(ALL, cover(np.abs(far) - 0.0062 * press), deep, height=0.15); s.height -= 0.20 * np.exp(-(far / 0.018) ** 2)
        sheets.append(s)
    return [half for s in sheets for half in s.halves()]


def planks(v):
    s = plank_sheets()[v]; return s.image, s.bumps(0.30, 0.95)


def sweep(s, x, y, length, width, way, bow, k=1.0):
    """Ein Zug mit der Kelle: eine glatte, leicht gebogene Bahn, an deren unterer Seite ein feiner Grat stehen bleibt. Beide Enden laufen aus, man sieht keinen Umriss."""
    at, a, b = s.window(x, y, length + 0.02, length * 0.6 + width); c, e = np.cos(np.radians(way)), np.sin(np.radians(way)); u, v = (a * c - b * e) / length, a * e + b * c; v = v - bow * length * u * u; t = np.clip(1 - u * u, 0, 1) ** 1.3; pen = 0.45 + 0.75 * s.pen[at]
    above, below = np.exp(-np.maximum(-v, 0) / width) * step(-v, -0.003, 0.003), np.exp(-np.maximum(v, 0) / (width * 0.32)) * step(v, -0.003, 0.004); edge = cover(np.abs(v + 0.0045) - 0.0036 * pen, 1.5)
    s.lab[at] += (k * t * (0.013 * above + 0.017 * edge - 0.026 * below))[..., None] * [1, -0.05, -0.12]; s.height[at] += k * t * (0.10 * above - 0.03 * below)


def coat(s, v):
    """Lehmputz auf ein Blatt ziehen: lange Züge der Kelle in zwei Richtungen, dazu ein paar Strohhalme."""
    s.lab += (0.030 * (soft(5, 463) - 1))[..., None] * [1, 0.05, 0.25]
    for x, y, q, own, *_ in scatter([(4, 0.21), (3, 0.13)], 461, v, gap=0.70, reach=(1.25, 0.9), wide=2): r = rng([own, 2]); sweep(s, x, y, q * r.uniform(1.05, 1.35), q * r.uniform(0.38, 0.55), r.choice([-24, -14, 10, 28, 40]) + r.normal() * 5, r.choice([-1, 1]) * r.uniform(0.10, 0.30), r.uniform(0.7, 1.1))
    for c in range(2):
        r = rng([462, v, c])
        for _ in range(3): L, g = r.uniform(0.045, 0.085), r.uniform(-70, 70); at, a, b = s.window(c + r.uniform(0.18, 0.82), r.uniform(0.18, 0.82), 0.07); f = turned(spindle(L, 0.0085, bend=r.normal() * 0.12, belly=0.5, root=0.7, tip=2.5), g, -L / 2 * np.cos(np.radians(g)), L / 2 * np.sin(np.radians(g))); s.lay(at, cover(f(a - 0.003, b - 0.004), 2) * 0.5, tone(PLASTER, -0.075, 1.0, -6)); s.lay(at, cover(f(a, b)), tone(PLASTER, -0.055, 1.5, 4), height=0.62)


@lru_cache
def plaster_sheets():
    """Lehmputz: die ruhigste Wand von allen. In einer Fassung ein feiner Riss."""
    sheets = []
    for v in range(2):
        s = Sheet(PLASTER, wobble=0.004, seed=28, wide=2); s.height[:] = 0.5; coat(s, v)
        if v: way = [(0.34, 0.20), (0.40, 0.31), (0.385, 0.41), (0.46, 0.53), (0.47, 0.64), (0.55, 0.74)]; hair(s, way, 0.0050); hair(s, [(0.46, 0.53), (0.54, 0.57), (0.585, 0.65)], 0.0036)
        sheets.append(s)
    return calm(flatten(sheets), 0.006)


def hair(s, way, w):
    """Haarriss entlang einer Punktfolge, zu beiden Enden dünner: dunkle Linie, rechts unten eine helle Lippe."""
    xs, ys = zip(*way); at, a, b = s.window(np.mean(xs), np.mean(ys), np.ptp(xs) / 2 + 0.03, np.ptp(ys) / 2 + 0.03); far = np.full(a.shape if a.shape == b.shape else np.broadcast(a, b).shape, 9.0); t = np.zeros(far.shape); n = len(way) - 1; px, py = a + np.mean(xs), b + np.mean(ys)
    for i, ((x0, y0), (x1, y1)) in enumerate(zip(way, way[1:])): u = np.clip(((px - x0) * (x1 - x0) + (py - y0) * (y1 - y0)) / ((x1 - x0) ** 2 + (y1 - y0) ** 2), 0, 1); d = np.hypot(px - x0 - u * (x1 - x0), py - y0 - u * (y1 - y0)); t = np.where(d < far, (i + u) / n, t); far = np.minimum(far, d)
    thin = w * np.sin(np.pi * np.clip(t, 0.03, 0.97)) ** 0.6 * (0.6 + 0.6 * s.pen[at]); s.lab[at] += (cover(far - thin * 1.9, 1.5))[..., None] * [0.022, 0, 0]; s.lay(at, cover(far - thin * 0.62) * 0.85, tone(PLASTER, -0.200, 1.0, -14), height=0.25)


def plaster(v):
    s = plaster_sheets()[v]; return s.image, s.bumps(0.34, 1.0)


FRAME = 0.12  # so weit reicht der Rahmen des Fachwerks von jeder Blockkante herein. Zwei Nachbarn ergeben zusammen einen Balken


def level(s, y, r):
    """Ausschnitt um eine waagerechte Bahn über beide Blöcke des Doppelblatts, auch über die Blockkante hinweg."""
    iy = np.arange(int(np.floor((y - r) * N)), int(np.ceil((y + r) * N)) + 1); at = tuple(np.broadcast_arrays(iy[:, None] % N, (np.arange(2 * N)[None, :] + iy[:, None] // N * N) % (2 * N))); return at, np.arange(2 * N)[None, :] / N + s.wx[at], iy[:, None] / N - y + s.wy[at]


def timber(s, place, L, W, angle, own, colour):
    """Ein mit dem Beil behauener Balken über dem Putz: Ausschnitt um seine Mitte, Länge, Breite, Winkel. Kanten leicht wellig, oben links Licht, rechts unten Schatten auf dem Putz."""
    r = rng([own, 9]); c, e = np.cos(np.radians(angle)), np.sin(np.radians(angle)); at, a, b = place; u, w = a * c - b * e, a * e + b * c; wave = 0.0030 * np.sin(u * 4 * np.pi + r.random() * 6) + 0.0018 * np.sin(u * 9 * np.pi + r.random() * 6); d = np.maximum(np.abs(w + wave * 0.5) - W / 2 - wave, np.abs(u - (L == 2)) - L / 2 - (L == 2))
    deep = tone(BEAM, -0.150, 0.9, -12); body, _ = s.piece(at, d, colour, deep, line=(0.0010, 0.0040), cast=(tone(PLASTER, -0.230, 1.25, -16), 0.020, 0.42), shade=(colour + [-0.055, 0.001, -0.012], 0.020, 0.85), light=(colour + [0.055, -0.001, 0.010], 0.0085, 0.9)); lab = np.zeros(d.shape); on = lambda form, x, y, way: form((u - x + 1) % 2 - 1, w - y) if not way else turned(form, way)((u - x + 1) % 2 - 1, w - y)
    for i in range(int(6 * L)): lab = lab + cover(on(dab(W * r.uniform(0.7, 1.1), r.uniform(0.05, 0.10), own + i), r.uniform(-L / 2, L / 2), r.normal() * W * 0.12, 90 + r.normal() * 14), 3) * r.choice([-1, 1]) * r.uniform(0.007, 0.014)  # Flächen vom Beil
    for i in range(int(11 * L)): l = r.uniform(0.14, 0.40); lab = lab + cover(on(spindle(l, r.uniform(0.0055, 0.0095), bend=r.normal() * 0.05, belly=0.5, root=0.15, tip=1.6), r.uniform(-L / 2, L / 2 - l * 0.6), r.uniform(-0.42, 0.42) * W, r.normal() * 1.5)) * r.choice([-0.050, -0.036, 0.030])
    for i in range(max(1, int(L))): lab = lab + cover(on(spindle(r.uniform(0.16, 0.26), 0.013, bend=r.normal() * 0.04, belly=0.4, root=0.2, tip=1.6), i + r.uniform(-0.3, 0.1), r.uniform(-0.22, 0.22) * W, r.normal() * 2)) * -0.110  # Trockenriss
    s.lab[at] += (body * lab)[..., None] * [1, 0.02, 0.16]; s.lay(at, body, height=0.80)


@lru_cache
def half_timber_sheets():
    """Fachwerk: Balken über allen Blockkanten, dazwischen Lehmputz und eine Strebe. Gerade und ungerade Fassungen streben gegeneinander, im Schachbrett werden daraus große V."""
    sheets = []; tones = [tone(BEAM, l, c, h) for l, c, h in ((-0.012, 1.0, -3), (0.010, 1.0, 2), (0.024, 0.95, 4))]
    for v in range(2):
        s = Sheet(PLASTER, wobble=0.004, seed=28, wide=2); s.height[:] = 0.5; coat(s, v)
        for c in range(2): timber(s, s.window(c + 0.5, 0.5, 0.49), 1.12, 0.108, (45.5, -44.5)[c], 8100 + 10 * v + c, tones[2])
        for c in range(2): timber(s, s.window(c, 0.5, FRAME + 0.03, 0.44), 0.80, 2 * FRAME, 90, 8000 + c, tones[1])
        timber(s, level(s, 0.0, FRAME + 0.03), 2, 2 * FRAME, 0, 8020, tones[0])
        for c in range(2):
            for x, y in ((c - 0.060, 0.170), (c + 0.060, 0.172), (c - 0.058, 0.830), (c + 0.062, 0.828), *(((c + 0.215, 0.785), (c + 0.785, 0.215)) if c == 0 else ((c + 0.215, 0.215), (c + 0.785, 0.785)))): peg(s, x, y, 0.0155, tone(BEAM, 0.045))
        sheets.append(s)
    return [half for s in sheets for half in s.halves()]


def half_timber(v):
    s = half_timber_sheets()[v]; return s.image, s.bumps(0.32, 0.95)


BRICK, MORTAR = "#9a4f3d", "#b39e84"
OVER = (((-0.22, 0.16), (0.90, 1.33)), ((-0.08, 0.34), (0.72, 1.10)), ((-0.30, 0.06), (0.82, 1.26)), ((-0.15, 0.24), (0.66, 1.04)), ((-0.26, 0.12), (0.93, 1.33)))  # je Reihe die beiden Ziegel, die über einen Blockrand reichen: in allen Fassungen dieselben
COURSES = (0.098, 0.296, 0.502, 0.694, 0.900, 1.098)  # Fugen zwischen den Reihen. Die fünfte liegt über der Blockkante: Verliefe dort eine Fuge, stünde an jeder Kante eine harte Linie
BURNT = [(3, 1.40), (1, 0.53)]  # je Doppelblatt ein dunkler gebrannter Ziegel: (Reihe, Stelle)


def brick(s, x0, x1, y0, y1, colour, own):
    """Ein von Hand geformter Ziegel: Ecken abgestoßen, Kanten nicht ganz gerade, oben links hell, rechts unten Schatten auf dem Mörtel."""
    r = rng([own, 11]); j = lambda q: r.normal() * q; w, h = (x1 - x0) / 2 - 0.0135, (y1 - y0) / 2 - 0.0135; cut = r.uniform(0.004, 0.020, 4); pts = []
    for k, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))): cx, cy = sx * (w + j(0.003)), sy * (h + j(0.004)); a, b = (cx, cy - sy * cut[k]), (cx - sx * cut[k] * 1.3, cy); pts += [a, b] if sx * sy > 0 else [b, a]
    pts = np.array(pts); at, a, b = s.window((x0 + x1) / 2, (y0 + y1) / 2, w + 0.045, h + 0.045); d = polygon(pts * (1 - 0.006 / h), 0.006)(a, b); deep = tone(BRICK, -0.20, 0.60, 8)
    body, _ = s.piece(at, d, colour, deep, line=(0.0, 0.0050), broken=0.25, cast=(deep, 0.017, 0.50), shade=(colour + [-0.055, 0.001, -0.014], 0.020, 0.75), light=(colour + [0.060, -0.002, 0.010], 0.0095, 0.9)); lab = np.zeros(d.shape)
    for i in range(4): t = turned(dab(r.uniform(0.10, 0.22), r.uniform(0.022, 0.050), own + i), j(9), r.uniform(-w, w) * 0.8, r.uniform(-h, h) * 0.7)(a, b); lab += cover(t, 2.5) * r.choice([-1, 1]) * r.uniform(0.008, 0.016)
    s.lab[at] += (body * lab)[..., None] * [1, 0.05, 0.10]
    for i in range(int(r.integers(1, 4))):  # Poren und Krater vom Brennen
        px, py, q = r.uniform(-w, w) * 0.85, r.uniform(-h, h) * 0.7, r.uniform(0.005, 0.011); hole = lump(q * r.uniform(1.0, 1.7), q, own + 40 + i, 0.2, 3)(a - px, b - py); s.lab[at] += (body * cover(hole))[..., None] * [-0.060, -0.006, -0.012]; s.lab[at] += (body * cover(np.abs(hole - 0.003) - 0.002) * step(a - px + b - py, 0, 0.006))[..., None] * [0.040, 0, 0.012]
    s.lay(at, body, height=0.55 + 0.25 * step(-d, 0, 0.022) + a * j(0.5) + b * j(0.8))


@lru_cache
def brick_sheets():
    """Fünf Reihen Ziegel, ungleich lang, in hellem Mörtel, der hinter den Ziegeln zurückliegt."""
    sheets = []; tones = [tone(BRICK, -0.034, 0.96, -6), tone(BRICK, -0.010, 1.0, -2), tone(BRICK, 0.012, 0.98, 4), tone(BRICK, 0.036, 0.95, 10)]
    for v in range(2):
        s = Sheet(MORTAR, wobble=0.005, seed=22, wide=2); s.height[:] = 0.25; s.lab += (0.05 * (soft(9, 371) - 1))[..., None] * [1, 0, 0.1]; items = []
        for k, ((a0, a1), (b0, b1)) in enumerate(OVER):
            items += [(a0, a1, k, 1000 + k), (b0, b1, k, 2000 + k)]
            for c, (left, right) in enumerate(((a1, b0), (b1, 2 + a0))):
                r = rng([410, k, c, v if k < 4 else 0]); parts = max(1, round((right - left) / 0.40)); cuts = [left, *(left + (right - left) * (i + 1) / parts + r.uniform(-0.05, 0.05) for i in range(parts - 1)), right]; items += [(p, q, k, int(r.integers(1 << 20))) for p, q in zip(cuts, cuts[1:])]
        marks = balance([((p + q) / 2, (COURSES[k] + COURSES[k + 1]) / 2) for p, q, k, _ in items], 8, 4, reach=0.42, wide=2)
        for m, (p, q, k, own) in zip(marks, items):
            common = own <= 2005 or k == 4; row, at_x = BURNT[v]; colour = tone(BRICK, -0.058, 0.66, 4) if k == row and p < at_x < q else tones[own * 7 % 4 if common else m] + [0.006 * rng(own).normal(), 0, 0]; brick(s, p, q, COURSES[k], COURSES[k + 1], colour, own)
        sheets.append(s)
    return calm(flatten(sheets), 0.014)


def bricks(v):
    s = brick_sheets()[v]; return s.image, s.bumps(0.30, 0.95)


ASHLAR = sorted(STEIN, key=lambda c: c[0])  # dieselben sechs Steine wie an Pfeilern, Burg und Wachturm, dunkel bis hell
WALLS = (4, 14, 9)  # aus achtzehn ausgesucht: Anordnung der Steine je Doppelblatt, nur eine mit zwei flachen Steinen übereinander
LAYERS = (0.13, 0.36, 0.66, 0.87, 1.13)  # Fugen zwischen den Lagen. Die vierte liegt über der Blockkante, sonst stünde dort an jeder Kante eine Linie
BONDS = (((-0.17, 0.25), (0.84, 1.20)), ((-0.31, 0.15), (0.79, 1.28)), ((-0.12, 0.27), (0.70, 1.12)), ((-0.24, 0.19), (0.91, 1.36)))  # je Lage die beiden Steine, die über einen Blockrand reichen: in allen Fassungen dieselben


def bedded(s, stones, grow, gap, soft):
    """Steine, die wachsen, bis ihnen der Nachbar nahe kommt: So bleibt überall eine Fuge, nirgends überdecken sie sich. stones: (x, y, Reichweite, Form). Je Stein (Ausschnitt, a, b, Abstandsfeld)."""
    best, second, fields = np.full(s.height.shape, 9.0), np.full(s.height.shape, 9.0), []
    for x, y, reach, form in stones: at, a, b = s.window(x, y, reach); d = form(a, b); fields.append((at, a, b, d)); first = best[at]; second[at] = np.where(d < first, first, np.minimum(second[at], d)); best[at] = np.minimum(first, d)
    for at, a, b, d in fields: near = (d - np.where(d <= best[at], second[at], best[at])) / 2 + gap; far = d - grow; yield at, a, b, (far + near + np.hypot(far - near, soft)) / 2 - soft * 0.11


@lru_cache
def rubble_sheets():
    """Bruchsteinmauer: behauene Steine in Lagen, die keiner Schnur folgen, gemalt wie der Bruchstein der Häuser (hausblatt.py). So steht ein Tor in seiner Mauer wie vom selben Maurer."""
    sheets = []; k16 = np.arange(17) / 8
    for luck in WALLS:
        s = Sheet(FUGE, wobble=0.006, seed=23, wide=2); s.height[:] = 0.30; s.lab += (0.05 * (soft(7, 381) - 0.5))[..., None] * [1, 0, 0.1]
        lines = [rng([470, k]).normal(0, (0.010, 0.020, 0.020, 0.020)[k], 16) for k in range(4)]  # die oberste ruhiger: Dort stand sonst in jedem zweiten Block ein Stein mit Spitze
        lines[1][[3, 4, 5, 12]], lines[2][[4, 12]] = np.split(rng([471, luck]).normal(0, 0.020, 6), [4])  # nur dort liegt kein gemeinsamer Stein an, in jeder Fassung darf die Fuge anders laufen
        lines.append(np.roll(lines[0], 8)); level_ = lambda k, x: LAYERS[k] + np.interp(x % 2, k16, np.append(lines[k], lines[k][0])); stones = []
        for k, ((a0, a1), (b0, b1)) in enumerate(BONDS):
            lean = rng([472, k]).normal(0, 0.020, 4); stones += [(True, k, (a0, lean[0]), (a1, lean[1]), 1000 + k), (True, k, (b0, lean[2]), (b1, lean[3]), 2000 + k)]
            for c, (left, right) in enumerate((((a1, lean[1]), (b0, lean[2])), ((b1, lean[3]), (2 + a0, lean[0])))):
                r = rng([473, k, c, luck if k < 3 else 0]); parts = max(1, round((right[0] - left[0]) / r.uniform(0.26, 0.40))); wide_ = r.uniform(0.75, 1.3, parts).cumsum(); cuts = [left, *((left[0] + (right[0] - left[0]) * q / wide_[-1], r.normal(0, 0.020)) for q in wide_[:-1]), right]
                stones += [(k == 3, k, p, q, int(r.integers(1 << 20))) for p, q in zip(cuts, cuts[1:])]
        shapes = []; halved = False
        for common, k, (x0, l0), (x1, l1), own in sorted(stones, key=lambda q: not q[0]):  # gemeinsame zuerst: Dann bekommen sie überall denselben Ton
            r = rng([own, 9]); halved = k == 1 and x1 - x0 < 0.31 and not halved  # in der hohen Lage liegen mal zwei flache übereinander, nie zwei Paare nebeneinander: Vier Kleine beisammen zählt man auf jeder großen Mauer mit
            for top, low in ((0, 0.48), (0.52, 1)) if halved else ((0, 1),):
                pts = []
                for i, (x, lean_, t, dx, dy) in enumerate(((x0, l0, top, 1, 1), (x1, l1, top, -1, 1), (x1, l1, low, -1, -1), (x0, l0, low, 1, -1))):
                    cut = r.uniform(0.012, 0.045); p = np.array([x + lean_ * (2 * t - 1) + dx * 0.012, level_(k, x) * (1 - t) + level_(k + 1, x) * t + dy * 0.012]); two = [p + [0, dy * cut], p + [dx * cut * 1.2, 0]]; pts += two if dx * dy > 0 else two[::-1]
                pts = np.array(pts); middle = pts.mean(0); shapes.append((*middle, pts - middle + r.normal(0, 0.004, pts.shape), r))
        for m, (x, y, pts, r) in zip(balance(shapes, 9, 6, reach=0.45, wide=2), shapes): stein_malen(s, x, y, pts, ASHLAR[m] + [0.008 * r.normal(), 0, 0.002 * r.normal()], r, np.sqrt(np.ptp(pts[:, 0]) * np.ptp(pts[:, 1])) / 2)
        sheets.append(s)
    sheets = flatten(sheets); light = blur(sum(s.lab[..., 0] for s in sheets) / len(sheets), 0.010).mean(1)[:, None]
    for s in sheets: s.lab[..., 0] -= light - light.mean()  # jede Zeile gleich hell, sonst laufen die Fugen von weitem als Streifen durch. Spalten nicht: Das zöge Streifen durch die großen Steine
    return calm(sheets, 0.014)


def rubble(v):
    s = rubble_sheets()[v]; return s.image, s.bumps(0.30, 0.95)


# --- Stroh, Schindeln, Pflaster --------------------------------------------------------------------------------------------------

STRAW = [ink(c) for c in ("#7d582c", "#9c783a", "#b68f4b", "#cba85c", "#dfc582")]  # dieselbe Treppe wie die Hütte, dunkel und braun bis hell und gelb


def straw_tone(k):
    k = float(np.clip(k, 0, 3.999)); return STRAW[int(k)] * (1 - k % 1) + STRAW[int(k) + 1] * (k % 1)


def stalk(s, x, y, length, w, lean, bend, colour, rank, dim=0.0):
    """Eine flache Strohsträhne, die von (x, y) nach unten hängt und spitz ausläuft: links Licht, rechts Schatten. Was weiter unten in seiner Lage hängt, liegt weiter vorn (rank)."""
    at, a, b = s.window(x, y + length / 2, w / 2 + (abs(np.sin(np.radians(lean))) + abs(bend)) * length + 0.02, length / 2 + 0.02); b = b + length / 2; f = turned(spindle(length, w, bend=bend, belly=0.72, root=0.85, tip=3.4), -90 + lean); d = f(a, b); t = np.clip(b / length, 0, 1); high = rank + 5 * b; root = step(t, 0.02, 0.24)  # oben taucht sie weich unter die Lage darüber, ein gerader Anfang sähe aus wie ein Schlitz
    s.lay(at, cover(f(a - 0.005, b - 0.007), 3) * 0.55 * root, colour + [-0.115, 0.006, -0.018], rank=high - 0.02); body = cover(d, 1.3) * root; on = body * (high >= s.rank[at] - 1e-6); s.lay(at, body, colour, height=0.35 + 0.12 * t + 0.30 * step(-d, 0, w * 0.4), rank=high)
    mid = a - np.sin(np.radians(lean)) * b; s.lab[at] += (on * (step(-mid / w, 0.02, 0.10) * (1 - step(-mid / w, 0.24, 0.34)) * 0.028 - step(mid / w, 0.12, 0.24) * 0.030 - dim * (1 - step(t, 0.30, 0.62)) + 0.022 * step(t, 0.80, 0.98)))[..., None] * [1, -0.03, 0.16]


@lru_cache
def thatch_sheets():
    """Strohdach von der Seite: dicke Bündel hängen in zwei Lagen je Block, jedes franst in ein paar Spitzen aus und wirft Schatten auf die Lage darunter. Die obere
    Lage läuft über die Blockkante: So endet das Stroh nirgends wie ein Grasrand."""
    sheets = []; n = 12
    for v in range(2):
        s = Sheet(STRAW[1], wobble=0.005, seed=24, wide=2); s.height[:] = 0.1
        for layer, (y0, seed) in enumerate(((-0.55, 431), (-0.05, 432))):
            place = rng([seed, 0]); xs = (np.arange(n) + 0.5 * layer + place.uniform(0.40, 0.60, n)) * 2 / n; drop = place.uniform(-0.045, 0.045, n); base = 1.95 + place.permutation(np.resize([-0.40, 0.10, 0.40, -0.10], n))
            for i in place.permutation(n):
                inner = layer == 1 and 0.20 < xs[i] % 1 < 0.80; r = rng([seed, i, v if inner else 9]); low = drop[i] + (r.normal() * 0.018 if inner else 0)
                for j in (0, 8, 1, 7, 2, 6, 3, 5, 4):  # Strähnen eines Bündels, die äußeren zuerst: Sie sind kürzer und dunkler, die Mitte wölbt sich vor
                    q = (j - 4) / 4; stalk(s, xs[i] + q * 0.076, y0, 0.80 + low - 0.070 * abs(q) ** 1.8 + r.normal() * 0.026, 0.033 + 0.012 * r.random(), 4 * q + r.normal() * 1.8, r.normal() * 0.018, straw_tone(np.clip(base[i] + 0.25 - 0.45 * q * q - 0.22 * q + r.normal() * 0.38, 1.0, 2.6)), 0.012 * i + 0.002 * (4 - abs(j - 4)), 0.12)
        sheets.append(s)
    return calm(flatten(sheets), 0.014)


def thatch(v):
    s = thatch_sheets()[v]; return s.image, s.bumps(0.36, 1.0)


HAZEL, RODS = "#967146", ((0.285, 0.255), (0.735, 0.765))  # Haselruten quer über dem Stroh: Höhe an beiden Blockrändern


def upright(s, x, r):
    """Ausschnitt um eine senkrechte Bahn durch den ganzen Block, von Rand zu Rand (window reicht nicht ganz so weit)."""
    ix = np.arange(int(np.floor((x - r) * N)), int(np.ceil((x + r) * N)) + 1); at = tuple(np.broadcast_arrays(np.arange(N)[:, None], ix[None, :] % (N * s.wide))); return at, ix[None, :] / N - x + s.wx[at], np.arange(N)[:, None] / N


@lru_cache
def thatch_top_sheets():
    """Strohdach von oben: liegende Bündel ohne Ende, von zwei Haselruten gehalten. Unter den Ruten ist das Stroh eingeschnürt, dazwischen wölbt es sich."""
    sheets = []; n = 7; place = rng([441, 0]); xs = (np.arange(n) + place.uniform(-0.12, 0.12, n)) / n; base = 1.75 + place.permutation(np.resize([-0.45, 0.05, 0.40, -0.10], n)); order = place.permutation(n)
    for v in range(2):
        s = Sheet(STRAW[1], wobble=0.005, seed=25, wide=2); s.height[:] = 0.2; y, x = np.mgrid[0:N, 0:2 * N] / N; x, y = x + s.wx, y + s.wy
        for i in order:  # am oberen und unteren Rand jedes Blocks liegen dieselben Halme, erst dazwischen weichen die Fassungen ab
            for c in range(2):  # innen, damit sich die Bündel an beiden Blockrändern gleich überdecken
                other = rng([445, i, c, v if 0.12 < xs[i] < 0.88 else 0]).normal() * 0.32
                for j in (0, 5, 1, 4, 2, 3):
                    q = (j - 2.5) / 2.5; r = rng([442, i, j]); w = 0.046; bow, turn, k = 0.006 * r.normal(), r.random() * 6.28, base[i] + 0.35 - 1.0 * q * q - 0.32 * q + r.normal() * 0.22; own = rng([446, i, j, c, v if 0.12 < xs[i] < 0.88 else 0]).normal() * 0.010
                    at, a, t = upright(s, c + xs[i] + q * 0.066, w + 0.03); free = np.sin(np.pi * t) ** 2; u = a - bow * np.sin(2 * np.pi * t + turn) - own * free; on = cover(np.abs(u) - w / 2, 1.3); colour = straw_tone(k) + (straw_tone(k + other) - straw_tone(k)) * free[..., None]
                    s.lay(at, cover(np.abs(u - 0.004) - w / 2 - 0.004, 2) * 0.5, colour + [-0.110, 0.005, -0.016]); s.lay(at, on, colour, height=0.40 + 0.25 * step(w / 2 - np.abs(u), 0, w * 0.4) + 0.06 * (1 - abs(q))); s.lab[at] += (on * (step(-u / w, 0.02, 0.10) * (1 - step(-u / w, 0.24, 0.34)) * 0.024 - step(u / w, 0.12, 0.24) * 0.026))[..., None] * [1, -0.03, 0.16]
        for c in range(2):
            r = rng([443, c, v])
            for _ in range(5): L = r.uniform(0.16, 0.28); at, a, b = s.window(c + r.uniform(0.2, 0.8), r.uniform(0.2, 0.8), 0.07, L / 2 + 0.02); f = turned(spindle(L, 0.013, bend=r.normal() * 0.05, belly=0.5, root=0.6, tip=2.4), 90 + r.normal() * 11, 0, L / 2); s.lay(at, cover(f(a - 0.004, b - 0.005), 3) * 0.40, STRAW[0]); s.lay(at, cover(f(a, b)), straw_tone(r.uniform(2.4, 3.4)), height=0.72)  # lose Halme obenauf
        for k, rod in enumerate(RODS):
            far = y - across(*rod, x) - 0.006 * np.sin(4 * np.pi * x + 2 * k); w = 0.0165 + 0.002 * np.sin(2 * np.pi * x + k); s.lab += (np.exp(-(far / 0.070) ** 2) * -0.040)[..., None] * [1, -0.05, 0.12]; s.height -= 0.30 * np.exp(-(far / 0.085) ** 2); s.lay(ALL, cover(far - w - 0.013, 6) * cover(-far, 4) * 0.5, STRAW[0] + [-0.07, 0, -0.01]); s.lay(ALL, cover(np.abs(far) - w - 0.0025), tone(HAZEL, -0.14, 1.0, -10))
            s.lay(ALL, cover(np.abs(far) - w), ink(HAZEL), height=0.86); s.lab += (cover(np.abs(far) - w) * (0.070 * cover(np.abs(far + w * 0.45) - w * 0.22, 2) - 0.050 * step(far / w, 0.2, 0.9)))[..., None] * [1, 0, 0.15]
            for c in range(2):  # mit einem gedrehten Halm angebunden
                at_x = c + (0.34, 0.66)[k] + 0.06 * rng([444, k, c, 0]).normal(); lie = across(*rod, at_x) + 0.006 * np.sin(4 * np.pi * at_x + 2 * k)
                for side in (-1, 1): at, a, b = s.window(at_x + side * 0.011, lie, 0.05, 0.05); d = np.maximum(np.abs(a - 0.35 * b) - 0.0085, np.abs(b) - 0.030); s.piece(at, d, straw_tone(2.9 - 0.4 * (side > 0)), STRAW[0] + [-0.08, 0, 0], line=(0.0015, 0.004), light=(straw_tone(3.5), 0.004, 0.8)); s.lay(at, cover(d), height=1.0)
        sheets.append(s)
    return calm(flatten(sheets), 0.014)


def thatch_top(v):
    s = thatch_top_sheets()[v]; return s.image, s.bumps(0.32, 1.0)


SHINGLE = "#80563b"
TILES = [ink(SHINGLE) + np.array(o) for o in ([-0.030, 0.0050, -0.0110], [-0.002, 0.0020, -0.0040], [0.026, -0.0020, 0.0030], [0.052, -0.0060, 0.0080])] + [tone("#7b5e4c", 0.022)]  # die letzte ist grau verwittert
LANES = (((-0.10, 0.14), (0.86, 1.09)), ((-0.17, 0.05), (0.92, 1.19)), ((-0.06, 0.20), (0.80, 1.03)), ((-0.13, 0.10), (0.90, 1.14)))  # je Reihe die beiden Schindeln über den Blockrändern


def shingle(s, x0, x1, y, colour, own, rank):
    """Eine gespaltene Holzschindel, Unterkante bei y: Ecken rund abgenutzt, unten eine helle Kante. Ergebnis: ihr Schatten, zu malen, wenn alle liegen."""
    r = rng([own, 4]); w, h = (x1 - x0) / 2 - 0.0035, 0.17; tilt = r.normal() * 0.9; drop = r.normal() * 0.007; at, a, b = s.window((x0 + x1) / 2, y - h + 0.012 + drop, w + 0.045, h + 0.055); c, e = np.cos(np.radians(tilt)), np.sin(np.radians(tilt)); a, b = a * c + b * e, b * c - a * e
    q = min(w * 0.75, r.uniform(0.026, 0.050)); edge = b - h + 0.006 * np.sin(a / w * 1.4 + r.random() * 6); dx, dy = np.abs(a) - w + q, edge + q; d = np.where((dx > 0) & (dy > 0), np.hypot(dx, dy), np.maximum(dx, dy)) - q; t = np.clip((b + h) / (2 * h), 0, 1); high = rank + 4 * t
    body = cover(d); on = body * (high >= s.rank[at] - 1e-6); s.lay(at, body, colour, height=0.40 + 0.35 * t, rank=high); lab = 0.018 * step(t, 0.55, 0.95) - 0.022 * (1 - step(t, 0.42, 0.62))
    for i in range(int(3 + 22 * w)): px = r.uniform(-w, w) * 0.9; L = r.uniform(0.10, 0.26); f = turned(spindle(L, r.uniform(0.005, 0.011), bend=r.normal() * 0.03, belly=0.5, root=0.2, tip=1.8), 90 + r.normal() * 2, px, r.uniform(0.2, 1.0) * h); lab = lab + cover(f(a, b)) * r.choice([-0.034, -0.024, 0.022])
    if own % 5 == 0: lab = lab + cover(turned(spindle(r.uniform(0.10, 0.16), 0.013, bend=r.normal() * 0.05, belly=0.15, root=0.7), 90 + r.normal() * 4, r.uniform(-0.4, 0.4) * w, h * 0.96)(a, b)) * -0.110  # von unten eingerissen
    lab = lab + (cover(np.abs(d + 0.0065) - 0.0042 * (0.4 + s.pen[at])) * step(b, h * 0.45, h * 0.75)) * 0.045 + cover(np.abs(a + w - 0.007) - 0.0035) * step(s.pen[at], 0.3, 0.5) * 0.026 - cover(-(a - w + 0.016), 3) * 0.024; s.lab[at] += (on * lab)[..., None] * [1, 0.02, 0.16]
    return at, d, high, 0.030 * step(b, 0.0, h * 0.8)


@lru_cache
def shingle_sheets():
    """Vier Reihen Holzschindeln je Block, ungleich breit, jede ein wenig anders gefallen."""
    sheets = []; deep = tone(SHINGLE, -0.165, 0.92, -9)
    for v in range(2):
        s = Sheet(deep, wobble=0.004, seed=26, wide=2); s.height[:] = 0.1; items = []
        for k, ((a0, a1), (b0, b1)) in enumerate(LANES):
            items += [(a0, a1, k, 3000 + 7 * k), (b0, b1, k, 4000 + 9 * k)]
            for c, (left, right) in enumerate(((a1, b0), (b1, 2 + a0))):
                r = rng([450, k, c, v if k else 0]); parts = round((right - left) / 0.225); share = r.uniform(0.70, 1.35, parts); cuts = left + (right - left) * np.concatenate([[0], np.cumsum(share) / share.sum()]); items += [(p, q, k, int(r.integers(5000, 1 << 20))) for p, q in zip(cuts, cuts[1:])]
        marks = balance([((p + q) / 2, 0.25 * k) for p, q, k, _ in items], 10, 4, reach=0.36, wide=2); shadows = []
        for i, (p, q, k, own) in enumerate(items):  # die erste Reihe liegt über der Blockkante und ist überall gleich
            m = own * 3 % 4 if own < 5000 or k == 0 else marks[i]; shadows.append(shingle(s, p, q, (0.135, 0.385, 0.635, 0.885)[k], (TILES[4] if own % 11 == 3 else TILES[m]) + [0.005 * rng(own).normal(), 0, 0], own, 0.01 * rng(own).random()))
        for at, d, high, wide in shadows: under = high - 0.04 > s.rank[at]; s.lay(at, cover(d - wide, 8) * 0.55 * under, deep); s.lay(at, cover(d - 0.0035) * under, deep)
        sheets.append(s)
    return calm(flatten(sheets), 0.014)


def shingles(v):
    s = shingle_sheets()[v]; return s.image, s.bumps(0.34, 0.95)


COBBLE, SAND_JOINT = "#a59e93", "#776e63"
GRITS = [ink(COBBLE) + np.array(o) for o in ([-0.040, 0.0020, -0.0085], [-0.013, 0.0005, -0.0030], [0.013, 0.0005, 0.0020], [0.038, 0.0010, 0.0065])]
ROWS, ARCH, VALLEY = 6, 0.150, 0.64  # Reihen je Block, Höhe der Bögen, und wo zwei Bögen aneinanderstoßen: nicht auf dem Blockrand, sonst sähe man das Gitter


def sett(w, h, own):
    """Ein Kopfstein von oben: fast eckig, rund gelaufen."""
    r = rng([own, 7]); amp, turn = r.normal(size=3) * 0.035, r.random(3) * 6.28
    def form(a, b): u, v = np.abs(a / w), np.abs(b / h); t = np.arctan2(b, a); return ((u ** 3 + v ** 3) ** (1 / 3) - 1 - sum(amp[i] * np.cos((i + 2) * t + turn[i]) for i in range(3))) * min(w, h)
    return form


@lru_cache
def cobble_sheets():
    """Straßenpflaster von oben: runde Kopfsteine, Reihe über Reihe im Bogen verlegt. Die Bögen spannen von Tal zu Tal je einen Block."""
    sheets = []; laid = []
    for k in range(ROWS):  # in allen Fassungen dieselben Steine, nur Farbe und Pinselstriche wechseln
        r = rng([460, k]); n = 7 if k % 2 else 6; share = r.uniform(0.80, 1.22, n); share[0] = 0.95; edges = np.concatenate([[0], np.cumsum(share) / share.sum()]) - (0 if k % 2 else share[0] / share.sum() / 2)  # mal stößt im Tal ein Stein an den anderen, mal sitzt einer mittendrin
        for j in range(n): u = (edges[j] + edges[j + 1]) / 2; t = np.clip(u, 0, 1); lean = 0 if j == 0 and k % 2 == 0 else np.degrees(np.arctan(4 * ARCH * (1 - 2 * t))); laid.append((VALLEY + u, (k + 0.62) / ROWS + ARCH / 2 - ARCH * 4 * t * (1 - t) + r.normal() * 0.003, edges[j + 1] - edges[j], lean + r.normal() * 3, 7000 + 10 * k + j))
    items = [(x + c, y, *rest) for c in range(2) for x, y, *rest in laid]; marks = [balance([(x % 2, y % 1) for x, y, *_ in items], 11 + v, 4, reach=0.34, wide=2) for v in range(2)]
    for v in range(2):
        s = Sheet(SAND_JOINT, wobble=0.005, seed=27, wide=2); s.height[:] = 0.15; s.lab += (0.09 * (soft(8, 391) - 1))[..., None] * [1, 0, 0.25]
        stones = [(x, y, 0.135, turned(sett(w / 2 + 0.006, 0.5 / ROWS - 0.003, own), lean)) for x, y, w, lean, own in items]
        for i, (at, a, b, d) in enumerate(bedded(s, stones, 0.004, 0.0048, 0.016)):
            x, y, _, _, own = items[i]; cross = min(x % 1, 1 - x % 1, y % 1, 1 - y % 1) < 0.115; r = rng([own, 5, 9 if cross else v]); q = 0.075; c = GRITS[own * 5 % 7 % 4 if cross else marks[v][i]] + [0.005 * r.normal(), 0.0022 * r.normal(), 0.0035 * r.normal()]; deep = tone(SAND_JOINT, -0.09, 1.0, -10)
            body, _ = s.piece(at, d, c, deep, line=(0.0, 0.0040), broken=0.2, cast=(deep, 0.008, 0.32), shade=(c + [-0.034, 0.002, -0.008], 0.022, 0.8), light=(c + [0.030, 0, 0.005], 0.011, 0.8)); lab = np.clip((a * SUN[0] + b * SUN[1]) / q, -1, 1) * 0.013
            for n in range(3): w = r.random() * 6.28; lab = lab + cover(turned(dab(q * r.uniform(0.6, 1.2), q * r.uniform(0.2, 0.4), own + n), r.uniform(0, 180), np.cos(w) * q * 0.5, np.sin(w) * q * 0.5)(a, b), 2.5) * r.choice([-1, 1]) * r.uniform(0.006, 0.011)
            s.lab[at] += (body * lab)[..., None] * [1, 0.02, 0.12]; s.lay(at, body, height=0.45 + 0.45 * step(-d, 0, 0.055))
        sheets.append(s)
    return calm(flatten(sheets), 0.012)


def cobbles(v):
    s = cobble_sheets()[v]; return s.image, s.bumps(0.30, 0.9)


# --- Glas --------------------------------------------------------------------------------------------------------------------

LEAD, PANE, SASH = "#4a4c52", "#cfe6e4", 0.06


def glass():
    """Ein Bild mit Durchsicht, 256 x 256: vier ganze Rautenscheiben in Blei, rundum ein schmaler Holzrahmen. Jede Scheibe ist ein wenig anders gefärbt und bricht die beiden
    schrägen Lichtstreifen an ihrer Bleirute."""
    s = Sheet(PANE, wobble=0.0019, seed=29); y, x = np.mgrid[0:N, 0:N] / N; ex, ey = np.minimum(x, 1 - x), np.minimum(y, 1 - y); u, w = x + s.wx, y + s.wy; p, q = (u + w) * 2, (u - w) * 2; cell = (np.floor(p) * 7 + np.floor(q) * 3 + 40).astype(int); r = rng(471); own = r.random((3, 80)); alpha = 0.18 + 0.09 * own[0][cell]
    s.lab += ((own[1][cell] - 0.5) * 0.050)[..., None] * [1, 0, 0] + ((own[2][cell] - 0.5) * 0.030)[..., None] * [0, 0.4, 1]; t = u + 0.62 * w + (own[1][cell] - 0.5) * 0.075; run = step(np.abs(u - w), 0.62, 0.40)
    for at_t, wide, k in ((0.715, 0.056, 1.0), (0.845, 0.017, 0.85)): on = cover(np.abs(t - at_t) - wide * (0.92 + 0.16 * s.pen), 2) * run * k; alpha = alpha + (0.45 - alpha) * on; s.lab += (ink("#f4fbf6") - s.lab) * on[..., None]
    far = np.minimum(np.abs(p - np.round(p)), np.abs(q - np.round(q))) / 2 / np.sqrt(2); knot = np.hypot(np.abs(p - np.round(p)), np.abs(q - np.round(q))) / 2 / np.sqrt(2); which = np.where(np.abs(p - np.round(p)) < np.abs(q - np.round(q)), 1, 0); side = np.where(which, (p - np.round(p)), (np.round(q) - q) * 0.35)
    d = np.minimum(far - 0.0105 * (0.8 + 0.4 * s.pen), knot - 0.0195); shade = cover(d - 0.012, 4) * 0.30; s.lab += (ink("#3c5560") - s.lab) * (shade / np.maximum(alpha, shade) * 0.8)[..., None]; alpha = np.maximum(alpha, shade); lead = cover(d); s.lab += (ink(LEAD) + np.stack([0.10 * step(-side, 0.012, 0.040) - 0.045 * step(side, 0.008, 0.036), 0 * d, 0.004 * step(-side, 0, 0.03)], -1) - s.lab) * lead[..., None]; alpha = np.maximum(alpha, lead)
    s.lab += (cover(np.hypot(p - np.round(p) + 0.018, q - np.round(q)) / 2.83 - 0.0075, 1.5))[..., None] * [0.10, 0, 0]  # Glanz auf den Lötstellen
    wood = "#7d5138"; lying = ey < ex; edge = np.minimum(ex, ey); d = edge - SASH + 0.002 * np.sin(17 * np.where(lying, x, y) + 3); cast = cover(np.minimum(np.where(y < 0.5, y, 9), np.where(x < 0.5, x, 9)) - SASH - 0.022, 7) * 0.42; s.lab += (ink("#33414a") - s.lab) * (cast * (1 - lead) * 0.85)[..., None]; alpha = np.maximum(alpha, cast)
    long_, deep_ = np.where(lying, x, y), np.where(lying, y, x); board = np.where(lying, y < 0.5, 2 + (x < 0.5)).astype(int); lab = np.array([-0.020, 0.022, -0.030, 0.012])[board]; r = rng(472)
    for i in range(26): b = i % 4; middle = ((0.965, 0.035)[b % 2]) + r.normal() * 0.013; a0 = r.uniform(0, 0.85); L = r.uniform(0.12, 0.35); k = np.clip((long_ - a0) / L, 0, 1); lab = lab + (board == b) * cover(np.abs(deep_ - middle - 0.004 * np.sin(9 * long_ + i)) - 0.0028 * np.sin(np.pi * k) ** 0.5) * (k > 0) * (k < 1) * r.choice([-0.050, -0.035, 0.035])
    top_left = np.where(lying, y < 0.5, x < 0.5); inner = cover(np.abs(d + 0.0055) - 0.0045); outer = cover(edge - 0.007); lab = lab + outer * np.where(top_left, 0.060, -0.055) + inner * np.where(top_left, -0.070, 0.060); miter = cover(np.abs(ex - ey) / 1.41 - 0.0022) * (edge < SASH); body = cover(d)
    s.lab += (ink(wood) + lab[..., None] * [1, 0.02, 0.16] - s.lab) * body[..., None]; s.lab += (tone(wood, -0.17, 0.9, -12) - s.lab) * (np.maximum(cover(np.abs(d) - 0.0026), miter) * 0.9)[..., None]; alpha = np.maximum(alpha, np.maximum(body, cover(np.abs(d) - 0.0026)))
    full = np.concatenate([from_oklab(s.lab) * alpha[..., None], alpha[..., None]], -1); half = full.reshape(N // 2, 2, N // 2, 2, 4).mean((1, 3)); return np.concatenate([half[..., :3] / np.maximum(half[..., 3:], 1e-6), half[..., 3:]], -1)


# --- Erze: alle im selben Stein und im selben Bett, jedes mit eigener Form -----------------------------------------------------

DEEP = ink("#463d45")  # Schlagschatten im Stein


def ore(v, draw):
    """Erz im Stein. draw(Blatt) malt es zweimal: erst zur Probe, damit seine Fläche feststeht, dann in das Bett, das für alle Erze gleich ist:
    ringsum drei Bildpunkte dunklerer Stein, Schatten nach rechts unten, nirgends eine helle Kontur."""
    probe, s = (copy.deepcopy(stone_sheets()[v]) for _ in range(2)); draw(probe); keep = inside(0.035)
    bed = keep * np.maximum.reduce([np.roll(probe.mark, (round(np.sin(w) * q), round(np.cos(w) * q)), (0, 1)) for q in (N * 0.006, N * 0.012) for w in np.arange(16) * np.pi / 8])
    s.lay(ALL, 0.42 * keep * blur(np.roll(bed, (N // 36, N // 44), (0, 1)), 0.008), DEEP); s.lay(ALL, bed, height=0.2); s.lab += bed[..., None] * [-0.125, 0.003, -0.006]
    draw(s); return s.image, s.bumps(0.22, s.rough)


def chunk(s, x, y, angle, pts, colour, line, faces=(), width=(0.005, 0.011), cast=0.45, height=0.9, rough=0.3, r=0.004):
    """Kantiges Stück: Umriss pts im eigenen Maß (a = Längsachse, b = quer), faces = [(Feld(a, b) negativ = drin, Farbe)]."""
    ang = np.radians(angle); c, e = np.cos(ang), np.sin(ang); p = np.asarray(pts, float)
    at, u, v = s.window(x, y, np.abs(p[:, 0] * c + p[:, 1] * e).max() + 0.05, np.abs(p[:, 1] * c - p[:, 0] * e).max() + 0.05); a, b = u * c - v * e, u * e + v * c; d = polygon(p, r)(a, b)
    body, _ = s.piece(at, d, colour, line, line=width, cast=(DEEP, 0.03, cast))
    for f, face in faces: s.lay(at, body * cover(f(a, b)), face)
    s.lay(at, body, height=height, rough=rough); return at, a, b, body


def boulder(r, rx, ry, corners, rough=0.2):
    """Ecken eines stumpfen Brockens, reihum."""
    m = int(r.integers(*corners)); w = (np.arange(m) + (r.random(m) - 0.5) * 0.55) * 2 * np.pi / m + r.random() * 6.28; k = 1 + rough * (r.random(m) - 0.5); return np.stack([np.cos(w) * rx * k, np.sin(w) * ry * k], 1)


def group(r, sizes, far):
    """Brocken im Kreis um die Blockmitte: Liste (x, y, Radius, Zufallszahl)."""
    turn = r.random() * 6.28; n = len(sizes); return [(0.5 + np.cos(w) * far, 0.5 + np.sin(w) * far * 0.95, q * r.uniform(0.94, 1.06), int(r.integers(1 << 30))) for q, w in ((q, turn + (j + r.normal() * 0.11) * 6.28 / n) for j, q in enumerate(sizes))]


def crystal(s, x, y, angle, L, W, own):
    r = rng(own); tip = W * (0.75 + 0.35 * r.random()); k = (r.random() - 0.5) * 0.3 * W; e = W * (0.02 + 0.16 * r.random()); ridge = lambda a, b: b - e * (L - a) / tip - k * (1 - (L - a) / tip)
    at, a, b, body = chunk(s, x, y, angle, [(0, -W * .42), (L - tip, -W * .5), (L, k), (L - tip * 0.72, W * .5), (0, W * .42)], ink("#52c9d9"), ink("#0f5f74"), [
        (lambda a, b: e - b, ink("#2a9db8")), (lambda a, b: b + W * 0.27, ink("#9cecef")), (lambda a, b: np.maximum(ridge(a, b), (L - tip) - a), ink("#d9fcf7")),
        (lambda a, b: np.maximum(-ridge(a, b), (L - tip * (0.95 - 0.23 * (b - e) / (W * .5 - e))) - a), ink("#5fd3e0"))], width=(0.006, 0.011), rough=0.25)
    s.lay(at, body * cover(np.abs(b - e) - 0.003) * cover(a - (L - tip)), ink("#c9f7f4"))


def crystal_ore(v):
    r = rng([201, v]); x, y = 0.5 + r.normal() * 0.03, 0.76 + r.normal() * 0.01; n = 5; angles = np.linspace(152, 28, n) + r.normal(size=n) * 7; sizes = np.array([0.25, 0.36, 0.50, 0.38, 0.27]) * (0.9 + 0.2 * r.random(n)); seeds = r.integers(1 << 30, size=n + 1)
    if v % 2: angles, sizes = angles + 6, sizes[[1, 0, 2, 4, 3]] * [0.8, 1, 1, 1, 0.9]  # außen kürzer, sonst ragt die Spitze über den Blockrand
    def draw(s):
        s.lay(ALL, 0.5 * np.exp(-((X - x) ** 2 + (Y - y + 0.24) ** 2) / 0.055) * inside(0.1), ink("#63c8d2")); r = rng(int(seeds[-1]))  # Schein auf dem Stein
        for j in sorted(range(n), key=lambda j: sizes[j] if j != 2 else 9): crystal(s, x + (j - 2) * 0.055, y + abs(j - 2) * 0.012, angles[j], sizes[j], 0.085 + 0.145 * sizes[j], int(seeds[j]))
        for j in range(4):  # Splitter am Fuß
            q = 0.022 + 0.014 * r.random(); chunk(s, x + (j - 1.5) * 0.15 + r.normal() * 0.02, y + 0.07 + r.normal() * 0.012, r.random() * 360, [(-q * 1.3, -q * .6), (q * .6, -q * .8), (q * 1.4, q * .1), (0, q * .8)], ink("#52c9d9"), ink("#0f5f74"), [(lambda a, b: b, ink("#a9f0f0"))], width=(0.005, 0.008), rough=0.25)
    return ore(v, draw)


FLINT, GLEAM, CHALK = [ink(c) for c in ("#7b7a78", "#5e5d5b", "#474542", "#34302e")], ink("#bcc4c8"), [ink(c) for c in ("#c4b89f", "#998d79")]  # nur eine Spur kühl: Schatten sind hier blau, Stahlblau spränge darin heraus


def flint(v):
    """Drei bis vier große, dunkelgraue Knollen, links und rechts eines Grats in Schalen abgeschlagen. Ein, zwei Schalen je Knolle glänzen wie Glas, an einer Seite steht ein Rest der Kreiderinde."""
    def draw(s):
        for x, y, q, own in group(rng([211, v]), *(((0.185, 0.180, 0.190, 0.170), 0.205), ((0.215, 0.205, 0.210), 0.178))[v % 2]):
            r = rng(own); way = np.radians(r.uniform(-75, -5)); c, e = np.cos(way), np.sin(way); p = boulder(r, q * 1.16, q * 0.90, (7, 10)) @ np.array([[c, e], [-e, c]]); at, a, b, body = chunk(s, x, y, 0, p, FLINT[2], ink("#1b1919"), width=(0.006, 0.010), rough=0.85, r=0.014)
            along, up = a * c + b * e, a * e - b * c; hits = [(((i + 0.5) / m * 2 - 1) * q * 0.95 + r.normal() * 0.06 * q, side * q * r.uniform(0.46, 0.70), r.uniform(0.80, 1.25), side) for side in (1, -1) for m in [int(r.integers(2, 4))] for i in range(m)]
            fields = np.array([np.hypot(along - px, (up - py) * 0.85) / size for px, py, size, side in hits]); glass = sorted((j for j, h in enumerate(hits) if h[3] > 0), key=lambda j: abs(hits[j][0]))[:1 + int(r.integers(2))]
            for j, (px, py, size, side) in enumerate(hits):
                f = fields[j] - np.delete(fields, j, 0).min(0); on = body * cover(f * 0.6); s.lay(at, on, FLINT[int((0 if side > 0 else 2) + r.integers(2))]); far = np.hypot(along - px * 1.15, up - py * 1.9) / size
                for wave, deep in ((0.62, 0.020), (0.95, 0.012)): s.lab[at] += (on * cover(far - q * wave))[..., None] * [-deep, 0, 0]
                s.lab[at] += (on * cover(np.abs(f + 0.007) - 0.0035) * (side > 0))[..., None] * [0.030, 0, 0.001]
                for wave, wide, k in ((0.80, 0.060, 1.0), (1.08, 0.022, 0.6)) if j in glass else (): s.lay(at, on * cover(np.abs(far - q * wave) - wide * q * (1.4 - np.abs(along - px) / (q * 0.42))) * k, GLEAM)  # Muschelbruch: helle Sichel, darunter ein schmalerer Bogen
            w = r.random() * 6.28; o = np.array([np.cos(w), np.sin(w)]); round_ = np.arctan2(b, a); bare = polygon(p * r.uniform(1.04, 1.24, len(p))[:, None] - o * q * 0.34, 0.003)(a, b) + q * 0.022 * (np.sin(9 * round_ + own) + np.sin(17 * round_ + own % 7))  # die Rinde bleibt nur an einer Seite stehen und ist innen ausgebrochen
            crust = body * cover(-bare); s.lay(at, body * cover(-bare - 0.008), FLINT[3]); s.lay(at, crust, CHALK[0], rough=1.0); s.lay(at, crust * cover(-(a * SUN[0] + b * SUN[1]) + 0.12 * q * np.sin(9 * (a - b) / q)), CHALK[1])
    return ore(v, draw)


def copper_ore(v):
    """Pralle Knollen aus gediegenem Kupfer, Grünspan nur in den Fugen zwischen den Buckeln."""
    def draw(s):
        for x, y, q, own, size, _ in scatter([(2, 0.200), (1, 0.155), (2, 0.075)], 223, v + 1, gap=0.86, rim=9, reach=1.22):
            r = rng(own); n = [4, 4, 2][size]; turn = r.random() * 6.28; whole = np.zeros((N, N))
            for j in range(n):  # Klumpen, der größte zuletzt
                last = j == n - 1; k = q * (0.68 if last else 0.50) * (0.9 + 0.2 * r.random()); far = 0 if last else q * 0.60; w = turn + j * 6.28 / max(n - 1, 1); px, py = x + np.cos(w) * far, y + np.sin(w) * far * 0.85
                at, a, b = s.window(px, py, k * 1.5 + 0.04); d = turned(lump(k * 1.10, k * 0.92, own + j, 0.09, 4), r.normal() * 40)(a, b)
                body, _ = s.piece(at, d, ink("#ec8a4c"), ink("#4f1d18"), line=(0.005, 0.012), cast=(DEEP, 0.028, 0.5), shade=(ink("#b04a28"), k * 0.62, 1), light=(ink("#ffb878"), k * 0.42, 1)); s.lay(at, body, height=0.6 + 0.4 * step(-d, 0, k * 0.9), rough=0.42)
                whole[at] = np.maximum(whole[at], body); s.lay(at, cover(turned(lump(k * 0.20, k * 0.11, own + 9 + j, 0.05, 2), 35, -k * 0.34, -k * 0.40)(a, b)), ink("#ffe6c4"))
            for j in range([2, 2, 1][size]):
                w = turn + (j * (2 if n > 2 else 1) + 0.5) * 6.28 / max(n - 1, 1); k = q * (0.46, 0.27)[j]; at, a, b = s.window(x + np.cos(w) * q * 0.66, y + np.sin(w) * q * 0.58, k * 1.9 + 0.02); f = turned(lump(k * 1.25, k * 0.62, own + 20 + j, 0.14, 4), -np.degrees(w)); d = f(a, b); on = whole[at]
                s.lay(at, cover(d - 0.007) * on, ink("#1f5a55")); s.lay(at, cover(d) * on, ink("#4fae98"), rough=0.85); s.lay(at, cover(f(a + 0.011, b + 0.014) + k * 0.10) * cover(d) * on, ink("#8edcc0"))
    return ore(v, draw)


TIN = [ink(c) for c in ("#fcfdff", "#d1d8e3", "#a1acbe", "#5f6a80", "#353a4b")]


def tin_ore(v):
    """Wenige große Kuppen aus silberblauem Metall, an jeder hängen kleinere. Sie spiegeln: oben hell, dann eine scharfe Kante, darunter dunkel und nach unten wieder heller, dazu
    ein, zwei harte Glanzpunkte. Jede zweite Kuppe ist kantig geschlagen, an ihrer Fläche springt das Spiegelbild: Lauter glatte Kugeln wären Eier."""
    def draw(s):
        for x, y, q, own, size, _ in scatter([(1, 0.250), (2, 0.185)] if v % 2 else [(2, 0.230), (1, 0.170)], 231, v + 1, gap=0.92, rim=9, reach=1.02):
            r = rng(own); turn = r.random() * 6.28; side = r.choice([-1, 1]); domes = [(np.cos(w) * q * f, np.sin(w) * q * f, q * k * r.uniform(0.94, 1.06)) for w, f, k in ((turn + 3.14, 0.30, 0.64), (turn, 0.48, 0.50), (turn + side * 1.25, 0.64, 0.33), (turn - side * 1.05, 0.70, 0.17))]  # eng beieinander wie eine Kruste: Lauter kleine an einer Seite sähen aus wie eine Pfote
            for j, (dx, dy, k) in enumerate(domes[::-1]):
                at, a, b = s.window(x + dx, y + dy, k * 1.4 + 0.04); w = np.arange(7) * 6.283 / 7 + own % 7; bent = (j + own) % 2 == 0 and k > 0.07
                form = polygon(np.stack([np.cos(w), np.sin(w) * 0.92], 1) * k * r.uniform(0.84, 1.08, 7)[:, None], k * 0.10) if bent else turned(lump(k * 1.09, k * 0.94, own + j, 0.075, 3), r.normal() * 40)
                d = form(a, b); body, _ = s.piece(at, d, TIN[1], TIN[4], line=(0.004, 0.009), cast=(DEEP, 0.020, 0.5)); low = b + a * r.uniform(-0.05, 0.45) + 0.16 * a * a / k - k * (0.02 + 0.07 * np.sin(a / k * 2.3 + j))  # > 0: unter der Spiegelkante
                if bent: w = r.uniform(-0.5, 0.35); f = k * 0.30 - a * np.cos(w) - b * np.sin(w); low = low + cover(f) * 0.34 * k; s.lab[at] += (body * cover(np.abs(f - 0.003) - 0.0022))[..., None] * [0.045, 0, 0]
                deep = np.clip(low / k, 0, 1); under = body * cover(-low); s.lay(at, under, TIN[2]); s.lay(at, under * (1 - step(deep, 0.08, 0.28)), TIN[3]); s.lay(at, body * step(deep, 0.42, 0.75) * cover(d + k * 0.05) * 0.75, TIN[1]); s.lay(at, body * cover(np.abs(low + 0.004) - 0.0035) * 0.7, TIN[0])
                for px, py, w, h in ((-0.36, -0.46, 0.24, 0.11), (-0.02, -0.62, 0.075, 0.06))[:1 + (k > 0.09)]: s.lay(at, body * cover(turned(lump(k * w, k * h, own + 70 + j, 0.06, 3), 32, k * px, k * py)(a, b)), TIN[0])
                s.lay(at, body, height=0.55 + 0.4 * step(-d, 0, k * 0.9), rough=0.45)
    return ore(v, draw)


RUST, STEEL = [ink(c) for c in ("#a45741", "#8b4634", "#693129", "#46211d")], [ink(c) for c in ("#a3a7ab", "#8d9298", "#737981")]


def iron_ore(v):
    """Drei bis vier stumpfe Brocken aus Rost, an jedem ist eine Ecke abgeschlagen: Dort liegt breit und matt das stahlgraue Eisen."""
    def draw(s):
        for x, y, q, own in group(rng(301 + v), *(((0.215, 0.185, 0.160), 0.200), ((0.195, 0.160, 0.185, 0.130), 0.225))[v % 2]):
            r = rng(own); tilt = r.uniform(-0.6, 0.6); c, e = np.cos(tilt), np.sin(tilt); p = boulder(r, q * 1.12, q * 0.90, (6, 8), 0.22) @ np.array([[c, e], [-e, c]]); m = len(p); top = p * r.uniform(0.42, 0.62, m)[:, None] + np.array([r.uniform(-0.08, 0.06), r.uniform(-0.14, 0.0)]) * q; faces = []
            for k in range(m):  # schräge Seiten, je nach Richtung hell oder dunkel
                a, b = p[k], p[(k + 1) % m]; out = (a + b) / np.hypot(*(a + b)); faces.append((polygon([a * 1.05, b * 1.05, top[(k + 1) % m], top[k]], 0.0008), RUST[int(np.clip((1 - out @ SUN) * 1.55 + r.normal() * 0.25, 0, 3))]))
            at, a, b, body = chunk(s, x, y, 0, p, RUST[1], ink("#2a1512"), [*faces, (polygon(top, 0.002), RUST[1] + [0.012, 0, 0.002])], width=(0.006, 0.010), rough=0.9, r=0.010)
            w = (r.uniform(1.9, 3.3), r.uniform(-0.5, 0.6), r.uniform(3.6, 4.1))[int(r.integers(5)) % 3]; o = np.array([np.cos(w), np.sin(w)]); u, z = a * o[0] + b * o[1], b * o[0] - a * o[1]; lit = int(o @ SUN <= 0.2)
            cut = -np.minimum.reduce([u - r.uniform(0.02, 0.26) * q - z * r.uniform(-0.5, -0.1), u - r.uniform(0.02, 0.26) * q - z * r.uniform(0.1, 0.5), u - r.uniform(-0.01, 0.16) * q])
            s.lay(at, body * cover(cut - 0.006), RUST[3]); s.lay(at, body * cover(cut), STEEL[lit], rough=0.75); s.lay(at, body * cover(np.maximum(cut, 0.50 * q - u + z * r.uniform(-0.35, 0.35))), STEEL[lit + 1])
    return ore(v, draw)


SULFUR = [ink(c) for c in ("#f8ec84", "#ecd65e", "#d6b64c", "#a98246")]  # blass und matt, sonst ist es Gold, und nach unten ockerbraun, sonst ist es im blauen Schatten Moos
LUMPS = (((2, 0.235), (1, 0.180)), ((3, 0.212),), ((2, 0.245),), ((1, 0.245), (2, 0.180)))  # je Fassung Zahl und Größe der Klumpen


def sulfur_ore(v):
    """Zwei bis drei große Klumpen aus dicken, kantigen Doppelpyramiden, matt, die größte vorn. Ringsum gelber Staub und Krümel auf dem Stein."""
    def draw(s):
        keep = inside(0.05)
        for x, y, q, own, *_ in scatter(LUMPS[v], 254, v + 1, gap=0.95, rim=9, reach=1.08):
            r = rng(own); n = 5 if q > 0.17 else 4; around = r.random() * 6.28 + np.arange(n) * 6.28 / n + r.normal(size=n) * 0.16; parts = []
            for w, far, k in [*sorted(zip(around, r.uniform(0.42, 0.60, n), r.permutation(np.linspace(0.62, 1.10, n))), key=lambda p: p[2]), (r.random() * 6.28, 0.10, 1.12)]:
                angle = -w + r.normal() * 0.35 if far > 0.1 else r.uniform(0.35, 1.2) + 1.57 * r.integers(2); L = q * 1.36 * k; W = L * r.uniform(0.68, 0.82); e = r.uniform(0.86, 1.14, 3); belly = r.uniform(-0.08, 0.10); c, z = np.cos(angle), np.sin(angle)
                parts.append(np.array([(-0.5, -0.04), (-0.40, -0.23), (belly - 0.02, -0.5 * e[0]), (0.40, -0.17 * e[2]), (0.5, 0.06), (belly + 0.05, 0.5 * e[1]), (-0.42, 0.11), (belly + 0.02, 0.04)]) * [L, W] @ [[c, -z], [z, c]] + np.array([np.cos(w), np.sin(w) * 0.92]) * far * q)
            corners = np.concatenate(parts) + (x, y); x, y = (x, y) + np.maximum(0.055 - corners.min(0), 0) - np.maximum(corners.max(0) - 0.930, 0)  # so weit nach innen, dass er den Blockrand nicht berührt
            at, a, b = s.window(x + q * 0.05, y + q * 0.12, q * 2.0); s.lay(at, 0.26 * cover(lump(q * 1.20, q * 1.06, own + 3, 0.20, 8)(a, b)) * keep[at], SULFUR[1])
            for j in range(34):  # Staub: dicht am Klumpen, nach außen dünner und feiner
                out = r.random() ** 1.7; w, far, k = r.random() * 6.28, q * (0.95 + 0.62 * out), r.uniform(0.005, 0.011) * (1 - 0.45 * out); at, a, b = s.window(x + np.cos(w) * far, y + np.sin(w) * far * 0.95, 0.03); f = lump(k * 1.3, k, own + 50 + j, 0.2, 3)(a, b); s.lay(at, cover(f - 0.003) * keep[at] * 0.6, SULFUR[3] - [0.12, 0, 0]); s.lay(at, cover(f) * keep[at], SULFUR[j % 3])
            for p in parts:
                tail, a0, up, blunt, tip, down, a1, mid = p; faces = []
                for f in ([tail, a0, up, mid], [up, blunt, tip, mid], [tail, mid, down, a1], [mid, tip, down]): g = np.mean(f, 0) - mid; faces.append((polygon(f, 0.0006), SULFUR[int(np.clip((1 - g @ SUN / np.hypot(*g)) * 2, 0, 3))]))
                chunk(s, x, y, 0, p[:7], SULFUR[2], ink("#4b3517"), faces, width=(0.005, 0.010), rough=0.95, r=0.002)
    return ore(v, draw)


# --- Alles malen ----------------------------------------------------------------------------------------------------------

BLOCKS = {"grass_top": (grass_top, 6), "grass_side": (grass_side, 6), "dirt": (dirt, 6), "trodden": (trodden, 6), "stone": (stone, 6), "log_side": (log_side, 4), "log_top": (log_top, 2), "leaves": (leaves, 6), "clay": (clay, 6), "sand": (sand, 6), "forest_floor_top": (forest_floor_top, 6), "forest_floor_side": (forest_floor_side, 6),
          "snow_top": (snow_top, 4), "snow_side": (snow_side, 4), "needles": (needles, 6), "snowy_needles": (snowy_needles, 4), "snowy_needles_top": (snow_top, 2), "dry_leaves": (dry_leaves, 4), "light_leaves": (light_leaves, 4), "planks": (planks, 4), "plaster": (plaster, 4), "half_timber": (half_timber, 4), "bricks": (bricks, 4), "rubble": (rubble, 6), "thatch": (thatch, 4), "thatch_top": (thatch_top, 4), "shingles": (shingles, 4), "cobbles": (cobbles, 4),
          "flint": (flint, 4), "copper_ore": (copper_ore, 4), "tin_ore": (tin_ore, 4), "iron_ore": (iron_ore, 4), "crystal_ore": (crystal_ore, 4), "sulfur_ore": (sulfur_ore, 4)}  # Zahl der Fassungen, immer gerade
JOBS = [["stone", "snow_side", "flint", "copper_ore", "tin_ore", "iron_ore", "crystal_ore", "sulfur_ore"], ["dirt", "grass_side", "forest_floor_side"], ["trodden"], ["leaves"], ["grass_top"], ["log_side", "log_top"], ["clay"], ["sand"], ["forest_floor_top"], ["snow_top", "snowy_needles_top"], ["needles", "snowy_needles"], ["dry_leaves"], ["light_leaves"], ["planks"], ["plaster"], ["half_timber"], ["bricks"], ["rubble"], ["thatch", "thatch_top"], ["shingles"], ["cobbles"]]  # was sich Zwischenstände teilt, malt derselbe Prozess


SHEETS = {"water": water, "glass": glass}  # Bilder mit Durchsicht für eigene Shader: eine Fassung, kein Relief
CUBES = {  # Würfel fürs Inventar: Flächen oben, vorn, rechts als Ausschnitte (Fassung, Mitte) aus den Blättern des genannten Block-Bilds
    "dirt": ("dirt", lambda: ([ausschnitt(dirt_sheets()[i], wo, 0.68, 1.8) for i, wo in ((5, (0.42, 0.66)), (0, (0.50, 0.46)), (1, (0.46, 0.66)))], dict(tief=0.06, hell=0.51, edge=1.0, dirt=0.8))),  # heller als der Block, sonst versinkt er im dunklen Feld
    "clay": ("clay", lambda: ([ausschnitt(clay_sheets()[i], wo, wie, 1.2) for i, wo, wie in ((0, (0.45, 0.34), 0.62), (2, (0.42, 0.78), 0.40), (5, (0.45, 0.42), 0.62))], dict(kerben=FINGER, tief=0.02, rund=0.13, hell=0.66, hub=0.58, gloss=0.12, tight=6, kante=0.10, breit=0.045, schaerfe=0.9))),
    "stone": ("stone", lambda: ([ausschnitt(stone_sheets()[i], wo, scharf=1.4) for i, wo in ((3, (0.5, 0.5)), (0, (0.5, 0.60)), (3, (0.64, 0.42)))], dict(tief=0.035))),
    "wood": ("log_side", lambda: ([ausschnitt(ring_sheet(0), wie=1.0), ausschnitt(bark_sheets()[0], wie=0.7), ausschnitt(bark_sheets()[2], (0.3, 0.5), 0.7)], dict(tief=0.022, dirt=0.15, hell=0.54, hub=0.62))),
    "sand": ("sand", lambda: ([stronger(ausschnitt(sand_sheets()[i], wo, 0.90), 3.0) for i, wo in ((5, (0.5, 0.5)), (0, (0.5, 0.9)), (4, (0.5, 0.5)))], dict(tief=0.13, rund=0.15, hell=0.62, hub=0.60, grain=flecken(0.045, 0.02), grain_by=0.07))),
    "bricks": ("bricks", lambda: ([ausschnitt(brick_sheets()[i], wo, 0.60, 0.8) for i, wo in ((0, (0.50, 0.50)), (1, (0.50, 0.50)), (2, (0.50, 0.50)))], dict(tief=0.045, hell=0.62))),
    "rubble": ("rubble", lambda: ([ausschnitt(rubble_sheets()[i], wo, 0.74, 1.0) for i, wo in ((1, (0.36, 0.40)), (0, (0.50, 0.50)), (3, (0.40, 0.50)))], dict(tief=0.055, hell=0.60))),
    "half_timber": ("half_timber", lambda: ([ausschnitt(plank_sheets()[0], (0.5, 0.5), 0.80, 0.8), *(ausschnitt(half_timber_sheets()[i], wie=1.0, scharf=0.6) for i in (0, 1))], dict(tief=0.04, hell=0.58))),
    "plaster": ("plaster", lambda: ([ausschnitt(plaster_sheets()[i], wo, 0.70, 2.0) for i, wo in ((0, (0.50, 0.50)), (1, (0.50, 0.50)), (2, (0.50, 0.50)))], dict(tief=0.05, rund=0.08, hell=0.60))),
    "thatch": ("thatch", lambda: ([ausschnitt(thatch_top_sheets()[0], (0.5, 0.5), 0.80, 0.8), *(ausschnitt(thatch_sheets()[i], (0.5, 0.60), 0.72, 1.2) for i in (0, 1))], dict(tief=0.06, hell=0.60))),
    "shingles": ("shingles", lambda: ([ausschnitt(shingle_sheets()[i], wo, 0.62, 1.0) for i, wo in ((0, (0.50, 0.50)), (1, (0.50, 0.50)), (2, (0.50, 0.50)))], dict(tief=0.06, hell=0.60))),
    "cobbles": ("cobbles", lambda: ([ausschnitt(cobble_sheets()[i], wo, 0.80, 1.0) for i, wo in ((0, (0.50, 0.50)), (1, (0.50, 0.50)), (2, (0.50, 0.50)))], dict(tief=0.045))),
    "glass": ("glass", lambda: ([window(0.0, 0.85), window(0.01, 1.4), window(0.0, 0.75)], dict(tief=0.05, rund=0.05, hell=0.62, gloss=0.35, tight=26, edge=0.4)))}


def stronger(face, k):
    """Gegensätze im Würfel verstärken: Die Windwellen im Sand sind im Block so leise, dass man sie in 40 Punkten nicht sähe."""
    lab, height = face; middle = lab.mean((0, 1)); return middle + (lab - middle) * k, height


def window(dL, satt):
    """Eine Seite des Glaswürfels: die Scheibe vor hellem Himmelblau, unten dunkler. Rahmen und Blei stehen vor dem Glas. satt gleicht aus, dass Licht die Farbe bleicht und Schatten sie kräftigt."""
    g = glass(); a = g[..., 3:]; n = len(g); y, x = np.mgrid[0:n, 0:n] / n; back = ink("#a9d3d6") * [1, satt, satt] + dL * np.array([1, 0, 0]) + np.stack([0.05 - 0.13 * step(y + 0.25 * x, 0.25, 1.1), 0 * y, 0 * y], -1); return oklab(g[..., :3]) * a + back * (1 - a), blur(np.where(a[..., 0] > 0.8, np.where(np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y)) < SASH, 1.0, 0.55), 0.2), 0.006)


def paint(job):
    """Block-Bilder malen, die sich Zwischenstände teilen. items: Ordner für die Würfel, die dazu gehören, oder None."""
    folder, items, names = job; out = []
    for name in names:
        make, count = BLOCKS[name]; tiles = [make(v) for v in range(count)]
        save(f"{folder}/{name}.png", [t[0] for t in tiles]); save(f"{folder}/{name}_n.png", [t[1] for t in tiles])
        out.append(f"{name}: {count} Fassungen, Gitter {grid([t[0] for t in tiles]):.4f}")
    return "\n".join(out + cubes(items, names))


def cubes(items, names):
    out = []
    for cube, (source, sides) in CUBES.items():
        if items and source in names: faces, extra = sides(); wuerfel(f"{items}/{cube}.png", faces, **extra); out.append(f"Würfel {cube}")
    return out


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__)) + "/../../assets/"; names = sys.argv[1:]; folder = names.pop(0) if names and "/" in names[0] else here + "blocks"; os.makedirs(folder, exist_ok=True); start = time.time()
    items = here + "items" if folder == here + "blocks" else None; jobs = [(folder, items, [n for n in job if not names or n in names]) for job in JOBS]
    with Pool(2) as pool:
        for text in pool.imap_unordered(paint, [j for j in jobs if j[2]], chunksize=1): print(text, flush=True)
    for name, make in SHEETS.items():
        if not names or name in names: Image.fromarray((np.clip(make(), 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(f"{folder}/{name}.png", optimize=True); print("\n".join([name] + cubes(items, [name])))
    print(f"{time.time() - start:.1f} s")
