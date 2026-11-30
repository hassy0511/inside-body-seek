class_name FoodLump
extends Area3D
## のみこんだ ばかりの たべものの かたまり（しょくどう。カルテ 2 の「はやぐい」）。peristalsis.gd が 出して 動かす。
## やわらかい：ミクロごうが ぶつかると ぷるんと ゆれて、ミクロごうは はねかえって なみから おちる（ハートは へらない）。
## 色は 雰囲気画の かたまり（もも色 #F8BF97）。

const PEACH := Color("#F8BF97")

var peri: Node = null
var radius := 1.4
var prog := 0.0          # 道の 上の 位置（m）
var side := 0.0          # よこの ずれ（m。右が ＋）
var base_speed := 4.0
var carried := false     # なみの わが おして はこんで いる（船に ぶつからない）
var gone := false        # い（胃）に 入った
var ghost := false       # 5 かい おちた あと：すけて ぶつからない（peristalsis.gd の やさしく）
var spent := 0.0         # ぶつかった・すべった あと この 秒は もう ぶつからない
var _wobble := 0.0       # ゆれの 大きさ（ぶつかると 1）
var _t := 0.0
var _body: Node3D
var _mat: StandardMaterial3D
var alpha := 1.0         # いまの こさ（テストが 見る）
## 船の うしろの かたまりは カメラの 近くで うすく する（うしろから 来て カメラと 船の あいだを ぬける かたまりが 画面を ふさがない）。
## カメラから まんなかまでが FADE_FAR m より 遠ければ そのまま、HIDE_NEAR m より 近ければ 見えない、あいだは なめらかに
## （Level._fade_signs と 同じ やりかた）。船の よこ・まえの かたまりは うすく しない（よけるのが ずるく ならない）：
## 道の 上で 船より BEHIND_SPAN m うしろへ いく あいだに だんだん うすく なる ように する（よこへ 来た ときに ぱっと こく ならない）。
## ふちが 船から KEEP_NEAR m いない で まえ・よこ なら いつも こい まま。カメラの すぐ 前（CLOSE_HIDE m）は どこでも 見せない。
## 当たり（Area3D）は かわらない。前は visibility_range で 消そうと して いたが、この 描画方式では フェードが きかず、
## 消える 直前に 画面の 4 分の 1 を ふさいで いた（ep02 の 見なおし）。しょくどうの カメラは なみに のると 船の 8 m ほど うしろ
const FADE_FAR := 10.0
const HIDE_NEAR := 5.5
const BEHIND_SPAN := 2.0
const CLOSE_FADE := 3.5
const CLOSE_HIDE := 2.0
const KEEP_NEAR := 2.0


func _ready() -> void:
	collision_layer = 16      # trigger（プレイヤーの Hitbox が 見る）
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	# 当たりは たての 円柱（球だと、まるい くだの かべぎわを とおる 船は 1.4 m ほど 高く、よこに ならんでも 上を ぬけた）
	var s := CylinderShape3D.new()
	s.radius = radius * 0.85
	s.height = radius * 2.0 + 3.0
	cs.shape = s
	add_child(cs)
	_body = Node3D.new()
	add_child(_body)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = PEACH
	mat.roughness = 0.45
	mat.rim_enabled = true
	mat.rim = 0.3
	# しょくどうの 光は 赤く うすぐらい：少しだけ 自分で 光らせて 雰囲気画の もも色に（測った 色は docs/art_orders/W3_01_食道_取り込みの結果.md の 4.4）
	mat.emission_enabled = true
	mat.emission = PEACH
	mat.emission_energy_multiplier = 0.25   # 0.5 だと 平らな 切りぬきに 見えた：上は 光で 明るく、下は かげで こく
	_mat = mat
	# ふぞろいな まるい かたまり（大きな 玉 1 つ ＋ 小さな こぶ 2 つ）
	for b in [[Vector3.ZERO, Vector3(1.0, 0.78, 1.08)], [Vector3(0.45, 0.25, -0.35), Vector3(0.55, 0.5, 0.55)], [Vector3(-0.5, 0.15, 0.4), Vector3(0.5, 0.45, 0.5)]]:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 24
		sm.rings = 12
		mi.mesh = sm
		mi.material_override = mat
		mi.position = (b[0] as Vector3) * radius
		mi.scale = (b[1] as Vector3) * radius
		_body.add_child(mi)
	add_to_group("lump")


func on_player_touch(player: Node) -> void:
	if peri != null and is_instance_valid(peri):
		peri.on_lump_touched(self, player)


func wobble() -> void:
	_wobble = 1.0


func _process(delta: float) -> void:
	_t += delta
	spent = maxf(spent - delta, 0.0)
	_wobble = maxf(_wobble - delta * 1.2, 0.0)
	var a := 0.04 + 0.22 * _wobble
	var w := sin(_t * (5.0 + 9.0 * _wobble)) * a
	_body.scale = Vector3(1.0 + w, 1.0 - w, 1.0 + w)
	_fade()


## カメラからの きょりで うすく する（FADE_FAR の 説明）
func _fade() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _mat == null:
		return
	var camd := cam.global_position.distance_to(global_position)
	var a := lerpf(1.0, smoothstep(HIDE_NEAR, FADE_FAR, camd), _behind()) * smoothstep(CLOSE_HIDE, CLOSE_FADE, camd)
	if a < 1.0 and _near_ship():
		a = 1.0
	if ghost:
		a = minf(a, 0.35)
	alpha = a
	_body.visible = a > 0.01
	if a >= 0.99:
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		_mat.albedo_color.a = 1.0
	else:
		# さきに ふかさだけ かく：こぶの かさなりが すけて 見えない
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		_mat.albedo_color.a = a


## 船の まえ・よこ ＝ 0、船より BEHIND_SPAN m いじょう うしろ ＝ 1（道の 向きで はかる。ふちが 船の よこに かかって いれば よこ）
func _behind() -> float:
	if peri == null or not is_instance_valid(peri) or peri.level == null or peri.level.player == null:
		return 1.0
	var ship: Vector3 = peri.level.player.global_position
	var along := (global_position - ship).dot(peri.level.path_direction_at(ship))
	var r := radius * scale.x
	return smoothstep(-r, -r - BEHIND_SPAN, along)


## 船の まえか よこに いて、ふちが 船から KEEP_NEAR m いない か
func _near_ship() -> bool:
	if peri == null or not is_instance_valid(peri) or peri.level == null or peri.level.player == null:
		return false
	var ship: Vector3 = peri.level.player.global_position
	var to := global_position - ship
	var r := radius * scale.x
	if to.length() - r > KEEP_NEAR:
		return false
	return to.dot(peri.level.path_direction_at(ship)) >= -r
