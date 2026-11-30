class_name DeliverZone
extends Area3D
## とどけ先（じゅうもう）。えいようを持った プレイヤーが さわると 全部わたす。

signal delivered(zone: DeliverZone, count: int)

## 明かりの 高さ（m）と、モデルの 正面から 前へ 出す きょり。じゅうもうの モデルは 高さ 3.5 m（前の 仮は 2.5 m で 明かりは 2.0）
const LIGHT_UP := 2.75
const LIGHT_FRONT := 1.2
## モデルの 底を ゆかへ しずめる 深さ（くだの ゆかは まるいので、土台の ふちが うかない ように）
const SINK := 0.08

var kind := "villus"
var level: Node = null
var model: Node3D
var light: OmniLight3D
var _t := 0.0


## 最初の物理フレームで ゆかの高さに合わせ、ゆかに 垂直に 立てて、顔を 船が 来る ほう（みちの 入口がわ）へ 向ける
func _physics_process(_delta: float) -> void:
	ModelLib.snap_to_floor(self, 0.0)
	_stand_on_floor()
	set_physics_process(false)


## くだの ゆかは かたむいて いる（とどけ先の 所で 約 30°）。まっすぐ 立てると 土台の 半分が うく ので、
## 本物の じゅうもうと 同じく かべ（ゆか）に 垂直に 立てる。モデルの 前（-Z）は 船が 来る ほうへ。
func _stand_on_floor() -> void:
	var up := Vector3.UP
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.0, global_position + Vector3.DOWN * 2.0, 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty() and hit["normal"].y >= 0.35:
		up = (hit["normal"] as Vector3).normalized()
	var come := Vector3.FORWARD
	if level != null and level.get("path") != null and level.path.is_valid():
		come = level.path.direction_at(global_position)
	# +Z（モデルの うしろ）＝ 船が 進む 向き。だから 前（-Z）は 船が 来る ほうを 向く
	var back := come - up * come.dot(up)
	if back.length() < 0.01:
		back = Vector3.BACK - up * up.z
	back = back.normalized()
	var x := up.cross(back).normalized()
	model.transform = Transform3D(Basis(x, up, back), -up * SINK)
	light.position = up * LIGHT_UP - back * LIGHT_FRONT


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 2.6
	cs.shape = s
	cs.position = Vector3(0, 1.0, 0)
	add_child(cs)
	model = ModelLib.character(kind, 1.6)
	add_child(model)
	light = OmniLight3D.new()
	light.light_color = Color(0.6, 1.0, 0.6)
	light.light_energy = 1.0
	light.omni_range = 6.0
	light.position = Vector3(0, LIGHT_UP, 0)
	add_child(light)
	add_to_group("deliver")


func _process(delta: float) -> void:
	_t += delta
	model.scale = Vector3.ONE * (1.0 + 0.04 * sin(_t * 2.0))


func on_player_touch(player: Node) -> void:
	_try_deliver(player)


func on_player_stay(player: Node, _delta: float) -> void:
	_try_deliver(player)


func _try_deliver(player: Node) -> void:
	var inv: Array = player.inventory
	var n := 0
	var keep: Array[String] = []
	for item in inv:
		if item == "nutrient":
			n += 1
		else:
			keep.append(item)
	if n == 0:
		return
	player.inventory = keep
	Sfx.play("deliver")
	delivered.emit(self, n)
	set_process(false)
	var t := create_tween()
	t.tween_property(model, "scale", Vector3.ONE * 1.25, 0.15)
	t.tween_property(model, "scale", Vector3.ONE, 0.25)
	t.tween_callback(func(): set_process(true))
