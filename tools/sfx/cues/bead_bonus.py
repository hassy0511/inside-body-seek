"""bead_bonus: the ship has taken a whole string of mucus beads on the esophagus' wave ("きらん").

It follows the last bead_pick of the string by nothing, so it has to read as "more than a bead":
a real little chime with a pitch, where the bead is an unpitched drop.

transient: celesta strike
body:      celesta C#6 -> E6 -> A6 rolled 35 ms apart (the A major chord going up: "all of them!"),
           kalimba A5 under the first note for the body
tail:      short (the last note is cut at 0.25 s) and a little room: it can come every two seconds
In A major, the esophagus' key.  Higher and quicker than gate_lit (kalimba E6 A6 with a vibraphone
glow, 0.66 s), which now belongs to the big bead.
"""
from tools.sfx.kit import *

WHEN = "しょくどうの なみの 上で つぶの ひも 1 本を ぜんぶ とる"
GROUP = "いい こと"
LEVEL = "mid"
MAX_S = 0.4
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "C#6・E6・A6（イ長調の 和音を 上へ）と A5"
WHERE = "しょくどう（イ長調）"


def make():
    L = 0.38
    cel = inst("celesta", [(0, 0.12, "C#6", 92), (0.035, 0.12, "E6", 98), (0.07, 0.22, "A6", 104)], length=L)
    kal = inst("kalimba", [(0, 0.2, "A5", 84)], length=L)
    return room(mix((0, dip(cel, db=6)), (-7, dip(kal, db=6))), 0.14, 0.25)
