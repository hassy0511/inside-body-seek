## 子ども向けの まるい UI テーマをコードで作る。
const INK := Color(0.27, 0.16, 0.22)
const PINK := Color(1.0, 0.72, 0.8)
const PINK_LIGHT := Color(1.0, 0.84, 0.88)
const PINK_DARK := Color(0.93, 0.55, 0.68)
const CREAM := Color(1.0, 0.98, 0.95)
const SKY := Color(0.62, 0.86, 1.0)
const MINT := Color(0.6, 0.9, 0.75)
const YELLOW := Color(1.0, 0.86, 0.35)
const YELLOW_DARK := Color(0.85, 0.6, 0.1)
const GREY := Color(0.5, 0.45, 0.5)
## フォーカスの わくの 色：黄色・ピンク・水色・みどり どの ボタンの 上でも 見える こい 色
const FOCUS := Color(0.36, 0.26, 0.72)
## 行の 途中で 切らない しるし（WORD JOINER）。nobreak() が 字の 間に はさむ
const WJ := "\u2060"
const BREAK_AFTER := [" ", "　", "\n", "。", "、", "！", "？", "…"]


static func build(bold: Font, regular: Font) -> Theme:
	var t := Theme.new()
	t.default_font = bold
	t.default_font_size = 26
	# Button（9 分割の 絵が あれば それ。ホバーは 絵の 形に そろえた StyleBoxFlat）
	var normal := slice("button_9", rounded(PINK, 22, 3, PINK_DARK))
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", raised_like(normal, rounded(PINK_LIGHT, 22, 3, PINK_DARK)))
	t.set_stylebox("pressed", "Button", slice("button_pressed_9", rounded(PINK_DARK, 22, 3, PINK_DARK)))
	t.set_stylebox("disabled", "Button", slice("button_disabled_9", rounded(Color(0.88, 0.86, 0.87), 22, 3, Color(0.75, 0.72, 0.74))))
	t.set_stylebox("focus", "Button", focus_ring(22))
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", CREAM)
	t.set_color("font_focus_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(0.55, 0.52, 0.54))
	t.set_font_size("font_size", "Button", 30)
	# Panel
	# 高さ 56 より 低い 札は 画面の がわで StyleBoxFlat を 上書きする（slice() の 説明）
	t.set_stylebox("panel", "Panel", slice("panel_9", rounded(Color(1, 1, 1, 0.94), 28, 4, PINK)))
	t.set_stylebox("panel", "PanelContainer", slice("panel_9", rounded(Color(1, 1, 1, 0.94), 28, 4, PINK)))
	# Label
	t.set_color("font_color", "Label", INK)
	t.set_font("font", "Label", bold)
	# RichTextLabel
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font("normal_font", "RichTextLabel", regular)
	t.set_font("bold_font", "RichTextLabel", bold)
	# Slider
	t.set_stylebox("slider", "HSlider", rounded(Color(0.9, 0.85, 0.88), 8, 0, Color.TRANSPARENT))
	t.set_stylebox("grabber_area", "HSlider", rounded(PINK_DARK, 8, 0, Color.TRANSPARENT))
	t.set_stylebox("grabber_area_highlight", "HSlider", rounded(PINK_DARK, 8, 0, Color.TRANSPARENT))
	# CheckButton / CheckBox font
	t.set_color("font_color", "CheckButton", INK)
	t.set_color("font_color", "CheckBox", INK)
	# ScrollContainer
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	return t


static func rounded(bg: Color, radius := 20, border := 0, border_color := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = border_color
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	s.anti_aliasing = true
	return s


static func outline(color: Color, radius := 20, width := 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color.TRANSPARENT
	s.draw_center = false
	s.set_corner_radius_all(radius)
	s.set_border_width_all(width)
	s.border_color = color
	s.anti_aliasing = true
	return s


## フォーカスの わく：ボタンの 外がわを かこむ 輪（ボタンの 色に うもれない）
static func focus_ring(radius := 22) -> StyleBoxFlat:
	var s := outline(FOCUS, radius + 6, 5)
	s.set_expand_margin_all(6)
	return s


## わかち書きの 文を、空白と 句読点の あとでだけ 折りかえす ように する。
## そのままだと かなの 間なら どこでも 折れて「ミクロ／ごう」の ように ことばが 切れる（子どもが 読みにくい）。
## 字の 間に 見えない しるし（WJ）を はさむだけ。行に 入らない 長い ことばは いままで どおり 途中で 折れる。
static func nobreak(text: String) -> String:
	var out := ""
	var n := text.length()
	for i in n:
		var ch := text[i]
		out += ch
		if i + 1 < n and not BREAK_AFTER.has(ch) and not (text[i + 1] in [" ", "　", "\n"]):
			out += WJ
	return out


## どこでも 折れない 文（空白の 前後にも WJ）。前の ことばにも くっつく（ミッションの「 0 / 6」を 1 行め に のこさない）
static func glue(text: String) -> String:
	return WJ + text.replace(" ", WJ + " " + WJ)


## 自動で 折りかえす 本文の ラベル（ことばの 途中で 折らない）。あとで 文を 入れかえる ときも nobreak() を 通す
static func body(text: String, size := 26, color := INK, regular := true) -> Label:
	var l := label(nobreak(text), size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if regular:
		l.add_theme_font_override("font", Game.font_regular)
	return l


static func label(text: String, size := 26, color := INK, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	return l


static func button(text: String, size := 30, min_w := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	if min_w > 0.0:
		b.custom_minimum_size = Vector2(min_w, 0)
	return b


## 色の ボタン。黄・みどり・水色（下の BUTTON_ART の 色の 組）は 9 分割の 絵。ほかの 色と 押した 状態は StyleBoxFlat
static func colored_button(b: Button, bg: Color, border: Color) -> Button:
	var normal: StyleBox = rounded(bg, 22, 3, border)
	for name in BUTTON_ART:
		var pair: Array = BUTTON_ART[name]
		if bg.is_equal_approx(pair[0]) and border.is_equal_approx(pair[1]):
			normal = slice(name, normal)
	# 絵の 無い 色も、ボタンの 絵が 入って いれば 同じ 形（下の ふちが 厚い）の StyleBoxFlat に そろえる
	var raised := is_slice(normal) or art("button_9") != null
	if raised and normal is StyleBoxFlat:
		normal = raise(normal)
	var hover := rounded(bg.lightened(0.12), 22, 3, border)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", raise(hover) if raised else hover)
	b.add_theme_stylebox_override("pressed", rounded(border, 22, 3, border))
	return b


## 色の ボタンの 絵：名前 → [ぬり, ふち]（絵の 色と 同じ。ちがう 色の 組には 使わない）
const BUTTON_ART := {
	"button_yellow_9": [YELLOW, YELLOW_DARK],
	"button_green_9": [MINT, Color(0.35, 0.7, 0.5)],
	"button_sky_9": [SKY, Color(0.3, 0.55, 0.8)],
}

## 9 分割の 絵の 角の 大きさ（画面の px）。角の 半径と 同じ 値（記録 W4_01 9.4）。
## 絵は 納品の 元の 大きさ（2 倍）で 置き、SliceBox が 半分に 縮めて 描く（記録 10.5。全画面でも 角が ぼけない）
const SLICE_MARGIN := {
	"panel_9": 28, "bubble_9": 28, "bubble_talk": 30, "card_9": 30, "karte_paper_9": 20, "chip_9": 12, "button": 22,
}
## 絵の 1 px が 画面の 何 px か（納品の 絵は 画面の 2 倍で 描かれて いる）
const SLICE_ART_SCALE := 0.5
## 下の ふちが 厚い ボタンの 絵の 文字の 上げ（content margin 上 10・下 14。押した 絵は 12・12 の まま）
const RAISED_LIFT := 2
const SliceBox := preload("res://src/ui/slice_box.gd")


## 9 分割の 絵の 受け口：res://assets/ui/<name>.png が あれば SliceBox（絵を 半分に 縮めて 描く StyleBox）、無ければ fallback を そのまま 返す（絵は なくても よい）。
## 中身の 余白（content margin）・はみ出し（expand margin）は fallback と 同じ（箱の 大きさを 変えない）。
## fallback の ぬりが 少し すける（0.94 など）なら 絵も 同じだけ すける（modulate_color。ふちも すける）。
## 絵の 角は 角の 大きさの 2 倍より 低い・せまい 箱では くずれるので、そういう 札には 使わない（呼ぶ がわで StyleBoxFlat の まま）。
static func slice(name: String, fallback: StyleBox) -> StyleBox:
	var tex := art(name)
	if tex == null:
		return fallback
	var s := SliceBox.new()
	s.texture = tex
	s.art_scale = SLICE_ART_SCALE
	var m: int = SLICE_MARGIN.get(name, 0)
	if m == 0:
		for key in SLICE_MARGIN:
			if name.begins_with(key):
				m = SLICE_MARGIN[key]
	s.margin = m
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		s.set_content_margin(side, fallback.get_margin(side))   # -1（未設定）でなく 実際の 余白
	if fallback is StyleBoxFlat:
		var f := fallback as StyleBoxFlat
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			s.set_expand_margin(side, f.get_expand_margin(side))
		if f.bg_color.a < 1.0:
			s.modulate_color = Color(1, 1, 1, f.bg_color.a)
	if name.begins_with("button") and name != "button_pressed_9":
		s.content_margin_top -= RAISED_LIFT
		s.content_margin_bottom += RAISED_LIFT
	return s


## slice() が 絵の 箱を 返したか（絵が 無くて fallback の ままなら false）
static func is_slice(sb: StyleBox) -> bool:
	return sb is SliceBox


## ホバーなど 絵の 無い 状態の StyleBoxFlat を、となりの 絵（shape）の 形に そろえる：
## 絵が 下の ふちの 厚い ボタンなら、flat も 下の ふちを 2 倍に して 文字を 同じ 高さに（ホバーで 文字が とばない）。
## shape が 絵で なければ flat を そのまま 返す。
static func raised_like(shape: StyleBox, flat: StyleBoxFlat) -> StyleBoxFlat:
	if not is_slice(shape):
		return flat
	flat.border_width_bottom = flat.border_width_top * 2
	flat.content_margin_top = shape.content_margin_top
	flat.content_margin_bottom = shape.content_margin_bottom
	return flat


## flat を ボタンの 絵の 形に：下の ふちを 2 倍、文字を RAISED_LIFT 上げる（絵の ボタンと 同じ 高さ）
static func raise(flat: StyleBoxFlat) -> StyleBoxFlat:
	flat.border_width_bottom = flat.border_width_top * 2
	flat.content_margin_top -= RAISED_LIFT
	flat.content_margin_bottom += RAISED_LIFT
	return flat


## テスト用：ここに ある 名前の 絵は 無い ことに する（smoke.gd が 絵の 無い ときの 画面を 作って くらべる）
static var art_off: Array[String] = []


## 納品された絵（res://assets/ui/<name>.png）があれば そのテクスチャ、なければ null。
## 届いた UI・カードの挿絵・顔アイコンは、同じ名前で置くだけで ここから拾われる（docs/art_orders/取り込み手順.md）。
static func art(name: String) -> Texture2D:
	if name in art_off:
		return null
	var path := "res://assets/ui/%s.png" % name
	if ResourceLoader.exists(path):
		var t := load(path)
		if t is Texture2D:
			return t
	return null


## 納品された絵を 指定の大きさで出す TextureRect（絵が無ければ null）
static func art_rect(name: String, size: Vector2) -> TextureRect:
	var tex := art(name)
	if tex == null:
		return null
	var tr := TextureRect.new()
	tr.texture = tex
	tr.custom_minimum_size = size
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


## 小さい しるしの 絵（UI 順 2：ハート・ほし・錠・はんこ など。記録 12 章）を size で 出す TextureRect（絵が 無ければ null）。
## 絵は 出す 大きさの 2〜5 倍で 描かれて いるので、縮める ときは mipmaps つきの 線形（.import は mipmaps あり）。
## 線形だけで 0.2〜0.5 倍に 縮めると 細い ふちが ぎざぎざに なる（記録 12.2）
static func icon_rect(name: String, size: Vector2) -> TextureRect:
	var tr := art_rect(name, size)
	if tr != null:
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mark_art(tr, name, size)
	return tr


## テストの ための しるし：ノード n は 絵 name を 画面の size（px）で 描いて いる（smoke.gd の _check_ui_art が 見る：
## 受け口が 絵を 使って いるか、絵の ファイルより 大きく 描いて いないか）
static func mark_art(n: Node, name: String, size: Vector2) -> void:
	var d: Dictionary = n.get_meta("ui_art", {})
	d[name] = size
	n.set_meta("ui_art", d)


## 患者・ピコの 絵。<who>_face_<mood>.png（prefer_full なら 先に <who>_fullbody_<mood>.png）が あれば それ。
## 無ければ コードで 描く 仮の 顔（ピコは pico_face_normal.png → コードの 顔）。prefer_full の 仮の 絵は 顔 ＋ 上半身。
## mood：患者は "sick"／"happy"、ピコは "normal"／"happy"／"surprised"／"worried"。color は EpisodeDB.speaker(who)["color"]。
static func portrait(who: String, mood: String, size: Vector2, color: Color, prefer_full := false) -> Control:
	var names: Array[String] = []
	if prefer_full:
		names.append("%s_fullbody_%s" % [who, mood])
	names.append("%s_face_%s" % [who, mood])
	if who == "pico":
		names.append("pico_face_normal")
	for n in names:
		var tr := art_rect(n, size)
		if tr:
			tr.size = size
			return tr
	var c := Control.new()
	c.custom_minimum_size = size
	c.size = size
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		if who == "pico":
			draw_pico(c, c.size * 0.5 + Vector2(0, c.size.y * 0.05), minf(c.size.x, c.size.y) * 0.38)
		elif prefer_full:
			draw_person(c, c.size, color, mood)
		else:
			draw_face(c, c.size * 0.5, minf(c.size.x, c.size.y) * 0.44, color, mood))
	return c


## portrait() が 絵（PNG）を 見つけるか（テストが 両方の 道を 通った ことを 見る）
static func has_portrait_art(who: String, mood: String) -> bool:
	return art("%s_face_%s" % [who, mood]) != null


## ドクター・ピコの 仮の 顔（絵が 無い とき）。r は 顔の 半径
static func draw_pico(ci: CanvasItem, c: Vector2, r: float) -> void:
	var k := r / 34.0
	var dark := Color(0.2, 0.2, 0.3)
	ci.draw_circle(c + Vector2(0, 2) * k, 36 * k, Color(0.3, 0.45, 0.6, 0.25))
	ci.draw_circle(c, r, Color(0.75, 0.92, 1.0))
	ci.draw_line(c + Vector2(0, -34) * k, c + Vector2(0, -46) * k, Color(0.3, 0.45, 0.6), 4 * k)
	ci.draw_circle(c + Vector2(0, -48) * k, 6 * k, Color(1.0, 0.8, 0.3))
	ci.draw_circle(c + Vector2(-12, -4) * k, 6 * k, dark)
	ci.draw_circle(c + Vector2(12, -4) * k, 6 * k, dark)
	ci.draw_circle(c + Vector2(-10, -6) * k, 2 * k, Color.WHITE)
	ci.draw_circle(c + Vector2(14, -6) * k, 2 * k, Color.WHITE)
	ci.draw_arc(c + Vector2(0, 8) * k, 10 * k, 0.2, PI - 0.2, 12, dark, 3 * k)


## 患者の 仮の 顔：はだ色の 丸 ＋ 患者の 色の かみ ＋ 目 ＋ 口。
## happy は にっこり。それ以外（sick など）は こまった まゆ ＋ への字の 口 ＋ あせ 1 つぶ。
static func draw_face(ci: CanvasItem, c: Vector2, r: float, color: Color, mood: String) -> void:
	var skin := Color(1.0, 0.9, 0.8)
	var dark := Color(0.27, 0.2, 0.25)
	var w := maxf(2.0, r * 0.08)
	ci.draw_circle(c + Vector2(0, r * 0.06), r * 1.02, Color(0.3, 0.2, 0.25, 0.12))
	ci.draw_circle(c, r, skin)
	# かみ：顔の 上を おおう 弧（弦で 切った 形）
	var hair := PackedVector2Array()
	for i in 25:
		var a := PI + 0.22 + (PI - 0.44) * i / 24.0
		hair.append(c + Vector2(cos(a), sin(a)) * r * 1.04)
	ci.draw_colored_polygon(hair, color.darkened(0.3))
	ci.draw_circle(c + Vector2(-r * 0.58, r * 0.3), r * 0.15, Color(1.0, 0.6, 0.65, 0.45))
	ci.draw_circle(c + Vector2(r * 0.58, r * 0.3), r * 0.15, Color(1.0, 0.6, 0.65, 0.45))
	for sx in [-1.0, 1.0]:
		ci.draw_circle(c + Vector2(sx * r * 0.34, r * 0.08), r * 0.1, dark)
		ci.draw_circle(c + Vector2(sx * r * 0.34 + r * 0.03, r * 0.05), r * 0.035, Color.WHITE)
	if mood == "happy":
		ci.draw_arc(c + Vector2(0, r * 0.3), r * 0.28, 0.3, PI - 0.3, 14, dark, w)
	else:
		ci.draw_arc(c + Vector2(0, r * 0.68), r * 0.24, PI + 0.45, TAU - 0.45, 14, dark, w)
		for sx in [-1.0, 1.0]:
			ci.draw_line(c + Vector2(sx * r * 0.5, -r * 0.1), c + Vector2(sx * r * 0.22, -r * 0.2), dark, w)
		var drop := c + Vector2(r * 0.8, -r * 0.02)
		ci.draw_colored_polygon(PackedVector2Array([drop + Vector2(0, -r * 0.24), drop + Vector2(-r * 0.09, -r * 0.02), drop + Vector2(r * 0.09, -r * 0.02)]), Color(0.55, 0.8, 1.0))
		ci.draw_circle(drop, r * 0.1, Color(0.55, 0.8, 1.0))


## 患者の 仮の 全身（上半身）：患者の 色の ふく ＋ くび ＋ 顔。はなしの 画面の 大きい わく用
static func draw_person(ci: CanvasItem, size: Vector2, color: Color, mood: String) -> void:
	var r := size.x * 0.3
	var c := Vector2(size.x * 0.5, size.y * 0.36)
	var top := c.y + r * 0.95
	var shirt := rounded(color, int(size.x * 0.2), 4, color.darkened(0.25))
	shirt.corner_radius_bottom_left = 0
	shirt.corner_radius_bottom_right = 0
	shirt.border_width_bottom = 0
	ci.draw_style_box(shirt, Rect2(size.x * 0.14, top, size.x * 0.72, size.y - top - 5.0))   # 下は 台紙の ふちの 手前まで
	ci.draw_rect(Rect2(c.x - r * 0.28, c.y + r * 0.7, r * 0.56, r * 0.5), Color(1.0, 0.86, 0.75))
	draw_face(ci, c, r, color, mood)


## からだの地図の 絵：bodymap_<who>.png →（はなちゃんだけ）仮の SVG → null。
## ほかの 人の 絵で 代わりに しない（おとうさんに はなちゃんの 体が 出ると、同じ 子の 体の 中に 見える）。
## null なら body_map.gd が コードで 描く（患者の 色・大人と 子どもの 体）
static func bodymap(who: String) -> Texture2D:
	var tex := art("bodymap_%s" % who)
	if tex == null and who == "hana" and ResourceLoader.exists("res://assets/ui/body_map.svg"):
		tex = load("res://assets/ui/body_map.svg")
	return tex


## 小さい ほし 3 つ（flags の 数だけ 黄色）。r は ほしの 半径
## 絵（star_full／star_empty。2 枚とも ある とき）が あれば 1 辺 r × STAR_ART の 絵（ほしの 形が いまと 同じ 大きさ。
## 絵には ふちが あるので 影は 描かない）。箱の 大きさは 絵が 無い ときと 同じ（絵は 箱から 少し はみ出す）
static func stars(flags: Array, r: float, gap := 6.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(r * 6.0 + gap * 2.0, r * 2.0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var full := art("star_full")
	var empty := art("star_empty")
	var side := r * STAR_ART
	if full != null and empty != null:
		c.name = "StarsArt"
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mark_art(c, "star_full", Vector2(side, side))
		mark_art(c, "star_empty", Vector2(side, side))
	c.draw.connect(func():
		for p in star_parts(flags, r, gap, c.size.y, full, empty):
			if p.has("tex"):
				draw_pic(c, p["tex"], p["rect"])
			else:
				draw_poly(c, p["poly"], p["color"], p["center"]))
	return c


## T.stars() の 描く もの（高さ h の 箱。smoke.gd の _check_ui_art が 中心・大きさ・のこりの 順・絵か コードかを 見る）。
## 絵（full・empty の 2 枚とも ある とき）：ほし 3 つ {"center", "full", "tex", "rect"}。無い とき：かげと ほしの 多角形
## {"poly", "color"}（ほし 1 つに 2 つ）。絵は 呼ぶ 側が 持って いる こと（ここで load すると、描いた あと 画面に 出る 前に
## 絵が 手ばなされて 白い 四角に なる。ためした）
static func star_parts(flags: Array, r: float, gap: float, h: float, full: Texture2D, empty: Texture2D) -> Array:
	var out: Array = []
	var side := r * STAR_ART
	for i in 3:
		var p := Vector2(r + i * (r * 2.0 + gap), h * 0.5 + r * 0.06)
		if full != null and empty != null:
			out.append({"center": p, "full": bool(flags[i]), "tex": full if flags[i] else empty,
				"rect": Rect2(p - Vector2(side, side) * 0.5, Vector2(side, side))})
		else:
			out.append({"center": p, "poly": star_points(p + Vector2(0, r * 0.1), r * 1.12), "color": Color(0.45, 0.3, 0.1, 0.25)})
			out.append({"center": p, "full": bool(flags[i]), "poly": star_points(p, r), "color": YELLOW if flags[i] else Color(0.93, 0.91, 0.92)})
	return out


## ほしの 絵の 1 辺 ÷ ほしの 半径（記録 11.5：絵の ほしの 外形 116 px ÷ 128 で、とがった ほしと 同じ 大きさに 見える）
const STAR_ART := 2.1


## 画面の拡大率（SubViewport を くっきり描くため）
static func window_scale(c: Control) -> float:
	var vp := c.get_viewport()
	if vp == null:
		return 1.0
	return clampf(vp.get_screen_transform().get_scale().x, 1.0, 3.0)


## ハートや星などを描く小さい Control
static func star_points(center: Vector2, r: float, inner := 0.45) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + TAU * i / 10.0
		var rr := r if i % 2 == 0 else r * inner
		pts.append(center + Vector2(cos(a), sin(a)) * rr)
	return pts


## 絵・形を 描いて、テストの ための 書きとめ（ci に メタ "ui_drawn"（配列）が ある ときだけ。smoke.gd の _check_ui_art が
## ハート・ほしで 何を どこに 描いたかを 見る。ヘッドレスでも draw は 走る）
static func draw_pic(ci: CanvasItem, tex: Texture2D, rect: Rect2, mod := Color.WHITE) -> void:
	ci.draw_texture_rect(tex, rect, false, mod)
	_note_drawn(ci, {"tex": tex, "rect": rect, "mod": mod})


## 絵の 一部（src：絵の 画素の 四角）を rect に 描く（はなしの 見出しの 3 分割）。書きとめに "src" も 入れる
static func draw_pic_part(ci: CanvasItem, tex: Texture2D, rect: Rect2, src: Rect2) -> void:
	ci.draw_texture_rect_region(tex, rect, src)
	_note_drawn(ci, {"tex": tex, "rect": rect, "src": src, "mod": Color.WHITE})


static func draw_poly(ci: CanvasItem, pts: PackedVector2Array, color: Color, center: Vector2) -> void:
	ci.draw_colored_polygon(pts, color)
	_note_drawn(ci, {"poly": center, "color": color})


static func _note_drawn(ci: CanvasItem, d: Dictionary) -> void:
	if ci.has_meta("ui_drawn"):
		(ci.get_meta("ui_drawn") as Array).append(d)


## 絵・形の ほかに 描いた もの（字 など）を 書きとめる（draw の 中から。テストが 見る）
static func note_drawn(ci: CanvasItem, d: Dictionary) -> void:
	_note_drawn(ci, d)


static func draw_heart(ci: CanvasItem, center: Vector2, r: float, color: Color) -> void:
	ci.draw_circle(center + Vector2(-r * 0.5, -r * 0.3), r * 0.55, color)
	ci.draw_circle(center + Vector2(r * 0.5, -r * 0.3), r * 0.55, color)
	var tri := PackedVector2Array([center + Vector2(-r * 1.02, -r * 0.12), center + Vector2(r * 1.02, -r * 0.12), center + Vector2(0, r * 0.95)])
	ci.draw_colored_polygon(tri, color)
	_note_drawn(ci, {"heart": center, "r": r, "color": color})


## ---------------------------------------------------------------- 流れの 画面の へや（背景の 絵）
## カルテえらび・よそう・たび・みちの ちず・みつけた カード・カルテ・ずかんの うしろに、はなしの 画面と 同じ
## しんりょうじょの へやを しく（はなしの 画面だけ 絵が あって、ほかが 1 色の 紙だと、べつの ゲームに 見えた）。
## 絵は 順に さがす：name（発注した 本番の 背景。flow_bg ／ zukan_bg）→ flow_room（まにあわせ：consult_bg から いすと ハートを
## 消した へや）。どれも 無ければ 何も 置かない（1 色の まま ＝ 前と 同じ）。
## 絵の 上に 画面の 色を うすく かけ（ROOM_VEIL）、パネルの ある まん中は もう 少し こく（ROOM_CENTER。ふちは ぼかす）：
## カーテン・まど・ゆかは くっきり 見えて、まん中は しずかに なり、パネルの 字の 読みやすさは 変わらない。
const ROOM_STOPGAP := "flow_room"
const ROOM_VEIL := 0.25
const ROOM_CENTER := 0.45
## まん中の こい ところ（1280×720 の 画面で）：中心からの よこ・たての はんぶんの はば と ぼかしの はば
const ROOM_CENTER_HALF := Vector2(470, 250)
const ROOM_CENTER_FEATHER := Vector2(120, 80)
static var _room_mask: ImageTexture = null


## 背景の 絵の 名前（name → flow_room の 順に、ある もの。無ければ ""）
static func room_art(name := "flow_bg") -> String:
	for n in [name, ROOM_STOPGAP]:
		if art(n) != null:
			return n
	return ""


## parent（全面の Control）に へやの 絵と 色の ベールを しく。置いた 入れ物（名前 "Backdrop"）を 返す。絵が 無ければ null
static func add_backdrop(parent: Control, bg: Color, name := "flow_bg") -> Control:
	var pic := room_art(name)
	if pic == "":
		return null
	var root := Control.new()
	root.name = "Backdrop"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # 1920×1080 の 絵を 縮めて 描く（.import は mipmaps あり）
	var tr := TextureRect.new()
	tr.name = "Room"
	tr.texture = art(pic)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tr)
	mark_art(root, pic, Vector2(1280, 720))
	var veil := ColorRect.new()
	veil.name = "Veil"
	veil.color = Color(bg, ROOM_VEIL)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(veil)
	var mid := TextureRect.new()
	mid.name = "Center"
	mid.texture = room_mask()
	mid.modulate = bg
	mid.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mid.stretch_mode = TextureRect.STRETCH_SCALE
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mid)
	parent.add_child(root)
	return root


## まん中の こい ところの 形（白、すけぐあいが 形。160×90 を 画面いっぱいに のばす）
static func room_mask() -> ImageTexture:
	if _room_mask != null:
		return _room_mask
	var w := 160
	var h := 90
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var k := Vector2(1280.0 / w, 720.0 / h)
	for y in h:
		for x in w:
			var p := Vector2((x + 0.5) * k.x - 640.0, (y + 0.5) * k.y - 360.0).abs()
			var dx := clampf((p.x - ROOM_CENTER_HALF.x) / ROOM_CENTER_FEATHER.x, 0.0, 1.0)
			var dy := clampf((p.y - ROOM_CENTER_HALF.y) / ROOM_CENTER_FEATHER.y, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, (1.0 - maxf(dx, dy)) * ROOM_CENTER))
	_room_mask = ImageTexture.create_from_image(img)
	return _room_mask


## 絵の 見える ところ（アルファが INK_ALPHA より こい 画素の 四角。絵の 画素の 座標）。Image.get_used_rect() は
## アルファ 1/255 でも 数えるので、ほとんど 見えない もや（はなちゃんの 全身の 絵は はば 1020 px。見える 人は 490 px）まで
## 入る。8 分の 1 に 縮めて しらべ、1 マス ぶん そとへ ひろげる（見える ところを 切らない）。絵が 無ければ 空
const INK_ALPHA := 0.06
static func ink_rect(img: Image) -> Rect2:
	if img == null or img.is_empty():
		return Rect2()
	var im: Image = img.duplicate()
	if im.is_compressed():
		im.decompress()
	var step := 8
	var w := maxi(im.get_width() / step, 1)
	var h := maxi(im.get_height() / step, 1)
	im.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var lo := Vector2i(w, h)
	var hi := Vector2i(-1, -1)
	for y in h:
		for x in w:
			if im.get_pixel(x, y).a > INK_ALPHA:
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	if hi.x < 0:
		return Rect2()
	var k := Vector2(img.get_width(), img.get_height()) / Vector2(w, h)
	var a := (Vector2(lo) - Vector2.ONE) * k
	var b := (Vector2(hi) + Vector2(2, 2)) * k
	a = a.clamp(Vector2.ZERO, Vector2(img.get_size()))
	b = b.clamp(Vector2.ZERO, Vector2(img.get_size()))
	return Rect2(a, b - a)


## 絵の 見える ところ（ink_rect）だけを 切りだして 出す（TextureRect の 絵を AtlasTexture に かえる）。比は かえない
## （stretch_mode は そのまま。KEEP_ASPECT_CENTERED なら のばさない）。返すのは 見える ところの はば ÷ 高さ
## （絵が 無い・見える ところが 無い ときは 何も しないで 絵の まま の 比）。しらべた 四角は 絵ごとに おぼえる。
## みつけた カードの タイル・カルテの かいけつの 段が 使う（カルテえらびの _trim_body と 同じ 考え）
static var _ink_cache := {}
static func trim_to_ink(tr: TextureRect) -> float:
	if tr == null or tr.texture == null:
		return 1.0
	var src: Texture2D = tr.texture
	if src is AtlasTexture:
		return src.get_width() / maxf(src.get_height(), 1.0)
	var key := src.resource_path if src.resource_path != "" else str(src.get_instance_id())
	if not _ink_cache.has(key):
		var used := ink_rect(src.get_image())
		_ink_cache[key] = used if used.has_area() else Rect2(Vector2.ZERO, src.get_size())
	var region: Rect2 = _ink_cache[key]
	var at := AtlasTexture.new()
	at.atlas = src
	at.region = region
	tr.texture = at
	tr.set_meta("ink_region", region)
	return region.size.x / maxf(region.size.y, 1.0)


## ポップアップ（ものしりカード・ずかんの カルテ・ポーズ・タイトルの かくにん）の うしろを くらく する 幕。
## 色を まぜる（こい 茶色を 45 ％ かさねる）と クリーム色の へやが 茶色っぽい 灰色に にごった。かけ算で くらく すると
## へやの 色（カーテンの 黄色・タイルの 赤）は 色の まま 少し くらく なる。かける 色は 灰色（r・g・b が 同じ）：
## むらさきに よせた（0.70, 0.68, 0.78）ら クリームの へやが 青く なり、あざやかさが 半分に なった。
## どの ポップアップも この 1 つ
const POPUP_DIM := Color(0.72, 0.72, 0.72)
static func popup_dim() -> ColorRect:
	var dim := ColorRect.new()
	dim.name = "PopupDim"
	dim.color = POPUP_DIM
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	dim.material = m
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return dim
