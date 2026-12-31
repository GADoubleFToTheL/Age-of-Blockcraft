"""So bricht ein Block auf, den die Figur abbaut: Stein reißt (cracks.png), Holz bekommt eine Kerbe (notch.png), Erde krümelt (crumbs.png).
python3 risse.py [Zielordner] malt alle drei neu nach assets/effects/ und prüft, wie viel die Risse wann bedecken.

Die Deckkraft eines Bildpunkts sagt, ab welchem Fortschritt er offen ist (0 = sofort, 1 = nie), so wächst der Bruch aus einem einzigen Bild (cracks.gdshader).
Seine Farbe sagt, wie hell es dort drinnen ist, halb = genau die Farbe des Materials; die gibt das Spiel dazu.

Risse: Die Linien sind von Hand gesetzt: Am Schlagpunkt bricht ein kantiges Stück an, aus seinen Ecken laufen fünf Brüche nach außen, gabeln sich und umschließen zum Schluss Stücke. Der Zufall zackt nur ihre Kanten.
Drinnen ist es dunkel wie in den Fugen des Steins, nie schwarz: Sonst liegen sie wie mit Tusche gezogen auf dem Block.
Alle vier Bildränder werden an denselben beiden Stellen gekreuzt (RAND), dadurch laufen die Risse um jede Kante des Blocks herum weiter.
"""
import os, sys
import numpy as np
from PIL import Image
import malkasten as mk

N, FEIN = 256, 4  # Bildpunkte, und so oft unterteilt wird gerechnet
TREPPE = [(0, 0), (0.15, 0.003), (0.35, 0.018), (0.55, 0.045), (0.75, 0.080), (0.95, 0.119), (1, 0.128)]  # Fortschritt, bedeckter Anteil
RAND = (0.24, 0.69)  # Strecke entlang jeder Kante: waagerecht von links, senkrecht von unten
a, b = RAND
# Punkte (x von links, y von oben), dann Zeit am Anfang und Ende, halbe Breite am Anfang und Ende in Bildpunkten
LINIEN = [
    # am Schlagpunkt bricht zuerst ein kantiges Stück an
    ([(0.500, 0.575), (0.450, 0.450), (0.555, 0.420)], 0.00, 0.12, 2.4, 2.4),
    ([(0.555, 0.420), (0.590, 0.520)], 0.44, 0.56, 2.2, 2.2),
    # aus seinen Ecken laufen fünf Brüche bis zum Rand
    ([(0.450, 0.450), (0.370, 0.390), (0.345, 0.250), (0.265, 0.170), (a, 0.0)], 0.08, 0.60, 3.6, 1.7),
    ([(0.500, 0.575), (0.590, 0.520), (0.690, 0.555), (0.745, 0.670), (0.880, 0.680), (1.0, 1 - a)], 0.09, 0.62, 3.4, 1.7),
    ([(0.555, 0.420), (0.600, 0.330), (0.705, 0.285), (0.670, 0.135), (b, 0.0)], 0.27, 0.66, 3.0, 1.6),
    ([(0.500, 0.575), (0.395, 0.615), (0.325, 0.705), (0.350, 0.825), (0.225, 0.900), (a, 1.0)], 0.17, 0.64, 3.4, 1.6),
    ([(0.500, 0.575), (0.525, 0.690), (0.615, 0.775), (0.595, 0.895), (b, 1.0)], 0.32, 0.68, 2.8, 1.6),
    # Gabeln
    ([(0.345, 0.250), (0.205, 0.300), (0.115, 0.235), (0.0, 1 - b)], 0.32, 0.68, 2.4, 1.5),
    ([(0.705, 0.285), (0.820, 0.350), (0.900, 0.270), (1.0, 1 - b)], 0.38, 0.70, 2.3, 1.5),
    ([(0.325, 0.705), (0.180, 0.690), (0.105, 0.795), (0.0, 1 - a)], 0.36, 0.70, 2.3, 1.5),
    # Seitenrisse, die im Block enden
    ([(0.265, 0.170), (0.155, 0.150), (0.115, 0.050)], 0.52, 0.80, 1.7, 0.5),
    ([(0.205, 0.300), (0.170, 0.430), (0.055, 0.480)], 0.48, 0.84, 1.9, 0.5),
    ([(0.820, 0.350), (0.850, 0.475), (0.945, 0.510)], 0.52, 0.84, 1.8, 0.5),
    ([(0.880, 0.680), (0.810, 0.790), (0.860, 0.915)], 0.52, 0.86, 1.8, 0.5),
    ([(0.595, 0.895), (0.480, 0.900), (0.430, 0.970)], 0.54, 0.86, 1.7, 0.5),
    ([(0.670, 0.135), (0.545, 0.115), (0.490, 0.035)], 0.52, 0.86, 1.7, 0.5),
    # zuletzt schließen sich Stücke um den Schlagpunkt
    ([(0.370, 0.390), (0.300, 0.505), (0.395, 0.615)], 0.56, 0.76, 2.0, 1.6),
    ([(0.600, 0.330), (0.725, 0.430), (0.690, 0.555)], 0.60, 0.80, 2.0, 1.6),
    ([(0.745, 0.670), (0.700, 0.765), (0.615, 0.775)], 0.66, 0.82, 1.8, 1.4),
    ([(0.525, 0.690), (0.440, 0.755), (0.350, 0.825)], 0.68, 0.86, 1.8, 1.4),
    ([(0.345, 0.250), (0.475, 0.255), (0.600, 0.330)], 0.70, 0.88, 1.8, 1.4),
    ([(0.300, 0.505), (0.170, 0.430)], 0.80, 0.94, 1.5, 1.0),
    ([(0.725, 0.430), (0.850, 0.475)], 0.80, 0.94, 1.5, 1.0),
    ([(0.475, 0.255), (0.545, 0.115)], 0.82, 0.96, 1.4, 1.0),
]
# Splitter, die ganz herausgebrochen sind: Ecken, Zeit
SPLITTER = [([(0.555, 0.420), (0.600, 0.330), (0.636, 0.405), (0.572, 0.468)], 0.80), ([(0.500, 0.575), (0.395, 0.615), (0.452, 0.660), (0.515, 0.640)], 0.86)]


def malen():
    n = N * FEIN; zeit = np.full((n, n), 9.0); wuerfel = np.random.default_rng(12); y, x = np.mgrid[0:n, 0:n] + 0.5
    def strich(p, q, von, bis, dick, duenn):  # dick, duenn: halbe Breite am Anfang und Ende, je links und rechts der Linie
        d = q - p; l2 = float(d @ d); weit = max(*dick, *duenn) + 2; lo, hi = np.maximum(np.minimum(p, q) - weit, 0).astype(int), np.minimum(np.maximum(p, q) + weit, n).astype(int); f = np.s_[lo[1]:hi[1], lo[0]:hi[0]]
        u, v = x[f] - p[0], y[f] - p[1]; h = np.clip((u * d[0] + v * d[1]) / l2, 0, 1); seite = (u * d[1] - v * d[0] > 0).astype(int)
        ab = np.hypot(u - h * d[0], v - h * d[1]) / (np.asarray(dick)[seite] * (1 - h) + np.asarray(duenn)[seite] * h); zeit[f] = np.minimum(zeit[f], np.where(ab < 1, von + (bis - von) * h + 0.30 * ab ** 2, 9.0))  # erst eine feine Linie, dann klafft sie
    for punkte, von, bis, dick, duenn in LINIEN:
        ecken = np.array(punkte) * n; fein = [ecken[0]]
        for p, q in zip(ecken[:-1], ecken[1:]):  # jede Strecke bekommt ein, zwei kleine Knicke, ihre Enden bleiben
            d = q - p; k = max(2, int(np.hypot(*d) / n / 0.055)); t = (np.arange(1, k) + wuerfel.uniform(-0.3, 0.3, k - 1)) / k
            fein += [p + d * s + np.array([-d[1], d[0]]) / np.hypot(*d) * wuerfel.uniform(-1, 1) * 0.006 * n for s in t] + [q]
        weg = np.concatenate([[0], np.cumsum([np.hypot(*(q - p)) for p, q in zip(fein[:-1], fein[1:])])]); weg /= weg[-1]
        breit = (dick + (duenn - dick) * weg)[:, None] * wuerfel.uniform(0.35, 1.55, (len(weg), 2)) * FEIN; breit[0], breit[-1] = dick * FEIN, duenn * FEIN  # beide Flanken zackig, jede für sich
        for i in range(len(weg) - 1): strich(fein[i], fein[i + 1], von + (bis - von) * weg[i], von + (bis - von) * weg[i + 1], breit[i], breit[i + 1])
    for ecken, wann in SPLITTER:
        p = np.array(ecken) * n; seite = [(q[0] - r[0]) * (y - r[1]) - (q[1] - r[1]) * (x - r[0]) > 0 for r, q in zip(p, np.roll(p, -1, 0))]
        innen = np.all(seite, 0) | ~np.any(seite, 0); zeit[innen] = np.minimum(zeit[innen], wann)
    klein = np.sort(zeit.reshape(N, FEIN, N, FEIN).transpose(0, 2, 1, 3).reshape(N, N, -1), -1)[..., FEIN * FEIN // 3]  # ein Drittel des Bildpunkts muss Riss sein
    # Die Reihenfolge steht, jetzt so auf den Fortschritt verteilen, dass die Bedeckung der Treppe folgt
    riss = klein < 9; rang = np.empty(riss.sum()); rang[np.argsort(klein[riss], kind="stable")] = (np.arange(len(rang)) + 0.5) / N ** 2
    wann, anteil = np.array(TREPPE).T; bild = np.full((N, N), 1.0); bild[riss] = np.interp(rang, anteil, wann); return np.uint8(np.round(bild * 255)), float(riss.mean())


# --- Kerbe und Krümel: gemalt in der Größe des Malkastens -----------------------------------------------------------------
y, x = (np.mgrid[0:mk.N, 0:mk.N] + 0.5) / mk.N


def fasern(wuerfel, viele, quer):  # senkrechte Fasern, quer = wo jede Stelle auf ihnen liegt (0..1): Nummer der Faser und die Lage darin (0..1)
    grenzen = np.concatenate([[0], np.cumsum(wuerfel.uniform(0.25, 1.0, viele))]); grenzen /= grenzen[-1]
    k = np.clip(np.searchsorted(grenzen, np.clip(quer, 0, 0.99999), "right") - 1, 0, viele - 1); return k, (quer - grenzen[k]) / (grenzen[k + 1] - grenzen[k])


# Späne, die noch in der Kerbe hängen: Mitte, oberes und unteres Ende (von der Bildmitte aus), halbe Breite, Neigung, ab welchem Fortschritt
SPAENE = [(0.41, -0.075, 0.085, 0.012, 0.018, 0.20), (0.565, -0.100, 0.050, 0.011, -0.020, 0.34), (0.485, 0.010, 0.170, 0.010, 0.012, 0.46), (0.285, -0.050, 0.070, 0.009, 0.026, 0.52), (0.70, -0.045, 0.105, 0.012, -0.026, 0.60),
          (0.35, 0.050, 0.225, 0.010, -0.016, 0.66), (0.615, 0.070, 0.265, 0.011, 0.020, 0.74), (0.18, -0.045, 0.050, 0.008, 0.020, 0.76), (0.82, -0.035, 0.060, 0.008, -0.018, 0.80)]


def kerbe():
    """Wie mit der Axt quer über die Fasern geschlagen: oben die Schattenseite, unten frisches, helles Holz, an beiden Rändern stehen Fasern ab."""
    wuerfel = np.random.default_rng(31); rand = np.clip(np.minimum(x, 1 - x) / 0.10, 0, 1)  # zum Bildrand hin glatt: Dort läuft die Kerbe um die Kante des Blocks weiter, sonst stünden an einer Ecke zwei Münder
    quer = x + (y - 0.5) * (0.16 * np.sin(x * 9.0 + 0.6) + 0.10 * np.sin(x * 23.0)) * rand  # keine Faser steht ganz gerade
    tal = y - 0.47 - 0.012 * np.sin(x * 7.0 + 1.0) - 0.006 * np.sin(x * 23.0); ab = np.abs(tal); zeit, hell = np.ones_like(x), np.ones_like(x)
    for unten, viele, hoch in ((False, 46, 0.19), (True, 58, 0.235)):
        k, u = fasern(wuerfel, viele, quer); lang = 0.004 + 0.085 * wuerfel.random(viele) ** 2.4; lang *= np.where(wuerfel.random(viele) < 0.35, -0.5, 1.0)
        zahn = lang[k] * (0.15 + 0.85 * np.where((wuerfel.random(viele) < 0.5)[k], 1 - u, u)) * rand; teil = (tal >= 0) == unten
        ton = wuerfel.uniform(-1, 1, viele)[k]; naht = np.exp(-(np.minimum(u, 1 - u) / 0.14) ** 2) * (wuerfel.random(viele) < 0.6)[k]
        hieb = (ab / 0.075 + 0.55 * np.sin(x * 5.0 + 2.0) + 0.25 * np.sin(x * 13.0)) % 1.0  # jeder Hieb hinterlässt eine eigene Fläche
        if unten: h = 0.45 + 0.72 * mk.smooth(ab, 0.0, 0.045) + 0.10 * ton - 0.26 * naht * mk.smooth(ab, 0.02, 0.06) - 0.20 * mk.smooth(hieb, 0.55, 1.0) * mk.smooth(ab, 0.03, 0.08)
        else: h = 0.17 + 0.22 * mk.smooth(ab, 0.0, 0.15) + 0.06 * ton - 0.08 * naht + 0.08 * mk.smooth(hieb, 0.6, 1.0)
        zeit = np.where(teil, 0.02 + 0.84 * np.clip((ab - zahn) / hoch + 0.30 * (2 * np.abs(x - 0.5)) ** 2, 0, 1.3) ** 1.35, zeit); hell = np.where(teil, h, hell)
    for mitte, von, bis, dick, neigung, wann in SPAENE:
        t = (y - 0.5 - von) / (bis - von); weg = x - (mitte + neigung * (t + 0.6 * t * t)); breit = dick * np.clip(np.minimum(t * 1.15, (1 - t) * 5.0), 0, 1) ** 0.8; drin = (t > 0) & (t < 1)
        hell = np.where(drin & (weg > 0) & (weg < breit * 2.6), hell * 0.58, hell); span = drin & (np.abs(weg) < breit)  # rechts daneben liegt sein Schatten
        hell = np.where(span, np.where(weg < breit * 0.1, 1.42, 1.12), hell); zeit = np.where(span, np.clip(zeit, wann, wann + 0.05), zeit)
    return zeit, hell


def kruemel():
    """Ein Loch aus Schollen, das nach außen wächst. Rundum brechen schon einzelne Krümel heraus, andere liegen darin."""
    wuerfel = np.random.default_rng(8); weg = lambda mitte, u: (u - mitte + 0.5) % 1 - 0.5; orte = mk.points(70, 21)
    nah, grenze, nr = mk.cells(orte, (1, 1), (mk.noise(6, 3) - 0.5) * 0.12, (mk.noise(6, 4) - 0.5) * 0.12); scholle = np.sqrt(np.clip(1 - (nah / 0.085) ** 2, 0, 1)) * wuerfel.uniform(0.4, 1.0, len(orte))[nr]
    fern = np.hypot(x - 0.5, y - 0.51) / 0.60 + (mk.noise(3, 11, 2) - 0.5) * 0.34; zeit = 0.03 + 1.02 * np.clip(fern, 0, 2) ** 1.25 + 0.16 * (scholle - 0.45) + wuerfel.uniform(-0.05, 0.05, len(orte))[nr] * mk.smooth(grenze, 0, 0.02)
    hoch = -0.55 * np.sqrt(np.clip(1.15 - fern, 0, 1)) + 0.17 * scholle
    for i in range(26):  # Löcher rundum: im goldenen Winkel verteilt, jedes anders kantig
        t = i * 2.399 + wuerfel.uniform(-0.3, 0.3); ab = wuerfel.uniform(0.22, 0.52); dx, dy = weg(0.5 + ab * np.cos(t), x), weg(0.5 + ab * np.sin(t), y); w = np.arctan2(dy, dx); r = wuerfel.uniform(0.016, 0.040)
        q = np.hypot(dx / wuerfel.uniform(0.8, 1.3), dy) / r * (1 + 0.16 * np.sin(3 * w + i) + 0.10 * np.sin(5 * w + 2 * i)); wann = 0.10 + 0.95 * max(ab - 0.18, 0) / 0.42 * wuerfel.uniform(0.6, 1.0)
        zeit = np.where(q < 1, np.minimum(zeit, wann + 0.06 * q), zeit); hoch = hoch - 0.10 * np.sqrt(np.clip(1 - q * q, 0, 1))
    korn = np.zeros_like(x)
    for i in range(46):
        dx, dy = weg(wuerfel.random(), x), weg(wuerfel.random(), y); w = np.arctan2(dy, dx); r = wuerfel.uniform(0.009, 0.020) * (1.6 if i % 5 == 0 else 1.0)
        q = np.hypot(dx / wuerfel.uniform(0.8, 1.25), dy) / r * (1 + 0.12 * np.sin(3 * w + i) + 0.08 * np.sin(4 * w + 2 * i)); korn = np.maximum(korn, np.where(q < 1, np.sqrt(np.clip(1 - q * q, 0, 1)) * r * 6 + 0.05, 0))
    hoch = hoch + korn; schatten = np.clip(np.roll(mk.blur(hoch, 0.004), (7, 7), (0, 1)) - hoch, 0, 1)
    return zeit, np.clip(0.66 + 1.0 * (mk.light(mk.blur(hoch, 0.0035), 5.0) - 0.5) - 0.8 * schatten + 0.20 * (korn > 0) + 0.10 * mk.smooth(x + y, 0.6, 1.4), 0.22, 1.5)


def bild_aus(zeit, hell, dunkel=(0.86, 0.90, 1.12)):  # dunkel wird kühl, hell warm; die Zeit bleibt über null, sonst füllt Godot die Farbe dort neu
    warm = np.clip(hell / 1.2, 0, 1)[..., None]; farbe = hell[..., None] * (np.array(dunkel) * (1 - warm) + np.array([1.04, 1.0, 0.92]) * warm) / 2
    ganz = np.dstack([np.clip(farbe, 0, 1), np.clip(zeit, 0.004, 1)]); return np.uint8(np.round(ganz.reshape(N, mk.N // N, N, mk.N // N, 4).mean((1, 3)) * 255))


if __name__ == "__main__":
    ziel = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/effects")
    bild, moeglich = malen()
    for name, fertig in (("cracks", np.dstack([np.full((N, N, 3), (44, 40, 41), np.uint8), np.maximum(bild, 1)])), ("notch", bild_aus(*kerbe(), (1.04, 0.92, 0.84))), ("crumbs", bild_aus(*kruemel()))):
        Image.fromarray(fertig, "RGBA").save(os.path.join(ziel, name + ".png"), optimize=True)
    print(f"gezeichnet {moeglich:.1%} der Fläche")
    for wann, soll in TREPPE[1:-1]:
        ist = float((bild < wann * 255).mean()); print(f"Fortschritt {wann:.2f}: {ist:.1%} bedeckt, gewünscht {soll:.1%}"); assert abs(ist - soll) < 0.005, "Treppe verfehlt: mehr oder dickere Linien nötig"
    oben, links = bild[0], bild[::-1, 0]
    for name, reihe in (("unten", bild[-1]), ("links", links), ("rechts", bild[::-1, -1])):  # Risse kreuzen jede Kante an denselben Stellen
        assert all(reihe[int(t * N) - 3:int(t * N) + 4].min() < 250 for t in RAND), f"am Rand {name} fehlt ein Riss"
