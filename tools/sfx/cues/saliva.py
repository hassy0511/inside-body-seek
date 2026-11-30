"""saliva: the ship picks up a shining saliva drop in the mouth ("ぴちょん").

transient: the celesta's hammer
body:      a water drop: sine 700 -> 1500 Hz in 40 ms (the classic "plip"), with celesta
           D6 then A6 45 ms later (a fifth up: rises, like collect but wetter)
tail:      a second smaller plip (sine 900 -> 1700 Hz) and the room
D and A: in the mouth's key (D major) and the esophagus' (A major).
"""
from tools.sfx.kit import *

WHEN = "くちで だえきの しずくを ひろう"
GROUP = "いい こと"
LEVEL = "soft"
MAX_S = 0.24
ACTION = True
PITCH = (1.0, 1.0)
NOTES = "D6・A6（5 度 上へ）と 700→1500 Hz の すべり"
WHERE = "くち（ニ長調）"


def make():
    L = 0.24
    plip = tone(700, 1500, 0.08, attack=0.0015, decay=0.03, harmonics=(1.0, 0.1), curve=0.6)
    plip2 = at(0.1, tone(900, 1700, 0.06, attack=0.002, decay=0.02, curve=0.6))
    cel = dip(inst("celesta", [(0, 0.05, "D6", 88), (0.045, 0.15, "A6", 96)], length=L), db=10)
    return room(mix((0, fit(plip, L)), (-8, fit(plip2, L)), (-4, cel)), 0.12, 0.12)
