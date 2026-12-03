extends "res://src/ui/flow_screen.gd"
## カルテえらび。左に カルテの 行（患者の 顔・番号・だいめい・ほし）、右に えらんだ カルテの 説明と 始める ボタン。
## - 最初に えらぶ 話：つづきが ある 話 → まだ クリアして いない 最初の 開いている 話 → 1 話
## - つづきが ある 話は「つづきから ▶」が 主ボタン（＋「さいしょから」）
## - クリアずみで クイズの ほしが まだの 話には「クイズに もういちど」（カルテの 紙と クイズだけ）
## - めぐる 場所と ミッションは 見せない（よそうの ねたばれに なる）
## 患者の 絵は T.portrait()（絵が 無い 患者は コードで 描く 仮の 顔）。

const ROW_SIZE := Vector2(540, 104)
const RIGHT_SIZE := Vector2(570, 580)
const DIFFICULTY := ["", "かんたん", "ふつう", "むずかしい"]
const FULL_BODY := Vector2(120, 180)     # 右の パネルの 患者の 全身の 絵（1200×1800 を 縮める。右の 字の 列と 同じ 高さ：いちばん 長い ひとこと（3 話）で つづきからの ボタンが ふえても 580 に 入る）
const DIFF_BLUE := Color(0.3, 0.55, 0.8)

var selected_id := ""
var main_btn: Button = null       # しんさつ スタート！／つづきから ▶（テストが 見る）
var main_is_resume := false
var restart_btn: Button = null    # さいしょから（つづきが ある ときだけ）
var quiz_btn: Button = null       # クイズに もういちど（クリアずみで クイズの ほしが まだの ときだけ）
var rows: Dictionary = {}         # ep_id -> 行の ボタン
var row_star_nodes: Dictionary = {}   # ep_id -> 行の ほし（テストが 見る）
var _row_boxes: Dictionary = {}   # ep_id -> 行の 中身（はみ出しの 検査用）
var _panel: PanelContainer
var _right: VBoxContainer
var _scroll: ScrollContainer
var pointer: Control = null       # えらんだ 行から 右の パネルへの くさび（テストが 見る）
var diff_chip: Control = null     # むずかしさの ふだ（テストが 見る）
var stars_chip: Control = null    # この 話で あつめた ほしの ふだ（テストが 見る）
var _body_aspect := FULL_BODY.x / FULL_BODY.y   # 患者の 全身の 箱の はば ÷ 高さ（絵は すきとおった よはくを 切った 形）
var list_note: Label = null       # 行の 下の ひとこと（まだ 開いて いない 話の ひらきかた／じゅんびちゅう。テストが 見る）
## テスト・撮影用：むずかしさの ふだを この 数で 出す（0 ＝ データの まま。いまの 1〜3 話は みんな 1）
static var difficulty_override := 0


func _ready() -> void:
	var box := make_stage(Color(0.93, 0.95, 1.0))
	var back := add_back_button(Game.show_title)
	add_heading("きょうの カルテ")

	# 左：カルテの 行（話が ふえても スクロールで 入る）
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(14, 54)
	scroll.size = Vector2(562, 516)
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_scroll = scroll
	scroll.get_v_scroll_bar().value_changed.connect(func(_v): if pointer: pointer.queue_redraw())
	# 行の まわりに すきま（フォーカスの わくが スクロールの ふちで 切れない ように）
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 8)
	scroll.add_child(pad)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 14)
	pad.add_child(list)
	for ep in EpisodeDB.EPISODES:
		list.add_child(_make_row(ep))
	# 行の ひだりは 行の まま（まかせると 左上の「もどる」に とんで、もどる ときに えらんだ 話が 変わる）。
	# いちばん 上の 行の うえ ＝「もどる」、「もどる」の した ＝ いちばん 上の 行
	var first_row: Button = rows[EpisodeDB.ids()[0]]
	for id in rows.keys():
		rows[id].focus_neighbor_left = NodePath(".")
	first_row.focus_neighbor_top = first_row.get_path_to(back)
	back.focus_neighbor_bottom = back.get_path_to(first_row)
	back.focus_neighbor_right = back.get_path_to(first_row)
	# 行の 下の ひとこと：まだ 開いて いない 話が あれば ひらきかた。ぜんぶ 開いて いて つづきが まだ 無い ときだけ「じゅんびちゅう」
	# （錠の 行の 下に「じゅんびちゅう」と 書くと、まだ 作って いない 話に 見えた）
	var note := list_note_text()
	if note != "":
		list_note = T.label(note, 22, T.GREY)
		list_note.name = "ListNote"
		list.add_child(list_note)
	# 左下：あつめた ほしの 数
	var total := PanelContainer.new()
	total.position = Vector2(22, 584)
	total.add_theme_stylebox_override("panel", T.rounded(Color.WHITE, 24, 3, T.YELLOW))
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 10)
	total.add_child(th)
	var one := Control.new()
	one.custom_minimum_size = Vector2(30, 30)
	# ほしの 絵（star_full）が あれば 行の ほしと 同じ 絵（1 辺 ＝ 半径 15 × T.STAR_ART）
	var star_pic := T.art("star_full")
	if star_pic != null:
		one.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		T.mark_art(one, "star_full", Vector2.ONE * 15.0 * T.STAR_ART)
	one.draw.connect(func():
		if star_pic != null:
			var side := 15.0 * T.STAR_ART
			one.draw_texture_rect(star_pic, Rect2(Vector2(15, 16) - Vector2(side, side) * 0.5, Vector2(side, side)), false)
		else:
			one.draw_colored_polygon(T.star_points(Vector2(15, 16), 15), T.YELLOW))
	one.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(one)
	# 「あつめた ほし」は 右の パネルの ふだ（この 話の ほし）にも ある。こちらは ぜんぶの 数なので、数を 大きく 見せる
	var word := T.label("あつめた ほし", 20)
	word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(word)
	var count := T.label("%d / %d" % [SaveData.total_stars(), EpisodeDB.EPISODES.size() * 3], 30)
	count.name = "TotalCount"
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(count)
	box.add_child(total)

	# 右：えらんだ カルテ（_select() が 作りなおす）
	_panel = PanelContainer.new()
	_panel.position = Vector2(596, 54)
	_panel.size = RIGHT_SIZE
	box.add_child(_panel)
	_right = VBoxContainer.new()
	_right.add_theme_constant_override("separation", 4)
	_panel.add_child(_right)
	# えらんだ 行と パネルを つなぐ くさび（行と パネルの 上に 描く。押せない）
	pointer = Control.new()
	pointer.name = "ChosenPointer"
	pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pointer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pointer.draw.connect(_draw_pointer)
	box.add_child(pointer)
	_panel.resized.connect(pointer.queue_redraw)
	_select(_default_id(), true)


const NOTE_LOCKED := "まえの カルテを おえると ひらくよ"
const NOTE_MORE := "つづきの カルテは じゅんびちゅう！"
## 行の 下の ひとこと（無ければ ""）
static func list_note_text() -> String:
	for id in EpisodeDB.ids():
		if not SaveData.is_unlocked(id):
			return NOTE_LOCKED
	return "" if EpisodeDB.SEASON_COMPLETE else NOTE_MORE


## とった ほしの 数だけ 左から（行と 右の ふだ。どの ほしが 何かは カルテの ほしの ページだけが 言う。
## ばらばらに 出すと ★☆★ の すきまが こわれた ように 見えた）
static func stars_from_left(flags: Array) -> Array[bool]:
	var n := 0
	for f in flags:
		if f:
			n += 1
	var out: Array[bool] = []
	for i in flags.size():
		out.append(i < n)
	return out


## カルテの 行：患者の 顔 ／「カルテ 1」＋ ほし ／ だいめい。まだ 開いて いない 行は「？？？」で 押せない
func _make_row(ep: Dictionary) -> Button:
	var id: String = ep["id"]
	var open := SaveData.is_unlocked(id)
	var cleared := SaveData.is_cleared(id)
	var b := Button.new()
	b.custom_minimum_size = ROW_SIZE
	rows[id] = b
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 16
	hb.offset_right = -16
	hb.offset_top = 10
	hb.offset_bottom = -10
	hb.add_theme_constant_override("separation", 14)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)
	_row_boxes[id] = hb
	var who: Dictionary = EpisodeDB.speaker(ep["patient"])
	if open:
		var face := T.portrait(ep["patient"], "happy" if cleared else "sick", Vector2(76, 76), who["color"])
		face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(face)
	else:
		# まだ 開いて いない 行：錠の 絵（icon_lock）。無ければ 灰色の 円
		var q: Control = T.icon_rect("icon_lock", Vector2(76, 76))
		if q != null:
			q.name = "LockArt"
		else:
			q = Control.new()
			q.name = "LockDot"
			q.custom_minimum_size = Vector2(76, 76)
			q.mouse_filter = Control.MOUSE_FILTER_IGNORE
			q.draw.connect(func(): q.draw_circle(q.size * 0.5, 34, Color(0.8, 0.78, 0.8)))
		q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(q)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top)
	var ink := T.INK if open else Color(0.55, 0.52, 0.54)
	var no := T.label("カルテ %d" % ep["no"], 20, ink.lightened(0.25))
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(no)
	if open:
		# ほしは 白い ふだの 上に（クリアずみの 行は 黄色なので、じかに 置くと 見えない）
		var pill := PanelContainer.new()
		var sb := T.rounded(Color.WHITE, 16, 0)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		pill.add_theme_stylebox_override("panel", sb)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var row_stars := T.stars(stars_from_left(SaveData.star_flags(id)), 12.0)
		row_star_nodes[id] = row_stars
		pill.add_child(row_stars)
		top.add_child(pill)
	# だいめい：長い ものは 小さい 字で 2 行まで
	var title_text: String = ep["title"] if open else "？？？"
	var title := T.body(title_text, 24 if title_text.length() <= 17 else 20, ink, false)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(title)
	if open:
		b.pressed.connect(func(): _select(id, true))
		b.focus_entered.connect(func(): _select(id, false))
	else:
		b.disabled = true
		b.focus_mode = Control.FOCUS_NONE
	return b


## 行の 色：クリアずみ ＝ 黄色、開いている ＝ 水色、まだ ＝ 灰色（テーマの disabled）。色は 行の ようす だけを 言う。
## えらんだ 行は 色に たよらない しるしを 3 つ：こい 太い ふち（INK）・下の かげ（うき上がる）・右の パネルへ つながる
## 白い くさび（pointer。「この 行の 話が 右に ある」）。灰色に した 画面でも わかる（テストと 撮影で 見た）
const CHOSEN_BORDER := 6
const CHOSEN_SHADOW := Color(0.2, 0.1, 0.15, 0.35)
func _style_rows() -> void:
	for id in rows.keys():
		var b: Button = rows[id]
		if b.disabled:
			continue
		var bg := T.YELLOW if SaveData.is_cleared(id) else T.SKY
		var border := T.YELLOW_DARK if SaveData.is_cleared(id) else Color(0.3, 0.55, 0.8)
		var chosen: bool = id == selected_id
		var w := CHOSEN_BORDER if chosen else 3
		if chosen:
			border = T.INK
		# えらんで いない 行は 色の ボタンの 絵（えらんだ 行は ふちが 太く こいので StyleBoxFlat。絵が あれば 下の ふちを 厚く して 列を そろえる）
		var pic := T.slice("button_yellow_9" if SaveData.is_cleared(id) else "button_sky_9", T.rounded(bg, 22, 3, border))
		var normal: StyleBox = pic if not chosen else T.raised_like(pic, _lifted(T.rounded(bg, 22, w, border)))
		var hover: StyleBoxFlat = T.raised_like(pic, T.rounded(bg.lightened(0.12), 22, w, border))
		if chosen:
			hover = _lifted(hover)
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", T.rounded(bg.darkened(0.08), 22, w, border))
		b.add_theme_stylebox_override("focus", T.focus_ring(22) if not chosen else _chosen_focus())
	if pointer != null:
		pointer.queue_redraw()


## えらんだ 行の かげ（下へ 6 px。行の 中身の 位置は 変えない）
static func _lifted(sb: StyleBoxFlat) -> StyleBoxFlat:
	sb.shadow_color = CHOSEN_SHADOW
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 6)
	return sb


## えらんだ 行に フォーカスが ある ときの わく（ふちが こいので 少し 外へ）
static func _chosen_focus() -> StyleBoxFlat:
	var f := T.focus_ring(22)
	f.set_expand_margin_all(8)
	return f


## えらんだ 行から 右の パネルへの くさび（白に こい ふち）。行が スクロールで 見えない ときは 描かない
func _draw_pointer() -> void:
	var r := pointer_rect()
	if r.size == Vector2.ZERO:
		return
	var x0 := r.position.x
	var x1 := r.end.x
	var y := r.get_center().y
	var top := PackedVector2Array([Vector2(x0, y - POINTER_ROW), Vector2(x1, y - POINTER_PANEL)])
	var bot := PackedVector2Array([Vector2(x0, y + POINTER_ROW), Vector2(x1, y + POINTER_PANEL)])
	pointer.draw_colored_polygon(PackedVector2Array([top[0], top[1], bot[1], bot[0]]), Color.WHITE)
	pointer.draw_polyline(top, T.INK, 4.0, true)
	pointer.draw_polyline(bot, T.INK, 4.0, true)


## くさびの 箱（pointer の 座標。行の 右の ふちから パネルの 左の ふちまで、高さは 行の まん中。見えない ときは 空）
const POINTER_ROW := 16.0     # 行の がわの はんぶんの 高さ
const POINTER_PANEL := 30.0   # パネルの がわの はんぶんの 高さ
func pointer_rect() -> Rect2:
	if pointer == null or not rows.has(selected_id) or _scroll == null:
		return Rect2()
	var row: Rect2 = rows[selected_id].get_global_rect()
	var vis := _scroll.get_global_rect()
	if row.get_center().y < vis.position.y + 10.0 or row.get_center().y > vis.end.y - 10.0:
		return Rect2()
	var inv := pointer.get_global_transform().affine_inverse()
	var a: Vector2 = inv * Vector2(row.end.x - 3.0, row.get_center().y)
	var b: Vector2 = inv * Vector2(_panel.get_global_rect().position.x + 5.0, row.get_center().y)
	return Rect2(Vector2(a.x, a.y - POINTER_PANEL), Vector2(b.x - a.x, POINTER_PANEL * 2.0))


## 右の パネルと 行の 中身が はみ出して いないか（テストが 見る）
func fits() -> bool:
	var pm := _panel.get_combined_minimum_size()
	if pm.y > RIGHT_SIZE.y or pm.x > RIGHT_SIZE.x:
		return false
	for id in _row_boxes.keys():
		var m: Vector2 = _row_boxes[id].get_combined_minimum_size()
		if m.x > ROW_SIZE.x - 32.0 or m.y > ROW_SIZE.y - 20.0:
			return false
	return true


## 最初に えらぶ 話：つづきが ある 話 → まだ クリアして いない 最初の 開いている 話 → 1 話
func _default_id() -> String:
	var r := SaveData.resume()
	if not r.is_empty() and SaveData.is_unlocked(r["ep"]):
		return r["ep"]
	for id in EpisodeDB.ids():
		if SaveData.is_unlocked(id) and not SaveData.is_cleared(id):
			return id
	return EpisodeDB.ids()[0]


## 話を えらんで 右の パネルを 作りなおす。go_to_start なら 主ボタンへ フォーカスを 移す
## （行に フォーカスが 来た だけの ときは うばわない：上下で 行を 見て まわれる）
func _select(id: String, go_to_start: bool) -> void:
	if id == selected_id and not go_to_start:
		return
	if selected_id != "":
		Sfx.play("click", 1.1)
	selected_id = id
	_style_rows()
	for c in _right.get_children():
		_right.remove_child(c)
		c.queue_free()
	var ep := EpisodeDB.get_episode(id)
	var who: Dictionary = EpisodeDB.speaker(ep["patient"])
	var col: Color = who["color"]
	var cleared := SaveData.is_cleared(id)
	var flags := SaveData.star_flags(id)
	# 上：患者の 全身の 絵（無ければ 顔）＋ 番号・だいめい・患者の 名前・むずかしさの ふだ・あつめた ほしの ふだ
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	_right.add_child(head)
	# 右は そうだんの ひとこと（こまって いる とき）なので、絵は いつも sick。げんきに なった 顔は 左の 行に 出る
	# 絵の 列（あまった はばを ぜんぶ もらう。絵は まん中）と 字の 列（はば INFO_W で きまり。絵の 大きさで 字の 折りかたが 変わらない）
	var body_col := CenterContainer.new()
	body_col.name = "BodyColumn"
	body_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(body_col)
	var body := T.portrait(ep["patient"], "sick", FULL_BODY, col, true)
	body.name = "PatientBody"
	_body_aspect = _trim_body(body)
	var res := SaveData.resume()
	if not res.is_empty() and res["ep"] == id:
		body.custom_minimum_size = Vector2(BODY_H_RESUME * _body_aspect, BODY_H_RESUME)
	body_col.add_child(body)
	var hv := VBoxContainer.new()
	hv.custom_minimum_size = Vector2(INFO_W, 0)
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_theme_constant_override("separation", 2)
	head.add_child(hv)
	# 「カルテ 3」と 患者の 名前は 2 行（1 行だと 字の 列が ひろく なり、絵が 大きく なれなかった）
	hv.add_child(T.label("カルテ %d" % ep["no"], 20, T.GREY))
	hv.add_child(T.label("かんじゃさん： %s" % who["name"], 20, col.darkened(0.45)))
	var title := T.body(ep["title"], 32 if String(ep["title"]).length() < 10 else 28, T.INK, false)
	title.name = "Title"
	hv.add_child(title)
	# むずかしさ と あつめた ほし は べつの ふだ（ほしを むずかしさの 行に ならべると、ほしが むずかしさに 見えた）
	diff_chip = _difficulty_chip(clampi(difficulty_override if difficulty_override > 0 else int(ep["difficulty"]), 1, 3))
	hv.add_child(diff_chip)
	stars_chip = _stars_chip(stars_from_left(flags))
	hv.add_child(stars_chip)
	# そうだんの ひとこと（患者が 話す 最初の ページ）
	var line := EpisodeDB.select_line(ep)
	var bubble := PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", T.rounded(Color.WHITE, 22, 4, EpisodeDB.speaker(line["who"])["color"]))
	bubble.add_child(T.body(line["text"], 21))
	# あきは ひとことの 上と 下に 半分ずつ（ひとことの 場所が あきを もらい、ひとことは その まん中。前は 下だけに
	# あつめて、ひとことと ボタンの あいだが がらんと した）。主ボタンは いつも パネルの 下に そろう
	bubble.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	_right.add_child(bubble)

	var r := SaveData.resume()
	main_is_resume = not r.is_empty() and r["ep"] == id
	restart_btn = null
	quiz_btn = null
	# 主ボタンの 下に、小さい ボタンを 横に ならべる（さいしょから・クイズに もういちど）
	var sub := HBoxContainer.new()
	sub.alignment = BoxContainer.ALIGNMENT_CENTER
	sub.add_theme_constant_override("separation", 12)
	if main_is_resume:
		# 場面の 番号は とおりみちも 数えるので、おえた 場所の 名前で 言う（「しょくどう（食道）まで おわっているよ」）
		var done_at := int(r["cleared"]) - 1
		var place_done: String = EpisodeDB.get_episode(id)["scenes"][done_at]["place"] if done_at >= 0 and done_at < EpisodeDB.scene_count(id) else ""
		var where_text := "%sまで おわっているよ" % EpisodeDB.place_name(place_done) if place_done != "" else "とちゅうまで おわっているよ"
		_right.add_child(T.label(where_text, 20, T.GREY, HORIZONTAL_ALIGNMENT_CENTER))
		main_btn = _action("つづきから ▶", 34, func(): Game.resume_episode(), _right)
		restart_btn = _action("さいしょから", 22, func(): Game.start_episode(id), sub)
	else:
		main_btn = _action("しんさつ スタート！", 34, func(): Game.start_episode(id), _right)
	main_btn.custom_minimum_size = Vector2(360, MAIN_H_RESUME if main_is_resume else 78)
	main_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	T.colored_button(main_btn, T.YELLOW, T.YELLOW_DARK)
	if cleared and not flags[2]:
		quiz_btn = _action("クイズに もういちど", 22, func(): Game.review_karte(id), sub)
	if sub.get_child_count() > 0:
		for c in sub.get_children():
			c.custom_minimum_size = Vector2(0, SUB_H_RESUME if main_is_resume else 60)
		_right.add_child(sub)
	else:
		sub.free()   # 使わなかった 入れ物を のこさない
	if main_is_resume:
		var room := Control.new()
		room.name = "BottomRoom"
		room.custom_minimum_size = Vector2(0, BOTTOM_ROOM)
		room.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_right.add_child(room)
	# ゲームパッド：行 → みぎ で 主ボタン、主ボタン → ひだり で えらんだ 行、主ボタン → した で 小さい ボタン。
	# となりを 自分で 決める（まかせると「クイズに もういちど」の ひだりが 主ボタンに なり、「さいしょから」に 行けない）
	main_btn.focus_neighbor_left = main_btn.get_path_to(rows[id])
	main_btn.focus_neighbor_top = NodePath(".")
	main_btn.focus_neighbor_right = NodePath(".")
	for k in rows.keys():
		rows[k].focus_neighbor_right = rows[k].get_path_to(main_btn)
	var subs: Array[Button] = []
	for b in [restart_btn, quiz_btn]:
		if b != null:
			subs.append(b)
	for i in subs.size():
		var b := subs[i]
		b.focus_neighbor_top = b.get_path_to(main_btn)
		b.focus_neighbor_bottom = NodePath(".")
		b.focus_neighbor_left = b.get_path_to(subs[i - 1] if i > 0 else rows[id])
		b.focus_neighbor_right = b.get_path_to(subs[i + 1]) if i + 1 < subs.size() else NodePath(".")
	main_btn.focus_neighbor_bottom = main_btn.get_path_to(subs[0]) if not subs.is_empty() else NodePath(".")
	# ↑ ↓ で となりの 話へ（主ボタンに フォーカスが ある まま。前は ↑ ↓ が きかず、← で 行へ もどる ことを 知らないと
	# ほかの 話を えらべなかった）。主ボタンの ↑ ＝ 上の 話、↓ ＝ 小さい ボタン（あれば。目に 見える 下）か 下の 話、
	# 小さい ボタンの ↓ ＝ 下の 話。いちばん 上の ↑ は えらんだ 行へ、いちばん 下の ↓ は 動かない。押した ボタンが 始めるのは いつも 右に 出て いる 話
	main_btn.gui_input.connect(_on_panel_key.bind(main_btn, subs.is_empty()))
	for b in subs:
		b.gui_input.connect(_on_panel_key.bind(b, true))
	focus_target = main_btn
	_grow_body(body, id)
	if go_to_start:
		main_btn.grab_focus()
		lock()


## 右の パネルの ボタンで ↑ ↓：となりの 開いて いる 話を えらぶ（down_moves：↓ でも 話を かえる ボタンか）
func _on_panel_key(event: InputEvent, b: Button, down_moves: bool) -> void:
	if not is_instance_valid(b) or not b.has_focus():
		return
	var step := 0
	if event.is_action_pressed("ui_up") and b == main_btn:
		step = -1
	elif event.is_action_pressed("ui_down") and down_moves:
		step = 1
	if step == 0:
		return
	b.accept_event()
	var next := neighbour_case(step)
	if next != "":
		_select(next, true)
		_scroll.ensure_control_visible(rows[next])
	elif step < 0 and rows.has(selected_id):
		# いちばん 上の 話の 主ボタンの ↑ は えらんだ 行へ（もう 1 回 ↑ で「もどる」。前は 何も おきず、← を 知らないと
		# 「もどる」に 行けなかった）
		rows[selected_id].grab_focus()


## えらんで いる 話から step（−1 上・＋1 下）の 開いて いる 話（無ければ ""）
func neighbour_case(step: int) -> String:
	var ids := EpisodeDB.ids()
	var i := ids.find(selected_id) + step
	while i >= 0 and i < ids.size():
		if rows.has(ids[i]) and not rows[ids[i]].disabled:
			return ids[i]
		i += step
	return ""


## 患者の 全身を、パネルに あきが ある だけ 大きく する（ひとことが みじかい 話・ボタンが 少ない ときに、ひとことと
## ボタンの あいだが がらんと しない）。字の 列の はばは きまって いるので、絵を 大きく しても 字の 高さは 変わらない：
## 1 コマ まって（折りかえした 字の 高さが きまって から）、パネルの あき ぶんだけ 上の 行を 高く する。
## はばは 絵の 列（パネルの 中身 − 字の 列）まで、高さは FULL_BODY_MAX まで。いちばん 窮屈な とき（3 話の ながい
## ひとこと ＋ つづきから）は 字の 列の 高さ（か FULL_BODY）の まま
const FULL_BODY_MAX := Vector2(240, 360)
const INFO_W := 320.0          # 字の 列の はば（むずかしさの ふだ 260 px と、3 話の だいめい 28 px が 1 行で 入る）
const BODY_GAP := 40.0         # 大きく した あと ひとことと ボタンの あいだに のこす あき（ボタンが 1 つの とき）
const BODY_GAP_RESUME := 8.0   # つづきからの とき（ボタンの 上に「〜まで おわっているよ」が あり、あきは もう ない）
## つづきからの とき：ボタンが 2 段に なるので、絵と ボタンを すこし 小さく して パネルの 下に あきを のこす
## （前は「さいしょから」が わくの ふちに かかって いた）
const MAIN_H_RESUME := 70.0
const SUB_H_RESUME := 52.0
const BODY_H_RESUME := 150.0
const BOTTOM_ROOM := 16.0      # いちばん 下の ボタンと パネルの わくの 内がわの あいだ（テストが 見る）
func _grow_body(body: Control, id: String) -> void:
	await get_tree().process_frame
	if not is_instance_valid(body) or id != selected_id:
		return
	var head: Control = body.get_parent().get_parent()
	var free := RIGHT_SIZE.y - _panel.get_combined_minimum_size().y - (BODY_GAP_RESUME if main_is_resume else BODY_GAP)
	var col_w: float = (body.get_parent() as Control).size.x
	var h := minf(minf(head.get_combined_minimum_size().y + maxf(free, 0.0), FULL_BODY_MAX.y), col_w / _body_aspect)
	if h <= body.custom_minimum_size.y:
		return
	body.custom_minimum_size = Vector2(h * _body_aspect, h)
	if pointer != null:
		pointer.queue_redraw()


## 全身の 絵（1200×1800）は 人の まわりに すきとおった よはくが 大きい（はば の 6 わり）。箱の まま 置くと、箱の
## 高さを 字の 列に 合わせても 見える 人は 小さく、人の 下と ひとことの あいだが がらんと あいた（箱では あきが
## 見えない）。絵の 見える ところ（アルファの ある 四角）だけを 切りだして 箱 ＝ 見える 人に する。
## 返すのは 箱の はば ÷ 高さ（絵が 無い 仮の 人は FULL_BODY の まま）
static var _trim_cache := {}
static func _trim_body(body: Control) -> float:
	var tr := body as TextureRect
	if tr == null or tr.texture == null:
		return FULL_BODY.x / FULL_BODY.y
	var src: Texture2D = tr.texture
	var key := src.resource_path
	if not _trim_cache.has(key):
		var used := T.ink_rect(src.get_image())
		_trim_cache[key] = used if used.has_area() else Rect2(Vector2.ZERO, src.get_size())
	var region: Rect2 = _trim_cache[key]
	var at := AtlasTexture.new()
	at.atlas = src
	at.region = region
	tr.texture = at
	var aspect := region.size.x / region.size.y
	tr.custom_minimum_size = Vector2(FULL_BODY.y * aspect, FULL_BODY.y)
	tr.size = tr.custom_minimum_size
	return aspect


## むずかしさの ふだ：「むずかしさ」＋ まるい 点 3 つ（むずかしさの 数だけ こい 青。ほしの 形を 使わない）＋ ことば
func _difficulty_chip(level: int) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.name = "DifficultyChip"
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var sb := T.rounded(Color(0.92, 0.96, 1.0), 16, 2, DIFF_BLUE)
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	chip.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	chip.add_child(hb)
	hb.add_child(T.label("むずかしさ", 18, DIFF_BLUE.darkened(0.35)))
	var dots := Control.new()
	dots.name = "Dots"
	dots.custom_minimum_size = Vector2(58, 24)
	dots.set_meta("level", level)
	dots.draw.connect(func():
		for i in 3:
			var c := Vector2(9 + i * 20, 12)
			dots.draw_circle(c, 8.0, DIFF_BLUE.darkened(0.2))
			dots.draw_circle(c, 5.5, DIFF_BLUE if i < level else Color.WHITE))
	hb.add_child(dots)
	hb.add_child(T.label(DIFFICULTY[level], 18, DIFF_BLUE.darkened(0.35)))
	return chip


## この 話で あつめた ほしの ふだ：「あつめた ほし」＋ ほし 3 つ（とった ほしだけ 黄色）
func _stars_chip(flags: Array) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.name = "StarsChip"
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var sb := T.rounded(Color(1.0, 0.98, 0.88), 16, 2, T.YELLOW_DARK)
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	chip.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	chip.add_child(hb)
	hb.add_child(T.label("あつめた ほし", 18, T.YELLOW_DARK.darkened(0.45)))
	var st := T.stars(flags, 13.0, 6.0)
	st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(st)
	return chip


## 右の パネルの ボタン（押しすぎ よけ つき）
func _action(text: String, font_size: int, cb: Callable, parent: Control) -> Button:
	var b := T.button(text, font_size)
	b.pressed.connect(func():
		if not locked():
			Sfx.play("click")
			cb.call())
	parent.add_child(b)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Sfx.play("back")
		Game.show_title()
		get_viewport().set_input_as_handled()
