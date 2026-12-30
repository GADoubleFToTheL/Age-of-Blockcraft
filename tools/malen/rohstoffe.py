"""Alle Rohstoffe und die Flammenwolke. python3 rohstoffe.py macht alle neu, python3 rohstoffe.py tin_ore nur eines,
python3 rohstoffe.py --vor [name …] macht schnelle kleine Ansichten nach arbeit/roh/. Jedes Bild ist eine Funktion."""
from werkstoffe import *
from werkstoffe import _auftreffen, _unit, _vec3

# --- Werkstoffe dieser Gruppe: Abwandlungen, damit Fels und Erz in Grau mindestens 50 auseinander liegen --------------
ERZFELS = mit(STEIN_DUNKEL, labs=mit(Material(["#12131d", "#2c2d38", "#535258", "#85817c", "#cfc6b6"])).labs, grain_by=0.22, gloss=0.03, edge=0.7)
ZINNFELS = mit(ERZFELS, labs=Material(["#12141f", "#2a2d3c", "#484b59", "#75757b", "#c0bab0"]).labs)
BLUTFELS = Material(["#1a070c", "#541a1f", "#983933", "#c45b50", "#e6a294"], gloss=0.05, tight=8, grain=bruch(0.4), grain_by=0.26, edge=0.8)  # dunkles Blutrot: klein sonst nicht vom Kupfer zu unterscheiden
EISENERZ = mit(STAHL_DUNKEL, labs=Material(["#090b13", "#272e3b", "#4e596a", "#8a98a6", "#c3cfd8"]).labs, metal=0.37, grain_by=0.06, gloss=0.24, tight=26, edge=1.0)
ZINNWEISS = mit(ZINN, labs=Material(["#18223a", "#475a78", "#8a9eb4", "#cfdde6", "#ffffff"]).labs, metal=0.28, gloss=0.8, tight=18, edge=0.5, grain_by=0.10)


# --- Bauteile ---------------------------------------------------------------------------------------------------------

def scholle(seed, radien, ausbrueche=(), risse=(), flaechen=11, schalen=9):
    """Bruchstein mit großen Ausbrüchen (ungefähre Richtung aus der Mitte, Breite; gesucht wird die nächste scharfe Kante) und Rissen (Linien in x/y, von vorn eingedrückt)."""
    fels = bruchstein((0, 0, 0), radien, seed, flaechen, 0.028, 12, schalen=schalen, tief=0.05); weg = []; r = np.random.default_rng(seed)
    for i, (richtung, breit) in enumerate(ausbrueche):
        orte, nach, scharf = _auftreffen(fels, _unit(_vec3(richtung)) + _vec3(r.normal(0, 0.22, (60, 3)))); k = int(np.argmax(scharf)); o, n = orte[k], nach[k]
        weg.append(near(bruchstein(o + n * breit * 0.95, (breit * 1.9, breit * 1.5, breit * 1.6), seed + 50 + i, 14, 0.02, 10, 0, 0), o, radius=breit * 3.2, margin=0.15))
    if weg: fels = cut(fels, *weg)
    return engrave(fels, Strokes(risse), 0.035, 0.05) if risse else fels


def stecken(fels, einschluss, orte, seed=0, heraus=0.0):
    """Erzstücke auf die Oberfläche des Felsens setzen. orte = (Richtung aus der Mitte, Größe), heraus = wie weit sie herausragen."""
    teile = []
    for i, (richtung, gross) in enumerate(orte):
        (o,), (n,), _ = _auftreffen(fels, [richtung]); n = _unit(n + _unit(_vec3(richtung))); teile.append(near(einschluss(o + n * gross * heraus, n, gross, seed * 31 + i), o, radius=gross * 1.9, margin=0.2))
    return union(*teile)



def barren(halb, schraeg=0.22, fase=0.045, kante=0.012):
    """Kantiger Block: unten breiter als oben, jede Kante mit gerader Fase gebrochen. halb = halbe Länge, Höhe, Breite."""
    a, b, c = halb; n = _unit(_vec3([(0, 1, 0), (0, -1, 0), (1, schraeg, 0), (-1, schraeg, 0), (0, schraeg, 1), (0, schraeg, -1)])); d = [b, b, a, a, c, c]; alle, weit = list(n), list(d)
    for i in range(6):
        for j in range(i):
            s = n[i] + n[j]; l = float(np.sqrt(s @ s))
            if l > 0.75: alle.append(s / l); weit.append((d[i] + d[j]) / l - fase)
    return planes(alle, weit, (0, 0, 0), kante)


def abschlaege(umriss, grat, dick=0.36, abstand=0.24, rand=0.03, seed=0):
    """Geschlagener Feuerstein: lange, schmale Mulden laufen schräg vom Grat (Linie x/y) zur scharfen Kante und keilen ineinander aus."""
    o = Outline(umriss); r = np.random.default_rng(seed); m = np.asarray(grat, float); s = np.concatenate([[0], np.cumsum(np.sqrt((np.diff(m, axis=0) ** 2).sum(1)))]); orte, achsen, halb = [], [], []
    for seite in (1, -1):
        t = abstand * r.uniform(0.1, 0.5)
        while t < s[-1]:
            g, h = (np.array([np.interp(t + k, s, m[:, i]) for i in (0, 1)]) for k in (0, 0.02)); h = h if t + 0.02 < s[-1] else g + (m[-1] - m[-2]) * 0.05; lauf = (h - g) / np.sqrt(((h - g) ** 2).sum())
            w = r.uniform(-0.45, 0.25); quer = seite * np.array([-lauf[1], lauf[0]]) * np.cos(w) + lauf * np.sin(w); weg = np.linspace(0.01, 1.1, 150); weit = weg[np.argmax(o(g[0] + quer[0] * weg, g[1] + quer[1] * weg) > 0)]
            a = np.array([*(quer * weit), rand / 2 - min(dick / 2, weit * 1.1 + rand / 2)]); a = a / np.sqrt(a @ a); n = np.array([0, 0, 1.0]) - a[2] * a + np.array([*lauf, 0]) * r.normal(0, 0.16); n = n / np.sqrt(n @ n); R = abstand * r.uniform(0.9, 1.7)
            orte.append(np.array([*(g + quer * weit), rand / 2]) + n * (R - r.uniform(0.010, 0.022))); achsen.append(a); halb.append(R); t += abstand * r.uniform(0.65, 1.35)
    c, a, R = _vec3(orte), _vec3(achsen), _vec3(halb)
    def f(p):
        q = p.copy(); q[:, 2] = np.abs(q[:, 2]); l = q @ a.T - (c * a).sum(1); weit = np.sqrt(np.maximum((q * q).sum(1)[:, None] - 2 * q @ c.T + (c * c).sum(1) - l * l, 0))
        x = np.concatenate([R - weit, o(p[:, 0], p[:, 1])[:, None], (q[:, 2] - dick / 2)[:, None]], 1); k = x.max(1); k = k + (np.square(np.maximum(1 - (k[:, None] - x) / 0.012, 0)).sum(1) - 1) * 0.003
        return np.minimum(k, np.maximum(x[:, -2] + 0.03 * facets(p, 0.13, seed), q[:, 2] - 0.020)) * 0.9  # dünne Schneide bleibt stehen, sonst beißen Mulden Stücke aus dem Umriss
    return f


def koerner(orte, dick, seed=0):
    """Viele einzelne Körner auf einmal: orte (n, 3), dick = Halbmesser je Korn. Kantige Splitter, jeder anders gedreht, gestreckt und abgeschlagen."""
    c, r = _vec3(orte), _vec3(dick); z = np.random.default_rng(seed); m = _vec3([np.linalg.qr(a)[0] * z.uniform(0.75, 1.45, 3) for a in z.normal(0, 1, (len(c), 3, 3))]); ecke = _vec3(z.uniform(0.55, 0.75, len(c)))
    def f(p): v = np.abs(np.einsum("nkj,kjl->nkl", p[:, None] - c, m)); return (np.maximum(v.max(-1), v.sum(-1) * ecke) - r).min(1) * 0.65
    return f


def vom_betrachter(p, art="brocken"):
    """Punkte des Modells in Bildkoordinaten: x rechts, y oben, z zum Betrachter."""
    return p @ matrix(**KAMERA[art]).T


def gesehen(teil, art="brocken"):
    """Ein Teil, das so gebaut ist, wie man es im Bild sieht (x rechts, y oben, z zum Betrachter), statt in der Lage des Gegenstands."""
    return lambda p: teil(vom_betrachter(p, art))


def ausschnitt(ecken, art="brocken"):
    """Alles, was von vorn gesehen in diesem Vieleck liegt (Ecken in der Bildebene), als Teil zum Schneiden mit common(): So lassen sich Rinde, Kruste oder Belag von Hand auf ein Modell zeichnen."""
    o = Outline(ecken)
    def f(p): q = vom_betrachter(p, art); k = 7 / (7 - q[:, 2]); return o(q[:, 0] * k, q[:, 1] * k)
    return f


def malfleck(ecken, art="brocken"):
    """Dasselbe als Feld 0..1 für einen Werkstoff (where=): nur Farbe. An Bruchkanten entlang gezeichnet wirkt es gemalt, runde weiche Flecken wirken gesprüht."""
    o = ausschnitt(ecken, art); return lambda p: stufe(-o(p), -0.004, 0.004)


# --- Bilder -----------------------------------------------------------------------------------------------------------

def flint():
    """Zwei geschlagene Klingen aus blaugrauem, glasigem Feuerstein. Die große trägt links noch die helle, matte Kreiderinde der Knolle, daran erkennt man ihn."""
    gross = [(-0.16, -0.92), (-0.50, -0.66), (-0.66, -0.12), (-0.56, 0.36), (-0.30, 0.78), (0.02, 1.16), (0.34, 0.80), (0.56, 0.34), (0.62, -0.16), (0.50, -0.60), (0.20, -0.90)]
    klein = [(-0.52, 0.06), (-0.44, -0.12), (-0.10, -0.19), (0.24, -0.15), (0.62, 0.02), (0.30, 0.13), (-0.02, 0.20), (-0.34, 0.19)]
    a = turn(abschlaege(gross, [(-0.02, -0.90), (0.07, -0.35), (-0.04, 0.25), (0.02, 1.0)], 0.46, 0.36, 0.07, 3), yaw=8, roll=-24)
    ort = (0.42, -0.80, 0.42); b = gesehen(move(turn(abschlaege(klein, [(-0.44, 0.02), (-0.05, 0.03), (0.55, 0.01)], 0.24, 0.30, 0.05, 4), roll=16), ort)); mitte = _vec3(ort) @ matrix(**KAMERA["brocken"])
    rinde = [common(uneven(grow(t, dick), lambda p: 0.6 * waves(p, 0.30, 4) + 0.4 * facets(p, 0.12, 2), 0.036), ausschnitt(e)) for t, dick, e in ((a, 0.045, [(-0.14, 0.73), (-0.20, 0.56), (-0.31, 0.48), (-0.32, 0.30), (-0.40, 0.19), (-0.37, 0.01), (-0.43, -0.12), (-0.36, -0.30),
        (-0.35, -0.45), (-0.25, -0.57), (-0.22, -0.70), (-0.10, -0.76), (-0.16, -0.93), (-0.47, -0.95), (-0.86, -0.68), (-0.88, 0.10), (-0.70, 0.28), (-0.49, 0.535), (-0.33, 0.62), (-0.23, 0.74)]), (b, 0.025, [(-0.24, -0.80), (0.07, -0.66), (0.12, -0.80), (0.07, -0.91), (0.13, -1.15), (-0.24, -1.15)]))]
    return [(near(a, (-0.30, -0.75, 0), (0.42, 0.9, 0), 0.74), FEUERSTEIN), (near(b, mitte, radius=0.72), FEUERSTEIN), (near(union(*rinde), (0, 0, 0), radius=1.35), KREIDE)], "brocken"


def planks():
    """Drei breite Bretter übereinander, das mittlere leicht verdreht, Stirnseiten hell mit Jahresringen."""
    teile = []
    for i, (y, x, z, dreh, lang, breit, dick) in enumerate([(-0.29, 0.0, 0.0, -12, 0.95, 0.52, 0.115), (-0.045, 0.03, 0.0, -30, 0.93, 0.47, 0.115), (0.20, -0.02, 0.0, -17, 0.92, 0.49, 0.115)]):
        brett = uneven(box((0, 0, 0), (lang, dick, breit), 0.028), lambda p, i=i: facets(p, 0.30, i, (0.22, 1, 1)), 0.010)
        ringe = lambda p, i=i: 0.5 + 0.45 * np.sin(np.sqrt((p[:, 1] + 0.26 + 0.05 * i) ** 2 + (p[:, 2] - 0.10 + 0.16 * i) ** 2) * 58)
        ende = lambda p, l=lang: stufe(np.abs(p[:, 0]), l - 0.035, l - 0.015); f = maser(0, 0.085, i * 3 + 1)
        holz = mit(HOLZ_HELL, second=HOLZ_GESCHNITZT.labs, where=ende, grain=lambda p, f=f, ende=ende, ringe=ringe: f(p) * (1 - ende(p)) + (0.62 + 0.28 * (ringe(p) - 0.5) * 1.6) * ende(p))
        m = matrix(yaw=dreh); ort = _vec3((x, y, z)); teile.append((near(move(turn(brett, yaw=dreh), ort), ort - m @ _vec3((lang, 0, 0)), ort + m @ _vec3((lang, 0, 0)), breit + 0.08), mit(holz, where=lambda p, w=ende, m=m, o=ort: w((p - o) @ m), grain=lambda p, g=holz.grain, m=m, o=ort: g((p - o) @ m))))
    return teile, "brocken"


def stick():
    """Kräftiger krummer Ast: Rinde mit Längsfurchen, abgesägte helle Enden, ein Zweigstumpf und ein Knoten."""
    linie = curve([(-0.06, -1.05, 0), (0.05, -0.62, 0.02), (-0.05, -0.12, 0.03), (0.02, 0.40, 0), (0.14, 1.05, -0.02)], False, 5); dick = np.interp(np.linspace(0, 1, len(linie)), [0, 0.15, 0.45, 0.62, 1], [0.225, 0.195, 0.185, 0.20, 0.150])
    ast = melt(0.10, tube(linie, dick), rod((-0.02, 0.02, 0.02), (0.50, 0.44, 0.10), 0.125, 0.105), ball((-0.08, 0.55, 0.05), (0.14, 0.22, 0.15)), rod((0, -0.42, 0.05), (-0.20, -0.30, 0.18), 0.09, 0.075))
    ast = uneven(ast, lambda p: 0.55 * facets(p, 0.17, 4, (1, 0.28, 1)) + 0.45 * noise(p, 0.10, 2, (1, 0.14, 1), 3), 0.042)
    schnitte = [((0.0, -1.0, 0), (-0.10, -1, 0.30)), ((0.13, 0.99, 0), (0.25, 1, 0.25)), ((0.45, 0.40, 0.09), (0.72, 0.60, 0.35)), ((-0.17, -0.31, 0.16), (-0.7, 0.3, 0.6))]
    halb = [(lambda o, n: lambda p: (p - o) @ n)(_vec3(o), _unit(_vec3(n))) for o, n in schnitte]; nah = [0.40, 0.40, 0.26, 0.20]
    for h, (o, _), k in zip(halb, schnitte, nah): ast = cut(ast, (lambda h, o, k: lambda p: np.maximum(-h(p), np.sqrt(((p - _vec3(o)) ** 2).sum(1)) - k))(h, o, k))
    def stirn(p): return np.max([np.clip((h(p) + 0.012) / 0.008, 0, 1) * (np.sqrt(((p - _vec3(o)) ** 2).sum(1)) < k) for h, (o, _), k in zip(halb, schnitte, nah)], 0)
    furchen = maser(1, 0.075, 2); rinde = mit(RINDE, grain_by=0.75, labs=Material(["#1a1114", "#46302a", "#7d5f48", "#ae9070", "#e2d0aa"]).labs, second=HOLZ_GESCHNITZT.labs, where=stirn, grain=lambda p: np.where(stirn(p) > 0.5, 0.75, furchen(p)))
    return [(near(ast, (0, -0.9, 0), (0.1, 0.9, 0), 0.62), rinde)], "werkzeug"


STROH = [Material(c, gloss=0.10, tight=12, grain=maser(1, 0.06), grain_by=0.25, edge=0.55) for c in (["#3c2712", "#8a6527", "#c29a48", "#e6c878", "#fbeab4"], ["#432c14", "#9d7731", "#d6b460", "#f3da94", "#fff4cc"], ["#4d3417", "#ad8639", "#e6c877", "#fbe8ad", "#fffadf"])]


def stalks(ways, radii, low, high):
    """Viele aufrechte Halme auf einmal, jeder unten und oben gerade abgeschnitten. Gemessen wird in der Höhe des Punktes, quer zur Neigung des Halms: zehnmal so schnell wie tube() für jeden."""
    y = np.linspace(-1.2, 1.2, 49); centre = np.array([[np.interp(y, w[:, 1], w[:, k]) for k in (0, 2)] for w in ways]); lean = np.gradient(centre, y[1] - y[0], axis=2); lean /= np.sqrt(1 + (lean ** 2).sum(1, keepdims=True))
    table = np.concatenate([centre, lean], 1).transpose(2, 1, 0).astype(F); r, low, high = (np.array(v, F) for v in (radii, low, high))
    def part(p):
        s = np.clip((p[:, 1] + 1.2) * 20, 0, 47.99); i = s.astype(int); t = (s - i).astype(F)[:, None, None]; c = table[i] * (1 - t) + table[i + 1] * t; x, z = p[:, :1] - c[:, 0], p[:, 2:] - c[:, 1]
        return np.maximum(np.sqrt(np.maximum(x * x + z * z - (x * c[:, 2] + z * c[:, 3]) ** 2, 0)) - r, np.maximum(p[:, 1:2] - high, low - p[:, 1:2])).min(1)
    return lambda p: np.concatenate([part(q) for q in np.array_split(p, len(p) // 20000 + 1)])


def straw():
    """Bündel Stroh, in der Mitte mit einem gedrehten Halm gebunden: oben und unten spreizen sich die Halme verschieden weit, glatt abgeschnitten. Ohne Ähren, sonst läse man Getreide."""
    r = np.random.default_rng(21); halme = [[], [], []]; n = 46
    for i in range(n):
        w = i * 2.399963; k = np.sqrt((i + 0.5) / n); quer = np.array((np.cos(w), np.sin(w) * 0.62)) * k; oben, unten = quer * r.uniform(0.50, 0.66), quer * r.uniform(0.42, 0.56); mitte = quer * 0.205; l1, l2 = r.uniform(0.84, 1.10), r.uniform(0.80, 1.06)
        l = curve([(unten[0], -l2, unten[1]), (unten[0] * 0.60, -0.46, unten[1] * 0.60), (mitte[0], 0.0, mitte[1]), (oben[0] * 0.60, 0.46, oben[1] * 0.60), (oben[0], l1, oben[1])], False, 4); halme[i % 3].append((l, r.uniform(0.036, 0.048), -l2 + 0.02, l1 - 0.02))
    kern = melt(0.06, rod((0, -0.55, 0), (0, 0, 0), 0.17, 0.14), rod((0, 0, 0), (0, 0.55, 0), 0.14, 0.18)); taille = cylinder((0, -0.14, 0), (0, 0.14, 0), 0.225, 0.225)
    band = near(lash(taille, (0, 0.0, 0), (0.10, 1, 0.05), 0.066, 2, strands=9, seed=4), (0, 0, 0), radius=0.42); enden = [near(tube(curve(p, False, 5), np.linspace(0.046, 0.028, 16)), p[0], p[-1], 0.25) for p in ([(0.10, 0.02, 0.25), (0.26, 0.10, 0.33), (0.42, 0.06, 0.36), (0.54, -0.07, 0.36)], [(0.10, 0.00, 0.25), (0.22, -0.10, 0.34), (0.27, -0.26, 0.38), (0.25, -0.40, 0.38)])]
    return [(near(kern, (0, -0.6, 0), (0, 0.6, 0), 0.34), mit(STROH[0], grain=maser(1, 0.05, 3), grain_by=0.7))] + [(stalks(*zip(*h)), m) for h, m in zip(halme, STROH)] + [(union(band, ball((0.12, 0.01, 0.26), 0.080), *enden), mit(STROH[2], grain=maser(0, 0.05)))], "werkzeug"


def copper_ore():
    """Dunkler Bruchstein, links oben quillt ein dicker Kupferklumpen über den Rand, von ihm läuft eine Ader nach rechts durch den Fels. Grünspan deckt einzelne Bruchflächen ganz."""
    fels = scholle(11, (0.88, 0.84, 0.76), [((0.35, 0.9, 0.35), 0.16), ((0.9, 0.35, 0.45), 0.13)], [[(-0.12, -0.36), (-0.05, -0.52), (-0.10, -0.70)]])
    ader = Strokes([curve([(-0.35, 0.24), (0.02, 0.10), (0.30, 0.10), (0.56, -0.10), (0.80, -0.12), (1.05, -0.30)], False, 6)])
    band = lambda p: np.where(p[:, 2] > -0.2, np.maximum(fels(p) - 0.022, ader(p[:, 0], p[:, 1]) - 0.105 + 0.13 * (facets(p, 0.15, 3) - 0.5) + 0.035 * stufe(p[:, 0], 0.2, 1.0)), 0.3) * 0.8
    klumpen = stecken(fels, knolle, [((-0.46, 0.66, 0.70), 0.50), ((-0.10, -0.22, 1.0), 0.30), ((-0.42, -0.42, 0.90), 0.21)], 19, 0.10)
    kupfer = melt(0.05, klumpen, near(band, (-0.30, 0.22, 0.55), (1.0, -0.26, 0.40), 0.55, 0.2)); flecken_ = [malfleck(e) for e in ([(-0.56, 0.52), (-0.42, 0.58), (-0.27, 0.65), (-0.26, 0.51), (-0.29, 0.42), (-0.35, 0.27), (-0.46, 0.31), (-0.53, 0.42)],
        [(0.13, -0.14), (0.26, -0.14), (0.33, -0.19), (0.34, -0.27), (0.39, -0.30), (0.40, -0.25), (0.51, -0.34), (0.50, -0.45), (0.35, -0.42), (0.22, -0.37), (0.19, -0.26)])]; belag = lambda p: np.maximum(*[f(p) for f in flecken_])
    erz = mit(KUPFER, gloss=0.25, metal=0.40, labs=Material(["#280c12", "#7a2c1a", "#c65f2b", "#ee955a", "#ffc48c"]).labs, second=Material(["#0c3236", "#1d6a62", "#3fa68c", "#7fd2b0", "#d0f5dc"]).labs, where=belag)
    return [(fels, ERZFELS), (kupfer, erz)], "brocken"


def niere(ort, n, gross, seed):
    """Runde Knolle: eine dicke Kugel, leicht beulig, an der Seite wächst eine zweite kleine heraus."""
    r = np.random.default_rng(seed); n = _unit(_vec3(n)); a = _unit(np.cross(n, _vec3((0.3, 0.9, 0.2)))); b = np.cross(n, a); w = r.random() * 6.3; s = gross * r.uniform(0.44, 0.56); o = _vec3(ort)
    return uneven(melt(gross * 0.14, ball(o, gross * _vec3(r.uniform(0.90, 1.0, 3))), ball(o + (a * np.cos(w) + b * np.sin(w)) * gross * 0.86 + n * gross * 0.15, s)), lambda p: waves(p, gross * 0.75, seed), gross * 0.075)


def tin_ore():
    """Dunkler Brocken voller dicker, runder, silbrig glänzender Zinnknollen, zwei ragen über den Rand."""
    fels = scholle(7, (0.86, 0.76, 0.74), [((0.9, 0.2, 0.45), 0.15)], [[(0.22, -0.20), (0.34, -0.38), (0.28, -0.58)]])
    erz = stecken(fels, niere, [((-0.30, 0.80, 0.55), 0.37), ((-0.80, -0.10, 0.70), 0.27), ((0.18, 0.05, 1.0), 0.24), ((0.62, 0.62, 0.55), 0.20), ((-0.22, -0.55, 0.90), 0.16)], 3, -0.12)
    return [(fels, ZINNFELS), (erz, ZINNWEISS)], "brocken"


def iron_ore():
    """Blutroter Brocken, in dem zwei große, kantige Eisenbrocken mit kaltem Glanz stecken: einer ragt oben über den Rand, einer sitzt links vorn. Bänder und viele kleine Stücke zerfallen klein zu Grau."""
    fels = scholle(7, (0.90, 0.76, 0.76), [((-0.9, 0.2, 0.4), 0.14)], flaechen=12, schalen=14)
    def klotz(richtung, gross, seed, flaechen, lang, neben, heraus):  # ein großes Stück, daran ein kleines
        form = lambda ort, n, g, _: melt(g * 0.05, bruchstein(ort, (g * lang, g * 0.92, g * 0.95), seed, flaechen, g * 0.055, 12, 0, 3, 0.08), bruchstein(ort + _vec3(neben), (g * 0.42, g * 0.36, g * 0.40), seed + 7, 10, g * 0.05, 9, 0, 0))
        return stecken(fels, form, [(richtung, gross)], heraus=heraus)
    erz = union(klotz((0.42, 0.78, 0.50), 0.47, 775, 15, 1.15, (0.36, -0.02, -0.10), 0.06), klotz((-0.22, -0.22, 0.95), 0.40, 496, 20, 1.0, (0.04, -0.32, -0.03), 0.0))
    return [(fels, BLUTFELS), (erz, EISENERZ)], "brocken"


def crystal():
    """Fünf Kristalle: der große nach rechts gekippt mit schiefer Spitze, links ein zweiter, rechts nur kleine. Etwas Stein am Fuß."""
    k = [((-0.02, -0.72, 0), (0.30, 1.10, 0.02), 0.285, 1.9, 0.9, 11), ((-0.22, -0.70, 0.10), (-0.62, 0.55, 0.20), 0.215, 1.6, 0.7, 4), ((0.28, -0.70, 0.10), (0.78, 0.10, 0.22), 0.165, 1.5, 0.6, 2),
         ((0.02, -0.72, 0.30), (0.10, -0.05, 0.62), 0.145, 1.5, 0.6, 3), ((-0.40, -0.72, 0.25), (-0.86, -0.28, 0.46), 0.12, 1.4, 0.5, 5)]
    kristalle = union(*[prisma(a, b, d, s * 0.4 + 0.2, sp, sch, seed=s) for a, b, d, sp, sch, s in k])
    unten = scholle(9, (0.80, 0.30, 0.58), flaechen=13, schalen=8); streif = mit(STEIN_DUNKEL, second=Material(["#0d1c38", "#1c4a72", "#3c86ac", "#7cc6dc", "#d8f6fa"]).labs, where=lambda p: 0.75 * stufe(p[:, 1], -0.70, -0.52) * stufe(np.abs(p[:, 0]), 0.85, 0.35))
    return [(kristalle, KRISTALL), (move(unten, (0, -0.80, 0.10)), streif)], "brocken", dict(leuchtet="#4fd2ff", fuelle=0.84, licht=(0,))


def sulfur():
    """Zitronengelbe, krümelige Kruste auf einem flachen Stein, daraus ragen kurze Kristalle. Matt, Schatten grünlich, gelber Staub auf dem Fels: sonst hält man ihn für Gold."""
    stein = near(move(scholle(12, (0.90, 0.42, 0.66), flaechen=12, schalen=8), (0.02, -0.38, 0)), (0.02, -0.38, 0), radius=1.05)
    grund = melt(0.05, *[bruchstein(o, k, s, 10, 0.03, 8, 0, 5) for o, k, s in [((-0.28, 0.02, 0.14), (0.48, 0.24, 0.42), 1), ((0.40, -0.02, 0.10), (0.36, 0.20, 0.36), 2), ((0.05, -0.20, 0.44), (0.24, 0.12, 0.20), 13), ((-0.60, -0.16, 0.40), (0.20, 0.22, 0.20), 4)]])
    spitzen = [((-0.14, 0.0, 0.0), (-0.24, 1.10, 0.0), 0.155), ((0.02, 0.0, 0.06), (0.24, 0.84, 0.10), 0.125), ((-0.30, 0.0, 0.10), (-0.70, 0.78, 0.18), 0.125), ((0.46, -0.02, 0.10), (0.84, 0.52, 0.20), 0.125), ((0.36, 0, 0.16), (0.50, 0.44, 0.30), 0.085)]
    kristalle = union(*[prisma(a, b, d, i * 0.7, 1.8, 0.7, 0.020, i + 3) for i, (a, b, d) in enumerate(spitzen)])
    r = np.random.default_rng(9); zahl = 26; w = np.concatenate([r.normal(-0.55, 0.35, 11), r.normal(0.42, 0.40, 15)]); o, n, _ = _auftreffen(union(stein, grund), np.stack([np.sin(w), r.uniform(0.00, 0.52, zahl), np.cos(w)], 1), (0.02, -0.38, 0)); g = 0.030 + 0.075 * r.random(zahl) ** 2.2
    krume = near(koerner(o + n * g[:, None] * 0.15, g, 1), (0.02, -0.38, 0), radius=1.12)
    staub = lambda p: 0.75 * stufe(0.13 - grund(p) + 0.16 * (noise(p, 0.06, 2, seed=2) - 0.5), 0.0, 0.10)
    return [(stein, mit(STEIN_DUNKEL, second=np.maximum(SCHWEFEL.labs, SCHWEFEL.labs[1]), where=staub)), (near(union(uneven(grund, lambda p: facets(p, 0.20, 3), 0.018), krume), (0, 0.0, 0.1), radius=1.2), mit(SCHWEFEL, labs=SCHWEFEL.labs - (0.02, 0, 0))),
            (near(kristalle, (0.05, 0.45, 0.1), radius=0.95), mit(SCHWEFEL, labs=SCHWEFEL.labs + (0.035, 0, 0)))], "brocken"  # Kristalle heller als die Kruste, sonst verschwimmen sie im Kleinen


def gunpowder():
    """Offener Leinenbeutel, zum Betrachter gekippt: Das schwarze Pulver steht als glatte Kuppe über dem Rand, darin steckt ein Messbecher aus Messing mit Holzgriff, davor liegt ein Häufchen. Feines Korn: Grobe Brocken liest man als Kohle."""
    profil = curve([(0.0, -0.80), (0.50, -0.80), (0.72, -0.62), (0.78, -0.25), (0.68, 0.10), (0.56, 0.30), (0.60, 0.44), (0.0, 0.44)], False, 12); profil[:, 0] = np.maximum(profil[:, 0], 0)
    falten = lambda p: 0.55 * waves(p, 0.42, 3) + 0.45 * (0.5 + 0.5 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * 9 + 1.5 * np.sin(p[:, 1] * 3))) * stufe(p[:, 1], -0.35, 0.25)
    sack = cut(uneven(drehteil(profil), falten, 0.045), ball((0, 0.62, 0), (0.58, 0.42, 0.58)))
    wulst = uneven(lambda p: ring((0, 0.44, 0), (0.05, 1, 0.03), 0.59, 0.095)(p * _vec3((1, 0.85, 1)) + _vec3((0, 0.066, 0))), lambda p: waves(p, 0.30, 5), 0.030)
    schnur = lash(sack, (0, 0.205, 0), (0.08, 1, 0.05), 0.045, 2, strands=34, wobble=0.15, seed=3)
    enden = rope(curve([(0.30, 0.20, 0.56), (0.36, 0.08, 0.66), (0.30, -0.08, 0.72), (0.36, -0.24, 0.75)], False, 4), 0.042, 9)
    korn = lambda p: 0.4 * waves(p, 0.35, 2) + 0.6 * (1 - dents(p, 0.032, 4))
    def haufen(x, y, z, breit, h, rund, weit):  # Glockenform: runde Kuppe, flach auslaufender Fuß, feine Rieselspuren. Einen spitzen glatten Kegel liest man klein als Hut.
        def f(p):
            u, v = p[:, 0] - x, p[:, 2] - z; d = np.sqrt(u * u + v * v); w = np.arctan2(v, u); rinnen = 0.022 * np.sin(w * 9 + 1.7 * np.sin(w * 2 + x)) * stufe(d, 0.05, 0.30)
            return np.maximum((p[:, 1] - y - h * np.exp(-(d / breit) ** rund) - rinnen) * 0.62, np.maximum(y - p[:, 1], d - weit))
        return near(uneven(f, korn, 0.013), (x, y + h * 0.35, z), radius=max(weit, h) + 0.08)
    m, hoch = _vec3((0.36, 0.72, 0.30)), _unit(_vec3((-0.22, 0.95, 0.16))); rohr = lambda u, o, r, r2: cylinder(m + hoch * u, m + hoch * o, r, r2, 0.015)
    becher = near(union(cut(rohr(-0.20, 0.12, 0.145, 0.165), rohr(-0.12, 0.40, 0.12, 0.14)), ring(m + hoch * 0.115, hoch, 0.155, 0.028), rod(m + (0.13, 0.04, -0.01), m + (0.26, 0.16, -0.05), 0.045)), m, radius=0.40)
    griff_ = near(union(cylinder(m + (0.22, 0.12, -0.04), m + (0.50, 0.40, -0.14), 0.055, 0.068, 0.02), ball(m + (0.525, 0.425, -0.15), 0.09)), m + (0.38, 0.28, -0.09), radius=0.34)
    pulver = union(haufen(-0.05, 0.36, 0, 0.43, 0.66, 2.3, 0.56), haufen(-0.72, -0.86, 0.42, 0.34, 0.46, 1.7, 0.58), near(uneven(union(rohr(-0.12, 0.09, 0.125, 0.140), ball(m + hoch * 0.09, 0.128)), korn, 0.010), m, radius=0.30))
    schwarz = mit(PULVER, labs=Material(["#08080c", "#14151b", "#2a2c34", "#565a63", "#a0a4aa"]).labs, grain=None, gloss=0, edge=0.35)
    return [(near(sack, (0, -0.15, 0), radius=0.95), LEINEN), (near(wulst, (0, 0.44, 0), radius=0.80), LEINEN), (near(union(schnur, enden), (0, 0.08, 0.2), radius=0.90), SCHNUR), (pulver, schwarz), (becher, MESSING), (griff_, HOLZ_DUNKEL)], "behaelter", dict(dreh=dict(pitch=26))


def bronze():
    """Zwei gegossene Barren über Kreuz: alle Kanten rund, oben die flache Gussmulde. Rotbraun mit warmem Glanz; Eisen daneben ist kantig und glatt."""
    lage = [(52, (-0.02, -0.27, 0.0)), (-20, (0.0, 0.21, 0.0))]; klotz = box((0, 0, 0), (0.92, 0.23, 0.335), 0.10); mulde = ball((0, 0.665, 0), (1.42, 0.48, 0.50)); teile = []
    def laib(p): q = p.copy(); q[:, 0] = p[:, 0] + np.clip(p[:, 0] * 4, -1, 1) * 0.30 * p[:, 1]; q[:, 2] = p[:, 2] + np.clip(p[:, 2] * 8, -1, 1) * 0.30 * p[:, 1]; return klotz(q) * 0.85  # unten breiter als oben
    form = uneven(lambda p: -melt(0.03, lambda q: -laib(q), mulde)(p), lambda p: waves(p, 0.5, 3), 0.012)  # weich ausgeschnitten: gegossen, nicht gefräst
    oben = move(turn(form, yaw=lage[1][0]), lage[1][1])
    for i, (dreh, ort) in enumerate(lage):
        m = matrix(yaw=dreh); o = _vec3(ort); seite = _vec3([(0, 0.30, 1), (1, 0.30, 0)][i]); weit = (0.34, 0.92)[i]  # was nach rechts vorn schaut, bleibt dunkel
        def ton(p, m=m, o=o, i=i, seite=seite, weit=weit): q = (p - o) @ m; return 0.54 + 0.38 * stufe(np.abs(q[:, 0] + 0.35 * q[:, 2] - (-0.52, 0.46)[i]), 0.17, 0.07) * stufe(q[:, 1], 0.08, 0.20) + 0.20 * (waves(q, 0.42, 4) - 0.5) - 0.30 * stufe(-mulde(q), 0.0, 0.03) - 0.50 * stufe(q @ seite, weit - 0.12, weit - 0.02)
        teile.append((oben if i else move(turn(form, yaw=dreh), ort), mit(BRONZE, labs=Material(["#2c0f0b", "#70371a", "#b8743c", "#ecb574", "#fff3d6"]).labs, metal=0.55, gloss=0.35, tight=30, grain=ton, grain_by=0.50, second=None, where=None)))
    return teile, "brocken", dict(dreh=dict(pitch=27))


def iron():
    """Zwei geschmiedete Barren über Kreuz: gerade Kanten, helle Fasen, ein Ton je Fläche, schwarze Fuge dazwischen."""
    lage = [(58, (0.0, -0.26, 0.0)), (-32, (0.0, 0.20, 0.0))]; form = barren((0.92, 0.215, 0.31), 0.30, 0.040); teile = []
    oben = move(turn(form, yaw=lage[1][0]), lage[1][1])
    for i, (dreh, ort) in enumerate(lage):
        m = matrix(yaw=dreh); o = _vec3(ort); seite = _vec3([(0, 0.30, 1), (1, 0.30, 0)][i]); weit = (0.31, 0.92)[i]  # die Seite, die nach rechts vorn schaut, bleibt dunkel
        def glanz(p, m=m, o=o, i=i, seite=seite, weit=weit):
            q = (p - o) @ m; streif = stufe(np.abs(q[:, 0] + 0.35 * q[:, 2] - (-0.50, 0.50)[i]), 0.09, 0.05) * (q[:, 1] > 0.19); return 0.5 + 0.5 * streif - 0.62 * stufe(q @ seite, weit - 0.025, weit - 0.010)
        fuge = (lambda p: 0.95 * stufe(oben(p), 0.085, 0.050)) if i == 0 else (lambda p: np.zeros(len(p)))
        teile.append((oben if i else move(turn(form, yaw=dreh), ort), mit(EISEN, labs=Material(["#0d111b", "#2a3242", "#5d687a", "#a3aeb9", "#eef1f0"]).labs, metal=0.45, gloss=0.2, edge=1.1, grain=glanz, grain_by=0.45, second=Material(["#04050a", "#080a11", "#0e121b", "#161b26", "#202733"]).labs, where=fuge)))
    return teile, "brocken", dict(dreh=dict(pitch=27))


def mana():
    """Violetter Flammentropfen, der frei über einer kleinen Messingschale mit drei Krallen schwebt und sie anleuchtet."""
    def flamme(dick, hoch, bogen):  # unten Kugel, oben spitz auslaufend und gebogen; als glatte Formel, sonst sieht man Ringe
        def f(p):
            y = np.clip(p[:, 1] / hoch, 0, 1); x = p[:, 0] - bogen * y * (y * 1.6 - 0.75 * np.sin(y * 3.1)); quer = np.sqrt(x * x + p[:, 2] ** 2)
            return 0.75 * np.where(p[:, 1] < 0, np.sqrt(quer ** 2 + p[:, 1] ** 2) - dick, np.maximum(quer - dick * (1 - y * y) ** 1.35, p[:, 1] - hoch))
        return f
    tropfen = move(flamme(0.60, 1.20, 0.36), (0, 0.18, 0))
    schale = drehteil([(0, -1.04), (0.46, -1.04), (0.50, -0.95), (0.32, -0.90), (0.36, -0.85), (0.70, -0.74), (0.78, -0.62), (0.72, -0.60), (0.42, -0.72), (0.0, -0.76)])
    def kralle(p):  # als glatte Formel gebogen, damit der Glanz nicht zackt
        t = np.clip((p[:, 1] + 0.70) / 0.72, 0, 1); return 0.7 * np.sqrt((p[:, 0] - 0.66 - 0.19 * np.sin(t * 2.75)) ** 2 + np.maximum(np.abs(p[:, 1] + 0.34) - 0.36, 0) ** 2 + p[:, 2] ** 2) - 0.7 * (0.115 - 0.065 * t)
    krallen = turn(around(kralle, 3), yaw=-34); mitte = _vec3((0.0, 0.08, 0.0))
    kern = lambda p: stufe(np.sqrt(((p - mitte) ** 2 * _vec3((1, 0.4, 0))).sum(1)), 0.38, 0.05)
    glut = mit(MANA, metal=0.0, grain=lambda p: 0.16 + 1.15 * kern(p) + 0.18 * (waves(p * _vec3((1, 0.5, 1)), 0.4, 3) - 0.5), grain_by=0.95)
    licht = lambda p: 0.8 * stufe(np.sqrt(((p - mitte) ** 2).sum(1)), 0.95, 0.66)
    return [(tropfen, glut), (union(schale, krallen), mit(MESSING, metal=0.45, labs=Material(["#28130b", "#774813", "#c98f2f", "#f4d078", "#fff8e0"]).labs, second=Material(["#2a1158", "#5a2fb0", "#a06cf0", "#dcb8ff", "#fff4ff"]).labs, where=licht))], "behaelter", dict(leuchtet="#a45cff", fuelle=0.84, licht=(0,))


def flame():
    """Weiße Flammenwolke für den Effekt: weich auslaufend, unten dicht, oben zerzaust. Farbe überall Weiß, alles steckt in der Durchsicht."""
    x, y = ebene(128, 4); feld_ = lambda u, v, g, s, r: weich(noise(np.stack([u, v, 0 * u], -1).reshape(-1, 3).astype(F), g, 2, seed=s).reshape(x.shape), r)
    hoch = np.clip((y + 0.7) / 1.4, 0, 1); u = x + (feld_(x, y * 0.6, 0.50, 7, 9) - 0.5) * (0.05 + 0.45 * hoch); v = y + (feld_(x, y * 0.6, 0.50, 13, 9) - 0.5) * 0.26 * hoch
    d = zungen([[(0.00, -0.42, 0.40), (0.06, -0.10, 0.36), (-0.03, 0.20, 0.25), (0.00, 0.48, 0.13), (0.10, 0.82, 0.01)], [(-0.20, -0.30, 0.28), (-0.33, 0.00, 0.17), (-0.31, 0.18, 0.09), (-0.37, 0.36, 0.01)], [(0.20, -0.10, 0.22), (0.27, 0.16, 0.13), (0.23, 0.34, 0.07), (0.30, 0.54, 0.01)]], u, v, 0.20)
    streif = feld_(u * 1.3, v * 0.45, 0.24, 5, 5) - 0.5; dicht = -d + streif * (0.16 + 0.14 * hoch)
    a = 0.50 * stufe(dicht, -0.12, 0.12) + 0.50 * stufe(dicht, 0.00, 0.30); a = a * stufe(1 - np.maximum(np.abs(x), np.abs(y)), 0.02, 0.16); a = np.clip(a, 0, 1).reshape(128, 4, 128, 4).mean((1, 3))
    return Image.fromarray(np.concatenate([np.full((128, 128, 3), 255), a[..., None] * 255 + 0.5], -1).astype(np.uint8), "RGBA")


def glas_aus(zutat):
    """Bild für ein Rezept: hinten das Glas, vorn links liegt groß, woraus es gemacht wird. Zwei Rezepte ergeben dasselbe Glas, in der Liste sähen sie sonst gleich aus."""
    lade = lambda n, g: Image.open(os.path.join(ZIEL, "items", n + ".png")).convert("RGBA").resize((g, g), Image.LANCZOS); b = Image.new("RGBA", (256, 256)); b.alpha_composite(lade("glass", 212), (42, 2)); vorn = Image.new("RGBA", (256, 256)); vorn.alpha_composite(lade(zutat, 142), (2, 112))
    rand = vorn.getchannel("A").point(lambda v: 255 if v > 140 else 0).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.2)); b.alpha_composite(Image.merge("RGBA", [Image.new("L", b.size, k) for k in (28, 18, 20)] + [rand])); b.alpha_composite(vorn); return b


REZEPTE = {"glass_sand": "sand", "glass_flint": "flint"}
ALLE_ROH = ["flint", "planks", "stick", "straw", "copper_ore", "tin_ore", "iron_ore", "crystal", "sulfur", "gunpowder", "bronze", "iron", "mana"]


def mache(name, size=256, aa=3, ziel=None):
    """Ein Bild rechnen. Leuchtet etwas (licht = Nummern der leuchtenden Teile), kommt der Schein nur von dort und der Schlagschatten fällt weg."""
    modell, art, *mehr = globals()[name](); o = dict(mehr[0]) if mehr else {}; licht, farbe = o.pop("licht", None), o.pop("leuchtet", None)
    out = bild(modell, art, None, size, aa, schatten=0 if licht else 0.35, **o)
    if licht:
        k = KAMERA[art]; hell = photo([teil for i, teil in enumerate(modell) if i in licht], None, size, outline=0, shadow=0, aa=1, **k, **einpassen(modell, k, o.get("fuelle", FUELLE)))
        a = np.asarray(out, float) / 255; n = size; u = np.abs(np.arange(n) / (n - 1) * 2 - 1); rand = 1 - stufe(np.maximum(u[:, None], u), 0.86, 1.0)
        hof = np.clip(weich(np.asarray(hell, float)[..., 3] / 255, n * 0.030) * 1.5, 0, 1) ** 1.4 * 0.38 * rand; d = a[..., 3:]; h = hof[..., None] * (1 - d); g = d + h
        out = Image.fromarray((np.concatenate([(a[..., :3] * d + np.array(rgb(farbe)) * h) / np.maximum(g, 1e-6), g], -1) * 255 + 0.5).astype(np.uint8), "RGBA")
    if ziel: os.makedirs(os.path.dirname(ziel), exist_ok=True); out.save(ziel, optimize=True)
    return out


def erzprobe(ziel, namen, k=6):
    """Verwechslungsprobe: verwandte Bilder in echten 24 Bildpunkten nebeneinander, farbig und grau, k-fach vergrößert."""
    b = Image.new("RGB", (28 * len(namen), 56), FELD)
    for i, n in enumerate(namen):
        c = (Image.open(n) if os.path.exists(n) else Image.open(os.path.join(ZIEL, "items", n + ".png"))).convert("RGBA").resize((24, 24), Image.BOX); b.paste(c, (28 * i + 2, 2), c)
    b.paste(b.crop((0, 0, b.width, 28)).convert("L").convert("RGB"), (0, 28)); b.resize((b.width * k, 56 * k), Image.NEAREST).save(ziel)


if __name__ == "__main__":
    namen = [a for a in sys.argv[1:] if a != "--vor"] or ALLE_ROH + ["flame", *REZEPTE]; vor = "--vor" in sys.argv; anfang = time.time()
    wohin = lambda n: os.path.join(PROBE if vor else ZIEL, "effects" if n == "flame" else "items", n + ".png")
    for n in namen:
        if n in REZEPTE: glas_aus(REZEPTE[n]).save(wohin(n), optimize=True)
        elif n == "flame": os.makedirs(os.path.dirname(wohin(n)), exist_ok=True); flame().save(wohin(n), optimize=True)
        else: mache(n, 128 if vor else 256, 1 if vor else 3, wohin(n))
    print(f"zusammen {time.time() - anfang:.0f} s")
    if vor or len(sys.argv) == 1: blatt(os.path.join(PROBE, "blatt_rohstoffe.png"), [wohin(n) for n in namen], min(4, len(namen)), 400 if vor else 512)
