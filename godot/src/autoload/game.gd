extends Node
## ゲーム全体の進行（タイトル → カルテえらび → そうだん → よそう → からだに はいる → 場面（入口から じゅんばんに。
## とおりみちも ふくめ 1〜5 こ。場面と 場面の あいだに みちの ちず）→ からだから でる → カルテ）。
## 画面は src/ui/ の Control をコードで組み立てて UILayer に置く。
## - カルテ（1 話）の 流れは _enter() の 1 か所で 切りかえる。データは EpisodeDB、設計は docs/episodes.md 3 章。
## - 「画面」と「Level」は 同時に 生きない（画面を 出す 前に unload_level()）。
## - ものしりカードは ゲームを 止めない：みつけたら HUD に 小さい しらせ（find_card()）。読むのは 場面の あとの
##   「みつけた ものしりカード」（"cards" フェーズ。とおりみちでは 出さない）と ずかん。

signal stage_started(stage_id: String)
## Level を 1 つ クリアする たびに 出る（カルテの 場面でも 場所モードでも）。stars は いつも 0（ほしは カルテごと）
signal stage_finished(stage_id: String, stars: int)
## カルテ画面を 閉じた とき
signal episode_finished(ep_id: String, stars: int)
## フェーズに 入った とき（index は 場面の 番号。テストが 順番を 見る）
signal phase_changed(phase: String, index: int)
## HUD に 文が 出た とき（テストが goal_say などを 見る）
signal said(text: String)
## ものしりカードを はじめて みつけた とき（テストが しらせと「みつけた ものしりカード」の 画面を 見る）
signal card_found(stage_id: String, key: String)

const UiThemeBuilder := preload("res://src/ui/ui_theme.gd")
const TitleScreen := preload("res://src/ui/title.gd")
const EpisodeSelectScreen := preload("res://src/ui/episode_select.gd")
const TalkScreen := preload("res://src/ui/talk.gd")
const GuessScreen := preload("res://src/ui/guess.gd")
const JourneyScreen := preload("res://src/ui/journey.gd")
const HopScreen := preload("res://src/ui/hop.gd")
const KarteScreen := preload("res://src/ui/karte.gd")
const ZukanScreen := preload("res://src/ui/zukan.gd")
const CardPopup := preload("res://src/ui/card.gd")
const CardsFoundScreen := preload("res://src/ui/cards_found.gd")
const PauseMenu := preload("res://src/ui/pause.gd")
const HudScene := preload("res://src/ui/hud.gd")
const SteerGuide := preload("res://src/ui/steer_guide.gd")
const TouchControlsScene := preload("res://src/ui/touch_controls.gd")
const LevelScene := preload("res://src/level/level.tscn")
const RotateNotice := preload("res://src/ui/rotate_notice.gd")

var main: Node = null
var world: Node3D = null
var ui_layer: CanvasLayer = null
var overlay_layer: CanvasLayer = null

var theme: Theme
var font_regular: Font
var font_bold: Font

var current_stage_id := ""
var level: Node = null
var hud: Control = null
var touch_controls: Control = null
var _screen: Control = null
var _popup_open := false
## たてに もった タブレットの しらせ（「よこに してね」。src/ui/rotate_notice.gd。テストは force で 出す）
var rotate_notice: CanvasLayer = null

## いまの カルテ（空なら「場所だけ」モード：テストと 撮影用）
var episode: Dictionary = {}
var scene_index := 0
var phase := ""            # "consult" / "guess" / "enter" / "scene" / "after" / "hop" / "exit" / "karte" / ""
var first_guess := ""
var _review := false       # クリアずみの カルテを 読みかえして いる（クリアの 記録を しない）
var skip_pass := false     # 遊びなおしで「とおりみちを とばす」を えらんだ（とおりみちの 場面を 遊ばない）
var hop_from := -1         # みちの ちず：おえた 場面（-1 は 入口）。つぎの 場面は hop_to
var hop_to := 0
## いまの 場面で はじめて みつけた カードの キー（場面の やりなおしでも のこす。"cards" フェーズで 見せる）
var found_cards: Array[String] = []
var _found_place := ""

## 自動テスト用：true のとき カードやメッセージの待ちを短くする
var testing := false
## 1 話の たびの あいだ のこる もの。話を はじめる たびに 空。
## "saliva"：口で あつめた だえきの しずく。しょくどうで つかう。口の とおりみちを とばした・つづきから しょくどうに 入った ときは
##   2（SKIP_SALIVA。とばしても そんしない）
## "barrier"：しょくどうで とった ねんえきの バリア（0〜2 まい）。つぎの「ハートが へる ことの ある 場面」（い（胃））で、いえきの
##   いけから ハートを まもる。きまり（design 9 章。テスト `--pack=eso_game:trip`）：
##   ・とる：しょくどうを おえた とき（_record_pass。けっかの tier − 1）
##   ・とばす：遊びなおしで「とおりみちを とばす」を えらんで しょくどうを 遊ばなかった ときは 1 まい（SKIP_BARRIER。_fill_trip）
##   ・つづきから：セーブの「つづき」に いっしょに のこし、resume_episode が もどす（しょくどうの あとで タブを とじても なくならない）
##   ・つかう：その 場面の Level が はじめに うけとる（level.gd の _take_barriers）。この 辞書からは その 場面を クリアする まで 消さない：
##     ポーズの「やりなおす」（retry_stage）は もう一度 同じ まい数から。クリアしたら 0（3 話の しょうちょうへは もって いかない）
##   ・場所だけ（start_stage・?place=）と、話の とちゅうの 場面から 入る テスト（start_episode(…, "scene", n)）は 0：いままでの ハートの 数は かわらない
var trip: Dictionary = {}
const SKIP_SALIVA := 2
const SKIP_BARRIER := 1
## さいごに おえた とおる 遊びの けっか（みちの ちずの スタンプ）：{"scene", "result", "new", "better"}。無ければ 空
var last_pass: Dictionary = {}
## テスト・記録用：場面の 辞書に 上から 書く キーと 値（{"step": 3.0} など。子どもの 画面からは 使わない）
var test_overrides: Dictionary = {}
## ブラウザ版の 確かめ用の 入口（まだ カルテに 出て いない 場所を 見る）：URL に ?place=<場所の id>（例 …/play/?place=vessel）。
## その 場所だけを 既定の ミッションで 開く。本物の セーブは さわらない：べつの ファイルを 毎回 空に して 使い、
## カルテえらび・タイトルへ もどる ときに 本物へ もどす。子どもの 画面からは 来ない。
const PLACE_CHECK_SAVE := "user://place_check.json"
var _real_save := ""       # 確かめの あいだだけ：本物の セーブの 場所


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	font_regular = load("res://assets/fonts/MPLUSRounded1c-Regular.ttf")
	font_bold = load("res://assets/fonts/MPLUSRounded1c-Bold.ttf")
	theme = UiThemeBuilder.build(font_bold, font_regular)
	get_window().theme = theme
	phase_changed.connect(Sfx.on_phase)   # 画面の 曲と 入口・出口の ジングル（どの フェーズで 何かは sfx.gd）
	rotate_notice = RotateNotice.new()
	rotate_notice.name = "RotateNotice"
	rotate_notice.visible = false
	add_child(rotate_notice)


# ---------------------------------------------------------------- 入力
func _setup_input() -> void:
	_add_action("move_left", [_key(KEY_LEFT), _key(KEY_A), _axis(JOY_AXIS_LEFT_X, -1.0), _jbtn(JOY_BUTTON_DPAD_LEFT)])
	_add_action("move_right", [_key(KEY_RIGHT), _key(KEY_D), _axis(JOY_AXIS_LEFT_X, 1.0), _jbtn(JOY_BUTTON_DPAD_RIGHT)])
	_add_action("move_up", [_key(KEY_UP), _key(KEY_W), _axis(JOY_AXIS_LEFT_Y, -1.0), _jbtn(JOY_BUTTON_DPAD_UP)])
	_add_action("move_down", [_key(KEY_DOWN), _key(KEY_S), _axis(JOY_AXIS_LEFT_Y, 1.0), _jbtn(JOY_BUTTON_DPAD_DOWN)])
	_add_action("action", [_key(KEY_SPACE), _key(KEY_Z), _key(KEY_ENTER), _key(KEY_KP_ENTER), _jbtn(JOY_BUTTON_A)])
	_add_action("dash", [_key(KEY_SHIFT), _key(KEY_X), _jbtn(JOY_BUTTON_B), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_add_action("pause", [_key(KEY_ESCAPE), _key(KEY_P), _jbtn(JOY_BUTTON_START)])
	# メニューを ゲームパッド／Z・X キーでも 操作できるように（ui_accept は標準では Enter/Space だけ）
	_add_action("ui_accept", [_jbtn(JOY_BUTTON_A), _key(KEY_Z)])
	_add_action("ui_cancel", [_jbtn(JOY_BUTTON_B), _key(KEY_X)])


func _add_action(name: String, events: Array, deadzone := 0.3) -> void:
	if not InputMap.has_action(name):
		InputMap.add_action(name, deadzone)
	for e in events:
		InputMap.action_add_event(name, e)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e


func _jbtn(b: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	return e


# ---------------------------------------------------------------- 画面
func register_main(m: Node) -> void:
	main = m
	world = m.get_node("World")
	ui_layer = m.get_node("UILayer")
	overlay_layer = m.get_node("OverlayLayer")
	if rotate_notice != null:
		rotate_notice.refresh.call_deferred()   # はじめから たての 窓（ブラウザを たてで 開いた）


func _clear_screen() -> void:
	if _screen and is_instance_valid(_screen):
		_screen.queue_free()
	_screen = null


func _set_screen(c: Control) -> void:
	_clear_screen()
	_screen = c
	c.theme = theme
	if touch_controls and is_instance_valid(touch_controls):
		touch_controls.visible = false   # OverlayLayer は 画面より 上。出た ままだと 下の ボタンを 押せない
	ui_layer.add_child(c)


func screen() -> Control:
	return _screen if _screen != null and is_instance_valid(_screen) else null


## CanvasLayer の下に置く Control にはテーマが引き継がれないので、ここで付けてから足す
func add_overlay(c: Control) -> void:
	c.theme = theme
	overlay_layer.add_child(c)


func show_title() -> void:
	_end_place_check()
	unload_level()
	episode = {}
	phase = ""
	Sfx.play_bgm("bgm_title")
	_set_screen(TitleScreen.new())


func show_episode_select() -> void:
	_end_place_check()
	unload_level()
	episode = {}
	phase = ""
	Sfx.play_bgm("bgm_title")
	_set_screen(EpisodeSelectScreen.new())


func show_zukan() -> void:
	_set_screen(ZukanScreen.new())


# ---------------------------------------------------------------- カルテの 流れ
## カルテを 始める。from_phase / from_scene / guess は「つづきから」と テスト・撮影用（とちゅうから 入る）
func start_episode(ep_id: String, from_phase := "consult", from_scene := 0, guess := "") -> void:
	var ep := EpisodeDB.get_episode(ep_id)
	if ep.is_empty():
		show_episode_select()
		return
	unload_level()
	episode = ep
	scene_index = clampi(from_scene, 0, ep["scenes"].size() - 1)
	first_guess = guess
	_review = false
	skip_pass = false
	found_cards.clear()
	trip = {}
	last_pass = {}
	if from_phase == "hop":
		# とちゅうから みちの ちずへ（撮影・テスト用）：from_scene を おえた ところ。-1 は 入口（とおりみちを とばす）
		skip_pass = from_scene < 0
		hop_from = maxi(from_scene, -1)
		hop_to = EpisodeDB.next_scene(ep, hop_from, skip_pass)
		if hop_to < 0:
			from_phase = "exit"
	# 画面の 曲を 先に 決める。そうだんと 同じ 曲なので consult では 変わらない（同じ フレームに 2 回 変えると、
	# 消えて いく カルテの 曲が 止まる）。つづきから あとの はなしが 無くて みちの ちずへ 行く ときも この 曲。
	# 場面と カルテから 入る とき（テスト・撮影）は、その フェーズが 自分の 曲を 鳴らす
	if not from_phase in ["scene", "karte"]:
		Sfx.play_bgm("bgm_clinic")
	_enter(from_phase)


## 「つづきから」：さいごに おえた 場面の「あとの はなし」から 入る（おさらいに なる）。無ければ 次の 場面か 出口へ。
## からだの 入口（enter）は 通らない（ミクロごうは もう からだの 中に いる）
func resume_episode() -> void:
	var r := SaveData.resume()
	if r.is_empty():
		show_episode_select()
		return
	start_episode(r["ep"], "after", int(r["cleared"]) - 1, r.get("guess", ""))
	# しょくどうで とった バリアを もどす（start_episode が trip を 空に した あと。つぎの 場面は みちの ちずの ボタンの あと）
	if typeof(r.get("barrier")) in [TYPE_INT, TYPE_FLOAT]:
		trip["barrier"] = clampi(int(r["barrier"]), 0, 2)


## クリアずみの カルテの 紙と クイズだけ もういちど（クイズの ほしを 取りなおせる）。出口（exit）は 通らない
func review_karte(ep_id: String) -> void:
	if not SaveData.is_cleared(ep_id):
		show_episode_select()
		return
	unload_level()
	episode = EpisodeDB.get_episode(ep_id)
	scene_index = 0
	first_guess = ""
	_review = true
	_enter("karte")


## フェーズに 入る（切りかえは ここ 1 か所）。データが 無い フェーズは 自分で 次へ 進む。
## 画面の finished は 1 回だけ 受ける（同じ フレームに 2 回 押されても、場面を とばさない）。
## back は よそうから そうだんへ もどる とき（そうだんの さいごの ページを 出す）
func _enter(p: String, back := false) -> void:
	phase = p
	match p:
		"consult":
			var lines: Array = episode["consult"]
			var opening: bool = not SaveData.data["opening_seen"]
			if opening:
				lines = EpisodeDB.OPENING + lines
			if lines.is_empty():   # データの まちがい（validate() が 止める）。それでも 先へ 進める
				_enter("guess")
				return
			var t := TalkScreen.new()
			t.setup(lines, {"mood": "sick", "can_cancel": true, "start_page": lines.size() - 1 if back else 0, "last_label": "よそうする ▶" if episode.has("guess") else "しゅっぱつ！ ▶"})
			t.finished.connect(func():
				if opening:
					SaveData.data["opening_seen"] = true   # 読みおわってから 既読に（とちゅうで もどった 子には もう一度 出す）
					SaveData.save()
				_enter("guess"), CONNECT_ONE_SHOT)
			t.cancelled.connect(show_episode_select)
			_set_screen(t)
		"guess":
			if not episode.has("guess"):
				_enter("enter")
				return
			var g := GuessScreen.new()
			g.setup(episode)
			g.finished.connect(func(first: String):
				first_guess = first
				_enter("enter"), CONNECT_ONE_SHOT)
			g.cancelled.connect(func(): _enter("consult", true))   # もどる ＝ そうだんの さいごの ページへ
			_set_screen(g)
		"enter", "exit":
			# からだに はいる（よそうの あと）／からだから でる（さいごの あとの はなしの あと）。たびの 画面
			unload_level()
			var jr := JourneyScreen.new()
			jr.setup(episode, p)
			jr.finished.connect(func(): _enter("scene" if p == "enter" else "karte"), CONNECT_ONE_SHOT)
			if p == "enter":
				# 遊びなおし（クリアずみ）で とおりみちが ある 話：「とおりみちを とばす」→ みちの ちずで 入口から さいしょの 場面へ
				jr.skipped.connect(func():
					skip_pass = true
					_hop(-1, EpisodeDB.next_scene(episode, -1, true)), CONNECT_ONE_SHOT)
			_set_screen(jr)
		"scene":
			_fill_trip(scene_index)
			_start_level(EpisodeDB.scene_stage(episode, scene_index))
		"after":
			var a: Dictionary = episode["scenes"][scene_index].get("after", {})
			var after_lines := EpisodeDB.after_lines(episode, scene_index, first_guess)
			if after_lines.is_empty():   # あとの はなしが 無い 場面は すぐ 次へ
				_after_done()
				return
			unload_level()
			var last: bool = scene_index + 1 >= episode["scenes"].size()
			var t := TalkScreen.new()
			t.setup(after_lines, {"mood": "sick", "banner": a.get("banner", ""), "last_label": "つぎへ ▶" if last else "つぎへ いこう ▶"})
			t.finished.connect(_after_done, CONNECT_ONE_SHOT)
			_set_screen(t)
		"cards":
			# みつけた ものしりカード（場面の クリアの あと。あとの はなしの 前）。読まずに 進んで よい
			unload_level()
			var c := CardsFoundScreen.new()
			c.setup(_found_place, found_cards)
			found_cards.clear()
			c.finished.connect(func(): _enter("after"), CONNECT_ONE_SHOT)
			_set_screen(c)
			# ボタンの 画面なので 場面（ボス）の 曲の ままに しない。つぎの あとの はなしと 同じ 曲（同じなら 切れめ なく つづく）
			var m := Sfx.phase_music("after")
			if m != "":
				Sfx.play_bgm(m)
		"hop":
			# みちの ちず：おえた 場面（hop_from）から つぎの 場面（hop_to）へ。ボタンで 進む
			unload_level()
			found_cards.clear()
			var h := HopScreen.new()
			h.setup(episode, hop_from, hop_to)
			h.finished.connect(func():
				scene_index = hop_to
				_enter("scene"), CONNECT_ONE_SHOT)
			_set_screen(h)
		"karte":
			unload_level()
			var id: String = episode["id"]
			if not _review:
				SaveData.record_clear(id)   # カルテを とちゅうで やめても クリアは のこる
				SaveData.clear_resume(id)
			var k := KarteScreen.new()
			k.setup(episode, {"guess_hit": EpisodeDB.guess_is_hit(episode, first_guess), "review": _review})
			k.answered.connect(func(correct: bool): SaveData.record_quiz(id, correct))
			k.finished.connect(_on_karte_finished, CONNECT_ONE_SHOT)
			_set_screen(k)
		_:
			push_error("unknown phase: %s" % p)
			show_episode_select()
			return
	phase_changed.emit(p, scene_index)


## あとの はなしが おわった：みちの ちずを 見て つぎの 場面へ。さいごの 場面なら からだから でる（出口 → カルテ）
func _after_done() -> void:
	var next := EpisodeDB.next_scene(episode, scene_index, skip_pass)
	if next >= 0:
		_hop(scene_index, next)
	else:
		_enter("exit")


## だえきの しずく：口の とおりみちを 遊ばずに（とばした・つづきから）その あとの 場面に 来たら SKIP_SALIVA こ。
## ねんえきの バリア：「とおりみちを とばす」で しょくどうを 遊ばずに 来たら SKIP_BARRIER まい（つづきから・テストの とちゅうからは つけない）
func _fill_trip(i: int) -> void:
	if not trip.has("saliva"):
		for k in i:
			if EpisodeDB.gives_saliva(episode, k):
				trip["saliva"] = SKIP_SALIVA
				break
	if skip_pass and not trip.has("barrier"):
		for k in i:
			if EpisodeDB.gives_barrier(episode, k):
				trip["barrier"] = SKIP_BARRIER
				break


## みちの ちずを 出す（from ＝ おえた 場面。-1 は 入口）
func _hop(from: int, to: int) -> void:
	hop_from = from
	hop_to = to
	_enter("hop")


## カルテ画面を 閉じた：つぎの カルテへ（go_next）か、カルテえらびへ
func _on_karte_finished(go_next: bool) -> void:
	var id: String = episode["id"]
	episode_finished.emit(id, SaveData.stars(id))
	var next := EpisodeDB.next_id(id)
	if go_next and next != "":
		start_episode(next)
	elif go_next and EpisodeDB.SEASON_COMPLETE:
		show_ending()
	else:
		show_episode_select()


## 場所だけを 既定の ミッションで 開く（テスト・スクリーンショット用。子どもの 画面からは 来ない）
func start_stage(place_id: String) -> void:
	episode = {}
	phase = ""
	trip = {}   # 場所だけ（カルテで ない）：前の カルテで あつめた だえきを もちこまない
	found_cards.clear()
	_start_level(StageDB.get_stage(place_id))


## URL の「?…」から 確かめる 場所の id を 読む（?place=vessel。知らない 場所・書いて いない ときは ""）
func place_from_query(query: String) -> String:
	for part in query.trim_prefix("?").split("&", false):
		var kv := part.split("=")
		if kv.size() == 2 and kv[0] == "place" and StageDB.stage_ids().has(kv[1]):
			return kv[1]
	return ""


## ブラウザ版だけ：ページの URL に 書かれた 確かめる 場所（無ければ ""）
func web_place() -> String:
	if not OS.has_feature("web"):
		return ""
	return place_from_query(str(JavaScriptBridge.eval("location.search", true)))


## 確かめ用：本物の セーブを はなれて、場所だけを 開く（音の 大きさ などの 設定は 本物から 写す）
func start_place_check(place_id: String) -> void:
	if _real_save == "":
		_real_save = SaveData.path
		var settings: Dictionary = SaveData.data.get("settings", {}).duplicate(true)
		SaveData.use_path(PLACE_CHECK_SAVE)
		SaveData.reset()
		SaveData.data["settings"] = settings
	start_stage(place_id)


func _end_place_check() -> void:
	if _real_save != "":
		SaveData.use_path(_real_save)
		_real_save = ""


## stage ＝ 場所の 辞書（場所モード）か、EpisodeDB.scene_stage() の 辞書（場所の 写し ＋ 場面の 上書き）
func _start_level(stage: Dictionary) -> void:
	if not test_overrides.is_empty():
		stage = stage.duplicate(true)
		for k in test_overrides:
			stage[k] = test_overrides[k]
		if test_overrides.has("step"):
			stage["step"] = int(test_overrides["step"])
			if stage.has("ladder"):
				stage["rung"] = StageDB.ladder_row(stage, stage["step"])
	unload_level()
	_clear_screen()
	current_stage_id = stage["id"]
	level = LevelScene.instantiate()
	level.setup(stage)
	world.add_child(level)
	hud = HudScene.new()
	hud.theme = theme
	ui_layer.add_child(hud)
	hud.bind_level(level)
	_ensure_touch_controls()
	if SteerGuide.wanted(stage):
		# はじめての ひろい 場所：そうじゅうの てびき（やったら 消えて、もう 出ない）。
		# くだの 場所は くだの てびき（よこへ うごく・はやく すすむ の うち まだ やって いない ことだけ）
		var g := SteerGuide.new()
		g.setup(touch_controls.visible, stage)
		hud.add_child(g)
	Sfx.play_bgm(Sfx.stage_music(stage))   # 場所の "bgm"。ボスの いる 場面は bgm_boss
	stage_started.emit(current_stage_id)
	level.cleared.connect(_on_level_cleared)
	level.begin()


func unload_level() -> void:
	if level and is_instance_valid(level):
		level.queue_free()
	level = null
	if hud and is_instance_valid(hud):
		hud.queue_free()
	hud = null
	if touch_controls and is_instance_valid(touch_controls):
		touch_controls.visible = false
	get_tree().paused = false


func _ensure_touch_controls() -> void:
	if touch_controls == null or not is_instance_valid(touch_controls):
		touch_controls = TouchControlsScene.new()
		add_overlay(touch_controls)
	touch_controls.visible = touch_controls.should_show()
	touch_controls.load_art()


## ポーズの「この ばめんを やりなおす」：いまの 場面だけ 最初から（そうだんへは もどらない）
func retry_stage() -> void:
	if episode.is_empty():
		start_stage(current_stage_id)
	else:
		_enter("scene")


func _on_level_cleared(place_id: String, no_damage: bool) -> void:
	stage_finished.emit(place_id, 0)
	if episode.is_empty():
		show_episode_select()   # 場所モード（テスト・撮影）
		return
	var id: String = episode["id"]
	SaveData.record_scene(id, scene_index, no_damage)          # ハートの 印は 場面ごと・回を またいで たまる
	_record_pass()
	# バリアを うけとった 場面（い（胃））を おえた：つぎの 場面へは もって いかない
	if level != null and is_instance_valid(level) and level.barrier_from_trip and trip.has("barrier"):
		trip["barrier"] = 0
	# ここまでは「つづきから」で もどれる。つづきの 記録は 1 つだけ なので、クリアずみの 話を
	# 遊びなおして いる ときは、ほかの 話（まだ とちゅう）の つづきを 上書きしない
	var r := SaveData.resume()
	if r.is_empty() or r["ep"] == id or not SaveData.is_cleared(id):
		SaveData.set_resume(id, scene_index + 1, first_guess, int(trip.get("barrier", -1)))
	SaveData.mark_card(place_id, "summary")                    # 場所の「まとめ」は クリアで ずかんに 入る
	# この 場面で はじめて みつけた カード（場所の カード "stage" は はじめて クリアした ときに みつかる。Level.finish()）。
	# ふつうの 場面は「みつけた ものしりカード」の 画面へ。とおりみちと、新しい カードが 無い ときは すぐ あとの はなしへ
	if found_cards.is_empty() or EpisodeDB.is_pass(episode, scene_index):
		found_cards.clear()
		_enter("after")
	else:
		_found_place = place_id
		_enter("cards")


## とおる 遊びの けっか（Level.pass_result）：いちばん よい けっかと ease を のこし、みちの ちずの スタンプに わたす。
## 口の だえきは この 話の しょくどうへ もって いく
func _record_pass() -> void:
	if level == null or not is_instance_valid(level) or level.pass_result.is_empty():
		return
	var r: Dictionary = level.pass_result
	var got := SaveData.record_pass(episode["id"], scene_index, r)
	last_pass = {"scene": scene_index, "result": r, "new": got["new"], "better": got["better"]}
	if r.get("kind") == "saliva" and level.saliva_run != null:
		trip["saliva"] = level.saliva_run.keep()
	# しょくどう（つぶの ある コース）：とった バリアを つぎの 場面へ（けっかの tier − 1 まい）
	if r.get("kind") == "wave" and level.peristalsis != null and level.peristalsis.beads != null:
		trip["barrier"] = clampi(int(r.get("tier", 1)) - 1, 0, 2)


func show_ending() -> void:
	unload_level()
	Sfx.play_bgm("bgm_title")
	var t := TitleScreen.new()
	t.ending_mode = true
	_set_screen(t)


# ---------------------------------------------------------------- ものしりカード
## ゲームの とちゅうで カードを みつけた（Level が 呼ぶ）。はじめてなら ずかんに 入れて（まだ 開いて いない しるし つき）、
## 音と HUD の 小さい しらせ（絵と だいめい。本文は 出さない）。ゲームは 止めない。はじめて みつけたら true
func find_card(stage_id: String, key: String, quiet := false) -> bool:
	var card := StageDB.card(stage_id, key)
	if card.is_empty() or not SaveData.find_card(stage_id, key):
		return false
	if not found_cards.has(key):
		found_cards.append(key)
	_found_place = stage_id
	# 音は しらせが 見えた ときに 鳴らす（hud.gd の _chip_fade_in。置く ところが 無くて まって いる あいだは 鳴らさない：
	# 音だけ 鳴って 何も 出ない、を 作らない）。quiet：クリアの 曲と いっしょに 鳴らさない（場所の カード）
	if hud != null and is_instance_valid(hud):
		hud.show_card_chip(card, key, stage_id, not quiet)
	elif not quiet:
		Sfx.play("card_found")
	card_found.emit(stage_id, key)
	return true


## ものしりカードを 大きく 出す（ゲームは 一時停止）。閉じたら on_close を 呼ぶ。
## Level が 動いて いる あいだには 呼ばない（ゲームを 止めない きまり。テストが 見る）。いまは 撮影（shot.gd）だけが 使う
func show_card(card: Dictionary, on_close: Callable = Callable(), image_kind := "", stage_id := "") -> void:
	if card.is_empty():
		if on_close.is_valid():
			on_close.call()
		return
	var p := CardPopup.new()
	p.setup(card, image_kind, stage_id)
	add_overlay(p)
	_popup_open = true
	get_tree().paused = true
	p.closed.connect(func():
		_popup_open = false
		get_tree().paused = false
		if on_close.is_valid():
			on_close.call()
	)
	if testing:
		# テスト時は少し待ってから自動で閉じる
		await get_tree().create_timer(0.05, true).timeout
		if is_instance_valid(p):
			p.close()


func is_popup_open() -> bool:
	return _popup_open


func toggle_pause() -> void:
	if level == null or _popup_open or level.finished:
		return
	var existing := overlay_layer.get_node_or_null("PauseMenu")
	if existing:
		var prev = existing.get("prev")
		existing.queue_free()
		get_tree().paused = false
		if prev != null and is_instance_valid(prev) and prev is Control:
			(prev as Control).grab_focus()
		return
	var pm := PauseMenu.new()
	pm.name = "PauseMenu"
	add_overlay(pm)
	get_tree().paused = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and level != null and not level.finished:
		toggle_pause()
		get_viewport().set_input_as_handled()


## HUD のメッセージ（ドクター・ピコ）
## hold > 0 は 物語の ひとこと（出てから hold 秒は とっさの ひとことに 上書きされない）。Level.say_story() が 使う
func say(text: String, seconds := 4.0, hold := 0.0) -> void:
	if hud and is_instance_valid(hud) and hud.say(text, seconds, hold):
		said.emit(text)


## おまけの ひとこと（チェックポイント など）：ほかの 文が 出ている あいだは 出さない（ヒントと 同じ きまり）
func say_soft(text: String, seconds := 4.0) -> void:
	if not hud_busy():
		say(text, seconds)


## タッチ操作が いま 有効か（設定が auto のときは タッチ画面の有無で決まる）
func touch_effective() -> bool:
	var s: String = SaveData.setting("touch", "auto")
	return s == "on" or (s == "auto" and DisplayServer.is_touchscreen_available())


func hud_busy() -> bool:
	return hud != null and is_instance_valid(hud) and hud.is_busy()
