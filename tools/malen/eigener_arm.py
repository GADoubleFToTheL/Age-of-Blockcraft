"""Der eigene Arm in der Ich-Sicht: dieselbe Kleidung wie der rechte Arm der Figur (figuren.py), aber ein Blatt nur für ihn, rund viermal so dicht, und eine Hand
mit einzelnen Fingern. Gemalt wird wie dort, die Maße sind dieselben: Die Faust sitzt bei (-0,2 | -0,9 | 0), die Schulter bei y = 0.

python3 eigener_arm.py                 alle sechs, nach assets/units/arms/ (rund anderthalb Minuten je Arm)
python3 eigener_arm.py warrior mage    nur diese
"""
from figuren import *
from formen import _unit, _vec
from huellen import _voll

M = -0.205  # Achse des rechten Arms; innen, zum Körper hin, ist +x
HALTUNG = np.array([[-0.835, 0.422, 0.354], [0.244, -0.293, 0.924], [0.494, 0.858, 0.142]])  # Drehung vom Arm ins Bild (player.gd, GRIPS „tool“): Das gemalte Licht kommt für den Spieler von links oben
FINGER = [(0.117, 0.146, 0.127, -0.985, -0.826), (0.039, 0.147, 0.133, -1.0, -0.816), (-0.039, 0.146, 0.130, -0.994, -0.820), (-0.117, 0.139, 0.119, -0.970, -0.832)]  # Zeigefinger bis kleiner Finger: z, so weit reicht er nach außen, innen, unten, oben


def glied():
    g = Glied((0, 9.0, 0)); g.blick = {"oben_": HALTUNG[1], "vorn": HALTUNG[2]}; return g


def schlauch(g, punkte, dicken, ecke=2, **mehr):
    """Hülle entlang einer Linie im Raum: Finger und Daumen."""
    P = np.array(punkte, float); weg = np.concatenate([[0], np.cumsum(np.sqrt((np.diff(P, axis=0) ** 2).sum(1)))]); T = np.gradient(P, weg, axis=0); T /= np.sqrt((T * T).sum(1, keepdims=True))
    q = np.cross(T[0], [0.0, 0.0, 1.0]); quer = []
    for t in T: q = q - t * (q @ t); q = q / np.sqrt(q @ q); quer.append(q)  # mitführen, sonst verdreht sich der Schlauch
    Q = np.array(quer); w_ = np.concatenate([[-1], weg, [weg[-1] + 1]]); weiter = lambda f, k=0.0: np.concatenate([f[:1] - T[:1] * k, f, f[-1:] + T[-1:] * k])
    def biegen(p): c, q, b = (np.stack([np.interp(p[..., 1], w_, f[:, i]) for i in range(3)], -1) for f in (weiter(P, 1.0), weiter(Q), weiter(np.cross(Q, T)))); return c + p[..., :1] * q + p[..., 2:] * b
    return g.huelle([(w, r, r, r * 0.95) for w, r in zip(weg, dicken)], ecke=ecke, biegen=biegen, **mehr)


def nach_aussen(form, p): return _unit(np.stack([form(p + a) - form(p - a) for a in np.eye(3, dtype=F) * 0.006], -1))


def steppnaht(form, punkte, lang=0.017, luecke=0.011, dick=0.0036):
    """Stiche entlang einer Linie im Raum, jeder auf die Oberfläche der Form gelegt."""
    P = np.array(punkte, float); weg = np.concatenate([[0], np.cumsum(np.sqrt((np.diff(P, axis=0) ** 2).sum(1)))]); w = np.arange(0, weg[-1] - lang, lang + luecke)
    q = np.stack([np.interp(np.concatenate([w, w + lang]), weg, P[:, i]) for i in range(3)], 1).astype(F)
    for _ in range(3): q = q - nach_aussen(form, q) * form(q)[:, None]
    return union(*[rod(a, b, dick) for a, b in zip(q[:len(w)], q[len(w):])])


def nach_form(rohr, form, schmiegen=True):
    """Hülle an die genaue Form legen: Falten und Wülste sieht man dann auch am Umriss, und wo Daumen und Handteller ineinanderlaufen, ist keine Kante."""
    p = rohr.V.reshape(-1, 3).astype(F)
    if schmiegen: p = p - nach_aussen(form, p) * np.clip(form(p), -0.03, 0.03)[:, None]
    rohr.V, rohr.N = p.reshape(rohr.V.shape).astype(float), nach_aussen(form, p).reshape(rohr.V.shape).astype(float); return rohr


def finger(z, aussen, innen, unten, oben, r=0.0405):
    """Ein Finger der Faust, um den Griff gekrümmt: ein runder Strang mit zwei Knicken, die Mitte ist bis auf eine weiche Mulde geschlossen. Die Hülle ist ein Kissen darum. Ergibt (Form, Ringe der Hülle, Linie oben auf dem Strang, Lage)."""
    c = np.array([M + (innen - aussen) / 2, (unten + oben) / 2, z], F); hx, hy, ecke, rund = (innen + aussen) / 2, (oben - unten) / 2, 0.066, 0.024; a, i, u, o = r - aussen, innen - r, unten + r, oben - r * 0.9
    weg = [(M + x, y, z) for x, y in ((a + 0.05, -0.770), (a + 0.002, -0.850), (a + 0.004, u + 0.020), (a + 0.026, u), (i - 0.026, u + 0.002), (i, u + 0.024), (i - 0.004, o))]
    def kissen(p):
        a, b = np.abs(p[:, 0] - c[0]) - hx + ecke, np.abs(p[:, 1] - c[1]) - hy + ecke; d = np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2) + np.minimum(np.maximum(a, b), 0) - ecke + rund + 0.006
        e = np.abs(p[:, 2] - z) - r + 0.015 + rund; return np.sqrt(np.maximum(d, 0) ** 2 + np.maximum(e, 0) ** 2) + np.minimum(np.maximum(d, e), 0) - rund
    ringe = [(r * t, hx - w, hy - w, max(ecke - w * 0.6, 0.02)) for t, w in ((-0.98, 0.028), (-0.80, 0.0125), (-0.45, 0.0030), (0.0, 0.0), (0.45, 0.0030), (0.80, 0.0125), (0.98, 0.028), (1.06, 0.048), (1.09, hy))]
    return melt(0.030, kissen, melt(0.010, *[rod(p, q, r) for p, q in zip(weg, weg[1:])])), ringe, [(x, y, z + r) for x, y, z in weg[1:]], (np.array([[1.0, 0, 0], [0, 0, -1], [0, 1, 0]]), c.astype(float))


def faust(g, weiter, ton="hell", leder=None):
    """Faust um einen Griff, der von hinten nach vorn durch (M, -0.9) läuft: Die Finger greifen von außen darunter hindurch, der Daumen legt sich innen über ihre Spitzen.
    weiter = Ringe des Unterarms aus demselben Werkstoff, leder = Handschuh statt Haut. """
    ort = lambda i, y, z: np.array([M + i, y, z], F); A, B, K, C = ort(0.040, -0.735, 0.060), ort(0.106, -0.806, 0.117), ort(0.145, -0.872, 0.105), ort(0.146, -0.925, 0.068)
    warme = np.array([ort(-f[1], f[4] - 0.02, f[0]) for f in FINGER] + [ort(0.4 * f[1] - 0.2, f[3] + 0.03, f[0]) for f in FINGER] + [ort(f[2], f[3] + 0.045, f[0]) for f in FINGER] + [K + _vec((0.03, 0.0, 0.03)), C + _vec((0.02, -0.03, 0.02))], F)
    haut_ = haut(ton); haut_.labs, haut_.second, haut_.gloss = haut_.labs * [0.93, 1.05, 1.05], haut_.second * [0.93, 1.05, 1.05], 0.02; stoff = leder and mit(leder, labs=leder.labs * [0.86, 1, 1]) or mit(haut_, where=lambda p: 0.60 * np.exp(-(((p[:, None] - warme) ** 2).sum(-1).min(1)) / 0.034 ** 2))
    nagel = mit(haut_, labs=haut_.labs * [1.02, 0.8, 0.8] + [0.015, 0.018, 0.0], where=None, second=None, gloss=0.14, tight=12)
    # Handteller und Handrücken: an den Knöcheln breit, am Gelenk schmal
    hand_ = [(-0.935, 0.060, 0.138, 0.05, M + 0.002), (-0.905, 0.082, 0.143, 0.06, M - 0.002), (-0.880, 0.110, 0.130, 0.06, M - 0.008), (-0.845, 0.126, 0.147, 0.07, M - 0.010), (-0.800, 0.124, 0.145, 0.07, M - 0.006), (-0.755, 0.112, 0.130, 0.07, M)]
    teller = melt(0.030, rohrform(hand_ + weiter, weich=0.05), ball(ort(0.070, -0.775, 0.070), (0.058, 0.082, 0.062)), ball(ort(0.054, -0.790, -0.075), (0.056, 0.080, 0.055)))
    def linien(p):  # außen die Sehnen zu den Knöcheln, innen zwei Falten am Handgelenk
        t = np.clip((p[:, 1] + 0.84) / 0.15, 0, 1); z = (p[:, 2] / (1 - 0.45 * t) + 0.117) / 0.078; x = p[:, 0] - M; h = np.exp(-((z - np.round(z)) * 6.0) ** 2) * stufe(-x, 0.03, 0.08) * (1 - t)
        y = p[:, 1] + 0.10 * p[:, 2] ** 2 / 0.12; return 0.5 + 0.5 * h - 0.5 * stufe(x, 0.02, 0.07) * np.maximum(np.exp(-((y + 0.716) / 0.0045) ** 2), 0.7 * np.exp(-((y + 0.694) / 0.0040) ** 2))
    hin = _unit(C - K); n = _vec((0.88, 0.25, 0.40)); n = _unit(n - hin * (n @ hin)); c = C + 0.0375 * n - 0.004 * hin; m = np.stack([np.cross(hin, n), hin, n], 1)
    def kerbe(p): d = p - K; x, y = d @ _unit(2 * K - B - C), d @ _unit(C - B); w = np.arctan2(y, x); return 1 - 0.7 * np.exp(-(d * d).sum(-1) / 0.055 ** 2) * (x > 0) * np.maximum(np.exp(-((w - 0.10) / 0.08) ** 2), np.exp(-((w + 0.22) / 0.08) ** 2))
    ruecken = uneven(teller, linien, 0.006) if not leder else teller; daumen = uneven(melt(0.040, ruecken, rod(A, B, 0.052, 0.051), melt(0.010, rod(B, K, 0.049, 0.045), rod(K, C, 0.045, 0.039), ball(K, (0.0475,) * 3))), kerbe, 0.0030)
    hand = g.form(daumen, stoff)
    for daten in FINGER:
        z, a, i, u, o = daten; f, ringe, grat, lage = finger(*daten); knick = [(ort(-a * 0.93, u + 0.030, z), (-1, -1)), (ort(i * 0.90, u + 0.026, z), (1, -1))]  # die zwei Gelenke, die man sieht
        def glatt(p, knick=knick, z=z, x=M + (i - a) / 2):  # Gelenkfalten: kurze Kerben quer über den Knick, dazu die Falte, wo sich der Finger in sich selbst schließt
            y = p[:, 1] + 0.875; h = 1 - 0.9 * np.exp(-((p[:, 0] - x - 7.0 * y * y) / 0.0055) ** 2) * stufe(0.052 - np.abs(y), 0, 0.02) * (np.abs(p[:, 2] - z) > 0.018)
            for c, (x, y) in knick: d = p - c; w = np.arctan2(d[:, 1] * y, d[:, 0] * x) - np.pi / 4; h = h - 0.8 * np.exp(-(d * d).sum(-1) / 0.050 ** 2) * np.maximum(np.exp(-((w - 0.24) / 0.09) ** 2), np.exp(-((w + 0.24) / 0.09) ** 2))
            return h
        form = uneven(melt(0.016, ruecken, f), glatt, 0.0036)
        nur = [g.form(form, stoff)]
        if not leder: q = ort(i - 0.0035, o - 0.046, z); nur.append(g.form(common(ball(q, (0.014, 0.026, 0.0215)), lambda p, q=q: p[:, 0] - q[0] - 0.0048), nagel))
        elif z > 0.1: nur.append(g.form(steppnaht(form, grat), FADEN))  # am Handschuh läuft die Naht seitlich um den Finger, oben auf der Faust sieht man sie ganz
        g.huelle(ringe, ecke=3, biegen=lambda p: p, lage=lage, nur=nur)
    # Daumen: aus dem Ballen heraus, dann schräg über die Fingerspitzen
    nur = [hand]
    if not leder: platte = ball((0, 0, 0), (0.0225, 0.029, 0.014)); nur.append(g.form(common(lambda p: platte((p - c) @ m), lambda p: (p - c) @ n - 0.0048), nagel))
    else:
        def neben(p, q, d): e = _unit(q - p); s = 0.64 * n + 0.77 * m[:, 0]; return p + d * _unit(s - e * (s @ e))  # auf dem Daumen, etwas zum Zeigefinger hin
        nur.append(g.form(steppnaht(daumen, [neben(B, K, 0.049), neben(K, B, 0.047), neben(K, C, 0.046), neben(C, K, 0.040)]), FADEN))
    l = [A - (B - A) * 0.9, A, A * 0.4 + B * 0.6, B, B * 0.45 + K * 0.55, K * 0.9 + B * 0.1, K * 0.88 + C * 0.12, K * 0.4 + C * 0.6, C, C + hin * 0.018, C + hin * 0.031]
    nach_form(schlauch(g, l, [0.036, 0.050, 0.053, 0.052, 0.048, 0.0475, 0.0475, 0.042, 0.0395, 0.033, 0.016], unten=False, nur=nur), daumen, False)
    nach_form(huelle(g, hand_ + weiter, oben=False, nur=[hand]), daumen)


def huelle(g, ringe, ecke=3, **mehr):
    """Hülle des Ärmels: Jeder Ring zählt (biegen schaltet das Ausdünnen ab)."""
    return g.huelle(ringe, ecke=ecke, biegen=lambda p: p, **mehr)


def aermel(g, form, ringe, teilen=-0.20, ecke=5):
    """Hülle eines Ärmels: unten dicht gemalt und an die Falten geschmiegt, oben (kaum je im Bild) grob."""
    k = next(i for i, r in enumerate(ringe) if r[0] > teilen); grenze = tuple(np.array(_voll([ringe[k - 1]])[0]) + (np.array(_voll([ringe[k]])[0]) - np.array(_voll([ringe[k - 1]])[0])) * ((teilen - ringe[k - 1][0]) / (ringe[k][0] - ringe[k - 1][0])))
    fein = [ringe[0]]
    for r in ringe[1:k] + [grenze]:  # lange Strecken teilen, sonst ist zwischen zwei Ringen kein Platz für Falten
        a, b = np.array(_voll([fein[-1]])[0]), np.array(_voll([r])[0]); n = max(1, round((b[0] - a[0]) / 0.045)); fein += [tuple(a + (b - a) * j / n) for j in range(1, n + 1)]
    nach_form(huelle(g, fein, ecke, unten=False, oben=False), form); huelle(g, [grenze] + ringe[k:], unten=False, dichte=0.35)


def stiche(teil, k, y, lang=0.022, weit=0.034, dick=0.0036, schraeg=0.0):
    """Naht rund um einen Ärmel. k = rohrform darunter, y = Höhe."""
    n = round(2 * k.halb / weit); w = 2 * k.halb / n
    def f(p):
        d = teil(p) - dick * 0.4; i = np.nonzero((np.abs(d) < 0.03) & (np.abs(p[:, 1] - y) < 0.04))[0]; out = np.maximum(np.abs(d), np.abs(p[:, 1] - y) - 0.02)
        if len(i): s, h = k.rund(p[i]); x = ((s / w) % 1 - 0.5) * w; a = np.maximum(np.abs(x) - lang / 2, 0); out[i] = np.sqrt(a * a + (h - y - schraeg * x) ** 2 + d[i] ** 2) - dick
        return out
    return f


def geflecht(halb, weite=0.036):
    """Muster 0..1: Kettengeflecht aus der Nähe, Reihen gleicher Ringe, jede zweite versetzt und andersherum gekippt."""
    weite = 2 * halb / round(2 * halb / weite); R, w = 0.41 * weite, 0.125 * weite
    def g(s, y):
        q = y / (weite * 0.52); j0 = np.floor(q).astype(np.int32); h = np.zeros(len(s))
        for tj in (-1, 0, 1, 2):
            j = j0 + tj; x = ((s / weite + (j % 2) * 0.5) % 1 - 0.5) * weite; v = y - j * weite * 0.52; r = np.sqrt(x * x + v * v); profil = np.sqrt(np.clip(1 - ((r - R) / w) ** 2, 0, 1))
            h = np.maximum(h, profil * (0.72 + 0.28 * np.where(j % 2, 1, -1) * np.clip(x / R, -1, 1)))
        return h
    return g


OBEN = [(-0.05, 0.182, 0.190, 0.09, M), (0.04, 0.172, 0.180, 0.10, M), (0.085, 0.142, 0.150, 0.10, M), (0.105, 0.10, 0.105, 0.09, M)]


STOFF = mit(LEIN, labs=LEIN.labs * [0.91, 1.05, 1.05], gloss=0.02)  # so nah und groß blendet Weiß
EISEN = mit(BLECH, labs=BLECH.labs * [0.86, 1, 1], gloss=0.32)


def leinen(kurz=-0.46, seed=2):
    """Aufgekrempeltes Leinen über bloßem Unterarm: Sammler, Baumeister."""
    g = glied(); faust(g, [(-0.690, 0.098, 0.113, 0.07, M + 0.002), (-0.630, 0.105, 0.119, 0.07, M), (kurz - 0.02, 0.130, 0.140, 0.07, M)])
    oben = [(kurz, 0.158, 0.168, 0.08, M), (kurz + 0.18, 0.172, 0.178, 0.08, M)] + OBEN
    k = rohrform([(kurz - 0.05, *oben[0][1:])] + oben); a, b = stauch(k.halb, kurz - 0.02, kurz + 0.24, 4, seed - 1), falten(k.halb, 0.10, -0.42, 9, 0.040, seed=seed + 2)
    t = g.form(uneven(k, auf(k, lambda s, y: np.clip(0.5 * a(s, y) + 0.6 * b(s, y) + 0.1, 0, 1), 0.002), 0.014), STOFF)
    rolle = [(kurz - 0.130, 0.160, 0.170, 0.08, M), (kurz - 0.118, 0.176, 0.186, 0.09, M), (kurz - 0.070, 0.186, 0.194, 0.09, M), (kurz - 0.020, 0.180, 0.188, 0.09, M), (kurz - 0.004, 0.166, 0.174, 0.08, M)]
    r = rohrform(rolle); saum = g.form(uneven(r, auf(r, stauch(r.halb, kurz - 0.14, kurz + 0.01, 2.4, seed + 10), 0.002), 0.008), STOFF); g.form(stiche(saum, r, kurz - 0.100), FADEN)
    aermel(g, union(t, saum), [(rolle[0][0] + 0.012, 0.105, 0.115, 0.07, M)] + rolle + oben); return g


def robe_(stoff, ton, saum, seed, band_=False):
    """Weiter Ärmel der Robe mit Borte: Magier, Heilerin."""
    g = glied(); faust(g, [(-0.690, 0.100, 0.114, 0.07, M), (-0.600, 0.110, 0.120, 0.07, M)], ton); m2 = M - 0.020; stoff = mit(stoff, labs=stoff.labs * [0.93, 1, 1], gloss=0.02)
    weit = [(-0.80, 0.196, 0.226, 0.09, m2), (-0.76, 0.206, 0.238, 0.10, m2), (-0.45, 0.180, 0.198, 0.08, M - 0.004), (-0.05, 0.184, 0.192, 0.09, M)] + OBEN[1:]; k = rohrform(weit, kappe=0.010)
    a, b = falten(k.halb, -0.10, -0.85, 10, 0.055, 0.05, seed + 5, 1.0), falten(k.halb, 0.10, -0.40, 7, 0.045, 0.05, seed + 6); t = g.form(uneven(k, auf(k, lambda s, y: np.maximum(a(s, y), 0.7 * b(s, y)), 0.002), 0.018), stoff)
    borte(g, t, -0.735, 0.075, saum, rohrform(weit)); g.form(stiche(grow(t, 0.001), k, -0.787), FADEN)
    if band_:
        for y, breit, dick, st in ((-0.632, 0.125, 0.010, VOLK), (-0.562, 0.022, 0.014, GOLDBORTE)): g.form(strap(t, (0, y, 0), (0, 1, 0), breit, dick, 0.005), st)
    aermel(g, t, [(-0.770, 0.150, 0.172, 0.08, m2), (-0.797, 0.186, 0.214, 0.09, m2)] + weit); return g


def krieger():
    """Zwei Platten mit Fuge und Nieten über dem Kettenhemd, Lederhandschuh."""
    g = glied(); faust(g, [(-0.700, 0.114, 0.124, 0.07, M), (-0.60, 0.130, 0.140, 0.07, M)], leder=GURT)
    kette = [(-0.52, 0.158, 0.168, 0.08, M), (-0.28, 0.172, 0.178, 0.08, M)] + OBEN; k = rohrform(kette); ringe = mit(KETTE, labs=(KETTE.labs - KETTE.labs[2]) * [0.62, 1, 1] + KETTE.labs[2], dirt=0.7)
    t = g.form(uneven(k, auf(k, geflecht(k.halb), 0.0014), 0.0065), ringe)
    unten = [(-0.800, 0.152, 0.162, 0.08, M), (-0.790, 0.166, 0.176, 0.09, M), (-0.655, 0.172, 0.182, 0.09, M), (-0.640, 0.160, 0.170, 0.08, M)]; oben = [(-0.672, 0.168, 0.178, 0.09, M), (-0.664, 0.182, 0.192, 0.10, M), (-0.500, 0.190, 0.200, 0.10, M), (-0.488, 0.174, 0.184, 0.08, M)]
    platten = []
    for r, rand, nieten_, schrammen in ((unten, -0.776, -0.700, [[(-0.065, -0.738), (-0.022, -0.716)], [(0.030, -0.762), (0.052, -0.732)]]), (oben, -0.514, -0.628, [[(-0.098, -0.604), (-0.030, -0.572)], [(-0.072, -0.612), (-0.046, -0.600)], [(0.036, -0.545), (0.086, -0.562)]])):
        p = rohrform(r, kappe=0.006, weich=0.006); p = rille(p, [[(M, r[0][0]), (M, r[-1][0])]], "vorn", 0.030, -0.013)
        q = rille(lambda a, p=p: p(a + _vec((M, 0, 0))), schrammen, "links", 0.0060, 0.0040); p = lambda a, q=q: q(a - _vec((M, 0, 0)))  # ein paar Schrammen innen, dort sieht man hin
        platten.append(g.form(p, EISEN)); g.form(strap(p, (M, rand, 0), (0, 1, 0), 0.022, 0.008, 0.004), GOLDEN)
        for w in np.radians((38, 128, 218, 308)):  # vier Nieten je Platte, wo das Blech breit ist
            d = np.array([np.sin(w), 0, np.cos(w)]); x = np.linspace(0, 0.30, 301)[:, None]; q = np.array([M, nieten_, 0]); q = q + d * float(x[np.argmax(p((q + x * d).astype(F)) > 0), 0]); g.form(niete(q, d, 0.0135), GOLDEN)
    alles = union(t, *platten)
    aermel(g, alles, [(-0.785, 0.120, 0.130, 0.07, M)] + unten[:2] + [(-0.672, 0.172, 0.182, 0.09, M), (-0.666, 0.182, 0.192, 0.10, M), (-0.502, 0.190, 0.200, 0.10, M), (-0.490, 0.178, 0.188, 0.09, M), (-0.482, 0.160, 0.170, 0.08, M)] + [kette[1]] + OBEN)
    schulterplatte({"arm-right": g}, "right", EISEN); g.huellen[-1].dichte = 0.35; return g


def schuetzin():
    """Leinen unter geschnürter Armschiene, darüber der Rand des kurzen Umhangs."""
    g = glied(); kurz = -0.56; faust(g, [(-0.690, 0.100, 0.114, 0.07, M), (-0.600, 0.118, 0.128, 0.07, M)], "braun")
    oben = [(kurz, 0.158, 0.168, 0.08, M), (kurz + 0.18, 0.172, 0.178, 0.08, M)] + OBEN; k = rohrform([(kurz - 0.05, *oben[0][1:])] + oben); a, b = stauch(k.halb, kurz - 0.02, kurz + 0.26, 4, 66), falten(k.halb, 0.10, -0.40, 8, 0.045, seed=68)
    t = g.form(uneven(k, auf(k, lambda s, y: np.clip(0.5 * a(s, y) + 0.6 * b(s, y) + 0.1, 0, 1), 0.002), 0.014), STOFF)
    schiene = [(-0.795, 0.140, 0.150, 0.07, M), (-0.780, 0.158, 0.168, 0.08, M), (-0.660, 0.163, 0.173, 0.08, M), (-0.550, 0.168, 0.178, 0.08, M), (-0.535, 0.154, 0.164, 0.07, M)]; r = rohrform(schiene); w = g.form(rille(r, [[(M, -0.80), (M, -0.53)]], "vorn", 0.012, 0.010), GURT)
    for y in (-0.762, -0.568): g.form(strap(w, (M, y, 0), (0, 1, 0), 0.032, 0.008, 0.004), mit(GURT, labs=GURT.labs * [0.82, 1, 1])); g.form(stiche(grow(w, 0.008), r, y, 0.016, 0.026, 0.0032), FADEN)
    stufen = (-0.730, -0.688, -0.646, -0.604); vorn = lambda x, y: np.array([M + x, y, 0.166 + (y + 0.78) * 0.045])
    g.form(naht(grow(w, 0.003), [[(M - x * 0.046, a), (M + x * 0.046, b)] for a, b in zip(stufen, stufen[1:]) for x in (-1, 1)], dick=0.0066, stich=None), mit(FADEN, labs=FADEN.labs * [1.12, 0.8, 0.8]))
    g.formen([(ring(vorn(x * 0.050, y), (0, 0, 1), 0.0105, 0.0042), GOLDEN) for y in stufen for x in (-1, 1)])
    aermel(g, union(t, w), [(-0.780, 0.120, 0.130, 0.07, M)] + schiene + [(-0.530, 0.158, 0.168, 0.08, M)] + oben[1:])
    r = [(-0.24, 0.206, 0.216, 0.09, M - 0.008), (-0.21, 0.214, 0.224, 0.10, M - 0.010), (-0.02, 0.212, 0.222, 0.11, M - 0.010), (0.075, 0.190, 0.200, 0.12, M - 0.004), (0.140, 0.125, 0.135, 0.09, M)]  # bei der Figur sitzt er am Rumpf (schulterstoff)
    t = stueck(g, r, PETROL, lambda h: falten(h, 0.14, -0.30, 9, 0.05, 0.05, 16, 1.0), 0.015, 0.03, dichte=0.5); g.form(strap(t, (0, -0.205, 0), (0, 1, 0), 0.038, 0.012, 0.005), GOLDBORTE)
    return g


ARME = {"gatherer": leinen, "mage": lambda: robe_(ROBE, "hell", GOLDBORTE, 5, True), "healer": lambda: robe_(GRUEN, "warm", mit(LEIN, labs=LEIN.labs * [0.97, 1, 1]), 15), "warrior": krieger, "builder": lambda: leinen(-0.42, 56), "marksman": schuetzin}
if __name__ == "__main__":
    ziel = os.path.join(ZIEL, "units", "arms"); os.makedirs(ziel, exist_ok=True)
    for name in sys.argv[1:] or ARME:
        b, netz = bauen({name: ARME[name]()}); speichern_ding(ziel, name, b, netz[name]); print(name, flush=True)
