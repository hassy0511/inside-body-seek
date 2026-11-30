"""valve_pass: the ship passes an open heart valve (counted for the mission).

transient: a soft swish (noise band sweeping 500 -> 2000 Hz) = blood rushing through
body:      marimba Bb4 then Eb5 (a fourth up: "through!")
tail:      vibraphone Eb6 soft, and the room
Notes from E-flat major, the heart's music.
"""
from tools.sfx.kit import *

WHEN = "しんぞうの べんを とおりぬける"
GROUP = "いい こと"
LEVEL = "mid"
MAX_S = 0.55
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "Bb4 → Eb5、Eb6（変ホ長調）"
WHERE = "しんぞう（変ホ長調）"


def make():
    L = 0.6
    swish = sweep_noise(0.3, 500, 2000, q=1.5, seed=51, attack=0.04, decay=0.08)
    mar = inst("marimba", [(0.03, 0.2, "Bb4", 95), (0.1, 0.3, "Eb5", 105)], length=L)
    vib = inst("vibraphone", [(0.1, 0.3, "Eb6", 70)], length=L)
    return room(mix((-8, fit(swish, L)), (0, mar), (-10, vib)), 0.15, 0.25)
