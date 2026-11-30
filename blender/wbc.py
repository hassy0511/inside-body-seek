"""はっけっきゅう（wbc）。はい（肺）の なかま（さわって おうえんする。おうえんの あとは てきに たいあたりする）。

納品された 3D 用の絵（art/concepts/W2_friends/ の wbc_3d_*・wbc_3d_parts_r2・wbc_faces）から 測った 寸法で 作る。
寸法・色・絵との ちがいは docs/art_orders/W2_02_wbc_3D化の結果.md。

・前は +Y、上は +Z、単位は m。本人の 右は +X（正面の 絵では 左）。原点は 体の 球の 中心（取り込みの 決め 7 章）。
・縮尺：正面の 絵の 体の 球の 幅 964 px ＝ 1.43 m（1.4834 mm/px）。ヘルメットこみの 高さ 1078 px ＝ 1.60 m と 合う。
・体：球（半径 0.715）。
・ヘルメット：体とは 別の 部品の から。外がわは 中心が 体より 0.155 上の 球（半径 0.728。てっぺんは 体より 0.168 上）で、
  体から すくなくとも HELMET_MIN だけ 外に 出る。ふちは 向きごとの 高さ（RIM。正面は 目の 上まで 上がる 弓形、
  よこは 耳あての 下まで 下がる）で、丸い 角（LIP）を まわって 体の 中へ もぐる（うらがわは 体の 中なので 作らない）。
・耳あて ×2：穴の ある 丸い 円盤（左右。ヘルメットの 面に 立つ）。穴の そこは こい 水色（耳あての 影の 色）。
・顔（白目の 輪・黒目・光・口・ほお）は 体の 前の 面に はった うすい ふくらみ。3D 用の 正面の 絵の 顔。
・おうえんの 前と あとで 顔を かえる：
    FaceBefore（本体の 子）  ふだんの 目（白目の 輪・たて長の 黒目・光）と 線の 笑顔。おうえん されたら かくす（friend.gd）。
    MouthHappy（本体の 子）  表情シートの「うれしい」：とじた 目（山の 弧）・まゆ・開いた 口と 舌。おうえん まで かくす。
  ほおは 両方の 顔で 同じ なので 本体に ある。GLB を 見せる だけの 道具（カード・pod_views）では Friend.show_face() で
  ふだんの 顔に する（card.gd）。pod_views は --hide=MouthHappy。
・色は 部品ごとに 1 色（spec と 絵の 平らな 所の 中央値）。ヘルメットの ふちの 下・耳あての ねもとの うすい かげは
  頂点カラー（Col）に 焼く。シェーダー・テクスチャ・半透明は 使わない。作りの 道具は blender/pod.py と 共通。

実行: python -m blender.characters wbc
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


# ------------------------------------------------------------------ 寸法（m。原点 ＝ 体の 球の 中心）
R_BODY = 0.715                # 体の 球（正面 964 px、真横・背面も 0.70〜0.72）

HELMET_C = 0.155              # ヘルメットの 外がわの 球の 中心の 高さ
HELMET_R = 0.728              # その 半径（てっぺん 0.883 ＝ 体より 0.168 上。全高 1.598）
HELMET_MIN = 0.032            # 体から 外へ すくなくとも この 厚さ（よこの ふち）
HELMET_BLEND = 0.03           # 2 つの 面を なめらかに つなぐ はば
LIP = 0.020                   # ふちの 丸い 角の 半径
LIP_IN = R_BODY - 0.03        # ふちの うらが もぐる 深さ（体の 中）
# ふちの 高さ（正面から 本人の 右へ まわる 角度 φ（度）→ ふちの 外がわの 角の 高さ z）。左右 対称。
# 正面・45°・真横は 絵の ふちの 線を 球に もどして 測った。うしろは 背面の 絵（真横の 絵は もっと 低い。記録 5 章）
RIM = [(0.0, 0.335), (15.0, 0.326), (31.0, 0.296), (48.0, 0.232), (62.0, 0.180), (77.0, 0.120),
       (90.0, 0.085), (105.0, 0.100), (125.0, 0.140), (150.0, 0.172), (180.0, 0.185)]

# 耳あて（本人の 右。左は 鏡）。ヘルメットの 外の 面に 立つ 円盤
PAD_AT = np.array([0.0, -0.106, 0.200])   # 中心の 前後・高さ（x は 面から 決める）
PAD_R = 0.148                 # 外の 半径（真横の 絵で 直径 0.27〜0.29）
PAD_HOLE = 0.070              # 穴の 半径
PAD_OUT = 0.082               # ヘルメットの 面から 外へ（正面の 絵で 外はし x 0.808）
PAD_SINK = 0.04               # ヘルメットの 中へ うめる
PAD_DEPTH = 0.040             # 穴の ふかさ
PAD_ROUND = 0.030             # 外の 角の 丸み

# 顔（正面の 絵の 座標。u ＝ 本人の 右 ＋、v ＝ 体の 中心からの 高さ）
PUPIL_U = 0.2115              # 黒目の まん中（たて長の だ円）
PUPIL_V = 0.0505
PUPIL_AB = (0.0965, 0.1305)
RING_U = 0.262                # 白目の 輪（黒目の まわりの うすい ふくらみ。ふちが 細い みぞに 見える）
RING_V = 0.075
RING_AB = (0.138, 0.158)
SPARK_DU = -0.033             # 光の 点：両目とも 黒目の まん中から 画像の 右（本人の 左）・上（鏡に しない）
SPARK_DV = 0.052
SPARK_R = 0.033
MOUTH_HALF = 0.1365           # 線の 笑顔：はしまで（線の まん中）
MOUTH_END_V = -0.1435
MOUTH_LOW_V = -0.2075
MOUTH_W = 0.0175              # 線の 太さの 半分
CHEEK_U = 0.377               # ほお（だ円）
CHEEK_V = -0.1595
CHEEK_AB = (0.097, 0.0715)

# うれしい 顔（表情シートの 右上。黒目の 大きさで 縮尺を 合わせた：1.84 mm/px）
SHUT_U = 0.210                # とじた 目：山の 弧（だ円の 上 半分）の まん中
SHUT_V = -0.028               # 弧の はしの 高さ（線の まん中）
SHUT_AB = (0.128, 0.094)      # 弧の 半径（横・たて。線の まん中）
SHUT_W = 0.020                # 線の 太さの 半分
BROW = [(0.343, 0.162), (0.296, 0.218), (0.247, 0.237), (0.205, 0.236), (0.172, 0.224)]   # まゆ（外 → 内）
BROW_W = 0.0145
HAPPY_W = 0.136               # 開いた 口：上は ほぼ まっすぐ（はしが 少し 上がる）、下は 丸い U
HAPPY_TOP = -0.118
HAPPY_TOP_LIFT = 0.010        # 上の ふちの はしの 上がり
HAPPY_ZC = -0.150             # 下の U の 中心
HAPPY_B = 0.150
HAPPY_P = 2.2
TONGUE_TOP = -0.186           # 舌の 上の ふち（まん中。はしほど 下がる）
TONGUE_DROP = 0.030
TONGUE_INSET = 0.006

H_RING = 0.004
H_PUPIL = 0.008
H_SPARK = 0.004
H_MOUTH = 0.006
H_CHEEK = 0.003
H_SHUT = 0.007
H_HAPPY = 0.011
H_TONGUE = 0.003
SINK = 0.004

# ------------------------------------------------------------------ 色（sRGB）
# 体・ヘルメット・耳あての 影・ほおは spec（絵の 平らな 所の 中央値：体 #F1E9E0、ヘルメット 正面 #C0D4E5・背面 #BED1E6、
# ほお #FCC9B6）。黒目と 口の 線は 絵の こげ茶 #33271D（spec の 紺 #202333 では ない。ぜんだまきんと 同じ）。
# うれしい 口は 表情シートの 平らな 所（口の 中 #D06C5A、舌 #F89A85）。
COL = {
    "body": "#F5F2E9",
    "helmet": "#ACCAE2",
    "pad_hole": "#9CB1C0",
    "ring": "#F8F5EE",
    "pupil": "#33271D",
    "spark": "#FFF9F1",
    "mouth": "#34281E",
    "cheek": "#FCC9B6",
    "mouth_open": "#D06C5A",
    "tongue": "#F89A85",
}
ROUGH = {"body": 0.9, "helmet": 0.85, "pad_hole": 0.9, "ring": 0.9, "pupil": 0.45, "spark": 0.5, "mouth": 0.9,
         "cheek": 0.95, "mouth_open": 0.9, "tongue": 0.8}


def _unit(v):
    v = np.asarray(v, dtype=float)
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


# ------------------------------------------------------------------ 体
def build_body(m_body, nu=56, nv=40):
    rings = P.unit_rings(nu, nv) * R_BODY
    verts, faces = P.skin(rings, np.array([0.0, 0.0, R_BODY]), np.array([0.0, 0.0, -R_BODY]))
    return P.mesh_obj("wbc_body", verts, faces, m_body, inside=np.zeros(3))


# ------------------------------------------------------------------ ヘルメット
def _smax(a, b, k):
    """なめらかな max（k の はばで まるく つなぐ）。"""
    h = np.clip(0.5 + 0.5 * (a - b) / k, 0.0, 1.0)
    return b + (a - b) * h + k * h * (1.0 - h)


def helmet_radius(d):
    """原点から 向き d（…, 3。単位）に 進んで ヘルメットの 外の 面に 当たる 長さ。"""
    d = np.asarray(d, dtype=float)
    c = np.array([0.0, 0.0, HELMET_C])
    dc = d @ c
    t = dc + np.sqrt(np.maximum(dc * dc - c @ c + HELMET_R ** 2, 0.0))
    return _smax(t, np.full_like(t, R_BODY + HELMET_MIN), HELMET_BLEND)


def rim_z(phi_deg):
    """ふちの 高さ（φ は 正面から 本人の 右へ。左右 対称）。"""
    a = np.abs((np.asarray(phi_deg, dtype=float) + 180.0) % 360.0 - 180.0)
    xs = np.array([p for p, _ in RIM])
    zs = np.array([z for _, z in RIM])
    # なめらかに：3 次の エルミート（傾きは となりの 差）
    i = np.clip(np.searchsorted(xs, a) - 1, 0, len(xs) - 2)
    x0, x1 = xs[i], xs[i + 1]
    t = (a - x0) / (x1 - x0)
    m = np.gradient(zs, xs)
    m[0] = m[-1] = 0.0              # 正面と うしろは 山・谷（左右 対称）
    h00 = 2 * t ** 3 - 3 * t ** 2 + 1
    h10 = t ** 3 - 2 * t ** 2 + t
    h01 = -2 * t ** 3 + 3 * t ** 2
    h11 = t ** 3 - t ** 2
    dx = x1 - x0
    return h00 * zs[i] + h10 * dx * m[i] + h01 * zs[i + 1] + h11 * dx * m[i + 1]


def _dir(e, phi):
    """高さの 角 e・まわりの 角 φ（ラジアン。φ 0 ＝ 前 +Y、＋ ＝ 本人の 右 +X）の 単位の 向き。"""
    ce = np.cos(e)
    return np.stack([ce * np.sin(phi), ce * np.cos(phi), np.sin(e) * np.ones_like(phi)], axis=-1)


def rim_elev(phi):
    """まわりの 角ごとに、ふちの 外の 角の 高さの 角 e0（外の 面で z が RIM に なる 所。二分法）。"""
    want = rim_z(np.degrees(phi))
    lo = np.full_like(phi, -0.5)
    hi = np.full_like(phi, 1.2)
    for _ in range(50):
        mid = 0.5 * (lo + hi)
        z = helmet_radius(_dir(mid, phi)) * np.sin(mid)
        up = z > want
        hi = np.where(up, mid, hi)
        lo = np.where(up, lo, mid)
    return 0.5 * (lo + hi)


def build_helmet(m_helmet, nu=76, n_out=22, n_lip=5):
    phi = np.linspace(0.0, 2.0 * np.pi, nu, endpoint=False)
    e0 = rim_elev(phi)
    r0 = helmet_radius(_dir(e0, phi))
    rings = []
    # うら：体の 中から ふちの 下の 面を 通って 角へ
    for k in (0.0, 0.5):
        r = LIP_IN + (r0 - LIP - LIP_IN) * k
        rings.append(_dir(e0, phi) * r[:, None])
    # 丸い 角：中心（半径 r0 − LIP、高さ角 e0 ＋ LIP/r）から LIP の 円弧
    for j in range(n_lip + 1):
        th = (j / n_lip) * (np.pi / 2.0)          # 0 ＝ 下を むく、90° ＝ 外を むく
        rc = r0 - LIP
        ec = e0 + LIP / r0
        r = rc + LIP * np.sin(th)
        e = ec - (LIP / r0) * np.cos(th)
        rings.append(_dir(e, phi) * r[:, None])
    # 外の 面：角の 上から てっぺんへ（てっぺんに 近いほど 輪を まばらに）
    e_start = e0 + LIP / r0
    for i in range(1, n_out + 1):
        s = i / (n_out + 1)
        e = e_start + (np.pi / 2.0 - e_start) * (1.0 - (1.0 - s) ** 1.25)
        d = _dir(e, phi)
        rings.append(d * helmet_radius(d)[:, None])
    top = np.array([0.0, 0.0, HELMET_C + HELMET_R])
    verts, faces = P.skin(np.array(rings), None, top)
    return P.mesh_obj("wbc_helmet", verts, faces, m_helmet, inside=np.array([0.0, 0.0, 0.25]))


# ------------------------------------------------------------------ 耳あて
def pad_frame(side):
    """耳あての 中心（ヘルメットの 面の 上）と 外向きの 軸。side ＝ +1 本人の 右、−1 左。"""
    y, z = PAD_AT[1], PAD_AT[2]
    c = np.array([0.0, 0.0, HELMET_C])
    # 外の 面の 上で、前後 y・高さ z の 点（x を 二分法で）
    lo, hi = 0.3, 1.0
    for _ in range(50):
        x = 0.5 * (lo + hi)
        p = np.array([x, y, z])
        if np.linalg.norm(p) > helmet_radius(_unit(p)):
            hi = x
        else:
            lo = x
    p = np.array([side * 0.5 * (lo + hi), y, z])
    axis = _unit(p - c)
    return p, axis


def build_pads(m_helmet, m_hole):
    out = []
    a = PAD_ROUND
    prof = [(PAD_HOLE, PAD_OUT - PAD_DEPTH), (PAD_HOLE, PAD_OUT - 0.012)]
    prof += [(PAD_HOLE + 0.012 - 0.012 * math.cos(t), PAD_OUT - 0.012 + 0.012 * math.sin(t))
             for t in np.linspace(0.25, 1.0, 4) * (math.pi / 2)]
    prof += [(PAD_R - a + a * math.sin(t), PAD_OUT - a + a * math.cos(t)) for t in np.linspace(0.0, 1.0, 7) * (math.pi / 2)]
    prof += [(PAD_R, -PAD_SINK * 0.4), (PAD_R * 0.98, -PAD_SINK), (0.0, -PAD_SINK)]
    hole = [(0.0, PAD_OUT - PAD_DEPTH + 0.0005), (PAD_HOLE * 0.999, PAD_OUT - PAD_DEPTH + 0.0005)]
    for side, tag in ((1.0, "R"), (-1.0, "L")):
        p, axis = pad_frame(side)
        ring = P.lathe(f"wbc_pad{tag}", m_helmet, prof, p, axis, nu=32, inside=p)
        floor = P.lathe(f"wbc_padhole{tag}", m_hole, hole + [(0.0, PAD_OUT - PAD_DEPTH - 0.004)], p, axis, nu=32,
                        inside=p + axis * (PAD_OUT - PAD_DEPTH - 0.02))
        out += [ring, floor]
    return out


# ------------------------------------------------------------------ 顔：体の 前の 面に はる ふくらみ（zendama.py と 同じ 方法）
def wrap(u, v, lift):
    """正面の 絵の 座標（u ＝ X、v ＝ 高さ）を 球の 前の 面へ まっすぐ 投影し、法線の 向きに lift 浮かせる。"""
    u = np.asarray(u, dtype=float)
    v = np.asarray(v, dtype=float)
    y = np.sqrt(np.clip(R_BODY ** 2 - u * u - v * v, 1e-9, None))
    p = np.stack([u, y, v], axis=-1)
    n = p / R_BODY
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
        lift = base - SINK if i == n_r - 1 else base + h * bump(RINGS[min(i, len(RINGS) - 1)])
        rows.append(wrap(r2[:, 0], r2[:, 1], lift))
    ref = np.zeros(3)   # 体の 中心（面の 向きを そろえる）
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


def decal_stroke(name, material, path, w, h, under=None, n_cap=4):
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


def _arc_path(half, end_v, low_v, n=15):
    """線の 笑顔：はし（±half, end_v）と まん中の いちばん 下（0, low_v）を 通る 円弧。"""
    sag = end_v - low_v
    rad = (half ** 2 + sag ** 2) / (2.0 * sag)
    a = math.asin(half / rad)
    ang = np.linspace(-a, a, n)
    return np.stack([rad * np.sin(ang), low_v + rad * (1.0 - np.cos(ang))], axis=-1)


def build_face_before(m_ring, m_pupil, m_spark, m_mouth):
    """ふだんの 目と 線の 笑顔（FaceBefore）。"""
    out = []
    for sx in (1.0, -1.0):   # sx ＝ 3D の X の 向き（+1 ＝ 本人の 右 ＝ 絵の 左）
        tag = "R" if sx > 0 else "L"
        rc = np.array([sx * RING_U, RING_V])
        pc = np.array([sx * PUPIL_U, PUPIL_V])

        def ring_h(u, v, rc=rc):
            return ellipse_height(u, v, rc, RING_AB, H_RING)

        def pupil_h(u, v, rc=rc, pc=pc):
            return ring_h(u, v) + ellipse_height(u, v, pc, PUPIL_AB, H_PUPIL)

        out.append(decal_ellipse(f"wbc_ring{tag}", m_ring, rc, RING_AB, H_RING, nu=40))
        out.append(decal_ellipse(f"wbc_pupil{tag}", m_pupil, pc, PUPIL_AB, H_PUPIL, under=ring_h, nu=36))
        sc = np.array([pc[0] + SPARK_DU, pc[1] + SPARK_DV])
        out.append(decal_ellipse(f"wbc_spark{tag}", m_spark, sc, (SPARK_R, SPARK_R), H_SPARK, under=pupil_h, nu=18))
    out.append(decal_stroke("wbc_mouth", m_mouth, _arc_path(MOUTH_HALF, MOUTH_END_V, MOUTH_LOW_V), MOUTH_W, H_MOUTH))
    return out


def build_cheeks(m_cheek):
    return [decal_ellipse(f"wbc_cheek{'R' if sx > 0 else 'L'}", m_cheek, (sx * CHEEK_U, CHEEK_V), CHEEK_AB, H_CHEEK, nu=28)
            for sx in (1.0, -1.0)]


# ------------------------------------------------------------------ うれしい 顔（MouthHappy）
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


def _happy_top(u):
    return HAPPY_TOP + HAPPY_TOP_LIFT * (np.asarray(u) / HAPPY_W) ** 2


def _happy_low(u):
    q = np.clip(1.0 - np.abs(np.asarray(u) / HAPPY_W) ** HAPPY_P, 0.0, 1.0)
    return HAPPY_ZC - HAPPY_B * q ** (1.0 / HAPPY_P)


def happy_outline(n_top=18, n_side=3, n_low=32):
    """右はし（上）→ 上の ふち → 左はし（上）→ 左の たての 辺 → 下の U → 右の たての 辺。"""
    W = HAPPY_W
    ut = np.linspace(W, -W, n_top)
    top = np.stack([ut, _happy_top(ut)], axis=-1)
    zs = np.linspace(_happy_top(W), HAPPY_ZC, n_side + 2)[1:-1]
    left = np.stack([np.full_like(zs, -W), zs], axis=-1)
    t = np.linspace(0.0, np.pi, n_low + 2)[1:-1]
    c, sn = np.cos(t), np.sin(t)
    low = np.stack([-W * np.sign(c) * np.abs(c) ** (2.0 / HAPPY_P), HAPPY_ZC - HAPPY_B * sn ** (2.0 / HAPPY_P)], axis=-1)
    right = np.stack([np.full_like(zs, W), zs[::-1]], axis=-1)
    return np.concatenate([top, left, low, right])


def tongue_outline(n_top=18, n_low=24):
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


def build_happy(m_line, m_open, m_tongue):
    out = []
    for sx in (1.0, -1.0):
        tag = "R" if sx > 0 else "L"
        # とじた 目：だ円の 上 半分（はしは 少し 内へ まがる。表情シートの 山の 弧）
        t = np.linspace(math.radians(8.0), math.radians(172.0), 15)
        path = np.stack([sx * SHUT_U + SHUT_AB[0] * np.cos(t), SHUT_V + SHUT_AB[1] * np.sin(t)], axis=-1)
        out.append(decal_stroke(f"wbc_shut{tag}", m_line, path, SHUT_W, H_SHUT))
        b = np.array(BROW)
        # 点を なめらかに つなぐ（2 次の 多項式で 横の 位置から 高さを）
        k = np.polyfit(b[:, 0], b[:, 1], 2)
        us = np.linspace(b[0, 0], b[-1, 0], 11)
        bp = np.stack([sx * us, np.polyval(k, us)], axis=-1)
        out.append(decal_stroke(f"wbc_brow{tag}", m_line, bp, BROW_W, H_SHUT))
    outl = happy_outline()
    c = np.array([0.0, 0.5 * (HAPPY_TOP + HAPPY_ZC - HAPPY_B)])
    s_mouth = _radial(outl, c)

    def mouth_h(u, v):
        s = s_mouth(u, v)
        return np.where(s < 1.0, H_HAPPY * bump(s), 0.0)

    out.append(decal_poly("wbc_mouth_open", m_open, outl, c, H_HAPPY))
    tout = tongue_outline()
    tc = np.array([0.0, 0.5 * (TONGUE_TOP + _happy_low(0.0) + TONGUE_INSET)])
    out.append(decal_poly("wbc_tongue", m_tongue, tout, tc, H_TONGUE, under=mouth_h))
    return out


# ------------------------------------------------------------------ 組み立て
def _child(parts, name, parent):
    ob = C.join(parts, name)
    ob.parent = parent
    ob.matrix_parent_inverse = parent.matrix_world.inverted()
    return ob


def build_wbc():
    m = {k: P.mat("Wbc" + k.title().replace("_", ""), COL[k], ROUGH[k]) for k in COL}

    body = build_body(m["body"])
    helmet = build_helmet(m["helmet"])
    pads = build_pads(m["helmet"], m["pad_hole"])
    cheeks = build_cheeks(m["cheek"])
    before = build_face_before(m["ring"], m["pupil"], m["spark"], m["mouth"])
    happy = build_happy(m["pupil"], m["mouth_open"], m["tongue"])

    # ヘルメットの ふちの 下の 体・耳あての ねもとの うすい かげ、下を 向いた 面の 少しの 暗さ
    solid = [body, helmet] + [p for p in pads if "hole" not in p.name]
    P.bake_soft_shadow(solid, solid, dist=0.10, floor=0.55, dark=(0.70, 0.72, 0.80), ground=0.10, soften=3)

    # Godot の glTF 読みこみは、メッシュの 1 つ目の マテリアルに 頂点カラーを 使わない（pod.py と 同じ）。
    # 影の 要らない ほおを 1 つ目に する
    parts = cheeks + [body, helmet] + pads
    print(f"  triangles: body {P.tri_count([body])}, helmet {P.tri_count([helmet])}, pads {P.tri_count(pads)}"
          f", cheeks {P.tri_count(cheeks)}, face {P.tri_count(before)}, happy {P.tri_count(happy)}"
          f"  total {P.tri_count(parts + before + happy)}")
    ob = C.join(parts, "wbc")
    _child(before, "FaceBefore", ob)
    _child(happy, "MouthHappy", ob)
    return ob
