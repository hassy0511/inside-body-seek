"""gang_clear: the last bad germ of the gang is gone and the cheered good germs hop with happy
faces in front of the goal ("we did it together!").  A short, warm win in the intestine
music's key: bigger than a mission chime, smaller than the clear jingle that follows when the
ship enters the ring.

transient: a shaker and a soft wood block
body:      marimba + pizzicato G5 Bb5 D6 (G minor, hopping up 60 ms apart: the three friends,
           one note each), then a landing chord on vibraphone + celesta D6 G6 with harp G4 D5 G5 under it
tail:      celesta G6 ringing and the room
"""
from tools.sfx.kit import *

WHEN = "しょうちょうの おわりで ぜんだまきんが あくだまきんの むれを おいはらいおえる（うれしい 顔）"
GROUP = "いい こと"
LEVEL = "big"
MAX_S = 1.2
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "G5 Bb5 D6 → D6 G6（ト ドリア の G・Bb・D）"
WHERE = "しょうちょう（ト ドリア）"


def make():
    L = 1.2
    hop = [(i * 0.06, 0.12, p, 96 + i * 5) for i, p in enumerate(["G5", "Bb5", "D6"])]
    mar = inst("marimba", hop, length=L)
    piz = inst("pizzicato", hop, length=L)
    t1 = 0.24
    land = [(t1, 0.7, "D6", 100), (t1, 0.7, "G6", 104)]
    vib = inst("vibraphone", land, length=L)
    cel = inst("celesta", land + [(t1 + 0.08, 0.6, "G6", 84)], length=L)
    harp = inst("harp", [(t1 + i * 0.03, 0.6, p, 84) for i, p in enumerate(["G4", "D5", "G5"])], length=L)
    shk = lowpass(drum([(0, "shaker", 60), (0.06, "shaker", 50), (0.12, "shaker", 56), (t1, "block_hi", 50)], length=L), 9000, 2)
    return room(dip(mix((0, mar), (-3, piz), (-2, vib), (-4, cel), (-6, harp), (-16, shk)), db=4), 0.2, 0.35)
