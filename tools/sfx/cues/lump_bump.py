"""lump_bump: the ship bumps a food lump in the esophagus (it slows down).

transient: a soft squelch (band-passed noise 200-1200 Hz, 25 ms)
body:      a rubbery "boing" that bounces up — sine 380 -> 600 Hz with a 20 Hz wobble
           and a 15 ms soft attack (squishy, not a hit)
tail:      none (dry): it can come in quick runs
"""
from tools.sfx.kit import *

WHEN = "しょくどうで たべものの かたまりに ぶつかる"
GROUP = "ちゅうい"
LEVEL = "soft"
MAX_S = 0.22
ACTION = True
PITCH = (1.0, 1.0)
NOTES = "なし（380→600 Hz の ゆれる すべり）"
WHERE = "しょくどう（イ長調）"


def make():
    L = 0.22
    sq = noise(0.06, 200, 1200, seed=111, attack=0.001, decay=0.015)
    boing = tone(380, 600, L, attack=0.015, decay=0.06, harmonics=(1.0, 0.35, 0.12), vibrato=(20.0, 1.0))
    return mix((-6, fit(sq, L)), (0, boing))
