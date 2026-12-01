class_name Friend
extends Node3D
## なかま（赤血球・白血球・ぜんだまきん・いのかべの細胞）。さわると おうえんできる。
## wbc は おうえんすると 近くの敵に たいあたりして たたかってくれる。
## rbc は 道（path）に そって ながれる。立てた 円盤で、おうえん まで 顔を カメラへ むけ（よこ 0.18 rad ほど ゆれる。
## 円盤を ねかせる 回転は しない ので 線の ように 細く 見えない）、おうえんの あとは 前を むいて さんそを 4 つ はこぶ。
## ゆかに まるい かげ（うろうろ 動く なかまと 同じ）。
## モデルに FaceTired（こまった 顔）が あれば おうえん まで 出し、おうえんの あとは MouthHappy。どちらかが 出て いる あいだは
## MouthRest（ふだんの 口）を かくす。GLB を 見せる だけの 道具は FaceTired を かくした ふだんの 顔（ModelLib.instance）。
## うごかない なかま（move が "static"。い（胃）の かべの さいぼう）は かべの 一部：ゆかに 立ち（モデルの いちばん 下を
## ゆかより SINK m 下に。上下に ゆれない）、下を 中心に ゆっくり いきを して、いつも ミクロごうの ほうを むく。
## 足もとに かげ。中に 小さい 当たり（FriendSolid）が あって、船は つきぬけずに まわりを すべる。
## モデルに MouthHappy（ひらいた 口）が あれば、おうえんされる まで かくす（FaceBefore が あれば、おうえんで かくす）。おうえんの あとは ときどき うれしそうに はずむ。
## うろうろ 動く なかま（move が "wander"。ぜんだまきん・白血球）は ゆかから 浮いて ゆれる：足もとに まるい かげ
## （浮いた 高さで 小さく なる）。おうえんの ふくらみは モデルの いちばん 下を 中心に する（ゆかに めりこまない）。

signal cheered(friend: Friend)

const TouchRelay := preload("res://src/entities/touch_relay.gd")

const CONFIG := {
	"wallcell": {"radius": 0.9, "move": "static"},
	"zendama": {"radius": 0.7, "move": "wander"},
	"rbc": {"radius": 0.8, "move": "flow"},
	"wbc": {"radius": 0.9, "move": "wander"},
}

## うごかない なかま：モデルの いちばん 下を ゆかより この m 下に（ふちが 浮いて 見えない）
const SINK := 0.05
const BREATH := 0.025          # いきの ふくらみ（たての 割合）
const BREATH_SEC := 2.8
const TURN_RATE := 2.2         # ミクロごうの ほうへ むく はやさ（1/秒）
const HOP_EVERY := 2.4         # おうえんの あと、この 秒ごとに うれしそうに はずむ
## せっけっきゅう：むきを かえる はやさ（1/秒）、カメラを むく ときの 上むきの 角の はば（rad）、よこの ゆれ（rad）
const RBC_TURN := 3.0
const RBC_PITCH := Vector2(-0.45, 0.6)
## まっすぐ カメラを むくと ただの 丸に 見える（へこみと ふちの 厚さが 見えない）。表情シートと 雰囲気画の ように ななめに：
## よこに RBC_OBLIQUE.x（左右は なかまごとに きまる）、上むきを カメラより RBC_OBLIQUE.y だけ 下げる（上の ふちの 厚さが 見える）。
## 顔の 面と カメラの 向きの ちがいは 約 35°（顔は cos 35° ＝ 0.8 の はばで 見える）
const RBC_OBLIQUE := Vector2(0.45, 0.4)
const RBC_SWAY := 0.18
## おうえんした せっけっきゅうは 前を むき、すこし 前へ たおれる（うしろ上の カメラに へこんだ 背中と さんそが 見える）
const RBC_CHEER_PITCH := -0.3
## おうえんの あと RBC_THANKS 秒は 船の RBC_LEAD m 先（道に そって）に いて、うれしい 顔を カメラへ むける（船が ↑ で
## 来ても おいつかれない：船の はやさ ＋ 足りない きょり × RBC_LEAD_GAIN。ながれ（2 ＋ ながれ × 0.9）より おそく しない）。
## それから RBC_DASH_IN 秒で RBC_DASH だけ はやく なり、前を むいて さんそを もって いそいで 先へ（↑ を おした 船 13 m/秒 より
## はやい。船の そばに のこって カメラの 前を ふさがない）。道の おわりで きえる（はじめに もどして うしろから カメラの 前を とおらない）
const RBC_DASH := 14.0
const RBC_THANKS := 1.2
const RBC_DASH_IN := 0.6
const RBC_LEAD := 6.0
const RBC_LEAD_GAIN := 2.5
## さんそは カメラから この m より 遠いと 出さない（きりの 色と まざって うすい むらさきの 丸（あわ）に 見える）
const OXYGEN_FAR := 20.0
## さんその つぶ（rbc_oxygen.png：円盤の 上の 弧に 4 つ。角度は 円盤の 中心から、半径・大きさは m）
## ながれる なかまの かげ：円盤の 半径に かける 数と、ゆかからの 浮き（m）。まるい くだの ゆかに 平らな 板を 置くので、
## 大きく 低いと 板の はしが ゆかに もぐり、かたい ふちの 四角に 見えた
const FLOW_SHADOW := 0.64
const FLOW_SHADOW_LIFT := 0.1
const OXYGEN_ANGLES := [32.0, 64.0, 116.0, 148.0]
const OXYGEN_RING := 0.86
const OXYGEN_R := 0.14
const OXYGEN_COLOR := Color("#83D4DA")
const OXYGEN_GLOW := Color(0.3, 0.6, 1.0)
## 当たり（FriendSolid）の 層。船（player.gd）だけが 見る。ゆかの レイ（1）・てき（1|4）・たま・カメラは 見ない
const SOLID_LAYER := 128

var kind := "zendama"
var radius := 0.7
var move_kind := "static"
var level: Node = null
var home := Vector3.ZERO
var is_cheered := false
var model: Node3D
var area: Area3D
var attack_mode := false
var _vel := Vector3.ZERO
var _wander_target := Vector3.ZERO
var _wander_t := 0.0
var _bob := 0.0
var _attack_cd := 0.0
## たたかう あいだ 顔を むける 先（いちばん 近い てきへの 水平の 向き。てきが いなければ ゼロ）
var attack_look := Vector3.ZERO
var _path_t := 0.0
var _oxygen: Node3D
var _rbc_side := 0.0
var _cheer_t := 0.0
## うごかない なかまの 台（モデルの 親。原点 ＝ モデルの いちばん 下。いき・はずみ・ふくらみは この 台を のばす）
var stand: Node3D
var happy_mouth: Node3D
var tired_face: Node3D
var rest_mouth: Node3D
var solid: StaticBody3D
var _shadow: MeshInstance3D
var _model_box := AABB()
var _floor_y := NAN
var _floor_point := Vector3.ZERO
var _floor_normal := Vector3.UP
var _t := 0.0
var _swell := 1.0
var _hop_t := 0.0


static func create(k: String) -> Friend:
	var f := Friend.new()
	f.kind = k
	return f


func _ready() -> void:
	var c: Dictionary = CONFIG.get(kind, CONFIG["zendama"])
	radius = c["radius"]
	move_kind = c["move"]
	model = ModelLib.character(kind, radius)
	if move_kind == "static":
		stand = Node3D.new()
		stand.name = "Stand"
		add_child(stand)
		stand.add_child(model)
		_model_box = ModelLib._aabb(model)
		model.position = Vector3(0.0, -_model_box.position.y * model.scale.y, 0.0)
		_shadow = HoverBody.make_shadow(_footprint() * 1.3)   # 足もとから すこし 外へ はみ出す かげ
		_shadow.visible = false
		add_child(_shadow)
		_make_solid()
		_face(_start_target(), 1.0)
	else:
		add_child(model)
		_model_box = ModelLib._aabb(model)
		if move_kind == "wander" or move_kind == "flow":
			# ながれる なかま（立てた 円盤）は 足もとの はばが うすいので、円盤の 半径の FLOW_SHADOW 倍の かげ（まるい くだの ゆかに
			# 板が もぐらない 大きさ。かげの 板は 半径の 3 倍の 四角で、見えるのは まん中の 丸）
			var fr := _footprint() * 1.3 if move_kind == "wander" else maxf(_model_box.size.x, _model_box.size.z) * 0.5 * FLOW_SHADOW
			_shadow = HoverBody.make_shadow(fr)
			_shadow.visible = false
			add_child(_shadow)
	if move_kind == "wander":
		near_mats = near_fade(model, NEAR_FADE_MIN, NEAR_FADE_MAX)
	find_happy_mouth()
	area = TouchRelay.new()
	area.collision_layer = 16   # trigger(5)
	area.collision_mask = 0
	area.monitoring = false
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = radius + 0.5
	cs.shape = s
	area.add_child(cs)
	add_child(area)
	add_to_group("friend")
	home = global_position
	_bob = randf() * TAU
	_pick_wander()


## カメラの すぐ 近くを とおる うろうろ なかまは、近い ところを あみめで ぬく（材質の 距離フェード。画素ごとに カメラからの
## きょりで ぬく：NEAR_FADE_MIN m より 近い 画素は 見えず、NEAR_FADE_MAX m で ぜんぶ 見える）。前は しょうちょうの
## ぜんだまきんが カメラの よこを とおって、顔と 目が 画面の 左 3 ぶんの 1 を うめた。船の まわり（カメラから 4 m より 先）は
## かわらない。visibility_range の フェードは この 描画方式では きかない（CLAUDE.md）
const NEAR_FADE_MIN := 1.0
const NEAR_FADE_MAX := 2.8
var near_mats: Array[BaseMaterial3D] = []


## m の 下の メッシュの 材質（BaseMaterial3D だけ）を この なかま 用に 写して、距離フェード（画素の あみめ）を つける。
## 写した 材質を 返す（あとで きょりを かえる：deliver_zone.gd）。GLB の 材質は ほかの なかまと 共有なので 写す
static func near_fade(m: Node, near_min: float, near_max: float) -> Array[BaseMaterial3D]:
	var out: Array[BaseMaterial3D] = []
	var stack: Array[Node] = [m]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if mi.material_override != null:
			var bo := mi.material_override as BaseMaterial3D
			if bo != null:
				var d := bo.duplicate() as BaseMaterial3D
				mi.material_override = d
				out.append(d)
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as BaseMaterial3D
			if src == null:
				continue
			var dm := src.duplicate() as BaseMaterial3D
			mi.set_surface_override_material(i, dm)
			out.append(dm)
	for mat in out:
		mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		mat.distance_fade_min_distance = near_min
		mat.distance_fade_max_distance = near_max
	return out


static func set_near_fade(mats: Array[BaseMaterial3D], near_min: float, near_max: float) -> void:
	for mat in mats:
		mat.distance_fade_min_distance = near_min
		mat.distance_fade_max_distance = near_max


## 顔の ノード（GLB に あっても なくても よい）を さがして、いまの ようすの 顔に する（テストは 代わりの ノードを 足して よびなおす）
func find_happy_mouth() -> void:
	happy_mouth = model.find_child("MouthHappy", true, false) as Node3D
	tired_face = model.find_child("FaceTired", true, false) as Node3D
	rest_mouth = model.find_child("MouthRest", true, false) as Node3D
	show_face(model, is_cheered, true)


## 顔を 切りかえる（どの ノードも 無くて よい）：
##   MouthHappy  おうえんの あとの 顔
##   FaceBefore  おうえん までの 顔ぜんたい（はっけっきゅうの ふだんの 目と 口）
##   FaceTired   おうえん までの こまった 顔（せっけっきゅう）。ゲームの なかま（in_play）だけが 出す
##   MouthRest   ふだんの 口。FaceTired か MouthHappy が 出て いる あいだは かくす
##   FaceRest    てきの ふだんの 顔（ウイルスだいおうの いたずら顔）。hurt の あいだは かくす
##   FaceHurt    てきの びっくり 顔（だいおうの ふたが ひらいて いる あいだ・やられた とき。boss.gd が hurt で よぶ）
## GLB を 見せる だけの 道具は show_face(m, false)：ふだんの 顔（ModelLib.rest_face）。うれしい 顔を 見せる ときは show_face(m, true)
static func show_face(m: Node, cheered: bool, in_play := false, hurt := false) -> void:
	var face_rest := m.find_child("FaceRest", true, false) as Node3D
	var face_hurt := m.find_child("FaceHurt", true, false) as Node3D
	if face_hurt:
		face_hurt.visible = hurt
	if face_rest:
		face_rest.visible = not (hurt and face_hurt != null)
	var happy := m.find_child("MouthHappy", true, false) as Node3D
	var before := m.find_child("FaceBefore", true, false) as Node3D
	var tired := m.find_child("FaceTired", true, false) as Node3D
	var rest := m.find_child("MouthRest", true, false) as Node3D
	if happy:
		happy.visible = cheered
	if before:
		before.visible = not cheered
	if tired:
		tired.visible = in_play and not cheered
	if rest:
		rest.visible = not ((tired != null and tired.visible) or (happy != null and cheered))


## 足もとの はば（m。モデルの よこと おくゆきの 小さい ほうの 半分）
func _footprint() -> float:
	return maxf(minf(_model_box.size.x, _model_box.size.z) * 0.5 * model.scale.x, 0.2)


## 中の 当たり：たての 円柱。モデルより ほそく（足もとの はばの 0.85 倍）、上は 船が のりこえない 高さまで。
## ゆかに おく までは うごかさない（_settle() が 高さを 合わせる）
func _make_solid() -> void:
	solid = StaticBody3D.new()
	solid.name = "FriendSolid"
	solid.collision_layer = SOLID_LAYER
	solid.collision_mask = 0
	solid.add_to_group("friend_solid")
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = _footprint() * 0.85
	cy.height = _model_box.size.y * model.scale.y + 1.2
	cs.shape = cy
	solid.add_child(cs)
	solid.top_level = true
	add_child(solid)
	solid.global_position = global_position


## 中の 当たりの 半径（テストが 見る）
func solid_radius() -> float:
	if solid == null:
		return 0.0
	return ((solid.get_child(0) as CollisionShape3D).shape as CylinderShape3D).radius


## はじめに むく ところ：ミクロごうの スタート（まだ 船が いない ので マーカーから）
func _start_target() -> Vector3:
	if level and level.has_method("player_start"):
		return level.player_start()
	return global_position + Vector3.FORWARD


## 台を target の ほうへ むける（よこの 回転だけ）。k ＝ どれだけ よせるか（1 で ぴったり）
func _face(target: Vector3, k: float) -> void:
	var to := target - global_position
	to.y = 0.0
	if to.length() < 0.2:
		return
	stand.rotation.y = lerp_angle(stand.rotation.y, HoverBody.yaw_for(to.normalized()), k)


## ゆかを さがす（足もとの まん中と まわり 8 か所。いちばん ひくい 所に 合わせるが、まん中より 0.08 m 下まで）。
## 物理の 空間は さいしょの フレームでは まだ 空の ことが あるので、見つかる まで 毎フレーム さがす
func _find_floor() -> void:
	var space := get_world_3d().direct_space_state
	var c := global_position
	var center := NAN
	var low := INF
	var r := _footprint() * 0.7
	for k in 9:
		var o := Vector3.ZERO if k == 0 else Vector3(cos(TAU * k / 8.0), 0.0, sin(TAU * k / 8.0)) * r
		var q := PhysicsRayQueryParameters3D.create(c + o + Vector3.UP * 4.0, c + o + Vector3.DOWN * 16.0, 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit["normal"].y < 0.35:
			continue
		if k == 0:
			center = hit["position"].y
			_floor_point = hit["position"]
			_floor_normal = hit["normal"]
		low = minf(low, hit["position"].y)
	if is_nan(center):
		return
	_floor_y = clampf(low, center - 0.08, center)
	solid.global_position = Vector3(c.x, _floor_y - SINK + (solid.get_child(0).shape as CylinderShape3D).height * 0.5, c.z)
	_shadow.visible = true
	HoverBody.place_shadow(_shadow, _floor_point, _floor_normal, 1.0, 0.03)


## うごかない なかまの 見た目：ゆかに 立って、いき・むき・はずみ
func _static_step(delta: float) -> void:
	_t += delta
	if is_nan(_floor_y):
		_find_floor()
	if not is_nan(_floor_y):
		stand.position.y = _floor_y - SINK - global_position.y
	var p := _player()
	if p:
		_face(p.global_position, minf(1.0, TURN_RATE * delta))
	# いき：下を 中心に ほんの すこし のびちぢみ（よこは たての 半分だけ はんたいに）
	var b := sin(_t * TAU / BREATH_SEC) * BREATH
	var sy := 1.0 + b
	var sxz := 1.0 - b * 0.5
	var wiggle := 0.0
	if is_cheered:
		# おうえんの あと：ときどき ぴょこんと のびて、くるっと からだを ふる（ゆかからは はなれない）
		# （さいしょは おうえんの ふくらみが おわって から）
		_hop_t += delta
		var ph := _hop_t - 0.6
		var u := fmod(ph, HOP_EVERY) / 0.7 if ph > 0.0 else 1.0
		if u < 0.25:
			var sq := sin(u / 0.25 * PI)     # ちぢむ
			sy -= 0.1 * sq
			sxz += 0.05 * sq
		elif u < 1.0:
			var st := sin((u - 0.25) / 0.75 * PI)   # のびる
			sy += 0.16 * st
			sxz -= 0.06 * st
			wiggle = sin((u - 0.25) / 0.75 * TAU) * 0.3
	stand.scale = Vector3(sxz, sy, sxz) * _swell
	model.rotation.y = wiggle


func _player() -> Node3D:
	if not is_inside_tree():
		return null
	# 毎フレーム 呼ぶので、場面が 知って いる 船を そのまま 使う（グループを さがすと 毎回 配列を 作る）
	if level != null:
		var lp = level.get("player")
		if lp != null and is_instance_valid(lp):
			return lp
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] if ps.size() > 0 else null


func _pick_wander() -> void:
	var a := randf() * TAU
	var r := randf_range(1.5, 5.0)
	_wander_target = home + Vector3(cos(a) * r, 0, sin(a) * r)
	_wander_t = randf_range(2.0, 4.0)


func _physics_process(delta: float) -> void:
	_bob += delta * 2.5
	var move := Vector3.ZERO
	match move_kind:
		"wander":
			if attack_mode:
				move = _attack_step(delta)
			elif kind == "wbc" and _boss_wants_help(delta):
				move = _help_step()
			else:
				_wander_t -= delta
				var to := _wander_target - global_position
				to.y = 0.0
				if _wander_t <= 0.0 or to.length() < 0.5:
					_pick_wander()
				else:
					move = to.normalized() * 2.0
		"flow":
			var dir := Vector3.FORWARD
			var sp := 2.0
			if level and level.has_method("path_direction_at"):
				dir = level.path_direction_at(global_position)
				sp = 2.0 + float(level.get("flow_speed")) * (0.9 if is_cheered else 0.5)
				if is_cheered and kind == "rbc":
					sp = _rbc_cheered_speed(dir, sp)
			move = dir * sp
			_path_t += delta
	if move_kind == "static":
		_stick_to_floor(delta)
		_static_step(delta)
		return
	if is_cheered and kind == "rbc" and move_kind == "flow":
		_vel = move   # おうえんした せっけっきゅうは すぐ はやさを 合わせる（ゆっくり 加速すると ↑ の 船に おいつかれて 重なる）
	else:
		_vel = _vel.move_toward(move, 8.0 * delta)
	global_position += _vel * delta
	_stick_to_floor(delta)
	if move_kind == "flow" and level and level.has_method("path_is_end") and level.path_is_end(global_position):
		if is_cheered and kind == "rbc":
			# しんぞうへ とどけた：きえる
			visible = false
			set_physics_process(false)
			return
		global_position = level.path_start_position() + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
	# ふくらみ（cheer() の scale）は 下を 中心に：ふくらんだ ぶん 上へ ずらす
	var swell_lift := 0.0
	if move_kind == "wander":
		model.scale = Vector3.ONE * _swell
		swell_lift = (_swell - 1.0) * -_model_box.position.y
	model.position.y = sin(_bob) * 0.15 + (0.1 if is_cheered else 0.0) + swell_lift
	if _shadow:
		_place_wander_shadow()
	if kind == "rbc":
		_rbc_turn(delta)
	else:
		# たたかう あいだは てきに 顔を むけた まま（たたいた あとの はねかえりで うしろを 見せない）
		var look := attack_look if attack_mode and attack_look.length() > 0.1 else (_vel if _vel.length() > 0.3 else Vector3.ZERO)
		if look != Vector3.ZERO:
			model.rotation.y = lerp_angle(model.rotation.y, HoverBody.yaw_for(look.normalized()), minf(1.0, 5.0 * delta))
	if _oxygen:
		bob_oxygen(_oxygen, _bob)
		var oc := get_viewport().get_camera_3d()
		_oxygen.visible = oc == null or oc.global_position.distance_to(global_position) < OXYGEN_FAR


## おうえんした せっけっきゅうの はやさ（道に そって。base ＝ 2 ＋ ながれ × 0.9）：RBC_THANKS 秒は 船の RBC_LEAD m 先に いて、
## それから RBC_DASH_IN 秒で RBC_DASH を たす
func _rbc_cheered_speed(dir: Vector3, base: float) -> float:
	var sp := base
	var p = level.get("player")
	var path = level.get("path")
	if _cheer_t < RBC_THANKS + RBC_DASH_IN and p != null and is_instance_valid(p) and path != null and path.is_valid():
		var gap: float = path.progress_at(global_position) - path.progress_at(p.global_position)
		var ship_v := maxf(0.0, (p.velocity as Vector3).dot(dir))
		sp = maxf(sp, ship_v + clampf((RBC_LEAD - gap) * RBC_LEAD_GAIN, -3.0, 8.0))
	return sp + RBC_DASH * smoothstep(RBC_THANKS, RBC_THANKS + RBC_DASH_IN, _cheer_t)


## おうえんの すぐ あと（うれしい 顔を 見せて いる あいだ）：船の 矢印を 出さない（矢印が 顔に かぶさる。player.gd）
func holds_arrow() -> bool:
	return kind == "rbc" and is_cheered and visible and _cheer_t < RBC_THANKS + RBC_DASH_IN


## せっけっきゅうの むき：おうえん まで カメラを むく（顔と へこみが 見える。上むきは RBC_PITCH の はば）。
## おうえんの あとは RBC_THANKS 秒 うれしい 顔を カメラへ むけた まま 先へ いそぎ、それから すすむ 向きを むいて すこし 前へ たおれる。円盤の 面の 中で よこに ゆれる（rotation.z。ねかせない）
func _rbc_turn(delta: float) -> void:
	var want := Vector3.ZERO
	var pitch := 0.0
	var off := 0.0
	if _rbc_side == 0.0:
		_rbc_side = 1.0 if (int(floor(home.x * 7.0 + home.z * 3.0)) & 1) == 0 else -1.0
	if is_cheered:
		_cheer_t += delta
	if is_cheered and _cheer_t > RBC_THANKS:
		want = Vector3(_vel.x, 0.0, _vel.z)
		pitch = RBC_CHEER_PITCH
	else:
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		if cam:
			var to := cam.global_position - global_position
			want = Vector3(to.x, 0.0, to.z)
			pitch = clampf(atan2(to.y, want.length()) - RBC_OBLIQUE.y, RBC_PITCH.x, RBC_PITCH.y)
			off = _rbc_side * RBC_OBLIQUE.x
		else:
			want = -Vector3(_vel.x, 0.0, _vel.z)
	var k := minf(1.0, RBC_TURN * (2.0 if is_cheered else 1.0) * delta)   # おうえんの あとは いそいで ふりむく
	if want.length() > 0.2:
		model.rotation.y = lerp_angle(model.rotation.y, HoverBody.yaw_for(want.normalized()) + off, k)
	model.rotation.x = lerpf(model.rotation.x, pitch + sin(_bob * 0.5) * 0.06, k)
	model.rotation.z = sin(_bob * 0.7) * RBC_SWAY


## せっけっきゅうの 前（顔の 向き。モデルの −Z）とカメラへの 向きの 内積（1 ＝ まっすぐ こちら。テストが 見る）
func face_dot_to(p: Vector3) -> float:
	var fw := -model.global_transform.basis.z.normalized()
	return fw.dot((p - model.global_position).normalized())


## さんその つぶ 4 つ（rbc_oxygen.png）：円盤の 面（モデルの XY）の 上の 弧に ならぶ。モデルの 子に すると 円盤と いっしょに むく。
## 色は spec の #83D4DA、光は 前の つぶと 同じ（ModelLib.flat_material の 1.2）。けっかんの ブルームで やわらかく 光る
static func make_oxygen() -> Node3D:
	var root := Node3D.new()
	root.name = "Oxygen"
	var mat := ModelLib.flat_material(OXYGEN_COLOR, OXYGEN_GLOW)
	mat.roughness = 1.0
	for i in OXYGEN_ANGLES.size():
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = OXYGEN_R
		sm.height = OXYGEN_R * 2.0
		sm.radial_segments = 16
		sm.rings = 8
		mi.mesh = sm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := deg_to_rad(OXYGEN_ANGLES[i])
		mi.position = Vector3(cos(a), sin(a), 0.0) * OXYGEN_RING
		root.add_child(mi)
	return root


## さんその つぶを 弧の 上で すこし ゆらす（1 つずつ ずらして。t は 秒の かわりの 位相）
static func bob_oxygen(root: Node3D, t: float) -> void:
	for i in root.get_child_count():
		var a := deg_to_rad(OXYGEN_ANGLES[i])
		var r := OXYGEN_RING + sin(t * 1.3 + i * 1.7) * 0.04
		(root.get_child(i) as Node3D).position = Vector3(cos(a) * r, sin(a) * r, sin(t * 0.9 + i) * 0.03)


func _stick_to_floor(_delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 4.0, global_position + Vector3.DOWN * 16.0, 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var ty: float = hit["position"].y + 0.9 + radius * 0.3
		global_position.y = lerpf(global_position.y, ty, 0.2)


## うろうろ 動く なかまの かげ：真下の ゆかに 置き、体の 下が ゆかから はなれる ほど 小さく うすく（船の かげと 同じ 式）
func _place_wander_shadow() -> void:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 2.0, global_position + Vector3.DOWN * 16.0, 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty() or hit["normal"].y < 0.35:
		_shadow.visible = false
		return
	var bottom: float = global_position.y + model.position.y + _model_box.position.y * model.scale.y
	var h := clampf(bottom - float(hit["position"].y), 0.0, 4.0)
	_shadow.visible = true
	# 高く 浮いた とき（ゆかの 小さい じゅうもうの 上など）に 大きさが 負に ならない ように 下を 止める
	HoverBody.place_shadow(_shadow, hit["position"], hit["normal"], clampf(1.0 - h * 0.6, 0.35, 1.0), FLOW_SHADOW_LIFT if move_kind == "flow" else 0.03)


## たすけ（boss.gd の wants_help）：たたかいが ながく なっても おうえん されて いない はっけっきゅうは、船の そばへ やって くる
## （さわると おうえん）。だいおうは 0.5 秒ごとに さがす
const HELP_SPEED := 4.0
var _help_boss: Node = null
var _help_look := 0.0
func _boss_wants_help(delta: float) -> bool:
	_help_look -= delta
	if _help_look <= 0.0:
		_help_look = 0.5
		_help_boss = null
		for e in get_tree().get_nodes_in_group("enemy"):
			if e.has_method("wants_help") and e.get("alive"):
				_help_boss = e
				break
	return _help_boss != null and is_instance_valid(_help_boss) and _help_boss.wants_help()


func _help_step() -> Vector3:
	var p := _player()
	if p == null:
		return Vector3.ZERO
	var to := p.global_position - global_position
	to.y = 0.0
	if to.length() < 0.8:
		return Vector3.ZERO
	return to.normalized() * HELP_SPEED


func _attack_step(delta: float) -> Vector3:
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	attack_look = Vector3.ZERO
	var best: Node3D = null
	var bd := 26.0
	for e in get_tree().get_nodes_in_group("enemy"):
		if not (e is Node3D) or not e.get("alive"):
			continue
		var d: float = e.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = e
	if best == null:
		return Vector3.ZERO
	var to := best.global_position - global_position
	to.y = 0.0
	attack_look = to
	var reach: float = 1.6 + float(best.get("radius"))
	if to.length() < reach:
		if _attack_cd > 0.0 and best.has_method("take_ram"):
			return _ram_aside(best)
		if _attack_cd <= 0.0:
			# ボスへの たいあたりは boss.gd の take_ram（とじて いても きく。数は RAM_DMG）
			var is_boss: bool = best.get("kind") == "boss_virus"
			_attack_cd = 3.0 if is_boss else 2.0
			if best.has_method("take_ram"):
				best.take_ram(global_position)   # だいおう：数は boss.gd の RAM_DMG
			else:
				best.take_hit(2, global_position)
			Sfx.play("ally_hit", 1.0, -6.0)
			_vel = -to.normalized() * 6.0
		return Vector3.ZERO
	return to.normalized() * 5.0


## だいおうに たいあたりして つぎを まつ あいだ、船から だいおうの まんなかを 見る 線の 上に いれば、よこへ どく
## （前は 船と だいおうの あいだに いて、ひらいた コアと ふたを ほとんど いつも かくした。記録 16 章）
const ASIDE_HALF := 2.4
func _ram_aside(boss: Node3D) -> Vector3:
	var p := _player()
	if p == null:
		return Vector3.ZERO
	var line := boss.global_position - p.global_position
	line.y = 0.0
	var me := global_position - p.global_position
	me.y = 0.0
	if line.length() < 0.1:
		return Vector3.ZERO
	var dir := line.normalized()
	var along := me.dot(dir)
	var side := me - dir * along
	if along < 0.0 or along > line.length() or side.length() > ASIDE_HALF:
		return Vector3.ZERO
	var out := side.normalized() if side.length() > 0.05 else dir.cross(Vector3.UP)
	return out * 4.0


func on_player_touch(_player: Node) -> void:
	cheer()


func cheer() -> void:
	if is_cheered:
		Sfx.play("cheer", 1.1, -6.0)
		_hearts()
		return
	is_cheered = true
	show_face(model, true, true)
	Sfx.play("cheer")
	_hearts()
	if kind == "wbc":
		attack_mode = true
	if kind == "rbc":
		_oxygen = make_oxygen()
		model.add_child(_oxygen)
	var t := create_tween()
	if stand:
		# 台（下が 中心）を ふくらませる：ゆかに めりこまない
		t.tween_property(self, "_swell", 1.3, 0.12)
		t.tween_property(self, "_swell", 1.0, 0.2)
	elif move_kind == "wander":
		# 大きさと 高さを 同じ コマで 合わせる（_physics_process。下を 中心に ふくらむ）
		t.tween_property(self, "_swell", 1.3, 0.12)
		t.tween_property(self, "_swell", 1.0, 0.2)
	else:
		t.tween_property(model, "scale", Vector3.ONE * 1.3, 0.12)
		t.tween_property(model, "scale", Vector3.ONE, 0.2)
	cheered.emit(self)


func _hearts() -> void:
	var p := GPUParticles3D.new()
	p.amount = 10
	p.one_shot = true
	p.explosiveness = 0.9
	p.lifetime = 1.0
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 40.0
	mat.initial_velocity_min = 2.0
	mat.initial_velocity_max = 3.5
	mat.gravity = Vector3(0, 1, 0)
	mat.scale_min = 0.15
	mat.scale_max = 0.3
	p.process_material = mat
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	p.draw_pass_1 = sm
	p.material_override = ModelLib.flat_material(Color(1.0, 0.4, 0.6), Color(1.0, 0.3, 0.5))
	# ながれる なかまの つぶは なかまと いっしょに 動かす（その 場に のこすと、すすむ 船の カメラの すぐ 前を とおって 大きな 丸に なる）
	p.local_coords = move_kind == "flow"
	add_child(p)
	p.position = Vector3(0, radius + 0.5, 0)
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)
