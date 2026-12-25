"""Himmel: Haufenwolken (assets/sky/clouds.png) und Mond (assets/sky/moon.png), nur mit numpy und Pillow, immer dasselbe Ergebnis.
    python3 tools/malen/himmel.py
Das Wolkenbild trägt Formen statt Farben: rot = Abstand zum Umriss (halb = Rand, innen heller, am Rand fein abgestuft), grün und blau = Neigung der gemalten Fläche.
Farbe, Licht und der flache Boden entstehen erst in assets/sky/sky.gdshader: So zeigt die helle Seite immer zur Sonne und die dunkle nach unten, egal
wohin man schaut. Fest gemaltes Licht stünde auf einer Seite des Himmels auf dem Kopf.
"""
import os
import numpy as np
from PIL import Image
from malkasten import N, Sheet, cover, dab, lump, noise, oklab, rgb, sample, step, turned

ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "sky")

# --- Wolken -----------------------------------------------------------------------------------------------------------

B = 1024  # Bildbreite, sie läuft an allen Rändern um
WEIT = 96.0  # so viele Bildpunkte reicht der Abstand zum Umriss nach innen und außen
FEIN = 24.0  # darunter ist er feiner abgestuft (Stufen von 0,15 statt 0,75 Bildpunkten), sonst wird der Rand am Himmel zackig
WOLKEN = [  # Mitte x, y, Halbmesser, Form. Zwei große, drei mittlere, vier kleine, dazwischen Lücken: Berühren sie sich, hält der Shader den Boden der einen für die Kante der
    # anderen und malt dort einen grauen Saum. Einige liegen über dem Bildrand, sonst liefe dort eine Gasse durch den Himmel
    (275, 300, 186, 20), (620, 330, 112, 26), (15, 440, 48, 8), (770, 735, 160, 7), (1000, 590, 52, 6), (985, 850, 34, 2), (815, 70, 106, 21), (640, 1010, 38, 1), (300, 850, 82, 12)]


def baelle(R, form):
    """Bauplan einer Wolke aus Bällen (x, y, Halbmesser, Höhe der Mitte): ein bis drei große, um ihren freien Rand Köpfe in ungleichen Größen, darauf Knollen, auf der Fläche Beulen."""
    r = np.random.default_rng(form); n = 3 if R > 120 else 2 if R > 45 else 1; w0 = r.random() * 6.28; kern = []
    for i in range(n):
        gross = R * ((0.60, 0.46, 0.36)[i] if n == 3 else (0.66, 0.44)[i] if n == 2 else 0.78); w = w0 + (0, 0, 2.6)[i] + r.normal() * 0.35; d = 0 if i == 0 else R * r.uniform(0.52, 0.66); kern.append((np.cos(w) * d, np.sin(w) * d * 0.8, gross))
    mx, my = (np.average([k[i] for k in kern], weights=[k[2] ** 2 for k in kern]) for i in (0, 1)); kern = [(x - mx, y - my, k) for x, y, k in kern]
    alle = [(x, y, k, 0.0) for x, y, k in kern]; frei = lambda x, y, eng: all(np.hypot(x - a, y - b) > c * eng for a, b, c in kern); koepfe = []
    for x, y, gross in kern:
        w = r.random() * 6.28; ende = w + 5.9
        while w < ende:
            k = gross * (r.uniform(0.40, 0.62) if r.random() < 0.55 else r.uniform(0.20, 0.34)); a, b = x + np.cos(w) * (gross - k * r.uniform(0.15, 0.5)), y + np.sin(w) * (gross - k * r.uniform(0.15, 0.5))
            if frei(a, b, 0.72): koepfe.append((a, b, k)); alle.append((a, b, k, k * 0.1))
            w += k / gross * r.uniform(1.25, 2.1)
    for x, y, gross in koepfe:
        for _ in range(int(r.integers(0, 4)) if gross > R * 0.12 else 0):
            w = np.arctan2(y, x) + r.normal(); k = gross * r.uniform(0.26, 0.5); a, b = x + np.cos(w) * gross * 0.88, y + np.sin(w) * gross * 0.88
            if frei(a, b, 1.0): alle.append((a, b, k, k * 0.1))
    for x, y, gross in kern:
        for _ in range(6 if R > 120 else 4 if R > 45 else 2):
            w = r.random() * 6.28; d = gross * np.sqrt(r.uniform(0.02, 0.62)); k = gross * r.uniform(0.30, 0.50); alle.append((x + np.cos(w) * d, y + np.sin(w) * d, k, np.sqrt(gross * gross - d * d) - k * r.uniform(0.35, 0.6)))
    return alle


def formen(x, y, R, form):
    """Aus den Bällen: Abstand zum gemeinsamen Umriss und Neigung (teils die Lage in der ganzen Wolke, teils die Beule, auf der man steht)."""
    summe, hoch, nx, ny = np.full(x.shape, 1e-30), np.full(x.shape, 1e-30), np.zeros(x.shape), np.zeros(x.shape); w = x.shape[0] // 2; rand = WEIT + 40
    for a, b, k, z in baelle(R, form):
        i0, i1, j0, j1 = (int(np.clip(v + w, 0, 2 * w)) for v in (b - k - rand, b + k + rand, a - k - rand, a + k + rand)); t = np.s_[i0:i1, j0:j1]; dx, dy = x[t] - a, y[t] - b; d = np.hypot(dx, dy)
        summe[t] += np.exp(np.minimum((k - d) / 3.0, 300)); g = np.where(d < k, np.exp(np.minimum((z + np.sqrt(np.maximum(k * k - d * d, 0))) / 5, 80)), np.exp((k - d) / 6 - 8)); hoch[t] += g; nx[t] += g * dx / np.maximum(d, k); ny[t] += g * dy / np.maximum(d, k)
    f = np.maximum(3.0 * np.log(summe), -WEIT); g = np.where(np.any([np.hypot(x - a, y - b) < k * 0.9 for a, b, k, z in baelle(R, form) if z == 0], 0), f, -WEIT)
    for _ in range(int(R)):  # Buckel der Köpfe abflachen, bis sie zum großen Ball hin nur noch steigen: Sonst bleiben lose Stücke in der Luft, wo der Shader den Boden abschleift
        h = g.copy(); h[1:] = np.maximum(h[1:], g[:-1]); h[:-1] = np.maximum(h[:-1], g[1:]); h[:, 1:] = np.maximum(h[:, 1:], g[:, :-1]); h[:, :-1] = np.maximum(h[:, :-1], g[:, 1:]); g = np.minimum(f, h)
    l = np.maximum(np.hypot(x, y), R); return np.maximum(g, np.minimum(f, 0)), np.stack([0.40 * x / l + 0.68 * nx / hoch, 0.40 * y / l + 0.68 * ny / hoch], -1)


def tupfen(rand, neigung, R, form):
    """Mit dem runden Pinsel darüber: Jeder Tupfer trägt die Neigung unter seiner Mitte glatt auf, am Rand steht er ein wenig über."""
    r = np.random.default_rng(form); n = rand.shape[0]; bild, um = neigung.copy(), rand.copy()
    for lang, breit, menge in ((0.40, 0.25, 1.7), (0.24, 0.15, 1.5), (0.13, 0.09, 0.35)):
        L, W = R * lang * (1.2 - R / 500) + 5, R * breit * (1.2 - R / 500) + 3; m = int(L * 0.8 + W * 0.2) + 3; v, u = np.mgrid[-m:m + 1, -m:m + 1].astype(float)
        for _ in range(int(menge * np.pi * (R * 1.25) ** 2 / (L * W))):
            w, d = r.random() * 6.28, R * 1.35 * np.sqrt(r.random()); x, y = int(n // 2 + np.cos(w) * d), int(n // 2 + np.sin(w) * d)
            if rand[y, x] < W * 0.12: continue
            farbe = neigung[y, x] + r.normal(0, 0.03, 2); quer = np.degrees(np.arctan2(-farbe[0], -farbe[1])) + r.normal() * 25; g = r.uniform(0.75, 1.25); t = np.s_[y - m:y + m + 1, x - m:x + m + 1]
            d = turned(lump(L * g * r.uniform(0.38, 0.60), W * g * r.uniform(0.40, 0.60), int(r.integers(1 << 30)), 0.10, 4), quer)(u, v); bild[t] += (farbe - bild[t]) * np.clip(0.5 - d / 4, 0, 1)[..., None] * 0.8
            if rand[y, x] < W * 0.5: um[t] = np.where(d < 6, np.maximum(um[t], np.minimum(-d, 8)), um[t])
    return um, bild


def wolken():
    rand, neigung = np.full((B, B), -WEIT), np.zeros((B, B, 2)); krumm = [(noise(9, 50 + i, 2) - 0.5) * 34 for i in (0, 1)]
    for mx, my, R, form in WOLKEN:
        w = int(R * 1.75 + WEIT * 0.6 + 40); y, x = np.mgrid[-w:w, -w:w]; t = (y + my) % B, (x + mx) % B; s = min(1, R / 110)
        f, n = tupfen(*formen(x + s * sample(krumm[0], (x + mx) / B, (y + my) / B), y + s * sample(krumm[1], (x + mx) / B, (y + my) / B), R, form), R, form)
        vorn = f > rand[t]; rand[t] = np.where(vorn, f, rand[t]); neigung[t] = np.where(vorn[..., None], n, neigung[t])
    rand *= (1 + FEIN / WEIT) / (np.abs(rand) + FEIN)
    return np.concatenate([rand[..., None], neigung], -1) * 0.5 + 0.5


# --- Mond -------------------------------------------------------------------------------------------------------------

SCHEIBE = 0.46  # Halbmesser in Bildbreiten
FLECKEN = [  # Mitte x, y, halbe Breite und Höhe, Drehung, Dunkelheit: ein Bogen auf der linken Seite. Rechts unten bleibt es leer, sonst schaut ein Gesicht herunter
    (0.360, 0.400, 0.130, 0.092, 38, 1.0), (0.515, 0.262, 0.098, 0.058, -18, 0.8), (0.262, 0.575, 0.070, 0.100, 14, 0.75), (0.672, 0.300, 0.050, 0.040, 30, 0.6), (0.392, 0.700, 0.078, 0.046, 24, 0.5), (0.512, 0.455, 0.050, 0.034, -30, 0.45)]
KRATER = [(0.655, 0.665, 0.034), (0.560, 0.815, 0.020), (0.770, 0.480, 0.017)]


def mond():
    b = Sheet("#ece6d8", wobble=0.007, seed=4); y, x = (np.mgrid[0:N, 0:N] + 0.5) / N; r = np.random.default_rng(8); ganz = np.s_[:, :]; wellig = noise(4, 71, 3) - 0.5; tief = (x - 0.5) * 0.62 + (y - 0.5) * 0.78 + 0.30 * wellig  # Licht von links oben
    b.lay(ganz, step(-tief, 0.01, 0.10), oklab(rgb("#faf4e3"))); b.lay(ganz, step(tief, 0.15, 0.23), oklab(rgb("#dcd8d9"))); b.lay(ganz, step(tief, 0.29, 0.37), oklab(rgb("#c6c7d3")))
    for _ in range(60):  # breite Tupfer rundum: die Fläche ist gemalt, nicht gefüllt
        w, d = r.random() * 6.28, SCHEIBE * np.sqrt(r.random()); mx, my = 0.5 + np.cos(w) * d, 0.5 + np.sin(w) * d; t, u, v = b.window(mx, my, 0.09); k = turned(dab(r.uniform(0.07, 0.13), r.uniform(0.022, 0.04), int(r.integers(9999))), np.degrees(w) + 90 + r.normal() * 18)(u, v)
        b.lay(t, cover(k, 5) * 0.6, b.lab[int(my * N), int(mx * N)] + [r.normal() * 0.010, 0, r.normal() * 0.004])
    for i, (mx, my, lang, hoch, w, dunkel) in enumerate(FLECKEN):  # außen ein blasser Saum, innen der Fleck, darauf ein paar Striche
        farbe = oklab(rgb("#a9adbf")) + np.array([0.06, 0.001, 0.006]) * (1 - dunkel); t, u, v = b.window(mx, my, lang * 1.7); saum = turned(lump(lang * 1.12, hoch * 1.20, 40 + i, 0.16, 5), w)(u, v); kern = turned(lump(lang * 0.90, hoch * 0.88, 60 + i, 0.20, 5), w)(u, v)
        b.lay(t, cover(saum, 9) * 0.55, farbe + [0.05, 0.001, 0.008]); b.lay(t, cover(kern, 5) * 0.95, farbe)
        for _ in range(5): k = turned(dab(lang * r.uniform(0.6, 1.1), hoch * r.uniform(0.20, 0.36), int(r.integers(999))), w + r.normal() * 12, r.normal() * lang * 0.3, r.normal() * hoch * 0.4)(u, v); b.lay(t, cover(k, 4) * cover(kern + 0.004, 6) * 0.75, farbe + [r.choice([-0.022, 0.024]), 0, 0])
    for i, (mx, my, k) in enumerate(KRATER):  # helle Schale, oben links der Schatten der Wand
        t, u, v = b.window(mx, my, k * 2.4); loch = lump(k, k * 0.92, 90 + i, 0.07); d = loch(u, v)
        b.lay(t, cover(lump(k * 1.55, k * 1.42, 95 + i, 0.13)(u, v), 8) * 0.7, oklab(rgb("#fbf5e6"))); b.lay(t, cover(d, 2), oklab(rgb("#d3d1d8"))); b.lay(t, cover(np.maximum(d, -loch(u - k * 0.34, v - k * 0.40)), 2), oklab(rgb("#a6a9bb")))
    q = np.hypot(x - 0.5, y - 0.5) / SCHEIBE; b.lab[..., 0] -= 0.035 * step(q, 0.86, 1.0) * np.clip(0.4 + tief * 2.4, 0, 1); deckt = 1 - step(q + wellig * 0.010, 0.950, 1.045)
    klein = lambda a: a.reshape(N // 2, 2, N // 2, 2, -1).mean((1, 3)); a = klein(deckt); g = np.maximum(deckt, 1e-4)[..., None]; return np.concatenate([klein(np.clip(b.image, 0, 1) * g) / klein(g), a], -1)


if __name__ == "__main__":
    for name, bild in (("clouds", wolken()), ("moon", mond())): Image.fromarray((np.clip(bild, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(ZIEL, name + ".png"), optimize=True); print(name, bild.shape)
