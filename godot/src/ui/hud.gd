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
const CHIP_WAIT_MAX := 6.0   # 置く ところが 無い まま この 秒 たったら しらせを すてる（カードは 場面の あとの「みつけた ものしりカード」で 読める）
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
var _msg_name: Label
var _msg_rank := -1      # いま ふきだしを 置いて いる ところ（_msg_tiers() の 番号 × 100 ＋ _msg_spots() の 番号。−1 は きまって いない）
var _msg_tiers_cache := {}
var _msg_sizes := {}
var _msg_tween: Tween = null
## ふきだしの 大きさ：はばは 文の 長さ（MSG_MAX_W まで。タッチの ときは ボタンの あいだに 入る MSG_MAX_W_TOUCH まで）、
## 高さは 行の 数。ピコの 顔は MSG_FACE（前は 90 の 顔で いつも 860×174）
const MSG_MAX_W := 860.0     # 前の ふきだしと 同じ はば（文の 行の 数を かえない：場所の intro 2 行・1 行の しらせ）
const MSG_MAX_W_TOUCH := 720.0
const MSG_FACE := 72.0
const MSG_SEP := 14
const MSG_TEXT := 30
const MSG_EDGE := 26.0       # 画面の 下・よこの すきま
const MSG_SHIP_PAD := 8.0    # 船の 四角（船の まわり 1.4 m の はこ。かげまで 入る）から これだけ はなす。大きく すると 下の まんなかが すぐ ふさがり、せまく 背の 高い ふきだしに なる
## なみの しょくどう（Level.msg_sticky()）の ふきだし：えらんだ 置き場から うごかない（ふさがった ときだけ うつす）。
## ・置き場を えらぶ ときは、船が よこに うごける はば ぜんぶ（Level.ship_sweep_rect()。よこに MSG_RIDE_SIDE の よゆう）と 前の 道から
##   MSG_RIDE_ROOM よけいに はなす（えらんだ あと すぐ ふさがる ところを えらばない）。札の すぐ 下の 置き場は 使わない
## ・行が へる ひろい はばを 先に ためす（上の 置き場は 題の 下 y 108 から 前の 道 y 241〜 まで：2 行の ふきだし（139 px）は 道に ふれる）
## ・場面の はじめは 船が 下に 大きく うつって いるので、はじめの ひとことは 上の 置き場（題の 下）に 出る。船が 上がった あとの
##   ひとことは 下の まんなかに 出る（よゆうを つけて えらぶので、なみに のった 船の 四角から 9 px いじょう 下。テストが 6 px を 見る）
const MSG_RIDE_ROOM := 8.0
const MSG_RIDE_SIDE := 40.0   # 船の うごける はばの よこの よゆう（はばは はかる ときで 380〜453 px と かわる）
const MSG_MOVE_SEC := 0.12
const MSG_STAY_SEC := 1.5    # よけた あと、あいて いる かぎり この 秒は その ままに する
var _msg_since_move := 0.0
## 船を よける ところが ない とき：はばを せまく して（行を ふやして）よこへ よける
const MSG_NARROW := [760.0, 640.0, 580.0, 520.0, 470.0, 420.0]
var _msg_narrow := 0.0
var _pocket: PanelContainer
var _pocket_pic: Control
var _pocket_label: Label
var _pocket_n := 0
const POCKET_POS := Vector2(24, 84)
const POCKET_PIC := 34.0
var _mission_more: Control
const MORE_H := 22.0
## ミッションの わく：しずかな ときは「いま やる 行」（矢印が さす もの）だけに たたむ。
## ひらく とき：場面の はじめ（MISSION_OPEN_START 秒）・ミッションが 1 つ おわった とき（MISSION_OPEN_POP 秒）・
## ピコが 物語の ひとこと（ミッションの こと）を 言って いる あいだ（MISSION_OPEN_SAY 秒まで）・ポーズの あいだ。
## 数が かわった だけの ときは ひらかない：かわった 行を MISSION_OPEN_POP 秒、矢印の 行と ならべて 見せる（ぽんと ふくらむ）
const MISSION_OPEN_START := 6.0
const MISSION_OPEN_POP := 3.0
const MISSION_OPEN_SAY := 4.0   # ピコが 物語の ひとことを 言う とき ひらく 秒（ながい 文の あいだ ずっと ひらくと 画面を ふさぐ）
const MISSION_POP := 1.25
var _mission_open := MISSION_OPEN_START
var _mission_folded := false
var _mission_lead := -1        # たたんだ ときに 見せる 行（level.missions の 番号）
var _mission_counts: Array = []
var _row_recent: Dictionary = {}   # 行の 番号 → のこりの 秒（数が かわった 行：たたんで いても 見せる）
const MISSION_HIDE_SEC := 0.15     # ふきだしが かさなった とき わくが 消える・もどる 秒
var missions_hidden := false       # ふきだしか 見て ほしい てき（_focus_under_missions）が かさなって いて わくを 消して いる（テストが 見る）
var _mission_lead_check := 0.0
## ハートが へった とき：へった ハートが ふくらんで ゆれながら おちる（HURT_SEC）・画面の ふちが うすく 赤く（EDGE_SEC）・
## 場面に 1 かいだけ ピコが なにに ぶつかったかを やさしく 言う
const HURT_SEC := 0.5
const EDGE_SEC := 0.45
const EDGE_W := 90.0
const EDGE_ALPHA := 0.55
const EDGE_HOLD := 0.15
const EDGE_COLOR := Color(0.45, 0.02, 0.1)
var _edge: Control
var _hurt_t := -1.0
var _hurt_i := -1
var _hurt_said := false
var _hurt_say_wait := -1.0
var _hurt_text := ""
var hurt_pops := 0            # ハートが へって ふくらんだ 回数（テストが 見る）
var _stage_label: Label
var _title_face: Control
var _pause_btn: Button
var _top: PanelContainer
var _mission_panel: PanelContainer
var _chip: PanelContainer = null
var _chip_timer := 0.0
var _chip_blocked := false   # しらせを 置く ところが 無い（カメラが かべで よって 船が 画面いっぱい など）：見せずに まつ（_chip_tick）
var _chip_wait := 0.0        # かくれて まって いる 秒
var _chip_claim := false     # かくれて いる しらせの いつもの ところが、ふきだし だけで ふさがって いる（ふきだしに よけて もらう）
const CHIP_SEEN_ENOUGH := 1.0  # 出て いた しらせが ふさがれた とき、のこりが この 秒より 短ければ そのまま おわる（また 出して すぐ 消さない）
var _chip_tween: Tween = null
var _chip_chime := false     # しらせが はじめて 見える ときに 音を 鳴らす（Game.find_card が たのむ）


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE

	_heart_box = Control.new()
	_heart_box.position = Vector2(24, 20)
	# はばは 白い 板（HEART_PLATE 172）＋ 4 px。前は 200：板の 右の 24 px も ハートの 四角だった（右に バリアの しるしの 箱が つく）
	_heart_box.custom_minimum_size = Vector2(176, 60)
	_heart_box.size = Vector2(176, 60)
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
	top.offset_left = -TITLE_WIDTH * 0.5
	top.offset_right = TITLE_WIDTH * 0.5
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
	mp.offset_left = MISSION_LEFT
	mp.offset_right = -24
	mp.offset_top = 110
	mp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var msb := T.rounded(Color(1, 1, 1, 0.82), 20, 0)
	msb.content_margin_top = 8
	msb.content_margin_bottom = 8
	mp.add_theme_stylebox_override("panel", msb)
	var mvb := VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 2)
	mvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mp.add_child(mvb)
	_mission_box = VBoxContainer.new()
	_mission_box.add_theme_constant_override("separation", 6)
	mvb.add_child(_mission_box)
	# たたんだ ときの「ほかにも ある」しるし（かくれた 行の 数だけ 小さい まる。おわった 行は みどり）
	_mission_more = Control.new()
	_mission_more.name = "MissionMore"
	_mission_more.custom_minimum_size = Vector2(0, MORE_H)
	_mission_more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mission_more.visible = false
	_mission_more.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # しるしの 絵を ちぢめて 描く
	_mission_more.draw.connect(_draw_mission_more)
	_mission_more.resized.connect(_update_more)
	mvb.add_child(_mission_more)
	add_child(mp)
	_mission_panel = mp
	mp.draw.connect(_draw_mission_pops)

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

	# ポケット（しょうちょうの えいよう）：ハートの 下の 小さい 札。えいようの カードの 絵 ＋「× 2」（字の「ポケット：えいよう」は 出さない）
	_pocket = PanelContainer.new()
	_pocket.name = "Pocket"
	_pocket.position = POCKET_POS
	_pocket.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var psb := T.rounded(HEART_PLATE_COLOR, 18, 0)
	psb.content_margin_left = 10
	psb.content_margin_right = 14
	psb.content_margin_top = 4
	psb.content_margin_bottom = 4
	_pocket.add_theme_stylebox_override("panel", psb)
	var phb := HBoxContainer.new()
	phb.add_theme_constant_override("separation", 6)
	phb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pocket.add_child(phb)
	_pocket_pic = Control.new()
	_pocket_pic.custom_minimum_size = Vector2(POCKET_PIC, POCKET_PIC)
	_pocket_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	phb.add_child(_pocket_pic)
	_pocket_label = T.label("", 26, T.INK)
	_pocket_label.name = "Count"
	phb.add_child(_pocket_label)
	_pocket.visible = false
	add_child(_pocket)

	# ピコの ふきだし：文の 大きさ（1 行なら ひくい 箱。はばも 文に 合わせる）。船に かかる ときは よける（_place_msg）
	_msg_panel = PanelContainer.new()
	_msg_panel.name = "PicoBubble"
	_msg_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_msg_panel.add_theme_stylebox_override("panel", T.slice("bubble_9", T.rounded(Color(1, 1, 1, 0.92), 26, 4, T.SKY)))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", MSG_SEP)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 納品された顔（ui/pico_face_normal.png）があれば それ、なければ コードで描く仮の顔
	var face := T.portrait("pico", "normal", Vector2(MSG_FACE, MSG_FACE), EpisodeDB.PICO["color"])
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(face)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_msg_name = T.label("ドクター・ピコ", 18, Color(0.3, 0.5, 0.7))
	vb.add_child(_msg_name)
	_msg_label = T.label("", MSG_TEXT)
	_msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_msg_label)
	hb.add_child(vb)
	_msg_panel.add_child(hb)
	_msg_panel.visible = false
	add_child(_msg_panel)

	# ハートが へった ときの 画面の ふち（うすい 赤。いちばん うしろ）
	_edge = Control.new()
	_edge.name = "HurtEdge"
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edge.draw.connect(_draw_edge)
	add_child(_edge)
	move_child(_edge, 0)


func bind_level(l: Node) -> void:
	level = l
	_stage_label.text = title_text(l.stage)
	var ep := EpisodeDB.get_episode(l.stage["ep"]) if l.stage.has("ep") else {}
	if not ep.is_empty():
		var who: Dictionary = EpisodeDB.speaker(ep["patient"])
		_title_face.add_child(T.portrait(ep["patient"], "sick", Vector2(TITLE_FACE, TITLE_FACE), who["color"]))
		_title_face.visible = true
	l.missions_changed.connect(_refresh_missions)
	l.hearts_changed.connect(_on_hearts)
	if l.has_signal("barrier_changed"):
		l.barrier_changed.connect(_on_barrier)
	_refresh_missions()
	_fit_title()


## 題の 札は 字の はばに 合わせる（前は いつも 700 px。ながい 題でも TITLE_WIDTH まで）
func _fit_title() -> void:
	_top.reset_size()
	var w := clampf(_top.get_combined_minimum_size().x, 0.0, TITLE_WIDTH)
	_top.offset_left = -ceilf(w * 0.5)
	_top.offset_right = ceilf(w * 0.5)


## ハートの 数が かわった（へった ときは ふくらんで おちる・ふちが 赤く・はじめての ときは ピコの ひとこと）
func _on_hearts(h: int) -> void:
	var lost := h < _hearts
	_hearts = h
	_heart_box.queue_redraw()
	if not lost:
		return
	_hurt_i = h
	_hurt_t = 0.0
	hurt_pops += 1
	# いえきの いけで へった：いけの しらせ（「いえきだ！ はやく いけから でよう！」）が なにかを 言って いる。
	# その 上に「いたっ！」を 言わない（にげかたが 消える）。1 回の ひとことは つぎの てきの ために とっておく
	if _in_hazard():
		return
	if not _hurt_said:
		_hurt_said = true
		_hurt_text = hurt_text()
		_hurt_say_wait = 0.0


## 船が いま いえきの いけの 中か（player.gd の pool_time）
func _in_hazard() -> bool:
	return level != null and level.player != null and float(level.player.get("pool_time")) > 0.0


## いま ふきだしが にげかたを 言って いるか（いけの しらせ）。この 文の 上には「いたっ！」を 言わない
func _escape_line_up() -> bool:
	return is_busy() and _msg_label.text == T.nobreak(HazardPool.WARN_TEXT)


## ハートが へった わけ（船の 近くの てき。いなければ ふつうの ことば）
const HURT_SAY := "いたっ！ %sに ぶつかったよ。よけて すすもう！"
const HURT_SAY_ANY := "いたっ！ ハートが へったよ。きを つけて すすもう！"
func hurt_text() -> String:
	if level == null or level.player == null:
		return HURT_SAY_ANY
	var best: Node3D = null
	var bd := 4.5
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Node3D and level.is_ancestor_of(e) and e.get("alive") != false:
			var d: float = (e as Node3D).global_position.distance_to(level.player.global_position)
			if d < bd:
				bd = d
				best = e
	if best == null:
		return HURT_SAY_ANY
	var card := StageDB.card(level.stage_id, String(best.get("kind")))
	var name := String(card.get("title", ""))
	return HURT_SAY % name if name != "" else HURT_SAY_ANY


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
	if level == null:
		return
	# 数・おわったが かわった 行（ひらいて ぽんと ふくらませる）。はじめて ならべる ときは ふくらませない
	var counts: Array = []
	for m in level.missions:
		counts.append([m.current, m.count, m.done])
	if counts == _mission_counts and _mission_labels.size() == counts.size():
		return   # なにも かわって いない（ひろった だけ など）：ならべなおさない（ふくらんで いる 行を こわさない）
	var popped: Array[int] = []
	var finished := false
	if _mission_counts.size() == counts.size():
		for i in counts.size():
			if counts[i] != _mission_counts[i]:
				popped.append(i)
				if bool(counts[i][2]) and not bool(_mission_counts[i][2]):
					finished = true
	else:
		_row_recent.clear()
	_mission_counts = counts
	if not popped.is_empty():
		# 数が かわった 行は、たたんだ ままでも MISSION_OPEN_POP 秒 見せる（矢印の 行と ならべて）。ぜんぶ ひらくのは
		# ミッションが 1 つ おわった とき だけ：ひろう たびに ぜんぶ ひらくと、あつめる 場面（しょうちょう）では ずっと ひらいた まま
		for i in popped:
			_row_recent[i] = MISSION_OPEN_POP
		if finished:
			_mission_open = maxf(_mission_open, MISSION_OPEN_POP)
		mission_pops += popped.size()
	for c in _mission_box.get_children():
		c.visible = false   # 消えるのは フレームの おわり：わくの 大きさに 入れない
		c.queue_free()
	_mission_labels.clear()
	var psb := _mission_panel.get_theme_stylebox("panel")
	var row_w := maxf(_mission_panel.size.x - psb.get_margin(SIDE_LEFT) - psb.get_margin(SIDE_RIGHT) - _mark_width(), 40.0)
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
		# 折りかえす 文の 高さは いまの はばで きまる：ならべる 前（はば 0）の ままだと 1 字ずつの 行に なり、わくの 高さが
		# この コマ だけ 1000 px を こえる。同じ コマに 出た ピコの ひとこと（ミッションが おわった とき・ついた とき）が
		# その 四角を よけて せまい 置き場に 出て、1.5 秒 あとに 行を 折りなおして うつった（hud_rects() の "missions"）
		# いまは なみの しょくどう だけ：ほかの 場所でも その コマの 四角は まちがって いるが、なおすと 1 話の 口が かわる
		# （ミッションの かずが かわった コマの「札の 下の てき」が かわって、乱数を 決めた 走りの 道すじが うごき、話の おわりの
		# ぽん！に ピコの ふきだしが かかった：全部の テストで 3 つ 落ちた）。ほかの 場所は はかりなおして から
		if level != null and is_instance_valid(level) and level.get("peristalsis") != null:
			l.size = Vector2(row_w, 0.0)
			l.update_minimum_size()
		_mission_labels.append(l)
		if popped.has(_mission_labels.size() - 1):
			_pop_row(_mission_labels.size() - 1, row)
	_apply_fold()


var mission_pops := 0   # 数が かわって ふくらんだ 行の 数（テストが 見る）


## 数が かわった 行：うしろに 黄色い 帯が ぱっと 出て うすく なり（POP_SEC）、しるしの 絵が ぽんと ふくらむ。
## 行の 箱は 動かさない（コンテナの 子の scale は ならべなおす たびに 1 に もどるので、帯は わくが 描き、ふくらむのは しるしの 絵）
const POP_SEC := 0.9
var _row_pop: Dictionary = {}   # 行の 番号 → たった 秒
func _pop_row(i: int, row: Control) -> void:
	_row_pop[i] = 0.0
	_mission_panel.queue_redraw()
	var pic := row.get_node_or_null("Mark/MarkArt") as Control
	if pic != null:
		pic.pivot_offset = Vector2(MISSION_ART, MISSION_ART) * 0.5
		pic.scale = Vector2.ONE * 1.7
		var t := pic.create_tween()
		t.tween_property(pic, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 行 i の 帯の のこり（0〜1。出て いなければ 0。テストが 見る）
func row_pop(i: int) -> float:
	return 1.0 - clampf(float(_row_pop[i]) / POP_SEC, 0.0, 1.0) if _row_pop.has(i) else 0.0


func _draw_mission_pops() -> void:
	var rows := _mission_box.get_children().filter(func(k): return not k.is_queued_for_deletion())
	for i in _row_pop:
		if i >= rows.size() or not (rows[i] as Control).visible:
			continue
		var a := row_pop(i)
		var r := Rect2((rows[i] as Control).global_position - _mission_panel.global_position, (rows[i] as Control).size).grow_individual(10.0, 3.0, 10.0, 3.0)
		_mission_panel.draw_style_box(T.rounded(Color(T.YELLOW, 0.75 * a), 12, 0), r)


## いま 矢印が つれて いく ミッション（level.missions の 番号。わからなければ さいしょの まだの 行）
func _lead_index() -> int:
	if level == null:
		return -1
	var m = level.current_target_mission() if level.has_method("current_target_mission") else null
	if m != null:
		return level.missions.find(m)
	for i in level.missions.size():
		if not level.missions[i].done:
			return i
	return -1


## ひらく・たたむ。たたむ ときは いま やる 行だけ（ほかの 行は 下の 小さい まるの 数で 見せる）
func _apply_fold() -> void:
	var rows := _mission_box.get_children().filter(func(k): return not k.is_queued_for_deletion())
	var fold := _mission_open <= 0.0 and rows.size() > 1 and not get_tree().paused
	var lead := _lead_index()
	if fold and (lead < 0 or lead >= rows.size()):
		fold = false
	for i in rows.size():
		(rows[i] as Control).visible = not fold or i == lead or _row_recent.has(i)
	_mission_more.visible = fold
	_mission_more.queue_redraw()
	_update_more()
	_mission_folded = fold
	_mission_lead = lead if fold else -1
	# 高さだけ 中身に 合わせる（はばは 右に よせた 496 px の まま）
	_mission_panel.size = Vector2(_mission_panel.size.x, 0.0)


## ミッションの わくが いま たたんで あるか（テストが 見る）
func missions_folded() -> bool:
	return _mission_folded


## ミッションの わくを sec 秒 ひらく（ピコが ミッションの ことを 言う とき など）
func open_missions(sec: float) -> void:
	_mission_open = maxf(_mission_open, sec)
	if _mission_folded:
		_apply_fold()


## たたんだ ときの かくれた 行の しるし：右よせの うすい 札に、下向きの 山がた（たたんで ある）と かくれた 行の 数。
## 前は かくれた 行の ぶん ミッションの しるし（から の まる）を ならべて いて、空の チェック らんに 見えた（見なおし 3 の 14）。
## 高さは MORE_H の まま。字は 数字 だけ（新しい 文は 足さない）
const MORE_SIZE := 18          # 数の 字の 大きさ
const MORE_CHEV := 13.0        # 山がたの はば px
const MORE_GAP := 8.0          # 山がたと 数の あいだ（せまいと「v3」と 読めた）
var more_count := 0            # いま 出して いる 数（テストが 見る）
var _more_label: Label         # 数（Label。テストが 文字・見えるか・わくの 中かを 見る）
var _more_chev: Line2D         # 山がた（Line2D。テストが 点・見えるかを 見る）
## 数と 山がたは 子ノード（Label と Line2D）で 出す。前は _draw の 中で draw_string・draw_polyline を よび、描く まえに
## 立てる フラグを テストが 見て いて、字や 山がたを 消しても しらべが 通った。ノードなら テストが
## エンジンが 描く もの そのもの（文字・見えるか・場所）を 見られる。札の 地（うすい 丸い 四角）だけ _draw で 描く
func _more_tab_w(n: int) -> float:
	var font: Font = Game.font_bold
	var tw := font.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, MORE_SIZE).x
	return 10.0 + MORE_CHEV + MORE_GAP + tw + 10.0


func _more_hidden_rows() -> int:
	var n := 0
	for k in _mission_box.get_children():
		if not k.is_queued_for_deletion() and not (k as Control).visible:
			n += 1
	return n


func _update_more() -> void:
	if _more_label == null:
		_more_label = Label.new()
		_more_label.name = "MoreCount"
		_more_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_more_label.add_theme_font_override("font", Game.font_bold)
		_more_label.add_theme_font_size_override("font_size", MORE_SIZE)
		_more_label.add_theme_color_override("font_color", Color(T.INK, 0.7))
		_more_label.add_theme_constant_override("outline_size", 0)
		_mission_more.add_child(_more_label)
		_more_chev = Line2D.new()
		_more_chev.name = "MoreChevron"
		_more_chev.width = 2.5
		_more_chev.default_color = Color(T.INK, 0.7)
		_more_chev.joint_mode = Line2D.LINE_JOINT_ROUND
		_more_chev.begin_cap_mode = Line2D.LINE_CAP_ROUND
		_more_chev.end_cap_mode = Line2D.LINE_CAP_ROUND
		_more_chev.antialiased = true
		_mission_more.add_child(_more_chev)
	var n := _more_hidden_rows() if (level != null and _mission_folded) else 0
	more_count = n
	_more_label.visible = n > 0
	_more_chev.visible = n > 0
	if n <= 0:
		return
	var tab_x := _mission_more.size.x - _more_tab_w(n)
	_more_label.text = str(n)
	_more_label.size = _more_label.get_combined_minimum_size()
	_more_label.position = Vector2(tab_x + 10.0 + MORE_CHEV + MORE_GAP, (MORE_H - _more_label.size.y) * 0.5)
	var cx := tab_x + 10.0 + MORE_CHEV * 0.5
	var cy := MORE_H * 0.5
	var hw := MORE_CHEV * 0.5
	_more_chev.points = PackedVector2Array([Vector2(cx - hw, cy - 3.5), Vector2(cx, cy + 3.5), Vector2(cx + hw, cy - 3.5)])


func _draw_mission_more() -> void:
	if level == null or not _mission_folded:
		return
	var n := _more_hidden_rows()
	if n <= 0:
		return
	var tab_w := _more_tab_w(n)
	_mission_more.draw_style_box(T.rounded(Color(T.INK, 0.08), 10, 0), Rect2(_mission_more.size.x - tab_w, 0.0, tab_w, MORE_H))


const MISSION_SIZE := 24
const MISSION_ART := 24.0   # ミッションの しるしの 絵の 1 辺（字「○」と ほぼ 同じ 大きさ）
const PAUSE_ART := 40.0     # ポーズの しるしの 絵の 1 辺
## しるしの 列の 幅（前の 1 つの 文「○ 」と 同じ：しるし ＋ 空白）
func _mark_width() -> float:
	return ceilf(Game.font_bold.get_string_size("○ ", HORIZONTAL_ALIGNMENT_LEFT, -1, MISSION_SIZE).x)


## いま 見て ほしい てき（Level.focus_rect()：は（歯）の あなから 出た 大きい むしばきん）が ミッションの わくの 下に うつって
## いる あいだ、わくを 消す（船を は（歯）の すぐ そばまで 寄せた 子は、むしばきんの 右半分が わくの 下に かくれた）。
## もぐって また 出る あいだ（Enemy.PEEK_DUCK 秒）に わくが ちらつかない ように、はなれても FOCUS_HOLD 秒は 消した まま。
## やっつけたら（見て ほしい てきが いなく なったら）すぐ もどす：「4 / 4」と つぎの 行を 見せる
const FOCUS_HOLD := 3.0
const FOCUS_GROW := 8.0             # てきの 四角を この px ひろげて くらべる（わくの ふちが 体に ふれて 見えない）
var _focus_hold := 0.0
var _focus_now := Rect2()           # この コマの focus_box()
func _focus_under_missions(delta: float) -> bool:
	var fr := _focus_now
	if not fr.has_area():
		_focus_hold = 0.0
		return false
	if fr.grow(FOCUS_GROW).intersects(_mission_panel.get_global_rect()):
		_focus_hold = FOCUS_HOLD
	else:
		_focus_hold = maxf(_focus_hold - delta, 0.0)
	return _focus_hold > 0.0


## ふきだしと カードの しらせを 置かない 四角（Level.track_rect()：なみの しょくどうの 船の 前の 道。つぶが ここから くる）。
## 見て ほしい もの（focus_box）と ちがって、題と ミッションの わくは 消さない（道は いつも ある：わくが ずっと 消える）
var _track_now := Rect2()
func track_box() -> Rect2:
	if level == null or not is_instance_valid(level) or not level.has_method("track_rect"):
		return Rect2()
	return level.track_rect()


## 見て ほしい ものの 画面の 四角：出て いる 大きい むしばきん（Level.focus_rect()）に、その むしばきんの「おわりの 絵」の 四角
## （Enemy.finale_box()：顔と、やっつけた ときに ぽん！の わが ひろがる ところ）と、やっつけた ぽん！の わ（enemy.gd が
## グループ focus_fx に 入れる。わの 半径 "focus_r" m）を 足す。出て いる あいだから ぽん！まで わくと 題を どけた まま
## （前は やっつけた とたんに わくが「4 / 4」で ひらいて、ぽん！の わと むしばきんの 顔に 字が かさなった。見なおし 3 の 6）。
## ピコの ふきだしも これを よける（_place_msg）
func focus_box() -> Rect2:
	var fr := Rect2()
	if level == null or not is_instance_valid(level):
		return fr
	if level.has_method("focus_rect"):
		fr = level.focus_rect()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return fr
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.has_method("finale_box") and level.is_ancestor_of(e):
			var b: Rect2 = e.finale_box(cam)
			if b.has_area():
				fr = b if not fr.has_area() else fr.merge(b)
	for n in get_tree().get_nodes_in_group("focus_fx"):
		if not level.is_ancestor_of(n) or n.is_queued_for_deletion():
			continue
		var c: Vector3 = (n as Node3D).global_position
		if cam.is_position_behind(c):
			continue
		var sp := cam.unproject_position(c)
		var rpx := cam.unproject_position(c + cam.global_transform.basis.x * float(n.get_meta("focus_r", 1.0))).distance_to(sp)
		var rb := Rect2(sp - Vector2(rpx, rpx), Vector2(rpx, rpx) * 2.0)
		fr = rb if not fr.has_area() else fr.merge(rb)
	return fr


## 題の 札も、見て ほしい ものに かさなる あいだ 消す（もどすのは はなれて FOCUS_HOLD 秒 あと。ミッションの わくと 同じ）。
## 消す ときは その コマで（うすく なる とちゅうも 字が 顔に かかる）、もどす ときは MISSION_HIDE_SEC で
var _title_hold := 0.0
var title_hidden := false   # テストが 見る
func _title_tick(fr: Rect2, delta: float) -> void:
	if fr.has_area() and fr.grow(FOCUS_GROW).intersects(_top.get_global_rect()):
		_title_hold = FOCUS_HOLD
	elif not fr.has_area():
		_title_hold = 0.0
	else:
		_title_hold = maxf(_title_hold - delta, 0.0)
	title_hidden = _title_hold > 0.0
	_top.modulate.a = 0.0 if title_hidden else move_toward(_top.modulate.a, 1.0, delta / MISSION_HIDE_SEC)


func _process(delta: float) -> void:
	_msg_hold = maxf(_msg_hold - delta, 0.0)
	if _sparkles != null and _sparkle_t <= SPARKLE_SEC:
		_sparkle_t += delta
		_sparkles.queue_redraw()
	if _msg_timer > 0.0:
		_msg_timer -= delta
		if _msg_timer <= 0.0:
			_msg_panel.visible = false
	if _msg_panel.visible:
		_place_msg(false)
	# しらせは ふきだしの あと：ふきだしが うごいた その コマで よける／あいた ところへ 出る
	if _chip != null and is_instance_valid(_chip):
		_chip_tick(delta)
	# ふきだしが ミッションの わくに かさなって いる あいだ（船が 画面の 下に 大きく うつって 上しか あいて いない とき）は
	# わくを うすく 消す：ふきだしの 下から 行が はみ出して 見えると、こわれた 画面に 見える。
	# クリアの おいわいが わくを 消して いる とき（celebrate）は さわらない
	if level != null and is_instance_valid(level) and level.get("finished") == true:
		_finish_boxes()   # とおりみち（おいわい なし）も 同じ
	if _banner != null or _party_waiting or _finish_done:
		_clear_panel_tick(delta)
	_focus_now = focus_box()
	_track_now = track_box()
	if _banner == null and not _party_waiting:
		_title_tick(_focus_now, delta)
	if _banner == null and not _party_waiting and not _finish_done and _mission_panel.visible:
		var over := _msg_panel.visible and _msg_panel.get_global_rect().intersects(_mission_panel.get_global_rect())
		var focus := _focus_under_missions(delta)
		over = focus or over
		missions_hidden = over
		_mission_panel.modulate.a = move_toward(_mission_panel.modulate.a, 0.0 if over else 1.0, delta / MISSION_HIDE_SEC)
		if focus:
			_mission_panel.modulate.a = 0.0   # 見て ほしい ものの 上では その コマで 消す（うすい 字を 顔に のせない）
	if level and level.player:
		var n := 0
		for it in level.player.inventory:
			if it == "nutrient":
				n += 1
		_set_pocket(n)
	# ミッションの わく：ひらいて いる のこりの 秒。ピコが 物語の ひとことを 言って いる あいだは ひらいた まま
	if _msg_hold > 0.0 and is_busy():
		_mission_open = maxf(_mission_open, 0.5)
	var was_open := _mission_open > 0.0
	_mission_open = maxf(_mission_open - delta, 0.0)
	_mission_lead_check -= delta
	if (was_open and _mission_open <= 0.0) or (_mission_open <= 0.0 and _mission_lead_check <= 0.0):
		_mission_lead_check = 0.3   # 矢印の 行き先が かわったら たたんだ 行も かわる
		_apply_fold()
	# ミッションの わくの 高さを 中身に 合わせる（折りかえす 行の 高さは ならべた あとで きまるので 毎コマ 見る）
	if _mission_panel.visible and absf(_mission_panel.size.y - _mission_panel.get_combined_minimum_size().y) > 0.5:
		_mission_panel.size = Vector2(_mission_panel.size.x, 0.0)
	if not _row_recent.is_empty():
		var gone := false
		for i in _row_recent.keys():
			_row_recent[i] = float(_row_recent[i]) - delta
			if float(_row_recent[i]) <= 0.0:
				_row_recent.erase(i)
				gone = true
		if gone and _mission_folded:
			_apply_fold()
	if not _row_pop.is_empty():
		for i in _row_pop.keys():
			_row_pop[i] = float(_row_pop[i]) + delta
			if float(_row_pop[i]) > POP_SEC:
				_row_pop.erase(i)
		_mission_panel.queue_redraw()
	_barrier_box_tick(delta)
	# ハートが へった あと
	if _hurt_t >= 0.0:
		_hurt_t += delta
		_heart_box.queue_redraw()
		_edge.queue_redraw()
		if _hurt_t > maxf(HURT_SEC, EDGE_SEC):
			_hurt_t = -1.0
			_heart_box.queue_redraw()
			_edge.queue_redraw()
	if _hurt_say_wait >= 0.0:
		_hurt_say_wait += delta
		# ヒントや とっさの ひとことの 上には 言う（物語の ひとことが 出て すぐの あいだ（hold）は まつ）
		if _escape_line_up():
			pass   # にげかたを 言って いる 文は けさない（まつ。4 秒で すてる）
		elif level != null and not level.finished and (not is_busy() or _msg_hold <= 0.0):
			Game.say(_hurt_text, 3.0)
			_hurt_say_wait = -1.0
		elif _hurt_say_wait > 4.0:
			_hurt_say_wait = -1.0   # ほかの 文が つづいた：もう 言わない（おそすぎると なんの ことか わからない）


func _notification(what: int) -> void:
	# ポーズの あいだは ミッションを ぜんぶ 見せる（HUD は とまるので ここで ひらく）
	if what == NOTIFICATION_PAUSED and _mission_box != null:
		_mission_beside_pause(true)
		_apply_fold()
		# ふきだしに かさなって 消えて いた わくも、ポーズの あいだは 見せる（カードの 右に うつって いる）
		if _banner == null and not _party_waiting:
			_mission_panel.modulate.a = 1.0
	elif what == NOTIFICATION_UNPAUSED and _mission_box != null:
		_mission_beside_pause(false)
		_mission_open = maxf(_mission_open, 1.0)
		_apply_fold()


## ポーズの あいだは ミッションの わくを ポーズの カード（pause.gd：まんなか、はば 520）の みぎに よせる
## （前は ひだり半分が カードの 下に かくれて「…んを やっつけよう 4/4」だけ 見えた）。はばが せまい ぶん 行は 折りかえす
const PAUSE_CARD_HALF := 260.0
const MISSION_LEFT := -520.0
func _mission_beside_pause(on: bool) -> void:
	var view := get_viewport().get_visible_rect().size
	var left := MISSION_LEFT
	if on:
		left = -(view.x * 0.5 - PAUSE_CARD_HALF - 16.0)
	_mission_panel.offset_left = left
	_mission_panel.size = Vector2(_mission_panel.offset_right - left, 0.0)


## ポケットの 札（えいようの 数。0 なら かくす）
func _set_pocket(n: int) -> void:
	if n == _pocket_n:
		return
	var up := n > _pocket_n
	_pocket_n = n
	_pocket.visible = n > 0
	if n <= 0:
		return
	if _pocket_pic.get_child_count() == 0 and level != null:
		_pocket_pic.add_child(CardPopup.picture("nutrient", level.stage_id, Vector2(POCKET_PIC, POCKET_PIC)))
	_pocket_label.text = "× %d" % n
	_pocket.reset_size()
	if up:
		_pocket.pivot_offset = Vector2(POCKET_PIC * 0.5 + 10.0, _pocket.size.y * 0.5)
		_pocket.scale = Vector2.ONE * 1.2
		_pocket.create_tween().tween_property(_pocket, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func is_busy() -> bool:
	return _msg_panel.visible and _msg_timer > 0.0


## ピコの ひとことを 出す。出せたら true。
## hold > 0 は 物語の ひとこと：出てから hold 秒は、hold なしの 文（とっさの ひとこと・ヒント）に 上書きさせない。
func say(text: String, seconds := 4.0, hold := 0.0) -> bool:
	if hold <= 0.0 and _msg_hold > 0.0 and is_busy():
		return false
	_msg_hold = hold
	var nt := T.nobreak(text)   # ことばの 途中で 折らない
	var was := _msg_panel.visible
	if not was or nt != _msg_label.text:
		_msg_rank = -1   # あたらしく 出す ときは いちばん よい ところから（文が かわると ためす はばも かわる）
	_msg_label.text = nt
	_fit_msg(_msg_narrow if was else 0.0)
	_msg_panel.visible = true
	_place_msg(true)
	_msg_timer = seconds
	if hold > 0.0:
		open_missions(minf(seconds, MISSION_OPEN_SAY))   # 物語の ひとこと（ミッションの こと）：ミッションを ぜんぶ 見せる（ながい 文でも はじめの 数秒）
	_msg_panel.scale = Vector2(0.9, 0.9)
	_msg_panel.pivot_offset = _msg_panel.size * 0.5
	var t := create_tween()
	t.tween_property(_msg_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return true


func _touch_on() -> bool:
	return Game.touch_controls != null and is_instance_valid(Game.touch_controls) and Game.touch_controls.visible


## ふきだしを 文の 大きさに する：1 行に 入れば その はば、入らなければ w（0 は ふつうの いちばん ひろい はば 860・タッチ 720）で 折りかえす。
## w は ふつうより せまくも（船を よける）ひろくも（行を へらす。画面の はばまで）できる
func _fit_msg(w := 0.0) -> void:
	var sb := _msg_panel.get_theme_stylebox("panel")
	var max_w := _msg_width(w)
	_msg_narrow = w
	var inner := max_w - sb.get_margin(SIDE_LEFT) - sb.get_margin(SIDE_RIGHT) - MSG_FACE - MSG_SEP
	var f: Font = _msg_label.get_theme_font("font")
	# 文の 中の「\n」（しょくどうに ついた ひとこと：場面の 文と バリアの 文の あいだ）は そこで 行を かえる：はばは いちばん 長い 行に 合わせる
	var one := 0.0
	for part in _msg_label.text.split("\n"):
		one = maxf(one, f.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, MSG_TEXT).x)
	var name_w := _msg_name.get_combined_minimum_size().x
	var lw := ceilf(maxf(minf(one + 4.0, inner), name_w))
	var h := f.get_multiline_string_size(_msg_label.text, HORIZONTAL_ALIGNMENT_LEFT, lw, MSG_TEXT).y
	_msg_label.custom_minimum_size = Vector2(lw, ceilf(h))
	_msg_label.size = Vector2(lw, ceilf(h))   # 折りかえす 文の 高さは いまの はばで きまる（0 の ままだと 1 字ずつの 行に なる）
	_msg_label.update_minimum_size()          # 親の 小さい 大きさの おぼえを すぐ 消す（つぎの コマを またない）
	_msg_panel.size = Vector2.ZERO
	_msg_panel.reset_size()


## はば w（0 は ふつう）の ふきだしの そとの はば
func _msg_width(w: float) -> float:
	var base := MSG_MAX_W_TOUCH if _touch_on() else MSG_MAX_W
	if w <= 0.0:
		return base
	return minf(w, get_viewport().get_visible_rect().size.x - 2.0 * MSG_EDGE)


## 文が はば w（0 は ふつう）の ふきだしで 何行に なるか
func _lines_at(text: String, w: float) -> int:
	var sb := _msg_panel.get_theme_stylebox("panel")
	var inner := _msg_width(w) - sb.get_margin(SIDE_LEFT) - sb.get_margin(SIDE_RIGHT) - MSG_FACE - MSG_SEP
	var f: Font = _msg_label.get_theme_font("font")
	var h := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, inner, MSG_TEXT).y
	return int(ceil(h / f.get_height(MSG_TEXT) - 0.01))


## 文が ふきだしの ふつうの いちばん ひろい はばで 何行に なるか（場所の intro の 2 行の きまり。
## 出て いる ふきだしは これより 1 行まで 多く なる ことが ある：船を よける ため。テストが 見る）
func msg_lines(text: String) -> int:
	return _lines_at(T.nobreak(text), 0.0)


## いま 出て いる ふきだしの 行の 数（テストが msg_lines と くらべる）
func msg_live_lines() -> int:
	if not _msg_panel.visible:
		return 0
	var f: Font = _msg_label.get_theme_font("font")
	var h := f.get_multiline_string_size(_msg_label.text, HORIZONTAL_ALIGNMENT_LEFT, _msg_label.size.x, MSG_TEXT).y
	return int(ceil(h / f.get_height(MSG_TEXT) - 0.01))


func _msg_sticky() -> bool:
	return level != null and is_instance_valid(level) and level.has_method("msg_sticky") and level.msg_sticky()


## ふきだしを 置ける ところ（この 順に えらぶ）：下の まんなか・下の ひだり・下の みぎ・上の まんなか・上の ひだり・上の みぎ・
## ミッションの わくの すぐ 下・ひだり上の 札の すぐ 下・ひだりの まんなか・みぎの まんなか（上は 題と ポーズの ボタンの 下）
func _msg_spots(s: Vector2) -> Array[Vector2]:
	var view := get_viewport().get_visible_rect().size
	var low := view.y - MSG_EDGE - s.y
	var mid := clampf(view.y * 0.5 - s.y * 0.5, 0.0, low)
	var top := maxf(_top.get_global_rect().end.y, _pause_btn.get_global_rect().end.y) + 10.0
	var cx := roundf((view.x - s.x) * 0.5)
	# タッチの とき：スティックと ボタンの あいだに ぴったり（下の まんなかより すこし ずれる）
	var bl := Vector2(-1, -1)
	var tc: Control = Game.touch_controls
	if tc != null and is_instance_valid(tc) and tc.visible:
		var br: Dictionary = tc.button_rects()
		var lo: float = (br["stick"] as Rect2).end.x + 6.0
		var hi: float = (br["action"] as Rect2).position.x - 6.0
		if hi - lo >= s.x:
			bl = Vector2(roundf(clampf(cx, lo, hi - s.x)), low)
	# ミッションの わくの すぐ 下（右よせ）と、ひだり上の 札（ハート・ポケット・よみだし・てびき・カードの ふだ）の すぐ 下（左よせ）：
	# 船が 画面の 下に 大きく うつって 下が ふさがった とき、札に かさねずに 置ける（前は 右上で ミッションの 上に かさなった）
	var under_r := Vector2(-1, -1)
	if _spot_under_r > 0.0:
		under_r = Vector2(view.x - MSG_EDGE - s.x, _spot_under_r)
	var under_l := Vector2(-1, -1)
	if _spot_under_l > 0.0:
		under_l = Vector2(MSG_EDGE, _spot_under_l)
	return [Vector2(cx, low), bl, Vector2(MSG_EDGE, low), Vector2(view.x - MSG_EDGE - s.x, low),
		Vector2(cx, top), Vector2(MSG_EDGE, top), Vector2(view.x - MSG_EDGE - s.x, top),
		under_r, under_l,
		Vector2(MSG_EDGE, mid), Vector2(view.x - MSG_EDGE - s.x, mid)]


## ためす はばと よける ものの 段（この 順。前ほど よい）：
##  段 0：HUD の 部品 ぜんぶを よける。ふつうの はば → ひろい はば（行が へる ときだけ）→ せまい はば（3 行まで）
##  段 1：船・クリアの 札・タッチの ボタン・ハート・題・ポーズ・そうじゅうの てびき・カードの しらせ だけ よける
##        （ミッション・よみだし・ポケットの 上には 数秒 かさなって よい）。
##        ふつうの はば → ひろい はば → せまい はば（ふつうより 1 行 多い まで）
##  段 2：船と クリアの 札だけ よける。
## どこにも 入らない ときだけ、船に いちばん かからない ところ（テストが 見る：まず おきない）
const MSG_UNDER_GAP := 10.0   # 札の すぐ 下に 置く ときの すきま
var _spot_under_r := -1.0     # ミッションの わくの 下の 置き場の y（無ければ −1）
var _spot_under_l := -1.0     # ひだり上の 札の 下の 置き場の y
const MSG_WIDE := [800.0, 840.0, 860.0, 960.0, 1040.0, 1228.0]   # ふつうより ひろい はば（タッチの ふつうは 720 なので 860 も ある）。行が へる ときだけ ためす
func _msg_tiers() -> Array:
	var tx := _msg_label.text
	if _msg_tiers_cache.has(tx):
		return _msg_tiers_cache[tx]
	var n0 := _lines_at(tx, 0.0)
	var cap1 := maxi(n0, mini(3, n0 + 1))
	var cap2 := n0 + 1
	var base := _msg_width(0.0)
	var wide: Array = []
	for w in MSG_WIDE:
		if w > base and _lines_at(tx, w) < n0:
			wide.append(w)
	var out: Array = []
	for lvl in 3:
		var cap := cap1 if lvl == 0 else cap2
		var ws: Array = (wide + [0.0]) if _msg_sticky() else ([0.0] + wide)   # なみの 場面：行が へる ひろい はばが 先
		for w in MSG_NARROW:
			if w < base and _lines_at(tx, w) <= cap:
				ws.append(w)
		for w in ws:
			out.append([w, lvl])
	_msg_tiers_cache = {tx: out}
	return out


func _msg_size(w: float) -> Vector2:
	var key := "%s|%.0f" % [_msg_label.text, w]
	if not _msg_sizes.has(key):
		if _msg_sizes.size() > 64:
			_msg_sizes.clear()
		_fit_msg(w)
		_msg_sizes[key] = _msg_panel.size
	return _msg_sizes[key]


## ふきだしを 船（と クリアの 札・ほかの HUD の 部品・タッチの ボタン）に かからない ところへ。
## いまの ところが あいて いれば しばらく 動かない（ちらちら しない）。船の 上には ぜったいに 置かない
func _place_msg(instant: bool) -> void:
	var view := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var ship := _ship_rect()
	var sets: Array = [[], [], []]   # 段ごとの よける もの
	if ship.has_area():
		for lvl in 3:
			sets[lvl].append(ship.grow(MSG_SHIP_PAD))
	# 見て ほしい もの（話の おわりの 大きい むしばきんと ぽん！。focus_box）も 船と 同じに よける。
	# 出した コマ（instant）は いまの 四角を 読みなおす（場面の はじめの ひとことは、この コマの _process より 前に 出る：
	# なみの しょくどうで 1 コマ 船の 前の 道に かかった）
	if instant:
		_focus_now = focus_box()
		_track_now = track_box()
	var focus := _focus_now
	if focus.has_area():
		for lvl in 3:
			sets[lvl].append(focus.grow(MSG_SHIP_PAD))
	# なみの しょくどうの 船の 前の 道（つぶが くる ところ）にも 置かない
	if _track_now.has_area():
		for lvl in 3:
			sets[lvl].append(_track_now.grow(MSG_SHIP_PAD))
	var hr := hud_rects()
	for k in hr:
		# ほしは とんで いく とちゅう：よけると ふきだしが ちらちら 動く（ほしは ふきだしを よけて 出る）。
		# しょくどうの「バリア Nまい！」の ふだ（1 秒）も 同じ：ふだの ほうが ふきだしを よけて 出る（peristalsis.gd の _place_placard）
		if k == "pico" or k == "placard" or String(k).begins_with("sparkle"):
			continue
		sets[0].append(hr[k])
		if k in ["clear"]:
			sets[1].append(hr[k])
			sets[2].append(hr[k])
		elif k in ["hearts", "barrier", "title", "pause", "stick", "action", "dash", "guide"]:
			sets[1].append(hr[k])
	var chip := card_chip()
	var tiers := _msg_tiers()
	# かくれて まって いる しらせ（置く ところが 無かった。_chip_tick）：いつもの ところが ふきだし だけで ふさがって いる
	# なら、見えて いる しらせと 同じに よける（ふきだしが どけば しらせを 出せる。前から：しらせを いつもの ところに 置くと
	# ふきだしが つぎの コマで よけた）。ほかの もの（船 など）で ふさがって いる なら、無い ものと して えらぶ
	var chip_hidden := chip != null and _chip_blocked
	if chip_hidden and not _chip_claim:
		chip = null
		chip_hidden = false
	var chip_rect := chip.get_global_rect() if chip != null else Rect2()
	if chip != null:
		sets[0].append(chip_rect)
		sets[1].append(chip_rect)
	_set_under_spots(hr, chip_rect, view)
	# いまの ところが あいて いる あいだは、よけた ところから すぐには もどらない（船が 見えたり かくれたり する ときに
	# ふきだしが いったり きたり しない）。船が 画面に いない ときも 動かない
	# なみの しょくどう（Level.msg_sticky()）では、いまの ところが あいて いる かぎり ずっと 動かない：よい 置き場が あいても
	# もどらない（船が レーンを かえる たびに ふきだしが いったり きたり した：よこへ うごかす 子は 6.5 秒に 5〜7 か所）
	_msg_since_move += get_process_delta_time()
	if not instant and _msg_panel.visible and _msg_rank >= 0 and (_msg_since_move < MSG_STAY_SEC or not ship.has_area() or _msg_sticky()):
		var cur := Rect2(_msg_panel.position, _msg_panel.size)
		var lvl_now: int = tiers[_msg_rank / 100][1] if _msg_rank / 100 < tiers.size() else 2
		if _rect_free(cur, sets[lvl_now], view):
			return
	# なみの しょくどう：えらぶ ときだけ、船が よこに うごける はば ぜんぶと 前の 道を よゆうを つけて よける
	var pick_sets := sets
	if _msg_sticky():
		pick_sets = [sets[0].duplicate(), sets[1].duplicate(), sets[2].duplicate()]
		# 船の 帯：よこは 船が うごける はば ぜんぶ、たては いまの 船の 四角。前の 道も 同じ よこの はばに ひろげる
		# （船が レーンを かえると、カメラが 半分 ついて いって 前の 道も 画面の 中で よこに うごく）
		var sweep: Rect2 = level.ship_sweep_rect() if level.has_method("ship_sweep_rect") else Rect2()
		if sweep.has_area() and ship.has_area():
			var room := MSG_SHIP_PAD + MSG_RIDE_ROOM
			var x0 := minf(sweep.position.x, ship.position.x) - MSG_RIDE_SIDE
			var x1 := maxf(sweep.end.x, ship.end.x) + MSG_RIDE_SIDE
			var bands: Array = [Rect2(x0, ship.position.y, x1 - x0, ship.size.y).grow(room)]
			if _track_now.has_area():
				var tx0 := minf(x0, _track_now.position.x)
				var tx1 := maxf(x1, _track_now.end.x)
				bands.append(Rect2(tx0, _track_now.position.y, tx1 - tx0, _track_now.size.y).grow(room))
			for lvl in 3:
				pick_sets[lvl].append_array(bands)
	var got := _pick_msg(tiers, pick_sets, view, 2)
	if chip_hidden and (int(got[0]) < 0 or int(tiers[int(got[0]) / 100][1]) >= 2):
		# かくれた しらせを よけると 段 0・1 に 置く ところが 無い（船が 画面いっぱい など）：しらせは 無い ものと して
		# えらびなおす（しらせの ほうが まつ。前は ここで ふきだしと しらせが かさなった）
		sets[0].erase(chip_rect)
		sets[1].erase(chip_rect)
		pick_sets[0].erase(chip_rect)
		pick_sets[1].erase(chip_rect)
		_set_under_spots(hr, Rect2(), view)
		got = _pick_msg(tiers, pick_sets, view, 2)
	if int(got[0]) < 0 and pick_sets != sets:
		got = _pick_msg(tiers, sets, view, 2)   # よゆうを つけると どこにも 入らない：いつもの よけかたで
	var pick := int(got[0])
	var pick_w := float(got[1])
	var pick_pos: Vector2 = got[2]
	if pick < 0:
		# どこも あいて いない（船が とても 大きく うつる など）：船に いちばん かからない ところ
		var best := INF
		for ti in tiers.size():
			var w: float = tiers[ti][0]
			var s := _msg_size(w)
			for p in _msg_spots(s):
				var r := Rect2(p, s)
				if not view.encloses(r):
					continue
				# 船に かかる ぶんを いちばん おもく、つぎに てびき・カードの しらせ・ボタン など（段 1 の もの）
				var a := r.intersection(ship.grow(MSG_SHIP_PAD)).get_area() * 1000.0 if ship.has_area() else 0.0
				if focus.has_area():
					a += r.intersection(focus.grow(MSG_SHIP_PAD)).get_area() * 1000.0
				if _track_now.has_area():
					a += r.intersection(_track_now.grow(MSG_SHIP_PAD)).get_area() * 10.0
				for h in sets[1]:
					a += r.intersection(h).get_area()
				if a < best - 0.5:
					best = a
					pick_w = w
					pick_pos = p
		pick = -1
	_move_msg(pick, pick_w, pick_pos, instant)


## 札の すぐ 下の 置き場（_msg_spots が 使う）：ミッションの わくの 下と、ひだり上の 札（と ひだりに ある しらせ）の 下
func _set_under_spots(hr: Dictionary, chip_rect: Rect2, view: Rect2) -> void:
	_spot_under_r = (hr["missions"] as Rect2).end.y + MSG_UNDER_GAP if hr.has("missions") else -1.0
	_spot_under_l = -1.0
	for k in ["hearts", "pocket", "readout", "guide"]:
		if hr.has(k):
			_spot_under_l = maxf(_spot_under_l, (hr[k] as Rect2).end.y + MSG_UNDER_GAP)
	if chip_rect.has_area() and chip_rect.position.x < view.size.x * 0.25:
		_spot_under_l = maxf(_spot_under_l, chip_rect.end.y + MSG_UNDER_GAP)
	# なみの しょくどうでは 使わない：札の すぐ 下（y 170〜266）は 船の 前の 道（上の はしが y 241〜309 を うごく）に
	# 1 秒も しない うちに ふさがれる（はかった：ここへ にげた ふきだしが 0.36 秒で また うつった）
	if _msg_sticky():
		_spot_under_r = -1.0
		_spot_under_l = -1.0


## よい じゅんに ためして、さいしょに あいて いた ところ：[rank（無ければ −1）, はば, 位置]。max_lvl より 上の 段は ためさない。
## いまより よい ところへ うつる ときは よゆう（16 px）を 見る（いったり きたり しない）
func _pick_msg(tiers: Array, sets: Array, view: Rect2, max_lvl: int) -> Array:
	for ti in tiers.size():
		var w: float = tiers[ti][0]
		var lvl: int = tiers[ti][1]
		if lvl > max_lvl:
			continue
		var s := _msg_size(w)
		var spots := _msg_spots(s)
		for si in spots.size():
			var rank := ti * 100 + si
			var r := Rect2(spots[si], s)
			var better := _msg_rank < 0 or rank < _msg_rank
			if _rect_free(r.grow(16.0) if better and _msg_rank >= 0 else r, sets[lvl], view, r):
				return [rank, w, spots[si]]
	return [-1, 0.0, Vector2.ZERO]


## えらんだ はばと 位置に する（rank は おぼえる）
func _move_msg(pick: int, pick_w: float, pick_pos: Vector2, instant: bool) -> void:
	# 測る ために はばを かえた ときも、さいごに えらんだ はばに もどす
	if not is_equal_approx(pick_w, _msg_narrow):
		_fit_msg(pick_w)
	_msg_rank = pick
	var to := pick_pos
	if (to - _msg_panel.position).length() > 1.0:
		_msg_since_move = 0.0
		# すべらせない（とちゅうで 船の 上を とおる）：その 場で うつして、ふわっと 出す
		_msg_panel.position = to
		if _msg_panel.visible and not instant:
			_msg_panel.modulate.a = 0.35
			if _msg_tween != null and _msg_tween.is_valid():
				_msg_tween.kill()
			_msg_tween = create_tween()
			_msg_tween.tween_property(_msg_panel, "modulate:a", 1.0, MSG_MOVE_SEC)


## r（view の 中）が avoid の どれにも かからないか。test は ためす 四角（よゆうを つけた もの）、r は 画面に 入るか 見る 四角
func _rect_free(test: Rect2, avoid: Array, view: Rect2, r := Rect2()) -> bool:
	if not view.encloses(r if r.has_area() else test):
		return false
	for a in avoid:
		if test.intersects(a):
			return false
	return true


## ふきだしの いまの 四角（うごいて いる とちゅうなら 行き先。テストが 船と くらべる）
func msg_rect() -> Rect2:
	if not _msg_panel.visible:
		return Rect2()
	return _msg_panel.get_global_rect()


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


const CLEAR_HIDE_SEC := 0.12   # クリアで てびきが 消える・題が もどる 秒
var _clear_mt: Tween = null
var _finish_done := false
## 場面が おわった ときの 字の 箱（おいわいの ある 場面は celebrate から、とおりみちは _process が level.finished を 見て）：
## ミッションの わくは その コマで しまう（前は 字の 上に 字が 0.5 秒 のこり、はんぶん 消えた 行が ふきだしから はみ出した。
## 見なおし 3 の 11）。そうじゅうの てびきも しまう（クリアの あとは そうじゅう しない。画面の 字の 箱は ピコの ひとこと 1 つ）
func _finish_boxes() -> void:
	if _finish_done:
		return
	_finish_done = true
	# ミッションの わくは その コマで しまう（前は ● を 0.25 秒 見せて から うすく 消して いて、1 話の おわりでは 大きい
	# むしばきんの ために 消して いた わくが こい まま 0.25 秒 もどった。おわった ことは ほし・やったね！・ピコが 言う）
	if _mission_panel.visible:
		_mission_panel.modulate.a = 0.0
		_mission_panel.visible = false
	_clear_panel_tick(0.0)
	var g := get_node_or_null("SteerGuide") as CanvasItem
	if g != null and g.visible:
		var gt := g.create_tween()
		gt.tween_property(g, "modulate:a", 0.0, CLEAR_HIDE_SEC)
		gt.tween_callback(func(): g.visible = false)
## クリアの あいだ：ピコの ふきだしが ミッションの わくに かさなったら、わくを その コマで 消す（うすく のこさない）
func _clear_panel_tick(delta: float) -> void:
	if not _mission_panel.visible or not _msg_panel.visible:
		return
	if not _msg_panel.get_global_rect().intersects(_mission_panel.get_global_rect()):
		return
	if _clear_mt != null and _clear_mt.is_valid():
		_clear_mt.kill()
	_mission_panel.modulate.a = 0.0   # その コマで 消す（うすく なる とちゅうも 字の 上に 字）
	_mission_panel.visible = false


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
	_finish_boxes()
	# カードの しらせは おいわいの はじめの コマで 消す（札を 置く ときにも 消す：_place_party）。しょくどうでは 札が 船を
	# まつ（Level.party_hold()。1 秒まで）ので、ついた コマに 出た 場所の カードの しらせが 0.2〜1 秒 だけ 見えて 消えた
	_drop_chip()
	# 大きい てきの ために 消して いた 題は もどす（げんきな 顔を 見せる）
	_title_hold = 0.0
	title_hidden = false
	if _top.modulate.a < 1.0:
		create_tween().tween_property(_top, "modulate:a", 1.0, CLEAR_HIDE_SEC)
	_party_waiting = true
	# 札と ほしは つぎの コマで 置く（いま 出した ピコの クリアの ひとこと の わくの 大きさが まだ きまって いない）
	get_tree().process_frame.connect(_place_party, CONNECT_ONE_SHOT)


## おいわいを 置く ところを きめて 出す
func _place_party() -> void:
	if not is_inside_tree():
		_party_waiting = false
		return
	# 船が まだ おく ところへ うごいて いる あいだは まつ（しょくどう：ついた 船は とびらの 前の まんなかへ すべる。Level.party_hold()。
	# すぐ 置くと、札は すべる 前の 船の 上に のこり、ほしは すべって くる 船の 上を とんだ）
	if level != null and is_instance_valid(level) and level.has_method("party_hold") and level.party_hold():
		get_tree().process_frame.connect(_place_party, CONNECT_ONE_SHOT)
		return
	_party_waiting = false
	# 船と、よける HUD の 部品（ピコの ふきだし（クリアの ひとこと）・ハート・題・カードの しらせ・てびき・タッチの ボタン）
	var ship := _ship_rect()
	var block := hud_rects()
	block.erase("missions")   # ミッションの わくは いま 消える
	if ship.has_area():
		block["ship"] = ship
	# カードの しらせは すぐ 消す（札を おしのけない・札の 下に のこらない。前は きえかけの しらせが まんなかを ふさぎ、札が 右上へ
	# いった。クリアで みつけた 場所の カードは つぎの「みつけた ものしりカード」の 画面で 見る）
	_drop_chip()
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
	# 置く ところ：船の すぐ 上（船の まんなかの 上。よこは 画面に 入る ように）。ほかの 部品に かかる ときは 少しずつ 上へ・まんなかへ。
	# 船が 見えない ときは 題の 下の まんなか。右上（ミッションの 字の 上）には 置かない
	var spots := party_spots(ship, b.size, view.size)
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


## 「やったね！」の 札を 置く ところの 候補（この 順に ためす。テストも 使う）：船の 上で、船に ちかい ほうから 題の 下まで。
## よこは 船の まんなか → 画面の まんなかへ よせた ところ
const CLEAR_TOP := 92.0      # 題の 札（〜y 78）の 下
func party_spots(ship: Rect2, bs: Vector2, view: Vector2) -> Array[Vector2]:
	var w := view.x if view.x > 0.0 else 1280.0
	var out: Array[Vector2] = []
	if not ship.has_area():
		out.append(Vector2(roundf((w - bs.x) * 0.5), CLEAR_BANNER_Y_MAX))
		out.append(Vector2(roundf((w - bs.x) * 0.5), CLEAR_TOP))
		return out
	var cx := clampf(ship.get_center().x - bs.x * 0.5, 24.0, w - 24.0 - bs.x)
	var mx := roundf((w - bs.x) * 0.5)
	var y0 := ship.position.y - 8.0 - bs.y
	var y := minf(y0, CLEAR_BANNER_Y_MAX)
	while y >= CLEAR_TOP - 0.1:
		for k in 3:
			out.append(Vector2(roundf(lerpf(cx, mx, k / 2.0)), roundf(y)))
		y -= 24.0
	if out.is_empty():
		# 船が 画面の いちばん 上：船の 下
		out.append(Vector2(roundf(cx), ship.end.y + 8.0))
	out.append(Vector2(mx, CLEAR_TOP))
	return out


## 船が 画面に うつる 四角（船の まわり 1.4 m の はこを うつす。カメラが 無ければ 空）
func ship_rect() -> Rect2:
	return _ship_rect()


func _ship_rect() -> Rect2:
	var cam := get_viewport().get_camera_3d()
	if level == null or level.player == null or cam == null:
		return Rect2()
	var c: Vector3 = level.player.global_position + Vector3.UP * 0.3
	var out := Rect2()
	var first := true
	for i in 8:
		# 下は -0.7（うしろの プロペラの はしが カメラの 近くで 下に はみ出す：-0.5 では ふきだしが はしに かかった）
		var q := c + Vector3(0.7 if i & 1 else -0.7, 0.6 if i & 2 else -0.7, 0.7 if i & 4 else -0.7)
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
func show_card_chip(card: Dictionary, key: String, stage_id: String, chime := false) -> void:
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
	_chip_home = chip.position
	_chip_timer = CHIP_SECONDS
	_chip_wait = 0.0
	_chip_claim = false
	_chip_chime = chime
	chip.modulate.a = 0.0
	_chip_blocked = not _place_chip(chip)
	if not _chip_blocked:
		_chip_fade_in(chip)


func _chip_fade_in(chip: Control) -> void:
	if _chip_chime:
		_chip_chime = false   # はじめて 見えた とき 1 回（まって から 出た しらせも、音と 絵が いっしょ）
		Sfx.play("card_found")
	if _chip_tween != null and _chip_tween.is_valid():
		_chip_tween.kill()
	_chip_tween = chip.create_tween()
	_chip_tween.tween_property(chip, "modulate:a", 1.0, 0.15)


## しらせの 毎コマ：ふきだしが かさなったら よける。置く ところが 無ければ（船が 画面いっぱいに うつって いる など）
## ふきだしの 上に 出さずに、見せないで まつ（のこりの 秒は へらさない）。あいたら そこへ 出す。
## 前は 置く ところが 無いと いつもの ところへ もどし、ふきだしの 文の 上に 0.5 秒ほど かさなった
## （1 話の はじめ、カメラが は（歯）の 手前で 船に よった とき）。
## _chip_wait は 1 まいの しらせが かくれて いた 秒の 合計（出て また かくれても つづきから 数える：CHIP_WAIT_MAX で
## かならず おわる）。のこり：出た すぐ あとに ふさがれると、0.2 秒ほど 見えて から かくれ、あとで べつの ところに 出る
func _chip_tick(delta: float) -> void:
	_chip_below_readout(_chip)   # よみだしは あとから できたり 2 だんに なったり する
	if _chip_blocked or (_msg_panel.visible and _chip.get_global_rect().intersects(msg_rect())) \
			or (_focus_now.has_area() and _chip.get_global_rect().intersects(_focus_now.grow(8.0))) \
			or (_track_now.has_area() and _chip.get_global_rect().intersects(_track_now.grow(8.0))):
		var was := _chip_blocked
		_chip_blocked = not _place_chip(_chip)
		if _chip_blocked and not was:
			if _chip_timer < CHIP_SEEN_ENOUGH:
				_drop_chip()   # もう じゅうぶん 見えた：かくして また 出すと、消える まぎわに ちかっと 光る
				return
			if _chip_tween != null and _chip_tween.is_valid():
				_chip_tween.kill()
			_chip.modulate.a = 0.0
		elif was and not _chip_blocked:
			_chip_fade_in(_chip)
	if _chip_blocked:
		_chip_wait += delta
		if _chip_wait > CHIP_WAIT_MAX:
			_drop_chip()
		return
	_chip_timer -= delta
	if _chip_timer <= 0.0:
		_drop_chip()
	elif _chip_timer < 0.3:
		_chip.modulate.a = _chip_timer / 0.3


func _drop_chip() -> void:
	if _chip != null and is_instance_valid(_chip):
		_chip.queue_free()
	_chip = null
	_chip_blocked = false
	_chip_claim = false


## しらせを ほかの HUD の 部品（ピコの ふきだしも）と 船に かからない ところへ：いつもの ところ → ふきだしの 下 →
## てびきの 下 → 左の まんなか。ふきだしが 上に ある とき（タッチで 下が ボタンで ふさがる など）に 使う。
## 置けたら true。どこも あいて いなければ いつもの ところに もどして false（よぶ がわが 見せずに まつ：_chip_tick）
var _chip_home := Vector2.ZERO
func _place_chip(chip: Control) -> bool:
	var view := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var s := chip.size
	var hr := hud_rects()
	var avoid: Array = []      # ふきだし いがい
	var pico := Rect2()
	for k in hr:
		if String(k).begins_with("sparkle"):
			continue
		if k == "pico":
			pico = hr[k]
		else:
			avoid.append(hr[k])
	var ship := _ship_rect()
	if ship.has_area():
		avoid.append(ship.grow(8.0))
	# 見て ほしい もの（focus_box：1 話の おわりの むしばきん・3 話の おわりの むれと なかま）にも かけない
	if _focus_now.has_area():
		avoid.append(_focus_now.grow(8.0))
	if _track_now.has_area():
		avoid.append(_track_now.grow(8.0))
	# いつもの ところ（よみだしが あとから できた・2 だんに なった ときは その 下：_chip_below_readout と 同じ きまり）
	var home := Vector2(_chip_home.x, maxf(_chip_home.y, _readout_floor()))
	var cands: Array[Vector2] = [home]
	var mr := msg_rect()
	if mr.has_area():
		cands.append(Vector2(_chip_home.x, mr.end.y + 8.0))
		cands.append(Vector2(CHIP_POS.x, mr.end.y + 8.0))
	if hr.has("guide"):
		cands.append(Vector2(CHIP_POS.x, (hr["guide"] as Rect2).end.y + 8.0))
	cands.append(Vector2(CHIP_POS.x, view.size.y * 0.5 - s.y * 0.5))
	var rx := view.size.x - 24.0 - s.x
	if hr.has("missions"):
		cands.append(Vector2(rx, (hr["missions"] as Rect2).end.y + 8.0))
	if mr.has_area():
		cands.append(Vector2(rx, mr.end.y + 8.0))
	cands.append(Vector2(rx, view.size.y * 0.5 - s.y * 0.5))
	var free_of := func(r: Rect2, list: Array) -> bool:
		if not view.encloses(r):
			return false
		for a in list:
			if r.intersects(a):
				return false
		return true
	for c in cands:
		var r := Rect2(c, s)
		if free_of.call(r, avoid) and not (pico.has_area() and r.intersects(pico)):
			chip.position = c
			_chip_claim = false
			return true
	chip.position = home
	# いつもの ところが ふきだし だけで ふさがって いる：ふきだしに よけて もらう（_place_msg が 見る）
	_chip_claim = free_of.call(Rect2(home, s), avoid)
	return false


## しょくどうの よみだし（peristalsis.gd が HUD に 足す。2 だん）が あれば しらせを その 下へ（ふくらむ 1.12 ばいも よける）。
## よみだしの 大きさは まだ ならべて いない ときが あるので、中身の いちばん 小さい 大きさとも くらべる
func _chip_below_readout(chip: Control) -> void:
	chip.position.y = maxf(chip.position.y, _readout_floor())


## よみだしの すぐ 下の y（よみだしが 無ければ とても 小さい 数）
func _readout_floor() -> float:
	var ro := ride_readout()
	if ro == null:
		return -INF
	var h := maxf(ro.size.y, ro.get_combined_minimum_size().y)
	return ro.position.y + h * (1.0 + _readout_pulse(ro) * 0.5) + 8.0


## しらせが 置く ところが 無くて かくれて まって いる（テストが 見る）
func chip_waiting() -> bool:
	return _chip_blocked and card_chip() != null


## いま 出て いる しらせ（無ければ null。テストが 重なりを 見る。かくれて まって いる あいだも 返す：chip_waiting()）
func card_chip() -> Control:
	return _chip if _chip != null and is_instance_valid(_chip) and not _chip.is_queued_for_deletion() else null


## よみだしが できごとで ふくらむ 分（よみだしの メタ "pulse"。無ければ READOUT_PULSE：口の だえきの よみだし）
func _readout_pulse(ro: Control) -> float:
	return float(ro.get_meta("pulse", READOUT_PULSE))


## しょくどうの よみだし（つぶの 点・棒と バリアの しるし・だえきの しずく。peristalsis.gd が 足す）の わく（無ければ null）
func ride_readout() -> Control:
	var ro := get_node_or_null("RideReadout") as Control
	return ro if ro != null and ro.visible and not ro.is_queued_for_deletion() else null


## しらせが 重なっては いけない HUD の 部品の 画面の 上の 四角（見えている ものだけ）。テストが 使う
func hud_rects() -> Dictionary:
	var out := {"hearts": _heart_box.get_global_rect(), "title": _top.get_global_rect(), "pause": _pause_btn.get_global_rect()}
	if _mission_box.get_child_count() > 0 and _mission_panel.visible:
		out["missions"] = _mission_panel.get_global_rect()
	if _pocket.visible:
		out["pocket"] = _pocket.get_global_rect()
	if _msg_panel.visible:
		out["pico"] = _msg_panel.get_global_rect()
	var ro := ride_readout()
	if ro != null:
		# いちばん ふくらんだ ときの 大きさ（まんなかを 中心に ふくらむ）
		var r := Rect2(ro.global_position, ro.size.max(ro.get_combined_minimum_size()))
		var k := _readout_pulse(ro) * 0.5
		out["readout"] = r.grow_individual(r.size.x * k, r.size.y * k, r.size.x * k, r.size.y * k)
	# しょくどうの「バリア Nまい！」の ふだ（船の 上に 1 秒。peristalsis.gd が 足す）
	var pl := get_node_or_null("RidePlacard") as Control
	if pl != null and pl.visible and pl.modulate.a > 0.01 and not pl.is_queued_for_deletion():
		out["placard"] = pl.get_global_rect()
	# しょくどうに ついた ときの「かぞえ」（題の 下の まんなか。とった 点と バリア。peristalsis.gd が 足す）
	if level != null and is_instance_valid(level) and level.get("peristalsis") != null:
		var tr: Rect2 = level.peristalsis.tally_rect()
		if tr.has_area():
			out["tally"] = tr
	# ねんえきの バリアの しるしの 箱（ハートの 板の 右。もって きた 場面だけ）
	var br := barrier_rect()
	if br.has_area():
		out["barrier"] = br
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
	var i := -1
	for p in heart_parts():
		if p.has("plate"):
			if _heart_plate_box == null:
				_heart_plate_box = T.rounded(p["color"], 20, 0)
			_heart_box.draw_style_box(_heart_plate_box, p["plate"])
			continue
		i += 1
		# へった ばかりの ハート：ゆれる（その 場の から の ハート）
		var shake := Vector2.ZERO
		var k := hurt_phase()
		if i == _hurt_i and k >= 0.0:
			shake = Vector2(sin(k * 38.0) * 5.0 * (1.0 - k), 0.0)
		if p.has("tex"):
			T.draw_pic(_heart_box, p["tex"], Rect2((p["rect"] as Rect2).position + shake, (p["rect"] as Rect2).size))
		else:
			T.draw_heart(_heart_box, p["center"] + shake + Vector2(2, 3), 22, p["shadow"])
			T.draw_heart(_heart_box, p["center"] + shake, 22, p["color"])
		# なくなった ハートの まぼろし：下の はしを そのままに 上へ 1.5 ばいに ふくらんで、その 場で きえる
		# （前は 下へ おちて 白い 板の 下の かどから はみ出した）
		if i == _hurt_i and k >= 0.0:
			var a := 1.0 - maxf(k - 0.45, 0.0) / 0.55
			var gr := ghost_rect(p["center"] + shake, k)
			if p.has("tex") and _heart_art.size() == 2:
				_heart_box.draw_texture_rect(_heart_art[0], gr, false, Color(1, 1, 1, a))
			else:
				T.draw_heart(_heart_box, gr.get_center(), 22.0 * gr.size.x / HEART_ART, Color(1.0, 0.35, 0.45, a))


## なくなった ハートの まぼろしの 四角（_heart_box の 中。center は ハートの まんなか、k は hurt_phase()）。
## 下の はしは ハートと 同じ：白い 板の 下から はみ出さない（テストが 見る）
func ghost_rect(center: Vector2, k: float) -> Rect2:
	var sc := 1.0 + 0.5 * sin(minf(k * 2.2, 1.0) * PI * 0.5)
	var sz := Vector2(HEART_ART, HEART_ART) * sc
	var c := center - Vector2(0, (sc - 1.0) * HEART_ART * 0.5)
	return Rect2(c - sz * 0.5, sz)


## ハートが へってからの すすみ（0〜1。へって いなければ −1）
func hurt_phase() -> float:
	return clampf(_hurt_t / HURT_SEC, 0.0, 1.0) if _hurt_t >= 0.0 and _hurt_t <= HURT_SEC else -1.0


## 画面の ふちの うすい 赤（ハートが へった とき EDGE_SEC 秒。まんなかは すきとおった まま）
func _draw_edge() -> void:
	if _hurt_t < 0.0 or _hurt_t > EDGE_SEC:
		return
	# こい 赤（くらい くれない）：赤・だいだいの 場所（口・しょくどう・い）でも ふちが くらく なって 見える。
	# はじめの EDGE_HOLD 秒は こい まま、それから うすく なる
	var k := clampf((_hurt_t - EDGE_HOLD) / (EDGE_SEC - EDGE_HOLD), 0.0, 1.0)
	var a := EDGE_ALPHA * (1.0 - k) * minf(_hurt_t / 0.05, 1.0)
	var sz := _edge.size
	var out_c := Color(EDGE_COLOR, a)
	var in_c := Color(EDGE_COLOR, 0.0)
	var o := [Vector2.ZERO, Vector2(sz.x, 0), sz, Vector2(0, sz.y)]
	var n := [Vector2(EDGE_W, EDGE_W), Vector2(sz.x - EDGE_W, EDGE_W), sz - Vector2(EDGE_W, EDGE_W), Vector2(EDGE_W, sz.y - EDGE_W)]
	for j in 4:
		var j2 := (j + 1) % 4
		_edge.draw_polygon(PackedVector2Array([o[j], o[j2], n[j2], n[j]]), PackedColorArray([out_c, out_c, in_c, in_c]))


## いま ふちが 赤い か（テストが 見る）
func edge_on() -> bool:
	return _hurt_t >= 0.0 and _hurt_t <= EDGE_SEC


# ---------------------------------------------------------------- ねんえきの バリアの しるし（ハートの 板の 右）
## しょくどうで とって もって きた バリア（level.barrier_start まい）の しるし：ハートの 板の すぐ 右の 自分の 小さい 箱（"BarrierBox"）。
## しるしの 形は しょくどうの よみだし・かぞえ・みちの ちずと 同じ（Peristalsis.draw_barrier_icon：緑の わ）。
## ・はじめ：しるしが 1 つずつ 上から おちて きて はずむ（BARRIER_DROP_SEC。船の まわりの わと 同じ ときに：level.gd の BARRIER_AT）
## ・いけの 中：のこって いる しるしが よこに ふるえる（バリアが はたらいて いる。船の わの あわと 同じ あいだ）
## ・つかった：その しるしが ふくらんで 消え（BARRIER_POP_SEC）、灰色の わが のこる。ぜんぶ つかったら BARRIER_GONE_SEC 秒 あとに 箱ごと 消える
## バリアを もって いない 場面では 箱を 作らない（HUD は 前の まま）。四角は hud_rects() の "barrier"。
## しるしは 1 つずつ 子の Control（"Icon1"・"Pop1"…）：位置・大きさ・こさを テストが 読む
const BARRIER_ICON := 36.0
const BARRIER_GAP := 6.0
const BARRIER_PAD := 8.0
const BARRIER_BOX_GAP := 8.0     # ハートの 板と 箱の あいだ（px）
const BARRIER_DROP_SEC := 0.3
const BARRIER_DROP_PX := 44.0
const BARRIER_BOUNCE_SEC := 0.2
const BARRIER_POP_SEC := 0.35
const BARRIER_GONE_SEC := 3.0
const BARRIER_SHAKE_PX := 3.0
var _barrier_box: Control = null
var _barrier_icons: Array[Control] = []
var _barrier_ghosts: Array[Control] = []
var _barrier_left := 0
var _barrier_drop: Array[float] = []    # しるしごと：おちて きて からの 秒（まだ なら −1）
var _barrier_pop: Array[float] = []     # しるしごと：つかって からの 秒（まだ なら −1）
var _barrier_empty_t := 0.0             # ぜんぶ つかって からの 秒
var _barrier_t := 0.0
var barrier_drops := 0                  # おちて きた しるしの かず（テスト）
var barrier_pops := 0                   # はじけた しるしの かず（テスト）
var barrier_shaking := false            # いま しるしが ふるえて いる（テスト）


func _on_barrier(n: int, why: String) -> void:
	if _barrier_box == null:
		_make_barrier_box(maxi(n, int(level.get("barrier_start")) if level != null and level.get("barrier_start") != null else n))
	if why == "start":
		for i in range(_barrier_left, mini(n, _barrier_icons.size())):
			_barrier_drop[i] = 0.0
			barrier_drops += 1
	else:
		for i in range(n, mini(_barrier_left, _barrier_icons.size())):
			_barrier_pop[i] = 0.0
			barrier_pops += 1
	_barrier_left = n
	_barrier_empty_t = 0.0
	_barrier_box_tick(0.0)


func _make_barrier_box(slots: int) -> void:
	slots = clampi(slots, 1, 2)
	_barrier_box = Control.new()
	_barrier_box.name = "BarrierBox"
	_barrier_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barrier_box.position = _heart_box.position + Vector2(HEART_PLATE.end.x + BARRIER_BOX_GAP, HEART_PLATE.position.y)
	_barrier_box.size = Vector2(BARRIER_PAD * 2.0 + BARRIER_ICON * slots + BARRIER_GAP * (slots - 1), HEART_PLATE.size.y)
	var plate := T.rounded(HEART_PLATE_COLOR, 20, 0)
	_barrier_box.draw.connect(func(): _barrier_box.draw_style_box(plate, Rect2(Vector2.ZERO, _barrier_box.size)))
	add_child(_barrier_box)
	for i in slots:
		_barrier_drop.append(-1.0)
		_barrier_pop.append(-1.0)
		var home := _barrier_home(i)
		var icon := Control.new()
		icon.name = "Icon%d" % (i + 1)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.size = Vector2(BARRIER_ICON, BARRIER_ICON)
		icon.pivot_offset = icon.size * 0.5
		icon.position = home
		icon.visible = false
		icon.draw.connect(func(): Peristalsis.draw_barrier_icon(icon, icon.size * 0.5, BARRIER_ICON * 0.5, i < _barrier_left))
		_barrier_box.add_child(icon)
		_barrier_icons.append(icon)
		var ghost := Control.new()
		ghost.name = "Pop%d" % (i + 1)
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ghost.size = icon.size
		ghost.pivot_offset = icon.pivot_offset
		ghost.position = home
		ghost.visible = false
		ghost.draw.connect(func(): Peristalsis.draw_barrier_icon(ghost, ghost.size * 0.5, BARRIER_ICON * 0.5, true))
		_barrier_box.add_child(ghost)
		_barrier_ghosts.append(ghost)


## しるし i の おちついた ところ（箱の 中の 左上）
func _barrier_home(i: int) -> Vector2:
	return Vector2(BARRIER_PAD + (BARRIER_ICON + BARRIER_GAP) * i, (HEART_PLATE.size.y - BARRIER_ICON) * 0.5)


func _barrier_box_tick(delta: float) -> void:
	if _barrier_box == null:
		return
	_barrier_t += delta
	# いけの 中で バリアが はたらいて いる あいだ（船の わの あわと 同じ）
	var sb: ShipBarrier = ShipBarrier.of(level.player, false) if level != null and is_instance_valid(level) and level.get("player") != null else null
	barrier_shaking = sb != null and sb.fizzing and _barrier_left > 0
	var any := false
	for i in _barrier_icons.size():
		var icon := _barrier_icons[i]
		var ghost := _barrier_ghosts[i]
		var home := _barrier_home(i)
		if _barrier_drop[i] < 0.0:
			icon.visible = false
			ghost.visible = false
			continue
		any = true
		_barrier_drop[i] += delta
		var u := clampf(_barrier_drop[i] / BARRIER_DROP_SEC, 0.0, 1.0)
		var b := clampf((_barrier_drop[i] - BARRIER_DROP_SEC) / BARRIER_BOUNCE_SEC, 0.0, 1.0)
		icon.visible = true
		icon.modulate.a = minf(u * 3.0, 1.0)
		icon.position = home + Vector2(sin(_barrier_t * 42.0 + i * 2.0) * BARRIER_SHAKE_PX if barrier_shaking and i < _barrier_left else 0.0,
			-BARRIER_DROP_PX * (1.0 - u) * (1.0 - u))
		icon.scale = Vector2.ONE * (1.0 + 0.3 * sin(b * PI) if u >= 1.0 else 1.0)
		icon.queue_redraw()
		if _barrier_pop[i] >= 0.0:
			_barrier_pop[i] += delta
			var v := clampf(_barrier_pop[i] / BARRIER_POP_SEC, 0.0, 1.0)
			ghost.visible = v < 1.0
			ghost.scale = Vector2.ONE * (1.0 + 0.9 * v)
			ghost.modulate.a = 1.0 - v
		else:
			ghost.visible = false
	# ぜんぶ つかった：少し のこして から 箱ごと 消す
	if any and _barrier_left <= 0:
		_barrier_empty_t += delta
		_barrier_box.modulate.a = clampf(1.0 - (_barrier_empty_t - BARRIER_GONE_SEC) / 0.3, 0.0, 1.0)
		_barrier_box.visible = _barrier_box.modulate.a > 0.01
	else:
		_barrier_box.modulate.a = 1.0
		_barrier_box.visible = any


## バリアの しるしの 箱の 四角（見えて いなければ 空）
func barrier_rect() -> Rect2:
	if _barrier_box == null or not _barrier_box.visible or _barrier_box.modulate.a < 0.05:
		return Rect2()
	return Rect2(_barrier_box.global_position, _barrier_box.size)


## バリアの しるしの 描いて いる もの（テスト）：[{"lit", "seen", "rect", "pop"}]。lit ＝ 緑の わ（まだ つかって いない）
func barrier_parts() -> Array:
	var out: Array = []
	for i in _barrier_icons.size():
		var icon := _barrier_icons[i]
		out.append({"lit": i < _barrier_left, "seen": _barrier_box.visible and icon.visible and icon.modulate.a > 0.5,
			"rect": Rect2(icon.global_position, icon.size * icon.scale), "pop": _barrier_ghosts[i].visible,
			"dx": icon.position.x - _barrier_home(i).x, "dy": icon.position.y - _barrier_home(i).y, "k": icon.scale.x})
	return out
