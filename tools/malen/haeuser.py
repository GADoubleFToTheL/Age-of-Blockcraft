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
    for s in h.stuecke[von:]: s["P"] = s["P"] @ M + np.asarray(nach, float); s["N"] = s["N"] @ M


def rund(w, r, eckig=2.0):
    """Punkt auf einem rundlichen Grundriss: w = 0 zeigt nach vorn (+z), w = 90 Grad nach rechts (+x). eckig 2 = Kreis, 3 = fast quadratisch."""
    s, c = SIN(w), COS(w); k = (np.abs(s) ** eckig + np.abs(c) ** eckig) ** (-1 / eckig); return r * s * k, r * c * k


def strohlage(h, profil, eckig=2.0, von=0.0, bis=2 * PI, teile=20, zotteln=0.07, mitte=(0, 0), tief=0.30, dick=0.10):
    """Eine Lage Stroh auf rundem Grundriss: profil = [(Radius, Höhe), …] von oben (steckt unter der nächsten Lage) nach unten. Der Saum hängt in Zotteln."""
    zu = bis - von > 6.28; n = teile * 2 + (not zu); w = von + (bis - von) * np.arange(n) / (teile * 2); r = h.r; ph = r.random(4) * 6.28; R = []; auf = np.arange(n) % 2
    welle = 0.6 * SIN(3 * w + ph[0]) + 0.4 * SIN(5 * w + ph[1]); beule = 0.6 * SIN(4 * w + ph[2]) + 0.4 * SIN(7 * w + ph[3]); m = np.array([mitte[0], 0, mitte[1]])
    for i, (q, y) in enumerate(profil):
        t = i / (len(profil) - 1); a = q + beule * 0.025 * t; b = y + welle * 0.030 * t
        if i == len(profil) - 1: zahn = auf * r.uniform(0.5, 1.5, n) * zotteln; b = b - zahn + r.normal(0, 0.012, n); a = a + zahn * 0.35
        if i == len(profil) - 2: a = a + np.where(auf, 0.012, -0.012)
        x, z = rund(w, a, eckig); R.append(np.stack([x, b, z], 1) + m)
    h.loft(R, "stroh", "u", zu=zu, strecken=(0, 1), kante=75, um=True, ton=0.02)
    innen = m + (R[-1] - m) * [1 - tief, 1, 1 - tief]; innen[:, 1] = R[-1][:, 1].mean() + dick; h.loft([R[-1], innen], "strohkante", "u", zu=zu, strecken=(0, 1), kante=75, um=True, ton=0.02)


def zackenkragen(h, profil, eckig, zacken=11, mitte=(0, 0)):
    """Stoffkragen in Volksfarbe, der unter einer Dachlage hervorschaut und in Zacken endet. profil: [(Radius, Höhe), …] oben, Ansatz der Zacken, Spitze."""
    n = zacken * 2; w = np.arange(n) * 2 * PI / n + h.r.random(); lang = np.arange(n) % 2 * h.r.uniform(0.8, 1.15, n); R = []; (q1, y1), (q2, y2) = profil[-2:]
    for i, (q, y) in enumerate(profil):
        a, b = (np.full(n, q), np.full(n, y)) if i < len(profil) - 1 else (q1 + (q2 - q1) * lang + (lang < 0.1) * 0.004, y1 + (y2 - y1) * lang - (lang < 0.1) * 0.01); x, z = rund(w, a, eckig); R.append(np.stack([x + mitte[0], b, z + mitte[1]], 1))
    x0, y0, fw, fh, px = FELDER["tuch"]; lang = np.append(np.arange(n) % 2, 0); uv = np.zeros((len(profil), n + 1, 2)); uv[..., 0] = np.linspace(0.02, 0.98, n + 1) * fw + x0; uv[..., 1] = (y0 + fh * np.linspace(0.05, 0.62, len(profil)))[:, None]; uv[-1, :, 1] = np.where(lang > 0, y0 + fh * 0.95, uv[-2, 0, 1] + 3)
    h.loft(R, "tuch", uv=uv, stoff="cloth", kante=60, um=True, farbe=v3(1, 1, 1)); h.loft([R[-1], R[-1] * [0.985, 1, 0.985] - [0, 0.05, 0]], "tuch", uv=np.stack([uv[-1], uv[-1] - [0, 6]]), stoff="cloth", kante=60, um=True, farbe=v3(0.7, 0.7, 0.7))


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
            a, b_, c, e = ort(max(s0, -u) + 0.006, tu + g), ort(min(s1, u) - 0.006, tu - g), ort(np.clip(s1, -o, o) - 0.006, t1), ort(np.clip(s0, -o, o) + 0.006, t1); P = [a + nn * (hub + kipp), b_ + nn * (hub - kipp), c + nn * 0.012, e + nn * 0.012, a, b_, c, e]
            x0, y0, w, hh, px = FELDER[zellen[int(r.integers(len(zellen)))]]; k = max(4, dick * px); x1, y1 = x0 + w - 1, y0 + hh; T = [(x0 + 1, y1 - k), (x1, y1 - k), (x1, y0), (x0 + 1, y0), (x0 + 1, y1), (x1, y1)]; rs = [(x1, y1 - 4), (x1, y0 + 4), (x1 - 4, y0 + 4), (x1 - 4, y1 - 4)]; ls = [(x0 + 1, y0 + 4), (x0 + 1, y1 - 4), (x0 + 5, y1 - 4), (x0 + 5, y0 + 4)]
            h.netz(P, [(0, 1, 2), (0, 2, 3), (4, 5, 1), (4, 1, 0), (5, 6, 2), (5, 2, 1), (7, 4, 0), (7, 0, 3)], [(T[0], T[1], T[2]), (T[0], T[2], T[3]), (T[4], T[5], T[1]), (T[4], T[1], T[0]), (rs[0], rs[1], rs[2]), (rs[0], rs[2], rs[3]), (ls[0], ls[1], ls[2]), (ls[0], ls[2], ls[3])], "haus", 20)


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


def ecksteine(h, unten, oben, von, bis, ecken=(0, 1, 2, 3), hoch=(0.20, 0.32), lang=(0.34, 0.50), kurz=(0.20, 0.28), vor=0.035, fase=0.03):
    """Große Steine an den Ecken einer Mauer, abwechselnd nach links und rechts gelegt: Sie brechen den Umriss."""
    r = h.r
    for e in ecken:
        y = von + r.random() * 0.05; seite = r.random() < 0.5
        while y < bis - 0.08:
            hy = min(r.uniform(*hoch), bis - y); t = (y + hy / 2 - unten[4]) / (oben[4] - unten[4]); a = [zug(unten[i], oben[i], t) for i in range(4)]; ex, ez = [(a[0], a[3]), (a[2], a[3]), (a[2], a[1]), (a[0], a[1])][e]; sx, sz = [(1, -1), (-1, -1), (-1, 1), (1, 1)][e]; b, d = (r.uniform(*lang), r.uniform(*kurz)) if seite else (r.uniform(*kurz), r.uniform(*lang)); v = vor * r.uniform(0.6, 1.5)
            w = np.radians(r.normal() * 2.5); q = v3(COS(w), 0, SIN(w)); h.quader((ex + sx * (b / 2 - v), y + hy / 2, ez + sz * (d / 2 - v)), (b, hy - 0.012, d), np.array([q, OBEN, np.cross(q, OBEN)]), fase=fase, uneben=0.08, ohne=("rh", "lh", "lv", "rv")[e]); y += hy; seite = not seite


def grat(h, punkte, r0=0.09, r1=0.06, feld="rinde", ecken=6, enden=("hirn1", None)):
    """Rundholz entlang einer Kurve (Grat, First, gebogener Ast)."""
    p = np.asarray(punkte, float); t = eins(np.gradient(p, axis=0)); w = np.arange(ecken) * 2 * PI / ecken + h.r.random(); k = 1 + h.r.normal(0, 0.06, ecken); R = []
    for i in range(len(p)): q, o, _ = rahmen(t[i]); s = (r0 + (r1 - r0) * i / (len(p) - 1)) * k; R.append(p[i] + (COS(w) * s)[:, None] * q + (SIN(w) * s)[:, None] * o)
    h.loft(R, feld, "v", kappen=enden, spiegeln=True, kante=70)


def aufnaeher(h, G, u, v, r, seite=1, zacken=8, stumpf=0.46, luft=0.014):
    """Zeichen des Dorfs aus hellem Stoff, auf eine Tuchbahn G (m, n, 3) genäht: eine Sonne. u, v: Mitte in Anteilen, r: Halbmesser in Blöcken."""
    G = np.asarray(G, float); m, n = G.shape[:2]; lb, lh = np.sqrt(((G[m // 2, -1] - G[m // 2, 0]) ** 2).sum()), np.sqrt(((G[-1, n // 2] - G[0, n // 2]) ** 2).sum())
    def lage(a, b):
        x, y = np.clip(a, 0, 0.9999) * (n - 1), np.clip(b, 0, 0.9999) * (m - 1); i, j = int(y), int(x); f, g = x - j, y - i; p, q, s, t = G[i, j], G[i, j + 1], G[i + 1, j], G[i + 1, j + 1]; nn = eins(np.cross(s - p + t - q, q - p + t - s)); return (p * (1 - f) + q * f) * (1 - g) + (s * (1 - f) + t * f) * g + nn * (luft if seite > 0 else -luft - 0.022)
    w = np.arange(zacken * 2) * PI / zacken + PI / 2 + 0.04; k = np.where(np.arange(zacken * 2) % 2, stumpf * 1.12, 1.0) * r; a = [(u + COS(x) * q / lb, v - SIN(x) * q / lh) for x, q in zip(w, k)]; P = np.array([lage(*p) for p in a] + [lage(u, v)]); x0, y0, fw, fh, px = FELDER["tuch"]; T = np.array([(x0 + fw * 0.5 + COS(x) * q * px * 0.8, y0 + fh * 0.5 - SIN(x) * q * px * 0.8) for x, q in zip(w, k)] + [(x0 + fw * 0.5, y0 + fh * 0.5)])
    z = zacken * 2; F = [(i, (i + 1) % z, z) for i in range(z)]; F = np.array(F)[:, ::(1 if seite > 0 else -1)]; h.netz(P, F, T[F], "haus", 60, v3(1.0, 0.94, 0.78))


# --- Vorräte ------------------------------------------------------------------------------------------------------------

def fass(h, nach, r=0.25, hoch=0.62, inhalt="bretter", **lage):
    """Holzfass mit zwei Reifen aus Weidenholz."""
    von = len(h.stuecke); h.gedreht((0, 0, 0), [(r * 0.82, 0), (r * 0.98, hoch * 0.28), (r * 1.02, hoch * 0.55), (r * 0.84, hoch), (r * 0.74, hoch), (r * 0.73, hoch - 0.05)], 10, "bretter", "v", (None, None), kante=40, strecken=(0, 1), spiegeln=True); w = np.arange(10) * PI / 5; h.deckel(np.stack([COS(w) * r * 0.74, np.full(10, hoch - 0.05 + (0.0 if inhalt == "bretter" else 0.03)), -SIN(w) * r * 0.74], 1), inhalt)
    for y, q in ((hoch * 0.20, 0.955), (hoch * 0.80, 0.94)): h.gedreht((0, y, 0), [(r * q, -0.035), (r * q + 0.022, -0.03), (r * q + 0.022, 0.03), (r * q - 0.01, 0.035)], 10, "eisen", "v", kante=30, strecken=(0.1, 0.9), ton=0.03, farbe=v3(0.62, 0.56, 0.55))
    stellen(h, von, nach, **lage)


def sack(h, nach, r=0.24, hoch=0.52, offen=None, quetsch=(1, 0.85), **lage):
    """Leinensack: zugebunden oder offen mit Inhalt."""
    von = len(h.stuecke); z = h.r
    if offen:
        h.gedreht((0, 0, 0), [(r * 0.80, 0), (r * 1.02, hoch * 0.22), (r * 0.98, hoch * 0.6), (r * 0.86, hoch * 0.88), (r * 0.98, hoch), (r * 0.86, hoch * 1.03), (r * 0.76, hoch * 0.93)], 9, "leinen", kante=70, uneben=0.05, quetsch=quetsch, strecken=(1, 0)); w = np.arange(9) * 2 * PI / 9; h.deckel(np.stack([COS(w) * r * 0.82 * quetsch[0], np.full(9, hoch * 0.93), -SIN(w) * r * 0.82 * quetsch[1]], 1), offen, mitte=(0, hoch * 1.08, 0))
    else:
        h.gedreht((0, 0, 0), [(r * 0.80, 0), (r * 1.03, hoch * 0.20), (r * 1.0, hoch * 0.50), (r * 0.66, hoch * 0.80), (r * 0.26, hoch * 0.92), (r * 0.44, hoch * 1.12)], 9, "leinen", kante=70, uneben=0.06, quetsch=quetsch, neigen=(z.normal() * 0.06, z.normal() * 0.06), strecken=(1, 0), kappen=(None, "leinen")); w = np.arange(6) * PI / 3; h.seil(np.stack([COS(w) * r * 0.30, np.full(6, hoch * 0.92), SIN(w) * r * 0.27], 1), 0.024, 4, True)
    stellen(h, von, nach, **lage)


def korb(h, nach, r=0.24, hoch=0.34, inhalt="frucht", **lage):
    """Geflochtener Korb mit Inhalt."""
    von = len(h.stuecke); h.gedreht((0, 0, 0), [(r * 0.74, 0), (r * 0.98, hoch * 0.85), (r * 1.10, hoch * 0.92), (r * 1.08, hoch * 1.04), (r * 0.90, hoch * 0.98)], 10, "korb", kante=60, uneben=0.02, strecken=(1, 0)); w = np.arange(10) * PI / 5; h.deckel(np.stack([COS(w) * r * 0.93, np.full(10, hoch * 0.95), -SIN(w) * r * 0.93], 1), inhalt, mitte=(0, hoch * 1.32, 0)); stellen(h, von, nach, **lage)


def kiste(h, nach, masse=(0.5, 0.4, 0.42), **lage):
    von = len(h.stuecke); h.quader((0, masse[1] / 2, 0), masse, feld="kiste", fase=0.018, uneben=0.03, ohne="u", passen=True); stellen(h, von, nach, **lage)


# --- Die Häuser ---------------------------------------------------------------------------------------------------------

def hut(h):
    """Runde Wohnhütte: Strohdach in drei Lagen, tief heruntergezogen, oben gekreuzte Stangen. Eingang zwischen zwei schrägen Stämmen mit Vorhang."""
    r = h.r; w = np.arange(18) * 2 * PI / 18; ring = lambda q, y, e: np.stack([rund(w, q, e)[0], np.full(18, y), rund(w, q, e)[1]], 1)
    h.loft([ring(1.22, 0, 2.6), ring(1.18, 0.5, 2.5), ring(1.16, 1.05, 2.5)], "lehm", "u", um=False, ton=0.02); h.loft([ring(1.16, 1.05, 2.5), ring(0.84, 1.95, 2.2), ring(0.30, 2.8, 2)], "strohkante", "u", um=False, strecken=(0, 1), farbe=v3(0.6, 0.6, 0.6))
    for a in np.radians([40, 68, 97, 128, 158, 187, 215, 243, 272, 300, 325]): x, z = rund(a, 1.22, 2.6); h.stamm((x, 0, z), (x * 0.97, 1.0, z * 0.97), 0.065 * r.uniform(0.85, 1.2), stufen=1, ecken=6, krumm=0.02, enden=(None, None))
    a = np.radians(34)
    while a < np.radians(328): b = r.uniform(0.34, 0.54); x, z = rund(a + b / 2.7, 1.31, 2.6); h.brocken((x, 0.09, z), (b * 1.05, r.uniform(0.24, 0.36), 0.32), dreh=a + b / 2.7 + 0.4, ecken=6); a += b / 1.30
    o = np.radians(24); strohlage(h, [(1.02, 1.66), (1.17, 1.38), (1.30, 1.06), (1.46, 0.72)], 2.7, o, 2 * PI - o, 19)
    strohlage(h, [(0.62, 2.42), (0.82, 2.12), (0.98, 1.84), (1.24, 1.48)], 2.4, teile=16, mitte=(0.01, -0.02))
    strohlage(h, [(0.13, 3.02), (0.30, 2.80), (0.50, 2.52), (0.86, 2.14)], 2.15, teile=12, mitte=(-0.02, 0.0), zotteln=0.08)
    zackenkragen(h, [(0.78, 2.26), (1.00, 2.03), (1.20, 1.76)], 2.3, 11, (0, -0.01))
    h.gedreht((-0.02, 2.90, 0), [(0.18, 0), (0.21, 0.16), (0.25, 0.24), (0.16, 0.20)], 9, "strohkante", kappen=(None, "kohle"), uneben=0.05)
    for a, l in ((0.3, 0.62), (1.55, 0.50), (2.75, 0.70), (4.1, 0.46), (5.25, 0.60)): c, s = COS(a), SIN(a); h.stamm((0.20 * c - 0.02, 2.62, 0.20 * s), (-0.6 * l * c - 0.02, 2.95 + l * 0.78, -0.6 * l * s), 0.040, 0.030, 0.02, 2, 5, "stange", (None, "hirn3"))
    for y, q in ((3.03, 0.135), (3.085, 0.12)): t = np.arange(8) * PI / 4; h.seil(np.stack([q * COS(t) - 0.02, y + 0.02 * SIN(t + y * 9), q * SIN(t)], 1), 0.034, 4, True)
    for s in (-1, 1): h.stamm((s * 0.74, 0, 1.38), (-s * 0.13, 2.14, 1.20 + 0.05 * s), 0.105, 0.075, 0.03, 3, 7, "rinde", (None, "hirn1"))  # Eingang
    for s in (-1, 1):  # Strohhaube über dem Eingang
        weg = [zug((s * 0.02, 1.98, 0), (s * 0.80, 0.34, 0), t) + v3(s * 0.05 * SIN(PI * t), 0.03 * SIN(PI * t), 0) for t in (0, 0.33, 0.66, 1)]; G = np.array([[p + v3(0, 0, z_) for z_ in ((0.62, 1.03, 1.40) if s > 0 else (1.40, 1.03, 0.62))] for p in weg]); h.tuch(G, "stroh", 0.15, "haus", (0.2, 0.4, 0, 1) if s > 0 else (0.6, 0.8, 0, 1), farbe=v3(0.97, 0.97, 0.97))
    h.stamm((-0.50, 1.44, 1.33), (0.50, 1.46, 1.33), 0.035, 0.035, 0.0, 1, 5, "stange", ("hirn3", "hirn3")); t = np.linspace(0, 1, 13); G = []
    for v in np.linspace(0, 1, 4): q = np.linspace(-1, 1, 13) * zug(0.215, 0.60, v); G.append(np.stack([q, 1.50 - 1.43 * v - 0.03 * np.abs(SIN(t * PI * 3)) * (v == 1), 1.30 + 0.045 * COS(t * PI * 6 + 0.4 * v) * (0.35 + v)], 1))
    h.tuch(G, "tuch", 0.03)


def storehouse(h):
    """Lager, das Herz des Dorfs: offene Pfostenhalle voller Vorräte, hohes Walmdach aus Schindeln, Mast mit dem größten Banner."""
    r = h.r
    for s in range(4):  # Sockel aus großen Steinen
        x = -1.46
        while x < 1.40:
            b = min(r.uniform(0.62, 0.95), 1.47 - x); b = 1.47 - x if 1.47 - x - b < 0.35 else b; m = x + b / 2; t = 0.36; g = (b - 0.015, r.uniform(0.18, 0.24), t) if s % 2 == 0 else (t, r.uniform(0.18, 0.24), b - 0.015); k = [(m, 1.47 - t / 2), (1.47 - t / 2, -m), (-m, -1.47 + t / 2), (-1.47 + t / 2, m)][s]
            h.quader((k[0] * (0.88 if s % 2 and abs(k[1]) > 2 else 1), g[1] / 2, k[1]), g, fase=0.04, uneben=0.10, ohne="u" + "hlvr"[s]); x += b
    flaeche(h, [(-1.3, 0.17, 1.3), (1.3, 0.17, 1.3), (1.3, 0.17, -1.3), (-1.3, 0.17, -1.3)], "lehm", 3)
    mauer(h, (-0.74, -0.74, 0.74, 0.74, 0.1), (-0.74, -0.74, 0.74, 0.74, 2.05), 2, "bretter", 0.0)  # Kammer in der Mitte: Dahinter sieht man nicht durch
    p = 1.24
    for sx, sz in ECKEN: h.balken((sx * p, 0.14, sz * p), (sx * (p - 0.03), 1.80, sz * (p - 0.03)), 0.25, 0.25, 0.03, 2, ende=0.92, enden=(None, None), dreh=r.normal() * 4)
    for s in (-1, 1): h.balken((-1.49, 1.76, s * 1.21), (1.49, 1.78, s * 1.21), 0.20, 0.22, 0.02, 3); h.balken((s * 1.21, 1.93, -1.58), (s * 1.21, 1.94, 1.58), 0.20, 0.20, 0.02, 3)
    for sx, sz in ECKEN: h.balken((sx * 1.20, 1.18, sz * 1.21), (sx * 0.72, 1.70, sz * 1.21), 0.11, 0.14, 0.02, 1, enden=(None, None)); h.balken((sx * 1.21, 1.24, sz * 1.18), (sx * 1.21, 1.84, sz * 0.66), 0.11, 0.14, 0.02, 1, enden=(None, None))
    # Dach: an der Traufe flach, oben steil
    y = [1.98, 2.17, 2.48, 2.90, 3.36]; hz = [1.80, 1.42, 1.03, 0.62, 0.10]; hx = [1.80, 1.47, 1.16, 0.85, 0.44]; ring = lambda i, d=0.0, t=0.0: np.array([(sx * (hx[i] - d), y[i] - t, sz * (hz[i] - d)) for sx, sz in ECKEN])
    h.loft([ring(i) for i in range(5)], "bretter", "v", kappen=(None, "brett0"), um=False, farbe=v3(0.6, 0.6, 0.6)); h.loft([ring(0), ring(0, 0.03, 0.07), ring(1, 0.12, 0.05)], "bretter", "v", um=True, farbe=v3(0.75, 0.75, 0.75))
    st = np.concatenate([[0], np.cumsum(np.hypot(np.diff(hz), np.diff(y)))]); st /= st[-1]
    for s, (vor, quer, tief, halb) in enumerate(((v3(0, 0, 1), v3(1, 0, 0), hz, hx), (v3(1, 0, 0), v3(0, 0, -1), hx, hz), (v3(0, 0, -1), v3(-1, 0, 0), hz, hx), (v3(-1, 0, 0), v3(0, 0, 1), hx, hz))): schindeln(h, [vor * a + OBEN * b for a, b in zip(tief, y)], quer, lambda t, halb=halb: np.interp(t, st, halb), "schindel", 5, 0.42, 0.065)
    for sx, sz in ECKEN: P = np.array([(sx * hx[i], y[i] + 0.05, sz * hz[i]) for i in range(5)]); P[0] += v3(sx * 0.02, 0.05, sz * 0.02); grat(h, P, 0.085, 0.06)
    h.balken((-0.66, 3.44, 0), (0.66, 3.44, 0), 0.17, 0.15, 0.0, 2)
    # Mast und Banner
    h.stamm((0, 3.3, 0), (0.02, 4.42, 0), 0.055, 0.042, 0.01, 2, 6, "stange", (None, None)); h.gedreht((0.02, 4.40, 0), [(0.03, 0), (0.075, 0.03), (0.075, 0.08), (0.0, 0.19)], 6, "bronze", kante=30); w = np.radians(20); laengs, quer = v3(COS(w), 0, SIN(w)), v3(-SIN(w), 0, COS(w)); G = []
    for v in np.linspace(0, 1, 5): L = 1.42 * (0.74 + 0.26 * abs(2 * v - 1)); a = np.linspace(0, 1, 9)[:, None]; G.append(v3(0.03, 4.32 - 0.92 * v, 0) + laengs * (a * L) + quer * (0.13 * a ** 0.7 * SIN(a * 6.6 + v * 1.0)) - OBEN * (0.16 * a ** 1.6 + 0.02 * SIN(a * 9)))
    h.tuch(G, "banner", 0.02); aufnaeher(h, G, 0.42, 0.5, 0.30, 1); aufnaeher(h, G, 0.42, 0.5, 0.30, -1)
    # Vorräte, auf jeder Seite andere
    fass(h, (-0.86, 0.17, 1.02), 0.29, 0.72, um_y=20); fass(h, (-0.30, 0.17, 1.10), 0.26, 0.62, "frucht", um_y=70); fass(h, (-0.62, 1.10, 0.62), 0.24, 0.55, um_x=90, um_y=0)
    sack(h, (0.42, 0.17, 1.06), 0.26, 0.52, um_y=30); sack(h, (0.88, 0.17, 0.96), 0.27, 0.55, um_y=100); sack(h, (0.66, 0.66, 0.92), 0.25, 0.44, um_y=60); korb(h, (0.22, 0.17, 1.28), 0.17, 0.22)
    for i, (z_, y_) in enumerate(((-0.40, 0), (-0.02, 0), (0.34, 0), (0.70, 0), (-0.22, 1), (0.16, 1), (0.53, 1), (-0.02, 2), (0.34, 2))): q = r.uniform(0.155, 0.185); h.stamm((-1.05 - 0.30 * 0, 0.35 + y_ * 0.31, z_ - 0.12), (-1.05, 0.35 + y_ * 0.31, z_ - 0.12), q, q) if False else None
    for y_, xs in ((0.33, (-1.27, -0.93)), (0.62, (-1.10,)), ): [h.stamm((x + r.normal() * 0.02, y_, -1.0 + r.normal() * 0.05), (x, y_ + 0.01, 1.0 + r.normal() * 0.05) if False else (x, y_ + 0.01, 0.70 + r.normal() * 0.05), 0.165, 0.150, 0.02, 2, 8) for x in xs]
    for m, g in (((1.10, 0.36, -0.10), (0.46, 0.38, 0.60)), ((1.12, 0.35, -0.72), (0.44, 0.36, 0.52)), ((1.08, 0.72, -0.40), (0.42, 0.34, 0.62))): h.quader(m, g, fase=0.04, uneben=0.08, ohne="u")
    kiste(h, (-0.62, 0.17, -1.08), (0.62, 0.50, 0.48), um_y=4); kiste(h, (0.10, 0.17, -1.12), (0.52, 0.42, 0.42), um_y=-6); kiste(h, (-0.40, 0.67, -1.04), (0.50, 0.40, 0.42), um_y=-9); korb(h, (0.62, 0.17, -1.10), 0.23, 0.36)


def smithy(h):
    """Schmiede: Giebel nach vorn, offen, großer viereckiger Steinkamin, dunkles Schieferdach. Esse, Amboss, Trog, Schild mit Hammer."""
    r = h.r; mauer(h, (-1.47, -1.47, 1.47, 1.40, -0.02), (-1.44, -1.44, 1.44, 1.38, 0.07), 1, "bruchstein", 0, "bruchstein", 2)
    mauer(h, (-1.45, -1.45, 1.45, -1.17, 0.05), (-1.43, -1.43, 1.43, -1.19, 1.96), 2, bauch=0.02, dach="fels"); mauer(h, (-1.45, -1.25, -1.17, 0.40, 0.05), (-1.43, -1.25, -1.19, 0.36, 1.96), 2, dach="fels"); mauer(h, (1.17, -1.25, 1.45, 0.62, 0.05), (1.19, -1.25, 1.43, 0.60, 0.92), 1, dach="fels")
    # Kamin mit Esse
    u, o = (-1.22, -1.22, -0.12, -0.42, 1.25), (-0.98, -1.12, -0.32, -0.52, 3.92)
    mauer(h, (-1.24, -1.24, -0.06, -0.06, 0.05), (-1.22, -1.22, -0.10, -0.10, 0.62), 1, bauch=0, dach="kohle"); mauer(h, (-1.22, -1.22, -0.98, -0.40, 0.6), (-1.22, -1.22, -0.98, -0.42, 1.25), 1, teile=1); mauer(h, (-0.36, -1.22, -0.12, -0.40, 0.6), (-0.36, -1.22, -0.12, -0.42, 1.25), 1, teile=1); mauer(h, (-1.0, -1.20, -0.34, -1.0, 0.6), (-1.0, -1.20, -0.34, -1.0, 1.25), 1, "kohle", 0, teile=1, seiten=(0,))
    mauer(h, u, o, 5); ecksteine(h, u, o, 1.27, 3.80, hoch=(0.24, 0.36)); flaeche(h, [(-1.2, 1.25, -1.2), (-0.14, 1.25, -1.2), (-0.14, 1.25, -0.43), (-1.2, 1.25, -0.43)], "kohle"); h.quader((-0.67, 1.32, -0.40), (0.98, 0.20, 0.18), fase=0.03)
    for m, g in (((-0.65, 3.95, -0.52), (0.84, 0.16, 0.20)), ((-0.65, 3.95, -1.12), (0.84, 0.16, 0.20)), ((-0.98, 3.94, -0.82), (0.20, 0.15, 0.44)), ((-0.32, 3.94, -0.82), (0.20, 0.15, 0.44))): h.quader(m, g, fase=0.03)
    flaeche(h, [(-0.92, 3.93, -0.58), (-0.38, 3.93, -0.58), (-0.38, 3.93, -1.06), (-0.92, 3.93, -1.06)], "kohle")
    von = len(h.stuecke); w = np.arange(9) * 2 * PI / 9; h.deckel(np.stack([COS(w) * 0.36, np.zeros(9), -SIN(w) * 0.27], 1), "glut", stoff="glow", mitte=(0, 0.13, 0), farbe=v3(1, 1, 1)); stellen(h, von, (-0.66, 0.64, -0.62))
    # Pfosten und Dach
    for x in (-1.32, 1.32): h.balken((x, 0.05, 1.28), (x * 0.99, 1.92, 1.27), 0.24, 0.24, 0.03, 2, ende=0.94, enden=(None, None), dreh=r.normal() * 3); h.balken((x, 2.00, -1.62), (x, 1.99, 1.68), 0.20, 0.19, 0.02, 3)
    h.balken((1.32, 0.9, -0.40), (1.31, 1.92, -0.40), 0.17, 0.17, 0.02, 1, enden=(None, None)); h.balken((-1.62, 2.05, 1.27), (1.62, 2.08, 1.27), 0.18, 0.20, 0.02, 3); h.balken((-1.45, 2.04, -1.30), (1.45, 2.04, -1.30), 0.16, 0.16, 0.02, 1)
    x = [1.80, 1.36, 0.90, 0.44, 0.0]; y = [2.02, 2.27, 2.62, 3.00, 3.40]; z0, z1 = -1.66, 1.66
    for s in (-1, 1):
        A = [(s * a, b, 0) for a, b in zip(x, y)]; schindeln(h, A, (0, 0, -s), lambda t: z1, "schiefer", 6, 0.36, 0.045, schief=2.0, luft=0.015)
        oben = np.array([[(s * a, b, z) for z in (z0, z1)] for a, b in zip(x, y)]); unten = oben - [0, 0.09, 0]; R = np.array([[oben[i, 0], oben[i, 1], unten[i, 1], unten[i, 0]] for i in range(5)]); h.loft(R, "bretter", "v", kappen=("brett1", None), farbe=v3(0.65, 0.65, 0.65))
        for z in (1.60, -1.60): P = [(s * a, b - 0.02, z) for a, b in zip([1.84, 0.9, -0.02], [1.98, 2.62, 3.42])]; h.balken(P[0], P[2], 0.15, 0.20, 0.0, 2, enden=("hirn4", None))
    h.balken((0, 3.46, -1.78), (0, 3.46, 1.80), 0.18, 0.16, 0.0, 3)
    for z, k in ((1.28, 1), (-1.38, -1)):  # Giebel
        a = -1.40
        while a < 1.36: b = min(r.uniform(0.22, 0.36), 1.42 - a); m = a + b / 2; hoch = np.interp(abs(m), x[::-1], y[::-1]) - 0.05; h.brett((m, 2.05, z), (m, hoch + 0.02, z), b - 0.012, 0.05, v3(0, 0, k), enden=(None, None)); a += b
    G = [];  # Vordach aus Tuch
    for v in np.linspace(0, 1, 4): a = np.linspace(-1, 1, 11); G.append(np.stack([a * (1.48 + 0.04 * v), 2.30 - 0.30 * v - 0.05 * SIN(PI * v) - 0.05 * v * COS(a * PI * 1.5) ** 2 + 0.03 * v, np.full(11, 1.36 + 0.47 * v)], 1))
    h.tuch(G, "tuch", 0.03)
    von = len(h.stuecke); h.brett((0, 0.36, 0), (0, -0.36, 0), 0.62, 0.07, v3(0, 0, 1)); h.balken((0, -0.26, 0.09), (0, 0.24, 0.09), 0.08, 0.05, 0, 1, feld="stange" if False else "balken"); h.quader((0, 0.17, 0.10), (0.40, 0.18, 0.12), feld="eisen", fase=0.03, uneben=0.03); stellen(h, von, (0, 2.78, 1.42), um_x=-4)  # Schild mit Hammer
    # Werkplatz
    h.stamm((0.18, 0.05, 0.92), (0.18, 0.56, 0.92), 0.27, 0.25, 0.0, 1, 9); von = len(h.stuecke); h.quader((0, 0.05, 0), (0.34, 0.10, 0.26), feld="eisen", fase=0.02, uneben=0.02); h.quader((0, 0.15, 0), (0.20, 0.14, 0.15), feld="eisen", fase=0.02, uneben=0.02)
    ringe = [[(x_, y_ * b + 0.28 + o_, z_ * d) for y_, z_ in ((-1, -1), (-1, 1), (1, 1), (1, -1))] for x_, b, d, o_ in ((-0.27, 0.055, 0.10, 0.0), (-0.24, 0.075, 0.11, 0.0), (0.12, 0.075, 0.11, 0.0), (0.22, 0.055, 0.08, 0.015), (0.42, 0.012, 0.015, 0.05))]; h.loft(ringe, "eisen", "v", kappen=("eisen", "eisen"), kante=40); stellen(h, von, (0.18, 0.56, 0.92), um_y=14)
    h.brett((-0.02, 0.94, 0.98), (0.36, 0.94, 0.88), 0.07, 0.02, stoff="glow") if False else None
    von = len(h.stuecke); h.quader((0, 0, 0), (0.46, 0.025, 0.07), feld="glut", fase=0.008, uneben=0.02); [s.update(stoff=2) for s in h.stuecke[von:]]; stellen(h, von, (0.14, 0.93, 0.93), um_y=14)
    mauer(h, (0.78, 0.30, 1.16, 1.18, 0.06), (0.74, 0.26, 1.18, 1.22, 0.50), 1, "bretter", 0); flaeche(h, [(0.80, 0.44, 1.16), (1.12, 0.44, 1.16), (1.12, 0.44, 0.32), (0.80, 0.44, 0.32)], "wasser")
    kiste(h, (-0.80, 0.06, 0.88), (0.66, 0.40, 0.60)); w = np.arange(8) * PI / 4 + 0.39; h.deckel(np.stack([-0.80 + COS(w) * 0.30, np.full(8, 0.45), 0.88 - SIN(w) * 0.27], 1), "kohle", mitte=(-0.80, 0.66, 0.88))


HAEUSER = {"hut": (hut, 11), "storehouse": (storehouse, 23), "smithy": (smithy, 31)}


if __name__ == "__main__":
    namen = sys.argv[1:]; ordner = namen.pop(0) if namen and "/" in namen[0] else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/buildings/")
    for name in namen or HAEUSER:
        t = time.time(); bau, seed = HAEUSER[name]; h = Haus(seed); bau(h); h.schatten(); h.schreiben(os.path.join(ordner, name + ".glb")); a, b = h.masse(); print(f"{name}: {h.zahl()[0]} Dreiecke, {h.zahl()[1]} Flächen, x {a[0]:.2f}..{b[0]:.2f}, y {a[1]:.2f}..{b[1]:.2f}, z {a[2]:.2f}..{b[2]:.2f}, {time.time() - t:.1f} s")
