"""Where the game plays effects: every `Sfx.play(...)` in godot/src, and the
names passed through journey.gd's `_sound_once("name", ...)`.

The smoke test (godot/tests/smoke.gd, _check_sfx_files) reads the source the
same way, so the check here and the test in Godot agree.
"""
from __future__ import annotations

import re
from pathlib import Path

from .kit import ROOT

SRC = ROOT / "godot" / "src"
CALL = re.compile(r"(Sfx\.play|_sound_once)\(")
STR = re.compile(r'"([^"\\]*)"')


def is_music(name: str) -> bool:
    return name.startswith("jingle_") or name.startswith("bgm_") or name == "clear"


def _args(line: str, start: int) -> str:
    depth, i = 1, start
    while i < len(line) and depth:
        if line[i] == "(":
            depth += 1
        elif line[i] == ")":
            depth -= 1
        i += 1
    return line[start:i - 1]


def _first_arg(args: str) -> str:
    depth = 0
    for i, ch in enumerate(args):
        if ch in "([":
            depth += 1
        elif ch in ")]":
            depth -= 1
        elif ch == "," and depth == 0:
            return args[:i]
    return args


def sites() -> list[dict]:
    """[{file, line, call, args, names}] — names are the effect names (string
    literals in the first argument), music names left out."""
    out = []
    for f in sorted(SRC.rglob("*.gd")):
        for no, line in enumerate(f.read_text(encoding="utf-8").splitlines(), start=1):
            code = line.split("#", 1)[0] if '"' not in line.split("#", 1)[0] else line
            for m in CALL.finditer(line):
                if "#" in line[: m.start()] and line[: m.start()].count('"') % 2 == 0:
                    continue        # inside a comment
                if m.group(1) == "_sound_once" and line.lstrip().startswith("func "):
                    continue
                args = _args(line, m.end())
                names = [n for n in STR.findall(_first_arg(args)) if not is_music(n)]
                if not names and not STR.findall(_first_arg(args)) and m.group(1) == "Sfx.play":
                    names = []      # a variable (journey.gd's _sound_once passes it on)
                out.append({"file": str(f.relative_to(ROOT)), "line": no, "call": m.group(1),
                            "args": args.strip(), "names": names})
    return out


def played_names() -> set[str]:
    return {n for s in sites() for n in s["names"]}
