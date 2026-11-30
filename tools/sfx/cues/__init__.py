"""One recipe per cue.  Each module defines:

WHEN    when it plays, in the owner's words (Japanese; the listening page shows it)
GROUP   ふつうの そうさ / いい こと / ちゅうい / ボス / 画面
LEVEL   soft / mid / big  (tools.sfx.kit.LEVELS)
MAX_S   the longest it may be (seconds)
ACTION  True: action feedback, the first sound within 5 ms (else 15 ms)
PITCH   (lowest, highest) pitch_scale its callers use
NOTES   the notes it uses (Japanese)
WHERE   where it is heard (and the music's key there)
make()  -> mono float array at 44.1 kHz (before finishing)
The module docstring says what it is made of (transient, body, tail).
"""
from __future__ import annotations

import importlib
import pkgutil
from pathlib import Path

GROUPS = ["ふつうの そうさ", "いい こと", "ちゅうい", "ボス", "画面"]


def names() -> list[str]:
    here = Path(__file__).parent
    return sorted(m.name for m in pkgutil.iter_modules([str(here)]) if not m.name.startswith("_"))


def load(name: str):
    return importlib.import_module(f"tools.sfx.cues.{name}")


def made_of(mod) -> str:
    """The docstring's layer lines, joined (for the table)."""
    lines = [l.strip() for l in (mod.__doc__ or "").splitlines()]
    out, cur = [], None
    for l in lines:
        if l.split(":")[0] in ("transient", "body", "tail") and ":" in l:
            cur = l
            out.append(cur)
        elif cur is not None and l and not l.split(":")[0] in ("transient", "body", "tail"):
            if out and l and not l[0].isupper():
                out[-1] += " " + l
            else:
                cur = None
        else:
            cur = None
    return "; ".join(" ".join(o.split()) for o in out)
