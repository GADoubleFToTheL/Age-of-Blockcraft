"""Malt das gemeinsame Blatt für alle Häuser: assets/buildings/haeuser.png (Farbe) und haeuser_n.png (Relief), je 2240 x 2240, 256 Bildpunkte je Block.

hausblatt.py [ordner/] [feld …] (ohne Ordner: assets/buildings/, mit Feldnamen werden nur diese neu gemalt). Farben und Regeln: STIL.md.
Jedes Feld ist ein Streifen oder eine Zelle. Streifen laufen links und rechts um, die Maserung liegt waagerecht (Hölzer) oder fällt nach unten (Stroh, Schindeln).
"""
import os, sys
import numpy as np
from PIL import Image
from malkasten import N, SUN, Sheet, cover, dab, from_oklab, levels, lump, oklab, polygon, rgb, spindle, step, tone, turned

BLATT, PUNKTE = 2240, 256
RAND = 12  # so viele Bildpunkte malt jedes Feld über seine Kante hinaus: Die Karte zeigt das Blatt bis zu 16-mal verkleinert, sonst mischt sich dort das Nachbarfeld ein und zeichnet einen hellen Strich in jede Naht
FELDER = {}  # Name -> (x, y, Breite, Höhe, Bildpunkte je Block)
art = lambda name: name.rstrip("0123456789")


def _anordnen():
    def spalte(x, zeilen):
        y, vor = 0, None
        for hoehe, *felder in zeilen:
            a, y = x, y + (8 if art(felder[0][0]) == vor else 2 * RAND if vor else RAND); vor = art(felder[0][0])  # gleiches Holz neben gleichem Holz stört nicht
            for i, (name, breit, *px) in enumerate(felder): a += 2 * RAND * (i > 0 and art(name) != art(felder[i - 1][0])); FELDER[name] = (a, y, breit, hoehe, px[0] if px else PUNKTE); a += breit
            y += hoehe; assert a + RAND <= BLATT and y + RAND <= BLATT, (felder, a, y)
    zellen = lambda name, breiten, ab=0: [(f"{name}{i + ab}", b) for i, b in enumerate(breiten)]
    spalte(RAND, [(128, ("rinde", 1024)), (96, ("stange", 1024)), *[(64, (f"balken{i}", 1024)) for i in range(4)], *[(64, (f"brett{i}", 1024)) for i in range(5)], (128, *zellen("hirn", [128] * 8)),
               (288, ("stroh", 1024)), (64, ("strohkante", 1024)), (160, *zellen("schindel", (96, 72, 88, 80, 104, 76, 92, 84, 100, 70, 86, 76))), (160, *zellen("schindel", (80, 98, 74, 90, 82, 106, 72, 88, 94, 78, 84, 78), 12)),
               (128, *zellen("schiefer", (92, 80, 100, 76, 88, 84, 96, 72, 90, 82, 86, 78))), (128, *zellen("schiefer", (78, 94, 84, 100, 74, 90, 80, 96, 86, 76, 88, 78), 12)), (36, ("ziegel", 1024))])
    spalte(1024 + 3 * RAND, [(256, ("bruchstein", 1024)), (128, *zellen("stein", (208, 176, 160, 128, 144, 112, 96))), (192, ("fels", 512), ("lehm", 512)), (288, ("haut", 1024, 160)), (256, ("banner", 512), ("tuch", 512)), (128, ("leinen", 384), ("korb", 384), ("wasser", 256)),
                  (64, ("bronze", 512), ("eisen", 512)), (40, ("seil", 1024)), (128, ("kohle", 384), ("glut", 384), ("kristall", 256)), (128, ("frucht", 128), ("kiste", 128), ("korn", 128), ("gluteisen", 256), ("esse", 256, 200), ("buch", 128)), (256, ("stapel", 512), ("putz", 512)), (84, ("leder", 512), ("fell", 512))])


_anordnen()
FELDER["bretter"] = (*FELDER["brett0"][:3], FELDER["brett4"][1] + 64 - FELDER["brett0"][1], PUNKTE)  # alle fünf Bretter als Wand, die Lücken dazwischen sind Fugen

# Grundfarben (OKLab). Schatten kühler und satter, Licht wärmer: S(farbe, stufe)
ink = lambda text: oklab(rgb(text))
RINDE, STANGE, BALKEN, HIRN = ink("#7a5a45"), ink("#bd9466"), ink("#9c724c"), ink("#cfa06a")
BRETTER = [ink(c) for c in ("#b88d60", "#a97f58", "#bd9468", "#ad8156", "#b38a63")]
HALM = [ink(c) for c in ("#8d6430", "#ad813d", "#c89f4d", "#dcb964", "#efd793")]
SCHINDEL = [ink(c) for c in ("#8f5f3f", "#9a6a47", "#855a40", "#a2744e", "#8c6750", "#94603a")]
SCHIEFER = [ink(c) for c in ("#4d5668", "#566075", "#454d5f", "#5f6a7e", "#4f5b66", "#525470")]
STEIN = [ink(c) for c in ("#8b847f", "#969088", "#a09a90", "#827c7b", "#958a7e", "#8a8a8c")]
FUGE, LEHM, PUTZ, TUCH, LEINEN, WEIDE = ink("#4b4249"), ink("#c0906a"), ink("#dcc297"), ink("#ebe8e2"), ink("#d6c39a"), ink("#b78a4e")
BRONZE, EISEN, SEIL, KOHLE = ink("#bd8636"), ink("#667081"), ink("#c4a468"), ink("#3a3336")
HAUT, OCKER, LEDER, FELL, ZIEGEL, KRISTALL = ink("#3b3f6b"), ink("#dba648"), ink("#8f5f3f"), ink("#b39a78"), ink("#a9603f"), ink("#1f6f9e")


def S(farbe, stufe):
    """Stufe der Farbtreppe: -1 = Schatten (kühler, satter), +1 = Licht (wärmer), dazwischen und darüber hinaus frei."""
    k = np.asarray(stufe, float)[..., None] if np.ndim(stufe) else stufe
    return farbe + k * np.array([0.045, 0, 0.0035]) + np.minimum(k, 0) * np.array([0, -0.0015, 0.010]) * 0.6


def rauschen(h, w, zellen_x, zellen_y, seed, oktaven=2):
    """Weiches Rauschen 0..1 in beliebiger Größe, läuft in beide Richtungen um."""
    out = np.zeros((h, w)); amp = 1.0; summe = 0.0
    for o in range(oktaven):
        cx, cy = max(1, int(zellen_x * 2 ** o)), max(1, int(zellen_y * 2 ** o)); g = np.random.default_rng([seed, o]).random((cy, cx)) * 2 * np.pi; gx, gy = np.cos(g), np.sin(g)
        x, y = np.arange(w)[None, :] * cx / w, np.arange(h)[:, None] * cy / h; x0, y0 = x.astype(int), y.astype(int); fx, fy = x - x0, y - y0; ux, uy = fx ** 3 * (fx * (fx * 6 - 15) + 10), fy ** 3 * (fy * (fy * 6 - 15) + 10)
        e = lambda ix, iy: gx[(y0 + iy) % cy, (x0 + ix) % cx] * (fx - ix) + gy[(y0 + iy) % cy, (x0 + ix) % cx] * (fy - iy)
        out += amp * ((e(0, 0) * (1 - ux) + e(1, 0) * ux) * (1 - uy) + (e(0, 1) * (1 - ux) + e(1, 1) * ux) * uy); summe += amp; amp *= 0.5
    return np.clip(0.5 + out / summe * 0.75, 0, 1)


class Bahn(Sheet):
    """Zeichenblatt in der Größe eines Feldes, doppelt so fein. Koordinaten in Blöcken von oben links. um: läuft (waagerecht, senkrecht) um."""

    def __init__(self, name, grund, seed, wobble=0.003, um=(True, False)):
        x, y, w, h, px = FELDER[name]; self.W, self.H, self.um, self.k = w * 2, h * 2, um, px / PUNKTE; self.b, self.h = w * 2 / N, h * 2 / N; f = (self.H, self.W); c = max(1, round(self.b * 7)), max(1, round(self.h * 7))
        self.lab = np.broadcast_to(grund, (*f, 3)).copy(); self.height = np.full(f, 0.5); self.mark = np.zeros(f); self.rough = np.ones(f); self.rank = np.full(f, -9.0); self.name = name
        self.wx, self.wy = ((rauschen(*f, *c, seed * 10 + i) - 0.5) * 4 * wobble for i in (1, 2)); self.pen = levels(rauschen(*f, round(self.b * 9), max(1, round(self.h * 9)), seed * 10 + 3), 0.25, 0.75); self.r = np.random.default_rng(seed); self.seed = seed * 100
        self.X, self.Y = np.arange(self.W)[None, :] / N, np.arange(self.H)[:, None] / N

    def window(self, x, y, rx, ry=None):
        ry = ry or rx; ix, iy = np.arange(int((x - rx) * N) - 2, int((x + rx) * N) + 3), np.arange(int((y - ry) * N) - 2, int((y + ry) * N) + 3)
        ix = ix[:self.W] if self.um[0] else ix[(ix >= 0) & (ix < self.W)]; iy = iy[:self.H] if self.um[1] else iy[(iy >= 0) & (iy < self.H)]; at = np.ix_(iy % self.H, ix % self.W)
        return at, ix[None, :] / N - x + self.wx[at], iy[:, None] / N - y + self.wy[at]

    def fleck(self, cx, cy, i, oktaven=2): return rauschen(self.H, self.W, max(1, round(cx * self.b)), max(1, round(cy * self.h)), self.seed + i, oktaven)

    def ton(self, maske, um, bei=np.s_[:, :]):
        """Farbe unter der Maske um einen OKLab-Schritt verschieben."""
        self.lab[bei] += maske[..., None] * np.asarray(um, float)

    def strich(self, x, y, lang, dick, winkel, farbe, deck=1.0, bend=0.0, belly=0.5, root=0.1, tip=2.0, hoch=None):
        """Ein Pinselstrich, der an beiden Enden dünn ausläuft, Mitte bei (x, y)."""
        c, s = abs(np.cos(np.radians(winkel))), abs(np.sin(np.radians(winkel))); q = dick + abs(bend) * lang + 0.01; at, a, b = self.window(x, y, lang / 2 * c + q * s + 0.01, lang / 2 * s + q * c + 0.01)
        if a.size == 0 or b.size == 0: return
        d = turned(spindle(lang, dick, bend=bend, belly=belly, root=root, tip=tip), winkel, -lang / 2 * np.cos(np.radians(winkel)), lang / 2 * np.sin(np.radians(winkel)))(a, b); self.lay(at, cover(d) * deck, farbe, height=hoch)

    def riss(self, x, y, lang, dick, winkel, farbe, licht, bend=0.0, **art):
        """Riss im Material: dunkle Kerbe, unten eine helle Lippe, oben ein weicher Schatten."""
        self.strich(x - 0.002, y - 0.004, lang * 1.05, dick * 1.7, winkel, S(farbe, -1.0), 0.35, bend, **art); self.strich(x + 0.003, y + dick * 0.50 + 0.002, lang * 0.92, dick * 0.9, winkel, licht, 0.8, bend, **art); self.strich(x, y, lang, dick, winkel, farbe + np.array([-0.21, 0.012, -0.012]), 1.0, bend, hoch=0.15, **art)


# --- Hölzer: Die Maserung läuft waagerecht ------------------------------------------------------------------------------

def maserung(b, farbe, dichte, kraft, aeste=()):
    """Zungen in drei Tönen und fließende Linien, die um die Äste herumlaufen."""
    f = b.fleck(1.3, 9, 1); b.lab[:] = farbe; b.lay(np.s_[:, :], step(f, 0.60, 0.63) * 0.8 * kraft, S(farbe, 0.75)); b.lay(np.s_[:, :], (1 - step(f, 0.34, 0.37)) * 0.8 * kraft, S(farbe, -0.7))
    weg = b.Y + (b.fleck(1.0, 2, 2) - 0.5) * 0.10 + (b.fleck(3, 3, 3) - 0.5) * 0.02
    for x, y, q in aeste:
        dx = (b.X - x + b.b / 2) % b.b - b.b / 2; dy = b.Y - y; nah = np.exp(-(dx / (q * 2.6)) ** 2 - (dy / (q * 1.6)) ** 2); weg = weg + np.sign(dy) * nah * q * 0.75 * (1 - np.exp(-(dy / q * 2) ** 2))
    p = weg * dichte + (b.fleck(0.7, 1, 4) - 0.5) * 1.2; nr = np.floor(p).astype(int); lage = np.abs(p - nr - 0.5); eigen = np.random.default_rng(b.seed + 7).random(400)[nr % 400]; bruch = b.fleck(2.2, 14, 5)
    dick = (0.045 + 0.13 * eigen ** 2) * (0.35 + 0.9 * b.pen); an = step(bruch + 0.25 * (eigen - 0.5), 0.40, 0.52); b.lay(np.s_[:, :], cover((lage - dick) / dichte) * an * (0.45 + 0.4 * eigen) * kraft, S(farbe, -1.7) + [0, 0.004, 0])
    hell = np.abs(p - nr - 0.5 - dick - 0.10); b.lay(np.s_[:, :], cover((hell - 0.05 * b.pen) / dichte) * step(bruch, 0.55, 0.62) * 0.55 * kraft, S(farbe, 1.3))
    for x, y, q in aeste:
        at, u, v = b.window(x, y, q * 1.7, q * 1.2); d = lump(q * 1.15, q * 0.8, int(x * 977 + y * 131), 0.10)(u, v); b.lay(at, cover(d - 0.006, 2) * 0.8, S(farbe, -2.2)); b.lay(at, cover(d), S(farbe, -1.0) + [0, 0.008, 0], height=0.42); b.lay(at, cover(np.abs(d + q * 0.30) - 0.0035), S(farbe, -2.4)); b.lay(at, cover(d + q * 0.58), S(farbe, -2.6) + [0, 0.01, 0], height=0.35); b.lay(at, cover(np.abs(d + 0.004) - 0.003) * step(-u - v, 0, 0.01), S(farbe, 1.0))


def aeste_streuen(r, zahl, breit, y0, y1, q=(0.022, 0.040)): return [((i + 0.2 + 0.6 * r.random()) * breit / zahl, r.uniform(y0, y1), r.uniform(*q)) for i in range(zahl)]


def kanten(b, farbe, oben=0.022, unten=0.03, hell=1.5, dunkel=-1.7, kerben=9):
    """Abgestoßene Kanten eines Balkens oder Bretts: oben ein heller, gebrochener Streifen, unten Schatten."""
    w = (b.fleck(6, 1, 11) - 0.5) * 0.012; b.lay(np.s_[:, :], cover(b.Y - oben - w, 2), S(farbe, hell), height=0.42); b.lay(np.s_[:, :], cover(b.h - unten - b.Y + w, 3) * 0.75, S(farbe, dunkel), height=0.40)
    for _ in range(int(kerben * b.b / 4)):
        x, q = b.r.random() * b.b, b.r.uniform(0.02, 0.05); at, u, v = b.window(x, oben, q * 1.6, q); d = polygon([(-q, -q), (q * 0.9, -q), (q * 0.5, 0.004), (0, q * 0.42), (-q * 0.6, 0.006)], 0.002)(u, v); b.lay(at, cover(d), S(farbe, 0.9)); b.lay(at, cover(np.abs(d) - 0.0022) * step(v, 0, 0.004), S(farbe, -1.4))


def rinde(name):
    b = Bahn(name, RINDE, 21, 0.005); f = b.fleck(1.6, 9, 1); b.lay(np.s_[:, :], step(f, 0.59, 0.62), S(RINDE, 0.7)); b.lay(np.s_[:, :], 1 - step(f, 0.35, 0.38), S(RINDE, -0.75)); r = b.r
    for i in range(74):  # lange Risse, versetzt in Reihen
        y = (i * 0.618 % 1) * b.h; x = r.random() * b.b; L = r.uniform(0.16, 0.62); W = 0.010 + 0.030 * L * r.uniform(0.6, 1.2); g = r.normal() * 3; q = r.normal() * 0.03
        b.strich(x, y - W * 0.55, L * 1.02, W * 1.5, g, S(RINDE, -1.4), 0.7, q); b.strich(x, y + W * 0.62, L * 0.95, W * 0.95, g, S(RINDE, 1.5), 0.95, q); b.strich(x, y, L, W, g, RINDE + [-0.17, 0.016, 0.004], 1, q, hoch=0.1)
    for i in range(110): b.strich(r.random() * b.b, r.random() * b.h, r.uniform(0.05, 0.16), 0.007, r.normal() * 5, S(RINDE, -1.3) if r.random() < 0.55 else S(RINDE, 1.5), 0.8)
    for x, y, q in aeste_streuen(r, 4, b.b, 0.08, 0.38, (0.035, 0.05)): at, u, v = b.window(x, y, q * 1.6); d = lump(q * 1.2, q * 0.8, int(x * 991), 0.12)(u, v); b.lay(at, cover(d - 0.008), S(RINDE, 1.2)); b.lay(at, cover(d), S(RINDE, -1.6)); b.lay(at, cover(d + q * 0.35), S(RINDE, 0.2)); b.lay(at, cover(d + q * 0.6), RINDE + [-0.16, 0.014, 0], height=0.3)
    return b


def stange(name):
    b = Bahn(name, STANGE, 22); a = aeste_streuen(b.r, 7, b.b, 0.05, 0.30, (0.018, 0.028)); maserung(b, STANGE, 13, 0.65, a)
    for i in range(16): b.riss(b.r.random() * b.b, b.r.uniform(0.04, b.h - 0.04), b.r.uniform(0.15, 0.5), 0.011, b.r.normal() * 1.5, STANGE, S(STANGE, 1.6))
    for i in range(6): x = b.r.random() * b.b; at, u, v = b.window(x, b.h * 0.4, 0.14, b.h); d = polygon([(-0.10, -0.08), (0.08, -0.05), (0.11, 0.06), (-0.07, 0.07)], 0.02)(u, v); b.ton(np.clip(-d / 0.05, 0, 1), (-0.026, 0.001, -0.004), at)  # Messerspuren
    return b


def balken(name):
    i = int(name[-1]); farbe = tone(BALKEN, (0, -0.02, 0.018, -0.008)[i], 1, (0, -4, 3, 2)[i]); b = Bahn(name, farbe, 30 + i); r = b.r; a = aeste_streuen(r, (3, 2, 4, 3)[i], b.b, 0.07, 0.18, (0.020, 0.034)); maserung(b, farbe, 15, 0.8, a)
    x = r.random() * 0.25
    while x < b.b - 0.12:  # Schläge mit dem Beil: wenige flache Mulden in Gruppen, jede reicht nur ein Stück weit über den Balken
        w = r.uniform(0.06, 0.11); y = b.h * r.choice([0.26, 0.74]) + r.normal() * 0.01; L = b.h * r.uniform(0.28, 0.44); at, u, v = b.window(x, y, w + 0.08, L + 0.01); ende = step(L - np.abs(v), 0, L * 0.8)
        bogen = u - 0.045 * np.cos(v / L * 1.3) * r.choice([-1, 1]) - v * r.normal() * 0.35; d = np.abs(bogen) - w / 2; rand = np.abs(bogen - w / 2); b.ton(cover(d, 3) * ende, np.array([-0.020, 0.001, -0.004]) * r.choice([-1, 1, 1]), at)
        b.ton(cover(rand - 0.0036 * ende * (0.4 + b.pen[at])) * step(ende, 0.05, 0.4), (0.034, 0, 0.006), at); b.ton(cover(np.abs(bogen - w / 2 + 0.008) - 0.005 * ende * (0.3 + b.pen[at])) * step(ende, 0.05, 0.4), (-0.038, 0.002, -0.007), at); b.height[at] -= cover(d, 6) * ende * 0.10 * (0.5 + u / w)
        x += r.choice([0.12, 0.30, 0.66], p=[0.4, 0.3, 0.3]) * r.uniform(0.8, 1.25)
    for k in range(5): b.riss((k + r.random()) * b.b / 5, r.uniform(0.07, b.h - 0.07), r.uniform(0.35, 0.85), r.uniform(0.013, 0.022), r.normal() * 1.2, farbe, S(farbe, 1.5), r.normal() * 0.02)
    kanten(b, farbe); return b


def brett(name):
    i = int(name[-1]); farbe = BRETTER[i]; b = Bahn(name, farbe, 40 + i, 0.0025); r = b.r; maserung(b, farbe, (12, 14, 11, 13, 12)[i], 0.85, aeste_streuen(r, (3, 2, 2, 4, 2)[i], b.b, 0.07, 0.18, (0.018, 0.034)))
    for k in range((2, 3, 1, 2, 3)[i]): b.riss((k + r.random()) * b.b / 3, r.uniform(0.06, b.h - 0.06), r.uniform(0.3, 0.7), r.uniform(0.010, 0.017), r.normal(), farbe, S(farbe, 1.5))
    kanten(b, farbe, 0.013, 0.018, 1.4, -2.2, 6); return b


def hirn(name):
    """Schnittfläche. 0 bis 3 rund mit Rindenrand, 4 bis 7 Balkenende ohne Rand."""
    i = int(name[-1]); farbe = tone(HIRN, (0, -0.03, 0.015, -0.015, -0.01, -0.035, -0.05, 0)[i], 1, (0, -5, 3, 0, 0, -4, -6, 2)[i]); b = Bahn(name, farbe, 50 + i, 0.004, (False, False)); r = b.r; cx, cy = 0.25 + r.normal(size=2) * (0.012 if i < 4 else 0.035); u, v = b.X - cx + b.wx, b.Y - cy + b.wy; w = np.arctan2(v, u)
    q = np.hypot(u, v) * (1 + sum(r.normal() * 0.05 * np.cos(k * w + r.random() * 6.28) for k in (2, 3, 4))) ; rand = np.hypot(b.X - 0.25, b.Y - 0.25); b.lay(np.s_[:, :], cover(q - 0.125), S(farbe, -0.5)); b.lay(np.s_[:, :], cover(q - 0.06), S(farbe, -1.0) + [0, 0.004, 0])
    for k, e in enumerate(np.cumsum(r.uniform(0.020, 0.034, 9)) + 0.004):
        an = step(np.sin(w * r.integers(1, 3) + r.random() * 6.28) + 0.6 * np.sin(w * 3 + r.random() * 6.28), -0.7, -0.2); b.lay(np.s_[:, :], cover(np.abs(q - e) - 0.0025 - 0.0045 * b.pen * (k % 3 == 1)) * an * 0.9, S(farbe, -1.9 if k % 3 == 1 else -1.2) + [0, 0.006, 0]); b.lay(np.s_[:, :], cover(np.abs(q - e - 0.008) - 0.003) * (1 - an) * 0.8, S(farbe, 1.1))
    b.lay(np.s_[:, :], cover(q - 0.010), S(farbe, -2.6) + [0, 0.012, 0])
    for k in range(4): g = 90 * k + r.uniform(-25, 25); L = r.uniform(0.09, 0.16); m = r.uniform(0.05, 0.07) + L / 2; b.strich(cx + np.cos(np.radians(g)) * m, cy - np.sin(np.radians(g)) * m, L, 0.014, g + 180, S(farbe, -3.6) + [0, 0.016, 0.004], 1, r.normal() * 0.05, belly=0.25, root=0.3, hoch=0.2)
    if i < 4:
        d = 0.204 + 0.006 * np.sin(5 * w + i) + 0.004 * np.sin(11 * w) - rand; b.lay(np.s_[:, :], cover(d - 0.010), S(farbe, 1.2)); b.lay(np.s_[:, :], cover(d), RINDE + [-0.17, 0.016, 0.004], height=0.3); b.lay(np.s_[:, :], cover(d + 0.008), S(RINDE, 0.3), height=0.6); b.lay(np.s_[:, :], cover(d + 0.020), S(RINDE, -0.8))
    else: b.ton(np.clip(rand - 0.13, 0, 1) * 1.0, (-0.45, 0.01, -0.05))
    return b


def stapel(name):
    """Brennholz von vorn: runde und gespaltene Scheite, dazwischen Dunkel."""
    b = Bahn(name, ink("#4a352c"), 58, 0.004, (True, False)); r = b.r; platz = [((i + 0.5 * (j % 2) + 0.25 + r.normal() * 0.06) * b.b / 11, 0.085 + j * 0.150 + r.normal() * 0.008, r.uniform(0.076, 0.092)) for j in range(7) for i in range(11)]
    for q0 in (0.050, 0.036, 0.026, 0.018):
        for _ in range(1200):
            x, y, q = r.random() * b.b, r.uniform(q0 * 0.8, b.h - q0 * 0.8), q0 * r.uniform(0.92, 1.08)
            if all(np.hypot(min(abs(x - a), b.b - abs(x - a)), y - c) > q + p * 0.93 for a, c, p in platz): platz.append((x, y, q))
    for x, y, q in platz:
        c = tone(HIRN, r.normal() * 0.022 - 0.02, 1, r.normal() * 5); at, u, v = b.window(x, y, q * 1.35); halb = q > 0.06 and r.random() < 0.25; g = r.random() * 6.28; w = np.arctan2(v, u); kreis = np.hypot(u, v) - q * (0.93 + 0.03 * np.sin(3 * w + g) + 0.02 * np.sin(7 * w)); s = u * np.cos(g) + v * np.sin(g) - q * 0.18; d = np.maximum(kreis, s) if halb else kreis
        b.lay(at, cover(d - 0.006, 4) * 0.6, ink("#2c1f1f")); b.lay(at, cover(d), RINDE + [-0.10, 0.012, 0.002], height=0.55); b.lay(at, cover(kreis + 0.012), c, height=0.75) if not halb else b.lay(at, cover(np.maximum(kreis + 0.012, s + 0.004)), c, height=0.75); innen = np.maximum(kreis + 0.016, s + 0.006) if halb else kreis + 0.016; rad = np.hypot(u + (np.cos(g) * q * 0.2 if halb else 0), v + (np.sin(g) * q * 0.2 if halb else 0))
        for k, e in enumerate(np.arange(0.22, 1.0, 0.24) * q): b.lay(at, cover(np.abs(rad - e) - 0.0024 - 0.002 * (k % 2)) * cover(innen) * step(np.sin(w * 2 + g * k) + 0.6, -0.2, 0.3) * 0.85, S(c, -1.8 if k % 2 else -1.2) + [0, 0.006, 0])
        b.lay(at, cover(rad - q * 0.07) * cover(innen), S(c, -2.6)); L = q * r.uniform(0.6, 0.9); g2 = r.uniform(0, 360); f = turned(spindle(L, 0.011, belly=0.2, root=0.3), g2)(u, v); b.lay(at, cover(f) * cover(innen), S(c, -3.6) + [0, 0.014, 0.004]); b.ton(cover(np.abs(innen + 0.004) - 0.005) * np.clip(-(u * 0.62 + v * 0.78) / q, 0, 1), (0.06, 0, 0.008), at); b.ton(cover(innen) * step((u * 0.62 + v * 0.78) / q, 0.25, 0.9), (-0.050, 0.002, -0.010), at)
    return b


# --- Dächer: Alles fällt nach unten --------------------------------------------------------------------------------------

def stroh(name):
    """Dicke Strohbüschel in fünf Reihen, unten hell und lang, oben im Schatten der nächsten Lage."""
    b = Bahn(name, S(HALM[0], -0.8), 60, 0.004); r = b.r; reihen = 5
    for i in range(reihen):
        t = i / (reihen - 1); y0 = b.h * (0.99 - 0.80 * t); x = r.random() * 0.1  # unten zuerst, obere Reihen decken
        while x < b.b:
            w = r.uniform(0.032, 0.085); L = r.uniform(0.42, 0.62); g = -90 + r.normal() * 4; k = int(np.clip(r.normal(2.1 - 0.7 * t, 0.7), 0, 3)); c = HALM[k] + [r.normal() * 0.010, r.normal() * 0.002, r.normal() * 0.004]; y = y0 + r.normal() * 0.045; bend = r.normal() * 0.04; at, u, v = b.window(x, y - L / 2, w + 0.05, L / 2 + 0.03)
            d = turned(spindle(L, w, bend=bend, belly=0.80, root=0.75, tip=3.2), g, -L / 2 * np.cos(np.radians(g)), L / 2 * np.sin(np.radians(g)))(u, v); b.piece(at, d, c, S(HALM[0], -2.6), (0.0006, 0.0065), shade=(S(c, -1.4), w * 0.22, 0.75), light=(S(c, 1.3), w * 0.18, 0.9), cast=(S(HALM[0], -2.2), 0.020, 0.40)); b.lay(at, cover(d), height=0.35 + 0.4 * cover(d + 0.012, 12))
            for _ in range(int(r.integers(2, 5))): m = r.uniform(-0.32, 0.32) * w; l = L * r.uniform(0.40, 0.85); b.strich(x + m, y - L * 0.06 - l / 2 + r.normal() * 0.02, l, 0.0062, g + r.normal() * 1.2, S(c, r.choice([-1.7, -1.1, 1.4])), 0.8)
            x += w * r.uniform(0.58, 0.84)
    for _ in range(60): L = r.uniform(0.12, 0.34); b.strich(r.random() * b.b, r.uniform(0.25, 1.0) * b.h, L, 0.009, -90 + r.normal() * 13, S(HALM[4], r.uniform(-0.9, 0.3)), 0.95, r.normal() * 0.08)  # einzelne helle Halme
    b.ton(1 - step(b.Y, 0.0, 0.40), (-0.105, 0.006, -0.018)); b.ton(step(b.Y, 0.55, b.h), (0.016, 0, 0.004)); return b


def strohkante(name):
    """Unterseite und Schnittkante einer Strohlage: dunkle Halmenden."""
    c = tone(HALM[0], -0.03); b = Bahn(name, S(c, -1.0), 61, 0.004); r = b.r; x = 0.0
    while x < b.b: w = r.uniform(0.022, 0.05); b.strich(x, r.uniform(0.02, 0.16), r.uniform(0.16, 0.30), w, -90 + r.normal() * 7, S(HALM[int(r.integers(0, 3))], r.uniform(-1.6, -0.3)), 1, r.normal() * 0.05, belly=0.6, root=0.7, hoch=r.uniform(0.4, 0.8)); x += w * r.uniform(0.5, 1.0)
    b.ton(step(b.Y, 0.05, b.h), (-0.07, 0.003, -0.012)); return b


def schindel(name):
    """Eine Holzschindel, unten der Schnitt (18 Punkte). Mal frisch, mal grau verwittert, mal gespalten."""
    i = int(name[8:]); r = np.random.default_rng(700 + i); farbe = SCHINDEL[i % 6] + [r.normal() * 0.016, r.normal() * 0.003, r.normal() * 0.004]; b = Bahn(name, farbe, 70 + i, 0.003, (False, False)); unten = b.h - 18 / PUNKTE
    f = rauschen(b.H, b.W, 5, 2, 700 + i); b.lay(np.s_[:, :], step(f, 0.57, 0.60), S(farbe, 0.8)); b.lay(np.s_[:, :], 1 - step(f, 0.38, 0.41), S(farbe, -0.8)); x = 0.02
    while x < b.b: L = r.uniform(0.18, 0.60); b.strich(x, r.uniform(0.1, unten), L, r.uniform(0.005, 0.012), 90 + r.normal() * 2.0, S(farbe, r.choice([-1.9, -1.4, 1.3])), 0.75, r.normal() * 0.02); x += r.uniform(0.014, 0.040)
    if i % 4 == 1: q = r.uniform(0.3, 0.7) * b.b; b.riss(q, unten - 0.10, 0.34, 0.020, 90 + r.normal() * 4, farbe, S(farbe, 1.4), r.normal() * 0.04, belly=0.15, root=0.6)
    if i % 5 == 2: at, u, v = b.window(r.uniform(0.35, 0.65) * b.b, r.uniform(0.28, 0.42), 0.06); d = lump(0.020, 0.030, i, 0.1)(u, v); b.lay(at, cover(d - 0.005), S(farbe, -2.0)); b.lay(at, cover(d), S(farbe, -1.0)); b.lay(at, cover(d + 0.012), S(farbe, -2.8), height=0.35)
    b.ton(1 - step(b.Y, 0.0, 0.40), (-0.070, 0.003, -0.011)); b.ton(step(b.Y, 0.30, unten), (0.016, 0, 0.003)); w = b.wy * 1.5
    b.lay(np.s_[:, :], cover(b.X - 0.008 - w), S(farbe, 1.4)); b.lay(np.s_[:, :], cover(b.b - 0.012 - b.X + w), S(farbe, -2.2)); b.lay(np.s_[:, :], cover(np.abs(b.Y - unten + 0.007 + w) - 0.007) * step(b.pen, 0.10, 0.35), S(farbe, 2.1)); b.height += 0.25 * step(b.Y, 0.2, unten - 0.02)
    b.lay(np.s_[:, :], cover(unten - b.Y - w), S(farbe, -1.3), height=0.35); x = 0.01
    while x < b.b: b.strich(x, unten + 0.04, 0.06, 0.007, 90 + r.normal() * 6, S(farbe, r.choice([-2.6, -0.2])), 0.8); x += r.uniform(0.014, 0.03)
    for s, x in ((1, 0), (-1, b.b)):  # abgestoßene Ecken
        q = r.choice([0.010, 0.016, 0.022, 0.050], p=[0.35, 0.35, 0.2, 0.1]); at, u, v = b.window(x, unten, q * 1.5); d = polygon([(-0.02 * s, -q * 1.1), (s * q * 0.35, -q * 0.6), (s * q, 0.006), (s * q, 0.03), (-0.02 * s, 0.03)], 0.002)(u, v); b.lay(at, cover(d), S(farbe, -3.6)); b.lay(at, cover(np.abs(d - 0.003) - 0.003) * step(-v, -0.002, 0.004), S(farbe, 1.8))
    if i in (4, 13, 19):  # Moos
        for _ in range(9): at, u, v = b.window(r.uniform(0.02, 0.6) * b.b, unten - abs(r.normal()) * 0.07 - 0.01, 0.05); q = r.uniform(0.010, 0.026); d = lump(q * 1.3, q, int(r.integers(999)), 0.2)(u, v); m = ink("#6f8a3c"); b.lay(at, cover(d - 0.004), S(m, -1.8), height=0.6); b.lay(at, cover(d), S(m, r.uniform(-0.5, 0.8)), height=0.75); b.lay(at, cover(d + q * 0.4) * step(-u - v, 0, 0.006), S(m, 1.6))
    return b


def schiefer(name):
    """Eine Schieferplatte: zwei, drei gespaltene Ebenen, unten ausgebrochen."""
    i = int(name[8:]); r = np.random.default_rng(800 + i); farbe = SCHIEFER[(i * 5) % 6] + [r.normal() * 0.014, r.normal() * 0.002, r.normal() * 0.004]; b = Bahn(name, farbe, 100 + i, 0.004, (False, False)); unten = b.h - 13 / PUNKTE
    for k in range(3):  # abgespaltene Schichten: Fläche mit zackigem Rand, oben hell, unten dunkel
        y = r.uniform(0.10, 0.38); g = r.uniform(-22, 22); at, u, v = b.window(b.b / 2, y, 0.5, 0.5); c, s = np.cos(np.radians(g)), np.sin(np.radians(g)); p = u * c + v * s; d = (v * c - u * s) + 0.014 * np.interp(p, np.linspace(-0.4, 0.4, 14), r.normal(size=14)) * 1.6; d = -d if k % 2 else d; b.ton(cover(d, 1.5), np.array([0.020, 0, 0.002]) * r.choice([-1.2, 1]), at); b.ton(cover(np.abs(d) - 0.0030 * (0.3 + b.pen[at])), (0.055, -0.001, 0.004), at); b.ton(cover(np.abs(d + 0.008) - 0.0045 * (0.3 + b.pen[at])), (-0.045, 0, -0.006), at); b.height[at] += cover(d, 2) * 0.12
    for _ in range(9): b.strich(r.random() * b.b, r.uniform(0.05, unten), r.uniform(0.06, 0.20), r.uniform(0.008, 0.022), r.normal() * 12 + r.choice([0, 90]), S(farbe, r.choice([-0.9, 0.9])), 0.55)
    b.ton(1 - step(b.Y, 0.0, 0.32), (-0.060, 0, -0.008)); w = b.wy * 1.6; b.lay(np.s_[:, :], cover(b.X - 0.007 - w), S(farbe, 1.5)); b.lay(np.s_[:, :], cover(b.b - 0.011 - b.X + w), S(farbe, -2.0)); b.lay(np.s_[:, :], cover(np.abs(b.Y - unten + 0.006 + w) - 0.006) * step(b.pen, 0.15, 0.4), S(farbe, 2.4)); b.lay(np.s_[:, :], cover(unten - b.Y - w), S(farbe, -1.5), height=0.35)
    for k in range(3): b.strich(b.b / 2, unten + 0.012 + k * 0.014, b.b * 0.9, 0.006, r.normal() * 2, S(farbe, (-2.8, 0.4)[k % 2]), 0.8)
    for k in range(int(r.integers(1, 4))):  # Ausbrüche an der Unterkante, jeder anders
        x, q = r.choice([0.0, r.uniform(0.2, 0.8) * b.b, b.b]), r.choice([0.014, 0.022, 0.045], p=[0.4, 0.4, 0.2]); n = 4; px = np.linspace(-q, q, n) * r.uniform(0.8, 1.5); at, u, v = b.window(x, unten, q * 1.8); d = polygon([(px[0], 0.012), *zip(px[1:-1], -q * r.uniform(0.25, 0.9, n - 2)), (px[-1], 0.012)], 0.001)(u, v); b.lay(at, cover(d), S(farbe, -2.9)); b.lay(at, cover(np.abs(d - 0.0025) - 0.0025) * step(-v, 0, 0.004), S(farbe, 1.9))
    return b


# --- Steine -------------------------------------------------------------------------------------------------------------

def steinflaeche(b, at, u, v, d, farbe, q, r, kraft):
    """Fläche eines Steins: Pinseltöne, eine Bruchkante, ein, zwei Kerben. u, v: Lage zur Mitte, d: Abstand zum Umriss, q: Größe."""
    rein = cover(d); g = r.normal() * 14; b.ton(rein, np.array([1, 0, 0.12]) * r.normal() * 0.004, at)
    b.ton(rein * np.clip((u * SUN[0] + v * SUN[1]) / q, -1, 1), (0.026 * kraft, 0, 0.005), at)
    for k in range(int(4 + 22 * q)):
        w, far = r.random() * 6.28, q * np.sqrt(r.random()) * 0.9; t = turned(dab(q * r.uniform(0.6, 1.2), q * r.uniform(0.14, 0.34), int(r.integers(1 << 20))), g + r.normal() * 8, np.cos(w) * far * 1.2, np.sin(w) * far * 0.8)(u, v); b.ton(cover(t, 2.5) * rein * r.choice([-1, 1]) * r.uniform(0.010, 0.020) * kraft, (1, 0.02, 0.12), at)
    if r.random() < 0.65:  # Bruchkante: eine Seite tiefer
        a, w = r.normal(size=2) * 0.25 * q, np.radians(r.uniform(-70, 70)); p = (u - a[0]) * np.cos(w) + (v - a[1]) * np.sin(w); s = (v - a[1]) * np.cos(w) - (u - a[0]) * np.sin(w) + 0.25 * np.abs(p) + 0.010 * np.interp(p, np.linspace(-q * 2, q * 2, 12), r.normal(size=12)); b.ton(rein * cover(-s, 1.5), (-0.030 * kraft, 0.0008, -0.004), at); b.ton(rein * cover(np.abs(s) - 0.0035 * (0.3 + b.pen[at])), (0.050 * kraft, 0, 0.007), at); b.height[at] -= rein * cover(-s, 3) * 0.08
    for _ in range(int(r.integers(0, 3))):
        w = r.random() * 6.28; at2 = at; L = q * r.uniform(0.25, 0.6); f = turned(spindle(L, 0.010, bend=r.normal() * 0.12, belly=0.3, root=0.3), r.uniform(20, 160), np.cos(w) * q * 0.4, np.sin(w) * q * 0.35)(u, v); b.lay(at2, cover(f) * rein * 0.85, S(farbe, -2.6)); b.ton(cover(f - 0.004) * (1 - cover(f)) * rein * step(v, -1, 1), (0.03, 0, 0.004), at2)


def stein_malen(b, x, y, pts, farbe, r, q):
    """Ein Stein in der Mauer: Fuge unten rechts tief, oben eine helle Kante."""
    pts = np.asarray(pts, float); at, u, v = b.window(x, y, *(np.abs(pts).max(0) + 0.05)); d = polygon(pts, 0.012)(u, v); b.piece(at, d, farbe, FUGE, (0.004, 0.012), shade=(S(farbe, -1.7), 0.030, 0.80), light=(S(farbe, 1.7), 0.013, 0.95), cast=(S(FUGE, -0.5), 0.02, 0.5)); steinflaeche(b, at, u, v, d + 0.012, farbe, q, r, 1.0); b.lay(at, cover(d), height=0.30 + 0.45 * step(-d, 0, 0.045))


def bruchstein(name):
    """Mauer aus gesammelten Steinen in Lagen, die keiner Schnur folgen. Läuft in beide Richtungen um."""
    b = Bahn(name, FUGE, 130, 0.006, (True, True)); r = b.r; hoehen = np.array([0.23, 0.30, 0.21, 0.26]); ys = np.concatenate([[0], np.cumsum(hoehen)]); n = 16; linie = [0.022 * r.normal(size=n) for _ in range(4)]; linie.append(linie[0])
    grenze = lambda k, x: ys[k] + np.interp(x % b.b, np.linspace(0, b.b, n + 1), np.append(linie[k], linie[k][0]))
    m = b.fleck(6, 6, 5); b.lay(np.s_[:, :], step(m, 0.5, 0.6) * 0.6, S(FUGE, 1.0)); zuletzt = -1
    for k in range(4):
        x = start = r.random() * 0.4; ende = start + b.b; kanten_ = [start]
        while ende - x > 0.55: x += r.uniform(0.20, 0.50) * (1.25 if hoehen[k] > 0.25 else 1); kanten_.append(x)
        kanten_.append(ende) if ende - kanten_[-1] > 0.16 else kanten_.__setitem__(-1, ende); schraeg = r.normal(0, 0.022, len(kanten_)); schraeg[-1] = schraeg[0]
        for j in range(len(kanten_) - 1):
            a, e, sa, se = kanten_[j], kanten_[j + 1], schraeg[j], schraeg[j + 1]; f = 0.010; o, u_ = (lambda q: grenze(k, q)), (lambda q: grenze(k + 1, q)); teilen = e - a < 0.30 and hoehen[k] > 0.25 and r.random() < 0.6
            for oben_, unten_ in (((0, 0.48), (0.52, 1)) if teilen else ((0, 1),)):
                hoehe = lambda q, t: o(q) * (1 - t) + u_(q) * t; seite = lambda t, l, s: l + s * (2 * t - 1); eck = r.uniform(0.012, 0.045, 4); P = []
                for (xx, tt, dx, dy) in ((a, oben_, 1, 1), (e, oben_, -1, 1), (e, unten_, -1, -1), (a, unten_, 1, -1)):
                    s = sa if xx == a else se; c = eck[len(P) // 2]; p = np.array([seite(tt, xx, s) + dx * f, hoehe(xx, tt) + dy * f]); P += [p + [0, dy * c], p + [dx * c * 1.2, 0]] if (dx * dy > 0) else [p + [dx * c * 1.2, 0], p + [0, dy * c]]
                P = np.array(P); mitte = P.mean(0); q = np.sqrt(np.ptp(P[:, 0]) * np.ptp(P[:, 1])) / 2; ton_ = int(r.integers(6)); ton_ = (ton_ + 1) % 6 if ton_ == zuletzt else ton_; zuletzt = ton_; stein_malen(b, *mitte, P - mitte + r.normal(0, 0.004, P.shape), STEIN[ton_] + [r.normal() * 0.012, 0, r.normal() * 0.002], r, q)
    return b


def stein(name):
    """Ein einzelner großer Stein, füllt seine Zelle ganz."""
    i = int(name[-1]); r = np.random.default_rng(140 + i); farbe = STEIN[(i * 5 + 1) % 6] + [0.01, 0, 0]; b = Bahn(name, farbe, 140 + i, 0.004, (False, False)); u, v = b.X - b.b / 2 + b.wx, b.Y - b.h / 2 + b.wy; d = np.maximum(np.abs(u) - b.b / 2, np.abs(v) - b.h / 2); alles = np.ix_(np.arange(b.H), np.arange(b.W)); steinflaeche(b, alles, u, v, d - 0.02, farbe, 0.22, r, 1.15)
    b.lay(np.s_[:, :], cover(b.Y - 0.014 - b.wy * 2) * step(b.pen, 0.1, 0.35), S(farbe, 1.8)); b.lay(np.s_[:, :], cover(b.X - 0.010 - b.wx * 2) * step(b.pen, 0.2, 0.45), S(farbe, 1.3)); b.lay(np.s_[:, :], cover(b.h - 0.030 - b.Y + b.wy * 3, 2) * 0.75, S(farbe, -1.6)); b.lay(np.s_[:, :], cover(b.b - 0.018 - b.X + b.wx * 3, 2) * 0.7, S(farbe, -1.4)); return b


def fels(name):
    """Rohe Steinfläche ohne Fugen, für Feldsteine und Mauerkronen: lauter Bruchflächen, jede ein wenig anders geneigt."""
    farbe = STEIN[1]; b = Bahn(name, farbe, 150, 0.006, (True, True)); r = b.r; p = np.array([((i + r.random()) * b.b / 9, (j + r.random()) * b.h / 4) for i in range(9) for j in range(4)]); best, zweit, nr = np.full((b.H, b.W), 9.0), np.full((b.H, b.W), 9.0), np.zeros((b.H, b.W), int)
    for i, (x, y) in enumerate(p): dx = (b.X + b.wx * 3 - x + b.b / 2) % b.b - b.b / 2; dy = (b.Y + b.wy * 3 - y + b.h / 2) % b.h - b.h / 2; d = np.hypot(dx * 0.8, dy); nah = d < best; zweit = np.where(nah, best, np.minimum(zweit, d)); nr = np.where(nah, i, nr); best = np.where(nah, d, best)
    lage = r.normal(size=(36, 2)); b.lab[:] = (np.array([STEIN[int(k)] for k in r.integers(0, 6, 36)]) * 0.6 + farbe * 0.4)[nr]; licht = np.clip(lage @ -SUN, -1.3, 1.3)[nr]; b.ton(np.ones_like(best), (0, 0, 0)); b.lab += licht[..., None] * np.array([0.026, 0, 0.004]); rand = (zweit - best) / 2; b.ton(cover(rand - 0.004 * b.pen) * step(b.pen, 0.25, 0.5), (0.050, 0, 0.007)); b.ton(cover(np.abs(rand - 0.011) - 0.004 * b.pen) * step(b.pen, 0.45, 0.6), (-0.040, 0.001, -0.006)); b.height += (lage[nr] * 0.12).sum(-1) * step(rand, 0, 0.02)
    for _ in range(9): b.riss(r.random() * b.b, r.random() * b.h, r.uniform(0.08, 0.18), 0.009, r.uniform(0, 180), farbe, S(farbe, 1.4), r.normal() * 0.1)
    return b


def lehm(name):
    """Lehm, mit der Hand verstrichen: Fladen mit einer weichen Kante, ein paar Trockenrisse, Strohstückchen. Unten feucht. "putz": hell gekalkt, für die Felder im Fachwerk."""
    hell = name == "putz"; farbe = PUTZ if hell else LEHM; b = Bahn(name, farbe, 160 + hell, 0.008); r = b.r
    for k in range(18):
        x, y = (k * 0.618 % 1) * b.b, r.uniform(0.05, b.h - 0.05); L, W = r.uniform(0.35, 0.60), r.uniform(0.14, 0.22); g = r.normal() * 20 + 8; at, u, v = b.window(x, y, L * 0.65, L * 0.45); d = turned(lambda a, c: ((np.abs(2 * a / L) ** 3 + np.abs(2 * (c - 0.10 * L * (2 * a / L) ** 2) / W) ** 2.6) ** (1 / 2.8) - 1) * W / 2, g)(u, v); gy, gx = np.gradient(d); dunkel = np.clip(-(gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9), 0, 1)
        c = farbe + np.array([0.016, -0.001, 0.002]) * r.choice([-1.2, 0, 1]); b.lay(at, cover(d - 0.012 * dunkel, 4) * step(dunkel, 0.2, 0.7) * 0.7, S(farbe, -1.7)); b.lay(at, cover(d, 2), c); b.ton(cover(np.abs(d + 0.014) - 0.008, 5) * (dunkel < 0.05), (0.022, 0, 0.003), at); b.lay(at, cover(d, 8), height=0.45 + 0.25 * step(-d, 0, 0.05))
    for _ in range(4 if hell else 7): x, y, g = r.random() * b.b, r.uniform(0.1, b.h - 0.1), r.uniform(0, 180); b.riss(x, y, r.uniform(0.10, 0.22), 0.011, g, farbe, S(farbe, 1.2), r.normal() * 0.1); b.riss(x + 0.03, y + 0.02, 0.09, 0.008, g + 60, farbe, S(farbe, 1.2))
    for _ in range(12 if hell else 26): b.strich(r.random() * b.b, r.random() * b.h, r.uniform(0.03, 0.08), 0.007, r.uniform(0, 180), S(HALM[3], r.uniform(-0.8, 0.8)), 0.9)
    b.ton(step(b.Y, b.h * 0.60, b.h), (-0.060, 0.004, -0.008)); return b


# --- Stoffe und Geflecht ------------------------------------------------------------------------------------------------

def falten(b, farbe, zahl, winkel, kraft, seed, lang=(0.5, 1.1)):
    r = np.random.default_rng(seed)
    for k in range(zahl):
        x, y = (k + r.random()) * b.b / zahl, r.random() * b.h; L, W, g, q = r.uniform(*lang), r.uniform(0.035, 0.08), winkel + r.normal() * 7, r.normal() * 0.06; b.strich(x + W * 0.55, y, L, W, g, S(farbe, -1.7 * kraft), 0.55, q); b.strich(x + W * 0.28, y, L * 0.85, W * 0.35, g, S(farbe, -2.8 * kraft), 0.55, q); b.strich(x - W * 0.25, y, L * 0.9, W * 0.55, g, S(farbe, 0.7), 0.7, q, hoch=0.62)


def gewebe(b, farbe, seed, zahl, kraft=0.8):
    """Nur hier und da ein paar Fäden, keine Fläche voll Muster."""
    r = np.random.default_rng(seed)
    for _ in range(zahl):
        x, y = r.random() * b.b, r.random() * b.h
        for k in range(int(r.integers(3, 6))): quer = r.random() < 0.5; b.strich(x + (0 if quer else k * 0.014), y + (k * 0.014 if quer else 0), r.uniform(0.03, 0.08), 0.0055, 0 if quer else 90, S(farbe, r.choice([-1.1, 0.9]) * kraft), 0.7)


def tuch(name):
    """Stoff in Volksfarbe: fast weiß gemalt, das Spiel färbt ihn. Weiche Falten, ein genähter Saum."""
    b = Bahn(name, S(TUCH, -0.4), 170 + (name == "banner"), 0.004); f = b.fleck(3, 3, 1); b.lay(np.s_[:, :], step(f, 0.55, 0.60) * 0.8, S(TUCH, 0.2)); b.lay(np.s_[:, :], 1 - step(f, 0.36, 0.41), S(TUCH, -1.2)); falten(b, S(TUCH, -0.4), 9, 90 if name == "tuch" else 20, 1.0, 171); gewebe(b, S(TUCH, -0.4), 172, 40)
    for y, s in ((0.055, 1), (b.h - 0.055, -1)):
        b.ton(cover(np.abs(b.Y - y) - 0.0035), (-0.13, 0, -0.01)); b.ton(cover(s * (y - b.Y)) * 0 + cover(s * (b.Y - y) + 0.004), (0.02, 0, 0.002))
        for x in np.arange(0.02, b.b, 0.05): b.strich(x, y - s * 0.016, 0.028, 0.009, 4, S(TUCH, -3.8), 0.9)
    if name == "banner":
        for y in (0.15, b.h - 0.15):  # gewebte Borte
            b.ton(cover(np.abs(b.Y - y) - 0.030), (-0.16, 0, -0.01))
            for x in np.arange(0.0, b.b, 0.1): at, u, v = b.window(x + 0.05, y, 0.06); b.lay(at, cover((np.abs(u) * 0.75 + np.abs(v)) - 0.022), S(TUCH, 0.4))
    return b


def leinen(name):
    b = Bahn(name, LEINEN, 180, 0.005); f = b.fleck(4, 3, 1); b.lay(np.s_[:, :], step(f, 0.56, 0.60) * 0.8, S(LEINEN, 0.7)); b.lay(np.s_[:, :], (1 - step(f, 0.37, 0.41)) * 0.8, S(LEINEN, -0.8)); falten(b, LEINEN, 11, 90, 1.0, 181, (0.18, 0.42)); gewebe(b, LEINEN, 182, 60, 1.2)
    for x in (0.35, 1.12):  # Flicken
        at, u, v = b.window(x, 0.27, 0.12); d = polygon([(-0.065, -0.055), (0.06, -0.065), (0.07, 0.05), (-0.055, 0.06)], 0.004)(u, v); c = S(LEINEN, -1.0) + [0, 0.004, 0.006]; b.piece(at, d, c, S(LEINEN, -3), (0.0015, 0.005), shade=(S(c, -1), 0.012, 0.7), light=(S(c, 1.2), 0.008, 0.8)); [b.strich(x + p, 0.27 + q, 0.020, 0.007, g, S(LEINEN, -3.4), 1) for p, q, g in ((-0.06, -0.03, 0), (-0.06, 0.02, 0), (0.065, -0.03, 0), (0.065, 0.02, 0), (-0.02, -0.06, 90), (0.03, -0.062, 90), (-0.02, 0.058, 90), (0.03, 0.054, 90))]
    b.ton(step(b.Y, 0.30, b.h), (-0.05, 0.002, -0.006)); return b


def korb(name):
    """Weidengeflecht: Ruten laufen abwechselnd vor und hinter den Stäben, oben ein dicker Zopf."""
    b = Bahn(name, S(WEIDE, -3.4), 190, 0.003); r = b.r; hoch, breit = 0.050, 0.125
    for i in range(10):
        for j in range(12): x, y = (j + 0.5 * (i % 2) + 0.25) * breit, 0.09 + i * hoch * 0.86; at, u, v = b.window(x, y, 0.10, 0.05); c = tone(WEIDE, r.normal() * 0.022, 1, r.normal() * 4); d = (np.abs(u / (breit * 0.60)) ** 2.4 + np.abs(v / (hoch * 0.52)) ** 2.0) ** 0.45 * 0.03 - 0.03; b.piece(at, d, c, S(WEIDE, -4), (0.001, 0.004), shade=(S(c, -1.7), 0.013, 0.8), light=(S(c, 1.7), 0.008, 0.9)); b.lay(at, cover(d), height=0.3 + 0.5 * step(-d, 0, 0.02))
    for j in range(16): x = (j + 0.5) * b.b / 16; at, u, v = b.window(x, 0.035, 0.09, 0.06); c = tone(WEIDE, 0.02 + r.normal() * 0.015); d = turned(lambda a, q: (np.abs(a / 0.07) ** 2.2 + np.abs(q / 0.024) ** 2) ** 0.45 * 0.02 - 0.02, -24)(u, v); b.piece(at, d, c, S(WEIDE, -4), (0.001, 0.004), shade=(S(c, -1.7), 0.012, 0.8), light=(S(c, 1.9), 0.007, 0.9)); b.lay(at, cover(d), height=0.8)
    return b


def seil(name):
    b = Bahn(name, S(SEIL, -3.2), 200, 0.002); n = 62; r = b.r
    for j in range(n): x = (j + 0.5) * b.b / n; at, u, v = b.window(x, b.h / 2, 0.09, b.h); c = tone(SEIL, r.normal() * 0.014); d = turned(lambda a, q: np.maximum(np.abs(q) - 0.022, np.abs(a) - 0.11), -52)(u, v); b.piece(at, d, c, None, shade=(S(c, -1.9), 0.012, 0.85), light=(S(c, 1.6), 0.008, 0.9)); b.lay(at, cover(d), height=0.3 + 0.5 * step(-d, 0, 0.018))
    return b


# --- Metall, Kohle, Kleines ---------------------------------------------------------------------------------------------

def metall(name):
    """Geschmiedet: Hammerschläge als flache Dellen, breite schräge Glanzbänder, oben eine blanke Kante."""
    farbe = BRONZE if name == "bronze" else EISEN; b = Bahn(name, farbe, 210 + (name == "eisen"), 0.003); r = b.r; g = b.X * 1.0 + b.Y * 0.9; band = np.sin(g * 2 * np.pi / b.b * 4 + 1.2 * (b.fleck(2, 1, 1) - 0.5)); b.lay(np.s_[:, :], step(band, 0.45, 0.60), S(farbe, 0.9)); b.lay(np.s_[:, :], step(band, 0.90, 0.96), S(farbe, 1.8)); b.lay(np.s_[:, :], step(-band, 0.50, 0.65), S(farbe, -0.9))
    for _ in range(46): x, y, q = r.random() * b.b, r.random() * b.h, r.uniform(0.018, 0.034); at, u, v = b.window(x, y, q * 1.5); d = lump(q * 1.2, q * 0.9, int(r.integers(9999)), 0.08)(u, v); o = np.clip((u * SUN[0] + v * SUN[1]) / q, -1, 1); b.ton(cover(d) * -o, (0.045, 0, 0.004), at); b.ton(cover(np.abs(d) - 0.0025) * np.clip(-o, 0, 1), (0.10, 0, 0.006), at); b.lay(at, cover(d, 4), height=0.40)
    b.lay(np.s_[:, :], cover(b.Y - 0.014 - b.wy) * step(b.pen, 0.05, 0.3), S(farbe, 3.6)); b.lay(np.s_[:, :], cover(b.h - 0.020 - b.Y + b.wy, 2) * 0.8, S(farbe, -2.6)); return b


def wasser(name):
    c = ink("#4b87a6"); b = Bahn(name, c, 220, 0.008); f = b.fleck(5, 6, 1); b.lay(np.s_[:, :], step(f, 0.56, 0.59), S(c, 1.0) + [0, -0.01, 0]); b.lay(np.s_[:, :], 1 - step(f, 0.38, 0.41), S(c, -1.4)); r = b.r
    for _ in range(12): b.strich(r.random() * b.b, r.random() * b.h, r.uniform(0.08, 0.2), 0.012, r.normal() * 8, ink("#bfe3ea"), 0.9, r.choice([-1, 1]) * 0.15)
    return b


def kohle(name):
    """Kohle, und als "glut" dieselben Stücke mit Feuer dazwischen."""
    gluehend = name == "glut"; b = Bahn(name, ink("#ffb636") if gluehend else S(KOHLE, -2.0), 230, 0.004, (True, True)); r = b.r
    if gluehend: f = b.fleck(5, 5, 1); b.lay(np.s_[:, :], step(f, 0.52, 0.62), ink("#ffe58a")); b.lay(np.s_[:, :], 1 - step(f, 0.36, 0.46), ink("#ff7a1e"))
    for k in range(64):
        x, y, q = (k * 0.618 % 1) * b.b, (k * 0.382 * 1.7 % 1) * b.h, r.uniform(0.042, 0.078); at, u, v = b.window(x, y, q * 1.6); n = int(r.integers(5, 8)); w = (np.arange(n) + r.random(n) * 0.7) * 6.28 / n; pts = np.stack([np.cos(w) * q * 1.15, np.sin(w) * q], 1); d = polygon(pts, 0.004)(u, v)
        if gluehend:
            c = ink(("#5b2016", "#8c2c14", "#c4401a", "#3f1b18")[int(r.integers(4))]); b.lay(at, cover(d - 0.016, 8) * 0.5, ink("#ff8a22")); b.piece(at, d, c, None, shade=(ink("#ff9a2a"), 0.012, 0.9), light=(S(c, 1.5), 0.008, 0.5)); continue
        c = S(KOHLE, r.uniform(-0.9, 0.9)); b.piece(at, d, c, S(KOHLE, -3.2), (0.002, 0.008), shade=(S(c, -1.3), 0.02, 0.8), light=(S(c, 3.0) + [0, 0, -0.006], 0.008, 0.9)); s = u * np.cos(w[0]) + v * np.sin(w[0]); b.ton(cover(d) * cover(-s), (0.045, 0, -0.006), at); b.lay(at, cover(d), height=0.3 + 0.5 * step(-d, 0, 0.03))
    return b


def esse(name):
    """Rückwand der Esse: rußige Steine, von unten angeleuchtet, unten fast weiß, oben schwarz. Leuchtet im Spiel selbst."""
    b = Bahn(name, ink("#120c10"), 232, 0.005, (True, False)); r = b.r; licht = lambda y: np.clip((y / b.h - 0.10) / 0.90, 0, 1); treppe = [ink(c) for c in ("#1a1014", "#3a1a18", "#7a2c18", "#c65420", "#f59a38")]; farbe = lambda y: np.array([np.interp(licht(y) * 4, range(5), [t[i] for t in treppe]) for i in range(3)])
    for j in range(5):
        y0, y1 = j * b.h / 5, (j + 1) * b.h / 5; x = -r.random() * 0.2
        while x < b.b - 0.05: w = r.uniform(0.17, 0.30); c = farbe((y0 + y1) / 2); at, u, v = b.window(x + w / 2, (y0 + y1) / 2, w / 2 + 0.03, (y1 - y0) / 2 + 0.03); e = np.array([(-w / 2, -(y1 - y0) / 2), (w / 2, -(y1 - y0) / 2), (w / 2, (y1 - y0) / 2), (-w / 2, (y1 - y0) / 2)]) * 0.92 + r.normal(0, 0.006, (4, 2)); d = polygon(e, 0.014)(u, v); b.lay(at, cover(d), c + [r.normal() * 0.015, 0, 0]); unten = np.clip(v / (y1 - y0) * 2, 0, 1); b.lay(at, cover(d) * cover(np.abs(d + 0.012) - 0.010) * step(unten, 0.3, 0.8), farbe(min(b.h, y1 + 0.16)) + [0.03, 0, 0.01]); x += w
    f = b.fleck(9, 2, 1); b.lay(np.s_[:, :], cover(b.h * (0.86 - 0.16 * f) - b.Y, 3), ink("#ffb347")); b.lay(np.s_[:, :], cover(b.h * (0.97 - 0.12 * f) - b.Y, 3), ink("#ffe39a")); return b


def gluteisen(name):
    """Eisen aus dem Feuer: vorn fast weiß, nach hinten rot, wenige Schuppen."""
    b = Bahn(name, ink("#ffd970"), 231, 0.004, (False, False)); f = b.X / b.b + (b.fleck(4, 5, 1) - 0.5) * 0.35; b.lay(np.s_[:, :], step(f, 0.32, 0.50), ink("#ffb03c")); b.lay(np.s_[:, :], step(f, 0.60, 0.76), ink("#f4701f")); b.lay(np.s_[:, :], step(f, 0.88, 0.99), ink("#b83415"))
    for _ in range(12): at, u, v = b.window(b.r.random() * b.b, b.r.random() * b.h, 0.06); q = b.r.uniform(0.012, 0.03); b.lay(at, cover(lump(q * 1.5, q, int(b.r.integers(999)), 0.2)(u, v)) * 0.7, ink("#e0641f"))
    return b


def kristall(name):
    """Gewachsener Kristall: sechs Flächen nebeneinander, vom hellen Blau bis ins tiefe, an den Kanten Licht, innen Sprünge. Er leuchtet im Spiel selbst und wird dabei doppelt so hell, deshalb hier so dunkel."""
    b = Bahn(name, KRISTALL, 240, 0.002); r = b.r; w = b.b / 6; b.ton(np.broadcast_to(step(b.Y, 0.0, b.h), (b.H, b.W)), (-0.17, 0.020, -0.030)); b.ton(np.broadcast_to(1 - step(b.Y, 0.0, b.h * 0.5), (b.H, b.W)), (0.12, -0.012, 0.010))
    for i, k in enumerate((1.5, -1.3, 0.5, -2.2, 0.9, -0.5)):
        s = b.X - i * w; m = cover(np.maximum(-s, s - w)); b.ton(m, np.array([0.050, -0.006, 0.004]) * k); b.ton(m * cover(s * 0.9 - (b.h - b.Y) * 0.16 - 0.004), (0.045, -0.010, 0.006)); b.ton(cover(np.abs(s - 0.004) - 0.006 * (0.5 + b.pen)), (0.20, -0.030, 0.012))
        for _ in range(2): b.strich(i * w + r.uniform(0.04, w - 0.04), r.uniform(0.08, b.h - 0.08), r.uniform(0.06, 0.13), 0.007, r.choice([34, -40, 62]) + r.normal() * 6, ink("#8fdbe8"), 0.55)
    return b


def haut(name):
    """Fünf dunkle Häute, jede eine Bahn des Kegeldachs der Denkerhütte: ein Himmelszeichen in Ocker, unten eine Borte, an den Rändern die Naht.
    Eine Bahn wird im Dach unten doppelt so breit und nach oben spitz, die Zeichen sind deshalb hier in die Breite gezogen."""
    b = Bahn(name, HAUT, 260, 0.004, (True, False)); r = b.r; n = 5; w = b.b / n; weit = lambda y: 1.76 * np.maximum(y / b.h, 0.05) / w  # Blöcke im Dach je Einheit hier, senkrecht 2.18
    f = b.fleck(2.2, 1.6, 1); b.lay(np.s_[:, :], step(f, 0.56, 0.60) * 0.8, S(HAUT, 0.7)); b.lay(np.s_[:, :], (1 - step(f, 0.38, 0.42)) * 0.8, S(HAUT, -0.7))
    for i in range(n): b.ton(cover(np.abs(b.X - (i + 0.5) * w) - w / 2), ((0.010, 0.004, -0.004), (-0.016, 0.010, 0.002), (0.022, -0.004, 0.004), (-0.004, 0.012, -0.006), (0.004, -0.010, 0.0))[i])
    for k in range(34): x = r.random() * b.b; b.strich(x, r.uniform(0.1, b.h - 0.12), r.uniform(0.10, 0.34), r.uniform(0.006, 0.014), 90 + r.normal() * 7, S(HAUT, r.choice([-1.8, -1.2, 1.2])), 0.6, r.normal() * 0.05)
    def malerei(i, y0, teile, farbe=OCKER):  # teile: Abstand zum Umriss in Blöcken als Funktion von (x, y nach oben)
        cx = (i + 0.5) * w; at, u, v = b.window(cx, y0, 0.40, 0.24); x, y = u * weit(y0 + v), -v * 2.18; d = np.minimum.reduce([q(x, y) for q in teile]); m = cover(d, 1 / 1.6) * step(b.pen[at], 0.02, 0.14); b.lay(at, cover(d - 0.012, 1 / 1.6) * 0.45, S(HAUT, -1.8)); b.lay(at, m, farbe); b.lay(at, m * step(b.fleck(9, 9, 5)[at], 0.52, 0.58), S(farbe, 1.5)); b.lay(at, m * (1 - step(b.fleck(8, 8, 6)[at], 0.36, 0.42)), S(farbe, -1.5))
    kreis = lambda a, c, q: lambda x, y: np.hypot(x - a, y - c) - q; ring = lambda a, c, q, d: lambda x, y: np.abs(np.hypot(x - a, y - c) - q) - d
    def strecke(a, c, e, g, d0, d1=None): L = np.hypot(e - a, g - c); return lambda x, y: (lambda s: np.hypot(x - a - (e - a) * s, y - c - (g - c) * s) - (d0 + ((d0 if d1 is None else d1) - d0) * s))(np.clip(((x - a) * (e - a) + (y - c) * (g - c)) / L ** 2, 0, 1))
    strahl = lambda g, r0, r1, d0: strecke(np.cos(g) * r0, np.sin(g) * r0, np.cos(g) * r1, np.sin(g) * r1, d0, 0.004)
    malerei(0, 0.70, [kreis(0, 0, 0.15)] + [strahl(k * np.pi / 4 + 0.1, 0.19, (0.40, 0.30)[k % 2], 0.045) for k in range(8)])  # Stern
    malerei(2, 0.70, [lambda x, y: np.maximum(np.hypot(x - 0.02, y) - 0.33, 0.27 - np.hypot(x - 0.18, y - 0.04))])  # Mond, nie neben einem Stern (STIL.md)
    bild = [(-0.34, 0.24), (-0.14, 0.10), (0.06, 0.16), (0.26, 0.02), (0.20, -0.20), (-0.06, -0.24)]; malerei(1, 0.70, [kreis(x, y, (0.065, 0.050, 0.060, 0.080, 0.055, 0.065)[k]) for k, (x, y) in enumerate(bild)] + [strecke(*bild[k], *bild[k + 1], 0.015) for k in range(5)])  # Sternbild
    malerei(4, 0.70, [kreis(0.17, 0.15, 0.10)] + [strecke(0.17, 0.15, 0.17 + np.cos(g) * 0.20, 0.15 + np.sin(g) * 0.20, 0.036, 0.004) for g in np.arange(5) * 1.257 + 0.8] + [strecke(0.10 + q * 0.5, 0.06 - q * 0.5, -0.30 + q, -0.26 - q * 0.9, 0.036, 0.006) for q in (-0.10, 0.0, 0.10)])  # Schweifstern
    malerei(3, 0.70, [kreis(0, 0, 0.09), ring(0, 0, 0.20, 0.026), ring(0, 0, 0.34, 0.022), kreis(0.20 * np.cos(2.2), 0.20 * np.sin(2.2), 0.06), kreis(0.34 * np.cos(-0.7), 0.34 * np.sin(-0.7), 0.065)])  # Bahnen der Wandersterne
    for i in range(n):  # verstreute Punkte
        for x, y, q in ((-0.26, 0.42, 0.016), (0.22, 0.36, 0.013), (-0.30, 0.92, 0.015), (0.30, 0.90, 0.018), (0.02, 0.28, 0.012), (0.05, 0.95, 0.013)): x, y = (i + 0.5) * w + x * y / b.h * 1.1 + r.normal() * 0.02, y + r.normal() * 0.02; at, u, v = b.window(x, y, 0.05, 0.03); b.lay(at, cover(np.hypot(u * weit(y), v * 2.18) - q * 1.7, 1 / 1.6), S(OCKER, r.choice([0.3, 1.8])))
    for y in (0.985, 1.075): b.lay(np.s_[:, :], cover(np.abs(b.Y - y - b.wy * 1.5) - 0.0065) * step(b.pen, 0.05, 0.2), OCKER)
    for x in np.arange(0.0, b.b - 1e-6, 0.10): at, u, v = b.window(x + 0.05, 1.03, 0.06); d = polygon([(-0.036, 0.024), (0.036, 0.024), (0.0, -0.026)], 0.002)(u, v); b.lay(at, cover(d) * step(b.pen[at], 0.03, 0.15), S(OCKER, r.choice([-0.6, 0.2, 0.9])))
    for i in range(n):  # Naht: Falz, Schatten, Stiche aus Sehne
        x = i * w; q = (b.X - x + b.b / 2) % b.b - b.b / 2; b.ton(cover(np.abs(q - 0.020) - 0.016, 3), (-0.075, 0.004, -0.014)); b.ton(cover(np.abs(q + 0.004) - 0.012), (0.050, 0, 0.006)); b.height += 0.25 * cover(np.abs(q + 0.006) - 0.016, 4)
        for k in range(22): y = 0.03 + k * 0.050; b.strich(x + 0.004, y, 0.046, 0.0085, (24, -24)[k % 2], ink("#d8c08c"), 0.95)
    b.ton(1 - step(b.Y, 0.0, 0.50), (-0.060, 0.004, -0.010)); b.ton(step(b.Y, 0.75, 1.0), (0.012, 0, 0.002)); return b


def leder(name):
    """Balg: weiche Falten nebeneinander, oben hell, dazwischen tief."""
    b = Bahn(name, LEDER, 262, 0.003); r = b.r; n = 14; w = b.b / n; f = b.fleck(4, 4, 1); b.lay(np.s_[:, :], step(f, 0.55, 0.60) * 0.7, S(LEDER, 0.7)); b.lay(np.s_[:, :], (1 - step(f, 0.38, 0.42)) * 0.7, S(LEDER, -0.8))
    p = ((b.X + b.wx * 3) % w) / w; b.ton(1 - step(p, 0.0, 0.30), (-0.13, 0.010, -0.018)); b.ton(step(p, 0.80, 1.0), (-0.09, 0.008, -0.014)); b.ton(cover((np.abs(p - 0.46) - 0.07 * (0.5 + b.pen)) * w), (0.075, 0, 0.012)); b.height += 0.35 * np.sin(np.pi * p)
    for _ in range(40): b.strich(r.random() * b.b, r.random() * b.h, r.uniform(0.04, 0.12), 0.006, 90 + r.normal() * 14, S(LEDER, r.choice([-1.8, 1.5])), 0.7)
    for y in (0.028, b.h - 0.028):
        for x in np.arange(w / 2, b.b, w): b.strich(x, y, 0.040, 0.010, 0, ink("#d9bd88"), 0.95)
    return b


def fell(name):
    """Zottiges Fell: Strähnen fallen nach unten, oben dunkler Grund, unten helle Spitzen."""
    b = Bahn(name, S(FELL, -2.6), 263, 0.004); r = b.r
    for i in range(5):
        y0 = b.h * (1.04 - 0.21 * i); x = r.random() * 0.03
        while x < b.b: w, L = r.uniform(0.020, 0.044), r.uniform(0.11, 0.18); g = -90 + r.normal() * 16; c = tone(FELL, r.normal() * 0.030 - 0.02 * i, 1, r.normal() * 6); y = y0 + r.normal() * 0.018; b.strich(x + 0.006, y - L / 2 + 0.006, L, w * 1.25, g, S(FELL, -3.4), 0.7, r.normal() * 0.10, belly=0.6, root=0.6); b.strich(x, y - L / 2, L, w, g, c, 1, r.normal() * 0.10, belly=0.6, root=0.6, hoch=0.7); b.strich(x - w * 0.15, y - L * 0.42, L * 0.7, w * 0.30, g, S(c, 1.7), 0.9, r.normal() * 0.10); x += w * r.uniform(0.55, 0.85)
    b.ton(1 - step(b.Y, 0.0, 0.16), (-0.06, 0.004, -0.010)); return b


def ziegel(name):
    """Eine Lage gebrannter Ziegel, Köpfe und Läufer gemischt."""
    b = Bahn(name, ink("#b8a58c"), 264, 0.0025); r = b.r; x = 0.0; b.ton(b.fleck(20, 4, 1), (-0.05, 0, 0))
    while x < b.b - 0.05:
        w = min(r.choice([0.13, 0.25], p=[0.35, 0.65]) * r.uniform(0.94, 1.06), b.b - x); w = b.b - x if b.b - x - w < 0.10 else w; c = tone(ZIEGEL, r.normal() * 0.030, 1, r.normal() * 4); at, u, v = b.window(x + w / 2, b.h / 2, w / 2 + 0.02, b.h); d = polygon([(-w / 2 + 0.007, -b.h / 2 + 0.008), (w / 2 - 0.007, -b.h / 2 + 0.008 + r.normal() * 0.003), (w / 2 - 0.007, b.h / 2 - 0.008), (-w / 2 + 0.007, b.h / 2 - 0.008 + r.normal() * 0.003)], 0.006)(u, v)
        b.piece(at, d, c, ink("#6d4a3c"), (0.001, 0.005), shade=(S(c, -1.6), 0.014, 0.8), light=(S(c, 1.7), 0.008, 0.9)); b.lay(at, cover(d), height=0.75); [b.strich(x + r.uniform(0.02, w - 0.02), r.uniform(0.03, b.h - 0.03), r.uniform(0.03, 0.07), 0.007, r.normal() * 12, S(c, r.choice([-1.5, 1.3])), 0.7) for _ in range(3)]; x += w
    return b


def buch(name):
    """Aufgeschlagenes Buch von oben: zwei Seiten Pergament mit Zeilen, rechts eine Zeichnung."""
    c, tinte = ink("#e8d8ae"), ink("#5a4438"); b = Bahn(name, c, 265, 0.002, (False, False)); r = b.r; f = b.fleck(5, 5, 1); b.lay(np.s_[:, :], step(f, 0.56, 0.62) * 0.7, S(c, 0.6)); b.lay(np.s_[:, :], (1 - step(f, 0.38, 0.44)) * 0.7, S(c, -0.9))
    m = np.abs(b.X - b.b / 2); b.ton(1 - step(m, 0.0, 0.075), (-0.20, 0.010, -0.010)); b.ton(cover(np.abs(m - 0.10) - 0.02, 3), (0.02, 0, 0)); b.ton(step(m, b.b / 2 - 0.03, b.b / 2), (-0.09, 0.006, 0.010))
    for k in range(8): y = 0.075 + k * 0.047; L = r.uniform(0.12, 0.15) if k % 4 != 3 else 0.08; b.strich(0.055 + L / 2 - 0.01, y, L, 0.013, r.normal() * 1.5, tinte, 0.85, belly=0.5, root=0.8, tip=6)
    at, u, v = b.window(0.375, 0.17, 0.12); blau = ink("#2f7fa8"); raute = np.abs(u) / 0.052 + np.abs(v) / 0.082; d = np.minimum(np.abs(raute - 1) * 0.042 - 0.007, np.maximum(np.minimum(np.abs(u), np.abs(np.abs(u) - 0.026 + v * 0.3)) - 0.004, (raute - 1) * 0.042)); b.lay(at, cover(d), blau)
    for k in range(3): y = 0.30 + k * 0.047; b.strich(0.37, y, 0.14, 0.013, r.normal() * 1.5, tinte, 0.85, belly=0.5, root=0.8, tip=6)
    return b


def frucht(name):
    b = Bahn(name, ink("#5a2c22"), 250, 0.003, (False, False)); r = b.r; farben = [ink(c) for c in ("#b8402c", "#c65a30", "#a83428", "#d08a34", "#8f9a3c")]
    for x, y, q in sorted(((r.random() * 0.5, r.random() * 0.5, r.uniform(0.055, 0.072)) for _ in range(38)), key=lambda p: p[1]): at, u, v = b.window(x, y, q * 1.6); c = farben[int(min(4, abs(r.normal()) * 2))]; d = lump(q, q * 0.95, int(r.integers(9999)), 0.03)(u, v); b.piece(at, d, c, ink("#3b1a1a"), (0.002, 0.008), shade=(S(c, -1.9), 0.022, 0.85)); b.lay(at, cover(np.hypot(u + q * 0.35, v + q * 0.38) - q * 0.20, 2), S(c, 2.6)); b.strich(x + 0.004, y - q * 0.80, 0.030, 0.010, 70, ink("#4a2f1e"), 1); b.lay(at, cover(d), height=0.3 + 0.5 * step(-d, 0, 0.05))
    return b


def korn(name):
    c = ink("#d9ab4c"); b = Bahn(name, S(c, -2.4), 251, 0.003, (False, False)); r = b.r
    for _ in range(330): k = S(c, r.choice([-0.9, 0, 0, 0.9])); x, y, g = r.random() * 0.5, r.random() * 0.5, r.uniform(0, 180); b.strich(x + 0.003, y + 0.004, 0.044, 0.024, g, S(c, -2.8), 0.9, belly=0.5, root=0.6); b.strich(x, y, 0.042, 0.021, g, k, 1, belly=0.5, root=0.6, hoch=0.7); b.strich(x - 0.003, y - 0.003, 0.024, 0.006, g, S(k, 1.6), 0.9)
    return b


def kiste(name):
    """Seite einer Kiste: vier Bretter, davor ein Rahmen mit Nägeln."""
    farbe = BRETTER[1]; b = Bahn(name, farbe, 252, 0.003, (False, False)); r = b.r; maserung(b, farbe, 16, 0.9)
    for y in (0.13, 0.245, 0.37): b.lay(np.s_[:, :], cover(np.abs(b.Y - y - b.wy) - 0.005), S(farbe, -4.2), height=0.2); b.lay(np.s_[:, :], cover(np.abs(b.Y - y - 0.009 - b.wy) - 0.003), S(farbe, 1.5))
    def leiste(x0, y0, x1, y1, k):
        c = BRETTER[k]; at, u, v = b.window((x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2 + 0.03, (y1 - y0) / 2 + 0.03); d = np.maximum(np.abs(u) - (x1 - x0) / 2, np.abs(v) - (y1 - y0) / 2); b.piece(at, d, c, S(farbe, -4), (0.001, 0.008), shade=(S(c, -1.5), 0.008, 0.8), light=(S(c, 1.7), 0.007, 0.9), cast=(S(farbe, -3), 0.014, 0.5)); b.lay(at, cover(d), height=0.75); quer = x1 - x0 > y1 - y0
        for _ in range(6): b.strich(r.uniform(x0 + 0.02, x1 - 0.02), r.uniform(y0 + 0.02, y1 - 0.02), 0.13, 0.006, 0 if quer else 90, S(c, r.choice([-1.5, 1.2])), 0.7)
    leiste(0.0, 0.0, 0.5, 0.075, 2); leiste(0.0, 0.425, 0.5, 0.5, 0); leiste(0.0, 0.0, 0.072, 0.5, 2); leiste(0.428, 0.0, 0.5, 0.5, 0)
    for x in (0.036, 0.464):
        for y in (0.037, 0.463): at, u, v = b.window(x, y, 0.03); b.lay(at, cover(np.hypot(u, v - 0.003) - 0.012), S(farbe, -3.5)); b.lay(at, cover(np.hypot(u, v) - 0.009), S(EISEN, -0.5)); b.lay(at, cover(np.hypot(u + 0.003, v + 0.003) - 0.003), S(EISEN, 2.5))
    return b


MALER = {"rinde": rinde, "stange": stange, "balken": balken, "brett": brett, "hirn": hirn, "stapel": stapel, "stroh": stroh, "strohkante": strohkante, "schindel": schindel, "schiefer": schiefer, "bruchstein": bruchstein, "stein": stein, "fels": fels, "lehm": lehm, "putz": lehm, "haut": haut, "banner": tuch, "tuch": tuch, "leinen": leinen, "korb": korb,
         "wasser": wasser, "bronze": metall, "eisen": metall, "seil": seil, "kohle": kohle, "glut": kohle, "gluteisen": gluteisen, "esse": esse, "kristall": kristall, "frucht": frucht, "korn": korn, "kiste": kiste, "leder": leder, "fell": fell, "ziegel": ziegel, "buch": buch}
RELIEF = {"tuch": 0.5, "banner": 0.5, "wasser": 0.6, "glut": 0.0, "gluteisen": 0.0, "esse": 0.0, "kristall": 0.0, "stroh": 1.2, "bruchstein": 1.5, "rinde": 1.3}


def relief(b, kraft):
    """Neigung aus der gemalten Höhe als Relief-Bild (rot nach rechts, grün nach oben, blau aus der Fläche heraus)."""
    h = b.height; w = np.array([1, 4, 6, 4, 1]) / 16
    for achse in (0, 1):
        rand = np.concatenate([np.take(h, [-2, -1], achse), h, np.take(h, [0, 1], achse)], achse) if b.um[1 - achse] else np.pad(h, [(2, 2) if a == achse else (0, 0) for a in (0, 1)], "edge"); h = sum(w[i] * np.take(rand, np.arange(i, i + h.shape[achse]), achse) for i in range(5))
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * N / 2; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * N / 2
    if not b.um[0]: dx[:, [0, -1]] = 0
    if not b.um[1]: dy[[0, -1]] = 0
    n = np.stack([-dx * 0.05 * kraft, dy * 0.05 * kraft, np.ones_like(h)], -1); return n / np.sqrt((n * n).sum(-1, keepdims=True)) * 0.5 + 0.5


def fenster(name): x, y, w, h, _ = FELDER[name]; return np.s_[y - RAND:y + h + RAND, x - RAND:x + w + RAND]


def besitzer():
    """Welches Feld (Nummer) malt welchen Bildpunkt? Zwischen zwei Feldern das nähere, -1 = keines."""
    nah, wem = np.full((BLATT, BLATT), RAND + 1), np.full((BLATT, BLATT), -1)
    for i, (name, (_, _, w, h, _)) in enumerate(FELDER.items()):
        if art(name) not in MALER: continue
        a, b = np.arange(-RAND, w + RAND), np.arange(-RAND, h + RAND)[:, None]; weg = np.maximum(np.maximum(-a, a - w + 1), np.maximum(-b, b - h + 1)).clip(0)
        q = fenster(name); m = weg < nah[q]; nah[q][m] = weg[m]; wem[q][m] = i
    return wem


def malen(ordner, namen=()):
    """Alle Felder malen, oder nur die genannten in die vorhandenen Bilder hinein."""
    pfade = [os.path.join(ordner, n) for n in ("haeuser.png", "haeuser_n.png")]; wem = besitzer()
    if namen: blaetter = [np.array(Image.open(p).convert("RGB")) for p in pfade]
    else: blaetter = [np.full((BLATT, BLATT, 3), c, np.uint8) for c in ((128, 128, 128), (128, 128, 255))]
    for i, (name, (_, _, w, h, _)) in enumerate(FELDER.items()):
        a = art(name)
        if a not in MALER or namen and a not in namen and name not in namen: continue
        b = MALER[a](name); q = fenster(name); mein = wem[q] == i
        for bild, blatt in zip((from_oklab(b.lab), relief(b, RELIEF.get(a, 1.0))), blaetter):
            klein = (np.clip(bild, 0, 1).reshape(h, 2, w, 2, 3).mean((1, 3)) * 255 + 0.5).astype(np.uint8)
            for achse in (0, 1): klein = np.pad(klein, [(RAND, RAND) if k == achse else (0, 0) for k in range(3)], "wrap" if b.um[1 - achse] else "edge")  # umlaufende Felder gehen im Rand vorn weiter
            blatt[q][mein] = klein[mein]
    for p, bild in zip(pfade, blaetter): Image.fromarray(bild).save(p, optimize=True)


if __name__ == "__main__":
    namen = sys.argv[1:]; ordner = namen.pop(0) if namen and "/" in namen[0] else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/buildings/"); malen(ordner, namen)
