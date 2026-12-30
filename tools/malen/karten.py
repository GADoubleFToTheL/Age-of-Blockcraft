#!/usr/bin/env python3
"""karten.py [name …]: die acht Bilder der Spielmodi und Schwierigkeitsgrade nach assets/icons/, ohne Namen alle.
karten.gd stellt jede Szene im laufenden Spiel und fotografiert sie, hier wird das Foto verkleinert, geschärft und an den Ecken gerundet."""
import os
import shutil
import subprocess
import sys

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

P = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
T = os.environ.setdefault("AOB_ARBEIT", os.path.join(os.environ.get("TMPDIR", "/tmp"), "aob"))
BILDER = {"modes": ["fast", "normal", "long", "endless", "endless_peaceful"], "difficulties": ["easy", "medium", "hard"]}
B, H, RUND = 960, 540, 35


def fertigstellen(foto, ziel):
    b = Image.open(foto).convert("RGB").resize((B, H), Image.LANCZOS).filter(ImageFilter.UnsharpMask(0.8, 45, 2)); b = ImageEnhance.Color(b).enhance(1.08)
    ecken = Image.new("L", (B * 4, H * 4)); ImageDraw.Draw(ecken).rounded_rectangle((0, 0, B * 4 - 1, H * 4 - 1), RUND * 4, fill=255)
    b.putalpha(ecken.resize((B, H), Image.LANCZOS)); b.save(ziel, optimize=True); print(ziel, os.path.getsize(ziel) // 1000, "KB")


if __name__ == "__main__":
    namen = [n for alle in BILDER.values() for n in alle if n in sys.argv[1:] or len(sys.argv) == 1]
    dazu = os.path.join(T, "patch_karten"); shutil.rmtree(dazu, True); os.makedirs(dazu + "/_schau")
    for datei in ("film.gd", "ph.gd"): shutil.copy(f"{P}/tools/film/{datei}", dazu + "/_schau/")
    lauf = subprocess.run([P + "/tools/schauen.sh", "karten", P + "/tools/malen/karten.gd", "1800"], env=os.environ | {"ZAHL": "21", "RES": "1920x1080", "PATCH": dazu, "BILDER": " ".join(namen)})
    for ordner, alle in BILDER.items():
        for n in alle:
            if n in namen and lauf.returncode == 0: fertigstellen(f"{T}/schau/karten/{n}.png", f"{P}/assets/icons/{ordner}/{n}.png")
    sys.exit(lauf.returncode)
