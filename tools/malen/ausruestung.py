"""Waffen und Ausrüstung: elf Bilder. python3 ausruestung.py macht alle und das Blatt, python3 ausruestung.py bow nur eines.
Schusswaffen sind waagerecht gebaut (Mündung bei +x, unten ist -y), die Kamera WAFFE legt sie schräg wie das Werkzeug."""
from werkstoffe import *
from werkstoffe import _auftreffen
import werkstoffe
from faehigkeiten import pfeil  # derselbe Pfeil wie in arrow_fan und arrow_rain


def _feiner_schatten():
    """photo() aus formen.py mit engeren Schritten beim Schlagschatten (sonst wirft die Deckenrolle Streifen) und der Kantenregel aus werkstoffe.py."""
    text = open(formen.__file__, encoding="utf-8").read(); text = text[text.index("def photo("):text.index("def finish(")]
    for alt, neu in (("range(26)", "range(48)"), ("0.02, 0.14)", "0.012, 0.055)"), ("mat.edge * 0.38", "mat.edge * 0.38 * (0.25 + 0.75 * wrap[s])"), ("_studio(bounce[s])", "getattr(mat, 'spiegel', _studio)(bounce[s])")):
        assert alt in text, alt; text = text.replace(alt, neu)
    raum = dict(vars(formen)); exec(text, raum); return raum["photo"]


photo = werkstoffe.photo = _feiner_schatten()  # bild() benutzt ihn von hier an auch


def _ruhiger_spiegel(r):
    """Spiegelbild für große gewölbte Platten: weicher Horizont statt harter Kante, dafür senkrechte Lichtbahnen, die an der Wölbung herunterlaufen."""
    up = r[:, 1] + 0.12 * r[:, 0]; x = r[:, 0] + 0.10 * r[:, 1]; bahn = lambda m, b, s: 1 - stufe(np.abs(x - m), b - s, b + s)
    v = 0.10 + 0.40 * stufe(up, -0.45, 0.75) - 0.10 * np.exp(-((up + 0.10) / 0.18) ** 2) - 0.14 * bahn(-0.16, 0.16, 0.12)
    v = v + 0.85 * bahn(-0.50, 0.13, 0.07) * stufe(up, -0.60, 0.10) + 0.34 * bahn(0.34, 0.07, 0.05) * stufe(up, -0.8, 0.2); return np.clip(v + 0.35 * stufe(r @ KEY, 0.80, 1.0), 0.02, 1.1)


def beule(teil, feld_, hoch):
    """Wie uneven(), aber die Beulen laufen nach außen weich aus: Riemen und Nähte, die sich anschmiegen, bekommen sonst Streifen."""
    def f(p):
        d = teil(p); i = np.nonzero(np.abs(d) < 0.30)[0]
        if len(i): d[i] -= (feld_(p[i]) - 0.5) * 2 * hoch * (1 - stufe(np.abs(d[i]), 0.10, 0.30))
        return d
    return f


def nah(teil, punkte, radius, rand=0.2):
    """Nur fürs Tempo, wie near() für krumme Teile: Weiter weg als rand vom groben Schlauch durch punkte wird bloß der Schlauch gemessen."""
    huelle = tube(np.array([(*q, 0) for q in punkte]), radius)
    def f(p):
        d = huelle(p); i = np.nonzero(d < rand)[0]
        if len(i): d[i] = teil(p[i])
        return d
    return f


ROT = Material(["#240811", "#661722", "#ad2e28", "#dc6546", "#f9cda2"], gloss=0.45, tight=22, grain=flecken(0.3, 0.05), grain_by=0.12, edge=0.8)  # lackiertes Holz, dasselbe Rot wie die Streifen der Decke
FADEN_ROT = mit(ROT, gloss=0.06)
NUSS = mit(HOLZ_DUNKEL, labs=np.array([oklab(rgb(c)) for c in ("#1d0c0e", "#4c241b", "#8a4d2c", "#bd8350", "#eecb98")]), grain=maser(0, 0.07), grain_by=0.55, gloss=0.22)  # geölter Schaft, eine Stufe heller als HOLZ_DUNKEL
HORN = mit(FEDER, labs=FEDER.labs * [0.95, 1, 1] + [0, 0.002, 0.012], grain=flecken(0.2, 0.05), grain_by=0.10, gloss=0.25)
HUELSE = mit(MESSING, labs=np.array([oklab(rgb(c)) for c in ("#2a1408", "#7a4a10", "#cf9c28", "#f4d560", "#ffeea8")]), metal=0.55, gloss=0.5)  # Messing in großen Flächen: Schatten wärmer (sonst oliv), Glanz nicht ausgebrannt
PANZER = mit(EISEN, labs=EISEN.labs * [[1], [1], [1], [1], [0.93]], metal=0.68, gloss=0.10, tight=8, grain=flecken(0.4, 0.06), grain_by=0.08, spiegel=_ruhiger_spiegel)  # Brustplatten und Schulterkappen: weicher Glanz ohne harte Kante
PLATTE = mit(EISEN, labs=EISEN.labs * [[1], [1], [1], [1], [0.95]], metal=0.48, gloss=0.35, grain=flecken(0.4, 0.06), grain_by=0.12)  # Eisen in großen Flächen: ruhiger, ohne Hammerspuren
BRONZE_GUSS = mit(BRONZE, labs=BRONZE.labs * [[1], [1], [1], [1], [0.95]] + [[0.03, 0, 0], [0.06, 0, 0], [0.04, 0, 0], [0, 0, 0], [0, 0, 0]], metal=0.74, gloss=0.12, tight=8, spiegel=_ruhiger_spiegel)
BLEI = Material(["#10131d", "#333a49", "#6a7280", "#a0a7b0", "#eceff0"], gloss=0.30, tight=9, metal=0.08, grain=flecken(0.25, 0.05), grain_by=0.14, edge=0.7)
SEELE = mit(PULVER, grain=None, edge=0.0, gloss=0.0)  # das Dunkel im Lauf
DUNKLES_LEDER = mit(LEDER_DUNKEL, grain_by=0.10, edge=0.35, labs=LEDER_DUNKEL.labs * [[1], [0.95], [0.85], [0.82], [0.85]])  # deutlich dunkler als helles Leder und Schaftholz
WAFFE = dict(roll=48 - 6, yaw=-24, pitch=12)


def bow():
    """Gespannter Reflexbogen: geschwungene Arme aus hellem Holz mit dunklem Rücken, Enden aus Horn, Ledergriff, zwei rote Bänder."""
    halb = [(-0.50, 0.0), (-0.49, 0.22), (-0.40, 0.52), (-0.17, 0.83), (0.06, 1.05), (0.17, 1.22), (0.16, 1.38), (0.05, 1.51), (-0.09, 1.57)]
    linie = curve([(x + 0.02, -y) for x, y in halb[:0:-1]] + halb, False, 4); weg = np.abs(np.linspace(-1, 1, len(linie))); lauf = np.gradient(linie, axis=0); lauf /= np.sqrt((lauf ** 2).sum(1))[:, None]; aussen = np.stack([-lauf[:, 1], lauf[:, 0]], 1)
    breit = np.interp(weg, [0, 0.10, 0.27, 0.48, 0.68], [0.125, 0.145, 0.215, 0.180, 0.125]); tief = np.interp(weg, [0, 0.25, 0.68], [0.14, 0.17, 0.11]); rueck = linie + aussen * (breit * 0.86)[:, None]; mitte, ende = len(linie) // 2, int(len(linie) * 0.34)
    def stueck(a, b):  # Stück des Bogenarms von Punkt a bis b: Holz und dunkler Rücken. Halbe Arme und kurze Stücke rechnen viel schneller als der ganze
        s = slice(max(a, mitte - ende), min(b, mitte + ende) + 1); huelle = lambda teil, l: nah(teil, l[np.linspace(0, len(l) - 1, max(3, len(l) // 5)).astype(int)], 0.29); return huelle(holm(linie[s], breit[s], tief[s], 0.055), linie[s]), huelle(holm(rueck[s], breit[s] * 0.30, tief[s] + 0.022, 0.03), rueck[s])
    oben, unten = stueck(mitte, len(linie)), stueck(0, mitte); holz, ruecken = union(oben[0], unten[0]), union(oben[1], unten[1])
    kern = rod((-0.49, -0.21, 0), (-0.49, 0.21, 0), 0.140); leder = near(union(kern, lash(kern, (-0.49, 0, 0), (0.06, 1, 0.05), 0.076, 4, gap=0.128, strands=0, seed=3, sink=0.60)), (-0.49, 0, 0), radius=0.45)
    baender = []
    for z, b in ((0.26, 0.15), (-0.27, 0.13)): i = np.argmin(np.abs(np.linspace(-1, 1, len(linie)) - z)); o = (*linie[i], 0); baender.append(near(strap(union(*stueck(i - 10, i + 10)), o, (*lauf[i], 0.04), b, 0.055, 0.025), o, radius=0.36))
    horn, schleife = [], []
    for m in (1, -1):
        l = curve([(x + 0.02, m * y) for x, y in halb], False, 18)[91:]; horn.append(near(holm(l, np.interp(np.linspace(0, 1, len(l)), [0, 0.45, 1], [0.150, 0.135, 0.055]), np.linspace(0.135, 0.07, len(l)), 0.045), (0.06, m * 1.38, 0), radius=0.45))
        i = np.argmin(np.abs(np.linspace(-1, 1, len(linie)) - 0.625 * m)); o = (*linie[i], 0); schleife.append(near(lash(union(*stueck(i - 9, i + 9), horn[-1]), o, (*lauf[i], 0.08), 0.052, 2, strands=10, seed=i), o, radius=0.30))
    sehne = near(rope([(0.25, -1.20, 0), (0.27, 0, 0), (0.25, 1.20, 0)], 0.048, 7), (0.26, -1.2, 0), (0.26, 1.2, 0), 0.10)
    return [(holz, HOLZ_HELL), (ruecken, mit(HOLZ_DUNKEL, grain_by=0.2)), (leder, LEDER_DUNKEL), (union(*baender), FADEN_ROT), (union(*horn), HORN), (union(sehne, *schleife), SCHNUR)], "werkzeug"


def arrow():
    """Drei Pfeile als Fächer, in der Mitte rot zusammengebunden. Der Pfeil selbst steht in faehigkeiten.py und ist in allen Bildern derselbe."""
    teile = [[], [], [], []]
    for i, (dreh, tief, hoch, k) in enumerate([(30, -0.17, -0.04, 1.08), (-28, -0.02, -0.08, 1.11), (1, 0.17, 0.03, 1.17)]):
        for liste, (t, w) in zip(teile, pfeil(2.3, 1.02, 0.25)):
            liste.append((near(move(turn(scale(t, k), yaw=(8, -6, 3)[i], roll=dreh), (0, hoch, tief)), matrix(roll=dreh) @ np.array([0, -1.15 * k, 0]) + (0, hoch, tief), matrix(roll=dreh) @ np.array([0, 1.15 * k, 0]) + (0, hoch, tief), 0.36), w))
    bund = union(*[t for t, _ in teile[0]]); schnur = near(lash(bund, (0, -0.04, 0), (0.10, 1, 0.05), 0.075, 2, strands=12, seed=7, sink=0.45), (0, -0.02, 0), radius=0.55)
    werk = [HOLZ_HELL, mit(EISEN, metal=0.45, labs=EISEN.labs * [[1], [1.05], [1], [0.95], [0.93]]), *[l[0][1] for l in teile[2:]]]  # Stahl etwas dunkler als vor dem farbigen Feld
    return [(union(*[t for t, _ in l]), w) for l, w in zip(teile, werk)] + [(schnur, SCHNUR)], "werkzeug"





def _x(a, b, ra, rb=None, y=0.0, z=0.0, rund=0.03):
    """Rohr oder Trommel in Laufrichtung von x = a bis x = b."""
    return cylinder((a, y, z), (b, y, z), ra, rb, rund)


def pistol():
    """Schwere Vorderlader-Pistole: langer Lauf, stark geknickter Griff aus Nussbaum, glatte Schlossplatte aus Messing, ein geschwungener Hahn."""
    linie = curve([(0.74, -0.05), (0.32, -0.06), (-0.12, -0.05), (-0.42, -0.12), (-0.60, -0.38), (-0.72, -0.70), (-0.80, -1.00)], False, 5); weg = np.linspace(0, 1, 31)
    schaft = holm(linie, np.interp(weg, [0, 0.33, 0.5, 0.67, 0.83, 1], [0.135, 0.165, 0.220, 0.205, 0.190, 0.235]), np.interp(weg, [0, 0.5, 0.8, 1], [0.15, 0.19, 0.16, 0.18]), 0.10)
    schaft = nah(beule(schaft, lambda p: facets(p, 0.26, 4, (0.5, 1, 1)), 0.006), linie[::5], 0.30)
    lauf = cut(union(melt(0.08, _x(-0.48, 1.18, 0.200, 0.165, 0.15), _x(1.00, 1.24, 0.155, 0.210, 0.15)), _x(-0.52, 0.02, 0.222, 0.216, 0.15, rund=0.04)), _x(0.9, 1.5, 0.110, 0.170, 0.15, rund=0.01))
    koerper = union(schaft, lauf); band = near(strap(koerper, (0.52, 0, 0), (1, 0.03, 0), 0.13, 0.045, 0.018), (0.52, 0, 0), radius=0.42); muendung = near(ring((1.22, 0.15, 0), (1, 0, 0), 0.192, 0.048), (1.22, 0.15, 0), radius=0.26)
    kappe = near(melt(0.06, common(grow(schaft, 0.036), ball((-0.86, -1.14, 0), 0.31)), ball((-0.83, -1.17, 0), 0.09)), (-0.82, -1.04, 0), radius=0.40)
    platte = near(plate(curve([(-0.56, -0.06), (-0.40, 0.08), (-0.06, 0.09), (0.18, 0.04), (0.28, -0.03), (0.12, -0.10), (-0.16, -0.14), (-0.42, -0.18)], steps=5), 0.07, 0.025, 0.205), (-0.14, -0.04, 0.2), radius=0.50)
    hahn = near(union(cylinder((-0.26, -0.02, 0.18), (-0.26, -0.02, 0.33), 0.125, rounding=0.03), holm(curve([(-0.26, -0.02), (-0.42, 0.09), (-0.52, 0.27), (-0.45, 0.46), (-0.22, 0.47)], False, 5), np.interp(np.linspace(0, 1, 21), [0, 0.5, 0.8, 1], [0.105, 0.085, 0.095, 0.125]), 0.085, 0.03, 0.26),
        holm(curve([(-0.46, 0.42), (-0.57, 0.53), (-0.69, 0.56)], False, 4), np.linspace(0.085, 0.045, 9), 0.075, 0.03, 0.26)), (-0.38, 0.28, 0.26), radius=0.56)
    buegel = near(holm(curve([(0.14, -0.14), (0.12, -0.40), (-0.08, -0.54), (-0.34, -0.53), (-0.60, -0.46)], False, 5), 0.042, 0.075, 0.025), (-0.18, -0.34, 0), radius=0.46)
    seele = near(_x(0.90, 1.185, 0.155, y=0.15), (1.04, 0.15, 0), radius=0.24); abzug = near(holm(curve([(-0.24, -0.18), (-0.27, -0.29), (-0.22, -0.39)], False, 3), 0.034, 0.035, 0.02), (-0.24, -0.28, 0), radius=0.17); schraube = near(niete((-0.26, -0.02, 0.32), radius=0.060), (-0.26, -0.02, 0.33), radius=0.1)
    return [(schaft, NUSS), (near(lauf, (-0.5, 0.15, 0), (1.24, 0.15, 0), 0.26), PLATTE), (seele, SEELE), (union(hahn, abzug), mit(EISEN, grain_by=0.06)), (union(band, muendung, kappe, buegel, platte, schraube), HUELSE)], "werkzeug", dict(dreh=WAFFE)


def machine_gun():
    """Frühes Maschinengewehr: langer glatter Lauf, hinten drei dicke Kühlrippen, dunkle Trommel mit sichtbaren Patronen, breiter Holzkolben."""
    lauf = cut(union(_x(0.10, 1.36, 0.128, 0.120, 0.10), _x(1.24, 1.40, 0.155, 0.168, 0.10)), _x(1.30, 1.7, 0.095, y=0.10, rund=0.01)); mantel = union(_x(0.08, 0.60, 0.140, y=0.10), *[_x(x, x + 0.095, r, y=0.10, rund=0.028) for x, r in ((0.14, 0.215), (0.30, 0.205), (0.46, 0.195))])
    kasten = box((-0.24, 0.07, 0), (0.34, 0.195, 0.175), 0.05); deckel = near(box((-0.26, 0.275, 0), (0.22, 0.055, 0.12), 0.03), (-0.26, 0.27, 0), radius=0.30)
    m = (0.02, -0.32); trommel = near(cylinder((*m, -0.16), (*m, 0.20), 0.310, rounding=0.05), (*m, 0), radius=0.42); reif = near(ring((*m, 0.180), (0, 0, 1), 0.306, 0.022), (*m, 0.17), radius=0.37)
    nabe = near(cylinder((*m, 0.15), (*m, 0.225), 0.150, rounding=0.035), (*m, 0.2), radius=0.20); o = [np.array([m[0] + 0.232 * np.cos(w), m[1] + 0.232 * np.sin(w)]) for w in np.radians(np.arange(6) * 60 + 12)]
    patronen = near(union(*[cylinder((*q, 0.12), (*q, 0.245), 0.047, rounding=0.018) for q in o]), (*m, 0.18), radius=0.36)
    kolben = plate(curve([(-0.46, 0.17), (-0.72, 0.15), (-1.02, 0.14), (-1.36, 0.13), (-1.42, -0.16), (-1.40, -0.50), (-1.28, -0.55), (-1.00, -0.35), (-0.74, -0.14), (-0.46, -0.06)], steps=5), 0.27, 0.07); kolben = beule(kolben, lambda p: facets(p, 0.3, 4, (0.5, 1, 1)), 0.006)
    platte = near(common(grow(kolben, 0.035), lambda p: p[:, 0] + 1.27), (-1.36, -0.2, 0), radius=0.46)
    griff_h = near(holm(curve([(-0.42, -0.06), (-0.50, -0.28), (-0.62, -0.56)], False, 4), [0.115, 0.11, 0.10, 0.10, 0.105, 0.11, 0.115, 0.125, 0.125], 0.12, 0.06), (-0.42, -0.1, 0), (-0.62, -0.56, 0), 0.18)
    schiene = near(holm([(0.06, -0.10), (0.60, -0.085), (0.78, -0.03)], [0.085, 0.08, 0.055], 0.11, 0.05), (0.1, -0.1, 0), (0.78, -0.03, 0), 0.15)
    baender = union(near(ring((0.72, 0.10, 0), (1, 0, 0), 0.135, 0.050), (0.72, 0.1, 0), radius=0.21), near(_x(-0.62, -0.52, 0.175, y=0.05), (-0.57, 0.05, 0), radius=0.22)); seele = near(_x(1.20, 1.375, 0.110, y=0.10), (1.28, 0.1, 0), radius=0.17); visier = near(holm([(1.24, 0.19), (1.22, 0.33)], [0.060, 0.045], 0.045, 0.02), (1.23, 0.26, 0), radius=0.16)
    hebel = near(union(rod((-0.34, 0.12, 0.15), (-0.34, 0.12, 0.27), 0.035), ball((-0.34, 0.12, 0.30), 0.065)), (-0.34, 0.12, 0.23), radius=0.17)
    return [(union(near(lauf, (0.1, 0.1, 0), (1.40, 0.1, 0), 0.18), near(mantel, (0.08, 0.1, 0), (0.6, 0.1, 0), 0.23)), PLATTE), (union(kasten, deckel, trommel, nabe, visier), STAHL_DUNKEL), (seele, SEELE), (union(reif, patronen, baender, platte, hebel), HUELSE), (union(near(kolben, (-0.5, 0.0, 0), (-1.22, -0.16, 0), 0.46), griff_h, schiene), NUSS)], "werkzeug", dict(dreh=WAFFE)


def rocket_launcher():
    """Langes, gleich dickes Rohr mit Holzmantel und Lederpolster, hinten ein weiter Trichter, vorn schaut nur die Spitze der Rakete heraus."""
    R = 0.225; stab = _x(-1.3, 1.5, R); rohr = cut(_x(-1.00, 1.16, R), _x(0.7, 1.5, R - 0.035)); trichter = cut(union(_x(-1.36, -1.00, 0.44, 0.21, rund=0.03), near(ring((-1.35, 0, 0), (1, 0, 0), 0.425, 0.045), (-1.35, 0, 0), radius=0.5)), _x(-1.7, -1.12, 0.40, 0.19, rund=0.01))
    mantel = near(beule(cut(_x(-0.66, 0.74, R + 0.075, rund=0.045)), lambda p: 0.5 + 0.5 * np.cos(np.arctan2(p[:, 2], p[:, 1]) * 8), 0.010), (-0.66, 0, 0), (0.74, 0, 0), 0.34)
    ringe = [near(strap(stab, (x, 0, 0), (1, 0, 0), b, h, 0.03), (x, 0, 0), radius=0.40) for x, b, h in ((1.09, 0.14, 0.075), (0.68, 0.10, 0.115), (-0.62, 0.10, 0.115), (-0.98, 0.10, 0.07))]
    leder = near(beule(strap(stab, (0.06, 0, 0), (1, 0, 0), 0.42, 0.115, 0.03), lambda p: waves(p, 0.30, 3), 0.010), (-0.1, 0, 0), (0.22, 0, 0), 0.40)
    naht = near(stitch(leder, Strokes([l for k in (-0.10, 0.22) for l in dashes([(k, -0.4), (k + 0.01, 0.4)], 0.08, 0.05, seed=3)]), 0.018), (-0.1, 0, 0), (0.22, 0, 0), 0.42)
    seele = near(cut(_x(0.60, 1.162, R - 0.022, rund=0.01), _x(0.72, 1.6, R - 0.055)), (0.65, 0, 0), (1.1, 0, 0), 0.24); spitze = near(move(turn(drehteil(curve([(0, 0.30), (0.03, 0.285), (0.09, 0.18), (0.130, 0.04), (0.140, -0.10), (0.140, -0.3), (0, -0.3)], False, 6)), roll=-90), (1.00, 0, 0)), (0.96, 0, 0), radius=0.38)
    stuetze = union(near(holm([(-0.44, -0.20), (-0.50, -0.56)], [0.15, 0.13], 0.14, 0.05), (-0.47, -0.38, 0), radius=0.33), near(holm(curve([(-0.16, -0.68), (-0.34, -0.60), (-0.62, -0.59), (-0.84, -0.68)], False, 5), np.interp(np.linspace(0, 1, 16), [0, 0.5, 1], [0.10, 0.145, 0.10]), 0.21, 0.08), (-0.51, -0.66, 0), radius=0.54))
    griff_v = near(holm(curve([(0.30, -0.24), (0.25, -0.48), (0.15, -0.78)], False, 4), [0.12, 0.115, 0.105, 0.105, 0.11, 0.115, 0.125, 0.135, 0.135], 0.125, 0.06), (0.30, -0.24, 0), (0.15, -0.78, 0), 0.19)
    buegel = near(holm(curve([(0.62, -0.26), (0.60, -0.46), (0.42, -0.55), (0.20, -0.52)], False, 4), 0.036, 0.065, 0.02), (0.42, -0.42, 0), radius=0.33); abzug = near(holm(curve([(0.46, -0.26), (0.43, -0.34), (0.46, -0.42)], False, 3), 0.030, 0.035, 0.015), (0.45, -0.34, 0), radius=0.14)
    return [(union(near(rohr, (-1.0, 0, 0), (1.16, 0, 0), 0.25), abzug), PLATTE), (union(near(trichter, (-1.2, 0, 0), radius=0.52), *ringe, buegel), HUELSE), (union(mantel, griff_v), NUSS), (union(leder, stuetze), DUNKLES_LEDER), (naht, SCHNUR), (seele, SEELE), (spitze, ROT)], "werkzeug", dict(dreh=WAFFE)


def bullets():
    """Drei kurze Messinghülsen mit runden Bleikugeln, von einem Lederband gehalten, davor eine lose Kugel."""
    huelse = [(0, -0.80), (0.255, -0.80), (0.275, -0.77), (0.275, -0.70), (0.235, -0.67), (0.235, -0.63), (0.270, -0.59), (0.262, 0.28), (0.235, 0.33), (0, 0.33)]
    w = np.linspace(-0.9, np.pi / 2, 60); kopf = [(0, 0.17), *zip(0.232 * np.cos(w), 0.36 + 0.232 * np.sin(w))]
    lagen = [((-0.36, 0.02, -0.06), 9, 0.97), ((0.35, 0.05, -0.16), -8, 1.0), ((0.02, -0.06, 0.26), 2, 1.0)]
    stell = lambda t, o, w, k: near(move(turn(scale(t, k), roll=w), o), np.array(o) + matrix(roll=w) @ np.array([0, -0.52, 0]), np.array(o) + matrix(roll=w) @ np.array([0, 0.48, 0]), 0.33)
    huelsen = [stell(drehteil(huelse), *l) for l in lagen]; band = near(strap(melt(0.35, *huelsen), (0, -0.20, 0), (0.05, 1, 0), 0.26, 0.070, 0.025), (0, -0.2, 0), radius=0.85); faden = near(stitch(band, Strokes(dashes([(-0.75, -0.115), (0.75, -0.17)], 0.075, 0.05, seed=1) + dashes([(-0.75, -0.265), (0.75, -0.315)], 0.075, 0.05, seed=2)), 0.017, 0.0), (0, -0.2, 0), radius=0.88)
    kugel = beule(union(ball((-0.52, -0.62, 0.52), 0.235), ring((-0.52, -0.62, 0.52), (0.45, 0.85, -0.25), 0.232, 0.013)), lambda p: waves(p, 0.22, 3), 0.012)  # mit Gussnaht
    return [(union(*huelsen), HUELSE), (union(*[stell(drehteil(kopf), *l) for l in lagen], kugel), BLEI), (band, LEDER_DUNKEL), (faden, SCHNUR)], "brocken"


def rocket():
    """Bauchige Rakete: genieteter Leib aus Eisen, rote Spitze und rote Flossen, Ringe und Düse aus Messing."""
    leib = drehteil(curve([(0, 1.18), (0.05, 1.14), (0.17, 0.92), (0.31, 0.62), (0.385, 0.28), (0.375, -0.06), (0.30, -0.42), (0.21, -0.68), (0, -0.70)], False, 20))
    duese = near(cut(cylinder((0, -0.62, 0), (0, -0.98, 0), 0.17, 0.27, 0.03), cylinder((0, -0.90, 0), (0, -1.2, 0), 0.19, 0.24, 0.01)), (0, -0.8, 0), radius=0.36)
    ringe = [near(strap(leib, (0, y, 0), (0.0, 1, 0), b, 0.065, 0.025), (0, y, 0), radius=0.48) for y, b in ((0.50, 0.12), (-0.40, 0.10))]
    um = curve([(0.18, -0.12), (0.40, -0.22), (0.62, -0.50), (0.72, -0.86), (0.70, -1.10), (0.58, -1.02), (0.42, -0.84), (0.18, -0.68)], steps=5)
    flosse = plate(um, 0.13, 0.05); flossen = union(*[near(turn(flosse, yaw=w), matrix(yaw=w) @ np.array([0.42, -0.62, 0]), radius=0.58) for w in (12, -108, 132)])
    nieten = near(union(*[niete((0.383 * np.sin(w), y, 0.383 * np.cos(w)), (np.sin(w), 0, np.cos(w)), 0.055, seed=i) for i, (w, y) in enumerate([(-0.62, 0.31), (0.12, 0.32), (0.86, 0.30)])]), (0, 0.25, 0), radius=0.48)
    spitze = common(leib, lambda p: 0.50 - p[:, 1]); rumpf = common(leib, lambda p: p[:, 1] - 0.50)
    return [(rumpf, PLATTE), (spitze, ROT), (union(duese, *ringe, nieten), HUELSE), (flossen, ROT)], "werkzeug"


def leather_pouch():
    """Kleiner Lederbeutel: praller Bauch, gerafft und mit einer Schnur zugebunden, oben ein ausgefranster Kragen."""
    um = curve([(0, -0.86), (0.36, -0.84), (0.66, -0.68), (0.78, -0.36), (0.68, -0.02), (0.44, 0.24), (0.25, 0.38), (0.23, 0.46), (0.34, 0.60), (0.50, 0.78), (0.53, 0.86), (0.45, 0.87)], False, 20)
    aussen = drehteil(np.concatenate([um, [(0, 0.60)]])); wahl = np.random.default_rng(4); f1, f2 = wahl.random(2) * 6
    def raffen(p):  # Falten laufen vom Knoten in Bauch und Kragen aus
        w = np.arctan2(p[:, 2], p[:, 0]); stark = np.exp(-((p[:, 1] - 0.46) / np.where(p[:, 1] > 0.46, 0.55, 0.36)) ** 2); return 0.5 + 0.5 * stark * (0.62 * np.sin(9 * w + f1 + 0.7 * np.sin(2 * w)) + 0.38 * np.sin(5 * w + f2))
    beutel = beule(beule(aussen, raffen, 0.050), lambda p: waves(p, 0.42, 5), 0.035)
    oeffnung = cylinder((0, 0.62, 0), (0, 1.1, 0), 0.10, 0.52); zacken = lambda p: 0.80 + 0.055 * np.sin(3 * np.arctan2(p[:, 2], p[:, 0]) + 1.2) + 0.03 * np.sin(7 * np.arctan2(p[:, 2], p[:, 0])) - p[:, 1]
    beutel = cut(beutel, oeffnung, zacken); boden = np.array([1, 0.92, 1]); hals = near(lash(ball((0, 0.44, 0), (0.27, 0.6, 0.27)), (0, 0.44, 0), (0.10, 1, 0.06), 0.066, 2, strands=14, seed=3), (0, 0.44, 0), radius=0.42)
    enden = [curve([(0.02, 0.44, 0.31), (-0.10, 0.32, 0.44), (-0.22, 0.12, 0.62), (-0.26, -0.12, 0.76)], False, 4), curve([(0.05, 0.44, 0.31), (0.18, 0.36, 0.42), (0.30, 0.20, 0.56), (0.30, 0.02, 0.68)], False, 4)]
    schnur = near(union(*[rope(e, 0.050, 9) for e in enden], ball((0.035, 0.42, 0.34), 0.085)), (0, 0.18, 0.5), radius=0.55)
    perlen = near(union(*[ball(e[-1] + [0, -0.05, 0], 0.088) for e in enden]), (0.02, -0.05, 0.7), radius=0.48)
    flick = Strokes([l for x0, y0, x1, y1 in [(0.20, -0.62, 0.50, -0.58), (0.50, -0.58, 0.53, -0.30), (0.53, -0.30, 0.24, -0.30), (0.24, -0.30, 0.20, -0.62)] for l in dashes([(x0, y0), (x1, y1)], 0.055, 0.045, seed=int(x0 * 100))])
    stueck = near(common(grow(beutel, 0.030), plate([(0.16, -0.66), (0.54, -0.62), (0.57, -0.26), (0.20, -0.26)], 3, 0.03)), (0.36, -0.45, 0.5), radius=0.5); naht = near(stitch(stueck, flick, 0.017), (0.36, -0.45, 0.5), radius=0.5)
    return [(beutel, LEDER_HELL), (stueck, LEDER_DUNKEL), (union(hals, schnur, naht), SCHNUR), (perlen, MESSING)], "behaelter"


def _rumpf(hoehen, weiten, tiefen, rund=2.5):
    """Oberkörper als hohle Form: Weite und Tiefe je Höhe y, dazwischen weich. Ergibt den Abstand zur geschlossenen Haut."""
    y = np.linspace(hoehen[0], hoehen[-1], 1200); k = np.hanning(323)[1:-1]; weich_ = lambda v: np.convolve(np.pad(np.interp(y, hoehen, v), 160, mode="edge"), k / k.sum(), "valid")  # fein und glatt, sonst zeigt der Glanz Stufen
    w, t = weich_(weiten), weich_(tiefen); g = y
    def f(p):
        a, b = np.interp(p[:, 1], g, w), np.interp(p[:, 1], g, t); r = ((np.abs(p[:, 0]) / a) ** rund + (np.abs(p[:, 2]) / b) ** rund + 1e-9) ** (1 / rund); d = (r - 1) * np.minimum(a, b) * 0.86; e = p[:, 1] - hoehen[-1]
        m = np.maximum(0.10 - np.abs(d - e), 0) / 0.10; return np.maximum(d, e) + m * m * 0.025
    return f


def _panzer(haut, loecher, unten, dick=0.07, wulst=0.045, breit=0.085):
    """Aus der Haut eine Schale mit Halsloch, Armlöchern und dickem Rand schneiden. Ergibt (Schale, Randwulst, Futter)."""
    zu = lambda p: unten(p); schale = cut(shell(haut, dick), *loecher, zu); futter = cut(shell(grow(haut, -dick * 0.9), 0.03), *[grow(l, 0.01) for l in loecher], zu)
    rand = cut(common(shell(haut, dick + 2 * wulst), union(*[grow(l, breit) for l in loecher], grow(unten, breit))), *loecher, zu)
    return schale, beule(rand, lambda p: waves(p, 0.3, 2), 0.006), futter


def bronze_armor():
    """Gegossener Muskelpanzer aus Bronze: gewölbte Brust, dicker Wulst an allen Rändern, Schulterriemen und Streifen aus Leder."""
    haut = _rumpf([-1.0, -0.66, -0.42, 0.0, 0.34, 0.62, 0.84, 0.98], [0.66, 0.60, 0.56, 0.66, 0.78, 0.76, 0.62, 0.40], [0.42, 0.40, 0.37, 0.42, 0.48, 0.42, 0.28, 0.16])
    brust = melt(0.10, haut, ball((-0.31, 0.26, 0.27), (0.35, 0.28, 0.26)), ball((0.31, 0.26, 0.27), (0.35, 0.28, 0.26)), ball((-0.17, -0.20, 0.27), (0.16, 0.115, 0.14)), ball((0.17, -0.20, 0.27), (0.16, 0.115, 0.14)), ball((-0.16, -0.43, 0.25), (0.15, 0.11, 0.13)), ball((0.16, -0.43, 0.25), (0.15, 0.11, 0.13)))
    linien = Strokes([curve([(-0.66, 0.24), (-0.52, 0.04), (-0.28, -0.03), (-0.04, 0.08), (0, 0.16)], False, 4), curve([(0.66, 0.24), (0.52, 0.04), (0.28, -0.03), (0.04, 0.08), (0, 0.16)], False, 4), [(0, 0.55), (0, -0.60)], curve([(-0.34, -0.10), (-0.38, -0.34), (-0.20, -0.62)], False, 4), curve([(0.34, -0.10), (0.38, -0.34), (0.20, -0.62)], False, 4)])
    brust = engrave(brust, linien, 0.075, 0.035); hals = ball((0, 0.98, 0.10), (0.36, 0.42, 0.60)); arme = [near(turn(cylinder((k * 0.60, 0.40, 0), (k * 1.4, 0.40, 0), 0.30, 0.34), roll=0), (k * 0.95, 0.4, 0), radius=0.62) for k in (1, -1)]
    unten = lambda p: p[:, 1] + 0.68 - 0.10 * np.exp(-(p[:, 0] / 0.35) ** 2) * (p[:, 2] > 0); schale, rand, futter = _panzer(brust, [hals, *arme], unten)
    streifen, knoepfe = [], []; r = np.random.default_rng(2)
    for i, w in enumerate(np.radians([-78, -52, -26, 0, 26, 52, 78])):  # Lederstreifen unter dem Panzer
        o = np.array([0.56 * np.sin(w), 0, 0.37 * np.cos(w)]); l = r.uniform(0.44, 0.52); teil = turn(box((0, -0.62 - l / 2, 0), (0.125, l / 2, 0.032), 0.03), pitch=-7, yaw=np.degrees(w) + r.normal(0, 3)); streifen.append(near(move(teil, o), o + [0.06 * np.sin(w), -0.62 - l / 2, 0.06], radius=0.34))
        knoepfe.append(niete(o + matrix(yaw=np.degrees(w), pitch=-7) @ np.array([0, -0.62 - l + 0.10, 0.03]), (np.sin(w), 0, np.cos(w)), 0.055, seed=i))
    for k in (1, -1):  # drei Streifen an jeder Schulter
        for j, w in enumerate((34, 8, -20)):
            m = matrix(yaw=k * (90 - w * 1.0 - 38), roll=0); o = np.array([k * (0.70 + 0.05 * (j == 1)), 0.62, w / 130]); teil = turn(box((0, -0.21, 0), (0.118, 0.25, 0.032), 0.03), pitch=-30 - 3 * j, yaw=k * (62 - w * 0.9)); streifen.append(near(move(teil, o), o + [k * 0.1, -0.2, 0], radius=0.38))
            knoepfe.append(niete(o + matrix(yaw=k * (62 - w * 0.9), pitch=-30 - 3 * j) @ np.array([0, -0.37, 0.03]), matrix(yaw=k * (62 - w * 0.9), pitch=-30) @ np.array([0, 0, 1]), 0.05, seed=j))
    gurte = [near(strap(grow(haut, 0.03), (k * 0.50, 0.7, 0), (1, 0.25 * k, 0), 0.19, 0.07, 0.025), (k * 0.50, 0.78, 0.05), radius=0.34) for k in (1, -1)]
    knoepfe += [niete(_auftreffen(gurte[0 if k > 0 else 1], [(0, -0.12, 1)], (k * 0.46, 0.72, 0))[0][0], (0, 0.4, 1), 0.065, seed=9 + k) for k in (1, -1)]
    return [(schale, BRONZE_GUSS), (rand, BRONZE_GUSS), (futter, LEDER_DUNKEL), (union(*streifen, *gurte), mit(DUNKLES_LEDER, labs=DUNKLES_LEDER.labs + [0.035, 0, 0])), (near(union(*knoepfe), (0, -0.15, 0), radius=1.25), MESSING)], "behaelter"


def iron_armor():
    """Geschmiedeter Plattenpanzer: Brust mit Grat, darunter Reifen, große geschobene Schultern, Kragen, Nieten und Ledergurt."""
    haut = _rumpf([-1.0, -0.66, -0.40, 0.0, 0.34, 0.62, 0.84, 0.98], [0.76, 0.64, 0.57, 0.66, 0.74, 0.72, 0.56, 0.36], [0.50, 0.42, 0.38, 0.45, 0.50, 0.42, 0.28, 0.16], 2.2)
    grat = lambda p: haut(p) - 0.10 * np.clip(1 - np.abs(p[:, 0]) / 0.34, 0, 1) * stufe(p[:, 2], 0, 0.2) * stufe(p[:, 1], -0.75, -0.1)
    hals = ball((0, 1.00, 0.10), (0.33, 0.36, 0.55)); arme = [near(cylinder((k * 0.58, 0.40, 0), (k * 1.4, 0.40, 0), 0.30, 0.34), (k * 0.95, 0.4, 0), radius=0.62) for k in (1, -1)]
    kante = lambda y0, tief: (lambda p: p[:, 1] - y0 + tief * np.clip(1 - np.abs(p[:, 0]) / 0.7, 0, 1) * (p[:, 2] > 0)); brust, rand, futter = _panzer(grat, [hals, *arme], kante(-0.14, 0.10), 0.08, 0.035, 0.075)
    lamellen = []
    for i, (oben, unten_) in enumerate([(-0.16, -0.42), (-0.38, -0.64), (-0.60, -0.90)]):
        a, b = kante(oben, 0.10), kante(unten_, 0.10); lamellen.append(near(cut(shell(lambda p, g=-0.012 + 0.022 * i, u=unten_: haut(p) - g - 0.05 * np.clip(1 - (p[:, 1] - u) / 0.26, 0, 1) - 0.06 * np.clip(1 - np.abs(p[:, 0]) / 0.34, 0, 1) * stufe(p[:, 2], 0, 0.2), 0.055), b, lambda p, a=a: -a(p)), (0, unten_ + 0.05, 0), radius=0.95))
    schultern, nieten = [], []
    for k in (1, -1):  # je Schulter eine große Kappe, darunter schaut eine zweite Platte hervor
        m = matrix(roll=k * 40); wo = np.array([k * 0.72, 0.52, 0.02])
        for j, (weg, r_) in enumerate([(0.0, 0.400), (0.20, 0.345)]):
            mitte = wo + m @ np.array([0, -weg, 0]); kuppe = shell(ball((0, 0, 0), (r_, r_ * (0.82 if j == 0 else 1.1), r_ * 1.12)), 0.075); saum = lambda p, j=j: p[:, 1] + 0.07 - 0.05 * np.abs(p[:, 2]) - 0.015 * np.sin(p[:, 2] * 7 + j)
            teil = cut(kuppe, saum, *([lambda p: 0.14 - p[:, 1]] if j else [])); schultern.append(near(move(turn(teil, roll=k * 40), mitte), mitte, radius=0.48))
        for w in (-42, 0, 42):
            n = np.array([np.sin(np.radians(w + 45 * k)), 0.12, np.cos(np.radians(w + 45 * k))]); nieten.append(niete(wo + m @ (n * [0.425, 0.355, 0.475]), m @ n, 0.050, seed=w + 50))
    kragen = near(cut(shell(cylinder((0, 0.70, 0.02), (0, 1.02, 0.05), 0.30, 0.36, 0.02), 0.06), lambda p: 0.72 - p[:, 1] - 0.0, lambda p: p[:, 1] - 9), (0, 0.85, 0), radius=0.45)
    for x, y in ((-0.47, 0.02), (0.47, 0.02), (-0.24, -0.095), (0.24, -0.095), (-0.46, -0.32), (0.46, -0.32), (-0.48, -0.54), (0.48, -0.54)):
        (o,), (n,), _ = _auftreffen(union(brust, *lamellen), [(0, 0, 1)], (x, y, 0)); nieten.append(niete(o, n, 0.046, seed=int(x * 50 + 60)))
    gurte = [near(common(strap(grow(haut, 0.05), (k * 0.45, 0.7, 0), (1, 0.25 * k, 0), 0.18, 0.06, 0.025), box((k * 0.45, 1.0, 0), (0.4, 0.48, 1), 0.02)), (k * 0.43, 0.75, 0.10), radius=0.52) for k in (1, -1)]
    nieten += [niete(_auftreffen(g, [(0, 0, 1)], (k * 0.41, 0.585, 0))[0][0], (0, 0.3, 1), 0.050, seed=k + 3) for g, k in zip(gurte, (1, -1))]
    return [(brust, PANZER), (rand, PANZER), (futter, LEDER_DUNKEL), (union(*lamellen), PANZER), (union(*schultern), PANZER), (kragen, STAHL_DUNKEL), (union(*gurte), LEDER_DUNKEL), (near(union(*nieten), (0, 0, 0.2), radius=1.35), MESSING)], "behaelter"


def backpack():
    """Bauchiger Rucksack: große Klappe mit Naht, zwei dunkle Riemen mit Messingschnallen, Tasche vorn, gerollte Decke oben."""
    falten = lambda p: waves(p, 0.34, 4); riemenleder = DUNKLES_LEDER
    koerper = beule(melt(0.22, box((0, -0.22, 0), (0.66, 0.56, 0.34), 0.24), ball((0, -0.42, 0.06), (0.78, 0.46, 0.44))), falten, 0.035)
    rand = curve([(-0.9, 1.0), (-0.80, 0.30), (-0.62, 0.04), (-0.30, -0.11), (0.02, -0.16), (0.34, -0.10), (0.64, 0.05), (0.80, 0.30), (0.9, 1.0)], steps=5)
    klappe = common(beule(grow(koerper, 0.060), falten, 0.01), plate(rand, 3.0, 0.03)); saum = Strokes(dashes(np.array(curve([(-0.24, -0.015), (-0.12, -0.045), (0.02, -0.055), (0.14, -0.05), (0.25, -0.02)], False, 6)), 0.080, 0.050, seed=2))
    klappe = cut(klappe, box((0, -0.6, -1.0), (2, 1.2, 0.85), 0.02)); naht = near(stitch(klappe, saum, 0.021), (0, -0.03, 0.4), radius=0.42)
    tasche = beule(box((0.0, -0.60, 0.40), (0.35, 0.23, 0.17), 0.11), falten, 0.02); deckel = common(grow(tasche, 0.038), plate(curve([(-0.45, 0), (-0.40, -0.50), (-0.18, -0.585), (0.02, -0.61), (0.22, -0.58), (0.40, -0.50), (0.45, 0)], steps=4), 3.0, 0.02))
    rolle = beule(cylinder((-0.74, 0.62, 0.02), (0.74, 0.62, 0.02), 0.265, rounding=0.06), lambda p: waves(p, 0.26, 6), 0.020)
    def lagen(p):  # Decke ist aufgerollt: an den Enden sieht man die Lagen
        w = np.arctan2(p[:, 1] - 0.62, p[:, 2] - 0.02); r = np.sqrt((p[:, 1] - 0.62) ** 2 + (p[:, 2] - 0.02) ** 2); return 0.5 + 0.5 * np.cos((r / 0.085 - w / (2 * np.pi)) * 2 * np.pi)
    decke = near(beule(rolle, lambda p: 0.5 + (lagen(p) - 0.5) * stufe(np.abs(p[:, 0]), 0.68, 0.73), 0.022), (-0.74, 0.62, 0.02), (0.74, 0.62, 0.02), 0.31)
    rot = mit(LEINEN, second=ROT.labs - [0.03, 0, 0], where=lambda p: stufe(np.abs(np.abs(p[:, 0]) - 0.60), 0.060, 0.050))
    traeger = near(holm(curve([(0.46, 0.30), (0.70, 0.22), (0.83, -0.10), (0.80, -0.46), (0.52, -0.72)], False, 5), 0.105, 0.09, 0.05, -0.40), (0.68, -0.2, -0.4), radius=0.68)
    bezug = union(koerper, klappe); baender, schnallen = [], []
    for x, k in ((-0.37, 1), (0.38, 2)):
        baender += [near(riemen(bezug, (x, 0, 0), (1, 0.02 * k, 0), 0.165, 0.065, seed=k)[0][0], (x, -0.2, 0), radius=0.85), near(riemen(rolle, (x, 0.62, 0.02), (1, 0.03, 0), 0.165, 0.050)[0][0], (x, 0.62, 0.02), radius=0.38)]
        y = -0.01 - 0.05 * k; (o,), _, _ = _auftreffen(bezug, [(0, 0, 1)], (x, y, 0)); baender.append(near(box(o + (0, 0, 0.045), (0.085, 0.085, 0.035), 0.03), o, radius=0.24)); schnallen.append(schnalle(o + (0, 0, 0.085), 0.135, 0.120, 0.034, k * 5 - 8))
    knopf = niete((0.02, -0.555, 0.615), radius=0.062); hinten = mit(LEDER_DUNKEL, labs=LEDER_DUNKEL.labs + [0.06, 0, 0])
    return [(koerper, mit(LEDER_DUNKEL, labs=LEDER_DUNKEL.labs + [0.035, 0, 0])), (klappe, LEDER_HELL), (naht, SCHNUR), (near(tasche, (0, -0.60, 0.40), radius=0.64), LEDER_DUNKEL), (near(deckel, (0, -0.60, 0.40), radius=0.64), LEDER_HELL), (decke, rot), (traeger, hinten), (union(*baender), riemenleder), (union(*schnallen, knopf), MESSING)], "behaelter"


ALLE_BILDER = ["bow", "arrow", "pistol", "machine_gun", "rocket_launcher", "bullets", "rocket", "bronze_armor", "iron_armor", "leather_pouch", "backpack"]

if __name__ == "__main__":
    start = time.time()
    for name in sys.argv[1:] or ALLE_BILDER:
        modell, art, *mehr = globals()[name](); bild(modell, art, "items/" + name, **(mehr[0] if mehr else {}))
    if len(sys.argv) == 1: blatt(os.path.join(PROBE, "blatt_ausruestung.png"), ["items/" + n for n in ALLE_BILDER], spalten=3); print(f"zusammen {time.time() - start:.0f} s")
