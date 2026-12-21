## 自動操縦（テストとスクリーンショットで共用）。
## いまのミッションの目標へ向かい、くだステージでは道にそって進む。敵には近づきすぎない。


static func drive(lvl, tree: SceneTree) -> void:
	var p = lvl.player
	if p == null or not lvl.started or lvl.finished:
		return
	var target: Vector3 = lvl.current_target_position()
	# しんけいパズル：矢印は こたえを 教えないので、テストでは 正解の順番を 直接 読む
	for m in lvl.missions:
		if m.type == "sequence" and not m.done:
			var seq: Array = lvl.sequence_expected()
			if seq.size() > 0 and not lvl._seq_showing and lvl._seq_input < seq.size():
				target = lvl.neurons[seq[lvl._seq_input]].global_position
			else:
				target = Vector3.INF
			break
	# べん（ドア）：真ん中で止まらず、むこうがわへ 抜ける
	for m in lvl.missions:
		if m.type == "gate" and not m.done and target != Vector3.INF:
			target = target + lvl.path_direction_at(target) * 5.0
			break
	var enemy := nearest_enemy(tree, p.global_position)
	var enemy_target := target != Vector3.INF and enemy != null and enemy.global_position.distance_to(target) < 0.5
	p.autopilot_shoot = enemy != null and enemy.global_position.distance_to(p.global_position) < 13.0
	if enemy_target:
		var away: Vector3 = (p.global_position - target)
		away.y = 0.0
		if away.length() < 0.1:
			away = Vector3.FORWARD
		target = target + away.normalized() * 5.5
	var tube: bool = lvl.stage.get("kind", "arena") != "arena" and lvl.path.is_valid()
	p.autopilot_dash = true
	if tube and lvl.get("peristalsis") != null:
		_drive_esophagus(lvl, p)
		return
	if target == Vector3.INF:
		p.autopilot_target = Vector3.INF
		return
	if not tube:
		# 矢印と おなじ ように いけを よける（矢印に ついて いく 子どもと おなじ 道）
		p.autopilot_target = lvl.arrow_waypoint(p.global_position, target) if lvl.has_method("arrow_waypoint") else target
		return
	var d := target.distance_to(p.global_position)
	if d < 12.0:
		p.autopilot_target = target
		return
	var prog: float = lvl.path.progress_at(p.global_position)
	var tprog: float = lvl.path.progress_at(target)
	var step := 7.0 if tprog >= prog - 1.0 else -7.0
	p.autopilot_target = lvl.path.sample(clampf(prog + step, 0.0, lvl.path.total)).position


static func nearest_enemy(tree: SceneTree, pos: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := INF
	for e in tree.get_nodes_in_group("enemy"):
		if not (e is Node3D) or not e.get("alive"):
			continue
		var d: float = e.global_position.distance_to(pos)
		if d < bd:
			bd = d
			best = e
	return best


## しょくどう：先の じゃまもの・しんぞうの かべ・とびらの ふちを よける よこの 位置（peristalsis.pilot_side）へ。
## なみに のって いる ときは ダッシュしない（よこの はやさ 9 m/s だけで よけられる ことを 見る）
const PILOT_DAMP := 0.14   # よこの はやさ × この 秒 ぶん、ねらいを 手前へ
static func _drive_esophagus(lvl, p) -> void:
	var peri = lvl.peristalsis
	var prog: float = lvl.path.progress_at(p.global_position)
	var cur: float = peri._side_of(p.global_position, prog)
	var want: float = peri.pilot_side(prog, cur)
	p.autopilot_dash = not peri.riding
	var ahead := 1.5 if peri.riding else 7.0   # のって いる ときは 前への はやさは なみが きめる：よこへ まっすぐ
	var at := clampf(prog + ahead, 0.0, lvl.path.total)
	var right: Vector3 = peri._right_at(at)
	# つぶの ある だん：ひもを たどるので、よこの いきおいの ぶん 手前で ゆるめる（そのままだと 行きすぎて ひもの つぶを のがし、
	# 大きい つぶの 先の あわに ぶつかる：22 m/s の だんで 1.5 m の ねらいが 3.3 m まで 行った）
	if peri.riding and peri.beads != null:
		want -= p.velocity.dot(peri._right_at(prog)) * PILOT_DAMP
	var t: Vector3 = lvl.path.sample(at).position + right * want
	if absf(want - cur) < 0.25 and peri.riding:
		t = lvl.path.sample(clampf(prog + 7.0, 0.0, lvl.path.total)).position + right * want
	p.autopilot_target = t
