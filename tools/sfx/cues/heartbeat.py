"""heartbeat: the heart next to the esophagus beats ("どくん") and the wall bulges.

transient: a muffled skin (percussion: low conga), low-passed at 2 kHz
body:      two soft thumps "do-kun", 0.13 s apart: sine 760 -> 380 Hz then 640 -> 320 Hz
           over a low pulse (noise under 300 Hz) so big speakers feel it; most of it sits
           above 400 Hz so a tablet still plays it
tail:      none (dry): it comes once a beat, 70 to 90 times a minute
No pitch held (glides only): it plays under every key.
"""
from tools.sfx.kit import *

WHEN = "しょくどうの となりで しんぞうが うって かべが ふくらむ"
GROUP = "ちゅうい"
LEVEL = "soft"
MAX_S = 0.25
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "なし（760→380・640→320 Hz の すべり）"
WHERE = "しょくどうの しんぞうの となり（イ長調）"


def make():
    L = 0.25
    skin = lowpass(drum([(0, "conga_lo", 70), (0.13, "conga_lo", 90)], length=L), 2000, 2)
    do = tone(760, 380, 0.1, attack=0.003, decay=0.03, harmonics=(1.0, 0.45, 0.15), curve=2.0)
    kun = at(0.13, tone(640, 320, 0.12, attack=0.003, decay=0.04, harmonics=(1.0, 0.45, 0.15), curve=2.0))
    low = mix((0, noise(0.1, 40, 300, seed=221, attack=0.003, decay=0.03)),
              (0, at(0.13, noise(0.1, 40, 300, seed=222, attack=0.003, decay=0.035))))
    return mix((-8, fit(skin, L)), (0, fit(do, L)), (2, fit(kun, L)), (-16, fit(low, L)))
