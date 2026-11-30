"""stamp: a stamp lands on the route map (a new result or a better one than the saved one).

transient: a wooden "pon" (percussion: high wood block) and a soft low thud
body:      marimba D5 then glockenspiel + celesta A5 D6 F#6 up (D major, 50 ms apart): "got it!"
tail:      vibraphone D6 + A6 ringing 0.4 s and the room
D F# A: in the mouth's key (D major) and the esophagus' (A major), the places that give stamps.
"""
from tools.sfx.kit import *

WHEN = "みちの ちずに スタンプが ぽんと おされる（はじめて・まえより よい とき）"
GROUP = "いい こと"
LEVEL = "mid"
MAX_S = 0.9
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "D5 → A5 D6 F#6（ニ長調の 和音を 上へ）と D6 A6"
WHERE = "みちの ちず（くち ニ長調・しょくどう イ長調の 曲の あと）"


def make():
    L = 0.9
    pon = mix((0, drum([(0, "block_hi", 96)], length=L)),
              (-8, fit(noise(0.08, 60, 400, seed=251, attack=0.001, decay=0.02), L)))
    mar = inst("marimba", [(0, 0.2, "D5", 96)], length=L)
    up = [(0.08 + i * 0.05, 0.3, p, 92 + i * 3) for i, p in enumerate(["A5", "D6", "F#6"])]
    glk = inst("glockenspiel", up, length=L)
    cel = inst("celesta", up, length=L)
    vib = inst("vibraphone", [(0.23, 0.5, "D6", 84), (0.23, 0.5, "A6", 76)], length=L)
    return room(mix((-4, lowpass(pon, 3000)), (0, mar), (-6, glk), (-3, dip(cel, db=6)), (-6, vib)), 0.18, 0.3)
