class_name Enemy
extends HoverBody
## 敵（ばいきん・ウイルス）。種類ごとに動きが違う。
## take_hit() で HP が減り、0 で ぽん！と はじけて消える。ボスは boss.gd。

signal died(enemy: Enemy)

const CONFIG := {
	# roam：うろつく 広さ（m。すみかからの きょり）。むしばきんは は（歯）の すきまから あまり はなれない
	# face_player：船が この m より 近いと、顔（と ドリル）を 船へ ゆっくり 向ける（うごく 向きでは なく）。0 か なしで 向けない。
	#   前は うごく 向きだけを むき、は（歯）の かげで くらい せなかを 見せて「はいいろの 小石」に 見えた（ep01 の 見なおし）
	# big：場所の "big_enemies" に 書いた マーカーの 1 ぴき（大きい 1 ぴき）だけ 上書きする 値（make_big()）。むしばきんの 大きい
	#   1 ぴきは むしばの あなの 中に すむ（behavior "peek"：うごかない・ほかの むしばきんが いる あいだは あなの おくで まつ・
	#   1 回 当たると あなに もぐって また 出る。PEEK_* の 説明）
	"mushiba": {"hp": 1, "speed": 3.0, "radius": 0.7, "behavior": "wander", "touch_r": 0.9, "roam": [0.8, 2.6], "face_player": 12.0,
		"big": {"hp": 2, "scale": 1.5, "behavior": "peek", "touch_r": 1.25, "aim_extra": 3.0}},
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
var big := false               # 大きい 1 ぴき（make_big()）
var model_scale := 1.0         # モデルの ふだんの 大きさ（大きい 1 ぴきは CONFIG の big の scale）
## おくすりが とどく きょりに 足す m（CONFIG の "aim_extra"。Level.aim_range_for()）。あなの 大きい むしばきんは は（歯）の 上で
## 船より 3 m 高く、近くで うつと 頭が 画面の 上の 札に かくれる：うごかないので 遠くから うてる
var aim_extra := 0.0
var open_dir := Vector3.UP     # "peek"：あなの ひらく 向き（マーカーの 上。Level が 入れる）
## "peek"：ほかの てきが まだ いる あいだ あなの おくで まつ（うてない・矢印も ささない。Level が 見る）
var waiting := false
var peek_hits := 0             # "peek"：当たった 回数（テストが 見る）
## おくすりを 上へ むける いちばん 大きい 角（度。0 ＝ Player.SHOT_PITCH_MAX）。あなの 大きい むしばきんは は（歯）の 上に いて
## 船より 4 m ほど 高い：35° までだと 6 m より 近くからの たまが は（歯）の かべに 当たった（自動操縦で 268 発 0 回）
var shot_pitch_max := 0.0
const PEEK_PITCH := 65.0
var shot_aim_up := 0.0         # たまの ねらいを 上げる m（"peek" だけ。PEEK_AIM_UP）
var _peek := "wait"            # wait（まつ）→ rise（出る）→ out（出て いる）→ duck（もぐる）→ rise …
var _peek_t := 0.0
var _peek_k := 1.0             # 0 ＝ 出て いる、1 ＝ あなの おく
## 船へ 向く ときの いちばん はやい まわりかた（rad/s。約 170°/s）。まうしろから でも 1 びょうほどで ふりむく（くるっと まわらない）
const FACE_TURN_MAX := 3.0
## FACE_BLEND m の はばで、うごく 向き と 船の 向きを まぜる（face_player の 線を こえた ときに ぱっと かわらない）
const FACE_BLEND := 3.0


static func create(k: String) -> Enemy:
	var e := Enemy.new()
	e.kind = k
	return e


## 大きい 1 ぴきに する（add_child の 前に よぶ）。CONFIG の その 種類の "big" の 値で 上書き
func make_big() -> void:
	big = true


func _config() -> Dictionary:
	var c: Dictionary = CONFIG.get(kind, CONFIG["mushiba"]).duplicate()
	if big and c.has("big"):
		c.merge(c["big"], true)
		c["radius"] = float(c["radius"]) * float(c.get("scale", 1.0))
	return c


func _ready() -> void:
	super._ready()
	var c := _config()
	hp = c["hp"]
	max_hp = hp
	speed = c["speed"]
	radius = c["radius"]
	behavior = c["behavior"]
	face_player = float(c.get("face_player", 0.0))
	aim_extra = float(c.get("aim_extra", 0.0))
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
	model_scale = float(c.get("scale", 1.0)) if big else 1.0
	model.scale = Vector3.ONE * model_scale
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
	if gang:
		# むれは ゲームの 乱数を 使わない（足しても ほかの てきの うろうろが かわらない）
		_bob = gang_phase
		_gang_setup()
		return
	_bob = randf() * TAU
	if behavior == "peek":
		_peek_setup()
	else:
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


## おいはらわれた てきの 見た目：頭の 上を まわる 小さい ほし DIZZY_STARS こ（画面に むく。てきの 色と クリーム色）、
## 体を すこし 小さく（DIZZY_SHRINK）・左右に ふらふら（DIZZY_TILT rad）。ひきおわると 消える
const DIZZY_STARS := 3
const DIZZY_R := 0.55          # まわる 輪の 半径（m）
const DIZZY_UP := 0.55         # 頭の てっぺんから 上へ（m）
const DIZZY_SPIN := 4.0        # まわる はやさ（rad/秒）
const DIZZY_STAR := 0.5        # ほしの 大きさ（_star_mesh の 倍率）
const DIZZY_SHRINK := 0.85
const DIZZY_TILT := 0.22
const DIZZY_MIN_PX := 30.0     # ほし 1 つの 画面での はば（720 px の とき）は この px より 小さく しない（遠い ほど 輪ごと 大きく）
const DIZZY_MAX_SCALE := 3.0
var _dizzy: Node3D
## 遠くでも ほしが 読める 大きさに（カメラからの きょりで 輪ごと 大きく する。前は 10〜15 px で 見えなかった）
func _dizzy_fit() -> void:
	if _dizzy == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var d := maxf(cam.global_position.distance_to(_dizzy.global_position), 0.1)
	var vh := get_viewport().get_visible_rect().size.y
	var px := 0.62 * DIZZY_STAR * vh / (2.0 * tan(deg_to_rad(cam.fov) * 0.5) * d)
	var want := DIZZY_MIN_PX * vh / 720.0
	var k := clampf(want / maxf(px, 0.01), 1.0, DIZZY_MAX_SCALE)
	# 体（model）は DIZZY_SHRINK で 小さい：輪は 体と べつに 大きさを きめる
	_dizzy.scale = Vector3.ONE * k


## 画面での ほし 1 つの はば（px。テストが 見る）
func dizzy_star_px() -> float:
	var cam := get_viewport().get_camera_3d()
	if _dizzy == null or cam == null:
		return 0.0
	var d := maxf(cam.global_position.distance_to(_dizzy.global_position), 0.1)
	return 0.62 * DIZZY_STAR * _dizzy.scale.x * get_viewport().get_visible_rect().size.y / (2.0 * tan(deg_to_rad(cam.fov) * 0.5) * d)
func _show_dizzy(on: bool) -> void:
	if not on:
		if _dizzy != null:
			_dizzy.queue_free()
			_dizzy = null
		return
	if _dizzy != null:
		return
	_dizzy = Node3D.new()
	_dizzy.name = "Dizzy"
	add_child(_dizzy)
	var top := radius
	if model != null:
		var box := ModelLib._aabb(model)
		if box.size.length() > 0.01:
			top = (box.position.y + box.size.y) * model_scale
	_dizzy.position = Vector3(0.0, top + DIZZY_UP, 0.0)
	# 色は あかるい 黄色と クリーム色（前は てきの むらさきで、むらさきの 体の 上で 見えなかった）
	var tint := Color("#FFD93D")
	var star_out := _star_mesh(0.62 * DIZZY_STAR, 0.0)
	var star_in := _star_mesh(0.46 * DIZZY_STAR, 0.02 * DIZZY_STAR)
	var outline := _fx_material(Color.WHITE, 1.0, true)
	for i in DIZZY_STARS:
		var a := TAU * float(i) / DIZZY_STARS
		var st := Node3D.new()
		st.position = Vector3(cos(a) * DIZZY_R, 0.0, sin(a) * DIZZY_R)
		st.add_to_group("dizzy_star")
		_dizzy.add_child(st)
		for pair in [[star_out, outline], [star_in, _fx_material(tint if i % 2 == 0 else Color("#FFF1B8"), 1.0, true)]]:
			var mi := MeshInstance3D.new()
			mi.mesh = pair[0]
			mi.material_override = pair[1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			st.add_child(mi)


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
var _recoil_move := RECOIL_MOVE
func touched_ship(player: Node3D, hurt_now: bool) -> void:
	if recoil > 0.0:
		return
	recoil = RECOIL
	if hurt_now and behavior == "chase":
		recoil = RECOIL_HURT_CHASE
		_let_go = true
	_start_recoil(player, recoil, RECOIL_MOVE)


## おいはらう（おいかける てき（chase）に おくすりが 当たって、まだ やっつけて いない とき。take_hit が よぶ）。
## 前は ちかちか する だけで おいかけ つづけ、0.2〜0.5 秒 あとに ハートを へらした（「おいはらおう！」と 言って いるのに）。
## いまは ふれて ハートを へらした ときと 同じ ながさ ひき（RECOIL_HURT_CHASE 秒。そのあいだ ふれても へらない：
## player.gd の touch_excused の "recoil"）、はじめの FLEE_MOVE 秒は FLEE_SPEED 倍の はやさで 船の すすむ 線の よこへ にげる
## （せなかを 船に むける）。にげて いる あいだ 頭の 上で 小さい ほしが まわる（DIZZY_*：くる てきと ちがう 見た目）。
## そのあとも 船が LET_GO_FAR m より はなれるまで おいかけない。もう 1 回 当たると やっつけ
const FLEE_MOVE := 1.6
const FLEE_SPEED := 1.5
var driven_off := false        # おくすりで おいはらわれて ひいて いる あいだ（テストが 見る）
var drive_offs := 0            # おいはらった 回数（テストが 見る）
func _drive_off() -> void:
	var player := _player()
	if player == null:
		return
	recoil = RECOIL_HURT_CHASE
	_let_go = true
	driven_off = true
	drive_offs += 1
	_start_recoil(player, recoil, FLEE_MOVE)
	_spawn_hit_fx()
	_show_dizzy(true)
	_dizzy_fit()




func _start_recoil(player: Node3D, length: float, move_len: float) -> void:
	_recoil_len = length
	_recoil_move = move_len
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
	var roam: Array = _config().get("roam", [2.0, 6.0])
	var r := randf_range(float(roam[0]), float(roam[1]))
	_wander_target = home + Vector3(cos(a) * r, 0, sin(a) * r)
	_wander_t = randf_range(1.5, 3.5)


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if gang:
		_gang_step(delta)
		return
	if behavior == "peek":
		_peek_step(delta)
		return
	hover_step(delta)
	var player := _player()
	var move := Vector3.ZERO
	if recoil > 0.0:
		recoil -= delta
	var recoiling := recoil > 0.0
	if driven_off and not recoiling:
		driven_off = false
		_show_dizzy(false)
	if recoiling and recoil > _recoil_len - _recoil_move:
		move = _recoil_dir * speed * (FLEE_SPEED if driven_off else 1.2)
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
			want = _pool_clear_route(global_position, want)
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
	var shrink := DIZZY_SHRINK if driven_off else 1.0
	if _flash > 0.0:
		_flash -= delta
		model.scale = Vector3.ONE * model_scale * shrink * (1.0 + _flash * 0.6)
	else:
		model.scale = Vector3.ONE * model_scale * shrink
	if driven_off:
		model.rotation.z = sin(_bob * 2.3) * DIZZY_TILT
		if _dizzy != null:
			_dizzy.rotation.y += delta * DIZZY_SPIN
			_dizzy_fit()
	elif model.rotation.z != 0.0:
		model.rotation.z = 0.0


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
## まわる てき（orbit。ピロリきん）は いえきの いけの 上へ 行かない：水の ふち（radius）から POOL_CLEAR m 外を とおる。
## 前は かべの さいぼうへ むかう とちゅうで いけを よこぎり、いけの そばの さいぼうを まわる 輪が ふちに かかった。
## 矢印に ついて いって うつ 子が いけに 入り、やっつけた ぽん！と「いえきだ！」が いっしょに 出て ハートが へった（見なおし 3 の 9）
## 3 m だと 輪が 大きく なって ↑ だけの 子に ぶつかる ことが ふえた（16 向きで ピロリきんの ハート 7 → 14）。2 m で 32 向き 49 → 50
const POOL_CLEAR := 2.0
var _pools: Array = []
var _pools_found := false
## from から want へ むかう 道が いけの あぶない 円（radius ＋ POOL_CLEAR）に かかる ときの かわりの 行き先：
## want が 円の 中なら 円の ふちへ おしだし、道が 円を よこぎるなら 円に ふれる 線（接線）の 先へ
func _pool_clear_route(from: Vector3, want: Vector3) -> Vector3:
	if not _pools_found:
		_pools_found = true
		for h in get_tree().get_nodes_in_group("hazard"):
			if h is HazardPool and (level == null or level.is_ancestor_of(h)):
				_pools.append(h)
	if _pools.is_empty():
		return want
	var a := Vector2(from.x, from.z)
	var b := Vector2(want.x, want.z)
	for pool in _pools:
		if not is_instance_valid(pool):
			continue
		var c := Vector2(pool.global_position.x, pool.global_position.z)
		var R: float = float(pool.radius) + POOL_CLEAR
		if b.distance_to(c) < R:
			var out := (b - c).normalized() if b.distance_to(c) > 0.01 else (a - c).normalized()
			b = c + out * R
	for pool in _pools:
		if not is_instance_valid(pool):
			continue
		var c := Vector2(pool.global_position.x, pool.global_position.z)
		var R: float = float(pool.radius) + POOL_CLEAR
		var ab := b - a
		var L := ab.length()
		if L < 0.3:
			break
		var d := ab / L
		var ac := c - a
		var dist := ac.length()
		if dist < R:
			# もう 円の 中（はじめの 場所が 円の 中・よこから おされた）：いちばん 近い 外へ
			var o := (a - c).normalized() if dist > 0.01 else Vector2(1, 0)
			b = c + o * (R + 0.3)
			break
		var t := ac.dot(d)
		if t <= 0.0 or t >= L or (a + d * t).distance_to(c) >= R:
			continue
		var side := 1.0 if d.cross(ac) > 0.0 else -1.0
		var ang := asin(clampf(R / dist, 0.0, 1.0))
		b = a + (ac / dist).rotated(-ang * side) * maxf(sqrt(maxf(dist * dist - R * R, 0.0)), 2.0)
		break
	return Vector3(b.x, want.y, b.y)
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


## さいごに てきに おくすりが 当たった（やっつけた ことも ふくむ）ときの 物理の コマと、その ときの 船の 場所。
## いえきの いけ（hazard_pool.gd の KILL_GRACE）が 見る：いけの ふちで やっつけた すぐ あとに ハートを へらさない
static var last_win_frame := -1000000
static var last_win_ship := Vector3.INF
func _note_win() -> void:
	last_win_frame = Engine.get_physics_frames()
	var p := _player()
	last_win_ship = p.global_position if p != null else Vector3.INF


func take_hit(amount: int, from: Vector3 = Vector3.INF) -> void:
	if not alive:
		return
	# あなの 大きい むしばきんは まつ・もぐる あいだ 当たらない。ほかの てきの targetable は「ねらえるか」だけ：だいおうは
	# いつも false で、おくすり（ふたが ひらいた とき）と たいあたりは boss.gd が きめて ここへ くる（ここで はじくと たおせない）
	if behavior == "peek" and not targetable:
		return
	if gang:
		_gang_shot()
		return
	_note_win()
	hp -= amount
	if behavior == "peek":
		_peek_hit()
		if hp <= 0:
			_die()
		return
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
		if behavior == "chase" and fair_touch():
			_drive_off()


func _die() -> void:
	alive = false
	driven_off = false
	_show_dizzy(false)
	targetable = false
	collision_layer = 0
	collision_mask = 0
	touch.set_deferred("monitorable", false)
	touch.remove_from_group("enemy_touch")
	if hit_area:
		hit_area.set_deferred("monitorable", false)
		hit_area.remove_from_group("enemy_hit")
	remove_from_group("enemy")
	Sfx.play("defeat", 1.0 if gang else randf_range(0.95, 1.1))
	died.emit(self)
	# やっつけた 見た目（約 0.5 びょう。ミッションの 数と died は 上で もう すんで いる）：
	# モデルが ぎゅっと つぶれて ぽんと ふくらみ、きえる。そこへ ふわっと けむりの 玉と わ、てきの 色の ほし
	var t := create_tween()
	t.tween_property(model, "scale", Vector3(1.45, 0.5, 1.45) * model_scale, 0.08).set_ease(Tween.EASE_OUT)
	t.tween_property(model, "scale", Vector3.ONE * 1.55 * model_scale, 0.09).set_ease(Tween.EASE_OUT)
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
	if gang:
		ring_r = minf(ring_r, GANG_POP_R)   # むれは ほかの てきと なかまの すぐ そば：わが となりの 顔に かぶさらない 大きさ
	# あなの 大きい むしばきん（話の おわり）：わと ほしを は（歯）の カメラがわに 出し、画面で 題の 札の 下・画面の 中に おさまる
	# 大きさに する（_finale_fx_fit）。ほしは カメラの 面で まわりへ ひろげる（上へ とぶと 題の うしろ）
	var finale := behavior == "peek" and cam != null
	var star_r := 0.0
	if finale:
		center = finale_fx_center(cam)
		fx.global_position = center
		var fit := _finale_fx_fit(cam, center)
		ring_r = minf(ring_r, fit)
		star_r = ring_r * 0.85
		# HUD が この あいだ 題と ミッションの わくを どける（hud.gd の _focus_under_missions）
		fx.add_to_group("focus_fx")
		fx.set_meta("focus_r", ring_r)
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
		if finale:
			dir = (cam.global_transform.basis.x * cos(a) + cam.global_transform.basis.y * sin(a)).normalized()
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
		if finale:
			dist = star_r * rng.randf_range(0.8, 1.0)
		tw.tween_property(st, "position", dir * dist, DEFEAT_FX_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(st, "scale", Vector3.ONE * rng.randf_range(0.9, 1.2) * sqrt(k), 0.12).set_ease(Tween.EASE_OUT)
		tw.tween_property(st, "scale", Vector3.ONE * 0.05, DEFEAT_FX_TIME - 0.15).set_delay(0.15).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(fx.queue_free)


const FINALE_FX_FRONT := 1.2    # 大きい むしばきんの ぽん！の まん中を カメラの ほうへ 体の 半径の この 倍（は（歯）の 前に 出す）
const FINALE_FX_TOP := 110.0    # わと ほしは 画面の 上から この px より 下（題の 札は 〜78 px）
const FINALE_FX_EDGE := 24.0    # 画面の よこの はしから この px より 中
const FINALE_FX_BOTTOM := 190.0 # 画面の 下から この px より 上（ピコの ふきだし「むしばきんを ぜんぶ やっつけた！」の 帯を のこす）
const FINALE_FX_MIN := 1.4      # どんなに せまくても この m（話の おわりの ぽん！が 見える 大きさ）
## まん中 center の わの 半径（m）を、画面の 上で 題の 札の 下・画面の 中に おさまる 大きさに する
static func _finale_fx_fit(cam: Camera3D, center: Vector3) -> float:
	var vs := cam.get_viewport().get_visible_rect().size
	if cam.is_position_behind(center):
		return FINALE_FX_MIN
	var sp := cam.unproject_position(center)
	var room := minf(minf(sp.y - FINALE_FX_TOP, vs.y - FINALE_FX_BOTTOM - sp.y), minf(sp.x - FINALE_FX_EDGE, vs.x - FINALE_FX_EDGE - sp.x))
	var depth := -(cam.global_transform.affine_inverse() * center).z
	var m_per_px := 2.0 * depth * tan(deg_to_rad(cam.fov) * 0.5) / maxf(vs.y, 1.0)
	return maxf(room * m_per_px, FINALE_FX_MIN)


## 話の おわりの ぽん！の まん中（は（歯）の カメラがわ）
func finale_fx_center(cam: Camera3D) -> Vector3:
	var c := fx_center()
	if cam == null or cam.global_position.distance_to(c) < 0.1:
		return c
	return c + (cam.global_position - c).normalized() * radius * model_scale * FINALE_FX_FRONT


## あなの 大きい むしばきんが 出て いる あいだ、画面で 見て ほしい 四角：体と、やっつけた ときに ぽん！の わが ひろがる ところ
## （_finale_fx_fit の 大きさ）。HUD が 題・ミッションの わくを どけ、ピコの ふきだしが よける（hud.gd の focus_box）。
## ほかの てき・まって いる あいだ・カメラの うしろでは 空
func finale_box(cam: Camera3D) -> Rect2:
	if behavior != "peek" or not alive or waiting or cam == null:
		return Rect2()
	var b := screen_box(cam)
	if not b.has_area():
		return Rect2()
	var c := finale_fx_center(cam)
	if cam.is_position_behind(c):
		return b
	var sp := cam.unproject_position(c)
	var rpx := cam.unproject_position(c + cam.global_transform.basis.x * _finale_fx_fit(cam, c)).distance_to(sp)
	return b.merge(Rect2(sp - Vector2(rpx, rpx), Vector2(rpx, rpx) * 2.0))


## やっつけた 見た目の 大きさの 倍率：FX_AT_MODEL の てきは モデルの はこの 半分（いちばん 長い 辺）÷ 1.2 m（1 〜 2.5）。
## ウイルス（0.63 m）は 1 の まま、だいおう（2.4 m）は 2（わと ほしが 体の 外に 出る）。ほかの てきは 1
func fx_size() -> float:
	if big:
		return model_scale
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
	if behavior == "peek":
		return global_position + Vector3.UP * radius * 0.3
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


# ---------------------------------------------------------------- "peek"（あなの 中の 大きい 1 ぴき）
## あなの 中の 大きい むしばきん：うごかない（ゆかを さがさず、マーカー（あなの 中心）から あなの ひらく 向き open_dir に
## 出たり もぐったり する）。ほかの てきが みんな いなく なるまで あなの おくで まち（waiting。てっぺんと 目だけ 見える。
## うてない・矢印も ささない・ふれない）、さいごの 1 ぴきに なると PEEK_RISE 秒で 出て くる（矢印が ここへ つれて くる）。
## 1 回 当たると：ちかちか・ほし・「ポコッ」と あなへ もぐり（PEEK_DUCK 秒。うてない）、PEEK_RISE 秒で また 出て、
## つぎに 当たるまで 出た まま（まつ ことは あっても、タイミングを あわせて うたなくて よい）。2 回めで やっつけ。
## 船を おいかけない。ふれた ときの きまりは ほかの むしばきんと 同じ（player.gd の touch_excused）
## 出て いる ときの 体の まん中：あなの 中心から ひらく 向きへ 半径 × この 倍（体の 下は あなの 中）。前は 0.5（あなの 上に
## うかんで いた）：ゲームの カメラ（船の うしろ、見おろす 角 19 ど）から 見て 高すぎ、船が 6 m 手前で とまると 頭が 場所の
## 名前の 帯と ミッションの 札の 下に かくれた。いまは あなの ふちに こしかける 高さ（_check_tooth_frame が 見る）
const PEEK_OUT := -0.5
const PEEK_IN := -0.8           # まつ ときの 体の まん中（てっぺんと 目の 上が ふちから 出る）
const PEEK_DUCK_IN := -1.25     # もぐった ときの 体の まん中（あなの おくに 頭だけ。出て いる ときとの ちがいが 見える 深さ）
const PEEK_DUCK := 2.4
const PEEK_RISE := 0.7
const PEEK_WAIT_RISE := 2.0     # はじめて 出て くる ときは ゆっくり（さいごの 1 ぴきが 出て くるのを 見せる）
const PEEK_HIT_R := 1.25        # おくすりの 当たる 球の 半径（体の 半径 × この 倍）
const PEEK_HIT_UP := 1.3        # その 球の まん中を あなの ひらく 向きへ（体の 半径 × この 倍。体は あなに こしかけて いるので、
                                # 球の まん中は あなの 中心から 0.8 × 半径 上：体の 上と 顔の まえ）
## たまの ねらいを おくすりの 球の まん中より 上げる m（Player.shot_dir の shot_aim_up）。いまは 0：球を あなの ひらく 向きへ
## 置き（_peek_place）、よこの ねらいも 球へ 向けた（aim_point()）ので、まん中を ねらって 当たる。球を 動かす 前は、6 m より
## 近くからの たまが した（舌）がわの ふちを かすめて は（歯）に 当たった（自動操縦で 268 発 0 回）
const PEEK_AIM_UP := 0.0
func _peek_setup() -> void:
	collision_layer = 0          # あなの 中：船・ほかの てきと ぶつからない（当たりは touch と hit_area だけ）
	collision_mask = 0
	shot_pitch_max = PEEK_PITCH
	shot_aim_up = PEEK_AIM_UP
	# おくすりの 当たる 球は 体より 大きく、あなの ひらく 向きへ ずらす（たまは この 球の まん中を ねらう：Player.shot_dir）。
	# 体の まん中を ねらうと、した（舌）の まえの ほうからの たまが あなの ふち（は（歯））に 当たった（↑＋ちょんちょん 1 本で 60 びょう 0 回）
	set_hit_radius(radius * PEEK_HIT_R)
	_peek_set_hittable(false)
	_peek_k = 1.0
	_peek = "wait"
	waiting = true
	targetable = false
	_peek_place()


func _peek_others() -> bool:
	for e in get_tree().get_nodes_in_group("enemy"):
		if e != self and e is Enemy and e.alive and (level == null or e.get("level") == level):
			return true
	return false


func _peek_step(delta: float) -> void:
	_peek_t += delta
	match _peek:
		"wait":
			if not _peek_others():
				_peek = "rise"
				_peek_t = 0.0
				waiting = false
				Sfx.play("peek_out")   # さいごの 1 ぴきが 出て くる（音で「まだ いる」と わかる。矢印も ここへ 向く）
		"rise":
			# はじめて 出る ときは、カメラが あなを 見て いる あいだに 出る（見て いない うちは あなの おくで まつ。PEEK_HOLD_MAX 秒まで）
			if peek_hits == 0 and _peek_t <= delta + 0.0001 and _peek_hold < PEEK_HOLD_MAX and not _peek_in_view():
				_peek_hold += delta
				_peek_t = 0.0
			var dur := PEEK_WAIT_RISE if peek_hits == 0 else PEEK_RISE
			_peek_k = 1.0 - smoothstep(0.0, dur, _peek_t)
			if _peek_t >= dur:
				_peek = "out"
				_peek_k = 0.0
				_peek_set_hittable(true)
		"duck":
			_peek_k = minf(1.0, _peek_t / 0.18)
			if _peek_t >= PEEK_DUCK:
				_peek = "rise"
				_peek_t = 0.0
	if recoil > 0.0:
		recoil -= delta
	_peek_place()
	var player := _player()
	_bob += delta * (1.5 if _peek == "wait" else 3.0)
	model.position = open_dir * sin(_bob) * (0.05 if _peek == "wait" else 0.07)   # 出て いる ときも 小さく（頭が 上の 札に とどかない）
	if player != null:
		_face(player, Vector3.ZERO, delta)
	_peek_lean(delta)
	if _flash > 0.0:
		_flash -= delta
		# 当たった：よこに ぎゅっと つぶれて もどる
		var sq := _flash / 0.3
		model.scale = Vector3(1.0 + 0.35 * sq, 1.0 - 0.3 * sq, 1.0 + 0.35 * sq) * model_scale
	else:
		model.scale = Vector3.ONE * model_scale
	_count_seen(delta, player)


## 音（peek_out）の あと、はじめて 出て くるのは カメラが あなを 見て いる とき（画面の 中・PEEK_VIEW_R m より 近い）。
## 前は ほかの てきを たおした その コマから 2 秒で 出て、うしろを 向いて いる 子は 出て くる ところを 見なかった
## （--child の 走りで 出て いた 4 秒の うち 2 秒 近く 顔が 画面の 外）。見ない まま でも PEEK_HOLD_MAX 秒で 出る
const PEEK_HOLD_MAX := 6.0
const PEEK_VIEW_R := 20.0
const PEEK_VIEW_EDGE := Vector2(0.25, 0.1)   # 画面の はしから この 割合 より 内がわ（よこは まん中の 半分：左上の てびきの 下で 出はじめない）
var _peek_hold := 0.0
func _peek_in_view() -> bool:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return true
	var c := home
	if cam.is_position_behind(c) or cam.global_position.distance_to(c) > PEEK_VIEW_R:
		return false
	var vs := get_viewport().get_visible_rect().size
	var sp := cam.unproject_position(c)
	return Rect2(vs * PEEK_VIEW_EDGE, vs * (Vector2.ONE - 2.0 * PEEK_VIEW_EDGE)).has_point(sp)


## 出て いる あいだ（rise・out）の 顔の 向き：あなは は（歯）の 上と した（舌）の あいだへ ひらく（open_dir）ので、船の ほうを
## まっすぐ 見ると、船が あなの よこに いる とき 手前の ふちが 片目を かくした（見なおし 3 の 6。--finale-log で 両目が 見えた コマは
## 子の 走りで 0〜45 ％）。よこは カメラの 向きから ひらく 向きへ PEEK_YAW_MAX まで よせ、たては カメラを 見上げる（＋ PEEK_LEAN）。
## 体の 高さ（PEEK_OUT・あなの 高さ）は かえない（CLAUDE.md：上げると 画面の 上の 札に かくれた）
const PEEK_LEAN := 0.35          # カメラを 見上げる 角に 足す rad
const PEEK_LEAN_MAX := 0.7      # 見上げる いちばん 大きい 角（rad）
const PEEK_YAW_MAX := deg_to_rad(45.0)   # これ より よせると 遠い ほうの 目が 体の うらへ まわる
const PEEK_TURN := 4.0          # むきが かわる はやさ（1/秒）
var peek_lean := 0.0            # いまの 見上げる 角（テストが 見る）
var _peek_open_w := 0.0         # ひらく 向きへ よせる 割合（0〜1。出はじめに なめらかに）
func _peek_lean(delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var on := cam != null and _peek != "wait" and not waiting
	var k := 1.0 - exp(-PEEK_TURN * delta)
	var want := 0.0
	if on:
		var to := cam.global_position - model.global_position
		want = clampf(atan2(to.y, maxf(Vector2(to.x, to.z).length(), 0.1)) + PEEK_LEAN, 0.0, PEEK_LEAN_MAX)
	peek_lean = lerpf(peek_lean, want, k)
	model.rotation.x = peek_lean
	# よこの 向きは まって いる あいだも（出はじめから 両目が ふちの 上に 来る）
	_peek_open_w = lerpf(_peek_open_w, 1.0 if cam != null else 0.0, k)
	if _peek_open_w < 0.001 or cam == null:
		return
	var tc := cam.global_position - global_position
	var oh := Vector3(open_dir.x, 0.0, open_dir.z)
	if Vector2(tc.x, tc.z).length() < 0.1 or oh.length() < 0.1:
		return
	var ys := HoverBody.yaw_for(Vector3(tc.x, 0.0, tc.z).normalized())
	var yo := HoverBody.yaw_for(oh.normalized())
	var dy := clampf(angle_difference(ys, yo), -PEEK_YAW_MAX, PEEK_YAW_MAX)
	model.rotation.y = lerp_angle(model.rotation.y, ys + dy, _peek_open_w)


## ねらえる・当たる・ふれる を まとめて きりかえる（まつ・もぐる あいだは どれも なし）
func _peek_set_hittable(on: bool) -> void:
	targetable = on
	touch.set_deferred("monitorable", on)
	if hit_area != null:
		hit_area.set_deferred("monitorable", on)


func _peek_place() -> void:
	var k := lerpf(PEEK_OUT, PEEK_IN if peek_hits == 0 else PEEK_DUCK_IN, _peek_k)
	global_position = home + open_dir * radius * k
	# おくすりの 球は 毎コマ ひらく 向きへ（_peek_setup の ときは まだ open_dir が 入って いない：Level が add_child の あとで 入れる。
	# 前は いつも まうえに ずれて いて、した（舌）がわの ふちを ひくく した あなでは は（歯）の やまに かくれた）
	if hit_area != null:
		hit_area.global_position = global_position + open_dir * radius * PEEK_HIT_UP


## たまの よこの ねらい（Player._shoot）。"peek" は おくすりの 球（あなの 外がわ）、ほかは 体の まん中
func aim_point() -> Vector3:
	if behavior == "peek" and hit_area != null:
		return hit_area.global_position
	return global_position


## モデルの はこが 画面に うつる 四角（カメラの うしろなら 大きさ 0）。Level.focus_rect() が 使う
func screen_box(cam: Camera3D) -> Rect2:
	if cam == null or model == null or not is_instance_valid(model):
		return Rect2()
	var b := ModelLib._aabb(model)
	if b.size.length() < 0.01:
		return Rect2()
	var out := Rect2()
	for i in 8:
		var p: Vector3 = model.global_transform * b.get_endpoint(i)
		if cam.is_position_behind(p):
			return Rect2()
		var sp := cam.unproject_position(p)
		out = Rect2(sp, Vector2.ZERO) if i == 0 else out.expand(sp)
	return out


## 1 回め：もぐる（ほしと 音で「きいた」が わかる）。2 回めは _die()
func _peek_hit() -> void:
	peek_hits += 1
	_flash = 0.3
	if hp > 0:
		Sfx.play("hit", 0.9)
		_spawn_hit_fx()
		_peek = "duck"
		_peek_t = 0.0
		_peek_set_hittable(false)


## 当たった ときの 小さい ほし（やっつけた ときの ほしの 半分。けむりと わは なし）
func _spawn_hit_fx() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var fx := Node3D.new()
	fx.name = "HitFx"
	parent.add_child(fx)
	fx.global_position = global_position   # 体の まん中（fx_center は すこし 上）
	# 色は あかるい 黄色と クリーム色（前は てきの むらさきで、むらさきの 体の 上で 見えなかった）
	var tint := Color("#FFD93D")
	var star_out := _star_mesh(0.62, 0.0)
	var star_in := _star_mesh(0.46, 0.02)
	var outline := _fx_material(Color.WHITE, 1.0, true)
	var rng := RandomNumberGenerator.new()
	var tw := fx.create_tween()
	tw.set_parallel(true)
	# ほしは カメラの 面で 左右に ひらたく ひろげ、すこし カメラの ほうへ（前は あなの ひらく 向き（上）へ とび、ゲームの カメラでは
	# 画面の 上の はしから 出て さきっぽしか 見えなかった。_check_tooth_frame が 5 つとも 画面の 中・札の 外を 見る）
	var cam := get_viewport().get_camera_3d()
	var right := cam.global_transform.basis.x if cam != null else Vector3.RIGHT
	var cup := cam.global_transform.basis.y if cam != null else Vector3.UP
	var back := cam.global_transform.basis.z if cam != null else Vector3.BACK
	for i in HIT_STARS:
		var st := Node3D.new()
		fx.add_child(st)
		st.add_to_group("hit_star")
		var a := deg_to_rad(HIT_STAR_FROM + (HIT_STAR_TO - HIT_STAR_FROM) * (float(i) + rng.randf_range(-0.15, 0.15)) / float(HIT_STARS - 1))
		var dir := (right * cos(a) + cup * minf(sin(a), 0.0) * HIT_STAR_FLAT + back * 0.2).normalized()
		for pair in [[star_out, outline], [star_in, _fx_material(tint if i % 2 == 0 else Color("#FFF1B8"), 1.0, true)]]:
			var mi := MeshInstance3D.new()
			mi.mesh = pair[0]
			mi.material_override = pair[1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			st.add_child(mi)
		st.scale = Vector3.ONE * 0.2
		tw.tween_property(st, "position", dir * rng.randf_range(HIT_STAR_DIST * 0.85, HIT_STAR_DIST), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(st, "scale", Vector3.ONE * 0.9, 0.1).set_ease(Tween.EASE_OUT)
		tw.tween_property(st, "scale", Vector3.ONE * 0.05, 0.3).set_delay(0.15).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(fx.queue_free)
const HIT_STARS := 5
const HIT_STAR_FROM := -30.0    # ほしの とぶ 向き（カメラの 面で、みぎ ＝ 0 ど、上 ＝ 90 ど）：みぎ ななめ下 から ひだり ななめ下 まで
const HIT_STAR_TO := 210.0      # の おうぎ（上の 半分は よこへ ひらたく、まん中の 1 つは カメラの ほうへ。まっすぐ 下は は（歯）の 中）
const HIT_STAR_FLAT := 0.3      # 下へ ひろがるのは よこの この 倍。上へは ひろげない（上へ とぶと 画面の 上の 場所の 名前の 帯に 入る。
                                # 0.45・0.25・0.12 でも 1 つが 帯に とどいた）
const HIT_STAR_DIST := 1.7


# ---------------------------------------------------------------- "gang"（しょうちょうの おわりの あくだまきんの むれ。gut_finale.gd）
## 話の おわりに ゴールの 前を ふさぐ むれの 1 ぴき（GutFinale が 作って 動かす。add_child の 前に gang = true）。
## 出る まで（gang_state "hidden"）は 遊びに いない：見えない・グループ enemy に 入らない・当たらない・ふれない・矢印も ささない。
## 出て からも 船の ハートは へらさない（ふれる 球 touch は いつも はたらかない。player.gd の touch_excused も "finale"）。
## おくすりが 当たると ふらふら（ほし）に なるだけ（gang_soft）：やっつけるのは おうえんした ぜんだまきんの たいあたり（gang_ram）。
## たいあたりで くるくる まわって ちぢみ、ぽん！と 消える（ふらふらに して あれば すぐ、なければ GANG_DIZZY 秒 まわって から）
var gang := false
var gang_state := "hidden"     # hidden → rise → hold → spin → gone
var gang_soft := false         # おくすりで ふらふら（つぎの たいあたりで すぐ 消える）
var gang_spot := Vector3.ZERO  # 立つ 所（ゆかの 上の 体の まん中。GutFinale が 入れる）
var gang_look := Vector3.ZERO  # 顔を むける 点（船）
var gang_phase := 0.0          # ゆれの 位相（GutFinale が 入れる。乱数は 使わない）
var _gang_t := 0.0
const GANG_RISE := 0.9          # ゆかから 出て くる 秒
const GANG_SINK := 1.8          # 出る 前の 体の まん中は ゆかより この m 下
const GANG_DIZZY := 1.3         # ふらふらで ない ときの たいあたりから 消えるまでの 秒
const GANG_SPIN := 14.0         # たいあたりの あと まわる はやさ（rad/秒）
const GANG_SHRINK := 0.55       # 消える 前に この 大きさまで ちぢむ
const GANG_POP_R := 1.4         # 消える ときの わの 半径（m。ふつうは 3.4 で、10 m 先でも 350 px に なり なかまの 顔に かぶさった）
const GANG_SWAY := 0.45         # ふさいで いる あいだ よこに ゆれる m（「とおさないぞ」）


func _gang_setup() -> void:
	visible = false
	targetable = false
	collision_layer = 0
	collision_mask = 0
	remove_from_group("enemy")
	touch.monitorable = false
	touch.remove_from_group("enemy_touch")
	if hit_area == null:
		set_hit_radius(float(_config()["touch_r"]) + 0.35)   # おくすりだけが 当たる 球（体より すこし 大きく）
	hit_area.monitorable = false
	hit_area.remove_from_group("enemy_hit")


## 出て くる（GutFinale が よぶ）
func gang_rise() -> void:
	if gang_state != "hidden":
		return
	gang_state = "rise"
	_gang_t = 0.0
	visible = true
	add_to_group("enemy")
	hit_area.monitorable = true
	hit_area.add_to_group("enemy_hit")
	_gang_place(0.0)


## うごける（出おわった）。ねらえるのは 出おわって から
func gang_active() -> bool:
	return gang_state == "hold" or gang_state == "rise"


func _gang_step(delta: float) -> void:
	_gang_t += delta
	_bob += delta * 3.0
	match gang_state:
		"hidden":
			return
		"rise":
			var k := smoothstep(0.0, GANG_RISE, _gang_t)
			_gang_place(k)
			# ぽんと ふくらむ（さいごの 3 わりで 1.2 → 1）
			var pop := 1.0 + 0.2 * sin(clampf((_gang_t - GANG_RISE * 0.6) / (GANG_RISE * 0.4), 0.0, 1.0) * PI)
			model.scale = Vector3.ONE * model_scale * maxf(k, 0.3) * pop
			if _gang_t >= GANG_RISE:
				gang_state = "hold"
				_gang_t = 0.0
				targetable = true
		"hold":
			_gang_place(1.0)
			var shrink := DIZZY_SHRINK if gang_soft else 1.0
			var fl := 1.0 + maxf(_flash, 0.0) * 0.6
			model.scale = Vector3.ONE * model_scale * shrink * fl
		"spin":
			_gang_place(1.0)
			var u := clampf(_gang_t / maxf(_gang_spin_len, 0.01), 0.0, 1.0)
			model.rotation.y += delta * GANG_SPIN * (0.5 + u)
			model.rotation.z = sin(_bob * 2.3) * DIZZY_TILT
			model.scale = Vector3.ONE * model_scale * lerpf(DIZZY_SHRINK, GANG_SHRINK, u)
			if _dizzy != null:
				_dizzy.rotation.y += delta * DIZZY_SPIN
				_dizzy_fit()
			if _gang_t >= _gang_spin_len:
				gang_state = "gone"
				_die()
			return
	if _flash > 0.0:
		_flash -= delta
	if gang_soft:
		model.rotation.z = sin(_bob * 2.3) * DIZZY_TILT
		if _dizzy != null:
			_dizzy.rotation.y += delta * DIZZY_SPIN
			_dizzy_fit()
	# 顔は 船へ
	var to := gang_look - global_position
	to.y = 0.0
	if to.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, HoverBody.yaw_for(to.normalized()), minf(1.0, 6.0 * delta))


## 立つ 所へ（k ＝ 0 は ゆかの 下、1 は 立つ 所）。ゆれは 立って から
func _gang_place(k: float) -> void:
	var sway := 0.0
	if gang_state == "hold" and not gang_soft:
		sway = sin(_bob * 0.7) * GANG_SWAY
	var side := Vector3.ZERO
	var to := gang_look - gang_spot
	to.y = 0.0
	if to.length() > 0.1:
		side = Vector3(-to.z, 0.0, to.x).normalized()
	global_position = gang_spot + Vector3.DOWN * GANG_SINK * (1.0 - k) + side * sway
	model.position.y = sin(_bob) * 0.12 * k


## おくすりが 当たった：ふらふらに なる（やっつけない）
var gang_shots := 0             # 当たった 回数（テストが 見る）
func _gang_shot() -> void:
	if gang_state != "hold" and gang_state != "rise":
		return
	_note_win()
	gang_shots += 1
	_flash = 0.3
	Sfx.play("hit", 1.2)
	if not gang_soft:
		gang_soft = true
		_spawn_hit_fx()
		_show_dizzy(true)
		_dizzy_fit()


## ぜんだまきんの たいあたり（GutFinale が よぶ）。ふらふらなら すぐ、ちがえば GANG_DIZZY 秒 まわって 消える
var _gang_spin_len := GANG_DIZZY
func gang_ram() -> void:
	if gang_state == "spin" or gang_state == "gone" or gang_state == "hidden":
		return
	_gang_spin_len = 0.25 if gang_soft else GANG_DIZZY
	gang_state = "spin"
	_gang_t = 0.0
	targetable = false
	remove_from_group("enemy")   # もう ねらわない（矢印・自動操縦・ほかの なかまが 見ない）
	hit_area.set_deferred("monitorable", false)
	hit_area.remove_from_group("enemy_hit")
	_spawn_hit_fx()
	_show_dizzy(true)
	_dizzy_fit()


## 消えた（やっつけた。_die の あとも true）
func gang_gone() -> bool:
	return gang_state == "gone" or not alive
