"""Malt, was in den Fenstern von Hand gebaut aussieht: die Platte zum Herstellen (bench mit neun Mulden, bench_small für unterwegs mit vieren) und was aufs
leere Tuch darauf gestickt ist (cloth_mark), das Regal im Lager (rack), die Nische hinter der Figur (niche), die Bühne der Klassenwahl (stage, darüber
stage_light), die Steinplatte des Runentischs (rune_slab), die Fassung für eine Rune (socket), der Stein des Kristallschreins (shrine_slab), Tafel und Brett
der Ziele (goal_card, shelf). Ein Bild je Teil, nur das Regal wird gestreckt; dreifach fein wie alles aus oberflaeche.py.

werkbank.py [ordner/] [name …]   ohne Namen alle, ohne Ordner nach assets/ui/. Wo was liegt, steht in MASSE, dieselben Zahlen stehen in inventory_window.gd,
enchant_window.gd und convert_window.gd.
"""
import functools, os, sys
import numpy as np
from PIL import Image
import faehigkeiten, oberflaeche as o, werkstoffe as w
from hausblatt import S, ink, rauschen
from malkasten import oklab, step, tone
from oberflaeche import BLAU, K, KNIFF, SCHRIFT, SUN, TINTE, Blatt, fase, vieleck

o.TEILE |= {"bench": (464, 176), "bench_small": (464, 176), "niche": (154, 146), "rune_slab": (544, 164), "socket": (60, 60), "stage": (268, 242), "stage_light": (268, 242), "goal_card": (322, 108), "shelf": (328, 20)}
MASSE = {"schale": (84, 79), "feld": (170, 15, 529, 141),  # Runentisch: Mitte der Schale, dunkles Feld links oben bis rechts unten
         "mulde": (37, 33), "schritt": 52, "tuch": (213, 106), "tafel": (263, 10, 452, 162), "schild": (108, 147, 256, 170.5), "nische": (8, 8, 98, 100), "scheibe": (53, 87)}  # Mitte der ersten Mulde, von Mulde zu Mulde, Mitte des Tuchs, Schiefertafel und Schild links oben bis rechts unten
HOLZ, KANTE, EISEN, SPAN, SCHIEFER, LEISTE = (ink(c) for c in ("#a1744a", "#5d3a22", "#6d7787", "#e6c48e", "#2a303a", "#b98d5a"))
STEIN, RUNE, MANA, BRONZE = (ink(c) for c in ("#86817f", "#3fdbe6", "#a06cf5", "#b97b38"))


def lies(stoff, u, v):
    """Bahn an krummen Stellen ablesen, weich zwischen den Bildpunkten. u läuft um, v nicht."""
    hoch, breit = stoff.shape[:2]; u = np.asarray(u, float) % breit; x, y = u.astype(int), np.clip(v, 0, hoch - 2).astype(int); fx, fy = (u - x)[..., None], (np.clip(v, 0, hoch - 2) - y)[..., None]; e = (x + 1) % breit
    return (stoff[y, x] * (1 - fx) + stoff[y, e] * fx) * (1 - fy) + (stoff[y + 1, x] * (1 - fx) + stoff[y + 1, e] * fx) * fy


def welle(r, laenge, weite, kraft):
    """Von Hand gesägt: Die Kante wandert alle paar Punkte ein wenig."""
    x = np.arange(-weite, laenge + 2 * weite, weite); y = r.normal(size=len(x)) * kraft; return lambda s: np.interp(s, x, y)


def bohle(b, x0, y0, x1, y1, farbe, seed, ab, gedreht):
    """Eine Bohle der Platte: Maserung wie an den Häusern, nur größer, dazu eine Fase und zwei Nägel an jedem Ende."""
    r = np.random.default_rng(seed); oben, unten = welle(r, b.b, 38, 0.45), welle(r, b.b, 38, 0.45); links, rechts = welle(r, b.h, 9, 0.5), welle(r, b.h, 9, 0.5); bei = b.bei(0, y0 - 3, b.b, y1 + 3); X, Y = b.X[bei], b.Y[bei]
    ecke = lambda ex, ey: 2.2 - np.minimum(np.abs(X - ex), 9) - np.minimum(np.abs(Y - ey), 9)  # gekappte Ecken
    d = np.maximum(np.maximum(y0 + oben(X) - Y, Y - y1 - unten(X)), np.maximum(x0 + links(Y) - X, X - x1 - rechts(Y))); d = np.maximum.reduce([d, ecke(x0, y0), ecke(x1, y0), ecke(x0, y1), ecke(x1, y1)])
    stoff = o.bahn("stange"); hoch, breit = stoff.shape[:2]; v = np.clip((Y - y0) / (y1 - y0), 0, 1) * (hoch - 2); v = hoch - 2 - v if gedreht else v
    maser = lies(stoff, X * K / 1.75 + ab, v); b.auf(d - 1.0, TINTE, 1, 1, bei); b.auf(d, farbe, 1, 1, bei); m = np.clip(0.5 - d * K, 0, 1)[..., None]; b.lab[bei] += maser * 1.2 * m
    b.ton((d < 0) * (0.5 - (Y - y0) / (y1 - y0)), 0.7, bei); gy, gx = np.gradient(d); licht = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); b.ton(np.clip(0.5 + np.minimum(-d, 1.3 + d) * K, 0, 1), np.where(licht > 0, licht * 1.9, licht * 1.9), bei)
    for x in (x0 + 6.0, x1 - 6.0): nagel(b, x + r.normal() * 0.5, (y0 + y1) / 2 + r.normal() * 5, r)


def nagel(b, x, y, r):
    q = r.uniform(1.9, 2.3); bei = b.bei(x - 6, y - 6, x + 6, y + 6); u, v = b.X[bei] - x, b.Y[bei] - y; b.auf(np.hypot(u - 0.5, v - 0.8) - q - 0.7, TINTE, 0.5, 5, bei); b.auf(np.hypot(u, v) - q - 0.55, TINTE, 1, 1, bei)
    b.auf(np.hypot(u, v) - q, S(EISEN, -1.6), 1, 1, bei); b.auf(np.hypot(u + 0.45, v + 0.5) - q * 0.62, S(EISEN, 1.0), 1, 1, bei); b.auf(np.hypot(u + 0.8, v + 0.9) - 0.42, S(EISEN, 4.2), 1, 1, bei)


def mulde(b, x, y, seed):
    """Ausgestochene Mulde: links oben fällt Schatten hinein, rechts unten fängt die Wand das Licht. Jede ist anders rund und trägt andere Spuren vom Hohleisen."""
    r = np.random.default_rng(seed); bei = b.bei(x - 27, y - 27, x + 27, y + 27); u, v = b.X[bei] - x, b.Y[bei] - y; q, w_ = np.hypot(u, v), np.arctan2(v, u); a = r.random(3) * 6.28; rund = 22.9 + 0.32 * np.sin(2 * w_ + a[0]) + 0.24 * np.sin(3 * w_ + a[1]) + 0.14 * np.sin(5 * w_ + a[2]); d = q - rund
    licht = (u * SUN[0] + v * SUN[1]) / (q + 1e-6); rand = np.clip(0.5 - (np.abs(d - 0.45) - 0.75) * K / 1.5, 0, 1); b.ton(rand * np.clip(-licht, 0, 1), 3.4, bei); b.ton(rand * np.clip(licht, 0, 1), -1.6, bei)
    b.auf(d + 0.35, S(HOLZ, -5.6), 1, 1.5, bei); n = rauschen(*u.shape, 3, 3, seed)[: u.shape[0], : u.shape[1]] - 0.5; tief = d + 1.3; lage = np.clip(-licht * (q / rund), -1, 1) + n * 0.28
    boden = np.interp(lage, [-1.0, -0.50, -0.42, 0.10, 0.18, 0.52, 0.60, 0.86, 0.94], [-6.4, -5.9, -5.2, -5.0, -4.3, -4.0, -3.1, -2.7, -1.8]); b.auf(tief, S(HOLZ, boden), 1, 1.5, bei); wand = step(q / rund, 0.70, 0.79) * (tief < 0); b.ton(wand * np.clip(-licht, 0, 1), 1.7, bei); b.ton(wand * np.clip(licht, 0, 1), -1.3, bei); alt = b.d; b.d = np.full_like(alt, 9.0); b.d[bei] = tief + 0.8
    for k in range(7):  # kurze Schnitte, sie folgen der Rundung
        g, e = r.uniform(0, 6.28), r.uniform(8, 19); lang = r.uniform(5, 9); s = np.cos(g) * SUN[0] + np.sin(g) * SUN[1]; b.strich(x + np.cos(g) * e, y + np.sin(g) * e, lang, r.uniform(0.8, 1.5), 90 - np.degrees(g), (0.9 if s < 0 else -0.8), 0.9, bend=0.10, belly=0.4, root=0.2, tip=1.8)
    b.d = alt


def stopfen(b, x, y, seed):
    """Ein Holzstopfen steckt im Loch: Unterwegs ist es zu, an der Werkbank zieht man ihn heraus. Stirnholz mit Jahresringen und einem Riss, ringsum die dunkle Fuge, links oben Licht auf der Fase."""
    r = np.random.default_rng(seed); bei = b.bei(x - 27, y - 27, x + 27, y + 27); u, v = b.X[bei] - x, b.Y[bei] - y; q, w_ = np.hypot(u, v), np.arctan2(v, u); a = r.random(4) * 6.28; licht = (u * SUN[0] + v * SUN[1]) / (q + 1e-6)
    d = q - 21.4 - 0.3 * np.sin(2 * w_ + a[0]) - 0.22 * np.sin(3 * w_ + a[1]); farbe = tone(ink("#976640"), r.normal() * 0.012); b.ton(np.clip(1 - np.abs(d - 0.8) / 1.6, 0, 1) * np.clip(-licht, 0, 1), 1.6, bei); b.auf(d, TINTE, 1, 1, bei); b.auf(d + 1.3, farbe, 1, 1, bei)
    kern = np.hypot(u - 4.5 * np.cos(a[2]), v - 4.5 * np.sin(a[2])) * (1 + 0.035 * np.sin(3 * w_ + a[3])); ring = 2.2
    while ring < 26: b.ton(np.clip(0.5 - (np.abs(kern - ring) - 0.3) * K, 0, 1) * (d < -3.2), -1.0, bei); ring += r.uniform(2.6, 4.0)
    b.ton(np.clip(0.5 + np.minimum(-d - 1.3, 3.7 + d) * K, 0, 1), licht * 2.4, bei); alt = b.d; b.d = np.full_like(alt, 9.0); b.d[bei] = d + 3.4; g = a[3]
    b.strich(x + 4.5 * np.cos(a[2]) + 7 * np.cos(g), y + 4.5 * np.sin(a[2]) + 7 * np.sin(g), 15, 1.5, 90 - np.degrees(g), S(farbe, -4.2), 0.9, belly=0.35, root=1.2, tip=1.8); b.d = alt


def napf_tuch(b, x, y, halb=34.5):
    """Darauf landet, was fertig ist: ein Tuch in der Farbe des Fensterkopfs, mit demselben hellen Saum."""
    r = np.random.default_rng(31); g = np.radians(-3.5); pts = []
    for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):  # je Seite ein Eck und zwei Punkte dazwischen, leicht eingezogen
        nx, ny = (-sy, sx) if sx * sy > 0 else (-sy, sx); nx, ny = {(-1, -1): (1, 0), (1, -1): (0, 1), (1, 1): (-1, 0), (-1, 1): (0, -1)}[(sx, sy)]
        pts += [(sx * halb * r.uniform(0.98, 1.03), sy * halb * r.uniform(0.98, 1.03))] + [(sx * halb + nx * t * 2 * halb - (sx if nx == 0 else 0) * z, sy * halb + ny * t * 2 * halb - (sy if ny == 0 else 0) * z) for t, z in ((0.3, r.uniform(0.4, 1.6)), (0.7, r.uniform(0.4, 1.6)))]
    c, s = np.cos(g), np.sin(g); pts = [(x + px * c - py * s, y + px * s + py * c) for px, py in pts]; bei = b.bei(x - 42, y - 42, x + 44, y + 46); teil = lambda **kw: vieleck_in(b, bei, pts, 1.6, **kw)
    b.auf(teil(dx=1.4, dy=2.4), TINTE, 0.55, 14, bei); d = teil(); b.auf(d - 0.95, KNIFF, 1, 1, bei); b.auf(d, BLAU, 1, 1, bei); u, v = b.X[bei] - x, b.Y[bei] - y; b.ton((d < 0) * np.clip(-(u + v) / 100, -0.5, 0.5), 1.0, bei)
    alt = b.d; b.d = np.full_like(alt, 9.0); b.d[bei] = d
    for fx, fy, w_, lang, breit, k in ((-20, -22, -38, 34, 5.0, 0.9), (22, 20, 140, 32, 4.6, 0.9), (24, -20, 218, 30, 4.2, 0.8), (-22, 22, 36, 30, 4.4, 0.8), (0, -26, -82, 20, 3.4, 0.7), (-4, 27, 84, 18, 3.2, 0.7)):  # Falten laufen aus den Ecken zur Mitte
        b.strich(x + fx + breit * 0.3, y + fy + breit * 0.3, lang, breit, w_, -1.2 * k, belly=0.2, root=0.8, tip=1.3); b.strich(x + fx - breit * 0.25, y + fy - breit * 0.25, lang * 0.9, breit * 0.55, w_, 1.25 * k, belly=0.2, root=0.8, tip=1.3)
    b.auf(np.abs(d + 4.1) - 1.45, S(BLAU, -2.4), 1, 1, bei, True); b.auf(np.abs(d + 4.1) - 0.95, SCHRIFT, 1, 1, bei, True); gy, gx = np.gradient(d); l = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); b.ton(np.clip(0.5 + np.minimum(-d, 0.9 + d) * K, 0, 1), l * 1.6, bei); b.d = alt


def vieleck_in(b, bei, pts, r=0.0, dx=0.0, dy=0.0):
    """vieleck() nur im Ausschnitt: Über die ganze Platte dauert es zu lange."""
    klein = Blatt.__new__(Blatt); klein.X, klein.Y = b.X[bei], b.Y[bei]; return vieleck(klein, pts, r, dx, dy)


def legen(b, bild, x, y, breit):
    """Ein fertiges Bild aus dem Studio auf die Platte legen, mit Schlagschatten. x, y: seine Mitte, breit: so breit ist, was man davon sieht."""
    bild = bild.crop(bild.getbbox()); hoch = breit * bild.height / bild.width; q = np.asarray(bild.resize((round(breit * K), round(hoch * K)), 1), float) / 255; h, l = q.shape[:2]; y0, x0 = int((y - hoch / 2) * K), int((x - breit / 2) * K); a = q[..., 3]
    for dx, dy, k in ((2.4, 3.4, 0.22), (1.8, 2.6, 0.24), (1.2, 1.8, 0.26)):  # drei Lagen: innen dunkel, außen weich
        f = b.lab[y0 + round(dy * K):, x0 + round(dx * K):][:h, :l]; f += (S(TINTE, 0.5) - f) * (a * k)[: f.shape[0], : f.shape[1], None]
    g = b.lab[y0:y0 + h, x0:x0 + l]; g += (oklab(q[..., :3]) - g) * a[..., None]


def span(b, x, y, gross, windung, dreh):
    """Hobelspan: ein Band, das sich einrollt. Außen hell, wo es sich nach innen wölbt im Schatten."""
    t = np.linspace(0, 1, 240); w_ = np.radians(dreh) + t * windung * 2 * np.pi; q = gross * (1 - 0.78 * t); px, py = x + q * np.cos(w_), y + q * np.sin(w_) * 0.82; bei = b.bei(x - gross - 6, y - gross - 6, x + gross + 7, y + gross + 8); u, v = b.X[bei], b.Y[bei]
    weg = np.hypot(u[..., None] - px, v[..., None] - py); k = weg.argmin(-1); nah = weg.min(-1); breit = np.interp(t, [0, 0.12, 0.7, 1], [0.4, 1.9, 1.5, 0.7])[k]; d = nah - breit; schatten = np.hypot(u[..., None] - px - 0.9, v[..., None] - py - 1.4).min(-1) - breit
    b.auf(schatten - 0.6, TINTE, 0.5, 6, bei); b.auf(d - 0.75, S(TINTE, 0.8), 1, 1, bei); innen = np.hypot(u - x, v - y) - q[k] * 0.93; licht = -(np.cos(w_) * SUN[0] + np.sin(w_) * SUN[1])[k]; b.auf(d, S(SPAN, np.where(innen < 0, -2.6, -0.3) + licht * 1.1), 1, 1, bei)


def tafel(b, x0, y0, x1, y1):
    """Schiefertafel im Holzrahmen: Hier steht, was das Rezept braucht. Kühl und dunkel, damit die Schrift gut zu lesen ist."""
    r = np.random.default_rng(41); bei = b.bei(x0 - 6, y0 - 6, x1 + 9, y1 + 11); X, Y = b.X[bei], b.Y[bei]; kasten = lambda e, dx=0.0, dy=0.0: np.maximum(np.maximum(x0 + e - X + dx, X - dx - x1 + e), np.maximum(y0 + e - Y + dy, Y - dy - y1 + e))
    b.auf(kasten(1, 1.8, 3.0), TINTE, 0.55, 16, bei); b.auf(kasten(4.2), SCHIEFER, 1, 1, bei); alt = b.d; b.d = np.full_like(alt, 9.0); b.d[bei] = kasten(5)
    for k in range(9): b.strich(r.uniform(x0 + 20, x1 - 20), r.uniform(y0 + 12, y1 - 12), r.uniform(50, 120), r.uniform(7, 15), r.normal() * 9 + 8, (0.55, -0.45, 0.4)[k % 3], 0.8, bend=r.normal() * 0.04, belly=0.5, root=0.3, tip=1.6)  # weggewischte Kreide
    for dx, dy, k in ((1.6, 2.2, -1.5), (3.4, 4.6, -0.8)): b.ton(np.clip(0.5 + np.maximum(x0 + 5.6 + dx - X, y0 + 5.6 + dy - Y) * K / 5, 0, 1) * (kasten(5) < 0), k, bei)  # Schatten des Rahmens
    b.d = alt; stoff = o.bahn("stange"); hoch, breit = stoff.shape[:2]
    for i, (ax, ay, bx, by, quer) in enumerate(((x0, y0 + 3.2, x0 + 6.0, y1 - 3.2, 1), (x1 - 6.0, y0 + 3.2, x1, y1 - 3.2, 1), (x0 - 1.6, y0, x1 + 1.6, y0 + 6.0, 0), (x0 - 1.6, y1 - 6.0, x1 + 1.6, y1, 0))):  # vier Leisten, die liegenden über den stehenden
        e = welle(r, 200, 23, 0.22); s = Y - y0 if quer else X - x0; d = np.maximum(np.maximum(ax - X + (e(s) if quer else 0), X - bx + (e(s + 90) if quer else 0)), np.maximum(ay - Y + (0 if quer else e(s)), Y - by + (0 if quer else e(s + 90)))); farbe = tone(LEISTE, (0.0, -0.015, 0.012, -0.02)[i])
        maser = lies(stoff, (Y if quer else X) * K / 1.3 + 310 * i, np.clip(((X - ax) if quer else (Y - ay)) / 6.0, 0, 1) * 60 + 20 + 30 * i); b.auf(d - 0.9, TINTE, 1, 1, bei); b.auf(d, farbe, 1, 1, bei); b.lab[bei] += maser * np.clip(0.5 - d * K, 0, 1)[..., None]
        gy, gx = np.gradient(d); l = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); b.ton(np.clip(0.5 + np.minimum(-d, 1.0 + d) * K, 0, 1), l * 1.9, bei)
    for x, y in ((x0 + 3, y0 + 3), (x1 - 3, y0 + 3), (x0 + 3, y1 - 3), (x1 - 3, y1 - 3)): bej = b.bei(x - 4, y - 4, x + 4, y + 4); u, v = b.X[bej] - x, b.Y[bej] - y; b.auf(np.hypot(u, v) - 1.5, S(LEISTE, -4.5), 1, 1, bej); b.auf(np.hypot(u + 0.15, v + 0.2) - 1.0, S(LEISTE, -1.8), 1, 1, bej)  # Holzstifte


@functools.lru_cache
def hammer():
    """Der Hammer der Baumeister (faehigkeiten.py), hingelegt. Beide Platten nehmen denselben, er kostet am meisten Zeit."""
    return w.bild(faehigkeiten.hammer(), "faehigkeit", None, 444, 2, 0.022, 0.0, 0.96, dict(yaw=0, pitch=0, roll=78))


def schild(b, x0, y0, x1, y1):
    """Ein Brettchen, unten quer über den Eckstopfen genagelt: links steht die Werkbank darauf, rechts bleibt Platz für die Schrift. Dort sind alle neun Mulden offen."""
    pts = [(x0 + 1.4, y0 + 1.6), (x0 + 60, y0 + 0.9), (x1 - 1.0, y0), (x1, y0 + 2.0), (x1 - 0.7, y1 - 1.4), (x1 - 2.4, y1), (x0 + 70, y1 + 0.7), (x0 + 1.0, y1 + 1.2), (x0, y1 - 0.8), (x0 + 0.6, y0 + 4)]; bei = b.bei(x0 - 5, y0 - 5, x1 + 7, y1 + 8); X, Y = b.X[bei], b.Y[bei]
    b.auf(vieleck_in(b, bei, pts, 0.6, 1.4, 2.2), TINTE, 0.55, 9, bei); d = vieleck_in(b, bei, pts, 0.6); b.auf(d - 0.95, TINTE, 1, 1, bei); b.auf(d, tone(LEISTE, 0.01), 1, 1, bei); stoff = o.bahn("stange"); b.lab[bei] += lies(stoff, X * K / 1.6 + 700, np.clip((Y - y0) / (y1 - y0), 0, 1) * (stoff.shape[0] - 2)) * 0.7 * np.clip(0.5 - d * K, 0, 1)[..., None]
    gy, gx = np.gradient(d); b.ton(np.clip(0.5 + np.minimum(-d, 1.2 + d) * K, 0, 1), (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9) * 2.0, bei); r = np.random.default_rng(3); nagel(b, x1 - 4.4, (y0 + y1) / 2, r)
    legen(b, Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/icons/buildings/workbench.png")), x0 + 17, y1 - 20.5, 31)


def platte(b, zahl):
    """Drei Bohlen, vorn sieht man ihre Dicke. zahl: so viele Mulden je Seite sind offen, in den anderen steckt ein Stopfen."""
    vorn = vieleck_in(b, np.s_[:, :], [(1.6, 150), (462.4, 150), (462.8, 172.6), (460.6, 174.8), (3.4, 174.8), (1.2, 172.6)]); b.auf(vorn - 0.95, TINTE); b.auf(vorn, KANTE); b.ton(np.clip(1 - (b.Y - 168.6) / 2.2, 0, 1) * (vorn < 0) * (b.Y > 168.0), -2.4)
    for seed, y0, y1, ab, gedreht, k in ((11, 1.4, 56.6, 130, False, 0.006), (12, 57.2, 113.4, 1130, True, -0.014), (13, 114.0, 168.6, 660, False, 0.012)): bohle(b, 1.8 + seed % 2, y0, 462.4 - seed % 3 * 0.8, y1, tone(HOLZ, k), seed, ab, gedreht)
    (x, y), schritt = MASSE["mulde"], MASSE["schritt"]
    for i in range(9): (mulde if max(i % 3, i // 3) < zahl else stopfen)(b, x + schritt * (i % 3), y + schritt * (i // 3), 60 + i)
    napf_tuch(b, *MASSE["tuch"]); tafel(b, *MASSE["tafel"]); [span(b, *ort) for ort in ((253, 64, 4.4, 1.0, 120), *((181, 157, 6.5, 1.2, 200), (194, 161, 4.6, 0.95, 20), (246, 157, 5.6, -1.15, 330)) * (zahl == 3))]
    legen(b, hammer(), 214, 36, 70)


def bench(b): platte(b, 3)
def bench_small(b): platte(b, 2); schild(b, *MASSE["schild"])


def cloth_mark(b):
    """Aufs leere Tuch gestickt: der Umriss einer Spitzhacke. So sieht man, dass hier liegt, was fertig ist, und hält das Tuch nicht für einen Knopf."""
    r = np.random.default_rng(7); bogen = lambda x0, y0, mx, my, x1, y1: [((1 - t) ** 2 * x0 + 2 * t * (1 - t) * mx + t * t * x1, (1 - t) ** 2 * y0 + 2 * t * (1 - t) * my + t * t * y1) for t in np.linspace(0, 1, 14)]
    um = np.array([(-3, 26), (-3, -8)] + bogen(-3, -8, -14, -8, -23, 1.5) + bogen(-23, 1.5, -16, -19, 0, -19) + bogen(0, -19, 16, -19, 23, 1.5) + bogen(23, 1.5, 14, -8, 3, -8) + [(3, 26), (-3, 26)]); g = np.radians(41.5)  # aufrecht um den Ursprung, dann gekippt
    um = um @ np.array([[np.cos(g), np.sin(g)], [-np.sin(g), np.cos(g)]]) + (33.5, 38); weg = np.r_[0, np.cumsum(np.hypot(*np.diff(um, axis=0).T))]; stiche = round(weg[-1] / 4.9)
    for s in (np.arange(stiche) + 0.5) * weg[-1] / stiche:
        an, ab = (np.array([np.interp(q, weg, um[:, i]) for i in (0, 1)]) for q in (s - 1.7, s + 1.7)); w_ = np.arctan2(*(ab - an)[::-1]) + r.normal() * 0.07; u, v = b.X - (an + ab)[0] / 2, b.Y - (an + ab)[1] / 2; c, q = np.cos(w_), np.sin(w_)
        faden = lambda dx, dy, halb, dick: np.hypot(np.maximum(np.abs((u - dx) * c + (v - dy) * q) - halb, 0), (v - dy) * c - (u - dx) * q) - dick
        b.auf(faden(0.5, 0.8, 1.5, 0.75), S(BLAU, -3.4), 0.5, 1.5); b.auf(faden(0, 0, 1.4, 0.64), SCHRIFT, 0.62)


def rack(b):
    """Ein Fach im Regal des Lagers: dunkle Rückwand zwischen zwei Pfosten, unten das Brett, auf dem die Sachen stehen. Seine Stirn trägt die Zahlen, dort ist es ruhig."""
    X, Y = b.X, b.Y; oben, stirn, unten = 53.5, 58.0, b.h - 1.2; pfosten = 4.6
    wand = o.schnitt(b, 1.2, 1.2, b.b - 1.2, b.h - 4, 1.2, 5); b.auf(wand - 0.9, TINTE); b.auf(wand, ink("#20170f")); innen = lambda dx, dy: np.clip(0.5 + np.maximum(1.2 + pfosten + dx - X, 1.2 + dy - Y) * K / 5, 0, 1)
    for dx, dy, k in ((2.0, 3.0, -0.9), (4.5, 7.0, -0.7)): b.ton(innen(dx, dy) * (wand < 0), k)  # Schatten von links oben
    b.ton(step(Y, oben - 20, oben) * (wand < 0), 0.9)
    for x0, seed in ((1.2, 3), (b.b - 1.2 - pfosten, 4)):  # Pfosten: hochkant, Licht links
        d = np.maximum(np.maximum(x0 - X, X - x0 - pfosten), np.maximum(1.2 - Y, Y - b.h + 4)); b.auf(d - 0.8, TINTE, 1, 1, nur=True); b.auf(d, ink("#7f5434")); b.ton(np.clip(0.5 - (np.abs(X - x0 - 0.8) - 0.55) * K, 0, 1) * (d < 0), 1.9); b.ton(np.clip(0.5 - (np.abs(X - x0 - pfosten + 0.7) - 0.6) * K, 0, 1) * (d < 0), -1.7)
        b.ton(np.clip(0.5 - (np.abs(X - x0 - 2.6 - 0.25 * np.sin(Y / 9 + seed)) - 0.25) * K, 0, 1) * (d < 0), -1.0)
    x0, x1 = 0.9, b.b - 0.9; ganz = vieleck(b, [(x0 + 1.5, oben), (x1 - 1.1, oben), (x1, oben + 1.4), (x1 - 0.2, unten - 1.9), (x1 - 1.8, unten), (x0 + 1.3, unten), (x0, unten - 1.5), (x0 + 0.2, oben + 1.2)]); b.auf(ganz - 0.9, TINTE); b.auf(ganz, ink("#74492a")); b.d = ganz
    b.lab += (ink("#c08f5a") - b.lab) * np.clip(0.5 - (Y - stirn) * K / 1.2, 0, 1)[..., None] * (ganz < 0)[..., None]; b.ton(np.clip(0.5 - (np.abs(Y - oben - 0.9) - 0.5) * K, 0, 1) * (ganz < 0), -1.6); b.ton(np.clip(0.5 - (np.abs(Y - stirn + 0.5) - 0.45) * K, 0, 1) * (ganz < 0), 1.5)  # Oberseite: hinten Schatten der Wand, vorn helle Kante
    b.ton(np.clip(1 - (Y - stirn) / 3.0, 0, 1) * (Y > stirn) * (ganz < 0), -1.2); b.ton(np.clip(1 - (unten - Y) / 2.0, 0, 1) * (ganz < 0), -1.8)
    for k, (y, dick, stufe) in enumerate(((3.2, 0.7, -1.0), (5.0, 0.5, 0.6), (17.6, 0.6, -0.9), (19.0, 0.5, 0.6), (20.6, 0.6, -0.8))): o.faser(b, stirn + y, dick, stufe, 60 + k)
    for x in (4.6, b.b - 4.6): nagel(b, x, stirn + 11.2, np.random.default_rng(9))
    b.strecken()


o.TEILE |= {"cloth_mark": (72, 72), "rack": (64, 82, 16, 20, 16, 32)}


def wand(b, i, grenzen):
    """Bretterwand in der Fläche i. grenzen: Dort stoßen die stehenden Bretter aneinander."""
    x, y = b.X, b.Y; stoff = o.bahn("stange"); hoch = stoff.shape[0]
    for k in range(len(grenzen) - 1):
        l, e = grenzen[k], grenzen[k + 1]; m = (x >= l) & (x < e) & (i < 0); b.lab += lies(stoff, y * K / 1.5 + 420 * k, np.clip((x - l) / (e - l), 0, 1) * (hoch - 2)) * 0.85 * m[..., None]; b.ton(m, (0.3, -0.4, 0.2, -0.2, 0.4)[k])
        if k: b.ton((np.abs(x - l) < 0.7) & (i < 0), -3.2); b.ton((np.abs(x - l - 1.1) < 0.45) & (i < 0), 1.1)


def scheibe(b, sx, sy, rx, ry, dick):
    """Tritt aus einer Baumscheibe, schräg von oben gesehen."""
    x, y = b.X, b.Y; oval = lambda my, r=1.0: (lambda q: (q - 1) * q / (np.hypot((x - sx) / (rx * r) ** 2, (y - my) / (ry * r) ** 2) + 1e-9))(np.hypot((x - sx) / (rx * r), (y - my) / (ry * r))); rinde = np.minimum(oval(sy + dick), np.maximum(np.abs(x - sx) - rx, np.maximum(sy - y, y - sy - dick)))
    b.auf(oval(sy + dick + 2.4, 1.05), TINTE, 0.5, 14, nur=True); b.auf(np.minimum(rinde, oval(sy)) - 1.0, TINTE, nur=True); b.auf(rinde, ink("#6b4428"), nur=True); b.ton((rinde < 0) * (1 - 2 * step(x, sx - rx * 34 / 42, sx + rx * 36 / 42)), 1.3); b.auf(oval(sy), ink("#b98d5a"), nur=True)
    q = np.hypot((x - sx) / rx, (y - sy) / ry); w_ = np.arctan2((y - sy) / ry, (x - sx) / rx); b.ton((q < 1) & (np.abs((q + 0.02 * np.sin(3 * w_ + 1)) * 4.4 % 1 - 0.5) < 0.09) & (q > 0.12), -1.5); b.ton((q < 1) & (q > 0.93), 1.4); b.auf(oval(sy + 0.8, 0.62), S(TINTE, 0.5), 0.42, 26, nur=True)  # Jahresringe, Schatten dessen, was darauf steht


def niche(b):
    """Nische hinter der Figur: dunkle Bretter, von links oben fällt Licht herein, unten ein Tritt aus einer Baumscheibe."""
    x, y = b.X, b.Y; d = o.schnitt(b, 0.9, 0.9, b.b - 0.9, b.h - 0.9, 2.2, 21); i = o.schnitt(b, 3.0, 3.0, b.b - 3.0, b.h - 3.0, 1.6, 22); b.auf(d - 0.8, TINTE, 0.85); b.auf(d, o.RAND); fase(b, d, 2.0, 1.5, -1.9); b.auf(i, ink("#3a2a20")); b.d = i; wand(b, i, [3, 32, 61, 93, 122, 151])
    kegel = np.clip(1 - ((x - 46 - y * 0.14) / (32 + y * 0.18)) ** 2, 0, 1) * np.clip(1.15 - y / 190, 0, 1); b.ton(step(kegel, 0.10, 0.75) * (i < 0), 3.0); b.ton((i < 0) * step(y, 104, 146), -1.4); b.ton(np.clip(1 - np.minimum((x - 3) / 7, (y - 3) / 8), 0, 1) ** 1.5 * (i < 0), -2.2)
    scheibe(b, 60.0, 128.0, 42.0, 9.0, 6.0)


def goal_card(b):
    """Das nächste Ziel einer Gruppe: eine Tafel in demselben goldenen Beschlag wie „Aufsteigen“. Links eine Nische, in die Licht fällt, darin die Baumscheibe
    für das, was zu holen ist; rechts glattes dunkles Holz für die Schrift."""
    x, y = b.X, b.Y; d = o.schnitt(b, 1, 1, b.b - 1, b.h - 1, 2.6, 11); b.auf(d - 0.95, TINTE); b.auf(d, ink("#302318")); stoff = o.bahn("stange"); hoch = stoff.shape[0]
    b.lab += lies(stoff, x * K / 2.2 + 700, np.clip(y / b.h, 0, 1) * (hoch - 2)) * 0.13 * (d < 0)[..., None]; b.ton((d < 0) * np.clip(1 - (x - 100) / 130, 0, 1), 0.9)  # hinter der Schrift nur ein Hauch von Maserung
    x0, y0, x1, y1 = MASSE["nische"]; i = vieleck(b, [(x0 + 2, y0), (x1 - 1.5, y0 + 0.3), (x1, y0 + 2), (x1 - 0.2, y1 - 1.6), (x1 - 2, y1), (x0 + 1.6, y1 - 0.2), (x0, y1 - 2), (x0 + 0.2, y0 + 1.8)])
    b.auf(np.abs(i - 0.9) - 0.9, ink("#8a6234"), nur=True); b.ton((np.abs(i - 0.9) < 0.9) * np.where(x + y * 0.9 < 100, 1.8, -1.6), 1.0); b.auf(i, ink("#4a3322")); b.d = i; wand(b, i, [x0, x0 + 23, x0 + 45, x0 + 71, x1])
    kegel = np.clip(1 - ((x - x0 - 38 - (y - y0) * 0.12) / (24 + (y - y0) * 0.2)) ** 2, 0, 1); b.lab += (ink("#d9a24e") - b.lab) * (step(kegel, 0.0, 0.9) * (i < 0) * 0.42)[..., None]; b.ton((i < 0) * step(y, y1 - 26, y1), -1.2)
    for dx, dy, k in ((1.6, 2.2, -1.9), (3.6, 4.8, -1.2)): b.ton(np.clip(0.5 + np.maximum(x0 + dx - x, y0 + dy - y) * K / 5, 0, 1) * (i < 0), k)
    cx, cy = MASSE["scheibe"]; scheibe(b, cx, cy, 33.0, 6.4, 4.4); b.d = d; o.beschlag(b, d, 0.0)


def shelf(b):
    """Regalbrett für die Ziele: oben der helle Streifen, auf dem die Bilder stehen, vorn die gesägte Kante mit ihrer Maserung, darunter der Schatten."""
    r = np.random.default_rng(71); x, y = b.X, b.Y; stoff = o.bahn("stange"); hoch = stoff.shape[0]; w1, w2 = welle(r, b.b, 34, 0.28), welle(r, b.b, 27, 0.34); vorn, unten = 5.6, 12.6
    b.auf(np.maximum(np.abs(x - b.b / 2) - b.b / 2 + 6, np.maximum(8 - y, y - unten - 2.4)), TINTE, 0.6, 20)
    flach = vieleck(b, [(4.6, 1.6), (b.b - 4.8, 1.4), (b.b - 1.4, vorn + 1), (1.3, vorn + 1)], 0.2); stirn = np.maximum(np.maximum(1.3 + 0.25 * np.sin(y) - x, x - b.b + 1.4), np.maximum(vorn + w1(x) - y, y - unten - w2(x)))
    b.auf(np.minimum(flach, stirn) - 0.95, TINTE); b.auf(flach, ink("#b58550")); b.auf(stirn, ink("#80582f"))
    b.lab += lies(stoff, x * K / 2.0 + 260, np.clip((y - 1.5) / (vorn - 1.5), 0, 1) * hoch * 0.4) * 0.7 * ((flach < 0) & (stirn > 0))[..., None]; b.lab += lies(stoff, x * K / 1.75 + 1300, np.clip((y - vorn) / (unten - vorn), 0, 1) * (hoch - 2)) * 1.1 * (stirn < 0)[..., None]
    b.ton((np.abs(y - vorn - w1(x) - 0.65) < 0.6) & (stirn < 0), 2.3); b.ton((stirn < 0) * step(y, unten - 2.4, unten), -1.5); b.ton((flach < 0) & (y < 2.9), -1.0)
    for m in (9.0, b.b - 9.5): nagel(b, m, (vorn + unten) / 2 + 0.3, r)


def stage(b, licht=False):
    """Bühne hinter einer Klasse (FigureView, Klassenwahl): Bretterwand, Dielen und dieselbe Baumscheibe wie in der Nische. Fluchtpunkt und Maße gehören zur
    Kamera dort (EYE, FAR_BACK). Breiter als die Kachel, damit sie auch auf der niedrigen Seite reicht. licht: statt des Bilds nur, was der farbige
    Schein von hinten dazutut, grau; das Spiel legt es in der Farbe der Klasse darüber."""
    x, y = b.X, b.Y; mx, auge, wand = b.b / 2, 140.0, 199.0; r = np.random.default_rng(31); b.auf(np.full_like(x, -9.0), ink("#33241b")); stoff = o.bahn("stange"); hoch = stoff.shape[0]
    grenzen = np.cumsum([-6, 31, 27, 34, 29, 32, 26, 33, 30, 34]); oben = y < wand
    for k in range(len(grenzen) - 1):  # Wand: stehende Bretter, jedes anders gemasert und getönt
        l, e = grenzen[k], grenzen[k + 1]; m = (x >= l) & (x < e) & oben; b.lab += lies(stoff, y * K / 1.5 + 420 * k + 90, np.clip((x - l) / (e - l), 0, 1) * (hoch - 2)) * 0.8 * m[..., None]; b.ton(m, (0.3, -0.5, 0.2, -0.3, 0.5, -0.1)[k % 6]); kante = x - l - 0.25 * np.sin(y / 23 + k * 2)
        b.ton((np.abs(kante) < 0.8) & oben, -3.6); b.ton((np.abs(kante - 1.3) < 0.5) & oben, 1.2)
    tiefe = np.maximum(y - auge, 1.0); quer = (x - mx) / tiefe * 59.0 + mx  # Dielen laufen auf den Fluchtpunkt zu
    for k in range(-8, 9):
        l = mx + k * 17.5 + 6; m = (quer >= l) & (quer < l + 17.5) & ~oben; b.lab += lies(stoff, 9000 / tiefe * K + 390 * k, np.clip((quer - l) / 17.5, 0, 1) * (hoch - 2)) * 0.7 * m[..., None]; b.ton(m, (0.4, -0.3, 0.1)[k % 3]); b.ton((np.abs(quer - l) < 0.55) & ~oben, -3.2)
    b.ton(~oben, 0.9); b.ton(np.exp(-np.maximum(wand - y, 0) / 7) * oben, -2.0); b.ton(np.exp(-np.maximum(y - wand, 0) / 6) * ~oben, -2.6); b.auf(np.abs(y - wand) - 0.7, TINTE, 0.9)
    maser = b.lab[..., 0] / np.median(b.lab[..., 0])  # was die Maserung vom Schein verschluckt
    b.ton(np.clip((np.hypot((x - mx) / 105, (y - 118) / 150) - 0.45) / 0.75, 0, 1), -2.6)
    sx, sy, rx, ry, dick = mx, 212.0, 49.0, 11.0, 10.0; oval = lambda my, q_=1.0: (lambda q: (q - 1) * q / (np.hypot((x - sx) / (rx * q_) ** 2, (y - my) / (ry * q_) ** 2) + 1e-9))(np.hypot((x - sx) / (rx * q_), (y - my) / (ry * q_))); rinde = np.minimum(oval(sy + dick), np.maximum(np.abs(x - sx) - rx, np.maximum(sy - y, y - sy - dick)))
    b.auf(oval(sy + dick + 2.5, 1.12), TINTE, 0.62, 40); b.auf(np.minimum(rinde, oval(sy)) - 1.0, TINTE); b.auf(rinde, ink("#6b4428")); b.ton((rinde < 0) * (1 - 2 * step(x, sx - 40, sx + 42)), 1.5)
    for k in range(13):  # Rinde: kurze Furchen
        w_ = np.radians(r.uniform(12, 168)); px, py = sx - np.cos(w_) * rx, sy + np.sin(w_) * ry; b.d = rinde; b.strich(px, py + dick * r.uniform(0.35, 0.75), r.uniform(3, 7), r.uniform(0.7, 1.3), 90 + r.normal() * 7, -2.4, 1.0)
    b.auf(oval(sy), ink("#b98d5a")); q, w_ = np.hypot((x - sx) / rx, (y - sy) / ry), np.arctan2((y - sy) / ry, (x - sx) / rx); b.ton((q < 1) & (np.abs((q + 0.02 * np.sin(3 * w_ + 1)) * 5.4 % 1 - 0.5) < 0.09) & (q > 0.12), -1.4); b.ton((q < 1) & (q > 0.94), 1.6)
    b.ton((q < 1) * step(x, sx - 10, sx + 48), -1.5); b.auf(oval(sy + 0.6, 0.66), S(TINTE, 0.5), 0.5, 30, nur=True)
    if licht:
        scheibe = np.minimum(rinde, oval(sy)) < 0.5; halo = np.exp(-((x - mx) / 62) ** 2 - ((y - 112) / 88) ** 2) * oben * np.clip(maser, 0.4, 1.6) ** 1.6 * 0.62
        boden = np.exp(-((x - mx) / 74) ** 2) * np.exp(-np.abs(y - wand) / 16) * ~oben * np.clip(maser, 0.4, 1.6) * 0.42 * ~scheibe
        rand = np.exp(-((x - mx) / 46) ** 2) * np.clip(1 - (y - (sy - ry)) / 13, 0, 1) ** 2 * (q < 1) * (y < sy + 2) * 0.55
        g = np.clip(halo + boden + rand, 0, 1); b.lab[...] = oklab(np.repeat(g[..., None], 3, -1)); b.a[...] = 1


def stage_light(b): stage(b, True)


def rinne(b, x0, y0, x1, y1, dick=1.5, licht=1.0, glut=RUNE):
    """In den Stein geschlagen und mit Licht gefüllt, wie auf dem Runentisch draußen: dunkle Kerbe, unten rechts eine helle Lippe, darin Türkis."""
    lang, w_ = np.hypot(x1 - x0, y1 - y0), -np.degrees(np.arctan2(y1 - y0, x1 - x0)); x, y = (x0 + x1) / 2, (y0 + y1) / 2; art = dict(belly=0.5, root=0.75, tip=3.0)
    b.strich(x + 0.7, y + 0.8, lang + dick * 1.2, dick * 2.1, w_, 2.2, **art); b.strich(x, y, lang + dick * 1.4, dick * 2.1, w_, S(STEIN, -5.5), 0.95, **art)
    b.strich(x, y, lang + dick * 0.5, dick * 1.15, w_, S(glut, -1.2 + licht), 1.0, **art); b.strich(x - 0.1, y - 0.15, lang * 0.8, dick * 0.5, w_, S(glut, 2.4 + licht), 0.9, **art)


ZEICHEN = (  # eigene Zeichen, aus geraden Schlägen: je Zeichen Striche (quer, hoch) von -1 bis 1
    ((0, -1, 0, 1), (0, -1, 0.8, -0.3)), ((-0.7, 1, 0, -1), (0, -1, 0.7, 1), (-0.35, 0.2, 0.35, 0.2)), ((-0.6, -1, -0.6, 1), (-0.6, 0, 0.6, -1), (-0.6, 0, 0.6, 1)), ((0, -1, 0.75, 0), (0.75, 0, 0, 1), (0, 1, -0.75, 0), (-0.75, 0, 0, -1)),
    ((0, 1, 0, -1), (-0.7, -0.2, 0, -1), (0.7, -0.2, 0, -1)), ((-0.6, -1, 0.6, 0), (0.6, 0, -0.6, 1)), ((-0.6, -1, -0.6, 1), (0.6, -1, 0.6, 1), (-0.6, -0.3, 0.6, 0.3)), ((0, -1, 0, 1), (-0.7, 0.4, 0.7, -0.4)), ((-0.7, 0.9, 0, 0), (0.7, 0.9, 0, 0), (0, 0, 0, -1)))


def steinplatte(b, r, um, vorn, risse):
    """Grauer Stein mit gebrochenem Rand um: Bruchflächen, zur Mitte hin fast glatt. Darunter (vorn) sieht man seine Dicke."""
    X, Y = b.X, b.Y; oben = max(y for _, y in um); v = vieleck(b, vorn, 0.5); unten = max(y for _, y in vorn); b.auf(v - 0.95, TINTE); b.auf(v, tone(STEIN, -0.17, 1.6, -60)); b.ton((v < 0) * step(Y, unten - 1.0, unten - 4.0), 0.9)
    d = vieleck(b, um, 0.4); b.auf(d - 0.9, TINTE); b.auf(d, STEIN); m = np.clip(0.5 - d * K, 0, 1); b.d = d
    p = np.array([(x, y) for x in np.linspace(8, b.b - 8, 13) for y in (4, oben / 2 + 0.25, oben - 4.5)]) + r.normal(size=(39, 2)) * (12, 9); weit = np.stack([np.hypot((X - x) * 0.8, Y - y) for x, y in p]); nr = weit.argmin(0); q = np.sort(weit, 0)[:2]; rand = (q[1] - q[0]) / 2; lage = np.clip(r.normal(size=39), -1.5, 1.5); ruhe = 0.35 + 0.65 * step(-d, 30, 8)
    b.ton(m * ruhe, 0.75 * lage[nr]); b.ton(m * ruhe * np.clip(0.5 - (rand - 0.35) * K / 3, 0, 1), -1.0); b.ton(m * ruhe * np.clip(0.5 - (np.abs(rand - 1.1) - 0.4) * K / 3, 0, 1), 0.9)
    b.ton(m * (0.5 - (X / b.b * 0.6 + Y / b.h * 0.4)), 1.6); fase(b, d, 3.0, 2.3, -2.4)
    for x, y, lang, dick, w_, bend in risse: b.riss(x, y, lang, dick, w_, STEIN, bend=bend, belly=0.3, root=0.6, tip=1.6)


def kreis(b, cx, cy, radius, dick):
    """Mit dem Zirkel in den Stein gerissen."""
    u, v = b.X - cx, b.Y - cy; weg, w_ = np.hypot(u, v), np.arctan2(v, u); licht = (u * SUN[0] + v * SUN[1]) / (weg + 1e-6); k = weg - radius - 0.25 * np.sin(3 * w_ + radius) - 0.15 * np.sin(7 * w_)
    b.ton(np.clip(0.5 - (np.abs(k + licht * 0.9) - dick * 0.8) * K / 1.5, 0, 1), 1.7); b.auf(np.abs(k) - dick, S(STEIN, -5.0), 1, 1.5, nur=True)


def schale(b, cx, cy, radius, glut):
    """Ausgehöhlt wie die Mulden der Werkbank, nur flacher; aus ihrer Mitte kommt etwas Licht in der Farbe glut."""
    u, v = b.X - cx, b.Y - cy; weg, w_ = np.hypot(u, v), np.arctan2(v, u); licht = (u * SUN[0] + v * SUN[1]) / (weg + 1e-6)
    rund = radius + 0.35 * np.sin(2 * w_ + 1) + 0.25 * np.sin(5 * w_); e = weg - rund; saum = np.clip(0.5 - (np.abs(e - 0.4) - 0.9) * K / 1.5, 0, 1); b.ton(saum * np.clip(-licht, 0, 1), 3.4); b.ton(saum * np.clip(licht, 0, 1), -1.8); b.auf(e + 0.4, S(STEIN, -7.0), 1, 1.5, nur=True); n = rauschen(*u.shape, 4, 14, 5) - 0.5
    boden = np.interp(np.clip(-licht * (weg / rund), -1, 1) + n * 0.25, [-1.0, -0.62, -0.54, -0.05, 0.04, 0.48, 0.56, 0.84, 0.92], [-7.4, -7.0, -6.3, -6.1, -5.5, -5.2, -4.5, -4.2, -3.2]); b.auf(e + 1.3, S(STEIN, boden), 1, 1.5, nur=True); b.lab += (S(glut, -3.2) - b.lab) * (np.exp(-(weg / (radius - 17.2)) ** 2) * 0.42)[..., None]


def schriftfeld(b, r, x0, y0, x1, y1):
    """Glatt geschliffen und dunkel, der Rand gemeißelt: Hier steht, was es heißt."""
    X, Y = b.X, b.Y; ecken = [(x0 + 7, y0), (x1 - 9, y0 + 0.4), (x1, y0 + 8), (x1 - 0.3, y1 - 9), (x1 - 8, y1), (x0 + 9, y1 - 0.3), (x0, y1 - 8), (x0 + 0.4, y0 + 9)]; f = vieleck(b, ecken, 0.6); gy, gx = np.gradient(f); l = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); kante = np.clip(0.5 - (np.abs(f - 0.9) - 1.3) * K, 0, 1); b.ton(kante, np.where(l < 0, -l * 2.6, -l * 2.2)); b.auf(f, SCHIEFER, 1, 1); b.d = f
    for k in range(8): b.strich(r.uniform(x0 + 30, x1 - 30), r.uniform(y0 + 12, y1 - 12), r.uniform(70, 150), r.uniform(8, 18), r.normal() * 7 + 6, (0.5, -0.45, 0.35)[k % 3], 0.8, bend=r.normal() * 0.03, belly=0.5, root=0.3, tip=1.6)
    b.ton((f < 0) * np.clip(0.5 - (np.minimum(X - x0, Y - y0) - 3.4) * K / 14, 0, 1), -1.7); b.ton((f < 0) * np.clip(0.5 - (np.abs(f + 1.0) - 0.45) * K / 2, 0, 1) * (l < -0.2), 1.6)


def rune_slab(b):
    """Die Platte des Runentischs: grauer Stein mit gebrochenem Rand, links die Schale für das gewählte Stück in einem Ring aus Zeichen, rechts ein glattes dunkles Feld für die Schrift."""
    r = np.random.default_rng(83); X, Y = b.X, b.Y; oben, unten = 155.5, 163.0
    um = [(5.5, 2.2), (62, 1.0), (118, 2.4), (127, 5.2), (139, 1.6), (246, 1.1), (330, 2.2), (402, 1.0), (411, 3.8), (424, 1.4), (533, 1.3), (541.5, 7.4), (542.8, 52), (540.4, 60), (542.9, 71), (542.4, 146), (536, oben), (470, oben - 0.6), (458, oben - 3.4), (446, oben - 0.4), (300, oben), (196, oben - 0.8), (187, oben - 3.6), (171, oben - 0.2), (12, oben), (1.6, 147), (1.0, 96), (3.6, 88), (1.2, 78), (1.4, 9.5)]
    steinplatte(b, r, um, [(1.6, 140), (542.4, 140), (541.8, unten - 5), (536, unten - 0.2), (300, unten), (188, unten - 0.6), (12, unten - 0.3), (2.2, unten - 6)],
                ((133, 11, 22, 1.2, -118, 0.10), (142, 23, 13, 0.9, -62, -0.08), (408, 8, 13, 1.1, -96, 0.1), (536, 63, 14, 1.0, 176, 0.1), (182, 150, 13, 1.1, 84, -0.1), (8, 90, 13, 1.1, 8, 0.12), (454, 149, 11, 1.0, 98, 0.1))); stein = b.d
    cx, cy = MASSE["schale"]; u, v = X - cx, Y - cy; weg = np.hypot(u, v)
    for radius, dick in ((71.5, 1.1), (47.6, 0.9)): kreis(b, cx, cy, radius, dick)  # dazwischen die Zeichen
    ring = np.clip(0.5 - (np.abs(weg - 59.6) - 11.0) * K / 6, 0, 1); b.ton(ring, -0.9)
    schein = np.zeros_like(X); orte = [(i * 2 * np.pi / 14 - 1.126 + r.normal() * 0.03, ZEICHEN[(i * 4) % 9]) for i in range(14)]
    for a, _ in orte: schein = np.maximum(schein, np.exp(-(np.hypot(u - np.cos(a) * 59.6, v - np.sin(a) * 59.6) / 8.5) ** 2))
    b.lab += (S(RUNE, -1.0) - b.lab) * (schein * ring * 0.34)[..., None]
    for a, zeichen in orte:
        c, s = np.cos(a), np.sin(a); ort = lambda q_, h: (cx + c * (59.6 - h * 5.4) - s * q_ * 5.0, cy + s * (59.6 - h * 5.4) + c * q_ * 5.0)
        for x0, y0, x1, y1 in zeichen: rinne(b, *ort(x0, y0), *ort(x1, y1), 1.25)
    schale(b, cx, cy, 44.2, RUNE); schriftfeld(b, r, *MASSE["feld"])
    b.d = stein; rinne(b, 157.5, cy, 169, cy, 1.3); [rinne(b, *a, 1.2) for a in ((153.6, cy, 157.4, cy - 4.4), (157.4, cy - 4.4, 161.2, cy), (161.2, cy, 157.4, cy + 4.4), (157.4, cy + 4.4, 153.6, cy))]


def shrine_slab(b):
    """Der Opferstein des Kristallschreins: links die Schale für den Kristall, rechts die für das Mana. Sein Licht läuft durch eine Rinne hinüber und wird dabei violett.
    Unter jeder Schale ein Schriftfeld."""
    r = np.random.default_rng(29); X, Y = b.X, b.Y; oben, unten = 187.5, 195.0; (lx, y), (rx, _) = MASSE["becken"]
    um = [(8.5, 1.4), (150, 2.2), (161, 5.0), (174, 1.8), (246, 1.0), (318, 2.4), (390, 1.2), (489, 1.8), (498.4, 9.5), (499, 70), (496.4, 79), (498.8, 91), (498.4, 176), (491, oben), (372, oben - 0.4), (358, oben - 3.6), (345, oben - 0.6), (212, oben), (118, oben - 0.8), (9, oben), (1.4, 178), (1.0, 122), (3.8, 113), (1.2, 101), (1.6, 8.4)]
    steinplatte(b, r, um, [(1.4, 168), (498.4, 168), (497.8, unten - 6), (491, unten - 0.2), (260, unten), (120, unten - 0.6), (10, unten - 0.3), (2.0, unten - 7)],
                ((167, 11, 20, 1.2, -64, 0.10), (176, 22, 12, 0.9, -112, -0.08), (493, 82, 16, 1.0, 172, 0.1), (353, 182, 13, 1.1, 102, -0.1), (9, 111, 14, 1.1, -10, 0.12), (232, 180, 10, 0.9, 80, 0.1))); stein = b.d
    for cx, glut in ((lx, RUNE), (rx, MANA)):
        weg = np.hypot(X - cx, Y - y); b.ton(np.clip(0.5 - (np.abs(weg - 53.0) - 4.4) * K / 6, 0, 1), -0.8)
        for radius, dick in ((58.2, 1.1), (49.0, 0.9)): kreis(b, cx, y, radius, dick)
        for i in range(20):  # Kerben im Ring, sie zeigen zur Mitte
            a = i * np.pi / 10 + 0.157 + r.normal() * 0.02; rinne(b, cx + np.cos(a) * 56.3, y + np.sin(a) * 56.3, cx + np.cos(a) * 51.2, y + np.sin(a) * 51.2, 1.3, 0.0, glut)
        schriftfeld(b, r, cx - 93, 129, cx + 93, 182); b.d = stein
    farbe = lambda x: S(RUNE, -0.3) + (S(MANA, -0.1) - S(RUNE, -0.3)) * step(x, lx + 85, rx - 90)[..., None]  # wird unterwegs zu Mana
    x0, x1 = lx + 40.0, rx - 80.0; mitte = y + 0.9 * np.sin((X - x0) / 17) + 0.5 * np.sin((X - x0) / 6.3 + 1); halb = 4.4 + 0.45 * np.sin((X - x0) / 9 + 2) + 2.4 * step(X, lx + 66, lx + 50)  # an der Schale weiter, wie ein Ausguss
    lauf = np.maximum(np.maximum(x0 - X, X - x1), np.abs(Y - mitte) - halb); d = np.minimum(lauf, vieleck(b, [(x1 - 7, y - 14.5), (x1 + 4, y - 8.5), (x1 + 16.5, y + 0.4), (x1 + 3, y + 9), (x1 - 6.2, y + 14.8), (x1 - 2, y)], 0.8))
    gy, gx = np.gradient(d); licht = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); saum = np.clip(0.5 - (np.abs(d - 1.7) - 1.0) * K / 1.5, 0, 1)
    b.lab += (farbe(X) - b.lab) * (np.exp(-(np.maximum(d, 0) / 8) ** 2) * (d > 0) * 0.22)[..., None]; b.ton(saum * np.clip(-licht, 0, 1), 3.2); b.ton(saum * np.clip(licht, 0, 1), -1.8); b.auf(d - 0.9, S(STEIN, -7.0), 1, 1.5, nur=True)
    fluss = np.clip(0.5 - (d + 0.7) * K / 1.5, 0, 1)[..., None]; b.lab += (farbe(X) - b.lab) * fluss; b.ton(fluss[..., 0] * step(d, -2.4, -0.7) * np.clip(licht, 0, 1), -2.2); b.lab[..., 0] += fluss[..., 0] * 0.13 * step(-d, 1.2, 3.6); b.d = d + 1.3
    for k in range(10): b.strich(x0 + 24 + k * (x1 - x0 - 22) / 9.4, y + (-1.3, 1.2, 0.1)[k % 3], r.uniform(9, 17), r.uniform(1.0, 1.7), r.normal() * 6, 2.0, 0.8, bend=r.normal() * 0.1, belly=0.5, root=0.3, tip=1.6)  # Strähnen in der Strömung
    b.d = stein; schale(b, lx, y, 46.0, RUNE); schale(b, rx, y, 46.0, MANA)


MASSE["becken"] = ((105, 64), (395, 64)); o.TEILE["shrine_slab"] = (500, 196)  # Mitte der beiden Schalen


def socket(b):
    """Fassung für eine Rune: ein Ring aus Bronze mit vier Krallen, darin ein dunkles Loch. Leer sieht man die gerissene Raute, voll liegt der Runenstein darin."""
    X, Y = b.X - 30, b.Y - 30; weg, w_ = np.hypot(X, Y), np.arctan2(Y, X); licht = (X * SUN[0] + Y * SUN[1]) / (weg + 1e-6); welle_ = 0.22 * np.sin(3 * w_ + 1) + 0.16 * np.sin(8 * w_)
    kralle = np.min([np.maximum(np.abs(X * np.cos(a) + Y * np.sin(a) - 24.6) - 4.2, np.abs(-X * np.sin(a) + Y * np.cos(a)) - 3.6 + 0.22 * (24.6 - X * np.cos(a) - Y * np.sin(a))) for a in np.radians((45, 135, 225, 315))], 0)
    ring = np.abs(weg - 24.4 - welle_) - 2.6; b.auf(np.minimum(ring, kralle) - 1.0, TINTE); b.auf(weg - 23.4, ink("#12151c")); b.auf(ring, S(BRONZE, np.interp(licht * np.sign(weg - 24.4) * np.clip(np.abs(weg - 24.4) / 1.6, 0, 1), [-1, -0.45, -0.3, 0.3, 0.5, 1], [-3.4, -2.6, -0.6, 0.0, 2.2, 3.4])))
    b.auf(kralle - 0.7, S(BRONZE, -5.0), nur=True); b.auf(kralle, S(BRONZE, 0.8)); gy, gx = np.gradient(kralle); l = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); b.ton(np.clip(0.5 + np.minimum(-kralle, 0.9 + kralle) * K, 0, 1), l * 2.6)
    loch = weg - 21.6; b.auf(loch, S(SCHIEFER, np.interp(-licht * weg / 21.6, [-1, -0.5, -0.4, 0.4, 0.5, 1], [-3.6, -3.2, -2.5, -2.2, -1.6, -1.1]))); b.d = loch
    for x0, y0, x1, y1 in ((0, -10, 8, 0), (8, 0, 0, 10), (0, 10, -8, 0), (-8, 0, 0, -10)):
        lang, g = np.hypot(x1 - x0, y1 - y0), -np.degrees(np.arctan2(y1 - y0, x1 - x0)); b.strich(30 + (x0 + x1) / 2 + 0.6, 30 + (y0 + y1) / 2 + 0.7, lang, 1.7, g, 4.2, root=0.7, tip=3.0); b.strich(30 + (x0 + x1) / 2, 30 + (y0 + y1) / 2, lang, 1.5, g, S(SCHIEFER, -4.5), root=0.7, tip=3.0)


EIGENE = {f.__name__: f for f in (bench, bench_small, cloth_mark, rack, niche, stage, stage_light, rune_slab, socket, shrine_slab, goal_card, shelf)}
o.MALER |= EIGENE


def malen(ordner, namen=()):
    for name in namen or EIGENE:
        b = Blatt(name); o.MALER[name](b); b.bild().save(os.path.join(ordner, name + ".png"), optimize=True); print(name)


if __name__ == "__main__":
    namen = sys.argv[1:]; ordner = namen.pop(0) if namen and "/" in namen[0] else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/ui/"); malen(ordner, namen)
