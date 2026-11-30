"""Write the table of effects into docs/audio.md (between the sfx-table marks).

Old values (the numpy beeps of OLD_COMMIT, 22 kHz) are measured from git, the
same way as the new files (tools/sfx/measure.py), and shown as "old → new".
"""
from __future__ import annotations

import subprocess
import tempfile
from pathlib import Path

from . import check, cues, kit, measure as M

DOC = kit.ROOT / "docs" / "audio.md"
START = "<!-- sfx-table:start (python -m tools.sfx table) -->"
END = "<!-- sfx-table:end -->"


def old_measures() -> dict:
    from .__main__ import OLD_COMMIT, OLD_NAMES
    out = {}
    with tempfile.TemporaryDirectory() as td:
        for n in OLD_NAMES:
            p = Path(td) / f"{n}.wav"
            p.write_bytes(subprocess.run(["git", "show", f"{OLD_COMMIT}:godot/assets/audio/{n}.wav"],
                                         cwd=kit.ROOT, capture_output=True, check=True).stdout)
            x, sr = M.read(p)
            out[n] = M.measure(x, sr)
    return out


def _cell(old, new, fmt):
    return f"{fmt.format(old)} → {fmt.format(new)}" if old is not None else fmt.format(new)


def text() -> str:
    _, data = check.run(verbose=False)
    files = data["files"]
    old = old_measures()
    lines = [
        "| name | group | when it plays | made of | notes, where | level | seconds | loudness peak (LUFS) | true peak (dBTP) | onset (ms) | 2-5 kHz | centroid (Hz) |",
        "|---|---|---|---|---|---|---|---|---|---|---|---|",
    ]
    order = {g: i for i, g in enumerate(cues.GROUPS)}
    for n in sorted(cues.names(), key=lambda q: (order.get(cues.load(q).GROUP, 9), q)):
        mod = cues.load(n)
        m = files[n]
        o = old.get(n)
        g = lambda k: o[k] if o else None  # noqa: E731
        pitch = "" if mod.PITCH == (1.0, 1.0) else f" (pitch {mod.PITCH[0]:g}-{mod.PITCH[1]:g})"
        lines.append(
            f"| `{n}`{' (new)' if not o else ''} | {mod.GROUP} | {mod.WHEN} | {cues.made_of(mod)} | "
            f"{mod.NOTES}. {mod.WHERE}{pitch} | {mod.LEVEL} ({kit.LEVELS[mod.LEVEL]:.0f}) | "
            f"{_cell(g('seconds'), m['seconds'], '{:.2f}')} | {_cell(g('mpeak'), m['mpeak'], '{:.1f}')} | "
            f"{_cell(g('tp'), m['tp'], '{:.1f}')} | {_cell(g('onset'), m['onset'], '{:.1f}')} | "
            f"{_cell(g('harsh') * 100 if o else None, m['harsh'] * 100, '{:.0f} %')} | "
            f"{_cell(g('centroid'), m['centroid'], '{:.0f}')} |")
    lines.append("")
    lines.append(f"All effect files in godot/assets/audio: {data['bytes']:,} bytes (budget {check.BUDGET:,}). "
                 "Old values (before →) are the numpy beeps of 22 kHz; `(new)` marks a cue that did not exist.")
    return "\n".join(lines)


def write():
    doc = DOC.read_text(encoding="utf-8")
    if START not in doc or END not in doc:
        raise SystemExit(f"{DOC} has no {START} … {END} marks")
    a = doc.index(START) + len(START)
    b = doc.index(END)
    DOC.write_text(doc[:a] + "\n\n" + text() + "\n\n" + doc[b:], encoding="utf-8")
    print(f"wrote the effects table into {DOC.relative_to(kit.ROOT)}")
