"""The rules every shipped effect must meet (python -m tools.sfx check).

Fails (printed one per line, then SFX: FAIL; else SFX: OK):
- a name the code plays has no file; a file no code plays; a file without a recipe
- not 44.1 kHz / 16 bit / mono
- momentary loudness peak more than LEVEL_TOL from its level; true peak above TP_MAX, or above
  its ceiling (kit.ceiling(): the level's TP_TARGETS or the recipe's TP_CEIL, + 0.3)
- the first sound later than 5 ms (action feedback) or 15 ms (the rest)
- trailing quiet longer than 30 ms; the last sample not at rest; DC offset
- longer than the recipe's MAX_S; a soft (frequent) cue longer than 0.25 s
- too much in 2-5 kHz (soft cues 15 %, the rest 35 %); under 30 % of the energy above
  400 Hz (a tablet or laptop speaker plays little below that)
- at the lowest and highest pitch its callers use: a soft cue longer than 0.25 s,
  the loudness peak more than LEVEL_TOL + 1 from its level, too much in 2-5 kHz
- all effect files together over 2.5 MB; levels spread over 8 LU
- the file was not built from the recipe as it is now (tools/sfx/built.json)
"""
from __future__ import annotations

import hashlib
import json
import wave
from pathlib import Path

import numpy as np

from . import calls, cues, kit, measure as M

ONSET_ACTION_MS = 5.0
ONSET_MS = 15.0
TAIL_MS = 30.0
SOFT_MAX_S = 0.25
HARSH = {"soft": 0.15, "mid": 0.35, "big": 0.35}
BUDGET = 2_500_000
SPREAD_MAX = 8.0
SMALL_SPEAKER = 0.30      # share of energy above 400 Hz
PITCH_TOL = kit.LEVEL_TOL + 1.0
MANIFEST = Path(__file__).resolve().parent / "built.json"
SOURCES = ["kit.py", "build.py", "measure.py"]


def recipe_hash(name: str) -> str:
    h = hashlib.sha256()
    here = Path(__file__).resolve().parent
    for s in SOURCES + [f"cues/{name}.py"]:
        h.update((here / s).read_bytes())
    return h.hexdigest()[:16]


def effect_files() -> list[Path]:
    return sorted(p for p in kit.AUDIO.glob("*.wav") if not calls.is_music(p.stem))


def read_pcm(path: Path):
    with wave.open(str(path)) as w:
        info = (w.getframerate(), w.getsampwidth(), w.getnchannels())
        raw = w.readframes(w.getnframes())
    x = np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32768.0 if info[1] == 2 else None
    if x is not None and info[2] > 1:
        x = x.reshape(-1, info[2]).mean(axis=1)
    return info, x


def check_file(path: Path) -> tuple[list[str], dict]:
    name = path.stem
    fails = []
    (sr, width, ch), x = read_pcm(path)
    if (sr, width, ch) != (44100, 2, 1):
        fails.append(f"{name}: {sr} Hz, {width * 8} bit, {ch} channels (want 44100 Hz, 16 bit, mono)")
    if x is None:
        return fails, {}
    m = M.measure(x, sr)
    if name not in cues.names():
        fails.append(f"{name}: no recipe in tools/sfx/cues/")
        return fails, m
    mod = cues.load(name)
    lvl = kit.LEVELS[mod.LEVEL]
    m["level"] = mod.LEVEL
    if abs(m["mpeak"] - lvl) > kit.LEVEL_TOL:
        fails.append(f"{name}: loudness peak {m['mpeak']:.1f} LUFS, level {mod.LEVEL} is {lvl:.0f} ±{kit.LEVEL_TOL}")
    tp_max = min(kit.TP_MAX, kit.ceiling(mod) + 0.3)
    if m["tp"] > tp_max:
        fails.append(f"{name}: true peak {m['tp']:.2f} dBTP (max {tp_max:.1f} for a {mod.LEVEL} cue)")
    lim = ONSET_ACTION_MS if mod.ACTION else ONSET_MS
    if not m["onset"] <= lim:
        fails.append(f"{name}: first sound at {m['onset']:.1f} ms (max {lim:.0f})")
    if not m["tail"] <= TAIL_MS:
        fails.append(f"{name}: {m['tail']:.0f} ms of quiet at the end (max {TAIL_MS:.0f})")
    if m["end"] > 10 ** (-60 / 20):
        fails.append(f"{name}: does not end at rest (last sample {20 * np.log10(m['end']):.0f} dBFS)")
    if abs(m["dc"]) > 0.002:
        fails.append(f"{name}: DC offset {m['dc']:.4f}")
    if m["seconds"] > mod.MAX_S + 0.005:
        fails.append(f"{name}: {m['seconds']:.3f} s, longer than its MAX_S {mod.MAX_S}")
    if mod.LEVEL == "soft" and m["seconds"] > SOFT_MAX_S:
        fails.append(f"{name}: frequent cue {m['seconds']:.3f} s (max {SOFT_MAX_S})")
    if m["above400"] < SMALL_SPEAKER:
        fails.append(f"{name}: only {m['above400'] * 100:.0f} % above 400 Hz (min {SMALL_SPEAKER * 100:.0f} %: a tablet's speaker)")
    if m["harsh"] > HARSH[mod.LEVEL]:
        fails.append(f"{name}: {m['harsh'] * 100:.0f} % in 2-5 kHz (max {HARSH[mod.LEVEL] * 100:.0f} %)")
    m["pitch"] = {}
    lo, hi = mod.PITCH
    for p in sorted({lo, hi} - {1.0}):
        y = M.resample_pitch(x, p)
        pm = {"seconds": len(y) / sr, "mpeak": M.momentary_peak(y, sr), "tp": M.true_peak(y),
              "centroid": M.centroid(y, sr), "harsh": M.band_share(y, sr, 2000, 5000)}
        m["pitch"][p] = pm
        if mod.LEVEL == "soft" and pm["seconds"] > SOFT_MAX_S:
            fails.append(f"{name} at pitch {p}: {pm['seconds']:.3f} s (frequent cue, max {SOFT_MAX_S})")
        if abs(pm["mpeak"] - lvl) > PITCH_TOL:
            fails.append(f"{name} at pitch {p}: loudness peak {pm['mpeak']:.1f} LUFS (level {lvl:.0f} ±{PITCH_TOL})")
        if pm["harsh"] > HARSH[mod.LEVEL]:
            fails.append(f"{name} at pitch {p}: {pm['harsh'] * 100:.0f} % in 2-5 kHz")
    return fails, m


def run(verbose: bool = True) -> tuple[list[str], dict]:
    fails: list[str] = []
    files = effect_files()
    have = {p.stem for p in files}
    played = calls.played_names()
    for n in sorted(played - have):
        where = [f"{s['file']}:{s['line']}" for s in calls.sites() if n in s["names"]]
        fails.append(f"{n}: played in {', '.join(where)} but godot/assets/audio/{n}.wav is missing")
    for n in sorted(have - played):
        fails.append(f"{n}: godot/assets/audio/{n}.wav is not played anywhere in godot/src")
    for n in sorted(set(cues.names()) - have):
        fails.append(f"{n}: recipe without a built file (python -m tools.sfx build {n})")
    built = json.loads(MANIFEST.read_text()) if MANIFEST.exists() else {}
    results = {}
    total = 0
    for p in files:
        total += p.stat().st_size
        imp = p.with_name(p.name + ".import")
        if not imp.exists():
            fails.append(f"{p.stem}: no .import next to the file")
        f, m = check_file(p)
        fails += f
        results[p.stem] = m
        b = built.get(p.stem)
        if p.stem in cues.names():
            md5 = hashlib.md5(p.read_bytes()).hexdigest()
            if not b or b.get("recipe") != recipe_hash(p.stem):
                fails.append(f"{p.stem}: the recipe changed after the last build (python -m tools.sfx build {p.stem})")
            elif b.get("md5") != md5:
                fails.append(f"{p.stem}: the file is not the one the recipe built (python -m tools.sfx build {p.stem})")
        if verbose and m:
            print(f"{p.stem:11s} {m.get('level', '?'):4s} {m['seconds']:.3f} s  peak {m['mpeak']:6.1f} LUFS  "
                  f"TP {m['tp']:5.1f}  onset {m['onset']:4.1f} ms  tail {m['tail']:4.1f} ms  "
                  f"centroid {m['centroid']:5.0f} Hz  2-5k {m['harsh'] * 100:4.1f} %")
    if total > BUDGET:
        fails.append(f"all effect files {total:,} bytes (max {BUDGET:,})")
    spread = max(kit.LEVELS.values()) - min(kit.LEVELS.values())
    if spread > SPREAD_MAX:
        fails.append(f"levels spread {spread} LU (max {SPREAD_MAX})")
    if verbose:
        print(f"{len(files)} effect files, {total:,} bytes (budget {BUDGET:,})")
    return fails, {"files": results, "bytes": total}
