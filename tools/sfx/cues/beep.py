"""beep: a nerve cell lights up in the brain's memory puzzle (5 cells, each its own note).

transient: a 4 ms spark (noise 3-8 kHz, very soft): "nerve"
body:      vibraphone D6 doubled by kalimba D6 (warm bar + pluck)
tail:      the vibraphone's ring, cut at 0.35 s, and the room
The file is D6.  neuron.gd plays the cells at -4, -2, 0, +3, +5 semitones:
Bb5 C6 D6 F6 G6, the B-flat major pentatonic of the brain's B-flat Lydian music.
"""
from tools.sfx.kit import *

WHEN = "のうの しんけいが ひかる（5 つ それぞれの 音）"
GROUP = "いい こと"
LEVEL = "mid"
MAX_S = 0.38
ACTION = False
PITCH = (0.794, 1.335)
NOTES = "D6 の 1 本。しんけいごとに Bb5・C6・D6・F6・G6（変ロ長調の 五音音階）"
WHERE = "のう（変ロ リディア）"


def make():
    L = 0.42
    vib = inst("vibraphone", [(0, 0.3, "D6", 100)], length=L)
    kal = inst("kalimba", [(0, 0.2, "D6", 80)], length=L)
    spark = noise(0.02, 3000, 8000, seed=41, attack=0.0005, decay=0.004)
    return room(mix((0, vib), (-5, kal), (-20, fit(spark, L))), 0.12, 0.15)
