class_name DeliverZone
extends Area3D
## とどけ先（じゅうもう）。えいようを持った プレイヤーが さわると、ポケットの えいようを 1 つずつ わたす：
## 1 つ ずつ 船から じゅうもうの 口へ とんで 入り、入る たびに 音・ふくらみ・ミッションの 数が 1 つ ふえる（DELIVER_GAP 秒ごと）。
## 前は ポケットを 1 どに からに して（0/6 → 4/6）、音 1 つと ふくらみ だけ だった（見なおし C9）。
## じゅうもうが カメラと 船の あいだに 入ると、船が 見える ように 手前を あみめで ぬく（_update_see_through。見なおし A5）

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

const DELIVER_GAP := 0.25     # えいようを 1 つずつ わたす 間（秒）
const FLY_TIME := 0.45        # 船から じゅうもうの 口まで とぶ 秒（0.15 秒ごとの 絵で 2〜3 まいに うつる）
const MOUTH_UP := 2.1         # 口の 高さ（モデルの 上むき。じゅうもうは 高さ 3.5 m）
const MOUTH_FRONT := 0.5      # 口の 前への きょり
const NUTRIENT_SIZE := 1.0    # とぶ えいようの 大きさ（ひろう ときの モデルの 倍率。口に 入る ときも NUTRIENT_END 倍まで。
                              # 前は 0.55 → 0.22 で、画面の どの 絵にも とぶ えいようが 見えなかった）
const NUTRIENT_END := 0.7
const FLY_HALO := 1.3         # とぶ えいようの うしろの ミントの 光（ひろう ときと 同じ 光。Pickup.HALO_SHADER）の 直径
var _queue := 0               # まだ わたして いない ぶん（船の ポケットから 1 つずつ とる）
var _gap := 0.0
var _player: Node = null
var flying := 0               # いま とんで いる えいよう（テストが 見る）
var handed := 0               # わたした えいようの 数（テストが 見る）
var _variant := 0
## カメラと 船の あいだに 入った ときの 手前の あみめ（0 〜 1）。テストが 見る
var see_through := 0.0
var _mats: Array[BaseMaterial3D] = []
const SEE_R := 1.6            # じゅうもうの 太さの 半分（m。船への 線が これより 近いと 入って いる）
const SEE_RATE := 6.0


## 最初の物理フレームで ゆかの高さに合わせ、ゆかに 垂直に 立てて、顔を 船が 来る ほう（みちの 入口がわ）へ 向ける（_physics_process）
var _placed := false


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
	_mats = Friend.near_fade(model, 0.0, 0.01)


func _process(delta: float) -> void:
	_t += delta
	if _swelling <= 0.0:
		model.scale = Vector3.ONE * (1.0 + 0.04 * sin(_t * 2.0))
	_update_see_through(delta)


## じゅうもうが カメラから 船への 線を ふさいで いたら、カメラに 近い がわを あみめで ぬく（船の 手前は うすく、船より 先は そのまま）
func _update_see_through(delta: float) -> void:
	var want := 0.0
	var cam := get_viewport().get_camera_3d()
	var p: Node3D = level.get("player") if level != null else null
	var ds := 0.0
	if cam != null and p != null and is_instance_valid(p):
		var c := cam.global_position
		var s := p.global_position + Vector3.UP * 0.4
		ds = c.distance_to(s)
		var up := model.global_transform.basis.y.normalized()
		var a := global_position
		var b := global_position + up * 3.5
		var hits := Geometry3D.get_closest_points_between_segments(a, b, c, s)
		if (hits[0] as Vector3).distance_to(hits[1]) < SEE_R and c.distance_to(hits[1]) < ds - 0.3:
			want = 1.0
	see_through = move_toward(see_through, want, SEE_RATE * delta)
	if see_through <= 0.0:
		Friend.set_near_fade(_mats, 0.0, 0.01)
	else:
		# 船までの きょりの 手前を うすく：カメラに 近い ほど ぬける（カメラから 3 m の 画素は 半分くらい。顔は のこる）
		var far := lerpf(0.01, ds + 0.5, see_through)
		Friend.set_near_fade(_mats, 0.0, far)


func on_player_touch(player: Node) -> void:
	_try_deliver(player)


func on_player_stay(player: Node, _delta: float) -> void:
	_try_deliver(player)


## わたして いる あいだ（まだ ポケットに のこりが ある・とんで いる えいようが ある）は 船を じゅうもうの 手前に とめる
## （player.gd の _hold_for_delivery が よぶ）。前は ↑ の まま 船が じゅうもうの 中へ すすみ、とどける あいだ ずっと
## じゅうもうの うしろで 船も えいようも 見えなかった（点検 1）
func holds_ship() -> bool:
	return _queue > 0 or flying > 0


## 船を とめる 線：じゅうもうの 根もとから 船が 来る ほうへ HOLD_FRONT m（船の まん中が これより 先へ 行かない）
const HOLD_FRONT := 2.4
func hold_front() -> Vector3:
	var b := model.global_transform.basis.orthonormalized()
	var back := b.z
	back.y = 0.0
	return back.normalized() if back.length() > 0.01 else Vector3.BACK


func _try_deliver(player: Node) -> void:
	if _queue > 0:
		return
	var n := 0
	for item in player.inventory:
		if item == "nutrient":
			n += 1
	if n == 0:
		return
	_player = player
	_queue = n
	_gap = 0.0
	if "deliver_hold" in player:
		player.deliver_hold = self
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if not _placed:
		_placed = true
		ModelLib.snap_to_floor(self, 0.0)
		_stand_on_floor()
	if _queue <= 0:
		set_physics_process(false)
		return
	_gap -= delta
	if _gap > 0.0:
		return
	_gap = DELIVER_GAP
	_launch_one()


## ポケットから えいようを 1 つ とって、船から じゅうもうの 口へ とばす（入ったら _arrive）
func _launch_one() -> void:
	if _player == null or not is_instance_valid(_player):
		_queue = 0
		return
	var inv: Array = _player.inventory
	var i := inv.find("nutrient")
	if i < 0:
		_queue = 0
		return
	inv.remove_at(i)
	_player.inventory = inv
	_queue -= 1
	var look := ModelLib.instance("characters/nutrient_%s" % ["a", "b", "c"][_variant % 3])
	_variant += 1
	if look == null:
		look = ModelLib.placeholder("nutrient", 0.45)
	# ひろった ときと 同じ 見た目（モデル＋ うしろの ミントの 光）で とぶ：子どもが「さっき ひろった あれ」と わかる
	var piece := Node3D.new()
	piece.name = "FlyingNutrient"
	piece.add_child(look)
	var hm := ShaderMaterial.new()
	hm.shader = Pickup.HALO_SHADER
	hm.set_shader_parameter("tint", Pickup.HALO_TINT)
	var halo := MeshInstance3D.new()
	halo.name = "Halo"
	var q := QuadMesh.new()
	q.size = Vector2(FLY_HALO, FLY_HALO)
	halo.mesh = q
	halo.material_override = hm
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.extra_cull_margin = FLY_HALO
	piece.add_child(halo)
	piece.scale = Vector3.ONE * NUTRIENT_SIZE
	var parent := get_parent()
	parent.add_child(piece)
	var from: Vector3 = (_player as Node3D).global_position + Vector3.UP * 0.6
	piece.global_position = from
	flying += 1
	var t := piece.create_tween()
	t.tween_method(func(k: float): _fly(piece, from, k), 0.0, 1.0, FLY_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(func():
		piece.queue_free()
		_arrive())


## とぶ とちゅう（k ＝ 0 〜 1）：口へ むかう 山なりの 線。口に 近づくと 小さく なる
func _fly(piece: Node3D, from: Vector3, k: float) -> void:
	var to := mouth_position()
	var p := from.lerp(to, k) + Vector3.UP * sin(k * PI) * 0.9
	piece.global_position = p
	piece.scale = Vector3.ONE * NUTRIENT_SIZE * lerpf(1.0, NUTRIENT_END, k * k)
	piece.rotation.y = k * TAU


## じゅうもうの 口（モデルの 上むきに MOUTH_UP、前に MOUTH_FRONT）
func mouth_position() -> Vector3:
	var b := model.global_transform.basis.orthonormalized()
	return global_position + b.y * MOUTH_UP - b.z * MOUTH_FRONT


var _swelling := 0.0
func _arrive() -> void:
	flying -= 1
	handed += 1
	Sfx.play("deliver")
	delivered.emit(self, 1)
	_swelling = 0.3
	var t := create_tween()
	t.tween_property(model, "scale", Vector3.ONE * 1.12, 0.1)
	t.tween_property(model, "scale", Vector3.ONE, 0.2)
	t.tween_callback(func(): _swelling = 0.0)
