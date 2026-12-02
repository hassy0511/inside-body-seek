extends Control
## ずかん：いちばん 上に カルテの 段（書いた カルテを 読みかえす）、その 下に 場所ごとの ものしりカード。
## 場所は どれかの カルテで 行く 場所だけを 出す（まだ 行けない 場所の「？？？」で 数を ふくらませない）。
## みつけたが まだ 開いて いない カード（SaveData.card_is_new）には 右上に ピンクの まる。開くと 消える。

const T := preload("res://src/ui/ui_theme.gd")
const CardPopup := preload("res://src/ui/card.gd")

var karte_buttons: Dictionary = {}   # ep_id -> Button（テストが 見る）
var popup: Control = null            # いま 開いている カード（テストが 見る）
var new_marks: Dictionary = {}       # "場所id/key" -> まだ 開いて いない しるし（テストが 見る）
var pills: Array[Button] = []        # 押せる ボタン（読む じゅん。テストが 矢印で たどる）
var scroll: ScrollContainer
var backdrop: Control = null         # へやの 絵（無い ときは null。テストが 見る）

## ボタンの 小さい 絵（カードの 挿絵。無ければ 場所の いろの しるし）。絵は のばさない（よこ長・たて長は 比を たもって まん中）
const PIC := Vector2(56, 56)
const KARTE_MARK := Color(1.0, 0.86, 0.35)
## 段の 見出しの 色（へやの 絵の 上でも 前の 1 色の 紙の ときより 読みやすい こさ：0.9, 0.35, 0.5 → 少し こく）
const HEAD_PINK := Color(0.84, 0.3, 0.45)
const UNSEEN := Color(0.82, 0.79, 0.8)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.95, 1.0, 0.95)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# しんりょうじょの へや（本番は ほんだなの 絵 zukan_bg。まにあわせは ほかの 流れの 画面と 同じ へや）
	backdrop = T.add_backdrop(self, bg.color, "zukan_bg")
	var back := T.button("← もどる", 24)
	back.position = Vector2(24, 20)
	back.pressed.connect(func(): Sfx.play("back"); Game.show_title())
	add_child(back)
	var head := T.label("からだの ずかん", 40, T.INK, HORIZONTAL_ALIGNMENT_CENTER)
	head.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	head.anchor_left = 0.5
	head.anchor_right = 0.5
	head.offset_left = -300
	head.offset_right = 300
	head.offset_top = 18
	add_child(head)
	var sc := ScrollContainer.new()
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.offset_top = 82
	sc.offset_left = 32
	sc.offset_right = -32
	sc.offset_bottom = -20
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# フォーカスの ボタンへの スクロールは 自分で する（_show_focused）。follow_focus は ボタンの ふちに ぴったり
	# あわせるので、外がわに 6 px でる フォーカスの わくが スクロールの ふちで 切れた
	sc.follow_focus = false
	add_child(sc)
	scroll = sc
	# まわりに すきま（フォーカスの わくが スクロールの ふちで 切れない ように）
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 8)
	sc.add_child(pad)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 12)
	pad.add_child(vb)
	var seen_total := 0
	var total := 0
	var first_btn: Button = null
	# 1. カルテの 段（カルテ画面で 紙を 見た 話だけ 開ける）
	var khead := T.label("カルテ", 28, HEAD_PINK)
	vb.add_child(khead)
	_add_karte_icon(khead)
	var kflow := HFlowContainer.new()
	kflow.add_theme_constant_override("h_separation", 10)
	kflow.add_theme_constant_override("v_separation", 10)
	for ep in EpisodeDB.EPISODES:
		var id: String = ep["id"]
		var kseen := SaveData.card_seen(id, "karte")
		total += 1
		if kseen:
			seen_total += 1
		var kb := _pill(("カルテ %d　%s" % [ep["no"], ep["title"]]) if kseen else "？？？", "cards/card_%s_karte" % id, KARTE_MARK, kseen)
		if kseen:
			T.colored_button(kb, T.CREAM, T.YELLOW)
			kb.pressed.connect(func(): _open(EpisodeDB.karte_card(ep), "karte", id))
			pills.append(kb)
		else:
			kb.disabled = true
			kb.focus_mode = Control.FOCUS_NONE
		kflow.add_child(kb)
		karte_buttons[id] = kb
		if first_btn == null and kseen:
			first_btn = kb
	vb.add_child(kflow)
	# 2. 場所の 段（どれかの カルテで 行く 場所だけ）
	for sid in EpisodeDB.used_places():
		var s := StageDB.get_stage(sid)
		var place_mark := _place_color(s)
		vb.add_child(T.label("%s（%s）" % [s["name"], s["kanji"]], 28, HEAD_PINK))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 10)
		flow.add_theme_constant_override("v_separation", 10)
		var keys: Array = s["cards"].keys()
		keys.append("summary")
		for key in keys:
			var card: Dictionary = s["summary"] if key == "summary" else s["cards"][key]
			var seen := SaveData.card_seen(sid, key)
			total += 1
			if seen:
				seen_total += 1
			var b := _pill(card["title"] if seen else "？？？", "cards/card_%s_%s" % [sid, key], place_mark, seen)
			if seen:
				T.colored_button(b, T.CREAM, T.PINK)
				b.pressed.connect(func(): _open(card, key, sid))
				pills.append(b)
				if SaveData.card_is_new(sid, key):
					var dot := _new_mark()
					b.add_child(dot)
					new_marks[SaveData.card_key(sid, key)] = dot
			else:
				b.disabled = true
				b.focus_mode = Control.FOCUS_NONE
			flow.add_child(b)
			if first_btn == null and seen:
				first_btn = b
		vb.add_child(flow)
	head.text = "からだの ずかん　（%d / %d）" % [seen_total, total]
	# 矢印の ←→ は 読む じゅん（カルテの 段 → 場所の 段、ひだりから みぎ）に 1 つずつ。段の はしでは つぎの 段へ。
	# ↑↓ は ならびの 形の まま（上下の ボタン）
	for i in pills.size():
		var pb := pills[i]
		pb.focus_neighbor_left = NodePath(".") if i == 0 else pb.get_path_to(pills[i - 1])
		pb.focus_neighbor_right = NodePath(".") if i == pills.size() - 1 else pb.get_path_to(pills[i + 1])
		pb.focus_next = pb.focus_neighbor_right
		pb.focus_previous = pb.focus_neighbor_left
		pb.focus_entered.connect(func(): _show_focused.call_deferred(pb))
	if first_btn:
		first_btn.grab_focus()
	else:
		back.grab_focus()


## フォーカスの ボタンを わく（FOCUS_PAD）ごと スクロールの 見える ところへ
const FOCUS_PAD := 8.0   # フォーカスの わくの 外がわ（T.focus_ring の 6）＋ すこし。pad の すきま（8）と 同じ
func _show_focused(b: Control) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	var view := scroll.get_global_rect()
	var r := b.get_global_rect().grow(FOCUS_PAD)
	if r.position.y < view.position.y:
		scroll.scroll_vertical -= ceili(view.position.y - r.position.y)
	elif r.end.y > view.end.y:
		scroll.scroll_vertical += ceili(r.end.y - view.end.y)


## ずかんの ボタン 1 つ：左に 小さい 絵（挿絵 art が あれば それ、無ければ mark の いろの しるし。まだの カードは 灰色の しるし）、右に だいめい
func _pill(title: String, art: String, mark: Color, seen: bool) -> Button:
	var b := T.button("", 22)
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_right", 20)
	m.add_theme_constant_override("margin_top", 6)
	m.add_theme_constant_override("margin_bottom", 6)
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 10)
	m.add_child(hb)
	var pic: Control = T.art_rect(art, PIC) if seen else null
	if pic == null:
		pic = _mark(mark if seen else UNSEEN, seen)
	pic.name = "Pic"
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(pic)
	var l := T.label(title, 22, T.INK if seen else Color(0.5, 0.45, 0.5))
	l.name = "Title"
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(l)
	b.add_child(m)
	# ボタンの 大きさは 中身（絵 ＋ だいめい）に 合わせる（テーマの 字が とどいて から も はかりなおす）
	b.custom_minimum_size = m.get_combined_minimum_size()
	m.minimum_size_changed.connect(func(): b.custom_minimum_size = m.get_combined_minimum_size())
	b.set_meta("title", title)
	return b


## 絵の まだ 無い カードの しるし：場所の いろの まるい 四角に 白い まる（まだの カードは 灰色）
func _mark(col: Color, seen: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = PIC
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var r := Rect2(Vector2(4, 4), PIC - Vector2(8, 8))
		var sb := T.rounded(col.lightened(0.35) if seen else col, 14, 3, col.darkened(0.12) if seen else col.darkened(0.08))
		c.draw_style_box(sb, r)
		c.draw_circle(PIC * 0.5, 9.0, Color(1, 1, 1, 0.85 if seen else 0.6)))
	return c


## 場所の いろ（ゆかの いろ。無ければ ピンク）
static func _place_color(s: Dictionary) -> Color:
	var f = s.get("look", {}).get("surfaces", {}).get("floor", {}).get("color")
	return f if f is Color else T.PINK


## まだ 開いて いない しるし：ボタンの 右上の ピンクの まる（字で なく 形で 描く）
func _new_mark() -> Control:
	var dot := Control.new()
	dot.name = "NewMark"
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	dot.offset_left = -20
	dot.offset_right = -4
	dot.offset_top = 4
	dot.offset_bottom = 20
	dot.draw.connect(func():
		dot.draw_circle(Vector2(8, 8), 8.0, Color.WHITE)
		dot.draw_circle(Vector2(8, 8), 6.0, Color(0.95, 0.3, 0.45)))
	return dot


func _open(card: Dictionary, key: String, sid := "") -> void:
	Sfx.play("card")
	if sid != "" and SaveData.card_is_new(sid, key):
		SaveData.open_card(sid, key)
		var dot = new_marks.get(SaveData.card_key(sid, key))
		if dot != null and is_instance_valid(dot):
			dot.queue_free()
		new_marks.erase(SaveData.card_key(sid, key))
	var prev := get_viewport().gui_get_focus_owner()
	var p := CardPopup.new()
	p.setup(card, key, sid)
	Game.add_overlay(p)
	popup = p
	p.closed.connect(func():
		popup = null
		if is_instance_valid(prev):
			prev.grab_focus())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		# カードを 開いて いる ときは カードを とじる だけ（タイトルへ 行くと カードが タイトルの 上に のこる）
		if popup != null and is_instance_valid(popup):
			popup.close()
			get_viewport().set_input_as_handled()
			return
		Sfx.play("back")
		Game.show_title()
		get_viewport().set_input_as_handled()


## カルテの しるしの 絵（icon_karte）を 見出し「カルテ」の 字の 右に 32 px で（場所の 段の 見出しと 見分ける。
## 見出しの 子で、字と 段の 位置・高さは 変えない）。絵が 無ければ 何も しない
const KARTE_ICON := 32.0
func _add_karte_icon(head: Label) -> void:
	var ic := T.icon_rect("icon_karte", Vector2(KARTE_ICON, KARTE_ICON))
	if ic == null:
		return
	ic.name = "KarteIconArt"
	var tw := head.get_theme_font("font").get_string_size(head.text, HORIZONTAL_ALIGNMENT_LEFT, -1, head.get_theme_font_size("font_size")).x
	ic.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	ic.offset_left = tw + 8.0
	ic.offset_right = tw + 8.0 + KARTE_ICON
	ic.offset_top = -KARTE_ICON * 0.5
	ic.offset_bottom = KARTE_ICON * 0.5
	head.add_child(ic)
