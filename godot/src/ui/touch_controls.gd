extends Control
## タッチそうさ：左に丸いスティック、右に「おくすり」と「ダッシュ」のボタン。
## Input.action_press を使うので、プレイヤー側はキーボードと同じ扱いになる。
## ボタンは その 場面で できる ことだけ 出す（Level._touch_buttons が offer_shot・offer_dash を きめる。うつ ものが いない
## 場面に「おくすり」、なみの しょくどうに「ダッシュ」を 出さない）。出して いない ボタンの ところを おしても 何も おきない。
## button_rects() は 出して いない ボタンの 四角も かえす（ふきだしの 置き場が 場面ごとに かわらない。hud.gd が "action" を 使う）。
## スティックは いちど うごかすまで、手本の まる（ゴースト）が いえから うえへ すべる（ことばを 読まなくても うごかしかたが わかる）

const T := preload("res://src/ui/ui_theme.gd")
## うつ ものの 名前（ボタンの 字と、そうじゅうの てびきの「うつ」の 行が 使う。名前を かえる ときは ここ だけ）
const SHOT_WORD := "おくすり"
const STICK_R := 90.0
const KNOB_R := 40.0

var _stick_touch := -1
var _stick_center := Vector2.ZERO
var _knob := Vector2.ZERO
var _action_touch := -1
var _dash_touch := -1
## うつ ボタンの まわりの 黄色い わ（0〜1。そうじゅうの てびきが「いま うてるよ」の ときに つける）
var glow := 0.0:
	set(v):
		if not is_equal_approx(v, glow):
			glow = v
			queue_redraw()
## その 場面で 出す ボタン（Level._touch_buttons が 毎コマ きめる）
var offer_shot := true:
	set(v):
		if v != offer_shot:
			offer_shot = v
			if not v and _action_touch >= 0:
				_action_touch = -1
				Input.action_release("action")
			queue_redraw()
var offer_dash := true:
	set(v):
		if v != offer_dash:
			offer_dash = v
			if not v and _dash_touch >= 0:
				_dash_touch = -1
				Input.action_release("dash")
			queue_redraw()
## おくすりの ボタンの こさ（0〜1）。場面の とちゅうで うつ ものが いなく なった（さいごの てきを やっつけた）ときは
## SHOT_FADE 秒で うすく 消える（ゆびの 下で 1 コマで 消えない）。場面の はじめは snap_offer() で すぐ 合わせる
var shot_alpha := 1.0
const SHOT_FADE := 0.5
## うてる てきが まえに いる（Level._touch_buttons の pulse_on）：ボタンが ふくらんで 黄色く 光り、ふとい 黄色の わ（PULSE_*）。
## glow の 細い わ だけでは 見おとした（見なおし 3 の A5）
var pulse_on := false
var pulse := 0.0                 # いまの ふくらみ（0〜1。テストが 見る）
var _pulse_t := 0.0
const PULSE_SCALE := 0.14        # いちばん ふくらんだ とき 1.14 倍
const PULSE_HZ := 1.6
const PULSE_RING := 12.0         # 黄色い わの ふとさ px
## ゴースト：スティックを はじめて うごかすまで（stick_used。この あそびの あいだ ずっと おぼえる）、手本の まるが いえから
## GHOST_DIST px すべって うすく なる（GHOST_SEC 秒で 1 回）。なみの しょくどうは よこ（↑ が きかない）。
## なみの しょくどうでは のる たびに 出す：その 回に よこへ うごかす まで（_ride_used。ほかの 場所で ↑ を おして stick_used に
## なった 子にも、よこの 手本を もう いちど 見せる）
var stick_used := false
var _ride_used := false          # この 回の なみの しょくどうで よこへ うごかした
var _ride_id := 0                # その 場面（Level）の 番号
var ghost_on := false            # いま 出して いる（テストが 見る）
var _ghost_t := 0.0
var ghost_dir := Vector2.UP
const GHOST_SEC := 1.6
const GHOST_DIST := 62.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = should_show()


func should_show() -> bool:
	var s: String = SaveData.setting("touch", "auto")
	if s == "on":
		return true
	if s == "off":
		return false
	return DisplayServer.is_touchscreen_available()


func _process(delta: float) -> void:
	if not visible:
		return
	var lvl = Game.level
	var playing: bool = lvl != null and is_instance_valid(lvl) and bool(lvl.get("started")) and not bool(lvl.get("finished"))
	if playing and not stick_used:
		for a in ["move_left", "move_right", "move_up", "move_down"]:
			if Input.is_action_pressed(a):
				stick_used = true
	var wave: bool = playing and lvl.get("peristalsis") != null
	if wave:
		if lvl.get_instance_id() != _ride_id:
			_ride_id = lvl.get_instance_id()
			_ride_used = false
		if not _ride_used and (Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right")):
			_ride_used = true
	var g := playing and _stick_touch < 0 and (not _ride_used if wave else not stick_used)
	if g:
		ghost_dir = Vector2.RIGHT if wave else Vector2.UP
		_ghost_t = fmod(_ghost_t + delta, GHOST_SEC)
	if g != ghost_on or g:
		ghost_on = g
		queue_redraw()
	var sa := 1.0 if offer_shot else maxf(shot_alpha - delta / SHOT_FADE, 0.0)
	if sa < 0.01 and not offer_shot:
		sa = 0.0   # is_equal_approx では 0 の そばの 小さい のこりを「同じ」と 見て、0 に ならなかった
	if sa != shot_alpha:
		shot_alpha = sa
		queue_redraw()
	var p := 0.0
	if pulse_on and offer_shot:
		_pulse_t += delta
		p = 0.5 - 0.5 * cos(_pulse_t * TAU * PULSE_HZ)
	else:
		_pulse_t = 0.0
	if not is_equal_approx(p, pulse):
		pulse = p
		queue_redraw()


## 場面の はじめ：おくすりの ボタンの こさを すぐ offer_shot に 合わせる（うつ ものが いない 場面で ボタンが うすく 消えて
## いくのを 見せない）
func snap_offer() -> void:
	shot_alpha = 1.0 if offer_shot else 0.0
	queue_redraw()


## ゴーストの まるの いまの ずれ（はじめの 7 わりで すべり、のこりで うすく なる）
func ghost_offset() -> Vector2:
	return ghost_dir * GHOST_DIST * smoothstep(0.0, 0.7, _ghost_t / GHOST_SEC)


func _stick_home() -> Vector2:
	return Vector2(150, size.y - 150)


func _action_center() -> Vector2:
	return Vector2(size.x - 95, size.y - 95)


func _dash_center() -> Vector2:
	return Vector2(size.x - 80, size.y - 235)


## スティック・ボタンが 画面の 上で しめる 四角（HUD の しらせが 重ならない ことを テストが 見る）
func button_rects() -> Dictionary:
	var o := get_global_rect().position
	var r := STICK_R + 10.0
	return {
		"stick": Rect2(o + _stick_home() - Vector2(r, r), Vector2(r, r) * 2.0),
		"action": Rect2(o + _action_center() - Vector2(85, 85), Vector2(170, 170)),
		"dash": Rect2(o + _dash_center() - Vector2(60, 60), Vector2(120, 120)),
	}


func _input(event: InputEvent) -> void:
	if not visible or Game.level == null:
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			if e.position.distance_to(_action_center()) < 85 and _action_touch < 0:
				if offer_shot:
					_action_touch = e.index
					Input.action_press("action")
					queue_redraw()
			elif e.position.distance_to(_dash_center()) < 60 and _dash_touch < 0:
				if offer_dash:
					_dash_touch = e.index
					Input.action_press("dash")
					queue_redraw()
			elif e.position.x < size.x * 0.5 and _stick_touch < 0:
				_stick_touch = e.index
				_stick_center = e.position
				_knob = Vector2.ZERO
				queue_redraw()
		else:
			if e.index == _action_touch:
				_action_touch = -1
				Input.action_release("action")
			elif e.index == _dash_touch:
				_dash_touch = -1
				Input.action_release("dash")
			elif e.index == _stick_touch:
				_stick_touch = -1
				_knob = Vector2.ZERO
				_release_move()
			queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _stick_touch:
			var v := d.position - _stick_center
			if v.length() > STICK_R:
				v = v.normalized() * STICK_R
			_knob = v
			stick_used = true
			_apply_move(v / STICK_R)
			queue_redraw()


func _apply_move(v: Vector2) -> void:
	_release_move()
	if v.x < -0.15:
		Input.action_press("move_left", -v.x)
	elif v.x > 0.15:
		Input.action_press("move_right", v.x)
	if v.y < -0.15:
		Input.action_press("move_up", -v.y)
	elif v.y > 0.15:
		Input.action_press("move_down", v.y)


func _release_move() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or (what == NOTIFICATION_VISIBILITY_CHANGED and not visible):
		_release_move()
		if _action_touch >= 0:
			Input.action_release("action")
		if _dash_touch >= 0:
			Input.action_release("dash")
		_stick_touch = -1
		_action_touch = -1
		_dash_touch = -1
		_knob = Vector2.ZERO
		queue_redraw()


func _draw() -> void:
	var sc := _stick_center if _stick_touch >= 0 else _stick_home()
	draw_circle(sc, STICK_R, Color(1, 1, 1, 0.22))
	draw_arc(sc, STICK_R, 0, TAU, 48, Color(1, 1, 1, 0.5), 3)
	draw_circle(sc + _knob, KNOB_R, Color(1, 1, 1, 0.6))
	if ghost_on:
		_draw_ghost(sc)
	if shot_alpha > 0.0:
		_draw_action(shot_alpha)
	if offer_dash:
		var dc := _dash_center()
		draw_circle(dc, 50, Color(1.0, 0.85, 0.4, 0.75 if _dash_touch >= 0 else 0.45))
		draw_arc(dc, 50, 0, TAU, 40, Color(1, 1, 1, 0.7), 3)
		draw_string(Game.font_bold, dc + Vector2(-38, 8), "ダッシュ", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, T.INK)


## うつ ボタン：pulse で ふくらみ、黄色が まざり、ふとい 黄色の わ。glow（てびきの 光）は 細い わ
func _draw_action(k := 1.0) -> void:
	var ac := _action_center()
	var r := 75.0 * (1.0 + PULSE_SCALE * pulse)
	var lit := Color(1.0, 0.82, 0.25)
	var fill := Color(0.6, 0.95, 1.0, 0.75 if _action_touch >= 0 else 0.45)
	var on := pulse_on and offer_shot
	if on:
		fill = fill.lerp(Color(lit, 0.85), 0.35 + 0.5 * pulse)
	fill.a *= k
	draw_circle(ac, r, fill)
	draw_arc(ac, r, 0, TAU, 48, Color(1, 1, 1, 0.7 * k), 3)
	if on:
		draw_arc(ac, r + PULSE_RING * 0.5 + 2.0, 0, TAU, 56, Color(lit, (0.6 + 0.4 * pulse) * k), PULSE_RING, true)
	elif glow > 0.0 and offer_shot:
		draw_arc(ac, 80, 0, TAU, 48, Color(lit, 0.9 * glow * k), 7, true)
	var fs := int(round(24.0 * (1.0 + PULSE_SCALE * pulse)))
	var sw := Game.font_bold.get_string_size(SHOT_WORD, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(Game.font_bold, ac + Vector2(-roundf(sw * 0.5) + 2.0, roundf(fs * 0.42)), SHOT_WORD, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(T.INK, T.INK.a * k))


## 手本の まる：うすい 水色の まると 指の さきの 白い 点が いえから すべって うすく なる。すべる 先の わの そとに 白い やじるし
func _draw_ghost(home: Vector2) -> void:
	var a := 1.0 - smoothstep(0.75, 1.0, _ghost_t / GHOST_SEC)
	var at := home + ghost_offset()
	var n := ghost_dir.orthogonal()
	var tips: Array[Vector2] = [ghost_dir]
	if ghost_dir.y == 0.0:
		tips.append(-ghost_dir)
	for d: Vector2 in tips:
		var tip := home + d * (STICK_R + 6.0)
		draw_colored_polygon(PackedVector2Array([tip + d * 14.0, tip + n * 12.0, tip - n * 12.0]), Color(1, 1, 1, 0.8))
	draw_circle(at, KNOB_R, Color(0.62, 0.86, 1.0, 0.55 * a))
	draw_arc(at, KNOB_R, 0, TAU, 40, Color(1, 1, 1, 0.9 * a), 4, true)
	draw_circle(at, 9.0, Color(1, 1, 1, 0.9 * a))
