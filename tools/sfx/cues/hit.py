"""hit: a bubble shot hits an enemy (and an enemy that is hit but not yet out).

transient: a wooden tock (percussion kit: low wood block), low-passed at 2.5 kHz
body:      a little drum skin: sine 640 -> 320 Hz in 50 ms, with a soft 2nd harmonic
tail:      a short thump of low noise (lowpass 500 Hz) for weight on big speakers
Round and bouncy; falls, so it reads as "bonk" and not as "collect".  Most of it
sits above 400 Hz so a tablet's small speaker still plays it.
"""
from tools.sfx.kit import *

WHEN = "あわの たまが てきに あたる"
GROUP = "ふつうの そうさ"
LEVEL = "soft"
MAX_S = 0.13
ACTION = True
PITCH = (0.9, 1.2)
NOTES = "なし（640→320 Hz の すべり）"
WHERE = "てきの いる 場所"


def make():
    L = 0.13
    tock = lowpass(drum([(0, "block_lo", 80)], length=L), 2500, 2)
    skin = tone(640, 320, L, attack=0.001, decay=0.04, harmonics=(1.0, 0.3, 0.08), curve=2.0)
    thump = noise(L, 60, 500, seed=21, attack=0.001, decay=0.015)
    return mix((-3, tock), (0, skin), (-18, thump))
