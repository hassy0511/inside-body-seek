class_name GutFinale
extends Node3D
## 話の おわりの ひと場面（場所の "finale"。いまは しょうちょう）：ゴールが ひらくと、あくだまきんの むれ（"gang" の 種類を
## "count" ひき）が ゴールの 前の ゆかから 出て きて 道を ふさぐ。おうえんした ぜんだまきん（"friends"）が 船の うしろから
## とんで きて、1 ぴきずつ たいあたりで おいはらう。さいごの 1 ぴきが 消えると、ぜんだまきんが ゴールの 前で うれしい 顔を
## カメラへ むけて はずみ、ピコが ひとこと（"win_say"）。それから ゴールへ 行ける。
##
## - むれは 出る まで 遊びに いない（Enemy.gang："hidden" は 見えない・当たらない・ふれない・矢印も ささない）。
##   出て からも 船の ハートは へらさない（ふれる 球が はたらかない。場面の あいだ ほかの てきも へらさない：player.gd の touch_excused）
## - 子どもは てつだえる：おくすりが 当たった あくだまきんは ふらふら（ほし）に なり、つぎの たいあたりで すぐ 消える。
##   おくすりだけでは 消えない（やっつけるのは なかま）。何も しなくても ぜんだまきんが おいはらう（すこし おそい）
## - そのあいだ 船は むれの 線の HOLD_GAP m 手前より 先へ すすめない（とどけの ときと 同じ 止めかた：player.gd の _hold_for_finale。
##   よこ・うしろへは うごける）。むれに おしつけて 止まらない・ハートが へらない
## - ゴールが ひらいた とき 船が むれの 線から NEAR m より 遠い（2 しゅうめで ゴールが ひらいた）ときは、むれも まだ 出ない。
##   ゴールの ひとこと（goal_say）は いつもの とおり。船が NEAR m まで 来たら はじめる
## - 見た目の 乱数は 使わない（ゲームの 乱数が かわると てきの うろうろが かわる）
## 時間は Level の 時間（_physics_process の delta）で 数える

signal finished_beat

const GANG_BACK := 3.5          # むれの 線は ゴールの わっかの この m 手前（道に そって）
const GANG_SIDE := 2.6          # むれの よこの 間かく（m。3 びきで -2.6・0・+2.6）
const HOLD_GAP := 5.0           # 船は むれの 線の この m 手前まで
const NEAR := 20.0              # 船が むれの 線から この m（道に そって）まで 来たら はじめる
const GANG_DELAY := 0.6         # はじめてから むれが 出はじめるまで（ゴールの ひらく 音の あと）
const FRIEND_AT := 1.2          # はじめてから 1 ぴきめの ぜんだまきんが 来るまで
const FRIEND_GAP := 0.5         # ぜんだまきんの 来る 間かく
const FRIEND_BEHIND := 4.5      # 船の この m うしろ（道に そって。カメラの すこし うしろ）に 出て、船を おいこして とんで くる
const FRIEND_LANE := 3.6        # 船の 線から よこへ この m（船を よけて とおる。画面の よこの はしから 入る）
const FRIEND_LIFT := 1.6        # 来る とちゅうは ふだんより この m 高く とぶ（ひくいと 画面の 下の すみ＝タッチの ボタンの 下を とおる）。
                                # むれの 線の 6 m 手前から おりる
const FRIEND_SPEED := 11.0      # とぶ はやさ（m/秒）
const RAM_REACH := 1.5          # あくだまきんの この m（よこの きょり）まで よると たいあたり
const RAM_SIDE := 1.2           # あくだまきんの よこ（来た がわ）から よる。船がわから よると、まわる あくだまきんが なかまの うしろに かくれた
const RAM_NEXT := 0.35          # はねかえって から つぎの あいてへ とぶまで
const RAM_GAP := 0.6            # たいあたりと たいあたりの あいだ（1 つずつ 見て 聞ける。まつ なかまは あいての よこで うかぶ）
const SOFT_GAP := 0.25          # あいてが おくすりで ふらふらの ときの あいだ（てつだうと はやく おわる）
const POP_WAIT := 0.5           # さいごの 1 ぴきが 消えて（ぽん！）から うれしい 顔まで（ぽん！の わと ほしの 下で 顔を 見せない）
const HAPPY_SEC := 1.6          # うれしい 顔から 船を はなすまで
const HAPPY_UP := 0.4           # うれしい 顔の 所は むれの 所より この m 上
const HAPPY_GAP := 2.2          # うれしい 顔の 所は 船の 線から よこへ この m より 外（まんなかに いると、ゴールへ 行く 船と かさなった）
const HAPPY_OUT := 3.7          # 3 びきめは あいて いる ほうの この m
const HAPPY_EDGE := 4.0         # うれしい 顔の 所の よこの きょりは まんなかから この m まで
const HAPPY_CLEAR := 1.9        # どの なかまも 船の 線から この m より 内がわに 入れない
const EDGE := 4.6               # よこの きょりは まんなかから この m まで（かべの もりに 入らない）

var level: Node = null
var cfg: Dictionary = {}
var gang: Array = []            # Enemy
var friends: Array = []         # Friend（来る じゅん）
var state := "idle"             # idle → wait（ゴールは ひらいた。船が 遠い）→ run → pop（さいごの ぽん！）→ happy → done
var t := 0.0                    # はじめてからの 秒
var gang_at := 0.0              # むれの 線（道の m）
var started_at := -1.0          # Level.elapsed（テストと 記録が 見る）
var ended_at := -1.0
var rams := 0
var said_start := false
var _happy_t := 0.0
var _jobs: Dictionary = {}      # Friend → {"target": Enemy, "wait": 秒, "came": bool}
var _start_line_due := false
var _risen := false
var _last_ram := -10.0
var _pop_t := 0.0
var _arrive_side := -1.0        # なかまの 来る がわ（_begin で きめる）
var _gang_mid := 0.0            # むれの まんなかの よこの きょり
var _out_side := 0.0            # 3 びきめの うれしい 顔の がわ（きめたら かえない：かえると なかまが 船の 線を よこぎる）


func setup(lv: Node, c: Dictionary) -> void:
	level = lv
	cfg = c
	var path = level.path
	var gp: float = path.progress_at(level.goal.global_position)
	gang_at = maxf(gp - GANG_BACK, 0.0)
	var n := clampi(int(cfg.get("count", 3)), 1, 4)
	for i in n:
		var e := Enemy.create(String(cfg.get("gang", "akudama")))
		e.gang = true
		e.gang_phase = float(i) * 2.1
		e.level = level
		level.add_child(e)
		e.gang_spot = _spot(gang_at, (float(i) - (n - 1) * 0.5) * GANG_SIDE, e.hover_height)
		_gang_mid = 0.0
		e.global_position = e.gang_spot + Vector3.DOWN * Enemy.GANG_SINK
		gang.append(e)


## 道の at m・よこ side m の ゆかの 上 up m（ゆかが みつからなければ 道の 点）
func _spot(at: float, side: float, up: float) -> Vector3:
	var path = level.path
	var c: Vector3 = path.sample(at).get("position", Vector3.ZERO)
	var f: Vector3 = path.direction_at(c)
	f.y = 0.0
	f = f.normalized() if f.length() > 0.01 else Vector3.FORWARD
	var r := Vector3(-f.z, 0.0, f.x)
	var p := c + r * clampf(side, -EDGE, EDGE)
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 10.0, 1)
	var hit: Dictionary = level.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and (hit["normal"] as Vector3).y >= 0.35:
		return (hit["position"] as Vector3) + Vector3.UP * up
	return p + Vector3.UP * up


## ゴールが ひらいた（Level._update_goal_lock が よぶ）。いま はじめたら true（ゴールの ひとことは 言わない）
func goal_opened() -> bool:
	if state != "idle":
		return false
	state = "wait"
	if _ship_near():
		_begin()
		return true
	return false


func _ship_near() -> bool:
	var p = level.player
	if p == null or not is_instance_valid(p):
		return false
	# とめる 線より 先に いる 船（ゴールを とおりすぎた ↑ だけの 子）は まつ：Level._check_past_goal が 手前へ もどして から はじめる
	var at: float = level.path.progress_at(p.global_position)
	return at >= gang_at - NEAR and at <= hold_progress() + 0.5


func _begin() -> void:
	state = "run"
	t = 0.0
	started_at = float(level.elapsed)
	# 来る なかま：おうえんの ミッションが ある 場面は おうえんした もの（ゴールが ひらいた ときは みんな）、ない 場所は みんな
	var fk := String(cfg.get("friends", "zendama"))
	var need_cheer := false
	for m in level.missions:
		if m.type == "cheer" and m.target == fk:
			need_cheer = true
	var fs: Array = []
	for f in get_tree().get_nodes_in_group("friend"):
		if f is Friend and level.is_ancestor_of(f) and f.kind == fk and (f.is_cheered or not need_cheer):
			fs.append(f)
	# おうえんした なかまが いない（ミッションを データで おわらせた とき など）：その 種類の なかま みんなで 来る（むれが のこらない）
	if fs.is_empty():
		for f in get_tree().get_nodes_in_group("friend"):
			if f is Friend and level.is_ancestor_of(f) and f.kind == fk:
				fs.append(f)
	friends = fs
	# 来る がわ：船の そばに じゅうもうが ある がわ（ふつうの ばあい：さいごの じゅうもうの 前）は とおらない（じゅうもうを つきぬけた）。
	# 無ければ 船の よって いない がわ（ひろい ほう）
	var ship0: Vector3 = level.player.global_position
	var blocked := _villus_side(ship0)
	_arrive_side = -blocked if blocked != 0.0 else (-1.0 if level._lat(ship0) >= 0.0 else 1.0)
	var i := 0
	for f in friends:
		f.beat_start()
		# まだ ここには いない（来る ときに 船の うしろへ）。見えない 所で まつ
		f.visible = false
		f.beat_to = Vector3.INF
		_jobs[f] = {"target": null, "wait": FRIEND_AT + FRIEND_GAP * i, "came": false, "lane": 0.0}
		i += 1
	# むれの 顔は 船へ
	for e in gang:
		e.gang_look = level.player.global_position


func _physics_process(delta: float) -> void:
	if level == null or not is_instance_valid(level) or level.finished:
		return
	match state:
		"idle":
			return
		"done":
			# ゴールへ 行く 船の 線から よけて いる（船が よこへ うごいても）
			if level.player != null and is_instance_valid(level.player):
				_keep_out(level.player.global_position)
			_try_go_line()
			return
		"wait":
			if _ship_near():
				_begin()
			return
	t += delta
	var ship: Vector3 = level.player.global_position
	for e in gang:
		if is_instance_valid(e):
			e.gang_look = ship
	if t >= GANG_DELAY and not _risen:
		_risen = true
		for e in gang:
			if is_instance_valid(e):
				e.gang_rise()
		Sfx.play("gang_appear")
		_start_line_due = true
	if _start_line_due:
		_try_start_line()
	if state == "run":
		_run_friends(delta, ship)
		# なかまが 1 ぴきも いない 場所（データの まちがい）：むれは 自分で 目を まわして 消える（船を とめた ままに しない）
		if friends.is_empty() and t >= FRIEND_AT:
			for e in gang:
				if is_instance_valid(e) and e.gang_state == "hold" and float(level.elapsed) - _last_ram >= RAM_GAP:
					e.gang_ram()
					_last_ram = float(level.elapsed)
		if _all_gone():
			state = "pop"
			_pop_t = 0.0
	elif state == "pop":
		# さいごの ぽん！が おわるまで まつ（なかまは あいた 所へ よける）
		_pop_t += delta
		_keep_out(ship)
		if _pop_t >= POP_WAIT:
			state = "happy"
			_happy_t = 0.0
			_go_happy()
	elif state == "happy":
		_happy_t += delta
		_keep_out(ship)
		if _happy_t >= HAPPY_SEC:
			state = "done"
			ended_at = float(level.elapsed)
			for f in friends:
				f.beat_hop = false
			finished_beat.emit()


## はじめの ひとこと：物語の ひとことが 出た すぐ あと（hold の あいだ）は まつ
func _try_start_line() -> void:
	var hud = Game.hud
	if hud != null and is_instance_valid(hud) and float(hud.get("_msg_hold")) > 0.0 and hud.is_busy():
		return
	_start_line_due = false
	if state != "run":
		return
	var tx := String(cfg.get("start_say", ""))
	if tx != "":
		level.say_story(tx, 3.0)
		said_start = true


## おわった あとの ひとこと（"go_say"。なければ 言わない）：いま 何を するか（ゴールへ）。
## うれしい ひとこと（win_say）は WIN_READ 秒 読ませて から 上書きする（さいごまで まつと おわって 4 秒 あと：もう ゴールに 入って いた）。
## ゴールに 入って いれば 言わない
const WIN_READ := 3.0
var said_go := false
var _win_at := -1.0
func _try_go_line() -> void:
	if said_go:
		return
	var tx := String(cfg.get("go_say", ""))
	if tx == "":
		said_go = true
		return
	var hud = Game.hud
	var win_up := _win_at >= 0.0 and float(level.elapsed) - _win_at < WIN_READ
	if hud != null and is_instance_valid(hud) and hud.is_busy() and (win_up or _win_at < 0.0 or float(hud.get("_msg_hold")) > 0.0):
		return
	said_go = true
	level.say_story(tx, 2.0)


func _run_friends(delta: float, ship: Vector3) -> void:
	var pp: float = level.path.progress_at(ship)
	for f in friends:
		if not is_instance_valid(f):
			continue
		var j: Dictionary = _jobs[f]
		if not j["came"]:
			j["wait"] = float(j["wait"]) - delta
			if j["wait"] > 0.0:
				continue
			j["came"] = true
			j["arriving"] = true
			f.visible = true
			f.beat_appear(_spot(pp - FRIEND_BEHIND, _lane_lat(ship, float(j["lane"])), 1.1 + FRIEND_LIFT))
			f.beat_lift = FRIEND_LIFT
			f.beat_speed = FRIEND_SPEED
		if j.get("arriving", false):
			# 来る とちゅう：むれの 線に 近づくと おりる。船を おいこした ところで ハート（おうえんの なかまだと わかる）
			var fp: float = level.path.progress_at(f.global_position)
			f.beat_lift = FRIEND_LIFT * clampf((gang_at - 1.0 - fp) / 5.0, 0.0, 1.0)
			if not j.get("passed", false) and fp >= pp:
				j["passed"] = true
				f._hearts()
			if fp >= pp + 2.0:
				j["arriving"] = false
		var tg = j["target"]
		if tg == null or not is_instance_valid(tg) or tg.gang_state == "spin" or tg.gang_gone():
			if float(j.get("next", 0.0)) > 0.0:
				j["next"] = float(j["next"]) - delta
				continue
			tg = _pick_target(f)
			j["target"] = tg
		if tg == null:
			# のこりが ない：その 場で まつ（まだ まわって いる あいての 前を よこぎらない）。うれしい 顔の 所へは ぽん！の あと
			if not f.get_meta("beat_parked", false):
				f.set_meta("beat_parked", true)
				f.beat_to = f.global_position
			f.beat_look = ship
			continue
		f.set_meta("beat_parked", false)
		f.beat_look = tg.global_position
		var to: Vector3 = tg.global_position - f.global_position
		to.y = 0.0
		var gap := SOFT_GAP if tg.gang_soft else RAM_GAP
		if tg.gang_state == "hold" and to.length() < RAM_REACH and t - _last_ram >= gap:
			_last_ram = t
			tg.gang_ram()
			rams += 1
			Sfx.play("zen_ram")
			f.beat_bump(_side_of(tg, f) * _right_at(tg.global_position))   # よこへ はねかえる（まわる あいてを かくさない）
			j["next"] = RAM_NEXT + 0.3
			continue
		# あいての よこ（なかまの 来た がわ）から よる。船がわから よると、まわる あいてが なかまの うしろに かくれた
		var face: Vector3 = ship - tg.global_position
		face.y = 0.0
		face = face.normalized() if face.length() > 0.01 else Vector3.BACK
		var side: Vector3 = _side_of(tg, f) * _right_at(tg.global_position)
		f.beat_to = tg.global_position + side * RAM_SIDE + face * 0.3 if tg.gang_state == "hold" else tg.global_position + side * 2.2 + face * 0.6


## まだ だれも ねらって いない・のこって いる あくだまきん（近い もの。ふらふらの ものを 先に）。みんな ねらわれて いれば、
## なかまが むれより 少ない ときだけ のこりの どれか（たりて いれば null：うれしい 顔の 所で まつ）
func _pick_target(f: Node3D) -> Node:
	var taken := {}
	for g in _jobs.keys():
		var tg = _jobs[g]["target"]
		if g != f and tg != null and is_instance_valid(tg):
			taken[tg] = true
	var best = null
	var bd := INF
	for pass_i in 2:
		for e in gang:
			if not is_instance_valid(e) or e.gang_gone() or e.gang_state == "spin" or e.gang_state == "hidden":
				continue
			if pass_i == 0 and taken.has(e):
				continue
			if pass_i == 1 and friends.size() >= gang.size():
				continue   # なかまが たりて いる：ほかの なかまの あいてへ 行かない（まわる あいての 前を よこぎった）
			# 来た がわから いちばん 遠い あいてから（とおる 道の 先で まわる あいてを、あとから 来る なかまが よこぎらない）。ふらふらの あいてを 先に
			var d: float = _arrive_side * (level._lat(e.global_position) - _gang_mid) - (6.0 if e.gang_soft else 0.0)
			if d < bd:
				bd = d
				best = e
		if best != null:
			return best
	return null


func _all_gone() -> bool:
	if gang.is_empty():
		return true
	for e in gang:
		if is_instance_valid(e) and not e.gang_gone():
			return false
	return true


## 道の よこ むき（右）
func _right_at(p: Vector3) -> Vector3:
	var f: Vector3 = level.path.direction_at(p)
	f.y = 0.0
	f = f.normalized() if f.length() > 0.01 else Vector3.FORWARD
	return Vector3(-f.z, 0.0, f.x)


## なかま f が あいて tg の どちらの よこから よるか（+1 右・-1 左）。はしの あいては 外がわ（まんなかの あいてを
## かくさない・はねかえりが まんなかへ 行かない）、まんなかの あいては なかまの いる がわ（ほぼ まうしろなら 来た がわ）
func _side_of(tg: Node3D, f: Node3D) -> float:
	var tl: float = level._lat(tg.global_position) - _gang_mid
	if absf(tl) > GANG_SIDE * 0.5:
		return signf(tl)
	var d: float = level._lat(f.global_position) - level._lat(tg.global_position)
	if absf(d) < 0.3:
		return _arrive_side
	return signf(d)


## 来る なかまの よこの 位置：船の 線から _arrive_side の がわへ FRIEND_LANE m（かべに ちかすぎる ときは はんたいがわ）。
## みんな 同じ がわから 来て、遠い あいてから たおす（_pick_target）：かわりばんこの がわから 来ると、あとの なかまが まわる
## あいての 前を よこぎった
func _lane_lat(ship: Vector3, _lane: float) -> float:
	var l: float = level._lat(ship)
	var lane := _arrive_side
	var x := clampf(l + lane * FRIEND_LANE, -HAPPY_EDGE, HAPPY_EDGE)
	if absf(x - l) < FRIEND_LANE - 1.0:
		x = clampf(l - lane * FRIEND_LANE, -HAPPY_EDGE, HAPPY_EDGE)
	return x


## 船の そば（道に そって VILLUS_NEAR m）の とどけ先（じゅうもう）の がわ（+1 右・-1 左。無ければ 0）
const VILLUS_NEAR := 8.0
func _villus_side(ship: Vector3) -> float:
	var pp: float = level.path.progress_at(ship)
	for z in get_tree().get_nodes_in_group("deliver"):
		if not level.is_ancestor_of(z):
			continue
		if absf(level.path.progress_at(z.global_position) - pp) < VILLUS_NEAR:
			var zl: float = level._lat(z.global_position) - level._lat(ship)
			if absf(zl) > 0.5:
				return signf(zl)
	return 0.0


## うれしい 顔の 所の よこの きょり（船の 線 l の 外。よこの じゅんに ならぶ）
func happy_lats(l: float) -> Array:
	var n := friends.size()
	if _out_side == 0.0:
		_out_side = 1.0 if l <= 0.0 else -1.0   # あいて いる ほう
	var want: Array = [l - HAPPY_GAP, l + HAPPY_GAP, l + _out_side * HAPPY_OUT, l - _out_side * HAPPY_OUT]
	var out: Array = []
	for i in mini(n, 4):
		var x := clampf(float(want[i]), -HAPPY_EDGE, HAPPY_EDGE)
		if absf(x - l) < HAPPY_CLEAR:
			# かべで おさえられて 船の 線に ちかい：はんたいがわへ
			x = clampf(l - signf(float(want[i]) - l) * HAPPY_OUT, -HAPPY_EDGE, HAPPY_EDGE)
		out.append(x)
	out.sort()
	return out


## ぜんだまきん f の うれしい 顔の 所：むれの いた 所の すこし 上で、船の 線から HAPPY_CLEAR m より 外。
## よこの じゅんに わりあてる（なかまどうしが 船の 線を よこぎらない）
func _happy_spot(f: Node3D, ship: Vector3) -> Vector3:
	var l: float = level._lat(ship)
	var lats := happy_lats(l)
	var order: Array = []
	for g in friends:
		if is_instance_valid(g):
			order.append(g)
	order.sort_custom(func(a, b): return level._lat(a.global_position) < level._lat(b.global_position))
	var i := clampi(order.find(f), 0, lats.size() - 1)
	return _spot(gang_at, float(lats[i]), 1.1 + HAPPY_UP)


## なかまを うれしい 顔の 所へ（船の 線の 外）
func _keep_out(ship: Vector3) -> void:
	for f in friends:
		if is_instance_valid(f) and f.visible:
			f.beat_to = _happy_spot(f, ship)


## 来る とちゅうの なかま（船を おいこす 前。カメラの うしろ・よこに いる ことが ある）
func arriving(f: Node) -> bool:
	return _jobs.has(f) and (not bool(_jobs[f]["came"]) or bool(_jobs[f].get("arriving", false)))


func _go_happy() -> void:
	Sfx.play("gang_clear")
	for f in friends:
		if is_instance_valid(f):
			f.visible = true
			f.beat_lift = 0.0
			f.beat_happy()
	_keep_out(level.player.global_position)
	var tx := String(cfg.get("win_say", ""))
	if tx != "":
		level.say_story(tx, 3.0)
		_win_at = float(level.elapsed)


## 船を とめて いる（むれの 線の HOLD_GAP m 手前より 先へ すすめない）
func holds_ship() -> bool:
	return state == "run" or state == "pop" or state == "happy"


## 船が こえない 道の m
func hold_progress() -> float:
	return gang_at - HOLD_GAP


## いま この ひと場面の あいだ（矢印を 出さない・ほかの てきも ハートを へらさない・くだの よせを しない）
func running() -> bool:
	return state == "run" or state == "pop" or state == "happy"


## 見て ほしい ものの 画面の 四角（出て いる むれと 来た なかまの モデル）。Level.focus_rect() が わたし、HUD が ミッションの わくと
## 題の 札を どけ、ピコの ふきだしも よける（hud.gd の _focus_under_missions・_title_tick・_place_msg）
func screen_rect(cam: Camera3D) -> Rect2:
	var out := Rect2()
	if not running() or cam == null:
		return out
	var models: Array = []
	for e in gang:
		if is_instance_valid(e) and e.visible and e.gang_state != "hidden" and e.alive:
			models.append(e.model)
	for f in friends:
		# 来る とちゅう（カメラの よこ・うしろ）は 入れない：大きく うつって 題や わくを むだに どけた
		if is_instance_valid(f) and f.visible and not arriving(f):
			models.append(f.model)
	for m in models:
		var r := box_of(cam, m)
		if r.has_area():
			out = r if not out.has_area() else out.merge(r)
	return out


## モデルの はこの 8 つの かどの 画面の 四角（カメラの うしろに かどが あれば 大きさ 0）
static func box_of(cam: Camera3D, m: Node3D) -> Rect2:
	if m == null or not is_instance_valid(m) or not m.is_visible_in_tree():
		return Rect2()
	var b := ModelLib._aabb(m)
	if b.size.length() < 0.01:
		return Rect2()
	var r := Rect2()
	for i in 8:
		var c: Vector3 = m.global_transform * b.get_endpoint(i)
		if cam.is_position_behind(c):
			return Rect2()
		var sp := cam.unproject_position(c)
		r = Rect2(sp, Vector2.ZERO) if i == 0 else r.expand(sp)
	return r
