"""quiz_ok: a quiz answer is right (karte), or the guess was the cause (guess screen).

transient: xylophone + pizzicato strike
body:      the motif's second bar D6 E6 G6 ("short-short-looong") and then the answer the
           motif leaves open: up to C7.  Marimba G4 -> C5 underneath.
tail:      glockenspiel C7 and vibraphone G6 + C7 ringing, and the room
In C (also in G and F major, the karte's and the clinic's keys: no F or F#).
"""
from tools.sfx.kit import *

WHEN = "クイズで せいかい・よそうが あたり"
GROUP = "いい こと"
LEVEL = "big"
MAX_S = 1.1
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "モチーフの 2 小節め D6 E6 G6 → C7（ハ長調。ト・ヘ長調にも ある 音だけ）"
WHERE = "カルテの クイズ（ト長調）、よそうの 画面（ヘ長調）"

E8 = 0.085


def make():
    L = 1.15
    mel = [(0, E8, "D6", 96), (E8, E8, "E6", 100), (2 * E8, 2.2 * E8, "G6", 108), (4.4 * E8, 0.4, "C7", 112)]
    xyl = inst("xylophone", mel, length=L)
    piz = inst("pizzicato", mel, length=L)
    mar = inst("marimba", [(0, 0.3, "G4", 90), (4.4 * E8, 0.5, "C5", 100)], length=L)
    glk = inst("glockenspiel", [(4.4 * E8, 0.4, "C6", 80)], length=L)
    vib = inst("vibraphone", [(4.4 * E8, 0.6, "G6", 90), (4.4 * E8, 0.6, "C7", 90)], length=L)
    return room(mix((-2, dip(xyl, db=6)), (-5, piz), (-3, mar), (-12, glk), (-4, vib)), 0.2, 0.35)
