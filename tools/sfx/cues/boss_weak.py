"""boss_weak: the boss gets dizzy and its middle can be hit ("now!").

transient: xylophone strike
body:      xylophone run up the D minor pentatonic D5 F5 G5 A5 C6 D6 F6 G6 A6 (30 ms apart): "go!"
tail:      vibraphone D6 + A6 (open fifth) ringing, and the room
"""
from tools.sfx.kit import *

WHEN = "ボスが ふらふらに なる（いまだ！ まんなかを ねらえ）"
GROUP = "ボス"
LEVEL = "mid"
MAX_S = 0.8
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "ニ短調の 五音音階を 上へ D5…A6、D6・A6"
WHERE = "ボスの いる 場面（ニ短調）"


def make():
    L = 0.85
    run = ["D5", "F5", "G5", "A5", "C6", "D6", "F6", "G6", "A6"]
    xyl = inst("xylophone", [(i * 0.03, 0.08, p, 80 + i * 3) for i, p in enumerate(run)], length=L)
    t1 = len(run) * 0.03
    vib = inst("vibraphone", [(t1, 0.5, "D6", 100), (t1, 0.5, "A6", 95)], length=L)
    return room(mix((-2, dip(xyl, db=6)), (0, vib)), 0.18, 0.3)
