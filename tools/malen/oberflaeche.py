"""Malt die Bedienteile: Rahmen, Knöpfe, Felder, Zeichen, Banner und Zierseil nach assets/ui/, dreimal so fein wie die Grundgröße 1280 x 720.

oberflaeche.py [ordner/] [name …]   ohne Namen alle, ohne Ordner nach assets/ui/. Regeln stehen in STIL.md, Abschnitt „Bedienteile“.
Holz, Seil und Tuch kommen aus denselben Bahnen wie bei den Häusern (hausblatt.py), die Zeichen aus dem Studio der Gegenstände (werkstoffe.py).
"""
import functools, os, sys
import numpy as np
from PIL import Image
import hausblatt, werkstoffe as w
from hausblatt import SEIL, S, ink, rauschen
from malkasten import from_oklab, polygon, rgb, spindle, step, to_linear, tone, turned

K = 6  # so fein wird gemalt, je Punkt der Grundgröße; gespeichert wird halb so fein, also dreifach
TEILE = {  # Name -> Breite, Höhe, dann was links, oben, rechts, unten nicht gestreckt wird (alles in Punkten der Grundgröße)
    "frame": (96, 96, 36, 36, 36, 36), "frame_ground": (576, 336), "head": (96, 44, 28, 6, 28, 10),
    **{n: (48, 44, 12, 10, 12, 14) for n in ("board", "board_hover", "board_pressed", "board_disabled", "board_chosen", "board_quiet", "board_danger", *(f"board_{a}{z}" for a in "bc" for z in ("", "_hover", "_pressed")))},
    **{n: (48, 48, 8, 8, 8, 8) for n in ("field", "field_hover", "field_chosen", "field_done", "field_disabled", "field_magic")},
    **{n: (48, 48, 8, 8, 8, 8) for n in ("field_ready", "field_column", "field_empty", "goal_edge")}, "board_goal": (48, 44, 12, 10, 12, 14),
    "groove": (48, 16, 5, 5, 5, 5), "groove_gold": (48, 16, 5, 5, 5, 5), "fill": (48, 16, 5, 5, 5, 5), "thumb": (16, 48, 5, 5, 5, 5),
    "banner": (560, 200), "ornament": (440, 28),
    "panel": (64, 64, 18, 18, 18, 18), "tie": (24, 64), "band": (180, 36, 76, 10, 76, 10), "key": (28, 26, 8, 7, 8, 10),  # ab hier: was beim Spielen auf dem Bild liegt
    "warning": (112, 44, 36, 14, 36, 12), "warning_gold": (112, 44, 36, 14, 36, 12), "fill_life": (48, 16, 5, 5, 5, 5), "fill_gold": (48, 16, 5, 5, 5, 5),
    "flag": (28, 30), "flag_cloth": (28, 30), "mouse_left": (20, 26), "mouse_right": (20, 26), "mouse_middle": (20, 26), "mouse_wheel": (30, 26), "needle": (16, 12), "close": (28, 28), "nobody": (64, 64), "ribbon": (76, 28, 20, 8, 20, 10), "ribbon_blue": (76, 28, 20, 8, 20, 10),
}
TAFEL, FELD, RAND, SCHRIFT, BLAU, TINTE = (ink(c) for c in ("#2b1f17", "#1c140e", "#8f6a49", "#f4ead6", "#2f57a2", "#1b100b"))
RUND, BRETT, KNIFF, SEILRAND = ink("#7f5434"), ink("#b48953"), ink("#0f1730"), ink("#2a180d")  # KNIFF: Umriss von Tuch
SUN = np.array([-0.62, -0.78])  # dorthin zeigt eine Kante, die Licht bekommt (links oben)
ALLES = np.s_[:, :]


class Blatt:
    """Zeichenblatt mit Deckung. Maße in Punkten der Grundgröße, x nach rechts, y nach unten. Abstandsfelder wie in malkasten.py: innen negativ."""

    def __init__(self, name):
        self.b, self.h = TEILE[name][:2]; self.fest = TEILE[name][2:] or (self.b / 3, self.h / 3) * 2; self.achsen = (1, 0) if TEILE[name][2:] else (); f = (self.h * K, self.b * K)
        self.X, self.Y = np.broadcast_to((np.arange(f[1])[None, :] + 0.5) / K, f), np.broadcast_to((np.arange(f[0])[:, None] + 0.5) / K, f); self.lab = np.zeros((*f, 3)); self.a = np.zeros(f); self.d = np.full(f, -9.0)  # d: Fläche, auf der strich() malen darf

    def bei(self, x0, y0, x1, y1):
        """Ausschnitt als Feld-Nummern, für alles Kleine."""
        return np.s_[max(0, int(y0 * K)):max(0, int(y1 * K) + 1), max(0, int(x0 * K)):max(0, int(x1 * K) + 1)]

    def auf(self, d, farbe, deck=1.0, weich=1.0, bei=ALLES, nur=False):
        """Fläche auftragen. d: Abstandsfeld, weich: Breite des Rands in Arbeitspunkten, nur: bloß dort, wo schon etwas ist."""
        m = np.clip(0.5 - d * K / weich, 0, 1) * deck; a = self.a[bei]
        if nur: self.lab[bei] += (farbe - self.lab[bei]) * (m * (a > 0))[..., None]; return
        neu = m + a * (1 - m); self.lab[bei] += (farbe - self.lab[bei]) * (m / np.maximum(neu, 1e-6))[..., None]; self.a[bei] = neu

    def ton(self, maske, stufe, bei=ALLES):
        """Farbe unter der Maske um Stufen der Farbtreppe heller (wärmer) oder dunkler (kühler). Blau verliert dabei etwas Buntheit, sonst leuchtet sein Schatten."""
        k = (maske * stufe)[..., None]; q = self.lab[bei]; blau = q[..., 2:] < -0.03
        q[...] = np.where(blau, q * (1 + k * 0.045 / np.maximum(q[..., :1], 0.05) * [1, 0.45, 0.45]), q + k * [0.045, 0, 0.0035] + np.minimum(k, 0) * [0, -0.0009, 0.006])

    def strich(self, x, y, lang, dick, winkel, farbe, deck=1.0, bend=0.0, belly=0.5, root=0.1, tip=2.0):
        """Ein Pinselstrich, der an beiden Enden dünn ausläuft, Mitte bei (x, y), 0 Grad = nach rechts, 90 = nach oben. farbe: OKLab oder eine Zahl = Stufe heller oder dunkler."""
        q = lang / 2 + abs(bend) * lang + dick + 1; bei = self.bei(x - q, y - q, x + q, y + q); u, v = self.X[bei] - x, self.Y[bei] - y; w = np.radians(winkel)
        if not u.size: return
        d = np.maximum(turned(spindle(lang, dick, bend=bend, belly=belly, root=root, tip=tip), winkel, -lang / 2 * np.cos(w), lang / 2 * np.sin(w))(u, v), self.d[bei])
        if np.ndim(farbe): self.auf(d, farbe, deck, 1.5, bei, True)
        else: self.ton(np.clip(0.5 - d * K / 2, 0, 1), farbe * deck, bei)

    def riss(self, x, y, lang, dick, winkel, farbe, **art):
        """Riss im Holz: dunkle Kerbe, darunter eine helle Lippe."""
        self.strich(x + 0.2, y + dick * 0.75, lang * 0.92, dick * 0.8, winkel, S(farbe, 1.8), 0.8, **art); self.strich(x, y, lang, dick, winkel, farbe * [0.46, 1.0, 0.75], 1.0, **art)

    def strecken(self):
        """Der Teil, den das Spiel in die Länge zieht, wird zum weichen Übergang zwischen seinen beiden Rändern: kein Ast, kein Punkt, kein breitgezogener Strich."""
        l, o, r, u = self.fest
        for achse in self.achsen:
            von, bis = (int(l * K), int((self.b - r) * K)) if achse else (int(o * K), int((self.h - u) * K))
            for feld in (self.lab, self.a):
                q = np.moveaxis(feld, achse, 0); w = step(np.arange(von, bis) + 0.5, von, bis).reshape(-1, *[1] * (q.ndim - 1)); a, e = q[von - 3:von].mean(0), q[bis:bis + 3].mean(0); q[von:bis] = a * (1 - w) + e * w
        return self

    def bild(self):
        """Fertiges Bild, dreifach fein. Unter dem Durchsichtigen steht die Farbe des Rands, sonst mischt sich beim Verkleinern Schwarz hinein."""
        klein = lambda q: q.reshape(q.shape[0] // 2, 2, q.shape[1] // 2, 2, -1).mean((1, 3)); c, a = klein(from_oklab(self.lab) * self.a[..., None]), klein(self.a)
        return Image.fromarray((np.clip(np.concatenate([np.where(a > 1e-4, c / np.maximum(a, 1e-6), from_oklab(TINTE)), a], -1), 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")


# --- Stoffe: Rundholz, Brett, Seil, Tuch --------------------------------------------------------------------------------

@functools.cache
def bahn(name):
    """Maserung einer Bahn aus hausblatt.py als Abweichung von ihrer Grundfarbe, 512 Punkte je Block."""
    b = hausblatt.MALER[name.rstrip("0123456789")](name); return b.lab - np.median(b.lab, (0, 1))


def krumm(r, laenge, fest, kraft):
    """Von Hand geschält: Die Kante wandert alle paar Punkte ein wenig, im gestreckten Teil bleibt sie ruhig."""
    l, e = fest; x = np.concatenate([np.arange(0, l - 5, 5.0), [l - 2, laenge - e + 2], np.arange(laenge - e + 7, laenge + 5, 5.0)]); y = r.normal(size=len(x)) * kraft; k = len(np.arange(0, l - 5, 5.0)); y[k] = y[k + 1] = 0
    return lambda s: np.interp(s, x, y)


WALZE = ([-1.0, -0.90, -0.80, -0.36, -0.24, 0.12, 0.25, 0.60, 0.72, 0.92, 1.0], [-0.2, 0.7, 1.7, 1.5, 0.4, 0.0, -1.0, -1.4, -2.6, -2.9, -1.5])  # Licht rund um ein Holz: Kante, Lichtband, Mitte, Schatten, Rückschein


def rundholz(b, quer, mitte, radius, farbe, seed, ab, von=0.6, bis=None, um=0.35):
    """Geschältes Rundholz über das ganze Blatt. quer: 0 liegt, 1 steht. ab: hier beginnt die Maserung auf der Bahn, um: so weit ist es um seine Achse gedreht."""
    r = np.random.default_rng(seed); s, q = (b.Y, b.X) if quer else (b.X, b.Y); lang = b.h if quer else b.b; bis = lang - von if bis is None else bis; fest = b.fest[1::2] if quer else b.fest[::2]
    achse, dick = krumm(r, lang, fest, 0.22)(s), radius + krumm(r, lang, fest, 0.28)(s); t = (q - mitte - achse) / dick; ende = np.maximum(von - s, s - bis) + 0.9 * np.abs(t) ** 4 + krumm(r, 14, (5, 5), 0.2)(q - mitte + 7)
    d = np.maximum((np.abs(t) - 1) * radius, ende); stoff = bahn("stange"); hoch, breit = stoff.shape[:2]; at = np.clip(t, -1, 1); ruhe = 0.35 + 0.75 * step(np.maximum(fest[0] - s, s - lang + fest[1]), 0, 16)
    maser = stoff[(np.arcsin(at) * radius * K + um * hoch).astype(int) % hoch, (s * K + ab).astype(int) % breit] * ruhe[..., None]
    wolke = rauschen(b.h * K, b.b * K, max(1, b.b // 12), max(1, b.h // 12), seed) - 0.5; licht = np.interp(at + wolke * 0.22, *WALZE)
    b.auf(d - 1.0, TINTE); b.auf(d, S(farbe, licht) + maser * 1.15); b.ton(np.clip(0.5 - (np.abs(ende + 0.75) - 0.55) * K, 0, 1) * (d < 0), 1.6 - 1.6 * (at > 0.45))


def seil(b, bei, u, v, lang, dick, licht, steig=2.7, tief=0.0, farbe=SEIL):
    """Gedrehtes Seil: u läuft am Seil entlang, v quer dazu, licht -1..1 quer über das Seil. Schräge Stränge, dazwischen dunkle Ritzen."""
    t = np.clip(v / dick * 2, -1, 1); p = (u / steig - t * 0.55 + 100) % 1; strang = 1 - np.abs(p - 0.5) * 2; e = 1.3; d = np.hypot(np.maximum(np.abs(u) - lang / 2 + e, 0), np.maximum(np.abs(v) - dick / 2 + e, 0)) - e
    b.auf(d - 0.75, SEILRAND, 1, 1, bei); b.auf(d, S(farbe, np.where(strang < 0.24, -4.8, np.where((p < 0.5) & (strang < 0.95), 1.6, -0.1)) + np.where(licht > 0.45, 1.0, np.where(licht < -0.35, -1.8, 0)) - tief), 1, 1, bei)


def windung(b, x0, y0, x1, y1, dick=4.4, bauch=0.0, steig=2.7, enden=3.4, schatten=0.5):
    """Seil von Punkt zu Punkt über ein Holz. An den Enden (enden: wie stark) dreht es sich weg ins Dunkle."""
    lang, w = np.hypot(x1 - x0, y1 - y0), np.arctan2(y1 - y0, x1 - x0); c, s = np.cos(w), np.sin(w); mx, my = (x0 + x1) / 2, (y0 + y1) / 2; bei = b.bei(min(x0, x1) - 6, min(y0, y1) - 6, max(x0, x1) + 7, max(y0, y1) + 7)
    def lage(dx, dy): x, y = b.X[bei] - mx - dx, b.Y[bei] - my - dy; u = x * c + y * s; return u, y * c - x * s - bauch * (1 - (2 * u / lang) ** 2)
    u, v = lage(0.9, 1.5); b.auf(np.maximum(np.abs(u) - lang / 2, np.abs(v) - dick / 2) - 0.3, S(TINTE, 0.5), schatten, 8, bei, True); u, v = lage(0, 0)
    seil(b, bei, u, v, lang, dick, np.clip(v / dick * 2, -1, 1) * (c * SUN[1] - s * SUN[0]), steig, enden * np.clip((np.abs(u) - lang / 2 + 3.4) / 3.4, 0, 1) ** 1.6)


def vieleck(b, pts, r=0.0, dx=0.0, dy=0.0):
    """Abstandsfeld eines Vielecks. polygon() rechnet in Blöcken und kennt nur Abstände bis 3, darum durch 100."""
    return polygon(np.asarray(pts, float) / 100, r / 100)((b.X - dx) / 100, (b.Y - dy) / 100) * 100


def schnitt(b, x0, y0, x1, y1, ecke, seed):
    """Umriss eines von Hand gesägten Bretts: vier verschieden gekappte Ecken. Wo gestreckt wird, sind beide Seiten gleich hoch."""
    r = np.random.default_rng(seed); c, e = r.uniform(0.65, 1.45, (4, 2)) * ecke, r.uniform(0, 0.35, (4, 2)); l, o, re, u = b.fest; re, u = b.b - re, b.h - u
    return vieleck(b, [(x0 + e[0, 0], y0 + c[0, 0]), (x0 + c[0, 1], y0 + e[0, 1]), (l, y0), (re, y0), (x1 - c[1, 0], y0 + e[1, 0]), (x1 - e[1, 1], y0 + c[1, 1]), (x1, o), (x1, u),
                    (x1 - e[2, 0], y1 - c[2, 0]), (x1 - c[2, 1], y1 - e[2, 1]), (re, y1), (l, y1), (x0 + c[3, 0], y1 - e[3, 0]), (x0 + e[3, 1], y1 - c[3, 1]), (x0, u), (x0, o)])


def fase(b, d, breite, hell, dunkel, ab=0.0):
    """Abgeschrägte Kante innen am Umriss entlang, ab: so weit drinnen beginnt sie. Oben links hell, unten rechts dunkel, an den Ecken scharf geknickt."""
    gy, gx = np.gradient(d); licht = (gx * SUN[0] + gy * SUN[1]) / (np.hypot(gx, gy) + 1e-9); b.ton(np.clip(0.5 + np.minimum(-d - ab, breite + ab + d) * K, 0, 1), np.where(licht > 0, licht * hell, -licht * dunkel))


def falte(b, x, fuss, spitze, breite, neigung=0.0, kraft=1.0, bend=0.0):
    """Falte im hängenden Tuch vom breiten Fuß (Höhe) zur Spitze: ein Schattenkeil, an seiner linken Kante der dunkle Grund, daneben der helle Rücken."""
    y, l, w = (fuss + spitze) / 2, abs(fuss - spitze), (90 if fuss > spitze else -90) + neigung; s = np.sign(spitze - fuss); art = dict(bend=bend, belly=0.12, root=0.85, tip=1.15)
    b.strich(x + breite * 0.42, y, l, breite, w, -1.1 * kraft, **art); b.strich(x + breite * 0.08, y - s * l * 0.02, l * 0.94, breite * 0.34, w, -1.5 * kraft, **art); b.strich(x - breite * 0.42, y - s * l * 0.05, l * 0.86, breite * 0.5, w, 1.3 * kraft, **art)


def rolle(b, oben, mitte):
    """Tuch, das über einem Rundholz liegt: Lichtband oben, unter dem Holz weicht es zurück in den Schatten."""
    y = b.Y; band = lambda a, e, w=0.35: step(y, a - w, a + w) * (1 - step(y, e - w, e + w)); u = mitte + 7.4
    b.ton(step(y, oben + 0.8, oben + 1.6) * (1 - step(y, mitte - 5.6, mitte - 3.0)), 1.3); b.ton(band(mitte + 3.4, u + 1.6, 0.6), -1.1); b.ton(band(u - 1.4, u + 0.4), -1.3)


# --- Fenster ------------------------------------------------------------------------------------------------------------

def wander(r, n, wellen, kraft):
    """Linie, die am Ende dort ankommt, wo sie anfing: So passt unten an oben."""
    s = np.arange(n) / n * 2 * np.pi; return (sum(r.normal() / k ** 0.7 * np.sin(k * s + r.uniform(0, 6.28)) for k in range(1, wellen + 1)) * kraft / 1.6)[:, None]


def frame_ground(b):
    """Die Wand hinter jedem Fenster: zwölf breite dunkle Bretter, zwischen hell und dunkel liegen keine 5 % Helligkeit. Sie ist größer als das größte Fenster, darum sieht
    man keine Wiederholung, und halb so fein wie der Rest (SharpBox.COARSE): Ein Punkt hier sind zwei im Fenster. Zum Rand hin dunkler macht sie erst frame."""
    r = np.random.default_rng(11); n = len(b.X); zeile = np.arange(n)[:, None]; b.auf(b.d, tone(TAFEL, 0.014)); stufe = np.zeros_like(b.X)
    breit = r.permutation(np.linspace(82, 110, 12)); x = np.r_[0, np.cumsum(breit * b.b / breit.sum())]; kante = [wander(r, n, 7, 0.2) for _ in breit]; ton = r.permutation(np.linspace(-0.13, 0.13, 12))
    for k in range(12):
        bei = np.s_[:, int(x[k] * K):int(x[k + 1] * K)]; w = x[k + 1] - x[k]; t = b.X[bei] - x[k]
        mark = w * r.uniform(-0.3, 1.3) + wander(r, n, 3, 3.0); tief = np.hypot(r.uniform(8, 30) + wander(r, n, 2, 11.0), 7)  # Maserung = Jahresringe um das Mark; tief: so weit liegt es hinter dem Schnitt
        ringe = np.cumsum(r.uniform(2.5, 6.5, 40)); q = np.hypot(t - mark, tief); nr = np.minimum(np.searchsorted(ringe, q), 39); weg = ringe[nr] - q
        druck = np.hstack([np.clip(0.5 + wander(r, n, 7, 0.5), 0, 1) for _ in ringe])[zeile, nr] * r.uniform(0.45, 1, 40)[nr]  # jede Linie wird unterwegs stärker und schwächer wie ein Pinselstrich
        f = ton[k] + 0.1 * np.sin(q / 10.5 + k) - 0.62 * druck * np.exp(-(weg / (0.35 + 0.85 * druck)) ** 2) + 0.2 * druck * np.exp(-((weg - 1.6) / 0.8) ** 2)
        links, rechts = t - kante[k], w + kante[(k + 1) % 12] - t; f += 0.4 * np.clip(0.55 + wander(r, n, 9, 0.6), 0.1, 1) * np.exp(-((links - 0.75) / 0.4) ** 2) - 0.34 * np.exp(-np.maximum(rechts, 0) / 1.4)
        fuge = np.clip(1.1 - 2 * np.minimum(links, rechts), 0, 1); stufe[bei] = f * (1 - fuge) - 1.15 * fuge
    b.lab *= 1 + 0.187 * stufe[..., None]


def frame(b):
    """Vier Rundhölzer mit Seil. Innen ist das Bild durchsichtig, dort liegt frame_ground darunter; hier kommt nur der Schatten der Hölzer dazu und dass es zum Rand hin dunkler wird."""
    x, y = b.X, b.Y; innen = np.maximum(np.maximum(12 - x, x - 84), np.maximum(12 - y, y - 84))
    for mitte, seed, ab, um in ((10.5, 1, 300, 0.30), (85.5, 2, 900, 0.62)): rundholz(b, 1, mitte, 7, tone(RUND, (0.0, 0.008)[seed - 1]), seed, ab, um=um)
    for m in (10.5, 85.5): b.auf(np.maximum(np.abs(x - 48) - 100, np.abs(y - m - 2.2) - 7.0), TINTE, 0.5 * (np.abs(np.abs(x - 48) - 37.5) < 7.2), 9, nur=True)  # Schatten der liegenden Hölzer auf den stehenden
    for mitte, seed, ab, um in ((10.5, 3, 1500, 0.40), (85.5, 4, 700, 0.75)): rundholz(b, 0, mitte, 7, tone(RUND, (0.012, -0.008)[seed - 3]), seed, ab, um=um)
    r = np.random.default_rng(5); windung(b, 13.5, 15.0, 12.2, 27.5, 3.6, 0.9, enden=0); zotteln(b, 12.2, 26.6, -92, 5.0, 2.6, 24); windung(b, 83.0, 82.0, 69.5, 86.2, 3.6, -1.0, enden=0); zotteln(b, 70.3, 86.1, 184, 5.0, 2.6, 24)  # zwei lose Enden
    for mx, my, s in ((10.5, 10.5, 1), (85.5, 10.5, -1), (10.5, 85.5, -1), (85.5, 85.5, 1)):  # drei Windungen quer über jede Ecke
        for k in (-1, 1, 0):
            a, l = 4.5 * k + r.normal() * 0.2, 9.5 - 1.4 * abs(k) + r.normal() * 0.25; w = r.normal() * 0.05; cx, cy = mx + a * 0.707, my + a * 0.707 * s; dx, dy = l * np.cos(np.pi / 4 + w), l * np.sin(np.pi / 4 + w) * s
            windung(b, cx - dx, cy + dy, cx + dx, cy - dy, bauch=0.5 * k)
    b.strecken(); b.achsen = ()  # was jetzt kommt, darf auch im gestreckten Teil verlaufen: So reicht der dunkle Rand in jedem Fenster gleich weit hinein
    schatten = np.clip(1 - np.minimum((x - 17.5) / 5.5, (y - 17.5) / 7.0), 0, 1) ** 1.6; licht = np.clip(1 - np.minimum(78.5 - x, 78.5 - y) / 3.0, 0, 1) ** 2 * 0.6; fern = lambda s: 1 - np.clip(1 - (12 - np.abs(s - 48)) / 9, 0, 1) ** 2
    m = np.maximum.reduce([0.52 * schatten, 0.52 * licht, 0.17 * (1 - fern(x) * fern(y))]) * (1 - b.a) * (innen < 0); b.a += m; b.lab += (ink("#0c0704") - b.lab) * (m / np.maximum(b.a, 1e-6))[..., None]


def zotteln(b, x, y, winkel, lang, breit, faecher, zahl=5, dick=1.1):
    """Ausgefranstes Seilende: Strähnen nebeneinander über die Breite des Seils, faecher = Grad zwischen der ersten und der letzten."""
    d = b.d; b.d = np.full_like(d, -9.0); bei = b.bei(x - lang * 2, y - lang * 2, x + lang * 2, y + lang * 2)
    for rand in (1, 0):
        r = np.random.default_rng(int(x * 7 + y))
        for k in range(zahl):
            o = k / (zahl - 1) - 0.5; w = winkel + o * faecher + r.normal() * 3; l = lang * r.uniform(0.75, 1.2); c, s = np.cos(np.radians(w)), np.sin(np.radians(w)); f = turned(spindle(l, dick, bend=r.normal() * 0.06, belly=0.3, root=0.9, tip=2.6), w)(b.X[bei] - x + o * breit * s, b.Y[bei] - y + o * breit * c)
            b.auf(f - 0.6 * rand, SEILRAND if rand else S(SEIL, (0.9, -1.0, 0.5, -1.5, 1.2)[k % 5]), 1, 1, bei)
    b.d = d


def head(b):
    b.achsen = (1,); links = [(2.2, 1.6), (1.3, 5), (1.2, 11), (2.6, 18), (3.2, 25), (2.7, 33), (3.9, 39.8)]; rechts = [(92.6, 40.0), (93.4, 34), (92.7, 26), (93.6, 18), (94.8, 11), (94.6, 5), (93.7, 1.7)]
    unten = [(9, 41.1), (15.5, 40.3), (22, 40.9), (28, 40.6), (68, 40.6), (74.5, 41.0), (81, 40.2), (88, 41.0)]; pts = links + unten + rechts + [(88, 1.2), (68, 1.2), (28, 1.2), (8, 1.2)]
    d = vieleck(b, pts); b.auf(vieleck(b, pts, 0, 0.6, 2.0), TINTE, 0.55, 12); b.auf(d - 0.95, KNIFF); b.auf(d, BLAU); b.d = d; tief = np.interp(b.X[0], *np.array([(-9, 39.8)] + unten + [(99, 40.0)]).T)[None, :] - b.Y
    b.auf(np.abs(tief - 4.3) - 2.1, S(BLAU, -2.4), nur=True); b.auf(np.abs(tief - 4.3) - 1.55, SCHRIFT, nur=True); b.ton(np.clip(0.5 - (np.abs(tief - 3.1) - 0.35) * K, 0, 1) * (d < 0), -1.4); rolle(b, 1.2, 10.5)
    falte(b, 8.4, 41.5, 3.5, 4.6, -2, 1.0, 0.03); falte(b, 16.8, 40.6, 17, 3.2, 4, 0.8); falte(b, 13.5, 2, 13, 2.2, -4, 0.7); falte(b, 86.6, 41.5, 4.5, 4.2, 2, 1.0, -0.03); falte(b, 77.6, 40.6, 19, 3.0, -4, 0.8); falte(b, 81.6, 2, 12, 2.0, 5, 0.7); fase(b, d, 0.7, 1.6, -1.6)


# --- Knöpfe -------------------------------------------------------------------------------------------------------------

def faser(b, y, dick, stufe, seed):
    """Eine Faser im Brett: an den Enden krumm und verschieden dick, im gestreckten Teil gerade."""
    r = np.random.default_rng(seed); w, p = krumm(r, b.b, b.fest[::2], 0.35), krumm(r, b.b, b.fest[::2], 0.45); b.ton(np.clip(0.5 - (np.abs(b.Y - y - w(b.X)) - dick / 2 * (1 + p(b.X))) * K / 2, 0, 1) * (b.d < 0), stufe)


SAEGE = (  # drei Bretter für Knöpfe, die übereinander hängen: je Startwert für die gekappten Ecken, für die Fasern und die Risse (x, y, lang, dick, Winkel), ganz in den Ecken (strecken)
    (11, 40, ((43.6, 5.8, 8.0, 1.0, 182), (5.0, 33.4, 9.0, 1.2, 1.5))), (17, 60, ((4.8, 6.4, 8.6, 1.1, -2), (43.2, 32.8, 7.0, 0.9, 178))), (23, 80, ((3.8, 35.0, 6.0, 1.0, 2),)))


def brett(b, farbe=BRETT, oben=1.0, dicke=3.4, hell=1.9, dunkel=-1.7, maser=1.0, kante=ink("#7f4f2d"), art=0):
    """Knopf: ein Brett mit Fase, unten sieht man seine Kante. oben: so weit liegt es unter dem Bildrand, dicke: so viel Kante, art: welches aus SAEGE."""
    ecken, fasern, risse = SAEGE[art]; unten = b.h - 1.1; ganz = schnitt(b, 1, oben, 47, unten, 2.3, ecken); d = b.d = schnitt(b, 1, oben, 47, unten - dicke, 2.3, ecken); o = oben - 1
    b.auf(ganz - 0.95, TINTE); b.auf(ganz, kante); b.ton(step(b.Y, unten - dicke * 0.55 - 0.2, unten - dicke * 0.55 + 0.2) * (ganz < 0), -1.8); b.auf(d - 0.4, S(kante, -3.0), nur=True); b.auf(d, farbe); b.ton((d < 0) * np.clip(0.55 - b.Y / 40, -0.5, 0.5), 0.7)
    for k, (y, dick, stufe) in enumerate(((4.6, 0.9, -1.1), (6.0, 0.6, 0.8), (8.2, 0.6, -0.8), (32.0, 0.6, -0.8), (33.5, 0.6, 0.8), (35.3, 1.0, -1.2))): faser(b, y + o, dick, stufe * maser, fasern + k)
    for x, y, lang, dick, w in risse: b.riss(x, y + o, lang, dick, w, farbe, root=0.8, belly=0.2, tip=1.4)
    fase(b, d, 1.7, hell, dunkel); return d


def board(b, art=0): brett(b, art=art)


def board_hover(b, art=0):
    d = brett(b, ink("#d8b07a"), art=art); b.auf(np.abs(d + 1.0) - 0.8, ink("#fff3dc")); fase(b, d, 1.8, 0.0, -0.9)


def board_pressed(b, art=0):
    b.auf(schnitt(b, 1, 1, 47, 42.9, 2.3, SAEGE[art][0]) - 0.95, TINTE, 0.85); d = brett(b, ink("#a97f4e"), 3.2, 1.5, -1.4, 1.0, art=art)
    b.ton((d < 0) * (1 - step(b.Y, 5.4, 6.4)), -1.7); b.ton((d < 0) * (1 - step(b.X, 2.6, 3.4)), -1.0)


def board_disabled(b): brett(b, ink("#54483d"), 2.0, 1.2, 0.5, -0.6, 0.5, ink("#2f2620"))


def board_quiet(b): brett(b, ink("#705236"), kante=ink("#3f2b1a"))  # Nebensache: dasselbe Brett aus dunklem Holz


def board_danger(b): brett(b, ink("#8c3428"), kante=ink("#4a1912"))  # zerstört etwas: rotbraun gestrichen


def beschlag(b, d, unten=4.5):
    """Goldener Beschlag rund um eine Fläche d, an jeder Ecke ein Nagel. Heißt überall: Das ist ein Ziel. unten: so weit ist der Bildrand dort vom Beschlag weg."""
    i = d + 3.0; b.auf(np.maximum(d, -i), ink("#e3a92f"), nur=True); b.auf(np.abs(i) - 0.45, ink("#5a3410"), nur=True)
    fase(b, d, 1.2, 2.6, -1.4); fase(b, d, 1.0, -1.2, 1.4, 1.9); b.ton(np.clip(0.5 - (np.abs(i + 0.9) - 0.5) * K / 2, 0, 1) * (b.Y < 20), -0.9)
    for x, y in ((3.6, 3.6), (b.b - 3.6, 3.6), (3.6, b.h - 3.6 - unten), (b.b - 3.6, b.h - 3.6 - unten)): n = np.hypot(b.X - x, b.Y - y) - 1.7; b.auf(n - 0.7, ink("#5a3410"), nur=True); b.auf(n, ink("#f3cd62"), nur=True); b.auf(np.hypot(b.X - x + 0.5, b.Y - y + 0.55) - 0.65, ink("#fff3cf"), nur=True)


def board_goal(b): beschlag(b, brett(b, ink("#d8b27c"), hell=0.0, dunkel=0.0, maser=1.3))  # „Aufsteigen“, das Ziel einer Spalte


def goal_edge(b):
    """Derselbe Beschlag ohne Fläche: Er liegt über der Kachel, die als Nächstes dran ist."""
    d = schnitt(b, 1, 1, b.b - 1, b.h - 1, 1.8, 21); b.auf(d - 0.95, TINTE); beschlag(b, d, 0.0)
    nagel = np.hypot(np.minimum(b.X, b.b - b.X) - 3.6, np.minimum(b.Y, b.h - b.Y) - 3.6) - 2.4; b.a *= np.maximum(np.clip(0.5 - np.minimum(-3.45 - d, nagel) * K, 0, 1), 0.45 * np.clip(1 + (d + 3.4) / 2.2, 0, 1))


def board_chosen(b):
    """Der Hauptknopf: heller als das Tuch im Fensterkopf und mit breitem hellem Saum, damit er auch im Graubild vor den Holzbrettern liegt."""
    d = brett(b); b.auf(d - 0.4, KNIFF); b.auf(d, ink("#396ac0")); b.ton((d < 0) * (1 - step(b.Y, 3, 11)), 0.9); b.ton((d < 0) * step(b.Y, 28, 38), -0.7)
    b.auf(np.abs(d + 1.55) - 1.3, ink("#fff3da")); fase(b, d, 2.8, 0.0, -0.8)
    for x, y, w in ((4.6, 4.6, -42), (43.4, 4.8, 222), (4.6, 34.6, 40), (43.2, 34.2, 140)): b.strich(x + 0.5, y + 0.8, 7.5, 1.6, w, -2.0, root=0.7, belly=0.2, tip=1.3); b.strich(x - 0.3, y - 0.5, 6.0, 1.0, w, 1.6, root=0.7, belly=0.2, tip=1.3)


# --- Felder und Rinnen --------------------------------------------------------------------------------------------------

def fach(b, grund, rand, hell=1.5, dunkel=-1.9, tief=1.0, breite=2.0, ecke=1.8, aussen=0.85):
    """Vertieftes Feld: ein schmaler Holzrand, dahinter fällt von links oben Schatten hinein."""
    d = schnitt(b, 0.9, 0.9, b.b - 0.9, b.h - 0.9, ecke, 21); r = 0.9 + breite; i = b.d = schnitt(b, r, r, b.b - r, b.h - r, ecke * 0.75, 22); b.auf(d - 0.8, TINTE, aussen); b.auf(d, rand); fase(b, d, breite, hell, dunkel); b.auf(i - 0.4, S(TINTE, -0.4)); b.auf(i, grund)
    for dx, dy, k in ((1.0, 1.3, -1.3), (2.0, 2.7, -0.8)): b.ton(np.clip(0.5 + (np.roll(i, (round(dy * K), round(dx * K)), (0, 1))) * K / 3, 0, 1) * (i < 0), k * tief)
    b.ton(np.clip(0.5 + (np.roll(i, (-round(0.8 * K), -round(0.7 * K)), (0, 1))) * K / 2, 0, 1) * (i < 0), 1.0 * tief); return i


def field(b): fach(b, FELD, RAND)
def field_hover(b): i = fach(b, ink("#2b2018"), ink("#f1d9b0"), 1.2, -1.6)
def field_disabled(b): fach(b, ink("#211912"), ink("#574433"), 0.5, -0.9, 0.0, 1.3)
def field_done(b): fach(b, ink("#1f2417"), ink("#6d984e"), 1.0, -1.6, 0.7, 1.7)  # erledigt: tritt zurück, nur Rand und Haken sind grün


def field_ready(b):
    """Geht jetzt: ein Rand aus blauem Tuch, drei Punkte breit, mit heller Kante. Derselbe Stoff wie das Tuch über den Fenstern und der Hauptknopf."""
    fach(b, ink("#20273a"), ink("#3b6cc4"), 1.0, -1.5, 0.8, 3.1); d = schnitt(b, 0.9, 0.9, b.b - 0.9, b.h - 0.9, 1.8, 21); b.auf(np.abs(d + 0.75) - 0.45, ink("#c6d8fb"))


def field_column(b): fach(b, ink("#1a120c"), ink("#4f3a29"), 0.7, -1.0, 0.6, 1.3)  # Grund einer ganzen Spalte: halb so hell wie der Rand einer Kachel, sonst sieht man die Linien davor nicht


def field_empty(b):
    """Leerer Speicherplatz: ein heller Rand, darin nur ein Schatten auf der Bretterwand. Ein dunkles Feld ohne Inhalt sähe aus wie ein schwarzer Balken."""
    i = fach(b, FELD, ink("#a07a58"), 1.4, -1.7, 0.6); b.a *= 1 - 0.68 * step(-i, 0.0, 1.2)


def field_chosen(b):
    i = fach(b, ink("#264a8c"), SCHRIFT, 0.4, -1.4); b.auf(np.abs(i + 2.5) - 0.4, ink("#7d9bd6"), 0.75)  # Naht: Auch leer sieht man, dass es Tuch ist


def field_magic(b):
    i = fach(b, FELD, ink("#a666ff"), 1.6, -2.2); b.auf(np.abs(i + 1.9) - 0.45, ink("#7a48c4"))


def groove(b, grund=ink("#17100b"), rand=ink("#6b4c33")): fach(b, grund, rand, 0.6, 1.6, 1.0, 1.2, 3.0, 0.7)
def groove_gold(b): groove(b, ink("#46320f"), ink("#b98a34"))  # Stand eines Ziels: Auch leer ist es ein goldener Balken und kein schwarzer Schlitz


def fill(b, farbe=BLAU, umriss=KNIFF):
    d = schnitt(b, 2.5, 2.5, 45.5, 13.5, 2.2, 22); b.auf(d - 0.3, umriss); b.auf(d, farbe); b.ton((d < 0) * (1 - step(b.Y, 4.6, 5.0)), 2.4); b.ton((d < 0) * step(b.Y, 10.9, 11.3), -1.7)


def fill_life(b): fill(b, ink("#c23a2c"), ink("#2a0b0c"))
def fill_gold(b): fill(b, ink("#e0a02c"), ink("#2b1708"))


def thumb(b):
    d = b.d = schnitt(b, 1, 1, 15, 47, 1.9, 23); f = tone(RUND, 0.09); b.auf(d - 0.95, TINTE); b.auf(d, f); x = b.X; b.ton((d < 0) * step(x, 2.0, 2.4) * (1 - step(x, 4.3, 4.8)), 1.8); b.ton((d < 0) * step(x, 11.2, 11.7), -1.4); b.ton((d < 0) * step(x, 13.0, 13.4), -1.3); fase(b, d, 0.8, 0.8, -0.6)


# --- Banner und Zierseil ------------------------------------------------------------------------------------------------

def banner(b):
    rundholz(b, 0, 10.5, 7, RUND, 6, 200, 2.0, um=0.45)
    links = [(15.0, 1.6), (14.4, 9), (15.6, 18), (16.6, 50), (15.4, 90), (16.8, 135), (15.8, 179)]; saum = [(58, 188.5), (103, 197.4), (146, 189.0), (192, 180.8), (236, 189.6), (281, 198.0), (325, 189.2), (369, 180.2), (412, 188.6), (457, 197.0), (500, 188.8)]
    rechts = [(544.4, 179.4), (543.2, 134), (544.8, 88), (543.6, 48), (544.6, 18), (545.6, 9), (545.0, 1.6)]; pts = links + saum + rechts; d = vieleck(b, pts); lang = vieleck(b, [(x, y if y > 2 else -60) for x, y in pts])
    b.auf(d - 1.0, KNIFF); b.auf(d, BLAU); b.d = d; 
    for x, y0, y1, breit, k in ((62, 10, 170, 46, 0.30), (118, 40, 215, 40, 0.28), (194, 0, 185, 20, -0.42), (246, 60, 215, 34, 0.26), (312, 14, 200, 44, 0.30), (367, 20, 183, 22, -0.42), (430, 50, 215, 40, 0.28), (484, 6, 160, 38, 0.28), (150, 90, 188, 12, -0.32), (404, 70, 187, 13, -0.32), (283, 0, 120, 14, -0.28)):
        b.strich(x, (y0 + y1) / 2, y1 - y0, breit, -90 + (x - 280) * 0.012, k, belly=0.6, root=0.5, tip=2.2)  # breite, ruhige Bahnen: über den Spitzen hell, über den Kerben dunkel
    b.auf(np.abs(lang + 7.0) - 2.2, S(BLAU, -2.2), nur=True); b.auf(np.abs(lang + 7.0) - 1.6, SCHRIFT, nur=True); b.ton(np.clip(0.5 - (np.abs(lang + 5.8) - 0.35) * K, 0, 1) * (d < 0), -1.2); rolle(b, 1.2, 10.5)
    for x in (103, 281, 457): b.auf(np.maximum(np.abs(b.X - x) / 5.0 + np.abs(b.Y - 181.5) / 3.6 - 1, 0 * b.X - 9) * 3, SCHRIFT, nur=True)
    for x, y0, y1, w, n, k in ((29, 2, 158, 6.0, 0.8, 1.0), (41, 2, 92, 4.6, -0.8, 0.8), (35, 190, 118, 6.0, -2.0, 0.7), (530, 2, 146, 6.0, -0.7, 1.0), (518, 2, 80, 4.6, 0.9, 0.8), (524, 188, 112, 6.0, 2.0, 0.7), (191, 184, 142, 6, 2, 0.8), (368, 184, 136, 6, -2, 0.8), (118, 2, 30, 3.5, 3, 0.7), (246, 2, 26, 3.0, -4, 0.6), (402, 2, 31, 3.5, 3, 0.7)): falte(b, x, y0, y1, w, n, k)
    fase(b, d, 0.8, 1.6, -1.8)
    for x, w in ((8.2, 0.5), (551.2, -0.6)): windung(b, x - w, 19.0, x + w, 2.0, 4.2); windung(b, x + 4.0 - w, 19.2, x + 4.0 + w, 1.8, 4.2)


def ornament(b):
    """Zierseil unter dem Schriftzug, so breit wie er (MainMenu.LETTERING): in der Mitte eine Sonne, dazwischen zwei Knoten."""
    bei = np.s_[:, :]; m = b.b / 2; y = b.Y - 14 - 0.8 * np.sin(b.X / 31) - 0.4 * np.sin(b.X / 13 + 1); zotteln(b, 15, 14.6, 182, 10.5, 5.0, 48, 7, 1.7); zotteln(b, b.b - 15, 13.6, -3, 10.5, 5.0, 48, 7, 1.7); seil(b, bei, b.X - m, y, b.b - 26, 7.0, -y / 3.5, 4.4)
    for x, s in ((14.5, 1), (b.b - 14.5, 1)): windung(b, x - 1.2, 19.4, x + 1.2, 8.4, 3.0, 0, 2.0, 1.5)
    for x, s in ((b.b * 0.27, 1), (b.b * 0.73, -1)): windung(b, x - 8.5 * s, 9.0, x + 3 * s, 19.8, 7.0, 0, 4.0); windung(b, x - 2.0 * s, 8.4, x + 9 * s, 18.4, 7.0, 0, 4.0); windung(b, x - 6.0 * s, 20.6, x + 6.5 * s, 7.4, 7.2, 0.8 * s, 4.2)
    X, Y = b.X - m, b.Y - 14; q = np.hypot(X, Y); w = np.arctan2(Y, X); rand = 12.5 + 0.25 * np.sin(3 * w + 1) + 0.18 * np.sin(7 * w); d = b.d = q - rand; b.auf(np.hypot(X - 0.8, Y - 1.4) - 12.8, TINTE, 0.5, 9, nur=True); b.auf(d - 0.95, TINTE); b.auf(d, RUND); fase(b, d, 1.7, 1.6, -2.0); holz = ink("#c08f58"); i = d + 1.9; b.auf(i - 0.4, S(RUND, -3.2)); b.auf(i, holz)
    b.ton(np.clip(0.5 - (np.abs(np.hypot(X + 0.5, Y - 0.4) - 9.2 + 0.2 * np.sin(4 * w)) - 0.22) * K, 0, 1) * (i < 0), -1.3); fase(b, i, 0.8, -1.6, 1.2)
    p = (w / (2 * np.pi) * 8 + 0.25) % 1 - 0.5; strahl = np.maximum(np.abs(p) * 2 * np.pi / 8 * q - np.interp(q, [5.4, 9.3], [1.6, 0.35]), np.maximum(5.4 - q, q - 9.3)); sonne = np.minimum(q - 4.2, strahl); b.auf(sonne - 0.7, ink("#5b3418")); b.auf(sonne, ink("#ffd76a")); b.ton((sonne < 0) * step(X * SUN[0] + Y * SUN[1], -1.2, -0.6) * -1 + (sonne < 0), -1.6)


# --- Beim Spielen auf dem Bild: leiser als die Fenster, dieselben Stoffe -------------------------------------------------

def panel(b):
    """Tafel: der kleine Bruder des Fensterrahmens. Dünne Stangen, an jeder Ecke zwei Windungen, dazwischen dunkles Holz, durch das man die Welt gerade noch ahnt."""
    x, y = b.X, b.Y; innen = np.maximum(np.maximum(4 - x, x - b.b + 4), np.maximum(4 - y, y - b.h + 4)); b.auf(innen, TAFEL, 0.9)
    b.ton(np.clip(1 - np.minimum((x - 7.2) / 4.5, (y - 7.2) / 5.5), 0, 1) ** 1.6 * (innen < 0), -1.5); m, e = 4.6, b.b - 4.6
    for mitte, seed, ab, um in ((m, 51, 240, 0.30), (e, 52, 820, 0.62)): rundholz(b, 1, mitte, 2.9, tone(RUND, 0.02), seed, ab, um=um)
    for mitte, seed, ab, um in ((m, 53, 1400, 0.40), (e, 54, 610, 0.75)): rundholz(b, 0, mitte, 2.9, tone(RUND, 0.03), seed, ab, um=um)
    r = np.random.default_rng(55)
    for mx, my, s in ((m, m, 1), (e, m, -1), (m, e, -1), (e, e, 1)):
        for k in (-1, 1):
            a, l = 1.75 * k + r.normal() * 0.15, 4.9 + r.normal() * 0.2; w = np.pi / 4 + r.normal() * 0.06; cx, cy = mx + a * 0.707, my + a * 0.707 * s
            windung(b, cx - l * np.cos(w), cy + l * np.sin(w) * s, cx + l * np.cos(w), cy - l * np.sin(w) * s, 2.9, 0.3 * k, 2.1, 2.4)


def tie(b):
    """Seil, das zwei Tafeln nebeneinander zusammenbindet: vier Windungen in der Mitte, die Ecken haben ihre eigenen."""
    for k, dx in ((-3, 0.5), (3, -0.4), (-1, -0.2), (1, 0.3)): windung(b, 3.4 + dx, 32 + k * 1.75 + 0.8, 20.6 + dx, 32 + k * 1.75 - 0.8, 3.9, -0.4, 2.4, 3.2)


def band(b):
    """Streifen unter Text: ein Strich mit dem breiten Pinsel. Die Borsten laufen an beiden Enden verschieden weit aus."""
    b.achsen = (1,); d = np.maximum(np.abs(b.X - 90) - 26, np.abs(b.Y - 18) - 16.8)
    for seite, x0 in ((180, 72), (0, 108)):
        r = np.random.default_rng(61 + seite)
        for k in range(10):
            y = 3.5 + k * 3.2; lang = 40 + 28 * np.sin(np.pi * (k + 1.1) / 11) * r.uniform(0.55, 1.15); d = np.minimum(d, turned(spindle(lang, 4.7, bend=r.normal() * 0.012, belly=0.3, root=1.0, tip=2.8), seite + r.normal() * 0.8, x0, y)(b.X, b.Y))
    b.auf(d, ink("#17100b"), 0.76, 3); b.a *= 0.30 + 0.70 * step(np.minimum(b.X, b.b - b.X), 0, 76)


def key(b):
    """Tastenkappe: ein Klötzchen helles Holz, unten sieht man seine Kante."""
    kante = ink("#7f4f2d"); ganz = schnitt(b, 1, 1, 27, 25, 2.6, 71); d = b.d = schnitt(b, 1, 1, 27, 21.2, 2.6, 71); b.auf(ganz - 0.95, TINTE); b.auf(ganz, kante); b.ton(step(b.Y, 23.0, 23.4) * (ganz < 0), -1.8)
    b.auf(d - 0.4, S(kante, -3.0), nur=True); b.auf(d, ink("#dcb780")); fase(b, d, 1.7, 1.7, -1.5)


def warning(b, farbe=ink("#a42e27"), umriss=ink("#2a0c0d"), saum=SCHRIFT):
    """Warnung: Tuch an einer Stange, der kleine Bruder des Banners. Steht unter dem Kompass."""
    b.achsen = (1,); rundholz(b, 0, 6.2, 3.3, RUND, 81, 400, 1.2, um=0.45)
    links = [(9.4, 1.4), (8.8, 8), (9.6, 18), (8.9, 30), (9.8, 41.2)]; unten = [(17, 42.2), (26, 41.0), (36, 41.6), (76, 41.6), (86, 41.0), (95, 42.3)]; rechts = [(102.4, 41.0), (103.2, 30), (102.5, 18), (103.3, 8), (102.6, 1.4)]
    pts = links + unten + rechts; d = vieleck(b, pts); b.auf(vieleck(b, pts, 0, 0.6, 1.6), TINTE, 0.5, 10); b.auf(d - 0.95, umriss); b.auf(d, farbe); b.d = d; tief = np.interp(b.X[0], *np.array([(-9, 41.2)] + unten + [(122, 41.0)]).T)[None, :] - b.Y
    b.auf(np.abs(tief - 3.6) - 1.7, S(farbe, -2.4), nur=True); b.auf(np.abs(tief - 3.6) - 1.15, saum, nur=True); y = b.Y; glatt = lambda a, e, w=0.35: step(y, a - w, a + w) * (1 - step(y, e - w, e + w)); b.ton(glatt(2.4, 4.6), 1.5); b.ton(glatt(8.6, 11.4, 0.6), -1.1); b.ton(glatt(9.2, 10.6), -1.4)
    for x, y0, y1, w, n, k in ((14.6, 41, 12, 4.0, -2, 1.0), (22.6, 41, 22, 3.0, 4, 0.8), (19.0, 11, 22, 2.2, -4, 0.7), (97.6, 41, 13, 4.0, 2, 1.0), (89.4, 41, 24, 3.0, -4, 0.8), (93.2, 11, 21, 2.0, 5, 0.7)): falte(b, x, y0, y1, w, n, k)
    fase(b, d, 0.7, 1.6, -1.6)
    for x, w in ((5.4, 0.4), (106.6, -0.4)): windung(b, x - w, 10.6, x + w, 1.8, 3.0, 0, 2.2, 2.0)


def warning_gold(b): warning(b, ink("#dba63a"), ink("#33200c"), ink("#fff3d2"))


FAHNE = [(7.0, 4.6), (13, 3.2), (19, 5.2), (26.4, 3.8), (22.6, 10.0), (26.4, 16.6), (19, 17.8), (13, 15.8), (7.0, 17.0)]


def flag(b):
    """Fahne eines Volks: Stange und heller Saum. Das Tuch selbst (flag_cloth) färbt das Spiel in der Farbe des Volks."""
    b.auf(np.maximum(np.abs(b.X - 5.6) - 1.5, np.abs(b.Y - 15.6) - 12.4) - 1.2, TINTE); d = vieleck(b, FAHNE, 0.6); b.auf(d - 1.2, TINTE); b.auf(np.maximum(np.abs(b.X - 5.6) - 1.5, np.abs(b.Y - 15.6) - 12.4), ink("#a9784a")); b.ton((np.abs(b.X - 6.6) < 0.5) * (np.abs(b.Y - 15.6) < 12.4), -1.8)
    b.auf(np.hypot(b.X - 5.6, b.Y - 3.2) - 3.3, TINTE); b.auf(np.hypot(b.X - 5.6, b.Y - 3.2) - 2.2, ink("#e9c07c")); b.auf(d, SCHRIFT)


def flag_cloth(b):
    d = b.d = vieleck(b, FAHNE, 0.6) + 1.5; b.auf(d, ink("#e9e6e2")); b.ton((d < 0) * step(np.sin(b.X * 0.52 - 0.6), 0.1, 0.5), -2.2); b.ton((d < 0) * step(np.sin(b.X * 0.52 + 1.9), 0.72, 0.9), 1.2)


def maus(b, an):
    """Maus von oben, die gemeinte Taste leuchtet. an: 0 links, 1 rechts, 2 Mitte, 3 Rad drehen."""
    x, y = b.X - 10, b.Y - 13; d = b.d = ((np.abs(x) / 8.0) ** 2.5 + (np.abs(y) / 11.6) ** 2.5) ** 0.4 * 8.0 - 8.0; gold, holz, naht = ink("#ffd76a"), ink("#94704e"), ink("#2a1a10"); b.auf(d - 1.0, TINTE); b.auf(d, holz)
    if an < 2: b.auf(np.maximum(d, np.maximum(y + 1.6, x if an == 0 else -x)), gold)
    b.auf(np.maximum(d, np.abs(y + 1.6) - 0.6), naht); b.auf(np.maximum(np.maximum(d, np.abs(x) - 0.6), y + 1.6), naht); fase(b, d, 1.2, 1.4, -1.8)
    rad = np.maximum(np.hypot(x, np.maximum(np.abs(y + 6.4) - 1.7, 0)) - (2.6 if an > 1 else 1.7), 0 * x - 9); b.auf(rad - 0.7, naht); b.auf(rad, gold if an > 1 else holz)
    if an == 3:
        for s in (-1, 1): b.auf(vieleck(b, [(24.5, 13 + s * 9.6), (20.4, 13 + s * 4.6), (28.6, 13 + s * 4.6)], 0.4) - 1.0, TINTE); b.auf(vieleck(b, [(24.5, 13 + s * 9.6), (20.4, 13 + s * 4.6), (28.6, 13 + s * 4.6)], 0.4), gold)


def mouse_left(b): maus(b, 0)
def mouse_right(b): maus(b, 1)
def mouse_middle(b): maus(b, 2)
def mouse_wheel(b): maus(b, 3)


# --- Zeichen: kleine Körper aus dem Studio der Gegenstände --------------------------------------------------------------

def _studio(teile, fuelle=0.92, **dreh):
    return w.bild(teile, "faehigkeit", None, 96, 4, 0.030, 0.35, fuelle, dict(yaw=-10, pitch=8, roll=0) | dreh)


def knob():
    """Gedrechselter Knauf, von vorn: Wulst, Kehle, flache Kuppe mit Jahresringen."""
    ringe = lambda p: 0.5 + 0.5 * np.sign(np.sin(np.sqrt((p[:, 0] + 0.10) ** 2 + (p[:, 1] - 0.07) ** 2) * 46 + 1.5 * w.noise(p, 0.6, 1))) * (w.noise(p, 0.3, 1, seed=3) > 0.45)
    form = w.turn(w.lathe([(0.0, 0.36), (0.30, 0.34), (0.50, 0.26), (0.58, 0.13), (0.64, 0.12), (0.71, 0.22), (0.86, 0.21), (0.96, 0.07), (0.95, -0.12), (0.84, -0.24), (0.0, -0.24)]), pitch=90)
    return _studio([(form, w.mit(w.HOLZ_HELL, grain=ringe, grain_by=0.10, edge=0.9))], yaw=-8, pitch=7)


def check():
    haken = w.plate([(-0.98, 0.06), (-0.66, 0.36), (-0.27, -0.06), (0.62, 0.92), (0.98, 0.60), (-0.24, -0.78)], 0.36, 0.11)
    return _studio([(haken, w.Material(["#143012", "#3f7a2c", "#86c65f", "#c2ef9d", "#f7ffe4"], gloss=0.1, tight=10, edge=0.7))])


def lock():
    buegel = w.union(w.common(w.ring((0, 0.42, 0), (0, 0, 1), 0.42, 0.14), lambda p: 0.42 - p[:, 1]), w.rod((-0.42, 0, 0), (-0.42, 0.42, 0), 0.14), w.rod((0.42, 0, 0), (0.42, 0.42, 0), 0.14))
    loch = w.union(w.cylinder((0, -0.30, -1), (0, -0.30, 1), 0.15), w.plate([(-0.07, -0.30), (0.07, -0.30), (0.13, -0.68), (-0.13, -0.68)], 2, 0.0)); kasten = w.box((0, -0.42, 0), (0.70, 0.50, 0.24), 0.10)
    return _studio([(w.cut(kasten, w.common(loch, lambda p: 0.06 - p[:, 2])), w.mit(w.BRONZE, metal=0.45, grain_by=0.0)), (buegel, w.mit(w.EISEN, metal=0.45, grain_by=0.0)), (w.box((0, -0.42, 0), (0.6, 0.4, 0.10), 0.02), w.Material(["#120a0c", "#1c1013", "#2a181a"], gloss=0))])


def arrow():
    pfeil = w.plate([(-0.98, 0.28), (0.02, 0.31), (-0.04, 0.80), (1.0, 0.02), (-0.02, -0.78), (0.03, -0.29), (-0.94, -0.33), (-0.80, -0.02)], 0.34, 0.12)
    return _studio([(pfeil, w.mit(w.HOLZ_GESCHNITZT, grain=w.maser(0, 0.08), grain_by=0.30))])


def points():
    """Der Stein von der Denkerhütte: ein aufrechter Stein, darauf die Spirale in Ocker."""
    t = np.linspace(0, 1, 40) ** 0.8; a = -t * 3.3 * np.pi + 2.6; q = 0.04 + 0.52 * t; linie = w.Strokes([np.stack([q * np.cos(a), q * np.sin(a) + 0.02], 1)])
    stein = w.uneven(w.plate([(-0.60, -0.98), (-0.78, -0.40), (-0.72, 0.30), (-0.46, 0.84), (-0.02, 1.0), (0.42, 0.86), (0.72, 0.34), (0.76, -0.36), (0.64, -0.96)], 0.46, 0.17), lambda p: w.facets(p, 0.42, 3), 0.035)
    return _studio([(w.engrave(stein, linie, 0.12, 0.045), w.mit(w.STEIN_GRAU, second=w.Material(["#5a2a08", "#b8700f", "#ffc23c", "#ffe38a", "#fff8d8"]).labs, where=lambda p: w.stufe(0.088 - linie(p[:, 0], p[:, 1]), -0.012, 0.012) * (p[:, 2] > 0)))])


def blitz():
    return [(w.plate([(0.24, 1.04), (-0.66, -0.16), (-0.12, -0.12), (-0.34, -1.04), (0.68, 0.24), (0.12, 0.20), (0.66, 1.04)], 0.40, 0.15), w.Material(["#0c1c58", "#1f4cb4", "#3f86f0", "#a4d6ff", "#f6fdff"], gloss=0.3, tight=16, edge=0.8, glow=0.25))]


def energy(): return _studio(blitz())


def herz():
    """Prall und glatt wie aus Holz geschnitzt, nicht geschliffen wie ein Edelstein. Die Kerbe endet oben: Bis zur Spitze durchgezogen wird ein Pfirsich daraus."""
    s = np.linspace(0, 1, 9); halb = lambda k: w.melt(0.30, *[w.ball((k * (0.46 - 0.44 * a ** 1.4), 0.42 - 1.18 * a, 0), 0.08 + 0.42 * np.cos(a * np.pi / 2)) for a in s]); herz = w.melt(0.16, halb(-1), halb(1), w.ball((0, -0.10, 0.02), 0.47))
    return [(lambda p: herz(p * w._vec3((1, 1, 1.5))) * 0.62, w.Material(["#3c0610", "#8e1622", "#d5302c", "#f27a62", "#fff0e2"], gloss=0.5, tight=16, edge=0.6))]


def heart(): return _studio(herz())


def shield():
    """Schild für die Stufe: Messingrand, innen dunkles Holz, damit die Zahl darauf zu lesen ist."""
    form = lambda k: [(x * k, y * k - 0.02) for x, y in ((-0.84, 0.80), (-0.40, 0.88), (0.0, 1.0), (0.42, 0.87), (0.84, 0.79), (0.80, 0.02), (0.55, -0.54), (0.02, -1.02), (-0.54, -0.56), (-0.80, 0.0))]
    return _studio([(w.cut(w.plate(form(1.0), 0.42, 0.12), w.common(w.plate(form(0.74), 2, 0.0), lambda p: 0.10 - p[:, 2])), w.mit(w.MESSING, metal=0.4, grain_by=0.0)), (w.plate(form(0.80), 0.24, 0.02), w.Material(["#120a08", "#20130d", "#38241a", "#563a2a"], gloss=0, edge=0.1))], yaw=-4, pitch=4)


def bud():
    """Freier Punkt für den Klassenbaum: ein goldener Trieb, der leuchtet."""
    gold = w.Material(["#7a3f06", "#cf8a10", "#ffcb38", "#ffec9c", "#fffdea"], gloss=0.25, tight=14, edge=0.7, glow=0.35); blatt = lambda a, l, b, x, y: w.move(w.turn(w.plate([(0, 0), (0.42 * b, 0.26 * l), (0.50 * b, 0.55 * l), (0.24 * b, 0.86 * l), (0, 1.08 * l), (-0.24 * b, 0.84 * l), (-0.46 * b, 0.52 * l), (-0.36 * b, 0.22 * l)], 0.30, 0.13), roll=a), (x, y, 0))
    return w.leuchten(_studio([(blatt(0, 1.05, 0.78, 0.02, -0.06), gold), (blatt(58, 0.98, 0.72, -0.04, -0.42), gold), (blatt(-60, 0.90, 0.68, 0.06, -0.50), gold), (w.rod((0.0, 0.1, -0.05), (0.04, -0.98, 0), 0.085), w.mit(gold, glow=0.1))], 0.80), "#ffb52e", 0.07, 0.8)


def people():
    """Leute: zwei aus dem Dorf, ihre Köpfe aus den eigenen Bildern ausgeschnitten (aufnahme.py). Vorn das ganze Gesicht, der hintere liegt im Schatten."""
    n = 384; v, u = (np.mgrid[:n, :n] + 0.5) / n; blatt = Image.new("RGBA", (n, n))
    for name, x, y, k, hell, rand in (
            ("gatherer", -129, -62, 1.74, 0.78, ((87, 82), (94, 64), (108, 48), (130, 42), (168, 42), (186, 56), (190, 80), (188, 100), (184, 140), (174, 168), (150, 180), (122, 180), (98, 172), (92, 152), (87, 140), (90, 95))),
            ("slinger", -61, 58, 1.96, 1.0, ((93, 34), (106, 16), (130, 8), (180, 8), (206, 18), (216, 34), (217, 100), (212, 116), (198, 124), (196, 140), (172, 154), (136, 156), (116, 148), (113, 128), (102, 124), (98, 100), (94, 60)))):
        f = np.asarray(Image.open(os.path.join(w.ZIEL, "icons/units", name + ".png")).convert("RGBA").transform((n, n), Image.AFFINE, (1 / k, 0, -x / k, 0, 1 / k, -y / k), Image.BICUBIC), float) / 255
        d = polygon([((a * k + x) / n, (b * k + y) / n) for a, b in rand], 0.012)(u, v) * n
        blatt.alpha_composite(w.finish(to_linear(f[..., :3]) * hell, np.clip(f[..., 3] * 16 - 15, 0, 1) * np.clip(0.5 - d, 0, 1), None, n, 0.026, 0.35))
    return blatt.resize((96, 96), Image.LANCZOS)


def chest():
    """Kiste, wie sie an jedem Fund steht."""
    deckel = w.common(w.cylinder((-0.92, 0.10, 0), (0.92, 0.10, 0), 0.62), lambda p: 0.13 - p[:, 1]); band = lambda x: w.union(w.box((x, -0.40, 0), (0.11, 0.50, 0.66), 0.03), w.common(w.cylinder((x - 0.11, 0.10, 0), (x + 0.11, 0.10, 0), 0.68), lambda p: 0.10 - p[:, 1])); messing = w.mit(w.MESSING, metal=0.4)
    return _studio([(w.box((0, -0.40, 0), (0.92, 0.48, 0.60), 0.05), w.mit(w.HOLZ_GESCHNITZT, grain=w.maser(0, 0.09), grain_by=0.35)), (deckel, w.mit(w.HOLZ_HELL, grain=w.maser(0, 0.09), grain_by=0.35)), (band(-0.62), messing), (band(0.62), messing), (w.box((0, 0.06, 0.62), (0.17, 0.22, 0.10), 0.05), messing)], yaw=-24, pitch=16)


def raid():
    """Angriff: Keule und Speer gekreuzt, die ersten Waffen, die ein Gegner trägt."""
    keule = w.melt(0.05, w.rod((0, -1.0, 0), (0, -0.1, 0), 0.095, 0.13), w.rod((0, -0.1, 0), (0.02, 0.60, 0), 0.14, 0.33)); dorn = lambda x, y, dx, dy: w.rod((x, y, 0.05), (x + dx, y + dy, 0.10), 0.10, 0.015); dornen = w.union(dorn(-0.24, 0.72, -0.30, 0.12), dorn(-0.22, 0.34, -0.28, 0.0), dorn(0.02, 0.86, 0.0, 0.30), dorn(0.28, 0.70, 0.26, 0.12), w.rod((0.02, 0.56, 0.28), (0.02, 0.58, 0.46), 0.11, 0.05))
    schaft = w.rod((0, -1.0, 0.30), (0, 0.5, 0.30), 0.075); spitze = w.plate([(0, 1.12), (0.24, 0.66), (0.13, 0.42), (-0.13, 0.42), (-0.24, 0.66)], 0.20, 0.09, 0.30); schnur = w.cylinder((0, 0.34, 0.30), (0, 0.50, 0.30), 0.115)
    return _studio([(w.turn(keule, roll=42), w.mit(w.HOLZ_GESCHNITZT, grain_by=0.2)), (w.turn(dornen, roll=42), w.mit(w.EISEN, metal=0.2, grain_by=0.0)), *[(w.turn(teil, roll=-42), stoff) for teil, stoff in ((schaft, w.mit(w.HOLZ_HELL, grain_by=0.2)), (spitze, w.mit(w.EISEN, metal=0.3, grain_by=0.0)), (schnur, w.SCHNUR))]], yaw=0, pitch=0)


ZEICHEN = {f.__name__: f for f in (knob, check, lock, arrow, points, energy, heart, shield, bud, people, chest, raid)}
def needle(b):
    """Keil aus Messing in der Mitte des Kompasses: Hierhin schaut man gerade."""
    d = vieleck(b, [(2.2, 2.0), (13.8, 2.0), (8.0, 10.4)], 0.6); b.auf(d - 0.9, ink("#2b1708")); b.auf(d, ink("#e0a02c")); fase(b, d, 1.6, 2.4, -1.8)


def stoeckchen(b, winkel, lang, dick, farbe, seed):
    """Ein geschälter Zweig quer über das Blatt, Mitte im Mittelpunkt, 0 Grad = nach rechts. Rundum wie rundholz(), nur schräg."""
    r = np.random.default_rng(seed); w = np.radians(winkel); c, s = np.cos(w), -np.sin(w); x, y = b.X - b.b / 2, b.Y - b.h / 2; u, v = x * c + y * s, y * c - x * s; q = np.linspace(-lang / 2, lang / 2, 6)
    v = v - np.interp(u, q, r.normal(size=6) * 0.16); rand = dick / 2 + np.interp(u, q, r.normal(size=6) * 0.14); t = v / rand; d = np.maximum(np.abs(v) - rand, np.abs(u + 0.25 * t) - lang / 2 + 0.5 * np.abs(t) ** 3)
    b.auf(np.hypot(np.maximum(np.abs(x * c + (y - 1.6) * s) - lang / 2 + 2, 0), (y - 1.6) * c - (x - 0.6) * s) - 2.4, TINTE, 0.5, 9); b.auf(d - 0.95, TINTE); licht = (-s * SUN[0] + c * SUN[1]) * t; b.auf(d, S(farbe, np.where(licht > 0.35, 1.9, np.where(licht < -0.45, -2.2, 0.0)) + 0.5 * SUN[0] * u * c / lang * -2)); b.d = d
    for k in (-1, 1): b.strich(b.b / 2 + c * k * lang * 0.30 - s * 0.25 * k, b.h / 2 + s * k * lang * 0.30 + c * 0.25 * k, lang * 0.24, 0.55, winkel + r.normal() * 3, -1.6)
    for k in (-1, 1): b.auf(np.maximum(d, np.abs(u * k - lang / 2 + 0.4) - 0.55), S(farbe, 2.6 if k * c * SUN[0] + k * s * SUN[1] > 0 else -0.6), nur=True)


def close(b):
    """Kreuz zum Schließen: zwei Zweige über Kreuz, in der Mitte mit Seil gebunden wie die Ecken des Rahmens."""
    holz = ink("#ead0a2"); stoeckchen(b, -45, 22.5, 4.4, tone(holz, -0.02), 91); stoeckchen(b, 45, 23.0, 4.6, holz, 92)
    windung(b, 10.2, 14.6, 17.8, 13.4, 3.1, 0.3, 2.0, 1.8); windung(b, 13.4, 10.0, 14.6, 18.0, 3.3, -0.3, 2.0, 1.8)


def nobody(b):
    """Leerer Speicherplatz: Kopf und Schultern einer Figur, in das dunkle Feld geschnitzt wie ein Fach, in dem noch niemand sitzt."""
    kopf = vieleck(b, [(16.5, 11), (20.5, 6), (43, 5.4), (47.4, 10), (47.8, 33), (43.5, 40.5), (32, 43), (21, 41), (16.8, 34.5)], 2.0)
    rumpf = vieleck(b, [(5, 57), (6.4, 48), (12, 42.4), (21, 38.5), (43, 38), (52, 41.6), (57.4, 47.4), (59, 57), (46, 60.2), (32, 61), (18, 60.4)], 1.6); d = np.minimum(kopf, rumpf)
    b.auf(np.roll(d, (round(0.9 * K), round(0.7 * K)), (0, 1)) - 0.5, ink("#8f6a49"), 0.8, 2); b.auf(d - 0.7, TINTE); b.auf(d, ink("#574331")); b.d = d
    for dx, dy, k in ((1.2, 1.5, -1.6), (2.6, 3.2, -0.9)): b.ton(np.clip(0.5 + np.roll(d, (round(dy * K), round(dx * K)), (0, 1)) * K / 3, 0, 1) * (d < 0), k)
    b.ton((rumpf < 0) * step(kopf, -0.3, 0.3) * np.clip(1 - kopf / 5.0, 0, 1), -1.7)  # der Kopf wirft seinen Schatten auf die Schultern


def ribbon(b, stoff=ink("#dba63a"), rand=ink("#33200c"), naht=None):
    """Fähnchen auf der Kante einer Kachel („Empfohlen“): ein goldener Tuchstreifen, an beiden Enden eingeschnitten. Gold, damit man es nie mit der blauen Wahl verwechselt."""
    b.achsen = (1,); r = b.b
    pts = [(1.6, 2.2), (10, 1.7), (20, 2.0), (r - 20, 2.0), (r - 11, 1.6), (r - 1.4, 2.4), (r - 8.0, 11.6), (r - 1.9, 21.0), (r - 10, 21.6), (r - 20, 21.2), (20, 21.2), (11, 21.7), (1.3, 20.8), (7.6, 11.3)]
    d = vieleck(b, pts); b.auf(vieleck(b, pts, 0, 0.5, 1.5), TINTE, 0.55, 8); b.auf(d - 0.95, rand); b.auf(d, stoff); b.d = d
    for y in (4.4, 18.9): b.auf(np.maximum(np.abs(b.Y - y) - 0.5, d + 0.6), S(stoff, -1.9) if naht is None else naht)
    for x, y0, y1, w, n, k in ((11.5, 21, 8, 2.8, -3, 0.9), (16.2, 2, 11, 2.2, 3, 0.6), (r - 12.5, 21, 8, 2.8, 3, 0.9), (r - 16.8, 2, 11, 2.2, -3, 0.6)): falte(b, x, y0, y1, w, n, k)
    fase(b, d, 0.8, 1.7, -1.7)


def ribbon_blue(b): ribbon(b, BLAU, KNIFF, SCHRIFT)  # „1 Punkt“, „bereit“: Blau heißt „geht jetzt“, mit dem hellen Saum vom Tuch im Fensterkopf


MALER = {f.__name__: f for f in (frame, frame_ground, head, board, board_goal, goal_edge, board_hover, board_pressed, board_disabled, board_chosen, board_quiet, board_danger, field, field_hover, field_chosen, field_done, field_ready, field_column, field_empty, field_disabled, field_magic, groove, groove_gold, fill, thumb, banner, ornament,
                                    panel, tie, band, key, warning, warning_gold, fill_life, fill_gold, flag, flag_cloth, mouse_left, mouse_right, mouse_middle, mouse_wheel, needle, close, nobody, ribbon, ribbon_blue)}
MALER |= {f"board_{a}{f.__name__[5:]}": functools.partial(f, art=k) for k, a in enumerate("bc", 1) for f in (board, board_hover, board_pressed)}


def kontrast(name, bild):
    """Schwächster Kontrast zwischen der Mitte eines Bedienteils und der Schrift, die das Spiel daraufsetzt."""
    l, o, r, u = TEILE[name][2:] or (44, 20, 44, 34); schrift = {"board_disabled": "#d2c5b2", "field_disabled": "#c9b79c", "frame_ground": "#c9b79c", "board_chosen": "#fffaf0"}.get(name, "#2a180c" if name in ("key", "warning_gold", "ribbon", "board_goal") or name.startswith("board") and name[6:] in ("", "hover", "pressed", "b", "b_hover", "b_pressed", "c", "c_hover", "c_pressed") else "#f4ead6")
    hell = lambda c: to_linear(c) @ (0.2126, 0.7152, 0.0722) + 0.05; a, b = hell(np.array(rgb(schrift))), hell(np.asarray(bild)[o * 3:-u * 3, l * 3:-r * 3, :3] / 255); return float((np.maximum(a, b) / np.minimum(a, b)).min())


def malen(ordner, namen=()):
    for name in namen or [*MALER, *ZEICHEN]:
        if name in ZEICHEN: bild = ZEICHEN[name]()
        else: b = Blatt(name); MALER[name](b); bild = b.strecken().bild()
        if name.startswith(("frame", "head", "board", "field", "banner", "panel", "key", "warning", "ribbon")): k = kontrast(name, bild); assert k >= 4.5, f"{name}: Schrift nur {k:.1f} : 1"; print(f"Schrift {k:.1f} : 1", end="  ")
        bild.save(os.path.join(ordner, name + ".png"), optimize=True); print(name)
        if name == "thumb": bild.transpose(Image.Transpose.TRANSPOSE).save(os.path.join(ordner, "thumb_wide.png"), optimize=True)  # für waagerechte Rollbalken, Licht von oben


if __name__ == "__main__":
    namen = sys.argv[1:]; ordner = namen.pop(0) if namen and "/" in namen[0] else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/ui/"); malen(ordner, namen)
