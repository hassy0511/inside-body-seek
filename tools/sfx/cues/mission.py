"""mission: a mission is done.  A big moment: the first bar of the shared motif.

transient: xylophone strike
body:      the motif's first bar in C, quick: C6 G6 F6 E6 ("long - lo-ong - short - long")
           on xylophone + marimba, marimba C4 and G3 underneath
tail:      a landing chord C6 E6 G6 on vibraphone + celesta C7, ringing 0.5 s, and the room
"""
from tools.sfx.kit import *

WHEN = "ミッションを 1 つ やりとげる"
GROUP = "いい こと"
LEVEL = "big"
MAX_S = 1.3
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "モチーフの 1 小節め C6 G6 F6 E6 → C6 E6 G6（ハ長調）"
WHERE = "どの 場所でも（場所の 曲の 上で ハ長調。めったに ならない）"

Q = 0.13   # one quarter of the motif


def make():
    L = 1.35
    mel = [(0, Q, "C6", 100), (Q, 1.5 * Q, "G6", 105), (2.5 * Q, 0.5 * Q, "F6", 92), (3 * Q, Q, "E6", 100)]
    xyl = inst("xylophone", mel, length=L)
    mar = inst("marimba", mel + [(0, 0.3, "C4", 95), (2.5 * Q, 0.3, "G3", 90), (4 * Q, 0.5, "C4", 100)], length=L)
    land = 4 * Q
    vib = inst("vibraphone", [(land, 0.7, p, 100) for p in ("C6", "E6", "G6")], length=L)
    cel = inst("celesta", [(land, 0.5, "C7", 85)], length=L)
    return room(mix((-2, dip(xyl, db=6)), (0, mar), (-3, vib), (-9, cel)), 0.2, 0.35)
