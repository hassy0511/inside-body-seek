class_name BloodStream
extends Node3D
## けっかんの ちの ながれ：げんきな せっけっきゅうが くだの 上の ほう（天井と よこの かべの 近く）を 船より はやく ながれて いく。
## Level が 作る（場所の "stream" が ある とき）。見た目だけ：当たり・グループ・ふれあいは なく、ゲームの 乱数も 使わない。
##   "stream": {"count": 12, "speed": [11.0, 14.0], "ahead": 22.0, "scale": 0.9}
##     count  せっけっきゅうの かず（いちどに 見えるのは この かずまで。12 より 多く しない）
##     speed  道に そって すすむ はやさ（m/秒。船は 何も しないと ながれ 4 m/秒、↑ で 13 m/秒。どちらでも おいこす）
##     ahead  船より この m 先で 見えなく なり、船の うしろへ もどる（きりの 中）
##     scale  大きさ（おうえんする せっけっきゅうは 1.0）
## おうえんする せっけっきゅう（friend.gd。ゆかの 近くの 船の 道で、こまった 顔で こちらを むく。さんそ なし）との ちがい：
##   ・高さ：よこの かべぞい（くだの 中心から ひだり 2.0〜2.6 m・70〜100°、みぎ 1.7〜2.1 m・100〜114°。みぎの 上は ミッションの 札の
##     うしろに なるので ひくめ）。真下の ゆかから 2.8 m いじょう 上で、船（ゆかから 約 1 m）には とどかない
##   ・ようす：さんその つぶを 4 つ もち、うれしい 顔で 前を むいて くるくる ゆれながら 船を おいこす
##   ・大きさ：0.9 倍
## さんその つぶは こさ OXYGEN_MIN_ALPHA より うすい とき（カメラの 近く・先の はし・かさなり）と、カメラから Friend.OXYGEN_FAR m より
## 遠い とき（きり）は 出さない（うすく なった 水色の 球は 赤の 上で うすい むらさきの すける 丸、つまり あわに 見える）。
## カメラの 近く（NEAR_FADE）と 先の はし・道の おわりの 手前（ゴールと かんばんの 前）では うすく して 消す（かんばんと 同じ。
## visibility_range は この 描画方式では フェードしない）。だいじな ものの 手前で かさなる ときも うすく する（COVER_ALPHA）。
## 毎コマ するのは：かず ぶんの 道の 位置さがし（path.sample）、見えて いる ものごとに だいじな もの（20 こ ほど）との
## 画面の 上の かさなりしらべ（unproject_position）、こさが かわった ときだけ マテリアルの アルファ。

const NEAR_FADE := Vector2(5.0, 8.0)    # カメラから この m で 0 → 1
const FAR_FADE := 6.0                    # ahead の この m 手前から うすく なる
const END_CLEAR := 24.0                  # 道の おわりの この m 手前から 先には 出さない（ゴール・かんばんを かくさない）
const BEHIND := 10.0                     # もどす ときは 船の この m うしろから（カメラの うしろ）
const MAX_COUNT := 12
## くだの 断面の どこを ながれるか：中心からの きょり（m）と、真上からの 角度（度。左右 どちらか）。
## よこの かべぞいの 中くらいの 高さ（雰囲気画の せっけっきゅうの 位置。真上は カメラの 画面の 外に なりやすい）
## ゲームの カメラは 船の うしろで ひくく、くだの 中心の 高さは 画面の 上の 3 わり（ミッションの 札の 高さ）に なる。
## ひだりは 札の ない がわなので ひろく（中心から 2.0〜2.6 m、真上から 70〜100°）、みぎは 札の 下に 見える ひくめ（1.7〜2.1 m、100〜114°）
const RING_LEFT := Vector2(2.0, 2.6)
const ANGLE_LEFT := Vector2(70.0, 100.0)
const RING_RIGHT := Vector2(1.7, 2.1)
const ANGLE_RIGHT := Vector2(100.0, 114.0)
const OXYGEN_MIN_ALPHA := 0.9
const SEED := 20261130
## だいじな もの（船・おうえんする せっけっきゅう・コレステロール・ハート・かんばん・ゴール）の 手前で 画面の 上で かさなったら、
## この こさまで うすく する（KEEP_FAR m より 先の ものは きりで 見えないので 見ない）
const COVER_ALPHA := 0.2
const COVER_RATE := 8.0
const KEEP_FAR := 50.0

var level: Node = null
var cfg: Dictionary = {}
var cells: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _ahead := 22.0
var _keep: Array = []


func setup(lvl: Node, c: Dictionary) -> void:
	level = lvl
	cfg = c


## 場所の "stream" が あって 道が ある とき だけ
static func wanted(stage: Dictionary, has_path: bool) -> bool:
	return has_path and stage.get("stream") is Dictionary and int(stage["stream"].get("count", 0)) > 0


func _ready() -> void:
	name = "BloodStream"
	_rng.seed = SEED
	_ahead = float(cfg.get("ahead", 22.0))
	var n := clampi(int(cfg.get("count", 10)), 0, MAX_COUNT)
	var sp: Array = cfg.get("speed", [14.0, 17.0])
	var sc := float(cfg.get("scale", 0.9))
	var ps := _player_progress()
	for i in n:
		var m := ModelLib.character("rbc", 0.7)
		Friend.show_face(m, true)   # うれしい 顔
		var root := Node3D.new()
		root.name = "StreamCell%d" % i
		add_child(root)
		root.add_child(m)
		m.scale = Vector3.ONE * sc
		var ox := Friend.make_oxygen()
		m.add_child(ox)
		var mats := _own_materials(root)
		var c := {
			"node": root, "model": m, "oxygen": ox, "mats": mats, "alpha": -1.0,
			"s": ps + lerpf(6.0, _ahead, (i + _rng.randf()) / float(n)),
			"v": _rng.randf_range(float(sp[0]), float(sp[1])),
			"ang": 0.0,
			"rho": 0.0,
			"yaw": _rng.randf_range(-0.6, 0.6),
			"spin": _rng.randf_range(0.5, 1.2) * (1.0 if _rng.randf() < 0.5 else -1.0),
			"ph": _rng.randf() * TAU,
			"cover": 1.0,
		}
		_pick_spot(c)
		cells.append(c)
		_place(c, 0.0)


## 1 つずつ べつの マテリアル（こさを 1 つずつ かえる）。GLB の マテリアルと さんその マテリアルを 写す
func _own_materials(root: Node) -> Array:
	var out: Array = []
	var seen := {}
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.material_override:
			if not seen.has(g.material_override):
				seen[g.material_override] = g.material_override.duplicate()
				out.append(seen[g.material_override])
			g.material_override = seen[g.material_override]
			continue
		for k in g.mesh.get_surface_count():
			var src := g.mesh.surface_get_material(k)
			if src == null:
				continue
			if not seen.has(src):
				seen[src] = src.duplicate()
				out.append(seen[src])
			g.set_surface_override_material(k, seen[src])
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


func _player_progress() -> float:
	var p = level.get("player") if level else null
	if p == null or not is_instance_valid(p):
		return 0.0
	return level.path.progress_at(p.global_position)


## かくしては いけない もの（はじめの コマで あつめる。Level の _ready の あと）
func _collect_keep() -> void:
	_keep.clear()
	for g in ["friend", "enemy", "pickup", "goal"]:
		for n in get_tree().get_nodes_in_group(g):
			if n is Node3D and level.is_ancestor_of(n):
				_keep.append(n)
	var p = level.get("player")
	if p:
		_keep.append(p)
	for sg in level.get("signs"):
		_keep.append(sg)


func _physics_process(delta: float) -> void:
	if level == null or not level.path.is_valid():
		return
	if _keep.is_empty():
		_collect_keep()
	var ps := _player_progress_cached()
	var total: float = level.path.total
	for c in cells:
		c["s"] = float(c["s"]) + float(c["v"]) * delta
		c["ph"] = float(c["ph"]) + delta
		var rel := float(c["s"]) - ps
		if rel > _ahead or float(c["s"]) > total - 2.0:
			_respawn(c, ps - BEHIND - _rng.randf() * 4.0)
		elif rel < -BEHIND - 6.0:
			# ↑ で 船が おいこした：先の きりの 中へ
			_respawn(c, ps + _ahead - _rng.randf() * 4.0)
		_place(c, delta)


## くだの 断面の 位置（ひだり か みぎ）を えらぶ
func _pick_spot(c: Dictionary) -> void:
	if _rng.randf() < 0.5:
		c["ang"] = deg_to_rad(_rng.randf_range(ANGLE_RIGHT.x, ANGLE_RIGHT.y))
		c["rho"] = _rng.randf_range(RING_RIGHT.x, RING_RIGHT.y)
	else:
		c["ang"] = -deg_to_rad(_rng.randf_range(ANGLE_LEFT.x, ANGLE_LEFT.y))
		c["rho"] = _rng.randf_range(RING_LEFT.x, RING_LEFT.y)


func _respawn(c: Dictionary, s: float) -> void:
	c["s"] = maxf(s, 0.0)
	_pick_spot(c)
	c["alpha"] = -1.0


func _place(c: Dictionary, _delta: float) -> void:
	var smp: Dictionary = level.path.sample(float(c["s"]))
	var d: Vector3 = smp["direction"]
	var flat := Vector3(d.x, 0.0, d.z).normalized()
	if flat.length() < 0.01:
		flat = Vector3.FORWARD
	var right := flat.cross(Vector3.UP)
	var ang := float(c["ang"]) + sin(float(c["ph"]) * 0.7) * 0.05
	var rho := float(c["rho"])
	var node: Node3D = c["node"]
	node.global_position = (smp["position"] as Vector3) + Vector3.UP * (rho * cos(ang)) + right * (rho * sin(ang))
	if c.has("pin"):
		node.global_position = c["pin"]   # テストが 置いた 位置（だいじな ものの 手前で うすく なるか）
	# 前を むいて（すこし ななめ）、円盤の 面の 中で くるくる。たてに ゆらゆら
	var m: Node3D = c["model"]
	var ph := float(c["ph"])
	m.rotation = Vector3(-0.25 + sin(ph * 1.1) * 0.25, HoverBody.yaw_for(flat) + float(c["yaw"]), ph * float(c["spin"]))
	Friend.bob_oxygen(c["oxygen"], ph * 2.5)
	_fade(c, _delta)


## だいじな ものの 手前で 画面の 上で かさなって いるか（その せっけっきゅうの 画面の 半径 ＋ 12 px）
func _covers(cam: Camera3D, node: Node3D) -> bool:
	var np := node.global_position
	if cam.is_position_behind(np):
		return false
	var cp := cam.global_position
	var dc := cp.distance_to(np)
	var sc := cam.unproject_position(np)
	var rad := (cam.unproject_position(np + cam.global_transform.basis.x * 0.7 * float(cfg.get("scale", 0.9))) - sc).length() + 12.0
	for k in _keep:
		if not is_instance_valid(k) or not (k as Node3D).is_visible_in_tree():
			continue
		var kp: Vector3 = (k as Node3D).global_position
		var dk := cp.distance_to(kp)
		if dk < dc or dk > KEEP_FAR or cam.is_position_behind(kp):
			continue
		if cam.unproject_position(kp).distance_to(sc) < rad:
			return true
	return false


func _fade(c: Dictionary, delta: float) -> void:
	var node: Node3D = c["node"]
	var cam := get_viewport().get_camera_3d()
	var a := 1.0
	if cam:
		a = smoothstep(NEAR_FADE.x, NEAR_FADE.y, cam.global_position.distance_to(node.global_position))
	var rel := float(c["s"]) - _player_progress_cached()
	a *= 1.0 - smoothstep(_ahead - FAR_FADE, _ahead, rel)
	a *= 1.0 - smoothstep(level.path.total - END_CLEAR - 6.0, level.path.total - END_CLEAR, float(c["s"]))
	var want := COVER_ALPHA if (cam and a > 0.0 and _covers(cam, node)) else 1.0
	c["cover"] = move_toward(float(c["cover"]), want, COVER_RATE * delta) if delta > 0.0 else want
	a *= float(c["cover"])
	a = snappedf(a, 0.02)
	(c["oxygen"] as Node3D).visible = a >= OXYGEN_MIN_ALPHA and (cam == null or cam.global_position.distance_to(node.global_position) < Friend.OXYGEN_FAR)
	if is_equal_approx(a, float(c["alpha"])):
		return
	c["alpha"] = a
	node.visible = a > 0.0
	for mat in c["mats"]:
		var sm := mat as BaseMaterial3D
		if sm == null:
			continue
		sm.albedo_color.a = a
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if a < 0.999 else BaseMaterial3D.TRANSPARENCY_DISABLED


var _pp_cache := 0.0
var _pp_frame := -1


func _player_progress_cached() -> float:
	var f := Engine.get_physics_frames()
	if f != _pp_frame:
		_pp_frame = f
		_pp_cache = _player_progress()
	return _pp_cache


## 見えて いる かず（こさ 0 より 大きい。テストが 見る）
func visible_count() -> int:
	var n := 0
	for c in cells:
		if (c["node"] as Node3D).visible:
			n += 1
	return n
