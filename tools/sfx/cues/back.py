"""back: a button that goes back or closes (もどる, closing a card).

transient: the low wood block, softly: it leads (a "tok", lower than click's),
           low-passed once at 4 kHz with its 2-5 kHz turned down 6 dB (dip)
body:      a sine blip 4 dB under it, 12 ms behind the tok, that falls 620 -> 430 Hz and fades in 55 ms (the mirror of click)
tail:      none
True-peak ceiling -3 dBTP (TP_CEIL), like click.
"""
from tools.sfx.kit import *

WHEN = "「もどる」・カードを とじる"
GROUP = "ふつうの そうさ"
LEVEL = "soft"
MAX_S = 0.1
TP_CEIL = -3.0
ACTION = True
PITCH = (1.0, 1.0)
NOTES = "なし（ウッドブロックと 620→430 Hz の すべり）"
WHERE = "画面（ハ・ヘ・ト長調）"


def make():
    L = 0.1
    tok = dip(lowpass(drum([(0, "block_lo", 60)], length=L), 4000, 2), db=6)
    blip = at(0.012, tone(620, 430, 0.08, attack=0.003, decay=0.028, harmonics=(1.0, 0.12)), L)
    return mix((0, tok), (-4, blip))
