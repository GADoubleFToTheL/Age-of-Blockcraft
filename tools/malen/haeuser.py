"""Baut die Häuser des Dorfs: haeuser.py [ordner/] [namen …] (ohne Ordner: assets/buildings/). Bauteile: zimmerei.py, Bild: hausblatt.py, Regeln: STIL.md.
Vorn ist +z. Unter 1,9 Blöcken ragt nichts über die Grundfläche hinaus, darüber höchstens 0,35."""
import os, sys, time
from zimmerei import *

SIN, COS, PI = np.sin, np.cos, np.pi
ECKEN = ((-1, 1), (1, 1), (1, -1), (-1, -1))


# --- Bauteile, die mehrere Häuser brauchen ------------------------------------------------------------------------------

def stellen(h, von, nach=(0, 0, 0), um_y=0.0, um_x=0.0, um_z=0.0, ganz=True):
    """Alles ab Stück von drehen (Grad, erst z, dann x, dann y) und nach nach schieben: Ein Fass baut man stehend und legt es danach hin.
    ganz: Auf der Baustelle kommt es am Stück, sonst wächst es wie eine Wand."""
    a, b, c = np.radians([um_x, um_y, um_z]); X = np.array([[1, 0, 0], [0, COS(a), -SIN(a)], [0, SIN(a), COS(a)]]); Y = np.array([[COS(b), 0, SIN(b)], [0, 1, 0], [-SIN(b), 0, COS(b)]]); Z = np.array([[COS(c), -SIN(c), 0], [SIN(c), COS(c), 0], [0, 0, 1]]); M = (Y @ X @ Z).T
    for s in h.stuecke[von:]: s["P"] = s["P"] @ M + np.asarray(nach, float); s["N"] = s["N"] @ M; s.update({"ding": von} if ganz else {})


def rund(w, r, eckig=2.0):
    """Punkt auf einem rundlichen Grundriss: w = 0 zeigt nach vorn (+z), w = 90 Grad nach rechts (+x). eckig 2 = Kreis, 3 = fast quadratisch."""
    s, c = SIN(w), COS(w); k = (np.abs(s) ** eckig + np.abs(c) ** eckig) ** (-1 / eckig); return r * s * k, r * c * k


def strohlage(h, profil, eckig=2.0, teile=20, zotteln=0.07, mitte=(0, 0), tief=0.30, dick=0.10, braue=None):
    """Eine Lage Stroh auf rundem Grundriss: profil = [(Radius, Höhe), …] von oben (steckt unter der nächsten Lage) nach unten. Der Saum hängt in Zotteln.
    braue = (halbe Breite, Hub): vorn hebt sich der Saum wie eine Augenbraue über den Eingang."""
    r = h.r; w = 2 * PI * np.arange(teile * 2) / (teile * 2)
    if braue: v = np.linspace(-0.62, 0.62, 15); rest = teile * 2 - 15; w = np.concatenate([v, 0.62 + (2 * PI - 1.24) * np.arange(1, rest + 1) / (rest + 1)])  # vorn mehr Ecken
    n = len(w); ph = r.random(4) * 6.28; R = []; auf = np.arange(n) % 2; welle = 0.6 * SIN(3 * w + ph[0]) + 0.4 * SIN(5 * w + ph[1]); beule = 0.6 * SIN(4 * w + ph[2]) + 0.4 * SIN(7 * w + ph[3]); m = np.array([mitte[0], 0, mitte[1]])
    hub = np.zeros(n) if not braue else np.clip(1 - np.abs(SIN(w) * profil[-1][0] / braue[0]) ** 1.5, 0, 1) * (COS(w) > 0) * braue[1]; still = 1 - np.clip(hub * 3, 0, 0.8)
    for i, (q, y) in enumerate(profil):
        t = i / (len(profil) - 1); a = q + beule * 0.025 * t * still; b = y + welle * 0.030 * t * still + hub * t
        if i == len(profil) - 1: zahn = auf * r.uniform(0.5, 1.5, n) * zotteln; b = b - zahn + r.normal(0, 0.012, n); a = a + zahn * 0.35
        if i == len(profil) - 2: a = a + np.where(auf, 0.012, -0.012)
        x, z = rund(w, a, eckig); R.append(np.stack([x, b, z], 1) + m)
    R = np.array(R); x0, y0, fw, fh, px = FELDER["stroh"]; weit = np.sqrt(((np.roll(R[-2], -1, 0) - R[-2]) ** 2).sum(1)); a = np.concatenate([[0], np.cumsum(weit)]); mal = max(1, round(a[-1] * px / fw)); naht = [int(np.abs(a - a[-1] * k / mal).argmin()) for k in range(mal + 1)]; li, re = np.zeros(n), np.zeros(n)
    for k in range(mal): j = np.arange(naht[k], naht[k + 1]); q = (a - a[naht[k]]) / (a[naht[k + 1]] - a[naht[k]]) * fw; li[j], re[j] = q[j], q[j + 1]  # das Feld läuft in ganzen Wiederholungen um die Hütte
    ab = np.concatenate([np.cumsum(np.sqrt(((R[1:] - R[:-1]) ** 2).sum(-1))[::-1], 0)[::-1], np.zeros((1, n))]); v = y0 + np.clip(fh - ab * px, 0, fh); uv = lambda U, V: np.stack([np.broadcast_to(U + x0, V.shape), V], -1)
    h.loft(R, "stroh", kante=75, um=True, ton=0.02, uv=(uv(li, v), uv(re, np.roll(v, -1, 1))))
    innen = m + (R[-1] - m) * [1 - tief, 1, 1 - tief]; innen[:, 1] = R[-1][:, 1] + dick + auf * 0.05; h.loft([R[-1], innen], "strohkante", "u", strecken=(0, 1), kante=75, um=True, ton=0.02)


def zackenkragen(h, profil, eckig, zacken=11, mitte=(0, 0)):
    """Stoffkragen in Volksfarbe, der unter einer Dachlage hervorschaut und in Zacken endet. profil: [(Radius, Höhe), …] oben, Ansatz der Zacken, Spitze."""
    n = zacken * 2; w = np.arange(n) * 2 * PI / n + h.r.random(); lang = np.arange(n) % 2 * h.r.uniform(0.8, 1.15, n); R = []; (q1, y1), (q2, y2) = profil[-2:]
    for i, (q, y) in enumerate(profil):
        a, b = (np.full(n, q), np.full(n, y)) if i < len(profil) - 1 else (q1 + (q2 - q1) * lang + (lang < 0.1) * 0.004, y1 + (y2 - y1) * lang - (lang < 0.1) * 0.01); x, z = rund(w, a, eckig); R.append(np.stack([x + mitte[0], b, z + mitte[1]], 1))
    x0, y0, fw, fh, px = FELDER["tuch"]; lang = np.append(np.arange(n) % 2, 0); uv = np.zeros((len(profil), n + 1, 2)); uv[..., 0] = np.linspace(0.02, 0.98, n + 1) * fw + x0; uv[..., 1] = (y0 + fh * np.linspace(0.05, 0.62, len(profil)))[:, None]; uv[-1, :, 1] = np.where(lang > 0, y0 + fh * 0.95, uv[-2, 0, 1] + 3)
    h.loft(R, "tuch", uv=uv, stoff="cloth", kante=60, um=True, farbe=v3(1, 1, 1)); m = np.array([mitte[0], 0, mitte[1]]); h.loft([R[-1], m + (R[-1] - m) * [0.86, 1, 0.86]], "tuch", uv=np.stack([uv[-1], uv[-1] - [0, 30]]), stoff="cloth", kante=60, um=True, farbe=v3(0.7, 0.7, 0.7))


def schindeln(h, kurve, quer, breite, feld="schindel", reihen=5, stueck=0.34, dick=0.055, ueber=0.35, schief=3.0, luft=0.02, rutsch=0.12):
    """Eine Dachfläche aus einzelnen Schindeln. kurve: Punkte von der Traufe zum First (Mitte der Fläche), quer: Richtung nach rechts von außen gesehen, breite(t) -> halbe Breite."""
    kurve = np.asarray(kurve, float); r = h.r; quer = eins(np.asarray(quer, float)); st = np.concatenate([[0], np.cumsum(np.sqrt((np.diff(kurve, axis=0) ** 2).sum(1)))]); st /= st[-1]; zellen = [n for n in FELDER if n.startswith(feld)]
    ort = lambda s, t: np.array([np.interp(t, st, kurve[:, i]) for i in range(3)]) + quer * s
    for i in range(reihen):
        t0, t1 = i / reihen, min(1.0, (i + 1 + ueber) / reihen); re = breite(t0); l = -re; s = l - (stueck * 0.45 if i % 2 else 0) + r.normal() * 0.03; d = ort(0, min(1, t0 + 0.5 / reihen)) - ort(0, max(0, t0 - 0.2 / reihen)); nn = eins(np.cross(quer, d))
        while s < re - 0.03:
            b = stueck * r.uniform(0.72, 1.32); s0, s1 = max(s, l), min(s + b, re); s += b
            if s1 - s0 < 0.07: continue
            if re - s1 < 0.10: s1 = re; s = re
            tu = t0 + (r.normal() * 0.06 - (0.12 if r.random() < rutsch else 0)) / reihen * (i > 0); u, o = breite(max(tu, 0)), breite(t1); g = np.radians(r.normal() * schief) * 0.5 / reihen; hub = dick * r.uniform(0.85, 1.3) + luft; kipp = r.normal(0, 0.006)
            x = 0.006 + 0.002 * (i % 3); a, b_, c, e = ort(max(s0, -u) + x, tu + g), ort(min(s1, u) - x, tu - g), ort(np.clip(s1, -o, o) - x, t1), ort(np.clip(s0, -o, o) + x, t1); P = [a + nn * (hub + kipp), b_ + nn * (hub - kipp), c + nn * 0.012, e + nn * 0.012, a, b_]
            x0, y0, w, hh, px = FELDER[zellen[int(r.integers(len(zellen)))]]; k = max(4, dick * px); x1, y1 = x0 + w - 1, y0 + hh; T = np.array([(x0 + 1, y1 - k), (x1, y1 - k), (x1, y0), (x0 + 1, y0), (x0 + 1, y1), (x1, y1)]); F = np.array([(0, 1, 2), (0, 2, 3), (4, 5, 1), (4, 1, 0)] + [(4, 0, 3)] * int(s0 == l) + [(5, 2, 1)] * int(s1 == re)); h.netz(P, F, T[F], "haus", 20)  # Nur am Rand der Fläche eine Seite: In der schmalen Fuge dazwischen sieht man die dunkle Dachhaut


def flaeche(h, ecken, feld, teile=1, farbe=None, ton=None, stoff="haus"):
    """Ebenes Viereck im wahren Maß (unten links, unten rechts, oben rechts, oben links), zerlegt in teile x teile, damit Schatten in den Ecken Platz haben."""
    a, b, c, d = np.asarray(ecken, float); u = np.linspace(0, 1, teile + 1); G = np.array([[zug(zug(a, b, x), zug(d, c, x), y) for x in u] for y in u]); x0, y0, w, hh, px = FELDER[feld]; lb, lh = np.sqrt(((b - a) ** 2).sum()) * px, np.sqrt(((d - a) ** 2).sum()) * px; su, sv = min(1, w / lb), min(1, hh / lh); ox, oy = h.r.random() * (w - lb * su), h.r.random() * (hh - lh * sv)
    T = np.array([[(x0 + ox + x * lb * su, y0 + hh - oy - y * lh * sv) for x in u] for y in u]); k = np.arange((teile + 1) ** 2).reshape(teile + 1, -1); q = [k[:-1, :-1].ravel(), k[:-1, 1:].ravel(), k[1:, 1:].ravel(), k[1:, :-1].ravel()]; F = np.concatenate([np.stack([q[0], q[1], q[2]], 1), np.stack([q[0], q[2], q[3]], 1)]); h.netz(G.reshape(-1, 3), F, T.reshape(-1, 2)[F], stoff, 30, farbe, ton)


def mauer(h, unten, oben, stufen=2, feld="bruchstein", bauch=0.02, dach=None, teile=2, seiten=(0, 1, 2, 3)):
    """Gemauerter Klotz aus zwei Rechtecken (x0, z0, x1, z1, y). Leicht bauchig, das Mauerbild läuft im wahren Maß um die Ecken und wiederholt sich je Block nach oben. seiten: vorn, rechts, hinten, links."""
    r = h.r; x0, y0, w, hh, px = FELDER[feld]; hoch = oben[4] - unten[4]; ys = np.linspace(0, 1, stufen + 1); farbe = v3(1, 1, 1) * r.uniform(0.94, 1.0)
    for s in seiten:
        def reihe(t): a = [zug(unten[i], oben[i], t) for i in range(5)]; e = [(a[0], a[3]), (a[2], a[3]), (a[2], a[1]), (a[0], a[1])]; p, q = e[s], e[(s + 1) % 4]; return np.array([(zug(p[0], q[0], x), a[4], zug(p[1], q[1], x)) for x in np.linspace(0, 1, teile + 1)])
        G = np.array([reihe(t) for t in ys]); aus = eins(np.cross(G[0, -1] - G[0, 0], OBEN)); G[1:-1, 1:-1] += aus * bauch; lang = np.sqrt(((G[0, -1] - G[0, 0]) ** 2).sum()) * px; start = r.random() * max(0, w - lang); F, U = [], []; k = np.arange(G.size // 3).reshape(stufen + 1, teile + 1); dreh = r.random() * hh
        for i in range(stufen):
            v0 = ys[i] * hoch * px + dreh; v1 = ys[i + 1] * hoch * px + dreh; basis = np.floor(v0 / hh + 1e-6) * hh; v0, v1 = v0 - basis, v1 - basis
            if v1 > hh: v0, v1 = max(0, v0 - (v1 - hh)), hh
            for j in range(teile): u0, u1 = x0 + start + min(lang, w) * j / teile, x0 + start + min(lang, w) * (j + 1) / teile; F += [(k[i, j], k[i, j + 1], k[i + 1, j + 1]), (k[i, j], k[i + 1, j + 1], k[i + 1, j])]; U += [((u0, y0 + hh - v0), (u1, y0 + hh - v0), (u1, y0 + hh - v1)), ((u0, y0 + hh - v0), (u1, y0 + hh - v1), (u0, y0 + hh - v1))]
        h.netz(G.reshape(-1, 3), F, U, "haus", 30, farbe)
    if dach: a = oben; flaeche(h, [(a[0], a[4], a[3]), (a[2], a[4], a[3]), (a[2], a[4], a[1]), (a[0], a[4], a[1])], dach)


def ecksteine(h, unten, oben, von, bis, ecken=(0, 1, 2, 3), hoch=(0.20, 0.32), lang=(0.34, 0.50), kurz=(0.20, 0.28), vor=0.035):
    """Große Steine an den Ecken einer Mauer, abwechselnd nach links und rechts gelegt: Sie brechen den Umriss. An der Ecke stehen sie vor, zur Wand hin laufen sie aus."""
    r = h.r; steine = [n for n in FELDER if n.startswith("stein")]
    for e in ecken:
        y = von + r.random() * 0.05; seite = r.random() < 0.5; sx, sz = [(1, -1), (-1, -1), (-1, 1), (1, 1)][e]
        while y < bis - 0.08:
            hy = min(r.uniform(*hoch), bis - y); b, d = (r.uniform(*lang), r.uniform(*kurz)) if seite else (r.uniform(*kurz), r.uniform(*lang)); P, F, T = [], [(0, 3, 1), (1, 3, 2), (4, 5, 7), (5, 6, 7)], []; hell, warm = r.normal(0, h.ton, 2)
            for q in (y + 0.008, y + hy - 0.008):
                t = (q - unten[4]) / (oben[4] - unten[4]); x0, z0, x1, z1 = (zug(unten[i], oben[i], t) for i in range(4)); ex, ez = [(x0, z1), (x1, z1), (x1, z0), (x0, z0)][e]; v = vor * r.uniform(0.6, 1.5, 2); P += [(ex + sx * b, q, ez + sz * 0.015), (ex - sx * v[0], q + r.normal() * 0.006, ez - sz * v[1]), (ex + sx * 0.015, q, ez + sz * d)][::sx * sz] + [(ex + sx * 0.04, q, ez + sz * 0.04)]
            x, y_, w, hh, px = FELDER[steine[0]]; T = [[(x + w * 0.3 + i * 30, y_ + hh * 0.10 + (i % 2) * 8) for i in range(3)]] * 4
            for j, breit in enumerate((b, d)[::sx * sz]):  # die beiden Schauseiten, jede ein gemalter Stein
                x, y_, w, hh, px = FELDER[sorted(steine, key=lambda n: abs(FELDER[n][2] / FELDER[n][3] - breit / hy))[int(r.integers(3))]]; u = np.array([(x, y_ + hh), (x + w, y_ + hh), (x + w, y_), (x, y_)]); F += [(j, j + 1, j + 5), (j, j + 5, j + 4)]; T += [u[[0, 1, 2]], u[[0, 2, 3]]]
            h.netz(P, F, np.array(T, float), "haus", 40, np.clip(0.95 + hell, 0.70, 1.0) * np.array([1 + 0.25 * warm, 1, 1 - 0.35 * warm])); y += hy; seite = not seite


def grat(h, punkte, r0=0.09, r1=0.06, feld="rinde", ecken=6, enden=("hirn1", None)):
    """Rundholz entlang einer Kurve (Grat, First, gebogener Ast)."""
    p = np.asarray(punkte, float); t = eins(np.gradient(p, axis=0)); w = np.arange(ecken) * 2 * PI / ecken + h.r.random(); k = 1 + h.r.normal(0, 0.06, ecken); R = []
    for i in range(len(p)): q, o, _ = rahmen(t[i]); s = (r0 + (r1 - r0) * i / (len(p) - 1)) * k; R.append(p[i] + (COS(w) * s)[:, None] * q + (SIN(w) * s)[:, None] * o)
    h.loft(R, feld, "v", kappen=enden, spiegeln=True, kante=70)


_korn = lambda s, y: [(0.05 * s, y), (0.30 * s, y + 0.05), (0.56 * s, y + 0.30), (0.60 * s, y + 0.60), (0.32 * s, y + 0.50), (0.09 * s, y + 0.27)][::s]
AEHRE = [[(-0.09, -1.10), (0.05, -1.12), (0.08, -0.36), (-0.06, -0.36)], [(0.02, -0.98), (0.40, -0.80), (0.70, -0.42), (0.34, -0.54), (0.05, -0.76)],  # Halm und Blatt, darüber die Körner links und rechts versetzt
    *[_korn(s, y) for s, y in ((-1, -0.46), (1, -0.30), (-1, -0.02), (1, 0.14), (-1, 0.42), (1, 0.56))], [(0.0, 0.76), (0.17, 0.96), (0.03, 1.46), (-0.15, 1.02)]]
AMBOSS = [[(-0.90, 0.20), (-0.50, 0.20), (0.40, 0.20), (0.40, 0.74), (-0.90, 0.74)], [(0.40, 0.20), (0.78, 0.38), (1.20, 0.68), (1.18, 0.74), (0.40, 0.74)],  # Bahn und Horn, darunter Taille und Fuß
    [(-0.30, -0.20), (0.30, -0.20), (0.40, 0.20), (-0.50, 0.20)], [(-0.70, -0.76), (0.70, -0.76), (0.70, -0.48), (0.30, -0.20), (-0.30, -0.20), (-0.70, -0.48)]]

_arm = lambda t, d: ((0.10 + 0.80 * t + d) * COS(-t * 4.4 * PI + 0.6), (0.10 + 0.80 * t + d) * SIN(-t * 4.4 * PI + 0.6)); SPIRALE = [[_arm(a, 0.10), _arm(a, -0.10), _arm(b, -0.10), _arm(b, 0.10)] for a, b in zip(np.linspace(0, 1, 20)[:-1] ** 0.7, np.linspace(0, 1, 20)[1:] ** 0.7)]
OCKER = (0.86, 0.45, 0.16)  # Malfarbe auf Stein
EISEN = (0.90, 0.64, 0.45)  # Eisenbänder: ohne Blaustich, sonst hält man sie für Volksfarbe
FLAMME = [[(-0.34, -0.78), (0.34, -0.78), (0.44, -0.28), (0.30, 0.22), (0.10, 0.58), (0.05, 1.02), (-0.16, 0.62), (-0.36, 0.20), (-0.44, -0.28)],  # mittlere Zunge, links und rechts eine kleinere
    [(-0.34, -0.78), (-0.44, -0.28), (-0.52, 0.02), (-0.66, 0.44), (-0.76, 0.02), (-0.76, -0.38), (-0.62, -0.66)], [(0.34, -0.78), (0.62, -0.68), (0.80, -0.36), (0.78, 0.04), (0.70, 0.30), (0.56, 0.04), (0.44, -0.28)]]


def aufnaeher(h, G, zeichen, u, v, r, seite=1, luft=0.02, farbe=(1.0, 0.95, 0.82)):
    """Zeichen aus hellem Stoff auf eine Tuchbahn G (m, n, 3) genäht. zeichen: Vielecke um (0, 0), Größe 1, y nach oben. u, v: Mitte in Anteilen, r: Größe in Blöcken."""
    G = np.asarray(G, float); m, n = G.shape[:2]; lb, lh = np.sqrt(((G[m // 2, -1] - G[m // 2, 0]) ** 2).sum()), np.sqrt((np.diff(G[:, n // 2], axis=0) ** 2).sum(-1)).sum(); x0, y0, fw, fh, px = FELDER["tuch"]
    def lage(a, b):
        x, y = np.clip(a, 0, 0.9999) * (n - 1), np.clip(b, 0, 0.9999) * (m - 1); i, j = int(y), int(x); f, g = x - j, y - i; p, q, s, t = G[i, j], G[i, j + 1], G[i + 1, j], G[i + 1, j + 1]; return (p * (1 - f) + q * f) * (1 - g) + (s * (1 - f) + t * f) * g + eins(np.cross(s - p + t - q, q - p + t - s)) * (luft if seite > 0 else -luft - 0.022)
    von = len(h.stuecke)
    for teil in zeichen:
        c = np.array(teil); F = np.array([(0, i, i + 1) for i in range(1, len(c) - 1)])[:, ::seite]; T = np.stack([x0 + fw * 0.5 + c[:, 0] * r * px * 0.7, y0 + fh * 0.5 - c[:, 1] * r * px * 0.7], 1); h.netz([lage(u + x * r / lb, v - y * r / lh) for x, y in c], F, T[F], "haus", 80, farbe)
    h.heften(von)


def saumband(h, G, breit=0.07, luft=0.018, farbe=(1.0, 0.95, 0.82)):
    """Heller Saum entlang der Unterkante der Tuchbahn G, von oben zu sehen."""
    G = np.asarray(G, float); a, b = G[-1], G[-2]; n = len(a); N = eins(np.cross(np.gradient(a, axis=0), b - a)); N *= np.sign(N[:, 1:2]); innen = a + (b - a) * breit / np.sqrt(((b - a) ** 2).sum(-1, keepdims=True)); P = np.concatenate([a - (b - a) * 0.02 - N * 0.03, a - (b - a) * 0.02 + N * luft, innen + N * luft]); k = np.arange(3 * n).reshape(3, n); x0, y0, w, hh, px = FELDER["tuch"]; T = np.stack([np.tile(x0 + np.linspace(0.05, 0.95, n) * w, 3), np.repeat([y0 + 66, y0 + 60, y0 + 40], n)], 1)
    F = np.concatenate([np.concatenate([np.stack([k[i, :-1], k[i, 1:], k[i + 1, 1:]], 1), np.stack([k[i, :-1], k[i + 1, 1:], k[i + 1, :-1]], 1)]) for i in (0, 1)]); q = P[F]; F = F if (np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]) @ OBEN).sum() > 0 else F[:, ::-1]; h.netz(P, F, T[F], "haus", 40, farbe); h.heften(len(h.stuecke) - 1)


# --- Vorräte ------------------------------------------------------------------------------------------------------------

def fass(h, nach, r=0.25, hoch=0.62, inhalt="bretter", boden=False, **lage):
    """Holzfass mit zwei Reifen. boden: Es liegt, man sieht auch die Unterseite."""
    von = len(h.stuecke); w = np.arange(8) * PI / 4; kreis = lambda q, y: np.stack([COS(w) * q, np.full(8, y), -SIN(w) * q], 1); h.gedreht((0, 0, 0), [(r * 0.82, 0), (r * 1.0, hoch * 0.33), (r * 1.0, hoch * 0.62), (r * 0.84, hoch), (r * 0.72, hoch), (r * 0.71, hoch - 0.05)], 8, "bretter", "v", kante=45, strecken=(0, 1), spiegeln=True, dreh=0)
    if inhalt == "bretter": h.deckel(kreis(r * 0.73, hoch - 0.045), "bretter", zeigt=OBEN, farbe=v3(0.85, 0.85, 0.85))
    else: h.deckel(kreis(r * 0.73, hoch - 0.02), inhalt, mitte=(0, hoch + 0.15, 0), zeigt=OBEN)
    if boden: h.deckel(kreis(r * 0.82, 0), "bretter", zeigt=-OBEN, farbe=v3(0.85, 0.85, 0.85))
    for y, q in ((hoch * 0.18, 0.93), (hoch * 0.82, 0.945)): h.gedreht((0, y, 0), [(r * q - 0.012, -0.045), (r * q + 0.030, 0.0), (r * q - 0.012, 0.045)], 8, "eisen", "v", kante=30, strecken=(0.1, 0.9), farbe=v3(*EISEN) * 0.85, dreh=0)
    stellen(h, von, nach, **lage)


def sack(h, nach, r=0.24, hoch=0.52, offen=None, quetsch=(1, 0.85), **lage):
    """Leinensack: zugebunden oder offen mit Inhalt."""
    von = len(h.stuecke); z = h.r; w = np.arange(8) * PI / 4
    if offen: h.gedreht((0, 0, 0), [(r * 0.80, 0), (r * 1.03, hoch * 0.25), (r * 0.92, hoch * 0.82), (r * 1.02, hoch * 0.94), (r * 0.94, hoch * 1.04), (r * 0.78, hoch * 0.92)], 8, "leinen", kante=70, uneben=0.05, quetsch=quetsch, strecken=(1, 0), dreh=0); h.deckel(np.stack([COS(w) * r * 0.86 * quetsch[0], np.full(8, hoch * 0.93), -SIN(w) * r * 0.86 * quetsch[1]], 1), offen, mitte=(0, hoch * 1.26, 0), zeigt=OBEN)
    else:
        n = (z.normal() * 0.06, z.normal() * 0.06); h.gedreht((0, 0, 0), [(r * 0.80, 0), (r * 1.04, hoch * 0.22), (r * 0.96, hoch * 0.56), (r * 0.60, hoch * 0.84), (r * 0.27, hoch * 0.94), (r * 0.46, hoch * 1.16)], 8, "leinen", kante=70, uneben=0.06, quetsch=quetsch, neigen=n, strecken=(1, 0), kappen=(None, "leinen"))
        h.gedreht((n[0] * hoch * 0.94, hoch * 0.94, n[1] * hoch * 0.94), [(r * 0.30, -0.028), (r * 0.30 + 0.03, 0), (r * 0.30, 0.028)], 7, "seil", "v", kante=80, strecken=(0, 1), quetsch=quetsch)
    stellen(h, von, nach, **lage)


def korb(h, nach, r=0.24, hoch=0.34, inhalt="frucht", boden=False, **lage):
    """Geflochtener Korb mit Inhalt. boden: Er hängt, man sieht auch die Unterseite."""
    von = len(h.stuecke); w = np.arange(9) * 2 * PI / 9; h.gedreht((0, 0, 0), [(r * 0.76, 0), (r * 0.98, hoch * 0.86), (r * 1.10, hoch * 0.93), (r * 1.07, hoch * 1.05), (r * 0.90, hoch * 0.98)], 9, "korb", kante=60, uneben=0.02, strecken=(1, 0), dreh=0); h.deckel(np.stack([COS(w) * r * 0.94, np.full(9, hoch * 0.96), -SIN(w) * r * 0.94], 1), inhalt, mitte=(0, hoch * 1.36, 0), zeigt=OBEN); (h.deckel(np.stack([COS(w) * r * 0.76, np.zeros(9), -SIN(w) * r * 0.76], 1), "korb", zeigt=-OBEN) if boden else None); stellen(h, von, nach, **lage)


def kiste(h, nach, masse=(0.5, 0.4, 0.42), **lage):
    von = len(h.stuecke); h.quader((0, masse[1] / 2, 0), masse, feld="kiste", fase=0.018, uneben=0.03, ohne="u", passen=True); stellen(h, von, nach, **lage)


def topf(h, nach, r=0.2, hoch=0.40, farbe=(0.86, 0.70, 0.66), **lage):
    """Tontopf mit Kragen."""
    von = len(h.stuecke); w = np.arange(8) * PI / 4; h.gedreht((0, 0, 0), [(r * 0.55, 0), (r * 0.98, hoch * 0.36), (r * 0.92, hoch * 0.66), (r * 0.56, hoch * 0.88), (r * 0.72, hoch), (r * 0.52, hoch * 0.98)], 8, "lehm", kante=70, strecken=(1, 0), farbe=farbe, dreh=0); h.deckel(np.stack([COS(w) * r * 0.54, np.full(8, hoch * 0.965), -SIN(w) * r * 0.54], 1), "kohle", zeigt=OBEN); stellen(h, von, nach, **lage)


def garbe(h, nach, r=0.10, lang=0.42):
    """Korngarbe, kopfüber zum Trocknen an den Balken gehängt."""
    h.gedreht(nach, [(r * 1.25, -lang), (r * 1.05, -lang * 0.62), (r * 0.42, -lang * 0.20), (r * 0.75, 0.0)], 6, "stroh", kante=75, uneben=0.10, strecken=(1, 0.35), kappen=("korn", None), neigen=(h.r.normal() * 0.05, h.r.normal() * 0.05))


def holzstapel(h, x0, x1, y0, hoch, z0, z1, r=0.095):
    """Brennholz an der Wand: Die Stirnseite nach hinten (z0) ist gemalt, obenauf liegen echte Scheite."""
    b = x1 - x0; fx, fy, fw, fh, px = FELDER["stapel"]; h.netz([(x1, y0, z0), (x0, y0, z0), (x0, y0 + hoch, z0), (x1, y0 + hoch, z0)], [(0, 1, 2), (0, 2, 3)], np.array([(fx, fy + fh), (fx + b * px, fy + fh), (fx + b * px, fy + fh - hoch * px), (fx, fy + fh - hoch * px)])[[(0, 1, 2), (0, 2, 3)]], "haus", farbe=v3(1, 1, 1))
    for x, p in ((x0, (z0, z1)), (x1, (z1, z0))): flaeche(h, [(x, y0, p[1]), (x, y0, p[0]), (x, y0 + hoch, p[0]), (x, y0 + hoch, p[1])][::-1], "rinde")
    flaeche(h, [(x0, y0 + hoch, z1), (x1, y0 + hoch, z1), (x1, y0 + hoch, z0), (x0, y0 + hoch, z0)], "rinde"); scheit = lambda x, y, q, a: h.stamm((x, y, z1 + 0.07), (x + h.r.normal() * 0.02, y, a), q, q, 0.0, 1, 6, "rinde", (None, ("hirn0", "hirn1", "hirn2", "hirn3")))
    x = x0 + r
    while x < x1 - r * 0.8: q = r * h.r.uniform(0.80, 1.15); scheit(x, y0 + hoch + q * 0.75, q, z0 + h.r.uniform(0.01, 0.06)); x += r * h.r.uniform(1.9, 2.5)


def geruest(h, bx, bz, hoch=2.75, brett=2.42):
    """Vier Stangen an den Ecken der Grundfläche (bx, bz: halbe Breiten), links und rechts ein Laufbrett. Eigener Knoten "site": Das Spiel zeigt ihn nur auf der Baustelle."""
    h.gruppe = "site"; h.grund = (bx, bz); r = h.r; x, z = bx - 0.06, bz - 0.06
    for sx, sz in ECKEN: h.stamm((sx * x, 0, sz * z), (sx * (x + 0.01), hoch * r.uniform(0.93, 1.0), sz * (z - 0.03)), 0.055, 0.042, 0.02, 1, 5, "stange", (None, "hirn3"))
    for s in (-1, 1):
        h.brett((s * (x + 0.10), brett, -z - 0.14), (s * (x + 0.11), brett + 0.03, z + 0.12), 0.30, 0.05, feld="brett0", farbe=v3(1, 0.95, 0.85))
        for k in (-1, 1): t = np.arange(6) * PI / 3; h.seil(np.stack([s * x + 0.07 * COS(t), np.full(6, brett - 0.05) + 0.03 * SIN(t), k * z + 0.07 * SIN(t)], 1), 0.026, 4, True)
    h.gruppe = "haus"


def laterne(h, nach, strick):
    """Geschlossene Laterne, 0,22 breit und 0,32 hoch: dunkles Gestell, vier Scheiben, spitzes Dach. nach: Mitte der Scheiben, strick: so weit darüber hängt sie. Auf der Baustelle ist sie aus.
    Erst nach geruest() bauen: So bleibt der Zufall aller anderen Teile, wie er war."""
    von = len(h.stuecke); ring = lambda q, y, m=(0, 0): [(sx * q + m[0], y, sz * q + m[1]) for sx, sz in ECKEN]; dunkel = v3(0.20, 0.15, 0.13)
    x, y, w, hoch, _ = FELDER["gluteisen"]; u = np.repeat([[x + w * 0.50], [x + w * 0.90]], 4, 1); rand = lambda q: np.stack([u, np.full((2, 4), y + hoch * q)], -1)
    h.loft([ring(0.072, -0.10), ring(0.072, 0.09)], "gluteisen", uv=(rand(0.60), rand(0.76)), stoff="glow", kante=20, farbe=v3(1, 1, 1))  # unten Bernstein, oben rot: wie um eine Flamme, am Tag nicht zu hell
    h.loft([ring(0.098, -0.128), ring(0.098, -0.098)], "eisen", kappen=("eisen", "eisen"), farbe=dunkel)
    for sx, sz in ECKEN: h.loft([ring(0.013, t, (sx * 0.072, sz * 0.072)) for t in (-0.10, 0.09)], "eisen", farbe=dunkel)
    h.loft([ring(0.112, 0.085), ring(0.045, 0.150), ring(0.030, 0.190)], "eisen", kappen=("eisen", "eisen"), kante=20, farbe=dunkel * 1.3)
    h.seil([(0, 0.18, 0), (0, strick, 0)], 0.013, 3, kappen=(None, None)); stellen(h, von, nach)


# --- Die Häuser ---------------------------------------------------------------------------------------------------------

def hut(h):
    """Runde Wohnhütte: Strohdach in drei Lagen, tief heruntergezogen, oben gekreuzte Stangen. Eingang zwischen zwei schrägen Stämmen mit Vorhang."""
    r = h.r; w = np.arange(18) * 2 * PI / 18; ring = lambda q, y, e: np.stack([rund(w, q, e)[0], np.full(18, y), rund(w, q, e)[1]], 1)
    h.loft([ring(1.22, 0, 2.6), ring(1.18, 0.5, 2.5), ring(1.14, 1.05, 2.5)], "lehm", "u", um=False, ton=0.02); h.loft([ring(1.14, 1.05, 2.5), ring(0.70, 1.75, 2.2), ring(0.10, 2.5, 2)], "strohkante", "u", um=False, strecken=(0, 1), farbe=v3(0.6, 0.6, 0.6))
    for a in np.radians([40, 68, 97, 128, 158, 187, 215, 243, 272, 300, 325]): x, z = rund(a, 1.22, 2.6); h.stamm((x, 0, z), (x * 0.97, 1.0, z * 0.97), 0.065 * r.uniform(0.85, 1.2), stufen=1, ecken=6, krumm=0.02, enden=(None, None))
    a = np.radians(36)
    while a < np.radians(326): b = r.uniform(0.34, 0.54); m = a + b / 2.7; x, z = rund(m, 1.30, 2.6); von = len(h.stuecke); h.brocken((0, 0.09, 0), (b * 1.05, r.uniform(0.24, 0.36), 0.32)); stellen(h, von, (x, 0, z), um_y=np.degrees(m)); a += b / 1.30
    strohlage(h, [(1.02, 1.66), (1.17, 1.38), (1.30, 1.06), (1.45, 0.72)], 2.7, 21, braue=(0.80, 0.84))
    strohlage(h, [(0.50, 2.36), (0.80, 2.12), (0.98, 1.84), (1.24, 1.50)], 2.4, 16, mitte=(0.01, -0.03))
    strohlage(h, [(0.13, 3.02), (0.30, 2.80), (0.50, 2.52), (0.84, 2.16)], 2.15, 14, mitte=(-0.02, 0.0), zotteln=0.08)
    zackenkragen(h, [(0.62, 2.25), (0.98, 1.97), (1.19, 1.70)], 2.3, 11, (0, -0.01))
    h.gedreht((-0.02, 2.90, 0), [(0.18, 0), (0.21, 0.16), (0.25, 0.24), (0.16, 0.20)], 9, "strohkante", kappen=(None, "kohle"), uneben=0.05)
    for a, l in ((0.3, 0.62), (1.55, 0.50), (2.75, 0.70), (4.1, 0.46), (5.25, 0.60)): c, s = COS(a), SIN(a); h.stamm((0.20 * c - 0.02, 2.62, 0.20 * s), (-0.6 * l * c - 0.02, 2.95 + l * 0.78, -0.6 * l * s), 0.046, 0.034, 0.02, 2, 5, "stange", (None, "hirn3"))
    for y, q in ((3.03, 0.145), (3.09, 0.13)): t = np.arange(8) * PI / 4; h.seil(np.stack([q * COS(t) - 0.02, y + 0.02 * SIN(t + y * 9), q * SIN(t)], 1), 0.034, 4, True)
    for s in (-1, 1): h.stamm((s * 0.76, 0, 1.36), (-s * 0.17, 1.98, 1.36 + 0.05 * s), 0.105, 0.078, 0.03, 3, 7, "rinde", (None, "hirn1"))  # Eingang
    t = np.arange(7) * 2 * PI / 7; h.seil(np.stack([0.15 * COS(t), 1.70 + 0.12 * SIN(t), 1.36 + 0.115 * SIN(t)], 1), 0.03, 4, True)
    h.stamm((-0.40, 1.31, 1.33), (0.40, 1.33, 1.33), 0.035, 0.035, 0.0, 1, 5, "stange", ("hirn3", "hirn3")); t = np.linspace(0, 1, 13); G = []
    for v in np.linspace(0, 1, 4): q = np.linspace(-1, 1, 13) * zug(0.27, 0.62, v); G.append(np.stack([q, 1.36 - 1.29 * v - 0.03 * np.abs(SIN(t * PI * 3)) * (v == 1), 1.29 + 0.045 * COS(t * PI * 6 + 0.4 * v) * (0.35 + v)], 1))
    h.tuch(G, "tuch", 0.03); topf(h, (1.22, 0, 1.18), 0.21, 0.42); topf(h, (0.99, 0, 1.33), 0.14, 0.26, (1, 0.86, 0.74))
    for i, (x, y) in enumerate(((-1.34, 0.07), (-1.18, 0.07), (-1.02, 0.07), (-1.26, 0.20), (-1.10, 0.20))): h.stamm((x, y, 1.02 + 0.03 * (i % 3)), (x + 0.02, y, 1.44 - 0.03 * (i % 2)), 0.075, 0.07, 0, 1, 6, "rinde", (("hirn1", "hirn3"), ("hirn0", "hirn2")))
    geruest(h, 1.5, 1.5)
    laterne(h, (0, 1.055, 1.385), 0.55)  # im Eingang, an der Kreuzung der Stämme


def dachtuch(h, punkte, breit, feld="tuch", teile=6, quer=(1, 0, 0), wellen=0.012, schraeg=0.0):
    """Tuch über ein Dach gelegt. punkte: Linie (Mitte des Tuchs) schon über den Schindeln, von oben nach unten im Blick des Betrachters; Ergebnis: das Gitter für Aufnäher und Säume."""
    p = np.asarray(punkte, float); quer = np.asarray(quer, float); a = np.linspace(-0.5, 0.5, teile + 1); n = eins(np.cross(quer, np.gradient(p, axis=0))); n = n * np.sign(n[:, 1:2]); ph = h.r.random(3) * 6.28
    G = np.array([[p[i] + quer * (q * breit * (1 + 0.03 * SIN(i * 1.9 + ph[0])) + schraeg * (i / (len(p) - 1) - 0.5)) + n[i] * wellen * (SIN(q * 9 + ph[1] + i * 0.8) + 0.6 * SIN(q * 15 + ph[2])) for q in a] for i in range(len(p))]); h.tuch(G, feld, 0.05, hinten=False); return G


def storehouse(h):
    """Lager, das Herz des Dorfs: offene Pfostenhalle voller Vorräte, hohes Walmdach aus Schindeln, Mast mit dem größten Banner."""
    r = h.r
    for s in range(4):  # Sockel aus großen Steinen, verdeckte Seiten fehlen
        x = -1.46 if s % 2 == 0 else -1.12; ende = -x + 0.01
        while x < ende - 0.05: b = min(r.uniform(0.66, 0.98), ende - x); b = ende - x if ende - x - b < 0.40 else b; von = len(h.stuecke); hoch = r.uniform(0.18, 0.24); h.quader((x + b / 2, hoch / 2, 1.47 - 0.18), (b + 0.03, hoch, 0.36), fase=0.04, uneben=0.10, ohne="uh" + ("l" if x > -1.4 else "") + ("r" if x + b < 1.4 else "")); stellen(h, von, um_y=90 * s); x += b
    flaeche(h, [(-1.3, 0.17, 1.3), (1.3, 0.17, 1.3), (1.3, 0.17, -1.3), (-1.3, 0.17, -1.3)], "lehm", 2); mauer(h, (-0.72, -0.72, 0.72, 0.72, 0.1), (-0.72, -0.72, 0.72, 0.72, 2.05), 2, "bretter", 0.0)  # Kammer in der Mitte: Man sieht nicht hindurch
    p = 1.24
    for sx, sz in ECKEN: h.balken((sx * p, 0.14, sz * p), (sx * (p - 0.03), 1.80, sz * (p - 0.03)), 0.25, 0.25, 0.03, 2, ende=0.92, enden=(None, None), dreh=r.normal() * 4)
    for s in (-1, 1): h.balken((-1.49, 1.76, s * 1.21), (1.49, 1.78, s * 1.21), 0.20, 0.22, 0.02, 2); h.balken((s * 1.21, 1.93, -1.47), (s * 1.21, 1.94, 1.47), 0.20, 0.20, 0.02, 2)
    for sx, sz in ECKEN: h.balken((sx * 1.20, 1.18, sz * 1.21), (sx * 0.65, 1.77, sz * 1.21), 0.11, 0.14, 0.02, 1, enden=(None, None)); h.balken((sx * 1.21, 1.24, sz * 1.18), (sx * 1.21, 1.92, sz * 0.59), 0.11, 0.14, 0.02, 1, enden=(None, None))
    # Dach: an der Traufe flach, oben steil
    y = [1.98, 2.19, 2.54, 2.98, 3.46]; hz = [1.785, 1.42, 1.02, 0.60, 0.12]; hx = [1.785, 1.48, 1.16, 0.84, 0.48]; ring = lambda i, d=0.0, t=0.0: np.array([(sx * (hx[i] - d), y[i] - t, sz * (hz[i] - d)) for sx, sz in ECKEN])
    h.loft([ring(i) for i in range(5)], "bretter", "v", kappen=(None, "brett0"), um=False, farbe=v3(0.42, 0.36, 0.36)); h.loft([ring(0), ring(0, 0.03, 0.07)], "bretter", "v", um=True, farbe=v3(0.75, 0.75, 0.75)); flaeche(h, ring(0, 0.03, 0.07)[::-1], "bretter", 4, farbe=v3(0.7, 0.7, 0.7))
    st = np.concatenate([[0], np.cumsum(np.hypot(np.diff(hz), np.diff(y)))]); st /= st[-1]
    dach = len(h.stuecke)
    for vor, quer, tief, halb in ((v3(0, 0, 1), v3(1, 0, 0), hz, hx), (v3(1, 0, 0), v3(0, 0, -1), hx, hz), (v3(0, 0, -1), v3(-1, 0, 0), hz, hx), (v3(-1, 0, 0), v3(0, 0, 1), hx, hz)): schindeln(h, [vor * a + OBEN * b for a, b in zip(tief, y)], quer, lambda t, halb=halb: np.interp(t, st, halb), "schindel", 5, 0.44, 0.065)
    for sx, sz in ECKEN: P = np.array([(sx * hx[i], y[i] + 0.05, sz * hz[i]) for i in (0, 1, 2, 4)]); P[0] += v3(-sx * 0.03, 0.09, -sz * 0.03); grat(h, P, 0.085, 0.06, ecken=5)
    for teil in h.stuecke[dach:]: teil["licht"] = 0.7  # wie bei der Kaserne: Die Kehlen neben dem Grat wären aus der Karte schwarze Striche
    h.balken((-0.70, 3.54, 0), (0.70, 3.54, 0), 0.17, 0.15, 0.0, 2)
    bahn = lambda t, luft: v3(0, np.interp(t, st, y), np.interp(t, st, hz)) + eins(v3(0, np.interp(t + 0.02, st, hz) * -1 + np.interp(t - 0.02, st, hz), np.interp(t + 0.02, st, y) - np.interp(t - 0.02, st, y))) * luft
    for s in (1, -1):  # Tuchbahn mit dem Zeichen, vorn und hinten über den First gelegt
        P = [v3(0, 3.655, 0)] + [bahn(t, 0.15) for t in (0.95, 0.80, 0.64, 0.48, 0.32)]; G = dachtuch(h, [q * [1, 1, s] for q in P], 0.92, quer=(s, 0, 0)); aufnaeher(h, G, AEHRE, 0.5, 0.60, 0.36, luft=0.04); saumband(h, G)
    # Mast und Banner
    h.stamm((0, 3.4, 0), (0.02, 4.56, 0), 0.058, 0.044, 0.01, 1, 6, "stange", (None, None)); h.gedreht((0.02, 4.54, 0), [(0.03, 0), (0.08, 0.03), (0.08, 0.08), (0.0, 0.20)], 6, "bronze", kante=30); w = np.radians(24); laengs, quer = v3(COS(w), 0, SIN(w)), v3(-SIN(w), 0, COS(w)); G = []
    for v in np.linspace(0, 1, 3): L = 1.50 * (0.76 + 0.24 * abs(2 * v - 1)); a = np.linspace(0, 1, 9)[:, None]; G.append(v3(0.03, 4.50 - 0.92 * v, 0) + laengs * (a * L) + quer * (0.12 * a * SIN(a * 6.0 + v * 0.6)) - OBEN * (0.12 * a ** 1.6))
    h.tuch(G, "banner", 0.02); [aufnaeher(h, G, AEHRE, 0.40, 0.55, 0.33, s, 0.024) for s in (1, -1)]
    # Vorräte, auf jeder Seite andere. Sie stehen im Schatten, sollen aber das Erste sein, was man sieht: licht macht ihn halb so dunkel
    vorrat = len(h.stuecke)
    fass(h, (-0.84, 0.17, 1.06), 0.30, 0.74, um_y=20); fass(h, (-0.24, 0.17, 1.12), 0.26, 0.60, "frucht", um_y=70); von = len(h.stuecke); fass(h, (0, 0, 0), 0.24, 0.56, boden=True, um_y=30); stellen(h, von, (-0.66, 1.15, 0.72), um_x=90, um_y=-8)
    sack(h, (0.34, 0.17, 1.14), 0.25, 0.50, "korn"); sack(h, (0.86, 0.17, 1.04), 0.28, 0.58, um_y=100); sack(h, (0.56, 0.55, 0.90), 0.26, 0.50, um_y=60); kiste(h, (0.52, 0.17, 0.86), (0.60, 0.40, 0.34)); korb(h, (0.62, 0.17, 1.32), 0.16, 0.22)
    for x in (-0.14, 0.24): garbe(h, (x, 1.70, 1.12 + r.normal() * 0.03), 0.10, r.uniform(0.36, 0.46))
    for x, y_, l in ((-1.29, 0.33, 1.0), (-0.97, 0.33, 0.96), (-1.27, 0.64, 0.92), (-0.95, 0.63, 0.98), (-1.10, 0.92, 0.90)): h.stamm((x, y_, -l + r.normal() * 0.04), (x, y_ + 0.01, l * 0.72 + r.normal() * 0.05), 0.160, 0.150, 0.02, 1, 7, enden=("hirn0", "hirn2"))
    for m, g in (((1.13, 0.37, 0.14), (0.46, 0.38, 0.52)), ((1.12, 0.36, -0.46), (0.44, 0.36, 0.60)), ((1.10, 0.35, -0.98), (0.46, 0.35, 0.36)), ((1.10, 0.74, -0.12), (0.42, 0.36, 0.62)), ((1.08, 0.72, -0.74), (0.40, 0.34, 0.48))): x = m[0] + g[0] / 2; h.quader(((x + 0.76) / 2, m[1], m[2]), (x - 0.76, g[1], g[2]), fase=0.04, uneben=0.08, ohne="u" if m[2] - g[2] / 2 < -0.72 else "ul")
    kiste(h, (-0.60, 0.17, -1.10), (0.62, 0.50, 0.50), um_y=4); kiste(h, (0.12, 0.17, -1.12), (0.56, 0.44, 0.44), um_y=-6); kiste(h, (-0.58, 0.655, -1.08), (0.50, 0.42, 0.42), um_y=-5); sack(h, (0.72, 0.17, -1.06), 0.26, 0.54)
    for s in h.stuecke[vorrat:]: s["licht"] = 0.6
    geruest(h, 1.5, 1.5)
    h.stamm((-0.33, 1.71, 1.20), (-0.33, 1.73, 1.47), 0.030, 0.026, 0.0, 1, 5, "stange", (None, "hirn3")); laterne(h, (-0.33, 1.26, 1.385), 0.46)  # am vorderen Balken, vor den Vorräten


def giebel(h, x0, x1, unten, dach, z, k, breit=(0.22, 0.38)):
    """Giebelwand aus stehenden Brettern, oben genau unter der Schräge dach(x) geschnitten. k: 1 = Schauseite nach +z, -1 = nach -z."""
    a = x0; i = 0
    while a < x1 - 0.05:
        b = min(a + h.r.uniform(*breit), x1); p = [(a - 0.02, b + 0.02)] if a >= 0 or b <= 0 else [(a - 0.02, 0.0), (0.0, b + 0.02)]; fx, fy, fw, fh, px = FELDER["brett%d" % h.r.integers(5)]; start = h.r.uniform(0, 400); w = h.r.normal(0, h.ton); farbe = np.clip(0.93 + w, 0.7, 1) * v3(1, 0.98, 0.95)
        for l, r in p:
            for s in (k, -k):  # Vorder- und Rückseite
                zz = z + k * 0.014 * (i % 2) + (0 if s == k else -k * 0.045); P = np.array([(l, unten, zz), (r, unten, zz), (r, dach(r), zz), (l, dach(l), zz)]); v = lambda q: fy + 3 + (q - a + 0.02) / (b - a + 0.04) * (fh - 6); T = np.array([(fx + start + (q[1] - unten) * px, v(q[0])) for q in P]); F = np.array([(0, 1, 2), (0, 2, 3)]) if s > 0 else np.array([(0, 2, 1), (0, 3, 2)]); h.netz(P, F, T[F], "haus", 30, farbe)
        a = b; i += 1


def fachwerk(h, a, b, unten, oben, aus, staender=(0, 1), streben=(), dick=0.13, farbe=None):
    """Fachwerkwand von a nach b (x, z): Schwelle, Rähm, Ständer bei den Anteilen staender, Streben = [(von, bis)], dazwischen heller Putz. aus: Richtung nach außen (x, z)."""
    a, b = v3(a[0], 0, a[1]), v3(b[0], 0, b[1]); n = v3(aus[0], 0, aus[1]); t = 0.05; q = eins(b - a)
    for s in (1, -1): p = [a + n * t * s, b + n * t * s]; p = p if (np.cross(b - a, OBEN) @ n) * s > 0 else p[::-1]; flaeche(h, [p[0] + OBEN * unten, p[1] + OBEN * unten, p[1] + OBEN * oben, p[0] + OBEN * oben], "putz", 2, ton=0.02)
    for y in (unten + dick / 2, oben - dick / 2): h.balken(a - q * 0.05 + OBEN * y, b + q * 0.05 + OBEN * y, 0.17, dick, 0.012, 1, farbe=farbe)
    for s in staender: p = zug(a, b, s); h.balken(p + OBEN * (unten + dick * 0.6), p + OBEN * (oben - dick * 0.6), 0.16, 0.13, 0.012, 1, enden=(None, None), oben=q, farbe=farbe)
    for s, z in streben: h.balken(zug(a, b, s) + OBEN * (unten + dick * 0.8), zug(a, b, z) + OBEN * (oben - dick * 0.8), 0.145, 0.11, 0.015, 1, enden=(None, None), oben=n, farbe=farbe)


def zange(h):
    """Schmiedezange, hängt an den Griffen."""
    for k in (1, -1): h.quader((k * 0.028, -0.17, 0.008 * k), (0.026, 0.36, 0.022), np.array([[COS(k * 0.13), SIN(k * 0.13), 0], [-SIN(k * 0.13), COS(k * 0.13), 0], [0, 0, 1]]), 0, "eisen", "h", 0.02); h.quader((-k * 0.035, -0.42, 0.008 * k), (0.030, 0.16, 0.024), np.array([[COS(-k * 0.25), SIN(-k * 0.25), 0], [-SIN(-k * 0.25), COS(-k * 0.25), 0], [0, 0, 1]]), 0, "eisen", "h", 0.02)


def hammer(h):
    """Schmiedehammer, hängt mit dem Kopf nach oben."""
    h.quader((0, -0.24, 0), (0.045, 0.44, 0.035), None, 0, "stange", "h", 0.02); h.quader((0.01, -0.02, 0.005), (0.24, 0.11, 0.10), None, 0.018, "eisen", "h", 0.03)


def smithy(h):
    """Schmiede: Giebel nach vorn, offen, links ein großer viereckiger Steinkamin, dunkles Schieferdach. Esse, Amboss, Trog, auf dem Giebel ein großer Hammer."""
    r = h.r; mauer(h, (-1.47, -1.47, 1.47, 1.40, -0.02), (-1.44, -1.44, 1.44, 1.38, 0.07), 1, "bruchstein", 0, "bruchstein", 2)
    # Kamin mit Esse: unten breit, über der Schulter schlank
    k = [(-1.47, -0.98, -0.44, 0.14), (-1.46, -0.97, -0.45, 0.13), (-1.42, -0.94, -0.48, 0.08), (-1.38, -0.90, -0.56, 0.04)]; ys = (1.24, 1.55, 2.05, 4.34)
    mauer(h, (-1.47, -0.98, -0.44, 0.62, 0.05), (-1.45, -0.98, -0.46, 0.58, 0.64), 1, bauch=0, dach="fels"); mauer(h, (-1.47, -0.975, -1.22, 0.14, 0.62), (-1.47, -0.975, -1.22, 0.14, 1.26), 1, teile=1); mauer(h, (-0.69, -0.975, -0.44, 0.14, 0.62), (-0.69, -0.975, -0.44, 0.14, 1.26), 1, teile=1)
    flaeche(h, [(-1.27, 1.25, -0.44), (-0.64, 1.25, -0.44), (-0.64, 1.25, 0.13), (-1.27, 1.25, 0.13)], "kohle")
    for e in ([(-1.24, -0.30), (-0.67, -0.30)], [(-1.215, 0.10), (-1.215, -0.32)], [(-0.695, -0.32), (-0.695, 0.10)]): flaeche(h, [(e[0][0], 0.63, e[0][1]), (e[1][0], 0.63, e[1][1]), (e[1][0], 1.27, e[1][1]), (e[0][0], 1.27, e[0][1])], "esse"); h.stuecke[-1]["stoff"] = 2  # Feuerwand
    for i in range(3): mauer(h, (*k[i], ys[i]), (*k[i + 1], ys[i + 1]), (1, 2, 4)[i], bauch=0.015 if i else 0)
    h.quader((-0.935, 1.34, 0.10), (1.10, 0.24, 0.20), fase=0.035, uneben=0.05); [h.quader((x + r.normal() * 0.01, y, 0.03), (0.25, 0.20, 0.26), fase=0.025, uneben=0.06, ohne="huo") for x in (-1.355, -0.555) for y in (0.73, 0.94, 1.14)]; ecksteine(h, (*k[1], 0), (*k[0], 1.5), 0.05, 1.45, (2, 3), vor=0.018); ecksteine(h, (*k[2], 2.05), (*k[3], 4.34), 2.10, 4.28, hoch=(0.28, 0.42))
    for m, g in (((-0.97, 4.42, 0.04), (1.08, 0.21, 0.26)), ((-0.97, 4.42, -0.90), (1.08, 0.21, 0.26)), ((-1.38, 4.41, -0.43), (0.26, 0.20, 0.70)), ((-0.56, 4.41, -0.43), (0.26, 0.20, 0.70))): h.quader(m, g, fase=0.03, uneben=0.06)
    q = [(-1.27, -0.05), (-0.67, -0.05), (-0.67, -0.81), (-1.27, -0.81)]; flaeche(h, [(x, 3.78, z) for x, z in q], "glut"); h.stuecke[-1]["stoff"] = 2; h.feuer.append(((-0.94, 3.86, -0.40), 0.45, 1.0))
    for i in range(4): (x0, z0), (x1, z1) = q[(i + 1) % 4], q[i]; flaeche(h, [(x0, 3.78, z0), (x1, 3.78, z1), (x1, 4.36, z1), (x0, 4.36, z0)], "bruchstein", farbe=v3(0.34, 0.29, 0.30))  # Schacht: rußig, unten Glut
    von = len(h.stuecke); w = np.arange(9) * 2 * PI / 9; h.deckel(np.stack([COS(w) * 0.29, np.zeros(9), -SIN(w) * 0.34], 1), "glut", stoff="glow", mitte=(0, 0.20, -0.05), farbe=v3(1, 1, 1), zeigt=OBEN); stellen(h, von, (-0.95, 0.65, 0.04))
    for a in (0.5, 1.7, 2.8): h.brocken((-0.95 + COS(a) * 0.31, 0.68, 0.06 + SIN(a) * 0.36), (0.15, 0.12, 0.14), 5, feld="kohle")
    # Wände: unten Stein, oben Fachwerk. Hinten Brennholz unter der Traufe
    mauer(h, (-1.36, -1.20, 1.35, -1.00, 0.05), (-1.34, -1.19, 1.33, -1.01, 0.74), 1, bauch=0.01); fachwerk(h, (-1.30, -1.10), (1.30, -1.10), 0.72, 1.98, (0, -1), (0, 0.36, 0.70, 1), ((0.03, 0.33), (0.97, 0.73)))
    mauer(h, (1.12, -1.10, 1.36, 1.20, 0.05), (1.14, -1.10, 1.34, 1.18, 0.74), 1, bauch=0.01, dach="fels", teile=3); fachwerk(h, (1.24, -1.10), (1.24, -0.02), 0.72, 1.98, (1, 0), (0, 1), ((0.06, 0.94),))
    holzstapel(h, -0.52, 1.30, 0.0, 1.0, -1.49, -1.20, 0.095); h.brett((1.23, 0.78, 0.02), (1.23, 0.78, 1.15), 0.34, 0.07); mauer(h, (-1.45, 0.58, -1.22, 1.18, 0.05), (-1.43, 0.58, -1.24, 1.17, 0.64), 1, bauch=0, dach="fels")
    # Pfosten und Dach
    for x in (-1.32, 1.32): h.balken((x, 0.05, 1.28), (x * 0.99, 1.92, 1.27), 0.24, 0.24, 0.03, 2, ende=0.94, enden=(None, None), dreh=r.normal() * 3)
    h.balken((1.32, 2.00, -1.62), (1.32, 1.99, 1.50), 0.20, 0.19, 0.02, 1); h.balken((-1.32, 2.00, 0.12), (-1.32, 1.99, 1.50), 0.20, 0.19, 0.02, 1); h.balken((-1.32, 2.00, -1.62), (-1.32, 2.00, -0.86), 0.20, 0.19, 0.0, 1)
    h.balken((-1.50, 2.00, 1.27), (1.50, 2.02, 1.27), 0.18, 0.20, 0.02, 2); h.balken((-1.45, 2.06, -1.30), (1.45, 2.06, -1.30), 0.16, 0.16, 0.02, 1)
    x = np.array([1.80, 1.36, 0.90, 0.44, 0.0]); y = np.array([2.02, 2.27, 2.62, 3.00, 3.40]); st = np.concatenate([[0], np.cumsum(np.hypot(np.diff(x), np.diff(y)))]); st /= st[-1]; ort = lambda s, t, z: v3(s * np.interp(t, st, x), np.interp(t, st, y), z)
    for s, z0, z1, t0, t1, reihen in ((1, -1.66, 1.66, 0, 1, 6), (-1, 0.0, 1.66, 0, 1, 6), (-1, -1.66, -0.84, 0, 1, 6), (-1, -0.84, 0.0, 0.68, 1, 2)):
        t = np.linspace(t0, t1, 5); schindeln(h, [ort(s, q, (z0 + z1) / 2) for q in t], (0, 0, -s), lambda q, b=(z1 - z0) / 2: b, "schiefer", reihen, 0.38, 0.045, schief=2.0, luft=0.015)
        o = np.array([[ort(s, q, z) for z in (z0, z1)] for q in t]); u = o - [0, 0.09, 0]; h.loft([[o[i, 0], o[i, 1], u[i, 1], u[i, 0]] for i in range(5)], "bretter", "v", kappen=("brett1", None), farbe=v3(0.30, 0.31, 0.40))
    for s in (-1, 1):
        for z in (1.60, -1.60): h.balken((s * 1.775, 2.025, z), (-s * 0.02, 3.42, z), 0.15, 0.20, 0.0, 2, enden=("hirn4", None))
    h.balken((0, 3.46, -1.78), (0, 3.46, 1.81), 0.18, 0.16, 0.0, 1)
    for z, k in ((1.28, 1), (-1.38, -1)): giebel(h, -1.42, 1.42, 2.0, lambda q: np.interp(abs(q), x[::-1], y[::-1]) - 0.045, z, k)
    G = []  # Steiles Vordach aus Tuch mit dem Amboss: So geneigt sieht man ihn aus der Karte und als Figur gleich gerade. Auf der Dachseite wäre er immer für eine der beiden schief
    for v in np.linspace(0, 1, 5): a = np.linspace(-1, 1, 11); G.append(np.stack([a * (0.80 + 0.66 * v), 2.74 - 0.70 * v - 0.05 * SIN(PI * v) - 0.05 * v * COS(a * PI * 1.5) ** 2, np.full(11, 1.39 + 0.44 * v)], 1))
    h.tuch(G, "tuch", 0.03); saumband(h, G, 0.08); aufnaeher(h, G, AMBOSS, 0.5, 0.50, 0.36, luft=0.03)
    # Plane auf dem Dach
    P = [ort(-1, t, 0) + eins(v3(-0.75, 1, 0)) * 0.12 for t in (0.66, 0.84)] + [v3(-0.11, 3.585, 0), v3(0.11, 3.585, 0)] + [ort(1, t, 0) + eins(v3(0.75, 1, 0)) * 0.12 for t in (0.84, 0.64, 0.44, 0.24)]; G = dachtuch(h, [q - v3(0, 0, 0.36) for q in P], 1.0, quer=(0, 0, -1), teile=5, schraeg=0.10); saumband(h, G)
    h.balken((-0.84, 2.62, 1.36), (0.84, 2.64, 1.36), 0.15, 0.17, 0.0, 1, enden=(None, None)); h.balken((0, 2.70, 1.35), (0.01, 3.36, 1.35), 0.16, 0.14, 0.0, 1, enden=(None, None))  # Kehlbalken und Firstsäule
    von = len(h.stuecke); h.balken((0, -0.10, 0), (0, 0.62, 0), 0.115, 0.115, 0.0, 1, feld="stange", enden=(None, "hirn3"), farbe=v3(1, 0.97, 0.92)); h.quader((0.02, 0.44, 0), (0.66, 0.27, 0.27), feld="eisen", fase=0.05, uneben=0.06, farbe=v3(1, 1, 1))
    for q in (0.02, 0.09): t = np.arange(6) * PI / 3; h.seil(np.stack([0.095 * COS(t), q + 0.02 * SIN(t + q * 40), 0.095 * SIN(t)], 1), 0.03, 4, True)
    stellen(h, von, (0.02, 3.52, 1.50), um_z=-13)  # der große Hammer auf dem Giebel: das Zeichen im Umriss
    # Werkplatz
    h.stamm((0.06, 0.05, 0.94), (0.06, 0.56, 0.94), 0.27, 0.25, 0.0, 1, 9); von = len(h.stuecke); h.quader((0, 0.05, 0), (0.34, 0.10, 0.26), feld="eisen", fase=0.02, uneben=0.02); h.quader((0, 0.15, 0), (0.20, 0.14, 0.15), feld="eisen", fase=0.02, uneben=0.02)
    h.loft([[(x_, y_ * b + 0.28 + o_, z_ * d) for y_, z_ in ((-1, -1), (-1, 1), (1, 1), (1, -1))] for x_, b, d, o_ in ((-0.27, 0.055, 0.10, 0.0), (-0.24, 0.075, 0.11, 0.0), (0.12, 0.075, 0.11, 0.0), (0.22, 0.055, 0.08, 0.015), (0.44, 0.012, 0.015, 0.05))], "eisen", "v", kappen=("eisen", "eisen"), kante=40)
    klinge = [(-0.30, 0.012, 0.022), (-0.05, 0.016, 0.034), (0.22, 0.014, 0.030), (0.36, 0.004, 0.004)]; h.loft([[(x_, 0.375 + y_ * b, z_ * d) for y_, z_ in ((-1, 0), (0, 1), (1, 0), (0, -1))] for x_, b, d in klinge], "gluteisen", "v", stoff="glow", strecken=(0.2, 0.8), versatz=0.1, farbe=v3(1, 1, 1), kante=20); stellen(h, von, (0.06, 0.56, 0.94), um_y=14)
    von = len(h.stuecke)
    for z in (0.17, -0.17): h.brett((-0.42, 0.24, z), (0.42, 0.24, z), 0.36, 0.05, v3(0, -0.25, np.sign(z)))
    for q in (0.38, -0.38): h.brett((q, 0.02, 0), (q, 0.48, 0), 0.36, 0.05, v3(np.sign(q), 0, 0))
    flaeche(h, [(-0.37, 0.37, 0.16), (0.37, 0.37, 0.16), (0.37, 0.37, -0.16), (-0.37, 0.37, -0.16)], "wasser"); stellen(h, von, (0.78, 0.06, 1.02), um_y=-8)
    kiste(h, (-0.82, 0.06, 0.98), (0.66, 0.40, 0.52), um_y=5); w = np.arange(8) * PI / 4 + 0.39; h.deckel(np.stack([-0.82 + COS(w) * 0.30, np.full(8, 0.45), 0.98 - SIN(w) * 0.23], 1), "kohle", mitte=(-0.80, 0.66, 0.98), zeigt=OBEN)
    h.balken((-0.28, 1.62, -0.99), (1.16, 1.64, -0.99), 0.05, 0.07, 0, 1)
    for x, werkzeug in ((-0.05, zange), (0.33, hammer)):  # groß genug, dass man sie von vorn erkennt
        von = len(h.stuecke); werkzeug(h)
        for s in h.stuecke[von:]: s["P"] = s["P"] * 1.6
        stellen(h, von, (x, 1.66, -0.93), um_z=r.normal() * 4)
    h.feuer.append(((-0.95, 0.95, 0.20), 0.95, 0.9)); geruest(h, 1.5, 1.5)


def study(h):
    """Denkerhütte: steiles Kegeldach aus fünf bemalten Häuten, an der Spitze ein Hörnerpaar. Darüber ein Stern aus Tuch, seine fünf Zipfel liegen auf den Nähten.
    Vorn ein Bogen aus zwei Stoßzähnen mit Vorhang, daneben der bemalte Stein mit der Spirale und die Glutschale."""
    r = h.r; ph = r.random(4) * 6.28; profil = np.array([(0.09, 3.44), (0.20, 3.06), (0.38, 2.62), (0.63, 2.16), (0.92, 1.74), (1.21, 1.40), (1.43, 1.16)]); st = np.concatenate([[0], np.cumsum(np.sqrt((np.diff(profil, axis=0) ** 2).sum(1)))]); st /= st[-1]
    def dach(w, t, luft=0.0):
        """Punkt auf den Häuten, w: Winkel (0 = vorn), t: 0 Spitze, 1 Saum. An den zehn Stangen steht die Haut vor, dazwischen hängt sie durch. Vorn hebt sich der Saum über den Eingang."""
        durch = (1 - COS(10 * w)) / 2; q, y = np.interp(t, st, profil[:, 0]), np.interp(t, st, profil[:, 1]); hub = max(0, 1 - abs(SIN(w) * 1.43 / 0.66) ** 1.6) * (COS(w) > 0); q = q * (1 - 0.055 * durch * min(1, t * 1.5)) + 0.02 * t * SIN(3 * w + ph[0]) + luft * 0.8
        return v3(q * SIN(w) + 0.05 * max(0, y - 1.2) ** 1.5 - 0.03, y + durch * 0.10 * t ** 3 + hub * 0.52 * np.clip(t * 2.4 - 1.4, 0, 1) + luft * 0.6, q * COS(w) - 0.04)
    n = 30; w = np.radians(-36 + 12 * np.arange(n)); R = np.array([[dach(a, t) for a in w] for t in st]); x0, y0, fw, fh, px = FELDER["haut"]; j = np.arange(n + 1) / n * fw + x0; T = np.stack(np.broadcast_arrays(j[None, :], (y0 + 1 + st * (fh - 2))[:, None]), -1)
    h.loft(R, "haut", uv=T, um=True, kante=34, farbe=v3(1, 1, 1)); innen = np.array([(1.02 * SIN(a), 1.28, 1.02 * COS(a)) for a in w]); h.loft([R[-1], innen], "haut", "u", um=True, strecken=(0.1, 0.5), farbe=v3(0.55, 0.5, 0.55))
    saum = [R[-1] + v3(0, 0.06, 0) - 0.03 * eins(R[-1] * [1, 0, 1]), R[-1] + v3(0, 0.05, 0) + 0.018 * eins(R[-1] * [1, 0, 1]), R[-1] + v3(0, -0.03, 0) + 0.035 * eins(R[-1] * [1, 0, 1]), R[-1] + v3(0, -0.13, 0) + r.normal(0, 0.012, (n, 3)), R[-1] + v3(0, -0.02, 0) - 0.05 * eins(R[-1] * [1, 0, 1])]; h.loft(saum, "fell", "u", um=True, strecken=(0, 1), kante=75, farbe=v3(1, 1, 1))  # Pelz am Saum
    for y in (0.0, 0.44, 0.88): h.loft([[(q * SIN(a), z, q * COS(a)) for a in np.arange(20) * PI / 10] for q, z in ((1.19, y), (1.17, y + 0.45))], "korb", "u", um=False, strecken=(1, 0), ton=0.03)  # geflochtene Wand
    for k in range(1, 10): a = np.radians(36 * k); innen = k == 5; o = dach(a, 0.92 if innen else 0.985); h.stamm((o[0] * 0.985, 0, o[2] * 0.985), (o[0] * 0.97, o[1] - (0.08 if innen else 0.02), o[2] * 0.97), 0.062 * r.uniform(0.9, 1.15), 0.05, 0.02, 1, 6, enden=(None, None))  # innen: Der hinterste stünde sonst mitten in der Sternkarte
    # Stern aus Tuch über der Spitze: fünf Zipfel auf den Nähten
    for k in range(5):
        m = np.radians(36 + 72 * k); lang = 0.66 * r.uniform(0.95, 1.05); G = []
        for i, t in enumerate(np.linspace(0.03, lang, 7)): q = max(np.interp(t, st, profil[:, 0]), 0.05); breit = np.interp(t, [0.03, 0.26, lang], [q * 0.63, 0.285, 0.012]); G.append([dach(m + a * min(breit / q, 0.63), t, 0.034 - 0.022 * abs(a)) for a in (-1, -0.5, 0, 0.5, 1)])
        h.tuch(G, "tuch", 0.02, hinten=False); G = np.array(G)
        for a, b in ((0, 1), (4, 3)):  # heller Saum an beiden Kanten
            p = np.stack([G[:, a], G[:, a] + (G[:, b] - G[:, a]) * np.minimum(0.034 / np.maximum(np.sqrt(((G[:, b] - G[:, a]) ** 2).sum(1)), 1e-6), 0.9)[:, None]], 1) + v3(0, 0.012, 0) + 0.012 * eins(v3(SIN(m), 0, COS(m))); h.loft(p[:, ::1 if a else -1], "tuch", "u", zu=False, um=False, strecken=(0.4, 0.6), farbe=v3(1, 0.95, 0.82), kante=60)
    # Spitze: Stangenenden, Seil, Hörner
    spitze = dach(0, 0) * [1, 1, 0] + v3(0, 0, -0.04)
    for a, l in ((0.4, 0.24), (2.3, 0.18), (4.4, 0.26)): c, s = COS(a), SIN(a); h.stamm(spitze + v3(0.06 * c, -0.30, 0.06 * s), spitze + v3(-0.4 * l * c, l, -0.4 * l * s), 0.045, 0.034, 0.0, 1, 5, "stange", (None, "hirn3"))
    e = np.arange(8) * PI / 4
    for y, q in ((-0.02, 0.115), (0.045, 0.105)): h.seil(spitze + np.stack([q * COS(e), y + 0.02 * SIN(e + y * 60), q * SIN(e)], 1), 0.032, 4, True)
    g = np.radians(16)
    for s in (-1, 1):  # Die Spitzen biegen nach außen und sind dunkel: Nach innen gebogen und einfarbig hält man das Paar für eine Mondsichel
        P = weich([(0, 0.02, 0), (0.24, 0.00, 0), (0.42, 0.16, 0.03), (0.44, 0.40, 0.05), (0.54, 0.60, 0.06), (0.76, 0.70, 0.06)], 7) * [s, 1, 1]; P = np.stack([P[:, 0] * COS(g) + P[:, 2] * SIN(g), P[:, 1], P[:, 2] * COS(g) - P[:, 0] * SIN(g)], 1) + spitze + v3(0, 0.05, 0.05); h.gruppe = "haus"; von = len(h.stuecke); grat(h, P, 0.098, 0.014, "putz", 6, (None, None)); stellen(h, von)
        q = h.stuecke[-1]; t = np.sqrt(((q["P"][:, :, None] - P) ** 2).sum(-1)).argmin(-1) / (len(P) - 1); q["C"] = q["C"] * zug(v3(1, 1, 1), v3(0.09, 0.065, 0.07), np.clip((t - 0.62) / 0.16, 0, 1)[..., None])
    # Eingang: zwei Stoßzähne, dazwischen der Vorhang
    for s in (-1, 1): P = weich([(s * 0.60, -0.02, 1.32), (s * 0.70, 0.55, 1.41), (s * 0.60, 1.18, 1.40), (s * 0.30, 1.66, 1.36), (-s * 0.10, 1.86 + 0.05 * s, 1.36 + 0.03 * s)], 8); grat(h, P, 0.115, 0.030, "putz", 7, (None, None))
    e = np.arange(7) * 2 * PI / 7; h.seil(np.stack([0.13 * COS(e), 1.80 + 0.09 * SIN(e), 1.37 + 0.10 * SIN(e)], 1), 0.03, 4, True)
    h.stamm((-0.50, 1.40, 1.25), (0.50, 1.42, 1.25), 0.034, 0.034, 0.0, 1, 5, "stange", ("hirn3", "hirn3")); t = np.linspace(0, 1, 13); G = []
    for v in np.linspace(0, 1, 4): q = np.linspace(-1, 1, 13) * zug(0.42, 0.50, v); G.append(np.stack([q, 1.45 - 1.38 * v - 0.03 * np.abs(SIN(t * PI * 3)) * (v == 1), 1.24 + 0.040 * COS(t * PI * 6 + 0.4 * v) * (0.35 + v)], 1))
    h.tuch(G, "tuch", 0.03); aufnaeher(h, G, SPIRALE, 0.5, 0.42, 0.24, luft=0.035)
    # Der bemalte Stein
    von = len(h.stuecke); umriss = [(-0.27, 0), (-0.29, 0.75), (-0.25, 1.45), (-0.13, 1.90), (0.05, 2.02), (0.20, 1.80), (0.28, 1.25), (0.30, 0.55), (0.27, 0)]; vorn = np.array([(x, y, 0.15 - 0.03 * (y / 2)) for x, y in umriss]); rand = np.array([(x * 1.10, y * 1.012, 0.06) for x, y in umriss]); hint = np.array([(x * 0.92, y * 0.985, -0.13) for x, y in umriss])
    h.loft([hint, rand, vorn], "fels", "u", kappen=("fels", "fels"), kante=22, farbe=v3(1, 0.98, 0.97)); G = [[(x, y, 0.15 - 0.03 * y / 2) for x in (-0.25, 0.25)] for y in (1.85, 0.05)]; aufnaeher(h, G, SPIRALE, 0.5, 0.29, 0.215, luft=0.012, farbe=OCKER)
    for x, y, q in ((-0.13, 0.98, 0.05), (0.02, 0.96, 0.05), (0.17, 0.99, 0.05)): aufnaeher(h, G, [[(COS(a), SIN(a)) for a in np.arange(7) * 2 * PI / 7]], 0.5 + x * 2, (1.85 - y) / 1.8, q, luft=0.012, farbe=OCKER)
    aufnaeher(h, G, [[(-1, -0.16), (-0.5, 0.18), (-0.5, 0.46), (-1, 0.12)], [(-0.5, 0.18), (0, -0.16), (0, 0.12), (-0.5, 0.46)], [(0, -0.16), (0.5, 0.18), (0.5, 0.46), (0, 0.12)], [(0.5, 0.18), (1, -0.16), (1, 0.12), (0.5, 0.46)]], 0.5, 0.70, 0.22, luft=0.012, farbe=OCKER); stellen(h, von, (-1.13, 0, 1.20), um_y=-10, um_z=3)
    topf(h, (-0.80, 0, 1.36), 0.10, 0.17); h.stuecke[-1]["C"][:] = v3(*OCKER) * 0.9
    # Glutschale auf drei Beinen
    von = len(h.stuecke)
    for a in (0.5, 2.6, 4.7): h.stamm((0.27 * COS(a), 0, 0.27 * SIN(a)), (0.10 * COS(a + 0.2), 0.72, 0.10 * SIN(a + 0.2)), 0.045, 0.035, 0.01, 1, 5, "stange", (None, None))
    h.gedreht((0, 0.58, 0), [(0.10, 0), (0.24, 0.09), (0.31, 0.24), (0.27, 0.25)], 9, "fels", kappen=("fels", None), uneben=0.03, kante=40, dreh=0); w = np.arange(9) * 2 * PI / 9; h.deckel(np.stack([COS(w) * 0.27, np.full(9, 0.828), -SIN(w) * 0.27], 1), "glut", stoff="glow", mitte=(0, 0.93, 0), farbe=v3(1, 1, 1), zeigt=OBEN)
    for a in (0.2, 1.9, 3.8): h.brocken((0.17 * COS(a), 0.86, 0.17 * SIN(a)), (0.13, 0.10, 0.12), 5, feld="kohle")
    stellen(h, von, (1.13, 0, 1.16)); h.feuer.append(((1.13, 1.05, 1.16), 0.75, 0.8))
    for a, b in ((58, 0.36), (100, 0.30), (133, 0.40), (170, 0.34), (222, 0.38), (265, 0.32), (296, 0.36)): a = np.radians(a); von = len(h.stuecke); h.brocken((0, 0.07, 0), (b, r.uniform(0.18, 0.28), 0.24)); stellen(h, von, (1.22 * SIN(a), 0, 1.22 * COS(a)), um_y=np.degrees(a))
    # Hinten eine Sternkarte aus Tuch im Rahmen
    von = len(h.stuecke); G = [[(x, 0.63 + 0.42 * y, 0.05 * (x * x + y * y)) for x in (-0.50, -0.17, 0.17, 0.50)] for y in (1, 0.33, -0.33, -1)]; h.tuch(G, "tuch", 0.03)
    for x in (-0.57, 0.57): h.stamm((x, 0, 0), (x * 0.96, 1.20, 0), 0.036, 0.030, 0.02, 1, 5, "stange", (None, "hirn3"))
    for y in (0.13, 1.09): h.stamm((-0.66, y, 0.02), (0.66, y + 0.02, 0.02), 0.030, 0.030, 0.01, 1, 5, "stange", ("hirn3", "hirn3"))
    p = np.array([(-0.40, 0.20), (-0.20, 0.32), (0.0, 0.18), (0.26, 0.26), (0.34, -0.06), (0.12, -0.28), (-0.22, -0.20)]); q = p * [1.0, 1.05]
    for i, (x, y) in enumerate(q): aufnaeher(h, G, [[(COS(a), SIN(a)) for a in np.arange(6) * PI / 3]], x + 0.5, 0.5 - y / 0.84, (0.050, 0.036, 0.045, 0.062, 0.040, 0.046, 0.080)[i], luft=0.022)
    for i in range(6): d = q[i + 1] - q[i]; l = np.sqrt(d @ d) / 2 - 0.05; m = (q[i] + q[i + 1]) / 2; d = d / np.sqrt(d @ d); n_ = v3(-d[1], d[0], 0)[:2] * 0.010; aufnaeher(h, G, [[tuple(d * l + n_ * s) if k > 0 else tuple(-d * l + n_ * s) for k, s in ((-1, -1), (1, -1), (1, 1), (-1, 1))]], m[0] + 0.5, 0.5 - m[1] / 0.84, 1.0, luft=0.018)
    stellen(h, von, (-0.40, 0, -1.43), um_y=180)
    geruest(h, 1.5, 1.5)


def maul(h, ort, breit, hoch, tief=0.16, dick=0.14, feld="ziegel", licht=(0.8, 1.0)):
    """Glühendes Ofenmaul mit gemauertem Bogen. ort: Mitte unten an der Vorderkante. Die Glut sitzt tief zurück und quillt unten etwas heraus."""
    c = np.asarray(ort, float); q = breit / 2; a = np.linspace(0, PI, 9); innen = [(-q, 0)] + [(-q * COS(x), hoch - q + q * SIN(x)) for x in a] + [(q, 0)]; aussen = [(-q - dick, 0)] + [(-(q + dick) * COS(x), hoch - q + (q + dick) * SIN(x)) for x in a] + [(q + dick, 0)]; n = len(innen); ruck = h.r.normal(0, 0.010, (n, 2)); ruck[[0, -1], 1] = 0
    R = [[(*i, 0), (*(np.array(b) + r), 0.012), (*(np.array(b) + r), -tief - 0.20), (*i, -tief)] for i, b, r in zip(innen, aussen, ruck)]; R = np.array(R) + c; lang = np.concatenate([[0], np.cumsum(np.sqrt((np.diff(np.array(aussen), axis=0) ** 2).sum(1)))]); x0, y0, fw, fh, px = FELDER[feld]; u = x0 + 40 + lang * px * (1.7 if feld == "ziegel" else 1); v = lambda s: np.broadcast_to(y0 + s * min(fh, px * dick), (n, 4)); U = np.broadcast_to(u[:, None], (n, 4))
    h.loft(R, feld, uv=(np.stack([U, v(np.array([0.98, 0.02, 0.98, 0.02]))], -1), np.stack([U, v(np.array([0.02, 0.98, 0.02, 0.98]))], -1)), kante=40, farbe=v3(0.98, 0.95, 0.95))
    x0, y0, fw, fh, px = FELDER["esse"]; P = np.array([(x, y, -tief + 0.02) for x, y in innen]) + c; T = np.array([(x0 + fw * (0.5 + x / breit * 0.45), y0 + fh * (1 - np.clip(y / hoch, 0, 1) * 0.97)) for x, y in innen]); m = P[:1] * 0 + c + v3(0, hoch * 0.3, -tief + 0.02); F = np.array([(i, (i + 1) % n, n) for i in range(n)])[:, ::-1]; h.netz(np.concatenate([P, m]), F, np.concatenate([T, [(x0 + fw * 0.5, y0 + fh * 0.72)]])[F], "glow", 80, v3(1, 1, 1))
    w = np.arange(9) * 2 * PI / 9; h.deckel(np.stack([c[0] + COS(w) * q * 0.96, np.full(9, c[1] + 0.02), c[2] + 0.03 - tief / 2 - SIN(w) * (tief / 2 + 0.05)], 1), "glut", stoff="glow", mitte=c + v3(0, 0.13, -tief * 0.6), farbe=v3(1, 1, 1), zeigt=OBEN); h.feuer.append((c + v3(0, 0.22, 0.16), *licht))


def blasebalg(h, nach, um_y, auf=0.30, lang=0.56, breit=0.40, fuss=0.26):
    """Blasebalg auf einem Klotz: zwei Bretter, dazwischen Lederfalten, vorn die Düse. um_y: Richtung vom Ofen weg."""
    von = len(h.stuecke); z = np.array([0, 0.22, 0.46, 0.70, 0.90, 1.0]); b = np.array([0.10, 0.27, 0.42, 0.50, 0.40, 0.18]) * breit; x = np.concatenate([b, -b[::-1]]); s = np.concatenate([z, z[::-1]]); platte = lambda k, y0, y1: [np.stack([x * k, np.full(12, y0) + s * (y1 - y0), (s * lang - lang / 2) * k + lang / 2], 1)][0]
    h.loft([platte(0.95 if i % 2 == 0 else 0.80, 0.035 + 0.02 * i / 4, 0.035 + auf * i / 4) + v3(0, fuss, 0) for i in range(5)], "leder", "u", strecken=(1, 0), kante=30, farbe=v3(1, 0.97, 0.95))
    for y0, y1 in ((0.0, 0.0), (0.055, 0.035 + auf)): P = platte(1.05, y0, y1) + v3(0, fuss, 0); Q = P + v3(0, 0.040, 0); h.loft([P, Q], "brett0", "u", strecken=(0.35, 0.5), farbe=v3(1, 0.96, 0.9)); h.deckel(Q, "brett3", zeigt=OBEN, farbe=v3(1, 0.96, 0.9)); h.deckel(P, "brett1", zeigt=-OBEN, farbe=v3(0.8, 0.8, 0.8))
    oben = fuss + 0.075 + (auf + 0.04) * 0.80; h.stamm((-0.15, oben + 0.045, lang * 0.80), (0.15, oben + 0.045, lang * 0.80), 0.030, 0.030, 0.0, 1, 5, "stange", ("hirn3", "hirn3")); h.stamm((0, fuss + 0.045, 0.06), (0, fuss + 0.02, -0.20), 0.055, 0.036, 0.0, 1, 6, "bronze", (None, None))
    h.quader((0, fuss / 2, lang * 0.55), (breit * 0.62, fuss, lang * 0.42), feld="fels", fase=0.03, ohne="uo"); stellen(h, von, nach, um_y=um_y)


def markise(h, innen, aussen, zeilen=4, spalten=6, bauch=0.07, streifen=(0.18, 0.5, 0.82), breit=0.12, volant=0.17, luft=0.014, schmal=0.0):
    """Sonnendach aus Tuch zwischen zwei Stangen (innen: die hohe, aussen: die niedrige, je zwei Punkte). An der Außenkante und an beiden Enden hängt ein gezackter Behang, darauf laufen helle Streifen.
    schmal: um diesen Anteil ist der Behang an jeder Ecke schmaler, sonst liegen bei senkrechten Seiten zwei Säume aufeinander und flimmern."""
    i0, i1 = np.asarray(innen, float); a0, a1 = np.asarray(aussen, float)
    if np.cross(a0 - i0, i1 - i0)[1] < 0: i0, i1, a0, a1 = i1, i0, a1, a0
    G = np.array([[zug(zug(i0, i1, u), zug(a0, a1, u), v) - OBEN * (bauch * SIN(PI * v) * (0.75 + 0.25 * COS(u * PI * 4)) + 0.02 * SIN(PI * v) * h.r.normal()) for u in np.linspace(0, 1, spalten + 1)] for v in np.linspace(0, 1, zeilen + 1)])
    h.tuch(G, "tuch", 0.025); raus = eins((a0 + a1 - i0 - i1) * [1, 0, 1]); laengs = eins((i1 - i0) * [1, 0, 1])
    for linie, weg, n in ((G[-1], raus, spalten * 2), (G[::-1, -1], laengs, zeilen * 2), (G[:, 0], -laengs, zeilen * 2)):  # Behang: außen, dann die beiden Enden
        s = np.linspace(schmal, 1 - schmal, n + 1); p = np.stack([np.interp(s, np.linspace(0, 1, len(linie)), linie[:, k]) for k in range(3)], 1) + weg * 0.012 + v3(0, 0.012, 0); h.tuch([p, p + weg * 0.018 - OBEN * volant * 0.55, p + weg * 0.012 - OBEN * volant * (0.55 + 0.45 * (np.arange(n + 1) % 2) * h.r.uniform(0.85, 1.15, n + 1))[:, None]], "tuch", 0.018, farbe=v3(0.94, 0.94, 0.94), seiten=(0, 1, 0.55, 1))
    lang = np.sqrt(((G[-1, -1] - G[-1, 0]) ** 2).sum()); q = breit / lang / 2
    for u in streifen: streif(h, G, u - q, u + q, luft)
    return G


def streif(h, G, u0, u1, luft=0.014, farbe=(1.0, 0.95, 0.82)):
    """Heller Streifen auf der Vorderseite der Tuchbahn G (wie bei Haus.tuch), von der ersten bis zur letzten Zeile, bei den Anteilen u0 bis u1."""
    G = np.asarray(G, float); n = G.shape[1]; an = lambda u: (lambda j: G[:, j] + (G[:, j + 1] - G[:, j]) * (u * (n - 1) - j))(min(int(u * (n - 1)), n - 2)); k = [u0] + [j / (n - 1) for j in range(n) if u0 + 1e-3 < j / (n - 1) < u1 - 1e-3] + [u1]; P = np.stack([an(u) for u in k], 1); N = eins(np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1))); h.loft(P + N * luft, "tuch", "u", zu=False, strecken=(0.3, 0.7), kante=60, um=True, farbe=farbe); h.heften(len(h.stuecke) - 1)


def smelter(h):
    """Schmelze: dicker runder Lehmofen wie ein Bienenkorb, aus Wülsten aufgebaut, mit kurzem krummem Ziegelschlot. Vorn das glühende Maul, zwei Blasebälge, Gussform mit Bronze.
    Hinten links ein Sonnensegel in Volksfarbe über dem zweiten Blasebalg, daneben ein Korb mit grünem Kupfererz."""
    r = h.r; mx, mz = 0.08, -0.17
    h.gedreht((mx, 0, mz), [(0.82, 0), (0.80, 0.30), (0.66, 0.34)], 16, "bruchstein", uneben=0.02, kante=40, strecken=(0.1, 0.5))
    for y0, y1, r0, r1, b in ((0.28, 0.68, 0.745, 0.785, 0.030), (0.65, 1.04, 0.780, 0.755, 0.040), (1.01, 1.38, 0.750, 0.640, 0.045), (1.35, 1.66, 0.635, 0.455, 0.045), (1.63, 1.89, 0.445, 0.235, 0.035)):  # Wülste
        h.gedreht((mx, 0, mz), [(r0 - 0.015, y0), (r0 + b * 0.8, y0 + (y1 - y0) * 0.22), ((r0 + r1) / 2 + b, y0 + (y1 - y0) * 0.58), (r1, y1)], 16, "lehm", uneben=0.007, kante=80, ton=0.02, strecken=(1, 0.3))
        s = h.stuecke[-1]; w = np.arctan2(s["P"][..., 0] - mx, s["P"][..., 2] - mz); y = s["P"][..., 1]; russ = np.clip((y - 1.45) / 0.5, 0, 1) * 0.45 + 0.50 * np.exp(-(w / 0.40) ** 2) * np.clip((y - 0.55) / 0.3, 0, 1) * np.clip((1.75 - y) / 0.8, 0, 1); s["C"] *= (1 - russ[..., None] * [0.80, 0.86, 0.84])
        gruen = sum(np.exp(-((w - a) / q) ** 2) * np.clip((y - u) / 0.35, 0, 1) for a, q, u in ((0.95, 0.24, 0.70), (-1.3, 0.25, 0.95), (2.7, 0.30, 0.60))); s["C"] *= 1 - np.clip(gruen, 0, 1)[..., None] * [0.62, 0.06, 0.26]  # Kupfer läuft grün aus
    for i in range(5):  # Schlot: jede Ziegellage sitzt ein wenig anders
        y = 1.84 + i * 0.138; q = 0.255 - 0.012 * i + (0.035 if i == 4 else 0); h.gedreht((mx + 0.012 * i ** 1.4, 0, mz - 0.008 * i), [(q - 0.07, y - 0.004), (q, y), (q + 0.004, y + 0.132), (q - 0.09, y + 0.138)], 9, "ziegel", uneben=0.025, kante=40, strecken=(1, 0), ton=0.07, farbe=v3(0.86, 0.80, 0.80) * (1 - 0.06 * i) if i < 4 else v3(0.62, 0.78, 0.68))
    sx, sz = mx + 0.012 * 4 ** 1.4, mz - 0.032; h.gedreht((sx, 0, sz), [(0.17, 2.30), (0.17, 2.532)], 9, "fels", um=True, farbe=v3(0.30, 0.25, 0.26)); w = np.arange(9) * 2 * PI / 9; h.deckel(np.stack([sx + COS(w) * 0.18, np.full(9, 2.33), sz - SIN(w) * 0.18], 1), "glut", stoff="glow", farbe=v3(1, 1, 1), zeigt=OBEN); h.feuer.append(((sx, 2.62, sz), 0.30, 0.8))
    maul(h, (mx, 0.24, 0.86), 0.46, 0.50, 0.21); h.quader((mx, 0.115, 0.80), (0.82, 0.23, 0.36), feld="fels", fase=0.03, ohne="uh")
    blasebalg(h, (0.57, 0, 0.36), 44, 0.30, lang=0.53, breit=0.38); blasebalg(h, (-0.57, 0, 0.02), 262, 0.17, lang=0.40, breit=0.42)
    # Gussform: Steinplatte mit einem glühenden und einem fertigen Barren, davor der Stapel
    von = len(h.stuecke); h.quader((0, 0.10, 0), (0.50, 0.20, 0.40), feld="fels", fase=0.025, uneben=0.05, ohne="u"); h.quader((0.0, 0.205, -0.09), (0.36, 0.05, 0.10), feld="gluteisen", fase=0.0, uneben=0.02, ohne="u"); h.stuecke[-1]["stoff"] = 2; h.quader((0.0, 0.205, 0.09), (0.36, 0.05, 0.10), feld="bronze", fase=0.012, uneben=0.02, ohne="u", farbe=v3(1, 1, 1)); stellen(h, von, (-0.68, 0, 0.72), um_y=24)
    # Links ein gestreiftes Sonnendach über dem Arbeitsplatz
    a, b, c, d = v3(-0.42, 2.42, 0.84), v3(-0.40, 2.46, -0.72), v3(-0.94, 2.08, 0.88), v3(-0.94, 2.10, -0.68)
    for p in (a, b, c, d): h.stamm((p[0] * (1 if p[0] < -0.5 else 1.15), 0, p[2] * 0.99), p + v3(0, 0.06, 0), 0.050, 0.040, 0.02, 2, 6, "stange", (None, "hirn3"))
    von = len(h.stuecke)
    for p, q in ((a, b), (c, d)): h.stamm(p + v3(0, 0, 0.12), q - v3(0, 0, 0.12), 0.040, 0.036, 0.01, 1, 5, "stange", ("hirn3", "hirn3"))
    markise(h, (a + v3(0.06, 0.055, 0.04), b + v3(0.06, 0.055, -0.04)), (c + v3(-0.22, 0.02, 0.04), d + v3(-0.22, 0.02, -0.04))); stellen(h, von)
    korb(h, (0.72, 0, -0.74), 0.23, 0.34, "fels"); gr = v3(0.40, 0.86, 0.62); h.stuecke[-1]["C"][:] = gr
    for x, y, z, q in ((0.66, 0.42, -0.70, 0.17), (0.82, 0.41, -0.80, 0.15), (0.72, 0.50, -0.80, 0.14), (0.93, 0.07, -0.42, 0.13), (0.45, 0.06, -0.92, 0.12)): h.brocken((x, y, z), (q, q * 0.8, q), 5, farbe=gr * r.uniform(0.85, 1.0))
    geruest(h, 1.0, 1.0, 2.3, 2.02)


def leiter(h, fuss, kopf, breit=0.30, sprossen=8, r=0.030):
    """Leiter von fuss nach kopf (Mitte)."""
    a, b = np.asarray(fuss, float), np.asarray(kopf, float); quer = eins(np.cross(b - a, OBEN)) * breit / 2
    for s in (-1, 1): h.stamm(a + quer * s * 1.12, b + quer * s, r * 1.15, r, 0.015, 2, 5, "stange", (None, "hirn3"))
    for i in range(sprossen): p = zug(a, b, (i + 0.7) / (sprossen + 0.4)) + h.r.normal(0, 0.008, 3); h.stamm(p - quer * 1.35, p + quer * 1.35, r * 0.72, r * 0.72, 0.0, 1, 4, "stange", ("hirn3", "hirn3"))


def bloomery(h):
    """Rennofen: schlanker, hoher, achteckiger Schacht, unten Bruchstein, oben Lehm, von drei Eisenringen gehalten. Unten glüht das Maul, oben die Gicht.
    Rechts führt eine Leiter auf ein Brett zum Beschicken, links hängt der Erzkorb am Kranbalken. Vorn und hinten ein langes Banner mit einer Flamme."""
    r = h.r; mz = -0.14; acht = np.arange(8) * PI / 4 + PI / 8
    def schicht(teile, feld, kappen=(None, None), **mehr): R = [np.stack([COS(acht) * q / COS(PI / 8) * (1 + r.normal(0, 0.012, 8)), np.full(8, y) + r.normal(0, 0.008, 8), mz - SIN(acht) * q / COS(PI / 8) * (1 + r.normal(0, 0.012, 8))], 1) for q, y in teile]; h.loft(R, feld, "u", kappen=kappen, kante=30, **mehr); return R
    weit = lambda y: np.interp(y, [0.5, 1.45, 2.4, 3.2], [0.62, 0.52, 0.43, 0.36])  # halbe Breite des Schachts
    schicht([(0.84, 0), (0.80, 0.34), (0.70, 0.40)], "bruchstein", strecken=(0, 0.42)); schicht([(0.70, 0.36), (weit(0.95) + 0.02, 0.95), (weit(0.95) - 0.06, 0.97)], "bruchstein"); schicht([(weit(0.93) - 0.015, 0.90), (weit(1.6) + 0.02, 1.60), (weit(1.6) - 0.05, 1.64)], "bruchstein", strecken=(0, 0.72))
    for y0, y1 in ((1.58, 2.18), (2.16, 2.72), (2.70, 3.20)): schicht([(weit(y0) - 0.01, y0), (weit((y0 + y1) / 2) + 0.018, (y0 + y1) / 2), (weit(y1), y1)], "lehm", strecken=(1, 0.2), ton=0.03)
    for s in h.stuecke[-3:]: y = s["P"][..., 1]; s["C"] *= 1 - np.clip((y - 2.2) / 1.0, 0, 1)[..., None] * [0.42, 0.46, 0.44]  # oben verrußt
    for y in (1.22, 2.14, 2.94): q = weit(y) + 0.045; schicht([(q - 0.03, y - 0.075), (q + 0.022, y - 0.055), (q + 0.022, y + 0.055), (q - 0.03, y + 0.075)], "eisen", strecken=(0.0, 1.0), farbe=v3(*EISEN)); [h.quader((sx * (q + 0.035), y, mz + sz * q * 0.2), (0.05, 0.19, 0.07), feld="eisen", fase=0.0, uneben=0.05, farbe=v3(*EISEN) * 0.86) for sx, sz in ((1, 1), (-1, -1))]
    for k in range(8):  # Kranz aus Steinen um die Gicht
        a = k * PI / 4; q = weit(3.2) - 0.02; h.quader((SIN(a) * q, 3.27 + r.normal() * 0.012, mz + COS(a) * q), (0.33, r.uniform(0.17, 0.23), 0.20), np.array([[COS(a), 0, -SIN(a)], [0, 1, 0], [SIN(a), 0, COS(a)]]), 0.025, uneben=0.07, farbe=v3(0.72, 0.68, 0.70) * r.uniform(0.9, 1.1))
    w = np.arange(9) * 2 * PI / 9; h.deckel(np.stack([COS(w) * 0.30, np.full(9, 3.26), mz - SIN(w) * 0.30], 1), "glut", stoff="glow", mitte=(0.02, 3.42, mz), farbe=v3(1, 1, 1), zeigt=OBEN); h.feuer.append(((0, 3.52, mz), 0.5, 1.0)); [h.brocken((COS(a) * 0.17, 3.36, mz + SIN(a) * 0.17), (0.14, 0.11, 0.13), 5, feld="kohle") for a in (0.4, 2.2, 4.3)]
    # Maul, Schlacke, Eisenluppe
    maul(h, (0, 0.16, 0.76), 0.42, 0.46, 0.17, 0.15, "bruchstein", (0.8, 1.0)); h.quader((0, 0.07, 0.72), (0.76, 0.16, 0.24), feld="fels", fase=0.03, ohne="uh")
    for x, z, q, g in ((-0.14, 0.88, 0.26, 0), (0.12, 0.90, 0.22, 0), (-0.02, 0.93, 0.12, 1), (0.28, 0.86, 0.15, 0), (-0.33, 0.90, 0.14, 0), (0.05, 0.82, 0.14, 1)): h.brocken((x, 0.05, z), (q, 0.15, min(q, 0.19)), 6, feld="glut" if g else "kohle", farbe=v3(1, 1, 1)); h.stuecke[-1]["stoff"] = 2 if g else 0; h.stuecke[-2]["stoff"] = 2 if g else 0
    # Banner vorn und hinten am Ring aufgehängt
    for s in (1, -1):
        von = len(h.stuecke); G = []
        for v in np.linspace(0, 1, 7): y = 2.90 - 1.68 * v; a = np.linspace(-1, 1, 7); vorn = weit(y) + 0.085 + 0.035 * np.exp(-((y - 2.14) / 0.10) ** 2) + 0.02 * v; G.append(np.stack([a * (0.36 + 0.015 * SIN(v * 5)), y - 0.14 * (1 - np.abs(a)) * (v == 1), vorn + 0.014 * SIN(a * 6 + v * 4) * (0.3 + v)], 1))
        h.tuch(G, "banner", 0.022); hoch = lambda zeichen, k: [[(x, y * k) for x, y in teil] for teil in zeichen]; aufnaeher(h, G, hoch(FLAMME, 1.35), 0.5, 0.46, 0.28, luft=0.022); aufnaeher(h, G, [[(-0.26, -1.02), (0.26, -1.02), (0.32, -0.52), (0.10, -0.06), (0.02, 0.38), (-0.16, -0.02), (-0.32, -0.52)]], 0.5, 0.46, 0.28, luft=0.032, farbe=(0.93, 0.55, 0.20)); h.stamm((-0.44, 2.92, weit(2.92) + 0.08), (0.44, 2.93, weit(2.92) + 0.08), 0.032, 0.028, 0.0, 1, 5, "stange", ("hirn3", "hirn3"))
        G = np.array(G); [streif(h, G, *u, luft=0.007) for u in ((0.03, 0.10), (0.90, 0.97))]; stellen(h, von, (0, 0, mz), um_y=0 if s > 0 else 180)
    # Leiter und Brett zum Beschicken
    for z in (-0.42, 0.14): h.balken((0.22, 2.50, z), (1.18, 2.52, z), 0.10, 0.11, 0.0, 1); h.balken((0.44, 2.02, z), (0.98, 2.46, z), 0.08, 0.09, 0.0, 1, enden=(None, None))
    for x in (0.60, 0.83, 1.06): h.brett((x, 2.585, -0.60 + r.normal() * 0.03), (x + 0.01, 2.585, 0.33 + r.normal() * 0.03), 0.215, 0.05)
    leiter(h, (0.79, 0, 0.92), (0.80, 2.86, 0.36), 0.30, 9); a = np.linspace(0, 1, 11); h.tuch([np.stack([np.full(11, 1.195 + q), 2.61 - y * (0.75 + 0.25 * (np.arange(11) % 2 if y > 0.3 else np.ones(11))), 0.34 - 0.94 * a], 1) for y, q in ((0, 0), (0.2, 0.02), (0.42, 0.025))], "tuch", 0.02); korb(h, (0.86, 2.61, -0.34), 0.17, 0.24, "kohle")
    # Kran mit Erzkorb
    von = len(h.stuecke); h.balken((0.20, 3.46, mz - 0.30), (-1.02, 3.58, mz + 0.18), 0.10, 0.12, 0.0, 1, ende=0.8); h.balken((-0.30, 2.98, mz - 0.02), (-0.66, 3.50, mz + 0.05), 0.075, 0.085, 0.0, 1, enden=(None, None)); k = v3(-0.76, 0, 0.08); h.seil([k + v3(-0.10, 3.60, 0.03), k + v3(-0.10, 3.38, 0.03), k + v3(0, 1.62, 0)], 0.018, 4); korb(h, k + v3(0, 1.18, 0), 0.20, 0.27, "fels", True); rost = v3(0.95, 0.52, 0.36); h.stuecke[-2]["C"][:] = rost
    for s in (-1, 1): h.seil([k + v3(s * 0.17, 1.44, 0), k + v3(0, 1.66, 0)], 0.014, 4)
    stellen(h, von)
    h.brocken((-0.72, 0.13, -0.62), (0.42, 0.30, 0.40), 7, farbe=rost); h.brocken((-0.80, 0.10, -0.24), (0.26, 0.20, 0.26), 6, farbe=rost * 0.9); h.brocken((-0.84, 0.32, -0.64), (0.20, 0.16, 0.20), 5, farbe=rost)
    h.stamm((-0.72, 0, 0.62), (-0.72, 0.36, 0.62), 0.20, 0.185, 0.0, 1, 8); h.brocken((-0.72, 0.415, 0.62), (0.34, 0.13, 0.24), 7, feld="glut", farbe=v3(1, 1, 1)); h.stuecke[-1]["stoff"] = h.stuecke[-2]["stoff"] = 2; [h.brocken((-0.72 + x, 0.46, 0.62 + z), (q, 0.07, q * 0.8), 5, feld="kohle", farbe=v3(1, 0.85, 0.80)) for x, z, q in ((-0.07, 0.02, 0.15), (0.08, -0.04, 0.12))]; h.feuer.append(((-0.72, 0.62, 0.66), 0.35, 0.6))
    geruest(h, 1.0, 1.0)


def kristall(h, fuss, spitze, r, ecken=6, bauch=0.62, unten=0.55, dreh=None):
    """Gewachsener Kristall: sechs schmale Flächen, zur Spitze hin schräg geschnitten. Jede Fläche nimmt einen eigenen Streifen des Feldes, sonst verschwimmen sie im eigenen Licht."""
    a, b = np.asarray(fuss, float), np.asarray(spitze, float); q, o, l = rahmen(b - a, v3(0, 0, 1) if abs(eins(b - a)[1]) > 0.9 else OBEN); w = np.arange(ecken) * 2 * PI / ecken + (h.r.random() if dreh is None else dreh); k = 1 + h.r.normal(0, 0.10, ecken); lang = np.sqrt(((b - a) ** 2).sum()); R = []
    for t, s in ((0.0, unten), (bauch * 0.75, 1.0), (bauch, 0.97)): schief = h.r.normal(0, 0.10, ecken) * r * (t == bauch) * 2; R.append(a + l * lang * t + l * schief[:, None] + (COS(w) * r * s * k)[:, None] * q + (SIN(w) * r * s * k)[:, None] * o)
    R.append(a + l * lang * (1 + h.r.normal(0, 0.012, ecken))[:, None] + (COS(w) * r * 0.10)[:, None] * q + (SIN(w) * r * 0.10)[:, None] * o); x0, y0, fw, fh, px = FELDER["kristall"]; j = h.r.permutation(ecken); u0 = x0 + 4 + j / ecken * (fw - 8); v = y0 + 2 + (1 - np.array([0, bauch * 0.75, bauch, 1.0])) * (fh - 4); links = np.stack(np.broadcast_arrays(u0[None, :], v[:, None]), -1); rechts = links + [(fw - 8) / ecken * 0.94, 0]
    h.loft(R, "kristall", uv=(links, rechts), kante=12, stoff="glow", farbe=v3(1, 1, 1))


DRUSE = [[(-0.30, 0.62), (-0.24, -0.80), (0.24, -0.80), (0.30, 0.62), (0.0, 1.05)], [(-0.92, -0.02), (-0.62, -0.80), (-0.34, -0.80), (-0.44, 0.12), (-0.80, 0.34)], [(0.42, -0.06), (0.34, -0.80), (0.60, -0.80), (0.88, -0.20), (0.74, 0.12)]]  # drei Kristalle auf einem Fuß


def crystal_shrine(h):
    """Kristallschrein: runder Stufensockel, vier gebogene Steinpfeiler mit Bronzespitzen greifen wie eine Hand um einen großen Kristall. Über die Stufen liegen vier Läufer in Volksfarbe."""
    r = h.r; stufe = ((0.985, 0.0, 0.17), (0.80, 0.17, 0.34), (0.60, 0.34, 0.52)); w = np.arange(20) * 2 * PI / 20
    for i, (q, y0, y1) in enumerate(stufe):  # jede Stufe ein Kranz aus Blöcken: In den Fugen springt der Rand ein wenig
        ruck = 1 - r.uniform(0, 0.022, 20); ring = lambda k, y: np.stack([SIN(w) * q * k * ruck, np.full(20, y) + (r.normal(0, 0.004, 20) if y > 0 else 0), COS(w) * q * k * ruck], 1)
        R = [ring(1.0, y0 - 0.01), ring(1.0, y1 - 0.035), ring(0.97, y1), ring(0.70 if i < 2 else 0.40, y1)]; x0, y_, fw, fh, px = FELDER["stein3"]; steine = [FELDER["stein%d" % k] for k in r.integers(0, 7, 20)]
        for j in range(20):
            k = (j + 1) % 20; f = np.clip(0.90 + r.normal() * 0.09, 0.70, 1) * v3(1, 0.99, 0.98); x0, y_, fw, fh, px = steine[j]; T = np.array([[(x0 + fw * s, y_ + fh * v) for s in (0, 1)] for v in (0.98, 0.10, 0.04)]); P = np.array([R[0][j], R[0][k], R[1][j], R[1][k], R[2][j], R[2][k]]); F = np.array([(0, 1, 3), (0, 3, 2), (2, 3, 5), (2, 5, 4)]); h.netz(P, F, T.reshape(-1, 2)[F], "haus", 40, f)
            fx, fy, fw, fh, px = FELDER["fels"]; mu = np.array([(fx + 256 + p[0] * 180, fy + 96 + p[2] * 90) for p in (R[2][j], R[2][k], R[3][k], R[3][j])]); h.netz([R[2][j], R[2][k], R[3][k], R[3][j]], [(0, 1, 2), (0, 2, 3)], mu[[(0, 1, 2), (0, 2, 3)]], "haus", 40, f)
    h.deckel(np.stack([SIN(w) * 0.26, np.full(20, 0.52), COS(w) * 0.26], 1), "fels", zeigt=OBEN, farbe=v3(0.8, 0.8, 0.85))
    # Pfeiler: Kurve nach außen und über den Kristall, aus vier Steinen gesetzt
    bahn = weich([(1.00, -0.02), (1.045, 0.62), (1.02, 1.25), (0.87, 1.88), (0.56, 2.42), (0.26, 2.74)], 16); dicke = np.interp(np.linspace(0, 1, 17), [0, 0.3, 0.7, 1], [0.165, 0.138, 0.115, 0.060])
    for k in range(4):
        von = len(h.stuecke); tang = eins(np.gradient(bahn, axis=0)); stelle = [0, 4, 8, 12, 15]
        for a, b in zip(stelle, stelle[1:]):
            R = []; dr = r.normal(0, 0.05); gr = r.uniform(0.96, 1.05)
            for i in range(a, b + 1):
                m = v3(0, bahn[i, 1], bahn[i, 0]); aus = v3(0, -tang[i, 0], tang[i, 1]); aus = aus if aus[2] > 0 or i > 12 else -aus; aus = v3(0, tang[i, 0] * -1, tang[i, 1]); d = dicke[i] * gr * (0.93 if i in (a, b) else 1.0); breit = d * 1.12; eck = np.array([(-0.62, -1), (0.62, -1), (1, -0.62), (1, 0.62), (0.62, 1), (-0.62, 1), (-1, 0.62), (-1, -0.62)]); c, s = COS(dr), SIN(dr); eck = eck @ np.array([[c, s], [-s, c]]); R.append(m + (eck[:, 0] * breit)[:, None] * v3(1, 0, 0) + (eck[:, 1] * d)[:, None] * aus)
            h.loft(R, "fels", "u", kappen=("fels", "fels"), kante=35, ton=0.06)
        i = 15; m, l = v3(0, bahn[i, 1], bahn[i, 0]), v3(0, tang[i, 1], tang[i, 0]); q, o, _ = rahmen(l, v3(0, 0, 1)); e = np.arange(6) * PI / 3; R = [m + l * t + (COS(e) * s)[:, None] * q + (SIN(e) * s)[:, None] * o for t, s in ((-0.10, 0.100), (0.02, 0.105), (0.05, 0.082), (0.30, 0.010))]; h.loft(R, "bronze", "v", kappen=(None, "bronze"), kante=35, strecken=(0, 1), farbe=v3(1, 1, 1))
        for y_, s in ((5, 0.0), (10, 0.0)):  # Bronzebänder
            m = v3(0, bahn[y_, 1], bahn[y_, 0]); l = v3(0, tang[y_, 1], tang[y_, 0]); aus = v3(0, -tang[y_, 0], tang[y_, 1]); d = dicke[y_] + 0.018; eck = np.array([(-0.62, -1), (0.62, -1), (1, -0.62), (1, 0.62), (0.62, 1), (-0.62, 1), (-1, 0.62), (-1, -0.62)]) * [d * 1.12, d]; R = [m + l * t + (eck[:, 0] * f)[:, None] * v3(1, 0, 0) + (eck[:, 1] * f)[:, None] * aus for t, f in ((-0.045, 0.90), (-0.035, 1.0), (0.035, 1.0), (0.045, 0.90))]; h.loft(R, "bronze", "v", kante=35, strecken=(0, 1), farbe=v3(0.92, 0.90, 0.88))
        G = []  # Fahne an der Außenseite, am oberen Band festgebunden
        for v in np.linspace(0, 1, 6): i = 10 - 5.9 * v; z, y = np.interp(i, range(17), bahn[:, 0]), np.interp(i, range(17), bahn[:, 1]); G.append([(x * (1 + 0.05 * SIN(v * 7 + k)), y - (0.12 * (1 - abs(x) / 0.15) if v == 1 else 0), z + np.interp(i, range(17), dicke) + 0.036 + 0.010 * COS(x * 22 + v * 5)) for x in (-0.15, -0.075, 0.0, 0.075, 0.15)])
        fahne = len(h.stuecke); h.tuch(G, "tuch", 0.02); aufnaeher(h, G, DRUSE, 0.5, 0.52, 0.125, luft=0.010); G = np.array(G); [streif(h, G, *u, luft=0.007) for u in ((0.0, 0.09), (0.91, 1.0))]; stellen(h, fahne)
        stellen(h, von, um_y=45 + 90 * k, ganz=False)
    # Kristalle: einer groß, darunter ein Kranz aus kleinen
    kristall(h, (0.0, 0.42, 0.0), (0.05, 2.36, -0.02), 0.36, dreh=0.35)
    for a, l, q, s in ((0.3, 0.72, 0.135, 0.42), (1.5, 0.52, 0.115, 0.55), (2.7, 0.80, 0.140, 0.40), (3.9, 0.55, 0.110, 0.60), (5.2, 0.66, 0.125, 0.48)): kristall(h, (SIN(a) * 0.20, 0.46, COS(a) * 0.20), (SIN(a) * (0.20 + s * l), 0.46 + l * 0.86, COS(a) * (0.20 + s * l)), q, 5)
    h.feuer.append(((0, 1.25, 0), 1.15, 0.75, (0.45, 0.86, 1.0)))
    # Läufer über die Stufen
    linie = [(0.50, 0.545), (0.60, 0.540), (0.622, 0.42), (0.632, 0.365), (0.797, 0.362), (0.824, 0.25), (0.835, 0.195), (0.975, 0.192), (1.000, 0.132), (1.002, 0.03)]
    for k in range(4):
        von = len(h.stuecke); G = [[(x * (1 + 0.04 * SIN(i * 1.3)), y + 0.004 * COS(x * 20 + i), np.sqrt(z * z - x * x)) for x in (-0.23, -0.08, 0.08, 0.23)] for i, (z, y) in enumerate(linie)]; h.tuch(G, "tuch", 0.02, hinten=False); [streif(h, G, *u, luft=0.008) for u in ((0.03, 0.13), (0.87, 0.97))]; stellen(h, von, um_y=90 * k)
    geruest(h, 1.0, 1.0)


# Eigene Zeichen aus geraden Kerben (x, y, x, y), y zeigt nach außen: Raute mit Kern, Doppelwinkel, eckige Spirale, Welle, Auge, Sonnenaufgang. Nichts aus einer echten Runenreihe, viele davon sind heute politisch besetzt.
RUNEN = [[(0, 1, 0.62, 0), (0.62, 0, 0, -1), (0, -1, -0.62, 0), (-0.62, 0, 0, 1), (0, 0.22, 0, -0.22)], [(-0.60, 0.05, 0, 0.85), (0, 0.85, 0.60, 0.05), (-0.60, -0.75, 0, 0.05), (0, 0.05, 0.60, -0.75)], [(0.60, 0.85, -0.60, 0.85), (-0.60, 0.85, -0.60, -0.85), (-0.60, -0.85, 0.60, -0.85), (0.60, -0.85, 0.60, 0.25), (0.60, 0.25, -0.05, 0.25), (-0.05, 0.25, -0.05, -0.30)],
    [(-0.90, -0.05, -0.45, 0.60), (-0.45, 0.60, 0, -0.05), (0, -0.05, 0.45, 0.60), (0.45, 0.60, 0.90, -0.05), (-0.70, -0.65, 0.70, -0.65)], [(-0.95, 0, 0, 0.62), (0, 0.62, 0.95, 0), (0.95, 0, 0, -0.62), (0, -0.62, -0.95, 0), (0, 0.20, 0, -0.20)], [(-0.72, -0.20, -0.42, 0.55), (-0.42, 0.55, 0.42, 0.55), (0.42, 0.55, 0.72, -0.20), (-0.90, -0.60, 0.90, -0.60)]]


def kerben(h, striche, dick, lage, luft=0.004):
    """Leuchtende Kerben: striche (x, y, x, y) in Blöcken, dick: halbe Breite, lage(x, y, luft) -> Punkt auf dem Stein. Darunter liegt ein dunkler Rand, so wirkt der Strich eingeschlagen."""
    fx, fy, fw, fh, px = FELDER["kristall"]; sx, sy, sw, sh, px = FELDER["fels"]
    for d, stoff, farbe, T in ((dick * 1.9, "haus", v3(0.34, 0.35, 0.42), [(sx + 40, sy + 40), (sx + 60, sy + 40), (sx + 60, sy + 50), (sx + 40, sy + 50)]), (dick, "glow", v3(1, 1, 1), [(fx + 8, fy + 6), (fx + 30, fy + 6), (fx + 30, fy + 12), (fx + 8, fy + 12)])):
        P, F, U = [], [], []
        for nr, (x0, y0, x1, y1) in enumerate(striche):
            l = luft * (1 if stoff == "haus" else 2.2) + 0.0004 * (nr % 7)  # Striche, die sich treffen, liegen nicht genau aufeinander
            q = np.array([x1 - x0, y1 - y0]); q = q / np.sqrt(q @ q); n = np.array([-q[1], q[0]]) * d; q = q * d * 0.6; i = len(P); P += [lage(x0 - q[0] - n[0], y0 - q[1] - n[1], l), lage(x1 + q[0] - n[0], y1 + q[1] - n[1], l), lage(x1 + q[0] + n[0], y1 + q[1] + n[1], l), lage(x0 - q[0] + n[0], y0 - q[1] + n[1], l)]; F += [(i, i + 1, i + 2), (i, i + 2, i + 3)]; U += [(T[0], T[1], T[2]), (T[0], T[2], T[3])]
        h.netz(P, F, np.array(U, float), stoff, 30, farbe)


def rune_table(h):
    """Runentisch: schwere runde Steinplatte auf einer Säule, darin ein leuchtender Ring aus Zeichen. In der Mitte ein gezacktes Tuch mit dem aufgeschlagenen Buch und einem kleinen Kristall, an den Ecken vier niedrige Steine."""
    r = h.r; mauer(h, (-0.985, -0.985, 0.985, 0.985, -0.02), (-0.965, -0.965, 0.965, 0.965, 0.06), 1, "bruchstein", 0, "bruchstein", 2)
    h.gedreht((0, 0, 0), [(0.62, 0.05), (0.60, 0.15), (0.54, 0.19), (0.30, 0.20)], 12, "fels", uneben=0.02, kante=35); h.gedreht((0, 0, 0), [(0.42, 0.18), (0.31, 0.34), (0.30, 0.52), (0.50, 0.72)], 8, "fels", uneben=0.02, kante=35, farbe=v3(0.86, 0.85, 0.88))
    platte = h.gedreht((0, 0, 0), [(0.48, 0.70), (0.80, 0.755), (0.85, 0.80), (0.845, 0.91), (0.81, 0.945)], 20, "fels", uneben=0.012, kante=35, farbe=v3(1, 1, 1)); von = len(h.stuecke); h.deckel(platte[-1], "fels", mitte=(0, 0.945, 0), zeigt=OBEN, farbe=v3(0.86, 0.85, 0.90))
    oben = lambda x, y, l: v3(x, 0.945 + l, y)
    for q in (0.505, 0.755): w = np.arange(33) * 2 * PI / 32; kerben(h, [(SIN(a) * q, COS(a) * q, SIN(b) * q, COS(b) * q) for a, b in zip(w, w[1:])], 0.011, lambda x, y, l: oben(-x, y, l))
    for k in range(8):
        a = np.radians(22.5 + 45 * k); c, s = COS(a), SIN(a); kerben(h, [tuple(np.array(z) * 0.095) for z in RUNEN[(k * 5 + 1) % 6]], 0.015, lambda x, y, l: oben(s * (0.63 + y) - c * x, c * (0.63 + y) + s * x, l))
    h.heften(von)
    h.feuer.append(((0, 1.10, 0), 0.95, 0.45, (0.40, 0.80, 1.0)))
    for s in (1, -1):  # Läufer über den Tisch, vorn und hinten hängt er mit einer Spitze über die Kante
        linie = [(0.02, 0.968), (0.40, 0.966), (0.80, 0.966), (0.872, 0.925), (0.885, 0.80), (0.880, 0.67), (0.872, 0.54)]; G = np.array([[(x * (1 + 0.03 * SIN(i * 1.7)), y + (0.10 * abs(x) / 0.18 if i == 6 else 0), z + 0.006 * COS(x * 25 + i) * (i > 3)) for x in (-0.18, -0.06, 0.06, 0.18)] for i, (z, y) in enumerate(linie)]); von = len(h.stuecke); h.tuch(G, "tuch", 0.016); [streif(h, G, *u, luft=0.006) for u in ((0.05, 0.14), (0.86, 0.95))]; stellen(h, von, um_y=0 if s > 0 else 180)
    # Buch, leicht zum Leser geneigt
    von = len(h.stuecke); x = np.linspace(-0.245, 0.245, 9); hoch = 0.020 + 0.058 * np.exp(-((np.abs(x) - 0.095) / 0.075) ** 2) + 0.012 * (np.abs(x) > 0.01); hoch[4] = 0.028; fx, fy, fw, fh, px = FELDER["buch"]; P = np.array([(a, y, z) for z in (-0.17, 0.17) for a, y in zip(x, hoch)]); T = np.array([(fx + 2 + (a + 0.245) / 0.49 * (fw - 4), fy + 2 + v * (fh - 4)) for v in (0, 1) for a in x]); F = np.array([f for i in range(8) for f in ((i, i + 9, i + 10), (i, i + 10, i + 1))]); h.netz(P, F, T[F], "haus", 60, v3(1, 1, 1))
    for z, um in ((0.17, 1), (-0.17, -1)): P = np.array([(a, y, z) for a, y in zip(x, hoch)] + [(a, 0.0, z) for a in x]); T = np.array([(fx + 20 + i * 8, fy + 8) for i in range(9)] + [(fx + 20 + i * 8, fy + 14) for i in range(9)]); F = np.array([f for i in range(8) for f in ((i, i + 9, i + 10), (i, i + 10, i + 1))])[:, ::um]; h.netz(P, F, T[F], "haus", 30, v3(0.86, 0.80, 0.70))
    h.quader((0, -0.008, 0), (0.545, 0.024, 0.385), feld="leder", fase=0.0, uneben=0.01, farbe=v3(0.85, 0.72, 0.70)); h.quader((0, -0.05, -0.12), (0.34, 0.09, 0.06), feld="balken0", fase=0.0, ohne="ou"); stellen(h, von, (0.0, 1.012, 0.115), um_x=15, um_y=-7)
    # Kristall im Bronzefuß
    von = len(h.stuecke); h.gedreht((0, 0, 0), [(0.135, 0), (0.12, 0.05), (0.09, 0.075), (0.095, 0.10)], 8, "bronze", "v", kante=40, strecken=(0, 1), farbe=v3(1, 1, 1)); kristall(h, (0, 0.03, 0), (0.02, 0.50, 0.0), 0.095); stellen(h, von, (0.02, 0.964, -0.245)); h.feuer.append(((0.02, 1.3, -0.24), 0.5, 0.5, (0.40, 0.80, 1.0)))
    for (sx, sz), y, k in zip(ECKEN, (0.64, 0.74, 0.60, 0.70), (0, 4, 1, 3)):  # Ecksteine, jeder mit einem Zeichen nach außen
        von = len(h.stuecke); R = []
        for t, b, d in ((0, 0.155, 0.125), (0.45, 0.150, 0.120), (0.82, 0.125, 0.100), (1.0, 0.060, 0.060)): R.append(np.array([(x_ * b * (1 + r.normal() * 0.05), 0.05 + y * t + (0.05 * x_ if t == 1 else 0), z_ * d) for x_, z_ in ((-0.7, 1), (0.7, 1), (1, 0.6), (1, -0.7), (0.6, -1), (-0.6, -1), (-1, -0.7), (-1, 0.6))]))
        h.loft(R, "fels", "u", kappen=(None, "fels"), kante=30); f = lambda a, b, l: v3(a, b + 0.05 + y * 0.52, 0.124 - 0.014 * b + l); kerben(h, [tuple(np.array(z) * 0.075) for z in RUNEN[k]], 0.013, f); stellen(h, von, (sx * 0.80, 0, sz * 0.80), um_y={(-1, 1): -20, (1, 1): 24, (1, -1): 155, (-1, -1): 205}[sx, sz], um_x=5)
    h.grund = (1.0, 1.0)


def workbench(h):
    """Werkbank: halber Baumstamm auf zwei Böcken. Darin steckt das Steinbeil, daneben Steinhammer und ein angefangener Napf, überall Späne. Über einem Ende hängt ein Tuch."""
    r = h.r; oben = 0.70; bogen = np.array([(0.235, oben), (0.240, 0.625), (0.185, 0.535), (0.07, 0.485), (-0.08, 0.485), (-0.19, 0.54), (-0.240, 0.63), (-0.235, oben)]); R = [np.stack([np.full(8, x), bogen[:, 1] + r.normal(0, 0.006, 8) * (bogen[:, 1] < 0.69), bogen[:, 0] * k], 1) for x, k in ((-0.475, 0.97), (-0.16, 1.02), (0.16, 0.98), (0.475, 1.0))]
    h.loft(R, "rinde", "v", zu=False, kante=70, um=False); von = len(h.stuecke); flaeche(h, [(-0.475, oben, 0.228), (0.475, oben, 0.235), (0.475, oben, -0.235), (-0.475, oben, -0.228)], "bretter", 3, farbe=v3(1, 1, 1))
    for i, x in ((0, -0.475), (-1, 0.475)): fx, fy, fw, fh, px = FELDER["hirn1"]; s = 0.47 * fh / 0.245; P = R[i]; T = np.array([(fx + fw / 2 + z * s * (1 if x > 0 else -1), fy + fh / 2 - (y - oben) * s) for _, y, z in P]); F = np.array([(0, k, k + 1) for k in range(1, 7)]); e = P[F]; um = (np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]).sum(0)[0] > 0) != (x > 0); F = F[:, ::-1] if um else F; h.netz(P, F, T[F], "haus", 30, v3(1, 1, 1))
    h.heften(von)
    for x in (-0.31, 0.31):
        for s in (-1, 1): h.stamm((x + r.normal() * 0.02, 0, s * 0.40), (x, 0.60, s * 0.09), 0.046, 0.040, 0.012, 1, 6, "stange", (None, None))
        h.stamm((x + 0.03, 0.22, -0.36), (x + 0.03, 0.23, 0.36), 0.028, 0.028, 0.0, 1, 5, "stange", ("hirn3", "hirn3"))
    # Steinbeil steckt im Stamm
    von = len(h.stuecke); h.stamm((0.02, 0.02, 0), (-0.45, 0.06, 0), 0.026, 0.021, 0.015, 2, 6, "stange", ("hirn3", "hirn3")); h.loft([[(x + 0.02, y, z) for x, z in ((-0.045 * k, -d), (0.045 * k, -d), (0.045 * k, d), (-0.045 * k, d))] for y, k, d in ((-0.17, 1.25, 0.006), (-0.08, 1.1, 0.028), (0.03, 0.9, 0.036), (0.09, 0.7, 0.026))], "fels", "u", kappen=(None, "fels"), kante=30, farbe=v3(0.92, 0.96, 1.0))
    for y in (-0.012, 0.048): e = np.arange(6) * PI / 3; h.seil(np.stack([0.02 + 0.055 * COS(e), np.full(6, y + 0.01), 0.046 * SIN(e)], 1), 0.016, 4, True)
    stellen(h, von, (-0.20, oben + 0.125, 0.02), um_z=-38, um_y=24)
    # Steinhammer liegt
    von = len(h.stuecke); h.stamm((0, 0.045, 0), (0.36, 0.030, 0), 0.022, 0.018, 0.01, 1, 6, "stange", (None, "hirn3")); h.brocken((-0.01, 0.055, 0), (0.11, 0.11, 0.19), 6, dreh=0.3, farbe=v3(0.88, 0.88, 0.92)); e = np.arange(6) * PI / 3; h.seil(np.stack([np.full(6, 0.045), 0.045 + 0.040 * COS(e), 0.040 * SIN(e)], 1), 0.014, 4, True); stellen(h, von, (0.20, oben, -0.13), um_y=186)
    # angefangener Napf, Späne
    h.gedreht((0.05, oben, 0.10), [(0.055, 0), (0.095, 0.035), (0.105, 0.075), (0.082, 0.078)], 9, "bretter", "u", kante=50, uneben=0.02, farbe=v3(1, 0.93, 0.82), strecken=(0, 0.3)); w = np.arange(9) * 2 * PI / 9; h.deckel(np.stack([0.05 + COS(w) * 0.086, np.full(9, oben + 0.074), 0.10 - SIN(w) * 0.086], 1), "hirn5", mitte=(0.05, oben + 0.035, 0.10), zeigt=OBEN, farbe=v3(0.80, 0.74, 0.68))
    for i in range(11):
        von = len(h.stuecke); q, l = r.uniform(0.014, 0.022), r.uniform(2.6, 4.6); a = np.linspace(0, l, 5); h.tuch([[(x, q * (1 - COS(b)) + 0.004, q * SIN(b) * (1 + 0.10 * b)) for x in (-0.024, 0.024)] for b in a], "brett3", 0.005, "haus", farbe=v3(1, 0.96, 0.86)); tisch = i < 5
        stellen(h, von, (r.uniform(-0.06, 0.20), oben, r.uniform(-0.04, 0.20)) if tisch else (r.uniform(-0.30, 0.30), 0, r.uniform(0.24, 0.44)), um_y=r.uniform(0, 360))
    # Tuch über dem rechten Ende
    G = [[(0.305 + 0.105 * a + 0.006 * SIN(i * 2 + a * 3), y - (0.045 * (1 - abs(a)) if i in (0, 6) else 0), z + 0.010 * COS(a * 7 + i)) for a in (-1, -0.5, 0, 0.5, 1)] for i, (z, y) in enumerate(((-0.262, 0.50), (-0.258, 0.62), (-0.235, 0.712), (0.0, 0.716), (0.236, 0.712), (0.262, 0.58), (0.268, 0.40)))]; h.tuch(G, "tuch", 0.014); G = np.array(G); [streif(h, G, *u, luft=0.013) for u in ((0.04, 0.16), (0.84, 0.96))]
    korb(h, (0.06, 0, -0.02), 0.17, 0.22, "fels"); [h.brocken((0.06 + x, y, -0.02 + z), (0.12, 0.10, 0.11), 5, dreh=x * 9, farbe=f) for x, y, z, f in ((-0.07, 0.275, 0.03, v3(0.80, 0.82, 0.90)), (0.06, 0.28, 0.05, v3(1, 0.97, 0.92)), (0.01, 0.31, -0.05, v3(0.70, 0.72, 0.80)))]; [h.stamm((-0.10 - 0.09 * i, 0.055 + 0.0 * i, -0.20), (-0.11 - 0.09 * i, 0.055, 0.22), 0.050, 0.046, 0.0, 1, 6, "rinde", ("hirn0", "hirn2")) for i in range(2)]
    h.grund = (0.5, 0.5)


KRALLE = [[(x - 0.13, -0.10), (x + 0.06, -0.78), (x + 0.15, 0.10), (x - 0.04, 0.80), (x - 0.22, 0.72)] for x in (-0.46, 0.04, 0.54)]  # drei Krallenhiebe


def schild(h, r=0.43, zeichen=False, ring=True):
    """Runder Schild, gewölbt, Blick nach +z: Stoff in Volksfarbe, Rand aus Leder, dazu ein Buckel (ring: mit hellem Ring) oder das Zeichen der Krieger."""
    n = 12; w = np.arange(n) * 2 * PI / n; krumm = 1 + h.r.normal(0, 0.014, n); kreis = lambda q, z: np.stack([SIN(w) * q * krumm, COS(w) * q * krumm, np.full(n, z)], 1); fx, fy, fw, fh, px = FELDER["tuch"]
    ringe = [kreis(r * 0.94, 0.030), kreis(r * 0.56, 0.093)]; P = np.concatenate(ringe + [[(0, 0, 0.12)]]); T = np.stack([fx + fw / 2 + P[:, 0] * px, fy + fh / 2 - P[:, 1] * px], 1); F = [f for j in range(n) for f in ((j, (j + 1) % n, n + (j + 1) % n), (j, n + (j + 1) % n, n + j), (n + j, n + (j + 1) % n, 2 * n))]; F = np.array(F)[:, ::-1]; h.netz(P, F, T[F], "cloth", 60, v3(1, 1, 1))
    h.loft([kreis(r * 0.985, -0.08), kreis(r, 0.048), kreis(r * 0.90, 0.052)], "leder", "u", strecken=(0.2, 0.6), kante=40, farbe=v3(0.90, 0.80, 0.78))
    if zeichen: aufnaeher(h, [[(x, y, 0.118 - 0.18 * (x * x + y * y)) for x in (-0.30, 0, 0.30)] for y in (0.30, 0, -0.30)], KRALLE, 0.5, 0.5, r * 0.64, luft=0.020); return
    if ring: h.loft([[(SIN(w[j % n]) * r * q * s[j % n], COS(w[j % n]) * r * q * s[j % n], z) for j in range(n + 1)] for q, z, s in ((0.77, 0.070, 1 + h.r.normal(0, 0.022, n)), (0.63, 0.096, 1 + h.r.normal(0, 0.030, n)))], "tuch", "u", zu=False, um=True, strecken=(0.4, 0.6), farbe=v3(1, 0.95, 0.82))
    h.gedreht((0, 0, 0), [(r * 0.27, 0.105), (r * 0.21, 0.165)], 7, "bronze", "v", kappen=(None, "bronze"), kante=40, strecken=(0, 1), farbe=v3(0.95, 0.90, 0.85)); s = h.stuecke[-2:]
    for q in s: q["P"], q["N"] = (np.stack([q[k][..., 0], -q[k][..., 2], q[k][..., 1]], -1) for k in ("P", "N"))


def speer(h, a, b, r=0.018):
    """Speer von a (Fuß) nach b (Spitze) mit Steinklinge."""
    a, b = np.asarray(a, float), np.asarray(b, float); l = eins(b - a); q, o, _ = rahmen(l, v3(0, 0, 1)); h.stamm(a, b - l * 0.12, r * 1.05, r * 0.9, 0.008, 1, 5, "stange", ("hirn3", None)); raute = lambda t, x, y: [b + l * t + q * x, b + l * t + o * y, b + l * t - q * x, b + l * t - o * y]; h.loft([raute(-0.20, 0.022, 0.018), raute(-0.13, 0.055, 0.018), raute(0.10, 0.004, 0.004)], "fels", "v", kante=20, strecken=(0.1, 0.5), farbe=v3(0.95, 0.97, 1.0))
    e = np.arange(5) * 2 * PI / 5; h.seil(b - l * 0.21 + (COS(e) * 0.026)[:, None] * q + (SIN(e) * 0.026)[:, None] * o, 0.012, 4, True)


def barracks(h):
    """Kaserne: Blockhaus aus Rundstämmen mit steilem Bretterdach, gekreuzten Windbrettern und je drei großen Schilden auf beiden Dachseiten. Vorn eine Reihe angespitzter Pfähle,
    dazwischen Speergestell und Strohpuppe, an der Ecke ein Mast mit hängendem Banner."""
    r = h.r; x0, x1, z0, z1, q = -1.55, 1.68, -1.08, 0.72, 0.135
    # Wände: Stämme liegen abwechselnd übereinander und stehen an den Ecken über
    for i in range(6):
        y = q + i * 0.266
        for z in (z0, z1): h.stamm((x0 - 0.17 + r.normal() * 0.02, y, z), (x1 + 0.17 + r.normal() * 0.02, y + r.normal() * 0.006, z), q * r.uniform(0.95, 1.05), q * r.uniform(0.92, 1.04), 0.008, 1, 7, "rinde", ("hirn0", "hirn2"))
        for x in (x0, x1): h.stamm((x, y + 0.12, z0 - 0.17 + r.normal() * 0.02), (x, y + 0.12, z1 + 0.17 + r.normal() * 0.02), q * r.uniform(0.95, 1.05), q * r.uniform(0.92, 1.04), 0.006, 1, 7, "rinde", ("hirn1", "hirn3"))
    # Dach: First längs, Bretter von der Traufe zum First, über den Fugen schmale Leisten
    mz = (z0 + z1) / 2; tr, fi, yt, yf = 1.19, 0.02, 1.60, 3.50; a0, a1 = x0 - 0.30, x1 + 0.27; ort = lambda s, t, x, l=0.0: v3(x, yt + (yf - yt) * t, mz + s * (tr + (fi - tr) * t)) + eins(v3(0, tr - fi, s * (yf - yt))) * l
    kern = lambda x: [ort(1, 0, x, -0.02), ort(1, 1, x, -0.02), ort(-1, 0, x, -0.02)]; h.loft([kern(x0), kern(x1)], "bretter", "v", farbe=v3(0.40, 0.34, 0.33))
    for s in (1, -1):
        x = a0; n = v3(0, tr - fi, s * (yf - yt)); dach = len(h.stuecke)
        while x < a1 - 0.05:
            b = min(r.uniform(0.32, 0.50), a1 - x); b = a1 - x if a1 - x - b < 0.20 else b; u = r.normal() * 0.02 - 0.015; h.brett(ort(s, u, x + b / 2, 0.035), ort(s, 1.0, x + b / 2, 0.030), b - 0.030, 0.055, n, stufen=1, enden=("hirn6", None), ton=0.09, krumm=0.0); x += b
            if x < a1 - 0.05: h.brett(ort(s, r.normal() * 0.012 + 0.012, x, 0.079), ort(s, 0.985, x, 0.073), r.uniform(0.12, 0.15), 0.030, n, "brett%d" % r.integers(5), enden=("hirn6", None), krumm=0.0, fase=0.045)
        for teil in h.stuecke[dach:]: teil["licht"] = 0.85  # und die Leisten sind flach und abgeschrägt: Steile dunkle Seiten sind aus der Karte schmaler als ein Bildpunkt und werden zu gestrichelten Linien
        for x, z in zip((-1.20, 0.05, 1.31), (False, True, False)): von = len(h.stuecke); schild(h, 0.57 if z else 0.53, z, s > 0); p = ort(s, 0.43 + r.normal() * 0.01, x + r.normal() * 0.02, 0.088); stellen(h, von, p, um_x=-np.degrees(np.arctan2(tr - fi, yf - yt)), um_y=0 if s > 0 else 180, um_z=r.normal() * 5)
    h.stamm((a0 - 0.04, yf + 0.05, mz), (a1 + 0.04, yf + 0.06, mz), 0.085, 0.080, 0.01, 2, 6, "rinde", ("hirn0", "hirn2"))
    for x in (a0 + 0.02, a1 - 0.02):  # Windbretter kreuzen sich über dem First
        for s in (1, -1): p, e = ort(s, 0.0, x, 0.05), ort(s, 1.24, x, 0.05); h.brett(p + v3(s * 0.035, 0, 0), e + v3(s * 0.035, 0, 0), 0.19, 0.06, v3(1, 0, 0), "brett4", enden=("hirn6", "hirn6"), krumm=0.0, farbe=v3(0.95, 0.88, 0.82))
    for k, x in ((-1, x0 - 0.02), (1, x1 + 0.02)): von = len(h.stuecke); giebel(h, -1.02, 1.02, 1.46, lambda z: yt + (yf - yt) * (1 - abs(z) / tr) - 0.005, 0.0, 1); stellen(h, von, (x, 0, mz), um_y=90 * k, ganz=False)
    # Tür zwischen zwei Pfosten
    for x in (-0.42, 0.50): h.stamm((x, 0, z1 + 0.16), (x * 0.98, 1.52, z1 + 0.15), 0.085, 0.075, 0.01, 1, 7, "rinde", (None, "hirn1"))
    for i in range(3): h.brett((-0.22 + i * 0.26, 0.04, z1 + 0.150 + 0.008 * (i % 2)), (-0.22 + i * 0.26, 1.40, z1 + 0.150 + 0.008 * (i % 2)), 0.25, 0.05, v3(0, 0, 1), enden=(None, "hirn6"), farbe=v3(0.86, 0.78, 0.72))
    for y in (0.38, 1.06): h.brett((-0.35, y, z1 + 0.20), (0.43, y + 0.03, z1 + 0.20), 0.12, 0.04, v3(0, 0, 1), krumm=0.0)
    # Pfähle
    x = [-1.60 + i * 0.205 for i in range(6)] + [0.98 + i * 0.205 for i in range(5)]
    for i, a in enumerate(x):
        hoch = r.uniform(0.98, 1.38) + (0.12 if i in (5, 6) else 0); k = r.uniform(0.088, 0.108); p, e = v3(a, 0, 1.34 + r.normal() * 0.02), v3(a + r.normal() * 0.02, hoch, 1.30 + r.normal() * 0.03); m = zug(p, e, 1 - 0.27 / hoch); h.stamm(p, m, k, k * 0.96, 0.01, 1, 6, "rinde", (None, "hirn1")); h.stamm(m - (e - p) * 0.004, e, k * 0.97, 0.010, 0.0, 1, 6, "stange", (None, None), uneben=0.02)
    for a, b, y in ((-1.72, -0.50, 0.62), (0.86, 1.90, 0.58)): h.stamm((a, y, 1.20), (b, y + 0.04, 1.19), 0.050, 0.045, 0.01, 1, 6, "stange", ("hirn3", "hirn3")); [h.seil(np.stack([c + 0.05 * COS(e_), y + 0.02 + 0.075 * SIN(e_), 1.255 + 0.13 * COS(e_ + 0.5)], 1), 0.020, 3, True) for c in np.arange(a + 0.22, b - 0.1, 0.41) for e_ in [np.arange(5) * PI / 2.5]]
    # Speergestell
    for x in (-0.46, 0.16): h.stamm((x, 0, 1.06), (x + 0.01, 1.02, 1.05), 0.045, 0.038, 0.01, 1, 5, "stange", (None, "hirn3"))
    h.stamm((-0.56, 0.90, 1.05), (0.26, 0.92, 1.05), 0.036, 0.034, 0.0, 1, 5, "stange", ("hirn3", "hirn3"))
    for x, y in ((-0.36, 1.92), (-0.20, 2.06), (-0.03, 1.88)): speer(h, (x + 0.02, 0, 1.36), (x + r.normal() * 0.02, y, 0.98))
    # Strohpuppe
    von = len(h.stuecke); h.stamm((0, 0, 0), (0, 1.40, 0), 0.040, 0.036, 0.0, 1, 5, "stange", (None, None)); h.stamm((-0.33, 1.10, 0), (0.33, 1.13, 0), 0.032, 0.030, 0.01, 1, 5, "stange", ("hirn3", "hirn3")); h.gedreht((0, 0, 0), [(0.12, 0.52), (0.165, 0.64), (0.135, 0.84), (0.175, 1.02), (0.12, 1.20), (0.05, 1.24)], 8, "stroh", kante=75, uneben=0.06, strecken=(1, 0), kappen=("strohkante", None)); h.gedreht((0, 0, 0), [(0.05, 1.22), (0.115, 1.29), (0.125, 1.40), (0.085, 1.50), (0.03, 1.53)], 8, "leinen", kante=75, uneben=0.03, strecken=(1, 0), kappen=(None, "leinen"), farbe=v3(0.88, 0.76, 0.60))
    for y, k in ((0.84, 0.142), (1.215, 0.085)): e = np.arange(8) * PI / 4; h.seil(np.stack([k * COS(e), np.full(8, y), k * SIN(e)], 1), 0.018, 4, True)
    for s in (-1, 1): h.gedreht((0, 0, 0), [(0.055, 0.02), (0.075, 0.12), (0.050, 0.17)], 6, "stroh", kante=75, uneben=0.08, strecken=(1, 0.5), kappen=(None, "strohkante")); q_ = h.stuecke[-2:]; [q.update(P=np.stack([s * (q["P"][..., 1] + 0.17), 1.115 + q["P"][..., 0] * s, -q["P"][..., 2]], -1), N=np.stack([s * q["N"][..., 1], q["N"][..., 0] * s, -q["N"][..., 2]], -1)) for q in q_]
    G = [[(x, y, 0.172 - 0.9 * x * x) for x in (-0.11, 0, 0.11)] for y in (1.13, 1.02, 0.91)]; k6 = np.arange(9) * PI / 4; ring = [[(COS(a) * o, SIN(a) * o) for a, o in ((u, 1.0), (v, 1.0), (v, 0.66), (u, 0.66))] for u, v in zip(k6, k6[1:])]; aufnaeher(h, G, ring + [[(COS(a) * 0.32, SIN(a) * 0.32) for a in k6[:-1]]], 0.5, 0.5, 0.10, luft=0.012, farbe=(0.80, 0.30, 0.16)); speer(h, (0.34, 1.62, 0.33), (0.04, 1.05, 0.08), 0.014); stellen(h, von, (0.60, 0, 1.12), um_y=-8, um_z=-3)
    # Mast mit Banner
    m = v3(-1.84, 0, 1.33); h.stamm(m, m + v3(0.03, 4.12, 0), 0.070, 0.048, 0.02, 2, 7, "stange", (None, None)); h.loft([[(m[0] + 0.03 + x * a, y, m[2] + z * a * 0.35) for x, z in ((-1, 0), (0, 1), (1, 0), (0, -1))] for y, a in ((4.06, 0.05), (4.18, 0.10), (4.46, 0.006))], "fels", "u", kante=20, farbe=v3(1, 1, 1)); h.stamm((m[0] - 0.44, 3.94, m[2] + 0.06), (m[0] + 0.50, 3.98, m[2] + 0.06), 0.032, 0.030, 0.01, 1, 5, "stange", ("hirn3", "hirn3")); G = []
    for v in np.linspace(0, 1, 5): a = np.linspace(-1, 1, 5); G.append(np.stack([m[0] + 0.03 + a * (0.40 - 0.02 * v), 3.94 - 1.42 * v + (0.20 * (1 - np.abs(a)) if v == 1 else 0) + 0.02 * a, m[2] + 0.095 + 0.07 * v * SIN(v * 3.2 + 0.4) + 0.020 * SIN(a * 5 + v * 5) * (0.3 + v)], 1))
    h.tuch(G, "banner", 0.022); G = np.array(G); [aufnaeher(h, G, KRALLE, 0.5, 0.46, 0.30, s, 0.024) for s in (1, -1)]; [streif(h, G, *u, luft=0.007) for u in ((0.03, 0.10), (0.90, 0.97))]
    # hinten: Brennholz und Wasserfass unter der Traufe
    holzstapel(h, -1.30, 0.10, 0.0, 0.72, -1.48, -1.21, 0.095); fass(h, (0.72, 0, -1.27), 0.20, 0.54, "wasser")
    geruest(h, 2.0, 1.5)
    h.stamm((-0.60, 1.30, 1.31), (-0.22, 1.43, 1.39), 0.032, 0.026, 0.0, 1, 5, "stange", (None, "hirn3")); laterne(h, (-0.31, 1.07, 1.385), 0.33)  # neben der Tür, am letzten Pfahl


_ZACKEN = ((8, 1.0), (48, 0.66), (88, 1.0), (130, 0.70), (172, 0.92), (214, 0.66), (262, 1.0), (312, 0.76), (368, 1.0))  # Winkel und Länge, ungleich: sonst wird aus dem Knall eine Blume oder Sonne
KNALL = lambda r: [[(0, 0)] + [(-r * q * SIN(np.radians(w)), 0.58 * r * q * COS(np.radians(w))) for (a, l), (b, _) in zip(_ZACKEN, _ZACKEN[1:]) for w, q in ((a, l), ((a + b) / 2, 0.44))] + [(-r * SIN(np.radians(8)), 0.58 * r * COS(np.radians(8)))]]
GLUT = (0.85, 0.30, 0.04)


def pulverfass(h, nach, r=0.15, hoch=0.38, tuch=True, **lage):
    """Kleines Pulverfass mit Eisenreifen; tuch: eine Haube aus Stoff in Volksfarbe, mit Schnur zugebunden, sonst ein Holzdeckel."""
    von = len(h.stuecke); w = np.arange(8) * PI / 4; h.gedreht((0, 0, 0), [(r * 0.82, 0), (r, hoch * 0.5), (r * 0.84, hoch)], 8, "bretter", "v", kante=60, strecken=(0, 1), dreh=0, kappen=(None if tuch else "bretter", None), farbe=v3(0.80, 0.70, 0.66))
    for y in (0.22, 0.74): h.gedreht((0, 0, 0), [(r * 0.985, hoch * y - 0.022), (r * 0.985, hoch * y + 0.022)], 8, "eisen", "v", kante=60, strecken=(0.1, 0.9), dreh=0, farbe=EISEN)
    if tuch: h.gedreht((0, 0, 0), [(r * 1.10, hoch * 0.83), (r * 0.90, hoch * 0.96), (r * 0.80, hoch * 1.05)], 8, "tuch", "u", stoff="cloth", kante=50, uneben=0.05, dreh=0, kappen=(None, "tuch"), strecken=(1, 0), farbe=v3(1, 1, 1))
    else: h.deckel(np.stack([COS(w) * r * 0.84, np.full(8, hoch), -SIN(w) * r * 0.84], 1), "bretter", zeigt=OBEN, farbe=v3(0.86, 0.78, 0.74))
    stellen(h, von, nach, **lage)


def powder_mill(h):
    """Pulvermühle: schmales Fachwerkhaus aus dunklem Holz mit Eisenbändern und steilem Bretterdach, oben ein Lüfter. Vorn rechts läuft ein großes Schaufelrad in einem Steintrog.
    Rechts hinten liegen Pulverfässer unter einer Plane, vor der Tür ein alter Mühlstein als Trittstein."""
    r = h.r; x0, x1, z0, z1, m = -1.26, 0.36, -1.34, 0.76, -0.45; dunkel = v3(0.66, 0.52, 0.48)
    mauer(h, (x0 - 0.08, z0 - 0.08, x1 + 0.08, z1 + 0.08, -0.02), (x0 - 0.04, z0 - 0.04, x1 + 0.04, z1 + 0.04, 0.58), 1, "bruchstein", 0.015, "bruchstein", 2)
    for a, b, aus, st, sb in (((x0, z1), (x1, z1), (0, 1), (0, 0.40, 1), ((0.97, 0.44),)), ((x1, z0), (x0, z0), (0, -1), (0, 0.5, 1), ((0.04, 0.46), (0.96, 0.54))), ((x1, z1), (x1, z0), (1, 0), (0, 0.5, 1), ((0.04, 0.46), (0.96, 0.54))), ((x0, z0), (x0, z1), (-1, 0), (0, 0.5, 1), ((0.04, 0.46), (0.96, 0.54)))): fachwerk(h, a, b, 0.56, 1.84, aus, st, sb, farbe=dunkel)
    # Dach: lange Bretter, jede Reihe über der unteren
    hb, yt, yf = 0.955, 1.78, 3.24; a0, a1 = z0 - 0.13, z1 + 0.40; n = lambda s: eins(v3(s * (yf - yt), hb, 0)); ort = lambda s, t, z, l=0.0: v3(m + s * hb * (1 - t), yt + (yf - yt) * t, z) + n(s) * l; kern = lambda z: [ort(-1, 0, z, -0.01), ort(1, 0, z, -0.01), ort(1, 1, z, -0.01)]
    h.loft([kern(z0), kern(z1)], "bretter", "v", farbe=v3(0.40, 0.34, 0.34))
    for s in (1, -1):
        for i in range(6):
            t = (i + 0.40) / 6; k = r.normal(0, 0.012, 4); h.brett(ort(s, t, a0 + k[0], 0.030 + 0.012 * (i % 2)), ort(s, t + k[2] * 0.4, a1 + k[1], 0.030 + 0.012 * (i % 2)), 0.375, 0.05, n(s) - eins(v3(-s * hb, yf - yt, 0)) * 0.10, krumm=0.0, farbe=np.clip(0.98 + r.normal() * 0.07, 0.8, 1) * v3(0.74, 0.62, 0.58))
        for z in (a0 + 0.34, (a0 + a1) / 2, a1 - 0.34): h.brett(ort(s, -0.01, z, 0.082), ort(s, 0.985, z, 0.082), 0.075, 0.03, n(s), "eisen", enden=("hirn6", None), krumm=0.0, farbe=EISEN)
    h.balken((m, yf + 0.045, a0 - 0.05), (m, yf + 0.045, a1 + 0.05), 0.16, 0.13, 0.01, 1, farbe=dunkel)
    for z, k in ((z1 + 0.03, 1), (z0 - 0.03, -1)): von = len(h.stuecke); giebel(h, -0.90, 0.90, 1.80, lambda x: yt + (yf - yt) * (1 - abs(x) / hb) - 0.005, 0.0, 1, (0.24, 0.40)); [q.__setitem__("C", q["C"] * dunkel * 1.12) for q in h.stuecke[von:]]; stellen(h, von, (m, 0, z), um_y=0 if k > 0 else 180, ganz=False)
    for s in (1, -1): h.balken(ort(s, -0.03, a1 - 0.06, 0.0), ort(s, 1.0, a1 - 0.06, 0.0), 0.10, 0.15, 0.006, 1, farbe=dunkel, enden=("hirn4", None), oben=v3(0, 0, 1)); h.balken(ort(s, -0.03, a0 + 0.06, 0.0), ort(s, 1.0, a0 + 0.06, 0.0), 0.10, 0.15, 0.006, 1, farbe=dunkel, enden=("hirn4", None), oben=v3(0, 0, 1))
    # Lüfter auf dem First
    von = len(h.stuecke); y = yf - 0.12
    for s in (1, -1): h.brett((s * 0.17, y, -0.20), (s * 0.17, y + 0.40, -0.20), 0.05, 0.05, v3(0, 0, -1), "brett4", enden=(None, None), farbe=dunkel); h.brett((s * 0.17, y, 0.20), (s * 0.17, y + 0.40, 0.20), 0.05, 0.05, v3(0, 0, 1), "brett4", enden=(None, None), farbe=dunkel)
    h.quader((0, y + 0.18, 0), (0.28, 0.40, 0.34), feld="kohle", fase=0.0, ohne="uo", farbe=v3(0.5, 0.45, 0.45))
    for i in range(3):
        for s in (1, -1): h.brett((-0.21, y + 0.13 + i * 0.105, s * 0.195), (0.21, y + 0.13 + i * 0.105, s * 0.195), 0.10, 0.022, v3(0, 0.75, -s * 0.66), "brett4", farbe=dunkel * 1.25, krumm=0.0); h.brett((s * 0.165, y + 0.13 + i * 0.105, -0.20), (s * 0.165, y + 0.13 + i * 0.105, 0.20), 0.10, 0.022, v3(-s * 0.66, 0.75, 0), "brett4", farbe=dunkel * 1.25, krumm=0.0)
    for s in (1, -1): h.brett((s * 0.15, y + 0.47, -0.31), (s * 0.15, y + 0.47, 0.31), 0.38, 0.05, v3(s * 0.55, 0.83, 0), krumm=0.0, farbe=v3(0.74, 0.62, 0.58))
    stellen(h, von, (m, 0, -0.32))
    # Tür mit Eisenbändern, Trittstein
    for i in range(3): h.brett((-1.095 + i * 0.195, 0.10, z1 + 0.10), (-1.095 + i * 0.195, 1.50, z1 + 0.10), 0.19, 0.05, v3(0, 0, 1), enden=(None, "hirn6"), farbe=v3(0.80, 0.66, 0.60), krumm=0.0)
    for y in (0.42, 1.18): h.brett((-1.19, y, z1 + 0.135), (-0.70, y, z1 + 0.135), 0.075, 0.03, v3(0, 0, 1), "eisen", krumm=0.0, farbe=EISEN)
    von = len(h.stuecke); h.gedreht((0, 0, 0), [(0.34, 0), (0.345, 0.12), (0.32, 0.15), (0.11, 0.13)], 14, "fels", "u", kante=40, uneben=0.012, farbe=v3(1, 0.97, 0.90)); w = np.arange(10) * PI / 5; h.deckel(np.stack([COS(w) * 0.125, np.full(10, 0.126), -SIN(w) * 0.125], 1), "kohle", zeigt=OBEN); stellen(h, von, (-0.94, 0, 1.13), um_y=12)
    # Vordach aus Tuch über der Tür, vorn geneigt: darauf das Fass, darüber der Knall
    von = len(h.stuecke)
    for x in (-1.38, -0.68): h.stamm((x, 1.86, z1 + 0.04), (x, 1.24, 1.43), 0.030, 0.026, 0.0, 1, 5, "stange", (None, "hirn3"), farbe=dunkel); h.stamm((x, 1.02, z1 + 0.02), (x, 1.36, 1.28), 0.024, 0.022, 0.0, 1, 5, "stange", (None, None), farbe=dunkel)
    h.stamm((-1.48, 1.25, 1.43), (-0.58, 1.26, 1.43), 0.030, 0.028, 0.0, 1, 5, "stange", ("hirn3", "hirn3"), farbe=dunkel); G = np.array([[(-1.03 + u * 0.42, zug(1.93, 1.29, v) - 0.03 * SIN(v * PI) * (1 - u * u), zug(z1 + 0.05, 1.445, v)) for u in np.linspace(-1, 1, 5)] for v in np.linspace(0, 1, 4)]); G = np.concatenate([G, [[(p[0], p[1] - 0.20 + 0.10 * (i % 2 == 0), p[2] + 0.02) for i, p in enumerate(G[-1])]]]); h.tuch(G, "tuch", 0.022); aufnaeher(h, G, KNALL(0.46), 0.5, 0.45, 1.0, luft=0.014); aufnaeher(h, G, KNALL(0.31), 0.5, 0.45, 1.0, luft=0.020, farbe=GLUT); [streif(h, G, *u, luft=0.007) for u in ((0.02, 0.09), (0.91, 0.98))]; stellen(h, von)
    # Rad im Steintrog
    cx, cy, cz, R = 0.46, 1.18, 1.17, 0.92
    for z in (0.90, 1.44): h.quader((0.44, 0.13, z), (2.08, 0.30, 0.09), feld="bruchstein", fase=0.02, ohne="u", passen=False)
    for x in (-0.55, 1.43): h.quader((x, 0.13, 1.17), (0.10, 0.29, 0.47), feld="bruchstein", fase=0.02, ohne="u")
    flaeche(h, [(-0.52, 0.20, 1.41), (1.40, 0.20, 1.41), (1.40, 0.20, 0.93), (-0.52, 0.20, 0.93)], "wasser", 1, farbe=v3(1, 1, 1)); h.balken((cx, cy, 0.70), (cx, cy, cz - 0.15), 0.17, 0.17, 0.0, 1, farbe=dunkel, enden=(None, None))
    von = len(h.stuecke); h.gruppe = "wheel"; w = np.arange(17) * PI / 8; kreis = lambda q, z: np.stack([SIN(w) * q, COS(w) * q, np.full(17, z)], 1)
    h.loft([kreis(R, -0.17), kreis(R, 0.17), kreis(R - 0.13, 0.17), kreis(R - 0.13, -0.17), kreis(R, -0.17)], "brett2", "u", zu=False, kante=40, farbe=v3(0.86, 0.72, 0.66))
    for k in range(4): a = k * PI / 4 + 0.2; d = v3(SIN(a), COS(a), 0) * (R - 0.10); h.brett(-d + v3(0, 0, 0.140 + 0.008 * k), d + v3(0, 0, 0.140 + 0.008 * k), 0.10, 0.05, v3(0, 0, 1), "brett%d" % k, enden=(None, None), krumm=0.0, farbe=v3(0.80, 0.66, 0.60))
    for k in range(12): a = k * PI / 6 + 0.06; d = v3(SIN(a), COS(a), 0); h.brett(d * (R + 0.02) + v3(0, 0, -0.21), d * (R + 0.02) + v3(0, 0, 0.21), 0.18, 0.035, v3(COS(a), -SIN(a), 0), krumm=0.0, farbe=v3(0.92, 0.80, 0.72))
    q = [h.gedreht((0, 0, 0), [(0.20, -0.20), (0.20, 0.20), (0.15, 0.24)], 8, "eisen", "v", kante=40, strecken=(0, 1), kappen=("eisen", "eisen"), dreh=0, farbe=v3(0.86, 0.72, 0.64)), h.gedreht((0, 0, 0), [(0.085, 0.24), (0.08, 0.33)], 8, "bronze", "v", kante=40, strecken=(0, 1), kappen=(None, "hirn5"), dreh=0, farbe=v3(0.8, 0.8, 0.8))]
    for s in h.stuecke[-5:]: s["P"], s["N"] = (np.stack([s[k][..., 0], -s[k][..., 2], s[k][..., 1]], -1) for k in ("P", "N"))
    stellen(h, von, (cx, cy, cz)); h.dreh = {"wheel": (cx, cy, cz)}; h.gruppe = "haus"
    # Pulverfässer unter der Plane
    for x, y, z in ((0.80, 0.21, 0.36), (1.22, 0.21, 0.32), (1.01, 0.565, 0.28), (0.80, 0.21, -0.90), (1.22, 0.21, -0.87), (1.01, 0.565, -0.84)): pulverfass(h, (x, y, z), 0.205, 0.55, False, um_x=90 if z > 0 else -90, um_y=0)
    G = np.array([[(x + 0.015 * SIN(z * 7 + i), y + 0.025 * COS(z * 5.5 + i * 0.7) * (0 < i < 7), z) for z in np.linspace(0.38, -1.34, 6)] for i, (x, y) in enumerate(((0.545, 0.62), (0.62, 0.66), (0.80, 0.735), (0.93, 0.80), (1.10, 0.80), (1.27, 0.60), (1.455, 0.36), (1.475, 0.14)))]); h.tuch(G, "tuch", 0.03); [streif(h, G, *u, luft=0.012) for u in ((0.17, 0.26), (0.74, 0.83))]
    # Kleine Fässer an der Tür
    pulverfass(h, (-1.32, 0, 1.30), 0.145, 0.36)
    geruest(h, 1.5, 1.5)
    laterne(h, (m, 2.73, 1.10), 0.50)  # hoch oben am Giebel, weit weg vom Pulver


AUGE = [[(-1.0, -0.02), (-0.58, -0.36), (0.0, -0.50), (0.58, -0.36), (1.0, -0.02), (0.60, 0.34), (0.0, 0.50), (-0.60, 0.34)]]  # dazu SCHEIBE für Iris und Glanz
SCHEIBE = lambda q, x=0.0, y=0.0: [[(x + q * COS(a), y + q * SIN(a)) for a in np.arange(10) * PI / 5]]
_keil = lambda a, b: [(0.40 * COS(a), 0.40 * SIN(a)), (0.88 * COS(a), 0.88 * SIN(a)), (0.88 * COS(b), 0.88 * SIN(b)), (0.40 * COS(b), 0.40 * SIN(b))]
BOGEN = [_keil(k * PI / 5 + 0.05, (k + 1) * PI / 5 - 0.05) for k in range(5)] + [[(x, y), (x + 0.48, y), (x + 0.48, y + 0.42), (x, y + 0.42)] for x in (-0.88, 0.40) for y in (-0.94, -0.47)]  # Torbogen aus Keilsteinen. Kein Schlüssel: Weiß auf Rot wäre er ein Stadtwappen
TINTE = (0.035, 0.028, 0.07)


def zeltdach(h, mitte, q, y, feld="schindel", reihen=6, stueck=0.36, dick=0.055):
    """Spitzes Dach über einem Quadrat. q: halbe Breiten, y: Höhen dazu, von der Traufe zur Spitze. Die Grate sind Rundhölzer."""
    ring = lambda i, d=0.0, t=0.0: np.array([(mitte[0] + sx * (q[i] - d), y[i] - t, mitte[1] + sz * (q[i] - d)) for sx, sz in ECKEN]); n = len(q); dunkel = v3(0.42, 0.36, 0.36) if feld == "schindel" else v3(0.30, 0.31, 0.40)
    h.loft([ring(i) for i in range(n)], "bretter", "v", um=False, farbe=dunkel); h.loft([ring(0), ring(0, 0.03, 0.07)], "bretter", "v", um=True, farbe=v3(0.75, 0.75, 0.75)); flaeche(h, ring(0, 0.03, 0.07)[::-1], "bretter", 2, farbe=v3(0.6, 0.58, 0.6))
    st = np.concatenate([[0], np.cumsum(np.hypot(np.diff(q), np.diff(y)))]); st /= st[-1]; m = v3(mitte[0], 0, mitte[1])
    for vor, quer in ((v3(0, 0, 1), v3(1, 0, 0)), (v3(1, 0, 0), v3(0, 0, -1)), (v3(0, 0, -1), v3(-1, 0, 0)), (v3(-1, 0, 0), v3(0, 0, 1))): schindeln(h, [m + vor * a + OBEN * b for a, b in zip(q, y)], quer, lambda t: np.interp(t, st, q), feld, reihen, stueck, dick)
    for sx, sz in ECKEN: P = np.array([(mitte[0] + sx * q[i], y[i] + 0.04, mitte[1] + sz * q[i]) for i in range(n)]); P[0] += v3(sx * 0.02, 0.05, sz * 0.02); grat(h, P, 0.065, 0.040, ecken=5)


def scharte(h, ort, um_y=0.0, breit=0.11, hoch=0.50):
    """Schmale Schießscharte zwischen vier Steinen, Blick nach +z. ort: Mitte auf der Wand."""
    von = len(h.stuecke); flaeche(h, [(-breit, -hoch / 2, 0.012), (breit, -hoch / 2, 0.012), (breit, hoch / 2, 0.012), (-breit, hoch / 2, 0.012)], "kohle", farbe=v3(0.34, 0.30, 0.36))
    for s in (-1, 1): h.quader((s * (breit * 0.55 + 0.055), 0, 0.02), (0.11, hoch, 0.09), fase=0, uneben=0.12, ohne="hou", kante=30); h.quader((h.r.normal() * 0.01, s * (hoch / 2 + 0.05), 0.024), (breit * 2 + 0.22, 0.12, 0.11), fase=0, uneben=0.12, ohne="h", kante=30)
    stellen(h, von, ort, um_y=um_y)


def waechter(h, nach, um_y=0.0):
    """Bogenschütze im Turm: Kapuze in Volksfarbe, Lederwams, eine Hand über den Augen, in der anderen der Bogen. Nur bis zur Hüfte, den Rest verdeckt die Brüstung."""
    von = len(h.stuecke); eck = np.array([(-0.55, 1), (0.55, 1), (1, 0.55), (1, -0.55), (0.55, -1), (-0.55, -1), (-1, -0.55), (-1, 0.55)]); ring = lambda x, z, y, m=0.0: np.stack([eck[:, 0] * x, np.full(8, y), eck[:, 1] * z + m], 1); haut = v3(1.0, 0.83, 0.74); tief = v3(0.62, 0.50, 0.46)
    h.loft([ring(0.25, 0.17, 0.42), ring(0.235, 0.165, 0.62), ring(0.27, 0.185, 0.90), ring(0.20, 0.15, 1.02)], "leder", "u", um=False, farbe=v3(0.86, 0.72, 0.62)); h.loft([ring(0.262, 0.184, 0.60), ring(0.268, 0.190, 0.63), ring(0.262, 0.184, 0.69)], "leder", "u", um=False, farbe=tief)
    h.loft([ring(0.355, 0.26, 0.86), ring(0.33, 0.24, 0.94), ring(0.22, 0.19, 1.05), ring(0.17, 0.15, 1.10)], "tuch", "u", um=False, stoff="cloth", farbe=v3(0.92, 0.92, 0.92), uv=None)  # Schulterkragen
    h.loft([ring(0.17, 0.165, 1.03), ring(0.215, 0.205, 1.08), ring(0.225, 0.215, 1.30), ring(0.205, 0.195, 1.48)], "putz", "u", um=False, farbe=haut, kante=40, strecken=(0.4, 0.6))  # Kopf
    bogen = lambda b, u, o, z: np.array([(-b * 0.80, u, z), (-b, u + 0.10, z), (-b, o - 0.16, z), (-b * 0.62, o, z), (b * 0.62, o, z), (b, o - 0.16, z), (b, u + 0.10, z), (b * 0.80, u, z)])
    h.loft([bogen(0.205, 1.05, 1.47, 0.135), bogen(0.262, 1.01, 1.545, 0.150), bogen(0.275, 1.00, 1.565, 0.05), bogen(0.250, 1.02, 1.555, -0.17), bogen(0.12, 1.12, 1.47, -0.30), bogen(0.02, 1.26, 1.36, -0.38)], "tuch", "u", um=False, stoff="cloth", farbe=v3(1, 1, 1), kante=60)  # Kapuze
    p = lambda x, y, b, g, z: [(x - b, y - g, z), (x + b, y - g, z), (x + b, y + g, z), (x - b, y + g, z)]
    for s in (-1, 1): flaeche(h, p(s * 0.098, 1.285, 0.042, 0.040, 0.2185), "putz", farbe=v3(1, 1, 1)); flaeche(h, p(s * 0.094, 1.282, 0.024, 0.032, 0.2215), "kohle", farbe=v3(0.6, 0.5, 0.5)); h.brett((s * 0.045, 1.342, 0.222), (s * 0.150, 1.352 - 0.006 * s, 0.215), 0.030, 0.024, v3(0, 0, 1), "leder", enden=(None, None), farbe=tief)
    h.quader((0, 1.225, 0.232), (0.075, 0.085, 0.060), feld="putz", fase=0, ohne="h", kante=30, farbe=haut * v3(1, 0.92, 0.90)); h.loft([ring(0.10, 0.030, 0.985, 0.185), ring(0.165, 0.045, 1.05, 0.190), ring(0.195, 0.040, 1.14, 0.188), ring(0.12, 0.030, 1.185, 0.205)], "fell", "u", um=False, kappen=("fell", "fell"), farbe=v3(0.70, 0.42, 0.28))  # Nase, Bart
    glied = lambda a, b, r0, r1, feld, f: h.stamm(a, b, r0, r1, 0.0, 1, 6, feld, (None, feld), farbe=f)
    glied((0.27, 0.93, 0.02), (0.50, 1.10, 0.14), 0.088, 0.078, "leinen", v3(0.95, 0.88, 0.76)); glied((0.50, 1.10, 0.16), (0.27, 1.39, 0.285), 0.076, 0.058, "leder", tief * 1.3); h.quader((0.12, 1.400, 0.300), (0.25, 0.060, 0.15), feld="putz", fase=0, farbe=haut * v3(0.90, 0.80, 0.76), kante=30)  # Hand über den Augen
    glied((-0.27, 0.93, 0.02), (-0.43, 0.76, 0.22), 0.088, 0.078, "leinen", v3(0.95, 0.88, 0.76)); glied((-0.43, 0.76, 0.22), (-0.44, 0.86, 0.46), 0.076, 0.062, "leder", tief * 1.3); h.quader((-0.44, 0.885, 0.52), (0.11, 0.12, 0.11), feld="putz", fase=0, farbe=haut, kante=30)
    B = weich([(-0.48, 0.30, 0.50), (-0.47, 0.44, 0.62), (-0.44, 0.88, 0.545), (-0.41, 1.36, 0.62), (-0.40, 1.50, 0.50)], 6); grat(h, B, 0.026, 0.020, "stange", 5, (None, None)); h.seil([B[0] + v3(0, 0.04, 0), B[-1] - v3(0, 0.04, 0)], 0.007, 3, kappen=(None, None))
    for x, y in ((-0.16, 0.02), (-0.08, 0.07)): h.stamm((x + 0.10, 0.80, -0.22), (x, 1.24 + y, -0.25), 0.014, 0.014, 0.0, 1, 4, "stange", (None, None)); h.brett((x + 0.012, 1.14 + y, -0.246), (x, 1.25 + y, -0.25), 0.080, 0.010, v3(0.3, 0, 1), "leinen", enden=(None, None), krumm=0.0, farbe=v3(1, 0.97, 0.90))
    stellen(h, von, nach, um_y=um_y)


def watchtower(h):
    """Wachturm: schlanker Sockel aus Bruchstein, darauf auf vier Streben ein viel breiterer Holzkorb mit spitzem Schindeldach und Wimpel. Vorn und hinten hängt ein Tuch mit einem Auge über die Brüstung,
    links und rechts ein Schild. Im Korb hält ein Bogenschütze Ausschau, eine Leiter führt durch die Luke im Boden zu ihm."""
    r = h.r; u, o = (-0.70, -0.70, 0.70, 0.70, -0.02), (-0.60, -0.60, 0.60, 0.60, 2.46); wand = lambda y: 0.70 - 0.10 * y / 2.46
    mauer(h, u, o, 3, bauch=0.012); ecksteine(h, u, o, 0.02, 2.42, hoch=(0.26, 0.40), lang=(0.32, 0.46), kurz=(0.18, 0.26), vor=0.028)
    for x, z, b in ((-0.78, 0.22, 0.36), (0.78, 0.40, 0.36)): h.brocken((x, 0.09, z), (b, r.uniform(0.20, 0.32), b * 0.9))
    scharte(h, (-0.22, 1.36, wand(1.36))); scharte(h, (-wand(1.70), 1.70, 0.05), -90); scharte(h, (wand(1.10), 1.10, -0.10), 90)
    # Korb: Balkenkreuz auf der Mauer, Boden, vier Streben
    for s in (-1, 1): h.balken((-1.19, 2.50, s * 0.46), (1.19, 2.51, s * 0.46), 0.17, 0.17, 0.01, 1); h.balken((s * 1.07, 2.64, -1.20), (s * 1.07, 2.65, 1.20), 0.15, 0.15, 0.01, 1); h.balken((-1.0, 2.645, s * 1.07), (1.0, 2.645, s * 1.07), 0.14, 0.14, 0.01, 1, enden=(None, None))
    flaeche(h, [(-1.05, 2.68, 1.05), (1.05, 2.68, 1.05), (1.05, 2.68, -1.05), (-1.05, 2.68, -1.05)], "bretter", 2); flaeche(h, [(-1.05, 2.60, -1.05), (1.05, 2.60, -1.05), (1.05, 2.60, 1.05), (-1.05, 2.60, 1.05)], "bretter", 3, farbe=v3(0.62, 0.55, 0.55))
    for sx, sz in ECKEN: h.balken((sx * 0.62, 1.66, sz * 0.62), (sx * 1.02, 2.63, sz * 1.02), 0.13, 0.14, 0.015, 1, enden=(None, None)); h.balken((sx * 1.05, 2.60, sz * 1.05), (sx * 1.09, 4.36, sz * 1.09), 0.15, 0.15, 0.0, 1, enden=(None, None), dreh=r.normal() * 4)
    flaeche(h, [(0.14, 2.592, 0.65), (0.56, 2.592, 0.65), (0.56, 2.592, 0.99), (0.14, 2.592, 0.99)], "kohle", farbe=v3(0.3, 0.26, 0.30)); leiter(h, (0.35, 0, 0.93), (0.35, 2.62, 0.83), 0.30, 8)
    for k in range(4):  # Brüstung aus stehenden Brettern, oben ungleich lang
        von = len(h.stuecke); x = -0.98
        while x < 0.97: b = min(r.uniform(0.27, 0.38), 0.98 - x); b = 0.98 - x if 0.98 - x - b < 0.15 else b; h.brett((x + b / 2, 2.62, 1.125), (x + b / 2 + r.normal() * 0.01, r.uniform(3.20, 3.34), 1.165), b - 0.012, 0.05, v3(0, 0, 1), enden=(None, "hirn6"), krumm=0.0); x += b
        h.balken((-1.10, 3.06, 1.09), (1.10, 3.07, 1.09), 0.10, 0.12, 0.01, 1, enden=(None, None)); stellen(h, von, um_y=90 * k, ganz=False)
    for s in (0, 180):  # Tuch mit dem Auge, über die Brüstung gehängt
        von = len(h.stuecke); G = np.array([[(x * (1 + 0.02 * SIN(i * 1.7)), y - (0.16 * (0.5 - 0.5 * COS(x / 0.70 * PI * 2)) * (i == 5)), z + 0.014 * SIN(x * 7 + i * 0.7) * (i > 2)) for x in np.linspace(-0.70, 0.70, 7)] for i, (z, y) in enumerate(((1.02, 3.12), (1.07, 3.37), (1.19, 3.385), (1.235, 3.10), (1.225, 2.76), (1.240, 2.44)))]); h.tuch(G, "tuch", 0.022); aufnaeher(h, G, AUGE, 0.5, 0.69, 0.52, luft=0.036); aufnaeher(h, G, SCHEIBE(0.35), 0.5, 0.69, 0.52, luft=0.044, farbe=TINTE); aufnaeher(h, G, SCHEIBE(0.11, -0.12, 0.13), 0.5, 0.69, 0.52, luft=0.050)
        [streif(h, G, *q, luft=0.010) for q in ((0.02, 0.08), (0.92, 0.98))]; stellen(h, von, um_y=s)
    for s in (-1, 1): von = len(h.stuecke); schild(h, 0.36, False, True); stellen(h, von, (s * 1.20, 2.90, 0.04 * s), um_y=90 * s, um_x=-3)
    for s in (-1, 1): h.balken((-1.20, 4.34, s * 1.09), (1.20, 4.35, s * 1.09), 0.14, 0.15, 0.01, 1); h.balken((s * 1.09, 4.33, -1.16), (s * 1.09, 4.33, 1.16), 0.14, 0.14, 0.01, 1, enden=(None, None))
    zeltdach(h, (0, 0), [1.335, 1.02, 0.67, 0.33, 0.05], [4.40, 4.70, 5.12, 5.58, 6.00], reihen=5, stueck=0.42); waechter(h, (-0.28, 2.68, 0.62), -6)
    # Spitze mit Wimpel
    h.gedreht((0, 5.93, 0), [(0.05, 0), (0.105, 0.05), (0.095, 0.12), (0.04, 0.17)], 7, "bronze", kante=30); h.stamm((0, 6.0, 0), (0.02, 6.86, 0), 0.034, 0.026, 0.01, 1, 4, "stange", (None, "hirn3")); w = np.radians(-26); laengs, quer = v3(COS(w), 0, SIN(w)), v3(-SIN(w), 0, COS(w))
    G = [[v3(0.02, 6.80 - 0.42 * v * (1 - 0.30 * a) - 0.06 * a, 0) + laengs * (a * (1.05 - 0.26 * (1 - abs(2 * v - 1)))) + quer * (0.08 * a * SIN(a * 6.0 + v * 0.6)) for a in np.linspace(0, 1, 6)] for v in np.linspace(0, 1, 3)]; h.tuch(G, "banner", 0.018)
    # Unten: Fass voller Pfeile, hinten eine Tür in den Sockel
    fass(h, (-0.70, 0, 0.84), 0.135, 0.34, "kohle", um_y=20)
    for a, x, z in ((0.3, -0.73, 0.82), (1.5, -0.67, 0.88), (2.9, -0.70, 0.80), (4.4, -0.66, 0.82), (5.3, -0.74, 0.88)): e = v3(x + 0.05 * COS(a), 0.60 + 0.05 * SIN(a * 3), z + 0.04 * SIN(a)); h.stamm((x, 0.24, z), e, 0.011, 0.011, 0.0, 1, 4, "stange", (None, None)); h.brett(e - (e - v3(x, 0.24, z)) * 0.30, e, 0.062, 0.008, v3(COS(a), 0, SIN(a)), "leinen", enden=(None, None), krumm=0.0, farbe=v3(1, 0.96, 0.88))
    for i in range(3): h.brett((0.20 - i * 0.20, 0.02, -0.715), (0.20 - i * 0.20, 1.10 + 0.05 * (i == 1), -0.675), 0.19, 0.05, v3(0, 0, -1), enden=(None, "hirn6"), krumm=0.0)
    for y in (0.30, 0.86): h.brett((0.31, y, -0.745), (-0.31, y + 0.01, -0.745), 0.075, 0.03, v3(0, 0, -1), "eisen", krumm=0.0, farbe=EISEN)
    h.quader((0, 1.22, -0.69), (0.78, 0.17, 0.16), fase=0.03, uneben=0.06, ohne="v")
    geruest(h, 1.0, 1.0, 3.0, 2.30); laterne(h, (0.60, 3.80, 1.06), 0.48)  # unter dem Dach neben dem Wächter


def gate(h):
    """Tor: zwei Pfeiler aus Bruchstein mit spitzen Schindelhauben, dazwischen auf zwei Balken ein steiles Dach aus Tuch mit dem Zeichen Torbogen. Darunter zwei Flügel aus Bohlen
    mit Eisenbändern: eigene Knoten "leaf_left" und "leaf_right", Drehpunkt an der Angel. Die Durchfahrt ist zwei Blöcke breit und drei hoch."""
    r = h.r; wand = lambda y: 0.475 - 0.05 * y / 3.2
    for s in (-1, 1):
        fuss = lambda q: (s * 1.5 - (q if s > 0 else 0.5), -q, s * 1.5 + (0.5 if s > 0 else q), q)  # außen senkrecht bis an die Mauer, sonst fällt durch den Spalt Sonne
        u, o = (*fuss(0.475), -0.02), (*fuss(0.425), 3.20); mauer(h, u, o, 4, bauch=0.010); ecksteine(h, u, o, 0.02, 3.16, hoch=(0.32, 0.48), lang=(0.36, 0.52), kurz=(0.20, 0.30), vor=0.016)
        h.quader((s * 1.5, 3.28, 0), (1.06, 0.17, 1.06), fase=0.035, uneben=0.04); zeltdach(h, (s * 1.5, 0), [0.70, 0.50, 0.28, 0.04], [3.40, 3.70, 4.16, 4.66], reihen=4, stueck=0.36, dick=0.05)
        h.gedreht((s * 1.5, 4.60, 0), [(0.045, 0), (0.095, 0.05), (0.085, 0.11), (0.012, 0.24)], 7, "bronze", kante=30)
        for k in (1, -1): scharte(h, (s * 1.5, 1.62 + 0.10 * s, k * wand(1.7)), 0 if k > 0 else 180, 0.09, 0.46)
    h.quader((0, 0.0, 0), (2.04, 0.10, 0.62), feld="fels", fase=0.02, uneben=0.02, ohne="ulr")  # Schwelle
    h.balken((-1.12, 3.17, 0.24), (1.12, 3.18, 0.24), 0.22, 0.26, 0.015, 2, enden=(None, None)); h.balken((-1.12, 3.235, -0.24), (1.12, 3.24, -0.24), 0.22, 0.13, 0.008, 2, enden=(None, None))  # vorn schlagen die Flügel oben an, hinten schwingen sie unter dem dünneren Balken durch
    for x in (-0.80, 0.80): h.balken((x, 3.26, 0.0), (x, 4.0, 0.0), 0.13, 0.13, 0.0, 1, enden=(None, None)); h.balken((x, 3.34, -0.42), (x, 3.34, 0.42), 0.12, 0.10, 0.0, 1)
    h.stamm((-1.22, 4.03, 0), (1.22, 4.05, 0), 0.055, 0.050, 0.01, 1, 6, "stange", (None, None))
    for k in (1, -1):
        h.stamm((-0.94, 3.29, k * 0.76), (0.94, 3.30, k * 0.76), 0.038, 0.034, 0.01, 1, 5, "stange", ("hirn3", "hirn3"))
        for x in (-0.62, 0.62): h.stamm((x, 4.00, k * 0.03), (x + r.normal() * 0.02, 3.28, k * 0.75), 0.030, 0.026, 0.0, 1, 5, "stange", (None, None))
        von = len(h.stuecke); G = markise(h, (v3(-0.74, 4.125, k * 0.004), v3(0.74, 4.125, k * 0.004)), (v3(-0.80, 3.36, k * 0.80), v3(0.80, 3.36, k * 0.80)), 3, 4, 0.02, (0.055, 0.945), 0.10, 0.15); aufnaeher(h, G, BOGEN, 0.5, 0.53, 0.42, luft=0.030); stellen(h, von)
    # Flügel, um die Angel gebaut: Bohlen, vorn Eisenbänder, hinten Holzkreuz und Riegelhaken. Hinter der Angel stecken sie im Pfeiler, oben zwischen den Balken: So ist das Tor dicht.
    # In der Mitte bleibt links von der Schlagleiste eine dunkle Fuge offen, dahinter liegt ein schwarzer Streifen: Sonst liest man beide Flügel als eine Bretterwand oder sieht hindurch
    for s, name in ((-1, "leaf_left"), (1, "leaf_right")):
        von = len(h.stuecke); h.gruppe = name; x = -0.20; k = 0
        for b in ((0.28, 0.255, 0.28, 0.24), (0.265, 0.29, 0.255, 0.28))[s > 0]: h.brett((-s * (x + b / 2), 0.055, 0.012 * (k % 2)), (-s * (x + b / 2), r.uniform(3.13, 3.16), 0.012 * (k % 2)), b + 0.012, 0.09, v3(0, 0, 1), enden=("hirn6", "hirn6"), krumm=0.0, farbe=np.clip(0.94 + r.normal() * 0.06, 0.8, 1) * v3(0.88, 0.76, 0.68)); x += b; k += 1
        for y in (0.52, 1.50, 2.48): h.brett((s * 0.21, y, 0.062), (-s * 0.80, y + r.normal() * 0.01, 0.062), 0.115, 0.034, v3(0, 0, 1), "eisen", krumm=0.0, farbe=EISEN); [h.quader((-s * q, y, 0.082), (0.055, 0.055, 0.03), feld="eisen", fase=0, uneben=0.05, ohne="h", farbe=v3(*EISEN) * 1.1) for q in (0.10, 0.42, 0.72)]
        for y in (0.45, 2.42): h.brett((0, y, -0.058), (-s * 0.82, y, -0.058), 0.17, 0.03, v3(0, 0, -1), krumm=0.0)
        h.brett((-s * 0.04, 0.52, -0.060), (-s * 0.80, 2.35, -0.060), 0.15, 0.028, v3(0, 0, -1), krumm=0.0)
        w = np.arange(9) * PI / 4.5; h.seil(np.stack([-s * 0.73 + 0.085 * SIN(w), 1.27 - 0.085 * COS(w), np.full(9, 0.095)], 1), 0.018, 5, True, "bronze"); h.quader((-s * 0.73, 1.365, 0.075), (0.07, 0.09, 0.06), feld="bronze", fase=0, ohne="h"); h.quader((-s * 0.54, 1.42, -0.065), (0.07, 0.24, 0.04), feld="eisen", fase=0, farbe=EISEN)
        if s > 0: h.brett((-0.882, 0.07, 0.076), (-0.882, 3.03, 0.076), 0.095, 0.062, v3(0, 0, 1), enden=("hirn6", "hirn6"), krumm=0.0, farbe=v3(1.0, 0.86, 0.74))
        else: h.brett((0.895, 0.07, -0.040), (0.895, 3.10, -0.040), 0.075, 0.012, v3(0, 0, 1), enden=(None, None), krumm=0.0, farbe=v3(0.16, 0.12, 0.13)); h.brett((0.900, 0.07, -0.062), (0.900, 3.13, -0.062), 0.12, 0.030, v3(0, 0, -1), krumm=0.0)  # von innen eine Leiste: Schwarz sähe dort aus wie ein offener Spalt
        stellen(h, von, (s * 0.91, 0, 0)); h.dreh[name] = (s * 0.91, 0, 0); h.gruppe = "haus"
        for y in (0.52, 2.48): h.quader((s * 1.00, y, 0.03), (0.16, 0.15, 0.13), feld="eisen", fase=0, uneben=0.04, farbe=EISEN)
    geruest(h, 2.0, 0.5, 3.1, 2.55)
    for s in (-1, 1): h.stamm((s * 1.36, 2.62, 0.40), (s * 1.36, 2.66, 0.72), 0.026, 0.022, 0.0, 1, 5, "eisen", (None, "eisen"), farbe=v3(*EISEN) * 0.8); laterne(h, (s * 1.36, 2.26, 0.665), 0.39)


HERZ = [[(0.0, -0.92), (0.46, -0.42), (0.86, 0.08), (0.90, 0.46), (0.66, 0.74), (0.30, 0.70), (0.0, 0.40)], [(0.0, -0.92), (0.0, 0.40), (-0.30, 0.70), (-0.66, 0.74), (-0.90, 0.46), (-0.86, 0.08), (-0.46, -0.42)]]


def fenster(h, ort, breit=0.42, hoch=0.50, um_y=0.0, laden=True, farbe=(0.62, 0.48, 0.42)):
    """Fenster mit Sprossenkreuz, Sims und zwei halb offenen Läden, Blick nach +z. ort: Mitte auf der Wand."""
    von = len(h.stuecke); b, q = breit / 2, hoch / 2; vor = v3(0, 0, 1); leiste = lambda a, e, w, d, oben=vor: h.brett(a, e, w, d, oben, enden=(None, None), krumm=0.0, farbe=farbe)
    flaeche(h, [(-b, -q, 0.014), (b, -q, 0.014), (b, q, 0.014), (-b, q, 0.014)], "wasser", farbe=v3(0.13, 0.13, 0.20), stoff="window"); leiste((0, -q, 0.026), (0, q, 0.026), 0.040, 0.02); leiste((-b, 0.03, 0.022), (b, 0.03, 0.022), 0.036, 0.02)
    for s in (-1, 1): leiste((s * b, -q - 0.02, 0.036), (s * b, q + 0.02, 0.036), 0.075, 0.05)
    leiste((-b - 0.07, q + 0.03, 0.042), (b + 0.07, q + 0.03, 0.042), 0.085, 0.06); h.brett((-b - 0.10, -q - 0.045, 0.06), (b + 0.10, -q - 0.045, 0.06), 0.13, 0.055, OBEN, krumm=0.0, farbe=farbe)
    for s in (-1, 1) if laden else (): a = np.radians(24 + h.r.normal() * 6); m = v3(s * (b + 0.055 + 0.105 * COS(a)), 0, 0.045 + 0.105 * SIN(a)); h.brett(m - OBEN * q * 0.96, m + OBEN * q * 0.98, 0.21, 0.035, v3(-s * SIN(a), 0, COS(a)), krumm=0.0, farbe=v3(0.80, 0.66, 0.56))
    stellen(h, von, ort, um_y=um_y)


def stone_house(h):
    """Steinhaus: unten Bruchstein, darüber ragt ein Geschoss aus Fachwerk vor, langes Schieferdach mit einem Zwerchgiebel. Links steigt ein breiter Kamin aus Bruchstein an der Giebelwand auf, rechts sitzt ein kleiner auf dem Dach.
    Hier wohnen viele: Zwischen Kamin und Giebel trocknet die Wäsche, aus dem Giebelfenster hängt das Federbett mit einem Herz."""
    r = h.r; dunkel = v3(0.72, 0.58, 0.52); u, o = (-1.72, -1.26, 1.86, 1.26, -0.02), (-1.70, -1.24, 1.83, 1.24, 1.56); mauer(h, u, o, 2, bauch=0.015, teile=3); ecksteine(h, u, o, 0.02, 1.52, (1, 2, 3, 0), hoch=(0.34, 0.50), lang=(0.36, 0.54), kurz=(0.20, 0.30), vor=0.02)
    x0, x1, zw, y0, y1 = -1.72, 1.86, 1.40, 1.56, 2.58; flaeche(h, [(x0, 1.565, -zw), (x1, 1.565, -zw), (x1, 1.565, zw), (x0, 1.565, zw)], "bretter", 3, farbe=v3(0.6, 0.55, 0.55))
    for x in np.linspace(-1.50, 1.66, 6): h.balken((x + r.normal() * 0.02, 1.50, 1.12), (x, 1.50, 1.475), 0.14, 0.13, 0.0, 1, enden=(None, "hirn4"), farbe=dunkel)
    for a, b, aus, st_, sb in (((x0, zw), (x1, zw), (0, 1), (0, 0.13, 0.33, 0.80, 1), ((0.01, 0.12), (0.99, 0.94))), ((x1, -zw), (x0, -zw), (0, -1), (0, 0.24, 0.52, 0.76, 1), ((0.02, 0.22), (0.98, 0.78))), ((x1, zw), (x1, -zw), (1, 0), (0, 0.32, 0.68, 1), ((0.03, 0.29), (0.97, 0.71))), ((x0, -zw), (x0, zw), (-1, 0), (0, 0.24, 0.76, 1), ())): fachwerk(h, a, b, y0, y1, aus, st_, sb, farbe=dunkel)
    # Dach. Der Zwerchgiebel schneidet vorn ein Dreieck heraus: links und rechts davon liegen die Schiefer bis an die Kehle
    z, y = np.array([1.80, 1.36, 0.92, 0.46, 0.0]), np.array([2.42, 2.76, 3.16, 3.62, 4.10]); a0, a1, dx, db, yt, yf = -2.02, 2.20, 0.42, 0.90, 2.58, 3.84; st = np.concatenate([[0], np.cumsum(np.hypot(np.diff(z), np.diff(y)))]); st /= st[-1]; t = np.linspace(0, 1, 9); ort = lambda k, q, x: v3(x, np.interp(q, st, y), k * np.interp(q, st, z)); kehle = db * np.clip(1 - (np.interp(t, st, y) - yt) / (yf - yt), 0, 1); dach = lambda v: np.interp(v, y, z)
    def lage(K, halb, quer, reihen, stueck): s = np.concatenate([[0], np.cumsum(np.sqrt((np.diff(K, axis=0) ** 2).sum(1)))]); s /= s[-1]; schindeln(h, K, quer, lambda q: np.interp(q, s, halb), "schiefer", reihen, stueck, 0.045, schief=2.0, luft=0.015)
    for k, l, m in ((1, a0 + 0 * t, dx - kehle), (1, dx + kehle, a1 + 0 * t), (-1, a0 + 0 * t, a1 + 0 * t)): lage(np.array([ort(k, q, (a + b) / 2) for q, a, b in zip(t, l, m)]), (m - l) / 2, (k, 0, 0), 6 if k > 0 else 5, 0.44 if k > 0 else 0.50)
    haut = lambda o: h.loft([[a, b, b - v3(0, 0.09, 0), a - v3(0, 0.09, 0)] for a, b in o], "bretter", "v", kappen=("brett1", None), farbe=v3(0.30, 0.31, 0.40))
    for k, l, m, von in ((1, a0, dx - db + 0.03, 0), (1, dx + db - 0.03, a1, 0), (1, dx - db, dx + db, 0.34), (-1, a0, a1, 0)): haut([(ort(k, q, l), ort(k, q, m)) for q in np.linspace(von, 1, 4)])
    for s in (-1, 1):
        q = np.linspace(0, 1, 4); Y = yt + (yf - yt) * q; vorn = np.full(4, 1.76); hint = dach(Y) - 0.05; X = dx + s * db * (1 - q); lage(np.stack([X, Y, (vorn + hint) / 2], 1), (vorn - hint) / 2, (0, 0, -s), 4, 0.40); haut([(v3(a, b, c), v3(a, b, d)) for a, b, c, d in zip(X, Y, vorn, hint)])
        h.balken((dx + s * (db + 0.02), yt - 0.02, 1.72), (dx - s * 0.02, yf + 0.02, 1.72), 0.13, 0.17, 0.0, 1, enden=("hirn4", None), farbe=dunkel)
        for x in (a0 + 0.05, a1 - 0.05): h.balken((x, 2.42, s * 1.78), (x, 4.13, 0), 0.13, 0.18, 0.0, 1, enden=("hirn4", None), farbe=dunkel)
    h.balken((a0 - 0.05, 4.15, 0), (a1 + 0.05, 4.16, 0), 0.17, 0.15, 0.01, 1, farbe=dunkel); h.balken((dx, yf + 0.05, 1.86), (dx, yf + 0.05, 0.10), 0.14, 0.13, 0.0, 1, enden=("hirn4", None), farbe=dunkel)
    for k, x in ((-1, x0 - 0.03), (1, x1 + 0.03)): von = len(h.stuecke); giebel(h, -1.40, 1.40, 2.52, lambda q: np.interp(abs(q), z[::-1], y[::-1]) - 0.05, 0.0, 1, (0.30, 0.46)); stellen(h, von, (x, 0, 0), um_y=90 * k, ganz=False)
    h.deckel([(dx - 0.86, 2.585, 1.45), (dx + 0.86, 2.585, 1.45), (dx, 3.80, 1.45)], "putz", zeigt=(0, 0, 1), farbe=v3(1, 0.98, 0.95)); h.balken((dx - 0.50, 3.28, 1.45), (dx + 0.50, 3.29, 1.45), 0.12, 0.11, 0.0, 1, enden=(None, None), farbe=dunkel); h.balken((dx, 3.30, 1.45), (dx, 3.82, 1.45), 0.12, 0.12, 0.0, 1, enden=(None, None), oben=v3(1, 0, 0), farbe=dunkel)
    fenster(h, (dx, 2.98, 1.46), 0.70, 0.50, 0, False)
    # Kamine
    k = [(-2.0, -0.62, -1.56, 0.52), (-1.99, -0.60, -1.57, 0.50), (-1.98, -0.36, -1.54, 0.26), (-1.96, -0.32, -1.55, 0.20)]
    for (a, ya), (b, yb), n in (((k[0], -0.02), (k[1], 1.60), 2), ((k[1], 1.60), (k[2], 2.10), 1), ((k[2], 2.10), (k[3], 4.72), 3)): mauer(h, (*a, ya), (*b, yb), n, bauch=0.010)
    ecksteine(h, (*k[2], 2.1), (*k[3], 4.72), 3.0, 4.66, (0, 3), hoch=(0.30, 0.44), lang=(0.26, 0.34), kurz=(0.16, 0.22), vor=0.018); h.quader((-1.755, 4.78, -0.06), (0.60, 0.13, 0.70), fase=0.03, uneben=0.06); [h.quader((-1.755, 4.94, -0.06 + q), (0.42, 0.22, 0.12), fase=0, uneben=0.08, ohne="uo", kante=30) for q in (-0.23, 0.23)]; h.quader((-1.75, 5.09, -0.06), (0.54, 0.09, 0.66), fase=0.025, uneben=0.08)
    mauer(h, (1.06, -0.74, 1.50, -0.30, 3.20), (1.09, -0.71, 1.47, -0.33, 4.46), 2, bauch=0.01, teile=1); h.quader((1.28, 4.50, -0.52), (0.54, 0.11, 0.54), fase=0.03, uneben=0.06)
    for q in (-0.11, 0.11): h.gedreht((1.28 + q, 4.54, -0.52), [(0.075, 0), (0.082, 0.17 + q * 0.4), (0.105, 0.23 + q * 0.4)], 6, "lehm", kante=50, strecken=(1, 0), kappen=(None, "kohle"), farbe=v3(1, 0.62, 0.48))
    # Federbett im Giebelfenster, darauf das Kissen
    von = len(h.stuecke); G = np.array([[(dx + a * (1 + 0.03 * SIN(i * 1.9)), b - 0.035 * (i == 4) * COS(a * 9), c + 0.018 * SIN(a * 8 + i * 0.9) * (i > 1)) for a in np.linspace(-0.50, 0.50, 5)] for i, (c, b) in enumerate(((1.46, 2.84), (1.62, 2.84), (1.660, 2.55), (1.650, 2.25), (1.665, 1.94)))]); h.tuch(G, "tuch", 0.055); aufnaeher(h, G, HERZ, 0.5, 0.66, 0.33, luft=0.040); [streif(h, G, *q, luft=0.012) for q in ((0.03, 0.12), (0.88, 0.97))]; h.quader((dx + 0.02, 2.945, 1.53), (0.56, 0.14, 0.26), feld="leinen", fase=0.05, uneben=0.12, farbe=v3(1, 0.98, 0.92)); stellen(h, von)
    # Wäscheleine vom Kamin zum Giebel
    von = len(h.stuecke); A, B = v3(-1.66, 4.34, 0.22), v3(dx, 4.26, 1.70); leine = lambda q: zug(A, B, q) - OBEN * 0.55 * q * (1 - q); quer = eins((B - A) * [1, 0, 1]); n_ = np.cross(quer, OBEN); h.stamm((dx, yf, 1.70), (dx, 4.34, 1.70), 0.032, 0.028, 0.0, 1, 5, "stange", (None, "hirn3")); h.seil([leine(q) for q in np.linspace(0, 1, 6)], 0.012, 3)
    def stoff(q0, q1, lang, zeilen=4, spalten=4, weit=0.0, tief=0.0): return np.array([[leine(q) - OBEN * (tief + lang * v) + n_ * (0.05 * SIN(v * 2.4 + q * 9) * v + 0.02 * SIN(q * 40) * v) + quer * weit * v * (2 * (q - q0) / (q1 - q0) - 1) for q in np.linspace(q0, q1, spalten)] for v in np.linspace(0, 1, zeilen)])
    G = stoff(0.09, 0.40, 0.74); h.tuch(G, "tuch", 0.016); [streif(h, G, *q, luft=0.010) for q in ((0.10, 0.22), (0.78, 0.90))]; h.tuch(stoff(0.52, 0.65, 0.62, 3, 3, 0.05), "tuch", 0.016); [h.tuch(stoff(a, b, 0.24, 2, 2), "tuch", 0.016) for a, b in ((0.465, 0.53), (0.64, 0.705))]; h.tuch(stoff(0.77, 0.89, 0.46, 3, 3), "leinen", 0.016, "haus", farbe=v3(1, 0.98, 0.92)); stellen(h, von)
    # Vorn: Tür, Fenster, Bank
    for i in range(3): h.brett((-0.66 + i * 0.21, 0.03, 1.29 - 0.004 * (i % 2)), (-0.66 + i * 0.21, 1.20, 1.275 - 0.004 * (i % 2)), 0.205, 0.05, v3(0, 0, 1), enden=(None, None), krumm=0.0, farbe=v3(0.86, 0.72, 0.62))
    for q in (0.30, 0.92): h.brett((-0.78, q, 1.325), (-0.12, q + 0.01, 1.32), 0.08, 0.03, v3(0, 0, 1), "eisen", krumm=0.0, farbe=EISEN)
    for s in (-1, 1): [h.quader((-0.45 + s * 0.40, q, 1.29), (0.16, 0.56, 0.17), fase=0, uneben=0.10, ohne="huo", kante=30) for q in (0.30, 0.88)]
    h.quader((-0.45, 1.27, 1.29), (1.02, 0.20, 0.19), fase=0.03, uneben=0.07, ohne="h"); h.quader((-0.45, 0.045, 1.38), (0.78, 0.09, 0.20), fase=0.02, uneben=0.06, ohne="uh")
    fenster(h, (0.86, 0.94, 1.26), 0.44, 0.46); fenster(h, (-1.28, 0.98, 1.26), 0.26, 0.36, 0, False)
    for x in (-0.89, 1.50): fenster(h, (x, 2.09, 1.455), 0.36 if x > 0 else 0.42, 0.46, 0, x < 0)
    fenster(h, (1.915, 2.09, 0.0), 0.44, 0.46, 90); fenster(h, (-0.38, 2.09, -1.455), 0.40, 0.46, 180)
    h.brett((0.44, 0.36, 1.375), (1.34, 0.37, 1.375), 0.20, 0.05, krumm=0.0); [h.quader((x, 0.17, 1.37), (0.10, 0.34, 0.17), feld="balken0", fase=0, ohne="ou") for x in (0.58, 1.20)]; korb(h, (1.12, 0.385, 1.37), 0.105, 0.15)
    # Hinten Brennholz
    holzstapel(h, 0.10, 1.40, 0.0, 0.80, -1.48, -1.25, 0.10)
    geruest(h, 2.0, 1.5); laterne(h, (0.10, 1.12, 1.385), 0.40)  # am vorstehenden Geschoss, neben der Tür


# Ritterhelm mit Sehschlitzen (kein Turm: Weiß auf Rot steht er in Stadt- und Staatswappen), aufgeschlagenes Buch mit Zeilen
HELM = [[(-0.52, -0.95), (0.34, -0.95), (0.60, -0.34), (0.80, 0.10), (0.62, 0.46), (0.28, 0.72), (-0.26, 0.76), (-0.58, 0.52), (-0.64, 0.0)], [(-0.10, 0.82), (0.06, 1.14), (-0.34, 1.28), (-0.80, 1.10), (-1.08, 0.66), (-1.04, 0.24), (-0.80, 0.58), (-0.46, 0.84)]]  # von der Seite, mit wehendem Busch. Von vorn wird er im Kleinen zum Totenkopf
SCHLITZ = [[(-0.06, 0.12), (0.84, 0.00), (0.84, 0.17), (-0.06, 0.29)]] + [[(x - 0.055, y - 0.055), (x + 0.055, y - 0.055), (x + 0.055, y + 0.055), (x - 0.055, y + 0.055)] for x, y in ((0.34, -0.26), (0.14, -0.40), (0.28, -0.60))]
BUCH = [[(-1.0, 0.44), (-1.0, -0.52), (-0.52, -0.42), (-0.05, -0.58), (-0.05, 0.40), (-0.52, 0.56)], [(1.0, 0.44), (0.52, 0.56), (0.05, 0.40), (0.05, -0.58), (0.52, -0.42), (1.0, -0.52)]]
ZEILEN = [[(s * 0.50 - 0.32, y), (s * 0.50 + 0.32, y), (s * 0.50 + 0.32, y + 0.10), (s * 0.50 - 0.32, y + 0.10)] for s in (-1, 1) for y in (0.22, -0.03, -0.28)]


def rundmauer(h, mitte, bahnen, ecken=16, schief=0.010):
    """Runder Turm aus Bruchstein. bahnen: [(Radius, Höhe), …] von unten nach oben, jede höchstens einen Block hoch. Gibt ring(Radius, Höhe) zurück, damit alles Weitere auf demselben Rund sitzt."""
    r = h.r; w = np.arange(ecken) * 2 * PI / ecken; k = 1 + r.normal(0, schief, ecken); ring = lambda q, y: np.stack([mitte[0] + SIN(w) * q * k, np.full(ecken, float(y)), mitte[1] + COS(w) * q * k], 1); f = v3(1, 1, 1) * r.uniform(0.94, 1.0); v = r.random()
    for (q0, y0), (q1, y1) in zip(bahnen, bahnen[1:]): h.loft([ring(q0, y0), ring(q1, y1)], "bruchstein", "u", kante=40, strecken=(1, 1 - min(1, y1 - y0)), versatz=int(v * 997) if 2 * PI * max(q0, q1) > 3.9 else v, farbe=f)  # weite Runden wiederholen das Bild, enge nehmen einen Ausschnitt
    return ring


def kegeldach(h, mitte, profil, ecken=10, feld="schiefer", dick=0.045):
    """Spitzes rundes Dach: je Lage ein Kranz, um eine halbe Schindel versetzt, jede zeigt ihr eigenes Bild. profil: [(Radius, Höhe), …] von der Traufe zur Spitze."""
    r = h.r; zellen = [n for n in FELDER if n.startswith(feld)]
    for i, ((q0, y0), (q1, y1)) in enumerate(zip(profil, profil[1:])):
        w = (np.arange(ecken) + 0.5 * (i % 2)) * 2 * PI / ecken; ring = lambda q, y, u=0.0: np.stack([mitte[0] + SIN(w) * q, y + r.normal(0, u, ecken), mitte[1] + COS(w) * q], 1); z = np.array([FELDER[n][:4] for n in r.choice(zellen, ecken)], float)
        if i == 0: h.deckel(ring(q0 + dick, y0 - dick), "bretter", zeigt=-OBEN, farbe=v3(0.55, 0.52, 0.55))
        h.loft([ring(q0 + dick, y0 - dick, 0.012), ring(q1 + dick * 0.3, y1)], feld, uv=(np.stack([z[:, :2] + z[:, 2:] * [0, 1], z[:, :2]]), np.stack([z[:, :2] + z[:, 2:], z[:, :2] + z[:, 2:] * [1, 0]])), kante=15, farbe=v3(1, 1, 1) * r.uniform(0.86, 1.0))


def zinnen(h, lagen, breit, hoch, dick, fase=0.03):
    """Zinnen auf einer Mauer. lagen: [(x, y, z, Blickrichtung in Grad)], y ist die Oberkante der Mauer."""
    for x, y, z, grad in lagen: a = np.radians(grad); d = v3(breit, hoch, dick) * h.r.uniform(0.92, 1.08, 3); h.quader((x, y + d[1] / 2 - 0.02, z), d, achsen=[(COS(a), 0, -SIN(a)), (0, 1, 0), (SIN(a), 0, COS(a))], fase=fase, uneben=0.07, ohne="u")


def bogen(h, ort, breit, hoch, dick=0.17, tief=0.17, steine=7):
    """Rundbogen aus Keilsteinen auf zwei Pfosten, Blick nach +z. ort: Mitte der Schwelle auf der Wand. Gibt den Umriss der Öffnung zurück, von unten rechts über den Bogen nach unten links."""
    c = np.asarray(ort, float); q = breit / 2; k = hoch - q; r = h.r; n = max(1, round(k / 0.5))
    for i in range(steine): a = PI * (i + 0.5) / steine; h.quader(c + v3(COS(a) * (q + dick / 2), k + SIN(a) * (q + dick / 2), 0), (PI * (q + dick * 0.62) / steine, dick * r.uniform(0.95, 1.12), tief), achsen=[(SIN(a), -COS(a), 0), (COS(a), SIN(a), 0), (0, 0, 1)], fase=0.022, uneben=0.06, ohne="h")
    for s in (-1, 1): [h.quader(c + v3(s * (q + dick / 2), k * (i + 0.5) / n, 0), (dick * r.uniform(1.0, 1.25), k / n, tief), fase=0.022, uneben=0.06, ohne="hu") for i in range(n)]
    return np.array([c + v3(q, 0, 0)] + [c + v3(COS(a) * q, k + SIN(a) * q, 0) for a in np.linspace(0, PI, 9)] + [c + v3(-q, 0, 0)])


def fahne(h, breit, lang, zipfel=0.16, zeilen=6, spalten=5, wellen=0.025):
    """Hängendes Tuch, Blick nach +z, die Mitte der Oberkante liegt bei (0, 0, 0), unten eine Spitze (zipfel > 0) oder ein Schwalbenschwanz (zipfel < 0). Gibt das Gitter für Zeichen und Streifen zurück."""
    a, b = h.r.random(2) * 6.28; G = np.array([[(x * breit * (1 - 0.05 * v + 0.02 * SIN(v * 9 + a)), -lang * v - zipfel * (1 - abs(2 * x)) * (v == 1), wellen * v * (SIN(x * 9 + b + v * 2) + 1)) for x in np.linspace(-0.5, 0.5, spalten)] for v in np.linspace(0, 1, zeilen)]); h.tuch(G, "tuch", 0.022); return G


def wimpel(h, fuss, hoch, lang=1.05, grad=-26.0):
    """Fahnenstange mit Schwalbenschwanz im Wind. fuss: unten, hoch: Länge der Stange."""
    f = np.asarray(fuss, float); o = f + v3(0.02, hoch, 0); h.stamm(f, o, 0.034, 0.026, 0.01, 1, 4, "stange", (None, "hirn3")); w = np.radians(grad); laengs, quer = v3(COS(w), 0, SIN(w)), v3(-SIN(w), 0, COS(w))
    h.tuch([[o + v3(0, -0.06 - 0.42 * v * (1 - 0.30 * a) - 0.06 * a, 0) + laengs * (a * lang * (1 - 0.25 * (1 - abs(2 * v - 1)))) + quer * (0.08 * a * SIN(a * 6.0 + v * 0.6)) for a in np.linspace(0, 1, 6)] for v in np.linspace(0, 1, 3)], "banner", 0.018)


def castle(h):
    """Burg: ein dicker runder Turm mit Zinnen, an ihm ein schlankes Treppentürmchen mit Schieferspitze und Wimpel. Davor eine niedrige Ringmauer mit zwei Ecktürmen und dem Torbau, das Fallgitter ist halb oben.
    Vom Turm hängt ein langes Tuch mit einem Topfhelm: Hier lernen Ritter. Oben zwischen den Zinnen hält ein Bogenschütze Wache."""
    r = h.r; cx, cz = 0.0, -0.52; auf = lambda q, grad, y: v3(cx + SIN(np.radians(grad)) * q, y, cz + COS(np.radians(grad)) * q)
    flaeche(h, [(-2.6, 0.02, 1.8), (2.6, 0.02, 1.8), (2.6, 0.02, -2.2), (-2.6, 0.02, -2.2)], "fels", 3, farbe=v3(0.80, 0.78, 0.80))
    # Ringmauer mit Zinnen
    for x0, z0, x1, z1, seiten in ((-2.86, -2.40, -2.50, 1.80, (1, 2, 3)), (2.50, -2.40, 2.86, 1.80, (1, 2, 3)), (-2.40, 1.62, -0.90, 1.98, (0, 2)), (0.90, 1.62, 2.40, 1.98, (0, 2)), (-2.52, -2.40, -0.90, -2.06, (0, 2)), (0.90, -2.40, 2.52, -2.06, (0, 2))): mauer(h, (x0, z0, x1, z1, -0.02), (x0 + 0.02, z0 + 0.02, x1 - 0.02, z1 - 0.02, 1.46), 2, bauch=0.008, dach="fels", teile=2, seiten=seiten)
    zinnen(h, [(s * 2.68, 1.46, z, 90) for s in (-1, 1) for z in (-2.16, -1.36, -0.56, 0.24, 1.04)] + [(s * x, 1.46, 1.80, 0) for s in (-1, 1) for x in (1.24, 1.84)] + [(s * 1.90, 1.46, -2.23, 0) for s in (-1, 1)], 0.44, 0.34, 0.32, 0)
    ecksteine(h, (-2.86, -2.40, 2.86, 1.8, -0.02), (-2.84, -2.38, 2.84, 1.8, 1.46), 0.02, 1.44, (0, 1), hoch=(0.32, 0.46), vor=0.02)
    for s in (-1, 1):
        m = (s * 2.46, 1.80); ring = rundmauer(h, m, [(0.50, -0.02), (0.46, 0.92), (0.44, 1.84)], 10); h.loft([ring(0.44, 1.80), ring(0.56, 1.98), ring(0.56, 2.20)], "fels", "u", kante=30, strecken=(0.9, 0.4), farbe=v3(0.94, 0.92, 0.92)); kegeldach(h, m, [(0.60, 2.22), (0.45, 2.56), (0.29, 2.94), (0.14, 3.32), (0.02, 3.66)], 9)
        h.gedreht((m[0], 3.60, m[1]), [(0.04, 0), (0.08, 0.05), (0.07, 0.10), (0.012, 0.20)], 6, "bronze", kante=30); scharte(h, (m[0], 1.25, m[1] + 0.435), 0, 0.075, 0.40)
    # Hauptturm: unten breiter, oben ein Kranz auf Kragsteinen, darauf Zinnen und ein Boden aus Brettern
    ring = rundmauer(h, (cx, cz), [(1.86, -0.02), (1.77, 0.62), (1.72, 1.58), (1.68, 2.54), (1.65, 3.50), (1.65, 3.96)]); h.loft([ring(1.70, 3.92), ring(1.92, 4.10), ring(1.92, 4.44), ring(1.60, 4.44), ring(1.60, 4.16)], "bruchstein", "u", kante=30, farbe=v3(0.98, 0.97, 0.96)); h.deckel(ring(1.61, 4.17), "bretter", zeigt=OBEN)
    for i in range(16): a = i * 22.5 + 11.25; w = np.radians(a); h.quader(auf(1.75, a, 3.90), (0.20, 0.36, 0.24), achsen=[(COS(w), 0, -SIN(w)), (0, 1, 0), (SIN(w), 0, COS(w))], fase=0, uneben=0.10, ohne="oh", kante=30)
    zinnen(h, [(*auf(1.765, i * 36 + 18, 4.44), i * 36 + 18) for i in range(10) if i != 3], 0.66, 0.46, 0.31)
    for grad, y in ((96, 3.0), (180, 2.9), (-108, 3.2)): scharte(h, auf(1.65, grad, y), grad, 0.10, 0.52)
    # Treppentürmchen rechts hinten
    m = auf(1.60, 128, 0); m = (m[0], m[2]); t = rundmauer(h, m, [(0.06, 2.30), (0.50, 2.98), (0.50, 3.90), (0.49, 4.82), (0.49, 5.40)], 10); h.loft([t(0.49, 5.36), t(0.58, 5.48), t(0.58, 5.62)], "fels", "u", kante=30, strecken=(0.9, 0.5), farbe=v3(0.94, 0.92, 0.92)); kegeldach(h, m, [(0.62, 5.64), (0.47, 5.98), (0.31, 6.38), (0.15, 6.80), (0.02, 7.18)], 9)
    scharte(h, (m[0], 5.02, m[1] + 0.48), 0, 0.09, 0.40); scharte(h, (m[0] + 0.48, 4.30, m[1]), 90, 0.09, 0.40); wimpel(h, (m[0], 7.08, m[1]), 0.86, 1.15, -20)
    # Torbau
    u, o = (-0.98, 0.90, 0.98, 2.24, -0.02), (-0.95, 0.90, 0.95, 2.21, 2.02); mauer(h, u, o, 2, bauch=0.008, seiten=(0, 1, 3)); ecksteine(h, u, o, 0.02, 1.98, (2, 3), hoch=(0.26, 0.40), vor=0.018); h.quader((0, 2.07, 1.60), (2.08, 0.13, 1.40), fase=0.03, uneben=0.04)
    zinnen(h, [(x, 2.13, 2.12, 0) for x in (-0.76, 0.0, 0.76)] + [(s * 0.86, 2.13, 1.52, 90) for s in (-1, 1)], 0.44, 0.36, 0.28, 0); P = bogen(h, (0, 0, 2.24), 1.06, 1.52, 0.18, 0.18); h.deckel(P + v3(0, 0, 0.005), "putz", zeigt=(0, 0, 1), farbe=v3(0.045, 0.035, 0.06))
    for x in (-0.36, -0.12, 0.12, 0.36): h.brett((x, 0.62, 2.275), (x, 1.46, 2.275), 0.075, 0.05, v3(0, 0, 1), enden=(None, None), krumm=0.0, farbe=v3(0.66, 0.52, 0.48)); h.loft([[(x - 0.045, 0.62, 2.245), (x + 0.045, 0.62, 2.245), (x + 0.045, 0.62, 2.305), (x - 0.045, 0.62, 2.305)], [(x - 0.004, 0.46, 2.275), (x + 0.004, 0.46, 2.275), (x + 0.004, 0.46, 2.279), (x - 0.004, 0.46, 2.279)]], "eisen", kante=20, farbe=EISEN)
    for y in (0.74, 1.04, 1.32): h.brett((-0.52, y, 2.30), (0.52, y, 2.30), 0.075, 0.03, v3(0, 0, 1), enden=(None, None), krumm=0.0, farbe=v3(0.72, 0.57, 0.52))
    # Langes Tuch vom Turm, zwei kleine auf der Mauer
    z = cz + 1.99; h.stamm((-0.74, 4.28, z), (0.74, 4.30, z), 0.036, 0.034, 0.0, 1, 5, "stange", ("hirn3", "hirn3")); [h.quader((x, 4.29, z - 0.06), (0.07, 0.10, 0.16), feld="eisen", fase=0, farbe=EISEN) for x in (-0.62, 0.62)]
    von = len(h.stuecke); G = fahne(h, 1.22, 1.82, 0.22, 7, 6); aufnaeher(h, G, HELM, 0.5, 0.43, 0.44, luft=0.045); aufnaeher(h, G, SCHLITZ, 0.5, 0.43, 0.44, luft=0.08, farbe=TINTE); [streif(h, G, *q, luft=0.012) for q in ((0.04, 0.10), (0.90, 0.96))]; stellen(h, von, (0, 4.27, z + 0.045))
    for s in (-1, 1): von = len(h.stuecke); G = fahne(h, 0.46, 0.92, -0.16, 4, 4); streif(h, G, 0.42, 0.58, luft=0.012); stellen(h, von, (s * 1.54, 1.40, 2.01))
    for a in (-58, 58): von = len(h.stuecke); G = fahne(h, 0.80, 1.50, -0.22, 5, 4); [streif(h, G, *q, luft=0.012) for q in ((0.05, 0.14), (0.86, 0.95))]; h.stamm((-0.46, 0.02, 0), (0.46, 0.02, 0), 0.034, 0.032, 0.0, 1, 5, "stange", ("hirn3", "hirn3")); stellen(h, von, auf(1.99, a, 4.24), um_y=a)
    geruest(h, 3.0, 2.5, 3.2, 2.44)
    for s in (-1, 1): h.stamm((s * 0.80, 1.74, 2.16), (s * 0.80, 1.78, 2.38), 0.024, 0.020, 0.0, 1, 5, "eisen", (None, "eisen"), farbe=v3(*EISEN) * 0.8); laterne(h, (s * 0.80, 1.40, 2.355), 0.36); mauer(h, (s * 1.7 - 0.8, -2.40, s * 1.7 + 0.8, -2.06, -0.02), (s * 1.7 - 0.78, -2.38, s * 1.7 + 0.78, -2.08, 1.46), 1, bauch=0, teile=1, seiten=(1 if s < 0 else 3,))  # Enden der hinteren Mauer, neben dem Turm zu sehen
    waechter(h, (0.02, 3.74, 0.38), 4)  # steht hinter den Zinnen, die Pfeile fliegen vorn zwischen ihnen heraus


def waage(h, fuss, hoch, halb, neigt=0.10):
    """Große Balkenwaage: Mast mit Steinfuß, Balken aus Holz, zwei Schalen aus Bronze an Ketten. Links liegen Steine (schwerer, tiefer), rechts Holz. neigt: Höhenunterschied der Balkenenden vom Mittel."""
    f = np.asarray(fuss, float); r = h.r; h.quader(f + v3(0, 0.14, 0), (0.56, 0.30, 0.50), fase=0.04, ohne="u"); h.balken(f + v3(0, 0.2, 0), f + v3(0, hoch, 0), 0.19, 0.19, 0.01, 2, enden=(None, "hirn4")); m = f + v3(0, hoch - 0.16, 0.13)
    h.balken(m - v3(halb, neigt, 0), m + v3(halb, neigt, 0), 0.10, 0.17, 0.0, 2, oben=v3(0, 0, 1), farbe=v3(0.80, 0.66, 0.58)); h.gedreht(f + v3(0, hoch - 0.02, 0), [(0.10, 0), (0.15, 0.06), (0.13, 0.14), (0.03, 0.24)], 7, "bronze", kante=30); h.quader(m + v3(0, 0, 0.07), (0.20, 0.24, 0.07), feld="bronze", fase=0.02, ohne="h"); h.brett(m + v3(0, 0.08, 0.075), m + v3(0.05, 0.50, 0.075), 0.06, 0.03, v3(0, 0, 1), "bronze", krumm=0.0)
    for s in (-1, 1):
        e = m + v3(s * (halb - 0.06), s * neigt - 0.05, 0); p = e - v3(0, 0.74, 0); h.quader(e + v3(0, 0.05, 0), (0.09, 0.26, 0.15), feld="bronze", fase=0.02); h.gedreht(p, [(0.10, -0.05), (0.38, 0.0), (0.47, 0.08), (0.40, 0.06), (0.10, 0.015)], 10, "bronze", kante=35, kappen=("bronze", "bronze"), dreh=0)
        for a in (0.3, 2.4, 4.5): h.seil([p + v3(COS(a) * 0.43, 0.07, SIN(a) * 0.43), e], 0.014, 3, kappen=(None, None), feld="eisen", farbe=v3(*EISEN) * 0.8)
        if s < 0: [h.quader(p + v3(x, y, z), (b, b * 0.72, b * 0.9), achsen=[(COS(a), 0, SIN(a)), (0, 1, 0), (-SIN(a), 0, COS(a))], fase=0.03) for x, y, z, b, a in ((-0.15, 0.13, 0.05, 0.31, 0.3), (0.17, 0.12, -0.04, 0.27, 1.0), (0.0, 0.32, 0.02, 0.26, 0.6))]
        else: [h.stamm(p + v3(-0.30, y, z), p + v3(0.31, y + 0.01, z + 0.02), 0.082, 0.078, 0.0, 1, 6) for y, z in ((0.10, -0.14), (0.10, 0.03), (0.10, 0.20), (0.235, -0.05), (0.235, 0.12))]


def market(h):
    """Markt: zwei offene Stände unter gestreiften Planen, die rechte höher und weiter hinten. Dahinter ragt eine große Waage auf, in einer Schale Stein, in der anderen Holz: Genau das wird hier getauscht."""
    r = h.r; waage(h, (0.02, 0, -1.12), 3.62, 1.44)
    for x0, x1, zh, zv, yh, yv, waren in ((-1.90, -0.10, -0.52, 1.34, 2.16, 1.70, 0), (0.12, 1.90, -0.80, 0.98, 2.50, 2.02, 1)):
        for x in (x0 + 0.06, x1 - 0.06): h.stamm((x, 0, zh + 0.05), (x + r.normal() * 0.02, yh + 0.02, zh + 0.05), 0.060, 0.050, 0.015, 1, 6, "stange", (None, "hirn3")); h.stamm((x, 0, zv - 0.08), (x + r.normal() * 0.02, yv + 0.02, zv - 0.08), 0.060, 0.050, 0.015, 1, 6, "stange", (None, "hirn3"))
        for y, z in ((yh - 0.02, zh + 0.05), (yv - 0.02, zv - 0.08)): h.stamm((x0 - 0.02, y, z), (x1 + 0.02, y + 0.01, z), 0.042, 0.040, 0.01, 1, 5, "stange", ("hirn3", "hirn3"))
        von = len(h.stuecke); markise(h, (v3(x0 - 0.05, yh + 0.07, zh - 0.05), v3(x1 + 0.05, yh + 0.07, zh - 0.05)), (v3(x0 - 0.05, yv + 0.06, zv + 0.10), v3(x1 + 0.05, yv + 0.06, zv + 0.10)), 3, 6, 0.05, (0.14, 0.38, 0.62, 0.86), 0.21, 0.19, 0.030, 0.002); stellen(h, von)
        # Ladentisch: Bretter vorn, eine dicke Platte
        zt = zv - 0.40; flaeche(h, [(x0 + 0.12, 0.05, zt + 0.21), (x1 - 0.12, 0.05, zt + 0.21), (x1 - 0.12, 0.70, zt + 0.21), (x0 + 0.12, 0.70, zt + 0.21)], "bretter", 2, farbe=v3(0.86, 0.74, 0.66))
        for s, x in ((-1, x0 + 0.12), (1, x1 - 0.12)): flaeche(h, [(x, 0.05, zt + s * 0.21), (x, 0.05, zt - s * 0.21), (x, 0.70, zt - s * 0.21), (x, 0.70, zt + s * 0.21)], "bretter", 1, farbe=v3(0.80, 0.68, 0.62))
        h.brett((x0 + 0.02, 0.73, zt), (x1 - 0.02, 0.74, zt), 0.56, 0.07); y = 0.775
        if waren == 0: korb(h, (x0 + 0.34, y, zt), 0.20, 0.20); korb(h, (x0 + 0.80, y, zt + 0.04), 0.18, 0.18, "korn"); topf(h, (x1 - 0.55, y, zt - 0.04), 0.13, 0.28); topf(h, (x1 - 0.27, y, zt + 0.08), 0.10, 0.20, (0.80, 0.80, 0.62))
        else: von = len(h.stuecke); [h.stamm((x1 - 0.42 + a, y + b, zt - 0.24), (x1 - 0.42 + a, y + b, zt + 0.24), 0.085, 0.085, 0.0, 1, 7, "stange", ("leinen", "leinen"), farbe=f) for a, b, f in ((-0.10, 0.085, v3(0.78, 0.30, 0.26)), (0.09, 0.085, v3(0.42, 0.62, 0.40)), (0.0, 0.235, v3(0.95, 0.72, 0.34)))]; kiste(h, (x0 + 0.42, y, zt), (0.50, 0.24, 0.40)); korb(h, (x0 + 0.88, y, zt), 0.17, 0.17)
        for s in list(range(von, len(h.stuecke))) if waren else (): h.stuecke[s]["licht"] = 0.5
    fass(h, (-1.62, 0, -0.98), 0.25, 0.62); fass(h, (-1.12, 0, -1.18), 0.23, 0.56, "korn"); kiste(h, (1.46, 0, -1.16), (0.60, 0.44, 0.48), um_y=8); kiste(h, (1.42, 0.44, -1.14), (0.42, 0.32, 0.36), um_y=-14); sack(h, (0.78, 0, -1.16), 0.22, 0.50); sack(h, (0.36, 0, 1.22), 0.21, 0.42, "korn"); sack(h, (0.82, 0, 1.26), 0.20, 0.46)
    geruest(h, 2.0, 1.5, 2.9, 2.36); laterne(h, (0.02, 1.62, 1.02), 0.42)
    for x0, x1, z in ((-1.78, -0.22, 0.73), (0.24, 1.78, 0.37)): flaeche(h, [(x1, 0.05, z), (x0, 0.05, z), (x0, 0.70, z), (x1, 0.70, z)], "bretter", 2, farbe=v3(0.80, 0.68, 0.62))  # Rückwand der Ladentische


def feder(h, fuss, spitze, breit, normale):
    """Riesige Schreibfeder: Kiel von fuss nach spitze mit leichtem Schwung, daran zwei Fahnen aus hellem Stoff mit eingerissenen Kanten. normale: wohin die Fläche zeigt."""
    a, b = np.asarray(fuss, float), np.asarray(spitze, float); n = eins(np.asarray(normale, float)); lang = np.sqrt(((b - a) ** 2).sum()); quer = eins(np.cross(n, b - a)); ort = lambda t: zug(a, b, t) + quer * lang * 0.10 * SIN(PI * t) - OBEN * 0.16 * t ** 4 * lang
    zeilen = [(0.20, 0.02, 0.02), (0.27, 0.55, 0.40), (0.40, 0.92, 0.62), (0.43, 0.66, 0.70), (0.56, 1.0, 0.78), (0.585, 0.97, 0.52), (0.70, 0.90, 0.72), (0.73, 0.62, 0.70), (0.84, 0.66, 0.50), (0.93, 0.36, 0.28), (1.0, 0.03, 0.03)]; G = []
    for t, l, m in zeilen: p = ort(t); q = eins(np.cross(n, ort(min(1.02, t + 0.02)) - ort(t - 0.02))); auf = eins(b - a) * breit * 0.30; G.append([p + (q * l * breit * k + auf * l * k + n * 0.10 * breit * SIN(PI * k)) for k in (1.0, 0.5)] + [p] + [p + (-q * m * breit * k + auf * m * k + n * 0.10 * breit * SIN(PI * k)) for k in (0.5, 1.0)])
    G = np.array(G)[::-1]; h.tuch(G, "leinen", 0.03, stoff="haus", farbe=v3(1, 0.985, 0.94)); grat(h, [ort(t) for t in np.linspace(0, 0.97, 7)], 0.050, 0.016, "stange", 5, (None, None))


def scriptorium(h):
    """Schreibstube: kleines Fachwerkhaus mit einem großen Bogenfenster, dahinter Schreibpult, Buch und Regal. Das Dach ist oben gekappt und trägt ein Tintenfass aus Bronze, darin steckt eine riesige Feder. Auf dem Dach vorn ein Tuch mit einem Buch."""
    r = h.r; dunkel = v3(0.72, 0.58, 0.52); mauer(h, (-1.38, -1.32, 1.38, 1.24, -0.02), (-1.36, -1.30, 1.36, 1.22, 0.42), 1, bauch=0, teile=3, dach="bretter"); x, zh, zv, y0, y1 = 1.28, -1.22, 1.14, 0.42, 2.12
    fachwerk(h, (x, zv), (x, zh), y0, y1, (1, 0), (0, 0.42, 1), ((0.97, 0.46),), farbe=dunkel); fachwerk(h, (x, zh), (-x, zh), y0, y1, (0, -1), (0, 0.32, 0.68, 1), ((0.02, 0.29), (0.98, 0.71)), farbe=dunkel); fachwerk(h, (-x, zh), (-x, zv), y0, y1, (-1, 0), (0, 0.5, 1), ((0.03, 0.46), (0.97, 0.54)), farbe=dunkel)
    # Vorderwand mit Bogenfenster: Putz rund um den Bogen, dahinter ein heller Raum
    P = bogen(h, (0, 0.60, zv + 0.02), 1.46, 1.34, 0.15, 0.20, 9)[:, :2]; oben = [(min(x, max(-x, a * 1.75)), y1) if 0 < i < 10 else (x if a > 0 else -x, b) for i, (a, b) in enumerate(P)]; oben[1], oben[9] = (x, P[1][1]), (-x, P[9][1]); oben[2], oben[8] = (x, y1), (-x, y1); auf = lambda p, z: v3(p[0], p[1], z)
    for i in range(10): h.viereck([auf(oben[i + 1], zv), auf(P[i + 1], zv), auf(P[i], zv), auf(oben[i], zv)], "putz", farbe=v3(1, 0.99, 0.97), voll=False)
    flaeche(h, [(-x, y0, zv), (x, y0, zv), (x, 0.60, zv), (-x, 0.60, zv)], "putz", farbe=v3(1, 0.99, 0.97)); zi = 0.18; von = len(h.stuecke)
    for i in range(10): h.viereck([auf(P[i], zv), auf(P[i + 1], zv), auf(P[i + 1], zi), auf(P[i], zi)], "putz", voll=False, farbe=v3(0.95, 0.80, 0.62))
    h.deckel([auf(p, zi) for p in P], "putz", zeigt=(0, 0, 1), farbe=v3(0.92, 0.76, 0.58)); flaeche(h, [(-0.73, 0.605, zv), (0.73, 0.605, zv), (0.73, 0.605, zi), (-0.73, 0.605, zi)], "bretter")
    for t in h.stuecke[von:]: t["licht"] = 0.75
    for sx in (-1, 1): h.balken((sx * x, y0 + 0.05, zv), (sx * x, y1 - 0.05, zv), 0.16, 0.16, 0.01, 1, enden=(None, None), farbe=dunkel)
    for y in (y0 + 0.06, y1 - 0.03): h.balken((-x - 0.05, y, zv), (x + 0.05, y, zv), 0.17, 0.13, 0.01, 1, farbe=dunkel)
    h.quader((0, 0.57, zv + 0.08), (1.86, 0.12, 0.26), fase=0.025, uneben=0.05, ohne="h")
    # Oberlicht mit drei Strahlen, nur nachts hell wie jede Scheibe, darunter offen
    k, q = 1.21, 0.73; P2 = np.array([(q * COS(a), k + q * SIN(a), zv - 0.05) for a in np.linspace(0, PI, 9)]); gx, gy, gw, gh, _ = FELDER["wasser"]; F = np.array([(0, i, i + 1) for i in range(1, 8)]); h.netz(P2, F, np.stack([gx + gw * (0.56 + 0.36 * (P2[:, 1] - k) / q), gy + gh * (0.66 + 0.08 * P2[:, 0])], 1)[F], "window", 30, v3(0.13, 0.13, 0.20)); h.brett((-q, k, zv - 0.02), (q, k, zv - 0.02), 0.075, 0.06, v3(0, 0, 1), enden=(None, None), krumm=0.0, farbe=dunkel)
    for a, dick in ((45, 0.045), (90, 0.050), (135, 0.055)): h.brett((0, k, zv - 0.03), (q * COS(np.radians(a)), k + q * SIN(np.radians(a)), zv - 0.03), 0.055, dick, v3(0, 0, 1), enden=(None, None), krumm=0.0, farbe=dunkel)
    # Schreibpult mit Buch und Kerze, hinten ein Bücherbrett
    von = len(h.stuecke); h.quader((0, 0.72, 0.62), (0.58, 0.26, 0.34), feld="brett1", fase=0, ohne="uh"); v2 = len(h.stuecke); h.quader((0, 0, 0), (0.80, 0.05, 0.50), feld="brett2", fase=0.012, uneben=0.02); flaeche(h, [(-0.27, 0.045, 0.19), (0.27, 0.045, 0.19), (0.27, 0.045, -0.17), (-0.27, 0.045, -0.17)], "buch"); stellen(h, v2, (0, 0.91, 0.66), um_x=38, ganz=False)
    h.stamm((0.50, 0.60, 0.72), (0.50, 0.98, 0.72), 0.035, 0.030, 0.0, 1, 6, "leinen", (None, "leinen"), farbe=v3(1, 1, 0.95)); h.loft([[(0.50 + b * COS(a), 0.98 + y, 0.72 + b * SIN(a)) for a in np.arange(5) * 2 * PI / 5] for b, y in ((0.012, 0), (0.030, 0.05), (0.004, 0.14))], "gluteisen", "u", stoff="glow", strecken=(0.4, 0.6), farbe=v3(1, 1, 1))
    for y in (1.02,): h.brett((-0.72, y, zi + 0.09), (0.72, y, zi + 0.09), 0.17, 0.04, krumm=0.0, farbe=dunkel)
    a = -0.68
    while a < 0.62: b = r.uniform(0.055, 0.10); hoch = r.uniform(0.17, 0.27); h.quader((a + b / 2, 1.04 + hoch / 2, zi + 0.09), (b * 0.94, hoch, 0.13), feld="leder", fase=0, uneben=0.03, ohne="uh", kante=30, farbe=[v3(0.80, 0.36, 0.30), v3(0.45, 0.62, 0.42), v3(1.0, 0.80, 0.42), v3(0.62, 0.50, 0.62), v3(1.0, 0.86, 0.70)][int(r.integers(5))]); a += b + (r.random() < 0.15) * 0.10
    for t in h.stuecke[von:]: t["licht"] = 0.65
    h.feuer.append(((0.20, 1.10, 0.85), 1.1, 1.0))
    # Dach mit Tintenfass und Feder
    q, y = [1.74, 1.38, 0.94, 0.50], [1.98, 2.36, 2.90, 3.54]; zeltdach(h, (0, -0.04), q, y, reihen=5, stueck=0.44); h.quader((0, 3.56, -0.04), (1.14, 0.12, 1.14), feld="balken1", fase=0.03, farbe=v3(0.66, 0.52, 0.48))
    h.gedreht((0, 3.61, -0.04), [(0.36, 0), (0.47, 0.13), (0.47, 0.32), (0.28, 0.48), (0.25, 0.54), (0.34, 0.60), (0.34, 0.67), (0.24, 0.67), (0.23, 0.58)], 10, "bronze", kante=35, dreh=0.3); h.deckel([(0.24 * COS(a), 4.20, -0.04 + 0.24 * SIN(a)) for a in np.arange(10) * PI / 5], "kohle", zeigt=OBEN, farbe=v3(0.35, 0.30, 0.55)); feder(h, (-0.08, 3.85, -0.04), (0.86, 6.30, -0.62), 0.46, (-0.10, 0.42, 0.90))
    K = [(0, b + 0.075, a - 0.04 + 0.065) for a, b in ((0.60, 3.39), (0.94, 2.90), (1.16, 2.63), (1.38, 2.36), (1.74, 1.98))]; von = len(h.stuecke); G = dachtuch(h, K, 1.42, teile=5, wellen=0.008); aufnaeher(h, G, BUCH, 0.5, 0.52, 0.52, luft=0.034); aufnaeher(h, G, ZEILEN, 0.5, 0.52, 0.52, luft=0.058, farbe=TINTE); [streif(h, G, *b, luft=0.012) for b in ((0.03, 0.08), (0.92, 0.97))]; stellen(h, von)
    # Tür rechts, Fenster links und hinten
    for i in range(3): h.brett((1.345, 0.42, 0.92 - i * 0.22), (1.345, 1.78, 0.92 - i * 0.22), 0.21, 0.05, v3(1, 0, 0), enden=(None, None), krumm=0.0, farbe=v3(0.86, 0.72, 0.62))
    for y in (0.74, 1.46): h.brett((1.385, y, 1.02), (1.385, y, 0.38), 0.08, 0.03, v3(1, 0, 0), "eisen", krumm=0.0, farbe=EISEN)
    h.quader((1.42, 0.14, 0.70), (0.16, 0.30, 0.74), fase=0.02, ohne="ul"); fenster(h, (-1.335, 1.32, 0.62), 0.34, 0.50, -90, False); fenster(h, (0, 1.32, -1.275), 0.44, 0.50, 180)
    geruest(h, 1.5, 1.5, 3.0, 2.36); laterne(h, (1.46, 1.52, 1.06), 0.42)


KUGEL = [[(0.42 * COS(a) - 0.40, 0.42 * SIN(a) - 0.40) for a in np.arange(10) * PI / 5]] + [[(-0.40 + a * 0.71 - b * 0.71, -0.40 + a * 0.71 + b * 0.71), (-0.40 + a * 0.71 + b * 0.71, -0.40 + a * 0.71 - b * 0.71), (-0.40 + l * 0.71 + c * 0.71, -0.40 + l * 0.71 - c * 0.71)] for a, b, c, l in ((0.50, 0.11, 0.0, 1.98), (0.44, 0.11, 0.0, 1.0), (0.44, 0.11, 0.0, 1.0))]  # Kugel mit Feuerschweif, die äußeren Zungen verschiebt _zunge
KUGEL[2:] = [[(x + dx, y + dy) for x, y in KUGEL[2]] for dx, dy in ((0.24, -0.24), (-0.24, 0.24))]


def kugel(h, ort, q, farbe=(0.62, 0.52, 0.50)):
    """Kanonenkugel aus dunklem Eisen."""
    h.gedreht(ort, [(q * 0.5, -q * 0.87), (q * 0.97, -q * 0.30), (q * 0.97, q * 0.30), (q * 0.5, q * 0.87)], 7, "eisen", kappen=(None, "eisen"), kante=70, strecken=(0.8, 0.3), farbe=v3(*farbe))


def cannon_tower(h):
    """Kanonenturm: gedrungener runder Turm mit Eisenreifen, darauf eine Plattform aus dunklen Bohlen. Ein Bronzerohr, fast so lang wie der Turm breit, liegt auf einer Holzlafette und schaut weit über den Rand. Vorn ein Tuch mit fliegender Kugel.
    Rohr und Lafette sind ein eigener Knoten "barrel", das Spiel dreht ihn um die Mitte des Turms: Was sonst oben steht, bleibt außerhalb von 1,17 oder unter 4,2."""
    r = h.r; dunkel = v3(0.66, 0.52, 0.48); auf = lambda q, grad, y: v3(SIN(np.radians(grad)) * q, y, COS(np.radians(grad)) * q); ring = rundmauer(h, (0, 0), [(1.45, -0.02), (1.34, 0.58), (1.28, 1.48), (1.24, 2.38), (1.22, 3.14)], 14)
    for q, y in ((1.335, 0.96), (1.27, 2.30)): h.loft([ring(q + 0.004, y - 0.06), ring(q, y + 0.06)], "eisen", "u", kante=40, strecken=(1, 0), farbe=EISEN)
    # Plattform auf zehn Streben
    for i in range(10): a = i * 36 + 18; h.balken(auf(1.12, a, 2.35), auf(1.54, a, 3.14), 0.13, 0.14, 0.0, 1, enden=(None, None), farbe=dunkel)
    h.loft([ring(1.18, 3.10), ring(1.66, 3.10), ring(1.66, 3.30), ring(1.18, 3.30)], "bretter", "u", kante=20, farbe=dunkel); h.deckel(ring(1.60, 3.305), "bretter", zeigt=OBEN, farbe=v3(0.90, 0.80, 0.74)); h.loft([ring(1.69, 3.15), ring(1.69, 3.25)], "eisen", "u", kante=40, strecken=(1, 0), farbe=EISEN)
    for i in range(17):  # Brüstung aus Bohlen, vorn offen für das Rohr
        a = 38 + i * 284 / 16; o = r.uniform(3.94, 4.08) if 0 < i < 16 else 4.16; h.brett(auf(1.60, a, 3.26), auf(1.62, a + r.normal() * 0.4, o), 0.50, 0.075, auf(1, a, 0), enden=(None, "hirn6"), krumm=0.0, farbe=dunkel * r.uniform(0.94, 1.12))
    w = np.radians(np.linspace(35, 325, 15)); h.loft([[v3(SIN(b) * q, y, COS(b) * q) for b in w] for q, y in ((1.665, 3.62), (1.670, 3.74))], "eisen", "u", zu=False, kante=40, strecken=(1, 0), farbe=EISEN, um=False)
    # Rohr und Lafette
    h.gruppe = "barrel"; von = len(h.stuecke); teile = ([(0.05, -0.20), (0.115, -0.14), (0.06, -0.06), (0.24, 0.0), (0.34, 0.08), (0.34, 0.20)], [(0.31, 0.20), (0.30, 0.74)], [(0.355, 0.72), (0.355, 0.86)], [(0.29, 0.86), (0.255, 1.60)], [(0.30, 1.58), (0.30, 1.68)], [(0.245, 1.68), (0.225, 2.24)], [(0.24, 2.22), (0.33, 2.36), (0.345, 2.46), (0.30, 2.54), (0.18, 2.54), (0.17, 2.30)])
    for i, t in enumerate(teile): h.gedreht((0, 0, 0), t, 11, "bronze", kante=38, dreh=0, strecken=(0.95, 0.15) if i % 2 else (0.5, 0.05), farbe=v3(1, 0.95, 0.90) * (0.92 if i % 2 else 1.0), kappen={0: (None, "bronze"), 2: ("bronze", "bronze"), 4: ("bronze", "bronze"), 6: (None, "kohle")}.get(i, (None, None)))
    for s in (-1, 1): h.stamm((s * 0.24, 1.02, 0), (s * 0.50, 1.02, 0), 0.075, 0.070, 0.0, 1, 7, "bronze", (None, "bronze"))
    stellen(h, von, (0, 4.02, -0.86), um_x=78)
    for s in (-1, 1):
        h.balken((s * 0.42, 3.46, -1.06), (s * 0.42, 3.84, 0.52), 0.14, 0.30, 0.0, 1, farbe=v3(0.86, 0.68, 0.60)); h.quader((s * 0.42, 4.04, 0.24), (0.15, 0.30, 0.34), feld="balken2", fase=0.02, ohne="u", farbe=v3(0.86, 0.68, 0.60)); m = v3(s * 0.60, 3.68, 0.30); w = np.arange(10) * PI / 5; rad = lambda q, x: [(m[0] + s * x, m[1] + COS(a) * q, m[2] + SIN(a) * q) for a in w]
        h.loft([rad(0.36, -0.06), rad(0.375, -0.055), rad(0.375, 0.055), rad(0.36, 0.06)], "eisen", "u", kante=30, farbe=EISEN); h.deckel(rad(0.36, 0.058), "hirn2", zeigt=(s, 0, 0), farbe=v3(0.90, 0.74, 0.64)); h.deckel(rad(0.36, -0.058), "hirn2", zeigt=(-s, 0, 0), farbe=v3(0.7, 0.6, 0.55)); h.stamm(m, m + v3(s * 0.12, 0, 0), 0.07, 0.055, 0.0, 1, 6, "eisen", (None, "eisen"), farbe=EISEN)
    h.stamm((-0.6, 3.68, 0.30), (0.6, 3.68, 0.30), 0.055, 0.055, 0.0, 1, 6, "stange", (None, None)); h.balken((-0.40, 3.50, -0.90), (0.40, 3.50, -0.90), 0.14, 0.14, 0.0, 1, enden=(None, None), farbe=dunkel); h.gruppe = "haus"
    for grad, y in ((99, 3.44), (111.5, 3.44), (124, 3.44), (105, 3.69)): kugel(h, auf(1.375, grad, y), 0.145)
    pulverfass(h, auf(1.34, -108, 3.31), 0.19, 0.44)
    # Tür, Kugelstapel und Pulverfass am Fuß, Schießscharten
    P = bogen(h, (0, 0, 1.36), 0.80, 1.40, 0.16, 0.28); h.deckel(P + v3(0, 0, 0.065), "bretter", zeigt=(0, 0, 1), dreh=PI / 2, farbe=v3(0.80, 0.64, 0.56)); [h.brett((-0.39, y, 1.445), (0.39, y + 0.01, 1.445), 0.10, 0.035, v3(0, 0, 1), "eisen", krumm=0.0, farbe=EISEN) for y in (0.34, 0.98)]
    w = np.arange(7) * PI / 3.5; h.seil(np.stack([0.24 + 0.055 * SIN(w), 0.68 - 0.055 * COS(w), np.full(7, 1.45)], 1), 0.013, 4, True, "bronze")
    for x, y, z in ((-1.24, 0.15, 1.10), (-0.94, 0.15, 1.22), (-1.02, 0.15, 0.96), (-1.07, 0.38, 1.10)): kugel(h, (x, y, z), 0.155)
    pulverfass(h, (1.06, 0, 1.12), 0.20, 0.46, False)
    for a, y in ((90, 1.70), (-90, 1.90), (180, 1.35)): scharte(h, auf(1.265, a, y), a, 0.12, 0.46)
    # Tuch, Fahne
    h.stamm((-0.66, 3.02, 1.47), (0.66, 3.03, 1.47), 0.034, 0.032, 0.0, 1, 5, "stange", ("hirn3", "hirn3")); von = len(h.stuecke); G = fahne(h, 1.14, 1.16, 0.18, 5, 6, 0.012); aufnaeher(h, G, KUGEL, 0.5, 0.50, 0.42, luft=0.036); [streif(h, G, *q, luft=0.012) for q in ((0.04, 0.10), (0.90, 0.96))]; stellen(h, von, (0, 3.02, 1.475))
    for a in (-146, 146):  # über die hintere Brüstung gelegt, so sieht man sie auch aus der Karte
        von = len(h.stuecke); G = np.array([[(x * (1 + 0.03 * SIN(i * 2.0)), y - 0.05 * (i in (0, 5)) * COS(x * 9), z + 0.010 * SIN(x * 8 + i)) for x in np.linspace(-0.44, 0.44, 4)] for i, (z, y) in enumerate(((1.545, 3.42), (1.555, 4.06), (1.60, 4.16), (1.685, 4.12), (1.700, 3.70), (1.695, 3.36)))]); h.tuch(G, "tuch", 0.022); [streif(h, G, *q, luft=0.014) for q in ((0.05, 0.14), (0.86, 0.95))]
        stellen(h, von, um_y=a)
    wimpel(h, (0.0, 3.00, -1.735), 2.55, 1.10, 14)
    geruest(h, 1.5, 1.5, 3.2, 2.44); laterne(h, (0.74, 1.44, 1.32), 0.40)


def great_portal(h):
    """Großes Portal: Zwei schräge Hörner aus gestapeltem Fels wachsen aus einer Platte und biegen sich zu einem Ring, der oben offen bleibt, das rechte greift über das linke. Stumpfe graue Kristalle sitzen daran.
    Eigener Knoten "light" (an): Licht im Ring, leuchtende Kristalle und Kerben. Ausgeblendet ist das Portal grau und tot."""
    r = h.r
    for x0, x1 in ((-3.44, -1.76), (-1.74, 0.02), (0.04, 1.80), (1.82, 3.44)):  # Platte aus großen Steinen
        for z0, z1 in ((-1.44, r.uniform(-0.12, 0.12)), (None, 1.44)): z0 = z1alt if z0 is None else z0; z1alt = z1 + 0.02; hoch = r.uniform(0.20, 0.27); h.quader(((x0 + x1) / 2, hoch / 2 - 0.01, (z0 + z1) / 2), (x1 - x0, hoch, z1 - z0), feld="fels", fase=0.05, uneben=0.06, ohne="u")
    q = np.radians(np.arange(8) * 45 + 22.5); hoerner = []
    for s, W, dicken, n in ((1, [(2.42, 0.10, 0.12), (2.90, 1.20, 0.10), (2.96, 2.60, 0.04), (2.52, 3.98, -0.04), (1.52, 5.12, -0.12), (0.18, 5.72, -0.20)], (0.66, 0.54, 0.49, 0.42, 0.30, 0.07), 11), (-1, [(-2.42, 0.10, -0.10), (-2.92, 1.30, -0.06), (-2.90, 2.70, 0.02), (-2.36, 3.96, 0.10), (-1.46, 4.76, 0.18), (-0.66, 5.06, 0.24)], (0.70, 0.56, 0.50, 0.42, 0.30, 0.09), 10)):
        W = weich(W, n); d = np.interp(np.linspace(0, 1, len(W)), np.linspace(0, 1, 6), dicken); L = eins(np.gradient(W, axis=0)); ringe = []
        for i, (p, l) in enumerate(zip(W, L)): x = eins(np.cross(l, (0, 0, 1))); z = np.cross(x, l); ringe.append((p, x, z, l))
        for i in range(len(W) - 1):
            k = 1 + r.normal(0, 0.035, 8); ring = lambda j, f: ringe[j][0] + (COS(q) * d[j] * f * k)[:, None] * ringe[j][1] + (SIN(q) * d[j] * f * k)[:, None] * ringe[j][2]
            h.loft([ring(i, 1.07), ring(i + 1, 0.97)], "fels", "u", kappen=("fels" if i else None, "fels"), kante=22, strecken=(1, 0), farbe=np.clip(v3(0.93, 0.92, 0.95) * (1 + r.normal() * 0.05), 0, 1)); h.stuecke[-1 - (2 if i else 1)].pop("an", None)
        hoerner.append((s, W, d, ringe))
        for nr, i in enumerate((2, 4, 7)):  # Kerben auf der Vorder- und Rückseite, je eine unter, zwischen und über den Tüchern
            for seite in (1, -1): p, x, z, l = ringe[i]; m = zug(W[i], W[i + 1], 0.5); a = 0.5 * (d[i] * 1.07 + d[i + 1] * 0.97) * 0.945; g = 0.15 * d[i] / 0.5; kerben(h, np.array(RUNEN[(nr + (0 if s > 0 else 3)) % len(RUNEN)]) * g, 0.017, lambda u, v, luft: m + z * seite * (a + luft + 0.03) + x * u * seite + l * v); h.stuecke[-1]["gruppe"] = "light"
    # Kristalle: jeder zweimal, einmal grau, einmal etwas größer und leuchtend
    def an(s, t, dreh, lang, dick, kipp=0.5): _, W, d, ringe = hoerner[0 if s > 0 else 1]; i = int(t * (len(W) - 1)); p, x, z, l = ringe[i]; a = np.radians(dreh); raus = x * COS(a) + z * SIN(a); b = p + raus * d[i] * 0.72; return b, b + eins(raus + l * kipp) * lang, dick
    fx, fy = FELDER["kristall"][:2]; sx, sy = FELDER["fels"][:2]
    for fuss, spitze, dick in (an(1, 0.24, 52, 0.66, 0.17, 2.6), an(1, 0.50, 8, 0.92, 0.19, 1.3), an(1, 0.70, 20, 0.80, 0.15, 0.6), an(1, 0.42, 62, 0.66, 0.12, 1.0), an(-1, 0.36, 160, 0.88, 0.19, 1.6), an(-1, 0.60, 186, 0.84, 0.16, 0.9), an(-1, 0.80, 165, 0.62, 0.12, 0.6),
                               (v3(1.62, 0.12, 0.62), v3(1.40, 1.36, 0.80), 0.22), (v3(1.95, 0.12, 0.92), v3(2.06, 0.86, 1.18), 0.15), (v3(-1.70, 0.12, 0.60), v3(-1.44, 1.10, 0.84), 0.20), (v3(-2.10, 0.12, 0.90), v3(-2.36, 0.92, 1.10), 0.15), (v3(-1.80, 0.12, -0.72), v3(-1.60, 1.02, -0.92), 0.18), (v3(1.80, 0.12, -0.72), v3(1.62, 1.20, -0.90), 0.20)):
        st = r.bit_generator.state; kristall(h, fuss, spitze, dick, bauch=0.72); t = h.stuecke[-1]; t["stoff"] = 0; t["uv"] = t["uv"] + [sx - fx + 40, sy - fy + 30]; t["C"] = t["C"] * v3(0.88, 0.86, 0.98)
        r.bit_generator.state = st; l = eins(spitze - fuss); kristall(h, fuss, spitze + l * 0.05, dick * 1.10, bauch=0.72); h.stuecke[-1]["gruppe"] = "light"
    # Licht im Ring: dunkler Grund, darauf Wirbel aus zwei Lagen heller Zungen, in der Mitte weiß. Von beiden Seiten
    m = v3(0, 2.72, 0); R = np.concatenate([hoerner[0][1], hoerner[1][1][::-1]]) - m; w = np.arctan2(R[:, 1], R[:, 0]); o = np.argsort(w); rand = lambda a: np.interp((a + PI) % (2 * PI) - PI, w[o], np.sqrt((R[:, :2] ** 2).sum(1))[o], period=2 * PI) - 0.10; rand2 = lambda a: min(rand(a), 2.62 / max(1e-3, -SIN(a)) if SIN(a) < 0 else 9)
    h.gruppe = "light"; fx, fy, fw, fh, px = FELDER["kristall"]; ton = lambda u, v: np.stack(np.broadcast_arrays(fx + fw * np.asarray(u, float), fy + fh * np.asarray(v, float)), -1); ort = lambda t, a, z: m + v3(COS(a) * t * rand2(a), SIN(a) * t * rand2(a), z)
    for seite in (1, -1):
        a = np.arange(26) * 2 * PI / 26; P = np.array([ort(t, b, 0.02 * seite) for t in (0.45, 0.80, 1.0) for b in a] + [ort(0, 0, 0.02 * seite)]); F = [(i, (i + 1) % 26, 78) for i in range(26)] + [f for j in (0, 1) for i in range(26) for f in ((j * 26 + i, j * 26 + 26 + i, j * 26 + 26 + (i + 1) % 26), (j * 26 + i, j * 26 + 26 + (i + 1) % 26, j * 26 + (i + 1) % 26))]; F = np.array(F)[:, ::seite]; h.netz(P, F, ton(0.63, np.append(np.repeat([0.66, 0.90, 0.96], 26), 0.40))[F], "glow", 80, v3(1, 1, 1))
        # Jede Zunge liegt ein wenig vor der vorigen und steigt zur Mitte hin an: Wo sie sich krümmen, überdecken sie sich, auf einer Ebene würde das flimmern
        for lage, (zahl, breit, dreh, start, u0, v0, v1) in enumerate(((7, 0.36, 2.5, 0.99, 0.46, 0.94, 0.40), (7, 0.17, 2.7, 0.90, 0.02, 0.72, 0.05))):  # Farbtreppe aus einem Streifen des Kristallfelds, außen dunkel
            for k in range(zahl):
                t = np.linspace(start, 0.10, 8); a = k * 2 * PI / zahl + 0.35 * lage + r.normal() * 0.05 + dreh * (1 - t) ** 1.15; b = breit * SIN(PI * np.clip((start - t) / start * 0.86 + 0.02, 0, 1)) ** 0.8; vor = seite * (0.035 * (1 + lage) + 0.002 * k + 0.003 * np.arange(8)); P = np.array([[ort(u, c - e, d), ort(u, c + e, d)] for u, c, e, d in zip(t, a, b, vor)]).reshape(-1, 3); F = np.array([f for i in range(7) for f in ((2 * i, 2 * i + 1, 2 * i + 3), (2 * i, 2 * i + 3, 2 * i + 2))]); n = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])[:, 2].sum(); F = F if n * seite > 0 else F[:, ::-1]
                h.netz(P, F, ton(u0, np.repeat(np.linspace(v0, v1, 8), 2))[F], "glow", 80, v3(1, 1, 1))
        P = np.array([ort(0.17 * (1 if i % 2 else 0.62), i * PI / 8, 0.12 * seite) for i in range(16)] + [ort(0, 0, 0.16 * seite)]); F = np.array([(i, (i + 1) % 16, 16) for i in range(16)])[:, ::seite]; h.netz(P, F, ton(0.68, np.append(np.full(16, 0.10), 0.03))[F], "glow", 80, v3(1, 1, 1))
    h.gruppe = "haus"
    # Volksfarbe: Läufer auf der Platte, um beide Hörner gewickelte Tücher mit flatternden Enden
    G = [[(x + 0.03 * SIN(z * 5), 0.30 + 0.012 * SIN(x * 7 + z * 4), z) for x in np.linspace(-0.80, 0.80, 5)] for z in (-1.20, -0.4, 0.4, 1.10, 1.42)]; h.tuch(G, "banner", 0.03, hinten=False); [streif(h, np.array(G), *b, luft=0.012) for b in ((0.05, 0.12), (0.88, 0.95))]
    for s, W, d, ringe in hoerner:
        for i in (3, 7):
            p, x, z, l = ringe[i]; ring = lambda t, f: p + l * t + (COS(q) * (d[i] * 1.07 + f))[:, None] * x + (SIN(q) * (d[i] * 1.07 + f))[:, None] * z; h.loft([ring(-0.13, 0.02), ring(-0.10, 0.06), ring(0.10, 0.05), ring(0.13, 0.0)], "tuch", "u", stoff="cloth", kante=40, farbe=v3(1, 1, 1))
        i = 7; p = ringe[i][0]; von = len(h.stuecke); G = fahne(h, 0.40, 1.42 if s > 0 else 1.20, -0.18, 6, 3, 0.05); streif(h, G, 0.36, 0.64, luft=0.012); stellen(h, von, p + v3(0, -d[i] * 0.55, d[i] + 0.10))
    geruest(h, 3.5, 1.5, 3.4, 2.5)


def camp(h):
    """Verlassenes Lager: ein Zelt aus geflicktem Leinen, hinten eingesunken, weil die Stange gebrochen ist, eine kalte Feuerstelle mit Kessel und eine Truhe mit Eisenbändern. Der Deckel ist ein eigener Knoten "lid", Drehpunkt an der Angel hinten oben."""
    r = h.r; h.grund = (2.5, 2.5); hell = v3(0.90, 0.80, 0.62)
    # Zelt: First vorn hoch, hinten geknickt
    von = len(h.stuecke); zf = np.linspace(1.30, -1.30, 6); yf = np.array([1.86, 1.72, 1.52, 1.22, 0.92, 0.74]); xf = np.array([0.0, 0.02, 0.05, 0.10, 0.18, 0.22]); fuss = np.array([1.14, 1.16, 1.15, 1.10, 1.02, 0.90])
    for s in (-1, 1):
        G = np.array([[(x + s * (f * v), y * (1 - v) - 0.16 * SIN(PI * v) * (y / 1.8) * (0.7 + 0.3 * COS(i * 2.1)) + 0.02, z + 0.03 * SIN(v * 7 + i)) for i, (x, y, z, f) in enumerate(zip(xf, yf, zf, fuss))][::s] for v in np.linspace(0, 1, 6)]); h.tuch(G, "tuch", 0.035, stoff="haus", farbe=hell); g = len(h.stuecke)
        for u, v, a, f in (((0.30, 0.52, 0.19, v3(0.80, 0.56, 0.42)), (0.70, 0.30, 0.14, v3(0.62, 0.62, 0.46))) if s > 0 else ((0.44, 0.40, 0.17, v3(0.72, 0.60, 0.62)),)): w = r.normal() * 0.2; aufnaeher(h, G, [[(COS(b + w) * 1.1, SIN(b + w)) for b in np.radians([225, 315, 45, 135])]], u, v, a, luft=0.030, farbe=f)
    G = [[(xf[-1] + q * fuss[-1] * v * 0.98, yf[-1] * (1 - v) + 0.02, -1.30 - 0.03 * SIN(q * 5)) for q in (1, 0.5, 0, -0.5, -1)] for v in (0.0, 0.34, 0.67, 1.0)]; h.tuch(G, "tuch", 0.03, stoff="haus", farbe=hell * 0.94)
    for s in (-1, 1): h.stamm((s * 1.04, 0, 1.22), (-s * 0.12, 2.06, 1.26), 0.045, 0.038, 0.02, 1, 5, "stange", (None, "hirn3")); G = [[(s * (0.10 + 0.98 * v) - s * u * (0.10 + 0.42 * v), 1.76 * (1 - v) + 0.05 + 0.02 * u, 1.32 + 0.10 * u * (0.4 + v) + 0.02 * SIN(v * 8)) for u in (0, 0.5, 1)][::-s] for v in np.linspace(0, 1, 5)]; h.tuch(G, "tuch", 0.03, stoff="haus", farbe=hell * 1.04)  # vorn zwei zurückgeschlagene Bahnen
    h.stamm((0.02, 1.88, 1.42), (0.08, 1.50, 0.20), 0.040, 0.036, 0.0, 1, 5, "stange", ("hirn3", None)); h.stamm((0.26, 0, -1.40), (0.16, 0.96, -1.36), 0.042, 0.036, 0.0, 1, 5, "stange", (None, "hirn3")); h.stamm((0.46, 0.06, -1.50), (1.12, 0.05, -1.42), 0.036, 0.034, 0.0, 1, 5, "stange", ("hirn3", "hirn3"))
    for x, z, a, b in ((-1.62, 1.70, 0.0, 1.98), (1.62, 1.66, 0.0, 1.98)): h.seil([(a, b, 1.26), (zug(a, x, 0.5), b * 0.46, zug(1.26, z, 0.5)), (x, 0.10, z)], 0.014, 3, kappen=(None, None)); h.stamm((x * 1.02, 0, z * 1.01), (x * 0.96, 0.20, z * 0.97), 0.028, 0.024, 0.0, 1, 4, "stange", (None, "hirn3"))
    for t in h.stuecke[von:]: t["C"] = t["C"] * (v3(0.66, 0.56, 0.50) + (1 - v3(0.66, 0.56, 0.50)) * np.clip(t["P"][..., 1:2] / 0.55, 0, 1))  # unten vom Boden braun
    h.stamm((-0.20, 0.15, 1.30), (0.52, 0.15, 1.36), 0.145, 0.140, 0.0, 1, 8, "leder", ("leinen", "leinen"), farbe=v3(0.70, 0.50, 0.46)); stellen(h, von, (-0.98, 0, -0.62), um_y=14, ganz=False)
    # Feuerstelle: Steinkranz, Asche, verkohlte Scheite, Dreibein mit Kessel
    fx, fz = 0.28, 1.30
    for i in range(9): a = i * 2 * PI / 9 + r.normal() * 0.08; b = r.uniform(0.20, 0.28); h.quader((fx + COS(a) * 0.50, b * 0.32, fz + SIN(a) * 0.50), (b, b * 0.78, b * 1.15), achsen=[(-SIN(a), 0, COS(a)), (0, 1, 0), (COS(a), 0, SIN(a))], fase=0.03, uneben=0.22, ohne="u")
    h.deckel([(fx + COS(a) * 0.46, 0.03, fz + SIN(a) * 0.46) for a in np.arange(9) * 2 * PI / 9], "kohle", mitte=(fx, 0.10, fz), zeigt=OBEN, farbe=v3(0.95, 0.90, 0.92))
    for a, l in ((0.5, 0.36), (2.5, 0.34), (4.4, 0.38)): h.stamm((fx + COS(a) * l, 0.08, fz + SIN(a) * l), (fx - COS(a) * 0.08, 0.22, fz - SIN(a) * 0.08), 0.060, 0.045, 0.02, 1, 6, "rinde", ("hirn0", None), farbe=v3(0.34, 0.28, 0.30))
    for a in (0.2, 2.3, 4.4): h.stamm((fx + COS(a) * 0.72, 0, fz + SIN(a) * 0.72), (fx - COS(a) * 0.07, 1.34, fz - SIN(a) * 0.07), 0.034, 0.028, 0.01, 1, 5, "stange", (None, "hirn3"))
    h.seil([(fx, 1.24, fz), (fx, 0.80, fz)], 0.012, 3, kappen=(None, None)); h.gedreht((fx, 0.42, fz), [(0.08, 0), (0.19, 0.08), (0.21, 0.20), (0.17, 0.30), (0.20, 0.34), (0.16, 0.32), (0.15, 0.22)], 9, "eisen", kante=40, kappen=("eisen", "kohle"), farbe=v3(0.52, 0.44, 0.44)); w = np.linspace(0, PI, 5); h.seil(np.stack([fx + COS(w) * 0.19, 0.75 + SIN(w) * 0.10, np.full(5, fz)], 1), 0.012, 3, kappen=(None, None), feld="eisen")
    h.stamm((-0.62, 0.16, 1.96), (0.72, 0.17, 2.20), 0.165, 0.155, 0.03, 2, 8)  # Sitzstamm
    # Truhe: offener Kasten mit Inhalt, Eisenbänder, dazu der gewölbte Deckel
    bx, bz, B, T, H = 1.62, 0.30, 1.06, 0.66, 0.46; holz = v3(0.94, 0.72, 0.58)
    for z, ohne in ((bz + T / 2 - 0.04, "u"), (bz - T / 2 + 0.04, "u")): h.quader((bx, H / 2, z), (B, H, 0.08), feld="brett2", fase=0.012, uneben=0.02, ohne=ohne, farbe=holz)
    for s in (-1, 1): h.quader((bx + s * (B / 2 - 0.04), H / 2, bz), (0.08, H, T - 0.10), feld="brett3", fase=0, uneben=0.02, ohne="u", farbe=holz * 0.94)
    h.deckel([(bx + a * (B / 2 - 0.06), 0.30, bz + b * (T / 2 - 0.06)) for a, b in ((-1, 1), (0, 1), (1, 1), (1, -1), (0, -1), (-1, -1))], "bronze", mitte=(bx, 0.45, bz - 0.02), zeigt=OBEN); [kugel(h, (bx + a, 0.42, bz + b), 0.075, f) for a, b, f in ((-0.24, 0.10, (0.9, 0.35, 0.35)), (0.26, 0.06, (0.4, 0.75, 0.9)))]
    for x in (-0.36, 0.36): h.brett((bx + x, 0.0, bz + T / 2 + 0.012), (bx + x, H - 0.01, bz + T / 2 + 0.012), 0.10, 0.026, v3(0, 0, 1), "eisen", enden=(None, None), krumm=0.0, farbe=EISEN); h.brett((bx + x, 0.0, bz - T / 2 - 0.012), (bx + x, H - 0.01, bz - T / 2 - 0.012), 0.10, 0.026, v3(0, 0, -1), "eisen", enden=(None, None), krumm=0.0, farbe=EISEN)
    h.brett((bx - B / 2 - 0.01, 0.06, bz + T / 2 + 0.018), (bx + B / 2 + 0.01, 0.06, bz + T / 2 + 0.018), 0.10, 0.03, v3(0, 0, 1), "eisen", enden=(None, None), krumm=0.0, farbe=EISEN); h.quader((bx, H - 0.10, bz + T / 2 + 0.02), (0.20, 0.18, 0.05), feld="bronze", fase=0.015, ohne="h")
    von = len(h.stuecke); h.gruppe = "lid"
    prof = lambda x, f: np.array([(x, 0.02 + 0.27 * f * SIN(a), T / 2 - (T / 2 + 0.015) * f * COS(a)) for a in np.linspace(0, PI, 8)] + [(x, 0.06 * (f - 1), T / 2 + (T / 2 + 0.015) * f), (x, 0.06 * (f - 1), T / 2 - (T / 2 + 0.015) * f)])  # die Bänder hören einen Hauch höher auf
    h.loft([prof(-B / 2 - 0.015, 1), prof(B / 2 + 0.015, 1)], "bretter", "v", kappen=("brett1", "brett1"), kante=40, farbe=holz); [h.loft([prof(x - 0.055, 1.07), prof(x + 0.055, 1.07)], "eisen", "v", kappen=("eisen", "eisen"), kante=40, farbe=EISEN) for x in (-0.36, 0.36)]
    h.quader((0, 0.02, T + 0.022), (0.13, 0.17, 0.05), feld="bronze", fase=0.015); stellen(h, von, (bx, H + 0.004, bz - T / 2)); h.dreh["lid"] = (bx, H + 0.004, bz - T / 2); h.gruppe = "haus"
    # Spaten im Boden, Sack
    h.stamm((2.18, 0.02, -0.62), (2.26, 1.20, -0.56), 0.030, 0.026, 0.01, 1, 6, "stange", (None, None)); h.stamm((2.14, 1.20, -0.56), (2.38, 1.21, -0.56), 0.026, 0.026, 0.0, 1, 5, "stange", ("hirn3", "hirn3")); h.brett((2.175, -0.02, -0.62), (2.195, 0.28, -0.608), 0.24, 0.03, v3(0, 0, 1), "eisen", krumm=0.0, farbe=EISEN); sack(h, (1.30, 0, -0.52), 0.26, 0.54)
    h.gedreht((-0.36, 0, 1.24), [(0.10, 0), (0.12, 0.10), (0.09, 0.16)], 7, "lehm", kante=50, kappen=(None, "kohle"), farbe=v3(0.90, 0.70, 0.62))


def old_portal(h):
    """Altes Portal: derselbe Steinring wie great_portal (gleiche Linien, gleiche Zeichen), vor langer Zeit zerbrochen und tot. Das große Horn greift noch über die Lücke, das andere ist auf halber Höhe gebrochen, sein oberes Stück liegt davor im Boden.
    Kristalle erloschen oder abgeschlagen, Moos auf allem, was nach oben zeigt, Ranken am Horn. Nichts leuchtet, nichts trägt Volksfarbe. Unter dem Ring und vorn rechts ist Platz für das Teil camp (in data/world.json).
    Man sieht den Ring von hinten (am Ende halb gedreht): So steht das große Horn links, und der Rauch vom Feuer rechts steigt durch die Lücke, statt es zu verdecken. Darum heißt bis dahin „vorn“ minus z."""
    r = h.r; h.grund = (3.5, 3.5); mitte = v3(0, -0.2, -2.2); q = np.radians(np.arange(8) * 45 + 22.5); bruch = v3(1, 0.97, 0.90); MOOS = (v3(0.43, 0.66, 0.34), v3(0.58, 0.84, 0.44), v3(0.78, 1.0, 0.58))
    fx, fy, fw, fh, px = FELDER["fels"]; tx, ty, tw, th, _ = FELDER["tuch"]

    def linie(punkte, dicken, n): W = weich(punkte, n) + mitte; L = eins(np.gradient(W, axis=0)); X = eins(np.cross(L, (0, 0, 1))); return W, np.interp(np.linspace(0, 1, n + 1), np.linspace(0, 1, 6), dicken), X, np.cross(X, L), L
    rechts = linie([(2.42, 0.10, 0.12), (2.90, 1.20, 0.10), (2.96, 2.60, 0.04), (2.52, 3.98, -0.04), (1.52, 5.12, -0.12), (0.18, 5.72, -0.20)], (0.66, 0.54, 0.49, 0.42, 0.30, 0.07), 11)
    links = linie([(-2.42, 0.10, -0.10), (-2.92, 1.30, -0.06), (-2.90, 2.70, 0.02), (-2.36, 3.96, 0.10), (-1.46, 4.76, 0.18), (-0.66, 5.06, 0.24)], (0.70, 0.56, 0.50, 0.42, 0.30, 0.09), 10)

    def bruchstelle(R, l):  # rauer Bruch in den Ring R, zeigt nach l
        c = R.mean(0); I = c + (R[::2] - c) * 0.52 + l * r.uniform(-0.16, 0.07, 4)[:, None]; P = np.concatenate([R, I]); F = [f for j in range(4) for f in ((2 * j, 2 * j + 1, 8 + j), (2 * j + 1, (2 * j + 2) % 8, 8 + (j + 1) % 4), (2 * j + 1, 8 + (j + 1) % 4, 8 + j))] + [(8, 9, 10), (8, 10, 11)]
        a, b, _ = rahmen(l); T = np.stack([(P - c) @ a, (P - c) @ b], 1) * px * 0.6 + [fx + 150, fy + 96]; F = np.array(F); F = F if np.cross(P[1] - P[0], P[8] - P[0]) @ l > 0 else F[:, ::-1]; h.netz(P, F, T[F], "haus", 15, bruch)

    def steine(horn, von, bis, unten=None, oben=None):  # die Steine von bis bis - 1 eines Horns; unten, oben: so weit ragen die acht Ecken an einem Bruch vor
        W, d, X, Z, L = horn
        for i in range(von, bis):
            k = 1 + r.normal(0, 0.045, 8); k[r.integers(8)] *= 0.87; ring = lambda j, f, vor=np.zeros(8): W[j] + (COS(q) * d[j] * f * k)[:, None] * X[j] + (SIN(q) * d[j] * f * k)[:, None] * Z[j] + vor[:, None] * L[j]
            a, b = i == von and unten is not None, i == bis - 1 and oben is not None; A, B = ring(i, 1.07, -unten if a else np.zeros(8)), ring(i + 1, 0.97, oben if b else np.zeros(8))
            h.loft([A, B], "fels", "u", kappen=(None if a else "fels", None if b else "fels"), kante=22, strecken=(1, 0), farbe=np.clip(v3(0.83, 0.81, 0.82) * (1 + r.normal() * 0.08) * (1 + v3(0.05, 0.0, -0.09) * r.normal()), 0, 1))
            if a: bruchstelle(A, -L[i])
            if b: bruchstelle(B, L[i + 1])

    def zeichen(horn, i, nr, seiten=(1, -1)):  # dieselben Kerben wie am Großen Portal, nur dunkel
        W, d, X, Z, L = horn; m = zug(W[i], W[i + 1], 0.5); a = 0.5 * (d[i] * 1.07 + d[i + 1] * 0.97) * 0.945
        for s in seiten: kerben(h, np.array(RUNEN[nr]) * 0.19 * d[i] / 0.5, 0.0115, lambda u, v, luft: m + Z[i] * s * (a + luft + 0.03) + X[i] * u * s + L[i] * v); h.stuecke.pop()

    def riss(horn, i, zug_, s=1):  # dunkler Sprung quer über mehrere Kanten eines Steins: Streckenzug (u, v) auf der Fläche nach vorn (s = 1) oder hinten
        W, d, X, Z, L = horn; m = zug(W[i], W[i + 1], 0.5); a = 0.5 * (d[i] * 1.07 + d[i + 1] * 0.97) * 0.945; z = np.array(zug_, float); kerben(h, np.concatenate([z[:-1], z[1:]], 1), 0.011, lambda u, v, luft: m + Z[i] * s * (a + luft + 0.028) + X[i] * u * s + L[i] * v); h.stuecke.pop()

    def moos(horn, von, bis, hoch=0.06, auf=OBEN, ton=1, offen=0.28):  # Decke auf allem, was am Horn nach oben zeigt, die Ränder stecken im Stein
        W, d, X, Z, L = horn; n = max(4, round((bis - von) * 2.4)); R = []; w = np.linspace(-PI, PI, 145)
        for i, t in enumerate(np.linspace(von, bis, n)):
            an = lambda A: np.array([np.interp(t, np.arange(len(W)), A[:, j]) for j in range(3)]); x, z, dd = an(X), an(Z), np.interp(t, np.arange(len(W)), d); hell = COS(w) * (x @ auf) + SIN(w) * (z @ auf); m = w[hell.argmax()]; breit = (hell > offen).sum() / 144 * PI * (0.35 if i in (0, n - 1) else r.uniform(0.72, 1.05)); e = m + breit * np.array([-1, -0.62, 0.05 + r.normal() * 0.08, 0.60, 1])
            eck = COS(PI / 8) / COS((e + PI / 8) % (PI / 4) - PI / 8); dick = np.array([0, 0.75, 1, 0.8, 0]) * hoch * (0.3 if i in (0, n - 1) else r.uniform(0.7, 1.3)); s = dd * eck * np.array([0.92, 1.05, 1.06, 1.05, 0.92]) + dick; R.append(an(W) + (COS(e) * s)[:, None] * x + (SIN(e) * s)[:, None] * z)
        h.loft(R, "fell", "v", zu=False, strecken=(0.05, 0.95), kante=80, farbe=np.clip(MOOS[ton] * r.uniform(0.92, 1.08), 0, 1))

    def moosfuss(horn, hoch, wo, ton):  # vom Boden aus, bei Winkel wo am höchsten; der obere Rand steckt im Stein
        W, d, X, Z, L = horn; w = np.arange(18) * PI / 9; k = hoch * (0.35 + 0.65 * (0.5 + 0.5 * COS(w - np.radians(wo)))) * np.where(np.arange(18) % 2, r.uniform(0.8, 1.2, 18), r.uniform(0.35, 0.7, 18)); R = []
        for t, s in ((0.0, 1.20), (0.55, 1.15), (1.0, 0.93)): y = k * t; i = np.interp(y, W[:, 1], np.arange(len(W))); R.append(np.stack([np.interp(i, np.arange(len(W)), W[:, 0]) + COS(w) * np.interp(i, np.arange(len(W)), d) * s, y - 0.03, np.interp(i, np.arange(len(W)), W[:, 2]) + SIN(w) * np.interp(i, np.arange(len(W)), d) * s], 1))
        h.loft(R, "fell", "u", kante=80, strecken=(1, 0), farbe=MOOS[ton])

    def polster(x, z, breit, hoch, tief, ton=1): h.brocken((x, hoch * 0.30, z), (breit, hoch, tief), 7, feld="fell", farbe=MOOS[ton])  # Moospolster am Boden

    blaetter = []
    def blatt(p, hin, oben, g, ton):  # gefaltet, von beiden Seiten zu sehen
        a = eins(hin); s = eins(np.cross(a, oben)); n = np.cross(s, a); blaetter.append((ton, [p, p + a * 0.42 * g + s * 0.40 * g + n * 0.10 * g, p + a * g - n * 0.16 * g, p + a * 0.42 * g - s * 0.40 * g + n * 0.10 * g]))

    def ranke(punkte, stufen, dick, gross):  # Stängel mit Blättern links und rechts
        P = weich(punkte, stufen); grat(h, P, dick, dick * 0.5, "rinde", 4, (None, None)); h.stuecke[-1]["C"] = h.stuecke[-1]["C"] * v3(0.62, 0.66, 0.46); L = eins(np.gradient(P, axis=0))
        for i in range(1, len(P)):
            for s in (-1, 1):
                if r.random() < 0.18: continue
                aus = eins(np.cross(L[i], (0, 0, 1)) * s + v3(0, 0, r.normal() * 0.6 + 0.3)); blatt(P[i] + aus * dick + L[i] * r.uniform(-0.05, 0.05), aus + L[i] * r.uniform(0.3, 0.9), v3(r.normal() * 0.4, 0.5, 1), gross * r.uniform(0.75, 1.25) * (1.25 - 0.55 * i / len(P)), int(r.integers(3)))

    def kristallrest(fuss, spitze, dick, ganz):  # erloschen; ganz: so viel steht noch, darüber schräg abgeschlagen
        fuss, spitze = np.asarray(fuss, float) + mitte, np.asarray(spitze, float) + mitte; kx, ky, kw, kh, _ = FELDER["kristall"]; ex, ey, ew, eh, _ = FELDER["eisen"]; tot = v3(0.60, 0.94, 1.0); auf = lambda s: s.update(uv=(s["uv"] - [kx, ky]) / [kw, kh] * [ew * 0.5, eh] + [ex, ey])  # kristall() rechnet mit dem leuchtenden Feld, hier kommt stumpfes Eisenblau darauf
        if ganz >= 1: kristall(h, fuss, spitze, dick, bauch=0.72); s = h.stuecke[-1]; s["stoff"] = 0; s["C"] = s["C"] * tot; auf(s); return
        x, y, l = rahmen(spitze - fuss); w = np.arange(6) * PI / 3 + r.random(); lang = np.sqrt(((spitze - fuss) ** 2).sum()) * ganz; k = 1 + r.normal(0, 0.10, 6); schief = (COS(w - r.random() * 6.28) * 0.8 + r.normal(0, 0.22, 6)) * dick; R = np.array([fuss + l * t * lang + l * (schief * (t == 1))[:, None] + (COS(w) * dick * s * k)[:, None] * x + (SIN(w) * dick * s * k)[:, None] * y for t, s in ((0, 0.6), (1, 0.95))])
        u = kx + 4 + r.permutation(6) / 6 * (kw - 8); lo = np.stack([np.stack([u, np.full(6, ky + kh * v)], -1) for v in (0.95, 0.35)]); h.loft(R, "kristall", uv=(lo, lo + [(kw - 8) / 6 * 0.9, 0]), kante=12, farbe=tot); auf(h.stuecke[-1])
        F = np.array([(0, 1, 2), (0, 2, 3), (0, 3, 5), (3, 4, 5)]); P = R[1]; F = F if np.cross(P[1] - P[0], P[3] - P[0]) @ l > 0 else F[:, ::-1]; h.netz(P, F, np.array([(tx + tw * 0.62 + a, ty + th * 0.4 + b) for a, b in ((0, 0), (20, 0), (30, 16), (20, 30), (0, 30), (-8, 16))])[F], "haus", 5, v3(0.52, 0.66, 0.72))
    def am(horn, t, dreh, lang, dick, kipp, ganz): W, d, X, Z, L = horn; i = int(t * (len(W) - 1)); a = np.radians(dreh); raus = X[i] * COS(a) + Z[i] * SIN(a); b = W[i] + raus * d[i] * 0.72 - mitte; kristallrest(b, b + eins(raus + L[i] * kipp) * lang, dick, ganz)

    # Platte: dieselben acht Steine, verkantet und abgesackt
    for x0, x1, (h0, k0), (h1, k1) in ((-3.44, -1.76, (0.05, 5), (0.10, -7)), (-1.74, 0.02, (0.05, 1), (0.035, -1)), (0.04, 1.80, (0.04, -1), (0.055, 1)), (1.82, 3.44, (0.06, -4), (0.08, 5))):
        for z0, z1, hoch, kipp in ((-3.44, -2.24, h0, k0), (-2.20, -1.04, h1, k1)): a, b = np.radians(kipp), np.radians(kipp * 0.6); h.quader(((x0 + x1) / 2, hoch - 0.12, (z0 + z1) / 2), (x1 - x0 - 0.04, 0.24, z1 - z0 - 0.03), achsen=[(COS(a), SIN(a), 0), (-SIN(a), COS(a), 0), (0, SIN(b), COS(b))], feld="fels", fase=0.05, uneben=0.10, ohne="u", farbe=np.clip(v3(0.84, 0.83, 0.86) * (1 + r.normal() * 0.07), 0, 1))
    # Großes Horn: steht noch, ein Stein ist verrutscht
    ring = len(h.stuecke)
    steine(rechts, 0, 6); von = len(h.stuecke); steine(rechts, 6, 7); c = rechts[0][6]; stellen(h, von, -c); stellen(h, von, c + v3(0.05, 0.01, -0.07), um_y=9, um_x=4); steine(rechts, 7, 11); [zeichen(rechts, i, nr) for nr, i in enumerate((2, 4, 7))]; riss(rechts, 3, [(0.15, 0.30), (0.05, 0.16), (0.11, 0.02), (-0.04, -0.12), (0.02, -0.30)], -1); riss(rechts, 5, [(-0.12, 0.28), (-0.02, 0.10), (-0.10, -0.04), (0.03, -0.26)])
    moos(rechts, 4.6, 10.6, 0.07); moosfuss(rechts, 0.55, 60, 1)
    # Das andere: auf halber Höhe gebrochen, der Bruch fällt nach vorn ab
    von = len(h.stuecke); steine(links, 0, 6, oben=np.array([0.30, 0.12, 0.34, 0.10, -0.24, -0.10, -0.26, -0.02])); [zeichen(links, i, 3 + nr) for nr, i in enumerate((2, 4))]; riss(links, 5, [(0.10, 0.12), (0.00, 0.02), (0.07, -0.12), (-0.06, -0.24), (-0.03, -0.34)], -1); riss(links, 3, [(0.10, 0.30), (0.0, 0.12), (0.08, -0.06), (-0.05, -0.28)]); am(links, 0.36, -160, 0.88, 0.19, 1.6, 1); moosfuss(links, 0.75, -150, 1); fuss = links[0][0]; stellen(h, von, -fuss); stellen(h, von, fuss + v3(0.19, -0.04, 0), um_z=4.5, um_x=-2)
    # Das abgebrochene Stück: drei Steine mit dem dritten Zeichen, dahinter die Spitze. Es liegt so da, wie es gefallen ist
    a0 = len(h.stuecke)
    for a, b, unten, oben, nach, dreh in ((6, 9, np.array([0.0, 0.2, 0.1, -0.1, 0.1, 0.0, 0.2, 0.1]), np.array([0.1, -0.1, 0.05, 0.2, 0.0, -0.1, 0.1, 0.15]), (-2.05, 0.31, 1.55), (-46, -58, 30)), (8, 10, np.array([0.1, 0.0, 0.1, 0.0, 0.1, 0.05, 0.0, 0.1]), None, (2.72, 0.13, 2.72), (-8, -50, 200))):
        von = len(h.stuecke); steine(links, a, b, unten, oben); c = zug(links[0][(a + b) // 2], links[0][(a + b + 1) // 2], 0.5)
        if a == 6: zeichen(links, 7, 5); am(links, 0.80, 165, 0.62, 0.14, 0.6, 0.5); moos(links, 6.2, 7.5, 0.05, auf=eins(v3(-0.65, 0.70, 0.10)), offen=0.70)
        stellen(h, von, -c); stellen(h, von, nach, um_z=dreh[0], um_x=dreh[1], um_y=dreh[2])
    liegt = h.stuecke[a0:]; del h.stuecke[a0:]
    # Kristalle an denselben Stellen
    for t, dreh, lang, dick, kipp, ganz in ((0.24, -52, 0.66, 0.17, 2.6, 0.5), (0.50, -8, 0.92, 0.19, 1.3, 1), (0.70, -20, 0.80, 0.15, 0.6, 0.35), (0.42, -62, 0.66, 0.12, 1.0, 0.45)): am(rechts, t, dreh, lang, dick, kipp, ganz)
    for fuss, spitze, dick, ganz in (((1.62, 0.12, -0.62), (1.40, 1.36, -0.80), 0.22, 0.45), ((-1.70, 0.12, -0.60), (-1.44, 1.10, -0.84), 0.20, 1), ((-2.10, 0.12, -0.90), (-2.36, 0.92, -1.10), 0.15, 0.4), ((-1.80, 0.12, 0.72), (-1.60, 1.02, 0.92), 0.18, 0.5), ((1.80, 0.12, 0.72), (1.62, 1.20, 0.90), 0.20, 1)): kristallrest(fuss, spitze, dick, ganz)
    # Ranken hängen frei vom großen Horn
    W, d, X, Z, L = rechts
    for i, lang in ((7.2, 0.7), (7.8, 1.75), (8.25, 1.1), (9.6, 0.8)): p = v3(*[np.interp(i, np.arange(12), W[:, j]) for j in range(3)]) + v3(0, -np.interp(i, np.arange(12), d) * 0.6, -0.10); ranke([p, p + v3(0.05, -lang * 0.4, 0.04), p + v3(-0.05, -lang * 0.75, 0.0), p + v3(0.04, -lang, 0.03)], max(4, round(lang * 6)), 0.024, 0.20)
    for ton in range(3):
        P = np.array([p for t, p in blaetter if t == ton]).reshape(-1, 3); k = np.arange(0, len(P), 4)[:, None]; F = np.concatenate([k + [0, 1, 2], k + [0, 2, 3], k + [0, 2, 1], k + [0, 3, 2]]); T = np.array([(0.3, 0.9), (0.8, 0.5), (0.3, 0.1), (0.0, 0.5)]) * 44 + [tx + tw * 0.62, ty + th * 0.4]; h.netz(P, F, T[F % 4], "haus", 20, MOOS[ton] * v3(0.68, 0.70, 0.56))
    stellen(h, ring, -mitte); stellen(h, ring, mitte, um_y=180); h.stuecke += liegt
    # Moospolster, wo die Steine in den Boden gehen
    for x, z, b, hh, t, ton in ((-3.02, -1.42, 0.8, 0.26, 0.5, 1), (-2.0, -1.55, 0.7, 0.22, 0.5, 2), (2.9, -2.95, 0.9, 0.26, 0.5, 1), (-2.62, 1.36, 0.9, 0.26, 0.5, 1), (-1.35, 1.35, 0.7, 0.20, 0.4, 2), (3.0, 2.66, 0.6, 0.16, 0.45, 1)): polster(x, z, b, hh, t, ton)


HAEUSER = {"hut": (hut, 11), "storehouse": (storehouse, 23), "smithy": (smithy, 31), "study": (study, 41), "smelter": (smelter, 53), "bloomery": (bloomery, 61), "crystal_shrine": (crystal_shrine, 73), "rune_table": (rune_table, 83), "workbench": (workbench, 97), "barracks": (barracks, 103), "powder_mill": (powder_mill, 113),
    "watchtower": (watchtower, 127), "gate": (gate, 131), "stone_house": (stone_house, 137), "castle": (castle, 139), "market": (market, 149), "scriptorium": (scriptorium, 151), "cannon_tower": (cannon_tower, 157), "great_portal": (great_portal, 163), "camp": (camp, 167), "old_portal": (old_portal, 173)}


if __name__ == "__main__":
    namen = sys.argv[1:]; ordner = namen.pop(0) if namen and "/" in namen[0] else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/buildings/")
    for name in namen or HAEUSER:
        t = time.time(); bau, seed = HAEUSER[name]; h = Haus(seed); bau(h); h.schatten(); [h.feuerschein(*f) for f in h.feuer]; h.schreiben(os.path.join(ordner, name + ".glb"), h.dreh); a, b = h.masse(); print(f"{name}: {h.zahl()[0]} Dreiecke, {h.zahl()[1]} Flächen, x {a[0]:.2f}..{b[0]:.2f}, y {a[1]:.2f}..{b[1]:.2f}, z {a[2]:.2f}..{b[2]:.2f}, {time.time() - t:.1f} s")
