"""Figuren: Kleidung, Gesichter und Umrisse aller Einheiten und Klassen, dazu die Waffen der Soldaten. Wie gemalt wird, steht in huellen.py, die Regeln in STIL.md.

python3 figuren.py                     alles malen, nach assets/units/ und assets/weapons/ (etwa zwei Minuten je Figur)
python3 figuren.py mage healer         nur diese
python3 figuren.py --probe mage        klein und schnell, nur ein Blatt zum Ansehen in $AOB_ARBEIT/malen/figuren/
"""
import sys, time
from huellen import *
from huellen import _bild, _glb, _naechste, _netz, _schlank, _stoff, _voll
from werkstoffe import _spiegel
import ausruestung, faehigkeiten, werkzeug  # Waffen: dieselben Formen wie ihre Bilder in der Leiste

SEITEN = {"left": 1, "right": -1}  # ihre linke Seite liegt bei +x


# --- Werkstoffe -------------------------------------------------------------------------------------------------------

def werk(farben, volk=False, **k):
    m = Material(farben, **{"gloss": 0.03, "grain": flecken(0.30, 0.05), "grain_by": 0.10, "edge": 0.45, "dirt": 0.7, **k}); m.volk = volk; return m


def heller_himmel(stoff, hoch, quer=0.0):
    """Metall, das senkrecht steht (Klinge, Kronreif), spiegelt sonst den dunklen Boden. quer: rechte Seite dunkler als die linke."""
    return mit(stoff, spiegel=lambda r: _spiegel(np.stack([r[:, 0], r[:, 1] + hoch - quer * r[:, 0], r[:, 2]], 1)))


VOLK = werk(["#38345a", "#777299", "#bbb5c2", "#ebe5e0", "#ffffff"], True)  # wird im Spiel gefärbt: Schatten kühl, Licht warm
WOLLE = werk(["#22171a", "#4a342b", "#7c5f46", "#a88a66", "#d8bf97"])
WOLLE_GRAU = werk(["#1b1c26", "#3d3f49", "#6b6b6c", "#98948b", "#cfc8b8"])
LEIN = werk(["#4a3a40", "#8c7566", "#cdb795", "#efe2c4", "#fffaea"])
SCHUERZE = mit(LEDER_HELL, grain=flecken(0.35, 0.06), grain_by=0.16, edge=0.6)
GURT = werk(["#1a0e0c", "#3f2519", "#6a452c", "#976b45", "#d0a878"], gloss=0.20, tight=9, grain_by=0.12, edge=0.6)  # dunkles Leder, brauner als LEDER_DUNKEL (das wird in großen Flächen rosa)
FADEN = mit(SCHNUR, grain=None, edge=0.3)
HOLZ = mit(HOLZ_HELL, grain_by=0.35)
GOLDEN = mit(MESSING, gloss=0.5)
FELL = ["#1b1113", "#45302a", "#7b5c46", "#b0906c", "#e6d0aa"]
WILDLEDER = werk(["#1d0f0d", "#4a2b1e", "#7a4e32", "#a9774e", "#d8ae7e"], grain=flecken(0.30, 0.05), grain_by=0.16, edge=0.5)
ZAHN = werk(["#5b4a45", "#a89680", "#dccdb0", "#f6ecd4", "#fffdf2"], gloss=0.25, tight=14, grain=None)
ROBE = werk(["#130b38", "#2d2178", "#4f3db4", "#7f6cdc", "#c3b6fa"])  # Magier: Blau-Violett seiner Fähigkeitenbilder
GOLDBORTE = werk(["#3d200c", "#8a5414", "#d29a2a", "#f3cf62", "#fff2b8"], gloss=0.25, tight=16, grain=flecken(0.06, 0.02), grain_by=0.22)
GRUEN = werk(["#0c2a24", "#1c523c", "#388552", "#72b86c", "#c3e7a3"])  # Heiler, Krieger, Schütze, Baumeister: Farben ihrer Fähigkeitenbilder
ROT = werk(["#2a0812", "#5f1422", "#9c2531", "#cf4c45", "#f4a088"])
WEINROT = werk(["#16060e", "#330f1b", "#561b28", "#7d3338", "#ac6257"])  # Krieger: so dunkel, dass er auf der Karte nicht als Gegner gilt
PETROL = werk(["#062430", "#0d4350", "#196d75", "#409c98", "#9ad8c8"])
OCKER = werk(["#34160a", "#743a12", "#b86a22", "#e29c48", "#fcd696"])
OLIV = werk(["#191d16", "#383f2a", "#626a44", "#939867", "#cecfa0"])
FILZ = werk(["#0f0c13", "#231c22", "#3d3133", "#62514a", "#998672"])
STIEFELLEDER = werk(["#0f0b10", "#271c1e", "#483633", "#75594c", "#b59a80"], gloss=0.25, tight=10, grain_by=0.10, edge=0.6)
KETTE = werk(["#10131d", "#2c3241", "#596273", "#97a0ab", "#e3e8ea"], gloss=0.35, tight=14, grain=None, edge=0.9, dirt=1.0)
BLECH = mit(KETTE, labs=KETTE.labs * [0.90, 1, 1], gloss=0.50, tight=14, grain=flecken(0.30, 0.05), grain_by=0.16)  # matter als bei den Gegenständen, sonst sieht Eisen auf runden Flächen nach Chrom aus
HELMSTAHL = werk(["#0c1013", "#222a29", "#424d46", "#6f7a6c", "#b4bca4"], gloss=0.35, tight=12, grain=flecken(0.25, 0.05), grain_by=0.12, edge=0.9)
HERMELIN = ["#4b4452", "#928a93", "#d3ccc6", "#f6f0e4", "#fffdf6"]
HARTLEDER = werk(["#170a0c", "#3a1b18", "#643224", "#935436", "#cc9264"], gloss=0.35, tight=12, grain=flecken(0.30, 0.05), grain_by=0.14, edge=0.75)  # Panzer und Kappen aus gehärtetem Leder
KIESEL = werk(["#1b1d28", "#454751", "#7f7e7c", "#b9b5aa", "#f3ecdc"], grain=flecken(0.12, 0.04), grain_by=0.25, edge=0.6)
DUNKEL = werk(["#120d14", "#1c151d", "#2a2028", "#3a2e34", "#54464a"], grain=None)


def haut(ton="hell"):
    """Haut mit wärmeren Wangen, Nase und Ohren (Maße des Kopfes)."""
    farben = {"hell": ["#5e2c2a", "#ab664e", "#e3a681", "#f8d1aa", "#fff0d8"], "warm": ["#4a2321", "#955339", "#d09064", "#efbf92", "#fde5c4"], "braun": ["#2b1512", "#653526", "#9d6240", "#c98f63", "#eec49a"], "dunkel": ["#1c0e0e", "#472519", "#75452c", "#a16b45", "#d2a077"]}[ton]
    rot = ["#%02x%02x%02x" % tuple(int(np.clip(v, 0, 1) * 255) for v in from_oklab(oklab(rgb(c)) * [0.92, 1, 1] + [0, 0.045, 0.012])) for c in farben]
    def roete(p):
        x = np.abs(p[:, 0]); w = np.exp(-((x - 0.235) / 0.085) ** 2 - ((p[:, 1] - 0.265) / 0.065) ** 2) * (p[:, 2] > 0.2)
        return np.clip(0.55 * w + 0.75 * np.exp(-(x / 0.09) ** 2 - ((p[:, 1] - 0.28) / 0.06) ** 2) * (p[:, 2] > 0.4) + 0.5 * (x > 0.41), 0, 1)
    m = werk(farben, second=rot, where=roete, gloss=0.05, tight=8, grain_by=0.05, edge=0.35, dirt=0.55); m.stufen = 0.25; return m


HAARFARBEN = {"kastanie": ["#1a0a0b", "#3d1613", "#68291b", "#94472a", "#c2784b"], "braun": ["#1a0d0c", "#3f2118", "#6d3d24", "#9d6238", "#cf9a62"], "schwarz": ["#0b0a12", "#1d1a24", "#352f38", "#574d52", "#8d8078"], "rot": ["#2a0b0a", "#5a1b11", "#893818", "#ae5a28", "#c98346"],
    "blond": ["#3a2110", "#7c4f1f", "#bb8737", "#e4bb66", "#fbe7b0"], "grau": ["#26232c", "#55525b", "#8e8a8c", "#c3beb8", "#f1ece2"], "weiss": ["#4a4654", "#8b8791", "#c8c3c1", "#efeae0", "#fffdf4"]}


def zotteln(teil, feld, hoch, farben, ton=0.85, **k):
    """Haar, Bart oder Fell: Büschel als Relief und als Farbe. Ergibt (Teil, Werkstoff)."""
    return uneven(teil, lambda p: feld(p)[0], hoch), werk(farben, **{"grain": lambda p: feld(p)[1], "grain_by": ton, "gloss": 0.06, "edge": 0.30, "dirt": 0.30, **k})


def haar(k, farbe, seed=0, gross=0.17, lang=2.6, hoch=0.012, ton=0.85):
    """Haar über einem Körper k = rohrform(…, bogen=True)."""
    return zotteln(k, auf(k, pelz(k.halb, gross, 0.046, seed, lang, 1.0, 0.68)), hoch, HAARFARBEN[farbe], ton)


def gekaemmt(halb, breit=0.19, seed=0):
    """Muster (Höhe, Ton): glatt gekämmtes Haar, Strähnen vom Scheitel bis zum Rand ohne Spitzen dazwischen."""
    z = np.random.default_rng(seed).random((89, 2)).astype(F); n = round(2 * halb / breit)
    def g(s, y):
        def lage(m, k):
            o = (s / (2 * halb) + 0.5) * m; o = o + 0.28 * np.sin(2 * np.pi * round(m / 2.6) / m * o + k) + 0.20 * np.sin(y * 8 + k)  # ungleich breit, leicht geschwungen
            i = np.floor(o).astype(np.int32); return z[(i % m + k) % 89], 1 - np.abs(2 * (o - i) - 1) ** 3
        (a, gross), (b, mittel) = lage(n, 0), lage(3 * n + 1, 31)
        glanz = np.exp(-((y - (0.93 + 0.05 * a[:, 1])) / 0.055) ** 2)  # Lichtstreif quer übers Haar, je Strähne etwas versetzt
        return 0.8 * gross + 0.2 * mittel, 0.18 + 0.20 * a[:, 0] + 0.16 * gross + 0.18 * b[:, 0] + 0.06 * mittel + 0.20 * glanz * gross
    return g


# --- Bausteine --------------------------------------------------------------------------------------------------------

def neben(punkte, weg):
    """Parallele Linie, weg nach links in Laufrichtung."""
    p = np.asarray(punkte, float); t = np.gradient(p, axis=0); t /= np.sqrt((t * t).sum(1, keepdims=True)) + 1e-9; return p + np.stack([-t[:, 1], t[:, 0]], 1) * weg


def band(teil, punkte, breit, dick=0.016, seite="vorn"):
    """Riemen oder Borte entlang einer Linie auf einer Seite."""
    l = Linien([punkte], breit / 2 + 0.06, 400); return auflage(teil, lambda u, v: l(u, v) - breit / 2, dick, seite)


def riemenband(teil, punkte, breit, leder=GURT, dick=0.018, seite="vorn", faden=FADEN, bis=9.0):
    """Riemen mit Naht an beiden Rändern. bis: Höhe, in der ein Kragen beginnt. Ergibt Paare (Teil, Werkstoff)."""
    p = curve(punkte, False, 6) if len(punkte) > 2 else np.asarray(punkte, float); b = band(teil, p, breit, dick, seite)
    paare = [(b, leder), (naht(grow(teil, dick), [neben(p, breit * 0.32), neben(p, -breit * 0.32)], seite, 0.0045, (0.024, 0.016)), faden)]
    return [(common(t, lambda p: p[:, 1] - bis), w) for t, w in paare] if bis < 9 else paare


def schulterband(teil, x, breit, dick):
    """Das Stück eines Trägers, das oben auf der Schulter liegt."""
    return common(band(teil, [(x, -0.30), (x, 0.30)], breit, dick, "oben"), lambda p: 1.14 - p[:, 1])


def traeger(g, teil, leder):
    """Schürzenträger: vorn mit einer Niete am Latz, über die Schultern, auf dem Rücken gekreuzt."""
    for s in (1, -1):
        g.formen(riemenband(teil, [(0.17 * s, 1.00), (0.20 * s, 1.10), (0.235 * s, 1.25)], 0.085, leder, 0.030)); g.form(schulterband(teil, 0.235 * s, 0.085, 0.022), leder)
        g.formen(riemenband(teil, [(-0.235 * s, 1.25), (0.235 * s, 0.42)], 0.085, leder, 0.022 + 0.008 * (s > 0), "hinten"))
        g.form(niete((0.172 * s, 0.985, 0.312), radius=0.024), GOLDEN)


def behang(g, ringe, stoff, seed=0, zahl=13, falte=0.012, rund=0.05):
    """Schürze: ein Stück vom Gürtel bis zum Saum, am Oberkörper fest, hängt frei vor den Beinen. Halb auf den Rumpf und halb auf die Beine gemalt, brach der Stoff an der Hüfte. rund: so viel höher hängen die Ecken. Ergibt (Teil, Höhe des Saums über x)."""
    y, b = ringe[0][:2]; k = rohrform(ringe, kappe=0.006, weich=0.03); bogen = lambda x: rund * np.clip(np.abs(x) / b, 0, 1.1) ** 3; hebt = lambda p, w: p + np.stack([0 * p[..., 0], w * bogen(p[..., 0]) * np.clip(1 - (p[..., 1] - y) / 0.2, 0, 1), 0 * p[..., 0]], -1).astype(p.dtype)
    u = uneven(k, auf(k, falten(k.halb, ringe[-1][0] + 0.05, y - 0.25, zahl, 0.045, 0.04, seed, 1.0)), falte); g.huelle(ringe, ecke=0, grat=True, oben=False, biegen=lambda p: hebt(p, 1)); return g.form(lambda p: u(hebt(p, -1)), stoff), lambda x: y + bogen(np.asarray(x))


def schuerze(g, leder, saum_, breit, gurt_=0.37, seed=0):
    """Lederschürze unter dem Gürtel, rundum gesteppt. Der Latz darüber ist auf den Rumpf gemalt."""
    vorher = len(g.teile); q, kante = behang(g, [(saum_, breit + 0.010, 0.020, 0.010, 0, 0.388), (0.05, breit + 0.006, 0.020, 0.010, 0, 0.369), (0.21, breit, 0.019, 0.010, 0, 0.338), (gurt_, breit - 0.004, 0.014, 0.010, 0, 0.297)], leder, seed, 4, 0.0045, 0.04)
    x = np.linspace(0.024 - breit, breit - 0.024, 9); g.form(naht(q, [np.concatenate([[(0.024 - breit, 0.30)], np.stack([x, kante(x) + 0.036], 1), [(breit - 0.024, 0.30)]])]), FADEN); g.huellen[-1].nur = g.teile[vorher:]


def rockschoss(g, stoff, rand, oben, unten, offen, seed=0):
    """Langer Schoß eines Rocks: ein Stück vom Gürtel bis zum Saum, am Oberkörper fest und um ihn herum, vorn keilförmig offen (offen = halbe Breite oben und unten), die Kante in der Farbe rand."""
    h, m = (oben - unten) / 2, (oben + unten) / 2; l = np.array([(sum(offen) / 2, m, 0.342), (0.24, m, 0.345), (0.345, m, 0.336), (0.424, m, 0.255), (0.436, m, 0.12), (0.436, m, -0.10), (0.424, m, -0.245), (0.345, m, -0.334), (0.18, m, -0.350), (0.0, m, -0.352)])
    l = np.concatenate([l, l[-2::-1] * [-1, 1, 1]]); n = len(l); l = np.array(curve([tuple(z) for z in l], False, 5)); b = Bahn(l, (0, 1, 0)); weg = np.concatenate([[0], np.cumsum(np.sqrt((np.diff(l, axis=0) ** 2).sum(1)))]); lang = weg[-1]; dick = 0.015; t_ = np.linspace(0, 1, n)
    absteht = np.array([0.040, 0.040, 0.038, 0.030, 0.026, 0.026, 0.032, 0.040, 0.044, 0.044, 0.044, 0.040, 0.032, 0.026, 0.026, 0.030, 0.038, 0.040, 0.040])
    keil = (offen[1] - offen[0]) / 2 / lang; enden = lambda t: np.clip(1 - t * lang / 0.10, 0, 1) - np.clip(1 - (1 - t) * lang / 0.10, 0, 1); wellen = lambda t: 0.014 * np.sin(t * 6.283 * 5 + seed)
    def biegen(p, k=1):  # unten steht er ab, die vordere Kante läuft schräg, der Saum schwingt
        x, t, y = p[..., 0], p[..., 1], p[..., 2]; u = np.clip(-y / h, -1, 1.1); return np.stack([x + k * np.interp(t, t_, absteht) * u, t + k * keil * u * enden(t), y - k * wellen(t) * np.clip(u, 0, 1)], -1).astype(np.asarray(p).dtype)
    lage = merken(lambda p: biegen(np.stack(b.zurueck(p), -1).astype(F), -1)); a = falten(lang / 2, h, -h * 1.3, 17, 0.050, 0.05, seed, 1.0)
    def koerper(p): x, t, y = lage(p).T; s = (t - 0.5) * lang; d = np.stack([np.abs(x) - dick, np.abs(s) - lang / 2, np.abs(y) - h], -1); return (np.sqrt((np.maximum(d, 0) ** 2).sum(-1)) + np.minimum(d.max(-1), 0) - 0.014 * a(s, y) * (np.abs(s) < lang / 2 - 0.02)) * 0.85
    t = g.form(koerper, stoff); g.form(lambda p: np.maximum(t(p) - 0.006, np.minimum(np.minimum(lage(p)[:, 1], 1 - lage(p)[:, 1]) * lang - 0.050, lage(p)[:, 0] + 0.004)), rand); g.huelle([(i / (n - 1), dick, h, 0.004) for i in range(n)], ecke=0, biegen=lambda p: b(biegen(p))); return t


def gurt(teil, y, breit=0.085, dick=0.022, leder=GURT, schnalle_=GOLDEN, x=0.0, vorn=0.30):
    """Gürtel mit Schnalle. vorn = Tiefe des Teils dort, wo die Schnalle sitzt."""
    paare = [(strap(teil, (0, y, 0), (0, 1, 0), breit, dick, 0.008), leder)]
    if schnalle_: paare.append((schnalle((x, y, vorn + dick), breit * 0.62, breit * 0.66, 0.0125), schnalle_))
    return paare


def bein(f, seite, hose, naht_=None, knie=0.0, weit=0.0, schuh=None, falte=0.014, bund=-0.60, seed=0):
    """Hosenbein von der Hüfte bis zum Bund (Höhe bund). Der Schuh darunter kommt aus schuh_*()."""
    s = SEITEN[seite]; g = f["leg-" + seite]
    ringe = [(bund - 0.03, 0.155, 0.165, 0.06, 0.004 * s), (bund + 0.02, 0.168 + weit, 0.178 + weit, 0.07, 0.004 * s), (-0.36, 0.172 + weit * 0.6, 0.182 + weit * 0.6, 0.06), (0.0, 0.182, 0.195, 0.06)]
    k = rohrform(ringe); a, b = stauch(k.halb, bund - 0.02, bund + 0.20, 2, seed + s), falten(k.halb, 0.0, -0.42, 9, 0.045, seed=seed + s + 7)
    stoff = uneven(k, auf(k, lambda s, y: np.clip(0.42 * a(s, y) + 0.45 * b(s, y) + 0.20, 0, 1)), falte); g.form(stoff, hose); g.schatten(box((0, 0.35, 0), (0.42, 0.33, 0.30)))
    return ringe, k


def schuh_weich(f, seite, leder=GURT, umschlag=None, oben=-0.60, schnur=True):
    """Weicher Lederschuh bis über den Knöchel, Umschlag am Bund, mit Schnur gebunden. Ergibt die Ringe der Hülle."""
    s = SEITEN[seite]; g = f["leg-" + seite]; unten = [(-1.0, 0.165, 0.215, 0.09, 0, 0.022), (-0.955, 0.183, 0.236, 0.10, 0, 0.026)]
    fuss = [(-0.955, 0.176, 0.228, 0.10, 0, 0.022), (-0.88, 0.178, 0.226, 0.11, 0, 0.018), (-0.80, 0.166, 0.196, 0.09, 0, 0.0), (oben - 0.10, 0.155, 0.172, 0.07, 0, -0.005)]
    bund = [(oben - 0.10, 0.180, 0.196, 0.08, 0, -0.004), (oben - 0.07, 0.187, 0.203, 0.09, 0, -0.004), (oben, 0.184, 0.200, 0.08, 0, -0.004)]
    g.form(rohrform(unten), mit(GURT, labs=GURT.labs * [0.62, 1, 1])); k = rohrform(fuss + [(oben - 0.05, 0.155, 0.172, 0.07, 0, -0.005)])
    g.form(rille(uneven(k, auf(k, stauch(k.halb, -0.86, oben - 0.06, 3, 5 + s)), 0.010), [[(-0.20, -0.885), (-0.07, -0.865), (0, -0.845), (0.07, -0.865), (0.20, -0.885)]], "vorn", 0.016, 0.010), leder)
    b = rohrform(bund); g.form(uneven(b, auf(b, stauch(b.halb, oben - 0.11, oben + 0.01, 1.6, 9 + s)), 0.008), umschlag or mit(leder, labs=leder.labs * [1.10, 1, 1]))
    if schnur: g.form(lash(k, (0, oben - 0.145, 0), (0.05, 1, 0.08 * s), 0.013, 2, strands=30, seed=3 + s), SCHNUR)
    return unten + fuss + bund


def bein_huelle(f, seite, *abschnitte):
    f["leg-" + seite].huelle([r for a in abschnitte for r in a], unten=True, oben=True)


def arm(f, seite, aermel, handschuh=None, ton="hell", kurz=-0.48, rolle=True, falte=0.013, seed=0, schiene=None, muster=None, kappe=True):
    """Arm mit Ärmel bis zur Höhe kurz (umgekrempelt), darunter Haut und Faust, auf Wunsch mit geschnürter Armschiene. kappe: Der Stoff läuft am Rumpf über die Schulter weiter (schulterkappe), ein Werkstoff statt True ergibt dazu eine Schulterklappe. Ergibt die Ringe der Hülle."""
    s = SEITEN[seite]; m = 0.205 * s; g = f["arm-" + seite]
    unterarm = [(-0.70, 0.112, 0.122, 0.06, m)] * (kurz > -0.60 and not schiene) + [(kurz - 0.02 if rolle else kurz, 0.142, 0.150, 0.06, m)]; faust = hand(g, s, unterarm, ton, handschuh)
    rollen = [(kurz - 0.13, 0.166, 0.174, 0.07, m), (kurz - 0.11, 0.180, 0.188, 0.08, m), (kurz - 0.02, 0.180, 0.188, 0.08, m), (kurz, 0.166, 0.174, 0.07, m)] if rolle else []
    oben = [(kurz, 0.158, 0.168, 0.07, m), (kurz + 0.18, 0.172, 0.178, 0.07, m), (-0.05, 0.182, 0.190, 0.08, m), (0.04, 0.172, 0.180, 0.10, m), (0.085, 0.142, 0.150, 0.10, m), (0.105, 0.10, 0.105, 0.09, m)]
    k = rohrform([(kurz - 0.05, *oben[0][1:])] + oben)  # reicht unter die Rolle, sonst schaut man am Saum in einen Spalt
    a, b = stauch(k.halb, kurz - 0.02, kurz + 0.22, 3, seed + s), falten(k.halb, 0.10, -0.40, 8, 0.045, seed=seed + s + 3)
    wurf = muster(k.halb) if muster else lambda s, y: np.clip(0.5 * a(s, y) + 0.6 * b(s, y) + 0.1, 0, 1); g.form(uneven(k, auf(k, wurf), falte), aermel)
    if kappe: schulterkappe(f, seite, aermel, k, wurf, falte, None if kappe is True else kappe)
    if rolle: r = rohrform(rollen); g.form(uneven(r, auf(r, stauch(r.halb, kurz - 0.14, kurz + 0.01, 2.4, seed + 11 + s)), 0.007), mit(aermel, labs=aermel.labs * [1.02, 1, 1]))
    unterarm[-1] = (rollen[0][0] if rolle else kurz, *unterarm[-1][1:]); mitte = []
    if schiene:
        mitte = [(-0.79, 0.146, 0.156, 0.07, m), (-0.775, 0.158, 0.168, 0.07, m), (-0.55, 0.164, 0.174, 0.07, m), (-0.535, 0.152, 0.162, 0.07, m)]
        w = stueck(g, mitte, schiene, huelle=False)
        g.formen([(strap(w, (m, y, 0), (0, 1, 0), 0.030, 0.009, 0.004), mit(schiene, labs=schiene.labs * [1.22, 1, 1])) for y in (-0.755, -0.565)] + [(naht(w, [[(m - 0.035, y - 0.022), (m + 0.035, y + 0.022)], [(m + 0.035, y - 0.022), (m - 0.035, y + 0.022)]], dick=0.007, stich=None), FADEN) for y in (-0.705, -0.655, -0.605)])
    return faust + (mitte or unterarm) + rollen + oben


def hand(g, s, weiter, ton="hell", leder=None):
    """Faust um einen Griff, der von hinten nach vorn durch (m, -0.9) läuft. Die Finger greifen von außen darunter hindurch, der Daumen legt sich innen über ihre Spitzen: So sieht der Spieler sie vor sich.
    weiter = Ringe des Unterarms aus demselben Werkstoff, leder = Handschuh statt Haut. Ergibt vier Ringe, sie kommen unten an die Hülle des Arms."""
    m = np.array([0.205 * s, 0, 0]); hin = lambda i, y, z: np.array([-s * i, y, z]); setz = lambda teil, stoff: g.form(move(teil, m), stoff); haut_ = haut(ton)  # gebaut um x = 0, i > 0 ist innen, zum Körper hin
    rot = lambda p: np.clip(0.45 * np.exp(-((p[:, 1] + 0.835) / 0.028) ** 2) + 0.30 * stufe(-p[:, 1], 0.92, 1.0), 0, 1)  # Knöchel und Fingerkuppen
    stoff = leder or mit(haut_, where=rot); nagel = mit(haut_, labs=haut_.labs * [1.0, 1, 1] + [0.02, 0.014, -0.010], where=None, second=None, gloss=0.10, tight=10)
    ringe = [(-0.850, 0.129, 0.147, 0.06, m[0] + 0.010 * s), (-0.830, 0.129, 0.147, 0.06, m[0] + 0.009 * s), (-0.800, 0.129, 0.145, 0.06, m[0] + 0.006 * s), (-0.785, 0.127, 0.142, 0.06, m[0] + 0.004 * s)]
    finger = [(0.117, 0.146, 0.126, -0.985, -0.828), (0.039, 0.146, 0.132, -1.0, -0.818), (-0.039, 0.145, 0.129, -0.994, -0.822), (-0.117, 0.138, 0.118, -0.970, -0.834)]  # Zeigefinger bis kleiner Finger: z, außen, innen, unten, oben
    ballen = melt(0.022, move(rohrform([(-0.90, 0.10, 0.12, 0.05, m[0])] + ringe + weiter, weich=0.055), -m), ball(hin(0.075, -0.775, 0.075), (0.055, 0.080, 0.060)))
    faust = melt(0.022, ballen, union(*[box(hin((i - a) / 2, (u + o) / 2, z), ((i + a) / 2, (o - u) / 2, 0.0385), 0.030) for z, a, i, u, o in finger]))
    alles = setz(rille(faust, [[(z - 0.026, -0.952), (z + 0.026, -0.952)] for z, *_ in finger], "links" if s > 0 else "rechts", 0.010, 0.005), stoff); nah = [g.form(lambda p: alles(p), stoff)]  # die Hülle der Finger sieht nur die Hand, sonst malt sie den Saum der Stulpe mit
    A, B, C = hin(0.046, -0.745, 0.072), hin(0.114, -0.825, 0.122), hin(0.137, -0.915, 0.086); M, _ = stelle(A, C - A, hin(1.0, 0, 0.35)); n = M[:, 2]
    eigen = [setz(melt(0.045, ballen, melt(0.02, rod(A, B, 0.044, 0.039), rod(B, C, 0.038, 0.033))), stoff)]  # am Ansatz geht der Daumen in den Ballen über
    platte = lambda ort, r, n: setz(common(ball(ort, r), lambda p: (p - ort.astype(F)) @ n.astype(F) - 0.0065), nagel)  # Fingernagel: flach, sonst sieht er aus wie eine Perle
    if not leder:
        for z, _, i, _, o in finger: nah.append(platte(hin(i - 0.003, o - 0.042, z), (0.016, 0.025, 0.020), hin(1.0, 0, 0)))
        eigen.append(platte(C + 0.030 * n, (0.016, 0.027, 0.022), n))
    ring_ = lambda z, a, i, u, o, weg, auf=0.014: (z, (i + a) / 2 - weg, (o - u - 0.6 * weg - auf) / 2, 0.0, -s * (i - a) / 2, -(u + 0.6 * weg + o - auf) / 2)
    reihe = [ring_(-0.156, *finger[3][1:], 0.010)]  # Hülle der Finger: quer dazu von hinten nach vorn, zwischen zwei Fingern schmaler
    for z, *rest in reversed(finger[:3]): reihe += [ring_(z - 0.039, *rest, 0.022), ring_(z, *rest, 0.0)]
    g.huelle(reihe + [ring_(0.156, *finger[0][1:], 0.022, 0.030)], ecke=0, lage=(np.array([[1.0, 0, 0], [0, 0, -1], [0, 1, 0]]), m), nur=nah)
    b, c = (B - A) @ M, (C - A) @ M
    g.huelle([(-0.03, 0.016, 0.018, 0.0), (b[1], 0.041, 0.039, 0.0, b[0], b[2]), (c[1] + 0.006, 0.035, 0.033, 0.0, c[0], c[2]), (c[1] + 0.032, 0.022, 0.020, 0.0, c[0], c[2])], ecke=0, unten=False, lage=(M, A + m), nur=eigen); return ringe


SAUM = [(0.050, 0.436, 0.346, 0.12), (0.21, 0.416, 0.312, 0.10)]  # so endet jeder Kittel: Der Stoff steht unten etwas ab und fällt über die Beine


def saum(zahl, tief, unten, hoehe, seed, mitte=-0.09):
    """Verschiebt den Saum einer Hülle: jede zweite Ecke hängt tiefer und steht weiter ab. So franst der Umriss wirklich aus, nicht nur das Bild."""
    z = np.random.default_rng(seed).uniform(0.5, 1.4, 64)
    def f(p):
        w = np.arctan2(p[..., 0], p[..., 2] - mitte); i = np.round((w / np.pi + 1) / 2 * zahl).astype(int) % zahl; k = np.clip(1 - (p[..., 1] - unten) / hoehe, 0, 1); aus = k * np.where(i % 2, 1.0, -0.35) * z[i] * tief
        s = np.sqrt(p[..., 0] ** 2 + p[..., 2] ** 2) + 1e-9; return p + np.stack([p[..., 0] / s * aus * 0.4, -aus, p[..., 2] / s * aus * 0.4], -1)
    return f


def rock(g, *ringe, tief=0.024, seed=0, saum=SAUM):
    """Hülle des Oberkörpers mit SAUM. Seine Unterkante schwingt ungleich auf und ab: Eine gerade Kante sah aus wie ein Kasten auf zwei Klötzen."""
    a, b = np.random.default_rng(seed + 40).random(2) * 6.3
    def schwung(p): w = np.arctan2(p[..., 0], p[..., 2]); k = np.clip((0.19 - p[..., 1]) / 0.14, 0, 1); return p - np.stack([0 * w, k * tief * (0.6 * np.sin(3 * w + a) + 0.5 * np.sin(5 * w + b)), 0 * w], -1)
    return g.huelle(_schlank(_voll(saum + list(ringe))), grat=True, biegen=schwung)


def rumpf(f, stoff, ringe=None, falte=0.013, gurt_y=0.42, seed=0, zahl=16, kopf=0.40):
    """Oberkörper mit Falten vom Gürtel hinauf und von den Schultern herunter. Ergibt (Ringe, Körper)."""
    ringe = ringe or [(0.045, 0.430, 0.338, 0.12), (0.21, 0.410, 0.302, 0.10), (0.40, 0.386, 0.272, 0.08), (0.62, 0.378, 0.268, 0.08), (0.90, 0.390, 0.278, 0.09), (1.08, 0.392, 0.276, 0.10), (1.16, 0.372, 0.255, 0.11), (1.20, 0.325, 0.210, 0.11)]
    g = f["torso"]; k = rohrform([(ringe[0][0] - 0.06, *ringe[0][1:])] + ringe)  # die Form reicht tiefer als die Hülle, sonst schaut man am Saum darunter hindurch
    a, b, c = falten(k.halb, gurt_y, 0.95, zahl, 0.040, seed=seed), falten(k.halb, 1.18, 0.70, zahl - 4, 0.045, seed=seed + 1), falten(k.halb, gurt_y, -0.02, zahl, 0.050, seed=seed + 2, kurz=0.9)
    teil = g.form(uneven(k, auf(k, lambda s, y: np.clip(np.maximum(np.maximum(a(s, y), 0.8 * b(s, y)), c(s, y)), 0, 1)), falte), stoff)
    g.schatten(box((0, 1.62, 0), (kopf, 0.40, kopf))); return ringe, teil


# --- Kopf -------------------------------------------------------------------------------------------------------------

KOPF_MASS = 10.0  # der Knoten des Kopfs ist in den Figuren um diesen Faktor verkleinert, seine Flächen sind entsprechend groß
KOPF = [(0.0, 0.325, 0.325, 0.10), (0.035, 0.368, 0.368, 0.11), (0.13, 0.390, 0.388, 0.10), (0.45, 0.400, 0.398, 0.10), (0.68, 0.394, 0.392, 0.11), (0.765, 0.365, 0.365, 0.12), (0.80, 0.31, 0.31, 0.13)]
VORN = 0.396  # so weit vorn liegt das Gesicht
FEIND = False  # Köpfe für fremde Völker (python3 figuren.py --feinde): tiefe Brauen, schmaler Blick, gerader Mund, quer über Nase und Wangen ein Streifen Kriegsbemalung in ihrer Farbe
STREIFEN = True  # nur nicht bei den Falkenleuten: Schwingen auf dem Rücken und Kriegsbemalung zusammen wären ein Indianer-Klischee


def mundstrich(g, breit, y, dick=0.011, tief=0.016):
    """Mund als Linie: bei uns ein kleines Lächeln, beim Feind gerade, mit hängenden Winkeln."""
    auf_ = -0.75 if FEIND else 1.0; g.form(tube(curve([(-breit, y + tief * auf_, VORN), (0, y, VORN + 0.004), (breit, y + tief * auf_, VORN)], False, 4), dick), MUND)


def gesicht(f, ton="hell", augen="#6b4426", brauen="braun", mund="laecheln", nase=1.0, brauenlage=0.0, buschig=1.0, sommer=False, offen=1.0, ohren=True, frau=False, hut=0.575, ohr=0.0):
    """Kopf mit großen freundlichen Augen, Nase, Ohren und Mund. brauenlage: + = innen tief (entschlossen), - = innen hoch (sanft). frau: Wimpern und rötere Lippen. ohr: so viel weiter vorn sitzen die Ohren (vor einer Mähne)."""
    g = f["head"]; h = haut(ton); k = rohrform(KOPF)
    mulde = lambda p: 0.5 - 0.5 * np.exp(-((np.abs(p[:, 0]) - 0.165) / 0.085) ** 2 - ((p[:, 1] - 0.41) / 0.075) ** 2) * (p[:, 2] > 0.2)
    wange = lambda p: np.exp(-((np.abs(p[:, 0]) - 0.225) / 0.10) ** 2 - ((p[:, 1] - 0.235) / 0.075) ** 2) + 0.9 * np.exp(-(p[:, 0] / 0.11) ** 2 - ((p[:, 1] - 0.065) / 0.05) ** 2) + 0.5 * np.exp(-((np.abs(p[:, 0]) - 0.17) / 0.11) ** 2 - ((p[:, 1] - 0.515) / 0.035) ** 2)
    schaedel = uneven(uneven(k, mulde, 0.012), lambda p: 0.5 + 0.5 * wange(p) * (p[:, 2] > 0.2), 0.016)
    n = [(0.250, 0.050 * nase, 0.044, 0.035, 0, VORN + 0.008), (0.275, 0.070 * nase, 0.062, 0.045, 0, VORN + 0.012), (0.315, 0.064 * nase, 0.056, 0.045, 0, VORN + 0.008), (0.37, 0.040 * nase, 0.030, 0.02, 0, VORN), (0.40, 0.026 * nase, 0.012, 0.01, 0, VORN - 0.004)]
    g.form(schaedel, h); g.form(rohrform(n), h); g.huelle(n, ecke=1, dichte=1.1)
    for s in (1, -1) if ohren else ():
        o = [(0.29, 0.022, 0.040, 0.02, 0.405 * s, ohr - 0.015), (0.32, 0.035, 0.062, 0.03, 0.408 * s, ohr - 0.018), (0.43, 0.038, 0.072, 0.03, 0.412 * s, ohr - 0.022), (0.47, 0.025, 0.045, 0.02, 0.408 * s, ohr - 0.022)]
        g.form(rille(rohrform(o), [[(-0.03 - ohr, 0.44), (0.03 - ohr, 0.40), (0.012 - ohr, 0.345)]] if s > 0 else [[(0.03 + ohr, 0.44), (-0.03 + ohr, 0.40), (-0.012 + ohr, 0.345)]], "links" if s > 0 else "rechts", 0.022, 0.012), h)
        g.huelle(o, dichte=0.8)
    if FEIND:
        offen *= 0.94; buschig = min(1.7, buschig * 1.35)
    if FEIND and STREIFEN:
        z_ = lambda p: np.sin(p[:, 0] * 31 + 1.3) * 0.007 + np.sin(p[:, 0] * 83) * 0.004  # mit zwei Fingern gezogen: ungleicher Rand, außen dünn auslaufend. In der Mitte steigt der Strich auf den Nasenrücken, die Spitze bleibt frei (rot wäre sie eine Clownsnase)
        farbe = lambda p: np.maximum(np.maximum(np.abs(p[:, 1] - 0.312 + 0.10 * p[:, 0] ** 2 - 0.050 * np.exp(-(p[:, 0] / 0.060) ** 2) - z_(p)) - 0.034, np.abs(p[:, 0]) - 0.345 - 0.03 * np.sin(p[:, 1] * 130)), 0.15 - p[:, 2]); strich = mit(VOLK, grain=lambda p: 0.5 + 0.5 * np.sin(p[:, 1] * 210 + 2 * np.sin(p[:, 0] * 14)), grain_by=0.30, edge=0.2, gloss=0.03)
        nasenrohr = rohrform(n); g.form(lambda p: np.maximum(schaedel(p) - 0.004, farbe(p)), strich); g.form(lambda p: np.maximum(nasenrohr(p) - 0.004, farbe(p)), strich)
    for s in (1, -1):
        x = 0.170 * s; y = 0.415; kante = lambda p, s=s, x=x: p[:, 1] - 0.415 - 0.030 - 0.42 * (p[:, 0] - x) * s; blick = (lambda t, kante=kante: lambda p: np.maximum(t(p), kante(p) * 0.9)) if FEIND else (lambda t: t)  # das Oberlid fällt zur Nase hin
        iris = werk([from_hex(augen, 0.55), augen, from_hex(augen, 1.35)], grain=lambda p: np.clip((0.43 - p[:, 1]) / 0.07, 0, 1), grain_by=0.9, edge=0, dirt=0)
        g.form(blick(ball((x, y, VORN), (0.076, 0.070 * offen, 0.012))), WEISS); g.form(blick(ball((x - 0.007 * s, y - 0.003, VORN + 0.004), (0.054, 0.062 * offen, 0.012))), iris)
        g.form(blick(ball((x - 0.007 * s, y - 0.003, VORN + 0.009), (0.031, 0.037 * offen, 0.010))), PUPILLE)
        g.form(ball((x - 0.025, y + (0.006 if FEIND else 0.024 * offen), VORN + 0.018), (0.0155, 0.0165, 0.006) if not FEIND else (0.011, 0.012, 0.006)), GLANZ)
        lid = curve([(x - 0.082, y + 0.012 * offen, VORN + 0.004), (x - 0.052, y + 0.056 * offen, VORN + 0.012), (x + 0.004 * s, y + 0.073 * offen, VORN + 0.014), (x + 0.052, y + 0.056 * offen, VORN + 0.012), (x + 0.082, y + 0.012 * offen, VORN + 0.004)], False, 3)
        if FEIND: lid = curve([(x - 0.088 * s, y - 0.012, VORN + 0.006), (x - 0.050 * s, y + 0.010, VORN + 0.013), (x, y + 0.031, VORN + 0.015), (x + 0.050 * s, y + 0.050, VORN + 0.012), (x + 0.090 * s, y + 0.034, VORN + 0.004)][::s], False, 3)
        g.form(tube(lid, 0.0135 if FEIND else 0.0100), LID)
        for i in range(3) if frau else ():
            a, z = lid[int(len(lid) * ((0.72, 0.86, 0.97)[i] if s > 0 else (0.28, 0.14, 0.03)[i]))], (0.016 + 0.007 * i)
            g.form(rod(a, a + np.array([z * s * 1.3, z * 1.1, 0.002]), 0.0085, 0.003), LID)
        b = curve([(x - 0.090 * s, y + 0.108 - 0.030 * brauenlage, VORN + 0.006), (x - 0.03 * s, y + 0.132 - 0.012 * brauenlage, VORN + 0.010), (x + 0.040 * s, y + 0.130 + 0.012 * brauenlage, VORN + 0.008), (x + 0.098 * s, y + 0.096 + 0.016 * brauenlage, VORN + 0.002)], False, 4)
        if FEIND: b = curve([(x - 0.112 * s, y + 0.030, VORN + 0.014), (x - 0.05 * s, y + 0.066, VORN + 0.014), (x + 0.030 * s, y + 0.106, VORN + 0.010), (x + 0.104 * s, y + 0.118, VORN + 0.002)], False, 4)
        if brauen:
            g.form(tube(b, np.interp(np.linspace(0, 1, len(b)), [0, 0.3, 1], np.array([0.022, 0.026, 0.010]) * buschig)), werk(HAARFARBEN[brauen], grain=maser(0, 0.03), grain_by=0.4))
    if mund and FEIND: mundstrich(g, 0.082, 0.152, 0.0125, 0.020)
    elif mund == "laecheln":
        l = curve([(-0.108, 0.186, VORN), (-0.090, 0.170, VORN + 0.002), (-0.045, 0.150, VORN + 0.002), (0.0, 0.143, VORN + 0.002), (0.045, 0.150, VORN + 0.002), (0.090, 0.170, VORN + 0.002), (0.108, 0.186, VORN)], False, 4)
        g.form(tube(l, np.interp(np.linspace(0, 1, len(l)), [0, 0.5, 1], [0.0075, 0.0125, 0.0075])), MUND)
        g.form(ball((0, 0.112 + 0.008 * frau, VORN - 0.002), (0.045 + 0.006 * frau, 0.012 + 0.004 * frau, 0.014)), mit(h, labs=h.labs * [0.95 - 0.10 * frau, 1, 1] + [0, 0.03 + 0.045 * frau, 0.005]))
    if sommer:
        r = np.random.default_rng(5)
        g.form(union(*[ball((s * r.uniform(0.10, 0.30), r.uniform(0.25, 0.33), VORN - 0.004), (0.008, 0.008, 0.010)) for s in (1, -1) for _ in range(6)]), mit(h, labs=h.labs * [0.80, 1, 1] + [0, 0.02, 0.02]))
    # ab der Höhe hut (unterer Rand von Hut, Helm oder Haar) wird die Hülle schmal und bleibt oben offen, sonst sticht der Schädel an den Ecken durch (die Hüte sind dafür unten zu); None: ganz zu sehen
    rand = [(hut, *(np.interp(hut, [k[0] for k in KOPF], [k[i] for k in KOPF]) for i in (1, 2, 3))), (hut + 0.08, 0.32, 0.32, 0.15)] if hut else []
    g.huelle([k for k in KOPF if not hut or k[0] < hut] + rand, ecke=2, oben=not hut); return schaedel


def from_hex(c, k):
    """Hellere (k > 1) oder dunklere Fassung einer Farbe."""
    return "#%02x%02x%02x" % tuple(int(np.clip(v, 0, 1) * 255) for v in from_oklab(oklab(rgb(c)) * [k, 1, 1]))


WEISS = werk(["#a99a98", "#d8ccc4", "#f2e9dd", "#fdf7ec"], grain=None, edge=0.1, dirt=0.3)
PUPILLE = werk(["#0d0a10", "#17121a", "#221a22"], grain=None, edge=0, dirt=0)
GLANZ = werk(["#ffffff", "#ffffff"], grain=None, glow=1.0)
LID = werk(["#1a0f10", "#2c1a18", "#402820", "#5a3a2c"], grain=None, edge=0.1)
MUND = werk(["#4a1618", "#6b2423", "#8a3a32"], grain=None, edge=0, dirt=0)


def zacken(k, unten, tief=0.05, breit=0.09, seed=0):
    """Ausgefranster unterer Rand für Fell und Haar: alles unterhalb der Zacken fällt weg (mit common)."""
    n = max(3, round(2 * k.halb / breit)); z = np.random.default_rng(seed).random((n, 2))
    def g(s, y):
        q = (s / k.halb + 1) / 2 * n; i = np.floor(q).astype(int) % n; x = np.abs(q - np.floor(q) - 0.35 - 0.3 * z[i, 1]) * 2
        return unten + tief * np.clip(x, 0, 1) * (0.6 + 0.8 * z[i, 0]) - y
    def f(p): s, y = k.rund(p); return g(s, y) * 0.6
    return f


def fell(k, farben=FELL, seed=0, unten=None, tief=0.07, gross=0.16, hoch=0.017, ton=0.9):
    """Zottiges Fell um einen Körper k = rohrform(…, bogen=True). unten = Höhe, auf der es ausfranst. Ergibt (Teil, Werkstoff)."""
    t, w = zotteln(k, auf(k, pelz(k.halb, gross, 0.042, seed)), hoch, farben, ton); return (t if unten is None else common(t, zacken(k, unten, tief, gross * 0.75, seed)), w)


def straehne(l, radien, farben, seed=0, zahl=5):
    """Dicke Haarsträhne entlang einer Linie, darin feine Strähnen in Laufrichtung. Ergibt (Teil, Werkstoff)."""
    l = np.asarray(l, F); r = np.interp(np.linspace(0, 1, len(l)), np.linspace(0, 1, len(radien)), radien).astype(F); t = np.gradient(l[:, :2], axis=0)
    t /= np.sqrt((t * t).sum(1, keepdims=True)); z = np.random.default_rng(seed).random(64)
    def feld(p):
        i = ((p[:, None, :2] - l[None, :, :2]) ** 2).sum(-1).argmin(1); q = p[:, :2] - l[i, :2]
        x = (q[:, 1] * t[i, 0] - q[:, 0] * t[i, 1]) / np.maximum(r[i], 0.006) * zahl / 2 + 0.35 * np.sin(i / len(l) * 6 + seed) + 32
        h = np.abs(np.sin(np.pi * x)) ** 0.7; return h, 0.6 * h + 0.4 * z[np.floor(x).astype(int) % 64]
    return zotteln(tube(l, r), feld, 0.0045, farben, 0.6)


def schnurrbart(f, farbe, breit=0.20, fall=0.085, dick=0.034, y=0.205, z=VORN + 0.010):
    """Schnurrbart aus zwei geschwungenen Hälften. fall: so weit hängen die Enden (negativ = nach oben gezwirbelt)."""
    for s in (1, -1):
        l = curve([(0.012 * s, y + 0.012, z), (breit * 0.32 * s, y + 0.016, z + dick * 0.45), (breit * 0.72 * s, y - 0.010 - fall * 0.40, z + dick * 0.15), (breit * s, y - fall, z - 0.012)], False, 6)
        f["head"].formen([straehne(l, [dick * 0.80, dick * 1.02, dick * 0.92, dick * 0.62, 0.005], HAARFARBEN[farbe], 3 + s)])


def bart(f, farbe, spitze=-0.20, weit=0.27, dick=0.12, seed=0, breit=0.21, **schnurr):
    """Vollbart: vorn ein eigener Körper, an den Wangen anliegend, dazu Schnurrbart und ein Lächeln."""
    g = f["head"]; o = 0.02 - spitze
    r = [(spitze, weit * 0.28, dick * 0.42, 0.05, 0, VORN + 0.005), (spitze + o * 0.35, weit * 0.66, dick * 0.78, 0.07, 0, VORN - 0.005), (0.02, weit * 0.94, dick * 0.95, 0.08, 0, VORN - 0.03), (0.09, weit, dick * 0.80, 0.08, 0, VORN - 0.045)]
    k = rohrform(r + [(0.145, weit * 0.94, dick * 0.55, 0.06, 0, VORN - 0.05)], kappe=0.02, bogen=True, weich=0.05); g.formen([haar(k, farbe, seed, 0.13, 2.8, 0.011)])
    fall = schnurr.get("fall", 0.085); bis = lambda y: float(np.interp(y, [0.205 - fall, 0.195 - fall * 0.4, 0.221], [breit, 0.72 * breit, 0.32 * breit])) + 0.025
    g.huelle(r + [(0.150, max(weit * 0.94, bis(0.150)), dick * 0.68, 0.06, 0, VORN - 0.045), (0.178, bis(0.178), dick * 0.60, 0.04, 0, VORN - 0.036), (0.205, bis(0.205), dick * 0.52, 0.04, 0, VORN - 0.030), (0.245, min(breit * 0.45, bis(0.221)), 0.020, 0.015, 0, VORN)])  # die Hülle reicht bis unter die Nase, damit der Schnurrbart nicht zerschnitten wird, und wird mit ihm schmaler: Sonst steht daneben ein Lappen Haut ab
    K = rohrform(KOPF)
    grenze = lambda p: np.maximum(p[:, 1] - np.interp(p[:, 2], [-0.10, 0.02, 0.20, 0.34, 0.42], [0.44, 0.40, 0.25, 0.165, 0.13]) - 0.010 * np.sin(p[:, 2] * 45), -0.10 - p[:, 2])
    t, w = haar(K, farbe, seed + 1, 0.13, 2.4, 0.006); g.form(common(grow(t, 0.022), lambda p: grenze(p) * 0.6), w); schnurrbart(f, farbe, breit, **schnurr)
    v = VORN - 0.033 + dick * 0.72
    lachen = Flaeche(curve([(-0.088, 0.172), (-0.060, 0.140), (-0.030, 0.122), (0.0, 0.117), (0.030, 0.122), (0.060, 0.140), (0.088, 0.172), (0.0, 0.200)], True, 3) if not FEIND else curve([(-0.080, 0.118), (-0.045, 0.142), (0.0, 0.150), (0.045, 0.142), (0.080, 0.118), (0.045, 0.121), (0.0, 0.126), (-0.045, 0.121)], True, 3))  # der Feind beißt die Zähne zusammen
    mund = lambda p: np.maximum(lachen(p[:, 0], p[:, 1]), np.abs(p[:, 2] - v + 0.030) - 0.030) * 0.8
    g.form(mund, MUND)
    if not FEIND: g.form(common(grow(mund, 0.003), lambda p: 0.156 - p[:, 1] + 1.6 * p[:, 0] ** 2), ZAHN)  # offenes Lachen, oben die Zähne


def fransen(g, unten, z, farbe, seed=0, zahl=5, halb=0.31, lang=(0.07, 0.18), aus=0.0):
    """Einzelne Strähnen am unteren Rand von langem Haar, jede anders lang, breit und schief: Ohne sie endet es wie abgesägt. aus: so weit biegen sich die Spitzen nach hinten über einen dicken Kragen, sonst stecken sie darin."""
    r = np.random.default_rng(seed + 70)
    for i, x in enumerate(np.linspace(-halb, halb, zahl)):
        x, b, l, w = x + r.uniform(-0.03, 0.03), r.uniform(0.070, 0.100), lang[0] + (lang[1] - lang[0]) * r.random(), r.uniform(-0.05, 0.05)
        t = [(unten - l, 0.012, 0.010, 0.006, x + w, z + 0.015 - aus), (unten - 0.35 * l, 0.62 * b, 0.034, 0.020, x + 0.5 * w, z - 0.012 - 0.7 * aus), (unten + 0.13, b, 0.040, 0.025, x, z + 0.012 * (i % 2))]
        k = rohrform(t, kappe=0.02, bogen=True); teil, w = haar(k, farbe, seed + i, 0.10, 2.6, 0.010, 0.68)
        if farbe in ("grau", "weiss"): w = mit(w, glow=0.35, dirt=0.15)  # im Schatten der Mähne standen sie sonst als dunkle Zacken unter dem hellen Haar
        g.huelle(t, ecke=0, oben=False, unten=False, nur=[g.form(teil, w)])


def maehne(f, farbe, seed=0, unten=-0.13, stirn=0.60, schopf=True, scheitel=0.0, oben=0.58, bis=9.0, aus=0.0):
    """Langes wildes Haar: voller Schopf bis zur Stirn und Mähne bis auf die Schultern. bis: darüber liegt ein Tuch, dort kein Haar. Ergibt die glatte Form des Schopfs."""
    g = f["head"]
    h = [(unten, 0.35, 0.16, 0.10, 0, -0.25), (unten + 0.07, 0.42, 0.215, 0.12, 0, -0.238), (0.20, 0.448, 0.245, 0.12, 0, -0.215), (oben - 0.06, 0.445, 0.245, 0.12, 0, -0.210), (oben, 0.425, 0.225, 0.12, 0, -0.210)]
    k = rohrform([(unten - 0.09, *h[0][1:])] + h[1:], kappe=0.03, bogen=True)  # die Form reicht tiefer als die Hülle, deren Rand franst selbst aus
    t, w = haar(k, farbe, seed, 0.20, 2.8, 0.015, 0.68); g.form(t, w); g.huelle(_schlank(_voll(h)), ecke=2, oben=False, grat=True, biegen=saum(13, 0.055, unten, 0.17, seed, -0.24)); fransen(g, unten, -0.405, farbe, seed, aus=aus)
    if not schopf: return
    r = [(stirn, 0.428, 0.428, 0.13), (stirn + 0.08, 0.462, 0.460, 0.16), (0.78, 0.462, 0.458, 0.19), (0.88, 0.405, 0.400, 0.20), (0.94, 0.30, 0.30, 0.18)]
    k = rohrform(r, kappe=0.05, weich=0.05, bogen=True, scheitel=scheitel); t, w = haar(k, farbe, seed + 5, 0.20, 2.6, 0.015, 0.68)
    g.form(common(common(t, zacken(k, k.von + 0.02, 0.09, 0.14, seed + 2)), lambda p: p[:, 1] - bis), w); g.huelle(r, unten=False); return k


def stiefel(f, seite, leder=STIEFELLEDER, oben=-0.42, fellrand=False, schnur=False):
    """Lederstiefel bis zur Höhe oben, mit Stulpe oder Fellrand, auf Wunsch über Kreuz geschnürt. Ergibt die Ringe der Hülle."""
    s = SEITEN[seite]; g = f["leg-" + seite]; unten = [(-1.0, 0.165, 0.215, 0.09, 0, 0.022), (-0.955, 0.180, 0.232, 0.10, 0, 0.026)]
    schaft = [(-0.955, 0.172, 0.222, 0.10, 0, 0.020), (-0.87, 0.176, 0.222, 0.11, 0, 0.014), (-0.79, 0.164, 0.186, 0.09, 0, 0.0), (oben - 0.08, 0.172, 0.184, 0.08, 0, -0.002)]
    g.form(rohrform(unten), mit(leder, labs=leder.labs * [0.62, 1, 1])); k = rohrform(schaft); g.form(uneven(k, auf(k, stauch(k.halb, -0.88, -0.68, 1.6, 5 + s)), 0.008), leder)
    if fellrand:
        rand = [(oben - 0.13, 0.176, 0.188, 0.08, 0, -0.002), (oben - 0.09, 0.197, 0.210, 0.10, 0, -0.002), (oben - 0.02, 0.199, 0.212, 0.10, 0, -0.002), (oben + 0.02, 0.176, 0.188, 0.09, 0, -0.002)]
        r = rohrform(rand, kappe=0.02, bogen=True); g.formen([fell(r, seed=3 + s, unten=oben - 0.14, tief=0.05, gross=0.12, hoch=0.013)])
    else:
        rand = [(oben - 0.12, 0.180, 0.192, 0.08, 0, -0.002), (oben - 0.11, 0.187, 0.199, 0.08, 0, -0.002), (oben, 0.193, 0.205, 0.08, 0, -0.002)]
        g.form(rohrform(rand, kappe=0.01), mit(leder, labs=leder.labs * [1.22, 1, 1]))
    for z in ("vorn", "links", "rechts", "hinten") if schnur else ():
        g.formen([(band(k, l, 0.026, 0.016, z), FADEN) for l in ([(-0.19, -0.79), (0.19, -0.68)], [(0.19, -0.79), (-0.19, -0.68)], [(-0.19, -0.90), (0.19, -0.79)], [(0.19, -0.90), (-0.19, -0.79)])])
    return unten + schaft[:3] + rand


# --- Kleidung und Rüstung ---------------------------------------------------------------------------------------------

def stueck(g, ringe, stoff, muster=None, falte=0.013, kappe=0.010, huelle=True, weich=0.012, **k):
    """Ein Stück Kleidung oder Rüstung: Ringe, dazu ein Muster (halber Umfang -> feld(s, y)) als Relief. Ergibt den Teil."""
    r = rohrform(ringe, kappe=kappe, weich=weich); t = g.form(uneven(r, auf(r, muster(r.halb)), falte) if muster else r, stoff)
    if huelle: g.huelle(ringe, **k)
    return t


def stelle(ort, hoch, vorn=(0, 0, 1)):
    """Lage für ein schräges Stück: seine Achse zeigt nach hoch, seine Vorderseite möglichst nach vorn."""
    y = np.array(hoch, float); y /= np.sqrt(y @ y); z = np.array(vorn, float); z -= y * (z @ y); z /= np.sqrt(z @ z)
    return np.stack([np.cross(y, z), y, z], 1), np.array(ort, float)


def schief(g, ringe, lage, stoff, muster=None, falte=0.010, kappe=0.008, weich=0.012, huelle=True, **k):
    """Wie stueck(), aber in beliebiger Lage (siehe stelle)."""
    m, o = lage[0].astype(F), lage[1].astype(F); r = rohrform(ringe, kappe=kappe, weich=weich); t = uneven(r, auf(r, muster(r.halb)), falte) if muster else r
    if huelle: g.huelle(ringe, lage=lage, **k)
    return g.form(lambda p: t((p - o) @ m), stoff)


def schmaler(g, ort, ab):
    """Stoff unter anderem Stoff: Was am Punkt ort liegt, wird ab der Höhe ab drei Hundertstel schmaler. Sonst scheint es in den Falten darüber durch."""
    for i, a in enumerate(g.teile):
        if a(np.array([ort], F))[0] < 0: g.teile[i] = merken(lambda p: a(p) + 0.03 * np.clip((p[:, 1] - ab) / 0.03, 0, 1)); return


def schoss(f, seite, stoff, unten=-0.42, weit=0.022, zahl=6, seed=0, offen=0.0, falte=0.015, muster=None):
    """Unterer Teil von Kittel, Rock oder Mantel. Er hängt am Bein, oben sitzt er unter dem Saum des Oberkörpers (rock): Hebt sich beim Laufen der Schenkel hindurch, trägt er denselben Stoff. offen: so breit klafft er vorn.
    Oben ist er schmal, rund und ohne gemalten Schatten: In der Kampfhaltung dreht sich der Rumpf gegen die Beine, breite Schenkel standen dann als Keile durch den Rock. Ergibt (Ringe, Teil)."""
    s = SEITEN[seite]; g = f["leg-" + seite]; oben = min(0.179, 0.190 + weit)
    def ring(y):
        t = np.clip((y - unten - 0.05) / (-unten - 0.05), 0, 1); x = 0.190 + weit * (np.clip(-1 - y / 0.30, 0, 1) if weit > 0 else 1); z = x + 0.022 - 0.010 * t + 0.041 * np.interp(y, [min(unten, -0.45), -0.30, -0.12, 0.0], [0.25, 0.72, 1.0, 0.35]); b = float(x + (oben - x) * t)
        return (y, b, float(z * np.interp(y, [-0.30, -0.12, 0.0], [1.0, 0.82, 0.65])), float(np.interp(y, [-0.45, -0.30], [0.08, 0.13])), (b - 0.199) * s)  # innen reichen beide Hälften fast bis zur Mitte, sonst klafft der Rock von hinten
    r = [ring(y) for y in (unten, unten + 0.05, *((-0.30,) if unten < -0.42 else ()), *((-0.12,) if unten < -0.20 else ()), 0.0)]
    k = rohrform(r, kappe=0.008); t = uneven(k, auf(k, muster(k.halb) if muster else falten(k.halb, 0.08, unten - 0.1, zahl, 0.055, 0.03, seed + s, 1.0)), falte)
    if offen:
        keil = Flaeche([(-0.30 * s, 0.08), ((-0.19 + offen * 0.35) * s, 0.08), ((-0.19 + offen) * s, unten - 0.1), (-0.30 * s, unten - 0.1)])
        t = cut(t, lambda p: np.maximum(keil(p[:, 0], p[:, 1]), -p[:, 2]))
    schmaler(g, (0, -0.1, 0), unten + 0.03); return r, g.form(t, stoff)


def streifen(g, x, z, oben, lang, breit, stoff, kipp=0.0, vor=0.055, ende=None, seed=0, hinten=1):
    """Ein Streifen Stoff, der am Rumpf hängt und vor den Beinen herunterfällt: Ende der Schärpe, Waffenrock. Unten schräg abgeschnitten, ende = Borte. vor: so weit steht er unten ab, hinten = -1: auf dem Rücken."""
    y0 = oben - lang; r = [(y0, breit * 1.06, 0.012, 0.006, x + kipp * lang, (z + vor) * hinten), (y0 + 0.30 * lang, breit * 1.03, 0.014, 0.007, x + kipp * lang * 0.7, (z + vor * 0.80) * hinten), (oben, breit * 0.86, 0.013, 0.006, x, z * hinten)]
    schraeg = lambda p: p + np.stack([0 * p[..., 0], 0.30 * (p[..., 0] - x - kipp * lang) * np.sign(kipp or 1) * np.clip(1 - (p[..., 1] - y0) / (0.5 * lang), 0, 1), 0 * p[..., 0]], -1).astype(p.dtype)
    k = rohrform([(y0 - 0.06, *r[0][1:])] + r); t = g.form(uneven(k, auf(k, falten(k.halb, oben, y0 - 0.08, max(5, round(breit * 60)), 0.028, 0.03, seed, 0.95)), 0.011), stoff); eigen = [t]
    if ende:  # die Borte folgt dem schrägen Schnitt
        rand = lambda p: np.abs(p[:, 1] - y0 - 0.034 - 0.30 * (p[:, 0] - x - kipp * lang) * np.sign(kipp or 1)) - 0.021; eigen.append(g.form(lambda p: np.maximum(t(p) - 0.006, rand(p)), ende))
    g.huelle(r, ecke=0, biegen=schraeg, oben=False, nur=eigen); return t


def schaerpe(f, stoff=VOLK, x=-0.20, seed=6, ende=None, lang=0.50, vor=0.0):
    """Breite Stoffbinde um den Bauch mit Knoten und zwei herabhängenden Enden. Ergibt die Ringe der Hülle (kommen in die des Oberkörpers)."""
    g = f["torso"]; r = [(0.335, 0.402, 0.290, 0.08), (0.36, 0.420, 0.308, 0.09), (0.50, 0.416, 0.304, 0.09), (0.525, 0.398, 0.286, 0.08)]
    def m(h): a, b = stauch(h, 0.32, 0.54, 3.4, seed), falten(h, 0.33, 0.55, 15, 0.05, 0.12, seed, 0.9); return lambda s, y: 0.7 * a(s, y) + 0.3 * b(s, y)
    stueck(g, r, stoff, m, 0.014, huelle=False)
    stueck(g, [(0.36, 0.045, 0.028, 0.025, x, 0.312), (0.40, 0.070, 0.042, 0.035, x, 0.316), (0.47, 0.070, 0.042, 0.035, x, 0.316), (0.51, 0.045, 0.028, 0.025, x, 0.312)], stoff, lambda h: falten(h, 0.34, 0.54, 6, 0.02, 0.03, 2, 0.95), 0.008, 0.015)
    a = np.sign(x); streifen(g, x + 0.035 * a, 0.322, 0.43, lang * 0.74, 0.066, stoff, 0.16 * a, 0.048 + vor, ende, seed + 1); streifen(g, x - 0.010 * a, 0.336, 0.43, lang, 0.078, stoff, -0.05 * a, 0.052 + vor, ende, seed + 2); return r


def armbinde(f, seite, stoff=VOLK, y=-0.36, dick=0.018):
    """Binde um den Oberarm, für Figuren, deren Kleidung sonst keine Volksfarbe zeigt."""
    m = 0.205 * SEITEN[seite]
    stueck(f["arm-" + seite], [(y, 0.176 + dick, 0.184 + dick, 0.08, m), (y + 0.02, 0.184 + dick, 0.192 + dick, 0.09, m), (y + 0.13, 0.186 + dick, 0.194 + dick, 0.09, m), (y + 0.15, 0.178 + dick, 0.186 + dick, 0.08, m)], stoff, lambda h: stauch(h, y - 0.02, y + 0.17, 2.4, 5), 0.010)


def schulterplatte(f, seite, stoff=BLECH, rand=GOLDEN, gross=1.0):
    """Gewölbte Platte auf der Schulter, darunter zwei schmale Schienen, mit genieteter Borte."""
    s = SEITEN[seite]; m = 0.205 * s; g = f["arm-" + seite]; b = 0.205 * gross
    r = [(-0.30, b, b + 0.010, 0.09, m + 0.010 * s), (-0.29, b + 0.012, b + 0.022, 0.10, m + 0.010 * s), (-0.21, b + 0.004, b + 0.014, 0.10, m + 0.010 * s), (-0.20, b + 0.030, b + 0.040, 0.11, m + 0.018 * s), (-0.12, b + 0.038, b + 0.048, 0.12, m + 0.020 * s), (0.02, b + 0.032, b + 0.042, 0.13, m + 0.016 * s), (0.11, b - 0.030, b - 0.020, 0.13, m + 0.006 * s), (0.155, 0.09 * gross, 0.10 * gross, 0.09, m)]
    p = stueck(g, r, stoff, kappe=0.02); g.form(strap(p, (m, -0.165, 0), (0, 1, 0), 0.045, 0.012, 0.006), rand)
    for w in np.radians((0, 60, 120, 180, 240, 300)):
        d = np.array([np.sin(w), 0, np.cos(w)]); q = np.array([m + 0.018 * s, -0.165, 0]) + d * (b + 0.055) * min(1 / max(abs(d[0]), 1e-6), 1 / max(abs(d[2]), 1e-6)) * 0.99
        g.form(niete(q, d, 0.017), rand)
    return p


def helm(f, stoff=BLECH, rand=None, nase=False, unten=0.555, spangen=None):
    """Runder Helm mit genietetem Reif und zwei Bügeln über den Scheitel. nase: Nasenschutz, spangen: anderer Werkstoff der Bügel. Ergibt den Teil."""
    g = f["head"]
    r = [(unten, 0.426, 0.426, 0.14), (unten + 0.012, 0.442, 0.442, 0.15), (unten + 0.10, 0.442, 0.442, 0.16), (unten + 0.11, 0.430, 0.430, 0.16), (0.78, 0.420, 0.420, 0.21), (0.90, 0.330, 0.330, 0.23), (0.975, 0.190, 0.190, 0.17), (1.0, 0.075, 0.075, 0.07)]
    k = rohrform([(unten, 0.428, 0.428, 0.14), (unten + 0.13, 0.430, 0.430, 0.16)] + r[4:], kappe=0.03, weich=0.045)
    buegel = lambda p: stufe(0.036 - np.minimum(np.abs(p[:, 0]), np.abs(p[:, 2])), 0.0, 0.012)
    t = g.form(lambda p: k(p) - 0.013 * buegel(p), mit(stoff, second=spangen.labs, where=buegel) if spangen else stoff); g.huelle(r, ecke=2)
    g.form(strap(k, (0, unten + 0.055, 0), (0, 1, 0), 0.100, 0.018, 0.007), rand or stoff)
    for w in np.radians(np.arange(0, 360, 45) + 22.5):
        d = np.array([np.sin(w), 0, np.cos(w)])
        g.form(niete(d * 0.450 / max(abs(d[0]), abs(d[2])) * (0.93 if abs(abs(d[0]) - abs(d[2])) < 0.4 else 1) + [0, unten + 0.055, 0], d, 0.017), rand or stoff)
    if nase:
        stueck(g, [(0.235, 0.040, 0.016, 0.012, 0, 0.478), (0.26, 0.050, 0.020, 0.014, 0, 0.480), (0.44, 0.034, 0.018, 0.012, 0, 0.466), (unten + 0.05, 0.040, 0.020, 0.012, 0, 0.452)], rand or stoff, oben=False)
        g.huellen[-1].nur = g.teile[-1:]  # sonst liegt er noch einmal gemalt auf dem Gesicht
    return t


def koecher(f, koerper, leder=GURT, federn=(FEDER, GOLDBORTE), x=0.10, kipp=-0.35):
    """Köcher schräg auf dem Rücken, oben schauen befiederte Pfeile heraus."""
    g = f["torso"]; m, o = l = stelle((x, 0.68, -0.425), (-np.sin(kipp), np.cos(kipp), 0), (0, 0, 1))
    r = [(-0.40, 0.085, 0.070, 0.06), (-0.38, 0.100, 0.085, 0.07), (0.28, 0.128, 0.105, 0.08), (0.32, 0.138, 0.114, 0.08), (0.36, 0.130, 0.106, 0.08)]
    schief(g, r, l, leder); lokal = lambda t: lambda p: t(((p - o) @ m).astype(F)); k = rohrform(r)
    g.form(lokal(union(strap(k, (0, 0.325, 0), (0, 1, 0), 0.075, 0.012, 0.006), strap(k, (0, -0.335, 0), (0, 1, 0), 0.070, 0.012, 0.006))), SCHUERZE)
    g.form(lokal(common(grow(k, -0.018), lambda p: 0.30 - p[:, 1])), DUNKEL)
    for i, (a, b, h, w) in enumerate(((-0.060, 0.030, 0.62, 25), (0.062, 0.030, 0.58, -30), (0.005, -0.020, 0.62, 12))):  # Schaft und Federn
        unten = o + m @ np.array([a, 0.32, b]); q = m @ np.array([np.cos(np.radians(w)), 0, np.sin(np.radians(w))])
        schief(g, [(0.0, 0.014, 0.014, 0.010), (h - 0.55, 0.014, 0.014, 0.010), (h - 0.53, 0.050, 0.014, 0.006), (h - 0.38, 0.066, 0.014, 0.006), (h - 0.32, 0.050, 0.012, 0.005)], stelle(unten, m[:, 1], np.cross(q, m[:, 1])), federn[i % 2], lambda hh: (lambda s, y: np.abs(((y * 40 + np.abs(s) * 14) % 1) * 2 - 1)), 0.004, ecke=0, unten=False)
    for v, k in (("vorn", 1), ("hinten", -1)): g.formen(riemenband(koerper, [(0.36 * k, 1.12), (0.0, 0.76), (-0.40 * k, 0.42)], 0.075, leder, 0.030, v))


def kapuze(f, stoff=VOLK, seed=0):
    """Kapuze über dem Kopf, vorn weich umgeschlagen und über der Stirn spitz. Hinten biegt sich der ganze Stoff nach unten und läuft in einen Zipfel aus, der spitz im Nacken hängt: ein Stück ohne Ansatz. Eine Naht läuft von der Stirn bis in die Spitze, der Saum ist dunkler. Das Gesicht bleibt frei.
    Von hinten sieht man sie im Kampf am häufigsten: Als glatte Kugel mit dünnem Zipfel darauf sah sie aus wie ein Kürbis. Darum laufen große Falten auf die Spitze zu, und sie ist feiner gemalt als der Rest."""
    g = f["head"]; l = stelle((0, 0, 0), (0, 0, 1), (0, 1, 0)); m = l[0]; hinten, mitte, bogen = -0.45, 0.42, 0.22  # hinter -0,45 biegt sich die Hülle um einen Bogen von 0,22 nach unten
    aussen = [(-1.066, 0.012, 0.012, 0.01, 0, 0.415), (-0.926, 0.090, 0.078, 0.07, 0, 0.420), (-0.796, 0.165, 0.135, 0.12, 0, 0.420), (-0.719, 0.235, 0.190, 0.16, 0, 0.436), (-0.642, 0.315, 0.245, 0.18, 0, 0.470), (-0.573, 0.385, 0.297, 0.20, 0, 0.508), (-0.504, 0.435, 0.335, 0.20, 0, 0.540),
        (-0.45, 0.455, 0.492, 0.20, 0, 0.402), (-0.10, 0.460, 0.500, 0.21, 0, 0.410), (0.33, 0.460, 0.492, 0.21, 0, 0.420)]
    lippe = [(0.38, 0.474, 0.506, 0.22, 0, 0.420), (0.425, 0.468, 0.500, 0.21, 0, 0.420), (0.450, 0.436, 0.466, 0.19, 0, 0.420)]
    innen = [(0.430, 0.398, 0.420, 0.17, 0, 0.415), (0.22, 0.376, 0.300, 0.14, 0, 0.345)]  # innen bis in den Kopf hinein, sonst sieht man neben der Wange ins Freie
    def spitz(p, k=1):
        u = np.clip((p[..., 2] - 0.45) / 0.42, 0, 1); v = np.clip((p[..., 1] + 0.35) / 0.75, 0, 1)
        return p + (k * np.stack([0 * u, 0.075 * u * v * v, (0.06 + 0.09 * v) * u * (np.clip(1 - np.abs(p[..., 0]) / 0.42, 0, 1) - 0.25)], -1)).astype(p.dtype)
    def krumm(p):
        x, t, h = p[..., 0], p[..., 1], p[..., 2]; a = np.maximum(hinten - t, 0); w = np.minimum(a / bogen, np.pi / 2); r = bogen + h - mitte
        return np.stack([x, np.where(a > 0, hinten - r * np.sin(w), t), np.where(a > 0, mitte - bogen + r * np.cos(w) - np.maximum(a - bogen * np.pi / 2, 0), h)], -1)
    def gerade(p):
        x, t, h = p[..., 0], p[..., 1], p[..., 2]; a, y = hinten - t, h - mitte + bogen; oben = y > 0; w = np.where(oben, np.arctan2(np.maximum(a, 0), np.maximum(y, 1e-6)), np.pi / 2)
        return np.stack([x, np.where(a > 0, hinten - bogen * w - np.where(oben, 0, -y), t), np.where(a > 0, mitte - bogen + np.where(oben, np.sqrt(a * a + y * y), a), h)], -1).astype(p.dtype)
    lok = merken(lambda p: spitz(gerade((p @ m).astype(F)), -1)); T = np.array([r[0] for r in aussen]); breite, kern = (lambda t, i=i: np.interp(t, T, [r[i] for r in aussen]).astype(F) for i in (1, 5))
    oben = np.array([r[5] + r[2] for r in aussen]); weite = np.where(T < hinten - 1e-6, np.where(T < hinten - bogen * 1.571, 1.0, (bogen + oben - mitte) / bogen), 1.0); laenge = np.concatenate([[0], np.cumsum(np.diff(T) * (weite[1:] + weite[:-1]) / 2)])  # Länge außen am Bogen, sonst würden die Stiche dort lang
    k = rohrform(aussen[7:] + lippe, kappe=0.02, weich=0.04); zipfel = rohrform(aussen[:7] + [(-0.45, 0.452, 0.345, 0.20, 0, 0.547), (-0.20, 0.455, 0.350, 0.20, 0, 0.552)], kappe=0.005, weich=0.04)  # getrennt: in einem Stück spränge die Unterkante, und das Bild hielte die Stelle für eine Ritze
    loch = rohrform([(-0.1, 0.372, 0.385, 0.15, 0, 0.415), (0.36, 0.372, 0.385, 0.15, 0, 0.415), (0.46, 0.43, 0.46, 0.18, 0, 0.420), (0.56, 0.47, 0.50, 0.20, 0, 0.420)])
    b = stauch(k.halb, 0.30, 0.47, 1.1, seed); glatt = cut(union(grow(zipfel, 0.0104), uneven(k, auf(k, lambda s, y: np.where(y > 0.34, 0.45 * b(s, y) + 0.30, 0.52)), 0.020)), loch); welle = lambda u, w: 0.55 * np.exp(-((u - 1.7 * w) / (1.5 * w)) ** 2) - np.exp(-(u / w) ** 2)  # Rille mit Wulst daneben
    seiten = {1: [[(0.28, 0.80), (-0.20, 0.72), (-0.55, 0.62), (-0.80, 0.46)], [(0.10, 0.36), (-0.25, 0.42), (-0.58, 0.46), (-0.86, 0.42)], [(0.06, 0.06), (-0.12, 0.10), (-0.28, 0.17), (-0.42, 0.27)]], -1: [[(0.22, 0.74), (-0.25, 0.68), (-0.56, 0.60), (-0.82, 0.45)], [(0.16, 0.26), (-0.20, 0.33), (-0.50, 0.42), (-0.80, 0.42)], [(-0.02, 0.02), (-0.18, 0.07), (-0.30, 0.13), (-0.42, 0.22)]]}
    def wurf(q):
        x, t, h = q[:, 0], q[:, 1], q[:, 2]; out = np.zeros(len(q), F); auf_ = stufe(h - kern(t), -0.02, 0.08)
        for s, linien in seiten.items():
            for z in linien: a, y = np.array(z[::-1]).T; out += welle(h - np.interp(t, a, y), 0.030) * stufe(t, a[0] - 0.04, a[0] + 0.10) * (1 - stufe(t, a[-1] - 0.16, a[-1])) * (x * s > 0) * (1 - 0.8 * auf_ * (t < -0.55))
        for o, w in ((-0.560, 0.017), (-0.665, 0.020), (-0.800, 0.022)): out += welle(t + 0.085 * np.clip(np.abs(x) / breite(t), 0, 1) ** 2 - o, w) * auf_ * 0.75
        return out
    bahn = lambda q: np.where(q[:, 2] > kern(q[:, 1]), np.abs(q[:, 0]), 9.0); eng = lambda q: np.clip(breite(q[:, 1]) / 0.12, 0.25, 1)
    tuch = g.form(lambda p: (lambda q: (glatt(q) - 0.030 * wurf(q) + 0.016 * np.exp(-(bahn(q) / 0.013) ** 2)) * 0.75)(lok(p)), stoff)
    rand = g.form(lambda p: np.maximum(tuch(p) - 0.010, (lambda q: np.maximum(q[:, 2] + 0.010, q[:, 1] - 0.30) * 0.8)(lok(p))), mit(stoff, labs=stoff.labs * [0.68, 1, 1]))
    faden = g.form(lambda p: (lambda q: np.maximum(np.maximum(tuch(p) - 0.005, np.abs(bahn(q) - 0.036 * eng(q)) - 0.0065), np.maximum(np.abs(((np.interp(q[:, 1], np.append(T, 1.0), np.append(laenge, laenge[-1] + 0.67)) - q[:, 2] * (q[:, 1] > 0)) / 0.062) % 1 - 0.5) * 0.062 - 0.019, q[:, 1] - 0.33)) * 0.8)(lok(p)), FADEN)
    g.huelle(aussen + lippe + innen, lage=l, oben=False, biegen=lambda p: krumm(spitz(p)), grat=True, nur=[tuch, rand, faden], dichte=1.5)


def umhang(f, stoff=VOLK, unten=0.80, zipfel=True, seed=0, rand=None):
    """Kurzer Schulterkragen zur Kapuze, am Rand gezackt; auf den Armen geht er weiter."""
    g = f["torso"]
    r = [(unten, 0.424, 0.335, 0.11, 0, 0.004), (unten + 0.03, 0.434, 0.346, 0.12, 0, 0.006), (1.05, 0.436, 0.372, 0.15, 0, 0.016), (1.19, 0.424, 0.392, 0.16, 0, 0.018), (1.245, 0.39, 0.37, 0.15, 0, 0.012)]
    def m(h): return falten(h, 1.26, unten - 0.05, 15, 0.055, 0.06, seed, 1.0)
    k = rohrform(r, kappe=0.02); t = uneven(k, auf(k, m(k.halb)), 0.016); g.form(common(t, zacken(k, unten, 0.07, 0.14, seed)) if zipfel else t, stoff); g.huelle(r)
    schulterstoff(f, stoff, zipfel, seed, rand)


def schulterstoff(f, stoff=VOLK, zipfel=False, seed=0, rand=None):
    """Kurze weite Ärmel über anders gefärbten Armen, damit die Farbe auch von oben zu sehen ist. Sie drehen sich mit dem Arm: Am Rumpf fest stieß er bei jedem Schritt in Fetzen durch sie hindurch.
    Schwingt der Arm, sieht man ihre Stirnfläche: Falten laufen auf eine Naht quer über die Schulter zu, sonst hinge da eine glatte Kugel. zipfel: gezackt, rand: mit Borte."""
    for seite, s in SEITEN.items():
        m = 0.205 * s; g = f["arm-" + seite]; r = [(-0.24, 0.206, 0.210, 0.08, m + 0.008 * s), (-0.21, 0.213, 0.217, 0.09, m + 0.010 * s), (0.0, 0.206, 0.208, 0.09, m + 0.008 * s), (0.060, 0.190, 0.192, 0.08, m + 0.005 * s), (0.098, 0.162, 0.164, 0.07, m + 0.002 * s), (0.118, 0.128, 0.130, 0.05, m)]
        k = rohrform(r, kappe=0.02); t = uneven(k, auf(k, falten(k.halb, 0.16, -0.30, 9, 0.050, 0.05, seed + 3 + s, 1.0)), 0.016); t = rille(rille(t, [[(m - 0.25, 0.012), (m + 0.25, 0.012)]], "oben", 0.020, 0.013), [[(m - 0.25, -0.022), (m + 0.25, -0.022)]], "oben", 0.026, -0.008)  # quer über die Schulter eine Naht mit Wulst
        schmaler(g, (m, -0.05, 0), -0.17)
        g.form(common(t, zacken(k, -0.24, 0.06, 0.13, seed + 5)) if zipfel else t, stoff); g.huelle(r)
        if rand: g.form(strap(k, (m, -0.205, 0), (0, 1, 0), 0.040, 0.018, 0.006), rand)


def schulterkappe(f, seite, stoff, aermel, wurf, falte, klappe=None, mehr=0.0):
    """Stoff über dem Armansatz, aus demselben Stoff wie der Ärmel. Er sitzt am Rumpf, der Arm dreht sich darin: Am Arm fest hing dessen Ende, sobald er sich hob, von hinten als glatte Kugel neben der Schulter. Andere Farbe als der Ärmel: schulterstoff.
    aermel, wurf, falte: Körper, Muster und Tiefe der Falten des Ärmels. Dieselben Falten laufen durch, der Rand liegt fast an und hat keine Naht: Mit eigenen Falten und einem Saum saß die Kappe wie ein Flaschendeckel darauf. mehr: so viel weiter, klappe: Stoff einer Schulterklappe."""
    s = SEITEN[seite]; g = f["torso"]; vorher = len(g.teile); x, y, z = 0.605 * s, 1.10, -0.10; o = 0.8 * mehr
    r = [(y - 0.11, 0.185 + mehr, 0.194 + mehr, 0.09, x, z), (y - 0.055, 0.194 + mehr, 0.205 + mehr, 0.10, x + 0.003 * s, z), (y, 0.195 + mehr, 0.206 + mehr, 0.11, x + 0.004 * s, z), (y + 0.072, 0.178 + o, 0.189 + o, 0.12, x + 0.002 * s, z), (y + 0.126 + o, 0.112 + o, 0.122 + o, 0.09, x, z)]
    k = rohrform([(y - 0.15, *r[2][1:])] + r[2:], kappe=0.03, weich=0.045); weit = aermel.halb / k.halb; t = g.form(uneven(k, auf(k, lambda a, b: wurf(a * weit, b - y)), falte), stoff)  # gemalt wird ein gerades Rohr, das tiefer reicht als die Hülle: Zum Rand hin schräg oder dort zu Ende, malt es einen dunklen Ring
    if klappe: g.form(common(auflage(k, rechteck(x, 0.02 - z, 0.066, 0.17, 0.02), 0.024, "oben"), lambda p: y - p[:, 1]), klappe); g.form(niete((x, y + 0.140, z + 0.100), (0, 1, 0), 0.022), GOLDEN)
    g.huelle(r, nur=g.teile[vorher:], allein=True); return t


def knoepfe(g, orte, stoff=GOLDEN, radius=0.020):
    """Knöpfe auf der Vorderseite, orte = (x, y, z)."""
    g.form(union(*[niete(o, radius=radius, seed=i) for i, o in enumerate(orte)]), stoff)


def abzeichen(teil, x, y, gross, zacken_=8, innen=0.55, dick=0.010):
    """Stern oder Sonne auf der Brust als Auflage."""
    w = np.arange(zacken_ * 2) * np.pi / zacken_; k = np.where(np.arange(zacken_ * 2) % 2, innen, 1.0) * gross
    return auflage(teil, Flaeche(np.stack([x + np.sin(w) * k, y + np.cos(w) * k], 1)), dick)


# --- Einheiten --------------------------------------------------------------------------------------------------------

def neu(): return {n: Glied(o) for n, o in GELENKE.items()}


class Attrappe(dict):
    """Für einen Baustein, dessen Form man nur weiterbearbeiten will: Was er hier ablegt, wird nicht gemalt."""
    def __missing__(self, name): self[name] = Glied((0, 0, 0)); return self[name]


def gatherer():
    """Sammler: Leinenhemd mit aufgekrempelten Ärmeln, große Lederschürze mit Tasche, weiche Mütze und Halstuch in der Volksfarbe."""
    f = neu()
    for seite, s in SEITEN.items():
        schuh = schuh_weich(f, seite); ringe, k = bein(f, seite, WOLLE, seed=4); g = f["leg-" + seite]
        g.form(auflage(k, rechteck(-0.075 * s, -0.10, 0.12, 0.32, 0.03), 0.024), SCHUERZE)  # im Stehen verdeckt: Hebt sich beim Laufen der Schenkel durch die Schürze, trägt er denselben Stoff
        bein_huelle(f, seite, schuh, ringe[1:2], [(-0.47, 0.172, 0.182, 0.06), (-0.465, 0.176, 0.195, 0.05, 0.004 * s, 0.012), (0.0, 0.184, 0.205, 0.05, 0, 0.010)])
        if seite == "left":
            ecken = [(-0.10, -0.585), (0.09, -0.575), (0.10, -0.475), (-0.08, -0.48)]; g.form(auflage(k, Flaeche(ecken), 0.012), WOLLE_GRAU)
            g.form(naht(grow(k, 0.012), [np.array(ecken + ecken[:1]) * 0.80 + [0.0, -0.106]], dick=0.005), FADEN)
        a = arm(f, seite, LEIN, seed=2); f["arm-" + seite].huelle(a)
    # Oberkörper: Hemd, Schürze mit Trägern, Gürtel, Tasche
    g = f["torso"]; ringe, hemd = rumpf(f, LEIN, seed=3)
    form = [(-0.20, 1.03), (0.20, 1.03), (0.235, 0.88), (0.30, 0.66), (0.33, 0.44), (0.333, 0.32), (-0.333, 0.32), (-0.33, 0.44), (-0.30, 0.66), (-0.235, 0.88)]
    latz = auflage(hemd, Flaeche(form), 0.024); g.form(latz, SCHUERZE)
    g.form(naht(grow(hemd, 0.024), [[(0.305, 0.44), (0.275, 0.66), (0.21, 0.88), (0.175, 1.005), (-0.175, 1.005), (-0.21, 0.88), (-0.275, 0.66), (-0.305, 0.44)]], "vorn"), FADEN)
    traeger(g, hemd, SCHUERZE); schuerze(g, SCHUERZE, -0.170, 0.334, seed=6)
    tasche = grow(hemd, 0.024)
    g.form(auflage(tasche, Flaeche(curve([(-0.15, 0.80), (0.15, 0.80), (0.16, 0.62), (0.11, 0.56), (-0.11, 0.56), (-0.16, 0.62)], steps=3)), 0.024), mit(SCHUERZE, labs=SCHUERZE.labs * [0.93, 1, 1]))
    g.form(auflage(tasche, rechteck(0, 0.785, 0.165, 0.030, 0.012), 0.034), SCHUERZE)
    g.form(naht(grow(tasche, 0.024), [[(-0.135, 0.75), (-0.14, 0.63), (-0.10, 0.582), (0.10, 0.582), (0.14, 0.63), (0.135, 0.75)]], "vorn"), FADEN)
    g.form(rod((0.07, 0.72, 0.325), (0.085, 0.90, 0.335), 0.022, 0.026), HOLZ); g.form(ball((0.086, 0.905, 0.335), 0.031), HOLZ)
    g.formen(gurt(hemd, 0.43, vorn=0.296))
    rock(g, (0.385, 0.392, 0.288, 0.08), (0.385, 0.408, 0.304, 0.09), (0.475, 0.404, 0.300, 0.09), (0.475, 0.384, 0.282, 0.08), *ringe[4:], seed=1)
    beutel(g, (0.33, 0.336, 0.16), GURT); halstuch(f)
    # Kopf: Mütze, kurzes braunes Haar
    gesicht(f, "hell", "#7a4e28", "braun", sommer=True, brauenlage=-0.5); frisur_kurz(f, "braun"); muetze(f); return f


def beutel(g, ort, leder=GURT, k=1.0):
    """Gürteltasche mit Klappe und Knopf, sitzt außen an der Hüfte."""
    x, y, z = ort; a = 1 if x > 0 else -1  # nach außen
    r = [(y - 0.13 * k, 0.050 * k, 0.085 * k, 0.03, x + 0.10 * a, z), (y - 0.10 * k, 0.064 * k, 0.108 * k, 0.04, x + 0.105 * a, z), (y + 0.05 * k, 0.060 * k, 0.102 * k, 0.04, x + 0.10 * a, z), (y + 0.095 * k, 0.045 * k, 0.085 * k, 0.03, x + 0.095 * a, z)]
    b = rohrform(r); s = "links" if x > 0 else "rechts"; v = -z if x > 0 else z; g.form(uneven(b, auf(b, stauch(b.halb, y - 0.14, y + 0.06, 2, 3)), 0.006), leder)
    klappe = Flaeche(curve([(v - 0.115 * k, y + 0.12 * k), (v + 0.115 * k, y + 0.12 * k), (v + 0.105 * k, y + 0.01), (v, y - 0.045 * k), (v - 0.105 * k, y + 0.01)], steps=4))
    g.form(auflage(b, klappe, 0.016, s), mit(leder, labs=leder.labs * [1.12, 1, 1]))
    g.form(niete((x + (0.117 + 0.064 * k) * a, y - 0.012, z), (a, 0, 0), 0.020), GOLDEN); g.huelle(r)


def halstuch(f, stoff=VOLK, seed=0, knoten=True):
    """Dickes Halstuch in der Volksfarbe: von vorn, von der Seite und aus der Karte zu sehen."""
    g = f["torso"]
    r = [(1.015, 0.398, 0.300, 0.12, 0, 0.012), (1.05, 0.424, 0.350, 0.14, 0, 0.026), (1.13, 0.446, 0.408, 0.16, 0, 0.032), (1.21, 0.444, 0.420, 0.17, 0, 0.030), (1.255, 0.415, 0.402, 0.16, 0, 0.022)]
    k = rohrform(r); a, b = stauch(k.halb, 1.0, 1.28, 2.6, seed + 2), falten(k.halb, 1.27, 1.0, 13, 0.05, 0.10, seed + 4, 0.8)
    tuch = uneven(k, auf(k, lambda s, y: 0.55 * a(s, y) + 0.45 * b(s, y)), 0.017); g.form(tuch, stoff); g.huelle(r, unten=True, oben=True)
    if knoten:
        vorher = len(g.teile)
        kn = [(0.90, 0.030, 0.012, 0.01, 0.0, 0.345), (0.93, 0.062, 0.024, 0.02, 0.0, 0.352), (1.02, 0.060, 0.036, 0.03, 0, 0.385), (1.09, 0.042, 0.040, 0.03, 0, 0.425)]
        q = rohrform(kn); g.form(uneven(q, auf(q, falten(q.halb, 1.06, 0.88, 7, 0.018, 0.02, seed + 5, 0.9)), 0.008), stoff)
        g.form(ball((0, 1.105, 0.435), (0.052, 0.045, 0.036)), stoff); g.huelle(kn, unten=True)
        g.huelle([(1.06, 0.034, 0.022, 0.02, 0, 0.44), (1.085, 0.052, 0.036, 0.03, 0, 0.44), (1.125, 0.052, 0.036, 0.03, 0, 0.44), (1.15, 0.032, 0.020, 0.02, 0, 0.44)])
        for h in g.huellen[-2:]: h.nur = g.teile[vorher:]  # sonst steht die Quaste ein zweites Mal auf der Schürze dahinter


def frisur_kurz(f, farbe="braun", stirn=0.60, nacken=0.06, kotelett=0.26, dick=0.026, seed=0, bis=0.60, glatt=False, ohr=0.0):
    """Kurzes Haar an Schläfen und Hinterkopf, liegt an. glatt: gekämmt statt in Büscheln."""
    g = f["head"]; k = rohrform(KOPF, mehr=dick, bogen=True)
    def gebiet(p):  # Haaransatz: Stirn frei, vor dem Ohr Koteletten, hinten bis in den Nacken
        z, y = p[:, 2], p[:, 1]
        grenze = np.interp(z, np.array([-0.45, -0.12, -0.06, 0.06, 0.10, 0.20, 0.30, 0.42]) + ohr * np.array([0, 1, 1, 1, 1, 0.8, 0.5, 0]), [nacken, nacken + 0.03, 0.50, 0.50, kotelett, kotelett + 0.03, stirn - 0.05, stirn]) + 0.012 * np.sin(p[:, 0] * 41 + z * 37)
        return np.maximum((grenze - y) * 0.6, y - bis)
    t, w = zotteln(k, auf(k, gekaemmt(k.halb, seed=seed)), 0.010, HAARFARBEN[farbe], 0.70) if glatt else haar(k, farbe, seed, 0.15, 2.4, 0.009)
    g.form(common(t, gebiet), w)


def muetze(f, stoff=VOLK, seed=0):
    """Weiche Mütze mit gerolltem Rand, der Beutel hängt nach hinten."""
    g = f["head"]; rand = [(0.565, 0.412, 0.412, 0.14), (0.59, 0.446, 0.446, 0.16), (0.655, 0.455, 0.455, 0.17), (0.705, 0.432, 0.432, 0.16)]
    oben = [(0.705, 0.416, 0.416, 0.16), (0.79, 0.428, 0.428, 0.19, 0.015, -0.02), (0.89, 0.385, 0.375, 0.20, 0.045, -0.055), (0.96, 0.285, 0.270, 0.18, 0.085, -0.095)]
    a, b = rohrform(rand, kappe=0.02), rohrform([(0.60, *oben[0][1:])] + oben, kappe=0.05)
    c, d = stauch(a.halb, 0.54, 0.73, 1.8, seed), falten(a.halb, 0.73, 0.54, 18, 0.03, 0.08, seed, 0.9)
    g.form(uneven(b, auf(b, falten(b.halb, 0.70, 1.0, 15, 0.055, 0.10, seed + 3, 0.8)), 0.016), stoff)
    g.form(uneven(a, auf(a, lambda s, y: 0.7 * c(s, y) + 0.3 * d(s, y)), 0.013), mit(stoff, labs=stoff.labs * [0.90, 1, 1])); g.huelle(rand + oben)


def scheiteltuch(g, t, ab, seed=0, saum_=True, frei=0.0, quer=False):
    """Tuch in der Volksfarbe über dem Scheitel, ab dieser Höhe auf dem Teil t: In der Karte sieht man von einem Soldaten vor allem den Kopf von oben, und dort war sonst nur Haar, Leder oder Eisen. Mindestens die Hälfte davon soll Volksfarbe sein.
    Am Saum gerafft, die Falten laufen zum Scheitel. frei: so breit bleiben Bügel über Kreuz unbedeckt, dazwischen wölbt sich das Tuch. quer: gelegte Falten, die von einem Grat in der Mitte zu beiden Seiten hinunterlaufen."""
    rund_ = rohrform([(ab - 0.08, 0.42, 0.42, 0.24), (1.08, 0.42, 0.42, 0.24)]); gerafft = auf(rund_, falten(rund_.halb, ab - 0.02, 1.03, 15, 0.055, 0.06, seed, 0.55))
    def gelegt(p): u = p[:, 2] / 0.088 + 0.32 * np.sin(8 * p[:, 2] + seed) + np.where(p[:, 0] > 0, 0.55, 0) + 0.9 * np.abs(p[:, 0]); return (u - np.floor(u)) ** 1.5  # jede Falte liegt auf der nächsten, keine ist gleich breit
    quadrat_ = lambda p: np.minimum(np.abs(p[:, 0]), np.abs(p[:, 2])) - frei; tuch = uneven(grow(t, 0.042 if frei else 0.024), gelegt if quer else gerafft, 0.014 if quer else 0.019)  # die Falten graben sich ein: weniger Abstand, und der Stahl schaut in Flecken heraus
    wolbt = (lambda p: tuch(p) + 0.018 * (1 - np.sqrt(np.clip(quadrat_(p) / 0.15, 0, 1)))) if frei else tuch
    g.form(common(wolbt, (lambda p: np.maximum(ab - p[:, 1], -quadrat_(p))) if frei else lambda p: ab - p[:, 1]), VOLK)
    if saum_: g.form(common(grow(t, 0.030), lambda p: np.abs(p[:, 1] - ab - 0.018) - 0.020), mit(VOLK, labs=VOLK.labs * [0.86, 1, 1]))


def clubman():
    """Keulenkämpfer: dicker Fellkragen, darunter eine Kette aus großen Zähnen, wilde rote Mähne. Stirnband, Schärpe und Ärmel in der Volksfarbe."""
    f = neu(); h = haut("warm")
    for seite, s in SEITEN.items():
        schuh = stiefel(f, seite, WILDLEDER, -0.52, fellrand=True, schnur=True); g = f["leg-" + seite]
        b = [(-0.56, 0.140, 0.152, 0.07, 0.004 * s), (-0.45, 0.156, 0.168, 0.07, 0.004 * s), (-0.34, 0.150, 0.162, 0.07, 0.004 * s), (0.0, 0.170, 0.182, 0.07)]
        knie = rohrform(b); g.form(uneven(knie, lambda p: np.exp(-(p[:, 0] / 0.09) ** 2 - ((p[:, 1] + 0.45) / 0.05) ** 2) * (p[:, 2] > 0), 0.012), h)
        r, leder = schoss(f, seite, WILDLEDER, -0.36, seed=5)
        pelz_ = [(-0.43, 0.196, 0.220, 0.08), (-0.40, 0.216, 0.248, 0.09, 0.006 * s), (-0.32, 0.218, 0.258, 0.10, 0.006 * s), (-0.29, 0.200, 0.246, 0.08)]
        k = rohrform(pelz_, kappe=0.02, bogen=True); g.formen([fell(k, seed=11 + s, unten=k.von, tief=0.05, gross=0.13, hoch=0.013)])
        if seite == "left":
            g.form(naht(leder, [[(x - 0.022, y - 0.02), (x + 0.022, y + 0.02)] for x, y in ((0.05, -0.03), (0.055, -0.10), (0.06, -0.17), (0.065, -0.24))] + [[(x + 0.022, y - 0.02), (x - 0.022, y + 0.02)] for x, y in ((0.05, -0.03), (0.055, -0.10), (0.06, -0.17), (0.065, -0.24))], dick=0.008, stich=None), FADEN)
        bein_huelle(f, seite, schuh, b[:2], pelz_, r[2:])
        # Arme: kurzer Ärmel in der Volksfarbe mit Pelzsaum, Lederwickel am Unterarm
        g = f["arm-" + seite]; m = 0.205 * s
        arm_ = hand(g, s, [(-0.70, 0.112, 0.122, 0.06, m), (-0.60, 0.148, 0.158, 0.07, m), (-0.46, 0.142, 0.152, 0.07, m), (-0.24, 0.166, 0.176, 0.08, m), (0.0, 0.170, 0.180, 0.09, m)], "warm")
        wickel = [(-0.785, 0.140, 0.150, 0.06, m), (-0.77, 0.152, 0.162, 0.07, m), (-0.60, 0.166, 0.176, 0.07, m), (-0.585, 0.154, 0.164, 0.07, m)]
        w = rohrform(wickel, kappe=0.01); g.form(uneven(w, auf(w, stauch(w.halb, -0.80, -0.57, 3.3, 4 + s)), 0.012), GURT)
        schulter = [(-0.31, 0.194, 0.204, 0.09, m + 0.004 * s), (-0.28, 0.204, 0.214, 0.10, m + 0.006 * s), (-0.02, 0.198, 0.208, 0.11, m + 0.004 * s), (0.07, 0.165, 0.175, 0.12, m), (0.12, 0.105, 0.115, 0.09, m)]
        aermel = rohrform(schulter, kappe=0.02); wurf = falten(aermel.halb, 0.12, -0.36, 9, 0.05, 0.05, 21 + s, 1.0); g.form(uneven(aermel, auf(aermel, wurf), 0.015), VOLK)
        pelzsaum = [(-0.385, 0.170, 0.180, 0.08, m), (-0.36, 0.206, 0.216, 0.10, m + 0.005 * s), (-0.29, 0.222, 0.232, 0.11, m + 0.008 * s), (-0.245, 0.206, 0.216, 0.11, m + 0.006 * s)]
        k = rohrform(pelzsaum, kappe=0.02, bogen=True); g.formen([fell(k, seed=17 + s, unten=k.von + 0.01, tief=0.05, gross=0.13, hoch=0.013)])
        g.huelle(arm_[:4] + wickel + [(-0.585, 0.147, 0.157, 0.07, m), (-0.46, 0.143, 0.153, 0.07, m)] + pelzsaum + schulter[2:]); schulterkappe(f, seite, VOLK, aermel, wurf, 0.015, mehr=0.020)
    # Oberkörper: glattes Wildleder, breite Schärpe mit Knoten
    g = f["torso"]; ringe, leder = rumpf(f, WILDLEDER, seed=3, falte=0.012, zahl=12, kopf=0.33)  # unten ist der Kopf schmaler, im Schatten des vollen Kastens läge der ganze Pelzkragen
    rock(g, (0.335, 0.404, 0.292, 0.08), *schaerpe(f, lang=0.44), (0.525, 0.390, 0.284, 0.08), (0.90, 0.394, 0.284, 0.09), (1.06, 0.392, 0.282, 0.10), seed=2)
    # Zahnkette und Fellkragen
    kette = curve([(-0.27, 1.02), (-0.20, 0.90), (-0.09, 0.835), (0.0, 0.820), (0.09, 0.835), (0.20, 0.90), (0.27, 1.02)], False, 5)
    g.form(naht(leder, [kette], dick=0.013, stich=None), FADEN)
    for i, t in enumerate(np.linspace(0.17, 0.83, 7)):
        x, y = kette[int(round(t * (len(kette) - 1)))]; k = 1.3 if i == 3 else 0.95 + 0.10 * (i % 2)
        g.form(rod((x, y - 0.012, 0.304), (x * 1.05, y - 0.115 * k, 0.300), 0.026 * k, 0.005), ZAHN); g.form(ball((x, y, 0.300), 0.020), FADEN)
    kragen = [(0.93, 0.400, 0.310, 0.12, 0, 0.008), (0.97, 0.440, 0.356, 0.14, 0, 0.006), (1.08, 0.468, 0.392, 0.17, 0, -0.006), (1.19, 0.462, 0.396, 0.18, 0, -0.012), (1.255, 0.42, 0.378, 0.16, 0, -0.006)]  # vorn dünner als hinten: Beim Ausholen nickt der Kopf, und der Bart muss davor bleiben
    k = rohrform(kragen, kappe=0.03, bogen=True); g.formen([fell(k, seed=4, unten=k.von + 0.02, tief=0.09)]); g.huelle(kragen)
    # Kopf
    gesicht(f, "warm", "#4d6b3a", "rot", mund="", nase=1.2, brauenlage=0.0, buschig=1.35, ohr=0.095); frisur_kurz(f, "rot", stirn=0.62, kotelett=0.22, seed=6, bis=0.66, ohr=0.095); scheiteltuch(f["head"], maehne(f, "rot", 3, stirn=0.635, scheitel=0.3, bis=0.80), 0.80, 3)
    bart(f, "rot", -0.13, 0.29, 0.12, 2)
    g = f["head"]; b = [(0.550, 0.425, 0.425, 0.12), (0.560, 0.446, 0.446, 0.13), (0.650, 0.450, 0.450, 0.13), (0.660, 0.434, 0.434, 0.12)]; k = rohrform(b, kappe=0.008)
    g.form(uneven(k, auf(k, stauch(k.halb, 0.54, 0.68, 1.5, 3)), 0.006), VOLK); g.huelle(b, oben=False); return f


def robe(f, stoff, ton="hell", saum=GOLDBORTE, seed=5):
    """Bodenlange Robe mit weiten Ärmeln und Borten: Beine (an der Hüfte schmal, siehe schoss), Arme und Oberkörper. Ergibt die Teile, auf denen Schmuck liegen kann."""
    h = haut(ton); teile = {}
    for seite, s in SEITEN.items():
        g = f["leg-" + seite]; schuh = [(-1.0, 0.115, 0.255, 0.09, 0.02 * s, 0.045), (-0.965, 0.130, 0.275, 0.10, 0.02 * s, 0.05), (-0.90, 0.115, 0.23, 0.09, 0.02 * s, 0.035)]
        g.form(rohrform(schuh, kappe=0.02), mit(GURT, labs=GURT.labs * [0.70, 1, 1])); g.huelle(schuh, oben=False)
        r = [(y, x, z, 0.12 if y > -0.5 else 0.08, (x - 0.209) * s, 0.0) for y, x, z in ((-0.955 - 0.007 * s, 0.222, 0.262), (-0.92, 0.232, 0.272), (-0.60, 0.214, 0.268), (-0.30, 0.198, 0.254), (-0.12, 0.193, 0.222), (0.0, 0.186, 0.160))]
        teile["leg-" + seite] = t = stueck(g, r, stoff, lambda k: falten(k, 0.05, -1.0, 9, 0.062, 0.03, seed - 2 + s, 1.0), 0.020, oben=False)  # die Hälften greifen in der Mitte übereinander, eine reicht etwas tiefer: Sonst flimmerten ihre Unterseiten
        borte(g, t, -0.885, 0.085, saum, rohrform(r))
        g = f["arm-" + seite]; m = 0.205 * s
        weiter = [(-0.72, 0.115, 0.125, 0.06, m)]; g.huelle(hand(g, s, weiter, ton) + weiter, oben=False)
        m2 = 0.225 * s
        weit = [(-0.80, 0.196, 0.226, 0.09, m2, 0.0), (-0.76, 0.206, 0.238, 0.10, m2, 0.0), (-0.45, 0.180, 0.198, 0.08, m + 0.004 * s), (-0.05, 0.184, 0.192, 0.09, m), (0.04, 0.174, 0.182, 0.10, m), (0.085, 0.144, 0.152, 0.10, m), (0.105, 0.10, 0.105, 0.09, m)]
        def wurf(k):
            a, b = falten(k, -0.10, -0.85, 10, 0.055, 0.05, seed + 6 + s, 1.0), falten(k, 0.10, -0.40, 7, 0.045, 0.05, seed + 7 + s)
            return lambda s, y: np.maximum(a(s, y), 0.7 * b(s, y))
        teile["arm-" + seite] = t = stueck(g, weit, stoff, wurf, 0.018, huelle=False); borte(g, t, -0.735, 0.075, saum, rohrform(weit))
        g.huelle([(-0.795, 0.15, 0.17, 0.08, m), (-0.80, 0.196, 0.226, 0.09, m2)] + weit); k = rohrform(weit); schulterkappe(f, seite, stoff, k, wurf(k.halb), 0.018)
    _, teile["torso"] = rumpf(f, stoff, seed=seed, zahl=18, falte=0.015)
    return teile


def mage():
    """Magier: großer geknickter Spitzhut mit Goldband, blau-violette Robe mit Goldsaum, langer weißer Bart. Schärpe und Ärmelband in der Volksfarbe."""
    f = neu(); futter = werk(["#0c0826", "#1e164f", "#352a80", "#574aa8", "#8f84d6"]); teile = robe(f, ROBE)
    for seite in SEITEN:
        for y, breit, dick, stoff in ((-0.632, 0.125, 0.010, VOLK), (-0.562, 0.022, 0.014, GOLDBORTE)):
            f["arm-" + seite].form(strap(teile["arm-" + seite], (0, y, 0), (0, 1, 0), breit, dick, 0.005), stoff)
    # Oberkörper: Robe vorn offen über hellem Untergewand, Schärpe, Schulterkragen
    g = f["torso"]; g.form(auflage(teile["torso"], Flaeche([(-0.115, 1.25), (0.115, 1.25), (0.045, 0.50), (-0.045, 0.50)]), 0.006), LEIN)
    for s in (1, -1): g.form(band(teile["torso"], [(0.135 * s, 1.25), (0.060 * s, 0.50)], 0.050, 0.020), GOLDBORTE)
    rock(g, (0.335, 0.404, 0.300, 0.08), *schaerpe(f, x=0.20, seed=8, ende=GOLDBORTE, lang=0.60), (0.525, 0.390, 0.288, 0.08), (0.90, 0.392, 0.288, 0.09), (1.08, 0.392, 0.282, 0.10), seed=12); borte(g, teile["torso"], 0.105, 0.050)
    q = stueck(g, [(0.96, 0.405, 0.315, 0.12, 0, 0.012), (0.985, 0.428, 0.362, 0.14, 0, 0.022), (1.10, 0.440, 0.402, 0.16, 0, 0.026), (1.215, 0.425, 0.405, 0.16, 0, 0.022), (1.25, 0.405, 0.392, 0.15, 0, 0.018)], ROBE, lambda k: falten(k, 1.26, 0.94, 16, 0.055, 0.06, 2, 1.0), 0.014, 0.015)
    g.form(strap(q, (0, 1.035, 0), (0, 1, 0), 0.055, 0.012, 0.006), GOLDBORTE)
    # Kopf: weißes Haar, langer Bart, Hut
    f["head"].schattig = 0.45; gesicht(f, "hell", "#3f6fb0", "weiss", mund="", nase=1.3, offen=0.93, brauenlage=-0.6, buschig=1.5)
    frisur_kurz(f, "weiss", nacken=0.02, kotelett=0.20, seed=4); maehne(f, "weiss", 4, unten=-0.17, schopf=False, oben=0.585)
    bart(f, "weiss", -0.62, 0.25, 0.115, 6, breit=0.23, fall=0.14); spitzhut(f, ROBE, futter); return f


def borte(g, teil, y, breit, stoff=GOLDBORTE, um=None):
    """Goldsaum mit Rautenmuster. um = die glatte Form darunter: Dann läuft das Muster gleichmäßig um ihre Ecken und geht hinten auf."""
    lauf = (lambda p: um.rund(p)[0] * round(um.halb / 0.026) / (2 * um.halb)) if um else (lambda p: (p[:, 0] + p[:, 2]) / 0.052)
    g.form(strap(teil, (0, y, 0), (0, 1, 0), breit, 0.014, 0.006), mit(stoff, second=stoff.labs * [0.55, 1, 1], where=lambda p: stufe(np.abs(np.abs(lauf(p) % 1 - 0.5) * 2 - np.abs((p[:, 1] - y) / (breit * 0.32))), 0.30, 0.16)))


def spitzhut(f, stoff, futter, band_=GOLDBORTE):
    """Breite Krempe, hoher Hut, die Spitze knickt nach hinten zur Seite. Goldband mit Stern."""
    g = f["head"]; krempe = [(0.585, 0.40, 0.40, 0.18), (0.560, 0.60, 0.60, 0.30), (0.575, 0.635, 0.635, 0.33), (0.605, 0.62, 0.62, 0.32), (0.640, 0.45, 0.45, 0.22)]
    hut = [(0.640, 0.435, 0.435, 0.22), (0.72, 0.415, 0.415, 0.24), (0.88, 0.335, 0.335, 0.24, 0.0, -0.015), (1.04, 0.245, 0.245, 0.20, 0.02, -0.06), (1.17, 0.165, 0.165, 0.14, 0.07, -0.13), (1.25, 0.105, 0.105, 0.09, 0.14, -0.20), (1.285, 0.050, 0.050, 0.04, 0.215, -0.27)]
    q = lambda p: np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2); scheibe = rohrform([(0.555, 0.618, 0.618, 0.32), (0.605, 0.635, 0.635, 0.33)], kappe=0.018)
    oben = lambda p: p.copy() - np.stack([0 * p[:, 0], 0.035 * stufe(0.62 - q(p), 0.0, 0.22) - 0.018 * np.sin(np.arctan2(p[:, 0], p[:, 2]) * 3 + 0.8) * stufe(q(p), 0.42, 0.62), 0 * p[:, 0]], -1).astype(F)
    s = lambda p: scheibe(oben(p)) * 0.8; stoff2 = mit(stoff, second=futter.labs, where=lambda p: (p[:, 1] < 0.585).astype(float)); g.form(s, stoff2)
    k = rohrform([(0.58, 0.45, 0.45, 0.23)] + hut, kappe=0.03, weich=0.04); a, b = stauch(k.halb, 1.00, 1.27, 3, 3), falten(k.halb, 0.74, 1.08, 6, 0.11, 0.16, 7, 1.0)
    kopf = g.form(uneven(k, auf(k, lambda s, y: 0.30 + 0.75 * (a(s, y) - 0.5) + 0.55 * b(s, y)), 0.022), stoff)
    b = g.form(strap(kopf, (0, 0.715, 0), (0, 1, 0), 0.105, 0.020, 0.010), band_)
    stern = np.array([((0.085 if i % 2 == 0 else 0.036) * np.sin(i * np.pi / 5), 0.725 + (0.085 if i % 2 == 0 else 0.036) * np.cos(i * np.pi / 5)) for i in range(10)])
    g.form(auflage(b, Flaeche(stern), 0.022), mit(GOLDEN, metal=0.3)); g.huelle(krempe + hut, ecke=2, unten=False)


# --- Hüte, Helme und Anhängsel ----------------------------------------------------------------------------------------

def haube(f, stoff, muster=None, falte=0.008, dick=0.032, offen=(0.29, 0.03, 0.60)):
    """Haube, die nur das Gesicht frei lässt (Kettenhaube, Lederkappe). offen = halbe Breite, unten, oben. Sie hört unter dem Helm auf, sonst drückt sie an den Ecken durch."""
    k = rohrform(KOPF, mehr=dick, bogen=True); t = uneven(k, auf(k, muster(k.halb)), falte) if muster else k; x, u, o = offen; loch = rechteck(0, (u + o) / 2, x, (o - u) / 2, 0.14)
    return f["head"].form(common(cut(t, lambda p: np.maximum(loch(p[:, 0], p[:, 1]), -p[:, 2])), lambda p: p[:, 1] - 0.625), stoff)


def wangenklappen(f, stoff, unten=0.13, rand=None):
    """Klappen über den Ohren, sie liegen am Kopf an."""
    k = rohrform(KOPF); b = [(0.165, 0.60), (0.150, 0.44), (0.095, unten + 0.04), (0.045, unten)]; form = Flaeche(curve([(-x, y) for x, y in b] + b[::-1], steps=3))
    for s, seite in ((1, "links"), (-1, "rechts")):
        f["head"].form(auflage(k, form, 0.052, seite), stoff)
        if rand: f["head"].form(niete((0.448 * s, unten + 0.09, 0.0), (s, 0, 0), 0.022), rand)


def zweispitz(f, stoff=FILZ, rand=GOLDBORTE):
    """Zweispitz: vorn und hinten hochgeschlagene Krempe mit Goldborte, seitlich zwei Spitzen. Kokarde, Hutkopf und Futter der Krempen in der Volksfarbe: von vorn dunkler Filz, von oben ein farbiges Feld in goldenem Rand."""
    g = f["head"]; stueck(g, [(0.585, 0.425, 0.425, 0.15), (0.63, 0.432, 0.432, 0.16), (0.83, 0.405, 0.405, 0.19), (0.94, 0.30, 0.30, 0.19)], VOLK, lambda h: falten(h, 0.97, 0.60, 12, 0.060, 0.05, 6, 1.0), 0.016, 0.03, weich=0.03); g.huellen[-1].nur = g.teile[-1:]  # sonst malt die Krempe davor Filz auf ihn
    umriss = [(0.0, 0.42), (0.045, 0.62), (0.105, 0.72), (0.18, 0.66), (0.27, 0.50), (0.345, 0.30), (0.375, 0.13)]
    flach = Flaeche(np.array([(-b, y) for y, b in umriss] + [(b, y) for y, b in umriss[::-1]]))
    weg = lambda p, k=1: p + np.stack([0 * p[..., 0], 0 * p[..., 0], -k * 0.72 * p[..., 0] ** 2], -1).astype(p.dtype)
    quer = np.array([[0, 1, 0], [-1, 0, 0], [0, 0, 1.0]]); ringe = []  # die Hülle läuft von Spitze zu Spitze und biegt sich mit: Als gerade Platte schnitt sie durch den Hutkopf
    for x in (-0.72, -0.64, -0.54, -0.43, -0.29, -0.14, 0.0, 0.14, 0.29, 0.43, 0.54, 0.64, 0.72): u, o = (np.interp(abs(x), *z) for z in (((0.42, 0.62, 0.72), (0.0, 0.045, 0.098)), ((0.13, 0.30, 0.50, 0.66, 0.72), (0.375, 0.345, 0.27, 0.18, 0.126)))); ringe.append((x, (o - u) / 2, 0.034, 0.01, -(o + u) / 2, 0.0))
    def krempe(l):
        m, o = l[0].astype(F), l[1].astype(F); lokal = lambda p: weg((p - o) @ m, -1)
        g.form(lambda p: (lambda q: np.maximum(flach(q[:, 0], q[:, 1]), np.abs(q[:, 2]) - 0.030) * 0.8)(lokal(p)), stoff)
        def saum(p): q = lokal(p); a = flach(q[:, 0], q[:, 1]); return np.maximum(np.maximum(np.maximum(a - 0.006, -0.042 - a), np.abs(q[:, 2]) - 0.040), 0.055 - q[:, 1]) * 0.8
        g.form(lambda p: (lambda q: np.maximum(np.maximum(flach(q[:, 0], q[:, 1]) + 0.012, np.abs(q[:, 2] + 0.032) - 0.005), 0.03 - q[:, 1]) * 0.8)(lokal(p)), VOLK)
        g.form(saum, rand); g.huelle(ringe, ecke=0, lage=(l[0] @ quer, l[1]), biegen=lambda p: p + np.stack([0 * p[..., 0], 0 * p[..., 0], -0.72 * p[..., 1] ** 2], -1), nur=g.teile[-3:]); return lokal  # nur sich selbst, sonst malt sich das Haar aufs Futter
    krempe(stelle((0, 0.60, -0.475), (0, 1, 0.03), (0, 0, -1))); vorn = krempe(stelle((0, 0.60, 0.475), (0, 1, -0.03), (0, 0, 1)))
    def rosette(p, innen, aussen, z, dick, welle):
        q = vorn(p); x, y = q[:, 0] - 0.22, q[:, 1] - 0.19; a = np.sqrt(x * x + y * y); w = welle * np.cos(np.arctan2(y, x) * 12) * stufe(a, 0.02, 0.05)
        return np.maximum(np.maximum(a - aussen - w, innen - a), np.abs(q[:, 2] - z) - dick - w) * 0.7
    g.form(lambda p: rosette(p, -1, 0.092, 0.035, 0.014, 0.007), VOLK); g.form(lambda p: rosette(p, 0.036, 0.056, 0.035, 0.024, 0.0), LEIN)
    knopf = ball((0.22, 0.19, 0.055), (0.028, 0.028, 0.018)); g.form(lambda p: knopf(vorn(p)), GOLDEN); g.huellen[-1].nur += g.teile[-3:]


def eisenhut(f, stoff=HELMSTAHL):
    """Stahlhelm mit breiter Krempe, Kinnriemen aus Leder."""
    g = f["head"]
    r = [(0.575, 0.42, 0.42, 0.18), (0.548, 0.565, 0.565, 0.30), (0.560, 0.592, 0.592, 0.32), (0.580, 0.580, 0.580, 0.31), (0.640, 0.452, 0.452, 0.21), (0.76, 0.425, 0.425, 0.24), (0.88, 0.335, 0.335, 0.24), (0.955, 0.19, 0.19, 0.17), (0.98, 0.07, 0.07, 0.07)]
    k = union(rohrform(r[1:4] + [(0.632, 0.470, 0.470, 0.22)], kappe=0.012), rohrform([(0.57, 0.450, 0.450, 0.21)] + r[4:], kappe=0.03, weich=0.055))
    t = g.form(lambda p: k(p) + 0.007 * np.exp(-((p[:, 1] - 0.668) / 0.012) ** 2), stoff); g.huelle(r, ecke=2)
    for w in np.radians((45, 135, 225, 315)): d = np.array([np.sin(w), 0.15, np.cos(w)]); g.form(niete(d * 0.525 + [0, 0.585, 0], d, 0.020), stoff)
    kopf = rohrform(KOPF)
    g.form(common(auflage(kopf, lambda u, v: np.abs(np.abs(u) - np.interp(v, [0.02, 0.10, 0.30, 0.60], [0.10, 0.27, 0.355, 0.37])) - 0.024, 0.012), lambda p: p[:, 1] - 0.60), GURT)
    g.form(strap(kopf, (0, 0.045, 0), (0, 1, 0), 0.05, 0.012, 0.005), GURT); return t


def brille(f, y=0.665, z=0.448):
    """Schutzbrille aus Messing mit dunklen Gläsern, auf die Stirn geschoben."""
    g = f["head"]
    glas = werk(["#0b1a24", "#143a48", "#2a7382", "#7cc3c0", "#e6fff4"], gloss=0.9, tight=26, grain=lambda p: np.clip((p[:, 1] - y + 0.05) / 0.10, 0, 1), grain_by=0.7, edge=0.1)
    band_ = [(y - 0.062, 0.425, 0.425, 0.14), (y - 0.050, 0.450, 0.450, 0.15), (y + 0.038, 0.450, 0.450, 0.16), (y + 0.050, 0.425, 0.425, 0.16)]  # Band in der Volksfarbe, hinten mit Schnalle, neben der Mitte (genau in der Mitte ist sie ein Schloss)
    stueck(g, band_, VOLK, lambda h: stauch(h, y - 0.07, y + 0.06, 1.6, 4), 0.007, unten=False, oben=False); g.form(ring((0.17, y - 0.006, -0.458), (0, 0, 1), 0.040, 0.012), GOLDEN); g.form(box((0.17, y - 0.006, -0.452), (0.014, 0.036, 0.008), 0.003), GOLDEN)
    for s in (1, -1):
        l = stelle((0.135 * s, y, z), (0.10 * s, 0.10, 1.0), (0, 1, 0))
        schief(g, [(-0.07, 0.108, 0.108, 0.07), (0.015, 0.108, 0.108, 0.07), (0.030, 0.096, 0.096, 0.06)], l, GOLDEN, unten=False); m, o = l; v = o + m[:, 1] * 0.030
        schief(g, [(0.0, 0.078, 0.078, 0.077), (0.036, 0.070, 0.070, 0.069)], l, glas, huelle=False)
        g.form(ball(v + m @ np.array([-0.026, 0.004, 0.026]), (0.016, 0.018, 0.006)), GLANZ)
    g.form(rod((-0.04, y, z + 0.02), (0.04, y, z + 0.02), 0.020), GOLDEN)


def raketen(f):
    """Tragegestell mit zwei Raketen: Papphülse mit Wachsband, Spitze aus Messing, Leitwerk aus Holz."""
    g = f["torso"]; kiste = [(0.34, 0.27, 0.075, 0.03, 0, -0.355), (0.38, 0.28, 0.085, 0.04, 0, -0.36), (0.86, 0.27, 0.080, 0.04, 0, -0.355), (0.90, 0.25, 0.065, 0.03, 0, -0.35)]
    t = stueck(g, kiste, GURT); g.formen([(strap(t, (0, y, 0), (0, 1, 0), 0.055, 0.012, 0.005), SCHUERZE) for y in (0.46, 0.78)])
    for s in (1, -1):
        l = stelle((0.30 * s, 0.98, -0.515), (0.42 * s, 1.0, -0.03), (0, 0, -1))
        r = [(-0.56, 0.060, 0.060, 0.05), (-0.54, 0.078, 0.078, 0.06), (0.22, 0.082, 0.082, 0.065), (0.225, 0.100, 0.100, 0.08), (0.30, 0.092, 0.092, 0.075), (0.42, 0.050, 0.050, 0.04), (0.485, 0.012, 0.012, 0.01)]
        m, o = l[0].astype(F), l[1].astype(F)
        k = rohrform(r, kappe=0.01); lokal = lambda t, m=m, o=o: lambda p: t((p - o) @ m)
        g.form(lokal(k), mit(LEIN, second=OCKER.labs * [0.95, 1, 1], where=lambda p, m=m, o=o: stufe(0.075 - np.abs(((p - o) @ m)[:, 1] + 0.10), 0, 0.006) + stufe(0.05 - np.abs(((p - o) @ m)[:, 1] + 0.42), 0, 0.006)))
        g.form(lokal(common(grow(k, 0.004), lambda p: 0.222 - p[:, 1])), GOLDEN); g.huelle(r, lage=l)
        for w in (45, 135, 225, 315):
            a = np.radians(w); flosse = Flaeche([(0.06, -0.56), (0.155, -0.60), (0.155, -0.48), (0.075, -0.33)]); d = np.array([np.cos(a), 0, np.sin(a)])
            q = np.array([-np.sin(a), 0, np.cos(a)]); g.form(lokal(lambda p, d=d, q=q, h=flosse: np.maximum(h(p @ d.astype(F), p[:, 1]), np.abs(p @ q.astype(F)) - 0.011)), HOLZ)
            g.huelle([(-0.58, 0.046, 0.011, 0.005, 0.112, 0), (-0.47, 0.044, 0.011, 0.005, 0.110, 0), (-0.34, 0.006, 0.011, 0.004, 0.080, 0)], ecke=0, lage=(m.astype(float) @ np.stack([d, [0, 1, 0], np.cross(d, [0, 1, 0])], 1), o), oben=False)


def patronen(g, teil, a, b, breit=0.185, weite=0.062, seite="vorn", dick=0.026):
    """Patronengurt quer über eine Seite: Messinghülsen nebeneinander, Spitzen aus Kupfer, dahinter ein Lederband."""
    a, b = np.array(a, float), np.array(b, float); t = (b - a) / np.sqrt(((b - a) ** 2).sum())
    quer = lambda p: (sicht(p, seite)[0] - a[0]) * -t[1] + (sicht(p, seite)[1] - a[1]) * t[0]
    lang = lambda p: (sicht(p, seite)[0] - a[0]) * t[0] + (sicht(p, seite)[1] - a[1]) * t[1]
    x = lambda p: 2 * ((lang(p) / weite) % 1) - 1; schmal = lambda p: np.where(quer(p) > breit * 0.20, 0.72, 1.0)
    rund = lambda p: np.sqrt(np.clip(1 - (x(p) / schmal(p)) ** 2, 0, 1)) * (0.86 + 0.14 * (schmal(p) > 0.8)) * stufe(breit * 0.5 - np.abs(quer(p)), -0.004, 0.018)
    vorne = lambda t: common(t, lambda p: np.maximum(0.20 - sicht(p, seite)[2], p[:, 1] - 1.05))  # nicht um die Ecke auf die Seite und nicht durch den Kragen
    g.form(vorne(uneven(band(teil, [a, b], breit, dick, seite), rund, 0.013)), mit(GOLDEN, second=KUPFER.labs, where=lambda p: (quer(p) > breit * 0.20).astype(float), metal=0.45))
    g.form(vorne(band(teil, [a, b], 0.052, dick + 0.020, seite)), GURT)


def krone(f):
    """Die goldene Krone des Anführers: Reif mit roten Steinen, acht Zacken mit Kugeln, innen und im Reif Samt in der Volksfarbe."""
    g = f["head"]; stein = werk(["#3a0510", "#8a0f1e", "#d32a2c", "#ff7a5c", "#ffe0c8"], gloss=0.9, tight=22, grain=None, edge=0.2)
    gold = heller_himmel(mit(GOLDEN, metal=0.40, labs=GOLDBORTE.labs * [1.06, 1.05, 1.05], dirt=0.4), 0.18)
    stueck(g, [(0.74, 0.40, 0.40, 0.14), (0.90, 0.420, 0.420, 0.19), (1.01, 0.350, 0.350, 0.21), (1.06, 0.20, 0.20, 0.15)], VOLK, lambda h: falten(h, 1.07, 0.76, 14, 0.06, 0.05, 4, 1.0), 0.016, 0.03, weich=0.04, unten=False)
    g.form(ball((0, 1.065, 0), 0.040), gold); g.huellen[-1].nur = g.teile[-2:]  # sonst malen die Zacken Flecken auf den Samt
    r = [(0.625, 0.418, 0.418, 0.10), (0.640, 0.446, 0.446, 0.11), (0.785, 0.466, 0.466, 0.11), (0.800, 0.448, 0.448, 0.10)]; t = stueck(g, r, gold)
    g.formen([(strap(t, (0, y, 0), (0, 1, 0), 0.026, 0.010, 0.006), GOLDBORTE) for y in (0.655, 0.772)] + [(strap(t, (0, 0.7135, 0), (0, 1, 0), 0.084, 0.005, 0.003), VOLK)])  # auch im Reif liegt Samt
    for i, w in enumerate(np.radians(np.arange(0, 360, 45))):
        d = np.array([np.sin(w), 0, np.cos(w)]); ecke = i % 2; aussen = 0.452 if not ecke else 0.565; l = stelle(d * aussen + [0, 0.775, 0], d * 0.12 + np.array([0, 1.0, 0]), d)
        b = 0.125 if not ecke else 0.105
        schief(g, [(0.0, b, 0.026, 0.014), (0.035, b * 0.94, 0.028, 0.015), (0.115, b * 0.45, 0.026, 0.014), (0.160, 0.024, 0.021, 0.012)], l, gold, unten=False)
        g.huellen[-1].nur = g.teile[-1:]  # sonst klebt innen Samt auf dem Zacken
        o = l[1] + l[0] @ np.array([0, 0.178, 0]); g.form(ball(o, 0.036), gold)
        g.huelle([(-0.032, 0.018, 0.018, 0.01), (0.0, 0.036, 0.036, 0.02), (0.032, 0.018, 0.018, 0.01)], lage=(np.eye(3), o), dichte=0.7)
        if not ecke:
            q = d * 0.458 + [0, 0.713, 0]; a = np.array([d[2], 0, -d[0]]); m = np.stack([a, [0, 1, 0], d], 1).astype(F); e = ball((0, 0, 0), (0.048, 0.036, 0.020))
            g.form(lambda p, m=m, q=q.astype(F): e((p - q) @ m), stein)
            g.form(lambda p, m=m, q=q.astype(F): np.maximum(e((p - q) @ m) - 0.012, ((p - q) @ m)[:, 2] - 0.006), GOLDBORTE)
    return t


def kranz(f, seed=0):
    """Blätterkranz mit kleinen hellen Blüten."""
    g = f["head"]; r = [(0.575, 0.415, 0.415, 0.14), (0.60, 0.452, 0.452, 0.16), (0.69, 0.462, 0.462, 0.17), (0.72, 0.425, 0.425, 0.16)]; k = rohrform(r, kappe=0.02)
    t = g.form(k, mit(GRUEN, labs=GRUEN.labs * [0.62, 1, 1])); g.huelle(r); z = np.random.default_rng(seed); u = 1.72; n = 22
    def ort(w): d = np.array([np.sin(w), 0, np.cos(w)]); q = 0.458 / max(abs(d[0]), abs(d[2])); return d * (q if q < 0.56 else 0.56), d
    for i in range(n * 2):
        w = (i / (n * 2) + z.uniform(-0.006, 0.006)) * 2 * np.pi; o, d = ort(w); a = np.array([d[2], 0, -d[0]]); hoch = 1 if i % 2 else -1
        laengs = a * 0.80 + np.array([0, (0.55 if hoch > 0 else 0.30) * hoch + z.uniform(-0.15, 0.15), 0]) + d * 0.25; m, _ = stelle((0, 0, 0), laengs, d)
        o = o + [0, 0.645 + 0.020 * hoch, 0] + d * 0.004
        e = ball((0, 0.030, 0), (0.030 + z.uniform(0, 0.006), 0.062 + z.uniform(0, 0.012), 0.012)); hell = 0.85 + 0.35 * z.random()
        g.form(near(lambda p, m=m.astype(F), o=o.astype(F), e=e: e((p - o) @ m) + 0.004 * np.clip(1 - np.abs(((p - o) @ m)[:, 0]) / 0.006, 0, 1), o + m[:, 1] * 0.03, radius=0.085), mit(GRUEN, labs=GRUEN.labs * [hell, 1, 1]))
    for w in np.radians((18, 62, -40, 100, 160, 215, -85)):
        o, d = ort(w); a = np.array([d[2], 0, -d[0]]); o = o + d * 0.022 + [0, 0.65 + z.uniform(-0.015, 0.015), 0]
        q = [ball(o + (a * np.cos(x) + np.array([0, np.sin(x), 0])) * 0.031, 0.021) for x in np.arange(5) * 1.2566 + z.random() * 6]; g.form(near(union(*q), o, radius=0.07), FEDER)
        g.form(ball(o + d * 0.016, 0.017), GOLDBORTE)


def zopf(f, farbe, punkte, dick=0.075, ende=VOLK):
    """Geflochtener Zopf entlang einer Linie von oben nach unten (Maße des Kopfes), unten mit einem Band."""
    g = f["head"]; l = np.array(curve(punkte, False, 10), float); w = np.concatenate([[0], np.cumsum(np.sqrt((np.diff(l, axis=0) ** 2).sum(1)))])
    n = max(4, round(w[-1] / (dick * 0.58))); an = lambda t: np.array([np.interp(t * w[-1], w, l[:, k]) for k in range(3)])
    stoff = werk(HAARFARBEN[farbe], grain=lambda p: noise(p, 0.02, 1, (1, 0.25, 1), 3), grain_by=0.45, edge=0.5, gloss=0.08)
    for i in range(n):
        o = an((i + 0.3) / n); s = 1 if i % 2 else -1; k = dick * (1 - 0.25 * i / n)
        g.form(near(rod(o + [0.52 * k * s, 0.42 * k, 0.10 * k], o + [-0.16 * k * s, -0.62 * k, 0.28 * k], 0.52 * k, 0.40 * k), o, radius=k * 1.6), stoff)
    e = an(1.0); g.form(rod(e + [0, 0.012, 0.01], e - [0, 0.016, -0.01], dick * 0.52), ende)
    g.form(uneven(rod(e - [0, 0.03, -0.01], e - [0, 0.115, -0.005], dick * 0.44, dick * 0.12), lambda p: noise(p, 0.02, 1, (1, 0.2, 1), 5), 0.004), stoff)
    ringe = [(an(t)[1], dick * (1.06 - 0.25 * t), dick * (0.95 - 0.2 * t), dick * 0.6, an(t)[0], an(t)[2] + 0.012) for t in np.linspace(1, 0, 5)]
    a = an(0); ringe.append((a[1] + dick * 0.75, dick * 0.55, dick * 0.50, dick * 0.35, a[0], a[2]))
    g.huelle([(e[1] - 0.15, dick * 0.15, dick * 0.15, dick * 0.1, e[0], e[2] + 0.005), (e[1] - 0.05, dick * 0.55, dick * 0.5, dick * 0.4, e[0], e[2] + 0.01)] + ringe)


def rundschild(f, ort=(0.396, -0.50, 0.133), blick=(0.82, 0.04, 0.57), r=0.37):
    """Runder Schild am linken Unterarm: Bretter, Reif aus Bronze mit Nieten, Buckel in der Mitte. Seine Rückseite liegt am Arm an."""
    g = f["arm-left"]; l = stelle(ort, blick, (0, 1, 0)); m, o = l[0].astype(F), l[1].astype(F); lokal = lambda t: lambda p: t((p - o) @ m)
    ringe = [(-0.022, r - 0.012, r - 0.012, r), (-0.012, r, r, r), (0.014, r, r, r), (0.026, r - 0.050, r - 0.050, r), (0.050, 0.150, 0.150, 0.15), (0.052, 0.128, 0.128, 0.13), (0.092, 0.098, 0.098, 0.1), (0.116, 0.040, 0.040, 0.04)]
    k = cylinder((0, -0.022, 0), (0, 0.030, 0), r, rounding=0.010); fuge = lambda p: np.abs((p[:, 0] / 0.148 + 0.5) % 1 - 0.5) * 0.148
    def holz(p): q = ((p - o) @ m)[:, [0, 2, 1]]; return 0.35 * maser(1, 0.045)(q) + 0.65 * z_[np.floor(q[:, 0] / 0.148 + 0.5).astype(int) % 7]
    def brand(p):  # eingebranntes Muster: Zacken rund um den Rand
        q = (p - o) @ m; a = np.arctan2(q[:, 0], q[:, 2]); weit = np.sqrt(q[:, 0] ** 2 + q[:, 2] ** 2); z = np.abs(((a - np.radians(12)) / np.radians(22.5) + 0.5) % 1 - 0.5) * 2
        return 0.75 * stufe((weit - 0.215) / 0.105 - z + 0.12 * (noise(q, 0.05, 1, seed=3) - 0.5), -0.06, 0.06) * (q[:, 1] > 0)
    vorher = len(g.teile)
    g.form(lokal(uneven(k, lambda p: 1 - 0.9 * np.clip(1 - fuge(p) / 0.010, 0, 1), 0.007)), werk(["#24130f", "#55301e", "#8b5a35", "#bb8752", "#e6c491"], grain=holz, grain_by=0.42, edge=0.6, dirt=1.0, second=["#1c0e0b", "#3b2015", "#5f3a24", "#83573a", "#ab7f57"], where=brand))
    bronze = mit(BRONZE, metal=0.45)
    g.form(lokal(ring((0, 0.004, 0), (0, 1, 0), r - 0.012, 0.030)), bronze)
    g.form(lokal(union(cylinder((0, 0.030, 0), (0, 0.056, 0), 0.142, rounding=0.008), ball((0, 0.030, 0), (0.112, 0.090, 0.112)))), bronze)
    for w in np.radians(np.arange(0, 360, 45) + 12):
        g.form(lokal(near(niete((np.sin(w) * (r - 0.075), 0.034, np.cos(w) * (r - 0.075)), (0, 1, 0), 0.022), (np.sin(w) * (r - 0.075), 0.034, np.cos(w) * (r - 0.075)), radius=0.05)), bronze)
    g.huelle(ringe, ecke=3, lage=l, nur=g.teile[vorher:])


z_ = np.random.default_rng(5).random(7).astype(F)  # Ton der Bretter


def federhut(f, stoff=PETROL, feder=FEDER):
    """Jägerhut: spitze Krempe vorn, hinten hochgeschlagen, mit langer geschwungener Feder."""
    g = f["head"]
    krempe = [(0.610, 0.41, 0.42, 0.16), (0.585, 0.485, 0.530, 0.24, 0, 0.02), (0.600, 0.505, 0.555, 0.26, 0, 0.02), (0.640, 0.485, 0.520, 0.25, 0, 0.01), (0.665, 0.430, 0.430, 0.20)]
    hut = [(0.665, 0.425, 0.425, 0.19), (0.78, 0.400, 0.405, 0.22, 0, -0.01), (0.90, 0.315, 0.330, 0.22, 0, -0.03), (1.01, 0.190, 0.220, 0.15, 0, -0.07), (1.075, 0.070, 0.095, 0.06, 0, -0.11)]
    spitz = lambda p, k=1: p + np.stack([0 * p[..., 0], k * (0.16 * np.clip(-p[..., 2] - 0.15, 0, 1) ** 1.5 - 0.05 * np.clip(p[..., 2] - 0.3, 0, 1)), 0 * p[..., 0]], -1).astype(p.dtype)
    kr = rohrform(krempe[1:4], kappe=0.012); g.form(lambda p: kr(spitz(p, -1)) * 0.85, stoff); g.huelle(krempe, ecke=2, oben=False, unten=False, biegen=spitz)
    stueck(g, [(0.60, 0.425, 0.425, 0.19)] + hut, stoff, lambda h: falten(h, 1.08, 0.66, 11, 0.06, 0.10, 6, 1.0), 0.016, 0.03, unten=False, ecke=2)
    g.form(strap(rohrform([(0.60, 0.430, 0.430, 0.19)] + hut, weich=0.03), (0, 0.705, 0), (0, 1, 0), 0.075, 0.026, 0.008), GURT)
    l = stelle((0.41, 0.70, 0.10), (0.16, 0.80, -0.58), (1, 0, 0))
    schwung = lambda p, k=1: p + np.stack([k * 0.42 * p[..., 1] ** 2, 0 * p[..., 0], 0 * p[..., 0]], -1).astype(p.dtype); m, o = l[0].astype(F), l[1].astype(F)
    r = [(-0.02, 0.014, 0.010, 0.006), (0.05, 0.022, 0.012, 0.006), (0.10, 0.070, 0.012, 0.006), (0.36, 0.100, 0.012, 0.006), (0.58, 0.082, 0.011, 0.006), (0.73, 0.014, 0.008, 0.005)]
    k = rohrform(r, weich=0.06)
    q = lambda p: schwung((p - o) @ m, -1); fahne = lambda p: np.abs((((p[:, 1] - np.abs(p[:, 0]) * 1.2) * 24) % 1) * 2 - 1)
    g.form(lambda p: uneven(k, fahne, 0.0025)(q(p)) * 0.8, mit(feder, second=ROT.labs * [1.0, 1, 1], where=lambda p: stufe(q(p)[:, 1], 0.50, 0.55)))
    g.form(lambda p: np.maximum(np.sqrt(q(p)[:, 0] ** 2 + (q(p)[:, 2]) ** 2) - 0.013, q(p)[:, 1] - 0.67) * 0.8, FEDER); g.huelle(r, ecke=0, lage=l, biegen=schwung, unten=False)
    g.form(niete((0.452, 0.705, 0.09), (1, 0, 0), 0.036), GOLDEN)


def helmbusch(f, farben=("#38345a", "#777299", "#bbb5c2", "#ebe5e0", "#ffffff"), y=0.94):
    """Bürste aus gefärbtem Rosshaar längs über den Helm, in der Volksfarbe: Von oben sieht man sie zuerst."""
    g = f["head"]
    r = [(y - 0.12, 0.040, 0.37, 0.03, 0, -0.02), (y, 0.062, 0.45, 0.04, 0, -0.045), (y + 0.15, 0.080, 0.50, 0.055, 0, -0.070), (y + 0.27, 0.072, 0.46, 0.05, 0, -0.075), (y + 0.335, 0.044, 0.33, 0.03, 0, -0.075)]
    k = rohrform(r, kappe=0.015)
    z = np.random.default_rng(7).random((64, 2)); R = np.array(r)
    def haare(p):  # Strähnen folgen dem Umriss und stehen auch vorn und hinten aufrecht, als waagerechte Linien sähen sie aus wie gestapelte Scheiben
        dick, lang, mitte = (np.interp(p[:, 1], R[:4, 0], R[:4, n]) for n in (1, 2, 5)); a = (p[:, 2] - mitte) / lang; stirn = np.clip((np.abs(a) - 0.75) / 0.17, 0, 1)
        u = np.clip(a, -0.92, 0.92) * 7.5 + np.sign(a) * stirn * 2.2 * np.clip(1 - np.abs(p[:, 0]) / dick, 0, 1) + 0.12 * np.sin(p[:, 1] * 19 + a * 9)
        u = u + 0.33 * np.sin(u * 1.9 + 1) + 0.25 * np.sin(u * 0.7) + 32; i = np.floor(u).astype(int)  # ungleich breit
        h = 1 - (0.25 + 0.75 * z[np.round(u).astype(int) % 64, 1]) * (1 - np.abs(np.sin(np.pi * u)) ** 0.9); fein = 0.5 + 0.5 * np.sin(u * 19 + 2 * np.sin(p[:, 1] * 23))
        return h * (0.7 + 0.2 * z[i % 64, 0]) + 0.1 * fein, 0.40 * h + 0.16 * fein + 0.16 * z[i % 64, 0] + 0.28 * np.clip((p[:, 1] - y) / 0.33, 0, 1)
    t, w = zotteln(k, haare, 0.018, farben, 0.6, volk=True); g.form(common(t, lambda p: (y + 0.03 - p[:, 1]) * 0.8), w)
    g.form(common(grow(k, 0.012), lambda p: (p[:, 1] - y - 0.045) * 0.9), GOLDEN); g.huelle(r)


def schirmmuetze(f, stoff=WOLLE_GRAU):
    """Flache Wollmütze aus acht Bahnen mit Knopf und kleinem Schirm aus Leder."""
    g = f["head"]; rand = [(0.585, 0.424, 0.424, 0.14), (0.60, 0.438, 0.438, 0.15), (0.665, 0.440, 0.440, 0.16), (0.68, 0.428, 0.428, 0.16)]
    stueck(g, rand, mit(stoff, labs=stoff.labs * [0.82, 1, 1]), oben=False)
    r = [(0.672, 0.430, 0.430, 0.17), (0.715, 0.500, 0.505, 0.24, 0, -0.01), (0.765, 0.500, 0.505, 0.26, 0, -0.015), (0.825, 0.400, 0.410, 0.26, 0, -0.03), (0.860, 0.22, 0.23, 0.18, 0, -0.04)]
    k = rohrform(r, kappe=0.05, weich=0.05)
    bahn = lambda p: 1 - 0.8 * np.exp(-((np.sin(np.arctan2(p[:, 0], p[:, 2] + 0.03) * 4) * np.sqrt(p[:, 0] ** 2 + (p[:, 2] + 0.03) ** 2) / 4) / 0.007) ** 2)
    g.form(uneven(k, bahn, 0.007), mit(stoff, grain=lambda p: 0.5 + 0.25 * np.sin((p[:, 0] + p[:, 2]) * 150) * np.sin((p[:, 0] - p[:, 2] + p[:, 1]) * 150) + 0.5 * (noise(p, 0.2, 2, seed=5) - 0.5), grain_by=0.22))
    g.huelle(r); g.form(ball((0, 0.858, -0.03), (0.042, 0.022, 0.042)), stoff)
    stueck(g, [(0.565, 0.22, 0.055, 0.05, 0, 0.545), (0.580, 0.29, 0.105, 0.09, 0, 0.515), (0.600, 0.315, 0.090, 0.08, 0, 0.480), (0.630, 0.30, 0.050, 0.05, 0, 0.445)], GURT, oben=False)


# --- Die übrigen Einheiten --------------------------------------------------------------------------------------------

BRUST = [(0.90, 0.394, 0.286, 0.09), (1.08, 0.394, 0.284, 0.10)]                                  # und unter dem Kragen


def spearman():
    """Speerträger: runder Holzschild mit Bronzebuckel, Panzer aus dunklem gehärtetem Leder, Lederhelm mit Bronzespangen. Kittel, Halstuch und das Tuch um den Helm in der Volksfarbe."""
    f = neu(); bronze = mit(BRONZE, metal=0.45)
    for seite, s in SEITEN.items():
        g = f["leg-" + seite]; schuh = stiefel(f, seite, GURT, -0.56, schnur=True); hose, _ = bein(f, seite, WOLLE, seed=14, bund=-0.56)
        r, kittel = schoss(f, seite, VOLK, -0.40, seed=8); g.form(strap(kittel, (0, -0.352, 0), (0, 1, 0), 0.044, 0.008, 0.004), LEIN); bein_huelle(f, seite, schuh, hose[1:2], r)
        f["arm-" + seite].huelle(arm(f, seite, VOLK, ton="braun", kurz=-0.40, rolle=False, seed=6, schiene=HARTLEDER))
    g = f["torso"]; _, hemd = rumpf(f, VOLK, seed=13)
    lagen = [(0.32, 0.420, 0.310, 0.08), (0.335, 0.430, 0.320, 0.09), (0.53, 0.404, 0.294, 0.08), (0.531, 0.422, 0.312, 0.09), (0.74, 0.402, 0.292, 0.09), (0.741, 0.420, 0.310, 0.09), (0.97, 0.402, 0.292, 0.10), (1.10, 0.36, 0.25, 0.10)]
    t = stueck(g, lagen, HARTLEDER, huelle=False, kappe=0.0)
    g.formen([(naht(t, [[(-0.40, y), (0.40, y)]], v, 0.006), FADEN) for y in (0.365, 0.565, 0.775) for v in ("vorn", "hinten")])
    for y in (0.43, 0.635, 0.855):
        for x in (-0.31, 0.31): g.formen([(niete((x, y, 0.302 * d), (0, 0, d), 0.030), bronze) for d in (1, -1)])
    g.form(auflage(t, Flaeche([(0.115 * np.sin(w), 0.855 + 0.115 * np.cos(w)) for w in np.arange(16) * np.pi / 8]), 0.016), bronze)
    g.form(ball((0, 0.855, 0.314), (0.055, 0.055, 0.026)), bronze)
    teilt = lambda u: (u / 0.1325 + 0.5) % 1 - 0.5  # Lederstreifen hängen vom Panzer über den Kittel, außen etwas kürzer
    for v in ("vorn", "hinten", "links", "rechts"):
        g.form(auflage(hemd, lambda a, b: np.maximum(np.abs(teilt(a)) * 0.1325 - 0.058, 0.095 + 0.035 * np.abs(np.round(a / 0.1325)) / 3 - b - 0.035 * np.sqrt(np.clip(1 - (teilt(a) / 0.45) ** 2, 0, 1))), 0.024, v), HARTLEDER)
        achse = (0, 0, 1) if v == "vorn" else (0, 0, -1) if v == "hinten" else (1, 0, 0) if v == "links" else (-1, 0, 0)
        for x in (-0.265, -0.1325, 0.0, 0.1325, 0.265): g.form(niete((x, 0.125, 0.352 * achse[2]) if achse[2] else (0.448 * achse[0], 0.125, x), achse, 0.019), bronze)
    rock(g, (0.30, 0.416, 0.312, 0.09), *lagen[:-1], (1.08, 0.38, 0.27, 0.10), seed=3); halstuch(f, knoten=False)
    gesicht(f, "braun", "#3a2417", "schwarz", nase=1.1, brauenlage=0.0, ohren=False); leder = mit(WILDLEDER, labs=WILDLEDER.labs * [0.72, 1, 1])
    haube(f, leder, dick=0.020, offen=(0.33, -0.2, 0.60)); scheiteltuch(f["head"], helm(f, leder, spangen=bronze), 0.66, 2, False, 0.040); wangenklappen(f, leder, rand=bronze); g = f["head"]
    g.form(naht(grow(rohrform(KOPF), 0.020), [[(0.352 * s, 0.03), (0.352 * s, 0.53)] for s in (1, -1)]), FADEN); g.form(ball((0, 1.0, 0), (0.060, 0.042, 0.060)), bronze)
    wulst = [(0.548, 0.425, 0.425, 0.14), (0.570, 0.466, 0.466, 0.16), (0.650, 0.470, 0.470, 0.17), (0.685, 0.425, 0.425, 0.17)]  # gedrehtes Tuch um den Helm, damit man das Volk auch von oben sieht
    stueck(g, wulst, VOLK, lambda h: lambda s, y: np.abs(np.sin(np.pi * (s * 8 / h + y * 8))) ** 0.7, 0.016, 0.03, weich=0.03, oben=False, unten=False); rundschild(f); return f


def swordsman():
    """Schwertkämpfer: Kettenhemd mit Kettenhaube, Eisenhelm mit Nasenschutz, darüber ein Waffenrock mit kurzen Ärmeln in der Volksfarbe und goldener Borte."""
    f = neu(); netz = lambda h: ketten(h, 0.050)
    for seite, s in SEITEN.items():
        schuh = stiefel(f, seite, STIEFELLEDER, -0.44); hose, _ = bein(f, seite, WOLLE_GRAU, seed=24, bund=-0.44)
        r, _ = schoss(f, seite, KETTE, -0.36, muster=netz, falte=0.008); bein_huelle(f, seite, schuh, [(-0.38, 0.172, 0.182, 0.06)], r)
        f["arm-" + seite].huelle(arm(f, seite, KETTE, STIEFELLEDER, kurz=-0.56, rolle=False, muster=netz, falte=0.008, schiene=GURT, kappe=False))
    g = f["torso"]
    ringe = [(-0.02, 0.440, 0.350, 0.12), (0.045, 0.432, 0.338, 0.12), (0.21, 0.410, 0.300, 0.10), (0.40, 0.392, 0.276, 0.08), (0.90, 0.392, 0.280, 0.09), (1.08, 0.392, 0.276, 0.10), (1.16, 0.372, 0.255, 0.11), (1.20, 0.325, 0.210, 0.11)]
    k = rohrform(ringe); g.form(uneven(k, auf(k, netz(k.halb)), 0.008), KETTE); kette = grow(k, 0.004); g.schatten(box((0, 1.62, 0), (0.40, 0.40, 0.40)))
    fa, fb = falten(k.halb, 0.42, 1.05, 14, 0.045, 0.04, 5), falten(k.halb, 0.42, 0.10, 14, 0.045, 0.04, 6, 0.9); q = auf(k, lambda s, y: np.maximum(fa(s, y), fb(s, y)))
    for v in ("vorn", "hinten"):
        rock_ = [(-0.25, 1.22), (0.25, 1.22), (0.262, 0.42), (0.27, 0.30), (-0.27, 0.30), (-0.262, 0.42)]; g.form(uneven(auflage(kette, Flaeche(rock_), 0.022, v), q, 0.012), VOLK)
        for s in (1, -1): g.form(band(kette, [(0.235 * s, 1.22), (0.243 * s, 0.42), (0.250 * s, 0.30)], 0.038, 0.034, v), GOLDBORTE)
    sonne = abzeichen(kette, 0, 0.80, 0.150, 8, 0.52, 0.036); g.form(sonne, GOLDBORTE); g.form(ball((0, 0.80, 0.318), (0.052, 0.052, 0.020)), GOLDEN)
    g.formen(gurt(grow(kette, 0.022), 0.43, 0.090, 0.020, vorn=0.305))
    rock(g, (0.385, 0.412, 0.310, 0.09), (0.475, 0.412, 0.310, 0.09), (0.476, 0.392, 0.296, 0.08), (0.90, 0.394, 0.298, 0.09), (1.08, 0.394, 0.294, 0.10), seed=4)
    for v in (1, -1):  # unter dem Gürtel hängt der Waffenrock frei über Kette und Beine, in der Mitte unten eingeschnitten
        r = [(-0.115, 0.290, 0.030, 0.012, 0, 0.386 * v), (0.08, 0.284, 0.030, 0.012, 0, 0.356 * v), (0.40, 0.258, 0.026, 0.010, 0, 0.302 * v)]; k = rohrform([(-0.20, *r[0][1:])] + r); vorher = len(g.teile)
        zunge = lambda x: -0.115 + 0.075 * np.clip(1 - np.abs(x) / 0.29, 0, 1); t = uneven(k, auf(k, falten(k.halb, 0.42, -0.2, 16, 0.045, 0.04, 9 + v, 0.95)), 0.010)
        g.form(t, VOLK); g.form(lambda p, k=k: np.maximum(k(p) - 0.015, 0.8 * np.minimum(np.abs(np.abs(p[:, 0]) - 0.262 + 0.03 * np.clip(p[:, 1], 0, 0.4)) - 0.019, p[:, 1] - zunge(p[:, 0]) - 0.052)), GOLDBORTE)
        g.huelle(r, ecke=0, grat=True, oben=False, nur=g.teile[vorher:], biegen=lambda p: p + np.stack([0 * p[..., 0], np.clip(1 - (p[..., 1] + 0.115) / 0.15, 0, 1) * (zunge(p[..., 0]) + 0.115), 0 * p[..., 0]], -1))
    kragen = [(0.97, 0.400, 0.310, 0.12, 0, 0.012), (0.99, 0.430, 0.352, 0.14, 0, 0.018), (1.12, 0.440, 0.396, 0.16, 0, 0.022), (1.22, 0.425, 0.400, 0.16, 0, 0.020), (1.25, 0.400, 0.385, 0.15, 0, 0.016)]
    stueck(g, kragen, KETTE, netz, 0.008); schulterstoff(f, seed=9, rand=GOLDBORTE)
    gesicht(f, "hell", "#4c6e8c", "blond", mund="", nase=1.1, offen=0.94, brauenlage=0.0, ohren=False); schnurrbart(f, "blond", 0.18, 0.045, 0.030)
    mundstrich(f["head"], 0.060, 0.112); haube(f, KETTE, netz, offen=(0.275, 0.045, 0.62))
    scheiteltuch(f["head"], helm(f, BLECH, mit(BRONZE, metal=0.45), nase=True), 0.705, 5, False, 0.042); f["head"].form(ball((0, 0.998, 0), (0.064, 0.036, 0.064)), BLECH); return f  # zwischen den blanken Bügeln liegt Tuch


def archer():
    """Bogenschütze: spitze Kapuze mit gezacktem Schulterkragen in der Volksfarbe, Köcher auf dem Rücken, Wams in Waldgrün und Braun."""
    f = neu(); wams = mit(OLIV, grain=flecken(0.35, 0.05))
    for seite, s in SEITEN.items():
        schuh = schuh_weich(f, seite, GURT, WILDLEDER, -0.52); hose, _ = bein(f, seite, WOLLE, seed=31, bund=-0.52); r, t = schoss(f, seite, wams, -0.35, seed=18)
        f["leg-" + seite].form(strap(t, (0, -0.316, 0), (0, 1, 0), 0.044, 0.008, 0.004), GURT); bein_huelle(f, seite, schuh, hose[1:2], r)
        f["arm-" + seite].huelle(arm(f, seite, LEIN, kurz=-0.56, rolle=False, seed=9, schiene=WILDLEDER, kappe=False))
    g = f["torso"]; ringe, t = rumpf(f, wams, seed=21); g.form(auflage(t, Flaeche([(-0.055, 1.2), (0.055, 1.2), (0.030, 0.62), (-0.030, 0.62)]), 0.005), LEIN)
    g.form(naht(grow(t, 0.004), [[(x * k, y), (-x * k, y - 0.07)] for y, x in ((1.0, 0.075), (0.92, 0.070), (0.84, 0.065), (0.76, 0.060)) for k in (1, -1)], dick=0.008, stich=None), FADEN)
    g.formen(gurt(t, 0.42, 0.085, vorn=0.292)); beutel(g, (-0.33, 0.33, 0.16), WILDLEDER)
    rock(g, (0.385, 0.408, 0.298, 0.09), (0.465, 0.404, 0.294, 0.09), (0.466, 0.386, 0.280, 0.08), *BRUST, seed=5); koecher(f, t, GURT, x=0.06, kipp=-0.72); umhang(f, VOLK, 0.866, seed=4)
    stueck(g, [(1.12, 0.400, 0.300, 0.10, 0, -0.11), (1.20, 0.425, 0.315, 0.10, 0, -0.11), (1.395, 0.425, 0.315, 0.10, 0, -0.11), (1.408, 0.390, 0.280, 0.09, 0, -0.11)], VOLK, unten=False)  # Halsstück der Gugel: unter der Kapuze soll keine Haut hervorschauen, darum ist auch der Kopf unten in Stoff gemalt. Endet unter dem Kragen der Köhlerleute (1,415), sonst flimmert es
    kopf = gesicht(f, "hell", "#5b7a3a", "rot", sommer=True, nase=0.95, brauenlage=-0.2, ohren=False, hut=None)
    f["head"].form(strap(kopf, (0, 0, 0), (0, 1, 0), 0.10, 0.012, 0.005), VOLK); frisur_kurz(f, "rot", seed=8, stirn=0.60, kotelett=0.14, bis=0.82)
    kapuze(f, VOLK, seed=6); return f


def slinger():
    """Schleuderer: heller Kittel, darüber quer der dunkle Riemen mit einem offenen Beutel voller Kiesel. Stirnband mit flatternden Enden und Ärmel in der Volksfarbe, braunes Haar (blondes las sich von oben als Strohhut, schwarzes als grauer Stein)."""
    f = neu()
    for seite, s in SEITEN.items():
        schuh = schuh_weich(f, seite, WILDLEDER, GURT, -0.64); hose, _ = bein(f, seite, WOLLE, seed=104, bund=-0.64); r, t = schoss(f, seite, LEIN, -0.36, seed=88)
        f["leg-" + seite].form(strap(t, (0, -0.322, 0), (0, 1, 0), 0.050, 0.008, 0.004), VOLK); bein_huelle(f, seite, schuh, hose[1:2], r)
        f["arm-" + seite].huelle(arm(f, seite, VOLK, ton="warm", kurz=-0.33, seed=66, schiene=WILDLEDER if s < 0 else None))  # nur der Wurfarm ist gewickelt
    g = f["torso"]; _, t = rumpf(f, LEIN, seed=93); g.form(auflage(t, Flaeche([(-0.095, 1.25), (0.095, 1.25), (0.0, 0.90)]), 0.004), VOLK)
    g.formen([(band(t, [(0.105 * k, 1.25), (0.0, 0.875)], 0.034, 0.012), WOLLE) for k in (1, -1)])
    g.formen(gurt(t, 0.42, 0.085, vorn=0.292, x=-0.14)); rock(g, (0.385, 0.408, 0.298, 0.09), (0.465, 0.404, 0.294, 0.09), (0.466, 0.386, 0.280, 0.08), *BRUST, seed=6)
    for v, k in (("vorn", 1), ("hinten", -1)): g.formen(riemenband(t, [(-0.37 * k, 1.13), (0.0, 0.80), (0.38 * k, 0.45)], 0.105, GURT, 0.030, v))
    vorher = len(g.teile); x, z = 0.170, 0.360; sack = [(0.215, 0.090, 0.040, 0.03, x, z - 0.015), (0.255, 0.170, 0.085, 0.07, x, z), (0.38, 0.196, 0.108, 0.09, x, z + 0.012), (0.49, 0.168, 0.090, 0.07, x, z + 0.004), (0.545, 0.150, 0.080, 0.06, x, z)]
    rand = [(0.545, 0.170, 0.098, 0.07, x, z), (0.560, 0.184, 0.110, 0.08, x, z), (0.600, 0.182, 0.108, 0.08, x, z), (0.615, 0.166, 0.092, 0.07, x, z)]
    stueck(g, sack, WILDLEDER, lambda h: falten(h, 0.55, 0.20, 9, 0.045, 0.05, 5, 1.0), 0.014, huelle=False); stueck(g, rand, GURT, huelle=False); k = rohrform(sack)
    g.form(naht(k, [[(x - 0.14, 0.520), (x + 0.14, 0.520)]], "vorn", 0.006), FADEN); g.form(ball((x, 0.610, z), (0.155, 0.02, 0.085)), DUNKEL); g.huelle(sack + rand); g.huellen[-1].nur = g.teile[vorher:]
    for (a, y, c), r, ton in (((x - 0.090, 0.636, z + 0.014), 0.078, [0.86, 1, 1]), ((x + 0.082, 0.632, z + 0.020), 0.074, [0.66, 1, 1]), ((x + 0.006, 0.668, z - 0.030), 0.076, [0.76, 3.0, 3.4])):  # Kiesel, einer davon rötlich
        stein = g.form(uneven(ball((a, y, c), (r * 1.08, r, r)), lambda p: facets(p, 0.10, 3), 0.006), mit(KIESEL, labs=KIESEL.labs * ton)); g.huelle([(y - r * 0.55, r * 0.92, r * 0.84, r * 0.5, a, c), (y + r * 0.12, r * 1.10, r * 1.02, r * 0.6, a, c), (y + r * 0.72, r * 0.76, r * 0.70, r * 0.4, a, c), (y + r * 1.0, r * 0.28, r * 0.26, r * 0.15, a, c)], ecke=1, unten=False, nur=[stein])
    stueck(g, [(1.05, 0.300, 0.250, 0.12, 0, 0.02), (1.10, 0.330, 0.300, 0.13, 0, 0.012), (1.205, 0.335, 0.310, 0.14, 0, 0.008), (1.225, 0.310, 0.285, 0.13, 0, 0.008)], LEIN, lambda h: stauch(h, 1.08, 1.24, 1.6, 3), 0.008)
    gesicht(f, "warm", "#5d7a4a", "braun", sommer=True, nase=0.95, brauenlage=0.05, ohr=0.095); frisur_kurz(f, "braun", stirn=0.62, kotelett=0.21, seed=16, bis=0.66, ohr=0.095); scheiteltuch(f["head"], maehne(f, "braun", 13, unten=0.02, stirn=0.635, scheitel=-0.15, bis=0.665), 0.665, 5, False); g = f["head"]
    b = [(0.545, 0.428, 0.428, 0.12), (0.557, 0.450, 0.450, 0.13), (0.655, 0.456, 0.456, 0.13), (0.667, 0.438, 0.438, 0.12)]; k = rohrform(b, kappe=0.008); g.form(uneven(k, auf(k, stauch(k.halb, 0.53, 0.69, 1.5, 5)), 0.006), VOLK); g.huelle(b, oben=False)
    schief(g, [(-0.055, 0.035, 0.028, 0.02), (-0.03, 0.058, 0.044, 0.03), (0.03, 0.058, 0.044, 0.03), (0.055, 0.035, 0.028, 0.02)], stelle((0.10, 0.605, -0.485), (1, 0.15, 0), (0, 0, -1)), VOLK, ecke=1)  # Knoten hinten, etwas neben der Mitte
    for a, weg, lang in () if FEIND else ((0.13, (0.42, -0.80, -0.40), 0.40), (0.07, (-0.22, -0.88, -0.34), 0.33)):  # beim Feind stächen sie durch die Haube der Köhlerleute
        schief(g, [(0.0, 0.032, 0.022, 0.012), (0.10, 0.052, 0.016, 0.010), (lang - 0.02, 0.068, 0.013, 0.006), (lang, 0.060, 0.010, 0.004)], stelle((a, 0.60, -0.49), weg, (0, 0.3, -1)), VOLK, lambda h: falten(h, 0.0, lang, 5, 0.02, 0.03, 3, 1.0), 0.007, ecke=0, unten=False)
    return f


def crossbowman():
    """Armbrustschütze: breiter Eisenhut mit Stoffband und Schulterkragen in der Volksfarbe, gesteppte Jacke in Waldgrün, vorn an der Hüfte eine große Bolzentasche."""
    f = neu(); jacke = mit(OLIV, labs=OLIV.labs * [0.94, 1.1, 1.1]); steppen = lambda u, o: lambda h: (lambda s, y, n=round(2 * h / 0.098): np.abs(np.sin(np.pi * n * (s / (2 * h) + 0.5))) ** 0.55 * stufe(y, u, u + 0.05) * stufe(y, o, o - 0.05)); leder = mit(GURT, labs=GURT.labs * [1.12, 1, 1])
    for seite, s in SEITEN.items():
        schuh = stiefel(f, seite, STIEFELLEDER, -0.54); hose, _ = bein(f, seite, WOLLE_GRAU, seed=112, bund=-0.54); r, t = schoss(f, seite, jacke, -0.40, seed=98, muster=steppen(-0.350, 0.3))
        f["leg-" + seite].form(strap(rohrform(r), (0, -0.375, 0), (0, 1, 0), 0.052, 0.012, 0.006), leder); bein_huelle(f, seite, schuh, hose[1:2], r)
        f["arm-" + seite].huelle(arm(f, seite, jacke, GURT, kurz=-0.58, rolle=False, seed=76, muster=steppen(-0.535, -0.02), falte=0.011, schiene=leder, kappe=False))
    g = f["torso"]; ringe = [(-0.02, 0.442, 0.350, 0.12), (0.045, 0.432, 0.338, 0.12), (0.21, 0.410, 0.302, 0.10), (0.40, 0.390, 0.276, 0.08), (0.62, 0.382, 0.274, 0.08), (0.90, 0.392, 0.282, 0.09), (1.08, 0.392, 0.276, 0.10), (1.16, 0.372, 0.255, 0.11), (1.20, 0.325, 0.210, 0.11)]
    k = rohrform(ringe); t = g.form(uneven(k, auf(k, steppen(0.03, 1.10)(k.halb)), 0.012), jacke); g.schatten(box((0, 1.62, 0), (0.40, 0.40, 0.40))); glatt = grow(k, 0.002)
    g.form(band(glatt, [(0.0, 1.2), (0.0, 0.1)], 0.075, 0.014), leder); knoepfe(g, [(0, y, 0.300) for y in (0.54, 0.65, 0.76)], GOLDEN, 0.020)
    g.formen(gurt(glatt, 0.42, 0.095, 0.026, GURT, vorn=0.292, x=0.15)); rock(g, (0.385, 0.412, 0.304, 0.09), (0.470, 0.408, 0.300, 0.09), (0.471, 0.390, 0.288, 0.08), *BRUST, tief=0.016, seed=7)
    umhang(f, VOLK, 0.90, zipfel=False, seed=7); g.form(strap(rohrform([(0.86, 0.430, 0.342, 0.12, 0, 0.005), (1.0, 0.436, 0.356, 0.13, 0, 0.010)]), (0, 0.918, 0), (0, 1, 0), 0.042, 0.012, 0.005), LEIN)
    vorher = len(g.teile); l = stelle((-0.190, 0.02, 0.385), (-0.16, 1.0, 0.05), (-0.18, 0, 1)); m, o = l[0].astype(F), l[1].astype(F); lokal = lambda q: lambda p: q((p - o) @ m)  # Bolzentasche: unten schmal, oben weit offen
    r = [(0.0, 0.082, 0.046, 0.03), (0.02, 0.102, 0.062, 0.04), (0.40, 0.166, 0.090, 0.06), (0.415, 0.186, 0.108, 0.07), (0.485, 0.190, 0.112, 0.07), (0.50, 0.172, 0.094, 0.06)]
    schief(g, r, l, leder, huelle=False); k = rohrform(r); g.form(lokal(strap(k, (0, 0.450, 0), (0, 1, 0), 0.055, 0.010, 0.005)), SCHUERZE); g.form(lokal(strap(k, (0, 0.045, 0), (0, 1, 0), 0.050, 0.010, 0.005)), SCHUERZE)
    g.form(lokal(naht(k, [[(-0.070, 0.11), (-0.112, 0.38)], [(0.070, 0.11), (0.112, 0.38)]], "vorn", 0.007)), FADEN); g.form(lokal(box((0, 0.485, 0), (0.158, 0.022, 0.080), 0.02)), DUNKEL); g.huelle(r, lage=l, nur=g.teile[vorher:])
    for i, (a, c, h, w) in enumerate(((-0.108, 0.010, 0.215, 24), (-0.040, -0.030, 0.265, 68), (0.034, 0.034, 0.225, -18), (0.105, -0.008, 0.245, 40))):  # Bolzen stecken mit den Federn nach oben darin
        q = m @ np.array([np.cos(np.radians(w)), 0, np.sin(np.radians(w))]); schief(g, [(0.0, 0.017, 0.017, 0.012), (h - 0.150, 0.017, 0.017, 0.012), (h - 0.130, 0.058, 0.017, 0.007), (h - 0.035, 0.064, 0.017, 0.007), (h, 0.036, 0.013, 0.006)], stelle(o + m @ np.array([a, 0.48, c]), m[:, 1], np.cross(q, m[:, 1])), (FEDER, GOLDBORTE)[i % 2], ecke=0, unten=False)
    gesicht(f, "hell", "#6b7a86", "kastanie", mund="", nase=1.1, offen=0.92, brauenlage=0.10); frisur_kurz(f, "kastanie", nacken=0.04, kotelett=0.14, seed=22); schnurrbart(f, "kastanie", 0.19, 0.055, 0.030)
    mundstrich(f["head"], 0.055, 0.103, tief=0.015); scheiteltuch(f["head"], eisenhut(f, mit(BLECH, labs=BLECH.labs * [0.80, 1.2, 1.2])), 0.655, 4); f["head"].form(ball((0, 0.985, 0), (0.050, 0.030, 0.050)), GURT); return f


def knight():
    """Ritter: von Kopf bis Fuß in hellem Eisen, geschlossener Topfhelm mit schmalem Sehschlitz, sehr breite Schulterplatten. Wulst um den Helm, Kragen und kurzer Umhang in der Volksfarbe. Kein Kreuz und kein Wappen."""
    f = neu(); netz = lambda h: ketten(h, 0.050); eisen = mit(BLECH, labs=np.array([oklab(rgb(c)) for c in ("#141824", "#343d4e", "#667181", "#949fa9", "#b6bfc6")]), grain_by=0.10, gloss=0.09)  # wenig Glanz: Mit mehr wird der flache Helmdeckel weiß wie Schnee
    for seite, s in SEITEN.items():
        g = f["leg-" + seite]; fuss = [(-1.0, 0.168, 0.226, 0.09, 0, 0.028), (-0.955, 0.186, 0.246, 0.10, 0, 0.032), (-0.90, 0.184, 0.238, 0.11, 0, 0.026), (-0.84, 0.172, 0.200, 0.09, 0, 0.004)]
        t = g.form(rille(rohrform(fuss), [[(-0.22, y), (0, y + 0.018), (0.22, y)] for y in (-0.955, -0.905)], "vorn", 0.016, 0.010), eisen)  # geschobener Schuh
        schiene = [(-0.87, 0.184, 0.206, 0.09, 0, 0.004), (-0.85, 0.196, 0.220, 0.10, 0, 0.006), (-0.62, 0.202, 0.216, 0.10), (-0.50, 0.200, 0.216, 0.09, 0, 0.004), (-0.48, 0.188, 0.204, 0.08, 0, 0.004)]
        t = stueck(g, schiene, eisen, huelle=False); g.form(rille(t, [[(0, -0.85), (0, -0.50)]], "vorn", 0.034, -0.015), eisen); g.formen([(strap(t, (0, y, 0), (0, 1, 0), 0.034, 0.009, 0.004), GOLDEN) for y in (-0.832, -0.502)])
        k = rohrform([(-0.52, 0.172, 0.184, 0.07), (-0.30, 0.180, 0.194, 0.07)]); g.form(uneven(k, auf(k, netz(k.halb)), 0.008), KETTE); knie = [(-0.52, 0.070, 0.030, 0.03, 0, 0.180), (-0.47, 0.128, 0.066, 0.05, 0, 0.180), (-0.38, 0.126, 0.064, 0.05, 0, 0.180), (-0.33, 0.066, 0.028, 0.02, 0, 0.180)]
        stueck(g, knie, eisen, kappe=0.02, ecke=1); g.form(niete((0, -0.425, 0.246), radius=0.028), GOLDEN); r, _ = schoss(f, seite, KETTE, -0.36, muster=netz, falte=0.008); glatt = rohrform(r)
        g.formen([(lambda p, y=y: np.maximum(glatt(p) - 0.003 - 0.015 * np.clip((y - p[:, 1]) / 0.085, 0, 1), np.abs(p[:, 1] - y + 0.0425) - 0.0425), eisen) for y in (0.02, -0.05, -0.12, -0.19)])  # Reifen wie am Bauch, die Kette kommt erst darunter: In der Kampfhaltung schaut der Schenkel durch die Bauchreifen
        bein_huelle(f, seite, fuss, schiene, [(-0.38, 0.180, 0.194, 0.07)], r)
        a = arm(f, seite, KETTE, GURT, kurz=-0.44, rolle=False, muster=netz, falte=0.008, kappe=False); g = f["arm-" + seite]; m = 0.205 * s
        w = [(-0.81, 0.166, 0.176, 0.08, m), (-0.79, 0.184, 0.194, 0.09, m), (-0.66, 0.166, 0.176, 0.08, m), (-0.48, 0.186, 0.196, 0.09, m), (-0.46, 0.172, 0.182, 0.08, m)]; t = stueck(g, w, eisen, huelle=False)
        g.formen([(strap(t, (m, y, 0), (0, 1, 0), 0.030, 0.009, 0.004), GOLDEN) for y in (-0.775, -0.485)]); g.huelle(a[:4] + w + a[-5:]); platte = schulterplatte(f, seite, eisen, GOLDEN, 1.20)
        streif = lambda breit, hoch, platte=platte, m=m + 0.012 * s: lambda p: np.maximum(np.maximum(platte(p) - hoch, np.abs(p[:, 0] - m) - breit), -0.130 - p[:, 1])  # Streifen in der Volksfarbe über beide Schultern: Von oben ist ein Ritter sonst nur grau, ob Freund oder Feind
        g.form(streif(0.098, 0.006), GOLDEN); g.form(streif(0.080, 0.010), VOLK)
    g = f["torso"]; bauch = [(0.14, 0.408, 0.300, 0.08), (0.44, 0.392, 0.284, 0.08)]; k = rohrform(bauch); g.form(k, eisen); g.schatten(box((0, 1.62, 0), (0.42, 0.42, 0.42)))
    for i, y in enumerate((0.385, 0.318, 0.248, 0.175, 0.100)): g.form(rohrform([(y - 0.090, 0.420 + 0.007 * i, 0.314 + 0.011 * i, 0.10), (y, 0.402 + 0.006 * i, 0.294 + 0.010 * i, 0.10)]), eisen)  # Bauchreifen, jeder über dem nächsten, unten über die Oberschenkel ausgestellt
    g.form(strap(rohrform([(-0.05, 0.450, 0.362, 0.10), (0.10, 0.440, 0.348, 0.10)]), (0, 0.030, 0), (0, 1, 0), 0.024, 0.010, 0.004), GOLDEN)
    brust = [(0.40, 0.398, 0.296, 0.10), (0.46, 0.396, 0.306, 0.11), (0.72, 0.408, 0.344, 0.14), (0.92, 0.406, 0.336, 0.15), (1.08, 0.392, 0.292, 0.14), (1.18, 0.350, 0.240, 0.12)]; t = rohrform(brust, kappe=0.03, weich=0.03)
    g.form(rille(t, [[(0, 1.12), (0, 0.42)]], "vorn", 0.050, -0.018), eisen); g.formen([(band(t, [(-0.40, 1.02), (0.0, 0.955), (0.40, 1.02)], 0.040, 0.014, v), GOLDEN) for v in ("vorn", "hinten")]); g.formen(gurt(t, 0.425, 0.080, 0.024, GURT, vorn=0.306))
    g.formen([(niete((x, y, z), (0, 0, 1), 0.020), GOLDEN) for x, y, z in ((-0.31, 0.885, 0.330), (0.31, 0.885, 0.330), (-0.30, 0.545, 0.318), (0.30, 0.545, 0.318))]); g.huelle([(0.012, 0.450, 0.360, 0.11), (0.16, 0.436, 0.336, 0.10), (0.30, 0.422, 0.316, 0.09), (0.385, 0.418, 0.322, 0.10), (0.465, 0.416, 0.326, 0.11), (0.466, 0.398, 0.308, 0.11)] + brust[2:5])
    t = stueck(g, [(0.255, 0.420, 0.026, 0.02, 0, -0.488), (0.55, 0.408, 0.028, 0.02, 0, -0.444), (0.85, 0.396, 0.028, 0.02, 0, -0.418), (1.17, 0.366, 0.026, 0.02, 0, -0.404)], VOLK, lambda h: falten(h, 1.30, 0.05, 13, 0.060, 0.05, 47, 1.0), 0.018, ecke=0, oben=False); borte(g, t, 0.290, 0.045)
    stueck(g, [(1.070, 0.425, 0.392, 0.15, 0, 0.0), (1.095, 0.452, 0.436, 0.16, 0, -0.006), (1.20, 0.446, 0.434, 0.17, 0, -0.004), (1.255, 0.405, 0.392, 0.15, 0, 0.004)], VOLK, lambda h: stauch(h, 1.06, 1.27, 2.4, 19), 0.014, 0.015, unten=False)
    g.formen([(ball((0.17 * k, 1.115, 0.425), (0.050, 0.050, 0.026)), GOLDEN) for k in (1, -1)]); g.form(tube(curve([(-0.17, 1.10, 0.445), (0, 1.055, 0.452), (0.17, 1.10, 0.445)], False, 4), 0.014), GOLDEN)  # Spange des Umhangs
    g = f["head"]; topf = [(0.0, 0.372, 0.382, 0.16), (0.015, 0.396, 0.408, 0.17), (0.20, 0.426, 0.446, 0.19), (0.42, 0.440, 0.464, 0.21), (0.62, 0.438, 0.458, 0.21), (0.80, 0.415, 0.428, 0.22), (0.92, 0.345, 0.352, 0.21), (0.965, 0.22, 0.22, 0.15), (0.98, 0.08, 0.08, 0.06)]
    k = rohrform(topf, kappe=0.02, weich=0.035); schlitz = box((0, 0.425, 0.42), (0.315, 0.036, 0.20), 0.016); atem = union(*[box((x, y, 0.44), (0.017, 0.036, 0.20), 0.012) for x, y in ((-0.105, 0.225), (-0.175, 0.235), (-0.245, 0.245), (-0.140, 0.120), (-0.210, 0.130), (0.105, 0.225), (0.175, 0.235))])  # Luftlöcher, links mehr als rechts
    helm_ = cut(rille(k, [[(0, 0.33), (0, 0.02)]], "vorn", 0.050, -0.018), union(schlitz, atem)); g.form(helm_, eisen); g.form(cut(strap(k, (0, 0.425, 0), (0, 1, 0), 0.150, 0.016, 0.006), schlitz), GOLDEN); g.form(strap(k, (0, 0.030, 0), (0, 1, 0), 0.040, 0.010, 0.004), GOLDEN)
    g.form(grow(rohrform(topf[1:7]), -0.045), DUNKEL); g.formen([(niete((0.462 * k, 0.425, z), (k, 0, 0), 0.022), eisen) for k in (1, -1) for z in (-0.22, 0.0, 0.22)])
    for s in (1, -1):  # im Schlitz sieht man die Augen
        x = 0.150 * s; blick = (lambda t, s=s, x=x: lambda p: np.maximum(t(p), (p[:, 1] - 0.430 - 0.34 * (p[:, 0] - x) * s) * 0.9)) if FEIND else (lambda t: t); g.form(blick(ball((x, 0.424, 0.424), (0.076, 0.034, 0.014))), WEISS); g.form(blick(ball((x - 0.004 * s, 0.426, 0.432), (0.030, 0.036, 0.012))), PUPILLE); g.form(ball((x - 0.016, 0.440, 0.444), (0.009, 0.009, 0.005)), GLANZ)
    g.huelle(topf, ecke=2); wulst = [(0.735, 0.432, 0.448, 0.20), (0.755, 0.474, 0.490, 0.22), (0.835, 0.470, 0.484, 0.23), (0.875, 0.400, 0.412, 0.21)]
    stueck(g, wulst, VOLK, lambda h: lambda s, y: np.abs(np.sin(np.pi * (s * 8 / h + y * 8))) ** 0.7, 0.016, 0.03, weich=0.03, huelle=False); g.huelle(wulst + [(0.840, 0.345, 0.357, 0.20)], oben=False, unten=False)  # innen bis in den Helm hinunter, sonst sieht man von oben durch den Spalt auf den Boden
    scheiteltuch(g, k, 0.80, 2, False, quer=True); l = stelle((0, 0, 0), (0, 0, 1), (0, 1, 0)); m = l[0].astype(F); vorher = len(g.teile)  # gelegte Decke zwischen Wulst und Helmgrat, alles unter dem Wulst bleibt blankes Eisen
    r = [(z, b, 0.028, 0.018, 0, y) for z, b, y in ((-0.420, 0.030, 0.812), (-0.350, 0.040, 0.915), (-0.215, 0.047, 0.961), (0.0, 0.050, 0.977), (0.215, 0.047, 0.961), (0.350, 0.040, 0.915), (0.420, 0.030, 0.812))]; kamm = rohrform(r, weich=0.03); g.form(lambda p: kamm(p @ m), eisen)
    g.formen([(niete((0, y, z), (0, 1, z), 0.020), GOLDEN) for z, y in ((-0.215, 0.990), (0.0, 1.005), (0.215, 0.990))]); g.huelle(r, lage=l, nur=g.teile[vorher:]); return f


def pistoleer():
    """Pistolenschütze: Zweispitz mit Kokarde, langer Rock in der Volksfarbe mit hellen Aufschlägen, weißer Schulterriemen, gezwirbelter Schnurrbart."""
    f = neu(); riemen = werk(["#6a5a58", "#a89a8c", "#dcd0ba", "#f7efdd", "#fffdf4"], grain_by=0.06)
    for seite, s in SEITEN.items():
        g = f["leg-" + seite]; schuh = stiefel(f, seite, STIEFELLEDER, -0.38); hose, _ = bein(f, seite, LEIN, seed=42, bund=-0.38)
        r2, t = schoss(f, seite, VOLK, -0.52, 0.004, seed=28, offen=0.34)
        bein_huelle(f, seite, schuh[:5], [(-0.62, 0.172, 0.190, 0.08)], r2); a = arm(f, seite, VOLK, kurz=-0.76, rolle=False, seed=16, kappe=GOLDBORTE); g = f["arm-" + seite]; m = 0.205 * s
        stulpe = [(-0.80, 0.176, 0.186, 0.08, m), (-0.785, 0.192, 0.202, 0.09, m), (-0.62, 0.198, 0.208, 0.09, m), (-0.605, 0.184, 0.194, 0.08, m)]
        stueck(g, stulpe, LEIN, lambda h: stauch(h, -0.82, -0.6, 1.4, 3), 0.007, huelle=False)
        knoepfe(g, [(m + x * s, -0.695, 0.208) for x in (-0.09, 0.0, 0.09)], GOLDEN, 0.021); g.huelle(a[:4] + stulpe + a[-5:])
    g = f["torso"]; _, t = rumpf(f, VOLK, seed=33)
    g.form(auflage(t, Flaeche([(-0.13, 1.22), (0.13, 1.22), (0.10, 0.60), (0.185, -0.1), (-0.185, -0.1), (-0.10, 0.60)]), 0.004), LEIN)
    knoepfe(g, [(0, y, 0.288) for y in (0.52, 0.62, 0.72)], GOLDEN, 0.017)
    for s in (1, -1):
        g.form(auflage(t, Flaeche([(0.115 * s, 1.18), (0.255 * s, 1.10), (0.225 * s, 0.86), (0.105 * s, 0.58), (0.085 * s, 0.60)]), 0.022), LEIN)
        knoepfe(g, [(0.205 * s, 1.03, 0.305), (0.185 * s, 0.90, 0.305), (0.145 * s, 0.77, 0.305)], GOLDEN, 0.020)
    g.formen(riemenband(t, [(0.34, 1.10), (0.0, 0.70), (-0.36, 0.34)], 0.085, riemen, 0.034, bis=1.05) + riemenband(t, [(-0.34, 1.10), (0.0, 0.70), (0.36, 0.34)], 0.085, riemen, 0.034, "hinten", bis=1.05))
    g.form(auflage(t, rechteck(0.02, 0.725, 0.058, 0.050, 0.012), 0.046), GOLDEN); g.formen(gurt(t, 0.36, 0.080, 0.026, STIEFELLEDER, vorn=0.292))
    beutel(g, (-0.32, 0.27, 0.17), STIEFELLEDER)
    rock(g, (0.32, 0.410, 0.302, 0.09), (0.405, 0.406, 0.300, 0.09), (0.45, 0.392, 0.292, 0.08), *BRUST, seed=15, saum=[(0.05, 0.408, 0.304, 0.11), (0.21, 0.406, 0.300, 0.10)])
    g.form(auflage(t, rechteck(0, 0.12, 0.24, 0.20), 0.006), mit(LEIN, glow=0.40))  # zwischen den Schößen läge die helle Weste sonst in braunem Schatten
    vorher = len(g.teile); rockschoss(g, VOLK, LEIN, 0.335, -0.31, (0.085, 0.215), 4); g.huellen[-1].nur = g.teile[vorher:]
    kragen = [(1.05, 0.300, 0.250, 0.12, 0, 0.03), (1.10, 0.330, 0.330, 0.13, 0, 0.02), (1.215, 0.345, 0.352, 0.14, 0, 0.010), (1.24, 0.325, 0.332, 0.13, 0, 0.010)]
    stueck(g, kragen, VOLK)
    tuch = rohrform([(0.985, 0.045, 0.012, 0.01, 0, 0.325), (1.03, 0.080, 0.024, 0.02, 0, 0.345), (1.10, 0.060, 0.034, 0.02, 0, 0.362), (1.21, 0.105, 0.040, 0.03, 0, 0.355)], kappe=0.01)
    g.form(uneven(tuch, auf(tuch, falten(tuch.halb, 1.2, 0.95, 7, 0.02, 0.03, 5, 1.0)), 0.009), FEDER)
    gesicht(f, "hell", "#4a3a2a", "schwarz", nase=1.15, offen=0.92, brauenlage=0.1); frisur_kurz(f, "schwarz", nacken=0.03, kotelett=0.20, seed=12)
    schnurrbart(f, "schwarz", 0.20, -0.075, 0.027, 0.200); zopf(f, "schwarz", [(0, 0.16, -0.44), (0, 0.0, -0.47), (0, -0.16, -0.46)], 0.062); zweispitz(f); return f


def machine_gunner():
    """MG-Schütze: breiter Stahlhelm, zwei gekreuzte Patronengurte aus Messing über dem Mantel in der Volksfarbe, Lederhandschuhe."""
    f = neu()
    for seite, s in SEITEN.items():
        g = f["leg-" + seite]; schuh = stiefel(f, seite, STIEFELLEDER, -0.62, schnur=True); hose, _ = bein(f, seite, WOLLE_GRAU, seed=52, bund=-0.62)
        wickel = [(-0.60, 0.166, 0.176, 0.07), (-0.585, 0.176, 0.186, 0.08), (-0.40, 0.180, 0.190, 0.08), (-0.385, 0.170, 0.180, 0.07)]
        stueck(g, wickel, WOLLE, lambda h: stauch(h, -0.63, -0.37, 3.6, 7 + s), 0.012, huelle=False); r2, t = schoss(f, seite, VOLK, -0.46, 0.030, seed=38, offen=0.10)
        bein_huelle(f, seite, schuh, wickel[:3], r2); a = arm(f, seite, VOLK, STIEFELLEDER, kurz=-0.60, rolle=False, seed=26, kappe=mit(VOLK, labs=VOLK.labs * [0.86, 1, 1])); g = f["arm-" + seite]; m = 0.205 * s
        stulpe = [(-0.80, 0.150, 0.160, 0.07, m), (-0.62, 0.196, 0.206, 0.09, m), (-0.56, 0.206, 0.216, 0.09, m), (-0.55, 0.190, 0.200, 0.08, m)]
        q = stueck(g, stulpe, STIEFELLEDER, huelle=False); g.form(naht(q, [[(m - 0.2, -0.585), (m + 0.2, -0.585)]]), FADEN); g.huelle(a[:4] + stulpe + a[-5:])
    g = f["torso"]; _, t = rumpf(f, VOLK, seed=43, falte=0.012)
    g.form(rille(auflage(t, Flaeche([(-0.19, 1.2), (0.19, 1.2), (0.165, -0.1), (-0.165, -0.1)]), 0.010), [[(0.0, 1.2), (0.0, -0.1)]], breit=0.010, tief=0.006), VOLK)
    patronen(g, t, (-0.37, 1.16), (0.36, 0.44)); patronen(g, t, (0.37, 1.16), (-0.36, 0.44), dick=0.050)
    g.formen(riemenband(t, [(-0.37, 1.16), (0.36, 0.44)], 0.10, GURT, 0.024, "hinten", bis=1.03) + riemenband(t, [(0.37, 1.16), (-0.36, 0.44)], 0.10, GURT, 0.040, "hinten", bis=1.03))
    g.formen(gurt(t, 0.40, 0.095, 0.030, GURT, vorn=0.296)); beutel(g, (0.33, 0.326, 0.16), GURT); beutel(g, (-0.33, 0.326, 0.16), GURT)
    rock(g, (0.35, 0.414, 0.306, 0.09), (0.45, 0.412, 0.306, 0.09), (0.46, 0.394, 0.296, 0.08), (0.90, 0.396, 0.302, 0.09), (1.08, 0.394, 0.298, 0.10), seed=16)
    kragen = [(1.03, 0.330, 0.260, 0.12, 0, 0.03), (1.07, 0.375, 0.345, 0.14, 0, 0.02), (1.20, 0.395, 0.375, 0.15, 0, 0.015), (1.235, 0.370, 0.350, 0.14, 0, 0.015)]
    stueck(g, kragen, mit(VOLK, labs=VOLK.labs * [0.86, 1, 1]))
    g.formen([(auflage(rohrform(kragen), rechteck(0.115 * s, 1.135, 0.060, 0.036, 0.008), 0.014), GOLDBORTE) for s in (1, -1)])
    gesicht(f, "warm", "#5a4a3a", "braun", nase=1.35, offen=0.88, brauenlage=-0.10, buschig=1.4); frisur_kurz(f, "braun", nacken=0.05, kotelett=0.24, seed=14)
    schnurrbart(f, "braun", 0.21, 0.065, 0.042, 0.195)
    t = eisenhut(f); scheiteltuch(f["head"], t, 0.665, 11, False); f["head"].form(strap(grow(t, 0.024), (0, 0.690, 0), (0, 1, 0), 0.066, 0.020, 0.006), GURT); return f  # Stoffbezug, von einem Lederband gehalten: Die Krempe bleibt Stahl


def rocketeer():
    """Raketenschütze: zwei Raketen im Tragegestell auf dem Rücken, Schutzbrille auf der Lederkappe, dicke Schürze und lange Handschuhe gegen das Feuer. Jacke in der Volksfarbe."""
    f = neu()
    for seite, s in SEITEN.items():
        schuh = stiefel(f, seite, GURT, -0.56); ringe, k = bein(f, seite, mit(WOLLE_GRAU, labs=WOLLE_GRAU.labs * [0.86, 1, 1]), seed=64, bund=-0.56); g = f["leg-" + seite]
        g.form(auflage(k, rechteck(-0.075 * s, -0.10, 0.12, 0.29, 0.03), 0.026), STIEFELLEDER)  # im Stehen verdeckt, siehe Sammler
        bein_huelle(f, seite, schuh, [(-0.54, 0.170, 0.180, 0.06), (-0.425, 0.172, 0.182, 0.06), (-0.42, 0.176, 0.197, 0.05, 0.004 * s, 0.012), (0.0, 0.184, 0.207, 0.05, 0, 0.010)])
        a = arm(f, seite, VOLK, GURT, kurz=-0.44, rolle=False, seed=36); g = f["arm-" + seite]; m = 0.205 * s
        stulpe = [(-0.80, 0.150, 0.160, 0.07, m), (-0.60, 0.176, 0.186, 0.08, m), (-0.44, 0.200, 0.210, 0.09, m), (-0.40, 0.204, 0.214, 0.09, m), (-0.39, 0.188, 0.198, 0.08, m)]
        q = stueck(g, stulpe, GURT, lambda h: stauch(h, -0.82, -0.50, 2.4, 4 + s), 0.009, huelle=False); g.form(strap(q, (m, -0.425, 0), (0, 1, 0), 0.055, 0.012, 0.005), SCHUERZE)
        g.huelle(a[:4] + stulpe + a[-5:])
    g = f["torso"]; _, t = rumpf(f, VOLK, seed=53); form = [(-0.215, 1.02), (0.215, 1.02), (0.25, 0.88), (0.325, 0.64), (0.338, 0.32), (-0.338, 0.32), (-0.325, 0.64), (-0.25, 0.88)]
    g.form(auflage(t, Flaeche(form), 0.026), STIEFELLEDER)
    g.form(naht(grow(t, 0.026), [[(0.306, 0.44), (0.295, 0.64), (0.222, 0.875), (0.185, 0.992), (-0.185, 0.992), (-0.222, 0.875), (-0.295, 0.64), (-0.306, 0.44)]]), FADEN); schuerze(g, STIEFELLEDER, -0.145, 0.340, seed=7)
    for s in (1, -1):
        g.formen(riemenband(t, [(0.18 * s, 0.98), (0.215 * s, 1.10), (0.25 * s, 1.25)], 0.090, GURT, 0.034)); g.form(schulterband(t, 0.25 * s, 0.090, 0.024), GURT)
        g.form(band(t, [(0.25 * s, 1.2), (0.25 * s, 0.86)], 0.090, 0.024, "hinten"), GURT); g.form(auflage(t, rechteck(0.183 * s, 0.965, 0.052, 0.040, 0.010), 0.046), GOLDEN)
        g.form(auflage(t, rechteck(0.183 * s, 0.965, 0.026, 0.018, 0.005), 0.050), GURT)
    tasche = grow(t, 0.026); g.form(auflage(tasche, rechteck(0.0, 0.66, 0.17, 0.095, 0.02), 0.022), mit(STIEFELLEDER, labs=STIEFELLEDER.labs * [1.12, 1, 1]))
    for i, x in enumerate((-0.10, -0.035, 0.03, 0.10)):
        g.form(rod((x, 0.70, 0.330), (x * 1.04, 0.835 - 0.02 * (i % 2), 0.334), 0.022), mit(LEIN, second=ROT.labs, where=lambda p: (p[:, 1] > 0.805).astype(float)))
        g.form(rod((x * 1.04, 0.85 - 0.02 * (i % 2), 0.334), (x * 1.04 + 0.018, 0.895, 0.338), 0.006), FADEN)  # Zünder
    g.form(auflage(tasche, rechteck(0.0, 0.735, 0.178, 0.022, 0.008), 0.040), GURT); g.formen(gurt(t, 0.43, 0.085, 0.036, vorn=0.292))
    rock(g, (0.385, 0.396, 0.298, 0.08), (0.386, 0.414, 0.308, 0.09), (0.475, 0.410, 0.306, 0.09), (0.476, 0.388, 0.292, 0.08), (0.90, 0.394, 0.292, 0.09), (1.08, 0.394, 0.284, 0.10), seed=11)
    raketen(f); halstuch(f, seed=3); gesicht(f, "dunkel", "#3a2415", "schwarz", nase=1.15, offen=1.06, brauenlage=-0.35, ohren=False)
    leder = mit(SCHUERZE, labs=SCHUERZE.labs * [0.64, 1, 1])
    frisur_kurz(f, "schwarz", nacken=0.0, kotelett=0.12, seed=19, bis=0.5); vorn_ = haube(Attrappe(), leder, dick=0.034, offen=(0.30, -0.2, 0.585)); g = f["head"]
    g.form(common(vorn_, lambda p: 0.44 - 0.42 * np.clip((p[:, 2] + 0.02) / 0.10, 0, 1) - p[:, 1]), leder)  # vorn bis unters Kinn, hinten nur bis zum Nackenschutz
    schutz = [(0.375, 0.300, 0.026, 0.02, 0, -0.502), (0.405, 0.372, 0.034, 0.03, 0, -0.488), (0.500, 0.385, 0.036, 0.03, 0, -0.448), (0.570, 0.340, 0.030, 0.03, 0, -0.420)]; bogen_ = lambda p, k=1: p + np.stack([0 * p[..., 0], k * 0.40 * p[..., 0] ** 2, k * 0.42 * p[..., 0] ** 2], -1).astype(p.dtype)
    q = rohrform(schutz); lasche = lambda p: np.maximum(q(bogen_(p, -1)), p[:, 1] - 0.550) * 0.85; vorher = len(g.teile); g.form(lasche, leder)  # kurzer runder Nackenschutz, die untere Hälfte des Hinterkopfs ist Haar: Bis in den Nacken und mit einer Naht in der Mitte sah er aus wie eine Truhe mit zwei Türen
    g.form(lambda p: np.maximum(np.maximum(lasche(p) - 0.005, np.abs(bogen_(p, -1)[:, 1] - 0.418) - 0.0065), np.abs((p[:, 0] / 0.05) % 1 - 0.5) * 0.05 - 0.016), FADEN)
    g.huelle(schutz, ecke=1, grat=True, biegen=bogen_, nur=g.teile[vorher:]); fransen(g, 0.31, -0.426, "schwarz", 19, 6, 0.29, (0.12, 0.25))  # darunter fällt das Haar heraus
    for s in (1, -1): g.form(naht(rohrform(KOPF, mehr=0.034), [curve([(0.33 * s, 0.05), (0.325 * s, 0.48), (0.22 * s, 0.625), (0.0, 0.632)], False, 5)]), FADEN)
    kappe = stueck(g, [(0.575, 0.388, 0.388, 0.12), (0.600, 0.434, 0.434, 0.14), (0.74, 0.428, 0.428, 0.17), (0.84, 0.355, 0.355, 0.20), (0.885, 0.22, 0.22, 0.17)], VOLK, lambda h: falten(h, 0.93, 0.66, 13, 0.055, 0.05, 23, 1.0), 0.013, 0.03, weich=0.045)  # oben Stoff mit Lederstreifen, die Klappen sind Leder
    g.form(strap(kappe, (0, 0.728, 0), (0, 1, 0), 0.026, 0.014, 0.006), leder)
    g.form(lambda p: np.maximum(np.maximum(kappe(p) - 0.013, np.abs(p[:, 0]) - 0.040), 0.71 - p[:, 1]), GURT)
    for x in (-0.028, 0.028): g.form(lambda p, x=x: np.maximum(np.sqrt((kappe(p) - 0.014) ** 2 + (p[:, 0] - x) ** 2) - 0.0055, 0.71 - p[:, 1]), FADEN)
    wangenklappen(f, leder, 0.10, GOLDEN); brille(f); return f


def leader():
    """Anführer: goldene Krone, schwerer Mantel in der Volksfarbe mit weißem Pelzkragen und Goldborten, grauer Bart."""
    f = neu()
    for seite, s in SEITEN.items():
        g = f["leg-" + seite]; schuh = stiefel(f, seite, WILDLEDER, -0.50, fellrand=False)
        g.form(common(strap(rohrform(schuh[-3:]), (0, -0.525, 0), (0, 1, 0), 0.035, 0.010, 0.005), lambda p: 0.10 - p[:, 2]), GOLDBORTE); hose, _ = bein(f, seite, WOLLE, seed=72, bund=-0.50)
        _, innen = schoss(f, seite, LEIN, -0.40, -0.030, seed=58); borte(g, common(innen, lambda p: -p[:, 2]), -0.350, 0.060)
        r2, t = schoss(f, seite, VOLK, -0.66, 0.044, seed=48, offen=0.27)
        k = rohrform(r2); keil = [((-0.19 + 0.27 * 0.35) * s, 0.05), ((-0.19 + 0.27 * 0.99) * s, -0.70)]
        g.form(common(band(k, keil, 0.055, 0.014), lambda p: -0.655 - p[:, 1]), GOLDBORTE); g.form(strap(t, (0, -0.615, 0), (0, 1, 0), 0.060, 0.012, 0.005), GOLDBORTE)
        bein_huelle(f, seite, schuh[:5], [(-0.68, 0.172, 0.190, 0.08)], r2)
        a = arm(f, seite, VOLK, ton="warm", kurz=-0.70, rolle=False, seed=46, kappe=False); g = f["arm-" + seite]; m = 0.205 * s
        stulpe = [(-0.76, 0.150, 0.160, 0.07, m), (-0.74, 0.186, 0.196, 0.09, m), (-0.62, 0.194, 0.204, 0.09, m), (-0.59, 0.176, 0.186, 0.08, m)]
        k = rohrform(stulpe, kappe=0.02, bogen=True); g.formen([fell(k, HERMELIN, 5 + s, None, gross=0.13, hoch=0.013, ton=0.5)])
        g.form(strap(rohrform(a[-5:]), (m, -0.555, 0), (0, 1, 0), 0.045, 0.012, 0.005), GOLDBORTE); g.huelle(a[:3] + [(-0.77, 0.126, 0.136, 0.06, m)] + stulpe + a[-5:])
    g = f["torso"]; _, t = rumpf(f, VOLK, seed=63, falte=0.015, kopf=0.33); g.form(auflage(t, Flaeche([(-0.17, 1.22), (0.17, 1.22), (0.115, -0.1), (-0.115, -0.1)]), 0.006), LEIN)
    [g.form(band(t, [(0.175 * s, 1.22), (0.120 * s, -0.1)], 0.052, 0.020), GOLDBORTE) for s in (1, -1)]; g.form(strap(common(t, lambda p: np.minimum(0.125 - np.abs(p[:, 0]), p[:, 2])), (0, 0.098, 0), (0, 1, 0), 0.045, 0.014, 0.006), GOLDBORTE)
    g.formen(gurt(t, 0.42, 0.105, 0.026, GURT, None))
    g.form(auflage(t, Flaeche([(0.088 * np.sin(w), 0.42 + 0.072 * np.cos(w)) for w in np.arange(16) * np.pi / 8]), 0.044), GOLDEN)
    g.form(ball((0, 0.42, 0.318), (0.045, 0.036, 0.020)), werk(["#3a0510", "#8a0f1e", "#d32a2c", "#ff7a5c", "#ffe0c8"], gloss=0.9, tight=22, grain=None))
    rock(g, (0.365, 0.412, 0.302, 0.09), (0.475, 0.408, 0.300, 0.09), (0.476, 0.390, 0.284, 0.08), *BRUST, seed=17)
    kragen = [(0.86, 0.405, 0.296, 0.12, 0, 0.004), (0.90, 0.446, 0.346, 0.14, 0, -0.002), (1.06, 0.480, 0.400, 0.17, 0, -0.006), (1.19, 0.474, 0.405, 0.18, 0, -0.010), (1.255, 0.43, 0.384, 0.16, 0, -0.004)]  # vorn dünner, siehe Keulenkämpfer
    k = rohrform(kragen, kappe=0.03, bogen=True); t2, w = fell(k, HERMELIN, 14, k.von + 0.02, 0.07, 0.17, 0.016, 0.5); g.form(t2, w); g.huelle(kragen)
    schweif = [(-0.36, 1.13), (-0.21, 1.02), (0.21, 1.02), (0.36, 1.13), (-0.40, 0.99), (0.40, 0.99)]  # dunkle Schwänzchen im Hermelin, vorn und hinten
    g.formen([(auflage(k, Flaeche(curve([(x - 0.020, y + 0.035), (x + 0.020, y + 0.035), (x + 0.016, y - 0.015), (x + 0.004, y - 0.060), (x - 0.012, y - 0.020)], steps=3)), 0.028, v), DUNKEL) for x, y in schweif for v in ("vorn", "hinten")])
    for seite, s in SEITEN.items():  # auch der Pelz auf den Schultern dreht sich mit dem Arm (siehe schulterstoff)
        g = f["arm-" + seite]; m = 0.205 * s; q = [(-0.17, 0.206, 0.214, 0.08, m + 0.010 * s), (-0.13, 0.228, 0.236, 0.09, m + 0.014 * s), (-0.01, 0.222, 0.226, 0.10, m + 0.012 * s), (0.055, 0.198, 0.202, 0.09, m + 0.006 * s), (0.100, 0.160, 0.164, 0.08, m), (0.120, 0.120, 0.124, 0.06, m)]
        k = rohrform(q, kappe=0.02, bogen=True); g.formen([fell(k, HERMELIN, 31 + s, k.von, 0.07, 0.17, 0.016, 0.5)]); g.huelle(q)
    gesicht(f, "warm", "#4a5a6a", "grau", mund="", nase=1.25, offen=0.90, brauenlage=0.0, buschig=1.4, ohren=False, hut=0.64)
    maehne(f, "grau", 9, unten=-0.006, schopf=False, oben=0.66, aus=0.04)
    bart(f, "grau", -0.22, 0.28, 0.12, 12); krone(f); return f


# --- Klassen ----------------------------------------------------------------------------------------------------------

def healer():
    """Heilerin: Blätterkranz mit Blüten im kastanienbraunen Haar, langer Zopf, grüne Robe mit heller Schürze und großem Blatt. Schärpe in der Volksfarbe."""
    f = neu(); teile = robe(f, GRUEN, "warm", mit(LEIN, labs=LEIN.labs * [0.97, 1, 1]), 15)
    g = f["torso"]; t = teile["torso"]; q = auflage(t, Flaeche([(-0.19, 1.22), (0.19, 1.22), (0.225, 0.80), (0.243, 0.33), (-0.243, 0.33), (-0.225, 0.80)]), 0.012); g.form(q, LEIN)
    u = grow(t, 0.012)
    blatt = curve([(0.0, 1.000), (0.075, 0.910), (0.088, 0.800), (0.050, 0.700), (0.0, 0.655), (-0.050, 0.700), (-0.088, 0.800), (-0.075, 0.910)], True, 4)
    g.form(rille(auflage(u, Flaeche(blatt), 0.016), [[(0, 0.985), (0, 0.64)]] + [[(0, y), (0.065 * k, y + 0.055)] for y in (0.70, 0.765, 0.83, 0.89) for k in (1, -1)], breit=0.011, tief=0.009), mit(GRUEN, labs=GRUEN.labs * [1.12, 1.1, 1.1]))
    g.form(tube([(0, 0.66, 0.300), (0.012, 0.60, 0.300)], 0.010), GRUEN)
    rock(g, (0.335, 0.404, 0.300, 0.08), *schaerpe(f, x=-0.21, seed=18, lang=0.62, vor=0.040), (0.525, 0.390, 0.296, 0.08), (0.90, 0.392, 0.294, 0.09), (1.08, 0.392, 0.288, 0.10), seed=13); borte(g, common(t, lambda p: np.minimum(0.262 - np.abs(p[:, 0]), p[:, 2])), 0.105, 0.050, LEIN)
    vorher = len(g.teile); q, kante = behang(g, [(-0.385, 0.302, 0.016, 0.008, 0, 0.388), (-0.12, 0.290, 0.016, 0.008, 0, 0.380), (0.05, 0.274, 0.016, 0.008, 0, 0.366), (0.21, 0.257, 0.015, 0.008, 0, 0.334), (0.37, 0.243, 0.013, 0.008, 0, 0.298)], mit(LEIN, dirt=0.35), 5, 6, 0.0055)
    x = np.linspace(-0.268, 0.268, 9); g.form(naht(q, [np.concatenate([[(-0.246, 0.20)], np.stack([x, kante(x) + 0.048], 1), [(0.246, 0.20)]])], dick=0.008), GRUEN); g.huellen[-1].nur = g.teile[vorher:]
    beutel(g, (0.34, 0.33, 0.17), WILDLEDER)
    for x, h, w in ((0.0, 0.10, 0.02), (0.05, 0.13, -0.03), (-0.045, 0.085, 0.05)):
        g.form(rod((0.44, 0.42, 0.17 + x), (0.44 + w * 0.4, 0.42 + h, 0.17 + x + w), 0.020, 0.010), GRUEN)
    stueck(g, [(1.00, 0.398, 0.305, 0.12, 0, 0.012), (1.02, 0.424, 0.350, 0.14, 0, 0.020), (1.12, 0.432, 0.392, 0.16, 0, 0.024), (1.215, 0.418, 0.398, 0.16, 0, 0.022), (1.25, 0.398, 0.385, 0.15, 0, 0.018)], LEIN, lambda h: falten(h, 1.26, 0.98, 18, 0.05, 0.05, 6, 1.0), 0.012, 0.015)
    haarfarbe = "kastanie"; gesicht(f, "warm", "#4b7a3c", haarfarbe, nase=0.85, brauenlage=-0.45, buschig=0.75, offen=1.08, frau=True)
    frisur_kurz(f, haarfarbe, stirn=0.585, nacken=-0.02, kotelett=0.12, dick=0.034, seed=22, bis=0.70, glatt=True)
    r = [(0.68, 0.430, 0.430, 0.16), (0.76, 0.415, 0.415, 0.20), (0.85, 0.34, 0.34, 0.21), (0.90, 0.20, 0.20, 0.16)]; k = rohrform(r, kappe=0.05, weich=0.06, bogen=True)
    t, w = zotteln(k, auf(k, gekaemmt(k.halb, seed=25)), 0.010, HAARFARBEN[haarfarbe], 0.70)
    f["head"].form(uneven(t, lambda p: 1 - np.exp(-(p[:, 0] / 0.014) ** 2) * (p[:, 1] > 0.72), 0.012), w)
    f["head"].huelle(r, unten=False); kranz(f, 2)
    zopf(f, haarfarbe, [(0.385, 0.36, 0.13), (0.375, 0.16, 0.28), (0.345, -0.04, 0.43), (0.305, -0.20, 0.49), (0.29, -0.40, 0.46)], 0.082); return f


def scheide(f):
    """Schwert in der Scheide an der linken Hüfte, Griff nach vorn. Es hängt neben dem Bein (weiter außen als der Rock), dann kann es am Körper fest sein."""
    g = f["torso"]; l = stelle((0.482, -0.46, -0.27), (-0.03, 0.72, 0.60), (1, 0, 0)); n = lambda y, a, b, r=0.02: (y, a, b, r)
    blatt = [n(0.0, 0.020, 0.016), n(0.05, 0.046, 0.026), n(0.78, 0.058, 0.030), n(0.80, 0.058, 0.030)]; schief(g, blatt, l, STIEFELLEDER, huelle=False)
    for r in ([n(0.0, 0.022, 0.018), n(0.05, 0.051, 0.031), n(0.16, 0.054, 0.032)], [n(0.70, 0.063, 0.036), n(0.80, 0.064, 0.036)]): schief(g, r, l, GOLDEN, huelle=False)
    parier = [n(0.812, 0.135, 0.030), n(0.850, 0.135, 0.030)]; schief(g, parier, l, GOLDEN, huelle=False)
    griff = [n(0.855, 0.030, 0.026), n(1.035, 0.028, 0.024)]; schief(g, griff, l, GURT, huelle=False, muster=lambda h: stauch(h, 0.85, 1.05, 6, 3), falte=0.012)
    knauf = [n(1.04, 0.046, 0.036, 0.03), n(1.07, 0.056, 0.044, 0.035), n(1.11, 0.040, 0.032, 0.03)]; schief(g, knauf, l, GOLDEN, huelle=False)
    g.huelle([n(0.0, 0.022, 0.018), n(0.05, 0.051, 0.031), n(0.80, 0.064, 0.036), n(0.80, 0.064, 0.036), n(0.812, 0.135, 0.030), n(0.850, 0.135, 0.030), n(0.850, 0.135, 0.030), n(0.855, 0.030, 0.026), n(1.035, 0.028, 0.024), n(1.04, 0.046, 0.036, 0.03)] + knauf[1:], ecke=0, lage=l)


def warrior():
    """Krieger: große gewölbte Schulterplatten aus Eisen mit Goldrand, Waffenrock in dunklem Weinrot, Schwert in der Scheide an der linken Hüfte.
    Rosshaarbusch, Umhang, Schärpe und Armbinde in der Volksfarbe."""
    f = neu(); netz = lambda h: ketten(h, 0.050)
    for seite, s in SEITEN.items():
        g = f["leg-" + seite]; schuh = stiefel(f, seite, STIEFELLEDER, -0.70); hose, _ = bein(f, seite, WOLLE_GRAU, seed=82, bund=-0.56)
        schiene = [(-0.88, 0.190, 0.216, 0.09, 0, 0.008), (-0.86, 0.198, 0.224, 0.10, 0, 0.008), (-0.60, 0.198, 0.212, 0.09), (-0.48, 0.200, 0.216, 0.09, 0, 0.004), (-0.46, 0.190, 0.204, 0.08, 0, 0.004)]
        t = stueck(g, schiene, BLECH, huelle=False); g.form(rille(t, [[(0, -0.86), (0, -0.50)]], "vorn", 0.030, -0.014), BLECH)
        g.formen([(strap(t, (0, y, 0), (0, 1, 0), 0.035, 0.009, 0.004), GOLDEN) for y in (-0.845, -0.485)]); knie = ball((0, -0.42, 0.17), (0.105, 0.105, 0.060))
        g.form(knie, BLECH); g.form(niete((0, -0.42, 0.228), radius=0.026), GOLDEN)
        g.huelle([(-0.50, 0.060, 0.030, 0.03, 0, 0.18), (-0.44, 0.100, 0.052, 0.04, 0, 0.18), (-0.38, 0.098, 0.050, 0.04, 0, 0.18), (-0.32, 0.055, 0.025, 0.02, 0, 0.18)], ecke=1)
        r, t = schoss(f, seite, WEINROT, -0.40, seed=68); borte(g, t, -0.350, 0.060)
        bein_huelle(f, seite, [(-1.0, 0.165, 0.215, 0.09, 0, 0.022), (-0.955, 0.180, 0.232, 0.10, 0, 0.026), (-0.90, 0.180, 0.226, 0.10, 0, 0.016)], schiene, [(-0.44, 0.176, 0.186, 0.07)], r)
        a = arm(f, seite, KETTE, GURT, "warm", kurz=-0.46, rolle=False, muster=netz, falte=0.008, kappe=False); g = f["arm-" + seite]; m = 0.205 * s
        w = [(-0.80, 0.150, 0.160, 0.07, m), (-0.78, 0.168, 0.178, 0.08, m), (-0.50, 0.184, 0.194, 0.09, m), (-0.48, 0.172, 0.182, 0.08, m)]; t = stueck(g, w, BLECH, huelle=False)
        g.formen([(strap(t, (m, y, 0), (0, 1, 0), 0.032, 0.009, 0.004), GOLDEN) for y in (-0.765, -0.505)])
        g.form(rille(t, [[(m, -0.75), (m, -0.52)]], "vorn", 0.028, -0.012), BLECH); g.huelle(a[:4] + w + a[-5:])
        if seite == "left": armbinde(f, seite, y=-0.46)
        schulterplatte(f, seite)
    g = f["torso"]; _, t = rumpf(f, WEINROT, seed=73)
    [g.form(band(t, [(x * k, 1.22), (x * k, 0.40), (x * k * 1.10, 0.0)], 0.040, 0.012, v), GOLDBORTE) for x in (0.27,) for k in (1, -1) for v in ("vorn", "hinten")]
    g.form(abzeichen(t, 0, 0.80, 0.180, 4, 0.36, 0.018), GOLDBORTE); g.form(ball((0, 0.80, 0.292), (0.046, 0.046, 0.022)), GOLDEN)
    rock(g, (0.335, 0.404, 0.300, 0.08), *schaerpe(f, x=-0.20, seed=28), (0.525, 0.390, 0.284, 0.08), *BRUST, seed=14)
    stueck(g, [(0.98, 0.400, 0.310, 0.12, 0, 0.012), (1.00, 0.430, 0.352, 0.14, 0, 0.018), (1.12, 0.436, 0.388, 0.16, 0, 0.018)], KETTE, netz, 0.008, oben=False)
    # Umhang mit Kragen, bis knapp unter die Schärpe. Unten schwingt er aus: Beim Laufen reicht das hintere Bein dort bis 0,45 zurück
    t = stueck(g, [(0.285, 0.386, 0.024, 0.02, 0, -0.482), (0.55, 0.388, 0.026, 0.02, 0, -0.434), (0.85, 0.386, 0.026, 0.02, 0, -0.405), (1.17, 0.360, 0.024, 0.02, 0, -0.398)], VOLK, lambda h: falten(h, 1.30, 0.05, 13, 0.060, 0.05, 41, 1.0), 0.018, ecke=0, oben=False)
    borte(g, t, 0.318, 0.045)
    stueck(g, [(1.075, 0.425, 0.392, 0.15, 0, 0.0), (1.095, 0.446, 0.428, 0.16, 0, -0.006), (1.20, 0.440, 0.426, 0.17, 0, -0.004), (1.255, 0.405, 0.392, 0.15, 0, 0.008)], VOLK, lambda h: stauch(h, 1.06, 1.27, 2.4, 9), 0.014, 0.015, unten=False)
    scheide(f)
    gesicht(f, "warm", "#6a5a34", "kastanie", mund="", nase=1.2, offen=0.90, brauenlage=0.12, buschig=1.2, ohren=False); bart(f, "kastanie", -0.10, 0.27, 0.09, 32)
    frisur_kurz(f, "kastanie", nacken=0.02, kotelett=0.2, seed=33); helm(f, BLECH, GOLDEN); wangenklappen(f, BLECH, 0.10, GOLDEN); helmbusch(f); return f


def builder():
    """Baumeister: orangebraune Lederschürze voller Werkzeug, gerollter Bauplan auf dem Rücken, flache Mütze und Walrossbart. Halstuch in der Volksfarbe."""
    f = neu(); leder = mit(OCKER, grain=flecken(0.35, 0.06), grain_by=0.16, edge=0.6, gloss=0.12)
    for seite, s in SEITEN.items():
        schuh = stiefel(f, seite, GURT, -0.62, schnur=True); ringe, k = bein(f, seite, WOLLE_GRAU, seed=94, bund=-0.62); g = f["leg-" + seite]
        g.form(auflage(k, rechteck(-0.075 * s, -0.09, 0.12, 0.29, 0.03), 0.026), leder)  # im Stehen verdeckt, siehe Sammler
        knie = Flaeche([(-0.105, -0.60), (0.105, -0.60), (0.115, -0.42), (-0.115, -0.42)]); g.form(auflage(k, knie, 0.016), GURT)
        g.form(naht(grow(k, 0.016), [[(-0.088, -0.585), (0.088, -0.585), (0.096, -0.435), (-0.096, -0.435), (-0.088, -0.585)]], dick=0.005), FADEN)
        bein_huelle(f, seite, schuh, [(-0.60, 0.168, 0.178, 0.06), (-0.41, 0.174, 0.186, 0.06), (-0.405, 0.180, 0.200, 0.05, 0.004 * s, 0.012), (0.0, 0.184, 0.207, 0.05, 0, 0.010)])
        f["arm-" + seite].huelle(arm(f, seite, LEIN, kurz=-0.42, seed=56, ton="hell"))
    g = f["torso"]; _, t = rumpf(f, LEIN, seed=83)
    form = [(-0.20, 1.03), (0.20, 1.03), (0.235, 0.88), (0.31, 0.66), (0.335, 0.44), (0.338, 0.26), (-0.338, 0.26), (-0.335, 0.44), (-0.31, 0.66), (-0.235, 0.88)]
    g.form(auflage(t, Flaeche(form), 0.024), leder); schuerze(g, leder, -0.150, 0.340, 0.30, 8)
    vorher = len(g.teile); l = stelle((-0.262, 0.0, 0.428), (-0.10, 1.0, -0.06), (0, 0, 1))  # der Hammer hängt vor der Schürze
    schief(g, [(-0.24, 0.020, 0.018, 0.012), (0.10, 0.017, 0.015, 0.010)], l, HOLZ)
    schief(g, [(-0.062, 0.115, 0.045, 0.02, 0, 0), (-0.055, 0.122, 0.052, 0.025), (0.055, 0.122, 0.052, 0.025), (0.062, 0.115, 0.045, 0.02)], (l[0], l[1] + l[0] @ np.array([0, 0.145, 0])), HOLZ)
    g.form(box((-0.262, 0.045, 0.440), (0.050, 0.024, 0.014), 0.006), GURT)
    for h in g.huellen[-2:]: h.nur = g.teile[vorher:]
    g.form(naht(grow(t, 0.024), [[(0.305, 0.44), (0.28, 0.66), (0.21, 0.88), (0.175, 1.005), (-0.175, 1.005), (-0.21, 0.88), (-0.28, 0.66), (-0.305, 0.44)]], "vorn"), FADEN)
    traeger(g, t, leder)
    u = grow(t, 0.024); g.form(auflage(u, rechteck(-0.075, 0.755, 0.115, 0.085, 0.02), 0.020), mit(leder, labs=leder.labs * [0.92, 1, 1]))
    g.form(naht(grow(u, 0.020), [[(-0.170, 0.80), (-0.170, 0.695), (0.020, 0.695), (0.020, 0.80)]]), FADEN)
    g.form(box((-0.135, 0.875, 0.325), (0.024, 0.075, 0.010), 0.004), mit(GOLDBORTE, second=GOLDBORTE.labs * [0.35, 1, 1], where=lambda p: (np.abs((p[:, 1] / 0.025) % 1 - 0.5) > 0.40).astype(float) * (p[:, 0] < -0.132)))
    g.form(rod((-0.05, 0.78, 0.326), (-0.042, 0.935, 0.332), 0.013, 0.013), mit(ROT, second=HOLZ.labs, where=lambda p: (p[:, 1] > 0.922).astype(float)))
    werkgurt = gurt(t, 0.43, 0.090, 0.028, GURT, vorn=0.296); g.formen(werkgurt)
    for i, x in enumerate((-0.275, -0.165, 0.165, 0.275)):
        g.form(auflage(t, rechteck(x, 0.355, 0.046, 0.075, 0.012), 0.050), GURT)
        (g.form(rod((x, 0.40, 0.335), (x, 0.545 + 0.02 * (i % 2), 0.338), 0.022, 0.026), HOLZ if i % 2 else mit(ROT, labs=OCKER.labs)), g.form(strap(rod((x, 0.40, 0.335), (x, 0.545, 0.338), 0.024), (x, 0.475, 0.335), (0, 1, 0), 0.020, 0.006, 0.003), GOLDEN))
    rock(g, (0.27, 0.412, 0.316, 0.09), (0.385, 0.412, 0.318, 0.09), (0.475, 0.408, 0.314, 0.09), (0.56, 0.386, 0.304, 0.08), (0.60, 0.382, 0.288, 0.08), *BRUST, seed=15)
    l = stelle((0.0, 0.70, -0.415), (0.62, 0.62, 0.0), (0, 0, -1)); m, o = l[0].astype(F), l[1].astype(F)
    papier = mit(PAPIER, second=mit(PAPIER, labs=PAPIER.labs * [0.62, 1, 1]).labs, where=lambda p: ((np.abs(((p - o) @ m)[:, 1]) > 0.455) & (np.sin(np.sqrt((((p - o) @ m)[:, [0, 2]] ** 2).sum(1)) * 230) > 0.2)).astype(float))
    rolle = [(-0.46, 0.080, 0.080, 0.079), (0.46, 0.080, 0.080, 0.079)]; k = rohrform(rolle, weich=0.0, kappe=0.006); g.form(lambda p: k((p - o) @ m), papier)
    g.form(lambda p: np.maximum(k((p - o) @ m) - 0.007, np.abs(((p - o) @ m)[:, 2] + 0.02 * np.sin(((p - o) @ m)[:, 1] * 9)) - 0.006), mit(PAPIER, labs=PAPIER.labs * [0.72, 1, 1]))
    g.huelle(rolle, ecke=2, lage=l, rund=False)
    for q in (-0.22, 0.22): g.form(lambda p, q=q: np.maximum(np.abs(k((p - o) @ m) - 0.008) - 0.010, np.abs(((p - o) @ m)[:, 1] - q) - 0.030), GURT)
    beutel(g, (0.33, 0.30, 0.17), GURT, 0.9); halstuch(f, seed=5); gesicht(f, "hell", "#5a6a78", "grau", mund="", nase=1.45, offen=0.86, brauenlage=-0.10, buschig=1.5)
    frisur_kurz(f, "grau", nacken=0.08, kotelett=0.18, seed=42); schnurrbart(f, "grau", 0.220, 0.080, 0.048, 0.200)
    mundstrich(f["head"], 0.055, 0.080, tief=0.015); schirmmuetze(f)
    g = f["head"]; g.form(rod((0.442, 0.505, -0.12), (0.446, 0.545, 0.20), 0.014), mit(ROT, labs=GOLDBORTE.labs))
    g.form(rod((0.446, 0.545, 0.20), (0.447, 0.551, 0.245), 0.013, 0.002), HOLZ); return f


def marksman():
    """Schützin: türkiser Jägerhut mit langer Feder, kurzer Umhang mit Goldspange, schwarzer Zopf, Köcher. Schärpe und Armbinde in der Volksfarbe."""
    f = neu()
    for seite, s in SEITEN.items():
        schuh = stiefel(f, seite, WILDLEDER, -0.40, schnur=True); hose, _ = bein(f, seite, WOLLE, seed=101, bund=-0.40); r, t = schoss(f, seite, PETROL, -0.34, seed=88)
        f["leg-" + seite].form(strap(t, (0, -0.304, 0), (0, 1, 0), 0.038, 0.009, 0.004), GOLDBORTE); bein_huelle(f, seite, schuh, [(-0.37, 0.172, 0.182, 0.06)], r)
        f["arm-" + seite].huelle(arm(f, seite, LEIN, ton="braun", kurz=-0.56, rolle=False, seed=66, schiene=GURT, kappe=False))
    armbinde(f, "left", y=-0.46)
    g = f["torso"]; _, t = rumpf(f, PETROL, seed=93); g.form(auflage(t, Flaeche([(-0.055, 1.2), (0.055, 1.2), (0.030, 0.70), (-0.030, 0.70)]), 0.005), LEIN)
    g.form(naht(grow(t, 0.004), [[(x * k, y), (-x * k, y - 0.07)] for y, x in ((0.98, 0.072), (0.90, 0.067), (0.82, 0.062)) for k in (1, -1)], dick=0.008, stich=None), FADEN)
    rock(g, (0.335, 0.404, 0.300, 0.08), *schaerpe(f, x=-0.20, seed=38), (0.525, 0.390, 0.284, 0.08), *BRUST, seed=16)
    koecher(f, t, GURT, (FEDER, mit(ROT, labs=ROT.labs * [1.1, 1, 1])), x=-0.10, kipp=0.35); umhang(f, PETROL, 0.84, zipfel=False, seed=14, rand=GOLDBORTE)
    g.form(strap(g.teile[-1], (0, 0.862, 0), (0, 1, 0), 0.038, 0.012, 0.005), GOLDBORTE); g.form(union(ring((0.0, 1.075, 0.402), (0, 0.15, 1), 0.050, 0.014), ball((0, 1.075, 0.400), (0.030, 0.030, 0.016))), GOLDEN)
    g.form(ball((0, 1.075, 0.414), (0.018, 0.018, 0.010)), TUERKIS)
    haarfarbe = "schwarz"; gesicht(f, "braun", "#2f7f78", haarfarbe, nase=0.85, brauenlage=0.05, buschig=0.75, offen=1.05, frau=True, hut=0.64)
    frisur_kurz(f, haarfarbe, stirn=0.60, nacken=-0.02, kotelett=0.12, dick=0.034, seed=52)
    zopf(f, haarfarbe, [(-0.385, 0.36, 0.13), (-0.375, 0.16, 0.28), (-0.345, -0.03, 0.43), (-0.305, -0.18, 0.49), (-0.29, -0.36, 0.47)], 0.080); federhut(f); return f


# --- Waffen -----------------------------------------------------------------------------------------------------------

def club():
    """Keule: knorriges Holz mit dicken Astknoten und breiten Splittern aus Feuerstein, die mit Bast eingebunden sind. Griff im Nullpunkt, Stiel nach +y (wie alle Waffen)."""
    g = Glied((0, 1.5, 0)); achse = lambda y: (0.014 * np.sin(y * 9), 0.012 * np.sin(y * 7 + 1))
    r = [(-0.150, 0.030), (-0.135, 0.046), (-0.105, 0.042), (-0.02, 0.032), (0.10, 0.037), (0.21, 0.058), (0.31, 0.092), (0.40, 0.108), (0.47, 0.098), (0.515, 0.070), (0.53, 0.040)]
    ringe = [(y, b, b, b * 0.75, *achse(y)) for y, b in r]; k = rohrform(ringe, kappe=0.02, weich=0.05)
    knoten = [(30, 0.235, 0.034), (150, 0.300, 0.040), (265, 0.455, 0.040), (345, 0.470, 0.036), (205, 0.200, 0.026), (95, 0.495, 0.034)]
    holz = werk(["#1f0f0c", "#4f2d1c", "#7d4f2e", "#a97845", "#d6aa70"], grain=lambda p: 0.75 * maser(1, 0.020)(p) + 0.25 * stufe(noise(p, 0.12, 2, seed=4), 0.35, 0.65), grain_by=0.50, edge=0.7, dirt=1.0)
    aussen = lambda w, y, d: np.array([achse(y)[0] + np.sin(np.radians(w)) * d, y, achse(y)[1] + np.cos(np.radians(w)) * d]); dick = lambda y: float(np.interp(y, *zip(*r)))
    g.form(melt(0.045, k, *[ball(aussen(w, y, dick(y) * 0.90), a) for w, y, a in knoten]), holz); g.form(lash(k, (0, -0.005, 0), (0, 1, 0), 0.0105, 9, strands=0, seed=4), GURT)
    g.form(lash(k, (0, 0.335, 0), (0.04, 1, 0.02), 0.0085, 5, strands=40, seed=6), SCHNUR)
    for w, y, l in ((62, 0.385, 1.0), (180, 0.405, 1.05), (300, 0.375, 1.0), (0, 0.390, 0.9), (120, 0.390, 0.9), (240, 0.400, 0.9)):
        n = np.array([np.sin(np.radians(w)), 0.10, np.cos(np.radians(w))]); m, _ = stelle((0, 0, 0), n, (0, 1, 0))
        ort = aussen(w, y, dick(y) * 0.82)  # Klinge steht längs zum Stiel, wie ein Haifischzahn
        schief(g, [(0.0, 0.013, 0.050 * l, 0.010), (0.030 * l, 0.012, 0.046 * l, 0.009, 0, 0.002), (0.062 * l, 0.007, 0.026 * l, 0.005, 0, 0.010), (0.088 * l, 0.003, 0.006, 0.002, 0, 0.018)], (m, ort), STEIN_ZAHN, unten=False, dichte=1.2, weich=0.0, kappe=0.0)
    g.huelle(ringe, ecke=2); return {"club": g}


def waffe(bild, griff, k, vorn_x=False):
    """Eine Waffe aus den Formen und Werkstoffen ihres Bilds in der Leiste (ausruestung.py, werkzeug.py), dann passen Bild und Modell zusammen. Gemalt wird in den Maßen des Bilds, erst beim
    Speichern wird sie k-mal so groß und kommt mit dem Punkt griff in den Nullpunkt. vorn_x: Lauf im Bild nach rechts (Schusswaffen), sonst steht der Stiel hoch und die Schneide zeigt nach vorn."""
    g = Glied((0, 9.0, 0)); g.lage = (np.array([[0, 0, -1.0], [0, 1, 0], [1, 0, 0]]) if vorn_x else np.array([[0, 0, 1.0], [0, 1, 0], [-1, 0, 0]]), np.array([*griff, 0.0]), k)
    g.formen(bild); return g


def umhuellen(g, formen, linie, rund=0.6, z=0.0, ecke=1, weit=0.7, rohr=False, vor=(0, 0, 1), stueck=slice(None), **mehr):
    """Hülle entlang einer Linie in der Bildebene (Lauf, krummer Griff, Bogenarm, Bügel). An jedem Punkt der Linie wird quer dazu und nach vorn und hinten gemessen, bis wohin die Formen reichen (höchstens weit).
    rohr: rund um die Linie gleich dick, gemessen wird nur vorn und hinten (unten hängt oft ein Griff daran). Punkte (x, y) liegen in der Tiefe z, (x, y, z) in ihrer eigenen.
    vor: quer zur Ebene der Linie. stueck: nur diese Ringe. Zwei Aufrufe mit derselben Linie passen genau aneinander, so bekommt ein Stück ein feineres Bild (dichte)."""
    l = np.array([(*q, z)[:3] for q in linie], float); weg = np.concatenate([[0], np.cumsum(np.sqrt((np.diff(l, axis=0) ** 2).sum(1)))])
    vor, s = np.array(vor, float), np.linspace(0, weit, 281)[:, None]
    t = np.gradient(l, weg, axis=0); t /= np.sqrt((t * t).sum(1, keepdims=True)); n = np.cross(t, vor); ringe = []
    for i, w in enumerate(weg):
        def bis(r):
            d = _naechste(formen, (l[i] + s * r).astype(F), range(len(formen))) < 0.004; assert d[0], f"{linie[i]} liegt nicht in der Form"
            return weit if d.all() else float(s[np.argmin(d), 0])
        c, d = bis(vor), bis(-vor); a, b = (c, d) if rohr else (bis(n[i]), bis(-n[i]))
        ringe.append((w, (a + b) / 2, (c + d) / 2, min(a + b, c + d) / 2 * rund, (a - b) / 2, (c - d) / 2))
    w_, l_, n_ = np.concatenate([[-1], weg, [weg[-1] + 1]]), np.concatenate([l[:1] - t[:1], l, l[-1:] + t[-1:]]), np.concatenate([n[:1], n, n[-1:]])  # an den Enden gerade weiter
    def biegen(p):
        c, q = (np.stack([np.interp(p[..., 1], w_, f[:, i]) for i in range(3)], -1) for f in (l_, n_)); return c + p[..., :1] * q + p[..., 2:] * vor
    return g.huelle(ringe[stueck], ecke=ecke, biegen=biegen, **mehr)


def spitz(g, i, *enden, steil=0.34):
    """Behauener Stein ist im Bild der Leiste bis ans Ende gleich dick, dort sieht man ihn nur von vorn. In der Hand läuft die Form i auch von der Seite gesehen auf ihre Enden (x, y) spitz zu."""
    teil, o = g.teile[i], np.array(enden, F); g.teile[i] = merken(common(teil, lambda p: (np.abs(p[:, 2]) - 0.010 - steil * np.sqrt(((p[:, None, :2] - o) ** 2).sum(-1)).min(1)) * 0.9)); return g.teile[i]


def axtblatt(g, form, bogen, mitte, innen, teile=(0.0, 0.2, 0.4, 0.6, 0.8, 1.0), dick=0.012):
    """Hülle eines Axtblatts aus einem Stück, von der Schneide bis in den Stiel: Ringe von der Unterkante zur Oberkante, jeder läuft von der Schneide über die Linie mitte zur Linie innen.
    So folgt die Kante dem Bogen und der Bart behält seine Kehle. bogen = werkzeug.schneide(…), mitte = Punkte (x, y) von unten nach oben, innen = (x, unten, oben, halbe Dicke) im Stiel."""
    t = np.array(teile, float); bei = lambda k, t: np.stack([np.interp(t, np.linspace(0, 1, len(k)), np.array(k, float)[:, i]) for i in (0, 1)] + [0 * t], 1); vor = np.array([0, 0, 1.0]); z = np.linspace(0, 0.4, 161)[:, None]
    linien = np.stack([bei(k, t) for k in (bogen[2][::-1], mitte, [(innen[0], innen[1]), (innen[0], innen[2])])]); knapp = bei(mitte, np.clip(t, 0.07, 0.93))  # die Dicke am Rand ein Stück weiter innen messen
    dicken = np.stack([0 * t + dick, [float(z[np.argmin(form((o + z * vor).astype(F)) < 0.004), 0]) for o in knapp], 0 * t + innen[3]]); lang = float(np.sqrt((np.diff(linien, axis=0) ** 2).sum(-1)).sum(0).max()); hoch = bogen[1] * 1.5; tief = float(dicken.max())
    def biegen(p):
        u, v = np.clip(p[..., 0] / lang, 0, 1) * 2, p[..., 1] / hoch; k = np.minimum(u.astype(int), 1); u = u - k
        o, q = (np.stack([np.stack([np.interp(v, t, f[j, :, i]) for i in range(f.shape[2])], -1) for j in range(3)]) for f in (linien, dicken[..., None])); w = lambda f: np.take_along_axis(f, k[None, ..., None], 0)[0] * (1 - u)[..., None] + np.take_along_axis(f, k[None, ..., None] + 1, 0)[0] * u[..., None]
        return w(o) + p[..., 2:] / tief * w(q) * vor
    r = lambda t, d=tief: (t * hoch, lang / 2, d, 0.0, lang / 2, 0.0)
    return g.huelle([r(t[0], 0.0), r(t[0]), *map(r, t), r(t[-1]), r(t[-1], 0.0)], ecke=0, grat=True, unten=False, oben=False, biegen=biegen, nur=[form])  # Unter- und Oberkante laufen als schmale Streifen mit


KLINGE = heller_himmel(werkzeug.SCHMIEDE, 0.35, 0.45)  # flache Seite hell, linke Schneide mittel, rechte dunkel, wie im Bild der Leiste


def spear():
    """Speer: Eschenschaft, breites Eisenblatt mit Mittelgrat, mit Schnur und Leder gebunden, Kappe aus Bronze am Ende."""
    schaft = tube(curve([(0.016, -1.08, 0), (-0.012, 0.0, 0.008), (0.016, 1.40, -0.008), (0.0, 2.96, 0)], False, 6), 0.082)
    klinge = blade([(-0.064, -0.60), (-0.12, -0.38), (-0.264, -0.14), (-0.24, 0.08), (-0.12, 0.40), (0.0, 0.60), (0.12, 0.40), (0.24, 0.08), (0.264, -0.14), (0.12, -0.38), (0.064, -0.60)], 0.105, 0.5)
    eisen = union(move(klinge, (0, 3.4, 0)), rod((0, 2.66, 0), (0, 3.12, 0), 0.110, 0.064)); holz = uneven(schaft, lambda p: facets(p, 0.20, 6, (1, 0.35, 1)), 0.009)
    schnur, leder = lash(schaft, (0, 2.56, 0), (0.03, 1, 0.02), 0.034, 5, strands=16, seed=2), lash(schaft, (0, 0.02, 0), (0.02, 1, 0.03), 0.042, 11, strands=0, seed=5)  # mit 0,036 läge das Leder genau auf den Fingern der Faust
    kappe = rod((0, -1.14, 0), (0, -0.94, 0), 0.108, 0.106)
    g = waffe([(holz, HOLZ), (eisen, KLINGE), (schnur, SCHNUR), (leder, LEDER_DUNKEL), (kappe, BRONZE)], (0, 0), 0.25)
    umhuellen(g, g.teile, [(0, y) for y in (-1.13, -1.05, -0.94, -0.90, -0.37, -0.33, 0.37, 0.41, 2.36, 2.41, 2.71, 2.75)], oben=False)
    umhuellen(g, [eisen], [(0, y) for y in (2.72, 3.02, 3.25, 3.48, 3.80, 3.99)], 0.98, unten=False, oben=False); return {"spear": g}


def iron_sword():
    """Schwert der Schwertkämpfer."""
    g = waffe(werkzeug.iron_sword()[0], (0, -0.97), 0.262); klinge, eisen, leder, _ = g.teile; g.stoffe[0] = KLINGE
    g.stoffe[1] = mit(werkzeug.SCHMIEDE, metal=0.35, labs=werkzeug.SCHMIEDE.labs * [0.86, 1, 1])  # dunkler als die Klinge, sonst ein weißer Fleck
    umhuellen(g, [klinge], [(0, -0.60), (0, 0.95), (0, 1.24), (0, 1.40), (0, 1.55)], 0.98, unten=False)
    umhuellen(g, [eisen], [(-0.735, -0.45), (-0.70, -0.475), (-0.56, -0.585), (-0.28, -0.655), (-0.17, -0.66), (0.17, -0.66), (0.28, -0.655), (0.56, -0.585), (0.70, -0.475), (0.735, -0.45)])
    umhuellen(g, [leder], [(0, -0.70), (0, -0.745), (0, -1.195)]); umhuellen(g, [eisen], [(0, -1.17), (0, -1.245), (0, -1.36), (0, -1.47), (0, -1.55)])
    return {"iron_sword": g}


# --- Werkzeug und Schwerter des Spielers: Jede Stufe hat die Form ihres Bilds in der Leiste ---------------------------

BRONZEKLINGE = heller_himmel(werkzeug.GUSS, 0.35, 0.45)


def stab(g, teile, hoehen, ende=None, z=0.0):
    """Griff von unten bis in den Kopf hinein (sonst schaut man darunter hindurch) und sein Ende, das oben herausragt. Er sieht nur sich, sonst läge der Kopf noch einmal gemalt auf ihm."""
    umhuellen(g, teile, [(0, y) for y in hoehen], z=z, oben=False, nur=teile)
    if ende: umhuellen(g, teile[:1], [(0, y) for y in ende], z=z, unten=False, nur=teile)


def zweig(g, holz, hoehe, winkel, dick=0.15, z=0.0):
    """Zweigstumpf am Ast, siehe werkzeug.stiel(ast=…)."""
    hin = np.array([2 * np.cos(winkel), 1.0, 2 * np.sin(winkel)]) * dick; r = 0.55 * dick
    g.huelle([(0.0, r * 1.15, r * 1.15, r * 0.6), (np.sqrt(hin @ hin), r, r, r * 0.6)], unten=False, lage=stelle((0, hoehe, z), hin), nur=[holz])


def falz(steil):
    """Biegung für Schaufelblätter: Die Ränder kommen nach vorn."""
    return {"grat": True, "biegen": lambda p: p + steil * np.abs(p[..., :1]) * np.array([0, 0, 1.0])}


def wood_pickaxe():
    """Holz: Ast mit Zweigstumpf, der Kopf mit Leder über Kreuz angebunden."""
    g = waffe(werkzeug.wood_pickaxe()[0], (0, -0.66), 0.23); kopf, holz, leder = g.teile
    stab(g, [holz, leder], (-1.06, -0.97, -0.60, -0.10, 0.20, 0.25, 0.60), (0.98, 1.155)); zweig(g, holz, -0.42, 2.6)
    g.huelle([(0.52, 0.19, 0.21, 0.09), (0.60, 0.25, 0.265, 0.11), (0.98, 0.25, 0.265, 0.11), (1.06, 0.18, 0.20, 0.08)], nur=g.teile)
    umhuellen(g, [kopf], [(-0.12, 0.79), (-0.45, 0.715), (-0.76, 0.56), (-0.95, 0.375), (-1.03, 0.29)], 0.8, unten=False, nur=[kopf])
    umhuellen(g, [kopf], [(0.12, 0.79), (0.45, 0.72), (0.76, 0.56), (0.92, 0.405), (1.00, 0.32)], 0.8, unten=False, nur=[kopf]); return {"wood_pickaxe": g}


def schnurkreuz(g, unten=0.24, oben=1.10):
    """Hülle um die dicke Schnur an Steinwerkzeug: unten zwei Windungen, darüber über Kreuz."""
    g.huelle([(unten, 0.17, 0.17, 0.08), (unten + 0.05, 0.25, 0.25, 0.11), (unten + 0.21, 0.26, 0.26, 0.11), (unten + 0.28, 0.31, 0.32, 0.13), (oben - 0.10, 0.31, 0.32, 0.13), (oben, 0.21, 0.22, 0.09)], nur=g.teile)


def stone_pickaxe():
    """Stein: behauene Sichel, mit Schnur über Kreuz angebunden, ein Ende hängt heraus."""
    g = waffe(werkzeug.stone_pickaxe()[0], (0, -0.66), 0.23); spitz(g, 0, (-1.03, 0.05), (1.01, 0.03)); kopf, holz, schnur = g.teile
    stab(g, [holz], (-1.02, -0.93, -0.55, 0.0, 0.35), (1.00, 1.175)); schnurkreuz(g)
    faden = [(-0.08, 0.32, 0.14), (-0.18, 0.24, 0.18), (-0.24, 0.12, 0.15), (-0.22, 0.02, 0.13)]; umhuellen(g, [tube(faden, 0.062)], faden, ecke=0, unten=False, nur=[schnur])
    umhuellen(g, [kopf], [(-0.15, 0.775), (-0.46, 0.69), (-0.70, 0.565), (-0.88, 0.37), (-1.015, 0.12)], 0.9, unten=False, nur=[kopf])
    umhuellen(g, [kopf], [(0.15, 0.775), (0.46, 0.69), (0.70, 0.545), (0.88, 0.34), (0.995, 0.10)], 0.9, unten=False, nur=[kopf]); return {"stone_pickaxe": g}


def bronze_pickaxe():
    """Bronze: aus einem Guss, mit Wülsten um die Tülle und an beiden Armen, dunkler Griff."""
    g = waffe(werkzeug.bronze_pickaxe()[0], (0, -0.66), 0.23); guss, holz, leder = g.teile; g.stoffe[0] = BRONZEKLINGE
    stab(g, [holz, leder], (-1.00, -0.91, -0.55, 0.08, 0.13, 0.42), (1.06, 1.20))
    g.huelle([(0.39, 0.20, 0.20, 0.11), (0.46, 0.255, 0.255, 0.13), (0.53, 0.245, 0.205, 0.12), (1.02, 0.245, 0.20, 0.12), (1.09, 0.245, 0.245, 0.13), (1.155, 0.18, 0.18, 0.10)], nur=[guss])
    bogen = lambda w: (1.2 * np.sin(np.radians(w)), -0.414 + 1.2 * np.cos(np.radians(w)))
    for s, bis in ((-1, (-36, -50, -60, -65)), (1, (36, 50, 61.5))):  # der Ansatz steckt in der Tülle, dort wird nur der Arm selbst gemessen
        arm_ = [common(guss, lambda p, s=s: 0.24 - s * p[:, 0]), rod((*bogen(3 * s), 0), (*bogen(13 * s), 0), 0.185)]; umhuellen(g, arm_, [bogen(w) for w in (4 * s, 17.2 * s, 20 * s, 22.8 * s, *bis)], unten=False, nur=[guss])
    return {"bronze_pickaxe": g}


def iron_pickaxe():
    """Eisen: schlank und spitz, kantiges Auge mit Niet, Leder unten am Griff."""
    g = waffe(werkzeug.iron_pickaxe()[0], (0, -0.66), 0.23); kopf, holz, leder, niet = g.teile; g.stoffe[0] = KLINGE
    stab(g, [holz, leder], (-1.08, -1.00, -0.88, -0.84, -0.38, -0.34, 0.45), (0.98, 1.175)); g.huelle([(0.38, 0.172, 0.172, 0.09), (0.57, 0.172, 0.172, 0.09)], oben=False, nur=[kopf])
    umhuellen(g, [ausschnitt(g, 0, (0, 0.80, 0), (0.29, 0.28, 0.3)), niet], [(0, 0.57), (0, 0.70), (0, 1.04)], 0.3, nur=[kopf, niet])
    for s in (-1, 1):  # der Ansatz steckt im Auge, dort wird nur der Arm selbst gemessen
        umhuellen(g, [common(kopf, lambda p, s=s: 0.285 - s * p[:, 0]), rod((0.0, 0.80, 0), (0.28 * s, 0.795, 0), 0.135)], [(s * x, y) for x, y in ((0.10, 0.80), (0.30, 0.795), (0.48, 0.755), (0.79, 0.615), (1.00, 0.44), (1.16, 0.25))], 0.9, unten=False, nur=[kopf])
    return {"iron_pickaxe": g}


def wood_axe():
    """Holz: breiter geschnitzter Fächer am Ast."""
    g = waffe(werkzeug.wood_axe()[0], (0, -0.60), 0.23); kopf, holz, leder = g.teile
    stab(g, [holz, leder], (-0.96, -0.87, -0.50, 0.0, 0.10, 0.15, 0.46), (0.98, 1.215)); zweig(g, holz, -0.30, 0.6, 0.155)
    g.huelle([(0.42, 0.19, 0.21, 0.09), (0.50, 0.285, 0.29, 0.12, 0.035), (0.97, 0.285, 0.29, 0.12, 0.035), (1.05, 0.20, 0.21, 0.08, 0.03)], nur=g.teile)
    axtblatt(g, kopf, werkzeug.schneide((-0.98, 1.30), (-1.16, 0.62), (-0.62, -0.16)), [(-0.44, 0.27), (-0.56, 0.68), (-0.60, 1.09)], (-0.12, 0.48, 0.98, 0.20)); return {"wood_axe": g}


def stone_axe():
    """Stein: roher Keil, der hinten durch die Schnur ragt."""
    g = waffe(werkzeug.stone_axe()[0], (0, -0.60), 0.23); kopf, holz, schnur = g.teile
    stab(g, [holz], (-1.02, -0.93, -0.50, 0.0, 0.33), (1.00, 1.215)); schnurkreuz(g, 0.22, 1.09); tief = lambda x: 0.249 * x
    umhuellen(g, [kopf], [(x, y, tief(x)) for x, y in ((-0.12, 0.76), (-0.45, 0.70), (-0.72, 0.655), (-0.88, 0.64), (-0.955, 0.63))], 0.9, unten=False, nur=[kopf])
    umhuellen(g, [kopf], [(x, y, tief(x)) for x, y in ((0.12, 0.76), (0.36, 0.755), (0.46, 0.77))], 0.7, unten=False, nur=[kopf]); return {"stone_axe": g}


def bronze_axe():
    """Bronze: gegossener Halbmond mit Wulst, hinten ein Zapfen."""
    g = waffe(werkzeug.bronze_axe()[0], (0, -0.60), 0.23); guss, holz, leder = g.teile; g.stoffe[0] = BRONZEKLINGE
    stab(g, [holz, leder], (-1.00, -0.91, -0.50, 0.0, 0.05, 0.38), (1.02, 1.18))
    g.huelle([(0.335, 0.20, 0.20, 0.11), (0.41, 0.265, 0.265, 0.14), (0.485, 0.218, 0.218, 0.12), (0.98, 0.21, 0.21, 0.12), (1.05, 0.255, 0.255, 0.14), (1.12, 0.17, 0.17, 0.09)], nur=[guss])
    umhuellen(g, [common(guss, lambda p: 0.24 - p[:, 0]), rod((0, 0.73, 0), (0.24, 0.73, 0), 0.15)], [(0.10, 0.73), (0.305, 0.73), (0.37, 0.73), (0.42, 0.73)], unten=False, nur=[guss])
    axtblatt(g, guss, werkzeug.schneide((-0.80, 1.40), (-1.20, 0.66), (-0.84, -0.08)), [(-0.50, 0.33), (-0.70, 0.70), (-0.52, 1.08)], (-0.10, 0.50, 0.94, 0.19)); return {"bronze_axe": g}


def iron_axe():
    """Eisen: blankes Bartblatt am kantigen Auge mit Niet."""
    g = waffe(werkzeug.iron_axe()[0], (0, -0.60), 0.23); kopf, holz, leder, niet = g.teile; g.stoffe[0] = KLINGE
    stab(g, [holz, leder], (-1.00, -0.92, -0.82, -0.78, -0.30, -0.26, 0.60), (0.98, 1.175))
    umhuellen(g, [ausschnitt(g, 0, (0.05, 0.78, 0), (0.27, 0.30, 0.3)), niet], [(0.03, 0.52), (0.03, 0.62), (0.03, 0.94), (0.03, 1.04)], 0.3, nur=[kopf, niet])
    axtblatt(g, kopf, werkzeug.schneide((-0.92, 1.34), (-1.15, 0.62), (-0.58, -0.28)), [(-0.48, 0.33), (-0.62, 0.70), (-0.56, 1.09)], (-0.10, 0.55, 0.99, 0.17)); return {"iron_axe": g}


def wood_shovel():
    """Holz: breites geschnitztes Brett, vorn an den Ast gebunden."""
    g = waffe(werkzeug.wood_shovel()[0], (0, -0.73), 0.24); blatt_, holz, leder = g.teile
    stab(g, [holz], (-1.44, -1.35, -0.98, -0.46, 0.05), (0.30, 0.44), 0.10); zweig(g, holz, -0.72, 2.7, 0.155, 0.10)
    g.huelle([(-0.04, 0.17, 0.17, 0.10, 0, 0.09), (0.03, 0.28, 0.225, 0.17, 0, 0.07), (0.33, 0.28, 0.225, 0.17, 0, 0.07), (0.39, 0.18, 0.15, 0.10, 0, 0.09)], nur=g.teile)
    g.huelle([(0.035, 0.19, 0.085, 0.04, 0, -0.025), (0.13, 0.395, 0.085, 0.04, 0, -0.025), (0.50, 0.432, 0.08, 0.04, 0, -0.04), (0.92, 0.42, 0.07, 0.04, 0, -0.06), (1.065, 0.35, 0.06, 0.04, 0, -0.06), (1.125, 0.12, 0.05, 0.03, 0, -0.06)], nur=[blatt_], **falz(0.20))
    return {"wood_shovel": g}


def stone_shovel():
    """Stein: behauenes Spatenblatt mit Schultern und Spitze."""
    g = waffe(werkzeug.stone_shovel()[0], (0, -0.73), 0.24); blatt_, holz, schnur = g.teile
    stab(g, [holz], (-1.66, -1.57, -1.10, -0.60, -0.20), (0.06, 0.205), 0.13)
    g.huelle([(-0.34, 0.17, 0.17, 0.09, 0, 0.12), (-0.28, 0.235, 0.235, 0.13, 0, 0.10), (0.03, 0.235, 0.235, 0.13, 0, 0.10), (0.09, 0.17, 0.17, 0.09, 0, 0.12)], nur=g.teile)
    umhuellen(g, [blatt_], [(0, y) for y in (-0.17, -0.03, 0.05, 0.14, 0.42, 0.70, 0.97, 1.16, 1.27)], 0.9, nur=[blatt_]); return {"stone_shovel": g}


def bronze_shovel():
    """Bronze: gegossene Schale mit Mittelgrat, Quergriff in einer Muffe."""
    g = waffe(werkzeug.bronze_shovel()[0], (0, -0.73), 0.24); guss, holz, quer, muffe = g.teile; g.stoffe[0] = g.stoffe[3] = BRONZEKLINGE
    stab(g, [holz], (-1.10, -0.30))
    g.huelle([(-0.41, 0.18, 0.18, 0.10), (-0.34, 0.24, 0.24, 0.13), (-0.27, 0.185, 0.185, 0.10), (0.02, 0.160, 0.160, 0.09), (0.08, 0.197, 0.197, 0.11), (0.15, 0.13, 0.13, 0.07)], nur=[guss])
    g.huelle([(0.10, 0.118, 0.118, 0.06, 0, 0.0), (0.98, 0.030, 0.030, 0.015, 0, -0.055)], ecke=0, unten=False, nur=[guss])
    g.huelle([(0.105, 0.20, 0.06, 0.03, 0, -0.072), (0.14, 0.42, 0.075, 0.03, 0, -0.072), (0.25, 0.462, 0.075, 0.03, 0, -0.072), (0.68, 0.462, 0.075, 0.03, 0, -0.072), (0.95, 0.385, 0.075, 0.03, 0, -0.072), (1.12, 0.24, 0.07, 0.03, 0, -0.072), (1.195, 0.06, 0.05, 0.02, 0, -0.072)], nur=[guss], **falz(0.42))
    g.huelle([(-1.36, 0.105, 0.105, 0.06), (-1.25, 0.168, 0.168, 0.09), (-1.04, 0.152, 0.152, 0.08)], unten=False, nur=[muffe]); umhuellen(g, [quer], [(x, -1.40) for x in (-0.405, -0.35, 0.35, 0.405)], nur=[quer])
    umhuellen(g, [muffe, quer], [(x, -1.40) for x in (-0.115, 0.115)], rohr=True, nur=[muffe, quer]); return {"bronze_shovel": g}


def iron_shovel():
    """Eisen: gefalztes, spitzes Blatt mit Tritten, Niet und Bügelgriff."""
    g = waffe(werkzeug.iron_shovel()[0], (0, -0.73), 0.24); kopf, holz, buegel, quer, niet = g.teile; g.stoffe[0] = KLINGE
    g.stoffe[2] = mit(werkzeug.SCHMIEDE, metal=0.35, labs=werkzeug.SCHMIEDE.labs * [0.86, 1, 1])
    stab(g, [holz], (-1.12, -0.38)); g.huelle([(-0.425, 0.178, 0.178, 0.10), (0.57, 0.072, 0.072, 0.04)], nur=[kopf, niet])
    g.huelle([(0.115, 0.17, 0.05, 0.02, 0, -0.05), (0.18, 0.42, 0.062, 0.02, 0, -0.05), (0.50, 0.44, 0.062, 0.02, 0, -0.05), (0.80, 0.392, 0.062, 0.02, 0, -0.05), (1.06, 0.242, 0.062, 0.02, 0, -0.05), (1.285, 0.015, 0.014, 0.005, 0, -0.05)], nur=[kopf], **falz(0.44))
    for s in (-1, 1): umhuellen(g, [rod((0.03 * s, 0.18, -0.005), (0.41 * s, 0.18, 0.13), 0.066)], [(0.03 * s, 0.18, -0.005), (0.45 * s, 0.18, 0.144)], unten=False, nur=[kopf])
    umhuellen(g, [buegel], [(-0.28, -1.42), (-0.288, -1.28), (-0.20, -1.12), (0, -1.045), (0.20, -1.12), (0.288, -1.28), (0.28, -1.42)], unten=False, oben=False, nur=[buegel])
    umhuellen(g, [quer], [(x, -1.46) for x in (-0.405, -0.34, 0.34, 0.405)], nur=[quer]); return {"iron_shovel": g}


def wood_sword():
    """Holz: geschnitztes Übungsschwert mit Kerben, ein Ast als Querstange."""
    g = waffe(werkzeug.wood_sword()[0], (0, -0.76), 0.262); klinge, ast, leder, knauf = g.teile
    umhuellen(g, [klinge], [(0, -0.30), (0, 0.30), (0, 0.75), (0, 1.03), (0.0, 1.28), (0.025, 1.49)], 0.95, unten=False, nur=[klinge])
    umhuellen(g, [ast], [(x, -0.34 - 0.105 * x) for x in (-0.585, -0.50, 0.50, 0.585)], z=0.03, nur=[ast])
    g.huelle([(-0.53, 0.14, 0.14, 0.08, 0, 0.01), (-0.46, 0.205, 0.215, 0.12, 0, 0.02), (-0.22, 0.205, 0.215, 0.12, 0, 0.02), (-0.15, 0.14, 0.14, 0.07, 0, 0.02)], nur=g.teile)
    umhuellen(g, [rod((0, -0.40, 0), (0, -1.10, 0), 0.115), leder], [(0, -0.50), (0, -1.04)], nur=[leder]); umhuellen(g, [knauf], [(0, -1.04), (0, -1.11), (0, -1.22), (0, -1.305)], nur=[knauf]); return {"wood_sword": g}


def stone_sword():
    """Stein: behauene Klinge mit ausgebrochenen Kerben, mit Schnur gebunden."""
    g = waffe(werkzeug.stone_sword()[0], (0, -0.80), 0.262); spitz(g, 0, (0.02, 1.55)); klinge, holz, quer, schnur = g.teile
    umhuellen(g, [klinge], [(0, y) for y in (-0.30, 0.10, 0.18, 0.25, 0.32, 0.40, 0.48, 0.66, 0.73, 0.80, 0.86, 0.94, 1.08, 1.32, 1.50)], 0.95, unten=False, nur=[klinge])
    umhuellen(g, [quer], [(x, -0.38 + 0.0875 * x) for x in (-0.585, -0.50, 0.50, 0.585)], nur=[quer])
    stab(g, [holz], (-1.18, -1.10, -0.95, -0.45)); g.huelle([(-0.93, 0.16, 0.16, 0.08), (-0.88, 0.235, 0.235, 0.12), (-0.68, 0.235, 0.235, 0.12), (-0.60, 0.26, 0.27, 0.13), (-0.16, 0.26, 0.27, 0.13), (-0.08, 0.16, 0.18, 0.08)], nur=g.teile); return {"stone_sword": g}


def bronze_sword():
    """Bronze: gegossenes Blatt, oben am breitesten, mit Mittelgrat und geschwungenem Heft."""
    g = waffe(werkzeug.bronze_sword()[0], (0, -0.80), 0.262); guss, leder, knauf = g.teile; g.stoffe[0] = g.stoffe[2] = BRONZEKLINGE
    umhuellen(g, [common(guss, lambda p: -0.22 - p[:, 1]), box((0, -0.28, 0.04), (0.19, 0.12, 0.06))], [(0, y) for y in (-0.36, -0.18, 0.10, 0.40, 0.66, 0.90, 1.12, 1.32, 1.52)], 0.95, unten=False, nur=[guss])
    umhuellen(g, [common(guss, box((0, -0.41, 0), (0.45, 0.17, 0.2)))], [(-0.385, -0.31), (-0.32, -0.36), (-0.17, -0.42), (0.17, -0.42), (0.32, -0.36), (0.385, -0.31)], nur=[guss])
    g.huelle([(-0.665, 0.13, 0.13, 0.07), (-0.60, 0.176, 0.176, 0.10), (-0.53, 0.14, 0.14, 0.07)], nur=[guss])
    umhuellen(g, [rod((0, -0.50, 0), (0, -1.02, 0), 0.12), leder], [(0, -0.60), (0, -1.05)], nur=[leder]); umhuellen(g, [knauf], [(0, -1.02), (0, -1.05), (0, -1.15), (0, -1.265)], nur=[knauf]); return {"bronze_sword": g}


def arrow():
    """Pfeil: Feuersteinspitze, vier Fahnen über Kreuz (im Bild sind es zwei, von der Seite wären sie weg)."""
    g = waffe(faehigkeiten.pfeil(2.3, 1.02, 0.25), (0, 0), 0.2); spitz(g, 1, (0, 1.15), steil=0.42); schaft, spitze, fahnen, leder = g.teile; quer = g.form(turn(fahnen, yaw=90), g.stoffe[2])
    umhuellen(g, [schaft, leder], [(0, y) for y in (-1.16, 0.50, 0.535, 0.735)], nur=[schaft, leder]); umhuellen(g, [spitze], [(0, y) for y in (0.66, 0.79, 0.97, 1.135)], 0.95, nur=[spitze])
    for i, w in enumerate((14, 166, 104, 256)):  # jede endet etwas woanders, sonst liegen die Enden innen im Schaft aufeinander
        g.huelle([(y - 0.006 * i, *r) for y, *r in ((-1.19, 0.11, 0.040, 0.0, 0.14), (-0.88, 0.11, 0.040, 0.0, 0.14), (-0.575, 0.03, 0.040, 0.0, 0.06))], ecke=0, lage=(matrix(yaw=w), (0, 0, 0)), nur=[fahnen, quer])
    return {"arrow": g}


def rocket():
    """Rakete, Spitze nach oben."""
    g = waffe(ausruestung.rocket()[0], (0, 0), 0.25); rumpf, spitze, messing, flossen = g.teile; voll = rod((0, -0.98, 0), (0, 1.1, 0), 0.01)
    umhuellen(g, [rumpf, spitze, messing, voll], [(0, y) for y in (-0.975, -0.67, -0.47, -0.40, -0.33, 0.0, 0.30, 0.50, 0.62, 0.92, 1.15)], ecke=2, nur=[rumpf, spitze, messing])
    for w in (12, -108, 132): g.huelle([(-1.08, 0.055, 0.065, 0.0, 0.655), (-0.88, 0.17, 0.065, 0.0, 0.55), (-0.50, 0.20, 0.065, 0.0, 0.42), (-0.17, 0.08, 0.065, 0.0, 0.27)], ecke=0, lage=(matrix(yaw=w), (0, 0, 0)), nur=[flossen])
    return {"rocket": g}


def bow():
    """Bogen, die Sehne zeigt zum Schützen. Sie ist nur halb so dick wie im Bild der Leiste, vor der Kamera wäre sie sonst ein Brett. Das Leder am Griff ist dunkler: Sonst liest man seine Wicklung als weiteren Finger."""
    g = waffe(ausruestung.bow(0.024, 13)[0], (-0.96, 0), 0.27); holz, ruecken, leder, baender, horn, schnur = g.teile
    g.stoffe[2] = Material(["#0f0709", "#271214", "#46231c", "#6f4431", "#a97b58"], gloss=0.2, tight=9, grain=flecken(0.3, 0.05), grain_by=0.20, edge=0.7)
    halb = [(-0.50, 0.17), (-0.49, 0.24), (-0.455, 0.36), (-0.33, 0.62), (-0.17, 0.83), (0.0, 0.99), (0.10, 1.10), (0.17, 1.22), (0.16, 1.38), (0.05, 1.51), (-0.08, 1.57)]
    umhuellen(g, [holz, ruecken, leder, baender, horn], [(x + 0.02, -y) for x, y in halb[::-1]] + [(x + 0.02, y) for x, y in halb])
    umhuellen(g, [tube(np.array([(0.25, -1.3, 0), (0.27, 0, 0), (0.25, 1.3, 0)]), 0.023)], [(0.25, -1.18), (0.27, 0), (0.25, 1.18)], ecke=0, unten=False, oben=False, dichte=1.6)
    return {"bow": g}


def ansatz(g, form, linie, z=0.0, **k):
    """Abstehendes Teil (Hahn, Bügel, Abzug, Korn) mit vier Seiten. Nur diese Hülle sieht die Form, sonst läge sie noch einmal gemalt auf dem Schaft dahinter."""
    umhuellen(g, [form], linie, z=z, ecke=0, nur=[form], **k)


def ausschnitt(g, i, ort, halb):
    """Ein Teil der Form Nr. i als eigene Form, für ansatz()."""
    return g.form(common(g.teile[i], box(ort, halb)), g.stoffe[i])


def griffholz(stoff, oben, links=-9.0):
    """Maserung, die unter der Höhe oben (rechts von links) dem schrägen Griff folgt. Sonst schaut hinten am Griff das Hirnholz als Flecken heraus."""
    dreh = np.array([[-0.35, 0.94, 0], [-0.94, -0.35, 0], [0, 0, 1]], F)
    def g(p): w = stufe(oben - p[:, 1], 0, 0.25) * (p[:, 0] > links); return stoff.grain(p) * (1 - w) + stoff.grain(p @ dreh) * w
    return mit(stoff, grain=g)


def pistol():
    """Pistole."""
    g = waffe(ausruestung.pistol()[0], (-0.04, -0.48), 0.22, True); schaft, lauf, _, hahn, messing = g.teile; voll = cylinder((0.85, 0.15, 0), (1.265, 0.15, 0), 0.18)
    g.stoffe[0] = griffholz(g.stoffe[0], -0.10)
    umhuellen(g, [lauf, messing, voll], [(x, 0.15) for x in (-0.518, -0.49, 0.44, 0.47, 0.57, 0.60, 1.15, 1.20, 1.262)], rohr=True)
    umhuellen(g, [schaft, messing], [(0.77, -0.05), (0.72, -0.05), (0.32, -0.06), (-0.12, -0.05), (-0.42, -0.12), (-0.60, -0.38), (-0.72, -0.70), (-0.79, -0.95), (-0.83, -1.13), (-0.86, -1.23)], weit=0.28)
    ansatz(g, hahn, [(-0.17, -0.06), (-0.26, -0.02), (-0.42, 0.09), (-0.52, 0.27), (-0.45, 0.44), (-0.30, 0.47), (-0.13, 0.47)], 0.26, weit=0.12)
    ansatz(g, hahn, [(-0.48, 0.44), (-0.57, 0.53), (-0.69, 0.56)], 0.26)
    ansatz(g, hahn, [(-0.24, -0.16), (-0.27, -0.29), (-0.22, -0.39)])
    ansatz(g, ausschnitt(g, 4, (-0.2, -0.38, 0), (0.44, 0.23, 0.2)), [(0.14, -0.18), (0.12, -0.40), (-0.08, -0.54), (-0.34, -0.53), (-0.56, -0.47)]); return {"pistol": g}


def machine_gun():
    """Maschinengewehr. Eigene Formen: Das Bild in der Leiste ist seither gedrungener gemalt, Maße und Haltung in der Hand bleiben. Die Kolbenplatte steht dem Spieler eine Handbreit vor dem Auge:
    dunkler Stahl mit Riffeln, zwei Schrauben und schmalem Goldrand, als eigene Hülle viel feiner aufgelöst als der Rest."""
    x, beule, messing = ausruestung._x, ausruestung.beule, ausruestung.HUELSE; platte, m = ausruestung.PLATTE, (0.02, -0.32)
    lauf = cut(union(x(0.10, 1.36, 0.128, 0.120, 0.10), x(1.24, 1.40, 0.155, 0.168, 0.10)), x(1.30, 1.7, 0.095, y=0.10, rund=0.01)); mantel = union(x(0.08, 0.60, 0.140, y=0.10), *[x(a, a + 0.095, r, y=0.10, rund=0.028) for a, r in ((0.14, 0.215), (0.30, 0.205), (0.46, 0.195))])
    trommel = near(union(cylinder((*m, -0.16), (*m, 0.20), 0.310, rounding=0.05), cylinder((*m, 0.15), (*m, 0.225), 0.150, rounding=0.035)), (*m, 0), radius=0.42); ringe = [near(ring((0.72, 0.10, 0), (1, 0, 0), 0.135, 0.050), (0.72, 0.1, 0), radius=0.21), near(x(-0.62, -0.52, 0.175, y=0.05), (-0.57, 0.05, 0), radius=0.22)]
    patronen = [near(cylinder((*q, 0.12), (*q, 0.245), 0.047, rounding=0.018), (*q, 0.18), radius=0.09) for q in np.array(m) + 0.232 * np.stack([np.cos(np.radians(np.arange(6) * 60 + 12)), np.sin(np.radians(np.arange(6) * 60 + 12))], 1)]
    glatt = plate(curve([(-0.46, 0.17), (-0.72, 0.15), (-1.02, 0.14), (-1.36, 0.13), (-1.42, -0.16), (-1.40, -0.50), (-1.28, -0.55), (-1.00, -0.35), (-0.74, -0.14), (-0.46, -0.06)], steps=24), 0.27, 0.07); kolben = beule(glatt, lambda p: facets(p, 0.3, 4, (0.5, 1, 1)), 0.006)
    fuss = near(common(grow(glatt, 0.035), lambda p: p[:, 0] + 1.27), (-1.36, -0.2, 0), radius=0.46); hinten = lambda p: stufe(-p[:, 0], 1.33, 1.36)
    riffel = lambda p: hinten(p) * 0.012 * (1 - np.abs(np.sin(np.pi * p[:, 1] / 0.062))) * stufe(0.078 - np.abs(p[:, 2]), 0, 0.012) * stufe(0.150 - np.abs(p[:, 1] + 0.205), 0, 0.012)
    def saum(p): q = np.abs(p[:, 1:] - np.array([-0.205, 0], F)) - np.array([0.258, 0.056], F); return hinten(p) * (1 - stufe(np.abs(np.sqrt((np.maximum(q, 0) ** 2).sum(1)) + np.minimum(q.max(1), 0) - 0.042), 0.006, 0.012))
    schrauben = [(near(cut(ball((-1.415, y, 0), (0.030, 0.050, 0.050)), box((-1.46, y, 0), (0.030, 0.008, 0.08))), (-1.415, y, 0), radius=0.08), platte) for y in (0.035, -0.445)]
    griff_h = near(holm(curve([(-0.42, -0.06), (-0.50, -0.28), (-0.62, -0.56)], False, 4), [0.115, 0.11, 0.10, 0.10, 0.105, 0.11, 0.115, 0.125, 0.125], 0.12, 0.06), (-0.42, -0.1, 0), (-0.62, -0.56, 0), 0.18)
    schiene = near(holm([(0.06, -0.10), (0.60, -0.085), (0.78, -0.03)], [0.085, 0.08, 0.055], 0.11, 0.05), (0.1, -0.1, 0), (0.78, -0.03, 0), 0.15); holz = union(near(kolben, (-0.5, 0.0, 0), (-1.22, -0.16, 0), 0.46), griff_h, schiene)
    visier = near(holm([(1.24, 0.19), (1.22, 0.33)], [0.060, 0.045], 0.045, 0.02), (1.23, 0.26, 0), radius=0.16); hebel = near(common(union(rod((-0.34, 0.12, 0.15), (-0.34, 0.12, 0.27), 0.035), ball((-0.34, 0.12, 0.30), 0.065)), lambda p: 0.185 - p[:, 2]), (-0.34, 0.12, 0.23), radius=0.17)
    g = waffe([(union(near(lauf, (0.1, 0.1, 0), (1.40, 0.1, 0), 0.18), near(mantel, (0.08, 0.1, 0), (0.6, 0.1, 0), 0.23)), platte), (union(box((-0.24, 0.07, 0), (0.34, 0.195, 0.175), 0.05), near(box((-0.26, 0.275, 0), (0.22, 0.055, 0.12), 0.03), (-0.26, 0.27, 0), radius=0.30), trommel), STAHL_DUNKEL),
        (near(x(1.20, 1.375, 0.110, y=0.10), (1.28, 0.1, 0), radius=0.17), ausruestung.SEELE), (union(near(ring((*m, 0.180), (0, 0, 1), 0.306, 0.022), (*m, 0.17), radius=0.37), *patronen, *ringe), messing), (holz, griffholz(ausruestung.NUSS, -0.15, -0.85)),
        (lambda p: fuss(p) + riffel(p), mit(STAHL_DUNKEL, gloss=0.35, second=messing.labs, where=saum)), (near(common(grow(glatt, 0.045), lambda p: np.abs(p[:, 0] + 1.286) - 0.017), (-1.29, -0.2, 0), radius=0.46), messing), *schrauben], (-0.07, -0.35), 0.30, True)
    umhuellen(g, [lauf, mantel, cylinder((1.2, 0.10, 0), (1.399, 0.10, 0), 0.14), ringe[0]], [(a, 0.10) for a in (0.085, 0.15, 0.54, 0.575, 0.66, 0.68, 0.76, 0.78, 1.22, 1.27, 1.395)], rohr=True)
    umhuellen(g, [box((-0.24, 0.10, 0), (0.34, 0.23, 0.18), 0.05)], [(a, 0.10) for a in (-0.575, -0.54, 0.06, 0.095)], 0.35)
    umhuellen(g, [holz], [(0.0, -0.10), (0.06, -0.10), (0.60, -0.075), (0.78, -0.03), (0.82, -0.02)], weit=0.13)
    for stueck, dichte, ende in ((slice(0, 4), 1.4, False), (slice(3, 6), 3.0, True)):  # Kolben, dann seine Platte
        umhuellen(g, [holz, fuss, ringe[1]], [(-0.50, 0.05), (-0.74, 0.005), (-1.00, -0.10), (-1.25, -0.19), (-1.39, -0.18), (-1.425, -0.18)], 0.45, weit=0.36, stueck=stueck, dichte=dichte, unten=not ende, oben=ende)
    umhuellen(g, [holz], [(-0.44, -0.10), (-0.50, -0.28), (-0.62, -0.56), (-0.65, -0.65)], weit=0.16)
    g.huelle([(-0.165, 0.27, 0.27, 0.269), (-0.13, 0.315, 0.315, 0.314), (0.17, 0.328, 0.328, 0.327), (0.205, 0.290, 0.290, 0.289)], ecke=3, lage=stelle((*m, 0), (0, 0, 1), (0, 1, 0)))
    ansatz(g, g.form(visier, STAHL_DUNKEL), [(1.235, 0.22), (1.22, 0.36)]); ansatz(g, g.form(hebel, messing), [(-0.40, 0.12), (-0.34, 0.12), (-0.28, 0.12)], 0.30); return {"machine_gun": g}


def rocket_launcher():
    """Raketenwerfer, eigene Formen wie beim Maschinengewehr. Die Hand hält ihn an der hinteren Stütze, dann ragt der Trichter nicht in den Kopf. In den Trichter schaut der Spieler aus nächster Nähe:
    dunkler, gerippter Stahl mit Ruß und schmalem Goldrand, tief drinnen die Düse der Rakete zwischen ihren roten Flossen. Feiner aufgelöst als der Rest."""
    x, beule, messing, platte, leder_ = ausruestung._x, ausruestung.beule, ausruestung.HUELSE, ausruestung.PLATTE, ausruestung.DUNKLES_LEDER; R = 0.225; stab = x(-1.3, 1.5, R); rohr = near(cut(x(-1.00, 1.16, R), x(0.7, 1.5, R - 0.035)), (-1.0, 0, 0), (1.16, 0, 0), 0.25)
    winkel = lambda p: np.arctan2(p[:, 2], p[:, 1]); aussen = union(x(-1.36, -1.00, 0.44, 0.21, rund=0.03), ring((-1.35, 0, 0), (1, 0, 0), 0.425, 0.045)); innen = x(-1.7, -1.12, 0.40, 0.19, rund=0.01)
    trichter = near(cut(aussen, lambda p: innen(p) + 0.011 * (0.5 - 0.5 * np.cos(winkel(p) * 12)) * stufe(-p[:, 0], 1.14, 1.20)), (-1.2, 0, 0), radius=0.52); radius_ = lambda p: np.sqrt(p[:, 1] ** 2 + p[:, 2] ** 2)
    russ = mit(STAHL_DUNKEL, labs=STAHL_DUNKEL.labs * [[1], [1.05], [1.10], [1.02], [0.95]], gloss=0.4, second=STAHL_DUNKEL.labs * [0.45, 1, 1], where=lambda p: stufe(-p[:, 0], 1.05, 1.10) * (1 - stufe(radius_(p) + 0.05 * noise(p, 0.10, 2, seed=3), 0.20, 0.37)))
    mantel = near(beule(x(-0.66, 0.74, R + 0.075, rund=0.045), lambda p: 0.5 + 0.5 * np.cos(winkel(p) * 8), 0.010), (-0.66, 0, 0), (0.74, 0, 0), 0.34)
    ringe = union(*[near(strap(stab, (a, 0, 0), (1, 0, 0), b, h, 0.03), (a, 0, 0), radius=0.40) for a, b, h in ((1.09, 0.14, 0.075), (0.68, 0.10, 0.115), (-0.62, 0.10, 0.115), (-0.98, 0.10, 0.07))])
    leder = near(beule(strap(stab, (0.06, 0, 0), (1, 0, 0), 0.42, 0.115, 0.03), lambda p: waves(p, 0.30, 3), 0.010), (-0.1, 0, 0), (0.22, 0, 0), 0.40); naht_ = near(stitch(leder, Strokes([l for k in (-0.10, 0.22) for l in dashes([(k, -0.4), (k + 0.01, 0.4)], 0.08, 0.05, seed=3)]), 0.018), (-0.1, 0, 0), (0.22, 0, 0), 0.42)
    seele = union(near(cut(x(0.60, 1.162, R - 0.022, rund=0.01), x(0.72, 1.6, R - 0.055)), (0.65, 0, 0), (1.1, 0, 0), 0.24), near(x(-1.128, -1.08, 0.182, rund=0.004), (-1.10, 0, 0), radius=0.2)); spitze = near(move(turn(drehteil(curve([(0, 0.30), (0.03, 0.285), (0.09, 0.18), (0.130, 0.04), (0.140, -0.10), (0.140, -0.3), (0, -0.3)], False, 6)), roll=-90), (1.00, 0, 0)), (0.96, 0, 0), radius=0.38)
    duese = near(cut(x(-1.165, -1.10, 0.092, rund=0.010), x(-1.3, -1.11, 0.062, rund=0.004)), (-1.13, 0, 0), radius=0.12); flossen = near(union(*[turn(box((-1.13, 0.125, 0), (0.022, 0.050, 0.013), 0.004), pitch=w) for w in (0, 120, 240)]), (-1.13, 0, 0), radius=0.2)
    bogen = near(holm(curve([(-0.16, -0.68), (-0.34, -0.60), (-0.62, -0.59), (-0.84, -0.68)], False, 5), np.interp(np.linspace(0, 1, 16), [0, 0.5, 1], [0.10, 0.145, 0.10]), 0.21, 0.08), (-0.51, -0.66, 0), radius=0.54); stuetze = union(near(holm([(-0.44, -0.20), (-0.50, -0.56)], [0.15, 0.13], 0.14, 0.05), (-0.47, -0.38, 0), radius=0.33), bogen)
    griff_v = near(holm(curve([(0.30, -0.24), (0.25, -0.48), (0.15, -0.78)], False, 4), [0.12, 0.115, 0.105, 0.105, 0.11, 0.115, 0.125, 0.135, 0.135], 0.125, 0.06), (0.30, -0.24, 0), (0.15, -0.78, 0), 0.19)
    buegel = near(holm(curve([(0.62, -0.26), (0.60, -0.46), (0.42, -0.55), (0.20, -0.52)], False, 4), 0.036, 0.065, 0.02), (0.42, -0.42, 0), radius=0.33); abzug = near(holm(curve([(0.46, -0.26), (0.43, -0.34), (0.46, -0.42)], False, 3), 0.030, 0.035, 0.015), (0.45, -0.34, 0), radius=0.14)
    g = waffe([(rohr, platte), (trichter, russ), (near(ring((-1.374, 0, 0), (1, 0, 0), 0.449, 0.019), (-1.37, 0, 0), radius=0.5), messing), (ringe, messing), (union(mantel, griff_v), griffholz(ausruestung.NUSS, -0.32)), (union(leder, stuetze), leder_), (naht_, SCHNUR), (seele, ausruestung.SEELE), (duese, platte), (flossen, ausruestung.ROT), (spitze, ausruestung.ROT)], (0.15, -0.42), 0.22, True)
    masse = [rohr, aussen, ringe, mantel, leder, cylinder((-1.0, 0, 0), (1.16, 0, 0), 0.20), x(-1.395, -1.0, 0.44, 0.20)]; linie = [(a, 0.0) for a in (-1.39, -1.35, -1.04, -0.925, -0.90, -0.69, -0.66, 0.73, 0.76, 1.01, 1.03, 1.155)]
    umhuellen(g, masse, linie, rohr=True, stueck=slice(3, None), unten=False); umhuellen(g, masse, linie[::-1], rohr=True, stueck=slice(-4, None), unten=False, dichte=2.2)  # von vorn nach hinten: So ist die Scheibe ein oberer Deckel, die unteren sind gröber
    umhuellen(g, [spitze], [(a, 0.0) for a in (0.95, 1.08, 1.20, 1.285)], rohr=True, unten=False)
    umhuellen(g, [griff_v], [(0.29, -0.28), (0.24, -0.50), (0.165, -0.76), (0.14, -0.87)], weit=0.17)
    umhuellen(g, [stuetze], [(-0.44, -0.26), (-0.50, -0.56)], weit=0.17, oben=False, unten=False)
    umhuellen(g, [stuetze], [(-0.13, -0.69), (-0.17, -0.675), (-0.34, -0.60), (-0.62, -0.59), (-0.83, -0.675), (-0.88, -0.70)], weit=0.22)
    ansatz(g, g.form(buegel, messing), [(0.62, -0.31), (0.60, -0.46), (0.42, -0.55), (0.18, -0.52)]); ansatz(g, g.form(abzug, platte), [(0.455, -0.28), (0.43, -0.34), (0.455, -0.41)]); return {"rocket_launcher": g}


def crossbow():
    """Armbrust aus den Formen ihres Bilds: hinten der Kolben, vorn der gespannte Bogen quer. Der Spieler sieht vor allem den Kolben, darum ist er feiner aufgelöst."""
    g = waffe(ausruestung.armbrust(), (-0.03, -0.16), 0.29, True); schaft, schiene, arme, bauch, enden, rot, schnur, _, messing, bolzen, spitze, _ = g.teile; quer = (0, 1, 0)
    stock = [(1.045, -0.02), (1.00, -0.02), (0.72, -0.028), (0.48, -0.03), (0.16, -0.04), (-0.12, -0.055), (-0.30, -0.073), (-0.47, -0.10), (-0.72, -0.15), (-1.00, -0.22), (-1.20, -0.27), (-1.225, -0.276)]
    for stueck, dichte, ende in ((slice(0, 7), 1.0, False), (slice(6, 12), 1.8, True)): umhuellen(g, [schaft, schiene, messing], stock, 0.5, weit=0.30, stueck=stueck, dichte=dichte, unten=not ende, oben=ende)
    halb = [(0.875, 0, 0.0), (0.870, 0, 0.25), (0.815, 0, 0.52), (0.700, 0, 0.80), (0.550, 0, 1.02), (0.485, 0, 1.15), (0.485, 0, 1.28)]
    umhuellen(g, [arme, bauch, enden, rot], [(x, y, -z) for x, y, z in halb[:0:-1]] + halb, vor=quer, weit=0.25)
    sehne = ausschnitt(g, 6, (0.26, 0.10, 0), (0.30, 0.20, 1.30))
    for k in (1, -1): umhuellen(g, [sehne], [(0.485, 0.0, 1.185 * k), (0.26, 0.09, 0.60 * k), (0.035, 0.158, 0.0)], vor=quer, ecke=0, weit=0.1, nur=[sehne], unten=False, oben=False)
    buegel = ausschnitt(g, 7, (1.25, -0.03, 0), (0.30, 0.10, 0.30)); rund_ = [(0.97, -0.02, 0.098), (1.10, -0.03, 0.175), (1.22, -0.03, 0.130), (1.26, -0.03, 0.0)]
    umhuellen(g, [buegel], rund_ + [(x, y, -z) for x, y, z in rund_[-2::-1]], vor=quer, ecke=0, weit=0.1, nur=[buegel], unten=False, oben=False)
    g.huelle([(0.09, 0.088, 0.088, 0.02), (0.175, 0.078, 0.088, 0.02), (0.226, 0.040, 0.070, 0.01, -0.03)], unten=False, nur=[ausschnitt(g, 7, (0, 0.15, 0), (0.12, 0.10, 0.12))])
    ansatz(g, ausschnitt(g, 7, (-0.37, -0.32, 0), (0.44, 0.17, 0.10)), [(0.0, -0.18), (-0.16, -0.31), (-0.48, -0.36), (-0.755, -0.429)], weit=0.1)
    umhuellen(g, [bolzen], [(0.06, 0.150), (1.195, 0.150)], ecke=0, weit=0.1, nur=[bolzen], oben=False); umhuellen(g, [spitze], [(1.192, 0.150), (1.25, 0.150), (1.53, 0.150)], ecke=0, weit=0.15, nur=[spitze])
    ansatz(g, ausschnitt(g, 11, (0.26, 0.225, 0), (0.20, 0.052, 0.03)), [(0.115, 0.205), (0.15, 0.215), (0.33, 0.205), (0.40, 0.185)], weit=0.12); return {"crossbow": g}


def sling():
    """Schleuder: zwei gedrehte Schnüre hängen aus der Faust und halten die Ledertasche mit dem Stein. Sie hängt immer nach unten, denn wer schießt, hebt im Spiel den Arm nach vorn."""
    stein = near(uneven(ball((0, -1.21, 0), (0.31, 0.29, 0.28)), lambda p: facets(p, 0.26, 3), 0.026), (0, -1.21, 0), radius=0.36); leder = mit(GURT, labs=GURT.labs * [1.18, 1, 1]); hoch = lambda x: 0.75 * x ** 2  # zu den Schnüren hin steigt der Rand
    tasche = near(uneven(cut(ball((0, -1.30, 0), (0.56, 0.29, 0.325)), lambda p: -1.335 + hoch(p[:, 0]) - p[:, 1], ball((0, -1.22, 0), (0.50, 0.28, 0.275))), lambda p: waves(p, 0.3, 4), 0.012), (0, -1.32, 0), radius=0.62)
    saum = near(stitch(tasche, Strokes(dashes([(x, -1.405 + hoch(x)) for x in np.linspace(-0.44, 0.44, 15)], 0.070, 0.045, seed=2)), 0.016), (0, -1.32, 0), radius=0.62)
    schnuere = [near(union(rope([(0.50 * k, -1.14, 0), (0.33 * k, -0.76, 0), (0.15 * k, -0.34, 0), (0.05 * k, 0.12, 0)], 0.036, 9), ball((0.505 * k, -1.145, 0), (0.066, 0.075, 0.075)), ball((0.475 * k, -1.075, 0), (0.050, 0.045, 0.052))), (0.52 * k, -1.2, 0), (0.05 * k, 0.12, 0), 0.13) for k in (1, -1)]
    ende = near(union(rope([(-0.03, 0.05, 0.06), (-0.16, -0.20, 0.10), (-0.15, -0.52, 0.09)], 0.032, 9), ball((-0.150, -0.50, 0.09), 0.056)), (-0.03, 0.05, 0.06), (-0.15, -0.55, 0.09), 0.15)
    g = waffe([(stein, KIESEL), (tasche, leder), (saum, FADEN), *[(q, SCHNUR) for q in schnuere], (ende, SCHNUR)], (0, 0), 0.25); g.lage = (matrix(yaw=60), *g.lage[1:])  # schräg zur Schussrichtung: von vorn und von der Seite sieht man die Schlaufe
    stein, tasche, saum, *schnuere, ende = g.teile
    g.huelle([(-1.40, 0.23, 0.205, 0.19), (-1.22, 0.318, 0.288, 0.27), (-1.05, 0.255, 0.230, 0.21), (-0.93, 0.115, 0.105, 0.09)], unten=False, nur=[stein])
    g.huelle([(-1.590, 0.15, 0.09, 0.08), (-1.545, 0.33, 0.19, 0.17), (-1.44, 0.490, 0.282, 0.25), (-1.330, 0.560, 0.326, 0.30), (-1.328, 0.505, 0.280, 0.25), (-1.44, 0.34, 0.185, 0.16)], biegen=lambda p: p + np.stack([0 * p[..., 0], hoch(p[..., 0]) * stufe(p[..., 1], -1.58, -1.34), 0 * p[..., 0]], -1), nur=[tasche, saum])  # über den Rand und innen wieder hinunter
    for q, k in zip(schnuere, (1, -1)): umhuellen(g, [q], [(0.525 * k, -1.205), (0.505 * k, -1.145), (0.475 * k, -1.06), (0.445 * k, -1.01), (0.33 * k, -0.76), (0.15 * k, -0.34), (0.05 * k, 0.10)], ecke=0, weit=0.12, nur=[q], unten=False)
    umhuellen(g, [ende], [(-0.03, 0.04, 0.06), (-0.16, -0.20, 0.10), (-0.152, -0.43, 0.092), (-0.150, -0.50, 0.09), (-0.150, -0.55, 0.09)], ecke=0, weit=0.12, nur=[ende], unten=False); return {"sling": g}


def pebble():
    """Runder Stein: Schleudergeschoss und, größer gezeigt, Kanonenkugel. Das Spiel misst seine Höhe (y) als Länge des Geschosses.
    Wenig Hell und Dunkel: Er fliegt mit der Oberseite voran, gemaltes Licht von oben stünde dann falsch."""
    g = waffe([(uneven(ball((0, 0, 0), (0.50, 0.46, 0.48)), lambda p: 0.8 * facets(p, 0.42, 3) + 0.2 * noise(p, 0.30, 2, seed=2), 0.045), werk(["#3b3a42", "#5b5a5d", "#7d7b78", "#a09c92", "#c6bfb0"], grain=lambda p: 0.7 * facets(p, 0.42, 3) + 0.3 * noise(p, 0.10, 2, seed=6), grain_by=0.45))], (0, 0), 0.36)
    g.huelle([(y, r, r * 0.96, r * 0.94) for y, r in ((-0.455, 0.15), (-0.38, 0.30), (-0.20, 0.462), (0.0, 0.508), (0.20, 0.462), (0.38, 0.30), (0.455, 0.15))], ecke=2); return {"pebble": g}


STEIN_ZAHN = werk(["#1f1d28", "#3f3c45", "#686462", "#968e7e", "#d0c4aa"], gloss=0.1, tight=10, grain=lambda p: facets(p, 0.035, 5), grain_by=0.5, edge=0.9)
ALLE_FIGUREN = [gatherer, clubman, spearman, slinger, swordsman, archer, crossbowman, knight, pistoleer, machine_gunner, rocketeer, leader, mage, healer, warrior, builder, marksman]
WERKZEUG = [wood_pickaxe, stone_pickaxe, bronze_pickaxe, iron_pickaxe, wood_axe, stone_axe, bronze_axe, iron_axe, wood_shovel, stone_shovel, bronze_shovel, iron_shovel, wood_sword, stone_sword, bronze_sword, iron_sword]
ALLE_WAFFEN = [club, sling, spear, bow, crossbow, pistol, machine_gun, rocket_launcher, arrow, pebble, rocket, *WERKZEUG]
NAH = {machine_gun: 1, rocket_launcher: 1, **{mach: 2 for mach in (bow, crossbow, pistol, *WERKZEUG)}}  # hält auch der Spieler, groß vor der Kamera: feinere Bilder (Teiler von BLATT, sonst 4)


# --- Alles machen -----------------------------------------------------------------------------------------------------

def koepfe_der_feinde(wahl, probe):
    """Nur der Kopf jeder Einheit noch einmal, mit grimmigem Gesicht, nach assets/units/foes/, für die Falkenleute ohne Streifen nach foes/falcon/. figure.gd tauscht ihn aus, sobald die Figur zu einem fremden Volk gehört."""
    global FEIND, STREIFEN; FEIND = True
    for mach, volk in [(mach, volk) for mach in ALLE_FIGUREN[:12] for volk in ("", "falcon")]:
        name = mach.__name__; t = time.time(); STREIFEN = not volk; ziel = os.path.join(PROBE, "feinde", volk) if probe else os.path.join(ZIEL, "units", "foes", volk)
        if wahl and name not in wahl: continue
        os.makedirs(ziel, exist_ok=True); blatt_, netz = bauen({"head": mach()["head"]}, 256 if probe else 1024 if mach is archer else 512, 1 if probe else 2, 5 if probe else RAND)  # die Kapuze des Bogenschützen steht im Kampf oft groß im Bild
        j = {"asset": {"version": "2.0", "generator": "figuren.py"}, "scene": 0, "scenes": [{"name": name, "nodes": [0]}], "nodes": [{"name": "head", "mesh": 0}], "meshes": [], "accessors": [], "bufferViews": [], **_stoff(name)}; daten = bytearray()
        j["meshes"].append({"name": name + "-head", "primitives": [_netz(j, daten, netz["head"], KOPF_MASS)]}); _glb(os.path.join(ziel, name + ".glb"), j, bytes(daten)); _bild(ziel, name, blatt_); kopf_ganz(ziel, name, f"{name}_{name}-head"); print(f"Feind {volk} {name}: {len(netz['head'][3])} Dreiecke, {time.time() - t:.0f} s", flush=True)


if __name__ == "__main__":
    if "--feinde" in sys.argv: koepfe_der_feinde([a for a in sys.argv[1:] if not a.startswith("-")], "--probe" in sys.argv); sys.exit()
    wahl = [a for a in sys.argv[1:] if not a.startswith("-")]; probe = "--probe" in sys.argv; ansichten = os.path.join(PROBE, "figuren"); os.makedirs(ansichten, exist_ok=True)
    for mach in ALLE_FIGUREN + ALLE_WAFFEN:
        name = mach.__name__; allein = mach in ALLE_WAFFEN
        if wahl and name not in wahl: continue
        t = time.time(); print(name, flush=True); ding = mach()
        if mach in (gatherer, mage, healer, warrior, builder, marksman):
            for r in ding["arm-right"].huellen: r.dichte *= 2.0  # dieser Arm des Spielers füllt aus der Ich-Sicht die Ecke des Bildschirms
        blatt_, netz = bauen(ding, (BLATT // NAH.get(mach, 4) if allein else BLATT) // (2 if probe else 1), 1 if probe else 2)
        # shortcut: "neu" (für Godot unsichtbar), solange die alten grauen Modelle arrow und rocket noch gebraucht werden, danach streichen
        waffen = os.path.join(ZIEL, "weapons", "neu" if mach in (arrow, rocket) else "")
        if not probe: speichern_ding(waffen, name, blatt_, netz[name]) if allein else speichern_figur(os.path.join(ZIEL, "units"), name, blatt_, netz)
        tafel(os.path.join(ansichten, name + ".png"), blatt_, netz, **({"gelenke": {name: np.array([0, 1.45, 0]) - (netz[name][0].min(0) + netz[name][0].max(0)) / 2}, "spanne": 1.15 * np.ptp(netz[name][0], 0).max()} if allein else {}))
        Image.fromarray((blatt_[..., :3] * 255).astype(np.uint8)).save(os.path.join(ansichten, name + "_blatt.png")); print(f"  {time.time() - t:.0f} s", flush=True)
