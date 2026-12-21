class_name ShipBarrier
extends Node3D
## 船の まわりの ねんえきの バリアの わ（船の 子 "BarrierRings"。バリア 1 まいに 細い わ 1 本）。
## しょくどうで とった とき（peristalsis.gd の _barrier_won）と、つぎの 場面へ もって きた とき（player.gd の barriers。
## い（胃）の いえきの いけで 1 まいずつ つかう）の 両方が これを つかう：同じ わが しょくどうから い（胃）へ ついて くる。
##
## 見えかたの きまり：
## ・玉で つつまない（うしろの カメラから 船が 見えなく なる）。細い わ（TorusMesh）だけ。
## ・わは いつも「わ」に 見える：カメラが ひくい とき（しょくどうに ついた とき・ひろい 場所）は、わの 面を カメラの ほうへ
##   たおす（OPEN_DEG：カメラから 見た わの ひらき。前は ±28° に かたむけて まわして いて、ついた ときは まよこから 見た
##   2 本の 棒が 船と とびらを よこぎった）。2 本めは 同じ 面の 外がわ（まじわらない）。まわさない：ゆっくり いきを する。
## ・その 場に 何も のこさない：光・とびちる つぶ・あわは みんな 船の 子で、0.45 秒より 早く 消える。GPUParticles3D は つかわない。
##   乱数は 自分の もの（ゲームの 乱数を つかうと、乱数を 決めた 走りの てきの 動きが かわる）。

const RADII := [1.28, 1.58]     # わの 半径（m。1 本め・2 本め。船の 当たりは 0.7。内がわは 1.2 m より 外：船を かくさない）
const THICK := 0.06             # わの ふとさ（半分。m。0.085 は い（胃）の ひくい カメラで 太い 帯に 見えた）
const HEIGHT := 0.3             # 船の まんなかから わの 面まで（m）
const OPEN_DEG := 40.0          # カメラから 見た わの ひらき（度。sin 40° ＝ たてが よこの 0.64 倍の だえん）
const LEAN_MAX := 42.0          # カメラの ほうへ たおす いちばん 大きい 角
const LEAN_RATE := 8.0          # たおす 角を 合わせる はやさ（1/秒）
const BREATH := 0.03            # いきの ふくらみ（半径の わり）
const BREATH_SEC := 2.6
const FLASH_SEC := 0.35         # わが 出る ときの ぱっと ひろがる 光の 秒
const POP_SEC := 0.3            # つかった わが はじけて 消える 秒
const POP_GROW := 1.2           # はじける わの ひろがり（外の わで 半径 1.9 m まで。1.45 は い（胃）で はば 440 px の うすい わが 船と いけを おおい、
                                # 1.7 は はじかれて カメラに よった 船で 画面を よこぎる 大きな わに なった）
const SPARKS := 6               # はじけて とびちる つぶの かず（10 こは 船と 同じ 大きさの かたまりに 見えた）
const SPARK_FLY := 0.9          # とびちる きょり（m。わの 外へ。2.6 は カメラの 前を よこぎった）
const SPARK_R := 0.1            # とびちる つぶの 半径（m。＋ SPARK_R_MORE まで）。画面では コースの つぶより 小さく 見える こと
const SPARK_R_MORE := 0.04
const SPARK_ARC := 200.0        # とびちる 向きの はば（度）：カメラと はんたいの がわを まん中に。カメラの ほうへは とばさない
                                # （ひろい 場所の カメラは 船の 3.6 m うしろ：カメラへ とんだ 0.2 m の つぶが 画面で 90〜100 px ＝ 船の 大きさに なった）
const FIZZ_EVERY := 0.07        # いけの 中で あわを 出す 間かく（秒）
const FIZZ_SEC := 0.42          # あわ 1 つが のぼって 消える 秒
const FIZZ_PULSE := 0.07        # いけの 中で わが こきざみに ふるえる 分
const COLOR := Color("#30EC78")          # つぶと 同じ 緑（ride_beads.gd の CORE）
const COLOR_HOT := Color("#8CFFB4")      # いけの 中で はたらいて いる とき・はじける とき（明るい 緑。白っぽい #B8FFD2 は 琥珀色の いけの 上で 緑に 見えなかった）

var pops := 0                    # はじけた わの かず（テスト）
var fizz_made := 0               # 出した あわの かず（テスト）
var fizzing := false             # いま いけの 中で はたらいて いる
var _rings: Array[MeshInstance3D] = []
var _t := 0.0
var _normal := Vector3.UP
var _fizz_left := 0.0            # あわを 出しつづける のこりの 秒（いけに いる あいだ 毎コマ のばす）
var _fizz_cd := 0.0
var _rng := RandomNumberGenerator.new()
var _spark_mesh: SphereMesh = null


## 船（player）の わの 入れもの。無ければ 作る（make ＝ false なら null）
static func of(player: Node, make := true) -> ShipBarrier:
	if player == null or not is_instance_valid(player):
		return null
	var n := player.get_node_or_null("BarrierRings")
	if n is ShipBarrier and not n.is_queued_for_deletion():
		return n
	if not make:
		return null
	var sb := ShipBarrier.new()
	sb.name = "BarrierRings"
	sb.position = Vector3(0, HEIGHT, 0)
	player.add_child(sb)
	return sb


func _ready() -> void:
	_rng.seed = 73193
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_lean(0.0)   # 出た コマから カメラの ほうへ たおれて いる（平らな まま 出ると、はじめの 数コマ 棒に 見える）


## いま ある わの かず
func count() -> int:
	return _rings.size()


## わを 1 本 ふやす。flash：白っぽい 同じ わが ぱっと ひろがって 消える（FLASH_SEC 秒）
func add_ring(flash := true) -> void:
	var k := _rings.size()
	if k >= RADII.size():
		return
	var tm := TorusMesh.new()
	tm.inner_radius = float(RADII[k]) - THICK
	tm.outer_radius = float(RADII[k]) + THICK
	tm.rings = 56
	tm.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = COLOR
	mat.disable_fog = true
	var ring := MeshInstance3D.new()
	ring.name = "Ring%d" % (k + 1)
	ring.mesh = tm
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	_rings.append(ring)
	if not flash:
		return
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = COLOR.lerp(Color.WHITE, 0.6)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.disable_fog = true
	var fl := MeshInstance3D.new()
	fl.name = "Flash"
	fl.mesh = tm
	fl.material_override = fm
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fl)
	ring.set_meta("grow", 0.4)
	var tw := fl.create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(v: float): ring.set_meta("grow", v), 0.4, 1.0, FLASH_SEC).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(fl, "scale", Vector3.ONE * 1.6, FLASH_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(fm, "albedo_color:a", 0.0, FLASH_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(fl.queue_free)


## いちばん 外の わを 1 本 つかう：わが ひろがりながら 消え、緑の つぶが まわりへ とびちる（POP_SEC 秒。みんな 船の 子）。
## つかった わは その コマで "Ring…" で なくなる（名前 "Pop"。かぞえる しらべは のこりの わ だけを 見る）
func pop_ring() -> void:
	if _rings.is_empty():
		return
	var ring: MeshInstance3D = _rings.pop_back()
	var r := float(RADII[_rings.size()])
	pops += 1
	ring.name = "Pop"
	var m := (ring.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = COLOR_HOT
	ring.material_override = m
	ring.set_meta("grow", 1.0)
	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(v: float): ring.set_meta("grow", v), 1.0, POP_GROW, POP_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, POP_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(ring.queue_free)
	# とびちる つぶ：わの 上の 点から 外へ（わの 面の 中。上にも 少し）。カメラと はんたいの がわ SPARK_ARC 度の 中だけ
	var holder := _fx_holder("PopSparks")
	var st := holder.create_tween()
	st.set_parallel(true)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var mid := 0.0
	var arc := TAU
	if cam != null:
		var cd := cam.global_position - global_position
		if Vector2(cd.x, cd.z).length() > 0.2:
			mid = atan2(cd.z, cd.x) + PI
			arc = deg_to_rad(SPARK_ARC)
	for i in SPARKS:
		var a := mid + arc * ((float(i) + _rng.randf() * 0.6) / float(SPARKS) - 0.5)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var s := _spark(COLOR if i % 2 == 0 else COLOR_HOT, SPARK_R + _rng.randf() * SPARK_R_MORE)
		holder.add_child(s)
		s.position = dir * r
		var to := dir * (r + SPARK_FLY * (0.7 + _rng.randf() * 0.5)) + Vector3.UP * (0.3 + _rng.randf() * 0.9)
		st.tween_property(s, "position", to, POP_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		st.tween_property(s, "scale", Vector3.ONE * 0.2, POP_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	st.chain().tween_callback(holder.queue_free)


## いえきの いけの 中に いる あいだ 毎コマ よぶ：わが 明るく ふるえ、船の まわりの 水面から 緑の あわが のぼる
## （いけの 白い ゆげの 中で「バリアが はたらいて いる」が 見える。ハートが へる 前から）
func fizz(sec := 0.15) -> void:
	if _rings.is_empty():
		return
	_fizz_left = maxf(_fizz_left, sec)


func _process(delta: float) -> void:
	_t += delta
	_lean(delta)
	fizzing = _fizz_left > 0.0 and not _rings.is_empty()
	_fizz_left = maxf(_fizz_left - delta, 0.0)
	for i in _rings.size():
		var ring := _rings[i]
		var k := 1.0 + BREATH * sin(_t * TAU / BREATH_SEC + PI * i)
		if fizzing:
			k += FIZZ_PULSE * sin(_t * 38.0 + PI * i)
		ring.scale = Vector3.ONE * k * float(ring.get_meta("grow", 1.0))
		(ring.material_override as StandardMaterial3D).albedo_color = COLOR_HOT.lerp(COLOR, 0.5 + 0.5 * sin(_t * 30.0)) if fizzing else COLOR
	for c in get_children():
		if c.name == "Pop":
			(c as Node3D).scale = Vector3.ONE * float(c.get_meta("grow", 1.0))
	if fizzing:
		_fizz_cd -= delta
		while _fizz_cd <= 0.0:
			_fizz_cd += FIZZ_EVERY
			_bubble()


## わの 面を カメラの ほうへ たおす：カメラから 見た ひらきが OPEN_DEG より 小さく ならない（LEAN_MAX まで）。
## カメラが 上から 見て いる ときは 平らな まま
func _lean(delta: float) -> void:
	var want := Vector3.UP
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		var d := cam.global_position - global_position
		var flat := Vector3(d.x, 0.0, d.z)
		if flat.length() > 0.2:
			var a := lean_for(atan2(d.y, flat.length()))
			want = (Vector3.UP * cos(a) + flat.normalized() * sin(a)).normalized()
	_normal = want if delta <= 0.0 else _normal.slerp(want, 1.0 - exp(-delta * LEAN_RATE)).normalized()
	var x := _normal.cross(Vector3.BACK)
	if x.length() < 0.05:
		x = Vector3.RIGHT
	x = x.normalized()
	global_basis = Basis(x, _normal, x.cross(_normal).normalized())


## カメラの 高さの 角（rad。わの 面から 上へ）に 合わせて たおす 角（rad）
static func lean_for(elev: float) -> float:
	return clampf(deg_to_rad(OPEN_DEG) - elev, 0.0, deg_to_rad(LEAN_MAX))


## いま カメラから 見た わの ひらき（0 ＝ まよこから 見た 棒、1 ＝ まんまる。テスト）
func openness() -> float:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return 1.0
	var d := (cam.global_position - global_position).normalized()
	return absf(d.dot(global_basis.y.normalized()))


## わの 面の むき（テスト）
func normal() -> Vector3:
	return global_basis.y.normalized()


func _fx_holder(node_name: String) -> Node3D:
	var h := Node3D.new()
	h.name = node_name
	var p := get_parent()
	if p == null:
		add_child(h)
		return h
	p.add_child(h)
	h.position = position
	return h


func _spark(color: Color, r: float) -> MeshInstance3D:
	if _spark_mesh == null:
		_spark_mesh = SphereMesh.new()
		_spark_mesh.radius = 1.0
		_spark_mesh.height = 2.0
		_spark_mesh.radial_segments = 12
		_spark_mesh.rings = 6
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.disable_fog = true
	var s := MeshInstance3D.new()
	s.mesh = _spark_mesh
	s.material_override = m
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.scale = Vector3.ONE * r
	return s


## いけの 中の 緑の あわ 1 つ：わの あたりの 低い ところから のぼって 消える（FIZZ_SEC 秒。船の 子）
func _bubble() -> void:
	fizz_made += 1
	var holder := _fx_holder("Fizz")
	var a := _rng.randf() * TAU
	var r := float(RADII[0]) * (0.75 + _rng.randf() * 0.5)
	var s := _spark(COLOR if _rng.randf() < 0.6 else COLOR_HOT, 0.1 + _rng.randf() * 0.09)
	holder.add_child(s)
	s.position = Vector3(cos(a) * r, -0.9, sin(a) * r)
	var m := s.material_override as StandardMaterial3D
	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "position:y", 0.5 + _rng.randf() * 0.5, FIZZ_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "scale", s.scale * 1.5, FIZZ_SEC)
	tw.tween_property(m, "albedo_color:a", 0.0, FIZZ_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(holder.queue_free)
