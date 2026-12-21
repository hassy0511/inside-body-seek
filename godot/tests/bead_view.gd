extends RefCounted
## しょくどうの つぶが 画面で どう 見えるかを はかる（steer_trace.gd の --cam-log と smoke.gd が 同じ ものを つかう）。
## 画面は 1280×720（テストは 先に この 大きさに して ある）。描いた もの（MultiMesh の つぶの 位置）を カメラで うつして 読む。
##
## frame(lvl) の 返す もの：
##   ship_top   船の 四角（hud.ship_rect()）の 上の y
##   y_1s       船の レーンの 1.0 秒 先の つぶの まんなかの y（その あたりに つぶが 無ければ INF）
##   above      ship_top − y_1s（船の 四角の 上から 何 px 上に 見えるか）
##   span       船の レーンの 0.45 秒 先と 2 秒 先の 道（つぶの 高さ）の 画面の y の 差（px）
##   visible    ぜんぶ 見えて いる まだ とって いない つぶの かず：画面の 中・船の 四角と HUD の 札（ふきだし・しらせも）に
##              かからない・高さ MIN_PX px いじょう・カメラからの 線が かべや ゆかに 当たらない
##   next_px    船の 前の つぎの 3 つの つぶの いちばん 小さい 高さ（px。3 つ 無ければ 0）
##   ring       カメラと きんにくの わ（しまって いる ぶんも 入れた 内がわ）の あいだの いちばん 小さい すきま（m。わの 中に
##              入ると 0 より 小さい）。わの 厚みの 外に いる ときは INF
##   pad        カメラと しんぞうの ふくらみの あいだ（だ円の 式：1 より 小さいと 中）

const MIN_PX := 14.0
const CAM_R := 0.4        # カメラの まわりに あける きょり（m。near 0.1 ＋ よゆう）

## カメラの 見本の コース：船の レーン（まんなか）と みぎの レーンに、つぶを 6 m おきに ずっと ならべる（場面の "course" に 入れる）
static func mock_course() -> Array:
	var line0: Array = []
	var line1: Array = []
	for i in 64:
		line0.append(0)
		line1.append(1)
	return [{"at": 0.04, "beads": line0}, {"at": 0.04, "beads": line1}]


## 見た目の くらべ（--look）：まっすぐの ところ（道の 60〜72 m）に、まんなかの レーンの つぶ 3 つ・ひだりの レーンの 大きい つぶ・
## みぎの レーンの あわ、その 先（96 m）に もう 1 組（つぶ・あわ）。船が 30 m 手前の とき よこに ならんで 見える
static func look_course() -> Array:
	return [
		{"m": 60.0, "beads": [0, 0, 0]}, {"m": 60.0, "big": -1}, {"m": 60.0, "bubble": 1},
		{"m": 96.0, "beads": [-1, -1, -1]}, {"m": 96.0, "bubble": 0}, {"m": 108.0, "bubble": 1},
	]


## 見た目の くらべの 画面の 位置：「LOOK m= bead=(x,y,r) big=(x,y,r) bubble=(x,y,r) floor=(x,y)」（r は 画面の 半径 px。
## floor ＝ つぶと あわの あいだの ゆかの 点）。はかるのは tools の look の 道具（絵の 画素）
static func look_line(lvl) -> String:
	var peri = lvl.get("peristalsis")
	var cam: Camera3D = lvl.get_viewport().get_camera_3d()
	if peri == null or peri.beads == null or cam == null:
		return ""
	var out := "LOOK m=%.1f" % lvl.path.progress_at(lvl.player.global_position)
	var b = peri.beads
	var first := -1
	var big := -1
	for i in b.items.size():
		if b.items[i]["big"] and big < 0:
			big = i
		elif not b.items[i]["big"] and first < 0:
			first = i
	for pair in [["bead", first, b.R], ["big", big, b.BIG_R]]:
		if int(pair[1]) < 0:
			continue
		var c: Vector3 = b.drawn_center(int(pair[1]))
		var sc := cam.unproject_position(c)
		var top := cam.unproject_position(c + cam.global_transform.basis.y * float(pair[2]))
		out += " %s=(%.0f,%.0f,%.1f)" % [pair[0], sc.x, sc.y, sc.distance_to(top)]
	if not peri.bubbles.is_empty():
		var ab = peri.bubbles[0]
		var c2: Vector3 = ab.global_position
		var sc2 := cam.unproject_position(c2)
		var top2 := cam.unproject_position(c2 + cam.global_transform.basis.y * float(ab.radius) * float(ab.get("draw_k") if ab.get("draw_k") != null else 1.0))
		out += " bubble=(%.0f,%.0f,%.1f)" % [sc2.x, sc2.y, sc2.distance_to(top2)]
		if first >= 0:
			var fl: Vector3 = (b.drawn_center(first) + c2) * 0.5 + Vector3.DOWN * 1.0
			var sf := cam.unproject_position(fl)
			out += " floor=(%.0f,%.0f)" % [sf.x, sf.y]
	return out


var _ring_shape := {}     # わの ノード → {inner, half}（しまって いない ときの 内がわの 半径と 道の むきの 半分の 厚み）


func frame(lvl) -> Dictionary:
	var out := {"ship_top": 0.0, "y_1s": INF, "above": -INF, "span": 0.0, "visible": 0, "next_px": 0.0, "ring": INF, "pad": INF}
	var peri = lvl.get("peristalsis")
	var hud = Game.hud
	var cam: Camera3D = lvl.get_viewport().get_camera_3d()
	if peri == null or hud == null or cam == null:
		return out
	var p = lvl.player
	var pp: float = lvl.path.progress_at(p.global_position)
	var side: float = peri._side_of(p.global_position, pp)
	var ship: Rect2 = hud.ship_rect()
	out["ship_top"] = ship.position.y
	var beads = peri.beads
	if beads != null:
		# 船の レーンの 1.0 秒 先の つぶ（道の m が いちばん 近い もの。BEAD_GAP の 半分 いない、よこ 1.4 m いない）
		var want: float = pp + peri.speed * 1.0
		var best := -1
		var bd := INF
		for i in beads.items.size():
			var it: Dictionary = beads.items[i]
			if it["state"] != 0 or absf(float(it["side"]) - side) > 1.4:
				continue
			var d := absf(float(it["m"]) - want)
			if d < bd and d <= Peristalsis.BEAD_GAP * 0.5 + 0.01:
				bd = d
				best = i
		if best >= 0:
			var c: Vector3 = beads.drawn_center(best)
			if c != Vector3.INF and not cam.is_position_behind(c):
				out["y_1s"] = cam.unproject_position(c).y
				out["above"] = float(out["ship_top"]) - float(out["y_1s"])
		var a: Vector3 = beads.spot(pp + peri.speed * 0.45, side)
		var b: Vector3 = beads.spot(pp + peri.speed * 2.0, side)
		if not cam.is_position_behind(a) and not cam.is_position_behind(b):
			out["span"] = cam.unproject_position(a).y - cam.unproject_position(b).y
		# 見えて いる つぶ
		var boxes: Array[Rect2] = [ship]
		var hr: Dictionary = hud.hud_rects()
		for k in hr:
			boxes.append(hr[k])
		var chip = hud.card_chip()
		if chip != null and chip.visible:
			boxes.append((chip as Control).get_global_rect())
		var view := Rect2(Vector2.ZERO, lvl.get_viewport().get_visible_rect().size)
		var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
		var next: Array[float] = []
		for i in beads.items.size():
			var it: Dictionary = beads.items[i]
			if it["state"] != 0 or float(it["m"]) < pp:
				continue
			var c: Vector3 = beads.drawn_center(i)
			if c == Vector3.INF or cam.is_position_behind(c):
				continue
			var r := RideBeads.BIG_R if it["big"] else RideBeads.R
			var sp := cam.unproject_position(c)
			var top := cam.unproject_position(c + cam.global_basis.y * r)
			var px := absf(sp.y - top.y) * 2.0
			if next.size() < 3:
				next.append(px)
			var box := Rect2(sp - Vector2(px, px) * 0.5, Vector2(px, px))
			if px < MIN_PX or not view.encloses(box):
				continue
			var hidden := false
			for q in boxes:
				if q.intersects(box):
					hidden = true
			if hidden:
				continue
			var ray := PhysicsRayQueryParameters3D.create(cam.global_position, c, 1)
			if not space.intersect_ray(ray).is_empty():
				continue
			out["visible"] += 1
		if next.size() == 3:
			out["next_px"] = next.min()
	out["ring"] = ring_gap(peri, cam.global_position)
	out["pad"] = pad_gap(peri, cam.global_position)
	return out


## カメラと きんにくの わ（とびらの わも）の あいだ（m）。わの 厚み（＋ CAM_R）の 中に いる わ だけ：カメラの いる 向きの
## わの 内がわの 半径（いま しまって いる ぶんも 入れる）− カメラの じくからの きょり − CAM_R
func ring_gap(peri, at: Vector3) -> float:
	var best := INF
	var rings: Array = peri._rings.duplicate()
	if not peri._cardia.is_empty():
		rings.append(peri._cardia)
	for r in rings:
		var n: MeshInstance3D = r["node"]
		if not _ring_shape.has(n):
			_ring_shape[n] = _measure_ring(n, r["basis"], r["t"])
		var sh: Dictionary = _ring_shape[n]
		var t: Vector3 = r["t"]
		var rel := at - n.global_position
		var ax := rel.dot(t)
		# いま 描いて いる 大きさ（peristalsis が わに 入れた 倍率。しまり・せまい ところ・カメラを よけた ぶん）を、わの
		# ノードの 向きから 読む（じくに 直角な 向きの のび）
		var a: float = peri.squeeze_at(r["prog"])
		var u0: Vector3 = sh["u"]
		var k: float = (n.global_transform.basis * ((r["basis"] as Basis).inverse() * u0)).length()
		if absf(ax) > float(sh["half"]) * (1.0 + 0.35 * a) + CAM_R:
			continue
		var rad := rel - t * ax
		var inner: float = (sh["inner"] as Array)[_sector(rad, t, sh["u"])]
		best = minf(best, inner * k - rad.length() - CAM_R)
	return best


const SECTORS := 24

## じくの まわりの 向き（rad の ベクトル）が どの おうぎ（360 度を SECTORS に 分ける）か
func _sector(rad: Vector3, t: Vector3, u: Vector3) -> int:
	var w := t.cross(u)
	return int(floor(fposmod(atan2(rad.dot(w), rad.dot(u)), TAU) / TAU * SECTORS)) % SECTORS


## わの 形（しまって いない とき）：じく（道の むき t）からの きょりの いちばん 小さい 値を、まわりの 向き（おうぎ）ごとに。
## じくに そった 半分の 厚みも（わは まんまるで ない：ゆかの がわは ひだが ある）
func _measure_ring(n: MeshInstance3D, basis0: Basis, t: Vector3) -> Dictionary:
	var u := t.cross(Vector3.UP).normalized()
	var inner: Array = []
	inner.resize(SECTORS)
	inner.fill(INF)
	var half := 0.0
	for s in n.mesh.get_surface_count():
		var verts: PackedVector3Array = n.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for v in verts:
			var rel := basis0 * v
			var ax := rel.dot(t)
			var rad := rel - t * ax
			var k := _sector(rad, t, u)
			inner[k] = minf(inner[k], rad.length())
			half = maxf(half, absf(ax))
	# となりの おうぎも 見る（さかいめの 点）
	var out: Array = []
	for k in SECTORS:
		out.append(minf(inner[k], minf(inner[(k + 1) % SECTORS], inner[(k + SECTORS - 1) % SECTORS])))
	return {"inner": out, "half": half, "u": u}


## カメラが しんぞうの ふくらみ（だ円の 玉）の 中か：いちばん 近い ふくらみの だ円の 式の 値（1 より 小さいと 中）
func pad_gap(peri, at: Vector3) -> float:
	var best := INF
	for mi in peri._pads:
		var l: Vector3 = (mi as MeshInstance3D).global_transform.affine_inverse() * at
		best = minf(best, l.length())   # 玉の 半径は 1（メッシュの 中の ざひょう）
	return best
