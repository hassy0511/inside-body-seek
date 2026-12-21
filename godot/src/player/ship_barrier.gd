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
## せまい ところでの わ（見なおし 6 の のこり）：
## ・ゆかに もぐらない：わの まんなかから 外の わの ふちへ FLOOR_RAYS 本の 線を ひき（わの 面の 中）、ゆか（上を むいた 面）に
##   当たれば、まず わを 上げ（LIFT_MAX m まで）、たりなければ ちぢめる（FIT_MIN 倍まで）。前は い（胃）の ひだの 坂で、カメラがわへ
##   たおれた わの 手前の ふちが ゆかの 下に 入って 切れた。たおす 角は かえない（ひらき OPEN_DEG は そのまま）。かべ（よこを
##   むいた 面）は 見ない：わは 船の 当たり（0.7 m）より 大きいので、かべぎわでは かべに 入る（ちぢめても 入る）。
## ・カメラが よった とき：カメラから 船まで CAM_NEAR m より 近いと、きょりに あわせて ちぢめる（FIT_MIN 倍まで。太さも
##   いっしょに 細く なる）。それでも わの 手前の ふちが カメラから NEAR_FULL m より 近いと、わ ぜんたいを 同じ こさで うすく し、
##   NEAR_GONE m で 消す（あみめで なく すきとおらせる：細い わの あみめは 点線に 見える）。前は かべで はねかえった あと カメラが
##   2.0 m まで よると、半径 1.6 m の わの 手前の ふちが カメラの 1.2 m 前に 来て、太さ 87 px の 緑の 帯が 画面の はば いっぱいに
##   1 秒 よこぎった。半径 0.4 m まで ちぢめないと 細い わに ならない（船の 中）：ちぢめる だけでは たりない。
##   ひろい 場所の ふだんの カメラ（3.6 m より 遠い）と しょくどうでは 1 倍・こさ 1 の まま
## ・切れた わは 見せない（ひろい 場所だけ）：上げても ちぢめても なおせない 面（かべ・きつい 坂）が、わの まんなかから 外の わの
##   ふちまでの 線 FLOOR_RAYS 本の うち CUT_RAYS 本 いじょうに 当たる あいだ、わ ぜんたいを 同じ こさで うすく して 消す。
##   どの 線も 当たらなく なって CUT_BACK 秒で もどす（1 本だけ 当たる あいだは いまの まま：ついたり きえたり しない）。
##   前は い（胃）の かべを のぼる 船で、わの 半分が かべに 入った「弓」が 1 秒 いじょう 見えた（↑ だけの 子で 40 秒の 23 %）。
##   バリアの かずは ハートの よこの しるしが 言いつづける。なみの しょくどう（player._wave_ride()）では はたらかない：
##   まるい くだの よこの レーンで わが 消えたままに なる
##   早く 気づく（見なおしの C3：ブラウザ版で、消える 前の 1 コマに こい 切れた 弓が うつった）：
##   ・船が 進む ほうの 線は はやさ × CUT_AHEAD 秒 だけ 長く ひく（かべに 入る 前に 消しはじめる。とまった 船では のびない）
##   ・ゆか（坂）に 当たる 線は、上げきって ちぢめきった わ でも 当たる なら すぐ 数える（前は 上げきる まで 0.25 秒 切れた まま）
## ・いちど 見えなく なった わ（かべ・カメラの きょり・手前の ふち の どれで 消えても）は、かくす わけが ぜんぶ 無くなって
##   （どの 線も 当たらない・カメラが こさ 1 の きょり）BACK_WAIT 秒 たつまで もどさない。前は かべから はなれた 0.3 秒 あとに、
##   カメラが まだ 近くて うすい まま もどりはじめ、つぎの かべで 0.1〜0.2 秒で また 消えた（タッチ・↑ だけの 子で 見えた：
##   はば 4 わりの わが 2 コマ だけ 出る）。もどる ときは CUT_IN の はやさ。はかった（↑ だけ 30 秒・向き 8 つ ＋ タッチ 4 つ）：
##   0.6 秒より みじかい 出なおしが 12 本の うち 2 本 → 0 本、こい わが 5 % より 多く 切れて 見えた コマが 7〜22 → 1〜8、
##   わが 見えない 時間は 23 % → 27 %（1 回の かべで 0.3〜0.5 秒 長い。BACK_WAIT 0.6 だと 31 %）
const CUT_RAYS := 2             # この 本数 いじょうの 線が 面に 当たれば 切れて 見える（12 本の うち）
const CUT_OUT := 16.0           # 消す はやさ（1/秒。8 では こさ 0.5 まで 4 コマ：切れた 弓が こく 見えた）
const CUT_IN := 4.0             # もどす はやさ（1/秒）
const CUT_BACK := 0.3           # どの 線も 当たらなく なって から もどしはじめる までの 秒
const CUT_AHEAD := 0.12         # 船の はやさで この 秒 先に わが とどく ところまで 線を のばす
const BACK_WAIT := 0.4          # 見えなく なった わを もどす まで、かくす わけが 無い まま たつ 秒
const FLOOR_RAYS := 12          # ゆかを はかる 線の かず
const FLOOR_CLEAR := 0.12       # わの ふちと ゆかの あいだに のこす すきま（m。線を これだけ 長く ひく）
const FLOOR_BACK := 0.15        # もどす ときは、もどした あとの わに これだけ よぶんの すきまが ある ときだけ（ついたり きえたり しない）
const FLOOR_NORMAL := 0.2       # 当たった 面の 上むきの 成分が これより 大きければ ゆか（坂・ひだの 段）。小さければ かべ
const LIFT_MAX := 0.45          # 上げる いちばん 大きい 高さ（m。これより 上は 船の 頭の 上：わが 船から はなれて 見える）
const LIFT_UP := 3.0            # 上げる はやさ（m/秒）
const LIFT_DOWN := 1.0          # もどす はやさ（m/秒）
const RELAX_WAIT := 0.5         # ゆかが あいて から もどしはじめる までの 秒（かべぎわで 上がったり 下がったり しない）
const FIT_MIN := 0.75           # ちぢめる いちばん 小さい 倍（内の わ 0.96 m：船の 当たり 0.7 m の 外。これより 小さいと 船の 体を 切る）
const FIT_RATE := 2.5           # ちぢめる・もどす はやさ（1/秒）
const CAM_NEAR := 3.3           # カメラから 船まで この m より 近いと ちぢめる
const NEAR_FULL := 1.9          # わの 手前の ふちが カメラから この m より 遠ければ こさ 1
const NEAR_GONE := 1.45         # この m より 近ければ 見せない
const NEAR_RATE := 8.0          # こさを かえる はやさ（1/秒）
## カメラから 船まで（m）が CAM_FULL より 近いと うすく なり、CAM_GONE で 見せない。手前の ふちの きょり（NEAR_FULL）だけ では、
## かべに おされて 上から 見おろす カメラ（船から 2 m。ふちは まんなかより 近く ならない）で、わが 画面の はばの 6 わりに
## なって のこった（ブラウザ版で 見た：船が はば 4 わり、その まわりの わ）。いまは こく 見える わは はばの 46 % まで。
## ひろい 場所の ふだんの カメラは 3.6 m より 遠い
const CAM_FULL := 2.9
const CAM_GONE := 2.4
## しょくどうに ついた とき（peristalsis.gd の _arrive_begin）：よこの レーンで ついた 船の わは ろうとの かべに 入って いる
## （ついた コマで わの 33〜40 % が かくれた 弓。船が まんなかへ すべる 0.2〜0.3 秒 そのまま）。その あいだ わは 見せず
## （hold_hidden()：その コマで 消す。うすく して いく と 切れた 弓が 2〜3 コマ のこる）、わが かべから はなれたら
## release() で HOLD_IN の はやさで もどす（0.17 秒）。なみに のって いる あいだは つかわない（のって いる 絵は かえない）
const HOLD_IN := 6.0            # release() の あと こさを もどす はやさ（1/秒）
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
var lift := 0.0                  # ゆかを よけて 上げて いる 高さ（m。テスト）
var fit := 1.0                   # いまの わの 倍（ゆか・カメラの 小さい ほう。テスト）
var alpha := 1.0                 # いまの わの こさ（カメラが よった とき 1 より 小さい。テスト）
var near_cam := INF              # カメラから わの いちばん 近い ふちまで（m。テスト）
var fit_on := true               # false ＝ 上げない・ちぢめない・うすく しない（しらべが こわして 見る）
var cut_on := true               # false ＝ 切れた わを その まま 見せる（しらべが こわして 見る）
var dist_on := true              # false ＝ カメラから 船までの きょりでは うすく しない（しらべが こわして 見る）
var cut_rays := 0                # いま 面に 当たって いる 線の かず（上げても ちぢめても なおせない もの。テスト）
var _cut_want := 1.0
var _cut_alpha := 1.0
var _cut_free := 0.0
var _near_alpha := 1.0
var _floor_fit := 1.0
var _cam_fit := 1.0
var _free_t := 0.0
var held := false                # hold_hidden() で かくして いる（テスト）
var _hold_alpha := 1.0
var back_on := true              # false ＝ 見えなく なった わを またずに もどす（しらべが こわして 見る）
var ahead_on := true             # false ＝ 線を のばさない・上げきる まで ゆかを 数えない（しらべが こわして 見る）
var gone := false                # いちど 見えなく なって、まだ もどして いない（テスト）
var _clear_t := 0.0              # かくす わけが 無い まま たった 秒
var _gate_alpha := 1.0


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


## わを その コマで かくす（しょくどうに よこで ついた とき。release() まで）
func hold_hidden() -> void:
	held = true
	_hold_alpha = 0.0
	for ring in _rings:
		ring.visible = false


## hold_hidden() を おわる：HOLD_IN の はやさで こさが もどる
func release() -> void:
	held = false


## わを 1 本 ふやす。flash：白っぽい 同じ わが ぱっと ひろがって 消える（FLASH_SEC 秒）
func add_ring(flash := true) -> void:
	var k := _rings.size()
	if k >= RADII.size():
		return
	if held:
		flash = false   # かくして いる あいだは 光も 出さない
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
		s.position = dir * r * fit
		var to := dir * (r * fit + SPARK_FLY * (0.7 + _rng.randf() * 0.5)) + Vector3.UP * (0.3 + _rng.randf() * 0.9)
		st.tween_property(s, "position", to, POP_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		st.tween_property(s, "scale", Vector3.ONE * 0.2, POP_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	st.chain().tween_callback(holder.queue_free)


## いえきの いけの 中に いる あいだ 毎コマ よぶ：わが 明るく ふるえ、船の まわりの 水面から 緑の あわが のぼる
## （いけの 白い ゆげの 中で「バリアが はたらいて いる」が 見える。ハートが へる 前から）
func fizz(sec := 0.15) -> void:
	if _rings.is_empty():
		return
	_fizz_left = maxf(_fizz_left, sec)


## ゆかとの すきまを はかって、わを 上げる・ちぢめる（物理の コマ：線を ひく）
func _physics_process(delta: float) -> void:
	var host := get_parent() as Node3D
	if _rings.is_empty() or host == null or not fit_on or not is_inside_tree():
		lift = maxf(lift - LIFT_DOWN * delta, 0.0)
		_floor_fit = minf(_floor_fit + FIT_RATE * delta, 1.0)
		cut_rays = 0
		_cut_want = 1.0
		_cut_free = 0.0
		return
	_cut_tick(delta, host)
	if floor_blocked(lift, _floor_fit, FLOOR_CLEAR):
		_free_t = 0.0
		if lift < LIFT_MAX - 0.001:
			lift = minf(lift + LIFT_UP * delta, LIFT_MAX)
		else:
			_floor_fit = maxf(_floor_fit - FIT_RATE * delta, FIT_MIN)
		return
	_free_t += delta
	if _free_t < RELAX_WAIT:
		return
	if _floor_fit < 1.0:
		var f2 := minf(_floor_fit + FIT_RATE * 0.5 * delta, 1.0)
		if not floor_blocked(lift, f2, FLOOR_CLEAR + FLOOR_BACK):
			_floor_fit = f2
	elif lift > 0.0:
		var l2 := maxf(lift - LIFT_DOWN * delta, 0.0)
		if not floor_blocked(l2, 1.0, FLOOR_CLEAR + FLOOR_BACK):
			lift = l2


## 切れた わを 見せない：なおせない 面に 当たる 線を 数えて、こさの 行き先（_cut_want）を きめる
func _cut_tick(delta: float, host: Node3D) -> void:
	if not cut_on or (host.has_method("_wave_ride") and host.call("_wave_ride")):
		cut_rays = 0
		_cut_want = 1.0
		_cut_free = 0.0
		return
	cut_rays = cut_count()
	if cut_rays >= CUT_RAYS:
		_cut_want = 0.0
		_cut_free = 0.0
	elif cut_rays == 0:
		_cut_free += delta
		if _cut_free >= CUT_BACK:
			_cut_want = 1.0
	else:
		_cut_free = 0.0


## いまの わ（上げた 高さ・倍）の まんなかから 外の わの ふちまでの 線の うち、面に 当たる もの：かべ（よこを むいた 面）は
## いつも 数える。ゆか（上を むいた 面）は、もう 上げきって ちぢめきった ときだけ（まだ なおせる あいだは 数えない）
func cut_count() -> int:
	var host := get_parent() as Node3D
	if host == null or _rings.is_empty() or not is_inside_tree():
		return 0
	var space := get_world_3d().direct_space_state
	var r := float(RADII[_rings.size() - 1]) * (1.0 + BREATH) * minf(_floor_fit, _cam_fit) + THICK
	var c := host.global_transform * Vector3(0.0, HEIGHT + lift, 0.0)
	var bx := global_basis.x.normalized()
	var bz := global_basis.z.normalized()
	var maxed := lift >= LIFT_MAX - 0.001 and _floor_fit <= FIT_MIN + 0.001
	var vel := Vector3.ZERO
	if ahead_on and host is CharacterBody3D:
		vel = (host as CharacterBody3D).velocity
	var n := 0
	var floors := 0
	for i in FLOOR_RAYS:
		var a := TAU * float(i) / float(FLOOR_RAYS)
		var dir := bx * cos(a) + bz * sin(a)
		var q := PhysicsRayQueryParameters3D.create(c, c + dir * (r + maxf(vel.dot(dir), 0.0) * CUT_AHEAD), 1)
		if host is CollisionObject3D:
			q.exclude = [(host as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		if (hit["normal"] as Vector3).y > FLOOR_NORMAL and not maxed:
			floors += 1
			continue
		n += 1
	# ゆかに 当たる 線が ある：上げきって ちぢめきった わ（いちばん よけた 形）でも 当たる なら、なおせない
	if floors > 0 and ahead_on:
		n = maxi(n, _blocked_at_best(space, host, bx, bz))
	return n


## いちばん よけた 形（LIFT_MAX 上げて FIT_MIN 倍）の わで、面に 当たる 線の かず
func _blocked_at_best(space: PhysicsDirectSpaceState3D, host: Node3D, bx: Vector3, bz: Vector3) -> int:
	var r := float(RADII[_rings.size() - 1]) * (1.0 + BREATH) * minf(FIT_MIN, _cam_fit) + THICK
	var c := host.global_transform * Vector3(0.0, HEIGHT + LIFT_MAX, 0.0)
	var n := 0
	for i in FLOOR_RAYS:
		var a := TAU * float(i) / float(FLOOR_RAYS)
		var q := PhysicsRayQueryParameters3D.create(c, c + (bx * cos(a) + bz * sin(a)) * r, 1)
		if host is CollisionObject3D:
			q.exclude = [(host as CollisionObject3D).get_rid()]
		if not space.intersect_ray(q).is_empty():
			n += 1
	return n


## わを lift_v m 上げて fit_v 倍に した とき、外の わの ふち（＋ clear m）までの あいだに ゆかが あるか。
## わの まんなかから わの 面の 中へ FLOOR_RAYS 本（場所の 面は 片面なので、へやの 中から ひく 線は おもてに だけ 当たる）
func floor_blocked(lift_v: float, fit_v: float, clear: float) -> bool:
	var host := get_parent() as Node3D
	if host == null or _rings.is_empty() or not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	var r := float(RADII[_rings.size() - 1]) * (1.0 + BREATH) * minf(fit_v, _cam_fit) + THICK + clear
	var c := host.global_transform * Vector3(0.0, HEIGHT + lift_v, 0.0)
	var bx := global_basis.x.normalized()
	var bz := global_basis.z.normalized()
	for i in FLOOR_RAYS:
		var a := TAU * float(i) / float(FLOOR_RAYS)
		var q := PhysicsRayQueryParameters3D.create(c, c + (bx * cos(a) + bz * sin(a)) * r, 1)
		if host is CollisionObject3D:
			q.exclude = [(host as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and (hit["normal"] as Vector3).y > FLOOR_NORMAL:
			return true
	return false


func _process(delta: float) -> void:
	_t += delta
	# カメラが よった ときの 倍（きょりに あわせる。なめらかに）と こさ
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var cam_want := 1.0
	var a_want := 1.0
	near_cam = INF
	if cam != null and not _rings.is_empty():
		var d := cam.global_position.distance_to(global_position)
		if fit_on:
			cam_want = clampf(d / CAM_NEAR, FIT_MIN, 1.0)
	_cam_fit = lerpf(_cam_fit, cam_want, 1.0 - exp(-delta * 10.0))
	fit = minf(_floor_fit, _cam_fit)
	position.y = HEIGHT + lift
	_lean(delta)
	if cam != null and not _rings.is_empty():
		near_cam = near_edge(cam.global_position)
		if fit_on:
			a_want = smoothstep(NEAR_GONE, NEAR_FULL, near_cam)
			if dist_on:
				a_want = minf(a_want, smoothstep(CAM_GONE, CAM_FULL, cam.global_position.distance_to(global_position)))
	_near_alpha = move_toward(_near_alpha, a_want, NEAR_RATE * delta)
	_cut_alpha = move_toward(_cut_alpha, _cut_want, (CUT_OUT if _cut_want < _cut_alpha else CUT_IN) * delta)
	_hold_alpha = 0.0 if held else move_toward(_hold_alpha, 1.0, HOLD_IN * delta)
	# いちど 見えなく なった わは、かくす わけ（カメラの きょり・手前の ふち・切る 面）が 無い まま BACK_WAIT 秒 たつまで もどさない
	var base := minf(_near_alpha, _cut_alpha)
	_clear_t = _clear_t + delta if (a_want >= 0.999 and cut_rays == 0) else 0.0
	if base <= 0.02 and not _rings.is_empty():
		gone = true
	if gone and (_clear_t >= BACK_WAIT or not back_on or _rings.is_empty()):
		gone = false
	_gate_alpha = 0.0 if gone else move_toward(_gate_alpha, 1.0, CUT_IN * delta)
	alpha = minf(minf(base, _gate_alpha), _hold_alpha)
	fizzing = _fizz_left > 0.0 and not _rings.is_empty()
	_fizz_left = maxf(_fizz_left - delta, 0.0)
	for i in _rings.size():
		var ring := _rings[i]
		var k := 1.0 + BREATH * sin(_t * TAU / BREATH_SEC + PI * i)
		if fizzing:
			k += FIZZ_PULSE * sin(_t * 38.0 + PI * i)
		ring.scale = Vector3.ONE * k * float(ring.get_meta("grow", 1.0))
		var m := ring.material_override as StandardMaterial3D
		var col := COLOR_HOT.lerp(COLOR, 0.5 + 0.5 * sin(_t * 30.0)) if fizzing else COLOR
		col.a = alpha
		m.albedo_color = col
		# ふだんは すきとおらない 材質の まま（ほかの すきとおる ものとの 前後が かわらない）
		var want_t := BaseMaterial3D.TRANSPARENCY_ALPHA if alpha < 0.999 else BaseMaterial3D.TRANSPARENCY_DISABLED
		if m.transparency != want_t:
			m.transparency = want_t
		ring.visible = alpha > 0.02
	for c in get_children():
		if c.name == "Pop":
			(c as Node3D).scale = Vector3.ONE * float(c.get_meta("grow", 1.0))
	if fizzing:
		_fizz_cd -= delta
		while _fizz_cd <= 0.0:
			_fizz_cd += FIZZ_EVERY
			_bubble()


## from（カメラ）から 外の わの いちばん 近い ふちまでの きょり（m）
func near_edge(from: Vector3) -> float:
	if _rings.is_empty():
		return INF
	var r := float(RADII[_rings.size() - 1]) * (1.0 + BREATH) * fit + THICK
	var d := from - global_position
	var n := global_basis.y.normalized()
	var up := d.dot(n)                       # わの 面からの 高さ
	var flat := (d - n * up).length()        # わの 面の 中での きょり
	return sqrt(up * up + (flat - r) * (flat - r))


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
	global_basis = Basis(x, _normal, x.cross(_normal).normalized()).scaled(Vector3.ONE * fit)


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
