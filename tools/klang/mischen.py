# Mischt Töne aus den CC0-Aufnahmen in tools/vorrat/: schneiden, langsamer abspielen (tiefer), filtern, schichten, gleich laut machen.
# Aufruf: python3 tools/klang/mischen.py <zielordner> [ton …]   (schreibt .wav, danach nach assets/sounds/ kopieren und in quellen.txt eintragen)
# T unten ist das Rezept: je Ton die Lautheit der Datei und die Schichten (Aufnahme, Stärke in dB, Beginn in Sekunden).
import subprocess, sys, os, re, math, tempfile, zipfile, numpy as np
SR = 44100
VORRAT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'vorrat')
_ablage = tempfile.TemporaryDirectory(prefix='klang_')  # verschwindet am Ende von selbst
X = _ablage.name + '/'
for paket in ('rubberduck_100-cc0-sfx', 'rubberduck_100-cc0-sfx-2', 'rubberduck_25-bang-firework', 'rubberduck_80-cc0-rpg-sfx', 'kenney_rpg-sounds', 'kenney_interface-sounds', 'fantozzi_schritte', 'haeldb_rufe'):
    zipfile.ZipFile(f'{VORRAT}/{paket}.zip').extractall(X + paket)
A, B, C, D, E, F, G, J = (X + p for p in ('rubberduck_100-cc0-sfx/', 'rubberduck_100-cc0-sfx-2/sfx100v2_', 'rubberduck_25-bang-firework/', 'rubberduck_80-cc0-rpg-sfx/', 'kenney_rpg-sounds/OGG/',
                                          'kenney_interface-sounds/Audio/', 'fantozzi_schritte/Fantozzi-', 'haeldb_rufe/'))

def load(f):
    r = subprocess.run(['ffmpeg', '-v', 'error', '-i', f + '.ogg', '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    return np.frombuffer(r, np.float32).astype(np.float64)

def trim(x, th=0.02):  # Stille vorn und hinten weg
    on = np.where(np.abs(x) > np.abs(x).max() * th)[0]
    return x[max(0, on[0] - 60):on[-1] + 1]

def cut(x, von, bis, raus=0.03):  # Ausschnitt in Sekunden, am Ende ausgeblendet
    y = x[int(von * SR):int(bis * SR)].copy(); n = min(len(y), int(raus * SR))
    y[-n:] *= np.linspace(1, 0, n) ** 1.5
    k = 30; y[:k] *= np.linspace(0, 1, k)
    return y

def speed(x, f):  # f < 1: langsamer und tiefer
    return np.interp(np.arange(0, len(x) - 1, f), np.arange(len(x)), x)

def biquad(x, art, fc, q=0.707):
    w = 2 * math.pi * fc / SR; c, s = math.cos(w), math.sin(w); a = s / (2 * q)
    if art == 'lp': b0, b1, b2 = (1 - c) / 2, 1 - c, (1 - c) / 2
    else: b0, b1, b2 = (1 + c) / 2, -(1 + c), (1 + c) / 2
    a0, a1, a2 = 1 + a, -2 * c, 1 - a
    b0, b1, b2, a1, a2 = b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0
    y = np.empty(len(x)); x1 = x2 = y1 = y2 = 0.0
    for i, v in enumerate(x):
        o = b0 * v + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1, y2, y1 = x1, v, y1, o; y[i] = o
    return y
lp = lambda x, f: biquad(x, 'lp', f)
hp = lambda x, f: biquad(x, 'hp', f)

def rms(x):  # lauteste 30 ms
    n = int(.03 * SR); x = np.concatenate([x, np.zeros(n)])
    return max(math.sqrt((x[i:i + n] ** 2).mean()) for i in range(0, len(x) - n, n // 3))

def mix(*teile):  # (Ton, Stärke in dB gegenüber gleich laut, Beginn in s)
    m = max(len(x) + int(t * SR) for x, g, t in teile); y = np.zeros(m)
    for x, g, t in teile:
        a = int(t * SR); y[a:a + len(x)] += x / rms(x) * 10 ** (g / 20)
    return y

def laut(x):  # lauteste 0,4 s in LUFS, wie tools/messen/ton.gd
    e = subprocess.run(['ffmpeg', '-hide_banner', '-nostats', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-af', 'adelay=600,apad=pad_dur=0.6,ebur128', '-f', 'null', '-'],
                       input=x.astype('<f4').tobytes(), capture_output=True).stderr.decode()
    return max(float(v) for v in re.findall(r' M:\s*(-?[\d.]+)', e))

def save(ziel, name, x, lufs, raus=0.03):
    x = trim(x, 0.01); n = min(len(x), int(raus * SR)); x[-n:] *= np.linspace(1, 0, n) ** 1.5
    x *= 10 ** ((lufs - laut(x)) / 20); pk = np.abs(x).max()
    if pk > 0.86:  # Spitzen weich kappen, danach noch einmal auf Lautheit bringen
        for _ in range(3):
            x = np.where(np.abs(x) > 0.6, np.sign(x) * (0.6 + 0.26 * np.tanh((np.abs(x) - 0.6) / 0.26)), x)
            x *= 10 ** ((lufs - laut(x)) / 20)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-c:a', 'pcm_s16le', '-map_metadata', '-1', f'{ziel}/{name}.wav'], input=x.astype('<f4').tobytes(), check=True)
    print(f'{name:18s} {len(x) / SR * 1000:4.0f} ms  Spitze {20 * math.log10(np.abs(x).max()):5.1f} (ungekappt {20 * math.log10(pk):5.1f})  Lautheit {laut(x):6.1f}')
    return x

L = lambda f: trim(load(f))
def klang(x, ab, t20):  # Ausklang formen: ab Sekunde ab in t20 Sekunden um 20 dB leiser
    t = np.arange(len(x)) / SR; return x * 10 ** (-np.maximum(0, t - ab) / t20)
def tipp(f, v, an, haupt, vor):  # Aufnahme mit zwei Anschlägen (Kante, dann ganz): den zweiten näher heranholen
    x = speed(L(f), v); a = x[:int(an * SR)].copy(); k = int(.006 * SR); a[-k:] *= np.linspace(1, 0, k)
    b = x[int(haupt * SR):].copy(); b[:40] *= np.linspace(0, 1, 40); y = np.zeros(max(len(a), int(vor * SR) + len(b))); y[:len(a)] += a; y[int(vor * SR):int(vor * SR) + len(b)] += b
    return y
koerper = lambda f, v: klang(lp(speed(L(f), v), 900), .02, .08)  # derselbe Schlag viel tiefer und kurz
def spitze(*teile):  # wie mix, aber nach Spitze statt nach Lautheit (so waren die Explosionen gebaut)
    m = max(len(x) + int(t * SR) for x, g, t in teile); y = np.zeros(m)
    for x, g, t in teile: a = int(t * SR); y[a:a + len(x)] += x / np.abs(x).max() * 10 ** (g / 20)
    return y
sand = lambda f, v, hell: klang(lp(speed(L(G + f), v), hell), .08, .3)  # weicher Boden: langsamer und dumpfer als auf Erde
donner = cut(L(B + 'thunder_01'), 0, 2.6, 1.8)
haupt = lambda f, t, v: cut(speed(L(f), v), t / v, .3)  # nur der zweite, eigentliche Anschlag einer Aufnahme (t = sein Beginn bei Tempo 1)
def schlag(f, v=1.0):  # Aufnahme ab ihrem Anschlag, der Vorlauf ist weg: So treffen Schichten auf dieselbe Tausendstelsekunde
    x = L(f); x = x[max(0, np.argmax(np.abs(x) > np.abs(x).max() * .3) - 40):].copy(); x[:40] *= np.linspace(0, 1, 40)
    return speed(x, v)
def zug(dauer, von, hoch, bis, saat, gipfel=.5, q=2.0):  # Luftzug eines Schwungs: Rauschen durch ein Band, das hinauf- und wieder hinabwandert
    n = int(dauer * SR); t = np.arange(n) / n; x = np.random.default_rng(saat).standard_normal(n)
    mitte = np.where(t < gipfel, von * (hoch / von) ** (t / gipfel), hoch * (bis / hoch) ** ((t - gipfel) / (1 - gipfel)))
    y = np.empty(n); tief = band = 0.0
    for i in range(n): f = 2 * math.sin(math.pi * mitte[i] / SR); band += f * (x[i] - tief - band / q); tief += f * band; y[i] = band
    return y * np.sin(math.pi * t ** (math.log(.5) / math.log(gipfel))) ** 2
def saite(hz, t20, saat):  # gezupfte, stark gedämpfte Sehne (Karplus-Strong)
    n = int(SR / hz); ring = lp(np.random.default_rng(saat).standard_normal(n), 2500); ring = list(ring - ring.mean()); ab = .5 * 10 ** (-1 / (t20 * hz)); y = np.empty(int(t20 * 2 * SR))
    for i in range(len(y)): y[i] = ring[i % n]; ring[i % n] = ab * (ring[i % n] + ring[(i + 1) % n])
    return y
ruf = lambda f, v: hp(speed(L(J + f), v), 110)  # Stimme; v < 1: ein größerer Mann
def sturz(v, stoff):  # ein Körper fällt um: dumpfer Schlag, darüber Stoff
    return mix((lp(speed(L(A + 'slam_02'), v), 600), 0, 0), (lp(stoff, 4000), -7, .03))
def armbrust(v, abzug, holz, schaft):  # Abzug klickt, 12 ms später schlägt die Sehne auf, Holz knackt, der Schaft stößt dumpf nach; nichts schwingt
    return mix((klang(lp(hp(schlag(abzug), 900), 6500), .003, .015), -9, 0), (klang(hp(schlag(B+'hit_02', .8 * v), 110), .008, .05), 0, .012), (klang(lp(schlag(holz, v), 5000), .006, .04), -2, .012),
               (klang(lp(schlag(schaft, .75 * v), 800), .025, .1), -3, .013), (klang(lp(hp(speed(L(B+'air_03'), v), 700), 4500), .03, .08), -14, .02))
def rohr(von, bis, t20):  # Druckstoß aus dem Rohr: ein tiefer Ton, der in den ersten Hundertsteln absackt; übersteuert, damit ihn auch kleine Lautsprecher zeigen
    t = np.arange(int(t20 * 2.2 * SR)) / SR; f = bis + (von - bis) * np.exp(-t / .03)
    return np.tanh(4 * np.sin(2 * np.pi * np.cumsum(f) / SR) * 10 ** (-t / t20)) * np.minimum(t / .002, 1)
def rollen(von, v):  # Nachrollen: ein Stück Donner, langsamer, dumpf, weich dahinter
    x = lp(speed(cut(L(B+'thunder_01'), von, von + 1.3, 1.0), v), 450); return x * np.minimum(np.arange(len(x)) / (.15 * SR), 1) ** 2
def kanone(knall, v, bauch, bv, von, bis, donner_ab):  # harter Knall, tiefer Stoß, Rollen; ohne den zweiten Berg der Explosion, denn die folgt beim Einschlag
    return mix((klang(lp(schlag(knall, v), 6000), .02, .14), 0, 0), (rohr(von, bis, .26), -3, .001), (klang(lp(schlag(bauch, bv), 1400), .03, .22), -4, .004), (rollen(donner_ab, .82), -9, .12))
def tor(angel, von, v, qp, riegel, blatt, bv, eisen, ev):  # Riegel springt, die Angel knarrt, solange das Tor schwingt (0,45 s, wie GATE_SWING_SECONDS), dann schlägt das schwere Blatt an und das Eisen klirrt dumpf nach
    q = lp(hp(speed(cut(L(A + angel), von, von + .44 * v, .01), v), 150), 1600); q *= np.sin(np.pi * np.linspace(.06, .97, len(q))) ** .7
    return mix((klang(lp(schlag(riegel, .8), 5000), .02, .1), -7, 0), (q, qp, .015), (klang(lp(schlag(blatt, bv), 3500), .06, .3), 0, .43), (klang(lp(schlag(eisen, ev), 5000), .03, .22), -5, .435))
def kiste(v, riegel, angel, von, deckel, dv, eisen):  # Riegel schnappt, das Scharnier quietscht kurz und hoch (kleiner Deckel), dann klappt das Holz an, der Beschlag klirrt
    q = lp(hp(speed(cut(L(A + angel), von, von + .27 * v, .01), v), 300), 3200); q *= np.sin(np.pi * np.linspace(.08, .95, len(q)))
    r = klang(lp(schlag(riegel), 7000), .008, .05)
    return mix((r, -4, 0), (speed(r, 1.2), -9, .055), (q, -9, .08), (klang(lp(schlag(deckel, dv), 4000), .06, .25), 0, .36), (klang(lp(schlag(eisen, 1.25), 6500), .01, .09), -7, .363))
def handel(sack, sv, korn, muenzen, mv, bis):  # ein Sack plumpst hin, Körner rieseln, dann werden ein paar schwere Münzen hingezählt; oben gekappt, damit nichts klingelt
    return mix((klang(lp(schlag(sack, sv), 1600), .1, .35), 0, 0), (klang(lp(speed(L(korn), .6), 3000), .1, .4), -11, .04), (lp(hp(speed(cut(L(muenzen), 0, bis, .12), mv), 400), 5500), -3, .2))
def portal_anfang():  # Stoß eines riesigen Horns auf D (147 Hz, fast eine Oktave unter dem Ruf der Fähigkeit): drei Stimmen, beim Anschwellen heller; übrig bleiben die Teiltöne von portal_hum (umgebung.py)
    n = int(4.7 * SR); t = np.arange(n) / SR; g = np.random.default_rng(7); horn = np.zeros(n)
    zittern = lambda hz, st: st * np.interp(t, np.arange(0, 5, 1 / hz), g.standard_normal(int(5 * hz)))
    for cent, spaet in ((0, 0), (-4, .02), (3, .035)):
        s = np.maximum(t - spaet, 0); b = np.interp(s, (0, .02, .08, .8, 1.3, 1.8, 2.6, 3.3), (0, .5, .85, 1, .95, .55, .15, 0)) * (1 + zittern(7, .025))
        ph = 2 * np.pi * np.cumsum(146.83 * 2 ** ((cent + zittern(5, 3) - 60 * np.exp(-s / .04)) / 1200)) / SR; ph -= ph[int(.6 * SR)]  # bei 0,6 s ziehen alle drei gleich, vorher und nachher schweben sie gegeneinander
        for k in range(1, 17): horn += np.sin(k * ph) * (.7 if k == 1 else 1) * 10 ** (-(k - 1) * (6 - 4.3 * b) / 20) * b
    luft = lp(hp(g.standard_normal(n), 500), 2500) * np.interp(t, (0, .012, .06, .2, 1.35, 2.2), (0, 1, .8, .25, .4, 0))
    summen = sum(np.sin(2 * np.pi * 73.417 * (i + 1) * t + i) * 10 ** (db / 20) for i, db in enumerate((-2, 0, -7, -12))) * np.interp(t, (0, .7, 2.0, 2.8, 4.65), (0, 0, 1, .7, 0)) ** 2
    x = mix((horn, 0, 0), (luft, -20, 0), (summen, -13, 0))
    raum = g.standard_normal(int(1.3 * SR)) * 10 ** (-np.arange(int(1.3 * SR)) / (.45 * SR)); raum[:int(.018 * SR)] = 0; raum = lp(hp(raum, 150), 1500)
    m = n + len(raum); h = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(raum / np.sqrt((raum ** 2).sum()), m), m)[:n]
    return (x + .3 * h) * np.minimum((4.7 - t) / 1.0, 1) ** 2 * np.minimum(t / .004, 1)
def knarz(f, von, bis, v):  # Holz und Sehne unter Spannung: langsam, dumpf, zum Ende hin stärker
    x = lp(speed(cut(L(E + f), von, bis), v), 1700); return x * np.linspace(.25, 1, len(x))
T = {
 'place_stone_1': (-21, mix((lp(speed(L(A+'hit_02'), .78), 3200), 0, 0), (speed(L(E+'footstep08'), .72), -2, .003), (lp(cut(L(G+'StoneR2'), .02, .16), 2600), -13, .055))),
 'place_stone_2': (-21, mix((klang(lp(speed(L(A+'hit_01'), .66), 2800), .02, .11), 0, 0), (speed(L(E+'footstep07'), .72), -1, .003), (lp(cut(L(G+'StoneL3'), .03, .17), 2600), -13, .05))),
 'place_stone_3': (-21, mix((klang(lp(speed(cut(load(D+'item_stone_01'), .249, .45), .85), 3000), .05, .13), 0, 0), (speed(L(E+'footstep08'), .66), -2, .004), (lp(speed(L(A+'hit_02'), .7), 3000), -5, .002))),
 'place_wood_1': (-21, mix((lp(tipp(E+'bookPlace1', .92, .028, .032, .014), 4500), 0, 0), (cut(speed(L(A+'wooden_01'), .85), 0, .1), -6, .018))),
 'place_wood_2': (-21, mix((lp(tipp(E+'bookPlace2', .92, .03, .046, .016), 4500), 0, 0), (cut(speed(L(A+'pot_01'), .8), 0, .1), -7, .02))),
 'place_wood_3': (-21, mix((lp(tipp(E+'bookPlace3', .92, .02, .022, .014), 4500), 0, 0), (speed(L(B+'wood_hit_03'), .8), -7, .018))),
 'place_earth_1': (-21, mix((lp(speed(L(E+'footstep07'), .66), 1800), 0, 0), (lp(cut(speed(L(G+'SandL3'), .75), 0, .17), 2200), -7, .01))),
 'place_earth_2': (-21, mix((klang(lp(speed(L(E+'footstep08'), .62), 1800), .03, .13), 0, 0), (klang(lp(cut(speed(L(G+'SandR2'), .75), 0, .17), 2200), .03, .12), -7, .008))),
 'place_earth_3': (-21, mix((klang(lp(speed(cut(load(E+'footstep09'), .062, .22), .66), 1800), .04, .13), 0, 0), (lp(cut(speed(L(G+'SandR3'), .75), 0, .15), 2200), -7, .008))),
 'place_leaves_1': (-21, klang(mix((hp(cut(load(E+'cloth2'), .1, .33), 140), 0, 0), (lp(cut(load(A+'paper_02'), .17, .37), 5000), -4, 0)), .04, .15)),
 'place_leaves_2': (-21, klang(mix((hp(cut(load(E+'cloth4'), .068, .31), 140), 0, 0), (lp(cut(load(A+'paper_01'), .08, .28), 5000), -4, 0)), .04, .15)),
 'place_leaves_3': (-21, klang(mix((hp(cut(load(E+'cloth3'), .055, .3), 140), 0, 0), (lp(cut(load(A+'paper_02'), .3, .5), 5000), -4, 0)), .04, .15)),
 'hit_stone_1': (-21, mix((speed(L(A+'hit_02'), 1.05), 0, 0), (L(D+'item_stone_02'), -8, 0), (koerper(A+'hit_02', .5), -4, 0))),
 'hit_stone_2': (-21, mix((klang(speed(L(A+'hit_01'), .88), .02, .1), 0, 0), (klang(L(D+'item_stone_04'), .03, .08), -8, 0), (koerper(A+'hit_01', .45), -4, 0))),
 'hit_stone_3': (-21, mix((klang(L(A+'hit_01'), .03, .1), 0, 0), (koerper(E+'footstep08', .9), -7, 0))),
 # Karte: ausgewählt = ein Tipp, verstanden = zwei Holzschläge nach oben, Angriff = zwei Trommelschläge und eine Klinge
 'selected': (-27, klang(speed(L(D+'misc_01'), 1.1), .02, .06)),
 'order': (-21, mix((klang(lp(speed(cut(L(E+'chop'), .03, .18), .95), 5000), .02, .07), 0, 0), (klang(lp(speed(cut(L(E+'chop'), .03, .18), 1.27), 6000), .02, .07), 0, .095))),
 'order_attack': (-21, mix((klang(L(D+'misc_02'), .06, .1), 0, 0), (klang(speed(L(D+'misc_02'), 1.19), .06, .12), 1, .12), (klang(hp(L(D+'blade_02'), 900), .05, .12), -5, .13))),
 # Waffen: Klinge = Schwung, Klang, Körper; Faust und Keule = Klatschen auf Leder und Stoff; ins Leere = nur Luft
 'strike_1': (-19, mix((L(E+'knifeSlice'), 0, 0), (koerper(A+'hit_03', .8), -5, .19))),
 'strike_2': (-19, mix((klang(L(E+'knifeSlice2'), .06, .22), 0, 0), (koerper(A+'hit_04', .8), -5, .005))),
 'strike_3': (-19, mix((zug(.16, 700, 2600, 1200, 1), -4, 0), (klang(L(D+'blade_02'), .16, .2), 0, 0), (koerper(B+'hit_01', .8), -5, .13))),
 'strike_4': (-19, mix((zug(.14, 600, 2200, 1000, 2), -7, 0), (klang(lp(L(D+'blade_03'), 8000), .03, .13), 0, .06), (klang(lp(L(B+'metal_02'), 6000), .02, .1), -10, .075), (koerper(A+'hit_03', .7), -3, .07))),
 'punch_1': (-20, mix((zug(.09, 500, 1500, 900, 3), -9, 0), (klang(lp(speed(L(E+'bookClose'), .82), 3500), .04, .12), 0, .05), (koerper(A+'hit_04', .7), -3, .05))),
 'punch_2': (-20, mix((zug(.1, 450, 1400, 800, 4), -9, 0), (klang(lp(haupt(E+'bookPlace2', .0423, .78), 3000), .03, .1), 0, .055), (koerper(A+'hit_03', .65), -3, .055))),
 'punch_3': (-20, mix((zug(.085, 500, 1600, 900, 5), -9, 0), (klang(lp(cut(L(E+'dropLeather'), .09, .24), 3500), .03, .1), -1, .05), (koerper(B+'hit_01', .7), 0, .05))),
 'swing_1': (-24, zug(.21, 380, 1500, 450, 6)),
 'swing_2': (-24, zug(.24, 330, 1300, 400, 7, .55)),
 'swing_3': (-24, zug(.19, 420, 1700, 500, 8, .45)),
 'bow_draw_1': (-26, mix((knarz('creak3', 0, .19, .5), 0, 0), (cut(lp(L(E+'handleSmallLeather'), 3500), 0, .12), -8, .2))),
 'bow_draw_2': (-26, mix((knarz('creak1', .1, .25, .42), 0, 0), (cut(lp(L(E+'handleSmallLeather2'), 3500), 0, .12), -8, .2))),
 'bow_draw_3': (-26, mix((knarz('creak2', 0, .15, .42), 0, 0), (cut(lp(speed(L(E+'handleSmallLeather'), .85), 3500), 0, .14), -8, .18))),
 'bow_1': (-19, mix((saite(104, 0.13, 1), 0, 0), (speed(L(D+'wood_02'), 1.0), -4, 0), (klang(lp(hp(speed(L(B+'air_03'), 1.1), 900), 4500), .03, .12), -7, .01))),
 'bow_2': (-19, mix((saite(108, 0.12, 1), 0, 0), (speed(L(D+'wood_02'), 0.94), -4, 0), (klang(lp(hp(speed(L(B+'air_03'), 1.18), 900), 4500), .03, .12), -7, .01))),
 'bow_3': (-19, mix((saite(100, 0.14, 1), 0, 0), (speed(L(D+'wood_02'), 1.06), -4, 0), (klang(lp(hp(speed(L(B+'air_03'), 1.04), 900), 4500), .03, .12), -7, .01))),
 'crossbow_1': (-21, armbrust(1.0, A+'switch_02', E+'chop', D+'wood_03')),
 'crossbow_2': (-21, armbrust(.95, D+'lock_02', D+'wood_05', A+'hit_04')),
 'crossbow_3': (-21, armbrust(1.05, A+'switch_01', B+'wood_04', B+'hit_01')),
 'arrow_hit_1': (-21, mix((klang(speed(L(E+'chop'), 1.3), .015, .05), 0, 0), (lp(speed(L(D+'wood_03'), 1.1), 900), -3, .002))),
 'arrow_hit_2': (-21, mix((klang(speed(L(B+'wood_04'), 1.0), .015, .05), 0, 0), (lp(speed(L(D+'wood_05'), .95), 900), -2, .002))),
 'arrow_hit_3': (-21, mix((klang(speed(L(E+'chop'), 1.5), .015, .05), 0, 0), (lp(speed(L(D+'wood_03'), .95), 900), -3, .002), (klang(L(D+'wood_01'), .01, .04), -8, 0))),
 'rocket_1': (-14, mix((L(B+'air_02'), 0, 0), (L(C+'cannon_03'), -2, 0))),
 'rocket_2': (-14, mix((speed(L(B+'air_02'), .88), 0, 0), (L(C+'cannon_05'), -1, 0))),
 'rocket_3': (-14, mix((klang(lp(cut(L(B+'air_01'), .3, 1.4, .5), 9000), .15, .7), 0, 0), (speed(L(C+'cannon_03'), .88), -1, 0), (lp(L(C+'bang_05'), 1500), -4, 0))),
 'cannon_1': (-18, kanone(C+'bang_02', .78, C+'cannon_02', .65, 160, 66, .75)),
 'cannon_2': (-18, kanone(C+'cannon_05', .72, C+'bang_09', .62, 145, 61, 1.05)),
 'cannon_3': (-18, kanone(C+'bang_05', .8, C+'bang_01', .7, 170, 71, 1.3)),
 # Stimmen: ein Treffer tut weh, ein Tod endet mit dem Fall des Körpers
 'pain_1': (-19, ruf('3grunt1', .86)),
 'pain_2': (-19, ruf('3grunt4', .9)),
 'pain_3': (-19, ruf('3grunt5', .82)),
 'pain_4': (-19, ruf('1yell9', .85)),
 'unit_died_1': (-18, mix((lp(L(A+'hit_03'), 2500), -5, 0), (ruf('1yell7', .85), 0, .015), (sturz(.85, cut(L(E+'cloth1'), 0, .3)), -3, .42))),
 'unit_died_2': (-18, mix((lp(L(A+'hit_04'), 2500), -5, 0), (ruf('yell3', .88), 0, .015), (sturz(.95, cut(L(E+'cloth2'), 0, .24)), -3, .56))),
 'unit_died_3': (-18, mix((lp(L(B+'hit_01'), 2500), -5, 0), (klang(ruf('3grunt6', .84), .5, .35), 0, .015), (sturz(.78, cut(L(E+'dropLeather'), 0, .24)), -3, .5))),
 'unit_died_4': (-18, mix((lp(speed(L(A+'hit_03'), .9), 2500), -5, 0), (ruf('yell8', .92), 0, .015), (sturz(.9, cut(L(E+'cloth3'), 0, .3)), -3, .6))),
 'player_pain_1': (-19, ruf('yell12', .92)),
 'player_pain_2': (-19, ruf('yell13', .92)),
 'player_pain_3': (-19, ruf('1yell10', .92)),
 'player_pain_4': (-19, ruf('1yell14', .92)),
 'player_died_1': (-16, mix((lp(L(A+'slam_02'), 2500), -2, 0), (ruf('1yell3', .92), 0, .02), (sturz(0.66, cut(L(E+'cloth1'), 0, .42)), 0, 0.6))),
 'player_died_2': (-16, mix((lp(L(A+'slam_02'), 2500), -2, 0), (ruf('3yell11', .92), 0, .02), (sturz(0.7, cut(L(E+'cloth1'), 0, .42)), 0, 0.8))),
 'player_died_3': (-16, mix((lp(L(A+'slam_02'), 2500), -2, 0), (ruf('2yell2', .92), 0, .02), (sturz(0.62, cut(L(E+'cloth1'), 0, .42)), 0, 0.6))),
 'player_died_4': (-16, mix((lp(L(A+'slam_02'), 2500), -2, 0), (ruf('3yell5', .92), 0, .02), (sturz(0.68, cut(L(E+'cloth1'), 0, .42)), 0, 0.6))),
 # Bewegung: Springen = Stoff und Abstoßen, Landen = Bauch und Stoff, tiefer Fall = Bauch, Leder, Boden
 'jump_1': (-25, mix((klang(hp(cut(L(E+'cloth4'), 0, .2), 200), .05, .14), 0, 0), (lp(cut(speed(L(G+'SandL3'), 1.1), 0, .12), 2500), -3, 0))),
 'jump_2': (-25, mix((klang(hp(cut(L(E+'cloth2'), 0, .2), 200), .05, .14), 0, 0), (lp(cut(speed(L(G+'SandR2'), 1.1), 0, .12), 2500), -3, 0))),
 'jump_3': (-25, mix((klang(hp(speed(L(E+'handleSmallLeather'), .8), 200), .06, .14), 0, 0), (lp(cut(speed(L(G+'SandR3'), 1.1), 0, .12), 2500), -3, 0))),
 'land_1': (-21, mix((lp(speed(L(E+'footstep06'), .6), 700), 0, 0), (klang(lp(cut(L(E+'cloth2'), 0, .24), 3500), .04, .14), -5, .004))),
 'land_2': (-21, mix((lp(speed(L(E+'footstep09'), .6), 700), 0, 0), (klang(lp(cut(L(E+'cloth3'), 0, .24), 3500), .04, .14), -5, .004))),
 'land_3': (-21, mix((lp(speed(L(E+'footstep05'), .62), 700), 0, 0), (klang(lp(cut(L(E+'cloth4'), 0, .24), 3500), .04, .14), -5, .004))),
 'land_hard_1': (-17, mix((lp(speed(L(A+'slam_02'), .9), 900), 0, 0), (lp(cut(L(E+'cloth1'), 0, .3), 4000), -6, .01), (lp(cut(speed(L(G+'SandL1'), .8), 0, .2), 3000), -8, .005))),
 'land_hard_2': (-17, mix((lp(speed(L(B+'wood_hit_01'), .75), 900), 0, 0), (lp(cut(L(E+'cloth2'), 0, .24), 4000), -6, .01), (lp(cut(speed(L(G+'SandR1'), .8), 0, .2), 3000), -8, .005))),
 'land_hard_3': (-17, mix((lp(speed(L(A+'slam_03'), .85), 900), 0, 0), (lp(cut(L(E+'dropLeather'), 0, .24), 4000), -5, .01), (lp(cut(speed(L(G+'SandL2'), .8), 0, .2), 3000), -8, .005))),
 # Rucksack und Fenster: Leder für Gegenstände, Papier für Bücher und Pläne, Pergament für die Karte
 'pickup_1': (-26, mix((klang(lp(speed(L(F+'drop_003'), .95), 2500), .01, .05), 0, 0), (klang(L(E+'handleSmallLeather2'), .05, .08), -5, 0))),
 'pickup_2': (-26, mix((klang(lp(speed(L(F+'drop_002'), 1.05), 2500), .01, .05), 0, 0), (klang(L(E+'handleSmallLeather'), .05, .08), -5, 0))),
 'pickup_3': (-26, mix((klang(lp(speed(L(F+'drop_003'), 1.12), 2500), .01, .05), 0, 0), (klang(speed(L(E+'handleSmallLeather2'), 1.15), .05, .08), -5, 0))),
 'item_take_1': (-25, mix((klang(speed(L(E+'handleSmallLeather'), 1.25), .05, .08), 0, 0), (klang(L(A+'switch_01'), .01, .03), -5, .03))),
 'item_take_2': (-25, mix((klang(speed(L(E+'handleSmallLeather2'), 1.1), .06, .08), 0, 0), (klang(speed(L(A+'switch_01'), 1.1), .01, .03), -5, .035))),
 'item_take_3': (-25, mix((klang(speed(cut(L(E+'cloth4'), .05, .2), 1.2), .05, .08), 0, 0), (klang(speed(L(A+'switch_01'), .94), .01, .03), -5, .03))),
 'item_put_1': (-24, mix((klang(lp(haupt(E+'bookPlace1', .0294, .95), 1800), .02, .06), 0, 0), (klang(L(E+'handleSmallLeather'), .05, .08), -7, 0))),
 'item_put_2': (-24, mix((klang(lp(haupt(E+'bookPlace3', .0202, .88), 1800), .02, .06), 0, 0), (klang(L(E+'handleSmallLeather2'), .05, .08), -7, 0))),
 'item_put_3': (-24, mix((klang(lp(haupt(E+'bookPlace2', .0423, .92), 1800), .02, .06), 0, 0), (klang(cut(L(E+'cloth4'), .05, .2), .05, .08), -7, 0))),
 'armor_1': (-19, mix((lp(cut(L(E+'clothBelt2'), 0, .42), 7000), 0, 0), (lp(L(E+'metalLatch'), 6000), -1, .3))),
 'armor_2': (-19, mix((lp(cut(L(D+'chain_02'), 0, .3), 7000), -5, 0), (cut(L(E+'cloth1'), 0, .42), 0, 0), (lp(speed(L(E+'metalLatch'), .9), 6000), -2, .28))),
 'hotbar_1': (-29, klang(lp(L(A+'switch_01'), 4000), .008, .03)),
 'hotbar_2': (-29, klang(lp(speed(L(A+'switch_01'), 1.1), 4000), .008, .03)),
 'hotbar_3': (-29, klang(lp(speed(L(A+'switch_01'), .92), 4000), .008, .03)),
 'bag_open': (-22, mix((lp(speed(L(E+'beltHandle2'), 1.15), 5000), -7, 0), (hp(cut(L(E+'cloth3'), 0, .3), 120), 0, .06), (L(E+'handleSmallLeather'), -3, .1))),
 'bag_close': (-22, mix((hp(cut(L(E+'cloth2'), 0, .24), 120), 0, 0), (lp(speed(L(E+'dropLeather'), 1.1), 2500), -2, .07), (lp(L(E+'metalLatch'), 4500), -14, .2))),
 'book_open': (-22, mix((L(E+'bookOpen'), 0, 0), (cut(speed(L(E+'bookFlip2'), 1.05), .0, .33), -2, .05))),
 'book_close': (-22, mix((klang(speed(L(E+'bookFlip3'), 1.1), .1, .1), -4, 0), (lp(speed(L(E+'bookClose'), .9), 2500), 0, .11))),
 'map_open': (-22, mix((lp(speed(cut(L(D+'book_04'), .05, .75, .2), 1.05), 8000), 0, 0), (lp(cut(L(A+'paper_02'), .1, .5, .15), 6000), -5, .15), (lp(L(E+'bookOpen'), 1500), -4, .55))),
 'map_close': (-22, mix((lp(cut(L(A+'paper_04'), 0, .28, .08), 8000), 0, 0), (lp(speed(L(E+'bookClose'), .8), 1800), -2, .25))),
 # Antworten: geht nicht = zwei dumpfe Klopfer abwärts (das Gegenstück zu order), nicht bereit = ein dumpfer Schlag, Auswahl aufgehoben = selected, nur tiefer
 'denied': (-24, mix((klang(lp(haupt(E+'bookPlace3', .0202, .8), 1200), .02, .06), 0, 0), (klang(lp(haupt(E+'bookPlace3', .0202, .62), 1100), .025, .08), 1, .11))),
 'not_ready': (-24, mix((klang(lp(haupt(E+'bookPlace2', .0423, .7), 1100), .02, .07), 0, 0), (klang(lp(speed(L(D+'misc_02'), 1.25), 900), .03, .09), -5, 0))),
 'unselected': (-28, klang(speed(L(D+'misc_01'), .78), .02, .06)),
 # Dorf: Ofen = Flamme und Zange, Mühle = Knarren, Balken und Korn, Werkbank = zwei Handgriffe
 'furnace_1': (-19, mix((klang(L(D+'spell_fire_06'), .15, .5), 0, 0), (klang(lp(L(A+'metal_01'), 5000), .02, .12), -8, .06))),
 'furnace_2': (-19, mix((klang(cut(L(D+'spell_fire_04'), 0, .9, .3), .2, .5), 0, 0), (klang(lp(L(A+'metal_04'), 5000), .02, .12), -8, .1))),
 'furnace_3': (-19, mix((klang(cut(L(D+'spell_fire_03'), .1, 1.0, .3), .25, .5), 0, 0), (klang(lp(L(A+'metal_07'), 5000), .02, .12), -8, .14))),
 'mill_1': (-18, mix((lp(speed(L(E+'creak2'), .85), 4000), 0, 0), (lp(cut(speed(L(G+'SandL1'), .5), 0, .5, .2), 2500), -5, 0), (lp(speed(L(B+'wood_hit_02'), .8), 700), -3, .5))),
 'mill_2': (-18, mix((lp(speed(L(E+'creak1'), .8), 4000), 0, 0), (lp(cut(speed(L(G+'SandR1'), .5), 0, .5, .2), 2500), -5, 0), (lp(speed(L(B+'wood_hit_01'), .85), 700), -3, .42))),
 'mill_3': (-18, mix((lp(speed(L(E+'creak3'), .7), 4000), 0, 0), (lp(speed(cut(L(E+'creak1'), .22, .5), .75), 4000), -1, .3), (lp(cut(speed(L(G+'SandL2'), .5), 0, .5, .2), 2500), -5, 0), (lp(speed(L(B+'wood_hit_02'), .72), 700), -3, .45))),
 'craft_1': (-19, mix((L(D+'wood_03'), 0, 0), (speed(L(D+'wood_03'), 1.15), 0, .14), (klang(lp(L(A+'tools_02'), 6500), .05, .12), -9, .14))),
 'craft_2': (-19, mix((speed(L(D+'wood_05'), 1.05), 0, 0), (speed(L(B+'wood_hit_03'), 1.05), 0, .15), (klang(lp(L(A+'tools_04'), 6500), .1, .2), -9, 0))),
 'craft_3': (-19, mix((speed(L(D+'wood_03'), .92), 0, 0), (speed(L(D+'wood_05'), 1.12), 0, .13), (klang(lp(cut(L(A+'tools_03'), 0, .3), 6500), .08, .16), -9, .1))),
 'convert': (-17, mix((klang(speed(L(A+'glass_02'), .75), .1, .4), 0, 0), (klang(speed(L(A+'glass_04'), .6), .05, .5), -8, .09), (lp(L(D+'spell_02'), 5000), -4, 0))),
 'break_leaves_1': (-19, mix((klang(lp(L(A+'noise_01'), 8000), .08, .2), 0, 0), (hp(cut(L(E+'cloth4'), 0, .28), 200), -3, 0))),
 'break_leaves_2': (-19, mix((klang(lp(L(A+'noise_02'), 8000), .08, .22), 0, 0), (klang(speed(L(D+'wood_01'), 1.1), .01, .05), -5, .03), (hp(cut(L(E+'cloth2'), 0, .24), 200), -4, 0))),
 'break_leaves_3': (-19, mix((klang(lp(cut(L(A+'paper_04'), 0, .34), 8000), .1, .2), 0, 0), (hp(cut(L(E+'cloth3'), 0, .28), 200), -3, 0), (klang(speed(L(D+'wood_02'), 1.2), .01, .05), -6, .05))),
 # Tor, Kiste der Räuber, Markt, Portal
 'gate_1': (-20, tor('door_01', .80, .62, -8, A+'metal_06', A+'door_close_03', .62, A+'metal_08', .85)),
 'gate_2': (-20, tor('door_02', .95, .56, -10, A+'metal_09', A+'door_close_04', .60, A+'metal_06', .62)),
 'gate_3': (-20, tor('door_01', .12, .55, -8, B+'metal_06', B+'door_03', .72, A+'metal_09', .75)),
 'chest_1': (-20, kiste(1.05, E+'metalLatch', 'door_02', .55, A+'wooded_box_open', .9, A+'metal_06')),
 'chest_2': (-20, kiste(1.15, D+'lock_03', 'door_01', .85, A+'wooded_box_open', .82, B+'metal_06')),
 'chest_3': (-20, kiste(.98, E+'metalLatch', 'door_01', .05, A+'wooded_box_open', .97, A+'metal_09')),
 'trade_1': (-22, handel(E+'dropLeather', .72, G+'SandL1', D+'item_coins_02', .84, .5)),
 'trade_2': (-22, handel(E+'cloth3', .8, G+'SandR2', D+'item_coins_03', .74, .42)),
 'trade_3': (-22, handel(E+'cloth1', .85, G+'SandL3', D+'item_coins_01', .78, .31)),
 'portal_start': (-16, portal_anfang()),
 # Sand und Schnee: dieselben Schritte wie auf Erde, nur weicher und länger (Sand), dumpf und knirschend (Schnee)
 'step_sand_1': (-20, sand('SandL1', .8, 5000)),
 'step_sand_2': (-20, sand('SandR1', .8, 5000)),
 'step_sand_3': (-20, sand('SandL2', .76, 5000)),
 'step_sand_4': (-20, sand('SandR2', .8, 5000)),
 'step_sand_5': (-20, sand('SandL3', .84, 5000)),
 'step_sand_6': (-20, sand('SandR3', .84, 5000)),
 'hit_sand_1': (-20, mix((sand('SandL1', .7, 4500), 0, 0), (koerper(E+'footstep04', .8), -9, 0))),
 'hit_sand_2': (-20, mix((sand('SandR1', .7, 4500), 0, 0), (koerper(E+'footstep05', .8), -9, 0))),
 'hit_sand_3': (-20, mix((sand('SandL2', .66, 4500), 0, 0), (koerper(E+'footstep06', .8), -9, 0))),
 'break_sand_1': (-19, mix((sand('SandL1', .75, 5000), 0, 0), (sand('SandL2', .6, 3500), -2, .12))),
 'break_sand_2': (-19, mix((sand('SandR1', .75, 5000), 0, 0), (sand('SandR2', .62, 3500), -2, .12))),
 'place_sand_1': (-21, mix((cut(sand('SandL3', .7, 3000), 0, .22, .1), 0, 0), (lp(speed(L(E+'footstep07'), .6), 700), -6, 0))),
 'place_sand_2': (-21, mix((cut(sand('SandR2', .7, 3000), 0, .22, .1), 0, 0), (lp(speed(L(E+'footstep08'), .6), 700), -6, 0))),
 'place_sand_3': (-21, mix((cut(sand('SandR3', .68, 3000), 0, .22, .1), 0, 0), (lp(speed(L(E+'footstep09'), .6), 700), -6, 0))),
 'step_snow_1': (-20, lp(speed(L(G+'SandL1'), .85), 4000)),
 'step_snow_2': (-20, lp(speed(L(G+'SandR1'), .85), 4000)),
 'step_snow_3': (-20, lp(speed(L(G+'SandL2'), .85), 4000)),
 'step_snow_4': (-20, lp(speed(L(G+'SandR2'), .85), 4000)),
 # Wasser: waten, und es läuft in eine Grube nach
 'step_water_1': (-20, L(B+'footstep_wet_01')),
 'step_water_2': (-20, L(B+'footstep_wet_02')),
 'step_water_3': (-20, L(B+'footstep_wet_03')),
 'splash_1': (-20, L(A+'splash_01')),
 'splash_2': (-20, L(A+'splash_02')),
 # Glas: antippen, zerspringen, einsetzen (der Holzrahmen sitzt, die Scheibe klirrt leise mit)
 'hit_glass_1': (-21, klang(lp(speed(L(B+'glass_01'), .95), 6500), .03, .12)),
 'hit_glass_2': (-21, klang(lp(speed(L(B+'glass_04'), .8), 6500), .03, .12)),
 'hit_glass_3': (-21, klang(lp(speed(L(A+'glass_02'), 1.05), 6500), .04, .12)),
 'break_glass_1': (-19, mix((lp(cut(L(A+'glass_04'), 0, .7, .25), 9000), 0, 0), (lp(cut(L(B+'glass_03'), 0, .5, .2), 8000), -4, .05), (koerper(B+'glass_03', .6), -8, 0))),
 'break_glass_2': (-19, mix((lp(cut(L(A+'glass_05'), 0, .7, .25), 9000), 0, 0), (lp(cut(L(B+'glass_02'), 0, .5, .2), 8000), -4, .06), (koerper(B+'glass_02', .6), -8, 0))),
 'break_glass_3': (-19, mix((lp(L(A+'glass_03'), 9000), 0, 0), (lp(cut(L(B+'glass_05'), 0, .5, .2), 8000), -4, .05))),
 'place_glass_1': (-21, mix((lp(tipp(E+'bookPlace1', .92, .028, .032, .014), 4500), 0, 0), (cut(speed(L(B+'glass_04'), .9), 0, .14, .06), -8, .016))),
 'place_glass_2': (-21, mix((lp(tipp(E+'bookPlace2', .92, .03, .046, .016), 4500), 0, 0), (cut(speed(L(B+'glass_01'), .85), 0, .14, .06), -8, .02))),
 'place_glass_3': (-21, mix((lp(tipp(E+'bookPlace3', .92, .02, .022, .014), 4500), 0, 0), (cut(speed(L(A+'glass_02'), .9), 0, .16, .07), -8, .018))),
 'explosion_2': (-18.2, spitze((L(C+'bang_03'), 0, 0), (L(C+'cannon_04'), -6, .02), (donner, -5, .05))),
}
z = sys.argv[1]; os.makedirs(z, exist_ok=True)
for n, (l, x) in T.items():
    if not sys.argv[2:] or n in sys.argv[2:]: save(z, n, x, l, 1.2 if n.startswith('explosion') else 0.3 if n.startswith(('rocket', 'cannon')) else 0.5 if n == 'portal_start' else 0.03)
