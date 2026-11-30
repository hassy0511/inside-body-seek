"""click: a button that goes on (start, next, choose).  Every button in the game.

transient: the high wood block from the percussion kit, played softly: it leads (a "tok"),
           low-passed once at 4 kHz with its 2-5 kHz turned down 6 dB (dip)
body:      a sine blip 4 dB under it, 12 ms behind the tok (so the two peaks do not stack), that rises 700 -> 950 Hz and fades in 50 ms (a small "on" lift)
tail:      none (dry), so a run of presses never smears
Buttons never pile up, so its true-peak ceiling is -3 dBTP (TP_CEIL), not the soft cues'
-6: the limiter leaves the wood block's attack alone.
"""
from tools.sfx.kit import *

WHEN = "ボタンを おして すすむ（はじめる・つぎへ・えらぶ）"
GROUP = "ふつうの そうさ"
LEVEL = "soft"
MAX_S = 0.09
TP_CEIL = -3.0
ACTION = True
PITCH = (1.0, 1.1)
NOTES = "なし（ウッドブロックと 700→950 Hz の すべり）"
WHERE = "画面（ハ・ヘ・ト長調）"


def make():
    L = 0.09
    tok = dip(lowpass(drum([(0, "block_hi", 64)], length=L), 4000, 2), db=6)
    blip = at(0.012, tone(700, 950, 0.07, attack=0.003, decay=0.026, harmonics=(1.0, 0.1)), L)
    return mix((0, tok), (-4, blip))
