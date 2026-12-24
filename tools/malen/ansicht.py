"""Schnelle Ansicht von Block-Bildern ohne Spielstart.
ansicht.py <ordner mit png> <ausgabe.png>            alle Bilder: Wand aus gemischten Fassungen, rechts daneben dasselbe aus der Ferne
ansicht.py <ordner mit png> <ausgabe.png> stone …    genannte Bilder groß: 3 x 3 Blöcke in voller Größe, Relief, Ferne"""
import glob, os, sys
import numpy as np
from PIL import Image, ImageDraw


def wall(sheet, columns, rows, pixels):
    n = max(1, sheet.height // sheet.width); s = sheet.width; pick = np.random.default_rng(7)
    out = Image.new("RGB", (columns * pixels, rows * pixels))
    tiles = [sheet.crop((0, i * s, s, i * s + s)).resize((pixels, pixels), Image.BOX if pixels < s else Image.LANCZOS) for i in range(n)]
    for a in range(columns):
        for b in range(rows): out.paste(tiles[2 * pick.integers(n // 2) + (a + b) % 2 if n > 1 else 0], (a * pixels, b * pixels))  # Schachbrett wie im Shader
    return out


folder, target, names = sys.argv[1], sys.argv[2], sys.argv[3:]
big = bool(names)
names = names or [os.path.basename(f)[:-4] for f in sorted(glob.glob(folder + "/*.png")) if not f.endswith("_n.png")]
near, far = (256, 32) if big else (128, 24)
cell_w, cell_h = 3 * near + (3 * near if big else 0) + 4 * far + 16, 3 * near + 20
columns = 1 if big else 4
sheet = Image.new("RGB", (columns * cell_w, (len(names) + columns - 1) // columns * cell_h), (40, 40, 44)); draw = ImageDraw.Draw(sheet)
for i, name in enumerate(names):
    x, y = i % columns * cell_w, i // columns * cell_h
    picture = Image.open(f"{folder}/{name}.png").convert("RGB")
    draw.text((x + 4, y + 4), f"{name}  {picture.width}x{picture.width}, Fassungen: {max(1, picture.height // picture.width)}", fill=(255, 255, 255))
    sheet.paste(wall(picture, 3, 3, near), (x, y + 20)); right = x + 3 * near + 8
    if big:
        if os.path.exists(f"{folder}/{name}_n.png"): sheet.paste(wall(Image.open(f"{folder}/{name}_n.png").convert("RGB"), 3, 3, near), (right, y + 20))
        right += 3 * near + 8
    sheet.paste(wall(picture, 4, 3 * near // far, far), (right, y + 20))
sheet.save(target); print(target, sheet.size)
