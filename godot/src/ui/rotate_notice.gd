extends CanvasLayer
## たてに もった タブレット（窓が よこより たかい）の しらせ：「よこに してね」。
## 窓が たてに なったら、していた ことを ぜんぶ 止めて（場面・流れの 画面・ポップアップ・おいわい）画面いっぱいに 出す。
## よこに もどったら 消えて、止める 前の ようすに もどす：ゲームの 一時停止（ポーズ中は ポーズの まま）、フォーカス、
## 押して いた キーと タッチは はなした ことに する（スティックを 押した まま たてに した 船が、もどって ひとりで まがらない）。
## - 止めかた：ツリーの 一時停止 ＋ UILayer・OverlayLayer の 処理を 止める（画面の Tween も 止まる）。しらせは いつも 動く。
## - 入力は しらせが _input で ぜんぶ うけとる（下の ボタンには とどかない）。
## - テストの 窓（ヘッドレス 64×64、撮影 1280×720）では 出ない。テストは force で 出す。
## 絵は コードで 描く（タブレットが よこに たおれる。絵の 発注は まだ）。

const T := preload("res://src/ui/ui_theme.gd")
const LAYER := 120
const TEXT := "よこに してね"
const BG := Color(1.0, 0.85, 0.88)        # タイトルと 同じ ピンク
const BG_LOW := Color(1.0, 0.78, 0.84)
const CYCLE := 2.8                          # たおれる 動きの 1 回の 秒

## テスト・撮影用：-1 窓の 形で きめる、0 出さない、1 出す
var force := -1
var shown := false
var _was_paused := false
var _focus: Control = null
var _modes: Dictionary = {}                 # 止めた CanvasLayer → 前の process_mode
var _view: Control = null
var _label: Label = null
var _t := 0.0


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().size_changed.connect(refresh)
	refresh.call_deferred()


## 窓が たて長か（よこより たかい）
func upright_window() -> bool:
	if force >= 0:
		return force == 1
	var s := get_window().size
	return s.y > s.x


## 窓の 形を 見て 出す・消す（窓の 大きさが 変わる たびと、テストが force を 変えた あと）
func refresh() -> void:
	var want := upright_window()
	if want and not shown:
		_show()
	elif not want and shown:
		_hide()
	elif shown:
		_stop_layers()   # はじめから たてで、画面の 入れものが あとから できた とき


func _stop_layers() -> void:
	for l in [Game.ui_layer, Game.overlay_layer]:
		if l != null and is_instance_valid(l) and not _modes.has(l):
			_modes[l] = l.process_mode
			l.process_mode = Node.PROCESS_MODE_DISABLED


func _show() -> void:
	shown = true
	var tree := get_tree()
	_was_paused = tree.paused
	_focus = get_viewport().gui_get_focus_owner()
	_release_inputs()
	tree.paused = true
	_modes.clear()
	_stop_layers()
	_build()
	visible = true


func _hide() -> void:
	shown = false
	visible = false
	if _view != null and is_instance_valid(_view):
		_view.queue_free()
	_view = null
	_label = null
	for l in _modes.keys():
		if is_instance_valid(l):
			l.process_mode = _modes[l]
	_modes.clear()
	_release_inputs()
	get_tree().paused = _was_paused
	if _focus != null and is_instance_valid(_focus) and _focus.is_visible_in_tree():
		_focus.grab_focus()
	_focus = null


## ゲームの 入力を ぜんぶ はなした ことに する（キーが まだ 押されて いても、押しなおす まで うごかない）
func _release_inputs() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down", "action", "dash"]:
		if InputMap.has_action(a):
			Input.action_release(a)


func _build() -> void:
	_view = Control.new()
	_view.name = "RotateNotice"
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	if Game.theme != null:
		_view.theme = Game.theme
	_view.draw.connect(_draw_view)
	add_child(_view)
	_label = T.label(TEXT, 72, T.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_label.name = "RotateText"
	_label.add_theme_color_override("font_outline_color", Color.WHITE)
	_label.add_theme_constant_override("outline_size", 14)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(_label)
	_t = 0.0
	_layout()
	_view.resized.connect(_layout)


func _layout() -> void:
	if _view == null or _label == null:
		return
	var sz := _view.size
	_label.size = Vector2(sz.x, 110)
	_label.position = Vector2(0, _tablet_center().y + _tablet_size().y * 0.62 + 20.0)


## タブレットの 大きさ（たてに した とき。画面の 短い ほうの 4 わり くらい）
func _tablet_size() -> Vector2:
	var s := minf(_view.size.x, _view.size.y)
	return Vector2(0.36, 0.5) * s


## タブレットの まん中（タブレットと 下の 字を 合わせて 画面の まん中に）
func _tablet_center() -> Vector2:
	return Vector2(_view.size.x * 0.5, _view.size.y * 0.5 - 70.0)


## いまの かたむき（0 ＝ たて、1 ＝ よこ）：たてで まつ → たおれる → よこで まつ
func tilt() -> float:
	var u := fmod(_t, CYCLE) / CYCLE
	if u < 0.25:
		return 0.0
	if u < 0.55:
		var k := (u - 0.25) / 0.3
		return k * k * (3.0 - 2.0 * k)
	return 1.0


func _process(delta: float) -> void:
	if not shown or _view == null:
		return
	_t += delta
	_view.queue_redraw()


func _draw_view() -> void:
	var sz := _view.size
	_view.draw_rect(Rect2(Vector2.ZERO, sz), BG)
	_view.draw_rect(Rect2(0, sz.y * 0.62, sz.x, sz.y * 0.38), BG_LOW)
	var ts := _tablet_size()
	var c := _tablet_center()
	var k := tilt()
	# まわる 向きの 矢印（タブレットの 右上に 弧と 矢じり）
	var ar := ts.y * 0.66
	var a0 := -PI * 0.5 - 0.15
	var a1 := -0.15
	_view.draw_arc(c, ar, a0, a1, 40, Color(1, 1, 1, 0.9), 22.0, true)
	_view.draw_arc(c, ar, a0, a1, 40, T.PINK.darkened(0.15), 12.0, true)
	var tip := c + Vector2(cos(a1), sin(a1)) * ar
	var tangent := Vector2(-sin(a1), cos(a1))
	var normal := Vector2(cos(a1), sin(a1))
	var head := PackedVector2Array([tip + tangent * 30.0, tip - normal * 26.0 - tangent * 4.0, tip + normal * 26.0 - tangent * 4.0])
	_view.draw_colored_polygon(head, T.PINK.darkened(0.15))
	# タブレット（こい ふち・水色の 画面・ボタンの 点）。たてから よこへ たおれる
	_view.draw_set_transform(c, k * PI * 0.5, Vector2.ONE)   # 矢印と 同じ 向き（とけいまわり）に たおれる
	var body := StyleBoxFlat.new()
	body.bg_color = T.INK
	body.set_corner_radius_all(int(ts.x * 0.12))
	body.shadow_color = Color(0.2, 0.1, 0.15, 0.25)
	body.shadow_size = 10
	body.shadow_offset = Vector2(0, 8)
	_view.draw_style_box(body, Rect2(-ts * 0.5, ts))
	var inset := ts.x * 0.08
	var scr := StyleBoxFlat.new()
	scr.bg_color = T.SKY if k < 1.0 else T.MINT
	scr.set_corner_radius_all(int(ts.x * 0.05))
	_view.draw_style_box(scr, Rect2(-ts * 0.5 + Vector2(inset, inset * 1.6), ts - Vector2(inset * 2.0, inset * 3.2)))
	_view.draw_circle(Vector2(0, ts.y * 0.5 - inset * 0.8), inset * 0.35, Color(1, 1, 1, 0.7))
	_view.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# よこに なったら 画面に にこにこ（よこが 正しい。顔は まっすぐ）
	if k >= 1.0:
		var e := ts.x * 0.12
		_view.draw_circle(c + Vector2(-e, -e * 0.9), e * 0.35, T.INK)
		_view.draw_circle(c + Vector2(e, -e * 0.9), e * 0.35, T.INK)
		_view.draw_arc(c + Vector2(0, -e * 0.2), e * 1.1, 0.25, PI - 0.25, 20, T.INK, e * 0.3, true)
	_view.set_meta("ui_drawn", {"tablet": Rect2(c - ts * 0.5, ts), "tilt": k})


## しらせが 出て いる あいだ、入力は ぜんぶ ここで とめる（下の ボタン・船には とどけない）
func _input(event: InputEvent) -> void:
	if shown:
		get_viewport().set_input_as_handled()
