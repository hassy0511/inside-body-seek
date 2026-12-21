class_name AirBubble
extends Area3D
## のみこんだ くうきの あわ（しょくどう。2 だんめ から。peristalsis.gd が 出して 動かす）。
## のんだり たべたり すると くうきも 少し いっしょに のみこむ（本当。い（胃）に たまって げっぷで 出る）。
## すきとおった くすんだ うすい 色の まるい あわ。よこに ゆっくり ゆれる（だんの "sway"。3 秒で 1 往復）。
## 光らない（「とる もの」は 明るい 緑の つぶ。あわは「よける もの」）：からだは くすんだ うすい 色、ふちは ゆかより 暗い
## わ（assets/shaders/bubble_rim.gdshader）、きりを うけない（とおくで ピンクに とけない）、足もとの ゆかに こい まるい かげ
## （どこに あるか・どれだけ 近いかが わかる）。前は 水色に 光って いて、つぶと 同じ「光る まる」に 見えた。
## 見える 大きさは 半径の DRAW_K 倍（1.2 m）、当たりは 半径の 0.9 倍（0.9 m）：見た目より 少し 内がわで ぶつかる。
## ミクロごうが ぶつかると「ぽよん」と ゆれて われ（popped：すっと 消える）、ミクロごうは なみから おちる（ハートは へらない）。
## 2 だんめ からは 2 つ ならんで となりあう レーンを ふさぐ 列（row_gap ＝ あいた レーン）も ある。列の あわは ゆれない。
## 絵は まだ 仮（コードで 描く）。発注は docs/art_orders/ の しょくどうの 発注書。

const NEAR_GONE := 2.0   # カメラから この m より 近い ところは 見えない
const NEAR_FULL := 4.5   # この m より 遠ければ ふつうに 見える
const DRAW_K := 1.2      # 見える 大きさ（半径の 倍）
const BODY := Color(0.70, 0.64, 0.76)     # からだ（くすんだ うすい むらさきの 灰色。光らない。ゆかと 同じか 少し 暗い）
const BODY_A := 0.5
const RIM := Color(0.27, 0.12, 0.27)      # ふちの わ（ゆかの ピンクより 暗い）
const RIM_A := 1.0
const SHADOW_A := 0.55
const RimShader := preload("res://assets/shaders/bubble_rim.gdshader")

var peri: Node = null
var radius := 1.0
var prog := 0.0          # 道の 上の 位置（m）
var side := 0.0          # よこの ずれ（m。右が ＋）
var base_side := 0.0
var sway := 0.0
var phase := 0.0
var t := 0.0
var carried := false     # あわは はこばれない（かたまりと 同じ 名前で peristalsis が 読む）
var gone := false
var ghost := false       # 5 かい おちた あと：すけて ぶつからない
var spent := 0.0
var soft := false        # やわらかい あわ（ぶつかっても なみから おちない。peristalsis の _soft_bump。1 だんめの まんなか）
var fade := 1.0          # 1 ＝ ふつう、0 ＝ 見えない（船が とおりすぎた あわ。peristalsis が きめる）
## ぶつかって われた あわ（peristalsis の pop_bubble）：POP_SEC 秒で 消えて、もう ぶつからない。前は よこへ 2.6 m ずらして いた
## （となりの レーン ＝ つぶの ひもの 上に 入って、ひもを たどる 船の 前を ふさいだ）
var popped := false
const POP_SEC := 0.3
## ならんだ あわ（列。コースの "row"）の あいた レーンの よこ（m）。列で ない あわは NAN。列の あわは ゆれない
var row_gap := NAN
var _wobble := 0.0
var _body: Node3D
var draw_k := DRAW_K
var _mat: StandardMaterial3D
var _rim: ShaderMaterial
var _shine: StandardMaterial3D
var _shadow_mat: StandardMaterial3D
var _cs: CollisionShape3D


func _ready() -> void:
	collision_layer = 16      # trigger（プレイヤーの Hitbox が 見る）
	collision_mask = 0
	monitoring = false
	_cs = CollisionShape3D.new()
	# 当たりは たての 円柱（球だと、まるい くだの かべぎわを とおる 船は 1.4 m ほど 高く、よこに ならんでも 上を ぬけた）
	var s := CylinderShape3D.new()
	s.radius = radius * 0.9
	s.height = radius * 2.0 + 3.0
	_cs.shape = s
	add_child(_cs)
	_body = Node3D.new()
	add_child(_body)
	_mat = StandardMaterial3D.new()
	# 光らない・光を うけない（どこでも 同じ くすんだ 色。emission・rim の 光は つかわない）
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.albedo_color = Color(BODY, BODY_A)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	_mat.disable_fog = true
	# カメラの すぐ そばでは あみめで ぬける（画面の はしを 大きな うすい 丸が ふさがない。この 描画方式でも きく）
	_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	_mat.distance_fade_min_distance = NEAR_GONE
	_mat.distance_fade_max_distance = NEAR_FULL
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius * DRAW_K
	sm.height = radius * 2.0 * DRAW_K
	sm.radial_segments = 32
	sm.rings = 16
	mi.mesh = sm
	mi.material_override = _mat
	_body.add_child(mi)
	# ふちの こい わ（からだの すぐ 外の 殻）
	_rim = ShaderMaterial.new()
	_rim.shader = RimShader
	_rim.set_shader_parameter("tint", Color(RIM, RIM_A))
	_rim.set_shader_parameter("near_gone", NEAR_GONE)
	_rim.set_shader_parameter("near_full", NEAR_FULL)
	var ri := MeshInstance3D.new()
	ri.name = "Rim"
	var rm := SphereMesh.new()
	rm.radius = radius * DRAW_K * 1.03
	rm.height = radius * 2.0 * DRAW_K * 1.03
	rm.radial_segments = 32
	rm.rings = 16
	ri.mesh = rm
	ri.material_override = _rim
	ri.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(ri)
	# 光の てん（あわに 見える）
	_shine = StandardMaterial3D.new()
	_shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shine.albedo_color = Color(1, 1, 1, 0.85)
	_shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shine.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	_shine.distance_fade_min_distance = NEAR_GONE
	_shine.distance_fade_max_distance = NEAR_FULL
	var hi := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = radius * 0.16
	hm.height = radius * 0.32
	hi.mesh = hm
	hi.material_override = _shine
	hi.position = Vector3(-0.38, 0.45, 0.35) * radius * DRAW_K
	_body.add_child(hi)
	# 足もとの かげ（あわは ゆかから radius ＋ 0.3 m うく。peristalsis._place_obstacle）
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.albedo_color = Color(0.30, 0.04, 0.12, SHADOW_A)
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.disable_fog = true
	var sh := MeshInstance3D.new()
	sh.name = "Shadow"
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.02
	cm.radial_segments = 24
	sh.mesh = cm
	sh.material_override = _shadow_mat
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sh.position = Vector3(0.0, -(radius + 0.3) + 0.08, 0.0)
	add_child(sh)
	add_to_group("air_bubble")


func on_player_touch(player: Node) -> void:
	if peri != null and is_instance_valid(peri):
		peri.on_obstacle_touched(self, player)


func wobble() -> void:
	_wobble = 1.0


func _process(delta: float) -> void:
	spent = maxf(spent - delta, 0.0)
	_wobble = maxf(_wobble - delta * 1.5, 0.0)
	var w := sin(Time.get_ticks_msec() * 0.001 * (3.0 + 14.0 * _wobble)) * (0.03 + 0.2 * _wobble)
	_body.scale = Vector3(1.0 + w, 1.0 - w, 1.0 + w)
	_mat.albedo_color.a = (0.16 if ghost else BODY_A) * fade
	_rim.set_shader_parameter("fade", (0.3 if ghost else 1.0) * fade)
	_shine.albedo_color.a = (0.3 if ghost else 0.7) * fade
	_shadow_mat.albedo_color.a = (0.1 if ghost else SHADOW_A) * fade
	visible = fade > 0.01
