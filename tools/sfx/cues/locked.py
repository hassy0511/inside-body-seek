"""locked: the ship bumps the goal before it is open ("not yet").

transient: two soft knocks on wood (percussion kit: low wood block + mute conga), 110 ms apart
body:      a felt thump under each knock (a steady 520 Hz sine, 25 ms decay: no glide)
tail:      none
No pitch to speak of: a closed door, not a melody.
"""
from tools.sfx.kit import *

WHEN = "まだ あいて いない ゴールに さわる"
GROUP = "ちゅうい"
LEVEL = "mid"
MAX_S = 0.24
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "なし（木の ノック 2 回）"
WHERE = "どの 場所でも"


def make():
    L = 0.24
    knock = lowpass(drum([(0, "block_lo", 70), (0.11, "block_lo", 62), (0, "conga_mute", 80), (0.11, "conga_mute", 70)], length=L), 2600, 2)
    th = fit(tone(520, None, 0.08, attack=0.001, decay=0.025), L) + fit(at(0.11, tone(520, None, 0.08, attack=0.001, decay=0.025)), L)
    return mix((-5, knock), (0, th))
