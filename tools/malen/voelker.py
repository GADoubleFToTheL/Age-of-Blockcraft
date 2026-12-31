"""Woran man die drei Gegner-Völker erkennt: Aufsteckteile für ihre Leute. Welche Figur welches Teil trägt, steht in data/ai.json unter "nations".

Jedes Volk hat eine eigene Form, die schon als schwarzer Schatten genügt, auch 40 Bildpunkte hoch in der Karte und von jeder Seite:
  Eberleute    ein U: zwei Hauer steigen neben dem Kopf aus einem Eberfell auf, das als dicke Rolle um Schultern und Rücken liegt und vorn offen ist, über den Rücken läuft ein Borstenkamm. Schwer (pelt), schmal für Schützen und Ritter (roll), klein für die Röcke der Pulverzeit (trim)
  Falkenleute  ein V: zwei Schwingen aus langen Federn hinter den Schultern, zwischen ihnen bleibt der Kopf frei
  Köhlerleute  ein A: Haube mit First, enger dicker Lederkragen, ein Umhang, der unten weit ausschwingt, die Säume glühen
Die Teile sitzen an Hals, Schulter und Rücken. Helm, Hut, Krone und Waffe bleiben frei, daran erkennt man Rang und Waffe.

python3 voelker.py [boar falcon charcoal]   malt die Teile nach assets/units/nations/, je Volk ein Bild
python3 voelker.py --probe boar             klein und schnell nach $AOB_ARBEIT/malen/voelker/, dazu je Teil ein Blatt zum Ansehen
"""
import sys, time
from figuren import *
from huellen import _bild, _glb, _netz, _stoff, _unit
from zimmerei import weich

GRUND = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."))
HALS = 1.2  # so hoch sitzt der Kopf über dem Gelenk des Rumpfs

BORSTEN = ["#1b1113", "#38251f", "#5b4033", "#83624a", "#b89471"]
KEILER = ["#1f1513", "#3f2b22", "#684b39", "#937153", "#dcc49c"]  # Fell der Eberleute: mittleres Braun mit hellen Spitzen, weniger rot als jeder Bart. Zu hell wäre es Schafwolle und überstrahlte das Rot
HAUER = werk(["#6d4f3a", "#b0946f", "#e2cda2", "#f8ecca", "#fffdf0"], gloss=0.22, tight=14, grain=flecken(0.12, 0.03), grain_by=0.14, edge=0.4)
FEDERFORM = ((0.0, 0.20), (0.10, 0.52), (0.42, 1.0), (0.78, 0.94), (0.92, 0.62), (1.0, 0.12))
FEDERHELL = ["#5a4132", "#a18463", "#dcc29a", "#f6e6c4", "#fffaea"]
FEDERDUNKEL = ["#150e12", "#30221f", "#523d31", "#78593f", "#a4855f"]
RUSS = ["#0b0810", "#1a131a", "#2e2325", "#4d3b35", "#7c6251"]
ASCHE = ["#2c292d", "#5c5755", "#928b85", "#c2bab0", "#ebe4d8"]
FUTTER = werk(["#54382b", "#7c563f", "#a57b57", "#c9a077", "#e8cda4"], gloss=0.08, grain=flecken(0.30, 0.05), grain_by=0.30, edge=0.5)  # rohes Leder; fängt hell an, denn nach unten malt die Werkbank fast nur den dunkelsten Ton


# --- Bausteine --------------------------------------------------------------------------------------------------------

def strang(linie, radien):
    """Runder Strang durch viele Punkte, in einem Zug gerechnet (viel schneller als tube). Ergibt (Teil, Stelle), Stelle(p) = Anteil des Wegs 0..1."""
    l = np.asarray(linie, F); a, b = l[:-1], l[1:] - l[:-1]; bb = (b * b).sum(1); r = np.asarray(radien, F); n = len(b); merk = [None, None]
    def beide(p):
        if merk[0] is not p:
            h = np.clip(((p[:, None] - a) * b).sum(-1) / bb, 0, 1); d = np.sqrt(((p[:, None] - a - h[..., None] * b) ** 2).sum(-1)) - r[:-1] - (r[1:] - r[:-1]) * h; i = d.argmin(1); z = np.arange(len(p)); merk[0], merk[1] = p, (d[z, i], (i + h[z, i]) / n)
        return merk[1]
    return (lambda p: beide(p)[0]), (lambda p: beide(p)[1])


def rohr(g, linie, radien, stoff, teil, ecke=1, unten=False):
    """Gebogenes rundes Rohr entlang einer Linie."""
    n = len(linie); r = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(radien)), radien); g.huelle([(i / (n - 1), r[i], r[i], 0.9 * r[i]) for i in range(n)], ecke=ecke, biegen=Bahn(linie), unten=unten); g.form(teil, stoff)


def fallen(hinten, vorn, y0):
    """Ein Kragen hängt hinten tiefer als vorn, und sein Halsausschnitt senkt sich vorn unter das Kinn. y0 = Höhe des Halses. k = -1 macht es rückgängig.
    Unter dem Kinn eine Mulde, damit das Halstuch der Figur frei liegt: Sonst sticht beim Vorbeugen nur dessen Vorderkante heraus, als loses Rechteck."""
    def f(p, k=1):
        z = p[..., 2]; mulde = 0.15 * np.clip((0.50 - np.abs(p[..., 0])) / 0.15, 0, 1) * np.clip(np.minimum((z - 0.05) / 0.20, (0.42 - z) / 0.06), 0, 1); y = p[..., 1] + (mulde if k < 0 else 0)
        d = hinten * np.clip(-z / 0.6, 0, 1.2) * np.clip((y0 + 0.05 - y) / 0.35, 0, 1) + vorn * np.clip((z - 0.05) / 0.35, 0, 1) * np.clip((y - y0 + 0.16) / 0.26, 0, 1) + mulde
        return p - np.stack([0 * d, k * d, 0 * d], -1).astype(np.asarray(p).dtype)
    return f


# --- Eberleute --------------------------------------------------------------------------------------------------------

def hauer(g, punkte, dick, s, reif=0.17):
    """Ein Eberzahn, nach oben geschwungen: am Grund bräunlich, die Spitze dunkel, sonst hielte man das Paar für eine Mondsichel. Unten eine Fassung aus Leder mit einem Band in der Volksfarbe."""
    bogen = lambda n: weich([(x * s, y, z) for x, y, z in punkte], n); fein = bogen(25); r = [dick * 0.88, dick, dick * 0.96, dick * 0.80, dick * 0.50, 0.012]; rf = np.interp(np.linspace(0, 1, 26), np.linspace(0, 1, 6), r); zahn, wo = strang(fein, rf)
    ringe = lambda q: 0.5 + 0.5 * np.sin(wo(q) * 60 + 3 * noise(q, 0.15, 1, seed=4)) * np.clip(1.2 - wo(q) * 1.6, 0, 1)
    rohr(g, bogen(9), r, mit(HAUER, second=WILDLEDER.labs * [0.62, 0.9, 0.9], where=lambda q: np.maximum(stufe(wo(q), 0.80, 0.94), 0.8 * stufe(-wo(q), -0.36, -0.18))), uneven(zahn, ringe, 0.0035))
    i = int(25 * reif); a = fein[i].astype(F); achse = _unit(fein[i + 1] - fein[i]).astype(F); rm = float(rf[i]) + 0.030
    g.form(common(grow(zahn, 0.022), lambda q: (q - a) @ achse - 0.035), GURT); g.huelle([(-0.055, rm, rm, rm * 0.8), (0.055, rm * 0.97, rm * 0.97, rm * 0.8)], lage=stelle(a, achse)); g.form(strap(grow(zahn, 0.014), a, achse, 0.085, 0.030, 0.008), VOLK)


def kamm(g, linie, aus, laengen, dick=0.095, seed=0, neigung=0.55):
    """Borstenkamm wie auf dem Rücken eines Ebers: viele steife Borsten entlang einer Linie, alle zum Schwanz hin gekämmt, unten dunkel, die Spitzen hell. Ungleich lang, das zackt den Umriss fein. An beiden Enden läuft er flach aus."""
    b = Bahn(linie, aus); n = len(linie); l = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(laengen)), laengen); l *= 1 + np.where(np.arange(n) % 2, 0.15, -0.15) * np.random.default_rng(seed + 9).uniform(0.5, 1.5, n); hoch = max(laengen)
    weg = float(np.sqrt((np.diff(b.p, axis=0) ** 2).sum(1)).sum()); schmal = lambda w: 1 - 0.80 * np.clip(w / hoch, 0, 1)  # nach außen zur Kante hin schmal
    def lehnt(q): q = np.asarray(q, float); x, t, w = q[..., 0], q[..., 1], q[..., 2]; return b(np.stack([x * schmal(w), t + neigung * np.maximum(w, 0) / weg, w], -1))
    g.huelle([(i / (n - 1), dick, l[i] / 2, 0.02, 0, l[i] / 2 - 0.05) for i in range(n)], ecke=0, biegen=lehnt, unten=True)
    z = np.random.default_rng(seed).random((64, 2)).astype(F); lang = lambda t: np.interp(t, np.linspace(0, 1, n), l).astype(F)
    def lage(p): x, t, w = b.zurueck(p); return x, t - neigung * np.maximum(w, 0) / weg, w
    def feld(p):  # dicke Büschel, darin feine Borsten
        x, t, w = lage(p); w = np.clip(w / lang(t), 0, 1); u = t * weg / 0.052 + np.sign(x) * 0.25 + 0.16 * np.sin(w * 3.1 + t * 11) + 8; i = np.floor(u).astype(int) % 64; h = np.abs(np.sin(np.pi * u)) ** 0.7 * (0.55 + 0.45 * z[i, 0]); fein = 0.5 + 0.5 * np.sin(u * 19)
        return h * 0.85 + 0.15 * fein, 0.02 + 0.16 * h + 0.09 * fein + 0.14 * z[i, 1] + 0.66 * w ** 1.8
    def koerper(p): x, t, w = lage(p); return np.maximum(np.abs(x) - dick * schmal(w).astype(F), np.maximum(w - lang(t) + 0.05, -w - 0.05)) * 0.7
    g.form(*zotteln(koerper, feld, 0.012, BORSTEN, 0.90))


def fellstola(g, weg, seed, hell, ringe=34):
    """Ein Eberfell, über die Schultern gelegt und vorn offen wie ein Revers: Zwischen Kinn und Fell bleibt der Hals frei. Rund um den Hals geschlossen sah es von vorn aus wie ein zweiter Vollbart.
    Hinten ist es eine volle Rolle: Flach und gefächert sah es aus wie zwei Flügel.
    weg: linke Hälfte von der Spitze auf der Brust über die Schulter bis zur Mitte des Rückens, je Punkt (x, y, z, halbe Breite, halbe Dicke, Neigung in Grad: 0 = hängt senkrecht, 90 = liegt flach). hell: so viel heller wird das Fell zum Saum hin."""
    l = weich(weg, ringe // 2); q = np.concatenate([l, l[-2::-1] * [-1, 1, 1, 1, 1, 1]]); n = len(q); b = Bahn(q[:, :3], (0, 1, 0)); lang = float(np.sqrt((np.diff(q[:, :3], axis=0) ** 2).sum(1)).sum())
    c, s = np.cos(np.radians(q[:, 5]))[:, None], np.sin(np.radians(q[:, 5]))[:, None]; hin = b.A[:, :, 1]; hals = [0, 1, 0] - hin * hin[:, 1:2]; hals /= np.sqrt((hals ** 2).sum(1, keepdims=True)); weg_ = np.cross(hin, hals); b.A[:, :, 0], b.A[:, :, 2] = c * weg_ + s * hals, c * hals - s * weg_  # x zeigt vom Körper weg, z zum Hals, gemessen an der Senkrechten: Bahn dreht ihre Achsen unterwegs mit, dann lag das Fell hinten flach und sah aus wie Flügel
    franse = np.where(np.arange(n) % 2, 0.30, 0.0) * np.random.default_rng(seed).uniform(0.4, 1.5, n) * q[:, 3]; halb, dick = q[:, 3] + franse / 2, q[:, 4]; bei = lambda t, a: np.interp(t, np.linspace(0, 1, n), a)
    eng = 0.7 * stufe(np.abs(np.linspace(-1, 1, n)), 0.45, 0.80)  # nur vorn läuft der Saum dünn aus
    duenn = lambda t, w: 1 - bei(t, eng) * (1 - np.clip((w + bei(t, halb + franse / 2)) / (1.5 * bei(t, halb)), 0, 1))
    def flach(p): x, t, w = p[..., 0], p[..., 1], p[..., 2]; d = bei(t, dick); return b(np.stack([(x + d) * duenn(t, w) - d, t, w], -1))
    r = g.huelle([(i / (n - 1), dick[i], halb[i], 0.95 * dick[i], 0, -franse[i] / 2) for i in range(n)], ecke=2, biegen=flach, unten=True, dichte=1.3)
    r.hoch = np.median(np.sqrt(((r.V[1:] - r.V[:-1]) ** 2).sum(-1)), 1); r.breit[0] *= 0.25  # Bildpunkte nach der wahren Länge des gebogenen Wegs, dafür wenige auf der Seite zum Körper: Mit der halben Schärfe wurde aus Fell Rinde
    schritt = np.sqrt((np.diff(b.p, axis=0) ** 2).sum(1)); ort = lambda t: [a[i] * (1 - f) + a[i + 1] * f for i in [np.minimum(t.astype(int), n - 2)] for f in [(t - i)[:, None]] for a in (b.p, b.A[:, :, 0], b.A[:, :, 2])]
    def genau(p):  # Umkehrung von b. Bahn.zurueck nimmt die Drehung des nächsten Stücks: Am Saum läge das Fell damit bis zu 10 cm neben seiner Hülle und würde körnig
        t = b.zurueck(p)[1] * (n - 1)
        for _ in range(8): m, x, z = ort(t); t = np.clip(t + 0.6 * ((p - m) * np.cross(z, x)).sum(-1) / schritt[np.minimum(t.astype(int), n - 2)], 0, n - 1)
        m, x, z = ort(t); return np.stack([((p - m) * x).sum(-1) / (x * x).sum(-1), t / (n - 1), ((p - m) * z).sum(-1) / (z * z).sum(-1)], -1).astype(F)
    lage = merken(genau)
    def koerper(p):  # Ellipse quer zum Weg, als echter Abstand: Zum Saum hin zu flach gerechnet, wüchsen die Zotten weit über die Hülle hinaus
        x, t, w = lage(p).T; d, o, e = bei(t, dick), bei(t, halb), duenn(t, w); x, w = ((x + d) / e - d) / d, (w + bei(t, franse) / 2) / o
        a = np.sqrt(x * x + w * w); return (a * (a - 1) / np.maximum(np.sqrt((x / (d * e)) ** 2 + (w / o) ** 2), 1e-3) * 0.8).astype(F)
    k = type("Fell", (), {"rund": staticmethod(lambda p: ((lage(p)[:, 1] - 0.5) * lang, lage(p)[:, 2])), "halb": lang / 2, "von": -0.45, "bis": 0.45})
    grob, fein, strich = bueschel(k.halb, 0.15, 0.13, 2.2, seed - 1, 1.25, 0.7, 0.45), bueschel(k.halb, 0.036, 0.09, 3.4, seed + 2, 1.2, 1.0, 0.5), gekaemmt(k.halb, 0.05, seed)
    def zotten(s, y):  # die Zotten hängen überall senkrecht, auch auf der Brust, wo das Fell schräg läuft
        t = s / lang + 0.5; o = bei(t, halb); s = s + np.interp(t, [0, 0.15, 0.26, 0.74, 0.85, 1], [0.9, 0.7, 0, 0, -0.7, -0.9]) * (o - y); (h, u), (m, v), (l, x) = grob(s, y), fein(s, y), strich(s, y)
        return h * 0.60 + m * 0.28 + l * 0.12, 0.66 * u + 0.40 * v + 0.12 * x - 0.10 + 0.7 * hell * np.maximum(stufe(-y / o, 0.15, 0.95), stufe(np.abs(t - 0.5), 0.40, 0.49))
    g.form(*zotteln(koerper, auf(k, zotten), 0.022, KEILER, 0.80, edge=0.16, dirt=0.22))


def halslatz(g, unten=0.80):
    """Halstuch in der Volksfarbe unter dem Fell, vorn als Dreieck: So liegt zwischen Bart und Fell immer Stoff, auch über dem Pelzkragen des Keulenkämpfers."""
    h = HALS; r = [(unten, 0.030, 0.020, 0.012, 0, 0.375), (unten + 0.13, 0.215, 0.026, 0.016, 0, 0.415), (h - 0.12, 0.375, 0.026, 0.02, 0, 0.447), (h + 0.01, 0.410, 0.026, 0.02, 0, 0.449), (h + 0.06, 0.380, 0.026, 0.02, 0, 0.434)]
    rund = lambda p, k=1: p - np.stack([0 * p[..., 0], 0 * p[..., 0], k * (1.6 * p[..., 0] ** 4 - 0.27 * p[..., 0] ** 2)], -1).astype(np.asarray(p).dtype); lose = lambda p: rund(p, -1)
    k = rohrform(r, weich=0.03, kappe=0.01); wurf = lambda p: 0.5 + 0.5 * np.sin((p[:, 1] - 0.62 * np.sqrt(p[:, 0] ** 2 + 0.004)) * 58 + 1.3 * np.sin(p[:, 0] * 9 + 2)) * np.clip(1.15 - np.abs(p[:, 0]) * 1.2, 0, 1)  # der Stoff hängt in Bögen durch
    t = g.form(lambda p: uneven(k, wurf, 0.022)(lose(p)) * 0.85, VOLK); g.huelle(r, ecke=0, grat=True, biegen=rund, unten=False, nur=[t])


def lappen(g, x, breit, unten, schraeg, seed, ab=0.0):
    """Ein abgerissener Streifen Stoff in der Volksfarbe, hängt unter dem Fell auf dem Rücken: So sieht man das Rot auch von hinten. Er bleibt zwischen den Armen und über den Beinen. ab: so weit liegt er über seinen Nachbarn, in derselben Ebene flimmerten sie."""
    r = [(unten, breit * 0.94, 0.020, 0.015, x * 1.12, -0.555 - ab), (0.75, breit, 0.022, 0.015, x, -0.500 - ab), (1.05, breit * 0.94, 0.022, 0.015, x * 0.94, -0.458 - ab)]  # endet, wo das Fell noch dick genug ist: höher stach es als roter Balken durch
    reisst = lambda p: p + np.stack([0 * p[..., 0], schraeg * (p[..., 0] - x) * np.clip(1 - (p[..., 1] - unten) / 0.3, 0, 1), 0 * p[..., 0]], -1)
    t = stueck(g, r, VOLK, lambda k: falten(k, HALS, unten - 0.05, 9, 0.050, 0.04, seed, 1.0), 0.014, ecke=0, oben=False, biegen=reisst); g.huellen[-1].nur = [t]


FELLE = {  # Verlauf je Fassung, linke Hälfte: von der Brust über die Schulter zum Rücken (siehe fellstola). Hinten läuft es waagerecht und hängt senkrecht: Liefe es dort als V zusammen, läse man Flügel, und die gehören den Falkenleuten
    "pelt": [(0.265, 0.87, 0.375, 0.030, 0.030, 0), (0.320, 0.97, 0.400, 0.110, 0.062, 10), (0.410, 1.085, 0.390, 0.140, 0.080, 62), (0.520, 1.175, 0.215, 0.185, 0.110, 70), (0.545, 1.160, -0.085, 0.220, 0.145, 22), (0.490, 1.115, -0.360, 0.265, 0.135, 6), (0.250, 1.105, -0.465, 0.270, 0.125, 2), (0.0, 1.105, -0.475, 0.270, 0.122, 2)],
    "roll": [(0.265, 0.935, 0.375, 0.028, 0.028, 0), (0.315, 1.020, 0.400, 0.090, 0.056, 10), (0.395, 1.118, 0.387, 0.115, 0.072, 65), (0.490, 1.205, 0.205, 0.150, 0.092, 80), (0.500, 1.190, -0.075, 0.180, 0.120, 30), (0.440, 1.160, -0.340, 0.190, 0.108, 10), (0.220, 1.160, -0.440, 0.190, 0.102, 4), (0.0, 1.160, -0.450, 0.190, 0.101, 4)],
    "trim": [(0.270, 0.975, 0.358, 0.024, 0.026, 0), (0.310, 1.055, 0.380, 0.074, 0.048, 12), (0.383, 1.140, 0.363, 0.094, 0.060, 70), (0.475, 1.205, 0.195, 0.122, 0.072, 90), (0.505, 1.200, -0.055, 0.145, 0.088, 45), (0.430, 1.185, -0.315, 0.145, 0.086, 20), (0.210, 1.190, -0.415, 0.145, 0.086, 12), (0.0, 1.190, -0.425, 0.145, 0.086, 12)],
    "lord": [(0.275, 0.790, 0.395, 0.036, 0.034, 0), (0.345, 0.905, 0.425, 0.130, 0.072, 10), (0.450, 1.055, 0.425, 0.165, 0.092, 60), (0.570, 1.155, 0.235, 0.215, 0.125, 68), (0.600, 1.140, -0.085, 0.260, 0.165, 22), (0.540, 1.085, -0.405, 0.315, 0.155, 6), (0.275, 1.075, -0.525, 0.320, 0.145, 2), (0.0, 1.075, -0.535, 0.320, 0.142, 2)]}


def schulterpelz(s):
    """Fell über der Schulter des Anführers: verdeckt das Hermelin, das sonst weiß durch das braune Fell stößt. Darum dreht es sich auch mit dem Arm. Oben dunkel, sonst sieht seine Kuppe über dem Umhang genauso aus."""
    g = Glied(GELENKE["arm-left" if s > 0 else "arm-right"]); m = 0.205 * s
    r = [(-0.20, 0.212, 0.222, 0.09, m + 0.010 * s), (-0.15, 0.250, 0.258, 0.11, m + 0.016 * s), (-0.02, 0.246, 0.252, 0.12, m + 0.014 * s), (0.07, 0.216, 0.222, 0.11, m + 0.006 * s), (0.120, 0.174, 0.180, 0.10, m), (0.145, 0.120, 0.126, 0.08, m)]
    k = rohrform(r, kappe=0.03, bogen=True); t, w = zotteln(k, auf(k, lambda a, y: (lambda h, u: (h, (0.75 - 0.50 * stufe(y, 0.0, 0.07)) * u + 0.34 * stufe(-y, 0.05, 0.22)))(*pelz(k.halb, 0.17, 0.042, 41 + s)(a, y))), 0.020, KEILER, 0.90)
    g.form(common(t, zacken(k, k.von, 0.07, 0.13, 5 + s)), w); g.huelle(r, grat=True, biegen=saum(12, 0.05, -0.20, 0.10, 7 + s, 0.0)); return g


def boar():
    """Drei Fassungen: schweres Fell für alle, die von nah kämpfen, ein schmales für Schützen (der Köcher bleibt frei) und Ritter (seine Platten auch) und ein kleiner Besatz auf den Röcken der Pulverzeit. Der Anführer trägt das größte Fell und die einzigen langen Hauer."""
    h = HALS; pelz_, rolle, besatz, herr = (Glied(GELENKE["torso"]) for _ in range(4)); d = lambda g, k, dick: [hauer(g, [(0.44, h - 0.02, 0.04), (0.60, h + 0.05, 0.13), (0.745, h + 0.06 + 0.20 * k, 0.17), (0.79, h + 0.07 + 0.50 * k, 0.13), (0.755, h + 0.08 + 0.80 * k, 0.06), (0.69, h + 0.09 + k, 0.01)], dick, s, 0.30) for s in (-1, 1)]
    for g, art, seed, hell in ((pelz_, "pelt", 3, 0.42), (rolle, "roll", 5, 0.14), (besatz, "trim", 8, 0.10), (herr, "lord", 4, 0.46)): fellstola(g, FELLE[art], seed, hell)  # die langen Zotten der schweren Felle liegen mehr im Schatten
    halslatz(pelz_)
    for g, k in ((pelz_, 1.0), (herr, 1.0)):
        for x, b, u, sch, n, ab in ((-0.245, 0.150, 0.50, 0.5, 31, 0), (0.250, 0.145, 0.42, -0.6, 32, 0), (0.0, 0.160, 0.33, 0.35, 33, 0.03)): lappen(g, x, b, u - 0.10 * (g is herr), sch, n, ab)
    kamm(pelz_, weich([(0, h + 0.19, -0.48), (0, h + 0.07, -0.575), (0, h - 0.12, -0.600), (0, h - 0.34, -0.580), (0, h - 0.66, -0.555)], 16), (0, 0.6, -0.8), [0.12, 0.25, 0.29, 0.26, 0.19, 0.07])
    kamm(herr, weich([(0, h + 0.20, -0.54), (0, h + 0.07, -0.655), (0, h - 0.14, -0.685), (0, h - 0.42, -0.655), (0, h - 0.84, -0.600)], 18), (0, 0.6, -0.8), [0.16, 0.36, 0.42, 0.37, 0.26, 0.09], 0.115, 4)
    d(pelz_, 0.42, 0.100); d(rolle, 0.32, 0.080); d(besatz, 0.22, 0.062)
    for s in (-1, 1): hauer(herr, [(0.50, h - 0.04, 0.14), (0.76, h - 0.06, 0.26), (0.97, h + 0.12, 0.28), (1.04, h + 0.42, 0.22), (0.98, h + 0.72, 0.14), (0.84, h + 0.95, 0.07)], 0.135, s, 0.22)
    return {"boar_pelt": {"torso": pelz_}, "boar_roll": {"torso": rolle}, "boar_trim": {"torso": besatz}, "boar_lord": {"torso": herr, "arm-left": schulterpelz(1), "arm-right": schulterpelz(-1)}}


# --- Falkenleute ------------------------------------------------------------------------------------------------------

def schwungfeder(g, ort, hin, normale, lang, breit, seed=0):
    """Lange gebänderte Feder: hell mit dunklen Binden, die Spitze dunkel, der Kiel hebt sich ab."""
    l = stelle(ort, hin, normale); m, o = l[0].astype(F), l[1].astype(F); biegen = lambda p, k=1: p - np.stack([0 * p[..., 0], 0 * p[..., 0], k * 0.05 * p[..., 1] ** 2], -1).astype(p.dtype)
    r = [(t * lang, breit * k, 0.020, 0.007) for t, k in FEDERFORM]; k = rohrform(r, weich=0.05); q = lambda p: biegen(((p - o) @ m).astype(F), -1); z = np.random.default_rng(seed).uniform(-0.012, 0.012, 9)
    def binden(p):
        a = q(p); t = a[:, 1] / lang - np.abs(a[:, 0]) * 0.30; w = stufe(t, 0.86, 0.89)
        for i in range(3): w = np.maximum(w, stufe(0.032 - np.abs(t - 0.40 - 0.155 * i - z[i]), -0.008, 0.008) * stufe(np.abs(a[:, 0]) / breit, 0.10, 0.22))
        return w
    fahne = lambda p: np.abs((((p[:, 1] - np.abs(p[:, 0]) * 1.1) * 20) % 1) * 2 - 1)
    g.form(lambda p: uneven(k, fahne, 0.0025)(q(p)) * 0.8, werk(FEDERHELL, second=FEDERDUNKEL, where=binden, grain=flecken(0.25, 0.05, seed), grain_by=0.10, edge=0.35)); g.huelle(r, ecke=0, lage=l, biegen=biegen, unten=False)
    g.form(lambda p: np.maximum(np.sqrt(q(p)[:, 0] ** 2 + q(p)[:, 2] ** 2) - 0.021 * np.clip(1.15 - q(p)[:, 1] / lang, 0.25, 1), q(p)[:, 1] - lang * 0.95) * 0.8, FEDER)


def schwinge(g, s, federn, basis, breit, pfeil=34):
    """Eine Schwinge hinter der Schulter, nach hinten gepfeilt: lange Federn, über ihren Kielen Deckfedern aus Stoff in der Volksfarbe. federn: (Grad von oben nach außen, Länge)."""
    c, sn = np.cos(np.radians(pfeil)), np.sin(np.radians(pfeil)); n = np.array([s * sn, 0, c]); richtung = lambda w: np.array([np.sin(np.radians(w)) * c * s, np.cos(np.radians(w)), -np.sin(np.radians(w)) * sn]); orte = []
    for i, (w, l) in enumerate(federn): o = np.array([(basis[0] + 0.04 * i) * s, basis[1] - 0.055 * i, basis[2] - 0.028 * i]) + n * 0.014 * i; orte.append(o); schwungfeder(g, o, richtung(w), n, l, breit, i)
    a, b = federn[0][0], federn[-1][0]; halb = np.radians((b - a) / 2) + 0.12; o = (orte[0] + orte[-1]) / 2 + n * 0.022; l = stelle(o, richtung((a + b) / 2), n); m, o_ = l[0].astype(F), l[1].astype(F)
    r = [(t, 0.09 + t * np.tan(halb) * 0.92, d, 0.02) for t, d in ((-0.10, 0.045), (0.06, 0.060), (0.24, 0.056), (0.40, 0.046), (0.52, 0.030))]; k = rohrform(r, weich=0.03); mus = auf(k, bueschel(k.halb, 0.13, 0.17, 2.0, 7, 2.4, 0.25, 0.10)); lokal = lambda p: ((p - o_) @ m).astype(F)
    t = uneven(k, lambda p: mus(p)[0], 0.016); g.form(lambda p: t(lokal(p)), mit(VOLK, grain=lambda p: mus(lokal(p))[1], grain_by=0.40)); g.huelle(r, ecke=1, lage=l)


def falcon_wings(federn, basis, breit):
    g = Glied(GELENKE["torso"]); [schwinge(g, s, federn, basis, breit) for s in (-1, 1)]
    x, y, z = basis; holz = weich([(-x - 0.20, y - 0.30, z + 0.02), (-x, y - 0.05, z - 0.02), (0, y + 0.02, z - 0.01), (x, y - 0.05, z - 0.02), (x + 0.20, y - 0.30, z + 0.02)], 8); joch = strang(holz, [0.048] * 9)[0]; rohr(g, holz, [0.038, 0.048, 0.048, 0.048, 0.038], HOLZ, joch, unten=True)  # gebogenes Tragholz auf dem Rücken
    g.form(union(*[strap(joch, (x * s, y - 0.05, z - 0.02), (1, 0, 0), 0.10, 0.026, 0.008) for s in (-1, 1)]), GURT); return g


def falcon():
    return {"falcon_wings": {"torso": falcon_wings(((21, 1.50), (37, 1.48), (53, 1.32), (70, 1.08)), (0.21, 0.94, -0.50), 0.14)},
        "falcon_lord": {"torso": falcon_wings(((16, 1.66), (29, 1.77), (43, 1.72), (57, 1.53), (72, 1.27), (87, 0.98)), (0.21, 0.94, -0.53), 0.142)}}


# --- Köhlerleute ------------------------------------------------------------------------------------------------------

def leder(von, bis, seed=0):
    """Vom Ruß fast schwarzes Leder, der Ruß läuft in Schlieren herunter. Von der Höhe von bis zur Höhe bis liegt ein Hauch grauer Asche darauf: Sie fällt von oben auf Schultern und Haube. Mehr Asche, und die Leute sähen grau aus wie Ritter."""
    schlieren = lambda p: noise(p * np.array([1, 0.16, 1], p.dtype), 0.06, 2, seed=seed)
    return werk(RUSS, second=ASCHE, where=lambda p: 0.26 * stufe(p[:, 1] + 0.26 * noise(p, 0.42, 2, seed=seed + 2) + 0.10 * noise(p, 0.05, 1, seed=seed + 7) - 0.18, von, bis), gloss=0.26, tight=9, grain=schlieren, grain_by=0.16, edge=0.95)


GLUT = mit(VOLK, edge=0.6, grain=flecken(0.22, 0.05, 4), grain_by=0.16)
FUNKE = werk(["#b8430c", "#ea7f1d", "#ffb347", "#ffd98a", "#fff3cf"], glow=0.55)  # die heißeste Stelle: ein schmaler heller Rand ganz unten an der Borte


def glutborte(k, unten, breit, zahl, zunge=0.08, dick=0.016):
    """Breite Borte in der Volksfarbe am Saum von k = rohrform(…), oben in Flammenzungen geschnitten, wie die glühende Kante von Kohle. Abwechselnd eine hohe und eine niedrige Zunge. Ergibt (Borte, heller Rand ganz unten)."""
    b = 2 * k.halb / zahl
    def rand(s, y): t = s / b + 0.5 + 0.22 * np.sin(np.clip((y - unten - breit) / zunge, 0, 1) * 2.2); i = np.floor(t); return y - unten - breit - zunge * np.where(i % 2, 0.5, 1.0) * (1 - np.abs(2 * (t - i) - 1)) ** 0.9
    r = auf(k, rand); tief = auf(k, lambda s, y: y - unten - 0.022); return common(grow(k, dick), lambda p: r(p) * 0.7), common(grow(k, dick + 0.004), lambda p: tief(p) * 0.8)


def bahnen(k, zahl, tief=0.018):
    """Ein Körper k = rohrform(…) aus zahl Lederstreifen, von vorn nach hinten wie Schuppen überlappt, an jeder Kante eine Reihe Stiche. Gewoelbte Streifen mit einer Fuge dazwischen wären eine Daunenjacke. Ergibt (Körper, Stiche)."""
    b = 2 * k.halb / zahl; lage = lambda s: (np.abs(s) / b + 0.5) % 1; stich = auf(k, lambda s, y: np.clip(1 - np.abs((1 - lage(s)) * b - 0.045) / 0.012, 0, 1) * ((y * 14) % 1 < 0.60))
    t = uneven(k, auf(k, lambda s, y: lage(s)), tief); return t, lambda p: t(p) - 0.022 * stich(p) + 0.012


def schulterkragen(g, gross=1.0, kurz=False, seed=0):
    """Dicker Lederkragen, liegt wie eine zurückgeschlagene Kapuze um den Hals. Er endet, wo die Arme anfangen: Die Ärmel in der Volksfarbe bleiben auch von oben frei, Arm und Schild schwingen außen.
    Vorn und hinten hängt er spitz herunter. Breiter stünde er über den Armen ab wie der Hut eines Pilzes. Vorn eine Schließe aus Kupfer.
    kurz: liegt hinten am Körper an, damit Köcher, Raketen und der Umhang des Ritters darüber bleiben."""
    h = HALS; o = h + 0.12; b = 0.565 * gross; t, z = (0.435, 0.01) if kurz else (0.50 * gross, -0.03)
    r = [(h - 0.035, b - 0.075, t - 0.07, 0.30, 0, z), (h + 0.02, b, t, 0.36, 0, z), (h + 0.10, b - 0.005, t - 0.010, 0.36, 0, z), (h + 0.17, b - 0.045, t - 0.045, 0.32, 0, z), (h + 0.215, 0.47, 0.40, 0.25, 0, z)]
    def haengt(p, k=1): d = np.maximum(o - p[..., 1], 0); m = 1 + (np.where(p[..., 2] < 0, 0.4, 1.15) if kurz else 1.15) * np.clip(1 - np.abs(p[..., 0]) / 0.40, 0, 1); return p - np.stack([0 * d, d * (m if k > 0 else 1 / m) - d, 0 * d], -1).astype(np.asarray(p).dtype)
    hals = fallen(0.0, 0.15, h); lose = lambda p: haengt(hals(p, -1), -1); k = rohrform(r, bogen=True, kappe=0.015, weich=0.05); u = k.von
    def hohl(p): a = lose(p); return np.maximum(k(np.stack([a[:, 0], np.maximum(a[:, 1], u + 0.10), a[:, 2]], -1)) + 0.05, a[:, 1] - u - 0.08)  # innen und unten
    streifen, stiche = bahnen(k, 8); borte_, funke = glutborte(k, u, 0.085, 22, 0.06)
    for teil, stoff in ((streifen, leder(h - 0.02, h + 0.24, seed)), (stiche, FADEN), (borte_, GLUT), (funke, FUNKE)): g.form(lambda p, teil=teil: np.maximum(teil(lose(p)), -hohl(p)) * 0.7, stoff)
    g.form(lambda p: np.maximum(hohl(p), u - 0.02 - lose(p)[:, 1]) * 0.7, FUTTER)  # liegt jemand am Boden, sieht man von unten hinein, und Ruß wäre dort eine schwarze Platte
    g.huelle(r, ecke=3, grat=True, biegen=lambda p: hals(haengt(p)))
    g.form(ball((0, h - 0.075, t + z + 0.012), (0.085, 0.085, 0.035)), mit(GOLDEN, labs=GOLDEN.labs * [0.86, 1.0, 1.0] + [0, 0.045, 0.0]))


def rueckenbahn(g, unten=0.17, gross=1.0, borte_=0.19, seed=0):
    """Der Umhang auf dem Rücken: glatt, bleibt zwischen den Armen und endet über den Beinen, sonst stechen beide beim Gehen hindurch. Erst unterhalb der Hände schwingt er weit aus, wie ein Zelt, und legt sich um die Hüfte. Unten ein breites Band Glut."""
    h = HALS; r = [(unten, 0.600 * gross, 0.030, 0.02, 0, -0.590), (0.33, 0.480 * gross, 0.034, 0.02, 0, -0.540), (0.52, 0.405, 0.034, 0.02, 0, -0.500), (0.80, 0.392, 0.034, 0.02, 0, -0.455), (h + 0.02, 0.375, 0.034, 0.02, 0, -0.410)]
    k = rohrform(r, kappe=0.01); woelbt = lambda p, k_=1: p - k_ * np.stack([0 * p[..., 0], 0 * p[..., 0], 0.055 * np.clip(1 - (p[..., 0] / 0.45) ** 2, 0, 1) - 0.75 * np.maximum(np.abs(p[..., 0]) - 0.36, 0)], -1).astype(np.asarray(p).dtype); lose = lambda p: woelbt(p, -1)
    wurf = falten(k.halb, h + 0.05, unten, 8, 0.090, 0.03, seed + 21, 1.0); t = uneven(k, auf(k, wurf), 0.017); g.form(lambda p: t(lose(p)) * 0.9, leder(h - 0.25, h + 0.25, seed))
    for b, stoff in zip(glutborte(k, unten, borte_, 10, 0.11), (GLUT, FUNKE)): g.form(lambda p, b=b: b(lose(p)) * 0.9, stoff)
    innen = auf(k, lambda s, y: np.abs(s) - k.halb / 2); g.form(lambda p: np.maximum(grow(k, 0.010)(lose(p)), innen(lose(p))) * 0.9, FUTTER)
    q = g.huelle(r, ecke=0, grat=True, biegen=woelbt, oben=False); q.nur = g.teile[-4:]


def charcoal_cape(gross=1.0, unten=0.17):
    """Kragen und Umhang am Rumpf, für alle."""
    g = Glied(GELENKE["torso"]); schulterkragen(g, gross, seed=9); rueckenbahn(g, unten, gross, seed=3); return g


def haube():
    """Haube am Kopf, für alle, die nur eine Mütze oder Haare tragen: oben ein First wie ein Zelt, um das Gesicht und auf dem ganzen Dach glüht die Volksfarbe, die Seiten sind rußiges Leder."""
    g = Glied(GELENKE["head"]); l = stelle((0, 0, 0), (0, 0, 1), (0, 1, 0)); m = l[0].astype(F); y = 0.455  # sie läuft von hinten nach vorn: y ist hier die Tiefe, z die Höhe
    aussen = [(-0.64, 0.20, 0.25, 0.16, 0, y - 0.02), (-0.58, 0.36, 0.42, 0.24, 0, y - 0.02), (-0.42, 0.49, 0.54, 0.28, 0, y), (-0.10, 0.530, 0.585, 0.27, 0, y + 0.01), (0.28, 0.530, 0.585, 0.26, 0, y + 0.01)]
    lippe = [(0.35, 0.550, 0.610, 0.27, 0, y + 0.01), (0.42, 0.540, 0.600, 0.26, 0, y + 0.01), (0.46, 0.500, 0.555, 0.24, 0, y + 0.01)]; innen = [(0.43, 0.460, 0.510, 0.22, 0, y), (0.20, 0.34, 0.36, 0.16, 0, y - 0.03)]
    def first(p, k=1): x, t, z = p[..., 0], p[..., 1], p[..., 2]; hoch = stufe(z, 0.45, 1.0); vor = np.clip((t - 0.25) / 0.20, 0, 1); return p + (k * np.stack([0 * x, 0.12 * vor * hoch, 0.17 * hoch * np.clip(1 - np.abs(x) / 0.46, 0, 1) * np.clip((t + 0.70) / 0.5, 0, 1)], -1)).astype(p.dtype)
    k = rohrform(aussen + lippe, kappe=0.02, weich=0.05); loch = rohrform([(-0.1, 0.43, 0.48, 0.22, 0, y), (0.34, 0.44, 0.49, 0.22, 0, y), (0.44, 0.49, 0.55, 0.26, 0, y), (0.60, 0.53, 0.59, 0.28, 0, y)]); kern = cut(k, loch); lok = lambda p: first((p @ m).astype(F), -1)
    fuge = lambda a: np.where(a[:, 2] > 0.3, np.abs(np.abs(a[:, 0]) - 0.40 + 0.05 * a[:, 1]), 9.0)  # eine Naht auf jeder Dachseite
    teile = [g.form(lambda p: uneven(kern, lambda a: 1 - 0.9 * np.exp(-(fuge(a) / 0.014) ** 2), 0.012)(lok(p)) * 0.85, leder(0.45, 1.20, 5))]
    teile.append(g.form(lambda p: (lambda a: np.maximum(kern(a) - 0.008, 0.7 * np.maximum(np.abs(fuge(a) - 0.034) - 0.007, 0.05 * (np.abs((a[:, 1] * 13) % 1 - 0.3) - 0.3))))(lok(p)) * 0.85, FADEN))
    teile.append(g.form(lambda p: strap(k, (0, 0.370, 0), (0, 1, 0), 0.150, 0.020, 0.008)(lok(p)) * 0.85, GLUT)); zack = lambda t, z: 0.125 + 0.185 * stufe(z, 0.45, 0.80) + 0.055 * np.abs(((t * 3.1) % 1) * 2 - 1)  # oben breit, denn von dort sieht man in der Karte nur sie
    teile.append(g.form(lambda p: (lambda a: np.maximum(np.maximum(kern(a) - 0.016, np.abs(a[:, 0]) - zack(a[:, 1] - a[:, 2], a[:, 2])), np.maximum(np.where(a[:, 1] < -0.3, -0.05, 0.55) - a[:, 2], a[:, 1] - 0.34)) * 0.8)(lok(p)), GLUT))  # über den First und hinten hinunter bis in den Nacken
    g.huelle(aussen + lippe + innen, lage=l, oben=False, unten=True, nur=teile, ecke=2, grat=True, biegen=first); return g


def charcoal_lord():
    """Der Anführer trägt den Umhang länger und breiter und den Kragen hinten hochgestellt bis über die Ohren."""
    g = charcoal_cape(1.12, 0.13); h = HALS; linie = weich([(0.60, h - 0.02, 0.10), (0.63, h + 0.02, -0.22), (0.42, h + 0.05, -0.50), (0, h + 0.07, -0.58), (-0.42, h + 0.05, -0.50), (-0.63, h + 0.02, -0.22), (-0.60, h - 0.02, 0.10)], 14); b = Bahn(linie, (0, 1, 0)); hoch = lambda t: np.interp(t, np.linspace(0, 1, 7), [0.16, 0.40, 0.54, 0.58, 0.54, 0.40, 0.16])
    aus = lambda q: b(np.asarray(q) + np.stack([0.16 * q[..., 2], 0 * q[..., 0], 0 * q[..., 0]], -1)); g.huelle([(i / 14, 0.032, hoch(i / 14) / 2 + 0.05, 0.01, 0, hoch(i / 14) / 2 - 0.05) for i in range(15)], ecke=0, biegen=aus, unten=True)  # nach oben etwas nach außen gestellt
    def lehne(p): x, t, w = b.zurueck(p); return x - 0.16 * w, t, w, hoch(t).astype(F)
    ende = lambda p: p[:, 2] - 0.10  # vorn ist Schluss: Bahn verlängert jede Linie ins Unendliche, das malte zwei dunkle Streifen auf die Brust
    def platte(p): x, t, w, o = lehne(p); return np.maximum(np.maximum(np.abs(x) - 0.030, ende(p)), np.maximum(w - o, -w - 0.06)) * 0.8 - 0.004
    naht_ = lambda t: np.abs((t * 8 + 0.5) % 1 - 0.5) * 0.27; g.form(lambda p: platte(p) + 0.010 * np.exp(-(naht_(lehne(p)[1]) / 0.014) ** 2), leder(h + 0.05, h + 0.75, 3)); g.form(lambda p: (lambda x, t, w, o: np.maximum(np.maximum(np.abs(x) - 0.044, ende(p)), np.abs(w - o + 0.065) - 0.065) * 0.8)(*lehne(p)), GLUT); return g


def charcoal():
    umhang_ = charcoal_cape(); kurz = Glied(GELENKE["torso"]); schulterkragen(kurz, 0.97, True, 5)
    return {"charcoal_hood": {"torso": umhang_, "head": haube()}, "charcoal_cape": {"torso": umhang_}, "charcoal_collar": {"torso": kurz}, "charcoal_lord": {"torso": charcoal_lord()}}


# --- Speichern und Ansehen ----------------------------------------------------------------------------------------------

def speichern(ziel, volk, teile, blatt_, netz):
    """Je Teil eine Datei, alle zeigen auf dasselbe Bild. Jeder Knoten darin heißt wie das Gelenk, an dem er hängt (die Haube am Kopf, ihr Umhang am Rumpf)."""
    os.makedirs(ziel, exist_ok=True)
    for name, glieder in teile.items():
        j = {"asset": {"version": "2.0", "generator": "voelker.py"}, "scene": 0, "scenes": [{"name": name, "nodes": [*range(len(glieder))]}], "nodes": [], "meshes": [], "accessors": [], "bufferViews": [], **_stoff(volk)}; daten = bytearray()
        for i, (gelenk, g) in enumerate(glieder.items()): j["nodes"].append({"name": gelenk, "mesh": i}); j["meshes"].append({"name": f"{name}-{gelenk}", "primitives": [_netz(j, daten, netz[g], KOPF_MASS if gelenk == "head" else 1.0)]})
        _glb(os.path.join(ziel, name + ".glb"), j, bytes(daten))
    _bild(ziel, volk, blatt_)


if __name__ == "__main__":
    probe = "--probe" in sys.argv; wahl = [a for a in sys.argv[1:] if not a.startswith("-")]
    for mach in (boar, falcon, charcoal):
        if wahl and mach.__name__ not in wahl: continue
        t = time.time(); print(mach.__name__, flush=True); teile = mach(); blatt_, netz = bauen({g: g for glieder in teile.values() for g in glieder.values()}, BLATT // (2 if probe else 1), 1 if probe else 2)
        for n, glieder in teile.items(): print(f"  {n}: {sum(len(netz[g][3]) for g in glieder.values())} Dreiecke")
        speichern(os.path.join(PROBE, "voelker") if probe else os.path.join(GRUND, "assets/units/nations"), mach.__name__, teile, blatt_, netz); print(f"  {time.time() - t:.0f} s", flush=True)
