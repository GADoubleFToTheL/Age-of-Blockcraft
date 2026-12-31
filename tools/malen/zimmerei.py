"""Zimmerei: Bauteile für die Häuser (Balken, Stämme, Steine, Dachlagen, Tuch) und das Schreiben als .glb.

Ein Haus ist eine Sammlung geschlossener Körper. Jeder Körper besteht aus Ringen (loft), seine Oberfläche ist ein Feld auf dem gemeinsamen
Blatt (hausblatt.py), je Block 256 Bildpunkte. Kein Teil ist genau gerade: Dicke, Biegung und Farbton streuen ein wenig, immer gleich je Haus.
Zum Schluss rechnet schatten() je Eckpunkt aus, wie viel Himmel er sieht, und malt die Winkel dunkler.
Maße in Blöcken, Mitte der Grundfläche im Nullpunkt, +y oben, +z vorn.
"""
import json, os, struct
os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")  # viele kleine Rechnungen: mehrere Rechenfäden bremsen sich hier nur aus
import numpy as np
from hausblatt import BLATT, FELDER

STOFFE = ("haus", "cloth", "glow", "window")  # Malerei, Volksfarbe, Leuchtendes, Fensterscheiben (leuchten nur nachts)
OBEN = np.array([0.0, 1.0, 0.0])
HOCH = 6.0  # was noch höher sitzt (Wimpel am Turm), kommt auf der Baustelle zusammen mit den Teilen dieser Höhe; dieselbe Zahl steht in assets/buildings/site.gdshader


def v3(*p): return np.array(p, float)
def eins(v): v = np.asarray(v, float); return v / np.maximum(np.sqrt((v * v).sum(-1, keepdims=True)), 1e-12)
def zug(a, b, t): return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t


def weich(punkte, stufen):
    """Weiche Linie durch wenige Punkte (Catmull-Rom), stufen Abschnitte insgesamt."""
    p = np.asarray(punkte, float); p = np.concatenate([[2 * p[0] - p[1]], p, [2 * p[-1] - p[-2]]]); t = np.linspace(0, len(p) - 3, stufen + 1); i = np.minimum(t.astype(int), len(p) - 4); f = (t - i)[:, None]
    a, b, c, d = p[i], p[i + 1], p[i + 2], p[i + 3]; return 0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - 3 * c + d - a) * f ** 3)


def rahmen(richtung, oben=OBEN):
    """Drei Achsen zu einer Laufrichtung: (quer, hoch, längs)."""
    l = eins(richtung); q = np.cross(oben, l)
    if (q * q).sum() < 1e-6: q = np.cross([0, 0, 1.0], l) if abs(l[2]) < 0.9 else np.cross([1.0, 0, 0], l)
    q = eins(q); return q, np.cross(l, q), l


class Haus:
    """Sammelt die Dreiecke eines Hauses. r: Zufall mit festem Startwert, ton: so stark weicht die Farbe von Teil zu Teil ab."""

    def __init__(self, seed, ton=0.07):
        self.r = np.random.default_rng(seed); self.ton = ton; self.stuecke = []; self.gruppe = "haus"; self.feuer = []; self.grund = (9, 9); self.dreh = {}

    # --- Grundform ----------------------------------------------------------------------------------------------------

    def netz(self, P, F, uv, stoff="haus", kante=50, farbe=None, ton=None):
        """Dreiecke aufnehmen. P (n, 3) Ecken, F (m, 3) Nummern, uv (m, 3, 2) in Bildpunkten des Blatts. kante: ab diesem Winkel bleibt ein Knick hart."""
        P = np.asarray(P, float); F = np.asarray(F, int); uv = np.asarray(uv, float); e = P[F]; q = np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]); gross = np.sqrt((q * q).sum(1)); ok = gross > 1e-8
        F, uv, e, q, gross = F[ok], uv[ok], e[ok], q[ok], gross[ok]; n = q / gross[:, None]
        _, ort = np.unique(np.round(P * 1e4).astype(np.int64), axis=0, return_inverse=True); ort = ort.ravel()[F]; grenze = np.cos(np.radians(kante)); N = np.zeros_like(e); reihe = np.argsort(ort, axis=None, kind="stable"); wer = ort.ravel()[reihe]
        for gruppe in np.split(reihe, np.nonzero(np.diff(wer))[0] + 1):  # alle Ecken an derselben Stelle
            f = gruppe // 3; nah = (n[f] @ n[f].T) > grenze; N.reshape(-1, 3)[gruppe] = nah @ q[f]  # große Flächen bestimmen die Richtung, schmale Kanten laufen rund aus
        if farbe is None:
            w = self.ton if ton is None else ton; hell, warm = self.r.normal(0, w, 2); farbe = np.clip(1 + hell - 0.05, 0.75, 1.0) * np.array([1 + 0.25 * warm, 1, 1 - 0.35 * warm])
        self.stuecke.append(dict(P=e, N=eins(N), uv=uv, C=np.broadcast_to(np.clip(farbe, 0, 1), e.shape).copy(), stoff=STOFFE.index(stoff), gruppe=self.gruppe)); return self.stuecke[-1]

    def loft(self, ringe, feld, rund="v", zu=True, kappen=(None, None), stoff="haus", kante=50, spiegeln=False, versatz=None, uv=None, farbe=None, ton=None, um=None, strecken=None):
        """Körper aus Ringen (m, n, 3). feld: Name auf dem Blatt. rund: welche Achse des Feldes um den Ring läuft ("v" bei Stämmen, "u" bei Dachlagen).
        kappen: Feld der Stirnseiten oder None. spiegeln: das Feld läuft einmal hin und zurück um den Ring. uv: eigene Bildpunkte (m, n + zu, 2) oder ein Paar (links, rechts) je Abschnitt.
        strecken: (von, bis) Anteil des Feldes quer zur Laufrichtung, sonst im wahren Maß."""
        R = np.asarray(ringe, float); m, n = R.shape[:2]; j = np.arange(n if zu else n - 1); j2 = (j + 1) % n; k = np.arange(m * n).reshape(m, n)
        if uv is None:
            x0, y0, w, h, px = FELDER[feld]; weit = np.sqrt(((np.roll(R, -1, 1) - R) ** 2).sum(-1)).max(0); a = np.concatenate([[0], np.cumsum(weit)])[: n + 1 if zu else n]; l = np.concatenate([[0], np.cumsum(np.sqrt(((R[1:] - R[:-1]) ** 2).sum(-1)).mean(1))])
            if rund == "v":
                if spiegeln: a = np.minimum(a, a[-1] - a) if zu else a
                v = a * px if strecken is None else a / a.max() * (strecken[1] - strecken[0]) * h + strecken[0] * h; v = np.minimum(v, h) if spiegeln else v * min(1, h / max(v.max(), 1e-9)); u = l * px; frei = max(0, w - u[-1]); start = (self.r.random() if versatz is None else versatz) * frei; u = u * min(1, w / max(u[-1], 1e-9)) + start
                U, V = np.meshgrid(u, v, indexing="ij"); links = rechts = U; unten, oben = V[:, :-1], V[:, 1:]; ecken = (np.stack([U[:, :-1], unten], -1), np.stack([U[:, 1:], oben], -1))
            else:  # das Feld läuft um den Ring: ganze Abschnitte je Wiederholung, damit nichts über den Feldrand reicht
                teile = max(1, round(len(j) * w / (a[-1] * px))) if a[-1] * px > w else len(j) * w / (a[-1] * px); s = np.arange(len(j)) + (int(self.r.integers(1000)) if versatz is None else versatz) * (a[-1] * px > w); s0 = s % teile if a[-1] * px > w else s * 1.0
                frei = max(0, w - a[-1] * px) * (self.r.random() if versatz is None else versatz) if a[-1] * px <= w else 0; v = l * px; lo, hi = (0, min(h, v[-1])) if strecken is None else (strecken[0] * h, strecken[1] * h); v = lo + l / max(l[-1], 1e-9) * (hi - lo)
                links = np.broadcast_to(s0 / teile * w + frei, (m, len(j))); rechts = np.broadcast_to((s0 + 1) / teile * w + frei, (m, len(j))); V = np.broadcast_to(v[:, None], (m, len(j))); ecken = (np.stack([links, V], -1), np.stack([rechts, V], -1))
            ecken = tuple(e + [x0, y0] for e in ecken)
        else: ecken = uv if isinstance(uv, tuple) else (uv[:, :-1], uv[:, 1:])
        A, B = k[:, j], k[:, j2]; eA, eB = ecken; F, T = [], []
        for i in range(m - 1):
            gerade = ((R[i, j] - R[i + 1, j2]) ** 2).sum(-1) <= ((R[i, j2] - R[i + 1, j]) ** 2).sum(-1)  # die kürzere Diagonale teilt das Viereck
            a, b, c, d = A[i], B[i], B[i + 1], A[i + 1]; ta, tb, tc, td = eA[i], eB[i], eB[i + 1], eA[i + 1]
            F += [np.where(gerade[:, None], np.stack([a, b, c], 1), np.stack([a, b, d], 1)), np.where(gerade[:, None], np.stack([a, c, d], 1), np.stack([b, c, d], 1))]
            g = gerade[:, None, None]; T += [np.where(g, np.stack([ta, tb, tc], 1), np.stack([ta, tb, td], 1)), np.where(g, np.stack([ta, tc, td], 1), np.stack([tb, tc, td], 1))]
        F, T = np.concatenate(F), np.concatenate(T)
        if um is None: q = R.reshape(-1, 3)[F]; mitte = R.mean((0, 1)); um = np.einsum("ij,ij->i", q[:, 0] - mitte, np.cross(q[:, 1] - mitte, q[:, 2] - mitte)).sum() < 0
        if um: F, T = F[:, ::-1], T[:, ::-1]
        if farbe is None: w = self.ton if ton is None else ton; hell, warm = self.r.normal(0, w, 2); farbe = np.clip(1 + hell - 0.05, 0.75, 1.0) * np.array([1 + 0.25 * warm, 1, 1 - 0.35 * warm])
        self.netz(R.reshape(-1, 3), F, T, stoff, kante, farbe)
        von = len(self.stuecke)
        for i, kappe in ((0, kappen[0]), (-1, kappen[1])):
            if kappe is not None: self.deckel(R[i], kappe, (i == 0) == bool(um), stoff, farbe)
        self.heften(von)

    def heften(self, von):
        """Alles ab Stück von gehört zum Stück davor (Balkenende, Zeichen auf Tuch): Auf der Baustelle kommt es zusammen mit ihm."""
        for s in self.stuecke[von:]: s["an"] = self.stuecke[von - 1].get("an", von - 1)

    def deckel(self, ring, feld, um=False, stoff="haus", farbe=None, dreh=None, mitte=None, zeigt=None, kante=30):
        """Ebene (oder leicht gewölbte) Fläche in einen Ring: Fächer um die Mitte. Rundes Hirnholz passt sich dem Umriss an. zeigt: Richtung, aus der man sie sieht."""
        ring = np.asarray(ring, float); um = um if zeigt is None else np.cross(ring - ring.mean(0), np.roll(ring, -1, 0) - ring.mean(0)).sum(0) @ np.asarray(zeigt, float) > 0; n = len(ring); c = ring.mean(0) if mitte is None else np.asarray(mitte, float); q, h, l = rahmen(np.cross(ring[1] - ring[0], ring[2] - ring[0])); p = ring - ring.mean(0); a, b = p @ q, p @ h
        w = self.r.random() * 6.28 if dreh is None else dreh; name = feld if isinstance(feld, str) else feld[int(self.r.integers(len(feld)))]; x0, y0, fw, fh, px = FELDER[name]
        if name.startswith("hirn"): s = 0.47 * fh / np.sqrt(a * a + b * b).max()
        else: s = min(px, 0.98 * min(fw, fh) / max(np.ptp(a), np.ptp(b), 1e-9)); w = 0.0 if dreh is None else w
        cx, cy = (fw / 2, fh / 2) if name.startswith("hirn") else (fw * 0.5 + (self.r.random() - 0.5) * max(0, fw - s * 1.5 * np.ptp(a)), fh / 2)
        t = np.stack([a * np.cos(w) - b * np.sin(w), -(a * np.sin(w) + b * np.cos(w))], 1) * s + [x0 + cx, y0 + cy]; m = (c - ring.mean(0)); tm = np.array([m @ q, -(m @ h)]) * s + [x0 + cx, y0 + cy]
        if mitte is None and n <= 6: F = [(0, i, i + 1) for i in range(1, n - 1)]; P, U = ring, t
        elif mitte is None: F = []; rest = list(range(n)); P, U = ring, t; F = self._flach(rest)
        else: kante = 80; P = np.concatenate([ring, [c]]); U = np.concatenate([t, [tm]]); F = [(i, (i + 1) % n, n) for i in range(n)]
        F = np.array(F); F = F if um else F[:, ::-1]; self.netz(P, F, U[F], stoff, kante, farbe)

    @staticmethod
    def _flach(rest):
        """Vieleck in möglichst gleichmäßige Dreiecke teilen (immer jede zweite Ecke abschneiden)."""
        F = []
        while len(rest) > 3:
            neu = [];
            for i in range(0, len(rest) - 1, 2):
                neu.append(rest[i])
                if i + 2 < len(rest) or len(rest) % 2 == 0: F.append((rest[i], rest[i + 1], rest[(i + 2) % len(rest)]))
                else: neu.append(rest[i + 1])
            if len(rest) % 2: neu = neu if neu[-1] == rest[-1] else neu + [rest[-1]]
            rest = neu
        if len(rest) == 3: F.append(tuple(rest))
        return F

    # --- Holz ---------------------------------------------------------------------------------------------------------

    def linie(self, a, b, krumm, stufen):
        """Leicht gebogener Weg von a nach b."""
        a, b = np.asarray(a, float), np.asarray(b, float); q, h, _ = rahmen(b - a); w = self.r.random() * 6.28; weg = krumm * (0.6 + 0.8 * self.r.random()); t = np.linspace(0, 1, stufen + 1)[:, None]
        return a + (b - a) * t + (q * np.cos(w) + h * np.sin(w)) * weg * np.sin(np.pi * t) ** 1.0

    def balken(self, a, b, breit=0.2, hoch=None, krumm=0.02, stufen=2, fase=0.22, oben=OBEN, ende=1.0, enden=("hirn4", "hirn5"), feld="balken", dreh=0.0, **mehr):
        """Behauener Balken von a nach b: vier Seiten mit gebrochenen Kanten, leicht krumm, zum Ende hin mal ende. enden: Hirnholz oder None (steckt woanders drin)."""
        hoch = breit if hoch is None else hoch; weg = self.linie(a, b, krumm, stufen); q, h, l = rahmen(weg[-1] - weg[0], oben); w = np.radians(dreh + self.r.normal() * 1.5); q, h = q * np.cos(w) + h * np.sin(w), h * np.cos(w) - q * np.sin(w)
        f = fase * min(breit, hoch); profil = np.array([(-breit / 2 + f, -hoch / 2), (breit / 2 - f, -hoch / 2), (breit / 2, -hoch / 2 + f), (breit / 2, hoch / 2 - f), (breit / 2 - f, hoch / 2), (-breit / 2 + f, hoch / 2), (-breit / 2, hoch / 2 - f), (-breit / 2, -hoch / 2 + f)])
        ringe = [];
        for i, p in enumerate(weg):
            k = (1 + (ende - 1) * i / stufen) * (1 + self.r.normal(0, 0.03, 2)) ; pr = profil * k * (1 + self.r.normal(0, 0.02, (8, 1))); schief = (self.r.normal(0, 0.10, 2) if i in (0, stufen) else (0, 0)); ringe.append(p + pr[:, :1] * q + pr[:, 1:] * h + l * (pr @ schief)[:, None])
        R = np.array(ringe); lang = np.concatenate([[0], np.cumsum(np.sqrt((np.diff(weg, axis=0) ** 2).sum(1)))])
        namen = [feld + str(k) if feld + str(k) in FELDER else feld for k in self.r.permutation(4)]
        T = []  # je Seite ein eigenes Feld, die Fase nimmt dessen hellen Rand
        for j in range(8):
            x0, y0, fw, fh, px = FELDER[namen[(j // 2) % 4]]; frei = max(0, fw - lang[-1] * px); u = lang * min(px, fw / lang[-1]) + x0 + frei * ((j // 2 * 0.37 + self.r.random() * 0.2) % 1); breite = (breit if j % 4 == 0 else hoch) * px; rand = max(0.0, (fh - breite) / 2)
            v = (y0 + fh - rand - 3, y0 + rand + 3) if j % 2 == 0 else (y0 + rand + 1, y0 + rand + 5); T.append(np.stack([np.stack([u, np.full_like(u, v[0])], 1), np.stack([u, np.full_like(u, v[1])], 1)], 1))
        F, U = [], []; k = np.arange((stufen + 1) * 8).reshape(-1, 8)
        for i in range(stufen):
            for j in range(8): a_, b_, c_, d_ = k[i, j], k[i, (j + 1) % 8], k[i + 1, (j + 1) % 8], k[i + 1, j]; t = T[j]; F += [(a_, b_, c_), (a_, c_, d_)]; U += [(t[i, 0], t[i, 1], t[i + 1, 1]), (t[i, 0], t[i + 1, 1], t[i + 1, 0])]
        farbe = mehr.pop("farbe", None)
        if farbe is None: hell, warm = self.r.normal(0, mehr.pop("ton", self.ton), 2); farbe = np.clip(1 + hell - 0.05, 0.75, 1.0) * np.array([1 + 0.25 * warm, 1, 1 - 0.35 * warm])
        self.netz(R.reshape(-1, 3), np.array(F), np.array(U), "haus", 60, farbe); von = len(self.stuecke)
        for i, ende_ in ((0, enden[0]), (-1, enden[1])):
            if ende_: self.deckel(R[i], ende_, i != 0, "haus", farbe, dreh=0.0)
        self.heften(von)
        return weg

    def stamm(self, a, b, r0=0.12, r1=None, krumm=0.03, stufen=2, ecken=7, feld="rinde", enden=("hirn0", "hirn1"), uneben=0.05, **mehr):
        """Rundholz von a nach b, r0 am Anfang, r1 am Ende. feld "rinde" oder "stange" (geschält)."""
        r1 = r0 * 0.85 if r1 is None else r1; weg = self.linie(a, b, krumm, stufen); q, h, l = rahmen(weg[-1] - weg[0]); w = np.arange(ecken) * 2 * np.pi / ecken + self.r.random() * 6.28; k = 1 + self.r.normal(0, uneben, ecken); R = []
        for i, p in enumerate(weg): s = (r0 + (r1 - r0) * i / stufen) * k * (1 + self.r.normal(0, uneben * 0.5, ecken)); x = np.cos(w) * s; y = np.sin(w) * s; schief = self.r.normal(0, 0.10, 2) if i in (0, stufen) else (0, 0); R.append(p + x[:, None] * q + y[:, None] * h + l * (x * schief[0] + y * schief[1])[:, None])
        self.loft(R, feld, "v", kappen=enden, spiegeln=True, kante=70, **mehr); return weg

    def brett(self, a, b, breit, dick=0.05, oben=OBEN, feld=None, krumm=0.008, stufen=1, enden=("hirn6", "hirn6"), fase=0.0, **mehr):
        """Brett von a nach b, flach zu oben. Ober- und Unterseite tragen ein Brettfeld, die Kanten sein helles Randband. fase: um so viel sind die Kanten oben abgeschrägt."""
        weg = self.linie(a, b, krumm, stufen); q, h, l = rahmen(weg[-1] - weg[0], oben); feld = feld or "brett%d" % self.r.integers(5); x0, y0, fw, fh, px = FELDER[feld]; R = []; lang = np.concatenate([[0], np.cumsum(np.sqrt((np.diff(weg, axis=0) ** 2).sum(1)))]); start = self.r.random() * max(0, fw - lang[-1] * px)
        for i, p in enumerate(weg): x = breit / 2 * (1 + self.r.normal(0, 0.03, 2)); s = l * (self.r.normal(0, 0.10) * breit if i in (0, stufen) else 0); R.append([p - q * x[0] - h * dick / 2 - s, p + q * x[1] - h * dick / 2 + s, p + q * (x[1] - fase) + h * dick / 2 + s, p - q * (x[0] - fase) + h * dick / 2 - s])
        u = lang * min(px, fw / lang[-1]) + x0 + start; hoch_ = min(fh, breit * px) / 2 - 1; m = y0 + fh / 2; v = np.array([(m + hoch_, m - hoch_), (m - hoch_, m - hoch_ + dick * px), (m - hoch_, m + hoch_), (m + hoch_ - dick * px, m + hoch_)]); R = np.array(R); F, U = [], []; k = np.arange(len(R) * 4).reshape(-1, 4)
        for i in range(stufen):
            for j in range(4): F += [(k[i, j], k[i, (j + 1) % 4], k[i + 1, (j + 1) % 4]), (k[i, j], k[i + 1, (j + 1) % 4], k[i + 1, j])]; U += [((u[i], v[j][0]), (u[i], v[j][1]), (u[i + 1], v[j][1])), ((u[i], v[j][0]), (u[i + 1], v[j][1]), (u[i + 1], v[j][0]))]
        farbe = mehr.get("farbe")
        if farbe is None: hell, warm = self.r.normal(0, mehr.get("ton", self.ton), 2); farbe = np.clip(1 + hell - 0.05, 0.75, 1.0) * np.array([1 + 0.25 * warm, 1, 1 - 0.35 * warm])
        self.netz(R.reshape(-1, 3), np.array(F), np.array(U), "haus", 30, farbe); von = len(self.stuecke)
        for i, e in ((0, enden[0]), (-1, enden[1])):
            if e: self.viereck(R[i][::1 if i == 0 else -1][::-1], "balken0", "haus", farbe, voll=False)
        self.heften(von)

    def viereck(self, p, feld, stoff="haus", farbe=None, voll=True, ausschnitt=None, kante=30):
        """Ein Viereck (gegen den Uhrzeiger von außen: unten links, unten rechts, oben rechts, oben links) mit einem Feld oder Ausschnitt (x, y, w, h in Anteilen)."""
        p = np.asarray(p, float); x0, y0, w, h, px = FELDER[feld]; b, c = np.sqrt(((p[1] - p[0]) ** 2).sum()), np.sqrt(((p[3] - p[0]) ** 2).sum())
        if ausschnitt: x0, y0, w, h = x0 + ausschnitt[0] * w, y0 + ausschnitt[1] * h, ausschnitt[2] * w, ausschnitt[3] * h
        elif not voll: bw, bh = min(w, b * px), min(h, c * px); x0, y0, w, h = x0 + self.r.random() * (w - bw), y0 + self.r.random() * (h - bh), bw, bh
        t = np.array([(x0, y0 + h), (x0 + w, y0 + h), (x0 + w, y0), (x0, y0)]); F = np.array([(0, 1, 2), (0, 2, 3)]); self.netz(p, F, t[F], stoff, kante, farbe)

    # --- Stein --------------------------------------------------------------------------------------------------------

    def quader(self, mitte, masse, achsen=None, fase=0.05, feld="stein", ohne="", uneben=0.10, farbe=None, ton=None, kante=62, passen=False):
        """Behauener oder gesammelter Stein: Quader mit gebrochenen Kanten, jede Seite zeigt einen gemalten Stein. ohne: Seiten, die man nie sieht (u o l r v h)."""
        c = np.asarray(mitte, float); d = np.asarray(masse, float) / 2; A = np.eye(3) if achsen is None else np.asarray(achsen, float); f = np.minimum(fase, d * 0.6); r = self.r; ruck = {}
        def ecke(s, a):  # die Ecke s = (±1, ±1, ±1), verschoben nach innen auf allen Achsen außer a
            k = (tuple(s), a)
            if k not in ruck:
                w = ruck.setdefault(tuple(s), r.normal(0, uneben, 3) * d.min()); p = np.array([s[i] * (d[i] - (0 if i == a else f[i] if np.ndim(f) else f)) for i in range(3)]) + w * [1, 1, 1]; ruck[k] = p
            return c + ruck[k] @ A
        P, F, T = [], [], []; namen = [n for n in FELDER if n.startswith(feld)] if feld in ("stein",) else [feld]; hell, warm = r.normal(0, self.ton if ton is None else ton, 2)
        if farbe is None: farbe = np.clip(1 + hell - 0.05, 0.70, 1.0) * np.array([1 + 0.25 * warm, 1, 1 - 0.35 * warm])
        def flaeche(pts, t):
            pts = np.array(pts); n = np.cross(pts[1] - pts[0], pts[2] - pts[0]); innen = n @ (pts.mean(0) - c) < 0; i = len(P); P.extend(pts); g = [(0, 1, 2), (0, 2, 3)][: len(pts) - 2]
            for a, b, e in g: F.append((i + e, i + b, i + a) if innen else (i + a, i + b, i + e)); T.append((t[e], t[b], t[a]) if innen else (t[a], t[b], t[e]))
        seite = {(0, -1): "l", (0, 1): "r", (1, -1): "u", (1, 1): "o", (2, -1): "h", (2, 1): "v"}
        for a in range(3):
            b, e = [(2, 1), (0, 2), (0, 1)][a]
            for s in (-1, 1):
                if seite[a, s] in ohne: continue
                q = [];
                for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)): k = [0, 0, 0]; k[a] = s; k[b] = x; k[e] = y; q.append(ecke(k, a))
                passend = sorted(namen, key=lambda n: abs(FELDER[n][2] / FELDER[n][3] - d[b] / d[e])); x0, y0, w, h, px = FELDER[passend[int(r.integers(min(3, len(passend))))]]; sp = r.random() < 0.5
                if feld != "stein" and not passen: bw, bh = min(w, 2 * d[b] * px), min(h, 2 * d[e] * px); x0, y0, w, h = x0 + r.random() * (w - bw), y0 + r.random() * (h - bh), bw, bh
                t = np.array([(0, 1), (1, 1), (1, 0), (0, 0)], float); t[:, 0] = 1 - t[:, 0] if sp else t[:, 0]; flaeche(q, t * [w, h] + [x0, y0])
        if not fase: self.netz(P, F, T, "haus", kante, farbe); return
        x0, y0, w, h, px = FELDER[namen[0]]; hellrand = np.array([(x0 + w * 0.3, y0 + h * 0.10), (x0 + w * 0.6, y0 + h * 0.10), (x0 + w * 0.6, y0 + h * 0.16), (x0 + w * 0.3, y0 + h * 0.16)])
        for a in range(3):  # Kanten zwischen zwei Seiten
            b, e = [(1, 2), (0, 2), (0, 1)][a]
            for x in (-1, 1):
                for y in (-1, 1):
                    if seite[b, x] in ohne and seite[e, y] in ohne: continue
                    k0 = [0, 0, 0]; k0[a] = -1; k0[b] = x; k0[e] = y; k1 = list(k0); k1[a] = 1; flaeche([ecke(k0, b), ecke(k1, b), ecke(k1, e), ecke(k0, e)], hellrand)
        for x in (-1, 1):
            for y in (-1, 1):
                for z in (-1, 1):
                    if sum(seite[i, s] in ohne for i, s in ((0, x), (1, y), (2, z))) < 2: flaeche([ecke((x, y, z), i) for i in range(3)], hellrand)
        self.netz(P, F, T, "haus", kante, farbe)

    def brocken(self, mitte, masse, ecken=6, dreh=None, feld="fels", unten=False, farbe=None, ton=None):
        """Feldstein: drei schiefe Ringe und eine Kuppe, kantig."""
        r = self.r; c, d = np.asarray(mitte, float), np.asarray(masse, float) / 2; w = np.arange(ecken) * 2 * np.pi / ecken + (r.random() * 6.28 if dreh is None else dreh) + r.normal(0, 0.14, ecken); k = 1 + r.normal(0, 0.09, ecken); R = []
        for y, s in ((-1, 0.86), (-0.35, 1.0), (0.45, 0.93), (0.95, 0.55)): t = s * k * (1 + r.normal(0, 0.05, ecken)); R.append(np.stack([c[0] + np.cos(w) * d[0] * t, c[1] + y * d[1] * (1 + r.normal(0, 0.06, ecken)), c[2] + np.sin(w) * d[2] * t], 1))
        self.loft(R, feld, "u", kappen=(feld if unten else None, feld), kante=24, farbe=farbe, ton=ton)

    # --- Drehteile und Seile --------------------------------------------------------------------------------------------

    def gedreht(self, mitte, profil, ecken=8, feld="leinen", rund="u", kappen=(None, None), uneben=0.0, neigen=(0, 0), kante=50, stoff="haus", quetsch=(1, 1), dreh=None, **mehr):
        """Drehteil: profil = [(Radius, Höhe), …] von unten nach oben um mitte."""
        r = self.r; c = np.asarray(mitte, float); w = np.arange(ecken) * 2 * np.pi / ecken + (r.random() * 6.28 if dreh is None else dreh); R = []
        for q, y in profil: k = q * (1 + r.normal(0, uneben, ecken)); R.append(np.stack([c[0] + np.cos(w) * k * quetsch[0] + neigen[0] * y, np.full(ecken, c[1] + y), c[2] - np.sin(w) * k * quetsch[1] + neigen[1] * y], 1))
        self.loft(R, feld, rund, kappen=kappen, kante=kante, stoff=stoff, **mehr); return np.array(R)

    def seil(self, punkte, dick=0.03, ecken=5, zu=False, feld="seil", kappen=("seil", "seil"), **mehr):
        """Seil entlang einer Punktreihe, zu: geschlossener Ring."""
        p = np.asarray(punkte, float); n = len(p); t = eins(np.roll(p, -1, 0) - np.roll(p, 1, 0)) if zu else eins(np.gradient(p, axis=0)); R = []; w = np.arange(ecken) * 2 * np.pi / ecken; h = OBEN if abs(t[0][1]) < 0.9 else v3(1, 0, 0)
        for i in range(n): q = eins(np.cross(h, t[i])); h = np.cross(t[i], q); R.append(p[i] + dick * (np.cos(w)[:, None] * q + np.sin(w)[:, None] * h))
        if zu: R.append(R[0])
        self.loft(R, feld, "v", kappen=(None, None) if zu else kappen, strecken=(0, 1), kante=80, um=mehr.pop("um", None if not zu else False), **mehr)

    # --- Tuch ---------------------------------------------------------------------------------------------------------

    def tuch(self, flaeche, feld="tuch", dick=0.022, stoff="cloth", seiten=(0, 1, 0, 1), farbe=None, kante=70, hinten=True):
        """Stoffbahn: flaeche (m, n, 3) von oben links nach unten rechts, vorn sichtbar. Vorder- und Rückseite und ein schmaler Saum: überall geschlossen.
        seiten: Ausschnitt des Feldes (links, rechts, oben, unten) in Anteilen. hinten: False, wenn das Tuch aufliegt und man die Rückseite nie sieht."""
        V = np.asarray(flaeche, float); m, n = V.shape[:2]; du = np.gradient(V, axis=1); dv = np.gradient(V, axis=0); N = eins(np.cross(dv, du)); H = V - N * dick; x0, y0, w, h, px = FELDER[feld]; l, r_, o, u = seiten
        U = np.stack(np.meshgrid(x0 + w * np.linspace(l, r_, n), y0 + h * np.linspace(o, u, m)), -1).reshape(-1, 2); P = np.concatenate([V.reshape(-1, 3), H.reshape(-1, 3)]); k = np.arange(m * n).reshape(m, n); a, b, c, d = k[:-1, :-1].ravel(), k[1:, :-1].ravel(), k[1:, 1:].ravel(), k[:-1, 1:].ravel()
        F = np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)]); saum = np.concatenate([k[0, :-1], k[:-1, -1], k[-1, :0:-1], k[:0:-1, 0]]); s2 = np.roll(saum, -1); z = m * n; R1, R2 = np.stack([saum, s2, s2 + z], 1), np.stack([saum, s2 + z, saum + z], 1); U2 = np.concatenate([U, U])
        farbe = v3(1, 1, 1) if farbe is None else farbe; F = np.concatenate([F, F[:, ::-1] + z, R1, R2] if hinten else [F, R1, R2]); self.netz(P, F, U2[F], stoff, kante, farbe)

    # --- Licht in den Winkeln -------------------------------------------------------------------------------------------

    def schatten(self, richtungen=140, feld=0.04, tief=(0.50, 0.44, 0.52), boden=0.42, kraft=1.15, frei=0.05):
        """Je Eckpunkt: Anteil des Himmels, den er sieht (Tiefenbilder aus vielen Richtungen). Daraus Farbe: offen unverändert, im Winkel dunkel und kühl.
        Leuchtendes bleibt hell. Unten am Boden wird alles etwas dunkler. Stücke mit "licht" (0 bis 1) liegen um diesen Anteil weniger im Dunkeln."""
        P = np.concatenate([s["P"] for s in self.stuecke]); N = np.concatenate([s["N"] for s in self.stuecke]); e1, e2 = P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]; flaeche = np.sqrt((np.cross(e1, e2) ** 2).sum(1)) / 2; r = np.random.default_rng(5)
        zahl = np.maximum(3, np.ceil(flaeche / (feld * 0.45) ** 2)).astype(int); wer = np.repeat(np.arange(len(P)), zahl); a, b = r.random((2, len(wer))); um = a + b > 1; a, b = np.where(um, 1 - a, a), np.where(um, 1 - b, b); S = P[wer, 0] + e1[wer] * a[:, None] + e2[wer] * b[:, None]
        i = np.arange(richtungen) + 0.5; y = 1 - 1.25 * i / richtungen; w = i * 2.399963; q = np.sqrt(1 - y * y); D = np.stack([q * np.cos(w), y, q * np.sin(w)], 1)  # vom Zenit bis knapp unter den Horizont
        p, n = P.reshape(-1, 3), N.reshape(-1, 3); p0 = p + n * frei; summe, ganz = np.zeros(len(p)), np.zeros(len(p))
        for d in D:
            nd = np.clip(n @ d, 0, None); h = 0.55 + 0.45 * max(d[1], 0); ganz += nd * h
            if d[1] <= 0.02: summe += nd * h * boden; continue  # vom Boden zurückgeworfenes Licht
            x, y_, _ = rahmen(d); s = np.stack([S @ x, S @ y_], 1); g = np.stack([p0 @ x, p0 @ y_], 1); low = np.minimum(s.min(0), g.min(0)); s = ((s - low) / feld).astype(int); g = ((g - low) / feld).astype(int); weit = s.max(0) + 2; weit = np.maximum(weit, g.max(0) + 2); bild = np.full(weit[0] * weit[1], -99.0); np.maximum.at(bild, s[:, 0] * weit[1] + s[:, 1], S @ d)
            sicht = bild[g[:, 0] * weit[1] + g[:, 1]] < p0 @ d + 0.035; summe += nd * h * sicht
        offen = np.clip(summe / np.maximum(ganz, 1e-9), 0, 1) ** kraft; offen += (1 - offen) * np.repeat([s.get("licht", 0) for s in self.stuecke], [len(s["P"]) * 3 for s in self.stuecke]); unten = 0.80 + 0.20 * np.clip(p[:, 1] / 0.55, 0, 1); C = (np.array(tief) + (1 - np.array(tief)) * offen[:, None]) * unten[:, None]; stelle = 0
        for s in self.stuecke:
            m = len(s["P"]) * 3
            if s["stoff"] != 2: s["C"] = s["C"] * C[stelle:stelle + m].reshape(-1, 3, 3)
            stelle += m

    def feuerschein(self, ort, weite=0.9, kraft=1.0, farbe=(1.0, 0.60, 0.26)):
        """Warmes Licht auf alles, was zum Feuer bei ort zeigt: Die Schattenfarbe der Ecken wird dort hell und orange."""
        ort = np.asarray(ort, float)
        for s in self.stuecke:
            if s["stoff"] == 2: continue
            weg = ort - s["P"]; d = np.sqrt((weg * weg).sum(-1)); a = np.clip((weg * s["N"]).sum(-1) / np.maximum(d, 1e-6) * 0.8 + 0.2, 0, 1) * np.exp(-(d / weite) ** 2) * kraft; s["C"] = s["C"] + (np.maximum(s["C"], np.asarray(farbe)) - s["C"]) * np.clip(a, 0, 1)[..., None]

    # --- Schreiben ------------------------------------------------------------------------------------------------------

    def masse(self): P = np.concatenate([s["P"].reshape(-1, 3) for s in self.stuecke]); return P.min(0), P.max(0)

    def zahl(self): return sum(len(s["P"]) for s in self.stuecke), len({(s["stoff"], s["gruppe"]) for s in self.stuecke})

    def schreiben(self, pfad, drehpunkte={}, bilder="", leuchtend=STOFFE[2]):
        """Als .glb: je Gruppe ein Knoten, je Stoff eine Fläche. Das Bild bleibt daneben liegen (haeuser.png, haeuser_n.png), oder „bilder“ nennt den Ordner. leuchtend: Name dieses Stoffs."""
        dinge = {}
        for i, s in enumerate(self.stuecke): dinge.setdefault(s.get("ding", -1 - s.get("an", i)), []).append(s)
        for wer, teile in dinge.items():  # Für die Baustelle, siehe site.gdshader: Der Alphawert der Ecken nennt die Höhe, ab der ein kleines Ding dasteht. 255: groß, wird durchgeschnitten. 254: Dachrand, kommt zuletzt
            p = np.concatenate([s["P"].reshape(-1, 3) for s in teile]); a, b = p.min(0), p.max(0); x, y, z = (a + b) / 2; breit, hoch, tief = b - a
            gross = wer < 0 and (hoch > 0.5 or hoch < 0.1 and min(breit, tief) > 1.5); rand = y > 1.9 and (abs(x) > self.grund[0] - 0.12 or abs(z) > self.grund[1] - 0.12)
            ab = y if a[1] < 0.3 and hoch < 1 else b[1]  # was am Boden liegt, kommt früh, was hängt oder hoch ist, erst mit der Wand dahinter
            for s in teile: s["ab"] = 255 if gross else 254 if rand else min(253, round(max(0, ab) / HOCH * 255))
        daten = bytearray(); j = dict(asset=dict(version="2.0", generator="tools/malen/haeuser.py"), scene=0, scenes=[dict(nodes=[])], nodes=[], meshes=[], accessors=[], bufferViews=[], materials=[], images=[dict(uri=bilder + "haeuser.png"), dict(uri=bilder + "haeuser_n.png")], samplers=[dict(magFilter=9729, minFilter=9987, wrapS=10497, wrapT=10497)], textures=[dict(source=0, sampler=0), dict(source=1, sampler=0)])
        def ablegen(feld, art, zahl, ziel):
            while len(daten) % 4: daten.append(0)
            j["bufferViews"].append(dict(buffer=0, byteOffset=len(daten), byteLength=feld.nbytes, target=ziel)); daten.extend(feld.tobytes()); a = dict(bufferView=len(j["bufferViews"]) - 1, componentType=art, count=zahl, type={1: "SCALAR", 2: "VEC2", 3: "VEC3", 4: "VEC4"}[1 if feld.ndim == 1 else feld.shape[1]])
            if art == 5121: a["normalized"] = True
            if ziel == 34962 and art == 5126 and feld.shape[1] == 3: a["min"], a["max"] = feld.min(0).tolist(), feld.max(0).tolist()
            j["accessors"].append(a); return len(j["accessors"]) - 1
        nummer = {}
        for g in dict.fromkeys(s["gruppe"] for s in self.stuecke):
            dreh = np.asarray(drehpunkte.get(g, (0, 0, 0)), float); teile = []
            for st in range(len(STOFFE)):
                s = [x for x in self.stuecke if x["gruppe"] == g and x["stoff"] == st]
                if not s: continue
                if st not in nummer:
                    m = dict(name=leuchtend if st == 2 else STOFFE[st], pbrMetallicRoughness=dict(baseColorTexture=dict(index=0), metallicFactor=0, roughnessFactor=1), normalTexture=dict(index=1))
                    if st == 2: m["emissiveTexture"] = dict(index=0); m["emissiveFactor"] = [1, 1, 1]
                    nummer[st] = len(j["materials"]); j["materials"].append(m)
                P = np.concatenate([x["P"].reshape(-1, 3) for x in s]) - dreh; N = np.concatenate([x["N"].reshape(-1, 3) for x in s]); T = np.concatenate([x["uv"].reshape(-1, 2) for x in s]) / BLATT; C = np.concatenate([np.concatenate([np.clip(x["C"], 0, 1) * 255, np.full((*x["C"].shape[:2], 1), x["ab"])], -1).reshape(-1, 4) for x in s])
                alles = np.concatenate([np.round(P, 5), np.round(N, 3), np.round(T, 6), np.round(C)], 1); _, erste, welche = np.unique(alles, axis=0, return_index=True, return_inverse=True); reihe = np.argsort(erste); platz = np.empty_like(reihe); platz[reihe] = np.arange(len(reihe)); erste = erste[reihe]; index = platz[welche.ravel()]
                teile.append(dict(attributes=dict(POSITION=ablegen(P[erste].astype("<f4"), 5126, len(erste), 34962), NORMAL=ablegen(eins(N[erste]).astype("<f4"), 5126, len(erste), 34962), TEXCOORD_0=ablegen(T[erste].astype("<f4"), 5126, len(erste), 34962),
                    COLOR_0=ablegen(np.round(C[erste]).astype("u1"), 5121, len(erste), 34962)), indices=ablegen(index.astype("<u4"), 5125, len(index), 34963), material=nummer[st]))
            j["meshes"].append(dict(name=g, primitives=teile)); j["scenes"][0]["nodes"].append(len(j["nodes"])); j["nodes"].append(dict(name=g, mesh=len(j["meshes"]) - 1, **({"translation": dreh.tolist()} if dreh.any() else {})))
        while len(daten) % 4: daten.append(0)
        j["buffers"] = [dict(byteLength=len(daten))]; text = json.dumps(j, separators=(",", ":")).encode(); text += b" " * (-len(text) % 4)
        with open(pfad, "wb") as f: f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(daten)) + struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(daten), 0x004E4942) + daten)
