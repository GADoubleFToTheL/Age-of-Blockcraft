"""FastNoiseLite (OpenSimplex2S 2D, FBM) wie in Godot, mit numpy. Nur zum Entwerfen der Karten."""
import numpy as np
W = [7.5 + 15 * k for k in range(24)]
# Reihenfolge der Richtungen wie in FastNoiseLite (x, y)
a = np.array([[0.130526192220052, 0.99144486137381], [0.38268343236509, 0.923879532511287], [0.608761429008721, 0.793353340291235], [0.793353340291235, 0.608761429008721],
 [0.923879532511287, 0.38268343236509], [0.99144486137381, 0.130526192220051], [0.99144486137381, -0.130526192220051], [0.923879532511287, -0.38268343236509],
 [0.793353340291235, -0.60876142900872], [0.608761429008721, -0.793353340291235], [0.38268343236509, -0.923879532511287], [0.130526192220052, -0.99144486137381],
 [-0.130526192220052, -0.99144486137381], [-0.38268343236509, -0.923879532511287], [-0.608761429008721, -0.793353340291235], [-0.793353340291235, -0.608761429008721],
 [-0.923879532511287, -0.38268343236509], [-0.99144486137381, -0.130526192220052], [-0.99144486137381, 0.130526192220051], [-0.923879532511287, 0.38268343236509],
 [-0.793353340291235, 0.608761429008721], [-0.608761429008721, 0.793353340291235], [-0.38268343236509, 0.923879532511287], [-0.130526192220052, 0.99144486137381]])
b = np.array([[0.38268343236509, 0.923879532511287], [0.923879532511287, 0.38268343236509], [0.923879532511287, -0.38268343236509], [0.38268343236509, -0.923879532511287],
 [-0.38268343236509, -0.923879532511287], [-0.923879532511287, -0.38268343236509], [-0.923879532511287, 0.38268343236509], [-0.38268343236509, 0.923879532511287]])
GRAD = np.concatenate([np.tile(a, (5, 1)), b]).astype(np.float32)
PX, PY = 501125321, 1136930381
S3 = np.float32(1.7320508075688772); G2 = np.float32((3 - 1.7320508075688772) / 6); F2 = np.float32(0.5 * (1.7320508075688772 - 1))

def _grad(seed, i, j, x, y):
    h = (np.int64(seed) ^ i ^ j) & 0xffffffff
    h = (h * 0x27d4eb2d) & 0xffffffff
    s = np.where(h >= 2**31, h - 2**32, h)
    s = s ^ (s >> 15)
    k = (s & 254) >> 1
    g = GRAD[k]
    return x * g[..., 0] + y * g[..., 1]

def _wrap(v): return v & 0xffffffff

def single(seed, x, y):
    i = np.floor(x).astype(np.int64); j = np.floor(y).astype(np.int64)
    xi = (x - i).astype(np.float32); yi = (y - j).astype(np.float32)
    i = _wrap(i * PX); j = _wrap(j * PY); i1 = _wrap(i + PX); j1 = _wrap(j + PY)
    t = (xi + yi) * G2; x0 = xi - t; y0 = yi - t
    def kern(a): return np.where(a > 0, (a * a) * (a * a), 0)
    a0 = 2 / 3 - x0 * x0 - y0 * y0
    v = (a0 * a0) * (a0 * a0) * _grad(seed, i, j, x0, y0)
    a1 = (2 * (1 - 2 * G2) * (1 / G2 - 2)) * t + (-2 * (1 - 2 * G2) * (1 - 2 * G2) + a0)
    x1 = x0 - (1 - 2 * G2); y1 = y0 - (1 - 2 * G2)
    v = v + (a1 * a1) * (a1 * a1) * _grad(seed, i1, j1, x1, y1)
    q = xi - yi; big = t > G2
    def add(cond, dx, dy, ii, jj):
        nonlocal v
        X = x0 + np.float32(dx); Y = y0 + np.float32(dy); A = 2 / 3 - X * X - Y * Y
        v = v + np.where(cond, kern(A) * _grad(seed, _wrap(ii), _wrap(jj), X, Y), 0)
    add(big & (xi + q > 1), 3 * G2 - 2, 3 * G2 - 1, i + 2 * PX, j + PY)
    add(big & ~(xi + q > 1), G2, G2 - 1, i, j + PY)
    add(big & (yi - q > 1), 3 * G2 - 1, 3 * G2 - 2, i + PX, j + 2 * PY)
    add(big & ~(yi - q > 1), G2 - 1, G2, i + PX, j)
    add(~big & (xi + q < 0), 1 - G2, -G2, i - PX, j)
    add(~big & ~(xi + q < 0), G2 - 1, G2, i + PX, j)
    add(~big & (yi < q), -G2, -(G2 - 1), i, j - PY)
    add(~big & ~(yi < q), G2, G2 - 1, i, j + PY)
    return v * np.float32(18.24196194486065)

def fbm(seed, x, y, freq, octaves=1, gain=0.5, lac=2.0):
    x = np.asarray(x, dtype=np.float64) * freq; y = np.asarray(y, dtype=np.float64) * freq
    t = (x + y) * float(F2); x = x + t; y = y + t
    amp = 1.0; tot = 1.0; g = gain
    for _ in range(1, octaves): tot += g; g *= gain
    amp = 1 / tot; s = 0
    for o in range(octaves):
        s = s + single(seed + o, x, y) * amp; amp *= gain; x = x * lac; y = y * lac
    return s

if __name__ == "__main__":
    import time
    xs = np.array([0, 10, -37, 500, 1234.0]); ys = np.array([0, 5, 88, -300, 777.0])
    print("Höhe", np.round(fbm(0, xs, ys, 1 / 128, 4), 6))
    print("Lehm", np.round(fbm(1, xs, ys, 1 / 24, 5), 6))
    print("eins", np.round(fbm(7, xs, ys, 1 / 60, 1), 6))
    t = time.time(); X, Y = np.meshgrid(np.arange(1200), np.arange(1200)); h = fbm(0, X, Y, 1 / 128, 4); print(time.time() - t, h.min(), h.max(), h.std())
