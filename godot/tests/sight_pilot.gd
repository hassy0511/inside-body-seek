extends RefCounted
## しょくどうの「見て とる 子」：コースの 線（ひもの 道）を 知らない 入力の 手本（点検 4。smoke.gd の _check_eso_sight）。
## 自動操縦・おそい 子（slow_pilot.gd）は コースの 手本の 線（peristalsis.pilot_side）を おう。この 子は 画面に 見える もの だけ：
##  ・SEE 秒 先まで（船の 前の 道が 画面に うつる ぶん）の、まだ とって いない つぶの うち いちばん 近い もの（NEAR m より 先）の よこへ
##  ・MIND 秒 先までに、その 道か いまの 道に じゃまもの（かたまり・あわ）が あれば、じゃまものから はなれる がわへ
##  ・late 秒 おくれて（見て から うごく まで）、よこは speed m/s まで、ねらいは ±err m ずれる（自分の 乱数）
## キーを 入れる（本物の 入力の 道）。使いかた：var sp := SightPilot.new(乱数の たね)。毎 物理コマ sp.step(lvl, delta)。おわったら sp.release()
## おそい 見て とる 子：SightPilot.new(たね, 0.8, 5.0, 0.7)（おそい 子と 同じ おくれ・はやさ・ずれ）
const SEE := 1.6
const NEAR := 3.0
const MIND := 1.0
const ERR_EVERY := 1.5
var late := 0.5      # 見て から うごく までの 秒
var speed := 6.0     # よこの はやさ m/s
var err := 0.5       # ねらいの ずれ ±m
const DEAD := 0.35
const FULL_SPEED := 9.0

var _q: Array = []
var _t := 0.0
var _err := 0.0
var _err_t := 0.0
var _acc := 0.0
var _rng := RandomNumberGenerator.new()


func _init(seed_n := 1, late_s := 0.5, speed_ms := 6.0, err_m := 0.5) -> void:
	_rng.seed = seed_n
	late = late_s
	speed = speed_ms
	err = err_m


## いま 見えて いる ものから きめた ねらいの よこ（m）
func aim(lvl, pp: float, cur: float) -> float:
	var peri = lvl.peristalsis
	var want := cur
	var best := INF
	if peri.beads != null:
		for it in peri.beads.items:
			if int(it["state"]) != 0:
				continue
			var d: float = float(it["m"]) - pp
			if d < NEAR or d > peri.speed * SEE:
				continue
			if d < best:
				best = d
				want = float(it["side"])
	for o in peri.lumps + peri.bubbles:
		if bool(o.get("gone")) or bool(o.get("carried")) or bool(o.get("ghost")):
			continue
		var od: float = o.prog - pp
		if od < -1.0 or od > peri.speed * MIND:
			continue
		var reach: float = o.radius * float(o.scale.x) + Peristalsis.SHIP_R + 0.4
		var os: float = o.side
		if absf(want - os) < reach:
			# じゃまものの むこうへ：ねらいが じゃまものの どちらがわか（まん中なら いまの 船の がわ）
			var sgn := signf(want - os)
			if is_zero_approx(sgn):
				sgn = signf(cur - os) if not is_zero_approx(cur - os) else 1.0
			want = os + sgn * reach
			if absf(want) > Peristalsis.RIDE_HALF:
				want = os - sgn * reach
	return clampf(want, -Peristalsis.RIDE_HALF, Peristalsis.RIDE_HALF)


func step(lvl, dt: float) -> void:
	var peri = lvl.get("peristalsis")
	if peri == null:
		return
	_t += dt
	var p = lvl.player
	var pp: float = lvl.path.progress_at(p.global_position)
	var cur: float = peri._side_of(p.global_position, pp)
	_q.append([_t, aim(lvl, pp, cur)])
	while _q.size() > 1 and _t - float(_q[1][0]) >= late:
		_q.pop_front()
	_err_t -= dt
	if _err_t <= 0.0:
		_err = _rng.randf_range(-err, err)
		_err_t = ERR_EVERY
	var push := 0.0
	if _t - float(_q[0][0]) >= late - 0.001:
		var d: float = float(_q[0][1]) + _err - cur
		if absf(d) > DEAD:
			push = signf(d)
	_acc += speed / FULL_SPEED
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
