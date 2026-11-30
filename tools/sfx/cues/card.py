"""card: a knowledge card is opened (screens and the picture book).

transient: a paper "fwip" — noise through a band-pass sweeping 1500 -> 5000 Hz in 90 ms
           (a card sliding out), kept soft
body:      harp C5 and G5 (fifth, plucked together, slightly rolled)
tail:      celesta C6 and the room
Notes C and G: in C, F and G major, the screens' keys.
"""
from tools.sfx.kit import *

WHEN = "ものしりカードを ひらく（画面・ずかん）"
GROUP = "画面"
LEVEL = "mid"
MAX_S = 0.6
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "C5・G5、C6（ハ・ヘ・ト長調に ある 音）"
WHERE = "画面・ずかん（ハ・ヘ・ト長調）"


def make():
    L = 0.65
    fwip = sweep_noise(0.12, 1500, 5000, q=1.2, seed=61, attack=0.03, decay=0.03)
    harp = inst("harp", [(0.05, 0.4, "C5", 95), (0.065, 0.4, "G5", 90)], length=L)
    cel = inst("celesta", [(0.09, 0.3, "C6", 70)], length=L)
    return room(mix((-12, fit(fwip, L)), (-2, dip(harp, db=8)), (-9, cel)), 0.18, 0.3)
