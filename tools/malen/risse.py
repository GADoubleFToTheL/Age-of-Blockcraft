"""Risse auf dem Block, den die Figur abbaut: assets/effects/cracks.png. python3 risse.py [Ziel.png] malt sie neu und prüft, wie viel sie wann bedecken.

Die Helligkeit eines Bildpunkts sagt, ab welchem Fortschritt er ein Riss ist (0 = sofort, 1 = nie), so wächst der Bruch aus einem einzigen Bild (cracks.gdshader).
Die Linien sind von Hand gesetzt: Am Schlagpunkt bricht ein kantiges Stück an, aus seinen Ecken laufen fünf Brüche nach außen, gabeln sich und umschließen zum Schluss Stücke. Der Zufall zackt nur ihre Kanten.
Alle vier Bildränder werden an denselben beiden Stellen gekreuzt (RAND), dadurch laufen die Risse um jede Kante des Blocks herum weiter.
"""
import os, sys
import numpy as np
from PIL import Image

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


if __name__ == "__main__":
    bild, moeglich = malen(); Image.fromarray(bild, "L").save(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/effects/cracks.png"), optimize=True)
    print(f"gezeichnet {moeglich:.1%} der Fläche")
    for wann, soll in TREPPE[1:-1]:
        ist = float((bild < wann * 255).mean()); print(f"Fortschritt {wann:.2f}: {ist:.1%} bedeckt, gewünscht {soll:.1%}"); assert abs(ist - soll) < 0.005, "Treppe verfehlt: mehr oder dickere Linien nötig"
    oben, links = bild[0], bild[::-1, 0]
    for name, reihe in (("unten", bild[-1]), ("links", links), ("rechts", bild[::-1, -1])):  # Risse kreuzen jede Kante an denselben Stellen
        assert all(reihe[int(t * N) - 3:int(t * N) + 4].min() < 250 for t in RAND), f"am Rand {name} fehlt ein Riss"
