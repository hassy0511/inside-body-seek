#!/usr/bin/env python3
"""絵の 形の 中に あいた 透明な 穴を、まわりの 色で うめる（外の 透明と つながらない ぬけ だけ）。

  使い方: python3 tools/fill_enclosed_alpha.py <入力.png> <出力.png> <色 hex>
  例:     python3 tools/fill_enclosed_alpha.py art/.../mission_dot_done.png godot/assets/ui/mission_dot_done.png 59B380

画像の ふちから、不透明（アルファ 255）で ない 画素を たどって「外」を 決める。外に つながらない
不透明で ない 画素（穴と その ふちの 半とうめい）だけを、その 色の 上に 重ねた 色（アルファ 255）に する。
ほかの 画素は 1 つも 変えない。描き直しの 絵が 届いたら、この 写しは その 絵で 置きかえる。
"""
import sys
from collections import deque

from PIL import Image


def fill(src, dst, hex_color):
    im = Image.open(src).convert("RGBA")
    w, h = im.size
    px = im.load()
    fill_rgb = tuple(int(hex_color.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4))
    outside = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            q.append((x, y))
    while q:
        x, y = q.popleft()
        if x < 0 or y < 0 or x >= w or y >= h or outside[y][x] or px[x, y][3] == 255:
            continue
        outside[y][x] = True
        q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    changed = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 255 and not outside[y][x]:
                k = a / 255.0
                px[x, y] = tuple(round(c * k + f * (1.0 - k)) for c, f in zip((r, g, b), fill_rgb)) + (255,)
                changed.append((x, y, a))
    im.save(dst)
    print("filled %d px (alpha<128: %d)" % (len(changed), sum(1 for c in changed if c[2] < 128)))
    if changed:
        xs = [c[0] for c in changed]
        ys = [c[1] for c in changed]
        print("box x %d..%d y %d..%d" % (min(xs), max(xs), min(ys), max(ys)))


if __name__ == "__main__":
    if len(sys.argv) != 4:
        print(__doc__)
        sys.exit(2)
    fill(sys.argv[1], sys.argv[2], sys.argv[3])
