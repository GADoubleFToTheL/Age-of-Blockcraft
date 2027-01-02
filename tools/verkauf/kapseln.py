#!/usr/bin/env python3
"""Alle Bilder mit Schriftzug, die der Laden verlangt. kapseln.py [name]

Nimmt die Ebenen aus $AOB_ARBEIT/verkauf/ebenen/ (macht: tools/schauen.sh titelbild tools/verkauf/titelbild.gd 900) und den Namen aus project.godot.
Ein anderer Name als Angabe ist zum Ausprobieren da und landet in einem eigenen Ordner. Ergebnis: $AOB_ARBEIT/verkauf/kapseln/, dazu zwei Tafeln zum
Beurteilen: tafel.png (alle Bilder) und blinzeln.png (so klein, wie der Laden sie zeigt). Nichts davon gehört ins Git."""
import os, shutil, sys, time
import numpy as np
from PIL import Image, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from schriftzug import WURZEL, name_des_spiels, rgb, setzen, stufe  # noqa: E402

ARBEIT = os.path.join(os.environ.get("AOB_ARBEIT") or os.path.join(os.environ.get("TMPDIR") or "/tmp", "aob"), "verkauf")
EBENEN = os.path.join(ARBEIT, "ebenen")
BELICHTET = 0.6  # so viel dunkler nimmt das Drehbuch auf

# Je Bild: Datei, Größe, Szene, Ausschnitt [links, oben, Breite] in Anteilen der Szene, Schriftzug [Breite, links, unten] in Anteilen des Bilds.
# schub: eigener Ausschnitt einer Ebene, so rückt jede Gruppe für sich dorthin, wo das Bild sie braucht.
# links: bis hierhin von links ist nur ruhiger, dunkler Himmel (für das kleine Bild, das fast nur aus Schrift besteht).
# glut: [Ort der Abendsonne, Größe, Stärke], sie wird im Himmel nachgemalt. gesicht: Mitte des Kopfs im Bild, dort liegt das hellste Licht. boden: ab dieser Höhe wird es nach unten hin ruhig und dunkel, links so stark, rechts so stark.
BILDER = {
    "kopf": {"datei": "kopf_920x430.png", "groesse": (920, 430), "szene": "quer", "ausschnitt": (0.0, 0.0, 1.0), "glut": (0.32, 0.52, 0.55, 0.30), "schrift": (0.60, 0.012, 0.985), "gesicht": (0.715, 0.36), "boden": (0.55, 0.85, 0.45)},
    "klein": {"datei": "klein_462x174.png", "groesse": (462, 174), "szene": "quer", "ausschnitt": (0.108, 0.022, 0.69), "ebenen": ("himmel", "land", "held"), "schub": {"himmel": (0.02, 0.14, 0.60), "land": (0.02, 0.14, 0.60)}, "glut": (0.60, 0.45, 0.60, 0.5), "schrift": (0.82, -0.014, 1.03), "gesicht": (0.89, 0.45), "boden": (0.9, 0.0, 0.0), "links": 0.76},
    "haupt": {"datei": "haupt_1232x706.png", "groesse": (1232, 706), "szene": "quer", "ausschnitt": (0.0, 0.0, 1.0), "glut": (0.32, 0.43, 0.50, 0.30), "schrift": (0.60, 0.015, 0.975), "gesicht": (0.715, 0.30), "boden": (0.50, 0.85, 0.45)},
    "hoch": {"datei": "hoch_748x896.png", "groesse": (748, 896), "szene": "hoch", "ausschnitt": (0.0, 0.0, 1.0), "glut": (0.74, 0.27, 0.30, 0.35), "schrift": (0.94, 0.03, 0.975), "gesicht": (0.49, 0.38), "boden": (0.52, 0.85, 0.85)},
    "hintergrund": {"datei": "seite_hintergrund_1438x810.png", "groesse": (1438, 810), "szene": "quer", "ausschnitt": (0.0, 0.0, 1.0), "ebenen": ("himmel", "land"), "glut": (0.32, 0.43, 0.50, 0.25), "boden": (0.45, 0.8, 0.8), "ruhig": 0.55},
    "bibliothek": {"datei": "bibliothek_600x900.png", "groesse": (600, 900), "szene": "hoch", "ausschnitt": (0.10, 0.0, 0.797), "schub": {"volk": (0.14, 0.0, 0.797), "rote": (0.055, 0.0, 0.797)}, "glut": (0.80, 0.27, 0.28, 0.35), "schrift": (0.96, 0.02, 0.965), "gesicht": (0.49, 0.38), "boden": (0.52, 0.85, 0.85)},
    "bibliothek_kopf": {"datei": "bibliothek_kopf_920x430.png", "wie": "kopf"},
    "bibliothek_hero": {"datei": "bibliothek_hero_3840x1240.png", "groesse": (3840, 1240), "szene": "breit", "ausschnitt": (0.0, 0.02, 1.0), "glut": (0.31, 0.50, 0.60, 0.30), "gesicht": (0.555, 0.42), "boden": (0.56, 0.85, 0.6)},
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
    b, h = (int(v * mass) for v in was["groesse"]); y, x = np.mgrid[0:h, 0:b].astype(np.float32); u, v = x / b, y / h; e = {n: ebene(was["szene"], n, was.get("schub", {}).get(n, was["ausschnitt"]), (b, h)) for n in was.get("ebenen", ("himmel", "land", "volk", "rote", "held"))}
    s = h * 0.01  # alle Maße in Hundertsteln der Bildhöhe
    if "links" in was:  # links dunkler, ruhiger Himmel für die Schrift, der Held nur als Kopf am Rand
        e["held"] *= stufe(u, was["links"] - 0.10, was["links"])[..., None]; dunkel = (1 - stufe(u, 0.30, 0.66))[..., None] * 0.86
        e["himmel"][..., :3] = e["himmel"][..., :3] * (1 - dunkel) + dunkel * licht("#2c1c58") * 0.55; e["land"] *= stufe(u, 0.30, 0.50)[..., None]
    ab, links, rechts = was["boden"]; grund = (stufe(v, ab, min(ab + 0.38, 1.0)) * (links + (rechts - links) * stufe(u, 0.5, 0.85)))[..., None]
    gx, gy, weit, kraft = was["glut"]; glut = np.exp(-(((u - gx) * b / h / weit) ** 2 + ((v - gy) / weit) ** 2))[..., None]
    bild = weich(e["himmel"][..., :3], s * 0.15) * (1 + glut * 0.35) + glut * kraft * licht("#ff8a30")
    land = weich(e["land"], s * 0.08); land[..., :3] *= 1 - glut * np.array([0.30, 0.38, 0.30], np.float32); dunst = glut * 0.10 * (1 - stufe(v, ab - 0.05, ab + 0.08))[..., None]; bild = bild * (1 - land[..., 3:]) + land[..., :3] * (1 - dunst) + land[..., 3:] * dunst * licht("#ff9a50") * 1.1
    bild = bild * (1 - grund * np.array([0.88, 0.84, 0.66], np.float32)) + grund * licht("#3a2f78") * 0.14
    zur = -1 if gx < was.get("gesicht", (1,))[0] else 1  # auf dieser Seite des Helden steht die Abendsonne
    for n, rand, kraft, farbe in (("volk", (zur * 0.9, -0.5), 0.9, "#ffb46a"), ("rote", (0.75, -0.6), 0.8, "#ff7a30")):
        if n not in e: continue
        a = e[n]; f = a[..., :3]; k = rand_zum(a[..., 3], rand, s * 0.9); f = f * (1 + k * kraft * 2.0) + k * licht(farbe) * kraft * 0.35; f = f * (1 - grund * 0.75)
        bild = bild * (1 - 0.45 * weich(a[..., 3], s * 1.6)[..., None] * (1 - a[..., 3:])) * (1 - a[..., 3:]) + f
    if "held" in e:
        a = e["held"]; f = a[..., :3]; gx, gy = was["gesicht"]; nah = np.exp(-(((u - gx) * b / h / 0.34) ** 2 + ((v - gy) / 0.34) ** 2))[..., None]
        k = rand_zum(a[..., 3], (zur * 0.9, -0.45), s * 0.8); k2 = rand_zum(a[..., 3], (-zur * 0.95, -0.1), s * 0.6)
        f = f * (0.86 + 0.34 * nah) * (1 + k * 1.6 + k2 * 0.9) + k * licht("#ffc890") * 0.35 + k2 * licht("#8fa4ff") * 0.22; f = f * (1 - grund * 0.55)
        bild = bild * (1 - 0.50 * weich(a[..., 3], s * 3.2)[..., None] * (1 - a[..., 3:])) * (1 - a[..., 3:]) + f
    hell = np.clip(bild - 0.70, 0, 3); bild = bild + weich(hell, s * 1.0) * 0.45 + weich(hell, s * 4.0) * 0.35
    bild = film(bild * 1.30); l = (bild @ np.array([0.2126, 0.7152, 0.0722], np.float32))[..., None]; bild = np.clip(l + (bild - l) * 1.14, 0, 1)
    bild = bild + (1 - np.clip(l / 0.30, 0, 1)) ** 2 * np.array([0.004, 0.000, 0.016], np.float32); bild = bild * (1 - 0.42 * stufe(np.hypot((u - 0.5) / 0.72, (v - 0.44) / 0.80), 0.62, 1.25)[..., None])
    if "ruhig" in was: bild = bild * (1 - was["ruhig"])
    return np.clip(bild, 0, 1)


def beschriften(bild, was, name):
    """Legt den Schriftzug auf, darunter ein weicher Schatten, der ihn vom Grund löst."""
    h, b = bild.shape[:2]; breit, links, unten = was["schrift"]; zeichen = SCHRIFT(name, was["groesse"][0] * breit < 420); w = int(b * breit); z = zeichen.resize((w, round(zeichen.height * w / zeichen.width)), Image.LANCZOS)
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


def main():
    probe = len(sys.argv) > 1; name = sys.argv[1] if probe else name_des_spiels(); nur = os.environ.get("NUR", "").split(",") if os.environ.get("NUR") else None
    ziel = os.path.join(ARBEIT, "kapseln" if not probe else "proben/" + "".join(c for c in name if c.isalnum())); os.makedirs(ziel, exist_ok=True)
    for id_, was in BILDER.items():
        if nur and id_ not in nur: continue
        t = time.time(); datei = os.path.join(ziel, was["datei"])
        if "wie" in was: shutil.copy(os.path.join(ziel, BILDER[was["wie"]]["datei"]), datei); continue
        bild = malen(was, 1 if was["groesse"][0] > 2000 else 2)
        if "schrift" in was: bild = beschriften(bild, was, name)
        sichern(bild, was["groesse"], datei); print(f"* {was['datei']} {time.time() - t:.1f} s", flush=True)
    if not nur: blinzeln(ziel)


def blinzeln(ziel):
    """Alle Bilder so klein, wie der Laden sie zeigt, auf seinem dunklen Grund: Was hier nicht zu erkennen ist, hilft niemandem."""
    blatt = Image.new("RGB", (1660, 1000), (27, 40, 56)); y = 10
    def hin(datei, breit, x, y):
        i = Image.open(os.path.join(ziel, datei)).convert("RGB"); i = i.resize((breit, round(i.height * breit / i.width)), Image.LANCZOS); blatt.paste(i, (x, y)); return i.height
    h = hin("kopf_920x430.png", 920, 10, y); hin("kopf_920x430.png", 462, 950, y); hin("kopf_920x430.png", 231, 950, y + 226); hin("kopf_920x430.png", 184, 1200, y + 226); hin("kopf_920x430.png", 120, 1400, y + 226)
    hin("klein_462x174.png", 462, 950, y + 350); hin("klein_462x174.png", 231, 1422, y); hin("klein_462x174.png", 184, 1422, y + 97); hin("klein_462x174.png", 120, 1422, y + 176); y += h + 20
    hin("haupt_1232x706.png", 616, 10, y); hin("haupt_1232x706.png", 231, 10, y + 365); hin("haupt_1232x706.png", 120, 260, y + 365); hin("hoch_748x896.png", 374, 640, y); hin("bibliothek_600x900.png", 300, 1030, y + 90); hin("bibliothek_600x900.png", 150, 1345, y + 90); hin("hoch_748x896.png", 120, 1345, y + 330); hin("bibliothek_600x900.png", 92, 1510, y + 90)
    blatt.save(os.path.join(ziel, "blinzeln.png"))


if __name__ == "__main__":
    main()
