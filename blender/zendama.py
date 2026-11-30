"""ぜんだまきん（zendama）。しょうちょう（小腸）の なかま（さわって おうえんする。ゆっくり うろうろ 動く）。

納品された 3D 用の絵（art/concepts/W2_friends/ の zendama_3d_*・zendama_faces）から 測った 寸法で 作る。
寸法・色・絵との ちがいは docs/art_orders/W2_02_zendama_3D化の結果.md。

・前は +Y、上は +Z、単位は m。本人の 右は +X（正面の 絵では 左）。
・寸法は 絵の 座標（体の いちばん 下 ＝ z 0、体の てっぺん ＝ z 0.914、葉の 先 ＝ z 1.10。spec の 高さ 1.1 m）で 書き、
  原点を OZ に ずらして から 全体を SCALE（1.2）倍 する（ゲームでは 高さ 1.32 m。取り込みの 決め 5 章 3「ぜんだまきんは 1.2 倍」）。
・体：たての だ円体。正面と 真横の 外形の 幅を 4 px ごとに 測って、上下で 指数の ちがう 超だ円（いちばん 太い 所は 下から 0.435）に
  合わせた（正面・真横・背面で 同じ 形に なる。ずれは 5 mm 以下）。よこの 切り口は だ円（45° の 絵の 幅と 合う）。
・葉：厚い 1 枚（アーモンド形。ねもとは 丸く、先は とがる。まん中の すじで くぼむ）。体の てっぺんに じかに さし、
  本人の 左まえへ たおす（正面で 17°、真横で 27°）。ゲームの カメラ（うしろ上）と 背面の 絵で 葉の 面が ひろく 見える 向き。
・顔（白目・黒目・光・口）は 体の 前の 面に はった うすい ふくらみ。3D 用の 正面の 絵の 顔（＝表情シートの「通常」）。
・うれしい 口（表情シートの「うれしい」の 開いた 口と 舌）は 別の ノード MouthHappy（本体の 子）。線の 笑顔より 高く
  ふくらませて、見える ときは 線の 笑顔を すっぽり かくす。ゲームは おうえん される まで かくす（friend.gd）。
・色は 部品ごとに 1 色（絵の 平らな 所の 中央値）。葉の 下と 体の 下の うすい かげは 頂点カラー（Col）に 焼く。
  シェーダー・テクスチャ・半透明は 使わない。作りの 道具は blender/pod.py と 共通。

実行: python -m blender.characters zendama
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


# ------------------------------------------------------------------ 寸法（m。絵の 座標：体の 底 z 0）
# 縮尺：正面の 絵の 体の 高さ 910 px ＝ 0.914 m（葉こみ 1095 px ＝ 1.10 m。1.0044 mm/px）。真横・背面は 自分の 体の 高さで そろえた。
SCALE = 1.2
# 原点：ゲームでの 底から 0.90 m 上（friend.gd は 原点を ゆかから 0.9 ＋ radius·0.3 ＝ 1.11 m に 置き、±0.15 ゆらす）。
# ゆかの でこぼこも 入れて、しょうちょうで はかった 底は ゆかから 約 0.0〜0.5 m（記録の 9 章）。おうえんの ふくらみは
# friend.gd が 底を 中心に する ので ゆかに もぐらない。足もとの かげも friend.gd（うろうろ 動く なかま）。
OZ = 0.90 / SCALE

H = 0.914                     # 体の 高さ（葉なし）
BODY = dict(
    A=0.3495,                 # 半幅（正面。いちばん 太い 所）
    B=0.2884,                 # 半奥行き（真横）
    zm=0.435,                 # いちばん 太い 所の 高さ
    nt=2.2, nb=1.92,          # 上・下の 丸さ（2 で だ円。上は 少し 肩が はり、下は 少し とがる）
)

# 葉（絵の 座標）。ねもとは 体の てっぺんに LEAF_SINK だけ うまる
LEAF_LEN = 0.30               # ねもとから 先まで（見える 所は 約 0.25）
LEAF_W = 0.13                 # 半幅（いちばん 広い 所）
LEAF_T = 0.034                # 半厚み
LEAF_SINK = 0.05
LEAF_LEAN = (-0.3, 0.5, 1.0)  # たおす 向き（本人の 左まえ。正面で 17°、真横で 27°。うしろから 葉の 面が ひろく 見える ように
                              # 左への たおれを 小さく した。レビューの あと。前は (-0.62, 0.62, 1) で うしろからは 細い 刃だった）
LEAF_BEND = 0.7               # 先へ いくほど 前へ まがる 量（ねもとは 立ち、先は ねる）
LEAF_SHAPE = (1.0, 0.85)      # はばの 式 t^a·(1−t)^b の a（ねもとの 丸さ）と b（先の とがり）
LEAF_FOLD = 0.38              # まん中の すじで 折れる 量（ふちが 半幅 × これだけ 上がる）

# 顔（正面の 絵の 座標。u ＝ 本人の 右 ＋、z ＝ 底からの 高さ）
EYE_U = 0.150                 # 白目の まん中
EYE_Z = 0.539
EYE_AB = (0.0884, 0.1045)     # 白目の 半径（横、たて）
PUPIL_U = 0.1205              # 黒目の まん中（白目より 内がわ。白目の ふちに とどく）
PUPIL_Z = 0.536
PUPIL_AB = (0.0563, 0.0688)
SPARK_U = 0.1346              # 光の 点（黒目の 左上。両目で 同じ 向き）
SPARK_Z = 0.5695
SPARK_R = 0.0168
SPARK_MIRROR = False          # 絵は 両目とも 画像の 左上（鏡に しない）
MOUTH_HALF = 0.063            # 口（線の 笑顔）の はしまで（線の まん中）
MOUTH_END_Z = 0.4225
MOUTH_LOW_Z = 0.386
MOUTH_W = 0.0098              # 線の 太さの 半分

# うれしい 口（表情シートの「うれしい」：上は まっすぐ、下は 丸い U。舌は 下 半分で 上の ふちが 山なり）
HAPPY_W = 0.078
HAPPY_TOP = 0.429             # 上の ふち（線の 笑顔の はしと 同じ 高さ）
HAPPY_ZC = 0.405              # 下の U の 中心
HAPPY_B = 0.091
HAPPY_P = 2.3
TONGUE_TOP = 0.387
TONGUE_DROP = 0.022
TONGUE_INSET = 0.005

H_WHITE = 0.008
H_PUPIL = 0.006
H_SPARK = 0.003
H_MOUTH = 0.005
H_HAPPY = 0.010
H_TONGUE = 0.003
SINK = 0.004

# ------------------------------------------------------------------ 色（sRGB。絵の 平らな 所の 中央値）
# 体：正面 #88D3A2・背面 #86D5A4・真横 #88D3A2（spec #8FD6A0）。葉：正面 #79B53F（spec #79B63F）。
# 白目 #FCFAF6、黒目と 口の 線 #302517（こげ茶。spec の 紺 #202333 では ない）。うれしい 口 #922B28、舌 #ED7C80。
COL = {
    "body": "#88D3A2",
    "leaf": "#79B63F",
    "white": "#FCFAF6",
    "pupil": "#302517",
    "mouth": "#2E2516",
    "mouth_open": "#922B28",
    "tongue": "#ED7C80",
}
ROUGH = {"body": 0.9, "leaf": 0.85, "white": 0.9, "spark": 0.5, "pupil": 0.45, "mouth": 0.9,
         "mouth_open": 0.9, "tongue": 0.8}


# ------------------------------------------------------------------ 体
def profile(z):
    """高さ z での 太さの 割合（0〜1）。"""
    B = BODY
    t = np.asarray(z, dtype=float) - B["zm"]
    c = np.where(t > 0.0, H - B["zm"], B["zm"])
    n = np.where(t > 0.0, B["nt"], B["nb"])
    return np.clip(1.0 - np.abs(t / c) ** n, 0.0, 1.0) ** (1.0 / n)


def body_grad(p):
    """体の 面の 外向きの 法線（F ＝ (x/a)² ＋ (y/b)² − 1 の こう配を 数値で）。"""
    p = np.asarray(p, dtype=float)

    def F(q):
        f = np.maximum(profile(q[..., 2]), 1e-4)
        return (q[..., 0] / (BODY["A"] * f)) ** 2 + (q[..., 1] / (BODY["B"] * f)) ** 2 - 1.0
    e = 1e-4
    g = []
    for k in range(3):
        d = np.zeros(3)
        d[k] = e
        g.append((F(p + d) - F(p - d)) / (2.0 * e))
    g = np.stack(g, axis=-1)
    return g / np.linalg.norm(g, axis=-1, keepdims=True)


def build_body(m_body, nu=64, nv=48):
    B = BODY
    # 上下の 極に あつまる ように、角 ψ で 高さと 太さを 決める（超だ円の 式と 同じ）
    psi = np.linspace(-np.pi / 2, np.pi / 2, nv + 1)[1:-1]
    s, c = np.sin(psi), np.cos(psi)
    up = s > 0
    z = np.where(up, B["zm"] + (H - B["zm"]) * np.abs(s) ** (2.0 / B["nt"]),
                 B["zm"] - B["zm"] * np.abs(s) ** (2.0 / B["nb"]))
    f = np.where(up, c ** (2.0 / B["nt"]), c ** (2.0 / B["nb"]))
    th = np.linspace(0.0, 2.0 * np.pi, nu, endpoint=False)
    rings = np.stack([B["A"] * f[:, None] * np.cos(th)[None, :],
                      B["B"] * f[:, None] * np.sin(th)[None, :],
                      np.repeat(z[:, None], nu, axis=1)], axis=-1)
    off = np.array([0.0, 0.0, OZ])
    verts, faces = P.skin(rings - off, np.array([0.0, 0.0, 0.0]) - off, np.array([0.0, 0.0, H]) - off)
    return P.mesh_obj("zendama_body", verts, faces, m_body, inside=np.array([0.0, 0.0, B["zm"]]) - off)


# ------------------------------------------------------------------ 葉
def _unit(v):
    v = np.asarray(v, dtype=float)
    return v / np.linalg.norm(v)


def leaf_frame():
    """葉の 向き：d ＝ たおす 向き、w ＝ はばの 向き、n ＝ 葉の 面の 向き。"""
    d = _unit(LEAF_LEAN)
    # はばは 水平（たおす 向きに 直角）。葉の 面は 上・うしろを むく（真上と 背面の 絵で 葉の 面が 広く 見える）
    w = _unit(np.cross((0.0, 0.0, 1.0), d))
    n = _unit(np.cross(d, w))
    if n[2] < 0.0:
        n = -n
    return d, w, n


def leaf_width(t):
    """ねもと（t 0）から 先（t 1）までの はばの 割合：ねもとは 丸く、先は とがる。"""
    t = np.clip(np.asarray(t, dtype=float), 0.0, 1.0)
    a, b = LEAF_SHAPE
    g = t ** a * (1.0 - t) ** b
    tm = a / (a + b)                      # g の いちばん 大きい 所
    return g / (tm ** a * (1.0 - tm) ** b)


def leaf_centre(t):
    d, w, n = leaf_frame()
    base = np.array([0.0, 0.0, H - LEAF_SINK])
    up = np.array([0.0, 0.0, 1.0])
    # ねもとは まっすぐ 上に 近く、先へ いくほど d の 向きへ ねる
    t = np.asarray(t, dtype=float)[..., None]
    # 2 次の ベジェ：ねもと → 中の 点（d より 立った 向きに 半分）→ 先（d の 向きに LEAF_LEN）
    dir0 = _unit(up + (d - up) * (1.0 - LEAF_BEND))
    p1 = base + 0.5 * LEAF_LEN * dir0
    p2 = base + LEAF_LEN * d
    return (1.0 - t) ** 2 * base + 2.0 * (1.0 - t) * t * p1 + t * t * p2


def build_leaf(m_leaf, nr=26, nu=28):
    d, w, n = leaf_frame()
    ts = np.linspace(0.0, 1.0, nr + 2)[1:-1]
    ts = ts ** 1.15
    phi = np.linspace(0.0, 2.0 * np.pi, nu, endpoint=False)
    rings = []
    for t in ts:
        c = leaf_centre(t)
        ww = LEAF_W * leaf_width(t)
        tt = LEAF_T * max(leaf_width(t), 0.0) ** 0.55
        v = ww * np.cos(phi)
        h = tt * np.sin(phi) + LEAF_FOLD * ww * np.cos(phi) ** 2
        rings.append(c[None, :] + v[:, None] * w[None, :] + h[:, None] * n[None, :])
    rings = np.array(rings)
    off = np.array([0.0, 0.0, OZ])
    start = leaf_centre(0.0) + LEAF_FOLD * 0.0 * n
    end = leaf_centre(1.0)
    verts, faces = P.skin(rings - off, start - off, end - off)
    inside = leaf_centre(0.4) + n * LEAF_FOLD * 0.3 * LEAF_W - off
    return P.mesh_obj("zendama_leaf", verts, faces, m_leaf, inside=inside)


# ------------------------------------------------------------------ 顔：体の 前の 面に はる ふくらみ
def wrap(u, v, lift):
    """正面の 絵の 座標（u ＝ X、v ＝ 底からの 高さ）を 体の 前の 面へ まっすぐ 投影し、法線の 向きに lift 浮かせる。"""
    u = np.asarray(u, dtype=float)
    v = np.asarray(v, dtype=float)
    f = np.maximum(profile(v), 1e-4)
    yy = BODY["B"] * f * np.sqrt(np.clip(1.0 - (u / (BODY["A"] * f)) ** 2, 1e-9, None))
    p = np.stack([u, yy, v], axis=-1)
    nrm = body_grad(p)
    p = p + nrm * np.asarray(lift, dtype=float)[..., None]
    return p - np.array([0.0, 0.0, OZ])


def bump(s):
    s = np.clip(np.asarray(s, dtype=float), 0.0, 1.0)
    return (1.0 - s ** 4) ** 0.25


RINGS = (0.5, 0.78, 0.9, 0.96, 1.0)


def ellipse_height(u, v, c, ab, h):
    s = np.sqrt(((u - c[0]) / ab[0]) ** 2 + ((v - c[1]) / ab[1]) ** 2)
    return np.where(s < 1.0, h * bump(s), 0.0)


def _decal(name, material, rings2d, centre, h, under, inner=None):
    n_r = len(rings2d)
    rows = []
    for i, r2 in enumerate(rings2d):
        base = under(r2[:, 0], r2[:, 1]) if under is not None else np.zeros(len(r2))
        lift = base - SINK if i == n_r - 1 else base + h * bump(RINGS[i])
        rows.append(wrap(r2[:, 0], r2[:, 1], lift))
    ref = wrap(np.array(0.0), np.array(EYE_Z), np.array(-0.2))   # 体の 中の 点（面の 向きを そろえる）
    if inner is not None:
        base = under(inner[:, 0], inner[:, 1]) if under is not None else np.zeros(len(inner))
        rows.insert(0, wrap(inner[:, 0], inner[:, 1], base + h))
        verts, faces = P.skin(np.array(rows))
    else:
        b0 = under(np.array([centre[0]]), np.array([centre[1]]))[0] if under is not None else 0.0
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


def decal_ellipse(name, material, c, ab, h, under=None, nu=32):
    th = np.linspace(0.0, 2.0 * np.pi, nu, endpoint=False)
    rings = [np.stack([c[0] + s * ab[0] * np.cos(th), c[1] + s * ab[1] * np.sin(th)], axis=-1) for s in RINGS + (1.0,)]
    return _decal(name, material, rings, np.array(c), h, under)


def decal_stroke(name, material, path, w, h, under=None, n_cap=5):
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
    return _decal(name, material, rings[1:], None, h, under, inner=rings[0])


def decal_poly(name, material, outline, centre, h, under=None):
    """星形の 外形（まん中から 見て 1 回だけ 交わる）の ふくらみ。"""
    outline = np.asarray(outline, dtype=float)
    centre = np.asarray(centre, dtype=float)
    rings = [centre + s * (outline - centre) for s in RINGS + (1.0,)]
    return _decal(name, material, rings, centre, h, under)


def build_face(m_white, m_pupil, m_spark, m_mouth):
    out = []
    eyes = []
    for sx in (-1.0, 1.0):   # sx ＝ 3D の X の 向き（+1 ＝ 本人の 右 ＝ 絵の 左）
        eyes.append((sx, np.array([sx * EYE_U, EYE_Z]), np.array([sx * PUPIL_U, PUPIL_Z])))

    def whites(u, v):
        return sum(ellipse_height(u, v, c, EYE_AB, H_WHITE) for _, c, _ in eyes)

    def pupils(u, v):
        return sum(ellipse_height(u, v, pc, PUPIL_AB, H_PUPIL) for _, _, pc in eyes)

    for sx, c, pc in eyes:
        tag = "R" if sx > 0 else "L"
        out.append(decal_ellipse(f"zendama_white{tag}", m_white, c, EYE_AB, H_WHITE, nu=32))
        out.append(decal_ellipse(f"zendama_pupil{tag}", m_pupil, pc, PUPIL_AB, H_PUPIL, under=whites, nu=28))
        # 光の 点：絵は 両目とも 黒目の 画像の 左上（本人の 右上）
        du = SPARK_U - PUPIL_U
        sc = np.array([pc[0] + (du if not SPARK_MIRROR else sx * du), SPARK_Z])
        out.append(decal_ellipse(f"zendama_spark{tag}", m_spark, sc, (SPARK_R, SPARK_R), H_SPARK,
                                 under=lambda u, v: whites(u, v) + pupils(u, v), nu=16))
    sag = MOUTH_END_Z - MOUTH_LOW_Z
    rad = (MOUTH_HALF ** 2 + sag ** 2) / (2.0 * sag)
    half = math.asin(MOUTH_HALF / rad)
    ang = np.linspace(-half, half, 15)
    path = np.stack([rad * np.sin(ang), MOUTH_LOW_Z + rad * (1.0 - np.cos(ang))], axis=-1)
    out.append(decal_stroke("zendama_mouth", m_mouth, path, MOUTH_W, H_MOUTH))
    return out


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


def _happy_low(u):
    q = np.clip(1.0 - np.abs(np.asarray(u) / HAPPY_W) ** HAPPY_P, 0.0, 1.0)
    return HAPPY_ZC - HAPPY_B * q ** (1.0 / HAPPY_P)


def happy_outline(n_top=20, n_side=4, n_low=36):
    """右はし（上）→ 上の ふち → 左はし（上）→ 左の たての 辺 → 下の U → 右の たての 辺。"""
    W = HAPPY_W
    ut = np.linspace(W, -W, n_top)
    top = np.stack([ut, np.full_like(ut, HAPPY_TOP)], axis=-1)
    zs = np.linspace(HAPPY_TOP, HAPPY_ZC, n_side + 2)[1:-1]
    left = np.stack([np.full_like(zs, -W), zs], axis=-1)
    t = np.linspace(0.0, np.pi, n_low + 2)[1:-1]
    c, sn = np.cos(t), np.sin(t)
    low = np.stack([-W * np.sign(c) * np.abs(c) ** (2.0 / HAPPY_P), HAPPY_ZC - HAPPY_B * sn ** (2.0 / HAPPY_P)], axis=-1)
    right = np.stack([np.full_like(zs, W), zs[::-1]], axis=-1)
    return np.concatenate([top, left, low, right])


def tongue_outline(n_top=20, n_low=30):
    ins = TONGUE_INSET
    W = HAPPY_W - ins

    def arc(u):
        return TONGUE_TOP - TONGUE_DROP * (u / HAPPY_W) ** 2

    def low(u):
        return _happy_low(u * HAPPY_W / W) + ins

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


def build_happy_mouth(m_open, m_tongue):
    out = happy_outline()
    c = np.array([0.0, 0.5 * (HAPPY_TOP + HAPPY_ZC - HAPPY_B)])
    s_mouth = _radial(out, c)

    def mouth_h(u, v):
        s = s_mouth(u, v)
        return np.where(s < 1.0, H_HAPPY * bump(s), 0.0)

    mouth = decal_poly("zendama_mouth_open", m_open, out, c, H_HAPPY)
    tout = tongue_outline()
    tc = np.array([0.0, 0.5 * (TONGUE_TOP + _happy_low(0.0) + TONGUE_INSET)])
    tongue = decal_poly("zendama_tongue", m_tongue, tout, tc, H_TONGUE, under=mouth_h)
    return [mouth, tongue]


# ------------------------------------------------------------------ 組み立て
def build_zendama():
    m_body = P.mat("ZendamaBody", COL["body"], ROUGH["body"])
    m_leaf = P.mat("ZendamaLeaf", COL["leaf"], ROUGH["leaf"])
    m_white = P.mat("ZendamaWhite", COL["white"], ROUGH["white"])
    m_spark = P.mat("ZendamaSpark", COL["white"], ROUGH["spark"])
    m_pupil = P.mat("ZendamaPupil", COL["pupil"], ROUGH["pupil"])
    m_mouth = P.mat("ZendamaMouth", COL["mouth"], ROUGH["mouth"])
    m_open = P.mat("ZendamaMouthOpen", COL["mouth_open"], ROUGH["mouth_open"])
    m_tongue = P.mat("ZendamaTongue", COL["tongue"], ROUGH["tongue"])

    body = build_body(m_body)
    leaf = build_leaf(m_leaf)
    face = build_face(m_white, m_pupil, m_spark, m_mouth)
    happy = build_happy_mouth(m_open, m_tongue)

    # 葉の ねもとの まわりの うすい かげ（体）と、下を 向いた 面の 少しの 暗さ（絵の 体は 下ほど こい 緑）
    solid = [body, leaf]
    P.bake_soft_shadow(solid, solid, dist=0.12, floor=0.45, dark=(0.62, 0.70, 0.62), ground=0.12, soften=3)

    # Godot の glTF 読みこみは、メッシュの 1 つ目の マテリアルに 頂点カラーを 使わない（pod.py と 同じ）。
    # 影の 要らない 光の 点を 1 つ目に する
    sparks = [o for o in face if "spark" in o.name]
    parts = sparks + [body, leaf] + [o for o in face if o not in sparks]
    print(f"  triangles: body {P.tri_count([body])}, leaf {P.tri_count([leaf])}, face {P.tri_count(face)}"
          f", happy mouth {P.tri_count(happy)}  total {P.tri_count(parts + happy)}")
    ob = C.join(parts, "zendama")
    # うれしい 口は 名前で さがす 別の 部品（ゲームは おうえんされる まで かくす。friend.gd）。原点は 本体と 同じ
    mh = C.join(happy, "MouthHappy")
    for o in (ob, mh):
        o.scale = (SCALE, SCALE, SCALE)
        C.set_active(o)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    mh.parent = ob
    mh.matrix_parent_inverse = ob.matrix_world.inverted()
    return ob
