"""Programm-Symbol und Startbild malen. Drei Motive stehen zur Wahl, eingebaut ist das Banner.

    python3 tools/malen/symbol.py                  malt das Banner nach assets/icon/ (zwei bis fünf Minuten)
    python3 tools/malen/symbol.py turm             baut ein anderes Motiv ein: feuerstein, turm oder banner
    python3 tools/malen/symbol.py --tafeln ORDNER  ändert nichts am Spiel: alle Motive in allen Größen und die Blindprobe zum Ansehen

16, 24 und 32 sind von Hand auf die Bildpunkte gesetzt, 48 und 64 zeigen ein vereinfachtes Modell mit dickerem Umriss, ab 128 das volle.
"""
import sys
from werkstoffe import *
import rohstoffe as r
from malkasten import tone
from PIL import ImageChops, ImageDraw
from formen import _norm, _unit, _vec

ORDNER = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/icon")
GROESSEN = (16, 24, 32, 48, 64, 128, 256)
GROSS = 512  # so groß wird das volle Modell gemalt und steht es im Startbild; 256 und 128 werden daraus verkleinert
OBEN, UNTEN = "#3b2c22", "#120c08"  # Verlauf des Hauptmenüs (MainMenu.backdrop), damit der Wechsel vom Startbild nicht blitzt

def blau(*stufen): return mit(Material(["#808080"] * 5, gloss=0.04, edge=0.7), labs=np.array([tone("#3f74d8", *s) for s in stufen]))  # das Blau des Spielers aus player.json
TUCH = blau((-0.28, 0.9, -14), (-0.14, 1.0, -7), (0.0, 1.0, 0), (0.09, 1.0, 4), (0.24, 0.75, 8))
TUCH_BANNER = blau((-0.28, 0.9, -14), (-0.14, 1.0, -7), (0.0, 1.0, 0), (0.09, 1.0, -2), (0.22, 0.75, -6))  # auf großer Fläche würde das Licht sonst violett
KLINGE = mit(FEUERSTEIN, labs=Material(["#121a28", "#34475b", "#74899b", "#c9d6dc", "#fffef8"]).labs, edge=0.9)  # heller als im Rucksack: Das Symbol lebt vom Gegensatz Stein zu Blau
SPITZE = mit(FEUERSTEIN, labs=Material(["#262733", "#545963", "#8f959b", "#e0dcd2", "#fbf8f0"]).labs, metal=0.0, gloss=0.04, tight=10, edge=0.55, dirt=0.5)  # matt und warm: Mit Glanz sieht geschlagener Stein aus wie Blech
RISSE = [(-0.58, -0.06, 0.832), (0.10, 0.62, 0.776), (-0.30, 0.02, 0.742)]  # Trockenrisse im Querholz: von x, bis x, auf Höhe y
QUERHOLZ = mit(HOLZ_HELL, grain=lambda p: HOLZ_HELL.grain(p[:, [1, 0, 2]]) - sum(np.sin(np.pi * np.clip((p[:, 0] - a) / (b - a), 0, 1)) * np.exp(-((p[:, 1] - y - 0.008 * np.sin(p[:, 0] * 9 + y * 50)) / 0.007) ** 2) for a, b, y in RISSE) - 0.6 * np.clip((p[:, 0] - 0.95) / 0.03, 0, 1))  # das Stirnholz am Ende dunkler
KLASSEN["symbol"] = ("#12245e", "#2855b0", "#5a95f0")


# --- Die drei Motive als Modell. einfach = für 48 und 64: weniger Teile, größere Flächen ---------------------------------

def feuerstein(einfach=False):
    """Zugeschlagene Knolle mit Kreiderinde, an der Schlagkante springen Funken weg."""
    u = [(-0.16, -0.98), (-0.50, -0.74), (-0.66, -0.30), (-0.60, 0.16), (-0.36, 0.62), (0.02, 1.04), (0.32, 0.72), (0.56, 0.24), (0.62, -0.28), (0.44, -0.72), (0.14, -0.98)]
    a = r.abschlaege(u, [(0.0, -0.92), (0.12, -0.35), (-0.06, 0.20), (0.02, 0.96)], 0.62, 0.52 if einfach else 0.40, 0.08, 7 if einfach else 21)
    rinde = common(uneven(grow(a, 0.05), lambda p: waves(p, 0.30, 4), 0.03), plate([(-0.9, -1.2), (-0.10, -1.2), (-0.20, -0.74), (-0.38, -0.52), (-0.36, -0.26), (-0.49, -0.04), (-0.45, 0.18), (-0.57, 0.36), (-0.9, 0.4)], 2, 0.01))
    return [(a, KLINGE), (rinde, KREIDE)], dict(yaw=-10, pitch=8, roll=-24), dict(fuelle=0.78, mitte=(-0.10, -0.05))


def turm(einfach=False):
    """Gedrungener Wehrturm aus Bruchstein, warmes Licht im Tor, darüber die blaue Fahne."""
    reihe, stein = (0.34, 0.56) if einfach else (0.25, 0.40)
    def mauer(p):
        h = 1 + 0.10 * np.clip(-(p[:, 1] + 0.2), 0, 1); q = p.copy(); q[:, 0] /= h; q[:, 2] /= h; d = box((0, -0.35, 0), (0.50, 0.65, 0.50), 0.03)(q); i = np.nonzero(np.abs(d) < 0.08)[0]
        if len(i):
            s = q[i]; w = np.where(np.abs(s[:, 0]) > np.abs(s[:, 2]), s[:, 2], s[:, 0]); y = (s[:, 1] + 1.0) / reihe; lage = np.floor(y); x = (w + 0.5 + 0.5 * stein * (lage % 2) + 0.07 * np.sin(lage * 5)) / stein
            fuge = np.minimum(np.minimum(y - lage, 1 - y + lage) * reihe, np.minimum(x - np.floor(x), 1 - x + np.floor(x)) * stein); d[i] += 0.035 * np.clip(1 - fuge / 0.03, 0, 1) ** 0.7
        return d * 0.9
    zinnen = [box((x, 0.56, z), (0.155, 0.13, 0.155), 0.03) for x in (-0.47, 0, 0.47) for z in (-0.47, 0, 0.47) if x or z]
    krone = cut(union(box((0, 0.36, 0), (0.64, 0.10, 0.64), 0.03), *zinnen), box((0, 0.58, 0), (0.42, 0.14, 0.42), 0.01))
    tor = union(box((0, -0.76, 0.55), (0.20, 0.24, 0.30), 0.01), cylinder((0, -0.52, 0.2), (0, -0.52, 0.9), 0.20))
    dreh = lambda teil: turn(teil, yaw=-32)  # den Turm selbst drehen statt der Kamera, sonst steht er schief
    def fahne(p): q = p.copy(); q[:, 2] -= 0.10 * np.clip(q[:, 0] / 0.9, 0, 1) ** 0.6 * np.sin(q[:, 0] * 7 + 0.5); return plate([(0.0, 1.34), (0.30, 1.37), (0.60, 1.30), (0.96, 1.36), (0.76, 1.08), (0.96, 0.80), (0.60, 0.80), (0.30, 0.86), (0.0, 0.83)], 0.05, 0.02)(q) * 0.6
    return [(dreh(cut(mauer, tor)), STEIN_GRAU), (dreh(krone), STEIN_GRAU), (dreh(box((0, -0.68, 0.34), (0.23, 0.36, 0.02), 0.005)), mit(GLUT, glow=1.0)), (rod((0, 0.3, 0), (0, 1.40, 0), 0.045), HOLZ_DUNKEL), (fahne, TUCH)], dict(yaw=0, pitch=16, roll=0), dict(fuelle=0.94)


PFEIL = [(0.0, 0.70), (0.13, 0.50), (0.28, 0.23), (0.44, -0.08), (0.55, -0.36), (0.50, -0.43), (0.35, -0.31), (0.22, -0.215), (0.15, -0.245), (0.14, -0.34), (0.15, -0.60),
         (-0.15, -0.60), (-0.14, -0.34), (-0.155, -0.25), (-0.23, -0.22), (-0.36, -0.32), (-0.51, -0.43), (-0.55, -0.35), (-0.45, -0.07), (-0.29, 0.24), (-0.13, 0.49)]
LINKS = [(0.17, 0.12, 20), (0.38, 0.16, 6), (0.62, 0.19, -24), (0.88, 0.14, -10)]  # Abschläge: Lage auf der Schneide (0 Spitze, 1 Widerhaken), halbe Breite, Drehung in Grad
RECHTS = [(0.20, 0.14, -16), (0.46, 0.19, 20), (0.70, 0.15, -10), (0.90, 0.12, 4)]
TUCHRAND = [(-0.79, 0.86), (0.79, 0.86), (0.79, -0.98), (0.41, -0.66), (0.0, -1.06), (-0.41, -0.66), (-0.79, -0.98)]


def geschlagen(umriss, schneiden, tief, steil=0.85):
    """Spitze aus Feuerstein: ein Dach mit einem Grat, an den Schneiden wenige große, muschelig gebogene Mulden herausgeschlagen. schneiden: [(Punkte von der Spitze zum Widerhaken, Abschläge), …]"""
    o = type("Fein", (Outline,), {"GRID": 1600})(umriss); weit = np.linspace(0, 0.5, 101); mulden = []  # feiner als sonst, sonst laufen Strahlen aus den Achseln
    for punkte, orte in schneiden:
        s = np.array(punkte); l = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(s, axis=0).T))])
        for t, breit, dreh in orte:
            x, y = (np.interp(t * l[-1], l, s[:, i]) for i in (0, 1)); m = -np.array([o(x + np.array([0.01]), np.array([y]))[0] - o(x - np.array([0.01]), np.array([y]))[0], o(np.array([x]), y + np.array([0.01]))[0] - o(np.array([x]), y - np.array([0.01]))[0]]); m /= np.hypot(*m)
            lang = weit[np.argmax(-o(x + m[0] * weit, y + m[1] * weit))] * np.hypot(1, steil); k = np.sqrt(1 - (1 - tief / 0.10) ** 2); w = np.radians(dreh)  # lang: von der Schneide den Hang hinauf bis zum Grat
            hang, oben = _unit(_vec((*m, steil))), _unit(_vec((*-m * steil, 1))); quer = np.cross(hang, oben); a, b = quer * np.cos(w) - hang * np.sin(w), hang * np.cos(w) + quer * np.sin(w); r_ = (breit / k, max(0.72 * lang, breit) / k, 0.10)
            mulden.append((_vec((x, y, 0)) + b * lang * 0.52 + oben * (0.10 - tief), np.stack([a, b, oben]) / _vec(r_)[:, None], min(r_)))
    def dach(p): d = o(p[:, 0], p[:, 1]); return np.maximum((np.abs(p[:, 2]) + d * steil) / np.hypot(1, steil), d)
    return lambda p: -melt(0.003, lambda q: -dach(q), lambda q: np.min([(_norm((q - c) @ m.T) - 1) * k for c, m, k in mulden], 0))(p)


def banner(einfach=False):
    """Blaues Banner am Querholz, darauf gebunden eine Pfeilspitze aus Feuerstein: ein Volk und womit es anfängt."""
    def falten(p): x, y = p[:, 0], p[:, 1]; return 0.5 + 0.5 * np.sin(x * (7.4 - 1.2 * np.clip((0.8 - y) / 1.7, 0, 1)) + 0.5 * np.sin(y * 2.1 + x) + 2.2)
    def tuch(p): q = p.copy(); q[:, 2] -= (0.03 + 0.13 * np.clip((0.8 - q[:, 1]) / 1.7, 0, 1)) * (falten(q) - 0.5); return plate_(q) * 0.7
    plate_, saum = plate(TUCHRAND, 0.05, 0.02), Outline(TUCHRAND)
    def bemalt(p):  # Falten, Webkante und Naht; unter dem Holz liegt Schatten
        d = -saum(p[:, 0], p[:, 1]); v = 0.5 + 0.40 * (falten(p) - 0.5) + 0.12 * (1 - np.clip(np.abs(d - 0.035) / 0.03, 0, 1)) - 0.22 * np.clip((p[:, 1] - 0.50) / 0.18, 0, 1)
        return v if einfach else v - 0.15 * np.clip(1 - np.abs(d - 0.088) / 0.014, 0, 1)
    balken = cylinder((-1.0, 0.80, 0), (1.0, 0.80, 0), 0.128, 0.112, 0.03); dick = 0.060 if einfach else 0.042
    enden = union(*[lash(balken, (x, 0.80, 0), (1, 0, 0), dick, 2 if einfach else 3, seed=i) for i, x in enumerate((-0.84, 0.84))])
    lage = lambda teil: move(scale(teil, 0.94), (0, -0.07, 0.22)); mitte = (0, -0.51, 0.22)
    links, rechts = [PFEIL[0], *PFEIL[:16:-1]], PFEIL[:5]
    spitze = near(lage(geschlagen(PFEIL, [(links, LINKS[1:3] if einfach else LINKS), (rechts, RECHTS[:2] if einfach else RECHTS)], 0.020 if einfach else 0.028)), (0, 0, 0.22), radius=0.72)
    schaft = cylinder((0, -0.40, 0.22), (0, -0.87, 0.22), 0.080, 0.074, 0.02); bund = lash(lage(box((0, -0.46, 0), (0.150, 0.20, 0.13), 0.06)), mitte, (0, 1, 0), 0.050 if einfach else 0.036, 2 if einfach else 3, strands=24, seed=4)
    def seiten(p): return (0.42 if einfach else 0.38) + (0.18 if einfach else 0.10) * stufe(-p[:, 0], -0.02, 0.02)  # links vom Grat hell, rechts grau; klein stärker, sonst wirkt der Stein stumpf
    return [(tuch, mit(TUCH_BANNER, grain=bemalt, grain_by=0.9)), (balken, QUERHOLZ), (near(enden, (-0.84, 0.8, 0), (0.84, 0.8, 0), 0.24), SCHNUR), (spitze, mit(SPITZE, grain=seiten, grain_by=1.0)), (schaft, HOLZ_HELL), (near(bund, mitte, radius=0.32), SCHNUR)], dict(yaw=0, pitch=6, roll=0), dict(fuelle=0.95)


MOTIVE = {"feuerstein": feuerstein, "turm": turm, "banner": banner}


# --- Kleine Größen: Vielecke in Bildpunkten, gerade Kanten genau auf dem Raster, damit nichts verschwimmt -------------------

def block(x0, y0, x1, y1): return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def funke(a, b, dick, spitz=1.0):
    """Streifen von a nach b, am Ende schmaler."""
    l = np.hypot(b[0] - a[0], b[1] - a[1]); u, v = (b[1] - a[1]) / l / 2, (a[0] - b[0]) / l / 2
    return [(a[0] + u * dick, a[1] + v * dick), (b[0] + u * spitz, b[1] + v * spitz), (b[0] - u * spitz, b[1] - v * spitz), (a[0] - u * dick, a[1] - v * dick)]


NACHT, WEISS, GRAU, DUNKEL, TIEF, RINDE = "#0b1536", "#f8fbfa", "#a9bac6", "#6c8294", "#435669", "#ecd8b4"
ORANGE, GELB = "#ff8a1e", "#ffe88a"
TINTE, BLAU, BLAU_DUNKEL, BLAU_HELL, BLAU_MITTE, BLAU_TIEF = "#121a40", "#3f78e4", "#2a55b8", "#76a5f8", "#2f63cc", "#1f3980"
HOLZ_RAND, HOLZ_RITZE, HOLZ_A, HOLZ_B, HOLZ_C, BAST, BAST_DUNKEL = "#8a5a30", "#5e3a20", "#f0bd72", "#cf9753", "#a8723f", "#f3d6a0", "#a07a48"
STEIN_A, STEIN_B, STEIN_C = "#faf8f1", "#a9b0b7", "#747d88"
FUGE, KALK, KALK_B, FELS, FELS_B = "#221f2b", "#e2ded4", "#b9b4ad", "#85818a", "#625f6b"


def klein_feuerstein(n):
    if n == 16: return [(NACHT, [(8.4, 0.6), (12.5, 5.6), (12.4, 11.4), (8.5, 15.5), (4.2, 15.5), (0.9, 11.4), (1.5, 6)]), (GRAU, [(8.4, 2), (11.4, 6), (11.2, 11), (8, 14.4), (4.6, 14.4), (2, 11), (2.6, 6.6)]),
        (WEISS, [(8.4, 2), (7.4, 8), (2.2, 10), (2.6, 6.6)]), (DUNKEL, [(8.4, 2), (11.4, 6), (11.2, 11), (8.4, 8.4), (7.4, 8)]), (TIEF, [(11.2, 11), (8, 14.4), (7.6, 11), (8.4, 8.4)]),
        (ORANGE, funke((11.6, 4.2), (15, 1.4), 2.2)), (GELB, funke((11.6, 4.2), (13.8, 2.4), 1.5, 0.8)), (ORANGE, block(13, 7, 15, 8)), (ORANGE, funke((9.8, 2), (10.8, 0.2), 1.5, 0.8))]
    if n == 24: return [(NACHT, [(12.6, 1.8), (18, 8.6), (17.8, 16.4), (12.9, 22.6), (6.4, 22.6), (2, 16.8), (2.9, 9.3)]), (GRAU, [(12.6, 3.4), (16.8, 9), (16.6, 16), (12.4, 21.4), (7, 21.4), (3.2, 16.4), (4, 10)]),
        (WEISS, [(12.6, 3.4), (11, 11), (5.4, 12.6), (4, 10)]), (RINDE, [(4, 10), (5.4, 12.6), (5, 15.4), (7, 21.4), (3.2, 16.4)]), (DUNKEL, [(12.6, 3.4), (16.8, 9), (16.6, 16), (13, 12.6), (11, 11)]),
        (TIEF, [(16.6, 16), (12.4, 21.4), (11.4, 17), (13, 12.6)]), ("#cbd7dd", [(11, 11), (13, 12.6), (11.4, 17), (7.6, 15.6), (5.4, 12.6)]), (ORANGE, funke((17, 6.4), (22.4, 2), 3, 1.2)), (GELB, funke((17, 6.4), (20.8, 3.4), 2)),
        (ORANGE, block(19, 10, 23, 12)), (GELB, block(19, 10, 21, 12)), (ORANGE, funke((14.6, 3), (16.2, 0.6), 2))]
    return [(NACHT, [(16.8, 2.6), (23.8, 11.5), (23.6, 21.9), (17.2, 30), (8.8, 30), (3, 22.4), (4.1, 12.7)]), (GRAU, [(16.8, 4.4), (22.4, 12), (22.2, 21.4), (16.6, 28.6), (9.4, 28.6), (4.4, 22), (5.4, 13.4)]),
        (WEISS, [(16.8, 4.4), (14.6, 14.6), (7.4, 16.8), (5.4, 13.4)]), (RINDE, [(5.4, 13.4), (7.4, 16.8), (6.8, 20.6), (9.4, 28.6), (4.4, 22)]), ("#bfa37c", [(6.8, 20.6), (9.4, 28.6), (7, 25.6), (5.6, 22)]),
        (DUNKEL, [(16.8, 4.4), (22.4, 12), (22.2, 21.4), (17.4, 16.8), (14.6, 14.6)]), (TIEF, [(22.2, 21.4), (16.6, 28.6), (15.2, 22.8), (17.4, 16.8)]), ("#d3dde2", [(14.6, 14.6), (17.4, 16.8), (15.2, 22.8), (10, 20.8), (7.4, 16.8)]),
        ("#8ea2b1", [(18.4, 8.2), (22.4, 12), (22.3, 16), (17.4, 16.8)]), (ORANGE, funke((22.6, 8.6), (30, 2.6), 3.8, 1.4)), (GELB, funke((22.6, 8.6), (27.8, 4.4), 2.6, 1.2)), (ORANGE, funke((25.4, 14.8), (31, 14), 2.8, 1.2)),
        (GELB, funke((25.4, 14.8), (28.8, 14.3), 1.7)), (ORANGE, funke((19.4, 4), (21.6, 0.8), 2.6, 1.2)), (GELB, funke((19.4, 4), (20.8, 2), 1.5, 0.8)), (ORANGE, funke((27, 20), (29.6, 21.2), 2))]


def klein_turm(n):
    if n == 16: return [(FUGE, block(7, 0, 8, 6)), (TINTE, [(8, 0), (16, 0), (14, 2.5), (16, 5), (8, 5)]), (BLAU, [(8, 0), (14.6, 0), (13, 2.5), (14.2, 4), (8, 4)]), (BLAU_HELL, block(8, 0, 14, 1)),
        (FUGE, block(0, 4, 14, 10)), (FUGE, block(1, 9, 13, 16)), (KALK, block(1, 5, 4, 9)), (KALK, block(5, 5, 9, 9)), (FELS, block(10, 5, 13, 9)), (KALK, block(1, 7, 9, 9)), (FELS, block(9, 7, 13, 9)),
        (KALK_B, block(2, 10, 8, 16)), (FELS_B, block(8, 10, 12, 16)), (FUGE, block(4, 11, 9, 16)), ("#ffb02e", block(5, 12, 8, 16)), (GELB, block(5, 13, 7, 16))]
    if n == 24: return [(FUGE, block(11, 0, 13, 7)), (HOLZ_B, block(12, 0, 13, 6)), (TINTE, [(13, 0), (24, 0), (21.4, 4), (24, 8), (13, 8)]), (BLAU, [(13, 1), (22.2, 1), (20, 4), (22.2, 7), (13, 7)]), (BLAU_HELL, block(13, 1, 21, 2)), (BLAU_DUNKEL, block(13, 6, 21, 7)),
        (FUGE, block(0, 6, 21, 15)), (FUGE, block(2, 14, 19, 24)), (KALK, block(1, 7, 5, 11)), (KALK, block(7, 7, 13, 11)), (FELS, block(15, 7, 20, 11)), (KALK, block(1, 10, 13, 13)), (FELS, block(13, 10, 20, 13)), (KALK_B, block(1, 13, 13, 14)), (FELS_B, block(13, 13, 20, 14)),
        (KALK_B, block(3, 15, 12, 24)), (FELS_B, block(12, 15, 18, 24)), (FUGE, [(6, 24), (6, 18.6), (8, 16.4), (11, 16.4), (13, 18.6), (13, 24)]), ("#ffb02e", [(7, 24), (7, 19), (8.4, 17.5), (10.6, 17.5), (12, 19), (12, 24)]), (GELB, block(7, 20, 10, 24)),
        ("#8f8a86", block(3, 18, 6, 19)), ("#8f8a86", block(3, 21, 6, 22)), (FUGE, block(14, 19, 18, 20))]
    return [(FUGE, block(14, 0, 17, 9)), (HOLZ_B, block(15, 0, 16, 9)), (TINTE, [(17, 0), (32, 0), (28.6, 5), (32, 10), (17, 10)]), (BLAU, [(17, 1), (30, 1), (27.3, 5), (30, 9), (17, 9)]), (BLAU_HELL, block(17, 1, 29, 2)), (BLAU_DUNKEL, [(17, 7), (28.7, 7), (30, 9), (17, 9)]),
        (FUGE, block(0, 8, 28, 20)), (FUGE, block(3, 19, 25, 32)), (KALK, block(1, 9, 7, 14)), (KALK, block(10, 9, 17, 14)), (FELS, block(20, 9, 27, 14)), (KALK, block(1, 13, 17, 17)), (FELS, block(17, 13, 27, 17)), (KALK_B, block(1, 17, 17, 19)), (FELS_B, block(17, 17, 27, 19)),
        (KALK_B, block(4, 20, 16, 32)), (FELS_B, block(16, 20, 24, 32)), (FUGE, [(8, 32), (8, 25), (10.6, 22), (14.4, 22), (17, 25), (17, 32)]), ("#ffb02e", [(9, 32), (9, 25.4), (11, 23), (14, 23), (16, 25.4), (16, 32)]), (GELB, [(9, 32), (9, 27), (11, 25.6), (13, 27), (13, 32)]),
        ("#8f8a86", block(4, 24, 8, 25)), ("#8f8a86", block(4, 28, 8, 29)), (FUGE, block(18, 24, 24, 25)), (FUGE, block(18, 28, 24, 29)), ("#f6f3ec", block(1, 9, 7, 10)), ("#f6f3ec", block(10, 9, 17, 10))]


def klein_banner(n):
    """Die Außenkante ist mittelhell statt schwarz: So hebt sie sich von einer hellen und von einer dunklen Taskleiste ab."""
    if n == 16:  # kein Umriss um die Spitze und kein Schaft: Hell auf dunklem Blau reicht, mit Schaft sieht sie aus wie eine Rakete oder ein Tannenbaum
        spitze = [(7.4, 5), (8.6, 5), (12, 10), (12, 12), (11, 12), (9, 10), (9, 13), (7, 13), (7, 10), (5, 12), (4, 12), (4, 10)]
        return [(BLAU, [(2, 3), (14, 3), (14, 16), (12.6, 16), (10.5, 13), (8.9, 16), (7.1, 16), (5.5, 13), (3.4, 16), (2, 16)]), (BLAU_DUNKEL, [(3, 3), (13, 3), (13, 14), (11.5, 12), (9.5, 12), (8, 14), (6.5, 12), (4.5, 12), (3, 14)]), (BLAU_TIEF, block(3, 3, 13, 4)),
            (STEIN_A, spitze), ("#c6d0d6", [(8, 5), *spitze[1:7], (8, 13)]), (HOLZ_RAND, block(0, 0, 16, 3)), (HOLZ_A, block(1, 1, 15, 2)), (HOLZ_C, block(1, 2, 15, 3))]
    if n == 24: return [(BLAU, [(3, 4), (21, 4), (21, 24), (19.8, 24), (16, 20), (12.6, 24), (11.4, 24), (8, 20), (4.2, 24), (3, 24)]), (BLAU_MITTE, [(4, 4), (20, 4), (20, 22.4), (16, 18.6), (12, 22.8), (8, 18.6), (4, 22.4)]), (BLAU_DUNKEL, [(17, 4), (20, 4), (20, 22.4), (17, 19.5)]),
        (BLAU_HELL, block(4, 6, 5, 20)), (BLAU_TIEF, block(4, 5, 20, 6)), (TINTE, [(11, 6), (13, 6), (19, 14.4), (19, 17), (16, 17), (14, 15.5), (14, 21), (10, 21), (10, 15.5), (8, 17), (5, 17), (5, 14.4)]),
        (STEIN_A, [(11.4, 7), (12.6, 7), (18, 14.6), (18, 16), (16.6, 16), (13, 13.5), (13, 17), (11, 17), (11, 13.5), (7.4, 16), (6, 16), (6, 14.6)]), (STEIN_B, [(12, 7), (12.6, 7), (18, 14.6), (18, 16), (16.6, 16), (13, 13.5), (13, 17), (12, 17)]),
        (STEIN_C, [(12, 12), (13, 12), (17, 14.9), (18, 16), (16.6, 16), (13, 13.5), (13, 16), (12, 16)]), (HOLZ_A, block(11, 18, 12, 21)), (HOLZ_C, block(12, 18, 13, 21)), (BAST, block(10, 16, 14, 17)), (BAST_DUNKEL, block(10, 17, 14, 18)),
        (HOLZ_RAND, block(0, 0, 24, 5)), (HOLZ_A, block(1, 1, 23, 2)), (HOLZ_B, block(1, 2, 23, 3)), (HOLZ_C, block(1, 3, 23, 4)), *[(f, block(x, 1, x + 1, 4)) for x, f in ((1, BAST), (2, BAST_DUNKEL), (3, BAST), (4, HOLZ_RITZE), (19, HOLZ_RITZE), (20, BAST), (21, BAST_DUNKEL), (22, BAST))]]
    return [(BLAU, [(4, 5), (28, 5), (28, 32), (26.8, 32), (21.5, 26.5), (16.6, 32), (15.4, 32), (10.5, 26.5), (5.2, 32), (4, 32)]), (BLAU_MITTE, [(5, 5), (27, 5), (27, 30.4), (21.5, 24.8), (16, 30.8), (10.5, 24.8), (5, 30.4)]), (BLAU_DUNKEL, [(23, 5), (27, 5), (27, 30.4), (23, 26.3)]),
        (BLAU_HELL, block(5, 8, 6, 28)), (BLAU_TIEF, block(5, 7, 27, 8)), (TINTE, [(15, 8.4), (17, 8.4), (25, 19.4), (25, 23), (21.8, 23), (19.5, 21.2), (19.5, 25), (18, 25), (18, 30), (14, 30), (14, 25), (12.5, 25), (12.5, 21.2), (10.2, 23), (7, 23), (7, 19.4)]),
        (STEIN_A, [(15.3, 10), (16.7, 10), (23.6, 19.8), (23.6, 21.8), (22.2, 21.8), (18, 19), (18, 23), (14, 23), (14, 19), (9.8, 21.8), (8.4, 21.8), (8.4, 19.8)]), (STEIN_B, [(16, 10), (16.7, 10), (23.6, 19.8), (23.6, 21.8), (22.2, 21.8), (18, 19), (18, 23), (16, 23)]),
        (STEIN_C, [(16, 16), (23.6, 19.8), (23.6, 21.8), (22.2, 21.8), (18, 19), (16, 19)]), ("#c9c9c6", [(16, 16), (8.4, 19.8), (8.4, 21.8), (9.8, 21.8), (14, 19), (16, 19)]), (HOLZ_A, block(15, 25, 16, 30)), (HOLZ_C, block(16, 25, 17, 30)), *[(BAST if y % 2 else BAST_DUNKEL, block(13, y, 19, y + 1)) for y in range(21, 25)],
        (HOLZ_RAND, block(0, 0, 32, 7)), ("#f8d596", block(1, 1, 31, 2)), (HOLZ_A, block(1, 2, 31, 3)), (HOLZ_B, block(1, 3, 31, 5)), (HOLZ_C, block(1, 5, 31, 6)), *[(BAST if x % 2 else BAST_DUNKEL, block(x, 1, x + 1, 6)) for x in (*range(1, 7), *range(25, 31))], (HOLZ_RITZE, block(7, 1, 8, 6)), (HOLZ_RITZE, block(24, 1, 25, 6))]


def innen(ecken, x, y):
    """Liegen die Punkte im Vieleck? ImageDraw geht hier nicht, es füllt am linken Rand eine Spalte zu viel."""
    drin = np.zeros(x.shape, bool)
    for (a, b), (c, d) in zip(ecken, ecken[1:] + ecken[:1]): drin ^= ((b > y) != (d > y)) & (x < (c - a) * (y - b) / (d - b + 1e-12) + a)
    return drin


def klein(name, n, fein=16):
    """Von Hand gesetzte Fassung für 16, 24 und 32."""
    bild_ = feld_klein(n, fein) if name == "feuerstein" else Image.new("RGBA", (n * fein, n * fein)); rand = bild_.getchannel("A"); y, x = (np.mgrid[:n * fein, :n * fein] + 0.5) / fein
    for farbe, ecken in globals()["klein_" + name](n):
        m = Image.fromarray((innen(ecken, x, y) * 255).astype(np.uint8))
        lage = Image.new("RGBA", bild_.size, farbe); lage.putalpha(ImageChops.multiply(m, rand) if name == "feuerstein" else m); bild_ = Image.alpha_composite(bild_, lage)
    return verkleinern(bild_, n)


def feld_klein(n, fein):
    m = Image.new("L", (n * fein, n * fein)); ImageDraw.Draw(m).rounded_rectangle((0, 0, n * fein - 1, n * fein - 1), n * fein * 3 // 16, fill=255); v = np.repeat(np.linspace(0, 1, n), fein)[:, None, None]
    f = np.broadcast_to(np.array(rgb("#3767c4")) * (1 - v) + np.array(rgb("#142c68")) * v, (n * fein, n * fein, 3)); b = Image.fromarray((f * 255 + 0.5).astype(np.uint8)).convert("RGBA"); b.putalpha(m); return b


def verkleinern(b, n):
    """Ohne dunkle oder helle Säume: Farbe und Deckung werden zusammen gemittelt."""
    return b.convert("RGBa").resize((n, n), Image.BOX if b.width % n == 0 else Image.LANCZOS).convert("RGBA")


# --- Große Fassungen und Zusammenbau -------------------------------------------------------------------------------------

def gegenstand(name, n, aa=1, einfach=False):
    """Das Motiv allein, ohne Feld, mit Umriss."""
    teile, kamera, lage = MOTIVE[name](einfach); e = einpassen(teile, kamera, lage["fuelle"]); s = 1.12 / e["zoom"]; e["shift"] = tuple(v + m * s for v, m in zip(e["shift"], lage.get("mitte", (0, 0))))
    fest = name == "banner"; roh = photo(teile, None, n, outline=0, shadow=0, aa=aa, cool=1 - fest, **kamera, **e)  # das kühle Kantenlicht macht Holz und Seil am Rand lila
    if fest: return fester_rand(*entwickeln(roh, kante=0, rand_hell=0, kontrast=0.25), (0.020 if einfach else 0.011) * n)
    b = finish(*entwickeln(roh, kontrast=0.25), None, n, 0.024 if einfach else 0.017, 0.12 if einfach else 0.30)
    k = np.arange(n) + 0.5; k = np.clip(np.minimum(k, n - k) / (0.02 * n), 0, 1); b.putalpha(Image.fromarray((np.asarray(b.getchannel("A")) * np.minimum.outer(k, k)).astype(np.uint8)))  # der Schatten läuft vor dem Bildrand aus
    return Image.alpha_composite(b, funken(n)) if name == "feuerstein" else b


def fester_rand(f, a, breit):
    """Überall gleich breiter Rand in der dunklen Eigenfarbe, kein Schatten. Der weiche Saum aus finish() sieht auf heller Leiste aus wie schlecht ausgeschnitten."""
    w = range(-int(breit) - 1, int(breit) + 2); aussen = np.max([np.roll(a, (y, x), (0, 1)) * np.clip(breit + 0.5 - np.hypot(x, y), 0, 1) for y in w for x in w if np.hypot(x, y) < breit + 0.5], 0)
    lab = oklab(np.clip(np.stack([weich(to_srgb(f[..., i]) * a, breit * 1.5) for i in range(3)], -1) / (weich(a, breit * 1.5)[..., None] + 0.02), 0, 1)); lab[..., 0] *= 0.42; lab[..., 1] += 0.25 * np.clip(lab[..., 2], 0, None)  # dunkles Gelb wird sonst oliv
    return finish(f * a[..., None] + to_linear(from_oklab(lab)) * (1 - a[..., None]), aussen, None, len(a), 0, 0)


SPRUNG = [(0.44, 0.50, 0.060, 0.86, 0.84), (0.62, 0.16, 0.046, 0.92, 0.22), (0.20, 0.74, 0.042, 0.34, 0.94), (0.70, -0.16, 0.034, 0.86, -0.24), (0.80, 0.52, 0.026, 0.93, 0.58)]  # Funken: von x, y, Dicke nach x, y


def funken(n):
    """Glühende Splitter, am Stein fast weiß, außen orange."""
    x, y = ebene(n, 1); f = zungen([[(a, b, d), (c, e, d * 0.25)] for a, b, d, c, e in SPRUNG], x, y, 0.002); weg = np.hypot(x - 0.36, y - 0.40)
    c = treppe(("#e8540a", "#ff8a1e", "#ffc24a", "#fff3b8"), np.clip(1.15 - weg * 1.2 + np.clip(-f / 0.05, 0, 1) * 0.35, 0, 1)); a = np.clip(0.5 - f * n / 2, 0, 1); return finish(c, a, None, n, 0.010, 0.0)


def feld_gross(n):
    c, a = feld("symbol", "#7fb2ff", (0.30, 0.34), 0.05, n, 1); x, y = ebene(n, 1); c = schein(c, np.clip(0.06 - zungen([[(p[0], p[1], p[2]), (p[3], p[4], 0.01)] for p in SPRUNG], x, y), 0, 0.06) / 0.06, "#ff8a2e", 0.03, 0.30)
    return Image.fromarray((np.concatenate([to_srgb(np.clip(c, 0, 1)), a[..., None]], -1) * 255 + 0.5).astype(np.uint8), "RGBA")


def fassungen(name, gross):
    """Alle Größen: {Kantenlänge: Bild}. gross = das volle Modell in hoher Auflösung."""
    grund = lambda b: Image.alpha_composite(feld_gross(b.width), b) if name == "feuerstein" else b; voll, kurz = grund(gross), grund(gegenstand(name, 384, 1, True))
    return {n: klein(name, n) if n < 48 else verkleinern(kurz if n < 128 else voll, n) for n in (*GROESSEN, 512)}


def startbild(gross, breit=2560, hoch=1440):
    """Motiv in warmem Schein vor dem Verlauf des Hauptmenüs. Ein festes 8x8-Muster verteilt die Rundung, sonst sieht man im Dunkeln Streifen.
    2560 x 1440, weil die Engine ohne Zwischengrößen verkleinert: Aus 3840 x 2160 würden auf einem 1280er-Bildschirm Treppchen."""
    x, y = np.arange(breit) + 0.5, (np.arange(hoch) + 0.5)[:, None]; oben, unten = np.array(rgb(OBEN)), np.array(rgb(UNTEN)); c = oben + (unten - oben) * (0.5 + (y - hoch / 2) / breit)[..., None]  # nur die Mitte: Im Menü füllt ein quadratischer Verlauf das breite Fenster
    weg = np.hypot(x - breit / 2, (y - hoch / 2) * 1.1) / hoch; c = c + (np.array(rgb("#c9793a")) - c) * (0.34 * np.exp(-(weg / 0.27) ** 2))[..., None]
    m = np.zeros((1, 1))
    for _ in range(3): m = np.block([[4 * m, 4 * m + 2], [4 * m + 3, 4 * m + 1]])
    c = c * 255 + np.tile((m + 0.5) / 64, (hoch // 8, breit // 8))[..., None]; b = Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)); b.paste(gross, ((breit - gross.width) // 2, (hoch - gross.height) // 2), gross); return b


def einbauen(name):
    gross = gegenstand(name, GROSS, 2); alle = fassungen(name, gross); os.makedirs(ORDNER, exist_ok=True); ziel = lambda datei: os.path.join(ORDNER, datei)
    alle[512].save(ziel("icon.png"), optimize=True); alle[256].save(ziel("icon.ico"), sizes=[(n, n) for n in GROESSEN], append_images=[alle[n] for n in GROESSEN]); startbild(gross).save(ziel("splash.png"), optimize=True)
    for d in ("icon.png", "icon.ico", "splash.png"): print(d, os.path.getsize(ziel(d)))


# --- Tafeln zum Ansehen --------------------------------------------------------------------------------------------------

GRUENDE = ("#f3f3f3", "#7a828c", "#202020")  # Taskleiste hell, mittel, dunkel


def tafel(alle):
    """Jede Größe im Original auf drei Gründen, daneben 16, 24 und 32 achtfach."""
    b = Image.new("RGB", (1360, 3 * 284)); z = ImageDraw.Draw(b)
    for i, g in enumerate(GRUENDE):
        z.rectangle((0, i * 284, 1360, i * 284 + 283), g); x = 16
        for n, mal in [(n, 1) for n in GROESSEN[::-1]] + [(16, 8), (24, 8), (32, 8)]: k = alle[n].resize((n * mal, n * mal), Image.NEAREST); b.paste(k, (x, i * 284 + 14), k); x += n * mal + 20
    return b


def blindprobe(alle):
    """Nur 16 und 32, echte Größe und vergrößert, hell und dunkel, ohne Erklärung. alle: Liste der Fassungen in der Reihenfolge A, B, C."""
    from PIL import ImageFont
    b = Image.new("RGB", (3 * 420, 620), "#ffffff"); z = ImageDraw.Draw(b)
    for i, f in enumerate(alle):
        z.text((i * 420 + 210, 14), "ABC"[i], "#111111", ImageFont.load_default(44), "ma")
        for j, g in enumerate((GRUENDE[0], GRUENDE[2])):
            x, y = i * 420 + 10, 80 + j * 268; z.rectangle((x, y, x + 399, y + 259), g)
            for n, mal, px, py in ((16, 1, 24, 24), (32, 1, 16, 60), (16, 8, 72, 66), (32, 6, 206, 34)): k = f[n].resize((n * mal, n * mal), Image.NEAREST); b.paste(k, (x + px, y + py), k)
    return b


if __name__ == "__main__":
    if sys.argv[1:2] == ["--tafeln"]:
        os.makedirs(sys.argv[2], exist_ok=True); alle = {name: fassungen(name, gegenstand(name, GROSS)) for name in MOTIVE}
        for name, f in alle.items(): tafel(f).save(os.path.join(sys.argv[2], f"tafel_{name}.png")); f[512].save(os.path.join(sys.argv[2], f"gross_{name}.png"))
        blindprobe(list(alle.values())).save(os.path.join(sys.argv[2], "blindprobe.png"))
    else: einbauen(sys.argv[1] if len(sys.argv) > 1 else "banner")
