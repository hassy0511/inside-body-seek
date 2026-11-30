"""gate_lit: the ship passes one of the esophagus' three narrow places cleanly on the wave.

transient: kalimba pluck
body:      kalimba E6 then A6 (a fourth up, 60 ms apart: "through!"), vibraphone A5 + E6
           under it, softer and a little later, for the glow
tail:      glockenspiel A6 very soft (a glint) and the room
In A major, the esophagus' key.  Different from checkpoint (A octaves on glockenspiel)
and wave_catch (harp chord with a whoosh).
"""
from tools.sfx.kit import *

WHEN = "しょくどうの せまい ところを なみに のった まま きれいに とおる"
GROUP = "いい こと"
LEVEL = "mid"
MAX_S = 0.7
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "E6・A6（4 度 上へ）と A5 E6（イ長調）"
WHERE = "しょくどう（イ長調）"


def make():
    L = 0.7
    kal = inst("kalimba", [(0, 0.2, "E6", 100), (0.06, 0.35, "A6", 104)], length=L)
    vib = inst("vibraphone", [(0.03, 0.45, "A5", 86), (0.03, 0.45, "E6", 80)], length=L)
    glk = inst("glockenspiel", [(0.06, 0.2, "A6", 64)], length=L)
    return room(mix((0, dip(kal, db=6)), (-5, dip(vib, db=6)), (-14, glk)), 0.18, 0.3)
