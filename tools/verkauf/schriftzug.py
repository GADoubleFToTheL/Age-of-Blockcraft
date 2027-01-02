#!/usr/bin/env python3
"""Der Schriftzug: der Name des Spiels aus behauenem Stein. schriftzug.py [name] [ziel.png]

Der Name steht nur in project.godot; ein anderer Name als Angabe ist zum Ausprobieren da. Schrift ist die des Startbildschirms (Grenze ExtraBold).
Aufbau wie von einem Steinmetz: jeder Buchstabe einzeln gesetzt und ein wenig verdreht, aus zwei Steinen mit einer Fuge auf immer anderer Höhe, Kanten
von Hand gebrochen, Licht von links oben, unten dran die Tiefe des Steins und ein dunkler Saum. Das längste Wort steht groß, was davor oder danach kommt,
steht auf einem Band in der Farbe des eigenen Volks darüber oder darunter. Zufall bestimmt nur, wo gezeichnete Formen sitzen, und ist fest."""
import os, re, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

WURZEL = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(WURZEL, "tools", "malen"))
from malkasten import oklab, from_oklab, rgb  # noqa: E402

SCHRIFT = os.path.join(WURZEL, "assets", "fonts", "grenze-latin-800-normal.woff2")
FEST = ["-liga", "-clig", "-dlig"]  # keine verbundenen Buchstaben: jeder ist ein eigener Stein
FETT = 0.022  # so viel dicker als die Schrift ist jeder Strich, Anteil der Höhe


def name_des_spiels():
    with open(os.path.join(WURZEL, "project.godot"), encoding="utf-8") as datei:
        return re.search(r'^config/name="(.*)"$', datei.read(), re.M).group(1)


def zeilen(name):
    """Das längste Wort steht groß für sich. Was davor steht, kommt klein darüber, was dahinter steht, klein darunter."""
    worte = name.split()
    gross = max(range(len(worte)), key=lambda i: (len(worte[i]), i))
    return " ".join(worte[:gross]), worte[gross], " ".join(worte[gross + 1:])


# --- Rechnen ----------------------------------------------------------------------------------------------------------

def abstand(maske, weit):
    """Abstand jedes Punkts der Maske zum nächsten Punkt außerhalb, höchstens weit."""
    h, b = maske.shape; zeile = np.arange(h)[:, None]
    oben = zeile - np.maximum.accumulate(np.where(maske, -weit - 1, zeile), 0)
    unten = np.minimum.accumulate(np.where(maske, h + weit, zeile)[::-1], 0)[::-1] - zeile
    g = np.minimum(np.minimum(oben, unten), weit + 1).astype(np.float32) ** 2; best = g.copy()
    for dx in range(1, int(weit) + 1):
        best[:, dx:] = np.minimum(best[:, dx:], g[:, :-dx] + dx * dx); best[:, :-dx] = np.minimum(best[:, :-dx], g[:, dx:] + dx * dx)
    return np.minimum(np.sqrt(best), weit)


def wellig(h, b, feld, r, glatt=True):
    """Zufall um 0 (-1 bis 1) aus Stützpunkten alle feld Punkte: glatt oder in geraden Stücken, wie mit dem Meißel gezogen."""
    nx, ny = int(b / feld) + 3, int(h / feld) + 3; k = r.uniform(-1, 1, (ny, nx)).astype(np.float32)
    x, y = np.arange(b) / feld, np.arange(h) / feld; x0, y0 = x.astype(int), y.astype(int); fx, fy = (x - x0).astype(np.float32), (y - y0).astype(np.float32)
    if glatt: fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    fy = fy[:, None]; y0 = y0[:, None]
    return (k[y0, x0] * (1 - fx) + k[y0, x0 + 1] * fx) * (1 - fy) + (k[y0 + 1, x0] * (1 - fx) + k[y0 + 1, x0 + 1] * fx) * fy


def nimm(a, x, y):
    """Werte von a an krummen Stellen, außen 0."""
    h, b = a.shape; x = np.clip(x, 0, b - 1.001); y = np.clip(y, 0, h - 1.001); x0, y0 = x.astype(int), y.astype(int); fx, fy = x - x0, y - y0
    return (a[y0, x0] * (1 - fx) + a[y0, x0 + 1] * fx) * (1 - fy) + (a[y0 + 1, x0] * (1 - fx) + a[y0 + 1, x0 + 1] * fx) * fy


def stufe(t, von, bis):
    t = np.clip((t - von) / (bis - von), 0, 1); return t * t * (3 - 2 * t)


def treppe(wert, farben, hart=0.35):
    """Farbtreppe mit kurzen Übergängen zwischen den Stufen: gemalt, nicht verlaufen. wert 0 bis 1."""
    l = oklab(np.array([rgb(f) for f in farben])).astype(np.float32); n = len(farben) - 1; w = np.clip(wert, 0, 1) * n; i = np.minimum(w.astype(int), n - 1); f = stufe(w - i, 0.5 - hart / 2, 0.5 + hart / 2)[..., None]
    return l[i] * (1 - f) + l[i + 1] * f


# --- Steine -----------------------------------------------------------------------------------------------------------
GESICHT = ["#b9a08f", "#dcc6a8", "#f0dfc0", "#faf0d8", "#fffaea"]  # heller Kalkstein: unten Sand, oben fast weiß
KANTE = ["#5c4560", "#8d6c74", "#c4a08c", "#f2dcb4", "#fffdf2"]  # die gebrochene Kante: unten rechts kühler Schatten, oben links Licht
TIEFE = ["#241a33", "#3a2a48", "#584058", "#7c5d68"]  # Seite des Steins, im Schatten
SAUM = "#140e1e"


def buchstabe(zeichen, font, r, hoch, grob, fuge):
    """Ein Stein: Maske (0/1) und Lage ihrer Ecke zur Grundlinie."""
    l, o, re_, u = font.getbbox(zeichen, anchor="ls", features=FEST); rand = int(hoch * 0.16); b, h = re_ - l + 2 * rand, u - o + 2 * rand
    roh = Image.new("L", (b, h)); dick = int(hoch * FETT)
    ImageDraw.Draw(roh).text((rand - l, rand - o), zeichen, 255, font, anchor="ls", features=FEST, stroke_width=dick)
    a = np.asarray(roh, np.float32) / 255; y, x = np.mgrid[0:h, 0:b].astype(np.float32); w = np.radians(r.uniform(-1.3, 1.3)) * grob; mx, my = b / 2, h / 2; f = hoch * 0.24
    lage = (y < rand - o - hoch * fuge).astype(int)
    ux, uy = x + wellig(h, b, f, r, False) * hoch * 0.012 * grob + (r.uniform(-1, 1, 2) * hoch * 0.014 * grob)[lage], y + wellig(h, b, f, r, False) * hoch * 0.012 * grob
    return nimm(a, (ux - mx) * np.cos(w) - (uy - my) * np.sin(w) + mx, (ux - mx) * np.sin(w) + (uy - my) * np.cos(w) + my) > 0.5, l - rand, o - rand


def zeile(text, hoch, r, grob=1.0, luft=0.045):
    """Setzt eine Zeile aus Steinen. Zurück: Nummer des Buchstabens je Punkt (0 = Luft), Grundlinie (y), Höhe der Fuge je Nummer."""
    font = ImageFont.truetype(SCHRIFT, 1000); versal = -font.getbbox("H", anchor="ls")[1]; font = ImageFont.truetype(SCHRIFT, int(round(1000 * hoch / versal)))
    teile = []; fugen = [0.0]; x = 0.0
    for i, z in enumerate(text):
        x = font.getlength(text[:i + 1], features=FEST) - font.getlength(z, features=FEST) + i * hoch * luft
        if z != " ":
            fuge = r.uniform(0.24, 0.46) + (0.16 if len(teile) % 2 else 0.0); m, dx, dy = buchstabe(z, font, r, hoch, grob, fuge)
            hub = r.uniform(-1, 1) * hoch * 0.010 * grob; teile.append((m, int(x + dx), int(dy + hub))); fugen.append(fuge - hub / hoch)
    links = min(t[1] for t in teile); oben = min(t[2] for t in teile); b = max(t[1] + t[0].shape[1] for t in teile) - links; h = max(t[2] + t[0].shape[0] for t in teile) - oben
    nr = np.zeros((h, b), np.int16)
    for i, (m, tx, ty) in enumerate(teile):
        k = nr[ty - oben:ty - oben + m.shape[0], tx - links:tx - links + m.shape[1]]; k[m & (k == 0)] = i + 1
    return nr, -oben, fugen


def gesicht_malen(nr, grund, fugen, hoch, r, fein=1.0):
    """Farbe der Vorderseiten (oklab): breite gebrochene Kante, leicht gekippte Hiebflächen, Fugen wie Mauerlagen, ein paar Scharten."""
    h, b = nr.shape; fase = hoch * (0.075 if fein > 0 else 0.052); bild = np.zeros((h, b, 3), np.float32); licht = np.array([-0.52, -0.70, 0.49]); licht /= np.linalg.norm(licht)
    for i in range(1, nr.max() + 1):
        ys, xs = np.nonzero(nr == i); y0, y1, x0, x1 = max(ys.min() - 3, 0), ys.max() + 4, max(xs.min() - 3, 0), xs.max() + 4
        m = nr[y0:y1, x0:x1] == i; hh, bb = m.shape; d = abstand(m, int(fase * 1.6) + 2)
        breit = fase * (1.0 + 0.34 * fein * wellig(hh, bb, hoch * 0.20, r, False))
        y, x = np.mgrid[0:hh, 0:bb].astype(np.float32)
        # Zwei Steine übereinander, jeder mit gebrochener Kante und eine Spur heller oder dunkler als der andere
        linie = grund - y0 - hoch * fugen[i] + wellig(1, bb, hoch * 0.3, r, False)[0] * hoch * 0.008; lage = (y < linie).astype(np.int8); fuge = np.abs(y - linie) + (0 if fein > 0 else 99 * hoch)
        rand = np.minimum(d / breit, 0.35 + 0.65 * fuge / (breit * 0.36)); hoehe = np.minimum(rand, 1.0) * fase * 0.95
        # Hiebflächen: wenige große Felder, jedes etwas anders gekippt
        feld = hoch * 0.30; px, py = np.meshgrid(np.arange(-1, bb / feld + 1), np.arange(-1, hh / feld + 1)); px = (px + r.uniform(0.1, 0.9, px.shape)) * feld; py = (py + r.uniform(0.1, 0.9, py.shape)) * feld
        kipp = r.uniform(-1, 1, (px.size, 2)) * 0.055 * fein; ton = r.uniform(-1, 1, px.size) * 0.05 * fein
        q = ((x[..., None] + 0.35 * y[..., None] - px.ravel() - 0.35 * py.ravel()) ** 2 + (1.25 * (y[..., None] - py.ravel())) ** 2).argmin(-1)
        gx = np.gradient(hoehe, axis=1) + kipp[q, 0]; gy = np.gradient(hoehe, axis=0) + kipp[q, 1]; flach = stufe(rand, 0.92, 1.06)
        lagenton = r.uniform(-1, 1, 2) * 0.045 * fein
        laenge = np.sqrt(gx * gx + gy * gy + 1); hell = (-gx * licht[0] - gy * licht[1] + licht[2]) / laenge
        hoehenlage = np.clip((grund - y0 - y) / hoch, -0.3, 1.2)
        wert = (0.60 if fein > 0 else 0.72) + 0.22 * (hoehenlage - 0.45) + (hell - licht[2]) * 0.9 + ton[q] + lagenton[lage]
        g = treppe(wert, GESICHT, 0.55); k = treppe(0.50 + (hell - licht[2]) * 0.80 + ton[q], KANTE, 0.45); c = k * (1 - flach[..., None]) + g * flach[..., None]
        if fein > 0:
            f = (1 - stufe(fuge, hoch * 0.003, hoch * 0.009))[..., None] * 0.60; c = c * (1 - f) + oklab(rgb("#5c4560")).astype(np.float32) * f
        ziel = bild[y0:y1, x0:x1]; ziel[m] = c[m]
    return bild


TUCH = ["#172a63", "#22438f", "#2f5fbd", "#4a84e0", "#86b4f4"]  # das Blau des eigenen Volks


def band(text, hoch, r):
    """Kleine Wörter auf einem Stück Tuch: gewellt, mit hellem Saum und Schwalbenschwanz wie die Banner im Spiel. Farbe (oklab) und Maske."""
    nr, grund, _ = zeile(text, hoch, r, 0.6, 0.06); b0 = nr.shape[1]; dick = hoch * 1.72; seite = hoch * 1.05; rand = int(hoch * 0.5); b, h = int(b0 + 2 * seite + 2 * rand), int(dick + hoch * 0.9) + 2 * rand
    y, x = np.mgrid[0:h, 0:b].astype(np.float32); u = (x - rand) / (b - 2 * rand); welle = np.sin(u * 5.2 + 0.5) * hoch * 0.13 + np.sin(u * 11.0) * hoch * 0.035; my = h / 2 + welle; v = (y - my) / (dick / 2)
    steil = np.cos(u * 5.2 + 0.5) * 0.75 + np.cos(u * 11.0) * 0.4
    kerbe = hoch * 0.55 * np.clip(1 - np.abs(v), 0, 1); innen = np.minimum(x - rand - kerbe, b - rand - x - kerbe); m = (np.abs(v) < 1) & (innen > 0)
    d = abstand(m, int(hoch * 0.4)); falte = wellig(1, b, hoch * 0.5, r)[0][None, :] * 0.10 + wellig(h, b, hoch * 0.42, r) * 0.05
    c = treppe(0.52 + 0.20 * steil + falte - 0.16 * v, TUCH, 0.5); n = (stufe(d, hoch * 0.125, hoch * 0.145) * (1 - stufe(d, hoch * 0.215, hoch * 0.235)))[..., None]
    c = c * (1 - n) + treppe(0.66 + 0.25 * steil - 0.1 * v, ["#7f86ab", "#c4c6d6", "#f3ecdc", "#fffaf0"], 0.5) * n
    # Schrift liegt auf dem Tuch und geht mit der Welle mit
    tx, ty = int(rand + seite), h / 2 - hoch * 0.5; s = np.zeros((h, b), np.float32); k = nimm((nr > 0).astype(np.float32), x - tx, y - my + grund - hoch * 0.47); k[(x < tx) | (x > tx + b0 - 2)] = 0
    f = k > 0.5; sch = np.zeros_like(f); q = int(hoch * 0.07); sch[q:, :] |= f[:-q, :]; rahmen = abstand(~f, int(hoch * 0.12)) < hoch * 0.075; dunkel = oklab(rgb("#101c46")).astype(np.float32)
    c[rahmen | sch] = dunkel; c[f] = treppe(0.80 + 0.22 * steil - 0.15 * ((y - my) / hoch), GESICHT, 0.5)[f]
    return c, m


def setzen(name=None, hoch=300, fein=1.0, lage=0.12, seed=7):
    """Der ganze Schriftzug als RGBA, hoch = Höhe der Großbuchstaben im großen Wort, lage = so weit rechts sitzt das Band (0 bis 1).
    fein: 0 = ohne Fugen und Hiebe, für kleine Bilder."""
    r = np.random.default_rng(seed); davor, wort, danach = zeilen(name or name_des_spiels())
    nr, grund, fugen = zeile(wort, hoch, r, fein); mb = nr.shape[1]; tuecher = []
    for text, unten in ((davor, False), (danach, True)):
        if text:
            c, m = band(text, hoch * 0.50, r)
            if unten: m = m[:len(m) - m[::-1].any(1).argmax()]; c = c[:len(m)]  # ohne leeren Rand, sonst schwebt der ganze Schriftzug
            x = (mb - m.shape[1]) * (1 - lage if unten else lage); tiefster = np.flatnonzero(nr[:, max(int(x), 0):int(x) + m.shape[1]].any(1))[-1]  # auch ein g oder y über dem Band zählt
            tuecher.append((c, m, x, tiefster - grund + hoch * 0.12 - m.any(1).argmax() if unten else -hoch * 1.52 - m.shape[0] / 2))
    rand = int(hoch * 0.22); kasten = [(0, -grund, mb, nr.shape[0] - grund)] + [(x, y, x + m.shape[1], y + m.shape[0]) for _, m, x, y in tuecher]
    l, o = min(k[0] for k in kasten) - rand, min(k[1] for k in kasten) - rand; b, h = int(max(k[2] for k in kasten) + rand - l), int(max(k[3] for k in kasten) + rand * 1.3 - o)
    farbe = np.zeros((h, b, 3), np.float32); vorn = np.zeros((h, b), bool); tief = np.full((h, b), 9.0, np.float32); stoff = np.zeros((h, b), bool)
    x0, y0 = int(-l), int(-grund - o); stelle = np.s_[y0:y0 + nr.shape[0], x0:x0 + mb]; farbe[stelle] = gesicht_malen(nr, grund, fugen, hoch, r, fein); vorn[stelle] = nr > 0
    dicke = int(hoch * (0.105 if fein > 0 else 0.085))
    for t in range(1, dicke + 1):
        dx = int(round(t * 0.28)); s = np.zeros_like(vorn); s[t:, dx:] = vorn[:h - t, :b - dx]; tief[s & (tief > 8)] = t / dicke
    seite = (tief < 8) & ~vorn; strich = wellig(h, b, hoch * 0.05, r, False) * 0.10 + np.repeat(wellig(1, b, hoch * 0.035, r, False), h, 0) * 0.14
    farbe[seite] = treppe(0.80 - 0.85 * tief + strich, TIEFE, 0.5)[seite]; koerper = vorn | seite; aus = abstand(~koerper, int(hoch * 0.06) + 2); saum = (~koerper) & (aus < hoch * 0.048)
    for c, m, x, y in tuecher:  # das Tuch hängt hinter den Steinen
        x0, y0 = int(x - l), int(y - o); stelle = np.s_[y0:y0 + m.shape[0], x0:x0 + m.shape[1]]; f = m & ~(koerper | saum)[stelle]; farbe[stelle][f] = c[f]; stoff[stelle] |= m
    saum |= ~(koerper | stoff) & (abstand(~(koerper | stoff), int(hoch * 0.06) + 2) < hoch * 0.040) if tuecher else saum
    farbe[saum] = oklab(rgb(SAUM)); deck = koerper | saum | stoff
    rgb_ = np.clip(from_oklab(farbe), 0, 1); rgb_[~deck] = rgb(SAUM)
    return Image.fromarray((np.dstack([rgb_, deck]) * 255 + 0.5).astype(np.uint8), "RGBA")


if __name__ == "__main__":
    bild = setzen(sys.argv[1] if len(sys.argv) > 1 else None); ziel = sys.argv[2] if len(sys.argv) > 2 else "schriftzug.png"
    bild.resize((1280, round(bild.height * 1280 / bild.width)), Image.LANCZOS).save(ziel); print("* Schriftzug", bild.size, ziel)
