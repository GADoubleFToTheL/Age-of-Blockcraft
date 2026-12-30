"""Woran man die Häuser der drei Gegner-Völker erkennt: Aufsteckteile für Lager, Hütte, Kaserne und Burg, dazu die drei Fahnenzeichen.
Die Häuser selbst bleiben, wie sie sind (haeuser.py). Welches Haus welches Teil trägt, steht in data/ai.json unter "nations".

  Eberleute    zwei große Hauer, ein U über dem Dach, dazu Borstenkämme und Fell. Zwischen den Hauern hängt das Tuch mit dem Eberkopf
  Falkenleute  hohe Stangen mit langen Wimpeln, am First Fächer aus gebänderten Federn. Fahne mit dem Falkenkopf
  Köhlerleute  verkohlte Stämme, oben gekreuzt wie ein A, dazu qualmende Meiler. Fahne mit dem brennenden Meiler

Unter 1,9 Blöcken bleibt der Platz rund ums Haus frei, denn dort arbeiten Leute. Nur der Meiler steht daneben, in der Ecke, in der niemand arbeitet.
Das Bild ist das der Häuser (assets/buildings/haeuser.png).

python3 voelkerhaeuser.py                  baut alle Teile nach assets/buildings/nations/ und malt die Zeichen nach assets/icons/nations/
python3 voelkerhaeuser.py boar_hut boar    nur dieses Teil und dieses Zeichen
"""
from haeuser import *

GRUND = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../..")); ZIEL = os.path.join(GRUND, "assets/buildings/nations")
HELL, DUNKEL, GLUTROT = (1.0, 0.95, 0.82), (0.036, 0.022, 0.026), (1.0, 0.28, 0.03)
# Farben der Ecken: Das Spiel nimmt sie als Licht mit dem Bild mal. 0,2 ist also halb so hell, 0,05 ein Viertel. Über 1 geht nichts, Helles braucht ein helles Feld
KOHLE = v3(0.15, 0.15, 0.22)  # verkohlte Rinde
ERDE, ASCHE = v3(0.115, 0.085, 0.10), v3(0.46, 0.50, 0.72)  # Erde über dem Meiler, oben liegt helle Asche. Beides auf dem Feld „putz“
BORSTE, BORSTE_HELL, PELZ = v3(0.11, 0.08, 0.075), v3(0.84, 0.64, 0.48), v3(0.36, 0.23, 0.20)
ELFENBEIN = v3(1.0, 0.91, 0.70)


# --- Fahnenzeichen: Schichten aus (Farbe, Vielecke), Größe 1, y nach oben. zeichenbild malt dieselben Formen als kleines Bild ---

def spiegeln(teile): return teile + [[(-x, y) for x, y in t[::-1]] for t in teile]
def band(punkte, breiten): p = weich(punkte, 2 * len(punkte) - 2); b = np.interp(np.linspace(0, 1, len(p)), np.linspace(0, 1, len(breiten)), breiten); t = eins(np.gradient(p, axis=0)); n = np.stack([-t[:, 1], t[:, 0]], 1) * b[:, None] / 2; return [[tuple(q) for q in (p[i] - n[i], p[i + 1] - n[i + 1], p[i + 1] + n[i + 1], p[i] + n[i])] for i in range(len(p) - 1)]
def rundum(mitte, punkte): return [mitte, *punkte, punkte[0]]
def scheibe(x, y, r): return [(x + r * COS(a), y + r * SIN(a)) for a in np.arange(12) * PI / 6]
def links(q): a = np.asarray(q, float); b = np.roll(a, -1, 0); return q if (a[:, 0] * b[:, 1] - b[:, 0] * a[:, 1]).sum() > 0 else q[::-1]  # Drehsinn, sonst sieht man die Fläche nur von hinten

EBER = [(HELL, [[(-0.33, -0.62), (-0.27, -0.94), (0.27, -0.94), (0.33, -0.62), (0.24, -0.30), (-0.24, -0.30)], [(-0.24, -0.30), (0.24, -0.30), (0.50, 0.02), (0.55, 0.30), (0.34, 0.54), (0, 0.60), (-0.34, 0.54), (-0.55, 0.30), (-0.50, 0.02)]]
    + spiegeln([[(0.36, 0.50), (0.56, 0.24), (0.98, 0.52), (1.00, 0.86), (0.62, 0.78)]]) + [[(-0.24, 0.52), (-0.04, 0.57), (-0.20, 0.86)], [(-0.13, 0.56), (0.13, 0.56), (0.0, 1.04)], [(0.04, 0.57), (0.24, 0.52), (0.20, 0.86)]] + spiegeln(band([(0.24, -0.74), (0.66, -0.80), (0.98, -0.46), (0.92, 0.10)], [0.27, 0.27, 0.20, 0.02]))),
    (DUNKEL, spiegeln([[(0.10, 0.06), (0.22, -0.04), (0.40, 0.08), (0.38, 0.24)], [(0.07, -0.86), (0.18, -0.86), (0.17, -0.66), (0.08, -0.66)]]))]
FALKE = [(DUNKEL, [rundum((-0.18, 0.14), [(0.30, -0.52), (0.44, -0.24), (0.52, 0.02), (0.50, 0.44), (0.34, 0.70), (0.06, 0.88), (-0.32, 0.88), (-0.64, 0.66), (-0.84, 0.28), (-0.92, -0.16), (-1.06, -0.62), (-0.74, -0.52), (-0.72, -0.98), (-0.40, -0.70), (-0.22, -1.08), (0.0, -0.72), (0.24, -0.96)]),
    rundum((0.64, 0.18), [(0.40, -0.08), (0.62, -0.10), (0.72, -0.44), (0.94, -0.22), (1.02, 0.04), (0.93, 0.30), (0.72, 0.47), (0.40, 0.55)])]),
    (HELL, [rundum((0.78, 0.10), [(0.49, 0.01), (0.66, 0.01), (0.77, -0.10), (0.78, -0.29), (0.88, -0.15), (0.92, 0.05), (0.84, 0.25), (0.68, 0.38), (0.50, 0.43)]), scheibe(0.12, 0.38, 0.175)] + band([(-0.10, 0.02), (-0.40, -0.02), (-0.56, -0.24), (-0.50, -0.52)], [0.05, 0.17, 0.20, 0.03])),
    (DUNKEL, [scheibe(0.14, 0.36, 0.095), [(-0.16, 0.66), (-0.14, 0.52), (0.34, 0.36), (0.38, 0.52)]])]  # die Braue liegt schräg über dem Auge, sonst schaut er freundlich
MEILER = [(HELL, [t for x in (-0.80, -0.41, 0.41, 0.80) for t in band([(x, -0.80), (x * 0.99, -0.40), (x * 0.78, 0.0), (x * 0.30, 0.30)], [0.31, 0.32, 0.27, 0.15])] + band([(0, -0.36), (0, -0.10), (0, 0.10), (0, 0.30)], [0.30, 0.30, 0.24, 0.16]) + [[(-1.02, -1.02), (1.02, -1.02), (1.02, -0.86), (-1.02, -0.86)]]),
    (GLUTROT, [rundum((0.02, 0.56), [(-0.24, 0.35), (0.22, 0.35), (0.38, 0.52), (0.40, 0.74), (0.30, 0.98), (0.20, 0.76), (0.12, 0.98), (-0.08, 1.18), (-0.10, 0.92), (-0.28, 0.78), (-0.38, 0.56)]), [(-0.17, -0.80), (0.17, -0.80), (0.17, -0.58), (0.0, -0.42), (-0.17, -0.58)]])]


def fahnentuch(h, mitte, breit, lang, zeichen, saum, r=0.40, z=0.0):
    """Hängendes Tuch in Volksfarbe, auf beiden Seiten das Zeichen. mitte: Mitte der Oberkante. saum(x) für x von -1 bis 1: so viel länger hängt es dort."""
    a, b = h.r.random(2) * 6.28; G = np.array([[(mitte[0] + x * breit / 2 * (1 - 0.04 * v), mitte[1] - lang * v - saum(x) * max(0, v - 0.75) * 4 - 0.02 * COS(x * 3 + a) * (v == 0), mitte[2] + 0.030 * v * SIN(x * 4.5 + b + v * 2)) for x in np.linspace(-1, 1, 9)] for v in np.linspace(0, 1, 5)]); h.tuch(G, "tuch", 0.022)
    for i, (farbe, teile) in enumerate(zeichen): [aufnaeher(h, G, [links(t) for t in teile], 0.5, 0.48, r, s, 0.022 + 0.014 * i, farbe) for s in (1, -1)]
    return G


# --- Bausteine --------------------------------------------------------------------------------------------------------

def spitzen(h, von, zug_):
    """Farbe entlang eines Stücks: zug_(Anteil des Wegs) -> Farbe. von: (Punkte der Linie)."""
    q = h.stuecke[-1]; P = np.asarray(von); t = np.sqrt(((q["P"][:, :, None] - P) ** 2).sum(-1)).argmin(-1) / (len(P) - 1); q["C"] = q["C"] * zug_(t[..., None])


def zahn(h, punkte, r):
    """Riesiger Eberzahn: am Grund bräunlich, die Spitze dunkel. Unten eine Wicklung aus Seil. Als Elfenbein dient das weiße Tuch, die Falten laufen längs. Putz hat dunkle Risse, damit sähe er aus wie ein geschälter Ast."""
    P = weich(punkte, 14); grat(h, P, r, 0.02, "tuch", 8, (None, None)); s = h.stuecke[-1]; o = np.array(FELDER["tuch"][:2]); s["uv"] = o + [40, 8] + (s["uv"] - o)[..., ::-1] * [1.6, 0.46]; s["C"] = np.ones_like(s["C"]); spitzen(h, P, lambda t: zug(zug(v3(0.36, 0.19, 0.10), ELFENBEIN, np.clip(t / 0.24, 0, 1)), v3(0.065, 0.032, 0.022), np.clip((t - 0.78) / 0.15, 0, 1)))
    for i in range(4): m = P[1] + (P[2] - P[1]) * (i * 0.36); q, o, _ = rahmen(P[2] - P[1]); a = np.arange(9) * 2 * PI / 9; h.seil(m + (COS(a) * (r + 0.02))[:, None] * q + (SIN(a) * (r + 0.02))[:, None] * o, 0.034, 4, True)


def borsten(h, a, b, hoch=0.45, dicht=0.055, dick=0.034):
    """Borstenkamm entlang einer Linie, wie auf dem Rücken eines Ebers: schmale steife Büschel, alle nach b hin gekämmt, zur Mitte am längsten, unten fast schwarz, die Spitzen hell. Senkrecht und breit sähen sie aus wie ein Zaun."""
    a, b = np.asarray(a, float), np.asarray(b, float); l = np.sqrt(((b - a) ** 2).sum()); n = max(4, int(l / dicht)); v = eins(b - a); q = eins(np.cross(OBEN, v)); r = h.r; w = np.arange(3) * 2 * PI / 3
    for i in range(n + 1):
        t = i / n; s = (-1, 1, 0)[i % 3]; m = zug(a, b, t) + q * s * 0.05; k = hoch * (0.60 + 0.42 * SIN(PI * t)) * r.uniform(0.70, 1.20); d = eins(OBEN + q * (s * 0.24 + r.normal(0, 0.07)) + v * r.uniform(0.05, 0.30)); kamm = v * k * r.uniform(0.10, 0.34); x, y = v * 1.7, eins(np.cross(v, d))
        h.loft([m + d * k * o + kamm * o * o + (COS(w) * g)[:, None] * x + (SIN(w) * g)[:, None] * y for o, g in ((-0.12, dick), (0.50, dick * 0.72), (1.0, 0.004))], "fell", "u", strecken=(0.1, 0.9), kante=70, farbe=v3(1, 1, 1)); spitzen(h, [m, m + d * k], lambda o: zug(BORSTE, BORSTE_HELL, o ** 1.6))


def pelz(h, punkte, breit, quer=(1, 0, 0), reihen=4):
    """Fell über einer Schräge: Streifen mit zottigem Rand, die obere Reihe liegt über der unteren. punkte: Linie von oben nach unten."""
    p = np.asarray(punkte, float); quer = np.asarray(quer, float); st = np.concatenate([[0], np.cumsum(np.sqrt((np.diff(p, axis=0) ** 2).sum(1)))]); st /= st[-1]; an = lambda t: np.array([np.interp(t, st, p[:, i]) for i in range(3)]); x = np.linspace(-0.5, 0.5, 6)
    for i in range(reihen)[::-1]:
        a, b = an(i / reihen), an(min(1, (i + 1.35) / reihen)); n = eins(np.cross(quer, b - a)); dreht = n[1] < 0; n = -n if dreht else n; k = breit * (1 - 0.10 * (i % 2) + 0.05 * h.r.normal()); z = h.r.uniform(-0.05, 0.05, 6); h.loft([[a + quer * k * u + n * 0.05 for u in x], [zug(a, b, 0.55) + quer * k * 1.03 * u + n * 0.085 for u in x], [b + (b - a) * w + quer * k * u + n * 0.055 for u, w in zip(x, z)]], "fell", "u", zu=False, strecken=(0, 1), kante=80, um=dreht, farbe=PELZ * h.r.uniform(0.8, 1.15))


def feder(h, fuss, hin, lang, breit, normale, schwung=0.10, seitlich=0.0):
    """Schwungfeder eines Falken: schmal am Kiel, spitz am Ende, hell mit zwei dunklen Binden, die in der Mitte zurückspringen, und dunkler Spitze."""
    d = eins(np.asarray(hin, float)); n = eins(np.asarray(normale, float)); q = eins(np.cross(d, n)); f = np.asarray(fuss, float); t = [1.0, 0.90, 0.80, 0.68, 0.61, 0.48, 0.41, 0.20, 0.0]; b = np.interp(t, [0, 0.2, 0.42, 0.62, 0.8, 0.9, 1.0], [0.30, 0.75, 1.0, 0.95, 0.66, 0.40, 0.03])
    G = np.array([[f + d * lang * (a + 0.05 * abs(x) * (0.1 < a < 0.95)) + q * (breit * k * x + seitlich * lang * a * a) - n * (schwung * lang * a * a + 0.05 * abs(x)) for x in (-1, 0, 1)] for a, k in zip(t, b)]); h.tuch(G, "leinen", 0.026, stoff="haus", farbe=v3(1, 1, 1)); s = h.stuecke[-1]
    m = ((s["P"].mean(1) - f) @ d) / lang; dunkel = (m > 0.83) | ((m > 0.64) & (m < 0.71)) | ((m > 0.44) & (m < 0.51)); s["C"] = np.where(dunkel[:, None, None], v3(0.25, 0.165, 0.14), zug(v3(0.60, 0.46, 0.36), v3(1.0, 0.96, 0.88), np.clip(m / 0.45, 0, 1)[:, None, None])) * np.ones_like(s["C"])


def schwinge(h, ort, seite, federn, breit=0.13, pfeil=18):
    """Ausgebreitete Schwinge, die zur Seite steht: Federn, die sich unten überdecken, davor das Deckgefieder in Volksfarbe. Innen die längsten, nach außen kürzer und gebogen: Alle gleich lang wären sie das Rad eines Truthahns. federn: (Grad von oben nach außen, Länge). Am Fuß eine Wicklung aus Seil."""
    c, s = COS(np.radians(pfeil)), SIN(np.radians(pfeil)); n = v3(seite * s, 0, c); o = np.asarray(ort, float); hin = lambda w: v3(SIN(np.radians(w)) * c * seite, COS(np.radians(w)), -SIN(np.radians(w)) * s)
    for i, (w, l) in enumerate(federn): feder(h, o + n * 0.022 * i, hin(w), l, breit, n, 0.10, 0.14 * seite)
    w = np.linspace(federn[0][0] - 7, federn[-1][0] + 7, 2 * len(federn) + 1); r = np.interp(w, *zip(*federn)) * np.where(np.arange(len(w)) % 2, 0.47, 0.37)
    for z in (0.022 * len(federn) + 0.03, -0.05): h.tuch([[o + hin(a) * l * k + n * (z * (1.1 - 0.5 * k) + (0.012 if i % 2 else 0)) for i, (a, l) in enumerate(zip(w, r))] for k in (1.0, 0.55, 0.12)], "tuch", 0.02)
    d = hin((federn[0][0] + federn[-1][0]) / 2); h.stamm(o - d * 0.16, o + d * 0.22, 0.10, 0.13, 0, 1, 7, "stange", ("hirn3", "hirn3")); q, k, _ = rahmen(d); a = np.arange(9) * 2 * PI / 9; [h.seil(o + d * (0.02 + 0.06 * i) + (COS(a) * 0.135)[:, None] * q + (SIN(a) * 0.135)[:, None] * k, 0.036, 4, True) for i in range(3)]


def stange(h, fuss, hoch, wimpel=(), r=0.055, neigt=(0, 0)):
    """Hohe Stange mit langen Wimpeln im Wind. wimpel: (Abstand von oben, Länge, Breite)."""
    f = np.asarray(fuss, float); o = f + v3(neigt[0], hoch, neigt[1]); h.stamm(f, o, r, r * 0.66, 0.02, 2, 6, "stange", (None, "hirn3")); L, Q = v3(COS(-0.35), 0, SIN(-0.35)), v3(-SIN(-0.35), 0, COS(-0.35))
    for i, (ab, lang, breit) in enumerate(wimpel): p = h.r.random() * 6; h.tuch([[zug(o, f, ab / hoch) + v3(0, -0.04 - breit * v * (1 - 0.45 * a) - 0.12 * a ** 1.5 * lang - 0.05 * SIN(a * 8 + p), 0) + L * (a * lang * (1 - 0.30 * (1 - abs(2 * v - 1)))) + Q * (0.13 * SIN(a * 7 + v * 0.7 + p) * a) for a in np.linspace(0, 1, 8)] for v in np.linspace(0, 1, 3)], "banner", 0.018)
    for w, l in ((-0.55, 0.62), (0.42, 0.52)): feder(h, o - v3(0, 0.03, 0), v3(w, -1, 0), l, 0.075, (0, 0, 1), 0)  # an der Spitze baumeln zwei Federn
    return o


def kohlstamm(h, a, b, r=0.14):
    """Verkohlter Stamm, das obere Ende grau von Asche."""
    w = h.stamm(a, b, r, r * 0.86, 0.04, 4, 7, "rinde", ("hirn1", "hirn1"), 0.07, farbe=KOHLE)
    for s in h.stuecke[-3:]: t = np.clip((s["P"][..., 1:2] - w[-1][1] + 0.9) / 0.9, 0, 1); s["C"] = s["C"] * (1 + 1.1 * t)


def meiler(h, ort, r, hoch):
    """Kohlenmeiler: runder Haufen aus Scheiten, oben mit Erde und Asche abgedeckt. Unten glühen die Zuglöcher, oben qualmt es. Der Fuß reicht tief in den Boden, denn neben dem Haus ist das Gelände nicht eben."""
    x, y, z = ort; o = np.array(ort, float); kreis_ = lambda q, hh, n=8: np.stack([x + COS(np.arange(n) * 2 * PI / n) * q, np.full(n, y + hh), z - SIN(np.arange(n) * 2 * PI / n) * q], 1)
    h.gedreht(ort, [(r * 1.04, -2.5), (r * 1.08, 0.03), (r * 0.96, 0.09)], 12, "putz", uneben=0.03, farbe=ERDE); h.gedreht(ort, [(r * 0.97, 0.03), (r * 1.0, hoch * 0.46)], 12, "stapel", uneben=0.02, farbe=v3(0.34, 0.25, 0.25))
    h.gedreht(ort, [(r * 1.08, hoch * 0.40), (r * 1.05, hoch * 0.50), (r * 0.90, hoch * 0.72), (r * 0.62, hoch * 0.90), (r * 0.30, hoch * 0.98)], 12, "putz", uneben=0.05, farbe=ERDE); s = h.stuecke[-1]; s["C"] = zug(ERDE, ASCHE, np.clip((s["P"][..., 1:2] - y - hoch * 0.5) / (hoch * 0.45), 0, 1))
    h.deckel(kreis_(r * 0.34, hoch * 0.975), "glut", stoff="glow", zeigt=(0, 1, 0), farbe=v3(1, 1, 1)); h.feuer.append((o + OBEN * hoch * 1.2, 0.5, 1.0))
    for w in np.radians([20, 80, 140, 200, 260, 320]): n, q = v3(SIN(w), 0, COS(w)), v3(COS(w), 0, -SIN(w)); m = o + n * (r * 1.01) + OBEN * hoch * 0.25; h.viereck([m - q * 0.085 - OBEN * 0.07, m + q * 0.085 - OBEN * 0.07, m + q * 0.06 + OBEN * 0.08, m - q * 0.06 + OBEN * 0.08], "glut", "glow", v3(1, 1, 1), voll=False); h.feuer.append((m + n * 0.12, 0.36, 0.9))
    for i, w in enumerate(np.radians([50, 110, 170, 230, 290, 350])): n, m = v3(SIN(w), 0, COS(w)), v3(SIN(w + 0.5), 0, COS(w + 0.5)); h.stamm(o + n * r * 1.22 - OBEN * 0.05, o + n * r * 1.13 + OBEN * hoch * 0.55, 0.06, 0.055, 0.01, 1, 6, "rinde", (None, None), farbe=KOHLE * 1.3); h.stamm(o + n * r * 1.13 + OBEN * hoch * 0.55, o + m * r * 0.34 + OBEN * hoch * (1.16 + 0.12 * (i % 2)), 0.055, 0.045, 0.01, 1, 6, "rinde", (None, "hirn1"), farbe=KOHLE * 1.5)


def dreibein(h, fuesse, kreuz, ueber, r):
    """Verkohlte Stämme, die sich oben kreuzen und noch ein Stück darüber hinaus ragen, an der Kreuzung ein dickes Seil."""
    k = np.asarray(kreuz, float)
    for i, f in enumerate(fuesse): f = np.asarray(f, float); d = eins(k - f); versatz = eins(np.cross(d, OBEN)) * r * 0.9; kohlstamm(h, f, k + versatz + d * ueber * h.r.uniform(0.85, 1.15), r)
    a = np.arange(10) * 2 * PI / 10
    for i in range(4): q = r * 2.1; h.seil(np.stack([k[0] + COS(a) * q, k[1] - 0.12 + 0.075 * i + 0.03 * SIN(a * 2 + i), k[2] + SIN(a) * q], 1), 0.042, 5, True)


def mast(h, unten, oben, tuch, zeichen, breit, lang, saum, r=0.40, quer="stange", farbe=None):
    """Mast mit Querholz, daran das Fahnentuch."""
    u, o = np.asarray(unten, float), np.asarray(oben, float); mehr = {} if farbe is None else {"farbe": farbe}; h.stamm(u, o, 0.075, 0.055, 0.015, 2, 7, quer, (None, "hirn1"), **mehr); y = o[1] - 0.20; h.stamm((o[0] - breit / 2 - 0.13, y, o[2] + 0.06), (o[0] + breit / 2 + 0.13, y + 0.02, o[2] + 0.06), 0.045, 0.040, 0.01, 1, 6, quer, ("hirn1", "hirn1"), **mehr)
    for s in (-1, 1): a = np.arange(7) * 2 * PI / 7; h.seil(np.stack([np.full(7, o[0] + s * breit * 0.40), y + COS(a) * 0.066, o[2] + 0.06 + SIN(a) * 0.066], 1), 0.022, 4, True)
    return fahnentuch(h, (o[0], y - 0.05, o[2] + 0.10), breit, lang, zeichen, saum, r)


SPITZ = lambda x: 0.22 * (1 - abs(x)); SCHWALBE = lambda x: 0.24 * abs(x); ZACKEN = lambda x: 0.13 * abs(SIN(x * 2 * PI))


# --- Eberleute --------------------------------------------------------------------------------------------------------

def boar_storehouse(h):
    """Zwei Hauer, größer als ein Mann, steigen aus dem Dach auf. Dazwischen hängt an einem Seil das Tuch mit dem Eberkopf."""
    for s in (-1, 1): zahn(h, [(s * 0.55, 3.22, 0), (s * 1.20, 3.02, 0.06), (s * 1.80, 3.45, 0.10), (s * 1.92, 4.35, 0.06), (s * 1.60, 5.30, 0), (s * 1.20, 5.78, -0.04)], 0.215)
    for s in (-1, 1): borsten(h, (s * 0.46, 3.60, 0), (s * 1.02, 2.98, 0), 0.46)
    for z in (1, -1):
        for s in (-1, 1): pelz(h, [(s * 0.78, 3.44, z * 0.14), (s * 0.84, 2.98, z * 0.62), (s * 0.92, 2.54, z * 1.05), (s * 0.94, 2.36, z * 1.27)], 0.52)
    h.seil([(x, 5.32 + 0.10 * (x / 1.6) ** 2, 0.12 - 0.10 * (x / 1.6) ** 2) for x in np.linspace(-1.60, 1.60, 9)], 0.036, 5); fahnentuch(h, (0, 5.30, 0.16), 1.45, 0.72, EBER, ZACKEN, 0.38)


def boar_hut(h):
    """Kleine Hauer am Rauchloch, ein Borstenkamm von vorn nach hinten über das Strohdach, darunter ein Fellkragen."""
    for s in (-1, 1): zahn(h, [(s * 0.26, 2.72, 0.10), (s * 0.78, 2.50, 0.16), (s * 1.30, 2.78, 0.18), (s * 1.44, 3.42, 0.14), (s * 1.22, 4.06, 0.08), (s * 0.94, 4.36, 0.04)], 0.165)
    for z in (1, -1): borsten(h, (0, 2.98, z * 0.26), (0, 2.42, z * 0.72), 0.44)
    for i, (r0, y0, r1, y1) in enumerate(((0.62, 2.44, 0.90, 2.12), (0.40, 2.70, 0.70, 2.36))): n = 22; w = np.arange(n) * 2 * PI / n + i; q = np.where(np.arange(n) % 2, 1, -1) * h.r.uniform(0.5, 1.3, n); h.loft([np.stack([COS(w) * r0 - 0.02, np.full(n, y0), SIN(w) * r0], 1), np.stack([COS(w) * (r0 + r1) / 2 * 1.05 - 0.02, np.full(n, (y0 + y1) / 2 + 0.05), SIN(w) * (r0 + r1) / 2 * 1.05], 1), np.stack([COS(w) * (r1 + q * 0.02) - 0.02, y1 - q * 0.05, SIN(w) * (r1 + q * 0.02)], 1)], "fell", "u", strecken=(0, 1), kante=80, farbe=PELZ)


def boar_barracks(h):
    """Borstenkamm über den ganzen First, an jedem Giebel ein Hauer. Das Fell liegt darunter wie ein Sattel und endet über den Schilden: Sie sagen, was das Haus ist."""
    borsten(h, (-1.60, 3.52, -0.18), (1.70, 3.54, -0.18), 0.62, 0.060, 0.044)
    for x, s in ((-1.80, -1), (1.90, 1)): zahn(h, [(x - s * 0.34, 3.36, -0.12), (x + s * 0.06, 3.22, -0.06), (x + s * 0.40, 3.60, 0.0), (x + s * 0.42, 4.30, -0.02), (x + s * 0.12, 4.98, -0.08), (x - s * 0.22, 5.26, -0.12)], 0.19)
    for x in (-0.95, 1.05): [pelz(h, [(x, 3.56, -0.18 + z * 0.08), (x, 3.25, -0.18 + z * 0.31), (x, 2.95, -0.18 + z * 0.52)], 0.95, reihen=2) for z in (1, -1)]


def boar_castle(h):
    """Zwei gewaltige Hauer umfassen den Turm, zwischen ihren Spitzen hängt das Tuch."""
    for s in (-1, 1): zahn(h, [(s * 1.35, 3.70, -0.20), (s * 2.02, 3.42, 0.02), (s * 2.70, 3.86, 0.14), (s * 2.92, 4.90, 0.10), (s * 2.52, 6.05, 0.02), (s * 2.00, 6.62, -0.04)], 0.29)
    h.seil([(x, 6.32 + 0.12 * (x / 2.3) ** 2, 0.10 - 0.10 * (x / 2.3) ** 2) for x in np.linspace(-2.28, 2.28, 11)], 0.042, 5); fahnentuch(h, (0, 6.29, 0.15), 1.90, 0.92, EBER, ZACKEN, 0.48)
    for w in (-62, 62): a = np.radians(w); n = v3(SIN(a), 0, COS(a)); o = v3(0, 0, -0.52); pelz(h, [o + n * 1.92 + OBEN * 4.40, o + n * 1.93 + OBEN * 4.05, o + n * 1.86 + OBEN * 3.40], 0.80, (COS(a), 0, -SIN(a)), 3)


# --- Falkenleute ------------------------------------------------------------------------------------------------------

def falcon_storehouse(h):
    """Zwei Schwingen am First, dahinter hohe Stangen mit langen Wimpeln, in der Mitte die Fahne mit dem Falkenkopf."""
    for s in (-1, 1): schwinge(h, (s * 0.68, 3.50, 0), s, ((-6, 1.86), (6, 1.80), (18, 1.66), (31, 1.46), (45, 1.22), (60, 0.94)), 0.140)
    stange(h, (-1.12, 2.45, -0.80), 4.5, ((0.12, 1.9, 0.46), (0.95, 1.3, 0.36)), neigt=(-0.12, -0.05)); stange(h, (1.18, 2.42, -0.78), 3.6, ((0.12, 1.6, 0.44),), neigt=(0.12, -0.05)); mast(h, (0.02, 4.42, 0), (0.02, 6.70, 0), "tuch", FALKE, 1.0, 0.92, SCHWALBE, 0.40)


def falcon_hut(h):
    stange(h, (-0.30, 2.50, -0.25), 3.7, ((0.12, 1.6, 0.42), (0.90, 1.1, 0.32)), 0.050, (-0.10, 0))
    for s in (-1, 1): schwinge(h, (s * 0.24, 2.76, 0.06), s, ((4, 1.44), (17, 1.36), (31, 1.22), (46, 1.03), (62, 0.80)), 0.120)


def falcon_barracks(h):
    for x, s in ((-1.74, -1), (1.84, 1)): schwinge(h, (x, 3.52, -0.18), s, ((-10, 1.66), (3, 1.58), (17, 1.42), (32, 1.20), (48, 0.94)), 0.135)
    stange(h, (1.20, 3.0, -0.62), 3.6, ((0.12, 1.7, 0.44), (0.90, 1.2, 0.34)), neigt=(0.10, -0.05)); stange(h, (-0.90, 3.0, -0.62), 2.9, ((0.12, 1.5, 0.42),), neigt=(-0.10, -0.05))


def falcon_castle(h):
    for s in (-1, 1): schwinge(h, (s * 1.66, 4.36, -0.40), s, ((-6, 2.36), (6, 2.28), (18, 2.10), (31, 1.84), (45, 1.54), (60, 1.20)), 0.178); stange(h, (s * 2.46, 3.45, 1.80), 3.3 - 0.4 * s, ((0.12, 1.8, 0.46), (0.95, 1.2, 0.36)))
    stange(h, (-1.45, 4.2, -1.35), 3.9, ((0.12, 2.0, 0.50), (1.0, 1.4, 0.38)), 0.065, (-0.12, -0.1)); mast(h, (0.0, 4.15, -1.0), (0.0, 8.0, -1.0), "tuch", FALKE, 1.35, 1.25, SCHWALBE, 0.54)


# --- Köhlerleute ------------------------------------------------------------------------------------------------------

def charcoal_storehouse(h):
    """Vier verkohlte Stämme lehnen von den Traufen her aneinander, darüber die Fahne. Neben dem Haus qualmt ein Meiler."""
    dreibein(h, [(sx * 1.70, 2.10, sz * 1.70) for sx, sz in ECKEN], (0.02, 5.05, 0), 0.62, 0.135); mast(h, (0.02, 4.80, 0), (0.02, 6.85, 0), "tuch", MEILER, 1.0, 0.92, SPITZ, 0.40, "rinde", KOHLE * 1.6)
    for z in (1, -1): kohlstamm(h, (-0.98, 3.86, z * 0.72), (0.98, 3.90, z * 0.72), 0.085)
    meiler(h, (2.02, 0, 1.98), 0.60, 1.10)


def charcoal_hut(h):
    """Die Hütte ist selbst ein Meiler: Erde über dem Strohdach, ringsum verkohlte Scheite, oben glüht das Rauchloch. Darüber kreuzen sich vier lange Stangen, sonst wäre sie im Umriss nur ein runder Haufen."""
    P = [(1.34, 1.66), (1.33, 1.92), (1.16, 2.42), (0.84, 2.92), (0.44, 3.30), (0.25, 3.40)]; h.gedreht((-0.01, 0, -0.01), P, 18, "putz", uneben=0.04, farbe=ERDE); s = h.stuecke[-1]; s["C"] = zug(ERDE, ASCHE, np.clip((s["P"][..., 1:2] - 2.0) / 1.2, 0, 1) ** 1.3); h.gedreht((-0.01, 0, -0.01), [(1.10, 1.70), (1.34, 1.66)], 18, "putz", farbe=v3(0.04, 0.03, 0.035), um=True)
    a = np.arange(9) * 2 * PI / 9; ring = lambda q, y: np.stack([COS(a) * q - 0.01, np.full(9, y), -SIN(a) * q - 0.01], 1); h.loft([ring(0.27, 3.34), ring(0.29, 3.52), ring(0.20, 3.54), ring(0.17, 3.42)], "putz", "u", farbe=v3(0.09, 0.07, 0.08)); h.deckel(ring(0.20, 3.45), "glut", stoff="glow", zeigt=(0, 1, 0), farbe=v3(1, 1, 1)); h.feuer.append(((0, 3.72, 0), 0.7, 1.0))
    for i, w in enumerate(np.arange(0, 360, 24)):
        b = np.radians(w + h.r.normal() * 3); n = v3(SIN(b), 0, COS(b)); u = 1.86 if abs((w + 180) % 360 - 180) < 40 else 1.42; kohlstamm(h, n * (1.52 if u < 1.8 else 1.44) + OBEN * u, n * h.r.uniform(0.62, 0.80) + OBEN * h.r.uniform(3.12, 3.40), 0.085)
        if i % 2: m = n * 1.35 + OBEN * 2.0; b += 0.21; n = v3(SIN(b), 0, COS(b)); q = v3(COS(b), 0, -SIN(b)); m = n * 1.34 + OBEN * 2.02; h.viereck([m - q * 0.09 - OBEN * 0.07, m + q * 0.09 - OBEN * 0.07, m + q * 0.07 + OBEN * 0.08 - n * 0.05, m - q * 0.07 + OBEN * 0.08 - n * 0.05], "glut", "glow", v3(1, 1, 1), voll=False); h.feuer.append((m + n * 0.15, 0.40, 0.9))
    dreibein(h, [(1.42 * SIN(w), 2.02, 1.42 * COS(w)) for w in np.radians((36, 132, 228, 324))], (0, 4.28, 0), 0.65, 0.085)


def charcoal_barracks(h):
    """Vier Böcke aus verkohlten Stämmen kreuzen sich über dem First, darauf liegt ein First aus Kohle."""
    for i, x in enumerate((-1.72, -0.57, 0.68, 1.83)):
        for s in (-1, 1): kohlstamm(h, (x + 0.09 * s, 1.75, -0.18 + s * 1.30), (x + 0.09 * s, 4.62 + 0.10 * (i in (1, 2)), -0.18 - s * 0.56), 0.125)
        a = np.arange(8) * PI / 4; [h.seil(np.stack([x + COS(a) * 0.23, 3.82 + 0.07 * j + 0.03 * SIN(a * 2), -0.18 + SIN(a) * 0.20], 1), 0.036, 4, True) for j in range(3)]
    kohlstamm(h, (-2.05, 4.02, -0.18), (2.12, 4.06, -0.18), 0.115)


def charcoal_castle(h):
    """Über der Turmkrone stehen verkohlte Stämme wie ein riesiger Meiler ohne Erde, darin hängt ein Korb voller Glut. Ganz oben die Fahne."""
    c = v3(0, 0, -0.52); auf = lambda w, q, y: c + v3(SIN(np.radians(w)) * q, y, COS(np.radians(w)) * q); k = auf(0, 0, 7.15); dreibein(h, [auf(w, 1.98, 4.30) for w in (-52, 52, 128, 232)], k, 0.80, 0.17); mast(h, k - v3(0, 0.3, 0), k + v3(0, 2.0, 0), "tuch", MEILER, 1.35, 1.10, SPITZ, 0.52, "rinde", KOHLE * 1.6)
    for w0, w1 in ((-52, 52), (52, 128), (128, 232), (232, 308)): kohlstamm(h, auf(w0, 1.22, 5.40) + eins(auf(w0, 1, 0) - auf(w1, 1, 0)) * 0.2, auf(w1, 1.22, 5.44) + eins(auf(w1, 1, 0) - auf(w0, 1, 0)) * 0.2, 0.09)
    o = auf(0, 0, 5.55); h.gedreht(o, [(0.16, 0), (0.44, 0.20), (0.54, 0.46), (0.50, 0.50)], 9, "eisen", kappen=("eisen", None), farbe=v3(0.26, 0.22, 0.24)); a = np.arange(9) * 2 * PI / 9; h.gedreht(o, [(0.50, 0.42), (0.34, 0.58), (0.10, 0.66)], 9, "glut", stoff="glow", farbe=v3(1, 1, 1), kappen=(None, "glut")); h.feuer.append((o + v3(0, 0.75, 0), 1.3, 1.0)); [h.seil([o + v3(SIN(w) * 0.50, 0.46, COS(w) * 0.50), k + v3(0, -0.15, 0)], 0.026, 4) for w in (0.4, 2.5, 4.6)]
    for s in (-1, 1): meiler(h, (s * 1.98, 0.02, 0.70), 0.48, 0.95)


TEILE = {f"{v}_{b}": globals()[f"{v}_{b}"] for v in ("boar", "falcon", "charcoal") for b in ("storehouse", "hut", "barracks", "castle")}


# --- Das Fahnenzeichen als kleines Bild für die Anzeige ---------------------------------------------------------------

ZEICHEN = {"boar": (EBER, ZACKEN), "falcon": (FALKE, SCHWALBE), "charcoal": (MEILER, SPITZ)}
STOFFE = {HELL: ["#6f5638", "#b79d76", "#f1e4c2", "#fff7e0", "#fffdf4"], DUNKEL: ["#0b0709", "#1a1114", "#2b1d21", "#4a3539", "#80625f"], GLUTROT: ["#7c2006", "#d6590e", "#ff8d20", "#ffc55c", "#fff1ba"]}


def zeichenbild(volk):
    """Dasselbe Tuch wie am Haus, klein am Querholz: 256 Bildpunkte, zu lesen noch mit 24. Die Farbe des Tuchs steht in data/ai.json."""
    import json, werkstoffe as w; from malkasten import oklab, rgb, tone
    zeichen, saum = ZEICHEN[volk]; farbe = oklab(rgb(json.load(open(os.path.join(GRUND, "data/ai.json"), encoding="utf-8"))["nations"][volk]["cloth"])); treppe = np.array([tone(farbe, *s) for s in ((-0.24, 0.95, -14), (-0.12, 1.0, -7), (0.0, 1.0, 0), (0.09, 1.0, 4), (0.22, 0.8, 8))])
    stoff = w.mit(w.Material(["#808080"] * 5, gloss=0.04, edge=0.7), labs=treppe); rand = [(-0.96, 0.86), *[(0.96 * x, -0.80 - 1.1 * saum(x)) for x in np.linspace(-1, 1, 17)], (0.96, 0.86)]
    teile = [(w.uneven(w.plate(rand, 0.10, 0.04), lambda p: 0.5 + 0.5 * SIN(p[:, 0] * 7.5 + 0.6 + 0.5 * p[:, 1]), 0.05), stoff), (w.rod((-1.10, 0.90, 0.02), (1.10, 0.90, 0.02), 0.085), w.mit(w.HOLZ_HELL, grain_by=0.15)), *[(w.union(*[w.ball((s * 1.10, 0.90, 0.02), 0.13) for s in (-1, 1)]), w.mit(w.HOLZ_GESCHNITZT, grain_by=0.1))]]
    for i, (f, vielecke) in enumerate(zeichen): teile.append((w.union(*[w.plate([(x * 0.80, y * 0.80 - 0.04) for x, y in t], 0.05, 0.018, 0.115 + 0.035 * i) for t in vielecke]), w.Material(STOFFE[f], gloss=0.05, edge=0.6, glow=0.25 * (f == GLUTROT))))
    ziel = os.path.join(GRUND, "assets/icons/nations", volk + ".png"); os.makedirs(os.path.dirname(ziel), exist_ok=True); w.bild(teile, "faehigkeit", None, 256, 3, 0.028, 0.35, 0.95, dict(yaw=-7, pitch=5, roll=0)).save(ziel, optimize=True)


if __name__ == "__main__":
    os.makedirs(ZIEL, exist_ok=True)
    for name in sys.argv[1:] or [*TEILE, *ZEICHEN]:
        t = time.time()
        if name in ZEICHEN: zeichenbild(name); print(f"{name}: Zeichen, {time.time() - t:.1f} s", flush=True); continue
        haus, seed = HAEUSER[name.split("_")[1]]; h = Haus(seed); haus(h); von = len(h.stuecke); h.feuer = []; h.r = np.random.default_rng(sum(map(ord, name))); TEILE[name](h)
        h.schatten(); h.stuecke = h.stuecke[von:]; [h.feuerschein(*f) for f in h.feuer]; h.schreiben(os.path.join(ZIEL, name + ".glb"), bilder="../")  # das Haus darunter wirft Schatten, geschrieben wird nur das Teil
        a, b = h.masse(); print(f"{name}: {h.zahl()[0]} Dreiecke, {h.zahl()[1]} Flächen, x {a[0]:.2f}..{b[0]:.2f}, y {a[1]:.2f}..{b[1]:.2f}, z {a[2]:.2f}..{b[2]:.2f}, {time.time() - t:.1f} s", flush=True)
