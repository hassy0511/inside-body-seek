"""hurt: the ship loses a heart.  A soft cartoon "ow", not a punishment.

transient: a rubbery bump — the high conga, low-passed (a soft skin, not a crash)
body:      a rubber "boing" falling 950 -> 600 Hz with a spring wobble that slows and
           settles (22 -> 7 Hz), and a muted trumpet "waah" 6 dB under it, on G5, bending down four
           semitones over 0.2 s (the comic "oh no" of a cartoon horn), low-passed at 2.5 kHz
           with its 2-5 kHz turned down
tail:      the room
Higher and brassier than the other "not this way" cues (wrong, locked, guess_no all sit
near 510-590 Hz, wood and plucks): hurt sits near 1000 Hz (and 4 semitones under acid_warn), so it is told by its colour too.
"""
from tools.sfx.kit import *

WHEN = "ミクロごうが ぶつかって ハートが へる"
GROUP = "ちゅうい"
LEVEL = "mid"
MAX_S = 0.32
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "なし（ゴムの 「ぼよーん」と、ミュートの トランペットが G5 から 4 半音 さがる 「わぁ」。とまる 音が ない）"
WHERE = "どの 場所でも"


def boing(f0: float, f1: float, dur: float) -> np.ndarray:
    """A rubber band: a falling sine whose pitch wobbles like a spring, the wobble
    slowing and shrinking as it settles."""
    n = n_of(dur)
    t = np.arange(n) / SR
    rate = 22.0 * (7.0 / 22.0) ** (t / dur)
    depth = 1.2 * np.exp(-t / 0.08)          # semitones
    f = glide(f0, f1, n, 1.4) * 2 ** (depth * np.sin(2 * np.pi * np.cumsum(rate) / SR) / 12)
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = np.sin(ph) + 0.35 * np.sin(2 * ph) + 0.12 * np.sin(3 * ph)
    return y * env_ad(n, 0.004, 0.09, 0.04)


def make():
    L = 0.32
    bump = lowpass(drum([(0, "conga_hi", 90)], length=L), 1800, 2)
    rub = boing(950, 600, 0.28)
    waah = inst("muted_trumpet", [(0.01, 0.22, "G5", 92, [(0.03, -0.5), (0.1, -2.0), (0.18, -4.0)])],
                length=L, bend_range=4)
    waah = dip(lowpass(waah, 2500, 2), db=8)
    return room(mix((-8, bump), (0, fit(rub, L)), (-6, waah)), 0.12, 0.2)
