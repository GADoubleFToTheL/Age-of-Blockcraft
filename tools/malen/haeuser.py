"""Baut die Häuser des Dorfs: haeuser.py [ordner/] [namen …] (ohne Ordner: assets/buildings/). Bauteile: zimmerei.py, Bild: hausblatt.py, Regeln: STIL.md.
Vorn ist +z. Unter 1,9 Blöcken ragt nichts über die Grundfläche hinaus, darüber höchstens 0,35."""
import os, sys, time
from zimmerei import *

SIN, COS, PI = np.sin, np.cos, np.pi
ECKEN = ((-1, 1), (1, 1), (1, -1), (-1, -1))


# --- Bauteile, die mehrere Häuser brauchen ------------------------------------------------------------------------------

def stellen(h, von, nach=(0, 0, 0), um_y=0.0, um_x=0.0, um_z=0.0):
    """Alles ab Stück von drehen (Grad, erst z, dann x, dann y) und nach nach schieben: Ein Fass baut man stehend und legt es danach hin."""
    a, b, c = np.radians([um_x, um_y, um_z]); X = np.array([[1, 0, 0], [0, COS(a), -SIN(a)], [0, SIN(a), COS(a)]]); Y = np.array([[COS(b), 0, SIN(b)], [0, 1, 0], [-SIN(b), 0, COS(b)]]); Z = np.array([[COS(c), -SIN(c), 0], [SIN(c), COS(c), 0], [0, 0, 1]]); M = (Y @ X @ Z).T
    for s in h.stuecke[von:]: s["P"] = s["P"] @ M + np.asarray(nach, float); s["N"] = s["N"] @ M; s["ding"] = von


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


def flaeche(h, ecken, feld, teile=1, farbe=None, ton=None):
    """Ebenes Viereck im wahren Maß (unten links, unten rechts, oben rechts, oben links), zerlegt in teile x teile, damit Schatten in den Ecken Platz haben."""
    a, b, c, d = np.asarray(ecken, float); u = np.linspace(0, 1, teile + 1); G = np.array([[zug(zug(a, b, x), zug(d, c, x), y) for x in u] for y in u]); x0, y0, w, hh, px = FELDER[feld]; lb, lh = np.sqrt(((b - a) ** 2).sum()) * px, np.sqrt(((d - a) ** 2).sum()) * px; su, sv = min(1, w / lb), min(1, hh / lh); ox, oy = h.r.random() * (w - lb * su), h.r.random() * (hh - lh * sv)
    T = np.array([[(x0 + ox + x * lb * su, y0 + hh - oy - y * lh * sv) for x in u] for y in u]); k = np.arange((teile + 1) ** 2).reshape(teile + 1, -1); q = [k[:-1, :-1].ravel(), k[:-1, 1:].ravel(), k[1:, 1:].ravel(), k[1:, :-1].ravel()]; F = np.concatenate([np.stack([q[0], q[1], q[2]], 1), np.stack([q[0], q[2], q[3]], 1)]); h.netz(G.reshape(-1, 3), F, T.reshape(-1, 2)[F], "haus", 30, farbe, ton)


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


SONNE = [[(COS(a) * 0.52, SIN(a) * 0.52) for a in np.arange(12) * PI / 6]] + [[(COS(a + 0.25) * 0.66, SIN(a + 0.25) * 0.66), (COS(a) * 1.06, SIN(a) * 1.06), (COS(a - 0.25) * 0.66, SIN(a - 0.25) * 0.66)][::-1] for a in np.arange(8) * PI / 4 + PI / 8]
AMBOSS = [[(-0.90, 0.20), (0.40, 0.20), (0.40, 0.74), (-0.90, 0.74)], [(0.40, 0.20), (0.78, 0.38), (1.20, 0.68), (1.18, 0.74), (0.40, 0.74)],  # Bahn und Horn, darunter Taille und Fuß
    [(-0.30, -0.20), (0.30, -0.20), (0.40, 0.20), (-0.50, 0.20)], [(-0.70, -0.76), (0.70, -0.76), (0.70, -0.48), (0.30, -0.20), (-0.30, -0.20), (-0.70, -0.48)]]

_arm = lambda t, d: ((0.10 + 0.80 * t + d) * COS(-t * 4.4 * PI + 0.6), (0.10 + 0.80 * t + d) * SIN(-t * 4.4 * PI + 0.6)); SPIRALE = [[_arm(a, 0.10), _arm(a, -0.10), _arm(b, -0.10), _arm(b, 0.10)] for a, b in zip(np.linspace(0, 1, 20)[:-1] ** 0.7, np.linspace(0, 1, 20)[1:] ** 0.7)]
OCKER = (0.86, 0.45, 0.16)  # Malfarbe auf Stein


def aufnaeher(h, G, zeichen, u, v, r, seite=1, luft=0.02, farbe=(1.0, 0.95, 0.82)):
    """Zeichen aus hellem Stoff auf eine Tuchbahn G (m, n, 3) genäht. zeichen: Vielecke um (0, 0), Größe 1, y nach oben. u, v: Mitte in Anteilen, r: Größe in Blöcken."""
    G = np.asarray(G, float); m, n = G.shape[:2]; lb, lh = np.sqrt(((G[m // 2, -1] - G[m // 2, 0]) ** 2).sum()), np.sqrt((np.diff(G[:, n // 2], axis=0) ** 2).sum(-1)).sum(); x0, y0, fw, fh, px = FELDER["tuch"]
    def lage(a, b):
        x, y = np.clip(a, 0, 0.9999) * (n - 1), np.clip(b, 0, 0.9999) * (m - 1); i, j = int(y), int(x); f, g = x - j, y - i; p, q, s, t = G[i, j], G[i, j + 1], G[i + 1, j], G[i + 1, j + 1]; return (p * (1 - f) + q * f) * (1 - g) + (s * (1 - f) + t * f) * g + eins(np.cross(s - p + t - q, q - p + t - s)) * (luft if seite > 0 else -luft - 0.022)
    for teil in zeichen:
        c = np.array(teil); F = np.array([(0, i, i + 1) for i in range(1, len(c) - 1)])[:, ::seite]; T = np.stack([x0 + fw * 0.5 + c[:, 0] * r * px * 0.7, y0 + fh * 0.5 - c[:, 1] * r * px * 0.7], 1); h.netz([lage(u + x * r / lb, v - y * r / lh) for x, y in c], F, T[F], "haus", 80, farbe)


def saumband(h, G, breit=0.07, luft=0.018, farbe=(1.0, 0.95, 0.82)):
    """Heller Saum entlang der Unterkante der Tuchbahn G, von oben zu sehen."""
    G = np.asarray(G, float); a, b = G[-1], G[-2]; n = len(a); N = eins(np.cross(np.gradient(a, axis=0), b - a)); N *= np.sign(N[:, 1:2]); innen = a + (b - a) * breit / np.sqrt(((b - a) ** 2).sum(-1, keepdims=True)); P = np.concatenate([a - (b - a) * 0.02 - N * 0.03, a - (b - a) * 0.02 + N * luft, innen + N * luft]); k = np.arange(3 * n).reshape(3, n); x0, y0, w, hh, px = FELDER["tuch"]; T = np.stack([np.tile(x0 + np.linspace(0.05, 0.95, n) * w, 3), np.repeat([y0 + 66, y0 + 60, y0 + 40], n)], 1)
    F = np.concatenate([np.concatenate([np.stack([k[i, :-1], k[i, 1:], k[i + 1, 1:]], 1), np.stack([k[i, :-1], k[i + 1, 1:], k[i + 1, :-1]], 1)]) for i in (0, 1)]); q = P[F]; F = F if (np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]) @ OBEN).sum() > 0 else F[:, ::-1]; h.netz(P, F, T[F], "haus", 40, farbe)


# --- Vorräte ------------------------------------------------------------------------------------------------------------

def fass(h, nach, r=0.25, hoch=0.62, inhalt="bretter", boden=False, **lage):
    """Holzfass mit zwei Reifen. boden: Es liegt, man sieht auch die Unterseite."""
    von = len(h.stuecke); w = np.arange(8) * PI / 4; kreis = lambda q, y: np.stack([COS(w) * q, np.full(8, y), -SIN(w) * q], 1); h.gedreht((0, 0, 0), [(r * 0.82, 0), (r * 1.0, hoch * 0.33), (r * 1.0, hoch * 0.62), (r * 0.84, hoch), (r * 0.72, hoch), (r * 0.71, hoch - 0.05)], 8, "bretter", "v", kante=45, strecken=(0, 1), spiegeln=True, dreh=0)
    if inhalt == "bretter": h.deckel(kreis(r * 0.73, hoch - 0.045), "bretter", zeigt=OBEN, farbe=v3(0.85, 0.85, 0.85))
    else: h.deckel(kreis(r * 0.73, hoch - 0.02), inhalt, mitte=(0, hoch + 0.15, 0), zeigt=OBEN)
    if boden: h.deckel(kreis(r * 0.82, 0), "bretter", zeigt=-OBEN, farbe=v3(0.85, 0.85, 0.85))
    for y, q in ((hoch * 0.18, 0.93), (hoch * 0.82, 0.945)): h.gedreht((0, y, 0), [(r * q - 0.012, -0.045), (r * q + 0.030, 0.0), (r * q - 0.012, 0.045)], 8, "eisen", "v", kante=30, strecken=(0.1, 0.9), ton=0.03, farbe=v3(0.70, 0.62, 0.60), dreh=0)
    stellen(h, von, nach, **lage)


def sack(h, nach, r=0.24, hoch=0.52, offen=None, quetsch=(1, 0.85), **lage):
    """Leinensack: zugebunden oder offen mit Inhalt."""
    von = len(h.stuecke); z = h.r; w = np.arange(8) * PI / 4
    if offen: h.gedreht((0, 0, 0), [(r * 0.80, 0), (r * 1.03, hoch * 0.25), (r * 0.92, hoch * 0.82), (r * 1.02, hoch * 0.94), (r * 0.94, hoch * 1.04), (r * 0.78, hoch * 0.92)], 8, "leinen", kante=70, uneben=0.05, quetsch=quetsch, strecken=(1, 0), dreh=0); h.deckel(np.stack([COS(w) * r * 0.86 * quetsch[0], np.full(8, hoch * 0.93), -SIN(w) * r * 0.86 * quetsch[1]], 1), offen, mitte=(0, hoch * 1.26, 0), zeigt=OBEN)
    else:
        n = (z.normal() * 0.06, z.normal() * 0.06); h.gedreht((0, 0, 0), [(r * 0.80, 0), (r * 1.04, hoch * 0.22), (r * 0.96, hoch * 0.56), (r * 0.60, hoch * 0.84), (r * 0.27, hoch * 0.94), (r * 0.46, hoch * 1.16)], 8, "leinen", kante=70, uneben=0.06, quetsch=quetsch, neigen=n, strecken=(1, 0), kappen=(None, "leinen"))
        h.gedreht((n[0] * hoch * 0.94, hoch * 0.94, n[1] * hoch * 0.94), [(r * 0.30, -0.028), (r * 0.30 + 0.03, 0), (r * 0.30, 0.028)], 7, "seil", "v", kante=80, strecken=(0, 1), quetsch=quetsch)
    stellen(h, von, nach, **lage)


def korb(h, nach, r=0.24, hoch=0.34, inhalt="frucht", **lage):
    """Geflochtener Korb mit Inhalt."""
    von = len(h.stuecke); w = np.arange(9) * 2 * PI / 9; h.gedreht((0, 0, 0), [(r * 0.76, 0), (r * 0.98, hoch * 0.86), (r * 1.10, hoch * 0.93), (r * 1.07, hoch * 1.05), (r * 0.90, hoch * 0.98)], 9, "korb", kante=60, uneben=0.02, strecken=(1, 0), dreh=0); h.deckel(np.stack([COS(w) * r * 0.94, np.full(9, hoch * 0.96), -SIN(w) * r * 0.94], 1), inhalt, mitte=(0, hoch * 1.36, 0), zeigt=OBEN); stellen(h, von, nach, **lage)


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
    for vor, quer, tief, halb in ((v3(0, 0, 1), v3(1, 0, 0), hz, hx), (v3(1, 0, 0), v3(0, 0, -1), hx, hz), (v3(0, 0, -1), v3(-1, 0, 0), hz, hx), (v3(-1, 0, 0), v3(0, 0, 1), hx, hz)): schindeln(h, [vor * a + OBEN * b for a, b in zip(tief, y)], quer, lambda t, halb=halb: np.interp(t, st, halb), "schindel", 5, 0.44, 0.065)
    for sx, sz in ECKEN: P = np.array([(sx * hx[i], y[i] + 0.05, sz * hz[i]) for i in (0, 1, 2, 4)]); P[0] += v3(-sx * 0.03, 0.09, -sz * 0.03); grat(h, P, 0.085, 0.06, ecken=5)
    h.balken((-0.70, 3.54, 0), (0.70, 3.54, 0), 0.17, 0.15, 0.0, 2)
    bahn = lambda t, luft: v3(0, np.interp(t, st, y), np.interp(t, st, hz)) + eins(v3(0, np.interp(t + 0.02, st, hz) * -1 + np.interp(t - 0.02, st, hz), np.interp(t + 0.02, st, y) - np.interp(t - 0.02, st, y))) * luft
    for s in (1, -1):  # Tuchbahn mit dem Zeichen, vorn und hinten über den First gelegt
        P = [v3(0, 3.655, 0)] + [bahn(t, 0.15) for t in (0.95, 0.80, 0.64, 0.48, 0.32)]; G = dachtuch(h, [q * [1, 1, s] for q in P], 0.92, quer=(s, 0, 0)); aufnaeher(h, G, SONNE, 0.5, 0.60, 0.33, luft=0.04); saumband(h, G)
    # Mast und Banner
    h.stamm((0, 3.4, 0), (0.02, 4.56, 0), 0.058, 0.044, 0.01, 1, 6, "stange", (None, None)); h.gedreht((0.02, 4.54, 0), [(0.03, 0), (0.08, 0.03), (0.08, 0.08), (0.0, 0.20)], 6, "bronze", kante=30); w = np.radians(24); laengs, quer = v3(COS(w), 0, SIN(w)), v3(-SIN(w), 0, COS(w)); G = []
    for v in np.linspace(0, 1, 3): L = 1.50 * (0.76 + 0.24 * abs(2 * v - 1)); a = np.linspace(0, 1, 9)[:, None]; G.append(v3(0.03, 4.50 - 0.92 * v, 0) + laengs * (a * L) + quer * (0.12 * a * SIN(a * 6.0 + v * 0.6)) - OBEN * (0.12 * a ** 1.6))
    h.tuch(G, "banner", 0.02); aufnaeher(h, G, SONNE, 0.40, 0.5, 0.30, 1, 0.024); aufnaeher(h, G, SONNE, 0.40, 0.5, 0.30, -1, 0.024)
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


def giebel(h, x0, x1, unten, dach, z, k, breit=(0.22, 0.38)):
    """Giebelwand aus stehenden Brettern, oben genau unter der Schräge dach(x) geschnitten. k: 1 = Schauseite nach +z, -1 = nach -z."""
    a = x0; i = 0
    while a < x1 - 0.05:
        b = min(a + h.r.uniform(*breit), x1); p = [(a - 0.01, b + 0.01)] if a >= 0 or b <= 0 else [(a - 0.01, 0.0), (0.0, b + 0.01)]; fx, fy, fw, fh, px = FELDER["brett%d" % h.r.integers(5)]; start = h.r.uniform(0, 400); w = h.r.normal(0, h.ton); farbe = np.clip(0.93 + w, 0.7, 1) * v3(1, 0.98, 0.95)
        for l, r in p:
            for s in (k, -k):  # Vorder- und Rückseite
                zz = z + k * 0.014 * (i % 2) + (0 if s == k else -k * 0.045); P = np.array([(l, unten, zz), (r, unten, zz), (r, dach(r), zz), (l, dach(l), zz)]); v = lambda q: fy + 3 + (q - a + 0.01) / (b - a + 0.02) * (fh - 6); T = np.array([(fx + start + (q[1] - unten) * px, v(q[0])) for q in P]); F = np.array([(0, 1, 2), (0, 2, 3)]) if s > 0 else np.array([(0, 2, 1), (0, 3, 2)]); h.netz(P, F, T[F], "haus", 30, farbe)
        a = b; i += 1


def fachwerk(h, a, b, unten, oben, aus, staender=(0, 1), streben=(), dick=0.13):
    """Fachwerkwand von a nach b (x, z): Schwelle, Rähm, Ständer bei den Anteilen staender, Streben = [(von, bis)], dazwischen heller Putz. aus: Richtung nach außen (x, z)."""
    a, b = v3(a[0], 0, a[1]), v3(b[0], 0, b[1]); n = v3(aus[0], 0, aus[1]); t = 0.05; q = eins(b - a)
    for s in (1, -1): p = [a + n * t * s, b + n * t * s]; p = p if (np.cross(b - a, OBEN) @ n) * s > 0 else p[::-1]; flaeche(h, [p[0] + OBEN * unten, p[1] + OBEN * unten, p[1] + OBEN * oben, p[0] + OBEN * oben], "putz", 2, ton=0.02)
    for y in (unten + dick / 2, oben - dick / 2): h.balken(a - q * 0.05 + OBEN * y, b + q * 0.05 + OBEN * y, 0.17, dick, 0.012, 1)
    for s in staender: p = zug(a, b, s); h.balken(p + OBEN * (unten + dick * 0.6), p + OBEN * (oben - dick * 0.6), 0.16, 0.13, 0.012, 1, enden=(None, None), oben=q)
    for s, z in streben: h.balken(zug(a, b, s) + OBEN * (unten + dick * 0.8), zug(a, b, z) + OBEN * (oben - dick * 0.8), 0.145, 0.11, 0.015, 1, enden=(None, None), oben=n)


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
    for k in range(1, 10): a = np.radians(36 * k); o = dach(a, 0.985); h.stamm((o[0] * 0.985, 0, o[2] * 0.985), (o[0] * 0.97, o[1] - 0.02, o[2] * 0.97), 0.062 * r.uniform(0.9, 1.15), 0.05, 0.02, 1, 6, enden=(None, None))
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
    for s in (-1, 1): P = weich([(0, 0.02, 0), (0.24, 0.02, 0), (0.44, 0.20, 0.03), (0.42, 0.50, 0.05), (0.30, 0.66, 0.06)], 7) * [s, 1, 1]; P = np.stack([P[:, 0] * COS(g) + P[:, 2] * SIN(g), P[:, 1], P[:, 2] * COS(g) - P[:, 0] * SIN(g)], 1) + spitze + v3(0, 0.05, 0.05); h.gruppe = "haus"; von = len(h.stuecke); grat(h, P, 0.088, 0.012, "putz", 6, (None, None)); stellen(h, von)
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


HAEUSER = {"hut": (hut, 11), "storehouse": (storehouse, 23), "smithy": (smithy, 31), "study": (study, 41)}


if __name__ == "__main__":
    namen = sys.argv[1:]; ordner = namen.pop(0) if namen and "/" in namen[0] else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/buildings/")
    for name in namen or HAEUSER:
        t = time.time(); bau, seed = HAEUSER[name]; h = Haus(seed); bau(h); h.schatten(); [h.feuerschein(*f) for f in h.feuer]; h.schreiben(os.path.join(ordner, name + ".glb")); a, b = h.masse(); print(f"{name}: {h.zahl()[0]} Dreiecke, {h.zahl()[1]} Flächen, x {a[0]:.2f}..{b[0]:.2f}, y {a[1]:.2f}..{b[1]:.2f}, z {a[2]:.2f}..{b[2]:.2f}, {time.time() - t:.1f} s")
