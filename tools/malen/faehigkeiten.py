"""Die Bilder der Fähigkeiten und ihrer Verbesserungen. python3 faehigkeiten.py baut alle und das Blatt, python3 faehigkeiten.py whirl nur eines.

Jedes Bild: grund() in der Klassenfarbe, davor Schichten (Farbe linear, Deckung), jede mit dunklem Saum in der Schattenfarbe des Feldes.
Feste Dinge sind Modelle (ding), Feuer, Wind und Schall sind flach gemalte Zungen (glut, streif). Alles rechnet in der Endgröße.
"""
from werkstoffe import *
from werkstoffe import _vec3, _ziel
import oberflaeche, werkzeug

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
def turn_y(w): return matrix(-np.degrees(w), 0, 0)  # x-Achse zeigt in Richtung w der Bodenebene


STAUB = Material(["#7a3f34", "#b98464", "#e2bd98", "#fbe6cc", "#fffaf0"], gloss=0, dirt=0.4)  # überall derselbe Staub


def staub(*wolken):
    """Staubwolken als Schicht: je Wolke eine Liste (x, y, Halbmesser) in Bildkoordinaten, ihre Kugeln verschmelzen weich."""
    x, y, r = np.array([o for w in wolken for o in w]).T; a, b, c, d = (x - r).min(), (x + r).max(), (y - r).min(), (y + r).max()
    return ding([(union(*[melt(0.06, *[ball((*o[:2], (i % 3 - 1) * 0.05), o[2]) for i, o in enumerate(w)]) for w in wolken]), STAUB)], max(b - a, d - c) / 2, ((a + b) / 2, (c + d) / 2), yaw=0, pitch=0)


def relief(umriss, hoch=0.22, weit=0.22, z=0.0):
    """Pralles Stück mit gezeichnetem Umriss: am Rand flach, nach weit innen hoch gewölbt. Für Tiere: Den Umriss zeichnet man sicherer, als man ihn aus Kugeln baut."""
    o = WeicherUmriss(umriss); return lambda p: np.maximum(np.abs(p[:, 2] - z) - hoch * np.sqrt(np.clip(-o(p[:, 0], p[:, 1]) / weit, 0, 1)), o(p[:, 0], p[:, 1])) * 0.55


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


FREI = {"storm_run": "paths", "horn_call": "warlords", "work_rush": "overseers"}  # dieselben Motive ohne Feld für die Forschung: Dort hat kein anderes Bild eines


def frei(ziel, dunkel, schichten, saum):
    """Die Schichten ohne Feld, nur mit ihrem dunklen Saum. Der Hintergrund bleibt durchsichtig."""
    c = np.broadcast_to(dunkel, (GR, GR, 3)); a = np.zeros((GR, GR))
    for s in schichten:
        b = s[2] if len(s) > 2 else saum
        if b: rand = np.clip(weich(s[1], GR * b * 0.6) * 2.6 - 0.12, 0, 0.96); c = auflegen(c, dunkel, rand); a = np.maximum(a, rand)
        c = auflegen(c, s[0], s[1]); a = np.maximum(a, s[1])
    Image.fromarray((np.concatenate([to_srgb(np.clip(c, 0, 1)), a[..., None]], -1) * 255 + 0.5).astype(np.uint8), "RGBA").save(_ziel(ziel), optimize=True)


def fertig(name, klasse, licht, *schichten, mitte=(0, 0), saum=0.026):
    """Schichten von hinten nach vorn auf das Feld legen, um jede ein dunkler Saum, dann speichern. (Farbe, Deckung) oder (Farbe, Deckung, Saumbreite)."""
    c, a = grund(klasse, licht, mitte); dunkel = to_linear(np.array(rgb(SAUM[klasse])))
    for s in schichten:
        f, d = s[:2]; b = s[2] if len(s) > 2 else saum
        if b: c = auflegen(c, dunkel, np.clip(weich(d, GR * b) * 2.6 - 0.12, 0, 0.96))
        c = auflegen(c, f, d)
    motiv = np.max([s[1] for s in schichten], 0) > 0.6; g = to_srgb(c) @ (0.299, 0.587, 0.114) * 255
    if name in FREI and GR == 256: frei(f"icons/techs/{FREI[name]}", dunkel, schichten, saum)
    print(f"{name}: Motiv im Mittel {g[motiv].mean():.0f} (Soll > 140), Feld höchstens {g[~(weich(motiv * 1.0, GR * 0.02) > 0.02) & (a > 0.9)].max():.0f} (Soll < {sum(HELL.get(klasse, (26, 44)))}), Deckung {motiv.mean():.2f}")
    return fertig_flach(c, a, f"abilities/{name}" if GR == 256 else None, GR)


# --- Magier -----------------------------------------------------------------------------------------------------------

FEUER = [["#6e0c0a", "#c8280a", "#ee4a0c", "#ff8a26"], ["#dc4408", "#ff7a14", "#ffa032"], ["#ff9418", "#ffc83e", "#ffe474"], ["#ffdc5a", "#fff6c0", "#fffff0"]]

LAVA = ["#c82c04", "#f4660a", "#ff9c1c", "#ffd84e", "#fff8c8"]  # Glut in Rissen und an Bruchflächen
WEISSGLUT = Material(["#ff9c1c", "#ffc23a", "#ffe27a", "#fff6c0", "#fffff0"], glow=0.95, edge=0, dirt=0)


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
        w = i * 2 * np.pi / zahl + r.normal(0, 0.07) + 0.35; l = (0.66, 0.46, 0.58, 0.42)[i % 4] * r.uniform(0.94, 1.08); a = np.array([np.cos(w), 0, np.sin(w)])
        teile.append(prisma(a * 0.42 + (0, 0, 0), a * (0.46 + l) + (0, l * 0.34, 0), 0.185 * r.uniform(0.92, 1.1), w, 2.1, seed=i))
        v = w + np.pi / zahl; b = np.array([np.cos(v), 0, np.sin(v)]); teile.append(prisma(b * 0.46, b * 0.78 + (0, 0.16, 0), 0.115, v, 1.8, seed=i + 20))
    fuss = lambda p: np.clip(1.15 * np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) - 0.35, 0, 1)
    eis = Material(["#0c2a66", "#1d62ac", "#4cb0e8", "#a4e8fb", "#fcffff"], gloss=0.9, tight=50, metal=0.35, edge=1.0, dirt=0.4, glow=0.10, grain=fuss, grain_by=0.55)
    return fertig("frost_ring", "magier", "#8fdcff", ding([(union(*teile, reif), eis)], 0.92, (0, 0), pitch=60, yaw=-6))


def fire_chunk():
    """Schwerer glühender Brocken stürzt nach links unten: vorn weißglühend, breite Risse voller Glut, das Feuer steht als Fahne dahinter."""
    x, y = ebene(GR, AA); fels = bruchstein((0, 0, 0), (0.92, 0.86, 0.80), 11, 9, 0.035, 7, 0, 8, 0.05)
    linien = [[(-0.70, 0.40, 0.005), (-0.40, 0.18, 0.055), (-0.10, 0.20, 0.070), (0.06, -0.06, 0.12), (-0.08, -0.36, 0.11), (-0.10, -0.70, 0.07)], [(0.06, -0.06, 0.10), (0.36, 0.06, 0.065), (0.46, 0.32, 0.045), (0.60, 0.46, 0.004)], [(-0.40, 0.18, 0.055), (-0.52, -0.10, 0.045), (-0.70, -0.22, 0.004)]]
    riss = lambda x, y: zungen(linien, x, y, 0.02); vorn = _unit3((-0.55, -0.83, 0.10)); heiss = lambda p: np.maximum(stufe(-riss(p[:, 0], p[:, 1]), -0.03, 0.01) * (p[:, 2] > 0), stufe(p @ vorn + 0.05 * np.sin(p[:, 0] * 8 + p[:, 1] * 5), 0.40, 0.60))
    kruste = Material(["#150d1c", "#32242f", "#594650", "#806c6e", "#ecc8a4"], gloss=0.12, tight=12, edge=1.0, dirt=0.5, second=LAVA, where=heiss, grain=lambda p: np.where(heiss(p) > 0.4, 0.80 + 4 * np.clip(-riss(p[:, 0], p[:, 1]), 0, 0.08), 0.62), grain_by=0.55)
    f = flammen((-0.20, -0.24), 0.62, 62, [(0.0, 1.34, 0.34, 0.06), (-0.34, 1.00, 0.24, -0.02), (0.36, 1.02, 0.24, 0.12)], x, y, vor=0.35, kerne=((1.0, 1.0, 0), (0.84, 0.88, 0.022), (0.64, 0.76, 0.05), (0.36, 0.58, 0.10)))
    return fertig("fire_chunk", "magier", "#ff5a2b", glut(f, FEUER, strom(x, y, 62, 0.42, 3)), (*ding([(engrave(fels, lambda x, y: np.maximum(riss(x, y) + 0.05, 0), 0.10, 0.05), kruste)], 0.57, (-0.20, -0.25)), 0.010), funken([(-0.72, 0.42, 0.045), (0.66, -0.36, 0.038)], 62), mitte=(-0.1, -0.1))


def molten_rock():
    """Gesteinsglut: Ein Felsblock birst von innen. Kantige Stücke rücken auseinander, an jeder Bruchfläche glüht es. Keine Flammen, sonst liest man den Feuerbrocken."""
    H = 0.62; kerne = np.array([(-0.44, 0.20, 0.36), (0.20, 0.46, 0.30), (0.06, -0.30, 0.50), (0.56, -0.06, 0.16), (-0.36, -0.50, 0.02), (-0.10, 0.42, -0.42), (0.40, -0.52, -0.30), (-0.52, 0.02, -0.36)]); teile = []
    seiten = np.concatenate([np.eye(3), -np.eye(3)])
    for i, k in enumerate(kerne):
        n = np.delete(kerne, i, 0) - k; weit = ((np.delete(kerne, i, 0) + k) / 2 * n).sum(1) / np.sqrt((n * n).sum(1)); weg = _vec3(k * 0.42)
        stueck = uneven(planes(np.concatenate([n, seiten]), np.concatenate([weit, [H] * 6]), (0, 0, 0), 0.035), lambda p: facets(p, 0.26, 4), 0.016); innen = lambda p, o=weg: stufe(H - 0.045 - np.abs(p - o).max(1), -0.015, 0.015)
        teile.append((near(move(stueck, weg), k * 1.42, radius=0.66), mit(STEIN_GRAU, second=Material(LAVA).labs, where=innen, grain=lambda p, o=weg: np.where(innen(p, o) > 0.5, 1.30 - 0.70 * np.sqrt(((p - o) ** 2).sum(1)), 0.58 + 0.5 * (bruch()(p) - 0.5)), grain_by=0.9)))
    splitter = union(*[bruchstein(o, (g, g * 0.8, g * 0.9), i, 8, 0.02, 6, 0, 0) for i, (o, g) in enumerate((((-1.02, 0.56, 0.3), 0.13), ((0.86, 0.94, 0.1), 0.11), ((-0.92, -0.66, 0.3), 0.10), ((1.10, -0.34, 0.2), 0.12), ((-0.06, 1.12, 0), 0.09)))])
    x, y = ebene(GR, AA); strahl = [[(0, 0, 0.42), (np.cos(w) * l, np.sin(w) * l, 0.01)] for w, l in ((0.30, 0.86), (1.22, 0.94), (2.10, 0.84), (2.86, 0.92), (3.86, 0.86), (4.52, 0.90), (5.52, 0.90))]; e = zungen(strahl, x, y, 0.08)
    return fertig("molten_rock", "magier", "#ff8a2b", glut([e, e + 0.07, e + 0.15], FEUER[1:]), ding([*teile, (ball((0, 0, 0), 0.42), WEISSGLUT)], 0.76, yaw=-32, pitch=24), ding([(splitter, STEIN_GRAU)], 0.90, yaw=-32, pitch=24))


def wildfire():
    """Flächenbrand: breite, niedrige Feuerfront auf verkohltem Boden, ungleich hohe Zungen, alle vom Wind nach rechts gedrückt."""
    x, y = ebene(GR, AA); p = np.stack([x, y, 0 * x], -1).reshape(-1, 3).astype(F); hoehe = np.clip((y + 0.5) / 0.8, 0, 1); u, v = (a + (waves(p, 0.20, s).reshape(x.shape) - 0.5) * 0.11 * hoehe for a, s in ((x, 3), (y, 8)))
    def front(zuege, boden, links, rechts, lagen=((1.0, 1.0), (0.76, 0.84), (0.52, 0.66), (0.30, 0.46))):
        out = []
        for dick, hoch in lagen:
            linien = [[(links + 0.07 / dick, boden, 0.10 * dick), (rechts - 0.07 / dick, boden, 0.10 * dick)]]
            for a, h, b, w in zuege: t = np.linspace(0, 1, 16); linien.append(np.stack([a + w * (t ** 1.8 - 0.25 * np.sin(np.pi * t)), boden + h * hoch * t, b * dick * (1 - t) ** 0.8 * (1 + 0.35 * np.sin(np.pi * t)) + 0.002], 1))
            out.append(np.maximum(zungen(linien, u, v, 0.05 * dick), -0.66 - y))  # nichts schaut unter dem Boden heraus
        return out
    feuer = front([(-0.80, 0.42, 0.13, 0.10), (-0.52, 0.98, 0.21, 0.22), (-0.22, 0.56, 0.14, 0.18), (0.12, 1.28, 0.28, 0.30), (0.44, 0.62, 0.15, 0.20), (0.70, 0.86, 0.17, 0.18)], -0.50, -0.94, 0.92)
    boden = ding([(uneven(melt(0.06, ball((0, -0.04, 0), (1.0, 0.13, 0.36)), *[ball((a, 0.04, 0.12), (g, g * 0.62, g)) for a, g in ((-0.74, 0.15), (-0.40, 0.20), (-0.02, 0.17), (0.34, 0.22), (0.72, 0.16))]), lambda p: facets(p, 0.2, 3), 0.035), mit(STEIN_DUNKEL, second=Material(["#5a1a0c", "#a83208", "#ee6a10", "#ffa62a", "#ffd860"]).labs, where=lambda p: 0.92 * stufe(p[:, 1] + 0.10 * noise(p, 0.12, 1), 0.08, 0.16)))], 0.94, (0, -0.60), yaw=0, pitch=14)
    return fertig("wildfire", "magier", "#ff6a2b", glut(feuer, FEUER, 0.14 * stufe(-y, -0.4, 0.4)), (*boden, 0.012), funken([(-0.62, 0.52, 0.030), (-0.06, 0.70, 0.034), (0.84, 0.66, 0.028)], 250))


def fire_lance():
    """Feuerlanze: ein Speer schießt nach rechts oben, die Spitze weißglühend, das Feuer liegt als schmaler, langer Keil hinter ihr."""
    x, y = ebene(GR, AA); w = np.radians(45); s, q = x * np.cos(w) + y * np.sin(w), y * np.cos(w) - x * np.sin(w); p = np.stack([s, q, 0 * s], -1).reshape(-1, 3).astype(F); q = q + (waves(p, 0.30, 2).reshape(x.shape) - 0.5) * 0.09 * stufe(-s, -0.4, 0.6)
    def keil_(dick, kurz, vor):
        linien = []
        for q0, lang, b, biegung in ((0.0, 1.85, 0.12, 0.02), (0.10, 1.42, 0.11, 0.13), (-0.10, 1.56, 0.11, -0.15), (0.14, 0.92, 0.09, 0.17), (-0.14, 1.04, 0.09, -0.19)):
            t = np.linspace(0, 1, 14); linien.append(np.stack([0.62 - vor - lang * kurz * t, q0 * dick ** 0.5 * (1 - 0.6 * (1 - t) ** 4) + biegung * t ** 1.3 * dick ** 0.3, b * dick * (1 - t) ** 0.7 * (0.55 + 0.45 * stufe(t, 0, 0.25)) + 0.002], 1))
        return zungen(linien, s, q, 0.04 * dick)
    lagen = [keil_(1.0, 1.0, 0), keil_(0.72, 0.84, 0.02), keil_(0.46, 0.66, 0.04), keil_(0.24, 0.42, 0.05)]
    um = np.array([(0, 1.40), (0.10, 1.02), (0.245, 0.60), (0.30, 0.30), (0.13, 0.44), (0.07, 0.34), (-0.07, 0.34), (-0.13, 0.44), (-0.30, 0.30), (-0.245, 0.60), (-0.10, 1.02)]); heiss = Material(["#c83404", "#ff7a12", "#ffb82e", "#ffec8c", "#fffff2"], gloss=0.3, tight=20, edge=1.0, dirt=0.3, glow=0.12)
    speer = [(grow(blade(um, 0.26, 0.9), 0.012), heiss), (rod((0, 0.42, 0), (0, -1.16, 0), 0.066, 0.034), mit(heiss, glow=0.5, grain=lambda p: stufe(p[:, 1], -1.2, 0.3), grain_by=1.1))]
    return fertig("fire_lance", "magier", "#ff8a2b", glut(lagen, FEUER, 0.55 * stufe(s, -0.6, 0.7)), (*ding(speer, 0.88, (0.05, 0.05), yaw=0, pitch=0, roll=-45), 0.012), funken([(-0.72, -0.14, 0.034), (-0.08, -0.70, 0.030), (0.10, 0.62, 0.026)], 225), mitte=(0.35, 0.35))


def deep_frost():
    """Tiefer Frost: ungleich lange Eiszapfen hängen von einem verschneiten Sims."""
    zapfen = []; mitten = []
    for i, (a, l, d, z) in enumerate(((-0.72, 0.84, 0.19, 0.02), (-0.30, 1.60, 0.26, 0.12), (0.06, 0.66, 0.16, 0.22), (0.38, 1.20, 0.23, 0.10), (0.75, 0.72, 0.18, 0.0))):
        t = np.linspace(0, 1, 40); q = d * (1 - t) ** 0.78 * (1 + 0.06 * np.sin(t * 11 + i * 2)); y = 0.60 - l * t; krumm = curve([(y[-1], 0.05 * np.sin(i * 2 + 1)), ((y[0] + y[-1]) / 2, 0.02 * np.sin(i * 3)), (y[0], 0)], False, 6)
        zapfen.append(near(sway(drehteil(np.concatenate([[(0, y[0] + 0.1), (q[0], y[0] + 0.1)], np.stack([q, y], 1)]), (a, 0, z)), krumm), (a, 0.62, z), (a, 0.60 - l, z), d + 0.10)); mitten.append(a)
    sims = uneven(melt(0.2, ball((-0.45, 0.66, 0), (0.52, 0.22, 0.34)), ball((0.10, 0.72, 0), (0.60, 0.26, 0.36)), ball((0.58, 0.66, 0), (0.40, 0.20, 0.32))), lambda p: facets(p, 0.3, 2), 0.03); schnee = melt(0.14, *[ball((a, 0.88 + h, 0.05), (b, 0.17, 0.36)) for a, h, b in ((-0.62, -0.04, 0.34), (-0.16, 0.06, 0.40), (0.30, 0.04, 0.36), (0.70, -0.05, 0.27))])
    def klar(p): q = p[:, 0] - np.array(mitten)[np.argmin(np.abs(p[:, 0:1] - np.array(mitten)), 1)]; return 0.10 + 0.80 * stufe(p[:, 1], 0.60, -0.9) + 0.45 * stufe(np.abs(q + 0.055 * stufe(p[:, 1], -0.9, 0.3)), 0.045, 0.015) * stufe(p[:, 1], 0.46, 0.06) + 0.30 * (noise(p, 0.07, 1, (1, 0.08, 1), 4) - 0.5)
    eis = Material(["#0c2a66", "#1d62ac", "#4cb0e8", "#a4e8fb", "#fcffff"], gloss=0.8, tight=40, metal=0.12, edge=1.0, dirt=0.4, glow=0.12, grain=klar, grain_by=0.70)
    return fertig("deep_frost", "magier", "#8fdcff", ding([(melt(0.10, sims, *zapfen), eis), (schnee, Material(["#5c7fb8", "#9fc4e6", "#dcedf8", "#f6fbff", "#ffffff"], gloss=0.1, edge=0.4))], 0.88, (0, 0.0), yaw=-10, pitch=2))


def great_impact():
    """Großer Einschlag: Aus einem Krater schießt es strahlenförmig hoch, Brocken fliegen, am Boden läuft eine helle Druckwelle als Ring nach außen."""
    r = np.random.default_rng(4); schollen = []
    for i in range(11):
        w = i * 2 * np.pi / 11 + r.normal(0, 0.08) + 0.2; g = (0.25, 0.18, 0.22, 0.16)[i % 4] * r.uniform(0.95, 1.1); o = _vec3((np.cos(w) * 0.78, 0.0, np.sin(w) * 0.78)); teil = bruchstein((0, 0, 0), (g * 1.35, g * 0.70, g * 1.15), i, 9, 0.03, 8, 0, 6, 0.05)
        schollen.append(near(lambda p, t=teil, o=o, a=turn_y(w), m=matrix(roll=28): t((p - o) @ a @ m), o, radius=g * 1.7))
    innen = lambda p: stufe(0.72 - np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) - 0.3 * p[:, 1], -0.03, 0.04)
    rand = mit(STEIN_GRAU, second=Material(LAVA).labs, where=innen, grain=lambda p: np.where(innen(p) > 0.5, 0.80, 0.30), grain_by=0.6); see = cylinder((0, -0.30, 0), (0, -0.10, 0), 0.70, 0.70, 0.02); kocht = Material(["#b82404", *LAVA[1:], "#fffff0"], edge=0, dirt=0, glow=0.2, grain=lambda p: 1.02 - 1.35 * np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) + 0.6 * (noise(p, 0.30, 2, seed=2) - 0.5), grain_by=0.9)
    x, y = ebene(GR, AA); o = np.array([0.0, -0.44]); strahlen = []
    for w, l, b in ((157, 0.80, 0.16), (134, 1.12, 0.21), (113, 0.90, 0.19), (94, 1.30, 0.27), (69, 1.02, 0.21), (46, 1.20, 0.22), (22, 0.82, 0.16)):
        a = np.radians(w); strahlen.append([(*(o + (np.cos(a) * 0.16, 0.02)), b), (*(o + np.array([np.cos(a), np.sin(a)]) * l), 0.004)])
    e = zungen(strahlen, x, y, 0.03); brocken = union(*[bruchstein((a, b, 0), (g, g * 0.85, g), i + 3, 9, 0.02, 6, 0, 4) for i, (a, b, g) in enumerate(((-0.70, 0.36, 0.17), (0.36, 0.74, 0.13), (0.80, 0.20, 0.15), (-0.30, 0.80, 0.10)))])
    welle = [bogen((0, -0.44), 0.93, 146, 394, 0.080, 60, 0.46, form=lambda t: np.sin(np.pi * t) ** 0.8)]
    return fertig("great_impact", "magier", "#ff5a2b", glut([e, e + 0.045, e + 0.10, e + 0.16], FEUER), (*ding([(union(*schollen), rand), (see, kocht)], 0.74, (0, -0.42), yaw=0, pitch=30), 0.014), ding([(brocken, STEIN_GRAU)], 0.86, (0.04, 0.42), yaw=0, pitch=0), streif(welle, ["#8f7ff0", "#d8ccff", "#fffaff"]))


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


def kranz(fuelle):
    """Ring aus Licht, um den sich Blätter in eine Richtung legen, große und kleine im Wechsel."""
    r = np.random.default_rng(2); b = laub(0.56); blaetter = []
    for i in range(7):
        w = i * 360 / 7 + r.uniform(-5, 5); g = (0.80, 0.60, 0.74, 0.66, 0.82, 0.56, 0.70)[i]; a = np.radians(w); blaetter.append(setzen(b, (np.cos(a) * 0.60, np.sin(a) * 0.60, 0.10), w - 20, g * 1.18, r.uniform(-12, 12), r.uniform(-12, 12), g * 1.18))
    return ding([(union(*blaetter), BLATT), (ring((0, 0, 0), (0, 0, 1), 0.59, 0.105), Material(["#5a9a3a", "#b4e070", "#ecffb4", "#fcffe0", "#fffff6"], glow=0.5, edge=0.2, dirt=0.6))], fuelle, yaw=-8, pitch=10)


def healing_ring(): return fertig("healing_ring", "heiler", "#7bea7b", kranz(0.90))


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


LICHTGOLD = Material(["#7a3208", "#c87410", "#f6b42c", "#ffe07a", "#fffbe0"], gloss=0.35, tight=18, edge=0.7, dirt=0.6, glow=0.10)  # Gold der Segen


def stundenglas(glasfarben, sandfarben):
    """Stundenglas mit goldenen Deckeln und drei Pfosten, aufrecht entlang y, 2,1 hoch, oben noch ein Rest Sand."""
    glas = drehteil([(0, -0.84), (0.37, -0.84), *curve([(0.40, -0.78), (0.45, -0.52), (0.32, -0.22), (0.075, 0.0), (0.32, 0.22), (0.45, 0.52), (0.40, 0.78)], False, 6), (0.37, 0.84), (0, 0.84)])
    def sand(p): x, y = np.abs(p[:, 0]), p[:, 1]; return np.maximum(np.maximum(stufe(-0.24 - 0.62 * x - y, -0.01, 0.01), stufe(0.42 + 0.30 * x - y, -0.01, 0.01) * (y > 0.03)), stufe(0.030 - x, -0.008, 0.008) * (np.abs(y + 0.15) < 0.2))
    scheibe = mit(Material(glasfarben, gloss=1.0, tight=34, edge=0.3), second=Material(sandfarben).labs, where=sand, grain=lambda p: 0.45 + 0.50 * sand(p) * (0.7 + 0.5 * noise(p, 0.10, 1)), grain_by=0.6)
    deckel = union(*[drehteil([(0, s_ * 0.82), (0.50, s_ * 0.82), (0.56, s_ * 0.87), (0.56, s_ * 0.95), (0.44, s_ * 1.02), (0.20, s_ * 1.05), (0, s_ * 1.05)][::int(s_)]) for s_ in (1, -1)]); pfosten = union(*[melt(0.04, rod((np.cos(w) * 0.47, -0.88, np.sin(w) * 0.47), (np.cos(w) * 0.47, 0.88, np.sin(w) * 0.47), 0.052), *[ball((np.cos(w) * 0.47, h, np.sin(w) * 0.47), 0.080) for h in (-0.45, 0.45)]) for w in (0.15, 2.45, 4.4)])
    return [(near(glas, (0, -0.8, 0), (0, 0.8, 0), 0.5), scheibe), (deckel, LICHTGOLD), (pfosten, mit(GOLD, metal=0.45))]


def long_blessing():
    """Langer Segen: Stundenglas, der Sand darin ist grünes Licht, an den Pfosten treiben Blätter."""
    uhr = stundenglas(["#0c4a3a", "#2a8a70", "#86d8bc", "#d4fbe8", "#ffffff"], ["#1f8a2c", "#58cc3c", "#a4f05e", "#dcff9a", "#fbffdc"]); b = laub(0.62); zweig = [setzen(b, (0.46, 0.20, 0.18), -62, 0.56, -10, 0), setzen(b, (0.44, 0.52, 0.18), -20, 0.50, 12, 0), setzen(b, (-0.40, -0.40, 0.34), 66, 0.54, 10, 0), setzen(b, (0.44, -0.30, 0.20), -96, 0.44, -10, 0)]
    return fertig("long_blessing", "heiler", "#7bea7b", ding([*uhr, (union(*zweig), BLATT)], 0.88, yaw=-12, pitch=12, roll=-9))


def wide_ring():
    """Weiter Kreis: Ein Tropfen Licht fällt, und die Wellen laufen weit nach außen, zwei Blätter treiben mit. Flache Leuchtringe um eine Mitte liest man als Auge."""
    q = np.linspace(0, 1.46, 90); hoehe = 0.10 * np.cos(q * 14.6) * np.exp(-q * 0.35) - 0.22 * np.clip(q - 1.36, 0, 1); welle = drehteil([(0, -0.16), (1.36, -0.16), (1.46, -0.07), *np.stack([q, hoehe], 1)[::-1]])
    def zeichnung(p):  # Kämme hell, Täler dunkel, mit klaren Rändern; die Lichter reißen auf wie auf bewegtem Wasser
        w = np.arctan2(p[:, 2], p[:, 0]); h = p[:, 1] + 0.012 * np.sin(w * 9 + p[:, 1] * 30) + 0.008 * np.sin(w * 17 + 2); return 0.18 + 0.30 * stufe(h, -0.042, -0.030) + 0.26 * stufe(h, 0.018, 0.030) + 0.34 * stufe(h - 0.018 * np.sin(w * 5 + np.hypot(p[:, 0], p[:, 2]) * 9), 0.052, 0.062)
    wasser = Material(["#0a5038", "#178a4c", "#4ccb62", "#b2f486", "#fbffdc"], gloss=0.5, tight=26, edge=0.7, dirt=0.7, glow=0.10, grain=zeichnung, grain_by=0.95); licht = Material(["#3fae4c", "#a8ec6c", "#e6ffae", "#fbffe0", "#fffff6"], gloss=0.9, tight=30, glow=0.35, edge=0.3)
    tropfen = drehteil(curve([(0, -0.30), (0.17, -0.25), (0.27, -0.06), (0.22, 0.14), (0.09, 0.40), (0, 0.66)], False, 6)); b = laub(0.62); treibt = [setzen(b, (0.62, 0.10, 0.56), 0, 0.60, -100, -56), setzen(b, (-0.66, 0.12, 0.44), 0, 0.52, 62, -52)]
    return fertig("wide_ring", "heiler", "#7bea7b", ding([(near(welle, (-1.0, 0, 0), (1.0, 0, 0), 1.5), wasser), (move(tropfen, (0.0, 0.72, 0)), licht), (union(*treibt), mit(BLATT, glow=0, labs=BLATT.labs - (0.05, 0, 0)))], 0.92, yaw=0, pitch=36))


def burning_light():
    """Brennendes Licht: Ein großes Blatt steht in goldenen Flammen."""
    x, y = ebene(GR, AA); feuer = [["#a83c08", "#ea8412", "#ffb224"], ["#f59a14", "#ffc832", "#ffe468"], ["#ffe06a", "#fff2a4", "#fffbd8"], ["#fff6c4", "#fffff0"]]
    f = flammen((0.0, -0.34), 0.50, 90, [(0.02, 1.28, 0.34, 0.06), (-0.30, 0.96, 0.23, -0.12), (0.30, 1.08, 0.22, 0.12), (-0.44, 0.56, 0.13, -0.12), (0.44, 0.64, 0.13, 0.14)], x, y, vor=0.3, seed=4, kerne=((1.0, 1.0, 0), (0.80, 0.86, 0.03), (0.60, 0.72, 0.06), (0.36, 0.5, 0.1)))
    blatt_ = ding([(setzen(laub(0.66), (0, 0, 0), 4, 1.0), mit(BLATT, edge=1.2))], 0.54, (0.0, -0.22), yaw=-10, pitch=6)
    return fertig("burning_light", "heiler", "#ffe27a", glut(f, feuer), (*blatt_, 0.012), funken([(-0.64, 0.34, 0.036), (0.66, 0.50, 0.032), (0.26, 0.88, 0.026)], 270, ["#f59a14", "#fff2a4", "#fffff0"]))


def steady_blessing():
    """Steter Schutz: eine Schildkröte, ihr Panzer aus dem Gold des Schutzsegens. Sie trägt ihren Schild immer bei sich."""
    c, k = _vec3((0, 0.0, 0)), _vec3((0.80, 0.64, 0.66)); r = np.random.default_rng(1)
    orte = _vec3([_unit3(v) for v in ((0.05, 1, 0.12), (0.62, 0.62, 0.45), (-0.10, 0.50, 0.95), (-0.72, 0.60, 0.40), (0.95, 0.10, 0.50), (0.42, 0.04, 1.0), (-0.45, 0.04, 1.0), (-1.0, 0.08, 0.35), (0.5, 0.6, -0.7), (-0.5, 0.6, -0.7))])
    def fuge(p):  # 1 in der Mitte eines Schildes, 0 auf der Fuge dazwischen
        q = (p - c) / k; q = q / (np.sqrt((q * q).sum(1, keepdims=True)) + 1e-6); d = np.sort(q @ orte.T, 1); return stufe(d[:, -1] - d[:, -2], 0.02, 0.10)
    panzer = uneven(common(ball(c, k), lambda p: -0.10 - p[:, 1]), fuge, 0.030); saum_ = near(uneven(ball((0, -0.10, 0), (0.93, 0.13, 0.78)), lambda p: 0.5 + 0.5 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * 14), 0.012), (0, -0.1, 0), radius=1.0)
    kopf = [(0.44, 0.02), (0.44, -0.30), (0.70, -0.26), (0.92, -0.10), (1.03, 0.02), (1.20, -0.02), (1.36, 0.02), (1.44, 0.10), (1.43, 0.22), (1.36, 0.34), (1.22, 0.42), (1.04, 0.43), (0.90, 0.34), (0.80, 0.18), (0.66, 0.06)]; mund = Strokes([curve([(1.45, 0.115), (1.34, 0.105), (1.22, 0.095), (1.10, 0.15)], False, 5)])
    falten = Strokes([curve([(0.60, 0.02), (0.68, -0.10), (0.66, -0.26)], False, 5), curve([(0.74, 0.12), (0.83, 0.00), (0.82, -0.17)], False, 5)]); bein = lambda a, b, d: melt(0.06, rod(a, b, d, d * 0.94), ball(np.asarray(b) + (0.03, -0.05, 0.02), (d * 1.16, d * 0.62, d * 1.10)))
    beine = [bein((0.50, -0.18, 0.42), (0.64, -0.48, 0.52), 0.185), bein((-0.52, -0.18, 0.42), (-0.68, -0.46, 0.50), 0.185), bein((0.44, -0.18, -0.36), (0.52, -0.46, -0.42), 0.165), bein((-0.40, -0.18, -0.36), (-0.44, -0.46, -0.42), 0.165)]
    zehen = union(*[ball((x, y, z), (0.052, 0.062, 0.05)) for x, y, z in ((0.60, -0.575, 0.735), (0.74, -0.575, 0.70), (0.84, -0.565, 0.60), (-0.74, -0.555, 0.71), (-0.60, -0.555, 0.715), (-0.48, -0.545, 0.66), (0.70, -0.55, -0.40), (-0.26, -0.55, -0.36))])
    schuppe = lambda p: facets(p, 0.155, 4); haut = mit(BLATT, labs=Material(["#0c4636", "#28863f", "#68c04e", "#b8e876", "#f6ffd6"]).labs, grain=lambda p: 0.25 + 0.75 * schuppe(p), grain_by=0.30, gloss=0.18)
    gesicht = engrave(engrave(move(relief(kopf, 0.20, 0.20), (0, 0, 0.22)), mund, 0.024, 0.030), falten, 0.035, 0.022); hell = lambda p: stufe(-(p[:, 1] - 0.10) - 0.9 * np.clip(1.0 - p[:, 0], 0, 1) * 0.35, -0.02, 0.04)
    return fertig("steady_blessing", "heiler", "#ffd966", ding([(panzer, mit(LICHTGOLD, glow=0.0, grain=lambda p: 0.85 * fuge(p) - 0.25, grain_by=0.42, gloss=0.4)), (saum_, mit(GOLD, metal=0.3)), (uneven(union(*beine, rod((-0.80, -0.14, 0.05), (-1.12, -0.22, 0.08), 0.09, 0.02)), schuppe, 0.030), haut), (uneven(gesicht, schuppe, 0.018), mit(haut, second=Material(["#2c5a34", "#6c9a4c", "#c0d880", "#f0f8b8", "#fffff0"]).labs, where=hell)), (zehen, Material(["#5a4a34", "#a89470", "#e6d8b0", "#fffbe6"], gloss=0.3)), (ball((1.20, 0.265, 0.385), (0.060, 0.064, 0.05)), AUGE)], 0.88, (0, 0.02), yaw=-24, pitch=14))


def new_dawn():
    """Neuer Morgen: Die Sonne geht hinter den Hügeln auf, davor steht eine Hütte heil und ganz."""
    strahl = blade([(-0.13, 0), (0, 0.46), (0.13, 0)], 0.20, 0.6); strahlen = []
    for w, g, d in ((-82, 0.80, 0.80), (-54, 1.14, 0.80), (-27, 0.86, 0.82), (0, 1.26, 0.80), (28, 0.88, 0.82), (55, 1.16, 0.80), (83, 0.78, 0.80)): a = np.radians(90 + w); strahlen.append(setzen(strahl, (np.cos(a) * d, np.sin(a) * d, 0), w, g, huelle=0.65))
    sonnengold = Material(["#d8780c", "#ffb21e", "#ffd84e", "#fff2a8", "#fffff0"], gloss=0.2, tight=8, edge=0.3, glow=0.45); oben = lambda t: common(t, lambda p: -0.30 - p[:, 1])
    fern = ball((0.50, -0.80, 0), (0.95, 0.62, 0.5)); nahe = ball((-0.34, -1.10, 0.2), (1.25, 0.72, 0.5))
    def wiese(p):  # vier gemalte Streifen den Hang hinab, ihre Ränder gezackt wie Gras
        x = p[:, 0]; zacke = np.abs((x * 9 + 1.4 * np.sin(x * 3.1)) % 1 - 0.5) * (0.055 + 0.035 * np.sin(x * 5.3 + 2)); t = -p[:, 1] - 0.24 * (x + 0.34) ** 2 + 0.030 * np.sin(x * 7 + 1) + zacke
        return 0.88 - 0.26 * stufe(t, 0.560, 0.575) - 0.26 * stufe(t, 0.80, 0.815) - 0.22 * stufe(t, 1.09, 1.105)
    pfad = lambda p: stufe(0.045 + 0.20 * np.clip(-0.56 - p[:, 1], 0, 1) - np.abs(p[:, 0] + 0.39 - 0.42 * np.clip(-0.56 - p[:, 1], 0, 1) - 0.05 * np.sin(p[:, 1] * 11)), -0.012, 0.012) * (p[:, 1] < -0.52)
    gras = Material(["#0a4a30", "#23803a", "#5cbc44", "#aee668", "#f4ffc0"], gloss=0.1, edge=0.9, dirt=0.4, glow=0.08, grain=wiese, grain_by=0.55); weg = Material(["#5a3a22", "#a87840", "#dcb06a", "#f8dc9c", "#fff6d8"]).labs
    o = _vec3((-0.42, -0.26, 0.40)); wand = cylinder(o + (0, -0.32, 0), o + (0, 0.04, 0), 0.29, 0.29, 0.03); tuer = box(o + (0.03, -0.16, 0.26), (0.085, 0.13, 0.06), 0.04)
    dach = union(uneven(drehteil([(0, -0.02), (0.37, -0.04), (0.35, 0.03), (0.20, 0.20), (0.06, 0.36), (0, 0.38)], o), lambda p: maser(1, 0.05)(p), 0.012), rod(o + (-0.02, 0.30, 0), o + (0.07, 0.50, 0), 0.022), rod(o + (0.02, 0.30, 0), o + (-0.07, 0.48, 0), 0.022))
    busch = uneven(union(ball((0.36, -0.21, 0.30), (0.13, 0.12, 0.12)), ball((0.52, -0.23, 0.26), (0.10, 0.09, 0.10)), ball((0.98, -0.32, 0.20), (0.12, 0.11, 0.11))), lambda p: facets(p, 0.10, 2), 0.035)
    return fertig("new_dawn", "heiler", "#ffe27a", ding([(union(*strahlen), LICHTGOLD), (oben(ball((0, 0, 0), (0.70, 0.70, 0.22))), sonnengold)], 0.86, (0, 0.24), yaw=0, pitch=0),
                  ding([(fern, mit(gras, labs=gras.labs - (0.07, 0, 0))), (nahe, mit(gras, second=weg, where=pfad)), (busch, mit(BLATT, labs=BLATT.labs - (0.10, 0, 0), glow=0.0)), (wand, HOLZ_DUNKEL), (dach, mit(SCHNUR, grain=maser(1, 0.06), grain_by=0.5, labs=SCHNUR.labs + (0.05, 0, 0.02))), (tuer, Material(["#1c0a08", "#2e140c", "#ffb648", "#ffe27a", "#fff8d0"], glow=0.4))], 1.10, (0.04, -0.60), yaw=0, pitch=6), mitte=(0, 0.1))


# --- Krieger ----------------------------------------------------------------------------------------------------------

WIND = ["#e0887a", "#ffe6d8", "#fffcf6"]


def storm_run():
    """Schwerer Lederstiefel im Lauf: nach vorn gekippt, Ferse in der Luft, zwei Schnallen am Schaft, nur die Kappe aus Eisen. Hinter der Ferse steigt Staub auf. Sitzt links oben, sonst verdeckt der Buchstabe der Taste die Kappe."""
    schaft = melt(0.20, rod((0.26, 0.55, 0), (0.0, -0.30, 0), 0.34, 0.27), ball((-0.06, -0.44, 0), (0.33, 0.29, 0.29)), rod((0.06, -0.46, 0), (0.66, -0.54, 0), 0.27, 0.23), ball((0.74, -0.56, 0), (0.31, 0.22, 0.29)))
    loch = near(cylinder((0.26, 0.42, 0), (0.42, 1.2, 0), 0.30, 0.34), (0.34, 0.8, 0), radius=0.6); schaft = cut(uneven(schaft, lambda p: waves(p, 0.34, 3), 0.022), box((0, -1.08, 0), (2, 0.38, 2)), loch)
    um = curve([(-0.40, -0.62), (-0.42, -0.94), (-0.10, -0.95), (-0.04, -0.82), (0.24, -0.80), (0.44, -0.84), (0.80, -0.85), (1.02, -0.76), (1.04, -0.64), (0.5, -0.64), (0, -0.62)], steps=4); sohle = plate(um, 0.58, 0.05)
    stulpe = cut(uneven(near(cylinder((0.24, 0.50, 0), (0.33, 0.80, 0), 0.41, 0.46, 0.05), (0.28, 0.65, 0), radius=0.6), lambda p: waves(p, 0.3, 5), 0.02), loch); kappe = cut(grow(schaft, 0.045), lambda p: p[:, 0] - 0.66 - 0.10 * (p[:, 1] + 0.5), lambda p: p[:, 1] + 0.70)
    orte = [(0.19, 0.32), (0.08, -0.05)]; riemen_ = [near(cut(strap(schaft, (*o, 0), (0.29, 0.96, 0), 0.13, 0.06), lambda p: 0.44 - p[:, 0]), (*o, 0), radius=0.55) for o in orte]; schnallen = [schnalle((x + 0.02, y, z), 0.090, 0.100, 0.030, -17) for (x, y), z in zip(orte, (0.36, 0.33))]
    teile = [(schaft, mit(LEDER_HELL, labs=LEDER_HELL.labs + (0.15, 0, 0.015))), (sohle, mit(HOLZ_DUNKEL, labs=HOLZ_DUNKEL.labs + (0.05, 0, 0))), (stulpe, mit(LEDER_DUNKEL, labs=LEDER_DUNKEL.labs + (0.10, 0, 0.01))), (union(*riemen_), mit(LEDER_DUNKEL, labs=LEDER_DUNKEL.labs - (0.05, 0, 0))), (kappe, mit(EISEN, grain_by=0.06, metal=0.45, labs=EISEN.labs + (0.16, 0, 0))), (union(*schnallen), GOLD)]
    wind = [[(x0 + (x1 - x0) * t, y + 0.015 * np.sin(t * 5 + y * 9), d * max(t, 0.03) ** 0.8) for t in np.linspace(0, 1, 16)] for x0, x1, y, d in ((-0.80, 0.00, 0.72, 0.066), (-0.94, -0.10, 0.48, 0.082), (-0.84, -0.20, 0.24, 0.052), (-0.95, -0.40, 0.02, 0.060))]
    return fertig("storm_run", "krieger", "#f2f2f2", streif(wind, WIND, aus=lambda x, y: 1 - stufe(x, -0.30, -0.08)), staub([(-0.60, -0.47, 0.17), (-0.38, -0.57, 0.13), (-0.77, -0.54, 0.12), (-0.52, -0.64, 0.12), (-0.21, -0.63, 0.075), (-0.87, -0.60, 0.07)], [(-0.86, -0.32, 0.05)]), ding(teile, 0.74, (-0.13, 0.19), yaw=-16, roll=-17))


def schwert():
    """Breites Schwert entlang y, Griff unten."""
    um = [(-0.19, -0.4037), (-0.21, 0.5513), (-0.18, 1.1231), (0.0, 1.5), (0.18, 1.1219), (0.21, 0.5527), (0.19, -0.4041)]; klinge = cut(grow(blade(um, 0.13, 0.55), 0.014), *[rod((0, -0.5, z), (0, 0.85, z * 1.6), 0.10, 0.03) for z in (0.14, -0.14)])  # grow: Schneide mit Stärke, sonst zackt der Rand
    stange = melt(0.05, tube(curve([(-0.60, -0.32, 0), (-0.30, -0.46, 0), (0, -0.44, 0), (0.30, -0.46, 0), (0.60, -0.32, 0)], False, 4), 0.11), box((0, -0.44, 0), (0.15, 0.14, 0.15), 0.05)); kern = rod((0, -0.5, 0), (0, -0.86, 0), 0.12)
    return [(near(klinge, (0, -0.4, 0), (0, 1.5, 0), 0.3), mit(EISEN, gloss=0.35, labs=np.vstack([EISEN.labs[:-1], oklab(rgb("#e3eaee"))]))), (union(stange, uneven(ball((0, -0.98, 0), (0.21, 0.19, 0.18)), lambda p: facets(p, 0.16, 2), 0.012)), GOLD), (union(kern, lash(kern, (0, -0.70, 0), (0.2, 1, 0), 0.075, 2, gap=0.15, strands=0, seed=2, sink=0.6)), LEDER_DUNKEL)]


def whirl():
    """Schwert dreht flach um seine Mitte: von Spitze und Griff zieht je eine Sichel los, eine hinter ihm, eine vor ihm."""
    sichel = lambda von, r=0.74, d=0.115, weit=165: bogen((0.12, 0.08), r, von, von + weit, d, 60, 0.52, 24, form=lambda t: (1 - t) ** 0.8 * stufe(t, -0.01, 0.16)); rot = ["#e0644e", "#ffb79c", "#fff4e4"]
    return fertig("whirl", "krieger", "#ff9a8a", streif([sichel(24), sichel(32, 0.52, 0.045, 120)], rot), ding(schwert(), 0.80, (0.0, 0.02), roll=-50), streif([sichel(192), sichel(205, 0.52, 0.045, 100)], rot))


def schall(mund, w, lagen):
    """Schall als gewölbte Sicheln, die von mund in Richtung w (Grad) laufen, vorn hell und hart, hinten dunkel. lagen = (Weg vom Mund, halbe Breite, Wölbung, Dicke)."""
    x, y = ebene(GR, AA); vor = np.array([np.cos(np.radians(w)), np.sin(np.radians(w))]); mund = np.array(mund); quer = np.degrees(np.arctan2(y - mund[1], x - mund[0])) - w; c, a = np.zeros((*x.shape, 3)), np.zeros(x.shape)
    def kreis(weg, h, s):  # Abstand zum Kreis, der im Abstand weg vom Horn h weit nach beiden Seiten reicht und sich s weit vorwölbt
        r = (h * h + s * s) / (2 * s); o = mund + vor * (weg + s - r); return np.sqrt((x - o[0]) ** 2 + (y - o[1]) ** 2) - r
    for weg, h, s, dick in lagen:
        vorn, hinten = kreis(weg, h, s), kreis(weg, h, s - dick); m = maske(np.maximum(vorn, -hinten), 2); t = np.clip(hinten, 0, None); t = t / (t + np.clip(-vorn, 0, None) + 1e-6)  # 0 = Rückkante, 1 = Front
        c = auflegen(c, treppe(["#8e2c16", "#d9621f", "#ffa640", "#ffdc80", "#fffcee"], np.clip(np.interp(t, [0, 0.10, 0.24, 0.38, 0.56, 0.68, 0.82, 1], [0.0, 0.08, 0.27, 0.46, 0.55, 0.84, 0.97, 1.0]) + 0.0022 * quer, 0, 1)), m); a = np.maximum(a, m)
    return klein(c, a)


def horn_call():
    """Kriegshorn mit Goldreifen: Drei Druckbögen laufen aus der Öffnung, jeder breiter und dicker als der davor, vorn hell und hart, hinten dunkel. Gleiche dünne Bögen liest man als Funkzeichen, Strahlen als Finger oder Papier."""
    linie = curve([(-1.02, 0.46, -0.10), (-0.94, 0.0, -0.06), (-0.58, -0.36, 0), (-0.10, -0.44, 0.04), (0.28, -0.22, 0.12), (0.54, 0.06, 0.24)], False, 5); t = np.linspace(0, 1, len(linie)); r = 0.10 + 0.30 * t ** 1.3
    horn = tube(linie, r); achse = _unit3(linie[-1] - linie[-3]); ende = linie[-1]; horn2 = lambda p: np.maximum(horn(p), (p - ende.astype(F)) @ achse); loch = near(rod(ende - achse * 0.40, ende + achse * 0.2, 0.16, 0.40), ende, radius=0.85)
    reif = [near(common(grow(horn, 0.05), lambda p, o=linie[i].astype(F), n=_unit3(linie[i + 1] - linie[i - 1]), b=b: np.abs((p - o) @ n) - b), linie[i], radius=0.6) for i, b in ((7, 0.06), (16, 0.08))]
    rand = ring(ende, achse, 0.385, 0.085); stueck = cylinder(linie[0] + (-0.03, 0.12, 0), linie[1], 0.17, 0.11, 0.03)
    farbe = mit(HORN, grain=lambda p: np.clip(0.55 * stufe(p[:, 0], -0.95, 0.1) + 0.45 * maser(0, 0.09)(p), 0, 1), grain_by=0.55, dirt=0.9, second=Material(["#1c0a0c", "#3a1a14", "#6a3822", "#9a6238", "#d8a468"]).labs, where=lambda p: stufe(-np.abs(loch(p)), -0.02, -0.008))
    return fertig("horn_call", "krieger", "#ffc04d", schall((0.22, -0.13), 58, ((0.12, 0.21, 0.16, 0.105), (0.33, 0.33, 0.26, 0.165), (0.58, 0.45, 0.37, 0.235))), ding([(cut(horn2, loch), farbe), (union(*reif, rand, stueck), GOLD)], 0.72, (-0.22, -0.34), yaw=8, pitch=0, roll=16))


AUGE = Material(["#0c0608", "#1c0f10", "#2c191a", "#4a2e2c", "#fff4e4"], gloss=0.6, tight=40, edge=0)


def light_legs():
    """Leichte Beine: ein Hase im hohen Sprung, lang gestreckt, die Ohren mit den dunklen Spitzen vom Wind nach hinten gelegt."""
    leib = [(1.03, 0.33), (1.02, 0.44), (0.90, 0.57), (0.71, 0.66), (0.53, 0.60), (0.38, 0.47), (0.22, 0.37), (0.00, 0.36), (-0.26, 0.41), (-0.48, 0.38), (-0.66, 0.26), (-0.76, 0.08), (-0.70, -0.12), (-0.44, -0.20), (-0.20, -0.13), (0.06, -0.12), (0.30, -0.17), (0.40, -0.24), (0.45, -0.13), (0.58, -0.13), (0.57, -0.02), (0.69, 0.02), (0.66, 0.12), (0.77, 0.18), (0.91, 0.20), (1.01, 0.25)]
    hinten = lambda d: [(x + d * 0.6, y - d) for x, y in [(-0.22, 0.02), (-0.34, 0.20), (-0.56, 0.24), (-0.76, 0.10), (-0.92, -0.10), (-1.10, -0.21), (-1.36, -0.27), (-1.50, -0.33), (-1.50, -0.42), (-1.34, -0.43), (-1.06, -0.40), (-0.86, -0.36), (-0.62, -0.30), (-0.36, -0.20)]]
    vorn = lambda d: [(x + d * 0.4, y + d) for x, y in [(0.30, 0.10), (0.50, 0.06), (0.74, -0.03), (0.98, 0.03), (1.20, 0.10), (1.33, 0.10), (1.35, 0.02), (1.24, -0.04), (1.02, -0.10), (0.76, -0.17), (0.50, -0.14), (0.32, -0.08)]]
    ohr = lambda dx, dy: [(x + dx, y + dy) for x, y in [(0.72, 0.56), (0.62, 0.72), (0.40, 0.87), (0.12, 0.96), (-0.10, 0.96), (-0.04, 0.84), (0.16, 0.71), (0.40, 0.59), (0.58, 0.53)]]; innen = [(0.62, 0.63), (0.50, 0.75), (0.32, 0.84), (0.13, 0.89), (0.22, 0.79), (0.42, 0.67)]
    blume = [(-0.66, 0.14), (-0.62, 0.30), (-0.70, 0.46), (-0.77, 0.40), (-0.85, 0.50), (-0.88, 0.39), (-1.00, 0.40), (-0.95, 0.29), (-1.03, 0.20), (-0.90, 0.17), (-0.84, 0.07)]
    zug = lambda p: 0.5 + 0.9 * (noise(p @ matrix(roll=6), 0.12, 2, (0.24, 1, 1), 3) - 0.5); spitze = lambda p: stufe(0.13 - p[:, 0] - 0.05 * np.sin(p[:, 1] * 40), -0.03, 0.03) * stufe(p[:, 1], 0.62, 0.66)
    weiss = lambda p: np.maximum(stufe(-p[:, 1] + 0.30 * p[:, 0] + 0.020 * np.sin(p[:, 0] * 34) - 0.075 - 0.7 * np.clip(p[:, 0] - 0.55, 0, 1), -0.02, 0.02) * stufe(p[:, 0], -0.40, -0.30), stufe(0.13 - np.hypot(p[:, 0] - 0.95, (p[:, 1] - 0.27) * 1.3), -0.02, 0.02))
    fell = Material(["#46241e", "#925a38", "#d09a5e", "#f2cf98", "#fff4d8"], gloss=0.03, grain=lambda p: zug(p) - 1.6 * spitze(p), grain_by=0.55, edge=0.8, dirt=0.8); bauch = Material(["#6a4a4e", "#b29690", "#e8d8c6", "#fff4e2", "#fffcf2"], gloss=0.03, grain=zug, grain_by=0.25, edge=0.6); fern = mit(fell, labs=fell.labs - (0.09, 0, 0))
    teile = [(relief(leib, 0.25, 0.24), mit(fell, second=bauch.labs, where=weiss)), (relief(hinten(0.0), 0.16, 0.14, 0.20), fell), (relief(vorn(0.0), 0.10, 0.08, 0.18), fell), (relief(ohr(0, 0), 0.075, 0.09, 0.16), fell), (relief(innen, 0.03, 0.05, 0.235), Material(["#7a3230", "#c8705e", "#f0aa94", "#ffd6c4", "#fff0e6"], edge=0.2)), (relief(hinten(0.13), 0.13, 0.14, -0.16), fern), (relief(vorn(0.17), 0.09, 0.08, -0.14), fern), (relief(ohr(-0.10, -0.15), 0.07, 0.09, -0.08), fern), (relief(blume, 0.13, 0.12, 0.05), bauch), (union(ball((0.80, 0.475, 0.235), (0.056, 0.058, 0.03)), ball((1.015, 0.385, 0.05), (0.038, 0.036, 0.10))), AUGE)]
    wind = [[(x0 + (x1 - x0) * t, y + (x0 + (x1 - x0) * t + 0.6) * 0.22, d * max(t, 0.03) ** 0.8) for t in np.linspace(0, 1, 16)] for x0, x1, y, d in ((-0.94, -0.42, 0.44, 0.050), (-0.80, -0.20, 0.64, 0.060), (-0.62, -0.18, 0.82, 0.042))]
    return fertig("light_legs", "krieger", "#f2f2f2", streif(wind, WIND, aus=lambda x, y: 1 - stufe(x, -0.34, -0.14)), staub([(-0.62, -0.66, 0.15), (-0.40, -0.74, 0.12), (-0.80, -0.72, 0.11), (-0.22, -0.78, 0.075), (-0.56, -0.80, 0.11)], [(-0.10, -0.66, 0.045)]), ding(teile, 0.90, (0.0, 0.08), yaw=0, pitch=0, roll=17))


def wide_whirl():
    """Weiter Hieb: Eine Streitaxt zieht einen riesigen Bogen quer durchs Bild, vorn breit und hell, hinten dünn."""
    x, y = ebene(GR, AA); a1 = np.sqrt((x + 0.02) ** 2 + (y + 0.08) ** 2) - 0.90; a2 = np.sqrt((x - 0.13) ** 2 + (y + 0.22) ** 2) - 0.80; w = np.degrees(np.arctan2(y + 0.08, x + 0.02)); weit = (w + 360 - 40) % 360  # 0 = an der Axt, nach links herum
    f = np.maximum(np.maximum(a1, -a2), (weit - 178) / 200); t = np.clip(a2 / (a2 - a1 + 1e-6), 0, 1); hieb = klein(treppe(["#8e2420", "#d9503e", "#ff8f74", "#ffd2bc", "#fffaf0"], np.clip(np.interp(t, [0, 0.16, 0.34, 0.55, 0.72, 0.90, 1], [0.05, 0.20, 0.42, 0.58, 0.86, 1, 0.9]) - 0.0016 * weit, 0, 1)), maske(f, 2) * stufe(weit, 176, 120))
    axt = [((lambda p, t=t: t(p * _vec3((-1, 1, 1)))), mit(w_, grain=(lambda p, g=w_.grain: g(p * _vec3((-1, 1, 1)))), where=None if w_.where is None else (lambda p, g=w_.where: g(p * _vec3((-1, 1, 1)))))) for t, w_ in werkzeug.iron_axe()[0]]
    duenn = [bogen((-0.02, -0.08), r_, 200, a, d, 40, form=lambda t: t ** 0.8 * stufe(1 - t, -0.01, 0.10)) for r_, a, d in ((0.66, 96, 0.030), (0.54, 84, 0.022))]
    return fertig("wide_whirl", "krieger", "#ff9a8a", hieb, streif(duenn, ["#e0644e", "#ffb79c", "#fff4e4"]), ding(axt, 0.80, (0.13, -0.05), yaw=10, pitch=4, roll=-44))


def far_call():
    """Weiter Ruf: Ein Wolf heult mit erhobenem Kopf, aus seinem Maul laufen dieselben Schallbögen wie aus dem Horn."""
    v, q, o = np.array([0.574, 0.819]), np.array([0.819, -0.574]), np.array([-0.04, 0.26]); an = lambda *p: [tuple(o + v * a + q * b) for a, b in p]  # a = entlang der Schnauze, b = zur Kehle hin
    kopf = an((-0.34, -0.02), (-0.28, -0.20), (-0.10, -0.31), (0.10, -0.30), (0.24, -0.205), (0.44, -0.175), (0.68, -0.155), (0.81, -0.125), (0.865, -0.05), (0.84, 0.035), (0.62, 0.075), (0.40, 0.10), (0.20, 0.15), (0.16, 0.27), (0.02, 0.23), (-0.02, 0.40), (-0.14, 0.27), (-0.26, 0.38), (-0.30, 0.18))
    kiefer = an((0.10, 0.12), (0.40, 0.185), (0.62, 0.21), (0.72, 0.215), (0.75, 0.27), (0.68, 0.325), (0.46, 0.335), (0.26, 0.36), (0.06, 0.34)); ohr = an((-0.08, -0.30), (-0.22, -0.46), (-0.48, -0.60), (-0.60, -0.60), (-0.50, -0.38), (-0.34, -0.16)); rachen = an((0.12, 0.08), (0.44, 0.06), (0.68, 0.06), (0.66, 0.24), (0.40, 0.24), (0.12, 0.22))
    hals = [(0.22, 0.26), (0.30, 0.04), (0.27, -0.14), (0.42, -0.30), (0.31, -0.36), (0.35, -0.54), (0.48, -0.76), (0.31, -0.76), (0.24, -0.98), (0.06, -0.88), (-0.08, -1.06), (-0.22, -0.90), (-0.44, -1.03), (-0.54, -0.86), (-0.84, -0.88), (-0.72, -0.60), (-0.94, -0.44), (-0.71, -0.26), (-0.82, -0.02), (-0.55, 0.03), (-0.45, 0.25), (-0.20, 0.42)]
    brust = [(0.22, 0.12), (0.25, -0.12), (0.33, -0.28), (0.22, -0.31), (0.25, -0.52), (0.11, -0.46), (0.05, -0.72), (-0.07, -0.50), (-0.22, -0.64), (-0.20, -0.38), (-0.36, -0.38), (-0.22, -0.10), (-0.08, 0.12)]
    grau = Material(["#23273a", "#474f66", "#7d879c", "#b4bcc8", "#ecebe8"], gloss=0.05, tight=10, grain=lambda p: 0.5 + 0.9 * (noise(p @ matrix(roll=-28), 0.11, 2, (1, 0.22, 1), 3) - 0.5), grain_by=0.45, edge=0.8, dirt=0.8); hell = mit(grau, labs=Material(["#5a4e54", "#a2989a", "#dcd6cc", "#f8f1e4", "#fffcf4"]).labs, grain_by=0.25)
    auge = Strokes([curve(an((0.03, -0.12), (0.12, -0.085), (0.22, -0.115)), False, 4)]); lid = lambda p: stufe(0.030 - auge(p[:, 0], p[:, 1]), -0.006, 0.006) * (p[:, 2] > 0); quer = lambda p: (p[:, 0] - o[0]) * q[0] + (p[:, 1] - o[1]) * q[1]
    gesicht = mit(grau, labs=grau.labs + (0.05, 0, 0), second=hell.labs, where=lambda p: stufe(quer(p) + 0.025 * np.sin(p[:, 1] * 20), -0.05, 0.02), grain=lambda p: 0.5 - 2.0 * lid(p), grain_by=1.0); nase = an((0.83, -0.085))[0]
    return fertig("far_call", "krieger", "#ffc04d", schall((0.26, 0.40), 36, ((0.16, 0.20, 0.15, 0.10), (0.36, 0.31, 0.24, 0.155))),
                  ding([(relief(hals, 0.22, 0.16), grau), (relief(brust, 0.10, 0.12, 0.17), hell), (engrave(relief(kopf, 0.24, 0.20, 0.20), auge, 0.040, 0.035), gesicht), (relief(kiefer, 0.13, 0.10, 0.10), hell), (relief(ohr, 0.09, 0.10, 0.28), grau), (relief(rachen, 0.05, 0.06, 0.08), Material(["#3a0a10", "#8a1c22", "#c8443e", "#f08a78", "#ffd8c8"], edge=0.2)), (ball((*nase, 0.24), (0.080, 0.075, 0.14)), AUGE)], 0.86, (-0.16, 0.0), yaw=0, pitch=0))


# --- Baumeister -------------------------------------------------------------------------------------------------------

def hammer():
    """Der schwere Schmiedehammer der Baumeister-Bilder, entlang y, Kopf oben."""
    kopf = uneven(melt(0.04, box((0.05, 0.62, 0), (0.40, 0.29, 0.28), 0.04), box((0.54, 0.62, 0), (0.18, 0.37, 0.36), 0.05), planes([(-1, 0, 0), (1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1), (-1, 1.2, 0), (-1, -1.2, 0)], [0.38, 0.3, 0.29, 0.29, 0.25, 0.25, 0.30, 0.30], (-0.40, 0.62, 0), 0.04)), lambda p: facets(p, 0.30, 3), 0.0025)
    stiel, holz = griff(-0.95, 1.02, 0.18, HOLZ_HELL, seed=4); kern = rod((0, -1, 0), (0, 0.4, 0), 0.15)
    return [(kopf, mit(EISEN, grain_by=0.06, metal=0.42, labs=EISEN.labs + (0.05, 0, 0))), (stiel, holz), (lash(kern, (0, 0.18, 0), (0.05, 1, 0), 0.075, 2, strands=12, seed=2), LEDER_DUNKEL)]


def work_rush():
    """Schwerer Schmiedehammer mitten im Schwung: Drei Striche folgen dem Bogen des Schlags um das Griffende und laufen weich in den Kopf."""
    o = np.array([-0.72, -0.76]); zuege = [bogen(o, r, a, 58, d, form=lambda t: t ** 0.8) for r, a, d in ((1.60, 91, 0.078), (1.36, 95, 0.070), (1.13, 98, 0.058))]
    schwung = bogen(o, 1.38, 104, 50, 0.32, form=lambda t: t ** 0.7); aus = lambda x, y: 1 - stufe(np.degrees(np.arctan2(y - o[1], x - o[0])), 66, 56)
    return fertig("work_rush", "baumeister", "#ffd24d", streif([schwung], ["#a8660c", "#cc8a1c"]), streif(zuege, ["#f0a030", "#ffe28a", "#fffdee"]), ding(hammer(), 0.88, (0.05, -0.02), roll=-50))


def pulverfass():
    """Das Fass der Baumeister-Bilder ohne Lunte, stehend, 1,5 hoch: Dauben, eiserne Reifen, rotes Band."""
    um = curve([(0.50, -0.70), (0.585, -0.40), (0.63, 0), (0.585, 0.40), (0.50, 0.70)], False, 6); fass = drehteil([(0, -0.74), (0.46, -0.74), *um, (0.47, 0.735), (0.44, 0.73), (0.415, 0.70), (0.41, 0.62), (0, 0.62)])
    def fugen(p):  # nur Farbe, keine Rille: gerechnete Rillen warfen Schatten auf sich selbst und wurden zu Punktlinien
        r = np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2); w = (np.arctan2(p[:, 2], p[:, 0]) / (2 * np.pi) * 12 + 0.32) % 1; k = np.abs(w - 0.5) * 2; breit = (1 - k) * r * np.pi / 12
        return np.clip(maser(1, 0.07)(p) * 0.45 + 0.42 + 0.35 * stufe(breit, 0.045, 0.02) * (w > 0.5) - 1.5 * stufe(breit, 0.030, 0.010) + 0.30, -1.2, 1.2)
    holz = mit(HOLZ_GESCHNITZT, grain=fugen, grain_by=0.42); reifen = union(*[strap(fass, (0, h, 0), (0.02 * s, 1, 0), b, 0.05) for h, b, s in ((-0.52, 0.13, 1), (0.50, 0.14, -1))]); rot = strap(fass, (0, -0.02, 0), (0, 1, 0), 0.46, 0.028)
    return [(fass, holz), (reifen, STAHL_DUNKEL), (rot, Material(["#3a0a10", "#96201e", "#e04a30", "#fb9a68", "#ffe0c0"], gloss=0.15, tight=10, grain=maser(1, 0.05), grain_by=0.2))]


def zuendfunke(o, gross=1.0):
    """Der Stern aus Glut am Ende einer Lunte, neun ungleich lange Zacken."""
    x, y = ebene(GR, AA); o = np.array(o); zack = []
    for i in range(9):
        w = i * 0.698 + 0.25 * np.sin(i * 2.1); l = (0.38, 0.22, 0.33, 0.19)[i % 4] * gross; zack.append([(*o, 0.10 * gross), (*(o + np.array([np.cos(w), np.sin(w)]) * l), 0.004)])
    e = zungen(zack, x, y, 0.05); return glut([e, e + 0.035, e + 0.075], FEUER[1:])


def blast_charge():
    """Bauchiges Pulverfass mit eisernen Reifen, die Lunte brennt."""
    lunte = near(rope(curve([(0.05, 0.56, 0.05), (0.02, 0.86, 0.05), (0.22, 1.08, 0.08), (0.48, 1.06, 0.10)], False, 5), 0.065, 5), (0.22, 0.85, 0.05), radius=0.6)
    return fertig("blast_charge", "baumeister", "#ff9f40", ding([*pulverfass(), (lunte, SCHNUR)], 0.84, (-0.10, -0.08), yaw=-14, pitch=20), zuendfunke((0.42, 0.62)))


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


def second_shift():
    """Zweite Schicht: Der Hammer lehnt an einer brennenden Laterne, es wird bei Licht weitergearbeitet."""
    from ausruestung import lantern  # erst hier: ausruestung.py holt sich selbst den Pfeil und das Feuer von hier
    x, y = ebene(GR, AA); weg = np.sqrt((x + 0.22) ** 2 + ((y + 0.16) / 1.06) ** 2); schein_ = klein(treppe(["#7a3a08", "#c8741a", "#ffb648", "#ffe08a"], np.clip(1.10 - weg / 0.86, 0, 1)), 0.62 * stufe(weg, 0.90, 0.30))
    return fertig("second_shift", "baumeister", "#ffb648", (*schein_, 0), ding([*[(t, w if i == 2 else mit(w, labs=w.labs + (0.05, 0, 0))) for i, (t, w) in enumerate(lantern()[0])], *versetzen(hammer(), (0.98, -0.22, 0.10), 20, 0.86, 1.25)], 0.92, (0.02, 0.0), yaw=-16, pitch=8))


def foreman():
    """Vorbild: Ein großer goldener Hammer geht voran, zwei kleinere folgen ihm im selben Schwung."""
    teile = []
    for x0, y0, z, g in ((-0.58, 0.20, -0.30, 0.82), (0.52, -0.66, -0.30, 0.82)): teile += versetzen(hammer(), (x0, y0, z), -50, g, 1.25)
    vorn = hammer(); vorn[0] = (vorn[0][0], mit(GOLD, gloss=0.55)); teile += versetzen(vorn, (0.12, 0.12, 0.20), -50, 1.10, 1.25)
    return fertig("foreman", "baumeister", "#ffe28a", ding(teile, 0.92, yaw=0, pitch=0))


def big_charge():
    """Große Ladung: drei Fässer mit einem Seil zusammengebunden, eine Lunte, ein großer Zündfunke."""
    teile = []
    for ort in ((-0.62, 0.10, -0.46), (0.62, 0.10, -0.46), (0.0, 0.0, 0.52)): teile += [((lambda p, t=t, o=_vec3(ort): t(p - o)), mit(w, grain=None if w.grain is None else (lambda p, g=w.grain, o=_vec3(ort): g(p - o)))) for t, w in pulverfass()]
    alle_ = union(*[cylinder(_vec3(o) + (0, -0.8, 0), _vec3(o) + (0, 0.8, 0), 0.63) for o in ((-0.62, 0, -0.46), (0.62, 0, -0.46), (0.0, 0, 0.52))])
    lunte = near(rope(curve([(0.0, 0.60, 0.50), (0.0, 1.02, 0.40), (0.10, 1.30, 0.30), (0.34, 1.42, 0.26)], False, 5), 0.075, 5), (0.15, 1.0, 0.4), radius=0.7)
    return fertig("big_charge", "baumeister", "#ff9f40", ding([*teile, (lunte, SCHNUR)], 0.86, (0.0, -0.08), yaw=0, pitch=22), zuendfunke((0.23, 0.66), 1.10))


def overtime():
    """Überstunden: eine Sonnenuhr aus hellem Stein, der goldene Zeiger wirft schon einen langen Schatten."""
    kerben = Strokes([[(np.cos(a) * i, np.sin(a) * i), (np.cos(a) * 0.86, np.sin(a) * 0.86)] for k in range(12) for a in [np.radians(k * 30)] for i in [0.62 if k % 3 == 0 else 0.72]])
    scheibe = move(engrave(uneven(cylinder((0, 0, -0.17), (0, 0, 0.05), 1.04, 1.0, 0.06), lambda p: facets(p, 0.30, 3), 0.010), kerben, 0.055, 0.05), (0, 0, -0.05)); stufe_ = uneven(cylinder((0, 0, -0.44), (0, 0, -0.22), 0.74, 0.70, 0.05), lambda p: facets(p, 0.30, 5), 0.012)
    schatten = Outline([(-0.30, 0.04), (0.34, 0.03), (0.60, -0.42), (0.47, -0.66), (0.30, -0.38), (-0.30, -0.04)]); auf = lambda p: p[:, 2] > -0.05
    dunkel = lambda p: np.maximum(stufe(0.045 - kerben(p[:, 0], p[:, 1]), -0.008, 0.012), stufe(-schatten(p[:, 0], p[:, 1]), -0.012, 0.012)) * auf(p); stein = mit(KREIDE, labs=Material(["#4a3a34", "#94836e", "#d6c6a4", "#f6e9c8", "#fff9e6"]).labs, second=Material(["#1e1a30", "#3a2f4a", "#5c4a5c", "#8a7272", "#c0a898"]).labs, where=dunkel)
    zeiger = turn(plate([(-0.46, -0.02), (0.34, -0.02), (0.36, 0.10), (0.33, 0.78), (0.24, 0.80), (-0.46, 0.10)], 0.11, 0.03), pitch=90); loch = near(cylinder((0.14, -0.3, 0.26), (0.14, 0.3, 0.26), 0.115, 0.115), (0.14, 0, 0.26), radius=0.4)
    return fertig("overtime", "baumeister", "#ffd24d", ding([(union(scheibe, stufe_), stein), (union(near(cut(zeiger, loch), (0, 0, 0.35), radius=0.8), ring((0, 0, 0.0), (0, 0, 1), 0.97, 0.045)), mit(GOLD, glow=0.22, labs=GOLD.labs + (0.05, 0, 0)))], 0.92, yaw=0, pitch=-52))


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
    """Vermummter Schütze springt zur Seite weg: ganze Figur, stark geneigt, ein Bein noch gestreckt, eins angezogen. Der Umhang steht waagerecht nach hinten und ist das Hellste, die Kleidung bleibt dunkel, am Absprung Staub. Zwischen Kapuze und Halstuch schaut Haut heraus, ein leeres Gesicht liest man klein als Loch."""
    orange = Material(["#4a1408", "#a83c10", "#ee7a26", "#ffb866", "#fff0d2"], gloss=0.05, grain=flecken(0.3, 0.04), grain_by=0.08, edge=0.8); hose = mit(LEINEN, labs=Material(["#17150d", "#3a3620", "#686138", "#9c9159", "#d8cf9c"]).labs); g = lambda *p: _vec3(p)
    H, N, K = g(0.02, -0.10, 0), g(0.40, 0.26, 0.02), g(0.63, 0.53, 0.04)  # Hüfte, Nacken, Kopf
    glied = lambda punkte, dicken: melt(0.05, *[rod(a, b, p, q) for a, b, p, q in zip(punkte[:-1], punkte[1:], dicken[:-1], dicken[1:])])
    bein1, bein2 = [g(-0.08, -0.14, -0.06), g(-0.44, -0.36, -0.08), g(-0.78, -0.62, -0.10)], [g(0.10, -0.18, 0.10), g(0.50, -0.20, 0.18), g(0.26, -0.50, 0.14)]
    beine = union(glied(bein1, [0.17, 0.14, 0.105]), glied(bein2, [0.17, 0.145, 0.105]))
    stiefel = union(melt(0.05, rod((-0.60, -0.48, -0.09), (-0.80, -0.63, -0.10), 0.135, 0.125), rod((-0.80, -0.65, -0.10), (-0.98, -0.82, -0.08), 0.115, 0.085)), melt(0.05, rod((0.36, -0.38, 0.15), (0.24, -0.54, 0.14), 0.135, 0.125), rod((0.24, -0.58, 0.14), (0.44, -0.74, 0.16), 0.115, 0.09)))
    rumpf = melt(0.08, rod(H, N - (0.04, 0.05, 0), 0.20, 0.235), ball(N - (0.08, 0.12, 0), (0.27, 0.22, 0.20))); guertel = near(strap(rumpf, (0.09, -0.03, 0), (0.72, 0.68, 0), 0.10, 0.04), (0.09, -0.03, 0), radius=0.42)
    arme = union(glied([g(0.50, 0.14, 0.16), g(0.78, -0.02, 0.24), g(1.02, 0.14, 0.26)], [0.115, 0.095, 0.08]), glied([g(0.22, 0.26, 0.14), g(-0.02, 0.10, 0.22), g(-0.28, 0.12, 0.20)], [0.11, 0.09, 0.08])); haende = union(ball((1.07, 0.18, 0.26), 0.105), ball((-0.34, 0.13, 0.20), 0.10))
    haube = uneven(melt(0.08, ball(K, (0.30, 0.31, 0.29)), rod(K + (-0.10, 0.16, -0.05), K + (-0.42, 0.24, -0.12), 0.17, 0.03)), lambda p: 0.5 + 0.5 * np.sin(p[:, 1] * 9 - p[:, 0] * 7), 0.012); gesicht = K + (0.05, -0.02, 0.27); hohl = ball(gesicht, (0.205, 0.215, 0.26))
    M = K + (0.04, -0.02, 0.055); kopf = ball(M, (0.20, 0.215, 0.20)); maske_ = common(ball(M - (0, 0.005, 0), (0.205, 0.22, 0.22)), lambda p: p[:, 1] - M[1] + 0.015 - 0.10 * (p[:, 0] - M[0])); vorn = lambda x, y: M + (x, y, 0.205 * np.sqrt(1 - (x / 0.20) ** 2 - (y / 0.215) ** 2))
    augen = union(*[ball(vorn(u, 0.062 + 0.1 * u), (0.025, 0.036, 0.022)) for u in (-0.050, 0.088)], *[rod(vorn(u - 0.036 * k, 0.130 + 0.1 * u), vorn(u + 0.036 * k, 0.112 + 0.1 * u), 0.012) for u, k in ((-0.054, 1), (0.090, -1))])
    kragen = near(tube([(*(N + (np.cos(w) * 0.23, np.sin(w) * 0.10 + 0.03 + np.cos(w) * -0.08, np.sin(w) * -0.20 + 0.02)),) for w in np.linspace(0, 2 * np.pi, 19)], 0.070), N, radius=0.45)
    tuch = curve([(0.46, 0.44), (0.16, 0.62), (-0.22, 0.62), (-0.62, 0.74), (-1.10, 0.70), (-0.92, 0.54), (-1.16, 0.38), (-0.88, 0.28), (-1.02, 0.08), (-0.56, 0.10), (-0.16, 0.02), (0.16, 0.06), (0.40, 0.16)], steps=5); falten = lambda p: 0.5 + 0.5 * np.sin((p[:, 1] - 0.10 * np.sin(p[:, 0] * 3.0) + 0.10 * p[:, 0]) * 19)
    welle = lambda p, t=plate(tuch, 0.16, 0.06): t(p - np.stack([0 * p[:, 0], 0 * p[:, 0], -0.22 + 0.08 * np.sin(p[:, 0] * 4.0)], 1)) * 0.75; umhang = near(uneven(welle, falten, 0.032), (-0.8, 0.38, -0.2), (0.3, 0.35, -0.2), 0.64)
    figur = [(near(beine, (0, -0.45, 0), radius=0.95), hose), (near(rumpf, (0.2, 0.05, 0), radius=0.62), LEDER_DUNKEL), (near(arme, (0.35, 0.2, 0), radius=0.90), hose), (near(union(stiefel, haende), (0.0, -0.4, 0), radius=1.4), LEDER_HELL), (near(union(cut(haube, hohl), kragen), K, radius=0.66), orange), (kopf, Material(["#5a2a1e", "#b06c4c", "#eaaf84", "#fcd9b6", "#fff2e0"], gloss=0.1, edge=0.3, glow=0.3)), (maske_, Material(["#10141d", "#232c39", "#3d4a59", "#667584", "#a8b6bf"], gloss=0.05)), (augen, Material(["#0c0608", "#1c0f10", "#2c191a", "#4a2e2c", "#fff4e4"], gloss=0.6, tight=40, edge=0)), (guertel, GOLD)]
    hinten = [teil for a, b, w in ((0.00, 0.96, 160), (0.20, 1.02, 171)) for teil in versetzen(pfeil(1.1, 0.85, 0.24), (a + np.sin(np.radians(w)) * 0.55, b + np.cos(np.radians(w)) * 0.55, -0.42), -w, 1.0, 0.75)]  # Köcher: zwei Pfeile schauen über die Schulter
    return fertig("dodge", "schuetze", "#c8f0ff", staub([(-0.60, -0.68, 0.155), (-0.79, -0.71, 0.105), (-0.42, -0.72, 0.115), (-0.54, -0.77, 0.11), (-0.27, -0.75, 0.07)], [(-0.14, -0.62, 0.045)]), ding([*figur, *hinten, (umhang, orange)], 0.84, (0.02, 0.10), yaw=-6, pitch=4))


def wind_runner():
    """Windläufer: eine Schwalbe im schnellen Bogen, die Flügel wie Sicheln, der Schwanz tief gegabelt."""
    leib = [(-0.34, -0.36), (-0.22, -0.40), (0.10, -0.24), (0.40, 0.06), (0.60, 0.30), (0.78, 0.40), (0.62, 0.46), (0.46, 0.50), (0.32, 0.46), (0.16, 0.30), (-0.14, -0.04), (-0.32, -0.26)]
    fluegel1 = curve([(0.10, 0.34), (0.30, 0.22), (0.30, 0.02), (0.06, 0.10), (-0.26, 0.30), (-0.62, 0.66), (-0.90, 1.06), (-0.50, 0.92), (-0.14, 0.66)], steps=5); fluegel2 = curve([(0.10, 0.02), (0.34, 0.12), (0.46, -0.06), (0.52, -0.40), (0.48, -0.80), (0.34, -1.14), (0.26, -0.74), (0.14, -0.38)], steps=5)
    schwanz = [(-0.20, -0.20), (-0.44, -0.40), (-0.98, -0.58), (-1.30, -0.62), (-0.86, -0.72), (-0.52, -0.62), (-0.66, -0.84), (-0.92, -1.14), (-0.52, -0.92), (-0.30, -0.62), (-0.10, -0.32)]
    blau = Material(["#1a2350", "#2f4a8e", "#5b86cc", "#a8cdf0", "#f4fbff"], gloss=0.35, tight=14, edge=0.9, grain=lambda p: 0.5 + 0.5 * np.sin((p[:, 0] * 0.6 - p[:, 1]) * 24) * 1.0, grain_by=0.10); q = lambda p: p[:, 0] * 0.72 - p[:, 1] * 0.70
    bauch = mit(blau, second=Material(["#7a6a6c", "#c8b8ac", "#f4eadc", "#fffaf0", "#fffefa"]).labs, where=lambda p: stufe(q(p), 0.10, 0.14)); kehle = relief([(0.40, 0.14), (0.56, 0.28), (0.70, 0.37), (0.60, 0.40), (0.46, 0.34), (0.36, 0.24)], 0.05, 0.05, 0.20)
    wind = [[(x0 + (x1 - x0) * t, y0 + (x0 + (x1 - x0) * t - x0) * 0.52 - 0.10 * np.sin(np.pi * t), d * max(t, 0.03) ** 0.8) for t in np.linspace(0, 1, 20)] for x0, x1, y0, d in ((-0.92, -0.42, 0.02, 0.045), (-0.96, -0.30, -0.20, 0.055))]
    return fertig("wind_runner", "schuetze", "#c8f0ff", streif(wind, ["#4f9ab4", "#a9dcec", "#f4fdff"]), ding([(relief(fluegel1, 0.10, 0.12, 0.10), blau), (relief(fluegel2, 0.09, 0.12, -0.14), blau), (relief(schwanz, 0.07, 0.08, -0.04), blau), (relief(leib, 0.24, 0.17, 0.06), bauch), (kehle, Material(["#5a140c", "#a83614", "#ee6c2c", "#ffae70", "#ffe6cc"], edge=0.3)), (rod((0.74, 0.41, 0.08), (0.90, 0.44, 0.08), 0.040, 0.006), HORN), (ball((0.60, 0.43, 0.22), 0.036), AUGE)], 0.92, (0.02, 0.02), yaw=0, pitch=0))


def dense_fan():
    """Dichter Fächer: Von einem einzigen Bogen gehen sieben Pfeile zugleich ab, wie ein aufgeschlagenes Rad."""
    lang, kurz = pfeil(1.75, 1.20, 0.16), pfeil(1.45, 1.20, 0.16); teile = []
    for i, w in enumerate((-57, -38, -19, 0, 19, 38, 57)):
        a = np.radians(90 - w); d = (1.18, 1.52)[i % 2] + 0.10 * np.cos(np.radians(w)) ** 2; teile += versetzen((kurz, lang)[i % 2], (np.cos(a) * d, np.sin(a) * d - 0.30, (0.18, -0.10)[i % 2]), -w, 1.0, 1.15)
    linie = curve([(-1.34, -0.22, 0.34), (-1.18, -0.02, 0.34), (-0.74, 0.06, 0.34), (-0.26, -0.04, 0.34), (0, -0.07, 0.34), (0.26, -0.04, 0.34), (0.74, 0.06, 0.34), (1.18, -0.02, 0.34), (1.34, -0.22, 0.34)], False, 5); t = np.linspace(-1, 1, len(linie)); holz = tube(linie, 0.060 + 0.075 * (1 - np.abs(t)) ** 0.6)
    griff_ = near(uneven(rod((-0.24, -0.065, 0.34), (0.24, -0.065, 0.34), 0.155), lambda q: 0.5 + 0.5 * np.sin(q[:, 0] * 38), 0.022), (0, -0.07, 0.34), radius=0.5); sehne = tube([(-1.33, -0.22, 0.34), (0, -0.52, 0.34), (1.33, -0.22, 0.34)], 0.028)
    return fertig("dense_fan", "schuetze", "#e8d8a8", ding([*teile, (holz, HOLZ_DUNKEL), (griff_, mit(LEDER_HELL, gloss=0.2)), (sehne, mit(SCHNUR, labs=SCHNUR.labs + (0.08, 0, 0)))], 0.94, (0, 0), yaw=0, pitch=0))


def cloudburst():
    """Wolkenbruch: Aus einer dunklen Gewitterwolke stürzen schräg die Pfeile, dazwischen helle Striche wie Regen."""
    wolke = melt(0.07, *[ball((a, b, c), (d, d * 0.86, d * 0.9)) for a, b, c, d in ((-0.74, 0.60, 0.0, 0.29), (-0.32, 0.80, 0.0, 0.38), (0.20, 0.88, -0.05, 0.40), (0.66, 0.68, 0.0, 0.31), (0.02, 0.62, 0.16, 0.34), (-1.02, 0.52, 0.0, 0.17), (1.00, 0.55, 0.0, 0.19), (0.42, 0.58, 0.16, 0.27), (-0.46, 0.57, 0.16, 0.27))])
    grau = Material(["#23233f", "#3d4066", "#666c94", "#a9b2cc", "#f2f2f4"], gloss=0.03, edge=0.2, dirt=0.9, grain=lambda p: 0.5 + 0.9 * stufe(p[:, 1], 0.42, 0.98) - 0.45, grain_by=0.55); w = 160; d = np.array([-np.sin(np.radians(w)), np.cos(np.radians(w))]); teile, regen = [], []
    for a, b, z, l, g in ((-0.70, -0.30, 0.0, 1.15, 0.86), (-0.18, -0.52, 0.10, 1.35, 0.98), (0.34, -0.22, 0.0, 1.15, 0.86), (0.76, -0.56, 0.08, 1.25, 0.94)): teile += versetzen(pfeil(l, 1.02, 0.20), (a, b, z), w, g, g * 0.95)
    for a, b, l, dick in ((-0.40, 0.02, 0.26, 0.022), (0.08, 0.10, 0.30, 0.026), (0.56, 0.02, 0.24, 0.022), (-0.06, -0.72, 0.16, 0.018), (0.36, -0.62, 0.22, 0.022), (-0.66, -0.74, 0.14, 0.018)): regen.append([(a - d[0] * l / 2, b - d[1] * l / 2, dick * 0.3), (a + d[0] * l / 2, b + d[1] * l / 2, dick)])
    return fertig("cloudburst", "schuetze", "#c9b0ff", (*streif(regen, ["#4f9ab4", "#9fd8ea", "#e8fbff"]), 0.012), ding([*teile, (move(wolke, (0, 0.06, 0.34)), grau)], 0.92, yaw=0, pitch=0))


# --- Verbesserungen, die einen Gegenstand oder die Energie betreffen: sein Bild auf dem Feld der Klasse, dazu ein Zeichen, was sich ändert ---------

def aus(name, fuelle=0.84, mitte=(0, 0), hell=1.0):
    """Ein fertiges Bild aus assets/ als Schicht: Sein Motiv füllt fuelle des Felds und sitzt um mitte (-1..1). hell: für dunkles Eisen auf dunklem Feld."""
    q = Image.open(os.path.join(ZIEL, name + ".png")).convert("RGBA"); q = q.crop(q.getchannel("A").point(lambda a: 255 * (a > 60)).getbbox()); k = fuelle * GR / max(q.size); q = q.resize([max(1, round(s * k)) for s in q.size], Image.LANCZOS)
    t = Image.new("RGBA", (GR, GR)); t.paste(q, (round(GR / 2 * (1 + mitte[0]) - q.width / 2), round(GR / 2 * (1 - mitte[1]) - q.height / 2))); a = np.asarray(t, float) / 255; return np.clip(to_linear(a[..., :3]) * hell, 0, 1), a[..., 3]


def glanz(*orte, farben=("#ffc84a", "#fff0b0", "#ffffff")):
    """Glanzlichter mit vier Spitzen: (x, y, Größe)."""
    return streif([l for x, y, g in orte for l in ([(x - g, y, 0.003), (x, y, g * 0.20), (x + g, y, 0.003)], [(x, y - g * 1.3, 0.003), (x, y, g * 0.20), (x, y + g * 1.3, 0.003)])], list(farben))


def mehr(ort, gross=0.30):
    """Ein kleines goldenes Plus."""
    return ding([(union(box((0, 0, 0), (1.0, 0.34, 0.30), 0.10), box((0, 0, 0), (0.34, 1.0, 0.30), 0.10)), LICHTGOLD)], gross, ort, yaw=-14, pitch=10)


def hot_ovens(): return fertig("hot_ovens", "magier", "#ff8a2b", aus("icons/buildings/smelter", 0.88, (-0.02, -0.04), 1.5), funken([(0.42, 0.80, 0.040), (0.66, 0.52, 0.030), (0.18, 0.88, 0.026)], 262))


def wide_mind():
    """Eine Kristallkugel, in der der Blitz steht: mehr Platz für Energie."""
    glas = Material(["#1a0f52", "#3a2a9c", "#6a5ad8", "#a9a4f6", "#f2f0ff"], gloss=0.9, tight=40, edge=1.0, dirt=0.2, glow=0.10); fuss = turn(lathe([(0.0, 0.10), (0.44, 0.10), (0.52, 0.02), (0.60, -0.16), (0.66, -0.26), (0.0, -0.26)])); g = np.linspace(-0.5, 0.5, 24)
    licht = [(np.cos(a) * 0.60, np.sin(a) * 0.60 + 0.12, 0.045 * np.cos(np.pi * t)) for t, a in zip(g, np.radians(np.linspace(108, 162, 24)))]
    return fertig("wide_mind", "magier", "#8fb4ff", ding([(move(ball((0, 0, 0), 0.84), (0, 0.14, 0)), glas), (move(fuss, (0, -0.74, 0)), GOLD)], 0.92, (0, 0), yaw=-10, pitch=8), ding(oberflaeche.blitz(), 0.58, (0, 0.14), yaw=-10, pitch=8), streif([licht], ["#a9a4f6", "#e8e6ff", "#ffffff"]))


def inner_calm():
    """Der Blitz ruht zwischen zwei Blättern."""
    b = laub(0.62); return fertig("inner_calm", "heiler", "#9fd8ff", ding(oberflaeche.blitz(), 0.72, (0, 0.16), yaw=-10, pitch=8), ding([(union(setzen(b, (-0.02, 0, 0), 62, 1.0, -14, -8), setzen(b, (0.02, 0, 0.04), -60, 0.96, 14, -8)), BLATT)], 0.82, (0, -0.60), yaw=-6, pitch=6))


def tough_heart(): return fertig("tough_heart", "heiler", "#ff9a8a", ding(oberflaeche.herz(), 0.80, (-0.06, 0.04), yaw=-10, pitch=8), mehr((0.60, -0.58)))


def strong_arms():
    """Die Axt schlägt ein: kurze Striche springen von der Schneide weg."""
    o = np.array((-0.02, 0.26)); schlag = [[(*(o + r0 * np.array((np.cos(a), np.sin(a)))), 0.004), (*(o + (r0 + l) * np.array((np.cos(a), np.sin(a)))), 0.045)] for a, r0, l in ((np.radians(w), 0.50, l) for w, l in ((112, 0.17), (137, 0.24), (162, 0.27), (187, 0.24), (212, 0.17)))]
    return fertig("strong_arms", "krieger", "#ffb08a", aus("items/stone_axe", 0.80, (0.12, -0.08), 1.3), streif(schlag, ["#e88a4a", "#ffd9a0", "#fffbe8"]))


def rock(): return fertig("rock", "krieger", "#ffb8a0", aus("items/iron_armor", 0.86, (0, 0), 1.45))


def quick_blade():
    """Die Klinge ist schon weiter: Zwei Sicheln zeigen, woher sie kam."""
    m = (-0.62, -0.66); spur = [bogen(m, r, von, bis, d, form=lambda t: (1 - t) ** 0.8 * stufe(t, -0.01, 0.12)) for r, von, bis, d in ((1.42, 56, 98, 0.085), (1.08, 58, 96, 0.060), (0.78, 60, 92, 0.040))]
    return fertig("quick_blade", "krieger", "#ff9a8a", streif(spur, ["#e0644e", "#ffb79c", "#fff4e4"]), aus("items/iron_sword", 0.84, (0.06, -0.04), 1.3))


def second_wind():
    """Hinter dem Blitz weht Wind, jede Bö rollt sich am Ende ein."""
    def boe(x0, x1, y, r, d, s=1):
        t = np.linspace(0, 1, 14); w = np.radians(np.linspace(-90, 190, 26)); k = np.linspace(1, 0.55, 26); return [(x0 + (x1 - x0) * a, y + 0.04 * np.sin(a * 5), d * max(a, 0.05) ** 0.7) for a in t] + [(x1 + np.cos(b) * r * q, y + s * (r + np.sin(b) * r * q), d * (0.35 + 0.65 * q) * (1 - i / 34)) for i, (b, q) in enumerate(zip(w, k))]
    return fertig("second_wind", "krieger", "#bcd8ff", streif([boe(-0.92, 0.50, 0.22, 0.24, 0.055), boe(-0.80, 0.62, -0.10, 0.17, 0.045, -1), boe(-0.90, 0.16, -0.40, 0.19, 0.050, -1)], ["#c98a94", "#f4d3d0", "#fffaf4"]), ding(oberflaeche.blitz(), 0.78, (-0.06, 0), yaw=-10, pitch=8))


def tool_care(): return fertig("tool_care", "baumeister", "#ffe2a0", aus("items/iron_pickaxe", 0.86, (0, 0), 1.2), glanz((0.58, 0.08, 0.20), (-0.10, 0.70, 0.17), (0.74, -0.44, 0.10)))


def long_arm():
    """Der Spaten reicht weiter: Wellen gehen von seinem Blatt aus."""
    return fertig("long_arm", "baumeister", "#ffd9a0", streif([bogen((0.22, 0.26), r, 10, 80, d) for r, d in ((0.42, 0.055), (0.60, 0.040))], ["#c8791e", "#ffc864", "#fff4d0"]), aus("items/bronze_shovel", 0.80, (-0.12, -0.12), 1.25))


def reserves():
    """Drei Blitze: einer in Gebrauch, zwei in Reserve."""
    b = oberflaeche.blitz(); return fertig("reserves", "baumeister", "#ffe2a0", ding(b, 0.54, (-0.50, 0.12), yaw=-10, pitch=8, roll=10), ding(b, 0.54, (0.50, 0.12), yaw=-10, pitch=8, roll=-8), ding(b, 0.76, (0, -0.06), yaw=-10, pitch=8))


def thrifty(): return fertig("thrifty", "schuetze", "#e8d8a8", aus("items/arrow", 0.88, (0, 0), 1.35), glanz((0.60, 0.16, 0.17), (-0.02, 0.70, 0.13)))


def sharp_eye(): return fertig("sharp_eye", "schuetze", "#a8f0ff", aus("items/crystal", 0.84, (0, -0.05), 1.15), glanz((-0.12, 0.62, 0.24), (0.62, 0.28, 0.15), (-0.66, 0.02, 0.11), farben=("#7fdcf4", "#e4fbff", "#ffffff")))


def quick_hands():
    """Die Pistole ist schon wieder oben: Zwei Sicheln zeigen, woher ihr Lauf kam."""
    m = (0.10, -0.62); spur = [bogen(m, r, von, bis, d, form=lambda t: (1 - t) ** 0.8 * stufe(t, -0.01, 0.12)) for r, von, bis, d in ((1.38, 88, 134, 0.080), (1.08, 92, 134, 0.058), (0.80, 98, 134, 0.040))]
    return fertig("quick_hands", "schuetze", "#e8d8a8", streif(spur, ["#4f9ab4", "#a9dcec", "#f4fdff"]), aus("items/pistol", 0.84, (0.12, 0), 1.4))


def master_archer():
    """Der Bogen des Meisters, daneben ein goldener Stern."""
    zacken = [(np.sin(np.pi * i / 5) * r, np.cos(np.pi * i / 5) * r) for i, r in enumerate((1.0, 0.46) * 5)]
    return fertig("master_archer", "schuetze", "#ffe0a0", aus("items/bow", 0.86, (-0.06, 0.02), 1.3), ding([(plate(zacken, 0.34, 0.14), LICHTGOLD)], 0.42, (0.50, -0.50), yaw=-12, pitch=8))


# --- Für die Bühne in der Klassenwahl (FigureView): dasselbe Motiv frei schwebend über der Hand, mit seinem Schein ---------------

def buehne(name, licht, *schichten, tief=0.0):
    """Schichten ohne Feld und ohne dunklen Saum, dahinter ihr eigenes Licht (Mitte um tief nach unten), das im Kreis ausläuft. Godot rechnet die Deckung im 3D-Bild
    linear, schwaches Licht wird dadurch heller: darum hoch 2.2, sonst sähe man den Rand des Bilds."""
    x, y = ebene(GR, 1); farbe = to_linear(np.array(rgb(licht))); c = np.broadcast_to(farbe, (GR, GR, 3)); a = (0.80 * np.clip(1 - np.hypot(x, y + tief) / (0.98 - tief), 0, 1) ** 1.3) ** 2.2
    for f, d in schichten: voll = d + a * (1 - d); c = (f * d[..., None] + c * (a * (1 - d))[..., None]) / np.maximum(voll, 1e-6)[..., None]; a = voll
    bild = Image.fromarray((np.concatenate([to_srgb(np.clip(c, 0, 1)), a[..., None]], -1) * 255 + 0.5).astype(np.uint8), "RGBA"); bild.save(_ziel(f"ui/{name}"), optimize=True); return bild


def stage_fireball():
    """Die Feuerkugel hält still: Ihre Zungen steigen gerade auf, der hellste Punkt sitzt unten."""
    x, y = ebene(GR, AA); zuege = [(0.03, 1.12, 0.26, 0.05), (-0.22, 0.80, 0.20, -0.07), (0.24, 0.88, 0.19, 0.09), (0.35, 0.50, 0.11, 0.12), (-0.36, 0.46, 0.11, -0.10)]
    f = flammen((0.0, -0.24), 0.42, 90, zuege, x, y, vor=1.0); return buehne("stage_fireball", "#ff8a2b", glut(f, FEUER, strom(x, y, 90, 0.36)), tief=0.12)


def stage_healing_ring():
    """Der Kranz des Heilkreises, kleiner als auf dem Knopf, damit sein Licht Platz hat."""
    return buehne("stage_healing_ring", "#7bea7b", kranz(0.76))


ALLE = ["fireball", "frost_ring", "fire_chunk", "molten_rock", "wildfire", "fire_lance", "deep_frost", "great_impact", "healing_ring", "blessing", "great_healing", "long_blessing", "wide_ring", "burning_light", "steady_blessing", "new_dawn", "storm_run", "whirl", "horn_call", "light_legs", "wide_whirl", "far_call", "work_rush", "blast_charge", "all_hands", "second_shift", "foreman", "big_charge", "overtime", "dodge", "arrow_fan", "arrow_rain", "wind_runner", "dense_fan", "cloudburst",
        "hot_ovens", "wide_mind", "inner_calm", "tough_heart", "strong_arms", "rock", "quick_blade", "second_wind", "tool_care", "long_arm", "reserves", "thrifty", "sharp_eye", "quick_hands", "master_archer", "stage_fireball", "stage_healing_ring"]


if __name__ == "__main__":  # python3 faehigkeiten.py [vorschau] [name …]
    if "vorschau" in sys.argv: GR, AA = 128, 1
    for name in [a for a in ALLE if a in sys.argv[1:]] or ALLE:
        t = time.time(); b = globals()[name](); print(f"  {time.time() - t:.0f} s", flush=True)
        if GR == 128: b.save(os.path.join(PROBE, name + ".png"))
    if len(sys.argv) == 1: blatt(os.path.join(PROBE, "blatt_faehigkeiten.png"), ["abilities/" + n for n in ALLE if not n.startswith("stage_")])
