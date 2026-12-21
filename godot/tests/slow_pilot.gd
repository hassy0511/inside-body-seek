extends RefCounted
## しょくどうの「おそい 子」：入力の 手本（設計 11 章の 2 番）。steer_trace の --slow と、テスト（smoke.gd の _check_eso_players）で 同じ ものを 使う。
## 自動操縦と 同じ ねらい（peristalsis.pilot_side）を、
##  ・LATE 秒 おくれて おう（見て から うごく まで）
##  ・よこは SPEED m/s まで（キーを おした ままは 9 m/s なので、コマの SPEED/9 だけ おす）
##  ・ねらいは ±ERR m ずれる（ERR_EVERY 秒ごとに ひきなおす。自分の 乱数：ゲームの 乱数は 使わない）
## キーを 入れる（本物の 入力の 道）。だえきは 0 こで はかる（場面の 上書き {"saliva": 0}）。
## 使いかた：var sp := SlowPilot.new(乱数の たね)。毎 物理コマ sp.step(lvl, delta)。おわったら sp.release()
const LATE := 0.8
const SPEED := 5.0
const ERR := 0.7
const ERR_EVERY := 1.5
const DEAD := 0.35         # ねらいから この m より 近ければ おさない
const FULL_SPEED := 9.0    # キーを おした ままの よこの はやさ（player.gd の なみの 上）

var _q: Array = []         # [時, ねらい]（LATE 秒 前の ねらいを つかう）
var _t := 0.0
var _err := 0.0
var _err_t := 0.0
var _acc := 0.0
var _rng := RandomNumberGenerator.new()


func _init(seed_n := 1) -> void:
	_rng.seed = seed_n


func step(lvl, dt: float) -> void:
	var peri = lvl.get("peristalsis")
	if peri == null:
		return
	_t += dt
	var p = lvl.player
	var pp: float = lvl.path.progress_at(p.global_position)
	var cur: float = peri._side_of(p.global_position, pp)
	_q.append([_t, float(peri.pilot_side(pp, cur))])
	while _q.size() > 1 and _t - float(_q[1][0]) >= LATE:
		_q.pop_front()
	_err_t -= dt
	if _err_t <= 0.0:
		_err = _rng.randf_range(-ERR, ERR)
		_err_t = ERR_EVERY
	var push := 0.0
	if _t - float(_q[0][0]) >= LATE - 0.001:
		var d: float = float(_q[0][1]) + _err - cur
		if absf(d) > DEAD:
			push = signf(d)
	_acc += SPEED / FULL_SPEED
	var on := false
	if _acc >= 1.0:
		_acc -= 1.0
		on = true
	for k in [["move_left", push < 0.0 and on], ["move_right", push > 0.0 and on]]:
		if k[1]:
			Input.action_press(k[0])
		else:
			Input.action_release(k[0])


func release() -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
