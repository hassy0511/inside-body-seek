"""ひろう もの 4 つ：げんきの つぶ（heart_item）と えいよう 3 しゅるい（nutrient_a ほし・nutrient_b ほうせき・nutrient_c まめ）。

納品された 3D 用の 絵（art/concepts/W2_items/ の pickups_3d_front・pickups_3d_side。真上は 正面の 写しに ちかく、厚みが 真横と
合わないので 使わない：W2_03_取り込みの結果.md 9.3）から 測った 形で 作る。記録は docs/art_orders/W2_03_items_3D化の結果.md。

・前は +Y、上は +Z、単位は m。本人の 右は +X（正面の 絵では 左）。原点は 正面の 外形の はこの まん中（ゲームは 原点の まわりに まわして 上下に ゆらす：pickup.gd）。
・大きさは 発注の m（ほし 幅 0.9・厚さ 0.35、ほうせき 長さ 0.9、まめ 全長 0.9、ハート 幅 0.8）。絵は 600 px ＝ 1 m で 合う。
  ハートだけ 1.18 倍（前の 仮の ハートより 画面で 小さく しない。HEART の "scale"）。
・ハートと ほしは「まくら」の 形（pillow()）：正面の 外形（絵の 外形を 角度ごとに 測った 半径の 式）を、真横の 絵で 測った
  高さごとの 厚さで ふくらませる。おなじ 高さの 中では まん中が いちばん 厚く、ふちへ まるく うすく なる。
・ほうせきは 8 面体（面は 平ら）。まめは まがった だ円体 2 つ（前の 1 つが 下、うしろの 1 つが 上）。
・色は 絵の 色（部品ごとに 1 色。光らせない。ゴールの 光る 黄色と まぎれない ように ほしも 光らない）。

実行: python -m blender.characters heart_item nutrient_a nutrient_b nutrient_c
"""
from __future__ import annotations

import math

import numpy as np
from mathutils import Vector

try:
    from . import common as C
    from . import pod as P
except ImportError:  # blender -b -P で直接実行したとき
    import os
    import sys
    sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    from blender import common as C
    from blender import pod as P


# ------------------------------------------------------------------ 色（3D 用の 正面の 絵で いちばん 多い 色。spec の hex は 記録の 2 章）
COL = {
    "heart": "#FA5A5B",    # spec #EF6B6B
    "star": "#FBC627",     # spec #F7D24A
    "gem": "#5DC5F2",      # 絵の 3 つの 面 #75D6F9・#5CC2EE・#4CB5E5 の まん中。spec #7CCBF2
    "bean": "#FA7FAD",     # spec #F58FB6
    "heart_rim": "#FFE3E3",  # 絵には 無い：赤い 口・ちの くだで ハートが 見える ための うすい ふち（記録の 3.4）
}
HEART_RIM = 0.045          # ふちの 太さ（m。ハートの 大きさに した あと）
ROUGH = 0.55               # 半つや（spec）

# ------------------------------------------------------------------ 正面の 外形（左右 対称）
# 半径 r(φ) ＝ Σ a_k cos(kφ)（φ は 中心から 真上を 0 と した 角度、m）。絵の 外形を 0.5° ごとに 測って 最小二乗で 合わせた。
# 中心は 外形の はこの まん中から CZ m 上（ハートは へこみの 下、ほしは 腕の 中心）。
HEART = {
    "coef": [0.3551, 0.07621, -0.01668, -0.04821, -0.01122, -0.0129, -0.00533, -0.00852, -0.00299, -0.00427,
             -0.00188, -0.00291, -0.00129, -0.00199, -0.0009, -0.00134, -0.00072, -0.00105, -0.00061, -0.00081,
             -0.00047, -0.00064, -0.00046, -0.0005, -0.00039],
    "cz": -0.0333,
    "thick": 0.36,          # 真横の 絵 214 px
    # 絵の 大きさ（幅 0.8 m）の ままだと、前の 仮の ハート（球 2 つと 四角すい。幅 0.88・厚さ 0.48 m）より 画面で 3 わり 小さい
    # （まわる あいだの へいきん。smoke.gd の _item_screen_area）。子どもが 見つける 大きさを へらさない ため 1.18 倍（幅 0.94 m）
    "scale": 1.18,
    # 真横の 絵の 高さごとの 厚さ（いちばん 厚い 所 ＝ 1）。下の はし（u 0）から 上の はし（u 1）まで 21 点
    "side": [0.042, 0.308, 0.458, 0.579, 0.682, 0.766, 0.832, 0.893, 0.935, 0.967, 0.986, 1.0, 1.0, 0.986, 0.963,
             0.916, 0.855, 0.771, 0.654, 0.486, 0.093],
}
STAR = {
    "coef": [0.38245, 0.00682, -0.00454, 0.01241, 0.00056, 0.08225, -0.00228, -0.00519, 0.00414, -0.00092, 0.00145,
             -0.00072, -0.00015, 0.00072, 0.00105, 0.00049, -0.00009, -0.00014, -0.00048, -0.00025, -0.00064],
    "cz": -0.0467,
    "thick": 0.35,          # spec（真横の 絵は 194 px ＝ 0.32 m）
    "side": [0.098, 0.536, 0.67, 0.737, 0.784, 0.799, 0.789, 0.778, 0.794, 0.887, 0.969, 1.0, 0.964, 0.876, 0.778,
             0.722, 0.675, 0.624, 0.552, 0.438, 0.067],
}

# ほうせき：8 面体（上下の 頂点 ±0.45、左右 ±0.36、前後 ±0.275）
GEM = (0.36, 0.275, 0.45)

# まめ：まがった だ円体（正面の 絵の 2 つの まめに 合わせた）。中心 (x, y, z)、半径（長さ・はば・厚さ）、
# 長い 軸の 正面での 角度（度。+X から 上へ）、まがり（はしが はばの 向きに よる 量。m）。正面の 2 つの だ円の 合わさりを
# 絵の 外形に 重ねて 合わせた（IoU 0.97）。前後の ずれ（±0.085）と 厚さ（0.185）は 真横の 絵（2 つで 0.55 m）
BEANS = [
    {"c": (0.118, 0.085, -0.147), "r": (0.334, 0.252, 0.185), "ang": 3.1, "bend": 0.028},     # 前（下・絵の 左 ＝ 本人の 右 +X）
    {"c": (-0.139, -0.085, 0.084), "r": (0.339, 0.247, 0.185), "ang": 48.2, "bend": 0.020},   # うしろ（上・絵の 右）
]


# ------------------------------------------------------------------ まくらの 形
def outline_r(coef, phi, coef_sin=None):
    """r(φ) ＝ Σ a_k cos(kφ) ＋ Σ b_k sin(kφ)（φ は 真上を 0 と して 本人の 右（+X）へ まわる 角度）。"""
    phi = np.asarray(phi, dtype=float)
    r = sum(a * np.cos(k * phi) for k, a in enumerate(coef))
    if coef_sin:
        r = r + sum(b * np.sin((k + 1) * phi) for k, b in enumerate(coef_sin))
    return r


def _outline_poly(rfun, cz, n=720):
    phi = np.linspace(0.0, 2.0 * np.pi, n, endpoint=False)
    r = rfun(phi)
    return np.stack([r * np.sin(phi), cz + r * np.cos(phi)], axis=1)


def _seg_dist(pts, poly):
    """点 (N, 2) から 多角形の ふちまでの きょり。"""
    a = poly
    b = np.roll(poly, -1, axis=0)
    ab = b - a
    ll = (ab * ab).sum(-1)
    out = np.empty(len(pts))
    for i in range(0, len(pts), 2000):
        p = pts[i:i + 2000, None, :]
        t = np.clip(((p - a) * ab).sum(-1) / ll, 0.0, 1.0)
        q = a + t[..., None] * ab
        out[i:i + 2000] = np.sqrt(((p - q) ** 2).sum(-1)).min(1)
    return out


def pillow(name, material, rfun, cz, thick, side=None, edge=None, n_phi=128, n_s=14, n_rows=160):
    """正面の 外形 r(φ)（rfun。中心 (0, cz)）を 前後（Y）に ふくらませた 形。(オブジェクト, 前の 面の 高さ h(x, z) の 関数) を 返す。

    side：高さごとの 厚さ（下の はし 0 〜 上の はし 1 で 等間隔、いちばん 厚い 所 ＝ 1）。おなじ 高さの 中では、ふちからの
          きょり d を その 高さの いちばん 大きい d で わった t で まるく ふくらむ（√(1−(1−t)²)）。真横の 外形は side × thick。
    edge：side の かわりに、ふちから edge m で まるく 立ち上がって あとは 平らな 板（はたの ぬの）。
    """
    poly = _outline_poly(rfun, cz)
    zmin, zmax = poly[:, 1].min(), poly[:, 1].max()
    rows = np.linspace(zmin, zmax, n_rows)
    dmax_row = np.zeros(n_rows)
    side_u = None
    if side is not None:
        # 高さごとの いちばん 大きい d（まくらの まん中）
        xs = np.linspace(poly[:, 0].min(), poly[:, 0].max(), 240)
        for i, z in enumerate(rows):
            p = np.stack([xs, np.full_like(xs, z)], axis=1)
            ang = np.arctan2(p[:, 0], p[:, 1] - cz)
            rr = np.hypot(p[:, 0], p[:, 1] - cz)
            ins = rr <= rfun(ang)
            if ins.any():
                dmax_row[i] = _seg_dist(p[ins], poly).max()
        dmax_row = np.maximum(dmax_row, 1e-4)
        side_u = np.linspace(0.0, 1.0, len(side))

    def half_d(x, z, dd):
        if side is not None:
            u = (np.asarray(z) - zmin) / (zmax - zmin)
            tz = np.interp(u, side_u, side)
            t = np.clip(dd / np.interp(z, rows, dmax_row), 0.0, 1.0)
            return 0.5 * thick * tz * np.sqrt(1.0 - (1.0 - t) ** 2)
        t = np.clip(dd / edge, 0.0, 1.0)
        return 0.5 * thick * np.sqrt(1.0 - (1.0 - t) ** 2)

    def hfun(x, z):
        """前の 面の y（外形の 外では 0）。"""
        x = np.atleast_1d(np.asarray(x, dtype=float))
        z = np.atleast_1d(np.asarray(z, dtype=float))
        ang = np.arctan2(x, z - cz)
        ins = np.hypot(x, z - cz) <= rfun(ang)
        dd = _seg_dist(np.stack([x, z], 1), poly)
        return np.where(ins, half_d(x, z, dd), 0.0)

    phi = np.linspace(0.0, 2.0 * np.pi, n_phi, endpoint=False)
    s = np.sin(0.5 * np.pi * np.arange(1, n_s + 1) / n_s)   # ふちの 近くを こまかく
    r = rfun(phi)
    S, PH = np.meshgrid(s, phi, indexing="ij")
    R = np.broadcast_to(r, S.shape)
    X = S * R * np.sin(PH)
    Z = cz + S * R * np.cos(PH)
    d = _seg_dist(np.stack([X.ravel(), Z.ravel()], 1), poly).reshape(X.shape)
    d[-1] = 0.0                                             # ふちの 輪
    H = half_d(X, Z, d)
    hc = float(hfun(0.0, cz)[0])
    front = np.stack([X, H, Z], axis=-1)
    back = np.stack([X, -H, Z], axis=-1)[:-1][::-1]        # ふちの 輪は 前と 同じ 点
    rings = np.concatenate([front, back], axis=0)
    verts, faces = P.skin(rings, np.array([0.0, hc, cz]), np.array([0.0, -hc, cz]))
    return P.mesh_obj(name, verts, faces, material, inside=(0.0, 0.0, cz)), hfun


def fourier(coef, coef_sin=None):
    return lambda phi: outline_r(coef, phi, coef_sin)


def _center(ob):
    """原点を 外形の はこの まん中へ（ゲームは 原点の まわりに まわす）。"""
    v = np.array([p.co[:] for p in ob.data.vertices])
    mid = 0.5 * (v.min(axis=0) + v.max(axis=0))
    for p in ob.data.vertices:
        p.co = tuple(np.array(p.co[:]) - mid)
    ob.data.update()
    return ob


# ------------------------------------------------------------------ 作る
def _rim_shell(name, material, rfun, cz, thick, side, mid, scale, width):
    """うらがえしの から（inverted hull）：あらい まくらを 頂点の 法線の 向きへ width m ふくらませ、面を 内向きに する。
    片面だけ 描くので、見えるのは ハートの 外形の まわりの 細い ふちだけ（ハートの 前の 面は かくさない）。"""
    ob, _ = pillow(name, material, rfun, cz, thick, side=side, n_phi=64, n_s=7, n_rows=80)
    me = ob.data
    nrm = [v.normal.copy() for v in me.vertices]
    for v, n in zip(me.vertices, nrm):
        v.co = (v.co - Vector(mid)) * scale + n * width
    me.flip_normals()
    me.update()
    return ob


def build_heart_item():
    m = P.mat("HeartItem", COL["heart"], ROUGH)
    ob, _ = pillow("heart_item", m, fourier(HEART["coef"]), HEART["cz"], HEART["thick"], side=HEART["side"])
    v = np.array([p.co[:] for p in ob.data.vertices])
    mid = 0.5 * (v.min(axis=0) + v.max(axis=0))
    ob = _center(ob)
    for v in ob.data.vertices:
        v.co = v.co * HEART["scale"]
    ob.data.update()
    rim = _rim_shell("heart_item_rim", P.mat("HeartRim", COL["heart_rim"], 0.9), fourier(HEART["coef"]), HEART["cz"],
                     HEART["thick"], HEART["side"], mid, HEART["scale"], HEART_RIM)
    return C.join([ob, rim], "heart_item")


def build_nutrient_a():
    m = P.mat("NutrientStar", COL["star"], ROUGH)
    ob, _ = pillow("nutrient_a", m, fourier(STAR["coef"]), STAR["cz"], STAR["thick"], side=STAR["side"])
    return _center(ob)


def build_nutrient_b():
    m = P.mat("NutrientGem", COL["gem"], ROUGH)
    a, b, c = GEM
    verts = [(0, 0, c), (a, 0, 0), (0, b, 0), (-a, 0, 0), (0, -b, 0), (0, 0, -c)]
    faces = [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 1), (5, 2, 1), (5, 3, 2), (5, 4, 3), (5, 1, 4)]
    ob = P.mesh_obj("nutrient_b", verts, faces, m, inside=(0, 0, 0))
    for p in ob.data.polygons:
        p.use_smooth = False    # 面は 平ら（絵の 3 つの 色の 面）
    return ob


def _bean(name, material, spec, nu=40, nv=24):
    ca = math.radians(spec["ang"])
    ax = np.array([math.cos(ca), 0.0, math.sin(ca)])         # 長い 軸（正面の 面の 中）
    up = np.array([-math.sin(ca), 0.0, math.cos(ca)])        # はばの 向き（正面の 面の 中）
    L, W, T = spec["r"]
    bend = spec["bend"]

    def warp(p):
        # 単位球 → だ円体（x ＝ 長さ、z ＝ はば、y ＝ 厚さ）、はしを はばの 向きへ まげる（いんげんまめ）
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        loc = (x[..., None] * L) * ax + (z[..., None] * W + bend * x[..., None] ** 2) * up
        loc = loc + (y[..., None] * T) * np.array([0.0, 1.0, 0.0])
        return loc

    rings = P.unit_rings(nu, nv)
    pts = [warp(rings), warp(np.array([0.0, 0.0, 1.0])), warp(np.array([0.0, 0.0, -1.0]))]
    c = np.asarray(spec["c"], dtype=float)
    verts, faces = P.skin(pts[0] + c, pts[1] + c, pts[2] + c)
    return P.mesh_obj(name, verts, faces, material, inside=c)


def build_nutrient_c():
    m = P.mat("NutrientBean", COL["bean"], ROUGH)
    parts = [_bean(f"nutrient_c{i}", m, b) for i, b in enumerate(BEANS)]
    ob = C.join(parts, "nutrient_c")
    return _center(ob)
