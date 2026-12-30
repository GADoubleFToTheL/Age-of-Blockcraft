"""Woran man die drei Gegner-Völker erkennt: Aufsteckteile für ihre Leute. Welche Figur welches Teil trägt, steht in data/ai.json unter "nations".

Jedes Volk hat eine eigene Form, die schon als schwarzer Schatten genügt, auch 40 Bildpunkte hoch in der Karte und von jeder Seite:
  Eberleute    ein U: zwei Hauer steigen aus einem Fellkragen neben dem Kopf auf, über den Rücken läuft ein Borstenkamm
  Falkenleute  ein V: zwei Schwingen aus langen Federn hinter den Schultern, zwischen ihnen bleibt der Kopf frei
  Köhlerleute  ein Zelt: breiter steifer Lederkragen, der ohne Hals in eine Haube übergeht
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
KOPF_MASS = 10.0  # der Knoten des Kopfs ist in den Figuren um diesen Faktor verkleinert, seine Flächen sind entsprechend groß

BORSTEN = ["#1b1113", "#38251f", "#5b4033", "#83624a", "#b89471"]
HAUER = werk(["#6d4f3a", "#b0946f", "#e2cda2", "#f8ecca", "#fffdf0"], gloss=0.22, tight=14, grain=flecken(0.12, 0.03), grain_by=0.14, edge=0.4)
FEDERFORM = ((0.0, 0.20), (0.10, 0.52), (0.42, 1.0), (0.78, 0.94), (0.92, 0.62), (1.0, 0.12))
FEDERHELL = ["#5a4132", "#a18463", "#dcc29a", "#f6e6c4", "#fffaea"]
FEDERDUNKEL = ["#150e12", "#30221f", "#523d31", "#78593f", "#a4855f"]
RUSS = ["#0c0a10", "#1f191d", "#3b2f2c", "#665148", "#a08672"]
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


class Bahn:
    """Gebogener Weg für eine Hülle: y = 0..1 läuft die Linie entlang, z zeigt nach „vorn“ (wird mitgedreht), x zur Seite."""
    def __init__(self, linie, vorn=(0, 0, 1)):
        p = self.p = np.asarray(linie, float); T = np.gradient(p, axis=0); T /= np.sqrt((T * T).sum(1, keepdims=True)); v = np.array(vorn, float); A = []
        for t in T: z = v - t * (v @ t); z /= np.sqrt(z @ z); A.append(np.stack([np.cross(t, z), t, z], 1)); v = z
        self.A = np.array(A)
    def __call__(self, q):
        s = np.shape(q); q = np.asarray(q, float).reshape(-1, 3); n = len(self.p); w = np.clip(q[:, 1] * (n - 1), 0, n - 1.0001); i = w.astype(int); f = (w - i)[:, None]; m = lambda a: a[i] * (1 - f) + a[i + 1] * f
        return (m(self.p) + m(self.A[:, :, 0]) * q[:, :1] + m(self.A[:, :, 2]) * q[:, 2:]).reshape(s)
    def zurueck(self, p):
        """(zur Seite, Anteil des Wegs, nach vorn) für Punkte im Raum."""
        a = self.p[:-1].astype(F); b = (self.p[1:] - self.p[:-1]).astype(F); h = np.clip(((p[:, None] - a) * b).sum(-1) / (b * b).sum(1), 0, 1); i = ((p[:, None] - a - h[..., None] * b) ** 2).sum(-1).argmin(1); t = h[np.arange(len(p)), i]; q = p - a[i] - b[i] * t[:, None]; A = self.A.astype(F)[i]
        return (q * A[:, :, 0]).sum(-1), (i + t) / len(b), (q * A[:, :, 2]).sum(-1)


def rohr(g, linie, radien, stoff, teil, ecke=1, unten=False):
    """Gebogenes rundes Rohr entlang einer Linie."""
    n = len(linie); r = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(radien)), radien); g.huelle([(i / (n - 1), r[i], r[i], 0.9 * r[i]) for i in range(n)], ecke=ecke, biegen=Bahn(linie), unten=unten); g.form(teil, stoff)


def saum(zahl, tief, unten, hoehe, seed, mitte=-0.09):
    """Verschiebt den Saum einer Hülle: jede zweite Ecke hängt tiefer und steht weiter ab. So franst der Umriss wirklich aus, nicht nur das Bild."""
    z = np.random.default_rng(seed).uniform(0.5, 1.4, 64)
    def f(p):
        w = np.arctan2(p[..., 0], p[..., 2] - mitte); i = np.round((w / np.pi + 1) / 2 * zahl).astype(int) % zahl; k = np.clip(1 - (p[..., 1] - unten) / hoehe, 0, 1); aus = k * np.where(i % 2, 1.0, -0.35) * z[i] * tief
        s = np.sqrt(p[..., 0] ** 2 + p[..., 2] ** 2) + 1e-9; return p + np.stack([p[..., 0] / s * aus * 0.4, -aus, p[..., 2] / s * aus * 0.4], -1)
    return f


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


def kamm(g, linie, aus, laengen, dick=0.12, seed=0):
    """Borstenkamm wie auf dem Rücken eines Ebers: steife Borsten entlang einer Linie, unten dunkel, die Spitzen hell. Jede zweite Reihe steht weiter heraus, das zackt den Umriss."""
    b = Bahn(linie, aus); n = len(linie); l = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(laengen)), laengen) * (1 + np.where(np.arange(n) % 2, 0.18, -0.18)); hoch = max(laengen); schmal = lambda w: 1 - 0.80 * np.clip(w / hoch, 0, 1)  # nach außen zur Kante hin schmal
    g.huelle([(i / (n - 1), dick, l[i] / 2, 0.02, 0, l[i] / 2 - 0.05) for i in range(n)], ecke=0, biegen=lambda q: b(np.asarray(q) * np.stack([schmal(q[..., 2]), 1 + 0 * q[..., 1], 1 + 0 * q[..., 2]], -1)), unten=True)
    z = np.random.default_rng(seed).random((64, 2)); weg = float(np.sqrt((np.diff(b.p, axis=0) ** 2).sum(1)).sum()); lang = lambda t: np.interp(t, np.linspace(0, 1, n), l).astype(F)
    def feld(p):
        x, t, w = b.zurueck(p); w = np.clip(w / lang(t), 0, 1); u = t * weg / 0.085 + 0.25 * np.sin(w * 4 + t * 20) + np.sign(x) * 0.25 + 8; i = np.floor(u).astype(int) % 64; h = np.abs(np.sin(np.pi * u)) ** 0.6 * (0.6 + 0.4 * z[i, 0]); fein = 0.5 + 0.5 * np.sin(u * 23 + 3 * np.sin(w * 5))
        return h * 0.8 + 0.2 * fein, 0.04 + 0.20 * h + 0.12 * fein + 0.16 * z[i, 1] + 0.55 * w ** 1.6
    def koerper(p): x, t, w = b.zurueck(p); h = lang(t); return np.maximum(np.abs(x) - dick * schmal(w).astype(F), np.maximum(w - h + 0.05, -w - 0.05)) * 0.8
    g.form(*zotteln(koerper, feld, 0.014, BORSTEN, 0.85))


def boar_pelt(gross=1.0, lang=0.0):
    """Fellkragen, der die Schultern bedeckt, mit Borstenkamm. Dazu gehört immer ein Paar hauer(). gross: Fassung des Anführers, oben an der Schulter noch voller, sonst stechen seine Arme durch, wenn er zusammensackt."""
    g = Glied(GELENKE["torso"]); h = HALS; u = h - 0.42 - lang
    r = [(u, 0.92 * gross, 0.60, 0.55, 0, -0.09), (h - 0.24, 0.96 * gross, 0.63, 0.57, 0, -0.09), (h - 0.06, 0.95 * gross, 0.62, 0.56, 0, -0.09), (h + 0.04, 0.84 * gross, 0.57, 0.50, 0, -0.09), (h + 0.12, 0.66 * gross ** 2, 0.50, 0.40, 0, -0.09), (h + 0.19, 0.51, 0.42, 0.26, 0, -0.08)]
    haengt, franst = fallen(0.20 + lang * 0.6, 0.17, h), saum(16, 0.085, u, 0.22, 3); g.huelle(r, ecke=5, grat=True, biegen=lambda p: haengt(franst(p))); k = rohrform(r, bogen=True, kappe=0.02, weich=0.05)
    a, b, c = bueschel(k.halb, 0.15, 0.15, 2.3, 2, 1.25, 0.7, 0.45), bueschel(k.halb, 0.036, 0.09, 3.4, 5, 1.2, 1.0, 0.5), gekaemmt(k.halb, 0.05, 3)
    def zotten(s, y): (p, q), (m, n), (v, w) = a(s, y), b(s, y), c(s, y); ruecken = np.exp(-((np.abs(s) - k.halb) / 0.30) ** 2); return p * 0.66 + m * 0.22 + v * 0.12, 0.12 + 0.66 * q + 0.16 * n + 0.08 * w - 0.14 * ruecken  # am Rücken dunkler wie beim Tier
    t, w = zotteln(k, auf(k, zotten), 0.030, BORSTEN, 0.90); lose = lambda p: haengt(p, -1); g.form(lambda p: t(lose(p)) * 0.8, mit(w, grain=(lambda f: lambda p: f(lose(p)))(w.grain))); return g


def boar():
    a = boar_pelt(); b = boar_pelt(1.10, 0.20); h = HALS
    kamm(a, weich([(0, h + 0.21, -0.40), (0, h + 0.10, -0.55), (0, h - 0.10, -0.68), (0, h - 0.32, -0.75), (0, h - 0.52, -0.78)], 10), (0, 0.6, -0.8), [0.26, 0.40, 0.40, 0.34, 0.22]); kamm(b, weich([(0, h + 0.22, -0.40), (0, h + 0.10, -0.56), (0, h - 0.12, -0.70), (0, h - 0.40, -0.80), (0, h - 0.74, -0.86)], 13), (0, 0.6, -0.8), [0.34, 0.52, 0.52, 0.42, 0.26], 0.14, 4)
    for s in (-1, 1):
        hauer(a, [(0.46, h - 0.13, 0.36), (0.74, h - 0.19, 0.46), (0.96, h - 0.02, 0.46), (1.03, h + 0.25, 0.38), (0.96, h + 0.50, 0.29), (0.82, h + 0.67, 0.22)], 0.112, s)
        hauer(b, [(0.50, h - 0.18, 0.34), (0.84, h - 0.27, 0.44), (1.12, h - 0.06, 0.44), (1.22, h + 0.30, 0.35), (1.14, h + 0.68, 0.24), (0.94, h + 0.95, 0.16)], 0.142, s)
    return {"boar_pelt": ("torso", a), "boar_lord": ("torso", b)}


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
    return {"falcon_wings": ("torso", falcon_wings(((21, 1.50), (37, 1.48), (53, 1.32), (70, 1.08)), (0.21, 0.94, -0.50), 0.14)),
        "falcon_lord": ("torso", falcon_wings(((16, 1.66), (29, 1.77), (43, 1.72), (57, 1.53), (72, 1.27), (87, 0.98)), (0.21, 0.94, -0.53), 0.142))}


# --- Köhlerleute ------------------------------------------------------------------------------------------------------

def leder(von, bis, seed=0):
    """Steifes Leder, vom Ruß dunkel, der in Schlieren herunterläuft. Von der Höhe von bis zur Höhe bis liegt immer mehr graue Asche darauf: Sie fällt von oben auf Schultern und Haube, das hält die Form auch bei Nacht lesbar. Asche überall sähe aus wie Stein."""
    schlieren = lambda p: noise(p * np.array([1, 0.16, 1], p.dtype), 0.06, 2, seed=seed)
    return werk(RUSS, second=ASCHE, where=lambda p: 0.62 * stufe(p[:, 1] + 0.26 * noise(p, 0.42, 2, seed=seed + 2) + 0.10 * noise(p, 0.05, 1, seed=seed + 7) - 0.18, von, bis), gloss=0.26, tight=9, grain=schlieren, grain_by=0.20, edge=0.95)


def bahnen(k, zahl, tief=0.020):
    """Ein Körper k = rohrform(…) aus zahl Lederstreifen, von vorn nach hinten wie Schuppen überlappt, an jeder Kante eine Reihe heller Stiche. Gewölbte Streifen mit einer Fuge dazwischen wären eine Daunenjacke. Ergibt (Körper, Stiche)."""
    b = 2 * k.halb / zahl; lage = lambda s: (np.abs(s) / b + 0.5) % 1; stich = auf(k, lambda s, y: np.clip(1 - np.abs((1 - lage(s)) * b - 0.045) / 0.012, 0, 1) * ((y * 14) % 1 < 0.60))
    t = uneven(k, auf(k, lambda s, y: lage(s)), tief); return t, lambda p: t(p) - 0.024 * stich(p) + 0.012


def koehlerkragen(g, h, gross=1.0, lang=0.0, seed=0):
    """Breiter steifer Kragen aus Lederbahnen, am Saum eine Borte in der Volksfarbe, vorn eine Schließe aus Kupfer. h: Höhe des Halses im Glied."""
    u = h - 0.50 - lang; r = [(u, 1.10 * gross, 0.76, 0.54, 0, -0.07), (h - 0.26, 1.01 * gross, 0.68, 0.51, 0, -0.07), (h - 0.06, 0.95 * gross, 0.63, 0.50, 0, -0.07), (h + 0.04, 0.84 * gross, 0.57, 0.46, 0, -0.07), (h + 0.12, 0.66 * gross ** 2, 0.50, 0.38, 0, -0.07), (h + 0.19, 0.50, 0.42, 0.26, 0, -0.06)]
    k = rohrform(r, bogen=True, kappe=0.015, weich=0.05); haengt = fallen(0.06, 0.15, h); welle = lambda p, z=1: p - np.stack([0 * p[..., 0], z * 0.06 * np.clip((h - 0.2 - p[..., 1]) / 0.3, 0, 1) * np.cos(np.arctan2(p[..., 0], p[..., 2] + 0.07) * 6), 0 * p[..., 0]], -1).astype(np.asarray(p).dtype); lose = lambda p: haengt(welle(p, -1), -1)
    def hohl(p): a = haengt(p, -1); return np.maximum(k(np.stack([a[:, 0], np.maximum(a[:, 1], u + 0.15), a[:, 2]], -1)) + 0.05, a[:, 1] - u - 0.12)  # innen und unten
    t, s = bahnen(k, 12); g.form(lambda p: np.maximum(t(lose(p)), -hohl(p)) * 0.85, leder(h - 0.14, h + 0.16, seed)); g.form(lambda p: np.maximum(s(lose(p)), -hohl(p)) * 0.85, FADEN); g.form(lambda p: strap(k, (0, u + 0.05, 0), (0, 1, 0), 0.10, 0.022, 0.008)(lose(p)) * 0.85, VOLK); g.huelle(r, ecke=4, grat=True, biegen=lambda p: welle(haengt(p)))
    g.form(lambda p: np.maximum(hohl(p), u - 0.02 - haengt(p, -1)[:, 1]) * 0.85, FUTTER)  # liegt jemand am Boden, sieht man von unten hinein, und Ruß wäre dort eine schwarze Platte
    g.form(ball((0, h - 0.17, 0.565), (0.095, 0.095, 0.035)), mit(GOLDEN, labs=GOLDEN.labs * [0.86, 1.0, 1.0] + [0, 0.045, 0.0])); return k


def charcoal_hood():
    """Kragen und Haube in einem, am Kopf: für alle, die nur eine Mütze tragen."""
    g = Glied(GELENKE["head"]); koehlerkragen(g, 0.0); l = stelle((0, 0, 0), (0, 0, 1), (0, 1, 0)); m = l[0].astype(F); y = 0.475  # die Haube läuft von hinten nach vorn: y ist hier die Tiefe
    aussen = [(-0.68, 0.22, 0.24, 0.17, 0, y), (-0.62, 0.38, 0.42, 0.26, 0, y - 0.01), (-0.46, 0.51, 0.55, 0.30, 0, y), (-0.12, 0.545, 0.60, 0.30, 0, y + 0.01), (0.28, 0.545, 0.60, 0.29, 0, y + 0.01)]; lippe = [(0.35, 0.565, 0.625, 0.30, 0, y + 0.01), (0.42, 0.555, 0.615, 0.29, 0, y + 0.01), (0.46, 0.515, 0.570, 0.27, 0, y + 0.01)]; innen = [(0.43, 0.470, 0.520, 0.24, 0, y), (0.20, 0.34, 0.36, 0.16, 0, y - 0.03)]
    def schirm(p, k=1): u = np.clip((p[..., 2] - 0.25) / 0.20, 0, 1); v = np.clip((p[..., 1] - 0.55) / 0.45, 0, 1); return p + (k * np.stack([0 * u, -0.05 * u * v, 0.13 * u * v], -1)).astype(p.dtype)  # über der Stirn vorgezogen
    k = rohrform(aussen + lippe, kappe=0.02, weich=0.05); loch = rohrform([(-0.1, 0.44, 0.49, 0.22, 0, y), (0.34, 0.45, 0.50, 0.22, 0, y), (0.44, 0.50, 0.56, 0.26, 0, y), (0.60, 0.54, 0.60, 0.28, 0, y)]); lok = lambda p: (schirm(p.astype(F), -1) @ m).astype(F)
    fuge = lambda p: np.where(p[:, 1] < 0.32, np.minimum(np.abs(p[:, 0]), np.abs(np.abs(p[:, 0]) - 0.40 + 0.10 * p[:, 2])), 9.0); kern = cut(k, loch); haube = g.form(lambda p: uneven(kern, lambda a: 1 - 0.9 * np.exp(-(fuge(a @ m.T) / 0.016) ** 2), 0.012)(lok(p)) * 0.85, leder(0.35, 1.05, 5))
    naht_ = g.form(lambda p: (lambda a: kern(a) - 0.012 * (np.abs(fuge(schirm(p.astype(F), -1)) - 0.038) < 0.010) * ((a[:, 1] * 14) % 1 < 0.6) + 0.004)(lok(p)) * 0.85, FADEN); rand = g.form(lambda p: strap(k, (0, 0.375, 0), (0, 1, 0), 0.10, 0.020, 0.008)(lok(p)) * 0.85, HARTLEDER)
    r = g.huelle(aussen + lippe + innen, lage=l, oben=False, unten=True, nur=[haube, naht_, rand], ecke=2); r.V = schirm(r.V); return g


def charcoal_cape(gross=1.0, lang=0.0, lehne=False):
    """Nur der Kragen, am Rumpf: für Helm, Hut und Krone. lehne: Der Anführer trägt ihn hinten hochgestellt bis über die Ohren."""
    g = Glied(GELENKE["torso"]); koehlerkragen(g, HALS, gross, lang, 9)
    if lehne:
        h = HALS; linie = weich([(0.60, h - 0.02, 0.10), (0.63, h + 0.02, -0.22), (0.42, h + 0.05, -0.60), (0, h + 0.07, -0.70), (-0.42, h + 0.05, -0.60), (-0.63, h + 0.02, -0.22), (-0.60, h - 0.02, 0.10)], 14); b = Bahn(linie, (0, 1, 0)); hoch = lambda t: np.interp(t, np.linspace(0, 1, 7), [0.16, 0.40, 0.54, 0.58, 0.54, 0.40, 0.16])
        aus = lambda q: b(np.asarray(q) + np.stack([0.16 * q[..., 2], 0 * q[..., 0], 0 * q[..., 0]], -1)); g.huelle([(i / 14, 0.032, hoch(i / 14) / 2 + 0.05, 0.01, 0, hoch(i / 14) / 2 - 0.05) for i in range(15)], ecke=0, biegen=aus, unten=True)  # nach oben etwas nach außen gestellt
        def lehne_(p): x, t, w = b.zurueck(p); return x - 0.16 * w, t, w, hoch(t).astype(F)
        ende = lambda p: p[:, 2] - 0.10  # vorn ist Schluss: Bahn verlängert jede Linie ins Unendliche, das malte zwei dunkle Streifen auf die Brust
        def platte(p): x, t, w, o = lehne_(p); return np.maximum(np.maximum(np.abs(x) - 0.030, ende(p)), np.maximum(w - o, -w - 0.06)) * 0.8 - 0.004
        naht_ = lambda t: np.abs((t * 8 + 0.5) % 1 - 0.5) * 0.27; g.form(lambda p: platte(p) + 0.010 * np.exp(-(naht_(lehne_(p)[1]) / 0.014) ** 2), leder(h + 0.05, h + 0.75, 3)); g.form(lambda p: (lambda x, t, w, o: np.maximum(np.maximum(np.abs(x) - 0.044, ende(p)), np.abs(w - o + 0.045) - 0.045) * 0.8)(*lehne_(p)), VOLK)
    return g


def charcoal(): return {"charcoal_hood": ("head", charcoal_hood()), "charcoal_cape": ("torso", charcoal_cape()), "charcoal_lord": ("torso", charcoal_cape(1.10, 0.18, True))}


# --- Speichern und Ansehen ----------------------------------------------------------------------------------------------

def speichern(ziel, volk, teile, blatt_, netz):
    """Je Teil eine Datei, alle zeigen auf dasselbe Bild. Der Knoten heißt wie das Gelenk, an dem das Teil hängt."""
    os.makedirs(ziel, exist_ok=True)
    for name, (gelenk, _) in teile.items():
        j = {"asset": {"version": "2.0", "generator": "voelker.py"}, "scene": 0, "scenes": [{"name": name, "nodes": [0]}], "nodes": [{"name": gelenk, "mesh": 0}], "meshes": [], "accessors": [], "bufferViews": [], **_stoff(volk)}
        daten = bytearray(); j["meshes"].append({"name": name, "primitives": [_netz(j, daten, netz[name], KOPF_MASS if gelenk == "head" else 1.0)]}); _glb(os.path.join(ziel, name + ".glb"), j, bytes(daten))
    _bild(ziel, volk, blatt_)


if __name__ == "__main__":
    probe = "--probe" in sys.argv; wahl = [a for a in sys.argv[1:] if not a.startswith("-")]
    for mach in (boar, falcon, charcoal):
        if wahl and mach.__name__ not in wahl: continue
        t = time.time(); print(mach.__name__, flush=True); teile = mach(); blatt_, netz = bauen({n: g for n, (_, g) in teile.items()}, BLATT // (2 if probe else 1), 1 if probe else 2)
        for n in teile: print(f"  {n}: {len(netz[n][3])} Dreiecke")
        speichern(os.path.join(PROBE, "voelker") if probe else os.path.join(GRUND, "assets/units/nations"), mach.__name__, teile, blatt_, netz); print(f"  {time.time() - t:.0f} s", flush=True)
