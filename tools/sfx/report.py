"""Measurements that are shown, not enforced by `check` (python -m tools.sfx report <dir>):

- mix:    each cue over the loudest 2 s of the music of every place it plays, at game
          levels (music -5 dB = Sfx.MUSIC_DB, a short piece 0 dB, the cue 0 dB).  Over the
          cue's active part (its 5 ms energy within 20 dB of its peak) the energy of cue
          and music is compared in octave bands 125 Hz - 8 kHz.  `margin` is the best band
          (among bands that hold at least 10 % of the cue's energy) in dB above the music,
          taken at the WORST start: the cue is slid over the 2 s in 50 ms steps (a cue
          comes at any moment of the music).  Audible means a margin of +6 dB or more.
          `rise` is how much the momentary loudness of the mix rises over the music alone
          (dB), with the cue starting at the music's loudest moment.
          Cues the game never plays alone are also measured as heard (AS_HEARD): a shot
          that hits plays hit twice in one frame (projectile.gd at 0.9-1.1, then the enemy's
          take_hit at 1.2), and a friend's bump plays ally_hit 6 dB down over the enemy's
          hit x1.2.  For those, `audible` goes by the cue as heard.
- pitch:  at the lowest and highest pitch_scale the callers use.
- apart:  pairs within groups that must not be confused.
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

from . import check, cues, kit, measure as M

MUSIC_DB = -5.0
BANDS = [125, 250, 500, 1000, 2000, 4000, 8000]
MARGIN_MIN = 6.0

EVERY_PLACE = ["bgm_mouth", "bgm_tube", "bgm_tummy", "bgm_pump", "bgm_air", "bgm_spark", "bgm_boss"]
SCREENS = ["bgm_title", "bgm_clinic", "bgm_karte"]
# where each cue is heard (the music playing then)
PLACES = {
    "shoot": EVERY_PLACE, "hit": EVERY_PLACE, "hurt": EVERY_PLACE, "checkpoint": EVERY_PLACE,
    "locked": EVERY_PLACE, "goal_open": EVERY_PLACE + ["jingle_enter"], "mission": EVERY_PLACE,
    "card_found": EVERY_PLACE, "heal": EVERY_PLACE + ["jingle_enter"], "collect": EVERY_PLACE,
    "defeat": ["bgm_mouth", "bgm_tummy", "bgm_tube", "bgm_air", "bgm_boss"],
    "cheer": ["bgm_tummy", "bgm_tube", "bgm_air", "jingle_exit"],
    "ally_hit": ["bgm_tube", "bgm_air", "bgm_boss"],
    "deliver": ["bgm_tummy"], "acid_warn": ["bgm_tummy"],
    "lump_bump": ["bgm_tube"], "wave_catch": ["bgm_tube"],
    "gate_open": ["bgm_pump"], "gate_close": ["bgm_pump"], "valve_pass": ["bgm_pump"],
    "beep": ["bgm_spark"], "wrong": ["bgm_karte", "bgm_spark"],
    "click": SCREENS, "back": SCREENS, "card": SCREENS, "guess_no": ["bgm_clinic"],
    "quiz_ok": ["bgm_karte", "bgm_clinic"], "pop": ["jingle_enter", "jingle_exit"],
    "boss_roar": ["bgm_boss"], "boss_weak": ["bgm_boss"], "boss_hit": ["bgm_boss"],
    "boss_block": ["bgm_boss"], "boss_down": ["bgm_boss"],
}

# cues heard only together with others in the same frame: (name, pitch, volume dB) each
AS_HEARD = {
    "hit": [("hit", 1.0, 0.0), ("hit", 1.2, 0.0)],
    "ally_hit": [("ally_hit", 1.0, -6.0), ("hit", 1.2, 0.0)],
}

_music_cache: dict = {}


def loud_passage(name: str) -> np.ndarray:
    """2 s of the music around its loudest momentary moment, at game level (stereo)."""
    if name not in _music_cache:
        x, sr = sf.read(str(kit.AUDIO / f"{name}.ogg"), dtype="float64", always_2d=True)
        g = 10 ** ((0.0 if name.startswith("jingle_") else MUSIC_DB) / 20)
        x = x * g
        c = M.momentary_curve(x, sr, hop=441)
        i = int(np.argmax(c)) * 441          # the window ends around here (padded start)
        mid = max(0, i - int(0.2 * sr))       # the window's centre in the file
        a = max(0, mid - int(0.3 * sr))
        seg = x[a:a + 2 * sr]
        _music_cache[name] = (seg, int(mid - a), float(c.max()))
    return _music_cache[name]


def band_energy(x: np.ndarray, sr: int) -> np.ndarray:
    out = []
    for fc in BANDS:
        lo, hi = fc / np.sqrt(2), min(fc * np.sqrt(2), sr * 0.45)
        sos = signal.butter(4, [lo, hi], "bandpass", fs=sr, output="sos")
        y = signal.sosfilt(sos, x, axis=0)
        out.append(np.sum(y ** 2))
    return np.array(out)


def mix_test(name: str, x: np.ndarray, sr: int = 44100) -> list[dict]:
    res = []
    n = max(1, int(0.005 * sr))
    e = np.convolve(x ** 2, np.ones(n) / n, mode="same")
    active = e >= e.max() * 10 ** (-20 / 10)
    idx = np.flatnonzero(active)
    a, b = idx[0], idx[-1] + 1
    ce = band_energy(x[a:b], sr)
    share = ce / max(ce.sum(), 1e-20)
    ok_bands = share >= 0.10
    for mus in PLACES[name]:
        seg, at, mpk = loud_passage(mus)
        seg = seg.copy()
        worst = None
        for start in range(0, max(1, len(seg) - b), int(0.05 * sr)):
            me = band_energy(seg[start + a:start + b].mean(axis=1), sr)
            diff = 10 * np.log10(np.maximum(ce, 1e-20) / np.maximum(me, 1e-20))
            margin = float(diff[ok_bands].max())
            if worst is None or margin < worst[0]:
                best = BANDS[int(np.flatnonzero(ok_bands)[np.argmax(diff[ok_bands])])]
                worst = (margin, best, diff, start)
        margin, best, diff, _ = worst
        L = min(len(x), len(seg) - at)
        cue2 = np.zeros_like(seg)
        cue2[at:at + L, 0] = x[:L]
        cue2[at:at + L, 1] = x[:L]
        mix = seg + cue2
        rise = float(M.momentary_curve(mix, sr, hop=441).max() - M.momentary_curve(seg, sr, hop=441).max())
        res.append({"music": mus, "music_peak": mpk, "margin": margin, "band": best, "rise": rise,
                    "bands": {str(f): round(float(d), 1) for f, d in zip(BANDS, diff)}})
    return res


APART = {
    "good things": ["collect", "card_found", "cheer", "checkpoint", "deliver"],
    "not this way / warning / hurt": ["hurt", "wrong", "locked", "acid_warn"],
    "hits and pops": ["hit", "pop", "defeat", "lump_bump"],
    "buttons": ["click", "back"],
    "boss hits": ["hit", "boss_block", "boss_hit"],
    "guess": ["guess_no", "wrong", "card"],
}


def _env(word: str):
    p = word.split()
    return float(p[1]), float(p[5])


def differences(a: dict, b: dict) -> list[str]:
    d = []
    la, lb = a["seconds"], b["seconds"]
    if max(la, lb) / min(la, lb) >= 1.3:
        d.append(f"length {la:.2f}/{lb:.2f} s")
    ca, cb = a["centroid"], b["centroid"]
    if abs(np.log2(ca / cb)) * 12 >= 4:
        d.append(f"centroid {ca:.0f}/{cb:.0f} Hz")
    wa, wb = a["contour"].split()[0], b["contour"].split()[0]
    if wa != wb:
        d.append(f"contour {a['contour']}/{b['contour']}")
    pa, da = _env(a["envelope"])
    pb, db = _env(b["envelope"])
    if abs(pa - pb) >= 20 or max(da, db) / max(1.0, min(da, db)) >= 1.4:
        d.append(f"envelope peak {pa:.0f}/{pb:.0f} ms, decay {da:.0f}/{db:.0f} ms")
    return d


def run(out: Path) -> dict:
    out.mkdir(parents=True, exist_ok=True)
    fails, data = check.run(verbose=False)
    files = data["files"]
    rep = {"fails": fails, "files": files, "mix": {}, "apart": {}}
    rep["heard"] = {}
    for n in cues.names():
        x, sr = M.read(kit.AUDIO / f"{n}.wav")
        rep["mix"][n] = mix_test(n, x, sr)
        if n in AS_HEARD:
            parts = [M.resample_pitch(M.read(kit.AUDIO / f"{m}.wav")[0], p) * 10 ** (db / 20)
                     for (m, p, db) in AS_HEARD[n]]
            y = np.zeros(max(len(q) for q in parts))
            for q in parts:
                y[:len(q)] += q
            rep["heard"][n] = mix_test(n, y, sr)
    for g, names in APART.items():
        rows = []
        for i, a in enumerate(names):
            for b in names[i + 1:]:
                d = differences(files[a], files[b])
                rows.append({"a": a, "b": b, "differs": d, "ok": len(d) >= 2})
        rep["apart"][g] = rows
    (out / "report.json").write_text(json.dumps(rep, indent=1, ensure_ascii=False, default=float))
    lines = ["# Effects report", ""]
    lines += ["## Over the music (worst place per cue)", "",
              "| cue | level | places | worst music | its peak (LUFS) | best band | margin (dB) | rise (dB) | audible |",
              "|---|---|---|---|---|---|---|---|---|"]
    for n in cues.names():
        r = min(rep["mix"][n], key=lambda q: q["margin"])
        h = min(rep["heard"][n], key=lambda q: q["margin"]) if n in rep["heard"] else None
        ok = (h or r)["margin"] >= MARGIN_MIN
        extra = f" (as heard, {' + '.join(a for a, _, _ in AS_HEARD[n])}: {h['music']} {h['margin']:+.1f})" if h else ""
        lines.append(f"| {n} | {files[n].get('level')} | {len(rep['mix'][n])} | {r['music']} | {r['music_peak']:.1f} | "
                     f"{r['band']} Hz | {r['margin']:+.1f}{extra} | {r['rise']:+.1f} | {'yes' if ok else 'NO'} |")
    lines += ["", "## Pitch range", "", "| cue | pitch | seconds | peak (LUFS) | TP | centroid (Hz) | 2-5 kHz |", "|---|---|---|---|---|---|---|"]
    for n in cues.names():
        mod = cues.load(n)
        if mod.PITCH == (1.0, 1.0):
            continue
        f = files[n]
        lines.append(f"| {n} | 1.0 | {f['seconds']:.3f} | {f['mpeak']:.1f} | {f['tp']:.1f} | {f['centroid']:.0f} | {f['harsh'] * 100:.1f} % |")
        for p, pm in sorted(f["pitch"].items()):
            lines.append(f"| {n} | {p} | {pm['seconds']:.3f} | {pm['mpeak']:.1f} | {pm['tp']:.1f} | {pm['centroid']:.0f} | {pm['harsh'] * 100:.1f} % |")
    lines += ["", "## Told apart", ""]
    for g, rows in rep["apart"].items():
        lines += [f"### {g}", "", "| pair | differs in | ok |", "|---|---|---|"]
        for r in rows:
            lines.append(f"| {r['a']} / {r['b']} | {'; '.join(r['differs']) or '-'} | {'yes' if r['ok'] else 'NO'} |")
        lines.append("")
    (out / "report.md").write_text("\n".join(lines) + "\n")
    return rep
