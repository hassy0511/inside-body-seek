"""acid_warn: the ship drives into the stomach's acid pool (a heart may be lost soon).
Urgent but friendly: quick, bubbly, a little alarm — not a siren.

transient: xylophone strike
body:      xylophone D6 A5 D6 A5 at 70 ms (a quick "ti-ta-ti-ta"), with four
           bubble blips (sine chirps 300 -> 700 Hz) between the notes
tail:      a fizz of low noise (300-1500 Hz) fading over 0.3 s, and the room
D and A belong to the stomach's G Dorian music.
"""
from tools.sfx.kit import *

WHEN = "い（胃）の いえきの いけに はいる（ハートが へる 前の しらせ）"
GROUP = "ちゅうい"
LEVEL = "mid"
MAX_S = 0.55
ACTION = False
PITCH = (1.0, 1.0)
NOTES = "D6 A5 D6 A5（ト ドリアに ある 音）"
WHERE = "い（胃。ト ドリア）"


def make():
    L = 0.6
    xyl = inst("xylophone", [(i * 0.07, 0.06, p, 100 - i * 6) for i, p in enumerate(["D6", "A5", "D6", "A5"])], length=L)
    bubbles = np.zeros(n_of(L))
    for i, (t, f) in enumerate([(0.035, 300), (0.105, 360), (0.175, 330), (0.245, 400)]):
        b = at(t, tone(f, f * 2.3, 0.04, attack=0.002, decay=0.012), L)
        bubbles += b
    fizz = noise(L, 300, 1500, seed=91, attack=0.03, decay=0.12, hold=0.1)
    return room(mix((0, dip(xyl, db=6)), (-6, bubbles), (-12, fizz)), 0.12, 0.2)
