"""しんけいさいぼう（neuron）。のう（脳）の なかま（ひかった じゅんばんに さわる）。

納品された 3D 用の絵（art/concepts/W2_friends/ の neuron_3d_front・side_right・front_right45・back、neuron_faces）から
測った 寸法で 作る。neuron_3d_top は 真上では ない（背面と 同じ 絵）ので 使わない（取り込みの 結果 3.3）。
寸法・色・絵との ちがいは docs/art_orders/W2_02_neuron_3D化の結果.md。

・前は +Y、上は +Z、単位は m。本人の 右は +X（正面の 絵では 左）。原点は 軸（じく）の いちばん 下（土台は ない）。
・縮尺：正面の 絵の 高さ 1139 px ＝ 2.6 m（spec_3d）。2.2827 mm/px。幅は 絵の 比の まま 2.37 m。
・細胞の 体（体の 球・枝 6 本・軸）は 1 つの なめらかな ねんどの かたまり：部品ごとの 距離の 式（球・まるい 円すい）を
  なめらかに つないだ 形の 0 の 面を、格子で 取りだす（surface nets）。枝の 分かれめ・ねもとの ふくらみは、
  つなぐ はば（BLEND_*）が 作る。枝は 正面の 絵の 外形に 合わせた（ずれの 少ない ように 数で さがした。記録 1 章）。
  枝 6 本は 顔の 面（前後の まん中 Y ＝ 0）に ならぶ（3D 用の 絵 4 枚とも そう）。
・顔の 円（うすい 黄色）は 体の 球の 前に はった ひらたい ふくらみ。光らない（光る 黄色は ゴールだけ）。
  「ひかった」は ゲーム（neuron.gd）が 体の 色を その しんけいの 色に かえて 出す。
・顔は 2 つ：
    FaceBefore（本体の 子）  ふだんの 目（白目・黒目・光）と 線の 笑顔（3D 用の 正面の 絵）。
    MouthHappy（本体の 子）  表情シートの「うれしい」：とじた 目（山の 弧）・まゆ・ひらいた 口と 舌。
  ゲームは ひかって いる あいだ うれしい 顔に する（Friend.show_face）。GLB を 見せる だけの 道具は ふだんの 顔
  （ModelLib.rest_face）。
・本体の メッシュの 1 つ目は 顔の 円（Godot は 1 つ目の マテリアルに 頂点カラーを 使わない。pod.py と 同じ）、2 つ目が
  細胞の 体（マテリアル NeuronBody。neuron.gd が この 名前で さがして ひかる 色に する）。
・色は 部品ごとに 1 色（spec の hex と 絵の 平らな 所）。分かれめの うすい かげは 頂点カラーに 焼く。

実行: python -m blender.characters neuron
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

import bmesh
import bpy


S = 2.6 / 1139.0              # m/px（正面の 絵）

# ------------------------------------------------------------------ 寸法（m）
BODY_Z = 1.466                # 体の 球の 中心の 高さ（正面 642 px）
R_BODY = 0.614                # 体の 球の 半径（正面の 外形の 円の あてはめ 269 px。真横の 絵も 0.61）

# 枝（本人の 左 ＝ 絵の 右がわ。右は 鏡）。角度は 顔の 面の 中で、横（外向き）から 上へ はかった 度。
#   th：体の 中心から 分かれめへの 向き、D：分かれめまでの 長さ、tines：分かれた 先 2 本（向き、分かれめから 先の 玉の 中心までの 長さ）
#   rs：枝の 太さ（半径。分かれめで）、root：体の 中心での 太さの 倍率、rt：先の 半径
# 正面の 絵の アルファと 重ねて 数で さがした 値（重なり IoU 0.978）
BRANCHES = [
    dict(name="up", th=59.0, D=403.2 * S, tines=[(107.4, 103.0 * S), (8.5, 102.8 * S)], rs=50.2 * S, root=1.155, rt=52.2 * S),
    dict(name="side", th=0.1, D=407.1 * S, tines=[(54.1, 101.4 * S), (-44.5, 90.1 * S)], rs=43.3 * S, root=1.40, rt=48.9 * S),
    dict(name="down", th=-51.5, D=402.0 * S, tines=[(-3.9, 86.4 * S), (-104.6, 93.1 * S)], rs=46.6 * S, root=1.236, rt=46.6 * S),
]
TIP_GROW = 1.06               # 先の 玉は 分かれめより すこし 太い（絵の 先は まるく ふくらむ）

# 軸（じく）：下の 足（まるい ふくらみ）→ ほそい 首 → 体へ ひろがる。（高さ、半径）。正面の 絵の 幅の 半分
AXON = [(0.223, 0.223), (0.690, 0.157), (1.000, 0.205)]

BLEND_BODY = 0.10             # 枝・軸と 体の つなぎめの まるみ
BLEND_FORK = 0.05             # 枝の 分かれめの まるみ
GRID = 0.022                  # 面を 取りだす 格子の 間かく
CELL_TRIS = 11000             # 細胞の 体の 三角形の 数（こまかく 取りだして から へらす。平らな 所ほど へる）

# 顔（正面の 絵の 座標。u ＝ 画像の 右 ＝ 本人の 左 ＝ −X、v ＝ 顔の 円の 中心からの 高さ。m）
FACE_V = 0.006                # 顔の 円の 中心（体の 球の 中心より 2.7 px 上）
FACE_R = 0.434                # 顔の 円の 半径（直径 380 px ＝ 0.868 m）
H_FACE = 0.016                # 顔の 円の ふくらみ（真横の 絵で 体の 外形より 2.3 cm 前）
WHITE_U, WHITE_V, WHITE_AB = 0.202, 0.046, (0.105, 0.1256)
PUPIL_U, PUPIL_V, PUPIL_AB = 0.178, 0.046, (0.081, 0.114)
SPARK_DU, SPARK_DV, SPARK_R = 0.016, 0.049, 0.033   # 光：黒目の 中心から 画像の 左上（両目で 同じ 向き）
SMILE = dict(half=0.0913, end_v=-0.103, low_v=-0.153, w=0.0126)
# うれしい 顔（表情シートの 右上。顔の 円 301 px ＝ 0.868 m で 換算）
HAPPY_EYE = dict(u=0.186, half=0.103, end_v=0.011, top_v=0.109, w=0.0135)
HAPPY_BROW = [(0.265, 0.227), (0.186, 0.277), (0.136, 0.261)]   # 外 → 山 → 内（本人の 左の まゆ。u ＞ 0）
HAPPY_BROW_W = 0.0105
HAPPY_MOUTH = dict(half=0.115, top=-0.090, low=-0.237, corner=0.023)
TONGUE_TOP = -0.168           # 舌の 上の ふち（まん中）

H_WHITE = 0.010
H_PUPIL = 0.006
H_SPARK = 0.003
H_LINE = 0.008
H_MOUTH = 0.008
H_TONGUE = 0.003
H_ALT = 0.004                 # うれしい 顔は ふだんの 顔より すこし 高く
SINK = 0.004

# ------------------------------------------------------------------ 色（sRGB）
# 体 #C9B8E9・顔 #F7D76B（spec。絵の 平らな 所は #D5BEE7〜#C5AFDB・#FDDB75）。白目・光 #F7F7F7、黒目と 線 #3A2822、
# うれしい 口 #C25859〜#E77371（絵。口 ＝ 上の こい 色、舌 ＝ 下の 明るい 色）
COL = {
    "body": "#C9B8E9",
    "face": "#F7D76B",
    "white": "#F7F7F7",
    "pupil": "#3A2822",
    "spark": "#FFFFFF",
    "mouth": "#C25859",
    "tongue": "#E77371",
}
ROUGH = {"body": 0.9, "face": 0.9, "white": 0.9, "pupil": 0.45, "spark": 0.5, "mouth": 0.85, "tongue": 0.8}
MAT_NAME = {"body": "NeuronBody", "face": "NeuronFace"}


# ------------------------------------------------------------------ 距離の 式（体の 球の 中心が 原点。顔の 面は Y ＝ 0）
def sd_sphere(p, c, r):
    return np.linalg.norm(p - np.asarray(c, dtype=float), axis=-1) - r


def sd_round_cone(p, a, b, r1, r2):
    """a（半径 r1）から b（半径 r2）への まるい 円すい（両はしが 球）。"""
    a = np.asarray(a, dtype=float)
    b = np.asarray(b, dtype=float)
    ba = b - a
    l2 = float(ba @ ba)
    rr = r1 - r2
    a2 = l2 - rr * rr
    il2 = 1.0 / l2
    pa = p - a
    y = pa @ ba
    z = y - l2
    q = pa * l2 - y[:, None] * ba
    x2 = np.sum(q * q, axis=-1)
    y2 = y * y * l2
    z2 = z * z * l2
    k = math.copysign(1.0, rr) * rr * rr * x2 if rr != 0.0 else np.zeros_like(x2)
    d_mid = (np.sqrt(np.maximum(x2 * a2 * il2, 0.0)) + y * rr) * il2 - r1
    d_b = np.sqrt(x2 + z2) * il2 - r2
    d_a = np.sqrt(x2 + y2) * il2 - r1
    out = np.where(np.sign(y) * a2 * y2 < k, d_a, d_mid)
    return np.where(np.sign(z) * a2 * z2 > k, d_b, out)


def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0.0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def _plane(u, v):
    """顔の 面の 中の 点（u ＝ 本人の 左 ＝ −X、v ＝ 上）→ 3D。"""
    return np.array([-u, 0.0, v])


def branch_parts():
    """枝 6 本：（幹の (a, b, r1, r2)、先 2 本の [(a, b, r1, r2)]）の 列。"""
    out = []
    for b in BRANCHES:
        for side in (1.0, -1.0):
            th = math.radians(b["th"])
            fork = _plane(side * b["D"] * math.cos(th), b["D"] * math.sin(th))
            stem = (np.zeros(3), fork, b["rs"] * b["root"], b["rs"])
            tines = []
            for ph, L in b["tines"]:
                p = math.radians(ph)
                tip = fork + _plane(side * L * math.cos(p), L * math.sin(p))
                tines.append((fork, tip, b["rt"], b["rt"] * TIP_GROW))
            out.append((stem, tines))
    return out


def cell_sdf(p):
    d_body = sd_sphere(p, (0.0, 0.0, 0.0), R_BODY)
    d = d_body
    for stem, tines in branch_parts():
        d_br = sd_round_cone(p, *stem)
        for t in tines:
            d_br = smin(d_br, sd_round_cone(p, *t), BLEND_FORK)
        d = smin(d, d_br, BLEND_BODY)
    ax = None
    for (z0, r0), (z1, r1) in zip(AXON[:-1], AXON[1:]):
        dd = sd_round_cone(p, (0.0, 0.0, z0 - BODY_Z), (0.0, 0.0, z1 - BODY_Z), r0, r1)
        ax = dd if ax is None else smin(ax, dd, 0.12)
    return smin(d, ax, BLEND_BODY)


def _grad(f, p, e=1e-4):
    g = np.zeros_like(p)
    for i in range(3):
        dp = np.zeros(3)
        dp[i] = e
        g[:, i] = (f(p + dp) - f(p - dp)) / (2.0 * e)
    return g


# ------------------------------------------------------------------ 面を 取りだす（surface nets）
def surface_nets(f, lo, hi, h):
    """距離の 式 f の 0 の 面：格子の 1 ます 1 点（辺の 交わりの 平均）、符号の かわる 辺ごとに 4 ますを つなぐ 四角。"""
    xs = np.arange(lo[0], hi[0] + h * 0.5, h)
    ys = np.arange(lo[1], hi[1] + h * 0.5, h)
    zs = np.arange(lo[2], hi[2] + h * 0.5, h)
    X, Y, Z = np.meshgrid(xs, ys, zs, indexing="ij")
    F = f(np.stack([X, Y, Z], axis=-1).reshape(-1, 3)).reshape(X.shape)
    nx, ny, nz = F.shape
    inside = F < 0.0
    acc = np.zeros((nx - 1, ny - 1, nz - 1, 3))
    cnt = np.zeros((nx - 1, ny - 1, nz - 1))
    G = np.stack([X, Y, Z], axis=-1)
    for ax in range(3):
        sl0 = [slice(None)] * 3
        sl1 = [slice(None)] * 3
        sl0[ax] = slice(0, -1)
        sl1[ax] = slice(1, None)
        f0, f1 = F[tuple(sl0)], F[tuple(sl1)]
        ch = (f0 < 0.0) != (f1 < 0.0)
        t = np.where(ch, f0 / np.where(ch, f0 - f1, 1.0), 0.0)
        pts = G[tuple(sl0)] + (G[tuple(sl1)] - G[tuple(sl0)]) * t[..., None]
        # この 向きの 辺に ふれる 4 ます
        others = [a for a in range(3) if a != ax]
        for da in (0, 1):
            for db in (0, 1):
                src = [slice(None)] * 3
                dst = [slice(None)] * 3
                src[ax] = slice(None)
                dst[ax] = slice(None)
                n_o = [nx, ny, nz]
                src[others[0]] = slice(da, n_o[others[0]] - 1 + da)
                src[others[1]] = slice(db, n_o[others[1]] - 1 + db)
                c = ch[tuple(src)]
                acc += np.where(c[..., None], pts[tuple(src)], 0.0)
                cnt += c
    active = cnt > 0
    idx = -np.ones(cnt.shape, dtype=np.int64)
    idx[active] = np.arange(int(active.sum()))
    verts = acc[active] / cnt[active][:, None]
    faces = []
    # 符号の かわる 辺 → それを かこむ 4 ます。外向き（中 → 外）の 右手まわり
    for ax in range(3):
        o1, o2 = [(1, 2), (2, 0), (0, 1)][ax]
        sl0 = [slice(None)] * 3
        sl1 = [slice(None)] * 3
        sl0[ax] = slice(0, -1)
        sl1[ax] = slice(1, None)
        ch = inside[tuple(sl0)] != inside[tuple(sl1)]
        lo_in = inside[tuple(sl0)]
        e = np.argwhere(ch)
        e = e[(e[:, o1] >= 1) & (e[:, o1] <= [nx, ny, nz][o1] - 2) & (e[:, o2] >= 1) & (e[:, o2] <= [nx, ny, nz][o2] - 2)]
        for (i, j, k) in e:
            base = [i, j, k]
            ring = []
            for d1, d2 in ((-1, -1), (0, -1), (0, 0), (-1, 0)):
                c = list(base)
                c[o1] += d1
                c[o2] += d2
                ring.append(int(idx[c[0], c[1], c[2]]))
            if not lo_in[i, j, k]:
                ring = ring[::-1]
            faces.append(tuple(ring))
    return verts, faces


def relax(verts, faces, f, n_iter=3):
    """面に のせる（距離の 式の 勾配で 0 へ）＋ となりの 平均へ すこし ならす（三角の 形を そろえる）。"""
    v = np.array(verts, dtype=float)
    fa = np.array(faces, dtype=np.int64)
    e = np.concatenate([fa[:, [0, 1]], fa[:, [1, 2]], fa[:, [2, 3]], fa[:, [3, 0]]])
    nv = len(v)
    deg = np.bincount(e.reshape(-1), minlength=nv).astype(float)

    def project(v):
        for _ in range(3):
            d = f(v)
            g = _grad(f, v)
            v = v - (d / np.maximum(np.sum(g * g, axis=-1), 1e-9))[:, None] * g
        return v

    v = project(v)
    for _ in range(n_iter):
        acc = np.zeros_like(v)
        np.add.at(acc, e[:, 0], v[e[:, 1]])
        np.add.at(acc, e[:, 1], v[e[:, 0]])
        v = 0.5 * v + 0.5 * acc / np.maximum(deg, 1.0)[:, None]
        v = project(v)
    return v


def build_cell(m_body):
    lo = (-1.30, -0.66, -BODY_Z - 0.04)
    hi = (1.30, 0.66, 2.62 - BODY_Z)
    verts, faces = surface_nets(cell_sdf, lo, hi, GRID)
    verts = relax(verts, faces, cell_sdf)
    ob = P.mesh_obj("neuron_cell", verts, faces, m_body, inside=np.zeros(3))
    dec = ob.modifiers.new("Decimate", "DECIMATE")
    dec.decimate_type = "COLLAPSE"
    dec.ratio = CELL_TRIS / float(P.tri_count([ob]))
    dec.use_collapse_triangulate = True
    C.set_active(ob)
    bpy.ops.object.modifier_apply(modifier=dec.name)
    fix_flipped(ob, cell_sdf)
    return ob


def fix_flipped(ob, f):
    """へらした あと、下の 枝の つけねの 細い みぞに 裏返った 小さい 三角が のこる（10 こ。暗い 線に 見えた）。
    距離の 式の 勾配と 向きが 逆の 三角は、頂点を 1 点に まとめて 消す。"""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    for _ in range(4):
        bm.faces.ensure_lookup_table()
        cen = np.array([fc.calc_center_median() for fc in bm.faces])
        nor = np.array([fc.normal for fc in bm.faces])
        flips = [bm.faces[i] for i in np.nonzero(np.sum(_grad(f, cen) * nor, axis=1) < 0.0)[0]]
        if not flips:
            break
        for fc in flips:
            if not fc.is_valid:
                continue
            vs = list(fc.verts)
            c = vs[0].co.copy()
            for v in vs[1:]:
                c += v.co
            bmesh.ops.pointmerge(bm, verts=vs, merge_co=c / len(vs))
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=1e-6)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.update()


# ------------------------------------------------------------------ 顔：体の 球の 前の 面に はる ふくらみ（wbc.py と 同じ 方法）
def wrap(u, v, lift):
    """顔の 座標（u ＝ 画像の 右 ＝ −X、v ＝ 顔の 円の 中心からの 高さ）を 球の 前の 面へ まっすぐ 投影し、外へ lift。"""
    x = -np.asarray(u, dtype=float)
    z = np.asarray(v, dtype=float) + FACE_V
    y = np.sqrt(np.clip(R_BODY ** 2 - x * x - z * z, 1e-9, None))
    p = np.stack([x, y, z], axis=-1)
    return p + (p / R_BODY) * np.asarray(lift, dtype=float)[..., None]


def bump(s):
    s = np.clip(np.asarray(s, dtype=float), 0.0, 1.0)
    return (1.0 - s ** 4) ** 0.25


RINGS = (0.5, 0.78, 0.9, 0.96, 1.0)
FACE_RINGS = (0.12, 0.24, 0.36, 0.48, 0.6, 0.7, 0.8, 0.88, 0.94, 0.98, 1.0)


def face_lift(u, v):
    s = np.hypot(np.asarray(u, dtype=float), np.asarray(v, dtype=float)) / FACE_R
    return np.where(s < 1.0, H_FACE * bump(s), 0.0)


def ellipse_height(u, v, c, ab, h):
    s = np.sqrt(((u - c[0]) / ab[0]) ** 2 + ((v - c[1]) / ab[1]) ** 2)
    return np.where(s < 1.0, h * bump(s), 0.0)


def _decal(name, material, rings2d, centre, h, under, inner=None, ring_s=RINGS):
    n_r = len(rings2d)
    rows = []
    for i, r2 in enumerate(rings2d):
        base = under(r2[:, 0], r2[:, 1]) if under is not None else np.zeros(len(r2))
        lift = base - SINK if i == n_r - 1 else base + h * bump(ring_s[min(i, len(ring_s) - 1)])
        rows.append(wrap(r2[:, 0], r2[:, 1], lift))
    ref = np.zeros(3)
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


def decal_ellipse(name, material, c, ab, h, under=None, nu=32, ring_s=RINGS):
    th = np.linspace(0.0, 2.0 * np.pi, nu, endpoint=False)
    rings = [np.stack([c[0] + s * ab[0] * np.cos(th), c[1] + s * ab[1] * np.sin(th)], axis=-1) for s in ring_s + (1.0,)]
    return _decal(name, material, rings, np.array(c), h, under, ring_s=ring_s)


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


def arc_path(cu, half, end_v, mid_v, n=15):
    """（cu ± half, end_v）と（cu, mid_v）を 通る 円弧。mid_v ＜ end_v で 笑顔（U）、＞ で 山（∩）。"""
    sag = end_v - mid_v
    rad = (half ** 2 + sag ** 2) / (2.0 * abs(sag))
    a = math.asin(half / rad)
    ang = np.linspace(-a, a, n)
    sgn = 1.0 if sag > 0 else -1.0
    return np.stack([cu + rad * np.sin(ang), mid_v + sgn * rad * (1.0 - np.cos(ang))], axis=-1)


def quad_path(pts, n=15):
    """3 点（はし → 山 → はし）を 通る なめらかな 道（2 次ベジェの 中の 点を 山に 合わせる）。"""
    p0, pm, p2 = (np.asarray(p, dtype=float) for p in pts)
    p1 = 2.0 * pm - 0.5 * (p0 + p2)
    t = np.linspace(0.0, 1.0, n)[:, None]
    return (1 - t) ** 2 * p0 + 2 * (1 - t) * t * p1 + t ** 2 * p2


# ------------------------------------------------------------------ 顔の 部品
def build_face_disc(m_face):
    return decal_ellipse("neuron_face", m_face, (0.0, 0.0), (FACE_R, FACE_R), H_FACE, nu=72, ring_s=FACE_RINGS)


def build_face_before(m_white, m_pupil, m_spark):
    out = []
    for su in (1.0, -1.0):          # su ＝ 画像の 右（＋）／左（−）
        tag = "L" if su > 0 else "R"
        wc = np.array([su * WHITE_U, WHITE_V])
        pc = np.array([su * PUPIL_U, PUPIL_V])

        def white_h(u, v, wc=wc):
            return face_lift(u, v) + ellipse_height(u, v, wc, WHITE_AB, H_WHITE)

        def pupil_h(u, v, wc=wc, pc=pc):
            return white_h(u, v) + ellipse_height(u, v, pc, PUPIL_AB, H_PUPIL)

        out.append(decal_ellipse(f"neuron_white{tag}", m_white, wc, WHITE_AB, H_WHITE, under=face_lift, nu=36))
        out.append(decal_ellipse(f"neuron_pupil{tag}", m_pupil, pc, PUPIL_AB, H_PUPIL, under=white_h, nu=32))
        sc = np.array([pc[0] - SPARK_DU, pc[1] + SPARK_DV])
        out.append(decal_ellipse(f"neuron_spark{tag}", m_spark, sc, (SPARK_R, SPARK_R), H_SPARK, under=pupil_h, nu=18))
    smile = arc_path(0.0, SMILE["half"], SMILE["end_v"], SMILE["low_v"])
    out.append(decal_stroke("neuron_smile", m_pupil, smile, SMILE["w"], H_LINE, under=face_lift))
    return out


def happy_mouth_outline(n_top=14, n_low=30, n_corner=5):
    d = HAPPY_MOUTH
    W, top, low, cr = d["half"], d["top"], d["low"], d["corner"]
    pts = []
    # 上の ふち（右 → 左。本人から 見て 平ら）
    for u in np.linspace(W - cr, -(W - cr), n_top):
        pts.append((u, top))
    # 左上の 角
    for a in np.linspace(0.5 * math.pi, math.pi, n_corner + 2)[1:-1]:
        pts.append((-(W - cr) + cr * math.cos(a), top - cr + cr * math.sin(a)))
    # 下の 半だ円（左 → 右）
    for a in np.linspace(math.pi, 2.0 * math.pi, n_low):
        pts.append((W * math.cos(a), top - cr + (top - cr - low) * math.sin(a)))
    # 右上の 角
    for a in np.linspace(0.0, 0.5 * math.pi, n_corner + 2)[1:-1]:
        pts.append(((W - cr) + cr * math.cos(a), top - cr + cr * math.sin(a)))
    return np.array(pts)


def tongue_outline(n_top=16, n_low=24, inset=0.010):
    d = HAPPY_MOUTH
    W, top, low, cr = d["half"] - inset, d["top"], d["low"] + inset, d["corner"]
    yc = top - cr

    def low_v(u):
        return yc - (yc - low) * np.sqrt(np.clip(1.0 - (u / W) ** 2, 0.0, 1.0))

    def top_v(u):
        return TONGUE_TOP + 0.014 * (1.0 - (u / W) ** 2)

    lo_u, hi_u = 0.0, W
    for _ in range(40):
        m = 0.5 * (lo_u + hi_u)
        if top_v(m) > low_v(m):
            lo_u = m
        else:
            hi_u = m
    ue = lo_u
    ut = np.linspace(ue, -ue, n_top)
    ul = np.linspace(-ue, ue, n_low + 2)[1:-1]
    return np.concatenate([np.stack([ut, top_v(ut)], axis=-1), np.stack([ul, low_v(ul)], axis=-1)])


def build_happy(m_pupil, m_mouth, m_tongue):
    out = []

    def base(u, v):
        return face_lift(u, v) + H_ALT

    for su in (1.0, -1.0):
        tag = "L" if su > 0 else "R"
        e = HAPPY_EYE
        eye = arc_path(su * e["u"], e["half"], e["end_v"], e["top_v"])
        out.append(decal_stroke(f"neuron_happy_eye{tag}", m_pupil, eye, e["w"], H_LINE, under=base))
        brow = quad_path([(su * u, v) for u, v in HAPPY_BROW])
        out.append(decal_stroke(f"neuron_happy_brow{tag}", m_pupil, brow, HAPPY_BROW_W, H_LINE, under=base))
    mo = happy_mouth_outline()
    mc = np.array([0.0, 0.5 * (HAPPY_MOUTH["top"] + HAPPY_MOUTH["low"])])
    out.append(decal_poly("neuron_happy_mouth", m_mouth, mo, mc, H_MOUTH, under=base))
    s_m = _radial(mo, mc)

    def mouth_h(u, v):
        s = s_m(u, v)
        return base(u, v) + np.where(s < 1.0, H_MOUTH * bump(s), 0.0)

    to = tongue_outline()
    tc = np.array([0.0, 0.5 * (TONGUE_TOP + HAPPY_MOUTH["low"])])
    out.append(decal_poly("neuron_happy_tongue", m_tongue, to, tc, H_TONGUE, under=mouth_h))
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


# ------------------------------------------------------------------ 組み立て
def _child(parts, name, parent):
    ob = C.join(parts, name)
    ob.parent = parent
    ob.matrix_parent_inverse = parent.matrix_world.inverted()
    return ob


def _lift_origin(objs):
    """体の 球の 中心で 作った ものを、原点 ＝ 軸の いちばん 下 に うつす。"""
    for o in objs:
        for v in o.data.vertices:
            v.co.z += BODY_Z
        o.data.update()


def build_neuron():
    m = {k: P.mat(MAT_NAME.get(k, "Neuron" + k.capitalize()), COL[k], ROUGH[k]) for k in COL}
    cell = build_cell(m["body"])
    disc = build_face_disc(m["face"])
    before = build_face_before(m["white"], m["pupil"], m["spark"])
    happy = build_happy(m["pupil"], m["mouth"], m["tongue"])

    # 枝の 分かれめ・ねもとの うすい かげ、下を 向いた 面の 少しの 暗さ（ひかる 色に しても かげは のこる）
    P.bake_soft_shadow([cell], [cell], dist=0.16, floor=0.5, dark=(0.74, 0.70, 0.80), ground=0.10, rays=32, soften=2)

    everything = [cell, disc] + before + happy
    _lift_origin(everything)
    print(f"  triangles: cell {P.tri_count([cell])}, disc {P.tri_count([disc])}, face {P.tri_count(before)}"
          f", happy {P.tri_count(happy)}  total {P.tri_count(everything)}")
    # 1 つ目 ＝ 顔の 円（頂点カラーを 使わない）、2 つ目 ＝ 細胞の 体
    ob = C.join([disc, cell], "neuron")
    _child(before, "FaceBefore", ob)
    _child(happy, "MouthHappy", ob)
    return ob
