"""けっかん（血管）の ステージ。blender/stages.py の build_vessel が ここの build() を 呼ぶ。

  python -m blender.stages stage_vessel

目あては 納品の 雰囲気画 mood_vessel.png と 部品の 正面図・組んだ 例（art/w3-stages の art/concepts/W3_stages/。
大きさと 色は spec.md の 順3）。取り込みの 記録は docs/art_orders/W3_01_血管_取り込みの結果.md：
ミクロごうの うしろから 見た、明るい 朱の ゆか（道に そった ひくい すじ 3 本）、赤い かべ、かべの 上を 道に そって
ながれる 淡い 帯、ゆか・かべに 平らな つぶ。おくは 暗い 赤で、黒い 穴に しない。

記録の 4 章で 決めた こと：
  ・くだの 半径（4.6 m）・道の 形・マーカーの 名前は 前の まま（ながれの ある くだで ひろげると 遊びが 変わる）。
  ・かべの 弧（部品 1）は ひくく まばらに（食道の 筋肉の 輪と 見まちがえない）。天井を まわる 弧の 一部で、輪に しない。
  ・つぶ（部品 2）は 不透明な ひくい ふくらみ 20 こ。光らない。すきとおった 水玉・白い つやの 点に しない（あわに 見える）。
  ・流れの 帯（部品 3）は 長い 辺を 道の 向きに そろえる（雰囲気画の ななめの 弧は まねない。うずに 見える）。光らない。
  ・コレステロールは 前の まま（stages.py の build_vessel が 前と 同じ 乱数で 置く。名前 Cholesterol）。

形は 全部 式から 作る（stage_kit）：
  StageFloor   ゆか（まるい くだの 下の 弧）。道に そった ひくい すじ 3 本（高さ RIDGE_H）。当たる。
  StageWall    かべ（くだの のこり）。当たる。
  EndCaps      はじめと おわりの ふた（おくの 暗い 赤 StageDeep）。当たる（船が くだの はしから 外へ 出ない）。
  ShipOnlyEnd  道の おわりの END_STOP m 先の 見えない ふた（船だけが 当たる）。せまく なる おく（しんぞうの 入口）には 入れない。
  EndStop-colonly  その 0.15 m 先の ふつうの 当たり（レイヤー 1）だけの ふた（Godot の 取りこみで 見える 面なし）。はさまった ときの もどしを とめる。
  NC_Arc_NNN   かべの 弧（天井を まわる ひくく ひろい 肩。材質と 色は かべと 同じ。1 つずつ べつの もの）
  輪の かげ    かべの 頂点の 色で 6 m ごとに 輪の かげ（雰囲気画の おくへ かさなる 輪。形は 作らない）
  NC_Entry     入口の 輪（スタートの うしろ）、NC_Exit 出口の 輪（ゴールの 先。しんぞうの 入口。くだは せまく なって とじる）
  NC_Bands     流れの 淡い すじ（かべに ぴったり。よこの かべに 多い。長い 辺が 道の 向き、下流の 頭が 明るい ほうき星の 形）
  NC_Grains    つぶ（ゆかに 20。ふちは ゆかの 色へ）

座標：+Y が おく。道は 前の けっかんの 制御点（catmull-rom、1 区間 8 点）。
"""
from __future__ import annotations

import math
import random

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

try:
    from . import common as C
    from . import stage_kit as K
except ImportError:
    import os
    import sys
    sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    from blender import common as C
    from blender import stage_kit as K

sstep, spow = K.sstep, K.spow

# ------------------------------------------------------------------ 色（sRGB）
# 面の もとの 色。ゆか・かべは 画像（tex_vessel_*.png）の 色に なり、ゲームの 中の 色は Godot 側（stage_db.gd の "look"）で 決まる。
HEX = {
    "floor": "#F87D77", "wall": "#C44C52", "arc": "#E45159", "grain": "#F4A6AF", "band": "#FFD3D6", "deep": "#8A1A2A",
}

# ------------------------------------------------------------------ 道（前の けっかんと 同じ）
CTRL = [(0, 0, 0), (0, 30, -1), (-14, 60, -3), (10, 95, -5), (-8, 130, -6), (12, 165, -8), (0, 200, -10), (0, 225, -11)]
PER = 8            # 1 区間の 点の 数（前と 同じ。マーカーの 位置が 変わらない）
R = 4.6            # くだの 半径（前と 同じ）
BACK = 7.0         # 道の はじめの うしろに のばす 長さ（入口の 輪と ふた）
END_STOP = 2.5     # 道の おわりの この m 先に 見えない ふた（ゴールは 道の おわりの 約 3.8 m 手前）
AHEAD = 18.0       # 道の おわりの さきに のばす 長さ（出口の 輪と、せまく なって とじる おく）

# ------------------------------------------------------------------ 断面
FLOOR_PHI = 1.0    # ゆかの 弧（まっすぐ 下 ±この rad。はば 約 7.7 m、弧の 長さ 9.2 m）
RIDGE_P = 3.3      # ゆかの すじの 間かく（弧の 長さ m。まん中 と ±3.3 m）
RIDGE_H = 0.34     # すじの 高さ（ゆるい 山。船は 道に そって のるので ひっかからない）
RIDGE_FADE = (3.9, 4.6)   # ゆかの はしで すじを なくす（かべと つながる）
SEAM_BLEND = (3.5, 4.6)   # ゆかの はしの この 弧の 長さ m で、色を かべの 色へ まぜる
FLOOR_MATCH = (K.rgb("#C44B52") * np.array([1.25, 1.2, 1.12])) / (K.rgb("#F87C77") * np.array([1.04, 1.1, 1.15]))   # かべ ÷ ゆか（画像の へいきん × tex_tint）

RING_GAP = 6.0     # かべの 輪の かげ（頂点の 色）の 間かく m。雰囲気画の おくへ かさなる 輪
RING_SIG = (1.2, 0.7)   # 輪の かげの はば（上流がわ、下流がわ。m）。こい ところの はば 約 1.6 m
RING_DARK = "#CC2F36"   # 輪の かげの いちばん こい 色（よこの かべ #EF474A に たいして）
WALL_DS = 0.5      # かべの 道の 向きの 点の 間かく m（輪の かげを なめらかに）
FLOOR_DS = 1.0     # ゆかの 道の 向きの 点の 間かく m（WALL_DS の 2 倍。さかいの 点は build_wall が そろえる）

ARC_EVERY = 2      # かべの 弧（形）は 輪の かげ 2 つに 1 つ（まばら）。かげの すぐ 下流に のせる
ARC_W = 1.35       # 弧の はば（道の 向き）の 半分。ひくく ひろい 肩（ロープや ひもに 見えない）
ARC_H = 0.12       # かべから の 高さ
ARC_SPAN = 1.45    # 天井の まん中から ±この rad（輪に しない。はしは かべへ しずみ、色も かべに なる）


GOAL_FRAC = 0.985
# マーカー（前と 同じ 割合と よこ。よこは 半径の 倍率）
FR_CHECK = (0.35, 0.7)
FR_RBC = [0.05, 0.14, 0.24, 0.36, 0.5, 0.62, 0.74]


# ------------------------------------------------------------------ 道
def _catmull(points, per=PER):
    p = np.array(points, dtype=float)
    ext = np.concatenate([p[:1], p, p[-1:]])
    out = []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
        for k in range(per):
            t = k / per
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                              + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(p[-1])
    return np.array(out)


class Route:
    """道の 長さ s（m）から 中心・前・右・上 を 返す。s < 0 と s > L は まっすぐ のばす"""

    def __init__(self):
        pts = _catmull(CTRL)
        seg = np.linalg.norm(np.diff(pts, axis=0), axis=1)
        self.cum = np.concatenate([[0.0], np.cumsum(seg)])
        self.L = float(self.cum[-1])
        self.pts = pts
        self.t0 = (pts[1] - pts[0]) / np.linalg.norm(pts[1] - pts[0])
        self.t1 = (pts[-1] - pts[-2]) / np.linalg.norm(pts[-1] - pts[-2])

    def center(self, s):
        s = np.atleast_1d(np.asarray(s, dtype=float))
        sc = np.clip(s, 0.0, self.L)
        c = np.stack([np.interp(sc, self.cum, self.pts[:, k]) for k in range(3)], axis=-1)
        c = c + np.where(s[:, None] < 0, s[:, None] * self.t0[None, :], 0.0)
        c = c + np.where(s[:, None] > self.L, (s[:, None] - self.L) * self.t1[None, :], 0.0)
        return c

    def frame(self, s):
        """(中心, 前 t, 右 r, 上 u)。前は ±2 m の 差で なめらかに"""
        s = np.atleast_1d(np.asarray(s, dtype=float))
        c = self.center(s)
        t = self.center(s + 2.0) - self.center(s - 2.0)
        t /= np.linalg.norm(t, axis=1, keepdims=True)
        r = np.stack([t[:, 1], -t[:, 0], np.zeros(len(s))], axis=-1)
        r /= np.linalg.norm(r, axis=1, keepdims=True)
        u = np.cross(r, t)
        return c, t, r, u


def scale_at(s, L):
    """断面の 大きさ：入口（スタートの うしろ）と 出口（ゴールの 先）で せまく なる。道の 0〜L は いつも 1"""
    s = np.asarray(s, dtype=float)
    entry = sstep(-2.5, -6.5, s)
    end = sstep(L + 2.0, L + AHEAD, s)
    return 1.0 - 0.28 * entry - 0.62 * end


def deep_fade(ss, L):
    """ゴールの 先の せまく なる ところで 色を こく（雰囲気画の おく：かべ #EF474A → おくの 輪 #BB273A。黒く しない。まわりの 光で 紫に ならない よう 緑と 青を ひかえる）"""
    k = sstep(L + 1.0, L + AHEAD, np.asarray(ss, dtype=float))[:, None]
    return (1.0 - k) + K.ratio("#B51C2E", "#EF474A")[None, :] * k


def ridge(a):
    """ゆかの すじ（a ＝ ゆかの まん中からの 弧の 長さ m）。0〜1 の 山（まるい 山・せまい 谷）"""
    a = np.asarray(a, dtype=float)
    c = 0.5 + 0.5 * np.cos(2 * math.pi * a / RIDGE_P)
    return spow(c, 0.6) * (1.0 - sstep(RIDGE_FADE[0], RIDGE_FADE[1], np.abs(a)))


def oriented(verts, faces, inward):
    """面の 向きを inward（頂点ごとの 向き）に そろえる（多数決）"""
    v = verts[faces[:, 0]], verts[faces[:, 1]], verts[faces[:, 2]]
    n = np.cross(v[1] - v[0], v[2] - v[0])
    want = inward[faces[:, 0]]
    if float(np.sum(np.einsum("ij,ij->i", n, want))) < 0:
        faces = faces[:, ::-1].copy()
    return faces


# ------------------------------------------------------------------ くだ
def tube_grid(route, ss, thetas, lift=None):
    """s の 列 × theta の 列 の 点（N_s × N_t × 3）と、内向き。lift（N_t）は 中心へ よせる 長さ"""
    c, t, r, u = route.frame(ss)
    f = scale_at(ss, route.L)[:, None]
    rad = np.full((len(ss), len(thetas)), R) * f
    if lift is not None:
        rad = rad - lift[None, :] * f
    X = np.cos(thetas)[None, :] * rad
    Z = np.sin(thetas)[None, :] * rad
    P = c[:, None, :] + r[:, None, :] * X[..., None] + u[:, None, :] * Z[..., None]
    inward = c[:, None, :] - P
    return P, inward, X, Z


def _uv(P, ss):
    arc = np.concatenate([np.zeros((len(ss), 1)), np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2), axis=1)], axis=1)
    return np.stack([arc, np.broadcast_to(ss[:, None], arc.shape)], axis=-1).reshape(-1, 2) / K.TILE_M


def build_floor(route, mat):
    ss = np.arange(-BACK, route.L + AHEAD + 1e-6, FLOOR_DS)
    th = np.linspace(-math.pi / 2 - FLOOR_PHI, -math.pi / 2 + FLOOR_PHI, 57)
    a = R * (th + math.pi / 2)
    rg = ridge(a)
    P, inward, X, Z = tube_grid(route, ss, th, lift=rg * RIDGE_H)
    verts = P.reshape(-1, 3)
    faces = oriented(verts, K.grid_faces(len(ss), len(th)), inward.reshape(-1, 3))
    ob = K.mesh_object("StageFloor", verts, faces, mat)
    K.set_uv(ob, _uv(P, ss))
    # 色：すじの 山は 明るく（雰囲気画 #FD8784）、谷は すこし こく。はし（かべへ 上がる へり）も すこし こく（雰囲気画 手前の 左 #FC7475）
    # 倍率は 1 まで（頂点の 色は 1 で 切れる）。山 ＝ 1、谷と へりを こく。明るさは Godot の tex_tint で 合わせる
    hi = np.ones(3)
    lo = K.ratio("#EC6C6C", "#FD8784")
    k = rg[None, :, None] * np.ones((len(ss), 1, 1))
    tone = lo[None, None, :] + (hi - lo)[None, None, :] * k
    edge = sstep(2.6, 4.6, np.abs(a))[None, :, None]
    tone = tone * (1.0 - edge) + K.ratio("#F06A6C", "#FD8784")[None, None, :] * edge
    tone = tone * deep_fade(ss, route.L)[:, None, :]
    return ob, tone.reshape(-1, 3), np.broadcast_to(rg[None, :], (len(ss), len(th))).reshape(-1)


def ring_centers(L):
    """かべの 輪の かげの 中心（道の 長さ m）。すこし ずらして ならべる"""
    rng = random.Random(31)
    out, s = [], 3.0
    while s < L + AHEAD:
        out.append(s + rng.uniform(-0.8, 0.8))
        s += RING_GAP
    return np.array(out)


def ring_shade(ss, centers):
    """0〜1（1 ＝ 輪の かげの まん中）。上流がわは ゆるく、下流がわは 早く 明るく なる（雰囲気画の 輪の おくの かげ）"""
    d = np.asarray(ss, dtype=float)[:, None] - centers[None, :]
    sig = np.where(d < 0, RING_SIG[0], RING_SIG[1])
    return np.max(np.exp(-(d / sig) ** 2), axis=1)


def build_wall(route, mat, deep_mat, centers):
    ss = np.arange(-BACK, route.L + AHEAD + 1e-6, WALL_DS)
    th = np.linspace(-math.pi / 2 + FLOOR_PHI, 3 * math.pi / 2 - FLOOR_PHI, 49)
    P, inward, X, Z = tube_grid(route, ss, th)
    ns, nt = len(ss), len(th)
    # ゆかとの さかい：ゆかの 点は FLOOR_DS ごと、かべは WALL_DS ごと（2 倍 こまかい）。あいだの かべの 点を ゆかの 辺の
    # まん中に のせる。そろえないと、くだが まがる ところで 2 まいの あいだが 数ミリ あき、はいけいの 色の 細い 線が 見える
    assert abs(FLOOR_DS - 2.0 * WALL_DS) < 1e-9
    odd = np.arange(1, ns - 1, 2)
    for col in (0, nt - 1):
        P[odd, col] = 0.5 * (P[odd - 1, col] + P[odd + 1, col])
    verts = P.reshape(-1, 3)
    faces = oriented(verts, K.grid_faces(ns, nt), inward.reshape(-1, 3))
    ob = K.mesh_object("StageWall", verts, faces, mat)
    K.set_uv(ob, _uv(P, ss))
    # 色：天井ほど 明るく（雰囲気画 よこの かべ #EF474A → 上の まん中 #F75254）。倍率は 1 まで：天井 ＝ 1、よこを こく
    zn = np.clip(np.sin(th), -1.0, 1.0)[None, :] * np.ones((ns, 1))
    top = sstep(0.0, 1.0, zn)[..., None]
    tone = K.ratio("#EF474A", "#F75254")[None, None, :] * (1.0 - top) + np.ones((ns, nt, 3)) * top
    q = verts
    wob = np.sin(q[:, 0] * 0.21 + q[:, 2] * 0.13 + 1.3) * np.sin(q[:, 1] * 0.17 - q[:, 2] * 0.19 + 0.4)
    # 輪の かげ：かべ ぜんたいを まわる ひくい 帯（形は 作らない。食道の 筋肉の 輪に 見えない）。ゆかとの さかいへ うすく
    edge_d = np.minimum(th - th[0], th[-1] - th)
    ring = ring_shade(ss, centers)[:, None, None] * sstep(0.05, 0.55, edge_d)[None, :, None]
    tone = tone * (1.0 - (1.0 - K.ratio(RING_DARK, "#EF474A"))[None, None, :] * ring)
    tone = tone * deep_fade(ss, route.L)[:, None, :]
    tone = tone.reshape(-1, 3) * (1.0 - 0.035 * wob)[:, None]
    # はじめと おわりの ふた（おくの 暗い 赤。くろく しない）
    caps = []
    for s0, sign in ((ss[0], 1.0), (ss[-1], -1.0)):
        c, t, r, u = route.frame([s0])
        f = float(scale_at([s0], route.L)[0])
        ring_t = np.linspace(-math.pi / 2, 3 * math.pi / 2, 64, endpoint=False)
        pts = c[0][None, :] + r[0][None, :] * (np.cos(ring_t) * R * f)[:, None] + u[0][None, :] * (np.sin(ring_t) * R * f)[:, None]
        cv = np.concatenate([pts, c[0][None, :] + t[0][None, :] * (-1.5 * sign)])
        tris = np.array([(j, (j + 1) % 64, 64) for j in range(64)])
        tris = oriented(cv, tris, np.tile(t[0] * sign, (len(cv), 1)))
        caps.append(K.mesh_object(f"cap{len(caps)}", cv, tris, deep_mat))
    cap = K.join_meshes(caps, "EndCaps")   # 当たる：ゴールの 先の おくと スタートの うしろで 船が くだの 外へ 出ない
    # ゴールの 先の 見えない ふた（船だけが 当たる。Godot が 名前で かくす）。せまく なる おくの 輪は 見えるが 入れない
    c, t, r, u = route.frame([route.L + END_STOP])
    ring_t = np.linspace(-math.pi / 2, 3 * math.pi / 2, 48, endpoint=False)
    pts = c[0][None, :] + r[0][None, :] * (np.cos(ring_t) * (R + 0.3))[:, None] + u[0][None, :] * (np.sin(ring_t) * (R + 0.3))[:, None]
    cv = np.concatenate([pts, c[0][None, :]])
    tris = np.array([(j, (j + 1) % 48, 48) for j in range(48)])
    stop = K.mesh_object("ShipOnlyEnd", cv, oriented(cv, tris, np.tile(-t[0], (len(cv), 1))), deep_mat)
    # その すぐ 先に もう 1 まい、ふつうの 当たり（レイヤー 1）だけの ふた。名前の「-colonly」で Godot の 取りこみが
    # 当たりだけに する（見える 面を 作らない）。はさまった ときの もどし（player.gd の _free_step の 線。レイヤー 128 の
    # ShipOnlyEnd は 見ない）が この ふたで とまり、船を せまく なる おくへ 3 m おしこまない
    c, t, r, u = route.frame([route.L + END_STOP + 0.15])
    pts = c[0][None, :] + r[0][None, :] * (np.cos(ring_t) * (R + 0.3))[:, None] + u[0][None, :] * (np.sin(ring_t) * (R + 0.3))[:, None]
    cv = np.concatenate([pts, c[0][None, :]])
    lid = K.mesh_object("EndStop-colonly", cv, oriented(cv, tris, np.tile(-t[0], (len(cv), 1))), deep_mat)
    return ob, tone, cap, stop, lid, (ss, th)


# ------------------------------------------------------------------ かべの 弧・入口と 出口の 輪
ARC_CREST = {}


def arc_mesh(route, s0, mat, name, th0, th1, W=ARC_W, H=ARC_H, nth=29):
    """かべに そう 弧（th0〜th1 の 角度の あいだ。はしは かべへ しずむ）。原点は くだの 中心"""
    c, t, r, u = route.frame([s0])
    c, t, r, u = c[0], t[0], r[0], u[0]
    f = float(scale_at([s0], route.L)[0])
    th = np.linspace(th0, th1, nth)
    x, z = np.cos(th) * R * f, np.sin(th) * R * f
    nx, nz = -np.cos(th), -np.sin(th)      # 内がわ
    full = abs((th1 - th0) - 2 * math.pi) < 1e-6
    if full:
        sink = np.zeros(len(th))
    else:
        e = np.minimum(np.arange(len(th)), np.arange(len(th))[::-1]) / 4.0
        sink = 1.0 - sstep(0.0, 1.0, e)
    prof = np.linspace(0, 2 * math.pi, 10)[:-1]
    sp = np.sin(prof)
    pu = np.cos(prof) * W * np.where(sp > 0, 1.0, 1.25)
    pv = np.where(sp > 0, spow(sp, 0.8) * H, sp * 0.5)
    V, crest = [], []
    for i in range(len(th)):
        lift = pv - sink[i] * (H + 0.3)
        crest.extend((np.clip(sp, 0.0, 1.0) * (1.0 - sink[i])).tolist())
        for j in range(len(prof)):
            V.append(t * pu[j] + r * (x[i] + nx[i] * lift[j]) + u * (z[i] + nz[i] * lift[j]))
    V = np.array(V)
    faces = K.grid_faces(len(th), len(prof), wrap_u=True, wrap_v=full)
    if full:
        V = V[:-len(prof)]
        crest = crest[:-len(prof)]
        faces = K.grid_faces(len(th) - 1, len(prof), wrap_u=True, wrap_v=True)
    core = np.repeat(np.stack([r * x[i] + u * z[i] for i in range(len(V) // len(prof))]), len(prof), axis=0)
    # 外向き（かべの 面から 内へ ふくらむ がわ）
    faces = oriented(V, faces, V - (core + np.repeat(np.stack([r * nx[i] + u * nz[i] for i in range(len(V) // len(prof))]), len(prof), axis=0) * (-0.3)))
    ob = K.mesh_object(name, V + c, faces, mat, location=tuple(c))
    ARC_CREST[name] = np.array(crest)
    return ob


def flat_arc(route, s0, mat, name, th0, th1, W=ARC_W, H=ARC_H, nth=33, nu=9):
    """かべに そう ひくく ひろい 肩（th0〜th1。はしは かべへ しずむ）。うらの ない 1 まいの 面（内がわを むく）。
    返す もの：オブジェクト、頂点ごとの (s, theta)（かべの 色を 合わせる ため）"""
    th = np.linspace(th0, th1, nth)
    us = np.linspace(-W, W, nu)
    e = np.minimum(np.arange(nth), np.arange(nth)[::-1]) / 6.0
    sink = 1.0 - sstep(0.0, 1.0, e)
    V, ST = [], []
    for i in range(nth):
        for uu in us:
            s = s0 + uu
            c, t, r, u = route.frame([s])
            f = float(scale_at([s], route.L)[0])
            lift = H * (0.5 + 0.5 * math.cos(math.pi * uu / W)) * (1.0 - sink[i]) - 0.03
            rad = R * f - lift
            V.append(c[0] + r[0] * math.cos(th[i]) * rad + u[0] * math.sin(th[i]) * rad)
            ST.append((s, th[i]))
    V = np.array(V)
    cen = route.center([s0 + uu for _ in range(nth) for uu in us])
    faces = oriented(V, K.grid_faces(nth, nu), cen - V)
    return K.mesh_object(name, V, faces, mat), np.array(ST)


def wall_sampler(grid, colors):
    """かべの 頂点の 色（ns×nt×3）を (s, theta) で 読む（となりの 4 点で まぜる）"""
    ss, th = grid
    col = colors.reshape(len(ss), len(th), 3)

    def get(s, t):
        s = np.asarray(s, dtype=float)
        t = np.asarray(t, dtype=float)
        fi = np.clip((s - ss[0]) / (ss[1] - ss[0]), 0, len(ss) - 1.001)
        fj = np.clip((t - th[0]) / (th[1] - th[0]), 0, len(th) - 1.001)
        i, j = fi.astype(int), fj.astype(int)
        a, b = (fi - i)[:, None], (fj - j)[:, None]
        return ((1 - a) * (1 - b) * col[i, j] + a * (1 - b) * col[i + 1, j]
                + (1 - a) * b * col[i, j + 1] + a * b * col[i + 1, j + 1])
    return get


# ------------------------------------------------------------------ 流れの 帯
BAND_MATCH = (K.rgb("#C44B52") * np.array([1.25, 1.2, 1.12])) / K.rgb("#F58982")   # かべ（画像の へいきん × tex_tint）÷ 帯の 色


def build_bands(route, mat):
    """かべに ぴったり つく 細長い すじ（長い 辺が 道の 向き）。よこの かべ（船の 目の 高さ 〜 上）に 多く、天井に すこし。
    すじは ほうき星の 形：下流がわの 頭が 明るく、上流へ 長く うすれる（どちらへ ながれて いるか 絵で わかる）。
    ふちと しっぽは かべの 色そのものへ ぼかす（色は あとで かべの 頂点の 色から 決める。前は ふちが かべより こく、切れめに 見えた）。
    返す もの：オブジェクト、頂点ごとの (s, theta, 明るさ 0〜1)、帯の 数"""
    rng = random.Random(17)
    L = route.L
    verts, faces, info = [], [], []
    nl, nw = 15, 5
    placed = []
    s = -2.0
    k = 0
    while s < L + 4.0:
        spots = [(side, rng.uniform(1.0, 1.85)) for side in (-1, 1) if rng.random() < 0.85]
        if rng.random() < 0.5:
            spots.append((rng.choice((-1, 1)), rng.uniform(0.25, 0.8)))
        for side, off in spots:
            th_c = math.pi / 2 + side * off
            s_c = s + rng.uniform(-1.2, 1.2)
            ln = rng.uniform(7.0, 10.0)
            wd = rng.uniform(0.24, 0.32)
            lift = 0.012 + rng.uniform(0.0, 0.008)
            if any(abs(th_c - q[1]) * R < 0.6 and abs(s_c - q[0]) < 0.5 * (ln + q[2]) for q in placed):
                continue                                  # かさならない（かさなると 面が ちらつく）
            placed.append((s_c, th_c, ln))
            V = []
            for x in np.linspace(-0.5, 0.5, nl):
                bright = float(sstep(-0.5, 0.25, x) * (1.0 - sstep(0.4, 0.5, x)))
                half = 0.5 * wd * (0.3 + 0.7 * math.sqrt(bright))
                c, t, r, u = route.frame([s_c + x * ln])
                c, t, r, u = c[0], t[0], r[0], u[0]
                f = float(scale_at([s_c + x * ln], L)[0])
                for w in np.linspace(-1.0, 1.0, nw):
                    th = th_c + w * half / (R * f)
                    rad = R * f - lift * (1.0 - 0.5 * w * w)
                    V.append(c + r * math.cos(th) * rad + u * math.sin(th) * rad)
                    info.append((s_c + x * ln, th, bright * float(1.0 - sstep(0.3, 1.0, abs(w)))))
            V = np.array(V)
            cen = np.array([route.center([s_c])[0]] * len(V))
            faces.append(oriented(V, K.grid_faces(nl, nw), cen - V) + sum(len(v) for v in verts))
            verts.append(V)
            k += 1
        s += rng.uniform(2.6, 3.4)
    ob = K.mesh_object("NC_Bands", np.concatenate(verts), np.concatenate(faces), mat)
    return ob, np.array(info), k


# ------------------------------------------------------------------ つぶ
def build_grains(route, mat, floor_bvh, wall_bvh, avoid):
    """不透明な ひくい ふくらみ（spec 0.7×0.5×0.2）。ゆかだけに 20（かべの 赤に うく 淡い だ円は 穴や あわに 見えた）。光らない・つや なし。
    返す もの：オブジェクト、数"""
    rng = random.Random(23)
    L = route.L
    spots = []
    tries = 0
    while len(spots) < 20 and tries < 4000:
        tries += 1
        s = rng.uniform(6.0, L - 8.0)
        a = rng.choice((-1, 1)) * rng.uniform(0.8, 3.8)
        if all(abs(s - q) > 8.0 or abs(a - qa) > 3.0 for q, qa in spots) and all(abs(s - p) > 5.0 or abs(a - pa) > 2.5 for p, pa in avoid):
            spots.append((s, a))
    objs = []
    for i, (s, a) in enumerate(spots):
        c, t, r, u = route.frame([s])
        th = -math.pi / 2 + a / R
        d = r[0] * math.cos(th) + u[0] * math.sin(th)
        bvh = floor_bvh if abs(a) < R * FLOOR_PHI else wall_bvh
        hit = bvh.ray_cast(Vector(c[0]), Vector(d), 2 * R)
        if hit[0] is None:
            continue
        n = np.array(hit[1])
        if float(n @ (c[0] - np.array(hit[0]))) < 0:
            n = -n
        sz = rng.uniform(0.85, 1.25)
        w, dpt, h = 0.7 * sz, 0.5 * sz, 0.08 * sz
        v, q, tri = K.superellipsoid(16, 8, 0.9, 1.0)
        v = v.copy()
        v[:, 2] = np.where(v[:, 2] < 0, v[:, 2] * 0.2, v[:, 2])   # 平らな うら
        ang = rng.uniform(-0.5, 0.5)                                 # 長い 辺は だいたい 道の 向き
        ex = math.cos(ang) * t[0] + math.sin(ang) * r[0]
        ex = ex - n * (ex @ n)
        ex /= np.linalg.norm(ex)
        ey = np.cross(n, ex)
        pts = np.array(hit[0])[None, :] + (v[:, 0:1] * w * 0.5) * ex + (v[:, 1:2] * dpt * 0.5) * ey + (v[:, 2:3] * h - 0.03) * n
        ob = K.blob_object(f"grain{i}", pts, q, tri, mat)
        # ふちを ゆかの 色へ ぼかす（平らな 淡い 皿に 見えない）。色は join の あとも のこる
        edge = sstep(0.45, 1.0, np.clip(np.hypot(v[:, 0], v[:, 1]), 0.0, 1.0))
        K.set_colors(ob, 1.0 + (K.ratio("#F78384", "#F79593") - 1.0)[None, :] * edge[:, None])
        objs.append(ob)
    return K.join_meshes(objs, "NC_Grains"), len(objs)


# ------------------------------------------------------------------ まとめ
def build():
    import bpy
    route = Route()
    L = route.L
    mats = {k: K.surface_material("Stage" + k.capitalize(), v) for k, v in HEX.items()}
    floor_o, floor_tone, floor_rg = build_floor(route, mats["floor"])
    centers = ring_centers(L)
    wall_o, wall_tone, caps, stop, lid, wall_grid = build_wall(route, mats["wall"], mats["deep"], centers)
    dg = bpy.context.evaluated_depsgraph_get()
    fbvh = BVHTree.FromObject(floor_o, dg)
    wbvh = BVHTree.FromObject(wall_o, dg)

    def on_floor(s, x=0.0, up=0.0):
        c, t, r, u = route.frame([s])
        p = c[0] + r[0] * x
        hit = fbvh.ray_cast(Vector(p), Vector((0, 0, -1)), 30.0)
        z = hit[0].z if hit[0] is not None else p[2] - R
        return (float(p[0]), float(p[1]), float(z + up))

    # かべの 弧：天井を まわる ひくく ひろい 肩。輪の かげ 2 つに 1 つ、その すぐ 下流に。左右に すこし ずらす（輪に しない）。
    # 材質は かべと 同じ（StageWall）で、色も その 場所の かべの 色（はしが かべに とける。前は 弧だけ べつの 色で ひもに 見えた）
    arcs, arc_st = [], {}
    k = 0
    for i, c0 in enumerate(centers):
        if i % ARC_EVERY != 1 or c0 < 5.0 or c0 > GOAL_FRAC * L - 4.0:
            continue
        shift = 0.3 * (1 if k % 2 == 0 else -1)
        o, st = flat_arc(route, c0 + 1.5, mats["wall"], f"NC_Arc_{k:03d}", math.pi / 2 - ARC_SPAN + shift, math.pi / 2 + ARC_SPAN + shift)
        arcs.append(o)
        arc_st[o.name] = st
        k += 1
    entry = arc_mesh(route, -3.5, mats["arc"], "NC_Entry", -math.pi / 2, 3 * math.pi / 2, W=0.9, H=0.7, nth=49)
    exit_ = arc_mesh(route, L + 3.0, mats["arc"], "NC_Exit", -math.pi / 2, 3 * math.pi / 2, W=0.9, H=0.7, nth=49)
    # しんぞうの 入口へ むかって かさなる 輪（雰囲気画の おくの 輪）。ゴールの 先なので とおらない
    deep_rings = [arc_mesh(route, L + d, mats["arc"], f"NC_Deep_{i}", -math.pi / 2, 3 * math.pi / 2, W=0.7, H=0.5, nth=41)
                  for i, d in enumerate((7.0, 10.5, 13.5, 16.0))]

    bands, band_info, nb = build_bands(route, mats["band"])
    rbc_x = [0.3 * (-1) ** i * R for i in range(len(FR_RBC))]
    avoid = [(f * L, x) for f, x in zip(FR_RBC, rbc_x)] + [(0.2 * L, 0.0), (0.55 * L, 0.0), (0.01 * L, 0.0), (0.96 * L, 0.0)]
    grains, ng = build_grains(route, mats["grain"], fbvh, wbvh, avoid)
    objs = [floor_o, wall_o, caps, stop, lid, entry, exit_, bands, grains] + arcs + deep_rings

    # かげの 焼きこみ（弧・つぶの ねもと、ゆかの すじの 谷）
    ao = K.bake_ao([floor_o, wall_o, entry, exit_, grains] + arcs + deep_rings, reach=2.5, rays=12, smooth=2)
    wall_final = wall_tone * K.shade(ao[wall_o.name], K.ratio("#CC2F36", "#EF474A") * 0.95, 1.4)
    K.set_colors(wall_o, wall_final)
    wall_at = wall_sampler(wall_grid, wall_final)
    # ゆかの はし 約 1 m を かべの 色へ まぜる（ゆかと かべの さかいが まっすぐな 折れめに 見えない。雰囲気画は ゆかが かべへ まるく つづく）
    floor_final = floor_tone * K.shade(ao[floor_o.name], (0.8, 0.66, 0.7), 1.2)
    fs = np.arange(-BACK, L + AHEAD + 1e-6, 1.0)
    fth = np.linspace(-math.pi / 2 - FLOOR_PHI, -math.pi / 2 + FLOOR_PHI, 57)
    fa = R * (fth + math.pi / 2)
    seam_th = np.where(fa > 0, wall_grid[1][0], wall_grid[1][-1])        # ゆかの みぎの はし ＝ かべの さいしょの 列
    S2, T2 = np.meshgrid(fs, seam_th, indexing="ij")
    to_wall = wall_at(S2.ravel(), T2.ravel()) * FLOOR_MATCH[None, :]
    w = np.broadcast_to(sstep(SEAM_BLEND[0], SEAM_BLEND[1], np.abs(fa))[None, :], S2.shape).reshape(-1, 1)
    K.set_colors(floor_o, floor_final * (1.0 - w) + to_wall * w)
    for o in arcs:
        st = arc_st[o.name]
        # かべの 色 × 弧の 下流がわの 坂を ほんの すこし こく（光の 向きで 見える 肩の かげを たすける）
        K.set_colors(o, wall_at(st[:, 0], st[:, 1]) * K.shade(ao[o.name], (0.9, 0.85, 0.87), 1.0))
    edge = K.ratio("#CC3A42", "#E45159")
    ring_s = {o.name: d for o, d in zip(deep_rings, (7.0, 10.5, 13.5, 16.0))}
    for o in [entry, exit_] + deep_rings:
        cr = ARC_CREST[o.name]
        tone = edge[None, :] + (1.0 - edge[None, :]) * (cr ** 0.6)[:, None]
        tone = tone * deep_fade([L + ring_s.get(o.name, 0.0)], L)
        K.set_colors(o, tone * K.shade(ao[o.name], (0.8, 0.65, 0.7), 1.0))
    # つぶは かげの 焼きこみを かけない（ねもとが ゆかより こく なり、水玉の ふちに 見えた）。ふちは ゆかの 色（build_grains）
    K.set_colors(caps, np.ones((len(caps.data.vertices), 3)))
    K.set_colors(stop, np.ones((len(stop.data.vertices), 3)))
    K.set_colors(lid, np.ones((len(lid.data.vertices), 3)))
    # 帯：ふちと しっぽは その 場所の かべの 色（帯の 材質で かべと 同じ 色に 見える 倍率）、まん中・頭は 帯の 色
    edge_t = wall_at(band_info[:, 0], band_info[:, 1]) * BAND_MATCH[None, :]
    K.set_colors(bands, edge_t + (1.0 - edge_t) * band_info[:, 2:3])
    print(f"  vessel: L={L:.1f} m, arcs={len(arcs)}, bands={nb}, grains={ng}, {K.triangle_count(objs)} triangles")
    for o in objs:
        print(f"    {o.name}: {K.triangle_count([o])}")

    # マーカー（前と 同じ 割合と よこ。高さは ゆかの BVH から）
    n = max(2, int(L / 8.0))
    for i in range(n + 1):
        c = route.center([L * i / n])[0]
        C.add_empty(f"MK_path_{i:03d}", tuple(float(v) for v in c))     # 前と 同じ くだの 中心
    C.add_empty("MK_player", on_floor(0.01 * L, 0.0, 1.2))
    C.add_empty("MK_goal", on_floor(GOAL_FRAC * L, 0.0, 0.8))
    for i, f in enumerate(FR_CHECK):
        C.add_empty(f"MK_checkpoint_{i + 1}", on_floor(f * L, 0.0, 0.5))
    for i, (f, x) in enumerate(zip(FR_RBC, rbc_x)):
        C.add_empty(f"MK_friend_rbc_{i + 1}", on_floor(f * L, x, 1.0))
    C.add_empty("MK_pickup_heart_item_1", on_floor(0.55 * L, 0.0, 1.0))
    C.add_empty("MK_card_cholesterol", on_floor(0.2 * L, 0.0, 1.0))
    C.add_empty("MK_sign_heart", on_floor(0.96 * L, 0.0, 1.0))
    return objs, route
