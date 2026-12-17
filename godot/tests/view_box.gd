extends RefCounted
## はじめの 画面で まとが 見えるかを はかる（steer_trace.gd の --view-log と smoke.gd の _check_stomach_first_view が 使う）。
## まと ＝ てきの ピロリきんと なかまの かべの さいぼう（kinds で えらぶ）。1 ぴきずつ：モデルの 描かれる 形の 画面の 四角、高さ px、
## 画面の 中に まるごと あるか、かさなる HUD の 札（hud.hud_rects()）、船の 四角（hud.ship_rect()）に かかるか。


## モデルの 画面の 四角：見えて いる メッシュの 頂点 ぜんぶを 画面に うつした 四角（描かれる 形の 外わく）。
## 前は モデルの はこの 8 つの かどを うつして いて、はこの おくゆきの ぶん 高く 出た（かべの さいぼう：描かれた 52 px が 64 px）。
## カメラの うしろに 点が あれば 空
static var _verts := {}

static func _mesh_verts(mesh: Mesh) -> PackedVector3Array:
	var key := mesh.get_instance_id()
	if _verts.has(key):
		return _verts[key]
	var out := PackedVector3Array()
	for s in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(s)
		out.append_array(arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	_verts[key] = out
	return out


static func box_of(m: Node3D, cam: Camera3D) -> Rect2:
	var out := Rect2()
	var first := true
	var stack: Array = [m]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		if not (node is MeshInstance3D) or not (node as MeshInstance3D).is_visible_in_tree() or (node as MeshInstance3D).mesh == null:
			continue
		var xf: Transform3D = (node as MeshInstance3D).global_transform
		for v in _mesh_verts((node as MeshInstance3D).mesh):
			var q: Vector3 = xf * v
			if cam.is_position_behind(q):
				return Rect2()
			var sp := cam.unproject_position(q)
			if first:
				out = Rect2(sp, Vector2.ZERO)
				first = false
			else:
				out = out.expand(sp)
	return out


## いま 画面に いる まと。返す：[{"kind", "name", "node", "box", "px", "inside", "hud": [札の 名前], "ship": bool, "clear": bool, "dist"}]
static func targets(lvl, kinds: Array) -> Array:
	var out: Array = []
	var cam: Camera3D = lvl.get_viewport().get_camera_3d()
	if cam == null or lvl.player == null:
		return out
	var view: Rect2 = lvl.get_viewport().get_visible_rect()
	var rects: Dictionary = Game.hud.hud_rects()
	var ship: Rect2 = Game.hud.ship_rect()
	var nodes: Array = []
	for e in lvl.get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e) and e.get("alive") and kinds.has(e.kind):
			nodes.append(e)
	for f in lvl.get_tree().get_nodes_in_group("friend"):
		if lvl.is_ancestor_of(f) and kinds.has(f.kind):
			nodes.append(f)
	for n in nodes:
		var m: Node3D = n.get("model")
		if m == null or not m.is_visible_in_tree():
			continue
		var r := box_of(m, cam)
		if r.size == Vector2.ZERO:
			continue
		var hud: Array = []
		for k in rects:
			if (rects[k] as Rect2).intersects(r):
				hud.append(k)
		var inside: bool = view.encloses(r)
		var on_ship := ship.size != Vector2.ZERO and ship.intersects(r)
		out.append({"kind": n.kind, "name": String(n.name), "node": n, "box": r, "px": r.size.y, "inside": inside, "hud": hud,
			"ship": on_ship, "clear": inside and hud.is_empty() and not on_ship,
			"dist": (n as Node3D).global_position.distance_to(lvl.player.global_position)})
	return out


static func line(t: float, it: Dictionary) -> String:
	var r: Rect2 = it["box"]
	return "VIEW t=%5.2f %-8s %-22s d=%5.1f px=%4d box=(%d,%d,%d,%d) inside=%s hud=%s ship=%s clear=%s" % [t, it["kind"], it["name"], it["dist"],
		int(round(it["px"])), r.position.x, r.position.y, r.end.x, r.end.y, it["inside"], ",".join(PackedStringArray(it["hud"])), it["ship"], it["clear"]]
