class_name RideBeads
extends Node3D
## しょくどうの「ねんえきの つぶ」（なみに のって あつめる もの）。peristalsis.gd が コースの データ（だんの "course"）から 作る。
## しょくどうの かべは ねんえき（粘液）を 出して、たべものを すべらせる（本当）。つぶが ひもの ように ならぶのは 遊びの たとえ。
##
## ・見た目：こい ミントグリーンの 光らない 玉（assets/shaders/bead.gdshader。光・きりを うけない）、左上に 白い てん、足もとの
##   ゆかに 小さい かげ。ゆかから HOVER m（船が うく 高さ）に うき、ゆっくり 上下する。大きい つぶ（半径 BIG_R）は ゆっくり
##   まわる 同じ 緑の わの 中（あわには 無い 形）。絵は 仮（コードで 描く）。
## ・つぶは MultiMeshInstance3D 1 つ（大きい つぶ・かげ・わは べつに 1 つずつ）。つぶ 1 つに ノード 1 つは 作らない。
## ・とる：船の 道の m（＋ TAKE_AHEAD）が つぶの m を こえた コマに、よこの きょりが reach m いない なら とれる。こえた
##   しゅんかんの よこは 前の コマと いまの コマの あいだを なおして 出す（はやくても とびこえない）。もどった 船（とびらの ふち）は
##   とおりすぎた つぶを もう 1 回 数えない。
## ・とった つぶは 船へ とんで（FLY_SEC）ぽんと はじける（POP_SEC）：船の 子ノードで、あわせて 0.4 秒より みじかい。
##   その 場に のこす ものは 無い（のこすと すすむ 船の カメラの すぐ 前を とおって 大きな 丸に なる。CLAUDE.md）。
##   GPUParticles3D は つかわない。ちらばる 向きは 自分の 乱数（ゲームの 乱数を つかうと ほかの テストの 走りが かわる）。
## ・とりのがした つぶは、とれなく なった コマから MISS_HOLD ＋ MISS_SHRINK 秒で ちぢんで 消える（わ・かげも いっしょ。船の うしろ
##   FADE_BACK m までに 消えて いる）。あみめで うすく しない：ぶつかって 船が とまると、船の すぐ うしろの はんぶん ぬけた 大きな
##   玉が のこり（こわれた 絵に 見えた）、はじかれて もどった 船の 前で また こく なった（もう とれないのに）。時間で ちぢめるので、
##   船が とまっても もどっても 消えた まま。カメラの すぐ そば（NEAR_GONE〜NEAR_FULL m）は いまも あみめで ぬく（あんぜんの ため）。
## ・ひも 1 本を ぜんぶ とると 船の 上へ 緑の 光の すじが おうぎに ひらく（burst。BURST_SEC。船を かこむ わには しない：
##   緑の わは バリアの しるし）。すじは すけさせない（赤い かべの 上で うすい 緑は オリーブ色に にごる）：ちぢんで 消える。
##   とった つぶの ぽん（_pop）の 点も 同じ 上の おうぎへ ちる（まるく ちらすと 船の まわりの 緑の 点の わに 見えた）。ぶつかって こぼれた つぶは 船から よこへ とびだして 消える（spill。SPILL_SEC）。
##   どちらも 船の 子ノード・0.4 秒より みじかい・自分の 乱数。
##   こぼれた 玉は「なくした もの」に 見せる：つぶの 半分の 大きさから すぐ ちぢむ・つやの ない うすい 灰みどり（SPILL_COLOR）・
##   すけて 消える・よこと 少し 上・うしろへ（レーンから はなれる）。前は コースの つぶと 同じ 玉（同じ 緑・白い てん・0.75 倍）で、
##   船の よこに「あたらしく とれる つぶ」が 出た ように 見えた。

signal taken(item: Dictionary)
signal string_done(index: int)        # ひも 1 本を ぜんぶ とった（index ＝ ひもの 番号）

const R := 0.6               # つぶの 半径（m）
const BIG_R := 1.0           # 大きい つぶの 半径
const HOVER := 1.1           # つぶの まんなかの 高さ（ゆかから m。船の うく 高さ）
const REACH := 1.8           # とれる よこの きょり（船の まんなか 〜 つぶの まんなか。ひろうものの TAKE_REACH と 同じ）
const TAKE_AHEAD := 1.2      # 船の まんなかの この m 前で とる（さいごの ひとまたぎを つぶが とんで くる）
const FADE_BACK := 3.0       # とりのがした つぶは 船の うしろ この m までに すっかり 消えて いる（どの だんの はやさでも）
const MISS_HOLD := 0.03      # とりのがした つぶは この 秒 そのまま（船の 列を こえる まで）、
const MISS_SHRINK := 0.15    # つづく この 秒で 0 まで ちぢむ（あみめで うすく しない）
const BOB := 0.12            # 上下の ゆれ（m）
const BOB_SEC := 1.7
const FLY_SEC := 0.12        # 船へ とぶ 秒
const POP_SEC := 0.26        # はじける 秒（FLY_SEC と あわせて 0.4 秒より みじかい）
const SPARKS := 5
const POP_ARC := 150.0       # はじけた つぶが ちる おうぎ（度。まうえが まん中）。まるく ちらすと、船の まわりの 緑の 点の わに 見えた
const BURST_SEC := 0.32      # ひもを ぜんぶ とった 光の すじが とぶ 秒
const BURST_R := 2.3         # すじが とどく ところ（船の まんなかから m。大きい つぶは 1.25 倍）
const BURST_FROM := 0.9      # すじが 出る ところ（船の まんなかから m）
const BURST_RAYS := 7        # すじの かず（大きい つぶは BURST_RAYS_BIG）
const BURST_RAYS_BIG := 9
const BURST_ARC := 200.0     # すじが ひらく おうぎ（度。まうえが まん中。とじた わに しない：下 160 度は あける）
const BURST_LEN := 1.0       # すじの 長さ（m。とびながら ちぢんで 消える）
const BURST_END := 0.08      # すじの おわりの 大きさ（はじめの 何倍か：ほとんど 0。すけさせずに ちぢめて 消す）
const BURST_THICK := 0.13    # すじの 太さの 半分（m）
const BURST_Y := 0.45        # おうぎの かなめの 高さ（船の まんなかから m）
const SPILL_SEC := 0.38      # こぼれた つぶが よこへ とんで 消える 秒
const SPILL_FLY := 3.4       # こぼれた つぶが とぶ よこの きょり（m）
const SPILL_SIZE := 0.5      # こぼれた 玉の はじめの 大きさ（つぶの 何倍か。すぐ ちぢむ）
const SPILL_COLOR := Color(0.70, 0.80, 0.73)   # こぼれた 玉：つやの ない うすい 灰みどり（つぶの こい 緑・白い てんは つかわない）
const SPILL_ALPHA := 0.7     # こぼれた 玉の はじめの こさ（0 まで すけて 消える）
const SHADOW_R := 0.5
const RING_SPIN := 1.6       # 大きい つぶの わが まわる はやさ（rad/s）
const NEAR_GONE := 2.0       # カメラから この m より 近い ところは 見えない（あわと 同じ）
const NEAR_FULL := 4.5
# 色：こい ミントグリーン（せまい ところの 光の 帯 #3FD870 の なかま）。うすい 緑（前の まんなか #8CFFB0）は ピンクの 上で 白っぽく、
# あざやかさ（HSV の S）が 0.49 で かべの 赤（0.72）に まけた。見た目の くらべ（part1/look.jpg）で きめた
const CORE := Color("#30EC78")
const EDGE := Color("#0AC050")
const LINE := Color("#066E38")
const SHADOW := Color(0.33, 0.04, 0.12, 0.5)

var peri: Node = null
var items: Array[Dictionary] = []     # {m, side, big, string, k, n, pos, floor, normal, state（0 まえ・1 とった・2 のがした）, idx}
var strings: Array[Dictionary] = []   # {n, got, missed, done}
var count := 0                        # ふつうの つぶの かず
var big_count := 0
var got := 0                          # とった ふつうの つぶ
var big_got := 0
var strings_whole := 0                # ぜんぶ とれた ひもの かず
var reach := REACH
var last_take_t := -1.0               # さいごに とった 時（peristalsis の 時計。テスト・記録用）
var fx_made := 0                      # とぶ つぶを 作った かず（テスト）
var bursts_made := 0                  # ひもの ほうびの 光（Burst）を 作った かず（テスト）
var spills_made := 0                  # こぼれた つぶを 作った かず（テスト）
var _next := 0
var _prev_m := -INF
var _prev_side := 0.0
var _t := 0.0
var _mm: MultiMesh
var _mm_big: MultiMesh
var _mm_shadow: MultiMesh
var _mm_ring: MultiMesh
var _mi: MultiMeshInstance3D
var _mi_big: MultiMeshInstance3D
var _mi_ring: MultiMeshInstance3D
var _mat: ShaderMaterial
var _fx_root: Node3D = null
var _fx_mesh: SphereMesh
var _spark_mesh: SphereMesh
var _spark_mat: StandardMaterial3D
var _puff_mat: StandardMaterial3D
var _rng := RandomNumberGenerator.new()
var _fading: Array[int] = []
var _drawn: Array[Vector3] = []       # 描いて いる つぶの まんなか（MultiMesh に 書いた 位置の 写し）
var _drawn_a: Array[float] = []       # 描いて いる つぶの こさ
var _drawn_s: Array[float] = []       # 描いて いる つぶの 大きさ（1 ＝ そのまま、0 ＝ 描かない）
var _spill_mat: StandardMaterial3D
var _ray_mesh: SphereMesh = null       # ひもの ほうびの 光の すじ（のばした 玉。burst()）


## beads：Peristalsis.course_beads() の ならび（道の m の じゅん）
func setup(beads: Array) -> void:
	for b in beads:
		var it: Dictionary = (b as Dictionary).duplicate()
		it["state"] = 0
		items.append(it)


func _ready() -> void:
	_rng.seed = 20261211
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://assets/shaders/bead.gdshader")
	_mat.set_shader_parameter("core", CORE)
	_mat.set_shader_parameter("edge", EDGE)
	_mat.set_shader_parameter("line", LINE)
	_mat.set_shader_parameter("near_gone", NEAR_GONE)
	_mat.set_shader_parameter("near_full", NEAR_FULL)
	var n_small := 0
	var n_big := 0
	var smax := -1
	for it in items:
		if it["big"]:
			it["idx"] = n_big
			n_big += 1
		else:
			it["idx"] = n_small
			n_small += 1
			smax = maxi(smax, int(it["string"]))
	count = n_small
	big_count = n_big
	for i in smax + 1:
		strings.append({"n": 0, "got": 0, "missed": 0, "done": false})
	for it in items:
		if not it["big"]:
			strings[int(it["string"])]["n"] += 1
	_place_all()
	_drawn.resize(items.size())
	_drawn_a.resize(items.size())
	_drawn_s.resize(items.size())
	_mm = _make_mm(_sphere(R, 20, 10), n_small)
	_mi = _add_mm(_mm, _mat, "Beads")
	_mm_big = _make_mm(_sphere(BIG_R, 28, 14), n_big)
	_mi_big = _add_mm(_mm_big, _mat, "BigBeads")
	# 大きい つぶの わ（ゆっくり まわる。あわには 無い 形）
	var tm := TorusMesh.new()
	tm.inner_radius = BIG_R * 1.32
	tm.outer_radius = BIG_R * 1.58
	tm.rings = 32
	tm.ring_segments = 8
	_mm_ring = _make_mm(tm, n_big)
	_mi_ring = _add_mm(_mm_ring, _mat, "BigRings")
	# 足もとの かげ（ゆかに ねかせた まるい 板）
	var cm := CylinderMesh.new()
	cm.top_radius = SHADOW_R
	cm.bottom_radius = SHADOW_R
	cm.height = 0.02
	cm.radial_segments = 16
	cm.rings = 1
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = SHADOW
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.vertex_color_use_as_albedo = true
	sm.disable_fog = true
	_mm_shadow = _make_mm(cm, items.size())
	_add_mm(_mm_shadow, sm, "BeadShadows")
	for i in items.size():
		var it: Dictionary = items[i]
		var k := (BIG_R / R) * 1.3 if it["big"] else 1.0
		var nrm: Vector3 = it["normal"]
		_mm_shadow.set_instance_transform(i, Transform3D(Basis(Quaternion(Vector3.UP, nrm)).scaled(Vector3(k, 1.0, k)), (it["floor"] as Vector3) + nrm * 0.07))
		_mm_shadow.set_instance_color(i, Color(1, 1, 1, 1))
	_fx_mesh = _sphere(R, 16, 8)
	_spark_mesh = _sphere(0.13, 8, 4)
	_spark_mat = StandardMaterial3D.new()
	_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spark_mat.albedo_color = CORE.lerp(Color.WHITE, 0.35)
	_spark_mat.disable_fog = true
	_puff_mat = StandardMaterial3D.new()
	_puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_puff_mat.albedo_color = EDGE.lerp(CORE, 0.5)
	_puff_mat.disable_fog = true
	_spill_mat = StandardMaterial3D.new()
	_spill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spill_mat.albedo_color = Color(SPILL_COLOR, SPILL_ALPHA)
	_spill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_spill_mat.disable_fog = true
	_write_transforms()


func _sphere(r: float, seg: int, rings: int) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = rings
	return s


func _make_mm(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	for i in n:
		mm.set_instance_color(i, Color(1, 1, 1, 1))
	return mm


func _add_mm(mm: MultiMesh, mat: Material, node_name: String) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.name = node_name
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# つぶは 道ぜんたいに ちらばる：箱で 見えるかを きめさせない（はしの つぶが 消えない ように 大きく とる）
	mi.custom_aabb = AABB(Vector3(-600, -600, -600), Vector3(1200, 1200, 1200))
	add_child(mi)
	return mi


## つぶの 位置：道の m と よこ（m。右が ＋）から。ゆかを 下向きの 線で さがして HOVER m 上
func _place_all() -> void:
	for it in items:
		var sp := _spot(float(it["m"]), float(it["side"]))
		it["floor"] = sp["floor"]
		it["normal"] = sp["normal"]
		it["pos"] = (sp["pos"] as Vector3) + Vector3.UP * (BIG_R - R if it["big"] else 0.0)
		it["fwd"] = sp["fwd"]


func _spot(m: float, side: float) -> Dictionary:
	var path: LevelPath = peri.level.path
	var s: Dictionary = path.sample(clampf(m, 0.0, path.total))
	var d: Vector3 = s["direction"]
	var right := Vector3(d.x, 0.0, d.z).normalized().cross(Vector3.UP)
	var p: Vector3 = (s["position"] as Vector3) + right * side
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 4.0, p + Vector3.DOWN * 14.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var fl: Vector3 = hit["position"] if not hit.is_empty() else p + Vector3.DOWN * 2.5
	var nrm: Vector3 = hit["normal"] if not hit.is_empty() else Vector3.UP
	if nrm.y < 0.35:
		nrm = Vector3.UP
	return {"pos": Vector3(p.x, fl.y + HOVER, p.z), "floor": fl, "normal": nrm, "fwd": d}


## 道の m・よこ side m に つぶを おいた ときの まんなか（世界。テストが 画面の 位置を はかる）
func spot(m: float, side: float) -> Vector3:
	return _spot(m, side)["pos"]


## いま 描いて いる つぶの まんなか（世界）。とった・消えた つぶは INF。テストが 描いた ものを 読む：MultiMesh に 書いた
## 位置と こさの 写し（_drawn・_drawn_a。ヘッドレスの 描画は MultiMesh の 中身を おぼえて いないので、書く ところで 写す）
func drawn_center(i: int) -> Vector3:
	if i < 0 or i >= _drawn.size() or _drawn_a[i] < 0.05:
		return Vector3.INF
	return _drawn[i]


## つぶ i の 描いて いる こさ（1 ＝ ふつう、0 ＝ 見えない）
func drawn_alpha(i: int) -> float:
	return _drawn_a[i] if i >= 0 and i < _drawn_a.size() else 0.0


## つぶ i の 描いて いる 大きさ（1 ＝ そのまま、0 ＝ 描かない。とりのがした つぶは ちぢむ）
func drawn_scale(i: int) -> float:
	return _drawn_s[i] if i >= 0 and i < _drawn_s.size() else 0.0


## つぶ i を 描く：位置（とった つぶは 大きさ 0）・こさ・大きさ（sc）。MultiMesh に 書く のは ここだけ
func _draw_item(i: int, pos: Vector3, shown: bool, alpha: float, sc := 1.0) -> void:
	var it: Dictionary = items[i]
	var mm := _mm_big if it["big"] else _mm
	var idx := int(it["idx"])
	var b := Basis().scaled(Vector3.ONE * sc) if shown else Basis().scaled(Vector3.ZERO)
	mm.set_instance_transform(idx, Transform3D(b, pos))
	mm.set_instance_color(idx, Color(1, 1, 1, alpha))
	if it["big"]:
		var rb := b
		if shown:
			# わは 道の むきを じくに して 立ち、たての じくで ゆっくり まわる
			var f: Vector3 = it["fwd"]
			rb = (Basis(Vector3.UP, _t * RING_SPIN) * (Basis.looking_at(Vector3(f.x, 0.0, f.z).normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5))).scaled(Vector3.ONE * sc)
		_mm_ring.set_instance_transform(idx, Transform3D(rb, pos))
		_mm_ring.set_instance_color(idx, Color(1, 1, 1, alpha))
	_mm_shadow.set_instance_color(i, Color(1, 1, 1, alpha * sc if shown else 0.0))
	_drawn[i] = pos
	_drawn_a[i] = alpha if shown else 0.0
	_drawn_s[i] = sc if shown else 0.0


func _write_transforms() -> void:
	for i in items.size():
		var it: Dictionary = items[i]
		if it["state"] == 1:
			_draw_item(i, it["pos"], false, 0.0)
			continue
		var bob := sin(TAU * _t / BOB_SEC + float(it["m"]) * 0.21) * BOB
		var sc := float(it.get("sc", 1.0))
		_draw_item(i, (it["pos"] as Vector3) + Vector3.UP * bob, sc > 0.0, 1.0, sc)


## 船が すすんだ：とる・のがす を きめる（peristalsis の _physics_process から。pp ＝ 船の 道の m、side ＝ 船の よこ）
func step(pp: float, side: float, delta: float, player: Node3D) -> void:
	_t += delta
	var b := pp + TAKE_AHEAD
	if _prev_m == -INF:
		_prev_m = b
		_prev_side = side
	while _next < items.size() and float(items[_next]["m"]) <= b:
		var it: Dictionary = items[_next]
		var f := clampf((float(it["m"]) - _prev_m) / maxf(b - _prev_m, 0.001), 0.0, 1.0)
		var s := lerpf(_prev_side, side, f)
		if absf(s - float(it["side"])) <= reach:
			_take(it, _next, player)
		else:
			_miss(it, _next)
		_next += 1
	if b > _prev_m:
		_prev_m = b
	_prev_side = side
	# とりのがした つぶ：とれなく なって から MISS_HOLD 秒 そのまま、つづく MISS_SHRINK 秒で ちぢんで 消える（時間で。船が とまっても
	# もどっても 消えた まま）
	for k in range(_fading.size() - 1, -1, -1):
		var it: Dictionary = items[_fading[k]]
		it["sc"] = 1.0 - clampf((_t - float(it["miss_t"]) - MISS_HOLD) / MISS_SHRINK, 0.0, 1.0)
		if float(it["sc"]) <= 0.0:
			_fading.remove_at(k)
	_write_transforms()


func _take(it: Dictionary, i: int, player: Node3D) -> void:
	it["state"] = 1
	var whole := -1
	if it["big"]:
		big_got += 1
	else:
		got += 1
		var st: Dictionary = strings[int(it["string"])]
		st["got"] += 1
		if int(st["got"]) == int(st["n"]):
			st["done"] = true
			strings_whole += 1
			whole = int(it["string"])
	_fly(it, player)
	taken.emit(it)
	if whole >= 0:
		string_done.emit(whole)


func _miss(it: Dictionary, i: int) -> void:
	it["state"] = 2
	it["miss_t"] = _t
	if not it["big"]:
		strings[int(it["string"])]["missed"] += 1
	_fading.append(i)


## とった つぶが 船へ とんで はじける（船の 子ノード。その 場には なにも のこさない）
func _fly(it: Dictionary, player: Node3D) -> void:
	if player == null or not is_instance_valid(player):
		return
	if _fx_root == null or not is_instance_valid(_fx_root):
		_fx_root = Node3D.new()
		_fx_root.name = "BeadFx"
		player.add_child(_fx_root)
	fx_made += 1
	var big: bool = it["big"]
	var holder := Node3D.new()
	_fx_root.add_child(holder)
	var ball := MeshInstance3D.new()
	ball.mesh = _fx_mesh
	ball.material_override = _mat
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ball)
	var from: Vector3 = player.to_local(it["pos"])
	var k := BIG_R / R if big else 1.0
	ball.position = from
	ball.scale = Vector3.ONE * k
	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ball, "position", Vector3(0, 0.25, 0), FLY_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(ball, "scale", Vector3.ONE * 0.45 * k, FLY_SEC)
	# ぽんの 点が ひらく むき：道の みぎ（船の ノードは まわらないので、そのままだと「よこ」が 世界の X に なる）
	var f: Vector3 = it.get("fwd", Vector3.FORWARD)
	var right := Vector3(f.x, 0.0, f.z).normalized().cross(Vector3.UP) if Vector2(f.x, f.z).length() > 0.01 else Vector3.RIGHT
	tw.chain().tween_callback(func(): _pop(holder, ball, big, right))
	tw.chain().tween_interval(POP_SEC)
	tw.chain().tween_callback(holder.queue_free)


## ぽん：小さい つぶが よこと 上へ ちる（船の 中の ざひょう。うしろの カメラからは 船の 上に おうぎに ひらいて 見える）。
## 船を かこむ わは 出さない（船の まわりの 緑の わは「バリア」の しるしに つかう）。まるく（360 度）ちらさない：前は 大きい
## つぶの 8 この 点が 船の まわりに 0.2 秒 緑の 点の わを 作り、バリアの わの 上に かさなった。いまは まうえを まん中に
## POP_ARC 度の おうぎで、とぶ きょりも ばらばら（下と まよこは あける）
func _pop(holder: Node3D, ball: MeshInstance3D, big: bool, right := Vector3.RIGHT) -> void:
	if not is_instance_valid(holder):
		return
	var k := 1.5 if big else 1.0
	var tw := holder.create_tween()
	tw.set_parallel(true)
	# とんで きた つぶは ぱっと ふくらんで 消える
	ball.material_override = _spark_mat
	ball.scale = Vector3.ONE * 0.5 * k
	tw.tween_property(ball, "scale", Vector3.ONE * 0.05, POP_SEC * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var n := SPARKS + (3 if big else 0)
	for i in n:
		var sp := MeshInstance3D.new()
		sp.name = "Dot%d" % i
		sp.mesh = _spark_mesh
		sp.material_override = _spark_mat if i % 2 == 0 else _puff_mat
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.position = Vector3(0, 0.25, 0)
		sp.scale = Vector3.ONE * 1.3 * k
		holder.add_child(sp)
		var a := deg_to_rad(90.0 + POP_ARC * ((float(i) + 0.5) / float(n) - 0.5)) + _rng.randf_range(-0.12, 0.12)
		var r := _rng.randf_range(0.9, 1.7) * k
		var to := right * (cos(a) * r) + Vector3.UP * (0.45 + sin(a) * r * 0.8)
		tw.tween_property(sp, "position", to, POP_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(sp, "scale", Vector3.ONE * 0.15, POP_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## 船の 子の 入れもの（道の わくに 合わせる：X ＝ 道の みぎ、Y ＝ 上、−Z ＝ 道の まえ。船の ノードは まわらないので、
## そのままだと「よこ」が 世界の X に なる）
func _fx_holder(player: Node3D, right: Vector3) -> Node3D:
	if player == null or not is_instance_valid(player):
		return null
	if _fx_root == null or not is_instance_valid(_fx_root):
		_fx_root = Node3D.new()
		_fx_root.name = "BeadFx"
		player.add_child(_fx_root)
	var holder := Node3D.new()
	_fx_root.add_child(holder)
	var r := Vector3(right.x, 0.0, right.z)
	if r.length() > 0.01:
		r = r.normalized()
		holder.global_basis = Basis(r, Vector3.UP, r.cross(Vector3.UP))
	return holder


## ひも 1 本を ぜんぶ とった：船の 上へ、緑の 光の すじが おうぎに ひらいて 消える（船の 子。BURST_SEC 秒）。
## 船を かこむ わには しない：船の まわりの 緑の わは「バリア」の しるし（ship_barrier.gd）。前は 緑の わが 船の まわりに
## 0.3 秒 ひろがり、「バリアを とった」と 読めた。すじは まうえを まん中に BURST_ARC 度の おうぎ（下と カメラの ほうへは
## とばさない）で、船から BURST_FROM m の ところから BURST_R m まで とびながら ちぢんで 消える。とじた 形に ならない：
## すじの あいだは あいて いる。big ＝ 大きい つぶ（すじが 多くて 長い）。
## すじは すけさせない（すきとおらない 材質の まま）：こさを 0 へ うすく して いた 版は、2 コマめから 赤い かべの 上で
## オリーブ色の 点線に 見えた（ブラウザ版。うすく まぜた 緑は ピンクの 上で にごる：CLAUDE.md）。太さと 長さを BURST_END 倍
## まで ちぢめる（おわりの 3 分の 1 で 細く なって 消える）
func burst(player: Node3D, right: Vector3, big := false) -> void:
	var holder := _fx_holder(player, right)
	if holder == null:
		return
	holder.name = "Burst"
	bursts_made += 1
	if _ray_mesh == null:
		_ray_mesh = _sphere(1.0, 10, 6)
	var n := BURST_RAYS_BIG if big else BURST_RAYS
	var k := 1.25 if big else 1.0
	var mats: Array[StandardMaterial3D] = []
	for c in [CORE.lerp(Color.WHITE, 0.3), CORE]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		m.disable_fog = true
		mats.append(m)
	var tw := holder.create_tween()
	tw.set_parallel(true)
	var o := Vector3(0, BURST_Y, 0)
	for i in n:
		# 入れものの X ＝ 道の みぎ、Y ＝ 上（うしろの カメラから 見て おうぎに ひらく）。すじの 長い むきは とぶ むき
		var a := deg_to_rad(90.0 + BURST_ARC * (float(i) / float(n - 1) - 0.5))
		var dir := Vector3(cos(a), sin(a), 0.0)
		var ray := MeshInstance3D.new()
		ray.name = "Ray%d" % i
		ray.mesh = _ray_mesh
		ray.material_override = mats[i % 2]
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ray.position = o + dir * BURST_FROM
		ray.rotation = Vector3(0.0, 0.0, a - PI * 0.5)
		ray.scale = Vector3(BURST_THICK, BURST_LEN * 0.5 * k, BURST_THICK)
		holder.add_child(ray)
		tw.tween_property(ray, "position", o + dir * BURST_R * k, BURST_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(ray, "scale", ray.scale * BURST_END, BURST_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(holder.queue_free)


## ぶつかって つぶが こぼれた：n この 玉が 船から よこ（dir ＝ −1 ひだり・＋1 みぎ。0 は りょうがわ）と 少し 上・うしろへ とびだして
## 消える（船の 子。SPILL_SEC 秒。うしろへは 0.7 m まで：うしろは カメラ）。玉は「なくした もの」の 見た目（ファイルの 先頭）：
## つぶの SPILL_SIZE 倍から すぐ ちぢむ・SPILL_COLOR の つやの ない 玉・すけて 消える
func spill(player: Node3D, right: Vector3, n: int, dir: float) -> void:
	var holder := _fx_holder(player, right)
	if holder == null or n <= 0:
		return
	holder.name = "Spill"
	spills_made += n
	var tw := holder.create_tween()
	tw.set_parallel(true)
	var mat := _spill_mat.duplicate() as StandardMaterial3D   # この こぼれの 玉だけの 写し（こさを かえる）
	for i in n:
		var b := MeshInstance3D.new()
		b.mesh = _fx_mesh
		b.material_override = mat
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.position = Vector3(0, 0.3, 0)
		b.scale = Vector3.ONE * SPILL_SIZE
		holder.add_child(b)
		var sgn := dir if dir != 0.0 else (1.0 if i % 2 == 0 else -1.0)
		var to := Vector3(sgn * (SPILL_FLY * _rng.randf_range(0.7, 1.0)), 0.9 + 0.5 * float(i) + _rng.randf_range(-0.2, 0.2), _rng.randf_range(0.2, 0.7))
		tw.tween_property(b, "position", to, SPILL_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector3.ONE * 0.1, SPILL_SEC)   # はじめの コマから まっすぐ ちぢむ
	tw.tween_property(mat, "albedo_color:a", 0.0, SPILL_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(holder.queue_free)


func _exit_tree() -> void:
	if _fx_root != null and is_instance_valid(_fx_root):
		_fx_root.queue_free()
