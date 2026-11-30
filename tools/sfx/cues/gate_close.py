"""gate_close: a heart valve shuts ("lub-dub").

transient: a soft felt thud (noise 60-400 Hz, 15 ms)
body:      a "dup" — sine 520 -> 300 Hz in 60 ms, and a soft low wood block on top
tail:      a short falling puff of air (noise band 700 -> 250 Hz)
Unpitched; lower and shorter than gate_open.  Callers: 0.9 - 1.2.
"""
from tools.sfx.kit import *

WHEN = "しんぞうの べんが しまる"
GROUP = "ふつうの そうさ"
LEVEL = "soft"
MAX_S = 0.18
ACTION = False
PITCH = (0.9, 1.2)
NOTES = "なし（ひくい 「どっ」）"
WHERE = "しんぞう（変ホ長調）"


def make():
    L = 0.18
    thud = noise(0.05, 60, 400, seed=151, attack=0.001, decay=0.012)
    dup = tone(520, 300, L, attack=0.001, decay=0.04, harmonics=(1.0, 0.4, 0.15), curve=1.5)
    wood = lowpass(drum([(0, "block_lo", 55)], length=L), 1500, 2)
    puff = sweep_noise(0.12, 700, 250, q=1.2, seed=152, attack=0.01, decay=0.03)
    return mix((-16, fit(thud, L)), (0, dup), (-2, wood), (-8, fit(puff, L)))
