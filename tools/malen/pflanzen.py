"""Pflanzen, Büsche, Findlinge und das Laub, das an den Kronen übersteht: kleine Modelle (assets/blocks/<name>.glb) und ihr gemeinsames Bild (assets/blocks/plants.png).
    python3 tools/malen/pflanzen.py [ordner/]
Halme und Blumen sind wenige gebogene Flächen, die von der Mitte nach außen fallen, nie gekreuzte Bilder. Der Shader zeigt beide Seiten, dreht jede Pflanze zufällig um die Mitte ihrer Zelle
und beleuchtet sie wie den Boden darunter. Licht und Schatten sind darum gemalt, und zwar so, dass sie in jeder Drehung stimmen: unten dunkel, Spitzen hell. Büsche, Findlinge und Stümpfe haben echte Flächen.
Maße in Blöcken: Zelle 0 bis 1, Boden y = 0, alles im Umkreis 0,44 um (0,5 | 0,5) und unter 0,95. Farbe kommt nur aus dem Bild, das Gelände kennt keine Eckfarben.
An den Kronen liegt vor jeder Seite eines Laub-Blocks ein gemalter Blattballen (<Laub>_twigs.glb, siehe laub() und krone()).
"""
import json, os, struct, sys
import numpy as np
from PIL import Image
from malkasten import *
from malkasten import N
from bloecke import BRIGHT, FIR, FOLIAGE, OLIVE, POPLAR, SHADE, SNOW, SUNLIT, fan, flutter, leaf, leather, moss_lump, twig

ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "blocks")
RAND = 12  # so weit malt jedes Feld über seine Kante hinaus, sonst mischen sich in der Ferne die Nachbarn ein
BREIT, HOCH = 1024, 1024
FELDER = {name: (72 * i, 0, 72, 256) for i, name in enumerate(("gras", "gras2", "duerr", "duerr2", "schilf", "kolben", "stiel"))}  # Halme: Fuß unten, Spitze oben
FELDER |= {name: (128 * i, 256, 128, 128) for i, name in enumerate(("mohn", "margerite", "hut", "stein"))}  # von oben gesehen, Mitte in der Mitte
FELDER |= {"farn": (0, 384, 128, 128), "glocke": (128, 384, 128, 128), "pilzstiel": (256, 384, 72, 128), "steinseite": (328, 384, 184, 128)}
FELDER |= {"busch": (0, 512, 256, 256), "rinde": (256, 512, 256, 256), "fels": (0, 768, 192, 256), "moos": (512, 768, 256, 256), "schnee": (320, 768, 128, 128), "bruch": (192, 896, 128, 128), "porling": (320, 896, 128, 128),
           "zweig": (448, 768, 64, 128), "blatt": (448, 896, 64, 128)}  # Busch, Findling, Baumstumpf
FELDER |= {name: (512 + 256 * (i % 2), 256 * (i // 2), 256, 256) for i, name in enumerate(("leaves", "light_leaves", "dry_leaves", "needles", "snowy_needles", "snowy_top"))}  # Blattballen der Kronen, so benannt wie ihr Block


def farbe(text): return oklab(rgb(text))


# --- Das Bild -----------------------------------------------------------------------------------------------------------

def treppe(t, *farben):
    """Farben (OKLab) von t = 0 bis 1, dazwischen weich."""
    t = np.clip(t, 0, 1) * (len(farben) - 1); i = np.minimum(t.astype(int), len(farben) - 2); f = step(t - i, 0, 1)[..., None]; farben = np.array(farben); return farben[i] * (1 - f) + farben[i + 1] * f


def feld(name):
    """(Ausschnitt, u, v): u quer -1..1, v von unten 0 bis oben 1, beide gehen im Rand weiter."""
    x, y, b, h = FELDER[name]; at = np.s_[y:y + h, x:x + b]; py, px = np.mgrid[0:h, 0:b] + 0.5; return at, (px - b / 2) / (b / 2 - RAND), 1 - (py - RAND) / (h - 2 * RAND)


def halmfarbe(a, name, unten, oben, rippe=0.030):
    """Halm: Fuß im Schatten, Spitze hell, links der Rippe Licht, rechts Schatten, beide Kanten getuscht."""
    at, u, v = feld(name); unten, oben = farbe(unten), farbe(oben); c = treppe(v, unten + [-0.075, 0.004, -0.012], unten, unten * 0.45 + oben * 0.55, oben)
    c = c + (step(u, -0.02, 0.10) * -0.030 + (1 - step(np.abs(u + 0.02), 0.05, 0.15)) * rippe - step(np.abs(u), 0.72, 0.95) * 0.040)[..., None] * [1, -0.03, 0.05]; a[at] = c


def scheibe(name):
    at, u, v = feld(name); v = v * 2 - 1; return at, u, v, np.hypot(u, v), np.arctan2(v, u)


def stoff(name, fassung, breit, hoch):
    """Ausschnitt aus einem fertigen Block-Bild (OKLab): So sehen Findling, Stumpf und Busch aus wie Fels, Stamm und Laub daneben."""
    return oklab(np.asarray(Image.open(os.path.join(ZIEL, name + ".png")).convert("RGB").crop((0, 256 * fassung, breit, 256 * fassung + hoch)), float) / 255)


def polster(u, v, seed, n, r):
    """Runde Moospolster, die vorderen liegen über den hinteren: (Helligkeit -1..1, Rand 0..1)."""
    z = rng(seed); hell = np.zeros_like(u); rand = np.zeros_like(u)
    for x, y in sorted(z.uniform(-1.15, 1.15, (n, 2)), key=lambda p: -p[1]):
        q = r * z.uniform(0.7, 1.25); d = np.hypot(u - x, (v - y) * 1.15) / q; m = 1 - step(d, 0.94, 1.02); h = 0.9 - 1.5 * np.hypot(u - x + q * 0.30, v - y - q * 0.35) / q; hell = hell * (1 - m) + np.clip(h, -1, 1) * m; rand = rand * (1 - m) + step(d, 0.72, 1.0) * m
    return hell, rand


def wildwuchs(a):
    """Die Felder für Busch, Findling und Stumpf. Das Licht macht hier der Shader, gemalt ist nur: Fuß dunkel und kühl, oben hell und warm."""
    at, u, v = feld("busch"); a[at] = stoff("leaves", 0, 256, 256) + treppe(v, np.array([-0.115, 0.012, -0.030]), np.array([-0.030, 0.0, -0.004]), np.array([0.030, -0.006, 0.014]), np.array([0.075, -0.012, 0.030]))
    halmfarbe(a, "blatt", "#3f7d35", "#86b540", 0.034); halmfarbe(a, "zweig", "#5c4434", "#a98d6a", 0.030)
    at, u, v = feld("rinde"); c = stoff("log_side", 0, 256, 256); c = (c - farbe("#755440")) * [0.9, 0.7, 0.7] + farbe("#6f5f52") + treppe(v, np.array([-0.100, 0.004, -0.012]), np.zeros(3), np.array([0.035, 0, 0.006])); hell, rand = polster(u, v * 2 - 1, 5, 110, 0.19)
    m = (1 - step(v - 0.24 - 0.14 * np.sin(u * 7.0) - 0.07 * np.sin(u * 17 + 1), -0.02, 0.03))[..., None]; a[at] = c * (1 - m) + (farbe("#5f7d38") + hell[..., None] * [0.055, -0.004, 0.022] - rand[..., None] * [0.070, 0.0, 0.020]) * m
    at, u, v = feld("fels"); a[at] = stoff("stone", 1, 192, 256) + treppe(v, np.array([-0.120, 0.004, -0.018]), np.array([-0.020, 0, -0.002]), np.array([0.025, 0, 0.006]))
    at, u, v = feld("schnee"); a[at] = treppe(v, farbe("#aebfd3"), farbe("#cfdbe7"), farbe("#e6edf3"), farbe("#f0f4f7")) - (np.exp(-((v - 0.55 - 0.05 * np.sin(u * 3)) / 0.04) ** 2) * 0.020)[..., None] * [1, 0, 0.2]
    at, u, v = feld("bruch"); q = (u * 5.5 + 0.35 * np.sin(v * 5)) % 1; a[at] = treppe(v + 0.06 * np.sin(u * 23), farbe("#2e1f1a"), farbe("#5e402c"), farbe("#9a7348"), farbe("#cfae78")) + ((1 - step(q, 0.05, 0.40)) * -0.050 + step(q, 0.75, 0.95) * 0.022)[..., None] * [1, 0, 0.1]
    at, u, v = feld("porling"); w = v + 0.03 * np.sin(u * 6); c = treppe(w, farbe("#6e4128"), farbe("#96552c"), farbe("#c17a3c"), farbe("#dc9f5c"), farbe("#f0dcb4")); c -= ((1 - step(np.abs(w - 0.42), 0.0, 0.035)) * 0.050 + (1 - step(np.abs(w - 0.68), 0.0, 0.030)) * 0.040)[..., None] * [1, 0, 0.1]; a[at] = c


class Ballen(Sheet):
    """Malblatt für einen Blattballen: WEIT Blöcke breit, am Rand läuft nichts um. dreh: Um so viel Grad dreht sich alles, was gemalt wird, um die Mitte."""
    def __init__(self, grund):
        super().__init__(grund, seed=77); self.dreh = 0.0
        for name in ("lab", "height", "mark", "rough", "rank", "wx", "wy", "pen"): a = getattr(self, name); setattr(self, name, np.tile(a, (2, 2) + (1,) * (a.ndim - 2))[:int(N * WEIT), :int(N * WEIT)].copy())

    def window(self, x, y, rx, ry=None):
        c, s, h = np.cos(np.radians(self.dreh)), np.sin(np.radians(self.dreh)), WEIT / 2; r = np.hypot(rx, ry or rx); X, Y = h + (x - h) * c + (y - h) * s, h - (x - h) * s + (y - h) * c
        ix, iy = (np.arange(max(int((q - r) * N) - 3, 0), min(int((q + r) * N) + 4, int(N * WEIT))) for q in (X, Y)); at = tuple(np.broadcast_arrays(iy[:, None], ix[None, :])); a, b = ix[None, :] / N - X, iy[:, None] / N - Y
        return at, a * c - b * s + self.wx[at], a * s + b * c + self.wy[at]


def blaetter(s, x, y, q, own, lage, ton):
    """Ein Büschel des Laubbaums, wie leaf_sheets() in bloecke.py es malt."""
    r = rng(own); split, line = ((0.018, -0.020), (0.040, -0.045), (0.046, -0.020))[lage]
    for dx, dy, w, lang, breit, bogen in twig(q, own): leaf(s, x + dx, y + dy, w, lang, breit, bogen, ton + [0.008 * r.normal(), 0, 0], FOLIAGE[0] + [line, 0, 0], split, lage > 0)


WEIT, HALB = 1.5, 0.77  # so viele Blöcke breit wird ein Blattballen gemalt, und so weit reicht seine Fläche im Spiel von der Mitte zum Rand (steckt auch in plants.gdshader: 1,198 von der Ecke zur Mitte des Blocks)
RINGE = ((13, 0.47, 25, 0), (11, 0.41, 40, 1), (5, 0.43, 40, 2), (9, 0.24, 90, 1), (6, 0.26, 180, 2), (3, 0.08, 180, 2), (1, 0.20, 90, 3))  # Büschel eines Ballens: Anzahl, Abstand von der Mitte, so schief dürfen sie hängen, Lage
LAUB = {"leaves": (blaetter, 0.130, FOLIAGE[1:] + [SUNLIT], RINGE, 5), "light_leaves": (flutter, 0.116, POPLAR[1:], RINGE, 6), "dry_leaves": (leather, 0.128, OLIVE[1:], RINGE, 7), "needles": (fan, 0.145, FIR[1:], RINGE, 8),
        "snowy_needles": (fan, 0.145, FIR[1:], RINGE, 9), "snowy_top": (fan, 0.145, FIR[1:], (), 10)}  # Maler, Größe und Töne wie auf dem Block


def laub(a, deckung):
    """Blattballen: Büschel wie auf dem Laub-Block, außen zeigen sie nach außen, und ringsum ist nichts. So steht das Laub über die Kanten der Würfel hinaus."""
    h = WEIT / 2; klein = lambda m: m.reshape(256, 3, 256, 3, -1).mean((1, 3))
    for name, (male, q, toene, ringe, seed) in LAUB.items():
        z = rng(seed); stellen = []; hell = []
        for zahl, r, schief, lage in ringe:
            w = z.uniform(0, 360); stellen += [(w + (i + z.uniform(-0.25, 0.25)) * 360 / zahl, max(r + z.normal() * 0.035, 0), z.uniform(-schief, schief), lage, int(z.integers(1, 9999))) for i in range(zahl)]
        for grund in (0.2, 0.9):  # auf zwei Gründe gemalt: Der Unterschied verrät, wo nichts ist
            s = Ballen(np.array([grund, 0, 0])); zufall = rng(seed + 50)
            for w, r, schief, lage, own in stellen:
                ton = toene[lage] + np.array([0.014, -0.0015, 0.004]) * zufall.integers(-1, 2); k = np.radians(schief); s.dreh = w + schief  # das Büschel hängt an seinem Ort, dreht sich aber selbst um "schief" weiter
                if name != "snowy_needles" or np.cos(np.radians(w)) > -0.35: male(s, h - r * np.sin(k), h + r * np.cos(k), q, own, min(lage, 2), ton)  # unter dem Schnee sieht man keine
            hell.append(s.lab)
        alpha = np.clip(1 - (hell[1] - hell[0])[..., 0] / 0.7, 0, 1); c = hell[0] - (1 - alpha)[..., None] * np.array([0.2, 0, 0])
        block = stoff("needles" if name.startswith("snowy") else name, 0, 256, 256)  # im Mittel so hell wie der Block dahinter
        weich = blur(c[..., 0], 0.045) / np.maximum(blur(alpha, 0.045), 0.02); c[..., 0] -= alpha * 0.75 * (weich - c[..., 0].sum() / max(alpha.sum(), 1)) * (alpha > 0.02); c[..., 0] += alpha * (block[..., 0].mean() - c[..., 0].sum() / max(alpha.sum(), 1))  # wie in crown(): Sonst hätte jeder Block in der Mitte einen hellen Fleck und man könnte sie zählen
        if name.startswith("snowy"):  # Schnee wie snow_load() in bloecke.py: eine Decke, ein Umriss, Schatten nur unten rechts
            y, x = np.mgrid[0:len(c), 0:len(c)] / N - h; w, r = np.arctan2(y, x), np.hypot(x, y)
            if name == "snowy_top": d = r - 0.585 - 0.040 * np.sin(5 * w + 1) - 0.022 * np.sin(8 * w + 2)
            else:
                d = np.hypot(np.maximum(np.abs(x) - 0.42, 0), np.maximum(np.abs(y + 0.31) - 0.04, 0)) - 0.215 - 0.012 * np.sin(x * 11 + 1)
                for mitte, tief, halb in ((-0.36, 0.11, 0.18), (0.04, 0.03, 0.17), (0.38, 0.17, 0.16)): e = np.maximum((np.hypot((x - mitte) / halb, np.maximum(y - tief + halb, 0) / halb) - 1) * halb, -0.3 - y); m = np.clip(0.5 + 0.5 * (e - d) / 0.055, 0, 1); d = e * (1 - m) + d * m - 0.055 * m * (1 - m)
            gy, gx = np.gradient(d); dunkel = np.clip((gx * 0.42 + gy * 0.91) / (np.hypot(gx, gy) + 1e-9), 0, 1); m = (0.55 * (1 - step(np.roll(d, 12, 0), -0.005, 0.070)) * alpha)[..., None]; c = c * (1 - m) + (FIR[0] - [0.09, 0, 0.02]) * m
            schnee = oklab(rgb(SNOW)) + 0.5 * BRIGHT + (dunkel * (0.80 * (1 - step(-d, 0.010, 0.110)) + 0.55 * cover(-d - 0.014 * dunkel, 2)))[..., None] * SHADE
            for farb, breit in ((farbe("#8298b7"), 0.006), (schnee, 0)): m = cover(d - breit * dunkel, 1.5)[..., None]; c = c * (1 - m) + farb * m; alpha = np.maximum(alpha, m[..., 0])
        c, alpha = klein(c), klein(alpha[..., None]); x, y, b, hoch = FELDER[name]; a[y:y + hoch, x:x + b] = np.where(alpha > 0.02, c / np.maximum(alpha, 0.02), toene[0]); deckung[y:y + hoch, x:x + b] = alpha[..., 0]


def moos(a):
    """Moosdecke von oben gesehen: dieselben Polster wie auf dem Waldboden, jedes hell zur Mitte und dunkel nach außen. So stimmt das Licht, wie herum der Stein auch liegt."""
    s = Ballen("#54742f"); z = rng(11); h = WEIT / 2; zahl = 400
    for i in reversed(range(zahl)):  # außen zuerst: Die oberen liegen über den unteren
        s.dreh = i * 137.5 + z.uniform(-9, 9); q = z.choice([0.040, 0.056, 0.078], p=[0.4, 0.35, 0.25]) * z.uniform(0.9, 1.15)
        moss_lump(s, h, h + 0.82 * np.sqrt((i + 0.5) / zahl), q, int(z.integers(1 << 20)), farbe("#6f8f3d") + np.array([0.022, -0.003, 0.008]) * z.integers(-1, 2), 1.0, 0.86)
    x, y, b, hoch = FELDER["moos"]; a[y:y + hoch, x:x + b] = s.lab.reshape(256, 3, 256, 3, 3).mean((1, 3))


def blatt():
    a = np.zeros((HOCH, BREIT, 3)); a[:] = farbe("#5b8a3e"); deckung = np.ones((HOCH, BREIT)); wildwuchs(a); moos(a); laub(a, deckung)
    halmfarbe(a, "gras", "#4f8a3a", "#a3cb62"); halmfarbe(a, "gras2", "#457f3c", "#8dbd58"); halmfarbe(a, "duerr", "#b08e4a", "#e6d08a"); halmfarbe(a, "duerr2", "#997740", "#d3b972"); halmfarbe(a, "schilf", "#6d8a45", "#b7bd74"); halmfarbe(a, "stiel", "#4d7a38", "#6f9b48", 0.02)
    at, u, v = feld("kolben"); c = treppe(v, *(farbe(t) for t in ("#5a3825", "#7a4f30", "#7a4f30", "#8d613c"))); c += ((1 - step(np.abs(u + 0.35), 0.10, 0.45)) * 0.050 - step(u, 0.30, 0.85) * 0.045)[..., None] * [1, 0, 0.1]; a[at] = c  # Rohrkolben: samtig, links ein breites Licht
    # Mohn: vier runde Blätter, jedes liegt über dem nächsten, dunkle Mitte mit Staubfäden
    at, u, v, r, w = scheibe("mohn"); rot, tief = farbe("#d2472f"), farbe("#8f2a28"); c = np.broadcast_to(rot, (*r.shape, 3)).copy()
    for n, i in enumerate((0, 2, 1, 3)):
        g = np.radians(90 * i); x, y = u - 0.50 * np.cos(g), v - 0.50 * np.sin(g); d = np.hypot(x, y) - 0.66 - 0.03 * np.sin(5 * np.arctan2(y, x) + i); q = np.clip(r, 0, 1.3)
        form = treppe(q, tief, rot + [-0.030, 0.004, -0.004], rot + [0.012, 0, 0.004], rot + [0.058, -0.010, 0.022]); form = form - (1 - step(-d, 0.0, 0.10))[..., None] * [0.055, 0.004, 0.016] - np.array([0.055, 0.0, 0.012]) * (n < 2); m = step(-d, -0.012, 0.012)[..., None]; c = c * (1 - m) + form * m
    k = lambda form, f, anteil=1.0: c * (1 - (form * anteil)[..., None]) + farbe(f) * (form * anteil)[..., None]
    c = k(1 - step(r + 0.05 * np.cos(4 * w), 0.30, 0.38), "#5a2428", 0.85); c = k(1 - step(r, 0.17, 0.21), "#3a2a2c"); c = k(1 - step(np.hypot(((w / (2 * np.pi) * 11) % 1 - 0.5) * 0.15, r - 0.26), 0.018, 0.034), "#c9a24e"); c = k(1 - step(np.hypot(u + 0.05, v - 0.05), 0.04, 0.09), "#6d6a58"); a[at] = c
    # Margerite: vierzehn schmale Blätter, ein paar liegen hinten, gewölbte gelbe Mitte
    at, u, v, r, w = scheibe("margerite"); c = np.broadcast_to(farbe("#7f9468"), (*r.shape, 3)).copy()
    for hinten in (True, False):
        for i in range(7 if hinten else 9):
            g = 2 * np.pi * (i + (0.5 if hinten else 0.1)) / (7 if hinten else 9) + 0.16 * np.sin(i * 2.4); laengs, quer = u * np.cos(g) + v * np.sin(g), -u * np.sin(g) + v * np.cos(g); lang = 1.10 + 0.07 * np.sin(i * 1.7); d = np.where(laengs < 0, 9, np.hypot(np.maximum(laengs - lang + 0.25, 0), quer) - 0.25 * np.clip(0.45 + laengs, 0, 1))
            form = treppe(laengs, farbe("#b9b4bd"), farbe("#dcd5cb"), farbe("#efe9da"), farbe("#f3eee2")) - (step(-quer, 0.02, 0.06) * 0.030 + (0.045 if hinten else 0))[..., None] * np.array([1, -0.06, 0.12]); form = form - (1 - step(-d, 0.0, 0.055))[..., None] * [0.075, -0.004, 0.016]; m = step(-d, -0.012, 0.012)[..., None]; c = c * (1 - m) + form * m
    k = lambda form, f, anteil=1.0: c * (1 - (form * anteil)[..., None]) + farbe(f) * (form * anteil)[..., None]
    c = k(1 - step(r, 0.33, 0.42), "#8a7b72", 0.7); c = k(1 - step(r, 0.29, 0.32), "#bd8528"); c = k(1 - step(np.hypot(u + 0.03, v - 0.04), 0.20, 0.25), "#e0b03c"); c = k(1 - step(np.hypot(u + 0.07, v - 0.08), 0.07, 0.14), "#f0cb62"); a[at] = c
    # Steinpilz: Hut oben hell, zum Rand dunkel, die Kante selbst ein heller Streifen
    at, u, v, r, w = scheibe("hut"); c = treppe(r + 0.03 * np.sin(3 * w + 0.6), farbe("#b57f52"), farbe("#a06a43"), farbe("#96603a"), farbe("#714326")); c += (1 - step(np.hypot(u + 0.20, v - 0.24) + 0.05 * np.sin(3 * w), 0.16, 0.30))[..., None] * [0.045, -0.004, 0.006]; a[at] = c
    at, u, v = feld("pilzstiel"); c = treppe(v, farbe("#a58d66"), farbe("#d9c7a2"), farbe("#e2d2b0"), farbe("#bfa983")); c += (step(-u, 0.1, 0.7) * 0.018 - step(u, 0.15, 0.8) * 0.045)[..., None] * [1, 0, 0.1]; a[at] = c
    # Farnblatt: v = 0 liegt an der Rippe. Jede Fläche ist selbst wieder ein kleiner Wedel mit Mittelrippe, von beiden Kanten her eingeschnitten
    at, u, v = feld("farn"); s = (u - 0.35 * v) / np.maximum(0.75 * (1 - v), 0.06); breit = np.minimum(np.abs(s), 1.2); q = np.abs((v * 6.5 - 0.42 * breit) % 1 - 0.5) * 2; c = treppe(v, farbe("#34683f"), farbe("#3f7848"), farbe("#5a914f"), farbe("#7fae5c")) + (step(s, -0.05, 0.05) * -0.022)[..., None] * [1, -0.03, 0.05]
    m = step(q, 0.94 - 0.62 * breit, 1.10 - 0.62 * breit)[..., None] * 0.85; c = c * (1 - m) + farbe("#29573a") * m; c += ((1 - step(breit, 0.04, 0.14)) * 0.035)[..., None] * [1, 0, 0.1]; a[at] = c
    # Glockenblume, von der Spitze (v = 1) zum Saum (v = 0): zwei Zipfel nebeneinander, dazwischen eine Falte und unten der Blick nach innen
    at, u, v = feld("glocke"); q = np.abs((u % 1) - 0.5) * 2; c = treppe(v, farbe("#7f95e4"), farbe("#6480d8"), farbe("#5a74cf"), farbe("#4c62b8"), farbe("#4c62b8")); c += ((1 - step(np.abs(q - 0.10), 0.05, 0.32)) * 0.040 - step(q, 0.55, 0.98) * 0.050)[..., None] * [1, -0.02, 0.05]
    saum = v - 0.02 - 0.34 * q ** 1.6; m = (1 - step(saum, 0.05, 0.10))[..., None]; c = c * (1 - m) + farbe("#93a6ea") * m; m = (1 - step(saum, -0.03, 0.02))[..., None]; c = c * (1 - m) + farbe("#3c4a94") * m
    m = step(v + 0.10 * np.cos(2 * np.pi * u), 0.86, 0.92)[..., None]; c = c * (1 - m) + farbe("#5b8a3e") * m; a[at] = c
    # Steinchen: Deckel hell mit einer Bruchkante, Seite nach unten kühler und dunkler
    at, u, v, r, w = scheibe("stein"); c = treppe(np.clip(0.5 - 0.5 * v + 0.25 * u, 0, 1), farbe("#a8a199"), farbe("#9a948d"), farbe("#8e8983")); c += ((1 - step(np.abs(u * 0.5 - v + 0.16 + 0.05 * np.sin(5 * u)), 0.0, 0.05)) * -0.035 + step(-(u * 0.5 - v + 0.16), 0, 0.02) * 0.016)[..., None] * [1, 0, 0.1]; a[at] = c
    at, u, v = feld("steinseite"); c = treppe(v, farbe("#6b686b"), farbe("#7f7b7b"), farbe("#908b85")); c += (step(v, 0.80, 0.98) * 0.030)[..., None] * [1, 0, 0.05]; a[at] = c
    return Image.fromarray((np.clip(np.concatenate([from_oklab(a), deckung[..., None]], -1), 0, 1) * 255 + 0.5).astype(np.uint8))


# --- Die Formen --------------------------------------------------------------------------------------------------------

class Pflanze:
    def __init__(self): self.punkte = []; self.uv = []; self.licht = []

    def dreieck(self, name, *ecken, licht=(0, 1, 0)):
        """ecken: je (Punkt, u -1..1, v 0..1 im Feld[, eigenes licht]). licht: wohin die Fläche schaut. Halme schauen nach oben, damit sie so hell sind wie der Boden darunter."""
        x, y, b, h = FELDER[name]
        for p, u, v, *eigen in ecken: w = np.asarray(eigen[0] if eigen else licht, float); self.punkte.append(p); self.licht.append(w / np.linalg.norm(w)); self.uv.append(((x + b / 2 + np.clip(u, -1, 1) * (b / 2 - RAND)) / BREIT, (y + h - RAND - np.clip(v, 0, 1) * (h - 2 * RAND)) / HOCH))

    def halm(self, name, fuss, richtung, hoch, weit, breit, stufen=(0, 0.42, 0.76), dreh=0.0, spitz_unten=False, knick=2.0, v=(0.0, 1.0)):
        """Gebogener Halm: steigt steil auf und fällt nach außen. stufen: Höhen mit zwei Ecken, darüber die Spitze."""
        w = np.radians(richtung); aus = np.array([np.cos(w), 0, np.sin(w)]); quer = np.array([-np.sin(w + dreh), 0, np.cos(w + dreh)]); fuss = np.array([0.5 + fuss[0], 0, 0.5 + fuss[1]])
        ort = lambda t: fuss + aus * weit * t ** knick + np.array([0, hoch * (t - 0.10 * t ** 3) / 0.90, 0]); dick = lambda t: breit / 2 * (0.62 + 1.1 * t if t < 0.35 else 1.0 - 0.62 * ((t - 0.35) / 0.65) ** 1.5); hoehe = lambda t: v[0] + (v[1] - v[0]) * t
        paare = [((ort(t) - quer * dick(t), -1, hoehe(t)), (ort(t) + quer * dick(t), 1, hoehe(t))) for t in stufen]; spitze = (ort(1.0), 0, hoehe(1.0))
        if spitz_unten: self.dreieck(name, (ort(0), 0, hoehe(0)), *paare[0])
        for (a, b), (c, d) in zip(paare, paare[1:]): self.dreieck(name, a, b, d); self.dreieck(name, a, d, c)
        self.dreieck(name, *paare[-1], spitze); return ort

    def stiel(self, name, unten, oben, breit, v=(0, 1)):
        """Schmaler gerader Stiel aus zwei gekreuzten Streifen: Ein einzelner verschwindet von der Seite, und die Blüte schwebt."""
        unten, oben = np.asarray(unten, float), np.asarray(oben, float)
        for quer in (np.array([0.6, 0, 0.8]) * breit / 2, np.array([0.8, 0, -0.6]) * breit / 2): e = [(unten - quer, -1, v[0]), (unten + quer, 1, v[0]), (oben + quer, 1, v[1]), (oben - quer, -1, v[1])]; self.dreieck(name, *e[:3]); self.dreieck(name, e[0], e[2], e[3])

    def bluete(self, name, mitte, r, richtung, neigung, tief, ecken=8, dreh=0.0, wellig=0.0):
        """Blüte aus Dreiecken um die Mitte. neigung kippt sie nach richtung, tief > 0: Schale, tief < 0: gewölbt."""
        w, k = np.radians(richtung), np.radians(neigung); aus = np.array([np.cos(w), 0, np.sin(w)]); hoch = np.array([0, np.cos(k), 0]) + aus * np.sin(k); a = np.cross([-np.sin(w), 0, np.cos(w)], hoch); b = np.cross(hoch, a); vorn, quer = a * np.cos(dreh) + b * np.sin(dreh), b * np.cos(dreh) - a * np.sin(dreh); mitte = np.asarray(mitte, float); rand = []
        for i in range(ecken): g = 2 * np.pi * i / ecken; q = r * (1 + wellig * (-1) ** i); rand.append((mitte + (vorn * np.cos(g) + quer * np.sin(g)) * q + hoch * r * (tief + wellig * (-1) ** i), np.cos(g) * q / r / (1 + wellig), 0.5 + 0.5 * np.sin(g) * q / r / (1 + wellig)))
        for i in range(ecken): self.dreieck(name, (mitte, 0, 0.5), rand[i], rand[(i + 1) % ecken])

    def glocke(self, oben, r, lang, richtung, neigung):
        """Hängende Blüte: oben und unten drei Ecken, gegeneinander verdreht. Unten stehen drei Zipfel nach außen, oben schließt der Kelch."""
        w, k = np.radians(richtung), np.radians(neigung); aus = np.array([np.cos(w), 0, np.sin(w)]); ab = np.array([0, -np.cos(k), 0]) + aus * np.sin(k); quer = np.array([-np.sin(w), 0, np.cos(w)]); vorn = np.cross(quer, ab); oben = np.asarray(oben, float)
        ring = lambda tief, radius, dreh: [oben + ab * lang * tief + (vorn * np.cos(g) + quer * np.sin(g)) * radius for g in np.arange(3) * 2 * np.pi / 3 + dreh]; hals, saum = ring(0.06, r * 0.62, 0), ring(1.0, r * 1.12, np.pi / 3); self.dreieck("glocke", *((p, u, 1) for p, u in zip(hals, (-0.2, 0, 0.2))))
        for i in range(3): j = (i + 1) % 3; self.dreieck("glocke", (hals[i], 0, 0.9), (hals[j], 1, 0.9), (saum[i], 0.5, 0)); self.dreieck("glocke", (hals[j], 0, 0.9), (saum[i], -0.5, 0), (saum[j], 0.5, 0))

    def pilz(self, x, z, hoch, r, kopf, ecken, schief=(0, 0), dick=None, rund=False):
        """Steinpilz: bauchiger Stiel, gewölbter Hut. kopf: Höhe des Huts."""
        fuss = np.array([0.5 + x, 0, 0.5 + z]); oben = fuss + [schief[0], hoch, schief[1]]; ring = lambda radius, y, n, dreh=0.3: [fuss + [schief[0] * y / hoch + np.cos(g) * radius, y, schief[1] * y / hoch + np.sin(g) * radius] for g in np.arange(n) * 2 * np.pi / n + dreh]
        if rund:
            lagen = [(ring(r * 0.62, hoch - kopf * 0.16, ecken), 0.60), (ring(r, hoch - kopf, ecken), 1.0)]
        else: lagen = [(ring(r, hoch - kopf, ecken), 1.0)]
        auf = lambda q, i: (np.cos(2 * np.pi * i / ecken) * q, 0.5 + 0.5 * np.sin(2 * np.pi * i / ecken) * q); innen, q0 = lagen[0]
        for i in range(ecken): j = (i + 1) % ecken; self.dreieck("hut", (oben, 0, 0.5), (innen[i], *auf(q0, i)), (innen[j], *auf(q0, i + 1)))
        for (a, qa), (b, qb) in zip(lagen, lagen[1:]):
            for i in range(ecken): j = (i + 1) % ecken; self.dreieck("hut", (a[i], *auf(qa, i)), (b[i], *auf(qb, i)), (b[j], *auf(qb, i + 1))); self.dreieck("hut", (a[i], *auf(qa, i)), (b[j], *auf(qb, i + 1)), (a[j], *auf(qa, i + 1)))
        unten = ring(dick, 0, 3)
        if rund:
            mitte = ring(dick * 0.70, hoch - kopf * 0.7, 3)
            for i in range(3): j = (i + 1) % 3; self.dreieck("pilzstiel", (unten[i], -1, 0), (unten[j], 1, 0), (mitte[j], 1, 1)); self.dreieck("pilzstiel", (unten[i], -1, 0), (mitte[j], 1, 1), (mitte[i], -1, 1))
        else:
            for i in range(3): self.dreieck("pilzstiel", (unten[i], -1, 0), (unten[(i + 1) % 3], 1, 0), (oben, 0, 1))

    def stein(self, x, z, r, hoch, ecken, dreh, platt=0.8, seed=1):
        zufall = rng(seed); g = np.arange(ecken) * 2 * np.pi / ecken + dreh + zufall.uniform(-0.15, 0.15, ecken); q = r * zufall.uniform(0.88, 1.10, ecken); mitte = np.array([0.5 + x, 0, 0.5 + z]); aussen = [mitte + [np.cos(a) * b, 0, np.sin(a) * b * platt] for a, b in zip(g, q)]; oben = [mitte + [np.cos(a) * b * 0.66, hoch * (1 + 0.16 * np.cos(a - 1.0)), np.sin(a) * b * 0.66 * platt] for a, b in zip(g, q)]
        for i in range(ecken): j = (i + 1) % ecken; u = (2 * i / ecken - 1, 2 * (i + 1) / ecken - 1); self.dreieck("steinseite", (aussen[i], u[0], 0), (aussen[j], u[1], 0), (oben[j], u[1], 1)); self.dreieck("steinseite", (aussen[i], u[0], 0), (oben[j], u[1], 1), (oben[i], u[0], 1))
        flach = lambda i: (oben[i], np.cos(g[i]) * 0.9, 0.5 + 0.45 * np.sin(g[i]))
        for i in range(1, ecken - 1): self.dreieck("stein", flach(0), flach(i), flach(i + 1))

    # Wildwuchs: Körper mit echten Flächen, die das Licht selbst zeichnet

    def facette(self, name, ecken, licht, breit, hoch=None, schub=0.0, auf=None):
        """Ebene Fläche als Fächer. Das Bild liegt unverzerrt auf ihr, breit: so viele Blöcke deckt das Feld. hoch: dann richtet sich v nach der Höhe über dem Boden (dunkler Fuß). auf: eigene Lage des Bilds."""
        n = np.asarray(licht, float); t = np.cross([0, 1, 0], n) if abs(n[1]) < 0.95 else np.array([1.0, 0, 0]); t = t / np.linalg.norm(t); b = np.cross(n, t); m = np.mean(ecken, 0)
        auf = auf or (lambda p: (p, (p - m) @ t / breit * 2 + schub, p[1] / hoch if hoch else 0.5 + (p - m) @ b / breit))
        for i in range(1, len(ecken) - 1): self.dreieck(name, auf(ecken[0]), auf(ecken[i]), auf(ecken[i + 1]), licht=licht)

    def findling(self, ebenen, kappe, ab, dicke, lappen, seed):
        """Findling: Ebenen (Richtung, Abstand) schlagen Stücke von einem Block ab. Über der schiefen Ebene ab = (x, z, Höhe) liegt eine Kappe aus Moos oder Schnee, ihr Rand hängt in runden Lappen herunter."""
        z = rng(seed); mitte = np.array([0.5, 0, 0.5]); ebenen = [(np.array(n, float) / np.linalg.norm(n), w) for n, w in ebenen] + [(np.array([0, -1.0, 0]), 0)]; schief = np.array([ab[0], 1, ab[1]])
        for i, (n, w) in enumerate(ebenen[:-1]):
            flaeche = schneiden(ebenen, i)
            if len(flaeche) < 3: continue
            self.facette("fels", [mitte + p for p in flaeche], n, 0.656, 0.9, z.uniform(-0.25, 0.25))
        dick = [(n, w + dicke) for n, w in ebenen[:-1]]; gipfel = max(p[1] for i in range(len(dick)) for p in schneiden(dick + ebenen[-1:], i))
        def haut(p):  # das Moos liegt wie ein Tuch über dem Stein, von oben nach außen abgewickelt: keine Naht zwischen den Flächen, und das Licht läuft weich darüber
            q = p - mitte; r = np.hypot(q[0], q[2]); s = (r + 0.9 * (gipfel - q[1])) / max(r, 1e-6) / 0.88; return p, q[0] * s, 0.5 + q[2] * s / 2, q * [1, 0.7, 1] + [0, 0.05, 0]
        for i, (n, w) in enumerate(dick):
            flaeche = schneiden(dick + [(-schief / np.linalg.norm(schief), -ab[2] / np.linalg.norm(schief))], i)
            if len(flaeche) < 3: continue
            self.facette(kappe, [mitte + p for p in flaeche], n * 0.7 + [0, 0.5, 0] if kappe == "moos" else n * 0.4 + [0, 0.9, 0], 0.80, None, z.uniform(-0.2, 0.2), haut if kappe == "moos" else None); runter = np.cross(n, np.cross(n, [0, 1.0, 0])); runter /= max(np.linalg.norm(runter), 1e-6)
            for a, b in zip(flaeche, np.roll(flaeche, -1, 0)):
                if max(abs(a @ schief - ab[2]), abs(b @ schief - ab[2])) > 1e-4: continue
                if kappe == "schnee":  # Schnee hängt als eine Decke in weiten Bögen, überall gleich weit vor dem Stein
                    def saum(p):
                        w = np.arctan2(p[2], p[0]); q = p - [0, lappen * (0.55 + 0.42 * np.sin(3 * w + seed) + 0.20 * np.sin(5 * w + 1)), 0]; tiefe = [q @ m - v for m, v in ebenen[:-1]]; k = int(np.argmax(tiefe)); q = q + ebenen[k][0] * (dicke * 1.6 - tiefe[k])
                        for m, v in ebenen[:-1]: t = q @ m - v; q = q + m * max(0.0, dicke * 1.6 * min(1.0, 1 + t / 0.12) - max(t, 0.0))  # auch um die Kante herum, sonst schaut dort der Stein heraus
                        return np.maximum(q, [-9, 0.004, -9])
                    stufen = max(1, round(np.linalg.norm(b - a) / 0.09)); oben = [a + (b - a) * k / stufen for k in range(stufen + 1)]
                    for c, d in zip(oben, oben[1:]): e, f = saum(c), saum(d); w = n * 0.5 + [0, 0.7, 0]; self.dreieck(kappe, (mitte + c, -0.4, 0.52), (mitte + d, 0.4, 0.52), (mitte + f, 0.4, 0.12), licht=w); self.dreieck(kappe, (mitte + c, -0.4, 0.52), (mitte + f, 0.4, 0.12), (mitte + e, -0.4, 0.12), licht=w)
                    continue
                if np.linalg.norm(b - a) < 0.03: continue
                n_lappen = max(1, round(np.linalg.norm(b - a) / lappen))
                for k in range(n_lappen):
                    c, d = a + (b - a) * (k - 0.12) / n_lappen, a + (b - a) * (k + 1.12) / n_lappen; tief = lappen * z.uniform(0.45, 1.15); m = (c + d) / 2; aus = n * 0.012
                    bogen = [c, c + (m - c) * 0.18 + runter * tief * 0.66 + aus, m + runter * tief + aus, d + (m - d) * 0.18 + runter * tief * 0.66 + aus, d]
                    ecken = [haut(mitte + np.maximum(p, [-9, 0.004, -9])) for p in bogen]
                    for q in range(1, 4): self.dreieck(kappe, ecken[0], ecken[q], ecken[q + 1], licht=n * 0.9 + [0, 0.25, 0])

    def wand(self, name, unten, oben, u, v, innen=False, licht=None):
        """Rundum geschlossene Wand zwischen zwei Ringen aus gleich vielen Punkten. Ohne licht schaut sie nach außen, mit innen nach innen."""
        n = len(unten)
        for i in range(n):
            j = (i + 1) % n; q = np.cross(unten[j] - unten[i], oben[i] - unten[i]); q = q if (q @ ((unten[i] + unten[j]) / 2 - [0.5, unten[i][1], 0.5]) > 0) != innen else -q; q = q if licht is None else licht; a, b = u * (2 * i / n - 1), u * (2 * (i + 1) / n - 1); falten = lambda w: np.abs((w + 1) % 4 - 2) - 1
            a, b = falten(a), falten(b); vo, vu = v(oben[i]), v(oben[j]); wu, wo = v(unten[i]), v(unten[j]); self.dreieck(name, (unten[i], a, wu), (unten[j], b, wo), (oben[j], b, vu), licht=q); self.dreieck(name, (unten[i], a, wu), (oben[j], b, vu), (oben[i], a, vo), licht=q)

    def blattzweig(self, ort, richtung, lang, breit, zahl, dreh, feld="blatt"):
        """Ein paar spitze Blätter aus einem Punkt, jedes entlang der Rippe leicht gefaltet. Alle zeigen dasselbe Licht wie der Ballen, auf dem sie sitzen."""
        d = np.asarray(richtung, float) / np.linalg.norm(richtung); a = np.cross(d, [0.3, 1, 0.1]); a /= np.linalg.norm(a); b = np.cross(d, a)
        for i in range(zahl):
            g = 2 * np.pi * i / zahl + dreh; quer = a * np.cos(g) + b * np.sin(g); w = d * 0.62 + quer * 0.95 + [0, 0.12, 0]; w /= np.linalg.norm(w); s = np.cross(w, d); s /= np.linalg.norm(s); spitze = ort + w * lang - [0, lang * 0.10, 0]; m = ort + w * lang * 0.44 - d * breit * 0.10
            self.dreieck(feld, (ort, 0, 0), (m - s * breit / 2, -1, 0.44), (spitze, 0, 1), licht=d + [0, 0.45, 0]); self.dreieck(feld, (ort, 0, 0), (spitze, 0, 1), (m + s * breit / 2, 1, 0.44), licht=d + [0, 0.45, 0])

    def ballen(self, name, mitte, r, ecken, dreh, seed):
        """Runder Laubballen aus drei Ringen, unten offen. Das Laub liegt unverzerrt auf jeder Fläche, das Licht läuft weich um den Ballen."""
        z = rng(seed); mitte, r = np.asarray(mitte, float), np.asarray(r, float); ringe = [[np.array([np.cos(g) * np.cos(hoch), np.sin(hoch), np.sin(g) * np.cos(hoch)]) * z.uniform(0.94, 1.06) for g in np.arange(ecken) * 2 * np.pi / ecken + dreh + k * np.pi / ecken] for k, hoch in enumerate((-0.80, 0.10, 0.85))]
        ort = lambda d: np.maximum(mitte + d * r, [-9, 0.0, -9]); flaeche = lambda *d: self.facette(name, [ort(q) for q in d], np.mean(d, 0) + [0, 0.30, 0], 0.906, 0.86, z.uniform(-0.35, 0.35))
        for unten, oben in zip(ringe, ringe[1:]):
            for i in range(ecken): j = (i + 1) % ecken; flaeche(unten[i], unten[j], oben[i]); flaeche(unten[j], oben[j], oben[i])
        flaeche(*ringe[-1])

    def schatten(self, r=0.435):
        """Weicher Schatten am Fuß: ein Vieleck knapp über dem Boden. Sein Platz im Bild liegt rechts daneben (u um 2,5), den malt der Shader."""
        rand = [np.array([np.cos(g), 0, np.sin(g)]) * r for g in np.arange(8) * np.pi / 4]
        for a, b in zip(rand, rand[1:] + rand[:1]):
            for q in ([0, 0, 0], b, a): self.punkte.insert(0, np.array([0.5, 0.012, 0.5]) + q); self.uv.insert(0, (2.5 + q[0] / r / 2, 0.5 + q[2] / r / 2)); self.licht.insert(0, np.array([0, 1.0, 0]))

    def einpassen(self, weit=0.435):
        """Um die Mitte schmaler ziehen, bis alles in die Zelle passt."""
        q = np.array(self.punkte); f = min(1.0, weit / np.hypot(q[:, 0] - 0.5, q[:, 2] - 0.5).max()); self.punkte = list((q - 0.5) * [f, 1, f] + 0.5)

    def schreiben(self, pfad, bild="plants.png"):
        P, T, N_ = np.array(self.punkte, "<f4"), np.array(self.uv, "<f4"), np.array(self.licht, "<f4"); alles, welche = np.unique(np.round(np.concatenate([P, T, N_], 1), 5), axis=0, return_inverse=True); P, T, N_ = (np.ascontiguousarray(alles[:, i:j], "<f4") for i, j in ((0, 3), (3, 5), (5, 8))); teile = [P.tobytes(), N_.tobytes(), T.tobytes(), welche.ravel().astype("<u2").tobytes()]; teile[3] += b"\0" * (-len(teile[3]) % 4)
        orte = np.cumsum([0] + [len(t) for t in teile]); sicht = [dict(buffer=0, byteOffset=int(o), byteLength=len(t), target=34962 if i < 3 else 34963) for i, (o, t) in enumerate(zip(orte, teile))]
        j = dict(asset=dict(version="2.0", generator="tools/malen/pflanzen.py"), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(name="plant", mesh=0)], meshes=[dict(name="plant", primitives=[dict(attributes=dict(POSITION=0, NORMAL=1, TEXCOORD_0=2), indices=3, material=0)])],
                 materials=[dict(name="plants", doubleSided=True, pbrMetallicRoughness=dict(baseColorTexture=dict(index=0), metallicFactor=0, roughnessFactor=1))], textures=[dict(source=0, sampler=0)], images=[dict(uri=bild)], samplers=[dict(magFilter=9729, minFilter=9987, wrapS=33071, wrapT=33071)],
                 accessors=[dict(bufferView=0, componentType=5126, count=len(P), type="VEC3", min=P.min(0).tolist(), max=P.max(0).tolist()), dict(bufferView=1, componentType=5126, count=len(P), type="VEC3"), dict(bufferView=2, componentType=5126, count=len(P), type="VEC2"), dict(bufferView=3, componentType=5123, count=len(welche.ravel()), type="SCALAR")], bufferViews=sicht, buffers=[dict(byteLength=int(orte[-1]))])
        text = json.dumps(j, separators=(",", ":")).encode(); text += b" " * (-len(text) % 4); daten = b"".join(teile)
        with open(pfad, "wb") as f: f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(daten)) + struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(daten), 0x004E4942) + daten)


def schneiden(ebenen, i):
    """Die Fläche des Körpers, die auf Ebene i liegt: ein großes Viereck, das alle anderen Ebenen beschneiden."""
    n, w = ebenen[i]; a = np.cross(n, [0.3, 1, 0.2]); a /= np.linalg.norm(a); b = np.cross(n, a); ecken = [n * w + a * x + b * y for x, y in ((-2, -2), (2, -2), (2, 2), (-2, 2))]
    for j, (m, v) in enumerate(ebenen):
        if j == i: continue
        neu = []
        for p, q in zip(ecken, ecken[1:] + ecken[:1]):
            dp, dq = p @ m - v, q @ m - v
            if dp <= 0: neu.append(p)
            if (dp < 0) != (dq < 0) and abs(dp - dq) > 1e-9: neu.append(p + (q - p) * dp / (dp - dq))
        ecken = neu
        if len(ecken) < 3: return []
    return [p for p, q in zip(ecken, ecken[1:] + ecken[:1]) if np.linalg.norm(p - q) > 1e-4]


def tall_grass(p):
    r = rng(3)
    for i, (hoch, weit) in enumerate(((0.62, 0.20), (0.47, 0.32), (0.56, 0.27), (0.36, 0.33), (0.65, 0.13), (0.43, 0.34), (0.52, 0.29))):
        g = i * 360 * 3 / 7 + r.uniform(-14, 14); q = r.uniform(0.02, 0.075); p.halm("gras2" if i % 3 == 2 else "gras", (np.cos(np.radians(g)) * q, np.sin(np.radians(g)) * q), g, hoch, weit, r.uniform(0.066, 0.088), (0.38, 0.74), (-0.8, 0.5, 0.9, -0.4, 0.3, 0.8, -0.6)[i], True)


def dry_grass(p):
    r = rng(8)
    for i, (hoch, weit) in enumerate(((0.58, 0.12), (0.40, 0.30), (0.50, 0.22), (0.33, 0.33), (0.60, 0.07), (0.44, 0.27), (0.30, 0.34), (0.54, 0.17), (0.37, 0.29))):
        g = i * 360 * 4 / 9 + r.uniform(-18, 18); q = r.uniform(0.01, 0.07); p.halm("duerr2" if i % 3 == 1 else "duerr", (np.cos(np.radians(g)) * q, np.sin(np.radians(g)) * q), g, hoch, weit, r.uniform(0.042, 0.054), (0, 0.55), r.uniform(-0.9, 0.9), knick=r.uniform(1.5, 3.2))


def flower_red(p):
    for (x, z), hoch, r, richtung, neigung, dreh in (((0.09, 0.05), 0.52, 0.135, 20, 16, 0.3), ((-0.12, 0.08), 0.41, 0.120, 150, 25, 0.8), ((0.00, -0.15), 0.33, 0.105, 265, 32, 0.1)):
        kopf = np.array([0.5 + x * 1.5, hoch, 0.5 + z * 1.5]); p.stiel("stiel", (0.5 + x * 0.35, 0, 0.5 + z * 0.35), kopf, 0.018); p.bluete("mohn", kopf, r, richtung, neigung, 0.66, 8, dreh, 0.07)
    p.halm("gras2", (0.03, -0.02), 320, 0.30, 0.26, 0.062, (0.38, 0.74), 0.2, True); p.halm("gras", (-0.04, 0.0), 95, 0.24, 0.28, 0.058, (0.38, 0.74), -0.3, True)


def flower_white(p):
    for (x, z), hoch, r, richtung, neigung, dreh in (((0.10, -0.04), 0.46, 0.115, 340, 34, 0.1), ((-0.10, 0.09), 0.37, 0.105, 135, 40, 0.5), ((-0.05, -0.14), 0.29, 0.095, 250, 42, 0.3)):
        kopf = np.array([0.5 + x * 1.5, hoch, 0.5 + z * 1.5]); p.stiel("stiel", (0.5 + x * 0.3, 0, 0.5 + z * 0.3), kopf, 0.017); p.bluete("margerite", kopf, r, richtung, neigung, 0.06, 8, dreh, 0.03)
    p.halm("gras", (0.02, 0.03), 50, 0.24, 0.27, 0.070, (0.38, 0.74), 0.2, True); p.halm("gras2", (-0.03, 0.0), 190, 0.20, 0.29, 0.066, (0.38, 0.74), -0.3, True)


def flower_blue(p):
    for g, hoch, weit, glocken in ((25, 0.66, 0.20, ((1.0, 25, 14), (0.70, -75, 34))), (205, 0.53, 0.22, ((1.0, 205, 14), (0.66, 115, 34)))):
        ort = p.halm("stiel", (np.cos(np.radians(g)) * 0.02, np.sin(np.radians(g)) * 0.02), g, hoch, weit, 0.020, (0, 0.62), knick=2.6)
        for t, richtung, neigung in glocken: p.glocke(ort(t), 0.066, 0.150, richtung, neigung)
    for g, hoch, weit in ((110, 0.24, 0.30), (290, 0.28, 0.27)): p.halm("gras2", (0, 0), g, hoch, weit, 0.070, (0, 0.5), 0.2)


def fern(p):
    r = rng(5)
    for i in range(5):
        w = np.radians(i * 72 + r.uniform(-9, 9)); hoch, weit = r.uniform(0.40, 0.50), r.uniform(0.33, 0.38); aus, quer = np.array([np.cos(w), 0, np.sin(w)]), np.array([-np.sin(w), 0, np.cos(w)]); ort = lambda t: np.array([0.5, 0, 0.5]) + aus * (0.02 + weit * t ** 1.25) + np.array([0, hoch * (1 - (1 - t / 0.72) ** 2), 0]); stufen = (0.10, 0.36, 0.60, 0.80, 1.0)
        for k, (a, b) in enumerate(zip(stufen, stufen[1:])):
            for seite in (-1, 1): vorn = ort(b) + (ort(b) - ort(a)) * (0.75, 0.80, 0.70, 0.35)[k] + quer * seite * (0.092, 0.122, 0.100, 0.045)[k] - [0, (0.045, 0.070, 0.055, 0.020)[k], 0]; p.dreieck("farn", (ort(a), -0.75 * seite, 0), (ort(b), 0.75 * seite, 0), (vorn, 0.35 * seite, 1))


def mushrooms(p):
    p.pilz(0.05, -0.04, 0.30, 0.150, 0.115, 6, (0.035, 0.015), 0.062, True); p.pilz(-0.17, 0.10, 0.19, 0.105, 0.075, 5, (-0.015, 0.01), 0.056); p.pilz(0.12, 0.21, 0.13, 0.080, 0.055, 5, (0.01, 0.01), 0.046)


def reeds(p):
    for i, (g, hoch, weit, q) in enumerate(((20, 0.90, 0.20, 0.05), (112, 0.78, 0.29, 0.07), (200, 0.86, 0.16, 0.06), (296, 0.70, 0.32, 0.06))): p.halm("schilf", (np.cos(np.radians(g)) * q, np.sin(np.radians(g)) * q), g, hoch, weit, 0.066, (0, 0.40, 0.76), (0.4, -0.5, 0.2, -0.3)[i], knick=2.8)
    for x, z, hoch, lehn in ((0.06, -0.05, 0.94, 0.05), (-0.08, 0.07, 0.80, -0.06)):
        fuss, spitze = np.array([0.5 + x, 0, 0.5 + z]), np.array([0.5 + x + lehn, hoch, 0.5 + z + lehn * 0.6]); achse = lambda t: fuss + (spitze - fuss) * t; p.stiel("schilf", fuss, spitze, 0.020, (0.1, 0.9)); ring = lambda t, r: [achse(t) + [np.cos(a) * r, 0, np.sin(a) * r] for a in np.arange(4) * np.pi / 2 + 0.4]; a, b = ring(0.72, 0.032), ring(0.90, 0.030)
        for i in range(4): j = (i + 1) % 4; u = ((-1, -0.5), (-0.5, 0.2), (0.2, 0.7), (0.7, 1))[i]; p.dreieck("kolben", (achse(0.69), 0, 0), (a[i], u[0], 0.15), (a[j], u[1], 0.15)); p.dreieck("kolben", (a[i], u[0], 0.15), (a[j], u[1], 0.15), (b[j], u[1], 0.88)); p.dreieck("kolben", (a[i], u[0], 0.15), (b[j], u[1], 0.88), (b[i], u[0], 0.88)); p.dreieck("kolben", (b[i], u[0], 0.88), (b[j], u[1], 0.88), (achse(0.93), 0, 1))


def pebbles(p):
    p.stein(0.06, -0.05, 0.200, 0.135, 6, 0.3, 0.78, 4); p.stein(-0.20, 0.13, 0.125, 0.085, 5, 1.1, 0.85, 9); p.stein(0.16, 0.22, 0.085, 0.050, 4, 0.5, 0.9, 12)


def kranz(seed, seiten, unten, schulter, oben):
    """Ebenen für einen Findling: steile Seiten, darüber Schultern, obendrauf ein schiefer Deckel."""
    z = rng(seed); e = []
    for i in range(seiten): g = 2 * np.pi * (i + z.uniform(-0.28, 0.28)) / seiten; e.append(((np.cos(g), z.uniform(0.02, 0.30), np.sin(g)), z.uniform(*unten)))
    for i in range(4): g = 2 * np.pi * (i + 0.5 + z.uniform(-0.3, 0.3)) / 4; e.append(((np.cos(g), z.uniform(0.75, 1.3), np.sin(g)), z.uniform(*schulter)))
    return e + [((z.uniform(-0.16, 0.16), 1, z.uniform(-0.16, 0.16)), oben)]


def mossy_rock(p): p.findling(kranz(21, 6, (0.31, 0.37), (0.43, 0.49), 0.50), "moos", (0.35, -0.15, 0.36), 0.018, 0.13, 4); p.einpassen(); p.schatten()


def snowy_rock(p): p.findling(kranz(34, 5, (0.30, 0.37), (0.40, 0.46), 0.46), "schnee", (-0.10, 0.12, 0.30), 0.034, 0.19, 7); p.einpassen(); p.schatten()


def rotten_stump(p):
    z = rng(17); n = 9; g = np.arange(n) * 2 * np.pi / n; punkt = lambda i, r, y: np.array([0.5 + np.cos(g[i]) * r, y, 0.5 + np.sin(g[i]) * r])
    wurzel = [punkt(i, 0.42 if i % 3 == 0 else 0.31, 0) for i in range(n)]; knie = [punkt(i, 0.315 if i % 3 == 0 else 0.285, 0.15) for i in range(n)]; bruch = [0.66, 0.50, 0.58, 0.40, 0.46, 0.33, 0.42, 0.36, 0.55]
    oben = [punkt(i, 0.27 + z.uniform(-0.012, 0.012), h) for i, h in enumerate(bruch)]; innen = [punkt(i, 0.185, h - 0.05) for i, h in enumerate(bruch)]; tief = [punkt(i, 0.16, 0.12) for i in range(n)]
    p.wand("rinde", wurzel, knie, 2.0, lambda q: q[1] / 0.70); p.wand("rinde", knie, oben, 2.0, lambda q: q[1] / 0.70)
    p.wand("bruch", oben, innen, 1.0, lambda q: 1.0 if np.hypot(q[0] - 0.5, q[2] - 0.5) > 0.22 else 0.84, licht=(0, 1, 0)); p.wand("bruch", innen, tief, 2.0, lambda q: 0.80 if q[1] > 0.14 else 0.0, True)
    for i in range(1, n - 1): p.dreieck("bruch", (tief[0], 0, 0), (tief[i], 0.5, 0.05), (tief[i + 1], -0.5, 0.05))
    for w, y, r in ((0.55, 0.30, 0.135), (0.95, 0.40, 0.105), (0.30, 0.43, 0.085), (3.50, 0.20, 0.120), (3.85, 0.29, 0.085)):  # Porlinge: halbe Teller am Stamm
        aus = np.array([np.cos(w), 0, np.sin(w)]); quer = np.array([-np.sin(w), 0, np.cos(w)]); fuss = np.array([0.5, y, 0.5]) + aus * 0.268; bogen = [fuss + quer * r * np.cos(a) * -1.05 + aus * r * np.sin(a) * 0.95 - [0, 0.012 * np.sin(a), 0] for a in np.linspace(0, np.pi, 6)]; hoch = fuss + aus * r * 0.10 + [0, r * 0.42, 0]; unten = fuss - [0, r * 0.30, 0]
        for i in range(5): p.dreieck("porling", (hoch, 0, 0), (bogen[i], i / 2.5 - 1, 1), (bogen[i + 1], (i + 1) / 2.5 - 1, 1), licht=np.array([0, 0.9, 0]) + aus * 0.35); p.dreieck("porling", (unten, 0, 0.95), (bogen[i], 0, 0.97), (bogen[i + 1], 0, 0.97), licht=aus * 0.6 - [0, 0.7, 0])
    p.schatten()


def bush(p):
    z = rng(12); ballen = (((0.45, 0.33, 0.52), (0.29, 0.33, 0.28)), ((0.68, 0.23, 0.40), (0.19, 0.22, 0.19)), ((0.62, 0.20, 0.70), (0.18, 0.18, 0.17)))
    for k, (m, r) in enumerate(ballen): p.ballen("busch", m, r, 6, k * 0.7, 40 + k)
    for k, (m, r) in enumerate(ballen):
        zahl = (15, 8, 8)[k]
        for i in range(zahl):
            hoch = np.arcsin(np.clip(0.97 - 1.25 * (i + 0.5) / zahl, -1, 1)); w = i * 2.39996 + k; d = np.array([np.cos(w) * np.cos(hoch), np.sin(hoch), np.sin(w) * np.cos(hoch)]); ort = np.array(m) + d * np.array(r) * 0.93
            if any(np.sum(((ort - np.array(m2)) / np.array(r2)) ** 2) < 0.9 for j, (m2, r2) in enumerate(ballen) if j != k): continue
            p.blattzweig(ort, d, z.uniform(0.12, 0.16), 0.088, 3, z.uniform(0, 6))
    p.einpassen(); p.schatten()


def dry_bush(p):
    z = rng(29)
    for i in range(9):
        w = i * 360 * 4 / 9 + z.uniform(-14, 14); hoch, weit = z.uniform(0.34, 0.60), z.uniform(0.20, 0.36); ort = p.halm("zweig", (np.cos(np.radians(w)) * 0.03, np.sin(np.radians(w)) * 0.03), w, hoch, weit, 0.046, (0, 0.5), z.uniform(-0.9, 0.9), knick=1.5)
        enden = [(ort(0.80), ort(1.0) - ort(0.80), 0.86)]
        for t, seite in ((0.42, 50), (0.66, -46)):
            a = ort(t); g = np.radians(w + seite + z.uniform(-12, 12)); lang = 0.23 * (1.15 - t * 0.6); b = a + np.array([np.cos(g) * lang * 0.75, lang * 0.80, np.sin(g) * lang * 0.75]); q = np.cross(b - a, [0.2, 0.3, 0.9]); q = q / np.linalg.norm(q) * 0.014; p.dreieck("zweig", (a - q, -1, 0.35), (a + q, 1, 0.35), (b, 0, 0.95)); enden += [(a, b - a, 0.45), (a, b - a, 0.80)]
        for a, d, f in enden:  # jedes Blatt sitzt mit seinem Fuß am Zweig, dort, wo man ihn noch sieht, und zeigt mit ihm nach außen
            d = d / np.linalg.norm(d) * max(np.linalg.norm(d), 0.05); q = np.cross(d, z.normal(size=3)); q /= np.linalg.norm(q); r = d / np.linalg.norm(d) + q * (0.35 if f > 0.6 else 0.9); r /= np.linalg.norm(r); fuss = a + d * f; spitze = fuss + r * 0.115; m = fuss + r * 0.050; s = np.cross(r, q); s = s / np.linalg.norm(s) * 0.021; name = "schilf" if f > 0.6 else "duerr2"
            p.dreieck(name, (fuss, 0, 0.1), (m - s, -1, 0.5), (spitze, 0, 1), licht=r + [0, 0.8, 0]); p.dreieck(name, (fuss, 0, 0.1), (spitze, 0, 1), (m + s, 1, 0.5), licht=r + [0, 0.8, 0])
    p.einpassen(); p.schatten(0.30)


def krone(name):
    """Je Seite des Laub-Blocks eine Fläche mit einem Blattballen, genau in der Ebene dieser Seite: So lässt das Gelände sie mit der Seite weg, wenn dort ein Block steht. Der Shader dreht, hebt und kippt sie."""
    p = Pflanze(); verschneit = name == "snowy_needles"
    for achse in range(3):
        for k in (0, 1):
            x, y, b, h = FELDER[name if not verschneit or achse != 1 else ("needles", "snowy_top")[k]]; quer, hoch = ((2, 1), (0, 2), (0, 1))[achse]; ecken = []
            for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                q = np.full(3, float(k)); q[quer], q[hoch] = 0.5 + u * HALB, 0.5 + v * HALB; ecken.append((q, ((x + b / 2 + u * 122) / BREIT + (8 if verschneit and achse != 1 else 4), (y + h / 2 - v * 122) / HOCH)))  # + 4: daran erkennt der Shader sie, + 8: Schnee bleibt oben. 122 statt 128: Am Rand mischt sich sonst das Nachbarfeld ein
            for i in (0, 1, 2, 0, 2, 3): p.punkte.append(ecken[i][0]); p.uv.append(ecken[i][1]); p.licht.append([0, 1, 0])
    return p


PFLANZEN = {"tall_grass": (tall_grass, 28), "flower_red": (flower_red, 44), "flower_blue": (flower_blue, 40), "flower_white": (flower_white, 44), "fern": (fern, 40), "mushrooms": (mushrooms, 40), "dry_grass": (dry_grass, 28), "reeds": (reeds, 60), "pebbles": (pebbles, 40),
            "bush": (bush, 260), "mossy_rock": (mossy_rock, 130), "rotten_stump": (rotten_stump, 160), "dry_bush": (dry_bush, 170), "snowy_rock": (snowy_rock, 130)}  # höchstens so viele Dreiecke

if __name__ == "__main__":
    ziel = sys.argv[1] if len(sys.argv) > 1 else ZIEL; blatt().save(os.path.join(ziel, "plants.png"), optimize=True)
    for name, (bauen, most) in PFLANZEN.items():
        p = Pflanze(); bauen(p); q = np.array(p.punkte); weit = np.hypot(q[:, 0] - 0.5, q[:, 2] - 0.5).max(); zahl = len(q) // 3; print(f"{name:12} {zahl:3} Dreiecke, Umkreis {weit:.3f}, Höhe {q[:, 1].min():.3f} bis {q[:, 1].max():.3f}")
        assert zahl <= most and weit <= 0.44 and q[:, 1].min() >= 0 and q[:, 1].max() <= 0.95, f"{name} passt nicht in seine Zelle"
        p.schreiben(os.path.join(ziel, name + ".glb"))
    for name in list(LAUB)[:5]: krone(name).schreiben(os.path.join(ziel, name + "_twigs.glb"))
