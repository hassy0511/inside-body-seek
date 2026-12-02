"""peek_out: the last, big cavity germ pops up out of its hole in the bad tooth ("here I am!").
A small cartoon entrance, never frightening: a cork pop and a comic bassoon scoop up.

transient: a cork pop out of the hole (sine 240 -> 900 Hz in 30 ms) with a low wood block
body:      bassoon "bwoop" A2 bending up to D3 and held (the mouth music's key, D major),
           muted trumpet an octave up doubling it (the comic "wah" small speakers carry)
tail:      two little pizzicato steps D4 F#4 ("ta-da", cheeky rather than proud) and the room
"""
from tools.sfx.kit import *

WHEN = "は（歯）の あなから さいごの 大きい むしばきんが 出て くる"
GROUP = "ちゅうい"
LEVEL = "mid"
MAX_S = 0.75
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "A2 → D3（上へ まげる）、D4 F#4（ニ長調）"
WHERE = "くち（ニ長調）"


def make():
    L = 0.78
    pop = tone(240, 900, 0.08, attack=0.001, decay=0.02, harmonics=(1.0, 0.25), curve=2.5)
    block = lowpass(drum([(0, "block_lo", 80)], length=L), 3000, 2)
    scoop = [(0.03, 0.34, "A2", 105, [(0.02, 0.5), (0.08, 2.5), (0.14, 5.0)])]
    bsn = inst("bassoon", scoop, length=L, bend_range=5)
    tpt = inst("muted_trumpet", [(t, d, nm(p) + 12, v - 22, *b) for (t, d, p, v, *b) in scoop], length=L, bend_range=5)
    pizz = inst("pizzicato", [(0.42, 0.12, "D4", 96), (0.54, 0.18, "F#4", 100)], length=L)
    return room(mix((-4, fit(pop, L)), (-8, block), (-2, bsn), (0, tpt), (-3, pizz)), 0.14, 0.25)
