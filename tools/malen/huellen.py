"""Werkbank für Figuren und Waffen: aus genauen Formen (formen.py) wird ein Modell aus wenigen Flächen mit gemalter Oberfläche.

Zu jedem Körperteil (Glied) gehören zwei Dinge:
  huelle(ringe)         die Flächen im Spiel: Ringe übereinander, daraus ein kantiges Rohr mit gebrochenen Ecken
  form(teil, werkstoff) das genaue Aussehen: Stoff mit Falten, Riemen, Fell, Augen
Beim Malen schaut jeder Bildpunkt der Textur von der Hülle senkrecht auf die genaue Form und nimmt Farbe, Falte, Ritze und Licht von dort.
Licht: Jede Seite ist gemalt, als stünde man vor ihr, mit der Lampe oben links (wie bei den Blöcken). Sonne und Schatten kommen im Spiel dazu.
Volksfarbe: Stoff aus einem Werkstoff mit volk=True wird fast weiß gemalt, die Stelle steht im Alpha-Kanal, figure.gdshader färbt sie.
Maße: Längeneinheit des Modells, Figur 2,7 hoch, +y oben, +z vorn, +x ihre linke Seite. Welche Figuren es gibt, steht in figuren.py.
"""
import json, os, struct, zipfile
import werkstoffe
from werkstoffe import *
from werkstoffe import _spiegel
from formen import _norm, _unit, _vec

VORRAT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../vorrat/kenney_blocky-characters.zip")
BLATT = 1024  # Kantenlänge der Textur
RAND = 12     # so viele Bildpunkte malt jedes Stück einer Figur über seine Kante hinaus: Die Karte zeigt das Bild bis zu 16-mal verkleinert, sonst mischen sich dort
              # Farbe und Färbewert der Nachbarn ein und zeichnen helle Striche auf die Mützen. Waffen haben kleine Blätter und keinen Stoff, ihnen reichen 5


# --- Hülle ------------------------------------------------------------------------------------------------------------

def _voll(ringe):
    """Ringe (y, halbe Breite, halbe Tiefe[, Eckradius, Mitte x, Mitte z]) auf sechs Werte ergänzen."""
    return np.array([tuple(r) + (0.05, 0.0, 0.0)[len(r) - 3:] for r in ringe], float)


def _schlank(R, spiel=0.022):
    """Ringe weglassen, die kaum neben der geraden Linie zwischen ihren Nachbarn liegen: Gürtel, Säume und Falten sind gemalt und brauchen keine eigenen Flächen."""
    spiel = min(spiel, 0.12 * R[:, 1].max()); k = list(range(len(R))); hart = {j for i in range(1, len(R)) if np.allclose(R[i], R[i - 1]) for j in (i - 1, i)}
    def fehler(i):
        if k[i] in hart: return 9.0
        a, c, m = R[k[i - 1]], R[k[i + 1]], R[k[i - 1] + 1:k[i + 1]]; d = np.abs(a + (c - a) * ((m[:, :1] - a[0]) / max(c[0] - a[0], 1e-9)) - m)
        return (d[:, 1:3] + d[:, 4:]).max()
    while len(k) > 2:
        f, i = min((fehler(i), i) for i in range(1, len(k) - 1))
        if f > spiel: break
        del k[i]
    return R[k]


class Rohr:
    """Hülle aus Ringen von unten nach oben. Zwei gleiche Ringe hintereinander = harte Kante. ecke = Flächen je Ecke. lage = (Drehung 3x3, Ort).
    dichte: Bildpunkte im Vergleich zum Rest (Verstecktes klein). rund: Deckel gehen weich in die Seiten über. nur = Liste von Formen, die allein diese Hülle sieht (Schild am Arm).
    biegen: verschiebt die Punkte (n, 3), bevor das Stück an seinen Ort kommt (geschwungene Krempe, Feder). grat: auch in der Mitte jeder Seite ein Punkt, den biegen herausziehen kann.
    allein: kein Schatten von den übrigen Formen. Für ein Stück, das ohne Kante in ein anderes Glied übergehen soll, denn dort fehlt dieser Schatten."""

    def __init__(self, ringe, ecke=1, oben=True, unten=True, lage=None, dichte=1.0, nur=None, rund=True, biegen=None, grat=False, allein=False):
        R = _voll(ringe); R = R if biegen else _schlank(R); t = np.linspace(0, np.pi / 2, ecke + 1); s, c = (np.sin(t), np.cos(t)) if ecke else (1 + 0 * t, 1 + 0 * t)
        e, o = 1 + 0 * t, np.zeros(int(grat)); i = 1 + o  # links hinten beginnen: links, vorn, rechts, hinten; dazwischen die Mitten der Seiten
        nx = np.concatenate([[-1], -i, -c, o, s, i, c, o, -s]); nz = np.concatenate([[0 if ecke else -1], o, s, i, c, o, -s, -i, -c])
        ax = np.concatenate([[-1], -i, -e, o, e, i, e, o, -e])
        az = np.concatenate([[-1], o, e, i, e, o, -e, -i, -e])
        y, hx, hz, r, cx, cz = R.T[..., None]; r = np.minimum(r, np.minimum(hx, hz) * 0.999)
        self.V = np.stack([cx + ax * (hx - r) + nx * r, np.broadcast_to(y, (len(R), len(nx))), cz + az * (hz - r) + nz * r], -1)
        assert np.allclose(self.V[:, 0], self.V[:, -1]), "Ring offen: man sähe hindurch"
        flach = np.stack([nx, 0 * nx, nz], -1); self.N = np.zeros_like(self.V); hart = [0] + [i for i in range(1, len(R)) if np.allclose(R[i], R[i - 1])] + [len(R)]
        for a, b in zip(hart[:-1], hart[1:]):
            for i in range(a, b):
                d = self.V[min(i + 1, b - 1)] - self.V[max(i - 1, a)]; aus = (d * flach).sum(-1); n = flach * d[:, 1:2] - np.array([0, 1, 0]) * aus[:, None]
                n[np.abs(n).sum(-1) < 1e-9] = n.mean(0)  # schließt sich ein Ring zur Linie, nehmen Punkte genau in ihr die Richtung der übrigen
                self.N[i] = n / np.maximum(np.sqrt((n * n).sum(-1, keepdims=True)), 1e-9)
        self.strahl = self.N * np.where([1, 0, 1], 1.0, stufe(np.abs(self.N[..., 1:2]), 0.35, 0.75))  # Blick beim Malen: an steilen Seiten waagerecht, sonst knicken Gürtel und Borten an den Ecken
        self.breit = np.sqrt(((self.V[:, 1:] - self.V[:, :-1]) ** 2).sum(-1)).max(0); self.hoch = np.sqrt(((self.V[1:] - self.V[:-1]) ** 2).sum(-1)).max(1)
        self.kappe = {}
        for e, an in ((-1, oben), (0, unten)):  # Rand des Deckels: zwischen Seite und Deckel gemittelt, dann wirkt die Kante rund. Nur auf einem kurzen Stück, sonst wird die ganze Seite heller oder dunkler
            auf = np.array([0, 1.0 if e else -1.0, 0]); n = self.N[e] + auf * 1.2; weich = rund and self.hoch[e] < 0.10
            self.kappe[e] = n / np.sqrt((n * n).sum(-1, keepdims=True)) if weich else np.broadcast_to(auf, n.shape)
            if an and weich: self.N[e] = self.kappe[e]
        self.deckel = [k for k, an in ((-1, oben), (0, unten)) if an]; self.dichte, self.nur, self.enden, self.allein = dichte, nur, {}, allein
        if biegen:
            def neigen(n, orte):  # Richtungen mitbiegen: zwei Tangenten verschieben und neu kreuzen
                a = np.cross(n, np.where(np.abs(n[..., :1]) < 0.8, [1.0, 0, 0], [0, 1.0, 0])); a /= np.sqrt((a * a).sum(-1, keepdims=True)); b = np.cross(n, a)
                q = np.cross(biegen(orte + a * 1e-3) - biegen(orte - a * 1e-3), biegen(orte + b * 1e-3) - biegen(orte - b * 1e-3))
                return q / np.maximum(np.sqrt((q * q).sum(-1, keepdims=True)), 1e-12)
            if lage is None:  # die Deckel stehen quer zur gebogenen Linie, nicht quer zu y
                for e in (0, -1):
                    m = np.stack([cx[e], y[e], cz[e]], -1); x_, z_ = (biegen(m + d) - biegen(m - d) for d in np.eye(3)[[0, 2]] * 1e-3)
                    x_, z_ = x_ / np.sqrt((x_ * x_).sum()), z_ / np.sqrt((z_ * z_).sum())
                    self.enden[e] = np.stack([x_[0], np.cross(z_[0], x_[0]), z_[0]], 1)
            self.N, self.strahl, self.kappe, self.V = neigen(self.N, self.V), neigen(self.strahl, self.V), {e: neigen(np.array(n), self.V[e]) for e, n in self.kappe.items()}, biegen(self.V)
        if lage is not None:
            m, o = np.asarray(lage[0], float), np.asarray(lage[1], float); self.V = self.V @ m.T + o; self.N = self.N @ m.T; self.strahl = self.strahl @ m.T
            self.kappe = {e: n @ m.T for e, n in self.kappe.items()}
            self.achsen = m
        else: self.achsen = np.eye(3)

    def groessen(self, px):
        """Breite und Höhe der Stücke auf dem Blatt: die Seiten als ein Band, dann die Deckel."""
        px = px * self.dichte; out = [(max(4, round(self.breit.sum() * px)), max(3, round(self.hoch.sum() * px)))]
        for e in self.deckel:
            x, _, z = self.enden.get(e, self.achsen).T; q = self.V[e, 1:] @ np.stack([x, z], 1); l = q.max(0) - q.min(0)
            out.append(tuple(max(3, round(k * px * (1 if e else 0.6))) for k in l) if l.min() > 0.02 else None)
        return out

    def stuecke(self, px, fein):
        """Je Stück Textur: Größe, Orte und Richtungen der Bildpunkte (fein = Unterteilung) und die Ecken mit ihren Bildpunkten."""
        gross = self.groessen(px); out = []; u, v = np.concatenate([[0], np.cumsum(self.breit)]), np.concatenate([[0], np.cumsum(self.hoch)]); w, h = gross[0]
        def bei(feld, a, b):  # Feld (Ringe, Punkte, 3) an den Stellen a (rundum) und b (hoch)
            j = np.clip(np.searchsorted(u, a, "right") - 1, 0, len(u) - 2); i = np.clip(np.searchsorted(v, b, "right") - 1, 0, len(v) - 2)
            fa = ((a - u[j]) / np.maximum(self.breit[j], 1e-9))[None, :, None]; fb = ((b - v[i]) / np.maximum(self.hoch[i], 1e-9))[:, None, None]
            A, B, C, D = feld[i][:, j], feld[i][:, j + 1], feld[i + 1][:, j + 1], feld[i + 1][:, j]
            return A + np.where(fa >= fb, fa * (B - A) + fb * (C - B), fb * (D - A) + fa * (C - D))  # genau die zwei Dreiecke, die das Spiel zeichnet, sonst knicken Nähte auf Schrägen
        a, b = (np.arange(w * fein) + 0.5) / (w * fein) * u[-1], (1 - (np.arange(h * fein) + 0.5) / (h * fein)) * v[-1]
        n, m = self.V.shape[:2]; k = np.arange(n * m).reshape(n, m); e = self.V.reshape(-1, 3); a_, b_, c_, d_ = k[:-1, :-1], k[:-1, 1:], k[1:, 1:], k[1:, :-1]
        dreiecke = np.concatenate([np.stack([a_, b_, c_], -1).reshape(-1, 3), np.stack([a_, c_, d_], -1).reshape(-1, 3)])
        q = np.cross(e[dreiecke[:, 1]] - e[dreiecke[:, 0]], e[dreiecke[:, 2]] - e[dreiecke[:, 0]]); dreiecke = dreiecke[(q * q).sum(1) > 1e-14]
        bild = np.stack(np.broadcast_arrays((u / u[-1] * w)[None, :], ((1 - v / v[-1]) * h)[:, None]), -1)
        out.append((w, h, bei(self.V, a, b), bei(self.strahl, a, b), self.V.reshape(-1, 3), self.N.reshape(-1, 3), bild.reshape(-1, 2), dreiecke, True))
        for e, groesse in zip(self.deckel, gross[1:]):
            P = self.V[e, 1:]; x, auf, z = self.enden.get(e, self.achsen).T; auf = auf * (1 if e else -1)
            q = np.stack([P @ x, P @ z], -1); lo, hi = q.min(0), q.max(0)
            if groesse is None: continue
            w, h = groesse; f = (np.stack(np.meshgrid((np.arange(w * fein) + 0.5) / (w * fein), (np.arange(h * fein) + 0.5) / (h * fein)), -1)) * (hi - lo) + lo
            ort = f[..., :1] * x + f[..., 1:] * z + auf * (P[0] @ auf); fan = np.array([(0, i, i + 1) if e else (0, i + 1, i) for i in range(1, len(P) - 1)])
            out.append((w, h, ort, np.broadcast_to(auf, ort.shape), P, self.kappe[e][1:], (q - lo) / (hi - lo) * (w, h), fan, False))
        return out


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


# --- Genaue Formen für Kleidung ---------------------------------------------------------------------------------------

def merken(f):
    """Nur fürs Tempo: Riemen, Nähte und Taschen fragen dieselbe Unterlage nach denselben Punkten, gerechnet wird sie einmal."""
    alt = [None, None]
    def g(p):
        if alt[0] is not p: alt[1] = f(p); alt[0] = p
        return alt[1].copy()
    g.__dict__.update(f.__dict__); return g


def rohrform(ringe, mehr=0.0, weich=0.012, kappe=0.0, bogen=False, scheitel=0.0):
    """Dieselben Ringe als genauer Körper für formen.py, mehr = so viel dicker, weich = so stark gerundet laufen die Ringe ineinander, kappe = Rundung oben und unten. f.rund(p) -> (Strecke rundum, 0 = Mitte vorn, + ist rechts im Bild; Höhe), f.halb = halber Umfang.
    bogen: statt der Höhe die Strecke an der Seite hinauf und über den Deckel, damit Haar und Fell auf Schrägen nicht zusammengestaucht sind.
    scheitel: von dieser Linie (von vorn nach hinten, -1..1 der halben Breite) fällt das Haar auf dem Deckel zu den Seiten; ein einzelner Punkt sähe aus wie ein Strohdach."""
    R = _voll(ringe); y = R[:, 0] + np.arange(len(R)) * 1e-6; u0, u1 = float(y[0]), float(y[-1]); halb = float(2 * (R[:, 1] + R[:, 2]).max()); m = 1500
    tafel_ = np.stack([np.interp(np.linspace(u0, u1, m), y, R[:, k]) for k in range(1, 6)], 1); w = int(weich / (u1 - u0) * m)
    if w > 1:
        kern = np.hanning(2 * w + 3); kern /= kern.sum(); tafel_ = np.stack([np.convolve(np.pad(z, w + 1, "reflect", reflect_type="odd"), kern, "valid") for z in tafel_.T], 1)
    neig = np.gradient(tafel_, (u1 - u0) / (m - 1), axis=0); neig = np.maximum(np.abs(neig[:, 0]) + np.abs(neig[:, 3]), np.abs(neig[:, 1]) + np.abs(neig[:, 4]))
    schraeg = 1 / np.sqrt(1 + np.where(neig < 6, neig, 0) ** 2)  # Schrägen: Abstand quer zur Fläche; Stufen bleiben
    n = max(1, int(0.02 / (u1 - u0) * m)); schraeg = np.min([np.roll(np.pad(schraeg, n, "edge"), k)[n:-n] for k in range(-n, n + 1, max(1, n // 6))], 0)
    lauf = np.concatenate([[0], np.cumsum(np.sqrt(np.diff(tafel_[:, :2].mean(1)) ** 2 + ((u1 - u0) / (m - 1)) ** 2))])
    lauf += u1 - lauf[-1]  # oben wie die Höhe, nach unten der Weg
    tafel_ = np.concatenate([tafel_, schraeg[:, None], lauf[:, None]], 1).astype(F); steig = np.diff(tafel_, axis=0, append=tafel_[-1:])
    def masse(p): h = np.clip((p[:, 1] - u0) * ((m - 1) / (u1 - u0)), 0, m - 1.001); i = h.astype(np.int32); return (tafel_[i] + steig[i] * (h - i)[:, None]).T
    def f(p):
        hx, hz, r, cx, cz, k, _ = masse(p); r = np.minimum(r, np.minimum(hx, hz)) + mehr; a = np.abs(p[:, 0] - cx) - hx - mehr + r; b = np.abs(p[:, 2] - cz) - hz - mehr + r
        d = (np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2) + np.minimum(np.maximum(a, b), 0) - r) * k + kappe
        e = np.abs(p[:, 1] - (u0 + u1) / 2) - (u1 - u0) / 2 - mehr + kappe
        return np.sqrt(np.maximum(d, 0) ** 2 + np.maximum(e, 0) ** 2) + np.minimum(np.maximum(d, e), 0) - kappe
    def rund(p):
        hx, hz, _, cx, cz, _, l = masse(p); x, z = p[:, 0] - cx, p[:, 2] - cz
        if bogen:
            x = x - scheitel * hx; x = x / (1 - scheitel * np.sign(x)); innen = np.clip(np.maximum(np.abs(x) / hx, (np.abs(z) / hz - 0.6) / 0.4), 1e-3, 1)
            l = l + (1 - innen) * np.minimum(hx, hz); x, z = x / innen, z / (0.6 + 0.4 * innen)
        ax, az = np.abs(x), np.abs(z)
        if not bogen: k = np.maximum(np.maximum(ax / hx, az / hz), 0.5); ax, az, z = ax / k, az / k, z / k  # auf die ungebrochene Ecke, sonst springen Falten dort, wo Vorderseite und Seite sich treffen
        vorn = ax * hz <= az * hx
        s = np.where(vorn, np.where(z > 0, ax, 2 * hx + 2 * hz - ax), hx + hz - np.clip(z, -hz, hz)); s = s * np.sign(x) * halb / (2 * hx + 2 * hz)
        return s, l if bogen else p[:, 1]
    f.rund, f.halb, f.von, f.bis = rund, halb, float(lauf[0]) if bogen else u0, u1 + (float(tafel_[-1, :2].min()) if bogen else 0); return merken(f)


def auf(k, feld, fein=0.0035):
    """Ein Muster feld(s, y) rund um einen Körper k = rohrform(…) legen: einmal auf einem Gitter ausgerechnet, danach wird nur nachgeschlagen.
    Ergibt p -> Wert, oder p -> (Höhe, Ton), wenn das Muster zwei Werte hat."""
    n, m = int(2 * k.halb / fein), int((k.bis - k.von) / fein) + 3; s, y = np.meshgrid((np.arange(n) / n * 2 - 1) * k.halb, k.von + np.arange(m) * fein - fein)
    w = feld(s.ravel().astype(F), y.ravel().astype(F))
    zwei = isinstance(w, tuple); g = np.stack(w if zwei else (w,), -1).astype(F).reshape(m, n, -1)
    def f(p):
        s, y = k.rund(p); a = ((s / k.halb + 1) / 2 % 1) * n; b = np.clip((y - k.von) / fein + 1, 0, m - 1.001); i, j = a.astype(np.int32), b.astype(np.int32)
        a, b = (a - i)[:, None], (b - j)[:, None]; i = i % n; l = (i + 1) % n
        out = (g[j, i] * (1 - a) + g[j, l] * a) * (1 - b) + (g[j + 1, i] * (1 - a) + g[j + 1, l] * a) * b; return (out[:, 0], out[:, 1]) if zwei else out[:, 0]
    return f


def sicht(p, seite):
    """(rechts, hoch, nach außen), wie man vor dieser Seite steht."""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]; return {"vorn": (x, y, z), "hinten": (-x, y, -z), "links": (-z, y, x), "rechts": (z, y, -x), "oben": (x, -z, y)}[seite]


class Flaeche(Outline):
    """Umriss in der Ebene einer Seite, feines kleines Gitter um das Stück. Aufruf (rechts, hoch) -> Abstand, innen negativ."""
    def __init__(self, punkte, gitter=200):
        p = np.asarray(punkte, float); self.mitte = (p.min(0) + p.max(0)) / 2; self.SPAN, self.GRID = float((p.max(0) - p.min(0)).max() / 2 + 0.1), gitter
        super().__init__(p - self.mitte)
    def __call__(self, u, v): return super().__call__(u - F(self.mitte[0]), v - F(self.mitte[1]))


class Linien(Strokes):
    """Abstand zu Linien in der Ebene einer Seite, für Nähte und Falten."""
    def __init__(self, linien, reichweite=0.08, gitter=500):
        p = np.concatenate([np.asarray(l, float) for l in linien]); self.mitte = (p.min(0) + p.max(0)) / 2; self.REACH = reichweite
        self.SPAN, self.GRID = float((p.max(0) - p.min(0)).max() / 2 + reichweite), gitter; super().__init__([np.asarray(l, float) - self.mitte for l in linien])
    def __call__(self, u, v): return super().__call__(u - F(self.mitte[0]), v - F(self.mitte[1]))


def rechteck(x, y, hx, hy, r=0.02):
    def f(u, v):
        a, b = np.abs(u - x) - hx + r, np.abs(v - y) - hy + r; return np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2) + np.minimum(np.maximum(a, b), 0) - r
    return f


def auflage(teil, umriss, dick=0.018, seite="vorn", rund=0.008):
    """Flaches Stück, das sich auf eine Seite legt: Latz, Tasche, Flicken, Abzeichen, Wappenrock."""
    def f(p):
        b = teil(p) - dick + rund; u, v, w = sicht(p, seite); d = np.maximum(b - rund, -w); i = np.nonzero((b < 0.10) & (w > -0.02))[0]  # weit weg reicht der Abstand zur Unterlage
        if len(i): a, b = umriss(u[i], v[i]) + rund, b[i]; d[i] = np.maximum(np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2) + np.minimum(np.maximum(a, b), 0) - rund, -w[i])
        return d
    return f


def naht(teil, linien, seite="vorn", dick=0.0055, stich=(0.030, 0.020), seed=0):
    """Stiche entlang von Linien (rechts, hoch) auf einer Seite. stich = None: durchgehender Faden (Kordel, Biese)."""
    l = Linien([s for i, z in enumerate(linien) for s in dashes(z, *stich, seed=seed + i)] if stich else linien, 0.05)
    def f(p):
        d = np.abs(teil(p) - dick * 0.5); u, v, w = sicht(p, seite); i = np.nonzero((d < 0.05) & (w > 0))[0]; out = d + np.where(w > 0, -dick, 0.2)
        if len(i): out[i] = np.sqrt(l(u[i], v[i]) ** 2 + d[i] ** 2) - dick
        return out
    return f


def rille(teil, linien, seite="vorn", breit=0.02, tief=0.012):
    """Linien eindrücken (tief > 0) oder als Wulst heben (tief < 0)."""
    l = Linien(linien, breit * 1.6)
    def f(p):
        d = teil(p); i = np.nonzero(np.abs(d) < abs(tief) + 0.06)[0]
        if len(i): u, v, w = sicht(p[i], seite); k = np.clip(1 - l(u, v) / breit, 0, 1) * (w > 0); d[i] += tief * k * k * (3 - 2 * k)
        return d
    return f


def falten(halb, von, bis, zahl=14, breit=0.05, schraeg=0.06, seed=0, kurz=0.45):
    """Muster 0..1: Faltenwurf aus zahl Graten, gerafft bei der Höhe von (Gürtel, Schulter, Bund), nach bis hin breiter und flacher."""
    r = np.random.default_rng(abs(seed)); mitte = ((np.arange(zahl) + 0.5 + r.uniform(-0.34, 0.34, zahl)) / zahl * 2 - 1) * halb
    k, l, n = r.uniform(0.7, 1.25, zahl), r.uniform(kurz, 1.15, zahl), r.normal(0, schraeg, zahl); an = r.uniform(0.0, 0.14, zahl)
    def g(s, y):
        roh = (y - von) / (bis - von); t = np.clip(roh, 0, 1); h = np.zeros(len(s))
        for i in range(zahl):
            d = ((s - mitte[i] - n[i] * t + halb) % (2 * halb) - halb) / (breit * k[i] * (0.7 + 0.8 * t))
            h = np.maximum(h, np.exp(-d * d) * np.clip(1.05 - t / l[i], 0, 1) ** 0.7 * min(1, k[i]) * stufe(roh, an[i] - 0.08, an[i] + 0.14))
        return h
    return g


def stauch(halb, von, bis, zahl=4, seed=0):
    """Muster 0..1: gestauchter Stoff, Wülste rundum zwischen zwei Höhen (Knöchel, Ellbogen, umgekrempelter Ärmel). Außerhalb 0,5."""
    z = np.random.default_rng(abs(seed)); a, b = z.uniform(0, 6.28, 2); u, v = (max(1, round(k * halb / np.pi)) * np.pi / halb for k in (7, 15))
    n = int(zahl) + 4  # ganze Wellen rundum
    m, c = z.integers(1, 4, n) * np.pi / halb, z.uniform(0, 6.28, n); stark = lambda j, s: 0.62 + 0.38 * np.sin(s * m[j % n] + c[j % n])  # jede Falte läuft woanders aus
    def g(s, y):
        t = (y - von) / (bis - von); k = t * zahl + 0.30 * np.sin(s * u + a) + 0.17 * np.sin(s * v + b); rand = np.clip(np.minimum(t, 1 - t) * 6, 0, 1); j = np.floor(k).astype(int)
        return 0.5 + (np.abs(np.sin(np.pi * k)) ** 0.8 - 0.5) * rand * (stark(j, s) * (1 - k + j) + stark(j + 1, s) * (k - j))
    return g


def bueschel(halb, breit=0.075, reihe=0.06, lang=2.4, seed=0, spitz=1.7, wirr=0.35, neigung=0.25):
    """Muster (Höhe, Ton): Lagen aus Haarbüscheln, Fellzotteln oder Blättern, von oben nach unten wie Schindeln."""
    z = np.random.default_rng(seed).random((61, 53, 4)).astype(F); tiefe = int(np.ceil(lang * 1.25)); n = max(3, round(2 * halb / breit)); breit = 2 * halb / n
    def g(s, y):
        q = -y / reihe; j0 = np.floor(q).astype(np.int32); hoch, ton, frei = np.full(len(s), 0.2, F), np.full(len(s), 0.34, F), np.ones(len(s), bool)
        for tj in range(tiefe, -1, -1):  # die obere Reihe liegt über der unteren
            j = j0 - tj; o = s / breit + (j % 2) * 0.5; i0 = np.floor(o).astype(np.int32)
            for ti in (0, -1, 1):
                i = i0 + ti; w = z[i % n % 61, j % 53]; a = (q - j - (w[:, 1] - 0.5) * wirr) / (lang * (0.75 + 0.45 * w[:, 0])); m = np.clip(a, 0, 1)
                x = o - i - 0.5 - (w[:, 2] - 0.5) * wirr - (w[:, 3] - 0.5) * 2 * neigung * m; k = np.abs(x) / (0.66 * (1 - m ** spitz) * np.minimum(1, np.sqrt(m * 6)) + 1e-3)
                drin = frei & (a > 0) & (a < 1) & (k < 1)
                if drin.any():
                    d = np.sqrt(1 - k[drin] ** 2); hoch[drin] = 0.62 * m[drin] + 0.38 * d; ton[drin] = 0.12 + 0.42 * m[drin] + 0.26 * w[drin, 0] + 0.20 * d; frei &= ~drin
        return hoch, ton
    return g


def pelz(halb, gross=0.18, fein=0.045, seed=0, lang=2.1, reihe=0.8, anteil=0.6):
    """Muster (Höhe, Ton) für Fell, Haar und Bart: große Büschel, darin feine Strähnen."""
    a, b = bueschel(halb, gross, gross * reihe, lang, seed, 1.5, 0.8, 0.6), bueschel(halb, fein, fein * 1.7, 3.0, seed + 1, 1.2, 1.0, 0.6)
    def g(s, y): (h, t), (i, u) = a(s, y), b(s, y); return h * 0.75 + i * 0.25, t * anteil + u * (1 - anteil)
    return g


def ketten(halb, weite=0.052):
    """Muster 0..1: Kettengeflecht, Reihen kleiner Ringe, jede zweite versetzt und andersherum gekippt."""
    weite = 2 * halb / round(2 * halb / weite)
    def g(s, y):
        q = y / (weite * 0.62); j0 = np.floor(q).astype(np.int32); h = np.zeros(len(s))
        for tj in (0, 1):
            j = j0 + tj; o = s / weite + (j % 2) * 0.5; x = (o - np.floor(o) - 0.5) * 2; v = (q - j) * 1.24; kipp = np.where(j % 2, 1, -1)
            h = np.maximum(h, np.clip(1 - np.abs(np.sqrt(x * x + v * v) - 0.74) / 0.30, 0, 1) * (0.78 + 0.22 * kipp * np.clip(x * 2, -1, 1)))
        return h
    return g


# --- Malen ------------------------------------------------------------------------------------------------------------

def _naechste(teile, p, i):
    """Abstand zur nächsten Form aus der Auswahl i."""
    d = teile[i[0]](p)
    for k in i[1:]: d = np.minimum(d, teile[k](p))
    return d


def _malen(P, N, teile, stoffe, sehen, werfen, hoch, schattig, form, fein, oben_=(0, 1, 0), vorn=None):
    """Farbe (OKLab), Tiefe und Volksfarbe-Anteil für Punkte P (n, 3) mit Blickrichtung N. sehen: Formen, die man treffen kann; werfen: alle, auch die nur Schatten geben.
    vorn: von dort sieht man das Teil immer (der eigene Arm), oben_ ist dabei oben im Bild. Sonst ist jede Seite gemalt, als stünde man vor ihr. form = (Zeilen, Spalten) der Punkte: Umgebung und Schatten sind weich und werden nur einmal je fertigem Bildpunkt (fein x fein Punkte) gerechnet."""
    c = P.mean(0, keepdims=True); weit = float(np.sqrt(((P - c) ** 2).sum(-1).max())); um = [float(f(c)[0]) for f in teile]
    trifft = [i for i in sehen if um[i] < weit + 0.22] or list(sehen); alle = sorted(set(trifft) | {i for i in werfen if um[i] < weit + 0.26})
    start = P + N * 0.07; t = np.zeros(len(P), F); live = np.arange(len(P))
    for _ in range(24):
        d = _naechste(teile, start[live] - N[live] * t[live, None], trifft); t[live] += np.maximum(d, 0) * 0.88; live = live[(d > 0.0010) & (t[live] < 0.40)]
        if len(live) == 0: break
    p = start - N * t[:, None]; achsen = np.eye(3, dtype=F); vorbei = np.nonzero(_naechste(teile, p, trifft) > 0.012)[0]
    if len(vorbei):  # am Saum vorbeigeschaut: die nächste Stelle der Form nehmen, nicht irgendetwas dahinter
        q = P[vorbei]
        for _ in range(4):
            zu = _unit(np.stack([_naechste(teile, q + a * 0.006, trifft) - _naechste(teile, q - a * 0.006, trifft) for a in achsen], -1))
            q = q - zu * _naechste(teile, q, trifft)[:, None]
        p[vorbei] = q; t[vorbei] = 0.07
    mitte = _naechste(teile, p, trifft); bend = 0.0
    for s in (0.018, 0.006):  # die feine Probe zuletzt: aus ihr kommt auch die Richtung der Fläche
        plus, minus = (np.stack([_naechste(teile, p + z * a * s, trifft) for a in achsen], -1) for z in (1, -1)); bend = bend + (plus.sum(-1) + minus.sum(-1) - 6 * mitte) / s
    n = _unit(plus - minus)
    n = np.where((n * N).sum(-1, keepdims=True) < 0.05, _unit(n + N * 0.6), n)  # Flanken, die man eigentlich nicht sieht
    einmal = np.arange(len(p)).reshape(form)[::fein, ::fein].ravel(); breit = lambda a: np.repeat(np.repeat(a.reshape(form[0] // fein, form[1] // fein), fein, 0), fein, 1).ravel()
    a, b = p[einmal], n[einmal]
    ao = 0.0
    for s, w in ((0.02, 0.8), (0.05, 0.7), (0.11, 0.55), (0.22, 0.4)): ao = ao + (s - np.clip(_naechste(teile, a + b * s, alle), 0, s)) / s * w
    ao = breit(np.clip(1 - ao * 0.40, 0, 1))
    U = _vec(oben_); h = N * _vec((1, 0, 1)); fl = np.sqrt((h * h).sum(-1, keepdims=True)); h = _unit(h + _vec((0, 0, 1)) * np.clip(1 - fl * 1.6, 0, 1)); auge = N
    if vorn is not None: auge = h = np.broadcast_to(_vec(vorn), N.shape)
    T = np.cross(U, h)
    key = _unit(-0.42 * T + 0.75 * U + 0.60 * h); lit = np.ones(len(a), F); w = np.full(len(a), 0.018, F); q = a + b * 0.008; zu = key[einmal]
    for _ in range(9): d = _naechste(teile, q + zu * w[:, None], alle); lit = np.minimum(lit, 7 * d / w); w = w + np.clip(d, 0.014, 0.07)
    lit = breit(np.clip(lit, 0, 1)); lit = 1 - schattig * (1 - lit * lit * (3 - 2 * lit))
    grat, ritze = np.clip(bend * 0.40 - 0.22, 0, 1), np.clip(-bend * 0.40 - 0.12, 0, 1)
    blick = _unit(auge + 0.22 * U); nl = (n * key).sum(-1); wrap = np.clip((nl + 0.25) / 1.25, 0, 1) * (0.34 + 0.66 * lit); oben = n @ U * 0.5 + 0.5
    ab = 2 * (n * blick).sum(-1, keepdims=True) * n - blick; ab = np.stack([(ab * T).sum(-1), ab @ U, (ab * h).sum(-1)], -1)
    glanz = np.clip((_unit(key + blick) * n).sum(-1), 0, 1)
    welche = np.array(trifft)[np.argmin(np.stack([teile[i](p) for i in trifft]), 0)]; lab = np.zeros((len(p), 3)); volk = np.zeros(len(p))
    for i in np.unique(welche):
        s = welche == i; m = stoffe[i]; matt = 0.16 + 0.60 * wrap[s] + 0.22 * oben[s] * ao[s]
        v = matt * (1 - m.metal) + m.metal * (0.25 * matt + 0.80 * getattr(m, "spiegel", _spiegel)(ab[s]) * (0.45 + 0.55 * lit[s]))
        v = v * (0.42 + 0.58 * ao[s]) + grat[s] * m.edge * 0.34 * (0.25 + 0.75 * wrap[s]) - ritze[s] * m.dirt * 0.42
        if m.grain is not None: v = v + (m.grain(p[s]) - 0.5) * m.grain_by
        v = v - 0.10 * stufe(-hoch - p[s, 1], -1.3, 0.0) * (1 - m.glow)  # zu den Füßen hin etwas dunkler
        stufig = getattr(m, "stufen", 0.45 * (1 - m.metal))  # Pinselstriche: der Ton springt weich zwischen wenigen Stufen
        if stufig and not m.glow:
            x = np.clip(v, 0, 1) * 7 + (noise(p[s], 0.07, 1, seed=11) - 0.5) * 0.5; g = np.floor(x); v = v * (1 - stufig) + stufig * (g + stufe(x - g, 0.32, 0.68)) / 7
        v = v * (1 - m.glow) + m.glow * 0.8; c = m.colour(np.clip(v, 0, 1), p[s]); c[:, 0] += m.gloss * glanz[s] ** m.tight * lit[s] * 0.6; lab[s] = c
        volk[s] = getattr(m, "volk", False)
    return lab, t, volk


class Glied:
    """Ein bewegliches Körperteil: Hüllen und Formen. ort = Gelenk in der stehenden Figur, damit unten dunkler gemalt wird als oben."""
    def __init__(self, ort):
        self.ort, self.huellen, self.teile, self.stoffe, self.fremd, self.schattig = np.array(ort, float), [], [], [], [], 1.0  # schattig: wie tief gemalte Schatten sind (unter einer Hutkrempe weniger)
        self.lage = None  # (Drehung, Nullpunkt, Maßstab) erst nach dem Malen, für Waffen in den Maßen ihres Bilds
        self.blick = {}  # oben_ und vorn für _malen
    def huelle(self, ringe, **mehr): r = Rohr(ringe, **mehr); self.huellen.append(r); return r
    def form(self, teil, stoff): teil = merken(teil); self.teile.append(teil); self.stoffe.append(stoff); return teil  # was darauf liegt, mit dem Ergebnis bauen
    def formen(self, paare):
        for t, s in paare: self.form(t, s)
    def schatten(self, teil): self.fremd.append(teil)  # wirft nur Schatten (der Kopf auf die Schultern)

    def malen(self, rohr, P, N, fein):
        teile = self.teile + self.fremd; eigen = [t for h in self.huellen for t in h.nur or ()]
        sehen = [i for i, t in enumerate(self.teile) if (t in rohr.nur if rohr.nur else t not in eigen)]
        h, w = P.shape[:2]; lab, tief, volk = np.zeros((h, w, 3)), np.zeros((h, w), F), np.zeros((h, w))
        g = (max(40, int(0.33 * h / max(rohr.hoch.sum(), 0.33))) if h > 60 else 90) // fein * fein
        for y in range(0, h, g):
            for x in range(0, w, g):
                f = np.s_[y:y + g, x:x + g]
                a, b, c = _malen(P[f].reshape(-1, 3).astype(F), _unit(N[f].reshape(-1, 3).astype(F)), teile, self.stoffe, sehen, sehen if rohr.allein else range(len(teile)), self.ort[1], self.schattig, P[f].shape[:2], fein, **self.blick)
                lab[f], tief[f], volk[f] = a.reshape(lab[f].shape), b.reshape(tief[f].shape), c.reshape(volk[f].shape)
        return lab, tief, volk


def _linie(tief, fein, rundum):
    """Feine dunkle Linie, wo ein Teil über dem anderen liegt."""
    ink = np.zeros_like(tief)
    for ax in (0, 1):
        for s in range(1, fein + 1):
            for z in (1, -1):
                d = tief - np.roll(tief, z * s, ax); d = d - np.abs(np.roll(tief, -z * s, ax) - tief)  # nur Stufen, keine Schrägen
                if not (ax == 1 and rundum): d[(slice(None),) * ax + (slice(0, s) if z > 0 else slice(-s, None),)] = 0
                ink = np.maximum(ink, np.clip((d - 0.007) * 70, 0, 1))
    return ink


def _packen(groessen, seite=BLATT):
    """Rechtecke auf ein Blatt legen (Skyline). Ergibt Orte oder None, wenn es nicht passt."""
    linie = [(0, 0, seite)]; orte = [None] * len(groessen)
    for i in sorted(range(len(groessen)), key=lambda i: (-groessen[i][1], -groessen[i][0])):
        w, h = groessen[i]; best = None
        for k, (x, _, _) in enumerate(linie):
            if x + w > seite: break
            y = max(l[1] for l in linie[k:] if l[0] < x + w)
            if y + h <= seite and (best is None or (y, x) < best): best = (y, x)
        if best is None: return None
        y, x = best; orte[i] = (x, y); neu = []
        for a, b, l in linie:
            if a < x: neu.append((a, b, min(l, x - a)))
            if a + l > x + w: neu.append((max(a, x + w), b, a + l - max(a, x + w)))
        linie = sorted(neu + [(x, y + h, w)])
    return orte


def bauen(glieder, seite=BLATT, fein=2, rand=None):
    """Alle Glieder malen. Ergibt die Textur (seite, seite, 4) und je Glied die Flächen (Orte, Richtungen, Bildstellen 0..1, Dreiecke)."""
    alle = [(n, r) for n, g in glieder.items() for r in g.huellen]
    rand = rand or (RAND if seite == BLATT else 5); px = seite / np.sqrt(sum(w[0] * w[1] for _, r in alle for w in r.groessen(1000) if w)) * 1000  # so groß wie möglich
    while True:
        orte = _packen([(w[0] + 2 * rand, w[1] + 2 * rand) for _, r in alle for w in r.groessen(px) if w], seite)
        if orte: break
        px *= 0.985
    blatt_ = np.zeros((seite, seite, 4)); blatt_[..., 3] = 1; belegt = np.zeros((seite, seite), bool); netz = {n: [[], [], [], []] for n in glieder}
    fertig = [(n, r, s) for n, r in alle for s in r.stuecke(px, fein)]
    print(f"  {px:.0f} Bildpunkte je Einheit, {len(fertig)} Stücke, {sum(len(s[7]) for _, _, s in fertig)} Dreiecke", flush=True)
    for (n, r, (w, h, P, N, V, VN, st, dr, rundum)), (x, y) in zip(fertig, orte):
        lab, tief, volk = glieder[n].malen(r, P, N, fein)
        lin = np.clip(to_linear(from_oklab(np.concatenate([np.clip(lab[..., :1], 0, 1), lab[..., 1:]], -1))), 0, 1) * (1 - 0.50 * _linie(tief, fein, rundum)[..., None])
        klein = lambda a: a.reshape(h, fein, w, fein, -1).mean((1, 3))
        f = np.concatenate([to_srgb(klein(lin)), 1 - klein(volk) * 0.8], -1)  # Alpha 1 = nie färben, 0,2 = ganz Volksfarbe
        f = np.pad(f, ((rand, rand), (0, 0), (0, 0)), "edge"); f = np.pad(f, ((0, 0), (rand, rand), (0, 0)), "wrap" if rundum else "edge")
        q = np.s_[y:y + h + 2 * rand, x:x + w + 2 * rand]; blatt_[q] = f; belegt[q] = True
        if glieder[n].lage: m, o, mass = glieder[n].lage; V, VN = (V - o) @ m * mass, VN @ m
        a = netz[n]; k = sum(len(v) for v in a[0]); a[0].append(V); a[1].append(VN); a[2].append((st + rand + (x, y)) / seite); a[3].append(dr + k)
    m = blatt_[belegt].mean(0); blatt_[~belegt] = m; blatt_[~belegt, 3] = 1
    return blatt_, {n: [np.concatenate(v) for v in a] for n, a in netz.items()}


# --- Speichern --------------------------------------------------------------------------------------------------------

def _glb(ziel, j, daten):
    j["buffers"] = [{"byteLength": len(daten)}]; kopf = json.dumps(j, separators=(",", ":")).encode(); kopf += b" " * (-len(kopf) % 4); daten += b"\0" * (-len(daten) % 4)
    with open(ziel, "wb") as f:
        f.write(struct.pack("<4sIIII", b"glTF", 2, 28 + len(kopf) + len(daten), len(kopf), 0x4E4F534A) + kopf + struct.pack("<II", len(daten), 0x004E4942) + daten)


def _anhaengen(j, daten, feld, art, ziel=None):
    """Zahlenfeld als Zugriff in ein glTF hängen, ergibt seine Nummer."""
    daten += b"\0" * (-len(daten) % 4); roh = feld.tobytes()
    j["bufferViews"].append({"buffer": 0, "byteOffset": len(daten), "byteLength": len(roh), **({"target": ziel} if ziel else {})}); daten += roh
    a = {"bufferView": len(j["bufferViews"]) - 1, "componentType": 5126 if feld.dtype == np.float32 else 5123, "count": len(feld), "type": art}
    if art == "VEC3": a |= {"min": feld.min(0).tolist(), "max": feld.max(0).tolist()}
    j["accessors"].append(a); return len(j["accessors"]) - 1


def _netz(j, daten, flaechen, k=1.0):
    V, N, U, D = flaechen; genutzt = np.unique(D); neu = np.zeros(len(V), int); neu[genutzt] = np.arange(len(genutzt))
    return {"attributes": {"POSITION": _anhaengen(j, daten, (V[genutzt] * k).astype("<f4"), "VEC3", 34962), "NORMAL": _anhaengen(j, daten, N[genutzt].astype("<f4"), "VEC3", 34962),
        "TEXCOORD_0": _anhaengen(j, daten, U[genutzt].astype("<f4"), "VEC2", 34962)}, "indices": _anhaengen(j, daten, neu[D].astype("<u2").reshape(-1), "SCALAR", 34963), "material": 0}


def _stoff(name): return {"materials": [{"name": name, "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": 0.9}}], "textures": [{"sampler": 0, "source": 0}],
    "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}], "images": [{"uri": name + ".png"}]}


def speichern_figur(ziel, name, blatt_, netz):
    """Gelenke und Bewegungen aus dem Vorrat (Kenney, CC0), Flächen und Bild von uns: <name>.glb und <name>.png."""
    b = zipfile.ZipFile(VORRAT).read("Models/GLB format/character-a.glb"); n = struct.unpack("<I", b[12:16])[0]; alt, roh = json.loads(b[20:20 + n]), b[20 + n + 8:]
    j = {"asset": {"version": "2.0", "generator": "figuren.py"}, "scene": 0, "scenes": [{"name": name, "nodes": [0]}], "nodes": alt["nodes"], "meshes": [], "accessors": [], "bufferViews": [], "animations": alt["animations"], **_stoff(name)}
    daten = bytearray(); neu = {}
    for a in alt["animations"]:
        for s in a["samplers"]:
            for k in ("input", "output"):
                if s[k] not in neu:
                    z = dict(alt["accessors"][s[k]]); v = alt["bufferViews"][z["bufferView"]]; o = v.get("byteOffset", 0); daten += b"\0" * (-len(daten) % 4)
                    j["bufferViews"].append({"buffer": 0, "byteOffset": len(daten), "byteLength": v["byteLength"], **({"byteStride": v["byteStride"]} if "byteStride" in v and "target" in v else {})})
                    daten += roh[o:o + v["byteLength"]]
                    z["bufferView"] = len(j["bufferViews"]) - 1; neu[s[k]] = len(j["accessors"]); j["accessors"].append(z)
                s[k] = neu[s[k]]
    j["nodes"][0]["name"] = name
    for k in j["nodes"]:
        if "mesh" in k: k["mesh"] = len(j["meshes"]); j["meshes"].append({"name": k["name"], "primitives": [_netz(j, daten, netz[k["name"]], 1 / k.get("scale", [1])[0])]})
    _glb(os.path.join(ziel, name + ".glb"), j, bytes(daten)); _bild(ziel, name, blatt_); kopf_ganz(ziel, name, name + "_head")


def kopf_ganz(ziel, name, netz):
    """Einlese-Vorgabe für Godot: Dieses Netz wird in der Ferne nicht vereinfacht. In der Karte sieht man fast nur den Kopf, und mit halb so vielen Dreiecken knickten Stahlkreuz und Grat im Tuch."""
    p = os.path.join(ziel, name + ".glb.import"); s = open(p).read() if os.path.exists(p) else '[remap]\n\nimporter="scene"\n\n[params]\n\n_subresources={}\n'
    if "_subresources={}" in s: open(p, "w").write(s.replace("_subresources={}", '_subresources={"meshes": {"%s": {"generate/lods": 2}}}' % netz))


def speichern_ding(ziel, name, blatt_, flaechen):
    """Ein einzelnes Teil ohne Gelenke (Waffe)."""
    j = {"asset": {"version": "2.0", "generator": "figuren.py"}, "scene": 0, "scenes": [{"name": name, "nodes": [0]}], "nodes": [{"name": name, "mesh": 0}], "meshes": [], "accessors": [], "bufferViews": [], **_stoff(name)}
    daten = bytearray(); j["meshes"].append({"name": name, "primitives": [_netz(j, daten, flaechen)]}); _glb(os.path.join(ziel, name + ".glb"), j, bytes(daten))
    _bild(ziel, name, blatt_)


def _bild(ziel, name, blatt_): Image.fromarray((np.clip(blatt_, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(ziel, name + ".png"), optimize=True)


# --- Ansehen ohne Spiel -----------------------------------------------------------------------------------------------

GELENKE = {"leg-left": (0.2, 1.0, 0), "leg-right": (-0.2, 1.0, 0), "torso": (0, 0.7, 0), "arm-left": (0.4, 1.8, -0.1), "arm-right": (-0.4, 1.8, -0.1), "head": (0, 1.9, 0)}


def ansicht(blatt_, netz, hoch=520, yaw=0.0, pitch=8.0, volk="#3f74d8", haltung=None, boden="#8a9a72", breit=0.62, spanne=3.5, gelenke=GELENKE):
    """Schlichtes Bild der Figur in der Sonne des Spiels. haltung = {Glied: Grad nach vorn}."""
    n = hoch * 2; w = int(hoch * breit) * 2; bild = np.zeros((n, w, 3)) + to_linear(np.array(rgb(boden))); tiefe = np.full((n, w), -9.0); m = matrix(pitch=pitch) @ matrix(yaw=yaw)
    licht = _unit(_vec((-0.45, 0.77, 0.45)))
    lin = to_linear(blatt_[..., :3]); lin = lin * (1 + (to_linear(np.array(rgb(volk))) - 1) * ((1 - blatt_[..., 3:]) / 0.8)); g = len(blatt_)
    for name, (V, N, U, D) in netz.items():
        a = np.radians((haltung or {}).get(name, 0)); d = np.array([[1, 0, 0], [0, np.cos(a), np.sin(a)], [0, -np.sin(a), np.cos(a)]])
        P = (V @ d.T + gelenke.get(name, (0, 0, 0)) - np.array([0, 1.45, 0])) @ m.T; L = N @ d.T @ (matrix(yaw=yaw).T)
        s = np.stack([P[:, 0] / spanne * n + w / 2, n / 2 - P[:, 1] / spanne * n], -1)
        for t in D:
            q = s[t]; f = (q[1, 0] - q[0, 0]) * (q[2, 1] - q[0, 1]) - (q[2, 0] - q[0, 0]) * (q[1, 1] - q[0, 1])
            if f >= 0: continue  # abgewandt
            x0, y0 = np.maximum(np.floor(q.min(0)), 0).astype(int); x1, y1 = np.minimum(np.ceil(q.max(0)) + 1, (w, n)).astype(int)
            if x1 <= x0 or y1 <= y0: continue
            X, Y = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5); b1 = ((X - q[0, 0]) * (q[2, 1] - q[0, 1]) - (q[2, 0] - q[0, 0]) * (Y - q[0, 1])) / f
            b2 = ((q[1, 0] - q[0, 0]) * (Y - q[0, 1]) - (X - q[0, 0]) * (q[1, 1] - q[0, 1])) / f; b0 = 1 - b1 - b2
            z = b0 * P[t[0], 2] + b1 * P[t[1], 2] + b2 * P[t[2], 2]; alt = tiefe[y0:y1, x0:x1]; k = (b0 >= -1e-6) & (b1 >= -1e-6) & (b2 >= -1e-6) & (z > alt)
            if not k.any(): continue
            uv = (b0[k][:, None] * U[t[0]] + b1[k][:, None] * U[t[1]] + b2[k][:, None] * U[t[2]]) * g - 0.5; i = np.clip(np.floor(uv).astype(int), 0, g - 2)
            r = np.clip(uv - i, 0, 1); x, y = i[:, 0], i[:, 1]; fx, fy = r[:, :1], r[:, 1:]
            c = (lin[y, x] * (1 - fx) + lin[y, x + 1] * fx) * (1 - fy) + (lin[y + 1, x] * (1 - fx) + lin[y + 1, x + 1] * fx) * fy
            nn = b0[k][:, None] * L[t[0]] + b1[k][:, None] * L[t[1]] + b2[k][:, None] * L[t[2]]; nn = nn / np.sqrt((nn * nn).sum(-1, keepdims=True))
            hell = np.clip(nn @ (matrix(yaw=0) @ licht), 0, 1)[:, None] * np.array([1, 0.96, 0.88]) + 0.45 * np.array([0.92, 0.97, 1.08]) * (0.75 + 0.25 * nn[:, 1:2])
            alt[k] = z[k]; bild[y0:y1, x0:x1][k] = c * hell
    return Image.fromarray((to_srgb(np.clip(bild.reshape(hoch, 2, w // 2, 2, 3).mean((1, 3)), 0, 1)) * 255 + 0.5).astype(np.uint8))


def tafel(ziel, blatt_, netz, volk="#3f74d8", hoch=520, gelenke=GELENKE, **mehr):
    """Blatt zum Beurteilen: rundum groß, im Schritt, dazu in Spielgröße, in Kartengröße, grau und als schwarze Fläche."""
    schritt = {"leg-left": 28, "leg-right": -28, "arm-left": -28, "arm-right": 28}
    blick = lambda yaw, **k: ansicht(blatt_, netz, hoch, yaw, volk=volk, gelenke=gelenke, **{**mehr, **k})
    gross = [blick(-32), blick(0, pitch=4), blick(62), blick(180), blick(215), blick(-28, haltung=schritt), blick(-30, pitch=52)]; w = gross[0].width
    b = Image.new("RGB", (w * len(gross), hoch + 190), "#8a9a72")
    for i, g in enumerate(gross): b.paste(g, (i * w, 0))
    x = 8
    for g in (gross[0], gross[3], gross[6]):
        for s in (180, 70, 40): k = g.resize((round(w * s / hoch), s), Image.LANCZOS); b.paste(k, (x, hoch + 5)); x += k.width + 6
    grau = gross[0].resize((round(w * 180 / hoch), 180), Image.LANCZOS).convert("L").convert("RGB"); b.paste(grau, (x, hoch + 5)); x += grau.width + 6
    rot = ansicht(blatt_, netz, 180, -32, volk="#d8392c", gelenke=gelenke, **mehr); b.paste(rot, (x, hoch + 5)); b.save(ziel); return b
