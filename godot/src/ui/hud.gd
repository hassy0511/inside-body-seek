extends Control
## ゲーム中の表示：ハート・ミッション・メッセージ（ドクター・ピコ）・ポケット。

const T := preload("res://src/ui/ui_theme.gd")
const CardPopup := preload("res://src/ui/card.gd")
## ものしりカードを みつけた ときの 小さい しらせ（チップ）。ひだりうえ、ハートと ポケットの 下（CHIP_POS）。
## はじめての そうじゅうの てびきが 出て いる ときは その みぎ上（CHIP_POS_GUIDE。左上の よみだしと 同じ 高さ。
## 前は てびきの 上から 3 ぶんの 1 の 高さで、口の とおりみちの 矢印と「のど」の かんばんを 2 秒 ふさいだ）。ピコの ふきだしは 4 行で y 413 まで
## のびるので、ひだりの まんなかには 置かない。幅は CHIP_MAX_W まで（ミッションの わく（x 760〜）に とどかない）、
## てびきの みぎでは CHIP_MAX_W_GUIDE まで。ながい だいめいは その 幅に 入らない ときだけ 字を 小さく する。
## ゲームは 止めない。本文は 出さない（読むのは クリアの あとの「みつけた ものしりカード」と ずかん）
const CHIP_POS := Vector2(24, 132)
const CHIP_POS_GUIDE := Vector2(316, 84)
const CHIP_MAX_W := 640.0
const CHIP_MAX_W_GUIDE := 440.0
const CHIP_TITLE_SIZE := 26
const CHIP_PIC := 64.0
const CHIP_SECONDS := 2.5
const READOUT_PULSE := 0.12   # しょくどうの のった きょりの わくが なみに のった とき ふくらむ 分（peristalsis.gd と 同じ）
## 上の 題（だれの からだの どこか）：26 px、幅 TITLE_WIDTH まで（テストが 全部の 話と 場所で はかる）
const TITLE_SIZE := 26
const TITLE_WIDTH := 650.0
const TITLE_FACE := 40.0

var level: Node = null
var _hearts := 3
var _heart_box: Control
var _heart_art: Array[Texture2D] = []   # [のこり, へった]（絵が 無ければ 空）
const HEART_ART := 48.0                 # ハートの 絵の 1 辺（中心は コードの ハートと 同じ）
var _mission_box: VBoxContainer
var _mission_labels: Array[Label] = []
var _msg_panel: PanelContainer
var _msg_label: Label
var _msg_timer := 0.0
var _msg_hold := 0.0     # 物語の ひとことが 出てから、ほかの 文に 上書きさせない 残り時間
var _pocket: Label
var _stage_label: Label
var _title_face: Control
var _pause_btn: Button
var _top: PanelContainer
var _mission_panel: PanelContainer
var _chip: PanelContainer = null
var _chip_timer := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE

	_heart_box = Control.new()
	_heart_box.position = Vector2(24, 20)
	_heart_box.custom_minimum_size = Vector2(200, 60)
	_heart_box.size = Vector2(200, 60)
	_heart_box.draw.connect(_draw_hearts)
	_heart_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_heart_box)
	# ハートの 絵（heart_full／heart_empty。2 枚とも ある とき だけ。無ければ コードの ハート）
	var hf := T.art("heart_full")
	var he := T.art("heart_empty")
	if hf != null and he != null:
		_heart_art = [hf, he]
		_heart_box.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		T.mark_art(_heart_box, "heart_full", Vector2(HEART_ART, HEART_ART))
		T.mark_art(_heart_box, "heart_empty", Vector2(HEART_ART, HEART_ART))

	var top := PanelContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.anchor_left = 0.5
	top.anchor_right = 0.5
	top.offset_left = -350
	top.offset_right = 350
	top.offset_top = 14
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_stylebox_override("panel", T.rounded(Color(1, 1, 1, 0.8), 20, 0))
	var th := HBoxContainer.new()
	th.alignment = BoxContainer.ALIGNMENT_CENTER
	th.add_theme_constant_override("separation", 10)
	th.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(th)
	_title_face = Control.new()   # 患者の 顔（カルテの 場面だけ）
	_title_face.custom_minimum_size = Vector2(TITLE_FACE, TITLE_FACE)
	_title_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_face.visible = false
	th.add_child(_title_face)
	_stage_label = T.label("", TITLE_SIZE, T.INK, HORIZONTAL_ALIGNMENT_CENTER)
	th.add_child(_stage_label)
	add_child(top)
	_top = top

	var mp := PanelContainer.new()
	mp.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	mp.anchor_left = 1.0
	mp.anchor_right = 1.0
	mp.offset_left = -520
	mp.offset_right = -24
	mp.offset_top = 110
	mp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mp.add_theme_stylebox_override("panel", T.rounded(Color(1, 1, 1, 0.82), 20, 0))
	_mission_box = VBoxContainer.new()
	_mission_box.add_theme_constant_override("separation", 6)
	mp.add_child(_mission_box)
	add_child(mp)
	_mission_panel = mp

	_pause_btn = T.button("", 30)
	_pause_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_pause_btn.anchor_left = 1.0
	_pause_btn.anchor_right = 1.0
	_pause_btn.offset_left = -120
	_pause_btn.offset_right = -20
	_pause_btn.offset_top = 14
	_pause_btn.offset_bottom = 98
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.pressed.connect(func(): Game.toggle_pause())
	add_child(_pause_btn)
	# 一時停止の しるし（たての 棒 2 本）は、字で なく 形で 描く。
	# ブラウザ版には パソコンの フォントの 代わりが 無いので、記号の 字は 四角に 化ける
	# 絵（icon_pause）が あれば 40×40 で まん中に（棒の はしが 丸い）。無ければ ColorRect の 棒 2 本
	var pause_pic := T.icon_rect("icon_pause", Vector2(PAUSE_ART, PAUSE_ART))
	if pause_pic != null:
		pause_pic.name = "PauseArt"
		pause_pic.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		pause_pic.offset_left = -PAUSE_ART * 0.5
		pause_pic.offset_right = PAUSE_ART * 0.5
		pause_pic.offset_top = -PAUSE_ART * 0.5
		pause_pic.offset_bottom = PAUSE_ART * 0.5
		_pause_btn.add_child(pause_pic)
	for x in ([] if pause_pic != null else [-14.0, 5.0]):
		var bar := ColorRect.new()
		bar.color = T.INK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		bar.offset_left = x
		bar.offset_right = x + 9.0
		bar.offset_top = -16.0
		bar.offset_bottom = 16.0
		_pause_btn.add_child(bar)

	_pocket = T.label("", 24, T.INK)
	_pocket.position = Vector2(24, 86)
	add_child(_pocket)

	_msg_panel = PanelContainer.new()
	_msg_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_msg_panel.anchor_left = 0.5
	_msg_panel.anchor_right = 0.5
	_msg_panel.anchor_top = 1.0
	_msg_panel.anchor_bottom = 1.0
	_msg_panel.offset_left = -430
	_msg_panel.offset_right = 430
	_msg_panel.offset_top = -200
	_msg_panel.offset_bottom = -26
	_msg_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_msg_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_msg_panel.add_theme_stylebox_override("panel", T.slice("bubble_9", T.rounded(Color(1, 1, 1, 0.92), 26, 4, T.SKY)))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	# 納品された顔（ui/pico_face_normal.png）があれば それ、なければ コードで描く仮の顔
	hb.add_child(T.portrait("pico", "normal", Vector2(90, 90), EpisodeDB.PICO["color"]))
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(T.label("ドクター・ピコ", 18, Color(0.3, 0.5, 0.7)))
	_msg_label = T.label("", 30)
	_msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_msg_label)
	hb.add_child(vb)
	_msg_panel.add_child(hb)
	_msg_panel.visible = false
	add_child(_msg_panel)


func bind_level(l: Node) -> void:
	level = l
	_stage_label.text = title_text(l.stage)
	var ep := EpisodeDB.get_episode(l.stage["ep"]) if l.stage.has("ep") else {}
	if not ep.is_empty():
		var who: Dictionary = EpisodeDB.speaker(ep["patient"])
		_title_face.add_child(T.portrait(ep["patient"], "sick", Vector2(TITLE_FACE, TITLE_FACE), who["color"]))
		_title_face.visible = true
	l.missions_changed.connect(_refresh_missions)
	l.hearts_changed.connect(func(h): _hearts = h; _heart_box.queue_redraw())
	_refresh_missions()


## 上の 題：カルテの 場面は「おとうさんの しょくどう（食道）」（だれの からだか。2 話の しょくどうを
## 1 話の はなちゃんの 中と 思わない ように）。場所モード（テスト）は 場所の 名前だけ
static func title_text(stage: Dictionary) -> String:
	var place := "%s（%s）" % [stage["name"], stage["kanji"]]
	if not stage.has("ep"):
		return place
	var ep := EpisodeDB.get_episode(stage["ep"])
	if ep.is_empty():
		return place
	return "%sの %s" % [EpisodeDB.speaker(ep["patient"])["name"], place]


## 題が 1 行で 入るか（本物の フォントで はかる）
static func title_fits(text: String) -> bool:
	var f: Font = Game.font_bold
	return f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x <= TITLE_WIDTH - TITLE_FACE - 10.0


func title_label() -> Label:
	return _stage_label


func _refresh_missions() -> void:
	for c in _mission_box.get_children():
		c.queue_free()
	_mission_labels.clear()
	if level == null:
		return
	for m in level.missions:
		# 1 行 ＝ しるし（○／●）の ラベル ＋ 折りかえす 文の ラベル。2 行めは しるしの 下で なく 文の 下から はじまる。
		# 数（0 / 6）は さいごの ことばと 同じ 行に（数だけが 下の 行に のこらない）
		var col := Color(0.45, 0.7, 0.5) if m.done else T.INK
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mark := T.label("●" if m.done else "○", MISSION_SIZE, col)
		mark.name = "Mark"
		mark.custom_minimum_size.x = _mark_width()
		mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(mark)
		# 絵（mission_dot_todo／_done。2 枚とも ある とき）：字の 箱は そのまま のこして 字だけ 見えなく し（self_modulate）、
		# 字の あった 所（左はし・1 行目の 高さの まん中）に 24×24 の 絵。行の 高さと 文の 位置・折りかえしは 変わらない
		if T.art("mission_dot_todo") != null and T.art("mission_dot_done") != null:
			var pic := T.icon_rect("mission_dot_done" if m.done else "mission_dot_todo", Vector2(MISSION_ART, MISSION_ART))
			pic.name = "MarkArt"
			pic.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
			pic.offset_left = 0.0
			pic.offset_right = MISSION_ART
			pic.offset_top = -MISSION_ART * 0.5
			pic.offset_bottom = MISSION_ART * 0.5
			mark.self_modulate = Color(1, 1, 1, 0)
			mark.add_child(pic)
		var txt: String = m.text if m.is_reach() else m.text + T.glue("  %d / %d" % [m.current, m.count])
		var l := T.body(txt, MISSION_SIZE, col, false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		_mission_box.add_child(row)
		_mission_labels.append(l)


const MISSION_SIZE := 24
const MISSION_ART := 24.0   # ミッションの しるしの 絵の 1 辺（字「○」と ほぼ 同じ 大きさ）
const PAUSE_ART := 40.0     # ポーズの しるしの 絵の 1 辺
## しるしの 列の 幅（前の 1 つの 文「○ 」と 同じ：しるし ＋ 空白）
func _mark_width() -> float:
	return ceilf(Game.font_bold.get_string_size("○ ", HORIZONTAL_ALIGNMENT_LEFT, -1, MISSION_SIZE).x)


func _process(delta: float) -> void:
	_msg_hold = maxf(_msg_hold - delta, 0.0)
	if _sparkles != null and _sparkle_t <= SPARKLE_SEC:
		_sparkle_t += delta
		_sparkles.queue_redraw()
	if _chip != null and is_instance_valid(_chip):
		_chip_below_readout(_chip)   # よみだしは あとから できたり 2 だんに なったり する
		_chip_timer -= delta
		if _chip_timer <= 0.0:
			_chip.queue_free()
			_chip = null
		elif _chip_timer < 0.3:
			_chip.modulate.a = _chip_timer / 0.3
	if _msg_timer > 0.0:
		_msg_timer -= delta
		if _msg_timer <= 0.0:
			_msg_panel.visible = false
	if level and level.player:
		var n := 0
		for it in level.player.inventory:
			if it == "nutrient":
				n += 1
		_pocket.text = ("ポケット：えいよう × %d" % n) if n > 0 else ""


func is_busy() -> bool:
	return _msg_panel.visible and _msg_timer > 0.0


## ピコの ひとことを 出す。出せたら true。
## hold > 0 は 物語の ひとこと：出てから hold 秒は、hold なしの 文（とっさの ひとこと・ヒント）に 上書きさせない。
func say(text: String, seconds := 4.0, hold := 0.0) -> bool:
	if hold <= 0.0 and _msg_hold > 0.0 and is_busy():
		return false
	_msg_hold = hold
	_msg_label.text = T.nobreak(text)   # ことばの 途中で 折らない
	_msg_panel.visible = true
	# タッチ操作のボタンと重ならないように、タッチのときは少し細くする
	var touch_on: bool = Game.touch_controls != null and is_instance_valid(Game.touch_controls) and Game.touch_controls.visible
	_msg_panel.offset_left = -360 if touch_on else -430
	_msg_panel.offset_right = 360 if touch_on else 430
	_msg_timer = seconds
	_msg_panel.scale = Vector2(0.9, 0.9)
	_msg_panel.pivot_offset = _msg_panel.size * 0.5
	var t := create_tween()
	t.tween_property(_msg_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return true


## いま 出て いる ひとことが text なら、のこりを seconds 秒までに みじかく する（もう いらなく なった ヒント。Level が よぶ）
func cut_say(text: String, seconds: float) -> void:
	if is_busy() and _msg_label.text == T.nobreak(text):
		_msg_timer = minf(_msg_timer, seconds)


## 場面の クリアの おいわい（Level.finish() が よぶ。とおりみちは よばない）：
## 「やったね！」の 札（ふつうは 船の 上の まんなか。入らなければ 右上）と、船の 左右へ とぶ ほし。
## ミッションの わくは ぜんぶ おわったので うすく 消す（札と 重ならない ように）。ポップアップでは ない：Level は 下で 動いた まま。
## last（話の さいごの 場面）なら 題の 顔を 患者の げんきな 顔に かえる。札と ほしの 四角は hud_rects() に 入る
const CLEAR_BANNER_Y := 236.0       # カードの しらせ（〜y 232）の 下
const CLEAR_BANNER_Y_MAX := 300.0
const CLEAR_SIZE := 42
const CLEAR_TEXT := "やったね！"
const SPARKLE_N := 12
const SPARKLE_SEC := 1.4
var _banner: PanelContainer = null
var _sparkles: Control = null
var _sparkle_t := 0.0
var _sparkle_at := Vector2.ZERO
var _sparkle_r0 := 110.0
var _sparkle_on: Array[bool] = []
var title_mood := "sick"   # 題の 顔（テストが 見る）
var _party_waiting := false


func celebrate(last: bool) -> void:
	if _banner != null or _party_waiting:
		return
	# 題の 顔：さいごの 場面なら げんきに なった 顔
	if last and level != null and level.stage.has("ep"):
		var ep := EpisodeDB.get_episode(level.stage["ep"])
		if not ep.is_empty():
			for c in _title_face.get_children():
				c.queue_free()
			var face := T.portrait(ep["patient"], "happy", Vector2(TITLE_FACE, TITLE_FACE), EpisodeDB.speaker(ep["patient"])["color"])
			_title_face.add_child(face)
			title_mood = "happy"
			_title_face.pivot_offset = Vector2(TITLE_FACE, TITLE_FACE) * 0.5
			_title_face.scale = Vector2(1.4, 1.4)
			create_tween().tween_property(_title_face, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# ミッションの わく：ぜんぶ ● に なった ところを 少し 見せてから うすく 消す
	var mt := create_tween()
	mt.tween_interval(0.25)
	mt.tween_property(_mission_panel, "modulate:a", 0.0, 0.25)
	mt.tween_callback(func(): _mission_panel.visible = false)
	_party_waiting = true
	# 札と ほしは つぎの コマで 置く（いま 出した ピコの クリアの ひとこと の わくの 大きさが まだ きまって いない）
	get_tree().process_frame.connect(_place_party, CONNECT_ONE_SHOT)


## おいわいを 置く ところを きめて 出す
func _place_party() -> void:
	_party_waiting = false
	if not is_inside_tree():
		return
	# 船と、よける HUD の 部品（ピコの ふきだし（クリアの ひとこと）・ハート・題・カードの しらせ・てびき・タッチの ボタン）
	var ship := _ship_rect()
	var block := hud_rects()
	block.erase("missions")   # ミッションの わくは いま 消える
	if ship.has_area():
		block["ship"] = ship
	var chip := card_chip()
	if chip != null:
		block["chip"] = chip.get_global_rect()
	var view := get_viewport().get_visible_rect()
	# 札
	var b := PanelContainer.new()
	b.name = "ClearBanner"
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := T.rounded(Color(T.YELLOW, 0.96), 26, 5, Color.WHITE)
	sb.content_margin_top = 0
	sb.content_margin_bottom = 2
	b.add_theme_stylebox_override("panel", sb)
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 58)
	m.add_theme_constant_override("margin_right", 58)
	b.add_child(m)
	var l := T.label(CLEAR_TEXT, CLEAR_SIZE, T.INK, HORIZONTAL_ALIGNMENT_CENTER)
	l.name = "Text"
	m.add_child(l)
	# 札の 左右の ほし（字で なく 形で 描く）
	b.draw.connect(func():
		var h := b.size.y * 0.5
		for sx in [32.0, b.size.x - 32.0]:
			b.draw_colored_polygon(T.star_points(Vector2(sx, h + 2.0), 19.0), Color(0, 0, 0, 0.12))
			b.draw_colored_polygon(T.star_points(Vector2(sx, h), 19.0), Color.WHITE)
			b.draw_colored_polygon(T.star_points(Vector2(sx, h), 13.0), T.YELLOW_DARK))
	add_child(b)
	b.reset_size()
	# 置く ところ：まんなか（船の 上。CLEAR_BANNER_Y〜CLEAR_BANNER_Y_MAX）。船が 画面の 上の ほうに いて 入らない ときは、
	# 右上（ミッションの わくの あと）
	var w := view.size.x if view.size.x > 0.0 else 1280.0
	var y := CLEAR_BANNER_Y_MAX
	if ship.has_area():
		y = clampf(ship.position.y - 8.0 - b.size.y, CLEAR_BANNER_Y, CLEAR_BANNER_Y_MAX)
	var spots: Array[Vector2] = [Vector2((w - b.size.x) * 0.5, y), Vector2(w - 24.0 - b.size.x, 110.0)]
	b.position = spots[0]
	for at in spots:
		var r := Rect2(get_global_rect().position + at, b.size)
		var free := view.encloses(r)
		for k in block:
			if r.intersects(block[k]):
				free = false
		if free:
			b.position = at
			break
	b.pivot_offset = b.size * 0.5
	b.scale = Vector2(0.3, 0.3)
	var bt := b.create_tween()
	bt.tween_property(b, "scale", Vector2(1.08, 1.08), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	bt.tween_property(b, "scale", Vector2.ONE, 0.12)
	_banner = b
	# 船の まわりの ほし：船の 左右から よこへ とぶ。よける 部品に かかる ほしは 出さない
	# （札の うしろは よい：札が 上に 描かれる）
	_sparkle_at = ship.get_center() if ship.has_area() else Vector2(640, 450)
	_sparkle_r0 = maxf(SPARKLE_R0, ship.size.x * 0.5 + 34.0)
	_sparkle_on.clear()
	for i in SPARKLE_N:
		var ok := true
		for n in 11:
			var r := _sparkle_rect(i, n / 10.0)
			if not view.encloses(r):
				ok = false
			for k in block:
				if r.intersects(block[k]):
					ok = false
		_sparkle_on.append(ok)
	_sparkles = Control.new()
	_sparkles.name = "ClearSparkles"
	_sparkles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sparkles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sparkles.draw.connect(_draw_sparkles)
	add_child(_sparkles)
	move_child(_sparkles, 0)   # ほかの HUD の 部品の うしろ
	_sparkle_t = 0.0


## 船が 画面に うつる 四角（船の まわり 1.4 m の はこを うつす。カメラが 無ければ 空）
func _ship_rect() -> Rect2:
	var cam := get_viewport().get_camera_3d()
	if level == null or level.player == null or cam == null:
		return Rect2()
	var c: Vector3 = level.player.global_position + Vector3.UP * 0.3
	var out := Rect2()
	var first := true
	for i in 8:
		var q := c + Vector3(0.7 if i & 1 else -0.7, 0.6 if i & 2 else -0.5, 0.7 if i & 4 else -0.7)
		if cam.is_position_behind(q):
			return Rect2()
		var pp := cam.unproject_position(q)
		out = Rect2(pp, Vector2.ZERO) if first else out.expand(pp)
		first = false
	return out


## ほし i の いまの 位置と 大きさ（t ＝ 0〜1）。船の ひだり（-190°〜-140°）と みぎ（10°〜-40°）の 2 つの おうぎを、
## よこ長の だ円（たては SPARKLE_FLAT 倍）に そって SPARKLE_FLY だけ 外へ とぶ。
## まうえへは とばさない（札の うしろに かくれる。上の カードの しらせ（〜y 250）にも とどかない）
const SPARKLE_R0 := 110.0   # いちばん 近い 半径（船が 大きく うつる ときは 船の 半分の 幅 ＋ 34）
const SPARKLE_FLY := 140.0  # とぶ きょり
const SPARKLE_FLAT := 0.6
func _sparkle(i: int, t: float) -> Array:
	var half := SPARKLE_N >> 1
	var k := float(i % half) / float(half - 1)
	var deg := lerpf(-190.0, -140.0, k) if i < half else lerpf(10.0, -40.0, k)
	var a := deg_to_rad(deg)
	var r := lerpf(_sparkle_r0, _sparkle_r0 + SPARKLE_FLY + (i % 3) * 16.0, 1.0 - pow(1.0 - t, 2.0))
	var p := _sparkle_at + Vector2(cos(a), sin(a) * SPARKLE_FLAT) * r
	var s := (17.0 + (i % 3) * 5.0) * (1.0 - 0.3 * t)
	return [p, s]


## ほし i が t（0〜1）の ときに いる 四角（白い ふち こみ）
func _sparkle_rect(i: int, t: float) -> Rect2:
	var ps := _sparkle(i, t)
	var h: float = ps[1] + 3.0
	return Rect2(ps[0] - Vector2(h, h), Vector2(h, h) * 2.0)


const SPARKLE_COLORS := [Color(1.0, 0.86, 0.35), Color(1.0, 0.72, 0.8), Color(0.62, 0.86, 1.0), Color(0.6, 0.9, 0.75)]
func _draw_sparkles() -> void:
	var t := clampf(_sparkle_t / SPARKLE_SEC, 0.0, 1.0)
	if t >= 1.0:
		return
	var alpha := 1.0 if t < 0.6 else 1.0 - (t - 0.6) / 0.4
	for i in SPARKLE_N:
		if not _sparkle_on[i]:
			continue
		var ps := _sparkle(i, t)
		var col: Color = SPARKLE_COLORS[i % SPARKLE_COLORS.size()]
		_sparkles.draw_colored_polygon(T.star_points(ps[0], ps[1] + 3.0), Color(1, 1, 1, alpha))
		_sparkles.draw_colored_polygon(T.star_points(ps[0], ps[1]), Color(col, alpha))


## おいわいの 札（無ければ null。テストが 見る）
func clear_banner() -> Control:
	return _banner


## おいわいを 出して いる とちゅう（札を 置く 前）
func party_waiting() -> bool:
	return _party_waiting


## ものしりカードを みつけた しらせ：カードの 絵と だいめいだけ、CHIP_SECONDS 秒。つぎが 来たら 入れかえる
func show_card_chip(card: Dictionary, key: String, stage_id: String) -> void:
	if _chip != null and is_instance_valid(_chip):
		_chip.queue_free()
	var chip := PanelContainer.new()
	chip.name = "CardChip"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := get_node_or_null("SteerGuide")
	var by_guide: bool = g != null and g.visible and not g.is_queued_for_deletion()
	chip.position = CHIP_POS_GUIDE if by_guide else CHIP_POS
	# しょくどうの「なみに のって ○ センチ」（peristalsis.gd が HUD に 足す）が あれば その 下へ（ふくらむ 1.12 ばいも よける）
	_chip_below_readout(chip)
	var max_w := CHIP_MAX_W_GUIDE if by_guide else CHIP_MAX_W
	chip.add_theme_stylebox_override("panel", T.rounded(Color(T.CREAM, 0.94), 18, 4, T.YELLOW))
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 10)
	for side in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 6)
	chip.add_child(m)
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 10)
	m.add_child(hb)
	hb.add_child(CardPopup.picture(key, stage_id, Vector2(CHIP_PIC, CHIP_PIC)))
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 0)
	vb.add_child(T.label("ものしりカード　みつけた！", 18, Color(0.75, 0.5, 0.2)))
	var title := T.label(String(card.get("title", "")), CHIP_TITLE_SIZE, T.INK)
	title.name = "Title"
	vb.add_child(title)
	hb.add_child(vb)
	add_child(chip)
	# ながい だいめいは 字を 小さく して 幅に 入れる（本物の フォントで はかる）
	var size := CHIP_TITLE_SIZE
	while size > 18 and chip.get_combined_minimum_size().x > max_w:
		size -= 2
		title.add_theme_font_size_override("font_size", size)
	chip.reset_size()
	_chip = chip
	_chip_timer = CHIP_SECONDS
	chip.modulate.a = 0.0
	var t := chip.create_tween()
	t.tween_property(chip, "modulate:a", 1.0, 0.15)


## しょくどうの よみだし（peristalsis.gd が HUD に 足す。2 だん）が あれば しらせを その 下へ（ふくらむ 1.12 ばいも よける）。
## よみだしの 大きさは まだ ならべて いない ときが あるので、中身の いちばん 小さい 大きさとも くらべる
func _chip_below_readout(chip: Control) -> void:
	var ro := ride_readout()
	if ro == null:
		return
	var h := maxf(ro.size.y, ro.get_combined_minimum_size().y)
	chip.position.y = maxf(chip.position.y, ro.position.y + h * (1.0 + READOUT_PULSE * 0.5) + 8.0)


## いま 出て いる しらせ（無ければ null。テストが 重なりを 見る）
func card_chip() -> Control:
	return _chip if _chip != null and is_instance_valid(_chip) and not _chip.is_queued_for_deletion() else null


## しょくどうの「なみに のって ○ センチ」の わく（無ければ null）
func ride_readout() -> Control:
	var ro := get_node_or_null("RideReadout") as Control
	return ro if ro != null and ro.visible and not ro.is_queued_for_deletion() else null


## しらせが 重なっては いけない HUD の 部品の 画面の 上の 四角（見えている ものだけ）。テストが 使う
func hud_rects() -> Dictionary:
	var out := {"hearts": _heart_box.get_global_rect(), "title": _top.get_global_rect(), "pause": _pause_btn.get_global_rect()}
	if _mission_box.get_child_count() > 0 and _mission_panel.visible:
		out["missions"] = _mission_panel.get_global_rect()
	if _pocket.text != "":
		out["pocket"] = _pocket.get_global_rect()
	if _msg_panel.visible:
		out["pico"] = _msg_panel.get_global_rect()
	var ro := ride_readout()
	if ro != null:
		# いちばん ふくらんだ ときの 大きさ（まんなかを 中心に ふくらむ）
		var r := Rect2(ro.global_position, ro.size.max(ro.get_combined_minimum_size()))
		out["readout"] = r.grow_individual(r.size.x * READOUT_PULSE * 0.5, r.size.y * READOUT_PULSE * 0.5, r.size.x * READOUT_PULSE * 0.5, r.size.y * READOUT_PULSE * 0.5)
	if _banner != null:
		out["clear"] = Rect2(get_global_rect().position + _banner.position, _banner.size)   # ふくらむ 前の 大きさ（さいごの 大きさ）
	if _sparkles != null and _sparkle_t < SPARKLE_SEC:
		var st := clampf(_sparkle_t / SPARKLE_SEC, 0.0, 1.0)
		for i in SPARKLE_N:
			if _sparkle_on[i]:
				out["sparkle%d" % i] = _sparkle_rect(i, st)   # いま いる ところ
	var g := get_node_or_null("SteerGuide")
	if g != null and g.visible:
		out["guide"] = (g as Control).get_global_rect()
	var tc: Control = Game.touch_controls
	if tc != null and is_instance_valid(tc) and tc.visible:
		out.merge(tc.button_rects())
	return out


## ハートの 描く もの（_draw_hearts は これを 描く だけ。smoke.gd の _check_ui_art が 中心・のこりと へったの 順・
## 絵か コードか を 見る。描く 中身は ここで 決める）
## 絵：さいしょに うしろの 板 {"plate": Rect2, "color"}、つぎに ハート 3 つ {"center", "full", "tex", "rect"}。
## 絵が 無い とき：ハート 3 つ {"center", "full", "color", "shadow"}（いままでの コードの ハート）
func heart_parts() -> Array:
	var out: Array = []
	var art := _heart_art.size() == 2
	if art:
		# 絵の のこりの ハート（コーラル）は 赤い かべ（しょくどう・けっかん）と 色が 近く、ふちだけ 見える。
		# 題・ミッションの 札と 同じ 白い 板を しいて、どの 場所でも 同じ 地の 上に 出す
		out.append({"plate": HEART_PLATE, "color": HEART_PLATE_COLOR})
	for i in 3:
		var c := Vector2(30 + i * 56, 32)
		var full := i < _hearts
		if art:
			var s := Vector2(HEART_ART, HEART_ART)
			out.append({"center": c, "full": full, "tex": _heart_art[0] if full else _heart_art[1], "rect": Rect2(c - s * 0.5, s)})
		else:
			out.append({"center": c, "full": full, "color": Color(1.0, 0.35, 0.45) if full else Color(0.85, 0.8, 0.82, 0.7),
				"shadow": Color(0, 0, 0, 0.12)})
	return out


const HEART_PLATE := Rect2(0, 4, 172, 56)              # ハートの 絵の うしろの 板（_heart_box の 中。ハートの 外に 6・4 px）
const HEART_PLATE_COLOR := Color(1, 1, 1, 0.8)         # 題の 札と 同じ
var _heart_plate_box: StyleBoxFlat = null


func _draw_hearts() -> void:
	for p in heart_parts():
		if p.has("plate"):
			if _heart_plate_box == null:
				_heart_plate_box = T.rounded(p["color"], 20, 0)
			_heart_box.draw_style_box(_heart_plate_box, p["plate"])
		elif p.has("tex"):
			T.draw_pic(_heart_box, p["tex"], p["rect"])
		else:
			T.draw_heart(_heart_box, p["center"] + Vector2(2, 3), 22, p["shadow"])
			T.draw_heart(_heart_box, p["center"], 22, p["color"])
