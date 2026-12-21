"""barrier_up: the score passes a mark and a barrier ring closes round the ship ("しゃきーん").

The biggest answer of the ride (twice a ride at most), so it is a big cue: it has to be heard over
the beads, the music and a bump.

transient: a short rising swell of air (noise band 500 -> 3500 Hz over 0.14 s: the ring sweeping round)
body:      vibraphone + celesta A5 -> E6 -> A6 (the open fifth and the octave of A, 70 ms apart:
           solid, "a shield"), marimba A4 under the first note, glockenspiel doubling the top A6
tail:      the top A rings for half a second with the room
The same cue sounds once in the stomach's first second, when the rings carried from the ride close
round the ship again (level.gd, _barrier_tick): the child hears "these are the ones I won".
In A major, the esophagus' key.  It shares the note A with checkpoint (A octaves struck together,
"safe") but climbs; goal_open (C pentatonic harp run) does not sound in the esophagus' ride.
"""
from tools.sfx.kit import *

WHEN = "しょくどうで つぶの 点が しるしを こえて、船の まわりに バリアの わが 1 まい できる。い（胃）の はじめに、もって きた バリアの わが 船に つく（1 回）"
GROUP = "いい こと"
LEVEL = "big"
MAX_S = 0.9
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "A5・E6・A6（A の 5 度と オクターブを 上へ）と A4"
WHERE = "しょくどう（イ長調）・い（胃）の はじめ"


def make():
    L = 0.9
    notes = [(0.06, 0.2, "A5", 100), (0.13, 0.2, "E6", 104), (0.2, 0.6, "A6", 112)]
    vib = inst("vibraphone", notes, length=L)
    cel = inst("celesta", notes, length=L)
    glk = inst("glockenspiel", [(0.2, 0.4, "A6", 84)], length=L)
    mar = inst("marimba", [(0.06, 0.3, "A4", 96)], length=L)
    sw = sweep_noise(0.2, 500, 3500, q=1.3, seed=617, attack=0.11, decay=0.05)
    return room(mix((-10, fit(sw, L)), (0, dip(vib, db=6)), (-3, dip(cel, db=6)), (-9, glk), (-6, mar)), 0.2, 0.35)
