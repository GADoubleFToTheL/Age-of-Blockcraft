"""Rauch über Öfen und Feuerstellen: vier gemalte Ballen in einem Bild (2 x 2, je 128 Bildpunkte). Aufruf: python3 tools/malen/rauch.py [datei.png]
Jeder Ballen ist aus wenigen Kugeln von Hand gesetzt: Wo zwei sich treffen, bleibt eine Falte stehen. Licht von links oben, Schatten kühl."""
import os
import sys

import numpy as np
from PIL import Image

from malkasten import N, noise, ramp, step

# x, y, Halbmesser in Teilen des Felds (y zeigt nach unten), dazu wie weit die Kugel nach vorn steht
BALLEN = [[(0.50, 0.50, 0.26, 0.00), (0.33, 0.38, 0.17, 0.02), (0.55, 0.30, 0.19, 0.00), (0.71, 0.45, 0.17, 0.02), (0.66, 0.64, 0.15, 0.05), (0.30, 0.60, 0.16, 0.05), (0.47, 0.68, 0.18, 0.08), (0.46, 0.47, 0.14, 0.16)],
          [(0.50, 0.52, 0.27, 0.00), (0.42, 0.31, 0.18, 0.01), (0.62, 0.35, 0.15, 0.04), (0.74, 0.55, 0.15, 0.03), (0.27, 0.48, 0.15, 0.03), (0.38, 0.68, 0.17, 0.07), (0.60, 0.67, 0.16, 0.06), (0.55, 0.50, 0.15, 0.15)],
          [(0.48, 0.52, 0.27, 0.00), (0.36, 0.33, 0.16, 0.03), (0.56, 0.32, 0.17, 0.01), (0.72, 0.40, 0.14, 0.03), (0.70, 0.60, 0.17, 0.04), (0.27, 0.54, 0.16, 0.04), (0.45, 0.70, 0.17, 0.07), (0.43, 0.50, 0.13, 0.17)],
          [(0.52, 0.50, 0.26, 0.00), (0.34, 0.35, 0.18, 0.02), (0.53, 0.28, 0.14, 0.03), (0.68, 0.36, 0.17, 0.01), (0.73, 0.57, 0.14, 0.05), (0.33, 0.60, 0.18, 0.05), (0.54, 0.69, 0.18, 0.06), (0.52, 0.48, 0.15, 0.14)]]
TREPPE = ["#6b6a84", "#8a8799", "#b0aab0", "#d2cbc4", "#ece5d9"]


def ballen(kugeln, seed):
    y, x = (np.mgrid[0:N, 0:N] + 0.5) / N; x = x + (noise(3, seed, 1) - 0.5) * 0.10; y = y + (noise(3, seed + 1, 1) - 0.5) * 0.10  # krumm wie von Hand
    vorn, licht, rand = np.full((N, N), -9.0), np.zeros((N, N)), np.full((N, N), -9.0)
    for kx, ky, r, vor in kugeln:
        d = np.hypot(x - kx, y - ky); hoch = np.sqrt(np.maximum(0, r * r - d * d)); z = np.where(d < r, hoch + vor, -9.0)
        hell = (-(x - kx) * 0.50 - (y - ky) * 0.74 + hoch * 0.45) / r  # Neigung der Kugel gegen das Licht
        licht = np.where(z > vorn, hell, licht); vorn = np.maximum(vorn, z); rand = np.maximum(rand, r - d)
    ganz = -(x - 0.5) * 0.75 - (y - 0.5) * 1.15  # der ganze Ballen hat eine helle und eine dunkle Seite
    wert = np.clip(licht * 0.42 + ganz * 0.62 + 0.34, 0, 1) * 4; stufe = np.floor(wert); wert = (stufe + step(wert - stufe, 0.30, 0.70)) / 4  # weiche Stufen statt eines glatten Verlaufs
    bild = np.dstack([ramp(np.clip(wert, 0, 1), TREPPE), step(rand, 0.0, 0.05)]); return bild.reshape(128, N // 128, 128, N // 128, 4).mean((1, 3))


if __name__ == "__main__":
    a, b, c, d = [ballen(k, 7 * i) for i, k in enumerate(BALLEN)]; ziel = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/effects/smoke.png")
    Image.fromarray(np.round(np.clip(np.vstack([np.hstack([a, b]), np.hstack([c, d])]), 0, 1) * 255).astype(np.uint8), "RGBA").save(ziel)
