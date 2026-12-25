"""Laterne: das Modell (assets/blocks/lantern.glb), gebaut und bemalt wie die Fackel (fackel.py) mit dem Bild der Häuser. Das Bild fürs Inventar steht in ausruestung.py.
    python3 tools/malen/laterne.py [ordner/]
Eiserner Fuß, vier Streben, spitzes Blechdach mit Ring, vier Scheiben. Die Kerze ist auf jede Scheibe gemalt: So sieht man sie von allen Seiten, als stünde sie dahinter.
Maße in Blöcken von 0 bis 1, Mitte bei x = z = 0,5, y = 0 ist der Boden. Zwei Flächen: "haus" = Eisen, "glow" = Scheiben und Kerze, sie leuchten mit der Farbe des Bilds.
"""
import os, sys
import numpy as np
from hausblatt import FELDER
from zimmerei import Haus, v3

ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "blocks", "")
SEITEN = [(v3(0, 0, 1), v3(1, 0, 0)), (v3(1, 0, 0), v3(0, 0, -1)), (v3(0, 0, -1), v3(-1, 0, 0)), (v3(-1, 0, 0), v3(0, 0, 1))]  # nach außen, nach rechts
UNTEN, OBEN, SCHMAL, WEIT = 0.055, 0.440, 0.112, 0.142  # die Scheiben: Höhe, halbe Breite unten und oben


def quadrat(q, y, mitte=(0, 0)): return [(mitte[0] + a * q, y, mitte[1] + b * q) for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1))]


def glut(u, v=0.64):
    """Stelle im Feld „gluteisen“: u = 0 hellgelb über Bernstein bis 0,75 orange. Auf dieser Höhe liegt kein Zunder."""
    x, y, w, h, _ = FELDER["gluteisen"]; return x + w * u, y + h * v


def scheibe(h, aus, quer):
    ort = lambda t, k, vor=0.0: aus * (SCHMAL + (WEIT - SCHMAL) * k + vor) + quer * t * (SCHMAL + (WEIT - SCHMAL) * k) + v3(0, UNTEN + (OBEN - UNTEN) * k, 0); weiss = v3(1, 1, 1)
    def flaeche(punkte, dreiecke, vor=0.0): h.netz([ort(t, k, vor) for t, k, _ in punkte], dreiecke, np.array([glut(u) for *_, u in punkte])[np.array(dreiecke)], "glow", kante=20, farbe=weiss)
    flaeche([(-1, 0, 0.84), (0, 0, 0.74), (1, 0, 0.84), (1, 0.45, 0.67), (1, 1, 0.82), (0, 1, 0.70), (-1, 1, 0.82), (-1, 0.45, 0.67), (0, 0.50, 0.40)], [(i, (i + 1) % 8, 8) for i in range(8)])  # rund um die Flamme hell, zum Rand hin Bernstein
    flaeche([(-0.25, 0.02, 0.52), (0.25, 0.02, 0.56), (0.25, 0.33, 0.34), (0.05, 0.36, 0.25), (-0.25, 0.31, 0.30)], [(0, 1, 2), (0, 2, 3), (0, 3, 4)], 0.005)  # die Kerze, oben durchscheinend
    x, y, w, hoch, _ = FELDER["esse"]; hell = (x + w * 0.5, y + hoch * 0.965); h.netz([ort(t, k, 0.007) for t, k in ((0.02, 0.375), (0.15, 0.43), (0.19, 0.52), (0.05, 0.86), (-0.10, 0.62), (-0.16, 0.49))], [(0, i, i + 1) for i in range(1, 5)], np.array([hell] * 12).reshape(4, 3, 2), "glow", kante=20, farbe=weiss)


def laterne():
    h = Haus(31, ton=0.03); eisen, blech = v3(0.50, 0.48, 0.50), v3(0.86, 0.80, 0.78)
    h.loft([quadrat(0.196, 0.0), quadrat(0.205, 0.028), quadrat(0.150, 0.060)], "eisen", kappen=(None, "eisen"), kante=20, farbe=eisen * 1.15)
    for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1)): h.loft([quadrat(0.0155, y, (a * q, b * q)) for y, q in ((0.050, 0.124), (0.445, 0.155))], "eisen", kante=20, farbe=eisen)
    for aus, quer in SEITEN: scheibe(h, aus, quer)
    h.loft([quadrat(0.176, 0.436), quadrat(0.210, 0.432), quadrat(0.206, 0.450), quadrat(0.118, 0.520), quadrat(0.052, 0.610), quadrat(0.036, 0.640)], "eisen", kappen=("eisen", "eisen"), kante=24, farbe=blech)  # das Dach schwingt leicht nach innen
    w = np.arange(8) * 2 * np.pi / 8; h.seil(np.stack([np.cos(w) * 0.040, 0.670 + np.sin(w) * 0.040, 0 * w], 1), 0.010, 4, zu=True, feld="eisen", farbe=eisen * 1.2)
    h.schatten(feld=0.012, frei=0.012); h.feuerschein((0, 0.22, 0), 0.26, 0.85)
    for s in h.stuecke: s["P"] = s["P"] + v3(0.5, 0, 0.5)
    return h


if __name__ == "__main__":
    h = laterne(); zahl = h.zahl()[0]; assert zahl <= 300, zahl; h.schreiben((sys.argv[1] if len(sys.argv) > 1 else ZIEL) + "lantern.glb", bilder="../buildings/"); a, b = h.masse(); print(f"lantern: {zahl} Dreiecke, davon leuchtend {sum(len(s['P']) for s in h.stuecke if s['stoff'] == 2)}, x {a[0]:.3f}..{b[0]:.3f}, y {a[1]:.3f}..{b[1]:.3f}, z {a[2]:.3f}..{b[2]:.3f}")
