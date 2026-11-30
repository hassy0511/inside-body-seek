"""gulp: the patient swallows ("ごっくん") and one muscle wave starts down the esophagus.

transient: a soft wet click of the throat (noise 500-2500 Hz, 4 ms)
body:      two falling gulps like a cartoon throat: "go" sine 520 -> 260 Hz, then "kun"
           sine 430 -> 190 Hz 0.15 s later, both with a soft 2nd harmonic and an "o" colour
tail:      pizzicato A3 under the second gulp (the esophagus' key, A major) and the room
Falls, so it reads as "down it goes", not as "got something".
"""
from tools.sfx.kit import *

WHEN = "かんじゃさんが ごっくんと のみこむ（しょくどうの なみが 1 つ できる）"
GROUP = "いい こと"
LEVEL = "mid"
MAX_S = 0.55
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "A3（ピチカート）と 520→260・430→190 Hz の すべり"
WHERE = "しょくどう（イ長調）"


def make():
    L = 0.55
    click = noise(0.03, 500, 2500, seed=211, attack=0.0008, decay=0.004)
    go = tone(520, 260, 0.14, attack=0.004, decay=0.05, harmonics=(1.0, 0.35, 0.1), curve=1.5)
    kun = at(0.15, tone(430, 190, 0.22, attack=0.006, decay=0.07, harmonics=(1.0, 0.4, 0.12), curve=1.5))
    pz = inst("pizzicato", [(0.15, 0.2, "A3", 92)], length=L)
    body = formant(mix((0, fit(go, L)), (0, fit(kun, L))), "o")
    return room(mix((-12, fit(click, L)), (0, body), (-8, pz), (-10, fit(go, L))), 0.12, 0.25)
