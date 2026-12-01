"""かぜウイルス（virus）。はい（肺）の てき（ぴょこぴょこ うごく。だいおうが よびだす）。

納品された 3D 用の絵（art/concepts/W2_enemies/ の virus_3d_*・virus_faces）から 測った 寸法で 作る。
寸法・色・絵との ちがいは docs/art_orders/W2_01_virus_3D化の結果.md。

・前は +Y、上は +Z、単位は m。本人の 右は +X（正面の 絵では 左）。原点は 体の 球の 中心。
・縮尺：正面の 絵の 高さ 1136 px ＝ 0.9 m（1262 px/m。spec の トゲこみ 直径 0.9 m）。寸法は この 大きさで 書き、
  ゲームの 大きさは さいごに GAME_SCALE（1.4）倍 する（トゲこみ 1.26 m）。
・体：球（半径 0.293。正面 740 px・真横 722 px）。
・トゲ 8 本：顔の 面（XZ の 面）に そった 輪に 45° おき。前と うしろには 無い。
  短い 軸（円柱）＋ 丸い かさ（軸の 向きに うすい 円ばん。先の がわは まるく、ねもとの がわは かくばる）。
  先までの 長さは 絵の とおり 上下が 少し 長い（上下 0.450、ななめ 0.430、よこ 0.425）。
・顔（白目・黒目・光・まゆ・にっこり口）は 体の 前の 面に はった ふくらみ。3D 用の 正面の 絵の いたずら顔。
・色は 部品ごとに 1 色（絵の 平らな 所の 中央値）。トゲの ねもとの うすい かげと 下を 向いた 面の 少しの 暗さは
  頂点カラー（Col）に 焼く。シェーダー・テクスチャは 使わない。

トゲ・顔の ふくらみ・体の 球は ウイルスだいおう（blender/boss_virus.py）も 使う（同じ なかまに 見える ように）。

実行: python -m blender.characters virus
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


# ------------------------------------------------------------------ 寸法（m。原点 ＝ 体の 球の 中心）
# 寸法は 絵の 大きさ（spec：トゲこみ 0.9 m）で 書き、さいごに GAME_SCALE 倍 する（ゲームの 大きさ 1.26 m。
# 0.9 m では ゲームの カメラから 12 m で 点、6 m・4 m で 船の かげに かくれた。前の 仮モデルは 1.5 m。記録 4 章）
GAME_SCALE = 1.4
R_BODY = 0.293

# トゲ：(輪の 上の 角度（度。+X ＝ 0、上 ＝ 90）, 先までの 長さ)。軸・かさは 全部 同じ 形
SPIKES = [(0.0, 0.425), (45.0, 0.430), (90.0, 0.450), (135.0, 0.430),
          (180.0, 0.425), (225.0, 0.430), (270.0, 0.450), (315.0, 0.430)]
STEM_R = 0.052          # 軸の 半径（絵の 軸の 幅 120〜138 px）
CAP_R = 0.092           # かさの 半径（絵の かさの 幅 209〜240 px）
CAP_H = 0.058           # かさの 厚さの 半分（軸の 向き。絵で 140〜145 px）

# 顔（正面の 絵の 座標。u ＝ 本人の 右 ＋、v ＝ 体の 中心からの 高さ。体の 前の 面へ まっすぐ 投影して はる）
FACE = {
    "white_c": (0.114, 0.0115), "white_ab": (0.066, 0.0735),
    "pupil_c": (0.085, 0.017), "pupil_ab": (0.036, 0.044),   # 黒目は 白目の 内がわ（はなの ほう）の ふちに ふれる
    "spark_d": (-0.018, 0.020), "spark_r": 0.0075,            # 光：黒目の まん中から 画像の 右上（両目とも 同じ 向き）
    "brow_in": (0.047, 0.060), "brow_out": (0.151, 0.108), "brow_w": 0.0155,   # まゆ：まっすぐ。内がわが 下
    "mouth_half": 0.048, "mouth_end": -0.068, "mouth_low": -0.093, "mouth_w": 0.0056,
    "h_white": 0.007, "h_pupil": 0.003, "h_spark": 0.002, "h_brow": 0.008, "h_mouth": 0.003, "sink": 0.003,
}

# ------------------------------------------------------------------ 色（絵の 平らな 所の 中央値。sRGB）
# 体：正面の 上 #A6BF71・下 #8DA85D、背面の まん中 #99B467、かさ #9DB76A。spec #89AD60 より 明るい 絵の 色を とった。
# だいおうも 同じ 緑（同じ なかまに 見える ように）。黒目は 絵の ほぼ 黒の こげ茶、まゆは spec の #453929。
COL = {
    "body": "#96B263",
    "white": "#F9F2E8",
    "pupil": "#211C17",
    "spark": "#FFFBF4",
    "brow": "#453929",
    "mouth": "#241D15",
}
ROUGH = {"body": 0.9, "white": 0.9, "pupil": 0.45, "spark": 0.5, "brow": 0.85, "mouth": 0.9}


# ------------------------------------------------------------------ 体（だいおうも 使う）
def build_sphere(name, material, r, nu=48, nv=32):
    rings = P.unit_rings(nu, nv) * r
    verts, faces = P.skin(rings, np.array([0.0, 0.0, r]), np.array([0.0, 0.0, -r]))
    return P.mesh_obj(name, verts, faces, material, inside=np.zeros(3))


# ------------------------------------------------------------------ トゲ（だいおうも 使う）
def cap_radius(t, p_in=3.0, p_out=2.2):
    """かさの 断面（t ＝ −1 ねもとの がわ … +1 先）の 半径の 比。先の がわは まるく、ねもとの がわは かくばる（絵の 外形）。"""
    t = np.asarray(t, dtype=float)
    p = np.where(t < 0.0, p_in, p_out)
    return np.power(np.clip(1.0 - np.abs(t) ** p, 0.0, 1.0), 1.0 / p)


def spike_profile(r_body, tip, stem_r, cap_r, cap_h, n_cap=16):
    """トゲ 1 本の 回転体の 断面（半径, 体の 中心からの 長さ）。ねもとは 体の 中に もぐる。"""
    tc = tip - cap_h
    base = r_body * 0.86
    prof = [(0.0, base), (stem_r, base)]
    h0 = tc - cap_h
    # 軸（かさの ねもとまで）。かさとの つなぎめは なめらかな max
    for h in np.linspace(base + 0.25 * (h0 - base), h0 - 0.15 * cap_h, 3):
        prof.append((stem_r, float(h)))
    ts = -np.cos(np.linspace(0.0, math.pi, n_cap + 1))   # −1 … +1（両はしで こまかく）
    for t in ts[1:]:
        h = tc + t * cap_h
        rc = cap_r * float(cap_radius(t))
        if t < 0.0:
            k = 0.18 * cap_r       # 軸との つなぎめの 丸み
            hh = np.clip(0.5 + 0.5 * (rc - stem_r) / k, 0.0, 1.0)
            rc = stem_r + (rc - stem_r) * hh + k * hh * (1.0 - hh)
        prof.append((max(rc, 0.0), float(h)))
    prof[-1] = (0.0, tip)
    return prof


def build_spikes(name, material, r_body, spikes, stem_r, cap_r, cap_h, nu=24, n_cap=16, y=0.0):
    """顔の 面（XZ）に そった 輪の トゲ。spikes は (角度（度）, 先までの 長さ) の 列。"""
    out = []
    for i, (deg, tip) in enumerate(spikes):
        a = math.radians(deg)
        axis = np.array([math.cos(a), 0.0, math.sin(a)])
        prof = spike_profile(r_body, tip, stem_r, cap_r, cap_h, n_cap)
        out.append(P.lathe(f"{name}_spike{i}", material, prof, np.array([0.0, y, 0.0]), axis, nu=nu,
                           hint=(0.0, 1.0, 0.0), inside=axis * (tip - cap_h)))
    return out


# ------------------------------------------------------------------ 顔：体の 球の 前の 面に はる ふくらみ（wbc.py と 同じ 方法）
RINGS = (0.5, 0.78, 0.9, 0.96, 1.0)


def bump(s):
    s = np.clip(np.asarray(s, dtype=float), 0.0, 1.0)
    return (1.0 - s ** 4) ** 0.25


def ellipse_height(u, v, c, ab, h):
    s = np.sqrt(((u - c[0]) / ab[0]) ** 2 + ((v - c[1]) / ab[1]) ** 2)
    return np.where(s < 1.0, h * bump(s), 0.0)


class Face:
    """半径 r の 球の 前の 面に はる ふくらみを 作る 道具（ウイルスと だいおうで 共通）。"""

    def __init__(self, r, sink):
        self.r = r
        self.sink = sink

    def wrap(self, u, v, lift):
        u = np.asarray(u, dtype=float)
        v = np.asarray(v, dtype=float)
        y = np.sqrt(np.clip(self.r ** 2 - u * u - v * v, 1e-9, None))
        p = np.stack([u, y, v], axis=-1)
        n = p / self.r
        return p + n * np.asarray(lift, dtype=float)[..., None]

    def _decal(self, name, material, rings2d, centre, h, under, inner=None):
        n_r = len(rings2d)
        rows = []
        for i, r2 in enumerate(rings2d):
            base = under(r2[:, 0], r2[:, 1]) if under is not None else np.zeros(len(r2))
            lift = base - self.sink if i == n_r - 1 else base + h * bump(RINGS[min(i, len(RINGS) - 1)])
            rows.append(self.wrap(r2[:, 0], r2[:, 1], lift))
        if inner is not None:
            base = under(inner[:, 0], inner[:, 1]) if under is not None else np.zeros(len(inner))
            rows.insert(0, self.wrap(inner[:, 0], inner[:, 1], base + h))
            verts, faces = P.skin(np.array(rows))
        else:
            b0 = under(np.array([centre[0]]), np.array([centre[1]]))[0] if under is not None else 0.0
            start = self.wrap(np.array(centre[0]), np.array(centre[1]), np.array(b0 + h))
            verts, faces = P.skin(np.array(rows), start=start)
        ob = P.mesh_obj(name, verts, faces, material, inside=np.zeros(3))
        if inner is not None:
            import bmesh
            bm = bmesh.new()
            bm.from_mesh(ob.data)
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-7)
            bm.to_mesh(ob.data)
            bm.free()
            ob.data.update()
        return ob

    def ellipse(self, name, material, c, ab, h, under=None, nu=32):
        th = np.linspace(0.0, 2.0 * np.pi, nu, endpoint=False)
        rings = [np.stack([c[0] + s * ab[0] * np.cos(th), c[1] + s * ab[1] * np.sin(th)], axis=-1) for s in RINGS + (1.0,)]
        return self._decal(name, material, rings, np.array(c), h, under)

    def stroke(self, name, material, path, w, h, under=None, n_cap=4):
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
        return self._decal(name, material, rings[1:], None, h, under, inner=rings[0])


def arc_path(half, end_v, low_v, n=15):
    """にっこり口：はし（±half, end_v）と まん中の いちばん 下（0, low_v）を 通る 円弧。"""
    sag = end_v - low_v
    rad = (half ** 2 + sag ** 2) / (2.0 * sag)
    a = math.asin(min(half / rad, 1.0))
    ang = np.linspace(-a, a, n)
    return np.stack([rad * np.sin(ang), low_v + rad * (1.0 - np.cos(ang))], axis=-1)


def build_eyes(face, name, m, f, brow_path=None, nu=(40, 32, 16)):
    """白目・黒目・光・まゆ（左右）。f は 寸法の 辞書（FACE の 形）。brow_path(sx) を わたすと まゆの 線を かえる。"""
    out = []
    for sx in (1.0, -1.0):   # sx ＝ 3D の X の 向き（+1 ＝ 本人の 右 ＝ 絵の 左）
        tag = "R" if sx > 0 else "L"
        wc = np.array([sx * f["white_c"][0], f["white_c"][1]])
        pc = np.array([sx * f["pupil_c"][0], f["pupil_c"][1]])

        def white_h(u, v, wc=wc):
            return ellipse_height(u, v, wc, f["white_ab"], f["h_white"])

        def pupil_h(u, v, wc=wc, pc=pc):
            return white_h(u, v) + ellipse_height(u, v, pc, f["pupil_ab"], f["h_pupil"])

        out.append(face.ellipse(f"{name}_white{tag}", m["white"], wc, f["white_ab"], f["h_white"], nu=nu[0]))
        out.append(face.ellipse(f"{name}_pupil{tag}", m["pupil"], pc, f["pupil_ab"], f["h_pupil"], under=white_h, nu=nu[1]))
        sc = pc + np.array(f["spark_d"])
        out.append(face.ellipse(f"{name}_spark{tag}", m["spark"], sc, (f["spark_r"], f["spark_r"]), f["h_spark"],
                                under=pupil_h, nu=nu[2]))
        if brow_path is not None:
            path = brow_path(sx)
        else:
            a = np.array([sx * f["brow_in"][0], f["brow_in"][1]])
            b = np.array([sx * f["brow_out"][0], f["brow_out"][1]])
            path = a + (b - a) * np.linspace(0.0, 1.0, 10)[:, None]
        out.append(face.stroke(f"{name}_brow{tag}", m["brow"], path, f["brow_w"], f["h_brow"], under=pupil_h))
    return out


def build_face(face, name, m, f, nu=(40, 32, 16)):
    """いたずら顔（3D 用の 正面の 絵）：白目・黒目・光・つり上がった まゆ・にっこり口。"""
    out = build_eyes(face, name, m, f, nu=nu)
    out.append(face.stroke(f"{name}_mouth", m["mouth"], arc_path(f["mouth_half"], f["mouth_end"], f["mouth_low"]),
                           f["mouth_w"], f["h_mouth"]))
    return out


def materials(prefix, col, rough, emit=None):
    emit = emit or {}
    return {k: P.mat(prefix + k.title().replace("_", ""), col[k], rough[k], emit=emit.get(k, 0.0)) for k in col}


# ------------------------------------------------------------------ 組み立て
def build_virus():
    m = materials("Virus", COL, ROUGH)
    body = build_sphere("virus_body", m["body"], R_BODY)
    spikes = build_spikes("virus", m["body"], R_BODY, SPIKES, STEM_R, CAP_R, CAP_H)
    face = build_face(Face(R_BODY, FACE["sink"]), "virus", m, FACE)

    # トゲの ねもと・まゆの 下の うすい かげ、下を 向いた 面の 少しの 暗さ
    solid = [body] + spikes
    P.bake_soft_shadow(solid, solid, dist=0.07, floor=0.5, dark=(0.66, 0.70, 0.60), ground=0.12, rays=32, soften=2)

    # Godot の glTF 読みこみは、メッシュの 1 つ目の マテリアルに 頂点カラーを 使わない（pod.py と 同じ）。
    # 影の 要らない 光の 点を 1 つ目に する
    sparks = [o for o in face if "spark" in o.name]
    parts = sparks + solid + [o for o in face if o not in sparks]
    print(f"  triangles: body {P.tri_count([body])}, spikes {P.tri_count(spikes)}, face {P.tri_count(face)}"
          f"  total {P.tri_count(parts)}")
    ob = C.join(parts, "virus")
    ob.scale = (GAME_SCALE, GAME_SCALE, GAME_SCALE)
    C.set_active(ob)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return ob
