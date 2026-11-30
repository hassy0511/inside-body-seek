"""wrong: a quiz answer is wrong / the brain's nerve order was wrong.
Short, soft, low — a cartoon "uh-oh", never a buzzer.

transient: pizzicato pluck
body:      pizzicato E5 then C5 over marimba E4 then C4 (a third down, "uh-oh"), with a soft
           sine under the second note that sags 523 -> 466 Hz (a little droop)
tail:      the room
"""
from tools.sfx.kit import *

WHEN = "クイズの こたえが ちがう・しんけいの じゅんばんが ちがう"
GROUP = "ちゅうい"
LEVEL = "mid"
MAX_S = 0.5
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "E5 → C5（ト長調にも 変ロ リディアにも ある 音）"
WHERE = "カルテの クイズ（ト長調）、のう（変ロ リディア）"


def make():
    L = 0.55
    piz = inst("pizzicato", [(0, 0.12, "E5", 100), (0.15, 0.25, "C5", 100)], length=L)
    mar = inst("marimba", [(0, 0.12, "E4", 80), (0.15, 0.25, "C4", 85)], length=L)
    sag = at(0.15, tone(523, 466, 0.3, attack=0.01, decay=0.1, harmonics=(1.0, 0.3, 0.1)))
    return room(mix((0, piz), (-3, mar), (-9, fit(sag, L))), 0.12, 0.2)
