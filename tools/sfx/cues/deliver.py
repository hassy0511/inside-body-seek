"""deliver: food is delivered to a villus (じゅうもう) in the small intestine.

transient: a soft "plop" — sine 420 -> 160 Hz in 40 ms (something set down)
body:      marimba G4, D5, G5 rolled upward (open fifth and octave: warm, no third)
tail:      pizzicato G5 and the room
"""
from tools.sfx.kit import *

WHEN = "えいようを じゅうもうに とどける"
GROUP = "いい こと"
LEVEL = "mid"
MAX_S = 0.7
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "G4 D5 G5（ひらいた 5 度と オクターブ）"
WHERE = "しょうちょう（ト ドリア）"


def make():
    L = 0.75
    plop = tone(420, 160, 0.08, attack=0.001, decay=0.025, harmonics=(1.0, 0.15), curve=2.0)
    mar = inst("marimba", [(0.04, 0.4, "G4", 100), (0.09, 0.4, "D5", 100), (0.14, 0.4, "G5", 105)], length=L)
    piz = inst("pizzicato", [(0.14, 0.2, "G5", 90)], length=L)
    return room(mix((-4, fit(plop, L)), (0, mar), (-8, piz)), 0.15, 0.3)
