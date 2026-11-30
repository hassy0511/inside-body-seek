"""cheer: a friend is cheered by the ship (its face lights up and hearts float).

transient: a light shaker
body:      pizzicato + marimba G5 D6 G6 hopping up (45 ms apart: "yay!"),
           open fifth and octave (no third, so it fits most places' keys)
           and celesta G6 D7 G7 on top (the bright part that carries over a jingle), its
           2-5 kHz turned down 10 dB, and the whole mix's 2-5 kHz down 6 dB more gently
           (26 % in 2-5 kHz before, 12 % now: it can come often, see below; any lower and
           the cue sinks under the exit screen's jingle)
tail:      kalimba G6 and the room
Callers play it at 1.0 (first cheer) and at 1.1 and 6 dB softer on every later touch of a
friend already cheered (the ship slides along a wall cell and touches it again and again).
"""
from tools.sfx.kit import *

WHEN = "なかまを おうえんする（顔が わらって ハートが でる）・からだから でる 画面で かんじゃさんが げんきに なる"
GROUP = "いい こと"
LEVEL = "mid"
MAX_S = 0.38
ACTION = False
PITCH = (1.0, 1.1)
NOTES = "G5 D6 G6 と 1 オクターブ 上（ひらいた 5 度と オクターブ）"
WHERE = "なかまの いる 場所（い・しょうちょう・けっかん など）、からだから でる 画面（ハ長調の 短い 曲の 上）"


def make():
    L = 0.4
    notes = [(i * 0.045, 0.1, p, 96 + i * 4) for i, p in enumerate(["G5", "D6", "G6"])]
    piz = inst("pizzicato", notes, length=L)
    mar = inst("marimba", notes, length=L)
    cel = inst("celesta", [(t, d, nm(p) + 12, v - 10) for (t, d, p, v) in notes], length=L)
    kal = inst("kalimba", [(0.09, 0.2, "G6", 85)], length=L)
    shk = lowpass(drum([(0, "shaker", 60), (0.045, "shaker", 50)], length=L), 9000, 2)
    return room(dip(mix((0, piz), (-2, mar), (-5, dip(cel, db=10)), (-8, kal), (-18, shk)), db=6), 0.12, 0.18)
