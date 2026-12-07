"""gang_appear: at the end of the small intestine a gang of bad germs (akudama) pops up out of
the floor in front of the open goal and blocks the way ("not so fast!").
A cheeky cartoon entrance, never frightening: three little pops, one per germ, and a sly
bassoon "nyah-nyah" in the intestine music's key (G dorian).

transient: three cork pops out of the floor (sine 200 -> 700 Hz in 30 ms, 90 ms apart), each with a
           soft low wood block
body:      bassoon G3 Bb3 G3 ("nya-nya-nya", staccato, the middle one bent up a little),
           pizzicato doubling it an octave up (the part small speakers carry)
tail:      a short low rattle (noise 100-700 Hz wobbling at 16 Hz) and the room
"""
from tools.sfx.kit import *

WHEN = "しょうちょうの おわりで あくだまきんの むれが ゴールの まえに でて くる"
GROUP = "ちゅうい"
LEVEL = "mid"
MAX_S = 0.8
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "G3 Bb3 G3（ト ドリア）と 200→700 Hz の すべり 3 つ"
WHERE = "しょうちょう（ト ドリア）"


def make():
    L = 0.82
    pops = silence(L)
    for k in range(3):
        p = tone(200, 700, 0.07, attack=0.001, decay=0.02, harmonics=(1.0, 0.25), curve=2.5)
        a = n_of(k * 0.09)
        pops[a:a + len(p)] += p[: len(pops) - a]
    block = lowpass(drum([(0, "block_lo", 70), (0.09, "block_lo", 64), (0.18, "block_lo", 70)], length=L), 3000, 2)
    line = [(0.3, 0.12, "G3", 100), (0.44, 0.12, "Bb3", 104, [(0.02, 0.0), (0.08, 0.6)]), (0.58, 0.18, "G3", 100)]
    bsn = inst("bassoon", line, length=L, bend_range=2)
    piz = inst("pizzicato", [(t, d, nm(p) + 12, v - 6) for (t, d, p, v, *_b) in line], length=L)
    tt = np.arange(n_of(L)) / SR
    rattle = noise(L, 100, 700, seed=211, attack=0.02, decay=0.15, hold=0.2) * (0.6 + 0.4 * np.sin(2 * np.pi * 16 * tt))
    return room(mix((-4, fit(pops, L)), (-9, block), (-1, bsn), (-3, piz), (-18, rattle)), 0.14, 0.25)
