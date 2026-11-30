extends "res://src/ui/flow_screen.gd"
## みつけた ものしりカード：場面を クリアした あと、その 場面で はじめて みつけた カードが あれば 出る（Game の "cards" フェーズ）。
## カードは 小さい タイル（絵と だいめい）で ならべる。主ボタン「つぎへ ▶」に フォーカスが あり、読まずに 進んで よい。
## タイルを えらぶと その カードを 大きく 開き（card.gd）、とじると この 画面の 同じ タイルに もどる。
## 読まなかった カードも ずかんに 入って いる（まだ 開いて いない しるし つき）。
## とおりみちの 場面では 出さない。みつけた カードが 無ければ 出さない。時間で 勝手に 進まない

signal finished

const CardPopup := preload("res://src/ui/card.gd")
const TILE := Vector2(184, 262)
const TILE_SHORT := 212.0     # どの だいめいも 1 行の ときの タイルの 高さ（2〜3 行の だいめいが 1 つでも あれば TILE.y）
const PIC := Vector2(132, 132)
const TITLE_SIZE := 22       # だいめいの 字（ことばの とちゅうで 折れない ように、入らなければ TITLE_MIN まで 小さく する）
const TITLE_MIN := 18
const TITLE_LINES := 3
const GAP := 12.0
const MAX_TILES := 6          # 1 列に ならぶ 数。これより 多い ときは 2 列（ROW2_*）
const MAX_ALL := 8            # 2 列で ならぶ 数（どの 場面でも これより 多くは みつからない。テストが 見る。しょくどうは 8 まい）
const ROW2_PIC := Vector2(84, 84)   # 2 列の ときの 絵（タイルを ひくく する）
const ROW2_GAP := 10.0
const ROW_Y := 168.0          # ピコの ふきだしの 下の はし（56 ＋ 高さ）が ROW_Y − 8 まで。タイルの 列は この 下と 主ボタンの 上の あいだの まんなか
const BUTTON_Y := 548.0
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


func setup(sid: String, found: Array) -> void:
	stage_id = sid
	keys = found.duplicate()


func _ready() -> void:
	var box := make_stage(Color(1.0, 0.97, 0.9))
	add_heading("みつけた ものしりカード")
	# ピコの ひとこと（読むのは じぶんで えらぶ）
	_bubble = PanelContainer.new()
	_bubble.add_theme_stylebox_override("panel", T.rounded(Color.WHITE, 26, 4, EpisodeDB.PICO["color"]))
	_bubble.position = Vector2(190, 56)
	_bubble.size = Vector2(800, 0)
	box.add_child(_bubble)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 14)
	_bubble.add_child(bh)
	var pico := T.portrait("pico", "happy", Vector2(70, 70), EpisodeDB.PICO["color"])
	pico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(pico)
	var say := T.body(SAY_TEXT, 28)
	say.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	say.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(say)
	# タイルの ならび（よこは まんなかに よせる。たては ふきだしと 主ボタンの あいだの まんなか）。
	# だいめいが みんな 1 行なら タイルを ひくく する（2 行の だいめいが ある 場所は わざと 折って いるので ひくく しない）
	var n := keys.size()
	# 7 まい いじょうは 2 列（上の 列に 半分 より 1 まい 多く）。タイルの 幅は 同じ（だいめいの 折りかたを かえない）
	rows = 2 if n > MAX_TILES else 1
	var cols := int(ceil(float(n) / float(rows)))
	var pic_size := ROW2_PIC if rows == 2 else PIC
	var tile := Vector2(TILE.x, TILE.y)
	var one_line := true
	for key in keys:
		var t0 := String(StageDB.card(stage_id, key).get("title", ""))
		if title_lines(t0, title_size(t0)).size() > 1:
			one_line = false
	if one_line:
		tile.y = TILE_SHORT
	if rows == 2:
		# 上と 下に 8 px ずつ あけて まんなかに（主ボタンの 上 8 px は あける）
		tile.y = floorf((BUTTON_Y - ROW_Y - 16.0 - ROW2_GAP) * 0.5)
	var block_h := tile.y * rows + ROW2_GAP * (rows - 1)
	row_y = ROW_Y + floorf((BUTTON_Y - ROW_Y - block_h) * 0.5)
	for i in n:
		var key: String = keys[i]
		var card := StageDB.card(stage_id, key)
		var b := Button.new()
		b.name = "Tile_%s" % key
		var r := i / cols
		var c := i % cols
		var in_row := mini(cols, n - r * cols)
		var x0 := (1180.0 - (in_row * TILE.x + maxf(in_row - 1, 0) * GAP)) * 0.5
		b.position = Vector2(x0 + c * (tile.x + GAP), row_y + r * (tile.y + ROW2_GAP))
		b.size = tile
		b.custom_minimum_size = tile
		_style_tile(b, false)
		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.position = Vector2(10, 8 if rows == 2 else 10)
		vb.size = Vector2(tile.x - 20, tile.y - (16 if rows == 2 else 20))
		vb.add_theme_constant_override("separation", 2 if rows == 2 else 6)
		b.add_child(vb)
		var pic := CardPopup.picture(key, stage_id, pic_size, false)   # タイルは 止まった 絵（ななめ前）
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vb.add_child(pic)
		var tt := String(card.get("title", ""))
		var title := T.label(laid_out(tt), title_size(tt), T.INK)
		title.autowrap_mode = TextServer.AUTOWRAP_OFF   # 行は laid_out() が 決める（ブラウザ版の 折りかえしは WJ を 守らない ことが ある）
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.custom_minimum_size = Vector2(TILE.x - 20, 0)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(title)
		_titles.append(title)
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
		if cur != "" and _width(_trim(trial), size) > TILE.x - 20.0:
			out.append(_trim(cur))
			cur = seg
		else:
			cur = trial
	if _trim(cur) != "":
		out.append(_trim(cur))
	return out


static func _width(text: String, size: int) -> float:
	return Game.font_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## だいめいの 字の 大きさ：どの かたまりも 1 行に 入る 大きさ（TITLE_SIZE から TITLE_MIN まで）
static func title_size(title: String) -> int:
	var parts := segments(title)
	var size := TITLE_SIZE
	while size > TITLE_MIN:
		var ok := true
		for p in parts:
			if Game.font_bold.get_string_size(_trim(p), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > TILE.x - 20.0:
				ok = false
		if ok:
			break
		size -= 1
	return size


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
			if _width(_trim(p), title_size(tt)) > TILE.x - 20.0:
				return "タイル %s の だいめいが ことばの とちゅうで 折れる（%s）" % [keys[i], p]
		# 行は じぶんで 決めた もの だけ（ラベルの 折りかえしに まかせない）：どの 行も 幅に 入り、ことばの さかいで 切れて いる
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			return "タイル %s の だいめいを ラベルが 折りかえす（ブラウザ版では ことばの とちゅうで 折れる）" % keys[i]
		var lines := String(l.text).split("\n")
		if "".join(lines).replace(" ", "").replace("　", "") != tt.replace(" ", "").replace("　", ""):
			return "タイル %s の だいめいの 行 %s が だいめいと ちがう" % [keys[i], lines]
		for ln in lines:
			if _width(ln, title_size(tt)) > TILE.x - 20.0:
				return "タイル %s の だいめいの 行「%s」が タイルに 入らない" % [keys[i], ln]
			if not _on_border(tt, ln):
				return "タイル %s の だいめいの 行「%s」が ことばの とちゅうで 切れて いる" % [keys[i], ln]
			if ln != lines[0] and _lone_particle(ln, 0):
				return "タイル %s の だいめいの 行「%s」が じょしで はじまる" % [keys[i], ln]
	if _bubble.get_combined_minimum_size().y > ROW_Y - 56.0 - 8.0:
		return "ふきだしが 高い"
	var top := INF
	var bottom := -INF
	for b in tiles:
		if b.position.y < ROW_Y or b.position.y + b.size.y > BUTTON_Y - 8.0:
			return "タイル %s が ふきだしと 主ボタンの あいだに 入らない（y %.0f〜%.0f）" % [b.name, b.position.y, b.position.y + b.size.y]
		top = minf(top, b.position.y)
		bottom = maxf(bottom, b.position.y + b.size.y)
		# だいめいが タイルの 中に 入る（2 列の ひくい タイル）
		for t in _titles:
			if t.get_parent().get_parent() == b and t.get_combined_minimum_size().y + t.get_parent().position.y + t.position.y > b.size.y + 0.5:
				return "タイル %s の だいめいが タイルの 下に はみ出す" % b.name
	if not tiles.is_empty() and absf((top - ROW_Y) - (BUTTON_Y - bottom)) > 2.0:
		return "タイルの 列が ふきだしと 主ボタンの まんなかに ない"
	return ""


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
