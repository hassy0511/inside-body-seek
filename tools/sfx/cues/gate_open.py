"""gate_open: a heart valve swings open (4 valves, on the heartbeat, again and again).

transient: a soft wooden flap (low wood block, very soft, low-passed)
body:      an airy "fwoo" — noise band rising 250 -> 900 Hz over 0.2 s
tail:      none: the valves keep going, so it stays in the background
Unpitched.  Callers play valve i at 0.9 + 0.1 i (0.9 - 1.2): the same flap, larger or smaller.
"""
from tools.sfx.kit import *

WHEN = "しんぞうの べんが ひらく"
GROUP = "ふつうの そうさ"
LEVEL = "soft"
MAX_S = 0.22
ACTION = False
PITCH = (0.9, 1.2)
NOTES = "なし（空気の 音と 木の 音）"
WHERE = "しんぞう（変ホ長調）"


def make():
    L = 0.22
    flap = lowpass(drum([(0, "block_lo", 45)], length=L), 1200, 2)
    fwoo = sweep_noise(L, 250, 900, q=1.3, seed=141, attack=0.05, decay=0.06, hold=0.05)
    return mix((-6, flap), (0, fwoo))
