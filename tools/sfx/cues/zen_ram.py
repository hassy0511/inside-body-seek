"""zen_ram: a cheered good germ (zendama) bumps a bad germ (akudama) at the end of the small
intestine.  Softer and rounder than the white blood cell's punch (ally_hit): a friend that
bounces, a "boing" and a little rising "yah!".

transient: a soft rubber bump (high conga, low-passed at 2 kHz)
body:      a round "boing" — sine 300 -> 620 Hz with a quick wobble that settles (a body that
           bounces back), and marimba D5 then G5 on top ("yah!", a fourth up, G dorian)
tail:      a short puff (noise 500-1600 Hz) and the room
"""
from tools.sfx.kit import *

WHEN = "おうえんした ぜんだまきんが あくだまきんに たいあたりする（しょうちょうの おわり）"
GROUP = "いい こと"
LEVEL = "mid"
MAX_S = 0.42
ACTION = True
PITCH = (1.0, 1.0)
NOTES = "D5 → G5（ト ドリア）と 300→620 Hz の ゆれる すべり"
WHERE = "しょうちょう（ト ドリア）"


def make():
    L = 0.44
    bump = lowpass(drum([(0, "conga_hi", 96)], length=L), 2000, 2)
    tt = np.arange(n_of(0.2)) / SR
    boing = tone(300, 620, 0.2, attack=0.006, decay=0.1, harmonics=(1.0, 0.3), curve=1.6)
    boing = boing * (1.0 + 0.25 * np.sin(2 * np.pi * 18 * tt) * np.exp(-tt * 14))
    mar = inst("marimba", [(0.04, 0.12, "D5", 96), (0.12, 0.2, "G5", 104)], length=L)
    puff = noise(0.1, 500, 1600, seed=223, attack=0.004, decay=0.03, color="pink")
    return room(mix((-6, bump), (-2, fit(boing, L)), (0, mar), (-12, fit(puff, L))), 0.1, 0.16)
