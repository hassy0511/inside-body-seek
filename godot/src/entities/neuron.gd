class_name Neuron
extends Area3D
## しんけいさいぼう。ひかる／さわる。
## モデル（blender/neuron.py）は 枝 6 本が 顔の 面に ならぶ ひらたい 形。上から 見ると 線に なるので、
## 親の Stand が いつも 顔を カメラへ 向け、カメラが 高い ほど うしろへ かたむく（俯瞰では 顔と 枝を 上へ 見せる。
## ふだんの うしろ上の カメラでは ほぼ 立った まま）。まわるのは 足（原点）の まわり。
## ひかって いる あいだは 体（マテリアル NeuronBody の 面）が その しんけいの 色に なり、うれしい 顔に なる。
## 中に 船だけが 当たる 円柱（NeuronSolid。うごかない なかまの FriendSolid と 同じ 層・同じ グループ）が あり、
## 船は しんけいの 中に もぐらず まわりを すべる（体は いつも カメラを 向くので、もぐると 船が 体の うしろに かくれた）。

signal touched(n: Neuron)

var index := 0
var level: Node = null
var model: Node3D
var _lit := 0.0
var _glow: OmniLight3D
var _color := Color(0.9, 0.85, 1.0)
var _touch_cd := 0.0
## さわったと数えるのは「あらためて入ってきた」とき。乗りっぱなしでは数えない
var armed := true
var _stay_t := 0.0
## 向きと かたむきの 親（モデルの 親。足もとの 輪・当たり・明かりは まわさない）
var stand: Node3D
var _yaw := 0.0
var _lean := 0.0
var _faced := false
var _happy := 0.0
var _body_mesh: MeshInstance3D
var _body_surface := -1
var _lit_mat: StandardMaterial3D

## かたむき：カメラを 見上げる 角（体の 中心から）が LEAN_FROM を こえた ぶんの LEAN_K 倍、LEAN_MAX まで
const LEAN_FROM := deg_to_rad(10.0)
const LEAN_K := 0.8
const LEAN_MAX := deg_to_rad(48.0)
const HEAD_Y := 1.47          # 体の 球の 中心の 高さ（モデル）
const FOOT_R := 0.223         # 足（軸の 下の 玉）の 半径 ＝ その 中心の 高さ。たおれる ときは ここの まわり
const TURN_RATE := 5.0        # 向きが カメラへ 近づく はやさ（1/秒）
const LEAN_RATE := 4.0
const LIT_TINT := 1.0         # ひかった とき 体の 色を その しんけいの 色へ よせる 割合（1 ＝ その 色 そのもの）
const LIT_DARK := 0.8         # ひかった ときの 体の 色の 明るさ（光と きりで 白っぽく ならない ように すこし こく）
const LIT_EMIT := 0.5         # ひかった ときの 体の 光の 強さ（つよいと 赤の R が 切れて ピンクに 見えた。前は 0.9）
## 中の 当たり（船だけ）：たての 円柱。船（当たり 0.55 m）の まんなかは 軸から 1.55 m より 近づかない。
## さわった ことに なる のは 2 m ほど（当たりの 球 1.6 m ＋ 船の 0.7 m）なので、ぶつかる 前に さわれる
const SOLID_R := 1.0
const SOLID_H := 3.0
const HAPPY_TAIL := 0.4       # ひかり おわって から うれしい 顔で いる 秒
## 俯瞰（見本を 見せる あいだ）は 遠くから 見るので、背のびして 大きく なる（ひかった ときの ふくらみとは 別）。
## 2 倍で 画面の 高さ 70 px いじょう（1.3 倍の ときは 40 px ほどで、顔が 10 px しか なかった）
const SHOW_SCALE := 2.0
const SHOW_RATE := 3.0
const SHOW_LIFT := 0.05       # 1 倍 ふえる ごとに 浮かす m
var show_scale := SHOW_SCALE   # 俯瞰の 背のび（作業用の 場面が 大きさを くらべる とき 書きかえる）
var _show := 1.0

const PALETTE := [Color(1.0, 0.4, 0.4), Color(1.0, 0.85, 0.3), Color(0.4, 0.9, 0.5), Color(0.4, 0.7, 1.0), Color(0.9, 0.5, 1.0), Color(1.0, 0.6, 0.3)]


## 最初の物理フレームで ゆかの高さに合わせる
func _physics_process(_delta: float) -> void:
	ModelLib.snap_to_floor(self, 0.0)
	set_physics_process(false)


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 1.6
	cs.shape = s
	cs.position = Vector3(0, 1.0, 0)
	add_child(cs)
	_color = PALETTE[index % PALETTE.size()]
	_make_solid()
	model = ModelLib.character("neuron", 1.6)
	stand = Node3D.new()
	stand.name = "Stand"
	add_child(stand)
	stand.add_child(model)
	_find_body_surface()
	_glow = OmniLight3D.new()
	_glow.light_color = _color
	_glow.light_energy = 0.0
	_glow.omni_range = 9.0
	_glow.position = Vector3(0, 2.5, 0)
	add_child(_glow)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.6
	tm.outer_radius = 2.0
	ring.mesh = tm
	ring.position = Vector3(0, 0.1, 0)
	ring.material_override = ModelLib.flat_material(_color, _color * 0.6, 0.8)
	add_child(ring)
	add_to_group("neuron")


func _process(delta: float) -> void:
	_touch_cd = maxf(_touch_cd - delta, 0.0)
	_stay_t += delta
	if _stay_t > 0.25:
		armed = true  # はなれたので、つぎに入ってきたら数える
	if _lit > 0.0:
		_lit -= delta
		_glow.light_energy = 3.0 * clampf(_lit / 0.5, 0.0, 1.0)
		model.scale = Vector3.ONE * (1.0 + 0.2 * clampf(_lit, 0.0, 1.0))
	else:
		_glow.light_energy = 0.0
		model.scale = Vector3.ONE
	_set_lit_look(clampf(_lit / 0.2, 0.0, 1.0))
	_happy = maxf(_happy - delta, 0.0)
	Friend.show_face(model, _happy > 0.0, true)
	face_camera(delta)


## 中の 当たり（船だけ。Friend.SOLID_LAYER、グループ friend_solid：船は 正面から ぶつかると よこへ すべり、
## これに ふれて いる だけでは はさまった ことに しない）。しんけいと いっしょに ゆかへ おりる（子なので）
func _make_solid() -> void:
	var solid := StaticBody3D.new()
	solid.name = "NeuronSolid"
	solid.collision_layer = Friend.SOLID_LAYER
	solid.collision_mask = 0
	solid.add_to_group("friend_solid")
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = SOLID_R
	cy.height = SOLID_H
	cs.shape = cy
	cs.position = Vector3(0, SOLID_H * 0.5, 0)
	solid.add_child(cs)
	add_child(solid)


## 顔を カメラへ 向け、カメラが 高い ほど うしろへ かたむく（delta ＜ 0 で すぐ 合わせる）
func face_camera(delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var to := cam.global_position - (global_position + Vector3.UP * HEAD_Y)
	var flat := Vector2(to.x, to.z).length()
	var want_lean := clampf((atan2(to.y, flat) - LEAN_FROM) * LEAN_K, 0.0, LEAN_MAX)
	var snap := delta < 0.0 or not _faced
	if flat > 0.3:
		var want_yaw := atan2(-to.x, -to.z)
		_yaw = want_yaw if snap else lerp_angle(_yaw, want_yaw, 1.0 - exp(-TURN_RATE * delta))
	_lean = want_lean if snap else lerpf(_lean, want_lean, 1.0 - exp(-LEAN_RATE * delta))
	_faced = true
	var showing: bool = level != null and level.get("camera") != null and level.camera.overview_center != Vector3.INF
	var want_show := show_scale if showing else 1.0
	_show = want_show if snap else lerpf(_show, want_show, 1.0 - exp(-SHOW_RATE * delta))
	# 足の 玉の 中心の まわりに たおす（玉は いつも ゆかに ついた まま。大きく なっても 玉の 底は ゆかの 高さ）
	var b := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _lean) * Basis.from_scale(Vector3.ONE * _show)
	var foot := Vector3.UP * FOOT_R
	# 大きく なる ほど すこし 浮かす（のうの ゆかは まるく ふくらんで いて、大きい 足の 玉の ふちが ゆかに めりこむ）
	var lift := Vector3.UP * SHOW_LIFT * (_show - 1.0)
	stand.transform = Transform3D(b, foot * _show - b * foot + lift)


## いまの かたむき（rad。テストが 見る）
func lean() -> float:
	return _lean


## 体の 面（マテリアル NeuronBody）を さがす。無い GLB（仮の 球など）は 明かりと ふくらみ だけ
func _find_body_surface() -> void:
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mt := mi.mesh.surface_get_material(i)
			if mt != null and mt.resource_name == "NeuronBody" and mt is StandardMaterial3D:
				_body_mesh = mi
				_body_surface = i
				_lit_mat = (mt as StandardMaterial3D).duplicate()
				_lit_mat.emission_enabled = true
				_lit_mat.emission = _color
				return


## ひかった 見た目（k ＝ 0〜1）。体の 色を その しんけいの 色へ よせて、同じ 色で 光らせる
func _set_lit_look(k: float) -> void:
	if _body_mesh == null:
		return
	if k <= 0.0:
		if _body_mesh.get_surface_override_material(_body_surface) != null:
			_body_mesh.set_surface_override_material(_body_surface, null)
		return
	var base := (_body_mesh.mesh.surface_get_material(_body_surface) as StandardMaterial3D).albedo_color
	_lit_mat.albedo_color = base.lerp(Color(_color.r * LIT_DARK, _color.g * LIT_DARK, _color.b * LIT_DARK), LIT_TINT * k)
	_lit_mat.emission_energy_multiplier = LIT_EMIT * k
	_body_mesh.set_surface_override_material(_body_surface, _lit_mat)


## いま ひかって 見えるか（テストが 見る）
func lit_look() -> bool:
	return _body_mesh != null and _body_mesh.get_surface_override_material(_body_surface) != null


## その しんけいの 色（足もとの 輪・ひかる 体）
func color() -> Color:
	return _color


func light_up(seconds := 0.6) -> void:
	_lit = seconds
	_happy = seconds + HAPPY_TAIL
	Sfx.play("beep", [0.7937, 0.8909, 1.0, 1.1892, 1.3348][index % 5])   # Bb5 C6 D6 F6 G6（のうの 曲の 変ロ）


func on_player_touch(player: Node) -> void:
	on_player_stay(player, 0.0)


func on_player_stay(_player: Node, _delta: float) -> void:
	_stay_t = 0.0
	if not armed or _touch_cd > 0.0:
		return
	armed = false
	_touch_cd = 0.5
	touched.emit(self)
