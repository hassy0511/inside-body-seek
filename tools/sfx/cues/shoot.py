"""shoot: the ship blows a bubble shot.  Up to three times a second for minutes.

transient: a 6 ms puff of air (noise 900-2400 Hz)
body:      (1) a round "bloop" — a sine with a soft 2nd harmonic rising 360 -> 820 Hz, its attack
           shaped in the recipe (4 ms rise, 55 ms decay) so the limiter has little to take
           (2) a water drop 20 ms later, 3 dB under — two inharmonic partials (1 : 2.32, no musical pitch)
           rising 520 -> 1150 Hz, the upper one dying first (the bubble leaving the nozzle)
tail:      a few ms of the room
No held pitch (the glides never rest), almost nothing in 2-5 kHz.
"""
from tools.sfx.kit import *

WHEN = "ミクロごうが あわの たまを うつ"
GROUP = "ふつうの そうさ"
LEVEL = "soft"
MAX_S = 0.12
ACTION = True
PITCH = (0.95, 1.1)
NOTES = "なし（360→820 Hz の すべりと、ふぞろいな 2 つの 音の しずく）"
WHERE = "どの 場所でも"


def drop(f0: float, f1: float, dur: float) -> np.ndarray:
    """A water drop: two partials a non-musical 2.32 apart, both gliding up."""
    a = tone(f0, f1, dur, attack=0.002, decay=0.025, curve=2.0)
    b = tone(f0 * 2.32, f1 * 2.32, dur, attack=0.002, decay=0.015, curve=2.0)
    return a + 0.45 * b


def make():
    L = 0.12
    puff = noise(0.03, 900, 2400, seed=11, attack=0.0008, decay=0.006)
    body = tone(360, 820, 0.11, attack=0.004, decay=0.055, harmonics=(1.0, 0.18), curve=1.6)
    return room(mix((-8, fit(puff, L)), (0, fit(body, L)), (-3, at(0.02, drop(520, 1150, 0.08), L))), 0.10, 0.08)
