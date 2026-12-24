"""Die 15 Bilder der Fähigkeiten. python3 faehigkeiten.py baut alle und das Blatt, python3 faehigkeiten.py whirl nur eines.

Jedes Bild: grund() in der Klassenfarbe, davor Schichten (Farbe linear, Deckung), jede mit dunklem Saum in der Schattenfarbe des Feldes.
Feste Dinge sind Modelle (ding), Feuer, Wind und Schall sind flach gemalte Zungen (glut, streif). Alles rechnet in der Endgröße.
"""
from werkstoffe import *
from werkstoffe import _vec3

GR, AA = 256, 3  # Bildgröße und Unterteilung; Vorschau setzt 128 und 1
WERTE = dict(kante=0.32, schaerfe=0.25, kontrast=0.10)  # gemeinsame Entwicklung, für alle Bilder gleich
HELL = {"baumeister": (30, 62)}  # Helligkeit des Felds: Rand, dazu so viel bis zur Mitte. Alle anderen 26 + 42; braunes Feld verschwindet im braunen Fenster, darum Bernstein
SAUM = {"magier": "#120a34", "heiler": "#04251c", "krieger": "#30060f", "baumeister": "#2e1405", "schuetze": "#051f2b"}
HORN = Material(["#3a1a16", "#86502e", "#d3a468", "#f6e0b0", "#fffbea"], gloss=0.45, tight=22, grain=maser(1, 0.09), grain_by=0.25, edge=0.6)
GOLD = mit(BRONZE, labs=Material(["#4a2208", "#a5640e", "#e8a828", "#ffdc72", "#fff6cc"]).labs)
BLATT = Material(["#0a4a30", "#27893e", "#6cc84a", "#bdee74", "#fbffd8"], gloss=0.25, tight=14, edge=0.9, dirt=0.5, glow=0.12)


# --- Schichten --------------------------------------------------------------------------------------------------------

def klein(farbe, deckung):
    """Von der Zeichenfläche (GR * AA) auf die Bildgröße verkleinern."""
    f = lambda a: a.reshape(GR, AA, GR, AA, -1).mean((1, 3)); a = f(deckung); return f(farbe * deckung[..., None]) / np.maximum(a, 1e-6), a[..., 0]


def grund(klasse, licht, mitte=(0, 0)):
    """Feld der Klasse, satt, ruhig und überall dunkler als Helligkeit 70 (Baumeister 90), damit jedes Motiv davor leuchtet."""
    c, a = feld(klasse, licht, mitte, 0.06, GR, AA); g = (to_srgb(c) @ (0.299, 0.587, 0.114)) * 255; rand, mehr = HELL.get(klasse, (26, 42)); ziel = rand + mehr * (1 - np.exp(-np.clip(g - 14, 0, None) / 50))
    lab = oklab(to_srgb(np.clip(c * ((ziel / np.maximum(g, 1)) ** 2.2)[..., None], 0, 1))); lab[..., 1:] *= 1.25; return klein(np.clip(to_linear(from_oklab(lab)), 0, 1), a)


def ding(modell, fuelle=0.80, mitte=(0, 0), **dreh):
    """Modell fotografieren und entwickeln: füllt fuelle des Bildes, sitzt um mitte (-1..1)."""
    k = {**KAMERA["faehigkeit"], **dreh}; e = einpassen(modell, k, fuelle); s = 1.12 / e["zoom"]; e["shift"] = (e["shift"][0] + mitte[0] * s, e["shift"][1] + mitte[1] * s)
    return entwickeln(photo(modell, None, GR, outline=0, shadow=0, aa=AA, **k, **e), **WERTE)


def _unit3(v): v = np.asarray(v, F); return v / np.sqrt(v @ v)


STAUB = Material(["#7a3f34", "#b98464", "#e2bd98", "#fbe6cc", "#fffaf0"], gloss=0, dirt=0.4)  # überall derselbe Staub


def staub(*wolken):
    """Staubwolken als Schicht: je Wolke eine Liste (x, y, Halbmesser) in Bildkoordinaten, ihre Kugeln verschmelzen weich."""
    x, y, r = np.array([o for w in wolken for o in w]).T; a, b, c, d = (x - r).min(), (x + r).max(), (y - r).min(), (y + r).max()
    return ding([(union(*[melt(0.06, *[ball((*o[:2], (i % 3 - 1) * 0.05), o[2]) for i, o in enumerate(w)]) for w in wolken]), STAUB)], max(b - a, d - c) / 2, ((a + b) / 2, (c + d) / 2), yaw=0, pitch=0)


def maske(f, breit=1.6): return np.clip(0.5 - f / (2 / len(f) * breit), 0, 1)


def glut(lagen, farben, plus=0):
    """Flamme aus ineinander liegenden Abständen (außen zuerst), je eine Farbtreppe. Innen an jedem Rand Licht von links oben. plus: Feld, wo die äußeren Lagen heißer sind."""
    n = len(lagen[0]); c = np.zeros((n, n, 3)); a = np.zeros((n, n))
    for i, (f, t) in enumerate(zip(lagen, farben)):
        w = weich(f, n * 0.005); gy, gx = np.gradient(w); licht = np.clip((gx * -0.5 - gy * -0.85) / (2 / n), -1, 1) * np.exp(-(f / 0.045) ** 2); m = maske(f, 2)
        c = auflegen(c, treppe(t, np.clip(0.15 + np.clip(-f / 0.16, 0, 1) * (0.55 if i == 0 else 0.70) + 0.22 * licht + (plus if i < 3 else 0), 0, 1)), m); a = np.maximum(a, m)
    return klein(c, a)


def streif(linien, farben, x=None, y=None, naht=0.002, aus=None):
    """Wind, Schall, Tempo: Striche aus Punkten (x, y, Dicke), dunkler Rand, heller Kern. aus(x, y) 0..1 blendet weich aus."""
    if x is None: x, y = ebene(GR, AA)
    f = zungen(linien, x, y, naht); d = max(max(p[2] for p in l) for l in linien); v = np.clip(-f / d * 1.15, 0, 0.999) * 3; return klein(treppe(farben, (np.floor(v) + stufe(v % 1, 0.10, 0.60)) / 3), maske(f, 2) * (1 if aus is None else aus(x, y)))  # klare Farbfelder statt Leuchtröhre


def bogen(mitte, r, von, bis, dick, n=26, platt=1.0, dreh=0.0, form=lambda t: np.sin(np.pi * t) ** 0.6):
    """Strich entlang eines Kreisbogens (Grad), an den Enden nach form dünner."""
    t = np.linspace(0, 1, n); w = np.radians(von + (bis - von) * t); u, v = np.cos(w) * r, np.sin(w) * r * platt; c, s = np.cos(np.radians(dreh)), np.sin(np.radians(dreh))
    return np.stack([mitte[0] + u * c - v * s, mitte[1] + u * s + v * c, dick * np.maximum(form(t), 0.02)], 1)


def fertig(name, klasse, licht, *schichten, mitte=(0, 0), saum=0.026, ecke=0.0):
    """Schichten von hinten nach vorn auf das Feld legen, um jede ein dunkler Saum, dann speichern. (Farbe, Deckung) oder (Farbe, Deckung, Saumbreite).
    ecke = 0..1: wie stark helle Teile unten rechts abdunkeln, dort steht im Spiel der Buchstabe der Taste."""
    c, a = grund(klasse, licht, mitte); dunkel = to_linear(np.array(rgb(SAUM[klasse])))
    for s in schichten:
        f, d = s[:2]; b = s[2] if len(s) > 2 else saum
        if b: c = auflegen(c, dunkel, np.clip(weich(d, GR * b) * 2.6 - 0.12, 0, 0.96))
        c = auflegen(c, f, d)
    if ecke: x, y = ebene(GR, 1); c = c * (1 - ecke * stufe(-np.sqrt((x - 0.90) ** 2 + (y + 0.90) ** 2), -1.35, -0.45))[..., None]
    motiv = np.max([s[1] for s in schichten], 0) > 0.6; g = to_srgb(c) @ (0.299, 0.587, 0.114) * 255
    print(f"{name}: Motiv im Mittel {g[motiv].mean():.0f} (Soll > 140), Feld höchstens {g[~(weich(motiv * 1.0, GR * 0.02) > 0.02) & (a > 0.9)].max():.0f} (Soll < {sum(HELL.get(klasse, (26, 44)))}), Deckung {motiv.mean():.2f}")
    return fertig_flach(c, a, f"abilities/{name}" if GR == 256 else None, GR)


# --- Magier -----------------------------------------------------------------------------------------------------------

FEUER = [["#6e0c0a", "#c8280a", "#ee4a0c", "#ff8a26"], ["#dc4408", "#ff7a14", "#ffa032"], ["#ff9418", "#ffc83e", "#ffe474"], ["#ffdc5a", "#fff6c0", "#fffff0"]]


def flammen(kopf, R, winkel, zuege, x, y, flackern=0.10, seed=1, kerne=((1.0, 1.0, 0), (0.70, 0.80, 0.075), (0.44, 0.60, 0.16), (0.24, 0.36, 0.25)), vor=0.5):
    """Tropfen aus Feuer: runder Kopf, breite Zungen, die sich lange berühren. zuege = (seitlich, Länge, Dicke, Bogen). Ergibt vier Lagen von außen nach innen.
    vor = wie weit die heißen Lagen nach vorn (gegen winkel) rutschen."""
    lauf = np.array([np.cos(np.radians(winkel)), np.sin(np.radians(winkel))]); quer = np.array([-lauf[1], lauf[0]]); k = np.asarray(kopf); hinten = np.clip(((x - k[0]) * lauf[0] + (y - k[1]) * lauf[1]) / 1.2, 0, 1)
    p = np.stack([x, y, 0 * x], -1).reshape(-1, 3).astype(F); dx, dy = ((waves(p, 0.22, seed + i).reshape(x.shape) - 0.5) * flackern * hinten ** 0.6 for i in (0, 1)); x, y = x + dx, y + dy; out = []
    for dick, kurz, tief in kerne:
        o = k - lauf * tief * vor * R * 1.6; f = np.sqrt((x - o[0]) ** 2 + (y - o[1]) ** 2) - (R - tief * R * 2.1); linien = []
        for q, lang, breit, biegung in zuege:
            t = np.linspace(0, 1, 15); s = t * lang * kurz; aus = q * (1 - 0.15 * t) * (0.55 + 0.45 * dick) + biegung * t * t + 0.05 * np.sin(t * 5.5 + q * 9) * t
            linien.append(np.concatenate([o + s[:, None] * lauf + aus[:, None] * quer, (breit * dick * (1 - t ** 1.7) ** 0.9 + 0.002)[:, None]], 1))
        e = zungen(linien, x, y, 0.05 * dick); m = np.maximum(0.10 - np.abs(f - e), 0) / 0.10; out.append(np.minimum(f, e) - m * m * 0.025)
    return out


def strom(x, y, winkel, vorn, seed=0):
    """Feld für glut(): zum Kopf (vorn) hin heißer, dazu lange Strähnen in Richtung winkel."""
    w = np.radians(winkel); s, q = x * np.cos(w) + y * np.sin(w), y * np.cos(w) - x * np.sin(w); p = np.stack([s * 0.22, q + 0.05 * np.sin(s * 5), 0 * s], -1).reshape(-1, 3).astype(F)
    return 0.75 * stufe(-s, vorn - 0.35, vorn + 0.25) + 0.34 * (noise(p, 0.10, 2, seed=seed).reshape(x.shape) - 0.5)


def funken(orte, winkel, farben=("#ff8a1e", "#ffe27a", "#fffbe0")):
    """Wenige, verschieden große Funken als kurze Tropfen."""
    d = np.radians(winkel); return streif([[(a, b, g), (a + np.cos(d) * g * 4.5, b + np.sin(d) * g * 4.5, g * 0.15)] for a, b, g in orte], list(farben))


def fireball():
    """Feuerkugel fliegt nach rechts oben: geschlossener Tropfen, der hellste Punkt sitzt vorn."""
    x, y = ebene(GR, AA); zuege = [(0.02, 1.46, 0.30, 0.02), (-0.24, 1.08, 0.23, -0.10), (0.25, 1.16, 0.22, 0.10), (0.36, 0.70, 0.13, 0.22)]
    f = flammen((0.27, 0.27), 0.48, 222, zuege, x, y, vor=1.2); return fertig("fireball", "magier", "#ff8a2b", glut(f, FEUER, strom(x, y, 222, 0.40)), funken([(-0.74, -0.10, 0.045), (-0.02, -0.74, 0.036), (-0.42, 0.26, 0.028)], 222), mitte=(0.25, 0.25))


def frost_ring():
    """Kranz aus Eiszacken, die nach außen brechen, schräg von oben gesehen, dazwischen Reif."""
    r = np.random.default_rng(3); teile = []; zahl = 8; reif = ring((0, 0, 0), (0, 1, 0), 0.50, 0.10)
    for i in range(zahl):
        w = i * 2 * np.pi / zahl + r.normal(0, 0.07) + 0.35; l = (0.66, 0.46, 0.58, 0.42)[i % 4] * r.uniform(0.94, 1.08) * (1 - 0.42 * max(np.cos(w - 0.62), 0) ** 6); a = np.array([np.cos(w), 0, np.sin(w)])
        teile.append(prisma(a * 0.42 + (0, 0, 0), a * (0.46 + l) + (0, l * 0.34, 0), 0.185 * r.uniform(0.92, 1.1), w, 2.1, seed=i))
        v = w + np.pi / zahl; b = np.array([np.cos(v), 0, np.sin(v)]); teile.append(prisma(b * 0.46, b * 0.78 + (0, 0.16, 0), 0.115, v, 1.8, seed=i + 20))
    fuss = lambda p: np.clip(1.15 * np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) - 0.35, 0, 1)
    eis = Material(["#0c2a66", "#1d62ac", "#4cb0e8", "#a4e8fb", "#fcffff"], gloss=0.9, tight=50, metal=0.35, edge=1.0, dirt=0.4, glow=0.10, grain=fuss, grain_by=0.55)
    return fertig("frost_ring", "magier", "#8fdcff", ding([(union(*teile, reif), eis)], 0.88, (-0.02, 0.03), pitch=58, yaw=-6), ecke=0.66)


def fire_chunk():
    """Schwerer glühender Brocken stürzt nach links unten: vorn weißglühend, breite Risse voller Glut, das Feuer steht als Fahne dahinter."""
    x, y = ebene(GR, AA); fels = bruchstein((0, 0, 0), (0.92, 0.86, 0.80), 11, 9, 0.035, 7, 0, 8, 0.05); lava = ["#c82c04", "#f4660a", "#ff9c1c", "#ffd84e", "#fff8c8"]
    linien = [[(-0.70, 0.40, 0.005), (-0.40, 0.18, 0.055), (-0.10, 0.20, 0.070), (0.06, -0.06, 0.12), (-0.08, -0.36, 0.11), (-0.10, -0.70, 0.07)], [(0.06, -0.06, 0.10), (0.36, 0.06, 0.065), (0.46, 0.32, 0.045), (0.60, 0.46, 0.004)], [(-0.40, 0.18, 0.055), (-0.52, -0.10, 0.045), (-0.70, -0.22, 0.004)]]
    riss = lambda x, y: zungen(linien, x, y, 0.02); vorn = _unit3((-0.55, -0.83, 0.10)); heiss = lambda p: np.maximum(stufe(-riss(p[:, 0], p[:, 1]), -0.03, 0.01) * (p[:, 2] > 0), stufe(p @ vorn + 0.05 * np.sin(p[:, 0] * 8 + p[:, 1] * 5), 0.40, 0.60))
    kruste = Material(["#150d1c", "#32242f", "#594650", "#806c6e", "#ecc8a4"], gloss=0.12, tight=12, edge=1.0, dirt=0.5, second=lava, where=heiss, grain=lambda p: np.where(heiss(p) > 0.4, 0.80 + 4 * np.clip(-riss(p[:, 0], p[:, 1]), 0, 0.08), 0.62), grain_by=0.55)
    f = flammen((-0.20, -0.24), 0.62, 62, [(0.0, 1.34, 0.34, 0.06), (-0.34, 1.00, 0.24, -0.02), (0.36, 1.02, 0.24, 0.12)], x, y, vor=0.35, kerne=((1.0, 1.0, 0), (0.84, 0.88, 0.022), (0.64, 0.76, 0.05), (0.36, 0.58, 0.10)))
    return fertig("fire_chunk", "magier", "#ff5a2b", glut(f, FEUER, strom(x, y, 62, 0.42, 3)), (*ding([(engrave(fels, lambda x, y: np.maximum(riss(x, y) + 0.05, 0), 0.10, 0.05), kruste)], 0.57, (-0.20, -0.25)), 0.010), funken([(-0.72, 0.42, 0.045), (0.66, -0.36, 0.038)], 62), mitte=(-0.1, -0.1))


# --- Heiler -----------------------------------------------------------------------------------------------------------

def laub(breit=0.42, seed=0):
    """Ein Blatt entlang y (Stiel bei 0, Spitze bei 1), Mittelrippe als Grat, wenige breite Seitenrippen, leicht nach vorn gewölbt."""
    b = breit / 2; um = curve([(-0.015, 0), (-b * 0.75, 0.16), (-b, 0.42), (-b * 0.62, 0.74), (0.02, 1.0), (b * 0.58, 0.76), (b * 1.04, 0.45), (b * 0.80, 0.18), (0.015, 0)], steps=5)
    rippen = Strokes([curve([(0, h), (s * b * 0.55, h + 0.11), (s * b * 0.92, h + 0.27)], False, 4) for s, hh in ((-1, (0.16, 0.42)), (1, (0.22, 0.48))) for h in hh] + [[(0, 0), (0, 0.90)]])
    return engrave(grow(blade(um, 0.15, 0.50), 0.012), rippen, 0.045, 0.022)


def setzen(teil, ort, roll=0.0, gross=1.0, yaw=0.0, pitch=0.0, huelle=None):
    """Teil vergrößern, drehen (Bildebene roll) und an einen Ort setzen. huelle = Radius um die Mitte, nur fürs Tempo."""
    t = move(turn(scale(teil, gross), yaw, pitch, roll), ort); return t if huelle is None else near(t, ort, radius=huelle)


def versetzen(modell, ort, roll=0.0, gross=1.0, huelle=None):
    """Ein ganzes Modell setzen: Maserung und zweite Farbe drehen mit."""
    o, m = _vec3(ort), matrix(0, 0, roll); mit_ = lambda f: None if f is None else lambda p: f((p - o) @ m / gross)
    return [(setzen(t, ort, roll, gross, huelle=huelle), mit(w, grain=mit_(w.grain), where=mit_(w.where))) for t, w in modell]


def healing_ring():
    """Ring aus Licht, um den sich Blätter in eine Richtung legen, große und kleine im Wechsel."""
    r = np.random.default_rng(2); b = laub(0.56); blaetter = []
    for i in range(7):
        w = i * 360 / 7 + r.uniform(-5, 5); g = (0.80, 0.60, 0.74, 0.66, 0.82, 0.56, 0.70)[i]; a = np.radians(w); blaetter.append(setzen(b, (np.cos(a) * 0.60, np.sin(a) * 0.60, 0.10), w - 20, g * 1.18, r.uniform(-12, 12), r.uniform(-12, 12), g * 1.18))
    return fertig("healing_ring", "heiler", "#7bea7b", ding([(union(*blaetter), BLATT), (ring((0, 0, 0), (0, 0, 1), 0.59, 0.105), Material(["#5a9a3a", "#b4e070", "#ecffb4", "#fcffe0", "#fffff6"], glow=0.5, edge=0.2, dirt=0.6))], 0.90, yaw=-8, pitch=10))


def blessing():
    """Schild aus goldenem Licht, gewölbt, mit kräftigem Rand, darauf ein pralles grünes Herz."""
    um = curve([(0, 0.98), (0.36, 0.86), (0.74, 0.84), (0.80, 0.30), (0.64, -0.36), (0.30, -0.80), (0, -1.06), (-0.30, -0.80), (-0.64, -0.36), (-0.80, 0.30), (-0.74, 0.84), (-0.36, 0.86)], steps=6)
    haut = lambda R: ball((0, 0, -1.5), R); vorn = lambda t: common(t, lambda p: -p[:, 2] - 0.30); flach = common(plate(um, 3, 0.02), cut(haut(1.80), haut(1.62))); rand = common(plate(um, 3, 0.02), cut(haut(1.90), haut(1.60))); innen = plate(np.array(um) * 0.80 + (0, -0.005), 4, 0.0)
    herz = Outline(curve([(0, 0.26), (0.20, 0.42), (0.43, 0.30), (0.42, 0.02), (0.20, -0.26), (0, -0.46), (-0.20, -0.26), (-0.42, 0.02), (-0.43, 0.30), (-0.20, 0.42)], steps=6))
    def prall(p): d = herz(p[:, 0], p[:, 1]); return np.maximum(haut(1.80)(p) - 0.20 * np.sqrt(np.clip(-d / 0.26, 0, 1)), d) * 0.7
    gold = Material(["#7a3208", "#c87410", "#f6b42c", "#ffe07a", "#fffbe0"], gloss=0.35, tight=18, edge=0.7, dirt=0.6, glow=0.10)
    return fertig("blessing", "heiler", "#ffd966", ding([(vorn(flach), gold), (vorn(cut(rand, innen)), mit(GOLD, metal=0.45)), (vorn(prall), mit(BLATT, gloss=0.5))], 0.88, yaw=-15, pitch=6))


def great_healing():
    """Großes rotes Herz, geschliffen wie ein Edelstein, vor goldenen Strahlen, darunter zwei Blätter."""
    um = np.array([(0, 0.60), (0.20, 0.86), (0.46, 0.93), (0.72, 0.80), (0.84, 0.52), (0.78, 0.18), (0.48, -0.24), (0, -0.70)]); um = np.concatenate([um, um[-2:0:-1] * (-1, 1)]) * 0.88 + (0, 0.02)
    herz = grow(blade(um, 0.40, 0.80), 0.010); strahl = blade([(-0.12, 0), (0, 0.42), (0.12, 0)], 0.20, 0.6); strahlen = []
    for i, w in enumerate((-100, -69, -36, 0, 36, 69, 100)):
        a = np.radians(90 + w); d = (0.70, 0.86, 0.90, 0.66, 0.90, 0.86, 0.70)[i]; strahlen.append(setzen(strahl, (np.cos(a) * d, 0.10 + np.sin(a) * d * 0.98, -0.20), w, (0.86, 0.80, 0.92, 1.08, 0.92, 0.80, 0.86)[i], huelle=0.5))
    b = laub(0.62); blaetter = [setzen(b, (-0.02, -0.86, 0.34), 60, 1.02, -14, -8), setzen(b, (0.02, -0.86, 0.38), -56, 0.96, 14, -8)]
    rot = Material(["#4a0716", "#a3142c", "#e8403c", "#ff9078", "#fff0e2"], gloss=0.8, tight=30, edge=1.1, dirt=0.4, glow=0.08); gold = Material(["#a84a08", "#e88a14", "#ffc434", "#ffe880", "#fffce4"], gloss=0.3, tight=12, edge=0.7, glow=0.10)
    return fertig("great_healing", "heiler", "#b6ff9e", ding([(union(*strahlen), gold), (near(herz, (0, 0.1, 0), radius=1.05), rot), (union(*blaetter), BLATT)], 0.90, yaw=-6, pitch=6))


# --- Krieger ----------------------------------------------------------------------------------------------------------

WIND = ["#e0887a", "#ffe6d8", "#fffcf6"]


def storm_run():
    """Schwerer Stiefel im Lauf: Sohle waagerecht, Schaft nach vorn geneigt, Schiene und Kappe aus Eisen. Windstriche ziehen waagerecht nach hinten, an der Ferse steigt Staub auf. Sitzt links oben, sonst verdeckt der Buchstabe der Taste die Stiefelspitze."""
    achse = lambda y: 0.30 * (y + 0.35); schaft = melt(0.20, rod((0.26, 0.55, 0), (0.0, -0.30, 0), 0.34, 0.27), ball((-0.06, -0.44, 0), (0.33, 0.29, 0.29)), rod((0.06, -0.46, 0), (0.66, -0.54, 0), 0.27, 0.23), ball((0.74, -0.56, 0), (0.31, 0.22, 0.29)))
    loch = near(cylinder((0.26, 0.42, 0), (0.42, 1.2, 0), 0.30, 0.34), (0.34, 0.8, 0), radius=0.6); schaft = cut(uneven(schaft, lambda p: waves(p, 0.34, 3), 0.022), box((0, -1.08, 0), (2, 0.38, 2)), loch)
    um = curve([(-0.40, -0.62), (-0.42, -0.94), (-0.10, -0.95), (-0.04, -0.82), (0.24, -0.80), (0.44, -0.84), (0.80, -0.85), (1.02, -0.76), (1.04, -0.64), (0.5, -0.64), (0, -0.62)], steps=4); sohle = plate(um, 0.58, 0.05)
    stulpe = cut(uneven(near(cylinder((0.24, 0.50, 0), (0.33, 0.80, 0), 0.41, 0.46, 0.05), (0.28, 0.65, 0), radius=0.6), lambda p: waves(p, 0.3, 5), 0.02), loch)
    schiene = cut(grow(schaft, 0.055), lambda p: p[:, 0] - 0.04 - achse(p[:, 1]), lambda p: 0.36 - 0.10 * np.abs(p[:, 2]) - np.abs(p[:, 1] - 0.10)); kappe = cut(grow(schaft, 0.045), lambda p: p[:, 0] - 0.66 - 0.10 * (p[:, 1] + 0.5), lambda p: p[:, 1] + 0.70)
    riemen_ = near(strap(schaft, (0.0, -0.36, 0), (0.75, 0.75, 0), 0.17, 0.055), (0.0, -0.36, 0), radius=0.66); knoepfe = [niete((0.10, -0.33, 0.30), radius=0.085, seed=1), niete((0.27, 0.32, 0.36), (0.3, 0, 1), 0.06, seed=2), niete((0.15, -0.10, 0.30), (0.3, 0, 1), 0.06, seed=3)]
    teile = [(schaft, mit(LEDER_HELL, labs=LEDER_HELL.labs + (0.15, 0, 0.015))), (sohle, mit(HOLZ_DUNKEL, labs=HOLZ_DUNKEL.labs + (0.05, 0, 0))), (union(stulpe, riemen_), mit(LEDER_DUNKEL, labs=LEDER_DUNKEL.labs + (0.12, 0, 0.01))), (union(schiene, kappe), mit(EISEN, grain_by=0.06, metal=0.45, labs=EISEN.labs + (0.16, 0, 0))), (union(*knoepfe), MESSING)]
    wind = [[(x0 + (x1 - x0) * t, y + 0.015 * np.sin(t * 5 + y * 9), d * max(t, 0.03) ** 0.8) for t in np.linspace(0, 1, 16)] for x0, x1, y, d in ((-0.92, 0.10, 0.66, 0.066), (-0.70, 0.00, 0.45, 0.046), (-0.95, -0.10, 0.22, 0.082), (-0.74, -0.15, 0.00, 0.052))]
    return fertig("storm_run", "krieger", "#f2f2f2", streif(wind, WIND, aus=lambda x, y: 1 - stufe(x, -0.20, 0.02)), ding(teile, 0.70, (0.03, 0.17), yaw=-16, roll=0), staub([(-0.52, -0.50, 0.17), (-0.30, -0.58, 0.14), (-0.71, -0.55, 0.12), (-0.12, -0.62, 0.09), (-0.42, -0.64, 0.12), (-0.85, -0.60, 0.075)], [(0.10, -0.66, 0.055)]), ecke=0.45)


def schwert():
    """Breites Schwert entlang y, Griff unten."""
    um = [(-0.19, -0.4037), (-0.21, 0.5513), (-0.18, 1.1231), (0.0, 1.5), (0.18, 1.1219), (0.21, 0.5527), (0.19, -0.4041)]; klinge = cut(grow(blade(um, 0.13, 0.55), 0.014), *[rod((0, -0.5, z), (0, 0.85, z * 1.6), 0.10, 0.03) for z in (0.14, -0.14)])  # grow: Schneide mit Stärke, sonst zackt der Rand
    stange = melt(0.05, tube(curve([(-0.60, -0.32, 0), (-0.30, -0.46, 0), (0, -0.44, 0), (0.30, -0.46, 0), (0.60, -0.32, 0)], False, 4), 0.11), box((0, -0.44, 0), (0.15, 0.14, 0.15), 0.05)); kern = rod((0, -0.5, 0), (0, -0.86, 0), 0.12)
    return [(near(klinge, (0, -0.4, 0), (0, 1.5, 0), 0.3), mit(EISEN, gloss=0.35, labs=np.vstack([EISEN.labs[:-1], oklab(rgb("#e3eaee"))]))), (union(stange, uneven(ball((0, -0.98, 0), (0.21, 0.19, 0.18)), lambda p: facets(p, 0.16, 2), 0.012)), GOLD), (union(kern, lash(kern, (0, -0.70, 0), (0.2, 1, 0), 0.075, 2, gap=0.15, strands=0, seed=2, sink=0.6)), LEDER_DUNKEL)]


def whirl():
    """Schwert dreht flach um seine Mitte: von Spitze und Griff zieht je eine Sichel los, eine hinter ihm, eine vor ihm."""
    sichel = lambda von, r=0.74, d=0.115, weit=165: bogen((0.12, 0.08), r, von, von + weit, d, 60, 0.52, 24, form=lambda t: (1 - t) ** 0.8 * stufe(t, -0.01, 0.16)); rot = ["#e0644e", "#ffb79c", "#fff4e4"]
    return fertig("whirl", "krieger", "#ff9a8a", streif([sichel(24), sichel(32, 0.52, 0.045, 120)], rot), ding(schwert(), 0.80, (0.0, 0.02), roll=-50), streif([sichel(192), sichel(205, 0.52, 0.045, 100)], rot))


def horn_call():
    """Kriegshorn mit Goldreifen: Aus der Öffnung bricht ein breiter, gezackter Stoß zwischen zwei Staubwolken durch. Gleiche Bögen liest man als Funkzeichen, gleiche schmale Strahlen als Finger."""
    linie = curve([(-1.02, 0.46, -0.10), (-0.94, 0.0, -0.06), (-0.58, -0.36, 0), (-0.10, -0.44, 0.04), (0.28, -0.22, 0.12), (0.54, 0.06, 0.24)], False, 5); t = np.linspace(0, 1, len(linie)); r = 0.10 + 0.30 * t ** 1.3
    horn = tube(linie, r); achse = _unit3(linie[-1] - linie[-3]); ende = linie[-1]; horn2 = lambda p: np.maximum(horn(p), (p - ende.astype(F)) @ achse); loch = near(rod(ende - achse * 0.40, ende + achse * 0.2, 0.16, 0.40), ende, radius=0.85)
    reif = [near(common(grow(horn, 0.05), lambda p, o=linie[i].astype(F), n=_unit3(linie[i + 1] - linie[i - 1]), b=b: np.abs((p - o) @ n) - b), linie[i], radius=0.6) for i, b in ((7, 0.06), (16, 0.08))]
    rand = ring(ende, achse, 0.385, 0.085); stueck = cylinder(linie[0] + (-0.03, 0.12, 0), linie[1], 0.17, 0.11, 0.03)
    farbe = mit(HORN, grain=lambda p: np.clip(0.55 * stufe(p[:, 0], -0.95, 0.1) + 0.45 * maser(0, 0.09)(p), 0, 1), grain_by=0.55, dirt=0.9, second=Material(["#1c0a0c", "#3a1a14", "#6a3822", "#9a6238", "#d8a468"]).labs, where=lambda p: stufe(-np.abs(loch(p)), -0.02, -0.008))
    x, y = ebene(GR, AA); o = np.array([0.02, -0.12]); weit = np.sqrt((x - o[0]) ** 2 + (y - o[1]) ** 2); w = np.degrees(np.arctan2(y - o[1], x - o[0])) - 46; f = np.full(x.shape, 9.0)
    for a, b, *front in ((-28, 9, (-1, 0.70), (-0.35, 0.92), (0.05, 0.80), (0.75, 1.02), (1, 0.90)), (0, 14, (-1, 0.92), (-0.62, 1.12), (-0.40, 0.98), (0.02, 1.22), (0.30, 1.00), (0.66, 1.14), (1, 0.88)), (28, 9, (-1, 0.88), (-0.55, 1.00), (-0.10, 0.80), (0.45, 0.94), (1, 0.70))):
        l = np.interp((w - a) / b, *zip(*front)); f = np.minimum(f, np.maximum.reduce([weit * np.radians(np.abs(w - a) - b * (0.45 + 0.55 * np.clip(weit, 0, 1))), 0.40 - weit, (weit - l) * 0.6]))  # Front von Hand gezackt: (Lage quer im Keil, Weite)
    stoss, d = klein(treppe(["#d8662c", "#f7a448", "#ffdc8c", "#fffbe6"], np.clip(1.23 - weit / 1.06 + 1.2 * np.clip(-f, 0, 0.05), 0, 1)), maske(f, 2))
    wolken = staub([(0.00, 0.62, 0.17), (-0.17, 0.70, 0.12), (-0.20, 0.55, 0.11), (0.05, 0.79, 0.11), (-0.32, 0.63, 0.08)], [(0.71, 0.02, 0.13), (0.83, 0.11, 0.09), (0.82, -0.06, 0.11), (0.72, -0.14, 0.08)])
    return fertig("horn_call", "krieger", "#ffc04d", wolken, (stoss, d), ding([(cut(horn2, loch), farbe), (union(*reif, rand, stueck), GOLD)], 0.76, (-0.20, -0.24), yaw=8, pitch=0, roll=8))


# --- Baumeister -------------------------------------------------------------------------------------------------------

def work_rush():
    """Schwerer Schmiedehammer mitten im Schwung: Drei Striche folgen dem Bogen des Schlags um das Griffende und laufen weich in den Kopf."""
    kopf = uneven(melt(0.04, box((0.05, 0.62, 0), (0.40, 0.29, 0.28), 0.04), box((0.54, 0.62, 0), (0.18, 0.37, 0.36), 0.05), planes([(-1, 0, 0), (1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1), (-1, 1.2, 0), (-1, -1.2, 0)], [0.38, 0.3, 0.29, 0.29, 0.25, 0.25, 0.30, 0.30], (-0.40, 0.62, 0), 0.04)), lambda p: facets(p, 0.30, 3), 0.0025)
    stiel, holz = griff(-0.95, 1.02, 0.18, HOLZ_HELL, seed=4); kern = rod((0, -1, 0), (0, 0.4, 0), 0.15)
    teile = [(kopf, mit(EISEN, grain_by=0.06, metal=0.42, labs=EISEN.labs + (0.05, 0, 0))), (stiel, holz), (lash(kern, (0, 0.18, 0), (0.05, 1, 0), 0.075, 2, strands=12, seed=2), LEDER_DUNKEL)]
    o = np.array([-0.72, -0.76]); zuege = [bogen(o, r, a, 58, d, form=lambda t: t ** 0.8) for r, a, d in ((1.60, 91, 0.078), (1.36, 95, 0.070), (1.13, 98, 0.058))]
    schwung = bogen(o, 1.38, 104, 50, 0.32, form=lambda t: t ** 0.7); aus = lambda x, y: 1 - stufe(np.degrees(np.arctan2(y - o[1], x - o[0])), 66, 56)
    return fertig("work_rush", "baumeister", "#ffd24d", streif([schwung], ["#a8660c", "#cc8a1c"]), streif(zuege, ["#f0a030", "#ffe28a", "#fffdee"]), ding(teile, 0.88, (0.05, -0.02), roll=-50))


def blast_charge():
    """Bauchiges Pulverfass mit eisernen Reifen, die Lunte brennt."""
    um = curve([(0.50, -0.70), (0.585, -0.40), (0.63, 0), (0.585, 0.40), (0.50, 0.70)], False, 6); fass = drehteil([(0, -0.74), (0.46, -0.74), *um, (0.47, 0.735), (0.44, 0.73), (0.415, 0.70), (0.41, 0.62), (0, 0.62)])
    def fugen(p):  # nur Farbe, keine Rille: gerechnete Rillen warfen Schatten auf sich selbst und wurden zu Punktlinien
        r = np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2); w = (np.arctan2(p[:, 2], p[:, 0]) / (2 * np.pi) * 12 + 0.32) % 1; k = np.abs(w - 0.5) * 2; breit = (1 - k) * r * np.pi / 12
        return np.clip(maser(1, 0.07)(p) * 0.45 + 0.42 + 0.35 * stufe(breit, 0.045, 0.02) * (w > 0.5) - 1.5 * stufe(breit, 0.030, 0.010) + 0.30, -1.2, 1.2)
    holz = mit(HOLZ_GESCHNITZT, grain=fugen, grain_by=0.42); reifen = union(*[strap(fass, (0, h, 0), (0.02 * s, 1, 0), b, 0.05) for h, b, s in ((-0.52, 0.13, 1), (0.50, 0.14, -1))]); rot = strap(fass, (0, -0.02, 0), (0, 1, 0), 0.46, 0.028)
    lunte = near(rope(curve([(0.05, 0.56, 0.05), (0.02, 0.86, 0.05), (0.22, 1.08, 0.08), (0.48, 1.06, 0.10)], False, 5), 0.065, 5), (0.22, 0.85, 0.05), radius=0.6)
    f = ding([(fass, holz), (reifen, STAHL_DUNKEL), (rot, Material(["#3a0a10", "#96201e", "#e04a30", "#fb9a68", "#ffe0c0"], gloss=0.15, tight=10, grain=maser(1, 0.05), grain_by=0.2)), (lunte, SCHNUR)], 0.84, (-0.10, -0.08), yaw=-14, pitch=20)
    x, y = ebene(GR, AA); o = np.array([0.42, 0.62]); zack = []
    for i in range(9):
        w = i * 0.698 + 0.25 * np.sin(i * 2.1); l = (0.38, 0.22, 0.33, 0.19)[i % 4]; zack.append([(*o, 0.10), (*(o + np.array([np.cos(w), np.sin(w)]) * l), 0.004)])
    e = zungen(zack, x, y, 0.05); return fertig("blast_charge", "baumeister", "#ff9f40", f, glut([e, e + 0.035, e + 0.075], FEUER[1:]))


def all_hands():
    """Säge, Kelle und Holzhammer der drei Leute gekreuzt, die Köpfe weit auseinander, unten zusammengebunden."""
    zahn = [(-0.03, 0.0)]  # Sägeblatt: Rücken rechts, links große Zähne
    for i in range(6): y = 0.12 + i * 0.155; zahn += [(-0.05 - 0.028 * i, y), (-0.165 - 0.028 * i, y + 0.085)]
    blatt_ = plate([(0.22, 0.0), (0.22, 1.12), (-0.21, 1.12), *zahn[::-1]], 0.07, 0.025); heft = holm(curve([(0.10, 0.06), (0.03, -0.18), (0.02, -0.42), (0.12, -0.60)], False, 5), np.interp(np.linspace(0, 1, 16), [0, 0.3, 0.7, 1], [0.20, 0.12, 0.11, 0.17]), 0.10, 0.06)
    saege = [(blatt_, EISEN), (heft, HOLZ_DUNKEL)]
    kelle = [(grow(blade(curve([(0, 1.24), (0.17, 0.90), (0.30, 0.54), (0.24, 0.40), (0, 0.36), (-0.24, 0.40), (-0.30, 0.54), (-0.17, 0.90)], steps=5), 0.07, 0.35), 0.014), mit(EISEN, labs=EISEN.labs + (0.05, 0, 0))), (union(rod((0, 0.42, 0.03), (0, 0.10, 0.03), 0.055), cylinder((0, 0.14, 0.03), (0, 0.04, 0.03), 0.11, 0.125, 0.03)), GOLD), (rod((0, 0.02, 0.03), (0, -0.60, 0.03), 0.105, 0.13), HOLZ_DUNKEL)]
    stiel, holz = griff(-0.66, 1.06, 0.125, HOLZ_HELL, seed=6); hammer = [(uneven(cylinder((-0.40, 0.84, 0), (0.40, 0.84, 0), 0.25, 0.27, 0.05), lambda p: facets(p, 0.3, 5), 0.004), mit(HOLZ_GESCHNITZT, grain=maser(0, 0.08))), (union(*[strap(cylinder((-0.40, 0.84, 0), (0.40, 0.84, 0), 0.25, 0.27, 0.05), (h, 0.84, 0), (1, 0, 0), 0.10, 0.03) for h in (-0.24, 0.25)]), GOLD), (stiel, holz)]
    teile = []
    for modell, o, w, g in ((saege, (0.0, -0.36, -0.16), 45, 1.06), (hammer, (0.0, -0.36, 0.06), -45, 1.06), (kelle, (0.0, -0.34, 0.30), 0, 1.0)): teile += versetzen(modell, o, w, g)
    return fertig("all_hands", "baumeister", "#ffe28a", ding(teile, 0.88, (0, 0), yaw=0, pitch=0))


# --- Schütze ----------------------------------------------------------------------------------------------------------

WEISSROT = mit(FEDER, grain_by=0.10, labs=Material(["#5c4a52", "#b0a09a", "#ece2d2", "#fbf4e6", "#fffdf6"]).labs, second=Material(["#5a141c", "#b22c24", "#ee5a3a", "#ff9a72", "#ffe2cc"]).labs)


STEINSPITZE = mit(FEUERSTEIN, labs=Material(["#1a1d27", "#404853", "#78828a", "#b4bcbd", "#f3f4ec"]).labs, metal=0.08, gloss=0.25)  # matter als Stahl


def pfeil(laenge=2.0, k=1.0, breit=0.17):
    """Der Pfeil der Schützen-Bilder, entlang y, Spitze oben bei laenge / 2: behauene Spitze aus Feuerstein (so steht es im Rezept), zwei glatte helle Fahnen mit rotem Ende. k = wie stämmig, breit = Breite einer Fahne."""
    l = laenge / 2; s = 0.50 * k; um = [(0.0, l), (0.115 * k, l - s * 0.36), (0.200 * k, l - s * 0.74), (0.245 * k, l - s * 0.98), (0.115 * k, l - s * 0.86), (0.06 * k, l - s * 0.96)]; um = um + [(-x, y - 0.012 * k) for x, y in um[:0:-1]]
    spitze = near(behauen(um, [(0, l - s), (0.012 * k, l - s * 0.5), (0, l - 0.02)], 0.17 * k, 0.135 * k, 0.03 * k, 5), (0, l - s, 0), (0, l, 0), 0.29 * k)
    fahne = curve([(0.03, -l + 0.60), (breit * 0.75, -l + 0.42), (breit, -l + 0.26)], False, 4).tolist() + [(breit, -l + 0.12), (breit * 0.80, -l + 0.17), (breit, -l + 0.06), (breit, -l - 0.10), (0.03, -l + 0.04)]
    rechts = plate(fahne, 0.08, 0.03); links = plate(np.array(fahne) * (-1, 1) + (0, 0.02), 0.08, 0.03); fluegel = union(turn(rechts, 14), turn(links, -14)); s = 0.46 * k
    return [(rod((0, -l, 0), (0, l - s * 0.8, 0), 0.075 * k), HOLZ_HELL), (spitze, STEINSPITZE), (near(fluegel, (0, -l, 0), (0, -l + 0.5, 0), 0.32), mit(WEISSROT, where=lambda p: stufe(-p[:, 1], l - 0.24, l - 0.20))), (cylinder((0, l - s - 0.12, 0), (0, l - s * 0.80, 0), 0.115 * k, 0.095 * k, 0.02), LEDER_DUNKEL)]


def arrow_fan():
    """Fünf Pfeile fächern von links unten auf, der mittlere vorn."""
    p = pfeil(1.9, 1.12, 0.185); teile = []
    for i, w in enumerate((42, 21, 0, -21, -42)):
        a = np.radians(45 + w); d = 2.35 + (0, 0.05, 0.12, 0.03, -0.03)[i]; teile += versetzen(p, (np.cos(a) * d - 1.3, np.sin(a) * d - 1.3, (0.0, 0.17, 0.34, 0.19, 0.02)[i]), w - 45, (0.95, 0.99, 1.08, 1.0, 0.93)[i], 1.2)
    return fertig("arrow_fan", "schuetze", "#e8d8a8", ding(teile, 0.87, yaw=0, pitch=0))


def arrow_rain():
    """Drei schlanke Pfeile stürzen steil nach links unten, weit auseinander und verschieden hoch, hinter jedem ein weicher Schweif."""
    p = pfeil(2.2, 1.20, 0.25); teile = []; w = 155; d = np.array([np.cos(np.radians(w + 90)), np.sin(np.radians(w + 90))]); q = np.array([-d[1], d[0]])
    for quer, vor, g in ((-0.70, -0.20, 0.92), (0.0, 0.22, 1.06), (0.66, 0.0, 0.88)): x, y = -q * quer + d * vor; teile += versetzen(p, (x, y, g - 0.9), w, g, g * 1.30)
    schweif = [[(*(np.array(o) + d * 0.25), b), (*(np.array(o) - d * l), b)] for o, l, b in (((-0.27, 0.75), 0.5, 0.070), ((0.10, 0.62), 0.6, 0.085), ((0.64, 0.52), 0.6, 0.070))]
    return fertig("arrow_rain", "schuetze", "#c9b0ff", (*streif(schweif, ["#2f7690", "#6fb6cf"], aus=lambda x, y: 0.6 * stufe(y, 1.05, 0.60)), 0), ding(teile, 0.86, (-0.05, -0.08), yaw=0, pitch=0))


def dodge():
    """Vermummter Schütze springt zur Seite weg: ganze Figur, stark geneigt, ein Bein noch gestreckt, eins angezogen. Der Umhang steht waagerecht nach hinten, am Absprung Staub, dahinter ein blasses Abbild."""
    orange = Material(["#4a1408", "#a83c10", "#ee7a26", "#ffb866", "#fff0d2"], gloss=0.05, grain=flecken(0.3, 0.04), grain_by=0.08, edge=0.8); hose = mit(LEINEN, labs=LEINEN.labs - (0.02, 0, 0)); g = lambda *p: _vec3(p)
    H, N, K = g(0.02, -0.10, 0), g(0.40, 0.26, 0.02), g(0.63, 0.53, 0.04)  # Hüfte, Nacken, Kopf
    glied = lambda punkte, dicken: melt(0.05, *[rod(a, b, p, q) for a, b, p, q in zip(punkte[:-1], punkte[1:], dicken[:-1], dicken[1:])])
    bein1, bein2 = [g(-0.08, -0.14, -0.06), g(-0.44, -0.36, -0.08), g(-0.78, -0.62, -0.10)], [g(0.10, -0.18, 0.10), g(0.50, -0.20, 0.18), g(0.26, -0.50, 0.14)]
    beine = union(glied(bein1, [0.17, 0.14, 0.105]), glied(bein2, [0.17, 0.145, 0.105]))
    stiefel = union(melt(0.05, rod((-0.60, -0.48, -0.09), (-0.80, -0.63, -0.10), 0.135, 0.125), rod((-0.80, -0.65, -0.10), (-0.98, -0.82, -0.08), 0.115, 0.085)), melt(0.05, rod((0.36, -0.38, 0.15), (0.24, -0.54, 0.14), 0.135, 0.125), rod((0.24, -0.58, 0.14), (0.44, -0.74, 0.16), 0.115, 0.09)))
    rumpf = melt(0.08, rod(H, N - (0.04, 0.05, 0), 0.20, 0.235), ball(N - (0.08, 0.12, 0), (0.27, 0.22, 0.20))); guertel = near(strap(rumpf, (0.09, -0.03, 0), (0.72, 0.68, 0), 0.10, 0.04), (0.09, -0.03, 0), radius=0.42)
    arme = union(glied([g(0.50, 0.14, 0.16), g(0.78, -0.02, 0.24), g(1.02, 0.14, 0.26)], [0.115, 0.095, 0.08]), glied([g(0.22, 0.26, 0.14), g(-0.02, 0.10, 0.22), g(-0.28, 0.12, 0.20)], [0.11, 0.09, 0.08])); haende = union(ball((1.07, 0.18, 0.26), 0.105), ball((-0.34, 0.13, 0.20), 0.10))
    haube = uneven(melt(0.08, ball(K, (0.30, 0.31, 0.29)), rod(K + (-0.10, 0.16, -0.05), K + (-0.42, 0.24, -0.12), 0.17, 0.03)), lambda p: 0.5 + 0.5 * np.sin(p[:, 1] * 9 - p[:, 0] * 7), 0.012); gesicht = K + (0.07, -0.03, 0.27); hohl = ball(gesicht, (0.20, 0.215, 0.26))
    dunkel = ball(K + (0.05, -0.03, 0.03), (0.215, 0.23, 0.20)); augen = union(*[ball(K + (0.07 + a, 0.0 + a * 0.3, 0.225), (0.048, 0.032, 0.03)) for a in (-0.075, 0.085)]); kragen = near(tube([(*(N + (np.cos(w) * 0.23, np.sin(w) * 0.10 + 0.03 + np.cos(w) * -0.08, np.sin(w) * -0.20 + 0.02)),) for w in np.linspace(0, 2 * np.pi, 19)], 0.070), N, radius=0.45)
    tuch = curve([(0.46, 0.44), (0.16, 0.62), (-0.22, 0.62), (-0.62, 0.74), (-1.10, 0.70), (-0.92, 0.54), (-1.16, 0.38), (-0.88, 0.28), (-1.02, 0.08), (-0.56, 0.10), (-0.16, 0.02), (0.16, 0.06), (0.40, 0.16)], steps=5); falten = lambda p: 0.5 + 0.5 * np.sin((p[:, 1] - 0.10 * np.sin(p[:, 0] * 3.0) + 0.10 * p[:, 0]) * 19)
    welle = lambda p, t=plate(tuch, 0.16, 0.06): t(p - np.stack([0 * p[:, 0], 0 * p[:, 0], -0.22 + 0.08 * np.sin(p[:, 0] * 4.0)], 1)) * 0.75; umhang = near(uneven(welle, falten, 0.032), (-0.8, 0.38, -0.2), (0.3, 0.35, -0.2), 0.64)
    figur = [(near(beine, (0, -0.45, 0), radius=0.95), hose), (near(rumpf, (0.2, 0.05, 0), radius=0.62), LEDER_DUNKEL), (near(arme, (0.35, 0.2, 0), radius=0.90), hose), (near(union(stiefel, haende), (0.0, -0.4, 0), radius=1.4), LEDER_HELL), (near(union(cut(haube, hohl), kragen), K, radius=0.66), orange), (dunkel, Material(["#0a0a12", "#141620", "#1e222e", "#2c3240", "#444c5c"], gloss=0)), (augen, Material(["#fff2c0", "#fffbe6", "#ffffff"], glow=1.0)), (guertel, GOLD)]
    hinten = [teil for a, b, w in ((0.00, 0.96, 160), (0.20, 1.02, 171)) for teil in versetzen(pfeil(1.1, 0.85, 0.24), (a + np.sin(np.radians(w)) * 0.55, b + np.cos(np.radians(w)) * 0.55, -0.42), -w, 1.0, 0.75)]  # Köcher: zwei Pfeile schauen über die Schulter
    k = dict(yaw=-6, pitch=4); e = einpassen([*figur, *hinten, (umhang, orange)], {**KAMERA["faehigkeit"], **k}, 0.84); s = 1.12 / e["zoom"]; lage = lambda teile, dx, dy, fein: photo(teile, None, GR, outline=0, shadow=0, aa=fein, **{**KAMERA["faehigkeit"], **k}, zoom=e["zoom"], shift=(e["shift"][0] + (0.02 + dx) * s, e["shift"][1] + (0.10 + dy) * s))
    x, y = ebene(GR, 1); luft = 1 - stufe(np.maximum(np.abs(x), np.abs(y)), 0.70, 0.90); abbild = (to_linear(np.array(rgb("#32819a"))) * np.ones((GR, GR, 1)), np.clip(weich(np.asarray(lage(figur, -0.24, -0.02, 1).getchannel("A"), float) / 255, GR * 0.006) * 2 - 0.5, 0, 1) * 0.85 * luft * stufe(-x, 0.24, 0.46))
    return fertig("dodge", "schuetze", "#c8f0ff", (*abbild, 0.012), staub([(-0.60, -0.68, 0.155), (-0.79, -0.71, 0.105), (-0.42, -0.72, 0.115), (-0.54, -0.77, 0.11), (-0.27, -0.75, 0.07)], [(-0.14, -0.62, 0.045)]), entwickeln(lage([*figur, *hinten, (umhang, orange)], 0, 0, AA), **WERTE))


ALLE = ["fireball", "frost_ring", "fire_chunk", "healing_ring", "blessing", "great_healing", "storm_run", "whirl", "horn_call", "work_rush", "blast_charge", "all_hands", "dodge", "arrow_fan", "arrow_rain"]


if __name__ == "__main__":  # python3 faehigkeiten.py [vorschau] [name …]
    if "vorschau" in sys.argv: GR, AA = 128, 1
    for name in [a for a in ALLE if a in sys.argv[1:]] or ALLE:
        t = time.time(); b = globals()[name](); print(f"  {time.time() - t:.0f} s", flush=True)
        if GR == 128: b.save(os.path.join(PROBE, name + ".png"))
    if len(sys.argv) == 1: blatt(os.path.join(PROBE, "blatt_faehigkeiten.png"), ["abilities/" + n for n in ALLE])
