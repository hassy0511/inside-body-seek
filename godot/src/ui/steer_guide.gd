extends Control
## はじめての そうじゅうの てびき。HUD の ひだり（ハートの 下）に 小さく 出す。ピコの ふきだしにも ミクロごうにも かからない。
## キーは 字の やじるしで なく 形で えがく（ブラウザ版の フォントに 無い 字は 四角に 化ける）。タッチの ときは タッチの 絵。
## 2 つの 形：
##  ひろい 場所（mode "wide"）：「むきを かえる」（ひだり／みぎ）と「すすむ」（うえ）を どちらも やったら 消えて、
##    セーブに「見た」と 書く（steer_guide_seen。もう 出さない）。絵は まわる 弧。
##  くだの 場所（mode "tube"）：船は みちに そって はこばれ、ひだり・みぎは よこへ ずれる だけ（まわらない）。
##    行は その 場所で できる ことだけ（SaveData.TUBE_SKILLS）："slide" ひだり・みぎ：よこへ うごく ／ "speed" うえ：はやく すすむ
##    （しょくどうの なみ（"waves"）では ↑ が きかないので "speed" の 行は 出さない）。
##    行は やった しゅんかんに セーブの tube_skills に 書く（SaveData.mark_tube_skill）。つぎの くだでは まだ やって いない 行だけ
##    出す（しょくどうで よこを おぼえた 子は、しょうちょうで「うえ：はやく」だけ）。ひろい 場所の「見た」とは べつ。
##    絵は 上から 見た 船と くだの かべ 2 本、よこへ ずれた うすい 船（むきは そのまま）。

const T := preload("res://src/ui/ui_theme.gd")
const POS := Vector2(24, 132)
const SIZE := Vector2(270, 196)   # 小さく、少し すける（ひだりの は（歯）や てきが うしろに 見える）
const KEY := 38.0
const ART_H := 88.0
const EDGE := Color(0.35, 0.25, 0.3)
const DONE := Color(0.3, 0.62, 0.42)

const TUBE_W := 44.0            # くだの 絵の はばの はんぶん
const WALL := Color(0.86, 0.42, 0.5)
const TUBE_FLOOR := Color(1.0, 0.86, 0.88, 0.9)

var touch := false
var turned := false
var forward := false
var mode := "wide"              # "wide"（ひろい 場所）／ "tube"（くだの 場所）
var wave := false               # くだで なみに はこばれる（しょくどう。"speed" の 行は 出ない）
var rows: Array[String] = []    # くだの ときの 行（TUBE_SKILLS の うち、まだ やって いない もの）
var ticked := {}                # くだの ときの やった 行
var _closing := false
var _rows: Array[Label] = []
var _art: Control


## 出す ときか：ひろい 場所は まだ 見て いない とき。くだの 場所は まだ やって いない 行が ある とき
static func wanted(stage: Dictionary) -> bool:
	if is_tube(stage):
		return not new_tube_rows(stage).is_empty()
	return not SaveData.steer_guide_seen()


static func is_tube(stage: Dictionary) -> bool:
	return stage.get("kind", "arena") == "tube"


## その くだで できる こと（なみに はこばれる 場所は ↑ が きかない）
static func tube_rows(stage: Dictionary) -> Array[String]:
	var out: Array[String] = ["slide"]
	if not stage.has("waves"):
		out.append("speed")
	return out


## その くだで できて、まだ やった ことの ない こと（てびきの 行）
static func new_tube_rows(stage: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for r in tube_rows(stage):
		if not SaveData.tube_skill_done(r):
			out.append(r)
	return out


func setup(on_touch: bool, stage := {}) -> void:
	touch = on_touch
	if is_tube(stage):
		mode = "tube"
		wave = stage.has("waves")
		rows = new_tube_rows(stage)


func _ready() -> void:
	name = "SteerGuide"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	position = POS
	size = SIZE
	var panel := PanelContainer.new()
	panel.size = SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", T.rounded(Color(1, 1, 1, 0.72), 20, 4, T.YELLOW))
	add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)
	vb.add_child(T.label(title(), 18, Color(0.55, 0.42, 0.1)))
	_art = Control.new()
	_art.custom_minimum_size = Vector2(SIZE.x - 44, art_h())
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_art)
	vb.add_child(_art)
	for t in texts():
		var l := T.label(t, 18, T.INK)
		l.add_theme_font_override("font", Game.font_regular)
		vb.add_child(l)
		_rows.append(l)
	if mode == "tube":
		# 行の かずで 高さが かわる（1 行の ときは ひくい）
		panel.reset_size()
		size = Vector2(SIZE.x, maxf(panel.get_combined_minimum_size().y, panel.size.y))
		panel.size = size


## 上の 題（くだ：はこばれる ことを ひとめで）
func title() -> String:
	if mode == "tube":
		return "なみが はこんで くれるよ" if wave else "ながれに のって すすむよ"
	return "そうじゅうの しかた"


## 絵の 高さ：キーボードの くだで ↑ の キーが ない ときは 1 だん
func art_h() -> float:
	if mode == "tube" and not touch and not rows.has("speed"):
		return KEY + 8.0
	return ART_H


## くだの とき：行 r を 出して いるか（level.gd が「よこに うごかす」ヒントを 出さないか きめる）
func teaching(r: String) -> bool:
	return mode == "tube" and rows.has(r) and not ticked.has(r) and not _closing


## 出す 文（テストが 文の きまりを 見る）
func texts() -> Array[String]:
	if mode == "tube":
		var out: Array[String] = []
		for r in rows:
			out.append(tube_text(r, touch))
		return out
	if touch:
		return ["よこに ひく：むきを かえる", "うえに ひく：まえへ すすむ"]
	return ["ひだり・みぎ：むきを かえる", "うえ：まえへ すすむ"]


func _process(delta: float) -> void:
	# 左上の よみだし（口の だえき・しょくどうの なみ。"RideReadout"）が あれば その 下へ（あとから できる）
	var ro := get_parent().get_node_or_null("RideReadout") as Control if get_parent() != null else null
	if ro != null and ro.visible:
		position.y = maxf(POS.y, ro.position.y + maxf(ro.size.y, ro.get_combined_minimum_size().y) * 1.08 + 8.0)
	if _closing:
		modulate.a = maxf(modulate.a - delta * 2.5, 0.0)
		if modulate.a <= 0.0:
			queue_free()
		return
	if mode == "tube":
		_process_tube()
		return
	var was := [turned, forward]
	if Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right"):
		turned = true
	if Input.is_action_pressed("move_up"):
		forward = true
	if [turned, forward] != was:
		_rows[0].add_theme_color_override("font_color", DONE if turned else T.INK)
		_rows[1].add_theme_color_override("font_color", DONE if forward else T.INK)
		_art.queue_redraw()
	if turned and forward:
		SaveData.mark_steer_guide_seen()
		_closing = true


static func tube_text(r: String, on_touch: bool) -> String:
	if r == "slide":
		return "よこに ひく：よこへ うごく" if on_touch else "ひだり・みぎ：よこへ うごく"
	return "うえに ひく：はやく すすむ" if on_touch else "うえ：はやく すすむ"


## くだ：やった 行を みどりに して、その ときに セーブへ（つぎの くだでは 出さない）。ぜんぶ やったら 消える
func _process_tube() -> void:
	var got: Array[String] = []
	if Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right"):
		got.append("slide")
	if Input.is_action_pressed("move_up"):
		got.append("speed")
	var changed := false
	for r in got:
		if rows.has(r) and not ticked.has(r):
			ticked[r] = true
			SaveData.mark_tube_skill(r)
			_rows[rows.find(r)].add_theme_color_override("font_color", DONE)
			changed = true
	if changed:
		_art.queue_redraw()
	if ticked.size() >= rows.size():
		_closing = true


func is_closing() -> bool:
	return _closing


func _draw_art() -> void:
	if mode == "tube":
		if touch:
			_draw_tube_touch()
		else:
			_draw_tube_keys()
	elif touch:
		_draw_touch()
	else:
		_draw_keys()


## キーボード：← → ↑ の キーの 形（やじるしは 三角）。やった ほうは みどりの ふち
func _draw_keys() -> void:
	var w := _art.size.x
	var mid := w * 0.5
	var low := ART_H - KEY - 4.0
	_key(Vector2(mid - KEY * 1.6 - KEY * 0.5, low), Vector2.LEFT, turned)
	_key(Vector2(mid + KEY * 1.6 - KEY * 0.5, low), Vector2.RIGHT, turned)
	_key(Vector2(mid - KEY * 0.5, low - KEY - 4.0), Vector2.UP, forward)
	# まわる しるし（ミクロごうの 上から 見た 形 ＋ まわる 弧）
	var c := Vector2(mid, low + KEY * 0.5)
	_art.draw_arc(c, 18.0, PI * 0.75, PI * 2.25, 20, EDGE, 3.0, true)
	_art.draw_colored_polygon(PackedVector2Array([c + Vector2(-7, -5), c + Vector2(0, -14), c + Vector2(7, -5)]), Color("#FCC738"))
	_art.draw_polyline(PackedVector2Array([c + Vector2(-7, -5), c + Vector2(0, -14), c + Vector2(7, -5), c + Vector2(-7, -5)]), EDGE, 2.0, true)


func _key(pos: Vector2, dir: Vector2, done: bool) -> void:
	var r := Rect2(pos, Vector2(KEY, KEY))
	_art.draw_style_box(T.rounded(Color.WHITE, 10, 4, DONE if done else EDGE), r)
	var c := r.get_center()
	var a := dir * 12.0
	var n := dir.orthogonal() * 10.0
	_art.draw_colored_polygon(PackedVector2Array([c + a, c - a * 0.6 + n, c - a * 0.6 - n]), DONE if done else EDGE)


## タッチ：ひだりの まる（スティック）と、よこ・うえへ ひく やじるしの 形
func _draw_touch() -> void:
	var c := Vector2(_art.size.x * 0.5, ART_H - 40.0)
	_art.draw_circle(c, 36.0, Color(1, 1, 1, 0.6))
	_art.draw_arc(c, 36.0, 0, TAU, 40, EDGE, 3.0, true)
	_art.draw_circle(c, 16.0, Color(0.62, 0.86, 1.0))
	_art.draw_arc(c, 16.0, 0, TAU, 24, EDGE, 3.0, true)
	for d in [Vector2.LEFT, Vector2.RIGHT]:
		_arrow(c + d * 54.0, d, turned)
	_arrow(c + Vector2.UP * 30.0, Vector2.UP, forward)


func _arrow(at: Vector2, dir: Vector2, done: bool) -> void:
	var col := DONE if done else EDGE
	var n := dir.orthogonal()
	_art.draw_line(at - dir * 14.0, at + dir * 2.0, col, 6.0, true)
	_art.draw_colored_polygon(PackedVector2Array([at + dir * 14.0, at + n * 10.0, at - n * 10.0]), col)


## くだ キーボード：← [くだの 中の 船] → の ならび（↑ は 船の 上）。キーの ならびは ほんものの キーと 同じ
func _draw_tube_keys() -> void:
	var mid := _art.size.x * 0.5
	var h := art_h()
	var low := h - KEY - 4.0
	var tube := Rect2(mid - TUBE_W, low - 2.0, TUBE_W * 2.0, KEY + 6.0)
	_draw_tube(tube)
	if rows.has("slide"):
		_key(Vector2(mid - TUBE_W - 8.0 - KEY, low), Vector2.LEFT, ticked.has("slide"))
		_key(Vector2(mid + TUBE_W + 8.0, low), Vector2.RIGHT, ticked.has("slide"))
	if rows.has("speed"):
		_key(Vector2(mid - KEY * 0.5, low - KEY - 4.0), Vector2.UP, ticked.has("speed"))


## くだ タッチ：ひだりに スティックの まる（よこ・うえへ ひく やじるし）、みぎに くだの 中の 船
func _draw_tube_touch() -> void:
	var w := _art.size.x
	var c := Vector2(w * 0.3, ART_H - 40.0)
	_art.draw_circle(c, 32.0, Color(1, 1, 1, 0.6))
	_art.draw_arc(c, 32.0, 0, TAU, 40, EDGE, 3.0, true)
	_art.draw_circle(c, 14.0, Color(0.62, 0.86, 1.0))
	_art.draw_arc(c, 14.0, 0, TAU, 24, EDGE, 3.0, true)
	if rows.has("slide"):
		for d in [Vector2.LEFT, Vector2.RIGHT]:
			_arrow(c + d * 48.0, d, ticked.has("slide"))
	if rows.has("speed"):
		_arrow(c + Vector2.UP * 26.0, Vector2.UP, ticked.has("speed"))
	_draw_tube(Rect2(w * 0.78 - TUBE_W, 4.0, TUBE_W * 2.0, ART_H - 8.0))


## 上から 見た くだ：ゆか（うすい ピンク）と かべ 2 本。まん中に 船（まえ ＝ 上）、
## よこへ ずれた うすい 船（むきは そのまま ＝ まわらない）と よこの やじるし。なみの ときは 船の うしろに なみ
func _draw_tube(r: Rect2) -> void:
	_art.draw_rect(r, TUBE_FLOOR)
	_art.draw_line(r.position, r.position + Vector2(0, r.size.y), WALL, 5.0, true)
	_art.draw_line(r.position + Vector2(r.size.x, 0), r.end, WALL, 5.0, true)
	var c := r.get_center() + Vector2(0, -8.0 if wave and r.size.y < 60.0 else -3.0)   # なみの ときは 船の うしろ（下）に なみ
	if wave:
		var pts := PackedVector2Array()
		for i in 17:
			var x := r.position.x + 4.0 + (r.size.x - 8.0) * i / 16.0
			pts.append(Vector2(x, r.end.y - 5.0 + sin(i * 1.1) * 2.5))
		_art.draw_polyline(pts, Color(0.93, 0.42, 0.5), 3.0, true)
	elif r.size.y > 60.0:
		# ながれ（まえへ はこばれる）：うすい くの字の やじるし
		for y in [r.position.y + 12.0, r.end.y - 12.0]:
			var k := Vector2(c.x, y)
			_art.draw_polyline(PackedVector2Array([k + Vector2(-8, 4), k + Vector2(0, -3), k + Vector2(8, 4)]), Color(WALL, 0.6), 2.5, true)
	if rows.has("slide") or not rows.has("speed"):
		var col := DONE if ticked.has("slide") else EDGE
		var ghost := Color(EDGE, 0.35)
		for sx in [-1.0, 1.0]:
			_ship(c + Vector2(sx * 27.0, 0), ghost, false)
		var ay := c.y + 13.0
		_art.draw_line(Vector2(c.x - 30.0, ay), Vector2(c.x + 30.0, ay), col, 3.0, true)
		for sx in [-1.0, 1.0]:
			var tip := Vector2(c.x + sx * 36.0, ay)
			_art.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-sx * 8.0, -6), tip + Vector2(-sx * 8.0, 6)]), col)
	_ship(c, EDGE, true)


## 上から 見た 船（まえ ＝ 上の 三角）
func _ship(c: Vector2, edge: Color, fill: bool) -> void:
	var pts := PackedVector2Array([c + Vector2(-9, 6), c + Vector2(0, -11), c + Vector2(9, 6)])
	if fill:
		_art.draw_colored_polygon(pts, Color("#FCC738"))
	pts.append(pts[0])
	_art.draw_polyline(pts, edge, 2.0, true)
