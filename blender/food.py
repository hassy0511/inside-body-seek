"""たべものの かたまり（food）。しょくどうの じゃまもの（カルテ 2 の「はやぐい」。lump.gd が この GLB を 出す）と カードの 絵。

納品された 3D 用の 絵（art/concepts/W2_items/ の obstacles_3d_front・obstacles_3d_side。真上は 正面の 写しなので 使わない：
W2_03_取り込みの結果.md 9.3）から 測った 形で 作る。記録は docs/art_orders/W2_03_items_3D化の結果.md。

・前は +Y、上は +Z、単位は m。本人の 右は +X（正面の 絵では 左）。原点は 外形の はこの まん中。
・大きさは 発注の m（幅 1.6。絵は 320 px ＝ 1 m で 高さ 1.36、真横の 奥行き 1.1）。ゲームの かたまりは もっと 大きい
  （lump.gd が 前と 同じ 大きさ（幅 2.8 m）に のばす）。
・体：まくらの 形（blender/pickups.py の pillow()）。正面の 外形（でこぼこの 雲の 形、下は 平ら）を、真横の 絵で 測った
  高さごとの 奥行きで ふくらませる。
・前の 面の 3 つの 具（白・にんじんの オレンジ・やさいの みどり）は 体の 前の 面に そって はった ふくらみ。位置・大きさ・
  かたむきは 正面の 絵の 色の 所の 重心と ひろがり（共分散）から。真横の 絵の とおり 前へ すこし もり上がる。
・色は 絵の 色（つやなし。光らない）。のみこんだ やわらかい たべもので、石では ない（とがった 所・かたい ふちを 作らない）。

実行: python -m blender.characters food
"""
from __future__ import annotations

import math

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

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
    "body": "#976643",     # 絵（spec #BF8558）
    "white": "#F3E7D8",    # 絵（spec #FFF9F1）
    "carrot": "#FB892C",   # 絵（spec #F59531）
    "veg": "#96B34E",      # 絵（spec #91B95F）
}
ROUGH = {"body": 0.9, "white": 0.85, "carrot": 0.85, "veg": 0.85}

# 正面の 外形：中心は 外形の はこの まん中から 本人の 右へ CX、下の はしから CZ 上。r(φ) ＝ Σ a cos ＋ Σ b sin（φ は 真上 0、+X へ）。
# 絵の 外形と 重ねて IoU 0.996
CX = -0.0469
CZ = 0.4922
COS = [0.73307, 0.12732, -0.06826, 0.0574, -0.00024, 0.00434, 0.01683, -0.00046, 0.00718, 0.0013, -0.00594, -0.00007,
       -0.0032, -0.00306, 0.00201, 0.00069, -0.00084, -0.0004, 0.00082, 0.00133, 0.00017]
SIN = [0.01854, 0.0024, -0.0035, 0.01168, 0.01266, -0.00197, -0.01253, -0.0064, 0.00541, 0.0031, -0.0021, 0.00058,
       0.00082, 0.00011, 0.00143, 0.0, -0.00105, -0.00033, -0.00059, -0.00062]
DEPTH = 1.10                # 真横の 絵 354 px
# 真横の 絵の 高さごとの 奥行き（いちばん 大きい 所 ＝ 1。下の はし u 0 〜 上の はし u 1）。下は 平らなので 0.41 から
SIDE = [0.412, 0.771, 0.836, 0.924, 0.944, 0.955, 0.972, 0.952, 0.924, 0.941, 0.927, 0.887, 0.828, 0.802, 0.794, 0.771,
        0.726, 0.655, 0.556, 0.381, 0.065]

# 具：正面の 絵の 色の 所の 重心（x ＝ 本人の 右 ＋、z ＝ 下の はしから）、半径（長・短）、長い 軸の 角度（度。+X から 上へ）、
# 前へ もり上がる 高さ（m。真横の 絵）
TOPPINGS = [
    # 白は 絵では 1 つの 大きな だ円（長さ 0.75 m）。茶色の 上の ほうに ある 白い だ円は 目に 見えた（点検）ので、
    # 同じ 所・同じ かたむきで 大小 2 つに わける（絵の 白の ひろがりの 中）
    {"name": "white", "c": (0.365, 0.888), "ab": (0.19, 0.165), "ang": -34.0, "lift": 0.07},
    {"name": "white", "c": (0.016, 1.123), "ab": (0.13, 0.115), "ang": -20.0, "lift": 0.06},
    {"name": "carrot", "c": (-0.416, 0.699), "ab": (0.276, 0.224), "ang": -16.0, "lift": 0.10},
    {"name": "veg", "c": (0.220, 0.329), "ab": (0.363, 0.202), "ang": 16.4, "lift": 0.07},
]
# うしろの 面の 具（絵には 無い。ゲームでは かたまりが ころがる（peristalsis.gd が _body を まわす）ので、うしろを 向いても
# たべものに 見える ように 前の 具を 左右 はんたいに した 形で うしろにも はる）
BACK_TOPPINGS = [
    {"name": "veg", "c": (-0.300, 1.000), "ab": (0.30, 0.18), "ang": 30.0, "lift": 0.07},
    {"name": "white", "c": (0.330, 0.760), "ab": (0.20, 0.15), "ang": 10.0, "lift": 0.06},
    {"name": "carrot", "c": (-0.200, 0.380), "ab": (0.25, 0.20), "ang": -12.0, "lift": 0.09},
]
# 上と 下の 面の 具（まえ・うしろの 面の 具は ころがって 上・下を 向いた とき 見えない）。からだの まん中から dir の 向きの
# 面の 点に はる、平たい だ円体（ab ＝ 面に そった 半径、lift ＝ 面から 出る 高さ、ang ＝ 面の 中での 向き）
EDGE_TOPPINGS = [
    {"name": "carrot", "dir": (-0.25, 0.35, 1.0), "ab": (0.17, 0.13), "ang": 20.0, "lift": 0.07},
    {"name": "veg", "dir": (0.30, -0.35, 1.0), "ab": (0.20, 0.12), "ang": -30.0, "lift": 0.06},
    # 下の 面（ひらたい）：4 つを はなして ちらす（よせると 目・はな・口の 顔に 見えた）
    {"name": "white", "dir": (0.95, 0.35, -1.0), "ab": (0.16, 0.11), "ang": 40.0, "lift": 0.035},
    {"name": "veg", "dir": (-0.85, -0.45, -1.0), "ab": (0.18, 0.12), "ang": -10.0, "lift": 0.035},
    {"name": "carrot", "dir": (0.25, -0.65, -1.0), "ab": (0.15, 0.12), "ang": 25.0, "lift": 0.035},
    {"name": "veg", "dir": (-0.25, 0.55, -1.0), "ab": (0.14, 0.09), "ang": 70.0, "lift": 0.03},
]


def _topping(name, material, t, hfun, n_r=6, n_t=24, back=False):
    """体の 前の 面に そって はった だ円の ふくらみ（ふちは 体の 中に 2 cm もぐる）。back：うしろの 面（前後 対称の 体）。"""
    a, b = t["ab"]
    ca = math.radians(t["ang"])
    ax = np.array([math.cos(ca), math.sin(ca)])
    up = np.array([-math.sin(ca), math.cos(ca)])
    c = np.array(t["c"])
    rho = np.sin(0.5 * np.pi * np.arange(1, n_r + 1) / n_r)
    th = np.linspace(0.0, 2.0 * np.pi, n_t, endpoint=False)
    R, TH = np.meshgrid(rho, th, indexing="ij")
    p = c + (R * a * np.cos(TH))[..., None] * ax + (R * b * np.sin(TH))[..., None] * up
    x, z = p[..., 0], p[..., 1]
    base = hfun(x.ravel() - CX, z.ravel()).reshape(x.shape)
    bump = t["lift"] * np.sqrt(np.clip(1.0 - R ** 2, 0.0, 1.0)) ** 0.6 - 0.02 * (R ** 6)
    front = np.stack([x, base + bump, z], axis=-1)
    under = np.stack([x, base - 0.03, z], axis=-1)[:-1][::-1]
    rings = np.concatenate([front, under], axis=0)
    hc = float(hfun(np.array([c[0] - CX]), np.array([c[1]]))[0])
    sg = -1.0 if back else 1.0
    rings[..., 1] *= sg
    verts, faces = P.skin(rings, np.array([c[0], sg * (hc + t["lift"]), c[1]]), np.array([c[0], sg * (hc - 0.03), c[1]]))
    return P.mesh_obj(name, verts, faces, material, inside=(c[0], sg * hc, c[1]))


def _edge_topping(name, material, t, body, center, n_u=16, n_v=6):
    """からだの まん中から t["dir"] の 向きの 面の 点に、面に そって 平たい だ円体を はる（下の 半分は 体の 中）。"""
    d = Vector(t["dir"]).normalized()
    me = body.data
    tree = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [tuple(p.vertices) for p in me.polygons])
    hit, nrm, _, _ = tree.ray_cast(Vector(center) + d * 3.0, -d)
    nrm = np.array(nrm[:]) / np.linalg.norm(nrm[:])
    hit = np.array(hit[:])
    ref = np.array([1.0, 0.0, 0.0]) if abs(nrm[0]) < 0.9 else np.array([0.0, 1.0, 0.0])
    e1 = np.cross(nrm, ref)
    e1 /= np.linalg.norm(e1)
    e2 = np.cross(nrm, e1)
    ca = math.radians(t["ang"])
    ax, up = math.cos(ca) * e1 + math.sin(ca) * e2, -math.sin(ca) * e1 + math.cos(ca) * e2
    a, b = t["ab"]
    h = t["lift"] + 0.04
    base = hit - nrm * 0.04
    lat = np.linspace(0.0, 0.5 * np.pi, n_v + 1)[1:]          # 上の 極から 赤道まで（下の 半分は 体の 中なので 作らない）
    th = np.linspace(0.0, 2.0 * np.pi, n_u, endpoint=False)
    L, TH = np.meshgrid(lat, th, indexing="ij")
    rings = (base + (np.sin(L) * a * np.cos(TH))[..., None] * ax + (np.sin(L) * b * np.sin(TH))[..., None] * up
             + (np.cos(L) * h)[..., None] * nrm)
    tuck = base - nrm * 0.03 + (rings[-1] - base) * 0.6       # 赤道の 下で 体の 中へ すぼめる
    rings = np.concatenate([rings, tuck[None]], axis=0)
    verts, faces = P.skin(rings, base + nrm * h, base - nrm * 0.05)
    return P.mesh_obj(name, verts, faces, material, inside=tuple(base + nrm * 0.02))


def build_food():
    m = {k: P.mat("Food" + k.capitalize(), COL[k], ROUGH[k]) for k in COL}
    body, hfun = PK.pillow("food_body", m["body"], PK.fourier(COS, SIN), CZ, DEPTH, side=SIDE, n_phi=128, n_s=14)
    for v in body.data.vertices:
        v.co.x += CX
    body.data.update()
    tops = [_topping("food_" + t["name"], m[t["name"]], t, hfun) for t in TOPPINGS]
    tops += [_topping("food_back_" + t["name"], m[t["name"]], t, hfun, back=True) for t in BACK_TOPPINGS]
    center = (CX, 0.0, CZ)
    tops += [_edge_topping("food_edge_" + t["name"], m[t["name"]], t, body, center) for t in EDGE_TOPPINGS]
    print(f"  triangles: body {P.tri_count([body])}, toppings {P.tri_count(tops)}")
    # Godot の glTF 読みこみは 1 つ目の マテリアルに 頂点カラーを 使わない（pod.py）。どれも 頂点カラーは 1 なので 順は 問わない
    ob = C.join([body] + tops, "food")
    return PK._center(ob)
