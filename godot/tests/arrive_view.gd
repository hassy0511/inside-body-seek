extends RefCounted
## しょくどうに ついた ときの 絵を はかる（steer_trace.gd の --arrive-log と smoke.gd の --pack=eso_game:arrive が 使う）。
## 見る もの：船が 水平か・画面での 大きさ・とびらの ふちや ゆかに かくれて いないか、バリアの わが まるごと 見えるか、
## ゴールの わが ゆかで 切れて いないか、ひらいた とびらが 画面に 入って いるか。
##
## かくれて いるかは「描かれる 面」で はかる：場所の GLB の 見えて いる メッシュ ぜんぶ（当たりの ない NC_ も。とびらの
## わ NC_Cardia は 当たりが ない）の 三角形を 世界の 座標で あつめ、当たるだけの 面（レイヤー OCC_LAYER）に して、カメラから
## 点への 線を ひく。場所の 面は うらを 描かない（cull_back）ので、線も おもて だけに 当たる（hit_back_faces = false）。

const OCC_LAYER := 1 << 19
const OCC_RADIUS := 30.0       # 船から この m までの 三角形だけ あつめる
const RING_PTS := 48


## 描かれる 面の 当たり（船の まわり OCC_RADIUS m）。作って から 物理の コマを 1 つ まつ こと。使いおわったら queue_free
static func make_occluder(lvl, center: Vector3) -> StaticBody3D:
	var faces := PackedVector3Array()
	var r2 := OCC_RADIUS * OCC_RADIUS
	var stack: Array = [lvl.env]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var xf := mi.global_transform
		var f := mi.mesh.get_faces()
		var i := 0
		while i + 2 < f.size():
			var a: Vector3 = xf * f[i]
			if a.distance_squared_to(center) < r2:
				faces.append(a)
				faces.append(xf * f[i + 1])
				faces.append(xf * f[i + 2])
			i += 3
	var body := StaticBody3D.new()
	body.name = "ArriveOccluder"
	body.collision_layer = OCC_LAYER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(faces)
	cs.shape = sh
	body.add_child(cs)
	lvl.add_child(body)
	body.global_transform = Transform3D.IDENTITY
	return body


## 点が カメラから 見えない（手前に 場所の 面の おもてが ある）か
static func hidden(space: PhysicsDirectSpaceState3D, cam_at: Vector3, p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(cam_at, p, OCC_LAYER)
	q.hit_back_faces = false
	var h := space.intersect_ray(q)
	return not h.is_empty() and (h["position"] as Vector3).distance_to(p) > 0.06


## 点の 列を 画面に うつして：{box, hidden（かくれた 割合）, off（画面の 外か カメラの うしろの 割合）, n}
static func points_view(pts: PackedVector3Array, cam: Camera3D, space: PhysicsDirectSpaceState3D, view: Rect2) -> Dictionary:
	var box := Rect2()
	var first := true
	var hid := 0
	var off := 0
	for p in pts:
		if cam.is_position_behind(p):
			off += 1
			continue
		var sp := cam.unproject_position(p)
		if not view.has_point(sp):
			off += 1
		box = Rect2(sp, Vector2.ZERO) if first else box.expand(sp)
		first = false
		if hidden(space, cam.global_position, p):
			hid += 1
	var n := maxi(pts.size(), 1)
	return {"box": box, "hidden": float(hid) / n, "off": float(off) / n, "n": pts.size()}


## 見えて いる メッシュの 頂点（世界。every こに 1 つ）
static func mesh_points(root: Node3D, every := 1) -> PackedVector3Array:
	var out := PackedVector3Array()
	var stack: Array = [root]
	var k := 0
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var xf := mi.global_transform
		for s in mi.mesh.get_surface_count():
			for v in (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				if k % every == 0:
					out.append(xf * v)
				k += 1
	return out


## わ（TorusMesh。じくは y）の まんなかの 円の 点（世界）
static func ring_points(ring: MeshInstance3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var tm := ring.mesh as TorusMesh
	if tm == null:
		return out
	var r := (tm.inner_radius + tm.outer_radius) * 0.5
	for i in RING_PTS:
		var a := TAU * i / float(RING_PTS)
		out.append(ring.global_transform * Vector3(cos(a) * r, 0.0, sin(a) * r))
	return out


## ついた 絵の 数。occ ＝ make_occluder() の 面（無ければ かくれは はからない：hidden は −1）
static func measure(lvl, occ: StaticBody3D = null) -> Dictionary:
	var out := {}
	var p: Player = lvl.player
	var peri = lvl.peristalsis
	var cam: Camera3D = lvl.get_viewport().get_camera_3d()
	if p == null or cam == null or peri == null:
		return out
	var view: Rect2 = lvl.get_viewport().get_visible_rect()
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	var pp: float = lvl.path.progress_at(p.global_position)
	var fwd: Vector3 = peri.carry_frame(pp)
	var right: Vector3 = peri._right_at(pp)
	out["prog"] = pp
	out["side"] = peri._side_of(p.global_position, pp)
	out["door_m"] = float(peri._cardia["prog"]) - pp if not peri._cardia.is_empty() else INF
	# ゆかからの 高さ（当たりの ある ゆか）
	var fq := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP * 2.0, p.global_position + Vector3.DOWN * 12.0, 1)
	fq.exclude = [p.get_rid()]
	var fh := space.intersect_ray(fq)
	out["floor_gap"] = p.global_position.y - (fh["position"] as Vector3).y if not fh.is_empty() else INF
	out["floor_tilt"] = rad_to_deg(acos(clampf((fh["normal"] as Vector3).y, -1.0, 1.0))) if not fh.is_empty() else INF
	# 船の かたむき：モデルの 上の むきと 世界の 上の あいだ（度）、前の むきと 道の むきの あいだ（度）
	var mb: Basis = p.model.global_basis.orthonormalized()
	out["tilt"] = rad_to_deg(acos(clampf(mb.y.dot(Vector3.UP), -1.0, 1.0)))
	var mf := -mb.z
	mf.y = 0.0
	out["yaw_off"] = rad_to_deg(mf.normalized().signed_angle_to(fwd, Vector3.UP)) if mf.length() > 0.01 else 0.0
	out["speed"] = p.velocity.length()
	# カメラ（船から 見て）
	var rel := cam.global_position - p.global_position
	out["cam_back"] = -rel.dot(fwd)
	out["cam_right"] = rel.dot(right)
	out["cam_up"] = rel.y
	out["cam_dist"] = rel.length()
	out["cam_pitch"] = rad_to_deg(asin(clampf(-cam.global_basis.z.y, -1.0, 1.0)))
	var cf := -cam.global_basis.z
	cf.y = 0.0
	out["cam_yaw_off"] = rad_to_deg(cf.normalized().signed_angle_to(fwd, Vector3.UP)) if cf.length() > 0.01 else 0.0
	# 道の 坂（度。下りが −）
	var pd: Vector3 = lvl.path.sample(pp)["direction"]
	out["slope"] = rad_to_deg(asin(clampf(pd.normalized().y, -1.0, 1.0)))
	# 船の 絵
	var ship_pts := mesh_points(p.model, 5)
	var sv := points_view(ship_pts, cam, space, view) if occ != null else {"box": _box(ship_pts, cam), "hidden": -1.0, "off": 0.0, "n": ship_pts.size()}
	out["ship"] = sv
	# バリアの わ
	var rings: Array = []
	var sb := p.get_node_or_null("BarrierRings")
	if sb != null:
		for c in sb.get_children():
			if c is MeshInstance3D and String(c.name).begins_with("Ring"):
				var rp := ring_points(c)
				var rvw: Dictionary = points_view(rp, cam, space, view) if occ != null else {"box": _box(rp, cam), "hidden": -1.0, "off": 0.0, "n": rp.size()}
				# 描かれて いる こさ（見えない わは 0）
				var rm := (c as MeshInstance3D).material_override as StandardMaterial3D
				rvw["alpha"] = (rm.albedo_color.a if rm != null else 1.0) if (c as MeshInstance3D).is_visible_in_tree() else 0.0
				rings.append(rvw)
		out["ring_open"] = sb.openness() if sb.has_method("openness") else 1.0
	out["rings"] = rings
	# ゴールの わ
	var gl = lvl.goal
	if gl != null and is_instance_valid(gl) and gl.ring_shown():
		var rg: MeshInstance3D = gl.get("_ring")
		if rg != null and rg.is_visible_in_tree() and rg.scale.length() > 0.05:
			var gp := ring_points(rg)
			out["goal"] = points_view(gp, cam, space, view) if occ != null else {"box": _box(gp, cam), "hidden": -1.0, "off": 0.0, "n": gp.size()}
			out["goal_r"] = gl.ring_radius()
	# とびら：あなの ふち（NC_Cardia の わの 内がわの 円）
	if not peri._cardia.is_empty():
		var door := door_points(peri)
		var dv := {"box": _box(door, cam), "off": 0.0}
		var offn := 0
		for d in door:
			if cam.is_position_behind(d) or not view.has_point(cam.unproject_position(d)):
				offn += 1
		dv["off"] = float(offn) / maxi(door.size(), 1)
		out["door"] = dv
	return out


## とびらの あなの ふちの 点（NC_Cardia の わの 内がわ。いまの ひらき）
static func door_points(peri) -> PackedVector3Array:
	var out := PackedVector3Array()
	var c: Dictionary = peri._cardia
	if c.is_empty() or not c.has("inner"):
		return out
	var n: Node3D = c["node"]
	var t: Vector3 = c["t"]
	var u: Vector3 = c["u"]
	var w := t.cross(u)
	var k := float(c.get("k", 1.0))
	var inner: Array = c["inner"]
	for s in inner.size():
		if inner[s] == INF:
			continue
		var a := (float(s) + 0.5) / inner.size() * TAU
		out.append(n.global_position + (u * cos(a) + w * sin(a)) * float(inner[s]) * k)
	return out


static func _box(pts: PackedVector3Array, cam: Camera3D) -> Rect2:
	var box := Rect2()
	var first := true
	for p in pts:
		if cam.is_position_behind(p):
			continue
		var sp := cam.unproject_position(p)
		box = Rect2(sp, Vector2.ZERO) if first else box.expand(sp)
		first = false
	return box


static func _r(r: Rect2) -> String:
	return "%d,%d %dx%d" % [r.position.x, r.position.y, r.size.x, r.size.y]


## 1 行（--arrive-log）
static func line(m: Dictionary) -> String:
	if m.is_empty():
		return "-"
	var s := "m=%.1f door=%.2f side=%.2f gap=%.2f ftilt=%.0f tilt=%.1f yaw=%.0f v=%.2f | cam back=%.2f right=%.2f up=%.2f dist=%.2f pitch=%.1f yaw=%.0f slope=%.0f" % [
		m["prog"], m["door_m"], m["side"], m["floor_gap"], m["floor_tilt"], m["tilt"], m["yaw_off"], m["speed"],
		m["cam_back"], m["cam_right"], m["cam_up"], m["cam_dist"], m["cam_pitch"], m["cam_yaw_off"], m["slope"]]
	var sv: Dictionary = m["ship"]
	s += " | ship=[%s] hid=%.2f off=%.2f" % [_r(sv["box"]), sv["hidden"], sv["off"]]
	var i := 0
	for rv in m["rings"]:
		i += 1
		s += " ring%d=[%s] hid=%.2f off=%.2f a=%.2f" % [i, _r(rv["box"]), rv["hidden"], rv["off"], rv.get("alpha", 1.0)]
	if m.has("ring_open"):
		s += " open=%.2f" % m["ring_open"]
	if m.has("goal"):
		var g: Dictionary = m["goal"]
		s += " goal=[%s] r=%.2f hid=%.2f off=%.2f" % [_r(g["box"]), m["goal_r"], g["hidden"], g["off"]]
	else:
		s += " goal=-"
	if m.has("door"):
		s += " door=[%s] off=%.2f" % [_r(m["door"]["box"]), m["door"]["off"]]
	return s


## 船の バリアの わの ようす（steer_trace の --ring-log、しらべ）：{n, d（カメラから 船 m）, near（カメラから いちばん 近い わの 点 m）,
## open, lift, fit, sink（わの 点が ゆかの 下に 入った いちばん 大きい 深さ m。入って いなければ 0 より 小さい ＝ すきま）,
## w, h（わ ぜんぶの 画面の 四角の はば・高さ。画面に たいする 割合）, thick（いちばん 近い 点での わの 太さ px）, off（画面の 外の 点の 割合）}。
## わが 無ければ 空
static func ring_state(lvl) -> Dictionary:
	var p: Node3D = lvl.player
	var sb := ShipBarrier.of(p, false)
	if sb == null or sb.count() == 0:
		return {}
	var cam: Camera3D = lvl.get_viewport().get_camera_3d()
	if cam == null:
		return {}
	var view: Vector2 = lvl.get_viewport().get_visible_rect().size
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	var out := {"n": sb.count(), "d": cam.global_position.distance_to(sb.global_position), "open": sb.openness(), "lift": sb.lift, "fit": sb.fit, "a": sb.alpha}
	var bury_floor := 0.0
	var bury_wall := 0.0
	var cut := 0
	var near := INF
	var box := Rect2()
	var first := true
	var off := 0
	var total := 0
	var near_p := Vector3.ZERO
	var c := sb.global_position
	var ex: Array[RID] = []
	if p is CollisionObject3D:
		ex = [(p as CollisionObject3D).get_rid()]
	for i in sb.count():
		var ring := sb.get_node_or_null("Ring%d" % (i + 1)) as MeshInstance3D
		if ring == null:
			continue
		var tm := ring.mesh as TorusMesh
		var rr := tm.outer_radius
		for k in 32:
			var a := TAU * float(k) / 32.0
			var w: Vector3 = ring.global_transform * Vector3(cos(a) * rr, 0.0, sin(a) * rr)
			total += 1
			# わの まんなかから ふちへ（へやの 中から ひく 線：場所の 面の おもてに だけ 当たる）
			var q := PhysicsRayQueryParameters3D.create(c, w, 1)
			q.exclude = ex
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var deep := (hit["position"] as Vector3).distance_to(w)
				if (hit["normal"] as Vector3).y > ShipBarrier.FLOOR_NORMAL:
					bury_floor = maxf(bury_floor, deep)
				else:
					bury_wall = maxf(bury_wall, deep)
			# カメラから 見て 場所の 面の うしろか
			var q2 := PhysicsRayQueryParameters3D.create(cam.global_position, w, 1)
			q2.exclude = ex
			var h2 := space.intersect_ray(q2)
			if not h2.is_empty() and (h2["position"] as Vector3).distance_to(w) > 0.08:
				cut += 1
			var dc := cam.global_position.distance_to(w)
			if dc < near:
				near = dc
				near_p = w
			if cam.is_position_behind(w):
				off += 1
				continue
			var sp := cam.unproject_position(w)
			if not Rect2(Vector2.ZERO, view).has_point(sp):
				off += 1
			box = Rect2(sp, Vector2.ZERO) if first else box.expand(sp)
			first = false
	out["bury_floor"] = bury_floor
	out["bury_wall"] = bury_wall
	out["cut"] = float(cut) / float(maxi(total, 1))
	out["near"] = near
	out["w"] = box.size.x / view.x
	out["h"] = box.size.y / view.y
	out["off"] = float(off) / float(maxi(total, 1))
	# いちばん 近い 点での 太さ（px）：カメラの 上の むきに 太さ ぶん ずらした 2 点
	var th := 2.0 * ShipBarrier.THICK * sb.fit
	if near < INF and not cam.is_position_behind(near_p):
		out["thick"] = cam.unproject_position(near_p + cam.global_basis.y * th * 0.5).distance_to(cam.unproject_position(near_p - cam.global_basis.y * th * 0.5))
	else:
		out["thick"] = 9999.0
	return out


## しょくどうの ほうびの 光（船の 子 BeadFx の 下の "Burst…"）を 画面で：{n（見えて いる 部品の かず）, box, ship（船の 四角）,
## gap（船の 画面の まんなかから 見て、部品の 無い いちばん 広い 角。度）, below（船の まんなかより 画面で 下に ある 部品の かず）,
## a（いちばん こい 部品の こさ）, torus（わの メッシュの かず）}。出て いなければ 空
static func burst_state(lvl) -> Dictionary:
	var p: Node3D = lvl.player
	var cam: Camera3D = lvl.get_viewport().get_camera_3d()
	if p == null or cam == null:
		return {}
	var fx := p.get_node_or_null("BeadFx")
	if fx == null:
		return {}
	var parts: Array[MeshInstance3D] = []
	for h in fx.get_children():
		if String(h.name).contains("Burst") and not h.is_queued_for_deletion():
			for c in h.get_children():
				if c is MeshInstance3D and (c as MeshInstance3D).visible:
					parts.append(c)
	if parts.is_empty():
		return {}
	var center := cam.unproject_position(p.global_position)
	var angs: Array[float] = []
	var box := Rect2()
	var first := true
	var below := 0
	var a_max := 0.0
	var a_min := 1.0     # すじの いちばん うすい こさ（すきとおる 材質は 1 でも 0.98 と 数える：すけさせない きまり）
	var torus := 0
	for mi in parts:
		if mi.mesh is TorusMesh:
			torus += 1
		var sp := cam.unproject_position(mi.global_position)
		box = Rect2(sp, Vector2.ZERO) if first else box.expand(sp)
		first = false
		var d := sp - center
		angs.append(atan2(-d.y, d.x))   # 画面の 上 ＝ ＋90 度
		if d.y > 0.0:
			below += 1
		var m := mi.material_override as StandardMaterial3D
		if m != null:
			a_max = maxf(a_max, m.albedo_color.a)
			a_min = minf(a_min, m.albedo_color.a if m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED else minf(m.albedo_color.a, 0.98))
	angs.sort()
	var gap := 0.0
	for i in angs.size():
		var nxt: float = angs[(i + 1) % angs.size()] + (TAU if i == angs.size() - 1 else 0.0)
		gap = maxf(gap, nxt - angs[i])
	if angs.size() == 1:
		gap = TAU
	var ship: Dictionary = points_view(mesh_points(p.model if p.get("model") != null else p, 4), cam, lvl.get_world_3d().direct_space_state, Rect2(Vector2.ZERO, lvl.get_viewport().get_visible_rect().size))
	return {"n": parts.size(), "box": _r(box), "ship": _r(ship["box"]), "ship_box": ship["box"], "gap": rad_to_deg(gap), "below": below, "a": a_max, "a_min": a_min, "torus": torus, "raw_box": box}


## とった つぶの ぽん（RideBeads._pop：船の 子 BeadFx の 中の "Dot…"）が 船を かこむ 点の わに 見えないか。
## ぽん 1 つずつ、船の 画面の まんなかから far px より はなれた 点の 角を ならべて：gap ＝ 点の 無い いちばん 広い 角（度）の
## いちばん 小さい 値、below ＝ 船の まんなかより 下に ある 点の いちばん 多い かず、n ＝ 見た ぽんの かず
static func pop_state(lvl, far := 14.0) -> Dictionary:
	var p: Node3D = lvl.player
	var cam: Camera3D = lvl.get_viewport().get_camera_3d()
	if p == null or cam == null:
		return {}
	var fx := p.get_node_or_null("BeadFx")
	if fx == null:
		return {}
	var center := cam.unproject_position(p.global_position)
	var gap_min := 360.0
	var below_max := 0
	var n := 0
	for h in fx.get_children():
		if h.is_queued_for_deletion() or String(h.name).contains("Burst") or String(h.name).contains("Spill"):
			continue
		var angs: Array[float] = []
		var below := 0
		for c in h.get_children():
			if not (c is MeshInstance3D) or not String(c.name).begins_with("Dot") or not (c as MeshInstance3D).visible:
				continue
			var d := cam.unproject_position((c as Node3D).global_position) - center
			if d.length() < far:
				continue
			angs.append(atan2(-d.y, d.x))
			if d.y > 0.0:
				below += 1
		if angs.size() < 3:
			continue
		angs.sort()
		var gap := 0.0
		for i in angs.size():
			var nxt: float = angs[(i + 1) % angs.size()] + (TAU if i == angs.size() - 1 else 0.0)
			gap = maxf(gap, nxt - angs[i])
		n += 1
		gap_min = minf(gap_min, rad_to_deg(gap))
		below_max = maxi(below_max, below)
	if n == 0:
		return {}
	return {"n": n, "gap": gap_min, "below": below_max}
