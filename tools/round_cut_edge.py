#!/usr/bin/env python3
"""絵の 丸い ふくらみが 画像の はしで まっすぐ 切れて いる ところを、丸く つなぎなおす（左の はし）。

  使い方: python3 tools/round_cut_edge.py <入力.png> <出力.png> [--margin 4] [--depth 8] [--min-run 8]
  例:     python3 tools/round_cut_edge.py art/.../stamp_pass_drop_3.png godot/assets/ui/stamp_pass_drop_3.png

W4-01 の 順 3 の `stamp_pass_drop_3.png`・`stamp_pass_wave_3.png` は、切り抜きで 左の ふくらみが x 6 で
まっすぐ 切れて いた（25 画素・16 画素）。描き直し（_r2）が 届く まで、この 写しを 使う。

やる こと：
1. 絵の 左はしの 列で、「不透明（アルファ 255）で、すぐ 左が 透明（アルファ 0）」の 画素が たてに つづく ところを
   切れた ところ と 見る（--min-run 画素 より みじかければ 何も しない：入力を そのまま 写す）。
2. 切れた ところの 上と 下の、まだ 丸い ふち（切れた 列から --depth 画素 まで）の 点に 円を 合わせる（最小二乗）。
   円の いちばん 左が 切れた 列から 0.5 px も 出ない ときは 切れて いない（半径 57 の 丸の はしは 9 画素 まっすぐ）：
   入力を そのまま 写す。
3. その 円の、切れた 列より 左に 出る ところを、ふくらみの 色（切れた ところの すぐ 内がわの 色の まん中の 値）で ぬる。
   ふちは 画素を おおう 割合の アルファ（8×8 に 分けて 数える）。いまの アルファより 下げない：ほかの 画素は 変えない。
4. ぬった あと 左の 余白が --margin 画素より せまければ、絵 ぜんたいを 右へ 整数の 画素だけ ずらす
   （右の 余白も --margin を 守れる ときだけ。ずらすだけで 画素の 値は 変えない）。

出力に、合わせた 円・変えた 画素の 数・ずらした 画素・余白を 書く。
描き直しの 絵が 届いたら、この 写しは その 絵で 置きかえる（同じ 名前）。
"""
import shutil
import sys

import numpy as np
from PIL import Image

FAINT = 16   # これより うすい 画素は ふちに 数えない（線から はなれた ごく うすい 画素が ある）
MIN_CUT = 0.5   # 合わせた 円が 切れた 列より これ（px）いじょう 左へ 出る ときだけ 直す


def boundary_x(alpha_row):
    """その 行の 左の ふちの x（画素を おおう 割合で 小数まで）。形が 無ければ None"""
    solid = np.nonzero(alpha_row >= 128)[0]
    if solid.size == 0:
        return None
    x = int(solid[0])
    edge = float(x)
    i = x
    # 不透明の 手前の 半とうめいの 画素（つづいて いる もの だけ）を おおう 割合に 直す
    if alpha_row[x] < 255:
        edge += 1.0 - alpha_row[x] / 255.0
    else:
        i = x - 1
        while i >= 0 and alpha_row[i] >= FAINT:
            edge -= alpha_row[i] / 255.0
            i -= 1
    return edge


def fit_circle(pts):
    """点の 列に 合う 円（Kåsa の 最小二乗）。(cx, cy, r, 点との ずれの 2 乗平均の 根)"""
    a = np.array([[2.0 * x, 2.0 * y, 1.0] for x, y in pts])
    b = np.array([x * x + y * y for x, y in pts])
    sol, *_ = np.linalg.lstsq(a, b, rcond=None)
    cx, cy = sol[0], sol[1]
    r = float(np.sqrt(sol[2] + cx * cx + cy * cy))
    err = float(np.sqrt(np.mean([(np.hypot(x - cx, y - cy) - r) ** 2 for x, y in pts])))
    return float(cx), float(cy), r, err


def repair(src, dst, margin=4, depth=8.0, min_run=8):
    im = Image.open(src).convert("RGBA")
    px = np.array(im)
    h, w = px.shape[:2]
    al = px[..., 3]
    cols = np.nonzero((al >= 128).any(axis=0))[0]
    x0 = int(cols[0])
    if x0 == 0:
        print("絵が 画像の 左はしに ついて いる：円を 足す 余白が 無い")
        return 1
    cut = [y for y in range(h) if al[y, x0] == 255 and al[y, x0 - 1] == 0]
    if len(cut) < min_run:
        print("左はしに 切れた ところは 無い（%d 画素）。そのまま 写す" % len(cut))
        shutil.copyfile(src, dst)
        return 0
    y0, y1 = cut[0], cut[-1]
    # 上と 下の まだ 丸い ふちの 点（切れた 列から depth 画素まで）
    pts = []
    for rows in (range(y0 - 1, -1, -1), range(y1 + 1, h)):
        for y in rows:
            bx = boundary_x(al[y])
            if bx is None or bx > x0 + depth:
                break
            pts.append((bx, y + 0.5))
    if len(pts) < 6:
        print("丸い ふちの 点が 足りない（%d）。そのまま 写す" % len(pts))
        shutil.copyfile(src, dst)
        return 1
    cx, cy, r, err = fit_circle(pts)
    left = cx - r
    if x0 - left < MIN_CUT:
        # 円の いちばん 左が 切れた 列と ほぼ 同じ：大きい 丸の はしが 画素の 線に そった だけ（切れて いない）
        print("切れた 深さ %.1f px：切れて いない（大きい 丸の はし）。そのまま 写す" % (x0 - left))
        shutil.copyfile(src, dst)
        return 0
    # ふくらみの 色：切れた ところの すぐ 内がわ 3 列の まん中の 値
    core = px[y0:y1 + 1, x0:x0 + 3, :3].reshape(-1, 3)
    rgb = np.median(core, axis=0).round().astype(np.uint8)
    # 円の 中を おおう 割合で ぬる（切れた 列の 1 つ 右まで。いまの アルファより 下げない）
    n = 8
    offs = (np.arange(n) + 0.5) / n
    changed = 0
    rows = sorted(set(int(p[1]) for p in pts))
    for y in range(rows[0], rows[-1] + 1):
        for x in range(0, x0 + 2):
            sx = x + offs[None, :]
            sy = y + offs[:, None]
            cov = float(((sx - cx) ** 2 + (sy - cy) ** 2 <= r * r).mean())
            a_new = int(round(255.0 * cov))
            if a_new > al[y, x]:
                px[y, x, :3] = rgb
                px[y, x, 3] = a_new
                changed += 1
    # 余白：左が margin より せまければ 右へ ずらす（右も margin を 守れる ときだけ）
    al = px[..., 3]
    cols = np.nonzero((al > 0).any(axis=0))[0]
    lm, rm = int(cols[0]), w - 1 - int(cols[-1])
    shift = 0
    if lm < margin:
        shift = min(margin - lm, max(rm - margin, 0))
        if shift > 0:
            out = np.zeros_like(px)
            out[:, shift:] = px[:, :w - shift]
            px = out
    Image.fromarray(px, "RGBA").save(dst)
    al = px[..., 3]
    cols = np.nonzero((al > 0).any(axis=0))[0]
    still = [y for y in range(h) if al[y, int(cols[0])] == 255]
    print("切れた ところ：x %d・y %d〜%d（%d 画素）" % (x0, y0, y1, len(cut)))
    print("合わせた 円：中心 (%.1f, %.1f)・半径 %.1f・点 %d こ・ずれ %.2f px・いちばん 左 x %.1f" % (cx, cy, r, len(pts), err, left))
    print("色 #%02X%02X%02X・変えた 画素 %d・右へ ずらした %d px" % (rgb[0], rgb[1], rgb[2], changed, shift))
    print("余白（アルファ > 0）：左 %d・右 %d。左はしの 列の 不透明の 画素 %d" % (int(cols[0]), w - 1 - int(cols[-1]), len(still)))
    return 0


if __name__ == "__main__":
    import argparse
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--margin", type=int, default=4)
    ap.add_argument("--depth", type=float, default=8.0)
    ap.add_argument("--min-run", type=int, default=8)
    a = ap.parse_args()
    sys.exit(repair(a.src, a.dst, a.margin, a.depth, a.min_run))
