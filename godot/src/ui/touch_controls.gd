extends Control
## タッチそうさ：左に丸いスティック、右に「おくすり」と「ダッシュ」のボタン。
## Input.action_press を使うので、プレイヤー側はキーボードと同じ扱いになる。
## ボタンは その 場面で できる ことだけ 出す（Level._touch_buttons が offer_shot・offer_dash を きめる。うつ ものが いない
## 場面に「おくすり」、なみの しょくどうに「ダッシュ」を 出さない）。出して いない ボタンの ところを おしても 何も おきない。
## button_rects() は 出して いない ボタンの 四角も かえす（ふきだしの 置き場が 場面ごとに かわらない。hud.gd が "action" を 使う）。
## スティックは いちど うごかすまで、手本の まる（ゴースト）が いえから うえへ すべる（ことばを 読まなくても うごかしかたが わかる）
## 見た目は 絵（W4-01 順 3：touch_stick_base・touch_stick_knob・touch_button_medicine・touch_button_dash）。絵の 丸は
## コードの 丸と 同じ 半径で、すけて 3D の 場面が 見える こさ（ART_ALPHA）。絵に 字は 無い：ボタンの 名前は 下の ふちの
## 小さい 名札に 書く（絵の あわ・山がたを かくさない）。絵が 無ければ 前からの コードの 丸と まん中の 字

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


## 絵（あれば）。ここで 持つ：_draw の 中で load しない（描いた あと 画面に 出る 前に 絵が 手ばなされる）
var _tex_base: Texture2D = null
var _tex_knob: Texture2D = null
var _tex_shot: Texture2D = null
var _tex_dash: Texture2D = null
## 絵の 1 辺 ÷ 絵の 中の 丸の 直径（測った 外形：台 239・つまみ 111.5・おくすり 182・ダッシュ 127.5 px）
const ART_BASE := 256.0 / 239.0
const ART_KNOB := 128.0 / 111.5
const ART_SHOT := 200.0 / 182.0
const ART_DASH := 140.0 / 127.5
## 絵の こさ [さわって いない, さわって いる]。台は 白い 面が 広いので うすく（下の 3D の 場面が 見える）、つまみと
## ボタンは しるしが 読める こさ。明るい い（胃）と 暗い 赤の しょくどう・けっかんの 上で 見て 決めた（記録 W4_01 15 章）
const ART_ALPHA := {"base": [0.34, 0.46], "knob": [0.78, 0.95], "shot": [0.85, 1.0], "dash": [0.85, 1.0]}
## 名札（ボタンの 下の ふちの 白い 小さい 札）：字の 大きさ・札の 高さ・ボタンの まん中から 札の まん中までの 割合（半径 1）
const PLATE_SHOT := {"size": 21, "h": 28.0, "at": 0.84}
const PLATE_DASH := {"size": 17, "h": 24.0, "at": 0.82}
## 絵の しるし（あわ・二重の 山がた）の 下の はし：ボタンの まん中から（丸の 半径 ＝ 1。絵から 測った）。名札は これより 下
const SIGN_END := {"action": 0.59, "dash": 0.48}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # 絵を 0.75〜0.85 倍に 縮めて 描く（.import は mipmaps あり）
	load_art()
	visible = should_show()


## 絵を 読む（_ready と、場面の はじめ：Game._ensure_touch_controls。T.art_off を 変えた あとの テスト・撮影も これで 合う）
func load_art() -> void:
	if has_meta("ui_art"):
		remove_meta("ui_art")   # 前の 絵の しるしを のこさない（絵を 無い ことに した あとの テスト）
	_tex_base = T.art("touch_stick_base")
	_tex_knob = T.art("touch_stick_knob")
	_tex_shot = T.art("touch_button_medicine")
	_tex_dash = T.art("touch_button_dash")
	queue_redraw()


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
	var held := 1 if _stick_touch >= 0 else 0
	if _tex_base != null:
		_pic(_tex_base, "touch_stick_base", sc, (STICK_R + 1.5) * ART_BASE, ART_ALPHA["base"][held])
	else:
		draw_circle(sc, STICK_R, Color(1, 1, 1, 0.22))
		draw_arc(sc, STICK_R, 0, TAU, 48, Color(1, 1, 1, 0.5), 3)
	if _tex_knob != null:
		_pic(_tex_knob, "touch_stick_knob", sc + _knob, KNOB_R * ART_KNOB, ART_ALPHA["knob"][held])
	else:
		draw_circle(sc + _knob, KNOB_R, Color(1, 1, 1, 0.6))
	if ghost_on:
		_draw_ghost(sc)
	if shot_alpha > 0.0:
		_draw_action(shot_alpha)
	if offer_dash:
		var dc := _dash_center()
		if _tex_dash != null:
			_pic(_tex_dash, "touch_button_dash", dc, 51.5 * ART_DASH, ART_ALPHA["dash"][1 if _dash_touch >= 0 else 0])
			_plate(dc, 50.0, "ダッシュ", PLATE_DASH, 1.0, 1.0)
		else:
			draw_circle(dc, 50, Color(1.0, 0.85, 0.4, 0.75 if _dash_touch >= 0 else 0.45))
			draw_arc(dc, 50, 0, TAU, 40, Color(1, 1, 1, 0.7), 3)
			draw_string(Game.font_bold, dc + Vector2(-38, 8), "ダッシュ", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, T.INK)
			T.note_drawn(self, {"word": "ダッシュ"})


## 絵 1 まい：まん中 c、絵の 1 辺の 半分 half（px）、こさ a。テストの ための しるし（T.mark_art）と 書きとめ（T.draw_pic）
func _pic(tex: Texture2D, name: String, c: Vector2, half: float, a: float) -> void:
	var side := Vector2(half, half) * 2.0
	T.mark_art(self, name, side)
	T.draw_pic(self, tex, Rect2(c - side * 0.5, side), Color(1, 1, 1, a))


## ボタンの 名札：下の ふちに のる 白い 角丸の 札と 字（絵の しるしの 下。ボタンの ふくらみ grow と こさ k に ついて いく）。
## 札の 四角は plate_rects() が 返す（テストが 絵の しるしに かからない ことを 見る）
func _plate(c: Vector2, r: float, word: String, cfg: Dictionary, grow: float, k: float) -> void:
	var box := _plate_box(c, r, word, cfg, grow)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.92 * k)
	sb.set_corner_radius_all(int(box.size.y * 0.5))
	sb.anti_aliasing = true
	draw_style_box(sb, box)
	var fs := int(round(float(cfg["size"]) * grow))
	var sw := Game.font_bold.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := box.position.y + (box.size.y + Game.font_bold.get_ascent(fs) - Game.font_bold.get_descent(fs)) * 0.5
	draw_string(Game.font_bold, Vector2(roundf(c.x - sw * 0.5), roundf(base)), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(T.INK, T.INK.a * k))
	T.note_drawn(self, {"word": word, "plate": box})


func _plate_box(c: Vector2, r: float, word: String, cfg: Dictionary, grow: float) -> Rect2:
	var fs := int(round(float(cfg["size"]) * grow))
	var w := Game.font_bold.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 22.0 * grow
	var h := float(cfg["h"]) * grow
	return Rect2(c.x - w * 0.5, c.y + r * grow * float(cfg["at"]) - h * 0.5, w, h)


## 名札の 四角（画面の 座標。絵が ある ときだけ。ふくらんで いない ときの 大きさ）
func plate_rects() -> Dictionary:
	var o := get_global_rect().position
	var out := {}
	if _tex_shot != null:
		var b := _plate_box(_action_center(), 75.0, SHOT_WORD, PLATE_SHOT, 1.0)
		out["action"] = Rect2(o + b.position, b.size)
	if _tex_dash != null:
		var b := _plate_box(_dash_center(), 50.0, "ダッシュ", PLATE_DASH, 1.0)
		out["dash"] = Rect2(o + b.position, b.size)
	return out


## 「いま うてるよ」の 黄色い わ：(まんなかの 半径, ふとさ)。外の ふちは 画面の はしから RING_EDGE px より 外へ 出さない
const RING_EDGE := 3.0
const RING_MIN := 4.0
func pulse_ring(ac: Vector2, r: float) -> Vector2:
	var inner := r + 2.0
	var room := minf(minf(size.x - ac.x, size.y - ac.y), minf(ac.x, ac.y)) - RING_EDGE
	var outer := maxf(minf(inner + PULSE_RING, room), inner + RING_MIN)
	return Vector2((inner + outer) * 0.5, outer - inner)


## うつ ボタン：pulse で ふくらみ、ふとい 黄色の わ（コードの 丸は 黄色も まざる）。glow（てびきの 光）は 細い わ
func _draw_action(k := 1.0) -> void:
	var ac := _action_center()
	var grow := 1.0 + PULSE_SCALE * pulse
	var r := 75.0 * grow
	var lit := Color(1.0, 0.82, 0.25)
	var on := pulse_on and offer_shot
	if _tex_shot != null:
		# 絵：ふくらみは 絵ごと。「いま うてるよ」の あいだは さわった ときと 同じ こさ（黄色は 外の わ だけ。絵の 上に 黄色を
		# かけると、水色の あわが 緑に、白い 面が 土色に なって、ふだんより くすんで 見えた：ためした）
		_pic(_tex_shot, "touch_button_medicine", ac, 76.5 * grow * ART_SHOT, ART_ALPHA["shot"][1 if _action_touch >= 0 or on else 0] * k)
	else:
		var fill := Color(0.6, 0.95, 1.0, 0.75 if _action_touch >= 0 else 0.45)
		if on:
			fill = fill.lerp(Color(lit, 0.85), 0.35 + 0.5 * pulse)
		fill.a *= k
		draw_circle(ac, r, fill)
		draw_arc(ac, r, 0, TAU, 48, Color(1, 1, 1, 0.7 * k), 3)
	if on:
		# わは 画面の はしで 切らない：外の ふちを 画面の 中（はしから RING_EDGE px）に とめ、ボタンとの あいだの はばで 描く。
		# 前は いちばん ふくらんだ とき 外の ふちが 右と 下で 画面を 4.5 px 出て、わの 右がわが ほそく 欠けて 見えた
		# （ボタンが 絵に なって 目に ついた）。ふくらむ ほど わは ほそく なる：ボタンが 黄色い わの 中で ふくらむ
		var ring := pulse_ring(ac, r)
		draw_arc(ac, ring.x, 0, TAU, 56, Color(lit, (0.6 + 0.4 * pulse) * k), ring.y, true)
		T.note_drawn(self, {"ring": ac, "outer": ring.x + ring.y * 0.5, "w": ring.y})
	elif glow > 0.0 and offer_shot:
		draw_arc(ac, 80, 0, TAU, 48, Color(lit, 0.9 * glow * k), 7, true)
	if _tex_shot != null:
		_plate(ac, 75.0, SHOT_WORD, PLATE_SHOT, grow, k)
		return
	var fs := int(round(24.0 * grow))
	var sw := Game.font_bold.get_string_size(SHOT_WORD, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(Game.font_bold, ac + Vector2(-roundf(sw * 0.5) + 2.0, roundf(fs * 0.42)), SHOT_WORD, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(T.INK, T.INK.a * k))
	T.note_drawn(self, {"word": SHOT_WORD})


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
