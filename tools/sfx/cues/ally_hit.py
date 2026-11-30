"""ally_hit: a friend (white blood cell) bumps an enemy for the ship.

transient: a soft punch — mute conga, low-passed
body:      an upward "whup" (sine 260 -> 520 Hz) that swells over 25 ms and dies over 60 ms,
           behind the punch (its attack is shaped here: the limiter takes 3 dB, not 7), and a wood block
tail:      a short puff (noise 400-1800 Hz) and the room
Friendly action: up, short, no melody.
It always sounds with another cue: the friend's bump calls the enemy's take_hit() first,
which plays hit (x1.2) or, on the last bump, defeat.  So friend.gd plays it 6 dB under its
level, as an accent on top of that cue (two full-level cues in one frame passed full scale:
ally_hit + hit x1.2 +0.6 dBTP, ally_hit + defeat +2.2 dBTP).
"""
from tools.sfx.kit import *

WHEN = "なかま（はっけっきゅう）が てきを おしかえす"
GROUP = "いい こと"
LEVEL = "mid"
MAX_S = 0.25
ACTION = True
PITCH = (1.0, 1.0)
NOTES = "なし（260→520 Hz の すべり）"
WHERE = "けっかんなど はっけっきゅうの いる 場所"


def make():
    L = 0.28
    punch = lowpass(drum([(0, "conga_mute", 100), (0.005, "block_hi", 55)], length=L), 2600, 2)
    whup = tone(260, 520, 0.12, attack=0.025, decay=0.06, harmonics=(1.0, 0.3), curve=2.0)
    puff = noise(0.12, 400, 1800, seed=131, attack=0.005, decay=0.03, color="pink")
    return room(mix((-10, punch), (0, fit(whup, L)), (-10, fit(puff, L))), 0.1, 0.15)
