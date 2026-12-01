extends Node
## はいの だいおう戦の 長さを はかる 道具（数を 変えた とき・たたかいの きまりを 変えた ときに 使う。テストでは ない）。
## 1 回の 起動で 1 本 たたかい、さいごに「TUNE …」の 1 行を 出す（たおした 秒・クリアの 秒・へった ハート・たすけが 来た 秒）。
##
##   $GODOT --headless --fixed-fps 60 --path godot res://tests/boss_tune.tscn -- --mode=auto --seed=1
##
##   --mode=auto   自動操縦（はっけっきゅうを 3 つ おうえんして うつ。テストの 走りと 同じ）
##   --mode=solo   自動操縦と 同じ うごきで、おうえんだけ しない
##   --mode=fixed  決まった 入力を くりかえす（--seq=a|b|up|stand。おうえんしない：なかまに さわれなく する。
##                 たすけが 来たら さわれる ように もどす）。--cheer を つけると はじめから さわれる
##   --mode=rand   でたらめに 押す（0.2〜1.2 秒ごとに 5 つの キーを 4 わりで）
##   --seed=N（てきの うろうろと、入力の はじまり）  --secs=150（ここまでで やめる）
##   --hp= --shot= --ram= --closed=0|1（boss.gd の 数を その 1 本だけ 変える）  --dbg（1 秒ごとの ようす）
##   --lidgap（ひらいた ふたの いちばん 下と ゆかの あいだを はかる）
##   --nobounce（だいおうに ぶつかった あとの はねかえり（player.gd の _bounce_from）を 切って くらべる）
##
## きまりを くらべる ときは seed を 10 本（1 本ごとの ぶれが 大きい）。まえの 数は 記録
## docs/art_orders/W2_01_boss_virus_3D化の結果.md の 15〜17 章。セーブは 自分の ファイル（user://save_tune.json）。
const Autopilot := preload("res://tests/autopilot.gd")
const SEQS := {
	"a": ["up+action:3", "action:3", "left+action:3", "action:3", "right+action:3", "up+action:3", "up:3", "action:3"],
	"b": ["action:4", "left+action:1", "action:4", "right+action:1", "up+action:1", "action:3", "down+action:1"],
	"up": ["up:5"],          # ↑ を 押しっぱなし
	"stand": ["action:5"],   # うごかずに うつ だけ
}
var SEQ: Array = SEQS["a"]

var mode := "auto"
var secs := 150.0
var t := 0.0
var dbg := false
var cheer := false
var nobounce := false
var lidgap := false
var lid_pts: Array = []
var gap_min := 99.0
var gap_info := ""
var gap_frames := 0


func _ready() -> void:
	var sd := 1
	var hp := -1
	var shot := -1
	var ram := -1
	var closed := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="): mode = a.substr(7)
		elif a.begins_with("--seed="): sd = int(a.substr(7))
		elif a.begins_with("--hp="): hp = int(a.substr(5))
		elif a.begins_with("--shot="): shot = int(a.substr(7))
		elif a.begins_with("--ram="): ram = int(a.substr(6))
		elif a.begins_with("--closed="): closed = int(a.substr(9))
		elif a.begins_with("--secs="): secs = float(a.substr(7))
		elif a.begins_with("--seq="): SEQ = SEQS[a.substr(6)]
		elif a == "--dbg": dbg = true
		elif a == "--cheer": cheer = true
		elif a == "--nobounce": nobounce = true
		elif a == "--lidgap": lidgap = true
	seed(sd)
	Game.testing = true
	var main = load("res://src/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	SaveData.use_path("user://save_tune.json")
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	Game.start_stage("lungs")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var boss: Boss = null
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Boss:
			boss = e
	if hp > 0:
		boss.hp = hp
		boss.max_hp = hp
	if shot >= 0: boss.shot_dmg = shot
	if nobounce: boss.bounces_ship = false
	if ram >= 0: boss.ram_dmg = ram
	if closed >= 0: boss.ram_when_closed = closed == 1
	var cheers := 0
	if mode == "solo":
		# 自動操縦と 同じ うちかた・うごきかたで、おうえんだけ しない（おうえんの ミッションを すんだ ことに して、なかまに さわれなく する）
		for m in lvl.missions:
			if m.type == "cheer":
				m.done = true
	if (mode == "fixed" or mode == "solo" or mode == "rand") and not cheer:
		for f in get_tree().get_nodes_in_group("friend"):
			var areas: Array = f.find_children("*", "Area3D", true, false)
			if f is Area3D:
				areas.append(f)
			for ar in areas:
				ar.set_deferred("monitorable", false)
				ar.set_deferred("monitoring", false)
		for i in 30:
			await get_tree().physics_frame
	var beaten := -1.0
	var step := sd % SEQ.size()
	var step_t := 0.0
	var keys: Array = []
	var hearts_lost := 0
	var lost_at: Array = []     # ハートが へった 秒
	var up_at: Array = []       # ハートが ふえた 秒（ひろった・ぜんぶ なくなって チェックポイントへ もどった）
	var hearts: int = lvl.player.hearts
	var rams_time: Array = []
	var prev_ram := 0
	var took_last := {}
	var info := []
	var help_t := -1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 7919
	var first_cheer := -1.0
	while t < secs and not lvl.finished:
		if help_t < 0.0 and is_instance_valid(boss) and boss.wants_help():
			help_t = t
			# たすけが 来たら さわれる ように もどす（さわると おうえん）
			for f in get_tree().get_nodes_in_group("friend"):
				var areas: Array = f.find_children("*", "Area3D", true, false)
				if f is Area3D:
					areas.append(f)
				for ar in areas:
					ar.set_deferred("monitorable", true)
					ar.set_deferred("monitoring", true)
		if first_cheer < 0.0:
			for f in get_tree().get_nodes_in_group("friend"):
				if f.get("is_cheered"):
					first_cheer = t
		if mode == "auto" or mode == "solo":
			Autopilot.drive(lvl, get_tree())
		elif mode == "rand" and step_t <= 0.0:
			_press(keys, false)
			keys = []
			for k in ["up", "left", "right", "down", "action"]:
				if rng.randf() < 0.4:
					keys.append(k)
			_press(keys, true)
			step_t = rng.randf_range(0.2, 1.2)
		elif mode != "rand" and step_t <= 0.0:
			_press(keys, false)
			var kv: PackedStringArray = SEQ[step % SEQ.size()].split(":")
			keys = Array(kv[0].split("+"))
			_press(keys, true)
			step_t = float(kv[1])
			step += 1
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		step_t -= dt
		if dbg and fmod(t, 1.0) < dt and is_instance_valid(boss):
			var bp: Vector3 = boss.global_position
			var pp: Vector3 = lvl.player.global_position
			print("DBG t=%.0f d=%.1f dy=%.1f weak=%s hp=%d ship=(%.0f,%.0f) boss=(%.0f,%.0f) hearts=%d step=%s aim=%s targ=%s hit_y=%.1f" % [t, Vector2(bp.x-pp.x, bp.z-pp.z).length(), bp.y-pp.y, boss.weak, boss.hp, pp.x, pp.z, bp.x, bp.z, lvl.player.hearts, keys, _aimname(lvl.player._auto_aim(lvl.player.is_steering())), boss.targetable, boss.hit_area.global_position.y - pp.y if boss.hit_area else -99.0])
		if lidgap and is_instance_valid(boss) and boss.alive and boss.lid != null:
			_lid_gap(boss, lvl)
		if lvl.player.hearts < hearts:
			hearts_lost += hearts - lvl.player.hearts
			lost_at.append("%.1f" % t)
		elif lvl.player.hearts > hearts:
			up_at.append("%.1f" % t)
		hearts = lvl.player.hearts
		if is_instance_valid(boss):
			took_last = boss.took.duplicate()
			info = [boss.max_hp, boss.shot_dmg, boss.ram_dmg, boss.ram_when_closed]
		if is_instance_valid(boss) and boss.took["ram"] != prev_ram:
			prev_ram = boss.took["ram"]
			rams_time.append("%.1f%s" % [t, "o" if boss.weak else "c"])
		if beaten < 0.0 and (not is_instance_valid(boss) or not boss.alive):
			beaten = t
			if mode != "auto":
				break
	for f in get_tree().get_nodes_in_group("friend"):
		if f.get("is_cheered"):
			cheers += 1
	_press(keys, false)
	print("TUNE mode=%s seed=%d hp=%d shot=%d ram=%d closed=%s beaten=%.1f clear=%.1f took=%s cheered=%d hearts_lost=%d lost_at=%s up_at=%s help=%.1f first_cheer=%.1f rams=%d" % [
		mode, sd, info[0], info[1], info[2], info[3], beaten, t if lvl.finished else -1.0, took_last, cheers, hearts_lost, lost_at, up_at, help_t, first_cheer, rams_time.size()])
	if lidgap:
		print("LIDGAP seed=%d frames=%d min gap %.3f m at %s" % [sd, gap_frames, gap_min, gap_info])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveData.path))
	get_tree().quit(0)


func _press(keys: Array, on: bool) -> void:
	for k in keys:
		var act := ""
		match k:
			"left": act = "move_left"
			"right": act = "move_right"
			"up": act = "move_up"
			"down": act = "move_down"
			"action": act = "action"
		if act == "":
			continue
		if on:
			Input.action_press(act)
		else:
			Input.action_release(act)


func _aimname(n) -> String:
	return "-" if n == null else String(n.get("kind"))


## ふたの いちばん 下の 点と、その 真下の ゆかの あいだ（m）。ふたが すこしでも あいて いる コマ
func _lid_gap(boss, lvl) -> void:
	if boss.lid_amount() <= 0.02:
		return
	if lid_pts.is_empty():
		for mi: MeshInstance3D in boss.lid.find_children("*", "MeshInstance3D", true, false) + ([boss.lid] if boss.lid is MeshInstance3D else []):
			var pts := PackedVector3Array()
			for si in mi.mesh.get_surface_count():
				pts.append_array(mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX])
			lid_pts.append([mi, pts])
	var low := Vector3(0, 1e9, 0)
	for pair in lid_pts:
		var xf: Transform3D = pair[0].global_transform
		for v in pair[1]:
			var w: Vector3 = xf * v
			if w.y < low.y:
				low = w
	var q := PhysicsRayQueryParameters3D.create(low + Vector3.UP * 6.0, low + Vector3.DOWN * 20.0, 1)
	q.exclude = [boss.get_rid(), lvl.player.get_rid()]
	var hit: Dictionary = lvl.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	gap_frames += 1
	var g: float = low.y - float(hit["position"].y)
	if g < gap_min:
		gap_min = g
		gap_info = "t=%.1f lid %.2f boss y-floor %.2f collider %s low %s boss %s" % [t, boss.lid_amount(), boss.global_position.y - float(hit["position"].y), hit["collider"].name, low, boss.global_position]
