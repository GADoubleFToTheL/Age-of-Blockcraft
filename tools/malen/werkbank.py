"""Malt, was im Inventar-Fenster von Hand gebaut aussieht: die Platte zum Herstellen (bench mit neun Mulden, bench_small für unterwegs mit vieren)
und die Nische hinter der Figur (niche). Ein Bild je Teil, nichts wird gestreckt; dreifach fein wie alles aus oberflaeche.py.

werkbank.py [ordner/] [name …]   ohne Namen alle, ohne Ordner nach assets/ui/. Wo was liegt, steht in MASSE, dieselben Zahlen stehen in inventory_window.gd.
"""
import functools, os, sys
import numpy as np
import faehigkeiten, oberflaeche as o, werkstoffe as w
from hausblatt import S, ink, rauschen
from malkasten import oklab, step, tone
from oberflaeche import BLAU, K, KNIFF, SCHRIFT, SUN, TINTE, Blatt, fase, vieleck

o.TEILE |= {"bench": (464, 176), "bench_small": (464, 176), "niche": (154, 146)}
MASSE = {"mulde": (37, 33), "schritt": 52, "tuch": (213, 106), "tafel": (263, 10, 452, 162)}  # Mitte der ersten Mulde, von Mulde zu Mulde, Mitte des Tuchs, Schiefertafel links oben bis rechts unten
HOLZ, KANTE, EISEN, SPAN, SCHIEFER, LEISTE = (ink(c) for c in ("#a1744a", "#5d3a22", "#6d7787", "#e6c48e", "#2a303a", "#b98d5a"))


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


def anriss(b, x, y, seed):
    """Mit dem Zirkel angerissen, noch nicht ausgestochen: Hier ist an der Werkbank mehr Platz."""
    r = np.random.default_rng(seed); bei = b.bei(x - 25, y - 25, x + 25, y + 25); u, v = b.X[bei] - x, b.Y[bei] - y; q, w_ = np.hypot(u, v), np.arctan2(v, u); an = 0.35 + 0.65 * step(np.sin(w_ * 2 + r.random() * 6) + 0.7 * np.sin(w_ * 5 + r.random() * 6), -0.9, 0.3)
    b.ton(np.clip(0.5 - (np.abs(q - 21.8) - 0.38) * K / 2, 0, 1) * an, 1.5, bei); b.ton(np.clip(0.5 - (np.abs(q - 21.2) - 0.42) * K / 2, 0, 1) * an, -3.0, bei); b.auf(np.hypot(u, v) - 0.7, S(HOLZ, -4), 0.9, 2, bei)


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


def platte(b, zahl):
    """Drei Bohlen, vorn sieht man ihre Dicke. zahl: so viele Mulden je Seite sind ausgestochen."""
    vorn = vieleck_in(b, np.s_[:, :], [(1.6, 150), (462.4, 150), (462.8, 172.6), (460.6, 174.8), (3.4, 174.8), (1.2, 172.6)]); b.auf(vorn - 0.95, TINTE); b.auf(vorn, KANTE); b.ton(np.clip(1 - (b.Y - 168.6) / 2.2, 0, 1) * (vorn < 0) * (b.Y > 168.0), -2.4)
    for seed, y0, y1, ab, gedreht, k in ((11, 1.4, 56.6, 130, False, 0.006), (12, 57.2, 113.4, 1130, True, -0.014), (13, 114.0, 168.6, 660, False, 0.012)): bohle(b, 1.8 + seed % 2, y0, 462.4 - seed % 3 * 0.8, y1, tone(HOLZ, k), seed, ab, gedreht)
    (x, y), schritt = MASSE["mulde"], MASSE["schritt"]
    for i in range(9): (mulde if max(i % 3, i // 3) < zahl else anriss)(b, x + schritt * (i % 3), y + schritt * (i // 3), 60 + i)
    napf_tuch(b, *MASSE["tuch"]); tafel(b, *MASSE["tafel"]); [span(b, *ort) for ort in ((181, 157, 6.5, 1.2, 200), (194, 161, 4.6, 0.95, 20), (246, 157, 5.6, -1.15, 330), (253, 64, 4.4, 1.0, 120))]
    legen(b, hammer(), 214, 36, 70)


def bench(b): platte(b, 3)
def bench_small(b): platte(b, 2)


def niche(b):
    """Nische hinter der Figur: dunkle Bretter, von links oben fällt Licht herein, unten ein Tritt aus einer Baumscheibe."""
    x, y = b.X, b.Y; d = o.schnitt(b, 0.9, 0.9, b.b - 0.9, b.h - 0.9, 2.2, 21); i = o.schnitt(b, 3.0, 3.0, b.b - 3.0, b.h - 3.0, 1.6, 22); b.auf(d - 0.8, TINTE, 0.85); b.auf(d, o.RAND); fase(b, d, 2.0, 1.5, -1.9); b.auf(i, ink("#3a2a20")); stoff = o.bahn("stange"); hoch = stoff.shape[0]; b.d = i; grenzen = [3, 32, 61, 93, 122, 151]
    for k in range(5):
        l, e = grenzen[k], grenzen[k + 1]; m = (x >= l) & (x < e) & (i < 0); b.lab += lies(stoff, y * K / 1.5 + 420 * k, np.clip((x - l) / (e - l), 0, 1) * (hoch - 2)) * 0.85 * m[..., None]; b.ton(m, (0.3, -0.4, 0.2, -0.2, 0.4)[k])
        if k: b.ton((np.abs(x - l) < 0.7) & (i < 0), -3.2); b.ton((np.abs(x - l - 1.1) < 0.45) & (i < 0), 1.1)
    kegel = np.clip(1 - ((x - 46 - y * 0.14) / (32 + y * 0.18)) ** 2, 0, 1) * np.clip(1.15 - y / 190, 0, 1); b.ton(step(kegel, 0.10, 0.75) * (i < 0), 3.0); b.ton((i < 0) * step(y, 104, 146), -1.4); b.ton(np.clip(1 - np.minimum((x - 3) / 7, (y - 3) / 8), 0, 1) ** 1.5 * (i < 0), -2.2)
    sx, sy, rx, ry, dick = 60.0, 128.0, 42.0, 9.0, 6.0; oval = lambda my, r=1.0: (lambda q: (q - 1) * q / (np.hypot((x - sx) / (rx * r) ** 2, (y - my) / (ry * r) ** 2) + 1e-9))(np.hypot((x - sx) / (rx * r), (y - my) / (ry * r))); rinde = np.minimum(oval(sy + dick), np.maximum(np.abs(x - sx) - rx, np.maximum(sy - y, y - sy - dick)))
    b.auf(oval(sy + dick + 2.4, 1.05), TINTE, 0.5, 14, nur=True); b.auf(np.minimum(rinde, oval(sy)) - 1.0, TINTE, nur=True); b.auf(rinde, ink("#6b4428"), nur=True); b.ton((rinde < 0) * (1 - 2 * step(x, 26, 96)), 1.3); b.auf(oval(sy), ink("#b98d5a"), nur=True)
    q = np.hypot((x - sx) / rx, (y - sy) / ry); w_ = np.arctan2((y - sy) / ry, (x - sx) / rx); b.ton((q < 1) & (np.abs((q + 0.02 * np.sin(3 * w_ + 1)) * 4.4 % 1 - 0.5) < 0.09) & (q > 0.12), -1.5); b.ton((q < 1) & (q > 0.93), 1.4); b.auf(oval(sy + 0.8, 0.62), S(TINTE, 0.5), 0.42, 26, nur=True)  # Jahresringe, Schatten der Füße


o.MALER |= {f.__name__: f for f in (bench, bench_small, niche)}


def malen(ordner, namen=()):
    for name in namen or ("bench", "bench_small", "niche"):
        b = Blatt(name); o.MALER[name](b); b.bild().save(os.path.join(ordner, name + ".png"), optimize=True); print(name)


if __name__ == "__main__":
    namen = sys.argv[1:]; ordner = namen.pop(0) if namen and "/" in namen[0] else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/ui/"); malen(ordner, namen)
