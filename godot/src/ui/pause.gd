extends Control
## ポーズ画面。つづける／この ばめんを やりなおす／カルテえらびへ、音のおおきさ、タッチそうさ。

const T := preload("res://src/ui/ui_theme.gd")

## ポーズを閉じたあとに フォーカスを戻す先
var prev: Control = null
## 音の 大きさの 行（テストが 見る）
var volume: VolumeRow = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	prev = get_viewport().gui_get_focus_owner()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(T.popup_dim())
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -260
	panel.offset_right = 260
	panel.offset_top = -245
	panel.offset_bottom = 245
	# すきとおらない 白（テーマの パネルは 少し すけるので、下の HUD の 文が ボタンの 間に うつる）
	panel.add_theme_stylebox_override("panel", T.slice("panel_9", T.rounded(Color.WHITE, 28, 4, T.PINK)))
	add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vb)
	vb.add_child(T.label("ちょっと きゅうけい", 34, T.INK, HORIZONTAL_ALIGNMENT_CENTER))
	var b1 := T.button("つづける", 30)
	b1.pressed.connect(func(): Game.toggle_pause())
	vb.add_child(b1)
	var b2 := T.button("この ばめんを やりなおす", 26)
	b2.pressed.connect(func(): get_tree().paused = false; queue_free(); Game.retry_stage())
	vb.add_child(b2)
	# おえた 場面が ある カルテは、やめても「つづきから」で もどれる。それを ボタンに 書く（やめるのが こわくない ように）
	var can_resume: bool = not Game.episode.is_empty() and SaveData.resume().get("ep", "") == Game.episode["id"]
	var b3 := T.button("カルテえらびへ\n（つづきから できるよ）" if can_resume else "カルテえらびへ", 22 if can_resume else 26)
	b3.pressed.connect(func(): get_tree().paused = false; queue_free(); Game.show_episode_select())
	vb.add_child(b3)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	var ol := T.label("おと", 24)
	ol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ol)
	# 音の 大きさ：ほそい スライダー（つまみ 10 px）を やめて、5 だんの 大きい ぼう ＋「−」「＋」（指で 押せる 大きさ）。
	# キーは ← → で 1 だんずつ。フォーカスの 順は 前と 同じ（カルテえらびへ → おと → タッチそうさ）
	volume = VolumeRow.new()
	volume.name = "VolumeRow"
	volume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume.set_level(VolumeRow.level_of(float(SaveData.setting("volume", 0.8))))
	volume.changed.connect(func(v: float): Sfx.set_volume(v); SaveData.set_setting("volume", v); Sfx.play("click"))
	hb.add_child(volume)
	vb.add_child(hb)
	var cb := CheckButton.new()
	cb.text = "タッチそうさを つかう"
	cb.button_pressed = Game.touch_effective()
	cb.toggled.connect(func(on):
		SaveData.set_setting("touch", "on" if on else "off")
		if Game.touch_controls:
			Game.touch_controls.visible = Game.touch_controls.should_show())
	vb.add_child(cb)
	b1.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		Game.toggle_pause()
		get_viewport().set_input_as_handled()


## 音の 大きさの 行：「−」・5 だんの ぼう・「＋」。指は どこを 押しても よい（−／＋ は 1 だん、ぼうは その だんへ）。
## キーは ← → で 1 だん。だんは 0〜LEVELS（0 は 音なし）、音の 大きさは だん ÷ LEVELS
class VolumeRow extends Control:
	const T := preload("res://src/ui/ui_theme.gd")
	signal changed(value: float)
	const LEVELS := 5
	const H := 48.0
	const KEY_R := 22.0      # −・＋ の まる
	var level := 4

	static func level_of(v: float) -> int:
		return clampi(roundi(v * LEVELS), 0, LEVELS)

	func _init() -> void:
		custom_minimum_size = Vector2(300, H)
		focus_mode = Control.FOCUS_ALL
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_neighbor_left = NodePath(".")
		focus_neighbor_right = NodePath(".")
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func set_level(n: int) -> void:
		level = clampi(n, 0, LEVELS)
		queue_redraw()

	func value() -> float:
		return float(level) / LEVELS

	func _step(d: int) -> void:
		var n := clampi(level + d, 0, LEVELS)
		if n == level:
			return
		set_level(n)
		changed.emit(value())

	## 押せる ところ（この 行の 座標）：minus・plus・bar0〜bar4
	func zones() -> Dictionary:
		var out := {}
		out["minus"] = Rect2(0, 0, H, H)
		out["plus"] = Rect2(size.x - H, 0, H, H)
		var x0 := H + 8.0
		var w := (size.x - 2.0 * H - 16.0) / LEVELS
		for i in LEVELS:
			out["bar%d" % i] = Rect2(x0 + i * w, 0, w, H)
		return out

	func _gui_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_left", true):
			_step(-1)
			accept_event()
		elif event.is_action_pressed("ui_right", true):
			_step(1)
			accept_event()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var z := zones()
			var p: Vector2 = event.position
			if z["minus"].has_point(p):
				_step(-1)
			elif z["plus"].has_point(p):
				_step(1)
			else:
				for i in LEVELS:
					if z["bar%d" % i].has_point(p):
						_step(i + 1 - level)
			accept_event()

	func _draw() -> void:
		var z := zones()
		if has_focus():
			draw_style_box(T.focus_ring(22), Rect2(Vector2.ZERO, size))
		for k in ["minus", "plus"]:
			var r: Rect2 = z[k]
			var c := r.get_center()
			var off: bool = (k == "minus" and level == 0) or (k == "plus" and level == LEVELS)
			draw_circle(c, KEY_R, T.PINK_LIGHT if off else T.PINK)
			draw_arc(c, KEY_R, 0, TAU, 40, T.PINK_DARK, 3.0, true)
			var ink: Color = T.INK if not off else Color(T.INK, 0.35)
			draw_line(c - Vector2(10, 0), c + Vector2(10, 0), ink, 5.0, true)
			if k == "plus":
				draw_line(c - Vector2(0, 10), c + Vector2(0, 10), ink, 5.0, true)
		for i in LEVELS:
			var r: Rect2 = z["bar%d" % i]
			var bh := 14.0 + (H - 20.0) * float(i + 1) / LEVELS
			var br := Rect2(r.position.x + 5.0, r.end.y - bh - 4.0, r.size.x - 10.0, bh)
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(6)
			sb.bg_color = T.YELLOW if i < level else Color(0.9, 0.88, 0.9)
			sb.border_color = T.YELLOW_DARK if i < level else Color(0.75, 0.72, 0.75)
			sb.set_border_width_all(2)
			draw_style_box(sb, br)
		set_meta("ui_drawn", {"level": level})
