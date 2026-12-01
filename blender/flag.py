"""チェックポイントの はた（checkpoint_flag）。checkpoint.gd が この GLB を 出す（無ければ 前の コードの 棒と 板）。

納品された 3D 用の 絵（art/concepts/W2_items/ の markers_3d_front・markers_3d_side。真上は 使わない：W2_03_取り込みの結果.md 9.3）
の 形と、いままでの コードの 寸法（棒 3 m・太さ 0.2 m、ぬの 1.4×0.9×0.08 m、棒の 右 0.7 m、ぬのの まん中の 高さ 2.5 m）で 作る。
絵の ぬの（1.97×1.52 m）と 棒（0.38 m）は 大きすぎるので、台と 頭の 玉の 大きさは 絵の「棒の 太さとの 比」で 決めた。
記録は docs/art_orders/W2_03_items_3D化の結果.md。

・前は +Y、上は +Z、単位は m。原点は 台の 下の まん中（ゆかに 立つ。checkpoint.gd が ゆかに 合わせる）。ぬのは +X がわ。
・ノード：checkpoint_flag（棒・頭の 玉・台。絵の クリーム色）と その 子 FlagCloth（ぬの。GLB の 色は 絵の さわった あとの 緑）。
  さわる 前の 灰色と、さわる 前は ぬのが 下に いる ことは checkpoint.gd が 決める（ぬのの 色と 高さを かえる）。
・頭の 玉と 台は 絵では 黄色だが、spec_3d の とおり 棒と 同じ クリーム色（ゴールの 光る 黄色と まぎれない）。光らない。
・ぬのは なみうつ 厚い 板（正面の 上と 下の ふちが ゆるい S 字、真横で 前後にも すこし ゆれる）。ふちは まるい。

実行: python -m blender.characters checkpoint_flag
"""
from __future__ import annotations

import math

import numpy as np

try:
    from . import common as C
    from . import pod as P
    from . import pickups as PK
except ImportError:  # blender -b -P で直接実行したとき
    import os
    import sys
    sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    from blender import common as C
    from blender import pod as P
    from blender import pickups as PK


COL = {
    "pole": "#EEE0D3",     # 絵の 棒（spec #FFF9F1。頭と 台も この 色に そろえる）
    "cloth": "#6FD98A",    # spec の 色（絵の ぬのは #73C882。光らない 緑で、しょうちょうの 黄緑の じゅうもうの 前でも かわったと わかる ように すこし 明るい spec の ほう）
}
ROUGH = 0.9                # つやなし

# いままでの コードの 寸法（checkpoint.gd）
POLE_H = 3.0
POLE_R = (0.10, 0.08)      # 下・上の 半径
CLOTH = (1.4, 0.9, 0.08)   # 幅・高さ・厚さ
CLOTH_X = 0.7              # ぬのの まん中（棒の 右）
CLOTH_Z = 2.5
# 絵の 棒の 太さとの 比（正面の 絵：棒 104 px、頭の 玉 175 px、台 幅 256 px・高さ 113 px）
KNOB_R = 0.5 * 0.2 * 1.68
BASE_R = 0.5 * 0.2 * 2.46
BASE_H = 0.2 * 1.09 * 0.75   # 台の 高さ（絵は 棒の 太さの 1.09 倍。くだの ゆかに 立つので すこし ひくく）
# ぬのの なみ：上と 下の ふちが ゆるい S 字（正面の 絵で ふちの 高さの ゆれ ±0.05 ぬのの 高さ）、前後の ゆれ
WAVE_Z = 0.05
WAVE_Y = 0.07
CORNER_N = 8.0             # ぬのの かどの まるさ（超だ円の 指数）


def _pole(material):
    # 台：まるい ふちの 円ばん → 棒（下が すこし 太い）→ 頭の 玉。1 本の 回転体
    prof = [(0.0, 0.0)]
    rr = 0.05
    for i in range(7):
        a = 0.5 * math.pi * i / 6
        prof.append((BASE_R - rr + rr * math.sin(a), rr - rr * math.cos(a)))
    for i in range(7):
        a = 0.5 * math.pi * i / 6
        prof.append((BASE_R - rr + rr * math.cos(a), BASE_H - rr + rr * math.sin(a)))
    prof.append((POLE_R[0] + 0.03, BASE_H))
    prof.append((POLE_R[0], BASE_H + 0.03))
    prof.append((POLE_R[1], POLE_H - 0.02))
    zc = POLE_H + KNOB_R * 0.55
    # 玉：棒の 上の はしから 球へ
    a0 = math.asin(min(POLE_R[1] / KNOB_R, 1.0))
    for i in range(13):
        a = (math.pi - a0) - (math.pi - a0) * i / 12
        prof.append((KNOB_R * math.sin(a), zc - KNOB_R * math.cos(a)))
    prof[-1] = (0.0, zc + KNOB_R)
    return P.lathe("FlagPole", material, prof, (0.0, 0.0, 0.0), (0.0, 0.0, 1.0), nu=32)


def _cloth(material):
    w, h, t = CLOTH
    a, b = 0.5 * w, 0.5 * h

    def rfun(phi):
        s, c = np.abs(np.sin(phi)), np.abs(np.cos(phi))
        return (np.power(s / a, CORNER_N) + np.power(c / b, CORNER_N)) ** (-1.0 / CORNER_N)

    ob, _ = PK.pillow("FlagCloth", material, rfun, 0.0, t, edge=0.035, n_phi=128, n_s=8)
    for v in ob.data.vertices:
        u = (v.co.x + a) / w                     # 棒の がわ 0 → はし 1
        v.co.z += -WAVE_Z * h * 2.0 * math.sin(2.0 * math.pi * u) * min(1.0, u * 4.0)
        v.co.y += WAVE_Y * math.sin(2.0 * math.pi * u - 0.6) * u
        v.co.x += CLOTH_X
        v.co.z += CLOTH_Z
    ob.data.update()
    return ob


def build_checkpoint_flag():
    pole = _pole(P.mat("FlagPole", COL["pole"], ROUGH))
    cloth = _cloth(P.mat("FlagCloth", COL["cloth"], ROUGH))
    print(f"  triangles: pole {P.tri_count([pole])}, cloth {P.tri_count([cloth])}")
    cloth.parent = pole
    cloth.matrix_parent_inverse = pole.matrix_world.inverted()
    pole.name = "checkpoint_flag"
    return pole
