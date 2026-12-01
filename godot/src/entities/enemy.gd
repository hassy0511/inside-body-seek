class_name Enemy
extends HoverBody
## 敵（ばいきん・ウイルス）。種類ごとに動きが違う。
## take_hit() で HP が減り、0 で ぽん！と はじけて消える。ボスは boss.gd。

signal died(enemy: Enemy)

const CONFIG := {
	# roam：うろつく 広さ（m。すみかからの きょり）。むしばきんは は（歯）の すきまから あまり はなれない
	# face_player：船が この m より 近いと、顔（と ドリル）を 船へ ゆっくり 向ける（うごく 向きでは なく）。0 か なしで 向けない。
	#   前は うごく 向きだけを むき、は（歯）の かげで くらい せなかを 見せて「はいいろの 小石」に 見えた（ep01 の 見なおし）
	"mushiba": {"hp": 1, "speed": 3.0, "radius": 0.7, "behavior": "wander", "touch_r": 0.9, "roam": [0.8, 2.6], "face_player": 12.0},
	"pylori": {"hp": 1, "speed": 3.4, "radius": 0.7, "behavior": "orbit", "touch_r": 0.9},
	"akudama": {"hp": 2, "speed": 2.8, "radius": 0.8, "behavior": "chase", "touch_r": 0.6},
	# hit_r：おくすりが 当たる 球の 半径（なければ touch_r と 同じ）。touch_r（ハートが へる）と べつに したい てきだけ 書く。
	# virus：絵から 作った モデル（トゲこみ 1.26 m、体の 球 半径 0.41、トゲは 顔の 面の 輪）。顔を 船へ 向ける（前は くるくる
	#   回って 顔が 見えなかった）。ハートは 体が 船に ふれて 見える ところ（touch_r 0.8 → 0.45）、おくすりは 前と 同じ 当たり（hit_r 0.8）。
	#   記録 W2_01_virus_3D化の結果.md 4 章
	"virus": {"hp": 1, "speed": 4.2, "radius": 0.6, "behavior": "jitter", "touch_r": 0.45, "hit_r": 0.8, "face_player": 10.0},
}

var kind := "mushiba"
var hp := 1
var max_hp := 1
var speed := 3.0
var radius := 0.7
var behavior := "wander"
var alive := true
var targetable := true
var level: Node = null
var home := Vector3.ZERO
var model: Node3D
var touch: Area3D
var hit_area: Area3D          # おくすり だけが 当たる 球（CONFIG の hit_r が ある てきだけ。グループ enemy_hit）
var _wander_target := Vector3.ZERO
var _wander_t := 0.0
var _jitter_dir := Vector3.FORWARD
var _orbit_angle := 0.0
var _orbit_center := Vector3.INF
var _bob := 0.0
var _flash := 0.0
var face_player := 0.0
## 船へ 向く ときの いちばん はやい まわりかた（rad/s。約 170°/s）。まうしろから でも 1 びょうほどで ふりむく（くるっと まわらない）
const FACE_TURN_MAX := 3.0
## FACE_BLEND m の はばで、うごく 向き と 船の 向きを まぜる（face_player の 線を こえた ときに ぱっと かわらない）
const FACE_BLEND := 3.0


static func create(k: String) -> Enemy:
	var e := Enemy.new()
	e.kind = k
	return e


func _ready() -> void:
	super._ready()
	var c: Dictionary = CONFIG.get(kind, CONFIG["mushiba"])
	hp = c["hp"]
	max_hp = hp
	speed = c["speed"]
	radius = c["radius"]
	behavior = c["behavior"]
	face_player = float(c.get("face_player", 0.0))
	hover_height = 0.9 + radius * 0.3
	hover_spring = 6.0
	collision_layer = 4           # enemy(3)
	collision_mask = 1 | 4
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = radius * 0.8
	cs.shape = s
	add_child(cs)
	model = ModelLib.character(kind, radius)
	add_child(model)
	touch = Area3D.new()
	touch.name = "Touch"
	touch.collision_layer = 64    # enemy_touch(7)
	touch.collision_mask = 0
	touch.monitoring = false
	touch.monitorable = true
	var ts := CollisionShape3D.new()
	var tss := SphereShape3D.new()
	tss.radius = c["touch_r"]
	ts.shape = tss
	touch.add_child(ts)
	touch.add_to_group("enemy_touch")
	add_child(touch)
	if c.has("hit_r"):
		set_hit_radius(c["hit_r"])
	add_to_group("enemy")
	home = global_position
	_bob = randf() * TAU
	_pick_wander()


## おくすり だけが 当たる 球（半径 r m）を つける・大きさを かえる（ハートの へる 球 touch とは べつ。ボスも 使う）
func set_hit_radius(r: float) -> void:
	if hit_area == null:
		hit_area = Area3D.new()
		hit_area.name = "Hit"
		hit_area.collision_layer = 64    # おくすりが 見る（船の ハートは グループ enemy_touch だけを 見る）
		hit_area.collision_mask = 0
		hit_area.monitoring = false
		hit_area.monitorable = true
		var hs := CollisionShape3D.new()
		hs.shape = SphereShape3D.new()
		hit_area.add_child(hs)
		hit_area.add_to_group("enemy_hit")
		add_child(hit_area)
	((hit_area.get_child(0) as CollisionShape3D).shape as SphereShape3D).radius = r


## ふれて ハートが へる ときの きまり（player.gd の touch_excused）を つかう てきか。だいおう（boss.gd）は じぶんの きまり
func fair_touch() -> bool:
	return CONFIG.has(kind)


## 船に ふれた（player.gd が よぶ。hurt ＝ ハートが へった）。ふれた てきは RECOIL 秒 ひく：船から はなれ、船の すすむ 線の
## よこへ よけて、そのあいだ おいかけない・ふれても へらない。前は おいかける あくだまきんが 船の まえに いすわり、
## ハートが へって ちかちかが きれる 1.5 びょうごとに また へらして、↑＋← で 16 びょうに 3 つ とも なくなった
## （かべぎわの 船は よけられない）。へらない ふれかた（はじめの まもり・見えない）でも ひく（まもりが おわった しゅんかんに へらさない）
const RECOIL := 2.5
const RECOIL_MOVE := 1.0        # はじめの この 秒は うごいて はなれる（あとは その場で ゆれる）
## おいかける てき（chase）が ほんとうに ハートを へらした ときは もっと ながく ひき（RECOIL_HURT_CHASE 秒）、そのあとも
## 船が LET_GO_FAR m より はなれるまで おいかけず、家の まわりを うろうろ する（_let_go）。RECOIL 2.5 秒だけだと、← だけで
## かべぞいを すすむ 船に 2.8 びょうごとに おいついて 3 つ とも へらし、場面の はじめへ もどして いた（点検 2）
const RECOIL_HURT_CHASE := 6.0
const LET_GO_FAR := 10.0
var recoil := 0.0
var _recoil_dir := Vector3.ZERO
var _let_go := false
var _recoil_len := RECOIL
func touched_ship(player: Node3D, hurt_now: bool) -> void:
	if recoil > 0.0:
		return
	recoil = RECOIL
	if hurt_now and behavior == "chase":
		recoil = RECOIL_HURT_CHASE
		_let_go = true
	_recoil_len = recoil
	var away := global_position - player.global_position
	away.y = 0.0
	if away.length() < 0.01:
		away = Vector3.FORWARD
	away = away.normalized()
	# 船の すすむ 線の よこへ（船の 向きから 見て てきの いる がわ）
	var h: Vector3 = player.get("heading") if player.get("heading") is Vector3 else Vector3.FORWARD
	h.y = 0.0
	h = h.normalized() if h.length() > 0.01 else Vector3.FORWARD
	var side := Vector3(-h.z, 0.0, h.x)
	if away.dot(side) < 0.0:
		side = -side
	_recoil_dir = (away * 0.6 + side).normalized()
	velocity += away * 4.0


func _pick_wander() -> void:
	var a := randf() * TAU
	var roam: Array = CONFIG.get(kind, {}).get("roam", [2.0, 6.0])
	var r := randf_range(float(roam[0]), float(roam[1]))
	_wander_target = home + Vector3(cos(a) * r, 0, sin(a) * r)
	_wander_t = randf_range(1.5, 3.5)


func _physics_process(delta: float) -> void:
	if not alive:
		return
	hover_step(delta)
	var player := _player()
	var move := Vector3.ZERO
	if recoil > 0.0:
		recoil -= delta
	var recoiling := recoil > 0.0
	if recoiling and recoil > _recoil_len - RECOIL_MOVE:
		move = _recoil_dir * speed * 1.2
	elif recoiling:
		move = Vector3.ZERO
	else:
		move = _move_step(delta, player)
	steer(move, 14.0, delta)
	move_and_slide()
	_after_move(delta, player, move)
	_count_seen(delta, player)


## 画面に 見えて いた 秒（つづけて。画面の 外・HUD の 札の 下・カメラの うしろで 0 に もどる）。ふれて ハートが へるのは
## SEEN_MIN 秒 いじょう 見えて いた てきだけ（player.gd の touch_excused。子どもが 見る ひまの ない てきに へらされない）
const SEEN_MIN := 0.8
var seen_for := 0.0
func _count_seen(delta: float, player: Node3D) -> void:
	if not fair_touch() or player == null or not player.has_method("on_screen_clear"):
		return
	if player.on_screen_clear(fx_center()):
		seen_for += delta
	else:
		seen_for = 0.0


func _move_step(delta: float, player: Node3D) -> Vector3:
	var move := Vector3.ZERO
	match behavior:
		"wander":
			_wander_t -= delta
			var to := _wander_target - global_position
			to.y = 0.0
			if _wander_t <= 0.0 or to.length() < 0.8:
				_pick_wander()
			else:
				move = to.normalized() * speed
		"chase":
			if _let_go and player and player.global_position.distance_to(global_position) > LET_GO_FAR:
				_let_go = false
			if player and not _let_go and player.global_position.distance_to(global_position) < 14.0:
				var to := player.global_position - global_position
				to.y = 0.0
				if to.length() > 1.2:
					move = to.normalized() * speed
			else:
				_wander_t -= delta
				var to := _wander_target - global_position
				to.y = 0.0
				if _wander_t <= 0.0 or to.length() < 0.8:
					_pick_wander()
				else:
					move = to.normalized() * speed * 0.6
		"orbit":
			if _orbit_center == Vector3.INF:
				_orbit_center = _nearest_friend_position()
				_start_orbit()
			var center := _orbit_center if _orbit_center != Vector3.INF else home
			_orbit_angle += delta * 0.9
			var want := center + Vector3(cos(_orbit_angle) * ORBIT_R, 0, sin(_orbit_angle) * ORBIT_R)
			var to := want - global_position
			to.y = 0.0
			if to.length() > 0.3:
				move = to.normalized() * minf(speed, to.length() * 2.0)
		"jitter":
			_wander_t -= delta
			if _wander_t <= 0.0:
				_jitter_dir = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
				_wander_t = randf_range(0.4, 1.2)
			var to_home := home - global_position
			to_home.y = 0.0
			if to_home.length() > 9.0:
				_jitter_dir = to_home.normalized()
			move = _jitter_dir * speed
	return move


func _after_move(delta: float, player: Node3D, move: Vector3) -> void:
	# 見た目
	_bob += delta * 3.0
	model.position.y = sin(_bob) * 0.12
	if face_player > 0.0 and player != null:
		_face(player, move, delta)
	elif move.length() > 0.2:
		var yaw := HoverBody.yaw_for(move.normalized())
		model.rotation.y = lerp_angle(model.rotation.y, yaw, minf(1.0, 6.0 * delta))
	if behavior == "jitter" and face_player <= 0.0:
		model.rotate_y(delta * 2.0)
	if _flash > 0.0:
		_flash -= delta
		model.scale = Vector3.ONE * (1.0 + _flash * 0.6)
	else:
		model.scale = Vector3.ONE


## face_player の 向き：船が face_player m より 近いと 船の ほう、遠いと うごく 向き。あいだ（FACE_BLEND m）は まぜる。
## まわる はやさは FACE_TURN_MAX まで（船が まわりを まわっても すっと ついて くる。はやく まわらない）
func _face(player: Node3D, move: Vector3, delta: float) -> void:
	var cur := model.rotation.y
	var want := cur
	if move.length() > 0.2:
		want = HoverBody.yaw_for(move.normalized())
	var to := player.global_position - global_position
	to.y = 0.0
	var d := to.length()
	if d > 0.05:
		var w := 1.0 - smoothstep(face_player - FACE_BLEND, face_player, d)
		if w > 0.0:
			want = cur + angle_difference(cur, want)   # 近い まわりかたで
			want = lerp_angle(want, HoverBody.yaw_for(to / d), w)
	var diff := angle_difference(cur, want)
	var step := clampf(diff * minf(1.0, 6.0 * delta), -FACE_TURN_MAX * delta, FACE_TURN_MAX * delta)
	model.rotation.y = wrapf(cur + step, -PI, PI)


const ORBIT_R := 3.5
## まわりはじめ：いまの 場所の 角度から（みんな 0 から だと 同じ なかまを まわる 2 ひきが 1 つに かさなる）。
## 同じ なかまを もう まわって いる なかまと 1/3 周より 近ければ、いちばん ひろい すきまの まん中へ ずらす
func _start_orbit() -> void:
	var center := _orbit_center if _orbit_center != Vector3.INF else home
	var to := global_position - center
	_orbit_angle = atan2(to.z, to.x) if Vector2(to.x, to.z).length() > 0.01 else 0.0
	var taken: Array[float] = []
	for e in get_tree().get_nodes_in_group("enemy"):
		if e == self or not (e is Enemy) or not e.alive or e.behavior != "orbit":
			continue
		if e._orbit_center == Vector3.INF or e._orbit_center.distance_to(center) > 0.5:
			continue
		taken.append(wrapf(e._orbit_angle, 0.0, TAU))
	if taken.is_empty():
		return
	var close := false
	for a in taken:
		if absf(angle_difference(a, _orbit_angle)) < TAU / 3.0:
			close = true
	if not close:
		return
	taken.sort()
	var best_gap := -1.0
	var best_mid := _orbit_angle
	for i in taken.size():
		var a: float = taken[i]
		var b: float = taken[(i + 1) % taken.size()] + (TAU if i == taken.size() - 1 else 0.0)
		if b - a > best_gap:
			best_gap = b - a
			best_mid = a + (b - a) * 0.5
	_orbit_angle = wrapf(best_mid, 0.0, TAU)


func _player() -> Node3D:
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] if ps.size() > 0 else null


func _nearest_friend_position() -> Vector3:
	var best := Vector3.INF
	var bd := INF
	for f in get_tree().get_nodes_in_group("friend"):
		if not (f is Node3D):
			continue
		var d: float = f.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = f.global_position
	return best


func take_hit(amount: int, from: Vector3 = Vector3.INF) -> void:
	if not alive:
		return
	hp -= amount
	_flash = 0.3
	if from != Vector3.INF:
		var away := global_position - from
		away.y = 0.0
		if away.length() > 0.01:
			velocity += away.normalized() * 6.0
	if hp <= 0:
		_die()
	else:
		Sfx.play("hit", 1.2)


func _die() -> void:
	alive = false
	targetable = false
	collision_layer = 0
	collision_mask = 0
	touch.set_deferred("monitorable", false)
	touch.remove_from_group("enemy_touch")
	if hit_area:
		hit_area.set_deferred("monitorable", false)
		hit_area.remove_from_group("enemy_hit")
	remove_from_group("enemy")
	Sfx.play("defeat", randf_range(0.95, 1.1))
	died.emit(self)
	# やっつけた 見た目（約 0.5 びょう。ミッションの 数と died は 上で もう すんで いる）：
	# モデルが ぎゅっと つぶれて ぽんと ふくらみ、きえる。そこへ ふわっと けむりの 玉と わ、てきの 色の ほし
	var t := create_tween()
	t.tween_property(model, "scale", Vector3(1.45, 0.5, 1.45), 0.08).set_ease(Tween.EASE_OUT)
	t.tween_property(model, "scale", Vector3.ONE * 1.55, 0.09).set_ease(Tween.EASE_OUT)
	t.tween_property(model, "scale", Vector3.ONE * 0.01, 0.2).set_ease(Tween.EASE_IN)   # ぜんぶで 0.37 びょう（前と 同じ。てきが きえる 時間を かえない）
	t.tween_callback(queue_free)
	_spawn_defeat_fx()


## やっつけた ときの けむりと ほし（ねんどの 絵の ような 平らな 色。光を 受けない）。15 m 先からも わかる 大きさ。
## 船の すぐ そばで やっつけた ときは わを 小さく して 船を かくさない。どの てきでも（色は ModelLib の てきの 色）
const DEFEAT_FX_TIME := 0.5
const DEFEAT_STARS := 9
const DEFEAT_RING := 3.4      # わの いちばん 大きい 半径（m）
const PUFF_COLOR := Color("#FFF6EA")   # けむりと わ：あたたかい 白（てきの 色を すこし まぜる）
func _spawn_defeat_fx() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var base: Color = ModelLib.PLACEHOLDER_COLORS.get(kind, Color(0.9, 0.85, 1.0))
	var tint := Color.from_hsv(base.h, maxf(base.s, 0.4), maxf(base.v, 0.82))   # ほしの 色：てきの 色あいの まま あかるく（くらい てきでも 見える）
	var center := fx_center()
	var fx := Node3D.new()
	fx.name = "DefeatFx"
	parent.add_child(fx)
	fx.global_position = center
	var cam := get_viewport().get_camera_3d()
	var to_cam := Vector3.BACK
	if cam != null and cam.global_position.distance_to(center) > 0.1:
		to_cam = (cam.global_position - center).normalized()
	var k := fx_size()
	var ring_r := DEFEAT_RING * k
	var player := _player()
	if player != null:
		ring_r = clampf(player.global_position.distance_to(center) - 1.2, 1.0, DEFEAT_RING * k)
	# けむりの 玉（うすい てきの 色 → きえる）
	var puff := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 20
	sm.rings = 10
	puff.mesh = sm
	var pm := _fx_material(PUFF_COLOR.lerp(base, 0.12), 0.6)
	puff.material_override = pm
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.scale = Vector3.ONE * radius * 0.6
	fx.add_child(puff)
	# わ（カメラへ 向けた ドーナツが ひろがる）
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.74
	tm.outer_radius = 1.0
	tm.rings = 32
	tm.ring_segments = 8
	ring.mesh = tm
	var rm := _fx_material(PUFF_COLOR.lerp(base, 0.2), 0.95)
	ring.material_override = rm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.add_child(ring)
	ring.global_transform.basis = Basis(Quaternion(Vector3.UP, to_cam))
	ring.scale = Vector3.ONE * 0.4
	var tw := fx.create_tween()
	tw.set_parallel(true)
	tw.tween_property(puff, "scale", Vector3.ONE * minf(radius * 2.6, ring_r * 0.7), 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(pm, "albedo_color:a", 0.0, 0.35).set_ease(Tween.EASE_IN)
	tw.tween_property(ring, "scale", Vector3.ONE * ring_r, 0.42).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(rm, "albedo_color:a", 0.0, 0.42).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	# ほし（白い ふちの 上に てきの 色と クリーム色を かわりばんこ。いつも 画面に 向く）
	var star_out := _star_mesh(0.62, 0.0)
	var star_in := _star_mesh(0.46, 0.02)
	var outline := _fx_material(Color.WHITE, 1.0, true)
	# ゲームの らんすう（うろつき など）を つかわない：見た目を 足しても あそびの うごきが かわらない
	var rng := RandomNumberGenerator.new()
	for i in DEFEAT_STARS:
		var st := Node3D.new()
		fx.add_child(st)
		var a := TAU * (float(i) + rng.randf_range(-0.2, 0.2)) / DEFEAT_STARS
		var dir := Vector3(cos(a), rng.randf_range(0.5, 1.1), sin(a)).normalized()
		var o := MeshInstance3D.new()
		o.mesh = star_out
		o.material_override = outline
		st.add_child(o)
		var c := MeshInstance3D.new()
		c.mesh = star_in
		c.material_override = _fx_material(tint if i % 2 == 0 else Color("#FFF1B8"), 1.0, true)
		st.add_child(c)
		for m in [o, c]:
			(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		st.scale = Vector3.ONE * 0.2
		var dist := rng.randf_range(2.4, 3.4) * sqrt(k) * minf(1.0, ring_r / (DEFEAT_RING * k) + 0.2)
		tw.tween_property(st, "position", dir * dist, DEFEAT_FX_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(st, "scale", Vector3.ONE * rng.randf_range(0.9, 1.2) * sqrt(k), 0.12).set_ease(Tween.EASE_OUT)
		tw.tween_property(st, "scale", Vector3.ONE * 0.05, DEFEAT_FX_TIME - 0.15).set_delay(0.15).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(fx.queue_free)


## やっつけた 見た目の 大きさの 倍率：FX_AT_MODEL の てきは モデルの はこの 半分（いちばん 長い 辺）÷ 1.2 m（1 〜 2.5）。
## ウイルス（0.63 m）は 1 の まま、だいおう（2.4 m）は 2（わと ほしが 体の 外に 出る）。ほかの てきは 1
func fx_size() -> float:
	if kind in FX_AT_MODEL and model != null and is_instance_valid(model):
		var box := ModelLib._aabb(model)
		var half := maxf(box.size.x, maxf(box.size.y, box.size.z)) * 0.5 * model.scale.x
		return clampf(half / 1.2, 1.0, 2.5)
	return 1.0


## 矢印が よける 所（player.gd の _arrow_off_spot）：[線の はし a, はし b, 太さの 半分 m]。空 ＝ よけない。
## かぜウイルスは 体と 顔（矢印は 船の 1.6 m 上に 出て、船の まえの てきに かぶさる）。ほかの てきは 前の まま
const ARROW_CLEAR := ["virus"]
var _arrow_r := -1.0
func arrow_spot() -> Array:
	if not (kind in ARROW_CLEAR) or model == null or not is_instance_valid(model):
		return []
	if _arrow_r < 0.0:
		var box := ModelLib._aabb(model)
		_arrow_r = maxf(box.size.x, box.size.y) * 0.5 * model.scale.x * 0.8
	var c := fx_center()
	return [c, c, _arrow_r]


## やっつけた 見た目の まん中。FX_AT_MODEL の てき（絵から 作りなおした ウイルスと だいおう）は モデルの 形の はこの まん中
## （ゆれ・王冠こみ）。ほかの てきは 前の まま（原点より radius × 0.5 ＋ 0.3 上）
const FX_AT_MODEL := ["virus", "boss_virus"]
func fx_center() -> Vector3:
	if kind in FX_AT_MODEL and model != null and is_instance_valid(model):
		var box := ModelLib._aabb(model)
		if box.size.length() > 0.01:
			return model.global_transform * box.get_center()
	return global_position + Vector3.UP * (0.3 + radius * 0.5)


static func _fx_material(color: Color, alpha: float, billboard := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return m


## 5 つの とがりの ほし（画面に 平らな 形。r ＝ とがりの 先までの 半径 m、z ＝ 画面の 手前へ ずらす 量）
static func _star_mesh(r: float, z: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	for i in 10:
		var a := PI / 2.0 + TAU * i / 10.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(Vector3(cos(a) * rr, sin(a) * rr, z))
	for i in 10:
		st.add_vertex(Vector3(0.0, 0.0, z))
		st.add_vertex(pts[i])
		st.add_vertex(pts[(i + 1) % 10])
	return st.commit()
