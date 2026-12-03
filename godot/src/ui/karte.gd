extends "res://src/ui/flow_screen.gd"
## カルテの 画面：かいけつ → カルテの 紙 → クイズ → ほし。段ごとに 中身を 作りなおし、主ボタンへ フォーカスを 入れる。
## からだから 出る ところ（出口の ひとこと）は、この 前の たびの 画面（journey.gd）で 見せる。
## setup() の opts：
##   "guess_hit"  さいしょの よそうが あたり だった（かいけつの 段に ひとこと 出す）
##   "review"     クリアずみの カルテの 読みかえし（紙から 始まり、「つぎの カルテへ」は 出さない。「もどる」で カルテえらびへ）
## クリアの 記録は Game が する（この 画面に 入った とき）。クイズの 結果は answered で Game に わたす。
## ほしは 回を またいで たまる：ここでは SaveData.star_flags() を 読んで 出すだけ。

signal answered(correct: bool)
signal finished(go_next: bool)

const Sheet := preload("res://src/ui/karte_sheet.gd")
const PANEL_SIZE := Vector2(940, 640)
const MARKS := ["Ａ", "Ｂ", "Ｃ"]
const GREY := Color(0.47, 0.42, 0.45)   # まだの ほしの 行。「ばめん 2 が まだ」を 読める こさに
const GREEN := Color(0.3, 0.62, 0.42)
const PICO_BLUE := Color(0.3, 0.5, 0.75)

var ep: Dictionary
var opts: Dictionary = {}
var step := 0                # 0 かいけつ ／ 1 カルテの 紙 ／ 2 クイズ ／ 3 ほし ／ 4 ぜんぶ かいけつ（いまの さいごの カルテの あと）
var panel: PanelContainer
var quiz_buttons: Array[Button] = []   # クイズの えらび（出した 順。テストが 見る）
var quiz_answer := -1                  # quiz_buttons の 中の 正解の 番号
var back_btn: Button = null            # 読みかえしの「もどる」（ふつうの カルテ画面には 無い）
var _vb: VBoxContainer
var _correct := false


func setup(e: Dictionary, o := {}) -> void:
	ep = e
	opts = o


func _ready() -> void:
	var box := make_stage(Color(1.0, 0.92, 0.8), PANEL_SIZE)
	panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", T.slice("card_9", T.rounded(T.CREAM, 30, 6, T.YELLOW)))
	box.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(margin)
	_vb = VBoxContainer.new()
	_vb.add_theme_constant_override("separation", 8)
	margin.add_child(_vb)
	step = 1 if opts.get("review", false) else 0   # 読みかえしは 紙から
	# 読みかえしは カルテえらびから 来るので、いつでも もどれる（まちがえて 押した 子が クイズを やらされない）。
	# ふつうの カルテ画面には「もどる」が 無い（もどる 先が 無い。クリアは もう 記録して ある）
	if opts.get("review", false):
		back_btn = add_back_button(func(): finished.emit(false))
		back_btn.position = Vector2(12, 16)                 # 紙（左の ふちは x＝170）に かからない 所
		back_btn.custom_minimum_size = Vector2(140, 60)
	_show()


## 中身が パネルに 入って いるか（たても よこも。よこに はみ出すと 紙が ひろがって まん中から ずれる）、
## 「もどる」が 紙に かかって いないか（テストが 段ごとに 見る）
func fits() -> bool:
	if back_btn != null and back_btn.get_global_rect().grow(4.0).intersects(panel.get_global_rect()):
		return false
	var need := panel.get_combined_minimum_size()
	return need.y <= PANEL_SIZE.y and need.x <= PANEL_SIZE.x


func _show() -> void:
	for c in _vb.get_children():
		_vb.remove_child(c)
		c.queue_free()
	match step:
		0: _show_solved()
		1: _show_sheet()
		2: _show_quiz()
		3: _show_stars()
		4: _show_all_done()


func _go(next_step: int) -> void:
	step = next_step
	_show()


func _title() -> String:
	return "カルテ %d　%s" % [ep["no"], ep["title"]]


func _spacer() -> void:
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vb.add_child(sp)


## 人の 顔 ＋ 名前 ＋ ふきだし の 1 行（かいけつの 段）
func _speech(who_id: String, mood: String, face: float, text: String, font_size: int) -> void:
	var who: Dictionary = EpisodeDB.speaker(who_id)
	var col: Color = who["color"]
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	var f := T.portrait(who_id, mood, Vector2(face, face), col)
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(f)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	vb.add_child(T.label(who["name"], 20, col.darkened(0.45)))
	var bubble := PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", T.rounded(Color.WHITE, 22, 4, col))
	bubble.add_child(T.body(text, font_size))
	vb.add_child(bubble)
	hb.add_child(vb)
	_vb.add_child(hb)


## 押しすぎ よけ つきの ボタン
func _button(text: String, font_size: int, cb: Callable) -> Button:
	var b := T.button(text, font_size)
	b.custom_minimum_size = Vector2(0, 76)
	b.pressed.connect(func():
		if not locked():
			Sfx.play("click")
			cb.call())
	return b


## 段の 主ボタン（右下。黄色）。ここへ フォーカスを 入れる
func _main_button(text: String, cb: Callable, parent: Control = null) -> void:
	var b := _button(text, 30, cb)
	b.custom_minimum_size = Vector2(340, 76)
	T.colored_button(b, T.YELLOW, T.YELLOW_DARK)
	if parent == null:
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		_vb.add_child(b)
	else:
		parent.add_child(b)
	set_focus(b)
	lock()


# ---------------------------------------------------------------- 段 0：かいけつ
## 左に げんきに なった 患者の 全身（大きく。絵の 見える ところだけを 切りだす：T.trim_to_ink。前は 1200×1800 の 絵を
## 290×435 の 箱に 入れて、見える 人は 330 px だった）。右の 列：リボンの 見出し・だいめい・患者の 名前と おれいの
## ふきだし（顔の よこ）・よそうの ひとこと。下の だんに 子どもが あいてに した もの（げんいんの ものしりカードの 挿絵と
## カードの だいめい。挿絵が ある ときだけ：culprit_pic）と 主ボタン（右下。前と 同じ 場所）。
## 新しい 文や「なおった」などの しるしは 出さない（は（歯）を なおすのは はいしゃさん。話の 中で 言った こと だけ）
const SOLVED_BODY := Vector2(250, 465)   # 絵が 無い ときの コードの 人の 箱（テストの 450 px いじょう。はば 256 より 広いと 右の 列が おされて パネルが 940 を こえ、主ボタンが うごく。前の 290×435 でも こえて いた）
const SOLVED_BODY_H := 540.0             # 全身の 絵の 見える 人の 高さ
const CULPRIT_PIC := Vector2(176, 128)
const CULPRIT_HALO := Color(1.0, 0.88, 0.72)   # げんいんの 絵の うしろの まるい ひかり（わくの ない かざり）
const RIBBON_SIZE := Vector2(400, 80)
const RIBBON_INK := Color("8C5A1F")   # リボンの 上の 字（card.gd と 同じ。ピンクは リボンの 黄色の 上で うすい）
var solved_body: Control = null       # テストが 見る
var solved_culprit: Control = null    # げんいんの 絵の ふだ（無ければ null。テストが 見る）


## げんいんの ものしりカード（"<場所 id>_<キー>"。無ければ ""）：さいごの 場面の あとの はなしで さいしょに 絵を 出す ページの "pic"
## （げんいんを 言う ページ。1 話 むしばきん・2 話 ピロリきん・3 話 あくだまきん）。挿絵が 無い カードは ""
static func culprit_pic(e: Dictionary) -> String:
	var scenes: Array = e.get("scenes", [])
	if scenes.is_empty():
		return ""
	var a: Dictionary = scenes[scenes.size() - 1].get("after", {})
	for key in ["lines", "lines_hit"]:
		for l in a.get(key, []):
			var pic := String((l as Dictionary).get("pic", ""))
			if pic != "" and T.art("cards/card_" + pic) != null:
				return pic
	return ""


func _show_solved() -> void:
	Sfx.play("jingle_karte")   # カルテ かんせいの 短い 曲（音楽の 上に）
	var k: Dictionary = ep["karte"]
	var who: Dictionary = EpisodeDB.speaker(ep["patient"])
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 28)
	_vb.add_child(row)
	var body := T.portrait(ep["patient"], "happy", SOLVED_BODY, who["color"], true)
	body.name = "SolvedBody"
	if body is TextureRect:
		var aspect := T.trim_to_ink(body as TextureRect)
		body.custom_minimum_size = Vector2(roundf(SOLVED_BODY_H * aspect), SOLVED_BODY_H)
		body.size = body.custom_minimum_size
	body.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(body)
	solved_body = body
	_pop(body, 0.1)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	row.add_child(col)
	var head := T.label("かいけつ！", 48, Color(0.9, 0.35, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	head.name = "SolvedHead"
	head.custom_minimum_size = Vector2(0, RIBBON_SIZE.y)
	head.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	col.add_child(head)
	_add_ribbon(head)
	col.add_child(T.label(_title(), 26, T.INK, HORIZONTAL_ALIGNMENT_CENTER))
	if k.has("thanks"):
		# 名前と ふきだしは 見出しの すぐ 下（患者の 顔の よこ。前は 見出しの 下に 100 px の あき）
		col.add_child(T.label(who["name"], 20, (who["color"] as Color).darkened(0.45)))
		var bubble := PanelContainer.new()
		bubble.name = "SolvedBubble"
		bubble.add_theme_stylebox_override("panel", T.slice("bubble_talk_%s_9" % ep["patient"], T.rounded(Color.WHITE, 22, 4, who["color"])))
		bubble.add_child(T.body(k["thanks"], 30))
		col.add_child(bubble)
	if opts.get("guess_hit", false):
		var hit := T.body("★ きみの さいしょの よそう、あたっていたね！", 24, Color(0.75, 0.5, 0.1), false)
		hit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(hit)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sp)
	# 下の だん：げんいんの 絵（ひだり）と 主ボタン（みぎ下。前と 同じ 場所）
	var bottom := HBoxContainer.new()
	bottom.name = "SolvedBottom"
	bottom.add_theme_constant_override("separation", 16)
	col.add_child(bottom)
	solved_culprit = _culprit_card()
	if solved_culprit != null:
		bottom.add_child(solved_culprit)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(fill)
	_main_button("カルテを かく ▶", func(): _go(1), bottom)
	var btn := bottom.get_child(bottom.get_child_count() - 1) as Control
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END   # 主ボタンは 右の 列の 右下
	btn.size_flags_vertical = Control.SIZE_SHRINK_END


## げんいんの 絵の ふだ：ものしりカードの 挿絵（見える ところだけ。比の まま）と カードの だいめい。挿絵が 無ければ null
func _culprit_card() -> Control:
	var pic_name := culprit_pic(ep)
	if pic_name == "":
		return null
	var at := pic_name.find("_")
	var sid := pic_name.substr(0, at)
	var key := pic_name.substr(at + 1)
	var tr := T.art_rect("cards/card_" + pic_name, CULPRIT_PIC)
	if tr == null:
		return null
	T.trim_to_ink(tr)
	tr.name = "CulpritPicture"
	var p := PanelContainer.new()
	p.name = "SolvedCulprit"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# わくの ある ふだに しない：ものしりカードの タイル（押せる）と 同じ 見た目だと、押しても 何も おきない ものを 押させる。
	# わくなしで、絵の うしろに うすい まるい ひかり（かざり）。箱の 大きさは わくの あった ときと 同じ（余白は そのまま）
	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	var halo := Control.new()
	halo.name = "CulpritHalo"
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halo.show_behind_parent = true
	halo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	halo.draw.connect(func():
		var c := halo.size * 0.5
		var r := minf(halo.size.x, halo.size.y) * 0.5 + 6.0
		halo.draw_circle(c, r, CULPRIT_HALO)
		halo.draw_circle(c, r * 0.8, CULPRIT_HALO.lightened(0.35)))
	tr.add_child(halo)
	p.size_flags_vertical = Control.SIZE_SHRINK_END
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(vb)
	vb.add_child(tr)
	var title := String(StageDB.card(sid, key).get("title", ""))
	var tl := T.label(title, 22, T.INK, HORIZONTAL_ALIGNMENT_CENTER)
	tl.name = "CulpritTitle"
	vb.add_child(tl)
	return p


## 見出しの うしろの リボンの 絵（ribbon_card。字の 子で、字の 箱は 変えない）。絵が 無ければ 何も しない（前の ピンクの 字）
func _add_ribbon(head: Label) -> void:
	var rib := T.icon_rect("ribbon_card", RIBBON_SIZE)
	if rib == null:
		return
	rib.name = "RibbonArt"
	rib.stretch_mode = TextureRect.STRETCH_SCALE
	rib.show_behind_parent = true
	rib.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	rib.offset_left = -RIBBON_SIZE.x * 0.5
	rib.offset_right = RIBBON_SIZE.x * 0.5
	rib.offset_top = -RIBBON_SIZE.y * 0.5
	rib.offset_bottom = RIBBON_SIZE.y * 0.5
	head.add_child(rib)
	head.add_theme_color_override("font_color", RIBBON_INK)


## ぽよんと 出る（遅れ delay 秒）
func _pop(c: Control, delay: float) -> void:
	c.pivot_offset = c.custom_minimum_size * 0.5
	c.scale = Vector2(0.85, 0.85)
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- 段 1：カルテの 紙
func _show_sheet() -> void:
	SaveData.mark_card(ep["id"], "karte")   # ずかんで 読みかえせる ように なる
	# 紙の あたま：だいめい ＋ 患者の 名前と 顔
	var who: Dictionary = EpisodeDB.speaker(ep["patient"])
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	var title := T.label(_title(), 28)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(T.label(who["name"], 20, (who["color"] as Color).darkened(0.45)))
	top.add_child(T.portrait(ep["patient"], "happy", Vector2(52, 52), who["color"]))
	# カルテの 紙（karte_paper_9 が あれば）：あたま・線・中身を かこむ。紙は 中身の 外へ はみ出して 描く
	# （expand margin。中身の 位置と 大きさは 紙が 無い ときと 同じ）
	var paper := PanelContainer.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_theme_stylebox_override("panel", _paper_style())
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)   # _vb と 同じ
	paper.add_child(pv)
	_vb.add_child(paper)
	pv.add_child(top)
	var rule := ColorRect.new()
	# 紙の 絵が あれば 線は 紙の ふちと 同じ 金色（カードの わく・紙の ふち・線で 3 つの 金に しない）
	rule.color = PAPER_GOLD if T.is_slice(paper.get_theme_stylebox("panel")) else T.YELLOW
	rule.custom_minimum_size = Vector2(0, 3)
	pv.add_child(rule)
	pv.add_child(Sheet.build(ep))
	_add_clip(paper, title)
	_spacer()
	_main_button("クイズに ちょうせん！", func(): _go(2))


## カルテの 紙の クリップの 絵（karte_clip。320×120 を 3 分の 1）。紙の 上の まん中に、金具の 下を 紙の 上の ふちより
## 少し 下に して 重ねる（紙を はさんで いる）。だいめいの 字には かからない（だいめいの 字は 紙の ふちから 約 18 px 下）。
## だいめいの ラベル（紙の 左上に いる。コンテナで ない）の 子に して、紙と 中身の 大きさ・位置は 変えない。絵が 無ければ 何も しない
const CLIP_SIZE := Vector2(107, 40)
const CLIP_TOP := -31.0   # だいめいの ラベルの 上から 絵の 上まで（金具の 下 ＝ 絵の y 30 が ラベルの 上 −1、紙の ふちより 5 px 下）
func _add_clip(paper: Control, title: Label) -> void:
	var clip := T.icon_rect("karte_clip", CLIP_SIZE)
	if clip == null:
		return
	clip.name = "ClipArt"
	clip.stretch_mode = TextureRect.STRETCH_SCALE
	title.add_child(clip)
	var place := func(): clip.position = Vector2(paper.size.x * 0.5 - title.position.x - CLIP_SIZE.x * 0.5, CLIP_TOP)
	paper.resized.connect(place)
	place.call()


## 紙の 箱：絵が 無ければ 何も 描かない。中身の 余白は 0、紙は 左右 14・上 6・下 14 外へ
## （あたまの 上は 顔の 絵に 余白が あるので 少なめ。下は さいごの 札から 紙の ふちまで 上と 同じくらい あける。
## いちばん 高い カルテ 2 でも 紙は 「クイズに ちょうせん！」の フォーカスの わくより 上で おわる）
static func _paper_style() -> StyleBox:
	var sb := T.slice("karte_paper_9", StyleBoxEmpty.new())
	if T.is_slice(sb):
		sb.expand_margin_left = 14
		sb.expand_margin_right = 14
		sb.expand_margin_top = 6
		sb.expand_margin_bottom = 14
	return sb


## 紙の 絵の ふちの 色（karte_paper_9 の #D9991A）
const PAPER_GOLD := Color("D9991A")


# ---------------------------------------------------------------- 段 2：クイズ
## えらびは よこに 3 まいの ふだ（よそうの 画面と 同じ ピンク・みどり・きいろ）。絵は 1 つの クイズで 3 まい そろう ときだけ：
## 発注した こたえの 絵（assets/ui/quiz/quiz_<話>_<えらびの 番号>.png）が 3 まい → 合う ものしりカードの 挿絵（QUIZ_CARDS）が 3 まい
## → 絵なし（左上の しるし Ａ／Ｂ／Ｃ と 大きめの 文）。1 まいだけ 絵が あると、絵を 見る 子が その こたえに ひっぱられる。
## 出てから QUIZ_LOCK 秒は 押しても 答えに ならない（ふだが 1 まいずつ ふわっと 出る あいだ。いつもの ▶ の 押しくせで 答えない）。
## フォーカスは はじめから Ａ（押せる ボタン）に ある。
const QUIZ_LOCK := 1.0
const QUIZ_TILE := Vector2(264, 360)
const QUIZ_PIC := Vector2(232, 190)
const QUIZ_TEXT := 26          # 絵の ある ふだの 文
const QUIZ_TEXT_ONLY := 32     # 絵の ない ふだの 文（台紙の ぶんの あきを 文に つかう）
const QUIZ_COLORS := [T.PINK, T.MINT, T.YELLOW]
## えらびの 文 → ものしりカードの 挿絵（cards/card_<場所>_<キー>）。合う 絵が ある ものだけ。文が 変わったら その クイズは 絵なしに なる
const QUIZ_CARDS := {
	"はブラシ": "cards/card_mouth_summary",
	"よく かんで ゆっくり たべる": "cards/card_stomach_summary",
	"かまずに のみこむ": "cards/card_esophagus_food",
	"ちがう ところの ことも ある": "cards/card_intestine_stage",
	"かならず い（胃）": "cards/card_stomach_stage",
	"かならず は（歯）": "cards/card_mouth_tooth",
}
var quiz_pics: Array[String] = []   # quiz_buttons ごとの 絵の 名前（"" は 絵なし。テストが 見る）


## えらび i（データの 番号）の 絵の 名前（無ければ ""）。3 まい そろう 組だけ 使う（quiz_pic_names）
static func quiz_pic_name(e: Dictionary, i: int) -> String:
	return quiz_pic_names(e)[i]


## クイズの 3 つの えらびの 絵（データの 番号の 順）。発注した 絵が 3 まい そろえば それ、
## でなければ ものしりカードの 挿絵が 3 まい そろえば それ（2 つの 画風を まぜない）、どちらも だめなら ぜんぶ ""
static func quiz_pic_names(e: Dictionary) -> Array[String]:
	var n: int = (e["quiz"]["choices"] as Array).size()
	var ordered: Array[String] = []
	var cards: Array[String] = []
	for i in n:
		var o := "quiz/quiz_%s_%d" % [e["id"], i]
		ordered.append(o if T.art(o) != null else "")
		var c: String = QUIZ_CARDS.get(String(e["quiz"]["choices"][i]), "")
		cards.append(c if c != "" and T.art(c) != null else "")
	if not ordered.has(""):
		return ordered
	if not cards.has(""):
		return cards
	var none: Array[String] = []
	none.resize(n)
	none.fill("")
	return none


func _show_quiz() -> void:
	var q: Dictionary = ep["quiz"]
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.add_child(T.portrait("pico", "normal", Vector2(90, 90), EpisodeDB.PICO["color"]))
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	tv.add_child(T.label("クイズ", 20, PICO_BLUE))
	tv.add_child(T.body(q["q"], 34, T.INK, false))
	top.add_child(tv)
	_vb.add_child(top)
	_spacer()
	var order := [0, 1, 2]
	order.shuffle()   # えらびは 出す たびに まぜる
	quiz_buttons.clear()
	quiz_pics.clear()
	var list := HBoxContainer.new()
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	list.add_theme_constant_override("separation", 20)
	_vb.add_child(list)
	var pics := quiz_pic_names(ep)
	for n in order.size():
		var i: int = order[n]
		var b := _quiz_tile(n, String(q["choices"][i]), pics[i])
		b.pressed.connect(func():
			if not locked():
				_answer(i == int(q["answer"])))
		list.add_child(b)
		quiz_buttons.append(b)
		if i == int(q["answer"]):
			quiz_answer = n
		# 1 まいずつ ふわっと 出る（押せない あいだ ＝ QUIZ_LOCK 秒の うちに 出おわる）
		b.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(0.1 + n * 0.25)
		tw.tween_property(b, "modulate:a", 1.0, 0.3)
	# よこ 1 列：ひだり・みぎで となり、うえ・したでは 動かない
	for n in quiz_buttons.size():
		var b := quiz_buttons[n]
		b.focus_neighbor_top = NodePath(".")
		b.focus_neighbor_bottom = NodePath(".")
		b.focus_neighbor_left = b.get_path_to(quiz_buttons[n - 1]) if n > 0 else NodePath(".")
		b.focus_neighbor_right = b.get_path_to(quiz_buttons[n + 1]) if n + 1 < quiz_buttons.size() else NodePath(".")
	_spacer()
	set_focus(quiz_buttons[0])
	lock(QUIZ_LOCK)


## クイズの ふだ 1 まい：絵が あれば 上に 白い 台紙と 絵、下に えらびの 文。絵が 無ければ 文だけを 大きめに まん中へ。
## どちらも 左上に しるしの まる（Ａ／Ｂ／Ｃ）
func _quiz_tile(n: int, text: String, pic: String) -> Button:
	var col: Color = QUIZ_COLORS[n % QUIZ_COLORS.size()]
	var b := Button.new()
	b.name = "QuizTile%d" % n
	b.custom_minimum_size = QUIZ_TILE
	T.colored_button(b, col, col.darkened(0.25))
	b.set_meta("choice", text)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 16
	vb.offset_right = -16
	vb.offset_top = 14
	vb.offset_bottom = -18
	vb.add_theme_constant_override("separation", 10)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(vb)
	var picture: TextureRect = null
	if pic != "":
		picture = T.art_rect(pic, QUIZ_PIC - Vector2(12, 12))
	if picture != null:
		# 絵の 台紙（白）
		var plate := PanelContainer.new()
		plate.name = "Plate"
		plate.custom_minimum_size = QUIZ_PIC
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var psb := T.rounded(Color(1, 1, 1, 0.92), 18, 0)
		psb.content_margin_left = 6
		psb.content_margin_right = 6
		psb.content_margin_top = 6
		psb.content_margin_bottom = 6
		plate.add_theme_stylebox_override("panel", psb)
		vb.add_child(plate)
		picture.name = "QuizPic"
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		plate.add_child(picture)
	quiz_pics.append(pic if picture != null else "")
	# しるしの まる（Ａ／Ｂ／Ｃ。ふだの 左上。絵の ときは 台紙の かどに かさなる）
	var badge := Control.new()
	badge.name = "QuizMark"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.position = Vector2(6, 4)
	badge.size = Vector2(48, 48)
	var mark: String = MARKS[n]
	badge.draw.connect(func():
		badge.draw_circle(Vector2(24, 24), 23.0, col.darkened(0.35))
		badge.draw_circle(Vector2(24, 24), 19.0, Color.WHITE)
		var f := Game.font_bold if Game.font_bold != null else badge.get_theme_default_font()
		var w := f.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		badge.draw_string(f, Vector2(24 - w * 0.5, 34), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, T.INK))
	b.add_child(badge)
	var t := T.body(text, QUIZ_TEXT if picture != null else QUIZ_TEXT_ONLY, T.INK, false)
	t.name = "QuizText"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t)
	return b


func _answer(correct: bool) -> void:
	_correct = correct
	Sfx.play("quiz_ok" if correct else "wrong")
	answered.emit(correct)   # Game が 記録する（1 回 とった ほしは 消えない）
	_go(3)


# ---------------------------------------------------------------- 段 3：ほし
## ほしの 段：見出し（上に おいわいの かざり result_banner）・はずれの ときの こたえ・ピコの わけ・
## まん中に カルテの 紙（ほし 3 つ ＋ ほしの わけの 表）・下に ボタン。ページの 右上の かどに はなまるの はんこ。
## ほしが いちばん 大きい もの。紙は 段の まん中を うめる（前は ほしが 小さく、下半分が あき、はなまるが 表の よこに ういて いた）
func _show_stars() -> void:
	var id: String = ep["id"]
	var flags := SaveData.star_flags(id)
	_banner_room()
	var head := T.label("せいかい！" if _correct else "おしい！", 44, Color(0.9, 0.35, 0.5) if _correct else Color(0.4, 0.5, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
	head.name = "StarsHead"
	_vb.add_child(head)
	_add_banner(head)
	# はずれの ときは 正しい えらびを 見せる（わけの 上。せいかいの ときは 出さない）
	if not _correct:
		var q: Dictionary = ep["quiz"]
		var ans := T.body("こたえ： %s" % q["choices"][int(q["answer"])], 30, GREEN, false)
		ans.name = "Answer"
		ans.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_vb.add_child(ans)
	# クイズの 答えの わけ（ピコの ひとこと）
	var ex := HBoxContainer.new()
	ex.add_theme_constant_override("separation", 14)
	var face := T.portrait("pico", "happy" if _correct else "normal", Vector2(76, 76), EpisodeDB.PICO["color"])
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ex.add_child(face)
	var bubble := PanelContainer.new()
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bubble.add_theme_stylebox_override("panel", T.rounded(Color.WHITE, 22, 4, EpisodeDB.PICO["color"]))
	bubble.add_child(T.body(ep["quiz"].get("explain", ""), 24))
	ex.add_child(bubble)
	_vb.add_child(ex)
	# カルテの 紙：ほし 3 つ ＋ ほしの わけ（横に ならべる）
	var sheet := PanelContainer.new()
	sheet.name = "StarsSheet"
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_theme_stylebox_override("panel", _stars_sheet_style())
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL   # 段の あきは ぜんぶ 紙に（下が がらんと しない）
	_vb.add_child(sheet)
	var mid := HBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", STARS_SEP)
	sheet.add_child(mid)
	var sv := VBoxContainer.new()
	sv.alignment = BoxContainer.ALIGNMENT_CENTER
	sv.add_theme_constant_override("separation", 2)
	var stars := T.stars(flags, STARS_R, STARS_GAP)
	stars.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sv.add_child(stars)
	sv.add_child(T.label("ほし %d こ！" % flags.count(true), 36, T.INK, HORIZONTAL_ALIGNMENT_CENTER))
	mid.add_child(sv)
	# まだの ほしは「どうすれば とれるか」を そえる（ハートは 場面ごと・回を またいで たまる）
	# ハートの ほしは とおりみちを 数えない。まだの 場面は 場所の 名前で 書く（場面の 番号は とおりみちが 入ると わかりにくい）
	var miss: Array[String] = []
	var sf := SaveData.scene_flags(id)
	var hs := SaveData.heart_scenes(id)
	for i in sf.size():
		if not sf[i]:
			miss.append(EpisodeDB.place_name(ep["scenes"][hs[i]]["place"]))
	var heart_todo := "（また こんど！）" if sf.size() <= 1 else ""
	var rows := VBoxContainer.new()
	rows.name = "StarRows"
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_theme_constant_override("separation", 6)
	rows.add_child(_star_row(flags[0], "カルテ かんせい！", ""))
	rows.add_child(_star_row(flags[1], "ハートを へらさずに", heart_todo))
	if not flags[1] and sf.size() > 1 and not miss.is_empty():
		var todo := T.label("　　まだ： %s" % "・".join(PackedStringArray(miss)), 20, GREY)
		todo.add_theme_font_override("font", Game.font_regular)
		rows.add_child(todo)
	rows.add_child(_star_row(flags[2], "クイズに せいかい", "（また こんど！）"))
	mid.add_child(rows)
	if flags[0]:
		_add_kansei(head)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	_vb.add_child(gap)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.add_theme_constant_override("separation", 20)
	_vb.add_child(hb)
	var review: bool = opts.get("review", false)
	var has_next: bool = EpisodeDB.next_id(id) != ""
	var to_select := func(): finished.emit(false)
	if not review and (has_next or EpisodeDB.SEASON_COMPLETE):
		hb.add_child(_button("カルテえらびへ", 26, to_select))
		_main_button("つぎの カルテへ ▶" if has_next else "エンディングへ ▶", func(): finished.emit(true), hb)
	elif all_done_next():
		_main_button("つぎへ ▶", func(): _go(4), hb)   # いまの カルテを ぜんぶ おえた：「ぜんぶ かいけつ」の 段へ
	else:
		_main_button("カルテえらびへ", to_select, hb)
	# ほしが ぽよんと 出る
	stars.pivot_offset = stars.custom_minimum_size * 0.5
	stars.scale = Vector2(0.6, 0.6)
	create_tween().tween_property(stars, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## ほしの 紙の 箱：カルテの 紙の 絵（karte_paper_9）。無ければ 白に 金の ふち。中身の 余白は どちらも 同じ（箱が 動かない）
static func _stars_sheet_style() -> StyleBox:
	var flat := T.rounded(Color.WHITE, 22, 3, PAPER_GOLD)
	flat.content_margin_left = SHEET_PAD.x
	flat.content_margin_right = SHEET_PAD.x
	flat.content_margin_top = SHEET_PAD.y
	flat.content_margin_bottom = SHEET_PAD.y
	return T.slice("karte_paper_9", flat)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if opts.get("review", false) and not locked():
			Sfx.play("back")
			finished.emit(false)
		get_viewport().set_input_as_handled()


## はなまるの はんこ（stamp_kansei）：カルテの ページの 右上の かどに、先生が プリントに 押す ように 少し かたむけて 押す
## （見出しの 行の 右はし。かざりの 右の ひらいた ところ）。ページの 中で、字・かざり・ボタンに かからない。
## 前は 表の 行の よこに ういて いた。見出しの 子で、見出しの 箱は 変えない。ぽんと 押す 動き。絵が 無ければ 何も しない
const KANSEI_SIZE := 100.0
const KANSEI_TILT := -12.0   # 度
const KANSEI_AT := Vector2(14, -34)   # 見出しの 右はしから 左へ・見出しの 上から（かざりの まん中の 高さ）
func _add_kansei(head: Label) -> void:
	var st := T.icon_rect("stamp_kansei", Vector2(KANSEI_SIZE, KANSEI_SIZE))
	if st == null:
		return
	st.name = "KanseiArt"
	st.stretch_mode = TextureRect.STRETCH_SCALE
	head.add_child(st)
	st.size = Vector2(KANSEI_SIZE, KANSEI_SIZE)
	st.pivot_offset = Vector2(KANSEI_SIZE, KANSEI_SIZE) * 0.5
	st.rotation_degrees = KANSEI_TILT
	var place := func(): st.position = Vector2(head.size.x - KANSEI_AT.x - KANSEI_SIZE, KANSEI_AT.y)
	head.resized.connect(place)
	place.call()
	st.scale = Vector2(1.4, 1.4)
	st.modulate.a = 0.0
	var tw2 := create_tween()
	tw2.tween_interval(0.35)
	tw2.tween_property(st, "modulate:a", 1.0, 0.08)
	tw2.parallel().tween_property(st, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## ほしの わけの 行（23 px：いちばん 長い 行「○ ハートを へらさずに（また こんど！）」が ほしの 紙に 入る 大きさ）
const ROW_FONT := 23
func _star_row(got: bool, text: String, todo: String) -> Label:
	return T.label(("● " + text) if got else ("○ " + text + todo), ROW_FONT, GREEN if got else GREY)


## ほしの 段の ほしの 半径（前は 38、その 次は 48。さいごの 画面を ごほうびらしく いちばん 大きく。
## 絵の 1 辺は 58 × T.STAR_ART ＝ 122 px で、ほしの 絵の ファイル（128 px）より 大きく しない）
const STARS_R := 58.0
const STARS_GAP := 8.0
const STARS_SEP := 20          # ほしと 表の あいだ
const SHEET_PAD := Vector2(16, 14)   # ほしの 紙の 中の 余白


# ---------------------------------------------------------------- おいわいの かざり（result_banner）
## ほしの 段と「ぜんぶ かいけつ」の 段の 見出しの 上（かいけつの 段には 出さない：リボンと 全身が ある）。
## 絵（1200×200）を 600×100 で、見出しの 1 行目の 字が 絵の まん中の すきとおった ところ（x 103〜500・y 34 から 下）に 入る
## 高さに 置く：見出しの ラベルの 上から BANNER_TOP。見出しの 子なので 箱は 動かない。絵が 無ければ 何も 出さない。
## 見出しの 上の あき（BANNER_ROOM）は 絵が あっても 無くても 同じ（絵の 有無で 箱が 動かない）
const BANNER_SIZE := Vector2(600, 100)
const BANNER_TOP := -40.0
const BANNER_ROOM := 26.0
func _banner_room() -> void:
	var sp := Control.new()
	sp.name = "BannerRoom"
	sp.custom_minimum_size = Vector2(0, BANNER_ROOM)
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vb.add_child(sp)


func _add_banner(head: Label) -> void:
	var b := T.icon_rect("result_banner", BANNER_SIZE)
	if b == null:
		return
	b.name = "BannerArt"
	b.stretch_mode = TextureRect.STRETCH_SCALE
	b.show_behind_parent = true
	head.add_child(b)
	var place := func(): b.position = Vector2((head.size.x - BANNER_SIZE.x) * 0.5, BANNER_TOP); b.size = BANNER_SIZE
	head.resized.connect(place)
	place.call()
	b.modulate.a = 0.0
	b.pivot_offset = BANNER_SIZE * 0.5
	b.scale = Vector2(0.9, 0.9)
	var tw := create_tween()
	tw.tween_property(b, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_property(b, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- 段 4：ぜんぶ かいけつ
## いま あそべる さいごの カルテ（つぎが 無く、10 話 そろって いない）を ふつうに おえた とき だけ（読みかえしでは 出ない）
func all_done_next() -> bool:
	return not opts.get("review", false) and EpisodeDB.next_id(ep["id"]) == "" and not EpisodeDB.SEASON_COMPLETE


## ピコの 全身 ＋ どの カルテも はなまるの 絵 ＋ ひとこと ＋ ぜんぶで あつめた ほし。ボタンは「カルテえらびへ」
## 行の はば（ピコ ＋ 3 まい ＋ あいだ）は 紙の 中に 入る こと（PANEL_SIZE.x。fits() が 見る）
const DONE_PICO := Vector2(180, 240)
const DONE_CARD := Vector2(160, 190)
const DONE_SEP := 12
func _show_all_done() -> void:
	Sfx.play("jingle_karte")
	# かざりは 大事な ことば「ぜんぶ かいけつ！」を かこむ。「いまの カルテは」は その 上の 小さい 灰色の 行
	# （1 行の まま 44 px だと 680 px で、かざりの まん中の あき 397 px に 入らない。2 行の 見出しに すると、かざりが
	# 1 行目「いまの カルテは」を かこみ、だいじな 2 行目が かざりの 下に 出た）
	var lead := T.label("いまの カルテは", 26, T.GREY, HORIZONTAL_ALIGNMENT_CENTER)
	lead.name = "AllDoneLead"
	_vb.add_child(lead)
	# かざりの 上の はし（見出しの −BANNER_TOP 上）が 灰色の 行に かからない あき（絵が 無くても ある）
	var sp := Control.new()
	sp.name = "BannerRoom"
	sp.custom_minimum_size = Vector2(0, -BANNER_TOP - 8.0)
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vb.add_child(sp)
	var head := T.label("ぜんぶ かいけつ！", 44, Color(0.9, 0.35, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	head.name = "AllDoneHead"
	_vb.add_child(head)
	_add_banner(head)
	_spacer()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", DONE_SEP)
	_vb.add_child(row)
	var pico := T.portrait("pico", "happy", DONE_PICO, EpisodeDB.PICO["color"], true)
	pico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pico)
	_pop(pico, 0.0)
	var n := 0
	for e in EpisodeDB.EPISODES:
		var id: String = e["id"]
		var c := PanelContainer.new()
		c.name = "DoneCard_%s" % id
		c.add_theme_stylebox_override("panel", T.rounded(Color.WHITE, 18, 4, (EpisodeDB.speaker(e["patient"])["color"] as Color)))
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pic: Control = T.art_rect("cards/card_%s_karte" % id, DONE_CARD)
		if pic == null:
			pic = T.portrait(e["patient"], "happy", DONE_CARD, EpisodeDB.speaker(e["patient"])["color"])
		c.add_child(pic)
		row.add_child(c)
		if SaveData.is_cleared(id):
			var st := T.icon_rect("stamp_kansei", Vector2(64, 64))
			if st != null:
				st.stretch_mode = TextureRect.STRETCH_SCALE
				st.position = DONE_CARD - Vector2(30, 34)
				st.size = Vector2(64, 64)
				c.add_child(st)
				c.sort_children.connect(func(): st.position = c.size - Vector2(56, 58); st.size = Vector2(64, 64))
		c.custom_minimum_size = DONE_CARD + Vector2(8, 8)
		_pop(c, 0.15 + n * 0.15)
		n += 1
	_spacer()
	var total := HBoxContainer.new()
	total.alignment = BoxContainer.ALIGNMENT_CENTER
	total.add_theme_constant_override("separation", 12)
	var one: Control = T.icon_rect("star_full", Vector2(44, 44))
	if one == null:
		one = Control.new()
		one.custom_minimum_size = Vector2(44, 44)
		one.draw.connect(func(): one.draw_colored_polygon(T.star_points(Vector2(22, 22), 20), T.YELLOW))
	one.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	total.add_child(one)
	total.add_child(T.label("あつめた ほし　%d / %d" % [SaveData.total_stars(), EpisodeDB.EPISODES.size() * 3], 30))
	_vb.add_child(total)
	_spacer()
	_main_button("カルテえらびへ", func(): finished.emit(false))
