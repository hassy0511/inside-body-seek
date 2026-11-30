"""bubble_bump: the ship bumps a bubble of swallowed air in the esophagus ("ぽよん").

transient: a soft puff (noise 400-1600 Hz, 6 ms attack)
body:      a round, wobbly "boing" that goes up and settles: sine 600 -> 900 Hz with a slow
           9 Hz wobble and a 10 ms soft attack (airier and higher than lump_bump)
tail:      a tiny bubble blip (sine 1200 -> 1500 Hz, 40 ms) and no room (it can come in runs)
"""
from tools.sfx.kit import *

WHEN = "しょくどうで のみこんだ くうきの あわに ぶつかる"
GROUP = "ちゅうい"
LEVEL = "soft"
MAX_S = 0.22
ACTION = True
PITCH = (1.0, 1.0)
NOTES = "なし（600→900 Hz の ゆれる すべり）"
WHERE = "しょくどう（イ長調）"


def make():
    L = 0.22
    puff = noise(0.05, 400, 1600, seed=241, attack=0.001, decay=0.012)
    boing = tone(600, 900, L, attack=0.004, decay=0.07, harmonics=(1.0, 0.2), curve=2.0, vibrato=(9.0, 0.8))
    blip = at(0.09, tone(1200, 1500, 0.05, attack=0.002, decay=0.012))
    return mix((-8, fit(puff, L)), (0, boing), (-12, fit(blip, L)))
