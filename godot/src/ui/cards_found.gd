extends "res://src/ui/flow_screen.gd"
## みつけた ものしりカード：場面を クリアした あと、その 場面で はじめて みつけた カードが あれば 出る（Game の "cards" フェーズ）。
## カードは タイル（大きい 絵と だいめい）で ならべる。主ボタン「つぎへ ▶」に フォーカスが あり、読まずに 進んで よい。
## - タイルは いつも 同じ 大きさ（TILE。カードの 数・だいめいの 長さで かわらない。前は 1 行の だいめいだけ だと ひくく なり、
##   2〜3 まいと 4〜5 まいで 大きさが ちがった）。5 まいまで 1 列、6 まい いじょうは 2 列（上の 列に 半分 より 1 まい 多く）
## - 絵は タイルの 上の PIC（みじかい 辺 170 px）。納品の 挿絵は 見える ところ（T.ink_rect）だけを 切りだして 比の まま
##   大きく（挿絵は まわりに すきとおった よはくが ある）。挿絵が 無い カードは 3D の 絵（PIC の 大きさで はかって 入れる）
## - だいめいは 絵の 下。行は laid_out() が 決める（ことばの さかいで、幅 TITLE_W。前と 同じ 折りかた）。2 行まで
##   （3 行に なる だいめいは 字を TITLE_MIN まで 小さく する）
## - まだ 開いて いない カードは タイルの 右上の かどに ピンクの まる（ずかんと 同じ しるし）。開くと 消えて、タイルは ミントの わく
## - ピコの ひとことは 下の だん、主ボタンの ひだり（上を タイルに あける）
## タイルを えらぶと その カードを 大きく 開き（card.gd）、とじると この 画面の 同じ タイルに もどる。
## 読まなかった カードも ずかんに 入って いる（まだ 開いて いない しるし つき）。
## とおりみちの 場面では 出さない。みつけた カードが 無ければ 出さない。時間で 勝手に 進まない

signal finished

const CardPopup := preload("res://src/ui/card.gd")
const TILE := Vector2(220, 246)
const PIC := Vector2(184, 170)
const PIC_TOP := 12.0         # タイルの 上から 絵まで（ふち 4 px の 内がわから 8 px。前は 6 で、上まで 描いた 絵が ふちに ついて 見えた）
const TILE_BORDER := 4.0      # タイルの ふちの 太さ（_style_tile）
const PIC_AIR := 8.0          # 描いた 絵と ふちの 内がわの あき（上・よこ。overflow() が 見る）
const TITLE_W := 164.0        # だいめいの 行の 幅（前の タイルと 同じ。折りかたを かえない）
const TITLE_TOP := 182.0      # タイルの 上から だいめいの 場所まで（絵の すぐ 下。字の 箱の 上には もともと あきが ある）
const TITLE_H := 60.0         # だいめいの 箱の 高さ（2 行 ＝ 32 ＋ 32 − 4。下は ふちの 内がわまで 0 px、字の 下には あきが ある）
const TITLE_LINE_SPACING := -4   # だいめいの 行の あいだ（テーマは 3。2 行で 67 px に なり、タイルの 下の ふちに ついて いた）
const TITLE_SIZE := 22       # だいめいの 字（ことばの とちゅうで 折れない ように、入らなければ TITLE_MIN まで 小さく する）
const TITLE_MIN := 18
const TITLE_LINES := 2
const GAP := 12.0
const MAX_TILES := 5          # 1 列に ならぶ 数。これより 多い ときは 2 列
const MAX_ALL := 8            # 2 列で ならぶ 数（どの 場面でも これより 多くは みつからない。テストが 見る。しょくどうは 8 まい）
const ROW2_GAP := 10.0
const ROW_Y := 36.0           # タイルの ならぶ ところの 上（見出しの 下）
const ROW_BOTTOM := 540.0     # タイルの ならぶ ところの 下（主ボタンと ピコの だんの 上 8 px）
const BUTTON_Y := 548.0
const BUBBLE_POS := Vector2(20, 548)
const BUBBLE_W := 770.0
const NEW_R := 11.0           # まだ 開いて いない しるしの 半径
const SAY_TEXT := "えらぶと よめるよ。あとで ずかんでも よめるよ。"

var stage_id := ""
var keys: Array = []
var tiles: Array[Button] = []    # テストが 押す
var button: Button               # 主ボタン「つぎへ ▶」
var popup: Control = null        # いま 開いて いる カード（テストが 見る）
var _titles: Array[Label] = []
var rows := 1                    # タイルの 列の かず（7 まい いじょうで 2。テストが 見る）
var row_y := ROW_Y               # タイルの 列の 上の はし（box の 中。テストが 見る）
var _bubble: PanelContainer
var new_marks: Array = []        # まだ 開いて いない しるし（タイルごと。開いた タイルは null。テストが 見る）
var pictures: Array[Control] = []   # タイルの 絵（テストが 大きさを 見る）


func setup(sid: String, found: Array) -> void:
	stage_id = sid
	keys = found.duplicate()


func _ready() -> void:
	var box := make_stage(Color(1.0, 0.97, 0.9))
	add_heading("みつけた ものしりカード")
	# ピコの ひとこと（読むのは じぶんで えらぶ）：下の だん、主ボタンの ひだり
	_bubble = PanelContainer.new()
	var bsb := T.rounded(Color.WHITE, 26, 4, EpisodeDB.PICO["color"])
	bsb.content_margin_top = 9
	bsb.content_margin_bottom = 9
	_bubble.add_theme_stylebox_override("panel", bsb)
	_bubble.position = BUBBLE_POS
	_bubble.size = Vector2(BUBBLE_W, 0)
	box.add_child(_bubble)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 14)
	_bubble.add_child(bh)
	var pico := T.portrait("pico", "happy", Vector2(64, 64), EpisodeDB.PICO["color"])
	pico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(pico)
	var say := T.body(SAY_TEXT, 28)
	say.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	say.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(say)
	# タイルの ならび（いつも 同じ 大きさ。よこは まんなかに よせる。たては 見出しと 下の だんの あいだの まんなか）
	var n := keys.size()
	# 6 まい いじょうは 2 列（上の 列に 半分 より 1 まい 多く）
	rows = 2 if n > MAX_TILES else 1
	var cols := int(ceil(float(n) / float(rows)))
	var tile := TILE
	var block_h := tile.y * rows + ROW2_GAP * (rows - 1)
	row_y = ROW_Y + floorf((ROW_BOTTOM - ROW_Y - block_h) * 0.5)
	for i in n:
		var key: String = keys[i]
		var card := StageDB.card(stage_id, key)
		var b := Button.new()
		b.name = "Tile_%s" % key
		var r := i / cols
		var c := i % cols
		var in_row := mini(cols, n - r * cols)
		var x0 := (1180.0 - (in_row * tile.x + maxf(in_row - 1, 0) * GAP)) * 0.5
		b.position = Vector2(x0 + c * (tile.x + GAP), row_y + r * (tile.y + ROW2_GAP))
		b.size = tile
		b.custom_minimum_size = tile
		_style_tile(b, false)
		var pic := tile_picture(key, stage_id)   # タイルは 止まった 絵（ななめ前）
		pic.name = "TilePicture"
		pic.position = Vector2((tile.x - PIC.x) * 0.5, PIC_TOP)
		pic.size = PIC
		b.add_child(pic)
		pictures.append(pic)
		var tt := String(card.get("title", ""))
		var title := T.label(laid_out(tt), title_size(tt), T.INK)
		title.autowrap_mode = TextServer.AUTOWRAP_OFF   # 行は laid_out() が 決める（ブラウザ版の 折りかえしは WJ を 守らない ことが ある）
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.add_theme_constant_override("line_spacing", TITLE_LINE_SPACING)
		title.position = Vector2(8, TITLE_TOP)
		title.size = Vector2(tile.x - 16, TITLE_H)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(title)
		_titles.append(title)
		var mark: Control = null
		if SaveData.card_is_new(stage_id, key) or not SaveData.card_seen(stage_id, key):
			mark = _new_mark(tile)
			b.add_child(mark)
		new_marks.append(mark)
		b.pressed.connect(func(): open(i))
		box.add_child(b)
		tiles.append(b)
	# 右下：主ボタン（はじめから 押せる。読まなくても 進める）
	button = T.button("つぎへ ▶", 32)
	button.position = Vector2(810, BUTTON_Y)
	button.size = Vector2(370, 82)
	T.colored_button(button, T.YELLOW, T.YELLOW_DARK)
	button.pressed.connect(func():
		if not locked() and popup == null:
			lock()
			Sfx.play("click")
			finished.emit())
	box.add_child(button)
	# 矢印の 行き先：タイルの 下は 主ボタン、主ボタンの 上と ひだりは タイル。はしでは とまる
	# 2 列の ときは 上の 列の 下 ＝ 下の 列（同じ 位置か いちばん 近い もの）、下の 列の 上 ＝ 上の 列
	for i in tiles.size():
		var b := tiles[i]
		var r := i / cols
		b.focus_neighbor_bottom = b.get_path_to(button)
		b.focus_neighbor_top = NodePath(".")
		if rows == 2 and r == 0:
			b.focus_neighbor_bottom = b.get_path_to(_nearest_tile(b, 1, cols))
		elif rows == 2 and r == 1:
			b.focus_neighbor_top = b.get_path_to(_nearest_tile(b, 0, cols))
		b.focus_neighbor_left = NodePath(".") if i == 0 else b.get_path_to(tiles[i - 1])
		b.focus_neighbor_right = b.get_path_to(button) if i == tiles.size() - 1 else b.get_path_to(tiles[i + 1])
	button.focus_neighbor_right = NodePath(".")
	button.focus_neighbor_bottom = NodePath(".")
	if tiles.is_empty():
		button.focus_neighbor_top = NodePath(".")
		button.focus_neighbor_left = NodePath(".")
	else:
		button.focus_neighbor_top = button.get_path_to(tiles[tiles.size() - 1])
		button.focus_neighbor_left = button.get_path_to(tiles[tiles.size() - 1])
	set_focus(button)
	lock()


## 列 row の タイルで、b と よこの 位置が いちばん 近い もの
func _nearest_tile(b: Button, row: int, cols: int) -> Button:
	var best: Button = null
	for k in tiles.size():
		if k / cols != row:
			continue
		if best == null or absf(tiles[k].position.x - b.position.x) < absf(best.position.x - b.position.x):
			best = tiles[k]
	return best


## だいめいの 折れて よい ところ：空白の あと・「（」の 前・ひらがなと カタカナの さかい（「かぜ｜ウイルス｜だいおう」）。
## ただし 1 字の じょし（「コレステロールの かたまり」の「の」）は 前の ことばに つける（行の はじめに じょしを 出さない）。
## ほかの 字の あいだは 折らない（T.nobreak）。タイルは せまいので、ことばの さかいで 2〜3 行に する
const PARTICLES := "のはがをにとでも"


static func segments(title: String) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for i in title.length():
		var ch := title[i]
		if cur != "" and (ch == "（" or (_script(ch) * _script(cur[cur.length() - 1]) < 0 and not _lone_particle(title, i))):
			out.append(cur)
			cur = ""
		if ch == " " or ch == "　":
			if cur != "":
				out.append(cur + ch)
			cur = ""
			continue
		cur += ch
	if cur != "":
		out.append(cur)
	return out


## i の 字が 1 字だけの じょし（あとが 空白か おわり）か
static func _lone_particle(title: String, i: int) -> bool:
	if not PARTICLES.contains(title[i]):
		return false
	return i + 1 >= title.length() or title[i + 1] == " " or title[i + 1] == "　"


## 行の はしの 空白を とる（全角の 空白 U+3000 も。strip_edges は とらない）
static func _trim(s: String) -> String:
	return s.strip_edges().lstrip("　").rstrip("　").strip_edges()


## ひらがな ＝ 1、カタカナ（ー を ふくむ）＝ -1、ほか ＝ 0
static func _script(ch: String) -> int:
	var c := ch.unicode_at(0)
	if c >= 0x3041 and c <= 0x309F:
		return 1
	if c >= 0x30A0 and c <= 0x30FF:
		return -1
	return 0


## 画面に 出す 形：かたまりを 行に つめて「\n」で つなぐ（折る ところを じぶんで 決める）。
## 折りかえしを ラベルに まかせると、ブラウザ版では WJ が 守られず「しょくどう（食 / 道）」と 漢字の 中で 折れた
static func laid_out(title: String) -> String:
	return "\n".join(title_lines(title, title_size(title)))


## だいめいの 行：かたまりを 前から じゅんに、タイルの 幅に 入る だけ 1 行に つめる
static func title_lines(title: String, size: int) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for seg in segments(title):
		var trial := cur + seg
		if cur != "" and _width(_trim(trial), size) > TITLE_W:
			out.append(_trim(cur))
			cur = seg
		else:
			cur = trial
	if _trim(cur) != "":
		out.append(_trim(cur))
	return out


static func _width(text: String, size: int) -> float:
	return Game.font_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## だいめいの 字の 大きさ：どの かたまりも 1 行に 入り、行が TITLE_LINES までの 大きさ（TITLE_SIZE から TITLE_MIN まで）
static func title_size(title: String) -> int:
	var parts := segments(title)
	var size := TITLE_SIZE
	while size > TITLE_MIN:
		var ok := true
		for p in parts:
			if Game.font_bold.get_string_size(_trim(p), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > TITLE_W:
				ok = false
		if ok and title_lines(title, size).size() <= TITLE_LINES:
			break
		size -= 1
	return size


## タイルの 絵：納品の 挿絵は 見える ところだけを 切りだす（比の まま。のばさない）。無ければ 3D の 絵（止まった 角度）
static func tile_picture(key: String, sid: String) -> Control:
	var pic := CardPopup.picture(key, sid, PIC, false)
	var tr := pic as TextureRect
	if tr != null:
		T.trim_to_ink(tr)
		tr.custom_minimum_size = PIC
	return pic


## まだ 開いて いない しるし：タイルの 右上の まるい かどの 上に ピンクの まる（ずかんの しるしと 同じ 色）と 白い ほし
func _new_mark(tile: Vector2) -> Control:
	var dot := Control.new()
	dot.name = "NewMark"
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var d := NEW_R * 2.0 + 6.0
	dot.size = Vector2(d, d)
	dot.position = Vector2(tile.x - d * 0.5 - 4.0, 4.0 - d * 0.5)   # まるい かどの 上（絵に かからない）
	dot.draw.connect(func():
		var c := dot.size * 0.5
		dot.draw_circle(c, NEW_R + 3.0, Color.WHITE)
		dot.draw_circle(c, NEW_R, Color(0.95, 0.3, 0.45))
		dot.draw_colored_polygon(T.star_points(c, NEW_R * 0.62, 0.45), Color(1, 1, 1, 0.95)))
	return dot


func _style_tile(b: Button, opened: bool) -> void:
	var border := T.MINT.darkened(0.2) if opened else T.YELLOW_DARK
	var bg := Color(0.95, 1.0, 0.96) if opened else T.CREAM
	b.add_theme_stylebox_override("normal", T.rounded(bg, 22, 4, border))
	b.add_theme_stylebox_override("hover", T.rounded(bg.lightened(0.3), 22, 4, border))
	b.add_theme_stylebox_override("pressed", T.rounded(T.YELLOW, 22, 4, border))
	b.add_theme_stylebox_override("focus", T.rounded(Color.TRANSPARENT, 24, 6, T.FOCUS))


## i 番めの カードを 大きく 開く。とじたら その タイルに フォーカスを もどす
func open(i: int) -> void:
	if locked() or popup != null or i < 0 or i >= tiles.size():
		return
	var key: String = keys[i]
	Sfx.play("card")
	var p := CardPopup.new()
	p.setup(StageDB.card(stage_id, key), key, stage_id)
	Game.add_overlay(p)
	popup = p
	# うしろの「つぎへ」は カードを 開いて いる あいだ かくす（カードの わくの 下に 帯の ように 見えて いた）
	button.visible = false
	SaveData.open_card(stage_id, key)
	if new_marks[i] != null:
		(new_marks[i] as Control).queue_free()
		new_marks[i] = null
	p.closed.connect(func():
		popup = null
		button.visible = true
		_style_tile(tiles[i], true)
		lock()
		set_focus(tiles[i]))


## はみ出し（テストが 見る）
func overflow() -> String:
	if keys.size() > MAX_ALL:
		return "カードが %d まい（%d まいまで）" % [keys.size(), MAX_ALL]
	for i in _titles.size():
		var l := _titles[i]
		if l.get_line_count() > TITLE_LINES:
			return "タイル %s の だいめいが %d 行" % [keys[i], l.get_line_count()]
		var tt := String(StageDB.card(stage_id, keys[i]).get("title", ""))
		for p in segments(tt):
			if _width(_trim(p), title_size(tt)) > TITLE_W:
				return "タイル %s の だいめいが ことばの とちゅうで 折れる（%s）" % [keys[i], p]
		# 行は じぶんで 決めた もの だけ（ラベルの 折りかえしに まかせない）：どの 行も 幅に 入り、ことばの さかいで 切れて いる
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			return "タイル %s の だいめいを ラベルが 折りかえす（ブラウザ版では ことばの とちゅうで 折れる）" % keys[i]
		var lines := String(l.text).split("\n")
		if "".join(lines).replace(" ", "").replace("　", "") != tt.replace(" ", "").replace("　", ""):
			return "タイル %s の だいめいの 行 %s が だいめいと ちがう" % [keys[i], lines]
		for ln in lines:
			if _width(ln, title_size(tt)) > TITLE_W:
				return "タイル %s の だいめいの 行「%s」が タイルに 入らない" % [keys[i], ln]
			if not _on_border(tt, ln):
				return "タイル %s の だいめいの 行「%s」が ことばの とちゅうで 切れて いる" % [keys[i], ln]
			if ln != lines[0] and _lone_particle(ln, 0):
				return "タイル %s の だいめいの 行「%s」が じょしで はじまる" % [keys[i], ln]
	var bs := _bubble.get_combined_minimum_size()
	if bs.y > button.size.y + 2.0:
		return "ふきだしが 高い（%.0f px。1 行で 主ボタンの 高さ まで）" % bs.y
	if BUBBLE_POS.x + maxf(_bubble.size.x, bs.x) > button.position.x - 16.0:
		return "ふきだしが 主ボタンに ちかい"
	var top := INF
	var bottom := -INF
	for k in tiles.size():
		var b := tiles[k]
		if b.size != TILE:
			return "タイル %s の 大きさが %s（いつも %s）" % [b.name, b.size, TILE]
		if b.position.y < ROW_Y or b.position.y + b.size.y > ROW_BOTTOM:
			return "タイル %s が 見出しと 下の だんの あいだに 入らない（y %.0f〜%.0f）" % [b.name, b.position.y, b.position.y + b.size.y]
		if b.position.x < 0.0 or b.position.x + b.size.x > 1180.0:
			return "タイル %s が よこに はみ出す" % b.name
		top = minf(top, b.position.y)
		bottom = maxf(bottom, b.position.y + b.size.y)
		# だいめいが タイルの 中に 入る・絵と かさならない
		var t := _titles[k]
		# （ラベルは 中身より ひくい 箱を じぶんで のばすので、のびた size で なく 決めた TITLE_H と くらべる）
		var inner := Rect2(Vector2.ZERO, b.size).grow(-TILE_BORDER)
		if t.get_combined_minimum_size().y > TITLE_H + 0.5 or t.position.y + TITLE_H > inner.end.y + 0.5:
			return "タイル %s の だいめいが タイルの 下に はみ出す（%.0f px。%.0f まで）" % [b.name, t.get_combined_minimum_size().y, TITLE_H]
		var pic := pictures[k]
		if pic.position.y + pic.size.y > t.position.y + 0.5 or pic.position.x < 0.0 or pic.position.x + pic.size.x > b.size.x:
			return "タイル %s の 絵が だいめいか タイルの ふちに かかる" % b.name
		# 描いた 絵（挿絵は 比の まま 描く 四角）は ふちの 内がわから 上・よこに PIC_AIR いじょう はなれる
		var dr := picture_drawn(pic)
		if dr.position.y - inner.position.y < PIC_AIR - 0.5 or dr.position.x - inner.position.x < PIC_AIR - 0.5 or inner.end.x - dr.end.x < PIC_AIR - 0.5:
			return "タイル %s の 絵が ふちに ちかい（絵 %s・ふちの 内がわ %s）" % [b.name, dr, inner]
	if not tiles.is_empty() and absf((top - ROW_Y) - (ROW_BOTTOM - bottom)) > 2.0:
		return "タイルの 列が 見出しと 下の だんの まんなかに ない"
	return ""


## タイルの 絵が 描く 四角（タイルの 中の 座標）。挿絵（TextureRect・比の まま まん中）は 描く ところ、3D の 絵は 箱
static func picture_drawn(pic: Control) -> Rect2:
	var tr := pic as TextureRect
	if tr == null or tr.texture == null:
		return Rect2(pic.position, pic.size)
	var ts := Vector2(tr.texture.get_width(), tr.texture.get_height())
	var k := minf(pic.size.x / ts.x, pic.size.y / ts.y)
	var d := ts * k
	return Rect2(pic.position + (pic.size - d) * 0.5, d)


func fits() -> bool:
	return overflow() == ""


## 行が かたまりの さかいで はじまり、さかいで おわって いるか
static func _on_border(title: String, line: String) -> bool:
	var segs := segments(title)
	for a in segs.size():
		var joined := ""
		for b in range(a, segs.size()):
			joined += segs[b]
			if _trim(joined) == line:
				return true
	return false
