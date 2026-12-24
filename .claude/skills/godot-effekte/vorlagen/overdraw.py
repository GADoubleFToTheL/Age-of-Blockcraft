#!/usr/bin/env python3
"""scenario-godot-vfx 0.1, shortened: how many transparent layers does an effect draw on top of each other?

    python3 overdraw.py without.png with.png

Both pictures show the same view with get_viewport().debug_draw = Viewport.DEBUG_DRAW_OVERDRAW.
"""
import json
import sys


def _luma_grid(path):
    from PIL import Image  # type: ignore
    im = Image.open(path).convert("RGB")
    w, h = im.size
    px = im.load()
    return w, h, [[0.2126 * px[x, y][0] + 0.7152 * px[x, y][1] + 0.0722 * px[x, y][2] for x in range(w)] for y in range(h)]


# Calibration measured by the authors on an Apple M5 (Metal) with N stacked alpha quads: the PNG is sRGB-encoded and
# each layer adds 0.0700 of LINEAR luma (1 layer reads 74.9/255, 8 layers 197/255).
PER_LAYER = 0.0700


def _srgb_to_linear(v: float) -> float:
    return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4


def layers_from_overdraw(base_png, fx_png, step: int = 2) -> dict:
    """Extra transparent layers per pixel added by an effect, from two DEBUG_DRAW_OVERDRAW frames of the same
    view (without and with the effect), using the calibration above."""
    w, h, a = _luma_grid(base_png)
    w2, h2, b = _luma_grid(fx_png)
    if (w, h) != (w2, h2):
        raise ValueError("images differ in size")
    f = lambda v: _srgb_to_linear(v / 255.0)
    vals = []
    for y in range(0, h, step):
        for x in range(0, w, step):
            vals.append(max(0.0, f(b[y][x]) - f(a[y][x])) / PER_LAYER)
    vals.sort()
    n = len(vals)
    covered = [v for v in vals if v >= 0.5]
    return {
        "mean_layers_screen": round(sum(vals) / n, 3),
        "covered_fraction": round(len(covered) / n, 4),
        "mean_layers_covered": round(sum(covered) / len(covered), 2) if covered else 0.0,
        "p95_layers": round(vals[int(0.95 * (n - 1))], 2),
        "p99_layers": round(vals[int(0.99 * (n - 1))], 2),
        "max_layers": round(vals[-1], 2),
    }


if __name__ == "__main__":
    print(json.dumps(layers_from_overdraw(sys.argv[1], sys.argv[2]), indent=2))
