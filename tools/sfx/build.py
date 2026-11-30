"""Build one cue: recipe -> finish -> godot/assets/audio/<name>.wav (+ .import for a new name)."""
from __future__ import annotations

import hashlib
import wave
from pathlib import Path

import numpy as np

from . import cues, kit


def render(name: str) -> np.ndarray:
    mod = cues.load(name)
    x = mod.make()
    return kit.finish(x, mod.LEVEL, max_s=mod.MAX_S, ceil_db=kit.ceiling(mod))


def write_wav(path: Path, y: np.ndarray):
    pcm = kit.to_int16(y)
    tmp = path.with_name(path.name + ".tmp")
    with wave.open(str(tmp), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(kit.SR)
        w.writeframes(pcm.tobytes())
    tmp.replace(path)


def _uid(name: str) -> str:
    v = int.from_bytes(hashlib.sha256(("sfx:" + name).encode()).digest()[:8], "little") & ((1 << 63) - 1)
    chars = "abcdefghijklmnopqrstuvwxy" + "012345678"   # Godot's ResourceUID alphabet (base 34)
    s = ""
    while True:
        s = chars[v % 34] + s
        v //= 34
        if v == 0:
            break
    return "uid://" + s


def write_import(path: Path) -> Path:
    """Keep an existing .import (and its uid); write one like the others for a new name."""
    imp = path.with_name(path.name + ".import")
    if imp.exists():
        return imp
    res = f"res://assets/audio/{path.name}"
    md5 = hashlib.md5(res.encode()).hexdigest()
    dest = f"res://.godot/imported/{path.name}-{md5}.sample"
    text = (
        "[remap]\n\n"
        'importer="wav"\n'
        'type="AudioStreamWAV"\n'
        f'uid="{_uid(path.stem)}"\n'
        f'path="{dest}"\n\n'
        "[deps]\n\n"
        f'source_file="{res}"\n'
        f'dest_files=["{dest}"]\n\n'
        "[params]\n\n"
        "force/8_bit=false\nforce/mono=false\nforce/max_rate=false\nforce/max_rate_hz=44100\n"
        "edit/trim=false\nedit/normalize=false\n"
        "edit/loop_mode=0\nedit/loop_begin=0\nedit/loop_end=-1\n"
        "compress/mode=2\n"
    )
    tmp = imp.with_name(imp.name + ".tmp")
    tmp.write_text(text)
    tmp.replace(imp)
    return imp


def build(name: str) -> Path:
    y = render(name)
    path = kit.AUDIO / f"{name}.wav"
    write_wav(path, y)
    write_import(path)
    return path
