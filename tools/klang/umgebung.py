# Rechnet die leisen Dauerschleifen der Umgebung: outside (Wind, Vögel), night (Wind, Grillen), underground (Höhle), village (Feuer, Treiben),
# dazu portal_hum, das Summen des Portals.
# Aufruf: python3 -I tools/klang/umgebung.py <zielordner> [name …]   (schreibt .ogg, danach nach assets/sounds/ kopieren)
# Keine Naht: Alles läuft im Kreis. Rauschen entsteht im Frequenzbild über die ganze Länge, und was über das Ende hinausklingt, klingt am Anfang weiter.
# Vögel, Schritte, Holz und Töpfe sind Aufnahmen aus tools/vorrat/, alles andere ist berechnet.
import os, subprocess, sys, tempfile, zipfile, numpy as np
SR = 44100
VORRAT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'vorrat')
_ablage = tempfile.TemporaryDirectory(prefix='umgebung_')
zipfile.ZipFile(f'{VORRAT}/kenney_rpg-sounds.zip').extractall(_ablage.name)
E = _ablage.name + '/OGG/'

def lade(f, von=0.0, bis=None):
    r = subprocess.run(['ffmpeg', '-v', 'error', '-i', f + '.ogg', '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    x = np.frombuffer(r, np.float32).astype(np.float64); x = x[int(von * SR):None if bis is None else int(bis * SR)].copy()
    k = min(len(x) // 4, int(.04 * SR)); x[:k] *= np.linspace(0, 1, k) ** 2; x[-k:] *= np.linspace(1, 0, k) ** 2
    return x

def band(x, von, bis, ordnung=2):  # weicher Bandpass im Frequenzbild
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), 1e-3)
    return np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (von / f) ** (2 * ordnung)) / np.sqrt(1 + (f / bis) ** (2 * ordnung)), len(x))

def rauschen(n, saat, von, bis, ordnung=2):
    x = band(np.random.default_rng(saat).standard_normal(n), von, bis, ordnung); return x / x.std()

def langsam(n, saat, hz):  # langsame Zufallskurve zwischen 0 und 1
    x = np.interp(np.arange(n), np.arange(0, n + 441, 441), _kreis(n // 441, saat, hz)); return .5 + .5 * np.tanh(x)

def _kreis(m, saat, hz):
    s = np.fft.rfft(np.random.default_rng(saat).standard_normal(m)); s[np.fft.rfftfreq(m, 441 / SR) > hz] = 0
    x = np.fft.irfft(s, m); x = x / x.std(); return np.append(x, x[0])

def zwei(n, saat, von, bis):  # links und rechts halb gleich, halb verschieden: weit, aber nicht zerrissen
    m = rauschen(n, saat, von, bis); return np.stack([.75 * m + .66 * rauschen(n, saat + s, von, bis) for s in (1000, 2000)])

def dazu(spur, x, t, db, seite):  # setzt x bei t Sekunden ein; seite: -1 links … 1 rechts
    i = (int(t * SR) + np.arange(len(x))) % spur.shape[1]; w = (seite + 1) * np.pi / 4
    for k, g in enumerate((np.cos(w), np.sin(w))): np.add.at(spur[k], i, x * g * 10 ** (db / 20))

def hall(spur, sek, bis, saat, db):  # ferner Raum: ausklingendes Rauschen
    n = spur.shape[1]; m = int(sek * 1.5 * SR); g = np.random.default_rng(saat); aus = spur.copy()
    for k in range(2):
        ir = np.zeros(n); ir[:m] = g.standard_normal(m) * 10 ** (-3 * np.arange(m) / (sek * SR)); ir[:int(.012 * SR)] = 0
        ir = band(ir, 120, bis); aus[k] += np.fft.irfft(np.fft.rfft(spur[k]) * np.fft.rfft(ir / np.sqrt((ir ** 2).sum())), n) * 10 ** (db / 20)
    return aus

def gleich(x, db):  # auf dieselbe Stärke bringen (lauteste 50 ms), dann Dezibel dazu
    k = int(.05 * SR); e = np.sqrt(np.convolve(x ** 2, np.ones(k) / k, 'same').max()); return x / e * 10 ** (db / 20)

def lufs(x):
    r = subprocess.run(['ffmpeg', '-hide_banner', '-nostats', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-', '-af', 'ebur128', '-f', 'null', '-'], input=x.T.astype(np.float32).tobytes(), capture_output=True).stderr.decode()
    return float(r.rsplit('I:', 1)[1].split()[0])

def stark(x, ziel):  # eine Schicht auf ihre Lautheit bringen; bei Einzelgeräuschen zählt nur, solange etwas klingt
    return x * 10 ** ((ziel - lufs(x * .1 / np.abs(x).max())) / 20) * .1 / np.abs(x).max()

def wind(n, saat, laub):  # Böen: je stärker, desto heller
    b = langsam(n, saat, .11)
    return zwei(n, saat + 1, 60, 240) * (.5 + .5 * b) + zwei(n, saat + 2, 200, 700) * .5 * (.25 + .75 * b) ** 1.5 \
        + zwei(n, saat + 3, 1800, 6000) * laub * b ** 3 * (.6 + .4 * langsam(n, saat + 4, 2.5))

def outside():
    n = 96 * SR; V = lambda von, bis: gleich(band(lade(VORRAT + '/klang/voegel_und_wind', von, bis), 1900, 7500), 0); spur = np.zeros((2, n))
    # Beginn, Ausschnitt, Stärke, Seite: neun verschiedene Rufe in ungleichen Abständen, nah und fern
    for t, von, bis, db, seite in ((3.5, 28.7, 31.6, -4, -.5), (13.2, 68.0, 70.0, -9, .7), (20.4, .6, 3.0, -6, .3), (32.8, 37.7, 41.9, -7, .6), (44.1, 47.0, 48.4, -5, -.7),
                                   (51.6, 52.6, 56.9, -11, -.1), (63.9, 42.7, 45.4, -5, .1), (74.5, 49.3, 52.3, -8, -.6), (84.7, 33.0, 36.3, -9, .8)):
        dazu(spur, V(von, bis), t, db, seite)
    return stark(wind(n, 11, .12), -27) + stark(hall(spur, .9, 4500, 5, -4), -29)

def night():
    n = 80 * SR; spur = np.zeros((2, n)); g = np.random.default_rng(3)
    for hz, takt, puls, db, seite in ((4350, .52, 4, -3, -.6), (4620, .61, 3, -6, .7), (4100, .47, 3, -10, .1), (4800, .73, 4, -12, -.9), (3900, .57, 5, -14, .9)):
        an = langsam(n, int(hz), .08); t = g.random() * takt
        while t < 80 - takt:  # jede Grille hat ihren Takt, macht kleine Fehler und manchmal Pause
            if an[int(t * SR)] > .22:
                m = int(.017 * SR); p = np.sin(2 * np.pi * hz * (1 + g.normal(0, .002)) * np.arange(m) / SR) * np.hanning(m)
                for i in range(puls): dazu(spur, p * (.6 + .4 * i / puls), t + i * .034, db + 6 * an[int(t * SR)] - 6 + g.normal(0, 1), seite)
            t += takt * (1 + g.normal(0, .035))
    fern = zwei(n, 77, 3000, 5200) * (.55 + .45 * np.sin(2 * np.pi * 43 * np.arange(n) / SR)) * (.5 + .5 * langsam(n, 78, .1))  # viele weit weg: nur noch ein Flirren
    return stark(wind(n, 31, .03), -32) + stark(hall(spur, .5, 6000, 6, -8), -27) + stark(fern, -42)

def underground():
    n = 90 * SR; g = np.random.default_rng(8); spur = np.zeros((2, n))
    x = zwei(n, 41, 50, 160) * (.6 + .4 * langsam(n, 42, .07)) + zwei(n, 43, 180, 520) * .22 * (.3 + .7 * langsam(n, 44, .09))
    for k, hz in enumerate((98, 147, 233)):  # der Raum summt ganz leise mit
        x = x + zwei(n, 50 + k, hz * .97, hz * 1.03) * (.35, .25, .12)[k] * langsam(n, 60 + k, .06) ** 2
    for t in (6, 13, 31, 38.5, 57, 79):  # Tropfen, selten und ungleich: eine Luftblase, deren Ton kurz steigt
        m = int(.16 * SR); s = np.arange(m) / SR; f = g.uniform(380, 1300) * (1 + .3 * (1 - np.exp(-s / .02)))
        dazu(spur, np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-s / .028) * np.minimum(s / .002, 1), t, g.uniform(-9, -1), g.uniform(-.8, .8))
    return stark(x, -28) + stark(hall(spur, 2.4, 1800, 9, 2), -31)

def village():
    n = 100 * SR; g = np.random.default_rng(12); feuer = np.zeros((2, n)); spur = np.zeros((2, n)); dichte = langsam(n, 13, .25); t = .3  # kein Knacks genau auf der Naht
    while t < 100:  # Knistern: viele winzige Knackse, mal dichter, mal dünner
        m = int(.02 * SR); s = np.arange(m) / SR; gross = g.random() < .06; tau = g.uniform(.002, .005) if gross else g.uniform(.0004, .0018)
        p = np.sin(2 * np.pi * (g.uniform(400, 1100) if gross else g.uniform(1200, 5200)) * s + g.random() * 6) * np.exp(-s / tau) * np.minimum(s / .0003, 1)
        dazu(feuer, p, t, min(g.normal(-10, 4), -6) - 4 * gross, .25 + g.normal(0, .15)); t += g.exponential(1 / (3 + 13 * dichte[min(int(t * SR), n - 1)]))
    glut = zwei(n, 21, 110, 480) * (.3 + .7 * langsam(n, 22, 5)) + zwei(n, 23, 900, 3000) * .12 * (.2 + .8 * langsam(n, 24, 3))  # Flackern und Zischen
    weg = lambda datei, v=1.0: gleich(band(np.interp(np.arange(0, len(x := lade(E + datei)) - 1, v), np.arange(len(x)), x), 150, 1900), 0)
    def gang(t, schritte, db, von, bis, erster):  # jemand geht vorbei
        for i in range(schritte):
            k = i / (schritte - 1); dazu(spur, weg('footstep%02d' % ((erster + i * 3) % 10), .9), t + i * .56 + g.normal(0, .02), db + 5 * np.sin(np.pi * k) - 5 + g.normal(0, 1), von + (bis - von) * k)
    gang(4, 9, -4, -.9, .1, 0); gang(38, 7, -7, .8, -.2, 4); gang(69, 11, -3, .9, -.6, 7)
    for t, datei, v, db, seite in ((14.5, 'cloth1', .9, -8, -.5), (17.2, 'chop', .75, -9, -.7), (18.6, 'chop', .72, -8, -.7), (20.1, 'chop', .77, -10, -.7), (26.4, 'metalPot1', .8, -14, .6),
                                   (31.0, 'doorOpen_1', .85, -10, .4), (33.2, 'doorClose_2', .8, -11, .4), (47.5, 'bookPlace2', .7, -8, -.4), (49.1, 'bookPlace3', .72, -9, -.4),
                                   (55.0, 'creak2', .8, -13, .7), (58.7, 'cloth3', .85, -9, .2), (62.4, 'chop', .7, -11, .8), (63.9, 'chop', .74, -9, .8), (81.0, 'metalPot3', .75, -15, -.3),
                                   (84.3, 'bookPlace1', .75, -8, .5), (88.6, 'cloth4', .9, -8, -.6), (93.0, 'doorOpen_2', .8, -12, -.8)):
        dazu(spur, weg(datei, v), t + g.normal(0, .1), db, seite)
    return stark(feuer, -27) + stark(glut, -34) + stark(hall(spur, .7, 1800, 14, -2), -30) + stark(wind(n, 33, .02), -38)

def portal_hum():  # ein tiefes D (73,4 Hz) mit drei Obertönen, dazu Luft. Es atmet: lauter wird auch heller. Töne gibt es nur bis 300 Hz, darüber nur Luft, damit auf Dauer nichts pfeift; 50 und 100 Hz fehlen, sonst klingt es nach Trafo
    n = 72 * SR; t = np.arange(n) / n; x = np.zeros((2, n)); ton = lambda k, p: np.sin(2 * np.pi * (k * t + p))  # k ganze Schwingungen je Umlauf: keine Naht
    atem = .5 - .5 * np.cos(2 * np.pi * (9 * t + .13 * np.sin(2 * np.pi * 2 * t)))  # neun Züge zu 7 bis 10 Sekunden
    for i, (db, d) in enumerate(((-2, 5), (0, 7), (-5, 11), (-9, 13))):  # d: der zweite, leicht verstimmte Ton lässt den ersten langsam wandern
        k = 5286 * (i + 1); hz = k / 72
        x += np.stack([ton(k, .1 * i) + .2 * ton(k + d, s) + .2 * rauschen(n, 90 + i, hz * .985, hz * 1.015) for s in (0, .25 * min(i, 1))]) * 10 ** (db / 20) * (.58 + .42 * atem) ** (1 + .7 * i)
    return stark(x, -26) + stark(zwei(n, 95, 170, 420) * (.25 + .75 * np.roll(atem, int(.8 * SR))) ** 1.5, -33)

for name in sys.argv[2:] or ('outside', 'night', 'underground', 'village', 'portal_hum'):
    x = globals()[name](); aus = sys.argv[1] + '/' + name + '.ogg'
    x = stark(x, -26)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-', '-c:a', 'libvorbis', '-q:a', '3', aus], input=x.T.astype(np.float32).tobytes(), check=True)
    print('%-12s %5.1f s  %6.1f LUFS  Spitze %5.1f dB  %d kB' % (name, x.shape[1] / SR, lufs(x), 20 * np.log10(np.abs(x).max()), os.path.getsize(aus) // 1024))
