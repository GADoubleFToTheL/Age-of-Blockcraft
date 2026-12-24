"""Alle 16 Werkzeuge: vier Arten (Spitzhacke, Axt, Schaufel, Schwert) in vier Bauweisen.
python3 werkzeug.py macht alle neu und das Blatt, python3 werkzeug.py iron_axe nur dieses eine. Regeln: STIL_BILDER.md.

Holz:   geschnitzter heller Kopf, Spitzen im Feuer gehärtet, mit Lederstreifen an einen Ast mit Rinde gebunden.
Stein:  behauen, mit dicker Schnur über Kreuz an einen hellen Griff geschnürt.
Bronze: gegossen, rund, mit dicken Wülsten um die Tülle, dunkler Griff.
Eisen:  geschmiedet, schlank und kantig, mit Messingniete, Lederwicklung am Griff.
"""
from werkstoffe import *
from werkstoffe import _unit, _vec3

KOPF_HOLZ = mit(HOLZ_GESCHNITZT, grain_by=0.42, labs=Material(["#2a1611", "#6b4227", "#a87a45", "#d5b274", "#f8e6bd"]).labs)  # blasser als Bronze, sonst verwechselt man sie klein; heller wirkt es wie Knochen
GUSS = mit(BRONZE, grain_by=0.07, gloss=0.30, labs=Material(["#29100c", "#6e3b1d", "#c07c42", "#eebb82", "#fbdebd"]).labs)  # gleiche Farbe wie Barren und Rüstung, nur ruhiger und ohne ausgebrannte Lichter
EICHE = mit(HOLZ_DUNKEL, labs=Material(["#140a0f", "#331a1e", "#573229", "#8b5f4a", "#d2ad92"]).labs)  # Griffe an Bronze: deutlich dunkler und kühler als das Metall
SCHMIEDE = mit(EISEN, grain_by=0.07, gloss=0.30, labs=Material(["#0f1420", "#353f53", "#7f8c9f", "#c9d3db", "#fcfefc"]).labs)  # die beste Stufe ist auch die hellste
SCHNITT = Material(["#6b4a30", "#b08a5c", "#e6cc9c", "#fbecc8", "#fffaea"]).labs  # frisch geschnitztes, dünnes Holz an der Schneide
VERKOHLT = Material(["#140c10", "#2c1c1e", "#4a3029", "#76543f", "#c09a76"]).labs
STEIN = mit(STEIN_WERKZEUG, labs=Material(["#1a1824", "#45424a", "#7d7974", "#b9b2a5", "#fbf3e0"]).labs)  # heller als die Schnur, damit der Kopf trägt


# --- Gemeinsame Teile -------------------------------------------------------------------------------------------------

def stiel(unten, oben, dick=0.15, holz=HOLZ_HELL, seed=0, knauf=1.22, krumm=0.03, kerbe=None, ast=None):
    """Kräftiger Griff entlang y, unten weich verdickt, mit zwei bis drei breiten Maserbahnen. kerbe = (y, Seite): Kerbe mit hellem Holz, ast = (y, Winkel): Zweigstumpf."""
    r = np.random.default_rng(seed); l = oben - unten; y = np.array([0, 0.012, 0.05, 0.11, 0.20, 0.32, 0.5, 0.7, 0.9, 0.985, 1.0])
    k = np.array([0.80, 1.0, 1.02, 0.97, 0.88, 0.82, 0.80, 0.82, 0.80, 0.78, 0.60]) * (1 + (r.random(11) - 0.5) * 0.05); k[:5] *= np.array([1, 1, 1, 0.98, 0.94]) * (knauf / 1.02); k[:5] = np.maximum(k[:5], 0.8)
    profil = np.concatenate([[[0, unten]], np.stack([k * dick / 0.9, unten + l * y], 1), [[0, oben]]]); f = np.linspace(0, 1, 9); phase = r.random(2) * 6
    linie = curve(np.stack([unten + l * f, np.sin(f * 5.0 + phase[0]) * krumm, np.cos(f * 4.0 + phase[1]) * krumm * 0.5], 1), closed=False, steps=4)
    teil = uneven(lathe(profil), lambda p: facets(p, dick * 1.9, seed, (1, 0.22, 1)), dick * 0.17); helle = []
    if kerbe:
        h, s = kerbe; ort = _vec3((s * dick * 1.02, h, dick * 0.55)); teil = cut(teil, turn(box(ort, (0.055, 0.055, 0.3), 0.012), roll=45, about=ort)); helle.append((ort, 0.105))
    if ast:
        h, w = ast; ende = _vec3((np.cos(w) * dick * 2.0, h + dick * 1.0, np.sin(w) * dick * 2.0)); teil = melt(0.05, teil, cylinder((0, h, 0), ende, dick * 0.60, dick * 0.46, 0.015)); helle.append((ende, dick * 0.40))
    def hell(p):
        w = stufe(np.maximum(unten + 0.022 - p[:, 1], p[:, 1] - oben + 0.022), 0, 0.01)
        for o, g in helle: w = np.maximum(w, stufe(-np.sqrt(((p - o) ** 2).sum(1)), -g * 1.15, -g))
        return w
    def bahnen(p):  # breite Maserbahnen, die sich um den Griff ziehen und leicht schlingern
        w = noise(p, dick * 2.2, 2, (1, 0.22, 1), seed); streifen = 0.5 + 0.5 * np.sin((p[:, 0] * 0.9 + p[:, 2] * 0.45) / dick * 3.6 + w * 7 + seed)
        return np.clip(0.80 - 0.62 * streifen ** 2.2 - 0.6 * np.clip(0.28 - noise(p, dick * 0.40, 1, (1, 0.07, 1), seed + 5), 0, 1), 0, 1)
    return near(sway(teil, linie), (0, unten, 0), (0, oben, 0), dick * (2.6 if ast else knauf * 1.1) + krumm + 0.02), mit(holz, second=HOLZ_GESCHNITZT.labs, where=hell, grain=bahnen, grain_by=0.60)




def verkohlt(mass):
    """Kopf aus hellem Holz, an der Schneide im Feuer dunkel gehärtet. mass(p): 0 hell .. 1 verkohlt."""
    return lambda p: 0.85 * stufe(mass(p) + (noise(p, 0.12, 2, seed=3) - 0.5) * 0.25, 0.35, 0.65)


def kreuz(kern, mitte, dick, touren=(1, 1), winkel=(38, -42), strands=12, seed=0, sink=0.35):
    """Bindung über Kreuz um einen Kern, touren = Windungen je Richtung. Wenige dicke Windungen: viele dünne sind klein nur ein Knäuel."""
    return union(*[lash(kern, mitte, (np.cos(np.radians(w)), np.sin(np.radians(w)), 0.0), dick, n, wobble=0.14, strands=strands, seed=seed + i, sink=sink - 0.12 * i) for i, (w, n) in enumerate(zip(winkel, touren))])


def lederband(radius, unten, oben, lagen, dick=0.045, neig=0.22, seed=0, mitte=(0, 0, 0)):
    """Breiter flacher Lederstreifen, schräg um einen runden Griff gewickelt: Jede Lage deckt den Rand der nächsten."""
    r = np.random.default_rng(seed); stoss = np.linspace(0, 1, lagen + 1); stoss[1:-1] += (r.random(lagen - 1) - 0.5) * 0.28 / lagen; c = _vec3(mitte)
    def f(p):
        q = p - c; weit = np.sqrt(q[:, 0] ** 2 + q[:, 2] ** 2); u = (q[:, 1] + neig * q[:, 0] - unten) / (oben - unten); i = np.clip(np.searchsorted(stoss, u) - 1, 0, lagen - 1)
        g = np.clip((u - stoss[i]) / (stoss[i + 1] - stoss[i]), 0, 1); hoch = dick * (0.42 + 0.58 * np.minimum(g / 0.84, 1) * (1 - stufe(g, 0.84, 1.0)))
        d = weit - radius - hoch; h = np.maximum(-u, u - 1) * (oben - unten); return np.maximum(d, h) * 0.55
    return near(f, (*c[:1], c[1] + unten, c[2]), (*c[:1], c[1] + oben, c[2]), (radius + dick) * 1.35)


def lederkreuz(kern, mitte, winkel=(38, -42), breit=0.15, dick=0.05):
    """Zwei flache Lederstreifen über Kreuz."""
    return union(*[strap(kern, _vec3(mitte) + _vec3((0, 0.02 * i, 0)), (np.cos(np.radians(w)), np.sin(np.radians(w)), 0), breit * (1 - 0.12 * i), dick * (1 + 0.45 * i), 0.015) for i, w in enumerate(winkel)])


def band_umriss(linie, halb):
    """Umriss eines gebogenen Balkens aus Mittellinie (x, y) und halber Breite je Punkt."""
    l = np.asarray(linie)[:, :2]; t = np.gradient(l, axis=0); n = np.stack([-t[:, 1], t[:, 0]], 1) / np.sqrt((t * t).sum(1, keepdims=True)); h = np.asarray(halb)[:, None]
    return np.concatenate([l + n * h, (l - n * h)[::-1]])


def keil(umriss, dick_hinten, dick_vorn, x_hinten, x_vorn, fase=0.05):
    """Beilkopf: an der Tülle dick, zur Schneide (x_vorn) gleichmäßig dünner, rundum gefaste Kanten."""
    o = Outline(umriss)
    def f(p):
        d = o(p[:, 0], p[:, 1]); h = np.abs(p[:, 2]) - np.interp(p[:, 0], [x_vorn, x_hinten], [dick_vorn, dick_hinten]) / 2
        return np.maximum(np.maximum(d, h * 0.95), (d + h + fase) * 0.7071)
    return f


def schneide(a, m, b, zahl=48):
    """Schneide als echter Kreisbogen durch drei Punkte (x, y). Ergibt Mitte, Radius und die Punkte des Bogens von a nach b."""
    a, m, b = (np.asarray(v, float) for v in (a, m, b)); c = np.linalg.solve(2 * np.array([m - a, b - a]), np.array([m @ m - a @ a, b @ b - a @ a])); R = np.sqrt(((a - c) ** 2).sum())
    w = np.unwrap([np.arctan2(*(v - c)[::-1]) for v in (a, m, b)]); w = np.linspace(w[0], w[2], zahl); return c, R, c + R * np.stack([np.cos(w), np.sin(w)], 1)


def glatt(punkte, weit=0.10, zahl=90):
    """Offene Linie (x, y) mit gleichmäßiger Krümmung: dicht abgetastet und entlang der Linie gemittelt, Enden bleiben fest. Sonst zeigt eine Schneide Fächer aus Streifen."""
    l = curve(punkte, False, 12)[:, :2]; s = np.concatenate([[0], np.cumsum(np.sqrt((np.diff(l, axis=0) ** 2).sum(1)))]); t = np.linspace(0, s[-1], zahl); g = np.stack([np.interp(t, s, l[:, i]) for i in (0, 1)], 1)
    lang = np.concatenate([2 * g[0] - g[:0:-1], g, 2 * g[-1] - g[-2::-1]]); k = np.exp(-(np.arange(-zahl + 1, zahl) * t[1] / weit) ** 2 / 2); k /= k.sum()
    return np.stack([np.convolve(lang[:, i], k, "same")[zahl - 1:2 * zahl - 1] for i in (0, 1)], 1)


def klinge(umriss, dick, schliff):
    """Wie blade(), aber mit weichem Umriss: Der Glanz läuft ohne Kästchen und Streifen über gebogene Schneiden."""
    o = WeicherUmriss(umriss); k = 1 / np.sqrt(1 + schliff * schliff)
    def f(p): d = o(p[:, 0], p[:, 1]); return np.maximum((np.abs(p[:, 2]) - np.minimum(dick / 2, -d * schliff)) * k, d)
    return f


def axtblatt(bogen, seiten, dicken, fase=0.05):
    """Axtblatt mit geschliffenem Rand: bogen = schneide(…), seiten = Umriss von ihrem Ende b zurück zum Anfang a.
    dicken = Liste (Abstand von der Schneide, halbe Dicke). Der Abstand kommt aus dem Kreis, darum läuft der Glanz ohne Streifen über den Bogen."""
    c, R, punkte = bogen; o = WeicherUmriss(np.concatenate([punkte, np.asarray(seiten)[:, :2]])); c = _vec3(c); weg, halb = np.array(dicken, float).T
    def f(p):
        u = R - np.sqrt(((p[:, :2] - c) ** 2).sum(1)); d = o(p[:, 0], p[:, 1]); h = np.abs(p[:, 2]) - np.interp(u, weg, halb)
        return np.maximum(np.maximum(d, h * 0.86), (d + h + fase * stufe(u, 0.02, 0.20)) * 0.7071 * 0.92)
    return f


def reif(kern, mitte, achse, breit, dick):
    """Gegossener Wulst um ein Teil: runder Ring, der sich anschmiegt."""
    c, n = _vec3(mitte), _unit(_vec3(achse)); return lambda p: np.sqrt(np.square((p - c) @ n / breit * dick) + np.square(kern(p))) - dick


def linienzug(linien):
    """Feld 0..1: mit dem Pinsel gezogene Striche in x/y, in der Mitte dick, an den Enden spitz. linien = Liste (Punkte, halbe Breite)."""
    felder = []
    for punkte, breit in linien:
        l = glatt(punkte, 0.08, 40); felder.append(Outline(band_umriss(l, breit * (0.08 + 0.92 * np.sin(np.linspace(0, np.pi, 40)) ** 0.7))))
    return lambda p: np.max([stufe(-o(p[:, 0], p[:, 1]), -0.004, 0.006) for o in felder], 0)


def gemasert(achse, *linien):
    """Geschnitztes Holz mit drei, vier klaren Maserlinien, von Hand gelegt: Erst sie machen aus einem hellen Kopf Holz statt Knochen."""
    grund, strich = maser(achse, 0.08), linienzug(linien); return mit(KOPF_HOLZ, grain=lambda p: 0.5 + 0.45 * (grund(p) - 0.5) - 0.78 * strich(p))


def blank(*streifen):
    """Geschmiedetes Eisen mit hartem Glanz quer über die Klinge. streifen = Liste (x, y, Winkel, halbe Breite)."""
    hammer = schmiede()
    def f(p): return 0.5 + 0.15 * (hammer(p) - 0.5) + 0.62 * np.max([stufe(np.abs((p[:, 0] - x) * np.sin(np.radians(w)) - (p[:, 1] - y) * np.cos(np.radians(w))), b + 0.006, b - 0.006) for x, y, w, b in streifen], 0)
    return mit(SCHMIEDE, grain=f, grain_by=0.45)


# --- Spitzhacken ------------------------------------------------------------------------------------------------------

def wood_pickaxe():
    linie = curve([(-1.06, 0.26, 0), (-0.76, 0.56, 0), (-0.38, 0.74, 0), (0, 0.80, 0), (0.38, 0.75, 0), (0.76, 0.56, 0), (1.02, 0.30, 0)], False, 4); d = np.interp(linie[:, 0], [-1.06, -0.8, -0.4, 0, 0.4, 0.8, 1.02], [0.065, 0.15, 0.215, 0.23, 0.215, 0.165, 0.095])
    kopf = uneven(plate(band_umriss(linie, d), 0.40, 0.17), lambda p: facets(p, 0.30, 5, (0.45, 1, 1)), 0.030)
    griff_ = stiel(-1.12, 1.18, 0.15, RINDE, 4, 1.05, ast=(-0.42, 2.6)); kern = melt(0.1, box((0, 0.79, 0), (0.17, 0.20, 0.19), 0.12), rod((0, 0.3, 0), (0, 1.1, 0), 0.13))
    band = union(lederkreuz(kern, (0, 0.78, 0)), lederband(0.133, 0.24, 0.56, 2, 0.05, 0.12, 3))
    return [(near(kopf, (-0.8, .55, 0), (0.8, .55, 0), .45), mit(gemasert(0, ([(-0.98, 0.36), (-0.70, 0.62), (-0.34, 0.78), (0.0, 0.84), (0.36, 0.79), (0.72, 0.62)], 0.020), ([(-0.62, 0.50), (-0.30, 0.66), (0.0, 0.72), (0.40, 0.66), (0.86, 0.42)], 0.024), ([(-0.52, 0.76), (-0.26, 0.88), (0.0, 0.93), (0.30, 0.89)], 0.017)), second=VERKOHLT, where=verkohlt(lambda p: np.abs(p[:, 0]) * 2.6 - 1.55))), griff_, (near(band, (0, .66, 0), radius=.55), LEDER_DUNKEL)], "werkzeug"


def stone_pickaxe():
    bogen = curve([(-1.06, 0.10), (-1.00, 0.30), (-0.88, 0.58), (-0.68, 0.80), (-0.42, 0.95), (0, 1.03), (0.42, 0.95), (0.66, 0.80), (0.88, 0.56), (1.00, 0.28), (1.03, 0.06), (0.90, 0.12), (0.68, 0.33), (0.50, 0.41), (0.32, 0.47), (0, 0.49), (-0.34, 0.46), (-0.55, 0.40), (-0.74, 0.30), (-0.95, 0.06)], steps=6)
    kopf = uneven(behauen(bogen, [(-1.02, 0.14), (-0.80, 0.48), (-0.42, 0.71), (0, 0.78), (0.40, 0.72), (0.78, 0.47), (0.98, 0.14)], 0.46, 0.30, 0.05, seed=6), lambda p: facets(p, 0.13, 2), 0.010)
    griff_ = stiel(-1.08, 1.20, 0.15, HOLZ_HELL, 3, kerbe=(-0.30, 1)); kern = melt(0.12, box((0, 0.75, 0), (0.17, 0.26, 0.20), 0.12), rod((0, -1, 0), (0, 1.1, 0), 0.135))
    schnur = union(kreuz(kern, (0, 0.77, 0), 0.085, seed=1), lash(rod((0, -1, 0), (0, 1.1, 0), 0.132), (0, 0.36, 0), (0.06, 1, 0.03), 0.078, 2, strands=12, seed=7))
    ende = rope(curve([(-0.08, 0.32, 0.14), (-0.18, 0.24, 0.18), (-0.24, 0.12, 0.15), (-0.22, 0.02, 0.13)], closed=False, steps=4), 0.058, 13)
    return [(near(kopf, (-0.75, .5, 0), (0.75, .5, 0), .55), STEIN), griff_, (near(union(schnur, ende), (0, .56, 0), radius=.66), SCHNUR)], "werkzeug"


def bronze_pickaxe():
    def arme(p):  # gegossen und rund, folgt einem Kreisbogen: links zur Spitze, rechts zu einem kurzen, stumpfen Meißel
        x, y = p[:, 0], p[:, 1] + 0.414; weit = np.sqrt(x * x + y * y); w = np.arctan2(x, y) / 1.134; s = np.clip(np.abs(w), 0, 1.3); quer = weit - 1.200
        t = np.where(w < 0, 0.190 * (1 - 0.92 * s ** 2.2), 0.190 * (1 - 0.62 * s ** 2.6)); flach = np.where(w < 0, 1.0, 1 - 0.55 * np.clip(s, 0, 1) ** 2)
        ende = (np.abs(w) - np.where(w < 0, 1.03, 0.97 + 0.5 * quer)) * 1.3; return np.maximum((np.sqrt(quer ** 2 + (p[:, 2] / flach) ** 2) - t) * np.maximum(flach, 0.45), ende) * 0.85
    huelse = cylinder((0, 0.46, 0), (0, 1.10, 0), 0.200, 0.190, 0.04); guss = melt(0.10, arme, huelse)
    wulst = union(ring((0, 0.46, 0), (0, 1, 0), 0.180, 0.068), ring((0, 1.09, 0), (0, 1, 0), 0.172, 0.068)); rand = union(reif(arme, (-0.42, 0.74, 0), (0.93, 0.36, 0), 0.055, 0.045), reif(arme, (0.44, 0.73, 0), (0.93, -0.38, 0), 0.05, 0.045))
    griff_ = stiel(-1.06, 1.22, 0.15, EICHE, 8); leder = lederband(0.128, 0.12, 0.42, 2, 0.05, 0.12, 4)
    return [(near(union(guss, wulst, rand), (-0.8, .62, 0), (0.8, .56, 0), .60), GUSS), griff_, (leder, LEDER_DUNKEL)], "werkzeug"


def iron_pickaxe():
    um = np.concatenate([glatt([(-1.24, 0.14), (-1.06, 0.46), (-0.80, 0.72), (-0.48, 0.89), (0, 0.98), (0.48, 0.90), (0.80, 0.74), (1.05, 0.50), (1.22, 0.20)], 0.15), glatt([(1.22, 0.20), (0.98, 0.38), (0.74, 0.52), (0.46, 0.63), (0, 0.68), (-0.46, 0.62), (-0.74, 0.50), (-1.00, 0.34), (-1.24, 0.14)], 0.15)[1:-1]])
    arme = klinge(um, 0.26, 0.95); auge = plate([(-0.24, 0.56), (0.24, 0.56), (0.27, 0.70), (0.24, 1.05), (-0.24, 1.05), (-0.27, 0.70)], 0.44, 0.05)
    griff_ = stiel(-1.14, 1.20, 0.145, HOLZ_HELL, 5); kragen = strap(rod((0, 0, 0), (0, 1, 0), 0.118), (0, 0.47, 0), (0, 1, 0), 0.17, 0.05)
    leder = lederband(0.130, -0.86, -0.36, 3, 0.05, 0.2, 2)
    return [(near(union(arme, auge, kragen), (-0.9, .56, 0), (0.9, .56, 0), .56), blank((-0.62, 0.70, 62, 0.055), (-0.47, 0.74, 62, 0.018), (0.70, 0.66, 62, 0.030))), griff_, (leder, LEDER_DUNKEL), (niete((0, 0.80, 0.22), radius=0.085), MESSING)], "werkzeug"


# --- Äxte (Schneide nach links oben, zum Licht) -----------------------------------------------------------------------

def wood_axe():
    bogen = schneide((-0.98, 1.30), (-1.16, 0.62), (-0.62, -0.16)); seiten = np.concatenate([curve([(-0.62, -0.16), (-0.52, 0.14), (-0.36, 0.34), (-0.14, 0.46), (0.02, 0.49)], False, 6)[1:], [(0.22, 0.49), (0.29, 0.56), (0.31, 0.74), (0.29, 0.92), (0.22, 0.99), (0.02, 1.00)], curve([(0.02, 1.00), (-0.30, 1.02), (-0.66, 1.12), (-0.98, 1.30)], False, 6)[1:-1]])
    kopf = uneven(axtblatt(bogen, seiten, [(0, 0.012), (0.10, 0.075), (0.80, 0.20), (1.15, 0.23)], 0.07), lambda p: facets(p, 0.36, 9, (0.35, 1, 1)), 0.016)
    griff_ = stiel(-1.02, 1.24, 0.155, RINDE, 6, 1.05, ast=(-0.30, 0.6)); kern = melt(0.1, box((0.02, 0.74, 0), (0.20, 0.24, 0.23), 0.10), rod((0, 0.2, 0), (0, 1.1, 0), 0.13))
    band = union(lederkreuz(kern, (0, 0.75, 0), (40, -38)), lederband(0.137, 0.14, 0.46, 2, 0.05, -0.12, 3)); rand = lambda p: 1 - stufe(bogen[1] - np.sqrt(((p[:, :2] - _vec3(bogen[0])) ** 2).sum(1)), 0.09, 0.12)
    return [(near(kopf, (-0.7, .55, 0), (0.1, .74, 0), .80), mit(gemasert(0, ([(-0.98, 0.98), (-0.66, 0.92), (-0.30, 0.86), (0.20, 0.88)], 0.022), ([(-1.02, 0.66), (-0.66, 0.70), (-0.30, 0.74), (0.24, 0.74)], 0.027), ([(-0.96, 0.32), (-0.66, 0.46), (-0.32, 0.60), (0.10, 0.62)], 0.024), ([(-0.74, 0.06), (-0.60, 0.22), (-0.42, 0.38)], 0.018)), second=SCHNITT, where=rand)), griff_, (near(band, (0, .62, 0), radius=.60), LEDER_DUNKEL)], "werkzeug"


def stone_axe():
    um = curve([(0.48, 0.86), (0.50, 0.68), (0.36, 0.56), (0.0, 0.48), (-0.40, 0.30), (-0.74, 0.08), (-0.92, 0.30), (-1.00, 0.62), (-0.96, 0.96), (-0.80, 1.22), (-0.42, 1.08), (0.0, 1.00), (0.34, 0.96)], steps=5)
    kopf = uneven(behauen(um, [(-0.72, 0.66), (-0.40, 0.70), (0, 0.74), (0.40, 0.76)], 0.44, 0.34, 0.05, seed=11), lambda p: facets(p, 0.14, 4), 0.010); kopf = turn(kopf, yaw=-14, about=(0, 0.74, 0))
    griff_ = stiel(-1.08, 1.24, 0.15, HOLZ_HELL, 12, kerbe=(-0.25, 1)); kern = melt(0.12, box((0, 0.74, 0), (0.17, 0.26, 0.20), 0.12), rod((0, -1, 0), (0, 1.1, 0), 0.135))
    schnur = union(kreuz(kern, (0, 0.76, 0), 0.085, seed=4), lash(rod((0, -1, 0), (0, 1.1, 0), 0.132), (0, 0.34, 0), (0.06, 1, 0.03), 0.078, 2, strands=12, seed=2))
    return [(near(kopf, (-0.55, .66, 0), (0.15, .74, 0), .68), STEIN), griff_, (near(schnur, (0, .60, 0), radius=.60), SCHNUR)], "werkzeug"


def bronze_axe():
    bogen = schneide((-0.80, 1.40), (-1.20, 0.66), (-0.84, -0.08)); seiten = np.concatenate([curve([(-0.84, -0.08), (-0.56, 0.28), (-0.28, 0.47), (0.0, 0.50)], False, 8)[1:], curve([(0.0, 0.95), (-0.28, 0.96), (-0.54, 1.09), (-0.80, 1.40)], False, 8)[:-1]])
    blatt_ = axtblatt(bogen, seiten, [(0, 0.008), (0.13, 0.055), *((u, 0.06 + 0.165 * np.sin(min((u - 0.17) / 0.80, 1) * np.pi / 2)) for u in np.linspace(0.17, 1.2, 600))], 0.05); mitte = _vec3((*bogen[0], 0))
    rippe = lambda p: np.sqrt(np.square(np.sqrt(((p[:, :2] - mitte[:2]) ** 2).sum(1)) - bogen[1] + 0.30) + np.square(blatt_(p) - 0.004)) - 0.036  # gegossener Wulst, gleicher Mittelpunkt wie die Schneide
    huelse = cylinder((0, 0.40, 0), (0, 1.06, 0), 0.215, 0.205, 0.04); zapfen = union(cylinder((0, 0.73, 0), (0.42, 0.73, 0), 0.140, 0.150, 0.04), ring((0.37, 0.73, 0), (1, 0, 0), 0.125, 0.060))
    wulst = union(ring((0, 0.41, 0), (0, 1, 0), 0.195, 0.070), ring((0, 1.05, 0), (0, 1, 0), 0.185, 0.070)); guss = union(melt(0.06, melt(0.03, blatt_, rippe), huelse, zapfen), wulst)
    griff_ = stiel(-1.06, 1.20, 0.155, EICHE, 9); leder = lederband(0.128, 0.04, 0.34, 2, 0.05, 0.12, 4)
    return [(near(guss, (-0.6, .66, 0), (0.1, .72, 0), .82), GUSS), griff_, (leder, LEDER_DUNKEL)], "werkzeug"


def iron_axe():
    bogen = schneide((-0.92, 1.34), (-1.15, 0.62), (-0.58, -0.28)); seiten = np.concatenate([curve([(-0.58, -0.28), (-0.55, 0.12), (-0.44, 0.40), (-0.20, 0.54)], False, 8)[1:], [(0.24, 0.56), (0.22, 1.00)], curve([(-0.22, 1.00), (-0.58, 1.10), (-0.92, 1.34)], False, 8)[:-1]])
    mitte = np.array(bogen[0]); kerben = [rod((*(mitte + (bogen[1] + 0.022) * np.array([np.cos(w), np.sin(w)])), -0.3), (*(mitte + (bogen[1] + 0.022) * np.array([np.cos(w), np.sin(w)])), 0.3), r) for w, r in ((2.62, 0.058), (3.02, 0.040), (3.52, 0.050))]
    kopf = cut(axtblatt(bogen, seiten, [(0, 0.008), *((u, 0.075 + 0.125 * np.sin(min((u - 0.17) / 0.70, 1) * np.pi / 2)) for u in np.linspace(0.17, 1.2, 600))], 0.05), *kerben); auge = plate([(-0.20, 0.50), (0.22, 0.50), (0.29, 0.62), (0.29, 0.94), (0.22, 1.06), (-0.20, 1.06)], 0.46, 0.06)
    griff_ = stiel(-1.04, 1.20, 0.150, HOLZ_HELL, 15, krumm=0.05); leder = lederband(0.134, -0.80, -0.28, 3, 0.05, 0.2, 6)
    return [(near(union(kopf, auge), (-0.6, .56, 0), (0, .74, 0), .84), blank((-0.70, 0.72, 58, 0.075), (-0.52, 0.72, 58, 0.022))), griff_, (leder, LEDER_DUNKEL), (niete((0.03, 0.78, 0.23), radius=0.085), MESSING)], "werkzeug"


# --- Schaufeln (Blatt nach rechts oben) -------------------------------------------------------------------------------

def wood_shovel():
    um = curve([(-0.40, 0.14), (-0.43, 0.52), (-0.42, 0.92), (-0.36, 1.08), (0.0, 1.13), (0.36, 1.06), (0.42, 0.90), (0.43, 0.50), (0.39, 0.13), (0.17, 0.03), (-0.17, 0.04)], steps=5)
    blatt_ = cut(plate(um, 0.22, 0.06), rod((0.0, 0.52, 0.70), (0.02, 1.5, 0.64), 0.64, 0.68)); blatt_ = uneven(blatt_, lambda p: facets(p, 0.30, 3, (1, 0.4, 1)), 0.018)
    griff_ = stiel(-1.50, 0.46, 0.155, RINDE, 7, 1.05, ast=(-0.72, 2.7)); griff_ = (move(griff_[0], (0, 0, 0.10)), mit(griff_[1], where=lambda p, w=griff_[1].where: w(p - _vec3((0, 0, 0.10)))))
    kern = melt(0.08, rod((0, -0.2, 0.10), (0, 0.6, 0.10), 0.135), box((0, 0.3, 0), (0.22, 0.3, 0.10), 0.08)); band = union(strap(kern, (0, 0.27, 0.05), (0.14, 1, 0), 0.13, 0.055), strap(kern, (0, 0.10, 0.05), (-0.12, 1, 0), 0.12, 0.055))
    return [(near(blatt_, (0, .45, 0), (0, .75, 0), .62), mit(gemasert(1, ([(-0.27, 0.10), (-0.31, 0.42), (-0.25, 0.70), (-0.28, 1.00)], 0.022), ([(-0.08, 0.42), (-0.13, 0.62), (-0.07, 0.84), (-0.10, 1.10)], 0.026), ([(0.14, 0.36), (0.10, 0.60), (0.15, 0.82), (0.11, 1.06)], 0.022), ([(0.32, 0.10), (0.29, 0.40), (0.33, 0.66), (0.28, 0.98)], 0.018)), second=VERKOHLT, where=verkohlt(lambda p: p[:, 1] * 2.9 - 2.42))), griff_, (near(band, (0, .2, 0.05), radius=.45), LEDER_DUNKEL)], "werkzeug"


def stone_shovel():
    """Spatenblatt mit Schultern, spitz zulaufend, in der Mitte ausgeschlagen. Gerade Oberkante und flache Platte: das wäre ein Beil."""
    um = np.array([(-0.16, -0.22), (-0.17, -0.02), (-0.36, 0.02), (-0.47, 0.12), (-0.49, 0.40), (-0.45, 0.46), (-0.48, 0.55), (-0.42, 0.84), (-0.27, 1.10), (-0.10, 1.28), (0.03, 1.33), (0.14, 1.25), (0.21, 1.20), (0.36, 0.96), (0.45, 0.70), (0.49, 0.42), (0.47, 0.13), (0.37, 0.02), (0.18, -0.02), (0.16, -0.22)])
    platte = uneven(klinge(um, 0.26, 0.60), lambda p: 0.75 * facets(p, 0.34, 8, (1, 0.7, 1)) + 0.25 * facets(p, 0.12, 4), 0.030); platte = common(platte, plate(um, 0.9, 0.0))
    mulde = uneven(ball((0.0, 0.60, 0.42), (0.36, 0.66, 0.40)), lambda p: facets(p, 0.26, 3, (1, 0.6, 1)), 0.034); kopf = cut(platte, mulde)
    lage = _vec3((0, 0, 0.13)); teil, holz = stiel(-1.72, 0.22, 0.145, HOLZ_HELL, 14, 1.08, kerbe=(-1.00, 1)); griff_ = (move(teil, lage), mit(holz, where=lambda p, w=holz.where: w(p - lage)))
    kern = melt(0.10, rod((0, -0.6, 0.13), (0, 0.5, 0.13), 0.130), box((0, -0.05, 0.02), (0.12, 0.22, 0.10), 0.08)); schnur = lash(kern, (0, -0.12, 0.05), (0.12, 1, 0.0), 0.062, 3, strands=12, seed=2, wobble=0.22)
    return [(near(kopf, (0, .2, 0), (0, .85, 0), .62), STEIN), griff_, (near(schnur, (0, -.09, 0.05), radius=.45), SCHNUR)], "werkzeug"


def bronze_shovel():
    w = np.linspace(np.pi, 0, 25); um = np.concatenate([curve([(-0.13, 0.12), (-0.30, 0.10), (-0.42, 0.13), (-0.46, 0.24), (-0.46, 0.62)], False, 6), np.stack([0.46 * np.cos(w), 0.66 + 0.54 * np.sin(w)], 1), curve([(0.46, 0.62), (0.46, 0.24), (0.42, 0.13), (0.30, 0.10), (0.13, 0.12)], False, 6)]); o = WeicherUmriss(um)
    def blatt_(p):  # Schale mit gegossenem Randwulst, der genau dem Umriss folgt
        d = o(p[:, 0], p[:, 1]); z = p[:, 2] - 0.46 * (np.sqrt(p[:, 0] ** 2 + 0.004) - 0.22); dick = 0.040 + 0.040 * stufe(d, -0.13, -0.075)
        a, b = d + 0.035, np.abs(z) - dick + 0.035; return (np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2) + np.minimum(np.maximum(a, b), 0) - 0.035) * 0.85
    grat = rod((0, 0.05, 0.0), (0, 0.98, -0.06), 0.125, 0.025); huelse = cylinder((0, -0.36, 0), (0, 0.16, 0), 0.185, 0.150, 0.03); wulst = union(ring((0, -0.34, 0), (0, 1, 0), 0.170, 0.070), ring((0, 0.08, 0), (0, 1, 0), 0.140, 0.055))
    griff_ = stiel(-1.34, 0.1, 0.140, EICHE, 10, knauf=0.95, krumm=0.01); quer = lathe([(0, -0.42), (0.085, -0.415), (0.130, -0.36), (0.120, -0.20), (0.10, 0.0), (0.120, 0.20), (0.130, 0.36), (0.085, 0.415), (0, 0.42)]); mitte = _vec3((0, -1.40, 0)); quer_ = lambda p: quer((p - mitte)[:, [1, 0, 2]])
    muffe = union(cylinder((0, -1.26, 0), (0, -1.04, 0), 0.165, 0.150, 0.03), melt(0.05, strap(quer_, (0, -1.40, 0), (1, 0, 0), 0.20, 0.05), cylinder((0, -1.34, 0), (0, -1.16, 0), 0.13)))
    return [(near(union(melt(0.06, blatt_, grat, huelse), wulst), (0, 0.1, 0), (0, .75, 0), .58), GUSS), griff_, (near(quer_, (-0.42, -1.40, 0), (0.42, -1.40, 0), 0.16), mit(EICHE, grain=maser(0))), (near(muffe, (0, -1.25, 0), radius=0.36), GUSS)], "werkzeug"


def iron_shovel():
    links = glatt([(-0.42, 0.18), (-0.44, 0.50), (-0.39, 0.80), (-0.24, 1.06), (0.0, 1.30)], 0.10); um = np.concatenate([links, links[-2::-1] * [-1, 1], [(0.18, 0.12), (-0.18, 0.12)]])
    flach = klinge(um, 0.12, 0.6); blatt_ = lambda p: flach(np.stack([p[:, 0], p[:, 1], p[:, 2] - 0.44 * np.abs(p[:, 0]) + 0.05], -1)) * 0.86  # in der Mitte gefalzt: eine Hälfte hell, eine dunkel
    tritt = rod((0.10, 0.18, 0.02), (0.41, 0.18, 0.13), 0.066); huelse = cylinder((0, -0.42, 0), (0, 0.56, 0), 0.175, 0.07, 0.025); stange = stiel(-1.20, 0.0, 0.142, HOLZ_HELL, 16, knauf=0.95, krumm=0.01)
    buegel = tube(curve([(0.0, -1.04, 0), (0.20, -1.12, 0), (0.29, -1.28, 0), (0.28, -1.46, 0)], False, 8), 0.085); quer = rod((-0.31, -1.46, 0), (0.31, -1.46, 0), 0.115)
    return [(near(union(blatt_, mirror(tritt), huelse), (0, -0.05, 0), (0, .9, 0), .60), blank((-0.10, 0.80, 30, 0.070), (-0.10, 0.64, 30, 0.022))), stange, (near(mirror(buegel), (0, -1.26, 0), radius=0.5), SCHMIEDE), (quer, mit(HOLZ_DUNKEL, grain=maser(0))), (niete((0, -0.20, 0.155), radius=0.08), MESSING)], "werkzeug"


# --- Schwerter --------------------------------------------------------------------------------------------------------

def wood_sword():
    um = curve([(-0.26, -0.34), (-0.27, 0.2), (-0.28, 0.72), (-0.25, 1.04), (-0.13, 1.30)], False, 6); um = np.concatenate([um, [(0.03, 1.52)], curve([(0.16, 1.26), (0.27, 1.00), (0.29, 0.70), (0.28, 0.2), (0.26, -0.34)], False, 6)])
    kerben = [turn(box((x, y, 0), (0.05, 0.05, 0.3), 0.01), roll=45, about=(x, y, 0)) for x, y in ((0.315, 0.60), (-0.305, 0.22), (-0.300, 0.86))]
    blatt_ = uneven(cut(klinge(um, 0.25, 0.75), *kerben), lambda p: facets(p, 0.30, 7, (1, 0.35, 1)), 0.016)
    quer, rinde = stiel(-0.60, 0.60, 0.125, RINDE, 11, 1.0, 0.035); dreh = matrix(roll=90 - 6); mitte = _vec3((0, -0.34, 0.03)); hin = lambda f: lambda p: f((p - mitte) @ dreh); stange = (hin(quer), mit(rinde, where=hin(rinde.where), grain=hin(rinde.grain)))
    kern = rod((0, -0.40, 0), (0, -1.06, 0), 0.115, 0.105); leder = lederband(0.112, -1.06, -0.46, 3, 0.055, 0.2, 2); knauf = uneven(ball((0, -1.16, 0), (0.19, 0.16, 0.17)), lambda p: facets(p, 0.2, 2), 0.02)
    band = kreuz(melt(0.06, box((0, -0.34, 0.02), (0.13, 0.13, 0.13), 0.08)), (0, -0.34, 0.02), 0.065, (1, 1), (45, 135), strands=0, sink=0.55)
    return [(near(blatt_, (0, -0.3, 0), (0, 1.5, 0), 0.36), gemasert(1, ([(-0.15, -0.26), (-0.17, 0.20), (-0.13, 0.62), (-0.16, 1.00)], 0.022), ([(0.01, -0.10), (-0.02, 0.36), (0.03, 0.80), (0.01, 1.32)], 0.028), ([(0.17, -0.28), (0.15, 0.10), (0.18, 0.46), (0.14, 0.86)], 0.022))), (near(stange[0], (-0.60, -0.34, 0.03), (0.60, -0.34, 0.03), 0.22), stange[1]), (union(kern, leder, near(band, (0, -0.34, 0), radius=0.35)), LEDER_DUNKEL), (knauf, KOPF_HOLZ)], "werkzeug"


def stone_sword():
    um = [(-0.25, -0.40), (-0.28, -0.02), (-0.29, 0.18), (-0.22, 0.25), (-0.29, 0.32), (-0.30, 0.66), (-0.24, 0.73), (-0.29, 0.80), (-0.25, 1.08), (-0.12, 1.34), (0.02, 1.54), (0.15, 1.30), (0.27, 1.02), (0.30, 0.92), (0.23, 0.85), (0.31, 0.77), (0.31, 0.46), (0.24, 0.40), (0.30, 0.32), (0.29, -0.02), (0.25, -0.40)]
    klinge = uneven(behauen(um, [(0.0, -0.36), (0.015, 0.2), (-0.015, 0.8), (0.01, 1.50)], 0.25, 0.42, 0.05, seed=33), lambda p: facets(p, 0.13, 4), 0.007)
    griff_ = stiel(-1.22, -0.30, 0.145, HOLZ_HELL, 17, 1.3, 0.01); quer = turn(uneven(rod((-0.50, -0.38, 0.0), (0.50, -0.38, 0.0), 0.110, 0.120), lambda p: facets(p, 0.2, 3, (0.4, 1, 1)), 0.02), roll=5, about=(0, -0.38, 0))
    kern = melt(0.08, box((0, -0.36, 0), (0.15, 0.14, 0.15), 0.09), rod((0, -0.7, 0), (0, 0, 0), 0.13)); schnur = union(kreuz(kern, (0, -0.36, 0), 0.078, winkel=(45, 135), seed=3), lash(rod((0, -1.2, 0), (0, 0, 0), 0.128), (0, -0.78, 0), (0.06, 1, 0.03), 0.075, 2, strands=12, seed=2))
    return [(near(klinge, (0, -0.3, 0), (0, 1.5, 0), 0.40), STEIN), griff_, (quer, mit(HOLZ_HELL, grain_by=0.60, grain=maser(0, 0.08), second=HOLZ_GESCHNITZT.labs, where=lambda p: stufe(np.abs(p[:, 0]), 0.54, 0.56))), (near(schnur, (0, -0.52, 0), radius=.55), SCHNUR)], "werkzeug"


def bronze_sword():
    links = glatt([(-0.25, -0.36), (-0.20, -0.10), (-0.21, 0.18), (-0.31, 0.62), (-0.34, 0.90), (-0.24, 1.22), (0.0, 1.55)], 0.12); um = np.concatenate([links, links[-2::-1] * [-1, 1]])
    blatt_ = klinge(um, 0.24, 0.36); grat = rod((0, -0.36, 0.05), (0, 1.28, -0.01), 0.095, 0.03)
    heft = curve([(-0.40, -0.30), (-0.36, -0.46), (-0.18, -0.54), (0, -0.56), (0.18, -0.54), (0.36, -0.46), (0.40, -0.30), (0.26, -0.24), (0.12, -0.30), (0, -0.34), (-0.12, -0.30), (-0.26, -0.24)], steps=4); schulter = uneven(plate(heft, 0.30, 0.09), lambda p: waves(p, 0.4, 2), 0.01)
    kern = rod((0, -0.50, 0), (0, -1.02, 0), 0.125, 0.115); leder = lederband(0.122, -1.04, -0.56, 3, 0.055, 0.2, 5)
    wulst = ring((0, -0.60, 0), (0, 1, 0), 0.115, 0.06); knauf = union(cylinder((0, -1.16, 0), (0, -1.02, 0), 0.24, 0.20, 0.05), ball((0, -1.19, 0), (0.12, 0.09, 0.12)))
    return [(near(union(melt(0.05, blatt_, grat), schulter, wulst), (0, -0.4, 0), (0, 1.4, 0), 0.48), GUSS), (union(kern, leder), LEDER_DUNKEL), (knauf, GUSS)], "werkzeug"


def iron_sword():
    um = [(-0.255, -0.62), (-0.26, -0.1), (-0.245, 0.88), (-0.18, 1.22), (0.0, 1.56), (0.175, 1.23), (0.245, 0.90), (0.26, -0.1), (0.255, -0.62)]
    kehle = rod((0, -0.63, 0.185), (0, 0.94, 0.100), 0.145, 0.012)
    klinge = near(cut(blade(um, 0.17, 0.45), kehle, mirror(kehle, 2)), (0, -0.6, 0), (0, 1.56, 0), 0.32)
    bogen = curve([(-0.64, -0.24, 0), (-0.52, -0.33, 0), (-0.26, -0.38, 0), (0, -0.38, 0), (0.26, -0.38, 0), (0.52, -0.33, 0), (0.64, -0.24, 0)], closed=False, steps=4)
    stange = melt(0.05, tube(bogen, np.interp(np.abs(np.linspace(-1, 1, len(bogen))), [0, 0.6, 1], [0.12, 0.10, 0.12])), box((0, -0.38, 0), (0.17, 0.14, 0.15), 0.05))
    kern = rod((0, -0.44, 0), (0, -0.92, 0), 0.138, 0.130); leder = lederband(0.136, -0.94, -0.46, 3, 0.055, 0.2, 2)
    knauf = melt(0.03, uneven(ball((0, -1.08, 0), (0.22, 0.19, 0.17)), lambda p: facets(p, 0.18, 2), 0.012), cylinder((0, -0.96, 0), (0, -0.91, 0), 0.155))
    tief = lambda f: move(f, (0, -0.28, 0))
    return [(klinge, blank((0, 0.86, 32, 0.085), (0, 0.67, 32, 0.026), (0, -0.02, 32, 0.040))), (tief(union(stange, knauf)), SCHMIEDE), (tief(union(kern, leder)), LEDER_DUNKEL), (tief(union(niete((0, -0.38, 0.15), radius=0.075), niete((0, -1.08, 0.165), radius=0.06))), MESSING)], "werkzeug"


NAMEN = [f"{s}_{a}" for a in ("pickaxe", "axe", "shovel", "sword") for s in ("wood", "stone", "bronze", "iron")]


if __name__ == "__main__":
    for n in [n for n in NAMEN if n in sys.argv[1:]] or NAMEN:
        modell, art, *mehr = globals()[n](); bild(modell, art, "items/" + n, **(mehr[0] if mehr else {}))
    blatt(os.path.join(PROBE, "blatt_werkzeug.png"), ["items/" + n for n in NAMEN if os.path.exists(os.path.join(ZIEL, "items", n + ".png"))], 4)
