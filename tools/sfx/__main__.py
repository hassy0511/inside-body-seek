"""python -m tools.sfx build [names...] | check | table | list | report <dir> | sheet [--before DIR] [out.png]

  build   makes godot/assets/audio/<name>.wav from tools/sfx/cues/<name>.py (all when no names),
          writes a .import for a new name, records the recipe and file hash in tools/sfx/built.json,
          then runs the check.
  check   measures every shipped effect against the rules (tools/sfx/check.py);
          prints SFX: OK or the failures.
  table   writes the table of effects into docs/audio.md (between the sfx-table marks).
  list    prints the cue names.
  report  writes report.md / report.json to <dir>: the mix over the music, the pitch range,
          the pairs told apart (tools/sfx/report.py).
  sheet   writes docs/screenshots/sfx_before_after.png: old above new.  The old files come
          from git (the commit before tools/sfx, OLD_COMMIT) unless --before DIR is given.
"""
from __future__ import annotations

import hashlib
import json
import subprocess
import sys
import tempfile
from pathlib import Path

from . import build as B, check as C, cues, kit

OLD_COMMIT = "774c65a"   # the last commit with the numpy beeps (tools/gen_audio.py)
OLD_NAMES = ["beep", "boss_down", "boss_hit", "boss_roar", "boss_weak", "card", "checkpoint", "cheer",
             "click", "collect", "deliver", "gate_close", "gate_open", "goal_open", "heal", "hit", "hurt",
             "locked", "mission", "pop", "quiz_ok", "shoot", "wrong"]


def _report_check() -> int:
    fails, _ = C.run(verbose=True)
    for f in fails:
        print(f"  FAIL {f}")
    print("SFX: OK" if not fails else f"SFX: FAIL ({len(fails)})")
    return 1 if fails else 0


def _old_files(dest: Path) -> Path:
    for n in OLD_NAMES:
        data = subprocess.run(["git", "show", f"{OLD_COMMIT}:godot/assets/audio/{n}.wav"], cwd=kit.ROOT,
                              capture_output=True, check=True).stdout
        (dest / f"{n}.wav").write_bytes(data)
    return dest


def main(argv: list[str]) -> int:
    if not argv or argv[0] in ("-h", "--help", "help"):
        print(__doc__)
        return 0
    cmd, args = argv[0], argv[1:]
    if cmd == "list":
        print("\n".join(cues.names()))
        return 0
    if cmd == "build":
        names = args or cues.names()
        unknown = [n for n in names if n not in cues.names()]
        if unknown:
            print(f"no recipe: {', '.join(unknown)}")
            return 2
        man = json.loads(C.MANIFEST.read_text()) if C.MANIFEST.exists() else {}
        for n in names:
            p = B.build(n)
            man[n] = {"recipe": C.recipe_hash(n), "md5": hashlib.md5(p.read_bytes()).hexdigest()}
            print(f"  {n}.wav  {p.stat().st_size:,} bytes")
        man = {k: man[k] for k in sorted(man) if k in cues.names()}
        C.MANIFEST.write_text(json.dumps(man, indent=1) + "\n")
        return _report_check()
    if cmd == "check":
        return _report_check()
    if cmd == "table":
        from . import table
        table.write()
        return 0
    if cmd == "report":
        from . import report
        out = Path(args[0]) if args else kit.OUT / "report"
        rep = report.run(out)
        print(f"report: {out / 'report.md'}")
        return 1 if rep["fails"] else 0
    if cmd == "sheet":
        from . import pictures
        before = None
        rest = []
        i = 0
        while i < len(args):
            if args[i] == "--before":
                before = Path(args[i + 1])
                i += 2
            else:
                rest.append(args[i])
                i += 1
        out = Path(rest[0]) if rest else kit.ROOT / "docs" / "screenshots" / "sfx_before_after.png"
        with tempfile.TemporaryDirectory() as td:
            old = before or _old_files(Path(td))
            pictures.sheet(cues.names(), kit.AUDIO, old, out)
        print(f"sheet: {out}")
        return 0
    print(f"unknown command {cmd!r}\n{__doc__}")
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
