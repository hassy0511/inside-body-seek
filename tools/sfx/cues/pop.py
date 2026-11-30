"""pop: the patient's face goes "pop" on the enter/leave-the-body screens.

transient: a soft click of air (noise 600-3000 Hz, 3 ms)
body:      a mouth pop — sine 250 -> 1100 Hz in 25 ms with a fast decay
tail:      a tiny high bubble (sine 1600 Hz, 40 ms) and the room
"""
from tools.sfx.kit import *

WHEN = "からだに はいる／でる 画面で かんじゃさんの 顔が ぽんと かわる"
GROUP = "画面"
LEVEL = "soft"
MAX_S = 0.16
ACTION = True
PITCH = (1.0, 1.0)
NOTES = "なし（250→1100 Hz の すべり）"
WHERE = "からだに はいる／でる 画面（ハ長調の 短い 曲の 上）"


def make():
    L = 0.16
    click = noise(0.02, 600, 3000, seed=31, attack=0.0005, decay=0.003)
    body = tone(250, 1100, 0.07, attack=0.001, decay=0.018, harmonics=(1.0, 0.2), curve=2.5)
    bub = at(0.03, tone(1500, 1700, 0.06, attack=0.002, decay=0.015))
    return room(mix((-10, fit(click, L)), (0, fit(body, L)), (-12, fit(bub, L))), 0.12, 0.1)
