"""Landkarten ohne Godot, dieselben Welten wie im Spiel (land3.py). Blau = Start, rot = Dorf des Gegners (erste Richtung), Licht von links oben.
python3 karten.py 1 2 3   speichert welt_1.png, welt_2.png, welt_3.png im aktuellen Ordner (720 x 720 Blöcke, Norden oben)
python3 karten.py         nennt für die Zahlen 1 bis 20 Ort und Landschaft des Gegner-Dorfs"""
import sys, numpy as np
from PIL import Image, ImageDraw
from land3 import world, enemy, WATER
COL = np.array([[116, 170, 80], [74, 98, 62], [220, 197, 143], [228, 236, 243], [70, 132, 158], [146, 142, 138]], float)
NAME = ['Wiese', 'Nadelwald', 'Sandland', 'Schnee', 'See', 'Fels']
def karte(seed, size=720, step=2):
    r = np.arange(-size // 2, size // 2, step); X, Z = np.meshgrid(r, r); H, land, d = world(seed, X, Z); wet = H < WATER
    img = COL[land].copy(); shore = (~wet) & (H <= WATER + 1) & (d['e'] > -0.3); img[shore] = COL[2]; img[wet] = COL[4]
    top = np.where(wet, WATER, H).astype(float); gz, gx = np.gradient(top, step)
    img *= (1 + np.clip((gx + gz) * -0.55, -0.42, 0.34))[..., None]; img *= (0.93 + 0.004 * np.clip(top, -5, 40))[..., None]
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)), H, land, wet
def dorf(seed):
    ex, ez = enemy(seed); X, Z = np.meshgrid(np.arange(ex - 24, ex + 25, 4), np.arange(ez - 24, ez + 25, 4)); H, land, d = world(seed, X, Z)
    c = np.bincount(land.ravel(), minlength=6); return ex, ez, NAME[int(c.argmax())], round(100 * c.max() / c.sum()), int(H.min()), int(H.max())
if __name__ == '__main__':
    for s in map(int, sys.argv[1:]):
        bild, *_ = karte(s); stift = ImageDraw.Draw(bild)
        for (x, z), farbe in (((0, 0), (40, 80, 220)), (enemy(s), (214, 36, 36))): stift.ellipse([(x + 360) / 2 - 5, (z + 360) / 2 - 5, (x + 360) / 2 + 5, (z + 360) / 2 + 5], fill=farbe, outline='white', width=2)
        bild.save(f'welt_{s}.png'); print(f'welt_{s}.png', flush=True)
    if len(sys.argv) == 1:
        for s in range(1, 21): print(s, dorf(s), flush=True)
