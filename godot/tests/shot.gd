extends Node
const Autopilot := preload("res://tests/autopilot.gd")
## スクリーンショット撮影（ソフトウェアレンダリング用）
##   xvfb-run godot --rendering-driver opengl3 --path godot res://tests/shot.tscn -- --stage=mouth --out=/tmp/x.png
## --frames=N で待つフレーム数。--play=秒 で自動操縦してから撮る。--touch で タッチそうさの 見た目。
## --stage= に 書ける もの（「,」で ならべると 1 回の 起動で 何枚も 撮る。その ときの --out= は フォルダ。
## ファイル名は「:」「+」を「_」に した もの）：
##   title / zukan（い（胃）の カードは まだ 開いて いない しるし つき。+fresh はじめて、+all 1〜3 話 クリア、+bottom いちばん 下へ） / card / card:<場所 id>:<カードの キー>（card:mouth:mushiba。「みつけた ものしりカード」の
##                     画面から その カードを 開いた ところ） / pause / model:<キャラクター id>
##   chip:<場所 id>:<カードの キー>   場所だけで 遊んで いる とき（＋ --play=秒）に その カードを みつけた しらせ
##                     （HUD の ひだりの 小さい ふだ。ピコの はじめの ひとことも 出て いる。+touch で タッチの ボタンと いっしょに）
##   cards:<場所 id>[:n] 「みつけた ものしりカード」の 画面（場面の クリアの あと）。n ＝ 何まい（無ければ その 場所の 全部 ＋ stage。
##                     cards:intestine が いちばん 多い 5 まい）
##   select_new        カルテえらび（はじめて：ep01 だけ 開いて いる）
##   select            カルテえらび（ep01 クリアずみ・ep02 が 開いた 状態）
##   select_gap        カルテえらび（ep01 を ハートを へらして クリア・クイズは せいかい：ほし 2 つ。ep02 が 開いた）
##   resume            カルテえらび（クリアずみの ep02 を 遊びなおして 場面 1 まで おえた 状態：ボタンが いちばん 多い）
##   select3           カルテえらび（ep01・ep02 クリアずみ、ep03 を えらんだ 状態：いちばん 長い ひとこと）
##   resume3           カルテえらび（ep03 を 場面 1 まで おえた つづき：いちばん 長い ひとこと ＋ つづきから）
##   opening           はじめての そうだん（OPENING の ページ）
##   consult:ep03      そうだん
##   guess:ep03        よそう
##   guess_wrong:ep01  はずれを 1 回 えらんだ あと
##   guess_go:ep01     go の えらびを 押した あと（しゅっぱつの 箱）。+hit で「あたり」の えらびを 押す
##   enter:ep02        からだに はいる たびの 画面（よそうの あと）。+t0／+t50／+t100 で 動きの 進みぐあい（％。無ければ おわり）
##   exit:ep02         からだから でる たびの 画面（カルテの 前。とおった みち つき）。しるしは enter と 同じ
##                     enter:ep02+cleared で クリアずみ（遊びなおし）：「とおりみちを とばす」の ボタンが 出る
##   hop:ep02:0        みちの ちず：場面 0 を おえた あと（つぎの 場面へ）。hop:ep02:-1 は「とおりみちを とばす」を
##                     えらんだ とき（入口 → さいしょの ふつうの 場面）。+t0／+t50／+t100 で ミクロごうの 動き。
##                     +as_kenta などで ほかの 患者の 地図に して 見る。+tier1〜3 で おえた 場面の けっか（スタンプ）を セーブに 入れて から
##   guide:mouth       はじめての そうじゅうの てびき（場所だけ。+touch で タッチの 絵）。くだの 場所（guide:vessel・guide:esophagus・
##                     guide:intestine）は くだの てびき。+slide で「よこへ うごく」を もう やった 子（「はやく すすむ」の 行だけ）
##   bodymaps          4 人の からだの地図を ならべる（絵が 無い 人は コードで 描く 仮の 地図）
##   after:ep03:0      場面 0 の あとの はなし
##   karte:ep03[:n]    カルテ画面の 段 0（n ＝ 1 紙／2 クイズ／3 ほし／4 ぜんぶ かいけつ（いまの さいごの カルテ）。+allclear で ほかの 話も クリアずみ。
##                     クイズの 押せない あいだ（1 秒）は karte:ep01:2 を --frames=2 で）
##   review:ep02[:n]   クリアずみの カルテの 読みかえし（紙から。n ＝ 1 クイズ／2 ほし）
##   zukan_karte:ep02  ずかんで カルテを 開いた ところ
##   zukan_card:mouth:mushiba  ずかんで ものしりカードを 開いた ところ（1〜3 話 クリア・カードは ぜんぶ 見た）
##   clear:ep01:0      場面 0 を クリアした しゅんかん（ミッションを ぜんぶ おえた ことに して Level.finish()。つぎの 画面へは 行かない。
##                     --frames= で 何コマ あとを 撮るか。＋ --play=秒 で 自動操縦してから。+t30 で おいわいの ほしを 30 ％ の 所で 止める）
##   ep03:1            3 話の 2 つめの 場面（＋ --play=秒。ep03:0 は くちの とおりみち、ep03:1 は しょくどうの とおりみち）
##   <場所 id>         場所だけを 既定の ミッションで（＋ --play=秒）
## 1 枚ごとの しるし（「+」で つなぐ。例：after:ep03:0+hit+p1、karte:ep02:3+wrong+hurt、guess:ep01+touch）：
##   +p<N>   はなしの N ページ目（0 から）      +hit    さいしょの よそうが あたり だった 子
##   +cleared その 話を クリアずみに する（遊びなおし）
##   +wrong  クイズで はずれを えらぶ            +hurt   ハートが へった 場面が ある（とおりみちで ない 2 つめ。1 つしか ない 話は 1 つめ）
##   +touch  タッチそうさ（--touch と 同じ）
##   +tubeguide  くだの てびきを まだ 見て いない（ふだんの 撮影は 見た ことに する）。+slide と いっしょなら「よこ」だけ おえた
##   +t<N>   たびの 画面の 動きを N ％ の 所で 止める（+t0 はじめ、+t50 とちゅう、+t100 おわり）
##   +diff2／+diff3  カルテえらびの むずかしさの ふだを 2／3 で 出す
##   +upright たての 窓の しらせを 出す　　+wideagain しらせを 出して から よこに もどした あと
##   +reset  title で：「きろくを けす」の かくにん画面を 開く
##   +hover／+hold  フォーカスの ある ボタンに マウスを のせる／押した まま に して 撮る（ボタンの 見た目）
##   +nobanner  おいわいの かざり（result_banner）を 無い ことに して 撮る（絵が 無い ときの 形。T.art_off）
##   +noportrait 患者の 全身と 顔の 絵を 無い ことに して 撮る（コードの 人。かいけつの 段 karte:ep01+noportrait）
##   +hearts<N>／+mdone／+paused  場面・場所で：のこりの ハートを N こ／さいしょの ミッションを おえた ことに／ポーズ（mouth+hearts1+mdone）
##   +tier<N>  hop: おえた 場面の スタンプ（上の hop の 説明）。clear:（しょくどう）：なみのりの けっかを その 段に して おえる
##             （clear:ep02:1+tier3 ＝ 左上の よみだしが「バリア 2まい」の スタンプ）。karte:／review:：とおりみちの 場面の
##             けっかを セーブに 入れる（紙の「とおった みち」の しるし）
##   +tpulse<N>／+theld  タッチの ボタンの ようす（下の _touch_flags）：おくすりの ふくらみ N ％／さわって いる ようす。
##             +tpulse は、そうじゅうの てびきが 出て いれば（guide:mouth+touch+tpulse100）その「うつ」の 行も 光らせ、てびきを うすく しない
##   +noart    UI 順 3 の 絵（タッチ・はなしの 見出し・カルテの 見出しの しるし・とおる 遊びの スタンプ）を 無い ことに して 撮る（T.art_off）
## セーブは user://save_shot.json を 使う（本物の セーブを さわらない）。

var _frames := 60
var _play := 0.0
var _rects := false


func _ready() -> void:
	var stages := "mouth"
	var out := "/tmp/shot.png"
	var touch := false
	for a in OS.get_cmdline_user_args():
		if a == "--touch":
			touch = true
		if a.begins_with("--stage="):
			stages = a.substr(8)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--frames="):
			_frames = int(a.substr(9))
		elif a.begins_with("--play="):
			_play = float(a.substr(7))
		elif a == "--rects":
			_rects = true
	Game.testing = true
	var main = load("res://src/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	SaveData.use_path("user://save_shot.json")
	var list := stages.split(",", false)
	var to_dir := list.size() > 1 or out.ends_with("/")
	if to_dir:
		DirAccess.make_dir_recursive_absolute(out)
	var code := 0
	for item in list:
		var flags := item.split("+")
		var stage := flags[0]
		flags.remove_at(0)
		_reset(touch or flags.has("touch"))
		T_UI.art_off.assign(["result_banner"] if flags.has("nobanner") else [])
		if flags.has("noart"):
			T_UI.art_off.append_array(UI3_ART)
		if flags.has("noportrait"):
			for who in ["hana", "papa", "kenta", "jiji"]:
				for mood in ["happy", "sick", "normal"]:
					T_UI.art_off.append("%s_fullbody_%s" % [who, mood])
					T_UI.art_off.append("%s_face_%s" % [who, mood])
		if not await _setup(stage, flags):
			code = 1
			continue
		for i in _frames:
			await get_tree().process_frame
		if flags.has("hold") or flags.has("hover"):
			await _mouse_on_focus(flags.has("hold"))
		if flags.has("upright") or flags.has("wideagain"):
			await _upright_flags(flags.has("wideagain"))
		var touch_forced := await _touch_flags(flags)
		var img := get_viewport().get_texture().get_image()
		var file := out.path_join(item.replace(":", "_").replace("+", "_") + ".png") if to_dir else out
		img.save_png(file)
		print("saved ", file, " ", img.get_size())
		if _rects:
			_save_rects(file.get_basename() + ".rects.txt")
		if touch_forced:
			_touch_flags_end()
		await _close_overlays()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveData.path))
	get_tree().quit(code)


## タッチの ボタンの ようすを 決めて 撮る（+touch と いっしょに。場面の うごきは その コマで 止める）：
##   +tpulse<N>  おくすりの ボタンの「いま うてるよ」の ふくらみを N ％ に（+tpulse0 ちぢんだ とき、+tpulse100 いちばん 大きい）
##   +theld      スティック・おくすり・ダッシュを さわって いる ようす（つまみは 右上）
func _touch_flags(flags: PackedStringArray) -> bool:
	var tc = Game.touch_controls
	var pulse := -1.0
	for f in flags:
		if f.begins_with("tpulse") and f.substr(6).is_valid_int():
			pulse = clampf(float(f.substr(6)) / 100.0, 0.0, 1.0)
	if tc == null or not is_instance_valid(tc) or not tc.visible or (pulse < 0.0 and not flags.has("theld")):
		return false
	if Game.level != null and is_instance_valid(Game.level):
		Game.level.set_physics_process(false)
		Game.level.set_process(false)           # Level._process の _touch_buttons が まいコマ offer_shot・pulse_on を 決めなおす
	tc.set_process(false)
	tc.offer_shot = true
	tc.offer_dash = true
	tc.shot_alpha = 1.0
	if pulse >= 0.0:
		tc.pulse_on = true
		tc.pulse = pulse
		# そうじゅうの てびきの「うつ」の 行も 光る（本物も 同じ とき：てきが まえに いて まだ うって いない）
		var g = Game.hud.get_node_or_null("SteerGuide") if Game.hud != null and is_instance_valid(Game.hud) else null
		if g != null and g.get("fire") == true:
			g.set_process(false)
			g.fire_lit = true
			g._glow_t = asin(pulse) / 6.0
			g.modulate.a = 1.0
			for r in g._wide_rows.values():
				(r["icon"] as Control).queue_redraw()
	if flags.has("theld"):
		tc._stick_touch = 97
		tc._stick_center = tc._stick_home()
		tc._knob = Vector2(52, -44)
		tc._action_touch = 98
		tc._dash_touch = 99
	tc.queue_redraw()
	for i in 3:
		await get_tree().process_frame
	return true


func _touch_flags_end() -> void:
	var tc = Game.touch_controls
	tc._stick_touch = -1
	tc._action_touch = -1
	tc._dash_touch = -1
	tc._knob = Vector2.ZERO
	tc.pulse_on = false
	tc.pulse = 0.0
	tc.set_process(true)
	tc.queue_redraw()
	if Game.level != null and is_instance_valid(Game.level):
		Game.level.set_process(true)
		Game.level.set_physics_process(true)
	var g = Game.hud.get_node_or_null("SteerGuide") if Game.hud != null and is_instance_valid(Game.hud) else null
	if g != null:
		g.set_process(true)


func _reset(touch: bool) -> void:
	Game.testing = true
	if Game.rotate_notice != null:
		Game.rotate_notice.force = -1
		Game.rotate_notice.refresh()
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "on" if touch else "off")
	SaveData.data["opening_seen"] = true
	SaveData.data["steer_guide_seen"] = true   # てびきは guide: の とき だけ 出す
	SaveData.data["tube_skills"] = SaveData.TUBE_SKILLS.duplicate()   # くだの てびきも


## +upright：たての 窓の しらせ（「よこに してね」）を 出して 撮る（窓が 本当に たてなら しるしが 無くても 出る）。
## +wideagain：しらせを 出して、よこに もどした あとを 撮る（もとの 画面・フォーカス・ポーズに もどったか）
func _upright_flags(back: bool) -> void:
	Game.rotate_notice.force = 1
	Game.rotate_notice.refresh()
	for i in 30:
		await get_tree().process_frame
	if back:
		Game.rotate_notice.force = 0
		Game.rotate_notice.refresh()
		for i in 30:
			await get_tree().process_frame


## +hover／+hold：フォーカスの ある ボタンの 上に マウスを 置く（+hold は 押した まま。ボタンの 見た目を 見る）
func _mouse_on_focus(hold: bool) -> void:
	var c := get_viewport().gui_get_focus_owner()
	if c == null:
		return
	var p := c.get_global_rect().get_center()
	var mm := InputEventMouseMotion.new()
	mm.position = p
	mm.global_position = p
	Input.parse_input_event(mm)
	if hold:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = true
		mb.position = p
		mb.global_position = p
		Input.parse_input_event(mb)
	for i in 6:
		await get_tree().process_frame


## --rects：見えて いる ボタン・パネルの 四角を 書き出す（絵を 入れる 前と 後で 大きさが 動かないかを くらべる。tools/compare_rects.py）
func _save_rects(path: String) -> void:
	var lines: PackedStringArray = []
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_front()
		var kids := n.get_children()
		kids.reverse()
		for k in kids:
			stack.push_front(k)
		if not (n is Button or n is PanelContainer or n is Panel):
			continue
		var c := n as Control
		if not c.is_visible_in_tree():
			continue
		var r := c.get_global_rect()
		var label: String = (c as Button).text.replace("\n", " ").replace(T_WJ, "") if c is Button else ""
		lines.append("%s\t%s\t%.1f\t%.1f\t%.1f\t%.1f" % [c.get_class(), label, r.position.x, r.position.y, r.size.x, r.size.y])
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")


## UI 順 3 の 絵（+noart で 無い ことに する。smoke.gd の UI3_ART と 同じ 名前）
const UI3_ART: Array[String] = ["touch_stick_base", "touch_stick_knob", "touch_button_medicine", "touch_button_dash", "talk_banner",
	"karte_icon_what", "karte_icon_why", "karte_icon_next", "stamp_pass_wave_1", "stamp_pass_wave_2", "stamp_pass_wave_3",
	"stamp_pass_drop_1", "stamp_pass_drop_2", "stamp_pass_drop_3"]
const T_WJ := "\u2060"
const T_UI := preload("res://src/ui/ui_theme.gd")
const SelectScreen := preload("res://src/ui/episode_select.gd")


## カード・ポーズを とじる（次の 1 枚に のこさない）
func _close_overlays() -> void:
	if Game.overlay_layer.get_node_or_null("PauseMenu") != null:
		Game.toggle_pause()
	for c in Game.overlay_layer.get_children():
		if c.has_method("close"):
			c.close()
	for i in 20:
		await get_tree().process_frame


## さいしょの「あたり」の えらび（無ければ ""）
func _hit_place(ep_id: String) -> String:
	for c in EpisodeDB.get_episode(ep_id).get("guess", {}).get("choices", []):
		if c.get("hit", false):
			return c["place"]
	return ""


## stage の 画面を 出す。出せたら true
func _setup(stage: String, flags: PackedStringArray) -> bool:
	_clear_model()
	if flags.has("tubeguide"):
		# くだの てびきを まだ 見て いない 子（+slide で「よこ」は おえた 子）。ep02:1+tubeguide など
		SaveData.data["tube_skills"] = ["slide"] if flags.has("slide") else []
	# 「mode:epNN:番号」（consult:ep03、after:ep03:0）か「epNN:場面の 番号」（ep03:1）
	var parts := stage.split(":")
	var mode := parts[0]
	var is_scene := EpisodeDB.ids().has(mode)
	var ep_id := mode if is_scene else (parts[1] if parts.size() > 1 else "ep01")
	var num := int(parts[1 if is_scene else 2]) if parts.size() > (1 if is_scene else 2) else 0
	if flags.has("cleared") and EpisodeDB.ids().has(ep_id):
		SaveData.record_clear(ep_id)
	if not mode in ["model", "card", "guide", "chip", "cards", "zukan_card"] and not EpisodeDB.ids().has(ep_id):
		push_error("unknown episode: %s" % ep_id)
		return false
	var page := 0
	for f in flags:
		if f.begins_with("p") and f.substr(1).is_valid_int():
			page = int(f.substr(1))
	var guess := _hit_place(ep_id) if flags.has("hit") else ""
	# +diff2／+diff3：カルテえらびの むずかしさの ふだを その 数で（いまの 話は みんな 1。あとの 話の ため）
	SelectScreen.difficulty_override = 2 if flags.has("diff2") else (3 if flags.has("diff3") else 0)
	var progress := 100
	for f in flags:
		if f.begins_with("t") and f.substr(1).is_valid_int():
			progress = int(f.substr(1))
	if stage == "title":
		Game.show_title()
		if flags.has("reset"):
			# +reset：「きろくを けす」を 押した あとの かくにん画面
			await get_tree().process_frame
			Game.screen()._confirm_reset()
	elif stage == "select_new":
		Game.show_episode_select()
	elif stage == "select":
		SaveData.record_scene("ep01", 0, true)
		SaveData.record_clear("ep01")
		Game.show_episode_select()
	elif stage == "select_gap":
		# ep01 を ハートを へらして クリア・クイズは せいかい（ほし 1 つめと 3 つめ：★☆★ だった 形）、ep02 が 開いた
		SaveData.record_scene("ep01", 0, false)
		SaveData.record_clear("ep01")
		SaveData.record_quiz("ep01", true)
		Game.show_episode_select()
	elif stage == "resume":
		SaveData.record_clear("ep01")
		SaveData.record_clear("ep02")
		SaveData.set_resume("ep02", 1, "stomach")
		Game.show_episode_select()
	elif stage == "select3" or stage == "resume3":
		SaveData.record_clear("ep01")
		SaveData.record_clear("ep02")
		if stage == "resume3":
			SaveData.set_resume("ep03", 2, "intestine")
		Game.show_episode_select()
	elif stage == "opening":
		SaveData.data["opening_seen"] = false
		Game.start_episode("ep01")
	elif mode == "consult":
		Game.start_episode(ep_id)
		await _press(page)
	elif mode == "guess" or mode == "guess_wrong" or mode == "guess_go":
		Game.start_episode(ep_id, "guess")
		if mode != "guess":
			await _wait_unlocked()
			# guess_go+hit は「あたり」の えらび（3 話の しょうちょう：あたりだが、先に い（胃）を 見に 行く）
			for c in EpisodeDB.get_episode(ep_id)["guess"]["choices"]:
				if c.get("go", false) == (mode == "guess_go") and (guess == "" or c["place"] == guess):
					Game.screen().choose(c["place"])
					break
	elif mode == "enter" or mode == "exit":
		Game.start_episode(ep_id, mode, 0 if mode == "enter" else EpisodeDB.scene_count(ep_id) - 1, guess)
		await get_tree().process_frame
		Game.screen().freeze_at(progress / 100.0)
	elif mode == "hop":
		var who := ""
		for f in flags:
			if f.begins_with("as_"):
				who = f.substr(3)
		# +tier1／+tier2／+tier3：おえた 場面の とおる 遊びの けっかを セーブに 入れて おく（スタンプが 出る）
		for f in flags:
			if f.begins_with("tier") and num >= 0:
				var place: String = EpisodeDB.get_episode(ep_id)["scenes"][num]["place"]
				var tier := int(f.substr(4))
				var kind := "saliva" if place == "mouth" else "wave"
				# しょくどう（wave）の value は 点（tier ＝ バリア ＋ 1：0・1・2 まいの 点の 例）。口（saliva）は ひろった しずく
				SaveData.record_pass(ep_id, num, {"kind": kind, "tier": tier, "value": ([20, 45, 82] if kind == "wave" else [0, 1, 3])[tier - 1]})
		Game.start_episode(ep_id, "hop", num, guess)
		if who != "":
			# ほかの 患者の 地図で 見る（+as_kenta など。まだ その 患者の 話が 無くても 地図の 形を 見られる）
			var e: Dictionary = EpisodeDB.get_episode(ep_id).duplicate(true)
			e["patient"] = who
			var h = load("res://src/ui/hop.gd").new()
			h.setup(e, Game.hop_from, Game.hop_to)
			Game._set_screen(h)
		await get_tree().process_frame
		if Game.screen() != null and Game.screen().has_method("freeze_at"):
			Game.screen().freeze_at(progress / 100.0)
	elif mode == "guide":
		SaveData.data["steer_guide_seen"] = false
		# くだの てびき：+slide で「よこへ うごく」は もう やった 子（しょくどうの あとの しょうちょう など）
		SaveData.data["tube_skills"] = ["slide"] if flags.has("slide") else []
		Game.start_stage(parts[1] if parts.size() > 1 else "mouth")
		var w := 0
		while (Game.level == null or not Game.level.started) and w < 600:
			await get_tree().process_frame
			w += 1
	elif mode == "after":
		Game.start_episode(ep_id, "after", num, guess)
		await _press(page)
	elif mode == "karte" or mode == "review":
		if flags.has("allclear"):
			# +allclear：ほかの 話も クリアずみ（さいごの カルテの「ぜんぶ かいけつ」の 段で はなまるが ならぶ）
			for id in EpisodeDB.ids():
				if id != ep_id:
					SaveData.record_clear(id)
					SaveData.record_quiz(id, true)
		# +tier1〜3：とおりみちの 場面の けっかを セーブに 入れて おく（紙の「とおった みち」の 名前に スタンプの しるし）
		for f in flags:
			if f.begins_with("tier"):
				var sc_list: Array = EpisodeDB.get_episode(ep_id)["scenes"]
				for si in sc_list.size():
					if sc_list[si].get("pass", false):
						var kd := "saliva" if sc_list[si]["place"] == "mouth" else "wave"
						var tr := int(f.substr(4))
						SaveData.record_pass(ep_id, si, {"kind": kd, "tier": tr, "value": ([20, 45, 82] if kd == "wave" else [0, 1, 3])[tr - 1]})
		var hs := SaveData.heart_scenes(ep_id)
		for k in hs.size():
			SaveData.record_scene(ep_id, hs[k], not (flags.has("hurt") and k == mini(1, hs.size() - 1)))
		if mode == "review":
			SaveData.record_clear(ep_id)
			Game.review_karte(ep_id)
		else:
			Game.start_episode(ep_id, "karte", 0, guess)
		for n in num:
			await _wait_unlocked()
			var k := Game.screen()
			if k.step == 2:
				# クイズ：正解（+wrong なら はずれ）を えらぶ
				var pick: int = k.quiz_answer if not flags.has("wrong") else (k.quiz_answer + 1) % k.quiz_buttons.size()
				k.quiz_buttons[pick].pressed.emit()
			else:
				await _press(1)
	elif stage == "zukan" or mode == "zukan_karte" or mode == "zukan_card":
		# +fresh：はじめての セーブ（何も みつけて いない）。+all：1〜3 話を クリアして、その 場所の カードを ぜんぶ 見た。
		# +bottom：さいごの ボタンに フォーカス（いちばん 下まで スクロール）
		if mode == "zukan_card":
			flags.append("all")
		var eps: Array = [] if flags.has("fresh") else (["ep01", "ep02", "ep03"] if mode == "zukan_karte" or flags.has("all") else ["ep01", "ep02"])
		for id in eps:
			SaveData.record_clear(id)
			SaveData.mark_card(id, "karte")
		var sids: Array = [] if flags.has("fresh") else (EpisodeDB.used_places() if flags.has("all") else ["mouth", "esophagus", "stomach"])
		for sid in sids:
			var ks: Array = StageDB.get_stage(sid)["cards"].keys()
			if flags.has("all"):
				ks.append("summary")
			for key in ks:
				if sid == "stomach" and not flags.has("all"):
					SaveData.find_card(sid, key)   # い（胃）は みつけたが まだ 開いて いない（ピンクの まる）
				else:
					SaveData.mark_card(sid, key)
		Game.show_zukan()
		if flags.has("bottom"):
			await get_tree().process_frame
			var zp: Array = Game.screen().pills
			if not zp.is_empty():
				zp[zp.size() - 1].grab_focus()
		if mode == "zukan_card":
			# ずかんで ものしりカードを 開いた ところ（zukan_card:mouth:mushiba。カードの うしろの 幕を 見る）
			await get_tree().process_frame
			var zsid: String = parts[1] if parts.size() > 1 else "mouth"
			var zkey: String = parts[2] if parts.size() > 2 else "mushiba"
			Game.screen()._open(StageDB.get_stage(zsid)["cards"][zkey], zkey, zsid)
			await get_tree().create_timer(0.9, true).timeout
		if mode == "zukan_karte":
			await get_tree().process_frame
			Game.screen().karte_buttons[ep_id].pressed.emit()
			await get_tree().create_timer(0.9, true).timeout   # 「わかった！」が 押せる ように なる まで
	elif stage == "bodymaps":
		_show_bodymaps()
	elif stage == "uiart_filters":
		_show_filters()
	elif stage.begins_with("model:"):
		# キャラクターモデルを 大きく 1 体だけ映す（Blender の作り直し確認用）
		_show_model(stage.substr(6))
	elif stage == "card" or stage.begins_with("card:"):
		# card:mouth:mushiba のように 場所と カードの キーを 書くと その カード（キャラクターの 3D の 絵つき）。
		# カードは「みつけた ものしりカード」の 画面から 開く（ゲームの とちゅうには 出さない）
		var cp := (stage + ":stomach:stage").split(":") if stage == "card" else stage.split(":")
		var scr = load("res://src/ui/cards_found.gd").new()
		scr.setup(cp[1], [cp[2]])
		Game._set_screen(scr)
		await _wait_unlocked()
		scr.open(0)
		await get_tree().create_timer(0.9, true).timeout   # 「わかった！」が 押せる ように なる まで
	elif mode == "cards":
		var keys: Array = StageDB.get_stage(parts[1])["cards"].keys().filter(func(k): return k != "stage")
		keys.append("stage")
		if parts.size() > 2:
			keys = keys.slice(0, int(parts[2]))
		var scr = load("res://src/ui/cards_found.gd").new()
		scr.setup(parts[1], keys)
		Game._set_screen(scr)
	elif mode == "chip":
		Game.start_stage(parts[1])
		var waited := 0
		while (Game.level == null or not Game.level.started) and waited < 600:
			await get_tree().process_frame
			waited += 1
		if _play > 0.0 and Game.level:
			var t := 0.0
			while t < _play and Game.level and not Game.level.finished:
				await get_tree().physics_frame
				t += get_physics_process_delta_time()
				Autopilot.drive(Game.level, get_tree())
		if Game.level == null or Game.hud == null:
			push_error("chip: 場所が もう おわった（--play を みじかく）")
			return false
		var ck: String = parts[2] if parts.size() > 2 else "stage"
		SaveData.data["cards_seen"].erase(SaveData.card_key(parts[1], ck))   # とちゅうで もう みつけて いても もう一度
		Game.find_card(parts[1], ck)
		Game.hud._chip_timer = 1.0e9   # ソフトウェア描画は おそく、待つ あいだに 2.5 秒 すぎて 消える ので とめておく
		Game.hud._chip_wait = -1.0e9   # 置く ところが 無くて まって いる しらせも すてない（6 秒で 消える）
		for i in 3:   # ふきだしが よけて しらせが 出る まで（1 コマ）
			await get_tree().process_frame
		if Game.hud != null and Game.hud.chip_waiting():
			push_error("chip: しらせを 置く ところが 無い（かくれて まって いる。絵には うつらない）")
		if Game.level != null:
			Game.level._card_cd = 1.0e9    # 撮る までに ほかの カードを みつけて 入れかわらない ように
	elif mode == "clear":
		# clear:ep01:0 ＝ 場面を クリアした しゅんかん（ミッションを ぜんぶ おえて Level.finish()）。
		# つぎの 画面へ 行かない ように cleared の つなぎを はずして から（撮る までに 0.2 秒 すぎても のこる）
		Game.start_episode(ep_id, "scene", num)
		var waited := 0
		while (Game.level == null or not Game.level.started) and waited < 600:
			await get_tree().process_frame
			waited += 1
		if _play > 0.0 and Game.level:
			var t := 0.0
			while t < _play and Game.level and not Game.level.finished:
				await get_tree().physics_frame
				t += get_physics_process_delta_time()
				Autopilot.drive(Game.level, get_tree())
		var lv = Game.level
		for c in lv.cleared.get_connections():
			lv.cleared.disconnect(c["callable"])
		for m in lv.missions:
			m.current = m.count
			m.done = true
		lv.missions_changed.emit()
		# +tier1〜3：しょくどうの なみのりの けっかを その 段に して から おえる（左上の よみだしの スタンプ。tier ＝ バリア ＋ 1）
		for f in flags:
			if f.begins_with("tier") and lv.get("peristalsis") != null and lv.peristalsis.beads != null:
				var want := clampi(int(f.substr(4)), 1, 3) - 1
				var pe = lv.peristalsis
				pe.barriers = want
				if want > 0 and pe.marks.size() >= want:
					pe.points = maxi(pe.points, int(pe.marks[want - 1]) + 2)
				elif want == 0 and not pe.marks.is_empty():
					pe.points = mini(pe.points, int(pe.marks[0]) - 3)
		lv.finish()
		# +t<N>：おいわいの ほしを N ％ の 所で 止める（HUD の _process を 止める。ソフトウェア描画は おそくて ほしが すぐ おわる）
		for f in flags:
			if f.begins_with("t") and f.substr(1).is_valid_int() and Game.hud != null:
				await get_tree().process_frame
				Game.hud._sparkle_t = Game.hud.SPARKLE_SEC * progress / 100.0
				Game.hud.set_process(false)
				Game.hud._sparkles.queue_redraw()
	elif stage == "pause":
		# 場面 2 の とちゅうで ポーズ（おえた 場面が あるので「つづきから できるよ」が 出る）
		SaveData.set_resume("ep02", 1, "stomach")
		Game.start_episode("ep02", "scene", 1)
		for i in 30:
			await get_tree().process_frame
		Game.toggle_pause()
	else:
		if is_scene:
			Game.start_episode(ep_id, "scene", num)
		else:
			Game.start_stage(stage)
		var waited := 0
		while (Game.level == null or not Game.level.started) and waited < 600:
			await get_tree().process_frame
			waited += 1
		if _play > 0.0 and Game.level:
			var t := 0.0
			while t < _play and Game.level and not Game.level.finished:
				await get_tree().physics_frame
				t += get_physics_process_delta_time()
				var lvl = Game.level
				Autopilot.drive(lvl, get_tree())
		await _hud_flags(flags)
	return true


## 場面・場所の HUD の しるし：+hearts<N>（のこりの ハートを N こに）、+mdone（さいしょの ミッションを おえた ことに）、
## +paused（ポーズ）。ハートと ミッションの しるしの 絵を 見る（mouth+hearts1+mdone など）
func _hud_flags(flags: PackedStringArray) -> void:
	var lv = Game.level
	if lv == null:
		return
	for f in flags:
		if f.begins_with("hearts") and f.substr(6).is_valid_int() and lv.player != null:
			lv.player.hearts = int(f.substr(6))
			lv.player.hearts_changed.emit(lv.player.hearts)
	if flags.has("mdone") and not lv.missions.is_empty():
		var m = lv.missions[0]
		m.current = m.count
		m.done = true
		lv.missions_changed.emit()
	if flags.has("paused"):
		await get_tree().process_frame
		Game.toggle_pause()


## 画面の 押しすぎ よけ（flow_screen.gd の lock）が とける まで 待つ
func _wait_unlocked() -> void:
	for i in 600:
		await get_tree().process_frame
		var scr := Game.screen()
		if scr != null and scr.has_method("locked") and not scr.locked():
			return


## フォーカス中の ボタンを n 回 押す（はなしの ページ送り・カルテの 段送り）
func _press(n: int) -> void:
	for i in n:
		await _wait_unlocked()
		var fo := get_viewport().gui_get_focus_owner()
		if fo is BaseButton:
			fo.pressed.emit()


## uiart_filters：UI 順 2 の 絵を ゲームの 大きさで、上の 段は 線形だけ、下の 段は mipmaps つきの 線形で ならべる（.import の えらびの 確認）
func _show_filters() -> void:
	var c := ColorRect.new()
	c.color = Color(1.0, 0.98, 0.95)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var items := [["star_full", 25.2], ["star_empty", 25.2], ["star_full", 42.0], ["heart_full", 48.0], ["heart_empty", 48.0],
		["mission_dot_todo", 24.0], ["mission_dot_done", 24.0], ["icon_pause", 40.0], ["stamp_pattern_a", 36.0], ["stamp_pattern_c", 36.0],
		["guess_marker_pink", 72.0], ["icon_lock", 76.0], ["karte_clip", 40.0], ["stamp_kansei", 96.0]]
	for row in 2:
		var x := 20.0
		var bg := ColorRect.new()
		bg.color = Color(0.85, 0.25, 0.3) if row == 0 else Color(0.85, 0.25, 0.3)
		bg.position = Vector2(0, 60 + row * 200)
		bg.size = Vector2(1280, 40)
		c.add_child(bg)
		var l := Label.new()
		l.text = "LINEAR" if row == 0 else "LINEAR_WITH_MIPMAPS"
		l.position = Vector2(20, 20 + row * 200)
		l.add_theme_color_override("font_color", Color.BLACK)
		c.add_child(l)
		for it in items:
			var tex = load("res://assets/ui/%s.png" % it[0])
			var h: float = it[1]
			var w: float = h * tex.get_width() / tex.get_height()
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_SCALE
			tr.position = Vector2(x, 60 + row * 200)
			tr.size = Vector2(w, h)
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if row == 0 else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			c.add_child(tr)
			x += w + 12.0
	Game._set_screen(c)


func _show_bodymaps() -> void:
	var BodyMap := load("res://src/ui/body_map.gd")
	var c := ColorRect.new()
	c.color = Color(0.93, 0.95, 1.0)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var i := 0
	for who in ["hana", "kenta", "papa", "jiji"]:
		var m = BodyMap.new()
		m.setup(who, Vector2(300, 640))
		m.position = Vector2(20 + i * 315, 50)
		c.add_child(m)
		var l := Label.new()
		l.text = EpisodeDB.PATIENTS[who]["name"]
		l.position = Vector2(20 + i * 315 + 100, 8)
		l.add_theme_font_size_override("font_size", 28)
		c.add_child(l)
		i += 1
	Game._set_screen(c)


## 「,」で 何枚も 撮る とき、前の model: の 1 体（と その 空・光）を 消す（のこすと 次の 1 枚に 重なって うつる）
func _clear_model() -> void:
	var old := Game.world.get_node_or_null("ShotModel")
	if old != null:
		Game.world.remove_child(old)
		old.queue_free()


func _show_model(name: String) -> void:
	var root := Node3D.new()
	root.name = "ShotModel"
	Game.world.add_child(root)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.93, 0.95, 1.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.9, 0.9, 0.95)
	e.ambient_light_energy = 0.8
	we.environment = e
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 0.9
	root.add_child(sun)
	var model := ModelLib.character(name, 0.7)
	ModelLib.fit(model, 1.0)
	model.rotation.y = deg_to_rad(35)
	root.add_child(model)
	var floor_mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.6
	cm.bottom_radius = 1.6
	cm.height = 0.05
	floor_mi.mesh = cm
	floor_mi.position = Vector3(0, -1.05, 0)
	floor_mi.material_override = ModelLib.flat_material(Color(0.85, 0.88, 0.95))
	root.add_child(floor_mi)
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 0.9, -3.4)
	cam.look_at_from_position(cam.position, Vector3(0, 0, 0), Vector3.UP)
	cam.fov = 40
	root.add_child(cam)
	cam.current = true
