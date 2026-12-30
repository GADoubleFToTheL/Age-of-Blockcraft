"""Waffen und Ausrüstung: siebzehn Bilder. python3 ausruestung.py macht alle und das Blatt, python3 ausruestung.py bow nur eines.
Schusswaffen sind waagerecht gebaut (Mündung bei +x, unten ist -y), die Kamera WAFFE legt sie schräg wie das Werkzeug."""
from werkstoffe import *
from werkstoffe import _auftreffen, _vec3, _ziel
import werkstoffe
import faehigkeiten
from faehigkeiten import FEUER, ding, flammen, glut, pfeil  # derselbe Pfeil wie in arrow_fan und arrow_rain, dasselbe Feuer wie bei der Feuerkugel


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


def _blanker_spiegel(r):
    """Spiegelbild für gewölbte Bronze: heller Himmel, darunter mit klarer Kante der dunklere Boden, links eine harte senkrechte Lichtbahn, nach rechts dunkler."""
    up = r[:, 1] + 0.15 * r[:, 0]; x = r[:, 0] + 0.10 * r[:, 1]; himmel = 0.72 + 0.34 * stufe(up, 0.05, 0.75); boden = 0.34 + 0.16 * stufe(-up, 0.1, 0.7) - 0.08 * stufe(up, -0.20, 0.05)
    v = boden + (himmel - boden) * stufe(up, 0.06, 0.12); return np.clip(v + 0.46 * stufe(np.abs(x + 0.42), 0.13, 0.09) - 0.16 * stufe(x, 0.05, 0.75), 0.02, 1.15)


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
BRONZE_GUSS = mit(BRONZE, labs=BRONZE.labs * [1, 1.15, 1.15] + [[0.04, 0, 0], [0.09, 0, 0], [0.07, 0, 0], [0.02, 0, 0], [0, 0, 0]], metal=0.80, gloss=0.12, tight=8, spiegel=_blanker_spiegel)  # so hell wie Barren und Klingen, sonst liest man die Rüstung als Leder
BLEI = Material(["#10131d", "#333a49", "#6a7280", "#a0a7b0", "#eceff0"], gloss=0.30, tight=9, metal=0.08, grain=flecken(0.25, 0.05), grain_by=0.14, edge=0.7)
SEELE = mit(PULVER, grain=None, edge=0.0, gloss=0.0)  # das Dunkel im Lauf
DUNKLES_LEDER = mit(LEDER_DUNKEL, grain_by=0.10, edge=0.35, labs=LEDER_DUNKEL.labs * [[1], [0.95], [0.85], [0.82], [0.85]])  # deutlich dunkler als helles Leder und Schaftholz
AST = mit(RINDE, grain_by=0.75, grain=maser(1, 0.075, 2), labs=Material(["#170d0f", "#40261e", "#76513a", "#a98560", "#e0c9a4"]).labs)  # Rinde wie beim Stock, etwas wärmer
PECH = Material(["#120b0e", "#2b1a18", "#4a2f25", "#7a5238", "#c8935a"], gloss=0.35, tight=18, grain=maser(1, 0.05), grain_by=0.6, edge=0.9)  # Stroh in Pech getaucht
WAFFE = dict(roll=48 - 6, yaw=-24, pitch=12)


def bow(sehne=0.048, schlag=7):
    """Gespannter Reflexbogen: geschwungene Arme aus hellem Holz mit dunklem Rücken, Enden aus Horn, Ledergriff, zwei rote Bänder. sehne = halbe Dicke, schlag = wie eng sie gedreht ist."""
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
    sehne = near(rope([(0.25, -1.20, 0), (0.27, 0, 0), (0.25, 1.20, 0)], sehne, schlag), (0.26, -1.2, 0), (0.26, 1.2, 0), 0.10)
    return [(holz, HOLZ_HELL), (ruecken, mit(HOLZ_DUNKEL, grain_by=0.2)), (leder, LEDER_DUNKEL), (union(*baender), FADEN_ROT), (union(*horn), HORN), (union(sehne, *schleife), SCHNUR)], "werkzeug"


def arrow():
    """Drei Pfeile als Fächer, in der Mitte rot zusammengebunden. Der Pfeil selbst steht in faehigkeiten.py und ist in allen Bildern derselbe."""
    teile = [[], [], [], []]
    for i, (dreh, tief, hoch, k) in enumerate([(30, -0.17, -0.04, 1.08), (-28, -0.02, -0.08, 1.11), (1, 0.17, 0.03, 1.17)]):
        for liste, (t, w) in zip(teile, pfeil(2.3, 1.02, 0.25)):
            liste.append((near(move(turn(scale(t, k), yaw=(8, -6, 3)[i], roll=dreh), (0, hoch, tief)), matrix(roll=dreh) @ np.array([0, -1.15 * k, 0]) + (0, hoch, tief), matrix(roll=dreh) @ np.array([0, 1.15 * k, 0]) + (0, hoch, tief), 0.36), w))
    bund = union(*[t for t, _ in teile[0]]); schnur = near(lash(bund, (0, -0.04, 0), (0.10, 1, 0.05), 0.075, 2, strands=12, seed=7, sink=0.45), (0, -0.02, 0), radius=0.55)
    werk = [l[0][1] for l in teile]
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
    """Frühes Maschinengewehr: drei Läufe mit offenen Mündungen, langer Kolben, kleine Trommel, aus der ein Gurt mit vier dicken Patronen hängt. Den Gurt erkennt man auch klein, die alte goldene Scheibe las sich als Wagenrad einer Kanone."""
    achse = 0.10; um = [(achse + 0.185 * np.sin(w), 0.185 * np.cos(w)) for w in np.radians((45, 165, 285))]; vorn = lambda teil, ab, r: near(teil, (ab, achse, 0), (1.70, achse, 0), r)
    rohre = vorn(union(*[cut(_x(0.20, 1.66, 0.100, y=y, z=z), _x(1.40, 1.95, 0.092, y=y, z=z, rund=0.01)) for y, z in um]), 0.15, 0.36)
    muender = vorn(union(*[cut(_x(1.48, 1.72, 0.140, y=y, z=z, rund=0.035), _x(1.40, 1.95, 0.094, 0.104, y=y, z=z, rund=0.01)) for y, z in um]), 1.45, 0.38); seelen = vorn(union(*[_x(1.40, 1.695, 0.098, y=y, z=z, rund=0.01) for y, z in um]), 1.45, 0.32)
    schellen = union(*[near(strap(_x(0.0, 1.8, 0.285, y=achse), (x, achse, 0), (1, 0, 0), 0.12, 0.05, 0.02), (x, achse, 0), radius=0.45) for x in (0.52, 1.26)])
    kasten = union(box((-0.12, 0.08, 0), (0.33, 0.225, 0.20), 0.06), near(box((-0.14, 0.32, 0), (0.24, 0.06, 0.13), 0.035), (-0.14, 0.32, 0), radius=0.36), near(_x(0.08, 0.32, 0.300, y=achse, rund=0.05), (0.20, achse, 0), radius=0.40))
    kolben = plate(curve([(-0.34, 0.22), (-0.56, 0.16), (-0.80, 0.12), (-1.16, 0.10), (-1.52, 0.08), (-1.58, -0.16), (-1.54, -0.42), (-1.42, -0.45), (-1.08, -0.24), (-0.80, -0.12), (-0.56, -0.12), (-0.34, -0.10)], steps=5), 0.29, 0.08)
    kolben = beule(kolben, lambda p: facets(p, 0.3, 4, (0.5, 1, 1)), 0.006); platte = near(common(grow(kolben, 0.034), lambda p: p[:, 0] + 1.44), (-1.5, -0.18, 0), radius=0.46)
    buegel = near(holm(curve([(-0.34, -0.12), (-0.38, -0.33), (-0.54, -0.38), (-0.70, -0.27), (-0.72, -0.12)], False, 5), 0.040, 0.065, 0.02), (-0.5, -0.24, 0), radius=0.36)
    m = (0.0, -0.27); trommel = near(union(cylinder((*m, -0.20), (*m, 0.24), 0.285, rounding=0.05), cylinder((*m, 0.20), (*m, 0.272), 0.16, rounding=0.03)), (*m, 0.02), radius=0.42); rand = near(ring((*m, 0.225), (0, 0, 1), 0.253, 0.036), (*m, 0.22), radius=0.34)
    c, s = np.cos(np.radians(42)), np.sin(np.radians(42)); huelsen, kugeln, weg = [], [], []  # Gurt: im Bild gedacht (rechts, hoch, Drehung), hängt also nach unten, obwohl die Waffe schräg liegt
    for u, v, w in ((0.52, -0.20, 40), (0.70, -0.42, 26), (0.77, -0.70, 8), (0.72, -0.98, -10)):
        o = (c * u + s * v, c * v - s * u, 0.20); weg.append(o[:2]); lege = lambda teil: near(move(turn(teil, roll=w - 42), o), o, radius=0.35)
        huelsen.append(lege(union(_x(-0.23, 0.10, 0.092, rund=0.02), _x(-0.24, -0.17, 0.105, rund=0.015)))); kugeln.append(lege(melt(0.02, _x(0.07, 0.143, 0.074, rund=0.02), ball((0.143, 0, 0), (0.138, 0.074, 0.074)))))
    weg = curve(weg, False, 4); weg = np.concatenate([weg[:1] - (weg[1] - weg[0]) * 2.3, weg, weg[-1:] + (weg[-1] - weg[-2]) * 2.0]); gurt = near(holm(weg, 0.135, 0.022, 0.015, 0.155), (*weg[len(weg) // 2], 0.15), radius=0.85)
    return [(rohre, PLATTE), (muender, mit(EISEN, grain_by=0.04, metal=0.5)), (union(kasten, trommel, buegel), mit(PLATTE, labs=(PLATTE.labs + STAHL_DUNKEL.labs) / 2)), (seelen, SEELE), (union(schellen, platte, rand, *huelsen), HUELSE),
        (near(kolben, (-0.45, 0.05, 0), (-1.45, -0.16, 0), 0.46), NUSS), (union(*kugeln), BLEI), (gurt, DUNKLES_LEDER)], "werkzeug", dict(dreh=dict(WAFFE, yaw=-32))  # etwas mehr von vorn: Man sieht in die Mündungen


def rocket_launcher():
    """Eisernes Rohr auf der Schulter: Vorn steckt der rote, bauchige Kopf der Rakete (dieselbe wie bei rocket), hinten ein Trichter. Ohne den Kopf liest man ein Fernrohr."""
    R = 0.225; stab = _x(-1.3, 1.5, R); rohr = near(cut(_x(-0.96, 0.80, R), _x(0.5, 1.5, R - 0.04)), (-0.96, 0, 0), (0.8, 0, 0), 0.25)
    trichter = near(cut(union(_x(-1.34, -0.94, 0.43, 0.215, rund=0.03), ring((-1.33, 0, 0), (1, 0, 0), 0.415, 0.042)), _x(-1.7, -1.10, 0.39, 0.19, rund=0.01)), (-1.18, 0, 0), radius=0.52)
    kopf = move(turn(drehteil(curve([(0, 0.96), (0.035, 0.935), (0.150, 0.72), (0.275, 0.47), (0.345, 0.22), (0.350, 0.06), (0.300, -0.10), (0.205, -0.26), (0.170, -0.36), (0, -0.36)], False, 16)), roll=-90), (0.92, 0, 0))
    spitze = near(common(kopf, lambda p: 1.10 - p[:, 0]), (1.40, 0, 0), radius=0.62); rumpf = near(common(kopf, lambda p: p[:, 0] - 1.10), (0.92, 0, 0), radius=0.52); wulst = near(strap(kopf, (1.09, 0, 0), (1, 0, 0), 0.12, 0.045, 0.022), (1.09, 0, 0), radius=0.46)
    mantel = near(beule(_x(-0.44, 0.44, R + 0.085, rund=0.045), lambda p: 0.5 + 0.5 * np.cos(np.arctan2(p[:, 2], p[:, 1]) * 8), 0.010), (-0.44, 0, 0), (0.44, 0, 0), 0.35)
    ringe = [near(strap(stab, (x, 0, 0), (1, 0, 0), b, h, 0.03), (x, 0, 0), radius=0.40) for x, b, h in ((0.46, 0.11, 0.120), (-0.46, 0.11, 0.120))]; mund = near(strap(stab, (0.76, 0, 0), (1, 0, 0), 0.13, 0.060, 0.03), (0.76, 0, 0), radius=0.40)
    stuetze = union(near(holm([(-0.50, -0.20), (-0.56, -0.56)], [0.15, 0.13], 0.14, 0.05), (-0.53, -0.38, 0), radius=0.33), near(holm(curve([(-0.22, -0.68), (-0.40, -0.60), (-0.68, -0.59), (-0.90, -0.68)], False, 5), np.interp(np.linspace(0, 1, 16), [0, 0.5, 1], [0.10, 0.145, 0.10]), 0.21, 0.08), (-0.57, -0.66, 0), radius=0.54))
    griff_v = near(holm(curve([(0.24, -0.24), (0.19, -0.48), (0.09, -0.80)], False, 4), [0.130, 0.125, 0.115, 0.115, 0.120, 0.125, 0.135, 0.145, 0.145], 0.135, 0.06), (0.24, -0.24, 0), (0.09, -0.80, 0), 0.20)
    buegel = near(holm(curve([(0.58, -0.26), (0.56, -0.46), (0.38, -0.56), (0.15, -0.53)], False, 4), 0.040, 0.070, 0.02), (0.37, -0.42, 0), radius=0.35); abzug = near(holm(curve([(0.42, -0.26), (0.39, -0.34), (0.42, -0.42)], False, 3), 0.032, 0.035, 0.015), (0.41, -0.34, 0), radius=0.14)
    return [(union(rohr, trichter, mund, abzug), PLATTE), (rumpf, STAHL_DUNKEL), (spitze, ROT), (union(wulst, *ringe, buegel), HUELSE), (union(mantel, griff_v), NUSS), (stuetze, DUNKLES_LEDER)], "werkzeug", dict(dreh=WAFFE)


def armbrust():
    """Armbrust in ihren eigenen Maßen, für das Bild und für das Modell in der Hand (figuren.py): Bolzen zeigt nach +x, oben ist +y, der gespannte Bogen liegt quer dazu und ragt nach beiden Seiten (z)."""
    linie = curve([(1.04, -0.02), (0.60, -0.03), (0.12, -0.04), (-0.28, -0.07), (-0.72, -0.15), (-1.20, -0.27)], False, 6); weg = np.linspace(0, 1, len(linie))
    schaft = nah(beule(holm(linie, np.interp(weg, [0, 0.40, 0.55, 0.68, 0.85, 1], [0.105, 0.125, 0.145, 0.105, 0.155, 0.205]), np.interp(weg, [0, 0.40, 0.55, 0.68, 0.85, 1], [0.115, 0.125, 0.140, 0.095, 0.105, 0.125]), 0.06), lambda p: facets(p, 0.26, 4, (0.5, 1, 1)), 0.005), linie[::5], 0.30)
    schiene = near(box((0.55, 0.095, 0), (0.50, 0.035, 0.062), 0.014), (0.05, 0.1, 0), (1.05, 0.1, 0), 0.12); rille_ = rod((0.0, 0.150, 0), (1.3, 0.150, 0), 0.034); schiene = cut(schiene, rille_)
    halb = [(0.86, 0.0), (0.855, 0.25), (0.80, 0.52), (0.685, 0.80), (0.53, 1.03), (0.47, 1.16)]; bogen = curve([(x, -z) for x, z in halb[:0:-1]] + halb, False, 5); w = np.abs(np.linspace(-1, 1, len(bogen)))
    liegt = lambda q: turn(q, pitch=90); arme = liegt(nah(holm(bogen, np.interp(w, [0, 0.12, 0.45, 1], [0.105, 0.120, 0.100, 0.052]), np.interp(w, [0, 0.45, 1], [0.105, 0.095, 0.052]), 0.045), bogen[::5], 0.26))
    bauch = liegt(nah(holm(bogen + [0.075, 0], np.interp(w, [0, 0.12, 0.45, 1], [0.040, 0.050, 0.042, 0.022]), np.interp(w, [0, 0.45, 1], [0.122, 0.112, 0.064]), 0.03), bogen[::5], 0.26))  # dunkler Rücken nach vorn, wie beim Bogen
    enden = union(*[near(liegt(holm(curve([(0.545, 1.01 * k), (0.475, 1.15 * k), (0.485, 1.27 * k)], False, 4), np.linspace(0.080, 0.040, 9), np.linspace(0.078, 0.040, 9), 0.03)), (0.49, 0, 1.14 * k), radius=0.26) for k in (1, -1)])
    rot = union(*[near(liegt(strap(holm(bogen, 0.11, 0.105, 0.045), (*bogen[i], 0), (*(bogen[i + 1] - bogen[i - 1]), 0), 0.085, 0.035, 0.014)), (bogen[i][0], 0, bogen[i][1]), radius=0.24) for i in (13, 37)])
    bund = union(*[near(lash(box((0.86, 0.0, 0), (0.11, 0.135, 0.150), 0.05), (0.86, 0, 0.0), (0.80 * k, 0, 0.60), 0.036, 3, strands=14, seed=3 + k), (0.86, 0, 0), radius=0.32) for k in (1, -1)])  # über Kreuz an den Schaft gebunden
    sehne = union(*[near(rope([(0.485, 0.0, 1.185 * k), (0.26, 0.09, 0.60 * k), (0.035, 0.158, 0.0)], 0.036, 9), (0.49, 0, 1.19 * k), (0.03, 0.16, 0), 0.10) for k in (1, -1)])
    nuss = near(union(cylinder((0.0, 0.10, -0.085), (0.0, 0.10, 0.085), 0.085, rounding=0.02), box((-0.03, 0.165, 0.045), (0.035, 0.055, 0.022), 0.010), box((-0.03, 0.165, -0.045), (0.035, 0.055, 0.022), 0.010)), (0, 0.12, 0), radius=0.20)
    buegel = near(tube(curve([(0.96, -0.02, -0.095), (1.10, -0.03, -0.175), (1.22, -0.03, -0.130), (1.26, -0.03, 0.0), (1.22, -0.03, 0.130), (1.10, -0.03, 0.175), (0.96, -0.02, 0.095)], False, 4), 0.034), (1.12, -0.03, 0), radius=0.30)
    abzug = near(tube(curve([(0.02, -0.16, 0), (-0.16, -0.31, 0), (-0.48, -0.36, 0), (-0.76, -0.43, 0)], False, 5), 0.034), (-0.36, -0.30, 0), radius=0.50)
    platten = union(*[near(box((-0.02, -0.03, 0.142 * k), (0.17, 0.062, 0.014), 0.012), (-0.02, -0.03, 0.142 * k), radius=0.22) for k in (1, -1)], near(strap(holm(linie, 0.10, 0.10, 0.05), (0.36, -0.035, 0), (1, 0, 0), 0.075, 0.045, 0.014), (0.36, 0, 0), radius=0.24))
    kappe = near(common(grow(schaft, 0.016), lambda p: np.abs(p[:, 0] + 1.07) - 0.035), (-1.07, -0.24, 0), radius=0.32); nieten = union(*[niete((x, -0.03, 0.156 * k), (0, 0, k), 0.032, seed=i) for i, x in enumerate((-0.12, 0.08)) for k in (1, -1)])
    bolzen = rod((0.05, 0.150, 0), (1.22, 0.150, 0), 0.030); spitze = near(cut(rod((1.165, 0.150, 0), (1.54, 0.150, 0), 0.086, 0.004), lambda p: p[:, 0] - 1.19), (1.34, 0.15, 0), radius=0.28)
    feder = lambda dreh: move(turn(plate([(0.10, 0.02), (0.13, 0.115), (0.33, 0.095), (0.42, 0.02)], 0.022, 0.006), pitch=dreh), (0, 0.150, 0)); federn = near(union(feder(0), feder(118), feder(-118)), (0.26, 0.16, 0), radius=0.28)
    return [(near(schaft, (-1.2, -0.2, 0), (1.05, 0, 0), 0.32), NUSS), (schiene, HORN), (arme, mit(HOLZ_HELL, grain=maser(2), grain_by=0.45)), (bauch, mit(HOLZ_DUNKEL, grain=maser(2), grain_by=0.2)), (enden, HORN), (rot, FADEN_ROT), (union(bund, sehne), SCHNUR), (union(nuss, buegel, abzug), PLATTE), (union(platten, kappe, nieten), HUELSE), (bolzen, HOLZ_HELL), (spitze, PLATTE), (federn, ROT)]


def crossbow():
    """Gespannte Armbrust mit rot gefiedertem Bolzen. Sie ist zum Betrachter gekippt: Flach von der Seite sähe man vom Bogen nur einen Strich."""
    m = matrix(pitch=58); return [(turn(t, pitch=58), mit(w, grain=w.grain and (lambda p, g=w.grain: g(p @ m)))) for t, w in armbrust()], "werkzeug", dict(dreh=dict(WAFFE, yaw=-14, pitch=8))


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


def plate_armor():
    """Ritterpanzer aus blankem Stahl: kugelig gewölbte Brust mit Rippen, die vom Gürtel aus auffächern, hoher Kragen, große runde Schultern aus drei Schalen, goldene Säume. Viel heller und runder als iron_armor."""
    haut = _rumpf([-1.0, -0.72, -0.46, -0.10, 0.22, 0.52, 0.80, 0.98], [0.86, 0.70, 0.55, 0.70, 0.80, 0.74, 0.54, 0.36], [0.60, 0.50, 0.39, 0.52, 0.60, 0.50, 0.30, 0.18], 2.1)
    hals = ball((0, 1.00, 0.08), (0.31, 0.30, 0.50)); arme = [near(cylinder((k * 0.60, 0.40, 0), (k * 1.4, 0.40, 0), 0.31, 0.35), (k * 0.95, 0.4, 0), radius=0.64) for k in (1, -1)]
    kante = lambda y0, tief: (lambda p: p[:, 1] - y0 + tief * np.clip(1 - np.abs(p[:, 0]) / 0.7, 0, 1) * (p[:, 2] > 0)); brust, rand, futter = _panzer(haut, [hals, *arme], kante(-0.40, 0.08), 0.08, 0.030, 0.060)
    rippen = Strokes([curve([(x * 0.34, -0.40), (x * 0.62, -0.10), (x * 0.98, 0.20), (x * 1.02, 0.42)], False, 5) for x in (-0.58, -0.36, -0.14, 0.14, 0.36, 0.58)]); brust = engrave(brust, rippen, 0.060, 0.022)
    lamellen, saeume = [], []
    for i, (oben, unten_) in enumerate([(-0.42, -0.62), (-0.58, -0.78), (-0.74, -0.96)]):
        a, b = kante(oben, 0.08), kante(unten_, 0.08); huelle = lambda p, g=-0.004 + 0.024 * i, u=unten_: haut(p) - g - 0.05 * np.clip(1 - (p[:, 1] - u) / 0.22, 0, 1)
        lamellen.append(near(cut(shell(huelle, 0.055), b, lambda p, a=a: -a(p)), (0, unten_ + 0.05, 0), radius=1.05))
    saeume.append(near(cut(shell(huelle, 0.100), b, lambda p, b=b: 0.055 - b(p)), (0, -0.92, 0), radius=1.05))
    schalen, nieten = [], []
    for k in (1, -1):  # je Schulter drei Schalen übereinander, die oberste ist eine Halbkugel mit Goldrand
        m = matrix(roll=k * 34); wo = np.array([k * 0.76, 0.50, 0.04])
        for j, (weg, r_) in enumerate(((0.0, 0.430), (0.155, 0.385), (0.300, 0.335))):
            mitte = wo + m @ np.array([0, -weg, 0]); kuppe = shell(ball((0, 0, 0), (r_, r_ * (0.86 if j == 0 else 1.05), r_ * 1.12)), 0.070); saum = lambda p, j=j: p[:, 1] + 0.05 - 0.04 * np.abs(p[:, 2]); teil = cut(kuppe, saum)
            schalen.append(near(move(turn(teil, roll=k * 34), mitte), mitte, radius=0.52))
            if j == 0: saeume.append(near(move(turn(cut(shell(ball((0, 0, 0), (r_, r_ * 0.86, r_ * 1.12)), 0.115), saum, lambda p, q=saum: 0.075 - q(p)), roll=k * 34), mitte), mitte, radius=0.54))
        n = np.array([k * 0.346, 0.612, 0.711]); nieten.append(niete(wo + n * [0.415, 0.375, 0.465], n, 0.062, seed=4 + k))
    kragen = near(cut(shell(cylinder((0, 0.66, 0.02), (0, 1.06, 0.06), 0.33, 0.35, 0.02), 0.065), lambda p: p[:, 1] - 0.70, lambda p: 1.035 - p[:, 1]), (0, 0.87, 0), radius=0.48); saeume.append(near(ring((0, 1.045, 0.058), (0, 1, 0.09), 0.350, 0.038), (0, 1.045, 0.06), radius=0.42))
    for x, y in ((-0.40, 0.55), (0.40, 0.55), (-0.52, -0.30), (0.52, -0.30)): (o,), (n,), _ = _auftreffen(brust, [(0, 0, 1)], (x, y, 0)); nieten.append(niete(o, n, 0.046, seed=int(x * 50 + 60)))
    hell = mit(PANZER, labs=PANZER.labs + [[0.10, 0, 0], [0.19, 0, 0], [0.17, 0, 0], [0.08, 0, 0], [0.03, 0, 0]]); schein = lambda x, y: np.maximum(np.abs(x + 0.36 - 0.18 * (y - 0.2)) - 0.085, np.abs(y - 0.12) - 0.34)
    return [(brust, glanz(hell, schein, 0.34)), (rand, hell), (futter, LEDER_DUNKEL), (union(*lamellen), hell), (union(*schalen), hell), (kragen, hell), (near(union(*saeume, *nieten), (0, 0, 0.1), radius=1.45), HUELSE)], "behaelter"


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


def glanz(werkstoff, form, kraft):
    """Harter heller Glanz auf einer Platte: wo form(x, y) negativ ist, kraft Stufen heller. Weiche Spiegelung allein liest sich klein als Leder."""
    return mit(werkstoff, grain=lambda p: werkstoff.grain(p) + kraft / werkstoff.grain_by * stufe(form(p[:, 0], p[:, 1]), 0.007, -0.007) * (p[:, 2] > 0))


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
    return [(schale, BRONZE_GUSS), (rand, mit(BRONZE_GUSS, edge=1.3)), (futter, LEDER_DUNKEL), (union(*streifen, *gurte), mit(DUNKLES_LEDER, labs=DUNKLES_LEDER.labs - [0.04, 0, 0])), (near(union(*knoepfe), (0, -0.15, 0), radius=1.25), MESSING)], "behaelter"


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
    quer = lambda x, y, u, b: np.abs((x - u) * 0.87 - (y - 0.25) * 0.5) - b
    bahnen = lambda x, y: np.maximum(np.minimum(quer(x, y, -0.32, 0.075), quer(x, y, -0.15, 0.022)), x + 0.02)  # nur links vom Grat, rechts knickt die Platte weg
    return [(brust, glanz(mit(PANZER, labs=PANZER.labs + [[0.06, 0, 0], [0.11, 0, 0], [0.08, 0, 0], [0.02, 0, 0], [0, 0, 0]]), bahnen, 0.38)), (rand, PANZER), (futter, LEDER_DUNKEL), (union(*lamellen), PANZER), (union(*schultern), PANZER), (kragen, STAHL_DUNKEL), (union(*gurte), LEDER_DUNKEL), (near(union(*nieten), (0, 0, 0.2), radius=1.35), MESSING)], "behaelter"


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


def torch():
    """Fackel: gespaltener Ast mit Rinde, drei Zinken klemmen ein Bündel in Pech, eine Schnur hält sie zusammen (wie das Modell in fackel.py, ohne die Steine am Fuß).
    Die Flamme ist flach gemalt und steht senkrecht, eine kleine Zunge leckt vorn über das Bündel."""
    kopf = _vec3((0.02, 0.62, 0)); ast = sway(uneven(cylinder((0, -1.62, 0), (0, 0.52, 0), 0.205, 0.170, 0.03), lambda p: 0.55 * facets(p, 0.17, 4, (1, 0.28, 1)) + 0.45 * noise(p, 0.10, 2, (1, 0.14, 1), 3), 0.050), curve([(-1.62, -0.03), (-0.9, 0.05), (-0.2, -0.03), (0.52, 0.02)], False, 6))
    stumpf = cylinder((0.04, -0.66, 0.04), (0.29, -0.46, 0.17), 0.120, 0.088, 0.012); schnitt = near(cylinder((0.275, -0.472, 0.162), (0.302, -0.450, 0.177), 0.070, 0.066, 0.008), (0.29, -0.46, 0.17), radius=0.12)
    zinken = []
    for w, hoch in ((0.45, 1.22), (2.55, 1.10), (4.55, 1.28)):
        q = _vec3((np.cos(w), 0, np.sin(w))); l = curve([kopf + q * 0.10 + (0, -0.22, 0), kopf + q * 0.30 + (0, 0.10, 0), kopf + q * 0.41 + (0, 0.36, 0), kopf + q * 0.43 + (0, hoch - 0.62, 0)], False, 6); zinken.append(near(tube(l, np.linspace(0.092, 0.058, len(l))), l[0], l[-1], 0.24))
    buendel = near(uneven(ball(kopf + (0, 0.22, 0), (0.34, 0.36, 0.34)), lambda p: noise(p, 0.10, 2, (1, 0.25, 1), 3), 0.09), kopf + (0, 0.22, 0), radius=0.5); bund = near(lash(cylinder(kopf + (0, -0.34, 0), kopf + (0, 0.02, 0), 0.185, 0.215), kopf + (0, -0.16, 0), (0.08, 1, 0.05), 0.075, 3, strands=11, seed=5), kopf + (0, -0.16, 0), radius=0.5)
    koerper = ding([(union(near(ast, (0, -1.62, 0), (0, 0.52, 0), 0.30), near(stumpf, (0.2, -0.5, 0.14), radius=0.36)), AST), (schnitt, HOLZ_GESCHNITZT), (union(*zinken), HOLZ_DUNKEL), (buendel, PECH), (bund, SCHNUR)], 0.72, (-0.22, -0.26), **KAMERA["werkzeug"])
    x, y = ebene(faehigkeiten.GR, faehigkeiten.AA); kerne = ((1.0, 1.0, 0), (0.86, 0.90, 0.020), (0.68, 0.78, 0.045), (0.42, 0.60, 0.09))
    hinten = glut(flammen((0.33, 0.24), 0.31, 97, [(0.03, 0.70, 0.22, 0.12), (-0.20, 0.44, 0.13, -0.04), (0.21, 0.44, 0.12, 0.13)], x, y, 0.08, 4, kerne, 0.3), FEUER, 0.18)
    vorn = glut(flammen((0.34, 0.06), 0.115, 84, [(0.0, 0.36, 0.090, 0.06), (0.13, 0.18, 0.050, 0.05)], x, y, 0.05, 6, kerne, 0.3), FEUER, 0.25)
    c, a = hinten
    for f, d in (koerper, vorn): g = d + a * (1 - d); c = (f * d[..., None] + c * (a * (1 - d))[..., None]) / np.maximum(g, 1e-6)[..., None]; a = g
    n = faehigkeiten.GR; out = leuchten(finish(c, a, None, n, 0.016, 0.35), "#ff9a3c"); out.save(_ziel("items/torch") if n == 256 else os.path.join(PROBE, "torch_probe.png"), optimize=True)


class Scheibe(Material):
    """Glas vor einer Kerze: rund um die Flamme blassgelb, zum Rand hin Bernstein, davor hell die Kerze. Malt auf die Seiten, die nach vorn und nach rechts zeigen."""
    FLAMME = -0.22  # Höhe der Flamme

    def colour(self, v, p):
        q = np.where(np.abs(p[:, 2]) > np.abs(p[:, 0]), p[:, 0], -p[:, 2]); y = p[:, 1] - self.FLAMME; weit = np.sqrt((q / 0.36) ** 2 + (np.where(y > 0, y / 0.56, y / 0.66)) ** 2); farben = np.array([oklab(rgb(c)) for c in ("#fff3b4", "#ffdc72", "#ffb53e", "#ee8420", "#b9541a")])
        lab = np.stack([np.interp(weit, [0.10, 0.42, 0.78, 1.05, 1.35], farben[:, i]) for i in range(3)], -1); kerze = stufe(np.abs(q) - 0.125, 0.012, -0.012) * stufe(y, -0.115, -0.15); wachs = oklab(rgb("#fbd68a")) + np.stack([0.05 * stufe(-q, -0.02, 0.08) - 0.06 * stufe(q, 0.0, 0.10) + 0.05 * stufe(y, -0.34, -0.14), 0 * q, 0 * q], -1)
        saum = stufe(np.abs(np.abs(q) - 0.132), 0.020, 0.006) * stufe(y, -0.10, -0.14); lab = lab + (wachs - lab) * kerze[:, None]; lab[:, 0] -= 0.10 * saum; docht = stufe(np.abs(q + 0.012 * np.sin(y * 20)) - 0.014, 0.008, -0.008) * stufe(np.abs(y + 0.09), 0.045, 0.035)
        t = np.clip((y + 0.075) / 0.36, 0, 1); flamme = 0.080 * np.clip(np.sin(np.pi * t ** 0.62), 0, 1) ** 0.9 - np.abs(q - 0.018 * np.sin(5 * t)); hell = stufe(flamme, -0.004, 0.014) * (t > 0) * (t < 1); lab = lab + (oklab(rgb("#fffbe2")) - lab) * hell[:, None]
        return lab + (oklab(rgb("#5c2a16")) - lab) * (docht * (1 - 0.4 * hell))[:, None]


def vierkant(profil):
    """Körper mit quadratischem Querschnitt: profil = (halbe Breite, Höhe) von unten nach oben. Fuß, Glas und Dach der Laterne."""
    q, h = np.array(profil).T
    return lambda p: np.maximum((np.maximum(np.abs(p[:, 0]), np.abs(p[:, 2])) - np.interp(p[:, 1], h, q)) * 0.62, np.maximum(p[:, 1] - h[-1], h[0] - p[:, 1]))


def lantern():
    """Laterne wie das Modell in laterne.py, alles eine Spur kräftiger: Fuß, vier Streben, spitzes Dach mit Ring, hinter dem Glas eine brennende Kerze."""
    fuss = vierkant([(0.53, -1.0), (0.55, -0.93), (0.54, -0.90), (0.40, -0.80)]); streben = union(*[rod((a * 0.335, -0.86, b * 0.335), (a * 0.425, 0.24, b * 0.425), 0.052) for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1))]); glas = vierkant([(0.300, -0.88), (0.385, 0.22)])
    dach = vierkant([(0.50, 0.17), (0.585, 0.175), (0.575, 0.235), (0.335, 0.40), (0.175, 0.60), (0.115, 0.72)]); knauf = ball((0, 0.735, 0), (0.105, 0.06, 0.105)); oese = ring((0, 0.875, 0), (0.25, 0, 1), 0.105, 0.036); blech = mit(STAHL_DUNKEL, labs=STAHL_DUNKEL.labs * [[1.2], [1.15], [1.0], [0.86], [0.84]], edge=1.0)
    return [(fuss, blech), (streben, blech), (glas, Scheibe(["#5a2a10", "#fff0b0"], gloss=0.10, tight=30, edge=0, dirt=0)), (union(dach, knauf), blech), (oese, blech)], "behaelter", dict(leuchtet="#ffb648", fuelle=0.84)


def clay_tablet():
    """Tontafel eines Schreibers: noch feuchter Ton mit Reihen aus Kerben, davor lehnt der Griffel aus Rohr, mit dem sie eingedrückt sind. Gezählte Striche und Punkte, keine Schrift, die es gibt."""
    ton = Material(["#3a1c14", "#80492f", "#c48657", "#ebbd8b", "#fdebcb"], gloss=0.10, tight=8, grain=flecken(0.35, 0.06), grain_by=0.14, edge=0.7); um = curve([(-0.66, 0.84), (-0.10, 0.90), (0.62, 0.85), (0.72, 0.30), (0.68, -0.40), (0.62, -0.86), (0.0, -0.90), (-0.64, -0.84), (-0.70, -0.20), (-0.72, 0.40)], steps=6)
    tafel_ = uneven(plate(um, 0.30, 0.10), lambda p: noise(p, 0.45, 2, seed=5), 0.014); striche, keile = [], []; r = np.random.default_rng(8)
    for zeile, (y, zeichen) in enumerate(((0.62, "|||.|"), (0.30, "||/..|"), (-0.02, "|..|||"), (-0.34, "/||."))):  # | Kerbe, / schräge Kerbe, . Punkt
        for i, z in enumerate(zeichen):
            x = -0.47 + i * 0.185 + r.normal() * 0.010; h = 0.095 + r.normal() * 0.006; s_ = 0.055 if z == "/" else 0.008
            keile.append(ball((x, y - 0.02, 0.175), (0.050, 0.050, 0.060)) if z == "." else rod((x - s_, y - h, 0.185), (x + s_, y + h * 0.7, 0.160), 0.026, 0.052))
    linien = Strokes([[(-0.56, y + r.normal() * 0.01), (0.56, y + r.normal() * 0.01)] for y in (0.465, 0.145, -0.180)]); tafel_ = engrave(cut(tafel_, *keile), linien, 0.030, 0.022)
    riss = Strokes([[(-0.70, -0.52), (-0.50, -0.55), (-0.40, -0.66), (-0.22, -0.70), (-0.14, -0.80)], [(-0.40, -0.66), (-0.37, -0.54)]]); tafel_ = engrave(cut(tafel_, uneven(ball((-0.72, -0.94, 0.16), (0.24, 0.24, 0.30)), lambda p: facets(p, 0.18, 2), 0.030)), riss, 0.016, 0.050)  # Trockenriss und abgeplatzte Ecke: Ton, kein Papier
    lage = dict(roll=-38); griffel = move(turn(union(rod((0, -0.62, 0), (0, 0.80, 0), 0.066, 0.078), *[ring((0, y, 0), (0, 1, 0), 0.072, 0.018) for y in (0.10, 0.52)]), **lage), (0.42, -0.42, 0.30)); spitze = move(turn(rod((0, -0.90, 0), (0, -0.60, 0), 0.006, 0.066), **lage), (0.42, -0.42, 0.30))
    kippen = lambda t_: turn(t_, pitch=-10); ende = matrix(roll=-38) @ np.array([0, -0.86, 0]) + (0.42, -0.42, 0.30); krume = union(*[ball(ende + d, k) for d, k in ((np.array([0.10, -0.02, -0.02]), 0.040), (np.array([-0.05, 0.10, -0.06]), 0.030))])
    return [(kippen(tafel_), ton), (kippen(griffel), mit(HOLZ_HELL, grain=maser(1, 0.05), grain_by=0.3)), (kippen(spitze), mit(HOLZ_DUNKEL, grain_by=0.1)), (kippen(krume), ton)], "brocken", dict(dreh=dict(yaw=-20, pitch=14))


def baskets():
    """Tragekorb, nur für die Forschung: Kiepe aus Weidenruten mit dickem gedrehtem Rand, randvoll mit Scheiten und einem Stein. Ein einziger Riemen läuft auf der Schattenseite über den Rand:
    Frei an der Seite wäre er der Henkel eines Bierkrugs, zwei vorn zerschneiden klein das Geflecht."""
    voll = drehteil(curve([(0, -0.98), (0.42, -0.98), (0.50, -0.92), (0.63, -0.52), (0.72, -0.08), (0.75, 0.38), (0.73, 0.41), (0, 0.41)], False, 8)); innen = drehteil(np.array([(0, -0.10), (0.60, -0.10), (0.66, 0.36), (0.69, 0.9), (0, 0.9)]))
    def lage(p):  # wo auf dem Geflecht: Stab, Reihe, Höhe in der Reihe -1..1, und ob die Rute dort vor (1) oder hinter (-1) dem Stab läuft. Die Reihen schwanken wie von Hand
        w = np.arctan2(p[:, 2], p[:, 0]); r = (p[:, 1] + 0.95 + 0.014 * np.sin(3 * w + 5 * p[:, 1]) + 0.009 * np.sin(5 * w - 9 * p[:, 1] + 2)) / 0.170; u, k = w * 6 / np.pi, np.floor(r); return u, k, 2 * (r - k) - 1, np.cos(np.pi * (u + k))
    def ruten(p):
        u, _, v, vorn = lage(p); rund = np.sqrt(np.clip(1 - v * v, 0, 1)); stab = np.sqrt(np.clip(1 - ((u - np.round(u)) / 0.20) ** 2, 0, 1)); return np.maximum(0.55 * rund + (0.16 + 0.29 * vorn) * (0.35 + 0.65 * rund), 0.10 + 0.50 * stab)
    def ton(p):  # jede Reihe eine Spur heller oder dunkler, Fasern längs
        u, k, _, vorn = lage(p); faser = noise(np.stack([u * 0.10, p[:, 1] * 1.6, k * 0.37], -1).astype(np.float32), 0.10, 2, seed=2); return np.clip(0.5 + 0.40 * (np.sin(k * 12.9898 + 3.1) * 43758.5453 % 1 - 0.5) + 0.35 * (faser - 0.5) + 0.20 * vorn, 0, 1)
    def rand(hoehe, radius, dick, schlaege):  # zwei dicke Stränge, umeinander gedreht
        def f(p): y = p[:, 1] - hoehe; r = np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) - radius; w = np.arctan2(y, r) + schlaege * np.arctan2(p[:, 2], p[:, 0]); return np.sqrt(r * r + y * y) - dick * (0.74 + 0.325 * np.abs(np.sin(w)) ** 0.6)
        return near(f, (0, hoehe, 0), radius=radius + 0.2)
    weide = Material(["#2a1510", "#6d4220", "#b9833c", "#e6bd6c", "#fdedbd"], gloss=0.14, tight=12, grain=ton, grain_by=0.42, edge=0.7, dirt=1.0); strang = mit(weide, grain=flecken(0.14, 0.04), grain_by=0.16)
    kipp = dict(yaw=-8, pitch=25); d = np.degrees(np.arctan2(*(np.array([0, 0, 1.0]) @ matrix(**kipp))[[0, 2]])) + 36; vorn_ = lambda y, z: matrix(yaw=d) @ np.array([0, y, z])  # der Riemen sitzt 36 Grad rechts vom Betrachter
    band = common(cut(strap(union(grow(voll, 0.032), ring((0, 0.39, 0), (0, 1, 0), 0.745, 0.110)), (0, 0, 0), (1, 0, 0), 0.175, 0.055, 0.02), innen), lambda p: np.maximum(0.2 - p[:, 2], -0.90 - p[:, 1])); band = near(turn(band, yaw=d), vorn_(-0.2, 0.70), radius=0.90)
    schliesse = near(move(turn(schnalle((0, 0, 0), 0.150, 0.125, 0.036, 6), yaw=d), vorn_(0.08, 0.838)), vorn_(0.08, 0.838), radius=0.28); scheite, schnitte = [], []
    for a, b, g, w in (((-0.10, 0, -0.05), (-0.42, 0.84, 0.26), 0.205, 2.2), ((-0.02, 0, -0.30), (0.04, 1.02, -0.16), 0.225, 0.6), ((0.04, 0, 0.05), (0.06, 0.66, 0.42), 0.185, 4.1), ((0.26, 0, -0.25), (0.48, 0.84, -0.20), 0.175, 1.4)):
        a, b = _vec3(a), _vec3(b); e = (b - a) / np.linalg.norm(b - a); q = np.cross(e, (0.2, 0.1, 1.0)); q /= np.linalg.norm(q); s = np.cross(e, q); q, s = q * np.cos(w) + s * np.sin(w), s * np.cos(w) - q * np.sin(w); o = b + e * 0.026
        scheite.append(near(uneven(cylinder(a, b, g, g * 0.96, 0.02), lambda p, n=int(g * 100): noise(p, 0.12, 2, (1, 0.25, 1), n), 0.024), a, b, g + 0.12))
        rillen = [ring(o + q * g * 0.10, e, g * r, 0.011) for r in (0.24, 0.50)]; riss = rod(o + q * g * 0.10, o + q * g * 0.95 + s * g * 0.10, 0.012, 0.034); schnitte.append(near(cut(cylinder(b - e * 0.02, o, g * 0.88, g * 0.85, 0.012), *rillen, riss), b, radius=g + 0.12))  # Jahresringe als Rillen: Erhaben sind es Deckel
    scheit = Material(["#1c0f10", "#4a2a1e", "#80553a", "#b08558", "#e6cfa4"], gloss=0.04, grain=maser(breite=0.09), grain_by=0.50, edge=0.8, dirt=0.9); stein = near(bruchstein((0.42, 0.50, 0.26), (0.29, 0.27, 0.27), seed=3), (0.42, 0.50, 0.26), radius=0.46)
    return [(cut(uneven(voll, ruten, 0.050), innen), weide), (rand(0.39, 0.745, 0.115, 9), strang), (rand(-0.93, 0.475, 0.080, 7), strang), (band, LEDER_DUNKEL), (schliesse, MESSING), (union(*scheite), scheit), (union(*schnitte), HOLZ_GESCHNITZT), (stein, STEIN_GRAU)], "behaelter", dict(dreh=kipp)


ALLE_BILDER = ["bow", "arrow", "pistol", "machine_gun", "rocket_launcher", "bullets", "rocket", "bronze_armor", "iron_armor", "plate_armor", "leather_pouch", "backpack", "torch", "lantern", "crossbow", "clay_tablet", "baskets"]
ordner = lambda name: ("icons/techs/" if name == "baskets" else "items/") + name  # der Korb ist kein Gegenstand

if __name__ == "__main__":
    start = time.time()
    for name in sys.argv[1:] or ALLE_BILDER:
        teile = globals()[name]()
        if teile: modell, art, *mehr = teile; bild(modell, art, ordner(name), **(mehr[0] if mehr else {}))  # die Fackel speichert selbst
    if len(sys.argv) == 1: blatt(os.path.join(PROBE, "blatt_ausruestung.png"), [ordner(n) for n in ALLE_BILDER], spalten=3); print(f"zusammen {time.time() - start:.0f} s")
