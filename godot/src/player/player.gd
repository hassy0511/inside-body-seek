class_name Player
extends HoverBody
## ミクロごう（プレイヤー）。
## 操作：移動、action（おくすり／おうえん）、dash。
## ひろい 場所（arena・rooms）は のりもの みたいに うごかす：←→ で その場で むきを かえ、↑ で まえへ、↓ で ゆっくり うしろへ。
## カメラは いつも 船の うしろに つくので、まわると 景色が まわる。
## くだ（tube）は カメラ基準：カメラが 道の むきを むき、←→ で くだを よこぎる。
## ハートは 3 つ。0 になると最後のチェックポイントへ戻る（ゲームオーバーなし）。

signal hearts_changed(hearts: int)
signal hurt_happened
signal respawned
## ねんえきの バリアの かずが かわった（n ＝ のこり。why："start" ＝ もって きた ぶんを はじめに つけた・"used" ＝ いえきの いけで 1 まい つかった）
signal barrier_changed(n: int, why: String)

const MAX_HEARTS := 3
const SPEED := 9.0
const DASH_SPEED := 14.0
const ACCEL := 32.0
const SHOT_COOLDOWN := 0.32
## のりものの 操作（ひろい 場所）。まわる はやさは 1 びょう おすと 約 110 ど（半回転は 1.7 びょう）
const TURN_SPEED := 2.0
const TURN_ACCEL := 18.0      # まわりはじめ（rad/s²）。ちょんと おしても くるっと ならない
const TURN_STOP := 40.0       # はなしたら すぐ とまる（いきすぎは 2 ど くらい）
const BACK_RATE := 0.45       # うしろへは まえの 半分より おそく
const AIM_CONE := 40.0        # のりものの ときの じどうで ねらう はんい（船の まえ ±ど）
const Projectile := preload("res://src/player/projectile.gd")

var hearts := MAX_HEARTS
var inventory: Array[String] = []
var heading := Vector3.FORWARD
var control_enabled := true
var speed_mult := 1.0
var external_push := Vector3.ZERO
## なみ（ぜんどううんどう）に のって いる あいだ、この むきに この はやさ（m/s）より おそく ならない（毎フレーム 0 に もどる。peristalsis.gd が 入れる）
var carry_dir := Vector3.ZERO
var carry_speed := 0.0
## なみに のって いる あいだは 前への はやさを なみと ぴったり 同じに する（↑ も ↓ も きかない。しょくどう）。毎フレーム 0 に もどる
var carry_exact := false
## やわらかい ものに ぶつかって ゆっくりに なって いる のこりの 秒（ハートは へらない）
var slow_time := 0.0
const SLOW_MULT := 0.45
const TUBE_START_GUARD := 2.5   # くだの 場所：道の はじめから この m までは うしろへ すすめない（はじめが ひらいた くだ（ちの くだ・はな）から おちない）
## いまの まわる はやさ（rad/s。ひだりまわりが ＋）
var turn_rate := 0.0
var invulnerable := 0.0
const CLEAR_SAFE := 1.0e8      # invulnerable が これより 大きい ＝ クリアの あと（ちかちか しない）
var shot_timer := 0.0
var level: Node = null
var camera: Node3D = null
var model: Node3D
var arrow: Node3D
## 矢印の 向き（rad。0 ＝ 画面の 上 ＝ まえ、＋ ＝ 右、±π ＝ うしろ）。テストが 見る
var arrow_angle := 0.0
const ARROW_Y := 1.6
const ARROW_NEAR := 7.0          # この m より 近くて
const ARROW_NEAR_ANGLE := 0.45   # まえ ±26° に ある 行き先には 矢印を 出さない
const ARROW_REF_DEPTH := 4.8     # ふつうの カメラ（うしろ 5.2 m）から 矢印までの ふかさ（約 4.9 m）より 少し 小さく：ひろい ところでは 大きさ そのまま
const ARROW_HALF := 0.06         # 矢じるしの 大きさの 半分（画面の 高さの わり。ひろい ところで 約 80 px ÷ 2 ÷ 720）
const ARROW_EDGE := 0.09         # 矢印の まんなかを 画面の はしから 高さの この わり 内がわに たもつ（矢じるしの 半分より 大きく）
## 行き先が うしろの とき（ひろい 場所）：「ふりかえる」の 矢印に かわる 角（まえ 0 から。もどる ときは BEHIND_OFF）
const BEHIND_ON := deg_to_rad(120.0)
const BEHIND_OFF := deg_to_rad(100.0)
const BEHIND_DX := 0.2           # 船の 画面の 位置から よこへ（画面の 高さの わり。約 145 px）
const BEHIND_DY := 0.05          # 少し 上へ
const BEHIND_SIZE := 1.15
## いま「ふりかえる」の 矢印か（テストが 見る）と、その 画面の 位置
var arrow_behind := false
const BEHIND_SIDE_KEEP := deg_to_rad(25.0)
var _behind_side := 0.0
var turn_spot := Vector2.ZERO
var hitbox: Area3D
var _blink := 0.0
var _propeller: Node3D
var _respawning := false
var _no_floor_time := 0.0
## ゆかが ない まま この 秒 たったら チェックポイントへ もどす。前は 2.5 びょう：口の はしで くちびるを ななめに こえた 船が、
## その あいだ 場所の 外を おちて いた。ふつうに こえる すきま（のう・はい）は 長くて 0.25 びょう
const NO_FLOOR_BACK := 0.8
var _stuck_time := 0.0
var _stuck_from := Vector3.ZERO
var hit_stun := 0.0
var _stuck_count := 0
## うごかない なかまに まっすぐ ぶつかった とき、よこへ すべらせる はやさ（つぎの フレームの 目標に 足す）
var _slip := Vector3.ZERO
## かべで はねかえる（ひろい 場所で ↑ だけ おして かべに ぶつかった とき、じぶんで かべから はなれる 向きへ まがる）。
## 前は かべに まっすぐ ぶつかると 船が とまり、画面が かべで いっぱいの まま 5 びょう（もどしまで）まって いた
const GLIDE_ON := 0.42        # かべへ むかう 度あい（cos。1 ＝ まっすぐ）が これより 大きいと まがりはじめる（かべと 25° より ふかい）。あさい ときは 前と 同じ（かべに そって すべる）
const GLIDE_AWAY := 0.707     # かべから はなれる 向きに この 度あい（sin。45°）まで まがったら やめる。30° だと まるい かべの 近く（2 m いない）を まわり つづけた
const GLIDE_RATE := 1.6       # まがる はやさ（rad/s。子どもが ←→ で まわす はやさ 2.0 より ゆっくり）
const GLIDE_SPEED := 0.35     # かべへ むいて いる あいだ（まがりきる まで）の すすむ はやさの 倍率。はやい ままだと まがりながら かべを ななめに
                              # のぼり、口の くちびるを こえて 外へ 出た（16 本の うち 2 本）
const GLIDE_MAX := 3.5        # ひとつづきで じどうで まがって よい 角（rad。200°。ふくろの ような ところから 出る ぶん）
const GLIDE_KEEP := 0.6       # かべから はなれても この 秒は まがる がわと かべの 向きを おぼえて おく（まがりきる。がわが いったり きたり しない）
const GLIDE_STEER := 0.05     # ←→ が これより 大きいと 子どもが まわして いる：じどうでは まがらない（タッチの すこしの かたむきも 子どもの はやさの まま）
const GLIDE_POOL_LOOK := 40.0 # まがった 先の 道を この m まで 見て、いえきの いけを とおる がわへは まがらない
const GLIDE_HEAD_ON := 0.8    # かべに これより まっすぐ（cos。約 37° いない）ぶつかった ときだけ 行き先の がわへ まがる。ななめなら かたむいて いる がわ
var _glide_side := 0.0        # ＋ ＝ ひだりまわり、－ ＝ みぎまわり、0 ＝ まがって いない
var _glide_on := false
var _glide_turning := false   # いまの turn_rate が じどうの まがりから きて いる
var _glide_free := 0.0        # かべに ふれて いない 秒
var _glide_n := Vector3.ZERO  # さいごに ふれた かべの 向き（かべから 船へ。水平）
var _glide_turned := 0.0      # ひとつづきで じどうで まがった 角（rad）
var _glide_slow := false      # じどうで まがって いて、まだ かべへ むいて いる（ゆっくり すすむ）
## いえきの いけ：入って すぐは へらない。まんなかが つづけて HazardPool.GRACE 秒 いけに いたら 1 つ へる。
## 1 かい いけで へったら、どの いけからも 1 びょう 出て いるまで もう へらない（いけを よこぎっても 1 つ）
const POOL_REST := 1.0
## いけの 中に つづけて いる 秒（出たら 0。hazard_pool.gd が 0 を 見て「入った しゅんかん」と する）
var pool_time := 0.0
var _pool_hurt_lock := false
var _pool_out := 0.0
var _in_pool_now := false
## ねんえきの バリア（しょくどうで とって もって きた ぶん。0〜2。Level が 場面の はじめに give_barriers で つける）。
## いえきの いけで ハートが へる かわりに 1 まい つかう（_use_barrier）。てきに ふれた ときは つかわない：ハートが へる
## （い（胃）の ばいきんは ねんえきの 中に すむ。ねんえきが ばいきんから まもる、とは 教えない）
var barriers := 0
var barriers_used := 0          # この 場面で つかった まい数（テスト・ピコの ひとこと）
var _barrier_safe := 0.0        # 0 より 大きい ＝ いまの まもり（invulnerable）は バリアが まもった あとの もの：船は ちかちか しない
const BARRIER_SAFE := 1.5       # バリアを つかった あとの まもりの 秒（ハートが へった あとの invulnerable と 同じ）

## テスト用：ここに座標を入れると その方向へ自動で動く
## くだの 場所で Level._tube_lead が 入れる よこへの よせ（道の 右が ＋。←→ を おして いない ときだけ きく。毎コマ 0 に もどす）
var lead_side := 0.0
var autopilot_target: Vector3 = Vector3.INF
var autopilot_shoot := false
var autopilot_dash := true    # 自動操縦で ダッシュするか（しょくどうの なみの 上では しない：テストが ダッシュに たよらない）


func _ready() -> void:
	super._ready()
	hover_height = 1.1
	collision_layer = 2
	collision_mask = 1 | 4 | Friend.SOLID_LAYER  # world + enemy bodies(3rd bit = 4) + うごかない なかまの 中の 当たり
	var shape := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.55
	shape.shape = s
	add_child(shape)

	model = ModelLib.character("pod", 0.7)
	add_child(model)
	_propeller = model.find_child("Propeller", true, false)

	hitbox = Area3D.new()
	hitbox.name = "Hitbox"
	hitbox.collision_layer = 32   # player_area (6)
	hitbox.collision_mask = 16 | 64  # trigger(5) + enemy_touch(7)
	var hs := CollisionShape3D.new()
	var hss := SphereShape3D.new()
	hss.radius = 0.7
	hs.shape = hss
	hitbox.add_child(hs)
	add_child(hitbox)
	hitbox.area_entered.connect(_on_area_entered)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.97, 0.9)
	light.light_energy = 0.9
	light.omni_range = 12.0
	light.position = Vector3(0, 1.0, -0.5)
	add_child(light)

	arrow = _make_arrow()
	add_child(arrow)
	add_to_group("player")


func _make_arrow() -> Node3D:
	# 行き先の 矢印：ひらたい 矢じるしを いつも 画面に 向けて、船の 上に うかべる。
	# 画面の 上 ＝ まえ、右 ＝ みぎ、下 ＝ うしろ（カメラは いつも 船の 後ろに いる）。
	# 前は 円すいを 行き先へ 向けて いた：行き先が まえに ある とき（いちばん 多い）は まうしろから 見る ことに なり、
	# ただの 丸に 見えた（ブラウザ版の 見なおしで、ゴールの 横の「青い 玉」に 見えた）
	var pivot := Node3D.new()
	pivot.name = "Arrow"
	pivot.position = Vector3(0, ARROW_Y, 0)
	var dart := Node3D.new()
	dart.name = "Dart"
	pivot.add_child(dart)
	# 白い ふちの 上に 水色（光る 黄色は ゴールだけ）。光を 受けない 色で 描く（かげで 色が かわらない）
	dart.add_child(_dart_mesh(1.0, Color(1.0, 1.0, 1.0), 0.0))
	dart.add_child(_dart_mesh(0.74, Color(0.22, 0.62, 0.98), 0.012))
	# 行き先が うしろの とき：「くるっと ふりかえる」の まがった 矢印（船の よこに 出す。_update_arrow）
	var turn := Node3D.new()
	turn.name = "Turn"
	turn.visible = false
	pivot.add_child(turn)
	turn.add_child(_turn_mesh(0.07, Color(1.0, 1.0, 1.0), 0.0))
	turn.add_child(_turn_mesh(0.0, Color(0.22, 0.62, 0.98), 0.012))
	pivot.visible = false
	return pivot


## 「ふりかえる」の 矢印（ひだりまわり ↶。みぎまわりは x を はんてん）：上に まるく まがった 帯の ひだりの はしに 下むきの
## 矢じるし。fat は ふちの ふとり（白い ふち用）。はば 約 0.8 m・たか 約 0.6 m
func _turn_mesh(fat: float, color: Color, z: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_in := 0.17 - fat
	var r_out := 0.31 + fat
	var c := Vector3(0.0, 0.0, z)
	var seg := 14
	for i in seg:
		var a0 := PI * float(i) / seg
		var a1 := PI * float(i + 1) / seg
		var p0 := c + Vector3(cos(a0), sin(a0), 0.0) * r_in
		var p1 := c + Vector3(cos(a0), sin(a0), 0.0) * r_out
		var p2 := c + Vector3(cos(a1), sin(a1), 0.0) * r_out
		var p3 := c + Vector3(cos(a1), sin(a1), 0.0) * r_in
		for v in [p0, p1, p2, p0, p2, p3]:
			st.add_vertex(v)
	# みぎの はしの みじかい 足（まがりはじめ）
	var drop := 0.12 + fat
	for v in [Vector3(r_in, 0.0, z), Vector3(r_out, 0.0, z), Vector3(r_out, -drop, z), Vector3(r_in, 0.0, z), Vector3(r_out, -drop, z), Vector3(r_in, -drop, z)]:
		st.add_vertex(v)
	# ひだりの はしの 矢じるし（下むき）
	var mid := -(0.17 + 0.31) * 0.5
	var half := 0.2 + fat * 1.6
	var tip := Vector3(mid, -0.26 - fat * 1.8, z)
	for v in [Vector3(mid - half, 0.02 + fat * 0.5, z), Vector3(mid + half, 0.02 + fat * 0.5, z), tip]:
		st.add_vertex(v)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.1
	return mi


## 矢じるしの 形（上向き。たて 0.66 m・よこ 0.60 m に k を かけた 大きさ）。z は 画面の 手前へ ずらす 量
func _dart_mesh(k: float, color: Color, z: float) -> MeshInstance3D:
	var tip := Vector3(0.0, 0.36, z) * Vector3(k, k, 1.0)
	var right := Vector3(0.30, -0.30, z) * Vector3(k, k, 1.0)
	var notch := Vector3(0.0, -0.12, z) * Vector3(k, k, 1.0)
	var left := Vector3(-0.30, -0.30, z) * Vector3(k, k, 1.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [tip, right, notch, tip, notch, left]:
		st.add_vertex(v)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _physics_process(delta: float) -> void:
	shot_timer = maxf(shot_timer - delta, 0.0)
	if invulnerable > 0.0:
		invulnerable -= delta
		_blink += delta
		# クリアの あと（Level.finish() が とても 長く する）は ちかちか しない（おいわいの あいだ 船が 見えて いる）。
		# バリアが まもった あとも ちかちか しない：ちかちかは「ハートが へった」の しるし（_barrier_safe は まもりが おわる
		# コマに 下で 0 に する。ここで 秒を へらすと、さいごの 1 コマだけ 先に 0 に なって 船が 1 コマ 消えた）
		model.visible = invulnerable > CLEAR_SAFE or _barrier_safe > 0.0 or fmod(_blink, 0.2) < 0.1
	else:
		_barrier_safe = 0.0
		model.visible = true

	hover_step(delta)
	# ゆかが見つからないまま落ちつづけたら、チェックポイントへ戻す（セーフティ）
	if floor_found:
		_no_floor_time = 0.0
	else:
		_no_floor_time += delta
		if _no_floor_time > NO_FLOOR_BACK and level and level.has_method("respawn_position") and not _respawning:
			_no_floor_time = 0.0
			global_position = level.respawn_position()
			velocity = Vector3.ZERO
			_face_restart()
	# なみ・いえき などの「乗っている間の効果」は、速度を決める前に集める
	_check_overlaps()
	var input := Vector2.ZERO
	var dash := false
	var shoot := false
	var dir := Vector3.ZERO
	if control_enabled and not _respawning and hit_stun <= 0.0:
		if autopilot_target != Vector3.INF:
			var to := autopilot_target - global_position
			to.y = 0.0
			if to.length() > 0.6:
				dir = to.normalized()
			shoot = autopilot_shoot
			dash = autopilot_dash
		else:
			dash = Input.is_action_pressed("dash")
			shoot = Input.is_action_pressed("action")
			if is_steering():
				# ←→ と ↑↓ を べつべつに よむ（ななめでも まわる はやさ・すすむ はやさが へらない）
				input = Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_up", "move_down"))
				dir = _steer_input(input, delta)
			else:
				input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
				if _wave_ride():
					# なみの しょくどうは ↑↓ が きかない（なみが はこぶ。←→ で よける）。ななめの スティックの よこは そのまま
					input.y = 0.0
				dir = _camera_relative(input)
				if lead_side != 0.0 and absf(input.x) < 0.05:
					dir = _lead_sideways(dir)
	dir = _flow_wall_slide(dir)
	if not is_steering() or not control_enabled or _respawning or hit_stun > 0.0:
		turn_rate = 0.0
	if hit_stun > 0.0:
		hit_stun -= delta
	if slow_time > 0.0:
		slow_time -= delta
		speed_mult *= SLOW_MULT
	var target_speed := (DASH_SPEED if dash else SPEED) * speed_mult
	var target_vel := dir * target_speed + external_push + _slip
	_slip = Vector3.ZERO
	target_vel = _tube_start_guard(target_vel)
	if carry_speed > 0.0 and hit_stun <= 0.0:
		# なみに のって いる：前へは なみの はやさまで おされる（よこは じぶんで うごける）
		var along := target_vel.dot(carry_dir)
		if along < carry_speed or carry_exact:
			target_vel += carry_dir * (carry_speed - along)
	target_vel = _hold_for_finale(_hold_for_delivery(target_vel))
	steer(target_vel, ACCEL if hit_stun <= 0.0 else 5.0, delta)
	velocity = _tube_start_guard(velocity, true)   # はねかえり（hurt・bump）も はじめから 外へ 出さない
	velocity = _hold_for_finale(_hold_for_delivery(velocity))
	if _tube_heads():
		_tube_heading(dir, delta)
	elif dir.length() > 0.1 and not is_steering():
		# slerp は 反対向きのとき 軸の正規化エラーを出すことがあるので、普通の補間＋正規化にする
		var h := heading.lerp(dir, minf(1.0, 10.0 * delta))
		heading = h.normalized() if h.length() > 0.05 else dir
	move_and_slide()
	_slip_around_friends(dir)

	# 見た目
	var yaw := HoverBody.yaw_for(heading)
	if is_steering():
		# 向きは もう なめらかに かわって いるので、そのまま 合わせる（カメラと ずれない）
		model.rotation.y = yaw
	else:
		model.rotation.y = lerp_angle(model.rotation.y, yaw, minf(1.0, 8.0 * delta))
	var hv := Vector3(velocity.x, 0, velocity.z)
	var lean := clampf(hv.length() / DASH_SPEED, 0.0, 1.0)
	model.rotation.x = lerp(model.rotation.x, -0.18 * lean, 6.0 * delta)
	var side := hv.length() > 0.5 and dir.length() > 0.1
	var roll_target := 0.0
	if is_steering():
		# まがる ほうへ すこし かたむく（すすんで いる ときだけ）
		roll_target = 0.3 * clampf(turn_rate / TURN_SPEED, -1.0, 1.0) * clampf(hv.length() / SPEED, 0.0, 1.0)
	elif side:
		var right := Vector3(-heading.z, 0, heading.x)
		roll_target = -0.35 * clampf(dir.dot(right), -1.0, 1.0)
	model.rotation.z = lerp(model.rotation.z, roll_target, 6.0 * delta)
	if _propeller:
		_propeller.rotate_z(delta * (12.0 + 30.0 * lean))

	if shoot and shot_timer <= 0.0 and _shoot_ok():
		_shoot()
	_check_stuck(delta, dir)
	speed_mult = 1.0
	lead_side = 0.0
	external_push = Vector3.ZERO
	carry_speed = 0.0
	carry_exact = false
	# ふつうは カメラが うごいた あとに 置く（camera_moved）。カメラが 無い・とめて ある ときは ここで
	if camera == null or not camera.has_method("_step") or not camera.can_process():
		_update_arrow(delta)


## うごかない なかま（friend.gd の FriendSolid。まるい 柱）に まっすぐ ぶつかると、柱の まわりを すべれずに 止まる。
## そのときは よこへ すこし おして、まわりを すべって 先へ 行ける ように する（子どもが ↑ を おしつづけても 止まらない）
func _slip_around_friends(dir: Vector3) -> void:
	if dir.length() < 0.1:
		return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var body := c.get_collider() as Node
		if body == null or not body.is_in_group("friend_solid"):
			continue
		var n := c.get_normal()
		n.y = 0.0
		if n.length() < 0.01:
			continue
		n = n.normalized()
		if dir.dot(-n) < 0.5:
			continue
		var side := Vector3(-n.z, 0.0, n.x)
		if dir.dot(side) < -0.05:   # まっすぐ（ほぼ 0）の ときは いつも 同じ がわへ（ゆれて 止まらない ように）
			side = -side
		_slip = side * SPEED * 0.6


## 船が ぶつかって いるのが うごかない なかまの 当たり だけ か（はさまった ことには しない。よこへ すべるので 止まらない）
func _only_friend_contact() -> bool:
	for i in get_slide_collision_count():
		var body := get_slide_collision(i).get_collider() as Node
		if body == null or not body.is_in_group("friend_solid"):
			return false
	return true


## うごこうとしているのに 5 秒以上 その場から動けないときは、少し後ろへ押し戻す。
## それでもだめなら チェックポイントへ戻す。
func _check_stuck(delta: float, dir: Vector3) -> void:
	if dir.length() < 0.1 or _respawning or get_slide_collision_count() == 0 or _only_friend_contact() or _at_tube_end(dir) or _held_by_door():
		_stuck_time = 0.0
		_stuck_from = global_position
		return
	if global_position.distance_to(_stuck_from) > 0.8:
		_stuck_time = 0.0
		_stuck_from = global_position
		return
	_stuck_time += delta
	if _stuck_time > 5.0 and level:
		_stuck_time = 0.0
		_stuck_count += 1
		if _stuck_count <= 2 and _in_flow_tube() and _rescue_ahead():
			Game.say("はさまっちゃった！ まんなかへ もどるね。", 2.0)
		elif _stuck_count <= 2 and level.has_method("path_direction_at"):
			# まず 3 m 後ろへ（くだなら道にそって）
			var back: Vector3 = -level.path_direction_at(global_position) if level.path.is_valid() else -heading
			if _in_tube() and level.path.is_valid() and dir.dot(-back) < 0.0:
				# くだで うしろへ おして はさまった（はじめの ふた など）：まえへ もどす
				back = -back
			if is_steering():
				# ひろい 場所：すすもうと した むきの はんたいへ（うしろへ さがって かべに はさまったら まえへ）。
				# 道（MK_path）の ある 場所でも 道の むきは つかわない（スタートの うしろの かべへ おしこむ ことに なる）
				back = -dir.normalized()
			back.y = 0.0
			back = back.normalized() if back.length() > 0.01 else -heading
			var step := _free_step(back, 3.0)
			if step > 0.4:
				global_position += back * step + Vector3.UP * 0.5
				velocity = back * 4.0
			else:
				velocity = Vector3.UP * 2.0
			Game.say("はさまっちゃった！ ちょっと もどるね。", 2.0)
		elif level.has_method("respawn_position"):
			_stuck_count = 0
			global_position = level.respawn_position()
			velocity = Vector3.ZERO
			_face_restart()
			Game.say("あれ？ ぬけられない。チェックポイントから やりなおそう。", 3.0)
		_stuck_from = global_position


## ながれの ある くだ（しょうちょう・ちの くだ。なみで はこぶ しょくどうは のぞく）か
func _in_flow_tube() -> bool:
	if not _tube_heads() or level.get("peristalsis") != null:
		return false
	return float(level.get("flow_speed")) > 0.0


## ながれの ある くだで、よこの かべ（ゆかでも おくの ふたでも ない かべ）に おしつけて いる とき、かべへ むかう ぶんを
## けして、その ぶんを かべに そって 道の まえへ むける（かべを すべって すすむ）。かべに おしつけて とまりかけた ときだけ（WALL_STUCK）。前は ← だけ・→ だけで かべに おしつけた
## 船が かべの でこぼこに ひっかかって 14〜20 びょう とまり、もどしが 同じ 所へ もどし、24 びょうで チェックポイントへ
## もどして くりかえした（ながれ 0.8 m/s では かべから はがれない）。↓ を おして いる ときは なにも しない（もどれる）。
## 自動操縦にも かかる（テストと 子どもの 船が 同じ うごき）
const WALL_FEED := 0.55        # かべへ むかう ぶんの この わりを、かべに そった まえへ（← だけで 約 5 m/s）
const WALL_PEEL := 0.15        # かべから すこし はがす（でこぼこに ひっかからない）
const WALL_STUCK := 2.5       # 道の まえへの はやさ（m/s）が これより おそいと「かべに おしつけて とまって いる」
const WALL_KEEP := 0.6         # かべから はなれても この 秒は すべりを つづける（でこぼこで 1 コマ はなれる）
const WALL_STALL := 0.5        # かべに おしつけて この 秒 おそい ままなら すべりだす（けっかんの ように かべぞいを はやく
                               # すすむ 船や、まがり角で ちょっと おそく なった 船には なにも しない。点検 4）
var _wall_gap := 0.0
var _wall_slow := 0.0
var _wall_on := false
var _wall_keep := 0.0
## いま かべを すべって いる（テストが 見る）
var wall_sliding := false
func _flow_wall_slide(dir: Vector3) -> Vector3:
	wall_sliding = false
	var dt := get_physics_process_delta_time()
	_wall_gap += dt
	_wall_keep = maxf(_wall_keep - dt, 0.0)
	if _wall_gap > WALL_KEEP:
		_wall_on = false
		_wall_slow = 0.0
	if dir.length() < 0.1 or not _in_flow_tube() or _respawning or not control_enabled:
		return dir
	var fwd: Vector3 = level.path_direction_at(global_position)
	fwd.y = 0.0
	if fwd.length() < 0.01 or dir.dot(fwd.normalized()) < -0.3 or _at_tube_end(fwd):
		return dir
	fwd = fwd.normalized()
	var n := Vector3.ZERO
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var body := c.get_collider() as CollisionObject3D
		if body == null or (body.collision_layer & (1 | Friend.SOLID_LAYER)) == 0 or body.is_in_group("friend_solid"):
			continue
		var cn := c.get_normal()
		if absf(cn.y) > 0.7:
			continue
		cn.y = 0.0
		n += cn
	if n.length() < 0.2:
		return dir
	n = n.normalized()
	var into := dir.dot(-n)
	if into < 0.05:
		return dir
	# かべに そった まえ（かべが 道を ななめに ふさいで いても、かべに そう 向きの うち まえの がわ）
	var along := fwd - n * fwd.dot(n)
	if along.length() < 0.2:
		return dir   # 道を まっすぐ ふさぐ かべ（おくの ふた など）：すべらせない
	along = along.normalized()
	# かべに おしつけて いる。道の まえへの はやさが WALL_STUCK m/s より おそい まま WALL_STALL 秒 たったら、この かべで
	# すべって よい（_wall_on。かべに ふれて いる あいだ。はなれて WALL_KEEP 秒で わすれる）。すべるのは おそい とき だけで、
	# WALL_KEEP 秒 つづける（すべりだすと はやく なるので）。はやく すすんで いる 船は じゃましない：けっかんで ずっと
	# すべらせると ← だけで 172 m（なにも しないと 202 m）に おそく なった
	_wall_gap = 0.0
	var slow := Vector3(velocity.x, 0.0, velocity.z).dot(fwd) < WALL_STUCK
	if not _wall_on:
		_wall_slow = _wall_slow + dt if slow else 0.0
		_wall_on = _wall_slow >= WALL_STALL
	if _wall_on and slow:
		_wall_keep = WALL_KEEP
	if _wall_keep <= 0.0:
		return dir
	wall_sliding = true
	var out := dir + n * into + along * into * WALL_FEED + n * WALL_PEEL
	return out.limit_length(1.0)


## とどけて いる あいだの とどけ先（deliver_zone.gd が 入れる）。わたし おわるまで 船は とどけ先の 手前の 線
## （DeliverZone.HOLD_FRONT）より 先へ すすまない：よこ・うしろへは うごける。前は ↑ の まま じゅうもうの 中へ
## すすんで、とどける あいだ じゅう 船も とぶ えいようも じゅうもうに かくれて いた（点検 1）
var deliver_hold: Node3D = null
## いま とどけの ために とめて いる（テストが 見る）
var delivery_held := false
func _hold_for_delivery(v: Vector3) -> Vector3:
	delivery_held = false
	if deliver_hold == null:
		return v
	if not is_instance_valid(deliver_hold) or not deliver_hold.holds_ship() or _respawning:
		deliver_hold = null
		return v
	var fwd: Vector3 = deliver_hold.hold_front()
	var s := (global_position - deliver_hold.global_position).dot(fwd)
	# 線の 手前では すこしずつ おそく（線の 0.25 m 手前で 1 m/s）、線を こえたら まえへは 0
	var room := -DeliverZone.HOLD_FRONT - s
	var cap := maxf(room * 4.0, 0.0)
	var along := v.dot(fwd)
	if along > cap:
		v -= fwd * (along - cap)
		delivery_held = true
	return v


## 話の おわりの ひと場面（level.finale。gut_finale.gd）の あいだ、船は 道の hold_progress() m より 先へ すすまない
## （とどけと 同じ 止めかた：手前で すこしずつ おそく。よこ・うしろへは うごける）。むれに おしつけて 止まらない
var finale_held := false         # いま とめて いる（テストが 見る）
func _hold_for_finale(v: Vector3) -> Vector3:
	finale_held = false
	if level == null or level.get("finale") == null or not level.finale.holds_ship() or _respawning:
		return v
	var fwd: Vector3 = level.path.direction_at(global_position)
	fwd.y = 0.0
	if fwd.length() < 0.01:
		return v
	fwd = fwd.normalized()
	var room: float = level.finale.hold_progress() - level.path.progress_at(global_position)
	var cap := maxf(room * 4.0, 0.0)
	var along := v.dot(fwd)
	if along > cap:
		v -= fwd * (along - cap)
		finale_held = true
	return v


## ながれの ある くだの もどし：道の まん中の 線の RESCUE_AHEAD m 先へ（ながれの むき。うしろへ もどすと、ながれと
## おした 向きで また 同じ かべへ もどって いた）。下に ゆかが ない ときは false（いつもの もどし）
const RESCUE_AHEAD := 3.0
func _rescue_ahead() -> bool:
	var pr: float = level.path.progress_at(global_position)
	var to := minf(pr + RESCUE_AHEAD, level.path.total - 1.0)
	var c: Vector3 = level.path.sample(maxf(to, pr)).get("position", global_position)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(c + Vector3.UP * 3.0, c + Vector3.DOWN * 8.0, 1)
	var g := space.intersect_ray(q)
	if g.is_empty() or (g["normal"] as Vector3).y < 0.35:
		return false
	global_position = (g["position"] as Vector3) + Vector3.UP * (hover_height + 0.3)
	var fwd: Vector3 = level.path_direction_at(global_position)
	velocity = fwd * 3.0
	_stuck_from = global_position
	return true


## しょくどうの い（胃）の とびらが しまって いて、まって いる（はさまった ことに しない。つぎの なみで ひらく）
func _held_by_door() -> bool:
	if level == null:
		return false
	var peri = level.get("peristalsis")
	return peri != null and bool(peri.get("door_holding"))


## くだの 場所で 道の おわりより 先（とじた おくの ふたの 前）に いて、まえへ おして いるか。
## そこで とまるのは はさまった ので なく 行きどまり：「はさまっちゃった」と 言って もどさない（しょうちょうの ゴールの 先）
func _at_tube_end(dir: Vector3) -> bool:
	if level == null or not _in_tube() or level.get("path") == null or not level.path.is_valid():
		return false
	var pts: PackedVector3Array = level.path.points
	if pts.size() < 2:
		return false
	var d := pts[pts.size() - 1] - pts[pts.size() - 2]
	d.y = 0.0
	if d.length() < 0.01:
		return false
	d = d.normalized()
	var past := global_position - pts[pts.size() - 1]
	past.y = 0.0
	return past.dot(d) > 0.5 and dir.dot(d) > 0.3


## くだの 場所か（カメラが 道に そう）。自動操縦でも くだなら true
func _in_tube() -> bool:
	return camera != null and bool(camera.get("tube_mode"))


## くだの 場所の はじめ（TUBE_START_GUARD m まで）では、道を うしろへ むかう 速さを けす。
## ひらいた はじめから 船が 外へ 出て おちる ことが ない ように。ひろい 場所では なにも しない。
## くだなら 自動操縦（テスト）にも かかる。flat：よこの 速さ（x・z）だけ 見る（はねかえった あとの velocity に つかう）
func _tube_start_guard(v: Vector3, flat := false) -> Vector3:
	if level == null or not _in_tube() or not level.has_method("path_direction_at"):
		return v
	if level.path == null or not level.path.is_valid() or level.path.progress_at(global_position) > TUBE_START_GUARD:
		return v
	var pd: Vector3 = level.path_direction_at(global_position)
	if flat:
		pd.y = 0.0
		if pd.length() < 0.01:
			return v
		pd = pd.normalized()
	var along := v.dot(pd)
	if along < 0.0:
		v -= pd * along
	return v


## はさまった ときに もどす きょり：かべ（world）の 手前で とまり、行き先の 下に ゆかが ある こと。
## かべの 外へ 出して 下へ おちる ことが ない ように する（0 なら うごかさない）
func _free_step(dir: Vector3, want: float) -> float:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.5
	var dist := want
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * (want + 1.0), 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		dist = minf(want, from.distance_to(hit["position"]) - 1.0)
	if dist <= 0.0:
		return 0.0
	var to := from + dir * dist
	var down := PhysicsRayQueryParameters3D.create(to, to + Vector3.DOWN * 12.0, 1)
	var g := space.intersect_ray(down)
	if g.is_empty():
		return 0.0
	# 下に あるのが うら向きの 面（かべの 外がわ）なら ゆかでは ない
	if (g["normal"] as Vector3).y < 0.3:
		return 0.0
	return dist


## なみに のる しょくどう（peristalsis の ある くだ）か。ここでは ↑↓ を 読まない：なみに のる 前に ↑ で 11 m/s で
## 先へ 出ると（なにも しない 船は ながれの 2 m/s）、なみに つかまる 所が 3.7 m 先に なり、よこの ゆれの 道すじが
## まるごと かわって、なにも しない 子より ゲートが へり、とびらの ふちに ぶつかった（見なおし 22d）。のって いる
## あいだも、カメラの 前（道の 向きから 数度 ずれる）へ おす ぶんが よこに のこって いた。↓ も なみに のる 前は 下がった
func _wave_ride() -> bool:
	return _tube_heads() and level.get("peristalsis") != null


## くだの 場所で 船の 向きを 道に そわせるか（道の ある くだ）。自動操縦でも
func _tube_heads() -> bool:
	return _in_tube() and level != null and level.has_method("path_direction_at") and level.path != null and level.path.is_valid()


## くだの 場所の 船の 向き：はなは いつも 道の まえ。よこへ よける あいだだけ よける がわへ TUBE_TURN_DEG まで まがり、
## 手を はなすと もどる。うごきは 前と 同じ（dir。カメラ基準）で、向きだけ。
## 前は ←→ の 向きへ 船ごと まわり、はなしても そのまま：ちょんと 1 回 おすと 70〜90° よこを むいた まま くだを
## くだり、カメラの ほうを むいて とんだ（ep02 の 見なおし）
const TUBE_TURN_DEG := 25.0
const TUBE_TURN_RATE := 6.0   # よける 角を 合わせる はやさ（1/s）
var _tube_turn := 0.0         # いまの 道からの ずれ（rad。＋ ＝ ひだり）
func _tube_heading(dir: Vector3, delta: float) -> void:
	var fwd: Vector3 = level.path_direction_at(global_position)
	fwd.y = 0.0
	if fwd.length() < 0.01:
		return
	fwd = fwd.normalized()
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var side := clampf(dir.dot(right), -1.0, 1.0) if dir.length() > 0.1 else 0.0
	# 道からの ずれの 角だけを なめらかに する（道が まがっても はなは おくれずに 道に そう）
	_tube_turn = lerpf(_tube_turn, -side * deg_to_rad(TUBE_TURN_DEG), minf(1.0, TUBE_TURN_RATE * delta))
	heading = fwd.rotated(Vector3.UP, _tube_turn)


## のりものの 操作を つかうか（ひろい 場所で、自動操縦で ない とき）
func is_steering() -> bool:
	return autopilot_target == Vector3.INF and camera != null and not camera.get("tube_mode")


## のりものの 操作：←→ で heading を まわし、↑↓ で heading の まえ／うしろへ。
## うしろへ さがっても 船の むきは かわらない（カメラも くるっと まわらない）
func _steer_input(input: Vector2, delta: float) -> Vector3:
	var turn := -input.x
	# スティックの すこしだけ たおした ところは ゆっくり（こまかく ねらえる）
	var want := signf(turn) * pow(absf(turn), 1.4) * TURN_SPEED
	var g := _wall_glide(input, delta)
	if g != 0.0:
		want = g
	elif _glide_turning and signf(turn_rate) != signf(want):
		# じどうの まがりは すぐ やめる（手を はなした あとや 子どもが はんたいへ まわす ときに のこらない）
		turn_rate = 0.0
	_glide_turning = g != 0.0
	var rate := TURN_ACCEL if absf(want) > absf(turn_rate) and signf(want) == signf(turn_rate) or turn_rate == 0.0 else TURN_STOP
	turn_rate = move_toward(turn_rate, want, rate * delta)
	if turn_rate != 0.0:
		heading = heading.rotated(Vector3.UP, turn_rate * delta)
		heading.y = 0.0
		heading = heading.normalized()
	var fwd := -input.y
	if fwd < 0.0:
		fwd *= BACK_RATE
	elif _glide_slow:
		fwd *= GLIDE_SPEED
	return heading * fwd


## かべから はなれる ための まわる はやさ（rad/s。0 ＝ まがらない）。
## ↑ だけ おして（←→ なし）かべ（world）に ぶつかって いる ときだけ。子どもが ←→ を すこしでも おしたら やめる（さからわない。
## タッチの すこしの かたむきも 子どもの はやさの まま：前は GLIDE_RATE まで 上げて、たのんだ 3〜4 ばい まわった）。
## まがる がわ：まっすぐ ぶつかった ときは 行き先の がわ（うしろに ある 行き先は 見ない）、ななめなら いま かたむいて いる がわ。
## いけ・てきの いる がわへは まがらない。
## かべと ならんでも やめず、かべから GLIDE_AWAY（45°）はなれる 向きまで まがって へやの 中へ もどる。かべに そって
## すすみ つづけると、かべぞいの てきへ はこばれ、うしろの かべで カメラが よったり はなれたり する（見なおしで 見つかった）。
## かべから はなれた すぐ あとも（GLIDE_KEEP 秒）おぼえた かべの 向きで まがりきる。ふくろの ような ところは 同じ がわへ
## まがり つづけて 出る。ひとつづきで GLIDE_MAX より まがらない（その 先は もどし（_check_stuck）に まかせる）
func _wall_glide(input: Vector2, delta: float) -> float:
	var n := Vector3.ZERO
	var pushing := input.y < -0.3 and absf(input.x) < GLIDE_STEER and control_enabled and hit_stun <= 0.0
	if pushing:
		for i in get_slide_collision_count():
			var c := get_slide_collision(i)
			var body := c.get_collider() as CollisionObject3D
			if body == null or (body.collision_layer & 1) == 0 or body.is_in_group("friend_solid"):
				continue
			var cn := c.get_normal()
			if cn.y > 0.85:
				continue
			cn.y = 0.0
			n += cn
	n.y = 0.0
	var touching := n.length() >= 0.2
	if touching:
		n = n.normalized()
		_glide_n = n
		_glide_free = 0.0
	else:
		_glide_free += delta
		if not pushing or _glide_free > GLIDE_KEEP or _glide_n == Vector3.ZERO:
			_glide_on = false
			_glide_slow = false
			_glide_side = 0.0
			_glide_n = Vector3.ZERO
			_glide_turned = 0.0
			return 0.0
		n = _glide_n
	var into := heading.dot(-n)
	if touching and into > GLIDE_ON:
		_glide_on = true
	elif into < -GLIDE_AWAY:
		# まがりきった：つぎに ぶつかる かべでは また はじめから（せまい 場所で つづけて はねかえると GLIDE_MAX を こえて、
		# その あと まがらなく なって いた）
		if _glide_on:
			_glide_turned = 0.0
		_glide_on = false
	_glide_slow = false
	if not _glide_on or _glide_turned > GLIDE_MAX:
		return 0.0
	if input.x != 0.0:
		# ←→ が ほんの すこし（GLIDE_STEER より 小さい。ゲームパッドの あそびの すぐ 外）：子どもの がわへ まがる（はんたいへは まがらない）
		_glide_side = -signf(input.x)
	elif _glide_side == 0.0:
		_glide_side = _glide_pick_side(n)
	_glide_turned += absf(turn_rate) * delta
	_glide_slow = _glide_side != 0.0 and into > 0.0
	return _glide_side * GLIDE_RATE


## まがる がわ（＋ ＝ ひだり）。かべに そって ひだりまわりで すすむ 向きは (-n) を ＋90° まわした もの
func _glide_pick_side(n: Vector3) -> float:
	var left := (-n).rotated(Vector3.UP, PI / 2.0)
	var side := 0.0
	var head_on := heading.dot(-n) > GLIDE_HEAD_ON
	if head_on and level != null and level.has_method("current_target_position"):
		var tp: Vector3 = level.current_target_position()
		if tp != Vector3.INF:
			var to := tp - global_position
			to.y = 0.0
			if to.length() > 0.5 and to.dot(heading) > 0.0 and absf(to.normalized().dot(left)) > 0.15:
				side = signf(to.dot(left))
	if side == 0.0:
		var lean := heading.dot(left)
		side = 1.0 if lean >= 0.0 else -1.0
	# いけ・ゆかの ない ところ・てきの いる ところへ むかう がわへは まがらない。まっすぐ ぶつかった ときは、もう 片がわの
	# ほうが ましなら そちらへ（同じなら そのまま）。ななめの ときは まがらない（0）：はんたいへ まがると 子どもを ぎゃくもどり させる
	var cost := _side_cost(_glide_exit(left * side, n))
	if cost > 0:
		if not head_on:
			return 0.0
		if _side_cost(_glide_exit(-left * side, n)) < cost:
			side = -side
	return side


## かべに そう 向き along から かべを GLIDE_AWAY はなれた 向き（まがりおわった あと 船が すすむ 向き）
static func _glide_exit(along: Vector3, n: Vector3) -> Vector3:
	return (along * sqrt(1.0 - GLIDE_AWAY * GLIDE_AWAY) + n * GLIDE_AWAY).normalized()


## d の 向きへ まがった ときの わるさ（0 ＝ よい）。まがりおわった 船は つぎの かべまで まっすぐ すすむ：
## ゆかが ない（口の 外など）3、道（9 m）の そばに てきが いる・すぐ 先（12 m いない）に いえきの いけ 2、
## その 先（GLIDE_POOL_LOOK m まで）で いけを とおる 1
func _side_cost(d: Vector3) -> int:
	var cost := 0
	for h in get_tree().get_nodes_in_group("hazard"):
		var pool := h as HazardPool
		if pool == null or (level != null and not level.is_ancestor_of(pool)):
			continue
		var to := pool.global_position - global_position
		to.y = 0.0
		var along := clampf(to.dot(d), 0.0, GLIDE_POOL_LOOK)
		if (to - d * along).length() < pool.radius + 0.5:
			cost = maxi(cost, 2 if along < 12.0 else 1)
	if _enemy_near(d, 9.0):
		cost = maxi(cost, 2)
	var space := get_world_3d().direct_space_state
	for m in [3.0, 6.0]:
		var at: Vector3 = global_position + d * m + Vector3.UP * 2.0
		var g := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 14.0, 1))
		if g.is_empty() or (g["normal"] as Vector3).y < 0.35:
			return 3
	return cost


## d の 向きへ reach m すすむ 道から near m いないに いきて いる てきが いるか（てきは 数 ひき。まがる がわを えらぶ ときだけ よぶ）。
## near は ピロリきんが かべの さいぼうを まわる 輪（半径 3.5 m）より 少し 大きく
func _enemy_near(d: Vector3, reach: float, near := 4.0) -> bool:
	for e in get_tree().get_nodes_in_group("enemy"):
		if not (e is Node3D) or not e.get("alive") or (level != null and not level.is_ancestor_of(e)):
			continue
		var to: Vector3 = (e as Node3D).global_position - global_position
		to.y = 0.0
		var along := clampf(to.dot(d), 0.0, reach)
		if (to - d * along).length() < near:
			return true
	return false


static func _hd(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## lead_side を 道の 右の 向きで dir に たす（まえへの ぶんは へらさない。長さは 1 まで）
func _lead_sideways(dir: Vector3) -> Vector3:
	if level == null or not level.has_method("path_direction_at"):
		return dir
	var f: Vector3 = level.path_direction_at(global_position)
	f.y = 0.0
	if f.length() < 0.01:
		return dir
	f = f.normalized()
	var r := Vector3(-f.z, 0.0, f.x)
	var fwd := dir.dot(f)
	var side := clampf(dir.dot(r) + lead_side, -1.0, 1.0)
	var out := f * fwd + r * side
	return out.limit_length(maxf(1.0, dir.length()))


func _camera_relative(input: Vector2) -> Vector3:
	if input.length() < 0.05:
		return Vector3.ZERO
	var basis_yaw := 0.0
	if camera != null:
		basis_yaw = camera.global_rotation.y
	var forward := Vector3(-sin(basis_yaw), 0, -cos(basis_yaw))
	var right := Vector3(cos(basis_yaw), 0, -sin(basis_yaw))
	var d := right * input.x + forward * (-input.y)
	if d.length() > 1.0:
		d = d.normalized()
	return d


func _shoot() -> void:
	shot_timer = SHOT_COOLDOWN
	var dir := heading
	var steering := is_steering()
	var target := _auto_aim(steering)
	if target != null:
		# よこの 向きは てきの まん中へ。あなの 大きい むしばきんは おくすりの 球へ（Enemy.aim_point()。体は は（歯）の
		# あなの 中なので、まん中へ とぶと は（歯）の かべに 当たった）
		var ap: Vector3 = target.aim_point() if target.has_method("aim_point") else target.global_position
		var to := (ap - global_position)
		to.y = 0.0
		if to.length() > 0.01:
			dir = to.normalized()
			# のりものの ときは 船の むきを かえない（たまは 船の まえの ほうへ とぶ）。くだでも かえない（はなは 道の まえ：_tube_heading）
			if not steering and not _tube_heads():
				heading = dir
	var muzzle := global_position + dir * 0.9 + Vector3.UP * 0.1
	var fly := dir
	if target != null:
		fly = shot_dir(muzzle, dir, target)
	var p := Projectile.new()
	p.direction = fly
	p.owner_level = level
	get_parent().add_child(p)
	p.global_position = muzzle
	Sfx.play("shoot", randf_range(0.95, 1.1))


## うつ ものが いる 場面か（Level.can_shoot。うつ ものが いない 場面では ボタンも キーも うたない：見なおし 3 の A4）
func _shoot_ok() -> bool:
	return level == null or not level.has_method("can_shoot") or level.can_shoot()


## ねらった てきへの たまの 向き：よこは dir（平ら）の まま、たては おくすりの 当たる 球（hit_area。無ければ 体の まん中）へ
## 上げ下げする（SHOT_PITCH_MAX 度 まで）。船の 向き（heading）は 平らの まま。前は いつも 平らに とんで、はいの おわんの ふちで
## 坂の 上に いる だいおう（船より 3〜4 m 高い）の 下を とおり、ひらいた コアに 1 発も 当たらなかった（記録 W2_01_boss_virus 17 章）
const SHOT_PITCH_MAX := 35.0
static func shot_dir(muzzle: Vector3, dir: Vector3, target: Node3D) -> Vector3:
	var aim: Vector3 = target.global_position
	var ha = target.get("hit_area")
	if ha is Node3D and is_instance_valid(ha):
		aim = (ha as Node3D).global_position
	var up = target.get("shot_aim_up")
	if up is float:
		aim.y += up         # てきの きまり（あなの 大きい むしばきん：まん中より 上を ねらう。は（歯）の ふちを こえる）
	var flat := Vector2(aim.x - muzzle.x, aim.z - muzzle.z).length()
	if flat < 0.1:
		return dir
	var most := SHOT_PITCH_MAX
	var own = target.get("shot_pitch_max")
	if own is float and own > 0.0:
		most = own          # てきの きまり（口の むしばの あなの 大きい むしばきん：は（歯）の 上。船より 4 m 高い）
	var pitch := clampf(atan2(aim.y - muzzle.y, flat), -deg_to_rad(most), deg_to_rad(most))
	var h := Vector3(dir.x, 0.0, dir.z).normalized()
	return (h * cos(pitch) + Vector3.UP * sin(pitch)).normalized()


## front_only：船の まえ（AIM_CONE ど）の てきだけ ねらう（のりものの 操作の とき）
## とどく きょりは 場所で かわる（Level.aim_range_for()：場所の きょり（口は 9 m）＋ てきの aim_extra）。うしろ・よこの てきは
## 9 m まで（とどく きょりより 遠く しない）
func _auto_aim(front_only := false) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	var fallback: Node3D = null
	var fallback_d := INF
	for e in get_tree().get_nodes_in_group("enemy"):
		if not (e is Node3D) or not e.get("alive"):
			continue
		if not e.get("targetable"):
			continue
		var reach := 16.0
		if level != null and level.has_method("aim_range_for"):
			reach = level.aim_range_for(e)   # 場所の きょり ＋ てきの aim_extra（あなの 大きい むしばきん）
		var to: Vector3 = e.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d < 0.1 or d >= reach:
			continue
		var ang := rad_to_deg(heading.angle_to(to.normalized()))
		if front_only:
			if ang < AIM_CONE and d < best_d:
				best = e
				best_d = d
			continue
		if ang < 70.0 and d < best_d:
			best = e
			best_d = d
		elif d < minf(9.0, reach) and d < fallback_d:
			fallback = e
			fallback_d = d
	return best if best != null else fallback


func _on_area_entered(area: Area3D) -> void:
	if area.has_method("on_player_touch"):
		area.on_player_touch(self)


func _check_overlaps() -> void:
	if not hitbox.monitoring:
		return
	# いけの 外に いる 時間（_in_pool_now は いけの on_player_stay が 立てる。前の フレームの ぶん）。
	# へった あとの ちかちか（invulnerable）の あいだは 数えない：へった ときの はねかえりで いけの 外へ 出て、
	# ↑ の まま もどって くると、べつの 1 かいに なって また へって いた（よこぎると 2 つ）
	if _in_pool_now:
		_pool_out = 0.0
	else:
		pool_time = 0.0
	if not _in_pool_now and invulnerable <= 0.0:
		_pool_out += get_physics_process_delta_time()
		if _pool_out >= POOL_REST:
			_pool_hurt_lock = false
	_in_pool_now = false
	for area in hitbox.get_overlapping_areas():
		if area.is_in_group("enemy_touch") and invulnerable <= 0.0 and not _respawning:
			var src: Node3D = area.get_parent() if area.get_parent() is Node3D else area
			if src.get("alive") == false:
				continue
			if src.has_method("fair_touch") and src.fair_touch():
				# ふつうの てき（だいおうは のぞく）：見えない てき・はじめの 数秒・ひいて いる てきでは へらない（enemy.gd）
				var why := touch_excused(src)
				src.touched_ship(self, why == "")
				if why != "":
					spared += 1
					spared_why = why
					continue
			hurt(src.global_position)
			if src.get("bounces_ship") == true and hearts > 0 and not _respawning:
				_bounce_from(src.global_position)
		elif area.has_method("on_player_stay"):
			area.on_player_stay(self, get_physics_process_delta_time())


## てきに ふれても ハートが へらない わけ（"" ＝ へる）。子どもが 見て いない ものに ハートを とられない：
##   "opening"：場面の はじめ（OPEN_SAFE 秒。はじめの ひとこと（intro）が 出て いる あいだは OPEN_SAFE_MAX 秒まで）。
##              前は い（胃）で ピコの はじめの ことばが 出て いる 3.6 びょうに、ミッションの 札の 下の ピロリきんに へらされた
##   "recoil"：さっき ふれて ひいて いる てき（enemy.gd の recoil。1 ぴきに つづけて へらされない）
##   "unseen"：てきの まん中が 画面の 外・カメラの うしろ・HUD の 札（ピコの ふきだし・ミッション など）の 下、
##              または 見えだして から Enemy.SEEN_MIN 秒 たって いない
##   "deliver"：とどけの ために 船を じゅうもうの 手前に とめて いる あいだ（_hold_for_delivery。よけられない）
##   "finale"：話の おわりの ひと場面（gut_finale.gd）の あいだ（_hold_for_finale で 船を とめて いる。よけられない）
const OPEN_SAFE := 4.0
const OPEN_SAFE_MAX := 12.0
var spared := 0            # へらさなかった 回数（テストが 見る）
var spared_why := ""
func touch_excused(src: Node3D) -> String:
	if opening_safe():
		return "opening"
	if deliver_hold != null:
		return "deliver"   # とどけの ために 船を とめて いる あいだ（よけられない）
	if level != null and level.has_method("finale_running") and level.finale_running():
		return "finale"    # 話の おわりの ひと場面の あいだ（船を とめて いる。よけられない）
	if float(src.get("recoil")) > 0.0:
		return "recoil"
	if not on_screen_clear(src.call("fx_center") if src.has_method("fx_center") else src.global_position):
		return "unseen"
	if src.get("seen_for") != null and float(src.get("seen_for")) < Enemy.SEEN_MIN:
		return "unseen"   # いま 画面に 出て きた ばかり（よこ・うしろから 来た）
	return ""


## 場面の はじめの まもり（てきに ふれても へらない）が まだ つづいて いるか
func opening_safe() -> bool:
	if level == null or level.get("elapsed") == null:
		return false
	var t: float = level.elapsed
	if t < OPEN_SAFE:
		return true
	var intro := String(level.stage.get("intro", "")) if level.get("stage") is Dictionary else ""
	return intro != "" and t < minf(OPEN_SAFE_MAX, level.read_time(intro, 6.0))


## 世界の 点 p が 画面の 中に うつって いて、HUD の 札の 下に ない（カメラが 無い テストでは いつも true）
func on_screen_clear(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return true
	if cam.is_position_behind(p):
		return false
	var vs := get_viewport().get_visible_rect().size
	var sp := cam.unproject_position(p)
	if not Rect2(Vector2.ZERO, vs).has_point(sp):
		return false
	if Game.hud != null and is_instance_valid(Game.hud) and Game.hud.has_method("hud_rects"):
		var rects: Dictionary = Game.hud.hud_rects()
		for k in rects:
			if k == "title":
				continue   # 上の 帯は うすく、てきは 帯の 下でも 見える（船の 近くには 来ない）
			if (rects[k] as Rect2).has_point(sp):
				return false
	return true


func hurt(from: Vector3) -> void:
	if invulnerable > 0.0 or _respawning:
		return
	hearts -= 1
	invulnerable = 1.5
	hit_stun = 0.4
	_blink = 0.0
	var away := global_position - from
	away.y = 0.0
	if away.length() < 0.01:
		away = -heading
	velocity = away.normalized() * 10.0 + Vector3.UP * 2.0
	hearts_changed.emit(hearts)
	hurt_happened.emit()
	Sfx.play("hurt")
	if hearts <= 0:
		_respawn()


## 大きくて 船を とおさない てき（だいおう。てきの `bounces_ship`）に ぶつかって ハートが へった あと、↑ だけ おして いる 子の
## 船を てきから はなれる 向きへ まわす：かべの はねかえり（_wall_glide）に、てきを かべと して おぼえさせる（ひるみが とけて から
## BOUNCE_KEEP 秒 まで。GLIDE_AWAY まで まがったら おわり。←→ を おしたら やめる）。前は ↑ を おした まま 1.5 秒ごとに ぶつかり、
## はいの はじめ 6 秒で ハートが 3 つとも なくなった（だいおうは スタートの まっすぐ 先。記録 W2_01_boss_virus 17 章）
const BOUNCE_KEEP := 1.6
func _bounce_from(from: Vector3) -> void:
	if not is_steering():
		return
	var n := global_position - from
	n.y = 0.0
	if n.length() < 0.01:
		return
	_glide_n = n.normalized()
	_glide_on = true
	_glide_side = 0.0
	_glide_turned = 0.0
	_glide_free = -BOUNCE_KEEP


## やわらかい ものに ぶつかった（しょくどうの たべものの かたまり）：はねかえって 少しの あいだ ゆっくり。ハートは へらない
func bump(from: Vector3, strength := 7.0, slow := 1.0) -> void:
	if _respawning:
		return
	var away := global_position - from
	away.y = 0.0
	if away.length() < 0.01:
		away = -heading
	velocity = away.normalized() * strength + Vector3.UP * 1.5
	hit_stun = 0.25
	slow_time = maxf(slow_time, slow)


## いえきの いけが 毎フレーム よぶ（hazard_pool.gd）。入って すぐは へらない：まんなかが つづけて
## HazardPool.GRACE 秒 いけに いた ときに へる（入った ときの しらせを 読んで 出る ひまが ある。前は 入った しゅんかんに へった）。
## いけで へるのは 1 かい：へった あとは どの いけからも POOL_REST 秒 出て いるまで へらない
## （前は 1.2 びょうごとに へり、いけを よこぎると ハートが 2 つ へった）
## warned は いけの しらせ（いえきだ！）が 出て から の 秒（まだ なら −1）：しらせより 先には へらさない
func pool_hurt(from: Vector3, warned := HazardPool.WARN_CD) -> void:
	_in_pool_now = true
	pool_time += get_physics_process_delta_time()
	if pool_time < HazardPool.GRACE or warned < HazardPool.WARN_FIRST:
		return
	if _pool_hurt_lock or invulnerable > 0.0 or _respawning:
		return
	if barriers > 0:
		_use_barrier(from)
	else:
		hurt(from)
	_pool_hurt_lock = true


## 場面の はじめに もって きた バリアを つける（Level の はじめの ひと場面が 1 まいずつ よぶ）
func give_barrier() -> void:
	barriers += 1
	var sb := ShipBarrier.of(self)
	if sb != null:
		sb.add_ring()
	barrier_changed.emit(barriers, "start")


## いえきの いけに いる あいだ（hazard_pool.gd が 毎コマ よぶ）：バリアが あれば わが 明るく ふるえ、緑の あわが のぼる。
## ハートが へる まで（GRACE 秒）も 見える：いけを かすめた だけでも「バリアが はたらいて いる」が わかる
func pool_fizz() -> void:
	if barriers <= 0:
		return
	var sb := ShipBarrier.of(self, false)
	if sb != null:
		sb.fizz()


## いえきの いけで ハートが へる かわりに バリアを 1 まい つかう：わが はじけて 緑の つぶが とびちり、音 barrier_pop、
## 船は いけの 外へ はじかれる。ハートは へらない・hurt_happened も 出さない（その 場面は「ハートを へらさずに」の ほしに 数える）。
## はじかれかた・ひるみ・まもりの 秒は ハートが へった とき（hurt）と 同じ：1 まいで いけに いすわれない・2 まいが つづけて
## 2 コマで なくならない（_pool_hurt_lock は いけから POOL_REST 秒 出る まで とけない）
func _use_barrier(from: Vector3) -> void:
	barriers -= 1
	barriers_used += 1
	invulnerable = BARRIER_SAFE
	_barrier_safe = BARRIER_SAFE
	hit_stun = 0.4
	_blink = 0.0
	var away := global_position - from
	away.y = 0.0
	if away.length() < 0.01:
		away = -heading
	velocity = away.normalized() * 10.0 + Vector3.UP * 2.0
	var sb := ShipBarrier.of(self, false)
	if sb != null:
		sb.pop_ring()
	Sfx.play("barrier_pop")
	barrier_changed.emit(barriers, "used")


func heal(n := 1) -> void:
	hearts = mini(hearts + n, MAX_HEARTS)
	hearts_changed.emit(hearts)


func _respawn() -> void:
	_respawning = true
	control_enabled = false
	velocity = Vector3.ZERO
	var t := create_tween()
	t.tween_property(model, "scale", Vector3.ONE * 0.05, 0.4)
	t.tween_callback(func():
		if level and level.has_method("respawn_position"):
			global_position = level.respawn_position()
			_face_restart()
		hearts = MAX_HEARTS
		hearts_changed.emit(hearts)
		velocity = Vector3.ZERO
	)
	t.tween_property(model, "scale", Vector3.ONE, 0.4)
	t.tween_callback(func():
		_respawning = false
		control_enabled = true
		invulnerable = 2.0
		respawned.emit()
	)


## チェックポイントへ もどした ときに、つぎに 行く 向きを むかせ、カメラも すぐ うしろへ（level.respawn_heading）
func _face_restart() -> void:
	if level == null or not level.has_method("respawn_heading"):
		return
	var h: Vector3 = level.respawn_heading(global_position)
	if h.length() > 0.1:
		heading = h.normalized()
		model.rotation.y = HoverBody.yaw_for(heading)
	turn_rate = 0.0
	_glide_turning = false
	_glide_side = 0.0
	_glide_on = false
	_glide_slow = false
	_glide_n = Vector3.ZERO
	_glide_turned = 0.0
	if camera != null and camera.has_method("snap_to_target"):
		camera.snap_to_target()


## 矢印が 子どもの 見たい ものに かさなる ときは、画面の よこへ ずらす（さがして いる 顔・ねらう 所を かくさない）。
## ・とどけ先（じゅうもう）の 顔と からだ：画面の 上では ほぼ たての 線（足もとの 1.2 m 上 〜 3.4 m）と はば DELIVER_FACE_R m の まるみ
## ・てきの arrow_spot()（かぜウイルスの 体と 顔。enemy.gd）と arrow_box()（だいおうの モデル ぜんぶ。boss.gd）：船の まえに いる てきは
##   画面で 矢印と 同じ 所に うつる（矢印は 船の 1.6 m 上。まえの ものは 画面で その 上に 来る）
const DELIVER_FACE_R := 1.3
const ARROW_SPOT_FAR := 24.0   # この m より 遠い てきは 見ない（画面で 小さい）
func _arrow_off_deliver(cam: Camera3D, p: Vector2, vs: Vector2, m: float) -> Vector2:
	for z in get_tree().get_nodes_in_group("deliver"):
		var zn := z as Node3D
		if zn == null or zn.global_position.distance_to(global_position) > 20.0:
			continue
		p = _arrow_off_spot(cam, p, vs, m, zn.global_position + Vector3.UP * 1.2, zn.global_position + Vector3.UP * 3.4, DELIVER_FACE_R)
	for e in get_tree().get_nodes_in_group("enemy"):
		if not e.has_method("arrow_spot") or not e.get("alive") or (e as Node3D).global_position.distance_to(global_position) > ARROW_SPOT_FAR:
			continue
		var sp: Array = e.arrow_spot()
		if sp.size() == 3:
			p = _arrow_off_spot(cam, p, vs, m, sp[0], sp[1], sp[2])
	return p


## てきの arrow_box()（だいおう：モデル ぜんぶの はこの 8 つの かど）が 画面に うつる 四角（矢じるしの 大きさ ぶん ひろげる）から、
## 矢印を どける。どける 先は 四角の 左・右・下の 3 つ。画面の 中で、HUD の 札（ミッション・ピコの ふきだし など）に かからない 所を
## えらぶ（札の 下に もぐると 見えない）。えらんだ 先は てきごとに おぼえて、つぎの コマも 同じ 先（だいおうが ゆれても とばない）。
## どこも 画面から はみ出す ときは NAN（矢印を 出さない）。
## おぼえた 先が 画面から はみ出す・札に かかる ように なって ほかの 先へ うつる ときは、矢印を BOX_SWITCH_HIDE 秒 かくしてから
## 新しい 先に 出す（前は 1 コマで 169 px とんだ。おわんの ふちの だいおう。すべらせると だいおうの 上を よこぎる）
const BOX_SWITCH_HIDE := 0.25
## よけはじめ・よけおわり（だいおうの はこが ゆれて 矢印に かかる・はなれる）で 矢印が 1 コマに BOX_JUMP_SPEED × コマの 時間 px
## より 大きく うごく ときも、BOX_SWITCH_HIDE 秒 かくす（前は 1 コマで 101 px とぶ ことが あった。記録 W2_01_boss_virus 17 章）
const BOX_JUMP_SPEED := 1440.0
var _box_prev := Vector2.INF
var _box_prev_tick := -10
var _box_prev_dodged := false
var _box_side := {}
var _box_tick := {}
var _arrow_tick := 0
var _box_hide := 0.0
## いまの コマで 矢印が だいおうの はこから どけられたか（テストが 見る）
var arrow_dodged := false
func _arrow_off_boxes(cam: Camera3D, p: Vector2, vs: Vector2, m: float) -> Vector2:
	for e in get_tree().get_nodes_in_group("enemy"):
		if not e.has_method("arrow_box") or not e.get("alive") or (e as Node3D).global_position.distance_to(global_position) > ARROW_SPOT_FAR:
			continue
		var pts: PackedVector3Array = e.arrow_box()
		if pts.is_empty():
			continue
		var r := Rect2()
		var behind := false
		for i in pts.size():
			if cam.is_position_behind(pts[i]):
				behind = true
				break
			var q := cam.unproject_position(pts[i])
			r = Rect2(q, Vector2.ZERO) if i == 0 else r.expand(q)
		if behind:
			continue
		var ah := ARROW_HALF * vs.y
		r = r.grow(ah + 8.0)
		if not r.has_point(p):
			continue
		# 前の コマも よけて いたか（よけつづけて いる）
		var id := e.get_instance_id()
		var cont: bool = int(_box_tick.get(id, -10)) >= _arrow_tick - 1
		var cands: Array[Vector2] = [Vector2(r.position.x - 1.0, p.y), Vector2(r.end.x + 1.0, p.y), Vector2(p.x, r.end.y + 1.0)]
		var order: Array = [0, 1, 2]
		order.sort_custom(func(i, j): return cands[i].distance_to(p) < cands[j].distance_to(p))
		# おぼえた 先は よけつづけて いる あいだ だけ。あたらしく よける ときは いちばん 近い 先（前は むかしの 先へ とんだ）
		if cont and _box_side.has(id):
			order.erase(_box_side[id])
			order.push_front(_box_side[id])
		var huds: Array = []
		if Game.hud != null and is_instance_valid(Game.hud) and Game.hud.has_method("hud_rects"):
			huds = Game.hud.hud_rects().values()
		# 札の 下しか 無い ときは 出さない（札は はんとうめいで、下に もぐった 矢印は 見えない。前は 札の 下に 出して いた）
		var pick := -1
		for i in order:
			var c: Vector2 = cands[i]
			if c.x < m or c.x > vs.x - m or c.y > vs.y - m:
				continue
			var free := true
			for hr: Rect2 in huds:
				if hr.grow(ah).has_point(c):
					free = false
					break
			if free:
				pick = i
				break
		if pick < 0:
			return Vector2(NAN, NAN)
		if cont and _box_side.has(id) and _box_side[id] != pick:
			_box_hide = BOX_SWITCH_HIDE
		_box_side[id] = pick
		_box_tick[id] = _arrow_tick
		p = cands[pick]
		arrow_dodged = true
	return p


## 矢印の まん中 p を、世界の 線 a–b（太さの 半分 r m）が 画面に うつる 所から よこへ どける
func _arrow_off_spot(cam: Camera3D, p: Vector2, vs: Vector2, m: float, a: Vector3, b: Vector3, r_world: float) -> Vector2:
	if cam.is_position_behind(a) or cam.is_position_behind(b):
		return p
	var ah := ARROW_HALF * vs.y
	var sa := cam.unproject_position(a)
	var sb := cam.unproject_position(b)
	var mid := (a + b) * 0.5
	var r := cam.unproject_position(mid + cam.global_transform.basis.x * r_world).distance_to(cam.unproject_position(mid))
	var near := Geometry2D.get_closest_point_to_segment(p, sa, sb)
	var need := r + ah + 8.0
	if p.distance_to(near) >= need:
		return p
	# 近い ほうの よこへ。画面から はみ出す ときは はんたいの よこへ
	var side := signf(p.x - near.x) if absf(p.x - near.x) > 1.0 else signf(vs.x * 0.5 - near.x)
	if side == 0.0:
		side = 1.0
	var x := near.x + side * need
	if x < m or x > vs.x - m:
		x = near.x - side * need
	p.x = clampf(x, m, vs.x - m)
	return p


## 大きい てき（arrow_box の ある だいおう）が 近くに いる：矢印は だいおうを よける ふだんの きまり（boss arrow の しらべ）の まま。
## 「ふりかえる」の 矢印は 出さない（だいおう戦の 矢印の 置き場所は だいおうの はこから きめて ある）
func _big_enemy_near() -> bool:
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.has_method("arrow_box") and e.get("alive") and (e as Node3D).global_position.distance_to(global_position) <= ARROW_SPOT_FAR:
			return true
	return false


## みちびき（Level._lead_tick）で てきの 前に とまって いて、矢印の 行き先が その てき：矢印の まん中を てきの 画面の 四角
## （screen_box）の 上 PARKED_ARROW_GAP px に 置く（てきが 画面に いない・四角が 取れない ときは NAN）。前は 矢印が 船の 1.6 m 上
## ＝ まえの てきの 顔の 上に 出た（見なおし 3 の A5）
const PARKED_ARROW_GAP := 10.0
var arrow_over := false          # いま てきの 上に 出して いる（テストが 見る）
var _over_angle := PI
func _parked_over(cam: Camera3D, tp: Vector3, vs: Vector2, top: float) -> Vector2:
	if level == null or not level.has_method("lead_parked_enemy"):
		return Vector2(NAN, NAN)
	var e: Node3D = level.lead_parked_enemy()
	if e == null or not e.has_method("screen_box"):
		return Vector2(NAN, NAN)
	var ep := e.global_position
	if Vector2(ep.x - tp.x, ep.z - tp.z).length() > 4.0:
		return Vector2(NAN, NAN)
	var r: Rect2 = e.screen_box(cam)
	if not r.has_area():
		return Vector2(NAN, NAN)
	# てきの 上。そこが ピコの ふきだしの 下・画面の 上の はしの 外なら、てきの みぎ（ひだりを さす）、だめなら ひだり（みぎを
	# さす）。前は ながい ヒント（3 行）の ふきだしが てきの すぐ 上に 来て、矢印を かくした
	var h := ARROW_HALF * vs.y
	var msg := Rect2()
	if Game.hud != null and is_instance_valid(Game.hud) and Game.hud.has_method("msg_rect"):
		msg = Game.hud.msg_rect()
	# よこの 矢印は ふきだしの すぐ 下まで さげて よい（矢印の まん中が てきの 下の はしの すこし 下まで）
	var cy := r.get_center().y
	if msg.has_area():
		cy = minf(maxf(cy, msg.end.y + h + 4.0), r.end.y + h * 0.5)
	var spots := [
		[Vector2(r.get_center().x, r.position.y - h - PARKED_ARROW_GAP), PI],
		[Vector2(r.end.x + h + PARKED_ARROW_GAP, cy), -PI / 2.0],
		[Vector2(r.position.x - h - PARKED_ARROW_GAP, cy), PI / 2.0],
	]
	for sp in spots:
		var c: Vector2 = sp[0]
		var box := Rect2(c - Vector2(h, h), Vector2(h, h) * 2.0)
		if c.y - h < top or c.x - h < 0.0 or c.x + h > vs.x or (msg.has_area() and msg.intersects(box)):
			continue
		_over_angle = sp[1]
		return c
	_over_angle = PI
	return spots[0][0]


## カメラが うごいた あとに よばれる（follow_camera.gd）：矢印は いまの カメラに 合わせて 置く
func camera_moved(delta: float) -> void:
	_update_arrow(delta)


func _update_arrow(delta: float) -> void:
	if level == null or not level.has_method("current_target_position"):
		arrow.visible = false
		return
	var tp: Vector3 = level.current_target_position()
	if tp == Vector3.INF:
		arrow.visible = false
		return
	var to := tp - global_position
	to.y = 0.0
	if to.length() < 3.0:
		arrow.visible = false
		return
	# おうえんした なかまが うれしい 顔を 見せて いる あいだは 出さない（矢印は 船の 少し 先の 画面に 出て、顔に かぶさる。friend.gd）
	for f in get_tree().get_nodes_in_group("friend"):
		if f.has_method("holds_arrow") and f.holds_arrow():
			arrow.visible = false
			return
	# 話の おわりの ひと場面の あいだも 出さない（行き先の ゴールの 前で むれと なかまが たたかって いる。矢印が かぶさる）
	if level.has_method("finale_running") and level.finale_running():
		arrow.visible = false
		return
	# 行き先の だいおうが 近くで 画面に 見えて いる あいだも 出さない（boss.gd の holds_arrow。矢印が ふたと コアに かぶさる）
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.has_method("holds_arrow") and e.holds_arrow():
			arrow.visible = false
			return
	# 指す 向きは いけを よける 道（level.arrow_waypoint）。かくす きまり（近い・見えて いる）は 本当の 行き先で きめる
	var real_to := to
	if level.has_method("arrow_waypoint"):
		to = level.arrow_waypoint(global_position, tp) - global_position
		to.y = 0.0
	# くだの 場所で 行き先が 道の 先に ある ときは 出さない（道は 1 本。まえを 指す 矢印が ずっと 出て いると じゃまに なる）
	if level.get("stage") is Dictionary and level.stage.get("kind", "") == "tube" and level.get("path") != null and level.path.is_valid():
		var pd: Vector3 = level.path.direction_at(global_position)
		pd.y = 0.0
		if pd.length() > 0.01 and pd.normalized().dot(to.normalized()) > cos(deg_to_rad(35.0)):
			arrow.visible = false
			return
	arrow.visible = true
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# いつも 画面に 向ける（大きさは そのまま：撮影の 道具は 大きさ 0 で かくす）
	var sc := arrow.scale
	var cb := cam.global_transform.basis.orthonormalized()
	var bob := sin(Time.get_ticks_msec() / 200.0) * 0.1
	var at := global_position + Vector3.UP * (ARROW_Y + bob)
	# 画面の 上での 大きさは いつも 同じ：カメラが ふだんより 近い（かべの 前）ときは 小さく する。
	# 画面の はしで 切れない ように、はみ出す ときは 内がわへ よせる（前は かべの 前で 大きく なって 上の はしで 切れた）
	var depth := -(cam.global_transform.affine_inverse() * at).z
	var k := clampf(depth / ARROW_REF_DEPTH, 0.1, 1.0)
	var dart := arrow.get_node("Dart") as Node3D
	var turn := arrow.get_node("Turn") as Node3D
	dart.scale = Vector3(k, k, k)
	# 行き先を カメラから 見た 向き（x ＝ 右、-z ＝ おく）。0 ＝ まえ（画面の 上）、＋ ＝ 右
	var rel := cb.inverse() * to
	var want := atan2(rel.x, -rel.z)
	# 行き先が うしろ（ひろい 場所）：下むきの 矢じるしを 道の 上（船の すぐ 上 ＝ まえに ある もの）に 出さず、
	# 船の よこに「くるっと ふりかえる」の まがった 矢印を 出す（まわる がわの よこ）。前は 下むきの 矢じるしが 口の
	# のどの ゴールの 輪の 上に のって「ここへ 入れ」に 見えた（見なおし A1）。くだでは うしろへは ↓ で もどる ので 前の まま。
	# 出る 所が かわる とき（まえ ⇔ うしろ、まわる がわ）は しばらく かくす（1 コマで とばさない）
	var was_behind := arrow_behind
	var wide: bool = not (level.get("stage") is Dictionary and level.stage.get("kind", "") == "tube")
	arrow_behind = wide and absf(want) > (BEHIND_OFF if arrow_behind else BEHIND_ON) and not _big_enemy_near()
	if arrow_behind != was_behind:
		_box_hide = BOX_SWITCH_HIDE
		_behind_side = 0.0
		arrow.visible = false
		return
	if arrow_behind:
		# まがる がわ：まうしろ（±BEHIND_SIDE_KEEP）では 前の がわの まま（船が まわって まうしろを よこぎっても 左右に とばない）
		var want_side := 1.0 if want > 0.0 else -1.0
		if _behind_side == 0.0:
			_behind_side = want_side
		elif want_side != _behind_side and absf(want) < PI - BEHIND_SIDE_KEEP:
			_behind_side = want_side
			_box_hide = BOX_SWITCH_HIDE
			arrow.visible = false
			return
	else:
		_behind_side = 0.0
	dart.visible = not arrow_behind
	turn.visible = arrow_behind
	turn.scale = Vector3(-_behind_side * k * BEHIND_SIZE, k * BEHIND_SIZE, k)   # もとの 形は ひだりまわり（↶）。みぎへ まわる ときは はんてん
	if depth > cam.near:
		var vs := get_viewport().get_visible_rect().size
		var sp := cam.unproject_position(at)
		var m := ARROW_EDGE * vs.y
		# 上は 場所の 名前の 帯の 下まで（上の はしへ よせると、はんとうめいの 帯の 下に もぐって 見えにくかった）
		var top := m
		if Game.hud != null and is_instance_valid(Game.hud) and Game.hud.has_method("hud_rects"):
			var bar: Rect2 = Game.hud.hud_rects().get("title", Rect2())
			if bar.size.y > 0.0:
				top = maxf(m, bar.end.y + ARROW_HALF * vs.y + 8.0)
		var base := sp
		var over := _parked_over(cam, tp, vs, top)
		if not is_nan(over.x):
			# みちびきで てきの 前に とまって いる：矢印は てきの 頭の 上で 下を さす（ふきだしが あれば よこ。てきの 顔に かさねない）
			arrow_over = true
			var ov := Vector2(clampf(over.x, m, vs.x - m), clampf(over.y, top, vs.y - m))
			at = cam.project_position(ov, depth)
			turn_spot = ov
			arrow_angle = _over_angle
			arrow.global_transform = Transform3D(cb.scaled(sc), at)
			dart.rotation.z = -arrow_angle
			return
		arrow_over = false
		if arrow_behind:
			# 船の よこ（まがる がわ）。てき・とどけ先・HUD を よける きまりは ふだんの 矢印と 同じ
			var ship_sp := cam.unproject_position(global_position + Vector3.UP * 0.5)
			base = ship_sp + Vector2(_behind_side * BEHIND_DX * vs.y, -BEHIND_DY * vs.y)
		var inside := Vector2(clampf(base.x, m, vs.x - m), clampf(base.y, top, vs.y - m))
		inside = _arrow_off_deliver(cam, inside, vs, m)
		arrow_dodged = false
		_arrow_tick += 1
		inside = _arrow_off_boxes(cam, inside, vs, m)
		if not is_nan(inside.x):
			var fr := Engine.get_physics_frames()
			if _box_prev_tick == fr - 1 and (arrow_dodged or _box_prev_dodged) and inside.distance_to(_box_prev) > BOX_JUMP_SPEED * maxf(delta, 1.0 / 120.0):
				_box_hide = BOX_SWITCH_HIDE
			_box_prev = inside
			_box_prev_tick = fr
			_box_prev_dodged = arrow_dodged
		if is_nan(inside.x):
			# よける 所が 画面に ない（てきが 画面いっぱい）：出さない
			arrow.visible = false
			return
		if _box_hide > 0.0:
			# よける 先を かえた ところ：しばらく かくす（1 コマで とばさない）
			_box_hide -= delta
			arrow.visible = false
			return
		if inside != sp:
			at = cam.project_position(inside, depth)
		turn_spot = inside
	arrow_angle = lerp_angle(arrow_angle, want, minf(1.0, 8.0 * delta))
	arrow.global_transform = Transform3D(cb.scaled(sc), at)
	dart.rotation.z = -arrow_angle
	# 行き先が すぐ まえに 見えて いる あいだは かくす（矢印が 相手に かぶさる）
	if not arrow_behind and real_to.length() < ARROW_NEAR and absf(want) < ARROW_NEAR_ANGLE:
		arrow.visible = false
