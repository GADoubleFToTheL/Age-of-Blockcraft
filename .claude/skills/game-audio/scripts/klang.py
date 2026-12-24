#!/usr/bin/env python3
"""Hilfen für audio_check.py nur mit NumPy und ffmpeg (SciPy fehlt im Container). Selbstprobe: python3 klang.py"""
import subprocess

import numpy as np

SR = 48000


def load(path):
    """Jede Tondatei als float64, Form (Proben, Kanäle), 48 kHz."""
    probe = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "a:0", "-show_entries", "stream=channels",
                            "-of", "csv=p=0", path], capture_output=True, text=True, check=True).stdout.strip()
    ch = int(probe.split(",")[0])
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).reshape(-1, ch).astype(np.float64)


def k_weight(x):
    """BS.1770-Bewertung (Filterwerte für 48 kHz), im Frequenzbereich gerechnet; 1 s Nullen fangen das Ausschwingen auf."""
    n = len(x) + SR
    z = np.exp(-2j * np.pi * np.fft.rfftfreq(n))
    h = np.ones_like(z)
    for b, a in (([1.53512485958697, -2.69169618940638, 1.19839281085285], [1.0, -1.69065929318241, 0.73248077421585]),
                 ([1.0, -2.0, 1.0], [1.0, -1.99004745483398, 0.99007225036621])):
        h *= (b[0] + b[1] * z + b[2] * z * z) / (a[0] + a[1] * z + a[2] * z * z)
    return np.fft.irfft(np.fft.rfft(x, n, axis=0) * h[:, None], n, axis=0)[:len(x)]


def true_peak(x):
    """Höchster Wert zwischen den Proben, 4-fach überabgetastet."""
    n = len(x) + 512  # Nullen, damit Anfang und Ende nicht ineinanderlaufen
    return float(np.abs(np.fft.irfft(np.fft.rfft(x, n, axis=0), 4 * n, axis=0) * 4).max())


def welch(m, nperseg):
    """Mittleres Leistungsspektrum: Hann-Fenster, halbe Überlappung, Mittelwert abgezogen."""
    nperseg = min(nperseg, len(m))
    win = 0.5 - 0.5 * np.cos(2 * np.pi * np.arange(nperseg) / nperseg)
    acc = np.zeros(nperseg // 2 + 1)
    for i in range(0, len(m) - nperseg + 1, max(1, nperseg // 2)):
        seg = m[i:i + nperseg]
        acc += np.abs(np.fft.rfft((seg - seg.mean()) * win)) ** 2
    return np.fft.rfftfreq(nperseg, 1 / SR), acc


def find_peaks(p):
    return np.nonzero((p[1:-1] > p[:-2]) & (p[1:-1] >= p[2:]))[0] + 1


if __name__ == "__main__":
    t = np.arange(SR * 2) / SR
    ton = np.sin(2 * np.pi * 997 * t)[:, None]
    lufs = -0.691 + 10 * np.log10(np.mean(k_weight(ton)[SR // 2:-SR // 2] ** 2))
    assert abs(lufs + 3.01) < 0.05, lufs  # BS.1770: 997 Hz mit vollem Ausschlag auf einem Kanal = -3,01 LUFS
    zwischen = np.sin(2 * np.pi * 12000 * t + np.pi / 4)[:, None]  # Proben nur bis 0,707, die Welle bis 1
    assert abs(np.abs(zwischen).max() - 0.7071) < 0.001 and abs(true_peak(zwischen[4800:14400] * np.hanning(9600)[:, None]) - 1) < 0.01
    f, p = welch(ton[:, 0], 4096)
    assert abs(f[find_peaks(p)[np.argmax(p[find_peaks(p)])]] - 997) < 12
    print("klang.py: Selbstprobe bestanden")
