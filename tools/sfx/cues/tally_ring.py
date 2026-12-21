"""tally_ring: at the door, one barrier ring pops into the arrival tally ("ちん").

The smaller sibling of barrier_up: the child hears again, once per barrier, what was won on the
ride.  It plays over the clear jingle and at most twice 0.4 s apart, so it is short, has no swell
and no low note.

transient: glockenspiel strike
body:      vibraphone E6 -> A6 (the top two notes of barrier_up's A5 E6 A6, 50 ms apart)
tail:      the A rings for a quarter of a second with a little room
In A major, the esophagus' key.
"""
from tools.sfx.kit import *

WHEN = "しょくどうに ついた ときの かぞえで、とった バリアの しるしが 1 つ ともる"
GROUP = "いい こと"
LEVEL = "mid"
MAX_S = 0.45
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "E6・A6（barrier_up の 上の 2 音）"
WHERE = "しょくどう（イ長調）"


def make():
    L = 0.42
    vib = inst("vibraphone", [(0, 0.1, "E6", 96), (0.05, 0.28, "A6", 108)], length=L)
    glk = inst("glockenspiel", [(0.05, 0.2, "A6", 80)], length=L)
    return room(mix((0, dip(vib, db=6)), (-8, glk)), 0.14, 0.25)
