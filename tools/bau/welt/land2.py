"""Entwurf 2: eine Wärme-Achse (Nadelwald - Wiese - Sand), Berge kühlen, Fels zwischen Wald und Schnee."""
import numpy as np, sys, time, zlib
from rauschen import fbm
WATER = -5
def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
P = dict(hills=1/128, climate=1/360, mount=1/340, lake=1/170, edge=1/9,
         meadow=(3.0, 10.0), forest=(6.0, 18.0), sand=(4.0, 8.0), peak=26.0, chill=0.55,
         warm=(0.10, 0.26), cool=(-0.06, -0.22), mnt=(0.12, 0.50), basin=(0.30, 0.56), rock=15.0, snow=20.0, cap=26.0, room=18.0)
def sub(seed, name): return zlib.crc32(f"{seed} {name}".encode()) & 0x7fffffff
def world(seed, X, Z, p=P, full=False):
    h = fbm(sub(seed, 'hills'), X, Z, p['hills'], 4)
    c = fbm(sub(seed, 'climate'), X, Z, p['climate'], 2)
    m = fbm(sub(seed, 'mount'), X, Z, p['mount'], 2)
    l = fbm(sub(seed, 'lake'), X, Z, p['lake'], 2)
    e = fbm(sub(seed, 'edge'), X, Z, p['edge'], 1)
    mnt = sm(*p['mnt'], m); T = c - p['chill'] * mnt
    sand = sm(*p['warm'], T); forest = 1 - sm(p['cool'][1], p['cool'][0], T)
    meadow = 1 - sand - forest
    base = meadow * p['meadow'][0] + forest * p['forest'][0] + sand * p['sand'][0]
    amp = meadow * p['meadow'][1] + forest * p['forest'][1] + sand * p['sand'][1]
    y = base + amp * h + mnt * p['peak'] * (0.8 + 0.8 * h)
    basin = sm(*p['basin'], l) * (1 - sm(0.05, 0.35, mnt))
    y = y + (WATER - 3.0 - y) * basin
    y = np.where(y > p['cap'], p['cap'] + p['room'] * (1 - np.exp(-(y - p['cap']) / p['room'])), y)
    H = np.rint(y).astype(int); land = np.zeros(H.shape, int); j = e * 0.12
    land[forest + j > 0.5] = 1; land[sand + j > 0.5] = 2
    land[y + e * 3 > p['rock']] = 5; land[y + e * 3 > p['snow']] = 3
    return H, land, dict(y=y, T=T, mnt=mnt, l=l, h=h, e=e, forest=forest, sand=sand)
COL = np.array([[112, 168, 78], [84, 104, 58], [222, 200, 146], [226, 234, 240], [82, 134, 160], [150, 145, 139]], float)
def picture(H, land, step, light=0.10):
    img = COL[land].copy(); wet = H < WATER; img[wet] = COL[4]; img[(H == WATER) | ((H == WATER + 1) & (land != 1))] = COL[2]
    gz, gx = np.gradient(np.where(wet, WATER - 1, H).astype(float), step)
    shade = 1 + np.clip((-gx - gz) * light * 5, -0.45, 0.35); img *= shade[..., None]; img *= (0.9 + 0.006 * np.clip(H, -10, 40))[..., None]
    return np.clip(img, 0, 255).astype(np.uint8), wet
def share(H, land):
    g = np.where(H < WATER, 4, land); return [round(float(100 * np.mean(g == k)), 1) for k in range(6)]
if __name__ == '__main__':
    from PIL import Image, ImageDraw
    seeds = range(1, 21); r = np.arange(-600, 600, 16); X, Z = np.meshgrid(r, r); S = []
    print('Wiese Wald Sand Schnee Wasser Fels | Höhe')
    for s in seeds:
        H, land, d = world(s, X, Z); S.append(share(H, land)); print(s, S[-1], H.min(), H.max(), flush=True)
    S = np.array(S); print('Mittel', S.mean(0).round(1), 'min', S.min(0), 'max', S.max(0))
