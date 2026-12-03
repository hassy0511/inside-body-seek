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

## カメラの 近くを とおる ひろうものは あみめで ぬく（材質の 距離フェード。friend.gd の near_fade と 同じ しくみ。
## モデル・ハートの ふち（HeartRim）・うしろの 光を いっしょに）。前は 船が とりのがした ハート（ハートが いっぱいの ときも）が
## カメラの よこを とおって、画面の かどに 200 px の ハートと 光が 出た（見なおし 22c）。
## ・船が とれない もの（ハートが いっぱいの ときの ハート）は、いちばん 近い 点が カメラから IDLE_FAR m で ぬきはじめ、IDLE_GONE m で
##   消える（船の そばでも）。からだ ぜんぶを 同じ こさで ぬく（_even_window）。前は 船の そばだから と のこして、ハートが
##   いっぱいの 子の 画面の かどに 1.5 秒 まっくらな 大きい ハートが いた。画素ごとに ぬくと 手前の はしだけ ぬけた（ためした）。
## ・とれる もので 船から とおい（ひろえる きょり ＋ FREE_FROM m より 先）か、船が はなれて いく うしろの ものは、いちばん 近い
##   点が カメラから NEAR_FAR m で ぬきはじめる。6 m より 先は かわらない。
## ・とれる もので 船の すぐ そば（いま・もうすぐ とれる）の ものは、カメラから「船 − TAKE_REACH − モデルの 大きさ」より 近く
##   ならない（三角形の 2 辺）ので、ぬきはじめを そこまで さげる：船が とれる ひろうものは いつも ぜんぶ 見える。
## ・どれも からだ ぜんぶを 同じ こさで ぬく（_even_window。こさは いちばん 近い 点の きょりで きめる）。ぬきはじめと ぬきおわりは NEAR_FADE_LEN m。ぬく がわへは W_RISE（1 秒に）で ゆっくり、見せる がわへは すぐ
const NEAR_FAR := 4.5         # とれる ものの ぬきはじめ（いちばん 近い 点が カメラから この m。6 m の 絵は かわらない）
const IDLE_FAR := 5.2         # とれない ものの ぬきはじめ（いちばん 近い 点が カメラから この m。ハートの まん中が 6 m なら 5.25 m：かわらない）
const IDLE_GONE := 4.5        # とれない ものが 見えなく なる（いちばん 近い 点。カメラの 4.4〜4.6 m に 1.5 秒 いた ハートが 消える）
const FREE_FROM := 0.5        # ひろえる きょりより この m 先から ぬきはじめを NEAR_FAR へ あげて いき、
const FREE_FULL := 2.0        # この m 先で NEAR_FAR
const BEHIND_FROM := 0.3      # 船の うしろの ものは ひろえる きょりより この m 先から（船が 1 m/s より はやく はなれて いく とき）
const TAKE_REACH := 1.8       # ひろえる きょり：ひろうものの 球 1.1 ＋ 船の 当たり（Hitbox）0.7
const NEAR_FADE_LEN := 1.2    # ぬきはじめから この m 手前で 見えなく なる
const W_RISE := 2.5           # ぬく がわへ うつる はやさ（1 秒に。ぱっと 消えない）
## うしろの 光と ハートの ふち（うらがえした 殻）は からだの こさ（いちばん 近い ところ）に つける：光は こさ 1 → RIM_A で
## 0 へ、殻は こさが RIM_A より 下で ぬく（材質の きょりを とおくに おく）。からだが まっくらな あいだは どちらも のこす
## （前は からだより 先に 消して、まっくらな ハートが ふちも 光も なく 赤い 口に とけ、ふちが 1 コマで もどった）。
## からだが こく ぬける まえに 消すのは、あみめの あなから 光と 殻の 内がわ（白）が 白い つぶつぶに 見えた ため（ためした）
const RIM_A := 0.6
const RIM_BACK := 0.05        # 殻を もどす ときの ゆとり（こさの ゆれで ついたり きえたり しない）
const BOB := 0.2              # 上下の ゆれ（_process）
var near_mats: Array[BaseMaterial3D] = []
var rim_mats: Array[BaseMaterial3D] = []   # near_mats の うち ハートの ふち（HeartRim）
var rim_off := false
var _reach_extent := 0.0      # ひろうものの 原点から モデルの いちばん はしまで（ゆれ こみ）
var _model_r := 0.0           # モデルの 原点から いちばん はしまで
var _box := AABB()            # モデルの 形の 箱（モデルの 中の 向きで）
var near_far := 0.0           # いま 材質に わたした きょり（distance_fade_max_distance。_even_window では 逆むきも ある）
var near_gone := 0.0          # いま 材質に わたした きょり（distance_fade_min_distance）
var body_alpha := 1.0         # いまの からだの いちばん 近い ところの こさ
var _w := 0.0                 # 0 ＝ 船の そば（とれる）、1 ＝ ぬいて よい（時間で ならす）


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
	_setup_near_fade()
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


## GLB の 材質は ほかの ひろうものと 共有なので 写して から（Friend.near_fade）。はじめは ぬかない。
## モデルの 原点から いちばん 遠い 点（まわっても かわらない 球）＋ モデルの 高さ（0.3 ＋ ゆれ）
func _setup_near_fade() -> void:
	var all := Friend.near_fade(model, 0.0, 0.001)
	for m in all:
		if m.resource_name == "HeartRim":
			rim_mats.append(m)
		else:
			near_mats.append(m)
	var r := 0.0
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var local: AABB = (model.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
		_box = local if first else _box.merge(local)
		first = false
		# モデルの 原点の まわりの 箱（モデルの 大きさ・ModelLib の fit こみ）
		var box: AABB = Transform3D(model.transform.basis, Vector3.ZERO) * local
		for i in 8:
			r = maxf(r, box.get_endpoint(i).length())
	_model_r = r
	_reach_extent = r + 0.3 + BOB


## 船が いま この ひろうものを とれるか（ハートは ハートが へって いる ときだけ。on_player_touch と 同じ きまり）
func can_take(ship: Node) -> bool:
	if kind == "heart_item" and ship.get("hearts") != null and int(ship.hearts) >= int(ship.MAX_HEARTS):
		return false
	return true


## いまの カメラと 船から ぬく きょりを きめる（毎フレーム。delta < 0 は ならさずに すぐ）。船が いなければ ぬかない
func update_near_fade(delta := -1.0) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var ship: Node3D = level.get("player") if level != null else null
	var far := 0.0
	var idle := false
	if cam != null and ship != null and is_instance_valid(ship):
		var safe := cam.global_position.distance_to(ship.global_position) - TAKE_REACH - _reach_extent
		var ds := global_position.distance_to(ship.global_position)
		var want := 1.0
		idle = not can_take(ship)
		if not idle:
			want = smoothstep(TAKE_REACH + FREE_FROM, TAKE_REACH + FREE_FULL, ds)
			# 船が はなれて いく うしろの もの（ひろえる きょりの 外）：船が もどらないと とれない
			var v: Vector3 = ship.get("velocity") if ship.get("velocity") != null else Vector3.ZERO
			var to := global_position - ship.global_position
			v.y = 0.0
			to.y = 0.0
			if v.length() > 1.0 and to.length() > 0.01 and ds > TAKE_REACH + BEHIND_FROM:
				want = maxf(want, 1.0 - smoothstep(-0.4, -0.1, to.normalized().dot(v.normalized())))
		_w = want if (want < _w or delta < 0.0) else move_toward(_w, want, W_RISE * delta)
		far = lerpf(safe, maxf(safe, NEAR_FAR), _w)
	near_far = maxf(far, 0.001)
	near_gone = maxf(far - NEAR_FADE_LEN, 0.0)
	# モデルの 箱（いまの 向き）の いちばん 近い 点と いちばん 遠い 点：まわる ハートの 球で はかると 0.3 m ほど 近く 出て、
	# からだが まだ こいのに ふちが 消えた
	var dn := INF
	var dmid := INF
	if cam != null:
		var lc: Vector3 = model.global_transform.affine_inverse() * cam.global_position
		dn = cam.global_position.distance_to(model.global_transform * lc.clamp(_box.position, _box.end))
		dmid = cam.global_position.distance_to(model.global_transform * _box.get_center())
	# からだ ぜんぶを 同じ こさで ぬく（こさは いちばん 近い 点の きょりで きめる）。画素ごとの きょりで ぬくと、大きい ハートは
	# 手前の はしだけ ぬけて、のこりが あみめの まま 画面の かどに いた（ためした）
	body_alpha = 1.0
	if dn < INF:
		if idle:
			body_alpha = lerpf(1.0, clampf((dn - IDLE_GONE) / (IDLE_FAR - IDLE_GONE), 0.0, 1.0), _w)
		elif near_far > 0.01:
			body_alpha = clampf((dn - near_gone) / maxf(near_far - near_gone, 0.001), 0.0, 1.0)
	if body_alpha >= 0.999:
		near_gone = 0.0
		near_far = 0.001
	elif body_alpha <= 0.001:
		near_gone = 999.0
		near_far = 1000.0
	else:
		_even_window(body_alpha, dmid)
	Friend.set_near_fade(near_mats, near_gone, near_far)
	var a := smoothstep(RIM_A, 1.0, body_alpha)
	(halo.material_override as ShaderMaterial).set_shader_parameter("near_alpha", a)
	if rim_off:
		rim_off = body_alpha < RIM_A + RIM_BACK
	else:
		rim_off = body_alpha < RIM_A
	if rim_off:
		Friend.set_near_fade(rim_mats, 999.0, 1000.0)
	else:
		Friend.set_near_fade(rim_mats, near_gone, near_far)


## からだ ぜんぶが ほぼ 同じ こさ a に なる 材質の きょり（材質は smoothstep(min, max, 画素の きょり)）。まどを モデルの
## 大きさより ずっと ながく（まん中の きょりの 2 ばい）とり、まん中の きょりで smoothstep が a に なる ところに おく。
## min・max が 0 より 小さく ならない ように、a が 0.5 より 上は まどを 逆むき（max < min：遠い ほど うすい）に する
func _even_window(a: float, dmid: float) -> void:
	var s := 0.5 - sin(asin(clampf(1.0 - 2.0 * a, -1.0, 1.0)) / 3.0)   # smoothstep(s) = a
	var l := 2.0 * dmid
	if s <= 0.5:
		near_gone = dmid - s * l
		near_far = near_gone + l
	else:
		near_gone = dmid + s * l
		near_far = near_gone - l


func _process(delta: float) -> void:
	_t += delta
	model.position.y = 0.3 + sin(_t * 2.0) * BOB
	model.rotation.y += delta * 1.5
	halo.position = model.position
	update_near_fade(delta)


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
