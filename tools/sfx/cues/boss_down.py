"""boss_down: the boss is defeated.  The cartoon villain deflates, then a pop and sparkles.

transient: tuba attack
body:      tuba (and bassoon an octave up) "wah - wah - wah - waaah": D3 C#3 C3 then B2
           sliding down with a wobble (the villain gives up)
tail:      at 0.85 s a big round pop (sine 180 -> 900 Hz) and a puff, then glockenspiel
           and celesta D6 A6 D7 sparkling, and the room
"""
from tools.sfx.kit import *

WHEN = "ボスを やっつける"
GROUP = "ボス"
LEVEL = "big"
MAX_S = 1.5
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "D3 C#3 C3 B2（さがって ゆれる）→ D6 A6 D7（キラキラ）"
WHERE = "ボスの いる 場面（ニ短調）"


def make():
    L = 1.55
    wob = [(0.1 + 0.04 * k, (-0.6 if k % 2 else 0.0) - 0.15 * k) for k in range(10)]
    line = [(0, 0.16, "D3", 100), (0.19, 0.16, "C#3", 100), (0.38, 0.16, "C3", 100),
            (0.57, 0.34, "B2", 105, wob)]
    tuba = inst("tuba", line, length=L, bend_range=4)
    bsn = inst("bassoon", [(t, d, nm(p) + 12, v - 5, *b) for (t, d, p, v, *b) in line], length=L, bend_range=4)
    tp = 0.85
    pop = at(tp, tone(180, 900, 0.07, attack=0.001, decay=0.025, harmonics=(1.0, 0.2), curve=2.5), L)
    puff = at(tp, noise(0.25, 300, 2500, seed=181, attack=0.005, decay=0.06, color="pink"), L)
    spark = [(tp + 0.05, 0.3, "D6", 90), (tp + 0.1, 0.3, "A6", 90), (tp + 0.15, 0.3, "D7", 95)]
    glk = inst("glockenspiel", spark, length=L)
    cel = inst("celesta", spark, length=L)
    return room(mix((-2, tuba), (0, bsn), (-2, pop), (-10, puff), (-8, glk), (-4, cel)), 0.15, 0.3)
