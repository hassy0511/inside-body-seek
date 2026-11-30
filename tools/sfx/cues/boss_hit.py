"""boss_hit: a bubble shot hits the dizzy boss (it takes damage).  A big round bonk.

transient: a muted conga + low wood block slap
body:      a big drum skin — sine 520 -> 240 Hz in 90 ms — and timpani D2
tail:      bassoon "oof": A3 bending down a tone (100 ms), and the room
"""
from tools.sfx.kit import *

WHEN = "ふらふらの ボスに あわの たまが あたる"
GROUP = "ボス"
LEVEL = "mid"
MAX_S = 0.4
ACTION = True
PITCH = (1.0, 1.0)
NOTES = "なし（ひくい 「ぼよん」と ファゴットの 「おっ」）"
WHERE = "ボスの いる 場面（ニ短調）"


def make():
    L = 0.42
    slap = lowpass(drum([(0, "conga_mute", 110), (0, "block_lo", 70)], length=L), 2500, 2)
    skin = tone(520, 240, 0.3, attack=0.001, decay=0.07, harmonics=(1.0, 0.3, 0.1), curve=2.0)
    timp = inst("timpani", [(0, 0.3, "D2", 100)], length=L)
    oof = inst("bassoon", [(0.06, 0.16, "A3", 100, [(0.04, -0.5), (0.1, -2.0)])], length=L, bend_range=2)
    return room(mix((0, slap), (0, fit(skin, L)), (-14, timp), (-4, oof)), 0.12, 0.2)
