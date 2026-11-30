"""goal_open: every mission is done and the goal opens ("this way out!").

transient: a soft swell of air (noise band rising 400 -> 3000 Hz over 0.4 s)
body:      harp glissando up the C pentatonic C5 D5 E5 G5 A5 C6 D6 E6 G6 (28 ms apart),
           then the motif's leap C6 -> G6 rung on vibraphone + celesta, the glockenspiel
           doubling it (its glint, above 5 kHz, carries it over the C-major jingle of the
           journey screen; with the harp left bright, +6 dB over that jingle at its worst start)
tail:      the bells' ring (G6 left open, like the motif's question: "go on!") and the room
"""
from tools.sfx.kit import *

WHEN = "ミッションが ぜんぶ おわって ゴールが ひらく・からだに はいる 画面で 行き先に つく"
GROUP = "いい こと"
LEVEL = "big"
MAX_S = 1.45
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "ハの 五音音階の グリッサンド C5…G6 → モチーフの とびあがり C6 → G6"
WHERE = "どの 場所でも（ハ長調。めったに ならない）、からだに はいる 画面（ハ長調の 短い 曲の 上）"


def make():
    L = 1.5
    run = ["C5", "D5", "E5", "G5", "A5", "C6", "D6", "E6", "G6"]
    harp = inst("harp", [(i * 0.028, 0.4, p, 80 + i * 3) for i, p in enumerate(run)], length=L)
    t1 = len(run) * 0.028 + 0.04
    bells = [(t1, 0.25, "C6", 100), (t1 + 0.2, 0.8, "G6", 110)]
    vib = inst("vibraphone", bells, length=L)
    cel = inst("celesta", bells + [(t1 + 0.2, 0.6, "G7", 70)], length=L)
    mar = inst("marimba", [(t1, 0.3, "C4", 90), (t1 + 0.2, 0.5, "G4", 90)], length=L)
    sw = sweep_noise(0.5, 400, 3000, q=1.2, seed=161, attack=0.25, decay=0.1)
    return room(mix((-12, fit(sw, L)), (-2, harp), (0, vib), (-2, cel), (-6, mar), (-6, inst("glockenspiel", bells, length=L))), 0.22, 0.4)
