"""heal: a heart item (げんきの つぶ) restores a heart.

transient: harp pluck
body:      harp up the octaves D5 D6 D7 (40 ms apart: "filling up"), celesta D6 then D7 a step
           behind it (the bright part that carries over the C-major jingle on the journey
           screen), over a warm sine that swells and rises D4 -> D5 (120 ms attack)
tail:      the celesta ring and the room
Only the note D (no third, no fifth; about 14 % in 2-5 kHz, was 31 %): every place's key holds a D except E major (lungs,
nose: D#), where D is the soft flat seventh.  A held B (the old G major chord) fought the
B flat of the stomach, small intestine and heart; a held G fought the G# of the esophagus,
lungs and nose.
"""
from tools.sfx.kit import *

WHEN = "げんきの つぶで ハートが 1 つ もどる・からだに はいる 画面で ちずが でる"
GROUP = "いい こと"
LEVEL = "mid"
MAX_S = 0.75
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "D5 D6 D7（D の オクターブだけ を 上へ）"
WHERE = ("げんきの つぶの ある 場所：D は 口（ニ長調）・しょくどう（イ長調）・い と しょうちょう（ト ドリア）・"
         "しんぞう（変ホ長調）・のう（変ロ リディア）に ある 音。はい と はな（ホ長調、D#）では やわらかい 7 度に なる。"
         "からだに はいる 画面（ハ長調の 短い 曲の 上）")


def make():
    L = 0.8
    harp = inst("harp", [(i * 0.04, 0.3, p, 98 - i * 6) for i, p in enumerate(["D5", "D6", "D7"])], length=L)
    cel = inst("celesta", [(0.04, 0.3, "D6", 88), (0.08, 0.3, "D7", 72)], length=L)
    swell = tone(midi_hz(nm("D4")), midi_hz(nm("D5")), L, attack=0.12, decay=0.18, hold=0.05,
                 harmonics=(1.0, 0.0, 0.1), curve=2.5)
    return room(mix((-4, harp), (-1, cel), (-12, swell)), 0.2, 0.3)
