extends Node
const Autopilot := preload("res://tests/autopilot.gd")
## 場所の 見た目を 作る ときの 撮影（HUD なし・すきな 位置の カメラ）。ソフトウェアレンダリング用。
##   xvfb-run godot --rendering-driver opengl3 --resolution 1280x720 --path godot res://tests/stage_view.tscn -- \
##     --stage=mouth --out=/tmp/v/ "--views=start;top:0,0,60>0,0,0@50;back:0,20,0>0,-30,2"
## --views= は「;」で ならべる。座標は Blender の 向き（x 右・y おく・z 上）で 書く。
##   名前:カメラ x,y,z>見る 先 x,y,z[@画角]     すきな 位置から
##   名前:@x,y[,向き（度。0 = おく、90 = 右）[,高さ z]]   ミクロごうを そこへ 置いて、ゲームの カメラで（「start」だけなら スタート位置）。
##     高さ z を 書くと そこから 下の ゆかを さがす（下って いく くだ など、ゆかが 高さ 0 から 遠い 場所）
##   名前:near=グループ,番号,きょり   その グループ（enemy／friend／deliver）の 番号（0 から）の ものの 手前 きょり m に 船を 置き、
##     そちらを 向かせて ゲームの カメラで（みちの ある 場所は みちの 向きから 近づく）。相手は その 場に とめる。
##     「near <名前> <種類> x y」で 相手の 画面での 位置を 出す
## --play=秒 で 自動操縦してから。--hud で HUD を 出した まま。--unlock で ゴールを 開いた 色に。--frames=N（既定 30）。
## --still で 船を 止める（ながれ・しょくどうの なみで 動かない。ソフトウェア描画は おそいので、待つ あいだに 物理が 何秒も すすむ）。
## --ball=#836681[,きょり m] で、色の わかった 球（半径 0.5 m。キャラクターと 同じ つやの ない 材質）を 船の 前（既定 4 m）に 置く。
##   ゲームの カメラの 絵（start／@…）の ときだけ。球の 画面での 位置と 半径を「ball <名前> x y r」で 出す（場所の 光で キャラクターの 色が
##   どれだけ 変わるかを 測る。tools/ball_measure.py）。

var _frames := 30


func _ready() -> void:
	var stage := "mouth"
	var out := "/tmp/stage_view/"
	var views := "start"
	var play := 0.0
	var hud := false
	var unlock := false
	var still := false
	var ball_color := Color.TRANSPARENT
	var ball_dist := 4.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ball="):
			var bs := a.substr(7).split(",")
			ball_color = Color(bs[0])
			if bs.size() > 1:
				ball_dist = float(bs[1])
			continue
		if a.begins_with("--stage="):
			stage = a.substr(8)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--views="):
			views = a.substr(8)
		elif a.begins_with("--play="):
			play = float(a.substr(7))
		elif a.begins_with("--frames="):
			_frames = int(a.substr(9))
		elif a == "--hud":
			hud = true
		elif a == "--unlock":
			unlock = true
		elif a == "--still":
			still = true
	Game.testing = true
	var main = load("res://src/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	SaveData.use_path("user://save_shot.json")
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "off")
	DirAccess.make_dir_recursive_absolute(out)
	Game.start_stage(stage)
	var lvl = Game.level
	var waited := 0
	while not lvl.started and waited < 600:
		await get_tree().process_frame
		waited += 1
	var t := 0.0
	while t < play and not lvl.finished:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		Autopilot.drive(lvl, get_tree())
	lvl.player.autopilot_target = Vector3.INF
	lvl.player.autopilot_shoot = false
	if not hud:
		Game.hud.visible = false
		lvl.player.arrow.scale = Vector3.ZERO
	if still:
		lvl.flow_speed = 0.0
		if lvl.get("peristalsis") != null:
			lvl.peristalsis.process_mode = Node.PROCESS_MODE_DISABLED
	if unlock and lvl.goal:
		lvl.goal.set_locked(false)
	var ball: MeshInstance3D = null
	if ball_color.a > 0.0:
		ball = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		ball.mesh = sm
		var bm := StandardMaterial3D.new()
		bm.albedo_color = ball_color
		bm.roughness = 0.85
		ball.material_override = bm
		lvl.add_child(ball)
	var free_cam := Camera3D.new()
	free_cam.near = 0.1
	free_cam.far = 400.0
	lvl.add_child(free_cam)
	for v in views.split(";", false):
		var name := v.get_slice(":", 0)
		var spec := v.substr(name.length() + 1) if v.contains(":") else ""
		lvl.player.set_physics_process(true)   # near= が とめた 船を、つぎの 1 枚の ために 動かす
		if spec.begins_with("near="):
			var np := spec.substr(5).split(",")
			var nodes := get_tree().get_nodes_in_group(np[0]).filter(func(x): return lvl.is_ancestor_of(x))
			var idx := int(np[1]) if np.size() > 1 else 0
			var dist := float(np[2]) if np.size() > 2 else 5.0
			if idx >= nodes.size():
				print("saved nothing: %s has only %d" % [np[0], nodes.size()])
				continue
			var who := nodes[idx] as Node3D
			# てきは ぜんぶ その 場に とめる（追って きて 絵に 入らない ように）。相手が てきなら、あとで 少しだけ 動かして 船の ほうを 向かせる
			for e in get_tree().get_nodes_in_group("enemy"):
				(e as Node).set_physics_process(false)
			if np[0] != "deliver":
				# とどけ先は うごかない。はじめの 物理の 1 コマで ゆかに 立って 顔を 向ける ので、とめると うしろを 向いた まま うつる
				who.set_physics_process(false)
			var dir: Vector3 = who.global_position - lvl.player.global_position
			if lvl.get("path") != null and lvl.path.is_valid():
				dir = lvl.path.direction_at(who.global_position)
			dir.y = 0.0
			dir = dir.normalized()
			lvl.player.control_enabled = false
			lvl.player.invulnerable = 1.0e6
			lvl.player.heading = dir
			for i in 30:
				var to: Vector3 = who.global_position - dir * dist
				lvl.player.global_position = Vector3(to.x, lvl.player.global_position.y if i > 0 else who.global_position.y + 0.5, to.z)
				lvl.player.velocity = Vector3.ZERO
				await get_tree().physics_frame
			if np[0] == "enemy":
				who.set_physics_process(true)
				for i in 30:
					await get_tree().physics_frame
				who.set_physics_process(false)
			# 船を とめて 見える ように する（invulnerable の あいだは ちかちか 消える）
			lvl.player.set_physics_process(false)
			lvl.player.model.visible = true
			lvl.camera.snap_to_target()
			lvl.camera.camera().current = true
			for i in 6:
				await get_tree().process_frame
			var sp: Vector2 = lvl.camera.camera().unproject_position(who.global_position)
			print("near %s %s %.1f %.1f" % [name, String(who.get("kind")), sp.x, sp.y])
		elif spec == "" or spec.begins_with("@"):
			if spec != "":
				var n := spec.substr(1).split_floats(",")
				var p := Vector3(n[0], n[3] if n.size() > 3 else 0.0, -n[1])
				var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 12.0, p + Vector3.DOWN * 60.0, 1)
				var hit: Dictionary = lvl.get_world_3d().direct_space_state.intersect_ray(q)
				lvl.player.global_position = (hit["position"] if not hit.is_empty() else p) + Vector3.UP * 1.1
				lvl.player.velocity = Vector3.ZERO
				var deg := n[2] if n.size() > 2 else 0.0
				lvl.player.heading = Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg)))
			for i in 20:
				await get_tree().physics_frame
			lvl.camera.snap_to_target()
			lvl.camera.camera().current = true
			if ball != null:
				# 船の 高さで、船の 前へ。ゆかの 上 1.2 m（キャラクターの 体の まん中くらい）
				var bp: Vector3 = lvl.player.global_position + lvl.player.heading * ball_dist
				var bq := PhysicsRayQueryParameters3D.create(bp + Vector3.UP * 3.0, bp + Vector3.DOWN * 20.0, 1)
				var bhit: Dictionary = lvl.get_world_3d().direct_space_state.intersect_ray(bq)
				ball.global_position = (bhit["position"] if not bhit.is_empty() else bp + Vector3.DOWN * 1.1) + Vector3.UP * 1.2
		else:
			var fov := 68.0
			if spec.contains("@"):
				fov = float(spec.get_slice("@", 1))
				spec = spec.get_slice("@", 0)
			var a := spec.get_slice(">", 0).split_floats(",")
			var b := spec.get_slice(">", 1).split_floats(",")
			var from := Vector3(a[0], a[2], -a[1])
			var to := Vector3(b[0], b[2], -b[1])
			free_cam.fov = fov
			free_cam.look_at_from_position(from, to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.FORWARD)
			free_cam.current = true
		for i in _frames:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		var file := out.path_join(name + ".png")
		img.save_png(file)
		if ball != null and (spec == "" or spec.begins_with("@")):
			var cam: Camera3D = lvl.camera.camera()
			var c2 := cam.unproject_position(ball.global_position)
			var e2 := cam.unproject_position(ball.global_position + cam.global_transform.basis.x * 0.5)
			print("ball %s %.1f %.1f %.1f" % [name, c2.x, c2.y, c2.distance_to(e2)])
		print("saved ", file, " ", img.get_size())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveData.path))
	get_tree().quit(0)
