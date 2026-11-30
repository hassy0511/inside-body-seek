"""card_found: a knowledge card is found during play (the small chip on the HUD).

transient: a tiny shimmer — high noise 6-12 kHz, 60 ms swell (sparkle, above the harsh band)
body:      celesta G5 + G6 (octave) struck twice, 70 ms apart ("ti-ting"), and the glockenspiel
           doubling the second strike (its sound sits above 5 kHz: the glint)
tail:      the celesta ring and the room
Octaves high up: no third, so it sits over any place's music.
"""
from tools.sfx.kit import *

WHEN = "あそんで いる とちゅうに ものしりカードを みつける（HUD の ふだ）"
GROUP = "いい こと"
LEVEL = "mid"
MAX_S = 0.55
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "G5・G6 の オクターブを 2 回"
WHERE = "どの 場所でも"


def make():
    L = 0.6
    sh = noise(0.25, 6000, 12000, seed=71, attack=0.04, decay=0.06)
    cel = inst("celesta", [(0, 0.1, "G5", 90), (0, 0.1, "G6", 80), (0.07, 0.3, "G5", 100), (0.07, 0.3, "G6", 90)], length=L)
    glk = inst("glockenspiel", [(0.07, 0.2, "G6", 75)], length=L)
    return room(mix((-14, fit(sh, L)), (0, dip(cel, db=8)), (-10, glk)), 0.2, 0.3)
