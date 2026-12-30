"""Die vier Verzauberungen als Runensteine: grauer Stein wie am Runentisch, darin eine leuchtende Einlage. python3 verzauberungen.py [vorschau] [name …], ohne Namen alle.

Eine Familie am Stein, vier Bilder an der Einlage: Jede hat eigene Form, eigene Steinkante und eigenes Licht. Fertig nach assets/icons/enchantments/. Regeln: STIL_BILDER.md.
"""
from werkstoffe import *

GR, AA = 256, 3


def drehen(punkte, grad, mitte=(0, 0), gross=1.0): a = np.radians(grad); q = np.asarray(punkte, float) * gross; return np.stack([q[:, 0] * np.cos(a) - q[:, 1] * np.sin(a), q[:, 0] * np.sin(a) + q[:, 1] * np.cos(a)], 1) + mitte


def runenstein(name, kante, flaechen, striche, farben, seed):
    """kante = Umriss des Steins, flaechen und striche = Einlage (Vielecke und Linien aus geraden Stücken), farben = Farbtreppe des Lichts."""
    vielecke = [Outline(f) for f in flaechen]; linien = Strokes(striche); weg = lambda p: np.minimum(np.min([o(p[:, 0], p[:, 1]) for o in vielecke], 0), linien(p[:, 0], p[:, 1]) - 0.058)  # < 0: in der Einlage
    roh = uneven(plate(kante, 0.50, 0.17), lambda p: facets(p, 0.40, seed), 0.035); vorn = lambda p: p[:, 2] > 0
    stein = lambda p: roh(p) + 0.055 * stufe(weg(p), 0.030, -0.012) * vorn(p); licht = lambda p: stufe(weg(p), 0.008, -0.010) * vorn(p)
    korn = STEIN_GRAU.grain; m = mit(STEIN_GRAU, labs=STEIN_GRAU.labs - (0.035, 0, 0), second=Material(farben).labs, where=licht, grain_by=0.5, grain=lambda p: np.where(licht(p) > 0.5, 0.62 + 0.55 * stufe(weg(p), -0.02, -0.10), 0.5 + 0.5 * (korn(p) - 0.5) - 1.1 * stufe(weg(p), 0.060, 0.022) * vorn(p)))
    return bild([(stein, m)], "brocken", name if GR == 256 else None, GR, AA, dreh=dict(yaw=-13, pitch=6), leuchtet=farben[2])


def efficiency():
    """Effizienz: eine Spitzhacke mitten im Schwung, zwei Striche folgen dem Kopf."""
    hacke = [drehen(f, -40, (0.02, -0.12), 0.98) for f in ([(-0.66, 0.16), (-0.42, 0.50), (0, 0.66), (0.42, 0.50), (0.66, 0.16), (0.38, 0.30), (0.10, 0.38), (0.10, -0.74), (-0.10, -0.74), (-0.10, 0.38), (-0.38, 0.30)],)]
    return runenstein("icons/enchantments/efficiency", [(-0.70, -0.98), (-0.98, -0.36), (-0.92, 0.46), (-0.50, 0.98), (0.20, 1.04), (0.82, 0.76), (1.02, 0.10), (0.88, -0.64), (0.52, -1.00)], hacke, [[(-0.66, -0.26), (-0.67, 0.04), (-0.56, 0.32)], [(-0.44, -0.38), (-0.45, -0.18), (-0.38, 0.0)]], ["#0a6a78", "#18b4c0", "#4deee4", "#b6fff2", "#f6fffc"], 3)


def luck():
    """Glück: ein vierblättriges Kleeblatt."""
    herz = [(0, 0.10), (0.25, 0.30), (0.33, 0.50), (0.27, 0.65), (0.13, 0.68), (0, 0.57), (-0.13, 0.68), (-0.27, 0.65), (-0.33, 0.50), (-0.25, 0.30)]
    return runenstein("icons/enchantments/luck", [(-0.52, -1.00), (-0.92, -0.52), (-1.00, 0.16), (-0.72, 0.78), (-0.10, 1.04), (0.58, 0.92), (0.98, 0.36), (0.94, -0.34), (0.60, -0.92)], [drehen(herz, w, (0, 0.17), 0.94) for w in (45, 135, 225, 315)], [[(0.0, -0.42), (0.05, -0.56), (0.17, -0.72)]], ["#1c6a24", "#3cb83a", "#86ee54", "#d6ffa0", "#fbfff0"], 6)


def light_foot():
    """Leichtfuß: ein Stiefel, dem hinten ein Flügel gewachsen ist."""
    s = lambda f: drehen(f, 8, (0.10, 0.06), 0.96); stiefel = [(-0.14, 0.36), (0.30, 0.36), (0.27, 0.06), (0.36, -0.12), (0.62, -0.22), (0.74, -0.36), (0.72, -0.56), (0.30, -0.56), (0.18, -0.50), (0.06, -0.60), (-0.18, -0.60), (-0.20, -0.20)]; stulpe = [(-0.19, 0.46), (0.36, 0.46), (0.35, 0.60), (-0.20, 0.60)]
    federn = [[(-0.30, 0.10), (-0.30, 0.30), (-0.46, 0.62), (-0.74, 0.88), (-0.72, 0.56), (-0.56, 0.28)], [(-0.32, -0.04), (-0.58, 0.14), (-0.84, 0.44), (-0.86, 0.16), (-0.66, -0.08), (-0.34, -0.18)], [(-0.32, -0.28), (-0.62, -0.20), (-0.86, -0.02), (-0.80, -0.26), (-0.60, -0.40), (-0.32, -0.42)]]
    return runenstein("icons/enchantments/light_foot", [(-0.80, -0.88), (-1.08, -0.20), (-1.06, 0.56), (-0.70, 1.02), (0.06, 0.96), (0.70, 0.86), (1.04, 0.30), (1.06, -0.40), (0.78, -0.90)], [s(f) for f in (stiefel, stulpe, *federn)], [], ["#4a2aa0", "#8456e6", "#bb92ff", "#e6d2ff", "#fdf8ff"], 9)


def sharpness():
    """Schärfe: eine Klinge, die eine Hälfte blank geschliffen, daneben zwei Schnitte."""
    links = [(-0.025, 0.98), (-0.20, 0.62), (-0.19, -0.26), (-0.025, -0.26)]; rechts = [(0.025, 0.98), (0.20, 0.62), (0.19, -0.26), (0.025, -0.26)]; heft = [(-0.44, -0.34), (-0.40, -0.46), (-0.085, -0.46), (-0.085, -0.82), (0.085, -0.82), (0.085, -0.46), (0.40, -0.46), (0.44, -0.34)]
    return runenstein("icons/enchantments/sharpness", [(-0.62, -1.02), (-0.86, -0.50), (-0.88, 0.30), (-0.52, 0.94), (0.10, 1.10), (0.70, 0.82), (0.92, 0.24), (0.84, -0.60), (0.46, -1.04)], [drehen(f, -34, (0.02, -0.04), 0.96) for f in (links, rechts, heft)], [[(-0.60, 0.18), (-0.18, 0.72)], [(0.34, -0.60), (0.66, -0.18)]], ["#8a1a14", "#e0402a", "#ff8a58", "#ffd0a4", "#fff8ec"], 12)


ALLE = ["efficiency", "luck", "light_foot", "sharpness"]


if __name__ == "__main__":
    if "vorschau" in sys.argv: GR, AA = 128, 1
    for name in [a for a in ALLE if a in sys.argv[1:]] or ALLE:
        b = globals()[name]()
        if GR == 128: b.save(os.path.join(PROBE, name + ".png"))
