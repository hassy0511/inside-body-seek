"""barrier_pop: in the stomach a mucus barrier takes the acid's hurt instead of a heart ("ぱしゅん・きらん").

A big cue: it sounds at the moment a heart would have been lost, in place of hurt, and has to say
"saved", not "ouch".  It follows acid_warn (the pool's alarm, xylophone D6 A5 D6 A5) by a second
or so and answers it.

transient: a wet pop (sine 320 -> 1300 Hz in 30 ms) with a click of air: the ring bursts
body:      vibraphone + celesta D6 -> G6 (the fourth up from the alarm's D to the tonic of the
           stomach's G Dorian: the alarm is resolved), marimba G4 under the landing
tail:      the burst fizzes away (a noise band falling 4500 -> 900 Hz over a quarter of a second,
           the green sparks), and the G rings with the room
It shares the instruments with barrier_up (A5 E6 A6 in the esophagus): the child hears the same
"barrier" voice, once going up when it is won and once landing when it is used.
"""
from tools.sfx.kit import *

WHEN = "い（胃）の いえきの いけで、ハートが へる かわりに ねんえきの バリアが 1 まい はじける"
GROUP = "いい こと"
LEVEL = "big"
MAX_S = 0.8
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "D6・G6（ト ドリアの 5 度から 主音へ 上がる）と G4"
WHERE = "い（胃。ト ドリア）"


def make():
    L = 0.75
    pop = tone(320, 1300, 0.08, attack=0.001, decay=0.02, harmonics=(1.0, 0.25), curve=2.5)
    click = noise(0.02, 700, 3200, seed=733, attack=0.0005, decay=0.004)
    fizz = at(0.03, sweep_noise(0.3, 4500, 900, q=1.2, seed=739, attack=0.01, decay=0.12), L)
    notes = [(0.05, 0.16, "D6", 100), (0.13, 0.5, "G6", 112)]
    vib = inst("vibraphone", notes, length=L)
    cel = inst("celesta", notes, length=L)
    mar = inst("marimba", [(0.13, 0.3, "G4", 96)], length=L)
    return room(mix((-3, fit(pop, L)), (-12, fit(click, L)), (-13, fizz), (0, dip(vib, db=6)), (-3, dip(cel, db=6)),
                    (-6, mar)), 0.2, 0.35)
