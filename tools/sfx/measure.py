"""Measurements of one effect (mono float array at any rate).

Every number the check, the table and the reports use comes from here, so the
"before" (the old 22 kHz beeps) and the "after" are measured the same way.

- ``mpeak``   momentary loudness peak (BS.1770 K-weighting, 400 ms window
              slid one sample at a time, the file padded with 400 ms of
              silence on both sides).  A mono file plays from both speakers,
              so it is measured as two equal channels (+3.01 dB over one
              channel), the same as ``tools.music`` measures ``clear.wav``.
- ``tp``      true peak, dBTP (4x oversampled).
- ``onset``   ms to the first sample at or above AUDIBLE_DB (-50 dBFS).
- ``tail``    ms from the last sample at or above AUDIBLE_DB to the end.
- ``centroid``  spectral centroid of the whole file (power weighted), Hz.
- ``harsh``   share of the energy between 2 and 5 kHz.
- ``above400``  share of the energy above 400 Hz (what a small speaker plays).
- ``dc``      mean sample value; ``end`` the last sample's magnitude.
"""
from __future__ import annotations

import numpy as np
import pyloudnorm
from scipy import signal

AUDIBLE_DB = -50.0
WINDOW_S = 0.4


def k_weight(x: np.ndarray, sr: int) -> np.ndarray:
    m = pyloudnorm.Meter(sr)
    y = x.astype(np.float64)
    for f in m._filters.values():
        y = signal.lfilter(f.b, f.a, y)
    return y


def momentary_curve(x: np.ndarray, sr: int, hop: int | None = None) -> np.ndarray:
    """Momentary loudness (LUFS) every `hop` samples.  A 1-D signal is mono
    played from both speakers (dual mono); a 2-D one (n, 2) is stereo."""
    w = int(WINDOW_S * sr)
    chans = [x] * 2 if x.ndim == 1 else [x[:, i] for i in range(x.shape[1])]
    total = None
    for ch in chans:
        pad = np.zeros(w)
        y = k_weight(np.concatenate([pad, ch, pad]), sr)
        c = np.concatenate([[0.0], np.cumsum(y * y)])
        ms = (c[w:] - c[:-w]) / w
        total = ms if total is None else total + ms
    if hop:
        total = total[::hop]
    return -0.691 + 10 * np.log10(np.maximum(total, 1e-20))


def momentary_peak(x: np.ndarray, sr: int) -> float:
    return float(momentary_curve(x, sr).max())


def true_peak(x: np.ndarray) -> float:
    up = signal.resample_poly(np.concatenate([np.zeros(64), x, np.zeros(64)]), 4, 1)
    return float(20 * np.log10(max(1e-12, np.abs(up).max())))


def onset_ms(x: np.ndarray, sr: int) -> float:
    a = np.flatnonzero(np.abs(x) >= 10 ** (AUDIBLE_DB / 20))
    return float(a[0] / sr * 1000) if len(a) else float("nan")


def tail_ms(x: np.ndarray, sr: int) -> float:
    a = np.flatnonzero(np.abs(x) >= 10 ** (AUDIBLE_DB / 20))
    return float((len(x) - 1 - a[-1]) / sr * 1000) if len(a) else float("nan")


def spectrum(x: np.ndarray, sr: int):
    n = 1 << int(np.ceil(np.log2(max(len(x), 2048))))
    p = np.abs(np.fft.rfft(x * signal.windows.tukey(len(x), 0.05), n)) ** 2
    f = np.fft.rfftfreq(n, 1 / sr)
    return f, p


def centroid(x: np.ndarray, sr: int) -> float:
    f, p = spectrum(x, sr)
    return float((f * p).sum() / max(p.sum(), 1e-20))


def band_share(x: np.ndarray, sr: int, lo: float, hi: float) -> float:
    f, p = spectrum(x, sr)
    return float(p[(f >= lo) & (f < hi)].sum() / max(p.sum(), 1e-20))


def pitch_contour(x: np.ndarray, sr: int, frame_s: float = 0.02):
    """Dominant spectral peak (Hz) per 20 ms frame where the frame is within
    20 dB of the loudest frame.  A coarse picture of "rises / falls / flat"."""
    n = int(frame_s * sr)
    nfft = 8192
    frames = [x[i:i + n] for i in range(0, max(1, len(x) - n), n)]
    rms = np.array([np.sqrt(np.mean(f ** 2)) + 1e-12 for f in frames])
    out = []
    for f, r in zip(frames, rms):
        if 20 * np.log10(r / rms.max()) < -20:
            continue
        sp = np.abs(np.fft.rfft(f * np.hanning(len(f)), nfft))
        fr = np.fft.rfftfreq(nfft, 1 / sr)
        sp[fr < 80] = 0
        out.append(float(fr[int(np.argmax(sp))]))
    return out


def contour_word(cont: list[float]) -> str:
    if len(cont) < 2:
        return "point"
    a = np.log2(np.median(cont[: max(1, len(cont) // 3)]))
    b = np.log2(np.median(cont[-max(1, len(cont) // 3):]))
    d = (b - a) * 12
    if d > 2:
        return f"rises {d:+.0f} st"
    if d < -2:
        return f"falls {d:+.0f} st"
    return "level"


def envelope_word(x: np.ndarray, sr: int) -> str:
    """attack time to the peak of the 5 ms RMS envelope, and decay to -20 dB."""
    n = max(1, int(0.005 * sr))
    e = np.sqrt(np.convolve(x ** 2, np.ones(n) / n, mode="same"))
    i = int(np.argmax(e))
    below = np.flatnonzero(e[i:] < e[i] * 0.1)
    dec = (below[0] / sr * 1000) if len(below) else (len(x) - i) / sr * 1000
    return f"peak {i / sr * 1000:.0f} ms, -20 dB {dec:.0f} ms later"


def measure(x: np.ndarray, sr: int) -> dict:
    x = np.asarray(x, dtype=np.float64)
    cont = pitch_contour(x, sr)
    return {
        "sr": sr,
        "seconds": len(x) / sr,
        "mpeak": momentary_peak(x, sr),
        "tp": true_peak(x),
        "onset": onset_ms(x, sr),
        "tail": tail_ms(x, sr),
        "centroid": centroid(x, sr),
        "harsh": band_share(x, sr, 2000, 5000),
        "above400": band_share(x, sr, 400, sr / 2),
        "dc": float(np.mean(x)),
        "end": float(abs(x[-1])) if len(x) else 0.0,
        "contour": contour_word(cont),
        "envelope": envelope_word(x, sr),
        "f0": float(np.median(cont)) if cont else float("nan"),
    }


def read(path) -> tuple[np.ndarray, int]:
    import soundfile as sf
    x, sr = sf.read(str(path), dtype="float64", always_2d=True)
    return x.mean(axis=1), sr


def resample_pitch(x: np.ndarray, pitch: float) -> np.ndarray:
    """What Godot's pitch_scale does to a sample: play it `pitch` times faster
    (shorter and higher).  Linear interpolation like a simple resampler."""
    n = int(np.floor((len(x) - 1) / pitch)) + 1
    t = np.arange(n) * pitch
    return np.interp(t, np.arange(len(x)), x)
