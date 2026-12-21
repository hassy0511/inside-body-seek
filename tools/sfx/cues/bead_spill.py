"""bead_spill: the ship bumps something without saliva and three beads jump out of it ("ぱらら").

It sounds together with the bump (bubble_bump or lump_bump), so it sits above them and after them:
the bump is one round "boing", the spill is three small things leaving.

transient: none of its own (the bump is the transient); it starts 40 ms in
body:      three drops like bead_pick turned upside down: inharmonic pairs (1 : 2.32) gliding DOWN,
           980 -> 620, 880 -> 540, 760 -> 460 Hz, 70 ms apart, each softer than the one before
tail:      a short dull scatter (noise 500-1500 Hz, 60 ms) under the last drop; no room
No musical pitch: a loss is not a tune, and nothing clashes with the music.
"""
from tools.sfx.kit import *

WHEN = "しょくどうで だえき なしで ぶつかって、あつめた つぶが 3 つ こぼれる"
GROUP = "ちゅうい"
LEVEL = "mid"
MAX_S = 0.4
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "なし（ふぞろいな 2 つの 音の しずくが 3 つ、下へ すべる）"
WHERE = "しょくどう（イ長調）"


def _drop(f0, f1):
    low = tone(f0, f1, 0.09, attack=0.002, decay=0.03, curve=0.7)
    high = tone(f0 * 2.32, f1 * 2.32, 0.06, attack=0.001, decay=0.014, curve=0.7)
    return mix((0, fit(low, 0.1)), (-9, fit(high, 0.1)))


def make():
    L = 0.36
    d1 = at(0.04, _drop(980, 620), L)
    d2 = at(0.11, _drop(880, 540), L)
    d3 = at(0.18, _drop(760, 460), L)
    sc = at(0.17, noise(0.09, 500, 1500, seed=523, attack=0.004, decay=0.03), L)
    return mix((0, d1), (-2, d2), (-4, d3), (-14, sc))
