"""Bogen hinter einer Klinge, die trifft: assets/effects/swing.png. python3 hieb.py [Ziel.png] malt ihn neu.

Das Bild liegt auf einem Stück Kreisring (SwingArc): links sitzt die Klinge, nach rechts läuft der Bogen aus, oben ist ihre Spitze, unten der Griff.
Gemalt ist er wie mit einem trockenen Pinsel: eine helle Kante an der Spitze, darunter ein paar Strähnen, jede mit eigener Länge.
"""
import os, sys
import numpy as np
from PIL import Image

B, H = 256, 128
# Strähnen: Höhe (0 = Griff, 1 = Spitze), halbe Breite, Länge, Kraft
STRAEHNEN = [(0.925, 0.030, 1.00, 1.00), (0.845, 0.040, 0.74, 0.62), (0.745, 0.050, 0.86, 0.50), (0.640, 0.045, 0.52, 0.56), (0.520, 0.055, 0.60, 0.36), (0.400, 0.045, 0.34, 0.34), (0.290, 0.050, 0.22, 0.22)]


def weich(von, bis, x): t = np.clip((x - von) / (bis - von), 0, 1); return t * t * (3 - 2 * t)


def malen():
    v, u = np.mgrid[0:H, 0:B] + 0.5; u /= B; v = 1 - v / H
    kraft = 0.34 * (1 - weich(0.0, 0.62, u)) * weich(0.10 + 0.9 * u, 0.55 + 0.6 * u, v) * (1 - weich(0.90, 0.965, v))  # der Schleier zwischen den Strähnen
    for hoch, breit, lang, stark in STRAEHNEN:
        mitte = hoch + 0.035 * u * (1 - hoch) * 4  # zum Ende hin laufen sie zur Spitze zusammen
        kraft = np.maximum(kraft, stark * np.exp(-((v - mitte) / (breit * (1 - 0.65 * u / lang).clip(0.2))) ** 2) * (1 - weich(0.25 * lang, lang, u)) ** 1.2)
    kraft *= weich(0.0, 0.035, u) * (1 - weich(0.965, 1.0, v)) * weich(0.0, 0.12, v)  # nirgends eine harte Kante des Netzes
    heiss = np.clip(kraft * 1.25, 0, 1)[..., None]; farbe = np.array([255, 214, 150]) * (1 - heiss) + np.array([255, 250, 234]) * heiss
    return np.dstack([farbe, kraft.clip(0, 1) * 255]).round().astype(np.uint8)


if __name__ == "__main__":
    Image.fromarray(malen(), "RGBA").save(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/effects/swing.png"), optimize=True)
