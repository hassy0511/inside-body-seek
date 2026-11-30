#!/usr/bin/env python3
"""場所の 光で キャラクターの 色が どれだけ 変わるかを 測る。

godot/tests/stage_view.tscn の --ball=#RRGGBB で 置いた 球の 絵から、光の 当たる がわ（明るい ほうの 3 わり）と
かげの がわ（暗い ほうの 3 わり）の 色を とり、球の 色との 比を 出す。

  使い方: tools/ball_measure.py <絵.png> <x> <y> <r> <#RRGGBB>
          （x y r は stage_view が 出す「ball <名前> x y r」の 数）
い（胃）で 合わせた めやす：光の がわ 0.95〜1.1 倍、かげ 0.75〜0.9 倍。
"""
import sys
from PIL import Image
import numpy as np

def main():
    png, x, y, r, hexc = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4]), sys.argv[5]
    im = np.asarray(Image.open(png).convert("RGB")).astype(float)
    h, w, _ = im.shape
    yy, xx = np.mgrid[0:h, 0:w]
    inside = (xx - x) ** 2 + (yy - y) ** 2 <= (r * 0.85) ** 2   # ふちの にじみを さける
    px = im[inside]
    lum = px @ np.array([0.299, 0.587, 0.114])
    order = np.argsort(lum)
    n = len(order)
    dark = px[order[: max(1, n * 3 // 10)]].mean(axis=0)
    lit = px[order[-max(1, n * 3 // 10):]].mean(axis=0)
    med = np.median(px, axis=0)
    base = np.array([int(hexc[i:i + 2], 16) for i in (1, 3, 5)], dtype=float)
    def show(name, v):
        ratio = v / np.maximum(base, 1.0)
        print("%s #%02X%02X%02X  比 R %.2f G %.2f B %.2f（平均 %.2f）" % (name, *[int(round(c)) for c in v], *ratio, ratio.mean()))
    print("球の 色 %s、画素 %d" % (hexc, n))
    show("光の がわ", lit)
    show("まん中   ", med)
    show("かげ     ", dark)

if __name__ == "__main__":
    main()
