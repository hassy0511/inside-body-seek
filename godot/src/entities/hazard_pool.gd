class_name HazardPool
extends Area3D
## いえきの いけ。入ると すぐ しらせ（ピコの「いえきだ！」・ブブッの 音・船の まわりの ゆげ）と おそく なる。
## ハートは すぐには へらない：船の まんなかが つづけて GRACE 秒 いけの 中に いて、しらせが WARN_FIRST 秒
## 出て いた ときだけ 1 つ へる（しらせより 先に へる ことは ない）
## （ふちを かすめる くらい（4 m）なら へらない。いちばん 小さい いけでも まんなかを よこぎれば へる）。
## へった あとは いけを 出て 1 びょう たつまで もう へらない（player.gd の pool_hurt）。
## しらせの 文は ほかの 物語の 文が とめて いる（hold）あいだは 出せない。出せなかった ときは
## いけに いる あいだ 毎フレーム 出しなおす（前は 出せなくても 6 秒 まって いて、しらせが 消えて いた）。
##
## 見た目：マーカーの 高さに 平らな 水面（光らない 琥珀色。ゴールの 黄色と まぎれない）。
## ゆかの くぼみ と ふちは 場所の モデルに ある（blender/stage_stomach.py の POOL_*）。くぼみの 坂が 水面を
## よこぎる ところが ちょうど 半径 radius なので、水の ふち ＝ 半径 radius。水面の 円は それより 少し 大きく、
## はみ出した ぶんは ふちの 下に かくれる。
## あぶない ところ：ミクロごうの まんなかが 水の ふち（radius）より 内がわに 入った とき だけ。
## （当たりの 円柱を SHIP_R だけ 小さく する。ミクロごうの 当たりは 半径 SHIP_R の 球）
## いけを 出さない 場面（とおりみち）では、くぼみは からの まま（ゆかの 色の ふちと 少し こい 底）。

## player.gd の Hitbox の 半径
const SHIP_R := 0.7
## 水面の 円の 大きさ（radius より 外は ふちの 下に かくれる）
const SURFACE_OVER := 0.35
const AMBER := Color("#F5981F")
## 入ってから ハートが へるまでの 秒（船の まんなかが つづけて いけの 中に いた 時間）。
## はかった（↑ で）：ふちを 4 m かすめると 0.77〜1.00 秒（いけの くぼみの 坂で おそく なる ぶん ちがう）、
## いちばん 小さい いけ（r5）の まんなかを よこぎると ↑ 1.6 秒・ダッシュ 1.2 秒
const GRACE := 1.1
const WARN_TEXT := "いえきだ！ はやく いけから でよう！"
## しらせを 出したら つぎまで この 秒 まつ
const WARN_CD := 6.0
## しらせが 出て から ハートが へるまで 少なくとも この 秒（物語の 文の hold で しらせが おくれた とき、
## しらせより 先に へらない）
const WARN_FIRST := 0.5
## いけの ふちで てきに 当てた・やっつけた（Enemy.last_win_frame）あと この 秒は ハートを へらさない（しらせは 出す）。
## ピロリきんは いけの 上の かべの さいぼうを まわるので、矢印に ついて いって うつ 子は ふちに 入る：前は やっつけた
## ぽん！と「いえきだ！」が いっしょに 出て、0.9 秒 あとに ハートが へった（見なおし 3 の 9）。この 秒が すぎても いけに
## いる 船からは へる（いけに いすわる 船は いつもと 同じ）。当てた ときの 船が この いけの 水の ふちから KILL_NEAR m より
## 外に いたら まもらない（よそで やっつけて から いけに 入った 船は いつもと 同じ）
const KILL_GRACE := 2.0
const KILL_NEAR := 3.0
## いけに いる あいだ ゆげを 出す 間かく（秒）
const STEAM_EVERY := 0.22

var radius := 5.0
var level: Node = null
var kind := "acid"
var _warn_cd := 0.0
var _warn_shown := false   # Game.said で 本当に 出たか（ラムダでは なく メンバで うける）
var _steam_cd := 0.0
var _mesh: MeshInstance3D


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = maxf(radius - SHIP_R, 0.3)
	s.height = 3.0
	cs.shape = s
	cs.position = Vector3(0, 1.0, 0)
	add_child(cs)
	_mesh = MeshInstance3D.new()
	_mesh.name = "Juice"
	_mesh.mesh = _disc(radius + SURFACE_OVER)
	_mesh.material_override = _material()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	add_to_group("hazard")
	Game.said.connect(_on_said)


func _on_said(text: String) -> void:
	if text == WARN_TEXT:
		_warn_shown = true


func _process(delta: float) -> void:
	_warn_cd = maxf(_warn_cd - delta, 0.0)
	_steam_cd = maxf(_steam_cd - delta, 0.0)
	# ゆっくり まわす：円なので ふちは うごかず、中の うすい もようだけが ながれる
	_mesh.rotation.y += delta * 0.06


## 場所の "look" の "juice"（無ければ 琥珀色）。光らない：場所の 面と 同じ ねんどの 見えかた
func _material() -> Material:
	var stage: Dictionary = level.stage if level != null and level.get("stage") is Dictionary else {}
	var look: Dictionary = stage.get("look", {})
	var surf: Dictionary = look.get("surfaces", {})
	if surf.has("juice"):
		return StageLook.material(String(stage.get("id", "")), "juice", surf["juice"], look)
	var m := ModelLib.flat_material(AMBER)
	m.roughness = 0.6
	return m


## 平らな 円（上向き）。頂点の 色で うすい うずの もよう（雰囲気画の 水面の 明るい むら）
static func _disc(r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 10
	var seg := 64
	var pts: Array = []
	for i in rings + 1:
		var row: Array = []
		var rr := r * float(i) / rings
		for j in seg:
			var a := TAU * j / seg
			var p := Vector3(cos(a) * rr, 0.0, sin(a) * rr)
			var swirl := 0.5 + 0.5 * sin(a * 2.0 + rr * 0.9) * sin(rr * 0.7 + 0.5)
			var k := 0.95 + 0.08 * swirl
			row.append([p, Color(k, k, k * 0.98)])
		pts.append(row)
	for i in rings:
		for j in seg:
			var j2 := (j + 1) % seg
			for v in [pts[i][j], pts[i + 1][j], pts[i + 1][j2], pts[i][j], pts[i + 1][j2], pts[i][j2]]:
				st.set_color(v[1])
				st.set_normal(Vector3.UP)
				st.add_vertex(v[0])
	return st.commit()


func on_player_stay(player: Node, _delta: float) -> void:
	player.speed_mult = minf(player.speed_mult, 0.55)
	var entering: bool = float(player.get("pool_time")) <= 0.0
	if entering:
		Sfx.play("acid_warn")
		_steam_cd = 0.0
	if _steam_cd <= 0.0 and player is Node3D:
		_steam_cd = STEAM_EVERY
		_steam((player as Node3D).global_position)
	if player.has_method("pool_fizz"):
		player.pool_fizz()   # ねんえきの バリアが あれば 緑の あわ（入った コマから。ハートが へる 前に「はたらいて いる」が 見える）
	# しらせ：本当に 出た ときだけ 6 秒 まつ。出せなかったら（物語の 文の hold）つぎの フレームで また ためす
	if _warn_cd <= 0.0:
		_warn_shown = false
		Game.say(WARN_TEXT, 2.5)
		if _warn_shown:
			_warn_cd = WARN_CD
	if player.has_method("pool_hurt"):
		# しらせが 出て から 何 秒か（まだ 出て いなければ −1。HUD が ない ときは 出た ことに する）
		var warned := WARN_CD - _warn_cd if _warn_cd > 0.0 else -1.0
		if Game.hud == null or not is_instance_valid(Game.hud):
			warned = WARN_CD
		if in_kill_grace():
			warned = -1.0   # ふちで やっつけた すぐ あと：まだ へらさない（player.gd の pool_hurt は しらせの 前と 同じに あつかう）
		player.pool_hurt(global_position, warned)


## いけに いる 船の まわりから のぼる ゆげ（白い まるが ふくらみながら 上へ 消える）。絵は 使わない
func _steam(at: Vector3) -> void:
	var y := global_position.y + 0.15
	for i in 2:
		var a := randf() * TAU
		var r := randf_range(0.6, 1.3)
		var puff := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.32
		sm.height = 0.5
		sm.radial_segments = 20
		sm.rings = 10
		puff.mesh = sm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1.0, 0.96, 0.9, 0.6)
		puff.material_override = m
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(puff)
		puff.global_position = Vector3(at.x + cos(a) * r, y, at.z + sin(a) * r)
		puff.scale = Vector3.ONE * 0.5
		var t := puff.create_tween().set_parallel(true)
		t.tween_property(puff, "global_position:y", y + 1.8, 0.8).set_ease(Tween.EASE_OUT)
		t.tween_property(puff, "scale", Vector3.ONE * 1.4, 0.8)
		t.tween_property(m, "albedo_color:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
		t.chain().tween_callback(puff.queue_free)


## いま ふちで やっつけた あとの まもりの 中か（KILL_GRACE）
func in_kill_grace() -> bool:
	var since := float(Engine.get_physics_frames() - Enemy.last_win_frame) / float(Engine.physics_ticks_per_second)
	if since >= KILL_GRACE or Enemy.last_win_ship == Vector3.INF:
		return false
	var d := Vector2(Enemy.last_win_ship.x - global_position.x, Enemy.last_win_ship.z - global_position.z).length()
	return d < radius + KILL_NEAR
