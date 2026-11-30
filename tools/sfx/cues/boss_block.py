"""boss_block: a bubble shot hits the boss while its shield is up ("doesn't work yet").
Can come three times a second, so it is short and soft.

transient: a soft rubber tap (mute conga, low-passed)
body:      a "boing" that bounces off upward — sine 600 -> 950 Hz with a quick wobble
tail:      none
Rises and wobbles, where hit falls: "bounced off" versus "got it".
"""
from tools.sfx.kit import *

WHEN = "まだ かたい ボスに あわの たまが はねかえる"
GROUP = "ボス"
LEVEL = "soft"
MAX_S = 0.16
ACTION = True
PITCH = (1.0, 1.0)
NOTES = "なし（600→950 Hz の ゆれる すべり）"
WHERE = "ボスの いる 場面（ニ短調）"


def make():
    L = 0.16
    tap = lowpass(drum([(0, "conga_mute", 70)], length=L), 1500, 2)
    boing = tone(600, 950, L, attack=0.002, decay=0.04, harmonics=(1.0, 0.2), curve=1.5, vibrato=(28.0, 0.8))
    return mix((-4, tap), (0, boing))
