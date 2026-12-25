"""Pflanzen und Steinchen: neun kleine Modelle (assets/blocks/<name>.glb) und ihr gemeinsames Bild (assets/blocks/plants.png).
    python3 tools/malen/pflanzen.py [ordner/]
Gebaut aus wenigen gebogenen Flächen, die von der Mitte nach außen fallen, nie aus gekreuzten Bildern. Der Shader zeigt beide Seiten, dreht jede Pflanze zufällig um die Mitte ihrer Zelle
und beleuchtet sie wie den Boden darunter. Licht und Schatten sind darum gemalt, und zwar so, dass sie in jeder Drehung stimmen: unten dunkel, Spitzen hell.
Maße in Blöcken: Zelle 0 bis 1, Boden y = 0, alles im Umkreis 0,44 um (0,5 | 0,5) und unter 0,95. Farbe kommt nur aus dem Bild, das Gelände kennt keine Eckfarben.
"""
import json, os, struct, sys
import numpy as np
from PIL import Image
from malkasten import *

ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "blocks")
RAND = 12  # so weit malt jedes Feld über seine Kante hinaus, sonst mischen sich in der Ferne die Nachbarn ein
PX = 512
FELDER = {name: (72 * i, 0, 72, 256) for i, name in enumerate(("gras", "gras2", "duerr", "duerr2", "schilf", "kolben", "stiel"))}  # Halme: Fuß unten, Spitze oben
FELDER |= {name: (128 * i, 256, 128, 128) for i, name in enumerate(("mohn", "margerite", "hut", "stein"))}  # von oben gesehen, Mitte in der Mitte
FELDER |= {"farn": (0, 384, 128, 128), "glocke": (128, 384, 128, 128), "pilzstiel": (256, 384, 72, 128), "steinseite": (328, 384, 184, 128)}


def farbe(text): return oklab(rgb(text))


# --- Das Bild -----------------------------------------------------------------------------------------------------------

def treppe(t, *farben):
    """Farben (OKLab) von t = 0 bis 1, dazwischen weich."""
    t = np.clip(t, 0, 1) * (len(farben) - 1); i = np.minimum(t.astype(int), len(farben) - 2); f = step(t - i, 0, 1)[..., None]; farben = np.array(farben); return farben[i] * (1 - f) + farben[i + 1] * f


def feld(name):
    """(Ausschnitt, u, v): u quer -1..1, v von unten 0 bis oben 1, beide gehen im Rand weiter."""
    x, y, b, h = FELDER[name]; at = np.s_[y:y + h, x:x + b]; py, px = np.mgrid[0:h, 0:b] + 0.5; return at, (px - b / 2) / (b / 2 - RAND), 1 - (py - RAND) / (h - 2 * RAND)


def halmfarbe(a, name, unten, oben, rippe=0.030):
    """Halm: Fuß im Schatten, Spitze hell, links der Rippe Licht, rechts Schatten, beide Kanten getuscht."""
    at, u, v = feld(name); unten, oben = farbe(unten), farbe(oben); c = treppe(v, unten + [-0.075, 0.004, -0.012], unten, unten * 0.45 + oben * 0.55, oben)
    c = c + (step(u, -0.02, 0.10) * -0.030 + (1 - step(np.abs(u + 0.02), 0.05, 0.15)) * rippe - step(np.abs(u), 0.72, 0.95) * 0.040)[..., None] * [1, -0.03, 0.05]; a[at] = c


def scheibe(name):
    at, u, v = feld(name); v = v * 2 - 1; return at, u, v, np.hypot(u, v), np.arctan2(v, u)


def blatt():
    a = np.zeros((PX, PX, 3)); a[:] = farbe("#5b8a3e")
    halmfarbe(a, "gras", "#4f8a3a", "#a3cb62"); halmfarbe(a, "gras2", "#457f3c", "#8dbd58"); halmfarbe(a, "duerr", "#b08e4a", "#e6d08a"); halmfarbe(a, "duerr2", "#997740", "#d3b972"); halmfarbe(a, "schilf", "#6d8a45", "#b7bd74"); halmfarbe(a, "stiel", "#4d7a38", "#6f9b48", 0.02)
    at, u, v = feld("kolben"); c = treppe(v, *(farbe(t) for t in ("#5a3825", "#7a4f30", "#7a4f30", "#8d613c"))); c += ((1 - step(np.abs(u + 0.35), 0.10, 0.45)) * 0.050 - step(u, 0.30, 0.85) * 0.045)[..., None] * [1, 0, 0.1]; a[at] = c  # Rohrkolben: samtig, links ein breites Licht
    # Mohn: vier runde Blätter, jedes liegt über dem nächsten, dunkle Mitte mit Staubfäden
    at, u, v, r, w = scheibe("mohn"); rot, tief = farbe("#d2472f"), farbe("#8f2a28"); c = np.broadcast_to(rot, (*r.shape, 3)).copy()
    for n, i in enumerate((0, 2, 1, 3)):
        g = np.radians(90 * i); x, y = u - 0.50 * np.cos(g), v - 0.50 * np.sin(g); d = np.hypot(x, y) - 0.66 - 0.03 * np.sin(5 * np.arctan2(y, x) + i); q = np.clip(r, 0, 1.3)
        form = treppe(q, tief, rot + [-0.030, 0.004, -0.004], rot + [0.012, 0, 0.004], rot + [0.058, -0.010, 0.022]); form = form - (1 - step(-d, 0.0, 0.10))[..., None] * [0.055, 0.004, 0.016] - np.array([0.055, 0.0, 0.012]) * (n < 2); m = step(-d, -0.012, 0.012)[..., None]; c = c * (1 - m) + form * m
    k = lambda form, f, anteil=1.0: c * (1 - (form * anteil)[..., None]) + farbe(f) * (form * anteil)[..., None]
    c = k(1 - step(r + 0.05 * np.cos(4 * w), 0.30, 0.38), "#5a2428", 0.85); c = k(1 - step(r, 0.17, 0.21), "#3a2a2c"); c = k(1 - step(np.hypot(((w / (2 * np.pi) * 11) % 1 - 0.5) * 0.15, r - 0.26), 0.018, 0.034), "#c9a24e"); c = k(1 - step(np.hypot(u + 0.05, v - 0.05), 0.04, 0.09), "#6d6a58"); a[at] = c
    # Margerite: vierzehn schmale Blätter, ein paar liegen hinten, gewölbte gelbe Mitte
    at, u, v, r, w = scheibe("margerite"); c = np.broadcast_to(farbe("#7f9468"), (*r.shape, 3)).copy()
    for hinten in (True, False):
        for i in range(7 if hinten else 9):
            g = 2 * np.pi * (i + (0.5 if hinten else 0.1)) / (7 if hinten else 9) + 0.16 * np.sin(i * 2.4); laengs, quer = u * np.cos(g) + v * np.sin(g), -u * np.sin(g) + v * np.cos(g); lang = 1.10 + 0.07 * np.sin(i * 1.7); d = np.where(laengs < 0, 9, np.hypot(np.maximum(laengs - lang + 0.25, 0), quer) - 0.25 * np.clip(0.45 + laengs, 0, 1))
            form = treppe(laengs, farbe("#b9b4bd"), farbe("#dcd5cb"), farbe("#efe9da"), farbe("#f3eee2")) - (step(-quer, 0.02, 0.06) * 0.030 + (0.045 if hinten else 0))[..., None] * np.array([1, -0.06, 0.12]); form = form - (1 - step(-d, 0.0, 0.055))[..., None] * [0.075, -0.004, 0.016]; m = step(-d, -0.012, 0.012)[..., None]; c = c * (1 - m) + form * m
    k = lambda form, f, anteil=1.0: c * (1 - (form * anteil)[..., None]) + farbe(f) * (form * anteil)[..., None]
    c = k(1 - step(r, 0.33, 0.42), "#8a7b72", 0.7); c = k(1 - step(r, 0.29, 0.32), "#bd8528"); c = k(1 - step(np.hypot(u + 0.03, v - 0.04), 0.20, 0.25), "#e0b03c"); c = k(1 - step(np.hypot(u + 0.07, v - 0.08), 0.07, 0.14), "#f0cb62"); a[at] = c
    # Steinpilz: Hut oben hell, zum Rand dunkel, die Kante selbst ein heller Streifen
    at, u, v, r, w = scheibe("hut"); c = treppe(r + 0.03 * np.sin(3 * w + 0.6), farbe("#b57f52"), farbe("#a06a43"), farbe("#96603a"), farbe("#714326")); c += (1 - step(np.hypot(u + 0.20, v - 0.24) + 0.05 * np.sin(3 * w), 0.16, 0.30))[..., None] * [0.045, -0.004, 0.006]; a[at] = c
    at, u, v = feld("pilzstiel"); c = treppe(v, farbe("#a58d66"), farbe("#d9c7a2"), farbe("#e2d2b0"), farbe("#bfa983")); c += (step(-u, 0.1, 0.7) * 0.018 - step(u, 0.15, 0.8) * 0.045)[..., None] * [1, 0, 0.1]; a[at] = c
    # Farnblatt: v = 0 liegt an der Rippe. Jede Fläche ist selbst wieder ein kleiner Wedel mit Mittelrippe, von beiden Kanten her eingeschnitten
    at, u, v = feld("farn"); s = (u - 0.35 * v) / np.maximum(0.75 * (1 - v), 0.06); breit = np.minimum(np.abs(s), 1.2); q = np.abs((v * 6.5 - 0.42 * breit) % 1 - 0.5) * 2; c = treppe(v, farbe("#34683f"), farbe("#3f7848"), farbe("#5a914f"), farbe("#7fae5c")) + (step(s, -0.05, 0.05) * -0.022)[..., None] * [1, -0.03, 0.05]
    m = step(q, 0.94 - 0.62 * breit, 1.10 - 0.62 * breit)[..., None] * 0.85; c = c * (1 - m) + farbe("#29573a") * m; c += ((1 - step(breit, 0.04, 0.14)) * 0.035)[..., None] * [1, 0, 0.1]; a[at] = c
    # Glockenblume, von der Spitze (v = 1) zum Saum (v = 0): zwei Zipfel nebeneinander, dazwischen eine Falte und unten der Blick nach innen
    at, u, v = feld("glocke"); q = np.abs((u % 1) - 0.5) * 2; c = treppe(v, farbe("#7f95e4"), farbe("#6480d8"), farbe("#5a74cf"), farbe("#4c62b8"), farbe("#4c62b8")); c += ((1 - step(np.abs(q - 0.10), 0.05, 0.32)) * 0.040 - step(q, 0.55, 0.98) * 0.050)[..., None] * [1, -0.02, 0.05]
    saum = v - 0.02 - 0.34 * q ** 1.6; m = (1 - step(saum, 0.05, 0.10))[..., None]; c = c * (1 - m) + farbe("#93a6ea") * m; m = (1 - step(saum, -0.03, 0.02))[..., None]; c = c * (1 - m) + farbe("#3c4a94") * m
    m = step(v + 0.10 * np.cos(2 * np.pi * u), 0.86, 0.92)[..., None]; c = c * (1 - m) + farbe("#5b8a3e") * m; a[at] = c
    # Steinchen: Deckel hell mit einer Bruchkante, Seite nach unten kühler und dunkler
    at, u, v, r, w = scheibe("stein"); c = treppe(np.clip(0.5 - 0.5 * v + 0.25 * u, 0, 1), farbe("#a8a199"), farbe("#9a948d"), farbe("#8e8983")); c += ((1 - step(np.abs(u * 0.5 - v + 0.16 + 0.05 * np.sin(5 * u)), 0.0, 0.05)) * -0.035 + step(-(u * 0.5 - v + 0.16), 0, 0.02) * 0.016)[..., None] * [1, 0, 0.1]; a[at] = c
    at, u, v = feld("steinseite"); c = treppe(v, farbe("#6b686b"), farbe("#7f7b7b"), farbe("#908b85")); c += (step(v, 0.80, 0.98) * 0.030)[..., None] * [1, 0, 0.05]; a[at] = c
    return Image.fromarray((np.clip(from_oklab(a), 0, 1) * 255 + 0.5).astype(np.uint8))


# --- Die Formen --------------------------------------------------------------------------------------------------------

class Pflanze:
    def __init__(self): self.punkte = []; self.uv = []

    def dreieck(self, name, *ecken):
        """ecken: je (Punkt, u -1..1, v 0..1 im Feld)."""
        x, y, b, h = FELDER[name]
        for p, u, v in ecken: self.punkte.append(p); self.uv.append(((x + b / 2 + np.clip(u, -1, 1) * (b / 2 - RAND)) / PX, (y + h - RAND - np.clip(v, 0, 1) * (h - 2 * RAND)) / PX))

    def halm(self, name, fuss, richtung, hoch, weit, breit, stufen=(0, 0.42, 0.76), dreh=0.0, spitz_unten=False, knick=2.0, v=(0.0, 1.0)):
        """Gebogener Halm: steigt steil auf und fällt nach außen. stufen: Höhen mit zwei Ecken, darüber die Spitze."""
        w = np.radians(richtung); aus = np.array([np.cos(w), 0, np.sin(w)]); quer = np.array([-np.sin(w + dreh), 0, np.cos(w + dreh)]); fuss = np.array([0.5 + fuss[0], 0, 0.5 + fuss[1]])
        ort = lambda t: fuss + aus * weit * t ** knick + np.array([0, hoch * (t - 0.10 * t ** 3) / 0.90, 0]); dick = lambda t: breit / 2 * (0.62 + 1.1 * t if t < 0.35 else 1.0 - 0.62 * ((t - 0.35) / 0.65) ** 1.5); hoehe = lambda t: v[0] + (v[1] - v[0]) * t
        paare = [((ort(t) - quer * dick(t), -1, hoehe(t)), (ort(t) + quer * dick(t), 1, hoehe(t))) for t in stufen]; spitze = (ort(1.0), 0, hoehe(1.0))
        if spitz_unten: self.dreieck(name, (ort(0), 0, hoehe(0)), *paare[0])
        for (a, b), (c, d) in zip(paare, paare[1:]): self.dreieck(name, a, b, d); self.dreieck(name, a, d, c)
        self.dreieck(name, *paare[-1], spitze); return ort

    def stiel(self, name, unten, oben, breit, v=(0, 1)):
        """Schmaler gerader Stiel, zwei Dreiecke."""
        unten, oben = np.asarray(unten, float), np.asarray(oben, float); quer = np.array([0.6, 0, 0.8]) * breit / 2; e = [(unten - quer, -1, v[0]), (unten + quer, 1, v[0]), (oben + quer, 1, v[1]), (oben - quer, -1, v[1])]; self.dreieck(name, *e[:3]); self.dreieck(name, e[0], e[2], e[3])

    def bluete(self, name, mitte, r, richtung, neigung, tief, ecken=8, dreh=0.0, wellig=0.0):
        """Blüte aus Dreiecken um die Mitte. neigung kippt sie nach richtung, tief > 0: Schale, tief < 0: gewölbt."""
        w, k = np.radians(richtung), np.radians(neigung); aus = np.array([np.cos(w), 0, np.sin(w)]); hoch = np.array([0, np.cos(k), 0]) + aus * np.sin(k); a = np.cross([-np.sin(w), 0, np.cos(w)], hoch); b = np.cross(hoch, a); vorn, quer = a * np.cos(dreh) + b * np.sin(dreh), b * np.cos(dreh) - a * np.sin(dreh); mitte = np.asarray(mitte, float); rand = []
        for i in range(ecken): g = 2 * np.pi * i / ecken; q = r * (1 + wellig * (-1) ** i); rand.append((mitte + (vorn * np.cos(g) + quer * np.sin(g)) * q + hoch * r * (tief + wellig * (-1) ** i), np.cos(g) * q / r / (1 + wellig), 0.5 + 0.5 * np.sin(g) * q / r / (1 + wellig)))
        for i in range(ecken): self.dreieck(name, (mitte, 0, 0.5), rand[i], rand[(i + 1) % ecken])

    def glocke(self, oben, r, lang, richtung, neigung):
        """Hängende Blüte: oben und unten drei Ecken, gegeneinander verdreht. Unten stehen drei Zipfel nach außen, oben schließt der Kelch."""
        w, k = np.radians(richtung), np.radians(neigung); aus = np.array([np.cos(w), 0, np.sin(w)]); ab = np.array([0, -np.cos(k), 0]) + aus * np.sin(k); quer = np.array([-np.sin(w), 0, np.cos(w)]); vorn = np.cross(quer, ab); oben = np.asarray(oben, float)
        ring = lambda tief, radius, dreh: [oben + ab * lang * tief + (vorn * np.cos(g) + quer * np.sin(g)) * radius for g in np.arange(3) * 2 * np.pi / 3 + dreh]; hals, saum = ring(0.06, r * 0.62, 0), ring(1.0, r * 1.12, np.pi / 3); self.dreieck("glocke", *((p, u, 1) for p, u in zip(hals, (-0.2, 0, 0.2))))
        for i in range(3): j = (i + 1) % 3; self.dreieck("glocke", (hals[i], 0, 0.9), (hals[j], 1, 0.9), (saum[i], 0.5, 0)); self.dreieck("glocke", (hals[j], 0, 0.9), (saum[i], -0.5, 0), (saum[j], 0.5, 0))

    def pilz(self, x, z, hoch, r, kopf, ecken, schief=(0, 0), dick=None, rund=False):
        """Steinpilz: bauchiger Stiel, gewölbter Hut. kopf: Höhe des Huts."""
        fuss = np.array([0.5 + x, 0, 0.5 + z]); oben = fuss + [schief[0], hoch, schief[1]]; ring = lambda radius, y, n, dreh=0.3: [fuss + [schief[0] * y / hoch + np.cos(g) * radius, y, schief[1] * y / hoch + np.sin(g) * radius] for g in np.arange(n) * 2 * np.pi / n + dreh]
        if rund:
            lagen = [(ring(r * 0.62, hoch - kopf * 0.16, ecken), 0.60), (ring(r, hoch - kopf, ecken), 1.0)]
        else: lagen = [(ring(r, hoch - kopf, ecken), 1.0)]
        auf = lambda q, i: (np.cos(2 * np.pi * i / ecken) * q, 0.5 + 0.5 * np.sin(2 * np.pi * i / ecken) * q); innen, q0 = lagen[0]
        for i in range(ecken): j = (i + 1) % ecken; self.dreieck("hut", (oben, 0, 0.5), (innen[i], *auf(q0, i)), (innen[j], *auf(q0, i + 1)))
        for (a, qa), (b, qb) in zip(lagen, lagen[1:]):
            for i in range(ecken): j = (i + 1) % ecken; self.dreieck("hut", (a[i], *auf(qa, i)), (b[i], *auf(qb, i)), (b[j], *auf(qb, i + 1))); self.dreieck("hut", (a[i], *auf(qa, i)), (b[j], *auf(qb, i + 1)), (a[j], *auf(qa, i + 1)))
        unten = ring(dick, 0, 3)
        if rund:
            mitte = ring(dick * 0.70, hoch - kopf * 0.7, 3)
            for i in range(3): j = (i + 1) % 3; self.dreieck("pilzstiel", (unten[i], -1, 0), (unten[j], 1, 0), (mitte[j], 1, 1)); self.dreieck("pilzstiel", (unten[i], -1, 0), (mitte[j], 1, 1), (mitte[i], -1, 1))
        else:
            for i in range(3): self.dreieck("pilzstiel", (unten[i], -1, 0), (unten[(i + 1) % 3], 1, 0), (oben, 0, 1))

    def stein(self, x, z, r, hoch, ecken, dreh, platt=0.8, seed=1):
        zufall = rng(seed); g = np.arange(ecken) * 2 * np.pi / ecken + dreh + zufall.uniform(-0.15, 0.15, ecken); q = r * zufall.uniform(0.88, 1.10, ecken); mitte = np.array([0.5 + x, 0, 0.5 + z]); aussen = [mitte + [np.cos(a) * b, 0, np.sin(a) * b * platt] for a, b in zip(g, q)]; oben = [mitte + [np.cos(a) * b * 0.66, hoch * (1 + 0.16 * np.cos(a - 1.0)), np.sin(a) * b * 0.66 * platt] for a, b in zip(g, q)]
        for i in range(ecken): j = (i + 1) % ecken; u = (2 * i / ecken - 1, 2 * (i + 1) / ecken - 1); self.dreieck("steinseite", (aussen[i], u[0], 0), (aussen[j], u[1], 0), (oben[j], u[1], 1)); self.dreieck("steinseite", (aussen[i], u[0], 0), (oben[j], u[1], 1), (oben[i], u[0], 1))
        flach = lambda i: (oben[i], np.cos(g[i]) * 0.9, 0.5 + 0.45 * np.sin(g[i]))
        for i in range(1, ecken - 1): self.dreieck("stein", flach(0), flach(i), flach(i + 1))

    def schreiben(self, pfad, bild="plants.png"):
        P, T = np.array(self.punkte, "<f4"), np.array(self.uv, "<f4"); alles, welche = np.unique(np.round(np.concatenate([P, T], 1), 5), axis=0, return_inverse=True); P, T = alles[:, :3].astype("<f4"), alles[:, 3:].astype("<f4"); N_ = np.tile(np.array([0, 1, 0], "<f4"), (len(P), 1)); teile = [P.tobytes(), N_.tobytes(), T.tobytes(), welche.ravel().astype("<u2").tobytes()]; teile[3] += b"\0" * (-len(teile[3]) % 4)
        orte = np.cumsum([0] + [len(t) for t in teile]); sicht = [dict(buffer=0, byteOffset=int(o), byteLength=len(t), target=34962 if i < 3 else 34963) for i, (o, t) in enumerate(zip(orte, teile))]
        j = dict(asset=dict(version="2.0", generator="tools/malen/pflanzen.py"), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(name="plant", mesh=0)], meshes=[dict(name="plant", primitives=[dict(attributes=dict(POSITION=0, NORMAL=1, TEXCOORD_0=2), indices=3, material=0)])],
                 materials=[dict(name="plants", doubleSided=True, pbrMetallicRoughness=dict(baseColorTexture=dict(index=0), metallicFactor=0, roughnessFactor=1))], textures=[dict(source=0, sampler=0)], images=[dict(uri=bild)], samplers=[dict(magFilter=9729, minFilter=9987, wrapS=33071, wrapT=33071)],
                 accessors=[dict(bufferView=0, componentType=5126, count=len(P), type="VEC3", min=P.min(0).tolist(), max=P.max(0).tolist()), dict(bufferView=1, componentType=5126, count=len(P), type="VEC3"), dict(bufferView=2, componentType=5126, count=len(P), type="VEC2"), dict(bufferView=3, componentType=5123, count=len(welche.ravel()), type="SCALAR")], bufferViews=sicht, buffers=[dict(byteLength=int(orte[-1]))])
        text = json.dumps(j, separators=(",", ":")).encode(); text += b" " * (-len(text) % 4); daten = b"".join(teile)
        with open(pfad, "wb") as f: f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(daten)) + struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(daten), 0x004E4942) + daten)


def tall_grass(p):
    r = rng(3)
    for i, (hoch, weit) in enumerate(((0.62, 0.20), (0.47, 0.32), (0.56, 0.27), (0.36, 0.33), (0.65, 0.13), (0.43, 0.34), (0.52, 0.29))):
        g = i * 360 * 3 / 7 + r.uniform(-14, 14); q = r.uniform(0.02, 0.075); p.halm("gras2" if i % 3 == 2 else "gras", (np.cos(np.radians(g)) * q, np.sin(np.radians(g)) * q), g, hoch, weit, r.uniform(0.066, 0.088), (0.38, 0.74), (-0.8, 0.5, 0.9, -0.4, 0.3, 0.8, -0.6)[i], True)


def dry_grass(p):
    r = rng(8)
    for i, (hoch, weit) in enumerate(((0.58, 0.12), (0.40, 0.30), (0.50, 0.22), (0.33, 0.33), (0.60, 0.07), (0.44, 0.27), (0.30, 0.34), (0.54, 0.17), (0.37, 0.29))):
        g = i * 360 * 4 / 9 + r.uniform(-18, 18); q = r.uniform(0.01, 0.07); p.halm("duerr2" if i % 3 == 1 else "duerr", (np.cos(np.radians(g)) * q, np.sin(np.radians(g)) * q), g, hoch, weit, r.uniform(0.042, 0.054), (0, 0.55), r.uniform(-0.9, 0.9), knick=r.uniform(1.5, 3.2))


def flower_red(p):
    for (x, z), hoch, r, richtung, neigung, dreh in (((0.09, 0.05), 0.52, 0.130, 20, 26, 0.3), ((-0.12, 0.08), 0.41, 0.115, 150, 34, 0.8), ((0.00, -0.15), 0.33, 0.100, 265, 40, 0.1)):
        kopf = np.array([0.5 + x * 1.5, hoch, 0.5 + z * 1.5]); p.stiel("stiel", (0.5 + x * 0.35, 0, 0.5 + z * 0.35), kopf, 0.018); p.bluete("mohn", kopf, r, richtung, neigung, 0.46, 8, dreh, 0.07)
    p.halm("gras2", (0.03, -0.02), 320, 0.30, 0.26, 0.062, (0.38, 0.74), 0.2, True); p.halm("gras", (-0.04, 0.0), 95, 0.24, 0.28, 0.058, (0.38, 0.74), -0.3, True)


def flower_white(p):
    for (x, z), hoch, r, richtung, neigung, dreh in (((0.10, -0.04), 0.46, 0.115, 340, 34, 0.1), ((-0.10, 0.09), 0.37, 0.105, 135, 40, 0.5), ((-0.05, -0.14), 0.29, 0.095, 250, 42, 0.3)):
        kopf = np.array([0.5 + x * 1.5, hoch, 0.5 + z * 1.5]); p.stiel("stiel", (0.5 + x * 0.3, 0, 0.5 + z * 0.3), kopf, 0.017); p.bluete("margerite", kopf, r, richtung, neigung, 0.06, 8, dreh, 0.03)
    p.halm("gras", (0.02, 0.03), 50, 0.24, 0.27, 0.070, (0.38, 0.74), 0.2, True); p.halm("gras2", (-0.03, 0.0), 190, 0.20, 0.29, 0.066, (0.38, 0.74), -0.3, True)


def flower_blue(p):
    for g, hoch, weit, glocken in ((25, 0.66, 0.20, ((1.0, 25, 14), (0.70, -75, 34))), (205, 0.53, 0.22, ((1.0, 205, 14), (0.66, 115, 34)))):
        ort = p.halm("stiel", (np.cos(np.radians(g)) * 0.02, np.sin(np.radians(g)) * 0.02), g, hoch, weit, 0.020, (0, 0.62), knick=2.6)
        for t, richtung, neigung in glocken: p.glocke(ort(t), 0.066, 0.150, richtung, neigung)
    for g, hoch, weit in ((110, 0.24, 0.30), (290, 0.28, 0.27)): p.halm("gras2", (0, 0), g, hoch, weit, 0.070, (0, 0.5), 0.2)


def fern(p):
    r = rng(5)
    for i in range(5):
        w = np.radians(i * 72 + r.uniform(-9, 9)); hoch, weit = r.uniform(0.40, 0.50), r.uniform(0.33, 0.38); aus, quer = np.array([np.cos(w), 0, np.sin(w)]), np.array([-np.sin(w), 0, np.cos(w)]); ort = lambda t: np.array([0.5, 0, 0.5]) + aus * (0.02 + weit * t ** 1.25) + np.array([0, hoch * (1 - (1 - t / 0.72) ** 2), 0]); stufen = (0.10, 0.36, 0.60, 0.80, 1.0)
        for k, (a, b) in enumerate(zip(stufen, stufen[1:])):
            for seite in (-1, 1): vorn = ort(b) + (ort(b) - ort(a)) * (0.75, 0.80, 0.70, 0.35)[k] + quer * seite * (0.092, 0.122, 0.100, 0.045)[k] - [0, (0.045, 0.070, 0.055, 0.020)[k], 0]; p.dreieck("farn", (ort(a), -0.75 * seite, 0), (ort(b), 0.75 * seite, 0), (vorn, 0.35 * seite, 1))


def mushrooms(p):
    p.pilz(0.05, -0.04, 0.30, 0.150, 0.115, 6, (0.035, 0.015), 0.062, True); p.pilz(-0.17, 0.10, 0.19, 0.105, 0.075, 5, (-0.015, 0.01), 0.056); p.pilz(0.12, 0.21, 0.13, 0.080, 0.055, 5, (0.01, 0.01), 0.046)


def reeds(p):
    for i, (g, hoch, weit, q) in enumerate(((20, 0.90, 0.20, 0.05), (112, 0.78, 0.29, 0.07), (200, 0.86, 0.16, 0.06), (296, 0.70, 0.32, 0.06))): p.halm("schilf", (np.cos(np.radians(g)) * q, np.sin(np.radians(g)) * q), g, hoch, weit, 0.066, (0, 0.40, 0.76), (0.4, -0.5, 0.2, -0.3)[i], knick=2.8)
    for x, z, hoch, lehn in ((0.06, -0.05, 0.94, 0.05), (-0.08, 0.07, 0.80, -0.06)):
        fuss, spitze = np.array([0.5 + x, 0, 0.5 + z]), np.array([0.5 + x + lehn, hoch, 0.5 + z + lehn * 0.6]); achse = lambda t: fuss + (spitze - fuss) * t; p.stiel("schilf", fuss, spitze, 0.020, (0.1, 0.9)); ring = lambda t, r: [achse(t) + [np.cos(a) * r, 0, np.sin(a) * r] for a in np.arange(4) * np.pi / 2 + 0.4]; a, b = ring(0.72, 0.032), ring(0.90, 0.030)
        for i in range(4): j = (i + 1) % 4; u = ((-1, -0.5), (-0.5, 0.2), (0.2, 0.7), (0.7, 1))[i]; p.dreieck("kolben", (achse(0.69), 0, 0), (a[i], u[0], 0.15), (a[j], u[1], 0.15)); p.dreieck("kolben", (a[i], u[0], 0.15), (a[j], u[1], 0.15), (b[j], u[1], 0.88)); p.dreieck("kolben", (a[i], u[0], 0.15), (b[j], u[1], 0.88), (b[i], u[0], 0.88)); p.dreieck("kolben", (b[i], u[0], 0.88), (b[j], u[1], 0.88), (achse(0.93), 0, 1))


def pebbles(p):
    p.stein(0.06, -0.05, 0.200, 0.135, 6, 0.3, 0.78, 4); p.stein(-0.20, 0.13, 0.125, 0.085, 5, 1.1, 0.85, 9); p.stein(0.16, 0.22, 0.085, 0.050, 4, 0.5, 0.9, 12)


PFLANZEN = {"tall_grass": (tall_grass, 28), "flower_red": (flower_red, 40), "flower_blue": (flower_blue, 40), "flower_white": (flower_white, 40), "fern": (fern, 40), "mushrooms": (mushrooms, 40), "dry_grass": (dry_grass, 28), "reeds": (reeds, 60), "pebbles": (pebbles, 40)}  # höchstens so viele Dreiecke

if __name__ == "__main__":
    ziel = sys.argv[1] if len(sys.argv) > 1 else ZIEL; blatt().save(os.path.join(ziel, "plants.png"), optimize=True)
    for name, (bauen, most) in PFLANZEN.items():
        p = Pflanze(); bauen(p); q = np.array(p.punkte); weit = np.hypot(q[:, 0] - 0.5, q[:, 2] - 0.5).max(); zahl = len(q) // 3; print(f"{name:12} {zahl:3} Dreiecke, Umkreis {weit:.3f}, Höhe {q[:, 1].min():.3f} bis {q[:, 1].max():.3f}")
        assert zahl <= most and weit <= 0.44 and q[:, 1].min() >= 0 and q[:, 1].max() <= 0.95, f"{name} passt nicht in seine Zelle"
        p.schreiben(os.path.join(ziel, name + ".glb"))
