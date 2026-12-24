# Mischt Töne aus den CC0-Aufnahmen in tools/vorrat/: schneiden, langsamer abspielen (tiefer), filtern, schichten, gleich laut machen.
# Aufruf: python3 tools/klang/mischen.py <zielordner> [ton …]   (schreibt .wav, danach nach assets/sounds/ kopieren und in quellen.txt eintragen)
# T unten ist das Rezept: je Ton die Lautheit der Datei und die Schichten (Aufnahme, Stärke in dB, Beginn in Sekunden).
import subprocess, sys, os, re, math, tempfile, zipfile, numpy as np
SR = 44100
VORRAT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'vorrat')
_ablage = tempfile.TemporaryDirectory(prefix='klang_')  # verschwindet am Ende von selbst
X = _ablage.name + '/'
for paket in ('rubberduck_100-cc0-sfx', 'rubberduck_100-cc0-sfx-2', 'rubberduck_25-bang-firework', 'rubberduck_80-cc0-rpg-sfx', 'kenney_rpg-sounds', 'fantozzi_schritte'):
    zipfile.ZipFile(f'{VORRAT}/{paket}.zip').extractall(X + paket)
A, B, C, D, E, G = (X + p for p in ('rubberduck_100-cc0-sfx/', 'rubberduck_100-cc0-sfx-2/sfx100v2_', 'rubberduck_25-bang-firework/', 'rubberduck_80-cc0-rpg-sfx/', 'kenney_rpg-sounds/OGG/', 'fantozzi_schritte/Fantozzi-'))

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
donner = cut(L(B + 'thunder_01'), 0, 2.6, 1.8)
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
 'explosion_2': (-18.2, spitze((L(C+'bang_03'), 0, 0), (L(C+'cannon_04'), -6, .02), (donner, -5, .05))),
}
z = sys.argv[1]; os.makedirs(z, exist_ok=True)
for n, (l, x) in T.items():
    if not sys.argv[2:] or n in sys.argv[2:]: save(z, n, x, l, 1.2 if n.startswith('explosion') else 0.03)
