"""Querbilder (640 x 360) für die Spielmodi und die Schwierigkeitsgrade. python3 karten.py [vorschau] [name …], ohne Namen alle. Regeln: STIL_BILDER.md.

Jede Karte von hinten nach vorn: gemalter Himmel, blasse Hügel in Stufen, ein Stück Land aus den Blöcken des Spiels (Welt), darauf Häuser und Leute aus assets/icons, vorn ein großes Ding.
Das Land liest die Bilder aus assets/blocks, Häuser und Leute kommen aus aufnahme.py: Ändert sich dort etwas, hier neu starten. Fertig nach assets/icons/modes/ und assets/icons/difficulties/.
"""
import functools
from werkstoffe import *
from werkstoffe import _vec3, _ziel
from faehigkeiten import maske
import faehigkeiten as f

B, H, AA = 640, 360, 2
S = 0.16  # Kante eines Blocks in der Kamera, rund 45 Bildpunkte: So groß ist ein Block auch in den Aufnahmen der Häuser
ASSETS = ZIEL
BLICK, SEITE = dict(yaw=0, pitch=28), matrix(-33, 0, 0)  # wie aufnahme.gd die Häuser sieht: erst um die Hochachse drehen, dann kippen (photo() allein kippt zuerst, dann stünde alles schief)
STOFFE = {"gras": ("grass_top", "grass_side"), "erde": ("dirt", "dirt"), "sand": ("sand", "sand"), "weg": ("cobbles", "dirt"), "stamm": ("log_top", "log_side"), "laub": ("light_leaves", "light_leaves"), "wasser": None}
NUMMER = {n: i + 1 for i, n in enumerate(STOFFE)}
_bilder = {}


def blockbild(name):
    """Alle Fassungen eines Block-Bilds, klein gerechnet, in OKLab: (Fassung, 48, 48, 3)."""
    if name not in _bilder:
        b = Image.open(os.path.join(ASSETS, "blocks", name + ".png")).convert("RGB"); n = b.height // b.width; b = b.resize((48, 48 * n), Image.LANCZOS); _bilder[name] = oklab(np.asarray(b, float) / 255).reshape(n, 48, 48, 3)
    return _bilder[name]


class Welt(Material):
    """Land aus Blöcken. stoff[i, j, k] = Nummer aus NUMMER, 0 = Luft, j nach oben. Ist zugleich das Teil (Abstand) und sein Werkstoff (Farbe)."""
    def __init__(self, stoff, ecke):
        super().__init__(["#000000", "#ffffff"], gloss=0.0, edge=0.55, dirt=0.75); self.feld = np.pad(stoff, 2); self.ecke = _vec3(ecke) - 2
        voll = self.feld > 0; self.luft = np.zeros(voll.shape, F)  # so viele Blöcke weit ist nach allen Seiten Luft
        for _ in range(9):
            self.luft += ~voll
            for a in range(3): v = np.moveaxis(voll, a, 0); w = v.copy(); v[1:] |= w[:-1]; v[:-1] |= w[1:]

    def an(self, c, was=None): c = np.clip(c, 0, np.array(self.feld.shape) - 1); return (self.feld if was is None else was)[c[:, 0], c[:, 1], c[:, 2]]

    def __call__(self, p):
        q = p @ SEITE / S - self.ecke; c = np.floor(q).astype(int); seite = np.where(q - c < 0.5, -1, 1); aussen, innen = np.full(len(q), 0.25, F), np.full(len(q), 0.25, F)
        for a in (0, 1):  # bis zum nächsten vollen und zum nächsten leeren Block: Fugen zwischen zwei vollen Blöcken gibt es so nicht
            for b in (0, 1):
                for d in (0, 1): z = c + seite * (a, b, d); t = (np.maximum(np.abs(q - z - 0.5) - 0.5, 0) ** 2).sum(1); voll = self.an(z) > 0; aussen = np.where(voll, np.minimum(aussen, t), aussen); innen = np.where(voll, innen, np.minimum(innen, t))
        return ((np.maximum(np.sqrt(aussen), self.an(c, self.luft) - 1) - np.sqrt(innen)) * S).astype(F)  # genau nur bis zu einem halben Block, darüber zählt die Luft ringsum

    def colour(self, v, p):
        q = p @ SEITE / S - self.ecke; n = np.round(q).astype(int); mitte = np.floor(q).astype(int); c, achse, nah = mitte.copy(), np.ones(len(q), int), np.full(len(q), 9.0)
        for k in range(3):  # die Seite, auf deren einer Hälfte Luft ist: An den Fugen liegt der Punkt sonst auf zwei Seiten zugleich
            a, b = mitte.copy(), mitte.copy(); a[:, k] = n[:, k] - 1; b[:, k] = n[:, k]; va, vb = self.an(a) > 0, self.an(b) > 0; weg = np.abs(q[:, k] - n[:, k]) + (va == vb) * 1.0; s = weg < nah; nah[s] = weg[s]; achse[s] = k; c[s] = np.where(va[:, None], a, b)[s]
        stoff = self.an(c); w = q - np.floor(q); oben = achse == 1; frei = self.an(c + (0, 1, 0)) == 0
        u = np.where(achse == 0, 1 - w[:, 2], w[:, 0]); t = np.where(oben, w[:, 2], 1 - w[:, 1]); x, y = (np.clip((k * 48).astype(int), 0, 47) for k in (u, t)); lab = np.zeros((len(q), 3)); zufall = (c[:, 0] * 7 + c[:, 1] * 5 + c[:, 2] * 13 + (c[:, 0] * c[:, 2]) % 5)
        for name, nr in NUMMER.items():
            s = stoff == nr
            if not s.any(): continue
            if name == "wasser": lab[s] = oklab(rgb("#3c9fc6")); w_ = noise(q[s] @ matrix(33) * (0.55, 1, 2.2), 0.8, 2, seed=4); lab[s, 0] += 0.075 * stufe(w_, 0.56, 0.60) + 0.06 * stufe(w_, 0.66, 0.70) - 0.05 * stufe(w_, 0.40, 0.36); continue  # Lichtflecken quer zum Blick
            for wo, bild_ in ((s & oben, STOFFE[name][0]), (s & ~oben, STOFFE[name][1])):
                if name == "gras" and bild_ == "grass_side": unten = wo & ~frei; b = blockbild("dirt"); lab[unten] = b[zufall[unten] % len(b), y[unten], x[unten]]; wo = wo & frei
                b = blockbild(bild_); lab[wo] = b[zufall[wo] % len(b), y[wo], x[wo]]
        lab[stoff == NUMMER["laub"], 0] += 0.07; d = (v - 0.66) * 0.62; lab[:, 0] = np.clip(lab[:, 0] + np.where(d > 0, 0.1 * d, d), 0, 1); lab[:, 1:] *= (1 + np.clip(d, -0.2, 0.2) * 0.9)[:, None]; lab[:, 2] += np.clip(d, -0.3, 0.1) * 0.06
        return lab


def vor(x, z): return 0.545 * x + 0.839 * z  # Blöcke zum Betrachter hin
def quer(x, z): return 0.839 * x - 0.545 * z  # Blöcke nach rechts


def land(hoehe, stoff=lambda x, z: "gras", baeume=(), hinten=9, breit=17, tief=17):
    """Land aus Säulen. hoehe(x, z) = oberster Block, stoff(x, z) = Oberfläche, hinten = so viele Blöcke hinter der Mitte endet es (Horizont). baeume = (quer, vor, Höhe des Stamms, Art)."""
    x, z = np.arange(-breit, breit), np.arange(-tief, tief); h = np.array([[int(round(hoehe(a, b))) for b in z] for a in x]); unten = h.min() - 3; feld = np.zeros((len(x), h.max() - unten + 12, len(z)), int)
    for i, a in enumerate(x):
        for k, b in enumerate(z):
            if vor(a, b) < -hinten: continue
            t = h[i, k] - unten; s = stoff(a, b); feld[i, :t, k] = NUMMER["erde" if s in ("gras", "weg") else s]; feld[i, t, k] = NUMMER[s]
    for q, v, hoch, art in baeume:
        a, b = round(0.839 * q + 0.545 * v), round(0.839 * v - 0.545 * q); i, k = a + breit, b + tief; g = h[i, k] - unten + 1; feld[i, g:g + hoch, k] = NUMMER["stamm"]
        for dy, r in enumerate((1.5, 2.3, 1.5, 0.5), -1):  # runde Krone wie im Spiel: in der Mitte am breitesten
            for da in range(-2, 3):
                for db in range(-2, 3):
                    if np.hypot(da, db) <= r and 0 <= i + da < len(x) and 0 <= k + db < len(z) and 0 <= g + hoch + dy < feld.shape[1] and feld[i + da, g + hoch + dy, k + db] == 0: feld[i + da, g + hoch + dy, k + db] = NUMMER[art]
    return Welt(feld, (-breit, unten, -tief))


def aufnahme(modell, zoom=1.0, mitte=(0, 0), umriss=0.006, blick=BLICK):
    """Modell mit der festen Kamera auf die ganze Karte: (Farbe linear, Deckung). mitte = Verschiebung in Kartenmaßen (x bis 16/9, y bis 1)."""
    k = 1.12 / zoom; n = B * AA; m = matrix(blick["yaw"], blick["pitch"], blick.get("roll", 0)).T; auge = 7.0
    def sichtbar(teil):  # über und unter der Karte ist nichts: spart ein Drittel der Zeit
        def f(p): q = p @ m; return np.where(np.abs(q[:, 1] * auge / (auge - q[:, 2]) + mitte[1] * k * 9 / 16) < k * 9 / 16 * 1.1, teil(p), 9)
        return f
    a = np.asarray(photo([(sichtbar(teil), werkstoff) for teil, werkstoff in modell], None, n, zoom=zoom, shift=(mitte[0] * k * 9 / 16, mitte[1] * k * 9 / 16), outline=umriss, shadow=0.0, aa=1, **blick), float) / 255; o = (n - H * AA) // 2  # verkleinert wird erst die fertige Karte
    a = a[o:o + H * AA]; return to_linear(a[..., :3]), a[..., 3]


def flaeche(): x = (np.arange(B * AA) + 0.5) / (B * AA) * 2 - 1; y = 1 - (np.arange(H * AA) + 0.5) / (H * AA) * 2; return np.meshgrid(x * B / H, y)


def ort(q, v, j, mitte):
    """Wo ein Punkt des Lands auf der Karte liegt: q Blöcke rechts der Mitte, v Blöcke davor, j = Höhe (die Oberkante eines Blocks auf Höhe 0 ist 1)."""
    p = matrix(0, BLICK["pitch"], 0) @ (np.array([q, j, v], float) * S); k = 7 / (7 - p[2]) / 1.12 * B / H; return np.array([p[0] * k + mitte[0], p[1] * k + mitte[1]])


def blumen(c, x, y, orte, farben, gross=0.020):
    """Grasbüschel mit Blüten als kleine Tupfer: links oben hell, unten dunkler Fuß."""
    for i, o in enumerate(orte):
        for k, (dx, dy) in enumerate(((0, 0), (0.055, -0.012), (-0.045, 0.014))[:1 + (i * 7 + 2) % 3]):
            g = gross * (1.0, 0.8, 0.72)[k]; u, v = x - o[0] - dx, y - o[1] - dy; stiel = np.maximum(np.abs(u) - 0.18 * g, np.abs(v - 0.6 * g) - 1.1 * g); d = np.sqrt(u ** 2 + (v - 2.0 * g) ** 2) - g; hell = np.sqrt((u + 0.25 * g) ** 2 + (v - 2.25 * g) ** 2) - 0.55 * g; f0 = farben[(i + k) % len(farben)]
            c = auflegen(c, to_linear(np.array(rgb("#2c5a26"))), maske(np.minimum(stiel, np.sqrt(u ** 2 + (v * 1.8) ** 2) - 0.9 * g), 1.4)); c = auflegen(c, to_linear(np.array(rgb(f0))) * 0.62, maske(d, 1.4)); c = auflegen(c, to_linear(np.array(rgb(f0))), maske(hell, 1.4))
    return c


def stand(c, x, y, fuss, r): return c * (1 - 0.6 * stufe(np.hypot((x - fuss[0] - 0.4 * r) / r, (y - fuss[1]) / (0.4 * r)), 1.0, 0.7)[..., None])  # dunkler Fleck, wo etwas Dünnes im Boden steckt


def fahne(c, x, y, fuss, hoch, breit, farben, phase=0.0, zipfel=0.35):
    """Fahne im Wind: Mast mit Knauf, das Tuch weht nach rechts, in Falten hell und dunkel, hinten eingeschnitten."""
    c = stand(c, x, y, fuss, 0.055); u, v = x - fuss[0], y - fuss[1]; mast = np.maximum(np.abs(u) - 0.014, np.maximum(-v, v - hoch)); c = auflegen(c, treppe(["#2a1712", "#7a5030", "#d0a068"], np.clip(0.5 - u / 0.028, 0, 1)), maske(mast, 1.4)); c = auflegen(c, to_linear(np.array(rgb("#f0c04a"))), maske(np.sqrt(u ** 2 + (v - hoch) ** 2) - 0.026, 1.4))
    t = np.clip(u / breit, 0, 1); welle = 0.035 * np.sin(t * 6.5 + phase) * t ** 0.6 * (breit / 0.4); w = v - hoch + 0.03 - welle; tuch = 0.44 * breit * (1 - 0.18 * t); ende = u - breit * (1 - zipfel * (1 - np.abs(w + tuch / 2) / (tuch / 2 + 1e-6)).clip(0, 1)); falte = 0.52 + 0.40 * np.cos(t * 6.5 + phase + 0.5) - 0.10 * t
    return auflegen(auflegen(c, to_linear(np.array(rgb(farben[0]))) * 0.5, maske(np.maximum(np.maximum(np.maximum(w, -w - tuch), ende), -u) - 0.010, 1.4)), treppe(farben, np.clip(falte, 0, 1)), maske(np.maximum(np.maximum(np.maximum(w, -w - tuch), ende), -u + 0.010), 1.4))


def feuer(c, x, y, fuss, gross, phase=0):
    """Flamme in vier Tönen mit klaren Rändern."""
    for farbe, q in (("#c8320c", 1.0), ("#f47a12", 0.76), ("#ffc23a", 0.52), ("#fff2b0", 0.28)): c = auflegen(c, to_linear(np.array(rgb(farbe))), maske(zungen([[(fuss[0] + dx * q * gross, fuss[1] + 0.05 * gross, 0.17 * w * q * gross), (fuss[0] + (dx * 1.3 + 0.04) * q * gross, fuss[1] + 0.35 * h * q * gross, 0.13 * w * q * gross), (fuss[0] + (dx + 0.10 * np.sin(phase + h * 9)) * q * gross, fuss[1] + h * q * gross, 0.004)] for dx, h, w in ((0, 1.0, 1.0), (-0.12, 0.62, 0.75), (0.13, 0.72, 0.75))], x, y, 0.05 * gross), 1.4))
    return c


def glimmen(c, x, y, wo, weit, farbe, kraft=1.0): d = ((x - wo[0]) ** 2 + ((y - wo[1]) * 1.2) ** 2) / weit ** 2; l = to_linear(np.array(rgb(farbe))) * (kraft * np.exp(-d))[..., None]; return c * (1 + 5 * l) + 0.10 * l


def ikone(name, x, y, hoch, rot=False):
    """Haus aus assets/icons oder ganzer Mensch (march/) aus der Vorschau, Mitte bei (x, y), hoch = Kantenlänge in Kartenmaßen (2 = ganze Höhe). rot = Stoff in der Farbe der Eberleute."""
    b = Image.open(os.path.join(PROBE if name.startswith("march/") else os.path.join(ASSETS, "icons"), name + ".png")).convert("RGBA"); n = max(2, round(hoch / 2 * H * AA)); b = b.resize((n, n), Image.LANCZOS)
    a = np.asarray(b, float) / 255; lab = oklab(a[..., :3])
    if rot: ton = np.degrees(np.arctan2(lab[..., 2], lab[..., 1])); bunt = np.hypot(lab[..., 1], lab[..., 2]); w = stufe(bunt, 0.055, 0.095) * stufe(np.abs(((ton + 100) + 180) % 360 - 180), 48, 30); z = np.radians(29); lab = lab + (np.stack([lab[..., 0] * 1.04 + 0.03, bunt * 1.05 * np.cos(z), bunt * 1.05 * np.sin(z)], -1) - lab) * w[..., None]
    farbe = np.zeros((H * AA, B * AA, 3)); deckung = np.zeros((H * AA, B * AA)); l = round((x * H / B + 1) / 2 * B * AA - n / 2); o = round((1 - y) / 2 * H * AA - n / 2); l0, o0 = max(l, 0), max(o, 0); r, u = min(l + n, B * AA), min(o + n, H * AA)
    farbe[o0:u, l0:r] = np.clip(to_linear(from_oklab(lab)), 0, 1)[o0 - o:u - o, l0 - l:r - l]; deckung[o0:u, l0:r] = a[o0 - o:u - o, l0 - l:r - l, 3]; return farbe, deckung


def haus(c, name, x, y, hoch, rot=False):
    """Haus auf den Boden stellen: erst sein Schatten nach rechts hinten, dann das Haus."""
    farbe, deckung = ikone("buildings/" + name, x, y, hoch, rot); a, b = flaeche(); voll = deckung > 0.5; links, rechts, fuss = a[voll].min(), a[voll].max(), b[voll].min(); w = rechts - links
    dunkel = 0.5 * stufe(np.hypot((a - (links + rechts) / 2 - 0.12 * w) / 0.54, (b - fuss - 0.17 * w) / 0.17) / w, 1.06, 0.88); return auflegen(c * (1 - dunkel[..., None] * (1.0, 0.92, 0.75)), farbe, deckung)


def krieger(c, wer, fuss, gross, stimmung_=None):
    """Ein ganzer Mensch im Schritt nach rechts (aufnahme.py march/…), die Sohlen bei fuss, gross = so hoch ist er in Kartenmaßen: erst sein Schatten nach rechts hinten, dann er."""
    pfad = os.path.join(PROBE, "march", wer + ".png")
    if not os.path.exists(pfad): import aufnahme as foto; foto.fotografieren(["march/" + wer]); foto.ausarbeiten()
    hoch = gross * 4.4 / 1.59; f_, d = ikone("march/" + wer, fuss[0], fuss[1] + 0.181 * hoch, hoch, rot=True)  # das Foto ist 4,4 Blöcke breit, von schräg oben ist er noch 1,59 hoch, die Sohlen liegen 0,181 unter der Mitte
    x, y = flaeche(); dunkel = 0.55 * stufe(np.hypot((x - fuss[0] - 0.10 * gross) / (0.40 * gross), (y - fuss[1] - 0.015) / (0.12 * gross)), 1.05, 0.55)
    return auflegen(c * (1 - dunkel[..., None] * (1.0, 0.92, 0.75)), f_ if not stimmung_ else 0.35 * f_ + 0.65 * stimmung(f_, *stimmung_), d)


def himmel(x, y, farben, sonne=None):
    """Verlauf von unten (Horizont) nach oben, dazu Sonne oder Mond: (x, y, Halbmesser, Kern, Schein)."""
    c = treppe(farben, np.clip((y + 0.35) / 1.35, 0, 1))
    if sonne: a, b, r, kern, schein_ = sonne; d = np.sqrt((x - a) ** 2 + (y - b) ** 2); s = to_linear(np.array(rgb(schein_))); c = c + (s - c) * (0.75 * np.exp(-np.clip(d - r, 0, None) / (r * 1.5)))[..., None]; c = auflegen(c, np.broadcast_to(to_linear(np.array(rgb(kern))), c.shape), maske(d - r, 2))
    return c


def wolke(c, x, y, mitte, gross, farben, seed=0):
    """Haufenwolke aus Ballen, jeder links oben hell und rechts unten im Schatten, unten flach."""
    r = np.random.default_rng(seed); m0 = maske(mitte[1] - 0.15 * gross - y, 2)
    for a, b, q in ((-0.62, -0.02, 0.24), (0.70, -0.02, 0.22), (-0.30, 0.10, 0.34), (0.38, 0.08, 0.32), (0.04, 0.20, 0.40), (-0.08, -0.06, 0.30), (0.30, -0.10, 0.24), (-0.44, -0.10, 0.20)):
        a, b, q = a + r.uniform(-0.05, 0.05), b + r.uniform(-0.03, 0.03), q * r.uniform(0.92, 1.08); dx, dy = (x - mitte[0]) / gross - a, (y - mitte[1]) / gross - b; t = np.clip(0.60 + (dy - 0.55 * dx) / q * 0.50, 0, 1); c = auflegen(c, treppe(farben, t), maske((np.sqrt(dx * dx + dy * dy) - q) * gross, 2) * m0)
    return c


def ferne(c, x, y, grund, hoch, farbe, dunst, seed, block=0.06):
    """Hügel weit hinten, in flachen Stufen wie das Land des Spiels, oben ein heller Rand, nach unten im Dunst. Hier und da steht ein Stück Wald. Hohe schmale Stufen wären eine Stadt."""
    r = np.random.default_rng(seed); n = int(4.2 / block); i = np.arange(n); h = hoch * (0.55 + 0.32 * np.sin(i * block * 1.7 + seed) + 0.13 * np.sin(i * block * 3.9 + seed * 2.1)); h = grund + np.round(h / (block * 0.45)) * block * 0.45
    s = np.clip(((x + 2.1) / block).astype(int), 0, n - 1); f_ = y - h[s]; a, b = (oklab(rgb(k)) for k in (farbe, dunst)); wald = np.full(x.shape, 9.0)
    for k in r.choice(n - 6, 5, replace=False):
        for q in range(r.integers(3, 7)): g = r.uniform(0.022, 0.042); wald = np.minimum(wald, np.sqrt((x + 2.1 - (k + q * 0.62) * block) ** 2 + ((y - h[min(k + int(q * 0.62), n - 1)] - g * 0.5) / 1.25) ** 2) - g)
    for f0, dunkel in ((wald, 0.05), (f_, 0.0)): t = np.clip((h[s] + 0.06 - y) / (hoch + 0.15), 0, 1); lab = a + (b - a) * t[..., None]; lab[..., 0] += 0.045 * stufe(-f0, 0.020, 0.010) * (dunkel == 0) - dunkel; c = auflegen(c, to_linear(from_oklab(lab)), maske(f0, 1.3))
    return c


def mond(c, x, y, wo, r, farbe="#f6f0da", schein_="#7f95d8"):
    """Voller Mond mit drei flachen Kratern. Nie eine Sichel: Neben Sternen wird daraus ein Zeichen, das auf Fahnen steht."""
    d = np.sqrt((x - wo[0]) ** 2 + (y - wo[1]) ** 2); c = c + (to_linear(np.array(rgb(schein_))) - c) * (0.55 * np.exp(-np.clip(d - r, 0, None) / (r * 1.3)))[..., None]; hell = to_linear(np.array(rgb(farbe))); c = auflegen(c, hell, maske(d - r, 1.8))
    for a, b, q in ((-0.30, 0.25, 0.24), (0.32, 0.02, 0.17), (-0.05, -0.42, 0.20)): c = auflegen(c, hell * 0.74, maske(np.sqrt((x - wo[0] - a * r) ** 2 + (y - wo[1] - b * r) ** 2) - q * r, 1.8))
    return c


def stimmung(c, licht, schatten): t = np.clip((c @ (0.3, 0.6, 0.1)) ** 0.5, 0, 1)[..., None]; a, b = (to_linear(np.array(rgb(k))) for k in (schatten, licht)); return c * (a + (b - a) * t) / 0.80


def fertigstellen(name, c):
    """Ecken rund wie bei den Fähigkeiten, verkleinern, speichern."""
    x, y = flaeche(); r = 0.13; q = np.maximum(np.abs(np.stack([x, y], -1)) - (B / H - r, 1 - r), 0); a = maske(np.sqrt((q ** 2).sum(-1)) - r, 1.2); c = np.clip(c, 0, 1) * a[..., None]; k = lambda t: t.reshape(H, AA, B, AA, -1).mean((1, 3)); a = k(a); c = k(c) / np.maximum(a, 1e-6)
    b = Image.fromarray((np.concatenate([to_srgb(np.clip(c, 0, 1)), a], -1) * 255 + 0.5).astype(np.uint8), "RGBA"); b.save(_ziel("icons/" + name) if B == 640 else os.path.join(PROBE, name.split("/")[1] + ".png"), optimize=True); return b


TAG = ["#e6f4f4", "#a9d8f2", "#5aa6e4", "#2f78c8"]
ABEND = ["#ffe2a8", "#ffb870", "#d9809a", "#6a5aa8"]
NACHT = ["#4a4a88", "#2c3470", "#182250", "#0c1434"]
WEISS = ["#a9bcd8", "#d3e0ee", "#ffffff", "#fffdf6"]
GLUTWOLKE = ["#8a6aa0", "#e09a98", "#ffd8a8", "#fff0c8"]
ROT, BLAU = ["#4e0e12", "#a8201e", "#e0402e", "#ff8c6a"], ["#14235e", "#1f48b0", "#3a72e2", "#92b8ff"]


def sommer(x, y, seed, wolken, sonne=None):
    """Heller Tag: Himmel, Wolken, zwei Reihen Hügel."""
    c = himmel(x, y, TAG, sonne)
    for i, (a, b, g) in enumerate(wolken): c = wolke(c, x, y, (a, b), g, WEISS, seed + i)
    c = ferne(c, x, y, -0.02, 0.34, "#8fbcc4", "#cde8ea", seed); return ferne(c, x, y, -0.14, 0.32, "#69a67c", "#acd2a8", seed + 5)


def endless_peaceful():
    """Endlose Welt, friedlich: eine Hütte am Teich neben einem großen Baum, Sonne, Blumen, kein Gegner."""
    x, y = flaeche(); c = sommer(x, y, 3, ((-0.05, 0.70, 0.40), (1.42, 0.74, 0.26)), (-1.28, 0.66, 0.14, "#fffbe4", "#fff0b0")); m = (0, -0.62)
    teich = lambda a, b: ((quer(a, b) - 2.4) / 3.3) ** 2 + ((vor(a, b) - 2.7) / 1.9) ** 2 < 1; ufer = lambda a, b: ((quer(a, b) - 2.4) / 4.6) ** 2 + ((vor(a, b) - 2.7) / 2.9) ** 2 < 1
    boden = land(lambda a, b: 0, lambda a, b: "wasser" if teich(a, b) else "sand" if ufer(a, b) else "gras", [(5.2, -3.4, 2, "laub")], 5.0)
    c = auflegen(c, *aufnahme([(boden, boden)], 1.0, m)); c = haus(c, "hut", -0.66, -0.10, 1.36)
    return fertigstellen("modes/endless_peaceful", blumen(c, x, y, [ort(q, v, 1, m) for q, v in ((-2.4, 4.3), (1.4, -1.4), (-0.6, -2.6), (3.0, -2.4))], ["#ff5a4a", "#ffd23e", "#fff6e0"], 0.026))


def endless():
    """Endlose Welt: ein Weg über Hügel hinter Hügeln, links Tag, rechts Nacht. Der Gegner ist da."""
    x, y = flaeche(); nacht = stufe(x + 0.25 * y, -0.25, 0.70)[..., None]; hell = wolke(himmel(x, y, TAG, (-1.12, 0.60, 0.17, "#fffbe4", "#ffe9a0")), x, y, (-0.42, 0.68), 0.34, WEISS, 1); dunkel = mond(himmel(x, y, NACHT), x, y, (1.12, 0.62), 0.15)
    for a, b, q in ((0.58, 0.82, 0.014), (0.80, 0.46, 0.011), (1.50, 0.84, 0.014), (1.60, 0.44, 0.011), (0.44, 0.58, 0.010), (1.34, 0.36, 0.010)): dunkel = auflegen(dunkel, to_linear(np.array(rgb("#f4f0d8"))), maske(np.sqrt((x - a) ** 2 + (y - b) ** 2) - q, 1.6))
    for g, h, k, t1, t2, n1, n2 in ((0.18, 0.20, 2, "#9fcbd8", "#d6ecf0", "#5a70b0", "#8c9ed0"), (0.05, 0.22, 5, "#7cb2b8", "#bfe0de", "#4a62a0", "#7890c0"), (-0.10, 0.24, 8, "#5c9e80", "#a6d0b4", "#3c5488", "#6480a8"), (-0.26, 0.28, 12, "#4a8c52", "#8cbe80", "#2f4a6c", "#507090")):
        hell, dunkel = ferne(hell, x, y, g, h, t1, t2, k), ferne(dunkel, x, y, g, h, n1, n2, k)
    m = (0, -0.92); boden = land(lambda a, b: 0, lambda a, b: "weg" if abs(quer(a, b) - 0.6 - 1.4 * np.sin(vor(a, b) * 0.55 + 2.2)) < 1.1 else "gras", [], 4.6); vorn = aufnahme([(boden, boden)], 1.0, m)
    hell, dunkel = (haus(haus(auflegen(c, *vorn), "hut", -0.88, -0.30, 1.16), "barracks", 1.06, -0.12, 1.26, rot=True) for c in (hell, dunkel))
    return fertigstellen("modes/endless", fackel(hell * (1 - nacht) + stimmung(dunkel, "#a4b2ee", "#1c2664") * nacht, x, y, (0.46, -0.52), 0.34))


def normal():
    """Normal: links dein Hauptlager, rechts das des Gegners, dazwischen gekreuzte Schwerter."""
    x, y = flaeche(); c = sommer(x, y, 6, ((-0.62, 0.74, 0.32), (0.72, 0.76, 0.28))); m = (0, -0.56)
    boden = land(lambda a, b: 1 if abs(quer(a, b)) > 3.4 else 0, lambda a, b: "weg" if abs(quer(a, b)) < 2.2 else "gras", [], 5.6)
    c = auflegen(c, *aufnahme([(boden, boden)], 1.0, m)); c = haus(c, "storehouse", -1.06, -0.04, 1.40); c = haus(c, "storehouse", 1.06, -0.04, 1.40, rot=True)
    return fertigstellen("modes/normal", auflegen(c, *aufnahme([t for w, z in ((40, 0.0), (-40, 0.30)) for t in f.versetzen(f.schwert(), (0, 0, z), w, 1.0, 1.5)], 0.50, (0, -0.12), 0.007, dict(yaw=0, pitch=4))))


def fast():
    """Schnell: ein großes Stundenglas fegt durch das Dorf, die Fahnen knattern, der Wind zieht Striche."""
    x, y = flaeche(); c = sommer(x, y, 9, ((-0.50, 0.74, 0.30), (1.46, 0.66, 0.24))); m = (0, -0.56)
    boden = land(lambda a, b: 0, lambda a, b: "weg" if abs(vor(a, b) - 2.8) < 1.3 else "gras", [], 5.6); c = auflegen(c, *aufnahme([(boden, boden)], 1.0, m)); c = haus(c, "hut", -0.98, -0.10, 1.32)
    c = fahne(c, x, y, (-0.34, -0.34), 1.02, 0.48, BLAU, 0.6); c = fahne(c, x, y, (1.04, -0.40), 1.04, 0.44, BLAU, 2.2)
    linien = [[(a + (b - a) * t, h + 0.05 * np.sin(t * 3 + a), d * t ** 0.8 + 0.001) for t in np.linspace(0, 1, 14)] for a, b, h, d in ((-0.52, 0.16, 0.26, 0.030), (-0.70, 0.04, -0.06, 0.036), (-0.46, 0.06, -0.40, 0.028))]; c = auflegen(c, to_linear(np.array(rgb("#f6fcff"))), 0.9 * maske(zungen(linien, x, y, 0.004), 1.6))
    uhr = f.stundenglas(["#174a66", "#3a88a8", "#9adbe8", "#dcf6fa", "#ffffff"], ["#8a4a12", "#d8861e", "#ffc23c", "#ffe48a", "#fff8d8"])
    return fertigstellen("modes/fast", auflegen(c, *aufnahme(uhr, 0.50, (0.38, 0.0), 0.007, dict(yaw=-12, pitch=10, roll=-14))))


def long():
    """Lang: Der Weg steigt über Stufen von der Hütte über das Steinhaus bis zur Burg, hinten geht die Sonne unter."""
    x, y = flaeche(); c = himmel(x, y, ABEND, (-0.62, 0.40, 0.19, "#fff6cc", "#ffd070")); c = wolke(c, x, y, (-1.30, 0.70), 0.34, GLUTWOLKE, 5); c = wolke(c, x, y, (0.16, 0.76), 0.28, GLUTWOLKE, 7); c = ferne(c, x, y, -0.02, 0.32, "#b87c8c", "#f0b48c", 5); c = ferne(c, x, y, -0.16, 0.30, "#7c6a78", "#c89a80", 9); m = (0, -0.70)
    stufen = lambda a, b: sum(quer(a, b) > k for k in (-3.4, -1.8, 2.6, 4.0)); boden = land(stufen, lambda a, b: "weg" if abs(vor(a, b) - 2.6 - 0.8 * np.sin(quer(a, b) * 0.5)) < 1.0 else "gras", [], 5.0)
    c = auflegen(c, *aufnahme([(boden, boden)], 1.0, m)); c = haus(c, "hut", -1.18, -0.32, 1.00); c = haus(c, "stone_house", -0.16, -0.10, 1.16); c = haus(c, "castle", 1.02, 0.26, 1.42); vorn = stufe(y + 0.2 * x, 0.5, -0.4)[..., None]
    return fertigstellen("modes/long", c * (1 - 0.7 * vorn) + 0.7 * vorn * stimmung(c, "#ffe2b8", "#7a5684"))


def fackel(c, x, y, fuss, gross, phase=0.0):
    """Fackel im Boden: Stiel, Korb und Flamme, ringsum wird das Land warm."""
    c = glimmen(c, x, y, (fuss[0], fuss[1] + 1.2 * gross), 1.9 * gross, "#ff9a3c", 0.55); c = stand(c, x, y, fuss, 0.22 * gross); u, v = x - fuss[0], y - fuss[1]; stiel = np.maximum(np.abs(u) - 0.045 * gross, np.abs(v - 0.5 * gross) - 0.5 * gross); korb = np.maximum(np.abs(u) - (0.09 + 0.35 * (v / gross - 0.92)).clip(0.05, 0.2) * gross, np.abs(v - 1.0 * gross) - 0.11 * gross)
    c = auflegen(c, to_linear(np.array(rgb("#24110c"))), maske(np.minimum(stiel, korb) - 0.010, 1.4)); c = auflegen(c, treppe(["#4a2616", "#9a5a30", "#e0a060"], np.clip(0.55 - u / (0.10 * gross), 0, 1)), maske(np.minimum(stiel, korb), 1.4)); return feuer(c, x, y, (fuss[0], fuss[1] + 1.05 * gross), gross, phase)


@functools.cache  # für alle drei Grade dieselbe, sie kostet am meisten Zeit
def wiese(mitte):
    boden = land(lambda a, b: 0, lambda a, b: "weg" if abs(vor(a, b) - 2.6 + 0.16 * (quer(a, b) + 3)) < 1.15 and quer(a, b) < 5 else "gras", [], 4.2); return aufnahme([(boden, boden)], 1.0, mitte)


def ansturm(farben, leute, tor=(1.20, 0.10, 1.26), stimmung_=None, sonne=None, wolken=WEISS, huegel=(), fackeln=(), fahnen=(), mond_=None):
    """Dein Tor rechts, von links marschieren Krieger darauf zu, ganz zu sehen: Ihre Zahl und das Licht sagen, wie schwer es wird. leute: (wer, quer, vor, wie hoch), hinten zuerst."""
    x, y = flaeche(); c = himmel(x, y, farben, sonne); c = mond(c, x, y, *mond_) if mond_ else c; m = (0, -0.56)
    for i, (a, b, g) in enumerate(((-0.95, 0.74, 0.34), (0.26, 0.78, 0.28))): c = wolke(c, x, y, (a, b), g, wolken, 3 + i)
    for i, (f1, f2) in enumerate(huegel): c = ferne(c, x, y, 0.16 - 0.15 * i, 0.34 - 0.04 * i, f1, f2, 4 + 3 * i)
    vorn = wiese(m); d = haus(auflegen(c, *vorn), "gate", *tor); c = d if not stimmung_ else auflegen(c, stimmung(d, *stimmung_), np.maximum(vorn[1], ikone("buildings/gate", *tor)[1]))
    for wo, phase in fahnen: c = fahne(c, x, y, wo, 1.20, 0.42, ROT, phase)
    for wo, g in fackeln: c = fackel(c, x, y, wo, g, wo[0] * 7)
    for wer, q, v, g in leute: c = krieger(c, wer, ort(q, v, 1, m), g, stimmung_)
    return c, x, y, m


def easy():
    """Leicht: ein einzelner Keulenkämpfer in der Morgensonne."""
    c, x, y, m = ansturm(TAG, [("clubman", -1.7, 2.7, 1.12)], sonne=(-1.30, 0.62, 0.15, "#fffbe4", "#fff0b0"), huegel=[("#8fbcc4", "#cde8ea"), ("#69a67c", "#acd2a8")])
    return fertigstellen("difficulties/easy", blumen(c, x, y, [ort(q, v, 1, m) for q, v in ((-5.2, 0.6), (-3.9, 4.4), (1.2, 4.6), (0.6, -1.0), (-2.8, -2.2))], ["#ff5a4a", "#ffd23e", "#fff6e0"], 0.026))


def medium():
    """Mittel: drei Krieger am Abend."""
    return fertigstellen("difficulties/medium", ansturm(ABEND, [("slinger", -4.0, 1.6, 0.94), ("spearman", 0.5, 1.7, 0.94), ("clubman", -1.9, 3.3, 1.08)], stimmung_=("#ffe2b8", "#6a4c80"), sonne=(0.74, 0.46, 0.17, "#fff6cc", "#ffd070"), wolken=GLUTWOLKE, huegel=[("#b87c8c", "#f0b48c"), ("#7c6a78", "#c89a80")], fahnen=[((-0.62, -0.30), 0.8)])[0])


def hard():
    """Schwer: ein ganzer Trupp mit Anführer in der Nacht, Fackel und Fahnen."""
    return fertigstellen("difficulties/hard", ansturm(["#b84a3c", "#742f54", "#332354", "#141034"], [("archer", -3.6, 0.3, 0.84), ("spearman", -0.6, 0.2, 0.84), ("slinger", -5.2, 2.2, 0.94), ("swordsman", 1.3, 2.0, 0.94), ("clubman", -3.6, 3.6, 1.02), ("leader", -1.2, 3.2, 1.14)], stimmung_=("#e0c8e4", "#3a2a66"), wolken=["#2a1c44", "#5a3058", "#a04c54", "#e08a68"], huegel=[("#5c2c50", "#94424a"), ("#33203e", "#6a3444")],
                         fackeln=[((0.66, -0.62), 0.32)], fahnen=[((-1.02, -0.22), 0.8), ((-0.02, -0.22), 2.4)], mond_=((0.88, 0.66), 0.14, "#f6e6d0", "#d86a5a"))[0])


ALLE = ["fast", "normal", "long", "endless", "endless_peaceful", "easy", "medium", "hard"]


if __name__ == "__main__":
    if "vorschau" in sys.argv: B, H, AA = 320, 180, 1
    for name in [a for a in ALLE if a in sys.argv[1:]] or ALLE: t = time.time(); globals()[name](); print(name, f"{time.time() - t:.0f} s", flush=True)
