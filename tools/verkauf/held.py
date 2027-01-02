"""Der Held des Titelbilds: der Krieger aus dem Spiel, nur mit festem Blick und geschlossenem Mund und doppelt so fein gemalt.

python3 tools/verkauf/held.py          malt ihn nach $AOB_ARBEIT/verkauf/patch/ (rund fünf Minuten). Die Figur im Spiel bleibt, wie sie ist:
                                       tools/schauen.sh legt den Ordner mit PATCH=... nur für das eine Foto über das Projekt.
"""
import os, shutil, sys
HIER = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HIER, "../malen"))
import figuren as F

MUND = [(-0.080, 0.138), (-0.045, 0.147), (0.0, 0.147), (0.045, 0.149), (0.086, 0.160), (0.048, 0.130), (0.0, 0.124), (-0.045, 0.125)]  # zu, ein Winkel etwas höher: entschlossen, nicht böse


def kopf(f, *_, mund="", **mehr):
    """Augen wie beim Feind (Lid fällt zur Nase hin), aber die Brauen höher und ruhiger, im Auge ein größerer Glanz."""
    F.FEIND, F.STREIFEN = True, False; schaedel = GESICHT(f, *_[:2], brauen="", mund="", **{k: v for k, v in mehr.items() if k not in ("brauenlage", "buschig")}); g = f["head"]; y, v = 0.415, F.VORN
    for s in (1, -1):
        x = 0.170 * s; b = F.curve([(x - 0.108 * s, y + 0.040, v + 0.014), (x - 0.050 * s, y + 0.076, v + 0.014), (x + 0.030 * s, y + 0.113, v + 0.010), (x + 0.106 * s, y + 0.112, v + 0.002)], False, 4)
        g.form(F.tube(b, F.np.interp(F.np.linspace(0, 1, len(b)), [0, 0.3, 1], [0.030, 0.034, 0.013])), F.werk(F.HAARFARBEN["kastanie"], grain=F.maser(0, 0.03), grain_by=0.4))
        g.form(F.ball((x - 0.026, y + 0.008, v + 0.019), (0.0145, 0.0155, 0.006)), F.GLANZ)
    return schaedel


def bart(f, farbe, spitze, weit, dick, seed):
    BART(f, farbe, spitze, weit, dick, seed); g = f["head"]; g.teile.pop(); g.stoffe.pop(); F.FEIND = False  # der Mund des Feindes liegt zuletzt und weicht unserem
    umriss, v = F.Flaeche(F.curve(MUND, True, 3)), F.VORN - 0.033 + dick * 0.72
    g.form(lambda p: F.np.maximum(umriss(p[:, 0], p[:, 1]), F.np.abs(p[:, 2] - v + 0.030) - 0.030) * 0.8, F.MUND)


GESICHT, BART = F.gesicht, F.bart
def held(): F.gesicht, F.bart = kopf, bart; f = F.warrior(); F.gesicht, F.bart = GESICHT, BART; return f


if __name__ == "__main__":
    ziel = os.path.join(os.environ.get("AOB_ARBEIT", "/tmp/aob"), "verkauf", "patch", "assets", "units"); os.makedirs(ziel, exist_ok=True)
    for e in (".glb.import", ".png.import"): shutil.copy(os.path.join(HIER, "../../assets/units/warrior" + e), ziel)
    F.speichern_figur(ziel, "warrior", *F.bauen(held(), 2048, 2, 24)); print("Held:", ziel)
