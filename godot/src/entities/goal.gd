class_name Goal
extends Area3D
## ゴールのわっか。ほかのミッションが終わるまでは ロック：わっかは 見せず、うすい 光の 柱だけ（とおりぬける わっかに 見えない）。
## 開いたら わっかが ぽんと 出て、光る 黄色に なる（光る 黄色は ゴールだけ）。
## ロックの あいだに 船が ふれた ときの ことばと 音は Level（locked_goal_touched）が 決める（ひろい 場所は もどす ときの
## ひとこと、くだは おくの しらせ。前は ここで「まだ やることが あるよ：…」を 出し、ほかの ことばと かさなった）

signal reached

var locked := true
var level: Node = null
var _ring: MeshInstance3D
var _beam: MeshInstance3D
var _t := 0.0
var _hint_cd := 0.0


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
	s.radius = 2.4
	cs.shape = s
	cs.position = Vector3(0, 1.2, 0)
	add_child(cs)
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.0
	tm.outer_radius = 2.5
	_ring.mesh = tm
	_ring.position = Vector3(0, 1.6, 0)
	add_child(_ring)
	_beam = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.6
	cm.bottom_radius = 1.4
	cm.height = 30.0
	_beam.mesh = cm
	_beam.position = Vector3(0, 15.0, 0)
	add_child(_beam)
	_apply_look()
	add_to_group("goal")


func set_locked(v: bool) -> void:
	if locked == v:
		return
	locked = v
	_apply_look()
	if not v and level != null and level.get("started"):
		Sfx.play("goal_open")
		# わっかが ぽんと 出る（ひらいた ことが 見える）
		_ring.scale = Vector3.ONE * 0.05
		var tw := create_tween()
		tw.tween_property(_ring, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## わっかが 見えるか（しまって いる あいだは 見せない。テストが 見る）
func ring_shown() -> bool:
	return _ring != null and _ring.visible


## わっかの こさ（1 ＝ ふだん、0 ＝ 見せない）。よぶのは しょくどう だけ（peristalsis.gd の _fade_goal）：わっかは い（胃）の
## とびらの 先に あって、とびらの あなから 見えるのは いつも ひさしと ゆかに 切られた 2 本の 黄色い 弓。遠い うちは 小さな
## 黄色い しるしだが、近づくと「こわれた わ」に 見えるので うすく して 消す。ほかの 場所は よばない：1 の まま（材質も 前と 同じ）
var ring_alpha := 1.0
func set_ring_alpha(a: float) -> void:
	a = clampf(a, 0.0, 1.0)
	if is_equal_approx(a, ring_alpha):
		return
	ring_alpha = a
	_apply_ring_alpha()


func _apply_ring_alpha() -> void:
	if settled:
		return   # とどいた あとは _settle が きめる
	_ring.visible = not locked and ring_alpha > 0.02
	var m := _ring.material_override as StandardMaterial3D
	if m == null:
		return
	m.albedo_color.a = ring_alpha
	var want := BaseMaterial3D.TRANSPARENCY_ALPHA if ring_alpha < 0.999 else BaseMaterial3D.TRANSPARENCY_DISABLED
	if m.transparency != want:
		m.transparency = want


func _apply_look() -> void:
	_ring.visible = not locked
	if locked:
		# まだ あかない：わっかは 見せない（前は うすい 白の わっか。↑ だけの 子は「ここを くぐる」と 思って とびこみ、
		# わっかが 画面を よこぎった）。光らない うすい 白の 柱だけ：あとで ゴールに なる ところが 遠くから わかる
		_beam.material_override = ModelLib.flat_material(Color(0.85, 0.85, 0.9), Color.BLACK, 0.12)
	else:
		_ring.material_override = ModelLib.flat_material(Color(1.0, 0.9, 0.3), Color(1.0, 0.8, 0.2))
		_beam.material_override = ModelLib.flat_material(Color(1.0, 0.95, 0.5), Color(1.0, 0.9, 0.3), 0.25)
	if ring_alpha < 0.999:
		_apply_ring_alpha()


func _process(delta: float) -> void:
	_t += delta
	_hint_cd = maxf(_hint_cd - delta, 0.0)
	_ring.rotation.y += delta * (1.5 if not locked else 0.3)
	if settled:
		return   # ゆかに ねかせた まま（上下に ゆらさない。まわるのは 台の 上で：_settle）
	_ring.rotation.x = sin(_t) * 0.2
	_ring.position.y = 1.6 + sin(_t * 1.5) * 0.15


func on_player_touch(_player: Node) -> void:
	if locked:
		if _hint_cd <= 0.0:
			_hint_cd = 4.0
			if level and level.has_method("locked_goal_touched"):
				level.locked_goal_touched()
			else:
				Sfx.play("locked")
		return
	_settle(_player)
	reached.emit()


## とどいた：わっかを 船の 足もとへ ねかせて 小さく し、ゆかの 上の 光の 輪に する（SETTLE_SEC）。光の 柱も うすく 消す。
## 前は わっかが 船の まわりの 高さ 1.6 m で まわった まま で、船の すぐ うしろの カメラから 見ると 太い 黄色い 帯が 画面の
## はしを よこぎった（クリアの 絵。見なおし 3 の 11）
const SETTLE_SEC := 0.35
## true ＝ とどいた とき わっかを 足もとへ ねかせずに、その 場で ちぢめて 消す（しょくどう：peristalsis.gd が 入れる。
## わっかは とびらの 先に あり、船は とびらの 手前で つく。足もとへ はこぶと、ゆかの ひだと とびらの ひさしに 切られて
## 黄色い 弧が 画面を よこぎった。ほかの 場所は false の まま：前と 同じ）
var vanish_on_reach := false
const SETTLE_SCALE := 0.45       # わっかの 半径 2.5 m → 約 1.1 m（船の まわり）
const SETTLE_Y := 0.18           # ゆかからの 高さ（m）
var settled := false             # テストが 見る
var _settle_pivot: Node3D = null
## ゆかは 船の 真下を 線で さがす（ゴールの 高さで なく）。わっかは その ゆかの かたむきに そって ねかせる。
## 前は ゴールの 高さ ＋ SETTLE_Y に 平らに 置いて いて、口（1 話）の 坂では 0.5 秒で ゆかの 下に もぐって 消えた
func _settle(player: Node) -> void:
	if settled:
		return
	if level != null and level.has_method("_non_reach_done") and not level._non_reach_done():
		return   # まだ おわらない（ほかの ミッションが のこって いる）：わっかは その まま
	settled = true
	if vanish_on_reach:
		# その コマで 消す（0.2 秒 かけて ちぢめると、とびらの ひさしに 切られた 黄色い 弧が 船の 上に 0.2 秒 のこった）
		_ring.visible = false
		_beam.visible = false
		return
	var at := global_position
	var up := Vector3.UP
	if player is Node3D:
		at = (player as Node3D).global_position
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 8.0, 1)
		if player is CollisionObject3D:
			q.exclude = [(player as CollisionObject3D).get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.35:
			at = hit["position"]
			up = (hit["normal"] as Vector3).normalized()
		else:
			at.y = global_position.y
	# ゆかの 点に、ゆかの むきへ かたむけた 台を 置いて、わっかを その 子に する（台の 上で まわる）
	_settle_pivot = Node3D.new()
	_settle_pivot.name = "SettlePivot"
	add_child(_settle_pivot)
	var x := up.cross(Vector3.FORWARD)
	if x.length() < 0.1:
		x = up.cross(Vector3.RIGHT)
	x = x.normalized()
	_settle_pivot.global_transform = Transform3D(Basis(x, up, x.cross(up)).orthonormalized(), at)
	var g := _ring.global_transform
	remove_child(_ring)
	_settle_pivot.add_child(_ring)
	_ring.global_transform = g
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_ring, "position", Vector3(0.0, SETTLE_Y, 0.0), SETTLE_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_ring, "rotation", Vector3.ZERO, SETTLE_SEC)
	tw.tween_property(_ring, "scale", Vector3(1.0, 0.25, 1.0) * SETTLE_SCALE, SETTLE_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_beam, "scale", Vector3(1.0, 0.0, 1.0), SETTLE_SEC)


## わっかの いちばん 大きい 半径（m。テストが 見る）
func ring_radius() -> float:
	return 2.5 * _ring.scale.x


## わっかの中に いるときに ゴールが ひらいても すぐ クリアできるように
func on_player_stay(player: Node, _delta: float) -> void:
	if not locked:
		on_player_touch(player)
