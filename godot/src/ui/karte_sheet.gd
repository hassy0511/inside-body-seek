## カルテの 紙：「なにが おきていた？／どうして？／これからは？」＋ げんいんの タイプ（不調の パターン）。
## カルテ画面の 段 1 と、ずかんの ポップアップ（card.gd）が 同じ ものを 使う（見た目と はみ出しの 検査を 1 か所に）。
## 「げんいんの タイプ」は シリーズで 学ぶ こと（EpisodeDB.PATTERNS）：同じ タイプの 話を 子どもが つなげて 読める。
## 挿絵 cards/card_<ep>_karte.png が あれば 3 つの 段の 左に 出す（無ければ 文が 幅 いっぱい）。
## 3 つの 段の 見出しの 左に しるしの 絵（karte_icon_what／why／next。W4-01 順 3）。
## いちばん 下に「とおった みち」（入口から とおった 場所の 順。やじるしは 形）と「げんいんの タイプ」。

const T := preload("res://src/ui/ui_theme.gd")

const HEADS := ["なにが おきていた？", "どうして？", "これからは？"]
const KEYS := ["what", "why", "next"]
const COLORS := [Color(0.9, 0.35, 0.5), Color(0.3, 0.5, 0.75), Color(0.25, 0.6, 0.45)]
const WIDTH := 848.0         # 紙の 幅（パネル 940 − ふち）
const MAX_HEIGHT := 405.0    # これより 高いと 入らない（カルテ画面の 段 1 は 417、ずかんの ポップアップは 427 まで 入る）
const PIC_SIZE := Vector2(176, 220)   # 挿絵の わく。広く すると 文の 幅が へって 行が ふえる
const STAMP := Color(0.85, 0.42, 0.25)
const ROUTE_INK := Color(0.55, 0.42, 0.1)
const RouteLine := preload("res://src/ui/route_line.gd")
## 3 つの 段の 見出しの しるし（karte_icon_*.png。96 px の 絵）の 1 辺と、字との 間
const HEAD_ICON := 28.0
const HEAD_ICON_GAP := 6
## げんいんの タイプ（PATTERNS）の 行の 見出し。子どもの ことばで（「げんいんの タイプ」は おとなの ことば）。
## タイプの 札と ひとことは「おぼえて おく こと」として 読める
const PATTERN_HEAD := "おぼえて おこう"


## reserve_pic は テスト用：挿絵が 無くても 挿絵の 列を 空けて 作る（絵が 届いた ときの 高さを 先に 調べる）
static func build(ep: Dictionary, reserve_pic := false) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.custom_minimum_size.x = WIDTH
	vb.add_theme_constant_override("separation", 8)
	var k: Dictionary = ep["karte"]
	var pic: Control = T.art_rect("cards/card_%s_karte" % ep["id"], PIC_SIZE)
	if pic == null and reserve_pic:
		pic = Control.new()
		pic.custom_minimum_size = PIC_SIZE
	var text_w := WIDTH - 18.0
	var sections := VBoxContainer.new()
	sections.add_theme_constant_override("separation", 8)
	if pic != null:
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 16)
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(pic)
		top.add_child(sections)
		vb.add_child(top)
		text_w -= PIC_SIZE.x + 16.0
	else:
		vb.add_child(sections)
	for i in 3:
		# 段：左に 色の おび、右に 見出しと 本文
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var bar := Panel.new()
		bar.custom_minimum_size = Vector2(6, 0)
		bar.add_theme_stylebox_override("panel", T.rounded(COLORS[i], 3, 0))
		row.add_child(bar)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		# 見出し：字の 左に 小さい しるし（karte_icon_what／why／next：虫めがね・くも・ふたば。見出しと 同じ 色）。
		# しるしは 見出しの 行より 低い（28 < 字の 行 約 29）ので 紙の 高さは 変わらない。絵が 無ければ 字だけ
		var head := T.label(HEADS[i], 20, COLORS[i])
		var icon := T.icon_rect("karte_icon_%s" % KEYS[i], Vector2(HEAD_ICON, HEAD_ICON))
		if icon != null:
			icon.name = "HeadIcon"
			icon.set_meta("key", KEYS[i])
			icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var hrow := HBoxContainer.new()
			hrow.add_theme_constant_override("separation", HEAD_ICON_GAP)
			hrow.add_child(icon)
			hrow.add_child(head)
			col.add_child(hrow)
		else:
			col.add_child(head)
		var body := T.body(k[KEYS[i]], 22)
		body.custom_minimum_size.x = text_w
		col.add_child(body)
		row.add_child(col)
		sections.add_child(row)
	# とおった みち（1 行）と げんいんの タイプ は 間を つめて ならべる（紙の 高さを ふやさない）
	var foot := VBoxContainer.new()
	foot.add_theme_constant_override("separation", 2)
	vb.add_child(foot)
	var rrow := HBoxContainer.new()
	rrow.name = "Route"
	rrow.add_theme_constant_override("separation", 12)
	rrow.add_child(T.label("とおった みち", 18, ROUTE_INK))
	rrow.add_child(RouteLine.inline(EpisodeDB.stops(ep), 18, T.INK, ep["id"]))
	foot.add_child(rrow)
	# げんいんの タイプ：はんこの ような ふだ ＋ ひとこと を 1 行ずつ
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 12)
	var head := T.label(PATTERN_HEAD, 20, STAMP)
	head.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	prow.add_child(head)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	var stamps: Array = []   # [はんこの 絵, その 行の ひとことの ラベル]
	for p in EpisodeDB.patterns(ep):
		var info: Dictionary = EpisodeDB.PATTERNS[p]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var chip := PanelContainer.new()
		var sb := T.rounded(Color(1.0, 0.96, 0.92), 10, 3, STAMP)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		chip.add_theme_stylebox_override("panel", T.slice("chip_9", sb))   # 高さ 約 28（絵の 最小 24）
		chip.add_child(T.label(info["name"], 20, STAMP))
		line.add_child(chip)
		var ml := T.label(EpisodeDB.pattern_msg(ep, p), 20, Color(0.45, 0.4, 0.42))   # 話ごとに かえられる（karte.pattern_msg）
		ml.add_theme_font_override("font", Game.font_regular)
		line.add_child(ml)
		list.add_child(line)
		_add_stamp(stamps, ml, p)
	prow.add_child(list)
	foot.add_child(prow)
	if not stamps.is_empty():
		var place := func(): _place_stamps(vb, stamps)
		for c in [vb, foot, prow, list] + list.get_children():
			(c as Container).sort_children.connect(place)
	return vb


## げんいんの タイプの はんこの 絵（stamp_pattern_a〜_f。タイプの キーの 小文字）の 1 辺と、ひとことの 字との 間
const STAMP_ART := 36.0
const STAMP_GAP := 10.0


## はんこを その タイプの 行の ひとことの すぐ 右に、行の 高さの まん中で 押す。行の ラベルの 子で、行の 高さ・位置は
## 変えない（紙の 高さも そのまま。カルテ 2 の 紙は あと 約 7 px しか ない。行の 間 32 に 36 の はんこ）。
## 絵が 無ければ 何も しない
static func _add_stamp(stamps: Array, ml: Label, key: String) -> void:
	var st := T.icon_rect("stamp_pattern_%s" % key.to_lower(), Vector2(STAMP_ART, STAMP_ART))
	if st == null:
		return
	st.name = "StampArt"
	st.stretch_mode = TextureRect.STRETCH_SCALE
	st.set_meta("pattern", key)
	ml.add_child(st)
	stamps.append([st, ml])


## はんこの 位置：どの はんこも 同じ 列（いちばん 長い ひとことの 右 STAMP_GAP）に、その 行の 高さの まん中で 押す
## （タイプの 札と 同じく 左を そろえる）。行の 間 32 に 36 の はんこだが、絵の 円は 32 px なので 上下の はんこは ふれない。
## 列が 紙の 右はしを こえる ときは 紙の 中に とどめる（字に かかる：smoke.gd の _check_ui_art が どの 話でも おしえる。
## 見出しを「おぼえて おこう」に みじかく してから D・F の 既定の ひとことも 入る。長い pattern_msg は 入らない ことが ある。記録 12 章）
static func _place_stamps(vb: Control, stamps: Array) -> void:
	var col_x := -INF
	var offs: Array = []
	for e in stamps:
		var st: TextureRect = e[0]
		var ml: Label = e[1]
		var off := Vector2.ZERO
		if is_instance_valid(st):
			var n: Node = ml
			while n != vb and n is Control:
				off += (n as Control).position
				n = n.get_parent()
			col_x = maxf(col_x, off.x + ml.size.x + STAMP_GAP)
		offs.append(off)
	col_x = minf(col_x, vb.size.x - STAMP_ART)
	for i in stamps.size():
		var st: TextureRect = stamps[i][0]
		var ml: Label = stamps[i][1]
		if is_instance_valid(st):
			st.position = Vector2(col_x - offs[i].x, (ml.size.y - STAMP_ART) * 0.5)
