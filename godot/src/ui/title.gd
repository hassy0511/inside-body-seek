extends Control
## タイトル画面（ending_mode = true のときは エンディング）。

const T := preload("res://src/ui/ui_theme.gd")

var ending_mode := false
var _bubbles: Array = []
var _t := 0.0
var _keyvisual: Texture2D = null
## 「きろくを けす」の ボタンと、その かくにん画面（開いて いない ときは null。テストも 見る）
var reset_button: Button = null
var reset_dialog: Control = null
var reset_yes: Button = null      # かくにん画面の「けす」（ながおし。テストも 見る）
var _reset_prev: Control = null
## 「けす」は ながおし：HOLD_SEC 秒 おしつづけると けす（指でも キーでも）。とちゅうで はなすと 0 に もどる。
## 2 回 すばやく おす・決定を 2 回・決定を おしっぱなし では けさない（前は 2 回 タップで ほしも カードも きえた）
const HOLD_SEC := 1.5
var hold_t := 0.0                 # いま おしつづけて いる 秒（テストも 見る）
var _holding := false
var _hold_ring: Control = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 28:
		_bubbles.append({"x": randf(), "y": randf(), "r": randf_range(8, 40), "s": randf_range(0.02, 0.06)})
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	vb.anchor_left = 0.5
	vb.anchor_right = 0.5
	vb.anchor_top = 0.5
	vb.anchor_bottom = 0.5
	vb.offset_left = -420
	vb.offset_right = 420
	vb.offset_top = -260
	vb.offset_bottom = 260
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 18)
	add_child(vb)

	# 納品された絵（docs/art_orders/W4_01_UI.md）：背景・ロゴ・はなちゃん。無ければ コードで描く仮の見た目
	_keyvisual = T.art("title_keyvisual")

	if ending_mode:
		var p := PanelContainer.new()
		var pv := VBoxContainer.new()
		pv.add_theme_constant_override("separation", 14)
		p.add_child(pv)
		var hana := T.art_rect("hana_fullbody_happy", Vector2(240, 360))
		if hana:
			hana.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
			hana.anchor_top = 1.0
			hana.anchor_bottom = 1.0
			hana.offset_left = 30
			hana.offset_right = 270
			hana.offset_top = -380
			hana.offset_bottom = -20
			add_child(hana)
			move_child(hana, 0)
		pv.add_child(T.label("おめでとう！ ぜんぶ クリア！", 40, T.INK, HORIZONTAL_ALIGNMENT_CENTER))
		var body := T.label(EpisodeDB.ENDING, 26)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_override("font", Game.font_regular)
		pv.add_child(body)
		pv.add_child(T.label("あつめた ほし： %d / %d" % [SaveData.total_stars(), EpisodeDB.EPISODES.size() * 3], 26, T.INK, HORIZONTAL_ALIGNMENT_CENTER))
		vb.add_child(p)
		var back := T.button("タイトルへ", 30)
		back.pressed.connect(func(): Game.show_title())
		vb.add_child(back)
		back.grab_focus()
		Sfx.play("clear")
		return

	var logo := T.art_rect("title_logo", Vector2(520, 228))
	if logo:
		# 絵は 0.325 倍に 縮めて 出す：mipmaps つきの 線形（.import は mipmaps あり）で ふちを なめらかに
		logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		vb.add_child(logo)
	else:
		var title := T.label("からだのなか", 72, T.INK, HORIZONTAL_ALIGNMENT_CENTER)
		vb.add_child(title)
		var title2 := T.label("だいぼうけん", 72, Color(0.9, 0.35, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
		vb.add_child(title2)
	var sub := T.label("ちいさくなって からだのなかを たんけんしよう！", 24, Color(0.45, 0.35, 0.4), HORIZONTAL_ALIGNMENT_CENTER)
	if _keyvisual:
		# 納品された背景の上でも読めるように、白い ふちを付ける
		sub.add_theme_color_override("font_color", Color.WHITE)
		sub.add_theme_color_override("font_outline_color", Color(0.3, 0.15, 0.25))
		sub.add_theme_constant_override("outline_size", 8)
	vb.add_child(sub)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 16)
	vb.add_child(sp)

	var start := T.button("はじめる", 36, 320)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(func(): Sfx.play("click"); Game.show_episode_select())
	vb.add_child(start)
	var zukan := T.button("ずかん", 30, 320)
	zukan.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	T.colored_button(zukan, T.MINT, Color(0.35, 0.7, 0.5))
	zukan.pressed.connect(func(): Sfx.play("click"); Game.show_zukan())
	vb.add_child(zukan)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 12)
	var touch := CheckButton.new()
	touch.text = "タッチそうさ"
	touch.button_pressed = Game.touch_effective()
	touch.toggled.connect(func(on): SaveData.set_setting("touch", "on" if on else "off"))
	hb.add_child(touch)
	vb.add_child(hb)
	# 「きろくを けす」は あそぶ ボタンから はなして 左下の すみに 小さく（大人の ための ボタン。前は タッチの きりかえの
	# となりに ほかと 同じ 大きさで あり、まちがえて 押せた）
	var reset := T.button("きろくを けす", 20)
	reset.name = "ResetButton"
	reset.custom_minimum_size = Vector2(0, RESET_H)   # 字は 小さく、押す 高さは ほかの ボタンと 同じ きまり（56 px）
	T.colored_button(reset, Color(0.92, 0.9, 0.9), Color(0.7, 0.65, 0.68))
	reset.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	reset.offset_left = RESET_MARGIN
	reset.offset_bottom = -RESET_MARGIN
	reset.offset_top = -RESET_MARGIN - RESET_H
	reset.grow_vertical = Control.GROW_DIRECTION_BEGIN
	reset.pressed.connect(_confirm_reset)
	reset_button = reset
	add_child(reset)
	# キーの となり：タッチの きりかえの 下 ＝「きろくを けす」、その 上 ＝ タッチ（左右は どこへも 行かない）
	touch.focus_neighbor_bottom = touch.get_path_to(reset)
	reset.focus_neighbor_top = reset.get_path_to(touch)
	reset.focus_neighbor_left = NodePath(".")
	reset.focus_neighbor_right = NodePath(".")
	reset.focus_neighbor_bottom = NodePath(".")
	var stars := T.label("あつめた ほし： %d / %d" % [SaveData.total_stars(), EpisodeDB.EPISODES.size() * 3], 22, Color(0.75, 0.55, 0.2), HORIZONTAL_ALIGNMENT_CENTER)
	if _keyvisual:
		stars.add_theme_color_override("font_color", Color(1.0, 0.92, 0.6))
		stars.add_theme_color_override("font_outline_color", Color(0.3, 0.15, 0.25))
		stars.add_theme_constant_override("outline_size", 8)
	vb.add_child(stars)
	start.grab_focus()
	_add_pod_preview()


const RESET_MARGIN := 20.0
const RESET_H := 56.0


func _add_pod_preview() -> void:
	var model := ModelLib.character("pod", 0.7)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	svc.anchor_left = 1.0
	svc.anchor_top = 1.0
	svc.anchor_right = 1.0
	svc.anchor_bottom = 1.0
	svc.offset_left = -360
	svc.offset_top = -360
	svc.offset_right = -10
	svc.offset_bottom = -10
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# すきとおった 背景に 描いた 3D は、色に アルファが かかった 形で 出て くる。そのまま 重ねると ドームの ガラスが 黒ずむ
	var pm := CanvasItemMaterial.new()
	pm.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	svc.material = pm
	var sv := SubViewport.new()
	sv.transparent_bg = true
	sv.own_world_3d = true
	sv.size = Vector2i(Vector2(350, 350) * T.window_scale(self))
	svc.add_child(sv)
	var cam := Camera3D.new()
	cam.position = Vector3(0.6, 0.8, -3.4)
	cam.look_at_from_position(cam.position, Vector3(0, 0, 0), Vector3.UP)
	cam.fov = 40
	sv.add_child(cam)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 30, 0)
	sv.add_child(light)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.95, 0.9, 0.95)
	we.environment = e
	sv.add_child(we)
	var pivot := Node3D.new()
	# 船は 原点（船体の まん中）より うしろへ 長い。回しても プロペラが わくから 出ない 大きさ
	ModelLib.fit(model, 0.85)
	pivot.add_child(model)
	sv.add_child(pivot)
	var tw := create_tween().set_loops()
	tw.tween_property(pivot, "rotation:y", TAU, 7.0).from(0.0)
	add_child(svc)
	move_child(svc, 0)


func _confirm_reset() -> void:
	# ゲームと同じ見た目の かくにん画面（「やめる」が最初に選ばれている）
	_reset_prev = get_viewport().gui_get_focus_owner()
	var ov := Control.new()
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(T.popup_dim())
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -330
	panel.offset_right = 330
	panel.offset_top = -130
	panel.offset_bottom = 130
	ov.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vb)
	var msg := T.label("ほしや ずかんの きろくを ぜんぶ けします。\nけす ときは「けす」を ながく おしてね。", 26, T.INK, HORIZONTAL_ALIGNMENT_CENTER)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(msg)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 24)
	var no := T.button("やめる", 28, 220)
	var yes := T.button("けす", 28, 220)
	yes.name = "EraseHold"
	T.colored_button(yes, Color(0.92, 0.9, 0.9), Color(0.7, 0.65, 0.68))
	no.pressed.connect(_close_reset)
	# 「けす」は 押した ことで なく、おしつづけた ことで けす（pressed は つながない）。
	# 指・マウスは button_down／button_up、キーは 決定の キーを おした・はなした（くりかえしの 入力は 数えない）
	yes.button_down.connect(_hold_start)
	yes.button_up.connect(_hold_stop)
	yes.focus_exited.connect(_hold_stop)
	yes.gui_input.connect(_on_yes_key)
	_hold_ring = Control.new()
	_hold_ring.name = "HoldRing"
	_hold_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hold_ring.custom_minimum_size = Vector2(RING_R * 2.0 + 8.0, RING_R * 2.0 + 8.0)
	_hold_ring.draw.connect(_draw_hold_ring)
	yes.add_child(_hold_ring)
	yes.resized.connect(func(): _hold_ring.position = Vector2(26, (yes.size.y - _hold_ring.custom_minimum_size.y) * 0.5); _hold_ring.size = _hold_ring.custom_minimum_size)
	reset_yes = yes
	# かくにん画面は 画面の まん中、「きろくを けす」は 左下の すみ：開いた 指の 下に「けす」は 来ない。フォーカスは「やめる」
	hb.add_child(no)
	hb.add_child(yes)
	vb.add_child(hb)
	Game.add_overlay(ov)
	reset_dialog = ov
	hold_t = 0.0
	_holding = false
	no.grab_focus()


const RING_R := 15.0
const RING_COLOR := Color(0.85, 0.3, 0.38)


## 「けす」の 中の 輪：おして いる あいだ、HOLD_SEC 秒で 1 まわり うまる
func _draw_hold_ring() -> void:
	var c := _hold_ring.size * 0.5
	_hold_ring.draw_arc(c, RING_R, 0.0, TAU, 40, Color(0.55, 0.5, 0.53), 4.0, true)
	var k := clampf(hold_t / HOLD_SEC, 0.0, 1.0)
	if k > 0.0:
		_hold_ring.draw_arc(c, RING_R, -PI * 0.5, -PI * 0.5 + TAU * k, 40, RING_COLOR, 7.0, true)
	_hold_ring.set_meta("ui_drawn", {"fill": k})


func _hold_start() -> void:
	if reset_dialog == null:
		return
	_holding = true


func _hold_stop() -> void:
	_holding = false
	if hold_t > 0.0:
		hold_t = 0.0
		if _hold_ring != null and is_instance_valid(_hold_ring):
			_hold_ring.queue_redraw()


## キー：「けす」に フォーカスが ある ときに 決定を おした（くりかえしで ない）ら 数えはじめ、はなしたら やめる。
## ボタンの ふつうの 決定（pressed）は 使わない
func _on_yes_key(event: InputEvent) -> void:
	if not event.is_action("ui_accept"):
		return
	reset_yes.accept_event()
	if event.is_pressed() and not event.is_echo():
		_hold_start()
	elif not event.is_pressed():
		_hold_stop()


## おしつづけた 秒を 数える（delta で。テストは 実時間より 速く 回る）。HOLD_SEC で けす
func _tick_hold(delta: float) -> void:
	if not _holding or reset_dialog == null:
		return
	hold_t += delta
	if _hold_ring != null and is_instance_valid(_hold_ring):
		_hold_ring.queue_redraw()
	if hold_t >= HOLD_SEC:
		_holding = false
		Sfx.play("back")
		SaveData.reset()
		Game.show_title()


## かくにん画面を とじる（「やめる」と もどる（Esc）。なにも けさない）。フォーカスは 開いた ボタンへ
func _close_reset() -> void:
	_holding = false
	hold_t = 0.0
	if reset_dialog != null and is_instance_valid(reset_dialog):
		reset_dialog.queue_free()
	reset_dialog = null
	reset_yes = null
	if is_instance_valid(_reset_prev):
		_reset_prev.grab_focus()


## タイトルが 消える ときは かくにん画面も 消す（かくにん画面は OverlayLayer に あるので、のこると つぎの 画面に かぶる）
func _notification(what: int) -> void:
	# たての 窓の しらせが 出ると タイトルの 処理が 止まり、はなした 指・キーは しらせが うけとる（ここには 来ない）。
	# 止まった ときに ながおしを やめる：でないと よこに もどった あと 指を はなした まま 数えつづけて けして しまう
	if what == NOTIFICATION_DISABLED or what == NOTIFICATION_PAUSED:
		_hold_stop()
		# ボタンも「おされた まま」を わすれる（かくして もどすと ボタンと 窓の マウスの おぼえが 消える）。
		# のこすと、よこに もどった あとの はじめの 1 回の おしこみが「けす」に とどかず、輪が うまらない
		if reset_yes != null and is_instance_valid(reset_yes) and reset_yes.is_pressed():
			reset_yes.hide()
			reset_yes.show()
	if what == NOTIFICATION_PREDELETE or what == NOTIFICATION_EXIT_TREE:
		if reset_dialog != null and is_instance_valid(reset_dialog):
			reset_dialog.queue_free()
		reset_dialog = null


func _unhandled_input(event: InputEvent) -> void:
	# かくにん画面が 開いて いる ときだけ。とじて いる ときの もどる（Esc）は 前と 同じ（なにも しない）
	if reset_dialog != null and event.is_action_pressed("ui_cancel"):
		_close_reset()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_t += delta
	_tick_hold(delta)
	queue_redraw()


## タイトルの 絵を 置く 四角：画面いっぱいに（比を たもって はみ出す がわを 切る）。ただし 左右は 絵の KEY_CROP_MAX px より
## 多く 切らない（iPad の ような 4:3 の 画面で まるごと 切ると 左右 240 px が 無くなり、左の ピコの 顔が 半分 切れた）。
## その ぶん 上下に できる あきは _draw が 絵の はしの 色で うめる
const KEY_CROP_MAX := 150.0
static func keyvisual_rect(sz: Vector2, ts: Vector2) -> Rect2:
	var k := maxf(sz.x / ts.x, sz.y / ts.y)
	k = minf(k, sz.x / maxf(ts.x - KEY_CROP_MAX * 2.0, 1.0))
	k = maxf(k, sz.x / ts.x)
	return Rect2((sz - ts * k) * 0.5, ts * k)


func _draw() -> void:
	var sz := size
	if _keyvisual:
		var dst := keyvisual_rect(sz, _keyvisual.get_size())
		var ts := _keyvisual.get_size()
		draw_texture_rect(_keyvisual, dst, false)
		# 上下に あきが できる 形（たてに 長い 画面）では、絵の いちばん 上・下の 1 行を のばして うめる
		if dst.position.y > 0.5:
			draw_texture_rect_region(_keyvisual, Rect2(dst.position.x, 0, dst.size.x, dst.position.y + 1.0), Rect2(0, 0, ts.x, 1))
		if dst.end.y < sz.y - 0.5:
			draw_texture_rect_region(_keyvisual, Rect2(dst.position.x, dst.end.y - 1.0, dst.size.x, sz.y - dst.end.y + 1.0), Rect2(0, ts.y - 1.0, ts.x, 1))
		return
	draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.85, 0.88))
	draw_rect(Rect2(0, sz.y * 0.6, sz.x, sz.y * 0.4), Color(1.0, 0.78, 0.84))
	for b in _bubbles:
		b["y"] -= b["s"] * get_process_delta_time() * 1.0
		if b["y"] < -0.1:
			b["y"] = 1.1
			b["x"] = randf()
		var p := Vector2(b["x"] * sz.x + sin(_t + b["r"]) * 10.0, b["y"] * sz.y)
		draw_circle(p, b["r"], Color(1, 1, 1, 0.35))
		draw_arc(p, b["r"], 0, TAU, 32, Color(1, 1, 1, 0.6), 2)
