class_name Checkpoint
extends Area3D
## チェックポイント（はた）。さわると ここから再開できる。

signal activated(cp: Checkpoint)

var active := false
var level: Node = null
## はたを 出さない（ハートが へらない 場面：とおりみち・しょくどう。Level.flags_shown()）。
## さわると だまって もどる 点に なるだけ（ゆかが 無い ときの もどし）
var hidden := false
## ぬの（GLB の FlagCloth か、GLB が 無い ときの 板）と、そのほかの 部品（棒・頭の 玉・台）
var _flag: MeshInstance3D
var _pole: MeshInstance3D
var _parts: Array[MeshInstance3D] = []
## GLB（characters/checkpoint_flag.glb。blender/flag.py）の はたを 使って いる（テストが 見る。false は 前の コードの 棒と 板）
var uses_glb := false
## さわる 前の ぬのは 灰色で、棒の 下の ほうに いる（さわると 緑に なって 上まで あがる。6 さいでも ひと目で わかる ように）
const CLOTH_GREY := Color("#B3B3BF")
const CLOTH_DOWN := 1.0      # さわる 前に ぬのを 下げる 長さ（m）
const CLOTH_RISE := 0.5      # あがる 時間（秒）
const CLOTH_GLOW := 0.35     # とどいた あとの ぬのの 光の 強さ
var _cloth_green := Color("#6FD98A")
## 旗と さおの こさ（0 ＝ 見えない）。カメラが 近づくと うすく する（テストも 見る）
var flag_alpha := 1.0


## 最初の物理フレームで ゆかの高さに合わせる
func _physics_process(_delta: float) -> void:
	ModelLib.snap_to_floor(self, 0.0)
	set_physics_process(false)


## カメラからの きょりで 旗を うすく して 消す（FLAG_FADE_FAR m より 遠いと そのまま、FLAG_HIDE_NEAR m より 近いと 見えない）。
## 道の まん中の 旗を 船が とおりすぎると、うしろの カメラと 船の あいだに 入って、さおが 画面の 上から 下まで 船を よこぎった
## （はじめは 3 m いないで 描かない だけに した。それでは 消える 直前に 大きく うつった）
const FLAG_FADE_FAR := 7.0
const FLAG_HIDE_NEAR := 4.0


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 3.0
	cs.shape = s
	add_child(cs)
	add_to_group("checkpoint")
	if hidden:
		set_process(false)
		return
	var model := ModelLib.instance("characters/checkpoint_flag")
	if model != null:
		add_child(model)
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			_own_materials(m)
			if m.name == "FlagCloth":
				_flag = m
			else:
				_parts.append(m)
		if _flag != null:
			uses_glb = true
			var cm := _flag.get_surface_override_material(0) as StandardMaterial3D
			if cm != null:
				_cloth_green = cm.albedo_color
				cm.albedo_color = Color(CLOTH_GREY, cm.albedo_color.a)
			_flag.position.y -= CLOTH_DOWN
			_pole = _parts[0] if not _parts.is_empty() else null
			return
		model.queue_free()
		_parts.clear()
	# GLB が 無い ときは 前の コードの 棒と 板
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.08
	pm.bottom_radius = 0.1
	pm.height = 3.0
	pole.mesh = pm
	pole.position = Vector3(0, 1.5, 0)
	pole.material_override = ModelLib.flat_material(Color(0.9, 0.9, 0.95))
	add_child(pole)
	_pole = pole
	_parts.append(pole)
	_flag = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.4, 0.9, 0.08)
	_flag.mesh = bm
	_flag.position = Vector3(0.7, 2.5, 0)
	_flag.material_override = ModelLib.flat_material(Color(0.7, 0.7, 0.75))
	add_child(_flag)


## GLB の マテリアルを この はただけの 写しに する（こさと ぬのの 色を はたごとに かえる）
static func _own_materials(m: MeshInstance3D) -> void:
	if m.mesh == null:
		return
	for i in m.mesh.get_surface_count():
		var src := m.mesh.surface_get_material(i)
		if src != null:
			m.set_surface_override_material(i, src.duplicate())


func _materials(m: MeshInstance3D) -> Array[StandardMaterial3D]:
	var out: Array[StandardMaterial3D] = []
	if m.material_override is StandardMaterial3D:
		out.append(m.material_override)
		return out
	if m.mesh != null:
		for i in m.mesh.get_surface_count():
			var sm := m.get_surface_override_material(i) as StandardMaterial3D
			if sm != null:
				out.append(sm)
	return out


static func flag_alpha_at(dist: float) -> float:
	return smoothstep(FLAG_HIDE_NEAR, FLAG_FADE_FAR, dist)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var a := flag_alpha_at(cam.global_position.distance_to(global_position + Vector3.UP * 2.0))
	if not is_equal_approx(a, flag_alpha):
		flag_alpha = a
		_apply_alpha()


func _apply_alpha() -> void:
	var all: Array = _parts.duplicate()
	if _flag != null:
		all.append(_flag)
	for mi in all:
		mi.visible = flag_alpha > 0.01
		for m in _materials(mi):
			m.albedo_color.a = flag_alpha
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if flag_alpha < 0.999 else BaseMaterial3D.TRANSPARENCY_DISABLED


func on_player_touch(_player: Node) -> void:
	if active:
		return
	active = true
	if hidden:
		activated.emit(self)
		return
	if uses_glb:
		# 絵の 緑に して、棒の 上まで あげる。すこしだけ 自分で 光らせる（CLOTH_GLOW）：光らない 緑は、緑の じゅうもうや
		# 赤い かべの 前で くすんで、とどいた ことが 遠くから わかりにくかった（前の 仮の はたは 光る 緑だった。黄色では ない）
		for m in _materials(_flag):
			m.albedo_color = Color(_cloth_green, m.albedo_color.a)
			m.emission_enabled = true
			m.emission = _cloth_green
			m.emission_energy_multiplier = CLOTH_GLOW
		create_tween().tween_property(_flag, "position:y", _flag.position.y + CLOTH_DOWN, CLOTH_RISE).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		# あがりきった ところで ぬのが 1 回 ぽんと ふくらむ（光らせずに「かわった」を 見せる。乱数は 使わない）
		var pop := create_tween()
		pop.tween_interval(CLOTH_RISE * 0.8)
		pop.tween_property(_flag, "scale", Vector3.ONE * 1.25, 0.12).set_trans(Tween.TRANS_SINE)
		pop.tween_property(_flag, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_flag.material_override = ModelLib.flat_material(Color(0.3, 0.9, 0.5), Color(0.2, 0.8, 0.3))
	_apply_alpha()
	Sfx.play("checkpoint")
	activated.emit(self)
