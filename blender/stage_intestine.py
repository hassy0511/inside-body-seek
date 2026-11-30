"""しょうちょう（小腸）の ステージ。blender/stages.py の build_intestine が ここの build() を 呼ぶ。

  python -m blender.stages stage_intestine

目あては 納品の 雰囲気画 mood_intestine.png と 部品の 三面図（art/w3-stages の art/concepts/W3_stages/。
大きさと 色は spec.md の 順3）。取り込みの 記録は docs/art_orders/W3_01_小腸_取り込みの結果.md：
ミクロごうの うしろから 見た、明るい ピンクの ゆかの ひろい くだ。天井から かべを まわって ゆかの はしまで おりる
太い 輪の ひだ（輪状ひだ）が おくへ かさなって アーチに なり、かべの 下には 黄みどりの じゅうもうが びっしり 生えて
「じゅうもうの もり」に なる。ゆかには 水色の ねんえきの つぶ。おくは 赤い ままで、黒い 穴に しない。

記録の 7 章で 決めた こと：
  ・ゆかに 長さの 向きの 土手は 作らない。ひだは 輪の 向き（くだを ぐるりと まく）で、ゆかは よこぎらない。
  ・「もり」は 1 本ずつの じゅうもう（部品 3。かべから じかに 生える）と、顔の ない 小さな 房（部品 1 を 2 m まで に
    ちぢめた もの。土台は 明るく しない）で 作る。大きな ざぶとんと 顔と みどりの 明かりが ある のは とどけ先の
    じゅうもう（キャラクター villus。Godot が MK_deliver_villus_* に 出す）だけ。とどけ先の まわり 3 m には かざりを 置かない。

形は 全部 式から 作る（stage_kit）：
  StageFloor   ゆか（くだの 下の 弧。はしは かべへ まるく 上がる＝雰囲気画の ゆかの へり）。当たる。
  StageWall    かべ（くだの のこり）。当たる。
  EndCaps      はじめと おわりの ふた（おくの 赤 StageDeep）。当たる（船が くだの はしから 外へ 出ない）。
  ShipOnlyCurb もりの 手前の 見えない さく（ゆかの へりの 上り口。船だけが 当たる。Godot が かくして 船だけの レイヤーに する）。
               船が ゆかの へりを のぼって じゅうもうの 中を とおりぬけない（かべぎわでも 船は もりの 手前に 見える）。
  NC_Fold_NNN  輪の ひだ（1 つずつ べつの もの）。天井から かべを おりて ゆかの はしで かべに しずむ。
  NC_Entry     入口の 輪（い（胃）の 出口 ＝ ゆうもんの つづき）。スタートの うしろ。
  NC_Exit      出口の 輪（ゴールの 先。だいちょうへの 入口。くだは その 先で せまく なって 暗い 赤で とじる）
  NC_Villi     1 本ずつの じゅうもう（かべの 下に びっしり）
  NC_Clumps    顔の ない 小さな 房の 指（9 本）、NC_ClumpBase その 土台（こい 緑。とどけ先の 明るい ざぶとんと 見分ける）
  NC_Mucus     ねんえきの つぶ（ゆかに 10 こ）

座標：+Y が おく。道は 前の しょうちょうの 制御点で、よこの ゆれだけ 半分（食道と 同じ。長さと くだりかたは ほぼ 同じ）。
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
# 面の もとの 色。ゆか・かべは 画像（tex_intestine_*.png）の 色に なり、ゲームの 中の 色は Godot 側（stage_db.gd の "look"）で 決まる。
# villus は spec の じゅうもうの 色（W2 の とどけ先と 同じ）。vbase は 房の 土台（とどけ先の 明るい #C7DE6C に しない）。
HEX = {
    "floor": "#FCAEB6", "wall": "#DF7A7C", "fold": "#F48089", "villus": "#A2CD64", "vbase": "#86B44A",
    "mucus": "#9EDCE5", "deep": "#B23A4C",
}

# ------------------------------------------------------------------ 道
# 前の しょうちょうの 制御点。よこの ゆれ（x）だけ 半分（雰囲気画の ゆるい カーブ。記録 4.1）
_CTRL0 = [(0, 0, 0), (0, 30, 0), (18, 55, -2), (-12, 85, -3), (16, 115, -5), (-14, 150, -6), (0, 180, -8), (0, 205, -9)]
CTRL = [(x * 0.5, y, z) for x, y, z in _CTRL0]
BACK = 10.0        # スタートの うしろに のばす 長さ（入口の 輪と ふた）
AHEAD = 12.0       # 道の おわりの さきに のばす 長さ（出口の 輪と とじた おく）

# ------------------------------------------------------------------ くだの 断面（ゆかの まんなか ＝ 中心線から B_DN 下）
A = 7.8            # はば（かたがわ）。spec の 半径 5.5 m の 1.42 倍（食道と 同じ 考え：ゲームの カメラから 雰囲気画の 広さに）
B_UP = 7.4         # 中心線から 天井まで（雰囲気画の 高い アーチ）
B_DN = 4.4         # 中心線から ゆかまで
N_UP, N_DN = 2.1, 3.6   # 角の まるさ（大きいほど 四角。ゆかは 平らに）
FLOOR_PHI = 1.02   # ゆかの 弧（まっすぐ 下 ±この rad）。はしは かべへ まるく 上がる（雰囲気画の ゆかの へり）
PATH_UP = 2.5      # 道の マーカーは ゆかから この 高さ

FOLD_GAP = 6.0     # 輪の ひだの 間かく m（雰囲気画の かさなる アーチ）
FOLD_W = 1.55      # ひだの はば（くだの 長さ むき）の 半分。spec 3.0×0.55×0.35 の 断面を 太く（雰囲気画の 太い 輪）
FOLD_H = 1.45      # かべから の 高さ（天井で）。下へ おりるほど ひくく（かべの 下では 0.4 倍）
FOLD_BACK = 1.6    # かべの 中へ うめる ふかさ

VIL_SEG = 8        # 1 本の じゅうもうの まわりの 分けかた（1 本 88 三角形。6 だと 近くで 角が 見えた）
GOAL_BACK = 6.0    # ゴールは 道の おわりの この m 手前
# とどけ先の まわりを あける：とどけ先の からだ（マーカーから 上へ BODY_H m の じく、半径 BODY_R ＋ いきの ふくらみ）から
# CLEAR m の 中には かざり（じゅうもう・房・ひだ）の 点を 1 つも 置かない。とどけ先の がわの かべは 道に そって
# ±SIDE_CLEAR m の あいだ じゅうもうも 房も 置かない（とどけ先が 赤い かべの 前に 立ち、もりに まぎれない）
BODY_H, BODY_R = 3.6, 1.16 * 1.04
CLEAR = 3.0 + 0.1
SIDE_CLEAR = 7.5
CURB_PHI = 0.72    # 見えない さくの 位置（ゆかの まんなかから この rad。よこ 約 6.2 m、ゆかが 0.65 m 上がった ところ）

# マーカーの 道の 上の 位置（前の しょうちょうと 同じ 割合。よこは m）
FR_CHECK = (0.4, 0.75)
FR_NUTRIENT = [(0.12, -2.2), (0.22, 2.2), (0.33, 0.0), (0.47, 1.9), (0.6, -1.9), (0.72, 0.55)]
FR_DELIVER = [(0.52, -3.3), (0.93, 3.3)]
FR_ENEMY = [(0.3, 1.65), (0.55, -1.65), (0.8, 1.65)]
FR_FRIEND = [(0.18, -0.8), (0.45, 0.8), (0.66, -0.8)]   # ぜんだまきんは 家から 5 m まで うろうろ する。まんなか よりに して かべの もりに 入りこまない ように
FR_HEART = (0.85, 0.0)


# ------------------------------------------------------------------ 道
def _catmull(points, per=18):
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
    """断面の 大きさ：入口（スタートの うしろ）と 出口（ゴールの 先）で せまく なる"""
    s = np.asarray(s, dtype=float)
    entry = 1.0 - sstep(-3.0, -7.5, s)          # 入口の 輪の うしろで 0
    end = sstep(L + 1.0, L + 7.0, s)            # 出口の 輪から 先
    return 1.0 - 0.3 * entry - 0.42 * end


def section(theta):
    """断面の 形（中心からの よこ x、たて z）。theta = -π/2 が ゆかの まんなか"""
    c, s = np.cos(theta), np.sin(theta)
    up = s >= 0
    n = np.where(up, N_UP, N_DN)
    x = A * spow(c, 2.0 / n)
    z = np.where(up, B_UP, B_DN) * spow(s, 2.0 / n)
    return x, z


def floor_lift(x, s):
    """ゆかの ゆるい ふくらみ（まんなかが 少し 高い ＋ 大きな ゆるい うねり。長さの 向きの 土手は 作らない）"""
    x = np.asarray(x, dtype=float)
    mid = np.clip(1.0 - (x / (A * 0.75)) ** 2, 0.0, 1.0)
    wav = 0.12 * np.sin(s * 0.11 + x * 0.35) * np.sin(s * 0.047 - x * 0.21 + 1.1)
    return (0.22 + wav) * mid


def oriented(verts, faces, inward):
    """面の 向きを inward（頂点ごとの 向き）に そろえる（多数決）"""
    v = verts[faces[:, 0]], verts[faces[:, 1]], verts[faces[:, 2]]
    n = np.cross(v[1] - v[0], v[2] - v[0])
    want = inward[faces[:, 0]]
    if float(np.sum(np.einsum("ij,ij->i", n, want))) < 0:
        faces = faces[:, ::-1].copy()
    return faces


# ------------------------------------------------------------------ くだ
def tube_grid(route, ss, thetas, lift=False):
    """s の 列 × theta の 列 の 点（N_s × N_t × 3）と、内向き"""
    c, t, r, u = route.frame(ss)
    f = scale_at(ss, route.L)[:, None]
    x, z = section(thetas)
    X = x[None, :] * f
    Z = z[None, :] * f
    if lift:
        Z = Z + floor_lift(X, ss[:, None]) * f
    P = c[:, None, :] + r[:, None, :] * X[..., None] + u[:, None, :] * Z[..., None]
    inward = c[:, None, :] - P
    return P, inward, X, Z


def build_floor(route, mat):
    ss = np.arange(-BACK, route.L + AHEAD + 1e-6, 1.0)
    th = np.linspace(-math.pi / 2 - FLOOR_PHI, -math.pi / 2 + FLOOR_PHI, 33)
    P, inward, X, Z = tube_grid(route, ss, th, lift=True)
    verts = P.reshape(-1, 3)
    faces = oriented(verts, K.grid_faces(len(ss), len(th)), inward.reshape(-1, 3))
    ob = K.mesh_object("StageFloor", verts, faces, mat)
    arc = np.concatenate([np.zeros((len(ss), 1)), np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2), axis=1)], axis=1)
    K.set_uv(ob, np.stack([arc, np.broadcast_to(ss[:, None], arc.shape)], axis=-1).reshape(-1, 2) / K.TILE_M)
    # 色：まんなかは 明るい ピンク、はし（かべへ 上がる へり）は 少し こく（雰囲気画 #FEB6B8 → へり #FC9FA5〜#F88C94）
    f = scale_at(ss, route.L)[:, None]
    edge = sstep(0.55 * A, 0.9 * A, np.abs(X) / f)[..., None]
    tone = np.ones(X.shape + (3,)) * (1.0 - edge) + K.ratio("#F68A93", "#FEB6B8")[None, None, :] * edge
    q = P.reshape(-1, 3)
    mot = np.sin(q[:, 0] * 0.33 + q[:, 1] * 0.07) * np.sin(q[:, 1] * 0.19 - q[:, 0] * 0.12 + 0.7)
    tone = tone.reshape(-1, 3) * (1.0 - 0.035 * mot)[:, None]
    return ob, tone


def build_wall(route, mat, deep_mat):
    ss = np.arange(-BACK, route.L + AHEAD + 1e-6, 1.0)
    th = np.linspace(-math.pi / 2 + FLOOR_PHI, 3 * math.pi / 2 - FLOOR_PHI, 49)
    P, inward, X, Z = tube_grid(route, ss, th)
    ns, nt = len(ss), len(th)
    verts = P.reshape(-1, 3)
    faces = oriented(verts, K.grid_faces(ns, nt), inward.reshape(-1, 3))
    ob = K.mesh_object("StageWall", verts, faces, mat)
    arc = np.concatenate([np.zeros((ns, 1)), np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2), axis=1)], axis=1)
    K.set_uv(ob, np.stack([arc, np.broadcast_to(ss[:, None], arc.shape)], axis=-1).reshape(-1, 2) / K.TILE_M)
    # 色：天井ほど 少し こく（雰囲気画 よこの かべ #E85B68、アーチの まんなか #E15764）
    zn = np.clip(Z / (B_UP * scale_at(ss, route.L)[:, None]), -1.0, 1.0)
    top = sstep(0.0, 1.0, zn)[..., None]
    tone = np.ones(X.shape + (3,)) * (1.0 - top) + K.ratio("#E15764", "#E85B68")[None, None, :] * top
    q = verts
    wob = np.sin(q[:, 0] * 0.21 + q[:, 2] * 0.13 + 1.3) * np.sin(q[:, 1] * 0.17 - q[:, 2] * 0.19 + 0.4)
    tone = tone.reshape(-1, 3) * (1.0 - 0.04 * wob)[:, None]
    # はじめと おわりの ふた（おくの 赤。くろく しない）
    caps = []
    for s0, sign in ((ss[0], 1.0), (ss[-1], -1.0)):
        c, t, r, u = route.frame([s0])
        f = float(scale_at([s0], route.L)[0])
        ring_t = np.linspace(-math.pi / 2, 3 * math.pi / 2, 64, endpoint=False)
        x, z = section(ring_t)
        pts = c[0][None, :] + r[0][None, :] * (x * f)[:, None] + u[0][None, :] * (z * f)[:, None]
        cv = np.concatenate([pts, c[0][None, :] + t[0][None, :] * (-1.5 * sign)])
        tris = np.array([(j, (j + 1) % 64, 64) for j in range(64)])
        tris = oriented(cv, tris, np.tile(t[0] * sign, (len(cv), 1)))
        caps.append(K.mesh_object(f"cap{len(caps)}", cv, tris, deep_mat))
    cap = K.join_meshes(caps, "EndCaps")   # 当たる：ゴールの 先の おくと スタートの うしろで 船が くだの 外へ 出ない
    return ob, tone, cap


def build_curb(route, mat):
    """もりの 手前の 見えない さく（左右）。ゆかの へりが かべへ 上がりはじめる 所に たてる 帯（ゆかの 0.4 m 下 〜 1.4 m 上）。
    面は くだの まんなかを 向く（Godot の 当たりは 片面）。名前が ShipOnly で はじまる ので、Godot は かくして 船だけが 当たる
    レイヤーに する（カメラ・えいよう・なかまの ゆかさがしには 当たらない）"""
    ss = np.arange(-BACK, route.L + AHEAD + 1e-6, 1.0)
    parts = []
    for sd in (-1.0, 1.0):
        th = np.array([-math.pi / 2 + sd * CURB_PHI])
        P, inward, X, Z = tube_grid(route, ss, th, lift=True)
        P = P[:, 0, :]
        c, t, r, u = route.frame(ss)
        V = np.concatenate([P - u * 0.4, P + u * 1.4])
        n = len(ss)
        faces = np.array([(i, i + 1, n + i + 1, n + i) for i in range(n - 1)])
        want = np.concatenate([-r * sd, -r * sd])
        parts.append(K.mesh_object(f"curb{int(sd)}", V, oriented(V, faces, want), mat))
    return K.join_meshes(parts, "ShipOnlyCurb")


# ------------------------------------------------------------------ 輪の ひだ
FOLD_CREST = {}   # ひだの 名前 → 頂点ごとの「てっぺん らしさ」


def fold_mesh(route, s0, mat, name, th_pad=0.05, fat=1.0, height=1.0):
    """かべに そう 輪の ひだ（天井から かべを おりて ゆかの はしで かべに しずむ）。原点は くだの 中心"""
    c, t, r, u = route.frame([s0])
    c, t, r, u = c[0], t[0], r[0], u[0]
    f = float(scale_at([s0], route.L)[0])
    th = np.linspace(-math.pi / 2 + FLOOR_PHI + th_pad, 3 * math.pi / 2 - FLOOR_PHI - th_pad, 33)
    x, z = section(th)
    x, z = x * f, z * f
    dx, dz = np.gradient(x), np.gradient(z)
    nl = np.hypot(dx, dz)
    nx, nz = -dz / nl, dx / nl          # 曲線の 左 ＝ 内がわ（反時計回り）
    e = np.minimum(np.arange(len(th)), np.arange(len(th))[::-1]) / 5.0
    sink = 1.0 - sstep(0.0, 1.0, e)     # はしは かべへ しずめる（まるい おわり）
    prof = np.linspace(0, 2 * math.pi, 10)[:-1]
    W, H = FOLD_W * fat, FOLD_H * fat * height
    # 断面：まるい 山（cos^0.8）。かべの 中の がわは ひろく（すきまが 見えない）
    sp = np.sin(prof)
    pu = np.cos(prof) * W * np.where(sp > 0, 1.0, 1.2)
    pv = np.where(sp > 0, spow(sp, 0.8) * H, sp * FOLD_BACK)
    V, crest = [], []
    for i in range(len(th)):
        # 下へ おりるほど ひくく（よこの かべ ＝ カメラの 高さでは 約 0.45 倍、かべの 下では 0.3 倍）。
        # かべぎわを 走る 船の うしろの カメラが ひだの 中に 入らない ように（天井の アーチが 太い ＝ 雰囲気画）
        hf = 0.3 + 0.7 * float(sstep(-0.05, 0.6, z[i] / (B_UP * f)))
        lift = np.where(pv > 0, pv * hf, pv) - sink[i] * (H + 0.4)
        crest.extend((np.clip(sp, 0.0, 1.0) * (1.0 - sink[i])).tolist())
        for j in range(len(prof)):
            V.append(t * pu[j] + r * (x[i] + nx[i] * lift[j]) + u * (z[i] + nz[i] * lift[j]))
    V = np.array(V)
    faces = K.grid_faces(len(th), len(prof), wrap_u=True)
    core = []
    for i in range(len(th)):
        core.extend([r * (x[i] + nx[i] * H * 0.15) + u * (z[i] + nz[i] * H * 0.15)] * len(prof))
    faces = oriented(V, faces, V - np.array(core))
    ob = K.mesh_object(name, V + c, faces, mat, location=tuple(c))
    FOLD_CREST[name] = np.array(crest)
    return ob


# ------------------------------------------------------------------ じゅうもう（1 本）
def _villus_profile(h, rad, collar=True):
    """回転体の 断面（z, 半径）。根もとは かべの 中へ しずむ。先は まるい（雰囲気画の ふとい 指）。
    collar ＝ 根もとを 少し ふくらませる（1 本ずつ かべから 生える もの）"""
    rows = [(-0.45, rad * 1.0)]
    rows += [(0.05, rad * (1.12 if collar else 0.95))]
    rows += [(h - rad * 1.0, rad * 0.98)]
    # 先は 半球（輪 3 つ）。前は 輪 2 つで、近くで 見ると 先が とがって 見えた（まん中の 輪を やめて 三角形の 数は 同じ）
    for a in (25, 52, 76):
        ang = math.radians(a)
        rows.append((h - rad * 1.0 + math.sin(ang) * rad * 0.98, math.cos(ang) * rad * 0.98))
    return rows


def villus_geom(base, axis, h, rad, side, seg=VIL_SEG, collar=True):
    """1 本の じゅうもうの 点・面・高さの 割合（0 ＝ 根もと、1 ＝ 先）。axis ＝ のびる 向き"""
    axis = axis / np.linalg.norm(axis)
    e1 = np.cross(axis, side)
    if np.linalg.norm(e1) < 1e-6:
        e1 = np.cross(axis, [1.0, 0.0, 0.0])
    e1 /= np.linalg.norm(e1)
    e2 = np.cross(axis, e1)
    rows = _villus_profile(h, rad, collar)
    ang = np.arange(seg) * 2 * math.pi / seg
    V, hgt = [], []
    for z, r in rows:
        for a in ang:
            V.append(base + axis * z + (math.cos(a) * e1 + math.sin(a) * e2) * r)
            hgt.append(max(z, 0.0) / h)
    V.append(base + axis * (h - rad * 0.02))
    hgt.append(1.0)
    V = np.array(V)
    nr = len(rows)
    quads = K.grid_faces(nr, seg, wrap_u=True)
    tip = len(V) - 1
    tris = np.array([((nr - 1) * seg + k, (nr - 1) * seg + (k + 1) % seg, tip) for k in range(seg)])
    # 外向き（じくから 外）
    core = base[None, :] + np.outer(np.clip((V - base) @ axis, -1.0, h), axis)
    out = V - core
    out[tip] = axis
    quads = oriented(V, quads, out)
    tris = oriented(V, tris, out)
    is_collar = np.zeros(len(V), dtype=bool)
    if collar:
        is_collar[seg:2 * seg] = True
    return V, quads, tris, np.array(hgt), is_collar


def _mesh_from_parts(name, parts, mat):
    """(点, 四角, 三角) の 列を 1 つの オブジェクトに（点の 番号を ずらして つなぐ）"""
    import bpy
    verts, polys, base = [], [], 0
    for v, q, t in parts:
        verts.append(v)
        polys.extend((q + base).tolist())
        polys.extend((t + base).tolist())
        base += len(v)
    verts = np.concatenate(verts)
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(p) for p in verts], [], [tuple(p) for p in polys])
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), dtype=bool))
    me.update()
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    C.link(ob)
    return ob


def wall_point(route, s, theta):
    """かべの 上の 点と 内向きの 法線（断面の 2D 法線から）"""
    c, t, r, u = route.frame([s])
    c, t, r, u = c[0], t[0], r[0], u[0]
    f = float(scale_at([s], route.L)[0])
    x, z = section(np.array([theta - 0.01, theta, theta + 0.01]))
    x, z = x * f, z * f
    dx, dz = x[2] - x[0], z[2] - z[0]
    nl = math.hypot(dx, dz)
    nx, nz = -dz / nl, dx / nl
    p = c + r * x[1] + u * z[1]
    n = r * nx + u * nz
    return p, n, t


def body_gap(points, keep_out):
    """点の 列と とどけ先の からだ（たての じく ＋ 半径 BODY_R）との いちばん 近い きょり（m）"""
    points = np.atleast_2d(np.asarray(points, dtype=float))
    best = 1e9
    for m in keep_out:
        a = np.asarray(m, dtype=float)
        h = np.clip(points[:, 2] - a[2], 0.0, BODY_H)
        q = a[None, :] + np.stack([np.zeros(len(points)), np.zeros(len(points)), h], axis=-1)
        best = min(best, float(np.linalg.norm(points - q, axis=1).min()) - BODY_R)
    return best


def build_forest(route, mats, folds_s, keep_out, floor_bvh, deliver):
    """かべの 下の じゅうもうの もり（1 本ずつ）と、顔の ない 小さな 房"""
    rng = random.Random(41)
    L = route.L
    villi, v_hgt, v_col, v_tint = [], [], [], []

    def far_from_deliver(points):
        return body_gap(points, keep_out) >= CLEAR

    def side_clear(s_, sd):
        """とどけ先の がわの かべで、道に そって とどけ先から SIDE_CLEAR m の 中か"""
        return all(not (abs(s_ - ds) < SIDE_CLEAR and sd * dx > 0) for ds, dx in deliver)

    # 房の 場所（左右 交互、約 15 m ごと）。房の まわり 1.2 m には 1 本の じゅうもうを 置かない
    clump_at = []
    s = 9.0
    side = -1
    while s < L - GOAL_BACK - 4.0:
        clump_at.append((s + rng.uniform(-2.0, 2.0), side))
        side = -side
        s += 7.5
    clumps = []
    for s0, sd in clump_at:
        # ひだの ねもとに かさならない ように ずらしてから 場所を 決める（前は 決めた あとで ずらして いて、房は うごかなかった）
        if any(abs(s0 - fs) < 1.4 for fs in folds_s):
            s0 += 1.6
        if not side_clear(s0, sd):
            continue
        th = -math.pi / 2 + sd * (FLOOR_PHI - 0.16)      # ゆかの へりの 少し 内がわ
        p, n, t = wall_point(route, s0, th)
        hit = floor_bvh.ray_cast(Vector(p + np.array([0, 0, 2.0])), Vector((0, 0, -1)), 10.0)
        if hit[0] is None:
            continue
        base = np.array(hit[0]) - np.array([0, 0, 0.12])
        # 房の 外がわ（土台 1.05、指が 外へ ひらいて 約 1.3 m、高さ 2 m）の 点で はかる
        t_ = t / np.linalg.norm(t)
        rr_ = np.cross(t_, [0.0, 0.0, 1.0])
        ring = [base + (math.cos(a) * t_ + math.sin(a) * rr_) * 1.35 + np.array([0.0, 0.0, z]) for a in np.arange(8) * math.pi / 4 for z in (0.0, 1.0, 2.0)]
        if not far_from_deliver(np.array(ring)):
            continue
        clumps.append((s0, sd, base, t))

    # 1 本の じゅうもう：かべの 下の 帯（ゆかの へりの すぐ 上 〜 かべの まんなかの 少し 下）に 3 列。
    # ふとく（半径 0.36〜0.46）して となりと かさなり、すきまの ない「もり」に 見える ように する。
    ROWS = ((0.0, 1.0, 1.0), (0.22, 0.85, 0.95), (0.46, 0.7, 0.9))    # (かべを 上がる 角, 高さの 倍率, 太さの 倍率)
    s = 2.0
    while s < L + 3.0:
        for sd in (-1, 1):
            for row, (dth, hk, rk) in enumerate(ROWS):
                ss_ = s + rng.uniform(-0.4, 0.4) + row * 0.45
                lo = FLOOR_PHI + 0.04 + dth
                th_off = rng.uniform(lo, lo + 0.2)
                th = -math.pi / 2 + th_off if sd > 0 else -math.pi / 2 - th_off
                if any(abs(ss_ - fs) < FOLD_W * 0.7 for fs in folds_s):
                    continue
                if any(abs(ss_ - cs) < 1.6 and cd == sd for cs, cd, _b, _t in clumps) and row < 2:
                    continue
                if not side_clear(ss_, sd):
                    continue
                p, n, t = wall_point(route, ss_, th)
                up = np.array([0.0, 0.0, 1.0])
                # かべから 少しだけ 内へ（かべぎわを 走る 船の 上に かぶさらない）
                # 前の 列は 道の 向きに あまり かたむけない（近くで 見ると 刃の ように 見えた）
                lean = 0.07 if row == 0 else 0.15
                ax = n * (0.24 - 0.09 * row) + up * 0.9 + t * rng.uniform(-lean, lean)
                h = rng.uniform(1.35, 2.15) * hk
                rad = rng.uniform(0.36, 0.46) * rk
                base = p - n * 0.05
                V, q, tr, hg, col = villus_geom(base, ax, h, rad, t)
                if not far_from_deliver(V):
                    continue
                villi.append((V, q, tr))
                v_hgt.append(hg)
                v_col.append(col)
                v_tint.append(np.full(len(V), rng.uniform(0.92, 1.07)))
        s += rng.uniform(0.95, 1.2)
    vil = _mesh_from_parts("NC_Villi", villi, mats["villus"])

    # 房：土台（こい 緑の ひくい ざぶとん）＋ 指 9 本（まん中 1 ＋ まわり 8。外へ ひらく）。高さ 2 m まで
    fingers, f_hgt, f_tint, bases = [], [], [], []
    for k, (s0, sd, base, t) in enumerate(clumps):
        up = np.array([0.0, 0.0, 1.0])
        t = t / np.linalg.norm(t)
        rr = np.cross(t, up)
        sc = rng.uniform(0.85, 1.0)
        # 土台
        v, qd, tri = K.superellipsoid(16, 8, 0.8, 0.6)
        v = v.copy()
        v[:, 2] = np.where(v[:, 2] < 0, v[:, 2] * 0.3, v[:, 2])
        R0 = 1.05 * sc
        pts = base[None, :] + (v[:, 0:1] * R0) * t + (v[:, 1:2] * R0) * rr + (v[:, 2:3] * 0.28 * sc + 0.1) * up
        bases.append((pts, qd, tri))
        # 指 9 本（まん中 1 ＋ まわり 8。部品 1 の 真上の ならび）。まわりは 外へ ひらき、高さは まちまち
        hs = (1.5, 1.2, 1.4, 1.1, 1.55, 1.25, 1.35, 1.15)
        ring = [(0.0, 0.0, 1.95, 0.34)] + [(math.cos(a), math.sin(a), hh, 0.3) for a, hh in
                                           zip(np.arange(8) * math.pi / 4 + rng.uniform(0, 1), hs)]
        for cx, cy, hh, rad in ring:
            off = (cx * t + cy * rr) * 0.6 * sc
            root = base + off + up * 0.15
            ax = up + (cx * t + cy * rr) * 0.25
            V, q, tr, hg, _c = villus_geom(root, ax, hh * sc, rad * sc, t, collar=False)
            if not far_from_deliver(V):
                continue
            fingers.append((V, q, tr))
            f_hgt.append(hg)
            # 房の 指は 1 本の じゅうもうより 1 だん こく（とどけ先の 明るい 黄みどりと 見分ける）
            f_tint.append(np.full(len(V), (0.92 if cx == 0 and cy == 0 else 1.0) * 0.9 * rng.uniform(0.95, 1.05)))
    fing = _mesh_from_parts("NC_Clumps", fingers, mats["villus"])
    cbase = _mesh_from_parts("NC_ClumpBase", bases, mats["vbase"])
    info = dict(villi=len(villi), clumps=len(clumps))
    return vil, (np.concatenate(v_hgt), np.concatenate(v_col), np.concatenate(v_tint)), fing, (np.concatenate(f_hgt), np.concatenate(f_tint)), cbase, info


# ------------------------------------------------------------------ ねんえきの つぶ
def build_mucus(route, mat, floor_bvh, avoid):
    rng = random.Random(23)
    spots = []
    tries = 0
    while len(spots) < 10 and tries < 2000:
        tries += 1
        s = rng.uniform(10.0, route.L - 14.0)
        x = rng.choice((-1, 1)) * rng.uniform(1.6, 4.6)
        if all(abs(s - q) > 14.0 for q, _ in spots) and all(abs(s - a) > 4.0 or abs(x - ax) > 2.6 for a, ax in avoid):
            spots.append((s, x))
    objs = []
    for i, (s, x) in enumerate(spots):
        c, t, r, u = route.frame([s])
        p = c[0] + r[0] * x
        hit = floor_bvh.ray_cast(Vector(p), Vector((0, 0, -1)), 20.0)
        if hit[0] is None:
            continue
        n = np.array(hit[1])
        sz = rng.uniform(0.85, 1.2)
        w, dpt, h = 0.9 * 1.5 * sz, 0.6 * 1.5 * sz, 0.28 * 1.5 * sz   # 少し もりあがった つぶ（平らだと 水たまりや 氷に 見えた）
        v, q, tri = K.superellipsoid(16, 8, 0.9, 1.0)
        v = v.copy()
        v[:, 2] = np.where(v[:, 2] < 0, v[:, 2] * 0.15, v[:, 2])   # 平らな うら
        ang = rng.uniform(0, math.pi)
        ex = math.cos(ang) * t[0] + math.sin(ang) * r[0]
        ex = ex - n * (ex @ n)
        ex /= np.linalg.norm(ex)
        ey = np.cross(n, ex)
        pts = np.array(hit[0])[None, :] + (v[:, 0:1] * w * 0.5) * ex + (v[:, 1:2] * dpt * 0.5) * ey + (v[:, 2:3] * h - 0.04) * n
        objs.append(K.blob_object(f"drop{i}", pts, q, tri, mat))
    return K.join_meshes(objs, "NC_Mucus")


# ------------------------------------------------------------------ まとめ
def build():
    import bpy
    route = Route()
    L = route.L
    mats = {k: K.surface_material("Stage" + k.capitalize(), v) for k, v in HEX.items()}
    floor_o, floor_tone = build_floor(route, mats["floor"])
    wall_o, wall_tone, caps = build_wall(route, mats["wall"], mats["deep"])
    fbvh = BVHTree.FromObject(floor_o, bpy.context.evaluated_depsgraph_get())

    def on_floor(s, x=0.0, up=0.0):
        c, t, r, u = route.frame([s])
        p = c[0] + r[0] * x
        hit = fbvh.ray_cast(Vector(p), Vector((0, 0, -1)), 30.0)
        z = hit[0].z if hit[0] is not None else p[2] - B_DN
        return (float(p[0]), float(p[1]), float(z + up))

    goal_s = L - GOAL_BACK
    deliver = [(f * L, x) for f, x in FR_DELIVER]
    keep_out = [np.array(on_floor(s, x)) for s, x in deliver]

    # 輪の ひだ（とどけ先の そばは あける：ひだの 点が とどけ先の からだから CLEAR m より 近い ひだは 置かない）
    folds, folds_s = [], []
    s = 5.0
    k = 0
    while s < goal_s - 3.0:
        nm = f"NC_Fold_{k:03d}"
        fo = fold_mesh(route, s, mats["fold"], nm, height=1.0 + 0.12 * math.sin(k * 1.7))
        if body_gap(np.array([tuple(v.co) for v in fo.data.vertices]) + np.array(fo.location), keep_out) >= CLEAR:
            folds.append(fo)
            folds_s.append(s)
            k += 1
        else:
            me = fo.data
            bpy.data.objects.remove(fo)
            bpy.data.meshes.remove(me)
            FOLD_CREST.pop(nm, None)
        s += FOLD_GAP
    entry = fold_mesh(route, -4.6, mats["fold"], "NC_Entry", th_pad=-0.3, fat=1.5)
    exit_ = fold_mesh(route, L + 2.0, mats["fold"], "NC_Exit", th_pad=-0.3, fat=1.4)
    vil, (v_h, v_c, v_t), fing, (f_h, f_t), cbase, info = build_forest(route, mats, folds_s, keep_out, fbvh, deliver)
    mucus = build_mucus(route, mats["mucus"], fbvh, [(f * L, x) for f, x in FR_NUTRIENT] + deliver)
    curb = build_curb(route, mats["deep"])
    objs = [floor_o, wall_o, caps, curb, mucus, entry, exit_, vil, fing, cbase] + folds

    # かげの 焼きこみ（ひだの ねもと、ゆかの へり、じゅうもうの ねもと）
    ao = K.bake_ao([floor_o, wall_o, entry, exit_, vil, fing, cbase] + folds, reach=3.0, rays=12, smooth=2)
    K.set_colors(floor_o, floor_tone * K.shade(ao[floor_o.name], (0.66, 0.5, 0.55), 1.2))
    K.set_colors(wall_o, wall_tone * K.shade(ao[wall_o.name], (0.8, 0.64, 0.7), 1.2))   # かべの 下の もりの かげは うすく（雰囲気画の かべは 明るい）
    edge = K.ratio("#C84452", "#F48089")
    for o in folds + [entry, exit_]:
        cr = FOLD_CREST[o.name]
        tone = edge[None, :] + (1.0 - edge[None, :]) * (cr ** 0.6)[:, None]
        K.set_colors(o, tone * K.shade(ao[o.name], (0.75, 0.55, 0.6), 1.0))
    # じゅうもう：根もとは こく（#86B44A）、先は 少し 明るい。1 本ずつ 少し ちがう
    dark = K.ratio("#6F9C3C", "#A2CD64")
    hi = K.ratio("#CDE68A", "#A2CD64")
    hv = np.clip(v_h, 0.0, 1.0)[:, None]
    tone = dark[None, :] + (1.0 - dark[None, :]) * sstep(0.0, 0.55, hv)
    tone = tone + (hi[None, :] - 1.0) * sstep(0.75, 1.0, hv)
    tone = np.where(v_c[:, None], dark[None, :] * 1.02, tone) * v_t[:, None]
    K.set_colors(vil, tone * K.shade(ao[vil.name], (0.62, 0.62, 0.6), 1.0))
    hf = np.clip(f_h, 0.0, 1.0)[:, None]
    tone = dark[None, :] + (1.0 - dark[None, :]) * sstep(0.0, 0.6, hf)
    tone = (tone + (hi[None, :] - 1.0) * sstep(0.75, 1.0, hf)) * f_t[:, None]
    K.set_colors(fing, tone * K.shade(ao[fing.name], (0.6, 0.6, 0.58), 1.0))
    K.set_colors(cbase, K.shade(ao[cbase.name], (0.7, 0.7, 0.68), 1.0))
    K.set_colors(caps, np.ones((len(caps.data.vertices), 3)))
    K.set_colors(curb, np.ones((len(curb.data.vertices), 3)))
    K.set_colors(mucus, np.ones((len(mucus.data.vertices), 3)))
    print(f"  intestine: L={L:.1f} m, folds={len(folds)}, villi={info['villi']}, clumps={info['clumps']}, {K.triangle_count(objs)} triangles")
    for o in objs:
        print(f"    {o.name}: {K.triangle_count([o])}")

    # マーカー（高さは ゆかの BVH から）
    n = max(2, int(L / 8.0))
    for i in range(n + 1):
        C.add_empty(f"MK_path_{i:03d}", on_floor(L * i / n, 0.0, PATH_UP))
    C.add_empty("MK_player", on_floor(0.01 * L, 0.0, 1.2))
    C.add_empty("MK_goal", on_floor(goal_s, 0.0, 0.8))
    for i, f in enumerate(FR_CHECK):
        C.add_empty(f"MK_checkpoint_{i + 1}", on_floor(f * L, 0.0, 0.5))
    for i, (f, x) in enumerate(FR_NUTRIENT):
        C.add_empty(f"MK_pickup_nutrient_{i % 3}_{i + 1}", on_floor(f * L, x, 1.0))
    for i, (s, x) in enumerate(deliver):
        C.add_empty(f"MK_deliver_villus_{i + 1}", on_floor(s, x, 0.2))
    for i, (f, x) in enumerate(FR_ENEMY):
        C.add_empty(f"MK_enemy_akudama_{i + 1}", on_floor(f * L, x, 1.0))
    for i, (f, x) in enumerate(FR_FRIEND):
        C.add_empty(f"MK_friend_zendama_{i + 1}", on_floor(f * L, x, 1.0))
    C.add_empty("MK_pickup_heart_item_1", on_floor(FR_HEART[0] * L, FR_HEART[1], 1.0))
    return objs
