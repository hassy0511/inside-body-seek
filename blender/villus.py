"""じゅうもう（villus）。しょうちょうの とどけ先（えいようを とどける 大きな みどりの 房）。

納品された 3D 用の絵（art/concepts/W2_friends/ の villus_3d_front・back・side_right と villus_3d_top_r2、villus_faces）から
測った 寸法で 作る。寸法・色・絵との ちがいは docs/art_orders/W2_02_villus_3D化の結果.md。

・前は +Y、上は +Z、単位は m。本人の 右は +X（正面の 絵では 左）。原点は 土台の 底の まん中（取り込みの 決め）。
・高さ 3.5 m（spec と 正面の 絵の 比。取り込みの 5 章 3）。縮尺は 正面の 絵の 外形の 高さ 1126 px ＝ 3.5 m（3.108 mm/px）。
・土台：角の 丸い ざぶとん（超だ円の 回転体。真上から 円。取り込みの 8.7 の 5）。
・房 9 本（真上の 絵 top_r2 の ならび）：まん中 1（いちばん 高い。顔つき）、うしろ 2（こい 緑）、左右の 外 2、前 2、前の 外 2（低い。明るい 黄緑）。
  房は 先の 丸い 太い 棒（回転体）。根もとは 土台の 中。外がわの 房は 外へ ひらく（正面の 絵の 先の 位置へ かたむける）。
  高さと 先の 左右の 位置は 正面の 絵、前後の 位置と 太さは 真上の 絵と 正面の 絵の あいだ（docs の 2 章）。
・顔（白目・黒目・光・まゆ・ほお・口）は まん中の 房の 前の 面に はった うすい ふくらみ。表情シートの「通常」（線の 笑顔）。
・色は 部品ごとに 1 色（正面の 絵から 測った 値と 取り込みの 決め）。房の あいだ・根もとの くぼみの 暗さは 頂点カラー（Col）に 焼く。
  作りの 道具は blender/pod.py と 共通。

実行: python -m blender.characters villus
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


# ------------------------------------------------------------------ 寸法（m。z ＝ 土台の 底から）
# 土台：回転体。半径 r(t) ＝ R·|cos t|^(2/n)、高さ z ＝ ZC + HZ·sign(sin t)·|sin t|^(2/n)
BASE = dict(R=1.16, ZC=0.30, HZ=0.30, n=3.0)

# 房：(名前, 根もと (x, y), 先の 丸の 中心 (x, y), てっぺんの 高さ, 半径 (横, 奥), 色の キー)
# 根もとは 土台の 中（z ROOT_Z）。てっぺんは 正面の 絵（床 ＝ 1592 px から）、先の 左右は 正面の 絵、前後は 真上の 絵。
ROOT_Z = 0.40
FINGERS = [
    ("centre",      (0.00, 0.20),  (0.00, 0.20),  3.50, (0.457, 0.50), "main"),
    ("back_R",      (0.28, -0.50), (0.56, -0.60), 2.95, (0.36, 0.38), "back"),
    ("back_L",      (-0.28, -0.50), (-0.56, -0.60), 2.95, (0.36, 0.38), "back"),
    ("outer_R",     (0.62, -0.02), (1.03, -0.02), 2.37, (0.40, 0.42), "main"),
    ("outer_L",     (-0.62, -0.02), (-1.03, -0.02), 2.37, (0.40, 0.42), "main"),
    ("front_R",     (0.34, 0.55),  (0.45, 0.62),  2.05, (0.37, 0.36), "main"),
    ("front_L",     (-0.34, 0.55), (-0.46, 0.62), 2.10, (0.37, 0.36), "main"),
    ("front_out_R", (0.74, 0.46),  (1.03, 0.50),  1.45, (0.33, 0.33), "light"),
    ("front_out_L", (-0.74, 0.46), (-1.03, 0.50), 1.45, (0.33, 0.33), "light"),
]
CLUB = 0.12       # 房は 根もとが 少し 細い（根もと 0.88 倍 → 先の 丸の 手前で 1.0 倍）

# 顔（正面の 絵で 測った。u ＝ 本人の 右 ＋（絵の 左）、z ＝ 底から の 高さ）。まん中の 房の 面に はる
EYE_U = 0.187
EYE_Z = 2.77
EYE_AB = (0.098, 0.128)     # 白目の 半径（横、たて）。黒目より 外がわへ ずれて、外がわに だけ 白い ふちが 見える
PUPIL_IN = 0.022            # 黒目は 白目の まん中から 内がわ（はなの ほう）へ
PUPIL_AB = (0.076, 0.107)
SPARK = (-0.030, 0.045)     # 光の 点は 黒目の まん中から 絵の 右上（両目とも 同じ 向き。絵の とおり）
SPARK_R = 0.022
BROW_U = 0.199              # まゆ：山なりの 線。まん中の 左右、てっぺんの 高さ、はしの 高さ、半幅、太さの 半分
BROW_TOP = 3.045
BROW_END = 2.995
BROW_HALF = 0.070
BROW_W = 0.016
CHEEK_U = 0.30
CHEEK_Z = 2.564
CHEEK_AB = (0.087, 0.090)
MOUTH_HALF = 0.125          # 口（線の 笑顔。表情シートの「通常」）の はしまで（線の まん中）
MOUTH_END_Z = 2.570
MOUTH_LOW_Z = 2.512
MOUTH_W = 0.016

H_WHITE = 0.012
H_PUPIL = 0.008
H_SPARK = 0.004
H_BROW = 0.010
H_CHEEK = 0.006
H_MOUTH = 0.008
SINK = 0.006

# ------------------------------------------------------------------ 色（sRGB）
# 正面の 絵の 平らな 所の 中央値と 取り込みの 決め（8.7 の 5）：中央・左右・前の 房 #A2CD64、うしろの 房 #86B44A、
# 土台と 前の 外の 低い 房 #C7DE6C。顔：黒目 #3A2715（絵の こげ茶）、まゆ #4E381F、ほお #F6B180、
# 線の 笑顔 #834326（表情シートの「通常」）。白目 #F9F3E2。
COL = {
    "main": "#A2CD64",
    "back": "#86B44A",
    "light": "#C7DE6C",
    "white": "#F9F3E2",
    "pupil": "#3A2715",
    "brow": "#4E381F",
    "cheek": "#F6B180",
    "mouth": "#834326",
}
ROUGH = {"main": 0.85, "back": 0.85, "light": 0.85, "white": 0.9, "spark": 0.5, "pupil": 0.45,
         "brow": 0.9, "cheek": 0.95, "mouth": 0.9}


# ------------------------------------------------------------------ 土台
def build_base(m_light, nu=56, nt=26):
    B = BASE
    t = np.linspace(-np.pi / 2, np.pi / 2, nt + 1)[1:-1]
    e = 2.0 / B["n"]
    r = B["R"] * np.abs(np.cos(t)) ** e
    z = B["ZC"] + B["HZ"] * np.sign(np.sin(t)) * np.abs(np.sin(t)) ** e
    prof = [(0.0, 0.0)] + list(zip(r, z)) + [(0.0, B["ZC"] + B["HZ"])]
    return P.lathe("villus_base", m_light, prof, (0.0, 0.0, 0.0), (0.0, 0.0, 1.0), nu=nu,
                   inside=np.array([0.0, 0.0, B["ZC"]]))


# ------------------------------------------------------------------ 房
def finger_axis(root, tip, top, rad):
    """根もと（土台の 中）と 先の 丸の 中心。てっぺん（丸の いちばん 上）が top に なる ように 丸の 中心の 高さを 決める。"""
    r0 = np.array([root[0], root[1], ROOT_Z])
    # 丸の 中心 c と 軸の 向き d：c ＝ (tip, top − r·d_z)。d_z は c に よるので 2 回 くりかえす
    cz = top - rad
    for _ in range(4):
        c = np.array([tip[0], tip[1], cz])
        d = (c - r0) / np.linalg.norm(c - r0)
        cz = top - rad * d[2]
    c = np.array([tip[0], tip[1], cz])
    return r0, c


def build_finger(name, root, tip, top, radii, material, nu=32, n_body=12, n_cap=9):
    rx, ry = radii
    r0, c = finger_axis(root, tip, top, rx)
    axis = c - r0
    L = float(np.linalg.norm(axis))
    prof = [(0.0, -0.05)]
    for s in np.linspace(0.0, 1.0, n_body):
        prof.append((rx * (1.0 - CLUB * (1.0 - s) ** 1.5), L * s))
    for a in np.linspace(0.0, 90.0, n_cap + 1)[1:-1]:
        prof.append((rx * math.cos(math.radians(a)), L + rx * math.sin(math.radians(a))))
    prof.append((0.0, L + rx))
    # 断面の だ円：ローカル X ＝ 世界の X に 近い 向き（横の 半径 rx）、ローカル Y ＝ 奥（ry）
    return P.lathe(f"villus_{name}", material, prof, r0, axis, nu=nu, ell=(1.0, ry / rx), hint=(1.0, 0.0, 0.0),
                   inside=r0 + axis * 0.5)


# ------------------------------------------------------------------ 顔：まん中の 房の 前の 面に はる ふくらみ
def _centre():
    f = FINGERS[0]
    rx, ry = f[4]
    cy = f[2][1]
    zcap = f[3] - rx
    return rx, ry, cy, zcap


def wrap(u, v, lift):
    """正面の 絵の 座標（u ＝ X、v ＝ 高さ）を まん中の 房の 前の 面へ まっすぐ 投影し、法線の 向きに lift 浮かせる。
    房は だ円の 柱（半径 rx・ry）で、zcap より 上は だ円体の 丸い 先。"""
    rx, ry, cy, zcap = _centre()
    u = np.asarray(u, dtype=float)
    v = np.asarray(v, dtype=float)
    dz = np.clip(v - zcap, 0.0, None) / rx
    q = np.clip(1.0 - (u / rx) ** 2 - dz ** 2, 1e-6, None)
    y = cy + ry * np.sqrt(q)
    n = np.stack([u / rx ** 2, (y - cy) / ry ** 2, np.clip(v - zcap, 0.0, None) / rx ** 2], axis=-1)
    n = n / np.linalg.norm(n, axis=-1, keepdims=True)
    p = np.stack([u, y, v], axis=-1)
    return p + n * np.asarray(lift, dtype=float)[..., None]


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
    ref = wrap(np.array(0.0), np.array(EYE_Z), np.array(-0.3))   # 房の 中の 点（面の 向きを そろえる）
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


def arc_path(cu, end_z, mid_z, half, n=13):
    """はしが end_z、まん中が mid_z の 円弧（mid_z ＞ end_z で 山なり、＜ で 笑顔）。"""
    sag = abs(end_z - mid_z)
    rad = (half ** 2 + sag ** 2) / (2.0 * sag)
    a = math.asin(half / rad)
    ang = np.linspace(-a, a, n)
    sgn = 1.0 if mid_z > end_z else -1.0
    return np.stack([cu + rad * np.sin(ang), mid_z - sgn * rad * (1.0 - np.cos(ang))], axis=-1)


def build_face(m):
    out = []
    eyes = []
    for sx in (-1.0, 1.0):   # sx ＝ 3D の X の 向き（+1 ＝ 本人の 右 ＝ 絵の 左）
        c = np.array([sx * EYE_U, EYE_Z])
        pc = c + np.array([-sx * PUPIL_IN, 0.0])
        eyes.append((sx, c, pc))

    def whites(u, v):
        return sum(ellipse_height(u, v, c, EYE_AB, H_WHITE) for _, c, _ in eyes)

    def pupils(u, v):
        return sum(ellipse_height(u, v, pc, PUPIL_AB, H_PUPIL) for _, _, pc in eyes)

    for sx, c, pc in eyes:
        tag = "R" if sx > 0 else "L"
        out.append(decal_ellipse(f"villus_white{tag}", m["white"], c, EYE_AB, H_WHITE))
        out.append(decal_ellipse(f"villus_pupil{tag}", m["pupil"], pc, PUPIL_AB, H_PUPIL, under=whites, nu=28))
        # 絵の 右上 ＝ 3D の −X がわの 上
        sc = pc + np.array([SPARK[0], SPARK[1]])
        out.append(decal_ellipse(f"villus_spark{tag}", m["spark"], sc, (SPARK_R, SPARK_R), H_SPARK,
                                 under=lambda u, v: whites(u, v) + pupils(u, v), nu=16))
        out.append(decal_stroke(f"villus_brow{tag}", m["brow"], arc_path(sx * BROW_U, BROW_END, BROW_TOP, BROW_HALF),
                                BROW_W, H_BROW))
        out.append(decal_ellipse(f"villus_cheek{tag}", m["cheek"], (sx * CHEEK_U, CHEEK_Z), CHEEK_AB, H_CHEEK, nu=28))
    out.append(decal_stroke("villus_mouth", m["mouth"], arc_path(0.0, MOUTH_END_Z, MOUTH_LOW_Z, MOUTH_HALF),
                            MOUTH_W, H_MOUTH))
    return out


# ------------------------------------------------------------------ 組み立て
def build_villus():
    m = {k: P.mat("Villus" + k.capitalize(), COL[k], ROUGH[k]) for k in COL}
    m["spark"] = P.mat("VillusSpark", COL["white"], ROUGH["spark"])

    base = build_base(m["light"])
    fingers = [build_finger(n, root, tip, top, rad, m[ck]) for n, root, tip, top, rad, ck in FINGERS]
    face = build_face(m)

    # 房の あいだ・根もとの くぼみを 暗く（頂点カラー）。顔は 暗く しない
    solid = [base] + fingers
    P.bake_soft_shadow(solid, solid, dist=0.45, floor=0.45, dark=(0.55, 0.62, 0.42), ground=0.12, rays=32, soften=3)

    # Godot の glTF 読みこみは、メッシュの 1 つ目の マテリアルに 頂点カラーを 使わない（pod.py と 同じ）。
    # 影の 要らない 光の 点を 1 つ目に する
    sparks = [o for o in face if "spark" in o.name]
    parts = sparks + solid + [o for o in face if o not in sparks]
    print(f"  triangles: base {P.tri_count([base])}, fingers {P.tri_count(fingers)}, face {P.tri_count(face)}"
          f"  total {P.tri_count(parts)}")
    return C.join(parts, "villus")
