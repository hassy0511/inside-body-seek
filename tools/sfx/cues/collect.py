"""collect: a pickup (food bits, oxygen...) is taken.  Comes in bursts.

transient: the celesta's hammer
body:      celesta C6 then G6 45 ms later (a fifth up: rises, no third; both under 2 kHz)
tail:      glockenspiel G6 very soft (its sound sits above 5 kHz: a glint) and the room
Callers shift pitch 0.95 - 1.2 at random, so it never sits in a key for long.
"""
from tools.sfx.kit import *

WHEN = "たべものの つぶや さんその つぶを ひろう"
GROUP = "いい こと"
LEVEL = "soft"
MAX_S = 0.22
ACTION = True
PITCH = (0.95, 1.2)
NOTES = "C6・G6（5 度 上へ。ピッチが ばらつくので 調に とどまらない）"
WHERE = "ひろいものの ある 場所（口・い・しょうちょう・はい など）"


def make():
    L = 0.24
    cel = inst("celesta", [(0, 0.05, "C6", 92), (0.045, 0.15, "G6", 100)], length=L)
    glk = inst("glockenspiel", [(0.045, 0.1, "G6", 70)], length=L)
    cel = dip(cel, db=10)
    return room(mix((0, cel), (-14, glk)), 0.12, 0.12)
