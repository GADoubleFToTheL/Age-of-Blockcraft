"""Die Würfel fürs Inventar: Block-Bild und gemalte Höhe liegen auf einem echten Würfel, fotografiert im Studio der Gegenstände (formen.py, werkstoffe.py).
bloecke.py ruft das nach dem Malen auf. So passt der Würfel zum Block in der Welt und hat Licht, Umriss und Schatten wie die Werkzeuge daneben."""
import numpy as np
from formen import Material, box, melt, near, noise, tube, uneven
from malkasten import blur, step
from werkstoffe import bild

H = 0.70  # halbe Kantenlänge


class Haut(Material):
    """Farbe aus gemalten Bildern statt aus einer Farbtreppe. seiten: für oben, vorn und rechts je (Farbe in OKLab, Höhe 0..1), beide quadratisch.
    hell: Licht, bei dem die gemalte Farbe unverändert bleibt. hub: wie stark Licht und Schatten sie verschieben. kante: Lichtkante vorn oben und in der Mitte."""
    def __init__(self, seiten, hell=0.70, hub=0.52, kante=0.12, breit=0.030, **wie):
        super().__init__(["#000000", "#ffffff"], **wie); self.seiten, self.hell, self.hub, self.kante, self.breit = seiten, hell, hub, kante, breit

    def lage(self, p):
        """Je Seite: wie sehr sie an diesem Punkt gilt und welcher Bildpunkt dort liegt."""
        q = p / H; g = np.clip(np.stack([q[:, 1], q[:, 2], q[:, 0]], -1) - 0.80, 0.001, None) ** 3; g /= g.sum(1, keepdims=True)
        return g, ((q[:, 0], q[:, 2]), (q[:, 0], -q[:, 1]), (-q[:, 2], -q[:, 1]))

    def lies(self, was, p):
        g, orte = self.lage(p); out = 0
        for i, (u, v) in enumerate(orte):
            a = self.seiten[i][was]; n = len(a); x, y = (np.clip((k * 0.5 + 0.5) * n - 0.5, 0, n - 1.001) for k in (u, v)); ix, iy = x.astype(int), y.astype(int); fx, fy = x - ix, y - iy
            if a.ndim == 3: fx, fy = fx[:, None], fy[:, None]
            wert = (a[iy, ix] * (1 - fx) + a[iy, ix + 1] * fx) * (1 - fy) + (a[iy + 1, ix] * (1 - fx) + a[iy + 1, ix + 1] * fx) * fy
            out = out + wert * (g[:, i:i + 1] if a.ndim == 3 else g[:, i])
        return out

    def colour(self, v, p):
        lab = self.lies(0, p); d = (v - self.hell) * self.hub; d = np.where(d > 0, 0.55 * d, d); lab[:, 0] += d; lab[:, 1:] *= 1 + np.clip(d, -0.2, 0.2)[:, None] * [0.9, 1.6]  # Licht wärmer, Schatten kühler. Volles Licht bliche die Oberseite aus
        rau = noise(p, 0.16, 2, seed=3)
        for i, j, k in ((1, 2, 1.0), (0, 2, 0.8)):  # Lichtkante vorn oben und in der Mitte, mal breiter, mal schmaler, stellenweise abgestoßen, über Fugen unterbrochen
            weg = np.abs(p[:, i] - p[:, j]) + 2 * np.clip(H - 0.10 - np.minimum(p[:, i], p[:, j]), 0, None); lab[:, 0] += self.kante * k * (1 - step(weg, 0.4 * self.breit, self.breit * (0.9 + 0.8 * rau))) * (0.35 + 0.65 * step(rau, 0.22, 0.34)) * step(lab[:, 0], 0.30, 0.42)
        return lab


def ausschnitt(blatt, wo=(0.5, 0.5), wie=0.62, scharf=0.0):
    """Quadrat aus einem gemalten Blatt (Farbe, Höhe): Mitte wo, Seite wie (Bruchteile des Blocks). Kleiner als der Block, damit man die Formen in 40 Punkten noch sieht.
    scharf: zieht Fugen und Schatten nach und setzt rechts unter jede eine Lichtkante."""
    n = len(blatt.height); k = int(n * wie); x, y = (int(round((m - wie / 2) * n)) for m in wo); at = np.ix_(np.arange(y, y + k) % n, np.arange(x, x + k) % n); lab = blatt.lab
    if scharf:
        fein = lab[..., 0] - blur(lab[..., 0], 0.012); tief = np.clip(-fein - 0.015, 0, 0.06); licht = np.roll(tief, (n // 90, n // 90), (0, 1)) * (tief < 0.004)
        lab = lab.copy(); lab[..., 0] += scharf * (np.minimum(fein, 0) * 0.9 + licht * 1.3)
    return lab[at], blur(blatt.height, 0.008)[at]  # weiche Stufen, sonst reißt die Oberfläche auf


def finger(dx, dy, lang):
    """Fingerspur auf der Vorderseite: Kuppe oben links tief eingedrückt, schräg nach unten gezogen und auslaufend. Waagerecht läse man in klein wieder Bretter."""
    p = [(dx - 0.40, dy + 0.40, H + 0.030), (dx - 0.22, dy + 0.14, H + 0.041), (dx - 0.02, dy - 0.12 * lang, H + 0.074), (dx + 0.08, dy - 0.46 * lang, H + 0.130)]
    return near(tube(p, [0.135, 0.145, 0.14, 0.11]), p[0], p[-1], 0.3)


FINGER = [finger(-0.12, -0.12, 0.8), finger(0.16, 0.0, 1.0), finger(0.46, -0.08, 0.9)]


def wuerfel(ziel, seiten, tief=0.05, rund=0.07, kerben=(), size=256, aa=3, schaerfe=0.6, **wie):
    """seiten: oben, vorn, rechts. tief: so weit heben und senken die gemalten Höhen die Oberfläche. kerben: Teile aus formen.py, die weich eingedrückt werden."""
    haut = Haut(seiten, **{**dict(gloss=0.10, tight=10, edge=0.7, dirt=0.5), **wie}); form = uneven(box((0, 0, 0), (H, H, H), rund), lambda p: haut.lies(1, p), tief)
    teil = (lambda p: -melt(0.06, lambda q: -form(q), *kerben)(p)) if kerben else form
    out = bild([(teil, haut)], "brocken", None, size, aa, dreh=dict(yaw=-36, pitch=24), schaerfe=schaerfe)
    if ziel: out.save(ziel, optimize=True)
    return out
