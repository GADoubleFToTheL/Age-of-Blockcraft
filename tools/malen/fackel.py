"""Fackel: das Modell (assets/blocks/torch.glb). Die Flamme bewegt sich in assets/blocks/flame.gdshader, das Bild fürs Inventar steht in ausruestung.py.
    python3 tools/malen/fackel.py
Ein oben gespaltener Ast klemmt ein Bündel in Pech getauchtes Stroh, ein Seil hält ihn zusammen, drei Steine halten ihn am Boden. Gebaut und bemalt wie die Häuser, mit demselben Bild:
Wer hausblatt.py neu aufteilt, startet danach auch dieses Skript.
Maße in Blöcken von 0 bis 1, Mitte bei x = z = 0,5, y = 0 ist der Boden. Ein Netz mit zwei Flächen: "haus" = Holz und Stein, "flame" = Flamme, ihr UV.y läuft von 0 (unten) bis 1 (Spitze).
"""
import os
import numpy as np
from hausblatt import BLATT
from zimmerei import OBEN, Haus, v3

ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "blocks")
WEISS = v3(1, 1, 1)


def ring(mitte, r, ecken, dreh=0.0, platt=1.0):
    w = np.arange(ecken) * 2 * np.pi / ecken + dreh; return np.stack([mitte[0] + np.cos(w) * r, np.full(ecken, mitte[1]), mitte[2] - np.sin(w) * r * platt], 1)


def zunge(h, weg, dick, ecken, dreh, unten, oben):
    """Flammenzunge: Ringe entlang weg, oben spitz. UV.y nach der Höhe zwischen unten und oben, UV.x läuft herum."""
    P = [ring(p, r, ecken, dreh) for p, r in zip(weg[:-1], dick)]; n = len(P); P = np.concatenate(P + [np.array([weg[-1]])]); F = []
    for i in range(n - 1):
        for j in range(ecken): a, b = i * ecken + j, i * ecken + (j + 1) % ecken; F += [(a, b, b + ecken), (a, b + ecken, a + ecken)]
    F += [((n - 1) * ecken + j, (n - 1) * ecken + (j + 1) % ecken, n * ecken) for j in range(ecken)]; F = np.array(F)
    hoch = np.clip((P[:, 1] - unten) / (oben - unten), 0, 1); rund = np.append(np.tile(np.arange(ecken) / ecken, n), 0.5)
    h.netz(P, F, np.stack([rund[F], hoch[F]], -1) * BLATT, "glow", kante=180, farbe=WEISS)


def fackel():
    h = Haus(12, ton=0.05)
    for w, weit, breit, hoch in ((0.5, 0.112, 0.150, 0.110), (2.55, 0.106, 0.124, 0.080), (4.45, 0.104, 0.140, 0.125)):  # drei Steine, ungleich groß, sie lehnen am Ast und fallen nach außen ab
        r = breit / 2; x, z = np.cos(w) * weit, -np.sin(w) * weit; unten, oben = ring((x, -0.01, z), r, 5, w + 0.4), ring((x * 0.80, 0, z * 0.80), r * 0.74, 5, w + 0.7); oben[:, 1] = hoch * (0.80 - 0.26 * ((oben - v3(x * 0.80, 0, z * 0.80)) @ v3(np.cos(w), 0, -np.sin(w))) / r)
        h.loft([unten, oben], "fels", kante=24); h.deckel(oben, "fels", mitte=(x * 0.76, hoch * 0.92, z * 0.76), zeigt=OBEN)
    h.stamm((-0.012, 0.0, 0.004), (0.012, 0.56, 0.0), 0.060, 0.046, 0.020, 2, 6, feld="rinde", enden=(None, None))
    h.stamm((0.030, 0.275, 0.020), (0.092, 0.335, 0.046), 0.021, 0.014, 0.0, 1, 3, feld="rinde", enden=(None, "hirn0"))  # Aststumpf: So sieht man, dass es ein Ast ist
    h.gedreht((0.012, 0.53, 0), [(0.048, 0.0), (0.092, 0.085), (0.070, 0.165)], 6, "stroh", uneben=0.06, kante=40, farbe=v3(0.50, 0.36, 0.29))  # das Bündel, dunkel vom Pech
    for w, hoch in ((0.35, 0.735), (2.45, 0.690), (4.55, 0.755)):  # drei Zinken, oben nach außen gebogen
        q = np.array([np.cos(w), 0, -np.sin(w)]); h.seil([v3(0.012, 0.525, 0) + q * 0.046, v3(0.012, 0.625, 0) + q * 0.102, v3(0.012, hoch, 0) + q * 0.122], 0.017, 3, feld="stange", kappen=(None, "hirn1"), farbe=v3(0.80, 0.72, 0.66))
    for unten, oben in (((0.054, 0.0), (0.066, 0.032)), ((0.064, 0.030), (0.054, 0.064))): h.gedreht((0.010, 0.487, 0), [unten, oben], 6, "seil", "u", kante=80, strecken=(0, 1), dreh=0.35)  # zwei Windungen
    h.schatten(feld=0.012, frei=0.012); h.feuerschein((0.012, 0.80, 0), 0.34, 0.75)
    unten, oben = 0.600, 0.950
    zunge(h, [(0.010, 0.600, 0), (0.002, 0.680, 0), (0.024, 0.780, 0.004), (0.006, 0.872, 0.0), (0.040, 0.950, 0.004)], (0.052, 0.098, 0.070, 0.034), 6, 0.3, unten, oben)
    zunge(h, [(0.070, 0.620, 0.040), (0.090, 0.705, 0.052), (0.082, 0.800, 0.044), (0.116, 0.880, 0.054)], (0.026, 0.048, 0.027), 4, 0.6, unten, oben)
    zunge(h, [(-0.058, 0.620, -0.034), (-0.088, 0.675, -0.044), (-0.074, 0.735, -0.036)], (0.024, 0.032), 4, 0.1, unten, oben)
    for s in h.stuecke: s["P"] = s["P"] + v3(0.5, 0, 0.5)
    return h


if __name__ == "__main__":
    h = fackel(); h.schreiben(os.path.join(ZIEL, "torch.glb"), bilder="../buildings/", leuchtend="flame"); a, b = h.masse(); print(f"torch: {h.zahl()[0]} Dreiecke, davon Flamme {sum(len(s['P']) for s in h.stuecke if s['stoff'] == 2)}, x {a[0]:.3f}..{b[0]:.3f}, y {a[1]:.3f}..{b[1]:.3f}, z {a[2]:.3f}..{b[2]:.3f}")
