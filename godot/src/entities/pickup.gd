class_name Pickup
extends Area3D
## ひろえるもの。nutrient（えいよう）は ポケットに入る。heart_item は ハート回復。

signal collected(pickup: Pickup)

var kind := "nutrient"
var variant := 0
var level: Node = null
var model: Node3D
var _t := 0.0
var _taken := false
## うしろの ミントの 光（pickup_halo.gdshader。絵の 発注の 共通の 周囲光。model の 子に しない：モデルの 大きさの しらべに 入れない）
var halo: MeshInstance3D
const HALO_SIZE := 2.2      # 光の 円の 直径（m）
const HALO_TINT := Color("#8FE6CB")   # 絵の 発注（spec_3d.md）の 共通の 周囲光
const HALO_SHADER := preload("res://assets/shaders/pickup_halo.gdshader")


static func create(k: String, v := 0) -> Pickup:
	var p := Pickup.new()
	p.kind = k
	p.variant = v
	return p


## 最初の物理フレームで ゆかの高さに合わせる
func _physics_process(_delta: float) -> void:
	ModelLib.snap_to_floor(self, 0.6)
	set_physics_process(false)


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 1.1
	cs.shape = s
	add_child(cs)
	var name_variant := kind
	if kind == "nutrient":
		name_variant = "nutrient_%s" % ["a", "b", "c"][variant % 3]
	model = ModelLib.instance("characters/" + name_variant)
	if model == null:
		model = ModelLib.placeholder(kind, 0.45)
	add_child(model)
	_add_halo()
	_t = randf() * TAU
	add_to_group("pickup")


func _add_halo() -> void:
	var hm := ShaderMaterial.new()
	hm.shader = HALO_SHADER
	hm.set_shader_parameter("tint", HALO_TINT)
	halo = MeshInstance3D.new()
	halo.name = "Halo"
	var q := QuadMesh.new()
	q.size = Vector2(HALO_SIZE, HALO_SIZE)
	halo.mesh = q
	halo.material_override = hm
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.extra_cull_margin = HALO_SIZE
	halo.position = Vector3(0, 0.3, 0)
	add_child(halo)


func _process(delta: float) -> void:
	_t += delta
	model.position.y = 0.3 + sin(_t * 2.0) * 0.2
	model.rotation.y += delta * 1.5
	halo.position = model.position


func on_player_touch(player: Node) -> void:
	if _taken:
		return
	if kind == "heart_item" and player.hearts >= player.MAX_HEARTS:
		return  # ハートがいっぱいなら とっておく
	_taken = true
	if kind == "heart_item":
		player.heal(1)
		Sfx.play("heal")
	else:
		player.inventory.append(kind)
		Sfx.play("collect", randf_range(0.95, 1.2))
	collected.emit(self)
	set_process(false)
	halo.visible = false
	var t := create_tween()
	t.tween_property(model, "scale", Vector3.ONE * 1.5, 0.1)
	t.tween_property(model, "scale", Vector3.ONE * 0.01, 0.2)
	t.tween_callback(queue_free)
