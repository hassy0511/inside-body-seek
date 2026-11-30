"""boss_roar: the boss (a big virus) calls more viruses.  A cartoon villain "bwa-ha-ha",
never frightening: brass with a comic bend, not a growl from the dark.

transient: tuba attack + a muted timpani tap
body:      tuba "bwaa" D3 bending down to Bb2, then "ha-ha" A2 A2 (staccato),
           bassoon an octave up doubling it 
           and a muted trumpet an octave up again (the comic "wah" that small speakers carry)
tail:      a little rattle (low noise wobbling at 18 Hz) under the "bwaa", and the room
D minor: the boss music's key.
"""
from tools.sfx.kit import *

WHEN = "ボスが なかまの ウイルスを よぶ（わっはっは）"
GROUP = "ボス"
LEVEL = "mid"
MAX_S = 0.95
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "D3（Bb2 へ まげる）→ A2 A2（ニ短調）"
WHERE = "ボスの いる 場面（ニ短調）"


def make():
    L = 1.0
    line = [(0, 0.36, "D3", 110, [(0.12, -1.0), (0.22, -2.0), (0.3, -4.0)]),
            (0.44, 0.12, "A2", 100), (0.62, 0.2, "A2", 105)]
    tuba = inst("tuba", line, length=L, bend_range=4)
    bsn = inst("bassoon", [(t, d, nm(p) + 12, v - 12, *b) for (t, d, p, v, *b) in line], length=L, bend_range=4)
    timp = inst("timpani", [(0, 0.2, "D3", 70)], length=L)
    t = np.arange(n_of(L)) / SR
    rattle = noise(L, 80, 600, seed=171, attack=0.03, decay=0.12, hold=0.18) * (0.6 + 0.4 * np.sin(2 * np.pi * 18 * t))
    tpt = inst("muted_trumpet", [(t, d, nm(p) + 12, v - 20, *b) for (t, d, p, v, *b) in line], length=L, bend_range=4)
    return room(mix((-9, tuba), (-2, bsn), (0, tpt), (-10, timp), (-16, rattle)), 0.15, 0.3)
