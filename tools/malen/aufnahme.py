"""Bilder der Gebäude, Einheiten und Klassen für die Fenster, aufgenommen aus ihren eigenen Modellen.

aufnahme.py [buildings/hut units/leader march/leader …]   ohne Namen alle. march/ sind ganze Leute für karten.py, sie bleiben in der Vorschau. Nach jedem neuen Modell laufen lassen, danach einmal in Godot einlesen (--import).
aufnahme.gd fotografiert, hier bekommt jedes Foto dieselbe Lichtkante, denselben Umriss und Schatten wie die Gegenstände (STIL_BILDER.md).
"""
import os, subprocess, sys
import numpy as np
from PIL import Image
from werkstoffe import PROBE, ZIEL, entwickeln, finish

GROESSE, FEIN = 256, 3  # fertiges Bild, so viel feiner wird gerechnet
FOTOS = os.path.join(PROBE, "aufnahme")
MARSCH = os.path.join(PROBE, "march")
FUELLE = 0.92  # so viel vom Bild füllt das Motiv


def zuschneiden(foto, person):
    """Quadrat um das Motiv. Personen enden unten in einem Bogen wie eine Büste, gerade abgeschnitten sehen sie ausgerissen aus."""
    l, o, r, u = foto.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox(); n = foto.width
    assert l > 0 and o > 0 and r < n and (u < n or person), f"ragt aus dem Foto: {(l, o, r, u)}"
    s = max(r - l, u - o) / FUELLE; x, y = (l + r - s) / 2, (o + u - s) / 2; g = GROESSE * FEIN
    bild = np.array(foto.transform((g, g), Image.EXTENT, (x, y, x + s, y + s), Image.BICUBIC))
    if person:
        zeile, spalte = np.mgrid[:g, :g] / g; bogen = (u - y) / s - 0.30 * (spalte - (n / 2 - x) / s) ** 2  # tiefster Punkt unter der Körpermitte
        bild[..., 3] = bild[..., 3] * np.clip((bogen - zeile) * g, 0, 1)
    return bild


def fotografieren(namen):
    os.makedirs(FOTOS, exist_ok=True)
    for alt in os.listdir(FOTOS): os.remove(os.path.join(FOTOS, alt))
    lauf = subprocess.run(["bash", "-c", '. "$0" && xvfb-run -a -s "-screen 0 320x180x24" "$GODOT_PATH" --path "$P" --resolution 320x180 -s tools/malen/aufnahme.gd -- "$@" 2>&1',
                           os.path.join(os.path.dirname(os.path.abspath(__file__)), "../umgebung.sh"), FOTOS, *namen], stdout=subprocess.PIPE, text=True, errors="replace")
    if lauf.returncode or "SCRIPT ERROR" in lauf.stdout or not os.listdir(FOTOS): sys.exit(lauf.stdout)


def ausarbeiten():
    for datei in sorted(os.listdir(FOTOS)):
        art, name = datei.split("_", 1)
        if art == "march": os.makedirs(MARSCH, exist_ok=True); finish(*entwickeln(Image.open(os.path.join(FOTOS, datei)).convert("RGBA")), os.path.join(MARSCH, name), 1024, 0.004, 0.0); print(art, name); continue
        ziel = os.path.join(ZIEL, "icons", art, name); os.makedirs(os.path.dirname(ziel), exist_ok=True)
        finish(*entwickeln(zuschneiden(Image.open(os.path.join(FOTOS, datei)).convert("RGBA"), art != "buildings")), ziel, GROESSE); print(art, name)
        if not os.path.exists(ziel + ".import"): open(ziel + ".import", "w").write('[remap]\n\nimporter="texture"\n\n[params]\n\nmipmaps/generate=true\n')  # sonst flimmern sie verkleinert


if __name__ == "__main__":
    fotografieren(sys.argv[1:]); ausarbeiten()
