"""checkpoint: the ship touches a checkpoint flag ("you'll come back here").

transient: glockenspiel strike
body:      an octave bell — glockenspiel A5 + A6 struck together (it leads; most of its sound
           is a glint above 5 kHz that carries over the music), celesta A5 4 dB under it for
           the body, and marimba A4 underneath (wood, warmth)
tail:      the glockenspiel and celesta ring (no vibraphone sustain: about 0.5 s) and the room
Level (one octave, not a run): "safe", not "got something".
Only the note A: every place's key holds an A except E flat major (the heart: A flat),
where A is the bright raised fourth and dies away within half a second.  The old held
C (C5 C6 G6 on the vibraphone for 0.6 s) fought the C# of the mouth, esophagus, vessel,
lungs and nose.
"""
from tools.sfx.kit import *

WHEN = "チェックポイントの はたに さわる"
GROUP = "いい こと"
LEVEL = "mid"
MAX_S = 0.8
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "A4・A5・A6（A の オクターブだけ）"
WHERE = ("どの 場所でも：A は 口（ニ長調）・しょくどう（イ長調）・い と しょうちょう（ト ドリア）・はい と はな（ホ長調）・"
         "のう（変ロ リディア）に ある 音。しんぞう（変ホ長調、A♭）では 明るい 4 度に なって すぐ きえる")


def make():
    L = 0.7
    glk = inst("glockenspiel", [(0, 0.3, "A5", 100), (0, 0.3, "A6", 88)], length=L)
    cel = inst("celesta", [(0, 0.3, "A5", 96)], length=L)
    mar = inst("marimba", [(0, 0.25, "A4", 92)], length=L)
    return room(mix((0, glk), (-4, dip(cel, db=6)), (-8, mar)), 0.18, 0.3)
