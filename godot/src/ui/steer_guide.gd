extends Control
## はじめての そうじゅうの てびき。HUD の ひだり（ハートの 下）に 小さく 出す。ピコの ふきだしにも ミクロごうにも かからない。
## キーは 字の やじるしで なく 形で えがく（ブラウザ版の フォントに 無い 字は 四角に 化ける）。タッチの ときは タッチの 絵。
## 2 つの 形：
##  ひろい 場所（mode "wide"）：行は「むきを かえる」（ひだり／みぎ）・「まえへ すすむ」（うえ）・「うつ」（スペース／タッチの ボタン。
##    うてる てきが いる 場所だけ）。キーの 絵 ＋ みじかい 文の 行。やった 行は みどりに なって、すこし あとで たたむ。
##    「うつ」の 行は てきが 船の まえに いて うてば あたる とき（Level._aim_now()）に 光る（タッチは 本物の ボタンの まわりも）。
##    はじめて うつまで。ぜんぶ やったら 小さい しるし（キーの 絵 だけ。MINI）に なって のこる。「はさまっちゃった」
##    （まよって いる）と、また ひらく（REOPEN_SEC 秒）。むきと すすむを やったら セーブに「見た」と 書く
##    （steer_guide_seen。つぎの 場面からは 出さない）。
##  くだの 場所（mode "tube"）：船は みちに そって はこばれ、ひだり・みぎは よこへ ずれる だけ（まわらない）。
##    行は その 場所で できる ことだけ（SaveData.TUBE_SKILLS）："slide" ひだり・みぎ：よこへ うごく ／ "speed" うえ：はやく すすむ
##    （しょくどうの なみ（"waves"）では ↑ が きかないので "speed" の 行は 出さない）。
##    行は やった しゅんかんに セーブの tube_skills に 書く（SaveData.mark_tube_skill）。つぎの くだでは まだ やって いない 行だけ
##    出す（しょくどうで よこを おぼえた 子は、しょうちょうで「うえ：はやく」だけ）。ひろい 場所の「見た」とは べつ。
##    絵は 上から 見た 船と くだの かべ 2 本、よこへ ずれた うすい 船（むきは そのまま）。

const T := preload("res://src/ui/ui_theme.gd")
const TouchControls := preload("res://src/ui/touch_controls.gd")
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
var _panel: PanelContainer
# ひろい 場所の 行
const WIDE_W := 252.0
const ROW_ICON := 92.0          # 行の キーの 絵の はば
const ROW_FOLD := 0.9           # やった 行が みどりに なって から たたむ までの 秒
const REOPEN_SEC := 6.0
const MINI_KEY := 24.0
const LIT := Color(1.0, 0.82, 0.25)
var fire := false               # うつ 行が ある（うてる てきの いる 場所）
var fired := false
var fire_lit := false           # いま 光って いる（テストが 見る）
var fire_lit_frames := 0        # 光った コマの 数（テストが 見る）
var _wide_rows: Dictionary = {} # "turn"／"forward"／"fire" → {"box": HBox, "icon": Control, "label": Label, "done_t": 秒（−1 ＝ まだ）}
var _mini: Control = null
var _reopen := 0.0
var reopens := 0                # まよって また ひらいた 回数（テストが 見る）
var _glow_t := 0.0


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
	_panel = panel
	if mode == "wide":
		_build_wide()
		Game.said.connect(_on_said)
		return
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


## 行 r を いま 出して いるか（level.gd が 同じ ことを ふきだしで 言わないか きめる："unless": "steered" の ヒント）。
## くだ：r は "slide"／"speed"。ひろい 場所：r は "steer"（むき・すすむの 行の どちらかを まだ やって いない あいだ）
func teaching(r: String) -> bool:
	if mode == "tube":
		return rows.has(r) and not ticked.has(r) and not _closing
	return r == "steer" and not (turned and forward)


## 出す 文（テストが 文の きまりを 見る）
func texts() -> Array[String]:
	if mode == "tube":
		var out: Array[String] = []
		for r in rows:
			out.append(tube_text(r, touch))
		return out
	var w: Array[String] = ["むきを かえる", "まえへ すすむ"]
	if fire:
		w.append(fire_text())
	return w


## うつ 行の 文（うつ ものの 名前は タッチの ボタンと 同じ：TouchControls.SHOT_WORD）
static func fire_text() -> String:
	return "%sを うつ" % TouchControls.SHOT_WORD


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
	_process_wide(delta)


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


## くだ：ぜんぶ やって 消えて いく。ひろい 場所：むきと すすむを やった（もう 小さく なる。セーブに「見た」）
func is_closing() -> bool:
	return _closing or (mode == "wide" and turned and forward)


# ---------------------------------------------------------------- ひろい 場所（行の 形）
## うてる てきが いる 場所か（いま Level に いる、うてる てき）
func _has_targets() -> bool:
	var lvl = Game.level
	if lvl == null or not is_instance_valid(lvl):
		return false
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e) and e.get("targetable") != false:
			return true
	return false


func _build_wide() -> void:
	fire = _has_targets()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(vb)
	var tl := T.label(title(), 18, Color(0.55, 0.42, 0.1))
	tl.name = "Title"
	vb.add_child(tl)
	var keys: Array[String] = ["turn", "forward"]
	if fire:
		keys.append("fire")
	var tx := texts()
	for i in keys.size():
		var k := keys[i]
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := Control.new()
		ic.custom_minimum_size = Vector2(ROW_ICON, KEY)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.draw.connect(_draw_row_icon.bind(ic, k))
		hb.add_child(ic)
		var l := T.label(tx[i], 18, T.INK)
		l.add_theme_font_override("font", Game.font_regular)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(l)
		vb.add_child(hb)
		_rows.append(l)
		_wide_rows[k] = {"box": hb, "icon": ic, "label": l, "done_t": -1.0}
	# 小さい しるし（ぜんぶ やった あと）：キーの 絵 だけ
	_mini = Control.new()
	_mini.name = "Mini"
	_mini.custom_minimum_size = Vector2(_mini_w(), MINI_KEY + 4.0)
	_mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini.visible = false
	_mini.draw.connect(_draw_mini)
	vb.add_child(_mini)
	_fit_wide()


## 行の かずで 大きさが かわる（パネルと この Control の 大きさを 中身に 合わせる。hud_rects が この 四角を 見る）
func _fit_wide() -> void:
	_panel.size = Vector2.ZERO
	_panel.reset_size()
	var min_w := WIDE_W if not is_mini() else 0.0
	_panel.size = Vector2(maxf(_panel.get_combined_minimum_size().x, min_w), _panel.get_combined_minimum_size().y)
	size = _panel.size


func _row_done(k: String) -> bool:
	match k:
		"turn":
			return turned
		"forward":
			return forward
		"fire":
			return fired
	return true


## 小さい しるしに なって いるか（テストが 見る）
func is_mini() -> bool:
	return _mini != null and _mini.visible


## 見えて いる 行（テストが 見る）
func open_rows() -> Array[String]:
	var out: Array[String] = []
	for k in _wide_rows:
		if (_wide_rows[k]["box"] as Control).visible:
			out.append(k)
	return out


func _process_wide(delta: float) -> void:
	var was := [turned, forward, fired]
	if Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right"):
		turned = true
	if Input.is_action_pressed("move_up"):
		forward = true
	var lvl = Game.level
	if fire and lvl != null and is_instance_valid(lvl) and int(lvl.get("shots")) > 0:
		fired = true
	if turned and forward and not SaveData.steer_guide_seen():
		SaveData.mark_steer_guide_seen()
	# うつ 行の 光：てきが まえに いて、まだ うって いない
	var lit := fire and not fired and lvl != null and is_instance_valid(lvl) and lvl.has_method("_aim_now") and lvl._aim_now() != null
	if lit:
		fire_lit_frames += 1
		_glow_t += delta
	if lit != fire_lit:
		fire_lit = lit
		if not lit:
			_glow_t = 0.0
	var tc: Control = Game.touch_controls
	if tc != null and is_instance_valid(tc) and "glow" in tc:
		tc.glow = (0.45 + 0.55 * absf(sin(_glow_t * 6.0))) if (lit and touch) else 0.0
	var changed := [turned, forward, fired] != was
	# やった 行：みどりに して ROW_FOLD 秒 あとに たたむ（また ひらいて いる あいだは たたまない）
	var relayout := false
	_reopen = maxf(_reopen - delta, 0.0)
	for k in _wide_rows:
		var r: Dictionary = _wide_rows[k]
		var done := _row_done(k)
		(r["label"] as Label).add_theme_color_override("font_color", DONE if done else T.INK)
		if done and float(r["done_t"]) < 0.0:
			r["done_t"] = 0.0
		elif done:
			r["done_t"] = float(r["done_t"]) + delta
		var show := not done or float(r["done_t"]) < ROW_FOLD or _reopen > 0.0
		if (r["box"] as Control).visible != show:
			(r["box"] as Control).visible = show
			relayout = true
		(r["icon"] as Control).queue_redraw()
	var mini := open_rows().is_empty()
	if mini != _mini.visible:
		_mini.visible = mini
		(_panel.get_child(0).get_node("Title") as Control).visible = not mini
		relayout = true
	if mini:
		_mini.queue_redraw()
	if relayout or changed:
		_fit_wide()


## まよって いる（はさまった）：また ぜんぶ の 行を ひらく
func _on_said(text: String) -> void:
	if text.begins_with("はさまっちゃった") or text.begins_with("あれ？ ぬけられない"):
		_reopen = REOPEN_SEC
		reopens += 1


func _mini_w() -> float:
	return (MINI_KEY + 4.0) * (4.0 if fire else 3.0) + (MINI_KEY if fire else 0.0) + 8.0


## 行の キーの 絵
func _draw_row_icon(ic: Control, k: String) -> void:
	var done := _row_done(k)
	var h := ic.size.y
	if touch:
		_draw_row_touch(ic, k, done)
		return
	match k:
		"turn":
			_key_on(ic, Vector2(4, (h - KEY) * 0.5), Vector2.LEFT, done, KEY)
			_key_on(ic, Vector2(ROW_ICON - KEY - 4, (h - KEY) * 0.5), Vector2.RIGHT, done, KEY)
			# まわる しるし（まんなかの 弧）
			var c := Vector2(ROW_ICON * 0.5, h * 0.5 + 2.0)
			ic.draw_arc(c, 8.0, PI * 0.8, PI * 2.2, 14, EDGE, 2.5, true)
		"forward":
			_key_on(ic, Vector2((ROW_ICON - KEY) * 0.5, (h - KEY) * 0.5), Vector2.UP, done, KEY)
		"fire":
			var r := Rect2(Vector2(5, (h - KEY) * 0.5 + 2.0), Vector2(ROW_ICON - 10, KEY - 4.0))
			# 光る：キーが 黄色く なり、まわりが ちかちか（いま おせば あたる）
			if fire_lit:
				var a := 0.45 + 0.55 * absf(sin(_glow_t * 6.0))
				ic.draw_style_box(T.rounded(Color(LIT, a), 14, 0), r.grow(5.0))
			ic.draw_style_box(T.rounded(LIT if fire_lit else Color.WHITE, 10, 4, DONE if done else EDGE), r)
			var f: Font = Game.font_bold
			var w := f.get_string_size("スペース", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			ic.draw_string(f, Vector2(r.get_center().x - w * 0.5, r.get_center().y + 6.0), "スペース", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, DONE if done else EDGE)


## タッチの 行の 絵：スティックの まる と やじるし、うつ ボタンの まる
func _draw_row_touch(ic: Control, k: String, done: bool) -> void:
	var h := ic.size.y
	var col := DONE if done else EDGE
	match k:
		"turn", "forward":
			var c := Vector2(ROW_ICON * 0.5, h * 0.5)
			ic.draw_circle(c, 14.0, Color(1, 1, 1, 0.7))
			ic.draw_arc(c, 14.0, 0, TAU, 24, col, 2.5, true)
			ic.draw_circle(c, 6.0, Color(0.62, 0.86, 1.0))
			if k == "turn":
				for d in [Vector2.LEFT, Vector2.RIGHT]:
					_arrow_on(ic, c + d * 30.0, d, col)
			else:
				_arrow_on(ic, c + Vector2(28, 2), Vector2.UP, col)
		"fire":
			var c := Vector2(ROW_ICON * 0.5, h * 0.5)
			if fire_lit:
				ic.draw_circle(c, 19.0, Color(LIT, 0.45 + 0.55 * absf(sin(_glow_t * 6.0))))
			ic.draw_circle(c, 15.0, LIT if fire_lit else Color(0.6, 0.95, 1.0))
			ic.draw_arc(c, 15.0, 0, TAU, 24, col, 2.5, true)


func _key_on(ci: Control, pos: Vector2, dir: Vector2, done: bool, k: float) -> void:
	var r := Rect2(pos, Vector2(k, k))
	ci.draw_style_box(T.rounded(Color.WHITE, int(k * 0.26), 3 if k < 30.0 else 4, DONE if done else EDGE), r)
	var c := r.get_center()
	var a := dir * k * 0.3
	var n := dir.orthogonal() * k * 0.26
	ci.draw_colored_polygon(PackedVector2Array([c + a, c - a * 0.6 + n, c - a * 0.6 - n]), DONE if done else EDGE)


func _arrow_on(ci: Control, at: Vector2, dir: Vector2, col: Color) -> void:
	var n := dir.orthogonal()
	ci.draw_line(at - dir * 8.0, at + dir * 1.0, col, 4.0, true)
	ci.draw_colored_polygon(PackedVector2Array([at + dir * 9.0, at + n * 7.0, at - n * 7.0]), col)


## 小さい しるし：← ↑ → （と スペース）の 小さい キー
func _draw_mini() -> void:
	var y := 2.0
	var x := 4.0
	for d in [Vector2.LEFT, Vector2.UP, Vector2.RIGHT]:
		_key_on(_mini, Vector2(x, y), d, true, MINI_KEY)
		x += MINI_KEY + 4.0
	if fire:
		x += 6.0
		var r := Rect2(Vector2(x, y), Vector2(MINI_KEY * 2.0, MINI_KEY))
		_mini.draw_style_box(T.rounded(Color.WHITE, 6, 3, DONE), r)


func _draw_art() -> void:
	if touch:
		_draw_tube_touch()
	else:
		_draw_tube_keys()


func _key(pos: Vector2, dir: Vector2, done: bool) -> void:
	var r := Rect2(pos, Vector2(KEY, KEY))
	_art.draw_style_box(T.rounded(Color.WHITE, 10, 4, DONE if done else EDGE), r)
	var c := r.get_center()
	var a := dir * 12.0
	var n := dir.orthogonal() * 10.0
	_art.draw_colored_polygon(PackedVector2Array([c + a, c - a * 0.6 + n, c - a * 0.6 - n]), DONE if done else EDGE)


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
