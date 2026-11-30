"""あくだまきん（akudama）。しょうちょう（小腸）の てき（船を おいかける）。

納品された 3D 用の絵（art/concepts/W2_enemies/ の akudama_3d_*・akudama_turnaround）から 測った 寸法で 作る。
寸法・色・絵との ちがいは docs/art_orders/W2_01_akudama_3D化の結果.md。

・前は +Y、上は +Z、単位は m。原点は 体の まん中（高さの まん中）。本人の 右は +X（正面の 絵では 左）。
・大きさ：spec（高さ 1.1 m）の S ＝ 1.5 倍（むしばきん・ピロリきんと 同じ くらいの 倍率）。高さ 1.65、幅 1.17、奥行き 1.03。
・体：たて長の たまご。高さ 0.1 ごとの 幅（正面・背面の 絵の 平均）と 奥行き（真横の 絵）を 測った 表から 作る。
  どの 高さでも 断面は だ円。下が ほんの 少し 太い（絵の とおり）。両はしは 楕円より 少し とがる。
・顔（白目・黒目・光・まゆ・への字口）は 体の 前の 面に はった ふくらみ。正面の 絵の 位置で 置く（正面から まっすぐ 投影）。
  まゆは 太く 高く（絵の 真横・45° で 体から 出て 見える 厚さ）。
・色は 部品ごとに 1 色（絵から 測った hex）。下を 向いた 面の 少しの 暗さと、まゆの 下の うすい 影は 頂点カラー（Col）に 焼いて ある。
  シェーダーと テクスチャは 使わない。作りの 道具は blender/pod.py と 共通、顔の ふくらみは blender/mushiba.py と 同じ やりかた。

実行: python -m blender.characters akudama
"""
from __future__ import annotations

import math

import bpy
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


# ------------------------------------------------------------------ 寸法（m）
S = 1.5                     # spec → ゲームの 倍率
H = 1.10 * S                # 体の 高さ（spec 1.1 m）
HZ = H / 2.0
# 絵の 外形（高さ ＝ 1）。t ＝ -0.9（下）… +0.9（上）を 0.1 ごと。正面 1068 px・背面 1055 px の 幅の 平均と、真横 1062 px の 奥行き
T_TAB = np.round(np.arange(-0.9, 0.91, 0.1), 2)
W_TAB = np.array([0.2972, 0.4094, 0.4913, 0.5547, 0.6055, 0.6458, 0.6752, 0.6955, 0.7070, 0.7099,
                  0.7033, 0.6896, 0.6670, 0.6366, 0.5968, 0.5469, 0.4838, 0.4018, 0.2899])
D_TAB = np.array([0.2439, 0.3442, 0.4181, 0.4765, 0.5226, 0.5593, 0.5876, 0.6078, 0.6196, 0.6224,
                  0.6186, 0.6064, 0.5904, 0.5612, 0.5273, 0.4840, 0.4294, 0.3597, 0.2608])


def _fit(tab):
    """幅 ÷ √(1 − t²) は はしまで なめらか（はしは 円に 近い 丸み）。6 次の 式で ならして、√(1 − t²) を かけて もどす。"""
    g = tab / np.sqrt(1.0 - T_TAB ** 2)
    return np.polyfit(T_TAB, g, 6)


_GW = _fit(W_TAB)
_GD = _fit(D_TAB)


def half_w(z):
    """高さ z（m）での 体の 半幅（X）。"""
    t = np.clip(np.asarray(z, dtype=float) / HZ, -1.0, 1.0)
    return 0.5 * H * np.polyval(_GW, t) * np.sqrt(np.maximum(1.0 - t * t, 0.0))


def half_d(z):
    """高さ z（m）での 体の 半分の 奥行き（Y）。"""
    t = np.clip(np.asarray(z, dtype=float) / HZ, -1.0, 1.0)
    return 0.5 * H * np.polyval(_GD, t) * np.sqrt(np.maximum(1.0 - t * t, 0.0))


# 顔（正面の 絵の 座標を m に した もの。k ＝ 1.65 m / 1068 px。u ＝ 本人の 右 ＋（絵の 左）、z ＝ 上）
EYE_C = (0.2362, 0.0805)       # 白目の まん中（絵：(∓149, 56) px から、見なおしで 外・下へ 4 px。内と 上の ふちは そのまま）
EYE_AB = (0.1559, 0.1729)      # 白目の 半径（97×108 px に 見なおしで ＋4 px。絵の 白目の 外と 下の ふちに 合わせた）
PUPIL_C = (0.1723, 0.0904)     # 黒目の まん中（(∓111.5, 58.5) px。白目の 内がわ（はなの ほう）の ふちに ふれる）
PUPIL_AB = (0.0888, 0.1058)    # 黒目の 半径（57.5×68.5 px）
SPARK = (0.0494, 0.0448)       # 光の 点：黒目の まん中から 絵の 右上（両目とも 同じ 向き。(32, 29) px）
SPARK_R = 0.0201               # （13 px）
BROW_IN = (0.1004, 0.1815)     # まゆの 内の はし（丸い はしの 中心。(∓65, 117.5) px）
BROW_OUT = (0.3051, 0.2974)    # 外の はし（(∓197.5, 192.5) px）。約 29°、内がわが 下
BROW_W = 0.0348                # まゆの 太さの 半分（45 px の 半分）
MOUTH_HALF = 0.064             # への字口の はし（線の まん中。(±41, -84) px）
MOUTH_END_Z = -0.1298
MOUTH_TOP_Z = -0.0966          # まん中の いちばん 上（-62.5 px）
MOUTH_W = 0.0108               # 線の 太さの 半分（14 px の 半分）

# 面からの 高さ（m）
H_WHITE = 0.025     # 真横・45° で 絵の 目の 出かたに 近づけた（前は 0.012）
H_PUPIL = 0.008
H_SPARK = 0.005
H_BROW = 0.034
H_MOUTH = 0.010
SINK = 0.006        # ふちは 体の 面より これだけ 下へ もぐらせる

# ------------------------------------------------------------------ 色（絵から 測った sRGB）
COL = {
    "body": "#836681",      # 体（絵の 平らな 所の 中央値。上 #90718D・まん中 #826580・下 #795E77。spec は #75617B）
    "white": "#FDFBF8",     # 白目・光の 点
    "pupil": "#3F302F",     # 黒目（絵の こげ茶。spec の こん色では ない）
    "brow": "#3F302F",      # まゆ（spec の まゆ毛の 色 ＝ 絵の 色）
    "mouth": "#3F302F",
}


# ------------------------------------------------------------------ 体
def build_body(m_body, nu=72, nv=48):
    """たまご：高さの 輪（極に 近い ほど こまかく）× まわり。断面は だ円（半幅 half_w、半奥行き half_d）。"""
    th = np.linspace(0.0, np.pi, nv + 1)[1:-1]
    zs = HZ * np.cos(th)          # 上 → 下
    u = np.linspace(0.0, 2.0 * np.pi, nu, endpoint=False)
    rings = []
    for z in zs:
        a = float(half_w(z))
        b = float(half_d(z))
        rings.append(np.stack([a * np.cos(u), b * np.sin(u), np.full(nu, z)], axis=-1))
    verts, faces = P.skin(np.array(rings), start=np.array([0.0, 0.0, HZ]), end=np.array([0.0, 0.0, -HZ]))
    return P.mesh_obj("akudama_body", verts, faces, m_body, inside=(0.0, 0.0, 0.0))


# ------------------------------------------------------------------ 顔：体の 面に はる ふくらみ
def surface(u, v):
    """正面の 座標（u ＝ X、v ＝ Z）を 体の 前の 面へ まっすぐ 投影した 点と、その 法線。"""
    u = np.asarray(u, dtype=float)
    v = np.asarray(v, dtype=float)

    def y_of(uu, vv):
        a = half_w(vv)
        b = half_d(vv)
        return b * np.sqrt(np.maximum(1.0 - (uu / np.maximum(a, 1e-6)) ** 2, 1e-6))

    y = y_of(u, v)
    e = 1e-4
    yu = (y_of(u + e, v) - y_of(u - e, v)) / (2.0 * e)
    yv = (y_of(u, v + e) - y_of(u, v - e)) / (2.0 * e)
    n = np.stack([-yu, np.ones_like(y), -yv], axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return np.stack([u, y, v], axis=-1), n


def wrap(u, v, lift):
    p, n = surface(u, v)
    return p + n * np.asarray(lift, dtype=float)[..., None]


def bump(s):
    """ふくらみの 断面（s ＝ 0 まん中 … 1 ふち）。上は 平らで、ふちは 丸く 落ちる。"""
    s = np.clip(np.asarray(s, dtype=float), 0.0, 1.0)
    return (1.0 - s ** 4) ** 0.25


RINGS = (0.5, 0.78, 0.9, 0.96, 1.0)


def ellipse_height(u, v, c, ab, h):
    s = np.sqrt(((u - c[0]) / ab[0]) ** 2 + ((v - c[1]) / ab[1]) ** 2)
    return np.where(s < 1.0, h * bump(s), 0.0)


def decal_ellipse(name, material, c, ab, h, under=None, nu=32):
    th = np.linspace(0.0, 2.0 * np.pi, nu, endpoint=False)
    rings = []
    for s in RINGS + (1.0,):
        rings.append(np.stack([c[0] + s * ab[0] * np.cos(th), c[1] + s * ab[1] * np.sin(th)], axis=-1))
    return _decal(name, material, rings, np.array(c), h, under)


def decal_stroke(name, material, path, w, h, under=None, n_cap=6):
    """太さ 2w の 線の ふくらみ（まゆ・口）。はしは 丸い。path は (N, 2) の m。"""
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


def _decal(name, material, rings2d, centre, h, under, inner=None):
    n_r = len(rings2d)
    rows = []
    for i, r2 in enumerate(rings2d):
        base = under(r2[:, 0], r2[:, 1]) if under is not None else np.zeros(len(r2))
        if i == n_r - 1:
            lift = base - SINK
        else:
            lift = base + h * bump(RINGS[i])
        rows.append(wrap(r2[:, 0], r2[:, 1], lift))
    if inner is not None:
        base = under(inner[:, 0], inner[:, 1]) if under is not None else np.zeros(len(inner))
        rows.insert(0, wrap(inner[:, 0], inner[:, 1], base + h))
        verts, faces = P.skin(np.array(rows))
    else:
        b0 = under(np.array([centre[0]]), np.array([centre[1]]))[0] if under is not None else 0.0
        start = wrap(np.array(centre[0]), np.array(centre[1]), np.array(b0 + h))
        verts, faces = P.skin(np.array(rows), start=start)
    ob = P.mesh_obj(name, verts, faces, material, inside=(0.0, 0.0, 0.0))
    if inner is not None:
        _merge(ob)
    return ob


def _merge(ob, dist=1e-6):
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=dist)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.update()


def build_face(m_white, m_pupil, m_spark, m_brow, m_mouth):
    out = []
    eyes = []
    for sx in (-1.0, 1.0):   # sx ＝ 3D の X の 向き（+1 ＝ 本人の 右 ＝ 絵の 左）
        c = np.array([sx * EYE_C[0], EYE_C[1]])
        pc = np.array([sx * PUPIL_C[0], PUPIL_C[1]])
        eyes.append((sx, c, np.array(EYE_AB), pc, np.array(PUPIL_AB)))

    def whites(u, v):
        return sum(ellipse_height(u, v, c, ab, H_WHITE) for _, c, ab, _, _ in eyes)

    def pupils(u, v):
        return sum(ellipse_height(u, v, pc, pab, H_PUPIL) for _, _, _, pc, pab in eyes)

    for sx, c, ab, pc, pab in eyes:
        tag = "R" if sx > 0 else "L"
        out.append(decal_ellipse(f"akudama_white{tag}", m_white, c, ab, H_WHITE, nu=40))
        out.append(decal_ellipse(f"akudama_pupil{tag}", m_pupil, pc, pab, H_PUPIL, under=whites, nu=32))
        # 光の 点：絵の 右上 ＝ 3D の -X・上（両目とも 同じ）
        sc = pc + np.array([-SPARK[0], SPARK[1]])
        out.append(decal_ellipse(f"akudama_spark{tag}", m_spark, sc, (SPARK_R, SPARK_R), H_SPARK,
                                 under=lambda u, v: whites(u, v) + pupils(u, v), nu=16))
        a = np.array([sx * BROW_IN[0], BROW_IN[1]])
        b = np.array([sx * BROW_OUT[0], BROW_OUT[1]])
        path = a + (b - a) * np.linspace(0.0, 1.0, 10)[:, None]
        out.append(decal_stroke(f"akudama_brow{tag}", m_brow, path, BROW_W, H_BROW,
                                under=lambda u, v: whites(u, v) + pupils(u, v)))
    # への字口：上へ ふくらむ 円弧（はし (±0.064, -0.130)、まん中 -0.097）
    sag = MOUTH_TOP_Z - MOUTH_END_Z
    rad = (MOUTH_HALF ** 2 + sag ** 2) / (2.0 * sag)
    half = math.asin(min(MOUTH_HALF / rad, 1.0))
    ang = np.linspace(-half, half, 13)
    path = np.stack([rad * np.sin(ang), MOUTH_TOP_Z - rad * (1.0 - np.cos(ang))], axis=-1)
    out.append(decal_stroke("akudama_mouth", m_mouth, path, MOUTH_W, H_MOUTH))
    return out


# ------------------------------------------------------------------ 組み立て
def build_akudama():
    m_spark = P.mat("AkudamaSpark", COL["white"], 0.5)
    m_body = P.mat("AkudamaBody", COL["body"], 0.9)
    m_white = P.mat("AkudamaWhite", COL["white"], 0.9)
    m_pupil = P.mat("AkudamaPupil", COL["pupil"], 0.45)
    m_brow = P.mat("AkudamaBrow", COL["brow"], 0.85)
    m_mouth = P.mat("AkudamaMouth", COL["mouth"], 0.9)

    body = build_body(m_body)
    face = build_face(m_white, m_pupil, m_spark, m_brow, m_mouth)

    # 影：まゆの 下の 体と 白目に うすく。下を 向いた 面は 少し 暗く（絵の 上が 明るく 下が 暗い 感じ）
    brows = [o for o in face if "brow" in o.name]
    whites = [o for o in face if "white" in o.name]
    P.bake_soft_shadow([body] + whites, [body] + brows, dist=0.08, floor=0.5, dark=(0.70, 0.62, 0.68),
                       ground=0.12, soften=2)

    # Godot の glTF 読みこみは、メッシュの 1 つ目の マテリアルに 頂点カラーを 使わない（pod.py と 同じ）。
    # 影の 要らない 光の 点を 1 つ目に する
    sparks = [o for o in face if "spark" in o.name]
    parts = sparks + [body] + [o for o in face if o not in sparks]
    print(f"  triangles: body {P.tri_count([body])}, face {P.tri_count(face)}  total {P.tri_count(parts)}")
    return C.join(parts, "akudama")
