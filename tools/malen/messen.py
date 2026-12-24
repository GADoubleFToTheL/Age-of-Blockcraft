"""Prüfzahlen für Block-Bilder, Zielwerte stehen in STIL.md.
messen.py [ordner/] [namen …]   ohne Ordner: assets/blocks/
Kontrast      Streuung der Helligkeit durch den Mittelwert, auf einer Wand aus gemischten Fassungen, ohne Verläufe über mehr als einen Block
Wiederholung  so ähnlich ist die Wand sich selbst, einen Block weiter rechts / unten / schräg (1 = gleich, ab etwa 0,45 zählt das Auge mit)
Ränder        Sprung von Bild zu Bild gegen den Sprung zwischen zwei Bildpunkten innen, alle Fassungen, die im Spiel aneinander stoßen (gerade an
              ungerade), links-rechts und oben-unten, je Mittelwert und 99. Hundertstel (1 = unsichtbar, ab etwa 1,5 sieht man die Naht)
Saum          Helligkeit des dunkelsten Rands (1 oder 8 Bildpunkte breit) minus Bildmittel, in Stufen von 255 (unter -1 zeichnet eine Wand ein Gitter)"""
import glob, os, sys
import numpy as np
from PIL import Image

LUMA = np.array([0.2126, 0.7152, 0.0722])


def tiles(path):
    a = np.asarray(Image.open(path).convert("RGB"), float)
    return a.reshape(-1, a.shape[1], a.shape[1], 3)


def coarse(a, reach):
    """Mittelwert im Quadrat (2 reach + 1) um jeden Bildpunkt."""
    n = 2 * reach + 1
    p = np.pad(a, ((reach + 1, reach), (reach + 1, reach)), "edge").cumsum(0).cumsum(1)
    return (p[n:, n:] - p[:-n, n:] - p[n:, :-n] + p[:-n, :-n]) / n / n


def alike(a, b):
    return float(np.corrcoef(a.ravel(), b.ravel())[0, 1])


def wall(t, blocks=12, pixels=48):
    """Helligkeit einer Wand. Die Fassung wählt sie wie der Shader: Zufall, aber gerade und ungerade im Wechsel wie auf einem Schachbrett."""
    small = [np.asarray(Image.fromarray(i.astype(np.uint8)).resize((pixels, pixels), Image.BOX), float) @ LUMA for i in t]
    pick = np.random.default_rng(7).integers(max(len(t) // 2, 1), size=(blocks, blocks)); pick = 2 * pick + np.indices(pick.shape).sum(0) % 2 if len(t) > 1 else pick
    return np.block([[small[k] for k in row] for row in pick])


def look(t, pixels=48):
    """(Kontrast, Wiederholung nach rechts, nach unten, schräg)"""
    w = wall(t, pixels=pixels); h = (w - coarse(w, pixels // 2))[pixels // 2:-pixels // 2, pixels // 2:-pixels // 2]
    return h.std() / w.mean(), alike(h[:, :-pixels], h[:, pixels:]), alike(h[:-pixels], h[pixels:]), alike(h[:-pixels, :-pixels], h[pixels:, pixels:])


def edges(first, second, down):
    """Sprung vom rechten (unteren) Rand der Fassungen von first zum linken (oberen) von second, soweit sie sich treffen: (Mittel, 99. Hundertstel)."""
    if down: first, second = first.swapaxes(1, 2), second.swapaxes(1, 2)
    jump = np.abs(first[:, None, :, -1] - second[None, :, :, 0]).mean(-1); meet = np.indices(jump.shape[:2]).sum(0) % 2 == 1; jump = jump[meet] if meet.any() else jump
    inner = np.abs(np.diff(np.concatenate([first, second]), axis=2)).mean(-1)
    return jump.mean() / inner.mean(), np.percentile(jump, 99) / np.percentile(inner, 99)


def rim(t):
    a = (t @ LUMA).mean(0)
    return min(s.mean() for k in (1, 8) for s in (a[:k], a[-k:], a[:, :k], a[:, -k:])) - a.mean()


if __name__ == "__main__":
    names = sys.argv[1:]; folder = names.pop(0) if names and "/" in names[0] else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/blocks/")
    names = names or [os.path.basename(f)[:-4] for f in sorted(glob.glob(folder + "/*.png")) if not f.endswith("_n.png")]
    print(f"{'':12} Fassungen  Farbe    hell satt | Kontrast  Wiederholung      | Ränder links-rechts  oben-unten |  Saum")
    for name in names:
        t = tiles(f"{folder}/{name}.png"); mean = t.mean((0, 1, 2)); c, right, down, slant = look(t); a, b = edges(t, t, False), edges(t, t, True)
        print(f"{name:12} {len(t):9}  #{''.join('%02x' % round(v) for v in mean)} {mean @ LUMA:5.0f} {1 - mean.min() / mean.max():.2f} | {c:8.3f}  {right:5.2f} {down:5.2f} {slant:5.2f} | {a[0]:9.2f} {a[1]:5.2f} {b[0]:9.2f} {b[1]:5.2f} | {rim(t):+5.1f}")
