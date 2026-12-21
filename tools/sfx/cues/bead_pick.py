"""bead_pick: the ship takes one mucus bead on the esophagus' wave ("ぷち").

It plays up to three times a second for a whole ride (about 20 s), so it is a small soft
sound with no musical pitch and no tail: nothing to pile up, nothing to clash with the music.

transient: a tiny wet tick (noise 700-1800 Hz, 2 ms)
body:      a little drop: two inharmonic partials (1 : 2.32, no musical pitch) gliding up
           560 -> 940 Hz in 30 ms, the upper one softer and dying first
tail:      none (dry): a run of beads never smears
"""
from tools.sfx.kit import *

WHEN = "しょくどうの なみの 上で ねんえきの つぶを 1 つ とる"
GROUP = "ふつうの そうさ"
LEVEL = "soft"
MAX_S = 0.12
ACTION = True
PITCH = (1.0, 1.0)
NOTES = "なし（ふぞろいな 2 つの 音の しずく、560→940 Hz の すべり）"
WHERE = "しょくどう（イ長調）"


def make():
    L = 0.1
    tick = noise(0.012, 700, 1800, seed=411, attack=0.0005, decay=0.002)
    low = tone(560, 940, 0.07, attack=0.0015, decay=0.022, curve=0.6)
    high = tone(560 * 2.32, 940 * 2.32, 0.05, attack=0.001, decay=0.011, curve=0.6)
    return mix((-12, fit(tick, L)), (0, fit(low, L)), (-9, fit(high, L)))
