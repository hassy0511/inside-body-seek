"""defeat: an enemy is defeated (on screen: a squash, a ring and stars).

transient: a round "pop" — sine 220 -> 900 Hz in 30 ms
body:      a puff of smoke (pink noise 300-2500 Hz, 120 ms) and a marimba A5
tail:      glockenspiel A5 then E6 (its bright partials sit high, a sparkle) and the room
"""
from tools.sfx.kit import *

WHEN = "てきを やっつける（ぽんと わと ほし）"
GROUP = "いい こと"
LEVEL = "mid"
MAX_S = 0.5
ACTION = True
PITCH = (0.95, 1.1)
NOTES = "A5、グロッケンの A5・E6（キラッ）"
WHERE = "てきの いる 場所（口・い・しょうちょう など）"


def make():
    L = 0.55
    pop = tone(220, 900, 0.06, attack=0.0008, decay=0.02, harmonics=(1.0, 0.2), curve=2.5)
    puff = noise(0.2, 300, 2500, seed=101, attack=0.004, decay=0.05, color="pink")
    mar = inst("marimba", [(0.02, 0.2, "A5", 95)], length=L)
    glk = inst("glockenspiel", [(0.07, 0.2, "A5", 85), (0.12, 0.2, "E6", 80)], length=L)
    return room(mix((0, fit(pop, L)), (-9, fit(puff, L)), (-6, mar), (-8, glk)), 0.15, 0.25)
