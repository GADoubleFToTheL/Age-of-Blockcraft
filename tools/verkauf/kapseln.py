#!/usr/bin/env python3
"""Alle Bilder mit Schriftzug, die der Laden verlangt. kapseln.py [name]

Der ganze Weg (rund eine Viertelstunde, nur nötig, wenn sich Figuren, Häuser oder Licht ändern):
  python3 tools/verkauf/held.py                                                                  der Held mit entschlossenem Gesicht
  PATCH=$AOB_ARBEIT/verkauf/patch tools/schauen.sh titelbild tools/verkauf/titelbild.gd 900      die Ebenen, Bild für Bild aus dem Spiel
  python3 tools/verkauf/kapseln.py                                                               alle Größen (rund zwei Minuten)
Der Name kommt aus project.godot. Ein anderer Name als Angabe ist zum Ausprobieren da und landet in verkauf/proben/. NUR=kopf,klein rechnet nur diese.
Ergebnis: $AOB_ARBEIT/verkauf/kapseln/, zum Beurteilen dazu drei Tafeln in verkauf/tafeln/: tafel.png (alle Bilder), blinzeln.png (so klein, wie der
Laden sie zeigt) und bibliothek_ansicht.png (Schriftzug über dem breiten Kopf). Nichts davon gehört ins Git."""
import os, shutil, sys, time
import numpy as np
from PIL import Image, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from schriftzug import WURZEL, name_des_spiels, rgb, setzen, stufe, zeilen  # noqa: E402

ARBEIT = os.path.join(os.environ.get("AOB_ARBEIT") or os.path.join(os.environ.get("TMPDIR") or "/tmp", "aob"), "verkauf")
EBENEN = os.path.join(ARBEIT, "ebenen")
BELICHTET = 0.6  # so viel dunkler nimmt das Drehbuch auf

# Je Bild: Datei, Größe, Szene, Ausschnitt [links, oben, Breite] in Anteilen der Szene, Schriftzug [Breite, links, unten] in Anteilen des Bilds.
# schub: eigener Ausschnitt einer Ebene, so rückt jede Gruppe für sich dorthin, wo das Bild sie braucht.
# links: bis hierhin von links ist nur ruhiger, dunkler Himmel (für das kleine Bild, das fast nur aus Schrift besteht).
# band_unten: gilt statt dessen, wenn nach dem großen Wort noch etwas kommt: Dann steht das große Wort oben und träfe sonst die Augen.
# glut: [Ort der Abendsonne, Größe, Stärke], sie wird im Himmel nachgemalt. gesicht: Mitte des Kopfs im Bild, dort liegt das hellste Licht. boden: ab dieser Höhe wird es nach unten hin ruhig und dunkel, links so stark, rechts so stark.
BILDER = {
    "kopf": {"groesse": (920, 430), "szene": "quer", "ausschnitt": (0.0, 0.0, 1.0), "glut": (0.32, 0.52, 0.55, 0.30), "schrift": (0.60, 0.012, 0.985), "gesicht": (0.715, 0.36), "boden": (0.55, 0.85, 0.45), "funken": (0.17, 0.30, 0.46, 0.02, 30), "band_unten": {"schrift": (0.55, 0.015, 0.99)}},
    "klein": {"groesse": (462, 174), "szene": "quer", "ausschnitt": (0.366, 0.240, 0.448), "ebenen": ("himmel", "ferne", "land", "held"), "schub": {"himmel": (0.02, 0.14, 0.60), "land": (0.02, 0.14, 0.60)}, "glut": (0.52, 0.40, 0.60, 0.5), "schrift": (0.95, 0.022, 0.995), "gesicht": (0.79, 0.26), "boden": (0.40, 0.0, 0.9), "links": 0.60,
        "band_unten": {"ausschnitt": (0.147, 0.14, 0.646), "schrift": (0.765, -0.005, 1.0), "gesicht": (0.875, 0.42), "boden": (0.9, 0.0, 0.0), "links": 0.745}},
    "haupt": {"groesse": (1232, 706), "szene": "quer", "ausschnitt": (0.0, 0.0, 1.0), "glut": (0.32, 0.43, 0.50, 0.30), "schrift": (0.63, 0.010, 0.98), "gesicht": (0.715, 0.30), "boden": (0.50, 0.85, 0.65), "funken": (0.17, 0.22, 0.46, 0.02, 30), "band_unten": {"schrift": (0.56, 0.015, 0.985)}},
    "hoch": {"groesse": (748, 896), "szene": "hoch", "ausschnitt": (0.0, 0.0, 1.0), "glut": (0.74, 0.27, 0.30, 0.35), "schrift": (0.94, 0.03, 0.975), "gesicht": (0.49, 0.38), "boden": (0.52, 0.85, 0.85), "funken": (0.10, 0.34, 0.30, 0.02, 22)},
    "hintergrund": {"groesse": (1438, 810), "szene": "tal", "ausschnitt": (0.0, 0.0, 1.0), "ebenen": ("himmel", "ferne", "land"), "glut": (0.34, 0.40, 0.50, 0.30), "boden": (0.52, 0.85, 0.85), "ruhig": 0.5},
    "bibliothek": {"groesse": (600, 900), "szene": "hoch", "ausschnitt": (0.10, 0.0, 0.797), "schub": {"held": (0.086, 0.0, 0.797), "volk": (0.14, 0.0, 0.797), "rote": (0.055, 0.0, 0.797)}, "glut": (0.80, 0.27, 0.28, 0.35), "schrift": (0.96, 0.02, 0.965), "gesicht": (0.49, 0.38), "boden": (0.52, 0.85, 0.85), "funken": (0.06, 0.34, 0.26, 0.02, 20)},
    "bibliothek_kopf": {"groesse": (920, 430), "wie": "kopf"},
    "bibliothek_breit": {"groesse": (3840, 1240), "szene": "breit", "ausschnitt": (0.0, 0.02, 1.0), "glut": (0.31, 0.50, 0.60, 0.30), "gesicht": (0.555, 0.42), "boden": (0.56, 0.85, 0.6), "funken": (0.10, 0.34, 0.32, 0.02, 34)},
}


# --- Rechnen in Lichtmengen -------------------------------------------------------------------------------------------
def linear(a): return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4).astype(np.float32)
def anzeige(a): return np.where(a <= 0.0031308, a * 12.92, 1.055 * np.clip(a, 0, None) ** (1 / 2.4) - 0.055)
def licht(farbe): return linear(np.array(rgb(farbe), np.float32))


def weich(a, radius):
    """Weichzeichnen ohne Umlauf: dreimal ein Kastenmittel, das sieht aus wie eine Glockenkurve."""
    n = int(round(radius))
    if n < 1: return a
    for achse in (0, 1):
        for _ in range(3):
            rand = [(0, 0)] * a.ndim; rand[achse] = (n + 1, n); s = np.cumsum(np.pad(a, rand, mode="edge"), axis=achse, dtype=np.float64); lang = s.shape[achse]
            a = ((np.take(s, range(2 * n + 1, lang), achse) - np.take(s, range(0, lang - 2 * n - 1), achse)) / (2 * n + 1)).astype(np.float32)
    return a


def film(x):
    """Weiche Schulter: helle Stellen laufen aus, statt abzubrechen, und behalten dabei ihre Farbe."""
    def kurve(w): return w * (2.2 * w + 0.10) / (w * (2.0 * w + 0.62) + 0.16)
    spitze = np.maximum(x.max(-1, keepdims=True), 1e-4); return np.clip(0.65 * x * kurve(spitze) / spitze + 0.35 * kurve(x), 0, 1)


def ebene(szene, name, ausschnitt, groesse):
    """Eine Ebene im Ausschnitt und in Zielgröße, als Lichtmenge mit vorgerechneter Deckung."""
    datei = os.path.join(EBENEN, f"{szene}_{name}.png")
    if not os.path.exists(datei): sys.exit(f"Ebene fehlt: {datei}\nErst: tools/schauen.sh titelbild tools/verkauf/titelbild.gd 900")
    bild = Image.open(datei).convert("RGBA"); b, h = groesse; x, y, breit = (v * bild.width for v in ausschnitt); y = ausschnitt[1] * bild.height
    a = np.asarray(bild, np.float32) / 255; a = np.dstack([linear(a[..., :3]) / BELICHTET, a[..., 3]])
    return np.maximum(np.dstack([np.asarray(Image.fromarray(a[..., k]).resize((b, h), Image.LANCZOS, (x, y, x + breit, min(y + breit * h / b, bild.height)))) for k in range(4)]), 0)


def rand_zum(deckung, richtung, breit):
    """1 an den Rändern, die zum Licht zeigen: dort, wo ein Stück weiter nichts mehr steht."""
    h, b = deckung.shape; y, x = np.mgrid[0:h, 0:b]; aus = 0
    for t in (0.35, 0.7, 1.0): aus = aus + deckung * (1 - deckung[np.clip(y + int(round(richtung[1] * breit * t)), 0, h - 1), np.clip(x + int(round(richtung[0] * breit * t)), 0, b - 1)])
    return (aus / 3)[..., None]


def funken(h, b, r, feld, zahl, gross):
    """Glut aus den Fackeln: kleine Tropfen, die nach rechts oben treiben, nahe groß und weich, ferne klein und scharf."""
    aus = np.zeros((h, b, 3), np.float32)
    for _ in range(zahl):
        t = r.uniform(0, 1) ** 1.3; px = (feld[0] + (feld[2] - feld[0]) * t + r.normal(0, 0.045)) * b; py = (feld[1] + (feld[3] - feld[1]) * t + r.normal(0, 0.10)) * h; g = gross * r.choice([0.55, 0.8, 1.0, 1.7], p=[0.4, 0.3, 0.2, 0.1]); w = r.uniform(-1.1, -0.3)
        n = int(g * 7) + 2; x0, y0 = int(px), int(py)
        if not (n < x0 < b - n and n < y0 < h - n): continue
        y, x = np.mgrid[-n:n + 1, -n:n + 1].astype(np.float32); u, v = x * np.cos(w) + y * np.sin(w), -x * np.sin(w) + y * np.cos(w); q = (u / (g * 1.9)) ** 2 + (v / g) ** 2
        aus[y0 - n:y0 + n + 1, x0 - n:x0 + n + 1] += (np.exp(-q * 1.6)[..., None] * licht("#ffc46a") * 2.2 + np.exp(-q * 0.22)[..., None] * licht("#ff6a20") * 0.22) * r.uniform(0.4, 1.0)
    return aus


# --- Ein Bild ---------------------------------------------------------------------------------------------------------
def malen(was, mass):
    """Setzt die Ebenen zusammen und malt Licht, Dunst und Farbe darüber. mass = so viel größer als verlangt wird gerechnet."""
    b, h = (int(v * mass) for v in was["groesse"]); y, x = np.mgrid[0:h, 0:b].astype(np.float32); u, v = x / b, y / h; e = {n: ebene(was["szene"], n, was.get("schub", {}).get(n.replace("ferne", "land"), was["ausschnitt"]), (b, h)) for n in was.get("ebenen", ("himmel", "ferne", "land", "volk", "rote", "held"))}
    s = h * 0.01  # alle Maße in Hundertsteln der Bildhöhe
    if "links" in was:  # links dunkler, ruhiger Himmel für die Schrift, der Held nur als Kopf am Rand
        e["held"] *= stufe(u, was["links"] - 0.05, was["links"])[..., None]; dunkel = (1 - stufe(u, 0.30, 0.66))[..., None] * 0.86
        e["himmel"][..., :3] = e["himmel"][..., :3] * (1 - dunkel) + dunkel * licht("#2c1c58") * 0.55; e["land"] *= stufe(u, 0.30, 0.50)[..., None]; e["ferne"] *= stufe(u, 0.30, 0.50)[..., None]
    ab, links, rechts = was["boden"]; grund = (stufe(v, ab, min(ab + 0.38, 1.0)) * (links + (rechts - links) * stufe(u, 0.5, 0.85)))[..., None]
    gx, gy, weit, kraft = was["glut"]; glut = np.exp(-(((u - gx) * b / h / weit) ** 2 + ((v - gy) / weit) ** 2))[..., None]
    bild = weich(e["himmel"][..., :3], s * 0.15) * (1 + glut * 0.35) + glut * kraft * licht("#ff8a30")
    fern = weich(e["ferne"], s * 0.08); bild = bild * (1 - fern[..., 3:]) + fern[..., :3] * 0.92
    bild = bild * (1 - stufe(np.hypot((u - gx) * b / h, v - gy), 0.45, 1.25)[..., None] * np.array([0.42, 0.44, 0.30], np.float32))  # weit weg von der Sonne ist der Abend tiefer: Davor leuchtet das Gesicht
    land = weich(e["land"], s * 0.08); land[..., :3] *= 0.46 * (1 - glut * np.array([0.30, 0.38, 0.30], np.float32))
    dunst = glut * 0.10 * (1 - stufe(v, ab - 0.05, ab + 0.08))[..., None]; bild = bild * (1 - land[..., 3:]) + land[..., :3] * (1 - dunst) + land[..., 3:] * dunst * licht("#ff9a50") * 1.1
    bild = bild * (1 - grund * np.array([0.88, 0.84, 0.66], np.float32)) + grund * licht("#3a2f78") * 0.14
    zur = -1 if gx < was.get("gesicht", (1,))[0] else 1  # auf dieser Seite des Helden steht die Abendsonne
    for n, rand, kraft, farbe in (("volk", (zur * 0.9, -0.5), 0.9, "#ffb46a"), ("rote", (0.75, -0.6), 0.8, "#ff7a30")):
        if n not in e: continue
        a = e[n]; f = a[..., :3]; k = rand_zum(a[..., 3], rand, s * 0.9); f = 0.52 * f * (1 + k * kraft * 1.8) + k * licht(farbe) * kraft * 0.35; f = f * (1 - grund * 0.75)
        bild = bild * (1 - 0.45 * weich(a[..., 3], s * 1.6)[..., None] * (1 - a[..., 3:])) * (1 - a[..., 3:]) + f
    if "funken" in was: bild = bild + funken(h, b, np.random.default_rng(4), was["funken"][:4], was["funken"][4], s * 0.34)
    if "held" in e:
        a = e["held"]; f = a[..., :3]; gx, gy = was["gesicht"]; nah = np.exp(-(((u - gx) * b / h / 0.34) ** 2 + ((v - gy) / 0.34) ** 2))[..., None]
        k = rand_zum(a[..., 3], (zur * 0.9, -0.45), s * 0.8); k2 = rand_zum(a[..., 3], (-zur * 0.95, -0.1), s * 0.6)
        f = f * (0.48 + 0.26 * nah) * (1 + k * 1.1 + k2 * 0.7) + k * licht("#ffc890") * 0.35 + k2 * licht("#8fa4ff") * 0.22; f = f * (1 - grund * 0.55)
        bild = bild * (1 - 0.50 * weich(a[..., 3], s * 3.2)[..., None] * (1 - a[..., 3:])) * (1 - a[..., 3:]) + f
    hell = np.clip(bild - 0.70, 0, 3); bild = bild + weich(hell, s * 1.0) * 0.45 + weich(hell, s * 4.0) * 0.35
    bild = film(bild * 1.15); l = (bild @ np.array([0.2126, 0.7152, 0.0722], np.float32))[..., None]; bild = np.clip(l + (bild - l) * 1.10, 0, 1)
    bild = bild + (1 - np.clip(l / 0.30, 0, 1)) ** 2 * np.array([0.004, 0.000, 0.016], np.float32); bild = bild * (1 - 0.42 * stufe(np.hypot((u - 0.5) / 0.72, (v - 0.44) / 0.80), 0.62, 1.25)[..., None])
    if "ruhig" in was: bild = bild * (1 - was["ruhig"])
    return np.clip(bild, 0, 1)


def beschriften(bild, was, name):
    """Legt den Schriftzug auf, darunter ein weicher Schatten, der ihn vom Grund löst."""
    h, b = bild.shape[:2]; breit, links, unten = was["schrift"]; zeichen = SCHRIFT(name, was["groesse"][0] * breit < 450); w = int(b * breit); z = zeichen.resize((w, round(zeichen.height * w / zeichen.width)), Image.LANCZOS)
    if z.height > h * 0.99: z = z.resize((round(z.width * h * 0.99 / z.height), int(h * 0.99)), Image.LANCZOS)
    a = np.asarray(z, np.float32) / 255; x0 = int(b * links + (w - z.width) / 2); y0 = int(h * unten) - z.height; voll = np.zeros((h, b, 4), np.float32); oben, l = max(y0, 0), max(x0, 0)
    stueck = a[oben - y0:oben - y0 + h - oben, l - x0:l - x0 + b - l]; voll[oben:oben + stueck.shape[0], l:l + stueck.shape[1]] = stueck; d = voll[..., 3]; s = h * 0.01
    schatten = np.maximum(weich(d, s * 1.2), weich(d, s * 4.5) * 0.9); schatten = np.roll(schatten, int(s * 1.2), 0)[..., None]
    return bild * (1 - 0.62 * schatten) * (1 - d[..., None]) + linear(voll[..., :3]) * d[..., None]


_fertig = {}
def SCHRIFT(name, klein):
    if (name, klein) not in _fertig: _fertig[name, klein] = setzen(name, fein=0.0 if klein else 1.0)
    return _fertig[name, klein]


def sichern(bild, groesse, datei):
    """Verkleinern in Lichtmengen, leicht nachschärfen, speichern."""
    if bild.shape[1] != groesse[0]: bild = np.dstack([np.asarray(Image.fromarray(bild[..., k].astype(np.float32)).resize(groesse, Image.LANCZOS)) for k in range(3)])
    i = Image.fromarray((np.clip(anzeige(np.clip(bild, 0, 1)), 0, 1) * 255 + 0.5).astype(np.uint8)).filter(ImageFilter.UnsharpMask(0.8, 45, 2)); i.save(datei, optimize=True); return i


def symbole(ziel):
    """Verknüpfung und Programm-Symbol kommen aus dem Symbol des Spiels, das JPG kennt kein Durchsichtig und bekommt das Abendrot des Titelbilds als Grund."""
    quelle = os.path.join(WURZEL, "assets", "icon", "icon.png")
    if not os.path.exists(quelle): print(f"FEHLT: {quelle}, darum keine verknuepfung.png, verknuepfung.ico und programm.jpg"); return
    bild = Image.open(quelle).convert("RGBA"); bild.resize((256, 256), Image.LANCZOS).save(os.path.join(ziel, "verknuepfung.png"), optimize=True); shutil.copy(quelle[:-3] + "ico", os.path.join(ziel, "verknuepfung.ico"))
    y, x = np.mgrid[0:736, 0:736] / 736; k = np.clip(np.hypot(x - 0.42, y - 0.36) / 0.78, 0, 1)[..., None]; grund = licht("#c0607a") * (1 - k) ** 1.6 + licht("#24133a") * k
    grund = Image.fromarray((np.clip(anzeige(grund), 0, 1) * 255 + 0.5).astype(np.uint8)).convert("RGBA"); grund.alpha_composite(bild.resize((672, 672), Image.LANCZOS), (32, 32)); grund.convert("RGB").resize((184, 184), Image.LANCZOS).save(os.path.join(ziel, "programm.jpg"), quality=95, subsampling=0)


def pruefen(ziel):
    """Jede Größe genau, der breite Kopf der Bibliothek ohne Schrift, der Schriftzug allein auf durchsichtigem Grund. Ergibt die Fehler als Liste, leer = gut."""
    fehler = []; da = lambda n: os.path.exists(os.path.join(ziel, n))
    for n, groesse, art in [(k + ".png", w["groesse"], "RGB") for k, w in BILDER.items()] + [(n, g, a) for n, g, a in (("verknuepfung.png", (256, 256), "RGBA"), ("verknuepfung.ico", (256, 256), "RGBA"), ("programm.jpg", (184, 184), "RGB")) if da(n)]:
        if not da(n): fehler.append(n + " fehlt"); continue
        with Image.open(os.path.join(ziel, n)) as b:
            if b.size != groesse or b.mode != art: fehler.append(f"{n}: {b.size} {b.mode} statt {groesse} {art}")
    if "schrift" in BILDER["bibliothek_breit"]: fehler.append("bibliothek_breit trägt Schrift, der Laden verbietet das")
    if not da("bibliothek_schrift.png"): return fehler + ["bibliothek_schrift.png fehlt"]
    with Image.open(os.path.join(ziel, "bibliothek_schrift.png")) as b: a = np.asarray(b.convert("RGBA"))[..., 3]; passt = b.width == 1280 and b.height <= 720 or b.height == 720 and b.width <= 1280
    if not passt: fehler.append(f"bibliothek_schrift.png: {b.size}, eine Seite muss 1280 breit oder 720 hoch sein")
    if max(a[0].max(), a[-1].max(), a[:, 0].max(), a[:, -1].max()) > 8 or a.max() < 255: fehler.append("bibliothek_schrift.png: der Rand muss durchsichtig sein, die Schrift deckend")
    return fehler


def tafel(datei, reihen, lage=(27, 40, 56)):
    """Bilder in Reihen auf den dunklen Grund des Ladens legen. reihen: Listen aus [Bild, Breite]."""
    reihen = [[i.resize((w, round(i.height * w / i.width)), Image.LANCZOS) for i, w in r] for r in reihen]; hoch = [max(i.height for i in r) + 16 for r in reihen]; blatt = Image.new("RGB", (max(sum(i.width + 16 for i in r) for r in reihen) + 16, sum(hoch) + 16), lage); y = 16
    for r, h in zip(reihen, hoch):
        x = 16
        for i in r: blatt.paste(i, (x, y), i if i.mode == "RGBA" else None); x += i.width + 16
        y += h
    blatt.save(datei, optimize=True)


def tafeln(ziel, ordner):
    """tafel.png: alle Bilder. blinzeln.png: so klein, wie der Laden sie zeigt, was hier nicht zu erkennen ist, hilft niemandem. bibliothek_ansicht.png: der Schriftzug über dem breiten Kopf, unten links und in der Mitte."""
    os.makedirs(ordner, exist_ok=True); b = {n[:-4]: Image.open(os.path.join(ziel, n)) for n in sorted(os.listdir(ziel), reverse=True) if n.endswith((".png", ".jpg"))}  # .png vor .ico
    symbol = [(b[n], w) for n, w in (("verknuepfung", 256), ("programm", 184)) if n in b]
    tafel(os.path.join(ordner, "tafel.png"), [[(b["kopf"], 920), (b["haupt"], 752)], [(b["hoch"], 748), (b["bibliothek"], 600), (b["klein"], 324)], [(b["bibliothek_breit"], 1688)], [(b["hintergrund"], 720), (b["bibliothek_schrift"], 496)] + symbol])
    tafel(os.path.join(ordner, "blinzeln.png"), [[(b["kopf"], w) for w in (920, 462, 231, 184, 120)], [(b["klein"], w) for w in (462, 231, 184, 120)] + [(b["haupt"], w) for w in (462, 231, 184, 120)], [(b["hoch"], w) for w in (374, 231, 184, 120)] + [(b["bibliothek"], w) for w in (300, 184, 120)]])
    ansichten = []
    for links, unten, w in ((0.035, 0.93, 560), (0.5, 0.93, 700)):
        g = b["bibliothek_breit"].resize((1900, 614), Image.LANCZOS).convert("RGBA"); z = b["bibliothek_schrift"]; z = z.resize((w, round(z.height * w / z.width)), Image.LANCZOS); g.alpha_composite(z, (int(1900 * links) if links < 0.5 else (1900 - w) // 2, int(614 * unten) - z.height)); ansichten.append([(g, 1900)])
    tafel(os.path.join(ordner, "bibliothek_ansicht.png"), ansichten)


def main():
    probe = len(sys.argv) > 1; name = sys.argv[1] if probe else name_des_spiels(); nur = os.environ.get("NUR", "").split(",") if os.environ.get("NUR") else None
    ziel = os.path.join(ARBEIT, "kapseln" if not probe else "proben/" + "".join(c for c in name if c.isalnum())); os.makedirs(ziel, exist_ok=True)
    for id_, was in BILDER.items():
        if nur and id_ not in nur: continue
        t = time.time(); datei = os.path.join(ziel, id_ + ".png")
        if "wie" in was: shutil.copy(os.path.join(ziel, was["wie"] + ".png"), datei); continue
        if zeilen(name)[2]: was = {**was, **was.get("band_unten", {})}
        bild = malen(was, 1 if was["groesse"][0] > 2000 else 2)
        if "schrift" in was: bild = beschriften(bild, was, name)
        sichern(bild, was["groesse"], datei); print(f"* {id_} {time.time() - t:.1f} s", flush=True)
    if nur: return
    z = SCHRIFT(name, False); k = min(1280 / z.width, 720 / z.height); z.resize((round(z.width * k), round(z.height * k)), Image.LANCZOS).save(os.path.join(ziel, "bibliothek_schrift.png"), optimize=True)
    symbole(ziel); fehler = pruefen(ziel); tafeln(ziel, os.path.join(ARBEIT, "tafeln") if not probe else os.path.join(ziel, "tafeln")); print("\n".join("FEHLER " + f for f in fehler) or "Alle Größen stimmen: " + ziel); sys.exit(bool(fehler))


if __name__ == "__main__":
    main()
