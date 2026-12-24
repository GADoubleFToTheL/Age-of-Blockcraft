"""Werkstoffe, Bauteile, Kamera und Entwicklung für alle Bilder der Gegenstände und Fähigkeiten. Regeln dazu: STIL_BILDER.md.

Ablauf für ein Bild:  modell = [(teil, WERKSTOFF), …]   ->   bild(modell, "werkzeug", "items/stone_pickaxe")
Ansehen:              blatt("mein_blatt.png", ["items/stone_pickaxe", …])
Beispiele mit allem:  werkzeug.py, faehigkeiten.py
"""
import copy, os, sys, time
import formen
from formen import *
from formen import _unit

ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets")  # fertige Bilder
PROBE = os.path.join(os.environ.get("AOB_ARBEIT", "/tmp/aob"), "malen")  # Vorschau und Blätter zum Ansehen
os.makedirs(PROBE, exist_ok=True)
FELD = (46, 34, 26)  # Braun der Schnellleiste


def mit(werkstoff, **anders):
    """Kopie eines Werkstoffs mit einzelnen anderen Werten, z. B. mit(EISEN, gloss=0.2)."""
    neu = copy.copy(werkstoff); neu.__dict__.update(anders); return neu


def stufe(x, a, b):
    """Weicher Übergang 0..1 von a nach b."""
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def _spiegel(r):
    """Was blankes Metall spiegelt: heller Himmel, harter dunkler Horizont, Lampe links oben, Lichtkante rechts. Erst dieser Gegensatz macht Metall."""
    up = r[:, 1] + 0.12 * r[:, 0]; oben = 0.46 + 0.44 * stufe(up, 0.30, 0.95) + 0.55 * np.exp(-(np.clip(up - 0.06, 0, None) / 0.16) ** 2)
    boden = 0.03 + 0.36 * stufe(-up, 0.22, 0.95); v = boden + (oben - boden) * stufe(up, -0.03, 0.05)
    k = r @ KEY; lampe = stufe(k, 0.80, 0.88); hof = stufe(k, 0.45, 0.75) * (1 - lampe); v = v * (1 - 0.40 * hof) * (1 - lampe) + lampe * 1.2
    return np.clip(v + stufe(r[:, 0], 0.55, 0.75) * stufe(-r[:, 2], -0.45, 0.05) * 0.45, 0, 1.25)


formen._studio = _spiegel  # gilt für alles, was werkstoffe.py benutzt; photo() selbst bleibt unverändert


# --- Muster in der Fläche ---------------------------------------------------------------------------------------------

def maser(achse=1, breite=0.055, seed=0):
    """Holzmaser entlang einer Achse (0 = x, 1 = y, 2 = z): wenige breite Bahnen, dazwischen einzelne feine dunkle Poren."""
    breit = [1.0, 1.0, 1.0]; breit[achse] = 0.07; fein = [1.0, 1.0, 1.0]; fein[achse] = 0.05
    def f(p):
        a = noise(p, breite * 1.7, 2, breit, seed); b = noise(p, breite * 0.75, 1, fein, seed + 5)
        return np.clip(0.5 + (a - 0.5) * 1.1 - 0.9 * np.clip(0.30 - b, 0, 1), 0, 1)
    return f


def tiefe(unten=-0.7, oben=0.3, streifen=0.05, seed=0):
    """Klarer Kristall: am Fuß dunkel und satt, zur Spitze hell, darin feine lange Schlieren."""
    return lambda p: np.clip(0.08 + 0.62 * stufe(p[:, 1], unten, oben) + 0.55 * np.clip(noise(p, streifen, 1, (1, 0.12, 1), seed) - 0.62, 0, 1), 0, 1)


def flecken(gross=0.35, klein=0.07, seed=0, anteil=0.45):
    """Große ruhige Flecken, darin wenig feine Körnung: Stein, Leder, Guss."""
    return lambda p: noise(p, gross, 2, seed=seed) * (1 - anteil) + noise(p, klein, 1, seed=seed + 3) * anteil


def bruch(gross=0.5, seed=0, hell=0.36):
    """Stein und Erz: große ruhige Wolken, dazu wenige kleine Poren. Die Flächen macht die Form, nicht die Farbe."""
    return lambda p: np.clip(hell + (noise(p, gross, 2, seed=seed) - 0.5) * 0.7 - 1.4 * np.clip(0.13 - noise(p, 0.05, 1, seed=seed + 9), 0, 1), 0, 1)


def schmiede(seed=0):
    """Spuren vom Hammer: flache helle und dunkle Mulden."""
    return lambda p: 1 - dents(p, 0.17, seed) * 0.8


# --- Werkstoffe -------------------------------------------------------------------------------------------------------

HOLZ_HELL = Material(["#2a1412", "#6d3a20", "#ad733c", "#dcae6e", "#fdeac2"], gloss=0.10, tight=10, grain=maser(), grain_by=0.42, edge=0.75)
HOLZ_DUNKEL = Material(["#190c10", "#42221c", "#76462b", "#ac7c4e", "#e4c598"], gloss=0.14, tight=12, grain=maser(), grain_by=0.40, edge=0.75)
HOLZ_GESCHNITZT = Material(["#2e1613", "#7b4322", "#c0813f", "#e9bd79", "#fff1cd"], gloss=0.08, tight=10, grain=maser(breite=0.07), grain_by=0.30, edge=0.95)
RINDE = Material(["#150f12", "#382724", "#645040", "#96826a", "#d3c4a8"], gloss=0.04, grain=maser(breite=0.09), grain_by=0.55, edge=0.8, dirt=0.9)
STEIN_GRAU = Material(["#1a1c28", "#42444f", "#7a7977", "#bbb6aa", "#fdf5e1"], gloss=0.05, tight=10, grain=bruch(), grain_by=0.24, edge=0.9)
STEIN_DUNKEL = Material(["#0f121c", "#252a39", "#474c5b", "#7d7c80", "#dad3c6"], gloss=0.14, tight=12, grain=bruch(), grain_by=0.28, edge=0.8)
STEIN_WERKZEUG = Material(["#15131f", "#3a373e", "#6b6763", "#a39c90", "#f6ecd6"], gloss=0.0, tight=10, grain=lambda p: np.clip(bruch(0.35, 0, 0.42)(p) - 1.5 * np.clip(0.19 - noise(p, 0.032, 1, seed=4), 0, 1), 0, 1), grain_by=0.40, edge=1.0)  # Köpfe aller Steinwerkzeuge: wärmer und körniger als Eisen
FEUERSTEIN = Material(["#141a25", "#303b49", "#5d6d7b", "#9cafb8", "#f4fbf9"], gloss=0.7, tight=40, metal=0.26, grain=flecken(0.5, 0.05, anteil=0.2), grain_by=0.06, edge=1.2)
KREIDE = Material(["#463c33", "#8f8069", "#cabc9f", "#ebe2ca", "#fffaf0"], gloss=0.0, grain=lambda p: 0.5 + 0.9 * (waves(p, 0.16, 8) - 0.5), grain_by=0.16, edge=0.45)  # Rinde am Feuerstein, daran erkennt man ihn
KUPFER = Material(["#280c12", "#7a2c1a", "#cd6731", "#f8ad6c", "#fff2d8"], gloss=0.7, tight=34, metal=0.55, grain=flecken(0.2, 0.06), grain_by=0.16, edge=0.8)
BRONZE = Material(["#230e0e", "#693415", "#b87727", "#efc05b", "#fff7d2"], gloss=0.6, tight=30, metal=0.60, grain=flecken(0.3, 0.06), grain_by=0.16, edge=0.85)
ZINN = Material(["#141a2c", "#3e4b66", "#8294ab", "#c6d3de", "#ffffff"], gloss=0.8, tight=36, metal=0.50, grain=flecken(0.2, 0.06), grain_by=0.12, edge=0.8)
EISEN = Material(["#0d111b", "#2d3546", "#6c7789", "#b9c2ca", "#fffdf6"], gloss=0.7, tight=36, metal=0.65, grain=schmiede(), grain_by=0.16, edge=1.0)
STAHL_DUNKEL = Material(["#080a12", "#1b202e", "#3d4657", "#7d8899", "#ecf1f3"], gloss=0.7, tight=36, metal=0.60, grain=flecken(0.3, 0.06), grain_by=0.12, edge=1.1)
MESSING = Material(["#28130b", "#774813", "#c8972b", "#f6da73", "#fffee4"], gloss=0.8, tight=40, metal=0.65, grain=flecken(0.3, 0.06), grain_by=0.10, edge=0.8)
LEDER_HELL = Material(["#261010", "#643223", "#a6663a", "#d59d66", "#fae0b6"], gloss=0.22, tight=9, grain=flecken(0.3, 0.05), grain_by=0.20, edge=0.7)
LEDER_DUNKEL = Material(["#170a0e", "#3e1d1c", "#6e3c2a", "#a46d4a", "#e2bc92"], gloss=0.24, tight=9, grain=flecken(0.3, 0.05), grain_by=0.20, edge=0.7)
LEINEN = Material(["#38282c", "#7b6252", "#bca37f", "#e6d5b1", "#fffbee"], gloss=0.03, grain=flecken(0.3, 0.035), grain_by=0.16, edge=0.4)
SCHNUR = Material(["#2b1917", "#6f4d31", "#b68e58", "#e2c78f", "#fff5d6"], gloss=0.06, grain=flecken(0.12, 0.04), grain_by=0.18, edge=0.6, dirt=0.9)
KRISTALL = Material(["#0a2458", "#0f68a4", "#20b2de", "#84eaf4", "#f4ffff"], gloss=1.0, tight=60, metal=0.45, edge=1.0, dirt=0.35, glow=0.15, grain=tiefe(), grain_by=0.55)
SCHWEFEL = Material(["#373b10", "#7c7a1a", "#cfcb2b", "#f7f369", "#fffdc8"], gloss=0.02, tight=8, grain=flecken(0.2, 0.04), grain_by=0.12, edge=0.75)  # Zitronengelb, Schatten grünlich, matt: alles andere liest man als Gold
PULVER = Material(["#07080d", "#15171f", "#2a2d37", "#50545f", "#a9adb5"], gloss=0.15, tight=8, grain=flecken(0.08, 0.025, anteil=0.7), grain_by=0.6, edge=0.9)
MANA = Material(["#1c0b52", "#4a20a8", "#8b4bea", "#cf9bff", "#fff2ff"], gloss=0.9, tight=40, metal=0.2, edge=0.5, dirt=0.2, glow=0.45)
GLUT = Material(["#5a0a08", "#c02a08", "#ff6a10", "#ffc23a", "#fffbd0"], gloss=0.0, edge=0.3, dirt=0.0, glow=0.75, grain=flecken(0.25, 0.08), grain_by=0.8)
EIS = Material(["#173a6e", "#3a7fb8", "#7cc4e6", "#c4f0fa", "#ffffff"], gloss=0.9, tight=50, metal=0.25, edge=1.0, dirt=0.25, glow=0.15)
LICHT_GRUEN = Material(["#0a5a34", "#1f9a48", "#5cd860", "#c0f78c", "#fdffe0"], gloss=0.2, edge=0.3, dirt=0.0, glow=0.8)
FEDER = Material(["#3a3040", "#83768a", "#c6bcb8", "#ece4d6", "#fffdf6"], gloss=0.05, grain=maser(breite=0.05), grain_by=0.25, edge=0.5)
PAPIER = Material(["#45302a", "#8f7355", "#cfb58a", "#efdeb8", "#fffcec"], gloss=0.03, grain=flecken(0.4, 0.05), grain_by=0.12, edge=0.5)
TUERKIS = Material(["#0a2a2e", "#1c6158", "#3aa58c", "#8edcba", "#eafff0"], gloss=0.35, tight=20, grain=flecken(0.2, 0.05), grain_by=0.18, edge=0.9)  # Grünspan am Kupfererz
ROSTERZ = Material(["#1c0a10", "#52221c", "#8f4426", "#c97f4a", "#f8d8ac"], gloss=0.25, tight=18, metal=0.15, grain=bruch(0.3), grain_by=0.25, edge=0.9)  # Schichten im Eisenerz

ALLE = ["HOLZ_HELL", "HOLZ_DUNKEL", "HOLZ_GESCHNITZT", "RINDE", "STEIN_GRAU", "STEIN_DUNKEL", "FEUERSTEIN", "KUPFER", "BRONZE", "ZINN", "EISEN", "STAHL_DUNKEL", "MESSING",
        "LEDER_HELL", "LEDER_DUNKEL", "LEINEN", "SCHNUR", "KRISTALL", "SCHWEFEL", "PULVER", "MANA", "GLUT", "EIS", "LICHT_GRUEN", "FEDER", "PAPIER", "TUERKIS", "ROSTERZ", "STEIN_WERKZEUG"]


# --- Bauteile ---------------------------------------------------------------------------------------------------------

def griff(unten, oben, dick=0.105, holz=HOLZ_HELL, krumm=0.03, knauf=1.25, seed=0):
    """Griff aus Holz entlang y, von Hand geschnitzt: leicht krumm, Schnittflächen, dickeres Ende, helle Stirnseiten. Ergibt (Teil, Werkstoff)."""
    r = np.random.default_rng(seed); l = oben - unten; y = unten + l * np.array([0, 0.012, 0.05, 0.10, 0.17, 0.35, 0.55, 0.75, 0.9, 0.988, 1.0])
    k = np.array([0.72, 1.0, 1.0, 0.97, 0.86, 0.80, 0.84, 0.80, 0.80, 0.78, 0.55]) * (1 + (r.random(11) - 0.5) * 0.06); k[:4] *= knauf / 1.0
    profil = np.concatenate([[[0, unten]], np.stack([k * dick, y], 1), [[0, oben]]]); f = np.linspace(0, 1, 9); hoehen = unten + l * f
    linie = curve(np.stack([hoehen, np.sin(f * 5.2 + r.random() * 6) * krumm, np.cos(f * 4.1 + r.random() * 6) * krumm * 0.6], 1), closed=False, steps=4)
    teil = sway(uneven(lathe(profil), lambda p: facets(p, dick * 1.7, seed, (1, 0.30, 1)), dick * 0.20), linie)
    # shortcut: Stirnseite nur nach Höhe erkannt, für schräg geschnittene Enden eigenen Werkstoff geben
    stirn = lambda p: np.clip((np.maximum(unten + 0.018 - p[:, 1], p[:, 1] - oben + 0.018)) / 0.01, 0, 1)
    return near(teil, (0, unten, 0), (0, oben, 0), dick * knauf + krumm + 0.02), mit(holz, second=mit(HOLZ_GESCHNITZT).labs, where=stirn, grain=maser(1, dick * 0.42, seed), grain_by=holz.grain_by * 1.5)


def _rundum(zahl, r, streu=0.16):
    """zahl Richtungen, gleichmäßig über die Kugel verteilt und leicht verschoben."""
    i = np.arange(zahl) + 0.5; h = 1 - 2 * i / zahl; w = i * 2.39996 + r.random() * 6; q = np.sqrt(1 - h * h)
    d = np.stack([q * np.cos(w), h, q * np.sin(w)], 1) + r.normal(0, streu, (zahl, 3)); return d / np.sqrt((d * d).sum(1, keepdims=True))


def schnalle(ort, breit=0.13, hoch=0.12, dick=0.024, dreh=0.0):
    """Schnalle aus einem Rahmen mit Dorn, liegt vorn (z) auf einem senkrechten Riemen. ort = Mitte auf dem Riemen, dreh in Grad."""
    x, y = breit, hoch; o = _vec3(ort) + _vec3((0, 0, dick * 0.5)); ecken = curve([(-x, -y * 0.6, 0), (-x * 0.75, -y, 0), (x * 0.75, -y, 0), (x, -y * 0.6, 0), (x, y * 0.6, 0), (x * 0.75, y, 0), (-x * 0.75, y, 0), (-x, y * 0.6, 0), (-x, -y * 0.6, 0)], False, 1)
    dorn = rod((x * 0.05, y, dick), (-x * 0.05, -y * 1.05, dick * 1.4), dick * 0.8); return near(move(turn(union(tube(ecken, dick), dorn), roll=dreh), o), o, radius=max(x, y) * 1.5)


def _auftreffen(teil, richtungen, mitte=(0, 0, 0), start=1.8):
    """Punkte auf der Oberfläche, die man aus diesen Richtungen (n, 3) zuerst trifft, wohin die Fläche dort zeigt und wie scharf die Kante dort ist."""
    d = _unit(_vec3(richtungen)); p = _vec3(mitte) + d * start
    for _ in range(80): p = p - d * teil(p)[:, None] * 0.9
    e = 0.05; paare = [(teil(p + a * e), teil(p - a * e)) for a in np.eye(3, dtype=F)]
    return p, _unit(np.stack([x - y for x, y in paare], 1)), sum(x + y for x, y in paare) - 6 * teil(p)


def bruchstein(mitte=(0, 0, 0), radien=(0.8, 0.7, 0.7), seed=0, flaechen=12, kante=0.025, splitter=16, rau=0.003, schalen=16, tief=0.045):
    """Gebrochener Stein: wenige große ebene Flächen, kleine Absplitterungen an den Ecken, an den Kanten ausgebrochene flache Schalen (schalen Stück, tief)."""
    r = np.random.default_rng(seed); c, k = _vec3(mitte), _vec3(radien); a, b = _rundum(flaechen, r), _rundum(splitter, r); n = np.concatenate([a, b]) / k
    weit = np.concatenate([0.80 + 0.14 * r.random(flaechen), 0.97 + 0.07 * r.random(splitter)]) / np.sqrt((n * n).sum(1)); kern = planes(n, weit, c, kante); huelle = float(k.max())
    if schalen:
        ort, nach, scharf = _auftreffen(kern, _rundum(schalen * 6, r), c, huelle * 1.6); wahl = np.argsort(-scharf)[:schalen * 3]; wahl = r.permutation(wahl)[:schalen]
        R = _vec3(huelle * r.uniform(0.30, 0.85, schalen)); o = _vec3(ort[wahl] + nach[wahl] * (R - huelle * tief * r.uniform(0.5, 1.5, schalen))[:, None]); grund = kern; w = max(kante * 0.7, 1e-3)
        def kern(p):
            x = np.concatenate([grund(p)[:, None], R - np.sqrt(np.maximum((p * p).sum(1)[:, None] - 2 * p @ o.T + (o * o).sum(1), 0))], 1); m = x.max(1)
            return m + (np.square(np.maximum(1 - (m[:, None] - x) / w, 0)).sum(1) - 1) * w / 4
    return near(uneven(kern, lambda p: noise(p, 0.10, 2, seed=seed), rau) if rau else kern, c, radius=huelle * 1.12, margin=min(0.3, huelle * 0.35))


def behauen(umriss, mitte, dick=0.36, abstand=0.20, schneide=0.035, seed=0):
    """Behauener Stein: von einem Grat (mitte, Linie x/y) fallen flache Schalen zur Kante ab, eine neben der anderen. Spitzhacke, Axt, Schwert, Feuerstein."""
    o = Outline(umriss); r = np.random.default_rng(seed); m = curve(mitte, closed=False, steps=6); s = np.concatenate([[0], np.cumsum(np.sqrt((np.diff(m, axis=0) ** 2).sum(1)))]); orte, halb = [], []
    for seite in (1, -1):
        t = abstand * (0.25 + 0.5 * r.random())
        while t < s[-1]:
            a, b = (np.array([np.interp(np.clip(t + k, 0, s[-1]), s, m[:, i]) for i in (0, 1)]) for k in (-0.03, 0.03)); g = (a + b) / 2; lauf = (b - a) / np.sqrt(((b - a) ** 2).sum()); quer = seite * np.array([-lauf[1], lauf[0]])
            weg = np.linspace(0.01, 0.9, 120); aussen = o(g[0] + quer[0] * weg, g[1] + quer[1] * weg) > 0; w = weg[np.argmax(aussen)] if aussen.any() else 0.9
            grat = np.array([*g, min(dick / 2, w * 1.3 + schneide / 2)]); kante = np.array([*(g + quer * w), schneide / 2]); n = np.cross([*lauf, 0], grat - kante); n = n / np.sqrt(n @ n) * np.sign(n[2] + 1e-9)
            u = r.uniform(0.35, 0.65); R = abstand * r.uniform(0.85, 1.9); n = n + r.normal(0, 0.09, 3); n = n / np.sqrt(n @ n)
            orte.append(kante * u + grat * (1 - u) + n * (R - r.uniform(0.018, 0.042) * min(1, w / 0.16))); halb.append(R); t += abstand * r.uniform(0.75, 1.3)
    c, R = _vec3(orte), _vec3(halb)
    def f(p):
        q = p.copy(); q[:, 2] = np.abs(q[:, 2]); weit = np.sqrt(np.maximum((q * q).sum(1)[:, None] - 2 * q @ c.T + (c * c).sum(1), 0))
        x = np.concatenate([R - weit, (o(p[:, 0], p[:, 1]))[:, None], (q[:, 2] - dick / 2)[:, None]], 1); k = x.max(1); return k + (np.square(np.maximum(1 - (k[:, None] - x) / 0.014, 0)).sum(1) - 1) * 0.0035
    return f


def _vec3(v): return np.asarray(v, F)

def wicklung(teil, mitte, achse=(0, 1, 0), dick=0.04, touren=4, seed=0):
    """Schnur-Wicklung um ein Teil (z. B. rod() in Griffdicke): touren Windungen, von Hand gelegt. Ergibt (Teil, Werkstoff)."""
    return lash(teil, mitte, achse, dick, touren, seed=seed), SCHNUR


def niete(ort, richtung=(0, 0, 1), radius=0.05, hoch=0.55, seed=0):
    """Nietkopf, der aus einer Fläche schaut: flache Kuppe mit Rand, leicht schief gehämmert. ort = Punkt auf der Fläche."""
    r = np.random.default_rng(seed); n = _unit(_vec3(richtung) + _vec3(r.normal(0, 0.05, 3))); radius *= r.uniform(0.94, 1.08); R = radius * (1 + hoch * hoch) / (2 * hoch); o = _vec3(ort)
    kuppe = ball(o + n * (radius * hoch - R), R)
    return lambda p: np.maximum(kuppe(p), -((p - o) @ n) - radius * 0.3)


def riemen(teil, mitte, achse, breit=0.16, dick=0.045, leder=LEDER_DUNKEL, faden=SCHNUR, stich=0.055, seed=0):
    """Lederriemen, der sich um ein Teil legt (quer zu achse), mit zwei Reihen Stichen. Ergibt zwei Paare (Teil, Werkstoff)."""
    c, n = _vec3(mitte), _unit(_vec3(achse)); u = _unit(np.cross(n, _vec3((0.31, 0.2, 0.93)))); v = np.cross(n, u); band = strap(teil, mitte, achse, breit, dick)
    def naht(p):
        q = p - c; h = q @ n; x, y = q @ u, q @ v; r = np.maximum(np.sqrt(x * x + y * y), 0.05); s = np.arctan2(y, x) * r / (stich * 1.75)
        k = np.floor(s); laenge = stich * (0.42 + 0.10 * np.sin(k * 2.4 + seed)); ds = np.maximum(np.abs(s - k - 0.5) * stich * 1.75 - laenge, 0)
        dh = np.abs(np.abs(h) - breit * 0.33) + 0.0; d = teil(p) - dick * 1.02
        return np.sqrt(ds * ds + dh * dh + d * d) - dick * 0.26
    return [(band, leder), (naht, faden)]


def knolle(ort, richtung, gross, seed=0):
    """Dicker kantiger Klumpen aus mehreren Stücken: gediegenes Kupfer, Schwefel. Zum Einstecken in erzbrocken()."""
    r = np.random.default_rng(seed); n = _unit(_vec3(richtung)); a = _unit(np.cross(n, _vec3((0.3, 0.9, 0.2)))); b = np.cross(n, a); stuecke = []
    for i in range(4):
        w = i * 2.1 + r.random(); weg = 0 if i == 0 else gross * r.uniform(0.62, 0.85); k = gross * (0.80 if i == 0 else r.uniform(0.42, 0.60))
        stuecke.append(bruchstein(_vec3(ort) + (a * np.cos(w) + b * np.sin(w)) * weg + n * gross * 0.12, (k, k * r.uniform(0.75, 1), k * 0.9), seed + i * 7, 9, k * 0.12, 9, 0, 6))
    return melt(gross * 0.10, *stuecke)


def nadeln(ort, richtung, gross, seed=0, zahl=8):
    """Fächer aus sechseckigen Nadeln: Zinnerz, Schwefel. Zum Einstecken in erzbrocken()."""
    r = np.random.default_rng(seed); n = _unit(_vec3(richtung)); a = _unit(np.cross(n, _vec3((0.3, 0.9, 0.2)))); b = np.cross(n, a); o = _vec3(ort) - n * gross * 0.25; stuecke = []
    for i in range(zahl):
        w = i * 2.39996 + r.random() * 0.6; neig = 0.85 * np.sqrt((i + 0.3) / zahl); d = _unit(n * np.cos(neig) + (a * np.cos(w) + b * np.sin(w)) * np.sin(neig))
        stuecke.append(prisma(o, o + d * gross * r.uniform(1.0, 1.35), gross * r.uniform(0.13, 0.19), w, seed=seed + i))
    return union(*stuecke)


def prisma(unten, oben, dick, dreh=0.0, spitze=1.3, schief=0.25, kante=0.02, seed=0):
    """Sechseckiger Kristall mit ungleicher Spitze. spitze = Länge der Spitze in Dicken, dreh in Bogenmaß."""
    r = np.random.default_rng(seed); a, b = _vec3(unten), _vec3(oben); l = float(np.sqrt(((b - a) ** 2).sum())); x = (b - a) / l; s = _unit(np.cross(x, _vec3((0.2, 0.1, 1)))); u = np.cross(x, s); n, d = [-x], [0.0]
    for i in range(6):
        w = dreh + i * np.pi / 3 + r.normal(0, 0.07); q = np.cos(w) * s + np.sin(w) * u; n.append(q); d.append(dick * r.uniform(0.86, 1.06))
        k = _unit(q * spitze + x); n.append(k); d.append(l * float(k @ x) * (1 - schief * dick / l * r.random() * 2))
    kern = planes(n, d, a, kante); return near(kern, a, b, dick * 1.35, 0.2)


def erzbrocken(radien=(0.86, 0.74, 0.72), seed=0, einschluss=knolle, orte=(), stein=STEIN_GRAU, erz=KUPFER, mulde=-0.12):
    """Bruchstein, in dem Erz steckt. einschluss = knolle, nadeln oder eigene Funktion (ort, richtung, gross, seed) -> Teil;
    orte = Liste ((x, y, z) Blickrichtung aus der Mitte, Größe): Punkte zum Betrachter haben z > 0. mulde = wie weit der Stein um jedes Stück ausgehöhlt ist (0.3 = tiefe Höhle).
    Ergibt zwei Paare (Teil, Werkstoff): Stein, Erz."""
    fels = bruchstein((0, 0, 0), radien, seed); stuecke, loecher = [], []
    for i, (richtung, gross) in enumerate(orte):
        (ort,), (n,), _ = _auftreffen(fels, [richtung]); stuecke.append(near(einschluss(ort - n * gross * 0.15, n, gross, seed * 31 + i), ort, radius=gross * 1.7, margin=0.2)); loecher.append(bruchstein(ort + n * gross * 0.35, (gross * (1.05 + mulde),) * 3, seed + i, 10, 0.03, 8, 0, 0))
    return [(cut(fels, *loecher), stein), (union(*stuecke), erz)]



# --- Kamera und Entwicklung -------------------------------------------------------------------------------------------

KAMERA = {
    "werkzeug": dict(roll=-42, yaw=-24, pitch=12),    # Griff links unten, Kopf rechts oben; das Teil steht aufrecht entlang y
    "brocken": dict(yaw=-26, pitch=20),               # Erz, Kristall, Barren, Haufen: etwas von oben
    "behaelter": dict(yaw=-24, pitch=13),             # Beutel, Rucksack, Rüstung, Fass: fast Augenhöhe
    "faehigkeit": dict(yaw=-14, pitch=10),            # Motiv vor dem farbigen Feld
}
FUELLE = 0.90  # so viel der Bildkante füllt der Gegenstand (ohne Umriss und Schatten)


def einpassen(modell, kamera, fuelle=FUELLE):
    """Zoom und Verschiebung so wählen, dass der Gegenstand das Bild gleichmäßig füllt."""
    a = np.asarray(photo(modell, None, 128, zoom=0.62, outline=0, shadow=0, aa=1, **kamera).getchannel("A")) > 90
    x, y = np.nonzero(a.any(0))[0], np.nonzero(a.any(1))[0]; k = 2 * 1.12 / 0.62 / 128  # klein aufnehmen, damit nichts am Rand abgeschnitten wird
    w, h = (x[-1] - x[0] + 1) * k, (y[-1] - y[0] + 1) * k; mitte = ((x[0] + x[-1] + 1) / 2 - 64) * k, (64 - (y[0] + y[-1] + 1) / 2) * k
    return dict(zoom=2 * 1.12 * fuelle / max(w, h), shift=(-mitte[0], -mitte[1]))


def weich(f, r):
    """Weichzeichnen eines Feldes (n, n) mit Radius r in Bildpunkten, ohne Umlauf am Rand."""
    i = np.arange(len(f)); k = np.exp(-(i[:, None] - i) ** 2 / (2 * r * r)); k /= k.sum(1, keepdims=True); return k @ f @ k.T


def entwickeln(roh, kante=0.16, schaerfe=0.55, kontrast=0.22, boden=0.10):
    """Vom Foto zum Bild: Lichtkante innen am rechten unteren Umriss, Gegensätze kräftiger, nach unten etwas dunkler, nachgeschärft. RGBA -> (Farbe linear, Deckung)."""
    a = np.asarray(roh, float) / 255; alpha = a[..., 3]; n = len(alpha); lab = oklab(a[..., :3]); L = lab[..., 0]
    schieb = lambda f, dx, dy: np.roll(np.roll(f, dy, 0), dx, 1); w = max(1, round(n * 0.010))
    rand = alpha * np.clip(alpha - weich(schieb(alpha, -w, -w), n * 0.004), 0, 1)  # innen, wo nach rechts unten nichts mehr kommt
    L = L + kante * rand * (1.0 - L); lab[..., 2] -= rand * kante * 0.12
    y = np.linspace(0, 1, n)[:, None]; L = L * (1 - boden * stufe(y, 0.45, 1.0))
    L = L + kontrast * (L * L * (3 - 2 * L) - L)
    m = weich(alpha, n * 0.006) + 1e-3; L = L + schaerfe * (L - weich(L * alpha, n * 0.006) / m) * alpha
    lab[..., 0] = np.clip(L, 0, 1); return np.clip(to_linear(from_oklab(lab)), 0, 1), alpha


def pruefen(farbe, alpha, name=""):
    """Helligkeitsplan in Zahlen. Soll: dunkel < 0.25, hell > 0.85, ruhig 0.35 bis 0.5 (Anteil der Fläche in einem 0.25 breiten Helligkeitsband), Rand >= 0.5."""
    g = to_srgb(farbe) @ (0.299, 0.587, 0.114); innen = alpha > 0.95; v = np.sort(g[innen]); n = len(g)
    band = max(np.mean((v >= b) & (v < b + 0.25)) for b in np.linspace(0, 0.75, 31))
    r = max(1, round(n * 0.03)); nah = innen & ~(np.min([np.roll(alpha, s, x) for x in (0, 1) for s in (-r, r)], 0) > 0.5)
    rand = np.mean(g[nah] > np.dot(FELD, (0.299, 0.587, 0.114)) / 255 + 0.15)  # Anteil des Umrisses, der sich hell vom Feld abhebt
    print(f"{name}: dunkel {v[len(v) // 50]:.2f}  hell {v[-len(v) // 50]:.2f}  ruhig {band:.2f}  Rand {rand:.2f}  Deckung {alpha.mean():.2f}")


def bild(modell, art, name=None, size=256, aa=3, umriss=0.016, schatten=0.35, fuelle=FUELLE, dreh=None, leuchtet=None, **entwicklung):
    """Modell -> fertiges Bild RGBA. name = "items/…" speichert nach fertig/. dreh = Abweichung von der festen Kamera (nur mit gutem Grund). leuchtet = Farbe für einen Schein hinter dem Gegenstand."""
    kamera = {**KAMERA[art], **(dreh or {})}; t = time.time()
    roh = photo(modell, None, size, outline=0, shadow=0, aa=aa, **kamera, **einpassen(modell, kamera, fuelle))
    farbe, alpha = entwickeln(roh, **entwicklung); pruefen(farbe, alpha, f"{name or art} ({time.time() - t:.0f} s)")
    out = finish(farbe, alpha, None, size, umriss, schatten); out = leuchten(out, leuchtet) if leuchtet else out
    if name: out.save(_ziel(name), optimize=True)
    return out


def leuchten(vorn, farbe="#4fd2ff", weite=0.045, staerke=0.55):
    """Weicher Lichtschein hinter einem fertigen Bild (Kristall, Mana, Glut). Sparsam: Der Umriss muss klar bleiben."""
    a = np.asarray(vorn, float) / 255; n = len(a); u = np.abs(np.arange(n) / (n - 1) * 2 - 1); rand = 1 - stufe(np.maximum(u[:, None], u), 0.86, 1.0)  # zum Bildrand auslaufen
    hof = np.clip(weich(a[..., 3], n * weite) * 1.5, 0, 1) ** 1.4 * staerke * rand; d = a[..., 3:]; h = hof[..., None] * (1 - d); g = d + h
    c = (a[..., :3] * d + np.array(rgb(farbe)) * h) / np.maximum(g, 1e-6); return Image.fromarray((np.concatenate([c, g], -1) * 255 + 0.5).astype(np.uint8), "RGBA")


KLASSEN = {  # Grundfarbe des Feldes je Klasse: dunkler Rand, Mitte, heller Schein. In classes.json hat nur jede Fähigkeit eine Farbe, die nimmt das Motiv und sein Licht.
    "magier": ("#160d3c", "#3a2a8c", "#7a5fd6"), "heiler": ("#04281f", "#0f6347", "#3fa877"), "krieger": ("#33070f", "#8a1c24", "#d9574a"),
    "baumeister": ("#2c170a", "#8c5722", "#d09a4c"), "schuetze": ("#06232f", "#14566b", "#4a9fb0"),
}


def ebene(size=256, aa=2):
    """Zeichenfläche für flache Zutaten (Feld, Flammen, Schein): x, y von -1 bis 1, y nach oben, je (n, n)."""
    n = size * aa; u = (np.arange(n) + 0.5) / n * 2 - 1; return np.meshgrid(u, -u)


def treppe(farben, v):
    """Farbtreppe in OKLab, v = Feld 0..1 -> Farbe linear."""
    labs = np.array([oklab(rgb(c)) for c in farben]); s = np.linspace(0, 1, len(farben)); return np.clip(to_linear(from_oklab(np.stack([np.interp(v, s, labs[:, i]) for i in range(3)], -1))), 0, 1)


def feld(klasse, licht, mitte=(0, 0), staerke=0.3, size=256, aa=2, seed=0):
    """Hintergrund einer Fähigkeit: abgerundetes Quadrat in der Klassenfarbe, weicher Verlauf, Schein in der Farbe licht um den Punkt mitte. Ergibt (Farbe linear, Deckung)."""
    x, y = ebene(size, aa); r = 0.30; q = np.maximum(np.abs(np.stack([x, y])) - (1 - r), 0); d = np.sqrt((q * q).sum(0)) - r; weg = np.sqrt((x - mitte[0]) ** 2 + (y - mitte[1]) ** 2)
    p = np.stack([x, y, np.zeros_like(x)], -1).reshape(-1, 3).astype(F); wolke = noise(p, 0.55, 2, seed=seed).reshape(x.shape) - 0.5
    farbe = treppe(KLASSEN[klasse], np.clip(0.74 - 0.56 * weg + 0.10 * (y - x) + 0.16 * wolke, 0, 1)); farbe = farbe + to_linear(np.array(rgb(licht))) * (np.exp(-(weg / 0.62) ** 2) * staerke)[..., None]
    innen = np.clip(-d / 0.10, 0, 1); return np.clip(farbe * (0.72 + 0.28 * innen[..., None]), 0, 1), np.clip(0.5 - d / (2 / (size * aa)), 0, 1)


def auflegen(unten, farbe, deckung):
    """Eine Schicht über eine andere legen: farbe (n, n, 3) oder (3,) linear, deckung (n, n)."""
    return unten * (1 - deckung[..., None]) + np.asarray(farbe) * deckung[..., None]


def schein(unten, deckung, licht, weite=0.05, staerke=0.8):
    """Leuchten nach außen: Alles, was deckung bedeckt, strahlt in der Farbe licht auf den Hintergrund."""
    s = weich(deckung, len(deckung) * weite) * staerke; l = to_linear(np.array(rgb(licht))); return 1 - (1 - unten) * (1 - np.clip(l * s[..., None], 0, 1))


def zungen(linien, x, y, naht=0.03):
    """Flammen, Wind, Schweife: jede Zunge ist eine Linie aus Punkten (x, y, Dicke), weich verschmolzen. Ergibt den Abstand (innen negativ) in der Ebene."""
    p = np.stack([x, y], -1).reshape(-1, 2).astype(F); d = np.full(len(p), 9.0, F)
    for l in linien:
        l = _vec3(l)
        for a, b in zip(l[:-1], l[1:]):
            e = b[:2] - a[:2]; h = np.clip((p - a[:2]) @ e / (e @ e + 1e-9), 0, 1); k = np.sqrt(((p - a[:2] - h[:, None] * e) ** 2).sum(1)) - a[2] - (b[2] - a[2]) * h
            m = np.maximum(naht - np.abs(d - k), 0) / naht; d = np.minimum(d, k) - m * m * naht * 0.25
    return d.reshape(x.shape)


def fertig_flach(farbe, deckung, name=None, size=256):
    """Bild einer Fähigkeit speichern: verkleinern, prüfen, Ecken durchsichtig."""
    n = len(deckung); k = n // size; c = to_srgb(np.clip(farbe, 0, 1)).reshape(size, k, size, k, 3).mean((1, 3)); a = deckung.reshape(size, k, size, k).mean((1, 3)); pruefen(to_linear(c), a, name or "Fähigkeit")
    out = Image.fromarray((np.concatenate([c, a[..., None]], -1) * 255 + 0.5).astype(np.uint8), "RGBA")
    if name: out.save(_ziel(name), optimize=True)
    return out


def _ziel(name):
    if name is None: return None
    ziel = os.path.join(ZIEL, name + ".png"); os.makedirs(os.path.dirname(ziel), exist_ok=True); return ziel


def blatt(ziel, bilder, spalten=3, gross=512):
    """Blatt zum Ansehen: jedes Bild groß, daneben 80, 40 und 24 Bildpunkte auf dem Braun des Feldes, dazu grau und als schwarze Fläche. bilder: Namen unter assets/, Pfade oder Pillow-Bilder."""
    zeilen = -(-len(bilder) // spalten); breit = gross + 104; blatt_ = Image.new("RGB", (breit * min(spalten, len(bilder)), gross * zeilen), FELD)
    for i, b in enumerate(bilder):
        if isinstance(b, str): b = Image.open(b if os.path.exists(b) else os.path.join(ZIEL, b + ".png"))
        b = b.convert("RGBA"); x, y = i % spalten * breit, i // spalten * gross; klein = lambda s: b.resize((s, s), Image.LANCZOS if s > b.width else Image.BOX)
        blatt_.paste(klein(gross), (x, y), klein(gross)); lage = y + 12
        for s in (80, 40, 24): blatt_.paste(klein(s), (x + gross + 8, lage), klein(s)); lage += s + 12
        grau = Image.new("RGB", (40, 40), FELD); grau.paste(klein(40), (0, 0), klein(40)); blatt_.paste(grau.convert("L").convert("RGB"), (x + gross + 8, lage)); lage += 52
        blatt_.paste((200, 190, 180), (x + gross + 8, lage, x + gross + 40, lage + 32)); blatt_.paste((0, 0, 0), (x + gross + 8, lage), klein(32).getchannel("A").point(lambda v: 255 if v > 128 else 0))
    blatt_.save(ziel); return blatt_


# --- Vorgaben nach der Kritik: Lichtscheine enger und schwächer, Maser kräftiger (Farben, Kanten und entwickeln() stehen im nächsten Abschnitt) ---

leuchten.__defaults__ = ("#4fd2ff", 0.030, 0.35)  # weite, staerke
feld.__defaults__ = ((0, 0), 0.12, 256, 2, 0)     # staerke
schein.__defaults__ = (0.05, 0.45)                # staerke
HOLZ_HELL.grain_by = 0.6


# --- Nach der Kritik an den Musterbildern: gilt für alle Bilder (ersetzt die Werte weiter oben) -------------------------

import inspect as _inspect
if "wrap[s])" not in _inspect.getsource(formen.photo):  # Kanten im Schatten bekommen keine weiße Linie mehr, nur Kanten zum Licht
    exec(_inspect.getsource(formen.photo).replace("mat.edge * 0.38", "mat.edge * 0.38 * (0.25 + 0.75 * wrap[s])"), formen.__dict__); photo = formen.photo

_entwickeln_alt = entwickeln


def entwickeln(roh, kante=0.32, schaerfe=0.25, kontrast=0.10, boden=0.10, rand_hell=0.37):
    """Wie oben mit den Werten der Kritik. rand_hell: Am Umriss wird keine Fläche dunkler als diese OKLab-Helligkeit (etwa 60 von 255), Ton kühl."""
    farbe, alpha = _entwickeln_alt(roh, kante, schaerfe, kontrast, boden); n = len(alpha); lab = oklab(to_srgb(farbe)); L = lab[..., 0]
    nah = np.clip((1 - weich(alpha, n * 0.022)) * 2.6, 0, 1); fehlt = np.clip(rand_hell * nah - L, 0, None); weg = fehlt / (fehlt + 0.04)  # weich einblenden, damit Formen im Schatten sichtbar bleiben
    lab[..., 0] = L + fehlt * (0.55 + 0.40 * weg); lab[..., 2] -= fehlt * 0.10; return np.clip(to_linear(from_oklab(lab)), 0, 1), alpha


for _w, _neu in {  # feste Helligkeit im Licht: Leinen 200, helles Holz und Leder 160, Schnur 140, dunkles Leder und Holz 90 bis 100
    "LEDER_HELL": dict(farben=["#261010", "#5f3022", "#965b34", "#bd8450", "#e6bd88"], gloss=0.12),
    "SCHNUR": dict(farben=["#2b1917", "#644326", "#a37a49", "#c9a76c", "#ecd5a2"]),
    "BRONZE": dict(farben=["#210d10", "#5a2c12", "#bd7a22", "#ebb24e", "#ffeaa2"]),
    "MESSING": dict(farben=["#2a1a08", "#6f5410", "#c9a02a", "#f6df70", "#fffee4"]),
    "ROSTERZ": dict(farben=["#170a0c", "#3f1a1a", "#6e3026", "#a05a40", "#d8a888"], metal=0.0, gloss=0.08),
}.items():
    _f = _neu.pop("farben"); globals()[_w].__dict__.update(_neu, labs=np.array([oklab(rgb(c)) for c in _f]))


# --- Nach der zweiten Kritik (Gruppe Werkzeug): Bronze rotbraun mit lachsfarbenem Glanz, für Barren, Werkzeuge und Rüstung gemeinsam. Vorher las man sie als Gold. ---

BRONZE.labs = np.array([oklab(rgb(c)) for c in ("#1f0e0f", "#5e3319", "#b07036", "#e4ae78", "#ffe6c9")])
