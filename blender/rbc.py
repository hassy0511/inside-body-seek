"""せっけっきゅう（rbc）。けっかん（血管）の なかま（さわって おうえんする。ちの ながれに のって すすむ）。

納品された 3D 用の絵（art/concepts/W2_friends/ の rbc_3d_front・back・side_right、rbc_faces、rbc_oxygen）から 測った 寸法で 作る。
rbc_3d_top（顔の ない 円盤の 正面）と rbc_3d_front_right45（かたむけた 円盤）は 寸法に 使わない（取り込みの 結果 3.3）。
寸法・色・絵との ちがいは docs/art_orders/W2_02_rbc_3D化の結果.md。

・前は +Y、上は +Z、単位は m。本人の 右は +X（正面の 絵では 左）。原点は 体の まん中。
・体：立てた 円盤 1 つ（直径 1.4）。円盤の 軸は 前後（Y）。りょう面とも まん中が へこむ（体の 事実。真横の 絵は 顔の 面だけ
  へこんで 見えるが、背面の 絵と 三面図は りょう面）。厚さは まん中 0.20・ふち 0.36（spec_3d）。厚さの 式は
  T(x) = √(1−x²)·(C0 + C2·x² + C4·x⁴)（x ＝ 半径 ÷ 0.7。赤血球の 形を あらわす ふつうの 式）。C4 は 真横の 絵の 外形に
  合わせ、C2 は いちばん 厚い 所が 0.36 に なる ように 決める（x 0.62 あたり ＝ 半径 0.43 m。正面の 絵の へこみの ふち）。
・へこみの 中は すこし こい 色（頂点カラー。絵の へこみ #D85F51 ÷ ふち #ED6D5E ≒ 0.9）。形の かげと あわせて、
  赤い けっかんの 中でも へこみが 見える。
・顔（白目・黒目・光・口）は 前の へこみの 面に はった うすい ふくらみ。正面の 絵の 顔（＝表情シートの「通常」）。
  口（ひらいた 口と 舌）は 別の ノード MouthRest（ふだんの 口。カード・ずかんは この 顔）。
・FaceTired（こまった 顔：表情シートの 右下の ハの字の まゆと なみの 口）と MouthHappy（うれしい 顔：右上の 山の まゆと
  大きく ひらいた 口）も 別の ノード。ゲーム（friend.gd）は おうえん まで FaceTired、おうえんの あとは MouthHappy を 出し、
  どちらかが 出て いる あいだは MouthRest を かくす。GLB を 見せる だけの 道具（ModelLib.instance）は FaceTired を かくす。
・さんその つぶは モデルに 入れない（friend.gd が コードで 作る。おうえんの あとだけ）。
・色は 部品ごとに 1 色。体は ならびの 絵（friends_lineup_r2）の こい 朱 #FC5842（spec #E77F71 は けっかんの ゆか
  #FE7D7A と ΔE 12 しか ちがわず、ゆかに とけた。記録の 4 章）。シェーダー・テクスチャ・半透明は 使わない。

実行: python -m blender.characters rbc
"""
from __future__ import annotations

import math

import numpy as np

try:
    from . import common as C
    from . import pod as P
except ImportError:  # blender -b -P で直接実行したとき
    import os
    import sys
    sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    from blender import common as C
    from blender import pod as P

import bpy


# ------------------------------------------------------------------ 寸法（m。正面の 絵 1037 px ＝ 1.4 m。1.350 mm/px）
R = 0.70                      # 半径
T0 = 0.20                     # まん中の 厚さ
T_MAX = 0.36                  # ふちの 厚さ（いちばん 厚い 所）
C4 = -0.50                    # 厚さの 式の 4 次の 係数（真横の 絵の 外形に 合わせた）
DIMPLE_TINT = 0.82            # へこみの まん中の 色の 倍率（頂点カラー）
DIMPLE_EDGE = (0.30, 0.50)    # 色が こい ところから ふつうに もどる 半径（m）

# 顔（正面の 絵の 座標。u ＝ 画像の 右 ＋（本人の 左）、v ＝ 体の まん中からの 高さ）
EYE_U = 0.180                 # 白目の まん中
EYE_V = 0.084
EYE_AB = (0.091, 0.115)       # 白目の 半径（横、たて）
PUPIL_U = 0.146               # 黒目の まん中（白目より 内がわ）
PUPIL_V = 0.077
PUPIL_AB = (0.060, 0.080)
SPARK_DU = 0.031              # 光の 点（黒目の 画像の 右上。両目で 同じ 向き）
SPARK_V = 0.118
SPARK_R = 0.0145

# ふだんの 口（正面の 絵：上の ふちは ゆるい 笑い、下は 丸い U、下の 半分に 舌）
REST = dict(w=0.119, top_end=-0.027, top_mid=-0.043, zc=-0.058, depth=0.102, p=2.3, tongue_top=-0.100, tongue_drop=0.022)
# うれしい 口（表情シートの 右上。ひとまわり 大きく、ふかい）
HAPPY = dict(w=0.136, top_end=-0.040, top_mid=-0.054, zc=-0.070, depth=0.150, p=2.2, tongue_top=-0.152, tongue_drop=0.026)
# まゆ（表情シートの 右上：目の 上の 山なり。右下：ハの字＝内がわが 高い）
BROW_W = 0.012                # 線の 太さの 半分
HAPPY_BROW = dict(u=0.180, v=0.262, half=0.068, arch=0.040)
TIRED_BROW = dict(u=0.176, v=0.240, half=0.074, rise=0.062, bend=0.010)
# こまった 口（表情シートの 右下：よこ長で、上下の ふちが なみうつ。両はしの 近くが 太く、まん中が ほそい）
TIRED_MOUTH = dict(w=0.122, zc=-0.095, thin=0.040, thick=0.078)

H_WHITE = 0.010
H_PUPIL = 0.006
H_SPARK = 0.003
H_MOUTH = 0.009
H_TONGUE = 0.003
H_BROW = 0.008
H_ALT = 0.004                 # MouthHappy・FaceTired は ふだんの 口より すこし 高く（重なっても 下が 出ない）
SINK = 0.004

# ------------------------------------------------------------------ 色（sRGB）
# 体：ならびの 絵 #FC5842（3D 用の 絵は #E26657 前後、spec #E77F71、雰囲気画の せっけっきゅう #E43B3B）。記録の 4 章。
# 白目 #F3DED5・黒目 #321F18・光 #F4DDD3（正面の 絵）。口の 中 #66211B・舌 #C45347（spec）。まゆ #4E1E16（表情シート）。
COL = {
    "body": "#FC5842",
    "white": "#F3DED5",
    "pupil": "#321F18",
    "spark": "#FFF9F1",
    "mouth": "#66211B",
    "tongue": "#C45347",
    "brow": "#4E1E16",
}
ROUGH = {"body": 0.62, "white": 0.9, "pupil": 0.45, "spark": 0.5, "mouth": 0.9, "tongue": 0.8, "brow": 0.85}


# ------------------------------------------------------------------ 体の 形
def _c2():
    """いちばん 厚い 所が T_MAX に なる C2（二分法。きまった 数で 毎回 同じ）。"""
    x = np.linspace(0.0, 1.0, 2001)

    def tmax(c2):
        return float(np.max(np.sqrt(1.0 - x * x) * (T0 + c2 * x * x + C4 * x ** 4)))
    lo, hi = 0.0, 3.0
    for _ in range(60):
        mid = 0.5 * (lo + hi)
        if tmax(mid) < T_MAX:
            lo = mid
        else:
            hi = mid
    return 0.5 * (lo + hi)


C2 = _c2()


def thickness(r):
    """半径 r（m）での 厚さ（m）。"""
    x = np.clip(np.asarray(r, dtype=float) / R, 0.0, 1.0)
    return np.sqrt(np.clip(1.0 - x * x, 0.0, None)) * (T0 + C2 * x * x + C4 * x ** 4)


def half_t(r):
    return 0.5 * thickness(r)


def half_t_slope(r):
    e = 1e-5
    r = np.asarray(r, dtype=float)
    return (half_t(r + e) - half_t(np.maximum(r - e, 0.0))) / (r + e - np.maximum(r - e, 0.0))


def build_body(m_body, nu=72, nphi=26):
    """円盤：前の まん中 → ふち → うしろの まん中 の 輪の 列（Y の 軸の まわりの 回転体）。"""
    phi = np.linspace(0.0, np.pi / 2, nphi + 1)[1:]          # 0 は 極
    x = np.sin(phi)                                          # ふちの 近くに 点を あつめる（ふちが 丸く なる）
    r = R * x
    y = half_t(r)
    y[-1] = 0.0
    a = np.linspace(0.0, 2.0 * np.pi, nu, endpoint=False)
    rows = []
    for ri, yi in zip(r, y):
        rows.append(np.stack([ri * np.cos(a), np.full(nu, yi), ri * np.sin(a)], axis=-1))
    for ri, yi in zip(r[-2::-1], y[-2::-1]):
        rows.append(np.stack([ri * np.cos(a), np.full(nu, -yi), ri * np.sin(a)], axis=-1))
    rings = np.array(rows)
    verts, faces = P.skin(rings, np.array([0.0, T0 / 2, 0.0]), np.array([0.0, -T0 / 2, 0.0]))
    vv = np.array(verts)
    rr = np.hypot(vv[:, 0], vv[:, 2])
    k = DIMPLE_TINT + (1.0 - DIMPLE_TINT) * _smooth(DIMPLE_EDGE[0], DIMPLE_EDGE[1], rr)
    tint = np.stack([k, k, k], axis=-1)
    return P.mesh_obj("rbc_body", verts, faces, m_body, inside=np.zeros(3), tint=tint)


def _smooth(a, b, x):
    t = np.clip((np.asarray(x, dtype=float) - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


# ------------------------------------------------------------------ 顔：前の へこみの 面に はる ふくらみ
def surf_point(u, v):
    """正面の 絵の 座標（u ＝ 画像の 右、v ＝ 上）→ 前の 面の 点と 外向きの 法線。"""
    u = np.asarray(u, dtype=float)
    v = np.asarray(v, dtype=float)
    X = -u
    Z = v
    r = np.hypot(X, Z)
    Y = half_t(r)
    s = half_t_slope(r)
    rs = np.maximum(r, 1e-9)
    n = np.stack([-s * X / rs, np.ones_like(r), -s * Z / rs], axis=-1)
    n = n / np.linalg.norm(n, axis=-1, keepdims=True)
    return np.stack([X, Y, Z], axis=-1), n


def wrap(u, v, lift):
    p, n = surf_point(u, v)
    return p + n * np.asarray(lift, dtype=float)[..., None]


def bump(s):
    s = np.clip(np.asarray(s, dtype=float), 0.0, 1.0)
    return (1.0 - s ** 4) ** 0.25


RINGS = (0.5, 0.78, 0.9, 0.96, 1.0)


def _decal(name, material, rings2d, centre, h, under, base_lift=0.0, inner=None):
    n_r = len(rings2d)
    rows = []
    for i, r2 in enumerate(rings2d):
        base = (under(r2[:, 0], r2[:, 1]) if under is not None else np.zeros(len(r2))) + base_lift
        lift = base - SINK if i == n_r - 1 else base + h * bump(RINGS[i])
        rows.append(wrap(r2[:, 0], r2[:, 1], lift))
    ref = wrap(np.array(0.0), np.array(0.0), np.array(-0.05))   # 体の 中の 点（面の 向きを そろえる）
    if inner is not None:
        base = (under(inner[:, 0], inner[:, 1]) if under is not None else np.zeros(len(inner))) + base_lift
        rows.insert(0, wrap(inner[:, 0], inner[:, 1], base + h))
        verts, faces = P.skin(np.array(rows))
    else:
        b0 = (under(np.array([centre[0]]), np.array([centre[1]]))[0] if under is not None else 0.0) + base_lift
        start = wrap(np.array(centre[0]), np.array(centre[1]), np.array(b0 + h))
        verts, faces = P.skin(np.array(rows), start=start)
    ob = P.mesh_obj(name, verts, faces, material, inside=ref)
    if inner is not None:
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
        bm.to_mesh(ob.data)
        bm.free()
        ob.data.update()
    return ob


def decal_ellipse(name, material, c, ab, h, under=None, nu=32, base_lift=0.0):
    th = np.linspace(0.0, 2.0 * np.pi, nu, endpoint=False)
    rings = [np.stack([c[0] + s * ab[0] * np.cos(th), c[1] + s * ab[1] * np.sin(th)], axis=-1) for s in RINGS + (1.0,)]
    return _decal(name, material, rings, np.array(c), h, under, base_lift)


def decal_stroke(name, material, path, w, h, under=None, n_cap=5, base_lift=0.0):
    path = np.asarray(path, dtype=float)
    tan = np.gradient(path, axis=0)
    tan /= np.linalg.norm(tan, axis=-1, keepdims=True)
    nrm = np.stack([-tan[:, 1], tan[:, 0]], axis=-1)
    caps = np.linspace(0.0, np.pi, n_cap + 2)[1:-1]
    rings = []
    for s in (0.0,) + RINGS + (1.0,):
        k = s * w
        side_a = path + nrm * k
        cap_b = [path[-1] + k * (math.cos(a) * nrm[-1] + math.sin(a) * tan[-1]) for a in caps]
        side_b = path[::-1] - nrm[::-1] * k
        cap_a = [path[0] + k * (-math.cos(a) * nrm[0] - math.sin(a) * tan[0]) for a in caps]
        rings.append(np.concatenate([side_a, cap_b, side_b, cap_a]))
    return _decal(name, material, rings[1:], None, h, under, base_lift, inner=rings[0])


def decal_poly(name, material, outline, centre, h, under=None, base_lift=0.0):
    """星形の 外形（まん中から 見て 1 回だけ 交わる）の ふくらみ。"""
    outline = np.asarray(outline, dtype=float)
    centre = np.asarray(centre, dtype=float)
    rings = [centre + s * (outline - centre) for s in RINGS + (1.0,)]
    return _decal(name, material, rings, centre, h, under, base_lift)


def _radial(outline, centre):
    d = outline - centre
    ang = np.arctan2(d[:, 1], d[:, 0])
    rad = np.hypot(d[:, 0], d[:, 1])
    o = np.argsort(ang)
    ang, rad = ang[o], rad[o]
    ang = np.concatenate([ang[-1:] - 2.0 * np.pi, ang, ang[:1] + 2.0 * np.pi])
    rad = np.concatenate([rad[-1:], rad, rad[:1]])

    def s_of(u, v):
        du = np.asarray(u, dtype=float) - centre[0]
        dv = np.asarray(v, dtype=float) - centre[1]
        return np.hypot(du, dv) / np.interp(np.arctan2(dv, du), ang, rad)
    return s_of


# ------------------------------------------------------------------ 目
def build_eyes(m_white, m_pupil, m_spark):
    out = []
    eyes = [(np.array([sx * EYE_U, EYE_V]), np.array([sx * PUPIL_U, PUPIL_V])) for sx in (-1.0, 1.0)]

    def ell(u, v, c, ab, h):
        s = np.sqrt(((u - c[0]) / ab[0]) ** 2 + ((v - c[1]) / ab[1]) ** 2)
        return np.where(s < 1.0, h * bump(s), 0.0)

    def whites(u, v):
        return sum(ell(u, v, c, EYE_AB, H_WHITE) for c, _ in eyes)

    def pupils(u, v):
        return sum(ell(u, v, pc, PUPIL_AB, H_PUPIL) for _, pc in eyes)

    for c, pc in eyes:
        tag = "L" if c[0] > 0 else "R"      # 画像の 右 ＝ 本人の 左
        out.append(decal_ellipse(f"rbc_white{tag}", m_white, c, EYE_AB, H_WHITE, nu=36))
        out.append(decal_ellipse(f"rbc_pupil{tag}", m_pupil, pc, PUPIL_AB, H_PUPIL, under=whites, nu=30))
        sc = np.array([pc[0] + SPARK_DU, SPARK_V])
        out.append(decal_ellipse(f"rbc_spark{tag}", m_spark, sc, (SPARK_R, SPARK_R), H_SPARK,
                                 under=lambda u, v: whites(u, v) + pupils(u, v), nu=16))
    return out


# ------------------------------------------------------------------ 口
def mouth_outline(d, n_top=22, n_side=3, n_low=36):
    """上の ふち（ゆるい 笑い）→ 左の たての 辺 → 下の U → 右の たての 辺。d は REST か HAPPY。"""
    W, p = d["w"], d["p"]
    ut = np.linspace(W, -W, n_top)
    top = np.stack([ut, d["top_mid"] + (d["top_end"] - d["top_mid"]) * (ut / W) ** 2], axis=-1)
    zs = np.linspace(d["top_end"], d["zc"], n_side + 2)[1:-1]
    left = np.stack([np.full_like(zs, -W), zs], axis=-1)
    t = np.linspace(0.0, np.pi, n_low + 2)[1:-1]
    c, sn = np.cos(t), np.sin(t)
    low = np.stack([-W * np.sign(c) * np.abs(c) ** (2.0 / p), d["zc"] - d["depth"] * sn ** (2.0 / p)], axis=-1)
    right = np.stack([np.full_like(zs, W), zs[::-1]], axis=-1)
    return np.concatenate([top, left, low, right])


def _mouth_low(d, u):
    q = np.clip(1.0 - np.abs(np.asarray(u) / d["w"]) ** d["p"], 0.0, 1.0)
    return d["zc"] - d["depth"] * q ** (1.0 / d["p"])


def tongue_outline(d, inset=0.006, n_top=20, n_low=30):
    W = d["w"] - inset

    def arc(u):
        return d["tongue_top"] - d["tongue_drop"] * (u / d["w"]) ** 2

    def low(u):
        return _mouth_low(d, u * d["w"] / W) + inset

    lo, hi = 0.0, W
    for _ in range(40):
        mid = 0.5 * (lo + hi)
        if arc(mid) > low(mid):
            lo = mid
        else:
            hi = mid
    ue = lo
    ut = np.linspace(ue, -ue, n_top)
    ul = np.linspace(-ue, ue, n_low + 2)[1:-1]
    return np.concatenate([np.stack([ut, arc(ut)], axis=-1), np.stack([ul, low(ul)], axis=-1)])


def build_open_mouth(tag, d, m_mouth, m_tongue, base_lift=0.0):
    out = mouth_outline(d)
    c = np.array([0.0, 0.5 * (d["top_mid"] + d["zc"] - d["depth"])])
    s_mouth = _radial(out, c)

    def mouth_h(u, v):
        s = s_mouth(u, v)
        return np.where(s < 1.0, H_MOUTH * bump(s), 0.0)

    mouth = decal_poly(f"rbc_mouth_{tag}", m_mouth, out, c, H_MOUTH, base_lift=base_lift)
    tout = tongue_outline(d)
    tc = np.array([0.0, 0.5 * (d["tongue_top"] + _mouth_low(d, 0.0))])
    tongue = decal_poly(f"rbc_tongue_{tag}", m_tongue, tout, tc, H_TONGUE, under=mouth_h, base_lift=base_lift)
    return [mouth, tongue]


def tired_mouth_outline(n=40):
    """よこ長の なみの 口：まん中の 線は まっすぐ、太さは 両はしの 近く（|u| ＝ w/2）で 太く、まん中で ほそい。"""
    d = TIRED_MOUTH
    W = d["w"]
    u = W * np.cos(np.linspace(0.0, np.pi, n))           # はしに 点を あつめる
    env = np.sqrt(np.clip(1.0 - (u / W) ** 4, 0.0, None))
    half = env * (d["thin"] + (d["thick"] - d["thin"]) * np.sin(np.pi * np.abs(u) / W) ** 2) * 0.5
    top = np.stack([u, d["zc"] + half], axis=-1)
    low = np.stack([u[::-1], d["zc"] - half[::-1]], axis=-1)
    return np.concatenate([top[:-1], low[:-1]])


# ------------------------------------------------------------------ まゆ
def happy_brow_path(sx, n=15):
    d = HAPPY_BROW
    t = np.linspace(-1.0, 1.0, n)
    return np.stack([sx * d["u"] + d["half"] * t, d["v"] + d["arch"] * (1.0 - t * t) - d["arch"] * 0.5], axis=-1)


def tired_brow_path(sx, n=15):
    """ハの字：内がわ（顔の まん中より）が 高い。sx ＝ 画像の 右（+1）／左（−1）の 目。"""
    d = TIRED_BROW
    t = np.linspace(-1.0, 1.0, n)              # −1 ＝ 内がわ、+1 ＝ 外がわ
    u = sx * (d["u"] + d["half"] * t)
    v = d["v"] - 0.5 * d["rise"] * t + d["bend"] * (1.0 - t * t)
    return np.stack([u, v], axis=-1)


# ------------------------------------------------------------------ 組み立て
def build_rbc():
    m = {k: P.mat("Rbc" + k.capitalize(), COL[k], ROUGH[k]) for k in COL}
    body = build_body(m["body"])
    eyes = build_eyes(m["white"], m["pupil"], m["spark"])
    rest = build_open_mouth("rest", REST, m["mouth"], m["tongue"])

    happy = build_open_mouth("happy", HAPPY, m["mouth"], m["tongue"], base_lift=H_ALT)
    for sx in (-1.0, 1.0):
        happy.append(decal_stroke(f"rbc_brow_happy{int(sx)}", m["brow"], happy_brow_path(sx), BROW_W, H_BROW))
    tout = tired_mouth_outline()
    tired = [decal_poly("rbc_mouth_tired", m["mouth"], tout, np.array([0.0, TIRED_MOUTH["zc"]]), H_MOUTH, base_lift=H_ALT)]
    for sx in (-1.0, 1.0):
        tired.append(decal_stroke(f"rbc_brow_tired{int(sx)}", m["brow"], tired_brow_path(sx), BROW_W, H_BROW))

    # へこみの 底の うすい かげ（ふちに かこまれた 所）。頂点カラーに かける（体の 色の 倍率と いっしょ）
    P.bake_soft_shadow([body], [body], dist=0.25, floor=0.5, dark=(0.80, 0.74, 0.72), ground=0.0, rays=32, soften=2)

    # Godot の glTF 読みこみは、メッシュの 1 つ目の マテリアルに 頂点カラーを 使わない（pod.py と 同じ）。
    # 影の 要らない 光の 点を 1 つ目に する
    sparks = [o for o in eyes if "spark" in o.name]
    parts = sparks + [body] + [o for o in eyes if o not in sparks]
    print(f"  C2 {C2:.4f}  triangles: body {P.tri_count([body])}, eyes {P.tri_count(eyes)}, rest mouth {P.tri_count(rest)}"
          f", happy {P.tri_count(happy)}, tired {P.tri_count(tired)}  total {P.tri_count(parts + rest + happy + tired)}")
    ob = C.join(parts, "rbc")
    children = [C.join(rest, "MouthRest"), C.join(happy, "MouthHappy"), C.join(tired, "FaceTired")]
    for c in children:
        c.parent = ob
        c.matrix_parent_inverse = ob.matrix_world.inverted()
    return ob
