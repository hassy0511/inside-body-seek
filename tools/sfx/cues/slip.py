"""slip: a saliva drop lets the ship slide past a bump and stay on the wave ("つるん").

transient: a tiny wet tick (noise 1-3 kHz, 2 ms)
body:      a quick slippery slide up: sine 500 -> 1300 Hz in 0.12 s with a soft 2nd harmonic,
           then a little drop back to 1000 Hz (the "ん")
tail:      harp A5 plucked at the top, soft, and the room
"""
from tools.sfx.kit import *

WHEN = "だえきの しずくで つるんと すべって なみから おちない"
GROUP = "いい こと"
LEVEL = "mid"
MAX_S = 0.45
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "A5（ハープ）と 500→1300→1000 Hz の すべり"
WHERE = "しょくどう（イ長調）"


def make():
    L = 0.45
    tick = noise(0.02, 1000, 3000, seed=231, attack=0.0005, decay=0.002)
    up = tone(500, 1300, 0.13, attack=0.003, decay=0.2, harmonics=(1.0, 0.15), curve=0.7)
    down = at(0.12, tone(1300, 1000, 0.12, attack=0.002, decay=0.04, harmonics=(1.0, 0.1)))
    harp = inst("harp", [(0.11, 0.3, "A5", 88)], length=L)
    return room(mix((-14, fit(tick, L)), (0, fit(up, L)), (-2, fit(down, L)), (-6, dip(harp, db=6))), 0.15, 0.25)
