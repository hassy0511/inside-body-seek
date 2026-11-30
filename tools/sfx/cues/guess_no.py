"""guess_no: on the guess screen, a place the child picked was not the cause.
Not a mistake ("not here — try another one"), so it is not `wrong`: light and level.

transient: a soft felt tap (band-passed noise 300-1500 Hz, 10 ms)
body:      kalimba G5 twice, 110 ms apart ("pon-pon"), the first over a soft marimba G4
tail:      the kalimba ring and the room
Level (the same note twice), where wrong falls.
"""
from tools.sfx.kit import *

WHEN = "よそうの 画面で えらんだ ところが 原因では なかった（まちがいでは ない）"
GROUP = "画面"
LEVEL = "mid"
MAX_S = 0.4
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "G5 を 2 回（ヘ長調の 画面に ある 音）"
WHERE = "よそうの 画面（ヘ長調）"


def make():
    L = 0.45
    tap = noise(0.03, 300, 1500, seed=81, attack=0.001, decay=0.006)
    kal = inst("kalimba", [(0, 0.1, "G5", 85), (0.11, 0.25, "G5", 78)], length=L)
    mar = inst("marimba", [(0, 0.15, "G4", 70)], length=L)
    return room(mix((-14, fit(tap, L)), (0, kal), (-8, mar)), 0.12, 0.2)
