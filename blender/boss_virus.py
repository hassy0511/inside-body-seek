"""かぜウイルスだいおう（boss_virus）。はい（肺）の ボス。ときどき おなかの ふたが ひらいて、その ときだけ おくすりが きく。

納品された 3D 用の絵（art/concepts/W2_enemies/ の boss_virus_3d_front・back・side_right、boss_virus_core.png（ふたの 閉・開）、
boss_virus_3d_parts_r2.png（部品の 分けかた）、boss_virus_faces.png）から 測った 寸法で 作る。
寸法・色・絵との ちがいは docs/art_orders/W2_01_boss_virus_3D化の結果.md。

・前は +Y、上は +Z、単位は m。本人の 右は +X（正面の 絵では 左）。原点は 体の 球の 中心。
・縮尺：正面の 絵の 高さ 1097 px ＝ 3.5 m（313.4 px/m。spec の 王冠と トゲこみ 高さ）。ゲームの 大きさは boss.gd が 決める。
・体：球（半径 1.28）。体・トゲ・顔の 作りかたは かぜウイルス（blender/virus.py）と 同じ（同じ なかまの 王さま）。
・トゲ 6 本：顔の 面に そった 輪（よこ・ななめ上 45°・ななめ下 50°）。ウイルスより 太く、かさが あつい。
・王冠：体の 上に のる あつい 帯（下 半径 0.60 → 上 0.75 に ひらく。あつさ 谷 0.16・山の 先 0.27、上の ふちは 半円）。山は 6 つ
  （前と うしろが 高い）。内がわは 谷より 下の ふたで とじる。つやなし・光らない（光る 黄色は ゴールだけ）。
・わく：おなかの 前（体の 中心より 0.50 下）の 輪（外 半径 0.62、穴 0.42）。下へ 18° かたむく（体の 面に そう）。
  ボッチ 3 つ（12 時・3 時・9 時）と、6 時に ちょうつがいの 軸を つつむ ボッチ（ふたの つつは その 中で まわる）。
・ふた Lid（本体の 子。原点 ＝ ちょうつがいの 軸）：浅い 皿。とじると わくの 穴を ふさぎ、外は ふくらんだ 面。
  ゲームは Lid を ローカルの X まわりに まわして ひらく（−110° で 手前下へ たれ、皿の 内がわが 前を 向く）。
・コア Core（本体の 子。原点 ＝ コアの 中心）：だいだい色の 平たい 球（光る）。とじた ふたの 中に おさまる。
・顔：2 つ（どちらも 本体の 子）。
    FaceRest  ふだんの いたずら顔（3D 用の 正面の 絵：つり上がった まゆ・にっこり口）。ふたが とじて いる あいだ。
    FaceHurt  表情シートの「びっくり」（丸い 目・上がった まゆ・ひらいた 口と 舌）。ふたが ひらいて いる あいだ・やられた とき。
  見せる・かくすは Friend.show_face()（hurt）と ModelLib.rest_face()（GLB を 見せる だけの 道具は FaceRest）。

実行: python -m blender.characters boss_virus
"""
from __future__ import annotations

import math

import numpy as np

try:
    from . import common as C
    from . import pod as P
    from . import virus as V
except ImportError:  # blender -b -P で直接実行したとき
    import os
    import sys
    sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    from blender import common as C
    from blender import pod as P
    from blender import virus as V


# ------------------------------------------------------------------ 寸法（m。原点 ＝ 体の 球の 中心）
R_BODY = 1.28           # 正面・背面の 絵で 直径 800 px

# トゲ：(角度, 先までの 長さ)。正面の 絵の 角度（よこ 0°・180°、ななめ上 45°・135°、ななめ下 230°・310°）
SPIKES = [(0.0, 1.70), (45.0, 1.78), (135.0, 1.78), (180.0, 1.70), (230.0, 1.70), (310.0, 1.70)]
STEM_R = 0.19           # 軸の 半径（絵の 軸の 幅 114〜125 px）
CAP_R = 0.34            # かさの 半径（幅 214〜219 px）
CAP_H = 0.20            # かさの 厚さの 半分（130 px）

# 王冠
CROWN_Z0 = 1.04         # 帯の 下（体の 中に もぐる）
CROWN_R0 = 0.60         # 帯の 下の 半径（正面の 絵の 下の はば ±0.60）
CROWN_FLARE = 0.12      # 1 m 上がる ごとに ひろがる 半径
CROWN_VALLEY = 1.70     # 山の あいだの 谷の 高さ（絵 1.70）
CROWN_PEAKS = [(0.0, 2.11), (60.0, 1.86), (120.0, 1.86), (180.0, 2.11), (240.0, 1.86), (300.0, 1.86)]   # (前から まわる 角, 山の 高さ)
CROWN_T = 0.16          # 帯の 厚さ（谷。ねんどの 板。前は どこも 0.09 で、真横から 前と うしろの 山が 細い 針に 見えた）
CROWN_T_TIP = 0.27      # 山の 先の 厚さ（真横・真上から 見た 山の 先の はば）
CROWN_CAP_Z = 1.56      # 内がわの ふたの 高さ（谷 1.70 より 下。真上・ななめから 中空の つつに 見えない）
CROWN_CAP_DOME = 0.05   # ふたの まん中の もり上がり

# わく（前の 面）
FRAME_Z = -0.50                        # 中心の 高さ（絵：穴の 中心 −0.47、わくの 外形の 中心 −0.57）
FRAME_TILT = 18.0                      # 下へ かたむく 角（度。真横の 絵の わくの よこ はば 0.65 m から）
FRAME_IN = 0.42                        # 穴の 半径（絵 0.42）
FRAME_OUT = 0.62                       # 外の 半径（絵：ボッチの 外まで 0.65）
FRAME_FRONT = 0.10                     # 前の 面（体の 面からの 高さ）
FRAME_BACK = -0.26                     # うしろ（体の 中）
STUD_AT = 0.56                         # ボッチの 中心の 半径（絵 0.54）
STUD_R = 0.105                         # ボッチの 半径（絵 0.12）
HINGE_AT = 0.60                        # ちょうつがいの 軸（わくの 中心から 下へ）
HINGE_H = 0.13                         # その 前への 高さ
HINGE_R = 0.065                        # ふたの つつ（軸。|x| < HINGE_HALF）。6 時の ボッチの 中に かくれる
HINGE_HALF = 0.05
HINGE_STUD = (0.125, 0.11, 0.095)      # 6 時の ボッチ（軸を つつむ。よこ・わくの 面の 上・前）
LID_R = 0.50
CORE_AB = (0.44, 0.22)                 # コア：平たい 球（わくの 面の 中の 半径, 前後の 半径）
CORE_H = -0.05                         # コアの 中心（わくの 面からの 高さ）

# 顔（正面の 絵の 座標）。ふだんの 顔（FaceRest）
FACE_REST = {
    "white_c": (0.388, 0.621), "white_ab": (0.228, 0.244),
    "pupil_c": (0.300, 0.624), "pupil_ab": (0.140, 0.152),
    "spark_d": (-0.067, 0.056), "spark_r": 0.038,
    "brow_in": (0.153, 0.759), "brow_out": (0.504, 0.951), "brow_w": 0.046,
    "mouth_half": 0.185, "mouth_end": 0.408, "mouth_low": 0.345, "mouth_w": 0.021,
    "h_white": 0.028, "h_pupil": 0.012, "h_spark": 0.008, "h_brow": 0.034, "h_mouth": 0.012, "sink": 0.012,
}
# びっくり 顔（FaceHurt。表情シートの 左下：白目は 少し 大きく、黒目は 小さく、まゆは 高い 山、口は たての だ円と 舌）
FACE_HURT = dict(FACE_REST)
FACE_HURT.update({
    "white_c": (0.392, 0.640), "white_ab": (0.250, 0.266),
    "pupil_c": (0.335, 0.640), "pupil_ab": (0.118, 0.130),
    "spark_d": (-0.050, 0.048), "spark_r": 0.034,
    "brow_w": 0.034,
})
HURT_BROW = [(0.62, 1.03), (0.53, 1.12), (0.42, 1.165), (0.32, 1.14), (0.25, 1.09)]   # 外 → 内
HURT_MOUTH_C = (0.0, 0.335)
HURT_MOUTH_AB = (0.105, 0.130)
TONGUE_C = (0.0, 0.262)
TONGUE_AB = (0.068, 0.055)

# ------------------------------------------------------------------ 色（sRGB）
# 体：virus.py と 同じ 緑（絵の だいおうの 平らな 所 #91B15A〜#97B360）。王冠は spec の #F2C744（絵 #FCD124 より 少し おちついた 黄。
# つやなし）。わくと ふたは spec の #E8DFCC（絵 #E4DBC7）。コアは spec の #F39B43 より 赤みに 寄せた だいだい（黄色に 見えない ように）。
COL = dict(V.COL)
COL.update({
    "crown": "#F2C744",
    "frame": "#E8DFCC",
    "core": "#E8641E",
    "mouth_open": "#4A2A22",
    "tongue": "#EE8E8C",
})
ROUGH = dict(V.ROUGH)
ROUGH.update({"crown": 0.85, "frame": 0.8, "core": 0.6, "mouth_open": 0.9, "tongue": 0.8})
EMIT = {"core": 0.3}
FACE_NU = (32, 24, 12)   # 白目・黒目・光の まわりの 点の 数（三角形を 20,000 より 少なく）


def _unit(v):
    v = np.asarray(v, dtype=float)
    return v / np.linalg.norm(v)


# わくの 向き：n ＝ 前（下へ FRAME_TILT）、up ＝ わくの 面の 上、ex ＝ 本人の 右
_T = math.radians(FRAME_TILT)
N = np.array([0.0, math.cos(_T), -math.sin(_T)])
UP = np.array([0.0, math.sin(_T), math.cos(_T)])
EX = np.array([1.0, 0.0, 0.0])
BASE = np.array([0.0, math.sqrt(R_BODY ** 2 - FRAME_Z ** 2), FRAME_Z])   # わくの 中心（体の 面の 上）
HINGE = BASE + N * HINGE_H - UP * HINGE_AT                               # ふたの まわる 軸の 上の 点（Lid の 原点）


def fpt(r, ang, h):
    """わくの 座標（半径, 角（度。0 ＝ 本人の 右、90 ＝ 上）, 前への 高さ）→ モデルの 座標。"""
    a = math.radians(ang)
    return BASE + N * h + EX * (r * math.cos(a)) + UP * (r * math.sin(a))


def ring_of(r, h, nu, offset=None):
    u = np.linspace(0.0, 2.0 * np.pi, nu, endpoint=False)
    pts = BASE + N * h + np.outer(np.cos(u), EX) * r + np.outer(np.sin(u), UP) * r
    return pts - (offset if offset is not None else 0.0)


def round_corner(c, rad, a0, a1, n=4):
    """(r, h) の 面での 丸い 角（中心 c、半径 rad、角 a0 → a1（度））。"""
    return [(c[0] + rad * math.cos(math.radians(a)), c[1] + rad * math.sin(math.radians(a))) for a in np.linspace(a0, a1, n)]


# ------------------------------------------------------------------ わく
def build_frame(m_frame, nu=40):
    k = 0.045
    prof = [(FRAME_IN, FRAME_BACK)]
    prof += round_corner((FRAME_IN + k, FRAME_FRONT - k), k, 180.0, 90.0, 5)
    prof += round_corner((FRAME_OUT - k, FRAME_FRONT - k), k, 90.0, 0.0, 5)
    prof += [(FRAME_OUT, FRAME_BACK)]
    rings = np.array([ring_of(r, h, nu) for r, h in prof])
    verts, faces = P.skin(rings, loop=True)
    ring = P.mesh_obj("boss_frame", verts, faces, m_frame, inside=BASE)
    studs = [P.blob(f"boss_stud{i}", m_frame, fpt(STUD_AT, ang, FRAME_FRONT - 0.01), (STUD_R, STUD_R, STUD_R), nu=16, nv=10)
             for i, ang in enumerate((90.0, 0.0, 180.0))]
    # 6 時：ちょうつがいの 軸を つつむ ボッチ（正面の とじた 絵の 6 時の ボッチ）。前は 軸の よこに つつが 2 つ 出て いて、
    # 前から 小さい 歯の ように 見えた。ふたの つつ（軸）は この 中で まわる
    hinge = P.blob("boss_hinge_stud", m_frame, HINGE, HINGE_STUD, nu=16, nv=10, m=np.stack([EX, UP, N], axis=1))
    return [ring] + studs + [hinge]


def _knuckle(name, material, c, half_w, offset=None):
    """ちょうつがいの つつ（X の 向きの 丸い はしの 円柱）。"""
    k = 0.02
    prof = [(0.0, -half_w), (HINGE_R - k, -half_w)] + round_corner((HINGE_R - k, -half_w + k), k, -90.0, 0.0, 3)[1:]
    prof += round_corner((HINGE_R - k, half_w - k), k, 0.0, 90.0, 3) + [(0.0, half_w)]
    o = c - (offset if offset is not None else 0.0)
    return P.lathe(name, material, prof, o, EX, nu=16, hint=(0.0, 0.0, 1.0), inside=o)


# ------------------------------------------------------------------ ふた（Lid。原点 ＝ ちょうつがいの 軸）
def build_lid(m_frame, nu=40):
    # 浅い 皿：外（とじた とき 前）は ふくらみ、内がわは くぼみ（ひらくと 前を 向く）
    prof = [(0.0, 0.245), (0.20, 0.242), (0.34, 0.232), (0.43, 0.215), (0.475, 0.198), (LID_R, 0.175),
            (LID_R, 0.135), (0.493, 0.115), (0.475, 0.106), (0.452, 0.110), (0.432, 0.125), (0.38, 0.160),
            (0.26, 0.180), (0.12, 0.188), (0.0, 0.190)]
    rings = []
    start = end = None
    for i, (r, h) in enumerate(prof):
        if r <= 1e-9:
            p = BASE + N * h - HINGE
            if i == 0:
                start = p
            else:
                end = p
            continue
        rings.append(ring_of(r, h, nu, HINGE))
    verts, faces = P.skin(np.array(rings), start, end)
    dish = P.mesh_obj("boss_lid_dish", verts, faces, m_frame, inside=BASE + N * 0.17 - HINGE)
    # ちょうつがいの まん中の つつと、皿の ふちへの つなぎ
    knuckle = _knuckle("boss_lid_knuckle", m_frame, HINGE, HINGE_HALF, offset=HINGE)
    tab_c = BASE + N * 0.155 - UP * (LID_R + 0.035) - HINGE
    tab = P.blob("boss_lid_tab", m_frame, tab_c, (0.07, 0.06, 0.045), nu=16, nv=10, m=np.stack([EX, UP, N], axis=1))
    # 皿の そこの 小さい でっぱり（ひらいた 絵の 下の はし）
    foot = P.blob("boss_lid_foot", m_frame, BASE + N * 0.24 - HINGE, (0.06, 0.06, 0.03), nu=16, nv=8,
                  m=np.stack([EX, UP, N], axis=1))
    parts = [dish, knuckle, tab, foot]
    return parts


# ------------------------------------------------------------------ コア（Core。原点 ＝ コアの 中心）
def build_core(m_core):
    c = BASE + N * CORE_H
    ob = P.blob("boss_core", m_core, np.zeros(3), (CORE_AB[0], CORE_AB[0], CORE_AB[1]), nu=32, nv=16,
                m=np.stack([EX, UP, N], axis=1))
    return ob, c


# ------------------------------------------------------------------ 王冠
def crown_top(phi_deg, with_peak=False):
    """前から 本人の 右へ まわる 角 φ での 帯の 上の 高さ（山は 先が まるく、谷は とがる）。
    with_peak なら 山の どこか（0 ＝ 谷 … 1 ＝ 山の 先）も かえす。"""
    phi = np.asarray(phi_deg, dtype=float)
    z = np.full_like(phi, CROWN_VALLEY)
    fm = np.zeros_like(phi)
    for a, peak in CROWN_PEAKS:
        d = np.abs((phi - a + 180.0) % 360.0 - 180.0) / 30.0
        f = np.clip(1.0 - d ** 1.8, 0.0, 1.0)
        z = np.maximum(z, CROWN_VALLEY + (peak - CROWN_VALLEY) * f)
        fm = np.maximum(fm, f)
    return (z, fm) if with_peak else z


def build_crown(m_crown, nu=84, n_top=7):
    """ねんどの 王冠：あつい 帯（CROWN_T）。上の ふちは 半円で まるい（山の 先も まるい）。
    外の 面は 前の まま（正面・背面の 外形を 変えない）、あつみは 内がわへ。内がわは 谷より 少し 下の ふた（王冠の 色）で とじる
    （真上と ななめから 中空の つつに 見えない）。"""
    phi = np.linspace(0.0, 360.0, nu, endpoint=False)
    ztop, fpk = crown_top(phi, with_peak=True)
    s = np.sin(np.radians(phi))
    c = np.cos(np.radians(phi))
    thick = CROWN_T + (CROWN_T_TIP - CROWN_T) * fpk ** 2    # 山の 先ほど あつい（真横から 見た 先が 細く ならない）
    k = thick * 0.5
    rows = []

    def r_out(z):
        return CROWN_R0 + CROWN_FLARE * (z - CROWN_Z0)

    # 外の 面（下 → 上）、上の 半円（外 → 内）、内の 面（上 → 下）。ループで とじる（下の 面は 体の 中）
    for t in np.linspace(0.0, 1.0, 4)[:-1]:
        z = CROWN_Z0 + (ztop - k - CROWN_Z0) * t
        rows.append(np.stack([s * r_out(z), c * r_out(z), z], axis=-1))
    rc = r_out(ztop - k) - k                       # 半円の 中心の 半径（山ごとに ちがう）
    for a in np.linspace(0.0, 180.0, n_top):
        z = ztop - k + k * math.sin(math.radians(a))
        r = rc + k * math.cos(math.radians(a))
        rows.append(np.stack([s * r, c * r, z], axis=-1))
    for t in np.linspace(1.0, 0.0, 4)[1:]:
        z = CROWN_Z0 + (ztop - k - CROWN_Z0) * t
        r = r_out(z) - thick
        rows.append(np.stack([s * r, c * r, z], axis=-1))
    verts, faces = P.skin(np.array(rows), loop=True)
    mid = np.array([0.0, CROWN_R0 + 0.12 - CROWN_T * 0.5, 1.4])
    band = P.mesh_obj("boss_crown", verts, faces, m_crown, inside=mid)
    # 内がわの ふた：まん中が すこし もり上がった 円ばん。ふちは 内の 面に 0.02 m もぐる
    zc = CROWN_CAP_Z
    u = np.linspace(0.0, 2.0 * np.pi, 42, endpoint=False)
    _, fu = crown_top(np.degrees(u), with_peak=True)
    rim = r_out(zc) - (CROWN_T + (CROWN_T_TIP - CROWN_T) * fu ** 2) + 0.02
    cap_rings = [np.stack([np.sin(u) * rim * f, np.cos(u) * rim * f, np.full_like(u, zc + CROWN_CAP_DOME * (1.0 - f * f))], axis=-1)
                 for f in (1.0, 0.55)]
    cverts, cfaces = P.skin(np.array(cap_rings), None, np.array([0.0, 0.0, zc + CROWN_CAP_DOME]))
    cap = P.mesh_obj("boss_crown_cap", cverts, cfaces, m_crown, inside=np.array([0.0, 0.0, zc - 0.3]))
    return C.join([band, cap], "boss_crown")


# ------------------------------------------------------------------ 顔
def build_hurt_face(face, m):
    f = FACE_HURT

    def brow(sx):
        p = np.array(HURT_BROW)
        p = np.stack([sx * p[:, 0], p[:, 1]], axis=-1)
        # なめらかに：点の あいだを 3 つずつ うめる
        t = np.linspace(0.0, len(p) - 1.0, 13)
        return np.stack([np.interp(t, np.arange(len(p)), p[:, 0]), np.interp(t, np.arange(len(p)), p[:, 1])], axis=-1)

    out = V.build_eyes(face, "boss_hurt", m, f, brow_path=brow, nu=FACE_NU)

    def mouth_h(u, v):
        return V.ellipse_height(u, v, HURT_MOUTH_C, HURT_MOUTH_AB, 0.012)

    out.append(face.ellipse("boss_hurt_mouth", m["mouth_open"], HURT_MOUTH_C, HURT_MOUTH_AB, 0.012, nu=36))
    out.append(face.ellipse("boss_hurt_tongue", m["tongue"], TONGUE_C, TONGUE_AB, 0.006, under=mouth_h, nu=28))
    return out


# ------------------------------------------------------------------ 組み立て
def _child(parts, name, parent, location=None):
    ob = C.join(parts, name)
    if location is not None:
        ob.location = tuple(float(x) for x in location)
    ob.parent = parent
    ob.matrix_parent_inverse = parent.matrix_world.inverted()
    return ob


def build_boss_virus():
    m = V.materials("Boss", COL, ROUGH, EMIT)
    body = V.build_sphere("boss_body", m["body"], R_BODY, nu=48, nv=32)
    spikes = V.build_spikes("boss", m["body"], R_BODY, SPIKES, STEM_R, CAP_R, CAP_H, nu=22, n_cap=12)
    crown = build_crown(m["crown"])
    frame = build_frame(m["frame"])
    lid = build_lid(m["frame"])
    core, core_at = build_core(m["core"])
    face = V.Face(R_BODY, FACE_REST["sink"])
    rest = V.build_face(face, "boss_rest", m, FACE_REST, nu=FACE_NU)
    hurt = build_hurt_face(face, m)

    # トゲの ねもと・王冠と わくの まわりの うすい かげ、下を 向いた 面の 少しの 暗さ（顔・ふた・コアには 焼かない）
    solid = [body] + spikes + [crown] + frame
    P.bake_soft_shadow(solid, solid, dist=0.30, floor=0.5, dark=(0.66, 0.70, 0.60), ground=0.12, rays=32, soften=2)

    # glTF の 1 つ目の マテリアルに 頂点カラーが 使われない 件（pod.py）：かげの 要らない 王冠を 1 つ目に
    parts = [crown, body] + spikes + frame
    print(f"  triangles: body {P.tri_count([body])}, spikes {P.tri_count(spikes)}, crown {P.tri_count([crown])}"
          f", frame {P.tri_count(frame)}, lid {P.tri_count(lid)}, core {P.tri_count([core])}"
          f", rest face {P.tri_count(rest)}, hurt face {P.tri_count(hurt)}"
          f"  total {P.tri_count(parts + lid + [core] + rest + hurt)}")
    ob = C.join(parts, "boss_virus")
    _child(rest, "FaceRest", ob)
    _child(hurt, "FaceHurt", ob)
    _child(lid, "Lid", ob, location=HINGE)
    _child([core], "Core", ob, location=core_at)
    return ob
