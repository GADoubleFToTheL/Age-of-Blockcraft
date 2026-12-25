"""Endgültiger Entwurf in numpy, Zahl für Zahl dieselbe Welt wie karte/probe/scripts/land_generator.gd (gleiche Unter-Zufälle, freie Dorfplätze)."""
import numpy as np, math
from rauschen import fbm
import land2
from land2 import sm, P, WATER
def ghash(text):
    h = 5381
    for c in text: h = ((h << 5) + h + ord(c)) & 0xffffffff
    return h
def sub(seed, part): return ghash(f"{seed} {part}") & 0x7fffffff
def enemy(seed, n=0):
    k = (sub(seed, 'enemy') + n * 5) % 16; a = math.tau * k / 16
    return round(math.sin(a) * 160), round(-math.cos(a) * 160)
def world(seed, X, Z, p=P, sites=None):
    names = dict(hills=('hills', 4), climate=('climate', 2), mountains=('mount', 2), lakes=('lake', 2), edge=('edge', 1))
    v = {n: fbm(sub(seed, n), X, Z, p[k], o) for n, (k, o) in names.items()}
    h, c, m, l, e = (v[n] for n in names)
    away = np.ones(h.shape)
    for sx, sz in (sites if sites is not None else [(0, 0), enemy(seed)]): away = np.minimum(away, sm(24, 96, np.hypot(X - sx, Z - sz)))
    mnt = sm(*p['mnt'], m) * away; T = c - p['chill'] * mnt
    warm = sm(*p['warm'], T); cold = 1 - sm(p['cool'][1], p['cool'][0], T); mild = 1 - cold - warm
    y = cold * (6 + 18 * h) + mild * (3 + 10 * h) + warm * (4 + 8 * h) + mnt * p['peak'] * (0.8 + 0.8 * h)
    y = np.where(mnt < 0.35, y + (WATER - 3.0 - y) * sm(*p['basin'], l) * away * (1 - sm(0.05, 0.35, mnt)), y)
    y = np.where(y > 26, 26 + 18 * (1 - np.exp((26 - y) / 18)), y)
    H = np.floor(np.abs(y) + 0.5).astype(int) * np.sign(y).astype(int); land = np.zeros(H.shape, int)  # roundi: halbe weg von null
    land[cold + e * 0.12 > 0.5] = 1; land[warm + e * 0.12 > 0.5] = 2
    land[y + e * 3 > 15] = 5; land[y + e * 3 > 20] = 3
    return H, land, dict(e=e, y=y, mnt=mnt, l=l)
if __name__ == '__main__':
    print('hash', ghash('trees') == 275929320, ghash('12345 trees') == 2974389127)
    r = np.arange(-600, 600, 10); X, Z = np.meshgrid(r, r); D = np.hypot(X, Z); rows = []; S = []
    for s in range(1, 21):
        H, land, d = world(s, X, Z); g = np.where(H < WATER, 4, land)
        rows.append([D[g == k].min() if (g == k).any() else 9999 for k in (4, 1, 2, 5, 3)]); S.append([100 * np.mean(g == k) for k in range(6)])
        q = np.arange(-300, 300, 1); 
        print(s, 'See Wald Sand Fels Schnee ab', [int(v) for v in rows[-1]], 'Anteile Wiese Wald Sand Schnee Wasser Fels', [round(float(v), 1) for v in S[-1]], 'Höhe', H.min(), H.max(), flush=True)
    R = np.array(rows); S = np.array(S)
    print('Median Entfernung', np.median(R, 0).astype(int), 'größte', R.max(0).astype(int)); print('Anteile min', S.min(0).round(1), 'max', S.max(0).round(1), 'Mittel', S.mean(0).round(1))
