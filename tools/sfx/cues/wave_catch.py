"""wave_catch: the ship catches the esophagus' muscle wave and rides it.

transient: a whoosh building up (noise band 300 -> 1800 Hz over 0.3 s)
body:      harp A5 C#6 E6 A6 (the A-major chord upward, 45 ms apart, the first pluck at once
           so the catch is felt at the moment it happens, under the whoosh) — "up we go"
tail:      kalimba A6 and the room
In A major, the esophagus' key.
"""
from tools.sfx.kit import *

WHEN = "しょくどうで きんにくの なみに のる"
GROUP = "いい こと"
LEVEL = "mid"
MAX_S = 0.7
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "A5 C#6 E6 A6（イ長調の 和音を 上へ）"
WHERE = "しょくどう（イ長調）"


def make():
    L = 0.75
    wh = sweep_noise(0.4, 300, 1800, q=1.4, seed=121, attack=0.12, decay=0.08, hold=0.08)
    harp = inst("harp", [(i * 0.045, 0.35, p, 90 + i * 3) for i, p in enumerate(["A5", "C#6", "E6", "A6"])], length=L)
    kal = inst("kalimba", [(0.15, 0.3, "A6", 75)], length=L)
    return room(mix((-8, fit(wh, L)), (0, dip(harp, db=8)), (-9, kal)), 0.18, 0.3)
