class_name SalivaDrop
extends Node3D
## だえきの しずく（口の とおりみち。saliva_run.gd が 出す）。
## 本当：だえきは おくの は（歯）の よこの ほっぺの うちがわと、した（舌）の したから 出て、たべものを やわらかく し、
## つるっと のみこみやすく する。ひろった しずくは しょくどうで「つるん」と ぶつかりを 1 かい よける（peristalsis.gd）。
## すきとおった 水色の しずく（コードで 描く。ゴールの 黄色は 使わない）。ゆかの 上で ゆっくり 上下する。
## 3 だんめ（ぴゅっと でる）：show 秒 見えて hide 秒 きえる（きえて いる ときは ゆかに うすい 水の あとだけ）。
## 当たりは Area で なく きょりで 見る（きえて いる あいだに 船が 重なって いても、見えた とき すぐ ひろえる）

signal taken(drop: SalivaDrop)

const REACH := 1.7          # 船の まんなかから この きょり（よこ）で ひろう。船の 当たり 0.7 ＋ しずく 0.5 ＋ ゆとり
const LIFT := 0.9           # ゆかから の 高さ
const COLOR := Color(0.42, 0.74, 1.0)

var level: Node = null
var index := 0
var show_s := 0.0           # 0 なら ずっと 見える
var hide_s := 0.0
var offset := 0.0           # ぴゅっと でる じゅんばんの ずれ（秒）
var shown := true
var taken_flag := false
var _t := 0.0
var _body: Node3D
var _spot: MeshInstance3D
var _mat: StandardMaterial3D
var _snapped := false


func _ready() -> void:
	_body = Node3D.new()
	add_child(_body)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(COLOR, 0.8)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	_mat.roughness = 0.08
	_mat.metallic_specular = 0.9
	_mat.rim_enabled = true
	_mat.rim = 1.0
	_mat.rim_tint = 0.3
	_mat.emission_enabled = true
	_mat.emission = Color(0.35, 0.68, 1.0)
	_mat.emission_energy_multiplier = 0.5
	# しずくの 形：下は まるく、上は とがる（球 ＋ 円すい）
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	ball.mesh = sm
	ball.material_override = _mat
	_body.add_child(ball)
	var tip := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.43
	cm.height = 0.75
	tip.mesh = cm
	tip.position = Vector3(0, 0.5, 0)
	tip.material_override = _mat
	_body.add_child(tip)
	var shine := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.1
	hm.height = 0.2
	shine.mesh = hm
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(1, 1, 1, 0.9)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shine.material_override = smat
	shine.position = Vector3(-0.18, 0.18, 0.3)
	_body.add_child(shine)
	_body.scale = Vector3.ONE * 1.25
	# ゆかの 水の あと（きえて いる あいだも どこに でるか わかる）
	_spot = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.9
	disc.bottom_radius = 0.9
	disc.height = 0.04
	_spot.mesh = disc
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(0.8, 0.93, 1.0, 0.35)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_spot.material_override = dm
	_spot.position = Vector3(0, -LIFT + 0.06, 0)
	add_child(_spot)
	add_to_group("saliva_drop")
	_t = -offset


## いま 見えるか（ぴゅっと でる だんは 時間で きまる）
func is_shown_at(t: float) -> bool:
	if show_s <= 0.0:
		return true
	var period := show_s + hide_s
	var u := fposmod(t, period)
	return u < show_s


func _physics_process(delta: float) -> void:
	if not _snapped:
		_snapped = true
		ModelLib.snap_to_floor(self, LIFT)
	if taken_flag:
		return
	_t += delta
	shown = is_shown_at(_t)
	_body.visible = shown
	_body.position.y = sin(_t * 2.4 + index) * 0.18
	_body.rotation.y += delta * 1.2
	var p: Node3D = level.player if level != null else null
	if not shown or p == null or not is_instance_valid(p):
		return
	var d := p.global_position - global_position
	if Vector2(d.x, d.z).length() < REACH and absf(d.y) < 3.0:
		take()


func take() -> void:
	if taken_flag:
		return
	taken_flag = true
	_spot.visible = false
	Sfx.play("saliva")
	taken.emit(self)
	var tw := create_tween()
	tw.tween_property(_body, "scale", Vector3.ONE * 1.8, 0.1)
	tw.tween_property(_body, "scale", Vector3.ONE * 0.01, 0.2)
	tw.tween_callback(func(): visible = false)
