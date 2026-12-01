class_name Boss
extends Enemy
## ボス「かぜウイルスだいおう」。ときどき まんなかが ひらいて（weak）、そのときだけ おくすりが きく。
## 10 秒ごとに ちいさな ウイルスを よぶ（最大 4 ひき）。

signal weak_changed(is_weak: bool)

## ふたと コア（GLB の Lid・Core）。ひらく ときは Lid が ちょうつがい（Lid の 原点）の まわりに 手前下へ まわり、
## コアが 見えて どきどき する。とじる ときは 同じ ように もどる。GLB に Lid か Core が 無ければ、前の 方式
## （体の まんなかに 自前の だいだいの 球を 出し、モデルを すこし ちぢめる）で たたかえる。
const LID_OPEN_DEG := 110.0   # ひらいた ときの ふたの 角（ローカルの X まわり。マイナスが 手前下）
const LID_TIME := 0.35        # ふたが ひらく・とじる 時間（秒）
const CORE_PULSE := 0.08      # ひらいて いる あいだの コアの どきどき（大きさの ゆれ）
## 向き：とじて いる あいだは ゆっくり 船の ほうへ 向き（TURN_CLOSED rad/s）、左右に SWAY_DEG ゆれる。
## ひらく TURN_EARLY 秒 前から ひらいて いる あいだは すばやく（TURN_OPEN）船へ 前を 向ける（ゆれ なし）。
## 前は ずっと 回って いた（まんなかの 球なら どこからでも 見えたが、ふたは 前に しか ない）
const TURN_CLOSED := 1.0
const TURN_OPEN := 4.0
const TURN_EARLY := 0.8
const SWAY_DEG := 14.0
## ゲームの 大きさ：いちばん 長い 辺の 半分（m）。ModelLib.fit。4.0 m（前は 4.8 m。spec 3.5 m の 1.14 倍）。
## 4.8 m では たたかう きょり（5 m）で 王冠と 顔が 画面の 上から 出た（記録 W2_01_boss_virus 4 章・12 章）
const FIT_R := 2.0
## 大きさに ついて いく 数（4.8 m の ときの 数 × SIZE_K）：体の 当たり 2.0、radius 2.4、うく 高さ 2.6、ハートが へる 球 2.0
const SIZE_K := FIT_R / 2.4
const BODY_R := 2.0 * SIZE_K
const RADIUS := 2.4 * SIZE_K
const HOVER := 2.6 * SIZE_K
## ハートが へる 球（前は 2.6。記録 5 章）と、おくすりが 当たる 球（前と 同じ 2.6。体が 小さく なっても 当てやすさは 前の まま）
const TOUCH_R := 2.0 * SIZE_K
const HIT_R := 2.6
## おくすりが きいた ときの はねかえり（てきの 6 m/秒 の わり）。前は 1（ほかの てきと 同じ）：1 発ごとに 約 3 m 下がり、
## はいの おわんの 坂を 上って（船より 1.1〜1.9 m 高い 所）、王冠と 顔が 画面の 上から 出て、たまは 体の 下を とおった
const KNOCK := 0.3
## 矢印（player.gd）：行き先が この だいおうで、ARROW_HIDE_R m より 近く、ふたが 画面に うつって いる あいだは 矢印を 出さない
## （矢印は 船の 1.6 m 上。まえの だいおうの ふたと コアに かぶさった）
const ARROW_HIDE_R := 18.0
## ひらく 少し 前（TURN_EARLY）から ふたが とじきるまで、ひらいた ふたの いちばん 下（ちょうつがいから 下へ たれる。体の 中心より
## 約 2.5 m 下）の 真下の ゆかを 毎コマ しらべ、そこから LID_CLEAR m 上に なる まで うく 高さを 上げる（ゆかに そって。上げすぎない）。
## 前は いつも 0.75 m 上げて いた：はいの おわんの まん中では たりたが、おわんの ふち（ゆかが 坂で 上がる）では ふたが
## 1.4〜1.7 m もぐった（記録 16 章）。ふたの 下の 点は _ready で ひらいた 形から えらぶ（LID_SAMPLES こ）
const LID_CLEAR := 0.2
## うき上がりは ひらく LIFT_EARLY 秒 前から（船へ ふりむく TURN_EARLY より 前。ばねで 上がるので、ふたが ひらく 前に 上がりきる）。
## ふたの 下は いまの 向きと、船への 向き（ふりむいた あとの 向き）の 両方で 見つもる
const LIFT_EARLY := 1.8
## うき上がり・下がりの はやさ（m/秒）。前は ゆかに 合わせて すぐ 変えて いて、おわんの ふちで 0.3 秒に 1.2 m（1 コマ 0.16 m）とんだ
const LIFT_RATE := 2.5
const LID_SAMPLES := 6
const LID_LIFT_MAX := 4.5
## うく 高さの ゆれ（model.position.y の 大きさ）。ひらく ころ（うき上がって いる あいだ）は BOB_CALM まで ちいさく する
## （ゆれの いちばん 下で ふたが ゆかから はなれる ように 見つもるので、ゆれが 大きいと そのぶん 高く うく）。
## ひらいて いる あいだは たたかれても ぷくっと ふくらまない（びっくり 顔だけ。ふくらむと ふたの 下が ゆかへ 下がる）
const BOB_AMP := 0.3
const BOB_CALM := 0.06
## ひらいた コアの 色と 光（GLB の 色を ここで 上書き。はいの きりの 中で 14 m 先から だいだいに 見える）。
## 前は #F28A3C・光 0.6・きり あり：光と きりで 白っぽく なり、8〜14 m で うすい はだ色に 見えた（記録 15 章）
const CORE_COLOR := Color("#E8641E")
const CORE_GLOW := 0.3
## たいりょく と、1 回で へる 数。おくすり 1 発 SHOT_DMG、はっけっきゅうの たいあたり 1 回 RAM_DMG
## （たいあたりは ふたが とじて いても きく。おくすりは ひらいた ときだけ）。数は 記録 15 章の 表で 決めた
const HP := 76
const SHOT_DMG := 1
const RAM_DMG := 2
const RAM_WHEN_CLOSED := true
## よわって いく ようす：たいりょくが 4 ぶんの 3・半分・4 ぶんの 1 を 下まわる たびに、体が SHRINK_STEP ずつ ちいさく なり
## （ぷくっと ふくらんで から）、ピコが ひとこと 言う。前は 76 の たいりょくが へっても 見た目が かわらず、30〜65 秒 おなじ 絵だった（記録 16 章）
const SHRINK_STEP := 0.08
## ちいさく なる ときは SHRINK_TIME 秒で なめらかに（ふたが ひらいて いて ぷくっと しない ときも。前は 1 コマで 8 % とんだ）
const SHRINK_TIME := 0.3
const STAGE_LINE_WAIT := 12.0
## よわる たびの ピコの ひとこと（4 ぶんの 3・半分・4 ぶんの 1 を 下まわった とき）
const STAGE_LINES := ["だいおうが ちいさく なった！ その ちょうし！", "また ちいさく なった！ もう すこし！", "あと ちょっと！ がんばれ！"]
## たすけ：たたかいが HELP_AFTER 秒 すぎても おうえんした はっけっきゅうが 3 より 少ない ときは、まだの はっけっきゅうが 船へ
## やって くる（さわると おうえん。friend.gd の _help_step）。おうえん しない 子・ねらえない 子も いつか かならず たおせる。
## たたかいの 時間は 船が だいおうから FIGHT_R m より 近い あいだ だけ 数える
const HELP_AFTER := 40.0
const FIGHT_R := 22.0
## たすけは さいごに おうえん してから HELP_QUIET 秒（たたかいの 時間で）すぎて から。ゆっくり でも じぶんで おうえんして いる 子から
## さいごの はっけっきゅうを とらない（前は 40 秒で かならず 来て、3 つめへ 行く とちゅうの 子の ミッションを とった。記録 17 章）。
## いちど 来たら、ぜんぶ おうえん される まで 来つづける
const HELP_QUIET := 25.0

var weak := false
## 船は ぶつかって ハートが へった あと、↑ だけなら じぶんで はなれる 向きへ まがる（player.gd の _bounce_from）
var bounces_ship := true
var _cycle := 0.0
var _spawn_t := 6.0
var core: Node3D               # GLB の Core（無い ときは 自前の 球）
var lid: Node3D                # GLB の Lid（無い ときは null）
var minions: Array[Node] = []
var _base_scale := Vector3.ONE
var _lid_t := 0.0              # 0 ＝ とじた … 1 ＝ ひらいた
var _hurt_t := 0.0             # たたかれた あとの びっくり 顔の のこり 時間
var shot_dmg := SHOT_DMG       # テストが 数を かえて はかる ため（ふだんは 定数の まま）
var ram_dmg := RAM_DMG
var ram_when_closed := RAM_WHEN_CLOSED
var took := {"shot": 0, "ram": 0}   # へった たいりょくの うちわけ（テストが 見る）
var lift := 0.0                # いま 上げて いる うく 高さ（m。テストが 見る）
var fight_t := 0.0             # たたかいの 時間（船が FIGHT_R m より 近い あいだ）
var stage := 0                 # よわった だんかい（0〜3。SHRINK_STEP ずつ ちいさく）
var _lid_low := PackedVector3Array()   # ひらいた ふたの いちばん 下の 点（モデルの 中の 位置）
var _help := false
var _calm := 0.0               # 0 ＝ ふだんの ゆれ … 1 ＝ うき上がって いる あいだの 小さい ゆれ
var _help_check := 0.0
var since_cheer := 0.0         # さいごに おうえん してからの たたかいの 時間（テストが 見る）
var _cheered_n := 0
var _shown_k := 1.0            # いま 見せて いる 大きさ（_size_k() へ SHRINK_TIME 秒で 近づく）
var _stage_line := ""          # まだ 言えて いない よわった ひとこと（ほかの 文が 出て いる あいだ まつ）
var _stage_line_t := 0.0


func _ready() -> void:
	kind = "boss_virus"
	super._ready()
	hp = HP
	max_hp = HP
	speed = 1.8
	radius = RADIUS
	hover_height = HOVER
	behavior = "boss"
	targetable = false
	for c in get_children():
		if c is CollisionShape3D and c.shape is SphereShape3D:
			(c.shape as SphereShape3D).radius = BODY_R
	ModelLib.fit(model, FIT_R)
	_base_scale = model.scale
	# ハートが へる 球：TOUCH_R（前は 2.6。体の 前（ふたと わく）が 船に ふれて 見える ところ）。おくすりは 前と 同じ 2.6 の 球（HIT_R）
	for c in touch.get_children():
		if c is CollisionShape3D and c.shape is SphereShape3D:
			(c.shape as SphereShape3D).radius = TOUCH_R
	set_hit_radius(HIT_R)
	lid = model.find_child("Lid", true, false) as Node3D
	core = model.find_child("Core", true, false) as Node3D
	if lid == null or core == null:
		lid = null
		core = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.9
		sm.height = 1.8
		(core as MeshInstance3D).mesh = sm
		(core as MeshInstance3D).material_override = ModelLib.flat_material(Color(1.0, 0.5, 0.2), Color(1.0, 0.4, 0.1))
		add_child(core)
	else:
		_core_look()
		_find_lid_low()
	core.visible = false
	Friend.show_face(model, false, true, false)
	_cycle = 5.0


## コアの 材質：CORE_COLOR・CORE_GLOW、きりを うけない（コアの 材質だけ。はいの 光と きりは かえない）
func _core_look() -> void:
	var mis: Array = core.find_children("*", "MeshInstance3D", true, false)
	if core is MeshInstance3D:
		mis.append(core)
	for mi: MeshInstance3D in mis:
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as StandardMaterial3D
			if src == null:
				continue
			var m := src.duplicate() as StandardMaterial3D
			m.albedo_color = CORE_COLOR
			m.emission_enabled = true
			m.emission = CORE_COLOR
			m.emission_energy_multiplier = CORE_GLOW
			m.disable_fog = true
			mi.set_surface_override_material(i, m)


## ひらいた ふたの いちばん 下の あたりの 点を LID_SAMPLES こ（モデルの 中の 位置。よこに ちらばる ように）
func _find_lid_low() -> void:
	var keep := lid.rotation
	lid.rotation.x = -deg_to_rad(LID_OPEN_DEG)
	var inv := model.global_transform.affine_inverse()
	var pts := PackedVector3Array()
	for mi: MeshInstance3D in lid.find_children("*", "MeshInstance3D", true, false) + ([lid] if lid is MeshInstance3D else []):
		if mi.mesh == null:
			continue
		var xf: Transform3D = inv * mi.global_transform
		for si in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
				pts.append(xf * v)
	lid.rotation = keep
	if pts.is_empty():
		return
	var lo := INF
	var hi := -INF
	for v in pts:
		lo = minf(lo, v.y)
		hi = maxf(hi, v.y)
	var low: Array[Vector3] = []
	for v in pts:
		if v.y <= lo + (hi - lo) * 0.08:
			low.append(v)
	# いちばん 低い 点から はじめて、えらんだ 点から いちばん 遠い 点を つぎつぎ（よこの ちらばり）
	low.sort_custom(func(a, b): return a.y < b.y)
	_lid_low.append(low[0])
	while _lid_low.size() < mini(LID_SAMPLES, low.size()):
		var best := low[0]
		var bd := -1.0
		for v in low:
			var d := INF
			for q in _lid_low:
				d = minf(d, Vector2(v.x - q.x, v.z - q.z).length())
			if d > bd:
				bd = d
				best = v
		_lid_low.append(best)


## ひらいた ふたが ゆかから LID_CLEAR m 上に なる ための うく 高さの 上げ（m）。ふたの 下の 点は いまの 向きで、うく ゆれの
## いちばん 下・ふくらみの いちばん 大きい ときで 見つもる。ゆかが 見つからない 点は 見ない
func _lid_lift_need() -> float:
	if _lid_low.is_empty() or not floor_found:
		return lift
	var space := get_world_3d().direct_space_state
	var s := _base_scale * maxf(_shown_k, _size_k())
	var yaws: Array[float] = [model.rotation.y]
	var p := _player()
	if p != null:
		var to := p.global_position - global_position
		to.y = 0.0
		if to.length() > 0.1:
			yaws.append(HoverBody.yaw_for(to.normalized()))
	var origin := global_transform * Vector3(model.position.x, -_bob_amp(), model.position.z)
	var need := -INF
	for y in yaws:
		var yaw := Basis(Vector3.UP, y)
		for pl in _lid_low:
			var w := origin + global_transform.basis * (yaw * (pl * s))
			var q := PhysicsRayQueryParameters3D.create(w + Vector3.UP * 4.0, w + Vector3.DOWN * 8.0, 1)
			q.exclude = [get_rid()]
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				continue
			need = maxf(need, float(hit["position"].y) + LID_CLEAR - w.y)
	if need == -INF:
		return lift
	# いまの 高さから need だけ 上（下）が ほしい 高さ。うく 高さは ゆか（体の 真下）から はかる
	return clampf(global_position.y + need - floor_point.y - HOVER, 0.0, LID_LIFT_MAX)


func _bob_amp() -> float:
	return lerpf(BOB_AMP, BOB_CALM, _calm)


func _size_k() -> float:
	return 1.0 - SHRINK_STEP * stage


## まだ おうえん されて いない はっけっきゅうに 船へ 来て ほしい とき true（friend.gd が 見る）
func wants_help() -> bool:
	return alive and _help


func _help_step(delta: float, player: Node3D) -> void:
	if player == null:
		return
	var to := player.global_position - global_position
	to.y = 0.0
	if to.length() < FIGHT_R:
		fight_t += delta
		since_cheer += delta
	_help_check -= delta
	if _help_check > 0.0:
		return
	_help_check = 0.5
	var cheered := 0
	var total := 0
	for f in get_tree().get_nodes_in_group("friend"):
		if f.get("kind") == "wbc":
			total += 1
			if f.get("is_cheered"):
				cheered += 1
	if cheered > _cheered_n:
		since_cheer = 0.0
	_cheered_n = cheered
	var want := cheered < total and (_help or (fight_t >= HELP_AFTER and since_cheer >= HELP_QUIET))
	if want and not _help and level:
		# たすけの はっけっきゅうは 船に とどくと じぶんで おうえん される（friend.gd の _help_step。さわらなくても よい）
		var line := "はっけっきゅうが たすけに きたよ！ いっしょに たたかおう！"
		if level.has_method("say_story"):
			level.say_story(line)
		else:
			Game.say(line, 3.0)
	_help = want


## たいりょくが 4 ぶんの 1 へる たびに 1 だん よわる：体が ちいさく なり、ぷくっと ふくらむ（_flash）。ハートが へる 球も 体に 合わせる
func _check_stage() -> void:
	var want := clampi(int(floor((1.0 - float(hp) / float(max_hp)) * 4.0)), 0, 3)
	if want <= stage or not alive:
		return
	stage = want
	_flash = 0.3
	for c in touch.get_children():
		if c is CollisionShape3D and c.shape is SphereShape3D:
			(c.shape as SphereShape3D).radius = TOUCH_R * _size_k()
	# 体の 当たりも 合わせる（前は 体の 球が そのままで、船が 2.2 m より 近づけず、ちいさく なった ハートの 球に とどかなかった：
	# 3 だん目 から 体に ふれた まま 4 秒 ハートが へらなかった。記録 17 章）
	for c in get_children():
		if c is CollisionShape3D and c.shape is SphereShape3D:
			(c.shape as SphereShape3D).radius = BODY_R * _size_k()
	if level:
		# ほかの 文が 出て いる あいだは STAGE_LINE_WAIT 秒まで まって から 言う（前は say_soft で、3 ぶんの 2 が 消えた）
		# 1 だん目で「もう すこし」と 言わない（まだ 4 ぶんの 3 のこって いる）
		_stage_line = STAGE_LINES[clampi(stage - 1, 0, STAGE_LINES.size() - 1)]
		_stage_line_t = STAGE_LINE_WAIT


func _say_stage_line(delta: float) -> void:
	if _stage_line == "":
		return
	_stage_line_t -= delta
	if _stage_line_t <= 0.0:
		_stage_line = ""
	elif not Game.hud_busy():
		Game.say(_stage_line, 2.5)
		_stage_line = ""


func holds_arrow() -> bool:
	if not alive or level == null or not level.has_method("current_target_position") or core == null:
		return false
	var p := _player()
	if p == null:
		return false
	var to := global_position - p.global_position
	to.y = 0.0
	if to.length() > ARROW_HIDE_R or level.current_target_position().distance_to(global_position) > 0.5:
		return false
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(core.global_position):
		return false
	return get_viewport().get_visible_rect().has_point(cam.unproject_position(core.global_position))


## 矢印が よける 所：だいおうは 線と 太さ（arrow_spot）では なく、モデル ぜんぶ（体・トゲ・王冠・ふた・コア）の はこ
## （arrow_box。player.gd の _arrow_off_boxes が 画面の 四角に して、矢印を その よこへ どける）。
## 前は コアから ふたまでの 線だけ よけて、矢印が よこの トゲや 王冠の 上に のった
func arrow_spot() -> Array:
	return []


func arrow_box() -> PackedVector3Array:
	var out := PackedVector3Array()
	if model == null or not is_instance_valid(model):
		return out
	var b := ModelLib._aabb(model)
	if b.size.length() < 0.01:
		return out
	for i in 8:
		out.append(model.global_transform * (b.position + b.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1)))
	return out


## ふたの ひらき ぐあい（0 ＝ とじた … 1 ＝ ひらいた。テストが 見る）
func lid_amount() -> float:
	return _lid_t


## 体の 前（モデルの −Z）と 船への 向きの あいだの 角（度。テストが 見る）
func front_angle_to(p: Vector3) -> float:
	var to := p - global_position
	to.y = 0.0
	if to.length() < 0.01:
		return 0.0
	var fwd := -model.global_transform.basis.z
	fwd.y = 0.0
	return rad_to_deg(fwd.normalized().angle_to(to.normalized()))


func _physics_process(delta: float) -> void:
	if not alive:
		return
	var facing_up := weak or _cycle < TURN_EARLY
	var lifting := lid != null and (weak or _cycle < LIFT_EARLY or _lid_t > 0.0)
	_calm = move_toward(_calm, 1.0 if lifting else 0.0, delta * 3.0)
	lift = move_toward(lift, _lid_lift_need() if lifting else 0.0, LIFT_RATE * delta)
	hover_height = HOVER + lift
	hover_step(delta)
	var player := _player()
	_help_step(delta, player)
	var move := Vector3.ZERO
	_bob += delta * 1.5
	if player:
		var to := player.global_position - global_position
		to.y = 0.0
		if to.length() > 5.0:
			move = to.normalized() * speed
		if lid == null:
			var yaw0 := HoverBody.yaw_for(to.normalized()) if to.length() > 0.1 else model.rotation.y
			model.rotation.y = lerp_angle(model.rotation.y, yaw0, minf(1.0, 2.0 * delta))
		elif to.length() > 0.1:
			var want := HoverBody.yaw_for(to.normalized())
			if not facing_up:
				want += deg_to_rad(SWAY_DEG) * sin(_bob * 0.6)
			var rate := TURN_OPEN if facing_up else TURN_CLOSED
			var diff := angle_difference(model.rotation.y, want)
			model.rotation.y = wrapf(model.rotation.y + clampf(diff, -rate * delta, rate * delta), -PI, PI)
	steer(move, 6.0, delta)
	move_and_slide()
	model.position.y = sin(_bob) * _bob_amp()
	if lid == null:
		model.rotate_y(delta * 0.3)
	# 弱点サイクル：ひらく 3.5 秒 / とじる 5 秒
	_cycle -= delta
	if _cycle <= 0.0:
		_set_weak(not weak)
		_cycle = 3.5 if weak else 5.0
	if lid == null:
		_old_core_step()
	else:
		_lid_step(delta)
	_flash = maxf(_flash - delta, 0.0)
	_hurt_t = maxf(_hurt_t - delta, 0.0)
	_say_stage_line(delta)
	# ミニオン
	_spawn_t -= delta
	minions = minions.filter(func(m): return is_instance_valid(m) and m.get("alive"))
	if _spawn_t <= 0.0:
		_spawn_t = 10.0
		var alive_virus := 0
		for e in get_tree().get_nodes_in_group("enemy"):
			if e.get("kind") == "virus" and e.get("alive"):
				alive_virus += 1
		if alive_virus < 4 and level and level.has_method("spawn_enemy_at"):
			var off := Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
			var m = level.spawn_enemy_at("virus", global_position + off)
			if m:
				minions.append(m)
			Sfx.play("boss_roar")


## ふた：weak の あいだ ひらき、そう で ない ときは とじる（LID_TIME 秒で）。コアは ふたが すこしでも あいて いる ときだけ 見せる。
## 顔：ふたが あいて いる あいだと たたかれた すぐ あとは びっくり 顔（FaceHurt）、とじて いる ときは いたずら顔（FaceRest）
func _lid_step(delta: float) -> void:
	_lid_t = move_toward(_lid_t, 1.0 if weak else 0.0, delta / LID_TIME)
	var e := smoothstep(0.0, 1.0, _lid_t)
	lid.rotation.x = -deg_to_rad(LID_OPEN_DEG) * e
	core.visible = _lid_t > 0.02
	var pulse := (1.0 + CORE_PULSE * sin(_bob * 6.0)) if weak else 1.0
	core.scale = Vector3.ONE * lerpf(0.85, 1.0, e) * pulse
	Friend.show_face(model, false, true, _lid_t > 0.02 or _hurt_t > 0.0)
	_shown_k = move_toward(_shown_k, _size_k(), SHRINK_STEP * delta / SHRINK_TIME)
	model.scale = _base_scale * _shown_k * (1.0 + (_flash * 0.3 if _flash > 0.0 and _lid_t <= 0.0 else 0.0))


func _old_core_step() -> void:
	if weak:
		core.visible = true
		core.scale = Vector3.ONE * (1.0 + 0.15 * sin(_bob * 6.0))
		core.position = Vector3(0, 0.2, 0)
		model.scale = _base_scale * 0.9
	else:
		core.visible = false
		model.scale = _base_scale * (1.0 + (_flash * 0.3 if _flash > 0.0 else 0.0))


func _set_weak(w: bool) -> void:
	weak = w
	targetable = w
	weak_changed.emit(w)
	if w:
		Sfx.play("boss_weak")
		# 「まんなかを ねらえ」は だいおうが 画面に 見えて いて ARROW_HIDE_R m より 近い ときだけ（前は 22〜33 m 先・画面の 外でも 言った）
		if level and _core_on_screen():
			Game.say("いまだ！ まんなかを ねらえ！", 2.5)


func _core_on_screen() -> bool:
	var p := _player()
	if p == null or core == null or not is_inside_tree():
		return false
	var to := global_position - p.global_position
	to.y = 0.0
	if to.length() > ARROW_HIDE_R:
		return false
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(global_position):
		return false
	return get_viewport().get_visible_rect().has_point(cam.unproject_position(global_position))


## おくすり（amount 発）。ひらいて いる ときだけ きく（1 発 shot_dmg）
func take_hit(amount: int, from: Vector3 = Vector3.INF) -> void:
	if not alive:
		return
	if not weak:
		Sfx.play("boss_block")
		_flash = 0.2
		return
	took["shot"] += amount * shot_dmg
	super.take_hit(amount * shot_dmg, Vector3.INF)
	_check_stage()
	if from != Vector3.INF and KNOCK > 0.0:
		var away := global_position - from
		away.y = 0.0
		if away.length() > 0.01:
			velocity += away.normalized() * 6.0 * KNOCK
	_hurt_t = 0.6
	if alive:
		Sfx.play("boss_hit")


## はっけっきゅうの たいあたり（friend.gd）。ふたが とじて いても きく（ram_dmg）。はねかえりは なし
func take_ram(_from: Vector3) -> void:
	if not alive:
		return
	if not weak and not ram_when_closed:
		Sfx.play("boss_block")
		_flash = 0.2
		return
	took["ram"] += ram_dmg
	super.take_hit(ram_dmg, Vector3.INF)
	_check_stage()
	_hurt_t = 0.6
	if alive:
		Sfx.play("boss_hit")


func _die() -> void:
	for m in minions:
		if is_instance_valid(m) and m.get("alive"):
			m.take_hit(99)
	Sfx.play("boss_down")
	super._die()
