#!/usr/bin/env python3
"""audio_check.py: measure game sounds without listening (the game-audio skill, chapter 5).

Needs NumPy and ffmpeg on PATH. SciPy parts replaced by klang.py (Age-of-Blockcraft).

  audio_check.py files A.wav B.ogg ...         one row per file, flags against the skill's thresholds
  audio_check.py pool take1.wav take2.wav ...  how different the takes of one event are (round-robin health)
  audio_check.py compare ours.wav ref.wav      band-by-band difference against a reference
  audio_check.py --json files ...              machine-readable output

Columns (files mode):
  len      seconds
  pk       sample peak, dBFS          tp   true peak (4x oversampled), dBTP
  lufs     integrated loudness (BS.1770-4, gated; for clips under 0.4 s, the ungated mean square)
  mmax     loudest 400 ms (momentary max), LUFS: how loud a short hit feels
  crest    peak minus RMS, dB (punch: impacts 15-25, pads 8-12, a squashed sound < 10)
  onset    ms from sample 0 to the first sample within 20 dB of the peak (latency baked into the file)
  tpk      ms to the peak
  cent     spectral centroid, Hz
  sub/low/mid/pres/air  energy share % in <150 / 150-500 / 500-2k / 2k-6k / >6k Hz
  tone     % of energy in the 5 strongest narrow peaks (beep/boop detector; sub-bass sine thumps also score high;
           voiced babble syllables are tonal by design, so ignore BEEP for them)
  flat     spectral flatness 0..1 over 100 Hz-10 kHz (white noise ~0.5+, broadband impacts 0.05-0.3, tones < 0.01)
  sharp    sharpness proxy in acum (Bark-weighted centroid, DIN 45692 weighting; a proxy, not a standard)
  dc       mean as % of peak       edge  first / last sample dBFS       tail  ms of near-silence at the end
"""
import json
import sys

import numpy as np

from klang import SR, find_peaks, k_weight, load, true_peak, welch

def db(v):
    return 20.0 * np.log10(max(float(v), 1e-12))

def loudness(x):
    y = k_weight(x)
    ms = lambda seg: float(np.sum(np.mean(seg ** 2, axis=0)))
    n, hop = int(0.4 * SR), int(0.1 * SR)
    if len(y) < n:
        v = ms(y)
        return -0.691 + 10 * np.log10(max(v, 1e-12)), -0.691 + 10 * np.log10(max(v, 1e-12))
    blocks = np.array([ms(y[i:i + n]) for i in range(0, len(y) - n + 1, hop)])
    lk = -0.691 + 10 * np.log10(np.maximum(blocks, 1e-12))
    g = blocks[lk > -70]
    if len(g) == 0:
        return -70.0, float(lk.max())
    rel = -0.691 + 10 * np.log10(g.mean()) - 10
    g2 = blocks[(lk > -70) & (lk > rel)]
    return -0.691 + 10 * np.log10(g2.mean()), float(lk.max())

def bark(f):
    return 13 * np.arctan(0.00076 * f) + 3.5 * np.arctan((f / 7500.0) ** 2)

def measure(path):
    x = load(path)
    m = x.mean(axis=1)
    n = len(m)
    pk = np.abs(x).max()
    tp = max(pk, true_peak(x))
    rms = np.sqrt(np.mean(m ** 2))
    lufs, mmax = loudness(x)
    env = np.abs(m)
    ipk = int(np.argmax(env))
    onset = int(np.argmax(env > env[ipk] * 0.1))
    # tail: trailing samples under -60 dB re peak (smoothed 5 ms)
    sm = np.convolve(env, np.ones(240) / 240, mode="same")
    loud = np.nonzero(sm > env[ipk] * 1e-3)[0]
    tail = (n - 1 - loud[-1]) / SR * 1000 if len(loud) else n / SR * 1000
    f, p = welch(m, min(4096, max(256, 2 ** int(np.log2(max(n, 256))))))
    tot = p.sum() + 1e-30
    band = lambda lo, hi: 100 * p[(f >= lo) & (f < hi)].sum() / tot
    cent = float((f * p).sum() / tot)
    peaks = find_peaks(p)
    top = peaks[np.argsort(p[peaks])[-5:]] if len(peaks) else []
    tone = 100 * sum(p[max(0, k - 2):k + 3].sum() for k in top) / tot
    sel = (f >= 100) & (f <= 10000)
    flat = float(np.exp(np.mean(np.log(p[sel] + 1e-30))) / (np.mean(p[sel]) + 1e-30))
    z = bark(f)
    g = np.where(z > 15.8, 0.15 * np.exp(0.42 * (z - 15.8)) + 0.85, 1.0)
    sharp = float(0.11 * (p * g * z).sum() / tot)
    return {
        "file": path, "len": n / SR, "pk": db(pk), "tp": db(tp), "lufs": lufs, "mmax": mmax,
        "crest": db(pk) - db(rms), "onset": onset / SR * 1000, "tpk": ipk / SR * 1000, "cent": cent,
        "sub": band(0, 150), "low": band(150, 500), "mid": band(500, 2000), "pres": band(2000, 6000),
        "air": band(6000, SR / 2), "tone": tone, "flat": flat, "sharp": sharp,
        "dc": 100 * abs(m.mean()) / (pk + 1e-12), "first": db(np.abs(x[0]).max()), "last": db(np.abs(x[-1]).max()),
        "tail": tail, "_psd": (f, p),
    }

def flags(r, kind=""):
    out = []
    if r["tp"] > -1.0: out.append("TRUEPEAK>-1")
    if r["first"] > -48: out.append("CLICK-START")
    if r["last"] > -48: out.append("CLICK-END")
    if r["dc"] > 0.5: out.append("DC")
    if r["onset"] > 15 and r["len"] < 2: out.append("LATE-ONSET")
    if r["tail"] > 250: out.append("SILENT-TAIL")
    if r["tone"] > 50 and r["cent"] > 400 and r["len"] < 1.5: out.append("BEEP")
    if r["sub"] > 70: out.append("SUB-ONLY(laptop-inaudible)")
    if r["air"] > 30: out.append("FIZZ>6k")
    if r["pres"] > 45 and r["mmax"] > -20: out.append("HARSH-2-6k")
    if r["sharp"] > 2.2: out.append("SHARP")
    if r["crest"] < 10 and r["len"] < 1: out.append("SQUASHED")
    return out

def cmd_files(paths, as_json):
    rows = [measure(p) for p in paths]
    if as_json:
        print(json.dumps([{k: v for k, v in r.items() if not k.startswith("_")} | {"flags": flags(r)} for r in rows], indent=1))
        return
    hdr = "len    pk    tp   lufs  mmax crest onset  tpk  cent  sub  low  mid pres  air tone flat sharp  flags  file"
    print(hdr)
    for r in rows:
        print(f"{r['len']:5.2f} {r['pk']:5.1f} {r['tp']:5.1f} {r['lufs']:6.1f} {r['mmax']:5.1f} {r['crest']:5.1f} {r['onset']:5.0f} "
              f"{r['tpk']:4.0f} {r['cent']:5.0f} {r['sub']:4.0f} {r['low']:4.0f} {r['mid']:4.0f} {r['pres']:4.0f} {r['air']:4.0f} "
              f"{r['tone']:4.0f} {r['flat']:4.2f} {r['sharp']:5.2f}  {','.join(flags(r)) or '-'}  {r['file']}")

def cmd_pool(paths):
    rows = [measure(p) for p in paths]
    mm = [r["mmax"] for r in rows]
    print(f"takes {len(rows)}  momentary-max spread {max(mm) - min(mm):.1f} dB (want <= 3)  "
          f"centroid spread {max(r['cent'] for r in rows) - min(r['cent'] for r in rows):.0f} Hz  "
          f"length spread {max(r['len'] for r in rows) - min(r['len'] for r in rows):.2f} s")
    grid = np.geomspace(60, 16000, 48)
    spec = []
    for r in rows:
        f, p = r["_psd"]
        v = np.log10(np.interp(grid, f, p) + 1e-20)
        spec.append((v - v.mean()) / (v.std() + 1e-9))
    for i in range(len(rows)):
        for j in range(i + 1, len(rows)):
            c = float(np.mean(spec[i] * spec[j]))
            note = "near-identical: machine-gun risk" if c > 0.97 else ("different sound, not a variation?" if c < 0.6 else "ok")
            print(f"  {rows[i]['file']} ~ {rows[j]['file']}: spectral similarity {c:.2f} ({note})")

def cmd_compare(a, b):
    ra, rb = measure(a), measure(b)
    for k in ["lufs", "mmax", "crest", "onset", "cent", "sub", "low", "mid", "pres", "air", "tone", "flat", "sharp", "len"]:
        print(f"{k:6s} ours {ra[k]:8.2f}   ref {rb[k]:8.2f}   diff {ra[k] - rb[k]:+8.2f}")

if __name__ == "__main__":
    args = sys.argv[1:]
    js = "--json" in args
    args = [a for a in args if a != "--json"]
    if not args:
        print(__doc__)
        sys.exit(1)
    mode, rest = args[0], args[1:]
    if mode == "files":
        cmd_files(rest, js)
    elif mode == "pool":
        cmd_pool(rest)
    elif mode == "compare":
        cmd_compare(rest[0], rest[1])
    else:
        cmd_files(args, js)
