"""Shared helpers for the effect recipes (tools/sfx/cues/*.py).

A cue is built from layers on one mono 44.1 kHz float timeline:

- ``inst(...)``   notes played by a soundfont instrument through FluidSynth
                  (the same soundfont, sample rate and FluidSynth settings as
                  the music, ``tools/music/render.py``);
- ``drum(...)``   hits from the soundfont's percussion kits;
- ``tone(...)``   a sine (with a few soft harmonics) whose pitch glides;
- ``noise(...)``  band-limited noise (air, paper, water, fizz), seeded;
- ``room(...)``   a little of the music's room (its seeded impulse response).

``finish()`` turns the mix into the shipped file: a 40 Hz high-pass (no DC),
the leading silence cut (the first sound lands in the first millisecond),
the end faded to zero with a raised cosine, the level set so the momentary
loudness peak sits on the cue's level, and a look-ahead limiter that keeps the
true peak under the level's ceiling (TP_TARGETS: soft -6, mid -3, big -1.2 dBTP;
a recipe may set its own TP_CEIL).  Nothing random is left unseeded, so a recipe gives the
same bytes every time.
"""
from __future__ import annotations

import hashlib
import json
import math
import tempfile
from pathlib import Path

import mido
import numpy as np
import soundfile as sf
from scipy import signal

from tools.music import render as mrender
from . import measure as M

SR = 44100
ROOT = Path(__file__).resolve().parents[2]
AUDIO = ROOT / "godot" / "assets" / "audio"
OUT = Path(__file__).resolve().parent / "out"
CACHE = OUT / "cache"

# the three loudness levels: momentary loudness peak, LUFS (dual mono)
LEVELS = {"soft": -16.0, "mid": -12.0, "big": -9.0}
LEVEL_TOL = 1.5
TP_TARGET = -1.2     # finish() keeps the true peak at or below this ...
# ... and lower for the cues that pile up: soft cues come in bursts (a shot that hits plays
# hit twice in the same frame, enemy.gd + projectile.gd), so their peaks are held lower
# (soft-edged) to leave room for two or three at once without passing full scale
TP_TARGETS = {"soft": -6.0, "mid": -3.0, "big": -1.2}
TP_MAX = -1.0        # the check's limit

from tools.music.score import GM, DRUMS, KITS  # noqa: E402


def n_of(sec: float) -> int:
    return int(round(sec * SR))


def silence(sec: float) -> np.ndarray:
    return np.zeros(n_of(sec))


def midi_hz(m: float) -> float:
    return 440.0 * 2 ** ((m - 69) / 12)


NOTE_NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def nm(name: str) -> int:
    """'C5' -> 72, 'Bb4' -> 70, 'F#6' -> 90 (C4 = 60)."""
    pc = NOTE_NAMES[name[0]]
    i = 1
    while i < len(name) and name[i] in "#b":
        pc += 1 if name[i] == "#" else -1
        i += 1
    return pc + 12 * (int(name[i:]) + 1)


# ---------------------------------------------------------------------------
# FluidSynth layers
# ---------------------------------------------------------------------------

def _render_midi(events: list, program: int, *, drums: bool, kit: int, length: float,
                 bend_range: int = 2) -> np.ndarray:
    """events: (time_s, dur_s, pitch, velocity, bends) where bends is a list of
    (time_s from note start, semitones).  Rendered once and cached by content."""
    key = json.dumps([events, program, drums, kit, length, bend_range, str(mrender.SOUNDFONT),
                      mrender.FLUID_GAIN], sort_keys=True)
    h = hashlib.sha1(key.encode()).hexdigest()[:20]
    CACHE.mkdir(parents=True, exist_ok=True)
    wav = CACHE / f"{h}.wav"
    if not wav.exists():
        ppq, tempo = 960, 500000        # 120 bpm: 1 tick = 1/1920 s
        tick = lambda s: int(round(s * 1920))
        ch = 9 if drums else 0
        ev = [(0, 0, mido.Message("control_change", channel=ch, control=121, value=0))]
        if not drums:
            ev += [(0, 1, mido.Message("control_change", channel=ch, control=0, value=0)),
                   (0, 1, mido.Message("control_change", channel=ch, control=101, value=0)),
                   (0, 1, mido.Message("control_change", channel=ch, control=100, value=0)),
                   (0, 1, mido.Message("control_change", channel=ch, control=6, value=bend_range)),
                   (0, 1, mido.Message("control_change", channel=ch, control=38, value=0))]
        ev += [(0, 2, mido.Message("program_change", channel=ch, program=kit if drums else program)),
               (0, 3, mido.Message("control_change", channel=ch, control=7, value=110)),
               (0, 3, mido.Message("control_change", channel=ch, control=10, value=64)),
               (0, 3, mido.Message("control_change", channel=ch, control=11, value=127)),
               (0, 3, mido.Message("control_change", channel=ch, control=91, value=0)),
               (0, 3, mido.Message("control_change", channel=ch, control=93, value=0))]
        for (t, d, p, v, bends) in events:
            a, b = tick(t) + 96, tick(t + d) + 96       # 50 ms of lead-in so set-up lands first
            for (bt, semis) in bends:
                val = int(np.clip(round(semis / bend_range * 8191), -8192, 8191))
                ev.append((a + tick(bt), 4, mido.Message("pitchwheel", channel=ch, pitch=val)))
            ev.append((a, 6, mido.Message("note_on", channel=ch, note=p, velocity=v)))
            ev.append((max(b, a + 1), 5, mido.Message("note_off", channel=ch, note=p, velocity=0)))
        end = tick(length) + 96
        ev.append((end, 9, mido.Message("control_change", channel=ch, control=7, value=110)))
        ev.sort(key=lambda e: (e[0], e[1]))
        mf = mido.MidiFile(type=0, ticks_per_beat=ppq)
        tr = mido.MidiTrack()
        tr.append(mido.MetaMessage("set_tempo", tempo=tempo, time=0))
        last = 0
        for tk, _, m in ev:
            tr.append(m.copy(time=tk - last))
            last = tk
        mf.tracks.append(tr)
        with tempfile.TemporaryDirectory(dir=CACHE) as td:
            mid = Path(td) / "x.mid"
            tmpw = Path(td) / "x.wav"
            mf.save(str(mid))
            mrender.fluid_render(mid, tmpw)
            tmpw.replace(wav)
    x, sr = sf.read(str(wav), dtype="float64", always_2d=True)
    assert sr == SR
    x = x.mean(axis=1)
    start = mrender.FLUID_OFFSET + n_of(96 / 1920)
    x = x[start:start + n_of(length)]
    if len(x) < n_of(length):
        x = np.concatenate([x, np.zeros(n_of(length) - len(x))])
    return x


def inst(program: str | int, notes, *, length: float, bend_range: int = 2) -> np.ndarray:
    """notes: iterable of (time_s, dur_s, pitch, velocity[, bends]); pitch is a
    MIDI number or a name like 'G6'."""
    prog = GM[program] if isinstance(program, str) else int(program)
    ev = []
    for n in notes:
        t, d, p, v = n[:4]
        bends = list(n[4]) if len(n) > 4 else []
        ev.append((float(t), float(d), nm(p) if isinstance(p, str) else int(p), int(v), bends))
    return _render_midi(ev, prog, drums=False, kit=0, length=length, bend_range=bend_range)


def drum(hits, *, length: float, kit: str = "standard") -> np.ndarray:
    """hits: iterable of (time_s, name_or_note, velocity)."""
    ev = []
    for (t, k, v) in hits:
        ev.append((float(t), 0.2, DRUMS[k] if isinstance(k, str) else int(k), int(v), []))
    return _render_midi(ev, 0, drums=True, kit=KITS[kit], length=length)


# ---------------------------------------------------------------------------
# synthesis layers
# ---------------------------------------------------------------------------

def env_ad(n: int, attack: float, decay: float, hold: float = 0.0) -> np.ndarray:
    """Attack (raised cosine, seconds), optional hold, then exponential decay
    with time constant `decay` (seconds)."""
    t = np.arange(n) / SR
    a = max(attack, 1e-4)
    rise = np.where(t < a, 0.5 - 0.5 * np.cos(np.pi * np.clip(t / a, 0, 1)), 1.0)
    fall = np.where(t > a + hold, np.exp(-(t - a - hold) / max(decay, 1e-4)), 1.0)
    return rise * fall


def glide(f0: float, f1: float, n: int, curve: float = 1.0) -> np.ndarray:
    """Exponential pitch path from f0 to f1 over n samples (curve > 1 moves
    early, < 1 late)."""
    u = np.linspace(0, 1, n) ** (1.0 / curve)
    return f0 * (f1 / f0) ** u


def tone(f0: float, f1: float | None, dur: float, *, attack=0.002, decay=0.08, hold=0.0,
         harmonics=(1.0,), curve=1.0, vibrato=(0.0, 0.0), phase=0.0) -> np.ndarray:
    """A sine (plus soft harmonics, amplitudes in `harmonics`) gliding from f0
    to f1, shaped by env_ad.  vibrato = (rate_hz, depth_semitones)."""
    n = n_of(dur)
    f = glide(f0, f1 if f1 else f0, n, curve)
    if vibrato[0] > 0:
        t = np.arange(n) / SR
        f = f * 2 ** (vibrato[1] * np.sin(2 * np.pi * vibrato[0] * t) / 12)
    ph = 2 * np.pi * np.cumsum(f) / SR + phase
    y = np.zeros(n)
    for k, a in enumerate(harmonics, start=1):
        if a:
            y += a * np.sin(k * ph) * (f * k < SR * 0.45)
    return y * env_ad(n, attack, decay, hold)


def noise(dur: float, lo: float | None, hi: float | None, *, seed: int, attack=0.002,
          decay=0.05, hold=0.0, order=2, color: str = "white") -> np.ndarray:
    """Band-limited noise (seeded).  color 'pink' tilts it down 3 dB/oct."""
    n = n_of(dur)
    rng = np.random.default_rng(seed)
    x = rng.standard_normal(n + 2048)
    if color == "pink":
        b = [0.049922035, -0.095993537, 0.050612699, -0.004408786]
        a = [1, -2.494956002, 2.017265875, -0.522189400]
        x = signal.lfilter(b, a, x)
    x = x[2048:]
    x = bandpass(x, lo, hi, order)
    x /= max(1e-9, np.sqrt(np.mean(x ** 2))) * 3
    return x * env_ad(n, attack, decay, hold)


def sweep_noise(dur: float, f0: float, f1: float, *, q: float = 2.0, seed: int, attack=0.02,
                decay=0.1, hold=0.0) -> np.ndarray:
    """Noise through a band-pass whose centre glides f0 -> f1 (a whoosh)."""
    n = n_of(dur)
    rng = np.random.default_rng(seed)
    x = rng.standard_normal(n)
    fc = glide(f0, f1, n)
    y = np.zeros(n)
    # state-variable filter, per sample (short sounds: fast enough)
    lp = bp = 0.0
    damp = 1.0 / q
    for i in range(n):
        g = 2 * math.sin(math.pi * min(fc[i], SR / 6) / SR)
        hp = x[i] - lp - damp * bp
        bp += g * hp
        lp += g * bp
        y[i] = bp
    y /= max(1e-9, np.sqrt(np.mean(y ** 2))) * 3
    return y * env_ad(n, attack, decay, hold)


def bandpass(x: np.ndarray, lo: float | None, hi: float | None, order: int = 2) -> np.ndarray:
    if lo and hi:
        sos = signal.butter(order, [lo, hi], "bandpass", fs=SR, output="sos")
    elif lo:
        sos = signal.butter(order, lo, "highpass", fs=SR, output="sos")
    elif hi:
        sos = signal.butter(order, hi, "lowpass", fs=SR, output="sos")
    else:
        return x
    return signal.sosfilt(sos, x)


def lowpass(x, hz, order=2):
    return bandpass(x, None, hz, order)


def highpass(x, hz, order=2):
    return bandpass(x, hz, None, order)


def shelf_down(x: np.ndarray, hz: float, db: float) -> np.ndarray:
    """Turn down everything above `hz` by `db` (a gentle first-order blend)."""
    lo = lowpass(x, hz, 1)
    return lo + (x - lo) * 10 ** (-abs(db) / 20)


def dip(x: np.ndarray, lo: float = 2000, hi: float = 5000, db: float = 6.0) -> np.ndarray:
    """Turn the harsh 2-5 kHz band down by `db` (keeps the rest)."""
    band = bandpass(x, lo, hi, 2)
    return x - band * (1 - 10 ** (-abs(db) / 20))


def formant(x: np.ndarray, vowel: str) -> np.ndarray:
    """A soft vowel colour: two band-passes at the vowel's formants."""
    F = {"o": (450, 800), "u": (325, 700), "a": (750, 1150), "e": (450, 1900)}[vowel]
    return bandpass(x, F[0] * 0.7, F[0] * 1.3) * 1.0 + bandpass(x, F[1] * 0.8, F[1] * 1.2) * 0.6


_IR = None


def room(x: np.ndarray, send: float, seconds: float = 0.5) -> np.ndarray:
    """x plus `send` of the music's room (mono, shortened to `seconds` of
    ring).  The result is longer by the ring."""
    global _IR
    if _IR is None:
        _IR = mrender.room_ir(seconds=0.6, seed=7).mean(axis=1)
    ir = _IR[: n_of(seconds)] * env_ad(n_of(seconds), 0.0, seconds / 4)
    wet = signal.oaconvolve(x, ir)
    y = np.zeros(len(wet))
    y[: len(x)] += x
    return y + send * wet / max(1e-9, np.sqrt(np.sum(ir ** 2)))


def at(sec: float, x: np.ndarray, length: float | None = None) -> np.ndarray:
    """x placed `sec` seconds into a timeline."""
    y = np.concatenate([np.zeros(n_of(sec)), x])
    if length is not None:
        y = fit(y, length)
    return y


def fit(x: np.ndarray, length: float) -> np.ndarray:
    n = n_of(length)
    return x[:n] if len(x) >= n else np.concatenate([x, np.zeros(n - len(x))])


def mix(*layers: tuple[float, np.ndarray] | np.ndarray) -> np.ndarray:
    """mix((gain_db, layer), ...) or plain arrays (0 dB).  Each layer is
    scaled to unit peak first, so gains are relative and readable."""
    parts = []
    for L in layers:
        g, x = (0.0, L) if isinstance(L, np.ndarray) else L
        pk = np.max(np.abs(x)) if len(x) else 0
        parts.append(x / pk * 10 ** (g / 20) if pk > 0 else x)
    n = max(len(p) for p in parts)
    y = np.zeros(n)
    for p in parts:
        y[: len(p)] += p
    return y


def fade_out(x: np.ndarray, sec: float) -> np.ndarray:
    n = min(len(x), n_of(sec))
    y = x.copy()
    if n > 1:
        y[-n:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, n))
    return y


# ---------------------------------------------------------------------------
# finishing
# ---------------------------------------------------------------------------

def _limit(x: np.ndarray, ceiling_db: float) -> np.ndarray:
    """Look-ahead peak limiter on mono: smooth gain under the true-peak line."""
    c = 10 ** (ceiling_db / 20)
    up = signal.resample_poly(np.concatenate([np.zeros(64), x, np.zeros(64)]), 4, 1)
    tp = np.abs(up).reshape(-1, 4).max(axis=1)[64:64 + len(x)]
    g = np.minimum(1.0, c / np.maximum(tp, 1e-12))
    if g.min() >= 1.0:
        return x
    from scipy import ndimage
    g = ndimage.minimum_filter1d(g, 2 * 66 + 1, mode="nearest")
    g = ndimage.uniform_filter1d(g, 67, mode="nearest")
    g = ndimage.minimum_filter1d(g, 441, mode="nearest")
    g = ndimage.uniform_filter1d(g, 221, mode="nearest")
    return x * g


def ceiling(mod) -> float:
    """The true-peak ceiling finish() holds a cue to: its level's (TP_TARGETS), or the
    recipe's own TP_CEIL (cues that never pile up, like the buttons, need no low ceiling)."""
    return float(getattr(mod, "TP_CEIL", TP_TARGETS[mod.LEVEL]))


def finish(x: np.ndarray, level: str, *, max_s: float, fade_s: float = 0.03,
           ceil_db: float | None = None) -> np.ndarray:
    target = LEVELS[level]
    ceil_db = TP_TARGETS[level] if ceil_db is None else ceil_db
    y = np.asarray(x, dtype=np.float64)
    # 40 Hz high-pass, run over a little silence first so it starts at rest
    pad = n_of(0.05)
    sos = signal.butter(2, 40, "highpass", fs=SR, output="sos")
    y = signal.sosfilt(sos, np.concatenate([np.zeros(pad), y]))[pad:]
    # cut the leading silence (keep 0.3 ms before the first sound)
    pk = np.max(np.abs(y))
    first = int(np.flatnonzero(np.abs(y) >= pk * 10 ** (-60 / 20))[0])
    y = y[max(0, first - n_of(0.0003)):]
    # length: no longer than max_s
    if len(y) > n_of(max_s):
        y = fade_out(y[: n_of(max_s)], max(fade_s, 0.25 * max_s))
    err = target - M.momentary_peak(y, SR)
    for _ in range(12):      # gain to the level, limit the peaks, again until the level holds
        y = _limit(y * 10 ** (err / 20), ceil_db)
        err = target - M.momentary_peak(y, SR)
        if abs(err) < 0.05:
            break
    # the end: 12 ms after the last sample at or above -50 dBFS (where the
    # measure calls it audible), with a 20 ms raised-cosine fade to zero
    above = np.flatnonzero(np.abs(y) >= 10 ** (M.AUDIBLE_DB / 20))
    end = min(len(y), int(above[-1]) + 1 + n_of(0.012))
    y = fade_out(y[:end], min(0.02, 0.3 * end / SR))
    y[0] *= 0.5
    return y


def to_int16(x: np.ndarray) -> np.ndarray:
    return np.clip(np.round(x * 32767.0), -32768, 32767).astype(np.int16)
