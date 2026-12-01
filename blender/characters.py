"""キャラクター（プレイヤー・敵・なかま・アイテム）を Blender で作って GLB に書き出す。

実行: python -m blender.characters   /   blender -b -P blender/characters.py
出力: godot/assets/models/characters/<name>.glb

ぜんぶ「丸い・目がある・色がはっきり」の ローポリ。前は +Y（Godot では -Z）。
キャラデザを描き直したら、ここの関数を書きかえるか、同じ名前の GLB を手作業のモデルで上書きする。
"""
from __future__ import annotations

import math
import random

import bpy
from mathutils import Vector

try:
    from . import akudama as AKUDAMA
    from . import common as C
    from . import mushiba as MUSHIBA
    from . import neuron as NEURON
    from . import pickups as PICKUPS
    from . import flag as FLAG
    from . import food as FOOD
    from . import pod as POD
    from . import pylori as PYLORI
    from . import rbc as RBC
    from . import villus as VILLUS
    from . import virus as VIRUS
    from . import boss_virus as BOSS_VIRUS
    from . import wallcell as WALLCELL
    from . import wbc as WBC
    from . import zendama as ZENDAMA
except ImportError:  # blender -b -P で直接実行したとき
    import os
    import sys
    sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    from blender import akudama as AKUDAMA
    from blender import common as C
    from blender import mushiba as MUSHIBA
    from blender import neuron as NEURON
    from blender import pickups as PICKUPS
    from blender import flag as FLAG
    from blender import food as FOOD
    from blender import pod as POD
    from blender import pylori as PYLORI
    from blender import rbc as RBC
    from blender import villus as VILLUS
    from blender import virus as VIRUS
    from blender import boss_virus as BOSS_VIRUS
    from blender import wallcell as WALLCELL
    from blender import wbc as WBC
    from blender import zendama as ZENDAMA


def curve_tube(name, points, radius, mat, resolution=4, smooth=True, taper=False):
    """点の列に沿った くだ（太さ radius）。ピロリきんの らせんや べん毛に使う。"""
    cu = bpy.data.curves.new(name + "_curve", "CURVE")
    cu.dimensions = "3D"
    sp = cu.splines.new("NURBS")
    sp.points.add(len(points) - 1)
    for i, p in enumerate(points):
        sp.points[i].co = (p[0], p[1], p[2], 1.0)
    sp.use_endpoint_u = True
    sp.order_u = min(4, len(points))
    cu.bevel_depth = radius
    cu.bevel_resolution = resolution
    cu.resolution_u = 8
    cu.use_fill_caps = True
    ob = bpy.data.objects.new(name, cu)
    C.link(ob)
    if taper:
        tp = bpy.data.curves.new(name + "_taper", "CURVE")
        tp.dimensions = "2D"
        ts = tp.splines.new("POLY")
        ts.points.add(1)
        ts.points[0].co = (0, 1.0, 0, 1)
        ts.points[1].co = (1, 0.15, 0, 1)
        tob = bpy.data.objects.new(name + "_taperobj", tp)
        C.link(tob)
        cu.taper_object = tob
    C.set_active(ob)
    bpy.ops.object.convert(target="MESH")
    ob = bpy.context.active_object
    ob.data.materials.append(mat)
    if smooth:
        bpy.ops.object.shade_smooth()
    if taper:
        bpy.data.objects.remove(tob)
    return ob


# ------------------------------------------------------------------ プレイヤー
def build_pod():
    """ミクロごう＋パイロット。絵から 3D 化した 本番の 形は blender/pod.py に ある。"""
    return POD.build_pod()


def build_pico():
    blue = C.material("PicoBlue", (0.72, 0.9, 1.0), 0.4)
    dark = C.material("PicoDark", (0.3, 0.45, 0.6), 0.5)
    yellow = C.material("PodYellow", (1.0, 0.8, 0.25), 0.6)
    body = C.add_sphere("pico_body", 0.5, (0, 0, 0), 24, 16, blue)
    ant = C.add_cylinder("pico_ant", 0.03, 0.35, (0, 0, 0.62), (0, 0, 0), 8, dark)
    ball = C.add_sphere("pico_ball", 0.09, (0, 0, 0.82), 12, 8, yellow)
    parts = [body, ant, ball] + C.eyes("pico", 0.42, 0.08, spacing=0.17, r=0.09, pupil=0.045)
    parts.append(C.smile("pico", 0.47, -0.12, 0.14, thickness=0.025))
    for sx in (-1, 1):
        parts.append(C.add_sphere(f"pico_hand{sx}", 0.1, (sx * 0.55, 0.1, -0.1), 10, 6, dark))
    o = C.join(parts, "pico")
    C.shade_smooth(o, 50)
    return o


# ------------------------------------------------------------------ 敵
def build_mushiba():
    """むしばきん。絵から 3D 化した 本番の 形は blender/mushiba.py に ある。"""
    return MUSHIBA.build_mushiba()


def build_pylori():
    """ピロリきん。絵から 3D 化した 本番の 形は blender/pylori.py に ある。"""
    return PYLORI.build_pylori()


def build_akudama():
    """あくだまきん。絵から 3D 化した 本番の 形は blender/akudama.py に ある。"""
    return AKUDAMA.build_akudama()


def build_virus():
    """かぜウイルス。絵から 3D 化した 本番の 形は blender/virus.py に ある。"""
    return VIRUS.build_virus()


def build_boss_virus():
    """かぜウイルスだいおう。絵から 3D 化した 本番の 形は blender/boss_virus.py に ある（体・トゲ・顔は virus.py と 共通）。"""
    return BOSS_VIRUS.build_boss_virus()


def build_cholesterol():
    yellow = C.material("CholYellow", (0.95, 0.85, 0.35), 0.9)
    body = C.add_ico("cholesterol_body", 0.8, (0, 0, 0), 2, yellow)
    C.displace_noise(body, 0.25, 0.8, 3)
    C.apply_modifiers(body)
    parts = [body]
    for i in range(4):
        a = i * 1.6
        parts.append(C.add_ico(f"chol_lump{i}", 0.35, (math.cos(a) * 0.6, math.sin(a) * 0.6, (i % 2) * 0.4 - 0.2), 1, yellow))
    o = C.join(parts, "cholesterol")
    C.apply_modifiers(o)
    return o


def build_food():
    """たべものの かたまり。絵から 3D 化した 形は blender/food.py（しょくどうの かたまり lump.gd も この GLB）。"""
    return FOOD.build_food()


def build_dust():
    grey = C.material("DustGrey", (0.6, 0.58, 0.55), 1.0)
    body = C.add_ico("dust_body", 0.6, (0, 0, 0), 2, grey)
    C.displace_noise(body, 0.35, 0.5, 5)
    C.apply_modifiers(body)
    parts = [body]
    for i in range(8):
        a = i * 0.8
        parts.append(C.add_cylinder(f"dust_hair{i}", 0.02, 0.5, (math.cos(a) * 0.5, math.sin(a) * 0.5, math.sin(i) * 0.3), (math.radians(60 * i), math.radians(40 * i), 0), 5, grey))
    o = C.join(parts, "dust")
    C.apply_modifiers(o)
    return o


# ------------------------------------------------------------------ なかま
def build_rbc():
    """せっけっきゅう：納品の 3D 用の 絵から 作った 形（blender/rbc.py。記録は docs/art_orders/W2_02_rbc_3D化の結果.md）。"""
    return RBC.build_rbc()


def build_wbc():
    """はっけっきゅう（はいの なかま）。絵から 3D 化した 本番の 形は blender/wbc.py に ある。"""
    return WBC.build_wbc()


def build_zendama():
    """ぜんだまきん。絵から 3D 化した 本番の 形は blender/zendama.py に ある。"""
    return ZENDAMA.build_zendama()


def build_wallcell():
    """い（胃）の かべの さいぼう。絵から 3D 化した 本番の 形は blender/wallcell.py に ある。"""
    return WALLCELL.build_wallcell()


def build_villus():
    """じゅうもう（しょうちょうの とどけ先）。絵から 3D 化した 本番の 形は blender/villus.py に ある。"""
    return VILLUS.build_villus()


# ------------------------------------------------------------------ アイテム
def build_nutrient_a():
    """ビタミン：ほし。絵から 3D 化した 形は blender/pickups.py。"""
    return PICKUPS.build_nutrient_a()


def build_nutrient_b():
    """ブドウとう：ほうせき（8 面体）。blender/pickups.py。"""
    return PICKUPS.build_nutrient_b()


def build_nutrient_c():
    """アミノさん：まめ 2 つ。blender/pickups.py。"""
    return PICKUPS.build_nutrient_c()


def build_heart_item():
    """げんきの つぶ（ハート）。blender/pickups.py。"""
    return PICKUPS.build_heart_item()


def build_checkpoint_flag():
    """チェックポイントの はた（checkpoint.gd）。blender/flag.py。"""
    return FLAG.build_checkpoint_flag()


def build_neuron():
    """しんけいさいぼう：blender/neuron.py（納品の 絵から 作りなおした）。"""
    return NEURON.build_neuron()


BUILDERS = {
    "pod": build_pod,
    "pico": build_pico,
    "mushiba": build_mushiba,
    "pylori": build_pylori,
    "akudama": build_akudama,
    "virus": build_virus,
    "boss_virus": build_boss_virus,
    "cholesterol": build_cholesterol,
    "food": build_food,
    "dust": build_dust,
    "rbc": build_rbc,
    "wbc": build_wbc,
    "zendama": build_zendama,
    "wallcell": build_wallcell,
    "villus": build_villus,
    "nutrient_a": build_nutrient_a,
    "nutrient_b": build_nutrient_b,
    "nutrient_c": build_nutrient_c,
    "heart_item": build_heart_item,
    "checkpoint_flag": build_checkpoint_flag,
    "neuron": build_neuron,
}


def build_all(names=None, save_blend=False):
    names = names or list(BUILDERS.keys())
    for name in names:
        print(f"[characters] {name}")
        C.reset_scene()
        obj = BUILDERS[name]()
        C.export_glb([obj], f"characters/{name}")
        if save_blend:
            C.save_blend(f"char_{name}")


if __name__ == "__main__":
    import sys
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    args = [a for a in argv if not a.startswith("-") and not a.endswith(".py")]
    unknown = [a for a in args if a not in BUILDERS]
    if unknown:
        sys.exit(f"unknown name(s) {unknown}; choices: {', '.join(BUILDERS)}")
    build_all(args or None)
