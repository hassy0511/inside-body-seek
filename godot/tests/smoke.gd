extends Node
## 自動テスト（ヘッドレス）。
##   godot --headless --fixed-fps 60 --path godot res://tests/smoke.tscn [-- --episode=ep03 | --stage=mouth] [--debug]
## 1. src/ の 全スクリプトを 読みこむ
## 2. データを 調べる（EpisodeDB.validate ＋ 文が 箱に 入るか ＋ spawn の ルール）
## 3. セーブを 調べる（v1 からの 移行・こわれた ファイル・ほし・つづき）
## 4. 全カルテを カルテえらび → そうだん → よそう → からだに はいる → 場面（とおりみちも）→ みちの ちず → … → からだから でる → カルテ まで 通す
##    （画面は フォーカス中の ボタンを 押す ＝「いつも フォーカスが ある」ことも 見る。場面は 自動操縦）。
##    とおりみちは てき・あぶない もの なし、ゴールは はじめから 開く、かかった 時間（シミュレーションの 秒）を ログに 書く
## 5. タイトル、よそうの「もどる」、あたりの よそう、つづきから（場面の やりなおし・ポーズから やめる）、クイズの やりなおし、ずかん、
##    本物の 入力（矢印・決定・もどる の アクション）で 4 つの 画面を 動かす
## 6. 全部の 場所を 既定の ミッションで 自動操縦（カルテで まだ 使わない 場所も ここで 守る）
## 7. そうじゅう：ひろい 場所（口・心ぞう）で ← を 1 びょう 押すと 船と カメラが まわる・↑ で まえへ・↓ で うしろへ。
##    はじめての そうじゅうの てびきが 出て、まわる・すすむ を やると 消える（キーボード・タッチ）
## ほかに：みちの きまり（とちゅうの 場所を とばした 話は validate で 止まる）、遊びなおしの「とおりみちを とばす」、
##   v2 の セーブ（とおりみちを 入れる 前）の 読みかえ、音楽（ゲームが 呼ぶ 曲の ファイルが ある・ループの 設定・フェーズと 場所の 曲）
## ものしりカード：場面の とちゅうで ゲームが 止まらない・カードが ひらかない（4・6 の あいだ ずっと 見る）。みつけた しらせが HUD の
##   部品に 重ならない。「みつけた ものしりカード」の 画面は ふつうの 場面で 新しい カードが あった ときだけ 出る。
##   その 画面の 形・矢印・タイルを 開いて もどる・そこで やめた ときの つづきから・古い セーブ（_check_cards_screen）
## --episode= は 4 を その 話だけ、--stage= は 6 を その 場所だけ 回す（5 は 全部 回す ときだけ）。
## セーブは user://save_test.json を 使う（本物の セーブを さわらない）。

const MAX_SCENE_SECONDS := 420.0
## とおりみち（とおるだけの 場面）の 長さ（自動操縦の シミュレーションの 秒）。上限は 子どもが 40 秒で ぬける ように。
## 下限は「何も 見ずに おわる」ほど みじかく しない ため（くちは まっすぐ 走って 6.3 秒。子どもの 時間は まだ はかって いない）
const MAX_PASS_SECONDS := 40.0
const MIN_PASS_SECONDS := 5.0
## 7. の そうじゅうを 見る 場所（arena と rooms から 1 つずつ）
const STEER_PLACES := ["mouth", "heart"]
## ↓ を 押しつづけても へやの 外へ 出ないかを 見る 場所（作りなおした ひろい 場所と、くだの 場所。
## ちの くだ・はなは はじめが ひらいて いる：player.gd の TUBE_START_GUARD が おちない ように する）
const BACK_PLACES := ["mouth", "stomach", "intestine", "vessel", "nose"]
## くだの 場所で ←→ を ちょんと おしても 船の はなが 道の まえに もどるかを 見る 場所（_check_tube_heading）
const TUBE_STEER_PLACES := ["esophagus", "intestine", "vessel", "nose"]
const MAX_UI_SECONDS := 30.0
## 物語の ひとことは 出てから 2 秒 上書きされない（level.gd の say_story）。その 間を フレームで 数える（少し 短めに 見る）
const HOLD_FRAMES := 110
const Autopilot := preload("res://tests/autopilot.gd")
const SelectScreen := preload("res://src/ui/episode_select.gd")
const TalkScreen := preload("res://src/ui/talk.gd")
const GuessScreen := preload("res://src/ui/guess.gd")
const KarteScreen := preload("res://src/ui/karte.gd")
const JourneyScreen := preload("res://src/ui/journey.gd")
const HopScreen := preload("res://src/ui/hop.gd")
const SteerGuide := preload("res://src/ui/steer_guide.gd")
const HudScreen := preload("res://src/ui/hud.gd")
const TitleScreen := preload("res://src/ui/title.gd")
const ZukanScreen := preload("res://src/ui/zukan.gd")
const CardsScreen := preload("res://src/ui/cards_found.gd")
const CardPopup := preload("res://src/ui/card.gd")
const KarteSheet := preload("res://src/ui/karte_sheet.gd")
const T := preload("res://src/ui/ui_theme.gd")

var _failures: Array[String] = []
var _log: Array[String] = []
var _only_place := ""
var _only_ep := ""
var _debug := false
var _finished := false
var _ep_done := false
var _phases: Array[String] = []
var _phases_at_end: Array[String] = []
var _scene_clears := 0
var _said: Array = []          # いまの 場面で HUD に 出た 文：[物理フレーム, 文]
var _text_seen: Dictionary = {}
var _hop_log: Array[String] = []
var _saliva_seen: Dictionary = {}   # みちの ちずの だん・スタンプ（まとめに 出す）
var _pass_times: Dictionary = {}   # "ep02 scene 0 (mouth)" -> 秒
var _found_now: Array[String] = []   # いまの 場面で みつけた カード（Game.card_found）
var _cards_pending := false          # 場面が おわった：つぎは「みつけた ものしりカード」の 画面の はず
var _cards_want: Array[String] = []  # その 画面に ならぶ はずの カード
var _cards_screens := 0
var _blink_seen := {}                # クリアの あと 船が 消えた 場面（1 回だけ 書く）
var _celebrations := {}              # "ep01 scene 0" -> クリアからの コマ（見たら -1。場面ごとに 1 回）
var _card_stop_seen := {}            # 同じ 場面の ゲームが 止まった しらせを 1 回だけ 書く
var _chips_checked := {}             # 重なりを 見た しらせ（Control の id）
var _chips_seen := 0
var _only_pack := ""                 # --pack=<名前>[:<しらべ>]：その まとまり だけ


func _ready() -> void:
	Game.testing = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--stage="):
			_only_place = a.substr(8)
		if a.begins_with("--episode="):
			_only_ep = a.substr(10)
		if a == "--debug":
			_debug = true
		if a.begins_with("--pack="):
			_only_pack = a.substr(7)
	var args_ok := true
	if _only_place != "" and not StageDB.stage_ids().has(_only_place):
		args_ok = false
		_fail("--stage=%s: そんな 場所は ない（%s）" % [_only_place, ", ".join(PackedStringArray(StageDB.stage_ids()))])
	if _only_ep != "" and not EpisodeDB.ids().has(_only_ep):
		args_ok = false
		_fail("--episode=%s: そんな カルテは ない（%s）" % [_only_ep, ", ".join(PackedStringArray(EpisodeDB.ids()))])
	SaveData.use_path("user://save_test.json")
	# 前の 走りの セーブを 引きつがない（CI は いつも まっさら）。とちゅうで 止められた 走りが のこした pass_ease で、
	# つぎの 走りの はじめの しらべ（_check_ladder：やさしく した だんを 読む）が 2 つ 落ちた
	SaveData.reset()
	# 画面を いちばん せまい 形（1280×720）に する。ヘッドレスの 窓は 64×64 で、そのままだと
	# 「expand」の 設定で 1280×1280 に 広がり、たての はみ出しが 見えない
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var main = load("res://src/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	if get_viewport().get_visible_rect().size != Vector2(1280, 720):
		_fail("テストの 画面が 1280×720 で ない（%s）" % get_viewport().get_visible_rect().size)
	# 書き出した 版（ブラウザ版）は、この 設定が 無いと 行の 折りかたの データを 持たない：空白でしか 折れず、
	# テスト（エディタは データ入り）と ちがう 行で 折れて、はかった 箱から 文が はみ出す
	if not bool(ProjectSettings.get_setting("internationalization/locale/include_text_server_data", false)):
		_fail("project.godot の internationalization/locale/include_text_server_data が true で ない（ブラウザ版の 折りかえしが テストと ちがって しまう）")
	_check_scripts()
	_check_data()
	_check_ladder()
	_check_spawn_rules()
	_check_split_sun()
	_check_journey_rules()
	_check_route_rules()
	await _check_sheets()
	_check_portraits()
	await _check_ui_art()
	_check_music()
	_check_sfx_files()
	_check_save()
	await _check_words_match_play()
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	Game.phase_changed.connect(func(p: String, i: int): _phases.append("%s%s" % [p, str(i) if p in ["scene", "after"] else (str(Game.hop_from) if p == "hop" else "")]))
	# episode_finished の しゅんかんの フェーズ列を 写す（「つぎの カルテへ」は すぐ 次の 話の consult を 出すので）
	Game.episode_finished.connect(func(_id, _stars):
		_ep_done = true
		_phases_at_end = _phases.duplicate())
	Game.stage_started.connect(func(_sid): _said.clear())
	Game.stage_started.connect(_check_episode_guide)
	Game.card_found.connect(func(_sid, key): _found_now.append(key))
	Game.phase_changed.connect(_check_cards_phase)
	Game.phase_changed.connect(_check_phase_music)
	Game.said.connect(_on_said)
	Game.stage_finished.connect(func(sid: String, _stars):
		_scene_clears += 1
		_finished = true
		# ふつうの 場面で 新しい カードを みつけたら、つぎは「みつけた ものしりカード」（とおりみち・新しい カード なしは 出ない）
		_cards_pending = not Game.episode.is_empty() and not EpisodeDB.is_pass(Game.episode, Game.scene_index) and not _found_now.is_empty()
		_cards_want = _found_now.duplicate()
		_found_now.clear()
		if not Game.episode.is_empty():
			_info("  scene %d (%s) done" % [Game.scene_index, sid])
			_check_says())
	if args_ok and _only_place == "" and _only_ep == "":
		await _check_music_changes()
		SaveData.reset()
		SaveData.set_setting("volume", 0.0)
	# --pack=<名前>：おわりの しらべの まとまり 1 つ だけ（いまは eso_game。_run_only_pack）
	if args_ok and _only_pack != "":
		await _run_only_pack(_only_pack)
		args_ok = false
	# データに まちがいが あっても 先へ 進む（まちがった データでも 子どもが 詰まらない ことを 見る）
	if args_ok:
		if _only_place == "":
			for id in EpisodeDB.ids():
				if _only_ep == "" or id == _only_ep:
					await _run_episode(id)
			await _check_flow_look()
			await _check_reward_pages()
			await _check_before_play()
		if _only_place == "" and _only_ep == "":
			await _check_skip()
			await _check_title()
			await _check_title_escape()
			await _check_back()
			await _check_hit()
			await _check_resume()
			await _check_zukan()
			await _check_keys()
			await _check_cards_screen()
			await _check_place_door()
		if _only_ep == "":
			for id in StageDB.stage_ids():
				if _only_place == "" or id == _only_place:
					await _run_place(id)
			for id in STEER_PLACES:
				if _only_place == "" or id == _only_place:
					await _check_steering(id)
			for id in TUBE_STEER_PLACES:
				if _only_place == "" or id == _only_place:
					await _check_tube_heading(id)
			if _only_place == "" or _only_place == "mouth":
				await _check_sign_fade()
				await _check_no_floor_back()
				await _check_lip_stay()
				await _check_mouth_plug()
				await _check_mouth_pass()
				await _check_trip()
			if _only_place == "" or _only_place == "esophagus":
				await _check_esophagus()
				_check_eso_fair()
				await _check_eso_play()
				await _check_eso_door()
				await _check_eso_saliva()
				await _check_eso_heart()
				await _check_eso_ease()
				await _check_eso_middle()
				await _check_eso_styles()
				await _check_eso_ease_kind()
				await _check_eso_bubble_fade()
			if _only_place == "" or _only_place == "stomach":
				await _check_pools()
				await _check_pool_once()
				await _check_wall_glide()
				await _check_restart_heading()
				await _check_arrow()
				await _check_arrow_pools()
				await _check_cam_wall()
				await _check_static_friends()
				await _check_friend_solid()
				await _check_orbit_spacing()
				await _check_card_pictures()
			if _only_place == "" or _only_place == "intestine":
				await _check_items()
			if _only_place == "" or _only_place == "vessel":
				await _check_vessel_cells()
				_check_hint_unless()
				await _check_tube_guide()
				await _check_vessel_catch_hint()
				await _check_tube_end()
			if _only_place == "" or _only_place == "lungs":
				await _check_intro_lines("lungs")
				_check_glb_faces()
				await _check_attack_facing()
				_check_virus_sizes()
				await _check_virus_play()
				await _check_boss_lid()
				await _check_boss_arrow()
				await _check_boss_arrow_clear()
				await _check_boss_fight()
				await _check_boss_reach()
				await _check_boss_bounce()
			if _only_place == "" or _only_place == "brain":
				await _check_overview_back()
				await _check_neuron_stand()
				await _check_neuron_lit()
				await _check_neuron_touch()
				await _check_intro_lines("brain")
				await _check_neuron_solid()
				await _check_neuron_overview_hud()
				if _only_place == "brain":
					_check_glb_faces()
			for id in BACK_PLACES:
				if _only_place == "" or id == _only_place:
					await _check_back_hold(id)
			await _check_first_minute()
			await _check_fair_play()
			await _check_tooth_pack()
			await _check_chip_wait()
			await _check_one_input_pack()
			await _check_touch_pack()
			await _check_fight_rewards()
			await _check_finale_and_clear()
			await _check_pack_g()
			await _check_gut_finale_pack()
			await _check_eso_game_pack()
			await _check_stomach_first_pack()
		await _check_hud_leaves_picture()
	_remove_test_saves()
	for h in _hop_log:
		_info("hop " + h)
	for k in _pass_times.keys():
		_info("pass scene %s: %.1fs (sim)" % [k, _pass_times[k]])
	_info("card chips checked: %d, cards screens: %d" % [_chips_seen, _cards_screens])
	print("")
	print("==================== SMOKE SUMMARY ====================")
	for l in _log:
		print(l)
	if _failures.is_empty():
		print("RESULT: OK")
	else:
		for f in _failures:
			print("FAIL: " + f)
		print("RESULT: %d FAILURE(S)" % _failures.size())
	get_tree().quit(1 if _failures.size() > 0 else 0)


func _fail(msg: String) -> void:
	_failures.append(msg)
	printerr("[SMOKE FAIL] " + msg)


func _info(msg: String) -> void:
	_log.append(msg)
	print("[smoke] " + msg)


## テストが 作った セーブ（save_test*.json）を 消す
func _remove_test_saves() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for f in d.get_files():
		if f.begins_with("save_test"):
			d.remove(f)


# ---------------------------------------------------------------- 1. スクリプト
func _check_scripts() -> void:
	var count := 0
	for path in _list_scripts("res://src"):
		var s = load(path)
		if s == null or not (s is GDScript):
			_fail("script failed to load: " + path)
		else:
			count += 1
	_info("scripts loaded: %d" % count)


func _list_scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		var p := dir.path_join(f)
		if d.current_is_dir():
			out.append_array(_list_scripts(p))
		elif f.ends_with(".gd"):
			out.append(p)
		f = d.get_next()
	return out


# ---------------------------------------------------------------- 音楽
## ゲームが 呼ぶ 曲の 名前を 全部 あつめて、ファイルが ある・ループの 設定が 合う ことを 見る
## （場所の "bgm"・ボス・フェーズの 曲と ジングル・src の 中に 文字で 書いた play_bgm("…")／Sfx.play("jingle_…")）
func _check_music() -> void:
	var loops := {"bgm_boss": "boss", "bgm_title": "title"}
	var shorts := {"clear": "scene clear"}
	for st in StageDB.STAGES:
		if String(st.get("bgm", "")) == "":
			_fail("music: 場所 %s に \"bgm\" が ない" % st["id"])
		loops[Sfx.stage_music(st)] = "stage " + st["id"]
	for ep_id in EpisodeDB.ids():
		var ep := EpisodeDB.get_episode(ep_id)
		for i in ep["scenes"].size():
			loops[Sfx.stage_music(EpisodeDB.scene_stage(ep, i))] = "%s scene %d" % [ep_id, i]
	for ph in Sfx.PHASE_MUSIC:
		loops[Sfx.PHASE_MUSIC[ph]] = "phase " + ph
	for ph in Sfx.PHASE_JINGLE:
		shorts[Sfx.PHASE_JINGLE[ph]] = "phase " + ph
	var re := RegEx.create_from_string("(?:play_bgm|Sfx\\.play|play_short)\\(\"((?:bgm_|jingle_)\\w+|clear)\"")
	for path in _list_scripts("res://src"):
		for m in re.search_all(FileAccess.get_file_as_string(path)):
			var n := m.get_string(1)
			if n.begins_with("bgm_"):
				loops[n] = path.get_file()
			else:
				shorts[n] = path.get_file()
	for n in loops:
		var path := Sfx.path_of(n)
		if not path.ends_with(".ogg"):
			_fail("music: %s（%s）の ファイル %s%s.ogg が ない" % [n, loops[n], Sfx.DIR, n])
			continue
		var s = load(path)
		if not (s is AudioStreamOggVorbis) or not s.loop:
			_fail("music: %s が ループに なって いない（.import の loop=true）" % path)
	for n in shorts:
		var path := Sfx.path_of(n)
		if path == "":
			_fail("music: 短い 曲 %s（%s）の ファイルが ない" % [n, shorts[n]])
			continue
		var s = load(path)
		if (s is AudioStreamOggVorbis and s.loop) or (s is AudioStreamWAV and s.loop_mode != AudioStreamWAV.LOOP_DISABLED):
			_fail("music: 短い 曲 %s が ループする" % path)
	# 古い BGM（.wav）は もう 使わない
	for f in DirAccess.get_files_at(Sfx.DIR):
		if f.begins_with("bgm_") and f.ends_with(".wav"):
			_fail("music: 古い %s が のこって いる" % f)
	# しらない フェーズは 曲を 変えない（エラーも 出さない）
	Sfx.play_bgm("bgm_title")
	Sfx.on_phase("no_such_phase", 0)
	if Sfx.bgm_name() != "bgm_title":
		_fail("music: しらない フェーズで 曲が 変わった（%s）" % Sfx.bgm_name())
	_info("music: loops %d, short pieces %d" % [loops.size(), shorts.size()])


# ---------------------------------------------------------------- 効果音
## src の 中で Sfx.play("…") と journey.gd の _sound_once("…") に 文字で 書いた 効果音の 名前を 全部 あつめ
## （"a" if x else "b" の 両方も）、どれにも assets/audio/<名前>.wav が ある（44.1 kHz・モノラル・ループしない）ことを 見る。
## 逆に、どこからも 鳴らさない 効果音の ファイルも 失敗に する（作りかたと きまりは docs/audio.md、tools/sfx/）
func _check_sfx_files() -> void:
	var played := {}
	var call_re := RegEx.create_from_string("(?:Sfx\\.play|_sound_once)\\(((?:\"\\w+\"(?: if [^\"\\n]* else )?)+)")
	var lit := RegEx.create_from_string("\"(\\w+)\"")
	for path in _list_scripts("res://src"):
		var no := 0
		for line in FileAccess.get_file_as_string(path).split("\n"):
			no += 1
			if line.strip_edges().begins_with("#"):
				continue
			for m in call_re.search_all(line):
				for l in lit.search_all(m.get_string(1)):
					var n := l.get_string(1)
					if n.begins_with("jingle_") or n.begins_with("bgm_") or n == "clear":
						continue
					if not played.has(n):
						played[n] = "%s:%d" % [path.get_file(), no]
	for n: String in played:
		var wav: String = Sfx.DIR + n + ".wav"
		if not ResourceLoader.exists(wav):
			_fail("sfx: %s（%s で 鳴らす）の ファイル %s が ない" % [n, played[n], wav])
			continue
		var s = load(wav)
		if not (s is AudioStreamWAV):
			_fail("sfx: %s が WAV で ない" % wav)
		elif s.loop_mode != AudioStreamWAV.LOOP_DISABLED or s.stereo or s.mix_rate != 44100:
			_fail("sfx: %s が ループする・ステレオ・44.1 kHz で ない（loop %d, stereo %s, %d Hz）" % [wav, s.loop_mode, s.stereo, s.mix_rate])
	for f in DirAccess.get_files_at(Sfx.DIR):
		if f.ends_with(".wav") and f != "clear.wav" and not played.has(f.get_basename()):
			_fail("sfx: %s を どこからも 鳴らさない" % f)
	if played.size() < 20:
		_fail("sfx: 鳴らす 効果音の 名前が %d こ しか 見つからない（さがしかたが こわれた？）" % played.size())
	_info("sfx: %d names played (files checked above)" % played.size())


## フェーズの 曲（sfx.gd の PHASE_MUSIC を 写さず、ここに 書く。表が まちがっても 気づく ように）
const PHASE_WANT := {
	"consult": "bgm_clinic", "guess": "bgm_clinic", "enter": "bgm_clinic",
	"exit": "bgm_clinic", "after": "bgm_clinic", "karte": "bgm_karte",
}


## フェーズに 入った ときの 曲（Sfx.on_phase の あと）。名前だけで なく、その ファイルが 本当に 鳴って いるかも 見る。
## 場面は 場所の 曲（ボスの いる 場面は bgm_boss）。みちの ちず（hop）は 鳴って いる 曲の まま（タイトルの 曲では ない）
func _check_phase_music(p: String, i: int) -> void:
	var where := "%s %s%d" % [Game.episode.get("id", "?"), p, i]
	var want: String = PHASE_WANT.get(p, "")
	if p == "scene" and not Game.episode.is_empty():
		var st := EpisodeDB.scene_stage(Game.episode, i)
		want = "bgm_boss" if _has_boss(st) else String(st.get("bgm", ""))
		if want == "":
			_fail("music: %s の 場所 %s に \"bgm\" が ない" % [where, st.get("id", "?")])
			return
	if p == "hop" and Sfx.bgm_name() in ["", "bgm_title"]:
		_fail("music: %s（みちの ちず）で 曲が「%s」" % [where, Sfx.bgm_name()])
	if want == "" and p != "hop":
		return
	if want != "" and Sfx.bgm_name() != want:
		_fail("music: %s で 曲が %s（%s の はず）" % [where, Sfx.bgm_name(), want])
	_check_playing(want if want != "" else Sfx.bgm_name(), where)


## いまの 音楽の プレーヤーが name の ファイルを 鳴らして いる こと
func _check_playing(name: String, where: String) -> void:
	var m: AudioStreamPlayer = Sfx._music[Sfx._cur]
	var path := Sfx.path_of(name)
	if path == "" or not m.playing or m.stream == null or m.stream.resource_path != path or Sfx._target[Sfx._cur] < 1.0:
		_fail("music: %s で %s が 鳴って いない（%s %s）" % [where, name, m.stream.resource_path if m.stream != null else "なし", "playing" if m.playing else "stopped"])


static func _has_boss(stage: Dictionary) -> bool:
	for m in stage.get("missions", []):
		if m is Dictionary and m.get("type", "") == "boss":
			return true
	return false


## 曲の 切りかえ：消えて いく 曲を また 呼ぶ・カルテから つぎの カルテへ・つづきから みちの ちずへ
func _check_music_changes() -> void:
	var frames := func(n: int):
		for k in n:
			await get_tree().process_frame
	# A → B → A（クロスフェードの とちゅう）：A は 止めて はじめから では なく、消えかけの 位置から もどる
	Sfx.play_bgm("bgm_title")
	await frames.call(40)
	Sfx.play_bgm("bgm_clinic")
	await frames.call(5)
	var a: AudioStreamPlayer = Sfx._music[1 - Sfx._cur]
	var ga: float = Sfx._gain[1 - Sfx._cur]
	Sfx.play_bgm("bgm_title")
	if Sfx._music[Sfx._cur] != a or not a.playing or Sfx._gain[Sfx._cur] != ga or ga <= 0.0:
		_fail("music: A→B→A で 消えかけの A が はじめから に なった（gain %.2f → %.2f）" % [ga, Sfx._gain[Sfx._cur]])
	await frames.call(40)
	_check_playing("bgm_title", "A→B→A")
	# 止めて すぐ 同じ 曲：消えかけの 曲が もどる
	Sfx.stop_bgm()
	await frames.call(5)
	var b: AudioStreamPlayer = Sfx._music[Sfx._cur]
	Sfx.play_bgm("bgm_title")
	if Sfx._music[Sfx._cur] != b or Sfx._gain[Sfx._cur] <= 0.0:
		_fail("music: stop_bgm の あと 同じ 曲で はじめから に なった")
	await frames.call(40)
	# カルテ →「つぎの カルテへ」：カルテの 曲は 止まらず 消えて いく（同じ フレームに 2 回 変えない）
	var ids := EpisodeDB.ids()
	if ids.size() >= 2:
		Game.start_episode(ids[0], "karte")
		await frames.call(40)
		_check_playing("bgm_karte", "karte")
		Game.start_episode(ids[1])
		var out: AudioStreamPlayer = Sfx._music[1 - Sfx._cur]
		if out.stream == null or out.stream.resource_path != Sfx.path_of("bgm_karte") or not out.playing or Sfx._gain[1 - Sfx._cur] < 0.99:
			_fail("music: つぎの カルテへ で カルテの 曲が 止まった（%s）" % (out.stream.resource_path if out.stream != null else "なし"))
		_check_playing("bgm_clinic", "%s consult" % ids[1])
		await frames.call(40)
	# つづきから：あとの はなしが 無い 場面の あとは すぐ みちの ちず。タイトルの 曲に しない
	var n := 0
	for ep in EpisodeDB.EPISODES:
		for i in ep["scenes"].size() - 1:
			if EpisodeDB.after_lines(ep, i, "").is_empty():
				Sfx.play_bgm("bgm_title")    # タイトルや カルテえらびから 入る
				await frames.call(40)
				Game.start_episode(ep["id"], "after", i)
				await frames.call(3)
				n += 1
				if Game.phase != "hop":
					_fail("music: つづきから %s after%d が みちの ちずに ならない（%s）" % [ep["id"], i, Game.phase])
				# 曲の 名前・鳴って いるかは _check_phase_music（hop）が 見る
	_info("music: changes ok, resume to hop %d" % n)
	Game.show_episode_select()
	await frames.call(2)


# ---------------------------------------------------------------- 2. データ
func _check_data() -> void:
	for b in EpisodeDB.validate():
		_fail("data: " + b)
	if Level.SPAWN_LOCKED != EpisodeDB.SPAWN_LOCKED:
		_fail("data: Level.SPAWN_LOCKED と EpisodeDB.SPAWN_LOCKED が ちがう")
	# 文が 箱に 入るか（本物の フォントで はかる）。画面に 出ない えらびの 返事も ここで 見る
	for l in EpisodeDB.OPENING:
		if not TalkScreen.text_fits(l["text"]):
			_fail("OPENING: はなしの 文が ふきだしに 入らない：%s" % l["text"])
	for ep in EpisodeDB.EPISODES:
		var id: String = ep["id"]
		var pages: Array = ep["consult"].duplicate()
		for sc in ep["scenes"]:
			pages += sc.get("after", {}).get("lines", []) + sc.get("after", {}).get("lines_hit", [])
		for l in pages:
			if not TalkScreen.text_fits(l["text"]):
				_fail("%s: はなしの 文が ふきだしに 入らない：%s" % [id, l["text"]])
		if ep.has("guess"):
			for t in [ep["guess"]["q"]] + ep["guess"]["choices"].map(func(c): return c["say"]):
				if not GuessScreen.say_fits(t):
					_fail("%s: よそうの 文が ふきだしに 入らない（%d 行）：%s" % [id, GuessScreen.lines_of(t, GuessScreen.SAY_SIZE, GuessScreen.SAY_WIDTH), t])
			if not GuessScreen.depart_fits(GuessScreen.depart_line(ep)):
				_fail("%s: しゅっぱつの 箱の 文が 入らない" % id)
		# たびの 画面（入口・出口）：ピコの ひとことが ふきだしに 入る。地図の 下の ひとことも 文の きまりを 守る。
		# 道は 入口の 点から さいしょの 場所へ（exit は 出口の 点から さいごの 場所へ）
		for mode in ["enter", "exit"]:
			var jd: Dictionary = EpisodeDB.journey(ep, mode)
			if not JourneyScreen.say_fits(jd["say"]):
				_fail("%s: %s.say が たびの 画面の ふきだしに 入らない（%d 行）：%s" % [id, mode, JourneyScreen.lines_of(jd["say"], JourneyScreen.SAY_SIZE, JourneyScreen.SAY_WIDTH), jd["say"]])
			var want_place: String = ep["scenes"][0 if mode == "enter" else ep["scenes"].size() - 1]["place"]
			var inside: PackedVector2Array = jd["inside"]
			if jd["place"] != want_place or inside.is_empty() or inside[0] != EpisodeDB.map_point(jd["way"].get("at", "")) or inside[inside.size() - 1] != EpisodeDB.ORGAN_POS[want_place]:
				_fail("%s: %s の 道が 入口／出口と 場所「%s」を むすんで いない" % [id, mode, want_place])
			var js := JourneyScreen.new()
			js.setup(ep, mode)
			for c in js.captions():
				for p in EpisodeDB.text_problems(c):
					_fail("%s: たびの 画面の ひとこと「%s」: %s" % [id, c, p])
			js.free()
		# みちの ちず：どの 場面の あいだでも、4 人 どの 患者の 地図でも 入る（はみ出し・ピコの ひとこと・文の きまり）
		for i in range(-1, ep["scenes"].size()):
			var to := EpisodeDB.next_scene(ep, i, i < 0)
			if to < 0 or (i < 0 and not EpisodeDB.has_pass(ep)):
				continue
			for who in EpisodeDB.PATIENTS.keys():
				var e: Dictionary = ep.duplicate(true)
				e["patient"] = who
				var hs := HopScreen.new()
				hs.setup(e, i, to)
				hs.theme = Game.theme
				add_child(hs)
				if not hs.fits():
					_fail("%s hop%d（%s の 地図）: %s" % [id, i, who, hs.overflow()])
				for p in EpisodeDB.text_problems(hs.say_text):
					_fail("%s hop%d: ピコの ひとこと「%s」: %s" % [id, i, hs.say_text, p])
				if not HopScreen.say_fits(hs.say_text):
					_fail("%s hop%d: ピコの ひとことが ふきだしに 入らない：%s" % [id, i, hs.say_text])
				hs.free()
		# HUD の 題：だれの からだか（患者の 名前 ＋ 場所）。1 行で 入る
		for i in ep["scenes"].size():
			var title := HudScreen.title_text(EpisodeDB.scene_stage(ep, i))
			if not title.begins_with(EpisodeDB.speaker(ep["patient"])["name"] + "の "):
				_fail("%s scene %d: HUD の 題に 患者の 名前が ない：%s" % [id, i, title])
			if not HudScreen.title_fits(title):
				_fail("%s scene %d: HUD の 題が 入らない：%s" % [id, i, title])
			for p in EpisodeDB.text_problems(title):
				_fail("%s scene %d: HUD の 題「%s」: %s" % [id, i, title, p])
		# あたりの よそう（hit）には lines_hit、それ以外には lines が 出る
		for i in ep["scenes"].size():
			var a: Dictionary = ep["scenes"][i].get("after", {})
			if a.has("lines_hit"):
				for c in ep.get("guess", {}).get("choices", []):
					var want: Array = a["lines_hit"] if c.get("hit", false) else a["lines"]
					if EpisodeDB.after_lines(ep, i, c["place"]) != want:
						_fail("%s: after_lines が ちがう（%s）" % [id, c["place"]])
				if EpisodeDB.after_lines(ep, i, "") != a["lines"]:
					_fail("%s: よそうが 無い ときの after_lines が lines で ない" % id)
	# どの 患者 × どの 場所でも 題が 入る（あとで 足す 話の ため）。場所だけの とき（テスト）は 名前だけ
	for who in EpisodeDB.PATIENTS.keys():
		for pid in StageDB.stage_ids():
			var st := StageDB.get_stage(pid)
			var t := "%sの %s（%s）" % [EpisodeDB.PATIENTS[who]["name"], st["name"], st["kanji"]]
			if not HudScreen.title_fits(t):
				_fail("HUD の 題が 入らない：%s" % t)
	# なみの ある 場所：左上の 数を なおす 長さ（"body_cm"）を かならず 書く。カードの「やく N センチ」と 同じ 数
	var cm_re := RegEx.create_from_string("やく (\\d+) センチ")
	for pid in StageDB.stage_ids():
		var wv: Dictionary = StageDB.get_stage(pid).get("waves", {})
		if StageDB.get_stage(pid).has("waves") and not wv.has("body_cm"):
			_fail("data: %s の \"waves\" に body_cm が ない（左上の センチが しょくどうの 25 に なって しまう）" % pid)
		elif wv.has("body_cm"):
			var m := cm_re.search(String(StageDB.card(pid, "stage").get("text", "")))
			if m == null or int(m.get_string(1)) != int(round(float(wv["body_cm"]))):
				_fail("data: %s の body_cm %s が カードの「やく N センチ」と ちがう" % [pid, wv["body_cm"]])
	var plain := StageDB.get_stage("mouth")
	if HudScreen.title_text(plain) != "%s（%s）" % [plain["name"], plain["kanji"]]:
		_fail("HUD の 題：場所だけの ときは 場所の 名前だけ（%s）" % HudScreen.title_text(plain))
	_info("episodes: %d, places: %d" % [EpisodeDB.EPISODES.size(), StageDB.STAGES.size()])


## 入口・出口の データが 無い／知らない／古い 書きかたの 話を、validate_episode() が わかる 文で 止める
## （こわした 写しで 見る。本物の データは _check_data の validate() が 見る）
## だん（A1）と だんの 数（A2）：何回め に とおるかは 話の 順で きまる。数は だんが 上がると むずかしい ほうへ だけ うごく
func _check_ladder() -> void:
	var want := {"ep01": {0: 1}, "ep02": {0: 2, 1: 1}, "ep03": {0: 3, 1: 2}}
	# 口：1 話（遊ぶ）は だえき なし、2 話は 3 こ（ずっと 見える）、3 話は 4 こ（ぴゅっと でる）。だんの 数は 上がる だけ
	var mouth := StageDB.get_stage("mouth")
	var m_rows: Array = mouth.get("ladder", [])
	if m_rows.size() != 3:
		_fail("ladder: 口の だんが %d（3 の はず）" % m_rows.size())
	for i in [[EpisodeDB.get_episode("ep02"), 0, 3, 0.0], [EpisodeDB.get_episode("ep03"), 0, 4, 4.0]]:
		var ms := EpisodeDB.scene_stage(i[0], i[1])
		var sv = ms.get("rung", {}).get("saliva", {})
		if not SalivaRun.wanted(ms, true) or (sv["spots"] as Array).size() != i[2] or float(sv.get("show", 0.0)) != i[3]:
			_fail("ladder: %s の 口の だえきが ちがう：%s" % [i[0]["id"], sv])
	if SalivaRun.wanted(EpisodeDB.scene_stage(EpisodeDB.get_episode("ep01"), 0), false):
		_fail("ladder: 1 話の 口（遊ぶ 場面）に だえきが 出る")
	for r in range(1, m_rows.size()):
		if (m_rows[r]["saliva"]["spots"] as Array).size() < (m_rows[r - 1]["saliva"]["spots"] as Array).size():
			_fail("ladder: 口 %d だんめの しずくが へった" % (r + 1))
	# だん 2 いじょうの 場所の 前の みちの ちず：だんの しるしと twist（ep03：口 → しょくどう 2 だんめ）
	var e3 := EpisodeDB.get_episode("ep03")
	if EpisodeDB.hop_step(e3, 1) != 2 or not EpisodeDB.hop_say(e3, 0, 1).ends_with(String(StageDB.ladder_row(StageDB.get_stage("esophagus"), 2)["twist"])):
		_fail("ladder: ep03 の しょくどうの 前に だん 2 と twist が ない：%s" % EpisodeDB.hop_say(e3, 0, 1))
	if EpisodeDB.hop_step(EpisodeDB.get_episode("ep02"), 1) != 0:
		_fail("ladder: ep02 の しょくどう（1 だんめ）に だんの しるしが 出る")
	for ep_id in want.keys():
		for i in want[ep_id].keys():
			var got := EpisodeDB.place_step(ep_id, i)
			if got != want[ep_id][i]:
				_fail("ladder: %s 場面 %d の だんが %d（%d の はず）" % [ep_id, i, got, want[ep_id][i]])
	var st := EpisodeDB.scene_stage(EpisodeDB.get_episode("ep03"), 1)
	if int(st.get("step", 0)) != 2 or st.get("rung", {}).is_empty() or float(st["rung"].get("speed", 0)) != 20.0:
		_fail("ladder: ep03 の しょくどうの 辞書に step 2 と その だんの 数が ない：%s" % [st.get("rung", {})])
	var eso := StageDB.get_stage("esophagus")
	var rows: Array = eso.get("ladder", [])
	if rows.size() != 4:
		_fail("ladder: しょくどうの だんが %d（4 の はず）" % rows.size())
	for r in range(1, rows.size()):
		var a: Dictionary = rows[r - 1]
		var b: Dictionary = rows[r]
		for k in ["speed", "second_delay", "bubbles", "sway", "bpm_add"]:
			if float(b[k]) < float(a[k]):
				_fail("ladder: しょくどう %d だんめの %s が へった（%s → %s）" % [r + 1, k, a[k], b[k]])
		if float(b["door_half"]) > float(a["door_half"]) or b["heart"].size() < a["heart"].size() or float(b["gap_s"]) > float(a["gap_s"]):
			_fail("ladder: しょくどう %d だんめが やさしく なった" % (r + 1))
	if StageDB.ladder_row(eso, 9) != rows[3]:
		_fail("ladder: さいごの だんより 先が さいごの だんに ならない")


func _check_journey_rules() -> void:
	var ep: Dictionary = EpisodeDB.EPISODES[0]
	var cases := [
		["enter", "erase", "enter が ない"],
		["exit", "erase", "exit が ない"],
		["enter", "rocket", "enter.way「rocket」を 知らない"],
		["exit", "rocket", "exit.way「rocket」を 知らない"],
	]
	for c in cases:
		var bad_ep: Dictionary = ep.duplicate(true)
		if c[1] == "erase":
			bad_ep.erase(c[0])
		else:
			bad_ep[c[0]]["way"] = c[1]
		var msgs := EpisodeDB.validate_episode(bad_ep, 1)
		if not msgs.any(func(m: String): return m.contains(c[2])):
			_fail("journey rules: %s を こわしても「%s」と 言わない：%s" % [c[0], c[2], msgs])
	# 前の 書きかた（guess.depart・karte.exit）は 2 回 出る もとに なるので 止める
	var old: Dictionary = ep.duplicate(true)
	old["guess"]["depart"] = "はっしん！"
	old["karte"]["exit"] = "ぽーん！"
	var msgs := EpisodeDB.validate_episode(old, 1)
	if not msgs.any(func(m: String): return m.contains("guess.depart")) or not msgs.any(func(m: String): return m.contains("karte.exit")):
		_fail("journey rules: guess.depart／karte.exit を 止めない：%s" % [msgs])
	if not EpisodeDB.validate_episode(ep, 1).is_empty():
		_fail("journey rules: 本物の ep01 で まちがいが 出る")


## みちの きまり と とおりみちの 書きかた（こわした 写しで 見る）
func _check_route_rules() -> void:
	var ep2: Dictionary = EpisodeDB.get_episode("ep02")
	var ep3: Dictionary = EpisodeDB.get_episode("ep03")
	# 入口から しょくどうへ とぶ（くちを とばす）
	var no_mouth: Dictionary = ep2.duplicate(true)
	no_mouth["scenes"].remove_at(0)
	var msgs := EpisodeDB.validate_episode(no_mouth, 2)
	if not msgs.has("ep02: みちの とちゅうの「mouth」が scenes に ない"):
		_fail("route rules: ep02 から くちを ぬいても「mouth」と 言わない：%s" % [msgs])
	# くちから い（胃）へ とぶ（しょくどうを とばす）
	var no_eso: Dictionary = ep3.duplicate(true)
	no_eso["scenes"].remove_at(1)
	msgs = EpisodeDB.validate_episode(no_eso, 3)
	if not msgs.has("ep03: みちの とちゅうの「esophagus」が scenes に ない"):
		_fail("route rules: ep03 から しょくどうを ぬいても「esophagus」と 言わない：%s" % [msgs])
	# じゅんばんが ちがう（くち・い・しょくどう・ちょう）：「ない」では なく「じゅんばんが ちがう」
	var swapped: Dictionary = ep3.duplicate(true)
	var eso = swapped["scenes"][1]
	swapped["scenes"].remove_at(1)
	swapped["scenes"].insert(2, eso)
	msgs = EpisodeDB.validate_episode(swapped, 3)
	if not msgs.any(func(m: String): return m.contains("「esophagus」の じゅんばんが ちがう")) or msgs.any(func(m: String): return m.contains("scenes に ない")):
		_fail("route rules: じゅんばんちがいを「じゅんばんが ちがう」と 言わない：%s" % [msgs])
	# かたまり（lumps）を なみの ない 場所（い（胃））に 書いた：まちがいと 言う
	var lumps_sto: Dictionary = ep2.duplicate(true)
	lumps_sto["scenes"][2]["lumps"] = 3
	msgs = EpisodeDB.validate_episode(lumps_sto, 2)
	if not msgs.any(func(m: String): return m.contains("lumps は なみ")):
		_fail("route rules: なみの ない 場所の lumps を 言わない：%s" % [msgs])
	# pass が bool で ない：型の エラーに ならず、きまりの 文だけ（ふつうの 場面と みなす）
	var str_pass: Dictionary = ep2.duplicate(true)
	str_pass["scenes"][0]["pass"] = "yes"
	if EpisodeDB.is_pass(str_pass, 0):
		_fail("route rules: pass が \"yes\" で とおりみちに なった")
	msgs = EpisodeDB.validate_episode(str_pass, 2)
	if not msgs.any(func(m: String): return m.contains("pass は true か false")):
		_fail("route rules: pass が bool で ないのを 言わない：%s" % [msgs])
	# とおりみちに missions／after、さいごの 場面が とおりみち、say が ない
	var bad: Dictionary = ep2.duplicate(true)
	bad["scenes"][0]["missions"] = [{"type": "reach", "text": "ゴールへ いこう"}]
	bad["scenes"][0]["after"] = {"banner": "はっけん", "lines": [{"who": "pico", "text": "くちだよ。"}]}
	bad["scenes"][0].erase("say")
	bad["scenes"][2]["pass"] = true
	msgs = EpisodeDB.validate_episode(bad, 2)
	for want in ["pass）には missions を 書かない", "pass）には after を 書かない", "scene 0 say: 文が 空", "さいごの 場面は とおりみち"]:
		if not msgs.any(func(m: String): return m.contains(want)):
			_fail("route rules: 「%s」と 言わない：%s" % [want, msgs])
	# 場面の 数：ぜんぶで 5 こ、とおりみちで ない 場面は 3 こまで
	var many: Dictionary = ep3.duplicate(true)
	many["scenes"][0].erase("pass")
	many["scenes"][1].erase("pass")
	msgs = EpisodeDB.validate_episode(many, 3)
	if not msgs.any(func(m: String): return m.contains("とおりみちで ない 場面は 3 こまで")):
		_fail("route rules: ふつうの 場面が 4 こでも 止めない：%s" % [msgs])
	for e in [ep2, ep3]:
		if not EpisodeDB.validate_episode(e, int(e["no"])).is_empty():
			_fail("route rules: 本物の %s で まちがいが 出る" % e["id"])
	# 道の 名前の 列
	if EpisodeDB.route_keys("mouth", "stomach") != ["mouth", "throat", "esophagus", "stomach"]:
		_fail("route rules: route_keys(mouth, stomach) が ちがう：%s" % [EpisodeDB.route_keys("mouth", "stomach")])
	# 話の とおる 場所
	if EpisodeDB.stops(ep2) != ["mouth", "esophagus", "stomach"] or EpisodeDB.stops(ep3) != ["mouth", "esophagus", "stomach", "intestine"] or EpisodeDB.stops(EpisodeDB.get_episode("ep01")) != ["mouth"]:
		_fail("route rules: 1〜3 話の とおる 場所が ちがう")


## spawn の ルール（skip／swap）の 読みかえ。番号は のこる。かえられない マーカーは そのまま
## 面の 材質を 変えない 場所（"surfaces" の 無い "look"）で たいようを 2 つに 分けた とき（"fill"）：
## 2 つは 同じ 向き・同じ 色で、足すと 前の たいよう（0.75、色 1.0・0.97・0.9、向き −55・30・0）に なる こと。
## ちがうと 場所の 見た目が 変わる（色を 変えて エネルギーで 合わせても 同じに ならない：色は 明るさの 曲線を 通る）
func _check_split_sun() -> void:
	var n := 0
	for id in StageDB.stage_ids():
		var look: Dictionary = StageDB.get_stage(id).get("look", {})
		if not look.has("fill") or not (look.get("surfaces", {}) as Dictionary).is_empty():
			continue
		n += 1
		var sun := float(look.get("sun_energy", 0.75))
		var fill := float(look.get("fill_energy", 0.4))
		if absf(sun + fill - 0.75) > 0.001:
			_fail("split sun %s: たいよう %.3f ＋ 場所だけの 光 %.3f が 0.75 で ない" % [id, sun, fill])
		if look["fill"] != look.get("sun", Vector3(-55, 30, 0)):
			_fail("split sun %s: 場所だけの 光の 向き %s が たいよう %s と ちがう" % [id, look["fill"], look.get("sun", Vector3(-55, 30, 0))])
		var c: Color = look.get("fill_color", Color(1.0, 0.95, 0.9))
		if not c.is_equal_approx(look.get("sun_color", Color(1.0, 0.97, 0.9))):
			_fail("split sun %s: 場所だけの 光の 色 %s が たいようの 色と ちがう" % [id, c])
	_info("split sun: たいようを 分けた 場所 %d こ（足して 0.75・同じ 向き・同じ 色）" % n)


func _check_spawn_rules() -> void:
	var rules := {
		"skip": ["enemy_pylori_4", "card_acid", "pickup_nutrient_1", "goal"],
		"swap": {"friend_rbc_2": "friend_wbc", "friend_zendama": "friend_wbc", "boss_boss_virus": "boss_boss_haien", "player": "enemy_virus"},
	}
	var cases := {
		"MK_enemy_pylori_4": "",                         # ぴったり 同じ
		"MK_enemy_pylori_40": "MK_enemy_pylori_40",      # 「_」の さかいを 見る（4 は 40 に 合わない）
		"MK_enemy_pylori_1": "MK_enemy_pylori_1",
		"MK_card_acid": "",
		"MK_pickup_nutrient_1_2": "",                    # えいようは「しゅるい_通し番号」。しゅるい 1 が 消える
		"MK_pickup_nutrient_0_1": "MK_pickup_nutrient_0_1",
		"MK_friend_rbc_2": "MK_friend_wbc_2",            # ぴったり 同じでも 番号は のこる
		"MK_friend_rbc_3": "MK_friend_rbc_3",
		"MK_friend_zendama_3": "MK_friend_wbc_3",        # 前方一致：のこりの 番号は そのまま
		"MK_boss_boss_virus": "MK_boss_boss_haien",      # 番号の 無い マーカー
		"MK_goal": "MK_goal",                            # かえられない
		"MK_player": "MK_player",
		"MK_checkpoint_1": "MK_checkpoint_1",
	}
	var used := {}
	for mk in cases.keys():
		var got := Level._apply_spawn_rules(mk, rules, used)
		if got != cases[mk]:
			_fail("spawn rules: %s -> 「%s」（「%s」の はず）" % [mk, got, cases[mk]])
	if used.has("goal") or used.has("player") or not used.has("friend_rbc_2") or not used.has("card_acid"):
		_fail("spawn rules: 使った ルールの 記録が ちがう：%s" % [used.keys()])
	if Level._apply_spawn_rules("MK_enemy_pylori_4", {}, used) != "MK_enemy_pylori_4":
		_fail("spawn rules: ルールが 無い とき 名前が 変わった")


## カルテの 紙が 入るか（カルテ画面と ずかんの ポップアップが 同じ 紙を 使う）。
## 挿絵（cards/card_<ep>_karte.png）が 届いた ときの 形（文の 幅が せまく なる）も 先に はかる
func _check_sheets() -> void:
	for ep in EpisodeDB.EPISODES:
		var hs: Array[float] = []
		for with_pic in [false, true]:
			var sh := KarteSheet.build(ep, with_pic)
			sh.theme = Game.theme
			add_child(sh)
			await get_tree().process_frame
			await get_tree().process_frame
			hs.append(sh.get_combined_minimum_size().y)
			if hs[-1] > KarteSheet.MAX_HEIGHT:
				_fail("%s: カルテの 紙が 高すぎる（%.0f px。%.0f まで。挿絵 %s）" % [ep["id"], hs[-1], KarteSheet.MAX_HEIGHT, "あり" if with_pic else "なし"])
			sh.queue_free()
		_info("karte sheet %s: %.0f px (with picture %.0f px)" % [ep["id"], hs[0], hs[1]])


## 人物の 絵の 口（T.portrait）：絵が ある 人は 絵、無い 人は コードで 描く 仮の 顔。どちらも 言われた 大きさで 返る。
## 1〜3 話で 両方の 道を 通る こと（はなちゃん・ピコ ＝ 絵、絵の 無い 患者 ＝ 仮の 顔）も 見る
func _check_portraits() -> void:
	var with_art := 0
	var drawn := 0
	var whos: Array = EpisodeDB.PATIENTS.keys() + ["pico"]
	for who in whos:
		var col: Color = EpisodeDB.speaker(who)["color"]
		for mood in ["sick", "happy", "normal"]:
			for full in [false, true]:
				var size := Vector2(300, 400) if full else Vector2(76, 76)
				var c := T.portrait(who, mood, size, col, full)
				if c == null or c.custom_minimum_size != size:
					_fail("portrait: %s %s の 大きさが ちがう" % [who, mood])
				elif (c is TextureRect) != (T.has_portrait_art(who, mood) or who == "pico" or (full and T.art("%s_fullbody_%s" % [who, mood]) != null)):
					_fail("portrait: %s %s の 絵の えらびかたが ちがう" % [who, mood])
				if c != null:
					c.free()
	for ep in EpisodeDB.EPISODES:
		for mood in ["sick", "happy"]:
			if T.has_portrait_art(ep["patient"], mood):
				with_art += 1
			else:
				drawn += 1
	if with_art == 0 or drawn == 0:
		_info("portrait: 1〜3 話が 絵と 仮の 顔の 片方しか 通らない（絵 %d・仮 %d）" % [with_art, drawn])
	# ことばの 途中で 折らない しるしは、文の 検査には 見えない（画面の 文も データと 同じ きまりで 調べられる）
	var sample := "い（胃）の かべに ピロリきんが いるよ。"
	if T.nobreak(sample).replace(T.WJ, "") != sample or not EpisodeDB.text_problems(T.nobreak(sample)).is_empty() or EpisodeDB.text_problems(T.nobreak("いが いたい")).is_empty():
		_fail("nobreak: 文の 検査が 折りかえしの しるしで くるう")


# ---------------------------------------------------------------- 3. セーブ
func _write(text: String) -> void:
	var f := FileAccess.open(SaveData.path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _check_save() -> void:
	var ep2 := ""      # 場面が 2 つ 以上 ある 最初の 話
	for e in EpisodeDB.EPISODES:
		if ep2 == "" and e["scenes"].size() >= 2:
			ep2 = e["id"]
	# v1（ステージごとの ほし）→ カードと 設定だけ 引きつぐ
	_write('{"version":1,"stars":{"mouth":3},"cleared":["mouth"],"cards_seen":["mouth/stage","mouth/mushiba",5],"story_seen":true,"settings":{"volume":0.5,"touch":"on","unlock_all":false}}')
	SaveData.load_data()
	if SaveData.data["version"] != SaveData.VERSION or SaveData.total_stars() != 0 or SaveData.is_cleared("ep01") or not SaveData.card_seen("mouth", "stage") or SaveData.setting("volume") != 0.5 or SaveData.setting("touch") != "on" or SaveData.data["cards_seen"].size() != 2:
		_fail("save: v1 migration: %s" % SaveData.data)
	if not FileAccess.file_exists("user://save_test.v1.json"):
		_fail("save: v1 backup not written")
	# こわれた ファイル・型ちがい
	for text in ["{{{", "[1,2]", '{"version":2,"episodes":[],"cards_seen":{},"settings":"x","opening_seen":3,"resume":[1]}', '{"version":"x","episodes":{"ep01":5,"ep02":{"clear":"yes"}}}', '{"version":9,"stars":[]}', '{"version":2,"episodes":{"ep01":{"clear":1,"nd":"x"},"ep02":{"nd":[1,"a",null]}},"resume":{"ep":"ep99","cleared":1}}', '{"version":2,"resume":{"ep":"ep01","cleared":7}}']:
		_write(text)
		SaveData.load_data()
		if SaveData.total_stars() != 0 or not (SaveData.data["episodes"] is Dictionary) or not (SaveData.data["cards_seen"] is Array) or SaveData.setting("volume") != 0.8 or SaveData.data["opening_seen"] != false or not SaveData.resume().is_empty():
			_fail("save: broken file not handled: %s -> %s" % [text, SaveData.data])
		for id in EpisodeDB.ids():
			if SaveData.star_flags(id) != [false, false, false] or SaveData.scene_flags(id).has(true):
				_fail("save: broken file gives stars: %s" % text)
	# v2 の 往復。ほしの 印は 場面ごと・回を またいで たまる。クリア前は ほしに ならない
	SaveData.reset()
	SaveData.record_scene("ep01", 0, true)
	if SaveData.stars("ep01") != 0:
		_fail("save: クリア前に ほしが ついた")
	SaveData.record_clear("ep01")
	SaveData.record_quiz("ep01", false)
	SaveData.record_quiz("ep01", true)
	SaveData.record_quiz("ep01", false)
	SaveData.record_scene("ep01", 0, false)
	SaveData.load_data()
	if SaveData.stars("ep01") != 3 or not SaveData.is_unlocked("ep02") or SaveData.is_unlocked("ep03"):
		_fail("save: v2 roundtrip: %s" % SaveData.data)
	if ep2 != "":
		var hs := SaveData.heart_scenes(ep2)
		SaveData.record_clear(ep2)
		SaveData.record_scene(ep2, hs[hs.size() - 1], true)
		if SaveData.star_flags(ep2) != [true, false, false]:
			_fail("save: 場面が 1 つ まだなのに ハートの ほし")
		# とおりみちは ハートの ほしに 入らない（へっても へらなくても かわらない）
		for i in EpisodeDB.scene_count(ep2):
			if EpisodeDB.is_pass(EpisodeDB.get_episode(ep2), i):
				SaveData.record_scene(ep2, i, false)
		for i in hs:
			SaveData.record_scene(ep2, i, true)
		SaveData.set_resume(ep2, 1, "stomach")
		SaveData.load_data()
		if SaveData.star_flags(ep2) != [true, true, false] or SaveData.resume().get("ep", "") != ep2 or int(SaveData.resume().get("cleared", 0)) != 1:
			_fail("save: scene flags／resume roundtrip: %s" % SaveData.data)
		SaveData.clear_resume("ep01")     # ほかの 話の つづきは 消さない
		if SaveData.resume().is_empty():
			_fail("save: clear_resume が ほかの 話を 消した")
		SaveData.clear_resume(ep2)
		if not SaveData.resume().is_empty():
			_fail("save: clear_resume が きかない")
	_check_save_v2()
	_check_save_pass()
	_info("save checks done")


## とおる 遊びの けっか（A5・A7）：よく なった ときだけ かわる・ease・セーブの 読みなおし（ゲームを はじめ なおしても のこる）・
## 前の セーブ（キーが 無い v3・v2）も 読める・型の ちがう もの は すてる
func _check_save_pass() -> void:
	SaveData.reset()
	var e3 := EpisodeDB.get_episode("ep03")
	# しょくどうの けっか：tier ＝ とった バリア ＋ 1、value ＝ 点（前は：value ＝ 光った ゲート 0〜3）
	var r1 := SaveData.record_pass("ep03", 1, {"kind": "wave", "tier": 2, "value": 40, "falls": 2})
	var r2 := SaveData.record_pass("ep03", 1, {"kind": "wave", "tier": 1, "value": 20, "falls": 4})
	var r3 := SaveData.record_pass("ep03", 1, {"kind": "wave", "tier": 2, "value": 45, "falls": 1})
	if not r1["new"] or not r1["better"] or r2["better"] or not r3["better"] or int(SaveData.pass_best("ep03", 1)["value"]) != 45:
		_fail("save pass: いちばん よい けっかの のこりかたが ちがう：%s %s %s %s" % [r1, r2, r3, SaveData.pass_best("ep03", 1)])
	if EpisodeDB.place_ease("esophagus") != 0:
		_fail("save pass: tier 1 が 1 かい だけで ease が かわった")
	SaveData.record_pass("ep03", 1, {"kind": "wave", "tier": 1, "value": 0, "falls": 5})
	SaveData.record_pass("ep03", 1, {"kind": "wave", "tier": 1, "value": 0, "falls": 5})
	if EpisodeDB.place_ease("esophagus") != 1:
		_fail("save pass: tier 1 が 2 かい つづいても ease が 1 に ならない（%d）" % EpisodeDB.place_ease("esophagus"))
	var st := EpisodeDB.scene_stage(e3, 1)
	if int(st["step"]) != 1 or int(st["step_story"]) != 2 or EpisodeDB.hop_step(e3, 1) != 0 or EpisodeDB.hop_twist(e3, 1) != "":
		_fail("save pass: ease 1 で ep03 の しょくどうが 1 だんめに ならない（step %s story %s）" % [st["step"], st["step_story"]])
	# やさしく しても からっぽの くだには しない（あわが のこる。ゆれない・ふちなし）
	var eased: Array = Peristalsis.plan(st, st["rung"], 400.0)
	if eased.size() < 2 or float(st["rung"].get("sway", 0.0)) != 0.0 or bool(st["rung"].get("rim", false)):
		_fail("save pass: やさしく した ep03 の しょくどうに じゃまものが %d こ（2 こ いじょうの はず。ゆれ %s・ふち %s）" % [eased.size(), st["rung"].get("sway"), st["rung"].get("rim")])
	for k in 3:
		SaveData.record_pass("ep03", 1, {"kind": "wave", "tier": 1, "value": 0, "falls": 5})
	if EpisodeDB.place_ease("esophagus") != SaveData.EASE_MAX:
		_fail("save pass: ease が %d を こえる／とどかない（%d）" % [SaveData.EASE_MAX, EpisodeDB.place_ease("esophagus")])
	if int(EpisodeDB.scene_stage(e3, 1)["step"]) != 1:
		_fail("save pass: ease で だんが 1 より 下がった")
	SaveData.record_pass("ep03", 1, {"kind": "wave", "tier": 3, "value": 75, "falls": 0})
	SaveData.record_pass("ep02", 0, {"kind": "saliva", "tier": 2, "value": 2, "falls": 0})
	# ゲームを はじめ なおす（ファイルから 読みなおす）
	SaveData.load_data()
	if EpisodeDB.place_ease("esophagus") != 1 or int(SaveData.pass_best("ep03", 1).get("tier", 0)) != 3 or int(SaveData.pass_best("ep03", 1).get("value", 0)) != 75 or int(SaveData.pass_best("ep02", 0).get("value", 0)) != 2 or SaveData.pass_best("ep02", 0).get("kind") != "saliva":
		_fail("save pass: 読みなおすと けっか・ease が きえる：%s" % SaveData.data)
	# しょくどうの 前の きまりの けっか（value ＝ 光った ゲート 0〜3 で tier 2・3：「なみのり」「ひとのみ」）は 読む ときに すてる
	# （のこすと「バリア 2まい・3 点」と 出て、新しい けっかが「前より よい」に ならない）。前の「とうちゃく」（tier 1・value 0）と、
	# いまの きまりの けっか（バリア 1 まいは しるし 1 の 点 いじょう）、口の だえき（value 2・3）は のこす
	_write('{"version":3,"pass_best":{"ep02":{"esophagus":{"kind":"wave","tier":3,"value":3},"mouth":{"kind":"saliva","tier":3,"value":3}},"ep03":{"esophagus":{"kind":"wave","tier":1,"value":0},"mouth":{"kind":"wave","tier":2,"value":1}}}}')
	SaveData.load_data()
	var pb0: Dictionary = SaveData.data["pass_best"]
	if pb0.get("ep02", {}).has("esophagus") or pb0.get("ep03", {}).has("mouth") or int(pb0.get("ep02", {}).get("mouth", {}).get("tier", 0)) != 3 or int(pb0.get("ep03", {}).get("esophagus", {}).get("tier", 0)) != 1:
		_fail("save pass: しょくどうの 前の きまりの けっか（tier 2・3 で value 3 まで）を すてない／口の だえき・前の「とうちゃく」まで すてた：%s" % pb0)
	var low_mark := 999
	for row in (StageDB.get_stage("esophagus").get("ladder", []) as Array):
		for lumps in [0, 9]:
			var stx: Dictionary = StageDB.get_stage("esophagus").duplicate(true)
			stx["lumps"] = lumps
			low_mark = mini(low_mark, int(Peristalsis.marks_for(Peristalsis.score_max(Peristalsis.course_beads(stx, row, Peristalsis.PATH_M)))[0]))
	_write('{"version":3,"pass_best":{"ep02":{"esophagus":{"kind":"wave","tier":2,"value":%d}},"ep03":{"esophagus":{"kind":"wave","tier":3,"value":%d}}}}' % [low_mark, low_mark * 2])
	SaveData.load_data()
	pb0 = SaveData.data["pass_best"]
	if int(pb0.get("ep02", {}).get("esophagus", {}).get("value", 0)) != low_mark or int(pb0.get("ep03", {}).get("esophagus", {}).get("tier", 0)) != 3 or low_mark < SaveData.WAVE_OLD_MAX * 5:
		_fail("save pass: いまの きまりの けっか（バリア 1 まい ＝ %d 点 いじょう）を 読む ときに すてた、または しるし 1 が 前の きまりの かず（%d まで）に 近い：%s" % [low_mark, SaveData.WAVE_OLD_MAX, pb0])
	# 前の v3（キーが 無い）・型ちがい
	_write('{"version":3,"episodes":{"ep01":{"clear":true,"quiz":false,"nd":{"mouth":true}}},"cards_seen":[],"settings":{"volume":0.5}}')
	SaveData.load_data()
	if not SaveData.is_cleared("ep01") or not (SaveData.data.get("pass_best") is Dictionary) or not SaveData.data["pass_best"].is_empty() or EpisodeDB.place_ease("esophagus") != 0:
		_fail("save pass: 前の v3 が 読めない：%s" % SaveData.data)
	_write('{"version":3,"pass_best":{"ep03":{"esophagus":{"kind":"wave","tier":"x","value":1},"mouth":{"kind":"saliva","tier":9,"value":2.0}},"ep99":{"mouth":{}}},"pass_ease":{"esophagus":7,"mouth":"a"},"pass_last":{"esophagus":[1,"b",1,1]}}')
	SaveData.load_data()
	var pb: Dictionary = SaveData.data["pass_best"]
	if pb.has("ep99") or pb.get("ep03", {}).has("esophagus") or int(pb.get("ep03", {}).get("mouth", {}).get("tier", 0)) != 3 or EpisodeDB.place_ease("esophagus") != SaveData.EASE_MAX or SaveData.data["pass_ease"].has("mouth") or (SaveData.data["pass_last"].get("esophagus", []) as Array).size() != 2:
		_fail("save pass: 型の ちがう けっかを すてない：%s" % SaveData.data)
	SaveData.reset()
	_info("save pass: best/ease/restart/old saves ok")


## v2 の セーブ（とおりみちを 入れる 前：ep02 は しょくどう・い、ep03 は い・ちょう）を 読む。
## ハートの 印は 場所に 読みかえ（とって いない ほしは つかない）、つづきは いまの 場面の 番号に（ある 場面に 入る）
func _check_save_v2() -> void:
	SaveData.reset()
	var old := {"version": 2, "opening_seen": true, "cards_seen": ["mouth/stage"],
		"episodes": {
			"ep01": {"clear": true, "quiz": true, "nd": [true]},
			"ep02": {"clear": true, "quiz": false, "nd": [true, true]},
			"ep03": {"clear": true, "quiz": true, "nd": [false, true, true, true]},
		},
		"resume": {"ep": "ep03", "cleared": 1, "guess": "intestine"}}
	_write(JSON.stringify(old))
	SaveData.load_data()
	var where := "save v2"
	if SaveData.data["version"] != SaveData.VERSION or not FileAccess.file_exists("user://save_test.v2.json"):
		_fail("%s: 版が %s のまま、または 元の ファイルが のこって いない" % [where, SaveData.data["version"]])
	if SaveData.star_flags("ep01") != [true, true, true]:
		_fail("%s: ep01 の ほしが ちがう：%s" % [where, SaveData.star_flags("ep01")])
	if SaveData.star_flags("ep02") != [true, true, false]:
		_fail("%s: ep02（しょくどう・い とも ハート そのまま）の ほしが ちがう：%s" % [where, SaveData.star_flags("ep02")])
	# ep03 の v2 は 場面 2 つ（い・ちょう）。い（胃）で ハートが へった → ほしは つかない（よぶんな 印は すてる）
	if SaveData.star_flags("ep03") != [true, false, true]:
		_fail("%s: ep03 に とって いない ハートの ほしが ついた：%s" % [where, SaveData.star_flags("ep03")])
	var r := SaveData.resume()
	var ep3 := EpisodeDB.get_episode("ep03")
	if r.get("ep", "") != "ep03" or int(r.get("cleared", 0)) < 1 or int(r["cleared"]) > ep3["scenes"].size() or ep3["scenes"][int(r["cleared"]) - 1]["place"] != "stomach":
		_fail("%s: ep03 の つづき（い（胃）まで おえた）が いまの 場面に ならない：%s" % [where, r])
	# 読みなおしても 同じ（v3 で 書きなおされて いる）
	SaveData.load_data()
	if SaveData.star_flags("ep02") != [true, true, false] or SaveData.star_flags("ep03") != [true, false, true] or SaveData.resume().get("cleared", 0) != r.get("cleared", -1):
		_fail("%s: 書きなおした あとで かわった：%s" % [where, SaveData.data])
	# つづき：ep02 の 場面 2（い）まで → いまの さいごの 場面。数が 合わない つづきは すてる
	for c in [[{"ep": "ep02", "cleared": 2}, "stomach"], [{"ep": "ep02", "cleared": 3}, ""], [{"ep": "ep03", "cleared": 0}, ""], [{"ep": "ep09", "cleared": 1}, ""]]:
		_write(JSON.stringify({"version": 2, "resume": c[0]}))
		SaveData.load_data()
		var rr := SaveData.resume()
		if c[1] == "" and not rr.is_empty():
			_fail("%s: 合わない つづきが のこった：%s → %s" % [where, c[0], rr])
		if c[1] != "":
			var e := EpisodeDB.get_episode(c[0]["ep"])
			if rr.is_empty() or e["scenes"][int(rr["cleared"]) - 1]["place"] != c[1]:
				_fail("%s: つづき %s が %s に ならない：%s" % [where, c[0], c[1], rr])
	# v2 の nd が こわれて いても ほしは つかない
	_write('{"version":2,"episodes":{"ep02":{"clear":true,"nd":{"a":1}},"ep03":{"clear":true,"nd":"x"}}}')
	SaveData.load_data()
	if SaveData.star_flags("ep02")[1] or SaveData.star_flags("ep03")[1]:
		_fail("%s: こわれた nd で ハートの ほしが ついた" % where)
	# つづきから：v2 の つづき（ep02 の しょくどうまで）で、つづきから が ある 場面に 入る
	SaveData.reset()
	_write(JSON.stringify({"version": 2, "episodes": {"ep01": {"clear": true}}, "resume": {"ep": "ep02", "cleared": 1, "guess": "stomach"}}))
	SaveData.load_data()
	r = SaveData.resume()
	var ep2 := EpisodeDB.get_episode("ep02")
	if r.is_empty() or ep2["scenes"][int(r["cleared"]) - 1]["place"] != "esophagus":
		_fail("%s: ep02 の つづきが しょくどうの あとに ならない：%s" % [where, r])
	# 同じ 場所を 2 回 使う 話（5 話の はな → はい → はな）：場面の キーが 分かれ、つづきも ハートの 印も まざらない
	var dup := {"id": "ep05", "scenes": [{"place": "nose"}, {"place": "lungs"}, {"place": "nose"}]}
	var keys := []
	for i in 3:
		keys.append(SaveData.scene_key(dup, i))
	if keys != ["nose", "lungs", "nose#1"]:
		_fail("%s: 同じ 場所の 場面の キーが 分かれない：%s" % [where, keys])
	for c in [["nose", 1], ["lungs", 2], ["nose#1", 3]]:
		if SaveData._resume_index(dup, 1, c[0], SaveData.VERSION) != c[1]:
			_fail("%s: 同じ 場所が 2 回 ある 話の つづき「%s」が 場面 %d の あとに ならない（%d）" % [where, c[0], c[1], SaveData._resume_index(dup, 1, c[0], SaveData.VERSION)])
	# v3 の つづきは キーで 読みなおせる
	SaveData.reset()
	SaveData.set_resume("ep03", 2, "stomach")
	SaveData.load_data()
	if SaveData.resume().get("cleared", 0) != 2 or SaveData.resume().get("key", "") != "esophagus":
		_fail("%s: v3 の つづきが 読みなおせない：%s" % [where, SaveData.resume()])
	SaveData.reset()


# ---------------------------------------------------------------- 4. カルテ
func _expected_phases(ep: Dictionary) -> Array[String]:
	var out: Array[String] = ["consult"]
	if ep.has("guess"):
		out.append("guess")
	out.append("enter")
	for i in ep["scenes"].size():
		out.append("scene%d" % i)
		if ep["scenes"][i].has("after"):
			out.append("after%d" % i)
		if i + 1 < ep["scenes"].size():
			out.append("hop%d" % i)    # みちの ちず（場面と 場面の あいだ）
	out.append("exit")
	out.append("karte")
	return out


## いまの 画面で、押せる ボタンに フォーカスが あれば それを 返す（まだなら null）
func _focused_button(scr: Control) -> BaseButton:
	if scr == null or not scr.has_method("locked") or scr.locked():
		return null
	var fo := get_viewport().gui_get_focus_owner()
	if fo == null or not scr.is_ancestor_of(fo) or not (fo is BaseButton) or fo.disabled:
		return null
	return fo


## root の 下に 出ている 文（ラベルと ボタン）を 文の きまりで 調べる。画面の 決まり文句も ここで 守られる
func _check_texts(root: Control, where: String) -> void:
	for n in root.find_children("*", "Control", true, false):
		if (n is Label or n is Button) and n.is_visible_in_tree() and n.text != "" and not _text_seen.has(n.text):
			_text_seen[n.text] = true
			for p in EpisodeDB.text_problems(n.text):
				_fail("%s: 画面の 文「%s」: %s" % [where, n.text, p])


## HUD の ミッションの 行：数（「0 / 6」）だけが 下の 行に のこらない（さいごの ことばと 同じ 行）
func _check_mission_lines(where: String) -> void:
	await get_tree().process_frame
	var count_re := RegEx.create_from_string("^\\d+ / \\d+$")
	for l in Game.hud._mission_labels:
		if not is_instance_valid(l):
			continue
		var para := TextParagraph.new()
		para.add_string(l.text, l.get_theme_font("font"), l.get_theme_font_size("font_size"))
		para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		para.width = l.size.x
		var lines: Array[String] = []
		for i in para.get_line_count():
			var r := para.get_line_range(i)
			lines.append(String(l.text.substr(r.x, r.y - r.x)).replace(T.WJ, "").strip_edges())
		if lines.size() != l.get_line_count():
			_info("%s: ミッションの 行を はかりなおすと %d 行（ラベルは %d 行）：%s" % [where, lines.size(), l.get_line_count(), lines])
		if lines.size() > 1 and count_re.search(lines[-1]) != null:
			_fail("%s: ミッションの 数「%s」だけが 下の 行に のこる：%s" % [where, lines[-1], lines])


## root の 下の、見えている ラベルと ボタンが 画面（1280×720）の 中に あり、文が 切れて いないか。
## ボタンは 指で 押せる 大きさ（高さ 56 px 以上）か。スクロールの 中は 見ない（外に 出て いて よい）
func _check_layout(root: Control, where: String) -> void:
	var view := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).grow(1.0)
	for n in root.find_children("*", "Control", true, false):
		if not (n is Label or n is BaseButton) or not n.is_visible_in_tree():
			continue
		var in_scroll := false
		var p: Node = n.get_parent()
		while p != null and p != root:
			if p is ScrollContainer:
				in_scroll = true
			p = p.get_parent()
		if in_scroll:
			continue
		var what: String = String(n.text).replace(T.WJ, "").left(16) if n.text != "" else String(n.name)
		var r: Rect2 = n.get_global_rect()
		if not view.encloses(r):
			_fail("%s: 「%s」が 画面の 外に 出て いる（%s）" % [where, what, r])
		if n is Label and n.autowrap_mode != TextServer.AUTOWRAP_OFF and n.get_visible_line_count() < n.get_line_count():
			_fail("%s: 「%s」の 文が 切れて いる（%d 行の うち %d 行だけ）" % [where, what, n.get_line_count(), n.get_visible_line_count()])
		if n is Button and not n.disabled and n.size.y < 56.0:
			_fail("%s: ボタン「%s」が 小さい（高さ %.0f px）" % [where, what, n.size.y])


## 画面の 文と、はみ出し（fits() が ある 画面）を 調べる
func _check_screen(scr: Control, where: String) -> void:
	_check_texts(scr, where)
	_check_layout(scr, where)
	if scr.has_method("fits") and not scr.fits():
		_fail("%s: 中身が 箱から はみ出して いる%s" % [where, ("：" + scr.overflow()) if scr.has_method("overflow") else ""])


## HUD に 文が 出た：場面ごとに ためる。カルテの 場面では 文の きまりも 見る（Level や てきの 決まり文句も）
func _on_said(t: String) -> void:
	_said.append([Engine.get_physics_frames(), t])
	if not Game.episode.is_empty() and not _text_seen.has(t):
		_text_seen[t] = true
		for p in EpisodeDB.text_problems(t):
			_fail("%s scene %d: HUD の 文「%s」: %s" % [Game.episode["id"], Game.scene_index, t, p])


## 場面が おわった とき：intro・each_say・goal_say・clear_say が HUD に 出たか。
## goal_say が 出てから 2 秒の うちに、ほかの 文（えいようを とどけた！・チェックポイント！）に 上書きされて いないか
func _check_says() -> void:
	var sc: Dictionary = EpisodeDB.scene_stage(Game.episode, Game.scene_index)   # とおりみちの 文は ここで 作られる
	var where := "%s scene %d" % [Game.episode["id"], Game.scene_index]
	var texts: Array = _said.map(func(e): return e[1])
	var want: Array = [sc["intro"]]
	var has_work: bool = sc["missions"].size() > 1
	for m in sc["missions"]:
		var each: Array = m.get("each_say", [])
		for i in mini(each.size(), int(m.get("count", 1)) - 1):
			want.append(each[i])
	if has_work and sc.has("goal_say"):
		want.append(sc["goal_say"])
	if sc.has("clear_say"):
		want.append(sc["clear_say"])
	for t in want:
		# clear_say は うしろに ことばが つく ことが ある（しょくどう：「なみに のって ○ センチ すすんだよ！」）
		if not texts.has(t) and not (t == sc.get("clear_say", "") and texts.any(func(x: String): return x.begins_with(t))):
			_fail("%s: HUD に 出なかった：%s" % [where, t])
	if has_work and sc.has("goal_say"):
		var i := texts.find(sc["goal_say"])
		var j := i + 1
		while i >= 0 and j < _said.size() and _said[j][0] - _said[i][0] < HOLD_FRAMES:
			if not String(_said[j][1]).begins_with(sc.get("clear_say", "クリア！")):
				_fail("%s: goal_say が すぐ 上書きされた：%s" % [where, _said[j][1]])
			j += 1


func _mission_state(lvl) -> String:
	var parts: Array[String] = []
	for m in lvl.missions:
		parts.append("%s:%d/%d%s" % [m.type, m.current, m.count, "✓" if m.done else ""])
	return ", ".join(parts)


## 場面を おえたら、おうえん・やっつける・とどける ミッションの 相手の カード（場所に ある とき）は みつけて ある
## （level.gd の _find_card_of。前は カードの 点が key ごとに 1 つで、かべの さいぼう・ぜんだまきんが みつからなかった）
func _check_mission_cards(lvl, where: String) -> void:
	var cards: Dictionary = lvl.stage.get("cards", {})
	for m in lvl.missions:
		var kinds: Array[String] = []
		match m.type:
			"cheer", "defeat":
				kinds.append(String(m.target))
			"deliver":
				for d in get_tree().get_nodes_in_group("deliver"):
					if lvl.is_ancestor_of(d) and not kinds.has(String(d.get("kind"))):
						kinds.append(String(d.get("kind")))
		for k in kinds:
			if m.done and cards.has(k) and not SaveData.card_seen(lvl.stage_id, k):
				_fail("%s: ミッション（%s）の 相手 %s の カードが みつかって いない" % [where, m.text, k])


func _run_episode(id: String) -> void:
	_info("=== episode %s ===" % id)
	var ep := EpisodeDB.get_episode(id)
	var t0 := Time.get_ticks_msec()
	_ep_done = false
	_phases.clear()
	_scene_clears = 0
	_found_now.clear()
	# id だけを 回す とき（--episode=）は、前の 話を クリアずみに して おく（カルテえらびが id を えらぶ ように）
	for prev in EpisodeDB.ids():
		if prev == id:
			break
		if not SaveData.is_cleared(prev):
			SaveData.record_clear(prev)
	Game.show_episode_select()
	var total := 0.0
	var idle := 0.0          # いまの フェーズに 入ってからの 時間
	var seen_phases := 0
	var nofocus := 0
	var select_done := false
	var wrong_done := false
	var checked_level = null
	var kinds_level = null
	var journeys_seen := {}
	var hops_seen: Array[String] = []
	var pass_t := 0.0          # いまの とおりみちの 場面の 時間
	var scene_t := 0.0         # いまの 場面の 時間（ふつうの 場面も。場所を 作りなおした ときに 前と くらべる）
	var scene_logged := {}
	# クイズは 話ごとに 正解・はずれを かわるがわる えらぶ（「せいかい！」も「おしい！」も 毎回 通る。ほしの 数も 毎回 同じ）
	var quiz_right: bool = EpisodeDB.ids().find(id) % 2 == 0
	var quiz_before: bool = SaveData.star_flags(id)[2]
	while not _ep_done:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		total += dt
		idle += dt
		if _phases.size() != seen_phases:
			seen_phases = _phases.size()
			idle = 0.0
		var lvl = Game.level
		if lvl != null and is_instance_valid(lvl):
			if lvl != checked_level and lvl.started:
				checked_level = lvl
				for w in lvl.data_warnings:
					_fail("%s scene %d: %s" % [id, Game.scene_index, w])
				# HUD の 題は だれの からだか（患者の 名前 ＋ 場所）
				var title: String = Game.hud.title_label().text if Game.hud != null else ""
				if title != HudScreen.title_text(lvl.stage) or not title.begins_with(EpisodeDB.speaker(ep["patient"])["name"]):
					_fail("%s scene %d: HUD の 題が「%s」（患者の 名前が ない）" % [id, Game.scene_index, title])
				for p in lvl.stage.get("spawn", {}).get("skip", []):
					for m in lvl.markers:
						if m["node"] != null and Level.spawn_rule_matches(String(m["node"].name).substr(3), p):
							_fail("%s: skip が きいていない: %s" % [id, m["node"].name])
				pass_t = 0.0
				scene_t = 0.0
				if lvl.is_pass():
					_check_pass_level(lvl, "%s scene %d" % [id, Game.scene_index])
				# 口で あつめた だえき（C3）：おなじ 話の しょくどうへ はこばれる
				if lvl.peristalsis != null:
					var want_sv: int = int(Game.trip.get("saliva", -1))
					_info("%s scene %d: しょくどうに だえき %d こ（trip %s）" % [id, Game.scene_index, lvl.peristalsis.saliva, Game.trip])
					if want_sv < 0 or lvl.peristalsis.saliva != mini(want_sv, 3):
						_fail("%s scene %d: 口の だえきが しょくどうに こない（%d、trip %s）" % [id, Game.scene_index, lvl.peristalsis.saliva, Game.trip])
				# しょくどうで とった バリア：つぎの ハートの へる 場面（い（胃））に とどく（関数は ファイルの おわり）
				_e3_episode_carry(id, lvl)
			if lvl.finished and lvl.saliva_run != null and not _saliva_seen.has("%s %d" % [id, Game.scene_index]):
				_saliva_seen["%s %d" % [id, Game.scene_index]] = true
				var sr: SalivaRun = lvl.saliva_run
				_info("%s scene %d: だえき %d / %d（%.1f 秒）けっか %s" % [id, Game.scene_index, sr.got, sr.drops.size(), pass_t, lvl.pass_result])
				if sr.got != sr.drops.size() or int(lvl.pass_result.get("tier", 0)) != 3:
					_fail("%s scene %d: 自動操縦が だえきを ぜんぶ ひろわない（%d / %d）" % [id, Game.scene_index, sr.got, sr.drops.size()])
			_watch_cards(lvl, "%s scene %d" % [id, Game.scene_index])
			var ck := "%s scene %d" % [id, Game.scene_index]
			# クリアの あとの 船は ちかちか せず 見えた まま（前は invulnerable で 0.1 秒ごとに 消えて いた）
			if lvl.finished and lvl.player != null and not lvl.player.model.visible and not _blink_seen.has(ck):
				_blink_seen[ck] = true
				_fail("%s: クリアの あと 船が ちかちか 消える" % ck)
			# クリアの おいわい：札は 1 コマ あとに 出るので、クリアから 3 コマ めで 見る
			if lvl.finished and _celebrations.get(ck, 0) >= 0:
				_celebrations[ck] = _celebrations.get(ck, 0) + 1
				if _celebrations[ck] >= 3:
					_celebrations[ck] = -1
					_check_celebration(lvl, ck)
			if lvl.started and not lvl.finished:
				Autopilot.drive(lvl, get_tree())
				scene_t += dt
				if lvl.is_pass():
					pass_t += dt
					if lvl.damage_taken:
						_fail("%s scene %d: とおりみちで ハートが へった" % [id, Game.scene_index])
			if lvl.finished and lvl != kinds_level:
				kinds_level = lvl
				_check_mission_cards(lvl, "%s scene %d (%s)" % [id, Game.scene_index, lvl.stage_id])
			if lvl.finished and not lvl.is_pass() and not scene_logged.has(Game.scene_index):
				scene_logged[Game.scene_index] = true
				_info("scene time %s scene %d (%s): %.1fs (sim)" % [id, Game.scene_index, lvl.stage_id, scene_t])
			if lvl.finished and lvl.is_pass():
				var key := "%s scene %d (%s)" % [id, Game.scene_index, lvl.stage_id]
				if not _pass_times.has(key):
					_pass_times[key] = pass_t
					if pass_t > MAX_PASS_SECONDS:
						_fail("%s: とおりみちが 長い（%.1f 秒。%.0f 秒まで）" % [key, pass_t, MAX_PASS_SECONDS])
					elif pass_t < MIN_PASS_SECONDS:
						_fail("%s: とおりみちが みじかすぎる（%.1f 秒。%.0f 秒 いじょう）" % [key, pass_t, MIN_PASS_SECONDS])
			if idle > MAX_SCENE_SECONDS:
				_fail("%s: scene %d (%s) did not finish in %.0fs; missions: %s" % [id, Game.scene_index, lvl.stage_id, MAX_SCENE_SECONDS, _mission_state(lvl)])
				break
			continue
		var scr := Game.screen()
		if idle > MAX_UI_SECONDS:
			_fail("%s: stuck on %s for %.0fs" % [id, Game.phase, MAX_UI_SECONDS])
			break
		if scr == null or not scr.has_method("locked") or scr.locked():
			continue
		var where: String = Game.phase if Game.phase != "" else "カルテえらび"
		var fo := _focused_button(scr)
		if fo == null:
			nofocus += 1
			if nofocus == 30:
				_fail("%s: %s の 画面で フォーカスが ボタンに ない" % [id, where])
			continue
		nofocus = 0
		_check_screen(scr, "%s %s" % [id, where])
		_check_no_dup(scr, ep, "%s %s" % [id, where])
		if scr is JourneyScreen and not journeys_seen.has(scr.mode):
			journeys_seen[scr.mode] = true
			_check_journey_screen(scr, ep)
		if scr is CardsScreen and scr.focus_target == scr.button:
			_check_cards_found(scr, fo, "%s cards%d" % [id, Game.scene_index])
		if scr is HopScreen and not hops_seen.has("%d" % scr.from):
			hops_seen.append("%d" % scr.from)
			_check_hop_screen(scr, ep, false)
		if scr is SelectScreen and not select_done:
			# カルテえらび：最初から この 話が えらばれ、スタートの ボタンに フォーカスが ある こと
			select_done = true
			if scr.selected_id != id or fo != scr.main_btn or scr.main_is_resume:
				_fail("%s: カルテえらびの 最初の えらびが ちがう（%s）" % [id, scr.selected_id])
				Game.start_episode(id)
				continue
		if scr is GuessScreen and not wrong_done:
			wrong_done = true
			for c in ep["guess"]["choices"]:
				if not c.get("go", false):
					scr.choose(c["place"])   # わざと はずれを 1 回
					if Game.screen() != scr or not scr.buttons[c["place"]].disabled:
						_fail("%s: はずれの よそうで 画面が 残らない／ボタンが 消えない" % id)
					break
			continue
		if scr is KarteScreen and scr.step == 2:
			var pick: int = scr.quiz_answer if quiz_right else (scr.quiz_answer + 1) % scr.quiz_buttons.size()
			scr.quiz_buttons[pick].pressed.emit()
			continue
		if scr is KarteScreen and scr.step == 3:
			# ほしの 段：はずれの ときだけ「こたえ： 〜」（正しい えらび）が 出る
			var ans: Label = scr.find_child("Answer", true, false)
			var want_ans: String = "こたえ： %s" % ep["quiz"]["choices"][int(ep["quiz"]["answer"])]
			if quiz_right and ans != null:
				_fail("%s: せいかい なのに こたえが 出て いる" % id)
			elif not quiz_right and (ans == null or String(ans.text).replace(T.WJ, "") != want_ans):
				_fail("%s: はずれの あとに 正しい えらびが 出ない（%s）" % [id, String(ans.text) if ans != null else "なし"])
		fo.pressed.emit()
	var expect := _expected_phases(ep)
	for m in ["enter", "exit"]:
		if not journeys_seen.has(m):
			_fail("%s: たびの 画面（%s）が 出なかった" % [id, m])
	if hops_seen.size() != ep["scenes"].size() - 1:
		_fail("%s: みちの ちずが 場面の あいだ ごとに 出ない（%s）" % [id, hops_seen])
	if _ep_done:
		_info("cleared %s in %.1fs (sim) / %.1fs (real); scenes=%d stars=%d" % [id, total, (Time.get_ticks_msec() - t0) / 1000.0, _scene_clears, SaveData.stars(id)])
		# 「みつけた ものしりカード」は セーブ しだい（はじめて みつけた ときだけ）。ここでは のぞいて くらべ、出る・出ないは _check_cards_phase が 見る
		var got := _phases_at_end.filter(func(p): return p != "cards")
		if got != expect:
			_fail("%s: phases %s != %s" % [id, got, expect])
		if _scene_clears != ep["scenes"].size():
			_fail("%s: %d scenes cleared, expected %d" % [id, _scene_clears, ep["scenes"].size()])
		if not SaveData.is_cleared(id) or SaveData.stars(id) < 1 or not SaveData.card_seen(id, "karte") or not SaveData.resume().is_empty():
			_fail("%s: clear／karte が 記録されていない、または つづきが 残っている" % id)
		if SaveData.star_flags(id)[2] != (quiz_before or quiz_right):
			_fail("%s: クイズの ほしが ちがう（%s を えらんだ）" % [id, "正解" if quiz_right else "はずれ"])
		for sc in ep["scenes"]:
			if not SaveData.card_seen(sc["place"], "stage") or not SaveData.card_seen(sc["place"], "summary"):
				_fail("%s: 場所 %s の カード（stage／summary）が ずかんに 入って いない" % [id, sc["place"]])
		if Game.level != null or get_tree().paused:
			_fail("%s: おわった あとに level／pause が のこっている" % id)
		# 主ボタンは「つぎの カルテへ ▶」（次が ある とき）。押した あと 次の 話の そうだんに いる こと
		var next := EpisodeDB.next_id(id)
		await get_tree().process_frame
		if next != "" and (Game.episode.get("id", "") != next or Game.phase != "consult"):
			_fail("%s: 「つぎの カルテへ」で %s が 始まらない（%s %s）" % [id, next, Game.episode.get("id", ""), Game.phase])
		if next == "" and (not Game.episode.is_empty() or not (Game.screen() is SelectScreen)):
			_fail("%s: さいごの 話の あと カルテえらびに もどらない" % id)
	await get_tree().process_frame


## たびの 画面：この 話の 患者・入口／出口・道・ピコの ひとこと。ボタンに フォーカス
func _check_journey_screen(scr, ep: Dictionary) -> void:
	var id: String = ep["id"]
	var mode: String = scr.mode
	var where := "%s %s" % [id, mode]
	if mode != Game.phase or scr.ep["id"] != id:
		_fail("%s: たびの 画面の 形が ちがう（%s／%s）" % [where, mode, Game.phase])
		return
	var ways: Dictionary = EpisodeDB.ENTRANCES if mode == "enter" else EpisodeDB.EXITS
	var way_id: String = ep.get(mode, {}).get("way", "")
	if not ways.has(way_id):
		return   # データの まちがいは validate() が 知らせる（画面は こわれずに 出る）
	if scr.j["way"] != ways[way_id]:
		_fail("%s: 入口／出口が データと ちがう" % where)
	var place: String = ep["scenes"][0 if mode == "enter" else ep["scenes"].size() - 1]["place"]
	var pts: PackedVector2Array = scr.path_points()
	var outside: Vector2 = scr._map.to_local_pos(ways[way_id]["out"][-1])
	var inner: Vector2 = scr._map.point(place)
	var first := pts[0]
	var last := pts[pts.size() - 1]
	if mode == "enter" and (first.distance_to(outside) > 1.0 or last.distance_to(inner) > 1.0):
		_fail("%s: ミクロごうが 外 → %s に 行かない（%s → %s）" % [where, place, first, last])
	if mode == "exit" and (first.distance_to(inner) > 1.0 or last.distance_to(outside) > 1.0):
		_fail("%s: ミクロごうが %s → 外 に 行かない（%s → %s）" % [where, place, first, last])
	var texts: Array = scr.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return String(l.text).replace(T.WJ, ""))
	for want in [ep[mode].get("say", ""), EpisodeDB.speaker(ep["patient"])["name"]]:
		if not texts.has(want):
			_fail("%s: 画面に「%s」が ない" % [where, want])
	if get_viewport().gui_get_focus_owner() != scr.button:
		_fail("%s: ボタンに フォーカスが ない" % where)
	if Game.touch_controls != null and is_instance_valid(Game.touch_controls) and Game.touch_controls.visible:
		_fail("%s: タッチの ボタンが 画面の 上に のこって いる" % where)
	# exit：とおった みち（入口から さいごの 場所まで の 場所の ならび）
	if mode == "exit" and (scr.route == null or scr.route.places != EpisodeDB.stops(ep) or not scr.route.done or not texts.has("とおった みち")):
		_fail("%s: 出口の 画面に とおった みちが ない" % where)
	# enter：とおりみちを とばす は クリアずみで とおりみちが ある 話だけ（はじめて 遊ぶ ときは 出ない）
	if mode == "enter" and (scr.skip_button != null) != (SaveData.is_cleared(id) and EpisodeDB.has_pass(ep)):
		_fail("%s: 「とおりみちを とばす」の 出かたが ちがう" % where)


## とおりみちの Level：てき・ボス・いけ・ドア・しんけい・なかま・ミッションの ひろいものが 出ない。ミッションは ゴールだけ、ゴールは はじめから 開く
func _check_pass_level(lvl, where: String) -> void:
	for m in lvl.markers:
		var kind: String = m["kind"]
		if not Level.PASS_KEEP.has(kind) and not (kind == "pickup" and Level._kind_and_index(m["rest"], "")["kind"] == "heart_item"):
			_fail("%s: とおりみちに %s が 出る" % [where, m["name"]])
	for c in lvl.get_children():
		if c is Enemy or c is Boss or c is HazardPool or c is ValveGate or c is Neuron or c is Friend or c is DeliverZone or (c is Pickup and c.get("kind") != "heart_item"):
			_fail("%s: とおりみちに %s が いる" % [where, c.name])
	if lvl.missions.size() != 1 or not lvl.missions[0].is_reach():
		_fail("%s: とおりみちの ミッションが ゴールだけで ない（%s）" % [where, _mission_state(lvl)])
	if lvl.goal == null or lvl.goal.locked:
		_fail("%s: とおりみちの ゴールが はじめから 開いて いない" % where)
	_check_no_flags(lvl, where)
	if not lvl.data_warnings.is_empty():
		_fail("%s: %s" % [where, lvl.data_warnings])


## みちの ちず：from（おえた 場面）から to（つぎの 場面）へ。いま ここ／つぎは ここ・とおる 場所の ならび・ピコの ひとこと
func _check_hop_screen(scr, ep: Dictionary, skipping: bool) -> void:
	var id: String = ep["id"]
	var where := "%s hop%d" % [id, scr.from]
	var want_to := EpisodeDB.next_scene(ep, scr.from, skipping)
	if scr.to != want_to or Game.phase != "hop" or scr.ep["id"] != id:
		_fail("%s: みちの ちずの つぎの 場面が ちがう（%d。%d の はず）" % [where, scr.to, want_to])
		return
	if get_viewport().gui_get_focus_owner() != scr.button:
		_fail("%s: ボタンに フォーカスが ない" % where)
	var texts: Array = scr.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return String(l.text).replace(T.WJ, ""))
	var want_say: String = EpisodeDB.hop_say(ep, scr.from, scr.to)
	if EpisodeDB.is_pass(ep, scr.from) and not want_say.begins_with(String(ep["scenes"][scr.from]["say"])):
		_fail("%s: とおりみちの あとの ひとことが その say で はじまらない" % where)
	# つぎの 場所の だん（D2）：2 だんめ いじょうなら だんの しるしと その だんの 新しい こと（twist）
	var hstep := EpisodeDB.hop_step(ep, scr.to)
	if scr.line.pips != hstep or (hstep >= 2) != (scr.line.pip_box != null):
		_fail("%s: だんの しるしが ちがう（%d。%d の はず）" % [where, scr.line.pips, hstep])
	var tw := EpisodeDB.hop_twist(ep, scr.to)
	if hstep >= 2 and (tw == "" or not want_say.ends_with(tw)):
		_fail("%s: 2 だんめ いじょうの 場所の 前で 新しい こと（twist）を いわない" % where)
	_hop_log.append("%s step=%d twist=%s stamp=%s" % [where, hstep, tw != "", scr.stamp])
	# スタンプ（D1）：とおる 遊びの けっかが ある 場面の あと。ことばは けっかの tier の ことば
	var lp: Dictionary = Game.last_pass
	if scr.from >= 0 and not lp.is_empty() and int(lp["scene"]) == scr.from:
		if scr.stamp_label == null or String(scr.stamp_label.text).replace(T.WJ, "") != EpisodeDB.result_word(lp["result"]):
			_fail("%s: スタンプが ない／ことばが ちがう（%s）" % [where, lp["result"]])
		if SaveData.pass_best(id, scr.from).is_empty():
			_fail("%s: けっかが セーブに ない" % where)
	for want in [want_say, "いま ここ", "つぎは ここ"]:
		if not texts.has(want):
			_fail("%s: 画面に「%s」が ない" % [where, want])
	if not HopScreen.say_fits(want_say):
		_fail("%s: ピコの ひとことが ふきだしに 入らない：%s" % [where, want_say])
	# とおる 場所の ならび：場面の 順。いまの 場所と つぎの 場所
	# とばした ときは 入口（さいしょの 場所）が いま ここ（地図の「いま ここ」と そろう）
	var line = scr.line
	var want_cur: int = scr.from
	if scr.from < 0 and EpisodeDB.stops(ep)[0] == EpisodeDB.trip(ep)["entry"]:
		want_cur = 0
	if line.places != EpisodeDB.stops(ep) or line.current != want_cur or line.next != scr.to:
		_fail("%s: とおる 場所の ならびが ちがう（%s %d→%d）" % [where, line.places, line.current, line.next])
	for i in line.names.size():
		var st := StageDB.get_stage(line.places[i])
		if line.names[i].text != st["name"]:
			_fail("%s: ならびの %d ばんめが「%s」" % [where, i, line.names[i].text])
	# ミクロごうは いまの 点から つぎの 場所へ（地図の 上）
	var pts: PackedVector2Array = scr.hop_points()
	var to_pt: Vector2 = scr._map.point(ep["scenes"][scr.to]["place"])
	if pts[pts.size() - 1].distance_to(to_pt) > 1.0:
		_fail("%s: ミクロごうが つぎの 場所へ 行かない" % where)
	if scr.from >= 0 and pts[0].distance_to(scr._map.point(ep["scenes"][scr.from]["place"])) > 1.0:
		_fail("%s: ミクロごうが いまの 場所から 出ない" % where)
	if Game.touch_controls != null and is_instance_valid(Game.touch_controls) and Game.touch_controls.visible:
		_fail("%s: タッチの ボタンが 画面の 上に のこって いる" % where)


## 遊びなおしの「とおりみちを とばす」：はじめての 話には 出ない。クリアずみで とおりみちが ある 話だけ。
## フォーカスは ふつうの ボタン。押すと みちの ちず（入口 → さいしょの ふつうの 場面）が 1 回 出て、その 場面へ
func _check_skip() -> void:
	_info("=== skip ===")
	var ep := EpisodeDB.get_episode("ep02")
	var id: String = ep["id"]
	var was_cleared := SaveData.is_cleared(id)
	SaveData.data["episodes"].erase(id)
	Game.start_episode(id, "enter")
	await _wait_focus()
	var jr := Game.screen()
	if not (jr is JourneyScreen) or jr.skip_button != null:
		_fail("skip: はじめての 話に「とおりみちを とばす」が 出る")
	# とおりみちが ない 話（ep01）は クリアずみでも 出ない
	SaveData.record_clear("ep01")
	Game.start_episode("ep01", "enter")
	await _wait_focus()
	if Game.screen().skip_button != null:
		_fail("skip: とおりみちの ない ep01 に「とおりみちを とばす」が 出る")
	SaveData.record_clear(id)
	_phases.clear()
	Game.start_episode(id, "enter")
	await _wait_focus()
	jr = Game.screen()
	if not (jr is JourneyScreen) or jr.skip_button == null:
		_fail("skip: クリアずみの %s に「とおりみちを とばす」が ない" % id)
		return
	if get_viewport().gui_get_focus_owner() != jr.button:
		_fail("skip: フォーカスが ふつうの ボタンに ない")
	_check_screen(jr, "skip enter")
	jr.skip_button.pressed.emit()
	await _wait_focus()
	var h := Game.screen()
	var first := EpisodeDB.next_scene(ep, -1, true)
	if not (h is HopScreen) or h.from != -1 or h.to != first:
		_fail("skip: とばしても みちの ちず（入口 → 場面 %d）が 出ない" % first)
		return
	_check_screen(h, "skip hop")
	_check_hop_screen(h, ep, true)
	# みちは 入口から：とばした 場所も ならびに ある
	if h.hop_points()[0].distance_to(h._map.point(EpisodeDB.ENTRANCES[ep["enter"]["way"]]["at"])) > 1.0:
		_fail("skip: みちの ちずが 入口から 始まらない")
	h.button.pressed.emit()
	await get_tree().process_frame
	if Game.phase != "scene" or Game.scene_index != first or Game.level == null:
		_fail("skip: みちの ちずの あと 場面 %d に 入らない（%s %d）" % [first, Game.phase, Game.scene_index])
	if _phases != ["enter", "hop-1", "scene%d" % first]:
		_fail("skip: 流れが ちがう（%s）" % [_phases])
	# この あとも とおりみちは とばす（ep03：い（胃）→ ちょう は そのまま。ep02 は い（胃）が さいご）
	if not await _play_until(func(): return Game.phase != "scene", MAX_SCENE_SECONDS):
		_fail("skip: 場面 %d が おわらない" % first)
	if not await _play_until(func(): return Game.phase == "scene" and Game.scene_index > first, MAX_UI_SECONDS):
		_fail("skip: つぎの 場面に 進まない（%s）" % Game.phase)
	elif EpisodeDB.is_pass(ep, Game.scene_index):
		_fail("skip: とばす はずの とおりみちに 入った")
	Game.show_episode_select()
	if not was_cleared:
		SaveData.data["episodes"].erase(id)
	await get_tree().process_frame


## 入口・出口の ひとことは たびの 画面だけに 出る（よそう・カルテには 出さない ＝ 2 回 読ませない）
func _check_no_dup(scr: Control, ep: Dictionary, where: String) -> void:
	for n in scr.find_children("*", "Label", true, false):
		if not n.is_visible_in_tree():
			continue
		var t := String(n.text).replace(T.WJ, "")
		for m in ["enter", "exit"]:
			if t == ep.get(m, {}).get("say", "—") and not (scr is JourneyScreen and scr.mode == m):
				_fail("%s: %s の ひとことが ほかの 画面にも 出て いる：%s" % [where, m, t])


## 場面の クリアの しゅんかん：ふつうの 場面は「やったね！」の 札と ほし（HUD の 部品。ポップアップで ない）、とおりみちは 何も 足さない。
## 札と ほしは ハート・題・ピコの ふきだし（クリアの ひとこと）・ポーズ・タッチの ボタン・カードの しらせ・船に 重ならない。
## 話の さいごの 場面だけ 題の 顔が げんきな 顔
func _check_celebration(lvl, where: String) -> void:
	var hud = Game.hud
	if hud == null or not is_instance_valid(hud):
		return
	var banner: Control = hud.clear_banner()
	if hud.party_waiting():
		_fail("%s: クリアから 3 コマ たっても おいわいが 出ない" % where)
	if lvl.is_pass():
		if banner != null:
			_fail("%s: とおりみちで「やったね！」の 札が 出た" % where)
		return
	if banner == null:
		_fail("%s: クリアの「やったね！」の 札が ない" % where)
		return
	var want := "happy" if lvl.is_last_scene() else "sick"
	if hud.title_mood != want:
		_fail("%s: クリアの ときの 題の 顔が %s（%s の はず）" % [where, hud.title_mood, want])
	var rects: Dictionary = hud.hud_rects()
	var party: Dictionary = {}
	var others: Dictionary = {}
	for k in rects:
		if k == "clear" or String(k).begins_with("sparkle"):
			party[k] = rects[k]
		elif k != "missions":   # ミッションの わくは おいわいで うすく 消える
			others[k] = rects[k]
	var chip: Control = hud.card_chip()
	if chip != null:
		others["chip"] = chip.get_global_rect()
	# 船：船の まわり 1.4 m の はこを 画面に うつした 四角
	var cam := get_viewport().get_camera_3d()
	if cam != null and lvl.player != null:
		var c: Vector3 = lvl.player.global_position + Vector3.UP * 0.3
		var sr := Rect2()
		var first := true
		for i in 8:
			var q := c + Vector3(0.7 if i & 1 else -0.7, 0.6 if i & 2 else -0.5, 0.7 if i & 4 else -0.7)
			if cam.is_position_behind(q):
				continue
			var pp := cam.unproject_position(q)
			sr = Rect2(pp, Vector2.ZERO) if first else sr.expand(pp)
			first = false
		if not first:
			others["ship"] = sr.grow(-10.0)
	var view := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	for k in party:
		if not view.encloses(party[k]) and k == "clear":
			_fail("%s: 「やったね！」の 札が 画面の 外 %s" % [where, party[k]])
		for o in others:
			if (party[k] as Rect2).intersects(others[o]):
				_fail("%s: おいわいの %s %s が %s %s に 重なる" % [where, k, party[k], o, others[o]])
	if party.size() < 5:
		_fail("%s: おいわいの ほしが %d こ しか 出ない（ほかの 部品を よけて）" % [where, party.size() - 1])
	_info("%s: おいわい ほし %d こ、札 %s、船 %s" % [where, party.size() - 1, party.get("clear"), others.get("ship")])
	_check_texts(banner, where + " おいわい")


# ---------------------------------------------------------------- ものしりカード
## 場面が 動いて いる あいだ：ゲームが 止まって いない（ポーズメニュー いがい）・カードの ポップアップが 無い。
## みつけた しらせは HUD の 部品（ハート・題・ミッション・ピコ・ポーズ・ポケット・てびき・タッチの ボタン）に 重ならない
## なかまの 顔：FaceBefore（ふだんの 目と 口）は おうえん まで、MouthHappy（うれしい 顔）は おうえん から 見える。
## 遊びの あいだ 毎 フレーム 見る。はっけっきゅう（はい）は 両方の ノードが あり、前と あとの 両方を 見た ことを たしかめる
var _face_seen := {}      # "before"／"after" → 見た なかまの 数（フレーム）
var _face_bad := ""


func _watch_faces(lvl, where: String) -> void:
	for f in get_tree().get_nodes_in_group("friend"):
		if not (f is Friend) or not lvl.is_ancestor_of(f) or f.model == null:
			continue
		var before: Node3D = f.model.find_child("FaceBefore", true, false)
		var happy: Node3D = f.model.find_child("MouthHappy", true, false)
		if before == null or happy == null:
			continue
		var key := "after" if f.is_cheered else "before"
		_face_seen[key] = int(_face_seen.get(key, 0)) + 1
		if _face_bad == "" and (before.visible == f.is_cheered or happy.visible != f.is_cheered):
			_face_bad = "%s: %s（おうえん %s）の 顔が ちがう：FaceBefore %s、MouthHappy %s" % [where, f.kind, f.is_cheered, before.visible, happy.visible]


func _report_faces(where: String, must_see: bool) -> void:
	if _face_bad != "":
		_fail("friend face: " + _face_bad)
	elif must_see and (int(_face_seen.get("before", 0)) == 0 or int(_face_seen.get("after", 0)) == 0):
		_fail("friend face: %s で おうえんの 前と あとの 顔を 両方 見て いない（%s）" % [where, _face_seen])
	elif not _face_seen.is_empty():
		_info("friend face: %s ok（前 %d・あと %d フレーム×なかま）" % [where, int(_face_seen.get("before", 0)), int(_face_seen.get("after", 0))])
	_face_seen = {}
	_face_bad = ""


func _watch_cards(lvl, where: String) -> void:
	if not lvl.started or lvl.finished:
		return
	var popup := false
	for c in Game.overlay_layer.get_children():
		if c is CardPopup:
			popup = true
	var paused := get_tree().paused and Game.overlay_layer.get_node_or_null("PauseMenu") == null
	if (popup or paused or Game.is_popup_open()) and not _card_stop_seen.has(where):
		_card_stop_seen[where] = true
		_fail("%s: 場面の とちゅうで %s" % [where, "カードが ひらいた" if popup or Game.is_popup_open() else "ゲームが 止まった"])
	var chip: Control = Game.hud.card_chip() if Game.hud != null and is_instance_valid(Game.hud) else null
	if chip != null and chip.modulate.a > 0.5 and not _chips_checked.has(chip.get_instance_id()):
		_chips_checked[chip.get_instance_id()] = true
		_chips_seen += 1
		_check_chip(chip, where)


## しらせ 1 つ：絵と だいめいが あり、本文は 無い。画面の 中で、HUD の 部品に 重ならない
func _check_chip(chip: Control, where: String) -> void:
	var r := chip.get_global_rect()
	var view := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	if Game.hud.chip_waiting():
		_fail("%s: カードの しらせが かくれて まって いる（置く ところが 無い。船 %s）" % [where, Game.hud.ship_rect()])
	if not view.encloses(r):
		_fail("%s: カードの しらせが 画面の 外（%s）" % [where, r])
	var rects: Dictionary = Game.hud.hud_rects()
	for k in rects:
		if r.intersects(rects[k]):
			_fail("%s: カードの しらせ %s が %s %s に 重なる" % [where, r, k, rects[k]])
	var labels := chip.find_children("*", "Label", true, false)
	if labels.size() != 2 or String(labels[1].text) == "":
		_fail("%s: カードの しらせに だいめいが ない" % where)
	_check_texts(chip, where + " しらせ")


## フェーズが かわった：「みつけた ものしりカード」は 出る はずの ときだけ 出る
func _check_cards_phase(p: String, _i: int) -> void:
	if p == "cards":
		_cards_screens += 1
		if not _cards_pending:
			_fail("%s: 「みつけた ものしりカード」が 出ては いけない ときに 出た（とおりみち／新しい カード なし）" % Game.episode.get("id", "?"))
		# ボタンの 画面：場面（ボス）の 曲の まま に しない（あとの はなしと 同じ 曲）
		var want_m := Sfx.phase_music("after")
		if want_m != "" and Sfx._bgm_name != want_m:
			_fail("%s: 「みつけた ものしりカード」の 曲が %s（%s の はず）" % [Game.episode.get("id", "?"), Sfx._bgm_name, want_m])
		_cards_pending = false
	elif _cards_pending and p in ["after", "hop", "exit", "karte", "consult"]:
		_fail("%s: 新しい カード %s を みつけたのに「みつけた ものしりカード」が 出ない（%s へ）" % [Game.episode.get("id", "?"), _cards_want, p])
		_cards_pending = false


## 「みつけた ものしりカード」の 画面（カルテの 流れの 中）：みつけた カードが ならび、主ボタンに フォーカス
func _check_cards_found(scr, fo: Control, where: String) -> void:
	if scr.has_meta("checked"):
		return
	scr.set_meta("checked", true)
	if fo != scr.button:
		_fail("%s: 主ボタンに フォーカスが ない（%s）" % [where, _ctl_name(fo)])
	var want := _cards_want.duplicate()
	if scr.keys != want:
		_fail("%s: ならんだ カード %s が みつけた カード %s と ちがう" % [where, scr.keys, want])
	if not scr.keys.has("stage") and not SaveData.card_seen(scr.stage_id, "stage"):
		_fail("%s: 場所の カード（stage）が ない" % where)
	for k in scr.keys:
		if not SaveData.card_seen(scr.stage_id, k):
			_fail("%s: %s が ずかんに 入って いない" % [where, k])
	_info("  %s: %d cards %s" % [where, scr.keys.size(), scr.keys])


## いちばん 多い 形・矢印・タイルを 開いて もどる・決定で 進む・そこで やめた ときの つづきから・古い セーブ
func _check_cards_screen() -> void:
	_info("=== cards screen ===")
	var keep: Dictionary = SaveData.data.duplicate(true)
	# 1. どの 場所も、全部の カード ＋ stage を ならべて 入る（場面で みつかる いちばん 多い 数は これ いか）
	var most := ""
	var most_n := 0
	for sid in StageDB.stage_ids():
		var keys: Array = StageDB.get_stage(sid)["cards"].keys().filter(func(k): return k != "stage")
		keys.append("stage")
		var scr = CardsScreen.new()
		scr.setup(sid, keys)
		Game._set_screen(scr)
		await _wait_focus()
		_check_screen(scr, "cards " + sid)
		if get_viewport().gui_get_focus_owner() != scr.button:
			_fail("cards %s: 主ボタンに フォーカスが ない" % sid)
		if keys.size() > most_n:
			most_n = keys.size()
			most = sid
	_info("cards screen: most %d (%s), max %d" % [most_n, most, CardsScreen.MAX_ALL])
	# 2. 本物の 入力：上 → さいごの タイル、ひだり → その まえ、決定 → カードが ひらく、決定 → とじて 同じ タイルへ、下 → 主ボタン、決定 → 進む
	SaveData.reset()
	var keys2: Array = StageDB.get_stage(most)["cards"].keys().filter(func(k): return k != "stage")
	keys2.append("stage")
	for k in keys2:
		SaveData.find_card(most, k)
	var scr = CardsScreen.new()
	scr.setup(most, keys2)
	var done := [false]
	scr.finished.connect(func(): done[0] = true)
	Game._set_screen(scr)
	await _wait_focus()
	var n: int = scr.tiles.size()
	await _tap_expect("ui_up", scr.tiles[n - 1], "みつけた カード 主ボタン")
	if scr.rows == 2:
		# 2 列（7 まい いじょう）：下の 列の 上は 上の 列、上の 列の 上は とまる、下へ もどる
		var above: Control = scr.tiles[n - 1].get_node(scr.tiles[n - 1].focus_neighbor_top)
		if above == scr.tiles[n - 1] or above.position.y >= scr.tiles[n - 1].position.y:
			_fail("cards: 2 列の 下の 列の 上が 上の 列で ない（%s）" % _ctl_name(above))
		await _tap_expect("ui_up", above, "みつけた カード 下の 列")
		await _tap_expect("ui_up", above, "みつけた カード 上の 列")
		await _tap_expect("ui_down", scr.tiles[n - 1], "みつけた カード 上の 列")
	else:
		await _tap_expect("ui_up", scr.tiles[n - 1], "みつけた カード タイル")
	await _tap_expect("ui_left", scr.tiles[n - 2], "みつけた カード タイル")
	var k2: String = keys2[n - 2]
	if not SaveData.card_is_new(most, k2):
		_fail("cards: みつけた カードに まだ 開いて いない しるしが ない")
	await _tap("ui_accept")
	var t := 0.0
	while t < 5.0 and (scr.popup == null or scr.popup.button().disabled):
		await get_tree().process_frame
		t += get_process_delta_time()
	if scr.popup == null:
		_fail("cards: タイルを 決定で 押しても カードが ひらかない")
	else:
		if get_viewport().gui_get_focus_owner() != scr.popup.button():
			_fail("cards: ひらいた カードの ボタンに フォーカスが ない")
		_check_texts(scr.popup, "cards popup")
		_check_layout(scr.popup, "cards popup")
		# うしろの「つぎへ」は カードの わくの 下に 帯で 見えない（かくれて いる）
		if scr.button.is_visible_in_tree():
			_fail("cards: カードを 開いて いる あいだも うしろの「つぎへ」が 見える")
		# 矢印で 下の 画面へ 出て いかない
		await _tap_expect("ui_down", scr.popup.button(), "ひらいた カード")
		await _tap_expect("ui_right", scr.popup.button(), "ひらいた カード")
		await _tap("ui_accept")
		t = 0.0
		while t < 5.0 and (scr.popup != null or scr.locked()):
			await get_tree().process_frame
			t += get_process_delta_time()
		if scr.popup != null or Game.screen() != scr:
			_fail("cards: カードを とじても もどらない")
		if not scr.button.is_visible_in_tree():
			_fail("cards: カードを とじても「つぎへ」が 出ない")
		if get_viewport().gui_get_focus_owner() != scr.tiles[n - 2]:
			_fail("cards: カードを とじた あと 同じ タイルに フォーカスが もどらない（%s）" % _ctl_name(get_viewport().gui_get_focus_owner()))
		if SaveData.card_is_new(most, k2) or not SaveData.card_is_new(most, keys2[0]):
			_fail("cards: 開いた カードだけ しるしが 消える はず")
	if done[0]:
		_fail("cards: タイルを 押しただけで 進んだ")
	await _tap_expect("ui_down", scr.button, "みつけた カード タイル")
	await _tap("ui_accept")
	await get_tree().process_frame
	if not done[0]:
		_fail("cards: 主ボタンを 決定で 押しても 進まない")
	# 3. ずかん：開いて いない カードに しるし、開いた カードには ない
	Game.show_zukan()
	for i in 5:
		await get_tree().process_frame
	var z := Game.screen()
	if not (z is ZukanScreen) or not z.new_marks.has(SaveData.card_key(most, keys2[0])) or z.new_marks.has(SaveData.card_key(most, k2)):
		_fail("cards: ずかんの まだ 開いて いない しるしが ちがう（%s）" % (z.new_marks.keys() if z is ZukanScreen else "なし"))
	# 4. 古い セーブ（cards_new が 無い）：見た カードは 見た まま（しるし なし）。cards_new の まちがいは すてる
	_write('{"version":3,"cards_seen":["mouth/stage","mouth/mushiba"]}')
	SaveData.load_data()
	if not SaveData.card_seen("mouth", "mushiba") or SaveData.card_is_new("mouth", "mushiba") or SaveData.card_is_new("mouth", "stage"):
		_fail("cards: 古い セーブの 見た カードが 見た ままで ない")
	_write('{"version":3,"cards_seen":["mouth/stage"],"cards_new":["mouth/stage","mouth/tooth",7]}')
	SaveData.load_data()
	if not SaveData.card_is_new("mouth", "stage") or SaveData.card_is_new("mouth", "tooth") or SaveData.data["cards_new"].size() != 1:
		_fail("cards: cards_new の 読みこみが ちがう（%s）" % [SaveData.data["cards_new"]])
	# 5. 「みつけた ものしりカード」で やめた：つづきから は その 場面の あとの はなし（→ みちの ちず → つぎの 場面）。カードは ずかんに ある
	var ep_id := ""
	var at := -1
	for e in EpisodeDB.EPISODES:
		for i in e["scenes"].size() - 1:
			if ep_id == "" and not EpisodeDB.is_pass(e, i):
				ep_id = e["id"]
				at = i
	if ep_id != "":
		var ep := EpisodeDB.get_episode(ep_id)
		SaveData.reset()
		SaveData.data["opening_seen"] = true
		for prev in EpisodeDB.ids():   # この 話が 開いて いる ように（カルテえらびの 主ボタンが「つづきから」に なる）
			if prev == ep_id:
				break
			SaveData.record_clear(prev)
		Game.start_episode(ep_id, "scene", at)
		if not await _play_until(func(): return Game.phase == "cards" or (Game.phase != "scene" and Game.phase != ""), MAX_SCENE_SECONDS):
			_fail("cards resume: 場面が おわらない")
		elif Game.phase != "cards":
			_fail("cards resume: %s 場面 %d の あとに「みつけた ものしりカード」が 出ない（%s）" % [ep_id, at, Game.phase])
		else:
			await _wait_focus()
			var cs = Game.screen()
			var found: Array = cs.keys.duplicate()
			var csid: String = cs.stage_id
			Game.show_episode_select()   # ここで やめた（アプリを とじて また 開いた ときと 同じ）
			await _wait_focus()
			var r := SaveData.resume()
			if r.get("ep", "") != ep_id or int(r.get("cleared", 0)) != at + 1:
				_fail("cards resume: つづきが ちがう（%s）" % r)
			var sel := Game.screen()
			if not (sel is SelectScreen) or not sel.main_is_resume or _focused_button(sel) != sel.main_btn:
				_fail("cards resume: カルテえらびの 主ボタンが「つづきから」で ない")
			for k in found:
				if not SaveData.card_seen(csid, k) or not SaveData.card_is_new(csid, k):
					_fail("cards resume: %s が ずかんに 新しい カードとして 入って いない" % k)
			_phases.clear()
			if not await _play_until(func(): return Game.phase == "scene" and Game.level != null and Game.level.started, MAX_UI_SECONDS, "cards resume"):
				_fail("cards resume: つづきから 場面に 入れない（%s）" % Game.phase)
			var want: Array = (["after%d" % at] if not EpisodeDB.after_lines(ep, at, "").is_empty() else []) + ["hop%d" % at, "scene%d" % EpisodeDB.next_scene(ep, at, false)]
			if _phases != want:
				_fail("cards resume: つづきからの 流れが ちがう（%s。%s の はず）" % [_phases, want])
			else:
				_info("cards resume %s: quit on cards after scene %d -> %s" % [ep_id, at, _phases])
			Game.show_episode_select()
	# 6. 場面の とちゅうで みつけた しらせ（タッチの ボタン あり）：HUD の 部品に 重ならない。ピコの ながい 文が 出て いても
	# [タッチ, 場所, カード, はじめての そうじゅうの てびき]：ながい だいめい（かぜウイルスだいおう）・てびきの みぎ
	for cfg in [[true, "lungs", "boss_virus", false], [false, "lungs", "boss_virus", false], [true, "mouth", "stage", true], [false, "mouth", "mushiba", true]]:
		var touch_on: bool = cfg[0]
		SaveData.reset()
		SaveData.set_setting("volume", 0.0)
		SaveData.set_setting("touch", "on" if touch_on else "off")
		SaveData.data["steer_guide_seen"] = not cfg[3]
		Game.start_stage(cfg[1])
		for i in 30:
			await get_tree().process_frame
		var where := "chip %s %s touch=%s guide=%s" % [cfg[1], cfg[2], touch_on, cfg[3]]
		if cfg[3] and Game.hud.get_node_or_null("SteerGuide") == null:
			_fail("%s: てびきが 出て いない" % where)
		# ピコの いちばん ながい ふきだし（4 行）でも 重ならない
		Game.say("これは とても ながい ひとことの ためしだよ。しらせと かさならないか みるよ。もう すこし ながく して、4 ぎょうに なるかな？ まだ まだ つづくよ。", 5.0)
		Game.find_card(cfg[1], cfg[2])
		for i in 10:
			await get_tree().process_frame
		var chip: Control = Game.hud.card_chip()
		if chip == null:
			_fail("%s: しらせが 出ない" % where)
		else:
			_check_chip(chip, where)
			_info("%s: %s; hud %s" % [where, chip.get_global_rect(), Game.hud.hud_rects()])
		# てびきの ない ときは、どの カードの だいめいも 字を 小さく せずに 入る（ちいさい 字は 6 さいには 読みにくい）
		if not cfg[3]:
			for sid in StageDB.stage_ids():
				for ck in StageDB.get_stage(sid)["cards"].keys():
					Game.hud.show_card_chip(StageDB.card(sid, ck), ck, sid)
					await get_tree().process_frame
					var c2: Control = Game.hud.card_chip()
					var tl: Label = c2.find_child("Title", true, false) if c2 != null else null
					if tl == null:
						_fail("%s %s/%s: しらせが 出ない" % [where, sid, ck])
						continue
					if tl.get_theme_font_size("font_size") < Game.HudScene.CHIP_TITLE_SIZE:
						_fail("%s %s/%s: だいめいの 字が 小さく なった（%d）" % [where, sid, ck, tl.get_theme_font_size("font_size")])
					_check_chip(c2, "%s %s/%s" % [where, sid, ck])
		if get_tree().paused:
			_fail("%s: しらせで ゲームが 止まった" % where)
	Game.show_episode_select()
	SaveData.data = keep
	SaveData.save()
	await get_tree().process_frame


# ---------------------------------------------------------------- 5. 画面の 行き来
## 画面の フォーカス中の ボタンを 押しつづける（cond が true に なる まで）。場面は 自動操縦
func _play_until(cond: Callable, max_seconds: float, where := "") -> bool:
	var t := 0.0
	while t < max_seconds:
		if cond.call():
			return true
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var lvl = Game.level
		if lvl != null and is_instance_valid(lvl):
			if lvl.started and not lvl.finished:
				Autopilot.drive(lvl, get_tree())
			continue
		var scr := Game.screen()
		var fo := _focused_button(scr)
		if fo != null:
			if where != "":
				_check_screen(scr, where)
			fo.pressed.emit()
	return cond.call()


## 画面が 出て、押せる ボタンに フォーカスが 入る まで 待つ
func _wait_focus() -> void:
	for i in 60:
		if _focused_button(Game.screen()) == null:
			await get_tree().physics_frame


## タイトル：「はじめる」に フォーカスが あり、押すと カルテえらびに 行く
func _check_title() -> void:
	Game.show_title()
	for i in 5:
		await get_tree().process_frame
	var scr := Game.screen()
	var fo := get_viewport().gui_get_focus_owner()
	if not (scr is TitleScreen) or not (fo is Button) or not scr.is_ancestor_of(fo):
		_fail("title: タイトルの ボタンに フォーカスが ない")
		return
	_check_texts(scr, "title")
	_check_layout(scr, "title")
	(fo as Button).pressed.emit()
	await get_tree().process_frame
	if not (Game.screen() is SelectScreen):
		_fail("title: 「はじめる」で カルテえらびに 行かない")


## タイトルの「きろくを けす」の かくにん画面：もどる（Esc の キー）で「やめる」と 同じに とじる。
## フォーカスは 開いた ボタンへ もどり、なにも けさない。画面が 開いて いない ときの Esc は 前と 同じ（タイトルの まま）。
func _check_title_escape() -> void:
	SaveData.record_clear("ep01")
	Game.show_title()
	for i in 5:
		await get_tree().process_frame
	var scr = Game.screen()
	if not (scr is TitleScreen) or scr.reset_button == null:
		_fail("title esc: タイトルの「きろくを けす」が ない")
		return
	scr.reset_button.grab_focus()
	await _tap("ui_accept")
	if scr.reset_dialog == null:
		_fail("title esc: 「きろくを けす」を おしても かくにん画面が 出ない")
		return
	var fo := get_viewport().gui_get_focus_owner()
	if not (fo is Button) or not scr.reset_dialog.is_ancestor_of(fo):
		_fail("title esc: かくにん画面の ボタンに フォーカスが ない")
	var dlg: Control = scr.reset_dialog
	await _tap_key(KEY_ESCAPE)
	await get_tree().process_frame
	if not is_instance_valid(scr) or Game.screen() != scr:
		_fail("title esc: かくにん画面で Esc を おしたら タイトルから 出た")
		return
	if scr.reset_dialog != null or is_instance_valid(dlg):
		_fail("title esc: かくにん画面で Esc を おしても とじない")
	elif get_viewport().gui_get_focus_owner() != scr.reset_button:
		_fail("title esc: とじた あと フォーカスが「きろくを けす」に もどらない（%s）" % _ctl_name(get_viewport().gui_get_focus_owner()))
	if not SaveData.is_cleared("ep01"):
		_fail("title esc: Esc で きろくが きえた")
	# かくにん画面が ない ときの Esc：前と 同じ（タイトルの まま、なにも けさない）
	await _tap_key(KEY_ESCAPE)
	if Game.screen() != scr or not SaveData.is_cleared("ep01"):
		_fail("title esc: かくにん画面が ない ときの Esc で タイトルから 出たか きろくが きえた")
	else:
		_info("title esc: dialog closed by Esc, focus back on the button, save kept")
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)


## キーを 1 回 押して はなす（キーボードの Esc など。Input → Viewport → _unhandled_input の 本物の 道）
func _tap_key(key: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.physical_keycode = key
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await get_tree().process_frame


## よそうで「もどる」→ そうだんの さいごの ページ → 進むと また よそう（カルテえらびまで もどされない）
func _check_back() -> void:
	var id: String = EpisodeDB.ids()[0]
	Game.start_episode(id, "guess")
	await _wait_focus()
	if not (Game.screen() is GuessScreen):
		_fail("back: よそうの 画面が 出ない")
		return
	Game.screen().cancelled.emit()
	var t := Game.screen()
	if Game.phase != "consult" or not (t is TalkScreen) or t.page != t.lines.size() - 1:
		_fail("back: よそうから そうだんの さいごの ページに もどらない")
		return
	if not await _play_until(func(): return Game.phase == "guess", MAX_UI_SECONDS):
		_fail("back: そうだんから よそうへ 進めない")
	Game.show_episode_select()
	await get_tree().process_frame


## さいしょの よそうが あたり（hit）だった 子：あとの はなしは lines_hit、かいけつの 段に「あたっていたね」
func _check_hit() -> void:
	for ep in EpisodeDB.EPISODES:
		var hit := ""
		for c in ep.get("guess", {}).get("choices", []):
			if hit == "" and c.get("hit", false):
				hit = c["place"]
		if hit == "":
			continue
		var id: String = ep["id"]
		for i in ep["scenes"].size():
			var a: Dictionary = ep["scenes"][i].get("after", {})
			if not a.has("lines_hit"):
				continue
			Game.start_episode(id, "after", i, hit)
			await _wait_focus()
			var t := Game.screen()
			if not (t is TalkScreen) or t.lines != a["lines_hit"]:
				_fail("hit: %s scene %d の あとの はなしが lines_hit で ない" % [id, i])
			else:
				_check_screen(t, "%s after%d（あたり）" % [id, i])
		Game.start_episode(id, "karte", 0, hit)
		await _wait_focus()
		var k := Game.screen()
		if not (k is KarteScreen) or not k.opts.get("guess_hit", false):
			_fail("hit: %s の カルテ画面に「あたっていたね」が 出ない" % id)
		else:
			_check_screen(k, "%s karte（あたり）" % id)
	Game.show_episode_select()
	await get_tree().process_frame


## 場面 1 を おえて やめる → カルテえらびに「つづきから」が 出て、押すと 場面 2 に 入る。
## そこで ポーズ →「カルテえらびへ」→ まだ「つづきから」が ある。ほかの 話を 遊びなおしても つづきは のこる。
## さいごに クイズの やりなおし（カルテの 紙と クイズだけ）
func _check_resume() -> void:
	var id := ""
	for e in EpisodeDB.EPISODES:
		if id == "" and e["scenes"].size() >= 2:
			id = e["id"]
	if id == "":
		return
	_info("=== resume %s ===" % id)
	var ep := EpisodeDB.get_episode(id)
	Game.start_episode(id, "scene", 0)
	if not await _play_until(func(): return Game.phase != "scene" or Game.scene_index != 0, MAX_SCENE_SECONDS):
		_fail("resume: 場面 1 が おわらない")
		return
	var r := SaveData.resume()
	if r.get("ep", "") != id or int(r.get("cleared", 0)) != 1:
		_fail("resume: つづきが 記録されて いない: %s" % r)
	# カルテえらびの 右の パネルが いちばん こむ 形に する：クリアずみ ＋ つづき ＋ クイズの ほしが まだ
	SaveData.record_clear(id)
	SaveData.data["episodes"][id]["quiz"] = false
	Game.show_episode_select()      # アプリを とじて また 開いた ときと 同じ
	await _wait_focus()
	var scr := Game.screen()
	if not (scr is SelectScreen) or scr.selected_id != id or not scr.main_is_resume or _focused_button(scr) != scr.main_btn or scr.restart_btn == null or scr.quiz_btn == null:
		_fail("resume: カルテえらびに「つづきから」「さいしょから」「クイズに もういちど」が そろわない")
		return
	_check_screen(scr, "resume カルテえらび")
	_phases.clear()
	if not await _play_until(func(): return Game.phase == "scene" and Game.level != null and Game.level.started, MAX_UI_SECONDS, "resume"):
		_fail("resume: つづきから 場面に 入れない（%s）" % Game.phase)
		return
		# つづきからは からだの 中に もどる（入口の たびの 画面を もう一度 通らない）。おえた 場面の あとの はなし（あれば）→ みちの ちず → 場面 2
	var want_ph: Array = (["after0"] if not EpisodeDB.after_lines(ep, 0, "").is_empty() else []) + ["hop0", "scene1"]
	if _phases.has("enter") or _phases != want_ph:
		_fail("resume: つづきからの 流れが ちがう（%s。%s の はず。enter は 通らない）" % [_phases, want_ph])
	if Game.scene_index != 1 or Game.level.stage_id != ep["scenes"][1]["place"]:
		_fail("resume: 場面 2 では ない（scene %d %s）" % [Game.scene_index, Game.level.stage_id])
	else:
		_info("resumed %s at scene 1 (%s)" % [id, Game.level.stage_id])
	# 「この ばめんを やりなおす」：同じ 場面が 最初から 始まる（そうだんへは もどらない。つづきも 消えない）
	var old_level = Game.level
	Game.retry_stage()
	await get_tree().process_frame
	if Game.level == null or Game.level == old_level or not Game.level.started or Game.phase != "scene" or Game.scene_index != 1 or Game.level.stage_id != ep["scenes"][1]["place"] or SaveData.resume().get("ep", "") != id:
		_fail("resume: 「この ばめんを やりなおす」で 同じ 場面が 始まらない")
		return
	# 場面 2 の とちゅうで ポーズ →「カルテえらびへ」。ボタンに「つづきから できるよ」と 書いて あり、やめても つづきは のこる
	Game.toggle_pause()
	await get_tree().process_frame
	var pm: Control = Game.overlay_layer.get_node_or_null("PauseMenu")
	var quit: Button = null
	if pm != null:
		_check_texts(pm, "pause")
		_check_layout(pm, "pause")
		for b in pm.find_children("*", "Button", true, false):
			if b.text.begins_with("カルテえらびへ"):
				quit = b
	var pause_focus := get_viewport().gui_get_focus_owner()
	if pm == null or not get_tree().paused or quit == null or not quit.text.contains("つづきから") or pause_focus == null or not pm.is_ancestor_of(pause_focus):
		_fail("resume: ポーズに「カルテえらびへ（つづきから できるよ）」が 無い、または フォーカスが 無い")
		if get_tree().paused:
			Game.toggle_pause()
		Game.show_episode_select()
	else:
		quit.pressed.emit()
	await _wait_focus()
	scr = Game.screen()
	if not (scr is SelectScreen) or not scr.main_is_resume or Game.level != null or get_tree().paused:
		_fail("resume: ポーズから やめた あと、カルテえらびに「つづきから」が 出ない")
	# クリアずみの ほかの 話を 遊びなおしても、この 話の つづきは 上書きされない
	var other := ""
	for e in EpisodeDB.EPISODES:
		if other == "" and e["id"] != id and SaveData.is_cleared(e["id"]):
			other = e["id"]
	if other != "":
		Game.start_episode(other, "scene", 0)
		if not await _play_until(func(): return Game.phase != "scene", MAX_SCENE_SECONDS):
			_fail("resume: %s の 場面 1 が おわらない" % other)
		if SaveData.resume().get("ep", "") != id:
			_fail("resume: クリアずみの %s を 遊びなおしたら %s の つづきが 消えた" % [other, id])
	# クリアずみの 話の クイズだけ もういちど：クリアの 記録も つづきも 変わらない
	SaveData.record_clear(id)
	_phases.clear()
	Game.review_karte(id)
	if Game.phase != "karte" or SaveData.resume().get("ep", "") != id:
		_fail("resume: review_karte が つづきを 消した")
	if not await _play_until(func(): return Game.screen() is SelectScreen, MAX_UI_SECONDS, "review"):
		_fail("resume: クイズの やりなおしから カルテえらびに もどらない")
	# クイズの やりなおしは カルテだけ（出口の たびの 画面は 出ない）
	if _phases != ["karte"]:
		_fail("resume: クイズの やりなおしの 流れが ちがう（%s。karte だけの はず）" % [_phases])
	SaveData.clear_resume()
	await get_tree().process_frame


## ずかん：最初の フォーカスが カルテの ボタン。開く → 高さ → 閉じる → フォーカスが もどる
func _check_zukan() -> void:
	_info("=== zukan ===")
	Game.show_zukan()
	for i in 10:
		await get_tree().process_frame
	var scr := Game.screen()
	if not (scr is ZukanScreen):
		_fail("zukan: 画面が 出ない")
		return
	_check_texts(scr, "zukan")
	_check_layout(scr, "zukan")
	await _check_zukan_focus(scr)
	var first := true
	for id in EpisodeDB.ids():
		if not SaveData.card_seen(id, "karte"):
			continue
		var b: Button = scr.karte_buttons[id]
		if first and get_viewport().gui_get_focus_owner() != b:
			_fail("zukan: 最初の フォーカスが カルテの ボタンに ない")
		first = false
		b.grab_focus()
		b.pressed.emit()
		var t := 0.0
		while t < 5.0 and (scr.popup == null or scr.popup.button().disabled):
			await get_tree().process_frame
			t += get_process_delta_time()
		if scr.popup == null or scr.popup.button().disabled:
			_fail("zukan: カルテ %s の カードが 開かない" % id)
			continue
		var h: float = scr.popup.panel_height()
		_info("  karte card %s: panel %.0f px" % [id, h])
		if h > 680.0:
			_fail("zukan: カルテ %s の カードが 高すぎる（%.0f px）" % [id, h])
		if get_viewport().gui_get_focus_owner() != scr.popup.button():
			_fail("zukan: カードの ボタンに フォーカスが ない")
		_check_texts(scr.popup, "zukan card " + id)
		_check_layout(scr.popup, "zukan card " + id)
		scr.popup.button().pressed.emit()
		t = 0.0
		while t < 5.0 and scr.popup != null:
			await get_tree().process_frame
			t += get_process_delta_time()
		if get_viewport().gui_get_focus_owner() != b:
			_fail("zukan: カードを 閉じた あと フォーカスが もどらない（%s）" % id)
	if first:
		_fail("zukan: 見た カルテが 1 つも ない")
		return
	# カードを 開いた まま「もどる」（Esc）：カードが とじる だけで、ずかんに のこる（タイトルの 上に カードが のこらない）
	for id in EpisodeDB.ids():
		if not SaveData.card_seen(id, "karte"):
			continue
		var b2: Button = scr.karte_buttons[id]
		b2.grab_focus()
		b2.pressed.emit()
		var t2 := 0.0
		while t2 < 5.0 and scr.popup == null:
			await get_tree().process_frame
			t2 += get_process_delta_time()
		await _tap("ui_cancel")
		t2 = 0.0
		while t2 < 5.0 and is_instance_valid(scr) and scr.popup != null:
			await get_tree().process_frame
			t2 += get_process_delta_time()
		if not is_instance_valid(scr) or Game.screen() != scr:
			_fail("zukan: カードを 開いた まま もどるで ずかんから 出た（カードが のこる）")
		elif scr.popup != null:
			_fail("zukan: カードを 開いた まま もどるで カードが とじない")
		elif get_viewport().gui_get_focus_owner() != b2:
			_fail("zukan: もどるで カードを とじた あと フォーカスが もどらない")
		break
	# ぜんぶ 見た セーブ（ボタンが いちばん 多く、スクロールが いる）でも 矢印で ぜんぶ たどれて、フォーカスが 見える
	var keep: Dictionary = SaveData.data.duplicate(true)
	for id in EpisodeDB.ids():
		SaveData.mark_card(id, "karte")
	for sid in EpisodeDB.used_places():
		for key in StageDB.get_stage(sid)["cards"].keys() + ["summary"]:
			SaveData.mark_card(sid, key)
	Game.show_zukan()
	for i in 10:
		await get_tree().process_frame
	_check_layout(Game.screen(), "zukan all")
	await _check_zukan_focus(Game.screen())
	SaveData.data = keep
	SaveData.save()


## ずかんの 矢印：→ を 押しつづけると 押せる ボタンを 読む じゅんに ぜんぶ 通り（さいごで とまる）、← で もどる。
## フォーカスの ある ボタンは いつも スクロールの 見える ところに ある。ボタンの 絵は のばさない（PIC の 中に 入る）
func _check_zukan_focus(scr) -> void:
	var pills: Array = scr.pills
	if pills.is_empty():
		_fail("zukan: 押せる ボタンが ない")
		return
	pills[0].grab_focus()
	await get_tree().process_frame
	var seen := 1
	for i in range(1, pills.size() + 1):
		await _tap("ui_right")
		for k in 3:
			await get_tree().process_frame
		var fo := get_viewport().gui_get_focus_owner()
		var want: Button = pills[mini(i, pills.size() - 1)]
		if fo != want:
			_fail("zukan: → の %d かいめで「%s」に ゆかない（%s）" % [i, want.get_meta("title", ""), fo.get_meta("title", fo.name) if fo != null else "なし"])
			break
		seen += 1 if i < pills.size() else 0
		var vis: Rect2 = scr.scroll.get_global_rect()
		# フォーカスの わく（ボタンの 外 6 px）まで 見える
		if not vis.grow(0.5).encloses(fo.get_global_rect().grow(6.0)):
			_fail("zukan: フォーカスの「%s」が 見えない（%s。見える ところ %s）" % [fo.get_meta("title", ""), fo.get_global_rect(), vis])
	await _tap("ui_left")
	await get_tree().process_frame
	if pills.size() > 1 and get_viewport().gui_get_focus_owner() != pills[pills.size() - 2]:
		_fail("zukan: ← で 1 つ もどらない")
	for b in pills:
		var pic: Control = b.find_child("Pic", true, false)
		if pic == null:
			_fail("zukan: 「%s」に 絵が ない" % b.get_meta("title", ""))
		elif pic.size.x > ZukanScreen.PIC.x + 0.5 or pic.size.y > ZukanScreen.PIC.y + 0.5:
			_fail("zukan: 「%s」の 絵が のびて いる（%s）" % [b.get_meta("title", ""), pic.size])
	_info("zukan focus: %d / %d ボタンを → で たどった" % [seen, pills.size()])
	pills[0].grab_focus()
	await get_tree().process_frame


## アクションを 1 回 押して はなす（キーボード・ゲームパッドと 同じ 道：Input → Viewport → フォーカス中の Control）
func _tap(action: String) -> void:
	for down in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await get_tree().process_frame


## 失敗の 文に 書く ボタンの 名前（c は 作りなおされて 消えた ボタンの ことも ある。だから 型を 書かない）
func _ctl_name(c) -> String:
	if c == null or not is_instance_valid(c):
		return "なし"
	return String(c.text).replace(T.WJ, "").left(14) if c is Button and c.text != "" else String(c.name)


## action を 押した あと、フォーカスが want に ある こと
func _tap_expect(action: String, want, where: String) -> void:
	await _tap(action)
	var fo := get_viewport().gui_get_focus_owner()
	if fo != want:
		_fail("keys: %s：%s の あと フォーカスが「%s」（「%s」の はず）" % [where, action, _ctl_name(fo), _ctl_name(want)])


## 本物の 入力（ui_up／ui_down／ui_left／ui_right／ui_accept／ui_cancel）で 4 つの 画面を 動かす。
## ほかの 検査は ボタンの pressed を 直接 出すので、「矢印で 行ける」「決定で 押せる」「もどるで もどれる」は ここで 守る
func _check_keys() -> void:
	_info("=== keys ===")
	var ids := EpisodeDB.ids()
	var id := ""
	for e in EpisodeDB.EPISODES:
		if id == "" and e["scenes"].size() >= 2 and e.has("guess"):
			id = e["id"]
	if id == "":
		return
	var ep := EpisodeDB.get_episode(id)
	# ---- カルテえらび：ボタンが いちばん 多い 形（つづきから・さいしょから・クイズに もういちど）
	for prev in ids:
		SaveData.record_clear(prev)
		if prev == id:
			break
	SaveData.data["episodes"][id]["quiz"] = false
	SaveData.set_resume(id, 1, "")
	Game.show_episode_select()
	await _wait_focus()
	var s := Game.screen()
	if not (s is SelectScreen) or s.restart_btn == null or s.quiz_btn == null or get_viewport().gui_get_focus_owner() != s.main_btn:
		_fail("keys: カルテえらびの 形が ちがう")
		return
	var row: Button = s.rows[id]
	await _tap_expect("ui_down", s.restart_btn, "カルテえらび 主ボタン")
	await _tap_expect("ui_right", s.quiz_btn, "カルテえらび さいしょから")
	await _tap_expect("ui_right", s.quiz_btn, "カルテえらび クイズに もういちど")
	# 小さい ボタンの ↓ ＝ 下の 話（4b：主ボタンと 小さい ボタンの ↑ ↓ は 話を かえる。前は ↓ で 何も おきなかった）。
	# 下の 話が あれば その 主ボタンへ、↑ で この 話の 主ボタンへ もどる
	var below_case: String = s.neighbour_case(1)
	await _tap("ui_down")
	if below_case != "":
		if s.selected_id != below_case or get_viewport().gui_get_focus_owner() != s.main_btn:
			_fail("keys: カルテえらび クイズに もういちど：↓ で 下の 話（%s）の 主ボタンに 行かない（%s・%s）" % [below_case, s.selected_id, _ctl_name(get_viewport().gui_get_focus_owner())])
		await _tap("ui_up")
		if s.selected_id != id or not s.main_is_resume or get_viewport().gui_get_focus_owner() != s.main_btn:
			_fail("keys: カルテえらび：下の 話で ↑ を 押しても もとの 話の 主ボタンに もどらない（%s）" % s.selected_id)
		await _tap_expect("ui_down", s.restart_btn, "カルテえらび 主ボタン")
		await _tap_expect("ui_right", s.quiz_btn, "カルテえらび さいしょから")
	elif get_viewport().gui_get_focus_owner() != s.quiz_btn:
		_fail("keys: カルテえらび クイズに もういちど：下の 話が ない のに ↓ で フォーカスが うごいた")
	await _tap_expect("ui_left", s.restart_btn, "カルテえらび クイズに もういちど")
	await _tap_expect("ui_up", s.main_btn, "カルテえらび さいしょから")
	# 主ボタンの ↑ ＝ 上の 話（4b。前は 主ボタンの まま）。上の 話から ↓ で もとの 話へ もどる
	# （上の 話に 小さい ボタンが あれば ↓ は まず そこへ、もう 1 回で もとの 話）
	var above_case: String = s.neighbour_case(-1)
	await _tap("ui_up")
	if above_case != "":
		if s.selected_id != above_case or get_viewport().gui_get_focus_owner() != s.main_btn:
			_fail("keys: カルテえらび 主ボタン：↑ で 上の 話（%s）の 主ボタンに 行かない（%s・%s）" % [above_case, s.selected_id, _ctl_name(get_viewport().gui_get_focus_owner())])
		for i in 3:
			if s.selected_id == id:
				break
			await _tap("ui_down")
		if s.selected_id != id or not s.main_is_resume or get_viewport().gui_get_focus_owner() != s.main_btn:
			_fail("keys: カルテえらび：上の 話から ↓ で もとの 話の 主ボタンに もどらない（%s）" % s.selected_id)
	elif s.selected_id != id or get_viewport().gui_get_focus_owner() != row:
		# いちばん 上の 話の 主ボタンの ↑ は えらんだ 行へ（4b の なおし。前は 動かなかった）。→ で 主ボタンへ もどる
		_fail("keys: カルテえらび 主ボタン：上の 話が ない ときの ↑ が えらんだ 行に 行かない（%s・%s）" % [s.selected_id, _ctl_name(get_viewport().gui_get_focus_owner())])
	else:
		await _tap_expect("ui_right", s.main_btn, "カルテえらび 行")
	await _tap_expect("ui_right", s.main_btn, "カルテえらび 主ボタン")
	await _tap_expect("ui_left", row, "カルテえらび 主ボタン")
	await _tap_expect("ui_left", row, "カルテえらび 行")
	var at := ids.find(id)
	if at > 0:
		# 行の 上下：フォーカスと いっしょに えらんだ 話が 変わり、右の パネルが その 話に なる
		await _tap_expect("ui_up", s.rows[ids[at - 1]], "カルテえらび 行")
		if s.selected_id != ids[at - 1] or s.main_is_resume:
			_fail("keys: カルテえらび：行を 上に 動かしても えらんだ 話が 変わらない（%s）" % s.selected_id)
		await _tap_expect("ui_right", s.main_btn, "カルテえらび 行")
		# 小さい ボタンが ある 話では 下で そこへ 行って、上で もどる（無い 話の ↓ は 下の 話：上で 見た）
		var below: Button = s.restart_btn if s.restart_btn != null else s.quiz_btn
		if below != null:
			await _tap_expect("ui_down", below, "カルテえらび 主ボタン")
			await _tap_expect("ui_up", s.main_btn, "カルテえらび 主ボタンの 下")
		await _tap_expect("ui_left", s.rows[ids[at - 1]], "カルテえらび 主ボタン")
		await _tap_expect("ui_down", row, "カルテえらび 行")
	if s.selected_id != id or not s.main_is_resume:
		_fail("keys: カルテえらび：行を もどしても えらんだ 話が もどらない（%s）" % s.selected_id)
	# 行を 決定で 押す → 主ボタンへ。さいしょから（決定）→ そうだん
	await _tap("ui_accept")
	await _wait_focus()
	if get_viewport().gui_get_focus_owner() != s.main_btn:
		_fail("keys: カルテえらび：行を 押しても 主ボタンに フォーカスが 行かない")
	await _tap_expect("ui_down", s.restart_btn, "カルテえらび 主ボタン")
	await _tap("ui_accept")
	await _wait_focus()
	# ---- そうだん：決定で 次の ページ、もどるで 前の ページ。矢印を 押しても ボタンから 外れない
	var t := Game.screen()
	if not (t is TalkScreen) or Game.episode.get("id", "") != id or Game.phase != "consult":
		_fail("keys: 「さいしょから」を 決定で 押しても そうだんが 始まらない（%s）" % Game.phase)
		return
	if t.lines.size() >= 2:
		await _tap("ui_accept")
		await _wait_focus()
		if t.page != 1:
			_fail("keys: そうだん：決定で 次の ページに 行かない")
		await _tap("ui_cancel")
		await _wait_focus()
		if t.page != 0:
			_fail("keys: そうだん：もどるで 前の ページに もどらない")
	for a in ["ui_down", "ui_right", "ui_left", "ui_up", "ui_down"]:
		await _tap(a)
		if _focused_button(t) == null:
			_fail("keys: そうだん：%s の あと フォーカスが ボタンに ない" % a)
	t.focus_target.grab_focus()   # 矢印で「もどる」に 行って いても、ここからは「つぎへ」を 押す
	if not await _key_until(func(): return Game.phase == "guess", "ui_accept"):
		_fail("keys: そうだん：決定で よそうに 進めない")
		return
	# ---- よそう：上下で えらぶ。ひだり・みぎ では 動かない。はずれ → のこりへ、go → しゅっぱつ、もどる → そうだん
	await _wait_focus()
	var g := Game.screen()
	var places: Array[String] = []
	var wrong := ""
	var go := ""
	for c in ep["guess"]["choices"]:
		places.append(c["place"])
		if c.get("go", false) and go == "":
			go = c["place"]
		if not c.get("go", false) and wrong == "":
			wrong = c["place"]
	if get_viewport().gui_get_focus_owner() != g.buttons[places[0]]:
		_fail("keys: よそう：最初の フォーカスが 1 つめの えらびに ない")
	await _tap_expect("ui_left", g.buttons[places[0]], "よそう 1 つめ")
	await _tap_expect("ui_right", g.buttons[places[0]], "よそう 1 つめ")
	for i in range(1, places.size()):
		await _tap_expect("ui_down", g.buttons[places[i]], "よそう %d つめ" % i)
	await _tap_expect("ui_down", g.buttons[places[-1]], "よそう いちばん 下")
	for i in range(places.size() - 2, -1, -1):
		await _tap_expect("ui_up", g.buttons[places[i]], "よそう %d つめ" % (i + 2))
	if wrong != "":
		for i in places.find(wrong):
			await _tap("ui_down")
		await _wait_focus()
		await _tap("ui_accept")
		await _wait_focus()
		var rest := ""
		for p in places:
			if rest == "" and p != wrong:
				rest = p
		if not g.buttons[wrong].disabled or get_viewport().gui_get_focus_owner() != g.buttons[rest]:
			_fail("keys: よそう：はずれを 決定で えらんでも、のこりの 1 つめに フォーカスが 行かない")
	# go の えらびまで 下へ（押せない ボタンは とばされる）
	for i in places.size():
		if get_viewport().gui_get_focus_owner() != g.buttons[go]:
			await _tap("ui_down")
	if get_viewport().gui_get_focus_owner() != g.buttons[go]:
		_fail("keys: よそう：go の えらびに 矢印で 行けない")
		g.set_focus(g.buttons[go])
	await _wait_focus()
	await _tap("ui_accept")
	await _wait_focus()
	var go_btn := get_viewport().gui_get_focus_owner()
	if not (go_btn is Button) or not go_btn.text.begins_with("しゅっぱつ") or not go_btn.is_visible_in_tree():
		_fail("keys: よそう：go を 決定で えらんでも「しゅっぱつ」に フォーカスが 行かない")
	else:
		for a in ["ui_left", "ui_right", "ui_down"]:
			await _tap_expect(a, go_btn, "よそう しゅっぱつ")
	await _tap("ui_cancel")
	await _wait_focus()
	t = Game.screen()
	if Game.phase != "consult" or not (t is TalkScreen) or t.page != t.lines.size() - 1:
		_fail("keys: よそう：もどるで そうだんの さいごの ページに もどらない")
	elif not await _key_until(func(): return Game.screen() is SelectScreen, "ui_cancel"):
		_fail("keys: そうだん：もどるを つづけても カルテえらびに もどらない")
	# ---- たびの 画面：ボタン 1 つ。矢印でも フォーカスは ボタンの まま、もどるは 何も しない、決定で 進む
	for m in ["enter", "exit"]:
		Game.start_episode(id, m, 0 if m == "enter" else ep["scenes"].size() - 1)
		await _wait_focus()
		var jr := Game.screen()
		if not (jr is JourneyScreen) or get_viewport().gui_get_focus_owner() != jr.button:
			_fail("keys: たびの 画面（%s）の ボタンに フォーカスが ない" % m)
			continue
		for a in ["ui_up", "ui_down", "ui_right", "ui_cancel"]:
			await _tap_expect(a, jr.button, "たびの 画面 %s" % m)
		if jr.skip_button != null:
			# 遊びなおし：ひだりに「とおりみちを とばす」。そこからは みぎで もどる だけ
			await _tap_expect("ui_left", jr.skip_button, "たびの 画面 %s" % m)
			for a in ["ui_up", "ui_down", "ui_left"]:
				await _tap_expect(a, jr.skip_button, "たびの 画面 %s とばす" % m)
			await _tap_expect("ui_right", jr.button, "たびの 画面 %s とばす" % m)
		else:
			await _tap_expect("ui_left", jr.button, "たびの 画面 %s" % m)
		if Game.screen() != jr or Game.phase != m:
			_fail("keys: たびの 画面（%s）：もどるで 画面が 変わった" % m)
			continue
		await _wait_focus()
		await _tap("ui_accept")
		await get_tree().process_frame
		var want := "scene" if m == "enter" else "karte"
		if Game.phase != want:
			_fail("keys: たびの 画面（%s）：決定で %s に 進まない（%s）" % [m, want, Game.phase])
	# ---- みちの ちず：ボタン 1 つ。矢印でも もどるでも ボタンの まま、決定で つぎの 場面へ
	Game.start_episode(id, "hop", 0)
	await _wait_focus()
	var hp := Game.screen()
	if not (hp is HopScreen) or get_viewport().gui_get_focus_owner() != hp.button:
		_fail("keys: みちの ちずの ボタンに フォーカスが ない")
	else:
		for a in ["ui_up", "ui_down", "ui_left", "ui_right", "ui_cancel"]:
			await _tap_expect(a, hp.button, "みちの ちず")
		var hop_to: int = hp.to
		await _wait_focus()
		await _tap("ui_accept")
		await get_tree().process_frame
		if Game.phase != "scene" or Game.scene_index != hop_to:
			_fail("keys: みちの ちず：決定で 場面 %d に 進まない（%s %d）" % [hop_to, Game.phase, Game.scene_index])
	Game.show_episode_select()
	await get_tree().process_frame
	# ---- カルテ：もどるは 何も しない。決定で 段を 進む。クイズは 上下、ほしの 段は 左右
	Game.start_episode(id, "karte")
	await _wait_focus()
	var k := Game.screen()
	await _tap("ui_cancel")
	if Game.screen() != k or not (k is KarteScreen) or k.step != 0:
		_fail("keys: カルテ：もどるで 画面が 変わった")
		return
	if not await _key_until(func(): return k.step == 2, "ui_accept"):
		_fail("keys: カルテ：決定で クイズまで 進めない")
		return
	if get_viewport().gui_get_focus_owner() != k.quiz_buttons[0]:
		_fail("keys: カルテ：クイズの 1 つめに フォーカスが ない")
	# クイズの ふだは よこ 1 列（パック 5 で たて 3 本の 帯から かえた）：みぎで となりへ、はしでは とまる。うえ・したでは 動かない
	for i in range(1, k.quiz_buttons.size()):
		await _tap_expect("ui_right", k.quiz_buttons[i], "クイズ %d つめ" % i)
	await _tap_expect("ui_right", k.quiz_buttons[-1], "クイズ いちばん みぎ")
	await _tap_expect("ui_down", k.quiz_buttons[-1], "クイズ いちばん みぎ")
	await _tap_expect("ui_up", k.quiz_buttons[-1], "クイズ いちばん みぎ")
	await _tap_expect("ui_left", k.quiz_buttons[-2], "クイズ ひだりへ")
	await _tap_expect("ui_right", k.quiz_buttons[-1], "クイズ みぎへ")
	await _wait_focus()
	await _tap("ui_accept")
	await _wait_focus()
	var main_b := get_viewport().gui_get_focus_owner()
	if k.step != 3 or not (main_b is Button):
		_fail("keys: カルテ：クイズを 決定で 答えても ほしの 段に 行かない")
		return
	if EpisodeDB.next_id(id) != "":
		# 主ボタン（つぎの カルテへ）の ひだりに「カルテえらびへ」
		await _tap("ui_left")
		var other := get_viewport().gui_get_focus_owner()
		if other == main_b or not (other is Button) or not other.text.begins_with("カルテえらびへ"):
			_fail("keys: カルテ：ほしの 段の ひだりが「カルテえらびへ」で ない（%s）" % _ctl_name(other))
		await _tap_expect("ui_right", main_b, "ほしの 段 カルテえらびへ")
	for a in ["ui_up", "ui_down", "ui_right"]:
		await _tap_expect(a, main_b, "ほしの 段 主ボタン")
	# ---- カルテの 読みかえし（クイズに もういちど）：こちらは もどるで カルテえらびへ。記録は 変わらない
	var stars_before := SaveData.stars(id)
	Game.review_karte(id)
	await _wait_focus()
	k = Game.screen()
	if not (k is KarteScreen) or k.step != 1:
		_fail("keys: 読みかえしが カルテの 紙から 始まらない")
	else:
		_check_screen(k, "読みかえし")
		await _tap("ui_cancel")
		await _wait_focus()
		if not (Game.screen() is SelectScreen) or SaveData.stars(id) != stars_before or not SaveData.is_cleared(id):
			_fail("keys: 読みかえし：もどるで カルテえらびに もどらない、または 記録が 変わった")
	SaveData.clear_resume()
	Game.show_episode_select()
	await get_tree().process_frame


## cond が true に なる まで、フォーカスが ボタンに 入る たびに action を 押す
func _key_until(cond: Callable, action: String) -> bool:
	for i in 12:
		if cond.call():
			return true
		await _wait_focus()
		await _tap(action)
	return cond.call()


# ---------------------------------------------------------------- 6. 場所
func _run_place(id: String) -> void:
	_info("=== place %s ===" % id)
	var t0 := Time.get_ticks_msec()
	Game.start_stage(id)
	var lvl = Game.level
	var waited := 0.0
	while not lvl.started and waited < 10.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	if not lvl.started:
		_fail("place never started: " + id)
		return
	for w in lvl.data_warnings:
		_fail("place %s: %s" % [id, w])
	var st := StageDB.get_stage(id)
	if Sfx.bgm_name() != Sfx.stage_music(st) or (id == "lungs" and Sfx.bgm_name() != "bgm_boss"):
		_fail("place %s: 曲が %s（%s の はず）" % [id, Sfx.bgm_name(), Sfx.stage_music(st)])
	if Game.hud == null or Game.hud.title_label().text != "%s（%s）" % [st["name"], st["kanji"]]:
		_fail("place %s: 場所だけの ときの HUD の 題が ちがう" % id)
	await _check_mission_lines("place " + id)
	_finished = false
	var t := 0.0
	var last_report := 0.0
	while not _finished and t < MAX_SCENE_SECONDS:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		if is_instance_valid(lvl):
			_watch_cards(lvl, "place " + id)
			_watch_faces(lvl, "place " + id)
		if is_instance_valid(lvl) and not lvl.finished:
			Autopilot.drive(lvl, get_tree())
		if _debug and is_instance_valid(lvl) and fmod(t, 2.0) < dt and lvl.player:
			var p = lvl.player
			_info("  dbg t=%.0f pos=%s floor=%s vel=%s tgt=%s ctrl=%s seq=%s in=%d show=%s pend=%s" % [t, p.global_position, p.floor_found, p.velocity, p.autopilot_target, p.control_enabled, lvl.sequence_expected(), lvl._seq_input, lvl._seq_showing, lvl._seq_pending])
		if t - last_report > 30.0 and is_instance_valid(lvl):
			last_report = t
			_info("  t=%.0fs missions: %s  pos=%s hearts=%d" % [t, _mission_state(lvl), lvl.player.global_position, lvl.player.hearts])
	if not _finished:
		_fail("place %s did not finish in %.0fs; missions: %s" % [id, MAX_SCENE_SECONDS, _mission_state(lvl) if is_instance_valid(lvl) else "?"])
	else:
		_info("cleared %s in %.1fs (sim) / %.1fs (real)" % [id, t, (Time.get_ticks_msec() - t0) / 1000.0])
	_report_faces("place " + id, id == "lungs")
	await get_tree().process_frame


## かんばん：カメラが 近づくと うすく なり、カメラが とどく 前に 消える（ついて くる カメラが 板を くぐって
## 画面が 板で ふさがらない）。遠くでは そのまま 読める。ep02 の くちの とおりみち（のどの かんばんの 真下を とおる）で 見る。
## Level の _process が 前の フレームの カメラで きめるので、きょりに 0.6 m の ゆとりを もつ。
func _check_sign_fade() -> void:
	_info("=== sign fade ===")
	# 旗は とおりみちでは 出ない（A4）。旗の うすく なる しくみは 同じ 道で 見る ので、この しらべだけ 旗を 出す
	# だえきの しずくも 出さない（自動操縦が しずくへ よりみち すると カメラが かんばんの そばを とおらない）
	Game.test_overrides = {"flags_force": true, "rung": {}}
	Game.start_episode("ep02", "scene", 0)
	Game.test_overrides = {}
	var lvl = Game.level
	var w := 0.0
	while (lvl == null or not lvl.started) and w < 10.0:
		await get_tree().process_frame
		w += get_process_delta_time()
		lvl = Game.level
	if lvl == null or lvl.signs.is_empty():
		_fail("sign fade: ep02 の くちに かんばんが ない")
		return
	var near_seen := 99.0
	var far_ok := false
	var mid_ok := false          # 5〜8 m で うすく なりかけ（0.05〜0.95）を 見た
	var last := {}               # かんばんごとの まえの [きょり, こさ]：近づく あいだに こく ならない
	var bad := ""
	# チェックポイントの 旗も 同じ：カメラが 近づくと うすく なって 消える（船と カメラの あいだに 入って 画面を よこぎらない）
	var flag_near := 99.0
	var flag_mid := false
	var flag_bad := ""
	var t := 0.0
	while t < 20.0 and is_instance_valid(lvl) and not lvl.finished:
		await get_tree().process_frame
		t += get_process_delta_time()
		Autopilot.drive(lvl, get_tree())
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			continue
		for sg in lvl.signs:
			var d: float = cam.global_position.distance_to(sg.global_position)
			var a: float = sg.modulate.a if sg.visible else 0.0
			# 遠くても 画面で 大きい（SIGN_TALL より 高い）かんばんは うすく なって よい（Level.sign_tall_alpha。見なおし 3 の D2 で かえた）
			var small: bool = lvl.sign_screen_h(cam, sg) / get_viewport().get_visible_rect().size.y <= Level.SIGN_TALL
			if not cam.is_position_behind(sg.global_position):
				near_seen = minf(near_seen, d)
			if d < Level.SIGN_HIDE_NEAR - 0.6 and a > 0.01 and bad == "":
				bad = "カメラから %.1f m で こさ %.2f（%.1f m より 近くは 見えない はず）" % [d, a, Level.SIGN_HIDE_NEAR]
			if d > Level.SIGN_FADE_FAR + 0.6 and small and a < 0.99 and bad == "":
				bad = "カメラから %.1f m で こさ %.2f（%.1f m より 遠くは そのまま 読める はず）" % [d, a, Level.SIGN_FADE_FAR]
			if d > Level.SIGN_FADE_FAR + 0.6 and a >= 0.99:
				far_ok = true
			if a > 0.05 and a < 0.95:
				mid_ok = true   # うすく なりかけ（前は 5〜8 m。いまは 画面の 大きさで それより 遠くで うすく なる）
			var k: int = sg.get_instance_id()
			if last.has(k) and d < last[k][0] - 0.05 and a > last[k][1] + 0.02 and bad == "":
				bad = "カメラが %.1f m → %.1f m と 近づいたのに こさが %.2f → %.2f と こく なった" % [last[k][0], d, last[k][1], a]
			last[k] = [d, a]
		for cp in get_tree().get_nodes_in_group("checkpoint"):
			if not lvl.is_ancestor_of(cp):
				continue
			var fd: float = cam.global_position.distance_to(cp.global_position + Vector3.UP * 2.0)
			var fa: float = cp.flag_alpha if cp._flag.visible else 0.0
			flag_near = minf(flag_near, fd)
			if fd < Checkpoint.FLAG_HIDE_NEAR - 0.5 and fa > 0.01 and flag_bad == "":
				flag_bad = "カメラから %.1f m で 旗の こさ %.2f（%.1f m より 近くは 見えない はず）" % [fd, fa, Checkpoint.FLAG_HIDE_NEAR]
			if fd > Checkpoint.FLAG_FADE_FAR + 0.5 and fa < 0.99 and flag_bad == "":
				flag_bad = "カメラから %.1f m で 旗の こさ %.2f（%.1f m より 遠くは そのまま 見える はず）" % [fd, fa, Checkpoint.FLAG_FADE_FAR]
			if fa > 0.05 and fa < 0.95:
				flag_mid = true
	if flag_bad != "":
		_fail("flag fade: " + flag_bad)
	elif flag_near > Checkpoint.FLAG_HIDE_NEAR - 0.5:
		_fail("flag fade: カメラが チェックポイントの 旗に 近づかなかった（いちばん 近くて %.1f m）。しらべに ならない" % flag_near)
	elif not flag_mid:
		_fail("flag fade: うすく なりかけた 旗を 見なかった（近づくと きゅうに 消える？）")
	else:
		_info("flag fade: ok (closest camera %.1f m)" % flag_near)
	if bad != "":
		_fail("sign fade: " + bad)
	elif near_seen > Level.SIGN_HIDE_NEAR - 0.6 or not far_ok:
		_fail("sign fade: カメラが かんばんに 近づかなかった（いちばん 近くて %.1f m）。しらべに ならない" % near_seen)
	elif not mid_ok:
		_fail("sign fade: うすく なりかけた かんばんを 見なかった（近づくと きゅうに 消える？）")
	else:
		_info("sign fade: ok (closest camera %.1f m)" % near_seen)
	Game.show_episode_select()
	await get_tree().process_frame


# ---------------------------------------------------------------- 6b. しょくどうの なみ
## しょくどう（peristalsis.gd）：
## ・GLB に たべものの かたまりが 無い。かたまりの いない 場面（場所だけ・ep03 の とおりみち）には かたまりが 出ない
## ・きんにくの わ（NC_Ring_*）が なみで しまる。なみに のると なみの はやさで はこばれる
## ・ep02：かたまりに ぶつかると なみから おちて ゆっくりに なる。ハートは へらない。つぎの なみに また のれる
## ・↑ を 押す だけで ゴールに つく（場所だけ・ep02）。かかった 時間を ログに 書く
func _check_esophagus() -> void:
	# 1. 場所だけ：かたまり なし、わが しまる、↑ だけで つく
	Game.start_stage("esophagus")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var peri = lvl.peristalsis
	if peri == null:
		_fail("esophagus: なみ（peristalsis）が ない")
		return
	if lvl.env.find_child("FoodChunks", true, false) != null:
		_fail("esophagus: GLB に たべものの かたまり（FoodChunks）が のこって いる")
	if peri.lumps.size() != 0:
		_fail("esophagus: 場所だけ なのに かたまりが %d こ" % peri.lumps.size())
	if peri._rings.size() < 30:
		_fail("esophagus: きんにくの わが %d こ（30 こ いじょうの はず）" % peri._rings.size())
	# はじめて のるまでの 左上は「なみを まってね」（0 センチを 見せない）
	for i in 3:
		await get_tree().physics_frame
	if peri.ride_count == 0 and (not is_instance_valid(peri._readout_label) or peri._readout_label.text != peri.WAIT_TEXT):
		_fail("esophagus: のる まえの 左上が「%s」で ない：%s" % [peri.WAIT_TEXT, peri._readout_label.text if is_instance_valid(peri._readout_label) else "（ない）"])
	var r := await _eso_forward(lvl, 60.0, "place")
	if not r["done"]:
		_fail("esophagus: ↑ だけで ゴールに つかない（%.1f 秒）" % r["t"])
	if r["squeezed"] < 0.05:
		_fail("esophagus: きんにくの わが しまらない（いちばん %.2f）" % r["squeezed"])
	if r["max_speed"] < peri.speed - 1.5 or r["rides"] < 1:
		_fail("esophagus: なみに のって はやく ならない（さいこう %.1f m/s、のった %d 回）" % [r["max_speed"], r["rides"]])
	await _eso_recount()
	# 2. ep03 の とおりみち：かたまり なし
	_start_eso("ep03")
	lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	if lvl.peristalsis == null or lvl.peristalsis.lumps.size() != 0 or not lvl.is_pass():
		_fail("esophagus: ep03 の とおりみちに かたまりが ある（または なみが ない）")
	var r3 := await _eso_forward(lvl, 60.0, "ep03 pass")
	if not r3["done"] or r3["t"] > MAX_PASS_SECONDS or r3["t"] < 10.0:
		_fail("esophagus: ep03 の とおりみちを ↑ だけで %.1f 秒（10〜40 秒の はず）" % r3["t"])
	# 3. ep02：かたまりに ぶつかる
	_start_eso("ep02")
	lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	peri = lvl.peristalsis
	if peri == null or peri.lumps.size() < 5:
		_fail("esophagus: ep02 に かたまりが ない")
		return
	var p = lvl.player
	# なみに のるまで ↑
	Input.action_press("move_up")
	var t := 0.0
	while not peri.riding and t < 12.0:
		Input.action_press("move_up")
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	if not peri.riding:
		_fail("esophagus: ep02 で 12 秒 たっても なみに のれない")
	# 船の すぐ 前に かたまりを おく（本物の 当たり判定で ぶつける）
	var lp = peri.lumps[0]
	var pp: float = lvl.path.progress_at(p.global_position)
	var smp: Dictionary = lvl.path.sample(pp)
	var dflat: Vector3 = smp["direction"]
	dflat.y = 0.0
	var right := dflat.normalized().cross(Vector3.UP)
	lp.prog = pp + 5.0
	lp.carried = false
	lp.side = (p.global_position - (smp["position"] as Vector3)).dot(right)
	var hearts0: int = p.hearts
	var bumps0: int = peri.bumps
	t = 0.0
	var near_seen := 0
	var near_faded := 1.0
	while peri.bumps == bumps0 and t < 3.0:
		Input.action_press("move_up")
		await get_tree().process_frame
		t += get_process_delta_time()
		# 船の まえで ふちが 2 m いない の かたまりは こい まま（lump.gd の KEEP_NEAR。よけるのが ずるく ならない）
		var to: Vector3 = lp.global_position - p.global_position
		if to.length() - lp.radius <= 2.0 and to.dot(lvl.path_direction_at(p.global_position)) >= -lp.radius:
			near_seen += 1
			near_faded = minf(near_faded, lp.alpha if lp._body.visible else 0.0)
	if near_seen == 0:
		_fail("esophagus: まえに おいた かたまりが 船の 2 m いない に こない（この テストが 何も 見て いない）")
	elif near_faded < 0.999:
		_fail("esophagus: 船の まえ 2 m いない の かたまりが うすく なった（こさ %.2f）" % near_faded)
	if peri.bumps == bumps0:
		_fail("esophagus: まえに おいた かたまりに ぶつからない")
	else:
		for i in 12:
			await get_tree().physics_frame
		var hv := Vector3(p.velocity.x, 0, p.velocity.z).length()
		_info("esophagus bump: 0.2 秒 あとの はやさ %.1f m/s、なみ %s、ハート %d → %d" % [hv, peri.riding, hearts0, p.hearts])
		if peri.riding or hv > 8.0:
			_fail("esophagus: ぶつかっても なみから おちない（はやさ %.1f m/s）" % hv)
		var t_back := 0.0
		while not peri.riding and t_back < 8.0:
			Input.action_press("move_up")
			await get_tree().physics_frame
			t_back += get_physics_process_delta_time()
		_info("esophagus bump: %.1f 秒で つぎの なみに のった" % t_back)
		if not peri.riding:
			_fail("esophagus: ぶつかった あと 8 秒 たっても なみに のれない")
	if p.hearts < hearts0 or lvl.damage_taken:
		_fail("esophagus: かたまりで ハートが へった")
	Input.action_release("move_up")
	# 船の うしろ、カメラの すぐ そばの かたまりは うすく なる（カメラの 前を ぬけて 画面を ふさがない。lump.gd の _fade）
	var cam3: Camera3D = get_viewport().get_camera_3d()
	pp = lvl.path.progress_at(cam3.global_position)
	lp.prog = pp
	lp.side = _side_on_path(lvl, cam3.global_position, pp)
	peri.set_physics_process(false)   # なみの わが うしろの かたまりを はこんで いかない ように（ここは うすさだけ 見る）
	peri._place_obstacle(lp, 0.0)
	for i in 3:
		await get_tree().process_frame
	peri.set_physics_process(true)
	_info("esophagus lump fade: カメラから %.1f m の かたまりの こさ %.2f" % [cam3.global_position.distance_to(lp.global_position), lp.alpha if lp._body.visible else 0.0])
	if lp._body.visible and lp.alpha > 0.5:
		_fail("esophagus: カメラの そばの かたまりが うすく ならない（%.1f m、こさ %.2f）" % [cam3.global_position.distance_to(lp.global_position), lp.alpha])
	await _eso_lost()
	# 4. ep02 を はじめから ↑ だけで（ものしりカード「food」も 見つかる：どの かたまりの そばでも）
	_start_eso("ep02")
	lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var food_before := SaveData.card_seen("esophagus", "food")
	var r2 := await _eso_forward(lvl, 120.0, "ep02")
	if not food_before and not SaveData.card_seen("esophagus", "food"):
		_fail("esophagus: ep02 を ↑ だけで いっても ものしりカード「food」が 見つからない")
	if lvl.peristalsis.ride_m > lvl.path.total + 1.0:
		_fail("esophagus: なみに のった きょり %.0f m が 道の 長さ %.0f m より 長い" % [lvl.peristalsis.ride_m, lvl.path.total])
	# 本物の しょくどうの 長さ（場所の "waves" の body_cm）は データに のこり、カードの「やく 25 センチ」と 合う。
	# （前は：左上に 出す センチが 1〜body_cm の あいだ。いまは 左上に センチを 出さない：下で 見る）
	var peri2 = lvl.peristalsis
	var ct: String = peri2.clear_text("い（胃）の いりぐちに ついた！")
	var card_cm := RegEx.create_from_string("やく (\\d+) センチ").search(String(StageDB.card("esophagus", "stage").get("text", "")))
	_info("esophagus ep02: なみに のった %.0f m、body_cm %d、カードの 数 %s（%s）" % [peri2.ride_m, int(peri2.body_cm), card_cm.get_string(1) if card_cm != null else "なし", ct])
	if card_cm == null or int(card_cm.get_string(1)) != int(peri2.body_cm):
		_fail("esophagus: 場所の body_cm（%d）が カードの「やく N センチ」と 合わない" % int(peri2.body_cm))
	# クリアの ひとこと：場面の ひとこと ＋ とった バリアの かず（1 まいも なければ「つぶを もっと あつめると バリアに なるよ。」）。
	# （前は：きれいに とおれた せまい ところの かず。いまは せまい ところの かずも センチも 言わない）
	var nl: int = peri2.barriers
	var ct_want: String = "い（胃）の いりぐちに ついた！" + (("\n" + Peristalsis.BARRIER_SAY % nl) if nl > 0 else (" " + Peristalsis.NO_BARRIER_SAY))
	if ct != ct_want or ct.contains("センチ") or ct.contains("せまい"):
		_fail("esophagus: クリアの ひとことが ちがう（バリア %d まい）：「%s」（「%s」の はず）" % [nl, ct, ct_want])
	for prb in EpisodeDB.text_problems(ct):
		_fail("esophagus: クリアの ひとこと「%s」: %s" % [ct, prb])
	# のって いる ときの 左上（ついた あとの スタンプを いちど はずして 見る）：文は 出さない・センチも ゲームの m も 出さない。
	# （前は：おとなの 患者は「なみに のってる！ N センチ」。いまは かず（点）と 棒が こたえ：_check_eso_readout）
	var shown0: bool = peri2.result_shown
	peri2.result_shown = false
	peri2.riding = true
	var ro_adult: String = peri2.readout_text()
	peri2.riding = false
	var ro_wait: String = peri2.readout_text()
	peri2.result_shown = shown0
	if ro_adult != "" or ro_wait != peri2.WAIT_TEXT:
		_fail("esophagus: 左上の 文が ちがう（のって いる とき「%s」＝ 空の はず、まって いる とき「%s」）" % [ro_adult, ro_wait])
	for lab in peri2._readout.find_children("*", "Label", true, false):
		if String((lab as Label).text).contains("センチ"):
			_fail("esophagus: 左上の よみだしに センチが 出て いる：%s" % (lab as Label).text)
	if not r2["done"]:
		_fail("esophagus: ep02 を ↑ だけで ゴールに つかない（%.1f 秒）" % r2["t"])
	if r2["hurt"]:
		_fail("esophagus: ep02 を ↑ だけで いったら ハートが へった")
	# 5. きかんに 入れない・左の かべに はさまらない（場所だけ と ep03）
	for which in ["place", "ep03"]:
		if which == "place":
			Game.start_stage("esophagus")
		else:
			_start_eso("ep03")
		lvl = Game.level
		while not lvl.started:
			await get_tree().physics_frame
		await _eso_left(lvl, which, ["move_left"], 6.0, [], 10.0)
		if which == "place":
			Game.start_stage("esophagus")
		else:
			_start_eso("ep03")
		lvl = Game.level
		while not lvl.started:
			await get_tree().physics_frame
		await _eso_left(lvl, which + " ↑←", ["move_up", "move_left"], 40.0, [], 0.0)
	Game.unload_level()
	Game.show_title()
	await get_tree().process_frame


## はたを 出さない 場面（A4）：チェックポイントは だまった もどり点だけ（さおも 旗も 作らない）。「チェックポイント！」も 言わない
func _check_no_flags(lvl, where: String) -> void:
	if lvl.flags_shown():
		_fail("%s: はたを 出す 場面に なって いる（とおりみち・しょくどうは 出さない）" % where)
	for cp in get_tree().get_nodes_in_group("checkpoint"):
		if cp.get_parent() == lvl and (not cp.hidden or cp.find_children("*", "MeshInstance3D", true, false).size() > 0):
			_fail("%s: チェックポイントの はたが 見える" % where)
	for e in _said:
		if e[1] == Level.CHECKPOINT_SAY:
			_fail("%s: 「%s」と 言った" % [where, e[1]])


## しょくどうの じゃまものの ならびが フェアか（A8。データから 計算）：だん 1〜4、かたまり あり（カルテ 2）と なし。
## ・じゃまものの あいだは gap_s 秒 いじょう（なみの はやさで）
## ・どの じゃまものの ところでも 2.4 m いじょうの あいた みち（ゆれ・しんぞうの かべの いちばん ふくらんだ ときも 入れて）
## ・どれも ふつかる 1.2 秒 いじょう 前から 見える（きりの おく × 0.8 の きょり）
## ・せまい ところ（ゲート）の 12 m いないに じゃまものを おかない
## ・2 つめの なみまでの 秒 ＋ のりなおす 0.3 秒 ＋ はねかえりで もどった ぶん が 2.5 秒くらいまで
func _check_eso_fair() -> void:
	var eso := StageDB.get_stage("esophagus")
	var total := 424.0
	Game.start_stage("esophagus")
	var lvl = Game.level
	if lvl != null and lvl.path != null and lvl.path.is_valid():
		total = lvl.path.total
	var gate_at: Array = []
	if lvl != null and lvl.peristalsis != null:
		for g in lvl.peristalsis.gates:
			gate_at.append(float(g["prog"]))
	Game.unload_level()
	var see: float = float(eso["look"]["fog_depth"][1]) * 0.8
	# ある 組み合わせ ぜんぶ（_eg_combos）：だん 1〜4 の かたまり なしと、話の 場面の かたまりの かず × その 場面が なれる だん
	# （やさしく した ときも）。前は かたまり 9 こ × だん 1〜4（かたまりの ある だん 2〜4 は どの 話にも 無い：あわを かたまりから
	# 自動で はなして いた。いまは コースを 手で 書くので、その 組み合わせは 話に 足した ときに ここと コースの きまりが 見る）
	var lump_kinds := {}
	for cb in _eg_combos():
		if not lump_kinds.has(cb[2]):
			lump_kinds[cb[2]] = []
		(lump_kinds[cb[2]] as Array).append(cb[1])
	if not lump_kinds.has(9):
		_fail("eso fair: かたまり 9 この 場面（カルテ 2）を しらべて いない")
	for lumps in lump_kinds:
		for st in lump_kinds[lumps]:
			var row := StageDB.ladder_row(eso, st)
			var stage := eso.duplicate(true)
			stage["lumps"] = lumps
			var plan: Array = Peristalsis.plan(stage, row, total)
			var spd := float(row["speed"])
			var where := "eso fair step %d lumps %d" % [st, lumps]
			var lanes_min := INF
			var gap_min := INF
			for k in plan.size():
				var o: Dictionary = plan[k]
				# あわの 列（となりあう レーンを ふさぐ 2 つ）は 1 つの じゃまものと して 数える（あいだ・あいた レーン）。列の あわは ゆれない
				var in_row: bool = o.has("row")
				var same_row: bool = k > 0 and in_row and plan[k - 1].has("row") and int(plan[k - 1]["row"]) == int(o["row"])
				if k > 0 and not same_row:
					gap_min = minf(gap_min, (float(o["meet"]) - float(plan[k - 1]["meet"])) / spd)
				var sw := float(row["sway"]) if o["kind"] == "bubble" and not in_row else 0.0
				# かべの ふち：しんぞうの ところの 外は ふくらんで いない かべ（HEART_REST。ひだりの レーンの 船は ふれない）。
				# （前は ここが −RIDE_HALF で、ひだりの レーンを いつも「あいて いない」と 数えて いた：1 つだけの あわでは
				# ほかの レーンが あくので ちがいが 出なかった。まんなかと みぎを ふさぐ 列は ひだりの レーンが あく）
				var left := Peristalsis.HEART_REST
				for z in row["heart"]:
					var zz: Array = eso["heart_zones"][z]
					if float(o["meet"]) >= float(zz[0]) * total - 3.0 and float(o["meet"]) <= float(zz[1]) * total + 3.0:
						left = float(row["heart_edge"])
				# あいた レーン（ねんえきの つぶの ゲームから：船は レーンの まんなかを とおる）。前は「じゃまものの ふちから はばの
				# はしまで 2.4 m いじょう」（はば ±4.2 m）。いまは はば ±3.2 m・レーン 3 つ：しんぞうの かべに ふれない レーンの
				# どれかで、まんなかの 船が じゃまものの ぶつかる きょり（当たりの 半径 ＋ ゆれ ＋ 船 0.7 m）から 0.7 m いじょう 外
				# 列は 2 つの あわの どちらからも はなれた レーン（あいた レーン）で はかる
				var hit_r := (0.85 if o["kind"] == "lump" else 0.9) * float(o["r"]) + sw + Peristalsis.SHIP_R
				var lane := -INF
				for c in [-Peristalsis.LANE_W, 0.0, Peristalsis.LANE_W]:
					if c - Peristalsis.SHIP_R >= left - 0.001:
						var room := absf(c - float(o["side"])) - hit_r
						for o2 in plan:
							if in_row and o2.has("row") and int(o2["row"]) == int(o["row"]):
								room = minf(room, absf(c - float(o2["side"])) - hit_r)
						lane = maxf(lane, room)
				lanes_min = minf(lanes_min, lane)
				if lane < 0.7:
					_fail("%s: %s（%.0f m）の ところに あいた レーンが ない（いちばん あいた レーンの 船と ぶつかる きょりの あいだ %.1f m。0.7 m いじょう）" % [where, o["kind"], o["meet"], lane])
				for gp in gate_at:
					if absf(float(o["meet"]) - gp) < 12.0:
						_fail("%s: %s（%.0f m）が せまい ところ（%.0f m）に 近い" % [where, o["kind"], o["meet"], gp])
			if gap_min < float(row["gap_s"]) - 0.01:
				_fail("%s: じゃまものの あいだが %.2f 秒（%.1f 秒 いじょう）" % [where, gap_min, row["gap_s"]])
			if see / spd < 1.2:
				_fail("%s: じゃまものが %.2f 秒 前からしか 見えない" % [where, see / spd])
			# おちた ときに なくす 時間：2 つめの なみまで ＋ のりなおし 0.3 ＋ はねかえりで うしろへ もどった ぶん（7 m/s × 0.25 秒 ÷ なみの はやさ）
			# （前は：2.5 秒くらいまで。いまは どの だんも 2 つめの なみまで 0.8 秒：ぶつかった だいかは こぼれる つぶで、まつ 時間で ない）
			var cost := float(row["second_delay"]) + 0.3 + 7.0 * 0.25 / spd * 2.0
			if absf(float(row["second_delay"]) - 0.8) > 0.001 or cost > 1.4:
				_fail("%s: おちると %.1f 秒 なくす（second_delay %.1f 秒。どの だんも 0.8 秒・あわせて 1.4 秒まで）" % [where, cost, float(row["second_delay"])])
			# かべぎわ（± RIDE_HALF）にも じゃまものが ある（← だけ・→ だけで ぜんぶ よけられない。だん 2 から。だん 1 は かたまりの とき）
			if plan.size() > 0:
				var walls := [false, false]
				for o in plan:
					var sw := float(row["sway"]) if o["kind"] == "bubble" and not o.has("row") else 0.0
					if float(o["side"]) - float(o["r"]) - sw - Peristalsis.SHIP_R < -Peristalsis.RIDE_HALF + 0.9:
						walls[0] = true
					if float(o["side"]) + float(o["r"]) + sw + Peristalsis.SHIP_R > Peristalsis.RIDE_HALF - 0.9:
						walls[1] = true
				if walls.has(false):
					_fail("%s: かべぎわに じゃまものが ない がわが ある（ひだり %s・みぎ %s）" % [where, walls[0], walls[1]])
			if float(row["heart_edge"]) + 0.0 > Peristalsis.RIDE_HALF - 2.4:
				_fail("%s: しんぞうの かべの よこの あいた みちが 2.4 m より せまい" % where)
			_info("%s: %d こ、あいだ いちばん %.2f 秒、あいた レーンの よゆう いちばん %.1f m、%.1f 秒 前から 見える、おちると %.1f 秒" % [where, plan.size(), gap_min if gap_min != INF else 0.0, lanes_min if lanes_min != INF else 8.4, see / spd, cost])
	# かたまりの カルテ 2：どの 3 ぶんの 1 にも まんなか ±1 m の かたまり（↑ だけの 船も であう）
	var st2 := eso.duplicate(true)
	st2["lumps"] = 9
	var thirds := [false, false, false]
	for o in Peristalsis.plan(st2, StageDB.ladder_row(eso, 1), total):
		if o["kind"] == "lump" and absf(float(o["side"])) <= 1.0:
			thirds[clampi(int(float(o["meet"]) / total * 3.0), 0, 2)] = true
	if thirds.has(false):
		_fail("eso fair: まんなかの かたまりが ない 3 ぶんの 1 が ある（%s）" % [thirds])


## 口の とおりみち（C）を 1 本：mode ＝ "pilot"／"up"（↑ だけ）／"none"。{done, t, got, n, result}
func _mouth_run(ep_id: String, mode: String, limit := 45.0) -> Dictionary:
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	Game.start_episode(ep_id, "scene", 0)
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var sr: SalivaRun = lvl.saliva_run
	if sr == null:
		_fail("mouth %s: とおりみちに だえきが ない" % ep_id)
		return {}
	var t := 0.0
	var chip_bad := ""
	while t < limit and not lvl.finished:
		if mode == "pilot":
			Autopilot.drive(lvl, get_tree())
		elif mode == "up":
			Input.action_press("move_up")
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		# 左上の よみだしと カードの ふだ（だえきの カード）は 重ならない
		var hud = Game.hud
		var chip = hud.card_chip() if hud != null else null
		var ro = hud.ride_readout() if hud != null else null
		if chip != null and ro != null and chip_bad == "" and chip.get_global_rect().intersects(hud.hud_rects().get("readout", Rect2())):
			chip_bad = "%s / %s" % [chip.get_global_rect(), ro.get_global_rect()]
	Input.action_release("move_up")
	lvl.player.autopilot_target = Vector3.INF
	if chip_bad != "":
		_fail("mouth %s %s: カードの ふだが よみだしに 重なる（%s）" % [ep_id, mode, chip_bad])
	var hud2 = Game.hud
	if hud2 == null or hud2.ride_readout() == null:
		_fail("mouth %s %s: 左上に だえきの よみだしが ない" % [ep_id, mode])
	var out := {"done": lvl.finished, "t": t, "got": sr.got, "n": sr.drops.size(), "result": lvl.pass_result.duplicate()}
	if lvl.damage_taken:
		_fail("mouth %s %s: ハートが へった" % [ep_id, mode])
	_check_no_flags(lvl, "mouth %s %s" % [ep_id, mode])
	_info("mouth %s %s: %s 秒 %.1f、だえき %d / %d、けっか %s" % [ep_id, mode, "ついた" if lvl.finished else "つかない", t, sr.got, sr.drops.size(), out["result"]])
	return out


## 口の とおりみち：自動操縦は ぜんぶ ひろう（tier 3）。↑ だけ・なにも しないは 0〜1 こ。↑ だけでも 40 秒 いないに つく
func _check_mouth_pass() -> void:
	_info("=== mouth pass ===")
	for ep_id in ["ep02", "ep03"]:
		var a: Dictionary = await _mouth_run(ep_id, "pilot")
		var u: Dictionary = await _mouth_run(ep_id, "up")
		var n: Dictionary = await _mouth_run(ep_id, "none", 12.0)
		if a.is_empty() or u.is_empty() or n.is_empty():
			continue
		if not a["done"] or a["got"] != a["n"] or int(a["result"].get("tier", 0)) != 3 or a["result"].get("kind") != "saliva":
			_fail("mouth %s: 自動操縦が だえきを ぜんぶ ひろわない（%s）" % [ep_id, a])
		if not u["done"] or u["t"] > MAX_PASS_SECONDS or u["got"] > 1 or u["got"] >= a["got"]:
			_fail("mouth %s: ↑ だけ：%s（40 秒 いないに つき、だえきは 1 こ まで）" % [ep_id, u])
		if n["got"] > 1:
			_fail("mouth %s: なにも しないで だえきが %d こ" % [ep_id, n["got"]])
		if u["got"] == 0 and int(u["result"].get("tier", 0)) != 1:
			_fail("mouth %s: 0 こ なのに とうちゃく（tier 1）で ない：%s" % [ep_id, u["result"]])
	# ぴゅっと でる しずく（3 だんめ）：きえて いる あいだは ひろえない
	var d := SalivaDrop.new()
	d.show_s = 4.0
	d.hide_s = 2.0
	if not d.is_shown_at(0.5) or d.is_shown_at(4.5) or not d.is_shown_at(6.5):
		_fail("mouth: ぴゅっと でる しずくの 見える 時間が ちがう")
	d.free()
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)


## ブラウザ版の 確かめ用の 入口（URL の ?place=<場所の id>。game.gd）：URL の 読みかた、場所だけが 開く こと、
## 本物の セーブを さわらない こと（べつの ファイル・毎回 空）、カルテえらびへ もどると 本物に もどる こと
func _check_place_door() -> void:
	_info("=== place door ===")
	for q in [["?place=vessel", "vessel"], ["?musictest&place=mouth", "mouth"], ["place=vessel", "vessel"], ["?place=nowhere", ""], ["?place=", ""], ["?places=vessel", ""], ["?place=vessel=x", ""], ["", ""]]:
		if Game.place_from_query(q[0]) != q[1]:
			_fail("place door: 「%s」を「%s」と 読んだ（正しくは「%s」）" % [q[0], Game.place_from_query(q[0]), q[1]])
	if Game.web_place() != "":
		_fail("place door: ブラウザで ないのに 確かめる 場所が ある（%s）" % Game.web_place())
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.mark_card("mouth", "stage")
	var real := SaveData.path
	for n in 2:
		Game.start_place_check("vessel")
		await get_tree().physics_frame
		if SaveData.path != Game.PLACE_CHECK_SAVE or SaveData.path == real:
			_fail("place door: 確かめの あいだ 本物の セーブを 使って いる（%s）" % SaveData.path)
		if Game.level == null or Game.current_stage_id != "vessel" or not Game.episode.is_empty():
			_fail("place door: 場所だけが 開かない（%s）" % Game.current_stage_id)
		if SaveData.card_seen("mouth", "stage") or SaveData.card_seen("vessel", "cholesterol"):
			_fail("place door: 確かめの セーブが 空で ない（%d 回め）" % (n + 1))
		if SaveData.setting("volume") != 0.0:
			_fail("place door: 音の 大きさの 設定を 写して いない（%s）" % SaveData.setting("volume"))
		SaveData.mark_card("vessel", "cholesterol")
		if n == 0:
			Game.retry_stage()   # ポーズの「やりなおす」：確かめの セーブの まま
			await get_tree().physics_frame
			if SaveData.path != Game.PLACE_CHECK_SAVE or Game.current_stage_id != "vessel":
				_fail("place door: やりなおすと 確かめから ぬけた")
			Game.show_episode_select()
		else:
			Game.show_title()
		await get_tree().process_frame
		if SaveData.path != real:
			_fail("place door: もどっても 本物の セーブに もどらない（%s）" % SaveData.path)
		if not SaveData.card_seen("mouth", "stage") or SaveData.card_seen("vessel", "cholesterol"):
			_fail("place door: 確かめで 見た カードが 本物の セーブに 入った（または 本物が 消えた）")
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)


## だえきの たび（C3）：口で あつめた かず（3 こまで）が しょくどうへ。とばした・つづきから は 2 こ。
## けっかが セーブと みちの ちずへ（D1）
func _check_trip() -> void:
	_info("=== trip ===")
	# 1. 口を 遊んで しょくどうへ（ep02）：ボタンを おして つぎの 場面まで
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	Game.start_episode("ep02", "scene", 0)
	var lvl = Game.level
	var t := 0.0
	var stamp_seen := false
	while t < 90.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var cur = Game.level
		if cur != null and is_instance_valid(cur) and cur.started and not cur.finished:
			if cur != lvl and Game.scene_index == 1:
				break
			Autopilot.drive(cur, get_tree())
			continue
		var scr = Game.screen()
		if scr is HopScreen:
			stamp_seen = scr.stamp_label != null and String(scr.stamp_label.text).replace(T.WJ, "") == "つるつる" and scr.stamp_loud
		if scr != null and scr.has_method("locked") and not scr.locked():
			var fo := _focused_button(scr)
			if fo != null:
				fo.pressed.emit()
	if Game.level == null or Game.scene_index != 1 or Game.level.peristalsis == null:
		_fail("trip: ep02 の 口の あと しょくどうに 来ない")
	else:
		if Game.level.peristalsis.saliva != 3 or int(Game.trip.get("saliva", -1)) != 3:
			_fail("trip: 口で 3 こ あつめたのに しょくどうで %d こ（trip %s）" % [Game.level.peristalsis.saliva, Game.trip])
		if not stamp_seen:
			_fail("trip: みちの ちずに「つるつる」の スタンプが ぽんと 出ない")
		if int(SaveData.pass_best("ep02", 0).get("tier", 0)) != 3:
			_fail("trip: 口の けっかが セーブに ない：%s" % SaveData.data["pass_best"])
	# 2. つづきから（口の あと）・とおりみちを とばす：2 こ
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_resume("ep02", 1, "")
	for how in ["resume", "skip"]:
		if how == "resume":
			Game.resume_episode()
		else:
			Game.start_episode("ep02", "hop", -1)
		t = 0.0
		while t < 20.0 and not (Game.level != null and is_instance_valid(Game.level) and Game.level.started):
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			var scr = Game.screen()
			if scr != null and scr.has_method("locked") and not scr.locked():
				var fo := _focused_button(scr)
				if fo != null:
					fo.pressed.emit()
		var pl = Game.level
		if pl == null or pl.peristalsis == null or pl.peristalsis.saliva != Game.SKIP_SALIVA:
			_fail("trip %s: しょくどうに だえきが %s こ（%d の はず）" % [how, pl.peristalsis.saliva if pl != null and pl.peristalsis != null else "?", Game.SKIP_SALIVA])
		else:
			_info("trip %s: しょくどうに だえき %d こ" % [how, pl.peristalsis.saliva])
		Game.unload_level()
	# 3. つづきから 入った みちの ちず（いま おえた けっかが ない）：セーブの いちばん よい けっかを 音 なしで
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.record_pass("ep03", 0, {"kind": "saliva", "tier": 2, "value": 1, "falls": 0})
	Game.start_episode("ep03", "hop", 0)
	var hs = Game.screen()
	if not (hs is HopScreen) or hs.stamp_label == null or String(hs.stamp_label.text).replace(T.WJ, "") != "しっとり" or hs.stamp_loud or not hs.fits():
		_fail("trip: のこった けっかの スタンプが みちの ちずに 出ない")
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	Game.show_episode_select()


## しょくどうの 場面から はじめる（だえき 0 こ。とちゅうから 入ると 口を とばした ことに なって 2 こ もらえるので）
func _start_eso(ep_id: String) -> void:
	Game.test_overrides = {"saliva": 0}
	Game.start_episode(ep_id, "scene", 1)
	Game.test_overrides = {}


## しょくどうを 1 本 はしらせる：mode ＝ "pilot"（自動操縦）／"up"（↑ だけ）／"none"（なにも おさない）。
## sets は 場面の 辞書に 書く 数（step・saliva）。{done, t, gates, falls, ...}
func _eso_run(ep_id: String, scene: int, mode: String, sets: Dictionary, limit := 60.0) -> Dictionary:
	var s2 := {"saliva": 0}   # だえき なしで くらべる（とちゅうから 入ると 口を とばした ことに なって 2 こ もらえる。game.gd の _fill_trip）
	s2.merge(sets, true)
	Game.test_overrides = s2
	Game.start_episode(ep_id, "scene", scene)
	Game.test_overrides = {}
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	_said.clear()
	var peri = lvl.peristalsis
	var p = lvl.player
	var hearts0: int = p.hearts
	var t := 0.0
	while t < limit and not lvl.finished:
		if mode == "pilot":
			Autopilot.drive(lvl, get_tree())
		elif mode == "up":
			Input.action_press("move_up")
		elif mode == "left" or mode == "right":
			Input.action_press("move_" + mode)
		elif mode.begins_with("tap"):
			# ← → を かわりばんこに ちょん ちょん（tap04 ＝ 0.4 秒ずつ）。子どもが よく する 入力
			var per := float(mode.substr(3)) / 10.0
			var lft := int(t / per) % 2 == 0
			if lft:
				Input.action_release("move_right")
				Input.action_press("move_left")
			else:
				Input.action_release("move_left")
				Input.action_press("move_right")
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	for a in ["move_up", "move_left", "move_right"]:
		Input.action_release(a)
	p.autopilot_target = Vector3.INF
	var out := {"done": lvl.finished, "t": t, "gates": peri.gates_lit(), "falls": peri.falls, "saves": peri.saves,
		"carriers": peri.max_carriers, "pickup": peri.pickup_max, "hold": peri.door_hold_max, "door_bad": peri.door_open_bad,
		"shoves": peri.shoves, "rims": peri.rim_bumps, "hurt": p.hearts < hearts0 or lvl.damage_taken, "waves": peri.waves_made,
		"result": lvl.pass_result.duplicate(), "wait": peri.second_wait(), "delay": peri.second_delay, "step": peri.step,
		"silent": peri.silent_losses, "lane": peri.lane_max, "bumps": peri.bumps,
		"points": peri.points, "max": peri.points_max, "marks": peri.marks.duplicate(), "barriers": peri.barriers, "spills": peri.spills, "spilled": peri.spilled}
	var where := "eso %s:%d %s %s" % [ep_id, scene, mode, sets]
	_info("%s: 点 %d／%d（しるし %s）・バリア %d まい・こぼした %d 回 %d 点" % [where, out["points"], out["max"], out["marks"], out["barriers"], out["spills"], out["spilled"]])
	_info("%s: %.1f 秒 %s、ゲート %d（%s）、おちた %d、つるん %d、おされた %d、ふち %d、なみ %d、のりなおし いちばん %.2f 秒、とびらで まった いちばん %.2f 秒、のって いる ときの よこ いちばん %.1f m" % [
		where, t, "ついた" if out["done"] else "つかない", out["gates"], peri.gates_text(), out["falls"], out["saves"], out["shoves"], out["rims"], out["waves"], out["pickup"], out["hold"], out["lane"]])
	if out["silent"] > 0:
		_fail("%s: ぶつからずに なみから %d かい はなれた（おちるのは ぶつかった ときだけ）" % [where, out["silent"]])
	if out["falls"] > 5:
		_fail("%s: %d かい おちた（6 かいめは ない）" % [where, out["falls"]])
	if out["rims"] > 1:
		_fail("%s: とびらの ふちに %d かい ぶつかった（1 かいまで）" % [where, out["rims"]])
	if out["lane"] > Peristalsis.RIDE_HALF + 0.6:
		_fail("%s: なみに のった 船が よこ %.1f m まで いった（かべに こする。%.1f まで）" % [where, out["lane"], Peristalsis.RIDE_HALF + 0.6])
	if not out["done"]:
		_fail("%s: %.0f 秒で つかない" % [where, limit])
	if out["hurt"]:
		_fail("%s: ハートが へった（しょくどうでは へらない）" % where)
	if out["carriers"] > 1:
		_fail("%s: 船を のせられる なみが %d こ あった（1 つ だけ）" % [where, out["carriers"]])
	if out["pickup"] > out["delay"] + 0.3 + 0.05:
		_fail("%s: おちてから %.2f 秒 たって のった（%.1f ＋ 0.3 秒まで）" % [where, out["pickup"], out["delay"]])
	if out["hold"] > out["delay"] + 0.6:
		_fail("%s: しまった とびらで %.2f 秒 まった（%.1f ＋ 0.6 秒まで）" % [where, out["hold"], out["delay"]])
	if out["door_bad"] > 0:
		_fail("%s: なみが ないのに とびらが ひらいて いた（%d フレーム）" % [where, out["door_bad"]])
	# 場面の けっか：kind "wave"、tier ＝ とった バリア ＋ 1、value ＝ 点（前は：value ＝ 光った ゲートの かず）
	if out["done"] and (out["result"].get("kind", "") != "wave" or int(out["result"].get("value", -1)) != out["points"] or int(out["result"].get("tier", 0)) != out["barriers"] + 1):
		_fail("%s: 場面の けっか（pass_result）が ちがう：%s（点 %d・バリア %d まい：tier ＝ バリア ＋ 1・value ＝ 点）" % [where, out["result"], out["points"], out["barriers"]])
	_check_no_flags(lvl, where)
	return out


## あそぶ ほうが なにも しないより よい（だん 1：カルテ 2、だん 2：カルテ 3）。どの だんでも ↑ だけ・なにも しないで 40 秒 いないに つく。
## 「ゲート」は いま とった 大きい つぶの かず（前は：きれいに とおった せまい ところ。gates_lit() の いみが かわった：どちらも
## 自動操縦は 3、うごかさない 船は それより 少ない）。点も 同じ むきで 見る（自動操縦 ＞ うごかさない 船）
func _check_eso_play() -> void:
	for sc in [["ep02", 1], ["ep03", 1]]:
		var pr: Dictionary = await _eso_run(sc[0], sc[1], "pilot", {})
		var ur: Dictionary = await _eso_run(sc[0], sc[1], "up", {})
		var nr: Dictionary = await _eso_run(sc[0], sc[1], "none", {})
		if pr["gates"] != 3:
			_fail("eso %s: 自動操縦で せまい ところが %d つ しか 光らない（3 つ）" % [sc[0], pr["gates"]])
		if pr["falls"] != 0 or pr["result"].get("tier", 0) != 3:
			_fail("eso %s: 自動操縦が %d かい おちた（けっか %s）" % [sc[0], pr["falls"], pr["result"]])
		if pr["barriers"] != 2 or pr["points"] * 100 < pr["max"] * 85:
			_fail("eso %s: 自動操縦の 点が %d／%d・バリア %d まい（85 %% いじょう・2 まい）" % [sc[0], pr["points"], pr["max"], pr["barriers"]])
		for r in [["↑ だけ", ur], ["なにも しない", nr]]:
			var rr: Dictionary = r[1]
			if rr["gates"] >= pr["gates"] or rr["t"] <= pr["t"] + 0.5 or rr["points"] >= pr["points"]:
				_fail("eso %s: %s（ゲート %d・%.1f 秒・%d 点）が 自動操縦（%d・%.1f 秒・%d 点）より わるく ない" % [sc[0], r[0], rr["gates"], rr["t"], rr["points"], pr["gates"], pr["t"], pr["points"]])
		# ← だけ・→ だけ（かべぎわを いく）も 自動操縦より 光らない（かべぎわにも じゃまものが ある）
		for side in ["left", "right"]:
			var hr: Dictionary = await _eso_run(sc[0], sc[1], side, {})
			if hr["gates"] >= pr["gates"] or hr["points"] >= pr["points"]:
				_fail("eso %s: %s だけ（ゲート %d・%.1f 秒・%d 点）が 自動操縦（%d・%.1f 秒・%d 点）と 同じ" % [sc[0], side, hr["gates"], hr["t"], hr["points"], pr["gates"], pr["t"], pr["points"]])
		# 口から もって くる だえき（3 こ・とばした ときの 2 こ）が あっても、なにも しない・↑ だけは 自動操縦より 少ない
		# （前は：だえきの つるんは つぎの せまい ところを 光らせない。いまは：つるんは つぶを こぼさない だけで、となりの レーンの
		# 大きい つぶ・ひもは うごかさない 船には とれない）
		for sv in [3, Game.SKIP_SALIVA]:
			for mode in ["none", "up"]:
				var sr: Dictionary = await _eso_run(sc[0], sc[1], mode, {"saliva": sv})
				if sr["gates"] >= pr["gates"] or sr["points"] >= pr["points"]:
					_fail("eso %s: だえき %d こで %s（ゲート %d・%d 点）が 自動操縦（%d・%d 点）と 同じ" % [sc[0], sv, mode, sr["gates"], sr["points"], pr["gates"], pr["points"]])
				if sr["spills"] > 0 and sr["saves"] < sv:
					_fail("eso %s: だえき %d こ（つかった %d）が のこって いるのに つぶを こぼした（%d 回）" % [sc[0], sv, sr["saves"], sr["spills"]])
	for st in range(1, 5):
		for sc in [["ep02", 1], ["ep03", 1]]:
			# ← → の ちょん ちょん（0.4 秒・0.8 秒）も：かべに こすって なみから おちて 40 秒を こえて いた
			for mode in ["up", "none", "tap04", "tap08"]:
				var r: Dictionary = await _eso_run(sc[0], sc[1], mode, {"step": st})
				if r["step"] != st:
					_fail("eso %s step %d: だんが %d に なった" % [sc[0], st, r["step"]])
				if r["t"] > 40.0:
					_fail("eso %s step %d %s: %.1f 秒（40 秒まで）" % [sc[0], st, mode, r["t"]])
	Game.unload_level()


## 船を 道の prog m、よこ side m に おく（なみの ことは かえない）
func _eso_put(lvl, prog: float, side: float) -> void:
	var smp: Dictionary = lvl.path.sample(prog)
	var d: Vector3 = smp["direction"]
	var right := Vector3(d.x, 0.0, d.z).normalized().cross(Vector3.UP)
	lvl.player.global_position = (smp["position"] as Vector3) + right * side
	lvl.player.velocity = d * 2.0


## い（胃）の とびら（B5）：なみが ないと しまって 船を まつ（2 つめの なみの 秒 ＋ 0.6 秒まで）。2 だんめ から ふちに ぶつかる
func _check_eso_door() -> void:
	# 1. おちて すぐ とびらに つく（ep03・だん 2）：とびらの 4 m 手前で おちる → まって → つぎの なみで とおる。
	# なにも 押さない（前は ↑ で とびらへ はしらせて いた。なみの 上で ↑ は きかなく なったので、12 m 手前から ながれ
	# 2 m/s で いくと、つく 前に 2 つめの なみ（second_delay 秒）が とびらを ひらいて しまい、まつ ところが 見えない）
	_start_eso("ep03")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var peri = lvl.peristalsis
	var cp: float = peri._cardia["prog"]
	# つく 線（とびらの finish_before m 手前。しまった とびらの 見えない かべも ここ）から はかる：線の 3 m 手前で おちる・
	# なみは 線の 8 m 手前。とびらから はかった 数（4 m・9 m）の ままだと、線が とびらの 3.5 m 手前に なった とき 船は
	# かべが 出る ところ（線の 1 m 手前）より 先に 置かれて、しまった とびらの 前で またずに ついた
	var line: float = cp - float(peri.finish_before)
	await _sim_wait(1.2)
	# よこ −2.0 m に おく：とびらの 前の 大きい つぶ（まんなか。とれる きょり 1.8 m）に とどかない
	# （しらべが 船を はこぶと、あいだの つぶは はこんだ 道の 上の ものを とる）
	_eso_put(lvl, line - 3.0, -2.0)
	peri.waves[0] = line - 8.0
	await _sim_wait(0.1)
	peri._lose_wave(lvl.path.progress_at(lvl.player.global_position))
	var t := 0.0
	var shut_seen := false
	var at_door := 0.0      # とびらが しまって いて、船が つく 線の 2 m 手前より 先に いた 秒（とびらの 前で まった）
	var shut_pp := -INF     # とびらが しまって いる あいだの 船の いちばん 先
	while t < 12.0 and not lvl.finished:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		shut_seen = shut_seen or not peri.door_open
		if not peri.door_open:
			var spp: float = lvl.path.progress_at(lvl.player.global_position)
			shut_pp = maxf(shut_pp, spp)
			if spp > line - 2.0:
				at_door += get_physics_process_delta_time()
	_info("eso door: しまった とびらの 前で まった %.2f 秒、しまって いる あいだの 船の いちばん 先 とびらの %.2f m 手前" % [at_door, cp - shut_pp])
	# （しまって いる あいだの いちばん 先は 見るだけ：とびらの かべ（DoorPlug）を 消しても 船は とびらの わで 0.98 m 手前に とまる）
	if at_door < 0.2:
		_fail("eso door: 船が しまった とびらの 前で まって いない（%.2f 秒）" % at_door)
	_info("eso door: おちて とびらへ：%s、%.1f 秒で ついた、とびらで まった いちばん %.2f 秒（%.1f ＋ 0.6 まで）、ゲート %s" % ["しまった" if shut_seen else "しまらない", t, peri.door_hold_max, peri.second_delay, peri.gates_text()])
	if not shut_seen or peri.door_hold_max <= 0.0:
		_fail("eso door: なみから おちても とびらが しまらない・まって いない")
	if peri.door_hold_max > peri.second_delay + 0.6:
		_fail("eso door: とびらで %.2f 秒 まった" % peri.door_hold_max)
	# （前は：おちた あとの とびらは 光らない ＝ きれいに とおった ときだけ 光る。いまは とびらの しるしは とびらの 前の
	# 大きい つぶ：とらなかった 船の とびらは 光らない。光った かず ＝ とった 大きい つぶの かず）
	if not lvl.finished:
		_fail("eso door: しまった とびらの あと つかない")
	elif peri.gates[2]["lit"] or peri.gates_lit() != peri.beads.big_got:
		_fail("eso door: 大きい つぶを とらなかった 船の とびらが 光った（光った %d・とった 大きい つぶ %d）" % [peri.gates_lit(), peri.beads.big_got])
	# 2. ふち（だん 2）：とびらの 30 m 手前から よこ 3.4 m で なみに のって いく → ふちに ぶつかる。だん 1 は ぶつからない
	for st in [2, 1]:
		Game.test_overrides = {"step": st, "saliva": 0}
		Game.start_episode("ep03", "scene", 1)
		Game.test_overrides = {}
		lvl = Game.level
		while not lvl.started:
			await get_tree().physics_frame
		peri = lvl.peristalsis
		cp = peri._cardia["prog"]
		await _sim_wait(1.2)
		_eso_put(lvl, cp - 30.0, 3.0)
		peri.waves[0] = cp - 34.0
		t = 0.0
		var max_side := 0.0
		while t < 12.0 and not lvl.finished:
			var pp: float = lvl.path.progress_at(lvl.player.global_position)
			# ふちに ぶつかったら 子どもと 同じ ように まんなかへ もどす
			var sd: float = peri._side_of(lvl.player.global_position, pp)
			if peri.rim_bumps == 0:
				if sd < 3.0:
					Input.action_press("move_right")
				else:
					Input.action_release("move_right")
			else:
				Input.action_release("move_right")
				if sd > 0.5:
					Input.action_press("move_left")
				else:
					Input.action_release("move_left")
			if pp > cp - 6.0 and pp < cp + 1.0:
				max_side = maxf(max_side, absf(peri._side_of(lvl.player.global_position, pp)))
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
		Input.action_release("move_right")
		Input.action_release("move_left")
		_info("eso door step %d: よこ %.1f m で とびらへ：ふちに %d かい、%.1f 秒で %s、ゲート %s、こぼした %d 回" % [st, max_side, peri.rim_bumps, t, "ついた" if lvl.finished else "つかない", peri.gates_text(), peri.spills])
		if st == 2 and (peri.rim_bumps != 1 or peri.gates[2]["lit"]):
			_fail("eso door: だん 2 で ふち（%.1f m）を とおっても ぶつからない" % peri.door_half)
		# とびらの ふちでは つぶを こぼさない（ここまで あつめた つぶは い（胃）へ もって 入る）
		if peri.spills != 0:
			_fail("eso door step %d: とびらの ふちで つぶを こぼした（%d 回）" % [st, peri.spills])
		if st == 1 and peri.rim_bumps > 0:
			_fail("eso door: だん 1 で ふちに ぶつかった")
		if not lvl.finished:
			_fail("eso door step %d: ふちの あと つかない" % st)
	Game.unload_level()


## だえきで つるん（B6）：もって いる しずくを 1 つ つかって、なみに のった まま。つぶは こぼさない。
## （前は：つるんでも つぎの せまい ところは 光らない ＝ _clean が false。いまは せまい ところは 大きい つぶで 光るので、
## つるんの だいかは しずく 1 つ だけ：点が へらない・こぼれない ことを 見る）
func _check_eso_saliva() -> void:
	for n in [1, 3]:
		Game.test_overrides = {"saliva": n}
		Game.start_episode("ep02", "scene", 1)
		Game.test_overrides = {}
		var lvl = Game.level
		while not lvl.started:
			await get_tree().physics_frame
		var peri = lvl.peristalsis
		var p = lvl.player
		var t := 0.0
		while not peri.riding and t < 5.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
		var pp: float = lvl.path.progress_at(p.global_position)
		for lp0 in peri.lumps:
			lp0.prog = -80.0
		var lp = peri.lumps[0]
		lp.prog = pp + 6.0
		lp.carried = false
		lp.side = peri._side_of(p.global_position, pp)
		t = 0.0
		peri.points = 9   # こぼせる 点を もたせる（こぼれない ことを 見る）
		while peri.saves == 0 and peri.falls == 0 and t < 3.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
		await _sim_wait(0.3)
		var moved: float = absf(peri._side_of(p.global_position, lvl.path.progress_at(p.global_position)) - lp.side)
		_info("eso saliva %d: つるん %d、おちた %d、なみ %s、のこり %d、かたまりから よこ %.1f m" % [n, peri.saves, peri.falls, peri.riding, peri.saliva, moved])
		if peri.saves != 1 or peri.falls != 0 or not peri.riding or peri.saliva != n - 1:
			_fail("eso saliva %d: だえきで すべらない（つるん %d、おちた %d、なみ %s）" % [n, peri.saves, peri.falls, peri.riding])
		if peri.spills != 0 or peri.points < 9:
			_fail("eso saliva %d: だえきで すべったのに つぶを こぼした（%d 回、点 9 → %d）" % [n, peri.spills, peri.points])
		if moved < 1.2:
			_fail("eso saliva %d: つるんで %.1f m しか すべらない（やく 1.5 m）" % [n, moved])
	Game.unload_level()


## しんぞうの となり（ep03）：いちばん ふくらんだ かべに さわると まんなかへ おされる。おちない・ハートも ゲートも へらない
func _check_eso_heart() -> void:
	_start_eso("ep03")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var peri = lvl.peristalsis
	if peri.heart_zones.is_empty():
		_fail("eso heart: ep03 に しんぞうの ところが ない")
		return
	var z: Vector2 = peri.heart_zones[0]
	for b in peri.bubbles:
		b.prog = -80.0
	await _sim_wait(1.2)
	_eso_put(lvl, z.x + 2.0, -2.0)
	peri.waves[0] = z.x - 3.0
	var hearts0: int = lvl.player.hearts
	var t := 0.0
	var side0 := -2.0
	var side_after := -2.0
	while peri.shoves == 0 and t < 3.0:
		var pp: float = lvl.path.progress_at(lvl.player.global_position)
		side0 = peri._side_of(lvl.player.global_position, pp)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	await _sim_wait(0.4)
	side_after = peri._side_of(lvl.player.global_position, lvl.path.progress_at(lvl.player.global_position))
	_info("eso heart: %.2f 秒で おされた（%d）、よこ %.1f → %.1f m、なみ %s、おちた %d、ハート %d → %d、きれい %s、しんぱく %.0f" % [t, peri.shoves, side0, side_after, peri.riding, peri.falls, hearts0, lvl.player.hearts, peri._clean, peri.bpm])
	if peri.shoves < 1 or side_after < side0 + 1.0:
		_fail("eso heart: かべに おされない")
	if peri.falls > 0 or not peri.riding or lvl.player.hearts < hearts0 or not peri._clean or peri.spills > 0:
		_fail("eso heart: かべに おされて なみ・ハート・ゲート・つぶが へった（こぼした %d 回）" % peri.spills)
	# どくん の 間かく ＝ 60 / しんぱく
	var n0: int = peri._beat_n
	await _sim_wait(60.0 / peri.bpm * 3.0 + 0.02)
	if peri._beat_n - n0 != 3:
		_fail("eso heart: どくん の かずが %d（3 の はず）" % (peri._beat_n - n0))
	Game.unload_level()


## やさしく なる（A6）：6 かい ぶつけても 6 かいめは おちない。3 かいめ から 2 つめの なみが 0.6 秒、前の じゃまものは 0.8 倍で ゆれない
func _check_eso_ease() -> void:
	_start_eso("ep03")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var peri = lvl.peristalsis
	var p = lvl.player
	await _sim_wait(1.2)
	var log_line: Array[String] = []
	for k in 6:
		var pp: float = lvl.path.progress_at(p.global_position)
		# ぶつかった あわは われる（popped：もう ぶつからない。列は 2 つ とも）：まだ われて いない あわを えらぶ
		var b = null
		for bb in peri.bubbles:
			if bb.prog > pp and not bb.popped and (b == null or bb.prog < b.prog):
				b = bb
		if b == null:
			break
		var t := 0.0
		while (peri._off > 0.0 or not peri.riding) and t < 4.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
		var f0: int = peri.falls
		peri.on_obstacle_touched(b, p)
		await _sim_wait(0.05)
		log_line.append("%d:%s→%d(wait %.1f, scale %.1f, ghost %s)" % [k + 1, "fall" if peri.falls > f0 else "none", peri.falls, peri.second_wait(), b.scale.x, b.ghost])
	# 5 かい おちた あと、船の すぐ よこ（前で ない）の じゃまものに ふれても おちない（前は ここで 6 かいめが あった）
	var pp5: float = lvl.path.progress_at(p.global_position)
	var b6 = null
	for bb in peri.bubbles:
		if bb.popped:
			continue
		bb.prog = pp5
		bb.base_side = peri._side_of(p.global_position, pp5)
		bb.side = bb.base_side
		bb.spent = 0.0
		b6 = bb
		break
	await _sim_wait(0.05)
	if b6 == null:
		_fail("eso ease: われて いない あわが のこって いない（6 かいめを ためせない）")
	else:
		var f5: int = peri.falls
		peri._off = 0.0
		peri.on_obstacle_touched(b6, p)
		log_line.append("よこ:%s→%d(ghost %s)" % ["fall" if peri.falls > f5 else "none", peri.falls, b6.ghost])
	_info("eso ease: " + ", ".join(log_line))
	if peri.falls != 5:
		_fail("eso ease: 6 かい ぶつけて おちたのが %d かい（5 の はず。6 かいめは ない）" % peri.falls)
	if peri.second_wait() > 0.61:
		_fail("eso ease: 3 かい おちても 2 つめの なみが はやく ならない")
	var t2 := 0.0
	while not lvl.finished and t2 < 40.0:
		Input.action_press("move_up")
		await get_tree().physics_frame
		t2 += get_physics_process_delta_time()
	Input.action_release("move_up")
	if not lvl.finished:
		_fail("eso ease: 5 かい おちた あと つかない")
	Game.unload_level()


## なみの 番号：船が その なみに のれる ところ（peristalsis の のる はんい）に いる なみ。なければ -1
func _eso_wave_at(peri, pp: float) -> int:
	for i in peri.waves.size():
		if pp >= peri.waves[i] - peri.ZONE_BACK and pp <= peri.waves[i] + peri.ZONE_FRONT + 4.0:
			return peri._wave_ids[i]
	return -1


## ながく のって から ぶつかる（ep02）：船は のって いる あいだに なみの 先頭より 前へ 出て いく（2.5 秒で 10 m ほど）。
## ぶつかった なみには もう のれない（_lost）。おちた すぐ あと（_off の 0.5 秒が おわった とき）に 同じ なみに
## のりなおせたら、かたまりを よけても よけなくても 同じに なる
func _eso_lost() -> void:
	_start_eso("ep02")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var peri = lvl.peristalsis
	var p = lvl.player
	var t := 0.0
	while not peri.riding and t < 12.0:
		Input.action_press("move_up")
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	t = 0.0
	while t < 2.5:
		Input.action_press("move_up")
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	var pp: float = lvl.path.progress_at(p.global_position)
	var w0 := _eso_wave_at(peri, pp)
	for lp0 in peri.lumps:
		lp0.prog = -50.0
	var lp = peri.lumps[0]
	var smp: Dictionary = lvl.path.sample(pp)
	var dflat: Vector3 = smp["direction"]
	dflat.y = 0.0
	lp.prog = pp + 6.0
	lp.carried = false
	lp.side = (p.global_position - (smp["position"] as Vector3)).dot(dflat.normalized().cross(Vector3.UP))
	var b0: int = peri.bumps
	t = 0.0
	while peri.bumps == b0 and t < 3.0:
		Input.action_press("move_up")
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		w0 = _eso_wave_at(peri, lvl.path.progress_at(p.global_position)) if peri.riding else w0
	lp.prog = -50.0
	if peri.bumps == b0 or w0 < 0:
		_fail("esophagus: ながく のって から おいた かたまりに ぶつからない（なみ %d）" % w0)
		Input.action_release("move_up")
		return
	t = 0.0
	var off := false
	var again := -1
	while t < 8.0:
		Input.action_press("move_up")
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		off = off or not peri.riding
		if off and peri.riding:
			again = _eso_wave_at(peri, lvl.path.progress_at(p.global_position))
			break
	Input.action_release("move_up")
	_info("esophagus bump（2.5 秒 のって から）：%.2f 秒で また のった（なみ %d → %d）" % [t, w0, again])
	if again < 0:
		_fail("esophagus: ながく のって から ぶつかった あと 8 秒 たっても なみに のれない")
	# （前は：1.0 秒 いじょう。いまは 2 つめの なみが どの だんも 0.8 秒で 来る：ぶつかった だいかは こぼれる つぶ。
	# 同じ なみに のりなおせない ことと、はねかえって いる 0.5 秒（OFF_TIME）より あとに のる ことは かわらない）
	elif again == w0 or t < 0.7:
		_fail("esophagus: ぶつかった なみに %.2f 秒で のりなおせた（なみ %d → %d。よけなくても かわらない）" % [t, w0, again])


## のった ところを 2 回 数えない（場所だけ）：2 秒 のって、30 m うしろへ もどし、つぎの なみが もとの ところを こえるまで はこぶ（なにも おさない。↑ だと なみより 先に ついて しまう）。
## ride_m は もう とおった ところでは ふえない（前は もどって のりなおすと 数が 2 回 ふえた）
func _eso_recount() -> void:
	Game.start_stage("esophagus")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var peri = lvl.peristalsis
	var p = lvl.player
	var t := 0.0
	while not peri.riding and t < 12.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	t = 0.0
	while t < 2.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	var best: float = lvl.path.progress_at(p.global_position)
	p.global_position = (lvl.path.sample(best - 30.0)["position"] as Vector3) + Vector3.UP * 1.2
	p.velocity = Vector3.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	var m0: float = peri.ride_m
	var rode := false
	t = 0.0
	while t < 10.0 and lvl.path.progress_at(p.global_position) < best:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		rode = rode or peri.riding
	var added: float = peri.ride_m - m0
	_info("esophagus: 30 m もどって のりなおし（%s）、%.1f 秒で もとの ところ %.0f m へ。ride_m は %.1f m ふえた" % ["のった" if rode else "のらない", t, best, added])
	if not rode or lvl.path.progress_at(p.global_position) < best:
		_fail("esophagus: もどった あと なみに のって もとの ところへ もどれない（この テストが 何も 見て いない）")
	elif added > 3.0:
		_fail("esophagus: もう とおった ところを また 数えた（ride_m が %.1f m ふえた）" % added)


## a を sa 秒、b を sb 秒 押して から ↑ で ゴールまで。船が しょくどうの はば（かたがわ 7.2 m）から 出ない こと、
## スタートへ もどされない こと、さいごに つく こと
func _eso_left(lvl, tag: String, a: Array, sa: float, b: Array, sb: float) -> void:
	var p = lvl.player
	var t := 0.0
	var worst := 0.0
	var best := 0.0
	var jumped := false
	var phases := [[a, sa], [b, sb], [["move_up"], 60.0]]
	for ph in phases:
		var tt := 0.0
		while tt < float(ph[1]) and not lvl.finished:
			for act in ph[0]:
				Input.action_press(act)
			await get_tree().physics_frame
			var dt := get_physics_process_delta_time()
			tt += dt
			t += dt
			var pp: float = lvl.path.progress_at(p.global_position)
			var smp: Dictionary = lvl.path.sample(pp)
			var dd: Vector3 = smp["direction"]
			var right := Vector3(dd.x, 0.0, dd.z).normalized().cross(Vector3.UP)
			worst = maxf(worst, absf((p.global_position - (smp["position"] as Vector3)).dot(right)))
			if pp < best - 10.0:
				jumped = true
			best = maxf(best, pp)
		for act in ph[0]:
			Input.action_release(act)
	_info("esophagus %s: よこ いちばん %.1f m、%.1f 秒で %s%s" % [tag, worst, t, "ついた" if lvl.finished else "つかない", "（もどされた）" if jumped else ""])
	if worst > 7.2:
		_fail("esophagus %s: 船が しょくどうの そとへ（よこ %.1f m。きかんに 入った？）" % [tag, worst])
	if jumped:
		_fail("esophagus %s: はさまって うしろへ もどされた" % tag)
	if not lvl.finished:
		_fail("esophagus %s: さいごに ゴールに つかない（%.1f 秒）" % [tag, t])


## 道の まんなかから 右へ 何 m か（peristalsis._side_of と 同じ）
func _side_on_path(lvl, pos: Vector3, prog: float) -> float:
	var smp: Dictionary = lvl.path.sample(prog)
	var dd: Vector3 = smp["direction"]
	return (pos - (smp["position"] as Vector3)).dot(Vector3(dd.x, 0.0, dd.z).normalized().cross(Vector3.UP))


## ↑ だけを 押して ゴールまで。{done, t, max_speed, rides, bumps, hurt, squeezed}
func _eso_forward(lvl, limit: float, tag: String) -> Dictionary:
	var peri = lvl.peristalsis
	var p = lvl.player
	var out := {"done": false, "t": 0.0, "max_speed": 0.0, "rides": 0, "bumps": 0, "hurt": false, "squeezed": 0.0}
	Input.action_press("move_up")
	var t := 0.0
	var next_log := 0.0
	var trace: Array[String] = []
	while t < limit and not lvl.finished:
		Input.action_press("move_up")   # ものしりカードの ポーズで はなされる（touch_controls.gd）ので まいかい 押す
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		var hv := Vector3(p.velocity.x, 0, p.velocity.z).length()
		out["max_speed"] = maxf(out["max_speed"], hv)
		for rr in peri._rings:
			out["squeezed"] = maxf(out["squeezed"], 1.0 - (rr["node"] as Node3D).global_transform.basis.get_scale().x / (rr["basis"] as Basis).get_scale().x)
		if t >= next_log:
			next_log += 1.0
			trace.append("%.0f:%.1f%s" % [t, hv, "W" if peri.riding else ""])
	Input.action_release("move_up")
	out["done"] = lvl.finished
	out["t"] = t
	out["rides"] = peri.ride_count
	out["bumps"] = peri.bumps
	out["hurt"] = lvl.damage_taken
	_info("esophagus %s: ↑ だけで %.1f 秒、なみに のった %d 回・%.0f m、かたまりに %d 回、ハート %d、さいこう %.1f m/s" % [tag, t, peri.ride_count, peri.ride_m, peri.bumps, p.hearts, out["max_speed"]])
	_info("  はやさ（秒:m/s、W ＝ なみに のって いる）%s" % " ".join(PackedStringArray(trace)))
	return out


# ---------------------------------------------------------------- 7. そうじゅう
## ひろい 場所の のりものの 操作（player.gd の is_steering）を 本物の アクションで 動かして 見る：
## ← 1 びょうで 船が ひだりへ 80〜140 ど まわり、その場から ほぼ 動かない。はなして 0.5 びょうで カメラが 船の うしろ（10 ど いない）。
## ↑ で 船の むきへ すすみ、↓ で うしろへ さがる（船も カメラも 向きが かわらない）
func _check_steering(id: String) -> void:
	Game.start_stage(id)
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	for i in 30:
		await get_tree().physics_frame
	var p = lvl.player
	var cam = lvl.camera
	var where := "steer %s" % id
	if not p.is_steering():
		_fail("%s: のりものの 操作に なって いない" % where)
	# はじめての そうじゅうの てびき：まだ 見て いなければ 出る（キーボードの 絵）
	var guide = Game.hud.get_node_or_null("SteerGuide")
	var guide_first := not SaveData.steer_guide_seen()
	if guide_first:
		_check_guide(guide, false, where)
	elif guide != null:
		_fail("%s: 見おわった てびきが また 出た" % where)
	var flow := Vector3.ZERO
	if lvl.flow_speed > 0.0 and lvl.path.is_valid():
		flow = lvl.path.direction_at(p.global_position) * lvl.flow_speed   # ながれの ぶんは さしひく
	var y0: float = HoverBody.yaw_for(p.heading)
	var pos0: Vector3 = p.global_position
	await _hold(["move_left"], 1.0)
	await _hold([], 0.5)
	var turned := rad_to_deg(angle_difference(y0, HoverBody.yaw_for(p.heading)))
	var drift: Vector3 = p.global_position - pos0 - flow * 1.5
	drift.y = 0.0
	var cam_off := rad_to_deg(absf(angle_difference(cam.yaw, HoverBody.yaw_for(p.heading))))
	_info("%s: ← 1s で %.1f ど、ずれ %.2f m、カメラの おくれ %.1f ど" % [where, turned, drift.length(), cam_off])
	if turned < 80.0 or turned > 140.0:
		_fail("%s: ← 1 びょうで 船が %.1f ど まわった（80〜140 の はず）" % [where, turned])
	if drift.length() > 0.5:
		_fail("%s: その場で まわる はずが %.2f m 動いた" % [where, drift.length()])
	if cam_off > 10.0:
		_fail("%s: カメラが 船の うしろに ついて こない（%.1f ど ずれ）" % [where, cam_off])
	var h: Vector3 = p.heading
	var y1: float = HoverBody.yaw_for(h)
	pos0 = p.global_position
	await _hold(["move_up"], 0.6)
	var mv: Vector3 = p.global_position - pos0 - flow * 0.6
	mv.y = 0.0
	if mv.length() < 2.0 or mv.normalized().dot(h) < 0.8:
		_fail("%s: ↑ で 船の むきへ すすまない（%.2f m、むきとの ずれ dot=%.2f）" % [where, mv.length(), mv.normalized().dot(h) if mv.length() > 0.01 else 0.0])
	await _hold([], 0.4)
	# ↓ の 前の 向きから はかる：↑ の あいだに かべに ぶつかると、かべに そって じぶんで まがる（player._wall_glide）
	var y2: float = HoverBody.yaw_for(p.heading)
	_info("%s: ↑ 0.6 びょうの あいだに じどうで まがった %.1f ど" % [where, rad_to_deg(absf(angle_difference(y1, y2)))])
	h = p.heading
	pos0 = p.global_position
	await _hold(["move_down"], 0.8)
	mv = p.global_position - pos0 - flow * 0.8
	mv.y = 0.0
	var flip := rad_to_deg(absf(angle_difference(y2, HoverBody.yaw_for(p.heading))))
	var cam_flip := rad_to_deg(absf(angle_difference(y2, cam.yaw)))
	if mv.length() < 1.0 or mv.normalized().dot(-h) < 0.8:
		_fail("%s: ↓ で うしろへ さがらない（%.2f m）" % [where, mv.length()])
	if flip > 2.0 or cam_flip > 3.0:
		_fail("%s: ↓ で 船（%.1f ど）か カメラ（%.1f ど）が まわった" % [where, flip, cam_flip])
	await _hold([], 0.2)
	if guide_first and (not SaveData.steer_guide_seen() or (is_instance_valid(guide) and not guide.is_closing())):
		_fail("%s: まわって すすんでも てびきが 消えない" % where)
	Game.unload_level()
	await get_tree().process_frame
	if guide_first:
		await _check_guide_touch()


## くだの 場所：→ を 0.7 びょう、はなして 2 びょう、← を 0.7 びょう、はなして 2 びょう（steer_trace と 同じ）。
## おして いる あいだ 船の はなは 道の 向きから 30° いない、はなして 2 びょう あとは 5° いない（player._tube_heading）。
## よこへは うごく（2 m いじょう）。前は ちょんと おすと 70〜90° よこを むいた まま くだを くだった
func _check_tube_heading(id: String) -> void:
	Game.start_stage(id)
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e):
			e.queue_free()
	for i in 30:
		await get_tree().physics_frame
	var p = lvl.player
	var where := "tube heading %s" % id
	var lat := func() -> float:
		var smp: Dictionary = lvl.path.sample(lvl.path.progress_at(p.global_position))
		var dd: Vector3 = smp["direction"]
		return (p.global_position - (smp["position"] as Vector3)).dot(Vector3(dd.x, 0.0, dd.z).normalized().cross(Vector3.UP))
	var off := func() -> float:
		return rad_to_deg(absf(angle_difference(HoverBody.yaw_for(lvl.path_direction_at(p.global_position)), HoverBody.yaw_for(p.heading))))
	await _hold([], 3.0)
	var notes: Array[String] = []
	for side in ["move_right", "move_left"]:
		var l0: float = lat.call()
		var worst := 0.0
		var t := 0.0
		Input.action_press(side)
		while t < 0.7 - 0.0001:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			worst = maxf(worst, off.call())
		Input.action_release(side)
		var moved: float = absf(lat.call() - l0)
		await _hold([], 2.0)
		var after: float = off.call()
		notes.append("%s %.1f°→%.1f°（よこ %.1f m）" % ["→" if side == "move_right" else "←", worst, after, moved])
		if worst > 30.0:
			_fail("%s: %s を おして いる あいだ 船が 道から %.0f° まがった（30° いない の はず）" % [where, side, worst])
		if after > 5.0:
			_fail("%s: %s を はなして 2 びょう あとも 船が 道から %.0f° まがった まま（5° いない の はず）" % [where, side, after])
		if moved < 2.0:
			_fail("%s: %s で よこへ %.1f m しか うごかない（この テストが 何も 見て いない）" % [where, side, moved])
	_info("%s: %s" % [where, "、".join(PackedStringArray(notes))])
	Game.unload_level()
	await get_tree().process_frame


## そうじゅうの てびき：出て いる・文の きまり・ピコの ふきだしにも ミクロごうにも かからない
func _check_guide(guide, touch: bool, where: String) -> void:
	if guide == null or not guide.is_visible_in_tree():
		_fail("%s: そうじゅうの てびきが 出ない" % where)
		return
	if guide.touch != touch:
		_fail("%s: てびきの 絵が %s で ない" % [where, "タッチ" if touch else "キーボード"])
	for t in guide.texts():
		for pr in EpisodeDB.text_problems(t):
			_fail("%s: てびきの 文「%s」: %s" % [where, t, pr])
	_check_texts(guide, where + " てびき")
	_check_layout(guide, where + " てびき")
	var r: Rect2 = guide.get_global_rect()
	var view := get_viewport().get_visible_rect().size
	var msg := Rect2(view.x * 0.5 - 430.0, view.y - 200.0, 860.0, 174.0)   # ピコの ふきだし（いちばん ひろい とき。hud.gd）
	if r.intersects(msg):
		_fail("%s: てびきが ピコの ふきだしに かかる（%s）" % [where, r])
	var lvl = Game.level
	var ship: Vector2 = get_viewport().get_camera_3d().unproject_position(lvl.player.global_position)
	if r.grow(40.0).has_point(ship):
		_fail("%s: てびきが ミクロごうに かかる" % where)
	if Game.touch_controls != null and Game.touch_controls.visible and r.intersects(Rect2(Vector2(150, view.y - 150) - Vector2(100, 100), Vector2(200, 200))):
		_fail("%s: てびきが タッチの スティックに かかる" % where)


## タッチの とき：てびきは タッチの 絵。スティックで まわる・すすむ（タッチそうさも 同じ アクション）で 消える
func _check_guide_touch() -> void:
	var before = SaveData.setting("touch", "auto")
	SaveData.data["steer_guide_seen"] = false
	SaveData.set_setting("touch", "on")
	Game.start_stage("mouth")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	for i in 10:
		await get_tree().physics_frame
	var guide = Game.hud.get_node_or_null("SteerGuide")
	_check_guide(guide, true, "steer guide touch")
	await _hold(["move_right"], 0.3)
	if SaveData.steer_guide_seen():
		_fail("steer guide touch: まわった だけで 消えた（すすむ も やる まで のこす）")
	await _hold(["move_up"], 0.3)
	if not SaveData.steer_guide_seen() or (is_instance_valid(guide) and not guide.is_closing()):
		_fail("steer guide touch: まわって すすんでも 消えない")
	Game.unload_level()
	SaveData.set_setting("touch", before)
	await get_tree().process_frame


## actions を sec びょう 押しつづける（物理フレームで 数える）
func _hold(actions: Array, sec: float) -> void:
	for a in actions:
		Input.action_press(a)
	var t := 0.0
	while t < sec - 0.0001:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	for a in actions:
		Input.action_release(a)


# ---------------------------------------------------------------- 8. いえきの いけ
## いけの 見た目と あぶない ところが 合うか（い（胃）の 3 つの いけ、8 方向ずつ）：
##   見た目：まんなかから 外へ ゆかを 下向きに しらべ、ゆか（ふち）が 水面より 上に 出る きょり ＝ 水の ふち
##   あぶない：ミクロごうを 外へ ずらしながら 置き、いけの 当たりに 入って いるか。入らなく なる きょり ＝ あぶない ふち
## どちらも マーカー名の 半径 r から 0.15 m 以内。ちがえば「水が 見えない 所で ハートが へる」か「水の 中で へらない」
func _check_pools() -> void:
	Game.start_stage("stomach")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	p.control_enabled = false
	p.invulnerable = 9999.0
	# 光る 黄色は ゴールだけ（いけの 水は 光らない。ゴールと まちがえない ように）。
	# ミクロごうの やじるし（どの 場所でも つぎの 行き先を さす）は 場所の ものでは ないので 数えない
	var glowing: Array[String] = []
	for g in lvl.find_children("*", "GeometryInstance3D", true, false):
		if lvl.goal != null and (g == lvl.goal or lvl.goal.is_ancestor_of(g)):
			continue
		if lvl.player != null and lvl.player.is_ancestor_of(g):
			continue
		var mats: Array = [g.material_override]
		if g is MeshInstance3D and g.mesh != null:
			for i in g.mesh.get_surface_count():
				mats.append(g.get_surface_override_material(i))
				mats.append(g.mesh.surface_get_material(i))
		for m in mats:
			if m is StandardMaterial3D and m.emission_enabled:
				var e: Color = m.emission
				if e.s > 0.4 and e.h > 0.08 and e.h < 0.2 and e.v > 0.5:
					glowing.append(String(lvl.get_path_to(g)))
			elif m is ShaderMaterial and m.shader == StageLook.GlowShader:
				var c: Color = m.get_shader_parameter("tint")
				if c.s > 0.4 and c.h > 0.08 and c.h < 0.2:
					glowing.append(String(lvl.get_path_to(g)))
	if not glowing.is_empty():
		_fail("pools: ゴールの ほかに 光る 黄色が ある：%s" % ", ".join(PackedStringArray(glowing)))
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	var pools: Array = []
	for n in lvl.get_children():
		if n is HazardPool:
			pools.append(n)
	if pools.size() != 3:
		_fail("pools: い（胃）の いけが %d こ（3 この はず）" % pools.size())
	for h in pools:
		var c: Vector3 = h.global_position
		var r: float = h.radius
		var worst_geo := 0.0
		var worst_hurt := 0.0
		for k in 8:
			var dir := Vector3(cos(TAU * k / 8.0), 0.0, sin(TAU * k / 8.0))
			# 見た目の ふち
			var geo := INF
			var d := r - 0.6
			while d <= r + 0.6:
				var at := c + dir * d
				var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 4.0, at + Vector3.DOWN * 4.0, 1)
				var hit := space.intersect_ray(q)
				if not hit.is_empty() and hit["position"].y > c.y:
					geo = d
					break
				d += 0.02
			# あぶない ふち
			var hurt_edge := INF
			d = r - 0.6
			while d <= r + 0.6:
				p.global_position = c + dir * d + Vector3.UP * 1.2
				p.velocity = Vector3.ZERO
				await get_tree().physics_frame
				await get_tree().physics_frame
				if not p.hitbox.get_overlapping_areas().has(h):
					hurt_edge = d
					break
				d += 0.05
			worst_geo = maxf(worst_geo, absf(geo - r))
			worst_hurt = maxf(worst_hurt, absf(hurt_edge - r))
		_info("pool r%.0f at %s: 水の ふち と r の ずれ 最大 %.2f m、あぶない ふち と r の ずれ 最大 %.2f m" % [r, c, worst_geo, worst_hurt])
		if worst_geo > 0.15:
			_fail("pool r%.0f: 水の ふちが r から %.2f m ずれる" % [r, worst_geo])
		if worst_hurt > 0.15:
			_fail("pool r%.0f: あぶない ふちが r から %.2f m ずれる（水が 見えない 所で へる／水の 中で へらない）" % [r, worst_hurt])
	await _check_pool_grace(lvl, p, pools)
	await get_tree().process_frame


## 入ると すぐ しらせ（いえきだ！ が 0.3 びょう いないに 出る）、ハートは HazardPool.GRACE 秒 いるまで へらない、
## GRACE を こえたら 1 つ へる。物語の 文が とめて いる（hold）ときに 入ったら、hold が おわって 0.3 びょう いないに しらせ
func _check_pool_grace(lvl, p, pools: Array) -> void:
	var hurts := [0]
	var cb := func(): hurts[0] += 1
	p.hurt_happened.connect(cb)
	for i in pools.size():
		var h: HazardPool = pools[i]
		var c: Vector3 = h.global_position
		var where := "pool grace r%.0f" % h.radius
		# 外で まって、1 びょうの きまりと しらせの まち時間を けす
		p.global_position = c + Vector3(h.radius + 4.0, 1.2, 0)
		p.velocity = Vector3.ZERO
		p.invulnerable = 0.0
		p.hearts = p.MAX_HEARTS
		await _sim_wait(2.0, p)
		h._warn_cd = 0.0
		var held := i == 1   # 2 つめの いけは 物語の 文の hold の さいちゅうに 入る
		if held:
			lvl.say_story("テストの 物語の ひとこと。", 3.0)
		var said0 := _said.size()
		hurts[0] = 0
		var f0 := Engine.get_physics_frames()
		p.global_position = c + Vector3.UP * 1.2
		var t := 0.0
		var warn_t := -1.0
		var before := -1
		var limit := (2.0 if held else 0.0) + 0.3
		var first_hurt := -1.0
		while t < maxf(HazardPool.GRACE + 0.4, limit + HazardPool.WARN_FIRST + 0.3):
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			p.global_position = c + Vector3.UP * 1.2
			p.velocity = Vector3.ZERO
			if warn_t < 0.0:
				for k in range(said0, _said.size()):
					if String(_said[k][1]) == HazardPool.WARN_TEXT:
						warn_t = float(_said[k][0] - f0) / Engine.physics_ticks_per_second
			if before < 0 and t >= HazardPool.GRACE - 0.1:
				before = hurts[0]
			if first_hurt < 0.0 and hurts[0] > 0:
				first_hurt = t
		var after: int = hurts[0]
		_info("%s: しらせ %.2f びょう（%s）、%.1f びょうまでに ハート %d、へった のは %.2f びょう、さいごまでに %d" % [where, warn_t, "hold の さいちゅうに 入る" if held else "hold なし", HazardPool.GRACE - 0.1, before, first_hurt, after])
		if warn_t < 0.0 or warn_t > limit:
			_fail("%s: いけに 入って %.1f びょう いないに しらせ（%s）が 出ない（%.2f）" % [where, limit, HazardPool.WARN_TEXT, warn_t])
		if before != 0:
			_fail("%s: 入って %.1f びょうより 前に ハートが へった（%d）" % [where, HazardPool.GRACE, before])
		if after != 1:
			_fail("%s: いけに いても ハートが 1 つ へらない（%d）" % [where, after])
		elif warn_t >= 0.0 and first_hurt < warn_t + HazardPool.WARN_FIRST - 0.05:
			_fail("%s: しらせ（%.2f）より 先に ハートが へった（%.2f）" % [where, warn_t, first_hurt])
	p.hurt_happened.disconnect(cb)
	p.invulnerable = 9999.0


## いえきの いけで へるのは 1 かい（player.pool_hurt）：↑ で いけを よこぎると ハート 1 つ、10 びょう いても 1 つ、
## 出て 1.5 びょう まって また 入ると もう 1 つ、0.5 びょうで もどると へらない。ゆっくりに なる・しらせの 文は のこる
func _check_pool_once() -> void:
	Game.start_stage("stomach")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	var where := "pool once stomach"
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e):
			e.queue_free()
	var hurts := [0]
	p.hurt_happened.connect(func(): hurts[0] += 1)
	var pools: Array = []
	for n in lvl.get_children():
		if n is HazardPool:
			pools.append(n)
	if pools.is_empty():
		_fail("%s: いけが ない（この テストが 何も 見て いない）" % where)
	var put := func(at: Vector3, h: Vector3) -> void:
		p.global_position = at + Vector3.UP * 1.2
		p.velocity = Vector3.ZERO
		p.heading = h
		p.invulnerable = 0.0
		p.hit_stun = 0.0
		p.hearts = p.MAX_HEARTS
		lvl.camera.snap_to_target()
	var said0 := _said.size()
	var slow_seen := false
	for h in pools:
		var c: Vector3 = h.global_position
		var r: float = h.radius
		var d := Vector3(1, 0, 0)
		# よこぎる（いけの 1 びょう ルールが のこらない ように 外で 2 びょう まって から）
		put.call(c - d * (r + 2.0), d)
		await _sim_wait(2.0)
		put.call(c - d * (r + 2.0), d)
		hurts[0] = 0
		Input.action_press("move_up")
		var t := 0.0
		while t < 15.0 and (p.global_position - c).dot(d) < r + 1.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			if Vector2(p.global_position.x - c.x, p.global_position.z - c.z).length() < r - 1.0 and Vector2(p.velocity.x, p.velocity.z).length() < p.SPEED * 0.7:
				slow_seen = true
		Input.action_release("move_up")
		var crossed: int = hurts[0]
		# 10 びょう いる
		put.call(c + d * (r + 3.0), d)
		await _sim_wait(2.0)
		hurts[0] = 0
		put.call(c, d)
		await _sim_wait(10.0, p)
		var stay: int = hurts[0]
		# 出て 1.5 びょう、また 入る
		put.call(c + d * (r + 3.0), d)
		await _sim_wait(1.5)
		hurts[0] = 0
		put.call(c, d)
		await _sim_wait(2.0, p)
		var again: int = hurts[0]
		# 出て 0.5 びょうで もどる
		put.call(c + d * (r + 3.0), d)
		await _sim_wait(0.5)
		hurts[0] = 0
		put.call(c, d)
		await _sim_wait(2.0, p)
		var soon: int = hurts[0]
		_info("%s r%.0f: よこぎる %d、10 びょう いる %d、1.5 びょう 出て もどる %d、0.5 びょうで もどる %d（ハート）" % [where, r, crossed, stay, again, soon])
		if crossed != 1 or stay != 1 or again != 1 or soon != 0:
			_fail("%s r%.0f: ハートの へりかたが ちがう（よこぎる %d／10 びょう %d／1.5 びょう あと %d／0.5 びょう あと %d。1・1・1・0 の はず）" % [where, r, crossed, stay, again, soon])
	var warned := false
	for i in range(said0, _said.size()):
		if String(_said[i][1]).contains("いえきだ"):
			warned = true
	if not slow_seen:
		_fail("%s: いけの 中で ゆっくりに ならない" % where)
	if not warned:
		_fail("%s: いけの しらせ（いえきだ！）が 出ない" % where)
	Game.unload_level()
	await get_tree().process_frame


## シミュレーションの 秒 だけ まつ（hold に 船を わたすと その 場に とめて おく）
func _sim_wait(secs: float, hold = null) -> void:
	var t := 0.0
	while t < secs:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if hold != null:
			hold.velocity.x = 0.0
			hold.velocity.z = 0.0


## かべで はねかえる（player._wall_glide）：い（胃）の かべ 3 か所に ↑ だけで まっすぐ ぶつかる。
## 1 びょうより 長く とまらず、もどし（はさまっちゃった）が 出ず、さいごの 1 びょうで 4 m いじょう すすむ。
## かべと ならんで おわらず、かべから はなれて へやの 中へ もどる（ふれた あと どの かべからも 3 m いじょう。かべに そって すすみ つづけない）。
## ↑＋← ／ ↑＋→（子どもが まわす）では 子どもの 向きと はんたいに まわる フレームが 1 つも ない。
## 手を はなすと かってに まわらない
func _check_wall_glide() -> void:
	Game.start_stage("stomach")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	var where := "wall glide stomach"
	p.invulnerable = 9999.0
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	await _check_glide_enemy(lvl, p, space)
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e):
			e.queue_free()
	await get_tree().physics_frame
	var runs := 0
	for a in [0.0, 90.0, 180.0]:
		var d := Vector3(cos(deg_to_rad(a)), 0.0, sin(deg_to_rad(a)))
		var from := Vector3(0.0, 2.0, 0.0)
		var g0: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 10, 0), Vector3(0, -10, 0), 1))
		if not g0.is_empty():
			from.y = g0["position"].y + 1.1
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * 80.0, 1))
		if hit.is_empty():
			_fail("%s: むき %.0f° に かべが ない" % [where, a])
			continue
		var n: Vector3 = hit["normal"]
		n.y = 0.0
		n = n.normalized() if n.length() > 0.2 else -d
		var start: Vector3 = hit["position"] + n * 5.0
		for keys in [["move_up"], ["move_up", "move_left"], ["move_up", "move_right"], []]:
			p.global_position = start
			p.velocity = Vector3.ZERO
			p.heading = -n
			p.turn_rate = 0.0
			p._stuck_count = 0
			p._stuck_time = 0.0
			lvl.camera.snap_to_target()
			await get_tree().physics_frame
			# まず かべまで ↑（ひとりで まわる ばあいも ↑ の まま）
			if keys.size() != 1:
				Input.action_press("move_up")
				await _sim_wait(0.9)
				Input.action_release("move_up")
			var said0 := _said.size()
			for k in keys:
				Input.action_press(k)
			var t := 0.0
			var anchor: Vector3 = p.global_position
			var anchor_t := 0.0
			var held := 0.0
			var wrong := 0
			var turned := 0.0
			var prev_h: Vector3 = p.heading
			var last := []
			var touched := false
			var gap_after := 0.0
			var dur := 5.0 if keys.size() == 1 else 2.0
			while t < dur:
				await get_tree().physics_frame
				t += get_physics_process_delta_time()
				var pos: Vector3 = p.global_position
				if keys.size() == 1:
					var gap := _wall_gap(space, pos)
					if gap < 1.5:
						touched = true
					elif touched:
						gap_after = maxf(gap_after, gap)
				if Vector2(pos.x - anchor.x, pos.z - anchor.z).length() > 0.3:
					anchor = pos
					anchor_t = t
				held = maxf(held, t - anchor_t)
				var dh: float = prev_h.signed_angle_to(p.heading, Vector3.UP)
				prev_h = p.heading
				turned += absf(dh)
				if keys.has("move_left") and dh < -0.0005:
					wrong += 1
				if keys.has("move_right") and dh > 0.0005:
					wrong += 1
				last.append(pos)
				if last.size() > 60:
					last.pop_front()
			for k in keys:
				Input.action_release(k)
			var rescued: bool = p._stuck_count > 0
			for i in range(said0, _said.size()):
				if String(_said[i][1]).begins_with("はさまっちゃった"):
					rescued = true
			var tail: float = Vector2(last[-1].x - last[0].x, last[-1].z - last[0].z).length()
			var kname: String = "+".join(PackedStringArray(keys)) if not keys.is_empty() else "なし"
			if keys == ["move_up"]:
				runs += 1
				_info("%s %.0f°: ↑ だけ 5 びょう、とまった いちばん 長い 時間 %.2f びょう、さいごの 1 びょうで %.1f m、まわった %.0f°、かべに ふれた あと かべから %.1f m まで はなれた" % [where, a, held, tail, rad_to_deg(turned), gap_after])
				if held > 1.0:
					_fail("%s %.0f°: ↑ で かべに ぶつかって %.1f びょう とまった" % [where, a, held])
				if tail < 4.0:
					_fail("%s %.0f°: かべから はなれて すすまない（さいごの 1 びょうで %.1f m）" % [where, a, tail])
				if not touched or gap_after < 3.0:
					_fail("%s %.0f°: かべから はなれない（かべに ふれた %s、その あと いちばん はなれて %.1f m。かべに そって すすみ つづける）" % [where, a, touched, gap_after])
				if rescued:
					_fail("%s %.0f°: もどし（はさまっちゃった）が はたらいた" % [where, a])
			elif keys.is_empty():
				if turned > 0.01:
					_fail("%s %.0f°: 手を はなして いるのに %.1f° まわった" % [where, a, rad_to_deg(turned)])
			elif wrong > 0:
				_fail("%s %.0f° %s: 子どもの 向きと はんたいに まわった フレームが %d" % [where, a, kname, wrong])
	if runs < 3:
		_fail("%s: かべに ぶつける ところが %d か所しか ない" % [where, runs])
	await _check_glide_along(lvl, p, space)
	await _check_glide_touch(lvl, p, space)
	Game.unload_level()
	await get_tree().process_frame


## い（胃）の まんなかから むき a° の かべ：{"wall": かべの 点, "n": かべの 面の 向き（よこ）}
func _stomach_wall(space: PhysicsDirectSpaceState3D, a: float) -> Dictionary:
	var d := Vector3(cos(deg_to_rad(a)), 0.0, sin(deg_to_rad(a)))
	var from := Vector3(0.0, 2.0, 0.0)
	var g0: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 10, 0), Vector3(0, -10, 0), 1))
	if not g0.is_empty():
		from.y = g0["position"].y + 1.1
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * 80.0, 1))
	if hit.is_empty():
		return {}
	var n: Vector3 = hit["normal"]
	n.y = 0.0
	n = n.normalized() if n.length() > 0.2 else -d
	return {"wall": hit["position"], "n": n}


## ゆかの ない ところへ 出た 船は 1 びょう いないに チェックポイントへ もどる（player.NO_FLOOR_BACK）。
## 口の はしでは くちびるを ななめに こえて、ゆかと 場所の ふたの あいだの すきまへ 出られる。前は 2.5 びょう 外を おちて いた
func _check_no_floor_back() -> void:
	Game.start_stage("mouth")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	var where := "no floor back mouth"
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	# くちびるの むこう：船の ゆかさがし（上 4 m から 下 16 m）で 何も 見つからない ところを さがす
	var spot := Vector3.INF
	var z := 33.0
	while z < 37.0 and spot == Vector3.INF:
		for x in [0.0, 6.0, -6.0, 10.0, -10.0]:
			var at := Vector3(x, 0.0, z)
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 4.0, at + Vector3.DOWN * 16.0, 1)).is_empty():
				spot = at
				break
		z += 0.1
	if spot == Vector3.INF:
		_fail("%s: ゆかの ない ところが 見つからない（この テストが 何も 見て いない）" % where)
	else:
		p.global_position = spot
		p.velocity = Vector3.ZERO
		p._no_floor_time = 0.0
		p.heading = -(lvl.respawn_heading(lvl.respawn_position()) as Vector3)
		var home: Vector3 = lvl.respawn_position()
		var t := 0.0
		var back := -1.0
		while t < 3.0 and back < 0.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			if (p.global_position as Vector3).distance_to(home) < 3.0:
				back = t
		_info("%s: (%.1f, %.1f) で ゆかが なく、%.2f びょうで チェックポイントへ もどった" % [where, spot.x, spot.z, back])
		if back < 0.0 or back > 1.0:
			_fail("%s: ゆかの ない ところから 1 びょう いないに もどらない（%.2f びょう。−1 ＝ 3 びょう まっても もどらない）" % [where, back])
		else:
			# もどった とき 行き先を むき、カメラも うしろ（きゅうけいの あとと 同じ）
			var want: Vector3 = lvl.respawn_heading(p.global_position)
			var off := absf(rad_to_deg((p.heading as Vector3).signed_angle_to(want, Vector3.UP)))
			var cf: Vector3 = -get_viewport().get_camera_3d().global_transform.basis.z
			cf.y = 0.0
			var cam_off := absf(rad_to_deg((p.heading as Vector3).signed_angle_to(cf.normalized(), Vector3.UP)))
			if off > 10.0 or cam_off > 20.0:
				_fail("%s: もどった あとの 向きが 行き先と %.0f°、カメラが 船の 向きと %.0f° ずれて いる" % [where, off, cam_off])
	Game.unload_level()
	await get_tree().process_frame


## 口の くちびるへ ↑ だけで ぶつかっても、ゆかの 外へ 出ない。じどうで まがる あいだ はやい ままだと、まがりながら
## くちびるの 内がわの 坂を ななめに のぼって こえた（player.GLIDE_SPEED で ゆっくりに した）
func _check_lip_stay() -> void:
	Game.start_stage("mouth")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	var where := "lip stay mouth"
	p.invulnerable = 9999.0
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e):
			e.queue_free()
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	var runs := 0
	var touched := 0
	for x in [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0]:
		for deg in [0.0, 20.0, -20.0]:
			var fl: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 10, 27), Vector3(x, -20, 27), 1))
			if fl.is_empty():
				continue
			await _glide_put(p, lvl, fl["position"] + Vector3.UP * 1.1, Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(deg)))
			p._no_floor_time = 0.0
			Input.action_press("move_up")
			var t := 0.0
			var lost := 0.0
			var lost_max := 0.0
			var far := -INF
			var glided := false
			while t < 3.0:
				await get_tree().physics_frame
				var dt := get_physics_process_delta_time()
				t += dt
				lost = lost + dt if not p.floor_found else 0.0
				lost_max = maxf(lost_max, lost)
				far = maxf(far, p.global_position.z)
				glided = glided or p._glide_turning
			Input.action_release("move_up")
			runs += 1
			if glided:
				touched += 1
			if lost_max > 0.3:
				_fail("%s x %.0f %+.0f°: ↑ だけで くちびるを こえて ゆかの 外へ 出た（ゆかが ない %.2f びょう、いちばん 前 z %.1f）" % [where, x, deg, lost_max, far])
	_info("%s: %d 回 ↑ だけで くちびるへ（じどうで まがった %d 回）" % [where, runs, touched])
	if runs < 12 or touched < 6:
		_fail("%s: しらべた 回数 %d・じどうで まがった 回数 %d（この テストが 何も 見て いない）" % [where, runs, touched])
	Game.unload_level()
	await get_tree().process_frame


## 口で ↑ だけを 30 びょう：しまった ゴールの おくの のどの くだ（StageDB の "plugs"、Level._build_plugs）を こえず、
## はねかえって 口の 中（ゴールより 手前）に もどって いる。前は ゴールを とおりこして くだの おくで 30 びょう かべだけ 見えた
func _check_mouth_plug() -> void:
	Game.start_stage("mouth")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	var where := "mouth plug"
	var plugs: Array = lvl.stage.get("plugs", [])
	if plugs.is_empty() or lvl.goal == null:
		_fail("%s: 口に のどを ふさぐ 「plugs」か ゴールが ない" % where)
		Game.unload_level()
		await get_tree().process_frame
		return
	var face: float = (plugs[0][0] as Vector3).z + (plugs[0][1] as Vector3).z   # ふたの 手前の 面（z）
	var gz: float = lvl.goal.global_position.z
	p.invulnerable = 9999.0
	Input.action_press("move_up")
	var t := 0.0
	var minz := INF
	var near_goal := INF
	while t < 30.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		minz = minf(minz, p.global_position.z)
		near_goal = minf(near_goal, p.global_position.distance_to(lvl.goal.global_position))
	Input.action_release("move_up")
	var end: Vector3 = p.global_position
	_info("%s: ↑ だけ 30 びょう：いちばん おく z %.1f（ふた %.1f）、ゴールに %.1f m まで、さいご z %.1f" % [where, minz, face, near_goal, end.z])
	if near_goal > Level.GOAL_BACK_R:   # しまった ゴールの 手前（GOAL_BACK_R）で もどす ので、そこまでは 来る
		_fail("%s: ↑ だけで ゴールに ちかづかない（%.1f m。この テストが 何も 見て いない）" % [where, near_goal])
	if minz < face or minz < gz - 4.0:
		_fail("%s: ↑ だけで のどの ふたを こえた（z %.1f、ふた %.1f、ゴール %.1f）" % [where, minz, face, gz])
	if end.z < gz or not p.floor_found:
		_fail("%s: 30 びょう あとに 口の 中に いない（z %.1f、ゴール %.1f）" % [where, end.z, gz])
	Game.unload_level()
	await get_tree().process_frame


## のうの しんけいの 見本（上から 見る カメラ）が おわった あと、カメラは すぐ 船の うしろへ もどる。船が かべを せに して いても
## 場所の 外が 見えない（前は 36 m 先から ゆっくり もどり、1〜2 秒 外が 見えて 船が 見えなかった。follow_camera.gd の SETTLE_OVER）
func _check_overview_back() -> void:
	Game.start_stage("brain")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	var where := "overview back brain"
	p.invulnerable = 9999.0
	# さいしょの 見本（はじめの せつめいの あと）が おわる まで まつ（とちゅうで はじまると カメラが 上へ いく）
	var g0 := 0
	while (lvl._seq.is_empty() or lvl._seq_showing) and g0 < 2400:
		await get_tree().physics_frame
		g0 += 1
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	var seen := 0
	if lvl.neurons.is_empty():
		_fail("%s: しんけいが ない" % where)
	else:
		# 上から 見る まんなか（level._show_sequence と 同じ）
		var center := Vector3.ZERO
		for nn in lvl.neurons:
			center += nn.global_position
		center /= lvl.neurons.size()
		var start: Vector3 = p.global_position
		for a in [0.0, 60.0, 120.0, 180.0, 240.0, 300.0]:
			var d := Vector3(cos(deg_to_rad(a)), 0.0, sin(deg_to_rad(a)))
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + d * 80.0, 1))
			if hit.is_empty():
				continue
			var n: Vector3 = hit["normal"]
			n.y = 0.0
			if n.length() < 0.2:
				continue
			n = n.normalized()
			var at: Vector3 = hit["position"] + n * 2.2
			var fl: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 20.0, 1))
			if fl.is_empty() or (fl["normal"] as Vector3).y < 0.5:
				continue
			# ばめんの 見本が うごいて いる あいだは またない（その おわりが カメラを もどして しまう）
			var guard := 0
			while lvl._seq_showing and guard < 900:
				await get_tree().physics_frame
				guard += 1
			# かべを せに して とまる
			await _glide_put(p, lvl, fl["position"] + Vector3.UP * 1.1, n)
			await _sim_wait(0.4, p)
			lvl.camera.set_overview(center)
			await _sim_wait(1.5, p)
			lvl.camera.clear_overview()
			var vmax := 0.0
			var t := 0.0
			var f := 0
			while t < 2.0:
				await get_tree().physics_frame
				t += get_physics_process_delta_time()
				p.velocity.x = 0.0
				p.velocity.z = 0.0
				f += 1
				if f > 3 and f % 4 == 0:
					vmax = maxf(vmax, _void_share(get_viewport().get_camera_3d(), space))
			seen += 1
			_info("%s %.0f°: 上から 見る カメラが おわった あと 2 びょう、外が 見える わりあい いちばん %.1f %%" % [where, a, vmax * 100.0])
			if vmax > 0.05:
				_fail("%s %.0f°: 上から 見る カメラが おわった あと、場所の 外が 画面の %.0f %% に 見えた（5 %% まで）" % [where, a, vmax * 100.0])
	if seen < 3:
		_fail("%s: しらべた かべが %d（この テストが 何も 見て いない）" % [where, seen])
	Game.unload_level()
	await get_tree().process_frame


## のうを ひらいて、さいしょの 見本が おわる まで まつ（しんけいの しらべの 前おき）
func _brain_ready():
	Game.start_stage("brain")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	lvl.player.invulnerable = 9999.0
	var guard := 0
	while (lvl._seq.is_empty() or lvl._seq_showing) and guard < 2400:   # さいしょの 見本は はじめの せつめいの あと（〜17 秒）
		await get_tree().physics_frame
		guard += 1
	await _sim_wait(1.0, lvl.player)
	return lvl


## しんけいさいぼう（neuron.gd の face_camera）：顔の 面は ひらたいので、いつも 顔を カメラへ 向け、カメラが 高い ほど
## うしろへ かたむく。ふだんの カメラでは ほぼ 立った まま（かたむき 20° まで）、俯瞰では 顔の 向きと カメラへの 向きの
## ずれが 40° まで（かたむかないと 70° ちかい）。どちらでも 体が ゆかに めりこまず、のうの 線（NC_Synapses）に ふれない
func _check_neuron_stand() -> void:
	var lvl = await _brain_ready()
	var where := "neuron stand"
	if lvl.neurons.is_empty():
		_fail("%s: しんけいが ない" % where)
	else:
		_neuron_pose(lvl, where + " play", false)
		var center := Vector3.ZERO
		for nn in lvl.neurons:
			center += nn.global_position
		center /= lvl.neurons.size()
		lvl.camera.set_overview(center)
		await _sim_wait(2.5, lvl.player)
		_neuron_pose(lvl, where + " overview", true)
		lvl.camera.clear_overview()
	Game.unload_level()
	await get_tree().process_frame


func _neuron_pose(lvl, where: String, overview: bool) -> void:
	var cam := get_viewport().get_camera_3d()
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	var syn := lvl.find_child("NC_Synapses", true, false) as MeshInstance3D
	var syn_pts := PackedVector3Array()
	if syn == null:
		_fail("%s: のうの 線（NC_Synapses）が 見つからない" % where)
	else:
		for v in syn.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			syn_pts.append(syn.global_transform * v)
	var worst_yaw := 0.0
	var worst_face := 0.0
	var max_lean := 0.0
	var min_lean := 99.0
	var worst_floor := 99.0
	var worst_syn := 99.0
	for nn in lvl.neurons:
		var front: Vector3 = -nn.stand.global_transform.basis.z.normalized()
		var head: Vector3 = nn.global_position + Vector3.UP * 1.47
		var to := cam.global_position - head
		var fh := Vector2(front.x, front.z)
		var th := Vector2(to.x, to.z)
		if th.length() > 1.0 and fh.length() > 0.05:
			worst_yaw = maxf(worst_yaw, rad_to_deg(absf(fh.angle_to(th))))
		worst_face = maxf(worst_face, rad_to_deg(front.angle_to(to)))
		max_lean = maxf(max_lean, rad_to_deg(nn.lean()))
		min_lean = minf(min_lean, rad_to_deg(nn.lean()))
		var mi: MeshInstance3D = nn._body_mesh
		if mi == null:
			_fail("%s: しんけい %d の 体（NeuronBody）が 見つからない" % [where, nn.index])
			continue
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(nn._body_surface)[Mesh.ARRAY_VERTEX]
		var near_syn := PackedVector3Array()
		for q in syn_pts:
			if Vector2(q.x - nn.global_position.x, q.z - nn.global_position.z).length() < 5.0:
				near_syn.append(q)
		for i in range(0, verts.size(), 7):
			var g: Vector3 = mi.global_transform * verts[i]
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(g + Vector3.UP * 4.0, g + Vector3.DOWN * 6.0, 1))
			if not hit.is_empty():
				worst_floor = minf(worst_floor, g.y - (hit["position"] as Vector3).y)
			for q in near_syn:
				worst_syn = minf(worst_syn, g.distance_to(q))
	_info("%s: 顔の 向き と カメラ（よこ）の ずれ いちばん %.0f°、顔の 面と カメラの ずれ いちばん %.0f°、かたむき %.0f〜%.0f°、ゆかから いちばん %.2f m、線まで いちばん %.2f m" % [
		where, worst_yaw, worst_face, min_lean, max_lean, worst_floor, worst_syn])
	if worst_yaw > 15.0:
		_fail("%s: しんけいの 顔が カメラを 向いて いない（よこの ずれ %.0f°。15° まで）" % [where, worst_yaw])
	if overview and worst_face > 40.0:
		_fail("%s: 俯瞰で しんけいの 顔が 上を 向かない（顔の 面と カメラの ずれ %.0f°。40° まで）" % [where, worst_face])
	if overview and min_lean < 10.0:
		_fail("%s: 俯瞰で かたむかない しんけいが ある（%.0f°）" % [where, min_lean])
	if not overview and max_lean > 20.0:
		_fail("%s: ふだんの カメラで しんけいが たおれすぎ（%.0f°。20° まで）" % [where, max_lean])
	if worst_floor < -0.03:
		_fail("%s: しんけいの 体が ゆかに めりこむ（%.2f m）" % [where, worst_floor])
	if worst_syn < 0.25:
		_fail("%s: しんけいの 体が のうの 線に ふれる（%.2f m）" % [where, worst_syn])


## しんけいの「ひかった」：体（NeuronBody）が その しんけいの 色に なって 光り、うれしい 顔に なる。おわると もとの 色と
## ふだんの 顔に もどる。顔の 円（NeuronFace）は 光らない（光る 黄色は ゴールだけ）
func _check_neuron_lit() -> void:
	var lvl = await _brain_ready()
	var where := "neuron lit"
	var lav := Color("#C9B8E9")
	var n_ok := 0
	for nn in lvl.neurons:
		var happy := nn.model.find_child("MouthHappy", true, false) as Node3D
		var before := nn.model.find_child("FaceBefore", true, false) as Node3D
		if happy == null or before == null or nn._body_mesh == null:
			_fail("%s %d: うれしい 顔・ふだんの 顔・体の どれかが ない" % [where, nn.index])
			continue
		var face_mat := nn._body_mesh.mesh.surface_get_material(0) as StandardMaterial3D
		if face_mat == null or face_mat.resource_name != "NeuronFace" or face_mat.emission_enabled:
			_fail("%s %d: 顔の 円が 光る（光る 黄色は ゴールだけ）か 見つからない" % [where, nn.index])
		nn.light_up(0.6)
		await _sim_wait(0.15, lvl.player)
		var m := nn._body_mesh.get_surface_override_material(nn._body_surface) as StandardMaterial3D
		var lit_ok: bool = m != null and m.emission_enabled and m.emission_energy_multiplier > 0.3
		if lit_ok:
			var c: Color = m.albedo_color
			var d_col := Vector3(c.r - nn.color().r, c.g - nn.color().g, c.b - nn.color().b).length()
			var d_lav := Vector3(c.r - lav.r, c.g - lav.g, c.b - lav.b).length()
			lit_ok = d_col < d_lav and m.emission.is_equal_approx(nn.color())
		if not lit_ok:
			_fail("%s %d: ひかって いる のに 体が その しんけいの 色に ならない" % [where, nn.index])
		if not happy.visible or before.visible:
			_fail("%s %d: ひかって いる のに うれしい 顔で ない（MouthHappy %s、FaceBefore %s）" % [where, nn.index, happy.visible, before.visible])
		for other in lvl.neurons:
			if other != nn and other.lit_look():
				_fail("%s %d: ほかの しんけい %d まで ひかって 見える" % [where, nn.index, other.index])
		await _sim_wait(1.3, lvl.player)
		if nn.lit_look() or happy.visible or not before.visible:
			_fail("%s %d: ひかり おわっても もとに もどらない" % [where, nn.index])
		else:
			n_ok += 1
	_info("%s: ひかって 色と 顔が かわり、もどった しんけい %d / %d" % [where, n_ok, lvl.neurons.size()])
	Game.unload_level()
	await get_tree().process_frame


## しんけいの 見本（俯瞰）：船が どの 向きを 向いて いても、しんけいが 画面の 文字の わく（ハート・場所の 名前・
## ミッション・そうじゅうの しかた・ピコの ふきだし）に かくれない（level.overview_yaw が 俯瞰の 向きを えらぶ）。
## 体の 点の うち わくの 中に 入る わりあいが どの しんけいも 10 % まで、頭の まんなかは 画面の 中で わくの 外。
## はかるのは しんけいが ひかる とき（見本の はじめから SEQ_LEAD 秒）。その とき ピコの ふきだしは 出て いない
## （「よく みてね！」は ひかる 前に きえる）。しんけいの 画面の 高さは NEURON_SHOW_PX いじょう（顔と 枝が 見える 大きさ）
const NEURON_SHOW_PX := 70.0


func _check_neuron_overview_hud() -> void:
	# さいしょの 見本（はじめの せつめいの ふきだしが きえて から はじまる。level._sequence_tick）
	Game.start_stage("brain")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	lvl.player.invulnerable = 9999.0
	var where1 := "neuron first show"
	var guard := 0
	while not lvl._seq_showing and guard < 3000:
		await get_tree().physics_frame
		guard += 1
	if not lvl._seq_showing:
		_fail("%s: さいしょの 見本が はじまらない" % where1)
	else:
		var said: String = Game.hud._msg_label.text.replace(char(0x2060), "") if Game.hud_busy() else ""   # T.nobreak の しるしを ぬく
		_info("%s: はじまった のは %.1f 秒（はじめの せつめいの あと）。その とき ふきだし「%s」" % [where1, lvl.elapsed, said])
		if said != "" and not said.begins_with("よく"):
			_fail("%s: 見本が はじまった とき、ほかの ふきだし（%s）が まだ 出て いる" % [where1, said])
		await _sim_wait(lvl.SEQ_LEAD + 0.1, lvl.player)
		_neuron_hud_measure(lvl, where1, 0.0)
	Game.unload_level()
	await get_tree().process_frame
	lvl = await _brain_ready()
	var where := "neuron overview hud"
	var p = lvl.player
	var worst := 0.0
	var worst_at := ""
	var min_px := INF
	var shots := 0
	for k in 8:
		guard = 0
		while (lvl._seq_showing or lvl._seq.is_empty()) and guard < 1200:
			await get_tree().physics_frame
			guard += 1
		var yaw := k * TAU / 8.0 + 0.2
		p.heading = Vector3(-sin(yaw), 0.0, -cos(yaw))
		lvl.camera.yaw = yaw
		lvl.camera.snap_to_target()
		await _sim_wait(0.3, p)
		lvl._show_sequence()
		await _sim_wait(lvl.SEQ_LEAD + 0.1, p)
		shots += 1
		var r: Dictionary = _neuron_hud_measure(lvl, where, yaw)
		min_px = minf(min_px, r["min_px"])
		if r["worst"] > worst:
			worst = r["worst"]
			worst_at = "%.0f° %s" % [rad_to_deg(yaw), r["worst_at"]]
		var g2 := 0
		while lvl._seq_showing and g2 < 1200:
			await get_tree().physics_frame
			g2 += 1
	_info("%s: 船の 向き %d とおり、しんけいが わくに かくれる わりあい いちばん %.0f %%（%s）、しんけいの 高さ いちばん 小さくて %.0f px" % [where, shots, worst * 100.0, worst_at, min_px])
	Game.unload_level()
	await get_tree().process_frame


## 見本の いまの 画面で：どの しんけいも 文字の わくに かくれない・ピコの ふきだしが 出て いない・NEURON_SHOW_PX より 大きい
func _neuron_hud_measure(lvl, where: String, yaw: float) -> Dictionary:
	var cam := get_viewport().get_camera_3d()
	var rects: Dictionary = Game.hud.hud_rects()
	var view := get_viewport().get_visible_rect()
	var out := {"worst": 0.0, "worst_at": "", "min_px": INF}
	if rects.has("pico"):
		_fail("%s: 船が %.0f° を 向いた ときの 見本で、しんけいが ひかる ときに ピコの ふきだし（%s）が 出て いる" % [where, rad_to_deg(yaw), Game.hud._msg_label.text])
	for nn in lvl.neurons:
		var mi: MeshInstance3D = nn._body_mesh
		if mi == null:
			continue
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(nn._body_surface)[Mesh.ARRAY_VERTEX]
		var n_in := 0
		var n_all := 0
		var y0 := INF
		var y1 := -INF
		for i in range(0, verts.size(), 11):
			var g: Vector3 = mi.global_transform * verts[i]
			if cam.is_position_behind(g):
				n_in += 1
				n_all += 1
				continue
			var sp := cam.unproject_position(g)
			y0 = minf(y0, sp.y)
			y1 = maxf(y1, sp.y)
			n_all += 1
			if not view.has_point(sp):
				n_in += 1
				continue
			for r in rects.values():
				if (r as Rect2).has_point(sp):
					n_in += 1
					break
		var px := (y1 - y0) * 720.0 / view.size.y
		out["min_px"] = minf(out["min_px"], px)
		if px < NEURON_SHOW_PX:
			_fail("%s: 船が %.0f° を 向いた ときの 見本で、しんけい %d が 小さい（高さ %.0f px。%.0f px いじょう）" % [where, rad_to_deg(yaw), nn.index, px, NEURON_SHOW_PX])
		var share := float(n_in) / maxf(n_all, 1.0)
		var head: Vector3 = nn.stand.global_transform * Vector3(0, 1.47, 0)
		var hs := cam.unproject_position(head)
		var head_hidden: bool = cam.is_position_behind(head) or not view.has_point(hs)
		var by := ""
		for key in rects.keys():
			if (rects[key] as Rect2).has_point(hs):
				head_hidden = true
				by += " " + String(key)
		if share > out["worst"]:
			out["worst"] = share
			out["worst_at"] = "しんけい %d" % nn.index
		if share > 0.10 or head_hidden:
			_fail("%s: 船が %.0f° を 向いた ときの 見本で、しんけい %d が 文字の わくに かくれる（体の %.0f %%、頭 %s %s%s）" % [
				where, rad_to_deg(yaw), nn.index, share * 100.0, "かくれる" if head_hidden else "見える", hs, by])
	return out


var _neuron_touches := 0
var _neuron_touch_gap := 0.0


func _on_test_neuron_touched(n) -> void:
	_neuron_touches += 1
	if Game.level != null and Game.level.player != null:
		var d: Vector3 = Game.level.player.global_position - n.global_position
		_neuron_touch_gap = Vector2(d.x, d.z).length()


## しんけいに さわる：船が どの しんけいにも 4 方向（まんなかから 見て 外・右・内・左）から 自動操縦で 近づくと、
## 毎回 1 回 さわった ことに なる（当たり 半径 1.6 m。モデルが 高く 細く なっても かわらない）。さわった ことに なるのは
## 船が 足もとの 輪（内がわ 1.6 m）に とどいた ころ：その ときの 船と しんけいの よこの きょりが 1.6 m いじょう
## （まんなかまで 入らないと さわれない ように なって いない）
func _check_neuron_touch() -> void:
	var lvl = await _brain_ready()
	var where := "neuron touch"
	var p = lvl.player
	var center := Vector3.ZERO
	for nn in lvl.neurons:
		center += nn.global_position
	center /= lvl.neurons.size()
	var tries := 0
	var hits := 0
	var times: Array[String] = []
	var gaps: Array[String] = []
	var min_gap := 99.0
	for nn in lvl.neurons:
		if nn.touched.is_connected(lvl._on_neuron_touched):
			nn.touched.disconnect(lvl._on_neuron_touched)
		nn.touched.connect(_on_test_neuron_touched)
	for nn in lvl.neurons:
		var out_dir: Vector3 = nn.global_position - center
		out_dir.y = 0.0
		out_dir = out_dir.normalized()
		for k in 4:
			var d := out_dir.rotated(Vector3.UP, k * PI / 2.0)
			var start: Vector3 = nn.global_position + d * 6.0
			var fl: Dictionary = lvl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start + Vector3.UP * 4.0, start + Vector3.DOWN * 8.0, 1))
			if fl.is_empty():
				continue
			await _glide_put(p, lvl, (fl["position"] as Vector3) + Vector3.UP * 1.1, -d)
			await _sim_wait(0.5, p)
			_neuron_touches = 0
			tries += 1
			var t := 0.0
			while t < 5.0 and _neuron_touches == 0:
				p.autopilot_target = nn.global_position
				await get_tree().physics_frame
				t += get_physics_process_delta_time()
			p.autopilot_target = Vector3.INF
			if _neuron_touches > 0:
				hits += 1
				times.append("%.1f" % t)
				gaps.append("%.1f" % _neuron_touch_gap)
				min_gap = minf(min_gap, _neuron_touch_gap)
			else:
				_fail("%s: しんけい %d に %.0f° から 近づいても さわれない" % [where, nn.index, k * 90.0])
	_info("%s: 4 方向から %d / %d 回 さわれた（かかった 秒 %s。その ときの よこの きょり m %s）" % [where, hits, tries, ", ".join(times), ", ".join(gaps)])
	if hits > 0 and min_gap < 1.6:
		_fail("%s: しんけいの まんなか ちかく（%.1f m）まで 入らないと さわれない（足もとの 輪 1.6 m で さわれる はず）" % [where, min_gap])
	if tries < 16:
		_fail("%s: しらべた 向きが %d（16 いじょう ほしい）" % [where, tries])
	Game.unload_level()
	await get_tree().process_frame


## しんけいの 中の 当たり（neuron.gd の NeuronSolid）：↑ を 押しつづけて しんけいへ まっすぐ つっこんでも、船は 体の 中に
## もぐらない（よこの きょり 1.4 m より 近づかない）。船は カメラから 見て しんけいより 手前に いる（体の うしろに かくれない）。
## 当たりは 船だけ（層 128・グループ friend_solid）で、かべとの あいだは 船が 通れる（FRIEND_GAP）
## かべを さがす 線の 長さ。のうは ゆかが おわんの 形に せり上がる ひろい へやで、船の 高さの 線は どれも
## ゆか（かたむきの ゆるい 面）に 当たる：「inf」は はさまる かべが 無い ということ
const WALL_LOOK := 60.0


func _check_neuron_solid() -> void:
	var lvl = await _brain_ready()
	var where := "neuron solid"
	var p = lvl.player
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	var center := Vector3.ZERO
	for nn in lvl.neurons:
		center += nn.global_position
	center /= lvl.neurons.size()
	var tries := 0
	var min_gap := 99.0
	var worst_behind := 0
	var worst_wall := INF
	for nn in lvl.neurons:
		var solid := nn.find_child("NeuronSolid", false, false) as StaticBody3D
		if solid == null:
			_fail("%s: しんけい %d に 中の 当たりが ない" % [where, nn.index])
			continue
		if solid.collision_layer != Friend.SOLID_LAYER or not solid.is_in_group("friend_solid"):
			_fail("%s: しんけい %d の 当たりが 船だけの 層（%d）で ない（%d）" % [where, nn.index, Friend.SOLID_LAYER, solid.collision_layer])
		var fy := _floor_under(space, nn.global_position)
		if not is_nan(fy):
			var from := Vector3(nn.global_position.x, fy + 1.1, nn.global_position.z)
			for k in 36:
				var d := Vector3(cos(TAU * k / 36.0), 0.0, sin(TAU * k / 36.0))
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * WALL_LOOK, 1))
				if hit.is_empty() or (hit["normal"] as Vector3).y > 0.5:
					continue
				worst_wall = minf(worst_wall, from.distance_to(hit["position"]) - nn.SOLID_R)
		var out_dir: Vector3 = nn.global_position - center
		out_dir.y = 0.0
		out_dir = out_dir.normalized()
		for k in 4:
			var d := out_dir.rotated(Vector3.UP, k * PI / 2.0)
			var start: Vector3 = nn.global_position + d * 6.0
			var fl: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(start + Vector3.UP * 4.0, start + Vector3.DOWN * 8.0, 1))
			if fl.is_empty():
				continue
			await _glide_put(p, lvl, (fl["position"] as Vector3) + Vector3.UP * 1.1, -d)
			lvl.camera.yaw = atan2(d.x, d.z)
			lvl.camera.snap_to_target()
			await _sim_wait(0.3, p)
			tries += 1
			var t := 0.0
			var gap := 99.0
			var behind := 0   # しんけいの 体の うしろに いた いちばん 長い つづき（コマ）
			var run := 0
			while t < 3.0:
				Input.action_press("move_up")
				await get_tree().physics_frame
				t += get_physics_process_delta_time()
				var v: Vector3 = p.global_position - nn.global_position
				gap = minf(gap, Vector2(v.x, v.z).length())
				var cam := get_viewport().get_camera_3d()
				var to_ship: float = cam.global_position.distance_to(p.global_position)
				var to_cell: float = cam.global_position.distance_to(nn.global_position + Vector3.UP * 1.1)
				if to_ship > to_cell and _neuron_screen_box(nn, cam).has_point(cam.unproject_position(p.global_position)):
					run += 1
					behind = maxi(behind, run)
				else:
					run = 0
			Input.action_release("move_up")
			min_gap = minf(min_gap, gap)
			if gap < 1.4:
				_fail("%s: ↑ で しんけい %d に %.0f° から つっこむと 船が 体の 中に もぐる（よこの きょり %.2f m。1.4 m いじょう）" % [where, nn.index, k * 90.0, gap])
			worst_behind = maxi(worst_behind, behind)
			if behind > 15:
				_fail("%s: ↑ で しんけい %d に %.0f° から つっこむと 船が カメラから 見て しんけいの うしろに かくれる（%d コマ つづけて。よこを とおる 0.25 秒まで）" % [where, nn.index, k * 90.0, behind])
	_info("%s: ↑ で 4 方向から %d 回 つっこんで、船と しんけいの よこの きょり いちばん %.2f m、体の うしろに いた つづき いちばん %d コマ、当たりと かべの あいだ いちばん %.2f m" % [where, tries, min_gap, worst_behind, worst_wall])
	if worst_wall < FRIEND_GAP:
		_fail("%s: しんけいの 当たりと かべの あいだが %.2f m（%.1f m いじょうの はず。船が はさまる）" % [where, worst_wall, FRIEND_GAP])
	if tries < 16:
		_fail("%s: しらべた 向きが %d（16 いじょう ほしい）" % [where, tries])
	Game.unload_level()
	await get_tree().process_frame


## しんけいの 体（NeuronBody）が 画面に うつる 四角
func _neuron_screen_box(nn, cam: Camera3D) -> Rect2:
	var mi: MeshInstance3D = nn._body_mesh
	if mi == null:
		return Rect2()
	var verts: PackedVector3Array = mi.mesh.surface_get_arrays(nn._body_surface)[Mesh.ARRAY_VERTEX]
	var box := Rect2()
	var first := true
	for i in range(0, verts.size(), 23):
		var g: Vector3 = mi.global_transform * verts[i]
		if cam.is_position_behind(g):
			continue
		var sp := cam.unproject_position(g)
		if first:
			box = Rect2(sp, Vector2.ZERO)
			first = false
		else:
			box = box.expand(sp)
	return box


## よこの 16 本の 線で はかった、いちばん 近い かべまでの きょり（ゆかの ような 面は 見ない。船が かべと 見る 面と 同じ きまり）
func _wall_gap(space: PhysicsDirectSpaceState3D, pos: Vector3) -> float:
	var best := 99.0
	for i in 16:
		var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
		var h: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(pos, pos + d * 12.0, 1))
		if not h.is_empty() and (h["normal"] as Vector3).y <= 0.85:
			best = minf(best, pos.distance_to(h["position"]))
	return best


func _glide_put(p, lvl, at: Vector3, h: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.heading = h.normalized()
	p.turn_rate = 0.0
	p._stuck_count = 0
	p._stuck_time = 0.0
	p._stuck_from = at
	p._glide_side = 0.0
	p._glide_n = Vector3.ZERO
	p._glide_turned = 0.0
	p._glide_on = false
	p._glide_turning = false
	lvl.camera.snap_to_target()
	await get_tree().physics_frame


## かべに ななめに あたる（↑ だけ、かべへ 20° と 30° より）：じどうの まがりで ぎゃくもどり しない。
## 行き先が うしろに ある ばあいも（前は 行き先の がわへ まがって 160° まわり、もと来た ほうへ もどった）。
## まがるのは かべから 45° はなれる 向きまで（あたった 角 ＋ 45°）
func _check_glide_along(lvl, p, space: PhysicsDirectSpaceState3D) -> void:
	var where := "wall glide along"
	var seen := 0
	for a in [90.0, 270.0]:
		var w := _stomach_wall(space, a)
		if w.is_empty():
			_fail("%s: むき %.0f° に かべが ない" % [where, a])
			continue
		var n: Vector3 = w["n"]
		for side in [1.0, -1.0, 2.0, -2.0]:
			var into_deg := 20.0 if absf(side) < 1.5 else 30.0
			var along: Vector3 = n.rotated(Vector3.UP, signf(side) * PI / 2.0)
			var h: Vector3 = along.rotated(Vector3.UP, deg_to_rad(into_deg))
			if h.dot(-n) < 0.0:
				h = along.rotated(Vector3.UP, deg_to_rad(-into_deg))
			var start: Vector3 = w["wall"] + n * 1.8
			await _glide_put(p, lvl, start, h)
			var tp: Vector3 = lvl.current_target_position()
			var behind: bool = tp != Vector3.INF and (tp - start).dot(along) < 0.0
			Input.action_press("move_up")
			var t := 0.0
			var best := 0.0
			var back := 0.0
			var turn_early := 0.0
			var turn_max := 0.0
			while t < 3.0:
				await get_tree().physics_frame
				t += get_physics_process_delta_time()
				var prog: float = (p.global_position - start).dot(along)
				best = maxf(best, prog)
				back = maxf(back, best - prog)
				var tr := absf(rad_to_deg(h.signed_angle_to(p.heading, Vector3.UP)))
				turn_max = maxf(turn_max, tr)
				if t <= 1.5:
					turn_early = maxf(turn_early, tr)
			Input.action_release("move_up")
			seen += 1
			_info("%s %.0f° %+.0f（%.0f°）: かべに そって %.1f m（もどった %.1f m）、まがった 1.5 びょうで %.0f°・ぜんぶで %.0f°、行き先 %s" % [where, a, side, into_deg, best, back, turn_early, turn_max, "うしろ" if behind else "まえ"])
			if best < 10.0 or back > 0.5:
				_fail("%s %.0f° %+.0f: かべに そって すすまない・もどった（%.1f m すすみ、%.1f m もどった）" % [where, a, side, best, back])
			if turn_early > into_deg + 60.0 or turn_max > 120.0:
				_fail("%s %.0f° %+.0f: じどうで まがりすぎ（1.5 びょうで %.0f°、ぜんぶで %.0f°）" % [where, a, side, turn_early, turn_max])
	if seen < 8:
		_fail("%s: しらべた ところが %d" % [where, seen])


## スティックを すこし（0.3・0.1）たおして かべに おしつけた とき、まわる はやさは ひろい ゆかと ほぼ 同じ
## （前は じどうの まがりの はやさまで 上げて、たのんだ 3〜4 ばい まわった）。はんたいへは まわらない。
## ほんの すこし（0.03。ゲームパッドの あそびの すぐ 外）の ときは じどうで まがるが、子どもの がわへ（はんたいへは まがらない）
func _check_glide_touch(lvl, p, space: PhysicsDirectSpaceState3D) -> void:
	var where := "wall glide touch"
	var fl: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 10, 6), Vector3(0, -10, 6), 1))
	var open_at := Vector3(0.0, (fl["position"].y if not fl.is_empty() else 0.0) + 1.1, 6.0)
	var seen := 0
	for tilt in [0.3, 0.1]:
		var free_turn := 0.0
		await _glide_put(p, lvl, open_at, Vector3.FORWARD)
		for key in ["move_right", "move_left"]:
			var h0: Vector3 = p.heading
			Input.action_press("move_up")
			Input.action_press(key, tilt)
			await _sim_wait(1.0)
			Input.action_release(key)
			Input.action_release("move_up")
			free_turn = maxf(free_turn, absf(rad_to_deg(h0.signed_angle_to(p.heading, Vector3.UP))))
			await _glide_put(p, lvl, open_at, Vector3.FORWARD)
		var n_here := 0
		for a in [0.0, 90.0, 180.0, 270.0]:
			var w := _stomach_wall(space, a)
			if w.is_empty():
				continue
			var n: Vector3 = w["n"]
			for off in [45.0, -45.0]:
				for key in ["move_right", "move_left"]:
					var h: Vector3 = (-n).rotated(Vector3.UP, deg_to_rad(off))
					await _glide_put(p, lvl, w["wall"] + n * 4.0, h)
					Input.action_press("move_up")
					await _sim_wait(1.0)
					var h0: Vector3 = p.heading
					Input.action_press(key, tilt)
					var t := 0.0
					var wrong := 0.0
					var prev: Vector3 = h0
					while t < 1.0:
						await get_tree().physics_frame
						t += get_physics_process_delta_time()
						var dh: float = rad_to_deg(prev.signed_angle_to(p.heading, Vector3.UP))
						prev = p.heading
						if (key == "move_right" and dh > 0.0) or (key == "move_left" and dh < 0.0):
							wrong += absf(dh)
					Input.action_release(key)
					Input.action_release("move_up")
					var turned := absf(rad_to_deg(h0.signed_angle_to(p.heading, Vector3.UP)))
					seen += 1
					n_here += 1
					if turned > free_turn * 1.5 + 2.0:
						_fail("%s %.0f° %+.0f° %s: %.1f の たおしで %.0f° まわった（ひろい ゆかでは %.0f°。1.5 ばいより 多い）" % [where, a, off, key, tilt, turned, free_turn])
					if wrong > 0.5:
						_fail("%s %.0f° %+.0f° %s: %.1f の たおしで 子どもの 向きと はんたいに %.1f° まわった" % [where, a, off, key, tilt, wrong])
		_info("%s: ひろい ゆかで %.1f の たおし 1 びょう %.0f°、かべで %d 回 しらべた" % [where, tilt, free_turn, n_here])
		if free_turn < 1.0:
			_fail("%s: %.1f の たおしで ひろい ゆかの まわり %.1f°（この テストが 何も 見て いない）" % [where, tilt, free_turn])
	# ほんの すこしの たおし：かべに まっすぐ ↑ ＋ 0.03。じどうで まがるが、たおした がわへ
	var tiny := 0
	for a in [0.0, 180.0]:
		var w := _stomach_wall(space, a)
		if w.is_empty():
			continue
		var n: Vector3 = w["n"]
		for key in ["move_right", "move_left"]:
			await _glide_put(p, lvl, w["wall"] + n * 2.5, -n)
			Input.action_press("move_up")
			Input.action_press(key, 0.03)
			await _sim_wait(1.2)
			Input.action_release(key)
			Input.action_release("move_up")
			var turned: float = rad_to_deg((-n).signed_angle_to(p.heading, Vector3.UP))
			tiny += 1
			# ← は ＋（ひだりまわり）、→ は －
			var want_sign := 1.0 if key == "move_left" else -1.0
			if absf(turned) < 10.0 or signf(turned) != want_sign:
				_fail("%s %.0f° %s: 0.03 の たおしで %+.0f° まわった（たおした がわへ 10° いじょう まがる はず）" % [where, a, key, turned])
	_info("%s: ほんの すこしの たおし（0.03）を %d 回 しらべた" % [where, tiny])
	if seen < 16 or tiny < 4:
		_fail("%s: しらべた 回数 %d・%d（この テストが 何も 見て いない）" % [where, seen, tiny])


## かべに まっすぐ ↑ で ぶつかった とき、まがった 先の 道の そばに てき（ピロリきん）が いれば、はんたいの がわへ まがる
## （かべの さいぼうを まわる ピロリきんへ はこんで ハートを へらして いた）。いなければ もとの がわ（くらべ）
func _check_glide_enemy(lvl, p, space: PhysicsDirectSpaceState3D) -> void:
	var where := "wall glide enemy"
	var foe = null
	var far := Vector3(500, -200, 500)
	# ほかの てきは とめて 遠くへ（この あと すぐ 消す。がわを えらぶ きまりが 1 ぴきだけを 見る ように）
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e):
			if e.get("alive"):
				foe = e
			e.process_mode = Node.PROCESS_MODE_DISABLED
			e.global_position = far
	var w := _stomach_wall(space, 0.0)
	if foe == null or w.is_empty():
		_fail("%s: てき・かべが ない" % where)
		return
	var n: Vector3 = w["n"]
	# いえきの いけも この しらべの あいだだけ 遠くへ（がわを えらぶ きまりの うち、てきの ぶんだけを 見る）
	var pools := []
	for c in lvl.get_children():
		if c is HazardPool:
			pools.append([c, c.global_position])
			c.global_position += Vector3(900, 0, 900)
	var res := []
	for with_foe in [false, true]:
		var start: Vector3 = w["wall"] + n * 2.5
		foe.global_position = far
		if with_foe:
			# さっき まがった がわの、まがりおわった 船が すすむ 道の 上（かべに そって 5 m）
			var along: Vector3 = (-n).rotated(Vector3.UP, PI / 2.0) * signf(res[0])
			foe.global_position = start + along * 5.0 + n * 0.5
		await _glide_put(p, lvl, start, -n)
		Input.action_press("move_up")
		await _sim_wait(1.0)
		Input.action_release("move_up")
		res.append(rad_to_deg((-n).signed_angle_to(p.heading, Vector3.UP)))
	foe.global_position = far
	# いえきの いけも 同じ：さっき まがった がわの、まがりおわった 船が すすむ 道（45° はなれる 向きの 8 m 先）に いけを おく
	if not pools.is_empty():
		var start2: Vector3 = w["wall"] + n * 2.5
		var along2: Vector3 = (-n).rotated(Vector3.UP, PI / 2.0) * signf(res[0])
		var pc0: Node3D = pools[0][0]
		pc0.global_position = Vector3(start2.x, pools[0][1].y, start2.z) + (along2 + n).normalized() * 8.0
		await _glide_put(p, lvl, start2, -n)
		Input.action_press("move_up")
		await _sim_wait(1.0)
		Input.action_release("move_up")
		res.append(rad_to_deg((-n).signed_angle_to(p.heading, Vector3.UP)))
	for pc in pools:
		pc[0].global_position = pc[1]
	_info("%s: てき なしで %+.0f°、その がわの 先に てきが いて %+.0f°、いけが あって %+.0f°" % [where, res[0], res[1], res[2] if res.size() > 2 else NAN])
	if res.size() < 3:
		_fail("%s: いえきの いけが ない（この テストが いけの がわを 見て いない）" % where)
	elif absf(res[0]) >= 10.0 and (absf(res[2]) < 10.0 or signf(res[2]) == signf(res[0])):
		_fail("%s: いけの ある がわへ まがった・まがらない（いけ なし %+.0f°、いけ あり %+.0f°）" % [where, res[0], res[2]])
	if absf(res[0]) < 10.0:
		_fail("%s: てきが いなくても まがらない（%.0f°。この テストが 何も 見て いない）" % [where, res[0]])
	elif absf(res[1]) < 10.0 or signf(res[1]) == signf(res[0]):
		_fail("%s: てきの いる がわへ まがった・まがらない（てき なし %+.0f°、てき あり %+.0f°）" % [where, res[0], res[1]])


## やりなおしの 向き（level.respawn_heading）：ハートが 0 に なって もどった あと、子どもが うごかせる
## さいしょの フレームで 船は 行き先（矢印と おなじ）を 20° いないで むき、カメラも 船の うしろ（20° いない）。
## くだ（しょうちょう）では 道の まえ。はさまって チェックポイントへ もどった ときも おなじ
func _check_restart_heading() -> void:
	for id in ["stomach", "intestine"]:
		Game.start_stage(id)
		var lvl = Game.level
		while not lvl.started:
			await get_tree().physics_frame
		for i in 20:
			await get_tree().physics_frame
		var p = lvl.player
		var tube: bool = String(lvl.stage.get("kind", "arena")) == "tube"
		var hows: Array = ["rest"] if tube else ["rest", "stuck"]
		for how in hows:
			# うしろを むいて おく
			var back: Vector3 = -(lvl.respawn_heading(lvl.respawn_position()) as Vector3)
			p.heading = back.normalized()
			lvl.camera.snap_to_target()
			await get_tree().physics_frame
			var cage: Array = []
			if how == "rest":
				p.hearts = 1
				p.invulnerable = 0.0
				p.hurt(p.global_position + back)
				var n := 0
				while (p._respawning or not p.control_enabled) and n < 300:
					await get_tree().physics_frame
					n += 1
			else:
				# 4 めんを かべで かこまれて うごけない：もどし 2 かいの あと チェックポイントへ
				var cc := Vector3(-4.0, 0.0, -6.0)   # い（胃）の ひらけた ゆか（いけ・さいぼうから はなれた ところ）
				var gq: Dictionary = lvl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cc + Vector3.UP * 10.0, cc + Vector3.DOWN * 10.0, 1))
				if not gq.is_empty():
					cc.y = gq["position"].y
				for k in 4:
					var d := Vector3.FORWARD.rotated(Vector3.UP, PI * 0.5 * k)
					var wb := StaticBody3D.new()
					wb.collision_layer = 1
					var cs := CollisionShape3D.new()
					var bx := BoxShape3D.new()
					bx.size = Vector3(2.4, 6.0, 0.4)
					cs.shape = bx
					wb.add_child(cs)
					lvl.add_child(wb)
					wb.global_position = cc + d * 0.95 + Vector3.UP
					wb.look_at(wb.global_position + d, Vector3.UP)
					cage.append(wb)
				p.global_position = cc + Vector3.UP * 1.2
				p.velocity = Vector3.ZERO
				p.invulnerable = 9999.0
				await get_tree().physics_frame
				Input.action_press("move_up")
				var t := 0.0
				var far: Vector3 = p.global_position
				while t < 25.0 and p.global_position.distance_to(far) < 5.0:
					await get_tree().physics_frame
					t += get_physics_process_delta_time()
				Input.action_release("move_up")
				if t >= 25.0:
					_fail("restart heading %s: かごの 中から チェックポイントへ もどらない" % id)
			var want: Vector3
			if tube:
				want = lvl.path_direction_at(p.global_position)
			else:
				var tp: Vector3 = lvl.current_target_position()
				want = (tp - p.global_position) if tp != Vector3.INF else lvl._spawn_heading
			want.y = 0.0
			# いけを よける ために まわした ぶん（level._clear_of_pools。90° まで）は ゆるす：船は respawn_heading を むく
			var aim: Vector3 = lvl.respawn_heading(p.global_position)
			var dodge: float = rad_to_deg(absf(aim.signed_angle_to(want.normalized(), Vector3.UP)))
			if dodge > 90.5:
				_fail("restart heading %s %s: いけを よけて %.0f° も まわした" % [id, how, dodge])
			want = aim
			var ang: float = rad_to_deg(absf((p.heading as Vector3).signed_angle_to(want.normalized(), Vector3.UP)))
			var cam_err: float = rad_to_deg(absf(angle_difference(float(lvl.camera.yaw), HoverBody.yaw_for(want.normalized()))))
			_info("restart heading %s %s: 船の 向きと %s の ずれ %.0f°、カメラ %.0f°" % [id, how, "道" if tube else "行き先", ang, cam_err])
			if ang > 20.0:
				_fail("restart heading %s %s: やりなおしの あと 船が %s を むいて いない（%.0f° ずれ）" % [id, how, "道の まえ" if tube else "行き先", ang])
			if cam_err > 20.0:
				_fail("restart heading %s %s: やりなおしの あと カメラが 船の うしろに いない（%.0f° ずれ）" % [id, how, cam_err])
			for w in cage:
				w.queue_free()
			p.invulnerable = 0.0
			p.hearts = p.MAX_HEARTS
			await get_tree().physics_frame
		Game.unload_level()
		await get_tree().process_frame
	await _check_restart_pools()


## きゅうけいの あと ↑ を おした まま 4 びょう：いけに 入らない（い（胃）の 入口から 行き先への まっすぐの 道に いけが あり、
## ↑ の ままの 子どもが すぐ ハートを へらした）。てきを 2 びょうずつ うごかして（行き先が かわる）6 かい
func _check_restart_pools() -> void:
	Game.start_stage("stomach")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	var where := "restart pools stomach"
	var pools: Array = []
	for h in lvl.get_children():
		if h is HazardPool:
			pools.append(h)
	var enemies: Array = []
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e):
			enemies.append(e)
	var crossed := 0
	for k in 6:
		for e in enemies:
			e.process_mode = Node.PROCESS_MODE_INHERIT
		p.invulnerable = 9999.0
		await _sim_wait(2.0)
		for e in enemies:
			e.process_mode = Node.PROCESS_MODE_DISABLED
		p.invulnerable = 0.0
		p.hearts = 1
		p.hurt(p.global_position + Vector3.BACK)
		var n := 0
		while (p._respawning or not p.control_enabled) and n < 400:
			await get_tree().physics_frame
			n += 1
		var to: Vector3 = lvl.current_target_position() - p.global_position
		to.y = 0.0
		var line_hit := false
		for pool in pools:
			var c: Vector3 = pool.global_position - p.global_position
			c.y = 0.0
			var tt := clampf(c.dot(to.normalized()), 0.0, 20.0)
			if (to.normalized() * tt).distance_to(c) < pool.radius:
				line_hit = true
		if line_hit:
			crossed += 1
		var hearts0: int = p.hearts
		var in_pool := -1.0
		Input.action_press("move_up")
		var t := 0.0
		while t < 4.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			for pool in pools:
				if Vector2(p.global_position.x - pool.global_position.x, p.global_position.z - pool.global_position.z).length() < pool.radius and in_pool < 0.0:
					in_pool = t
		Input.action_release("move_up")
		_info("%s %d: 行き先への まっすぐの 道に いけ %s、↑ 4 びょうで いけに %s" % [where, k, "あり" if line_hit else "なし", ("%.1f びょうで 入った" % in_pool) if in_pool >= 0.0 else "入らない"])
		if in_pool >= 0.0:
			_fail("%s %d: きゅうけいの あと ↑ だけで %.1f びょうで いけに 入った（ハート %d → %d）" % [where, k, in_pool, hearts0, p.hearts])
	if crossed == 0:
		_fail("%s: 行き先への まっすぐの 道に いけが ある ばあいが なかった（この テストが 何も 見て いない）" % where)
	Game.unload_level()
	await get_tree().process_frame


# ---------------------------------------------------------------- 8b. うごかない なかま（い（胃）の かべの さいぼう）
## friend.gd の move "static"：
## ・できた しゅんかん（_ready の すぐ あと）に、もう ミクロごうの スタートを むいて いる（25° いない）
## ・モデルの いちばん 下が まん中の ゆかから ±0.15 m（SINK 0.05 m 下が ねらい）。3 びょう 見て 上下に うごかない（0.02 m いない）
## ・おうえんの 前も いきを して いる（3 びょうで Stand の たての 大きさが 1 % いじょう かわる）
## ・足もとの かげが 見えて いて、さいぼうの 下の ゆかから 0.1 m いない
## ・船を さいぼうの まわりの 3 か所へ うつすと、2.5 びょうで 船の ほうを むく（25° いない）
## ・MouthHappy（GLB に 無ければ 代わりの ノードを 足す）は おうえん まで かくれて いて、おうえんで 出る
## ・おうえんの ふくらみと その あとの はずみでも、いちばん 下は ゆかから ±0.15 m（ゆかに めりこまない・浮かない）
## ・おうえんの あと、ときどき はずむ（てっぺんが 0.1 m いじょう 上下する。前は いきだけ で 0.06 m より 小さい）
func _check_static_friends() -> void:
	Game.start_stage("stomach")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var where := "static friend stomach"
	var p = lvl.player
	p.invulnerable = 9999.0
	p.control_enabled = false
	var cells: Array = []
	for f in get_tree().get_nodes_in_group("friend"):
		if f.move_kind == "static" and lvl.is_ancestor_of(f):   # 前の Level の のこり（queue_free 待ち）は 数えない
			cells.append(f)
	if cells.is_empty():
		_fail("%s: うごかない なかまが いない" % where)
		return
	# できた しゅんかんの むき（スタートを むく）。べつの 1 つを 作って すぐ 見て、すぐ 消す
	var probe = Friend.create("wallcell")
	probe.level = lvl
	var start: Vector3 = lvl.player_start()
	var side0 := Vector3(start.x - 9.0, start.y, start.z + 5.0)
	probe.position = side0
	lvl.add_child(probe)
	var a0 := _facing_error(probe, start)
	probe.queue_free()
	if a0 > 25.0:
		_fail("%s: できた ときに スタートを むいて いない（%.0f°）" % [where, a0])
	await get_tree().physics_frame
	# ゆかに 立つ・上下に うごかない
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	var lo := {}
	var hi := {}
	var breath_lo := {}
	var breath_hi := {}
	var t := 0.0
	while t < 3.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		for f in cells:
			breath_lo[f] = minf(breath_lo.get(f, INF), f.stand.scale.y)
			breath_hi[f] = maxf(breath_hi.get(f, -INF), f.stand.scale.y)
		if t < 0.5:
			continue
		for f in cells:
			var y := _lowest(f.model)
			lo[f] = minf(lo.get(f, INF), y)
			hi[f] = maxf(hi.get(f, -INF), y)
	var worst_gap := 0.0
	var worst_move := 0.0
	var worst_breath := INF
	var worst_shadow := 0.0
	for f in cells:
		var fl := _floor_under(space, f.global_position)
		var gap: float = lo[f] - fl
		worst_gap = maxf(worst_gap, maxf(absf(gap), absf(hi[f] - fl)))
		worst_move = maxf(worst_move, hi[f] - lo[f])
		if absf(lo[f] - fl) > 0.15 or absf(hi[f] - fl) > 0.15:
			_fail("%s: %s の いちばん 下が ゆかから %.2f〜%.2f m（±0.15 m の はず）" % [where, f.global_position, lo[f] - fl, hi[f] - fl])
		if hi[f] - lo[f] > 0.02:
			_fail("%s: %s が 上下に %.2f m うごく（うごかない はず）" % [where, f.global_position, hi[f] - lo[f]])
		# おうえんの 前の いき：Stand の たての のびちぢみが 3 びょうで 1 % いじょう
		var br: float = breath_hi[f] - breath_lo[f]
		worst_breath = minf(worst_breath, br)
		if br < 0.01:
			_fail("%s: %s が いきを して いない（Stand の たての 大きさの はば %.3f。0.01 いじょうの はず）" % [where, f.global_position, br])
		# 足もとの かげ：見えて いて、さいぼうの 下の ゆかから 0.1 m いない
		var sh: MeshInstance3D = f._shadow
		var under := Vector3(f.global_position.x, fl, f.global_position.z)
		var sd := INF if sh == null else sh.global_position.distance_to(under)
		worst_shadow = maxf(worst_shadow, sd)
		if sh == null or not sh.is_visible_in_tree():
			_fail("%s: %s の 足もとの かげが 見えない" % [where, f.global_position])
		elif is_nan(fl) or sd > 0.1:
			_fail("%s: %s の かげが さいぼうの 下の ゆかから %.2f m はなれて いる（0.1 m いない の はず）" % [where, f.global_position, sd])
	# 船の ほうを むく
	var cell = cells[0]
	var c: Vector3 = cell.global_position
	var base := Vector2(p.global_position.x - c.x, p.global_position.z - c.z).angle()
	var sides := 0
	var worst_face := 0.0
	for k: int in [1, 2, 3, 4, 5]:
		var a := base + TAU * k / 6.0 + 0.5
		var at := c + Vector3(cos(a), 0.0, sin(a)) * 6.0
		var fl := _floor_under(space, at)
		if is_nan(fl):
			continue
		p.global_position = Vector3(at.x, fl + 1.1, at.z)
		p.velocity = Vector3.ZERO
		t = 0.0
		while t < 2.5:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			p.velocity = Vector3.ZERO
		var err := _facing_error(cell, p.global_position)
		worst_face = maxf(worst_face, err)
		sides += 1
		if err > 25.0:
			_fail("%s: 船が %.0f° の ほうへ うつって 2.5 びょう たっても むかない（%.0f° ずれ）" % [where, rad_to_deg(wrapf(a - base, 0.0, TAU)), err])
		if sides >= 3:
			break
	if sides < 3:
		_fail("%s: 船を おける ところが %d か所 しか ない" % [where, sides])
	# ひらいた 口：おうえん まで かくれて いる
	var stand_in := false
	if cell.model.find_child("MouthHappy", true, false) == null:
		stand_in = true
		var mh := MeshInstance3D.new()
		mh.name = "MouthHappy"
		var sm := SphereMesh.new()
		sm.radius = 0.08
		sm.height = 0.16
		mh.mesh = sm
		mh.position = Vector3(0.0, -_box(cell.model).size.y * 0.3, -0.3)
		cell.model.add_child(mh)
		cell.find_happy_mouth()
	var happy: Node3D = cell.model.find_child("MouthHappy", true, false)
	if happy.is_visible_in_tree():
		_fail("%s: MouthHappy が おうえんの 前から 見えて いる" % where)
	var top_lo := INF
	var top_hi := -INF
	t = 0.0
	while t < 2.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var top := _box(cell.model).end.y
		top_lo = minf(top_lo, top)
		top_hi = maxf(top_hi, top)
	var calm := top_hi - top_lo
	var fc := _floor_under(space, c)
	var dir := Vector3(c.x - p.global_position.x, 0.0, c.z - p.global_position.z).normalized()
	p.global_position = c - dir * 1.6
	p.velocity = Vector3.ZERO
	t = 0.0
	var dip_lo := INF
	var dip_hi := -INF
	top_lo = INF
	top_hi = -INF
	while t < 5.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if t > 0.3:
			p.global_position = c - dir * 6.0 + Vector3.UP * 1.1
			p.velocity = Vector3.ZERO
		if not cell.is_cheered:
			continue
		var y := _lowest(cell.model) - fc
		dip_lo = minf(dip_lo, y)
		dip_hi = maxf(dip_hi, y)
		if t > 1.0:
			var top := _box(cell.model).end.y
			top_lo = minf(top_lo, top)
			top_hi = maxf(top_hi, top)
	if not cell.is_cheered:
		_fail("%s: 船が ふれても おうえん に ならない" % where)
	else:
		if not happy.is_visible_in_tree():
			_fail("%s: おうえんの あと MouthHappy が 見えない" % where)
		if dip_lo < -0.15 or dip_hi > 0.15:
			_fail("%s: おうえんの あいだ いちばん 下が ゆかから %.2f〜%.2f m（めりこむ／浮く）" % [where, dip_lo, dip_hi])
		if top_hi - top_lo < 0.1 or calm > 0.06:
			_fail("%s: おうえんの あとの はずみが 見えない（てっぺんの 上下 %.2f m、前は %.2f m）" % [where, top_hi - top_lo, calm])
	for f in cells:
		var hm: Node = f.model.find_child("MouthHappy", true, false)
		if f != cell and hm != null and hm.is_visible_in_tree():
			_fail("%s: おうえん して いない %s の MouthHappy が 見えて いる" % [where, f.global_position])
	_info("static friends stomach: %d こ、いちばん 下と ゆかの ずれ 最大 %.2f m、上下の うごき 最大 %.3f m、むきの ずれ 最大 %.0f°（%d か所）、できた ときの むき %.0f°、MouthHappy %s、はずみ %.2f m（前 %.2f m）、おうえんの あいだの いちばん 下 %.2f〜%.2f m" % [cells.size(), worst_gap, worst_move, worst_face, sides, a0, "代わりの ノード" if stand_in else "GLB", top_hi - top_lo, calm, dip_lo, dip_hi])
	_info("static friends stomach: いきの はば 最小 %.3f、かげと ゆかの きょり 最大 %.3f m" % [worst_breath, worst_shadow])
	await get_tree().process_frame


## けっかんの せっけっきゅう（ながれる なかま）と ちの ながれ（BloodStream）。船は 何も しないで ながれに のる。
## ・おうえん まえ：カメラから 3〜16 m の 前に いる せっけっきゅうは 顔を カメラへ むける（顔の 向きと カメラへの 向きの
##   内積が 0.5 より 小さい コマが 10 % まで。円盤の 線の ような 横むき（|内積| ＜ 0.25）は 3 % まで）
## ・おうえん まえは FaceTired が 見え、MouthHappy・MouthRest は 見えない（GLB に その ノードが ある とき）
## ・足もとの かげが 見えて いて、せっけっきゅうの 真下の ゆかから 0.3 m いない
## ・ちの ながれ：かず 12 まで。見えて いる ものは カメラから 6 m より 遠く、ゆかから 2.8 m より 上。当たり（CollisionObject3D）と
##   グループを もたない。船より はやく ながれる（ひとつずつ、道に そった はやさが 船の 1.5 倍 いじょう）。
##   船・せっけっきゅう（なかま）・コレステロール・ハート・かんばん・ゴール（カメラから 50 m まで）の 前に こく かさならない
##   （カメラから 見て 手前で、画面の 上で かさなり、こさが 0.35 より こい コマ 0）
##   こく 見えて いる（こさ BloodStream.OXYGEN_MIN_ALPHA いじょう・カメラから Friend.OXYGEN_FAR m まで）ものは さんその つぶ 4 つを もち、うすい ものは さんそを
##   出さない（うすい 水色の 球は あわに 見える）。だいじな ものの 手前に 置くと（"pin"）こさ 0.3 まで うすく なる
## ・おうえん すると FaceTired が きえて MouthHappy、さんその つぶ 4 つ。0.6 びょうの ときは うれしい 顔が カメラを むき（内積 0.5 いじょう）、
##   船から 3〜8 m で 画面に 大きく（半径 30 px いじょう）見え、0〜1.8 びょうの あいだ 船の 矢印が 顔に かぶさらない。
##   2.5 びょうで 前（ながれの 向き）を むいて、船の 8 m より 先へ
func _check_vessel_cells() -> void:
	Game.start_stage("vessel")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var where := "vessel cells"
	var p = lvl.player
	p.invulnerable = 9999.0
	p.control_enabled = false
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	var cells: Array = []
	for f in get_tree().get_nodes_in_group("friend"):
		if f.kind == "rbc" and lvl.is_ancestor_of(f):
			cells.append(f)
	if cells.is_empty():
		_fail("%s: せっけっきゅうが いない" % where)
		return
	var bs = lvl.get("blood_stream")
	if bs == null:
		_fail("%s: ちの ながれ（BloodStream）が ない（stage_db の \"stream\"）" % where)
	else:
		if bs.cells.size() > 12 or bs.cells.is_empty():
			_fail("%s: ながれの せっけっきゅうが %d こ（1〜12 の はず）" % [where, bs.cells.size()])
		for c in bs.cells:
			var nd: Node3D = c["node"]
			if not nd.find_children("*", "CollisionObject3D", true, false).is_empty() or not nd.get_groups().is_empty():
				_fail("%s: ながれの せっけっきゅうに 当たりか グループが ある" % where)
				break
			# うれしい 顔 だけ（こまった 顔・ふだんの 口が かさならない）
			var sh := nd.find_child("MouthHappy", true, false) as Node3D
			var st := nd.find_child("FaceTired", true, false) as Node3D
			var sr := nd.find_child("MouthRest", true, false) as Node3D
			if (sh != null and not sh.visible) or (st != null and st.visible) or (sr != null and sh != null and sr.visible):
				_fail("%s: ながれの せっけっきゅうの 顔が うれしい 顔 だけで ない（MouthHappy %s・FaceTired %s・MouthRest %s）" % [
					where, sh.visible if sh else "-", st.visible if st else "-", sr.visible if sr else "-"])
				break
	var keep: Array = []   # かくしては いけない もの
	for g in ["friend", "enemy", "pickup", "goal"]:
		for n in get_tree().get_nodes_in_group(g):
			if n is Node3D and lvl.is_ancestor_of(n):
				keep.append(n)
	keep.append(p)
	for sg in lvl.signs:
		keep.append(sg)
	var cam := get_viewport().get_camera_3d()
	var n_face := 0
	var n_away := 0
	var n_edge := 0
	var dot_sum := 0.0
	var n_stream := 0
	var near_min := INF
	var low_min := INF
	var hides := 0
	var hide_what := ""
	var max_vis := 0
	var slow := 0
	var ox_bad := 0
	var ox_what := ""
	var t := 0.0
	var ps0: float = lvl.path.progress_at(p.global_position)
	var ss0: Array[float] = []
	if bs:
		for c in bs.cells:
			ss0.append(float(c["s"]))
	var resets := {}
	while t < 7.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		cam = get_viewport().get_camera_3d()
		if cam == null or t < 1.0:
			continue
		var cp := cam.global_position
		var fwd := -cam.global_transform.basis.z
		for f in cells:
			if f.is_cheered:
				continue
			var to: Vector3 = f.global_position - cp
			if to.length() < 3.0 or to.length() > 16.0 or fwd.dot(to.normalized()) < 0.5:
				continue
			var d: float = f.face_dot_to(cp)
			n_face += 1
			dot_sum += d
			if d < 0.5:
				n_away += 1
			if absf(d) < 0.25:
				n_edge += 1
			if f.tired_face and (not f.tired_face.is_visible_in_tree() or (f.happy_mouth and f.happy_mouth.is_visible_in_tree()) or (f.rest_mouth and f.rest_mouth.is_visible_in_tree())):
				_fail("%s: おうえん まえの 顔が ちがう（FaceTired %s・MouthHappy %s・MouthRest %s）" % [where, f.tired_face.is_visible_in_tree(), f.happy_mouth.is_visible_in_tree() if f.happy_mouth else false, f.rest_mouth.is_visible_in_tree() if f.rest_mouth else false])
				cells.erase(f)
				break
		if bs == null:
			continue
		var vis := 0
		for ci in bs.cells.size():
			var c: Dictionary = bs.cells[ci]
			var nd: Node3D = c["node"]
			if float(c["s"]) < ss0[ci] - 0.01:
				resets[ci] = true
			if not nd.visible or float(c["alpha"]) < 0.05:
				continue
			vis += 1
			var oxn: Node3D = c["oxygen"]
			var ox_want: bool = float(c["alpha"]) >= BloodStream.OXYGEN_MIN_ALPHA and nd.global_position.distance_to(cp) < Friend.OXYGEN_FAR
			if oxn.is_visible_in_tree() != ox_want or oxn.get_child_count() != 4:
				ox_bad += 1
				ox_what = "こさ %.2f・カメラから %.1f m で さんそ %s（%d こ）" % [float(c["alpha"]), nd.global_position.distance_to(cp), "あり" if oxn.is_visible_in_tree() else "なし", oxn.get_child_count()]
			var covering: bool = float(c["alpha"]) > 0.35
			n_stream += 1
			var dc := nd.global_position.distance_to(cp)
			near_min = minf(near_min, dc)
			var fy := _floor_under(space, nd.global_position)
			if not is_nan(fy):
				low_min = minf(low_min, nd.global_position.y - fy)
			if cam.is_position_behind(nd.global_position):
				continue
			var sc := cam.unproject_position(nd.global_position)
			var rad: float = (cam.unproject_position(nd.global_position + cam.global_transform.basis.x * 0.7 * float(bs.cfg.get("scale", 0.8))) - sc).length()
			for k in keep:
				if not is_instance_valid(k) or not (k as Node3D).is_visible_in_tree():
					continue
				var kp: Vector3 = (k as Node3D).global_position
				# きりの 中（50 m より 先）は ほとんど 見えない
				if cam.is_position_behind(kp) or kp.distance_to(cp) < dc or kp.distance_to(cp) > 50.0:
					continue
				if covering and cam.unproject_position(kp).distance_to(sc) < rad + 6.0:
					hides += 1
					hide_what = "%s %s（%.0f m）を %.0f m の ながれが かくす" % [(k as Node).name, (k as Node).get_script().resource_path.get_file() if (k as Node).get_script() else (k as Node).get_class(), kp.distance_to(cp), dc]
		max_vis = maxi(max_vis, vis)
	var ps1: float = lvl.path.progress_at(p.global_position)
	var ship_v := (ps1 - ps0) / t
	if bs:
		for ci in bs.cells.size():
			if resets.has(ci):
				continue
			var v := (float(bs.cells[ci]["s"]) - ss0[ci]) / t
			if v < ship_v * 1.5:
				slow += 1
	if n_face < 30:
		_fail("%s: おうえん まえの せっけっきゅうが カメラの 前に 見えない（%d コマ）" % [where, n_face])
	elif float(n_away) / n_face > 0.1 or float(n_edge) / n_face > 0.03:
		_fail("%s: おうえん まえの 顔が カメラを むかない（内積 0.5 より 小さい %d / %d コマ、横むき %d コマ）" % [where, n_away, n_face, n_edge])
	for f in cells:
		var sh: MeshInstance3D = f._shadow
		var fl := _floor_under(space, f.global_position)
		if is_nan(fl):
			continue   # 真下が コレステロールの かたまり（ゆかで ない 面）：かげは 出さない
		if sh == null or not sh.is_visible_in_tree():
			_fail("%s: %s の 足もとの かげが 見えない" % [where, f.global_position])
		elif Vector2(sh.global_position.x - f.global_position.x, sh.global_position.z - f.global_position.z).length() + absf(sh.global_position.y - fl) > 0.3:
			_fail("%s: %s の かげが 真下の ゆかから はなれて いる（%s）" % [where, f.global_position, sh.global_position])
	if bs:
		if max_vis > 12:
			_fail("%s: ながれの せっけっきゅうが いちどに %d こ 見える（12 まで）" % [where, max_vis])
		if n_stream < 30:
			_fail("%s: ながれの せっけっきゅうが ほとんど 見えない（%d コマ・こ）" % [where, n_stream])
		if near_min < BloodStream.NEAR_FADE.x:
			_fail("%s: ながれの せっけっきゅうが カメラの %.1f m まで 見えて いる（%.0f m より 遠く）" % [where, near_min, BloodStream.NEAR_FADE.x])
		if low_min < 2.8:
			_fail("%s: ながれの せっけっきゅうが ゆかから %.2f m の ひくい ところに 見える（2.8 m より 上。船の 上の はしは 約 1.7 m）" % [where, low_min])
		if slow > 0:
			_fail("%s: ながれの せっけっきゅう %d こが 船（%.1f m/秒）を おいこさない" % [where, slow, ship_v])
		if hides > 0:
			_fail("%s: ながれの せっけっきゅうが だいじな ものの 前に かさなった（%d 回。%s）" % [where, hides, hide_what])
		if ox_bad > 0:
			_fail("%s: ながれの せっけっきゅうの さんそが きまりと ちがう（%d コマ・こ。%s。こい ものは 4 つ、うすい・遠い ものは なし）" % [where, ox_bad, ox_what])
		# だいじな ものの 手前に わざと 置く：カメラから 12 m、20〜45 m 先の だいじな ものと 画面で かさなる 線の 上
		var cam2 := get_viewport().get_camera_3d()
		var tgt: Node3D = null
		for k in keep:
			if not is_instance_valid(k) or not (k as Node3D).is_visible_in_tree():
				continue
			var dk: float = (k as Node3D).global_position.distance_to(cam2.global_position)
			if dk > 20.0 and dk < 45.0 and not cam2.is_position_behind((k as Node3D).global_position):
				tgt = k
				break
		if tgt == null:
			_fail("%s: かさなりの しらべに つかう だいじな ものが 20〜45 m に ない" % where)
		else:
			var pc: Dictionary = bs.cells[0]
			var tc := 0.0
			while tc < 0.5:
				cam2 = get_viewport().get_camera_3d()
				pc["pin"] = cam2.global_position + (tgt.global_position - cam2.global_position).normalized() * 12.0
				pc["s"] = lvl.path.progress_at(p.global_position) + 8.0
				await get_tree().physics_frame
				tc += get_physics_process_delta_time()
			var pa := float(pc["alpha"])
			pc.erase("pin")
			if pa > 0.3:
				_fail("%s: ながれの せっけっきゅうを %s の 手前に 置いても うすく ならない（こさ %.2f）" % [where, tgt.name, pa])
			_info("vessel cells: %s（%.0f m）の 手前 12 m に 置いた ながれの こさ %.2f" % [tgt.name, tgt.global_position.distance_to(cam2.global_position), pa])
	_info("vessel cells: おうえん まえの 顔の 内積 へいきん %.2f（0.5 より 小さい %d / %d コマ、横むき %d）、ながれ 見えた %d コマ・こ（いちどに 最大 %d）、カメラまで 最小 %.1f m、ゆかから 最小 %.2f m、船 %.1f m/秒、かさなり %d" % [dot_sum / maxf(n_face, 1), n_away, n_face, n_edge, n_stream, max_vis, near_min, low_min, ship_v, hides])
	# おうえん：いちばん 近い せっけっきゅうの すぐ うしろへ 船を 運ぶ
	var cell = null
	for f in cells:
		if not f.is_cheered and (cell == null or f.global_position.distance_to(p.global_position) < cell.global_position.distance_to(p.global_position)):
			cell = f
	if cell == null:
		_fail("%s: おうえん できる せっけっきゅうが ない" % where)
		return
	t = 0.0
	while t < 1.0 and not cell.is_cheered:
		p.global_position = cell.global_position - lvl.path_direction_at(cell.global_position) * 0.8
		p.velocity = Vector3.ZERO
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	if not cell.is_cheered:
		_fail("%s: 船が ふれても おうえん に ならない" % where)
		return
	# おうえんの すぐ あと：うれしい 顔を カメラへ むけた まま（ゲームの カメラから 顔の かわりが 見える）。船の 矢印は 顔に かぶさらない
	t = 0.0
	var arrow_on_face := 0
	while t < 0.6:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		arrow_on_face += _arrow_on(p, cell)
	var cam3 := get_viewport().get_camera_3d()
	var thanks: float = cell.face_dot_to(cam3.global_position)
	if thanks < 0.5:
		_fail("%s: おうえんの すぐ あと うれしい 顔が カメラを むいて いない（内積 %.2f）" % [where, thanks])
	var gap06: float = cell.global_position.distance_to(p.global_position)
	var px06 := 0.0
	if not cam3.is_position_behind(cell.global_position):
		px06 = (cam3.unproject_position(cell.global_position + cam3.global_transform.basis.x * 0.7) - cam3.unproject_position(cell.global_position)).length()
	if gap06 < 3.0 or gap06 > 8.0 or px06 < 30.0:
		_fail("%s: おうえんの 0.6 びょう あと うれしい 顔が 見えにくい（船から %.1f m・画面の 半径 %.0f px。3〜8 m・30 px いじょう の はず）" % [where, gap06, px06])
	while t < 2.5:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if t < 1.8:
			arrow_on_face += _arrow_on(p, cell)
	if arrow_on_face > 0:
		_fail("%s: おうえんの あと 1.8 びょうまでに 船の 矢印が うれしい 顔に かぶさる（%d コマ）" % [where, arrow_on_face])
	var ox: Node = cell.model.find_child("Oxygen", true, false)
	if ox == null or ox.get_child_count() != 4:
		_fail("%s: おうえんの あと さんその つぶが 4 つ ない" % where)
	if cell.tired_face and cell.tired_face.is_visible_in_tree():
		_fail("%s: おうえんの あとも FaceTired が 見える" % where)
	if cell.happy_mouth and not cell.happy_mouth.is_visible_in_tree():
		_fail("%s: おうえんの あと MouthHappy が 見えない" % where)
	if cell.rest_mouth and cell.rest_mouth.is_visible_in_tree():
		_fail("%s: おうえんの あと MouthRest も 見える（口が かさなる）" % where)
	var fw: Vector3 = -cell.model.global_transform.basis.z
	var dirv: Vector3 = lvl.path_direction_at(cell.global_position)
	var fd := Vector2(fw.x, fw.z).normalized().dot(Vector2(dirv.x, dirv.z).normalized())
	if fd < 0.7:
		_fail("%s: おうえんの あと 2.5 びょうで 前を むかない（内積 %.2f）" % [where, fd])
	# いそいで 先へ（船の そばに のこらない）
	var ahead: float = lvl.path.progress_at(cell.global_position) - lvl.path.progress_at(p.global_position)
	if ahead < 8.0 and cell.visible:
		_fail("%s: おうえんの あと 2.5 びょうで 船の %.1f m 先（8 m より 先へ いそぐ はず）" % [where, ahead])
	_info("vessel cells: おうえんの 0.6 びょう あと 顔と カメラの 内積 %.2f・船から %.1f m・画面の 半径 %.0f px、2.5 びょうで 前との 内積 %.2f・船の %.1f m 先、さんそ %d こ" % [thanks, gap06, px06, fd, ahead, ox.get_child_count() if ox else 0])
	await get_tree().process_frame


## 船の 矢印が なかまの 顔（画面の 上の 円盤）に かぶさって いれば 1
func _arrow_on(p: Node, f: Node3D) -> int:
	var cam := get_viewport().get_camera_3d()
	var ar: Node3D = p.get("arrow")
	if cam == null or ar == null or not ar.is_visible_in_tree() or not f.is_visible_in_tree() or cam.is_position_behind(f.global_position) or cam.is_position_behind(ar.global_position):
		return 0
	var fs := cam.unproject_position(f.global_position)
	var r := (cam.unproject_position(f.global_position + cam.global_transform.basis.x * 0.7) - fs).length()
	return 1 if cam.unproject_position(ar.global_position).distance_to(fs) < r + 0.06 * 720.0 else 0


## なかまの モデルの 前（-Z）と target への むきの ちがい（度。よこの 回転だけ）
func _facing_error(f: Node3D, target: Vector3) -> float:
	var fw: Vector3 = -(f.get("model") as Node3D).global_transform.basis.z
	var to := target - f.global_position
	return absf(rad_to_deg(Vector2(fw.x, fw.z).angle_to(Vector2(to.x, to.z))))


## モデルの ぜんぶの メッシュの はこ（ワールド）
func _box(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if not (mi as MeshInstance3D).is_visible_in_tree() or (mi as MeshInstance3D).mesh == null:
			continue
		var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _lowest(n: Node3D) -> float:
	return _box(n).position.y


func _floor_under(space: PhysicsDirectSpaceState3D, at: Vector3) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 4.0, at + Vector3.DOWN * 16.0, 1))
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.35:
		return NAN
	return hit["position"].y


## うごかない なかまの 中の 当たり：船は つきぬけない。まっすぐ ↑ を 6 びょう おしても、はさまった ときの もどしも
## けがも ない（さいぼうの 4 m いない で）。当たりは ゆかの レイ（1）にも てき（ピロリきん）にも 当たらない 層
## うごかない なかまの 当たりと かべの あいだの 最小（m）。船の はば 1.1 m ＋ よゆう
const FRIEND_GAP := 1.6


func _check_friend_solid() -> void:
	Game.start_stage("stomach")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var where := "friend solid stomach"
	var p = lvl.player
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	for f in get_tree().get_nodes_in_group("friend"):
		if f.move_kind != "static" or not lvl.is_ancestor_of(f):
			continue
		if f.solid == null:
			_fail("%s: %s に 中の 当たりが ない" % [where, f.global_position])
			continue
		if f.solid.collision_layer & 1:
			_fail("%s: 中の 当たりが ゆかの 層（1）に いる" % where)
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e) and e.collision_mask & Friend.SOLID_LAYER:
			_fail("%s: てき（%s）が なかまの 当たりに ぶつかる" % [where, e.kind])
	# 置き場所：中の 当たりと かべの あいだを 船（はば 1.1 m）が らくに 通れる こと。せまい（1.1 m より 少し 広い だけ）と、
	# ↑ を 押しつづけた 船が はさまって、もどしが 出る まで 6 秒ほど 止まる。船の 高さで まわり 36 方向の かべまでを はかる
	var tight := INF
	for f in get_tree().get_nodes_in_group("friend"):
		if f.move_kind != "static" or f.solid == null or not lvl.is_ancestor_of(f):
			continue
		var fy := _floor_under(space, f.global_position)
		if is_nan(fy):
			continue
		var from := Vector3(f.global_position.x, fy + 1.1, f.global_position.z)
		for k in 36:
			var d := Vector3(cos(TAU * k / 36.0), 0.0, sin(TAU * k / 36.0))
			var q := PhysicsRayQueryParameters3D.create(from, from + d * 6.0, 1)
			var hit := space.intersect_ray(q)
			if hit.is_empty() or (hit["normal"] as Vector3).y > 0.5:
				continue   # なだらかな ゆかの もり上がりは かべでは ない（船は のりこえる）
			var gap: float = from.distance_to(hit["position"]) - f.solid_radius()
			tight = minf(tight, gap)
			if gap < FRIEND_GAP:
				_fail("%s: %s の 当たりと かべの あいだが %.2f m（%.1f m いじょうの はず。船が はさまる）" % [where, f.global_position, gap, FRIEND_GAP])
				break
	_info("%s: 当たりと かべの あいだ 最小 %s" % [where, ("%.2f m" % tight) if tight < INF else "6 m いじょう"])
	var cell = null
	for f in get_tree().get_nodes_in_group("friend"):
		if f.move_kind == "static" and f.solid != null and lvl.is_ancestor_of(f):
			cell = f
	if cell == null:
		return
	await get_tree().physics_frame
	var c: Vector3 = cell.global_position
	var r: float = cell.solid_radius()
	if r <= 0.0 or r + 0.55 > cell.radius + 0.5 + 0.7 - 0.3:
		_fail("%s: 中の 当たりの 半径 %.2f m が 大きすぎる（おうえんの 当たり より 先に ぶつかる）" % [where, r])
	# 船を おける むき（5 m 手前に ゆかが あり、いけに かからない）
	var dir := Vector3.ZERO
	for k in 16:
		var a := TAU * k / 16.0
		var d := Vector3(cos(a), 0.0, sin(a))
		var ok := true
		for m in [2.0, 3.5, 5.0]:
			var at: Vector3 = c - d * m
			if is_nan(_floor_under(space, at)):
				ok = false
			for h in lvl.get_children():
				if h is HazardPool and Vector2(h.global_position.x - at.x, h.global_position.z - at.z).length() < h.radius + 1.5:
					ok = false
		if ok:
			dir = d
			break
	if dir == Vector3.ZERO:
		_fail("%s: 船を おける むきが ない" % where)
		return
	# まわりの ピロリきんは 消す（ぶつかって けがを しても さいぼうの せいでは ない。けがは さいぼうだけ を 見る）
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e):
			e.queue_free()
	await get_tree().physics_frame
	var fl := _floor_under(space, c - dir * 5.0)
	p.global_position = Vector3(c.x - dir.x * 5.0, fl + 1.1, c.z - dir.z * 5.0)
	p.velocity = Vector3.ZERO
	p.heading = dir
	p.control_enabled = true
	p.invulnerable = 0.0
	p.autopilot_target = Vector3.INF
	lvl.camera.snap_to_target()
	var hearts0: int = p.hearts
	var stuck_prev: int = p._stuck_count
	var rescued := false
	var hurt_near := [0]
	var on_hurt := func():
		if Vector2(p.global_position.x - c.x, p.global_position.z - c.z).length() < 4.0:
			hurt_near[0] += 1
	p.hurt_happened.connect(on_hurt)
	var min_d := INF
	var passed := false
	Input.action_press("move_up")
	var t := 0.0
	while t < 6.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var hd := Vector2(p.global_position.x - c.x, p.global_position.z - c.z)
		min_d = minf(min_d, hd.length())
		if (p.global_position - c).dot(dir) > 1.5:
			passed = true
		# さいぼうの そば（4 m）で もどしが はたらいたか（はなれた 先の かべで はたらくのは ほかの テストの はなし）
		if p._stuck_count != stuck_prev and hd.length() < 4.0:
			rescued = true
		stuck_prev = p._stuck_count
	Input.action_release("move_up")
	p.hurt_happened.disconnect(on_hurt)
	if rescued:
		_fail("%s: さいぼうに むかって ↑ を おしつづけたら はさまった ときの もどしが はたらいた" % where)
	if hurt_near[0] > 0:
		_fail("%s: さいぼうの そばで けがを した（%d 回）" % [where, hurt_near[0]])
	if min_d < r + 0.55 - 0.08:
		_fail("%s: 船が さいぼうの 中を とおった（まん中から %.2f m まで。当たりの 半径 %.2f m）" % [where, min_d, r])
	if not cell.is_cheered:
		_fail("%s: ぶつかる 前に おうえん に ならなかった" % where)
	_info("friend solid stomach: 当たりの 半径 %.2f m、船の まん中との きょり 最小 %.2f m、%s、ハート %d → %d" % [r, min_d, "まわりを すべって 先へ 出た" if passed else "手前で 止まった", hearts0, p.hearts])
	p.control_enabled = false
	await get_tree().process_frame


## 同じ なかまを まわる ピロリきんが かさならない：10 びょう あと、同じ まん中を まわる 生きた ピロリきんは 2 m いじょう はなれて いる
func _check_orbit_spacing() -> void:
	Game.start_stage("stomach")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	p.invulnerable = 9999.0
	p.control_enabled = false
	var t := 0.0
	while t < 10.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		p.velocity = Vector3.ZERO
	var orb: Array = []
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e) and e.alive and e.behavior == "orbit" and e._orbit_center != Vector3.INF:
			orb.append(e)
	var pairs := 0
	var closest := INF
	for i in orb.size():
		for j in range(i + 1, orb.size()):
			if orb[i]._orbit_center.distance_to(orb[j]._orbit_center) > 0.5:
				continue
			pairs += 1
			var d: float = orb[i].global_position.distance_to(orb[j].global_position)
			closest = minf(closest, d)
			if d < 2.0:
				_fail("orbit spacing stomach: 同じ なかまを まわる ピロリきんが %.2f m まで ちかい（%s と %s）" % [d, orb[i].global_position, orb[j].global_position])
	if pairs == 0:
		_fail("orbit spacing stomach: 同じ なかまを まわる 2 ひきが いない（たしかめられない）")
	_info("orbit spacing stomach: まわる ピロリきん %d ひき、同じ なかまを まわる 組 %d、いちばん 近い %.2f m" % [orb.size(), pairs, closest])


## 顔を 切りかえる GLB（FaceBefore・MouthRest・FaceTired の どれかが ある。はっけっきゅう・せっけっきゅう）を GLB を 見せる だけの
## 道具（ModelLib。撮影・pod_views・カード）で 出すと、ふだんの 顔 だけが 見える（顔が かさならない）。MouthHappy だけの GLB は そのまま 見える
func _check_glb_faces() -> void:
	var multi := 0
	for f in DirAccess.get_files_at("res://assets/models/characters/"):
		if not f.ends_with(".glb"):
			continue
		var kind := f.get_basename()
		var m := ModelLib.character(kind, 0.7)
		var before := m.find_child("FaceBefore", true, false) as Node3D
		var happy := m.find_child("MouthHappy", true, false) as Node3D
		var tired := m.find_child("FaceTired", true, false) as Node3D
		var rest := m.find_child("MouthRest", true, false) as Node3D
		var face_rest := m.find_child("FaceRest", true, false) as Node3D
		var face_hurt := m.find_child("FaceHurt", true, false) as Node3D
		if face_rest != null or face_hurt != null:
			# てきの 顔（ウイルスだいおう）：見せる だけでは いたずら顔 だけ、hurt で びっくり 顔 だけ
			multi += 1
			if face_rest == null or face_hurt == null or not face_rest.visible or face_hurt.visible:
				_fail("glb faces: %s を 見せる だけで 顔が ちがう：FaceRest %s、FaceHurt %s（いたずら顔 だけの はず）" % [
					kind, face_rest.visible if face_rest else "-", face_hurt.visible if face_hurt else "-"])
			else:
				Friend.show_face(m, false, true, true)
				if face_rest.visible or not face_hurt.visible:
					_fail("glb faces: %s を びっくり 顔に しても 顔が かさなる（FaceRest %s、FaceHurt %s）" % [kind, face_rest.visible, face_hurt.visible])
		elif before != null or tired != null or rest != null:
			multi += 1
			if (happy != null and happy.visible) or (tired != null and tired.visible) or (before != null and not before.visible) or (rest != null and not rest.visible):
				_fail("glb faces: %s を 見せる だけで 顔が ちがう：FaceBefore %s、MouthRest %s、FaceTired %s、MouthHappy %s（ふだんの 顔 だけの はず）" % [
					kind, before.visible if before else "-", rest.visible if rest else "-", tired.visible if tired else "-", happy.visible if happy else "-"])
			# うれしい 顔に 切りかえると、うれしい 顔 だけ
			Friend.show_face(m, true)
			if (happy != null and not happy.visible) or (tired != null and tired.visible) or (before != null and before.visible) or (rest != null and happy != null and rest.visible):
				_fail("glb faces: %s を うれしい 顔に しても 顔が かさなる" % kind)
		elif happy != null and not happy.visible:
			_fail("glb faces: %s の MouthHappy が かくれた（ほかの 顔の 無い GLB は そのまま 見せる）" % kind)
		m.free()
	if multi < 3:
		_fail("glb faces: 顔を 切りかえる GLB が 3 こ ない（はっけっきゅう・せっけっきゅう・ウイルスだいおう。あったのは %d こ）" % multi)
	else:
		_info("glb faces: 顔を 切りかえる GLB %d こ、ふだんの 顔だけ" % multi)


## はっけっきゅうの たいあたり：おうえんの あと てきを たたくと はねかえるが、その あいだも てきに 顔を むけた まま
## （うしろを 見せて にげる ように 見えない）。12 m いないに てきが いる あいだ、てきから 120° より 外を むく 時間が 0.4 秒 つづかない
func _check_attack_facing() -> void:
	Game.start_stage("lungs")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var where := "attack facing lungs"
	var p = lvl.player
	p.invulnerable = 9999.0
	p.control_enabled = false
	var f: Friend = null
	for n in get_tree().get_nodes_in_group("friend"):
		if n is Friend and n.kind == "wbc" and lvl.is_ancestor_of(n):
			f = n
			break
	if f == null:
		_fail("%s: はっけっきゅうが いない" % where)
		return
	f.cheer()
	var hits := 0
	var prev_cd := 0.0
	var away := 0.0
	var worst := 0.0
	var t := 0.0
	while t < 40.0 and hits < 3:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		if f._attack_cd > prev_cd + 0.5:
			hits += 1
		prev_cd = f._attack_cd
		var best: Node3D = null
		var bd := 12.0   # はねかえると だいおうの 中心から 7 m ほど はなれる
		for e in get_tree().get_nodes_in_group("enemy"):
			if e is Node3D and lvl.is_ancestor_of(e) and e.get("alive"):
				var d: float = (e as Node3D).global_position.distance_to(f.global_position)
				if d < bd:
					bd = d
					best = e
		if best == null:
			away = 0.0
			continue
		var to: Vector3 = best.global_position - f.global_position
		to.y = 0.0
		var fwd: Vector3 = f.model.global_transform.basis * Vector3(0, 0, -1)
		fwd.y = 0.0
		if to.length() < 0.1 or fwd.length() < 0.1:
			continue
		if rad_to_deg(fwd.angle_to(to)) > 120.0:
			away += dt
			worst = maxf(worst, away)
		else:
			away = 0.0
	if hits == 0:
		_fail("%s: %.0f 秒で 1 回も たたかない（たしかめられない）" % [where, t])
	elif worst > 0.4:
		_fail("%s: たたいた あと てきに うしろを 見せる（120° より 外を %.2f 秒）" % [where, worst])
	else:
		_info("%s: たたいた %d 回、てきから 120° より 外を むいた いちばん 長い 時間 %.2f 秒" % [where, hits, worst])


## ウイルスと だいおうの 大きさ：絵から 作った GLB の 大きさ（ウイルスは トゲこみ はば VIRUS_ACROSS m）と、ゲームの 当たり
## （ウイルスの CONFIG、だいおうの fit と 当たりの 球）が 記録の 数と 合う（モデルや 数を かえたら 両方 見なおす）
const VIRUS_ACROSS := 1.26     # 高さ（上下の トゲこみ）。はばは よこの トゲが 少し みじかいので 1.19
const VIRUS_WIDE := 1.19
const VIRUS_BODY_R := 0.41     # 体の 球の 半径（0.293 × 1.4）
const BOSS_TALL := 4.0
const BOSS_BODY_R_ART := 1.28  # だいおうの 体の 球の 半径（絵の 大きさ。GLB の m）
const BOSS_TOUCH_OVER := 0.35  # ハートが へる 球は 体の 球より この m まで 大きくて よい（前の わくと ふたが 出る ぶん）
const BOSS_HIT_MIN := 2.6      # おくすりが 当たる 球（前と 同じ。小さく すると ひらいた だいおうに 当てにくく なる）
func _check_virus_sizes() -> void:
	var where := "virus sizes"
	var v := ModelLib.character("virus", 0.45)
	var vb := ModelLib._aabb(v)
	v.free()
	var cfg: Dictionary = Enemy.CONFIG["virus"]
	if absf(vb.size.x - VIRUS_WIDE) > 0.03 or absf(vb.size.y - VIRUS_ACROSS) > 0.03:
		_fail("%s: ウイルスの GLB の はば %.2f・高さ %.2f m（%.2f・%.2f の はず）" % [where, vb.size.x, vb.size.y, VIRUS_WIDE, VIRUS_ACROSS])
	elif float(cfg["touch_r"]) > VIRUS_BODY_R + 0.15:
		# 船の 当たり（0.7）は 船の 形と ほぼ 同じ。touch_r が 体の 球より 0.15 m いじょう 大きいと、ハートが へる とき 体と 船の あいだが あいて 見える
		_fail("%s: ウイルスの touch_r %.2f が 大きすぎる（体の 球 %.2f m。ハートが へる とき 体が 船に ふれて 見えない）" % [where, cfg["touch_r"], VIRUS_BODY_R])
	elif float(cfg.get("hit_r", cfg["touch_r"])) < 0.8:
		_fail("%s: ウイルスに おくすりが 当たる 球 %.2f m が 前（0.8）より 小さい" % [where, cfg.get("hit_r", cfg["touch_r"])])
	else:
		_info("%s: ウイルス はば %.2f m、radius %.2f、touch_r %.2f、hit_r %.2f" % [where, vb.size.x, cfg["radius"], cfg["touch_r"], cfg.get("hit_r", -1.0)])
	var b := ModelLib.character("boss_virus", 2.4)
	ModelLib.fit(b, Boss.FIT_R)
	var bb := ModelLib._aabb(b)
	var tall := maxf(bb.size.y, bb.size.x) * b.scale.x
	var body_r := BOSS_BODY_R_ART * b.scale.x
	b.free()
	if absf(tall - BOSS_TALL) > 0.05:
		_fail("%s: だいおうの いちばん 長い 辺 %.2f m（%.2f の はず）" % [where, tall, BOSS_TALL])
	elif Boss.TOUCH_R > body_r + BOSS_TOUCH_OVER:
		_fail("%s: だいおうの ハートが へる 球 %.2f m が 体の 球 %.2f m より %.2f m いじょう 大きい（ハートが へる とき 体が 船に ふれて 見えない）" % [where, Boss.TOUCH_R, body_r, BOSS_TOUCH_OVER])
	elif Boss.HIT_R < BOSS_HIT_MIN:
		_fail("%s: だいおうに おくすりが 当たる 球 %.2f m が 前（%.2f）より 小さい" % [where, Boss.HIT_R, BOSS_HIT_MIN])
	else:
		_info("%s: だいおう いちばん 長い 辺 %.2f m、体の 球 %.2f、ハートの 球 %.2f、おくすりの 球 %.2f" % [where, tall, body_r, Boss.TOUCH_R, Boss.HIT_R])


## ウイルスの 遊び：(1) おくすりは 前と 同じ 当たり（ねらいが よこに 1.0 m ずれても 当たる。hit_r 0.8 ＋ たま 0.35。
## ハートの 球 touch_r だけ では 当たらない ずれ）。(2) 船が 10 m より 近いと 顔を 船へ 向ける（face_player。前は くるくる 回った）
func _check_virus_play() -> void:
	var where := "virus play"
	Game.start_stage("lungs")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	p.invulnerable = 9999.0
	p.control_enabled = false
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Boss:
			e.process_mode = Node.PROCESS_MODE_DISABLED
		elif e.get("kind") == "virus":
			e.take_hit(99)
	for f in get_tree().get_nodes_in_group("friend"):
		f.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().physics_frame
	# (1) 宙に とめた ウイルスを よこに ずらして うつ
	var c: Vector3 = p.global_position + Vector3(0, 6.0, -30.0)
	var hits := 0
	for k in 4:
		var v = lvl.spawn_enemy_at("virus", c)
		await get_tree().physics_frame
		v.set_physics_process(false)
		v.global_position = c
		var a: float = TAU * k / 4.0
		var dir: Vector3 = Vector3(cos(a), 0, sin(a))
		var pr = preload("res://src/player/projectile.gd").new()
		pr.direction = dir
		lvl.add_child(pr)
		pr.global_position = c - dir * 5.0 + dir.cross(Vector3.UP).normalized() * 1.0
		for i in 40:
			await get_tree().physics_frame
		if not is_instance_valid(v) or not v.alive:
			hits += 1
		elif is_instance_valid(v):
			v.take_hit(99)
		if is_instance_valid(pr):
			pr.queue_free()
		await get_tree().physics_frame
	# (2) うごく ウイルスと 6 m はなれた 船：ウイルスが 7 m より 近い あいだ、顔が 船から 60° より 外の 時間（はじめの 1 秒は ふりむく 時間）
	var inward := Vector3(0, 0, -1)
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Boss:
			inward = e.global_position - p.global_position
	inward.y = 0.0
	inward = inward.normalized()
	var v2 = lvl.spawn_enemy_at("virus", p.global_position + inward * 6.0)
	var off := 0.0
	var near := 0.0
	var t := 0.0
	while t < 6.0:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		# 船は ウイルスから 5 m に ついて いく（ウイルスは はいの ゆかの 坂を うろうろ する）
		var aw: Vector3 = p.global_position - v2.global_position
		aw.y = 0.0
		if aw.length() > 0.1:
			var np: Vector3 = v2.global_position + aw.normalized() * 5.0
			p.global_position = Vector3(np.x, p.global_position.y, np.z)
		var to: Vector3 = p.global_position - v2.global_position
		to.y = 0.0
		var fwd: Vector3 = -v2.model.global_transform.basis.z
		fwd.y = 0.0
		if t > 1.0 and to.length() < 7.0:
			near += dt
			if rad_to_deg(fwd.angle_to(to)) > 60.0:
				off += dt
	if hits < 4:
		_fail("%s: よこに 1.0 m ずれた おくすりが %d / 4 しか 当たらない（前の 当たり 0.8 m）" % [where, hits])
	elif near < 1.0:
		_fail("%s: ウイルスが 船の 7 m より 近くに いた 時間が %.2f 秒（たしかめられない）" % [where, near])
	elif off > 0.3:
		_fail("%s: 7 m より 近い ウイルスの 顔が 船から 60° より 外を むいた 時間 %.2f 秒（%.2f 秒の うち。顔を 船へ 向けて いない）" % [where, off, near])
	else:
		_info("%s: よこ 1.0 m の おくすり %d / 4、7 m より 近い %.2f 秒の うち 顔が 船から それた 時間 %.2f 秒" % [where, hits, near, off])


## だいおうの ふた（boss.gd）：GLB の Lid と Core が あり、ひらく ときは Lid が 手前下へ LID_OPEN_DEG まわって Core と びっくり 顔が 見え、
## とじると もどって Core が かくれ、いたずら顔に もどる。ひらいて いる あいだ（ふたが 9 わり いじょう）は、船が まわりを
## まわって も 体の 前を 船へ 向ける（前と 船への 向きの 角が OPEN_FACE_MAX 度 より 小さい）。ひらいた ふたは ゆかに もぐらない（LID_FLOOR_MIN）
const OPEN_FACE_MAX := 30.0
const LID_MIN_DEG := 90.0      # ふたは すくなくとも この 角 ひらく（それより 少ないと 前から コアが かくれる）
const CORE_HIDDEN_MAX := 0.2   # ひらいた とき、体の 前から 見て ふたが コアの はこを かくして よい わり
func _check_boss_lid() -> void:
	var where := "boss lid"
	if Boss.LID_OPEN_DEG < LID_MIN_DEG:
		_fail("%s: ふたの ひらく 角 %.0f° が %.0f° より 小さい" % [where, Boss.LID_OPEN_DEG, LID_MIN_DEG])
	Game.start_stage("lungs")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	p.invulnerable = 9999.0
	p.control_enabled = false
	var boss: Boss = null
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Boss and lvl.is_ancestor_of(e):
			boss = e
	if boss == null:
		_fail("%s: だいおうが いない" % where)
		return
	if boss.lid == null or boss.core == null or not boss.model.is_ancestor_of(boss.core):
		_fail("%s: GLB に Lid か Core が ない（前の まんなかの 球の まま）" % where)
		return
	for f in get_tree().get_nodes_in_group("friend"):
		f.process_mode = Node.PROCESS_MODE_DISABLED
	var face_rest := boss.model.find_child("FaceRest", true, false) as Node3D
	var face_hurt := boss.model.find_child("FaceHurt", true, false) as Node3D
	var ang := 0.0
	var t := 0.0
	var opened := 0
	var closed_ok := 0
	var worst := 0.0
	var open_frames := 0
	var bad := ""
	var was_weak := boss.weak
	var since := 0.0
	var core_hidden := -1.0
	var lid_gap := 99.0
	while t < 30.0 and opened < 2 and bad == "":
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		since += dt
		# 船は だいおうの まわり 10 m を ゆっくり まわる（23°/秒）。ちいさい ウイルスは けす
		ang += 0.4 * dt
		var bc: Vector3 = boss.global_position
		p.global_position = Vector3(bc.x + cos(ang) * 10.0, p.global_position.y, bc.z + sin(ang) * 10.0)
		p.velocity = Vector3.ZERO
		for e in get_tree().get_nodes_in_group("enemy"):
			if e != boss and e.get("alive"):
				e.take_hit(99)
		if boss.weak != was_weak:
			was_weak = boss.weak
			since = 0.0
			if not boss.weak:
				opened += 1
		var settled := since > Boss.LID_TIME + 0.1
		if settled and boss.weak:
			var rx := rad_to_deg(boss.lid.rotation.x)
			if absf(rx + Boss.LID_OPEN_DEG) > 3.0 or not boss.core.is_visible_in_tree() or (face_hurt and not face_hurt.visible) or (face_rest and face_rest.visible):
				bad = "ひらいた のに ふた %.0f°、Core %s、FaceHurt %s、FaceRest %s" % [rx, boss.core.is_visible_in_tree(), face_hurt.visible if face_hurt else "-", face_rest.visible if face_rest else "-"]
		elif settled and not boss.weak:
			var rx := rad_to_deg(boss.lid.rotation.x)
			if absf(rx) > 1.0 or boss.core.is_visible_in_tree() or (face_rest and not face_rest.visible) or (face_hurt and face_hurt.visible):
				bad = "とじた のに ふた %.0f°、Core %s、FaceRest %s、FaceHurt %s" % [rx, boss.core.is_visible_in_tree(), face_rest.visible if face_rest else "-", face_hurt.visible if face_hurt else "-"]
			else:
				closed_ok += 1
		if boss.lid_amount() > 0.02:
			lid_gap = minf(lid_gap, _lid_floor_gap(boss, lvl))
		if boss.weak and boss.lid_amount() > 0.9:
			open_frames += 1
			worst = maxf(worst, boss.front_angle_to(p.global_position))
			if boss.lid_amount() >= 1.0:
				core_hidden = maxf(core_hidden, _core_hidden_by_lid(boss))
	# おわんの ふち（ゆかが 坂で 上がる 所）：だいおうを LID_EDGE_AT に 置き、船は 坂の 上 LID_EDGE_SHIP m で だいおうを 向く。
	# ひらく 前から とじる まで ふたと ゆかの すきまを はかる（毎回 同じ 置きかた。前は 走りごとに 0.13〜0.61 m と ばらついた）
	var edge_gaps: Array[String] = []
	var edge_min := 99.0
	if bad == "":
		for at: Vector3 in LID_EDGE_AT:
			var g := await _lid_edge_gap(boss, lvl, p, at)
			edge_gaps.append("(%.0f, %.0f) %.2f m" % [at.x, at.z, g])
			edge_min = minf(edge_min, g)
		if edge_min < LID_FLOOR_MIN:
			bad = "おわんの ふちで ひらいた ふたの いちばん 下が ゆかから %.2f m（%.2f m より 上の はず。boss.gd の _lid_lift_need。%s）" % [edge_min, LID_FLOOR_MIN, "、".join(edge_gaps)]
	# やっつけた 見た目（enemy.gd の fx_center・fx_size）は モデルの はこの まん中で、体より 大きい
	var mb := ModelLib._aabb(boss.model)
	var mc: Vector3 = boss.model.global_transform * mb.get_center()
	var fx_off: float = boss.fx_center().distance_to(mc)
	if bad == "" and fx_off > 0.3:
		bad = "やっつけた 見た目の まん中が モデルの まん中から %.2f m ずれる" % fx_off
	elif bad == "" and boss.fx_size() < 1.3:
		bad = "やっつけた 見た目の 大きさ %.2f 倍（だいおうの 体の 中に おさまる）" % boss.fx_size()
	elif bad == "" and lid_gap < LID_FLOOR_MIN:
		bad = "ひらいた ふたの いちばん 下が ゆかに %.2f m もぐる（ゆかより %.2f m 上の はず。boss.gd の LID_LIFT）" % [-lid_gap, LID_FLOOR_MIN]
	elif bad == "" and core_hidden > CORE_HIDDEN_MAX:
		bad = "ひらいた ふたが 体の 前から 見て コアの はこの %.0f%% を かくす（%.0f%% まで）" % [core_hidden * 100.0, CORE_HIDDEN_MAX * 100.0]
	if bad != "":
		_fail("%s: %s" % [where, bad])
	elif opened < 2 or open_frames < 60 or closed_ok < 60:
		_fail("%s: %.0f 秒で ひらいて とじたのが %d 回（ひらいた フレーム %d、とじた フレーム %d）" % [where, t, opened, open_frames, closed_ok])
	elif worst > OPEN_FACE_MAX:
		_fail("%s: ひらいて いる あいだに 体の 前が 船から %.0f° それた（%.0f° まで）" % [where, worst, OPEN_FACE_MAX])
	else:
		_info("%s: ひらいて とじた %d 回、ひらいた あいだの 前と 船の 角 いちばん 大きくて %.1f°、ひらいた ふたが かくす コア %.0f%%、ふたと ゆかの すきま いちばん 小さくて %.2f m（おわんの ふち %s）、やっつけた 見た目 まん中の ずれ %.2f m・大きさ %.1f 倍" % [where, opened, worst, core_hidden * 100.0, lid_gap, "、".join(edge_gaps), fx_off, boss.fx_size()])


## おわんの ふちの 置き場所（だいおうの 足もと。船は おわんの まん中から 外へ LID_EDGE_SHIP m）
const LID_EDGE_AT := [Vector3(0, 0, 25.0), Vector3(0, 0, 27.3), Vector3(-18.0, 0, 18.0)]
const LID_EDGE_SHIP := 6.0
func _lid_edge_gap(boss: Boss, lvl: Node, p: Node3D, at: Vector3) -> float:
	var out := Vector3(at.x, 0.0, at.z).normalized()
	var sp := at + out * LID_EDGE_SHIP
	var by := _floor_y_at(lvl, at)
	var py := _floor_y_at(lvl, sp)
	boss.speed = 0.0
	boss.weak = false
	boss._cycle = 99.0
	boss.global_position = Vector3(at.x, by + Boss.HOVER, at.z)
	boss.velocity = Vector3.ZERO
	var g := 99.0
	var t := -1.5
	var seen_open := false
	while t < 6.0:
		# はじめの 1.5 秒は ふたを とじて 置き場所に なじませる（ひらいた まま 動かすと、うく 高さが おいつく 前に はかって しまう）
		if t >= 0.0 and boss._cycle > 50.0:
			boss._cycle = Boss.LIFT_EARLY + 0.4
		p.global_position = Vector3(sp.x, py + 1.2, sp.z)
		p.velocity = Vector3.ZERO
		p.heading = -out
		boss.global_position.x = at.x
		boss.global_position.z = at.z
		boss.velocity.x = 0.0
		boss.velocity.z = 0.0
		_kill_small_viruses(boss)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if t >= 0.0 and boss.lid_amount() > 0.02:
			g = minf(g, _lid_floor_gap(boss, lvl))
		if boss.lid_amount() >= 1.0:
			seen_open = true
		if seen_open and boss.lid_amount() <= 0.0:
			break
	return g if seen_open else -99.0


func _floor_y_at(lvl: Node, at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 40.0, at.z), Vector3(at.x, -60.0, at.z), 1)
	q.hit_back_faces = false   # へやの 天井（外から 見ると うら）を とおりぬけて ゆかへ
	q.exclude = [lvl.player.get_rid()]
	for e in get_tree().get_nodes_in_group("enemy"):
		q.exclude.append(e.get_rid())
	var hit: Dictionary = lvl.get_world_3d().direct_space_state.intersect_ray(q)
	return 0.0 if hit.is_empty() else float(hit["position"].y)


## ひらいた ふたの いちばん 下の 点と、その 真下の ゆか（レイヤー 1）の あいだ（m。マイナスは もぐって いる）
const LID_FLOOR_MIN := 0.05
var _lid_pts: Array = []
func _lid_floor_gap(boss: Boss, lvl: Node) -> float:
	if _lid_pts.is_empty():
		for mi: MeshInstance3D in boss.lid.find_children("*", "MeshInstance3D", true, false) + ([boss.lid] if boss.lid is MeshInstance3D else []):
			var pts := PackedVector3Array()
			for si in mi.mesh.get_surface_count():
				pts.append_array(mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX])
			_lid_pts.append([mi, pts])
	var low := Vector3(0, 1e9, 0)
	for pair in _lid_pts:
		if not is_instance_valid(pair[0]):
			continue
		var xf: Transform3D = pair[0].global_transform
		for v in pair[1]:
			var w: Vector3 = xf * v
			if w.y < low.y:
				low = w
	if low.y > 1e8:
		return 99.0
	var q := PhysicsRayQueryParameters3D.create(low + Vector3.UP * 6.0, low + Vector3.DOWN * 20.0, 1)
	q.exclude = [boss.get_rid(), lvl.player.get_rid()]
	var hit: Dictionary = lvl.get_world_3d().direct_space_state.intersect_ray(q)
	return 99.0 if hit.is_empty() else low.y - float(hit["position"].y)


## 体の 前（モデルの −Z）から まっすぐ 見た とき、Lid の はこが Core の はこを かくす わり（0〜1）
func _core_hidden_by_lid(boss: Boss) -> float:
	var fw: Vector3 = -boss.model.global_transform.basis.z.normalized()
	var right := fw.cross(Vector3.UP).normalized()
	var up := right.cross(fw).normalized()
	var rc := _front_rect(boss.core, right, up)
	var rl := _front_rect(boss.lid, right, up)
	if rc.get_area() <= 0.0:
		return 1.0
	return rc.intersection(rl).get_area() / rc.get_area()


func _front_rect(n: Node3D, right: Vector3, up: Vector3) -> Rect2:
	var r := Rect2()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var b := m.get_aabb()
		for i in 8:
			var c: Vector3 = m.global_transform * (b.position + b.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1))
			var q := Vector2(c.dot(right), c.dot(up))
			if first:
				r = Rect2(q, Vector2.ZERO)
				first = false
			else:
				r = r.expand(q)
	return r


## 船の 矢印（player.gd）は 子どもが 見る 所に かぶさらない：
## (1) 行き先が はっけっきゅうで、船の ARROW_TEST_D m まえで だいおうが ひらいて いる → 矢印は ふたと コアから よこへ どく（出て いる）
## (2) 行き先が だいおうの とき（はっけっきゅうを おうえんした あと）→ 矢印は 出ない（boss.gd の holds_arrow）
## (3) 船の ARROW_TEST_D m まえに とまった かぜウイルス → 矢印は 体と 顔から よこへ どく
const ARROW_TEST_D := 8.0
const KNOCK_MAX := 1.0
func _check_boss_arrow() -> void:
	var where := "boss arrow"
	Game.start_stage("lungs")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	p.invulnerable = 9999.0
	p.control_enabled = false
	var boss: Boss = null
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Boss and lvl.is_ancestor_of(e):
			boss = e
	if boss == null or boss.core == null:
		_fail("%s: だいおうか コアが いない" % where)
		return
	for f in get_tree().get_nodes_in_group("friend"):
		f.process_mode = Node.PROCESS_MODE_DISABLED
	boss.speed = 0.0
	boss._spawn_t = 9999.0
	var dir: Vector3 = p.global_position - boss.global_position
	dir.y = 0.0
	dir = dir.normalized()
	var res := []
	for k in 2:
		if k == 1:
			for m in lvl.missions:
				if m.type == "cheer":
					m.done = true
		var spot: Vector3 = boss.global_position + dir * ARROW_TEST_D
		var n := 0
		var shown := 0
		var on := 0
		boss._cycle = minf(boss._cycle, 0.05) if not boss.weak else boss._cycle
		var t := 0.0
		while t < 6.0 and n < 90:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			_kill_small_viruses(boss)
			p.global_position = Vector3(spot.x, p.global_position.y, spot.z)
			p.velocity = Vector3.ZERO
			p.heading = -dir
			if t < 0.2:
				lvl.camera.snap_to_target()
			await get_tree().process_frame
			if not boss.weak or boss.lid_amount() < 0.9:
				continue
			n += 1
			if p.arrow.is_visible_in_tree():
				shown += 1
				on += _arrow_over(p, boss.core.global_position, 0.44 * boss.model.scale.x)
		res.append([n, shown, on])
	# (3) かぜウイルス：船の よこ むき（だいおうが 画面に 入らない 向き）の まえに とめる
	var side: Vector3 = dir.cross(Vector3.UP).normalized()
	var ship: Vector3 = p.global_position
	var v = lvl.spawn_enemy_at("virus", ship + side * ARROW_TEST_D)
	for m in lvl.missions:
		if m.type == "cheer":
			m.done = false
	var vn := 0
	var vshown := 0
	var von := 0
	for i in 120:
		await get_tree().physics_frame
		if i == 30:
			v.set_physics_process(false)
		p.global_position = Vector3(ship.x, p.global_position.y, ship.z)
		p.velocity = Vector3.ZERO
		p.heading = side
		if i == 30:
			lvl.camera.snap_to_target()
		await get_tree().process_frame
		if i < 40 or not is_instance_valid(v):
			continue
		vn += 1
		if p.arrow.is_visible_in_tree():
			vshown += 1
			von += _arrow_over(p, v.fx_center(), 0.45)
	if is_instance_valid(v):
		v.take_hit(99)
	# (4) おくすりの はねかえり（boss.gd の KNOCK）：ひらいた だいおうに 1 発 当てて 1 秒。下がる きょりが KNOCK_MAX m まで
	#     （前は 1 発 約 3 m 下がり、はいの 坂を 上って 画面の 上から 出た）
	if not boss.weak:
		boss._cycle = 0.01
	for i in 30:
		if boss.weak and boss._cycle > 1.5:
			break
		await get_tree().physics_frame
	var bx: Vector3 = boss.global_position
	boss.take_hit(1, bx + dir * 6.0)
	for i in 60:
		await get_tree().physics_frame
	var pushed: Vector3 = boss.global_position - bx
	pushed.y = 0.0
	var a: Array = res[0]
	var b: Array = res[1]
	if a[0] < 30 or b[0] < 30 or vn < 30:
		_fail("%s: しらべた コマが たりない（ひらいた だいおう %d・%d、ウイルス %d）" % [where, a[0], b[0], vn])
	elif a[2] > 0:
		_fail("%s: 行き先が はっけっきゅうの とき、矢印が ひらいた だいおうの コアに かぶさる（%d / %d コマ）" % [where, a[2], a[0]])
	elif a[1] < a[0] / 2:
		_fail("%s: 行き先が はっけっきゅうの とき、矢印が ほとんど 出ない（%d / %d コマ。かくすのでは なく よこへ どける）" % [where, a[1], a[0]])
	elif b[1] > 0:
		_fail("%s: 行き先が だいおうで、%.0f m まえに 見えて いるのに 矢印が 出る（%d / %d コマ。ふたと コアに かぶさる）" % [where, ARROW_TEST_D, b[1], b[0]])
	elif von > 0:
		_fail("%s: 矢印が %.0f m まえの かぜウイルスに かぶさる（%d / %d コマ）" % [where, ARROW_TEST_D, von, vn])
	elif pushed.length() > KNOCK_MAX:
		_fail("%s: おくすり 1 発で だいおうが %.2f m 下がる（%.2f m まで）" % [where, pushed.length(), KNOCK_MAX])
	elif vshown < vn / 2:
		_fail("%s: まえに かぜウイルスが いると 矢印が ほとんど 出ない（%d / %d コマ）" % [where, vshown, vn])
	else:
		_info("%s: ひらいた だいおう（行き先 はっけっきゅう）矢印 %d / %d コマ・コアに かぶさる 0、行き先 だいおう 矢印 0 / %d、かぜウイルス 矢印 %d / %d・かぶさる 0、おくすり 1 発で 下がる %.2f m" % [where, a[1], a[0], b[0], vshown, vn, pushed.length()])


## 矢印と だいおう ぜんぶ（体・トゲ・王冠・ふた）：行き先が はっけっきゅうの とき、船の まえ ARROW_CLEAR_D m（正面と 60° よこ）、
## ふたが ひらいた ときと とじた とき、だいおうが 画面に いる コマで、だいおうの メッシュの 点が 画面に うつる 所が 矢じるしの 円
## （ARROW_HALF）に 1 つも 入らない。矢印は となりの コマから ARROW_JUMP_MAX px より 大きく とばない（左右に いったり きたり しない）。
## よけた 矢印は HUD の 札（ミッション・ピコの ふきだし）の 下に もぐらない（札は はんとうめいで、下の 矢印が 見えない）
## 前の しらべは コアだけ 見て いて、矢印が よこの トゲや 王冠の 上に のって いた
const ARROW_CLEAR_D := [6.0, 8.0, 14.0]
const ARROW_JUMP_MAX := 24.0
func _check_boss_arrow_clear() -> void:
	var where := "boss arrow clear"
	Game.start_stage("lungs")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	p.invulnerable = 9999.0
	p.control_enabled = false
	# ミッションの わくは ひらいた まま（たたむと 小さく なり、まわる ポーズで 矢印が 札を よけて うつる ところが なくなる。
	# この しらべは ひらいた わくで 矢印の うつりかたを 見る）
	Game.hud.open_missions(1.0e6)
	var boss: Boss = null
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Boss and lvl.is_ancestor_of(e):
			boss = e
	if boss == null:
		_fail("%s: だいおうが いない" % where)
		return
	for f in get_tree().get_nodes_in_group("friend"):
		f.process_mode = Node.PROCESS_MODE_DISABLED
	boss.speed = 0.0
	boss._spawn_t = 9999.0
	# メッシュの 点（モデルの 中の 位置）を 1 回 あつめる
	var meshes: Array = []
	for mi: MeshInstance3D in boss.model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var pts := PackedVector3Array()
		for si in mi.mesh.get_surface_count():
			pts.append_array(mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX])
		meshes.append([mi, pts])
	var base: Vector3 = p.global_position - boss.global_position
	base.y = 0.0
	base = base.normalized()
	var frames := 0
	var shown := 0
	var over := 0
	var worst_jump := 0.0
	var under_hud := 0
	var dodged := 0
	var jump_at := ""
	var hud_at := ""
	var bad := ""
	# ポーズ：[ひらいた, 角, きょり, 船の 向きの ずれ（度。＋で だいおうが 画面の 右へ）, だいおうの 置き場所（null は もとの 所）]
	var home: Vector3 = boss.global_position
	var poses: Array = []
	for weak in [true, false]:
		for ang in [0.0, 60.0]:
			for d in ARROW_CLEAR_D:
				poses.append([weak, ang, d, 0.0, null])
	# だいおうが 画面の 右（ミッションの 札の 下）に うつる：いちばん 近い よけ先が 札に かかる
	for weak in [true, false]:
		for d in [6.0, 8.0]:
			poses.append([weak, 0.0, d, ARROW_RIGHT_YAW, null])
	# おわんの ふち（だいおうが 坂の 上で ゆれる。前は ここで 矢印が 169 px とんだ）
	for weak in [true, false]:
		for ang in [0.0, 60.0]:
			poses.append([weak, ang, 8.0, 0.0, ARROW_EDGE_AT])
	# だいおうが 画面の 左：いちばん 近い よけ先（右）が ミッションの 札の 下（HUD を 見ないと そこへ 出る）
	for yo in ARROW_LEFT_YAWS:
		poses.append([true, 0.0, 4.0, yo, null])
	# 船が ゆっくり まわって、だいおうの はこが 矢印に かかる・はなれる（よけはじめ・よけおわりで 矢印を かくす。player.gd の
	# BOX_SWITCH_HIDE。かくさないと 1 コマで とぶ）。5 つめは まわる はやさ（度/コマ）
	poses.append([false, 0.0, 6.0, -ARROW_SWEEP_DEG, null, ARROW_SWEEP_DEG * 2.0 / 120.0])
	poses.append([true, 0.0, 6.0, ARROW_SWEEP_DEG, null, -ARROW_SWEEP_DEG * 2.0 / 120.0])
	var right_x := 0.0
	var sweep_hidden := 0
	for pose in poses:
		var weak: bool = pose[0]
		var ang: float = pose[1]
		var d: float = pose[2]
		var at: Vector3 = home if pose[4] == null else pose[4]
		var turn: float = pose[5] if pose.size() > 5 else 0.0
		if pose[4] != null:
			at.y = _floor_y_at(lvl, at) + Boss.HOVER
		boss.global_position = at
		boss.velocity = Vector3.ZERO
		boss.weak = weak
		boss._cycle = 99.0
		# おわんの ふちでは 船は おわんの まん中がわ（坂の 下）から 見上げる
		var dir: Vector3 = (base if pose[4] == null else -base).rotated(Vector3.UP, deg_to_rad(ang))
		var spot: Vector3 = at + dir * d
		var py: float = p.global_position.y if pose[4] == null else _floor_y_at(lvl, spot) + 1.2
		var last := Vector2.INF
		# まいかい 同じ ように：だいおうの ゆれの 位相・向き、矢印の おぼえた よけ先を そろえる（前は 走るたびに ゆれが ちがい、
		# 17 回に 1 回 とびを 見つけた）
		boss._bob = 0.0
		boss.model.rotation.y = HoverBody.yaw_for(dir)
		p._box_side.clear()
		p._box_tick.clear()
		p._box_hide = 0.0
		var n_frames := 50 if turn == 0.0 else 140
		for i in n_frames:
			await get_tree().physics_frame
			_kill_small_viruses(boss)
			p.global_position = Vector3(spot.x, py if i < 2 else p.global_position.y, spot.z)
			p.velocity = Vector3.ZERO
			p.heading = (-dir).rotated(Vector3.UP, deg_to_rad(pose[3] + turn * maxf(i - 20, 0)))
			boss.global_position.x = at.x
			boss.global_position.z = at.z
			if i == 2:
				lvl.camera.snap_to_target()
			await get_tree().process_frame
			if i < 20:
				continue
			var cam := get_viewport().get_camera_3d()
			var vs := get_viewport().get_visible_rect().size
			if cam == null or cam.is_position_behind(boss.global_position):
				continue
			if not get_viewport().get_visible_rect().has_point(cam.unproject_position(boss.global_position)):
				continue
			frames += 1
			if pose[3] > 0.0 and turn == 0.0:
				right_x = maxf(right_x, cam.unproject_position(boss.global_position).x)
			if turn != 0.0 and p._box_hide > 0.0 and not p.arrow.is_visible_in_tree():
				sweep_hidden += 1
			if not p.arrow.is_visible_in_tree():
				last = Vector2.INF
				continue
			shown += 1
			var ac := cam.unproject_position(p.arrow.global_position)
			if last != Vector2.INF:
				if ac.distance_to(last) > worst_jump:
					worst_jump = ac.distance_to(last)
					jump_at = "%s・%.0f m・%.0f°%s" % ["ひらいた" if weak else "とじた", d, ang, "・ふち" if pose[4] != null else ("・右" if pose[3] != 0.0 else "")]
			last = ac
			var rr: float = p.ARROW_HALF * vs.y
			# よけた 矢印が 札の 下（札の 四角に 矢じるしの 円が かかる）。よけて いない コマ（ピコの ふきだしが 船の 上の
			# ふだんの 矢印に かかる など）は この しらべの 外
			if p.arrow_dodged:
				dodged += 1
				for key in ["missions", "pico", "guide", "pocket"]:
					var hr: Rect2 = Game.hud.hud_rects().get(key, Rect2())
					if hr.size.x > 0.0 and hr.grow(rr * 0.5).has_point(ac):
						under_hud += 1
						if hud_at == "":
							hud_at = "%s・%.0f m・%.0f°・%s" % ["ひらいた" if weak else "とじた", d, ang, key]
						break
			var hit := false
			for pair in meshes:
				var mi: MeshInstance3D = pair[0]
				if not mi.is_visible_in_tree():
					continue
				var xf: Transform3D = mi.global_transform
				var pts: PackedVector3Array = pair[1]
				for k in range(0, pts.size(), 2):
					if cam.unproject_position(xf * pts[k]).distance_to(ac) < rr:
						hit = true
						break
				if hit:
					break
			if hit:
				over += 1
				if bad == "":
					bad = "%s・%.0f m・%.0f°" % ["ひらいた" if weak else "とじた", d, ang]
	if frames < 200:
		_fail("%s: しらべた コマが たりない（%d）" % [where, frames])
	elif over > 0:
		_fail("%s: 行き先が はっけっきゅうの とき、矢印が だいおう（体・トゲ・王冠・ふた）に かさなる（%d / %d コマ。はじめは %s）" % [where, over, shown, bad])
	elif shown < frames / 2:
		_fail("%s: 矢印が ほとんど 出ない（%d / %d コマ。かくすのでは なく よこへ どける）" % [where, shown, frames])
	elif worst_jump > ARROW_JUMP_MAX:
		_fail("%s: 矢印が となりの コマから %.0f px とぶ（%.0f px まで。左右に いったり きたり する。%s）" % [where, worst_jump, ARROW_JUMP_MAX, jump_at])
	elif under_hud > 0:
		_fail("%s: よけた 矢印が HUD の 札（ミッション・ピコ）の 下に もぐる（%d / %d コマ。はじめは %s）" % [where, under_hud, dodged, hud_at])
	elif right_x < ARROW_RIGHT_MIN_X:
		_fail("%s: 右に よせた ポーズで だいおうが 画面の x %.0f px（%.0f px より 右の はず。ARROW_RIGHT_YAW）" % [where, right_x, ARROW_RIGHT_MIN_X])
	elif dodged < shown / 2:
		_fail("%s: よけた コマが すくない（%d / %d。しらべが きいて いない）" % [where, dodged, shown])
	elif sweep_hidden < ARROW_SWEEP_HIDE_MIN:
		_fail("%s: 船が まわって だいおうが 矢印に かかる・はなれる とき、矢印を かくした コマ %d（%d いじょうの はず。player.gd の BOX_SWITCH_HIDE）" % [where, sweep_hidden, ARROW_SWEEP_HIDE_MIN])
	else:
		_info("%s: だいおうが 画面に いる %d コマ（%s m、正面と 60°、ひらいた・とじた ＋ 画面の 右 %.0f px・おわんの ふち）で 矢印 %d コマ（よけた %d）、だいおうに かさなる 0、HUD の 札の 下 0、となりの コマからの とび いちばん 大きくて %.0f px（%s）、まわる ときに かくした %d コマ" % [where, frames, ARROW_CLEAR_D, right_x, shown, dodged, worst_jump, jump_at, sweep_hidden])


## 画面の 右に だいおうを うつす 船の 向きの ずれ（度）と、そのとき だいおうの まん中が 来る はずの x（1280 px の 画面）
const ARROW_RIGHT_YAW := 36.0
const ARROW_RIGHT_MIN_X := 820.0
const ARROW_EDGE_AT := Vector3(0, 0, 27.3)
## だいおうを 画面の 左に うつす 船の 向きの ずれ（度。4 m）と、まわる ポーズの はば（±度）・かくす コマの 下限
const ARROW_LEFT_YAWS := [-16.0, -24.0]
const ARROW_SWEEP_DEG := 40.0
const ARROW_SWEEP_HIDE_MIN := 14


## だいおう戦の 数（boss.gd の HP・SHOT_DMG・RAM_DMG。決めかたは 記録 W2_01_boss_virus 15 章の 表）：
## (1) おくすり だけで たおすには BOSS_SHOTS_MIN〜BOSS_SHOTS_MAX 発（少ないと おうえん しなくても すぐ たおせて、はっけっきゅうと
##     たたかう 学びに ならない。多いと おうえん しない 子が いつまでも たおせない）
## (2) はっけっきゅうの たいあたり 1 回は おくすり BOSS_RAM_MIN 発 いじょう。ふたが とじて いても きく
## (3) おくすりは とじた ふたには きかない
## (4) おくすりの たま 1 つは、だいおうの 2 つの 球（ハートの 球と おくすりの 球）に 同じ コマで 入っても 1 発 だけ（projectile.gd の 守り）
## (5) ひらいた コアの 材質：だいだい（色相 BOSS_CORE_HUE）、光は よわめ、きりを うけない（はいの きりで うすい はだ色に ならない）
const BOSS_SHOTS_MIN := 70
const BOSS_SHOTS_MAX := 84
const BOSS_RAM_MIN := 2
const BOSS_HELP_MAX := 45.0    # たすけが 来る までの たたかいの 時間は これ まで（秒）
const BOSS_HELP_MOVE := 4.0    # たすけの はっけっきゅうが 2 秒で 船へ 近づく きょり（m）
const BOSS_CORE_HUE := Vector2(10.0, 35.0)
const BOSS_SHRINK_FRAME_MAX := 0.01   # ちいさく なる とき 1 コマの 大きさの かわり（わり）
func _check_boss_fight() -> void:
	var where := "boss fight"
	var shots := ceili(float(Boss.HP) / float(Boss.SHOT_DMG))
	var ram_worth := float(Boss.RAM_DMG) / float(Boss.SHOT_DMG)
	if shots < BOSS_SHOTS_MIN or shots > BOSS_SHOTS_MAX:
		_fail("%s: おくすり だけで たおすのに %d 発（%d〜%d 発の はず。HP %d、1 発 %d）" % [where, shots, BOSS_SHOTS_MIN, BOSS_SHOTS_MAX, Boss.HP, Boss.SHOT_DMG])
		return
	if ram_worth < BOSS_RAM_MIN:
		_fail("%s: はっけっきゅうの たいあたり 1 回が おくすり %.1f 発 ぶん（%d 発 いじょうの はず）" % [where, ram_worth, BOSS_RAM_MIN])
		return
	Game.start_stage("lungs")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	p.invulnerable = 9999.0
	p.control_enabled = false
	var boss: Boss = null
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Boss and lvl.is_ancestor_of(e):
			boss = e
	if boss == null or boss.core == null:
		_fail("%s: だいおうか コアが いない" % where)
		return
	for f in get_tree().get_nodes_in_group("friend"):
		f.process_mode = Node.PROCESS_MODE_DISABLED
	boss.speed = 0.0
	boss._spawn_t = 9999.0
	_kill_small_viruses(boss)
	# (2)(3) とじた だいおう
	boss.weak = false
	boss._cycle = 99.0
	await get_tree().physics_frame
	var hp0 := boss.hp
	boss.take_hit(1, boss.global_position + Vector3(0, 0, 5))
	var after_shot := boss.hp
	boss.take_ram(boss.global_position + Vector3(0, 0, 3))
	var after_ram := boss.hp
	# (4) ひらいた だいおうの まん中へ たまを 1 つ（2 つの 球の 中で 生まれる）
	boss.weak = true
	boss.targetable = true
	await get_tree().physics_frame
	var hp1 := boss.hp
	var pr = preload("res://src/player/projectile.gd").new()
	pr.direction = Vector3.FORWARD
	lvl.add_child(pr)
	pr.global_position = boss.global_position + Vector3(0, 0, 0.5)
	for i in 10:
		await get_tree().physics_frame
	var by_shot := hp1 - boss.hp
	# (5) コアの 材質
	var mat: StandardMaterial3D = null
	for mi: MeshInstance3D in boss.core.find_children("*", "MeshInstance3D", true, false) + ([boss.core] if boss.core is MeshInstance3D else []):
		if mi.mesh != null:
			mat = mi.get_active_material(0) as StandardMaterial3D
	var hue := mat.albedo_color.h * 360.0 if mat else -1.0
	# (6) 本物の だいおうの たいりょく（_ready が 入れた 数）と、本物の はっけっきゅう 1 つの たいあたり（friend.gd の _attack_step →
	#     boss.gd の take_ram）。前の しらべは 定数と take_ram() だけ 見て いて、friend.gd が take_ram を よばなく なっても 通った
	var live_shots := ceili(float(boss.max_hp) / float(maxi(boss.shot_dmg, 1)))
	var wbcs: Array = []
	for f in get_tree().get_nodes_in_group("friend"):
		if f.get("kind") == "wbc" and lvl.is_ancestor_of(f):
			wbcs.append(f)
	var by_wbc := -1
	var ram_seen := 0
	if wbcs.size() >= 2:
		_kill_small_viruses(boss)
		boss.weak = false
		boss.targetable = false
		boss._cycle = 99.0
		var w0: Node3D = wbcs[0]
		w0.process_mode = Node.PROCESS_MODE_INHERIT
		w0.cheer()
		var hp2 := boss.hp
		var ram0: int = boss.took["ram"]
		for i in 40:
			w0.global_position = boss.global_position + Vector3(2.6, -1.0, 0.0)
			await get_tree().physics_frame
			if boss.hp != hp2:
				break
		by_wbc = hp2 - boss.hp
		ram_seen = boss.took["ram"] - ram0
		w0.process_mode = Node.PROCESS_MODE_DISABLED
	# (7) たすけ：たたかいが HELP_AFTER 秒 すぎて おうえんが たりない とき、まだの はっけっきゅうは 船へ 来る（boss.gd の wants_help・friend.gd の _help_step）。
	#     たたかいの 時間は 本物の _help_step で 数える（船は だいおうから 10 m。前は テストが fight_t を 入れて いて、数えなくても 通った）。
	#     (a) おうえん しない 子：HELP_AFTER 秒で 来る。(b) ゆっくり おうえん して いる 子（30 秒で 2 つめ）：さいごの おうえんから
	#     HELP_QUIET 秒 まで 来ない（3 つめを じぶんで さがせる）
	var help_at := -1.0
	var help_slow := -1.0
	var help_moved := -1.0
	if wbcs.size() >= 3:
		var ship := boss.global_position + Vector3(0, 0, 10.0)
		p.global_position = Vector3(ship.x, p.global_position.y, ship.z)
		var step := 1.0 / 60.0
		for run in 2:
			boss.fight_t = 0.0
			boss.since_cheer = 0.0
			boss._help = false
			boss._help_check = 0.0
			var tt := 0.0
			while tt < 70.0:
				if run == 1 and tt <= 30.0 and tt + step > 30.0:
					wbcs[2].cheer()
				boss._help_step(step, p)
				tt += step
				if boss.wants_help():
					if run == 0:
						help_at = tt
					else:
						help_slow = tt
					break
		var w1: Node3D = wbcs[1]
		w1.global_position = Vector3(ship.x + 14.0, w1.global_position.y, ship.z)
		w1.process_mode = Node.PROCESS_MODE_INHERIT
		var d0 := Vector2(w1.global_position.x - p.global_position.x, w1.global_position.z - p.global_position.z).length()
		for i in 120:
			p.global_position = Vector3(ship.x, p.global_position.y, ship.z)
			await get_tree().physics_frame
		help_moved = d0 - Vector2(w1.global_position.x - p.global_position.x, w1.global_position.z - p.global_position.z).length()
		w1.process_mode = Node.PROCESS_MODE_DISABLED
	# (8) よわって いく ようす：たいりょくが 4 ぶんの 3 を 下まわると 体が SHRINK_STEP ちいさく なり、ハートの 球も 合わせる。
	#     ふたが ひらいて いても 1 コマで とばない（SHRINK_TIME 秒で）。ひとことは ほかの 文が 出て いても まって から 言う
	boss.weak = true
	boss._cycle = 99.0
	for i in 30:
		await get_tree().physics_frame
	var sc0: float = boss.model.scale.x
	boss._flash = 0.0
	# はじめの ヒント（場面の はじめから 数えて 出る。たたかいの なかばには もう 出おわって いる）は ここでは 出さない
	lvl._hints.clear()
	Game.hud._msg_hold = 0.0
	Game.say("テスト の ひとこと", 1.5)
	var said: Array = []
	var on_said := func(t: String): said.append(t)
	Game.said.connect(on_said)
	while boss.alive and float(boss.hp) >= float(boss.max_hp) * 0.75:
		boss.take_ram(boss.global_position + Vector3(0, 0, 3))
	var step_max := 0.0
	var prev_sc: float = sc0
	for i in 300:
		await get_tree().physics_frame
		boss._flash = 0.0
		step_max = maxf(step_max, absf(boss.model.scale.x - prev_sc) / sc0)
		prev_sc = boss.model.scale.x
	Game.said.disconnect(on_said)
	var shrink := 1.0 - boss.model.scale.x / sc0
	var stage_said := said.has(Boss.STAGE_LINES[0])
	boss.weak = false
	if live_shots < BOSS_SHOTS_MIN or live_shots > BOSS_SHOTS_MAX:
		_fail("%s: 本物の だいおうの たいりょく %d（おくすり だけで %d 発。%d〜%d 発の はず）" % [where, boss.max_hp, live_shots, BOSS_SHOTS_MIN, BOSS_SHOTS_MAX])
	elif by_wbc != Boss.RAM_DMG or ram_seen <= 0:
		_fail("%s: おうえんした はっけっきゅうが とじた だいおうに たいあたりして へった 数 %d（%d の はず）、take_ram の 数 %d" % [where, by_wbc, Boss.RAM_DMG, ram_seen])
	elif Boss.HELP_AFTER > BOSS_HELP_MAX or help_at < 0.0 or help_at > Boss.HELP_AFTER + 1.0 or help_moved < BOSS_HELP_MOVE:
		_fail("%s: たすけ：おうえん しない 子に %.1f 秒で 来た（たたかいの 時間で %.0f 秒の はず。%.0f 秒 まで。-1 は 来ない）、まだの はっけっきゅうが 2 秒で 船へ %.1f m（%.0f m いじょう 来る はず）" % [where, help_at, Boss.HELP_AFTER, BOSS_HELP_MAX, help_moved, BOSS_HELP_MOVE])
	elif help_slow < 30.0 + Boss.HELP_QUIET - 1.0:
		_fail("%s: たすけ：30 秒で 2 つめを おうえんした 子に %.1f 秒で 来た（さいごの おうえんから %.0f 秒 まで 来ない はず。3 つめを とる）" % [where, help_slow, Boss.HELP_QUIET])
	elif absf(shrink - Boss.SHRINK_STEP) > 0.01 or Boss.SHRINK_STEP < 0.05:
		_fail("%s: たいりょくが 4 ぶんの 3 を 下まわって 体が %.0f%% ちいさく なった（%.0f%% の はず。5%% いじょう）" % [where, shrink * 100.0, Boss.SHRINK_STEP * 100.0])
	elif step_max > BOSS_SHRINK_FRAME_MAX:
		_fail("%s: ふたが ひらいた まま ちいさく なる とき 1 コマで %.1f%%（%.1f%% まで。boss.gd の SHRINK_TIME）" % [where, step_max * 100.0, BOSS_SHRINK_FRAME_MAX * 100.0])
	elif not stage_said:
		_fail("%s: ほかの 文が 出て いる ときに ちいさく なって、「だいおうが ちいさく なった」が 出なかった（まって から 言う はず）。出た 文 %s" % [where, said])
	elif after_shot != hp0:
		_fail("%s: とじた だいおうに おくすりが きいた（%d → %d）" % [where, hp0, after_shot])
	elif after_shot - after_ram != Boss.RAM_DMG:
		_fail("%s: とじた だいおうへの たいあたりで へった 数 %d（%d の はず。たいあたりは とじて いても きく）" % [where, after_shot - after_ram, Boss.RAM_DMG])
	elif by_shot != Boss.SHOT_DMG:
		_fail("%s: たま 1 つで へった 数 %d（%d の はず。2 つの 球に 入っても 1 発）" % [where, by_shot, Boss.SHOT_DMG])
	elif mat == null or not mat.disable_fog or hue < BOSS_CORE_HUE.x or hue > BOSS_CORE_HUE.y or mat.emission_energy_multiplier > 0.5:
		_fail("%s: コアの 材質（色相 %.0f°、光 %.2f、きりを うけない %s）。色相 %.0f〜%.0f°、光 0.5 まで、きりを うけない はず" % [where, hue, mat.emission_energy_multiplier if mat else -1.0, mat.disable_fog if mat else "-", BOSS_CORE_HUE.x, BOSS_CORE_HUE.y])
	else:
		_info("%s: おくすり だけで %d 発（本物の だいおう %d）、たいあたり 1 回 ＝ おくすり %.0f 発（とじて いても きく。本物の はっけっきゅうで %d へる）、とじた ふたに おくすり 0、たま 1 つで %d、たすけ %.1f 秒（30 秒で おうえんした 子は %.1f 秒）・はっけっきゅう 2 秒で %.1f m 船へ、4 ぶんの 1 へって %.0f%% ちいさく（1 コマ %.1f%% まで）・ひとこと まって 出た、コア 色相 %.0f°・光 %.2f・きり なし" % [where, shots, live_shots, ram_worth, by_wbc, by_shot, help_at, help_slow, help_moved, shrink * 100.0, step_max * 100.0, hue, mat.emission_energy_multiplier])


## だいおうに とどくか（本物の 入力・本物の たま）：
## (1) おわんの ふちの だいおう（坂の 上。うき上がった ひらいた ふた）を 坂の 下 BOSS_SHOT_D m から ねらう：_shoot() を 20 回、
##     BOSS_SHOT_HITS 発 いじょう 当たる（player.gd の shot_dir。たまは ねらった 球へ 上げ下げ。前は 平らに とんで 0 / 20）
## (2) 3 だん よわった（いちばん ちいさい）ひらいた だいおうへ ↑ で 3 秒 つっこむと ハートが へる（体の 当たりも ちいさく なる。
##     前は 体の 球が 大きい まま、船が ちいさい ハートの 球に とどかず、ふれた まま 4 秒 へらなかった）
## (3)「いまだ！ まんなかを ねらえ！」は だいおうが 画面に いる ときだけ（25 m 先・船の うしろ 12 m では 言わない。画面の まん中 8 m では 言う）
const BOSS_SHOT_AT := Vector3(0, 0, 25.0)
const BOSS_SHOT_D := 6.0
const BOSS_SHOT_HITS := 18
const BOSS_SHIP_HIT_R := 0.7    # 船の ハートの 球（player.gd の Hitbox）
const AIM_LINE := "いまだ！ まんなかを ねらえ！"
func _check_boss_reach() -> void:
	var where := "boss reach"
	Game.start_stage("lungs")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	p.invulnerable = 9999.0
	p.control_enabled = false
	var boss: Boss = null
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Boss and lvl.is_ancestor_of(e):
			boss = e
	if boss == null:
		_fail("%s: だいおうが いない" % where)
		return
	for f in get_tree().get_nodes_in_group("friend"):
		f.process_mode = Node.PROCESS_MODE_DISABLED
	boss.speed = 0.0
	boss._spawn_t = 9999.0
	# (1)
	var at := BOSS_SHOT_AT
	var inward := -Vector3(at.x, 0.0, at.z).normalized()
	var sp := at + inward * BOSS_SHOT_D
	var py := _floor_y_at(lvl, sp) + 1.2
	boss.global_position = Vector3(at.x, _floor_y_at(lvl, at) + Boss.HOVER, at.z)
	boss.velocity = Vector3.ZERO
	boss.weak = false
	boss._cycle = Boss.LIFT_EARLY + 0.4
	var fired := 0
	var shot0: int = boss.took["shot"]
	var dy := 0.0
	var tt := 0.0
	var next := 0.0
	while tt < 9.0:
		if boss.weak:
			boss._cycle = 99.0
		boss.hp = maxi(boss.hp, boss.max_hp / 2)
		p.global_position = Vector3(sp.x, py if tt < 0.05 else p.global_position.y, sp.z)
		p.velocity = Vector3.ZERO
		p.heading = -inward
		boss.global_position.x = at.x
		boss.global_position.z = at.z
		boss.velocity.x = 0.0
		boss.velocity.z = 0.0
		_kill_small_viruses(boss)
		# ひらいて 1 秒 たって から 0.25 秒ごとに 1 発
		if boss.weak and boss.lid_amount() >= 1.0 and fired < 20:
			if next <= 0.0:
				next = tt + 1.0
			elif tt >= next:
				p.shot_timer = 0.0
				p._shoot()
				fired += 1
				next += 0.25
				dy = maxf(dy, boss.global_position.y - p.global_position.y)
		await get_tree().physics_frame
		tt += get_physics_process_delta_time()
		if fired >= 20 and tt > next + 1.0:
			break
	var hits: int = boss.took["shot"] - shot0
	# (2)
	boss.weak = false
	boss._cycle = 99.0
	boss.hp = int(ceil(boss.max_hp * 0.25)) - 1
	boss._check_stage()
	var home := Vector3(0, 0, 0)
	var dir := Vector3(0, 0, 1)
	var bsp := home + dir * 9.0
	boss.global_position = Vector3(home.x, _floor_y_at(lvl, home) + Boss.HOVER, home.z)
	boss._cycle = Boss.LIFT_EARLY + 0.4
	tt = 0.0
	while not (boss.weak and boss.lid_amount() >= 1.0) and tt < 5.0:
		p.global_position = Vector3(bsp.x, _floor_y_at(lvl, bsp) + 1.2, bsp.z)
		p.velocity = Vector3.ZERO
		p.heading = -dir
		boss.global_position.x = home.x
		boss.global_position.z = home.z
		_kill_small_viruses(boss)
		await get_tree().physics_frame
		tt += get_physics_process_delta_time()
	lvl.camera.snap_to_target()
	p.invulnerable = 0.0
	p.hearts = 3
	p.control_enabled = true
	Input.action_press("move_up")
	var lost_at := -1.0
	var lost_d := -1.0
	var min_d := 99.0
	tt = 0.0
	while tt < 3.0 + 1.5:
		boss._cycle = 99.0
		boss.global_position.x = home.x
		boss.global_position.z = home.z
		boss.velocity.x = 0.0
		boss.velocity.z = 0.0
		_kill_small_viruses(boss)
		await get_tree().physics_frame
		tt += get_physics_process_delta_time()
		if p.hearts < 3:
			# ハートが へった コマには もう はねかえって いる：へる 前の いちばん 近い きょりで 見る
			lost_at = tt
			lost_d = min_d
			break
		min_d = minf(min_d, p.global_position.distance_to(boss.global_position))
	Input.action_release("move_up")
	p.control_enabled = false
	p.invulnerable = 9999.0
	var stage_k := boss._size_k()
	# (3)
	var said: Array = []
	var on_said := func(t: String): said.append(t)
	Game.said.connect(on_said)
	var aim_cases := {}
	for c in [["far", 25.0, 0.0], ["behind", 12.0, 180.0], ["front", 8.0, 0.0]]:
		boss.weak = false
		boss._cycle = 99.0
		var cd: Vector3 = dir * float(c[1])
		var cs: Vector3 = home + cd
		for i in 20:
			p.global_position = Vector3(cs.x, _floor_y_at(lvl, cs) + 1.2 if i == 0 else p.global_position.y, cs.z)
			p.velocity = Vector3.ZERO
			p.heading = (-dir).rotated(Vector3.UP, deg_to_rad(c[2]))
			if i == 2:
				lvl.camera.snap_to_target()
			await get_tree().physics_frame
		said.clear()
		Game.hud._msg_hold = 0.0
		boss._set_weak(true)
		aim_cases[c[0]] = said.has(AIM_LINE)
	Game.said.disconnect(on_said)
	boss.weak = false
	if hits < BOSS_SHOT_HITS:
		_fail("%s: おわんの ふちの ひらいた だいおう（船より %.1f m 上）を 坂の 下 %.0f m から ねらって %d / %d 発 当たった（%d 発 いじょうの はず。player.gd の shot_dir）" % [where, dy, BOSS_SHOT_D, hits, fired, BOSS_SHOT_HITS])
	elif lost_at < 0.0:
		_fail("%s: いちばん ちいさい（%.0f%%）ひらいた だいおうへ ↑ で つっこんで 3 秒 ハートが へらない（まん中まで %.2f m。体の 当たりが ちいさく なって いない）" % [where, stage_k * 100.0, min_d])
	elif lost_d > Boss.TOUCH_R * stage_k + BOSS_SHIP_HIT_R + 0.1:
		_fail("%s: いちばん ちいさい だいおうで ハートが へった とき まん中から %.2f m（ハートの 球 %.2f ＋ 船 %.2f まで。ハートの 球が 体と いっしょに ちいさく なって いない）" % [where, lost_d, Boss.TOUCH_R * stage_k, BOSS_SHIP_HIT_R])
	elif aim_cases.get("far", true) or aim_cases.get("behind", true):
		_fail("%s: だいおうが 画面に いないのに「%s」と 言った（25 m 先 %s、船の うしろ %s）" % [where, AIM_LINE, aim_cases.get("far"), aim_cases.get("behind")])
	elif not aim_cases.get("front", false):
		_fail("%s: 画面の まん中 8 m の だいおうが ひらいても「%s」と 言わない（しらべが きいて いない）" % [where, AIM_LINE])
	else:
		_info("%s: おわんの ふち（船より %.1f m 上）へ %d / %d 発、ちいさい（%.0f%%）だいおうに つっこんで %.2f 秒で ハート（まん中まで %.2f m）、「ねらえ」は 画面の まん中だけ" % [where, dy, hits, fired, stage_k * 100.0, lost_at, lost_d])


## だいおうに ぶつかった あと（本物の 入力）：↑ を おした まま だいおうに ぶつかった 船は、ハートが 1 つ へった あと じぶんで
## だいおうから はなれる 向きへ まがって はなれる（player.gd の _bounce_from）。前は ↑ の まま 1.5 秒ごとに ぶつかり、
## はいの はじめ 6 秒で ハートが 3 つとも なくなった（だいおうは スタートの まっすぐ 先）
const BOSS_BOUNCE_SECS := 7.0
const BOSS_BOUNCE_AWAY := 6.0   # おわりに だいおうから これ いじょう はなれて いる（m）
func _check_boss_bounce() -> void:
	var where := "boss bounce"
	Game.start_stage("lungs")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	var boss: Boss = null
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Boss and lvl.is_ancestor_of(e):
			boss = e
	if boss == null:
		_fail("%s: だいおうが いない" % where)
		return
	for f in get_tree().get_nodes_in_group("friend"):
		f.process_mode = Node.PROCESS_MODE_DISABLED
	boss.speed = 0.0
	boss._spawn_t = 9999.0
	boss.weak = false
	var home := Vector3(0, 0, 0)
	var dir := Vector3(0, 0, 1)
	var sp := home + dir * 9.0
	boss.global_position = Vector3(home.x, _floor_y_at(lvl, home) + Boss.HOVER, home.z)
	p.global_position = Vector3(sp.x, _floor_y_at(lvl, sp) + 1.2, sp.z)
	p.velocity = Vector3.ZERO
	p.heading = -dir
	for i in 10:
		boss._cycle = 99.0
		_kill_small_viruses(boss)
		await get_tree().physics_frame
	lvl.camera.snap_to_target()
	p.invulnerable = 0.0
	p.hearts = 3
	p.control_enabled = true
	Input.action_press("move_up")
	var lost := 0
	var prev := 3
	var tt := 0.0
	while tt < BOSS_BOUNCE_SECS:
		boss._cycle = 99.0
		boss.global_position.x = home.x
		boss.global_position.z = home.z
		boss.velocity.x = 0.0
		boss.velocity.z = 0.0
		_kill_small_viruses(boss)
		await get_tree().physics_frame
		tt += get_physics_process_delta_time()
		if p.hearts < prev:
			lost += prev - p.hearts
		prev = p.hearts
	Input.action_release("move_up")
	var away := Vector2(p.global_position.x - home.x, p.global_position.z - home.z).length()
	p.control_enabled = false
	p.invulnerable = 9999.0
	if lost != 1:
		_fail("%s: ↑ を おした まま だいおうに ぶつかって %.0f 秒で ハートが %d つ へった（1 つの はず：ぶつかった あと じぶんで はなれる。player.gd の _bounce_from）" % [where, BOSS_BOUNCE_SECS, lost])
	elif away < BOSS_BOUNCE_AWAY:
		_fail("%s: ↑ を おした まま だいおうに ぶつかって %.0f 秒 あと、だいおうから %.1f m（%.0f m いじょう はなれる はず）" % [where, BOSS_BOUNCE_SECS, away, BOSS_BOUNCE_AWAY])
	else:
		_info("%s: ↑ を おした まま だいおうに ぶつかって ハート 1 つ、%.0f 秒 あとに だいおうから %.1f m" % [where, BOSS_BOUNCE_SECS, away])


func _kill_small_viruses(boss: Node) -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		if e != boss and e.get("alive"):
			e.take_hit(99)


## 船の 矢印（画面の 上の 矢じるし）が 世界の 点 c（半径 r m）が うつる 円に かさなれば 1
func _arrow_over(p: Node, c: Vector3, r: float) -> int:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(c) or cam.is_position_behind(p.arrow.global_position):
		return 0
	var vs := get_viewport().get_visible_rect().size
	var cs := cam.unproject_position(c)
	var rs := cam.unproject_position(c + cam.global_transform.basis.x * r).distance_to(cs)
	var ar := cam.unproject_position(p.arrow.global_position)
	return 1 if ar.distance_to(cs) < rs + p.ARROW_HALF * vs.y else 0


## ものしりカードの 3D の 絵（card.gd）：キャラクターの GLB ぜんぶ、カード・「みつけた ものしりカード」の タイル・HUD の ふだ の
## 大きさで、ゆれの 両はし と まん中 と 止まった 絵の 角度に して、モデルの はこの 8 つの かど（メッシュごと）を 絵の
## カメラで 画面に うつし、ぜんぶ 絵の 中に 入るか。ゆれる 絵は 1 往復の あいだ ±SWAY_DEG を こえない（うしろを 見せない）
func _check_card_pictures() -> void:
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(holder)
	var kinds: Array[String] = []
	for f in DirAccess.get_files_at("res://assets/models/characters/"):
		if f.ends_with(".glb"):
			kinds.append(f.get_basename())
	var sizes: Array[Vector2] = [CardPopup.PIC_SIZE, CardsScreen.PIC, Vector2(HudScreen.CHIP_PIC, HudScreen.CHIP_PIC)]
	var angles: Array[float] = [-CardPopup.SWAY_DEG, 0.0, CardPopup.SWAY_DEG, CardPopup.STILL_DEG]
	var bad := 0
	var checked := 0
	var worst := 0.0
	for kind in kinds:
		for size in sizes:
			var pic: Control = CardPopup._model_picture(kind, size, false)
			holder.add_child(pic)
			await get_tree().process_frame
			var sv := pic.find_children("*", "SubViewport", true, false)[0] as SubViewport
			var cam := sv.get_camera_3d()
			var pivot := sv.get_node_or_null("Pivot") as Node3D
			if pivot == null or cam == null:
				_fail("card picture %s: 絵の 台（Pivot）か カメラが ない" % kind)
				pic.queue_free()
				continue
			if Vector2(sv.size) != size:
				_fail("card picture %s: 絵の 大きさが %s（%s の はず）" % [kind, sv.size, size])
			if absf(rad_to_deg(pivot.rotation.y) - CardPopup.STILL_DEG) > 0.5:
				_fail("card picture %s: 止まった 絵の 角度が %.0f°（%.0f° の はず）" % [kind, rad_to_deg(pivot.rotation.y), CardPopup.STILL_DEG])
			for deg in angles:
				pivot.rotation.y = deg_to_rad(deg)
				var out_px := 0.0
				for mi in pivot.find_children("*", "MeshInstance3D", true, false):
					var m := mi as MeshInstance3D
					if m.mesh == null or not m.is_visible_in_tree():
						continue
					var b := m.get_aabb()
					for i in 8:
						var corner: Vector3 = m.global_transform * (b.position + b.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1))
						if cam.is_position_behind(corner):
							out_px = INF
							continue
						var sp := cam.unproject_position(corner)
						out_px = maxf(out_px, maxf(maxf(-sp.x, sp.x - size.x), maxf(-sp.y, sp.y - size.y)))
				checked += 1
				worst = maxf(worst, out_px)
				if out_px > 0.0:
					bad += 1
					_fail("card picture %s（%dx%d、%.0f°）: モデルが 絵の わくから %.1f px 出る（切れる）" % [kind, size.x, size.y, deg, out_px])
			pic.queue_free()
	# 本物の カードの 中：ならべる 側が 絵の 入れものを のばしても（カードでは たてに のびる）、絵は はかった 大きさの まま。
	# のびると 中身が 大きく なって よこが 切れる（ブラウザ版の ずかんで ピロリきんの しょく手と 顔が 切れた）
	for kind in ["pylori", "wallcell", "mushiba"]:
		var pop := CardPopup.new()
		# 納品の 絵が 無い 場所の 名前で 開く（絵が ある カードは 3D の 代わりに 絵を 出すので、3D の 入りかたを 見られない）
		pop.setup({"title": "テスト", "text": "テスト"}, kind, "no_art_here")
		holder.add_child(pop)
		for i in 4:
			await get_tree().process_frame
		var svs := pop.find_children("*", "SubViewport", true, false)
		if svs.is_empty():
			_fail("card picture %s: カードの 中に 3D の 絵が ない" % kind)
			pop.queue_free()
			continue
		var psv := svs[0] as SubViewport
		var pbox := (psv.get_parent() as Control).get_parent() as Control
		var want: Vector2 = pbox.get_meta("pic_size", Vector2.ZERO)
		if Vector2(psv.size) != want or want != CardPopup.PIC_SIZE:
			_fail("card picture %s: カードの 中の 絵が %s（はかった 大きさ %s の はず。入れものは %s）" % [kind, psv.size, want, pbox.size])
		var pcam := psv.get_camera_3d()
		var ppivot := psv.get_node("Pivot") as Node3D
		for deg in [-CardPopup.SWAY_DEG, CardPopup.SWAY_DEG]:
			ppivot.rotation.y = deg_to_rad(deg)
			var over := 0.0
			for mi in ppivot.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				if m.mesh == null or not m.is_visible_in_tree():
					continue
				var b := m.get_aabb()
				for i in 8:
					var corner: Vector3 = m.global_transform * (b.position + b.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1))
					var sp := pcam.unproject_position(corner)
					over = maxf(over, maxf(maxf(-sp.x, sp.x - psv.size.x), maxf(-sp.y, sp.y - psv.size.y)))
			if over > 0.0:
				_fail("card picture %s（カードの 中、%.0f°）: モデルが 絵の わくから %.1f px 出る（切れる）" % [kind, deg, over])
		_info("card picture in card %s: 絵 %s、入れもの %s" % [kind, psv.size, pbox.size])
		pop.queue_free()
	# 納品の 絵が ある カード：3D の 代わりに その 絵を、たてよこの 比の まま（のばさない・切らない）わくの 大きさで 出す
	var art_cards := 0
	for pair in [["stomach", "pylori"], ["stomach", "wallcell"], ["mouth", "mushiba"]]:
		var tex: Texture2D = load("res://src/ui/ui_theme.gd").art("cards/card_%s_%s" % pair)
		if tex == null:
			continue
		var apop := CardPopup.new()
		apop.setup({"title": "テスト", "text": "テスト"}, pair[1], pair[0])
		holder.add_child(apop)
		for i in 4:
			await get_tree().process_frame
		var shown: TextureRect = null
		for n in apop.find_children("*", "TextureRect", true, false):
			if (n as TextureRect).texture == tex:
				shown = n
		if shown == null or not apop.find_children("*", "SubViewport", true, false).is_empty():
			_fail("card art %s_%s: 納品の 絵が あるのに カードに 出て いない（または 3D の 絵も いっしょに 出た）" % pair)
		elif shown.stretch_mode != TextureRect.STRETCH_KEEP_ASPECT_CENTERED or shown.size.x < CardPopup.PIC_SIZE.x - 1.0 or shown.size.y < CardPopup.PIC_SIZE.y - 1.0:
			_fail("card art %s_%s: 絵の 出しかたが ちがう（大きさ %s、わく %s。比の まま まん中に 出す はず）" % [pair[0], pair[1], shown.size, CardPopup.PIC_SIZE])
		art_cards += 1
		apop.queue_free()
	_info("card art in card: 納品の 絵の ある カード %d まいを しらべた" % art_cards)
	# ゆれる 絵：1 往復 見て、±SWAY_DEG を こえず、両がわへ ゆれる
	var sway: Control = CardPopup._model_picture("pylori", CardPopup.PIC_SIZE, true)
	holder.add_child(sway)
	await get_tree().process_frame
	var pv := (sway.find_children("*", "SubViewport", true, false)[0] as SubViewport).get_node("Pivot") as Node3D
	var lo := INF
	var hi := -INF
	var t := 0.0
	while t < CardPopup.SWAY_SEC + 1.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		var d := rad_to_deg(pv.rotation.y)
		lo = minf(lo, d)
		hi = maxf(hi, d)
	if lo < -CardPopup.SWAY_DEG - 1.0 or hi > CardPopup.SWAY_DEG + 1.0:
		_fail("card picture: ゆれが %.0f°〜%.0f°（±%.0f° を こえて うしろが 見える）" % [lo, hi, CardPopup.SWAY_DEG])
	if lo > -CardPopup.SWAY_DEG + 5.0 or hi < CardPopup.SWAY_DEG - 5.0:
		_fail("card picture: ゆれが %.0f°〜%.0f°（両がわへ ゆれて いない）" % [lo, hi])
	holder.queue_free()
	_info("card pictures: %d 体 × %d 大きさ × %d 角度、わくから 出た %d（いちばん 外 %.1f px）、ゆれ %.0f°〜%.0f°" % [kinds.size(), sizes.size(), angles.size(), bad, worst, lo, hi])
	await get_tree().process_frame


# ---------------------------------------------------------------- 9. はさまった ときの もどし
## ひろい 場所で ↓ を 12 びょう 押しつづける（うしろの かべに はさまり、もどしが 2 回 はたらく）。
## 船は へやの 中に いる こと：下に 上向きの ゆかが あり、スタートより 6 m いじょう 下へ おちて いない。
## （前は もどしが かべの 外へ 3 m うごかし、船が へやの 下へ おちて いた）
## はさまった ときの もどし（player._free_step）：どの むきへ 40 m たのんでも、かべの 1 m 手前より 先へ 行かず、
## 行き先の 下に ゆかが ある。かべの 外に ゆかが ない 場所（とじた へや）でも かべを 見る（行き先の ゆかだけ では
## かべを 見ない もどしが 0 を かえして 見のがされる）。かべの 1 m 手前に ゆかが あるのに 0 なら、うごかない もどし
func _check_free_step(p, where: String) -> void:
	const WANT := 40.0
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var from: Vector3 = p.global_position + Vector3.UP * 0.5
	var moved := 0
	var idle: Array[int] = []
	for i in 16:
		var d := Vector3(cos(TAU * i / 16.0), 0.0, sin(TAU * i / 16.0))
		var step: float = p._free_step(d, WANT)
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * (WANT + 1.0), 1))
		var room: float = WANT if hit.is_empty() else from.distance_to(hit["position"]) - 1.0
		if step > maxf(room, 0.0) + 0.01:
			_fail("%s: もどし %.1f m が かべを こえる（むき %d、かべの 手前 %.1f m まで）" % [where, step, i, room])
			continue
		if step <= 0.0:
			if room > 0.4:
				var to0: Vector3 = from + d * room
				var g0: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(to0, to0 + Vector3.DOWN * 12.0, 1))
				if not g0.is_empty() and (g0["normal"] as Vector3).y >= 0.3:
					idle.append(i)
			continue
		moved += 1
		var to: Vector3 = from + d * step
		var g: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(to, to + Vector3.DOWN * 12.0, 1))
		if g.is_empty() or (g["normal"] as Vector3).y < 0.3:
			_fail("%s: もどし %.1f m の 行き先に ゆかが ない（むき %d）" % [where, step, i])
	if moved == 0:
		_fail("%s: もどしが どの むきにも うごかない" % where)
	if not idle.is_empty():
		_fail("%s: かべの 手前に ゆかが あるのに もどしが 0 の むき %s" % [where, idle])


## 行き先の 矢印（ミクロごうの 上の 矢じるし）：いつも 画面に 向き、画面の 上で 行き先の がわを 指す
## （上 ＝ まえ、右 ＝ みぎ、下 ＝ うしろ）。船を まわして いくつかの 向きで 見る。
## 画面の 上の 向きは、描かれた 矢じるしの 先を カメラで 画面に うつして はかる（作りの 式を なぞらない）
func _check_arrow() -> void:
	Game.start_stage("stomach")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	var where := "arrow stomach"
	var seen := 0
	var lo := INF
	var hi := -INF
	for step in 5:
		if step > 0:
			Input.action_press("move_right")
			for i in 55:
				await get_tree().physics_frame
			Input.action_release("move_right")
		for i in 50:
			await get_tree().physics_frame
		var cam: Camera3D = get_viewport().get_camera_3d()
		var tp: Vector3 = lvl.current_target_position()
		if cam == null or tp == Vector3.INF:
			continue
		tp = lvl.arrow_waypoint(p.global_position, tp)   # 矢印は いけを よける 道を 指す
		# 船から 行き先への 向きを カメラの 向きで あらわす（x ＝ 右、-z ＝ おく。player.gd の _update_arrow と 同じ）。
		# 前は カメラから 見た 行き先で くらべて いた：船の よこ 4〜5 m の 行き先（い（胃）の スタートの そばを まわる
		# ピロリきん 5）は カメラからは 左まえ 46° でも 船からは 左 93°（すこし うしろ）で、正しい 矢印を「下を 指す」と 落とした
		var to_t: Vector3 = tp - p.global_position
		to_t.y = 0.0
		var rel: Vector3 = cam.global_transform.basis.orthonormalized().inverse() * to_t
		var flat := Vector2(rel.x, -rel.z)
		if not p.arrow.visible:
			continue
		seen += 1
		var dart: Node3D = p.arrow.get_node("Dart")
		var facing: float = p.arrow.global_transform.basis.z.normalized().dot(cam.global_transform.basis.z.normalized())
		if facing < 0.99:
			_fail("%s: 矢印が 画面に 向いて いない（向きの そろい %.2f）" % [where, facing])
		var c: Vector2 = cam.unproject_position(dart.global_position)
		var tip: Vector2 = cam.unproject_position(dart.global_transform * Vector3(0, 0.36, 0))
		var v := (tip - c).normalized()   # 画面の 上での 矢印の 向き（y は 下が ＋）
		var bearing := atan2(flat.x, flat.y)
		lo = minf(lo, bearing)
		hi = maxf(hi, bearing)
		if absf(flat.x) > 0.3 * flat.length() and signf(v.x) != signf(flat.x):
			_fail("%s: 行き先は %s なのに 矢印は %s を 指す（むき %.0f°）" % [where, "みぎ" if flat.x > 0 else "ひだり", "みぎ" if v.x > 0 else "ひだり", rad_to_deg(bearing)])
		if absf(flat.y) > 0.3 * flat.length() and signf(-v.y) != signf(flat.y):
			_fail("%s: 行き先は %s なのに 矢印は 画面の %s を 指す（むき %.0f°）" % [where, "まえ" if flat.y > 0 else "うしろ", "上" if v.y < 0 else "下", rad_to_deg(bearing)])
	_info("%s: 矢印を 見た 回数 %d、行き先の むき %.0f°〜%.0f°" % [where, seen, rad_to_deg(lo), rad_to_deg(hi)])
	if seen < 3 or hi - lo < 1.0:
		_fail("%s: 矢印を 見た 向きが 少ない（%d 回、はば %.0f°。この テストが 何も 見て いない）" % [where, seen, rad_to_deg(hi - lo) if seen > 0 else 0.0])
	Game.unload_level()


## 矢印は いけを とおらない（level.arrow_waypoint）：い（胃）の いけごとに、いけを はさんで 船と 行き先を おき、
## 矢印の 指す ところへ 自動で すすむ。船の まんなかは いけの あぶない 円（radius）に 入らず、12 びょう いないに 行き先へ つく。
## いけの 上の 行き先（ピロリきんが いけの 上に いる）は、いけの ふちで とまる
func _check_arrow_pools() -> void:
	Game.start_stage("stomach")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	p.invulnerable = 9999.0
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e):
			e.queue_free()
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	var on_floor := func(at: Vector3) -> bool:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 6.0, at + Vector3.DOWN * 8.0, 1))
		return not hit.is_empty() and (hit["normal"] as Vector3).y > 0.8 and absf(hit["position"].y - at.y) < 1.5
	var tried := 0
	var pools: Array = []
	for n in lvl.get_children():
		if n is HazardPool:
			pools.append(n)
	for h in pools:
		var c: Vector3 = h.global_position
		for k in 4:
			var d := Vector3(cos(TAU * k / 4.0), 0.0, sin(TAU * k / 4.0))
			var cases := [[c - d * (h.radius + 4.0), c + d * (h.radius + 7.0), "むこう"], [c - d * (h.radius + 4.0), c + d * (h.radius * 0.5), "いけの 上"]]
			for cs in cases:
				var from: Vector3 = cs[0]
				var to: Vector3 = cs[1]
				if not on_floor.call(from) or not on_floor.call(c + d * (h.radius + 7.0)):
					continue
				tried += 1
				var where := "arrow pools r%.0f %d %s" % [h.radius, k, cs[2]]
				p.global_position = from + Vector3.UP * 1.2
				p.velocity = Vector3.ZERO
				p.heading = d
				lvl.camera.snap_to_target()
				await _sim_wait(0.3, p)
				var t := 0.0
				var worst := INF
				var goal := to
				if cs[2] == "いけの 上":
					goal = c + (to - c).normalized() * (h.radius + lvl.DETOUR_MARGIN)
				var reached := false
				while t < 12.0:
					p.autopilot_target = lvl.arrow_waypoint(p.global_position, to)
					await get_tree().physics_frame
					t += get_physics_process_delta_time()
					worst = minf(worst, Vector2(p.global_position.x - c.x, p.global_position.z - c.z).length() - h.radius)
					if Vector2(p.global_position.x - goal.x, p.global_position.z - goal.z).length() < 2.0:
						reached = true
						break
				p.autopilot_target = Vector3.INF
				_info("%s: いけの ふちまで いちばん 近くて %.1f m、%s（%.1f びょう）" % [where, worst, "ついた" if reached else "つかない", t])
				if worst < 0.0:
					_fail("%s: 矢印に ついて いくと いけに 入る（ふちから %.1f m 内がわ）" % [where, -worst])
				if not reached:
					_fail("%s: 矢印に ついて いっても 12 びょうで 行き先に つかない" % where)
	if tried < 4:
		_fail("arrow pools: ためした 道が %d 本（この テストが 何も 見て いない）" % tried)
	Game.unload_level()


## かべの 前の カメラ（follow_camera.gd の MIN_DIST）と 行き先の 矢印：い（胃）で 船を かべの 前に おいて、
## かべを せに して とまる・すみで まわる・かべぞいの 坂で かべの ほうへ まわる・うしろの かべへ さがる。
## カメラは 船の まんなかから CAM_NEAR_MIN より 近よらない（前は 2.5 m まで よって、ドームと パイロットの あたまが 画面の 下 半分を うめた）。
## 矢印は 画面の 中に ぜんぶ 入り、ひろい ところより 大きく ならない（前は かべの 前で 2 ばい 以上に なり、上の はしで 切れた）
## かべを ぬけると 場所の 外が 見える ところでは、カメラは かべの 手前まで よる（follow_camera.gd の _sees_void）ので 3.6 m より 近く なる
const CAM_NEAR_MIN := 2.8
const CAM_WALL_CASES := [
	# Blender の 座標（x 右・y おく）、向き（0 ＝ おく、90 ＝ 右）、[[アクション, 秒] ...]
	["back_wall", 26.0, 0.0, 270.0, [[[], 1.5]]],
	["corner_turn", 19.5, -28.0, 135.0, [[[], 0.5], [["move_right"], 1.4], [[], 0.3]]],
	["wall_slope", 26.5, 6.0, 0.0, [[["move_up"], 0.8], [["move_left"], 1.0], [[], 0.2]]],
	["entrance", 2.5, -27.0, -14.0, [[[], 0.5], [["move_down"], 2.0], [[], 0.2]]],
]


func _check_cam_wall() -> void:
	Game.start_stage("stomach")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	for i in 30:
		await get_tree().physics_frame
	var p = lvl.player
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	var where := "camera wall stomach"
	# ピロリきんは その場で 止める（矢印の 行き先に のこす。ぶつかって はねない）。いけは ない ところに おく
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e):
			e.process_mode = Node.PROCESS_MODE_DISABLED
	var place := func(bx: float, by: float, yaw_deg: float):
		var at := Vector3(bx, 0.0, -by)
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 30.0, at + Vector3.DOWN * 30.0, 1))
		p.global_position = Vector3(at.x, (hit["position"].y if not hit.is_empty() else 0.0) + 1.1, at.z)
		p.velocity = Vector3.ZERO
		p.heading = Vector3(sin(deg_to_rad(yaw_deg)), 0.0, -cos(deg_to_rad(yaw_deg)))
		p.turn_rate = 0.0
		p.invulnerable = 0.0
		p.control_enabled = true
		p.autopilot_target = Vector3.INF
		lvl.camera.snap_to_target()
	# ひろい ところ（かべから 遠い）での 矢印の 大きさ
	place.call(0.0, -6.0, 20.0)
	for i in 60:
		await get_tree().physics_frame
	var ref := _arrow_px(p)
	if ref <= 0.0 or not p.arrow.visible:
		_fail("%s: ひろい ところで 矢印が 見えない（この テストが 何も 見て いない）" % where)
		Game.unload_level()
		return
	var seen := 0
	for c in CAM_WALL_CASES:
		place.call(c[1], c[2], c[3])
		var min_d := INF
		var px_lo := INF
		var px_hi := 0.0
		var out := 0
		for st in c[4]:
			for a in st[0]:
				Input.action_press(a)
			for i in int(round(float(st[1]) * 60.0)):
				await get_tree().physics_frame
				var cam: Camera3D = get_viewport().get_camera_3d()
				min_d = minf(min_d, cam.global_position.distance_to(p.global_position))
				if p.arrow.visible and i % 5 == 0:
					var px := _arrow_px(p)
					if px < 0.0:
						out += 1
					else:
						px_lo = minf(px_lo, px)
						px_hi = maxf(px_hi, px)
			for a in st[0]:
				Input.action_release(a)
		_info("%s %s: カメラと 船の いちばん 近い きょり %.2f m、矢印 %.0f〜%.0f px（ひろい ところ %.0f px）、画面から はみ出し %d" % [where, c[0], min_d, px_lo if px_lo < INF else 0.0, px_hi, ref, out])
		if min_d < CAM_NEAR_MIN:
			_fail("%s %s: カメラが 船に %.2f m まで 近よった（%.1f m より 近い）" % [where, c[0], min_d, CAM_NEAR_MIN])
		if out > 0:
			_fail("%s %s: 矢印が 画面の はしで 切れた（%d 回）" % [where, c[0], out])
		if px_hi > 0.0:
			seen += 1
			# 大きく なるのは 15 % まで。すすむ あいだは カメラが おくれて とおく なるので 小さく なる（ひろい ところでも 前から 2 わり ほど）
			if px_lo < ref * 0.7 or px_hi > ref * 1.15:
				_fail("%s %s: 矢印の 大きさが %.0f〜%.0f px（ひろい ところで とまって いる とき %.0f px。0.7〜1.15 ばいの 外）" % [where, c[0], px_lo, px_hi, ref])
	if seen < 2:
		_fail("%s: かべの 前で 矢印を 見た 場面が %d（この テストが 何も 見て いない）" % [where, seen])
	await _check_cam_void(lvl, p, space)
	await _check_arrow_edge(lvl, p, place)
	Game.unload_level()


## かべを せに して その場で まわる（ブラウザ版で カメラが かべを ぬけ、場所の 外の 何も ない ところが 画面の 4 わり ちかくを
## 平らな 色で うめた ところ。い（胃）の 右の かべの ひだ）。画面の うち 外が 見える わりあい（_void_share）が 5 % を こえない。
## カメラは 船の まんなかから HARD_DIST より 近よらない
func _check_cam_void(lvl, p, space: PhysicsDirectSpaceState3D) -> void:
	var where := "camera void stomach"
	var seen := 0
	for a in [0.0, 15.0, 345.0, 300.0]:
		var w := _stomach_wall(space, a)
		if w.is_empty():
			_fail("%s: むき %.0f° に かべが ない" % [where, a])
			continue
		var n: Vector3 = w["n"]
		var at: Vector3 = w["wall"] + n * 1.6
		var fl: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 20.0, at + Vector3.DOWN * 40.0, 1))
		if not fl.is_empty():
			at.y = fl["position"].y + 1.1
		await _glide_put(p, lvl, at, n)
		var vmax := 0.0
		var min_d := INF
		var f := 0
		for st in [["move_left", 2.5], ["move_right", 2.5]]:
			Input.action_press(st[0])
			for i in int(st[1] * 60.0):
				await get_tree().physics_frame
				var cam: Camera3D = get_viewport().get_camera_3d()
				min_d = minf(min_d, cam.global_position.distance_to(p.global_position))
				f += 1
				if f % 6 == 0:
					vmax = maxf(vmax, _void_share(cam, space))
			Input.action_release(st[0])
		seen += 1
		_info("%s %.0f°: かべを せに まわって、外が 見える わりあい いちばん %.1f %%、カメラと 船 いちばん 近くて %.2f m" % [where, a, vmax * 100.0, min_d])
		if vmax > 0.05:
			_fail("%s %.0f°: カメラが かべを ぬけて、場所の 外が 画面の %.0f %% に 見えた（5 %% まで）" % [where, a, vmax * 100.0])
		if min_d < FollowCamera.HARD_DIST - 0.1:
			_fail("%s %.0f°: カメラが 船に %.2f m まで 近よった" % [where, a, min_d])
	if seen < 3:
		_fail("%s: しらべた かべが %d" % [where, seen])


## 画面の うち、場所の どの 面の おもてにも あたらない（外の 何も ない ところが 見える）か、0.8 m より 近い かべを なめて 見る わりあい。32×18 の 線で はかる
## （場所の 面は うらを 描かないので、うらの 面は とおす）
func _void_share(cam: Camera3D, space: PhysicsDirectSpaceState3D) -> float:
	var vs := get_viewport().get_visible_rect().size
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	q.hit_back_faces = false
	var miss := 0
	for j in 18:
		for i in 32:
			var sp := Vector2((i + 0.5) / 32.0 * vs.x, (j + 0.5) / 18.0 * vs.y)
			q.from = cam.project_ray_origin(sp)
			q.to = q.from + cam.project_ray_normal(sp) * 200.0
			var h := space.intersect_ray(q)
			# 何にも あたらない（外が 見える）か、0.8 m より 近い かべを なめて 見る（平らな こい 色）
			if h.is_empty() or q.from.distance_to(h["position"]) < 0.8:
				miss += 1
	return float(miss) / (32.0 * 18.0)


## 矢印を 画面の 外へ おしだす カメラ（船の 2 m うしろ・船より ひくい ところから まっすぐ まえを 見る：矢印は 上の はしより 上）。
## 矢印は はしの 内がわへ よせられて ぜんぶ 画面に 入る（ARROW_EDGE の よせ。大きさの へらし だけでは 入らない ところ）
func _check_arrow_edge(lvl, p, place: Callable) -> void:
	var where := "arrow edge stomach"
	place.call(0.0, -6.0, 20.0)
	for i in 30:
		await get_tree().physics_frame
	var rig = lvl.camera
	rig.process_mode = Node.PROCESS_MODE_DISABLED
	var cam: Camera3D = get_viewport().get_camera_3d()
	var worst := INF
	var tried := 0
	for k in 3:
		var h: Vector3 = (p.heading as Vector3).rotated(Vector3.UP, deg_to_rad(-20.0 + 20.0 * k))
		rig.global_transform = Transform3D(Basis.looking_at(h, Vector3.UP), p.global_position - h * 2.0 + Vector3.DOWN * 0.2)
		rig._arm.spring_length = 0.0
		rig._cam.position = Vector3.ZERO
		for i in 3:
			await get_tree().physics_frame
		var vs := get_viewport().get_visible_rect().size
		var raw := cam.unproject_position(p.global_position + Vector3.UP * p.ARROW_Y)
		if Rect2(Vector2.ZERO, vs).has_point(raw) or not p.arrow.visible:
			continue
		tried += 1
		var px := _arrow_px(p)
		worst = minf(worst, px)
		var c := cam.unproject_position((p.arrow.get_node("Dart") as Node3D).global_position)
		_info("%s %d: よせない 位置は 画面の 外（y %.0f px）、矢印の まんなか (%.0f, %.0f)、大きさ %.0f px" % [where, k, raw.y, c.x, c.y, px])
		if px < 0.0:
			_fail("%s %d: 矢印が 画面の はしで 切れた（まんなか (%.0f, %.0f)）" % [where, k, c.x, c.y])
		# 上へ よせた 矢印は 場所の 名前の 帯（はんとうめい）に かさならない
		var bar: Rect2 = Game.hud.hud_rects().get("title", Rect2())
		if bar.size.y <= 0.0:
			_fail("%s %d: 場所の 名前の 帯が ない（この テストが 何も 見て いない）" % [where, k])
		elif px > 0.0 and Rect2(c - Vector2(px, px) * 0.5, Vector2(px, px)).intersects(bar):
			_fail("%s %d: 矢印が 場所の 名前の 帯に かさなった（矢印の まんなか (%.0f, %.0f)、帯の 下 %.0f px）" % [where, k, c.x, c.y, bar.end.y])
	rig.process_mode = Node.PROCESS_MODE_INHERIT
	rig.snap_to_target()
	if tried == 0:
		_fail("%s: 矢印が 画面の 外へ 出る カメラを 作れなかった（この テストが 何も 見て いない）" % where)


## 行き先の 矢印の 画面の 上の 大きさ（px）。画面から はみ出したら -1
func _arrow_px(p) -> float:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var vs := get_viewport().get_visible_rect().size
	var dart: Node3D = p.arrow.get_node("Dart")
	var pts: Array[Vector2] = []
	for lp in [Vector3(0, 0.36, 0), Vector3(0.3, -0.3, 0), Vector3(-0.3, -0.3, 0)]:
		var w: Vector3 = dart.global_transform * lp
		if cam.is_position_behind(w):
			return -1.0
		var sp := cam.unproject_position(w)
		if not Rect2(Vector2.ZERO, vs).has_point(sp):
			return -1.0
		pts.append(sp)
	return maxf((pts[0] - pts[1]).length(), maxf((pts[0] - pts[2]).length(), (pts[1] - pts[2]).length()))


func _check_back_hold(id: String) -> void:
	Game.start_stage(id)
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	for i in 30:
		await get_tree().physics_frame
	var p = lvl.player
	var where := "back hold %s" % id
	var tube: bool = String(lvl.stage.get("kind", "arena")) == "tube"
	_check_free_step(p, where)
	var y0: float = p.global_position.y
	var low := 0.0
	var no_floor := 0
	var rescues := 0
	var last: Vector3 = p.global_position
	var t := 0.0
	Input.action_press("move_down")
	if tube:
		# くだの はじめで うしろへ はねかえされる（てきに あたった）：はねかえりでも はじめから 外へ 出ない
		var hearts0: int = p.hearts
		p.hurt(p.global_position + (lvl.path_direction_at(p.global_position) as Vector3))
		if p.hearts >= hearts0:
			_fail("%s: hurt() が はたらかない（この テストが 何も 見て いない）" % where)
		last = p.global_position
	while t < 12.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		low = minf(low, p.global_position.y - y0)
		if p.global_position.distance_to(last) > 0.45:   # 1 フレームで とんだ ＝ もどしが はたらいた
			rescues += 1
		last = p.global_position
		var from: Vector3 = p.global_position + Vector3.UP * 0.5
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 12.0, 1)
		var g: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
		if g.is_empty() or (g["normal"] as Vector3).y < 0.3:
			no_floor += 1
	_check_free_step(p, where + "（↓ で うしろに おしつけた あと）")
	Input.action_release("move_down")
	_info("%s: ↓ 12 びょうで もどし %d 回、いちばん 下 %.1f m、ゆかが ない フレーム %d" % [where, rescues, low, no_floor])
	# ひろい 場所では かべに おしつけて もどしが はたらく。くだでは はじめで とまる（もどしは なくて よい）
	if rescues == 0 and not tube:
		_fail("%s: もどしが 1 回も はたらかなかった（この テストが 何も 見て いない）" % where)
	if low < -6.0:
		_fail("%s: 船が スタートより %.1f m 下へ おちた（へやの 外）" % [where, -low])
	if no_floor > 5:
		_fail("%s: 船の 下に ゆかが ない フレームが %d（へやの 外）" % [where, no_floor])
	if id == "intestine":
		await _check_tube_rescue(lvl)
	Game.unload_level()
	await get_tree().process_frame


## くだの とちゅうで うしろへ おして はさまる（うしろに かべ）：もどしは 道の まえへ（うしろの かべへ おしこまない）
func _check_tube_rescue(lvl) -> void:
	var p = lvl.player
	var where := "tube rescue %s" % lvl.stage_id
	p.global_position = (lvl.path.sample(40.0)["position"] as Vector3) + Vector3.UP * 1.2
	p.velocity = Vector3.ZERO
	for i in 20:
		await get_tree().physics_frame
	var pd: Vector3 = lvl.path_direction_at(p.global_position)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(30, 20, 0.5)
	cs.shape = bx
	wall.add_child(cs)
	lvl.add_child(wall)
	wall.global_position = p.global_position - pd * 1.5
	wall.look_at(wall.global_position + pd, Vector3.UP)
	await get_tree().physics_frame
	var forward := 0
	var backward := 0
	var last: Vector3 = p.global_position
	var t := 0.0
	Input.action_press("move_down")
	while t < 7.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if p.global_position.distance_to(last) > 0.45:
			var dp: float = lvl.path.progress_at(p.global_position) - lvl.path.progress_at(last)
			if dp > 2.0:
				forward += 1
			elif dp < -0.5:
				backward += 1
		last = p.global_position
	Input.action_release("move_down")
	wall.queue_free()
	_info("%s: うしろに かべ、↓ 7 びょうで まえへ もどし %d 回、うしろへ %d 回" % [where, forward, backward])
	if forward == 0 or backward > 0:
		_fail("%s: うしろへ おして はさまった とき まえへ もどさない（まえ %d 回、うしろ %d 回）" % [where, forward, backward])



# ---------------------------------------------------------------- くだの そうじゅうの てびき（steer_guide.gd の mode "tube"）
## ヒントの "unless" は level.gd の hint_dropped が 知って いる ものだけ（書きまちがいは だまって いつも 出る）
const HINT_UNLESS := ["steered", "cheered", "cheered_any", "shot"]
func _check_hint_unless() -> void:
	var lists: Array = []
	for sid in StageDB.stage_ids():
		lists.append(["場所 " + sid, StageDB.get_stage(sid).get("hints", [])])
	for e in EpisodeDB.EPISODES:
		for i in e["scenes"].size():
			lists.append(["%s scene %d" % [e["id"], i], e["scenes"][i].get("hints", [])])
	for l in lists:
		for h in l[1]:
			if h.has("unless") and not HINT_UNLESS.has(String(h["unless"])):
				_fail("%s: ヒントの unless「%s」を level.gd が 知らない（%s）" % [l[0], h["unless"], HINT_UNLESS])


## くだの てびきが ほかの HUD の 部品（よみだし・ミッション・ピコ・ふだ・タッチの ボタン）に 重ならない
func _check_guide_rects(where: String) -> void:
	var rects: Dictionary = Game.hud.hud_rects()
	if not rects.has("guide"):
		_fail("%s: hud_rects に てびきが ない" % where)
		return
	var g: Rect2 = rects["guide"]
	for k in rects:
		if k != "guide" and g.intersects(rects[k]):
			_fail("%s: てびき %s が %s %s に 重なる" % [where, g, k, rects[k]])


func _start_place_wait(id: String, frames := 20) -> void:
	Game.start_stage(id)
	while not Game.level.started:
		await get_tree().physics_frame
	for i in frames:
		await get_tree().physics_frame


## くだの てびき：
##  1. 出る かどうか・行（場所で できる ことだけ。まだ やって いない ことだけ）。ひろい 場所の「見た」とは べつ
##  2. けっかん（ひろい 場所を おえた 子）：出る・文の きまり・重ならない・ふだも 重ならない。← で よこが みどり・セーブ、
##     ↑ で はやくが みどり・消える。セーブを 読みなおしても のこる。つぎは 出ない
##  3. しょくどう：「よこ」だけ（↑ は きかない ので 行なし。↑ を おしても 消えない）。よみだしの 下。
##     てびきが「よこ」を 言って いる あいだは "unless": "steered" の ヒントを 出さない（同じ ことを 2 か所で 言わない）。
##     もう よこを やった 子には ヒントが 出る
##  4. しょうちょう（しょくどうの あと）：「はやく」だけ。タッチの 文と 絵
##  5. 前の セーブ（tube_skills が 無い・型ちがい）を 読める
func _check_tube_guide() -> void:
	var where := "tube guide"
	var before = SaveData.setting("touch", "auto")
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "off")
	# 1.
	SaveData.data["steer_guide_seen"] = true
	var want := {"esophagus": ["slide"], "intestine": ["slide", "speed"], "vessel": ["slide", "speed"], "nose": ["slide", "speed"]}
	for sid in StageDB.stage_ids():
		var st := StageDB.get_stage(sid)
		var tube := SteerGuide.is_tube(st)
		if tube != want.has(sid):
			_fail("%s: %s が くだ %s（%s の はず）" % [where, sid, tube, want.has(sid)])
		if tube and JSON.stringify(SteerGuide.tube_rows(st)) != JSON.stringify(want[sid]):
			_fail("%s: %s の 行が %s（%s の はず）" % [where, sid, SteerGuide.tube_rows(st), want[sid]])
		if SteerGuide.wanted(st) != tube:
			_fail("%s: ひろい 場所を おえた 子に %s で てびきが %s" % [where, sid, "出る" if SteerGuide.wanted(st) else "出ない"])
	SaveData.data["steer_guide_seen"] = false
	SaveData.data["tube_skills"] = ["slide", "speed"]
	if not SteerGuide.wanted(StageDB.get_stage("mouth")) or SteerGuide.wanted(StageDB.get_stage("vessel")):
		_fail("%s: くだを おえて ひろい 場所が まだの 子：ひろい 場所は 出る・くだは 出ない はず" % where)
	SaveData.data["tube_skills"] = ["slide"]
	if SteerGuide.wanted(StageDB.get_stage("esophagus")) or JSON.stringify(SteerGuide.new_tube_rows(StageDB.get_stage("intestine"))) != JSON.stringify(["speed"]):
		_fail("%s: よこを おえた 子：しょくどうは 出ない・しょうちょうは「はやく」だけの はず" % where)
	# 2. けっかん
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "off")
	SaveData.data["steer_guide_seen"] = true
	await _start_place_wait("vessel", 30)
	var g = Game.hud.get_node_or_null("SteerGuide")
	_check_guide(g, false, where + " vessel")
	if g == null:
		return
	if g.mode != "tube" or JSON.stringify(g.rows) != JSON.stringify(["slide", "speed"]):
		_fail("%s vessel: mode %s 行 %s（tube・よこ・はやく の はず）" % [where, g.mode, g.rows])
	if g.title() != "ながれに のって すすむよ" or g.wave:
		_fail("%s vessel: 題が「%s」" % [where, g.title()])
	for t in [g.title()] + Array(g.texts()):
		for pr in EpisodeDB.text_problems(t):
			_fail("%s vessel: 文「%s」: %s" % [where, t, pr])
	_check_guide_rects(where + " vessel")
	Game.find_card("vessel", "rbc")
	for i in 10:
		await get_tree().process_frame
	var chip: Control = Game.hud.card_chip()
	if chip == null:
		_fail("%s vessel: カードの しらせが 出ない" % where)
	else:
		_check_chip(chip, where + " vessel")
	await _hold(["move_left"], 0.3)
	await _hold([], 0.1)
	if not g.ticked.has("slide") or not SaveData.tube_skill_done("slide"):
		_fail("%s vessel: ← で「よこへ うごく」が みどりに ならない・セーブに ない" % where)
	if g.ticked.has("speed") or SaveData.tube_skill_done("speed") or g.is_closing():
		_fail("%s vessel: ← だけで「はやく」まで おわった" % where)
	await _hold(["move_up"], 0.3)
	if not SaveData.tube_skill_done("speed") or (is_instance_valid(g) and not g.is_closing()):
		_fail("%s vessel: ← と ↑ を やっても 消えない" % where)
	for i in 40:
		await get_tree().process_frame
	if is_instance_valid(g) and g.is_inside_tree():
		_fail("%s vessel: うすく なって 消えない" % where)
	SaveData.load_data()
	if not SaveData.tube_skill_done("slide") or not SaveData.tube_skill_done("speed"):
		_fail("%s: セーブを 読みなおすと くだの てびきの「見た」が ない（%s）" % [where, SaveData.data.get("tube_skills")])
	Game.unload_level()
	await get_tree().process_frame
	await _start_place_wait("vessel", 10)
	if Game.hud.get_node_or_null("SteerGuide") != null:
		_fail("%s vessel: おえた のに また 出た" % where)
	Game.unload_level()
	await get_tree().process_frame
	# 3. しょくどう（はじめての くだ）：よこ だけ・ヒントは 出さない
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "off")
	SaveData.data["steer_guide_seen"] = true
	await _start_place_wait("esophagus", 30)
	g = Game.hud.get_node_or_null("SteerGuide")
	_check_guide(g, false, where + " esophagus")
	if g != null:
		if JSON.stringify(g.rows) != JSON.stringify(["slide"]) or not g.wave or g.title() != "なみが はこんで くれるよ":
			_fail("%s esophagus: 行 %s・題「%s」（よこ だけ・なみ の はず）" % [where, g.rows, g.title()])
		if Game.hud.ride_readout() == null:
			_fail("%s esophagus: よみだしが ない（重なりを 見られない）" % where)
		_check_guide_rects(where + " esophagus")
		await _hold(["move_up"], 0.3)
		if g.is_closing() or not g.ticked.is_empty():
			_fail("%s esophagus: ↑（きかない）で てびきが すすんだ" % where)
	var hint := _steered_hint("esophagus")
	await _wait_sim(float(_hint_at("esophagus")) + 5.0)
	if _said_has(hint):
		_fail("%s esophagus: てびきが「よこ」を 言って いる あいだに ヒント「%s」も 出た" % [where, hint])
	if g != null and is_instance_valid(g) and not g.teaching("slide"):
		_fail("%s esophagus: 何も おさないのに てびきの「よこ」が おわった" % where)
	Game.unload_level()
	await get_tree().process_frame
	SaveData.data["tube_skills"] = ["slide"]
	await _start_place_wait("esophagus", 5)
	if Game.hud.get_node_or_null("SteerGuide") != null:
		_fail("%s esophagus: よこを おえた 子に また 出た" % where)
	await _wait_sim(float(_hint_at("esophagus")) + 5.0)
	if not _said_has(hint):
		_fail("%s esophagus: てびきの ない 子に ヒント「%s」が 出ない" % [where, hint])
	Game.unload_level()
	await get_tree().process_frame
	# 4. しょうちょう（よこを おえた 子・タッチ）
	SaveData.set_setting("touch", "on")
	SaveData.data["tube_skills"] = ["slide"]
	await _start_place_wait("intestine", 20)
	g = Game.hud.get_node_or_null("SteerGuide")
	_check_guide(g, true, where + " intestine touch")
	if g != null:
		if JSON.stringify(g.rows) != JSON.stringify(["speed"]) or JSON.stringify(g.texts()) != JSON.stringify(["うえに ひく：はやく すすむ"]):
			_fail("%s intestine: 行 %s・文 %s（はやく だけ・タッチの 文 の はず）" % [where, g.rows, g.texts()])
		_check_guide_rects(where + " intestine touch")
		await _hold(["move_right"], 0.3)
		if g.is_closing():
			_fail("%s intestine: もう やった よこで 消えた" % where)
		await _hold(["move_up"], 0.3)
		if not g.is_closing() or not SaveData.tube_skill_done("speed"):
			_fail("%s intestine: うえで 消えない" % where)
	Game.unload_level()
	await get_tree().process_frame
	SaveData.set_setting("touch", before)
	# 5. 前の セーブ
	_write('{"version":3,"steer_guide_seen":true,"settings":{"volume":0.0,"touch":"off","unlock_all":false}}')
	SaveData.load_data()
	if not SaveData.steer_guide_seen() or SaveData.tube_skill_done("slide") or not SteerGuide.wanted(StageDB.get_stage("vessel")) or SteerGuide.wanted(StageDB.get_stage("mouth")):
		_fail("%s: tube_skills の ない セーブ：%s" % [where, SaveData.data])
	for t in ['{"version":3,"tube_skills":"slide"}', '{"version":3,"tube_skills":["slide",5,null,"turn","slide"]}', '{"version":3,"tube_skills":{"slide":true}}']:
		_write(t)
		SaveData.load_data()
		var ts = SaveData.data.get("tube_skills")
		if not (ts is Array) or ts.size() > 1 or (ts.size() == 1 and ts[0] != "slide"):
			_fail("%s: 型ちがいの tube_skills を 読みまちがえた：%s -> %s" % [where, t, ts])
		SaveData.mark_tube_skill("speed")
		if not SaveData.tube_skill_done("speed"):
			_fail("%s: 型ちがいの セーブの あとで 書けない：%s" % [where, t])
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	_info("tube guide: 行・セーブ・重なり・ヒントの ゆずりあい・前の セーブ を 見た")


func _steered_hint(sid: String) -> String:
	for h in StageDB.get_stage(sid).get("hints", []):
		if h.get("unless", "") == "steered":
			return String(h["text"])
	_fail("tube guide: %s に \"unless\": \"steered\" の ヒントが ない（しらべられない）" % sid)
	return "?"


func _hint_at(sid: String) -> float:
	for h in StageDB.get_stage(sid).get("hints", []):
		if h.has("unless"):
			return float(h["at"])
	return 0.0


func _said_has(t: String) -> bool:
	for s in _said:
		if s[1] == t:
			return true
	return false


## Level の 時間で sec 秒 まつ
func _wait_sim(sec: float) -> void:
	var lvl = Game.level
	while is_instance_valid(lvl) and lvl.elapsed < sec and not lvl.finished:
		await get_tree().physics_frame


## けっかん：だれも おうえん して いない 子にだけ「↑ で おいつこう」の ヒント（"unless": "cheered"）。キーと タッチの 文
func _check_vessel_catch_hint() -> void:
	var where := "vessel catch hint"
	var hk := ""
	var ht := ""
	var at := 0.0
	for h in StageDB.get_stage("vessel").get("hints", []):
		if h.get("unless", "") == "cheered":
			hk = String(h["text"])
			ht = String(h.get("text_touch", ""))
			at = float(h["at"])
	if hk == "" or ht == "":
		_fail("%s: けっかんに \"unless\": \"cheered\" の ヒント（キーと タッチ）が ない" % where)
		return
	for t in [hk, ht]:
		for pr in EpisodeDB.text_problems(t):
			_fail("%s: 「%s」: %s" % [where, t, pr])
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "off")
	SaveData.data["steer_guide_seen"] = true
	SaveData.data["tube_skills"] = SaveData.TUBE_SKILLS.duplicate()
	# だれも おうえん しない（何も おさない）：出る
	await _start_place_wait("vessel", 1)
	await _wait_sim(at + 3.0)
	var cheer = Game.level._mission("cheer")
	if cheer == null or cheer.current != 0:
		_fail("%s: 何も おさないのに おうえんが %s（この しらべが 何も 見て いない）" % [where, cheer.current if cheer != null else "?"])
	if not _said_has(hk):
		_fail("%s: だれも おうえん して いない 子に「%s」が 出ない（%s）" % [where, hk, _said])
	Game.unload_level()
	await get_tree().process_frame
	# もう ひとり おうえん した：出ない
	await _start_place_wait("vessel", 1)
	Game.level._mission("cheer").add(1)
	await _wait_sim(at + 3.0)
	if _said_has(hk):
		_fail("%s: おうえん した 子にも「%s」が 出た" % [where, hk])
	Game.unload_level()
	await get_tree().process_frame
	# もう ↑ を おした（はじめの 1 びょうだけ）：出ない（おいつく ことは もう 知って いる）
	await _start_place_wait("vessel", 1)
	Input.action_press("move_up")
	await _wait_sim(0.6)
	Input.action_release("move_up")
	var up_cheer: int = Game.level._mission("cheer").current
	var h_catch := {}
	for h in StageDB.get_stage("vessel").get("hints", []):
		if h.get("unless", "") == "cheered":
			h_catch = h
	if up_cheer == 0 and not Game.level.hint_dropped(h_catch):
		_fail("%s: ↑ を 0.6 びょう おした（おうえん 0）のに「%s」を まだ 出す つもり（hint_dropped）" % [where, hk])
	await _wait_sim(at + 3.0)
	if _said_has(hk):
		_fail("%s: もう ↑ を おした 子にも「%s」が 出た" % [where, hk])
	Game.unload_level()
	await get_tree().process_frame
	# 出て いる あいだに おうえん した：すぐ（1 びょうで）消える
	await _start_place_wait("vessel", 1)
	await _wait_sim(at + 0.5)
	if not Game.hud.is_busy() or String(Game.hud._msg_label.text).replace("\u2060", "") != hk:
		_fail("%s: %.1f びょうに「%s」が 出て いない（消える しらべが できない）" % [where, at + 0.5, hk])
	Game.level._mission("cheer").add(1)
	await _wait_sim(at + 2.0)
	if Game.hud._msg_panel.visible and String(Game.hud._msg_label.text).replace("\u2060", "") == hk:
		_fail("%s: おうえん した のに「%s」が 1.5 びょう たっても 出た まま" % [where, hk])
	Game.unload_level()
	await get_tree().process_frame
	# タッチ：タッチの 文
	SaveData.set_setting("touch", "on")
	await _start_place_wait("vessel", 1)
	await _wait_sim(at + 3.0)
	if not _said_has(ht):
		_fail("%s: タッチの とき「%s」が 出ない" % [where, ht])
	Game.unload_level()
	await get_tree().process_frame
	SaveData.set_setting("touch", "off")
	_info("vessel catch hint: だれも おうえん しない ときだけ 出る（%.0f 秒）" % at)


## くだの おく：まだ やる ことが のこって いるのに 道の おわりに 来た 子（けっかんで せっけっきゅうを おいこした・何も おさない）。
## 「↓ で もどれるよ」を くりかえし（2 回 いじょう）、それでも おくに いたら 道の はじめへ はこぶ。
##  1. 何も おさない：くりかえしと はこびが ある（前は「まだ やることが あるよ」1 回の あと 何も おきなかった）
##  2. ↑ だけ（てびきと ヒントが 教える こと）：おわれる か、くりかえしと はこびが ある
##  3. タッチの 文。文の きまり
const TUBE_END_SIM := 140.0
func _check_tube_end() -> void:
	var where := "tube end"
	var lv := preload("res://src/level/level.gd")
	for t in [lv.TUBE_END_TEXT, lv.TUBE_END_TEXT_TOUCH, lv.TUBE_END_BACK_TEXT]:
		for pr in EpisodeDB.text_problems(t):
			_fail("%s: 「%s」: %s" % [where, t, pr])
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.data["steer_guide_seen"] = true
	SaveData.data["tube_skills"] = SaveData.TUBE_SKILLS.duplicate()
	for plan in ["none", "up", "touch"]:
		SaveData.set_setting("touch", "on" if plan == "touch" else "off")
		_said.clear()
		await _start_place_wait("vessel", 1)
		var lvl = Game.level
		# しらせは のこって いる ものを 言う（Level.tube_end_text。見なおし 3 の パック B で 前の 決まった 文から かえた）
		var line: String = lvl.tube_end_text(plan == "touch")
		if plan == "up":
			Input.action_press("move_up")
		var says := 0
		while is_instance_valid(lvl) and lvl.elapsed < TUBE_END_SIM and not lvl.finished:
			await get_tree().physics_frame
			says = 0
			for s2 in _said:
				if s2[1] == line:
					says += 1
			if plan != "up" and says >= lv.TUBE_END_SAYS and lvl.tube_end_backs >= 1:
				break
		Input.action_release("move_up")
		var fin: bool = lvl.finished
		var cheer = lvl._mission("cheer")
		var got := "%s: %s %.0f 秒：おわった %s、おうえん %d、「%s」%d 回、はじめへ %d 回" % [where, plan, lvl.elapsed, fin, cheer.current if cheer else -1, line, says, lvl.tube_end_backs]
		if fin and plan == "none":
			_fail("%s（何も おさないで おわった：この しらべが おくを 見て いない）" % got)
		elif not fin and (says < lv.TUBE_END_SAYS or lvl.tube_end_backs < 1):
			_fail("%s（おわれない まま おくで だまって いる）" % got)
		else:
			_info(got)
		Game.unload_level()
		await get_tree().process_frame
	SaveData.set_setting("touch", "off")


## はい（肺）の はじめの ひとこと：ピコの ふきだしで 2 行まで（いま 何を するか だけ。前は 5 行で ミクロごうを かくした）
func _check_intro_lines(place: String) -> void:
	var intro := String(StageDB.get_stage(place)["intro"])
	for touch_on in [false, true]:
		SaveData.set_setting("touch", "on" if touch_on else "off")
		await _start_place_wait(place, 1)
		var n := -1
		for i in 120:
			await get_tree().process_frame
			if Game.hud._msg_panel.visible and String(Game.hud._msg_label.text).replace("\u2060", "") == intro:
				# いちばん ひろい はばで 何行か（ふきだしは 船を よける ときに せまく なって 行が ふえる。その ときは 船に かからない）
				n = Game.hud.msg_lines(intro)
				break
		if n < 0:
			_fail("%s intro: はじめの ひとことが 出ない" % place)
		elif n > 2:
			_fail("%s intro（touch=%s）: ふきだしで %d 行（2 行まで）：%s" % [place, touch_on, n, intro])
		else:
			_info("%s intro（touch=%s）: %d 行" % [place, touch_on, n])
		Game.unload_level()
		await get_tree().process_frame
	SaveData.set_setting("touch", "off")



## カルテの 場面の くだ（しょくどう・しょうちょう）：くだの てびきが 出る ときは 出て、よみだし・ふだ・ミッション・ピコに
## 重ならない（はじまって 0.5 びょう と 3 びょう。よみだしは あとから できる）
func _check_episode_guide(sid: String) -> void:
	if Game.episode.is_empty() or not SteerGuide.is_tube(StageDB.get_stage(sid)):
		return
	var lvl = Game.level
	var where := "%s scene %d %s てびき" % [Game.episode["id"], Game.scene_index, sid]
	var want: Array = SteerGuide.new_tube_rows(Game.level.stage)
	var g = Game.hud.get_node_or_null("SteerGuide") if Game.hud != null else null
	if want.is_empty() != (g == null):
		_fail("%s: 出る はず %s・出て いる %s" % [where, not want.is_empty(), g != null])
		return
	if g == null:
		_info("%s: 出ない（もう おえた）" % where)
		return
	if JSON.stringify(g.rows) != JSON.stringify(want):
		_fail("%s: 行 %s（%s の はず）" % [where, g.rows, want])
	for sec in [0.5, 3.0]:
		while is_instance_valid(lvl) and lvl == Game.level and lvl.elapsed < sec:
			await get_tree().physics_frame
		if not is_instance_valid(lvl) or lvl != Game.level or not is_instance_valid(g) or not g.is_inside_tree() or g.is_closing():
			return
		_check_guide_rects("%s %.1fs" % [where, sec])
	_info("%s: 行 %s・%s" % [where, g.rows, "よみだし あり" if Game.hud.ride_readout() != null else "よみだし なし"])


# ---------------------------------------------------------------- UI 順 2 の 絵（ハート・ほし・しるし・はんこ など。記録 12 章）
const UI2_ART: Array[String] = ["heart_full", "heart_empty", "star_full", "star_empty", "mission_dot_todo", "mission_dot_done",
	"icon_pause", "ribbon_card", "icon_lock", "icon_karte", "guess_marker_pink", "guess_marker_mint", "guess_marker_yellow",
	"guess_marker_done", "karte_clip", "stamp_pattern_a", "stamp_pattern_b", "stamp_pattern_c", "stamp_pattern_d",
	"stamp_pattern_e", "stamp_pattern_f", "stamp_kansei", "result_banner"]
## UI 順 3 の 絵（タッチ・はなしの 見出し・カルテの 見出しの しるし・とおる 遊びの スタンプ。記録 15 章。shot.gd の +noart と 同じ 名前）
const UI3_ART: Array[String] = ["touch_stick_base", "touch_stick_knob", "touch_button_medicine", "touch_button_dash", "talk_banner",
	"karte_icon_what", "karte_icon_why", "karte_icon_next", "stamp_pass_wave_1", "stamp_pass_wave_2", "stamp_pass_wave_3",
	"stamp_pass_drop_1", "stamp_pass_drop_2", "stamp_pass_drop_3"]
const TouchCtl := preload("res://src/ui/touch_controls.gd")
var _ui_art_seen: Dictionary = {}   # 絵の 名前 -> 受け口で 出た 回数（絵の ある ほうの 走り）


## 受け口ごとに：絵が あれば 絵を 使う（コードの 絵では ない）、絵が 無い ときは いまの コードの 絵、どちらでも 箱
## （ハート・HUD の hud_rects()・ミッションの 文・よそうの しるし・カルテの 行・カルテの 紙の 高さ など）が 同じ。
## 絵は ファイルより 大きく 描かない。はんこ・クリップ・はなまるは 字に かからない。はんこは その 話の げんいんの タイプ
func _check_ui_art() -> void:
	_info("=== ui art (pass 2・3) ===")
	for n in UI2_ART + UI3_ART:
		if T.art(n) == null:
			_fail("ui art: %s が 無い（godot/assets/ui/%s.png）" % [n, n])
	_ui_art3_tiers_differ()
	_ui_art_seen.clear()
	var on := await _ui_art_run(false)
	T.art_off.assign(UI2_ART + UI3_ART)
	var off := await _ui_art_run(true)
	T.art_off.clear()
	for k in on.keys():
		if not off.has(k):
			_fail("ui art: %s が 絵の 無い ときに ない" % k)
		elif str(on[k]) != str(off[k]):
			_fail("ui art: %s が 絵で 変わった（絵なし %s → 絵 %s）" % [k, off[k], on[k]])
	for n in UI2_ART + UI3_ART:
		if not _ui_art_seen.has(n):
			_fail("ui art: %s を どの 受け口も 出して いない" % n)
	_info("ui art: %d boxes same with and without pictures; pictures shown: %s" % [on.size(), ", ".join(PackedStringArray(_ui_art_seen.keys()))])
	Game.show_title()
	await get_tree().process_frame
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)


## 絵の ある 走り（off＝false）と 無い 走り。くらべる 箱を 返す。絵の ある・無い を 受け口ごとに 見る
func _ui_art_run(off: bool) -> Dictionary:
	var box := {}
	var tag := "（絵なし）" if off else ""
	# ほし（カルテ 38・カルテえらびの 行 12・右の 札 20）
	for r in [38.0, 12.0, 20.0]:
		var c := T.stars([true, false, true], r)
		add_child(c)
		if (c.name == "StarsArt") == off:
			_fail("ui art: ほし r %.0f が %s" % [r, "絵の まま" if off else "コードの ほし（絵を 使って いない）"])
		box["stars r%.0f" % r] = c.get_combined_minimum_size()
		await _ui_art_star_parts(c, r, off)
		_ui_art_sizes(c)
		c.free()
	# HUD（くち の 場所だけ）：ハート・ポーズ・ミッションの しるし
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	Game.start_stage("mouth")
	var lvl = Game.level
	var waited := 0
	while not lvl.started and waited < 900:
		await get_tree().process_frame
		waited += 1
	var hud = Game.hud
	await get_tree().process_frame
	if (hud._heart_art.size() == 2) == off or (hud._heart_box.has_meta("ui_art")) == off:
		_fail("ui art: HUD の ハートが %s" % ("絵の まま" + tag if off else "コードの ハート"))
	await _ui_art_heart_parts(hud, off, box)
	var pause_art = hud._pause_btn.get_node_or_null("PauseArt")
	var bar_nodes: Array = hud._pause_btn.get_children().filter(func(k): return k is ColorRect)
	var bars: int = bar_nodes.size()
	if (pause_art != null) == off or bars != (2 if off else 0):
		_fail("ui art: ポーズの しるしが ちがう%s（絵 %s・棒 %d）" % [tag, pause_art != null, bars])
	# しるしは ボタンの まん中。棒は 見える こい 色（T.INK）
	var pbc: Vector2 = hud._pause_btn.get_global_rect().get_center()
	var sign_r := Rect2()
	if pause_art != null:
		sign_r = (pause_art as Control).get_global_rect()
	for b in bar_nodes:
		var br: Rect2 = (b as Control).get_global_rect()
		sign_r = br if not sign_r.has_area() else sign_r.merge(br)
		if not (b as ColorRect).is_visible_in_tree() or not (b as ColorRect).color.is_equal_approx(T.INK) or (b as CanvasItem).modulate.a < 1.0 or br.size.x < 4.0 or br.size.y < 20.0:
			_fail("ui art: ポーズの 棒が 見えない%s（色 %s・%s）" % [tag, (b as ColorRect).color.to_html(), br])
	if sign_r.has_area() and sign_r.get_center().distance_to(pbc) > 1.5:
		_fail("ui art: ポーズの しるしが ボタンの まん中で ない%s（しるし %s・ボタンの まん中 %s）" % [tag, sign_r.get_center(), pbc])
	for step in 2:
		if step == 1 and not lvl.missions.is_empty():
			lvl.missions[0].current = lvl.missions[0].count
			lvl.missions[0].done = true
			lvl.missions_changed.emit()
			await get_tree().process_frame
		await get_tree().process_frame
		var rows: Array = hud._mission_box.get_children().filter(func(k): return not k.is_queued_for_deletion())
		for i in rows.size():
			var mark: Control = rows[i].get_node("Mark")
			var pic = mark.get_node_or_null("MarkArt")
			var want := T.art("mission_dot_done" if lvl.missions[i].done else "mission_dot_todo")
			if off and (pic != null or mark.self_modulate.a < 1.0):
				_fail("ui art: ミッション %d の しるしが 絵の まま%s" % [i, tag])
			elif not off and (pic == null or pic.texture != want or mark.self_modulate.a != 0.0):
				_fail("ui art: ミッション %d の しるしが %s の 絵で ない" % [i, "done" if lvl.missions[i].done else "todo"])
			elif not off:
				# 絵は 見えなく した 字「○」「●」の まん中（左の 余白 ＋ 字の 幅の 半分、1 行目の 高さの まん中）
				var ml := mark as Label
				var gw: float = ml.get_theme_font("font").get_string_size(ml.text.strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, ml.get_theme_font_size("font_size")).x
				var gc := ml.get_global_rect().position + Vector2(ml.get_theme_stylebox("normal").get_margin(SIDE_LEFT) + gw * 0.5, ml.size.y * 0.5)
				var pc: Vector2 = (pic as Control).get_global_rect().get_center()
				if pc.distance_to(gc) > 2.0:
					_fail("ui art: ミッション %d の しるしの 絵が 字の 所に ない（絵の まん中 %s・字の まん中 %s）" % [i, pc, gc])
			box["mission %d.%d mark" % [step, i]] = mark.get_global_rect()
			box["mission %d.%d text" % [step, i]] = [hud._mission_labels[i].get_global_rect(), hud._mission_labels[i].get_line_count()]
	var hr: Dictionary = hud.hud_rects()
	for k in ["hearts", "title", "pause", "missions"]:
		box["hud_rects " + k] = hr.get(k, Rect2())
	if not off:
		_ui_art_sizes(hud)
	# よそうの しるし（1〜3 話）：色の 絵・考えた あとの 絵・えらんだ 絵
	for id in ["ep01", "ep02", "ep03"]:
		Game.start_episode(id, "guess")
		var scr = await _ui_art_unlocked()
		var choices: Array = EpisodeDB.get_episode(id)["guess"]["choices"]
		for i in choices.size():
			var m: Button = scr.marks[choices[i]["place"]]
			var sb := m.get_theme_stylebox("normal")
			var want_name: String = "guess_marker_%s" % ["pink", "mint", "yellow"][i % 3]
			if off != (not sb is StyleBoxTexture):
				_fail("ui art: %s よそうの しるし %d が %s" % [id, i, "絵の まま" + tag if off else "コードの 丸"])
			elif not off and (sb as StyleBoxTexture).texture != T.art(want_name):
				_fail("ui art: %s よそうの しるし %d の 色の 絵が ちがう（%s の はず）" % [id, i, want_name])
			# しるしの 位置は 同じ。大きさは 絵なら MARK（72×72）。コードの 丸は ボタンの 字と 余白で 74×72 に なって いた（前から）
			box["%s mark %d" % [id, i]] = m.position
			if not off and not m.size.is_equal_approx(Vector2(scr.MARK, scr.MARK)):
				_fail("ui art: %s よそうの しるし %d の 絵が %s（%.0f×%.0f の はず）" % [id, i, m.size, scr.MARK, scr.MARK])
			box["%s choice %d" % [id, i]] = scr.buttons[choices[i]["place"]].get_global_rect()
		if not off:
			_ui_art_sizes(scr)
		# はずれ（go で ない）を えらぶ → 考えた あとの 絵。go を えらぶ → その 色の 絵の まま 1.2 倍
		for want_go in [false, true]:
			for i in choices.size():
				if choices[i].get("go", false) == want_go and not scr.buttons[choices[i]["place"]].disabled:
					scr = await _ui_art_unlocked()
					scr.choose(choices[i]["place"])
					await get_tree().process_frame
					var m: Button = scr.marks[choices[i]["place"]]
					var dsb := m.get_theme_stylebox("disabled")
					var want := T.art("guess_marker_%s" % ["pink", "mint", "yellow"][i % 3] if want_go else "guess_marker_done")
					if not off and (not dsb is StyleBoxTexture or (dsb as StyleBoxTexture).texture != want):
						_fail("ui art: %s %s の しるしの 絵が ちがう" % [id, "えらんだ" if want_go else "考えた あと"])
					box["%s %s mark" % [id, "go" if want_go else "done"]] = [m.position, m.scale]
					break
	# カルテえらび：まだの 行の 錠、行の ほし
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.record_clear("ep01")
	Game.show_episode_select()
	var sel = await _ui_art_unlocked()
	for id in sel.rows.keys():
		var lock_art = sel.rows[id].find_child("LockArt", true, false)
		if (lock_art != null) != (not off and not SaveData.is_unlocked(id)):
			_fail("ui art: カルテえらびの %s の 錠が ちがう%s" % [id, tag])
		var lock_dot = sel.rows[id].find_child("LockDot", true, false)
		if (lock_dot != null) != (off and not SaveData.is_unlocked(id)):
			_fail("ui art: カルテえらびの %s の 灰色の 円が ちがう%s" % [id, tag])
		elif lock_dot != null and ((lock_dot as Control).get_signal_connection_list("draw").is_empty() or not (lock_dot as Control).is_visible_in_tree()):
			_fail("ui art: カルテえらびの %s の 灰色の 円を 描いて いない%s" % [id, tag])
		box["select row " + id] = sel.rows[id].get_global_rect()
		box["select row min " + id] = sel._row_boxes[id].get_combined_minimum_size()
	if (sel.rows["ep01"].find_child("StarsArt", true, false) != null) == off:
		_fail("ui art: カルテえらびの 行の ほしが ちがう%s" % tag)
	box["select panel"] = sel._panel.get_global_rect()
	if not off:
		_ui_art_sizes(sel)
	# ものしりカード：見出しの リボン（字の 色は こく、字の 箱は 動かない）
	var cf = load("res://src/ui/cards_found.gd").new()
	cf.setup("mouth", ["mushiba"])
	Game._set_screen(cf)
	cf = await _ui_art_unlocked()
	cf.open(0)
	for i in 30:
		await get_tree().process_frame
	if cf.popup == null:
		_fail("ui art: ものしりカードが 開かない")
	else:
		var tagl: Label = null
		for l in cf.popup.find_children("*", "Label", true, false):
			if (l as Label).text == "ものしりカード":
				tagl = l
		var rib = tagl.get_node_or_null("RibbonArt") if tagl != null else null
		if tagl == null or (rib != null) == off:
			_fail("ui art: カードの 見出しの リボンが ちがう%s" % tag)
		elif not off and tagl.get_theme_color("font_color").get_luminance() > 0.45:
			_fail("ui art: リボンの 上の 字の 色が うすい（%s）" % tagl.get_theme_color("font_color").to_html(false))
		if tagl != null:
			box["card tag"] = [tagl.position, tagl.size]
			box["card title"] = tagl.get_parent().get_child(tagl.get_index() + 1).position
		if not off:
			_ui_art_sizes(cf.popup)
		cf.popup.close()
		for i in 20:
			await get_tree().process_frame
	# カルテ（どの 話も）：紙の クリップ・げんいんの はんこ（タイプに 合う）・はなまる。紙の 高さは 変わらない
	for id in EpisodeDB.ids():
		var ep := EpisodeDB.get_episode(id)
		SaveData.record_clear(id)   # ほしの 段の「カルテ かんせい！」（はなまる）を 出す
		Game.start_episode(id, "karte", 0)
		var k = await _ui_art_unlocked()
		k._go(1)
		for i in 3:
			await get_tree().process_frame
		var paper: Control = k._vb.get_child(0)
		box["%s paper" % id] = [paper.size, k.panel.get_combined_minimum_size()]
		var clip = paper.find_child("ClipArt", true, false)
		var stamps: Array = paper.find_children("StampArt", "TextureRect", true, false)
		var keys: Array = stamps.map(func(st): return st.get_meta("pattern", ""))
		if (clip != null) == off:
			_fail("ui art: %s カルテの クリップが ちがう%s" % [id, tag])
		_ui_art3_karte_icons(paper, id, off, box)
		if off and not stamps.is_empty():
			_fail("ui art: %s はんこが 絵の まま%s" % [id, tag])
		elif not off and keys != Array(EpisodeDB.patterns(ep)):
			_fail("ui art: %s はんこの タイプが %s（%s の はず）" % [id, keys, EpisodeDB.patterns(ep)])
		if not off:
			for msg in _ui_art_stamp_problems(paper, id):
				_fail(msg)
			if clip != null:
				var cr: Rect2 = clip.get_global_rect()
				var metal := Rect2(cr.position + Vector2(cr.size.x * 7.0 / 320.0, cr.size.y * 29.0 / 120.0), Vector2(cr.size.x * 306.0 / 320.0, cr.size.y * 62.0 / 120.0))
				_ui_art_clear(metal, paper, "%s クリップ" % id)
				if not k.panel.get_global_rect().encloses(metal):
					_fail("ui art: %s クリップが カードの 外" % id)
			_ui_art_sizes(k)
		k._go(3)
		for i in 45:
			await get_tree().process_frame
		var kansei = k.find_child("KanseiArt", true, false)
		if (kansei != null) == off:
			_fail("ui art: %s はなまるが ちがう%s" % [id, tag])
		if kansei != null and not off:
			_ui_art_clear(kansei.get_global_rect(), k.panel, "%s はなまる" % id)
			if not k.panel.get_global_rect().encloses(kansei.get_global_rect()):
				_fail("ui art: %s はなまるが カードの 外" % id)
			_ui_art_sizes(k)
		box["%s stars panel" % id] = k.panel.get_combined_minimum_size()
	# 1〜3 話に 無い タイプ（B・D・F）の はんこも 出るか（同じ 紙を ほかの タイプで 作る）。
	# ひとことは みじかい もの（下の「長い ひとこと」は わざと 30 字の 長い ひとことで、しらべが それを 見つけるか 見る。
	# 見出しを「おぼえて おこう」に みじかく してから、D・F の 既定の ひとことは 入る）
	var sheet_cases: Array = []
	for pat in ["B・D", "F"]:
		var fake := EpisodeDB.get_episode("ep01").duplicate(true)
		fake["pattern"] = pat
		fake["karte"]["pattern_msg"] = {}
		for kk in pat.split("・"):
			fake["karte"]["pattern_msg"][kk] = "まいにちの つみかさねが だいじ"
		sheet_cases.append(["タイプ " + pat, fake, false])
	var long := EpisodeDB.get_episode("ep01").duplicate(true)
	long["pattern"] = "D・F"
	long["karte"]["pattern_msg"] = {"D": "てきを たおすだけが なおす ことじゃ ないんだよ！", "F": "がまんしないで はやく おとなと おいしゃさんへ！"}
	sheet_cases.append(["長い ひとこと D・F", long, true])
	for case in sheet_cases:
		var sh := KarteSheet.build(case[1])
		sh.theme = Game.theme
		add_child(sh)
		await get_tree().process_frame
		await get_tree().process_frame
		var pat: String = case[1]["pattern"]
		var fk: Array = sh.find_children("StampArt", "TextureRect", true, false).map(func(st): return st.get_meta("pattern", ""))
		if fk != ([] if off else Array(pat.split("・"))):
			_fail("ui art: %s の はんこが %s%s" % [case[0], fk, tag])
		if not off:
			var probs := _ui_art_stamp_problems(sh, case[0])
			if case[2]:
				# わざと 入らない 紙：しらべが 見つけなければ しらべが こわれて いる
				if probs.is_empty():
					_fail("ui art: はんこの しらべが %s（入らない はず）を 見のがした" % case[0])
				else:
					_info("ui art: %s は 入らない（しらべが 見つけた：%s）" % [case[0], probs[0]])
			else:
				for msg in probs:
					_fail(msg)
			_ui_art_sizes(sh)
		if not case[2]:
			box["sheet %s" % pat] = sh.get_combined_minimum_size()
		sh.queue_free()
	# ずかん：見出し「カルテ」の しるし
	Game.show_zukan()
	var zk = await _ui_art_unlocked()
	var ic = zk.find_child("KarteIconArt", true, false)
	if (ic != null) == off:
		_fail("ui art: ずかんの カルテの しるしが ちがう%s" % tag)
	if ic != null:
		_ui_art_clear(ic.get_global_rect(), zk, "ずかんの カルテの しるし")
		_ui_art_sizes(zk)
	await _ui_art3_touch(off, box)
	await _ui_art3_guide(off, box)
	await _ui_art3_talk(off, box)
	await _ui_art3_stamps(off, box)
	return box


# ---------------------------------------------------------------- UI 順 3 の 絵の 受け口（記録 15 章）
## node を 描きなおさせて、さいごの 1 回に 描いた ものを 返す。まいコマ 描きなおす ノード（タッチの ボタン・みちの ちずの
## 船の 層・よみだしの しるし）は、_ui_art_drawn の 2 コマの あいだに 2〜3 回 描いて 同じ ものが 何回ぶんも 入る：
## 描く たびに しるし（draw の シグナル）を 入れて 区切り、さいごの 空で ない 1 回ぶんを 返す
func _ui_art_drawn1(node: CanvasItem) -> Array:
	node.set_meta("ui_drawn", [])
	var cut := func(): (node.get_meta("ui_drawn") as Array).append({"cut": true})
	node.draw.connect(cut)
	node.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	node.draw.disconnect(cut)
	var all: Array = node.get_meta("ui_drawn")
	node.remove_meta("ui_drawn")
	var out: Array = []
	var seg: Array = []
	for d in all + [{"cut": true}]:
		if d.has("cut"):
			if not seg.is_empty():
				out = seg
			seg = []
		else:
			seg.append(d)
	return out


## 絵の 見える ところ（アルファ 0.06 より こい）の 幅 ÷ 絵の 幅
func _ui_art3_ink_w(tex: Texture2D) -> float:
	var im: Image = tex.get_image()
	if im.is_compressed():
		im.decompress()
	var lo := im.get_width()
	var hi := -1
	for y in im.get_height():
		for x in im.get_width():
			if im.get_pixel(x, y).a > 0.06:
				lo = mini(lo, x)
				hi = maxi(hi, x)
	return float(hi - lo + 1) / float(im.get_width()) if hi >= lo else 0.0


## 絵の 見える 画素の 数（アルファ 0.5 より こい）
func _ui_art3_ink_px(tex: Texture2D) -> float:
	var im: Image = tex.get_image()
	if im.is_compressed():
		im.decompress()
	var n := 0
	for y in im.get_height():
		for x in im.get_width():
			n += 1 if im.get_pixel(x, y).a > 0.5 else 0
	return float(n)


## スタンプの 3 段は 色 だけで なく 形（外形）でも 見分けられる：段ごとの 絵の 形（アルファ）の ちがう 画素が 5 ％ いじょう
func _ui_art3_tiers_differ() -> void:
	for kind in ["wave", "saliva"]:
		var masks: Array = []
		for tier in [1, 2, 3]:
			var tex := RouteLine.stamp_art(kind, tier)
			if tex == null:
				return
			var im: Image = tex.get_image()
			if im.is_compressed():
				im.decompress()
			var m := PackedByteArray()
			for y in im.get_height():
				for x in im.get_width():
					m.append(1 if im.get_pixel(x, y).a > 0.5 else 0)
			masks.append(m)
		for pair in [[0, 1], [1, 2], [0, 2]]:
			var a: PackedByteArray = masks[pair[0]]
			var b: PackedByteArray = masks[pair[1]]
			var diff := 0
			var uni := 0
			for i in mini(a.size(), b.size()):
				diff += 1 if a[i] != b[i] else 0
				uni += 1 if a[i] + b[i] > 0 else 0
			var share := float(diff) / float(maxi(uni, 1))
			if a.size() != b.size() or share < 0.05:
				_fail("ui art: スタンプ %s の 段 %d と %d の 絵の 形が ほとんど 同じ（ちがい %.1f ％。色 だけで 見分ける ことに なる）" % [kind, pair[0] + 1, pair[1] + 1, share * 100.0])


## カルテの 紙の 3 つの 見出しの しるし（karte_icon_what／why／next）：絵が あれば 見出しの 字の 左に 24 px で 3 つ、字に
## かからない・見出しの 行の 高さの 中。絵が 無ければ 出ない。見出しの 行の 高さ（紙の 高さ）は 同じ
func _ui_art3_karte_icons(paper: Control, id: String, off: bool, box: Dictionary) -> void:
	var icons: Array = paper.find_children("HeadIcon", "TextureRect", true, false)
	if icons.size() != (0 if off else 3):
		_fail("ui art: %s カルテの 見出しの しるしが %d こ（%d の はず）" % [id, icons.size(), 0 if off else 3])
	var keys: Array = icons.map(func(i): return i.get_meta("key", ""))
	if not off and keys != Array(KarteSheet.KEYS):
		_fail("ui art: %s カルテの 見出しの しるしの 順が %s" % [id, keys])
	for ic in icons:
		var tr := ic as TextureRect
		var key := String(tr.get_meta("key", ""))
		var r := tr.get_global_rect()
		if tr.texture != T.art("karte_icon_%s" % key):
			_fail("ui art: %s カルテの 見出しの しるし %s の 絵が ちがう" % [id, key])
		if not r.size.is_equal_approx(Vector2(KarteSheet.HEAD_ICON, KarteSheet.HEAD_ICON)):
			_fail("ui art: %s カルテの 見出しの しるし %s が %s（%.0f px の はず）" % [id, key, r.size, KarteSheet.HEAD_ICON])
		_ui_art_clear(r, paper, "%s 見出しの しるし %s" % [id, key])
		var head := tr.get_parent().get_child(tr.get_index() + 1) as Label
		if head == null or head.text != KarteSheet.HEADS[KarteSheet.KEYS.find(key)]:
			_fail("ui art: %s カルテの 見出しの しるし %s の 右が その 見出しで ない" % [id, key])
		elif r.end.x > head.get_global_rect().position.x or r.position.y < head.get_global_rect().position.y - 0.5 or r.end.y > head.get_global_rect().end.y + 0.5:
			_fail("ui art: %s カルテの 見出しの しるし %s が 見出しの 行から はみ出す（しるし %s・見出し %s）" % [id, key, r, head.get_global_rect()])
	# 見出しの 行の 高さと たての 位置（しるしを 足しても 行は のびない）
	for l in paper.find_children("*", "Label", true, false):
		var k := KarteSheet.HEADS.find((l as Label).text)
		if k >= 0:
			var hr := (l as Label).get_global_rect()
			box["%s head %d y/h" % [id, k]] = [snappedf(hr.position.y, 0.1), snappedf(hr.size.y, 0.1)]


## タッチの スティックと ボタン（い（胃）の 場所だけ・タッチ あり）：絵が あれば 絵 4 まい（丸は コードの 丸と 同じ 大きさ・
## 同じ まん中）、無ければ 前からの コードの 丸。button_rects() は 同じ。さわって いない ときは うすく、さわると こく。
## 台は 下の 場面が 見える こさ。おくすりは shot_alpha で うすく なり 0 で 描かない、ふくらんでも ファイルより 大きく 描かない。
## 字（おくすり・ダッシュ）は どちらでも 出る：絵の ときは 下の ふちの 名札で、絵の しるし（あわ・山がた）に かからない
func _ui_art3_touch(off: bool, box: Dictionary) -> void:
	var tag := "（絵なし）" if off else ""
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "on")
	Game.start_stage("stomach")
	var lvl = Game.level
	var waited := 0
	while not lvl.started and waited < 900:
		await get_tree().process_frame
		waited += 1
	var tc = Game.touch_controls
	if tc == null or not is_instance_valid(tc) or not tc.visible:
		_fail("ui art: タッチの ボタンが 出ない%s" % tag)
		SaveData.set_setting("touch", "off")
		return
	lvl.set_physics_process(false)
	lvl.set_process(false)           # Level._process の _touch_buttons が まいコマ offer_shot・offer_dash・pulse_on を 決めなおす
	tc.set_process(false)
	tc.offer_shot = true
	tc.offer_dash = true
	tc.shot_alpha = 1.0
	tc.pulse_on = false
	tc.pulse = 0.0
	tc.glow = 0.0
	tc.ghost_on = false
	var rects: Dictionary = tc.button_rects()
	box["touch rects"] = rects
	# [絵の 名前, まん中, コードの 丸の 直径]
	var want: Array = [["touch_stick_base", tc._stick_home(), TouchCtl.STICK_R * 2.0], ["touch_stick_knob", tc._stick_home(), TouchCtl.KNOB_R * 2.0],
		["touch_button_medicine", tc._action_center(), 150.0], ["touch_button_dash", tc._dash_center(), 100.0]]
	var idle: Array = await _ui_art_drawn1(tc)
	var pics: Array = idle.filter(func(d): return d.has("tex"))
	var words: Array = idle.filter(func(d): return d.has("word")).map(func(d): return d["word"])
	if not words.has(TouchCtl.SHOT_WORD) or not words.has("ダッシュ"):
		_fail("ui art: タッチの ボタンの 字が 出て いない%s（%s）" % [tag, words])
	if off:
		if not pics.is_empty() or not tc.plate_rects().is_empty():
			_fail("ui art: タッチの ボタンが 絵の まま（絵なし）")
	else:
		if pics.size() != want.size():
			_fail("ui art: タッチの 絵が %d まい（%d の はず）" % [pics.size(), want.size()])
		var idle_a := {}
		for w in want:
			var tex := T.art(w[0])
			var got: Array = pics.filter(func(d): return d["tex"] == tex)
			if got.size() != 1:
				_fail("ui art: タッチの 絵 %s を %d かい 描いた" % [w[0], got.size()])
				continue
			var rr: Rect2 = got[0]["rect"]
			var ink_d := rr.size.x * _ui_art3_ink_w(tex)
			if rr.get_center().distance_to(w[1]) > 0.5 or not is_equal_approx(rr.size.x, rr.size.y):
				_fail("ui art: タッチの 絵 %s の 位置が ちがう（%s。まん中 %s の はず）" % [w[0], rr, w[1]])
			if ink_d < float(w[2]) - 1.0 or ink_d > float(w[2]) + 5.0:
				_fail("ui art: タッチの 絵 %s の 丸が コードの 丸と ちがう 大きさ（絵の 丸 %.1f px・コードの 丸 %.0f px）" % [w[0], ink_d, w[2]])
			idle_a[w[0]] = (got[0]["mod"] as Color).a
		if float(idle_a.get("touch_stick_base", 1.0)) > 0.5:
			_fail("ui art: スティックの 台が こい（%.2f。下の 場面が 見えない）" % idle_a.get("touch_stick_base", 1.0))
		# 名札：ボタンの 四角の 中・絵の しるしの 下
		var plates: Dictionary = tc.plate_rects()
		for key in ["action", "dash"]:
			if not plates.has(key):
				_fail("ui art: タッチの %s の 名札が ない" % key)
				continue
			var pr: Rect2 = plates[key]
			var br: Rect2 = rects[key]
			var rad := 76.5 if key == "action" else 51.5
			var sign_end: float = br.get_center().y + rad * float(TouchCtl.SIGN_END[key])
			if not br.encloses(pr):
				_fail("ui art: タッチの %s の 名札が ボタンの 四角の 外（名札 %s・ボタン %s）" % [key, pr, br])
			if pr.position.y < sign_end:
				_fail("ui art: タッチの %s の 名札が 絵の しるしに かかる（名札の 上 %.1f・しるしの 下 %.1f）" % [key, pr.position.y, sign_end])
		# さわって いる：4 まいとも こく なる
		tc._stick_touch = 1
		tc._stick_center = tc._stick_home()
		tc._action_touch = 2
		tc._dash_touch = 3
		var held: Array = await _ui_art_drawn1(tc)
		for w in want:
			var tex := T.art(w[0])
			var got: Array = held.filter(func(d): return d.has("tex") and d["tex"] == tex)
			var a := (got[0]["mod"] as Color).a if got.size() == 1 else -1.0
			if a < float(idle_a.get(w[0], 9.0)) + 0.05:
				_fail("ui art: タッチの 絵 %s が さわっても こく ならない（%.2f → %.2f）" % [w[0], idle_a.get(w[0], -1.0), a])
		tc._stick_touch = -1
		tc._action_touch = -1
		tc._dash_touch = -1
		# ふくらみ（いま うてるよ）：絵ごと 大きく なる。いちばん 大きい ときも ファイルより 大きく ない
		tc.pulse_on = true
		tc.pulse = 1.0
		var big: Array = await _ui_art_drawn1(tc)
		var shot_tex := T.art("touch_button_medicine")
		var bg: Array = big.filter(func(d): return d.has("tex") and d["tex"] == shot_tex)
		var idle_shot: Array = pics.filter(func(d): return d["tex"] == shot_tex)
		if bg.size() != 1 or idle_shot.size() != 1:
			_fail("ui art: ふくらんだ おくすりの 絵を %d かい 描いた" % bg.size())
		else:
			var grow: float = (bg[0]["rect"] as Rect2).size.x / (idle_shot[0]["rect"] as Rect2).size.x
			if absf(grow - (1.0 + TouchCtl.PULSE_SCALE)) > 0.01 or (bg[0]["rect"] as Rect2).size.x > shot_tex.get_width():
				_fail("ui art: おくすりの 絵の ふくらみが ちがう（%.3f 倍・%.0f px。ファイル %d px）" % [grow, (bg[0]["rect"] as Rect2).size.x, shot_tex.get_width()])
		# 黄色い わは 画面の はしで 切れない（いちばん ふくらんだ ときも 外の ふちが 画面の 中）・ほそく なりすぎない。
		# 前は 外の ふちが 右と 下で 4.5 px 出て、わの 右がわが 欠けて 見えた（ブラウザの タッチで 見つかった）
		var rings: Array = big.filter(func(d): return d.has("ring"))
		if rings.size() != 1:
			_fail("ui art: ふくらんだ おくすりの 黄色い わを %d かい 描いた" % rings.size())
		else:
			var rc: Vector2 = rings[0]["ring"]
			var ro: float = rings[0]["outer"]
			var edge: float = minf(tc.size.x - (rc.x + ro), tc.size.y - (rc.y + ro))
			if edge < 2.0 or float(rings[0]["w"]) < 4.0:
				_fail("ui art: おくすりの 黄色い わが 画面の はしで 切れる／ほそい（はしまで %.1f px・ふとさ %.1f px）" % [edge, rings[0]["w"]])
			else:
				_info("ui art: おくすりの 黄色い わ：はしまで %.1f px・ふとさ %.1f px（いちばん ふくらんだ とき）" % [edge, rings[0]["w"]])
		_ui_art_sizes(tc)
		tc.pulse_on = false
		tc.pulse = 0.0
		# うすく 消える：shot_alpha 0.5 で 半分の こさ、0 で 描かない。ダッシュを 出さない 場面では ダッシュの 絵も 名札も 描かない
		tc.shot_alpha = 0.5
		var half: Array = (await _ui_art_drawn1(tc)).filter(func(d): return d.has("tex") and d["tex"] == shot_tex)
		if half.size() != 1 or absf((half[0]["mod"] as Color).a - float(idle_a.get("touch_button_medicine", 0.0)) * 0.5) > 0.01:
			_fail("ui art: おくすりの 絵が shot_alpha で うすく ならない")
		tc.shot_alpha = 0.0
		tc.offer_dash = false
		var gone: Array = await _ui_art_drawn1(tc)
		if gone.any(func(d): return d.has("tex") and (d["tex"] == shot_tex or d["tex"] == T.art("touch_button_dash"))) or gone.any(func(d): return d.has("word")):
			_fail("ui art: 出さない ボタンの 絵か 字を 描いて いる（%s）" % [gone.map(func(d): return d.get("word", (d["tex"] as Texture2D).resource_path.get_file() if d.has("tex") else "?"))])
	tc.offer_shot = true
	tc.offer_dash = true
	tc.shot_alpha = 1.0
	tc.set_process(true)
	lvl.set_process(true)
	lvl.set_physics_process(true)
	SaveData.set_setting("touch", "off")
	Game.show_title()
	await get_tree().process_frame


## そうじゅうの てびき（口・タッチ・まっさらな セーブ）の「うつ」の 行：本物の ボタンが 絵の ときは 同じ 絵（touch_button_medicine）を
## 小さく（丸は コードの まると 同じ 30 px・行の まん中・絵に 色を かけない）、無ければ 前からの 水色の まる。てびきの 箱は 同じ。
## 光る とき（いま うてるよ）も 絵は そのまま（黄色い まるに かえない）
func _ui_art3_guide(off: bool, box: Dictionary) -> void:
	var tag := "（絵なし）" if off else ""
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "on")
	Game.start_stage("mouth")
	var lvl = Game.level
	var waited := 0
	while not lvl.started and waited < 900:
		await get_tree().process_frame
		waited += 1
	var g = Game.hud.get_node_or_null("SteerGuide")
	var icon := g.find_child("FireIcon", true, false) as Control if g != null else null
	if g == null or not g.touch or not g.fire or icon == null:
		_fail("ui art: 口の タッチの てびきに うつ 行が ない%s" % tag)
	else:
		lvl.set_physics_process(false)
		lvl.set_process(false)
		g.set_process(false)   # 光る・光らないを ここで 決める
		var tex := T.art("touch_button_medicine")
		for lit in [false, true]:
			g.fire_lit = lit
			g._glow_t = 0.1
			var drawn: Array = await _ui_art_drawn1(icon)
			var pics: Array = drawn.filter(func(d): return d.has("tex"))
			var what := "てびきの うつ 行%s%s" % ["（光る）" if lit else "", tag]
			if off:
				if not pics.is_empty() or g._tex_shot != null:
					_fail("ui art: %s が 絵の まま" % what)
				continue
			if pics.size() != 1 or pics[0]["tex"] != tex:
				_fail("ui art: %s が 本物の ボタンの 絵で ない（絵 %d まい）" % [what, pics.size()])
				continue
			var rr: Rect2 = pics[0]["rect"]
			var disc := rr.size.x * _ui_art3_ink_w(tex)
			if rr.get_center().distance_to(icon.size * 0.5) > 0.5 or not is_equal_approx(rr.size.x, rr.size.y) or absf(disc - 30.0) > 2.5:
				_fail("ui art: %s の 絵の 大きさ・位置が ちがう（%s・丸 %.1f px。まん中 %s・丸 30 px の はず）" % [what, rr, disc, icon.size * 0.5])
			if not (pics[0]["mod"] as Color).is_equal_approx(Color.WHITE):
				_fail("ui art: %s の 絵に 色を かけて いる（%s）" % [what, pics[0]["mod"]])
			if rr.size.y > icon.size.y + 0.5:
				_fail("ui art: %s の 絵が 行より 高い（%.1f px・行 %.1f px）" % [what, rr.size.y, icon.size.y])
		g.fire_lit = false
		if not off:
			_ui_art_sizes(g)
		box["guide size"] = g.size
		box["guide fire icon"] = icon.size
		box["guide rows"] = g.open_rows()
		g.set_process(true)
		lvl.set_process(true)
		lvl.set_physics_process(true)
	SaveData.set_setting("touch", "off")
	Game.show_title()
	await get_tree().process_frame


## はなしの 見出しの ふだ（見出しの ある あとの はなし ぜんぶ）：絵が あれば talk_banner を 3 分割で（両はしは たてよこ 同じ
## 倍率・1 倍より 大きく しない・ふだの 箱を おおう・ほしが 字に かからない・ぎざぎざの 上の 行を 描かない）、無ければ 白い 角丸。
## 箱と 字は どちらも 同じ
func _ui_art3_talk(off: bool, box: Dictionary) -> void:
	var tag := "（絵なし）" if off else ""
	var seen := {}
	for ep in EpisodeDB.EPISODES:
		for i in ep["scenes"].size():
			var banner := String(ep["scenes"][i].get("after", {}).get("banner", ""))
			if banner == "" or seen.has(banner):
				continue
			seen[banner] = true
			SaveData.reset()
			SaveData.set_setting("volume", 0.0)
			Game.start_episode(ep["id"], "after", i)
			var scr = await _ui_art_unlocked()
			for k in 40:   # ぽよんと 出る うごき（0.25 秒）が おわる まで
				await get_tree().process_frame
			var bp := scr.find_child("Banner", true, false) as PanelContainer
			if bp == null:
				_fail("ui art: %s の はなしに 見出しの ふだが ない（「%s」）" % [ep["id"], banner])
				continue
			var art := bp.get_node_or_null("BannerArt") as Control
			var lab: Label = null
			for c in bp.get_children():
				if c is Label:
					lab = c
			if lab == null or lab.text != banner or lab.get_theme_font_size("font_size") != 44:
				_fail("ui art: 見出し「%s」の 字が ちがう%s" % [banner, tag])
				continue
			var br := bp.get_global_rect()
			box["talk banner %s" % banner] = [br, lab.get_global_rect()]
			# ふだは「← もどる」の ボタンに かからない（ボタンは 2 ページめから 出る：見えて いなくても 場所で くらべる）
			var back := scr.get("_back") as Control
			if back != null and br.position.x < back.get_global_rect().end.x + 8.0 and br.position.y < back.get_global_rect().end.y:
				_fail("ui art: 見出し「%s」の ふだが「← もどる」の ボタンに かかる（ふだ %s・ボタン %s）%s" % [banner, br, back.get_global_rect(), tag])
			if (art != null) == off:
				_fail("ui art: 見出し「%s」の ふだが %s" % [banner, "絵の まま（絵なし）" if off else "コードの 角丸（絵を 使って いない）"])
				continue
			if off:
				if not bp.get_theme_stylebox("panel") is StyleBoxFlat:
					_fail("ui art: 見出し「%s」の ふだに 白い 角丸が ない（絵なし）" % banner)
				continue
			var tex := T.art("talk_banner")
			var solid_top := _ui_art3_solid_top(tex)   # 絵から はかる（コードの 定数と くらべると、定数を こわしても 通る）
			var parts: Array = (await _ui_art_drawn1(art)).filter(func(d): return d.has("src"))
			if parts.size() != 3 or parts.any(func(d): return d["tex"] != tex):
				_fail("ui art: 見出し「%s」の 絵が 3 分割で ない（%d）" % [banner, parts.size()])
				continue
			var o := art.get_global_rect().position
			var left: Rect2 = parts[0]["rect"]
			var right: Rect2 = parts[2]["rect"]
			for k in 3:
				var dst: Rect2 = parts[k]["rect"]
				var src: Rect2 = parts[k]["src"]
				var kx := dst.size.x / src.size.x
				var ky := dst.size.y / src.size.y
				if kx > 1.0 or ky > 1.0:
					_fail("ui art: 見出し「%s」の 絵の %d まいめを ファイルより 大きく 描いて いる（%.2f×%.2f）" % [banner, k, kx, ky])
				if k != 1 and (absf(kx - ky) > 0.005 or not is_equal_approx(src.size.x, TalkScreen.BANNER_END)):
					_fail("ui art: 見出し「%s」の 絵の はしが たてよこ 同じ 倍率で ない（%.3f・%.3f。はば %.0f）" % [banner, kx, ky, src.size.x])
				if src.position.y < solid_top:
					_fail("ui art: 見出し「%s」の 絵の いちばん 上の 行（ぎざぎざ）を 描いて いる（絵の %d 行めから。ぬりが そろうのは %d 行めから）" % [banner, int(src.position.y), solid_top])
			var top := o.y + left.position.y
			if o.x + left.position.x > br.position.x + 0.5 or o.x + right.end.x < br.end.x - 0.5 or absf(top - br.position.y) > 0.5 or o.y + left.end.y < br.end.y - 0.5:
				_fail("ui art: 見出し「%s」の 絵が ふだの 箱を おおって いない（絵 %s〜%s・箱 %s）" % [banner, o + left.position, o + right.end, br])
			# ほし（絵の x 50〜86・1114〜1150）と 字の あいだ
			var tw := lab.get_theme_font("font").get_string_size(lab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
			var tx0 := lab.get_global_rect().get_center().x - tw * 0.5
			var kk := left.size.x / TalkScreen.BANNER_END
			var star_l := o.x + left.position.x + 86.0 * kk
			var star_r := o.x + right.position.x + (1114.0 - (tex.get_width() - TalkScreen.BANNER_END)) * kk
			if tx0 - star_l < 6.0 or star_r - (tx0 + tw) < 6.0:
				_fail("ui art: 見出し「%s」の 字が 絵の ほしに かかる（字 %.0f〜%.0f・ほし 〜%.0f／%.0f〜）" % [banner, tx0, tx0 + tw, star_l, star_r])
			_ui_art_sizes(scr)
	if seen.is_empty():
		_fail("ui art: 見出しの ある はなしが 1 つも ない")
	# きまりの いちばん 長い 見出し（EpisodeDB.MAX["banner"] 字。ぜんぶ 全角）でも、ふだは「← もどる」の ボタン（右はし 174）に
	# かからない：ふだの 幅 ＝ 字 ＋ 2 × BANNER_SIDE、まん中 640
	var longest := Game.font_bold.get_string_size("あ".repeat(int(EpisodeDB.MAX["banner"])), HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x + TalkScreen.BANNER_SIDE * 2.0
	if 640.0 - longest * 0.5 < 174.0 + 8.0:
		_fail("ui art: 見出しを きまりの いちばん 長い %d 字に すると ふだ（%.0f px）が「← もどる」の ボタンに かかる%s" % [int(EpisodeDB.MAX["banner"]), longest, tag])


## 絵の 上から、まん中の 6 わりの 画素が ぜんぶ こい（アルファ 0.98 いじょう）はじめの 行。talk_banner は 9（y=8 は うすい 行に
## こい 点が まばらに ある：そこから 描くと ふだの 上に ぎざぎざが 出る）
func _ui_art3_solid_top(tex: Texture2D) -> int:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	var x0 := int(img.get_width() * 0.2)
	var x1 := int(img.get_width() * 0.8)
	for y in img.get_height():
		var ok := true
		for x in range(x0, x1):
			if img.get_pixel(x, y).a < 0.98:
				ok = false
				break
		if ok:
			return y
	return img.get_height()


## とおる 遊びの スタンプ：みちの ちず（地図の しるし・ならびの ふだ）、カルテの 紙の「とおった みち」、しょくどうの よみだしの
## けっか。絵が あれば その 段・その 種類の 絵（なみ ＝ wave、だえき ＝ drop）、無ければ コードの しるし。箱は 同じ。
## 絵の しるしは コードの しるしの 場所に 入る 大きさ。ふだの ぬりは 絵の 面の 色と はなれて いる（絵が ふだに とけない）
func _ui_art3_stamps(off: bool, box: Dictionary) -> void:
	var tag := "（絵なし）" if off else ""
	for case in [["ep02", 0, "saliva"], ["ep02", 1, "wave"]]:
		var edges := {}
		var map_area := {}   # 段 → 地図の しるしの 見える 形の 広さ（px²）
		for tier in [1, 2, 3]:
			var what := "%s hop%d %s 段 %d" % [case[0], case[1], case[2], tier]
			SaveData.reset()
			SaveData.set_setting("volume", 0.0)
			SaveData.record_pass(case[0], case[1], {"kind": case[2], "tier": tier, "value": ([20, 45, 86] if case[2] == "wave" else [0, 1, 3])[tier - 1]})
			Game.last_pass = {}
			Game.start_episode(case[0], "hop", case[1])
			var scr = await _ui_art_unlocked()
			if not (scr is HopScreen) or scr.line == null or scr.line.stamp_box == null:
				_fail("ui art: %s の みちの ちずに スタンプが ない" % what)
				continue
			scr.freeze_at(1.0)
			for k in 3:
				await get_tree().process_frame
			var name := RouteLine.stamp_art_name(case[2], tier)
			var tex := T.art(name)
			if (tex != null) == off:
				_fail("ui art: %s の 絵 %s が %s" % [what, name, "ある（絵なし）" if off else "無い"])
			# ならびの ふだの しるし
			var mark := scr.line.stamp_box.find_child("StampMark", true, false) as Control
			var md: Array = (await _ui_art_drawn1(mark)).filter(func(d): return d.has("tex"))
			# 地図の しるし
			var fd: Array = (await _ui_art_drawn1(scr._fx)).filter(func(d): return d.has("tex") and tex != null and d["tex"] == tex)
			if off:
				if not md.is_empty() or not fd.is_empty():
					_fail("ui art: %s の スタンプが 絵の まま（絵なし）" % what)
			elif md.size() != 1 or md[0]["tex"] != tex or fd.size() != 1:
				_fail("ui art: %s の スタンプの 絵が ちがう（ならび %d・地図 %d）" % [what, md.size(), fd.size()])
			else:
				var ink := _ui_art3_ink_w(tex)
				var mr: Rect2 = md[0]["rect"]
				var code_d := RouteLine.stamp_reach(RouteLine.STAMP_MARK_R, tier, false) * 2.0
				if mr.get_center().distance_to(mark.size * 0.5) > 0.5 or absf(mr.size.x * ink - code_d) > 2.0:
					_fail("ui art: %s の ならびの しるしの 絵が コードの しるしと ちがう 大きさ・位置（%s・見える 幅 %.1f／%.1f）" % [what, mr, mr.size.x * ink, code_d])
				# 地図の しるし：絵の 見える 形 ＋ まわりの こい ふちが しるしの 場所（stamp_outer）に 入り、形は コードの しるしの 面
				# （直径 2 × STAMP_R）より 小さく ない
				var fr: Rect2 = fd[0]["rect"]
				var rims: Array = (await _ui_art_drawn1(scr._fx)).filter(func(d): return d.has("rim"))
				var rim_w: float = float(rims[0]["w"]) if rims.size() == 1 else 0.0
				if fr.get_center().distance_to(scr.stamp_center()) > 0.5 or fr.size.x * ink + rim_w * 2.0 > scr.stamp_outer() * 2.0 + 1.5 or fr.size.x * ink < HopScreen.STAMP_R * 2.0 - 1.0:
					_fail("ui art: %s の 地図の しるしの 絵が 場所に 合わない（%s・見える 幅 %.1f ＋ ふち %.1f・場所 %.1f）" % [what, fr, fr.size.x * ink, rim_w, scr.stamp_outer() * 2.0])
				# こい ふち（絵の 外形に そう。服の 上で うすい 水色が とけない）：絵と 同じ 四角・はば 2 px いじょう・ぐるりと 8 回 いじょう
				if rims.size() != 1 or not (rims[0]["rim"] as Rect2).is_equal_approx(fr) or rim_w < 2.0 or int(rims[0]["steps"]) < 8 or scr._stamp_rim == null:
					_fail("ui art: %s の 地図の しるしに こい ふちが ない（%s）" % [what, rims])
				elif (scr._stamp_rim as Texture2D).get_size() != tex.get_size():
					_fail("ui art: %s の ふちの 形が 絵と ちがう 大きさ（%s・絵 %s）" % [what, (scr._stamp_rim as Texture2D).get_size(), tex.get_size()])
				# 見える 形の 広さ（px²）：段が 上がって 小さく 見えない（下の 段ごとの くらべ）
				map_area[tier] = _ui_art3_ink_px(tex) * pow(fr.size.x / tex.get_width(), 2.0)
				if fr.size.x * 1.7 > tex.get_width():
					_fail("ui art: %s の 地図の しるしが ぽんと おちる とき ファイルより 大きい（%.0f px）" % [what, fr.size.x * 1.7])
				# ふだの 色：絵の 面の 色から はなれた うすい ぬり・段ごとに ちがう ふち
				var sb := scr.line.stamp_box.get_theme_stylebox("panel") as StyleBoxFlat
				var face: Color = RouteLine.STAMP_ART_FACE[tier - 1]
				var dist := Vector3(sb.bg_color.r - face.r, sb.bg_color.g - face.g, sb.bg_color.b - face.b).length()
				if dist < 0.3 or sb.bg_color.get_luminance() < 0.85:
					_fail("ui art: %s の ふだの ぬり %s が 絵の 面の 色 %s に 近い（絵が ふだに とける。ちがい %.2f）" % [what, sb.bg_color.to_html(false), face.to_html(false), dist])
				edges[sb.border_color.to_html(false)] = true
				_ui_art_sizes(scr)
			box["%s stamp box" % what] = scr.line.stamp_box.get_global_rect()
			box["%s stamp rect" % what] = scr.stamp_rect()
			var p: String = scr.tag_problems()
			if p != "":
				_fail("ui art: %s: %s%s" % [what, p, tag])
		if not off and edges.size() != 3:
			_fail("ui art: %s の ふだの ふちの 色が 段ごとに ちがわない（%s）" % [case[2], edges.keys()])
		# よい けっかの しるしが 小さく 見えない（段 2 の 絵は 同じ 倍率だと 段 1 の 8 わりの 広さ：見なおしの U1）
		for tier in [2, 3]:
			if not off and map_area.has(tier) and map_area.has(tier - 1) and float(map_area[tier]) < float(map_area[tier - 1]):
				_fail("ui art: %s の 地図の しるしが 段 %d で 段 %d より 小さく 見える（%.0f px² ＜ %.0f px²）" % [case[2], tier, tier - 1, map_area[tier], map_area[tier - 1]])
		if not off and map_area.size() != 3:
			_fail("ui art: %s の 地図の しるしの 広さを 3 段 はかれなかった（%s）" % [case[2], map_area.keys()])
	# カルテの 紙の「とおった みち」：名前の 右上の 小さい しるし（絵なら StampDot）。ならびの 大きさは 同じ。
	# 口の だえき（drop）と しょくどうの なみ（wave）の 両方
	var ep2 := EpisodeDB.get_episode("ep02")
	for case in [[0, "saliva", "drop"], [1, "wave", "wave"]]:
		for tier in [1, 2, 3]:
			SaveData.reset()
			SaveData.set_setting("volume", 0.0)
			SaveData.record_pass("ep02", case[0], {"kind": case[1], "tier": tier, "value": 1})
			var row := RouteLine.inline(EpisodeDB.stops(ep2), 18, T.INK, "ep02")
			row.theme = Game.theme
			add_child(row)
			await get_tree().process_frame
			var dots: Array = row.find_children("StampDot", "TextureRect", true, false)
			if dots.size() != (0 if off else 1):
				_fail("ui art: カルテの「とおった みち」の しるしの 絵が %d こ%s（%s 段 %d）" % [dots.size(), tag, case[2], tier])
			elif not off and (dots[0] as TextureRect).texture != T.art("stamp_pass_%s_%d" % [case[2], tier]):
				_fail("ui art: カルテの「とおった みち」の しるしが %s の 段 %d の 絵で ない" % [case[2], tier])
			elif not off and (dots[0] as TextureRect).get_parent().name != "Stamped%d" % case[0]:
				_fail("ui art: カルテの「とおった みち」の %s の しるしが その 場所の 名前に ついて いない（%s）" % [case[2], (dots[0] as TextureRect).get_parent().name])
			if row.find_children("Stamped*", "Label", true, false).size() != 1:
				_fail("ui art: カルテの「とおった みち」に しるしの ついた 名前が ない%s（%s）" % [tag, case[2]])
			box["inline row %s tier%d" % [case[2], tier]] = row.get_combined_minimum_size()
			if not off:
				_ui_art_sizes(row)
			row.free()
	# しょくどうの よみだしの けっか（2 話の しょくどう。ついた ことに して 段を かえる）
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "off")
	Game.start_episode("ep02", "scene", 1)
	var lvl = Game.level
	var waited := 0
	while not lvl.started and waited < 900:
		await get_tree().process_frame
		waited += 1
	var pe = lvl.peristalsis
	if pe == null or pe.beads == null:
		_fail("ui art: 2 話の しょくどうに なみのりが ない")
		return
	if lvl.cleared.is_connected(Game._on_level_cleared):
		lvl.cleared.disconnect(Game._on_level_cleared)   # ついた あとも 場面を のこして 見る
	for k in 5:
		await get_tree().process_frame
	lvl.finish()
	for tier in [1, 2, 3]:
		pe.barriers = tier - 1
		pe.result_shown = false
		for k in 4:
			await get_tree().process_frame
		var icon := pe._readout.find_child("WaveIcon", true, false) as Control
		if not pe.result_shown or int(pe.result()["tier"]) != tier or icon == null:
			_fail("ui art: しょくどうの よみだしが 段 %d の けっかに ならない%s" % [tier, tag])
			continue
		var rd: Array = (await _ui_art_drawn1(icon)).filter(func(d): return d.has("tex"))
		if off:
			if not rd.is_empty():
				_fail("ui art: しょくどうの よみだしの けっかが 絵の まま（絵なし・段 %d）" % tier)
		elif rd.size() != 1 or rd[0]["tex"] != T.art("stamp_pass_wave_%d" % tier):
			_fail("ui art: しょくどうの よみだしの けっかが 段 %d の スタンプの 絵で ない（%d）" % [tier, rd.size()])
		else:
			var rr: Rect2 = rd[0]["rect"]
			if absf(rr.get_center().x - icon.size.x * 0.5) > 0.5 or rr.size.x * _ui_art3_ink_w(T.art("stamp_pass_wave_%d" % tier)) > icon.size.x + 3.0:
				_fail("ui art: しょくどうの よみだしの スタンプの 絵が しるしの 箱に 合わない（%s・箱 %s）" % [rr, icon.size])
			_ui_art_sizes(pe._readout)
		box["readout tier%d" % tier] = [pe._readout.get_combined_minimum_size(), icon.size, pe.readout_text()]
	Game.show_title()
	await get_tree().process_frame


## カルテの 紙 paper の げんいんの はんこ：その 話の タイプの 絵か・字に かからないか・紙の 中か・左が そろって いるか。
## 見つけた ことを 返す（わざと 入らない 紙で しらべ自体を ためす ため、ここでは _fail しない）
func _ui_art_stamp_problems(paper: Control, what: String) -> Array[String]:
	var out: Array[String] = []
	var xs := {}
	for st in paper.find_children("StampArt", "TextureRect", true, false):
		var key := String(st.get_meta("pattern"))
		var r: Rect2 = (st as Control).get_global_rect()
		if (st as TextureRect).texture != T.art("stamp_pattern_%s" % key.to_lower()):
			out.append("ui art: %s はんこ %s の 絵が ちがう" % [what, key])
		out.append_array(_ui_art_overlaps(r, paper, "%s はんこ %s" % [what, key]))
		if not paper.get_global_rect().grow_individual(10, 2, 10, 10).encloses(r):   # 紙の 絵は 中身の 外へ 14 px
			out.append("ui art: %s はんこ %s が 紙の 外（%s）" % [what, key, r])
		xs[snappedf(r.position.x, 0.5)] = true
	if xs.size() > 1:
		out.append("ui art: %s はんこの 左が そろって いない（%s）" % [what, xs.keys()])
	return out


## node を 描きなおさせて、T.draw_pic・T.draw_poly・T.draw_heart で 描いた ものを 返す（メタ "ui_drawn" の 書きとめ）
func _ui_art_drawn(node: CanvasItem) -> Array:
	node.set_meta("ui_drawn", [])
	node.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var d: Array = node.get_meta("ui_drawn")
	node.remove_meta("ui_drawn")
	return d


## ハート：じっさいに 描いた もの（のこり 3 と 1）。中心は (30 ＋ 56i, 32)、のこり → へった の 順。
## 絵なら heart_full／heart_empty を 48×48 で 3 つ（うしろの 板つき：hud.heart_parts()）。
## 無ければ コードの ハート 3 つ（影 ＋ 見える 色。のこりと へったで 色が ちがう）
func _ui_art_heart_parts(hud: Node, off: bool, box: Dictionary) -> void:
	var tag := "（絵なし）" if off else ""
	var keep: int = hud._hearts
	for n in [3, 1]:
		hud._hearts = n
		var plates: Array = hud.heart_parts().filter(func(p): return p.has("plate"))
		if plates.size() != (0 if off else 1):
			_fail("ui art: ハートの うしろの 板が %d まい%s" % [plates.size(), tag])
		for p in plates:
			if not (p["plate"] as Rect2).encloses(Rect2(6, 8, 160, 48)) or (p["color"] as Color).a < 0.5:
				_fail("ui art: ハートの うしろの 板が ハートを おおって いない（%s・%s）" % [p["plate"], p["color"]])
		var drawn: Array = await _ui_art_drawn(hud._heart_box)
		var got: Array = []   # [中心, のこり か]
		if off:
			var bodies: Array = drawn.filter(func(d): return d.has("heart") and (d["color"] as Color).a >= 0.5)
			var full_c := Color(1.0, 0.35, 0.45)
			for d in bodies:
				got.append([(d["heart"] as Vector2).snapped(Vector2(0.01, 0.01)), (d["color"] as Color).is_equal_approx(full_c)])
			if drawn.any(func(d): return d.has("tex")):
				_fail("ui art: ハートが 絵の まま（絵なし）")
			if bodies.size() == 3 and n == 1 and (bodies[1]["color"] as Color).is_equal_approx(bodies[0]["color"]):
				_fail("ui art: コードの ハートの のこりと へったが 同じ 色（絵なし）")
		else:
			for d in drawn.filter(func(d): return d.has("tex")):
				var rr: Rect2 = d["rect"]
				got.append([rr.get_center().snapped(Vector2(0.01, 0.01)), d["tex"] == T.art("heart_full")])
				if d["tex"] != T.art("heart_full") and d["tex"] != T.art("heart_empty"):
					_fail("ui art: ハートに ちがう 絵（%s）" % d["tex"])
				if not rr.size.is_equal_approx(Vector2(48, 48)):
					_fail("ui art: ハートの 絵が 48×48 で ない（%s）" % rr)
			if drawn.any(func(d): return d.has("heart")):
				_fail("ui art: ハートの 絵の 上に コードの ハートも 描いて いる")
		var want: Array = []
		for i in 3:
			want.append([Vector2(30 + i * 56, 32), i < n])
		if str(got) != str(want):
			_fail("ui art: 描いた ハートが ちがう%s（のこり %d：%s。%s の はず）" % [tag, n, got, want])
		box["heart centres %d" % n] = got
	hud._hearts = keep
	hud._heart_box.queue_redraw()


## ほし：じっさいに 描いた もの。中心は 箱の 中の 前と 同じ 所、のこり（黄色・star_full）→ のこって いない。
## 絵なら 1 辺 ＝ 半径 × 2.0〜2.2（記録 11.5：絵の ほしの 外形 116／128 で とがった ほしと 同じ 大きさに 見える）
func _ui_art_star_parts(c: Control, r: float, off: bool) -> void:
	var flags := [true, false, true]   # T.stars([true, false, true], r) で 作った 箱
	c.size = c.get_combined_minimum_size()
	var drawn: Array = await _ui_art_drawn(c)
	var got: Array = []
	if off:
		for d in drawn.filter(func(d): return d.has("poly") and (d["color"] as Color).a >= 0.5):
			got.append([(d["poly"] as Vector2).snapped(Vector2(0.01, 0.01)), (d["color"] as Color).is_equal_approx(T.YELLOW)])
		if drawn.any(func(d): return d.has("tex")):
			_fail("ui art: ほし r %.0f が 絵の まま（絵なし）" % r)
	else:
		for d in drawn.filter(func(d): return d.has("tex")):
			var rr: Rect2 = d["rect"]
			got.append([rr.get_center().snapped(Vector2(0.01, 0.01)), d["tex"] == T.art("star_full")])
			if d["tex"] != T.art("star_full") and d["tex"] != T.art("star_empty"):
				_fail("ui art: ほし r %.0f に ちがう 絵" % r)
			if rr.size.x < r * 2.0 - 0.01 or rr.size.x > r * 2.2 + 0.01 or not is_equal_approx(rr.size.x, rr.size.y):
				_fail("ui art: ほし r %.0f の 絵の 大きさが ちがう（%s。1 辺 %.1f〜%.1f の はず）" % [r, rr.size, r * 2.0, r * 2.2])
		if drawn.any(func(d): return d.has("poly")):
			_fail("ui art: ほし r %.0f の 絵の 上に コードの ほしも 描いて いる" % r)
	var want: Array = []
	for i in 3:
		want.append([Vector2(r + i * (r * 2.0 + 6.0), r + r * 0.06).snapped(Vector2(0.01, 0.01)), flags[i]])
	if str(got) != str(want):
		_fail("ui art: 描いた ほし r %.0f が ちがう%s（%s。%s の はず）" % [r, "（絵なし）" if off else "", got, want])


## 画面が おちつく（押しすぎ よけが とける）まで 待って、いまの 画面を 返す
func _ui_art_unlocked() -> Control:
	for i in 600:
		await get_tree().process_frame
		var scr := Game.screen()
		if scr != null and scr.has_method("locked") and not scr.locked():
			return scr
	return Game.screen()


## root の 下の 絵の しるし（T.mark_art）：絵を ファイルより 大きく 描いて いないか（ぼける）。出た 絵を 数える
func _ui_art_sizes(root: Node) -> void:
	var nodes: Array = [root] + root.find_children("*", "", true, false)
	for n in nodes:
		if not n.has_meta("ui_art"):
			continue
		var d: Dictionary = n.get_meta("ui_art")
		# 絵は ファイルの 0.2〜0.6 倍で 出す：mipmaps つきの 線形で ないと ふちが ぎざぎざ（記録 12.1）
		if (n as CanvasItem).texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
			_fail("ui art: %s（%s）の 絵の 描きかたが mipmaps つきの 線形で ない（%d）" % [n.name, ", ".join(PackedStringArray(d.keys())), (n as CanvasItem).texture_filter])
		for name in d.keys():
			var tex := T.art(name)
			var sz: Vector2 = d[name]
			if tex == null:
				_fail("ui art: %s の 絵が 無いのに しるしが ある" % name)
				continue
			_ui_art_seen[name] = int(_ui_art_seen.get(name, 0)) + 1
			if sz.x > tex.get_width() or sz.y > tex.get_height():
				_fail("ui art: %s を ファイル（%d×%d）より 大きく 描いて いる（%s）" % [name, tex.get_width(), tex.get_height(), sz])


## 絵の 四角 r が root の 下の 字に かからないか（1 行の ラベルは 字の 幅だけ）
func _ui_art_clear(r: Rect2, root: Node, what: String) -> void:
	for msg in _ui_art_overlaps(r, root, what):
		_fail(msg)


func _ui_art_overlaps(r: Rect2, root: Node, what: String) -> Array[String]:
	var out: Array[String] = []
	for l in root.find_children("*", "Label", true, false):
		var lab := l as Label
		if not lab.is_visible_in_tree() or lab.text.strip_edges() == "" or lab.self_modulate.a == 0.0:
			continue
		var tr := lab.get_global_rect()
		if lab.get_line_count() <= 1:
			var w := lab.get_theme_font("font").get_string_size(lab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lab.get_theme_font_size("font_size")).x
			var x := tr.position.x
			match lab.horizontal_alignment:
				HORIZONTAL_ALIGNMENT_CENTER:
					x += (tr.size.x - w) * 0.5
				HORIZONTAL_ALIGNMENT_RIGHT:
					x += tr.size.x - w
				_:
					x += lab.get_theme_stylebox("normal").get_margin(SIDE_LEFT)
			tr = Rect2(x, tr.position.y, w, tr.size.y)
		if r.intersects(tr.grow(-2.0)):
			out.append("ui art: %s が 字「%s」に かかる（絵 %s・字 %s）" % [what, lab.text.left(16), r, tr])
	return out



# ------------------------------------------------------------------ ひろうもの・はた・かたまり（納品の 絵から 作った GLB。W2_03_items_3D化の結果.md）
## ひろうものの 画面での 大きさ（m²）：ゲームの カメラの ように 20° 見おろして、24 の 向きに まわした ときの、
## 頂点の 画面の 外わくの 面積の へいきん。前の 仮の 形（球を つないだ もの）で 測った 値より 小さく しない
## （子どもが 見つけられる 大きさを へらさない）。測りかたは _item_screen_area()
const ITEM_AREA_BEFORE := {"heart_item": 0.6136, "nutrient_a": 0.4571, "nutrient_b": 0.4899, "nutrient_c": 0.5092}


func _check_items() -> void:
	_check_item_files()
	_check_item_lump_roll()
	await _check_item_pickups()
	await _check_item_flag()
	await _check_item_lump()


## 1 つの 世界を もつ 小さい 画面（カメラつき）。はた・かたまりの うすれは この カメラからの きょりで きまる
func _item_view() -> Array:
	var sv := SubViewport.new()
	sv.size = Vector2i(320, 180)
	sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var cam := Camera3D.new()
	sv.add_child(cam)
	cam.current = true
	return [sv, cam]


## GLB の ファイルが リポジトリに ある（取りこんだ 写し（.godot/）だけでは、新しく 取って きた 手元で 代わりの 形に なる）
func _check_item_files() -> void:
	for id in ["heart_item", "nutrient_a", "nutrient_b", "nutrient_c", "checkpoint_flag", "food"]:
		var f := "res://assets/models/characters/%s.glb" % id
		if not FileAccess.file_exists(f):
			_fail("items: %s が ない（取りこんだ 写しだけ 読めて いる）" % f)


## ころがる かたまり（peristalsis.gd が _body を X の まわりに まわす）は、どの 角度でも うしろ上の カメラに 具が 見える
## （前の 面だけに 具が あると、ころがった とき 茶色の 石・切りかぶに 見えた）。ヘッドレスでは 描けないので GLB の 三角形で
## はかる：15° ごとに、カメラへ 向いた 三角形の まん中を 32×32 の ます目に 置き、ます目ごとに いちばん 手前の 三角形が
## 具（FoodBody いがいの マテリアル）か を 数える。前の 面だけの GLB は 0 %（120〜195°）、いまの GLB は 27 % いじょう
const LUMP_ROLL_MIN_SHARE := 0.10
const LUMP_ROLL_GRID := 32


func _check_item_lump_roll() -> void:
	var model := ModelLib.instance("characters/food")
	if model == null:
		_fail("items: food.glb が 読めない")
		return
	add_child(model)
	var pts: PackedVector3Array = []   # 三角形 1 つに 4 つ：3 つの 角と、具なら (1,0,0)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var xf := model.global_transform.affine_inverse() * m.global_transform
		for si in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(si)
			var topping := mat != null and not String(mat.resource_name).contains("Body")
			var arr: Array = m.mesh.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for i in range(0, idx.size(), 3):
				pts.append(xf * v[idx[i]])
				pts.append(xf * v[idx[i + 1]])
				pts.append(xf * v[idx[i + 2]])
				pts.append(Vector3.RIGHT if topping else Vector3.ZERO)
	model.queue_free()
	# lump.gd：モデルは Y で 180° まわして 具を うしろ（+Z）の カメラへ。カメラは うしろ上（+Z、すこし 上）
	var view := Vector3(0, 0.35, 1).normalized()
	var right := Vector3.UP.cross(view).normalized()
	var up := view.cross(right)
	var worst := 1.0
	var worst_deg := 0
	var g := LUMP_ROLL_GRID
	for k in 24:
		var b := Basis(Vector3.RIGHT, TAU * k / 24.0) * Basis(Vector3.UP, PI)
		var depth := PackedFloat32Array()
		depth.resize(g * g)
		depth.fill(-1.0e9)
		var top := PackedByteArray()
		top.resize(g * g)
		for i in range(0, pts.size(), 4):
			var a: Vector3 = b * pts[i]
			var p1: Vector3 = b * pts[i + 1]
			var p2: Vector3 = b * pts[i + 2]
			if (p1 - a).cross(p2 - a).dot(view) <= 0.0:
				continue
			var c := (a + p1 + p2) / 3.0
			var x := clampi(int((c.dot(right) / 2.2 + 0.5) * g), 0, g - 1)
			var y := clampi(int((c.dot(up) / 2.2 + 0.5) * g), 0, g - 1)
			var d := c.dot(view)
			if d > depth[y * g + x]:
				depth[y * g + x] = d
				top[y * g + x] = 1 if pts[i + 3].x > 0.5 else 0
		var cov := 0
		var tops := 0
		for j in g * g:
			if depth[j] > -1.0e8:
				cov += 1
				tops += top[j]
		var share := float(tops) / maxf(cov, 1.0)
		if share < worst:
			worst = share
			worst_deg = k * 15
	if worst < LUMP_ROLL_MIN_SHARE:
		_fail("items: ころがった かたまり（%d°）で 見える 具が %.0f%%（%.0f%% いじょう ほしい。茶色の 石に 見える）" % [worst_deg, worst * 100.0, LUMP_ROLL_MIN_SHARE * 100.0])
	else:
		_info("items: lump roll toppings ok (least %.0f%% at %d°)" % [worst * 100.0, worst_deg])


## ref の 空間で（ref が model なら model の 大きさは 入らない。Pickup を わたすと pickup.gd が model に つけた 大きさも 入る）
static func _item_screen_area(model: Node3D, ref: Node3D = null) -> float:
	if ref == null:
		ref = model
	var pts: Array[Vector3] = []
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.visible:
			continue
		var xf := ref.global_transform.affine_inverse() * m.global_transform
		for s in m.mesh.get_surface_count():
			var arr: PackedVector3Array = m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for i in range(0, arr.size(), maxi(1, arr.size() / 3000)):
				pts.append(xf * arr[i])
	if pts.is_empty():
		return 0.0
	var total := 0.0
	var pitch := Basis(Vector3.RIGHT, deg_to_rad(-20.0))
	for k in 24:
		var b := pitch * Basis(Vector3.UP, TAU * k / 24.0)
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for p in pts:
			var q := b * p
			lo = lo.min(Vector2(q.x, q.y))
			hi = hi.max(Vector2(q.x, q.y))
		total += (hi.x - lo.x) * (hi.y - lo.y)
	return total / 24.0


## ひろうものが GLB を 使って いて（球の かわりでは なく）、画面での 大きさが 前より 小さく ない
func _check_item_pickups() -> void:
	var v := _item_view()
	var sv: SubViewport = v[0]
	for kind in ITEM_AREA_BEFORE.keys():
		var k: String = kind
		var p := Pickup.create("heart_item" if k == "heart_item" else "nutrient", ["nutrient_a", "nutrient_b", "nutrient_c"].find(k))
		sv.add_child(p)
		await get_tree().process_frame
		if p.model == null or String(p.model.name).begins_with("Placeholder_") or p.model.find_children("*", "MeshInstance3D", true, false).is_empty():
			_fail("items: %s が GLB（characters/%s.glb）で なく 代わりの 球に なって いる" % [k, k])
		else:
			p.model.rotation = Vector3.ZERO
			var area := _item_screen_area(p.model, p)
			var want: float = ITEM_AREA_BEFORE[k]
			if area < want * 0.98:
				_fail("items: %s の 画面での 大きさ %.3f m²（前の 形は %.3f。小さく なった）" % [k, area, want])
			else:
				_info("items: %s glb ok, screen size %.3f m² (before %.3f)" % [k, area, want])
			if k == "heart_item" and not _item_has_material(p.model, "HeartRim"):
				_fail("items: ハートの うすい ふち（HeartRim）が ない（赤い 口・ちの くだで ハートが 見えにくい）")
		# うしろの ミントの 光（発注の 共通の 周囲光。intestine の「ひかる えいよう」）。黄色に しない
		if p.halo == null or not p.halo.visible or p.halo.get_parent() != p:
			_fail("items: %s の うしろの 光（Halo）が ない" % k)
		else:
			var hc: Color = (p.halo.material_override as ShaderMaterial).get_shader_parameter("tint")
			if hc.h > 0.08 and hc.h < 0.2 and hc.s > 0.3:
				_fail("items: %s の うしろの 光が 黄色（光る 黄色は ゴールだけ）：%s" % [k, hc.to_html(false)])
		p.queue_free()
	sv.queue_free()
	await get_tree().process_frame


static func _item_has_material(n: Node, mat_name: String) -> bool:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var sm := m.mesh.surface_get_material(i)
			if sm != null and sm.resource_name == mat_name:
				return true
	return false


static func _item_mats(n: Node) -> Array[StandardMaterial3D]:
	var out: Array[StandardMaterial3D] = []
	var all: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		all.push_front(n)
	for mi in all:
		var m := mi as MeshInstance3D
		if m.material_override is StandardMaterial3D:
			out.append(m.material_override)
		elif m.mesh != null:
			for i in m.mesh.get_surface_count():
				var sm := m.get_surface_override_material(i) as StandardMaterial3D
				if sm != null:
					out.append(sm)
	return out


## はた：GLB を 使う、さわる 前と あとで ぬのの 色と 高さが ちがう、カメラが 近いと 部品が ぜんぶ 消える・あいだは ぜんぶ うすい
func _check_item_flag() -> void:
	var v := _item_view()
	var sv: SubViewport = v[0]
	var cam: Camera3D = v[1]
	var cp := Checkpoint.new()
	sv.add_child(cp)
	cam.global_position = Vector3(0, 2.0, 30.0)
	await get_tree().process_frame
	await get_tree().process_frame
	if not cp.uses_glb or cp._flag == null or cp._flag.name != "FlagCloth":
		_fail("items: はたが GLB（characters/checkpoint_flag.glb の FlagCloth）を 使って いない")
		sv.queue_free()
		return
	var c0: Color = _item_mats(cp._flag)[0].albedo_color
	var y0: float = cp._flag.position.y
	cp.on_player_touch(null)
	for i in 50:
		await get_tree().process_frame
	var c1: Color = _item_mats(cp._flag)[0].albedo_color
	var y1: float = cp._flag.position.y
	var dc := Vector3(c1.r - c0.r, c1.g - c0.g, c1.b - c0.b).length()
	if dc < 0.25 or c1.g <= c1.r or c1.g <= c1.b:
		_fail("items: はたの ぬの：さわる 前 %s → あと %s（緑に かわる はず。ちがい %.2f）" % [c0.to_html(false), c1.to_html(false), dc])
	elif y1 < y0 + Checkpoint.CLOTH_DOWN * 0.9:
		_fail("items: はたの ぬのが あがらない（%.2f → %.2f m）" % [y0, y1])
	else:
		_info("items: flag states ok (%s low %.2f m → %s high %.2f m)" % [c0.to_html(false), y0, c1.to_html(false), y1])
	# うすれ：カメラから はたの 頭（+2 m）まで 2・5.5・12 m
	var top := cp.global_position + Vector3.UP * 2.0
	for d in [2.0, 5.5, 12.0]:
		cam.global_position = top + Vector3(0, 0, d)
		await get_tree().process_frame
		await get_tree().process_frame
		var want := Checkpoint.flag_alpha_at(d)
		var bad := ""
		if absf(cp.flag_alpha - want) > 0.02:
			bad = "flag_alpha %.2f（%.2f の はず）" % [cp.flag_alpha, want]
		for mi in cp.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if (want <= 0.01) == m.visible and bad == "":
				bad = "%s が %s" % [m.name, "見えて いる" if m.visible else "消えて いる"]
		for m in _item_mats(cp):
			if want > 0.01 and want < 0.99 and (absf(m.albedo_color.a - want) > 0.02 or m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED) and bad == "":
				bad = "マテリアルの こさ %.2f（%.2f の はず）" % [m.albedo_color.a, want]
		if bad != "":
			_fail("items: はたの うすれ（カメラから %.1f m）: %s" % [d, bad])
		else:
			_info("items: flag fade at %.1f m ok (alpha %.2f)" % [d, want])
	sv.queue_free()
	await get_tree().process_frame


## かたまり：GLB を 使う、大きさは 前と 同じ（幅 2 × radius）、alpha と マテリアルの こさが いっしょ、すける・ゆれる
func _check_item_lump() -> void:
	var v := _item_view()
	var sv: SubViewport = v[0]
	var cam: Camera3D = v[1]
	var lp := FoodLump.new()
	lp.radius = 1.4
	sv.add_child(lp)
	cam.global_position = Vector3(0, 0, 30.0)
	await get_tree().process_frame
	if not lp.uses_glb or lp._mats.size() < 4:
		_fail("items: たべものの かたまりが GLB（characters/food.glb）を 使って いない（マテリアル %d）" % lp._mats.size())
		sv.queue_free()
		return
	var box := ModelLib._aabb(lp._body)
	if absf(box.size.x - 2.0 * lp.radius) > 0.1 * lp.radius:
		_fail("items: かたまりの 幅 %.2f m（前と 同じ %.2f m の はず）" % [box.size.x, 2.0 * lp.radius])
	for d in [12.0, 7.5, 1.5]:
		cam.global_position = lp.global_position + Vector3(0, 0, d)
		await get_tree().process_frame
		await get_tree().process_frame
		var want := smoothstep(FoodLump.HIDE_NEAR, FoodLump.FADE_FAR, d) * smoothstep(FoodLump.CLOSE_HIDE, FoodLump.CLOSE_FADE, d)
		var bad := ""
		if absf(lp.alpha - want) > 0.02:
			bad = "alpha %.2f（%.2f の はず）" % [lp.alpha, want]
		if lp._body.visible != (want > 0.01) and bad == "":
			bad = "見えて いる か が ちがう（%s）" % lp._body.visible
		for m in _item_mats(lp):
			var a := m.albedo_color.a if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else 1.0
			if want > 0.01 and absf(a - minf(want, 1.0)) > 0.02 and bad == "":
				bad = "マテリアルの こさ %.2f（alpha %.2f）" % [a, lp.alpha]
		if bad != "":
			_fail("items: かたまりの うすれ（カメラから %.1f m）: %s" % [d, bad])
		else:
			_info("items: lump fade at %.1f m ok (alpha %.2f)" % [d, lp.alpha])
	cam.global_position = lp.global_position + Vector3(0, 0, 12.0)
	lp.ghost = true
	await get_tree().process_frame
	var ga := 1.0
	for m in _item_mats(lp):
		ga = minf(ga, m.albedo_color.a)
	if lp.alpha > 0.36 or ga > 0.36:
		_fail("items: すけた かたまりが こい（alpha %.2f、マテリアル %.2f）" % [lp.alpha, ga])
	lp.ghost = false
	lp.wobble()
	var most := 0.0
	for i in 10:
		await get_tree().process_frame
		most = maxf(most, absf(lp._body.scale.y - 1.0))
	if most < 0.05:
		_fail("items: ぶつかった かたまりが ゆれない（いちばん %.3f）" % most)
	else:
		_info("items: lump ghost %.2f, wobble %.2f ok" % [ga, most])
	sv.queue_free()
	await get_tree().process_frame


## ことばと 遊びを つなぐ しらべ（げんいんの 挿絵の ページ・カルテの 紙の 行）
func _check_words_match_play() -> void:
	await _check_reveal_pics()
	await _check_karte_lines()
	Game.show_title()
	await get_tree().process_frame
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)


## げんいんを 明かす ページ（「ピコッと はっけん！」）に その ものしりカードの 挿絵が 出る 話
const REVEAL_EPS := ["ep01", "ep02", "ep03"]


## 「ピコッと はっけん！」の ページの 挿絵（talk.gd の "pic"）：絵の ファイルが あれば わくに 挿絵・カードの 名前・小さい ピコ、
## 無ければ（T.art_off で ためす）ふだんの ページ（ピコの 大きい 絵）。どちらも 文は ふきだしに 入り、画面から 出ない
func _check_reveal_pics() -> void:
	_info("=== reveal pictures ===")
	for id in REVEAL_EPS:
		var ep := EpisodeDB.get_episode(id)
		var shown := 0
		for i in ep["scenes"].size():
			var a: Dictionary = ep["scenes"][i].get("after", {})
			if a.get("banner", "") != "ピコッと はっけん！":
				continue
			var ls: Array = a.get("lines", [])
			for j in ls.size():
				var l: Dictionary = ls[j]
				if not l.has("pic"):
					continue
				var pic: String = l["pic"]
				if T.art("cards/card_%s" % pic) == null:
					_fail("reveal: %s scene %d page %d の 挿絵 cards/card_%s.png が 無い" % [id, i, j, pic])
					continue
				var place := pic.get_slice("_", 0)
				var title: String = StageDB.get_stage(place)["cards"][pic.substr(place.length() + 1)]["title"]
				for off in [false, true]:
					if off:
						T.art_off.append("cards/card_%s" % pic)
					var where := "reveal: %s scene %d page %d%s" % [id, i, j, "（絵なし）" if off else ""]
					Game.start_episode(id, "after", i, "")
					await _wait_focus()
					var t := Game.screen()
					if not (t is TalkScreen):
						_fail("%s: あとの はなしの 画面が 出ない" % where)
						T.art_off.clear()
						continue
					t.page = j
					t._show()
					await get_tree().process_frame
					await get_tree().process_frame
					var p: Control = t._portrait
					var frame: Rect2 = t._backdrop.get_global_rect()
					if off:
						if p.name == "PicPortrait" or p.size != TalkScreen.PORTRAIT_SIZE:
							_fail("%s: 挿絵が 無いのに ふだんの 絵で ない（%s %s）" % [where, p.name, p.size])
					elif p.name != "PicPortrait":
						_fail("%s: げんいんの 挿絵が 出て いない（%s）" % [where, p.name])
					else:
						var art := p.get_node_or_null("CardPic") as TextureRect
						var pico := p.get_node_or_null("PicPico") as Control
						if art == null or art.texture == null or not art.is_visible_in_tree():
							_fail("%s: 挿絵の 絵が 見えない" % where)
						elif not frame.grow(1.0).encloses(art.get_global_rect()):
							_fail("%s: 挿絵が わくから 出て いる（%s / わく %s）" % [where, art.get_global_rect(), frame])
						var names: Array = p.find_children("*", "Label", true, false).filter(func(n): return n.text == title and n.is_visible_in_tree())
						if names.is_empty() or not frame.encloses(names[0].get_global_rect()):
							_fail("%s: カードの 名前「%s」が わくの 中に 出て いない" % [where, title])
						if pico == null or not pico.is_visible_in_tree() or pico.size.x > TalkScreen.PORTRAIT_SIZE.x * 0.5:
							_fail("%s: ピコが 小さく 出て いない" % where)
						elif pico.get_global_rect().intersects(t._bubble.get_global_rect()):
							_fail("%s: 小さい ピコが ふきだしに かかる" % where)
						else:
							shown += 1
					_check_screen(t, where)
					T.art_off.clear()
		if shown == 0:
			_fail("reveal: %s の「ピコッと はっけん！」に げんいんの 挿絵（\"pic\"）の ページが ない" % id)
		else:
			_info("reveal %s: %d page(s) with the culprit picture" % [id, shown])


## カルテの 紙（karte_sheet.gd）：3 つの 段の 文は どれも 2 行まで（挿絵の 列を 空けた 幅で）、げんいんの タイプの 行は
## 見出しが PATTERN_HEAD で、ひとことは 1 行で はんこの 列と いっしょに 紙の 中。紙の 高さは MAX_HEIGHT まで（カルテ 2 は あと 数 px）
func _check_karte_lines() -> void:
	_info("=== karte lines ===")
	for ep in EpisodeDB.EPISODES:
		var id: String = ep["id"]
		var sh := KarteSheet.build(ep, true)
		sh.theme = Game.theme
		add_child(sh)
		await get_tree().process_frame
		await get_tree().process_frame
		var h := sh.get_combined_minimum_size().y
		if h > KarteSheet.MAX_HEIGHT:
			_fail("karte lines: %s の 紙が 高すぎる（%.0f px。%.0f まで）" % [id, h, KarteSheet.MAX_HEIGHT])
		var paper := sh.get_global_rect()
		var counts: Array[int] = []
		var head_ok := false
		for n in sh.find_children("*", "Label", true, false):
			var lb := n as Label
			for key in KarteSheet.KEYS:
				if lb.text == T.nobreak(ep["karte"][key]) or lb.text == ep["karte"][key]:
					counts.append(lb.get_line_count())
					if lb.get_line_count() > 2:
						_fail("karte lines: %s の %s が %d 行（2 行まで）：%s" % [id, key, lb.get_line_count(), ep["karte"][key]])
			if lb.text == KarteSheet.PATTERN_HEAD:
				head_ok = true
			for pk in EpisodeDB.patterns(ep):
				if lb.text == EpisodeDB.pattern_msg(ep, pk):
					var end_x := lb.get_global_rect().end.x + KarteSheet.STAMP_GAP + KarteSheet.STAMP_ART
					if lb.get_line_count() != 1 or end_x > paper.end.x + 1.0:
						_fail("karte lines: %s の タイプ %s の ひとことが 紙に 入らない（右はし %.0f / 紙 %.0f）：%s" % [id, pk, end_x, paper.end.x, lb.text])
		if counts.size() != 3:
			_fail("karte lines: %s の 3 つの 段の 文が 見つからない（%d）" % [id, counts.size()])
		if not head_ok:
			_fail("karte lines: %s に 見出し「%s」が ない" % [id, KarteSheet.PATTERN_HEAD])
		_info("karte lines %s: %.0f px, lines %s" % [id, h, counts])
		sh.queue_free()


# ---------------------------------------------------------------- ↑ だけを おす 子（1 話の 口の はじめの 1 ぷん・しょうちょうの おく）
## 口：した（舌）の 上の むしばきん（3 びょう いないに 船の まえ）・↑ だけで 40 びょう ハートが へらない（もどした あと
## むしばきんの 前で とまる）・うちかたの ヒント（"on": "aim" と "unless": "shot"。出る コマに てきが まえに いる）・
## しまった ゴールから もどす。い（胃）：もどさない（↑ だけで ハート・おうえんが 前と 同じ）。
## くだ：おくから はじめへ はこぶ まで 10 びょう いない
func _check_first_minute() -> void:
	if _only_place == "" or _only_place == "mouth":
		await _check_fm_up_only()
		await _check_fm_aim_left()
		await _check_fm_fire_first()
		await _check_fm_goal_back()
	if _only_place == "" or _only_place == "stomach":
		await _check_fm_stomach()
	for id in ["intestine", "vessel"]:
		if _only_place == "" or _only_place == id:
			await _check_fm_tube_end(id)


func _fm_start_ep01(sd: int) -> Level:
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "off")
	seed(sd)
	Game.start_episode("ep01", "scene", 0)
	var lvl: Level = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	_said.clear()
	return lvl


## うちかたの ヒント（ep01 の 口の "on": "aim"）の 文
func _fm_fire_text() -> String:
	for h in EpisodeDB.get_episode("ep01")["scenes"][0]["hints"]:
		if String(h.get("on", "")) == "aim":
			return String(h["text"])
	return ""


## 船の まえ（20° いない・25 m いない）で、画面の まん中の ほう（よこ 15〜85%、たて 70% より 上）に うつる むしばきんが いる
func _fm_germ_clearly_in_front(lvl: Level) -> bool:
	var p = lvl.player
	var cam: Camera3D = get_viewport().get_camera_3d()
	var vs := get_viewport().get_visible_rect().size
	for e in get_tree().get_nodes_in_group("enemy"):
		if not e.get("alive"):
			continue
		var to: Vector3 = e.global_position - p.global_position
		to.y = 0.0
		if to.length() > 25.0 or to.length() < 0.1 or rad_to_deg(p.heading.angle_to(to.normalized())) > 20.0:
			continue
		if cam == null or cam.is_position_behind(e.global_position):
			continue
		var sp := cam.unproject_position(e.global_position)
		if sp.x > vs.x * 0.15 and sp.x < vs.x * 0.85 and sp.y > 0.0 and sp.y < vs.y * 0.7:
			return true
	return false


## うちかたの ヒントの 「てきが まえに いる」を テストが 自分で はかる（Level._aim_now を 使わない）：船の まえ 40° いない・
## とどく きょり いない（Player.AIM_CONE と _auto_aim の きょり Level.aim_range()。口は 9 m）で、画面の 中（はしの 5% より 内がわ）に うつり、HUD の わく（ふきだしの
## ほかは）の 下に ない むしばきん
func _fm_aim_in_view(lvl: Level) -> bool:
	var p = lvl.player
	var cam: Camera3D = get_viewport().get_camera_3d()
	var vs := get_viewport().get_visible_rect().size
	var rects: Dictionary = Game.hud.hud_rects()
	for e in get_tree().get_nodes_in_group("enemy"):
		if not e.get("alive"):
			continue
		var to: Vector3 = e.global_position - p.global_position
		to.y = 0.0
		if to.length() > lvl.aim_range() or to.length() < 0.1 or rad_to_deg(p.heading.angle_to(to.normalized())) > Player.AIM_CONE:
			continue
		if cam == null or cam.is_position_behind(e.global_position):
			continue
		var sp := cam.unproject_position(e.global_position)
		if sp.x < vs.x * 0.05 or sp.x > vs.x * 0.95 or sp.y < vs.y * 0.05 or sp.y > vs.y * 0.95:
			continue
		var under := false
		for k in rects:
			if k != "pico" and (rects[k] as Rect2).has_point(sp):
				under = true
		if not under:
			return true
	return false


## うちかたの ヒントの 文（1 回め・2 回め）
func _fm_fire_texts() -> Array:
	for h in EpisodeDB.get_episode("ep01")["scenes"][0]["hints"]:
		if String(h.get("on", "")) == "aim":
			return [String(h["text"]), String(h.get("again_text", h["text"]))]
	return []


## ↑ だけ（3 本・40 びょう）：3 びょう いないに むしばきんが 船の まえに 見える・ハートが へらない（もどした あと むしばきんの
## 前で とまる）・うちかたの ヒントは 出る コマに てきが まえに いる（テストが 自分で はかる）・20 びょう までに 1 回・2 回めは
## みじかい 文・3 回めからは とまって いる あいだ Level.PARKED_AGAIN 秒ごと
func _check_fm_up_only() -> void:
	var fires := _fm_fire_texts()
	if fires.is_empty():
		_fail("first minute: ep01 の 口に うちかたの ヒント（\"on\": \"aim\"）が ない")
		return
	for t in fires:
		for pr in EpisodeDB.text_problems(t):
			_fail("first minute: 「%s」: %s" % [t, pr])
	for sd in 3:
		var lvl := await _fm_start_ep01(1000 + sd)
		var p = lvl.player
		var where := "first minute ↑ だけ seed %d" % sd
		Input.action_press("move_up")
		var seen := -1.0
		var lost := -1.0
		var hint_at: Array[float] = []
		var no_germ: Array[float] = []
		var second_short := true
		var n_said := 0
		var intro := String(lvl.stage.get("intro", ""))
		var after_intro := -1.0          # はじめの ひとことの つぎの 文が 出た 時（それまで intro が 出て いる）
		while lvl.elapsed < 40.0 and not lvl.finished:
			await get_tree().physics_frame
			if after_intro < 0.0 and n_said < _said.size() and _said[_said.size() - 1][1] != intro:
				after_intro = lvl.elapsed
			if seen < 0.0 and _fm_germ_clearly_in_front(lvl):
				seen = lvl.elapsed
			if lost < 0.0 and p.hearts < Player.MAX_HEARTS:
				lost = lvl.elapsed
			while n_said < _said.size():
				var t: String = _said[n_said][1]
				if t == fires[0] or t == fires[1]:
					hint_at.append(snappedf(lvl.elapsed, 0.1))
					if not _fm_aim_in_view(lvl):
						no_germ.append(snappedf(lvl.elapsed, 0.1))
					if hint_at.size() == 2 and t != fires[1]:
						second_short = false
				n_said += 1
		Input.action_release("move_up")
		var got := "%s: まえに 見えた %.1f 秒・ハート %s・うちかたの ヒント %s（てきが まえに いない とき %s）・てきの 前で とまった %.1f 秒" % [
			where, seen, "へらない" if lost < 0.0 else "%.1f 秒で へった" % lost, hint_at, no_germ, lvl.lead_parked]
		var bad := false
		if seen < 0.0 or seen > 3.0:
			_fail("%s（3 びょう いないに むしばきんが 船の まえに 見えない）" % got)
			bad = true
		if lost >= 0.0:
			_fail("%s（↑ だけで 40 びょうに ハートが へった）" % got)
			bad = true
		if not no_germ.is_empty():
			_fail("%s（うちかたの ヒントが てきの まえに いない ときに 出た）" % got)
			bad = true
		# 3 回めからは みちびきで とまって いる あいだ Level.PARKED_AGAIN 秒ごと（見なおし 3 の A5 で かえた。前は「3 回めは ない」）
		var gaps_ok := true
		for i in range(2, hint_at.size()):
			if hint_at[i] - hint_at[i - 1] < Level.PARKED_AGAIN - 0.2:
				gaps_ok = false
		if hint_at.is_empty() or hint_at[0] > 20.0 or not second_short or not gaps_ok:
			_fail("%s（うちかたの ヒントは 20 びょう までに 1 回、2 回めは みじかい 文、3 回めからは %.0f びょうごと）" % [got, Level.PARKED_AGAIN])
			bad = true
		if lvl.lead_parked < 5.0:
			_fail("%s（もどした あと むしばきんの 前で とまらない）" % got)
			bad = true
		if after_intro < Level.read_time(intro, 6.0) - 0.1:
			_fail("%s（はじめの ひとことが %.1f 秒で ほかの 文に かわった：読む 時間 %.1f 秒）" % [got, after_intro, Level.read_time(intro, 6.0)])
			bad = true
		if not bad:
			_info(got)
		Game.unload_level()
		await get_tree().process_frame


## ← だけ（30 びょう。その 場で まわる）：うちかたの ヒントは てきが まえに いる コマ だけ（まわって いて、てきが まえを
## とおる ときだけ）。前は 2 びょう前に 見えた てき・よこ 9 m の てきでも 出て、ヒントの とき てきは 170° うしろに いた
func _check_fm_aim_left() -> void:
	var fires := _fm_fire_texts()
	var lvl := await _fm_start_ep01(1000)
	Input.action_press("move_left")
	var hint_at: Array[float] = []
	var no_germ: Array[float] = []
	var in_view := 0.0
	var n_said := 0
	while lvl.elapsed < 30.0 and not lvl.finished:
		await get_tree().physics_frame
		if _fm_aim_in_view(lvl):
			in_view += 1.0 / 60.0
		while n_said < _said.size():
			var t: String = _said[n_said][1]
			if t == fires[0] or t == fires[1]:
				hint_at.append(snappedf(lvl.elapsed, 0.1))
				if not _fm_aim_in_view(lvl):
					no_germ.append(snappedf(lvl.elapsed, 0.1))
			n_said += 1
	Input.action_release("move_left")
	var got := "first minute ← だけ: うちかたの ヒント %s（てきが まえに いない とき %s）・てきが まえに いた %.1f 秒" % [hint_at, no_germ, in_view]
	if not no_germ.is_empty():
		_fail("%s（うちかたの ヒントが てきの まえに いない ときに 出た）" % got)
	else:
		_info(got)
	Game.unload_level()
	await get_tree().process_frame
	# うしろ（くちびるの ほう）を 向いて とまる：てきは どれも まえに いないので、うちかたの ヒントは 出ない
	# （てきが いなくても 出す こわれかたは、← だけでは まわる うちに てきが まえを とおるので 見のがす）
	lvl = await _fm_start_ep01(1000)
	var p = lvl.player
	Input.action_press("move_left")
	while lvl.elapsed < 5.0 and p.heading.dot(Vector3.BACK) < 0.97:
		await get_tree().physics_frame
	Input.action_release("move_left")
	var turned := lvl.elapsed
	var t_view := 0.0
	var says: Array[float] = []
	n_said = _said.size()
	while lvl.elapsed < 25.0:
		await get_tree().physics_frame
		if _fm_aim_in_view(lvl):
			t_view += 1.0 / 60.0
		while n_said < _said.size():
			if _said[n_said][1] == fires[0] or _said[n_said][1] == fires[1]:
				says.append(snappedf(lvl.elapsed, 0.1))
			n_said += 1
	got = "first minute うしろを 向く（%.1f 秒で まわった）: てきが まえに いた %.1f 秒・うちかたの ヒント %s" % [turned, t_view, says]
	if p.heading.dot(Vector3.BACK) < 0.9 or t_view > 0.0:
		_fail("%s（うしろを 向けない・てきが まえに いる：この しらべが 何も 見て いない）" % got)
	elif not says.is_empty():
		_fail("%s（てきが まえに いないのに うちかたの ヒントが 出た）" % got)
	else:
		_info(got)
	Game.unload_level()
	await get_tree().process_frame


## ↑ と おくすりを はじめから（3 本）：うちかたの ヒントは 出ない（"unless": "shot"）・FM_FIRST_KILL びょうで 1 ぴき いじょう。
## （パック 7 で 15 → 20 びょう：口の おくすりが とどく きょりを 9 m に した ので、まっすぐ すすむ 船は よこ 5 m の した（舌）の
## むしばきんを とおりすぎる ことが あり、そのときは のどから もどされた あと 15〜17 びょうで やっつける。3 本の うち 2 本は 2.3 びょう）
## うって いない 子に 出た ヒントは、うったら 1 びょうで 消える
const FM_FIRST_KILL := 20.0
func _check_fm_fire_first() -> void:
	var fire := _fm_fire_text()
	for sd in 3:
		var lvl := await _fm_start_ep01(1000 + sd)
		var where := "first minute ↑＋おくすり seed %d" % sd
		Input.action_press("move_up")
		Input.action_press("action")
		var c15 := -1        # FM_FIRST_KILL びょうの 数（名前は 前の まま）
		while lvl.elapsed < 30.0 and not lvl.finished:
			await get_tree().physics_frame
			if c15 < 0 and lvl.elapsed >= FM_FIRST_KILL:
				c15 = lvl._mission("defeat").current
		Input.action_release("move_up")
		Input.action_release("action")
		var said_fire := false
		for s2 in _said:
			said_fire = said_fire or s2[1] == fire
		var got := "%s: うった %d 発・%.0f びょうで %d/4・うちかたの ヒント %s" % [where, lvl.shots, FM_FIRST_KILL, c15, "出た" if said_fire else "出ない"]
		if said_fire or lvl.shots == 0:
			_fail("%s（もう うって いる 子に うちかたの ヒントが 出た）" % got)
		elif c15 < 1:
			_fail("%s（↑ と おくすりで %.0f びょうに 1 ぴきも やっつけない）" % [got, FM_FIRST_KILL])
		else:
			_info(got)
		Game.unload_level()
		await get_tree().process_frame
	# 出て いる ヒントは うったら 消える（↑ だけで ヒントが 出るまで。前は 何も おさないで、はじめから まえに いた みぎの おくの は の
	# むしばきんで 出して いた。口の おくすりが とどく きょりを 9 m に した（パック 7）ので、スタートからは どの むしばきんにも
	# とどかず、ヒントは 出ない。↑ だけの 子には 15 びょうごろ、もどった 先の した（舌）の むしばきんで 出る）
	var lvl := await _fm_start_ep01(1000)
	Input.action_press("move_up")
	while lvl.elapsed < 25.0:
		await get_tree().physics_frame
		if Game.hud.is_busy() and String(Game.hud._msg_label.text).replace("\u2060", "") == fire:
			break
	Input.action_release("move_up")
	var shown: bool = String(Game.hud._msg_label.text).replace("\u2060", "") == fire and Game.hud.is_busy()
	Input.action_press("action")
	var t0 := lvl.elapsed
	while lvl.elapsed < t0 + 1.3:
		await get_tree().physics_frame
	Input.action_release("action")
	var still: bool = String(Game.hud._msg_label.text).replace("\u2060", "") == fire and Game.hud.is_busy()
	var got := "first minute ヒントを 消す：何も おさないで ヒント %s（%.1f 秒）、うって 1.3 秒あと %s" % ["出た" if shown else "出ない", t0, "のこる" if still else "消えた"]
	if not shown or still:
		_fail(got)
	else:
		_info(got)
	Game.unload_level()
	await get_tree().process_frame


## しまった ゴール（口・↑ だけ）：のどに 来たら 3 びょう いないに 行き先（むしばきん）の ほうへ 向く・ひとこと（"goal_back_say"）は
## おとずれ 1 回に 1 回・ゴールに 6 m より 近づかない（くぐらない）・しまって いる あいだ わっかは 見えない。むしばきんを
## ぜんぶ やっつけたら わっかが 見え、そこへ 行ける
func _check_fm_goal_back() -> void:
	var line := String(StageDB.get_stage("mouth").get("goal_back_say", ""))
	for pr in EpisodeDB.text_problems(line):
		_fail("goal back: 「%s」: %s" % [line, pr])
	for sd in 2:
		var lvl := await _fm_start_ep01(1000 + sd)
		var p = lvl.player
		var g: Goal = lvl.goal
		var where := "goal back seed %d" % sd
		Input.action_press("move_up")
		var in_at := -1.0
		var turned_at := -1.0
		var near := INF
		var ring_seen := false
		var lines_n := -1
		while lvl.elapsed < 20.0:
			await get_tree().physics_frame
			var d := Vector2(p.global_position.x - g.global_position.x, p.global_position.z - g.global_position.z).length()
			near = minf(near, d)
			ring_seen = ring_seen or g.ring_shown()
			if in_at < 0.0 and d < Level.GOAL_BACK_R:
				in_at = lvl.elapsed
			if in_at >= 0.0 and turned_at < 0.0:
				var to: Vector3 = lvl.current_target_position() - p.global_position
				to.y = 0.0
				if rad_to_deg(p.heading.angle_to(to.normalized())) < 30.0:
					turned_at = lvl.elapsed
			if lines_n < 0 and Game.hud.is_busy() and String(Game.hud._msg_label.text).replace("\u2060", "") == line:
				await get_tree().process_frame
				lines_n = Game.hud.msg_lines(line)   # いちばん ひろい はばで（船を よけて せまく した ときでは ない）
		Input.action_release("move_up")
		var says := 0
		for s2 in _said:
			if s2[1] == line:
				says += 1
		var got := "%s: のどに %.1f 秒・行き先へ 向いた %.1f 秒・ゴールまで いちばん 近く %.1f m・ひとこと %d 回（%d 行）・わっか %s" % [
			where, in_at, turned_at, near, says, lines_n, "見えた" if ring_seen else "見えない"]
		if in_at < 0.0:
			_fail("%s（↑ だけで のどへ 行かない：この しらべが 何も 見て いない）" % got)
		elif turned_at < 0.0 or turned_at - in_at > 3.0:
			_fail("%s（3 びょう いないに もどる 向きに ならない）" % got)
		elif near < 6.0 or ring_seen:
			_fail("%s（しまった ゴールに ちかづきすぎ・わっかが 見えた）" % got)
		elif says != 1 or lines_n != 1:
			_fail("%s（ひとことは 1 回・1 行）" % got)
		else:
			_info(got)
		Game.unload_level()
		await get_tree().process_frame
	# ひらいたら わっかが 見えて、そこへ 行ける（やっつけた ことに して、ゴールの 手前から ↑）
	var lvl := await _fm_start_ep01(1000)
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.get("alive"):
			lvl._on_enemy_died(e)
	await get_tree().physics_frame
	var open_ring := lvl.goal.ring_shown() and not lvl.goal.locked
	var p = lvl.player
	p.global_position = lvl.goal.global_position + Vector3(0, 1.0, 14.0)
	p.heading = Vector3.FORWARD
	Input.action_press("move_up")
	while lvl.elapsed < 8.0 and not lvl.finished:
		await get_tree().physics_frame
	Input.action_release("move_up")
	var got := "goal back ひらいた ゴール：わっか %s・クリア %s・もどした %d 回" % ["見える" if open_ring else "見えない", lvl.finished, lvl.goal_backs]
	if not open_ring or not lvl.finished or lvl.goal_backs > 0:
		_fail(got)
	else:
		_info(got)
	Game.unload_level()
	await get_tree().process_frame


## くだの おく（しょうちょう・けっかん）：↑ だけ・何も おさない で おくに ついて から TUBE_END_BACK 秒（10 びょう いない）で はじめへ。
## しらせは 1 回・1 行
func _check_fm_tube_end(id: String) -> void:
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "off")
	SaveData.data["steer_guide_seen"] = true
	SaveData.data["tube_skills"] = SaveData.TUBE_SKILLS.duplicate()
	# 何も おさない 走りは けっかんだけ（しょうちょうは ながれが 弱く、何も おさないと おくに つかない。ついた ことに ならない
	# 走りは 何も 見て いないので しない）
	for plan in (["up", "none"] if id == "vessel" else ["up"]):
		seed(1000)
		await _start_place_wait(id, 1)
		var lvl: Level = Game.level
		lvl.player.invulnerable = 9999.0
		_said.clear()
		if plan == "up":
			Input.action_press("move_up")
		var arrive := -1.0
		var back := -1.0
		var lines_n := -1
		while is_instance_valid(lvl) and lvl.elapsed < 150.0 and not lvl.finished and back < 0.0:
			await get_tree().physics_frame
			lvl.player.invulnerable = 9999.0
			if arrive < 0.0 and lvl.path.progress_at(lvl.player.global_position) >= lvl.path.total - Level.TUBE_END_ZONE and not lvl._non_reach_done():
				arrive = lvl.elapsed
			if lvl.tube_end_backs > 0:
				back = lvl.elapsed
			if lines_n < 0 and Game.hud.is_busy() and Level.is_tube_end_line(String(Game.hud._msg_label.text)):
				await get_tree().process_frame
				lines_n = Game.hud.msg_lines(String(Game.hud._msg_label.text).replace("\u2060", ""))   # いちばん ひろい はばで
		Input.action_release("move_up")
		var says := 0
		for s2 in _said:
			if Level.is_tube_end_line(String(s2[1])):   # のこりを 言う しらせ（見なおし 3 の パック B）
				says += 1
		var got := "tube end %s %s: おくに %.1f 秒・はじめへ %.1f 秒（%.1f 秒 まった）・しらせ %d 回 %d 行" % [id, plan, arrive, back, back - arrive, says, lines_n]
		if arrive < 0.0:
			_fail("%s（おくに つかない：この しらべが 何も 見て いない）" % got)
		elif back < 0.0 or back - arrive > 10.0:
			_fail("%s（おくで 10 びょうより 長く まった）" % got)
		elif says != 1 or lines_n != 1:
			_fail("%s（しらせは 1 回・1 行）" % got)
		else:
			_info(got)
		Game.unload_level()
		await get_tree().process_frame


## い（胃）（2 話・3 話の 場面、↑ だけ 45 びょう）：しまった ゴールから もどさない（"goal_back_say" の ない 場所）。
## ハートと かべの さいぼうは 前（もどす まえ）と 同じ：3 話は へらない・3/3、2 話は 1 つまで（33 びょうの ピロリきん）。
## もどして いた ときは 3 話で いえきの いけに 2 回 はこばれ、45 びょうで 2/3、2 話は 3 つ へった
## 見なおし 4 の 21 番（スタートを 3.5 m 前へ・かべの さいぼう 1 を スタートの ひだり前へ）で かえた 数：3 話は 60 びょうで 3/3
## （↑ だけで 55.6 びょう。前は 41.4）。2 話は 45 びょうで ハート 3 つまで：↑ だけの 道は 向きが 0.5° ずれる だけで かわり、
## 前の スタートでも ±0.5〜2° で 45 びょうまでに 1・3・5・3・1・3・2（いまの スタートは 2・0・3・3・3・2・2）。1 は 運の よい 1 本だった
func _check_fm_stomach() -> void:
	for want in [["ep02", 2, 3, 0, 45.0], ["ep03", 2, 0, 3, 60.0]]:
		SaveData.reset()
		SaveData.set_setting("volume", 0.0)
		SaveData.set_setting("touch", "off")
		seed(1)
		Game.start_episode(want[0], "scene", want[1])
		var lvl: Level = Game.level
		while not lvl.started:
			await get_tree().physics_frame
		var where := "first minute い（胃）%s:%d ↑ だけ %.0f びょう" % [want[0], want[1], want[4]]
		if lvl.stage_id != "stomach":
			_fail("%s：い（胃）の 場面で ない（%s）" % [where, lvl.stage_id])
			Game.unload_level()
			await get_tree().process_frame
			continue
		var p = lvl.player
		Input.action_press("move_up")
		var lost := 0
		var last: int = p.hearts
		while lvl.elapsed < float(want[4]) and not lvl.finished:
			await get_tree().physics_frame
			if p.hearts < last:
				lost += 1
			last = p.hearts
		Input.action_release("move_up")
		var cheer = lvl._mission("cheer")
		var cells: int = cheer.current if cheer else -1
		var got := "%s: もどした %d 回・ハート %d へった・かべの さいぼう %d" % [where, lvl.goal_backs, lost, cells]
		if lvl.goal_backs > 0 or lvl.goal_back_on():
			_fail("%s（い（胃）で しまった ゴールから もどした）" % got)
		elif lost > want[2] or cells < want[3]:
			_fail("%s（↑ だけで 前より ハートが へる・おうえんが へる：ハート %d まで、さいぼう %d いじょう）" % [got, want[2], want[3]])
		else:
			_info(got)
		Game.unload_level()
		await get_tree().process_frame


# ---------------------------------------------------------------- 見なおし 2 の パック 4（くだと てきを フェアに）
## 1 つの 入口（--stage= の 場所だけ 回す）
func _check_fair_play() -> void:
	for id in SIDE_HOLD_PLACES:
		if _only_place == "" or _only_place == id:
			await _check_side_hold(id)
	if _only_place == "" or _only_place == "intestine":
		await _check_tube_rescue_ahead()
		await _check_delivery_steps()
		await _check_friend_near_fade()
		await _check_chase_let_go()
	if _only_place == "" or _only_place == "stomach":
		await _check_open_safe()
		await _check_arrow_behind()


## ながれの ある くだで よこの キーだけ（と ↑＋よこ）を 20 びょう おしても、かべに そって すすみ（SIDE_HOLD_MIN m より 先）、
## チェックポイントへ もどされない（player.gd の _flow_wall_slide）。てきは けす（地形と ながれだけを 見る）。
## 前は しょうちょうで ← だけ 42 m・→ だけ 29 m で とまり、もどしが 同じ 所へ もどして くりかえした
const SIDE_HOLD_PLACES := ["intestine", "vessel"]
const SIDE_HOLD_MIN := 60.0
const SIDE_HOLD_FAST := {"vessel": 185.0}
func _check_side_hold(id: String) -> void:
	for keys in [["move_left"], ["move_right"], ["move_up", "move_left"], ["move_up", "move_right"]]:
		await _start_place_wait(id, 2)
		var lvl = Game.level
		var p = lvl.player
		for e in get_tree().get_nodes_in_group("enemy"):
			if lvl.is_ancestor_of(e):
				e.queue_free()
		var where := "side hold %s %s" % [id, "+".join(PackedStringArray(keys))]
		var respawns := [0]
		p.respawned.connect(func(): respawns[0] += 1)
		var f0 := Engine.get_physics_frames()
		var slid := 0
		for k in keys:
			Input.action_press(k)
		var t := 0.0
		while t < 20.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			if p.wall_sliding:
				slid += 1
			if lvl.finished:
				break
		for k in keys:
			Input.action_release(k)
		var pr: float = lvl.path.progress_at(p.global_position)
		var rescues := 0
		for sd in _said:
			if int(sd[0]) >= f0 and (String(sd[1]).begins_with("はさまっちゃった") or String(sd[1]).begins_with("あれ？")):
				rescues += 1
		_info("%s: 20 びょうで %.0f m（かべを すべった コマ %d、もどし %d、やりなおし %d）" % [where, pr, slid, rescues, respawns[0]])
		if pr < SIDE_HOLD_MIN and not lvl.finished:
			_fail("%s: 20 びょうで %.0f m しか すすまない（%.0f m より 先へ。かべに おしつけて とまる）" % [where, pr, SIDE_HOLD_MIN])
		if respawns[0] > 0:
			_fail("%s: チェックポイントへ もどされた（%d 回）" % [where, respawns[0]])
		# けっかんは かべすべりの 前から ← だけで 202 m・→ だけで 198 m すすんで いた（とじこめられない）。すべりが すすむ 船を
		# おそく しない こと（かべに ふれて いる あいだ ずっと すべらせた 版は ← だけ 172 m だった。点検 4）
		if SIDE_HOLD_FAST.has(id) and keys.size() == 1 and pr < float(SIDE_HOLD_FAST[id]) and not lvl.finished:
			_fail("%s: 20 びょうで %.0f m（%.0f m より 先の はず。かべすべりが すすむ 船を おそく した）" % [where, pr, float(SIDE_HOLD_FAST[id])])
		Game.unload_level()
		await get_tree().process_frame


## ながれの ある くだの もどし（_rescue_ahead）：道の まん中の 線の 先（まえ）へ はこぶ。うしろ・かべの 中へ もどさない
func _check_tube_rescue_ahead() -> void:
	await _start_place_wait("intestine", 2)
	var lvl = Game.level
	var p = lvl.player
	var where := "tube rescue ahead"
	var c: Vector3 = lvl.path.sample(42.0)["position"]
	var fwd: Vector3 = lvl.path_direction_at(c)
	var side := Vector3(-fwd.z, 0.0, fwd.x)
	p.global_position = c + side * 3.0 + Vector3.UP * 1.2
	var pr0: float = lvl.path.progress_at(p.global_position)
	if not p._rescue_ahead():
		_fail("%s: もどせる 所が ない（道の まん中に ゆかが ない）" % where)
	else:
		var pr1: float = lvl.path.progress_at(p.global_position)
		var off: float = lvl.path.nearest_segment(p.global_position)["dist"]
		_info("%s: %.1f m → %.1f m、道の まん中から %.1f m" % [where, pr0, pr1, off])
		if pr1 < pr0 + 2.0:
			_fail("%s: まえへ はこばない（%.1f → %.1f m）" % [where, pr0, pr1])
		if off > 2.5:
			_fail("%s: 道の まん中から %.1f m（かべぎわの まま）" % [where, off])
	Game.unload_level()
	await get_tree().process_frame


## じゅうもうへの とどけ（ほんとうに 走って とどける。点検 1）：
##  1. 船は じゅうもうへ むかって すすみ、とどける あいだ じゅうもうの 手前（DeliverZone.HOLD_FRONT）で とまる
##  2. 数は 1 つずつ（DELIVER_GAP の 間を あけて）、ポケットも 1 つずつ へる
##  3. 数が ふえる たびに 船は 画面の 中で、じゅうもうが カメラと 船の あいだに ない（かくれて いない）
##  4. とぶ えいようは 画面の 中に 見えて（1 つ FLY_ON_SCREEN コマ いじょう）、大きさ DELIVER_PX px いじょう
##  5. わたし おわると 船は また すすむ（とめっぱなしに しない）
##  6. じゅうもうが カメラと 船の あいだに 入った とき（船を じゅうもうの 先に 置く）、材質の 距離フェードが ほんとうに
##     じゅうもうの 手前まで かかって いる（see_through の 数だけで なく 材質を 見る）
const FLY_ON_SCREEN := 12
const DELIVER_PX := 10.0   # 前の 大きさ（0.55 → 0.22 倍）では 5 px ほど
func _check_delivery_steps() -> void:
	await _start_place_wait("intestine", 2)
	var lvl = Game.level
	var p = lvl.player
	var where := "delivery steps"
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e):
			e.queue_free()
	var zone: DeliverZone = null
	for z in get_tree().get_nodes_in_group("deliver"):
		if lvl.is_ancestor_of(z):
			zone = z
			break
	if zone == null:
		_fail("%s: とどけ先が ない" % where)
		Game.unload_level()
		return
	var m = lvl._mission("deliver")
	var pz: float = lvl.path.progress_at(zone.global_position)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var vs: Vector2 = get_viewport().get_visible_rect().size
	# 1. じゅうもうの 9 m 手前から じゅうもうへ むかって 走る（自動操縦の 行き先 ＝ じゅうもう）
	var start: Vector3 = lvl.path.sample(pz - 9.0)["position"]
	p.global_position = start + Vector3.UP * 1.2
	p.velocity = Vector3.ZERO
	p.heading = lvl.path_direction_at(start)
	lvl.camera.snap_to_target()
	for i in 10:
		await get_tree().physics_frame
	var n0: int = m.current if m else 0
	p.inventory.append_array(["nutrient", "nutrient", "nutrient"])
	var fwd: Vector3 = zone.hold_front()
	var steps: Array = []   # [秒, ふえた 数, ポケット]
	var t := 0.0
	var last := n0
	var hidden := 0
	var off_screen := 0
	var max_s := -99.0
	var held := 0
	var fly_frames := 0
	var min_px := 999.0
	var done_t := -1.0
	var moved_after := 0.0
	var s_done := 0.0
	while t < 7.0:
		p.autopilot_target = zone.global_position
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var sh: float = ((p.global_position as Vector3) - zone.global_position).dot(fwd)
		if zone.holds_ship():
			max_s = maxf(max_s, sh)
			if p.delivery_held:
				held += 1
		for f in zone.get_parent().get_children():
			if f is Node3D and String(f.name).begins_with("FlyingNutrient"):
				var fp: Vector3 = (f as Node3D).global_position
				if cam.is_position_behind(fp):
					continue
				var sp := cam.unproject_position(fp)
				if not Rect2(Vector2.ZERO, vs).has_point(sp):
					continue
				var r := (cam.unproject_position(fp + cam.global_transform.basis.x * 0.3 * (f as Node3D).scale.x) - sp).length()
				min_px = minf(min_px, r)
				fly_frames += 1
		var cur: int = m.current if m else 0
		if cur != last:
			steps.append([t, cur - last, p.inventory.count("nutrient")])
			var pp: Vector3 = p.global_position + Vector3.UP * 0.4
			var spp := cam.unproject_position(pp)
			if cam.is_position_behind(pp) or not Rect2(Vector2.ZERO, vs).has_point(spp):
				off_screen += 1
			var c := cam.global_position
			var zup: Vector3 = zone.model.global_transform.basis.y.normalized()
			var hits := Geometry3D.get_closest_points_between_segments(zone.global_position, zone.global_position + zup * 3.5, c, pp)
			if (hits[0] as Vector3).distance_to(hits[1]) < DeliverZone.SEE_R and c.distance_to(hits[1]) < c.distance_to(pp) - 0.3:
				hidden += 1
			last = cur
		if done_t < 0.0 and steps.size() >= 3 and not zone.holds_ship():
			done_t = t
			s_done = sh
		if done_t >= 0.0:
			moved_after = sh - s_done
			if t > done_t + 1.0:
				break
	p.autopilot_target = Vector3.INF
	_info("%s: 数の ふえかた %s、とめた コマ %d、船の いちばん 前 %.2f m（線 −%.1f）、かくれた %d、とぶ えいようの コマ %d（いちばん 小さい %.0f px）、わたした あと 1 びょうで %.1f m" % [where, str(steps), held, max_s, DeliverZone.HOLD_FRONT, hidden, fly_frames, min_px, moved_after])
	if steps.size() != 3:
		_fail("%s: 3 つ わたして 数が %d 回 ふえた（1 つずつ 3 回の はず。船が じゅうもうに とどかない？）: %s" % [where, steps.size(), str(steps)])
	for i in steps.size():
		if int(steps[i][1]) != 1:
			_fail("%s: 数が 1 どに %d ふえた" % [where, int(steps[i][1])])
		if i > 0 and float(steps[i][0]) - float(steps[i - 1][0]) < 0.15:
			_fail("%s: つぎの えいようまで %.2f 秒（いっぺんに 見える）" % [where, float(steps[i][0]) - float(steps[i - 1][0])])
	if held == 0 or max_s > -DeliverZone.HOLD_FRONT + 0.4:
		_fail("%s: わたす あいだ 船が じゅうもうの 手前で とまらない（いちばん 前 %.2f m、線 −%.1f m）" % [where, max_s, DeliverZone.HOLD_FRONT])
	if off_screen > 0:
		_fail("%s: わたした ときに 船が 画面の 外（%d 回）" % [where, off_screen])
	if hidden > 0:
		_fail("%s: わたした ときに じゅうもうが 船を かくして いる（%d 回）" % [where, hidden])
	if fly_frames < FLY_ON_SCREEN * steps.size():
		_fail("%s: とぶ えいようが 画面に うつる コマが %d（1 つ %d コマ いじょうの はず）" % [where, fly_frames, FLY_ON_SCREEN])
	elif min_px < DELIVER_PX:
		_fail("%s: とぶ えいようが 小さい（%.0f px）" % [where, min_px])
	if done_t < 0.0 or moved_after < 1.0:
		_fail("%s: わたし おわっても 船が すすまない（1 びょうで %.1f m）" % [where, moved_after])
	# 6. 船を じゅうもうの すぐ 先に 置く：カメラは うしろ ＝ じゅうもうが カメラと 船の あいだ
	var at: Vector3 = lvl.path.sample(pz + 1.6)["position"]
	var zs := zone.global_position
	at = Vector3(zs.x, at.y, zs.z) + (at - Vector3(zs.x, at.y, zs.z)).normalized() * 2.0
	p.global_position = at + Vector3.UP * 1.2
	p.velocity = Vector3.ZERO
	lvl.camera.snap_to_target()
	for i in 30:
		p.global_position = at + Vector3.UP * 1.2
		p.velocity = Vector3.ZERO
		await get_tree().physics_frame
	var c2: Vector3 = cam.global_position
	var zup2: Vector3 = zone.model.global_transform.basis.y.normalized()
	var ship: Vector3 = p.global_position + Vector3.UP * 0.4
	var hh := Geometry3D.get_closest_points_between_segments(zs, zs + zup2 * 3.5, c2, ship)
	if (hh[0] as Vector3).distance_to(hh[1]) >= DeliverZone.SEE_R:
		_fail("%s: じゅうもうが カメラと 船の あいだに ない（あみめの しらべが 何も 見て いない）" % where)
	else:
		# じゅうもうの カメラに いちばん 近い 所（太さ SEE_R の 手前の 面）までは ぬけて いる こと
		var near_face: float = c2.distance_to(hh[0]) - DeliverZone.SEE_R
		var mats: Array = zone.get("_mats")
		var worst := 999.0
		for mm in mats:
			var bm := mm as BaseMaterial3D
			if bm.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER:
				worst = -1.0
				break
			worst = minf(worst, bm.distance_fade_max_distance)
		_info("%s: じゅうもうの 手前の 面 %.1f m、材質の ぬく きょり %.1f m（材質 %d）" % [where, near_face, worst, mats.size()])
		if mats.is_empty() or worst < near_face + 0.5:
			_fail("%s: じゅうもうが 船を かくして いるのに 材質の 手前を ぬかない（ぬく きょり %.1f m、手前の 面 %.1f m）" % [where, worst, near_face])
	Game.unload_level()
	await get_tree().process_frame


## うろうろ する なかま（ぜんだまきん）は カメラの すぐ 近くを あみめで ぬく（材質の 距離フェード）。船の まわり（4 m より 先）は かえない。
## 材質は なかまごとの 写し（ほかの 場所の カード・ずかんの モデルを ぬかない）
func _check_friend_near_fade() -> void:
	await _start_place_wait("intestine", 2)
	var lvl = Game.level
	var where := "friend near fade"
	var seen := 0
	var mats_seen := {}
	for f in get_tree().get_nodes_in_group("friend"):
		if not lvl.is_ancestor_of(f) or f.get("move_kind") != "wander":
			continue
		seen += 1
		var mats: Array = f.near_mats
		if mats.is_empty():
			_fail("%s: %s に あみめの 材質が ない" % [where, f.kind])
		for mm in mats:
			var bm := mm as BaseMaterial3D
			if mats_seen.has(bm.get_instance_id()):
				_fail("%s: 材質を ほかの なかまと 共有して いる" % where)
			mats_seen[bm.get_instance_id()] = true
			if bm.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER:
				_fail("%s: %s の 材質が あみめで ない" % [where, f.kind])
				break
			if bm.distance_fade_max_distance > 4.0 or bm.distance_fade_min_distance < 0.5:
				_fail("%s: ぬく はんい %.1f〜%.1f m（カメラの すぐ 近く だけ）" % [where, bm.distance_fade_min_distance, bm.distance_fade_max_distance])
				break
	var card := ModelLib.character("zendama", 0.7)
	for mi in card.find_children("*", "MeshInstance3D", true, false):
		for i in (mi as MeshInstance3D).mesh.get_surface_count():
			var am := (mi as MeshInstance3D).get_active_material(i) as BaseMaterial3D
			if am != null and am.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED:
				_fail("%s: 場所の 外の モデル（カード・ずかん）まで あみめに なった" % where)
	card.free()
	_info("%s: うろうろ なかま %d、材質 %d" % [where, seen, mats_seen.size()])
	if seen == 0:
		_fail("%s: うろうろ なかまが いない（この テストが 何も 見て いない）" % where)
	Game.unload_level()
	await get_tree().process_frame


## てきに ふれた ときの きまり（player.gd の touch_excused）：
##  1. 場面の はじめ（opening_safe）は へらない
##  2. てきの まん中が カメラの うしろ・HUD の 札（ピコの ふきだし）の 下なら へらない（on_screen_clear）
##  3. 画面に 見えて いる てきには へる（この テストが 何かを 見て いる）。へらした てきは ひいて（recoil）、つづけて へらさない
func _check_open_safe() -> void:
	await _start_place_wait("stomach", 2)
	var lvl = Game.level
	var p = lvl.player
	var where := "open safe"
	var foe: Node3D = null
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e):
			if foe == null and e.has_method("fair_touch") and e.fair_touch():
				foe = e
			else:
				e.queue_free()
	if foe == null:
		_fail("%s: てきが いない" % where)
		Game.unload_level()
		return
	# 船は いけから とおい ひろい 所（Blender の (0, 5)：どの いけの ふちからも 12 m いじょう）で ためす。ふれて へる たびに 船は
	# はねかえる ので、スタート（いけ 1 の ふちから 7 m）の ままでは 2 回 はねて いけに 入り、いけの ハートを てきの ハートと
	# 数えて いた（見なおし 4 の 21 番で スタートを 3.5 m 前へ 出した とき）
	var open_at: Dictionary = lvl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0.0, 30.0, -5.0), Vector3(0.0, -10.0, -5.0), 1))
	if not open_at.is_empty():
		p.global_position = (open_at["position"] as Vector3) + Vector3.UP * 1.2
		p.velocity = Vector3.ZERO
		lvl.camera.snap_to_target()
	var cam: Camera3D = get_viewport().get_camera_3d()
	# ふれる 所：船の 画面の よこ（船と 同じ 高さ。船の まえは ピコの ふきだし（ヒント）の 上の はしに かかる ことが ある）
	var front := func() -> Vector3:
		var cx: Vector3 = get_viewport().get_camera_3d().global_transform.basis.x
		cx.y = 0.0
		return p.global_position + cx.normalized() * 0.9
	# 1.
	var h0: int = p.hearts
	var opened := false
	while lvl.elapsed < 1.5:
		foe.global_position = front.call()
		await get_tree().physics_frame
		opened = opened or p.opening_safe()
	if p.hearts != h0 or not opened or p.spared_why != "opening":
		_fail("%s: はじめの まもり：ハート %d → %d、まもり %s、わけ「%s」" % [where, h0, p.hearts, opened, p.spared_why])
	# まもりが おわるまで てきを とおくへ
	while p.opening_safe():
		foe.global_position = p.global_position + Vector3(0, 0, 30)
		await get_tree().physics_frame
	foe.recoil = 0.0
	_info("%s: はじめの まもり %.1f びょう（ひとこと %d 字）" % [where, lvl.elapsed, String(lvl.stage.get("intro", "")).length()])
	# 2.
	var behind: Vector3 = cam.global_position - cam.global_transform.basis.z * -2.0
	if p.on_screen_clear(behind):
		_fail("%s: カメラの うしろが 見える ことに なって いる" % where)
	if not p.on_screen_clear(p.global_position):
		_fail("%s: 船の 位置が 見えない ことに なって いる（HUD %s）" % [where, str(Game.hud.hud_rects())])
	Game.say("テストの ことば。ピコの ふきだしが 出て いる。", 5.0)
	await get_tree().process_frame
	var rects: Dictionary = Game.hud.hud_rects()
	if not rects.has("pico"):
		_fail("%s: ふきだしが 出ない（この テストが 何も 見て いない）" % where)
	else:
		var under: Vector3 = cam.project_position((rects["pico"] as Rect2).get_center(), 6.0)
		if p.on_screen_clear(under):
			_fail("%s: ふきだしの 下が 見える ことに なって いる" % where)
	# 2b. ゲームの きまりが ほんとうに 画面を 見る：見えて いた てき（seen_for は ゲームが 数える）でも、カメラを よそへ
	#     向けて 画面の 外に すると、ふれても へらない（わけ「unseen」）。seen_for は 0 に もどる
	var hurts := [0]
	p.hurt_happened.connect(func(): hurts[0] += 1)
	foe.recoil = 0.0
	p.invulnerable = 0.0
	var t := 0.0
	while t < 1.2:
		foe.global_position = p.global_position + (p.heading as Vector3) * 4.0   # 見えて いる、ふれない
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	var seen_up: float = float(foe.get("seen_for"))
	if seen_up < Enemy.SEEN_MIN:
		_fail("%s: 画面の まん中の てきを 1.2 びょう 見て seen_for %.2f（ゲームが 数えて いない）" % [where, seen_up])
	# touch_excused が on_screen_clear を つかう：見えて いた てき（seen_for 大）でも 画面の 外なら "unseen"
	lvl.camera.process_mode = Node.PROCESS_MODE_DISABLED
	var cam_local: Transform3D = cam.transform
	cam.global_transform = Transform3D(Basis.looking_at(-(p.heading as Vector3)), cam.global_position)
	foe.global_position = front.call()
	foe.seen_for = 10.0
	var why_direct: String = p.touch_excused(foe)
	if why_direct != "unseen":
		_fail("%s: 画面の 外の てきに ふれた ときの わけ「%s」（unseen の はず。touch_excused が 画面を 見て いない）" % [where, why_direct])
	var h2: int = hurts[0]
	var whys := {}
	t = 0.0
	while t < 1.0:
		foe.global_position = front.call()
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		whys[p.spared_why] = true
	var seen_off: float = float(foe.get("seen_for"))
	cam.transform = cam_local
	lvl.camera.process_mode = Node.PROCESS_MODE_INHERIT
	lvl.camera.snap_to_target()
	_info("%s: 見えて いた てき seen_for %.2f → 画面の 外で %.2f、ふれて ハート −%d（わけ %s）" % [where, seen_up, seen_off, hurts[0] - h2, str(whys.keys())])
	if hurts[0] != h2:
		_fail("%s: 画面の 外の てきに ふれて ハートが %d へった" % [where, hurts[0] - h2])
	if not whys.has("unseen"):
		_fail("%s: 画面の 外の てきの わけに「unseen」が ない（%s）" % [where, str(whys.keys())])
	if seen_off > 0.05:
		_fail("%s: 画面の 外に 1 びょう いた てきの seen_for が %.2f（0 に もどらない）" % [where, seen_off])
	# 3. 画面に 見えて いる てきには へる。へらした てきは ひき（recoil）、ふれつづけても つぎに へるのは Enemy.RECOIL 秒 あと
	#    （ちかちか 1.5 秒で また へらさない）。seen_for は ゲームが 数える（まず 見える 所に 1.2 びょう）
	Game.hud.cut_say("テストの ことば。ピコの ふきだしが 出て いる。", 0.0)
	foe.recoil = 0.0
	p.invulnerable = 0.0
	t = 0.0
	while t < 1.2:
		foe.global_position = p.global_position + (p.heading as Vector3) * 4.0
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	var whys3 := {}
	var hit_times: Array = []
	var c0: int = hurts[0]
	t = 0.0
	var recoiled := false
	while t < 4.0:
		foe.global_position = front.call()
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		recoiled = recoiled or p.spared_why == "recoil"
		whys3[p.spared_why] = true
		if hurts[0] != c0:
			hit_times.append(snappedf(t, 0.01))
			c0 = hurts[0]
	var gap := 99.0
	for i in range(1, hit_times.size()):
		gap = minf(gap, float(hit_times[i]) - float(hit_times[i - 1]))
	_info("%s: 見える てきに 4 びょう ふれつづけて へった 時 %s（ひいた %s、わけ %s）" % [where, str(hit_times), recoiled, str(whys3.keys())])
	if hit_times.is_empty():
		_fail("%s: 見える てきに 4 びょう ふれて ハートが へらない（この テストが 何も 見て いない）" % where)
	elif not recoiled or gap < Enemy.RECOIL - 0.1:
		_fail("%s: 見える てきに ふれつづけて %.2f 秒で また へった（%.1f 秒 ひく はず。ひいた %s）" % [where, gap, Enemy.RECOIL, recoiled])
	# 4. 見えだした ばかりの てき（Enemy.SEEN_MIN 秒 まだ）では へらない
	foe.recoil = 0.0
	p.invulnerable = 0.0
	var h4: int = hurts[0]
	foe.seen_for = 0.0
	var fresh := false
	t = 0.0
	while t < Enemy.SEEN_MIN * 0.5:
		foe.global_position = front.call()
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		fresh = fresh or (p.spared_why == "unseen" and foe.recoil > 0.0)
	if hurts[0] != h4 or not fresh:
		_fail("%s: 見えだした ばかりの てきで ハートが へった（%d）か、ひかない（わけ「%s」）" % [where, hurts[0] - h4, p.spared_why])
	Game.unload_level()
	await get_tree().process_frame


## 行き先が うしろ（ひろい 場所。い（胃）で 見る：行き先が 遠い）：矢印は「ふりかえる」の まがった 矢印に かわり、船の よこ（道の 上 ではない）に 出る。
## まえを むけば もとの 矢じるしに もどる
func _check_arrow_behind() -> void:
	await _start_place_wait("stomach", 30)
	var lvl = Game.level
	var p = lvl.player
	var where := "arrow behind"
	p.invulnerable = 9999.0
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e):
			e.set_physics_process(false)   # 行き先（てき）を うごかさない
	var tp: Vector3 = lvl.current_target_position()
	if tp == Vector3.INF:
		_fail("%s: 行き先が ない" % where)
		Game.unload_level()
		return
	var to: Vector3 = tp - p.global_position
	to.y = 0.0
	if to.length() < 8.0:
		p.global_position -= to.normalized() * 10.0
		to = tp - p.global_position
		to.y = 0.0
	for want_back in [true, false]:
		p.heading = (-to.normalized()) if want_back else to.normalized()
		p.model.rotation.y = HoverBody.yaw_for(p.heading)
		lvl.camera.snap_to_target()
		var shown := 0
		var beside := 0
		for i in 40:
			p.velocity = Vector3.ZERO
			await get_tree().physics_frame
			if i < 20 or not p.arrow.visible:
				continue
			var cam: Camera3D = get_viewport().get_camera_3d()
			var ship: Vector2 = cam.unproject_position(p.global_position)
			# いまの 行き先（てきは うろうろ する）を カメラから 見た 角。さかいめ（95°〜125°）の コマは 見ない
			var rel: Vector3 = cam.global_transform.basis.orthonormalized().inverse() * (lvl.current_target_position() - p.global_position)
			var ang := absf(rad_to_deg(atan2(rel.x, -rel.z)))
			if (want_back and ang < 125.0) or (not want_back and ang > 95.0):
				continue
			shown += 1
			if p.arrow_behind != want_back:
				_fail("%s: 行き先が %s なのに arrow_behind = %s" % [where, "うしろ" if want_back else "まえ", p.arrow_behind])
				break
			var turn: Node3D = p.arrow.get_node("Turn")
			var dart: Node3D = p.arrow.get_node("Dart")
			if turn.visible != want_back or dart.visible == want_back:
				_fail("%s: まがった 矢印 %s・矢じるし %s（うしろ %s）" % [where, turn.visible, dart.visible, want_back])
				break
			if want_back:
				var spot: Vector2 = cam.unproject_position(p.arrow.global_position)
				if absf(spot.x - ship.x) > 100.0:
					beside += 1
				# まがる がわの よこに 出て、矢じるしも その がわ（ひだりに 出たら ↶、みぎなら ↷。もとの 形は ↶）
				if signf(turn.scale.x) != -signf(spot.x - ship.x):
					_fail("%s: まがった 矢印の 向きが 出た がわと ちがう（よこ %.0f px、形 %s）" % [where, spot.x - ship.x, "↶" if turn.scale.x > 0 else "↷"])
					break
		if shown < 5:
			_fail("%s: 矢印が %d コマしか 出ない（%s。この テストが 何も 見て いない）" % [where, shown, "うしろ" if want_back else "まえ"])
		elif want_back and beside < shown:
			_fail("%s: まがった 矢印が 船の よこに ない（%d / %d）" % [where, beside, shown])
		_info("%s: %s で 矢印 %d コマ（よこ %d）" % [where, "うしろ" if want_back else "まえ", shown, beside])
	Game.unload_level()
	await get_tree().process_frame


## おいかける てき（あくだまきん）が ほんとうに ハートを へらしたら、Enemy.RECOIL_HURT_CHASE 秒 ひき、そのあとも 船が
## Enemy.LET_GO_FAR m より はなれるまで おいかけない（点検 2：← だけで かべぞいを すすむ 船が 2.8 びょうごとに へらされ、
## 3 つ とも なくなった）。船を とめた まま 8 びょう：2 かいめは へらない・てきは 船へ もどって こない
func _check_chase_let_go() -> void:
	await _start_place_wait("intestine", 2)
	var lvl = Game.level
	var p = lvl.player
	var where := "chase let go"
	var foe: Node3D = null
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e):
			if foe == null and e.get("behavior") == "chase":
				foe = e
			else:
				e.queue_free()
	if foe == null:
		_fail("%s: おいかける てきが いない" % where)
		Game.unload_level()
		return
	while p.opening_safe():
		await get_tree().physics_frame
	var stay: Vector3 = p.global_position
	var hurts := [0]
	p.hurt_happened.connect(func(): hurts[0] += 1)
	# 見える 所（船の 前 4 m）に 1.2 びょう、それから 船の 前に くっつけて 1 かい へらす
	var t := 0.0
	while t < 3.0 and hurts[0] == 0:
		var ahead: Vector3 = stay + (p.heading as Vector3) * (4.0 if t < 1.2 else 0.9)
		foe.global_position = ahead
		p.global_position = stay
		p.velocity = Vector3.ZERO
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	if hurts[0] == 0:
		_fail("%s: 見える おいかける てきに ふれて ハートが へらない（この テストが 何も 見て いない）" % where)
		Game.unload_level()
		return
	# はなして、てきの すきに させる（船は とめた まま）
	var closest := 99.0
	t = 0.0
	while t < 8.0:
		p.global_position = stay
		p.velocity = Vector3.ZERO
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if t > 1.0:
			closest = minf(closest, foe.global_position.distance_to(stay))
	_info("%s: へらした あと 8 びょう：もう −%d、てきの いちばん 近く %.1f m（ひく %.1f 秒）" % [where, hurts[0] - 1, closest, Enemy.RECOIL_HURT_CHASE])
	if hurts[0] > 1:
		_fail("%s: へらした あくだまきんが 8 びょうの うちに また へらした（%d）" % [where, hurts[0] - 1])
	if closest < 1.6:
		_fail("%s: へらした あくだまきんが すぐ 船へ もどって きた（%.1f m）" % [where, closest])
	Game.unload_level()
	await get_tree().process_frame


# ================================================================ 流れの 画面の 見た目（パック 5）
## 流れの 画面が どれも しんりょうじょの へやに 置かれ（絵が 無ければ 前の 1 色）、カルテえらびの えらんだ 行の しるし・
## むずかしさと ほしの べつの ふだ、クイズの 絵と 押せない あいだ、たびの 画面の 船の 絵、さいごの カルテの「ぜんぶ かいけつ」、
## かえた 画面の フォーカスと 1280×720 を 見る
const FLOW_ROOM_OFF := ["flow_bg", "flow_room", "zukan_bg"]
func _check_flow_look() -> void:
	_info("=== flow look (pack 5) ===")
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	for id in ["ep01", "ep02"]:
		SaveData.record_clear(id)
	var room := T.room_art()
	if room == "":
		_fail("flow look: へやの 絵（flow_room）が 無い")
	var shown := 0
	for off in [false, true]:
		if off:
			T.art_off.assign(FLOW_ROOM_OFF)
		for what in ["select", "guess", "enter", "hop", "exit", "cards", "karte0", "karte1", "karte2", "karte3", "review", "zukan", "consult"]:
			var scr: Control = await _flow_open(what)
			if scr == null:
				_fail("flow look: %s が 開かない" % what)
				continue
			var bd = scr.get("backdrop")
			var tag := "%s%s" % [what, "（絵なし）" if off else ""]
			if what == "consult":
				# はなしの 画面は 自分の へや（consult_bg）。流れの へやを かさねない
				if bd != null:
					_fail("flow look: はなしの 画面に 流れの へやが かさなった")
				continue
			if off:
				# 絵が 無い とき：前と 同じ（1 色の 紙。へやも ベールも 無い）
				if bd != null or scr.find_child("Backdrop", true, false) != null:
					_fail("flow look: %s に 絵が 無いのに へやが ある" % tag)
				var first: Node = scr.get_child(0)
				if not (first is ColorRect) or (first as ColorRect).color.a < 1.0:
					_fail("flow look: %s の いちばん 下が 1 色の 紙で ない" % tag)
			else:
				if bd == null or not (bd as Control).is_visible_in_tree():
					_fail("flow look: %s に へやの 絵が ない" % tag)
				else:
					var tr: TextureRect = (bd as Node).get_node_or_null("Room")
					if tr == null or tr.texture != T.art(room) or tr.get_global_rect().size.x < 1279.0 or tr.get_global_rect().size.y < 719.0:
						_fail("flow look: %s の へやの 絵が 画面いっぱいで ない" % tag)
					# へやは 画面の 色の 紙の すぐ 上（パネルや ボタンの 下）
					if (bd as Node).get_index() != 1:
						_fail("flow look: %s の へやが いちばん 下の 紙の すぐ 上に ない（%d ばんめ）" % [tag, (bd as Node).get_index()])
					shown += 1
			_flow_focus_fit(scr, tag)
	T.art_off.clear()
	_info("flow look: room %s on %d screens; without the picture the plain colour as before" % [room, shown])
	await _check_select_mark()
	await _check_select_fit_all()
	await _check_quiz_look()
	await _check_journey_ship()
	await _check_journey_overlap()
	await _check_all_done()
	await _check_chart_pages()
	Game.show_title()
	await get_tree().process_frame
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)


## 流れの 画面を 1 つ 開いて、押せる ように なるまで まつ
func _flow_open(what: String) -> Control:
	match what:
		"select":
			Game.show_episode_select()
		"guess":
			Game.start_episode("ep01", "guess")
		"enter":
			Game.start_episode("ep02", "enter", 0)
		"hop":
			Game.start_episode("ep02", "hop", 0)
		"exit":
			Game.start_episode("ep02", "exit", EpisodeDB.scene_count("ep02") - 1)
		"cards":
			var cf = load("res://src/ui/cards_found.gd").new()
			cf.setup("mouth", ["mushiba"])
			Game._set_screen(cf)
		"karte0", "karte1", "karte2", "karte3":
			Game.start_episode("ep02", "karte", 0)
			var k = await _ui_art_unlocked()
			k._go(int(what.substr(5)))
		"review":
			Game.review_karte("ep01")
		"zukan":
			Game.show_zukan()
		"consult":
			Game.start_episode("ep01", "consult")
	var scr := await _ui_art_unlocked()
	for i in 3:
		await get_tree().process_frame
	return scr


## かえた 画面：押せる ボタンに フォーカスが あり、見えて いる ボタン・パネルが 1280×720 の 中
func _flow_focus_fit(scr: Control, tag: String) -> void:
	var fo := get_viewport().gui_get_focus_owner()
	if not (scr is ZukanScreen):
		if _focused_button(scr) == null:
			_fail("flow look: %s で フォーカスが 押せる ボタンに ない（%s）" % [tag, _ctl_name(fo)])
	elif not (fo is BaseButton):
		_fail("flow look: %s で フォーカスが ボタンに ない" % tag)
	if scr.has_method("fits") and not scr.fits():
		var why = scr._panel.get_combined_minimum_size() if scr is SelectScreen else ""
		_fail("flow look: %s の 中身が 入りきらない %s" % [tag, why])
	var view := Rect2(Vector2.ZERO, Vector2(1280, 720)).grow(1.0)
	for c in scr.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not ctl.is_visible_in_tree() or ctl.name in ["Backdrop", "Room", "Veil", "Center"]:
			continue
		if ctl is BaseButton or ctl is PanelContainer:
			if scr is ZukanScreen and scr.scroll.is_ancestor_of(ctl):
				continue   # ずかんは スクロールの 中
			if not view.encloses(ctl.get_global_rect()):
				_fail("flow look: %s の %s が 画面の 外（%s）" % [tag, _ctl_name(ctl), ctl.get_global_rect()])
				return


## カルテえらび：えらんだ 行の しるし（こい 太い ふち・かげ・パネルへの くさび）は えらんだ 行に だけ。行を 変えると ついて いく。
## むずかしさと あつめた ほしは べつの ふだ（ほしは むずかしさの ふだに 入らない）
func _check_select_mark() -> void:
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.record_clear("ep01")
	Game.show_episode_select()
	var s = await _ui_art_unlocked()
	var ids: Array = []
	for id in s.rows.keys():
		if not s.rows[id].disabled:
			ids.append(id)
	for want in ids:
		s._select(want, false)
		for i in 2:
			await get_tree().process_frame
		for id in ids:
			var sb := (s.rows[id] as Button).get_theme_stylebox("normal")
			var marked: bool = sb is StyleBoxFlat and (sb as StyleBoxFlat).border_width_left >= s.CHOSEN_BORDER and (sb as StyleBoxFlat).shadow_size > 0 and (sb as StyleBoxFlat).border_color.is_equal_approx(T.INK)
			if marked != (id == want):
				_fail("flow look: カルテえらびで %s を えらんだのに %s の ふちと かげが %s" % [want, id, "ある" if marked else "ない"])
		var pr: Rect2 = s.pointer_rect()
		var row: Rect2 = s.rows[want].get_global_rect()
		var pr_g: Rect2 = s.pointer.get_global_transform() * pr
		if pr.size.x < 10.0 or absf(pr_g.get_center().y - row.get_center().y) > 1.0 or absf(pr_g.position.x - row.end.x) > 6.0 or absf(pr_g.end.x - s._panel.get_global_rect().position.x) > 8.0:
			_fail("flow look: カルテえらびの くさびが えらんだ 行 %s から パネルへ つながって いない（%s・行 %s）" % [want, pr_g, row])
		if s.diff_chip == null or s.stars_chip == null or s.diff_chip.get_parent() == s.stars_chip.get_parent() and s.diff_chip.get_parent() is HBoxContainer:
			_fail("flow look: むずかしさと ほしが 1 つの 行に ならんで いる")
		elif s.diff_chip.find_children("*", "Control", true, false).any(func(n): return n.name == "StarsArt" or n.get_signal_connection_list("draw").size() > 0 and n.name != "Dots"):
			_fail("flow look: むずかしさの ふだに ほしが ある")
		elif s.stars_chip.find_children("*", "Label", true, false).filter(func(l): return String(l.text).begins_with("あつめた ほし")).is_empty():
			_fail("flow look: ほしの ふだに「あつめた ほし」が ない")
		if s.diff_chip != null and s.stars_chip != null and s.diff_chip.get_global_rect().intersects(s.stars_chip.get_global_rect()):
			_fail("flow look: むずかしさと ほしの ふだが かさなる")
	# 本物の 入力：した で となりの 行へ → しるしも うつる
	s._select(ids[0], false)
	s.rows[ids[0]].grab_focus()
	await _tap("ui_down")
	await get_tree().process_frame
	if ids.size() > 1 and s.selected_id != ids[1]:
		_fail("flow look: カルテえらびで した を おしても えらんだ 行が かわらない（%s）" % s.selected_id)
	_info("select mark: chosen row border/shadow/pointer follow %s" % [ids])


## クイズ：ふだは 3 まい。絵は 1 つの クイズで 3 まい そろう ときだけ（まざると 絵の ある こたえに ひっぱられる）。
## 絵の ない ふだは 台紙も 大きな 字も なく、しるしと 大きめの 文。開いて 0.2 秒の 押しでは 答えに ならず、1 秒の あとは 答えになる。フォーカスは はじめから Ａ
func _check_quiz_look() -> void:
	var want := {"ep01": 3, "ep02": 3, "ep03": 3}   # 絵の ある えらびの 数（発注の 絵 quiz/quiz_<話>_<番号> が 3 話とも 3 まい そろった：2026-12-17）
	# 欠けた とき（ep03 で 見る）："gap" ＝ 発注の 絵が 1 まい 無い → ものしりカードの 絵 3 まいに かわる（発注の 絵と まぜない）。
	# "none" ＝ カードの 絵も 1 まい 無い → その クイズは ぜんぶ 絵なし
	for id in EpisodeDB.ids():
		SaveData.record_clear(id)
		for mode in (["", "gap", "none"] if id == "ep03" else [""]):
			var off: bool = mode == "none"
			if mode == "gap":
				T.art_off.assign(["quiz/quiz_ep03_1"])
			elif mode == "none":
				T.art_off.assign(["quiz/quiz_ep03_1", "cards/card_stomach_stage"])
			Game.start_episode(id, "karte", 0)
			var k = await _ui_art_unlocked()
			k._go(2)
			await get_tree().process_frame
			var tag := "%s%s" % [id, "（絵 1 まい なし）" if off else ("（発注の 絵 1 まい なし）" if mode == "gap" else "")]
			if k.quiz_buttons.size() != 3 or get_viewport().gui_get_focus_owner() != k.quiz_buttons[0]:
				_fail("flow look: %s クイズの ふだ 3 まい・Ａに フォーカスで ない" % tag)
				T.art_off.clear()
				continue
			var pics: int = k.quiz_pics.filter(func(p): return p != "").size()
			if pics != 0 and pics != 3:
				_fail("flow look: %s クイズの 絵が %d まい（絵と 絵なしが まざって いる）" % [tag, pics])
			var w: int = 0 if off else int(want.get(id, -1))
			if w >= 0 and pics != w:
				_fail("flow look: %s クイズの 絵が %d まい（%d まいの はず）" % [tag, pics, w])
			var ordered: int = k.quiz_pics.filter(func(p): return String(p).begins_with("quiz/")).size()
			if mode == "" and ordered != 3:
				_fail("flow look: %s クイズに 発注の 絵が %d まい（3 まいの はず）" % [tag, ordered])
			if mode == "gap" and ordered != 0:
				_fail("flow look: %s クイズに 発注の 絵が %d まい のこった（カードの 絵と まざる）" % [tag, ordered])
			for n in 3:
				var b: Button = k.quiz_buttons[n]
				var has_pic: bool = b.find_child("QuizPic", true, false) != null
				var has_plate: bool = b.find_child("Plate", true, false) != null
				if has_pic != (k.quiz_pics[n] != "") or has_plate != has_pic:
					_fail("flow look: %s クイズの ふだ %d の 絵と 台紙が ちがう" % [tag, n])
				if b.find_child("QuizLetter", true, false) != null:
					_fail("flow look: %s クイズの ふだ %d に 大きな 字（しるしと かさなる）" % [tag, n])
				if b.find_child("QuizMark", true, false) == null:
					_fail("flow look: %s クイズの ふだ %d に しるしが ない" % [tag, n])
				var tx: Label = b.find_child("QuizText", true, false)
				var fs: int = KarteScreen.QUIZ_TEXT if has_pic else KarteScreen.QUIZ_TEXT_ONLY
				if tx == null or tx.get_theme_font_size("font_size") != fs:
					_fail("flow look: %s クイズの ふだ %d の 文の 大きさが %d で ない" % [tag, n, fs])
				elif tx.get_line_count() > 3 or tx.get_global_rect().end.y > b.get_global_rect().end.y + 0.5:
					_fail("flow look: %s クイズの ふだ %d の 文が ふだから はみ出す" % [tag, n])
			# 0.2 秒で 押す：答えに ならない
			for i in 12:
				await get_tree().process_frame
			k.quiz_buttons[k.quiz_answer].pressed.emit()
			await get_tree().process_frame
			if k.step != 2:
				_fail("flow look: %s クイズが 0.2 秒の 押しで 答えに なった" % id)
				continue
			if k.quiz_buttons[0].modulate.a >= 0.99 and k.quiz_buttons[2].modulate.a >= 0.99:
				_fail("flow look: %s クイズの ふだが はじめから ぜんぶ 出て いる（押せない あいだが 見えない）" % id)
			# 1 秒 たった あと：答えになる
			for i in int(k.QUIZ_LOCK * 60.0) + 2:
				await get_tree().process_frame
			if k.locked():
				_fail("flow look: %s クイズが %.1f 秒 たっても 押せない" % [id, k.QUIZ_LOCK])
			_flow_focus_fit(k, "%s クイズ" % tag)
			T.art_off.clear()
			k.quiz_buttons[k.quiz_answer].pressed.emit()
			await get_tree().process_frame
			if k.step != 3:
				_fail("flow look: %s クイズが 1 秒の あとでも 答えに ならない" % id)
	T.art_off.clear()
	_info("quiz look: pictures all-or-none per quiz %s, %.1fs lock (0.2s press ignored)" % [want, KarteScreen.QUIZ_LOCK])


## たびの 画面・みちの ちず：船は 絵（ship_side／ship_three_quarter）。絵が 無ければ 前の コードの 船
func _check_journey_ship() -> void:
	for off in [false, true]:
		if off:
			T.art_off.assign(["ship_side", "ship_three_quarter"])
		for what in ["enter", "hop", "exit"]:
			for frac in [0.5, 1.0]:
				var scr: Control = await _flow_open(what)
				scr.freeze_at(frac)
				var fx: Control = scr._fx
				fx.set_meta("ui_drawn", [])
				fx.queue_redraw()
				await get_tree().process_frame
				await get_tree().process_frame
				var drawn: Array = fx.get_meta("ui_drawn", [])
				fx.remove_meta("ui_drawn")
				var ship: Array = drawn.filter(func(d): return d.has("tex") and (d["tex"] == JourneyScreen.ship_art("ship_side") or d["tex"] == JourneyScreen.ship_art("ship_three_quarter")) and d["tex"] != null)
				if off:
					if not drawn.filter(func(d): return d.has("tex")).is_empty():
						_fail("flow look: %s の 船の 絵が 無いのに 絵を 描いた" % what)
				elif ship.is_empty() or ship.size() != drawn.filter(func(d): return d.has("tex")).size():
					_fail("flow look: %s（%.0f ％）の 船が 絵で ない（%d）" % [what, frac * 100.0, ship.size()])
				else:
					var side: float = (ship[0]["rect"] as Rect2).size.x
					if side < 50.0 or side > 140.0:
						_fail("flow look: %s の 船の 絵の 大きさが へん（%.0f px）" % [what, side])
	T.art_off.clear()
	_info("journey ship: picture on enter/hop/exit; code ship without the picture")


## いまの さいごの カルテ（つぎが 無い）：ほしの 段の 主ボタン → 「ぜんぶ かいけつ」の 段（主ボタン「カルテえらびへ」）。読みかえしでは 出ない
func _check_all_done() -> void:
	var last: String = EpisodeDB.ids()[-1]
	for id in EpisodeDB.ids():
		SaveData.record_clear(id)
	for review in [false, true]:
		if review:
			Game.review_karte(last)
		else:
			Game.start_episode(last, "karte", 0)
		var k = await _ui_art_unlocked()
		k._go(3)
		k = await _ui_art_unlocked()
		var b := _focused_button(k)
		if b == null:
			_fail("flow look: ほしの 段で フォーカスが ない")
			continue
		b.pressed.emit()
		k = await _ui_art_unlocked()
		var want_done: bool = not review and EpisodeDB.next_id(last) == "" and not EpisodeDB.SEASON_COMPLETE
		if not review and want_done:
			if not (k is KarteScreen) or k.step != 4:
				_fail("flow look: さいごの カルテの あとに「ぜんぶ かいけつ」が 出ない")
				continue
			for i in 3:
				await get_tree().process_frame
			_flow_focus_fit(k, "ぜんぶ かいけつ")
			var fo := _focused_button(k)
			if fo == null or not String(fo.text).begins_with("カルテえらびへ"):
				_fail("flow look: 「ぜんぶ かいけつ」の 主ボタンが「カルテえらびへ」で ない")
			for e in EpisodeDB.EPISODES:
				if k.find_child("DoneCard_%s" % e["id"], true, false) == null:
					_fail("flow look: 「ぜんぶ かいけつ」に %s の 絵が ない" % e["id"])
		elif k is KarteScreen and k.step == 4:
			_fail("flow look: 読みかえしで「ぜんぶ かいけつ」が 出た")
	_info("all done: page after the last chart (not in review)")


## カルテえらびの 右の パネル：どの 話でも、いちばん ボタンの 多い 形（つづきから ＋ さいしょから ＋ クイズに もういちど）で 580 に 入る
func _check_select_fit_all() -> void:
	for id in EpisodeDB.ids():
		SaveData.reset()
		SaveData.set_setting("volume", 0.0)
		for e in EpisodeDB.ids():
			SaveData.record_clear(e)
		if EpisodeDB.scene_count(id) >= 2:
			SaveData.set_resume(id, 1, "")
		Game.show_episode_select()
		var s = await _ui_art_unlocked()
		s._select(id, true)
		for i in 3:
			await get_tree().process_frame
		if not s.fits():
			var parts: Array = s._right.get_children().map(func(c): return "%s %.0f" % [c.get_class(), c.get_combined_minimum_size().y])
			_fail("flow look: カルテえらびの %s（つづき・クイズ）が パネルに 入らない（%s：%s）" % [id, s._panel.get_combined_minimum_size(), ", ".join(PackedStringArray(parts))])


## たびの 画面・みちの ちず（1〜3 話の ぜんぶ）：船は 場所の 名前・ひとことの ふだより 上に 描く。
## とまった 船（freeze_at 1.0）は 場所の 名前の ふだに かからない、みちの ちずでは「つぎは ここ」の 点と ふだを ふさがない
func _check_journey_overlap() -> void:
	var n := 0
	for id in EpisodeDB.ids():
		var cases: Array = [["enter", 0], ["exit", EpisodeDB.scene_count(id) - 1]]
		for i in range(-1, EpisodeDB.scene_count(id) - 1):
			cases.append(["hop", i])
		for c in cases:
			Game.start_episode(id, c[0], c[1])
			var scr: Control = await _ui_art_unlocked()
			for k in 3:
				await get_tree().process_frame
			var tag := "%s %s:%d" % [id, c[0], c[1]]
			if not scr.has_method("freeze_at") or scr.get("_fx") == null:
				continue
			var fx: Control = scr._fx
			var chips: Array = []
			for nm in ["_place_chip", "_cap_chip", "_now_chip", "_next_chip"]:
				var ch = scr.get(nm)
				if ch != null:
					chips.append(ch)
					if (ch as Control).get_parent() == fx.get_parent() and (ch as Control).get_index() > fx.get_index():
						_fail("flow look: %s の 船が ふだ %s の 下に 描かれる" % [tag, nm])
			scr.freeze_at(1.0)
			fx.queue_redraw()
			await get_tree().process_frame
			await get_tree().process_frame
			var ship: Rect2 = scr.ship_rect
			if ship.size.x < 1.0:
				_fail("flow look: %s の 船の 箱が ない" % tag)
				continue
			var ship_g: Rect2 = fx.get_global_transform() * ship
			# 船の 絵の 外がわ（すきとおった ふち）は 1 辺の 1 わり ぐらい。その ぶん 内がわで くらべる
			var body := ship_g.grow(-ship_g.size.x * 0.1)
			var watch: Array = []
			if scr.get("_next_chip") != null:
				watch = [scr._next_chip]
				var np: Vector2 = fx.get_global_transform() * scr.next_point()
				if ship_g.has_point(np):
					_fail("flow look: %s の とまった 船が「つぎは ここ」の 点を ふさぐ（船 %s・点 %s）" % [tag, ship_g, np])
			elif scr.get("mode") == "enter":
				watch = [scr._place_chip]
			for ch in watch:
				if (ch as Control).visible and body.intersects((ch as Control).get_global_rect()):
					_fail("flow look: %s の とまった 船に ふだが かかる（船 %s・ふだ %s）" % [tag, body, (ch as Control).get_global_rect()])
			n += 1
	_info("journey overlap: ship above labels, clear of the next mark (%d screens)" % n)


# ---------------------------------------------------------------- HUD が 絵を 子どもに のこす（2 回目の 見なおし 2 波め・pack 3）
## 1. 1〜3 話の 場面ごとに 自動操縦：ピコの ふきだしが 船に かからない・クリアの「やったね！」が 見えて いる 船の 上・
##    しょくどうの おわりで 船も カメラも とびらの 手前（船が 見える）・のる ことばは よみだしだけ（ふきだしに 出さない）
## 2. 1〜3 話の 場面ごとに 何も おさない 子：8 びょうの HUD の おおう わりあい（ふきだし ぬき・こみ）
## 3. うつ 行（てきが まえに いる ときだけ 光る・うったら おわる）と、むき・すすむの 行が たたむ・小さく なる・まよったら ひらく
## 4. ミッションの わくが たたむ・数が かわると ひらいて ふくらむ・ポーズで ひらく
## 5. ハートが へった とき（ハートが ふくらむ・ふちが 赤い・ピコが 場面に 1 かいだけ）
## 6. hud_rects() に 見えて いる 部品が ぜんぶ ある（ポケット・よみだし・てびき・しらせ・ふきだし）、ふきだしの 大きさ
const HP_COVER_PANELS := 0.16   # 8 びょうの ふきだし ぬきの いちばん 上（はかった ときは 9.9〜15.0 ％。前は 12.5〜34 ％。下の _info）
const HP_COVER_TARGET := 0.23   # ふきだし こみの めあて（ふきだしが 1 行の とき。2 行 いじょうの 文は 文の 長さの せいなので しらせだけ）。
                                # はかった ときは 1 話の 口の 8 びょう 22.0 ％（ひらいた そうじゅうの てびき ＋ 1 行の ヒント「← → で むきを かえて、↑ で すすもう！」。
                                # てびきと 同じ ことを 言う ヒント：ことばの 仕事）。ほかは 9.7〜15.8 ％
const HP_COVER_ALL := 0.30      # ながい 文でも これまで（はかった ときは いちばん 大きい しょうちょうの はじめの ひとこと 28.8 ％。前は 31〜41 ％）
func _check_hud_leaves_picture() -> void:
	var scenes: Array = []
	for ep_id in ["ep01", "ep02", "ep03"]:
		if _only_ep != "" and _only_ep != ep_id:
			continue
		var ep := EpisodeDB.get_episode(ep_id)
		for i in ep["scenes"].size():
			var sid := String(EpisodeDB.scene_stage(ep, i)["id"])
			if _only_place != "" and _only_place != sid:
				continue
			scenes.append([ep_id, i])
	for sc in scenes:
		await _hp_pilot(sc[0], sc[1])
		await _hp_cover(sc[0], sc[1])
	if (_only_place == "" and _only_ep in ["", "ep01"]) or _only_place == "mouth":
		await _hp_fire_row(false)
		await _hp_fire_row(true)
	if (_only_place == "" and _only_ep in ["", "ep02"]) or _only_place == "stomach":
		await _hp_missions()
		await _hp_hearts()
	if (_only_place == "" and _only_ep in ["", "ep03"]) or _only_place == "intestine":
		await _hp_rects("ep03", 3)
	if (_only_place == "" and _only_ep in ["", "ep02"]) or _only_place == "esophagus":
		await _hp_rects("ep02", 1)
	for sc in scenes:
		await _hp_still(sc[0], sc[1], false)
	for sc in scenes:
		if [sc[0], sc[1]] in [["ep01", 0], ["ep03", 3]]:   # 1 話の 口・しょうちょうの はじめ（ながい ひとこと）を タッチでも
			await _hp_still(sc[0], sc[1], true)
	if (_only_place == "" and _only_ep in ["", "ep02"]) or _only_place == "stomach":
		await _hp_pool_hurt()


func _hp_start(ep_id: String, i: int, guide_seen := true, touch := false) -> Level:
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "on" if touch else "off")
	SaveData.data["steer_guide_seen"] = guide_seen
	if ep_id == "ep03":
		SaveData.data["tube_skills"] = ["slide"]
	seed(7)
	Game.start_episode(ep_id, "scene", i)
	var lvl: Level = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	_said.clear()
	return lvl


## HUD の 四角の 和が 画面の 何 ％ か（4 px の ます目で 数える。タッチの ボタンは 入れない）
func _hp_cover_of(rects: Dictionary, skip: Array) -> float:
	var view := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var w := int(view.size.x) / 4
	var h := int(view.size.y) / 4
	var grid := PackedByteArray()
	grid.resize(w * h)
	for k in rects:
		if k in skip or String(k).begins_with("sparkle"):
			continue
		var r: Rect2 = (rects[k] as Rect2).intersection(view)
		if not r.has_area():
			continue
		for y in range(int(r.position.y) / 4, mini(h, int(ceil(r.end.y / 4.0)))):
			for x in range(int(r.position.x) / 4, mini(w, int(ceil(r.end.x / 4.0)))):
				grid[y * w + x] = 1
	var n := 0
	for v in grid:
		n += v
	return float(n) / float(w * h)


## 1.
func _hp_pilot(ep_id: String, i: int) -> void:
	var lvl := await _hp_start(ep_id, i, not (ep_id == "ep01" and i == 0))
	var where := "hud pilot %s:%d %s" % [ep_id, i, lvl.stage_id]
	var hud = Game.hud
	var view := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var over := 0
	var t := 0.0
	var after := -1
	var ride_said := []
	while t < 60.0 and is_instance_valid(lvl) and lvl == Game.level:
		await get_tree().physics_frame
		if not is_instance_valid(lvl) or lvl != Game.level:
			break
		if lvl.finished:
			after += 1
			if after == 3:
				break
			continue
		Autopilot.drive(lvl, get_tree())
		t += get_physics_process_delta_time()
		_hp_lines_tick(hud)
		var ship: Rect2 = hud.ship_rect()
		var mr: Rect2 = hud.msg_rect()
		if ship.has_area() and mr.has_area() and mr.intersects(ship.grow(-10.0)):
			over += 1
			if over == 1:
				_info("%s: ふきだし %s が 船 %s に かかった（t=%.2f「%s」）" % [where, mr, ship, t, hud._msg_label.text.replace("\u2060", "")])
	if over > 0:
		_fail("%s: ピコの ふきだしが 船に かかった コマが %d" % [where, over])
	_hp_lines_report(where, hud)
	if lvl.peristalsis != null:
		for sd in _said:
			if String(sd[1]) == lvl.peristalsis.SLIP_SAY or String(sd[1]).begins_with("バリア"):
				ride_said.append(sd[1])
		if not ride_said.is_empty():
			_fail("%s: のる ことば %s が ピコの ふきだしに 出た（左上の よみだしだけ）" % [where, ride_said])
		# （前は：せまい ところが 光ったら よみだしに「せまい ところ クリア！」。いまは：バリアを とったら 船の 上に ふだ
		# 「バリア Nまい！」が バリアの かずだけ 出る。ふだは のりものが 描く：ピコの ふきだしには 出ない ＝ 上の しらべ）
		var pr = lvl.peristalsis
		_info("%s: 点 %d／%d・バリア %d まい・ふだ %d 回" % [where, pr.points, pr.points_max, pr.barriers, pr.placards])
		if pr.beads != null and (pr.barriers == 0 or pr.placards != pr.barriers):
			_fail("%s: 自動操縦が バリアを %d まい とって、ふだ「バリア Nまい！」が %d 回（同じ かず・1 まい いじょう）" % [where, pr.barriers, pr.placards])
	if not is_instance_valid(lvl) or not lvl.finished:
		_info("%s: 60 びょうで おわらない（クリアは 見ない）" % where)
		Game.unload_level()
		await get_tree().process_frame
		return
	var ship: Rect2 = hud.ship_rect()
	if not ship.has_area() or not view.encloses(ship):
		_fail("%s: クリアの とき 船が 画面に いない（%s）" % [where, ship])
	if lvl.peristalsis != null and not lvl.peristalsis._cardia.is_empty():
		var cp := float(lvl.peristalsis._cardia["prog"])
		var cam := get_viewport().get_camera_3d()
		var sp: float = lvl.path.progress_at(lvl.player.global_position) - cp
		var cpp: float = lvl.path.progress_at(cam.global_position) - cp
		_info("%s: おわりの 船 %.1f m・カメラ %.1f m（とびらから）" % [where, sp, cpp])
		if sp > -0.2 or cpp > -0.5:
			_fail("%s: しょくどうの おわりで 船（%.1f m）か カメラ（%.1f m）が とびらの まくの むこう（船が 見えない）" % [where, sp, cpp])
	var b: Control = hud.clear_banner()
	if lvl.is_pass():
		pass
	elif b == null:
		_fail("%s: クリアの 札が ない" % where)
	else:
		var br := Rect2(hud.get_global_rect().position + b.position, b.size)
		var above := br.end.y <= ship.position.y + 2.0 and br.position.x < ship.end.x and br.end.x > ship.position.x
		_info("%s: やったね %s 船 %s %s" % [where, br, ship, "うえ" if above else "うえ で ない"])
		if not above:
			_fail("%s: 「やったね！」%s が 船 %s の 上に ない" % [where, br, ship])
		if br.end.x > view.size.x - 200.0 and br.position.y < 200.0:
			_fail("%s: 「やったね！」が 右上 %s" % [where, br])
	Game.unload_level()
	await get_tree().process_frame


## 2.
func _hp_cover(ep_id: String, i: int) -> void:
	var lvl := await _hp_start(ep_id, i, not (ep_id == "ep01" and i == 0))
	var where := "hud cover %s:%d %s" % [ep_id, i, lvl.stage_id]
	var t := 0.0
	var out := []
	for at in [2.0, 8.0]:
		while t < at and is_instance_valid(lvl) and lvl == Game.level and not lvl.finished:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
		if not is_instance_valid(lvl) or lvl != Game.level or lvl.finished:
			break
		var rects: Dictionary = Game.hud.hud_rects()
		var panels := _hp_cover_of(rects, ["pico", "stick", "action", "dash"])
		var all := _hp_cover_of(rects, ["stick", "action", "dash"])
		var ship: Rect2 = Game.hud.ship_rect()
		out.append("%.0f s %.1f ％（ふきだし こみ %.1f ％）" % [at, panels * 100.0, all * 100.0])
		if _only_pack != "":
			for k in rects:
				_info("%s: %.0f びょう %s %s" % [where, at, k, rects[k]])
		for k in rects:
			if ship.has_area() and not String(k).begins_with("sparkle") and (rects[k] as Rect2).intersects(ship.grow(-10.0)):
				_fail("%s: %.0f びょうで HUD の %s %s が 船 %s に かかる" % [where, at, k, rects[k], ship])
		if at >= 8.0:
			if panels > HP_COVER_PANELS:
				_fail("%s: 8 びょうで HUD が 画面の %.1f ％（%.0f ％ まで）%s" % [where, panels * 100.0, HP_COVER_PANELS * 100.0, rects.keys()])
			# ふきだし こみ：20 ％ まで。2 行 いじょうの 文（データの ことば）が 出て いる ときは
			# 文の 長さの せいなので しらせだけ（ことばの 見なおしの 仕事）。それでも HP_COVER_ALL を こえたら 失敗
			var tx: String = Game.hud._msg_label.text.replace("\u2060", "") if Game.hud.is_busy() else ""
			if all > HP_COVER_ALL:
				_fail("%s: 8 びょうで HUD が ふきだし こみで 画面の %.1f ％（%.0f ％ まで）" % [where, all * 100.0, HP_COVER_ALL * 100.0])
			elif all > HP_COVER_TARGET:
				var nl: int = Game.hud.msg_lines(tx)
				if nl >= 2:
					_info("%s: 8 びょうで ふきだし こみ %.1f ％ ＞ %.0f ％：2 行 いじょうの 文（%d 行）「%s」（ことばを みじかく する 仕事）" % [where, all * 100.0, HP_COVER_TARGET * 100.0, nl, tx])
				else:
					_fail("%s: 8 びょうで HUD が ふきだし こみで 画面の %.1f ％（%.0f ％ まで。文「%s」）" % [where, all * 100.0, HP_COVER_TARGET * 100.0, tx])
	_info("%s: %s" % [where, "、".join(PackedStringArray(out))])
	Game.unload_level()
	await get_tree().process_frame


## 3. 1 話の 口（てびき あり）。↑ だけで てきが まえに くる → うつ 行が 光る。うつ → 光らない・行が たたむ。
##    ↑ の 行は ↑ を おすと みどり → たたむ。← で むきの 行も → 小さい しるし。「はさまっちゃった」で ひらく → また 小さく
func _hp_fire_row(touch: bool) -> void:
	var lvl := await _hp_start("ep01", 0, false, touch)
	var where := "hud fire row%s" % (" touch" if touch else "")
	var g = Game.hud.get_node_or_null("SteerGuide")
	if g == null:
		_fail("%s: そうじゅうの てびきが ない" % where)
		Game.unload_level()
		return
	if not g.fire or not g.texts().has(g.fire_text()):
		_fail("%s: てびきに うつ 行が ない（%s）" % [where, g.texts()])
	for tx in g.texts():
		for pr in EpisodeDB.text_problems(tx):
			_fail("%s: 文「%s」: %s" % [where, tx, pr])
	_check_texts(g, where)
	# まだ 何も して いない：3 行 ぜんぶ。光って いない（てきが まえに いない）
	await _sim_wait(0.3)
	if JSON.stringify(g.open_rows()) != JSON.stringify(["turn", "forward", "fire"]):
		_fail("%s: はじめの 行が %s" % [where, g.open_rows()])
	var lit_wrong := 0
	var lit_ok := 0
	var t := 0.0
	Input.action_press("move_up")
	while t < 15.0 and not lvl.finished:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var aim: bool = lvl._aim_now() != null
		if g.fire_lit and not aim:
			lit_wrong += 1
		if g.fire_lit and aim:
			lit_ok += 1
		if touch and g.fire_lit and Game.touch_controls.glow <= 0.0:
			lit_wrong += 1
		if lit_ok > 20 and t > g.ROW_FOLD + 0.3:
			break
	Input.action_release("move_up")
	_info("%s: ↑ だけ %.1f びょうで うつ 行が 光った（%d コマ、てきが いない のに %d）、行 %s" % [where, t, lit_ok, lit_wrong, g.open_rows()])
	if lit_ok == 0:
		_fail("%s: てきが まえに いても うつ 行が 光らない" % where)
	if lit_wrong > 0:
		_fail("%s: てきが まえに いない のに 光った（%d コマ）" % [where, lit_wrong])
	if g.open_rows().has("forward"):
		_fail("%s: ↑ を おしても すすむ 行が たたまない" % where)
	if not g.open_rows().has("turn"):
		_fail("%s: ← → を おして いない のに むきの 行が たたんだ" % where)
	# うつ
	Input.action_press("action")
	await _sim_wait(0.3)
	Input.action_release("action")
	if lvl.shots == 0 or not g.fired or g.fire_lit:
		_fail("%s: うっても うつ 行が おわらない（shots %d、fired %s、光 %s）" % [where, lvl.shots, g.fired, g.fire_lit])
	await _sim_wait(1.2)
	if g.open_rows().has("fire"):
		_fail("%s: うった あと うつ 行が たたまない" % where)
	if touch and Game.touch_controls.glow > 0.0:
		_fail("%s: うった あとも タッチの ボタンが 光る" % where)
	# むき
	await _hold(["move_left"], 0.2)
	await _sim_wait(1.2)
	if not g.is_mini() or not g.is_closing():
		_fail("%s: ぜんぶ やっても 小さく ならない（行 %s）" % [where, g.open_rows()])
	var mini_r: Rect2 = Game.hud.hud_rects().get("guide", Rect2())
	if mini_r.get_area() > 12000.0 or not mini_r.grow(0.5).encloses(g._panel.get_global_rect()):
		_fail("%s: 小さい しるしの 四角 %s（hud_rects %s）" % [where, g.get_global_rect(), mini_r])
	# まよった
	Game.say("はさまっちゃった！ ちょっと もどるね。", 2.0)
	await _sim_wait(0.2)
	if g.is_mini() or not g.open_rows().has("turn"):
		_fail("%s: 「はさまっちゃった」で てびきが ひらかない" % where)
	if not Game.hud.hud_rects().get("guide", Rect2()).grow(0.5).encloses(g._panel.get_global_rect()):
		_fail("%s: ひらいた てびきの 四角が hud_rects と ちがう" % where)
	await _sim_wait(g.REOPEN_SEC + 1.5)
	if not g.is_mini():
		_fail("%s: ひらいた てびきが また 小さく ならない" % where)
	_info("%s: 小さい しるし %s、まよって ひらいた %d かい" % [where, mini_r, g.reopens])
	Game.unload_level()
	await get_tree().process_frame


## 4. 2 話の い（胃）（ミッション 3 つ）
func _hp_missions() -> void:
	var lvl := await _hp_start("ep02", 2)
	var where := "hud missions"
	var hud = Game.hud
	if lvl.missions.size() < 2:
		_fail("%s: ミッションが %d つ（たたむ ところが 見えない）" % [where, lvl.missions.size()])
		Game.unload_level()
		return
	var p = lvl.player
	await _sim_wait(1.0, p)
	if hud.missions_folded():
		_fail("%s: 場面の はじめに もう たたんで いる" % where)
	var open_h: float = hud.hud_rects()["missions"].size.y
	await _sim_wait(hud.MISSION_OPEN_START + 6.0, p)
	if not hud.missions_folded():
		_fail("%s: しずかな ままでも たたまない" % where)
	var r: Rect2 = hud.hud_rects()["missions"]
	var shown := 0
	for row in hud._mission_box.get_children():
		if row.visible:
			shown += 1
	if shown != 1 or r.size.y >= open_h - 20.0 or r != hud._mission_panel.get_global_rect():
		_fail("%s: たたんだ わく %s（ひらいた 高さ %.0f）・見える 行 %d" % [where, r, open_h, shown])
	if hud._mission_lead != lvl.missions.find(lvl.current_target_mission()):
		_fail("%s: たたんだ 行が 矢印の ミッションで ない" % where)
	# 数が かわる
	var pops: int = hud.mission_pops
	var m: Mission = null
	for mm in lvl.missions:
		if not mm.done and not mm.is_reach() and mm.count > 1:
			m = mm
	if m == null:
		_fail("%s: 数の ある ミッションが ない" % where)
	else:
		m.add(1)
		await get_tree().process_frame
		await get_tree().process_frame
		var mi := lvl.missions.find(m)
		# かわった 行は 見える・ひかって ふくらむ。でも ぜんぶは ひらかない（ひろう たびに ぜんぶ ひらくと、あつめる 場面では
		# ずっと ひらいた ままに なる：3 話の しょうちょうの 自動操縦で 24 秒の うち 20 秒 ひらいて いた）
		var rows_now: Array = hud._mission_box.get_children().filter(func(k): return not k.is_queued_for_deletion())
		var seen: bool = mi < rows_now.size() and (rows_now[mi] as Control).visible
		if not seen or hud.mission_pops <= pops or hud.row_pop(mi) <= 0.5:
			_fail("%s: 数が かわっても その 行が 見えない・ひかって ふくらまない（見える %s、pops %d → %d、帯 %.2f）" % [where, seen, pops, hud.mission_pops, hud.row_pop(mi)])
		if not m.done and not hud.missions_folded():
			_fail("%s: 数が 1 つ かわった だけで ミッションが ぜんぶ ひらいた" % where)
		var open_rows := 0
		for row in rows_now:
			if (row as Control).visible:
				open_rows += 1
		if open_rows > 2:
			_fail("%s: 数が 1 つ かわった あと 見える 行が %d（矢印の 行と かわった 行の 2 つまで）" % [where, open_rows])
		for k in hud._row_pop:
			if k != mi:
				_fail("%s: かわって いない 行 %d も ひかった" % [where, k])
	await _sim_wait(hud.MISSION_OPEN_POP + 1.0, p)
	if not hud.missions_folded():
		_fail("%s: 数の あと また たたまない" % where)
	var shown2 := 0
	for row in hud._mission_box.get_children():
		if not row.is_queued_for_deletion() and row.visible:
			shown2 += 1
	if shown2 != 1:
		_fail("%s: 数が かわって %.0f 秒 たっても 見える 行が %d（矢印の 行だけに もどらない）" % [where, hud.MISSION_OPEN_POP + 1.0, shown2])
	# ながい 物語の ひとこと：はじめは ひらく、MISSION_OPEN_SAY 秒 たてば 文が 出て いても たたむ（画面を ずっと ふさがない）
	hud.say("ここは ためしの ながい ひとことだよ。ミッションの ことを はなして いるから、はじめは ミッションを ぜんぶ 見せるよ。", 20.0, 2.0)
	await get_tree().process_frame
	if hud.missions_folded():
		_fail("%s: 物語の ひとことで ミッションが ひらかない" % where)
	await _sim_wait(5.0, p)   # MISSION_OPEN_SAY（4 秒）＋ 1
	if not hud.is_busy():
		_fail("%s: ためしの ひとことが 5 びょうで きえた（しらべに ならない）" % where)
	elif not hud.missions_folded():
		_fail("%s: ながい ひとことの あいだ 5 びょう たっても ミッションが ひらいた まま" % where)
	# ポーズ
	Game.toggle_pause()
	await get_tree().process_frame
	if hud.missions_folded():
		_fail("%s: ポーズの あいだ ミッションが たたんだ まま" % where)
	var pm := Game.overlay_layer.get_node_or_null("PauseMenu")
	var card: Control = null
	if pm != null:
		for c in pm.get_children():
			if c is PanelContainer:
				card = c
	await get_tree().process_frame
	if card == null:
		_fail("%s: ポーズの カードが 見つからない" % where)
	elif hud._mission_panel.get_global_rect().intersects(card.get_global_rect()):
		_fail("%s: ポーズの あいだ ミッション %s が ポーズの カード %s の 下に かくれる" % [where, hud._mission_panel.get_global_rect(), card.get_global_rect()])
	elif not Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).encloses(hud._mission_panel.get_global_rect()):
		_fail("%s: ポーズの あいだ ミッション %s が 画面から はみ出す" % [where, hud._mission_panel.get_global_rect()])
	Game.toggle_pause()
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_equal_approx(hud._mission_panel.offset_left, hud.MISSION_LEFT):
		_fail("%s: ポーズの あと ミッションの わくが もとの 場所に もどらない（%.0f）" % [where, hud._mission_panel.offset_left])
	# ミッションが 1 つ おわった ときは ぜんぶ ひらく（のこりが 見える）
	await _sim_wait(3.0, p)
	var fin: Mission = null
	for mm in lvl.missions:
		if not mm.done and not mm.is_reach():
			fin = mm
	if fin == null:
		_fail("%s: おわらせる ミッションが ない（しらべに ならない）" % where)
	else:
		var was_folded: bool = hud.missions_folded()
		fin.add(fin.count - fin.current)
		await get_tree().process_frame
		await get_tree().process_frame
		if not fin.done or hud.missions_folded():
			_fail("%s: ミッションが 1 つ おわっても ぜんぶ ひらかない（おわった %s、まえは たたみ %s）" % [where, fin.done, was_folded])
	_info("%s: ひらいた 高さ %.0f → たたんだ %s、ふくらんだ 行 %d" % [where, open_h, r, hud.mission_pops])
	Game.unload_level()
	await get_tree().process_frame


## 5.
func _hp_hearts() -> void:
	var lvl := await _hp_start("ep02", 2)
	var where := "hud hearts"
	var hud = Game.hud
	var p = lvl.player
	await _sim_wait(3.0, p)
	var pops: int = hud.hurt_pops
	p.hurt(p.global_position + Vector3(1.5, 0, 0))
	await get_tree().process_frame
	if hud.hurt_pops != pops + 1 or hud.hurt_phase() < 0.0 or not hud.edge_on():
		_fail("%s: ハートが へっても ふくらまない・ふちが 赤く ならない" % where)
	# なくなった ハートの まぼろしは 白い 板の 下から はみ出さない（ふくらむ いちばん 大きい とき）
	var plate := Rect2()
	var hc := Vector2.ZERO
	var hi := 0
	for hp in hud.heart_parts():
		if hp.has("plate"):
			plate = hp["plate"]
		else:
			if hi == hud._hurt_i:
				hc = hp["center"]
			hi += 1
	var gmax: Rect2 = hud.ghost_rect(hc, 1.0 / 2.2)
	if plate.has_area() and gmax.end.y > plate.end.y + 1.0:
		_fail("%s: ハートの まぼろし %s が 白い 板 %s の 下から はみ出す" % [where, gmax, plate])
	await _sim_wait(1.5, p)
	if hud.edge_on() or hud.hurt_phase() >= 0.0:
		_fail("%s: ふちの 赤が きえない" % where)
	var said := []
	for sd in _said:
		if String(sd[1]).begins_with("いたっ！"):
			said.append(sd[1])
	if said.size() != 1:
		_fail("%s: ピコの ひとことが %d かい（1 かいの はず）%s" % [where, said.size(), said])
	for tx in [hud.HURT_SAY % "ピロリきん", hud.HURT_SAY_ANY]:
		for pr in EpisodeDB.text_problems(tx):
			_fail("%s: 文「%s」: %s" % [where, tx, pr])
	await _sim_wait(4.0, p)
	p.invulnerable = 0.0
	p.hurt(p.global_position + Vector3(1.5, 0, 0))
	await _sim_wait(2.0, p)
	var n := 0
	for sd in _said:
		if String(sd[1]).begins_with("いたっ！"):
			n += 1
	if n != 1:
		_fail("%s: 2 かいめの ハートでも ピコが 言った（%d かい）" % [where, n])
	_info("%s: ふくらんだ %d かい、ピコ %s" % [where, hud.hurt_pops, said])
	Game.unload_level()
	await get_tree().process_frame


## 6. 見えて いる HUD の 部品は どれも hud_rects() の どれかに 入る。ふきだしは 1 行なら ひくい
func _hp_rects(ep_id: String, i: int) -> void:
	var lvl := await _hp_start(ep_id, i, true)
	var where := "hud rects %s:%d" % [ep_id, i]
	var hud = Game.hud
	if ep_id == "ep03":
		lvl.player.inventory.append("nutrient")
		lvl.player.inventory.append("nutrient")
	Game.find_card(lvl.stage_id, "stage")
	await _sim_wait(0.5)
	hud.say("みじかい ひとこと", 3.0, 0.5)   # hold つき：はじめの ひとことの 上にも 出す
	await get_tree().process_frame
	var one: Rect2 = hud.msg_rect()
	if one.size.y > 112.0 or one.size.x > 520.0:
		_fail("%s: 1 行の ふきだしが %s（ひくく みじかい はず）" % [where, one])
	hud.say("これは とても ながい ひとことの ためしだよ。ふきだしの はばが いっぱいに なって 2 ぎょうに なるかな？", 3.0, 0.5)
	await get_tree().process_frame
	var two: Rect2 = hud.msg_rect()
	if two.size.y <= one.size.y + 20.0 or two.size.x > get_viewport().get_visible_rect().size.x - 2.0 * hud.MSG_EDGE + 1.0:   # ひろい はば（行を へらす）は 画面の はばまで
		_fail("%s: ながい ふきだしが %s" % [where, two])
	_check_layout(hud, where)
	var rects: Dictionary = hud.hud_rects()
	var view := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var miss := []
	for n in hud.get_children():
		if not (n is Control) or not n.visible or n.is_queued_for_deletion() or n.name in ["HurtEdge", "ClearSparkles"]:
			continue
		var r: Rect2 = (n as Control).get_global_rect()
		if not r.has_area() or r.encloses(view):
			continue
		var inside := false
		for k in rects:
			if (rects[k] as Rect2).grow(1.0).encloses(r):
				inside = true
		if not inside and n != hud.card_chip():
			miss.append("%s %s" % [n.name, r])
	if not miss.is_empty():
		_fail("%s: hud_rects に ない 部品 %s（%s）" % [where, miss, rects.keys()])
	if ep_id == "ep03" and not rects.has("pocket"):
		_fail("%s: ポケットが hud_rects に ない" % where)
	_info("%s: 1 行 %s・2 行 %s・部品 %s" % [where, one, two, rects.keys()])
	Game.unload_level()
	await get_tree().process_frame


## ふきだしの 行の 数：出て いる ふきだしは いちばん ひろい はばの 行（msg_lines）より 1 行まで 多い だけ
## （船を よける ために せまく して、5〜8 行の ほそい 柱に しない）
var _hp_lines_bad := 0
var _hp_over_t := 0.0     # ふきだしが ミッションの わくに かさなって いる 秒
var _hp_free_t := 0.0
var _hp_over_seen := 0
var _hp_over_bad := 0
var _hp_back_bad := 0
var _hp_focus_seen := 0
var _hp_lines_max := 0
var _hp_lines_note := ""
func _hp_lines_tick(hud) -> void:
	# ふきだしが ミッションの わくに かさなって いる あいだ、わくは 消える（ふきだしの 下から 行が はみ出さない）。はなれたら もどる。
	# クリアの おいわいが わくを 消して いる あいだは 見ない
	var dt := get_physics_process_delta_time()
	var mp: Control = hud._mission_panel
	# 見て ほしい てき（は（歯）の あなの 大きい むしばきん）が わくの 下に いて、わくを わざと 消して いる あいだ（hud.gd の
	# _focus_under_missions。はなれても FOCUS_HOLD 秒）は 見ない。前は この あいだを「もどらない」と 数え、乱数しだいで
	# 船が は（歯）の そばに 来た 走りだけ 落ちた（39 コマ）
	if float(hud.get("_focus_hold") if hud.get("_focus_hold") != null else 0.0) > 0.0:
		if mp.visible and mp.modulate.a < 0.9:
			_hp_focus_seen += 1
		_hp_over_t = 0.0
		_hp_free_t = 0.0
	elif mp.visible and hud._banner == null and not hud._party_waiting and not get_tree().paused:
		var mr0: Rect2 = hud.msg_rect()
		if mr0.has_area() and mr0.intersects(mp.get_global_rect()):
			_hp_over_t += dt
			_hp_free_t = 0.0
			_hp_over_seen += 1
			if _hp_over_t > 0.4 and mp.modulate.a > 0.1:
				_hp_over_bad += 1
		else:
			_hp_free_t += dt
			_hp_over_t = 0.0
			if _hp_free_t > 0.4 and mp.modulate.a < 0.9:
				_hp_back_bad += 1
	else:
		_hp_over_t = 0.0
		_hp_free_t = 0.0
	var live: int = hud.msg_live_lines()
	if live <= 0:
		return
	var tx: String = hud._msg_label.text
	var n0: int = hud.msg_lines(tx)
	_hp_lines_max = maxi(_hp_lines_max, live)
	if live > n0 + 1:
		_hp_lines_bad += 1
		if _hp_lines_note == "":
			_hp_lines_note = "%d 行（ひろい はばで %d 行）「%s」" % [live, n0, tx.replace("\u2060", "")]


func _hp_lines_report(where: String, _hud) -> void:
	if _hp_lines_bad > 0:
		_fail("%s: ふきだしが ほそく 背の 高い 柱に なった コマが %d（%s）" % [where, _hp_lines_bad, _hp_lines_note])
	if _hp_over_bad > 0:
		_fail("%s: ふきだしが ミッションの わくに かさなったのに わくが 消えない コマが %d（かさなった %d コマ）" % [where, _hp_over_bad, _hp_over_seen])
	if _hp_focus_seen > 0:
		_info("%s: 大きい てきの ために わくを 消して いた コマ %d" % [where, _hp_focus_seen])
	if _hp_back_bad > 0:
		_fail("%s: ふきだしが はなれても ミッションの わくが もどらない コマが %d" % [where, _hp_back_bad])
	if _hp_over_seen > 0:
		_info("%s: ふきだしが ミッションの わくに かさなった コマ %d（わくは 消えて いた）" % [where, _hp_over_seen])
	_hp_over_t = 0.0
	_hp_free_t = 0.0
	_hp_over_seen = 0
	_hp_over_bad = 0
	_hp_back_bad = 0
	_hp_focus_seen = 0
	_hp_lines_bad = 0
	_hp_lines_max = 0
	_hp_lines_note = ""


## 7. 場面の はじめ、何も おさない（船は スタートに いる）。キーボードと タッチ。12 びょう、ふきだしが 船に かからない・行が ふえすぎない
func _hp_still(ep_id: String, i: int, touch: bool) -> void:
	var lvl := await _hp_start(ep_id, i, not (ep_id == "ep01" and i == 0), touch)
	var where := "hud still %s:%d %s%s" % [ep_id, i, lvl.stage_id, " touch" if touch else ""]
	var hud = Game.hud
	var over := 0
	var t := 0.0
	var seen := 0
	while t < 12.0 and is_instance_valid(lvl) and lvl == Game.level and not lvl.finished:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		_hp_lines_tick(hud)
		var ship: Rect2 = hud.ship_rect()
		var mr: Rect2 = hud.msg_rect()
		if mr.has_area():
			seen += 1
		if ship.has_area() and mr.has_area() and mr.intersects(ship.grow(-10.0)):
			over += 1
			if over == 1:
				_info("%s: ふきだし %s が 船 %s に かかった（t=%.2f「%s」）" % [where, mr, ship, t, hud._msg_label.text.replace("\u2060", "")])
	if over > 0:
		_fail("%s: ピコの ふきだしが 船に かかった コマが %d" % [where, over])
	_info("%s: ふきだしの 出た コマ %d、いちばん 多い 行 %d" % [where, seen, _hp_lines_max])
	_hp_lines_report(where, hud)
	Game.unload_level()
	await get_tree().process_frame


## 8. い（胃）の いえきの いけで ハートが へる：しらせ「いえきだ！…」は「いたっ！」に かわらない（にげかたが 消えない）。
##    いけの 中に いる あいだ「いたっ！」は 言わない。あとで てきに ぶつかった ときは 1 回 言う
func _hp_pool_hurt() -> void:
	var lvl := await _hp_start("ep02", 2)
	var where := "hud pool hurt"
	var hud = Game.hud
	var p = lvl.player
	var pool: Node3D = null
	for n in get_tree().get_nodes_in_group("hazard") + lvl.find_children("*", "Area3D", true, false):
		if n is HazardPool:
			pool = n
			break
	if pool == null:
		_fail("%s: いえきの いけが ない" % where)
		Game.unload_level()
		return
	await _sim_wait(7.0, p)   # はじめの ひとこと（hold）の あと
	var hearts: int = p.hearts
	var start: Vector3 = p.global_position
	var t := 0.0
	var lost_at := -1.0
	var replaced := 0
	var hurt_in_pool := 0
	var warned_at := -1.0
	while t < 4.0:
		p.global_position = Vector3(pool.global_position.x, p.global_position.y, pool.global_position.z)
		p.velocity = Vector3.ZERO
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var tx: String = hud._msg_label.text.replace("\u2060", "") if hud.is_busy() else ""
		if tx == HazardPool.WARN_TEXT and warned_at < 0.0:
			warned_at = t
		if lost_at < 0.0 and p.hearts < hearts:
			lost_at = t
		if tx.begins_with("いたっ！"):
			hurt_in_pool += 1
		# しらせが 出て から 2.5 びょう（しらせの 時間）の あいだは しらせの まま
		if warned_at >= 0.0 and t < warned_at + 2.4 and tx != HazardPool.WARN_TEXT:
			replaced += 1
	if lost_at < 0.0:
		_fail("%s: いけに 4 びょう いても ハートが へらない（しらべに ならない）" % where)
	if replaced > 0:
		_fail("%s: いけの しらせが ほかの 文に かわった コマが %d" % [where, replaced])
	if hurt_in_pool > 0:
		_fail("%s: いけの 中で「いたっ！」が 出た（%d コマ）" % [where, hurt_in_pool])
	# いけを 出る → てきに ぶつかる：こんどは 言う
	p.global_position = start
	await _sim_wait(4.0, p)
	p.invulnerable = 0.0
	p.hurt(p.global_position + Vector3(1.5, 0, 0))
	await _sim_wait(1.5, p)
	var n := 0
	for sd in _said:
		if String(sd[1]).begins_with("いたっ！"):
			n += 1
	if n != 1:
		_fail("%s: いけの あとの てきで「いたっ！」が %d かい（1 かいの はず）" % [where, n])
	_info("%s: しらせ %.2f s、ハート %.2f s、いたっ！ %d かい" % [where, warned_at, lost_at, n])
	Game.unload_level()
	await get_tree().process_frame


# ------------------------------------------------------------------ カルテの さいごの ページ（3 回目の 見なおし、パック 6）
## ほしの 段・「ぜんぶ かいけつ」の 段・カルテえらびの 右の パネル・ポップアップの うしろの 幕。
## - ほしの 段（どの 話も：せいかいで ほし 3 つ／はずれで ハートも へった いちばん 長い 表／読みかえし）と「ぜんぶ かいけつ」：
##   おいわいの かざり（result_banner）は 絵が あれば 出て、無くても 箱は 1 px も 動かない。かざりは ファイルより 大きく 描かず、
##   見出しの 字の 上は すきとおった ところ（絵の アルファ）、ボタンにも 紙の 外にも かからない。
##   ほしが いちばん 大きい もの。はなまるは カルテの ページ（パネル）の 右上の かどに 先生が 押す ように（かたむけた かどまで ページの 中）、字・かざり・ボタンに かからない。
##   段の 中に 大きな あき（CHART_BAND_MAX）が ない。フォーカスは 押せる ボタン、時間では 進まない、1280×720 に 入る
## - カルテえらび：ボタンが 1 つ・2 つ・3 つの どれでも、右の パネルの 中に 大きな あきが ない。主ボタンの 場所は
##   ボタンが 1 つの ときは どの 話でも 同じ、つづきからの ときも どの 話でも 同じ
## - ポップアップ（みつけた カード・ずかんの カード・ずかんの カルテ・ポーズ・タイトルの かくにん）の 幕は T.popup_dim()：
##   かけ算で くらく する 同じ 色（色を まぜる 幕は へやを 茶色く にごらせた）
const CHART_BAND_MAX := 60.0
func _check_chart_pages() -> void:
	_info("=== chart pages ===")
	var shown := 0
	for id in EpisodeDB.ids():
		for case in ["right", "wrong_hurt", "review"]:
			var boxes := []
			for off in [false, true]:
				if off:
					T.art_off.assign(["result_banner"])
				var k = await _chart_stars_open(id, case)
				T.art_off.clear()
				var tag := "%s %s%s" % [id, case, "（かざり なし）" if off else ""]
				boxes.append(_chart_boxes(k))
				shown += await _chart_page_checks(k, tag, off, "StarsHead")
				# 時間では 進まない（10 秒ぶん まっても 段も 画面も 同じ）
				if not off:
					for i in 600:
						await get_tree().process_frame
					if Game.screen() != k or k.step != 3:
						_fail("chart pages: %s ほしの 段が 時間で 進んだ" % tag)
			if str(boxes[0]) != str(boxes[1]):
				_fail("chart pages: %s %s の 箱が かざりで 動いた（%s → %s）" % [id, case, boxes[1], boxes[0]])
	# ぜんぶ かいけつ（いまの さいごの カルテ）
	var last: String = EpisodeDB.ids()[-1]
	if not EpisodeDB.SEASON_COMPLETE:
		var boxes := []
		for off in [false, true]:
			if off:
				T.art_off.assign(["result_banner"])
			var k = await _chart_stars_open(last, "right")
			k._go(4)
			k = await _ui_art_unlocked()
			for i in 3:
				await get_tree().process_frame
			T.art_off.clear()
			boxes.append(_chart_boxes(k))
			shown += await _chart_page_checks(k, "ぜんぶ かいけつ%s" % ("（かざり なし）" if off else ""), off, "AllDoneHead")
		if str(boxes[0]) != str(boxes[1]):
			_fail("chart pages: ぜんぶ かいけつ の 箱が かざりで 動いた（%s → %s）" % [boxes[1], boxes[0]])
	# かいけつの 段（段 0）には かざりを 出さない
	var k0 = await _chart_stars_open("ep01", "right", 0)
	if k0.find_child("BannerArt", true, false) != null:
		_fail("chart pages: かいけつの 段に かざりが 出た（リボンと 全身が ある 段には 出さない）")
	await _check_select_band()
	await _check_popup_dim()
	_info("chart pages: banner shown on %d pages, same boxes without it" % shown)
	Game.show_title()
	await get_tree().process_frame
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)


## ほしの 段を 開く（case：right ＝ ぜんぶ とった、wrong_hurt ＝ クイズ はずれ・ハートが へった 場面 あり、review ＝ 読みかえし）。
## to_step を 3 いがいに すると その 段で 止める
func _chart_stars_open(id: String, case: String, to_step := 3) -> Control:
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	for e in EpisodeDB.ids():
		if e != id:
			SaveData.record_clear(e)
	var hs := SaveData.heart_scenes(id)
	for i in hs.size():
		SaveData.record_scene(id, hs[i], not (case == "wrong_hurt" and i == mini(1, hs.size() - 1)))
	if case == "review":
		SaveData.record_clear(id)
		SaveData.record_quiz(id, true)
		Game.review_karte(id)
	else:
		Game.start_episode(id, "karte", 0)
	var k = await _ui_art_unlocked()
	if to_step == 3:
		k._go(2)
		k = await _ui_art_unlocked()
		var pick: int = k.quiz_answer if case != "wrong_hurt" else (k.quiz_answer + 1) % k.quiz_buttons.size()
		k.quiz_buttons[pick].pressed.emit()
		k = await _ui_art_unlocked()
	for i in 45:   # はなまるの ぽんと 押す 動きが おわる まで
		await get_tree().process_frame
	return k


## くらべる 箱：パネルの 中身の 大きさ・段の 行と ボタンの 四角
func _chart_boxes(k: Control) -> Array:
	var out: Array = [k.panel.get_combined_minimum_size()]
	for c in k._vb.find_children("*", "Control", true, false):
		var ctl := c as Control
		if ctl.is_visible_in_tree() and (ctl is Label or ctl is BaseButton or ctl is PanelContainer) and ctl.name != "BannerArt":
			out.append([ctl.get_class(), ctl.get_global_rect()])
	return out


## 1 つの 段の しらべ（かざり・はなまる・ほしの 大きさ・あき・フォーカス・画面に 入る）。かざりを 出したら 1 を 返す
func _chart_page_checks(k: Control, tag: String, off: bool, head_name: String) -> int:
	_flow_focus_fit(k, "chart " + tag)
	if not k.fits():
		_fail("chart pages: %s が パネルに 入らない（%s）" % [tag, k.panel.get_combined_minimum_size()])
	var head: Label = k.find_child(head_name, true, false)
	if head == null:
		_fail("chart pages: %s に 見出し %s が ない" % [tag, head_name])
		return 0
	var ban: TextureRect = k.find_child("BannerArt", true, false)
	var n := 0
	if off and ban != null:
		_fail("chart pages: %s かざりの 絵が 無いのに 出て いる" % tag)
	elif not off:
		if ban == null:
			_fail("chart pages: %s に かざり（result_banner）が ない" % tag)
		else:
			n = 1
			_ui_art_sizes(k)
			var br := ban.get_global_rect()
			if not k.panel.get_global_rect().grow(-4.0).encloses(br):
				_fail("chart pages: %s かざりが カードの 外（%s）" % [tag, br])
			for b in k.find_children("*", "BaseButton", true, false):
				if (b as Control).is_visible_in_tree() and (b as Control).get_global_rect().intersects(br):
					_fail("chart pages: %s かざりが ボタン「%s」に かかる" % [tag, (b as Button).text])
			var hit := _banner_ink_on_text(ban, head)
			if hit > 0.0:
				_fail("chart pages: %s かざりの 絵が 見出しの 字に かかる（アルファ %.2f）" % [tag, hit])
			# 見出しの 上の 小さい 行（ぜんぶ かいけつ の「いまの カルテは」）にも かからない
			var lead: Label = k.find_child("AllDoneLead", true, false)
			if lead != null and lead.is_visible_in_tree():
				var hit2 := _banner_ink_on_text(ban, lead)
				if hit2 > 0.0:
					_fail("chart pages: %s かざりの 絵が 上の 行「%s」に かかる（アルファ %.2f）" % [tag, lead.text, hit2])
	if head_name == "StarsHead":
		_chart_stars_checks(k, tag)
	# 段の 中の いちばん 大きな あき（見える 行の あいだ。かざりの 上の あきは のぞく）
	var ys: Array = []
	for c in k._vb.get_children():
		var ctl := c as Control
		if ctl.is_visible_in_tree() and ctl.get_class() != "Control":   # あき（ただの Control）と かざりの 上の あきは 数えない
			ys.append(ctl.get_global_rect())
	for i in range(1, ys.size()):
		var gap: float = (ys[i] as Rect2).position.y - (ys[i - 1] as Rect2).end.y
		if gap > CHART_BAND_MAX:
			_fail("chart pages: %s に %.0f px の あき（%.0f px まで）" % [tag, gap, CHART_BAND_MAX])
	return n


## ほしの 段：ほしが いちばん 大きい・はなまるは ほしの 紙の 中で 字に かからない
func _chart_stars_checks(k: Control, tag: String) -> void:
	var sheet: Control = k.find_child("StarsSheet", true, false)
	var stars: Control = k.find_child("StarsArt", true, false)
	if sheet == null or stars == null:
		_fail("chart pages: %s に ほしの 紙か ほしの 絵が ない" % tag)
		return
	var side: float = k.STARS_R * T.STAR_ART
	for l in k.find_children("*", "Label", true, false):
		if (l as Label).is_visible_in_tree() and (l as Label).get_theme_font_size("font_size") * 2.0 > side:
			_fail("chart pages: %s ほし（%.0f px）より 大きい 字が ある（%s）" % [tag, side, (l as Label).text.left(10)])
	var st: TextureRect = k.find_child("KanseiArt", true, false)
	if SaveData.star_flags(k.ep["id"])[0] and st == null:
		_fail("chart pages: %s はなまるが ない" % tag)
	if st == null:
		return
	if side < st.size.x * 1.1:
		_fail("chart pages: %s はなまる（%.0f）が ほし（%.0f）より 目立つ" % [tag, st.size.x, side])
	# はなまるは カルテの ページ（パネル）の 中：かたむけた かどまで、ページの ふちの 内がわ
	var xf := st.get_global_transform()
	var pts := [xf * Vector2.ZERO, xf * Vector2(st.size.x, 0), xf * st.size, xf * Vector2(0, st.size.y)]
	var bb := Rect2(pts[0], Vector2.ZERO)
	var page: Rect2 = k.panel.get_global_rect().grow(-8.0)
	for p in pts:
		bb = bb.expand(p)
		if not page.has_point(p):
			_fail("chart pages: %s はなまるの かど %s が ページ %s の 外" % [tag, p, page])
			break
	_ui_art_clear(bb, k.panel, "chart %s はなまる" % tag)
	var ban: TextureRect = k.find_child("BannerArt", true, false)
	if ban != null and ban.get_global_rect().intersects(bb):
		_fail("chart pages: %s はなまるが かざりに かさなる" % tag)
	for b in k.find_children("*", "BaseButton", true, false):
		if (b as Control).is_visible_in_tree() and (b as Control).get_global_rect().intersects(bb):
			_fail("chart pages: %s はなまるが ボタンに かかる" % tag)


## かざりの 絵の、見出しの 字（1 行目。2 行目は べつに）の 四角の 中の いちばん こい アルファ（0 ＝ かからない）
func _banner_ink_on_text(ban: TextureRect, head: Label) -> float:
	var img := ban.texture.get_image()
	if img.is_compressed():
		img.decompress()
	var br := ban.get_global_rect()
	var font := head.get_theme_font("font")
	var fs := head.get_theme_font_size("font_size")
	var lines := head.text.split("\n")
	var lh := head.size.y / maxf(lines.size(), 1)
	var worst := 0.0
	for i in lines.size():
		var w := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var asc := font.get_ascent(fs)
		var top := head.get_global_rect().position.y + lh * i + (lh - font.get_height(fs)) * 0.5
		# 字の 四角：字の はば × アセントの 上 8 ％ から ベースラインまで（かなの 高さ）
		var tr := Rect2(head.get_global_rect().position.x + (head.size.x - w) * 0.5, top + asc * 0.08, w, asc * 0.92)
		var cut := tr.intersection(br)
		if not cut.has_area():
			continue
		var sx := img.get_width() / br.size.x
		var sy := img.get_height() / br.size.y
		for y in range(int((cut.position.y - br.position.y) * sy), int((cut.end.y - br.position.y) * sy), 2):
			for x in range(int((cut.position.x - br.position.x) * sx), int((cut.end.x - br.position.x) * sx), 2):
				worst = maxf(worst, img.get_pixel(clampi(x, 0, img.get_width() - 1), clampi(y, 0, img.get_height() - 1)).a)
	return worst


## カルテえらびの 右の パネル：ボタンが 1 つ（はじめて・2 話）・2 つ（つづき）・3 つ（つづき ＋ クイズ）の どれでも
## 見える 部品の あいだに CHART_BAND_MAX より 大きな あきが ない。主ボタンの 場所は ボタンが 1 つの ときは どの 話でも 同じ、
## つづきからの ときも 同じ。どれも フォーカスが 主ボタンで、パネルに 入る
func _check_select_band() -> void:
	var main_at := {}
	var cases := [["new", "ep01"], ["open", "ep02"], ["open", "ep03"], ["resume", "ep02"], ["resume", "ep03"], ["resume_quiz", "ep02"]]
	for c in cases:
		SaveData.reset()
		SaveData.set_setting("volume", 0.0)
		var id: String = c[1]
		for e in EpisodeDB.ids():
			if e == id:
				break
			SaveData.record_clear(e)
		if c[0] == "resume_quiz":
			SaveData.record_clear(id)   # クイズの ほしは まだ：「クイズに もういちど」も 出る
		if c[0].begins_with("resume"):
			SaveData.set_resume(id, 1, "")
		Game.show_episode_select()
		var s = await _ui_art_unlocked()
		s._select(id, true)
		s = await _ui_art_unlocked()
		for i in 4:
			await get_tree().process_frame
		var tag := "カルテえらび %s %s" % c
		_flow_focus_fit(s, tag)
		var want_btns: int = {"new": 1, "open": 1, "resume": 2, "resume_quiz": 3}[c[0]]
		var btns: Array = s._right.find_children("*", "Button", true, false)
		if btns.size() != want_btns:
			_fail("chart pages: %s の ボタンが %d こ（%d この はず）" % [tag, btns.size(), want_btns])
		var key: String = "resume" if s.main_is_resume else "start"
		var mr: Rect2 = s.main_btn.get_global_rect()
		if main_at.has(key) and not (main_at[key] as Rect2).is_equal_approx(mr):
			_fail("chart pages: %s の 主ボタンが 動いた（%s → %s）" % [tag, main_at[key], mr])
		main_at[key] = mr
		var parts: Array = []
		var body: Control = s._right.find_child("PatientBody", true, false)
		for ch in s._right.get_children():
			var ctl := ch as Control
			if ctl.is_visible_in_tree() and ctl.get_combined_minimum_size().y > 0.0:
				if body != null and ctl.is_ancestor_of(body):
					# 上の 行は 箱で なく 見える もので はかる：字の 列 ＋ 全身の 絵の 描かれた ところ（すきとおった よはくを 入れない）
					var seen := _chart_drawn_rect(body)
					for c2 in ctl.get_children():
						if c2 is VBoxContainer:
							# 字の 列の 箱は 行の 高さ いっぱい：中の 字と ふだ だけ
							for c3 in (c2 as Control).get_children():
								if (c3 as Control).is_visible_in_tree():
									seen = seen.merge((c3 as Control).get_global_rect())
					parts.append(seen)
				else:
					parts.append(ctl.get_global_rect())
		var inner: Rect2 = s._panel.get_global_rect().grow(-12.0)
		parts.push_front(Rect2(inner.position, Vector2(inner.size.x, 0)))
		parts.append(Rect2(Vector2(inner.position.x, inner.end.y), Vector2(inner.size.x, 0)))
		for i in range(1, parts.size()):
			var gap: float = (parts[i] as Rect2).position.y - (parts[i - 1] as Rect2).end.y
			if gap > CHART_BAND_MAX:
				_fail("chart pages: %s の 右の パネルに %.0f px の あき（%.0f px まで）" % [tag, gap, CHART_BAND_MAX])


## ポップアップの うしろの 幕：どれも T.popup_dim()（かけ算・同じ 色・くらすぎない）
func _check_popup_dim() -> void:
	var seen := []
	# みつけた ものしりカード
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	var cf = load("res://src/ui/cards_found.gd").new()
	cf.setup("mouth", ["mushiba"])
	Game._set_screen(cf)
	cf = await _ui_art_unlocked()
	cf.open(0)
	for i in 10:
		await get_tree().process_frame
	seen.append(["みつけた カード", cf.popup])
	_popup_dim_ok(seen[-1])
	cf.popup.close()
	for i in 20:
		await get_tree().process_frame
	# ずかんの カードと カルテ
	for e in EpisodeDB.ids():
		SaveData.record_clear(e)
		SaveData.mark_card(e, "karte")
	SaveData.mark_card("mouth", "mushiba")
	Game.show_zukan()
	var zk = await _ui_art_unlocked()
	zk._open(StageDB.get_stage("mouth")["cards"]["mushiba"], "mushiba", "mouth")
	for i in 10:
		await get_tree().process_frame
	_popup_dim_ok(["ずかんの カード", zk.popup])
	zk.popup.close()
	for i in 20:
		await get_tree().process_frame
	zk.karte_buttons["ep02"].pressed.emit()
	for i in 10:
		await get_tree().process_frame
	_popup_dim_ok(["ずかんの カルテ", zk.popup])
	zk.popup.close()
	for i in 20:
		await get_tree().process_frame
	# タイトルの かくにん（はじめから）
	Game.show_title()
	var tt = await _ui_art_unlocked()
	tt._confirm_reset()
	await get_tree().process_frame
	_popup_dim_ok(["タイトルの かくにん", tt.reset_dialog])
	tt.reset_dialog.queue_free()
	await get_tree().process_frame
	# ポーズ
	Game.start_stage("mouth")
	var lvl = Game.level
	var waited := 0
	while not lvl.started and waited < 900:
		await get_tree().process_frame
		waited += 1
	Game.toggle_pause()
	await get_tree().process_frame
	_popup_dim_ok(["ポーズ", Game.overlay_layer.get_node_or_null("PauseMenu")])
	Game.toggle_pause()
	await get_tree().process_frame
	Game.unload_level()
	await get_tree().process_frame


func _popup_dim_ok(c: Array) -> void:
	var root: Node = c[1]
	if root == null:
		_fail("chart pages: %s が 開かない" % c[0])
		return
	var dims: Array = root.find_children("*", "ColorRect", true, false).filter(func(r): return (r as Control).get_global_rect().size.x >= 1279.0)
	if dims.size() != 1:
		_fail("chart pages: %s の 幕が %d まい" % [c[0], dims.size()])
		return
	var d := dims[0] as ColorRect
	var mat := d.material as CanvasItemMaterial
	if mat == null or mat.blend_mode != CanvasItemMaterial.BLEND_MODE_MUL or not d.color.is_equal_approx(T.POPUP_DIM):
		_fail("chart pages: %s の 幕が T.popup_dim() で ない（色を まぜる 幕は へやを 茶色く にごらせる：%s）" % [c[0], d.color])
	elif minf(minf(d.color.r, d.color.g), d.color.b) < 0.55:
		_fail("chart pages: %s の 幕が くらすぎる（%s）" % [c[0], d.color])
	if maxf(maxf(d.color.r, d.color.g), d.color.b) - minf(minf(d.color.r, d.color.g), d.color.b) > 0.04:
		_fail("chart pages: %s の 幕に 色が ついて いる（%s。かけ算の 色が 灰色で ないと へやの 色あいが 変わる）" % [c[0], d.color])


## 絵（TextureRect）の 中で 本当に 描かれて いる ところ（アルファが ある 四角）の 画面の 四角。絵で ない ノードは 箱の まま
func _chart_drawn_rect(n: Control) -> Rect2:
	var r := n.get_global_rect()
	var tr := n as TextureRect
	if tr == null or tr.texture == null:
		return r
	var img: Image
	if tr.texture is AtlasTexture:
		var at := tr.texture as AtlasTexture
		img = at.atlas.get_image().get_region(Rect2i(at.region))
	else:
		img = tr.texture.get_image()
	if img == null:
		return r
	var ts := Vector2(img.get_size())
	var k := minf(r.size.x / ts.x, r.size.y / ts.y)
	var origin := r.position + (r.size - ts * k) * 0.5
	var used := T.ink_rect(img)   # 見える ところ（ほとんど 見えない もやは 入れない）
	return Rect2(origin + used.position * k, used.size * k)



# ---------------------------------------------------------------- 見なおし 2 の パック 7（1 話は むしばの は（歯）で おわる）
## 1 つの 入口（--stage=mouth と ぜんぶの とき）
func _check_tooth_pack() -> void:
	if _only_place != "" and _only_place != "mouth":
		return
	await _check_tooth_big()
	await _check_tooth_variants()
	await _check_tooth_hole()
	await _check_tooth_lead_once()
	await _check_tooth_upshot_clear()
	await _check_tooth_frame()
	await _check_tooth_close()


## 1 話の 口の 大きい むしばきん（stage_db.gd の "big_enemies"・enemy.gd の "peek"）：むしばの あな（CavityTooth）の 中に いる・
## ほかが いる あいだは まつ（うてない・矢印も ささない）・さいごに 出る・1 回めで もぐって もどる・2 回めで やっつけ・
## それまで ゴールは ひらかず、ゴールに ふれても おわらない
func _check_tooth_big() -> void:
	var lvl := await _fm_start_ep01(1000)
	var where := "tooth big"
	var big: Enemy = null
	var small: Array = []
	for e in get_tree().get_nodes_in_group("enemy"):
		if not lvl.is_ancestor_of(e):
			continue
		if e.big:
			big = e
		else:
			small.append(e)
	var cav := lvl.env.find_child("CavityTooth", true, false) as MeshInstance3D
	if big == null or cav == null:
		_fail("%s: 大きい むしばきん %s・むしばの は（CavityTooth）%s" % [where, big != null, cav != null])
		Game.unload_level()
		await get_tree().process_frame
		return
	# あなの 中：大きい むしばきんの すみかが むしばの はの 形の はこの 中（ふちから 0.5 m まで）
	var box: AABB = cav.global_transform * cav.get_aabb()
	var in_hole := box.grow(0.5).has_point(big.home)
	var got := "%s: hp %d・あなの 中 %s・はじめ まつ %s・ねらえる %s" % [where, big.hp, in_hole, big.waiting, big.targetable]
	var bad := ""
	if big.hp != 2 or not in_hole or not big.waiting or big.targetable:
		bad = "（2 回・あなの 中・ほかが いる あいだは まつ）"
	# まつ あいだは ねらえない・矢印は ほかの むしばきん。3 びょう まっても まだ あなの おくに いる（すぐ 出て くる まちがいは
	# 出る うごき（PEEK_WAIT_RISE）が おわる 前でも ここで わかる）
	var stay_k := 1.0
	var stay_wait := true
	var stay_tgt := false
	var stay_arrow := false
	for i in 180:
		await get_tree().physics_frame
		stay_k = minf(stay_k, big._peek_k)
		stay_wait = stay_wait and big.waiting
		stay_tgt = stay_tgt or big.targetable
		stay_arrow = stay_arrow or lvl.current_target_position().distance_to(big.global_position) < 1.0
	got += "・3 びょう まって あなの おく %.2f（1 ＝ おく）・まつ %s・ねらえる %s・矢印 %s" % [stay_k, stay_wait, stay_tgt, "さす" if stay_arrow else "ささない"]
	if bad == "" and (stay_k < 0.95 or not stay_wait or stay_tgt or stay_arrow):
		bad = "（ほかの むしばきんが いる あいだは あなの おくで まつ）"
	var p = lvl.player
	p.global_position = big.home + Vector3(-5.0, -3.5, 2.0)
	p.heading = (big.home - p.global_position) * Vector3(1, 0, 1)
	p.heading = p.heading.normalized()
	await get_tree().physics_frame
	var aimed = p._auto_aim()
	var arrow: Vector3 = lvl.current_target_position()
	if bad == "" and (aimed == big or arrow.distance_to(big.global_position) < 1.0):
		bad = "（まって いる あいだに ねらえる・矢印が さす）"
	# ほかを やっつける → 出て くる
	for e in small:
		e.take_hit(5)
	var t := 0.0
	while t < 3.0 and not big.targetable:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	arrow = lvl.current_target_position()
	got += "・ほかを やっつけて %.1f 秒で 出た・矢印 %s" % [t, "さす" if arrow.distance_to(big.global_position) < 1.5 else "ささない"]
	if bad == "" and (not big.targetable or arrow.distance_to(big.global_position) > 1.5 or not lvl.goal.locked):
		bad = "（さいごに 出て、矢印が さし、ゴールは まだ しまって いる）"
	# ゴールに ふれても おわらない
	lvl._on_goal_reached()
	if bad == "" and lvl.finished:
		bad = "（大きい むしばきんが いるのに ゴールで おわった）"
	# ここで まちがって いれば、あとは 見ない（大きい むしばきんが もう きえて いると 下で 止まる）
	if bad != "":
		_fail(got + bad)
		Game.unload_level()
		await get_tree().process_frame
		return
	# 1 回め：もぐる → もどる
	big.take_hit(1, p.global_position)
	var ducked := not big.targetable and big.alive and big.hp == 1
	big.take_hit(1, p.global_position)      # もぐって いる あいだは 当たらない
	var hp_after_duck := big.hp
	t = 0.0
	while t < 4.0 and is_instance_valid(big) and big.alive and not big.targetable:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	if not is_instance_valid(big) or not big.alive:
		_fail(got + "・1 回めで やっつけた（2 回 当てる はず）")
		Game.unload_level()
		await get_tree().process_frame
		return
	got += "・1 回めで もぐった %s（もぐって いる あいだの たま hp %d）・%.1f 秒で もどった" % [ducked, hp_after_duck, t]
	if bad == "" and (not ducked or hp_after_duck != 1 or not big.targetable or t > Enemy.PEEK_DUCK + Enemy.PEEK_RISE + 0.5):
		bad = "（1 回めで もぐって、もぐって いる あいだは 当たらず、また 出る）"
	big.take_hit(1, p.global_position)
	await get_tree().physics_frame
	got += "・2 回めで やっつけ %s・ゴール %s" % [not big.alive, "ひらいた" if not lvl.goal.locked else "しまった まま"]
	if bad == "" and (big.alive or lvl.goal.locked):
		bad = "（2 回めで やっつけて ゴールが ひらく）"
	if bad != "":
		_fail(got + bad)
	else:
		_info(got)
	Game.unload_level()
	await get_tree().process_frame


## むしばの は（CavityTooth）は 1 話の 口と 場所だけの 口（--stage=mouth・?place=mouth）。2・3 話の とおりみちは なおった は（ToothWhole）。
## 見せない ほうは ノードも 当たりも ない（_hide_variant）・データの まちがい なし
func _check_tooth_variants() -> void:
	var cases := [["ep01", 0, true], ["ep02", 0, false], ["ep03", 0, false], ["", 0, true]]
	for c in cases:
		SaveData.reset()
		SaveData.set_setting("volume", 0.0)
		if c[0] == "":
			await _start_place_wait("mouth", 1)
		else:
			Game.start_episode(c[0], "scene", c[1])
			while not Game.level.started:
				await get_tree().physics_frame
		var lvl: Level = Game.level
		var cav := lvl.env.find_children("Cavity*", "", true, false).size()
		var whole := lvl.env.find_children("ToothWhole*", "", true, false).size()
		var where := "tooth variants %s" % (c[0] + ":%d" % c[1] if c[0] != "" else "place mouth")
		var got := "%s: Cavity %d・ToothWhole %d・データ %s" % [where, cav, whole, lvl.data_warnings]
		var want_cav: bool = c[2]
		if (cav > 0) != want_cav or (whole > 0) == want_cav or not lvl.data_warnings.is_empty():
			_fail(got + "（むしばは 1 話と 場所だけ。見せない ほうは 消す）")
		else:
			_info(got)
		Game.unload_level()
		await get_tree().process_frame


## むしばの あなに 船は 入れない・はさまらない：むしばの はの まわり 3 か所から あなへ ↑ だけ 6 びょう（自動の みちびきが 無い ように
## てきは けす）。船は ゆかの 高さの まま（あなの 中心より 2 m いじょう 下、よこは あなの 中心から 0.5 m より 外：はの かべで とまる）・もどし（はさまっちゃった）なし・
## そのあと ↓ で はなれられる
func _check_tooth_hole() -> void:
	var lvl := await _fm_start_ep01(1000)
	var has_cav := lvl.env.find_child("CavityTooth", true, false) != null
	var hole := Vector3.INF
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e) and e.big:
			hole = e.home
	Game.unload_level()
	await get_tree().process_frame
	if not has_cav or hole == Vector3.INF:
		_fail("tooth hole: むしばの あなが ない")
		return
	for from in [Vector3(-6.0, 0, 0.5), Vector3(-4.5, 0, 4.0), Vector3(-3.0, 0, -3.5)]:
		lvl = await _fm_start_ep01(1000)
		for e in get_tree().get_nodes_in_group("enemy"):
			if lvl.is_ancestor_of(e):
				e.queue_free()
		await get_tree().physics_frame
		var p = lvl.player
		var at: Vector3 = hole + from
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 20.0, at + Vector3.DOWN * 30.0, 1)
		var hit: Dictionary = lvl.get_world_3d().direct_space_state.intersect_ray(q)
		p.global_position = Vector3(at.x, (hit["position"].y if not hit.is_empty() else hole.y - 4.0) + 1.2, at.z)
		p.velocity = Vector3.ZERO
		p.heading = ((hole - p.global_position) * Vector3(1, 0, 1)).normalized()
		lvl.camera.snap_to_target()
		var n0 := _said.size()
		Input.action_press("move_up")
		var top := -INF
		var closest := INF
		var t := 0.0
		while t < 6.0:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			top = maxf(top, p.global_position.y)
			closest = minf(closest, Vector2(p.global_position.x - hole.x, p.global_position.z - hole.z).length())
		Input.action_release("move_up")
		var stuck := 0
		for i in range(n0, _said.size()):
			if String(_said[i][1]).begins_with("はさまっちゃった") or String(_said[i][1]).begins_with("あれ？"):
				stuck += 1
		var p0: Vector3 = p.global_position
		Input.action_press("move_down")
		t = 0.0
		while t < 1.5:
			await get_tree().physics_frame
			t += 1.0 / 60.0
		Input.action_release("move_down")
		var moved: float = p.global_position.distance_to(p0)
		var got := "tooth hole from %s: いちばん 高く あなの %.1f m 下・あなの まん中から よこ %.1f m・はさまった %d・↓ で %.1f m" % [from, hole.y - top, closest, stuck, moved]
		if hole.y - top < 2.0 or closest < 0.5 or stuck > 0 or moved < 2.0:
			_fail(got + "（あなに 入る・はさまる・はなれられない）")
		else:
			_info(got)
		Game.unload_level()
		await get_tree().process_frame


## ←→ を 1 回 おしてから また ↑ だけの 子も みちびく（Level.LEAD_RESUME）：↑ だけで のどから もどされて むしばきんの 前で
## とまった あと、← を 0.3 秒、そのあと ↑ だけ 25 びょう。← の あとも むしばきんの 前で 5 びょう いじょう とまり、ハートは へらない。
## ↑ だけ 60 びょう（3 本）でも ハートは へらない
func _check_tooth_lead_once() -> void:
	for sd in 3:
		var lvl := await _fm_start_ep01(1000 + sd)
		var p = lvl.player
		Input.action_press("move_up")
		while lvl.elapsed < 40.0 and lvl.lead_parked < 2.0:
			await get_tree().physics_frame
		var parked0: float = lvl.lead_parked
		Input.action_release("move_up")
		Input.action_press("move_left")
		var t0 := lvl.elapsed
		while lvl.elapsed < t0 + 0.3:
			await get_tree().physics_frame
		Input.action_release("move_left")
		Input.action_press("move_up")
		while lvl.elapsed < t0 + 25.0:
			await get_tree().physics_frame
		Input.action_release("move_up")
		var after: float = lvl.lead_parked - parked0
		var got := "tooth lead once seed %d: ← の 前 %.1f 秒・← の あと %.1f 秒 とまった・ハート %d" % [sd, parked0, after, p.hearts]
		if parked0 < 2.0:
			_fail(got + "（← の 前に とまって いない：この しらべが 何も 見て いない）")
		elif after < 5.0 or p.hearts < Player.MAX_HEARTS:
			_fail(got + "（← を 1 回 おした あと みちびかない・ハートが へった）")
		else:
			_info(got)
		Game.unload_level()
		await get_tree().process_frame
	for sd in 3:
		var lvl := await _fm_start_ep01(1000 + sd)
		Input.action_press("move_up")
		var lost := -1.0
		while lvl.elapsed < 60.0:
			await get_tree().physics_frame
			if lost < 0.0 and lvl.player.hearts < Player.MAX_HEARTS:
				lost = lvl.elapsed
		Input.action_release("move_up")
		var got := "tooth ↑ だけ 60 びょう seed %d: ハート %s" % [sd, "へらない" if lost < 0.0 else "%.1f 秒で へった" % lost]
		if lost >= 0.0:
			_fail(got)
		else:
			_info(got)
		Game.unload_level()
		await get_tree().process_frame


## ↑ と おくすりを おしっぱなしの 子（3 本・60 びょう）：のどから もどされ、むしばきんの 前へ みちびかれ、さいごに あなの 大きい
## むしばきんも やっつけて、ゴールまで 行く（Level._lead_tick が さいごの 1 ぴきの あと 大きい むしばきんを まつ）。ハートは へらない
func _check_tooth_upshot_clear() -> void:
	for sd in 3:
		var lvl := await _fm_start_ep01(1000 + sd)
		Input.action_press("move_up")
		Input.action_press("action")
		var big_down := -1.0
		while lvl.elapsed < 60.0 and not lvl.finished:
			await get_tree().physics_frame
			if big_down < 0.0 and lvl._mission("defeat").done:
				big_down = lvl.elapsed
		Input.action_release("move_up")
		Input.action_release("action")
		var got := "tooth ↑＋おくすり seed %d: 4 ひき %.1f 秒・クリア %s（%.1f 秒）・ハート %d" % [sd, big_down, lvl.finished, lvl.elapsed, lvl.player.hearts]
		if not lvl.finished or lvl.player.hearts < Player.MAX_HEARTS:
			_fail(got + "（↑ と おくすりだけで 60 びょうに おわらない・ハートが へった）")
		else:
			_info(got)
		Game.unload_level()
		await get_tree().process_frame


## あなの 大きい むしばきんの たたかいの 画面（ゲームの カメラ、1280×720）：↑ と おくすりを おしっぱなしの 子（3 本）が、みちびかれて
## とまった（lead_parked）あいだ、出て いる 大きい むしばきんの 体（モデルの はこ）が 画面の 中で、HUD の 札（場所の 名前の 帯も
## 入れる）に かからない。1 回めに 当たった ときの ほし 5 つは、とんで いる あいだ ずっと 画面の 中・札の 外
## （前は 船が 6 m 手前で とまり、頭が 帯の 下、みぎが ミッションの 札の 下。ほしは 画面の 上へ 出た）
func _check_tooth_frame() -> void:
	for sd in 3:
		var lvl := await _fm_start_ep01(1000 + sd)
		var p = lvl.player
		var cam: Camera3D = get_viewport().get_camera_3d()
		var vs := get_viewport().get_visible_rect().size
		var big: Enemy = null
		for e in get_tree().get_nodes_in_group("enemy"):
			if lvl.is_ancestor_of(e) and e.big:
				big = e
		Input.action_press("move_up")
		Input.action_press("action")
		var parked := 0
		var worst := ""
		var stars_seen := 0
		var stars_bad := ""
		while lvl.elapsed < 60.0 and is_instance_valid(big) and big.alive:
			await get_tree().physics_frame
			var rects: Dictionary = Game.hud.hud_rects()
			for st in get_tree().get_nodes_in_group("hit_star"):
				if not lvl.is_ancestor_of(st) or cam.is_position_behind((st as Node3D).global_position):
					continue
				stars_seen += 1
				var sp := cam.unproject_position((st as Node3D).global_position)
				var why := "" if Rect2(Vector2.ZERO, vs).has_point(sp) else "画面の 外"
				for k in rects:
					if k != "pico" and (rects[k] as Rect2).has_point(sp):
						why = String(k)
				if why != "" and stars_bad == "":
					stars_bad = "(%d, %d) %s" % [sp.x, sp.y, why]
			if not big.targetable or Vector2(p.velocity.x, p.velocity.z).length() > 0.3 or not lvl._gb_lead:
				continue
			var hd := Vector2(big.home.x - p.global_position.x, big.home.z - p.global_position.z).length()
			if hd > lvl.lead_stop(big) + 1.0:
				continue
			parked += 1
			var r := _tooth_box(big, cam)
			var hit := []
			for k in rects:
				if k != "pico" and (rects[k] as Rect2).intersects(r):
					hit.append(k)
			if not Rect2(Vector2.ZERO, vs).encloses(r):
				hit.append("画面の はし")
			if not hit.is_empty() and worst == "":
				worst = "%.1f 秒 よこ %.1f m・体 (%d, %d)〜(%d, %d)・%s" % [lvl.elapsed, hd, r.position.x, r.position.y, r.end.x, r.end.y, ",".join(PackedStringArray(hit))]
		Input.action_release("move_up")
		Input.action_release("action")
		var got := "tooth frame seed %d: とまって 出て いた コマ %d・%s・ほし %d コマ %s" % [sd, parked, worst if worst != "" else "札に かからない", stars_seen, stars_bad if stars_bad != "" else "ぜんぶ 画面の 中・札の 外"]
		if parked < 10 or worst != "" or stars_seen < 5 or stars_bad != "":
			_fail(got + "（とまった 船から 大きい むしばきんと ほしが 見える）")
		else:
			_info(got)
		Game.unload_level()
		await get_tree().process_frame


## てきの 体（モデルの はこ）の 画面の 四角
func _tooth_box(e: Enemy, cam: Camera3D, shift := Vector3.ZERO) -> Rect2:
	var b := ModelLib._aabb(e.model)
	var out := Rect2()
	for i in 8:
		var sp := cam.unproject_position(e.model.global_transform * b.get_endpoint(i) + shift)
		out = Rect2(sp, Vector2.ZERO) if i == 0 else out.expand(sp)
	return out


## 船を は（歯）の すぐ そばまで 寄せた 子（みちびきの 10.5 m より 近い。うごいて うつ 子は 5 m で とまる）：出て いる
## 大きい むしばきんが ミッションの わくの 下に うつる あいだ、わくは 消える（hud.gd の _focus_under_missions）。
## 船が むきを かえて むしばきんが わくの 下から 出ても、すぐには もどらない（FOCUS_HOLD 秒。ふちで ちらつかない）。
## 1 回 当たって もぐり、また 出る あいだも 消えた まま。やっつけたら すぐ もどる
func _check_tooth_close() -> void:
	var lvl := await _fm_start_ep01(1000)
	var p = lvl.player
	var cam: Camera3D = get_viewport().get_camera_3d()
	var hud = Game.hud
	var big: Enemy = null
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e) and e is Enemy and e.big:
			big = e
	if big == null:
		_fail("tooth close: 大きい むしばきんが いない")
		Game.unload_level()
		await get_tree().process_frame
		return
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e) and e is Enemy and not e.big and e.alive:
			e.take_hit(9)
	var n := 0
	while n < 900 and not big.targetable:
		await get_tree().physics_frame
		n += 1
	# 船を は（歯）の そばへ：スタートの ほうへ dist m、むしばきんが 画面の 右に うつる ように 左へ deg ど むける
	var away := Vector3(p.global_position.x - big.home.x, 0.0, p.global_position.z - big.home.z).normalized()
	var pose := ""
	var at := Vector3.ZERO
	var look := Vector3.ZERO
	for dist in [5.0, 6.0, 4.5, 7.0]:
		for deg in [15.0, 20.0, 10.0, 25.0, 30.0]:
			at = Vector3(big.home.x + away.x * dist, p.global_position.y, big.home.z + away.z * dist)
			look = (-away).rotated(Vector3.UP, deg_to_rad(deg)).normalized()
			p.global_position = at
			p.velocity = Vector3.ZERO
			p.heading = look
			for i in 50:
				await get_tree().physics_frame
			var mr = hud.hud_rects().get("missions")
			if mr is Rect2 and big.alive and big.targetable and _tooth_box(big, cam).intersects(mr):
				pose = "%.1f m・%d ど" % [dist, deg]
				break
		if pose != "":
			break
	if pose == "":
		_fail("tooth close: 大きい むしばきんが ミッションの わくの 下に うつる 向きが 見つからない（しらべが ためせない）")
		Game.unload_level()
		await get_tree().process_frame
		return
	for i in 30:
		await get_tree().physics_frame
	var hidden_out: bool = hud.missions_hidden and hud._mission_panel.modulate.a < 0.05
	# むきを 右へ かえて むしばきんを わくの 下から 出す：わくは FOCUS_HOLD 秒 たって から もどる
	p.heading = (-away).rotated(Vector3.UP, deg_to_rad(-25.0)).normalized()
	n = 0
	var left_at := -1     # 体が わくの 下から 出た コマ
	var back_at := -1     # わくが もどった コマ
	while n < 600 and back_at < 0:
		await get_tree().physics_frame
		n += 1
		var mr2 = hud.hud_rects().get("missions")
		if left_at < 0 and mr2 is Rect2 and not _tooth_box(big, cam).grow(hud.FOCUS_GROW).intersects(mr2):
			left_at = n
		if left_at >= 0 and not hud.missions_hidden:
			back_at = n
	var held := float(back_at - left_at) / 60.0 if left_at >= 0 and back_at >= 0 else -1.0
	# もとの 向きへ：また 消える。1 回 当てる：もぐって また 出る まで、わくは 消えた まま
	p.heading = look
	for i in 80:
		await get_tree().physics_frame
	var hidden_again: bool = hud.missions_hidden
	big.take_hit(1)
	var shown := 0
	n = 0
	while n < 600 and big.alive and (n < 30 or not big.targetable):
		await get_tree().physics_frame
		n += 1
		if not hud.missions_hidden:
			shown += 1
	var duck_frames := n
	# やっつける：わくは すぐ もどる
	big.take_hit(1)
	for i in 40:
		await get_tree().physics_frame
	var back: bool = not hud.missions_hidden and hud._mission_panel.modulate.a > 0.95
	var got := "tooth close: %s で わくの 下・出て いる あいだ 消える %s・わくの 下から 出て %.1f 秒で もどる・もどすと また 消える %s・もぐって 出る %d コマの うち わくが 見えた %d コマ・やっつけて もどる %s" % [pose, hidden_out, held, hidden_again, duck_frames, shown, back]
	if not hidden_out or held < hud.FOCUS_HOLD * 0.8 or held > hud.FOCUS_HOLD * 1.3 or not hidden_again or shown > 0 or duck_frames < 60 or not back:
		_fail(got + "（見て ほしい てきの 上に ミッションの わくを のせない。ふちで ちらつかない）")
	else:
		_info(got)
	Game.unload_level()
	await get_tree().process_frame


## しょくどうで ためす だんの 場面（話の 場面と、その 上の だん）：[なまえ, 話, 場面, sets, やさしく する かず]
func _eso_rungs() -> Array:
	return [
		["ep02 だん 1（かたまり）", "ep02", 1, {}, 0],
		["ep03 やさしく した だん 1", "ep03", 1, {}, 1],
		["ep03 だん 2", "ep03", 1, {}, 0],
		["ep03 だん 3", "ep03", 1, {"step": 3}, 0],
		["ep03 だん 4", "ep03", 1, {"step": 4}, 0],
	]


## しょくどうの まんなか（pack 8）：どの だんでも、なみに のった 船が じゃまもの・しんぞうの かべ・せまい ところの どれにも
## であわない あいだが Peristalsis.STRETCH_MAX 秒 より 長く ない（道の はじめから い（胃）の とびらまで。じっさいの 場面の
## 辞書と 本物の ならび（Peristalsis.plan）で はかる）。場所だけの 1 だんめ（かたまり なし）も
func _check_eso_middle() -> void:
	var ease0: Dictionary = SaveData.data.get("pass_ease", {}).duplicate()
	var cases: Array = _eso_rungs()
	cases.append(["場所だけ（だん 1）", "", 0, {}, 0])
	for c in cases:
		SaveData.data["pass_ease"] = {"esophagus": c[4]}
		Game.test_overrides = c[3].duplicate()
		Game.test_overrides["saliva"] = 0
		if c[1] == "":
			Game.start_stage("esophagus")
		else:
			Game.start_episode(c[1], "scene", c[2])
		Game.test_overrides = {}
		var lvl = Game.level
		while not lvl.started:
			await get_tree().physics_frame
		var peri = lvl.peristalsis
		var gate_at: Array = []
		for g in peri.gates:
			gate_at.append(float(g["prog"]))
		var from: float = lvl.path.progress_at(lvl.player.global_position)
		var q: Dictionary = Peristalsis.quiet_stretch(lvl.stage, peri.rung, lvl.path.total, gate_at, from)
		var mid: Dictionary = Peristalsis.quiet_stretch(lvl.stage, peri.rung, lvl.path.total, gate_at, gate_at[1] if gate_at.size() > 1 else from)
		_info("eso middle %s: じゃまもの %d こ、なにも ない あいだ いちばん %.1f 秒（%.0f〜%.0f m）、2〜3 つめの せまい ところの あいだ いちばん %.1f 秒" % [
			c[0], peri.lumps.size() + peri.bubbles.size(), q["sec"], q["from"], q["to"], mid["sec"]])
		if q["sec"] > Peristalsis.STRETCH_MAX:
			_fail("eso middle %s: %.0f〜%.0f m の %.1f 秒 なにも ない（%.1f 秒まで）" % [c[0], q["from"], q["to"], q["sec"], Peristalsis.STRETCH_MAX])
		if peri.lumps.size() + peri.bubbles.size() == 0:
			_fail("eso middle %s: じゃまものが 1 つも ない（なにも しなくて よい くだ）" % c[0])
		Game.unload_level()
	SaveData.data["pass_ease"] = ease0


## のりかたで けっかが かわる（pack 8）：どの だんでも、なにも しない・↑ だけ・← だけ・→ だけ は 自動操縦より けっか（tier）が
## ひくく、左上の よみだしが おわりに その けっかの ことば（みちの ちずの スタンプと 同じ）を 出す。← だけ・→ だけは 自動操縦より
## 光らない（かべぎわを いくのが いちばん に ならない）
func _check_eso_styles() -> void:
	var ease0: Dictionary = SaveData.data.get("pass_ease", {}).duplicate()
	for c in _eso_rungs():
		SaveData.data["pass_ease"] = {"esophagus": c[4]}
		var res := {}
		for mode in ["pilot", "none", "up", "left", "right"]:
			var r: Dictionary = await _eso_run(c[1], c[2], mode, c[3])
			var peri = Game.level.peristalsis if Game.level != null else null
			var shown: String = String(peri.readout_text()) if peri != null else ""
			r["shown"] = shown
			res[mode] = r
			var want := EpisodeDB.result_word(r["result"])
			if shown != want:
				_fail("eso styles %s %s: おわりの よみだしが「%s」（けっかは「%s」）" % [c[0], mode, shown, want])
		var pr: Dictionary = res["pilot"]
		var line := []
		for mode in res:
			line.append("%s %s %.1f 秒 %s" % [mode, res[mode]["shown"], res[mode]["t"], res[mode]["result"].get("tier", 0)])
		_info("eso styles %s: %s" % [c[0], ", ".join(line)])
		if int(pr["result"].get("tier", 0)) != 3:
			_fail("eso styles %s: 自動操縦の けっかが %s（3 の はず）" % [c[0], pr["result"]])
		for mode in ["none", "up", "left", "right"]:
			var r: Dictionary = res[mode]
			if int(r["result"].get("tier", 0)) >= int(pr["result"].get("tier", 0)):
				_fail("eso styles %s: %s の けっか（%s）が 自動操縦（%s）と 同じ" % [c[0], mode, r["result"], pr["result"]])
			if mode in ["left", "right"] and int(r["gates"]) >= int(pr["gates"]):
				_fail("eso styles %s: %s だけ（ゲート %d）が 自動操縦（%d）に まけない" % [c[0], mode, r["gates"], pr["gates"]])
			# つぶ あつめ：うごかさない 子の 点は 自動操縦の 半分より 少ない（けっかの ことば だけで なく かずでも ちがう）
			if int(r["points"]) * 2 >= int(pr["points"]):
				_fail("eso styles %s: %s の 点 %d が 自動操縦（%d）の 半分 いじょう" % [c[0], mode, r["points"], pr["points"]])
	SaveData.data["pass_ease"] = ease0
	Game.unload_level()


## やさしく した だんは やさしい（pack 8 の 2 回目）：1 だんめの かたまり なしの だん（やさしく した とおりみち）で、↑ だけ・
## なにも しない・ちょんちょん（0.8 秒）は、2 だんめ より おちる かずが 多く なく、なくす 時間（自動操縦より おそく つく 秒）も
## 多く ない（0.3 秒まで）。1 だんめの なみは 2 だんめより おそいので、つく 秒は そのまま くらべない（自動操縦でも 1.7 秒 ちがう）。
## まんなかの あわは やわらかく（おちない）、それでも ぶつかれば 3 つめは 光らない（自動操縦より けっかが ひくい ことは
## _check_eso_styles が 見る）
func _check_eso_ease_kind() -> void:
	var ease0: Dictionary = SaveData.data.get("pass_ease", {}).duplicate()
	var pilot := {}
	for e_k in [1, 0]:
		SaveData.data["pass_ease"] = {"esophagus": e_k}
		pilot[e_k] = await _eso_run("ep03", 1, "pilot", {})
	for mode in ["up", "none", "tap08"]:
		SaveData.data["pass_ease"] = {"esophagus": 1}
		var e: Dictionary = await _eso_run("ep03", 1, mode, {})
		var soft: int = Game.level.peristalsis.soft_bumps if Game.level != null else 0
		SaveData.data["pass_ease"] = {"esophagus": 0}
		var r2: Dictionary = await _eso_run("ep03", 1, mode, {})
		var lost_e: float = float(e["t"]) - float(pilot[1]["t"])
		var lost_2: float = float(r2["t"]) - float(pilot[0]["t"])
		var got := "eso ease kind %s: やさしく した だん %.1f 秒（自動操縦より ＋%.1f）おちた %d（やわらかい あわ %d）、2 だんめ %.1f 秒（＋%.1f）おちた %d" % [
			mode, e["t"], lost_e, e["falls"], soft, r2["t"], lost_2, r2["falls"]]
		_info(got)
		if int(e["step"]) != 1 or int(r2["step"]) != 2:
			_fail("%s: だんが %d と %d（1 と 2 の はず）" % [got, e["step"], r2["step"]])
		if int(e["falls"]) > int(r2["falls"]):
			_fail(got + "（やさしく した だんの ほうが おちる）")
		if lost_e > lost_2 + 0.3:
			_fail(got + "（やさしく した だんの ほうが 時間を なくす）")
	SaveData.data["pass_ease"] = ease0
	Game.unload_level()


## とおりすぎた あわは 消える（pack 8 の 2 回目）：船の うしろ BUBBLE_FADE_M m より うしろの あわは 見えない、前の あわは
## ふつうに 見える。あわの 材質は カメラの すぐ そばで あみめで ぬける（大きな うすい 丸が 画面の はしを ふさがない）
func _check_eso_bubble_fade() -> void:
	_start_eso("ep03")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var peri = lvl.peristalsis
	var p = lvl.player
	var t := 0.0
	while t < 9.0 and not lvl.finished:
		Input.action_press("move_up")
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	Input.action_release("move_up")
	await get_tree().process_frame
	var pp: float = lvl.path.progress_at(p.global_position)
	var behind := 0
	var ahead := 0
	var bad := []
	for b in peri.bubbles:
		if b.prog < pp - Peristalsis.BUBBLE_FADE_M - 0.5:
			behind += 1
			if b.visible:
				bad.append("うしろ %.0f m の あわが 見える" % (pp - b.prog))
		elif b.prog > pp + Peristalsis.BUBBLE_FADE_M + 0.5:
			ahead += 1
			if not b.visible or b.fade < 0.99:
				bad.append("前 %.0f m の あわが うすい（%.2f）" % [b.prog - pp, b.fade])
		if b._mat.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER or b._mat.distance_fade_max_distance < 3.0:
			bad.append("あわの 材質が カメラの そばで ぬけない")
	# 船と ならんだ あわ：とどかない よこ（はんたいの かべぎわ）なら 消え、船の よこ すぐ（とどく）なら 見える
	var side_txt := ""
	if not peri.bubbles.is_empty():
		var bx = peri.bubbles[-1]
		var ss: float = peri._side_of(p.global_position, pp)
		bx.prog = pp
		bx.base_side = ss + (5.5 if ss < 0.0 else -5.5)
		bx.side = bx.base_side
		bx.spent = 5.0
		await _sim_wait(0.1)
		var far_fade: float = bx.fade
		ss = peri._side_of(p.global_position, lvl.path.progress_at(p.global_position))
		bx.prog = lvl.path.progress_at(p.global_position) + 3.0
		bx.base_side = ss + 1.0
		bx.side = bx.base_side
		await _sim_wait(0.05)
		var near_fade: float = bx.fade
		bx.prog = -50.0
		side_txt = "、ならんだ とおい あわ %.2f・ちかい あわ %.2f" % [far_fade, near_fade]
		if far_fade > 0.05:
			bad.append("船と ならんだ とどかない あわが 見える（%.2f）" % far_fade)
		if near_fade < 0.99:
			bad.append("船の すぐ よこの あわが うすい（%.2f）" % near_fade)
	var got := "eso bubble fade: 船 %.0f m、うしろの あわ %d こ、前の あわ %d こ%s" % [pp, behind, ahead, side_txt]
	if behind == 0 or ahead == 0:
		bad.append("うしろか 前に あわが ない（しらべに ならない）")
	if bad.is_empty():
		_info(got)
	else:
		_fail(got + "：" + "、".join(bad))
	Game.unload_level()


## カードの しらせは、置く ところが 無い とき ふきだしの 上に 出ない（見せずに まつ）。
## 1 話の 口の はじめ、カメラが は（歯）の 手前で 船の すぐ うしろ（2.2 m）まで よると、船の 四角が 画面の まんなかを
## ほとんど ふさぐ。前は しらせが いつもの ところへ もどって、ピコの ふきだしの 文の 上に 0.5 秒ほど かさなった
## （全テストが 数十回に 1 回 落ちた：話の 走りは 乱数を 決めて いない）。
## ここでは カメラを 手で 船の うしろ 2.2 m に 置いて 同じ ようすを 作る：
##  1. よって いる あいだ：しらせは かくれて まつ（見えて いる コマで ふきだし・船に かさならない）。のこりの 秒は へらない
##  2. カメラが もどる：しらせが 出る。HUD の 部品に かさならない。のこりの 秒は はじめから
##  3. よった まま、ふきだしも 出た まま：1 回も 見えずに まち、6 秒で 消える
##  3b. 見えて いる しらせの 上に ふきだしが 来る（本当に 起きた 順）：その コマで かくれ、もどると また 出る。
##      もう じゅうぶん 見えた しらせは その まま おわる
##  4. よって いる あいだに 2 まい：まって いる 1 まいめを 2 まいめが 入れかえない。もどると 2 まいとも 見える
func _check_chip_wait() -> void:
	var lvl := await _fm_start_ep01(1000)   # はじめての セーブ：そうじゅうの てびきが 出て いる・カードは まだ 見つけて いない
	for i in 30:
		await get_tree().process_frame
	var hud = Game.hud
	var where := "chip wait"
	var p = lvl.player
	var c3: Camera3D = lvl.camera.camera()
	var bad: Array[String] = []
	# てきは とめる（しらべの あいだに ふれて ハートが へると、ハートの ひとことが ふきだしを 入れかえる）
	for e in get_tree().get_nodes_in_group("enemy"):
		e.set_physics_process(false)
	var say_text := "おくの は（歯）に むしばきんが いるよ。やっつけよう！"
	# カメラが かべで よった ときと 同じ 形：見おろす 角を ふやして、うでを ちぢめる（follow_camera.gd が かべの 手前で する こと）。
	# 本当に 起きた とき（乱数 25 の 自動操縦、2.75〜4.25 秒）は 船から 2.2 m で、船の 四角が よこ 720 px・上の はしが y 165〜260：
	# ふきだしも しらせも 置く ところが 無い。その 大きさに なる まで
	var pitch0: float = lvl.camera.rotation.x
	var set_cam := func(k: int, arm: float) -> Rect2:
		lvl.camera.rotation.x = pitch0 - deg_to_rad(2.0 * k)
		lvl.camera._arm.spring_length = arm
		c3.position = Vector3(0, 0, arm)
		lvl.camera.force_update_transform()
		c3.force_update_transform()
		return hud.ship_rect()
	# 角（2° きざみ）と うでの 長さ（0.1 m きざみ）の 中で、船の 四角が よこ 700 px いじょう・上の はしが y 240 より 上で、いちばん 小さい もの
	var squeeze := func() -> void:
		lvl.camera.set_physics_process(false)
		var best_w := INF
		var best := [0, 2.2]
		for k in 21:
			for j in 13:
				var arm := 2.2 - 0.1 * j
				var sr: Rect2 = set_cam.call(k, arm)
				if sr.size.x >= 700.0 and sr.position.y <= 240.0 and sr.size.x < best_w:
					best_w = sr.size.x
					best = [k, arm]
		set_cam.call(best[0], best[1])
	# --- 1. よって いる あいだ
	squeeze.call()
	await get_tree().physics_frame
	await get_tree().process_frame
	var ship: Rect2 = hud.ship_rect()
	if ship.size.x < 700.0 or ship.position.y > 240.0:
		_fail("%s: 船の 四角が 小さい（%s。しらべに ならない）" % [where, ship])
	Game.say(say_text, 30.0, 30.0)   # 物語の ひとこと（ヒントに 入れかえさせない）
	await get_tree().process_frame
	Game.find_card("mouth", "mushiba")
	var waited := 0
	var seen_over := ""
	for i in 45:
		await get_tree().process_frame
		var chip: Control = hud.card_chip()
		if chip == null:
			bad.append("よって いる あいだに しらせが 消えた（%d コマ）" % i)
			break
		if hud.chip_waiting():
			waited += 1
		if chip.modulate.a > 0.05 and seen_over == "":
			var r := chip.get_global_rect()
			if r.intersects(hud.msg_rect()):
				seen_over = "ふきだし %s に しらせ %s（コマ %d）" % [hud.msg_rect(), r, i]
			elif r.intersects(hud.ship_rect()):
				seen_over = "船 %s に しらせ %s（コマ %d）" % [hud.ship_rect(), r, i]
	if seen_over != "":
		bad.append("見えて いる しらせが かさなる：" + seen_over)
	if waited < 40:
		bad.append("しらせが まって いない（まった コマ %d / 45。しらべの 前提：置く ところが 無い）" % waited)
	var left: float = hud._chip_timer
	if left < Game.HudScene.CHIP_SECONDS - 0.01:
		bad.append("まって いる あいだに のこりの 秒が へった（%.2f）" % left)
	if hud._chip_wait < 0.6:
		bad.append("まった 秒を 数えて いない（%.2f。0.75 の はず）" % hud._chip_wait)
	# --- 2. カメラが もどる
	lvl.camera.set_physics_process(true)
	var shown_at := -1
	for i in 120:
		await get_tree().physics_frame
		await get_tree().process_frame
		var chip: Control = hud.card_chip()
		if chip != null and not hud.chip_waiting() and chip.modulate.a > 0.5:
			shown_at = i
			_check_chip(chip, where + " もどった あと")
			if hud._chip_timer < Game.HudScene.CHIP_SECONDS - 0.5:
				bad.append("出た とき のこりが %.2f 秒（%.1f 秒の はず）" % [hud._chip_timer, Game.HudScene.CHIP_SECONDS])
			break
	if shown_at < 0:
		bad.append("カメラが もどっても しらせが 出ない（船 %s、ふきだし %s）" % [hud.ship_rect(), hud.msg_rect()])
	# --- 3. よった まま、ふきだしも 出た まま：しらせは 1 回も 見えずに まち、6 秒で 消える（早くも おそくも ない。
	# 数は ここに じかに 書く：CHIP_WAIT_MAX を 変えたら この しらべも 見なおす）
	for i in 200:   # 1 まいめが 消える まで
		await get_tree().process_frame
		if hud.card_chip() == null:
			break
	squeeze.call()
	await get_tree().physics_frame
	await get_tree().process_frame
	Game.say(say_text, 30.0, 30.0)
	await get_tree().process_frame
	Game.find_card("mouth", "tooth")
	var seen := 0
	var not_waiting := 0
	var gone_at := -1
	for i in 450:
		await get_tree().process_frame
		if not hud.msg_rect().has_area():
			Game.say(say_text, 30.0, 30.0)
		var chip: Control = hud.card_chip()
		if chip == null:
			gone_at = i
			break
		if chip.modulate.a > 0.05:
			seen += 1
		if not hud.chip_waiting():
			not_waiting += 1
	if seen > 0 or not_waiting > 0:
		bad.append("よった まま：しらせが 見えた（%d コマ）・まって いない（%d コマ）" % [seen, not_waiting])
	if gone_at < 0:
		bad.append("よった まま 7.5 秒 たっても しらせが 消えない")
	elif gone_at < 354 or gone_at > 366:
		bad.append("よった まま：しらせが %d コマで 消えた（6 秒 ＝ 360 コマの はず）" % gone_at)
	# --- 3b. 本当に 起きた 順：しらせが 見えて から、カメラが よって ふきだしが その 上に 来る。しらせは その コマで かくれ、
	# カメラが もどると また 出る（見えて いる コマで ふきだしに かさならない）。もう じゅうぶん 見えた しらせ（のこり 1 秒より
	# 少ない）は、かくさずに おわる
	lvl.camera.set_physics_process(true)
	hud._msg_timer = 0.01
	for i in 60:
		await get_tree().physics_frame
		await get_tree().process_frame
	var covered := ""
	for late in [false, true]:
		var tag := "見えて すぐ" if not late else "のこり 1 秒より 少ない"
		hud.show_card_chip(StageDB.card("mouth", "mushiba"), "mushiba", "mouth")
		for i in (20 if not late else 100):
			await get_tree().process_frame
		var c0: Control = hud.card_chip()
		if c0 == null or hud.chip_waiting() or c0.modulate.a < 0.99:
			bad.append("かさなる 前（%s）：しらせが 見えて いない" % tag)
			continue
		var left0: float = hud._chip_timer
		squeeze.call()
		await get_tree().physics_frame
		await get_tree().process_frame
		Game.say(say_text, 30.0, 30.0)
		var vis_over := 0
		var hidden_at := -1
		var dropped_at := -1
		for i in 30:
			await get_tree().process_frame
			var c1: Control = hud.card_chip()
			if c1 == null:
				dropped_at = i if dropped_at < 0 else dropped_at
				continue
			if c1.modulate.a > 0.05 and c1.get_global_rect().intersects(hud.msg_rect()):
				vis_over += 1
			if hidden_at < 0 and hud.chip_waiting() and c1.modulate.a <= 0.05:
				hidden_at = i
		if vis_over > 0:
			bad.append("ふきだしが 上に 来た（%s）：見えて いる しらせが %d コマ かさなった" % [tag, vis_over])
		if not late:
			if hidden_at < 0 or dropped_at >= 0:
				bad.append("ふきだしが 上に 来た（%s）：しらせが かくれて まって いない（かくれた コマ %d・消えた コマ %d）" % [tag, hidden_at, dropped_at])
			lvl.camera.set_physics_process(true)
			var back := -1
			for i in 120:
				await get_tree().physics_frame
				await get_tree().process_frame
				var c2: Control = hud.card_chip()
				if c2 != null and not hud.chip_waiting() and c2.modulate.a > 0.5:
					back = i
					_check_chip(c2, where + " かくれた あと")
					if absf(hud._chip_timer - left0) > 0.6:
						bad.append("かくれた あと：のこりの 秒が %.2f → %.2f" % [left0, hud._chip_timer])
					break
			if back < 0:
				bad.append("かくれた しらせが カメラが もどっても 出ない")
			covered += "見えて すぐ：%d コマで かくれ、もどって %d コマで 出た。" % [hidden_at, back]
		else:
			if dropped_at < 0:
				bad.append("ふきだしが 上に 来た（%s）：しらせが その まま おわらない" % tag)
			covered += "のこり %.2f 秒：%d コマで おわった" % [left0, dropped_at]
			lvl.camera.set_physics_process(true)
		hud._msg_timer = 0.01
		for i in 200:
			await get_tree().physics_frame
			await get_tree().process_frame
			if hud.card_chip() == null and not hud.msg_rect().has_area():
				break
	# --- 4. よって いる あいだに カードが 2 まい つづけて 見つかる（Level の 列）：1 まいめが まって いる あいだ、2 まいめは
	# 出さない。前は 3 秒で 入れかえて、1 まいめは 1 回も 見えなかった（音だけ 鳴った）。カメラが もどると 2 まいとも 見える
	for i in 30:
		await get_tree().process_frame
	lvl._card_cd = 0.0
	squeeze.call()
	await get_tree().physics_frame
	await get_tree().process_frame
	Game.say(say_text, 30.0, 30.0)
	await get_tree().process_frame
	var t1: String = StageDB.card("mouth", "saliva")["title"]
	var t2: String = StageDB.card("mouth", "stage")["title"]
	lvl._find_card_of("saliva")
	lvl._find_card_of("stage")
	var swapped := ""
	for i in 216:   # 3.6 秒（Level の カードの あいだは 3 秒）
		await get_tree().physics_frame
		await get_tree().process_frame
		var chip: Control = hud.card_chip()
		var tl: Label = chip.find_child("Title", true, false) if chip != null else null
		if swapped == "" and (tl == null or tl.text != t1):
			swapped = "%d コマめに %s" % [i, "しらせが 無い" if tl == null else "「%s」" % tl.text]
	if swapped != "":
		bad.append("2 まい：まって いる 1 まいめ「%s」が 見える 前に 入れかわった（%s）" % [t1, swapped])
	lvl.camera.set_physics_process(true)
	var seen_titles := {}
	for i in 720:
		await get_tree().physics_frame
		await get_tree().process_frame
		var chip: Control = hud.card_chip()
		if chip != null and not hud.chip_waiting() and chip.modulate.a > 0.5:
			var tl: Label = chip.find_child("Title", true, false)
			if tl != null and not seen_titles.has(tl.text):
				seen_titles[tl.text] = i
				_check_chip(chip, where + " 2 まい「%s」" % tl.text)
		if seen_titles.size() >= 2 and chip == null:
			break
	if not seen_titles.has(t1) or not seen_titles.has(t2):
		bad.append("2 まい：見えた しらせ %s（「%s」と「%s」の はず）" % [seen_titles.keys(), t1, t2])
	var got := "%s: 船 %s、まった コマ %d / 45、もどって %d コマで 出た、よった まま：%d コマで 消えた（見えた %d コマ）、%s、2 まい：見えた %s" % [where, ship, waited, shown_at, gone_at, seen, covered, seen_titles]
	if bad.is_empty():
		_info(got)
	else:
		_fail(got + "：" + "、".join(bad))
	lvl.camera.set_physics_process(true)
	Game.unload_level()
	await get_tree().process_frame



# ---------------------------------------------------------------- ほうびの 画面（3 回目の 見なおし 4b・pack D）
## 1. みちの ちず（1〜3 話の どの みちも、スタンプ なし・tier 1〜3）：地図の 上の ふだは「つぎは ここ」だけ、スタンプの しるし・
##    とまった 船・つぎの 輪・ふだが かさならず 地図の ふちに つかない。ならびの ふだ（いま ここ・つぎは ここ・スタンプの ことば）が
##    かさならず わくから 12 px。スタンプの ことばは ならびに あって 見える。はじめて とった スタンプは 地図と ならびで いっしょに ぽんと 出る
## 2. みつけた ものしりカード：1・2・3・5・6・8 まい、挿絵・3D の 絵、みじかい・ながい だいめいで、タイルは いつも 同じ 大きさ、
##    絵は PIC（みじかい 辺 170 px いじょう）で 挿絵は 見える ところを 比の まま、まだ 開いて いない しるしは 開くと 消える
## 3. かいけつの 段：見える 患者の 高さ 450 px いじょう、パネルの 中、げんいんの 絵（挿絵が ある とき）、主ボタンの 位置は 前と 同じ
func _check_reward_pages() -> void:
	var keep: Dictionary = SaveData.data.duplicate(true)
	await _check_hop_tags()
	await _check_found_tiles()
	await _check_solved_page()
	SaveData.data = keep
	Game.last_pass = {}
	Game.show_episode_select()
	await get_tree().process_frame


func _check_hop_tags() -> void:
	var n := 0
	for id in EpisodeDB.ids():
		var ep := EpisodeDB.get_episode(id)
		for i in range(-1, EpisodeDB.scene_count(id) - 1):
			var to := EpisodeDB.next_scene(ep, i, i < 0)
			if to < 0 or (i < 0 and not EpisodeDB.has_pass(ep)):
				continue
			var tiers: Array = [0] if i < 0 else [0, 1, 2, 3]
			for tier in tiers:
				SaveData.reset()
				SaveData.set_setting("volume", 0.0)
				var place: String = ep["scenes"][maxi(i, 0)]["place"]
				var kind := "saliva" if place == "mouth" else "wave"
				# しょくどう（wave）の けっかは いまの きまり：tier ＝ バリア ＋ 1、value ＝ 点（2 けた。前は 光った ゲート 0・1・3）
				var value: int = ([20, 45, 86] if kind == "wave" else [0, 1, 3])[tier - 1] if tier > 0 else 0
				if tier > 0:
					SaveData.record_pass(id, i, {"kind": kind, "tier": tier, "value": value})
				Game.last_pass = {}
				Game.start_episode(id, "hop", i)
				var scr = await _ui_art_unlocked()
				var tag := "%s hop%d tier%d" % [id, i, tier]
				if not (scr is HopScreen):
					_fail("reward pages: %s の みちの ちずが 出ない" % tag)
					continue
				scr.freeze_at(1.0)
				for k in 3:
					await get_tree().process_frame
				_hop_tags_ok(scr, tag, tier, kind)
				if tier > 0:
					_hop_stamp_row_ok(scr, tag, tier, kind, value)
				n += 1
	# はじめて とった スタンプ：地図の しるしと ならびの ふだが いっしょに ぽんと 出る（出る 前は どちらも 見えない）
	var ep2 := EpisodeDB.get_episode("ep02")
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	Game.last_pass = {"scene": 1, "result": {"kind": "wave", "tier": 3, "value": 82}, "new": true, "better": true}
	var h = HopScreen.new()
	h.setup(ep2, 1, EpisodeDB.next_scene(ep2, 1, false))
	Game._set_screen(h)
	await get_tree().process_frame
	h.freeze_at(0.01)
	await get_tree().process_frame
	var box: Control = h.line.stamp_box
	if box == null or h.stamp_label == null:
		_fail("reward pages: はじめての スタンプに ならびの ふだが ない")
	else:
		if box.visible or h.stamp_pop() > 0.0:
			_fail("reward pages: はじめての スタンプの ふだが ぽんと おちる 前から 見えて いる")
		h.freeze_at(minf((HopScreen.STAMP_AT + 1.0) / h.rest_time(), 1.0))
		await get_tree().process_frame
		await get_tree().process_frame
		if not box.is_visible_in_tree() or absf(box.scale.x - 1.0) > 0.05 or absf(h.stamp_pop() - 1.0) > 0.05:
			_fail("reward pages: はじめての スタンプの ふだが ぽんと おちた あと 見えない（見える %s・大きさ %s）" % [box.is_visible_in_tree(), box.scale])
	Game.last_pass = {}
	_info("reward pages: route map tags apart on %d screens（地図は「つぎは ここ」だけ、ことばは ならびに）" % n)


## みちの ちず 1 まい：ふだ・しるしの かさなり（hop.tag_problems）と、地図に「いま ここ」・スタンプの ことばが 無い こと、
## スタンプの ことばは ならびに 見えて いる こと、さいごに 描いた 船が tag_problems の とまった 船の 箱と 合う こと
func _hop_tags_ok(scr, tag: String, tier: int, kind: String) -> void:
	var p: String = scr.tag_problems()
	if p != "":
		_fail("reward pages: %s: %s" % [tag, p])
	if not scr.fits():
		_fail("reward pages: %s: %s" % [tag, scr.overflow()])
	var map := Rect2(scr._map.get_global_rect())
	for l in scr.find_children("*", "Label", true, false):
		var lb := l as Label
		if not lb.is_visible_in_tree() or not map.intersects(lb.get_global_rect()):
			continue
		var tx := String(lb.text).replace(T.WJ, "")
		if tx == "いま ここ" or (tier > 0 and tx == EpisodeDB.result_word({"kind": kind, "tier": tier})):
			_fail("reward pages: %s: 地図の 上に「%s」の 字が ある（ならびに 出す はず）" % [tag, tx])
	if tier > 0:
		var want := EpisodeDB.result_word({"kind": kind, "tier": tier})
		var sl: Label = scr.stamp_label
		if sl == null or not sl.is_visible_in_tree() or String(sl.text).replace(T.WJ, "") != want:
			_fail("reward pages: %s: ならびに スタンプの ことば「%s」が 見えない" % [tag, want])
		elif not Rect2(scr.line.get_global_rect()).encloses(sl.get_global_rect()):
			_fail("reward pages: %s: スタンプの ことばが ならびの 外" % tag)
		var sr: Rect2 = scr.stamp_rect()
		if sr.size.x > 2.0 * HopScreen.STAMP_R * 1.45 + 1.0:
			_fail("reward pages: %s: 地図の スタンプが 大きい（%.0f px）" % [tag, sr.size.x])
	var drawn: Rect2 = scr.ship_rect
	var rest: Rect2 = scr.rest_ship_rect()
	if drawn.size.x < 1.0 or not rest.grow(1.0).encloses(drawn):
		_fail("reward pages: %s: とまった 船 %s が しらべの 箱 %s の 外" % [tag, drawn, rest])


func _check_found_tiles() -> void:
	var cases: Array = [["mouth", 1], ["stomach", 2], ["mouth", 3], ["intestine", 5], ["esophagus", 6], ["esophagus", 8], ["vessel", 0], ["lungs", 0], ["brain", 0], ["nose", 0], ["heart2", 0], ["heart", 0]]
	var sizes := {}
	var art_seen := 0
	var model_seen := 0
	for c in cases:
		var sid: String = c[0]
		if not StageDB.stage_ids().has(sid):
			continue
		var keys: Array = StageDB.get_stage(sid)["cards"].keys().filter(func(k): return k != "stage")
		keys.append("stage")
		if int(c[1]) > 0:
			keys = keys.slice(0, int(c[1]))
		SaveData.reset()
		SaveData.set_setting("volume", 0.0)
		for k in keys:
			SaveData.find_card(sid, k)
		var scr = CardsScreen.new()
		scr.setup(sid, keys)
		Game._set_screen(scr)
		scr = await _ui_art_unlocked()
		for i in 2:
			await get_tree().process_frame
		var tag := "%s %d まい" % [sid, keys.size()]
		if not scr.fits():
			_fail("reward pages: カード %s: %s" % [tag, scr.overflow()])
		for i in scr.tiles.size():
			var b: Button = scr.tiles[i]
			sizes[b.size] = tag
			var pic: Control = scr.pictures[i]
			if pic.size != CardsScreen.PIC or minf(pic.size.x, pic.size.y) < 170.0:
				_fail("reward pages: カード %s の %s の 絵が %s（%s）" % [tag, keys[i], pic.size, CardsScreen.PIC])
			var tr := pic as TextureRect
			if tr != null:
				art_seen += 1
				var at := tr.texture as AtlasTexture
				if at == null or not tr.has_meta("ink_region") or at.region != tr.get_meta("ink_region") or tr.stretch_mode != TextureRect.STRETCH_KEEP_ASPECT_CENTERED:
					_fail("reward pages: カード %s の %s の 挿絵が 見える ところを 比の まま 出して いない" % [tag, keys[i]])
				else:
					# 絵の 見える ところが 絵の 箱の みじかい 辺 いっぱい（どちらかの 辺が 箱に つく）
					var k := minf(pic.size.x / at.region.size.x, pic.size.y / at.region.size.y)
					var shown := at.region.size * k
					if absf(shown.x - pic.size.x) > 1.0 and absf(shown.y - pic.size.y) > 1.0:
						_fail("reward pages: カード %s の %s の 挿絵が 箱に 合って いない（%s / %s）" % [tag, keys[i], shown, pic.size])
			else:
				model_seen += 1
				if pic.has_meta("pic_size") and Vector2(pic.get_meta("pic_size")) != CardsScreen.PIC:
					_fail("reward pages: カード %s の %s の 3D の 絵の 大きさが %s" % [tag, keys[i], pic.get_meta("pic_size")])
			var mark = scr.new_marks[i]
			if mark == null or not (mark as Control).is_visible_in_tree():
				_fail("reward pages: カード %s の %s に まだ 開いて いない しるしが ない" % [tag, keys[i]])
			elif not Rect2(Vector2.ZERO, Vector2(1280, 720)).encloses((mark as Control).get_global_rect()):
				_fail("reward pages: カード %s の しるしが 画面の 外" % tag)
			elif (mark as Control).get_global_rect().intersects(pic.get_global_rect().grow(-2.0)) and tr != null:
				var drawn := _texture_rect_drawn(tr)
				if (mark as Control).get_global_rect().intersects(drawn):
					_fail("reward pages: カード %s の %s の しるしが 絵に かかる" % [tag, keys[i]])
			var tl: Label = scr._titles[i]
			if String(tl.text).split("\n").size() > CardsScreen.TITLE_LINES:
				_fail("reward pages: カード %s の %s の だいめいが %d 行" % [tag, keys[i], String(tl.text).split("\n").size()])
		# 開くと しるしが 消える
		if scr.tiles.size() > 0:
			scr.open(0)
			for i in 30:
				await get_tree().process_frame
			if scr.popup != null:
				scr.popup.close()
			for i in 30:
				await get_tree().process_frame
			if scr.new_marks[0] != null:
				_fail("reward pages: カード %s：開いた カードの しるしが 消えない" % tag)
	if sizes.size() != 1:
		_fail("reward pages: タイルの 大きさが ひとつで ない：%s" % [sizes])
	if art_seen == 0 or model_seen == 0:
		_fail("reward pages: 挿絵 %d・3D の 絵 %d（どちらも 見る はず）" % [art_seen, model_seen])
	_info("reward pages: found-card tiles %s in every count（挿絵 %d・3D %d）" % [sizes.keys(), art_seen, model_seen])


## TextureRect（KEEP_ASPECT_CENTERED）が 絵を 描く 四角（画面の 座標）
func _texture_rect_drawn(tr: TextureRect) -> Rect2:
	var ts := Vector2(tr.texture.get_width(), tr.texture.get_height())
	var k := minf(tr.size.x / ts.x, tr.size.y / ts.y)
	var d := ts * k
	var g := tr.get_global_rect()
	return Rect2(g.position + (g.size - d) * 0.5, d)


const SOLVED_BUTTON := Rect2(728, 572, 340, 76)   # かいけつの 段の 主ボタン（この 波の 前と 同じ 場所。--rects で はかった）
func _check_solved_page() -> void:
	var seen := []
	for id in EpisodeDB.ids():
		var ep := EpisodeDB.get_episode(id)
		for hit in [false, true]:
			SaveData.reset()
			SaveData.set_setting("volume", 0.0)
			var guess := ""
			if hit:
				for ch in ep["guess"]["choices"]:
					if ch.get("hit", false):
						guess = ch["place"]
			Game.start_episode(id, "karte", 0, guess)
			var k = await _ui_art_unlocked()
			for i in 20:
				await get_tree().process_frame   # ぽよんと 出おわる まで
			var tag := "%s%s" % [id, " あたり" if hit else ""]
			if not (k is KarteScreen) or k.step != 0:
				_fail("reward pages: %s の かいけつの 段が 出ない" % tag)
				continue
			if not k.fits():
				_fail("reward pages: %s の かいけつの 段が パネルに 入らない" % tag)
			var body: Control = k.solved_body
			var panel := Rect2(k.panel.get_global_rect())
			var vis_h := 0.0
			if body is TextureRect and (body as TextureRect).texture != null:
				var drawn := _texture_rect_drawn(body as TextureRect)
				vis_h = drawn.size.y
				if not ((body as TextureRect).texture is AtlasTexture):
					_fail("reward pages: %s の 患者の 絵が 見える ところだけ に なって いない" % tag)
				if not panel.encloses(drawn):
					_fail("reward pages: %s の 患者が パネルから はみ出す（%s・%s）" % [tag, drawn, panel])
			elif body != null:
				vis_h = body.size.y   # コードの 人（絵が 無い とき）
			if vis_h < 450.0:
				_fail("reward pages: %s の 見える 患者の 高さが %.0f px（450 いじょう）" % [tag, vis_h])
			var want := KarteScreen.culprit_pic(ep)
			if want != "":
				var cp: Control = k.solved_culprit
				var pic: TextureRect = cp.find_child("CulpritPicture", true, false) if cp != null else null
				if pic == null or not pic.is_visible_in_tree() or not panel.encloses(cp.get_global_rect()):
					_fail("reward pages: %s の げんいんの 絵（%s）が ない" % [tag, want])
				elif not ((pic.texture as AtlasTexture) != null and (pic.texture as AtlasTexture).atlas == T.art("cards/card_" + want)):
					_fail("reward pages: %s の げんいんの 絵が %s の 挿絵で ない" % [tag, want])
				elif cp.get_global_rect().intersects(get_viewport().gui_get_focus_owner().get_global_rect()):
					_fail("reward pages: %s の げんいんの 絵が 主ボタンに かかる" % tag)
				else:
					# 押せない かざりは 押せる タイルの 見た目に しない（わくの ある ふだは ものしりカードの タイルと 同じ に 見える）
					var why := _looks_pressable(cp)
					if why != "":
						_fail("reward pages: %s の げんいんの 絵が 押せる タイルに 見える（%s）" % [tag, why])
			var fo := get_viewport().gui_get_focus_owner()
			if fo == null or not (fo is Button) or Rect2(fo.get_global_rect()).position.distance_to(SOLVED_BUTTON.position) > 1.0 or Rect2(fo.get_global_rect()).size.distance_to(SOLVED_BUTTON.size) > 1.0:
				_fail("reward pages: %s の 主ボタンが うごいた（%s。前は %s）" % [tag, fo.get_global_rect() if fo != null else "なし", SOLVED_BUTTON])
			seen.append("%s %.0fpx%s" % [tag, vis_h, " +" + want if want != "" else ""])
	# 全身の 絵が 無い 患者（コードの 人）でも 450 px いじょう（あとの 話の 患者に 絵が まだ 無い とき）
	var ep1 := EpisodeDB.get_episode("ep01")
	var pa: String = ep1["patient"]
	T.art_off.assign(["%s_fullbody_happy" % pa, "%s_face_happy" % pa])
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	Game.start_episode("ep01", "karte", 0, "")
	var k0 = await _ui_art_unlocked()
	for i in 20:
		await get_tree().process_frame
	if not (k0 is KarteScreen) or k0.step != 0 or k0.solved_body == null:
		_fail("reward pages: 絵の ない 患者の かいけつの 段が 出ない")
	else:
		var cb: Control = k0.solved_body
		if cb is TextureRect:
			_fail("reward pages: 絵を けしても 患者が 絵（%s）" % (cb as TextureRect).texture)
		elif cb.size.y < 450.0:
			_fail("reward pages: 絵の ない 患者（コードの 人）が %.0f px（450 いじょう）" % cb.size.y)
		elif not k0.fits():
			_fail("reward pages: 絵の ない 患者の かいけつの 段が パネルに 入らない（いる 大きさ %s）" % k0.panel.get_combined_minimum_size())
		elif not Rect2(k0.panel.get_global_rect()).encloses(cb.get_global_rect()):
			_fail("reward pages: 絵の ない 患者が パネルから はみ出す（%s・%s）" % [cb.get_global_rect(), k0.panel.get_global_rect()])
		elif get_viewport().gui_get_focus_owner() == null or Rect2(get_viewport().gui_get_focus_owner().get_global_rect()).position.distance_to(SOLVED_BUTTON.position) > 1.0:
			_fail("reward pages: 絵の ない 患者の かいけつの 段で 主ボタンが うごいた（%s）" % (get_viewport().gui_get_focus_owner().get_global_rect() if get_viewport().gui_get_focus_owner() != null else "なし"))
		else:
			seen.append("コードの 人 %.0fpx" % cb.size.y)
	T.art_off.clear()
	_info("reward pages: solved page %s" % ", ".join(PackedStringArray(seen)))


## 押せない 物が 押せる タイル・ボタンに 見えるか（""＝見えない）：ボタン・フォーカスが とまる・わくの 線が ある 箱
func _looks_pressable(c: Control) -> String:
	for n in [c] + c.find_children("*", "Control", true, false):
		var x := n as Control
		if x is BaseButton:
			return "%s が ボタン" % x.name
		if x.focus_mode != Control.FOCUS_NONE:
			return "%s に フォーカスが とまる" % x.name
		if x is PanelContainer:
			var sb := (x as PanelContainer).get_theme_stylebox("panel")
			var flat := sb as StyleBoxFlat
			if flat != null and flat.border_width_top + flat.border_width_left > 0:
				return "%s に わくの 線（%d px）" % [x.name, flat.border_width_top]
			if T.is_slice(sb):
				return "%s が わくの 絵" % x.name
	return ""


# ================================================================ あそぶ 前の 画面（4b パック A）
## たての 窓の しらせ・カルテえらび（ほしの 行・↑↓・行の 下の ひとこと・つづきからの あき・むずかしさの ことば）・
## タイトルの「きろくを けす」（ながおし）・ポーズの 音の 大きさ。呼ぶのは 1 か所（--episode でも 走る）
func _check_before_play() -> void:
	_info("=== before play (upright notice, select, title reset, pause volume) ===")
	await _check_select_star_rows()
	await _check_select_updown()
	await _check_select_note()
	await _check_select_resume_room()
	_check_difficulty_words()
	await _check_reset_hold()
	await _check_upright_notice()
	await _check_pause_volume()
	Game.show_title()
	await get_tree().process_frame
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## 書きとめ（ui_drawn）から、描いた ほしが 左から とった ほしか（true ＝ とった）。絵なら 絵の 名前、形なら 色で 見る
func _drawn_star_fill(c: CanvasItem) -> Array:
	var parts: Array = []
	for d in c.get_meta("ui_drawn", []):
		if d.has("tex"):
			parts.append([(d["rect"] as Rect2).position.x, String((d["tex"] as Texture2D).resource_path).contains("star_full")])
		elif d.has("poly") and (d["color"] as Color).a > 0.9:
			parts.append([(d["poly"] as Vector2).x, (d["color"] as Color).is_equal_approx(T.YELLOW)])
	parts.sort_custom(func(a, b): return a[0] < b[0])
	return parts.map(func(p): return p[1])


## 行と 右の ふだの ほしは、とった 数だけ 左から（★☆★ に ならない）。どの ほしが 何かは カルテの ほしの ページだけ
func _check_select_star_rows() -> void:
	SaveData.reset()
	SaveData.record_scene("ep01", 0, false)   # ハートが へった：まん中の ほしが ない
	SaveData.record_clear("ep01")
	SaveData.record_quiz("ep01", true)
	if SaveData.star_flags("ep01") != [true, false, true]:
		_fail("select stars: しらべの 前の セーブが ★☆★ に ならない（%s）" % [SaveData.star_flags("ep01")])
		return
	SelectScreen.difficulty_override = 0
	Game.show_episode_select()
	await _wait_focus()
	var s = Game.screen()
	var row_stars: Control = s.row_star_nodes.get("ep01")
	if row_stars == null:
		_fail("select stars: 行の ほしが ない")
		return
	s._select("ep01", true)
	await get_tree().process_frame
	var chip_stars: Control = null
	for c in s.stars_chip.find_children("*", "Control", true, false):
		if c.has_signal("draw") and c.custom_minimum_size.x > 60.0 and not (c is Label) and not (c is Container):
			chip_stars = c
	for pair in [["行", row_stars], ["右の ふだ", chip_stars]]:
		var c: Control = pair[1]
		if c == null:
			_fail("select stars: %s の ほしが 見つからない" % pair[0])
			continue
		c.set_meta("ui_drawn", [])
		c.queue_redraw()
		await _frames(2)
		var got := _drawn_star_fill(c)
		if got != [true, true, false]:
			_fail("select stars: %s の ほしが 左から ならない（描いた もの %s、セーブは ★☆★）" % [pair[0], got])
		else:
			_info("select stars: %s ★★☆ for a ★☆★ save" % pair[0])


## 主ボタン（しんさつ スタート！／つづきから）で ↑ ↓：となりの 開いて いる 話に かわり、フォーカスは 新しい 主ボタン。
## 決定で 始まるのは いつも 右に 出て いる 話
func _check_select_updown() -> void:
	SaveData.reset()
	SaveData.record_clear("ep01")
	SaveData.record_clear("ep02")
	SaveData.data["episodes"]["ep01"]["quiz"] = true
	SaveData.data["episodes"]["ep02"]["quiz"] = true
	Game.show_episode_select()
	await _wait_focus()
	var s = Game.screen()
	var ids := EpisodeDB.ids()
	if s.selected_id != ids[2] or get_viewport().gui_get_focus_owner() != s.main_btn:
		_fail("select updown: はじめが 3 話の 主ボタンで ない（%s）" % s.selected_id)
		return
	# いちばん 上の 主ボタンの ↑ は えらんだ 行へ（"row"）、→ で 主ボタンに もどる。いちばん 下の ↓ は 動かない
	var want := [["ui_up", ids[1], "main"], ["ui_up", ids[0], "main"], ["ui_up", ids[0], "row"], ["ui_right", ids[0], "main"], ["ui_down", ids[1], "main"], ["ui_down", ids[2], "main"], ["ui_down", ids[2], "main"], ["ui_up", ids[1], "main"]]
	for w in want:
		await _tap(w[0])
		var fo := get_viewport().gui_get_focus_owner()
		var want_fo: Control = s.main_btn if w[2] == "main" else s.rows[w[1]]
		if s.selected_id != w[1] or fo != want_fo:
			_fail("select updown: %s の あと %s・フォーカス「%s」（%s・%s の はず）" % [w[0], s.selected_id, _ctl_name(fo), w[1], w[2]])
			return
	# 決定：右に 出て いる 話（ids[1]）が 始まる（押しすぎ よけが とける まで まつ）
	for i in 40:
		await get_tree().process_frame
	await _tap("ui_accept")
	await _frames(3)
	if Game.episode.get("id", "") != ids[1]:
		_fail("select updown: 決定で 始まった 話が %s（右に 出て いた %s の はず）" % [Game.episode.get("id", ""), ids[1]])
	else:
		_info("select updown: ↑↓ from the start button change the case; Enter starts the case shown (%s)" % ids[1])
	Game.show_title()
	await get_tree().process_frame


## 行の 下の ひとこと：まだ 開いて いない 話が ある あいだは ひらきかた。「じゅんびちゅう」は ぜんぶ 開いた ときだけ
func _check_select_note() -> void:
	for case in [[[], true], [["ep01"], true], [["ep01", "ep02"], false]]:
		SaveData.reset()
		for id in case[0]:
			SaveData.record_clear(id)
		Game.show_episode_select()
		await _wait_focus()
		var s = Game.screen()
		var locked := false
		for id in EpisodeDB.ids():
			locked = locked or not SaveData.is_unlocked(id)
		if locked != case[1]:
			_fail("select note: しらべの セーブで 錠の 行が %s" % ("ない" if case[1] else "ある"))
			continue
		var text: String = s.list_note.text.replace(T.WJ, "") if s.list_note != null else ""
		if locked and (text.contains("じゅんびちゅう") or text != SelectScreen.NOTE_LOCKED):
			_fail("select note: 錠の 行が ある のに 下の ひとことが「%s」" % text)
		elif not locked and not EpisodeDB.SEASON_COMPLETE and text != SelectScreen.NOTE_MORE:
			_fail("select note: ぜんぶ 開いた のに 下の ひとことが「%s」" % text)
		if not s.fits():
			_fail("select note: 行・パネルが はみ出す")
	_info("select note: locked rows say how they open; 'じゅんびちゅう' only when all are open")


## つづきからの とき：いちばん 下の ボタンと パネルの わくの 内がわの あいだに BOTTOM_ROOM いじょうの あき
## （ボタンが いちばん 多い 形 ＝ つづきから・さいしょから・クイズに もういちど、と いちばん 長い ひとこと）
func _check_select_resume_room() -> void:
	for ep_id in EpisodeDB.ids():
		SaveData.reset()
		for id in EpisodeDB.ids():
			SaveData.record_clear(id)
		SaveData.data["episodes"][ep_id]["quiz"] = false
		SaveData.set_resume(ep_id, 1, "")
		Game.show_episode_select()
		await _wait_focus()
		await _frames(3)
		var s = Game.screen()
		if not s.main_is_resume or s.selected_id != ep_id:
			_fail("select room: %s が つづきからに ならない" % ep_id)
			continue
		var panel: Control = s._panel
		var sb: StyleBox = panel.get_theme_stylebox("panel")
		var inner_bottom: float = panel.get_global_rect().end.y - sb.get_margin(SIDE_BOTTOM)
		var lowest := 0.0
		for b in [s.main_btn, s.restart_btn, s.quiz_btn]:
			if b != null:
				lowest = maxf(lowest, (b as Control).get_global_rect().end.y)
		var room: float = inner_bottom - lowest
		if room < SelectScreen.BOTTOM_ROOM - 0.5 or not s.fits():
			_fail("select room: %s の つづきから：いちばん 下の ボタンと わくの あいだ %.0f px（%.0f px いじょうの はず）" % [ep_id, room, SelectScreen.BOTTOM_ROOM])
		else:
			_info("select room: %s resume, %.0f px under the lowest button" % [ep_id, room])


## むずかしさの ふだ：1〜3 の ことばが 字の 列（INFO_W）に 入る（いまの 話は みんな 1。あとの 話の ため）
func _check_difficulty_words() -> void:
	var s = SelectScreen.new()
	for lv in [1, 2, 3]:
		var chip: Control = s._difficulty_chip(lv)
		chip.theme = Game.theme
		var w: float = chip.get_combined_minimum_size().x
		var words: String = SelectScreen.DIFFICULTY[lv]
		if words == "" or w > SelectScreen.INFO_W:
			_fail("difficulty: むずかしさ %d の ふだ「%s」が %.0f px（字の 列 %.0f px に 入らない）" % [lv, words, w, SelectScreen.INFO_W])
		chip.free()
	s.free()
	_info("difficulty: chips for levels 1-3 fit the text column")


## タイトルの「きろくを けす」：2 回 すばやく タップ・決定 2 回・決定の おしっぱなし（はなすまで）・「けす」の みじかい タップ では
## けさない。「けす」を HOLD_SEC 秒 おしつづけると けす（指でも キーでも）
func _check_reset_hold() -> void:
	SaveData.reset()
	SaveData.record_clear("ep01")
	Game.show_title()
	await _frames(5)
	var t = Game.screen()
	if not (t is TitleScreen) or t.reset_button == null:
		_fail("reset: タイトルに「きろくを けす」が ない")
		return
	# 「きろくを けす」は あそぶ ボタン（はじめる・ずかん）から はなれて いる
	var rb: Rect2 = t.reset_button.get_global_rect()
	for b in t.find_children("*", "Button", true, false):
		if b != t.reset_button and b.is_visible_in_tree() and b.get_global_rect().grow(40).intersects(rb):
			_fail("reset: 「きろくを けす」が「%s」の 40 px いないに ある" % _ctl_name(b))
	# キー：はじめる ↓ ずかん ↓ タッチ ↓ きろくを けす、↑ で タッチへ もどる（大人が キーでも 行ける）
	await _frames(2)
	var first := get_viewport().gui_get_focus_owner()
	for i in 3:
		await _tap("ui_down")
	if get_viewport().gui_get_focus_owner() != t.reset_button:
		_fail("reset: はじめる から ↓ 3 回で「きろくを けす」に 行かない（%s）" % _ctl_name(get_viewport().gui_get_focus_owner()))
	await _tap("ui_up")
	if not (get_viewport().gui_get_focus_owner() is CheckButton):
		_fail("reset: 「きろくを けす」の ↑ が タッチそうさに 行かない")
	if first is Button:
		(first as Button).grab_focus()
	# 1) 指で 2 回 すばやく（同じ 所を 2 回）
	await _click_at(rb.get_center())
	await _click_at(rb.get_center())
	await _frames(2)
	if not SaveData.is_cleared("ep01") or Game.screen() != t:
		_fail("reset: 2 回 すばやく タップで きろくが きえた")
	if t.reset_dialog == null:
		_fail("reset: タップで かくにん画面が 出ない")
	else:
		var fo := get_viewport().gui_get_focus_owner()
		if not (fo is Button) or fo == t.reset_yes or not t.reset_dialog.is_ancestor_of(fo):
			_fail("reset: かくにん画面の フォーカスが「やめる」で ない（%s）" % _ctl_name(fo))
		if t.reset_yes.get_global_rect().has_point(rb.get_center()):
			_fail("reset: 「けす」が「きろくを けす」を 押した 指の 下に ある")
		t._close_reset()
		await _frames(2)
	# 2) 決定 2 回（「きろくを けす」に フォーカス）
	t.reset_button.grab_focus()
	await _tap("ui_accept")
	await _tap("ui_accept")
	await _frames(2)
	if not SaveData.is_cleared("ep01"):
		_fail("reset: 決定 2 回で きろくが きえた")
	if t.reset_dialog != null:
		t._close_reset()
	# 3) 決定の おしっぱなし：「きろくを けす」で おして、はなさず 2 秒（くりかえしの 入力も 送る）
	t.reset_button.grab_focus()
	var ev := InputEventAction.new()
	ev.action = "ui_accept"
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	for i in 120:
		var echo := InputEventKey.new()
		echo.keycode = KEY_ENTER
		echo.physical_keycode = KEY_ENTER
		echo.pressed = true
		echo.echo = true
		Input.parse_input_event(echo)
		Input.flush_buffered_events()
		await get_tree().process_frame
	var up := InputEventAction.new()
	up.action = "ui_accept"
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	await _frames(2)
	if not SaveData.is_cleared("ep01") or Game.screen() != t:
		_fail("reset: 決定の おしっぱなしで きろくが きえた")
	if t.reset_dialog == null:
		t.reset_button.grab_focus()
		await _tap("ui_accept")
	if t.reset_dialog == null or t.reset_yes == null:
		_fail("reset: かくにん画面が 出ない")
		return
	# 4)「けす」の みじかい タップ（0.3 秒）：けさない。輪は 0 に もどる
	var yc: Vector2 = t.reset_yes.get_global_rect().get_center()
	await _mouse_button(yc, true)
	await _frames(18)
	if t.hold_t <= 0.0:
		_fail("reset: 「けす」を おしても 輪が うまりはじめない")
	await _mouse_button(yc, false)
	await _frames(2)
	if not SaveData.is_cleared("ep01") or not is_instance_valid(t) or Game.screen() != t:
		_fail("reset: 「けす」の みじかい タップ（0.3 秒）で きろくが きえた")
		return
	if t.hold_t != 0.0:
		_fail("reset: 「けす」を はなしても 輪が 0 に もどらない（%.2f）" % t.hold_t)
	# 4b)「けす」を おした まま たてに して、しらせの あいだに はなし、よこに もどす：けさない（キーと 指）。
	# はなした 入力は しらせが うけとるので、タイトルは 止まった ときに ながおしを やめて いないと いけない
	for how in ["key", "finger"]:
		if how == "key":
			t.reset_yes.grab_focus()
			var hd := InputEventAction.new()
			hd.action = "ui_accept"
			hd.pressed = true
			Input.parse_input_event(hd)
			Input.flush_buffered_events()
		else:
			await _mouse_button(yc, true)
		await _frames(10)
		if t.hold_t <= 0.0:
			_fail("reset upright: %s で「けす」を おしても 輪が うまりはじめない" % how)
		await _upright_on()
		if how == "key":
			var hu := InputEventAction.new()
			hu.action = "ui_accept"
			hu.pressed = false
			Input.parse_input_event(hu)
			Input.flush_buffered_events()
			await get_tree().process_frame
		else:
			await _mouse_button(yc, false)
		await _upright_off()
		await _frames(int(TitleScreen.HOLD_SEC * 60.0) + 20)
		if not SaveData.is_cleared("ep01") or not is_instance_valid(t) or Game.screen() != t:
			_fail("reset upright: %s で「けす」を おした まま たてに して はなし、よこに もどすと きろくが きえた" % how)
			return
		if t.hold_t != 0.0:
			_fail("reset upright: %s：しらせの あと 輪が 0 に もどらない（%.2f）" % [how, t.hold_t])
		if how == "finger":
			# よこに もどった あとの はじめの おしこみで 輪が うまりはじめる（ボタンが「おされた まま」を おぼえて いない）
			await _mouse_button(yc, true)
			await _frames(10)
			var filled: float = t.hold_t
			await _mouse_button(yc, false)
			await _frames(2)
			if filled <= 0.0:
				_fail("reset upright: よこに もどった あと「けす」を おしても 輪が うまらない（はじめの 1 回が とどかない）")
	_info("reset upright: holding けす while the notice comes and releasing under it keeps the save (key and finger)")
	# 5) 指で おしつづける：HOLD_SEC 秒で けす
	await _mouse_button(yc, true)
	await _frames(int(TitleScreen.HOLD_SEC * 60.0) + 10)
	await _mouse_button(yc, false)
	await _frames(3)
	if SaveData.is_cleared("ep01") or Game.screen() == t:
		_fail("reset: 「けす」を %.1f 秒 おしつづけても けせない" % TitleScreen.HOLD_SEC)
	# 6) キーで おしつづける
	SaveData.record_clear("ep01")
	Game.show_title()
	await _frames(5)
	t = Game.screen()
	t._confirm_reset()
	await _frames(2)
	t.reset_yes.grab_focus()
	var kd := InputEventAction.new()
	kd.action = "ui_accept"
	kd.pressed = true
	Input.parse_input_event(kd)
	Input.flush_buffered_events()
	await _frames(int(TitleScreen.HOLD_SEC * 60.0) + 10)
	var ku := InputEventAction.new()
	ku.action = "ui_accept"
	ku.pressed = false
	Input.parse_input_event(ku)
	Input.flush_buffered_events()
	await _frames(3)
	if SaveData.is_cleared("ep01"):
		_fail("reset: 「けす」で 決定を おしつづけても けせない")
	else:
		_info("reset: 2 quick taps, double Enter, held Enter and a short tap keep the save; a %.1f s hold erases (finger and key)" % TitleScreen.HOLD_SEC)


## 画面（1280×720）の 点 → 窓の 点（ヘッドレスの 窓は 64×64。入力は 窓の 座標で 入れる）
func _to_window(p: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * p


func _mouse_button(p: Vector2, down: bool) -> void:
	p = _to_window(p)
	var mm := InputEventMouseMotion.new()
	mm.position = p
	mm.global_position = p
	Input.parse_input_event(mm)
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = down
	mb.position = p
	mb.global_position = p
	Input.parse_input_event(mb)
	Input.flush_buffered_events()
	await get_tree().process_frame


func _click_at(p: Vector2) -> void:
	await _mouse_button(p, true)
	await _mouse_button(p, false)


## たての 窓の しらせ：出ると 止まり（ツリーの 一時停止・画面の 入れものの 処理）、入力は 下に とどかない。
## よこに もどると 前の ようす（画面・フォーカス・ポーズ）に もどり、押して いた キー・スティックは はなれた ことに なる
func _check_upright_notice() -> void:
	var rn = Game.rotate_notice
	if rn == null:
		_fail("upright: しらせ（Game.rotate_notice）が ない")
		return
	rn.force = -1
	rn.refresh()
	if rn.shown:
		_fail("upright: テストの 窓（%s）で しらせが 出た" % get_window().size)
	# --- 流れの 画面（カルテえらび）
	SaveData.reset()
	SaveData.record_clear("ep01")
	Game.show_episode_select()
	await _wait_focus()
	var s = Game.screen()
	# フォーカスは 行に（画面が はじめに えらぶ 主ボタンで ない 所。もどしが 画面の 見はりで なく しらせの しごとだと わかる）
	await _tap("ui_left")
	var fo := get_viewport().gui_get_focus_owner()
	var sel: String = s.selected_id
	if fo == s.main_btn or not (fo is Button):
		_fail("upright: しらべの 前：← で 行に 行かない（%s）" % _ctl_name(fo))
	# キーを 押した まま たてに した（move_* は タッチの ボタンも 一時停止で はなすので、dash でも 見る）
	Input.action_press("move_up")
	Input.action_press("dash")
	await _upright_on()
	for a in ["move_up", "dash"]:
		if Input.is_action_pressed(a):
			_fail("upright: しらせが 出ても 押して いた キー（%s）が おされた まま" % a)
	if not rn.shown or not get_tree().paused or Game.ui_layer.process_mode != Node.PROCESS_MODE_DISABLED or Game.overlay_layer.process_mode != Node.PROCESS_MODE_DISABLED:
		_fail("upright: しらせが 出ても 止まらない（shown %s paused %s）" % [rn.shown, get_tree().paused])
	var view: Control = rn.get_node_or_null("RotateNotice")
	if view == null or not view.get_global_rect().encloses(get_viewport().get_visible_rect()):
		_fail("upright: しらせが 画面いっぱいで ない")
	var lab: Label = view.find_child("RotateText", true, false) if view != null else null
	if lab == null or lab.text.replace(T.WJ, "") != rn.TEXT:
		_fail("upright: 「よこに してね」が 出ない")
	var tab: Dictionary = view.get_meta("ui_drawn", {}) if view != null else {}
	if not tab.has("tablet") or not view.get_global_rect().encloses(tab["tablet"]):
		_fail("upright: タブレットの 絵が 描かれて いない・はみ出す")
	await _tap("ui_up")
	await _tap("ui_accept")
	if Game.screen() != s or s.selected_id != sel or get_viewport().gui_get_focus_owner() != fo:
		_fail("upright: しらせの あいだに キーが 下の 画面に とどいた")
	# しらせの あいだに フォーカスを はずす（ブラウザで 窓の 外を おした など）：よこに もどすと しらせが 元へ もどす
	get_viewport().gui_release_focus()
	await _upright_off()
	if rn.shown or get_tree().paused or Game.ui_layer.process_mode != Node.PROCESS_MODE_ALWAYS or Game.overlay_layer.process_mode != Node.PROCESS_MODE_ALWAYS:
		_fail("upright: よこに もどしても もとに もどらない（paused %s）" % get_tree().paused)
	if Game.screen() != s or get_viewport().gui_get_focus_owner() != fo:
		_fail("upright: よこに もどした あと 画面か フォーカスが ちがう（%s）" % _ctl_name(get_viewport().gui_get_focus_owner()))
	# --- 遊んで いる 場面：タッチの スティックを ひだりへ たおした まま たてに して もどす。船は ひとりで まがらない
	SaveData.set_setting("touch", "on")
	Game.start_stage("mouth")
	for i in 600:
		if Game.level != null and Game.level.started:
			break
		await get_tree().physics_frame
	for i in 200:   # はじめの ひとこと（はじめの 安全な 秒）を まつ 必要は ない：まがるかを 見る だけ
		await get_tree().physics_frame
		if i > 30:
			break
	var tc = Game.touch_controls
	if tc == null or not tc.visible:
		_fail("upright: タッチの ボタンが 出て いない")
	else:
		var home: Vector2 = tc._stick_home()
		var t1 := InputEventScreenTouch.new()
		t1.index = 0
		t1.pressed = true
		t1.position = _to_window(home)
		Input.parse_input_event(t1)
		var dr := InputEventScreenDrag.new()
		dr.index = 0
		dr.position = _to_window(home + Vector2(-80, 0))
		dr.relative = _to_window(Vector2(-80, 0)) - _to_window(Vector2.ZERO)
		Input.parse_input_event(dr)
		Input.flush_buffered_events()
		await get_tree().physics_frame
		if not Input.is_action_pressed("move_left"):
			_fail("upright: しらべの 前：スティックで ひだりが おされない")
		await _upright_on()
		if not get_tree().paused or Input.is_action_pressed("move_left"):
			_fail("upright: 場面で しらせが 出ても 止まらないか、ひだりが おされた まま")
		# しらせの あいだの キー（ポーズ・決定）は 下に とどかない
		await _tap("pause")
		await _tap("action")
		if Game.overlay_layer.get_node_or_null("PauseMenu") != null:
			_fail("upright: しらせの あいだの ポーズの キーで ポーズが 開いた")
		await _upright_off()
		# 指は まだ 画面に ある（もう いちど うごかす）。しらせの 前の 指は もう スティックで ない
		var dr2 := InputEventScreenDrag.new()
		dr2.index = 0
		dr2.position = _to_window(home + Vector2(-90, 0))
		dr2.relative = _to_window(Vector2(-10, 0)) - _to_window(Vector2.ZERO)
		Input.parse_input_event(dr2)
		Input.flush_buffered_events()
		var p = Game.level.player
		var h0: Vector3 = p.heading
		for i in 40:
			await get_tree().physics_frame
		if get_tree().paused:
			_fail("upright: 遊んで いた 場面が よこに もどしても 止まった まま")
		if Input.is_action_pressed("move_left") or h0.angle_to(p.heading) > 0.05:
			_fail("upright: よこに もどした あと 船が ひとりで まがる（%.2f rad）" % h0.angle_to(p.heading))
		var t2 := InputEventScreenTouch.new()
		t2.index = 0
		t2.pressed = false
		t2.position = _to_window(home)
		Input.parse_input_event(t2)
		Input.flush_buffered_events()
	# --- ポーズ中：ポーズの まま もどる。フォーカスも ポーズの ボタン
	Game.toggle_pause()
	await _frames(3)
	var pm = Game.overlay_layer.get_node_or_null("PauseMenu")
	var pfo := get_viewport().gui_get_focus_owner()
	await _upright_on()
	get_viewport().gui_release_focus()
	await _upright_off()
	if not get_tree().paused or Game.overlay_layer.get_node_or_null("PauseMenu") != pm or get_viewport().gui_get_focus_owner() != pfo:
		_fail("upright: ポーズ中に たて → よこ で ポーズが とけたか フォーカスが ちがう")
	else:
		_info("upright: notice fills the window and pauses; wide again gives back screen, focus and pause state; stick released")
	Game.toggle_pause()
	SaveData.set_setting("touch", "off")
	Game.unload_level()
	Game.show_title()
	await get_tree().process_frame


func _upright_on() -> void:
	Game.rotate_notice.force = 1
	Game.rotate_notice.refresh()
	await _frames(3)


func _upright_off() -> void:
	Game.rotate_notice.force = -1
	Game.rotate_notice.refresh()
	await _frames(3)


## ポーズの 音の 大きさ：← → で 1 だん、指で「＋」「−」「ぼう」。フォーカスの 順は つづける→やりなおす→カルテえらびへ→おと→タッチ
func _check_pause_volume() -> void:
	SaveData.set_setting("volume", 0.4)
	Game.start_stage("mouth")
	for i in 600:
		if Game.level != null and Game.level.started:
			break
		await get_tree().physics_frame
	Game.toggle_pause()
	await _frames(3)
	var pm = Game.overlay_layer.get_node_or_null("PauseMenu")
	if pm == null or pm.volume == null:
		_fail("pause volume: ポーズに 音の 行が ない")
		return
	var v = pm.volume
	if v.level != 2:
		_fail("pause volume: セーブの 0.4 が 2 だんに ならない（%d）" % v.level)
	# フォーカスの 順：つづける から ↓ 3 回で おと、もう 1 回で タッチ
	for i in 3:
		await _tap("ui_down")
	if get_viewport().gui_get_focus_owner() != v:
		_fail("pause volume: ↓ 3 回で おとに 行かない（%s）" % _ctl_name(get_viewport().gui_get_focus_owner()))
	await _tap("ui_right")
	await _tap("ui_right")
	if v.level != 4 or absf(float(SaveData.setting("volume", 0.0)) - 0.8) > 0.01 or get_viewport().gui_get_focus_owner() != v:
		_fail("pause volume: → 2 回で 4 だん・0.8 に ならない（%d・%s）" % [v.level, SaveData.setting("volume", 0.0)])
	await _tap("ui_left")
	if v.level != 3:
		_fail("pause volume: ← で 1 だん さがらない")
	var z: Dictionary = v.zones()
	var gx: Transform2D = v.get_global_transform()
	await _click_at(gx * (z["plus"] as Rect2).get_center())
	if v.level != 4:
		_fail("pause volume: 指で「＋」を 押しても あがらない（%d）" % v.level)
	await _click_at(gx * (z["minus"] as Rect2).get_center())
	await _click_at(gx * (z["minus"] as Rect2).get_center())
	if v.level != 2:
		_fail("pause volume: 指で「−」を 2 回 押しても 2 だんに ならない（%d）" % v.level)
	await _click_at(gx * (z["bar4"] as Rect2).get_center())
	if v.level != 5:
		_fail("pause volume: いちばん 右の ぼうを 押しても 5 だんに ならない（%d）" % v.level)
	# 指の 大きさ：「−」「＋」は 44 px いじょう
	for k in ["minus", "plus"]:
		if (z[k] as Rect2).size.x < 44.0 or (z[k] as Rect2).size.y < 44.0:
			_fail("pause volume: 「%s」が 小さい（%s）" % [k, (z[k] as Rect2).size])
	await _tap("ui_down")
	if not (get_viewport().gui_get_focus_owner() is CheckButton):
		_fail("pause volume: おとの ↓ が タッチそうさに 行かない")
	else:
		_info("pause volume: arrows and finger change the volume in 5 steps; focus order kept")
	Game.toggle_pause()
	SaveData.set_setting("volume", 0.0)
	Sfx.set_volume(0.0)
	Game.unload_level()


# ---------------------------------------------------------------- 見なおし 3 の パック B（ひとつの 入力の 子を おわりまで）
## 1 つの 入口（--stage= の 場所だけ 回す）
func _check_one_input_pack() -> void:
	_check_ep02_fire_hint_data()
	if _only_place == "" or _only_place == "intestine":
		await _check_tube_end_line()
		await _check_tube_lead_finish()
	if _only_place == "" or _only_place == "stomach":
		await _check_exit_lead()
		await _check_ep02_fire_hint()


## 2 話の い（胃）の ヒントに うちかたの できごとの ヒント（"on": "aim"・"unless": "shot"・タッチの 文・2 回めの みじかい 文）が
## あり、ピロリきんの 名前を 言う
func _check_ep02_fire_hint_data() -> void:
	var where := "ep02 stomach fire hint data"
	var found := {}
	for h in EpisodeDB.get_episode("ep02")["scenes"][2]["hints"]:
		if String(h.get("on", "")) == "aim":
			found = h
	if found.is_empty():
		_fail("%s：\"on\": \"aim\" の ヒントが ない" % where)
		return
	var miss := []
	for k in ["again", "text_touch", "again_text", "again_text_touch"]:
		if not found.has(k):
			miss.append(k)
	if String(found.get("unless", "")) != "shot":
		miss.append("unless: shot")
	if not String(found["text"]).contains("ピロリきん") or not String(found.get("text_touch", "")).contains("ピロリきん"):
		miss.append("ピロリきんの 名前")
	if not miss.is_empty():
		_fail("%s：%s が ない" % [where, ", ".join(PackedStringArray(miss))])
	else:
		_info("%s：ある" % where)


## くだの おくの しらせ（Level.tube_end_text）：のこって いる ものを 言う・文の きまり・ふきだしで 1 行（キーと タッチ、
## しょうちょうの ミッション 1 つずつ と けっかんの おうえん）。のこりが 無い ときは 前の 文
func _check_tube_end_line() -> void:
	var where := "tube end line"
	var lvl: Level = null
	var bad := 0
	# [ミッションの ようす, キーの 文の はじめ, タッチの 文の はじめ]
	var cases := [["collect", "えいようが あと 6こ", "えいよう あと 6こ"], ["deliver", "じゅうもうに とどけよう", "じゅうもうに とどけよう"],
		["cheer", "ぜんだまきんが あと 1ぴき", "ぜんだまきん あと 1ぴき"]]
	for touch in [false, true]:
		SaveData.reset()
		SaveData.set_setting("volume", 0.0)
		SaveData.set_setting("touch", "on" if touch else "off")
		Game.start_episode("ep03", "scene", 3)
		lvl = Game.level
		while not lvl.started:
			await get_tree().physics_frame
		var cm = lvl._mission("collect")
		var dm = lvl._mission("deliver")
		var zm = lvl._mission("cheer")
		for c in cases:
			if c[0] == "deliver":
				cm.current = cm.count
				cm.done = true
				lvl.player.inventory.append("nutrient")
			elif c[0] == "cheer":
				lvl.player.inventory.clear()
				dm.current = dm.count
				dm.done = true
				zm.current = zm.count - 1
			var t: String = lvl.tube_end_text(touch)
			var probs := EpisodeDB.text_problems(t)
			var n: int = Game.hud.msg_lines(t)   # いまの はば（タッチは 720）で
			var ok: bool = t.begins_with(c[2] if touch else c[1]) and probs.is_empty() and n == 1 and Level.is_tube_end_line(t) \
					and (not touch or t.contains("まるを "))   # タッチは スティックを「まる」と 名ざす（「まるで」は「〜の ようだ」と 読める）
			var got := "%s %s touch=%s：「%s」%d 行 %s" % [where, c[0], touch, t, n, " ".join(PackedStringArray(probs))]
			if not ok:
				bad += 1
				_fail(got + "（のこりを 言う・1 行・文の きまり）")
			else:
				_info(got)
		for t in [Level.TUBE_PAST_GOAL_TEXT]:
			if Game.hud.msg_lines(t) != 1 or not EpisodeDB.text_problems(t).is_empty():
				_fail("%s touch=%s：「%s」（1 行・文の きまり）" % [where, touch, t])
		zm.current = zm.count
		zm.done = true
		if lvl.tube_end_text(false) != Level.TUBE_END_TEXT:
			_fail("%s：のこりが 無い ときは 前の 文（%s）" % [where, lvl.tube_end_text(false)])
		if not touch:
			Game.unload_level()
			await get_tree().process_frame
	SaveData.set_setting("touch", "off")
	# ひらいた ゴールを とおりすぎた ↑ だけの 船（おくの ふたの 前）は ゴールの 手前へ もどって おわる（Level._check_past_goal）
	for m in lvl.missions:
		if not m.is_reach():
			m.current = m.count
			m.done = true
	lvl._update_goal_lock()
	var endp: Vector3 = lvl.path.sample(lvl.path.total - 1.0)["position"]
	lvl.player.global_position = endp + Vector3.UP * 1.0
	lvl.player.velocity = Vector3.ZERO
	lvl.camera.snap_to_target()
	Input.action_press("move_up")
	var t0 := lvl.elapsed
	while is_instance_valid(lvl) and lvl.elapsed < t0 + 20.0 and not lvl.finished:
		await get_tree().physics_frame
	Input.action_release("move_up")
	var got := "%s past goal：%s %.1f 秒・もどした %d 回" % [where, "おわった" if lvl.finished else "おわらない", lvl.elapsed - t0, lvl.past_goal_backs]
	if not lvl.finished or lvl.past_goal_backs < 1:
		_fail(got + "（ゴールを とおりすぎた 船を ゴールの 手前へ もどす）")
	else:
		_info(got)
	Game.unload_level()
	await get_tree().process_frame
	await _start_place_wait("vessel", 1)
	var vt: String = Game.level.tube_end_text(false)
	if not vt.begins_with("せっけっきゅうが あと 5こ") or Game.hud.msg_lines(vt) != 1 or not EpisodeDB.text_problems(vt).is_empty():
		_fail("%s vessel：「%s」" % [where, vt])
	else:
		_info("%s vessel：「%s」" % [where, vt])
	Game.unload_level()
	await get_tree().process_frame


## しょうちょう（3 話の 場面 3）：↑ だけ・↑＋うつ の 船が TUBE_LEAD_FINISH 秒 いないに おわる（1 しゅうめで のこした ものへ、
## はじめへ はこんだ あと Level._tube_lead が よせる）。はこぶのは 2 回まで。乱数 3 つ
const TUBE_LEAD_FINISH := 90.0
func _check_tube_lead_finish() -> void:
	for plan in ["up", "up+action"]:
		for sd in [1, 2, 3]:
			SaveData.reset()
			SaveData.set_setting("volume", 0.0)
			SaveData.set_setting("touch", "off")
			seed(sd)
			Game.start_episode("ep03", "scene", 3)
			var lvl: Level = Game.level
			while not lvl.started:
				await get_tree().physics_frame
			Input.action_press("move_up")
			if plan == "up+action":
				Input.action_press("action")
			var led := 0.0
			while is_instance_valid(lvl) and lvl.elapsed < TUBE_LEAD_FINISH + 5.0 and not lvl.finished:
				await get_tree().physics_frame
				if lvl.tube_lead_on:
					led += get_physics_process_delta_time()
			Input.action_release("move_up")
			Input.action_release("action")
			var got := "tube lead ep03:3 %s seed %d：%s %.1f 秒・はこんだ %d 回・よせた %.1f 秒" % [plan, sd, "おわった" if lvl.finished else "おわらない", lvl.elapsed, lvl.tube_end_backs, led]
			if not lvl.finished or lvl.elapsed > TUBE_LEAD_FINISH or lvl.tube_end_backs > 2:
				_fail(got + "（%.0f 秒 いないに おわる・はこぶのは 2 回まで）" % TUBE_LEAD_FINISH)
			elif lvl.tube_end_backs > 0 and led < 0.5:
				_fail(got + "（はこんだ のに よせて いない：この しらべが よせを 見て いない）")
			else:
				_info(got)
			Game.unload_level()
			await get_tree().process_frame


## い（胃）の ゴールが ひらいた あと：↑ だけ（3 話）・↑＋うつ（2 話）の 船を ゴールへ みちびく（Level._exit_lead）。
## 16 の 向きから 30 びょう：いけに 入らない・20 びょう いないに おわる。← を 0.5 秒 おすと はなし、LEAD_RESUME 秒で また
func _check_exit_lead() -> void:
	var where := "exit lead"
	var worst := 0.0
	var fails := 0
	for ep in [["ep03", "up"], ["ep02", "up+action"]]:
		for i in 16:
			SaveData.reset()
			SaveData.set_setting("volume", 0.0)
			SaveData.set_setting("touch", "off")
			seed(1)
			Game.start_episode(ep[0], "scene", 2)
			var lvl: Level = Game.level
			while not lvl.started:
				await get_tree().physics_frame
			for m in lvl.missions:
				if not m.is_reach():
					m.current = m.count
					m.done = true
			lvl._update_goal_lock()
			var p = lvl.player
			p.heading = p.heading.rotated(Vector3.UP, deg_to_rad(22.5 * i)).normalized()
			lvl.camera.snap_to_target()
			Input.action_press("move_up")
			if ep[1] == "up+action":
				Input.action_press("action")
			var pools := 0
			var inside := false
			var t0 := lvl.elapsed
			var led := 0.0
			while is_instance_valid(lvl) and lvl.elapsed < t0 + 30.0 and not lvl.finished:
				await get_tree().physics_frame
				if lvl.exit_lead_on:
					led += get_physics_process_delta_time()
				var now := false
				for c in lvl.get_children():
					if c is HazardPool and Vector2(p.global_position.x - c.global_position.x, p.global_position.z - c.global_position.z).length() < float(c.radius):
						now = true
				if now and not inside:
					pools += 1
				inside = now
			Input.action_release("move_up")
			Input.action_release("action")
			var took: float = lvl.elapsed - t0
			worst = maxf(worst, took if lvl.finished else 99.0)
			if not lvl.finished or took > 20.0 or pools > 0 or led < 0.5:
				fails += 1
				_fail("%s %s 向き %.1f：%s %.1f 秒・いけに %d 回・みちびいた %.1f 秒（20 びょう いない・いけ 0）" % [where, ep[0], 22.5 * i, "おわった" if lvl.finished else "おわらない", took, pools, led])
			Game.unload_level()
			await get_tree().process_frame
	if fails == 0:
		_info("%s：32 本 ぜんぶ いけに 入らず おわった（いちばん おそい %.1f 秒）" % [where, worst])
	# ← で はなす
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "off")
	Game.start_episode("ep03", "scene", 2)
	var lv: Level = Game.level
	while not lv.started:
		await get_tree().physics_frame
	for m in lv.missions:
		if not m.is_reach():
			m.current = m.count
			m.done = true
	lv._update_goal_lock()
	Input.action_press("move_up")
	for i in 30:
		await get_tree().physics_frame
	var on_up: bool = lv.exit_lead_on
	Input.action_press("move_left")
	for i in 6:
		await get_tree().physics_frame
	var on_left: bool = lv.exit_lead_on
	Input.action_release("move_left")
	for i in 30:
		await get_tree().physics_frame
	var on_soon: bool = lv.exit_lead_on
	for i in int(Level.LEAD_RESUME * 60.0) + 10:
		await get_tree().physics_frame
	var on_later: bool = lv.exit_lead_on or lv.finished
	Input.action_release("move_up")
	var got2 := "%s ←：↑ %s・← の あいだ %s・はなして 0.5 秒 %s・%.1f 秒 %s" % [where, on_up, on_left, on_soon, Level.LEAD_RESUME + 0.2, on_later]
	if not on_up or on_left or on_soon or not on_later:
		_fail(got2 + "（↑ で みちびき、← で はなし、LEAD_RESUME 秒で また）")
	else:
		_info(got2)
	Game.unload_level()
	await get_tree().process_frame


## 2 話の い（胃）、↑ だけ 60 びょう：うちかたの ヒントは ピロリきんが まえに 入って（Level._aim_now。ふきだしが あいて いる
## コマ）2 秒 いないに 出て、出た コマに ピロリきんが まえに 見えて いる。うったら もう 出ない
func _check_ep02_fire_hint() -> void:
	var where := "ep02 stomach fire hint"
	var fire := ""
	for h in EpisodeDB.get_episode("ep02")["scenes"][2]["hints"]:
		if String(h.get("on", "")) == "aim":
			fire = String(h["text"])
	for plan in ["up", "shoot"]:
		SaveData.reset()
		SaveData.set_setting("volume", 0.0)
		SaveData.set_setting("touch", "off")
		seed(1)
		Game.start_episode("ep02", "scene", 2)
		var lvl: Level = Game.level
		while not lvl.started:
			await get_tree().physics_frame
		_said.clear()
		Input.action_press("move_up")
		var first_aim := -1.0
		var said_at := -1.0
		var seen_then := false
		var n_before := 0
		while lvl.elapsed < 60.0 and not lvl.finished:
			if plan == "shoot" and lvl.elapsed > 3.0 and lvl.shots == 0:
				Input.action_press("action")
			elif plan == "shoot" and lvl.shots > 0:
				Input.action_release("action")
			await get_tree().physics_frame
			# ふきだしが あいて いる コマから 数える（はじめの ひとことの 上には 出さない：Game.hud_busy()。2 話は 3.5 秒に
			# ピロリきんが まえに 来るが、はじめの ひとことが 出て いる）
			if first_aim < 0.0 and lvl._aim_now() != null and not Game.hud_busy():
				first_aim = lvl.elapsed
			if said_at < 0.0:
				for s2 in _said:
					if s2[1] == fire:
						said_at = lvl.elapsed
						seen_then = lvl._aim_now() != null
						n_before = 0 if lvl.shots == 0 else 1
		Input.action_release("move_up")
		Input.action_release("action")
		var got := "%s %s：まえに %.1f 秒・ヒント %.1f 秒（見えて %s）・うった %d" % [where, plan, first_aim, said_at, seen_then, lvl.shots]
		if plan == "up":
			if first_aim < 0.0:
				_fail(got + "（ピロリきんが まえに 来ない：この しらべが 何も 見て いない）")
			elif said_at < 0.0 or said_at - first_aim > 2.0 or not seen_then:
				_fail(got + "（まえに 来て 2 秒 いないに、見えて いる コマで）")
			else:
				_info(got)
		else:
			if said_at >= 0.0 and n_before > 0:
				_fail(got + "（うった あとに うちかたを 言った）")
			else:
				_info(got)
		Game.unload_level()
		await get_tree().process_frame


# ---------------------------------------------------------------- タッチの 子（見なおし 3 の 4・10・12・14）
func _check_touch_pack() -> void:
	if _only_place == "" or _only_place == "mouth":
		await _check_stick_nudge(true)
		await _check_stick_nudge(false)
		await _check_parked_reminders()
		await _check_guide_yield(false)
		await _check_guide_yield(true)
		await _check_guide_yield_up(false)
		await _check_guide_yield_up(true)
		for fr in [5, 15, 30]:
			await _check_guide_yield_hud(false, fr)
			await _check_guide_yield_hud(true, fr)
		await _check_sign_tall()
		await _check_mini_shot_key()
		await _check_guide_calm()
		await _check_shot_fade()
	await _check_shot_offer()


## ボタンだけ たたく 子（タッチ。スティックを さわらない）：10 秒 いないに タッチの うごかしかたの ひとこと（場所の
## "unless": "steered" の ヒントの "text_touch"）が 1 回、スティックの 手本の まる（ゴースト）が 出つづけ、スティックを
## うごかすと きえる。キーボード（touch = false）では 何も かわらない（その ひとことは 出ない）
func _check_stick_nudge(touch: bool) -> void:
	var lvl := await _hp_start("ep01", 0, false, touch)
	var where := "stick nudge %s" % ("touch" if touch else "keys")
	var tc = Game.touch_controls
	tc.stick_used = false   # まえの しらべで スティックを つかった（この あそびの あいだ おぼえる）
	var want := ""
	for h in lvl.stage.get("hints", []):
		if String(h.get("unless", "")) == "steered":
			want = String(h.get("text_touch", ""))
	var ghost_frames := 0
	var frames := 0
	var t := 0.0
	while t < 12.0:
		var k := fmod(t, 1.5)
		if k < 0.2:
			Input.action_press("action")
		else:
			Input.action_release("action")
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		frames += 1
		if touch and tc.ghost_on:
			ghost_frames += 1
	Input.action_release("action")
	var said_at := -1.0
	for s2 in _said:
		if s2[1] == want and said_at < 0.0:
			said_at = 1.0
	var got := "%s：ひとこと %d 回（%.1f 秒）・ゴースト %d／%d コマ・うった %d" % [where, lvl.stick_nudges, lvl.stick_nudge_t, ghost_frames, frames, lvl.shots]
	if touch:
		if lvl.stick_nudges != 1 or lvl.stick_nudge_t < 0.0 or lvl.stick_nudge_t > 10.0 or said_at < 0.0:
			_fail(got + "（10 秒 いないに 1 回「%s」）" % want)
		elif ghost_frames < frames - 2:
			_fail(got + "（スティックを さわる まで ゴーストが 出て いない）")
		else:
			_info(got)
		for pr in EpisodeDB.text_problems(want):
			_fail("%s：文「%s」: %s" % [where, want, pr])
		if Game.hud.msg_lines(want) > 2:
			_fail("%s：文「%s」が %d 行" % [where, want, Game.hud.msg_lines(want)])
		# スティックを うごかすと ゴーストは きえて、もう 出ない
		await _hold(["move_up"], 0.3)
		await _sim_wait(0.5)
		if tc.ghost_on or not tc.stick_used:
			_fail("%s：スティックを うごかしても ゴーストが きえない" % where)
	else:
		if lvl.stick_nudges != 0:
			_fail(got + "（キーボードでは 言わない）")
		else:
			_info(got)
	Game.unload_level()
	await get_tree().process_frame


## みちびきで てきの 前に とまって うたない 子（タッチ、↑ だけ）：うちかたの ヒントが 15 秒より あかずに くりかえし、
## とまって いる あいだ おくすりの ボタンが ふくらみ、矢印は てきの 画面の 四角の 上（ふきだしが あれば よこ）で、てきの 顔にも
## ふきだしにも かからない。1 回 うつと もう 言わない
func _check_parked_reminders() -> void:
	var lvl := await _hp_start("ep01", 0, true, true)
	var where := "parked reminders"
	var tc = Game.touch_controls
	var fire_texts := []
	for h in lvl.stage.get("hints", []):
		if String(h.get("on", "")) == "aim":
			fire_texts = [String(h.get("text_touch", h["text"])), String(h.get("again_text_touch", h.get("again_text", "")))]
	var times: Array[float] = []
	var seen := {}
	var pulse_frames := 0
	var over_frames := 0
	var over_bad := 0
	var parked_frames := 0
	var t := 0.0
	Input.action_press("move_up")
	while t < 75.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		for s2 in _said:
			if fire_texts.has(s2[1]) and not seen.has(s2[0]):
				seen[s2[0]] = true
				times.append(lvl.elapsed)
		if lvl.lead_parked_now():
			parked_frames += 1
			if tc.pulse > 0.3:
				pulse_frames += 1
			var p = lvl.player
			if p.arrow_over and p.arrow.visible:
				over_frames += 1
				var e: Node3D = lvl.lead_parked_enemy()
				var cam := get_viewport().get_camera_3d()
				if e != null and cam != null:
					var box: Rect2 = e.screen_box(cam)
					# 矢印の 四角が てきの 顔（画面の 四角）にも ピコの ふきだしにも かからない（ふきだしの 下に かくれた 矢印は
					# 見えない：ながい ヒントの ふきだしが てきの すぐ 上に 来る）
					var ah: float = p.ARROW_HALF * get_viewport().get_visible_rect().size.y
					var arr := Rect2(p.turn_spot - Vector2(ah, ah), Vector2(ah, ah) * 2.0)
					var msg: Rect2 = Game.hud.msg_rect()
					if (box.has_area() and arr.intersects(box)) or (msg.has_area() and arr.intersects(msg)):
						over_bad += 1
	var gaps := []
	var worst := 0.0
	for i in range(1, times.size()):
		gaps.append(snappedf(times[i] - times[i - 1], 0.1))
		worst = maxf(worst, times[i] - times[i - 1])
	var tail := 75.0 - (times[-1] if not times.is_empty() else 0.0)
	var got := "%s：ヒント %s 秒（あいだ %s）・とまって %d コマ・ふくらみ %d・てきの 上の 矢印 %d（顔に かかる %d）" % [where, times, gaps, parked_frames, pulse_frames, over_frames, over_bad]
	if times.size() < 4 or worst > 15.0 or tail > 15.0:
		_fail(got + "（とまって いる あいだ 15 秒 いないごとに）")
	elif parked_frames == 0 or pulse_frames < parked_frames / 4:
		_fail(got + "（とまって いる あいだ ボタンが ふくらまない）")
	elif over_frames < parked_frames / 2 or over_bad > 0:
		_fail(got + "（矢印が てきの 上に ない）")
	else:
		_info(got)
	# 1 回 うつと もう 言わない
	Input.action_press("action")
	await _sim_wait(0.3)
	Input.action_release("action")
	var n := times.size()
	await _sim_wait(16.0)
	Input.action_release("move_up")
	var after := 0
	for s2 in _said:
		if fire_texts.has(s2[1]) and not seen.has(s2[0]):
			after += 1
	if lvl.shots == 0 or after > 0:
		_fail("%s：うった あとも うちかたを 言った（%d 回、うった %d）" % [where, after, lvl.shots])
	else:
		_info("%s：うった あとは 言わない（それまで %d 回）" % [where, n])
	Game.unload_level()
	await get_tree().process_frame


## 1 話の 口の はじめ 3 秒（何も おさない）：そうじゅうの てびきが てきの 画面の 四角の YIELD_HIDE（はんぶん）より 多くを
## かくす コマでは、てびきは うすい（SteerGuide.YIELD_ALPHA）か、てきに かからない 所へ ずれて いる。
## （見なおしの しらべの あと かえた：前は はしが すこし かかる だけでも うすく する ことを もとめた。いまは はしだけ なら
## てきは 見えて いるので うすく しない。うろうろ する てきの 前で てびきが ぱちぱち うすく なった）
var _guide_gap := 9999.0
func _check_guide_yield(touch: bool) -> void:
	_guide_gap = 9999.0
	var lvl := await _hp_start("ep01", 0, false, touch)
	var where := "guide yield %s" % ("touch" if touch else "keys")
	var g = Game.hud.get_node_or_null("SteerGuide")
	if g == null:
		_fail("%s：てびきが ない" % where)
		Game.unload_level()
		return
	var cam := get_viewport().get_camera_3d()
	var bad := 0
	var under := 0
	var frames := 0
	var streak := 0.0
	var t := 0.0
	while t < 4.0:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		frames += 1
		var gr: Rect2 = g.get_global_rect()
		var hit := false
		for e in get_tree().get_nodes_in_group("enemy"):
			if not e.has_method("screen_box") or not e.get("alive") or not lvl.is_ancestor_of(e) or e.get("waiting") == true:
				continue
			var b: Rect2 = e.screen_box(cam)
			if b.has_area() and b.intersection(gr).get_area() > g.YIELD_HIDE * b.get_area():
				hit = true
		streak = streak + dt if hit else 0.0
		# タッチ：下の 置き場の てびきは、スティックの 手本の 三角（スティックの 四角の 10 px 上まで）に つかない
		var tc0 = Game.touch_controls
		if touch and g.yield_dy > 1.0 and absf(g.yield_dy - g._yield_want) < 0.5 and tc0 != null and tc0.visible and tc0.ghost_on and tc0.ghost_dir.y < 0.0:
			_guide_gap = minf(_guide_gap, (tc0.button_rects()["stick"] as Rect2).position.y - 10.0 - gr.end.y)
		if hit:
			under += 1
			# かかって 0.5 秒 たっても こい まま（しらべる 0.1 秒 ＋ うすく なる 0.26 秒 ＋ すべる 時間を まつ）
			if streak > 0.5 and g.modulate.a > g.YIELD_ALPHA + 0.1:
				bad += 1
	var got := "%s：%d コマ・てきに かかる %d・こい まま かかる %d・ずれ %.0f px・うすい %s" % [where, frames, under, bad, g.yield_dy, g.yield_faded]
	if bad > 0:
		_fail(got)
	else:
		_info(got)
	if touch:
		# この 走りで 下へ うつらなかった ときは、しらべが 下の 置き場へ うつして はかる（置き場の 高さは 本物の 関数が 決める）
		# 手本は スティックを まだ うごかして いない 子に 出る：前の しらべが うごかした ままだと 出ない（全部の テストでは
		# 出て いなくて、この しらべが 何も はからずに 通った）。ここで「まだ」に もどして から はかる
		if _guide_gap > 9000.0:
			var tc1 = Game.touch_controls
			var used_was: bool = tc1 != null and tc1.stick_used
			if tc1 != null:
				tc1.stick_used = false
			for i in 3:
				await get_tree().physics_frame
			g._yield_switch(g._yield_low_dy(g.position.y - g.yield_dy))
			for i in 40:
				await get_tree().physics_frame
				if g.yield_dy > 1.0 and absf(g.yield_dy - g._yield_want) < 0.5 and tc1 != null and tc1.visible and tc1.ghost_on and tc1.ghost_dir.y < 0.0:
					_guide_gap = minf(_guide_gap, (tc1.button_rects()["stick"] as Rect2).position.y - 10.0 - (g.get_global_rect() as Rect2).end.y)
			if tc1 != null:
				tc1.stick_used = used_was   # あとの しらべは 前と 同じ ようすで 走る
		if _guide_gap > 9000.0:
			_fail("%s：下の 置き場の てびきと スティックの 手本の 三角の あきを はかれなかった（てびきが 下へ うつらない／手本が 出ない）" % where)
		elif _guide_gap < 12.0:
			_fail("%s：下の 置き場の てびきが スティックの 手本の 三角に つく（あき %.0f px。12 px いじょう）" % [where, _guide_gap])
		else:
			_info("%s：下の 置き場の てびきと スティックの 手本の 三角の あき %.0f px" % [where, _guide_gap])
	Game.unload_level()
	await get_tree().process_frame


## ↑ だけで「のど」の かんばんへ：うすく なりかけた（こさ 0〜0.9）かんばんは 画面の 高さの SIGN_TALL_GONE より 大きく
## 描かない（前は 3〜4 倍の 大きさで はんぶん うすく 出た）。はじめは こい まま 見える
func _check_sign_tall() -> void:
	var lvl := await _hp_start("ep01", 0, true, false)
	var where := "sign tall"
	var cam := get_viewport().get_camera_3d()
	var vh := get_viewport().get_visible_rect().size.y
	var worst := 0.0
	var full_seen := false
	var t := 0.0
	Input.action_press("move_up")
	while t < 6.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		for s in lvl.signs:
			if not s.visible:
				continue
			var a: float = (s.get("modulate") as Color).a
			var share: float = lvl.sign_screen_h(cam, s) / vh
			if a >= 0.99 and share > 0.04:
				full_seen = true
			if a > 0.0 and a < 0.9:
				worst = maxf(worst, share)
	Input.action_release("move_up")
	var got := "%s：うすい かんばんの いちばん 大きい 高さ %.0f ％（%.0f ％ まで）・こい かんばん %s" % [where, worst * 100.0, Level.SIGN_TALL_GONE * 100.0, full_seen]
	if worst > Level.SIGN_TALL_GONE + 0.01 or not full_seen:
		_fail(got)
	else:
		_info(got)
	Game.unload_level()
	await get_tree().process_frame


## たたんだ てびき（小さい しるし）の うつ キーに うつ ものの 名前を 書く（前は 白い からの キー）
func _check_mini_shot_key() -> void:
	var lvl := await _hp_start("ep01", 0, false, false)
	var where := "mini shot key"
	var g = Game.hud.get_node_or_null("SteerGuide")
	await _hold(["move_left"], 0.2)
	await _hold(["move_up"], 0.2)
	await _hold(["action"], 0.2)
	await _sim_wait(1.5)
	await get_tree().process_frame
	await get_tree().process_frame
	if g == null or not g.is_mini():
		_fail("%s：小さく ならない" % where)
	elif g.mini_shot_word != preload("res://src/ui/touch_controls.gd").SHOT_WORD or not Rect2(Vector2.ZERO, g._mini.size).encloses(g.mini_shot_rect):
		_fail("%s：うつ キーの 字「%s」・キー %s・しるし %s" % [where, g.mini_shot_word, g.mini_shot_rect, g._mini.size])
	else:
		_info("%s：「%s」 %s" % [where, g.mini_shot_word, g.mini_shot_rect])
	Game.unload_level()
	await get_tree().process_frame


## うつ ものが いない 場面（とおりみち・しょくどう・3 話の い（胃））は「おくすり」を 出さず、おしても うたない。うつ ものが
## いる 場面には かならず 出す。なみの しょくどうは「ダッシュ」を 出さない。1〜3 話の ぜんぶの 場面と はい（だいおう）
func _check_shot_offer() -> void:
	var where := "shot offer"
	var rows := []
	var cases := []
	for ep in ["ep01", "ep02", "ep03"]:
		for i in EpisodeDB.get_episode(ep)["scenes"].size():
			cases.append([ep, i])
	cases.append(["lungs", -1])
	for c in cases:
		var lvl: Level = null
		if c[1] < 0:
			SaveData.reset()
			SaveData.set_setting("volume", 0.0)
			SaveData.set_setting("touch", "on")
			SaveData.data["steer_guide_seen"] = true
			seed(7)
			Game.start_stage(c[0])
			lvl = Game.level
			while not lvl.started:
				await get_tree().physics_frame
		else:
			lvl = await _hp_start(c[0], c[1], true, true)
		await _sim_wait(0.3)
		var tc = Game.touch_controls
		var foes := 0
		for e in get_tree().get_nodes_in_group("enemy"):
			if lvl.is_ancestor_of(e) and e.get("alive"):
				foes += 1
		var name := "%s:%d %s" % [c[0], c[1], lvl.stage_id]
		var waves := lvl.peristalsis != null
		rows.append("%s うつ %s・ダッシュ %s（てき %d）" % [name, tc.offer_shot, tc.offer_dash, foes])
		if tc.offer_shot != (foes > 0) or lvl.can_shoot() != (foes > 0):
			_fail("%s %s：てき %d で おくすりの ボタン %s" % [where, name, foes, tc.offer_shot])
		if tc.offer_dash == waves:
			_fail("%s %s：なみ %s で ダッシュの ボタン %s" % [where, name, waves, tc.offer_dash])
		if foes == 0:
			var before: int = lvl.shots
			await _hold(["action"], 0.6)
			if lvl.shots != before:
				_fail("%s %s：うつ ものが ない のに うった（%d）" % [where, name, lvl.shots - before])
		Game.unload_level()
		await get_tree().process_frame
	_info("%s：%s" % [where, "、".join(PackedStringArray(rows))])


## てびきが てきに ゆずって すべる とき、ほかの HUD（カードの しらせ・ピコの ながい ふきだし）の 上へ すべらない。口を
## はじめて、frames コマ めに 4 行の ふきだしと カードの しらせを 出し、4 秒 てびきの 四角と ほかの 部品の 重なりを 数える
## （前は しらせが てびきの 下に 置かれた あと、てびきが しらせの 上へ すべって きた：全テストの chip mouth mushiba）
func _check_guide_yield_hud(touch: bool, frames: int) -> void:
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "on" if touch else "off")
	SaveData.data["steer_guide_seen"] = false
	seed(7)
	Game.start_stage("mouth")
	for i in frames:
		await get_tree().process_frame
	var where := "guide yield hud touch=%s at %d" % [touch, frames]
	var g = Game.hud.get_node_or_null("SteerGuide")
	if g == null:
		_fail("%s：てびきが ない" % where)
		Game.show_episode_select()
		return
	Game.say("これは とても ながい ひとことの ためしだよ。しらせと かさならないか みるよ。もう すこし ながく して、4 ぎょうに なるかな？ まだ まだ つづくよ。", 5.0)
	Game.find_card("mouth", "mushiba")
	var bad := 0
	var first := ""
	var moved := 0.0
	var n := 0
	var t := 0.0
	while t < 4.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		n += 1
		moved = maxf(moved, g.yield_dy)
		if n < 3 or not g.visible:
			continue
		var gr: Rect2 = g.get_global_rect()
		var rects: Dictionary = Game.hud.hud_rects()
		var chip: Control = Game.hud.card_chip()
		if chip != null and chip.visible and chip.modulate.a > 0.01:
			rects["chip"] = chip.get_global_rect()
		for k in rects:
			if k != "guide" and gr.intersects(rects[k]):
				bad += 1
				if first == "":
					first = "%.2f 秒 %s %s" % [t, k, rects[k]]
	var got := "%s：かさなった コマ %d（%s）・いちばん ずれた %.0f px・てびき %s" % [where, bad, first, moved, g.get_global_rect()]
	if bad > 0:
		_fail(got)
	else:
		_info(got)
	Game.show_episode_select()
	await get_tree().process_frame


## ↑ だけ（5 秒）：カメラが まえへ 出ると ひだりの は（歯）の むしばきんは 画面の 下へ うごく。下へ すべった てびきは、
## もとの 所が あいたら すぐ もどり、てきに かさなりつづけない（前は YIELD_BACK まで 下で まち、うすい まま てきに
## かさなって いた：キー 1.00 秒・タッチ 0.83 秒）。下の 置き場で てきに かさなる 秒の 合計を GUIDE_UP_COVER_MAX まで
## （キー・タッチ。いまは 0.83・0.43 秒：カメラの よこを とおる むしばきんは 画面で 500 px に なり、どこに いても かかる）
const GUIDE_UP_COVER_MAX := [0.9, 0.6]
func _check_guide_yield_up(touch: bool) -> void:
	var lvl := await _hp_start("ep01", 0, false, touch)
	var where := "guide yield up %s" % ("touch" if touch else "keys")
	var g = Game.hud.get_node_or_null("SteerGuide")
	var cam := get_viewport().get_camera_3d()
	var cover := 0.0
	var low_cover := 0.0
	var t := 0.0
	Input.action_press("move_up")
	while t < 5.0 and g != null and is_instance_valid(g):
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		var gr: Rect2 = g.get_global_rect()
		for e in get_tree().get_nodes_in_group("enemy"):
			if not e.has_method("screen_box") or not e.get("alive") or not lvl.is_ancestor_of(e) or e.get("waiting") == true:
				continue
			var b: Rect2 = e.screen_box(cam)
			if b.has_area() and b.intersects(gr):
				cover += dt
				if g.yield_dy > 1.0:
					low_cover += dt
				break
	Input.action_release("move_up")
	var lim: float = GUIDE_UP_COVER_MAX[1 if touch else 0]
	var got := "%s：てきに かさなった %.2f 秒（下の 置き場で %.2f 秒。%.1f 秒 まで）" % [where, cover, low_cover, lim]
	if g == null or low_cover > lim:
		_fail(got)
	else:
		_info(got)
	Game.unload_level()
	await get_tree().process_frame


## タッチで ボタンだけ たたく 子（1.5 秒ごとに 0.2 秒。スティックは さわらない）の 1 話の 口を 120 秒：そうじゅうの てびきは
## とまった 船の 前で いったり きたり しない（すべる 回数 GUIDE_CALM_SLIDES まで・うすく なる 回数 GUIDE_CALM_FADES まで）。
## ピコが うごかしかたを 言って いる あいだ（Level.steer_line_up()。言いはじめて 0.3 秒 あと から）てびきは こい まま。
## 前は 120 秒に 14 回 すべり 19 回 うすく なり、うごかしかたを 言う ときに うすかった（見なおしの しらべ）
const GUIDE_CALM_SLIDES := 3
const GUIDE_CALM_FADES := 10
func _check_guide_calm() -> void:
	var lvl := await _hp_start("ep01", 0, false, true)
	var where := "guide calm touch taps"
	var g = Game.hud.get_node_or_null("SteerGuide")
	var tc = Game.touch_controls
	tc.stick_used = false
	if g == null:
		_fail("%s：てびきが ない" % where)
		Game.unload_level()
		return
	var line_t := 0.0
	var line_frames := 0
	var line_faint := 0
	var faded_s := 0.0
	var first10_faded := 0.0
	var t := 0.0
	while t < 120.0 and is_instance_valid(g) and not g.is_queued_for_deletion():
		if fmod(t, 1.5) < 0.2:
			Input.action_press("action")
		else:
			Input.action_release("action")
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		if g.modulate.a < 0.99:
			faded_s += dt
			if t < 10.0:
				first10_faded += dt
		if lvl.steer_line_up():
			line_t += dt
			if line_t > 0.3:
				line_frames += 1
				if g.modulate.a < 0.99:
					line_faint += 1
		else:
			line_t = 0.0
	Input.action_release("action")
	var got := "%s：すべった %d 回（%d まで）・うすく なった %d 回（%d まで）・うすい %.1f 秒（はじめ 10 秒で %.1f）・うごかしかたの ひとこと %d 回 %d コマ（うすい %d）" % [
		where, g.yield_slides, GUIDE_CALM_SLIDES, g.yield_fades, GUIDE_CALM_FADES, faded_s, first10_faded, lvl.stick_nudges, line_frames, line_faint]
	if g.yield_slides > GUIDE_CALM_SLIDES or g.yield_fades > GUIDE_CALM_FADES:
		_fail(got + "（いったり きたり する）")
	elif lvl.stick_nudges != 1 or line_frames == 0 or line_faint > 0:
		_fail(got + "（うごかしかたを 言う あいだ てびきが こい まま）")
	else:
		_info(got)
	# きめた ようす：むしばきんを 1 ぴき てびきの まん中の 奥へ おいて とめる。うすく なる（おいた ことの たしかめ）→
	# うごかしかたを 言って いる ことに する → こく もどる → 言いおわると また うすく
	var cam := get_viewport().get_camera_3d()
	var foe: Node3D = null
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e) and e.get("alive") and e.get("waiting") != true:
			foe = e
	var a0 := -1.0
	var a1 := -1.0
	var a2 := -1.0
	if foe != null and cam != null:
		foe.set_physics_process(false)
		var c: Vector2 = g.get_global_rect().get_center()
		foe.global_position = cam.project_position(c, 7.0)
		await _sim_wait(0.8)
		a0 = g.modulate.a
		lvl._steer_line_until = lvl.elapsed + 2.0
		await _sim_wait(0.6)
		a1 = g.modulate.a
		await _sim_wait(2.0)
		a2 = g.modulate.a
	var got2 := "%s：てきを てびきの 下に おく → こさ %.2f・うごかしかたを 言う あいだ %.2f・言いおわって %.2f" % [where, a0, a1, a2]
	if a0 < 0.0 or a0 > g.YIELD_ALPHA + 0.1 or a1 < 0.99 or a2 > g.YIELD_ALPHA + 0.1:
		_fail(got2)
	else:
		_info(got2)
	Game.unload_level()
	await get_tree().process_frame


## おくすりの ボタンは、場面の とちゅうで さいごの てきを やっつけると TouchControls.SHOT_FADE 秒で うすく 消える（ゆびの 下で
## 1 コマで 消えない）。うつ ものが いない 場面は はじめから 出さない（うすく 消えて いくのを 見せない）
func _check_shot_fade() -> void:
	var where := "shot fade"
	var lvl := await _hp_start("ep01", 0, true, true)
	await _sim_wait(0.3)
	var tc = Game.touch_controls
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e) and e.get("alive"):
			e._die()
	await _sim_wait(0.15)
	var mid: float = tc.shot_alpha
	var mid_offer: bool = tc.offer_shot
	await _sim_wait(0.6)
	var after: float = tc.shot_alpha
	Game.unload_level()
	await get_tree().process_frame
	tc.offer_shot = true   # 前の 場面で ボタンが 出て いた ことに する
	tc.shot_alpha = 1.0
	lvl = await _hp_start("ep02", 0, true, true)
	await get_tree().process_frame
	await get_tree().process_frame
	var start: float = tc.shot_alpha
	var got := "%s：やっつけて 0.15 秒 こさ %.2f（offer %s）・0.75 秒 %.2f・うつ ものが いない 場面の はじめ %.2f" % [where, mid, mid_offer, after, start]
	if mid_offer or mid <= 0.2 or mid >= 0.95 or after > 0.0 or start > 0.0:
		_fail(got)


# ---------------------------------------------------------------- たたかいと ごほうびが 見える（見なおし 3 の 1・9・13）
## この 組の しらべは 場所だけを まっさらな セーブ・キーボードで はじめる。前の しらべの 設定（タッチ：スティックと
## ボタンの 四角が hud_rects() に 入る）を ひきつぐと、にげる あくだまきんや ハートが その 四角の 下に 入って 落ちた
func _fr_clean_start(place: String) -> void:
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "off")
	Game.start_stage(place)


func _check_fight_rewards() -> void:
	if _only_place == "" or _only_place == "intestine":
		await _check_akudama_driven_off()
		await _check_cheer_hearts()
		await _check_cheer_more()
	if _only_place == "" or _only_place == "stomach":
		await _check_pool_kill_grace()
		await _check_orbit_off_pools()


## あくだまきんに 1 回 当たると（やっつけない）：にげる（ひく・おいはらわれた しるし・頭の 上の ほし・はなれる・せなかを むける）、
## ひいて いる あいだは 船に かさねても ハートが へらない。ひきおわって かさねると へる（この しらべが ハートを 見て いる 証拠）。
## 2 回めで やっつけ
func _check_akudama_driven_off() -> void:
	var where := "akudama driven off"
	_fr_clean_start("intestine")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	p.control_enabled = false
	await _sim_wait(0.5, p)
	var e: Enemy = null
	for n in get_tree().get_nodes_in_group("enemy"):
		if n is Enemy and n.kind == "akudama" and n.alive and lvl.is_ancestor_of(n):
			e = n
			break
	if e == null:
		_fail("%s: あくだまきんが いない" % where)
		return
	# 船の まえ 4 m に 置いて 当てる
	lvl.elapsed = 60.0
	p.invulnerable = 0.0
	var front: Vector3 = p.global_position + p.heading * 4.0
	e.global_position = front
	e.velocity = Vector3.ZERO
	await get_tree().physics_frame
	var d0: float = e.global_position.distance_to(p.global_position)
	e.take_hit(1, p.global_position)
	if not e.alive or e.hp != 1:
		_fail("%s: 1 回で やっつけた／hp が %d（2 回で やっつける はず）" % [where, e.hp])
		return
	if not e.driven_off or e.recoil < Enemy.RECOIL_HURT_CHASE - 0.1:
		_fail("%s: 当たっても にげない（driven_off=%s recoil=%.1f）" % [where, e.driven_off, e.recoil])
	await get_tree().physics_frame
	var stars := 0
	for st in get_tree().get_nodes_in_group("dizzy_star"):
		if e.is_ancestor_of(st) and (st as Node3D).is_visible_in_tree():
			stars += 1
	if stars < 3:
		_fail("%s: おいはらわれた しるしの ほしが %d こ（3 こ）" % [where, stars])
	# はじめの FLEE_MOVE 秒：にげる（はなれる）。その あいだ 画面の 中・札の 下で ない（はじめの 1 秒）、ほしは 画面で
	# Enemy.DIZZY_MIN_PX の 8 わり いじょう
	var t := 0.0
	var cam := get_viewport().get_camera_3d()
	var vs := get_viewport().get_visible_rect().size
	var hidden_frames := 0
	var hidden_by: Array[String] = []
	var star_min := INF
	while t < Enemy.FLEE_MOVE:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		p.velocity = Vector3.ZERO
		star_min = minf(star_min, e.dizzy_star_px())
		if t <= 1.0:
			var ep: Vector3 = e.fx_center()
			var sp := cam.unproject_position(ep)
			var under := cam.is_position_behind(ep) or not Rect2(Vector2.ZERO, vs).has_point(sp)
			if under and not hidden_by.has("画面の 外"):
				hidden_by.append("画面の 外")
			var rr: Dictionary = Game.hud.hud_rects()
			for k in rr:
				if (rr[k] as Rect2).has_point(sp):
					under = true
					if not hidden_by.has(String(k)):
						hidden_by.append(String(k))
			if under:
				hidden_frames += 1
	_info("%s: にげる 1 秒で 画面の 外・札の 下の コマ %d、ほしの はば いちばん 小さい %.1f px" % [where, hidden_frames, star_min])
	if hidden_frames > 0:
		_fail("%s: にげた あくだまきんが 画面の 外か 札の 下（%d コマ：%s）" % [where, hidden_frames, "・".join(hidden_by)])
	if star_min < Enemy.DIZZY_MIN_PX * 0.8 * vs.y / 720.0:
		_fail("%s: おいはらった しるしの ほしが %.1f px（%.0f px まで 大きく する はず）" % [where, star_min, Enemy.DIZZY_MIN_PX])
	var d1: float = e.global_position.distance_to(p.global_position)
	var to_ship: Vector3 = p.global_position - e.global_position
	to_ship.y = 0.0
	var fwd := -e.model.global_transform.basis.z
	fwd.y = 0.0
	var faces := fwd.normalized().dot(to_ship.normalized())
	_info("%s: 当てた あと %.1f 秒で 船から %.1f → %.1f m、船への 向きの 内積 %.2f、ほし %d こ" % [where, Enemy.FLEE_MOVE, d0, d1, faces, stars])
	if d1 < d0 + 2.5:
		_fail("%s: にげない（%.1f → %.1f m）" % [where, d0, d1])
	if faces > 0.3:
		_fail("%s: にげる あいだ 船の ほうを むいて いる（内積 %.2f）" % [where, faces])
	# ひいて いる あいだ 船に かさねる：へらない
	var h0: int = p.hearts
	var spared0: int = p.spared
	while e.recoil > 0.05:
		e.global_position = p.global_position + p.heading * 0.3
		e.seen_for = 5.0
		lvl.elapsed = 60.0
		p.invulnerable = 0.0
		p.velocity = Vector3.ZERO
		await get_tree().physics_frame
	var lost: int = h0 - p.hearts
	_info("%s: ひいて いる あいだ 船に かさねて ハート −%d（まもった 回数 +%d）" % [where, lost, p.spared - spared0])
	if lost > 0:
		_fail("%s: おいはらった あくだまきんに ハートを %d つ とられた" % [where, lost])
	if p.spared == spared0:
		_fail("%s: 船に かさなって いなかった（しらべが こわれて いる）" % where)
	# ひきおわった あとに かさねる：へる（ハートを 見て いる 証拠）
	t = 0.0
	while t < 1.0 and p.hearts == h0:
		e.global_position = p.global_position + p.heading * 0.3
		e.seen_for = 5.0
		lvl.elapsed = 60.0
		p.velocity = Vector3.ZERO
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	if p.hearts == h0:
		_fail("%s: ひきおわった あとも ハートが へらない（しらべが ハートを 見て いない）" % where)
	if e.driven_off or get_tree().get_nodes_in_group("dizzy_star").filter(func(n): return e.is_ancestor_of(n)).size() > 0:
		_fail("%s: ひきおわっても ほしが のこる" % where)
	e.take_hit(1, p.global_position)
	if e.alive:
		_fail("%s: 2 回めで やっつけられない" % where)
	p.invulnerable = 9999.0
	await get_tree().process_frame


## いえきの いけの ふちで やっつけた すぐ あと（HazardPool.KILL_GRACE 秒）は へらない、いけに いすわれば へる。
## よそで やっつけて から 入った 船は いつもの GRACE で へる
func _check_pool_kill_grace() -> void:
	var where := "pool kill grace"
	_fr_clean_start("stomach")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	p.control_enabled = false
	var pool: HazardPool = null
	for n in lvl.get_children():
		if n is HazardPool and (pool == null or n.radius > pool.radius):
			pool = n
	var hurts := [0, -1.0]
	var tt := [0.0]
	p.hurt_happened.connect(func():
		hurts[0] += 1
		if hurts[1] < 0.0:
			hurts[1] = tt[0])
	for case in ["rim", "far"]:
		var pyl: Enemy = null
		for n in get_tree().get_nodes_in_group("enemy"):
			if n is Enemy and n.alive and lvl.is_ancestor_of(n):
				pyl = n
				break
		if pyl == null:
			_fail("%s: ピロリきんが いない" % where)
			return
		var c: Vector3 = pool.global_position
		p.global_position = c + Vector3(pool.radius + 12.0, 1.2, 0)
		p.invulnerable = 0.0
		p.hearts = p.MAX_HEARTS
		await _sim_wait(2.0, p)
		lvl.elapsed = 60.0
		pool._warn_cd = 0.0
		hurts[0] = 0
		hurts[1] = -1.0
		tt[0] = 0.0
		var kill_t := 0.3 if case == "rim" else 0.0
		if case == "far":
			pyl.take_hit(1, p.global_position)   # いけから 12 m の ところで やっつけて すぐ 入る
		var killed: bool = case == "far"
		while tt[0] < HazardPool.KILL_GRACE + 1.2:
			p.global_position = c + Vector3.UP * 1.2
			p.velocity = Vector3.ZERO
			await get_tree().physics_frame
			tt[0] += get_physics_process_delta_time()
			if not killed and tt[0] >= kill_t:
				killed = true
				pyl.take_hit(1, p.global_position)
		var first: float = hurts[1]
		_info("%s (%s): やっつけ %.1f 秒、いけで へった のは %.2f 秒（入って から）" % [where, case, kill_t, first])
		if case == "rim":
			if first >= 0.0 and first < kill_t + HazardPool.KILL_GRACE - 0.05:
				_fail("%s: ふちで やっつけて %.2f 秒で ハートが へった（%.1f 秒は へらさない）" % [where, first - kill_t, HazardPool.KILL_GRACE])
			if first < 0.0 or first > kill_t + HazardPool.KILL_GRACE + 0.4:
				_fail("%s: いけに いすわった 船の ハートが へらない（%.2f）" % [where, first])
		else:
			if first < 0.0 or first > HazardPool.GRACE + 0.4:
				_fail("%s: よそで やっつけて から 入った 船も まもられた（%.2f 秒）" % [where, first])
	p.invulnerable = 9999.0
	await get_tree().process_frame


## ピロリきん（orbit）は いけの 水の ふちから ORBIT_POOL_MIN m より 内へ 入らない（25 秒）。ふつうは Enemy.POOL_CLEAR m 外を とおるが、
## 大きい いけを まわる 接線が となりの いけの そばを とおる ことが ある。きまった 数で 見る（POOL_CLEAR を 小さく しても ゆるく ならない）
const ORBIT_POOL_MIN := 0.5
func _check_orbit_off_pools() -> void:
	var where := "orbit off pools"
	_fr_clean_start("stomach")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	p.control_enabled = false
	p.invulnerable = 9999.0
	var pools: Array = []
	for n in lvl.get_children():
		if n is HazardPool:
			pools.append(n)
	var worst := INF
	var bad := 0
	var samples := 0
	var t := 0.0
	while t < 25.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		for e in get_tree().get_nodes_in_group("enemy"):
			if not (e is Enemy) or not e.alive or e.behavior != "orbit" or not lvl.is_ancestor_of(e):
				continue
			for h in pools:
				var d := Vector2(e.global_position.x - h.global_position.x, e.global_position.z - h.global_position.z).length() - float(h.radius)
				worst = minf(worst, d)
				samples += 1
				if d < ORBIT_POOL_MIN:
					if bad == 0:
						_info("%s: はじめて 近すぎた のは %.1f 秒、ピロリきん (%.1f, %.1f)、いけ (%.1f, %.1f) r%.0f、ふちから %.1f m" % [where, t, e.global_position.x, e.global_position.z, h.global_position.x, h.global_position.z, h.radius, d])
					bad += 1
	_info("%s: ピロリきんと 水の ふちの いちばん 近い きょり %.1f m（%d コマ×いけ のうち 近すぎ %d）" % [where, worst, samples, bad])
	if bad > 0:
		_fail("%s: ピロリきんが いけの 上（ふちから %.1f m）を とおる" % [where, worst])


## なかまを おうえんした ときの ハート：つぶ（GPUParticles3D）を 出さない・画面で HEART_LIMIT_PX より 大きく ならない・
## カメラから HeartNear m より 近くで 見えない。ぜんだまきんは うれしい 顔を 画面の まん中 3 ぶんの 1 で、HUD の 札の 下で なく 見せる
const HEART_LIMIT_PX := 30.0
func _check_cheer_hearts() -> void:
	var where := "cheer hearts"
	_fr_clean_start("intestine")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	p.control_enabled = false
	p.invulnerable = 9999.0
	await _sim_wait(1.0, p)
	var zs: Array = []
	for n in get_tree().get_nodes_in_group("friend"):
		if n is Friend and n.kind == "zendama" and not n.is_cheered and lvl.is_ancestor_of(n):
			zs.append(n)
	if zs.size() < 2:
		_fail("%s: ぜんだまきんが 2 ひき いない" % where)
		return
	var cam := get_viewport().get_camera_3d()
	var vs := get_viewport().get_visible_rect().size
	for case in ["ship", "camera"]:
		var f: Friend = zs[0] if case == "ship" else zs[1]
		if case == "ship":
			# 船の よこ うしろ（見なおしの 絵で ふくらんで いた ところ：画面の みぎ下）
			f.global_position = p.global_position - p.heading * 1.5 + Vector3(-p.heading.z, 0, p.heading.x) * 2.5
		else:
			var cf := -cam.global_transform.basis.z
			cf.y = 0.0
			f.global_position = cam.global_position + cf.normalized() * 1.2 + Vector3.DOWN * 0.6
		await get_tree().physics_frame
		f.cheer()
		var t := 0.0
		var big := 0.0
		var near := INF
		var seen := 0
		var mid_frames := 0
		var hud_frames := 0
		var frames := 0
		var first_n := -1
		while t < 1.35:
			p.velocity = Vector3.ZERO
			await get_tree().process_frame
			t += get_process_delta_time()
			var hs: Dictionary = f.heart_stats()
			if first_n < 0:
				first_n = int(hs["n"])
			if int(hs["n"]) > 0:
				seen += 1
				big = maxf(big, float(hs["px"]))
				near = minf(near, float(hs["near"]))
			if t > 0.6 and t < 1.2 and case == "ship":
				frames += 1
				var fp: Vector3 = f.global_position + Vector3.UP * 0.4
				var sp := cam.unproject_position(fp)
				if not cam.is_position_behind(fp) and sp.x > vs.x / 3.0 and sp.x < vs.x * 2.0 / 3.0 and sp.y > vs.y / 3.0 and sp.y < vs.y * 2.0 / 3.0:
					mid_frames += 1
				var rr: Dictionary = Game.hud.hud_rects()
				for k in rr:
					if (rr[k] as Rect2).has_point(sp):
						hud_frames += 1
						break
		var parts := f.find_children("*", "GPUParticles3D", true, false).size()
		_info("%s (%s): ハートの いちばん 大きい %.1f px、カメラから いちばん 近い %.1f m、見えた コマ %d、つぶ %d、顔が まん中 %d/%d コマ・札の 下 %d" % [where, case, big, near, seen, parts, mid_frames, frames, hud_frames])
		if parts > 0:
			_fail("%s: おうえんで つぶ（GPUParticles3D）が 出る" % where)
		if seen == 0:
			_fail("%s (%s): ハートが 見えない" % [where, case])
		if big > HEART_LIMIT_PX:
			_fail("%s (%s): ハートが 画面で %.1f px（%.0f px まで）" % [where, case, big, HEART_LIMIT_PX])
		if near < Friend.HEART_NEAR_MIN:
			_fail("%s (%s): カメラから %.1f m の ハートが 見える" % [where, case, near])
		if case == "camera" and first_n > 0:
			_fail("%s: カメラの すぐ 近くで ハートが 出た" % where)
		if case == "ship" and (mid_frames < frames * 0.8 or hud_frames > 0):
			_fail("%s: うれしい 顔が 画面の まん中に 出ない／札の 下（まん中 %d/%d、札の 下 %d）" % [where, mid_frames, frames, hud_frames])
	await get_tree().process_frame



# ---------------------------------------------------------------- 話の おわりと クリアの 絵（見なおし 3 の 6・11・14）
func _check_finale_and_clear() -> void:
	if _only_place == "" or _only_place == "mouth":
		await _check_finale_hud()
	if _only_place == "" or _only_place == "stomach":
		await _check_clear_boxes()
	if _only_place == "" or _only_place == "mouth" or _only_place == "intestine":
		await _check_clear_all()
	if _only_place == "" or _only_place == "mouth":
		await _check_fold_mark()
		await _check_title_focus()


const FIN_EYE := Vector3(0.2394, 0.0652, -0.617)   # むしばきんの 目の まん中（blender/mushiba.py の EYE_C。メッシュの 中の 座標）
const FIN_R := 0.665                                 # むしばきんの 体の 半径（メッシュの 中）


## 見えて いる HUD の 札（うすく 消えた ミッションの わく・題は 入れない）
func _fin_hud_rects() -> Dictionary:
	var rr: Dictionary = Game.hud.hud_rects()
	if rr.has("missions") and Game.hud._mission_panel.modulate.a < 0.02:
		rr.erase("missions")
	if rr.has("title") and Game.hud._top.modulate.a < 0.02:
		rr.erase("title")
	return rr


func _fin_mesh(e: Enemy) -> MeshInstance3D:
	var best: MeshInstance3D = null
	for m in e.model.find_children("*", "MeshInstance3D", true, false):
		if String(m.name).begins_with("mushiba") and (best == null or String(m.name).length() < String(best.name).length()):
			best = m
	return best


## むしばきんの 顔の 画面の 四角（まゆから 口まで・目の 外の はしまで の 体の 面の 点）。カメラの うしろなら 空
func _fin_face_box(mesh: MeshInstance3D, cam: Camera3D) -> Rect2:
	var face := Rect2()
	var first := true
	for ix in 5:
		for iz in 5:
			var x := lerpf(-0.55, 0.55, ix / 4.0) * FIN_R
			var z := lerpf(-0.3, 0.45, iz / 4.0) * FIN_R
			var y := sqrt(maxf(FIN_R * FIN_R - x * x - z * z, 0.0))
			var wp := mesh.global_transform * Vector3(x, z, -y)
			if cam.is_position_behind(wp):
				return Rect2()
			var sp := cam.unproject_position(wp)
			face = Rect2(sp, Vector2.ZERO) if first else face.expand(sp)
			first = false
	return face


## 両目が 見えるか（画面の 中・札の 下で ない・体の おもて・は（歯）に かくれない）
func _fin_eyes(mesh: MeshInstance3D, cam: Camera3D, rr: Dictionary, lvl: Node3D) -> bool:
	var vs := get_viewport().get_visible_rect().size
	var space := lvl.get_world_3d().direct_space_state
	for sx in [-1.0, 1.0]:
		var ep := mesh.global_transform * (Vector3(FIN_EYE.x * sx, FIN_EYE.y, FIN_EYE.z) * 1.03)
		if cam.is_position_behind(ep):
			return false
		var sp := cam.unproject_position(ep)
		if not Rect2(Vector2.ZERO, vs).has_point(sp):
			return false
		for k in rr:
			if (rr[k] as Rect2).has_point(sp):
				return false
		if (ep - mesh.global_transform.origin).dot(cam.global_position - ep) <= 0.0:
			return false
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, ep, 1))
		if not hit.is_empty() and (hit["position"] as Vector3).distance_to(ep) > 0.05:
			return false
	return true


## 1 話の おわり：あなの 大きい むしばきんが 出て いる あいだ（出はじめ から）と やっつけた ぽん！の あいだ、
## 顔の 四角に 見えて いる HUD の 札（ピコの ふきだしも）が かからない。出て いた 1 回ごとに 両目が 見えた コマが 半分 いじょう。
## ぽん！の わは 画面の 中・札に かからない。入力は ↑＋うつ（みちびかれて とまる 船）と 自動操縦、乱数は 決めて ある
## （follow_camera.gd の _finale_tilt・FINALE_RISE、enemy.gd の _peek_lean・_peek_in_view・finale_box・_finale_fx_fit、
## hud.gd の focus_box・_title_tick・_place_msg）
func _check_finale_hud() -> void:
	for c in [["up+shot", 1], ["up+shot", 2], ["pilot", 1], ["pilot", 3]]:
		var how: String = c[0]
		var sd: int = c[1]
		var where := "finale hud %s seed %d" % [how, sd]
		var lvl := await _fm_start_ep01(sd)
		var cam: Camera3D = get_viewport().get_camera_3d()
		var vs := get_viewport().get_visible_rect().size
		var big: Enemy = null
		for e in get_tree().get_nodes_in_group("enemy"):
			if lvl.is_ancestor_of(e) and e is Enemy and e.big:
				big = e
		if big == null:
			_fail(where + ": 大きい むしばきんが いない")
			Game.unload_level()
			await get_tree().process_frame
			continue
		var mesh := _fin_mesh(big)
		if how == "up+shot":
			Input.action_press("move_up")
			Input.action_press("action")
		var outs: Array = []        # [コマ, 両目の コマ]
		var out_now := false
		var bad := ""
		var ship_bad := ""      # 船の 箱が 画面から はみ出した（follow_camera.gd の FINALE_SHIP_EDGE）
		var pop_frames := 0
		var pop: Node3D = null
		var t := 0.0
		while t < 70.0 and is_instance_valid(lvl) and not lvl.finished:
			if how == "pilot":
				Autopilot.drive(lvl, get_tree())
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			var rr := _fin_hud_rects()
			if is_instance_valid(big) and big.alive:
				var out: bool = not big.waiting and (big._peek == "out" or (big._peek == "rise" and big._peek_k < 0.999))
				if out and not out_now:
					outs.append([0, 0])
				out_now = out
				if not out:
					continue
				var face := _fin_face_box(mesh, cam)
				var under := []
				var shp: Rect2 = Game.hud.ship_rect()
				if shp.has_area() and not Rect2(Vector2.ZERO, vs).encloses(shp) and ship_bad == "":
					ship_bad = "%.2f 秒 船 %s（カメラ むけ %s・うで %.1f m）" % [t, shp, lvl.camera.get("finale_tilt"), float(lvl.camera.get("_cur_distance"))]
				if not face.has_area() or not Rect2(Vector2.ZERO, vs).encloses(face):
					under.append("画面の 外")
				for k in rr:
					if (rr[k] as Rect2).intersects(face):
						under.append(String(k))
				if not under.is_empty() and bad == "":
					bad = "%.2f 秒 出て いる 顔 %s に %s" % [t, face, ",".join(PackedStringArray(under))]
				outs[-1][0] += 1
				if _fin_eyes(mesh, cam, rr, lvl):
					outs[-1][1] += 1
				continue
			if pop == null:
				for n in get_tree().get_nodes_in_group("focus_fx"):
					if lvl.is_ancestor_of(n) and not n.is_queued_for_deletion():
						pop = n
			if pop == null or not is_instance_valid(pop) or pop.is_queued_for_deletion():
				if pop_frames > 0:
					break
				continue
			pop_frames += 1
			var shp2: Rect2 = Game.hud.ship_rect()
			if shp2.has_area() and not Rect2(Vector2.ZERO, vs).encloses(shp2) and ship_bad == "":
				ship_bad = "%.2f 秒（ぽん！）船 %s" % [t, shp2]
			var c3 := pop.global_position
			var sp := cam.unproject_position(c3)
			for k in pop.get_children():
				if k is MeshInstance3D and (k as MeshInstance3D).mesh is TorusMesh:
					var rpx := cam.unproject_position(c3 + cam.global_transform.basis.x * (k as Node3D).global_transform.basis.get_scale().x).distance_to(sp)
					var box := Rect2(sp - Vector2(rpx, rpx), Vector2(rpx, rpx) * 2.0)
					var why := []
					if not Rect2(Vector2.ZERO, vs).encloses(box):
						why.append("画面の 外")
					for key in rr:
						if (rr[key] as Rect2).intersects(box):
							why.append(String(key))
					if not why.is_empty() and bad == "":
						bad = "%.2f 秒 ぽん！の わ %s に %s" % [t, box, ",".join(PackedStringArray(why))]
		if how == "up+shot":
			Input.action_release("move_up")
			Input.action_release("action")
		var eyes := []
		var few := false
		for o in outs:
			var share := float(o[1]) / maxf(float(o[0]), 1.0)
			eyes.append("%.2f" % share)
			if share < 0.5:
				few = true
		var got := "%s: 出た %d 回・両目 %s・ぽん！ %d コマ・%s・%s" % [where, outs.size(), "/".join(PackedStringArray(eyes)), pop_frames, bad if bad != "" else "札に かからない",
			("船が 画面の 外 " + ship_bad) if ship_bad != "" else "船は 画面の 中"]
		if outs.size() < 2 or pop_frames < 10 or bad != "" or few or ship_bad != "":
			_fail(got + "（話の おわりの むしばきんと ぽん！は 札の 下に ならず、両目が 見える）")
		else:
			_info(got)
		Game.unload_level()
		await get_tree().process_frame


## クリアの 絵（2 話の い（胃）、自動操縦。前は ピコの ひとことが ミッションの わくに 0.3 秒 かさなり、ゴールの わが 画面の
## はしを よこぎった）：おわって から 1.2 秒、ふきだしが 見えて いる わく（こさ 0.02 より 上）に かさなる コマが ない、
## そうじゅうの てびきは 0.3 秒で 消える、ゴールの わは 0.4 秒から 画面の 中（はし・カメラの うしろに 出る 点が ない）で
## たかさ 画面の 4 わり まで、「やったね！」の 札が 出る（hud.gd の _finish_boxes・_clear_panel_tick、goal.gd の _settle）
func _check_clear_boxes() -> void:
	await _check_clear_boxes_at("ep02", 2)


## ほかの 場面でも（1 話の 口では わが 0.5 秒で ゆかの 下に もぐって 消えた。くだは しょうちょう）
func _check_clear_all() -> void:
	if _only_place == "" or _only_place == "mouth":
		await _check_clear_boxes_at("ep01", 0)
	if _only_place == "" or _only_place == "intestine":
		await _check_clear_boxes_at("ep03", 3)


## わの 点（32）の うち カメラから 見える（ゆか・かべ（レイヤー 1）に かくれない・画面の 中）数
func _ring_seen(rg: MeshInstance3D, cam: Camera3D, lvl: Node3D) -> int:
	var vs := get_viewport().get_visible_rect().size
	var space := lvl.get_world_3d().direct_space_state
	var n := 0
	for i in 32:
		var a := TAU * i / 32.0
		var wp := rg.global_transform * Vector3(cos(a) * 2.5, 0.0, sin(a) * 2.5)
		if cam.is_position_behind(wp) or not Rect2(Vector2.ZERO, vs).has_point(cam.unproject_position(wp)):
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, wp, 1))
		if not hit.is_empty() and (hit["position"] as Vector3).distance_to(wp) > 0.15:
			continue
		n += 1
	return n


func _check_clear_boxes_at(ep: String, idx: int) -> void:
	var where := "clear boxes %s:%d" % [ep, idx]
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "off")
	seed(1)
	Game.start_episode(ep, "scene", idx)
	var lvl: Level = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	lvl.cleared.disconnect(Game._on_level_cleared)   # クリアの あとも 場面を のこして 見る
	var t := 0.0
	while t < 90.0 and not lvl.finished:
		Autopilot.drive(lvl, get_tree())
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	if not lvl.finished:
		_fail(where + ": 自動操縦で 90 秒で おわらない（しらべが ためせない）")
		Game.unload_level()
		await get_tree().process_frame
		return
	var hud = Game.hud
	var cam: Camera3D = get_viewport().get_camera_3d()
	var vs := get_viewport().get_visible_rect().size
	var over := 0
	var guide_late := 0
	var ring_bad := ""
	var ring_min := 99
	var panel_frames := 0   # おわった あと ミッションの わくが 見えて いた コマ（その コマで しまう）
	var banner := false
	var dt := 0.0
	var g = hud.get_node_or_null("SteerGuide")
	while dt < 1.2:
		await get_tree().process_frame
		dt += get_process_delta_time()
		var mp: Control = hud._mission_panel
		var mp_a: float = mp.modulate.a if mp.visible else 0.0
		if mp_a > 0.02:
			panel_frames += 1
		if mp_a > 0.02 and hud._msg_panel.visible and hud._msg_panel.get_global_rect().intersects(mp.get_global_rect()):
			over += 1
		if dt > 0.3 and g != null and is_instance_valid(g) and (g as CanvasItem).visible and (g as CanvasItem).modulate.a > 0.02:
			guide_late += 1
		if hud._banner != null:
			banner = true
		if dt > 0.4 and lvl.goal != null and lvl.goal.ring_shown() and ring_bad == "":
			var rg: MeshInstance3D = lvl.goal._ring
			var box := Rect2()
			var first := true
			var outside := 0
			for i in 32:
				var a := TAU * i / 32.0
				var wp := rg.global_transform * Vector3(cos(a) * 2.5, 0.0, sin(a) * 2.5)
				if cam.is_position_behind(wp) or not Rect2(Vector2.ZERO, vs).has_point(cam.unproject_position(wp)):
					outside += 1
					continue
				var sp := cam.unproject_position(wp)
				box = Rect2(sp, Vector2.ZERO) if first else box.expand(sp)
				first = false
			if outside > 0 or box.size.y > vs.y * 0.4:
				ring_bad = "%.2f 秒 わの %d 点が 画面の 外・四角 %s" % [dt, outside, box]
		if dt > 0.5 and lvl.goal != null and lvl.goal.ring_shown():
			ring_min = mini(ring_min, _ring_seen(lvl.goal._ring, cam, lvl))
	var panel_left := panel_frames > 0
	var got := "%s: ふきだしが わくに かさなる コマ %d・0.3 秒 あとも てびき %d コマ・ゴールの わ %s（0.5 秒から 見える 点 いちばん 少ない %d/32）・やったね %s・わくが 見えた コマ %d" % [where, over, guide_late,
		ring_bad if ring_bad != "" else "画面の 中", ring_min, banner, panel_frames]
	if over > 0 or guide_late > 0 or ring_bad != "" or not banner or ring_min < 8 or panel_left:
		_fail(got + "（クリアの 絵は 船・ほし・やったね・字の 箱 1 つ）")
	else:
		_info(got)
	Game.unload_level()
	await get_tree().process_frame




## たたんだ ミッションの わくの しるし：山がたと かくれた 行の 数を 描く（前は から の まるの ならび。見なおし 3 の 14）。
## 高さは MORE_H の まま
func _check_fold_mark() -> void:
	var where := "fold mark"
	var lvl := await _fm_start_ep01(1)
	var hud = Game.hud
	var n := 0
	while n < 900 and not hud.missions_folded():
		await get_tree().physics_frame
		n += 1
	await get_tree().process_frame
	await get_tree().process_frame
	var hidden := 0
	for k in hud._mission_box.get_children():
		if not (k as Control).visible:
			hidden += 1
	var mm: Control = hud._mission_more
	# エンジンが 描く もの そのもの：数の Label（文字・見えるか・こさ・わくの 中）と 山がたの Line2D（点・見えるか・こさ）。
	# 前は 描く まえに 立てる フラグを 見て いて、字や 山がたを 消しても 通った（hud.gd の _update_more）
	var lab: Label = hud._more_label
	var chv: Line2D = hud._more_chev
	var mrect := mm.get_global_rect()
	var txt_drawn := lab.text if lab != null and lab.is_visible_in_tree() else ""
	# Label の 箱は 行の 高さぶん（MORE_H より 高い）：よこは わくの 中、たては まん中が わくの 中
	var lr: Rect2 = lab.get_global_rect() if lab != null else Rect2()
	var txt_in := lab != null and lr.position.x >= mrect.position.x - 0.5 and lr.end.x <= mrect.end.x + 0.5 and absf(lr.get_center().y - mrect.get_center().y) < 3.0 and lab.get_theme_color("font_color").a > 0.4 and lab.modulate.a > 0.9 and lab.self_modulate.a > 0.9
	var chev := false
	if chv != null and chv.is_visible_in_tree() and chv.points.size() >= 3 and chv.default_color.a > 0.4 and chv.width >= 1.5:
		chev = true
		for q in chv.points:
			if not mrect.grow(0.5).has_point(mm.global_position + q):
				chev = false
	if lab != null and chv != null and chev and txt_in:
		# 山がたと 数が かさならない
		var cx_max := 0.0
		for q in chv.points:
			cx_max = maxf(cx_max, mm.global_position.x + q.x)
		if cx_max + 2.0 > lab.get_global_rect().position.x:
			txt_in = false
	var got := "%s: たたむ %s・かくれた 行 %d・しるしの 数 %d・描いた 字「%s」（わくの 中 %s）・山がた %s・高さ %.0f" % [where, hud.missions_folded(), hidden, hud.more_count, txt_drawn, txt_in, chev, mm.size.y]
	if not hud.missions_folded() or hidden < 1 or hud.more_count != hidden or txt_drawn != str(hidden) or not txt_in or not chev or absf(mm.size.y - hud.MORE_H) > 0.5:
		_fail(got + "（たたんだ しるしは 山がたと 数）")
	else:
		_info(got)
	Game.unload_level()
	await get_tree().process_frame


## 題の 札（hud.gd の _title_tick）：見て ほしい ものの 四角が 題に かかる コマで すぐ 消え（うすく のこさない）、はなれても
## FOCUS_HOLD 秒は 消えた まま、そのあと もどる。話の おわりの 走りでは 顔が 題に とどかない ことが 多く、この きまりを
## こわしても _check_finale_hud が 通ったので、関数を じかに よぶ
func _check_title_focus() -> void:
	var where := "title focus"
	await _fm_start_ep01(1)
	var hud = Game.hud
	var top: Control = hud._top
	var dt := 1.0 / 60.0
	top.modulate.a = 1.0
	var tr: Rect2 = top.get_global_rect()
	hud._title_tick(Rect2(tr.get_center() - Vector2(30, 10), Vector2(60, 20)), dt)
	var a_on: float = top.modulate.a
	var hid: bool = hud.title_hidden
	var far := Rect2(Vector2(tr.position.x, tr.end.y + 200.0), Vector2(60, 60))
	var held := 0.0
	var t := 0.0
	while t < hud.FOCUS_HOLD + 1.5:
		hud._title_tick(far, dt)
		t += dt
		if top.modulate.a < 0.02:
			held = t
	var a_back: float = top.modulate.a
	var got := "%s: かさなった コマ こさ %.2f（消えた %s）・はなれて %.2f 秒 消えた まま・%.1f 秒で こさ %.2f" % [where, a_on, hid, held, t, a_back]
	if a_on > 0.01 or not hid or held < hud.FOCUS_HOLD - 0.1 or a_back < 0.95:
		_fail(got + "（題は 顔に かかる コマで 消え、FOCUS_HOLD 秒 あとに もどる）")
	else:
		_info(got)
	Game.unload_level()
	await get_tree().process_frame


## おうえんの ハートの つづき：
## ・ミッションの わくの すぐ 下で 出した ハートは、わくの 中に 見えない（friend.gd の _heart_hud_fade）。うえへは
##   HEART_RISE_PX（720 で）まで
## ・カメラから HEART_NEAR_MIN m の すぐ 外で 出た ハートが 2.1 m まで 近づくと うすい（こさ 0.2 より 下。HEART_NEAR_MAX まで の なめらかな うすれ）
## ・顔を 見せる あいだ（show_t）は カメラの 近くの あみめが 切れて いる（顔が すけない）
func _check_cheer_more() -> void:
	var where := "cheer hearts more"
	_fr_clean_start("intestine")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var p = lvl.player
	p.control_enabled = false
	p.invulnerable = 9999.0
	await _sim_wait(1.0, p)
	var zs: Array = []
	for n in get_tree().get_nodes_in_group("friend"):
		if n is Friend and n.kind == "zendama" and not n.is_cheered and lvl.is_ancestor_of(n):
			zs.append(n)
	if zs.size() < 2:
		_fail("%s: ぜんだまきんが 2 ひき いない" % where)
		return
	var cam := get_viewport().get_camera_3d()
	var hud = Game.hud
	# 1) わくの すぐ 下
	hud.open_missions(5.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var f: Friend = zs[0]
	f.set_physics_process(false)
	var mr: Rect2 = hud._mission_panel.get_global_rect()
	var head_sp := Vector2(mr.position.x + 60.0, mr.end.y + 22.0)
	var top := f._top_y() + 0.25
	f.global_position = cam.project_position(head_sp, 8.0) - Vector3.UP * top
	await get_tree().process_frame
	f._hearts()
	var t := 0.0
	var under := 0
	var shown := 0
	var hi := 0.0
	var vh := get_viewport().get_visible_rect().size.y
	while t < 1.2:
		await get_tree().process_frame
		t += get_process_delta_time()
		var rr: Dictionary = hud.hud_rects()
		for mi in get_tree().get_nodes_in_group("cheer_heart"):
			if not f.is_ancestor_of(mi) or not (mi as Node3D).visible:
				continue
			var a: float = ((mi as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a
			if a < 0.05:
				continue
			shown += 1
			var sp := cam.unproject_position((mi as Node3D).global_position)
			hi = maxf(hi, (head_sp.y - sp.y) * 720.0 / vh)
			for k in rr:
				if (rr[k] as Rect2).has_point(sp):
					under += 1
					break
	_info("%s: わくの 下で 出した ハート 見えた %d・わくの 中 %d・頭から 上へ %.0f px" % [where, shown, under, hi])
	if shown == 0:
		_fail("%s: わくの 下で ハートが 見えない（しらべが こわれて いる）" % where)
	if under > 0:
		_fail("%s: ハートが HUD の 札の 中に %d コマ 見える" % [where, under])
	if hi > Friend.HEART_RISE_PX + 30.0:
		_fail("%s: ハートが 頭から %.0f px 上まで とぶ（%.0f px まで）" % [where, hi, Friend.HEART_RISE_PX])
	# 2) カメラの すぐ 外で 出して 近づける
	var cf := -cam.global_transform.basis.z
	f.global_position = cam.global_position + cf * 2.9 - Vector3.UP * top
	await get_tree().process_frame
	f._hearts()
	t = 0.0
	while t < 0.3:
		await get_tree().process_frame
		t += get_process_delta_time()
	f.global_position = cam.global_position + cf * 1.75 - Vector3.UP * top
	await get_tree().process_frame
	await get_tree().process_frame
	var near_n := 0
	var near_a := 0.0
	for mi in get_tree().get_nodes_in_group("cheer_heart"):
		if not f.is_ancestor_of(mi) or mi.get_meta("skip", false):
			continue
		var d := cam.global_position.distance_to((mi as Node3D).global_position)
		if d < Friend.HEART_NEAR_MIN + 0.3:
			near_n += 1
			var a: float = ((mi as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a
			near_a = maxf(near_a, a if (mi as Node3D).visible else 0.0)
	_info("%s: カメラの そばへ 来た ハート %d こ、いちばん こい %.2f" % [where, near_n, near_a])
	if near_n == 0:
		_fail("%s: カメラの そばの ハートが 作れない（しらべが こわれて いる）" % where)
	elif near_a > 0.2:
		_fail("%s: カメラから %.1f m より 近い ハートが こい（%.2f）" % [where, Friend.HEART_NEAR_MIN + 0.3, near_a])
	f.set_physics_process(true)
	# 3) 顔を 見せる あいだ あみめが 切れる
	var g: Friend = zs[1]
	g.global_position = p.global_position + p.heading * 3.0
	await get_tree().physics_frame
	g.cheer()
	var fade_on := 0
	var frames := 0
	t = 0.0
	while t < Friend.SHOW_SEC - 0.1:
		p.velocity = Vector3.ZERO
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if g.show_t <= 0.0:
			break
		frames += 1
		for mat in g.near_mats:
			if mat.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED:
				fade_on += 1
				break
	var back_on := 0
	await _sim_wait(0.4, p)
	for mat in g.near_mats:
		if mat.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER:
			back_on += 1
	_info("%s: 顔を 見せる %d コマ のうち あみめ %d、あとで もどった 材質 %d/%d" % [where, frames, fade_on, back_on, g.near_mats.size()])
	if frames == 0 or fade_on > 0 or back_on < g.near_mats.size():
		_fail("%s: 顔を 見せる あいだ あみめが のこる／あとで もどらない" % where)
	Game.unload_level()
	await get_tree().process_frame


# ---------------------------------------------------------------- 見なおし 22c・22d（カメラの 近くの ひろうもの・なみの ↑）
func _check_pack_g() -> void:
	if _only_place == "" or _only_place == "mouth":
		await _check_pickup_near_fade()
		await _check_pickup_take_opaque()
	if _only_place == "" or _only_place == "esophagus":
		await _check_wave_up_same()


## ひろうものが まっくらな（ぬけて いない）まま 画面に うつって よい 高さ（画面の 高さに たいする 割合）。船の よこの
## ハートは 13〜18 %、前は 船が とおりすぎた ハートが カメラの よこで 24〜31 %（200 px）だった
const PICK_OPAQUE_MAX := 0.20


## ひろうものの モデルの 見える 点（世界）。1 つの メッシュから 400 こまで
static func _pick_points(model: Node3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		for sidx in m.mesh.get_surface_count():
			var arr: PackedVector3Array = m.mesh.surface_get_arrays(sidx)[Mesh.ARRAY_VERTEX]
			for i in range(0, arr.size(), maxi(1, arr.size() / 400)):
				out.append(m.global_transform * arr[i])
	return out


## [画面に 入った ぶんの 高さ（割合）, カメラから いちばん 近い 点の きょり, いちばん 遠い 点の きょり]
func _pick_seen(cam: Camera3D, pts: Array[Vector3]) -> Array:
	var vs := get_viewport().get_visible_rect().size
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var near := INF
	var far := 0.0
	var cxf := cam.global_transform.affine_inverse()
	for c in pts:
		near = minf(near, cam.global_position.distance_to(c))
		far = maxf(far, cam.global_position.distance_to(c))
		if (cxf * c).z > -0.05:
			continue
		var sp := cam.unproject_position(c)
		lo = lo.min(sp)
		hi = hi.max(sp)
	if lo.x == INF:
		return [0.0, near, far]
	var r := Rect2(lo, hi - lo).intersection(Rect2(Vector2.ZERO, vs))
	return [r.size.y / vs.y, near, far]


## その きょりの 画素の こさ（モデルに いま ついて いる 材質の 距離フェード から 読む。ハートの ふちは 見ない。1 ＝ まっくら）。
## ひろうものの 変数（near_far など）を 読むと、材質に とどけるのを やめても 通った
static func _pick_alpha(pk, d: float) -> float:
	for mi in (pk.model as Node3D).find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var mat := m.get_active_material(i) as BaseMaterial3D
			if mat != null and mat.resource_name != "HeartRim" and mat.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED:
				var lo := mat.distance_fade_min_distance
				var hi := mat.distance_fade_max_distance
				# まどは 逆むき（max < min：遠い ほど うすい）にも なる（pickup.gd の _set_even_fade）
				return clampf((d - lo) / (hi - lo if absf(hi - lo) > 0.001 else 0.001), 0.0, 1.0)
	return 1.0


## ハートの ふち（HeartRim の 材質）が 見えて いるか。1 ＝ 見える、0 ＝ 消えて いる、-1 ＝ ふちの 無い もの
static func _pick_rim(pk) -> int:
	for mi in (pk.model as Node3D).find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var mat := m.get_active_material(i) as BaseMaterial3D
			if mat != null and mat.resource_name == "HeartRim":
				return 0 if (mat.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED and mat.distance_fade_min_distance > 900.0) else 1
	return -1


## うしろの 光の いまの こさ（材質の near_alpha）
static func _pick_glow(pk) -> float:
	var v = ((pk.halo as MeshInstance3D).material_override as ShaderMaterial).get_shader_parameter("near_alpha")
	return float(v) if v != null else 1.0


## カメラの 近くを とおる ひろうもの（1 話の 口。ハートは いっぱい ＝ とれない）が、こい（こさ 0.9 いじょう）まま
## PICK_OPAQUE_MAX より 高く うつらない。2 つの 走り：↑ だけ（乱数 1。前は 船が とおりすぎた ハートが 24 %）と、見なおしの
## 「うごいて うつ 子」（乱数 5。前は 船の そばで まがる あいだ 1.5 秒 カメラの 4.5 m に いた ハートが 22 %）。
## ふちと 光は からだに つく：からだが こい（0.9 いじょう）のに ふちが 消える・からだが うすい（0.6 より 下）のに 光が のこる は
## 失敗。走りに カメラの 近くを とおる ものが 無く なったら（しらべが きかない）失敗に する
func _check_pickup_near_fade() -> void:
	for run in [["up", 1], ["child", 5]]:
		# steer_trace.gd と 同じ はじめかた（まえの しらべの セーブ・タッチの 設定で 走りが かわらない）
		SaveData.reset()
		SaveData.set_setting("volume", 0.0)
		SaveData.set_setting("touch", "off")
		Game.test_overrides = {}
		seed(run[1])
		Game.start_episode("ep01", "scene", 0)
		var lvl = Game.level
		while not lvl.started:
			await get_tree().physics_frame
		var t := 0.0
		var max_all := 0.0
		var max_opaque := 0.0
		var worst := ""
		var glow_bad := 0
		var rim_bad := 0
		var rim_worst := ""
		_pc_reset()
		while t < (10.0 if run[0] == "up" else 12.0) and not lvl.finished:
			if run[0] == "up":
				Input.action_press("move_up")
			else:
				_pc_child_step(lvl, lvl.player)
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			var cam := get_viewport().get_camera_3d()
			for pk in get_tree().get_nodes_in_group("pickup"):
				if not is_instance_valid(pk) or pk.get("_taken") == true or not pk.is_visible_in_tree():
					continue
				var seen: Array = _pick_seen(cam, _pick_points(pk.model))
				var h: float = seen[0]
				if h <= 0.0:
					continue
				# からだの いちばん こい ところ（いちばん 近い 点と いちばん 遠い 点の こい ほう）。画素ごとに ぬくと 手前の はし
				# だけ ぬけて、のこりは こい まま 画面の かどに いた（いちばん 近い 点だけ 見る しらべは それを 通した）
				var a := maxf(_pick_alpha(pk, seen[1]), _pick_alpha(pk, seen[2]))
				max_all = maxf(max_all, h)
				if a >= 0.9 and h > max_opaque:
					max_opaque = h
					worst = "t=%.2f %s きょり %.2f m 高さ %.0f %% こさ %.2f" % [t, pk.kind, seen[1], h * 100.0, a]
				# からだが ぬけはじめて いるのに うしろの 光が のこって いる（あなから 白い つぶつぶ）
				if a < 0.6 and _pick_glow(pk) > 0.05:
					glow_bad += 1
				# からだは こいのに ふちだけ 消えた（赤い 口に とける。ふちが 1 コマで もどる）
				if a >= 0.9 and _pick_rim(pk) == 0:
					rim_bad += 1
					if rim_worst == "":
						rim_worst = "t=%.2f きょり %.2f m こさ %.2f" % [t, seen[1], a]
		Input.action_release("move_up")
		_pc_release()
		var where := "1 話の 口 %s（乱数 %d）" % ["↑ だけ" if run[0] == "up" else "うごいて うつ 子", run[1]]
		_info("pickup near fade: %s：いちばん 高い %.0f %%、こい まま いちばん 高い %.1f %%（%s）、ふちが 先に 消えた %d コマ" % [where, max_all * 100.0, max_opaque * 100.0, worst, rim_bad])
		if max_all < PICK_OPAQUE_MAX:
			_fail("pickup near fade: %s で カメラの 近くを とおる ひろうものが ない（いちばん 高くて %.0f %%）。しらべが きかない：べつの 走りを えらぶ" % [where, max_all * 100.0])
		if max_opaque > PICK_OPAQUE_MAX:
			_fail("pickup near fade: %s で カメラの 近くの ひろうものが ぬけずに 画面の %.0f %% の 高さで うつった（%.0f %% まで）：%s" % [where, max_opaque * 100.0, PICK_OPAQUE_MAX * 100.0, worst])
		if glow_bad > 0:
			_fail("pickup near fade: %s で からだが ぬけはじめた ひろうものの うしろの 光が %d コマ のこった" % [where, glow_bad])
		if rim_bad > 0:
			_fail("pickup near fade: %s で からだが こい ハートの ふちが %d コマ 消えた（%s）" % [where, rim_bad, rim_worst])
		Game.unload_level()
		await get_tree().process_frame


## 見なおしの「うごいて うつ 子」（steer_trace.gd の --child と 同じ きまり）：矢印の さす ところへ 本物の キーで。
## 15° より ずれたら ←→、40° いないなら ↑（てきの 6 m 手前で はなす）。13 m より 近い てきが 0.8 秒 見えたら うつ（1 秒 まつ）。
## やっつけたら 1.5 秒 なにも しない
var _pc_aim := 0.0
var _pc_wait := 0.0
var _pc_look := 0.0
var _pc_kills := 0


func _pc_reset() -> void:
	_pc_aim = 0.0
	_pc_wait = 0.0
	_pc_look = 0.0
	_pc_kills = 0


func _pc_release() -> void:
	for k in ["move_left", "move_right", "move_up", "action"]:
		Input.action_release(k)


func _pc_child_step(lvl, p) -> void:
	var dt := get_physics_process_delta_time()
	_pc_wait = maxf(_pc_wait - dt, 0.0)
	_pc_look = maxf(_pc_look - dt, 0.0)
	var m = lvl._mission("defeat") if lvl.has_method("_mission") else null
	if m != null and m.current > _pc_kills:
		_pc_kills = m.current
		_pc_look = 1.5
		_pc_aim = 0.0
	var tp: Vector3 = lvl.current_target_position()
	var turn := 0.0
	var go := false
	if tp != Vector3.INF and _pc_look <= 0.0 and p.control_enabled:
		var to: Vector3 = tp - p.global_position
		to.y = 0.0
		var foe := false
		for e in get_tree().get_nodes_in_group("enemy"):
			if e.get("alive") and (e as Node3D).global_position.distance_to(tp) < 1.0:
				foe = true
		var want := 6.0 if foe else 0.0
		if to.length() > 0.5:
			var ang: float = p.heading.signed_angle_to(to.normalized(), Vector3.UP)
			if absf(ang) > deg_to_rad(15.0):
				turn = signf(ang)
			go = absf(ang) < deg_to_rad(40.0) and to.length() > want + 0.5
	for k in [["move_left", turn > 0.0], ["move_right", turn < 0.0], ["move_up", go]]:
		if k[1]:
			Input.action_press(k[0])
		else:
			Input.action_release(k[0])
	var sees := false
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.get("alive") and e.get("targetable") and (e as Node3D).global_position.distance_to(p.global_position) < 13.0 \
				and p.on_screen_clear(e.fx_center()):
			sees = true
	_pc_aim = _pc_aim + dt if sees else 0.0
	Input.action_release("action")
	if _pc_aim >= 0.8 and _pc_wait <= 0.0 and _pc_look <= 0.0:
		Input.action_press("action")
		_pc_wait = 1.0


## 船が いま とれる ひろうものは ぬけない：カメラを 船の うしろ 2.2・3.6・5.5・7.7 m に おき、ひろうものを 船の まわり
## （ひろえる きょりの すぐ 内がわ、8 方向・上下）に おいて、いちばん 近い 点も まっくら・うしろの 光も ふちも そのまま。
## 船から とおい ひろうものは、カメラから 6 m・12 m では かわらない（ぬけて いない）
func _check_pickup_take_opaque() -> void:
	Game.start_episode("ep01", "scene", 0)
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var pk = null
	for n in get_tree().get_nodes_in_group("pickup"):
		if n.kind == "heart_item":
			pk = n
	if pk == null:
		_fail("pickup take opaque: 1 話の 口に ハートが ない")
		Game.unload_level()
		return
	pk.set_process(false)
	var cam := get_viewport().get_camera_3d()
	var ship: Node3D = lvl.player
	# ハートが へって いる（この ハートを とれる）
	lvl.player.hearts = 1
	var back: Vector3 = (cam.global_position - ship.global_position)
	back.y = 0.0
	back = back.normalized()
	var bad := 0
	var tried := 0
	for cd in [2.2, 3.6, 5.5, 7.7]:
		cam.global_position = ship.global_position + back * cd + Vector3.UP * 1.2
		cam.look_at(ship.global_position)
		for k in 8:
			for up in [-0.3, 0.0, 0.5]:
				var dir := back.rotated(Vector3.UP, TAU * k / 8.0)
				pk.global_position = ship.global_position + dir * (Pickup.TAKE_REACH - 0.05) + Vector3.UP * up
				pk.update_near_fade()
				var seen: Array = _pick_seen(cam, _pick_points(pk.model))
				var a := _pick_alpha(pk, seen[1])
				var glow := _pick_glow(pk)
				var rim_gone := _pick_rim(pk) == 0
				tried += 1
				if a < 0.999 or glow < 0.999 or rim_gone:
					bad += 1
					if bad <= 3:
						_fail("pickup take opaque: カメラ %.1f m・%d 方向：とれる ハートが ぬけた（こさ %.2f、光 %.2f、ふち %s、いちばん 近い %.2f m）" % [cd, k, a, glow, "なし" if rim_gone else "あり", seen[1]])
	# 船から とおい ものは 6 m・12 m で そのまま（カメラは 船の うしろ 5.5 m、ひろうものは 船の 前の よこ）
	cam.global_position = ship.global_position + back * 5.5 + Vector3.UP * 1.2
	cam.look_at(ship.global_position)
	# ハートが へって いる（とれる）ときも、いっぱい（とれない）ときも
	for hearts in [1, 3]:
		lvl.player.hearts = hearts
		for d in [6.0, 12.0]:
			var side := back.cross(Vector3.UP).normalized()
			pk.global_position = cam.global_position - back * sqrt(maxf(d * d - 9.0, 0.0)) + side * 3.0 - Vector3.UP * 1.2
			pk.update_near_fade()
			var seen: Array = _pick_seen(cam, _pick_points(pk.model))
			var a := _pick_alpha(pk, seen[1])
			var glow := _pick_glow(pk)
			var rim_gone := _pick_rim(pk) == 0
			if a < 0.999 or glow < 0.999 or rim_gone:
				_fail("pickup take opaque: ハート %d こで カメラから %.0f m の ハートが かわった（こさ %.2f、光 %.2f、ふち %s）" % [hearts, d, a, glow, "なし" if rim_gone else "あり"])
	# とれない ハート（ハートは いっぱい）は 船の そばでも カメラの 4.5 m で ほぼ ぬけて いる（見なおしの「うごいて うつ 子」の 1.5 秒）
	lvl.player.hearts = 3
	var side2 := back.cross(Vector3.UP).normalized()
	pk.global_position = ship.global_position + side2 * 1.5 - Vector3.UP * 0.6
	# いちばん 近い 点が カメラの 4.5 m に なる まで ずらす
	var seen_i: Array = _pick_seen(cam, _pick_points(pk.model))
	for it in 3:
		pk.global_position += (pk.model.global_position - cam.global_position).normalized() * (4.5 - float(seen_i[1]))
		seen_i = _pick_seen(cam, _pick_points(pk.model))
	pk.update_near_fade()
	var a_i := _pick_alpha(pk, seen_i[1])
	_info("pickup take opaque: とれない ハート（船から %.1f m、いちばん 近い %.2f m）の こさ %.2f" % [pk.global_position.distance_to(ship.global_position), seen_i[1], a_i])
	if a_i > 0.3:
		_fail("pickup take opaque: とれない ハートが 船の そばで カメラの %.2f m に いて ぬけて いない（こさ %.2f）" % [seen_i[1], a_i])
	_info("pickup take opaque: とれる ハート %d / %d が まっくら" % [tried - bad, tried])
	Game.unload_level()
	await get_tree().process_frame


## なみの しょくどうでは ↑ も ↓ も きかない：なにも しない・↑ だけ・↓ だけ が 同じ 走りに なる（ゲート・おちた かず・
## とびらの ふち・つく 時間 0.2 秒 いない）。前は ↑ で なみに つかまる ところが 3.7 m 先に なり、3 話で ゲートが 1 つ へって
## とびらの ふちに ぶつかった（見なおし 22d）。乱数と だえきを きめて くらべる
func _check_wave_up_same() -> void:
	for sc in [["ep03", 1, 2], ["ep02", 1, 0]]:
		var rows := {}
		for act in ["", "move_up", "move_down"]:
			seed(7)
			rows[act] = await _wave_run(sc[0], sc[1], act, sc[2])
		var n: Dictionary = rows[""]
		for act in ["move_up", "move_down"]:
			var r: Dictionary = rows[act]
			var where := "wave %s:%d だえき %d %s" % [sc[0], sc[1], sc[2], act]
			_info("%s: %.2f 秒 ゲート %s おちた %d ふち %d（なにも しない：%.2f 秒 %s %d %d）" % [where, r["t"], r["gates"], r["falls"], r["rims"], n["t"], n["gates"], n["falls"], n["rims"]])
			if r["gates"] != n["gates"] or r["falls"] != n["falls"] or r["rims"] != n["rims"] or absf(float(r["t"]) - float(n["t"])) > 0.2 or not r["done"]:
				_fail("%s が なにも しない と ちがう 走りに なった（なみの 上で ↑↓ は きかない はず）" % where)
			# つぶ あつめ：点・とった バリア・こぼした 回数も 同じ（↑ で つぶが ふえも へりも しない）
			if r["points"] != n["points"] or r["barriers"] != n["barriers"] or r["spills"] != n["spills"]:
				_fail("%s の 点 %d・バリア %d・こぼした %d 回が なにも しない（%d・%d・%d）と ちがう" % [where, r["points"], r["barriers"], r["spills"], n["points"], n["barriers"], n["spills"]])
	Game.unload_level()


func _wave_run(ep_id: String, scene: int, act: String, saliva: int) -> Dictionary:
	Game.test_overrides = {"saliva": saliva}
	Game.start_episode(ep_id, "scene", scene)
	Game.test_overrides = {}
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var peri = lvl.peristalsis
	var t := 0.0
	while t < 60.0 and not lvl.finished:
		if act != "":
			Input.action_press(act)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	if act != "":
		Input.action_release(act)
	return {"done": lvl.finished, "t": t, "gates": peri.gates_text(), "falls": peri.falls, "rims": peri.rim_bumps,
		"points": peri.points, "barriers": peri.barriers, "spills": peri.spills}


# ---------------------------------------------------------------- しょうちょうの おわりの ひと場面（gut_finale.gd。3 話の おわり）
## ゴールが ひらくと あくだまきんの むれが ゴールの 前を ふさぎ、おうえんした ぜんだまきんが おいはらう。
##  1. 出る 前の むれは 遊びに いない（見えない・グループ enemy に いない・ねらえない・当たらない・ふれても へらない）
##  2. ゴールが ひらくと すぐ はじまり、何も おさなくても 10 びょう いないに むれが ぜんぶ 消えて おわる。ハートは へらない
##     （むれにも、そばの ふつうの あくだまきんにも）。↑ を おして いても 船は むれの 手前で とまり、おわると ゴールに 入れる。
##     おくすりで てつだうと はやく おわる
##  3. 決まった 位置で：むれ・たいあたり・うれしい 顔が 画面の 中・HUD の 札の 外・40 px いじょう。船も 見える（キーと タッチ）
##  4. "finale" の ない 場所は 前と 同じ（むれが いない・ゴールの ひとこと・すぐ ゴールに 入れる）
##  5. 船が 遠い ときに ゴールが ひらくと、むれは まだ 出ない（ゴールの ひとこと）。船が 来ると はじまる
func _check_gut_finale_pack() -> void:
	if _only_place == "" or _only_place == "intestine":
		await _check_gut_finale_absent()
		await _check_gut_finale_beat(false)
		await _check_gut_finale_beat(true)
		await _check_gut_finale_view(false)
		await _check_gut_finale_view(true)
		await _check_gut_finale_off()
		await _check_gut_finale_far()
		await _check_gut_finale_words()
		await _check_gut_finale_clear(0.0)
		await _check_gut_finale_clear(1.5)
		await _check_gut_finale_chip()


func _gf_start(touch := false) -> Node:
	seed(7)
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "on" if touch else "off")
	Game.start_stage("intestine")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	lvl.elapsed = 60.0   # はじめの まもり（OPEN_SAFE）の 外
	return lvl


func _gf_end() -> void:
	for a in ["move_up", "move_left", "move_right", "action"]:
		Input.action_release(a)
	Game.test_overrides = {}
	Game.unload_level()
	await get_tree().process_frame
	SaveData.set_setting("touch", "off")


## 船を 道の at m・まんなかに 道の 向きで 置く
func _gf_put(lvl, at: float) -> void:
	var p = lvl.player
	var c: Vector3 = lvl.path.sample(at)["position"]
	var q := PhysicsRayQueryParameters3D.create(c + Vector3.UP * 3.0, c + Vector3.DOWN * 10.0, 1)
	var hit: Dictionary = lvl.get_world_3d().direct_space_state.intersect_ray(q)
	p.global_position = (hit["position"] if not hit.is_empty() else c) + Vector3.UP * 1.2
	p.velocity = Vector3.ZERO
	var f: Vector3 = lvl.path.direction_at(p.global_position)
	f.y = 0.0
	p.heading = f.normalized()
	lvl.camera.snap_to_target()


## ゴール いがいの ミッションを おわった ことに する（ゴールが ひらく）
func _gf_open(lvl) -> void:
	for m in lvl.missions:
		if not m.is_reach():
			m.current = m.count
			m.done = true
	lvl._update_goal_lock()
	lvl.missions_changed.emit()


func _check_gut_finale_absent() -> void:
	var where := "gut finale absent"
	var lvl = await _gf_start()
	var fin = lvl.finale
	if fin == null or fin.gang.size() < 3:
		_fail("%s: しょうちょうに むれが ない（finale=%s）" % [where, fin])
		await _gf_end()
		return
	var p = lvl.player
	p.invulnerable = 0.0
	var h0: int = p.hearts
	# 船を むれの 1 ぴきめの 所に かさねて、まえへ おくすりを うつ
	var spot: Vector3 = fin.gang[0].gang_spot
	_gf_put(lvl, fin.gang_at - 1.0)
	p.global_position = spot + Vector3.UP * 0.1
	var tt := 0.0
	var bad: Array[String] = []
	while tt < 1.5:
		await get_tree().physics_frame
		tt += get_physics_process_delta_time()
		p.velocity = Vector3.ZERO
		if p.shot_timer <= 0.0:
			p._shoot()
		for e in fin.gang:
			if e.visible and not bad.has("見える"):
				bad.append("見える")
			if e.is_in_group("enemy") and not bad.has("グループ enemy"):
				bad.append("グループ enemy")
			if e.targetable and not bad.has("ねらえる"):
				bad.append("ねらえる")
			if e.touch.monitorable or e.touch.is_in_group("enemy_touch"):
				if not bad.has("ふれる"):
					bad.append("ふれる")
			if e.gang_shots > 0 and not bad.has("当たる"):
				bad.append("当たる")
			if lvl.current_target_position().distance_to(e.global_position) < 0.5 and not bad.has("矢印"):
				bad.append("矢印")
	if fin.state != "idle":
		bad.append("state=" + fin.state)
	if p.hearts < h0:
		bad.append("ハート %d → %d" % [h0, p.hearts])
	_info("%s: ゴールが しまって いる あいだ むれの 所で 1.5 びょう うった（%s）" % [where, "なにも ない" if bad.is_empty() else "・".join(bad)])
	if not bad.is_empty():
		_fail("%s: ゴールが ひらく 前の むれが 遊びに いる：%s" % [where, "・".join(bad)])
	await _gf_end()


## 何も おさない（helped：はじめから むれ 3 びきに おくすりを 当てる）。2 つめの じゅうもうの 手前（ふつうの ばあい）
func _check_gut_finale_beat(helped: bool) -> void:
	var where := "gut finale beat (%s)" % ("helped" if helped else "nothing")
	var lvl = await _gf_start()
	var fin = lvl.finale
	var p = lvl.player
	var zones: Array = []
	for z in get_tree().get_nodes_in_group("deliver"):
		if lvl.is_ancestor_of(z):
			zones.append(lvl.path.progress_at(z.global_position))
	zones.sort()
	var at: float = zones[zones.size() - 1] - DeliverZone.HOLD_FRONT
	_gf_put(lvl, at)
	await _sim_wait(0.3, p)
	p.invulnerable = 0.0
	var h0: int = p.hearts
	# そばに ふつうの あくだまきんを 1 ぴき 置く（ひと場面の あいだ ふれても へらない）
	var reg: Enemy = null
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Enemy and e.alive and not e.gang and lvl.is_ancestor_of(e):
			reg = e
			break
	_gf_open(lvl)
	if fin.state != "run":
		_fail("%s: ゴールが ひらいても はじまらない（state=%s）" % [where, fin.state])
		await _gf_end()
		return
	var tt := 0.0
	var gone_t := -1.0
	var done_t := -1.0
	var max_prog := -INF
	var shot := false
	var excuse_bad := "-"
	while tt < 11.0 and done_t < 0.0:
		await get_tree().physics_frame
		tt += get_physics_process_delta_time()
		# 1〜4 びょう 船の 目の 前 1.25 m（ふれる きょり。体どうしは かさならない：0.3 m だと 体が 船を おしだした）に とめる
		if reg != null and is_instance_valid(reg) and reg.alive and tt > 1.0 and tt < 4.0:
			reg.global_position = p.global_position + p.heading * 1.25
			reg.velocity = Vector3.ZERO
			if fin.state == "run" and p.touch_excused(reg) != "finale":
				excuse_bad = p.touch_excused(reg)
		if reg != null and is_instance_valid(reg) and reg.alive and tt > 4.0 and tt - get_physics_process_delta_time() <= 4.0:
			reg.global_position = lvl.path.sample(120.0)["position"] + Vector3.UP   # もとの ほうへ（ふつうの あくだまきんは 80 ％の 所）
		if helped and not shot and fin.gang[0].gang_state == "hold":
			shot = true
			for e in fin.gang:
				e.take_hit(1, p.global_position)
		# ↑ を おしつづける（むれの 手前で とまる こと）
		if tt > 0.5 and not Input.is_action_pressed("move_up"):
			Input.action_press("move_up")
		max_prog = maxf(max_prog, lvl.path.progress_at(p.global_position))
		if gone_t < 0.0 and fin._all_gone():
			gone_t = tt
		if fin.state == "done":
			done_t = tt
	_info("%s: むれが 消えた %.2f びょう、おわり %.2f びょう、たいあたり %d、船の いちばん 先 %.1f m（とめる 線 %.1f m）、ハート %d → %d" % [
		where, gone_t, done_t, fin.rams, max_prog, fin.hold_progress(), h0, p.hearts])
	if done_t < 0.0 or done_t > 10.0:
		_fail("%s: 10 びょう いないに おわらない（%.2f）" % [where, done_t])
	if gone_t < 0.0:
		_fail("%s: むれが のこった" % where)
	if fin.rams < fin.gang.size():
		_fail("%s: たいあたり %d かい（%d ひき ぶん いる）" % [where, fin.rams, fin.gang.size()])
	if p.hearts < h0:
		_fail("%s: ひと場面の あいだに ハートが へった（%d → %d）" % [where, h0, p.hearts])
	if excuse_bad != "-":
		_fail("%s: ひと場面の あいだ ふつうの てきに ふれても まもられない（touch_excused=「%s」）" % [where, excuse_bad])
	if max_prog > fin.hold_progress() + 0.4:
		_fail("%s: 船が むれの 手前で とまらない（%.1f m、線 %.1f m）" % [where, max_prog, fin.hold_progress()])
	if helped and done_t > 0.0 and done_t > 8.0:
		_fail("%s: てつだっても 8 びょう いないに おわらない（%.2f）" % [where, done_t])
	if not helped:
		_gf_nothing_done = done_t
	elif done_t > 0.0 and _gf_nothing_done > 0.0 and done_t >= _gf_nothing_done - 0.5:
		_fail("%s: てつだっても はやく ならない（%.2f、なにも しない %.2f）" % [where, done_t, _gf_nothing_done])
	# おわったら ゴールに 入れる（↑）
	Input.action_press("move_up")
	var t2 := 0.0
	while t2 < 6.0 and not lvl.finished:
		await get_tree().physics_frame
		t2 += get_physics_process_delta_time()
	Input.action_release("move_up")
	if not lvl.finished:
		_fail("%s: おわった あと ↑ で ゴールに 入れない" % where)
	await _gf_end()
var _gf_nothing_done := -1.0


## 決まった 位置（船は とめる 線の 1 m 手前の まんなか）で、むれが 出た とき・たいあたり ごと・うれしい 顔の 絵の 四角。
## たいあたりの GF_SPIN_AT 秒 あと（3 つ）の まわる あくだまきんは どの ぜんだまきんにも GF_SPIN_COVER より 多く かくれない。
## ぜんだまきんは 船の うしろに 出て、船を おいこす ところが 画面に まるごと うつる。うれしい 顔は ぽん！が 消えて から
const GF_MIN_PX := 40.0
const GF_SPIN_AT := [0.1, 0.3, 0.6]   # たいあたりの この 秒 あとに 見る
const GF_SPIN_COVER := 0.5
const GF_GOAL_SAY := "やったね！ ぜんぶ できた！ きいろい わっかの ゴールへ いこう！"   # Level の 既定の goal_say
func _check_gut_finale_view(touch: bool) -> void:
	var where := "gut finale view (%s)" % ("touch" if touch else "keys")
	var lvl = await _gf_start(touch)
	var fin = lvl.finale
	var p = lvl.player
	_gf_put(lvl, fin.hold_progress() - 1.0)
	await _sim_wait(0.5, p)
	_gf_open(lvl)
	var tt := 0.0
	var looks := 0
	var rams := 0
	var risen := false
	var happy_seen := false
	var bad: Array[String] = []
	var min_h := INF
	var spin_due: Array = []        # [秒, Enemy]：たいあたりの GF_SPIN_AT 秒 あと（まわって いる あいて）
	var spins := 0
	var spin_seen := {}
	var worst_cover := 0.0
	var appear := {}                # Friend → 出た とき 船より うしろだったか
	var overtake := {}              # Friend → 船の よこ・うしろで 画面に まるごと うつった
	while tt < 10.0 and fin.state != "done":
		await get_tree().physics_frame
		tt += get_physics_process_delta_time()
		p.velocity = Vector3.ZERO
		var cam := get_viewport().get_camera_3d()
		var vs := get_viewport().get_visible_rect().size
		var sp_at: float = lvl.path.progress_at(p.global_position)
		# 来る なかま：船の うしろに 出て、船を おいこす ところが 画面に うつる
		for f in fin.friends:
			if not f.visible:
				continue
			var fp: float = lvl.path.progress_at(f.global_position)
			if not appear.has(f):
				appear[f] = fp < sp_at
			if fin.arriving(f) and fp <= sp_at + 1.0 and not overtake.has(f):
				var fr: Rect2 = GutFinale.box_of(cam, f.model)
				if fr.has_area() and Rect2(Vector2.ZERO, vs).encloses(fr):
					overtake[f] = true
		# まわって いる あいては なかまの うしろに かくれない
		if fin.rams != rams:
			for e in fin.gang:
				if is_instance_valid(e) and e.gang_state == "spin" and not spin_seen.has(e):
					spin_seen[e] = true
					for at in GF_SPIN_AT:
						spin_due.append([tt + float(at), e])
					spin_due.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		while not spin_due.is_empty() and tt >= float(spin_due[0][0]):
			var e: Enemy = spin_due.pop_front()[1]
			if not is_instance_valid(e) or not e.alive:
				continue
			spins += 1
			var er: Rect2 = GutFinale.box_of(cam, e.model)
			for f in fin.friends:
				var fr2: Rect2 = GutFinale.box_of(cam, f.model)
				if f.visible and er.has_area() and fr2.intersects(er):
					var cov := er.intersection(fr2).get_area() / er.get_area()
					worst_cover = maxf(worst_cover, cov)
					if cov > GF_SPIN_COVER:
						bad.append("まわる あくだまきん %d が ぜんだまきん %d に %.0f ％ かくれる（%s・%s%s）" % [fin.gang.find(e), fin.friends.find(f), cov * 100.0, er, fr2, "・来る とちゅう" if fin.arriving(f) else ""])
		var pose := ""
		if not risen and fin._risen and fin.gang[0].gang_state == "hold":
			risen = true
			pose = "むれ"
		elif fin.rams != rams:
			rams = fin.rams
			pose = "たいあたり %d" % rams
		elif fin.state == "happy" and not happy_seen and fin._happy_t >= 0.5:
			happy_seen = true
			pose = "うれしい 顔"
			# うれしい 顔は ぽん！（わと ほし）が 消えて から
			if not lvl.find_children("*DefeatFx*", "", true, false).is_empty():
				bad.append("うれしい 顔が ぽん！の 下")
		if fin.state == "happy" and fin._happy_t <= get_physics_process_delta_time() * 1.5 \
				and not lvl.find_children("*DefeatFx*", "", true, false).is_empty():
			bad.append("うれしい 顔の はじめに ぽん！が のこる")
		if pose == "":
			continue
		looks += 1
		var rr := _fin_hud_rects()
		var models: Array = []
		for e in fin.gang:
			if is_instance_valid(e) and e.alive and e.visible:
				models.append(["あくだまきん", e.model])
		for f in fin.friends:
			# 来る とちゅう（船を おいこす 前）の なかまは カメラの よこ・うしろに いて よい（上で べつに 見る）
			if f.visible and not fin.arriving(f):
				models.append(["ぜんだまきん", f.model])
		models.append(["船", p.model])
		for mm in models:
			var r: Rect2 = GutFinale.box_of(cam, mm[1])
			if not r.has_area():
				bad.append("%s: %s が カメラの うしろ" % [pose, mm[0]])
				continue
			if mm[0] != "船":
				min_h = minf(min_h, r.size.y)
				if r.size.y < GF_MIN_PX:
					bad.append("%s: %s が %.0f px" % [pose, mm[0], r.size.y])
			if not Rect2(Vector2.ZERO, vs).encloses(r):
				bad.append("%s: %s が 画面の はしで 切れる %s" % [pose, mm[0], r])
			for k in rr:
				if (rr[k] as Rect2).intersects(r):
					bad.append("%s: %s が %s の 下" % [pose, mm[0], k])
	_info("%s: 見た ところ %d（たいあたり %d・うれしい 顔 %s）、いちばん 小さい %.0f px、まわる あいての かくれ いちばん %.0f ％（%d かい）、うしろから 来て おいこす %d / %d" % [
		where, looks, rams, happy_seen, min_h, worst_cover * 100.0, spins, overtake.size(), fin.friends.size()])
	if not risen or rams < fin.gang.size() or not happy_seen:
		_fail("%s: 見る ところが そろわない（むれ %s・たいあたり %d・うれしい 顔 %s）" % [where, risen, rams, happy_seen])
	if spins < fin.gang.size() * 2:
		_fail("%s: まわる あくだまきんを %d かいしか 見て いない" % [where, spins])
	for f in fin.friends:
		if not appear.get(f, false):
			_fail("%s: ぜんだまきんが 船の うしろから 来ない（船より 先に 出た）" % where)
		if not overtake.has(f):
			_fail("%s: ぜんだまきんが 船を おいこす ところが 画面に うつらない" % where)
	for b in bad:
		_fail("%s: %s" % [where, b])
	await _gf_end()


func _check_gut_finale_off() -> void:
	var where := "gut finale off"
	Game.test_overrides = {"finale": {}}
	var lvl = await _gf_start()
	var p = lvl.player
	var gangs := 0
	for e in get_tree().get_nodes_in_group("enemy") + lvl.get_children():
		if e is Enemy and e.gang:
			gangs += 1
	if lvl.finale != null or gangs > 0:
		_fail("%s: \"finale\" の ない 場所に むれが いる（finale=%s gang=%d）" % [where, lvl.finale, gangs])
	_gf_put(lvl, lvl.path.progress_at(lvl.goal.global_position) - 9.0)
	await _sim_wait(0.3, p)
	_said.clear()
	_gf_open(lvl)
	var gs := String(lvl.stage.get("goal_say", GF_GOAL_SAY))
	var said := false
	for s2 in _said:
		if String(s2[1]) == gs:
			said = true
	if not said:
		_fail("%s: ゴールの ひとこと「%s」が 出ない" % [where, gs])
	Input.action_press("move_up")
	var tt := 0.0
	while tt < 4.0 and not lvl.finished:
		await get_tree().physics_frame
		tt += get_physics_process_delta_time()
	Input.action_release("move_up")
	_info("%s: ゴールまで %.2f びょう" % [where, tt])
	if not lvl.finished:
		_fail("%s: ↑ で 4 びょう いないに ゴールに 入れない（前と ちがう）" % where)
	await _gf_end()


func _check_gut_finale_far() -> void:
	var where := "gut finale far"
	var lvl = await _gf_start()
	var fin = lvl.finale
	var p = lvl.player
	_gf_put(lvl, 100.0)
	await _sim_wait(0.3, p)
	_said.clear()
	_gf_open(lvl)
	await _sim_wait(1.0, p)
	var gs := String(lvl.stage.get("goal_say", GF_GOAL_SAY))
	var said := false
	for s2 in _said:
		if String(s2[1]) == gs:
			said = true
	if fin.state != "wait" or fin.gang[0].visible:
		_fail("%s: 船が 遠いのに はじまった（state=%s）" % [where, fin.state])
	if not said:
		_fail("%s: 遠い ときに ゴールの ひとこと「%s」が 出ない" % [where, gs])
	_gf_put(lvl, fin.gang_at - GutFinale.NEAR + 1.0)
	await _sim_wait(0.2, p)
	if fin.state != "run":
		_fail("%s: 船が %.0f m まで 来ても はじまらない（state=%s）" % [where, GutFinale.NEAR, fin.state])
	_info("%s: 遠い ときは まつ（%s）、近づくと はじまる（%s）" % [where, "wait", fin.state])
	await _gf_end()


## ピコの ひとこと 3 つは ふつうの はばで 1 行・文の きまり。データの しらべ（_check_finale）は こわした 写しを 落とす
func _check_gut_finale_words() -> void:
	var where := "gut finale words"
	var cfg: Dictionary = StageDB.get_stage("intestine").get("finale", {})
	await _gf_start()
	for k in ["start_say", "win_say", "go_say"]:
		var tx := String(cfg.get(k, ""))
		var n: int = Game.hud.msg_lines(tx)
		_info("%s: %s「%s」%d 行" % [where, k, tx, n])
		if n != 1:
			_fail("%s: %s が ふつうの はばで %d 行（1 行に する）" % [where, k, n])
	await _gf_end()
	var bad: Array[String] = []
	EpisodeDB._check_finale(bad, "ok", cfg)
	if not bad.is_empty():
		_fail("%s: いまの データが しらべに 落ちる：%s" % [where, bad])
	for broken in [{"gang": "akudama", "friends": "zendama", "count": 9, "start_say": "あ", "win_say": "い"},
			{"gang": "akudama", "friends": "zendama", "start_say": "あ", "win_say": "い", "speed": 2},
			{"gang": "akudama", "start_say": "あ", "win_say": "い"},
			{"gang": "akudama", "friends": "zendama", "start_say": "", "win_say": "い"},
			{"gang": "akudama", "friends": "zendama", "start_say": "あ", "win_say": "い", "go_say": "ゴールへ行こう"}, "akudama"]:
		var b2: Array[String] = []
		EpisodeDB._check_finale(b2, "broken", broken)
		if b2.is_empty():
			_fail("%s: こわした データを しらべが 見のがす：%s" % [where, broken])
	var ep: Dictionary = EpisodeDB.EPISODES[2].duplicate(true)
	ep["scenes"][ep["scenes"].size() - 1]["finale"] = true
	var found := false
	for l in EpisodeDB.validate_episode(ep, 3):
		if "finale" in l:
			found = true
	if not found:
		_fail("%s: 場面の \"finale\": true を しらべが 見のがす" % where)


## クリアの しゅんかん：ひと場面の あと ↑ で ゴールに 入る 船に、ぜんだまきんが かさならない（前は まんなかの 1 ぴきが
## ゴールの 前に いて、船が つっこんで 船の 中に 入った）。おわってから クリアの 1.2 びょう あとまで 毎コマ、なかまの
## 画面の 四角が 船の 四角に かさなる わりあいが GF_CLEAR_OVER より 少ない こと。side は 船の よこの ずれ（m。0 ＝ まんなか）
const GF_CLEAR_OVER := 0.1
func _check_gut_finale_clear(side: float) -> void:
	var where := "gut finale clear (side %.1f)" % side
	var lvl = await _gf_start()
	var fin = lvl.finale
	var p = lvl.player
	_gf_put(lvl, fin.hold_progress() - 1.0)
	if side != 0.0:
		var f: Vector3 = lvl.path.direction_at(p.global_position)
		f.y = 0.0
		p.global_position += Vector3(-f.z, 0.0, f.x).normalized() * side
		lvl.camera.snap_to_target()
	await _sim_wait(0.5, p)
	_gf_open(lvl)
	var tt := 0.0
	while tt < 12.0 and fin.state != "done":
		await get_tree().physics_frame
		tt += get_physics_process_delta_time()
		p.velocity = Vector3.ZERO
	if fin.state != "done":
		_fail("%s: ひと場面が おわらない（state=%s）" % [where, fin.state])
		await _gf_end()
		return
	# おわった あと「ゴールへ いこう！」（"go_say"）を 4 びょう いないに 言う（うれしい ひとことが 読める あいだは まつ）
	var go_tx := String(fin.cfg.get("go_say", ""))
	_said.clear()
	var tg := 0.0
	var go_at := -1.0
	while tg < 4.0 and go_at < 0.0 and go_tx != "":
		await get_tree().physics_frame
		tg += get_physics_process_delta_time()
		p.velocity = Vector3.ZERO
		for s2 in _said:
			if String(s2[1]) == go_tx:
				go_at = tg
	if go_tx != "" and go_at < 0.0:
		_fail("%s: おわった あと「%s」が 4 びょう いないに 出ない" % [where, go_tx])
	# クリアの あとも 場所を のこす（テストでは 0.2 びょうで つぎへ 行く：クリアの 1.2 びょう あとまで 見る）
	if lvl.cleared.is_connected(Game._on_level_cleared):
		lvl.cleared.disconnect(Game._on_level_cleared)
	Input.action_press("move_up")
	var worst := 0.0
	var worst_at := ""
	var after := -1.0
	var t2 := 0.0
	var nears := 0
	while t2 < 10.0 and (after < 0.0 or t2 - after < 1.2):
		await get_tree().physics_frame
		t2 += get_physics_process_delta_time()
		if not is_instance_valid(lvl) or not is_instance_valid(p):
			break   # クリアの あと 場所が かわった
		if lvl.finished and after < 0.0:
			after = t2
			Input.action_release("move_up")
		var cam := get_viewport().get_camera_3d()
		var sr: Rect2 = GutFinale.box_of(cam, p.model)
		if not sr.has_area():
			continue
		for f in fin.friends:
			if not is_instance_valid(f) or not f.visible:
				continue
			var lat: float = absf(lvl._lat(f.global_position) - lvl._lat(p.global_position))
			if lat < GutFinale.HAPPY_CLEAR - 0.2:
				nears += 1
			var fr: Rect2 = GutFinale.box_of(cam, f.model)
			if fr.has_area() and fr.intersects(sr):
				var o := fr.intersection(sr).get_area() / sr.get_area()
				if o > worst:
					worst = o
					worst_at = "%s %.2f びょう" % ["クリアの" if after >= 0.0 else "おわって", (t2 - after) if after >= 0.0 else t2]
	Input.action_release("move_up")
	_info("%s: おわって %.2f びょうで「%s」、クリアまで %.2f びょう、クリアの あと %.2f びょう 見た、なかまと 船の かさなり いちばん %.0f ％（%s）、船の 線に 近い コマ %d" % [where, go_at, go_tx, after, t2 - after, worst * 100.0, worst_at, nears])
	if after < 0.0:
		_fail("%s: ↑ で ゴールに 入れない" % where)
	if worst > GF_CLEAR_OVER:
		_fail("%s: ぜんだまきんが 船に %.0f ％ かさなる（%s）" % [where, worst * 100.0, worst_at])
	await _gf_end()


## カードの しらせ（ふだ）は 見て ほしい もの（hud.focus_box()：むれと なかま）に かからない。むれが 立った ところで
## しらせを むれの まん中に 置いて（いつもの ところも そこに して）、1 びょう 見る：よそへ うつるか、かくれて まつ こと
## （前は いつもの ところが むれの 上でも そこに 出た）
func _check_gut_finale_chip() -> void:
	var where := "gut finale chip"
	var lvl = await _gf_start()
	var fin = lvl.finale
	var p = lvl.player
	_gf_put(lvl, fin.hold_progress() - 1.0)
	await _sim_wait(0.5, p)
	_gf_open(lvl)
	var tt := 0.0
	while tt < 5.0 and not (fin._risen and fin.gang[0].gang_state == "hold"):
		await get_tree().physics_frame
		tt += get_physics_process_delta_time()
		p.velocity = Vector3.ZERO
	var hud = Game.hud
	var fb: Rect2 = hud.focus_box()
	var cards: Dictionary = StageDB.get_stage("intestine")["cards"]
	var key: String = String(cards.keys()[0])
	hud.show_card_chip(cards[key], key, "intestine", false)
	await get_tree().process_frame
	var chip: Control = hud.card_chip()
	if chip == null or not fb.has_area():
		_fail("%s: しらせか むれの 四角が ない（chip=%s focus=%s）" % [where, chip, fb])
		await _gf_end()
		return
	var spot: Vector2 = fb.get_center() - chip.size * 0.5
	hud._chip_home = spot
	chip.position = spot
	var over := 0
	var shown := 0
	var t2 := 0.0
	while t2 < 1.0:
		await get_tree().physics_frame
		t2 += get_physics_process_delta_time()
		p.velocity = Vector3.ZERO
		var c: Control = hud.card_chip()
		if c == null or not c.visible or c.modulate.a < 0.05:
			continue
		shown += 1
		if c.get_global_rect().intersects(hud.focus_box()):
			over += 1
	_info("%s: むれの 上に 置いた しらせ：見えた コマ %d、むれに かかった コマ %d（まって いる %s）" % [where, shown, over, hud.chip_waiting()])
	if over > 2:
		_fail("%s: しらせが むれ・なかまの 上に %d コマ のこる" % [where, over])
	await _gf_end()


# ================================================================ しょくどうの ミニゲーム（ねんえきの つぶ あつめ。part 1）
const BeadView := preload("res://tests/bead_view.gd")
const ArriveView := preload("res://tests/arrive_view.gd")
const BeadStats := preload("res://tests/bead_stats.gd")

## --pack=eso_game[:cam] ：おわりの しらべの まとまり 1 つ だけを 回す（なおしながら 回す・わざと こわして 落ちる ことを 見る）
func _run_only_pack(spec: String) -> void:
	var parts := spec.split(":")
	_pack_part = parts[1] if parts.size() > 1 else ""
	match parts[0]:
		"eso_game":
			_only_place = "esophagus"
			await _check_eso_game_pack()
		"ui_art":
			pass   # UI の 絵の 受け口（_check_ui_art）は いつも はじめに 走る：それ だけを 回す とき
		"hop_tags":
			# みちの ちずの ふだ・スタンプの かさなり（_check_hop_tags）だけ：地図の しるしの 大きさを さわった とき
			await _check_hop_tags()
		"hud_cover":
			# しょくどうの 場面の HUD の 広さ（_hp_cover）だけ：よみだしを さわった とき
			await _hp_cover("ep02", 1)
			await _hp_cover("ep03", 1)
		"guide_yield":
			# そうじゅうの てびきが てきに ゆずる ところ（_check_guide_yield）だけ：てびきの 下の 置き場を さわった とき
			await _check_guide_yield(false)
			await _check_guide_yield(true)
			for fr in [0, 40, 120]:
				await _check_guide_yield_hud(false, fr)
				await _check_guide_yield_hud(true, fr)
		_:
			_fail("--pack=%s: そんな まとまりは ない（eso_game・ui_art・hop_tags・hud_cover・guide_yield）" % spec)


var _pack_part := ""

func _eg_wants(part: String) -> bool:
	return _pack_part == "" or _pack_part == part


## わざと こわす しるし（環境変数 EG_BREAK=<名前>。しらべが 本当に 落ちる ことを 見せる とき だけ。ふだんは 空）
func _eg_break(name: String) -> bool:
	return OS.get_environment("EG_BREAK") == name


## しょくどうの ミニゲーム（part 1：ほしい ものが ある）。
##  cam   なみの カメラ：1 秒 先の つぶが 船の 四角の 上 60 px いじょう・0.45〜2 秒 先の 道が 60 px いじょう・1 秒ごとの コマの
##        4 分の 3 いじょうで つぶが 3 つ いじょう ぜんぶ 見える・カメラが わ・しんぞうの ふくらみに 入らない
##  course  コースの きまり（Peristalsis.course_problems）：どの だんも・かたまり あり なしで 空。きまり 1 つずつ こわすと 文が 出る
##  look    見た目：あわは 光らない・ふちは ゆかより 暗い・かげが ある、つぶは いちばん あざやか、ハートの ひろいものは 出ない
##  beads   つぶ：とれる きょり 1.8 m・ひとまたぎで とびこさない・船へ とんで はじける（船の 子・0.4 秒で 消える）・音・
##          よみだしの かずと はずみ・とりのがした つぶは 船の うしろで 消える・自動操縦は ひもを たどる
##  lane・track（part 1）、score・spill・dare・rows・readout・chips・ghost（part 2 前半。説明は ファイルの おわりの しらべの 上）、
##  tally・result・texts・easy・players（part 2 後半）、trip・barrier・after（part 3：とった バリアが い（胃）で きく。ファイルの いちばん おわり）、
##  arrive（ついた ときの 絵：船が 平ら・かくれない・小さく ならない、わが まるごと、ゴールの わが 無い、HUD が 船に かからない、
##  ピコの ひとことが うごかない）、ring（い（胃）の バリアの わ：カメラが よると ちぢんで 消える・ゆかに もぐらない）
func _check_eso_game_pack() -> void:
	if not (_only_place == "" or _only_place == "esophagus"):
		return
	if _eg_wants("cam"):
		await _check_eso_cam()
	if _eg_wants("course"):
		await _check_eso_course()
	if _eg_wants("look"):
		await _check_eso_look()
	if _eg_wants("beads"):
		await _check_eso_beads()
	if _eg_wants("lane"):
		await _check_eso_lane()
	if _eg_wants("track"):
		await _check_eso_track()
	# part 2 前半（しらべは ファイルの おわり）
	if _eg_wants("score"):
		await _check_eso_score()
	if _eg_wants("spill"):
		await _check_eso_spill()
	if _eg_wants("dare"):
		await _check_eso_dare()
		await _check_eso_dare_far()
	if _eg_wants("rows"):
		await _check_eso_rows()
	if _eg_wants("readout"):
		await _check_eso_readout()
	if _eg_wants("chips"):
		await _check_eso_chips()
	if _eg_wants("ghost"):
		await _check_eso_ghost()
	# part 2 後半（しらべは ファイルの おわり）
	if _eg_wants("tally"):
		await _check_eso_tally()
	if _eg_wants("result"):
		await _check_eso_result()
	if _eg_wants("texts"):
		await _check_eso_texts()
	if _eg_wants("easy"):
		await _check_eso_easy()
	if _eg_wants("players"):
		await _check_eso_players()
	# part 3（とった バリアが あとの 場面で きく。しらべは ファイルの いちばん おわり）
	if _eg_wants("trip"):
		await _check_eso_trip()
	if _eg_wants("barrier"):
		await _check_eso_barrier()
	if _eg_wants("after"):
		await _check_eso_after()
	# 点検の あとの 直し（しらべは ファイルの いちばん おわり）
	if _eg_wants("lumps"):
		await _check_eso_lumps()
	if _eg_wants("passed"):
		await _check_eso_passed()
	if _eg_wants("line"):
		await _check_eso_first_line()
	if _eg_wants("sight"):
		await _check_eso_sight()
	# ついた ときの 絵・バリアの わの 大きさ（しらべは ファイルの いちばん おわり）
	if _eg_wants("arrive"):
		await _check_eso_arrive()
	if _eg_wants("ring"):
		await _check_eso_ring()
	if _pack_part == "save":   # セーブの けっかの きまり（いつもは はじめの セーブの しらべで 走る。ここは 1 つだけ 回す とき）
		_check_save_pass()


## なみに のる 1 回を 走らせる：mode（_eso_run と 同じ：none・left・right・up・pilot・tap04…）、sets（場面の 上書き）。
## each（Callable(lvl, t)）を 毎コマ よぶ。乱数・セーブ・タッチは きめて から
func _eg_ride(ep_id: String, scene: int, mode: String, sets: Dictionary, each: Callable, limit := 60.0) -> Node:
	seed(20261217)
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "off")
	var s2 := {"saliva": 0}
	s2.merge(sets, true)
	Game.test_overrides = s2
	Game.start_episode(ep_id, "scene", scene)
	Game.test_overrides = {}
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var t := 0.0
	while t < limit and not lvl.finished:
		if mode == "pilot":
			Autopilot.drive(lvl, get_tree())
		elif mode == "up":
			Input.action_press("move_up")
		elif mode == "left" or mode == "right":
			Input.action_press("move_" + mode)
		elif mode.begins_with("tap"):
			var per := float(mode.substr(3)) / 10.0
			var lft := int(t / per) % 2 == 0
			Input.action_release("move_right" if lft else "move_left")
			Input.action_press("move_left" if lft else "move_right")
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if each.is_valid():
			each.call(lvl, t)
	for a in ["move_up", "move_left", "move_right"]:
		Input.action_release(a)
	lvl.player.autopilot_target = Vector3.INF
	return lvl


var _eg_cam := {}
var _eg_view: BeadView = null

func _eg_cam_each(lvl, t: float) -> void:
	var peri = lvl.peristalsis
	if peri == null or lvl.finished:
		return
	var cam: Camera3D = lvl.get_viewport().get_camera_3d()
	# わ・ふくらみとの すきまは 毎コマ（とびらの 前で カメラが 下がる あいだも）
	var rg: float = _eg_view.ring_gap(peri, cam.global_position)
	if rg < float(_eg_cam["ring"]):
		_eg_cam["ring"] = rg
		_eg_cam["ring_at"] = lvl.path.progress_at(lvl.player.global_position)
	_eg_cam["pad"] = minf(float(_eg_cam["pad"]), _eg_view.pad_gap(peri, cam.global_position))
	if t < float(_eg_cam["next"]):
		return
	_eg_cam["next"] = float(_eg_cam["next"]) + 1.0
	# 1 秒ごとの コマ：なみに のって いて、カメラが 上がりきって いる あいだ（とびらの 前で 下がる ところは 数えない）
	if not peri.riding or (lvl.camera.ride < 0.99 and not _eg_break("cam_marks")):
		return
	var f: Dictionary = _eg_view.frame(lvl)
	_eg_cam["frames"] = int(_eg_cam["frames"]) + 1
	if f["y_1s"] != INF:
		_eg_cam["with_bead"] = int(_eg_cam["with_bead"]) + 1
		_eg_cam["above"] = minf(float(_eg_cam["above"]), float(f["above"]))
	_eg_cam["span"] = minf(float(_eg_cam["span"]), float(f["span"]))
	if int(f["visible"]) >= 3:
		_eg_cam["vis3"] = int(_eg_cam["vis3"]) + 1
	if float(f["next_px"]) > 0.0:
		_eg_cam["next_px"] = minf(float(_eg_cam["next_px"]), float(f["next_px"]))


## なみの カメラ（設計 3 章の 合格の しるし）。見本の つぶ（まんなかと みぎの レーンに 6 m おき）で、だん 1・2、なにも おさない・
## → おしつづけ・← おしつづけ。描いた つぶの 位置（MultiMesh に 書いた 写し）を カメラで うつして はかる。
## こわれると：前の カメラ（場面の wave_cam 0）では 1 秒 先の つぶが 船の うしろに かくれ、道が 25 px に つぶれる
func _check_eso_cam() -> void:
	var sets := {"course": BeadView.mock_course(), "lumps": 0}
	# こわす：cam ＝ 前の カメラ（上がらない）、cam_marks ＝ 前の カメラの まま 合格の しるしを はかる（しるしが 落ちる ことを 見る）
	if _eg_break("cam") or _eg_break("cam_marks"):
		sets["wave_cam"] = 0.0
	for c in [["ep03", 1, "none"], ["ep03", 1, "right"], ["ep02", 1, "left"]]:
		var where := "eso cam %s:%d %s" % [c[0], c[1], c[2]]
		_eg_cam = {"next": 1.0, "frames": 0, "with_bead": 0, "above": INF, "span": INF, "vis3": 0, "ring": INF, "ring_at": 0.0, "pad": INF, "next_px": INF}
		_eg_view = BeadView.new()
		var lvl = await _eg_ride(c[0], c[1], c[2], sets, _eg_cam_each)
		var e := _eg_cam
		_info("%s: コマ %d、1 秒 先の つぶ 船の 上 いちばん 小さい %.0f px（%d コマ）、0.45〜2 秒 先の 道 いちばん 小さい %.0f px、つぶ 3 つ いじょう 見えた %d コマ、わとの すきま いちばん 小さい %.2f m（%.0f m の ところ）、ふくらみ %.2f" % [
			where, e["frames"], e["above"], e["with_bead"], e["span"], e["vis3"], e["ring"], e["ring_at"], e["pad"]])
		if not lvl.finished:
			_fail("%s: 60 秒で つかない" % where)
		if int(e["frames"]) < 12:
			_fail("%s: なみに のって カメラが 上がった コマが %d（12 いじょう。場面の wave_cam・カメラの ride）" % [where, e["frames"]])
			continue
		# 船の レーンに つぶの ある 走り（まんなか・みぎ）だけ：1 秒 先の つぶ
		if c[2] != "left":
			if int(e["with_bead"]) < 10:
				_fail("%s: 船の レーンの 1 秒 先に つぶの ある コマが %d（10 いじょう）" % [where, e["with_bead"]])
			elif float(e["above"]) < 60.0:
				_fail("%s: 1 秒 先の つぶが 船の 四角の 上 %.0f px（60 px いじょう）" % [where, e["above"]])
		if float(e["span"]) < 60.0:
			_fail("%s: 0.45〜2 秒 先の 道が 画面で %.0f px（60 px いじょう）" % [where, e["span"]])
		if int(e["vis3"]) * 4 < int(e["frames"]) * 3:
			_fail("%s: つぶが 3 つ いじょう ぜんぶ 見えた コマが %d／%d（12 コマに 9 いじょう）" % [where, e["vis3"], e["frames"]])
		# 設計 11 章の 7：船の 前の つぎの 3 つの つぶは どれも 画面で 14 px いじょう
		_info("%s: つぎの 3 つの つぶの いちばん 小さい 高さ %.0f px" % [where, e["next_px"]])
		if float(e["next_px"]) < BeadView.MIN_PX:
			_fail("%s: 船の 前の つぎの 3 つの つぶの いちばん 小さい 高さが %.0f px（%d px いじょう）" % [where, e["next_px"], int(BeadView.MIN_PX)])
		if float(e["ring"]) < 0.0:
			_fail("%s: カメラが きんにくの わに 入った（すきま %.2f m、道の %.0f m）" % [where, e["ring"], e["ring_at"]])
		if float(e["pad"]) < 1.0:
			_fail("%s: カメラが しんぞうの ふくらみに 入った（%.2f。1 より 小さいと 中）" % [where, e["pad"]])
	_eg_view = null


## しょくどうの ある 組み合わせ ぜんぶ：[名前, だん, かたまりの かず]。だん 1〜4（かたまり なし）と、しょくどうを とおる 話の
## 場面（その 場面の かたまりの かず）を やさしく して いない・1 だん・2 だん やさしく した とき（だんは 1 より 下がらない）
func _eg_combos() -> Array:
	var combos: Array = []
	var seen := {}
	for st in range(1, 5):
		combos.append(["step %d" % st, st, 0])
		seen["%d/0" % st] = true
	for ep in EpisodeDB.EPISODES:
		for i in ep["scenes"].size():
			var sc: Dictionary = ep["scenes"][i]
			if sc["place"] != "esophagus":
				continue
			for ease in 3:
				var st := maxi(1, EpisodeDB.place_step(ep["id"], i) - ease)
				var key := "%d/%d" % [st, int(sc.get("lumps", 0))]
				if not seen.has(key):
					seen[key] = true
					combos.append(["%s:%d ease %d（step %d）" % [ep["id"], i, ease, st], st, int(sc.get("lumps", 0))])
	return combos


## コースの 行（道の m が m0 の もの。kind ＝ "beads"・"big"・"bubble"・"row"）
func _eg_entry(course: Array, kind: String, m0: float) -> Dictionary:
	for e in course:
		if (e as Dictionary).has(kind) and absf(float((e as Dictionary).get("m", -1.0)) - m0) < 0.01:
			return e
	_fail("eso course: コースに %s（%.0f m）が ない（しらべの こわしかたを データに 合わせる）" % [kind, m0])
	return {}


## コースの きまり（設計 5 章）。
##  1. データと 本物：道の 長さ（Peristalsis.PATH_M）・せまい ところ（narrows）・とびら（door_at）が 場所の モデルと 合う
##  2. どの だん（1〜4）も、かたまり なし（0）・あり（9）で course_problems() が 空
##  3. きまり 1 つずつ：2 だんめの コースの 写しを 1 か所 こわすと、その きまりの 文が 出る（出た 文を まとめに 書く）
func _check_eso_course() -> void:
	var eso := StageDB.get_stage("esophagus")
	Game.start_stage("esophagus")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var total: float = lvl.path.total
	var peri = lvl.peristalsis
	var gate_at: Array = []
	for g in peri.gates:
		gate_at.append(float(g["prog"]))
	var door_m: float = float(peri._cardia["prog"]) if not peri._cardia.is_empty() else -1.0
	Game.unload_level()
	if absf(total - Peristalsis.PATH_M) > 0.5:
		_fail("eso course: 道の 長さが %.1f m（Peristalsis.PATH_M は %.1f）" % [total, Peristalsis.PATH_M])
	var nar: Array = eso.get("narrows", [])
	for i in nar.size():
		if i >= gate_at.size() or absf(float(nar[i]) * total - float(gate_at[i])) > 4.0:
			_fail("eso course: せまい ところ %d の データ（%.0f m）が 本物の わ（%s）と 4 m より ずれて いる" % [i + 1, float(nar[i]) * total, gate_at])
	if absf(float(eso.get("door_at", 0.0)) * total - door_m) > 1.5:
		_fail("eso course: とびらの データ door_at（%.1f m）が 本物の とびら（%.1f m）と ずれて いる" % [float(eso.get("door_at", 0.0)) * total, door_m])
	var combos := _eg_combos()
	var with_lumps := 0
	for cb in combos:
		var st: int = cb[1]
		var lumps: int = cb[2]
		with_lumps += 1 if lumps > 0 else 0
		var stage := eso.duplicate(true)
		stage["lumps"] = lumps
		stage["step"] = st
		var row := StageDB.ladder_row(eso, st)
		if _eg_break("course") and st == 2:
			var bc: Array = Peristalsis.course_of(stage, row).duplicate(true)
			(_eg_entry(bc, "beads", 162.0)["beads"] as Array)[1] = -0.5
			stage["course"] = bc
		var probs := Peristalsis.course_problems(stage, row, total)
		var beads := Peristalsis.course_beads(stage, row, total)
		var nb := 0
		var ns := {}
		for bd in beads:
			if not bd["big"]:
				nb += 1
				ns[int(bd["string"])] = true
		_info("eso course %s lumps %d: つぶ %d こ、ひも %d 本、大きい つぶ %d こ、じゃまもの %d こ、きまりの 文 %d" % [cb[0], lumps, nb, ns.size(), beads.size() - nb,
			Peristalsis.plan(stage, row, total).size(), probs.size()])
		# うごかない 船の 点（しらせ だけ。バリアの しるしは part 2 が きめる：いちばん 多い 点の 40 % より 5 点 いじょう 下）
		var lz: Dictionary = Peristalsis.lazy_points(stage, row, total)
		_info("eso course %s lumps %d: いちばん 多い 点 %d（40 %% は %.1f）、うごかない 船の 点 まんなか %d（つぶ %d）・ひだり %d（%d）・みぎ %d（%d）" % [cb[0], lumps, lz["max"], float(lz["max"]) * 0.4,
			lz["lazy"][0.0], lz["beads"][0.0], lz["lazy"][-Peristalsis.LAZY_SIDE], lz["beads"][-Peristalsis.LAZY_SIDE], lz["lazy"][Peristalsis.LAZY_SIDE], lz["beads"][Peristalsis.LAZY_SIDE]])
		for pr in probs:
			_fail("eso course %s lumps %d: %s" % [cb[0], lumps, pr])
	if with_lumps == 0:
		_fail("eso course: かたまりの ある 場面（カルテ 2 の しょくどう）を 1 つも しらべて いない")
	# きまり 1 つずつ（2 だんめ・かたまり なし。1 つめの きまりだけ 1 だんめも）
	var cases := [
		["ひもの つぶの かず", "こ（5〜7 こ）"], ["レーンで おわる", "レーンで おわらない"], ["前の ひもの レーンから", "から はじまらない"],
		["ひもの あいだ", "前の ひもとの あいだが"], ["よこの はやさ", "よこの はやさが"], ["レーン 2 つ", "レーンを 2 つ かえる"],
		["まんなかで はじまる", "まんなかの レーンで はじまらない"], ["1.5 秒 いない", "1.5 秒 いない"], ["みぎへ まがる", "みぎへ まがらない"],
		["つぶの かず", "つぶが ぜんぶで"], ["あわは レーンに", "レーンの まんなかに ない（よこ"], ["ひも 2 本の あと", "ひも 2 本が すぎる 前"],
		["はじめは ひもの よこ", "はじめの じゃまものが ひもの レーンの 中"], ["じゃまものの あいだ", "前の じゃまものとの あいだが"],
		["せまい ところから はなす", "に 近い（12 m いじょう）"], ["つぶと じゃまもの", "の ところの 船との あいだが"], ["ひもの あいだの 道", "ひもを たどる 船の 道の 上"],
		["しんぞうの ところ", "−1.0 m より ひだりに おかない"], ["大きい つぶ 3 つ", "大きい つぶが 2 こ"],
		["大きい つぶは となり", "ひだり となりに ない"], ["大きい つぶの 先の あわ", "先に あわが ない"], ["とびらの 前の 大きい つぶ", "手前の まんなかに ない"],
		["どの レーンも", "いる だけで つぶの"], ["つぶの ない あいだ", "に つぶ が ない"], ["うごく わけの ない あいだ", "に うごく わけ"],
			["だんの bubbles", "だんの bubbles が"], ["かたまりと つぶ（1 だんめ）", "かたまり（"],
		# part 2：大きい つぶ 1 の 先の あわ・あわの 列（きまり 9）
		["大きい つぶ 1 の 先の あわ", "大きい つぶ 1（49 m）の レーンの 12〜16 m 先に あわが ない"], ["はじめは 列で ない", "はじめの じゃまものが あわの 列"],
		["列は となりあう 2 つ", "となりあう レーン 2 つを ふさいで いない"], ["列の あいた レーンを ひもが とおる", "を とおらない（ひもは"],
		["列の そばの つぶ", "あいた レーンに つぶが ない"], ["列へ つれて いく ひも", "つれて くる ひもが みじかい"],
		["列は しんぞうの ところの 外", "の 中に ある"], ["だんの rows", "だんの rows が"],
	]
	for c in cases:
		var st := 1 if String(c[0]).ends_with("（1 だんめ）") else 2
		var stage := eso.duplicate(true)
		stage["lumps"] = 9 if st == 1 else 0
		stage["step"] = st
		var row := StageDB.ladder_row(eso, st)
		var course: Array = Peristalsis.course_of(stage, row).duplicate(true)
		match String(c[0]):
			"ひもの つぶの かず":
				(_eg_entry(course, "beads", 82.0)["beads"] as Array).resize(4)
			"レーンで おわる":
				_eg_entry(course, "beads", 115.0)["beads"] = [1, 1, 0.8, 0.6, 0.4, 0.2, 0.1]
			"前の ひもの レーンから":
				_eg_entry(course, "beads", 324.0)["beads"] = [0, 0, 0, 0, 0]
			"ひもの あいだ":
				_eg_entry(course, "beads", 82.0)["m"] = 91.0
			"よこの はやさ":
				_eg_entry(course, "beads", 282.0)["beads"] = [0, 0, 0.5, 1, 1, 1]
			"レーン 2 つ":
				_eg_entry(course, "beads", 240.0)["beads"] = [-1, -0.6, -0.2, 0.2, 0.6, 1, 1]
			"まんなかで はじまる":
				_eg_entry(course, "beads", 34.0)["beads"] = [1, 1, 1, 1, 1, 1, 1]
			"1.5 秒 いない":
				_eg_entry(course, "beads", 34.0)["m"] = 40.0
			"みぎへ まがる":
				_eg_entry(course, "beads", 34.0)["beads"] = [0, 0, -0.2, -0.4, -0.6, -0.8, -1]
			"つぶの かず":
				for e in course:
					if (e as Dictionary).has("beads") and ((e as Dictionary)["beads"] as Array).size() == 6:
						((e as Dictionary)["beads"] as Array).append(((e as Dictionary)["beads"] as Array)[-1])
			"あわは レーンに":
				_eg_entry(course, "bubble", 316.0)["bubble"] = 0.5
			"ひも 2 本の あと":
				course.append({"m": 76.0, "bubble": -1})
			"はじめは ひもの よこ":
				_eg_entry(course, "bubble", 64.0)["bubble"] = 1
			"じゃまものの あいだ":
				course.append({"m": 228.0, "bubble": 1})
			"せまい ところから はなす":
				_eg_entry(course, "bubble", 171.0)["m"] = 163.0
			"つぶと じゃまもの":
				var bb := _eg_entry(course, "bubble", 316.0)
				bb["bubble"] = 1
				bb["m"] = 313.0
			"ひもの あいだの 道":
				_eg_entry(course, "bubble", 316.0)["bubble"] = 1
			"しんぞうの ところ":
				_eg_entry(course, "beads", 282.0)["beads"] = [0, -0.2, -0.4, -0.6, -0.8, -1]
			"大きい つぶ 3 つ":
				course.erase(_eg_entry(course, "big", 49.0))
			"大きい つぶは となり":
				_eg_entry(course, "big", 49.0)["big"] = 1
			"大きい つぶの 先の あわ":
				course.erase(_eg_entry(course, "bubble", 171.0))
			"大きい つぶ 1 の 先の あわ":
				_eg_entry(course, "bubble", 64.0)["m"] = 70.0
			"はじめは 列で ない":
				course.erase(_eg_entry(course, "bubble", 64.0))
			"とびらの 前の 大きい つぶ":
				_eg_entry(course, "big", 409.5)["big"] = 1
			"どの レーンも":
				for e in course:
					if (e as Dictionary).has("beads"):
						var n := ((e as Dictionary)["beads"] as Array).size()
						(e as Dictionary)["beads"] = []
						for k in n:
							((e as Dictionary)["beads"] as Array).append(0)
			"つぶの ない あいだ":
				course.erase(_eg_entry(course, "beads", 204.0))
				course.erase(_eg_entry(course, "beads", 240.0))
			"うごく わけの ない あいだ":
				_eg_entry(course, "beads", 162.0)["beads"] = [0, 0, 0, 0, 0, 0]
				_eg_entry(course, "beads", 204.0)["beads"] = [0, 0, 0, 0, 0]
				_eg_entry(course, "beads", 240.0)["beads"] = [0, 0, 0, 0, 0, 0]
				course.erase(_eg_entry(course, "bubble", 171.0))
				course.erase(_eg_entry(course, "row", 219.0))
			"だんの bubbles":
				row["bubbles"] = 6
			"かたまりと つぶ（1 だんめ）":
				_eg_entry(course, "beads", 220.0)["beads"] = [0, 0, 0, 0, 0]
			"列は となりあう 2 つ":
				_eg_entry(course, "row", 118.0)["row"] = [-1, 1]
			"列の あいた レーンを ひもが とおる":
				_eg_entry(course, "row", 219.0)["row"] = [-1, 0]
			"列の そばの つぶ":
				_eg_entry(course, "row", 346.0)["m"] = 356.0
			"列へ つれて いく ひも":
				_eg_entry(course, "row", 219.0)["m"] = 190.0
			"列は しんぞうの ところの 外":
				_eg_entry(course, "row", 219.0)["m"] = 264.0
			"だんの rows":
				row["rows"] = 2
		stage["course"] = course
		var probs := Peristalsis.course_problems(stage, row, total)
		var hit := ""
		for pr in probs:
			if String(pr).contains(String(c[1])) and (st == 2 or String(pr).contains("ところの 船との あいだ")):
				hit = pr
				break
		if hit == "":
			_fail("eso course rule「%s」: こわした コースで きまりの 文（…%s…）が 出ない：%s" % [c[0], c[1], probs])
		else:
			_info("eso course rule「%s」こわすと: %s" % [c[0], hit])


func _eg_lum(c: Color) -> float:
	return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b


## 見た目（設計 4 章。part1/look.jpg で きめた ものを、材質から 読んで まもる）。
##  あわ：光らない（emission・rim の 光 なし・光を うけない）、ふちの わは ゆかの 色より ずっと 暗い、からだは くすんだ 色、
##        足もとに こい かげ、見える 半径 1.2 m・当たり 0.9 m
##  つぶ：まんなかの 色の あざやかさ（HSV の S）が 0.75 いじょうで、場所の 面・きり・はいけいの どの 色より あざやか
##  ねんえきの かざり：ゆかの 色に 近い（白く 光る しみを レーンに 置かない）。ハートの ひろいものは なみの 場所に 出ない
func _check_eso_look() -> void:
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	Game.start_episode("ep03", "scene", 1)
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var peri = lvl.peristalsis
	var where := "eso look"
	var look: Dictionary = StageDB.get_stage("esophagus")["look"]
	var surf: Dictionary = look["surfaces"]
	var floor_c: Color = surf["floor"]["color"]
	if peri.bubbles.is_empty() or peri.beads == null:
		_fail("%s: ep03 の しょくどうに あわ か つぶが ない" % where)
		Game.unload_level()
		return
	var b: AirBubble = peri.bubbles[0]
	if _eg_break("look"):
		b._mat.emission_enabled = true
		b._mat.emission = Color(0.55, 0.84, 1.0)
	if b._mat.emission_enabled or b._mat.rim_enabled or b._mat.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
		_fail("%s: あわが 光る（emission %s・rim %s・光を うける %s）。光る まるは「とる もの」に 見える" % [where, b._mat.emission_enabled, b._mat.rim_enabled, b._mat.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED])
	var body_c: Color = b._mat.albedo_color
	if body_c.s > 0.3:
		_fail("%s: あわの からだの 色が あざやか（S %.2f。0.3 まで）" % [where, body_c.s])
	var rim := b.find_child("Rim", true, false) as MeshInstance3D
	var rim_c: Color = (rim.material_override as ShaderMaterial).get_shader_parameter("tint") if rim != null and rim.material_override is ShaderMaterial else Color.WHITE
	if rim == null or _eg_lum(rim_c) > _eg_lum(floor_c) * 0.5 or rim_c.a < 0.8:
		_fail("%s: あわの ふちの わが ない か ゆかより 暗く ない（わの 明るさ %.2f、ゆか %.2f の 半分まで）" % [where, _eg_lum(rim_c), _eg_lum(floor_c)])
	var shadow := b.find_child("Shadow", true, false) as MeshInstance3D
	var sh_c: Color = (shadow.material_override as StandardMaterial3D).albedo_color if shadow != null else Color(1, 1, 1, 0)
	if shadow == null or sh_c.a < 0.5 or _eg_lum(sh_c) > 0.2:
		_fail("%s: あわの 足もとの かげが ない か うすい（こさ %.2f。0.5 いじょう）" % [where, sh_c.a])
	var drawn_r := 0.0
	for c in b._body.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).material_override == b._mat:
			drawn_r = ((c as MeshInstance3D).mesh as SphereMesh).radius
	var hit_r: float = (b._cs.shape as CylinderShape3D).radius
	if absf(drawn_r - 1.2) > 0.02 or absf(hit_r - 0.9) > 0.02:
		_fail("%s: あわの 見える 半径 %.2f m（1.2）・当たり %.2f m（0.9）" % [where, drawn_r, hit_r])
	var core: Color = peri.beads._mat.get_shader_parameter("core")
	var others := {"floor": floor_c, "wall": surf["wall"]["color"], "ring": surf["ring"]["color"], "mucus": surf["mucus"]["color"],
		"background": look["background"], "fog": look["fog_color"], "bubble": body_c}
	if core.s < 0.75:
		_fail("%s: つぶの まんなかの 色の あざやかさ %.2f（0.75 いじょう。うすい 緑は ピンクの 上で 白っぽい）" % [where, core.s])
	for k in others:
		if (others[k] as Color).s >= core.s:
			_fail("%s: %s の 色（S %.2f）が つぶ（S %.2f）より あざやか" % [where, k, (others[k] as Color).s, core.s])
	if _eg_lum(core) <= _eg_lum(rim_c) + 0.3:
		_fail("%s: つぶ（明るさ %.2f）が あわの ふち（%.2f）より 明るく ない" % [where, _eg_lum(core), _eg_lum(rim_c)])
	var mucus: Color = surf["mucus"]["color"]
	if absf(_eg_lum(mucus) - _eg_lum(floor_c)) > 0.06:
		_fail("%s: ねんえきの かざりの 色が ゆかから はなれて いる（明るさ %.2f、ゆか %.2f。白い しみが レーンに 見える）" % [where, _eg_lum(mucus), _eg_lum(floor_c)])
	# ハートの ひろいもの（とれない・うしろの 光で つぶに 見える）は なみの 場所に 出ない：とおりみち（ep03）と 場面（ep02）
	for c in [["ep03", 1], ["ep02", 1]]:
		if Game.level == null or Game.level.stage_id != "esophagus" or c[0] != "ep03":
			Game.start_episode(c[0], "scene", c[1])
			while not Game.level.started:
				await get_tree().physics_frame
		for n in Game.level.get_children():
			if n is Pickup and n.get("kind") == "heart_item":
				_fail("%s: %s の しょくどうに ハートの ひろいものが いる" % [where, c[0]])
		for m in Game.level.markers:
			if m["kind"] == "pickup":
				_fail("%s: %s の しょくどうに ひろいものの マーカー %s が のこる" % [where, c[0], m["name"]])
	_info("%s: あわ S %.2f・ふち 明るさ %.2f・かげ %.2f・半径 %.2f／%.2f、つぶ S %.2f 明るさ %.2f、ゆか 明るさ %.2f、ねんえき %.2f" % [where, body_c.s, _eg_lum(rim_c), sh_c.a, drawn_r, hit_r, core.s, _eg_lum(core), _eg_lum(floor_c), _eg_lum(mucus)])
	Game.unload_level()
	await get_tree().process_frame


var _eg_b := {}

## つぶの しらべの コース：まんなかの つぶ 5 つ（とれる）、1.4 m と 2.3 m を かわりばんこに 6 つ（とれる・とれない）、大きい つぶ 1 つ
func _eg_bead_course() -> Array:
	return [{"m": 40.0, "beads": [0, 0, 0, 0, 0]}, {"m": 80.0, "beads": [0.5, 0.82, 0.5, 0.82, 0.5, 0.82]}, {"m": 130.0, "big": 0}]


func _eg_bead_each(lvl, t: float) -> void:
	var peri = lvl.peristalsis
	var e := _eg_b
	if peri == null or peri.beads == null:
		return
	var b = peri.beads
	var p = lvl.player
	var pp: float = lvl.path.progress_at(p.global_position)
	var side: float = peri._side_of(p.global_position, pp)
	var took := false
	for i in b.items.size():
		var it: Dictionary = b.items[i]
		var st := int(it["state"])
		if st != int((e["state"] as Array)[i]):
			(e["state"] as Array)[i] = st
			var d := absf(side - float(it["side"]))
			if st == 1:
				took = true
				e["taken"] += 1
				if d > b.REACH + 0.25:
					e["bad"].append("よこ %.2f m の つぶ（%.0f m）を とった（%.1f m まで）" % [d, it["m"], b.REACH])
			else:
				e["missed"] += 1
				if d < b.REACH - 0.25:
					e["bad"].append("よこ %.2f m の つぶ（%.0f m）を とりのがした（%.1f m まで とれる）" % [d, it["m"], b.REACH])
		# とりのがした つぶ（点検の あとで 書きなおした。前は：船の うしろ FADE_BACK m までに あみめで だんだん うすく なる。
		# いまは：とれなく なった コマから MISS_HOLD ＋ MISS_SHRINK 秒で ちぢんで 消える・あみめで うすく しない（こさは 1 の まま）・
		# 船の うしろ FADE_BACK m では もう 描かれて いない）。描いて いる 大きさと こさ（MultiMesh に 書いた 値の 写し）を 読む
		if st == 2:
			if not (e["miss_t"] as Dictionary).has(i):
				(e["miss_t"] as Dictionary)[i] = t
			var back: float = pp - float(it["m"])
			var age: float = t - float((e["miss_t"] as Dictionary)[i])
			var sc: float = b.drawn_scale(i)
			if (back > b.FADE_BACK + 0.4 or age > b.MISS_HOLD + b.MISS_SHRINK + 0.04) and sc > 0.01:
				e["bad"].append("とりのがした つぶ（%.0f m）が 船の %.1f m うしろ・%.2f 秒 あとで まだ 描かれて いる（大きさ %.2f）" % [it["m"], back, age, sc])
			if sc > 0.01 and b.drawn_alpha(i) < 0.99:
				e["bad"].append("とりのがした つぶ（%.0f m）が あみめで うすく なった（こさ %.2f。ちぢんで 消える はず）" % [it["m"], b.drawn_alpha(i)])
			if sc > 0.05 and sc < 0.95:
				e["fade_seen"] += 1
			elif sc >= 0.95 and age > b.MISS_HOLD + 0.06:
				e["bad"].append("とりのがした つぶ（%.0f m）が %.2f 秒 たっても ちぢまない（大きさ %.2f）" % [it["m"], age, sc])
	if took:
		e["last_take"] = t
	# 音：この コマに 鳴らした 音を ぜんぶ 名前で 数える（プールを 前の コマの つぎから たどる）
	_eg_count_sounds(e)
	# とぶ つぶ・はじける つぶ：船の 子（BeadFx）。1 つずつ 0.4 秒で 消える。ひもの わ（Burst）・こぼれた つぶ（Spill）は べつに 数える
	var fx: Node = p.get_node_or_null("BeadFx")
	var live := {}
	if fx != null:
		for h in fx.get_children():
			live[h.get_instance_id()] = true
			if not (e["born"] as Dictionary).has(h.get_instance_id()):
				(e["born"] as Dictionary)[h.get_instance_id()] = t
				var nm := String(h.name)
				if nm.contains("Burst"):
					e["bursts"] = int(e.get("bursts", 0)) + 1
				elif nm.contains("Spill"):
					e["spill_fx"] = int(e.get("spill_fx", 0)) + 1
				else:
					e["fx"] += 1
	for id in (e["born"] as Dictionary).keys():
		if not live.has(id):
			e["life"] = maxf(float(e["life"]), t - float((e["born"] as Dictionary)[id]))
			(e["born"] as Dictionary).erase(id)
	# ほうびの 光（Burst）の 形：船を かこむ わで ない（緑の わは バリアの しるし）。わの メッシュが 無い・船の 画面の まんなかから
	# 見て 下が ひろく あいて いる（すじの 無い 角 150 度 いじょう）・船の まんなかより 下に 出る すじは 2 本まで
	var bs: Dictionary = ArriveView.burst_state(lvl)
	if not bs.is_empty():
		e["burst_frames"] = int(e.get("burst_frames", 0)) + 1
		e["burst_torus"] = maxi(int(e.get("burst_torus", 0)), int(bs["torus"]))
		e["burst_gap"] = minf(float(e.get("burst_gap", 360.0)), float(bs["gap"]))
		e["burst_below"] = maxi(int(e.get("burst_below", 0)), int(bs["below"]))
		e["burst_parts"] = mini(int(e.get("burst_parts", 99)), int(bs["n"]))
		e["burst_a"] = minf(float(e.get("burst_a", 1.0)), float(bs["a_min"]))
	# とった つぶの ぽんの 点も 船を かこむ わに ならない（まうえの おうぎ：点の 無い 角 150 度 いじょう・船より 下の 点 なし）
	var ps: Dictionary = ArriveView.pop_state(lvl)
	if not ps.is_empty():
		e["pop_frames"] = int(e.get("pop_frames", 0)) + 1
		e["pop_gap"] = minf(float(e.get("pop_gap", 360.0)), float(ps["gap"]))
		e["pop_below"] = maxi(int(e.get("pop_below", 0)), int(ps["below"]))
	# よみだしの かず
	var lab: Label = peri._count_label
	if lab != null and is_instance_valid(lab):
		# 字（フォントの 大きさ × ふくらみ の 高さ・字の はば）が よみだしの わくの 中（4 px まで）。Label の 箱は 字より 高い（行の 高さ）
		var fs := float(lab.get_theme_font_size("font_size"))
		var tw: float = lab.get_theme_font("font").get_string_size(lab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x
		var ink := Rect2(lab.get_global_rect().get_center() - Vector2(tw, fs) * 0.5 * lab.scale.x, Vector2(tw, fs) * lab.scale.x)
		if lab.text == str(peri.points) and lab.is_visible_in_tree() and peri._readout.get_global_rect().grow(4.0).encloses(ink):
			e["count_ok"] += 1
		else:
			e["count_bad"] += 1
		# 点は いつも：つぶ ＋ ひも 2 ＋ 大きい つぶ 5 − こぼした ぶん
		var want: int = b.got * Peristalsis.PT_BEAD + b.strings_whole * Peristalsis.PT_STRING + b.big_got * Peristalsis.PT_BIG - peri.spilled
		if peri.points != want and not e.has("sum_bad"):
			e["sum_bad"] = "点 %d（つぶ %d ＋ ひも %d×2 ＋ 大きい つぶ %d×5 − こぼした %d ＝ %d）" % [peri.points, b.got, b.strings_whole, b.big_got, peri.spilled, want]
		if float(e["last_take"]) >= 0.0 and t - float(e["last_take"]) < 0.16:
			e["bounce"] = maxf(float(e["bounce"]), lab.scale.x)
		if float(e["last_take"]) >= 0.0 and t - float(e["last_take"]) > 0.6:
			e["rest"] = maxf(float(e["rest"]), absf(lab.scale.x - 1.0))


## この コマに 鳴らした 音を 名前ごとに e["snd"] に 数える（Sfx の プールを、前に 見た ところから いまの _next まで たどる。
## 1 コマに POOL_SIZE より 多くは 鳴らない）。はじめて よんだ コマは 数えない（前の 場面の 音を ひろわない）
func _eg_count_sounds(e: Dictionary) -> void:
	if not e.has("snd"):
		e["snd"] = {}
	if not e.has("snd_next"):
		e["snd_next"] = Sfx._next
		return
	var i := int(e["snd_next"])
	while i != Sfx._next:
		var pl: AudioStreamPlayer = Sfx._players[i]
		if pl.stream != null:
			var nm := pl.stream.resource_path.get_file().get_basename()
			(e["snd"] as Dictionary)[nm] = int((e["snd"] as Dictionary).get(nm, 0)) + 1
		i = (i + 1) % Sfx.POOL_SIZE
	e["snd_next"] = Sfx._next


func _eg_snd(e: Dictionary, name: String) -> int:
	return int((e.get("snd", {}) as Dictionary).get(name, 0))


## つぶ（設計 4・6 章の part 1 の ぶん）。ep03 の しょくどう（だん 2）を なにも おさずに、しらべの コース（_eg_bead_course）で。
##  1 とれる きょり 1.8 m：よこ 1.4 m の つぶは とれ、2.3 m の つぶは とれない（船の その ときの よこで はかる）
##  2 とった つぶは 船の 子（BeadFx）に なって とんで はじけ、0.4 秒 いないに 消える。その 場に なにも のこさない
##  3 音と かず（part 2 で 書きなおした。前は：とる たびに bead_pick、よみだしの かず ＝ とった つぶの かず。いまは：
##    ふつうの つぶ 1 つに bead_pick 1 回、ぜんぶ とった ひも 1 本に bead_bonus 1 回と 船の まわりの わ（Burst）1 つ、
##    大きい つぶ 1 つに gate_lit 1 回と わ 1 つ。よみだしの かず ＝ 点（つぶ 1・ひも 2・大きい つぶ 5）で、ふえると はずむ）
##  4 とりのがした つぶは すぐ ちぢんで 消える（0.2 秒 いない・船の うしろ 3 m までに。あみめで うすく しない。点検の あとで 書きなおした）
##  5 ひとまたぎ（1 コマで 40 m すすんでも）つぶを とびこさない
##  6 自動操縦は ひもを たどる（だん 1・2：つぶの 9 わり いじょう、おちない）
func _check_eso_beads() -> void:
	var where := "eso beads"
	var sets := {"course": _eg_bead_course(), "lumps": 0}
	var n_items := 12
	var st0: Array = []
	st0.resize(n_items)
	st0.fill(0)
	_eg_b = {"state": st0, "taken": 0, "missed": 0, "bad": [], "last_take": -1.0, "sounds": 0, "born": {}, "fx": 0, "life": 0.0,
		"count_ok": 0, "count_bad": 0, "bounce": 0.0, "rest": 0.0, "fade_seen": 0, "miss_t": {}}
	var broke := false
	var each := func(lvl, t: float) -> void:
		if _eg_break("reach") and lvl.peristalsis != null and lvl.peristalsis.beads != null:
			lvl.peristalsis.beads.reach = 0.6
		_eg_bead_each(lvl, t)
	var lvl = await _eg_ride("ep03", 1, "none", sets, each, 12.0)
	var e := _eg_b
	var b = lvl.peristalsis.beads
	if b == null or b.items.size() != n_items:
		_fail("%s: しらべの コースの つぶが %d こ（%d こ）" % [where, b.items.size() if b != null else 0, n_items])
		return
	for line in e["bad"]:
		_fail("%s: %s" % [where, line])
	if int(e["taken"]) != 9 or int(e["missed"]) != 3:
		_fail("%s: とった %d こ（まんなか 5 ＋ 1.4 m の 3 ＋ 大きい 1 ＝ 9）・とりのがした %d こ（2.3 m の 3）" % [where, e["taken"], e["missed"]])
	if int(e["fx"]) != int(e["taken"]) or b.fx_made != int(e["taken"]):
		_fail("%s: とぶ つぶ %d こ（船の 子 BeadFx。とった %d こ）" % [where, e["fx"], e["taken"]])
	if float(e["life"]) > 0.4 + 0.02 or not (e["born"] as Dictionary).is_empty():
		_fail("%s: とぶ・はじける つぶ・わが %.2f 秒 のこる（0.4 秒まで。のこり %d）" % [where, e["life"], (e["born"] as Dictionary).size()])
	var peri0 = lvl.peristalsis
	# ふつうの つぶ 8・ぜんぶ とった ひも 1 本（まんなかの 5 つ）・大きい つぶ 1：点 8 ＋ 2 ＋ 5 ＝ 15
	if _eg_snd(e, "bead_pick") != b.got or b.got != 8:
		_fail("%s: 音 bead_pick が %d 回（ふつうの つぶ %d こ。8 こ）" % [where, _eg_snd(e, "bead_pick"), b.got])
	if _eg_snd(e, "bead_bonus") != b.strings_whole or b.strings_whole != 1 or peri0.string_bonus != 1:
		_fail("%s: 音 bead_bonus が %d 回（ぜんぶ とった ひも %d 本。1 本。ほうび %d 回）" % [where, _eg_snd(e, "bead_bonus"), b.strings_whole, peri0.string_bonus])
	if _eg_snd(e, "gate_lit") != b.big_got or b.big_got != 1:
		_fail("%s: 音 gate_lit が %d 回（大きい つぶ %d こ。1 こ）" % [where, _eg_snd(e, "gate_lit"), b.big_got])
	if int(e.get("bursts", 0)) != b.strings_whole + b.big_got or b.bursts_made != int(e.get("bursts", 0)):
		_fail("%s: ほうびの 光（Burst）が %d つ（ひも %d ＋ 大きい つぶ %d。作った %d）" % [where, e.get("bursts", 0), b.strings_whole, b.big_got, b.bursts_made])
	if int(e.get("burst_frames", 0)) < 10 or int(e.get("burst_torus", 0)) > 0 or float(e.get("burst_gap", 0.0)) < 150.0 or int(e.get("burst_below", 9)) > 2 or int(e.get("burst_parts", 0)) < 5:
		_fail("%s: ほうびの 光が 船を かこむ わに 見える（見た コマ %d・わの メッシュ %d・すじ %d 本・すじの 無い 角 %.0f 度（150 いじょう）・船より 下の すじ %d 本（2 まで））" % [where, e.get("burst_frames", 0), e.get("burst_torus", 0), e.get("burst_parts", 0), e.get("burst_gap", 0.0), e.get("burst_below", 9)])
	# すじは すけさせない（赤い かべの 上で うすい 緑は オリーブ色に にごる：ちぢんで 消える）
	if float(e.get("burst_a", 0.0)) < 0.99:
		_fail("%s: ほうびの 光の すじが すける（いちばん うすい こさ %.2f。すきとおらない 材質の まま ちぢんで 消える）" % [where, e.get("burst_a", 0.0)])
	if int(e.get("pop_frames", 0)) < 10 or float(e.get("pop_gap", 0.0)) < 150.0 or int(e.get("pop_below", 9)) > 0:
		_fail("%s: とった つぶの ぽんが 船を かこむ 点の わに 見える（見た コマ %d・点の 無い 角 %.0f 度（150 いじょう）・船より 下の 点 %d こ（0））" % [where, e.get("pop_frames", 0), e.get("pop_gap", 0.0), e.get("pop_below", 9)])
	if e.has("sum_bad") or peri0.points != 15:
		_fail("%s: 点が %d（8 ＋ 2 ＋ 5 ＝ 15）%s" % [where, peri0.points, e.get("sum_bad", "")])
	if int(e["count_bad"]) > int(e["taken"]) + 2 or int(e["count_ok"]) < 60:
		_fail("%s: よみだしの かずが とった かずと ちがう・見えない コマが %d（合う コマ %d）" % [where, e["count_bad"], e["count_ok"]])
	if float(e["bounce"]) < 1.1 or float(e["rest"]) > 0.02:
		_fail("%s: よみだしの かずが はずまない（とった すぐ あと %.2f 倍、0.6 秒 あと 1 から %.2f）" % [where, e["bounce"], e["rest"]])
	if int(e["fade_seen"]) < 3:
		_fail("%s: とりのがした つぶが 消える ところを 見て いない（%d コマ）" % [where, e["fade_seen"]])
	_info("%s: とった %d・とりのがした %d、とぶ つぶ %d こ・ほうびの 光 %d つ（いちばん 長く %.2f 秒）、音 %s、点 %d、かずの はずみ %.2f 倍、よみだし %s" % [where, e["taken"], e["missed"], e["fx"], e.get("bursts", 0), e["life"], e.get("snd", {}), peri0.points, e["bounce"],
		lvl.peristalsis._readout.get_global_rect()])
	# 5 ひとまたぎ：1 コマで 40 m すすんでも、その あいだの つぶ（まんなか 5 つ）を ぜんぶ とる
	Game.test_overrides = sets.duplicate(true)
	Game.start_episode("ep03", "scene", 1)
	Game.test_overrides = {}
	var lvl2 = Game.level
	while not lvl2.started:
		await get_tree().physics_frame
	var b2 = lvl2.peristalsis.beads
	b2.step(30.0, 0.0, 0.016, lvl2.player)
	b2.step(70.0, 0.0, 0.016, lvl2.player)
	var jumped := 0
	for it in b2.items:
		if float(it["m"]) < 70.0 and int(it["state"]) == 1:
			jumped += 1
	if jumped != 5:
		_fail("%s: 1 コマで 30 → 70 m すすむと あいだの つぶ 5 つの うち %d つ しか とらない（とびこす）" % [where, jumped])
	# 6 自動操縦は ひもを たどる（本物の コース。だん 1 ＝ ep02、だん 2 ＝ ep03）
	for c in [["ep02", 1], ["ep03", 1]]:
		var stats := BeadStats.new()
		var each2 := func(l, _t: float) -> void:
			stats.step(get_physics_process_delta_time(), l)
		var l3 = await _eg_ride(c[0], c[1], "pilot", {}, each2, 45.0)
		var bb = l3.peristalsis.beads
		_info("%s pilot %s:%d: %s" % [where, c[0], c[1], stats.line()])
		if not l3.finished or l3.peristalsis.falls > 0:
			_fail("%s: 自動操縦（%s）が つかない か おちた（%d 回）" % [where, c[0], l3.peristalsis.falls])
		if bb.got * 10 < bb.count * 9 or bb.big_got < bb.big_count - 1:
			_fail("%s: 自動操縦（%s）が ひもを たどらない（つぶ %d／%d、大きい つぶ %d／%d）" % [where, c[0], bb.got, bb.count, bb.big_got, bb.big_count])
		if stats.gap_max > 3.5:
			_fail("%s: 自動操縦（%s）で つぶを とらない あいだが %.1f 秒（3.5 秒まで）" % [where, c[0], stats.gap_max])
	Game.unload_level()
	await get_tree().process_frame


## つぶ あつめの レーン（設計 4 章「← おしつづけ・何も しない・→ おしつづけ が それぞれ 1 本の レーン」）。
## じゃまものの 無い 見本の コース（3 本の レーンに つぶを 6 m おきに 60 こずつ）を、だん 1 の しょくどうで 3 回 走る。
##  1 何も 押さない 船は 道が まがっても まんなかの レーンに いる（よこ LANE_DRIFT m まで）。まんなかの つぶを ぜんぶ とり、
##    はしの レーンの つぶを とらない。こわれると（前の はこびかた：EG_BREAK=lane）まがりかどの 内がわへ 1.2 m 流れて、
##    はしの レーンの つぶまで とる
##  2 ← → を 押しつづけた 船は はしの レーンの つぶに とどく ところで とまる（よこ 3.0〜3.7 m：かぎりは RIDE_HALF 3.2 m）。
##    その がわの つぶを 9 わり いじょう とり、はんたいがわの つぶは とらない。こわれると（かぎりが 前の 4.2 m）船は
##    かべぎわに いて、はしの レーンの つぶ（2.8 m）に とどかない
##  3 つぶは MultiMeshInstance3D 1 つ（名前 Beads、数 ＝ ふつうの つぶ）。つぶごとの ノードは 無い（RideBeads の 下の ノードは
##    つぶの 数に よらず 4 つ：Beads・BigBeads・BigRings・BeadShadows）。とった つぶの とぶ 玉は 船の 子（BeadFx）
const LANE_DRIFT := 0.3
var _eg_l := {}

func _eg_lane_course() -> Array:
	var out: Array = []
	for ln in [-1, 0, 1]:
		var line: Array = []
		for i in 60:
			line.append(ln)
		out.append({"m": 36.0, "beads": line})
	return out


func _eg_lane_each(lvl, _t: float) -> void:
	var peri = lvl.peristalsis
	if peri == null or lvl.finished:
		return
	if _eg_break("lane"):
		peri.hold_lane = false
	var pp: float = lvl.path.progress_at(lvl.player.global_position)
	# なみに のって いて、よこに うごく 時間が すぎた あと（60 m から）とびらの 前（400 m）まで
	if not peri.riding or pp < 60.0 or pp > 400.0:
		return
	var side: float = peri._side_of(lvl.player.global_position, pp)
	_eg_l["n"] = int(_eg_l["n"]) + 1
	_eg_l["lo"] = minf(float(_eg_l["lo"]), side)
	_eg_l["hi"] = maxf(float(_eg_l["hi"]), side)


func _check_eso_lane() -> void:
	var where := "eso lane"
	var sets := {"course": _eg_lane_course(), "lumps": 0}
	for mode in ["none", "left", "right"]:
		_eg_l = {"n": 0, "lo": INF, "hi": -INF}
		var lvl = await _eg_ride("ep02", 1, mode, sets, _eg_lane_each, 45.0)
		var e := _eg_l
		var b = lvl.peristalsis.beads
		if b == null or b.items.size() != 180:
			_fail("%s: 見本の コースの つぶが %d こ（180 こ）" % [where, b.items.size() if b != null else 0])
			return
		# レーンごとに とった かず（道の 60〜400 m の つぶ）
		var got := {-1: 0, 0: 0, 1: 0}
		var all := 0
		for it in b.items:
			if float(it["m"]) < 60.0 or float(it["m"]) > 400.0:
				continue
			var ln := int(round(float(it["side"]) / Peristalsis.LANE_W))
			if ln == 0:
				all += 1
			if int(it["state"]) == 1:
				got[ln] = int(got[ln]) + 1
		_info("%s %s: なみの 上の コマ %d、よこ %.2f〜%.2f m、とった つぶ ひだり %d・まんなか %d・みぎ %d（1 本 %d こ）、おちた %d 回" % [where, mode, e["n"], e["lo"], e["hi"],
			got[-1], got[0], got[1], all, lvl.peristalsis.falls])
		if not lvl.finished or int(e["n"]) < 600 or lvl.peristalsis.falls > 0:
			_fail("%s %s: つかない・なみの 上の コマが %d（600 いじょう）・おちた %d 回（じゃまものの 無い コース）" % [where, mode, e["n"], lvl.peristalsis.falls])
			continue
		if mode == "none":
			if float(e["lo"]) < -LANE_DRIFT or float(e["hi"]) > LANE_DRIFT:
				_fail("%s: 何も 押さない 船が よこへ 流れる（%.2f〜%.2f m。±%.1f m まで：なみの はこぶ 向き carry_frame）" % [where, e["lo"], e["hi"], LANE_DRIFT])
			if int(got[0]) != all or int(got[-1]) + int(got[1]) > 0:
				_fail("%s: 何も 押さない 船が とった つぶ：まんなか %d／%d、ひだり %d、みぎ %d（まんなか ぜんぶ・はしは 0）" % [where, got[0], all, got[-1], got[1]])
		else:
			var sgn := -1 if mode == "left" else 1
			var near_side: float = float(e["hi"]) if sgn < 0 else -float(e["lo"])   # まんなかに いちばん 近かった とき
			var far_side: float = -float(e["lo"]) if sgn < 0 else float(e["hi"])
			if near_side * -1.0 < 3.0 or far_side > 3.7:
				_fail("%s %s: 押しつづけた 船の よこが %.2f〜%.2f m（3.0〜3.7 m：かぎり RIDE_HALF %.1f m の すこし 外で とまる）" % [where, mode, -near_side, far_side, Peristalsis.RIDE_HALF])
			if int(got[sgn]) * 10 < all * 9 or int(got[-sgn]) > 0:
				_fail("%s %s: 押しつづけた がわの つぶ %d／%d（9 わり いじょう）、はんたいがわ %d（0）" % [where, mode, got[sgn], all, got[-sgn]])
		# 3 つぶは MultiMesh 1 つ
		if mode == "none":
			var mi := b.get_node_or_null("Beads") as MultiMeshInstance3D
			var nodes: int = b.find_children("*", "", true, false).size()
			if mi == null or mi.multimesh == null or mi.multimesh.instance_count != b.count:
				_fail("%s: つぶが MultiMeshInstance3D「Beads」1 つで ない（数 %d、つぶ %d）" % [where, mi.multimesh.instance_count if mi != null and mi.multimesh != null else -1, b.count])
			if nodes > 4:
				_fail("%s: RideBeads の 下の ノードが %d（4 つまで：つぶごとの ノードを 作らない。つぶは %d こ）" % [where, nodes, b.items.size()])
			var fx = lvl.player.get_node_or_null("BeadFx")
			if b.fx_made < all or fx == null:
				_fail("%s: とった つぶの とぶ 玉が 船の 子（BeadFx）に 無い（作った %d）" % [where, b.fx_made])
			_info("%s: つぶの ノード %s（数 %d）、RideBeads の 下の ノード %d、とぶ 玉 %d" % [where, mi, mi.multimesh.instance_count if mi != null and mi.multimesh != null else -1, nodes, b.fx_made])
	Game.unload_level()
	await get_tree().process_frame



## 船の 前の 道（つぶが くる ところ）を HUD が ふさがない：本物の 場面（カルテ 2・3 の しょくどう、本物の コース・ふきだし・
## カードの しらせ）を 何も 押さずに 走り、なみの カメラが 上がって いる あいだ 毎コマ、はしの レーン 2 本の 0.45〜1.6 秒 先の
## 点（つぶの 高さ）の 画面の 四角に、見えて いる ピコの ふきだしと カードの しらせが かからない ことを 見る。
## 四角は しらべが 自分で はかる（ゲームの track_rect を 読まない）。こわれると（EG_BREAK=track：Level.track_rect() が 道を
## 返さない）、カルテ 2 の はじめの ふきだしが 船の すぐ 上の レーンを 3 秒 ふさぐ
var _eg_t := {}

func _eg_track_each(lvl, _t: float) -> void:
	var peri = lvl.peristalsis
	if peri == null or peri.beads == null or lvl.finished:
		return
	if _eg_break("track"):
		peri.track_on = false
	if lvl.camera.ride < 0.99:
		return
	var cam: Camera3D = lvl.get_viewport().get_camera_3d()
	var pp: float = lvl.path.progress_at(lvl.player.global_position)
	var box := Rect2()
	var first := true
	for sec in Peristalsis.TRACK_SECS:
		for side in [-Peristalsis.LANE_W, Peristalsis.LANE_W]:
			var w: Vector3 = peri.beads.spot(pp + peri.speed * float(sec), side)
			if cam.is_position_behind(w):
				continue
			var sp := cam.unproject_position(w)
			box = Rect2(sp, Vector2.ZERO) if first else box.expand(sp)
			first = false
	if not box.has_area():
		return
	var e := _eg_t
	e["n"] = int(e["n"]) + 1
	# 四角の 大きさ（はかりかたが こわれて いないか）は、船が まんなかの レーンに いる コマで くらべる（よこ 0.5 m まで。
	# しんぞうの かべに おされて レーンの あいだに いる 船からは、道が ななめに うつって 数 px せまい：ep03 の 299 m で 149 px）。
	# ふきだし・しらせが かからない ことは どの コマでも 見る
	var sd: float = peri._side_of(lvl.player.global_position, pp)
	if absf(sd) <= 0.5:
		if box.size.x < float(e["w"]):
			e["w_at"] = "%.0f m・なみの 上 %s・よこ %.1f m" % [pp, peri.riding, sd]
		e["w"] = minf(float(e["w"]), box.size.x)
		e["h"] = minf(float(e["h"]), box.size.y)
	e["w_all"] = minf(float(e.get("w_all", INF)), box.size.x)
	var hud = Game.hud
	if hud._msg_panel.visible and hud._msg_panel.modulate.a > 0.05:
		e["msg"] = int(e["msg"]) + 1
		if hud.msg_rect().intersects(box):
			e["msg_on"] = int(e["msg_on"]) + 1
			if e["msg_at"] == "":
				e["msg_at"] = "%.0f m：ふきだし %s、道 %s「%s」" % [pp, hud.msg_rect(), box, hud._msg_label.text]
	var chip = hud.card_chip()
	if chip != null and (chip as Control).visible and (chip as Control).modulate.a > 0.05:
		e["chip"] = int(e["chip"]) + 1
		if (chip as Control).get_global_rect().intersects(box):
			e["chip_on"] = int(e["chip_on"]) + 1
			if e["chip_at"] == "":
				e["chip_at"] = "%.0f m：しらせ %s、道 %s" % [pp, (chip as Control).get_global_rect(), box]


func _check_eso_track() -> void:
	for c in [["ep02", 1], ["ep03", 1]]:
		var where := "eso track %s:%d" % [c[0], c[1]]
		_eg_t = {"n": 0, "w": INF, "h": INF, "msg": 0, "msg_on": 0, "msg_at": "", "chip": 0, "chip_on": 0, "chip_at": ""}
		var lvl = await _eg_ride(c[0], c[1], "none", {}, _eg_track_each, 45.0)
		var e := _eg_t
		_info("%s: カメラの 上がった コマ %d、道の 四角 いちばん 小さい %.0f×%.0f px（%s。どの コマでも %.0f px いじょう）、ふきだしの 出て いた コマ %d（道に かかった %d）、しらせ %d（かかった %d）" % [where, e["n"],
			e["w"], e["h"], e.get("w_at", ""), e.get("w_all", 0.0), e["msg"], e["msg_on"], e["chip"], e["chip_on"]])
		if not lvl.finished or int(e["n"]) < 600:
			_fail("%s: つかない か カメラの 上がった コマが %d（600 いじょう）" % [where, e["n"]])
			continue
		if float(e["w"]) < 150.0 or float(e["h"]) < 60.0 or float(e.get("w_all", 0.0)) < 130.0:
			_fail("%s: 道の 四角が 小さい（%.0f×%.0f px。レーン 3 本・1 秒ぶんが うつって いない）" % [where, e["w"], e["h"]])
		if int(e["msg"]) < 120:
			_fail("%s: ふきだしの 出て いた コマが %d（はじめの ひとことを 見て いない）" % [where, e["msg"]])
		if int(e["msg_on"]) > 0:
			_fail("%s: ピコの ふきだしが 船の 前の 道に %d コマ かかった（%s）" % [where, e["msg_on"], e["msg_at"]])
		if int(e["chip_on"]) > 0:
			_fail("%s: カードの しらせが 船の 前の 道に %d コマ かかった（%s）" % [where, e["chip_on"], e["chip_at"]])
	Game.unload_level()
	await get_tree().process_frame


# ================================================================ しょくどうの ミニゲーム part 2 前半（--pack=eso_game:<名前>）
#  score   点（つぶ 1・ひも 2・大きい つぶ 5）、しるしで バリア（わ・ふだ・しるし・音）、大きい つぶ ＝ ゲートの できごと
#  spill   だえき なしで ぶつかると 3 点 こぼす（しるしより 下へは へらない）・つぶが よこへ とぶ・あわは われる。だえきなら なにも なくさない
#  dare    大きい つぶ 3 つ・その 先の あわ（とりに 出た 船は もどらないと ぶつかる）
#  rows    あわの 列（ゆれない・レーンの まんなか・あいた レーンを 自動操縦が とおる・カメラから 見える・2 つ とも われる・つるんは あいた ほうへ）
#  readout よみだし（かず・棒と しるし 2 つ・しずく・文。センチと わの しるしは 無い。いつも 同じ 大きさ）
#  chips   なみに のって いる あいだ カードの しらせを 出さない（ついたら しらせる）
#  ghost   タッチ：のる たびに スティックの よこの ゴースト（よこへ うごかす まで）
var _eg_s := {}

func _eg_s_new() -> Dictionary:
	return {"bad": [], "n": 0, "peak": 0, "barriers": 0, "won_points": [], "won_t": [], "bu_prev": 0, "pl_from": -1.0, "pl_to": -1.0,
		"pl_secs": [], "pl_above": 0, "pl_frames": 0, "pl_text_bad": "", "icon_k": 1.0, "prev_points": 0, "drops": 0,
		"spills": 0, "spill_pts": [], "spill_t": -9.0, "sp_prev": 0, "born": {}, "spill_n": [], "spill_far": 0.0, "spill_back": 0.0, "life": 0.0,
		"shake": 0.0, "shake_rest": 0.0, "pop_t": {}, "fill_over": 0.0}


func _eg_bad(e: Dictionary, line: String) -> void:
	if (e["bad"] as Array).size() < 6 and not (e["bad"] as Array).has(line):
		(e["bad"] as Array).append(line)


## 毎コマ：点・バリア・わ・ふだ・しるし・音を 見る（score・spill・dare・rows が つかう）
func _eg_score_each(lvl, t: float) -> void:
	var peri = lvl.peristalsis
	var e := _eg_s
	if peri == null or peri.beads == null:
		return
	var b = peri.beads
	var hud = Game.hud
	_eg_count_sounds(e)
	e["n"] = int(e["n"]) + 1
	# 1 点 ＝ つぶ ＋ ひも 2 ＋ 大きい つぶ 5 − こぼした ぶん
	var want: int = b.got * Peristalsis.PT_BEAD + b.strings_whole * Peristalsis.PT_STRING + b.big_got * Peristalsis.PT_BIG - peri.spilled
	if peri.points != want:
		_eg_bad(e, "点 %d ≠ つぶ %d ＋ ひも %d×2 ＋ 大きい つぶ %d×5 − こぼした %d（＝ %d）" % [peri.points, b.got, b.strings_whole, b.big_got, peri.spilled, want])
	if peri.points < int(e["prev_points"]):
		e["drops"] = int(e["drops"]) + 1
	# 2 光った ゲート ＝ とった 大きい つぶ
	if peri.gates_lit() != b.big_got:
		_eg_bad(e, "光った ゲート %d ≠ とった 大きい つぶ %d" % [peri.gates_lit(), b.big_got])
	# 3 バリア ＝ こえた しるしの かず（こぼしても へらない・しるしより 下へは こぼれない）
	e["peak"] = maxi(int(e["peak"]), peri.points)
	var over := 0
	for m in peri.marks:
		if int(e["peak"]) >= int(m):
			over += 1
	if peri.barriers != over:
		_eg_bad(e, "バリア %d まい（いちばん 多かった 点 %d・しるし %s なら %d まい）" % [peri.barriers, e["peak"], peri.marks, over])
	if peri.barriers > 0 and peri.points < int(peri.marks[peri.barriers - 1]):
		_eg_bad(e, "点 %d が もう とった しるし %d より 下へ こぼれた" % [peri.points, peri.marks[peri.barriers - 1]])
	var bu := _eg_snd(e, "barrier_up")
	if peri.barriers > int(e["barriers"]):
		if bu - int(e["bu_prev"]) != peri.barriers - int(e["barriers"]):
			_eg_bad(e, "バリア %d まいめを とった コマに 音 barrier_up が 鳴らない" % peri.barriers)
		e["barriers"] = peri.barriers
		(e["won_points"] as Array).append(peri.points)
		(e["won_t"] as Array).append(t)
	e["bu_prev"] = bu
	# 4 船の まわりの わ：船の 子 BarrierRings の 細い わ（TorusMesh）が バリアの かずだけ。玉（SphereMesh）で つつまない
	var rr: Node = lvl.player.get_node_or_null("BarrierRings")
	var rings := 0
	if rr != null:
		for c in rr.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (c as MeshInstance3D).mesh
			if not (mesh is TorusMesh):
				_eg_bad(e, "船の まわりの バリアに わで ない 形（%s）" % (mesh.get_class() if mesh != null else "なし"))
			elif (mesh as TorusMesh).outer_radius - (mesh as TorusMesh).inner_radius > 0.3 or (mesh as TorusMesh).inner_radius < 1.2:
				_eg_bad(e, "バリアの わが 太い か 小さい（内 %.2f・外 %.2f m。船が かくれる）" % [(mesh as TorusMesh).inner_radius, (mesh as TorusMesh).outer_radius])
			if String(c.name).begins_with("Ring") and (c as MeshInstance3D).is_visible_in_tree():
				rings += 1
	if rings != peri.barriers or peri.ring_count() != peri.barriers:
		_eg_bad(e, "船の まわりの わが %d 本（バリア %d まい）" % [rings, peri.barriers])
	# 5 ふだ「バリア Nまい！」：船の 上・ほかの HUD に かさならない・ピコの ふきだしでは ない
	var pr: Rect2 = peri.placard_rect()
	if pr.has_area():
		if float(e["pl_from"]) < 0.0:
			e["pl_from"] = t
		e["pl_to"] = t
		e["pl_frames"] = int(e["pl_frames"]) + 1
		var lab: Label = peri._placard_label
		if lab.text != Peristalsis.PLACARD_TEXT % peri.barriers:
			e["pl_text_bad"] = lab.text
		var ship: Rect2 = hud.ship_rect()
		if pr.end.y <= ship.position.y + 1.0 and pr.position.x < ship.end.x and pr.end.x > ship.position.x:
			e["pl_above"] = int(e["pl_above"]) + 1
		if ship.has_area() and pr.intersects(ship):
			_eg_bad(e, "ふだ %s が 船 %s に かかる" % [pr, ship])
		var hr: Dictionary = hud.hud_rects()
		for k in hr:
			if k != "placard" and not String(k).begins_with("sparkle") and (hr[k] as Rect2).intersects(pr):
				_eg_bad(e, "ふだ %s が HUD の %s %s に かかる" % [pr, k, hr[k]])
		if not Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).encloses(pr):
			_eg_bad(e, "ふだ %s が 画面の 外" % pr)
	elif float(e["pl_from"]) >= 0.0:
		(e["pl_secs"] as Array).append(float(e["pl_to"]) - float(e["pl_from"]))
		e["pl_from"] = -1.0
	if hud._msg_panel.visible and String(hud._msg_label.text).contains("バリア") and not lvl.finished:
		_eg_bad(e, "ピコの ふきだしに「%s」（ふだは のりものが 描く）" % hud._msg_label.text)
	# 6 よみだしの しるし：とった ぶんだけ ともる・ともった とき はずむ。棒は 点より 先へ のびない
	var bp: Dictionary = peri.bar_parts()
	var mk: Array = bp["marks"]
	for i in mk.size():
		if bool(mk[i]["won"]) != (i < peri.barriers):
			_eg_bad(e, "よみだしの しるし %d が %s（バリア %d まい）" % [i + 1, "ともって いる" if mk[i]["won"] else "ともらない", peri.barriers])
		e["icon_k"] = maxf(float(e["icon_k"]), float(mk[i]["k"]))
	var full: float = Peristalsis.BAR_W - 6.0
	var fill_x: float = (bp["fill"] as Rect2).size.x
	e["fill_over"] = maxf(float(e["fill_over"]), fill_x - full * float(int(e["peak"])) / float(maxi(peri.points_max, 1)))
	e["prev_points"] = peri.points


func _eg_score_fails(where: String) -> void:
	for line in _eg_s["bad"]:
		_fail("%s: %s" % [where, line])


func _eg_score_course() -> Array:
	return [{"m": 40.0, "beads": [0, 0, 0, 0, 0]}, {"m": 80.0, "big": 0}, {"m": 100.0, "beads": [0, 0, 0, 0, 0, 0]}, {"m": 150.0, "beads": [0, 0, 0, 0, 0]}]


## 点と バリア（設計 6 章・発注の 8・9 番）。ep03 の しょくどう（だん 2）を なにも おさずに、しらべの コースで：
## まんなかに ひも 5・大きい つぶ（80 m）・ひも 6・ひも 5。いちばん 多い 点 16 ＋ 3×2 ＋ 5 ＝ 27、しるし 13・22（45 %・80 % の 切り上げ）。
##  1 点：つぶ ＋1・ひも ＋2・大きい つぶ ＋5（毎コマ たしざんが 合う）。おわりは 27 点
##  2 バリア：2 本めの ひもの 1 つめで 13 点（1 まいめ）、3 本めの ひもの 2 つめで 22 点（2 まいめ）。その コマに 音 barrier_up
##  3 船の まわりの わ：船の 子 BarrierRings の 細い TorusMesh が バリアの かずだけ（玉で つつまない）
##  4 ふだ「バリア Nまい！」：1 秒・船の 上・ほかの HUD に かさならない・ピコの ふきだしに 出ない・文の きまりを まもる
##  5 よみだしの しるしが ともって はずむ。棒は 点の わりあいまで のびる
##  6 大きい つぶ：とった コマに ゲートが 光り（gates[0]）、みどりの 帯（_flash）が その m から はしり、音 gate_lit。
##    gates_lit() ＝ とった 大きい つぶの かず（毎コマ）
func _check_eso_score() -> void:
	var where := "eso score"
	_eg_s = _eg_s_new()
	_eg_s["flash"] = {}
	var each := func(lvl, t: float) -> void:
		_eg_score_each(lvl, t)
		var peri = lvl.peristalsis
		if peri == null or peri.beads == null:
			return
		var fl: Dictionary = _eg_s["flash"]
		if peri.beads.big_got == 1 and not fl.has("at"):
			fl["at"] = peri._flash_from
			fl["k"] = peri._flash
			fl["lit"] = peri.gates[0]["lit"]
			fl["snd"] = _eg_snd(_eg_s, "gate_lit")
	var lvl = await _eg_ride("ep03", 1, "none", {"course": _eg_score_course(), "lumps": 0}, each, 40.0)
	var e := _eg_s
	var peri = lvl.peristalsis
	var b = peri.beads
	_eg_score_fails(where)
	_info("%s: 点 %d／%d・しるし %s・バリア %d まい（とった ときの 点 %s）・音 %s・ふだ %s 秒（船の 上 %d／%d コマ）・しるしの はずみ %.2f 倍" % [where, peri.points, peri.points_max,
		peri.marks, peri.barriers, e["won_points"], e.get("snd", {}), e["pl_secs"], e["pl_above"], e["pl_frames"], e["icon_k"]])
	if not lvl.finished or peri.points_max != 27 or peri.marks != [13, 22]:
		_fail("%s: つかない か、いちばん 多い 点 %d（27）・しるし %s（13・22）" % [where, peri.points_max, peri.marks])
		return
	if peri.points != 27 or b.got != 16 or b.strings_whole != 3 or b.big_got != 1:
		_fail("%s: 点 %d（つぶ %d ＋ ひも %d×2 ＋ 大きい つぶ %d×5 ＝ 27 の はず）" % [where, peri.points, b.got, b.strings_whole, b.big_got])
	if peri.barriers != 2 or e["won_points"] != [13, 22]:
		_fail("%s: バリア %d まい、とった ときの 点 %s（13 と 22：しるし 13・22 に とどいた コマ）" % [where, peri.barriers, e["won_points"]])
	if _eg_snd(e, "barrier_up") != 2 or _eg_snd(e, "bead_bonus") != 3 or _eg_snd(e, "bead_pick") != 16 or _eg_snd(e, "gate_lit") != 1:
		_fail("%s: 音が ちがう（barrier_up 2・bead_bonus 3・bead_pick 16・gate_lit 1）：%s" % [where, e.get("snd", {})])
	var secs: Array = e["pl_secs"]
	if peri.placards != 2 or secs.size() != 2 or float(secs.min()) < 0.8 or float(secs.max()) > Peristalsis.PLACARD_SEC + 0.05:
		_fail("%s: ふだが %d 回・見えた 秒 %s（2 回・0.8〜1.05 秒ずつ）" % [where, peri.placards, secs])
	if int(e["pl_above"]) * 10 < int(e["pl_frames"]) * 8 or String(e["pl_text_bad"]) != "":
		_fail("%s: ふだが 船の 上に ない（%d／%d コマ）か 文が ちがう「%s」" % [where, e["pl_above"], e["pl_frames"], e["pl_text_bad"]])
	for s in [Peristalsis.PLACARD_TEXT % 1, Peristalsis.PLACARD_TEXT % 2, Peristalsis.WAIT_TEXT, Peristalsis.SLIP_SAY]:
		for prb in EpisodeDB.text_problems(s):
			_fail("%s: 文「%s」: %s" % [where, s, prb])
	if float(e["icon_k"]) < 1.2:
		_fail("%s: よみだしの しるしが はずまない（いちばん 大きく %.2f 倍）" % [where, e["icon_k"]])
	var bp: Dictionary = peri.bar_parts()
	var full: float = Peristalsis.BAR_W - 6.0
	if absf((bp["fill"] as Rect2).size.x - full) > 2.0 or float(e["fill_over"]) > 1.0:
		_fail("%s: 棒が 点に 合わない（おわりの 長さ %.0f px・ぜんぶで %.0f px。点より 先へ %.1f px）" % [where, (bp["fill"] as Rect2).size.x, full, e["fill_over"]])
	for m in bp["marks"]:
		if absf(float(m["k"]) - 1.0) > 0.01 or absf(float(m["r"]) * 2.0 - 44.0) > 2.0:
			_fail("%s: しるしが おちついて いない か 44 px で ない（%.2f 倍・%.0f px）" % [where, m["k"], float(m["r"]) * 2.0])
	var fl: Dictionary = e["flash"]
	if fl.is_empty() or absf(float(fl["at"]) - 80.0) > 0.5 or float(fl["k"]) < 0.9 or not bool(fl["lit"]) or int(fl["snd"]) != 1:
		_fail("%s: 大きい つぶを とった コマに ゲートの できごとが ない（光の 帯 %s m から・つよさ %s・ゲート %s・音 gate_lit %s）" % [where, fl.get("at"), fl.get("k"), fl.get("lit"), fl.get("snd")])
	if int(peri.result()["value"]) != 27 or int(peri.result()["tier"]) != 3:
		_fail("%s: けっか %s（27 点・バリア 2 まい：tier 3・value 27）" % [where, peri.result()])
	Game.unload_level()
	await get_tree().process_frame


func _eg_spill_course() -> Array:
	return [{"m": 40.0, "beads": [0, 0, 0, 0, 0]}, {"m": 70.0, "big": 0}, {"m": 82.0, "big": 0}, {"m": 100.0, "bubble": 0}, {"m": 130.0, "beads": [0, 0, 0, 0, 0, 0]},
		{"m": 190.0, "bubble": 0}, {"m": 220.0, "beads": [0, 0, 0, 0, 0]}]


func _eg_spill_each(lvl, t: float) -> void:
	var points0 := int(_eg_s["prev_points"])
	_eg_score_each(lvl, t)
	var peri = lvl.peristalsis
	var e := _eg_s
	if peri == null or peri.beads == null:
		return
	var sp := _eg_snd(e, "bead_spill")
	if peri.spills > int(e["spills"]):
		e["spills"] = peri.spills
		e["spill_t"] = t
		(e["spill_pts"] as Array).append([points0, peri.points])
		if sp - int(e["sp_prev"]) != 1:
			_eg_bad(e, "こぼした コマに 音 bead_spill が 鳴らない")
	e["sp_prev"] = sp
	# こぼれた つぶ：船の 子 BeadFx の「Spill」。こぼした かずの 玉が よこへ とんで 0.4 秒で 消える
	var fx: Node = lvl.player.get_node_or_null("BeadFx")
	var live := {}
	if fx != null:
		for h in fx.get_children():
			if not String(h.name).contains("Spill"):
				continue
			var id := h.get_instance_id()
			live[id] = true
			if not (e["born"] as Dictionary).has(id):
				(e["born"] as Dictionary)[id] = t
				(e["spill_n"] as Array).append(h.get_child_count())
			var age_s: float = t - float((e["born"] as Dictionary)[id])
			for c in h.get_children():
				if c is Node3D:
					e["spill_far"] = maxf(float(e["spill_far"]), absf((c as Node3D).position.x))
					e["spill_back"] = maxf(float(e["spill_back"]), absf((c as Node3D).position.z))
				# 見た目（点検の あとで 足した）：こぼれた 玉は「なくした もの」。はじめの 大きさ（つぶの 何倍か：玉の メッシュは つぶと 同じ
				# 半径）・すぐ ちぢむ・つぶの 材質（緑の シェーダー）で ない・つやの ない うすい 色・すけて いく・前へ とばない
				if c is MeshInstance3D:
					var mi := c as MeshInstance3D
					var k: float = mi.scale.x * (mi.mesh as SphereMesh).radius / RideBeads.R
					if age_s < 0.02:
						e["spill_size0"] = maxf(float(e.get("spill_size0", 0.0)), k)
					elif age_s > 0.1:
						e["spill_size1"] = maxf(float(e.get("spill_size1", 0.0)), k)
					e["spill_fwd"] = maxf(float(e.get("spill_fwd", 0.0)), -mi.position.z)
					var sm := mi.material_override as StandardMaterial3D
					if sm == null or mi.material_override == peri.beads._mat:
						e["spill_mat_bad"] = "つぶと 同じ 材質（%s）" % mi.material_override
					else:
						if sm.albedo_color.s > 0.25 or sm.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
							e["spill_mat_bad"] = "色 %s（あざやかさ %.2f。0.25 まで）" % [sm.albedo_color, sm.albedo_color.s]
						if age_s < 0.02:
							e["spill_a0"] = maxf(float(e.get("spill_a0", 0.0)), sm.albedo_color.a)
						elif age_s > 0.3:
							e["spill_a1"] = maxf(float(e.get("spill_a1", 0.0)), sm.albedo_color.a)
	for id in (e["born"] as Dictionary).keys():
		if not live.has(id):
			e["life"] = maxf(float(e["life"]), t - float((e["born"] as Dictionary)[id]))
			(e["born"] as Dictionary).erase(id)
	# かずが ふるえる（こぼした すぐ あと）。あとは もとの ところ
	var lab: Label = peri._count_label
	if lab != null and is_instance_valid(lab):
		if t - float(e["spill_t"]) < Peristalsis.COUNT_SHAKE_SEC:
			e["shake"] = maxf(float(e["shake"]), absf(lab.position.x))
		elif t - float(e["spill_t"]) > 0.6:
			e["shake_rest"] = maxf(float(e["shake_rest"]), absf(lab.position.x))
	# われた あわ：POP_SEC 秒で 消える
	for bb in peri.bubbles:
		if bb.popped:
			var id2: int = bb.get_instance_id()
			if not (e["pop_t"] as Dictionary).has(id2):
				(e["pop_t"] as Dictionary)[id2] = t
			elif t - float((e["pop_t"] as Dictionary)[id2]) > AirBubble.POP_SEC + 0.06 and bb.visible:
				_eg_bad(e, "われた あわ（%.0f m）が %.2f 秒 たっても 見える" % [bb.prog, t - float((e["pop_t"] as Dictionary)[id2])])


## こぼれる つぶ（発注の 8 番）。ep03 の しょくどう（だん 2）を なにも おさずに、しらべの コースで：ひも 5・大きい つぶ 2 つ（70・82 m）・
## まんなかの あわ（100 m）・ひも 6・まんなかの あわ（190 m）・ひも 5。いちばん 多い 点 32、しるし 15・26（45 %・80 % の 切り上げ）。
##  1 だえき なし：1 つめの あわで 17 → 15 点（3 点 こぼす ところを、もう とった しるし 15 で とまる）、2 つめで 23 → 20 点。
##    その コマに 音 bead_spill、こぼした かずの 玉が 船から よこへ 2 m いじょう とんで 0.4 秒で 消え（前後へは 0.8 m まで）、
##    玉は「なくした もの」の 見た目（つぶの 半分から すぐ ちぢむ・つぶと べつの つやの ない うすい 色・すけて いく・前へ とばない）、
##    かずが ふるえる。あわは われて 0.3 秒で 消え、同じ あわに 2 回 ぶつからない（ぶつかった 2 回・おちた 2 回）
##  2 だえき 2 こ：つるんと すべって なにも こぼさない（点は 1 回も へらない）。あわは われない
##  3 2 つめの なみまで どの だんも 0.8 秒
##  4 とびらの ふちに ぶつかっても こぼさない（ここまで あつめた つぶは い（胃）へ もって 入る）
func _check_eso_spill() -> void:
	var where := "eso spill"
	var sets := {"course": _eg_spill_course(), "lumps": 0}
	_eg_s = _eg_s_new()
	var lvl = await _eg_ride("ep03", 1, "none", sets, _eg_spill_each, 45.0)
	var e := _eg_s
	var peri = lvl.peristalsis
	_eg_score_fails(where)
	_info("%s: 点 %d／%d・こぼした %d 回 %d 点 %s・とんだ 玉 %s こ（よこ %.1f m・前後 %.1f m・%.2f 秒）・かずの ふるえ %.1f px・ぶつかった %d・おちた %d・われた あわ %d・音 %s" % [where,
		peri.points, peri.points_max, peri.spills, peri.spilled, e["spill_pts"], e["spill_n"], e["spill_far"], e["spill_back"], e["life"], e["shake"], peri.bumps, peri.falls, peri.pops, e.get("snd", {})])
	if not lvl.finished or peri.marks != [15, 26]:
		_fail("%s: つかない か しるしが %s（15・26）" % [where, peri.marks])
		return
	if e["spill_pts"] != [[17, 15], [23, 20]] or peri.spills != 2 or peri.spilled != 5:
		_fail("%s: こぼした 点 %s（17 → 15：しるし 15 で とまる、23 → 20：3 点）。%d 回・%d 点" % [where, e["spill_pts"], peri.spills, peri.spilled])
	if peri.bumps != 2 or peri.falls != 2 or peri.pops != 2:
		_fail("%s: ぶつかった %d 回・おちた %d 回・われた あわ %d（あわ 2 つに 1 回ずつ）" % [where, peri.bumps, peri.falls, peri.pops])
	if _eg_snd(e, "bead_spill") != 2 or e["spill_n"] != [2, 3] or peri.beads.spills_made != 5:
		_fail("%s: 音 bead_spill %d 回・とんだ 玉 %s（こぼした かず 2 と 3）" % [where, _eg_snd(e, "bead_spill"), e["spill_n"]])
	if float(e["spill_far"]) < 2.0 or float(e["spill_back"]) > 0.8 or float(e["life"]) > 0.42 or not (e["born"] as Dictionary).is_empty():
		_fail("%s: こぼれた 玉が よこへ %.1f m（2 m いじょう）・前後へ %.1f m（0.8 m まで）・%.2f 秒 のこる（0.4 秒まで）" % [where, e["spill_far"], e["spill_back"], e["life"]])
	if float(e["shake"]) < 2.0 or float(e["shake_rest"]) > 0.5:
		_fail("%s: こぼした とき かずが ふるえない（%.1f px）か もどらない（%.1f px）" % [where, e["shake"], e["shake_rest"]])
	# こぼれた 玉の 見た目（点検の あとで 足した。前は コースの つぶと 同じ 玉が 0.75 倍で 出て、さいごの 3 分の 1 だけ ちぢんだ）
	_info("%s: こぼれた 玉の 見た目：はじめ つぶの %.2f 倍・0.1 秒 あと %.2f 倍、こさ %.2f → 0.3 秒 あと %.2f、前へ %.2f m、材質 %s" % [where,
		e.get("spill_size0", -1.0), e.get("spill_size1", -1.0), e.get("spill_a0", -1.0), e.get("spill_a1", -1.0), e.get("spill_fwd", 0.0), e.get("spill_mat_bad", "つぶと べつ・つやなし")])
	if float(e.get("spill_size0", 9.0)) > 0.55 or float(e.get("spill_size0", 0.0)) < 0.3 or float(e.get("spill_size1", 9.0)) > 0.45:
		_fail("%s: こぼれた 玉が 大きい・ちぢまない（はじめ つぶの %.2f 倍：0.3〜0.55、0.1 秒 あと %.2f 倍：0.45 まで）" % [where, e.get("spill_size0", -1.0), e.get("spill_size1", -1.0)])
	if e.has("spill_mat_bad"):
		_fail("%s: こぼれた 玉が コースの つぶに 見える：%s" % [where, e["spill_mat_bad"]])
	if float(e.get("spill_a0", 9.0)) > 0.75 or float(e.get("spill_a1", 9.0)) > 0.45:
		_fail("%s: こぼれた 玉が すけて いかない（こさ はじめ %.2f：0.75 まで、0.3 秒 あと %.2f：0.45 まで）" % [where, e.get("spill_a0", -1.0), e.get("spill_a1", -1.0)])
	if float(e.get("spill_fwd", 0.0)) > 0.05:
		_fail("%s: こぼれた 玉が 前（レーンの ほう）へ %.2f m とぶ（よこ・上・うしろへ）" % [where, e.get("spill_fwd", 0.0)])
	if peri.points != 27 or peri.barriers != 2:
		_fail("%s: おわりの 点 %d・バリア %d まい（27 点・2 まい）" % [where, peri.points, peri.barriers])
	# 2 だえき 2 こ
	_eg_s = _eg_s_new()
	var s2 := sets.duplicate(true)
	s2["saliva"] = 2
	var lvl2 = await _eg_ride("ep03", 1, "none", s2, _eg_spill_each, 45.0)
	var p2 = lvl2.peristalsis
	_eg_score_fails(where + " saliva")
	_info("%s saliva 2: 点 %d・つるん %d 回・こぼした %d 回・点が へった コマ %d・われた あわ %d・おちた %d" % [where, p2.points, p2.saves, p2.spills, _eg_s["drops"], p2.pops, p2.falls])
	if p2.saves < 1 or p2.spills != 0 or int(_eg_s["drops"]) != 0 or p2.pops != 0 or p2.falls != 0:
		_fail("%s: だえきが あるのに なくした（つるん %d 回・こぼした %d 回・点が へった コマ %d・われた あわ %d・おちた %d）" % [where, p2.saves, p2.spills, _eg_s["drops"], p2.pops, p2.falls])
	# 3 2 つめの なみ
	var eso := StageDB.get_stage("esophagus")
	for st in [1, 2, 3, 4]:
		if absf(float(StageDB.ladder_row(eso, st)["second_delay"]) - 0.8) > 0.001:
			_fail("%s: だん %d の second_delay が %.1f 秒（どの だんも 0.8）" % [where, st, float(StageDB.ladder_row(eso, st)["second_delay"])])
	# 4 とびらの ふち（だん 2 から）：385 m から → を おして ふちに ぶつかる。なみからは おちるが、つぶは こぼさない
	_eg_s = _eg_s_new()
	_eg_r = {"spills": -1, "pts": -1, "rim": 0, "end_spills": -1, "end_pts": -1}
	var each_r := func(l, t: float) -> void:
		_eg_spill_each(l, t)
		var pe = l.peristalsis
		var pp: float = l.path.progress_at(l.player.global_position)
		var sd: float = pe._side_of(l.player.global_position, pp)
		if pp > 385.0 and pe.rim_bumps == 0:
			Input.action_press("move_right")
		else:
			Input.action_release("move_right")
		if pe.rim_bumps > 0 and sd > 0.5:
			Input.action_press("move_left")
		else:
			Input.action_release("move_left")
		if pp < 385.0:
			_eg_r["spills"] = pe.spills
			_eg_r["pts"] = pe.points
		_eg_r["rim"] = pe.rim_bumps
		_eg_r["end_spills"] = pe.spills
		_eg_r["end_pts"] = pe.points
	var lvl3 = await _eg_ride("ep03", 1, "none", sets, each_r, 45.0)
	Input.action_release("move_right")
	Input.action_release("move_left")
	_info("%s rim: ふちに ぶつかった %d 回・こぼした 回数 %d → %d・点 %d → %d" % [where, _eg_r["rim"], _eg_r["spills"], _eg_r["end_spills"], _eg_r["pts"], _eg_r["end_pts"]])
	if not lvl3.finished or int(_eg_r["rim"]) != 1 or int(_eg_r["end_spills"]) != int(_eg_r["spills"]) or int(_eg_r["end_pts"]) < int(_eg_r["pts"]) or int(_eg_r["pts"]) < 20:
		_fail("%s: とびらの ふちで つぶを こぼした（ぶつかった %d 回・こぼした 回数 %d → %d・点 %d → %d）" % [where, _eg_r["rim"], _eg_r["spills"], _eg_r["end_spills"], _eg_r["pts"], _eg_r["end_pts"]])
	Game.unload_level()
	await get_tree().process_frame


## 大きい つぶは 道を えらばせる（発注の 9 番）。本物の コース。
##  1 どの だんも 大きい つぶは 3 つ。自動操縦は 3 つ とって ゲートが 3 つ 光り（けっか tier 3）、あわに ぶつからない
##  2 だん 2（カルテ 3）：1 つめの 大きい つぶ（ひだりの レーン）を とって その レーンに いつづけた 船は、先の あわ（14〜15 m）に
##    ぶつかって 3 点 こぼす。もどった 船（自動操縦）は ぶつからない
##  3 だん 1（カルテ 2）の 大きい つぶの 先には あわが 無い（同じ うごきで ぶつからない）
func _check_eso_dare() -> void:
	var where := "eso dare"
	for c in [["ep02", 1, 1], ["ep03", 1, 2]]:
		_eg_s = _eg_s_new()
		var lvl = await _eg_ride(c[0], c[1], "pilot", {}, _eg_score_each, 45.0)
		var peri = lvl.peristalsis
		_eg_score_fails("%s pilot %s" % [where, c[0]])
		_info("%s pilot %s: 点 %d／%d・大きい つぶ %d／%d・ゲート %s・バリア %d まい・ぶつかった %d・けっか %s" % [where, c[0], peri.points, peri.points_max, peri.beads.big_got, peri.beads.big_count,
			peri.gates_text(), peri.barriers, peri.bumps, peri.result()])
		if not lvl.finished or peri.beads.big_count != 3 or peri.beads.big_got != 3 or peri.gates_lit() != 3 or int(peri.result()["tier"]) != 3:
			_fail("%s: 自動操縦（%s）の 大きい つぶ %d／%d・光った ゲート %d・けっか %s（3 つ・tier 3）" % [where, c[0], peri.beads.big_got, peri.beads.big_count, peri.gates_lit(), peri.result()])
		if peri.bumps != 0 or peri.spills != 0 or peri.barriers != 2:
			_fail("%s: 自動操縦（%s）が ぶつかった %d 回・こぼした %d 回・バリア %d まい（0・0・2）" % [where, c[0], peri.bumps, peri.spills, peri.barriers])
		# 1 つめの 大きい つぶの レーン（ひだり）に いつづける：40〜75 m の あいだ よこ −2.8 m
		_eg_s = _eg_s_new()
		_eg_s["stay"] = {"big": false, "bump_m": -1.0, "spill": [], "bumps": 0}
		var stay := func(l, t: float) -> void:
			_eg_spill_each(l, t)
			var pe = l.peristalsis
			var pp: float = l.path.progress_at(l.player.global_position)
			var sd: float = pe._side_of(l.player.global_position, pp)
			var st: Dictionary = _eg_s["stay"]
			if pp > 36.0 and pp < 75.0 and sd > -2.7 and pe.bumps == 0:
				Input.action_press("move_left")
			else:
				Input.action_release("move_left")
			if pp < 60.0:
				st["big"] = pe.beads.big_got >= 1
			if pp < 80.0:
				st["bumps"] = pe.bumps
				if pe.bumps > 0 and float(st["bump_m"]) < 0.0:
					st["bump_m"] = pp
		var lvl2 = await _eg_ride(c[0], c[1], "none", {}, stay, 12.0)
		Input.action_release("move_left")
		var st: Dictionary = _eg_s["stay"]
		_info("%s stay %s（だん %d）: 大きい つぶ %s・80 m までに ぶつかった %d 回（%.0f m）・こぼした %s" % [where, c[0], c[2], st["big"], st["bumps"], st["bump_m"], _eg_s["spill_pts"]])
		if not bool(st["big"]):
			_fail("%s: %s で ひだりの レーンへ 出ても 1 つめの 大きい つぶが とれない" % [where, c[0]])
		if int(c[2]) >= 2:
			var first: Array = (_eg_s["spill_pts"] as Array)[0] if not (_eg_s["spill_pts"] as Array).is_empty() else [0, 0]
			if int(st["bumps"]) != 1 or float(st["bump_m"]) < 60.0 or float(st["bump_m"]) > 68.0 or int(first[0]) - int(first[1]) != 3:
				_fail("%s: だん %d で 大きい つぶの レーンに いつづけた 船が 先の あわに ぶつからない・3 点 こぼさない（ぶつかった %d 回・%.0f m・点 %s）" % [where, c[2], st["bumps"], st["bump_m"], first])
		elif int(st["bumps"]) != 0:
			_fail("%s: だん 1 で 大きい つぶの 先に あわが ある（ぶつかった %d 回・%.0f m）" % [where, st["bumps"], st["bump_m"]])
		lvl2 = null
	Game.unload_level()
	await get_tree().process_frame


var _eg_r := {}

func _eg_rows_of(peri) -> Array:
	var out: Array = []
	for bb in peri.bubbles:
		if not is_nan(bb.row_gap):
			out.append(bb)
	return out


func _eg_rows_each(lvl, t: float) -> void:
	_eg_spill_each(lvl, t)
	var peri = lvl.peristalsis
	var e := _eg_r
	if peri == null:
		return
	var pp: float = lvl.path.progress_at(lvl.player.global_position)
	var sd: float = peri._side_of(lvl.player.global_position, pp)
	var cam: Camera3D = lvl.get_viewport().get_camera_3d()
	for bb in _eg_rows_of(peri):
		var id: int = bb.get_instance_id()
		if not (e["rows"] as Dictionary).has(id):
			(e["rows"] as Dictionary)[id] = {"m": bb.prog, "base": bb.base_side, "gap": bb.row_gap, "sway": bb.sway, "moved": 0.0, "ray": "", "pass": INF, "r_draw": 0.0, "r_hit": 0.0}
			for c in bb._body.get_children():
				if c is MeshInstance3D and (c as MeshInstance3D).material_override == bb._mat:
					(e["rows"] as Dictionary)[id]["r_draw"] = ((c as MeshInstance3D).mesh as SphereMesh).radius
			(e["rows"] as Dictionary)[id]["r_hit"] = (bb._cs.shape as CylinderShape3D).radius
		var r: Dictionary = (e["rows"] as Dictionary)[id]
		if not bb.popped:
			r["moved"] = maxf(float(r["moved"]), absf(bb.side - bb.base_side))
		# 1.8 秒 前：カメラから あわへの 線が 場所の 面（レイヤー 1）に 当たらない
		if String(r["ray"]) == "" and peri.riding and pp >= bb.prog - 1.8 * peri.speed:
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, bb.global_position, 1)
			var hit: Dictionary = lvl.get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty() or (hit["position"] as Vector3).distance_to(bb.global_position) < 1.5:
				r["ray"] = "ok %.1f s" % ((bb.prog - pp) / peri.speed)
			else:
				r["ray"] = "hit %s（あわから %.1f m）" % [hit["collider"].name if hit.get("collider") != null else "?", (hit["position"] as Vector3).distance_to(bb.global_position)]
		# 列を とおる とき（列の m を こえた コマ）の 船の よこ
		if float(r["pass"]) == INF and pp >= bb.prog:
			r["pass"] = sd


## あわの 列（発注の 10 番・設計 5 章）。本物の コース（だん 2 ＝ カルテ 3 の しょくどう。3・4 だんめは 同じ コース）。
##  1 列は 3 つ（あわ 6 つ）：となりあう レーンの まんなかに 2 つ、同じ m。見える 半径 1.2 m・当たり 0.9 m。ゆれない
##    （だん 4 の sway 0.4 m でも うごかない。1 つだけの あわは だん 4 で ゆれる）
##  2 自動操縦は 3 つとも あいた レーン（よこ 1.0 m いない）を とおって ぶつからない
##  3 列に であう 1.8 秒 前、カメラから あわ 2 つへの 線が 場所の 面に 当たらない（まがりかどの かげに 置かない）
##  4 なにも おさない 船（だえき なし）は 1 つめの 列で 1 回 ぶつかる：あわは 2 つ とも われ、はじかれた 船が となりの
##    あわに もう 1 回 ぶつからない（列の 先 25 m までに ぶつかった 1 回・こぼした 1 回）
##  5 だえきが ある とき、列で すべる 向きは あいた レーンの ほう（しずく 1 つ。となりの あわの ほうへ すべると 2 つ つかう）
func _check_eso_rows() -> void:
	var where := "eso rows"
	# 1〜3 自動操縦（だん 2）
	_eg_s = _eg_s_new()
	_eg_r = {"rows": {}}
	var lvl = await _eg_ride("ep03", 1, "pilot", {}, _eg_rows_each, 45.0)
	var peri = lvl.peristalsis
	_eg_score_fails(where + " pilot")
	var rows: Dictionary = _eg_r["rows"]
	var by_m := {}
	for id in rows:
		var r: Dictionary = rows[id]
		var key := int(round(float(r["m"])))
		if not by_m.has(key):
			by_m[key] = []
		(by_m[key] as Array).append(r)
		var lane := float(r["base"]) / Peristalsis.LANE_W
		if absf(lane - roundf(lane)) > 0.01 or absf(float(r["sway"])) > 0.0 or float(r["moved"]) > 0.01:
			_fail("%s: 列の あわ（%.0f m）が レーンの まんなかに ない か ゆれる（よこ %.2f m・sway %.2f・うごいた %.2f m）" % [where, r["m"], r["base"], r["sway"], r["moved"]])
		if absf(float(r["r_draw"]) - 1.2) > 0.02 or absf(float(r["r_hit"]) - 0.9) > 0.02:
			_fail("%s: 列の あわ（%.0f m）の 見える 半径 %.2f m（1.2）・当たり %.2f m（0.9）" % [where, r["m"], r["r_draw"], r["r_hit"]])
		if not String(r["ray"]).begins_with("ok"):
			_fail("%s: 列（%.0f m）の あわが 1.8 秒 前に カメラから 見えない（%s）" % [where, r["m"], r["ray"]])
		if absf(float(r["pass"]) - float(r["gap"])) > 1.0:
			_fail("%s: 自動操縦が 列（%.0f m）の あいた レーン（よこ %.1f m）を とおらない（船の よこ %.1f m）" % [where, r["m"], r["gap"], r["pass"]])
	var line := ""
	for key in by_m:
		var pair: Array = by_m[key]
		line += "%d m［%s］あいた レーン %.1f・船 %.1f・%s　" % [key, "・".join(PackedStringArray(pair.map(func(x): return "%.1f" % float(x["base"])))), pair[0]["gap"], pair[0]["pass"], pair[0]["ray"]]
		if pair.size() != 2 or absf(absf(float(pair[0]["base"]) - float(pair[1]["base"])) - Peristalsis.LANE_W) > 0.01:
			_fail("%s: 列（%d m）が となりあう レーンの あわ 2 つで ない（%d つ）" % [where, key, pair.size()])
	_info("%s pilot: 列 %d つ（あわ %d）%s、ぶつかった %d" % [where, by_m.size(), rows.size(), line, peri.bumps])
	if by_m.size() != 3 or rows.size() != 6 or peri.bumps != 0 or not lvl.finished:
		_fail("%s: 列が %d つ・あわ %d（3 つ・6）、自動操縦が ぶつかった %d 回" % [where, by_m.size(), rows.size(), peri.bumps])
	# 1 だん 4：列は ゆれない・1 つだけの あわは ゆれる（6 秒 見る）
	_eg_s = _eg_s_new()
	_eg_r = {"rows": {}, "single": 0.0}
	var each4 := func(l, t: float) -> void:
		_eg_rows_each(l, t)
		for bb in l.peristalsis.bubbles:
			if is_nan(bb.row_gap) and not bb.popped:
				_eg_r["single"] = maxf(float(_eg_r["single"]), absf(bb.side - bb.base_side))
	var lvl4 = await _eg_ride("ep03", 1, "pilot", {"step": 4}, each4, 6.0)
	var moved4 := 0.0
	for id in (_eg_r["rows"] as Dictionary):
		moved4 = maxf(moved4, float((_eg_r["rows"] as Dictionary)[id]["moved"]))
	_info("%s step 4: 列の あわ %d つ・いちばん うごいた %.2f m、1 つだけの あわ %.2f m（sway %.1f）" % [where, (_eg_r["rows"] as Dictionary).size(), moved4, _eg_r["single"], float(lvl4.peristalsis.rung.get("sway", 0.0))])
	if (_eg_r["rows"] as Dictionary).size() != 6 or moved4 > 0.01 or float(_eg_r["single"]) < 0.2:
		_fail("%s: だん 4 で 列の あわが うごく（%.2f m）か、1 つだけの あわが ゆれない（%.2f m）" % [where, moved4, _eg_r["single"]])
	# 4 なにも おさない 船：1 つめの 列（118 m）で 1 回
	_eg_s = _eg_s_new()
	_eg_r = {"rows": {}, "b143": -1, "s143": -1, "popped": 0}
	var each_n := func(l, t: float) -> void:
		_eg_rows_each(l, t)
		var pe = l.peristalsis
		var pp: float = l.path.progress_at(l.player.global_position)
		if pp < 143.0:
			_eg_r["b143"] = pe.bumps
			_eg_r["s143"] = pe.spills
			var n := 0
			for bb in _eg_rows_of(pe):
				if bb.popped and absf(bb.prog - 118.0) < 1.0:
					n += 1
			_eg_r["popped"] = n
	await _eg_ride("ep03", 1, "none", {}, each_n, 14.0)
	_eg_score_fails(where + " none")
	_info("%s none: 143 m までに ぶつかった %d 回・こぼした %d 回 %s・われた 列の あわ %d" % [where, _eg_r["b143"], _eg_r["s143"], _eg_s["spill_pts"], _eg_r["popped"]])
	if int(_eg_r["b143"]) != 1 or int(_eg_r["s143"]) != 1 or int(_eg_r["popped"]) != 2:
		_fail("%s: なにも おさない 船が 1 つめの 列で ぶつかった %d 回・こぼした %d 回・われた あわ %d（1 回・1 回・2 つ とも）" % [where, _eg_r["b143"], _eg_r["s143"], _eg_r["popped"]])
	# 5 だえき 2 こ・列の 手前で ふさがった がわ（ひだり）へ 0.6 m よって おく：あいた レーン（みぎ）へ すべって しずく 1 つ
	_eg_s = _eg_s_new()
	_eg_r = {"rows": {}, "saves": -1, "saliva": -1, "side": 0.0, "spills": -1}
	var each_s := func(l, t: float) -> void:
		_eg_rows_each(l, t)
		var pe = l.peristalsis
		var pp: float = l.path.progress_at(l.player.global_position)
		var sd: float = pe._side_of(l.player.global_position, pp)
		if pp > 80.0 and pp < 116.0 and sd > -0.6:
			Input.action_press("move_left")
		else:
			Input.action_release("move_left")
		if pp < 140.0:
			_eg_r["saves"] = pe.saves
			_eg_r["saliva"] = pe.saliva
			_eg_r["spills"] = pe.spills
			if pp > 128.0:
				_eg_r["side"] = sd
	await _eg_ride("ep03", 1, "none", {"saliva": 2}, each_s, 12.0)
	Input.action_release("move_left")
	_info("%s saliva: 140 m までに つるん %d 回・のこり %d・こぼした %d・列の 先の 船の よこ %.1f m" % [where, _eg_r["saves"], _eg_r["saliva"], _eg_r["spills"], _eg_r["side"]])
	if int(_eg_r["saves"]) != 1 or int(_eg_r["saliva"]) != 1 or int(_eg_r["spills"]) != 0 or float(_eg_r["side"]) < 0.5:
		_fail("%s: 列で すべった 向きが あいた レーンで ない（つるん %d 回・のこり %d・こぼした %d・列の 先の よこ %.1f m。1 回・1・0・みぎ）" % [where, _eg_r["saves"], _eg_r["saliva"], _eg_r["spills"], _eg_r["side"]])
	Game.unload_level()
	await get_tree().process_frame


## よみだし（発注の 11 番の 前半・設計 7 章）。カルテ 3 の しょくどう、だえき 3 こ、なにも おさない。
##  1 ノード RideReadout は 左上（24, 84）で、いつも 同じ 大きさ（なみを まつ・のる・つるん！・ついた あと）。ふくらんだ ときも
##    画面の 3 % まで
##  2 かず（Count）＝ 点。棒（ScoreBar）は 240×24 px、しるし 2 つ（44 px・わの 形）は しるしの 点の ところ、とる まで ともらない
##  3 だえきの しずく：のって いる あいだ 見える。つるんで 1 つ へる
##  4 文（Text）：のって いる あいだは 無い。なみを まつ あいだ「なみを まってね」、すべったら「つるん！」、ついたら けっかの ことば。
##    文は わくの 中
##  5 センチと わの しるし 3 つは 無い（どの Label にも「センチ」が 無い・GateIcons が 無い）
func _check_eso_readout() -> void:
	var where := "eso readout"
	_eg_r = {"sizes": {}, "pos": {}, "texts": {}, "count_bad": 0, "ride_text": 0, "ride_n": 0, "drops_hidden": 0, "cm": "", "text_out": "", "wait_n": 0, "slip_n": 0, "area": 0.0,
		"bar": "", "saliva_seen": {}}
	var each := func(lvl, _t: float) -> void:
		var peri = lvl.peristalsis
		var e := _eg_r
		if peri == null or peri._readout == null or not is_instance_valid(peri._readout):
			return
		var ro: Control = peri._readout
		(e["sizes"] as Dictionary)[ro.size] = true
		(e["pos"] as Dictionary)[ro.position] = true   # ふくらんで いる あいだ global_position は うごく（まんなかを 中心に ふくらむ）
		var txt: Label = ro.find_child("Text", true, false) as Label
		var cnt: Label = ro.find_child("Count", true, false) as Label
		var bar: Control = ro.find_child("ScoreBar", true, false) as Control
		var drops: Control = ro.find_child("Drops", true, false) as Control
		if txt == null or cnt == null or bar == null or drops == null:
			e["bar"] = "よみだしの 部品が ない（Text %s・Count %s・ScoreBar %s・Drops %s）" % [txt, cnt, bar, drops]
			return
		if cnt.text != str(peri.points) or not cnt.is_visible_in_tree():
			e["count_bad"] = int(e["count_bad"]) + 1
		(e["saliva_seen"] as Dictionary)[peri.saliva] = true
		var shown: String = txt.text if txt.is_visible_in_tree() else ""
		(e["texts"] as Dictionary)[shown] = int((e["texts"] as Dictionary).get(shown, 0)) + 1
		if shown != "" and ro.scale.x < 1.001 and not ro.get_global_rect().grow(1.0).encloses(txt.get_global_rect()):
			e["text_out"] = "「%s」%s が わく %s の 外" % [shown, txt.get_global_rect(), ro.get_global_rect()]
		if peri.riding and not lvl.finished and peri._slip_show <= 0.0:
			e["ride_n"] = int(e["ride_n"]) + 1
			if shown != "":
				e["ride_text"] = int(e["ride_text"]) + 1
			if not drops.is_visible_in_tree() or absf(drops.size.x - 3.0 * Peristalsis.DROP_W) > 0.5:
				e["drops_hidden"] = int(e["drops_hidden"]) + 1
		for l2 in ro.find_children("*", "Label", true, false):
			if String((l2 as Label).text).contains("センチ"):
				e["cm"] = (l2 as Label).text
		if ro.find_child("GateIcons", true, false) != null:
			e["cm"] = "GateIcons"
		if not bar.is_visible_in_tree() or bar.size.x < Peristalsis.BAR_W or bar.size.y < 44.0:
			e["bar"] = "棒の 箱 %s（240×44 いじょう）" % bar.size
		var hr: Dictionary = Game.hud.hud_rects()
		if hr.has("readout"):
			e["area"] = maxf(float(e["area"]), (hr["readout"] as Rect2).get_area())
	var lvl = await _eg_ride("ep03", 1, "none", {"saliva": 3}, each, 45.0)
	var peri = lvl.peristalsis
	var e := _eg_r
	var view: Vector2 = get_viewport().get_visible_rect().size
	_info("%s: 大きさ %s・ところ %s・文 %s・のって いる コマ %d（文が 出た %d・しずくが 見えない %d）・かずが 点と ちがう コマ %d・ふくらんだ 四角 %.1f %%・つるん %d 回" % [where, (e["sizes"] as Dictionary).keys(),
		(e["pos"] as Dictionary).keys(), e["texts"], e["ride_n"], e["ride_text"], e["drops_hidden"], e["count_bad"], float(e["area"]) / (view.x * view.y) * 100.0, peri.saves])
	if (e["sizes"] as Dictionary).size() != 1 or (e["pos"] as Dictionary).keys() != [Vector2(24, 84)]:
		_fail("%s: よみだしの 大きさ・ところが かわる（大きさ %s・ところ %s。いつも 同じ・左上 (24, 84)）" % [where, (e["sizes"] as Dictionary).keys(), (e["pos"] as Dictionary).keys()])
	if float(e["area"]) > view.x * view.y * 0.03:
		_fail("%s: よみだしが 大きい（ふくらんだ とき 画面の %.1f %%。3 %% まで）" % [where, float(e["area"]) / (view.x * view.y) * 100.0])
	if String(e["bar"]) != "" or String(e["cm"]) != "" or String(e["text_out"]) != "":
		_fail("%s: %s %s %s" % [where, e["bar"], ("「%s」が のこって いる（センチ・わの しるしは 出さない）" % e["cm"]) if String(e["cm"]) != "" else "", e["text_out"]])
	if int(e["count_bad"]) > 2 or int(e["ride_n"]) < 600:
		_fail("%s: かずが 点と ちがう コマ %d・のって いる コマ %d（600 いじょう）" % [where, e["count_bad"], e["ride_n"]])
	if int(e["ride_text"]) > 0 or int(e["drops_hidden"]) > 0:
		_fail("%s: のって いる あいだに 文が 出た（%d コマ）か しずくが 見えない（%d コマ）" % [where, e["ride_text"], e["drops_hidden"]])
	var texts: Dictionary = e["texts"]
	var word := EpisodeDB.result_word(peri.result())
	if int(texts.get(Peristalsis.WAIT_TEXT, 0)) < 10 or int(texts.get(Peristalsis.SLIP_SAY, 0)) < 30 or int(texts.get(word, 0)) < 1:
		_fail("%s: 文が 出ない（「%s」%d コマ・「%s」%d コマ・ついた あと「%s」%d コマ）" % [where, Peristalsis.WAIT_TEXT, texts.get(Peristalsis.WAIT_TEXT, 0), Peristalsis.SLIP_SAY, texts.get(Peristalsis.SLIP_SAY, 0), word, texts.get(word, 0)])
	for k in texts:
		if not [Peristalsis.WAIT_TEXT, Peristalsis.SLIP_SAY, word, ""].has(k):
			_fail("%s: よみだしに ほかの 文「%s」" % [where, k])
	if peri.saves < 1 or not (e["saliva_seen"] as Dictionary).has(2):
		_fail("%s: つるんで しずくが へらない（つるん %d 回・のこり %d）" % [where, peri.saves, peri.saliva])
	# 棒と しるし
	var bp: Dictionary = peri.bar_parts()
	var back: Rect2 = bp["back"]
	var mk: Array = bp["marks"]
	if absf(back.size.x - 240.0) > 0.5 or absf(back.size.y - 24.0) > 0.5 or mk.size() != 2:
		_fail("%s: 棒が %s（240×24 px）・しるし %d つ（2 つ）" % [where, back.size, mk.size()])
	else:
		for i in 2:
			var want_x: float = back.position.x + back.size.x * float(peri.marks[i]) / float(peri.points_max)
			if absf((mk[i]["center"] as Vector2).x - want_x) > 0.5 or absf(float(mk[i]["r"]) * 2.0 - 44.0) > 2.0 or bool(mk[i]["won"]) != (i < peri.barriers):
				_fail("%s: しるし %d が しるしの 点の ところに ない・44 px で ない・ともりかたが ちがう（x %.0f・ほしい %.0f・%.0f px・%s）" % [where, i + 1, (mk[i]["center"] as Vector2).x, want_x, float(mk[i]["r"]) * 2.0, mk[i]["won"]])
	if absf(float(StageDB.get_stage("esophagus")["waves"]["body_cm"]) - 25.0) > 0.01:
		_fail("%s: body_cm が データから 消えた" % where)
	Game.unload_level()
	await get_tree().process_frame


## なみに のって いる あいだ カードの しらせ（ふだ）を 出さない（設計 7 章：つぶの こたえと 同じ かどで とりあう）。
## カルテ 2・3 の しょくどうを なにも おさずに：つく まで しらせが 1 コマも 出ない。みつけた カードは ためて あり（_card_queue）、
## ついたら みつけた ことに なる（Game.found_cards・ずかん）。こわれると：のって いる あいだに 左上に しらせが 出る
func _check_eso_chips() -> void:
	for c in [["ep02", 1], ["ep03", 1]]:
		var where := "eso chips %s:%d" % [c[0], c[1]]
		_eg_r = {"chip": 0, "queue": 0, "n": 0, "first": ""}
		var each := func(lvl, _t: float) -> void:
			if lvl.finished:
				return
			_eg_r["n"] = int(_eg_r["n"]) + 1
			_eg_r["queue"] = maxi(int(_eg_r["queue"]), lvl._card_queue.size())
			var chip = Game.hud.card_chip()
			if chip != null:
				_eg_r["chip"] = int(_eg_r["chip"]) + 1
				if String(_eg_r["first"]) == "":
					_eg_r["first"] = "%.0f m" % lvl.path.progress_at(lvl.player.global_position)
		var lvl = await _eg_ride(c[0], c[1], "none", {}, each, 45.0)
		var held := int(_eg_r["queue"])
		_info("%s: のって いた コマ %d・しらせの 出た コマ %d %s・ためた カード %d まい・ついた あと みつけた カード %s" % [where, _eg_r["n"], _eg_r["chip"], _eg_r["first"], held, Game.found_cards])
		if not lvl.finished or int(_eg_r["n"]) < 600:
			_fail("%s: つかない" % where)
			continue
		if int(_eg_r["chip"]) > 0:
			_fail("%s: なみに のって いる あいだに カードの しらせが 出た（%d コマ。はじめは %s）" % [where, _eg_r["chip"], _eg_r["first"]])
		if held < 2 or Game.found_cards.size() < held:
			_fail("%s: みつけた カードが たまらない か、ついても みつけた ことに ならない（ためた %d まい・みつけた %s）" % [where, held, Game.found_cards])
	Game.unload_level()
	await get_tree().process_frame


## タッチ：なみの しょくどうでは、のる たびに スティックの よこの ゴースト（発注の 16 番）。
## カルテ 2 の しょくどう → カルテ 3 の しょくどう（同じ あそびの 中。スティックは もう つかった こと：stick_used）。
##  1 はじまりから ゴーストが 出て いて、向きは よこ（みぎ）
##  2 ↑ だけ では 消えない（なみの 上で ↑ は きかない）。よこへ うごかすと 消えて、その 回は もう 出ない
##  3 つぎの 回（べつの 場面）では また 出る
func _check_eso_ghost() -> void:
	var where := "eso ghost"
	var first := true
	for c in [["ep02", 1], ["ep03", 1]]:
		var lvl := await _hp_start(c[0], c[1], true, true)
		var tc = Game.touch_controls
		if first:
			tc.stick_used = true   # ほかの 場所で もう スティックを つかった 子
			first = false
		var t := 0.0
		var on0 := 0
		var n0 := 0
		while t < 2.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			n0 += 1
			if tc.ghost_on and tc.ghost_dir == Vector2.RIGHT:
				on0 += 1
		# ↑ だけ：消えない
		await _hold(["move_up"], 0.4)
		await _sim_wait(0.2)
		var after_up: bool = tc.ghost_on
		# よこ：消える
		await _hold(["move_right"], 0.3)
		await _sim_wait(0.3)
		var after_side: bool = tc.ghost_on
		await _sim_wait(1.0)
		var later: bool = tc.ghost_on
		_info("%s %s: はじめの 2 秒 %d／%d コマ（よこ）・↑ の あと %s・よこの あと %s・1 秒 あと %s" % [where, c[0], on0, n0, after_up, after_side, later])
		if not tc.visible or on0 < n0 - 6:
			_fail("%s %s: のりはじめに スティックの よこの ゴーストが 出ない（%d／%d コマ。stick_used %s）" % [where, c[0], on0, n0, tc.stick_used])
		if not after_up:
			_fail("%s %s: ↑ を おした だけで ゴーストが 消えた（なみの 上で ↑ は きかない）" % [where, c[0]])
		if after_side or later:
			_fail("%s %s: よこへ うごかしても ゴーストが 消えない" % [where, c[0]])
	SaveData.set_setting("touch", "off")
	Game.unload_level()
	await get_tree().process_frame


# ---------------------------------------------------------------- 見なおし 4 の 21 番（い（胃）の はじめの 画面と ひだの 段）
func _check_stomach_first_pack() -> void:
	if _only_place == "" or _only_place == "stomach":
		await _check_stomach_first_view()
		await _check_stomach_fold_drive()
		await _check_stomach_germ_orbit()


## はじめの 3 びょう（何も 押さない）に、まとが 見える：2 話の い（胃）は かべの さいぼうと ピロリきん、3 話の い（胃）は かべの さいぼう。
## どれかが 画面で 56 px いじょう（描かれる 形の 高さ：view_box.gd は 見える メッシュの 頂点を うつす。前の はこの 8 つの かどでは
## かべの さいぼうが 1 わり 大きく 出た）・画面の 中に まるごと・HUD の 札（hud_rects()。はじめの ふきだしも 入る）に かからない・船に かからない、
## を 合わせて STOMACH_VIEW_SEC びょう いじょう。キーと タッチ（はじめの ふきだしが 上に 出る）の 両方。
## 前は いちばん 近い さいぼうが 33 m 先で 20 px、ピロリきんは 30 px か ミッションの 札の 下だった（blender/stage_stomach.py の START・WALLCELLS・PYLORI）。
## マーカーの 数と 名前（かべの さいぼう 3・ピロリきん 5）も 見る
const STOMACH_VIEW_PX := 56.0
const STOMACH_VIEW_SEC := 1.0
const ViewBox := preload("res://tests/view_box.gd")

func _check_stomach_first_view() -> void:
	var names: Array[String] = []
	var glb: PackedScene = load("res://assets/models/stages/stage_stomach.glb")
	var root := glb.instantiate()
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if String(n.name).begins_with("MK_friend_wallcell_") or String(n.name).begins_with("MK_enemy_pylori_"):
			names.append(String(n.name))
		stack.append_array(n.get_children())
	root.free()
	names.sort()
	var want_names := ["MK_enemy_pylori_1", "MK_enemy_pylori_2", "MK_enemy_pylori_3", "MK_enemy_pylori_4", "MK_enemy_pylori_5",
		"MK_friend_wallcell_1", "MK_friend_wallcell_2", "MK_friend_wallcell_3"]
	if names != want_names:
		_fail("stomach first view: マーカーが ちがう（%s）" % ", ".join(PackedStringArray(names)))
	# てびきを もう おえた セーブ（1 話の 口で むきを かえて すすんだ 子：2 話より あとの ふつうの ようす）でも 見る。まっさらな
	# セーブでは そうじゅうの てびきが ひだり上を ふさぐので、ピコの ふきだしは ほかへ 出る。てびきが 無いと ふきだしは ひだり上に 出て、
	# タッチの 画面で ピロリきんの 上はんぶんを 3 秒 ずっと かくした（まっさらな セーブだけ 見て いた しらべは 通った）。
	# いまは 場所の "first_look" が まとを「見て ほしい もの」に して、ふきだしと カードの しらせを よけさせる（level.gd の _first_look_rect）
	var cases: Array = []
	for want in [["ep02", 2, ["wallcell", "pylori"]], ["ep03", 2, ["wallcell"]]]:
		for touch in ["off", "on"]:
			for seen in [false, true]:
				cases.append([want, touch, seen])
	for cs in cases:
		var want: Array = cs[0]
		var touch: String = cs[1]
		var seen: bool = cs[2]
		SaveData.reset()
		SaveData.set_setting("volume", 0.0)
		SaveData.set_setting("touch", touch)
		SaveData.data["steer_guide_seen"] = seen
		seed(1)
		Game.start_episode(want[0], "scene", want[1])
		var lvl: Level = Game.level
		while not lvl.started:
			await get_tree().physics_frame
		var where := "stomach first view %s:%d %s%s" % [want[0], want[1], "タッチ" if touch == "on" else "キー", "・てびき ずみ" if seen else ""]
		var sec := {}
		var best := {}
		var why := {}
		var top := {}       # 札と 船の そとで いちばん 大きかった px（56 に とどかなくても。落ちた ときに どれだけ 足りないかを 言う）
		for k in want[2]:
			sec[k] = 0.0
			best[k] = 0.0
			why[k] = ""
			top[k] = 0.0
		var t := 0.0
		while t < 3.0:
			await get_tree().physics_frame
			var dt := get_physics_process_delta_time()
			t += dt
			var got := {}
			for it in ViewBox.targets(lvl, want[2]):
				var k: String = it["kind"]
				if it["clear"]:
					top[k] = maxf(top[k], it["px"])
				if it["clear"] and it["px"] >= STOMACH_VIEW_PX:
					got[k] = true
					best[k] = maxf(best[k], it["px"])
				elif it["px"] > best[k] and it["px"] >= STOMACH_VIEW_PX:
					why[k] = "%.0f px は %s" % [it["px"], ("札 " + ",".join(PackedStringArray(it["hud"]))) if not it["hud"].is_empty() else ("船の 上" if it["ship"] else "画面の そと")]
			for k in got:
				sec[k] += dt
		var parts: Array[String] = []
		for k in want[2]:
			parts.append("%s %.2f びょう（いちばん 大きい %.0f px）" % [k, sec[k], best[k]])
		_info("%s: はじめの 3 びょうで %d px いじょう 見えた：%s" % [where, int(STOMACH_VIEW_PX), "、".join(PackedStringArray(parts))])
		for k in want[2]:
			if sec[k] < STOMACH_VIEW_SEC:
				_fail("%s: はじめの 3 びょうで %s が %d px いじょう・札と 船の そとに 見えたのは %.2f びょう（%.1f びょう いる。札と 船の そとで いちばん 大きくて %.0f px）%s" % [where, k, int(STOMACH_VIEW_PX), sec[k], STOMACH_VIEW_SEC, top[k], ("：" + why[k]) if why[k] != "" else ""])
		Game.unload_level()
		await get_tree().process_frame
	SaveData.set_setting("touch", "off")


## ゆかの ひだ（段）を ↑ で まっすぐ こえる：ひだごとに いけ・かべの さいぼう・かべから はなれた 道を 3 本まで、行きと 帰り。
## ゆかを 見うしなわない（_no_floor_time が 0.25 びょう まで）・チェックポイントへ もどされない（1 コマで 1.5 m より とばない）・
## はさまらない・はやさが SPEED の 8 わり より おちない（はじめの 0.6 びょうは 見ない）・ゆかの かたむき normal.y 0.35 より 急な 所が ない。
## ひだの 位置は blender/stage_stomach.py の FOLD_Y（Blender の y。Godot の z は −y）
const STOMACH_FOLD_Y := [-22.5, -14.5, -5.5, 4.0, 14.0, 25.0]
const STOMACH_POOLS := [Vector3(-9.0, -15.0, 7.0), Vector3(6.5, 23.5, 5.0), Vector3(16.5, -6.0, 6.0)]   # x, y, r（Blender）
const STOMACH_FOLD_END := 29.0
const STOMACH_FOLD_RISE := 0.4   # 道が ひだを ほんとうに こえた（FOLD_H 1.3 の 山。かべぎわでは 低く 0.5 m くらい。平らな 所を 走っても 通る しらべに しない）
const STOMACH_CELLS := [Vector2(1.4, -16.35), Vector2(-24.5, 13.0), Vector2(4.0, 31.5)]

func _check_stomach_fold_drive() -> void:
	_fr_clean_start("stomach")
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var where := "stomach fold drive"
	for e in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(e):
			e.queue_free()
	var p = lvl.player
	p.invulnerable = 9999.0
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	var floor_at := func(x: float, z: float) -> Dictionary:
		return space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 30.0, z), Vector3(x, -10.0, z), 1))
	var stuck0: int = p._stuck_count
	var stuck_max: int = stuck0
	var runs := 0
	var worst_speed := 99.0
	var worst_nf := 0.0
	var worst_ny := 1.0
	var worst_rise := 99.0
	for fy in STOMACH_FOLD_Y:
		var y_end: float = minf(fy + 7.0, STOMACH_FOLD_END)   # いちばん おくの ひだは おくの かべの 手前まで（山は fy + 3.1 より 手前）
		var lanes: Array = []
		var x := -16.0
		while x <= 20.0:
			var ok := true
			var y: float = fy - 5.0
			while y <= y_end and ok:
				if pow(absf(x / 30.0), 2.4) + pow(absf(y / 38.0), 2.4) > 0.55:
					ok = false
				for pc in STOMACH_POOLS:
					if Vector2(x - pc.x, y - pc.y).length() < pc.z + 2.5:
						ok = false
				for c in STOMACH_CELLS:
					if Vector2(x - c.x, y - c.y).length() < 4.0:
						ok = false
				y += 0.5
			if ok:
				lanes.append(x)
			x += 2.0
		if lanes.is_empty():
			_fail("%s: ひだ y=%.1f を こえる 道が ない（この テストが 何も 見て いない）" % [where, fy])
			continue
		var pick: Array = [lanes[0]]
		if lanes.size() > 2:
			pick.append(lanes[lanes.size() / 2])
		if lanes.size() > 1:
			pick.append(lanes[-1])
		for lx in pick:
			for dirn in [1.0, -1.0]:
				var y0: float = fy - 5.0 if dirn > 0.0 else y_end
				var y1: float = y_end if dirn > 0.0 else fy - 5.0
				var h0: Dictionary = floor_at.call(lx, -y0)
				if h0.is_empty():
					_fail("%s: x=%.0f y=%.1f に ゆかが ない" % [where, lx, y0])
					continue
				var d := Vector3(0.0, 0.0, -dirn)
				p.global_position = (h0["position"] as Vector3) + Vector3.UP * 1.2
				p.velocity = Vector3.ZERO
				p.heading = d
				p.hearts = p.MAX_HEARTS
				lvl.camera.snap_to_target()
				await _sim_wait(0.3)
				p.global_position = (h0["position"] as Vector3) + Vector3.UP * 1.2
				p.velocity = Vector3.ZERO
				p.heading = d
				Input.action_press("move_up")
				var t := 0.0
				var last: Vector3 = p.global_position
				var min_v := 99.0
				var max_nf := 0.0
				var min_ny := 1.0
				var jumped := 0.0
				var crossed := false
				var hy0 := 99.0
				var hy1 := -99.0
				while t < 4.0:
					await get_tree().physics_frame
					t += get_physics_process_delta_time()
					var pos: Vector3 = p.global_position
					var step := Vector2(pos.x - last.x, pos.z - last.z).length()
					if step > 1.5:
						jumped = step
					last = pos
					max_nf = maxf(max_nf, p._no_floor_time)
					stuck_max = maxi(stuck_max, p._stuck_count)
					if t > 0.6 and not crossed:
						min_v = minf(min_v, Vector3(p.velocity.x, 0.0, p.velocity.z).dot(d))
					var hh: Dictionary = floor_at.call(pos.x, pos.z)
					if not hh.is_empty():
						min_ny = minf(min_ny, (hh["normal"] as Vector3).y)
						hy0 = minf(hy0, (hh["position"] as Vector3).y)
						hy1 = maxf(hy1, (hh["position"] as Vector3).y)
					if (-pos.z - y1) * dirn > 0.0:
						crossed = true
						break
				Input.action_release("move_up")
				runs += 1
				worst_speed = minf(worst_speed, min_v)
				worst_nf = maxf(worst_nf, max_nf)
				worst_ny = minf(worst_ny, min_ny)
				worst_rise = minf(worst_rise, hy1 - hy0)
				var got := "%s y=%.1f x=%.0f %s: %.2f びょう、いちばん おそい %.1f m/s、ゆか なし %.2f びょう、かたむき normal.y %.2f、ゆかの 高さの 差 %.2f m" % [where, fy, lx, "おくへ" if dirn > 0.0 else "てまえへ", t, min_v, max_nf, min_ny, hy1 - hy0]
				if not crossed or jumped > 0.0 or max_nf > 0.25 or min_v < p.SPEED * 0.8 or min_ny < 0.35:
					_fail("%s（こえない・もどされた %.1f m・ゆかを 見うしなった・おそく なった・急すぎる）" % [got, jumped])
				if hy1 - hy0 < STOMACH_FOLD_RISE:
					_fail("%s（ひだを こえて いない：ゆかの 高さの 差が %.1f m より 小さい）" % [got, STOMACH_FOLD_RISE])
	if stuck_max > stuck0:
		_fail("%s: はさまった（_stuck_count %d → %d）" % [where, stuck0, stuck_max])
	_info("%s: %d 本、いちばん おそい %.1f m/s（SPEED %.0f）、ゆか なし いちばん 長い %.2f びょう、いちばん 急な normal.y %.2f、ゆかの 高さの 差 いちばん 小さい %.2f m" % [where, runs, worst_speed, p.SPEED, worst_nf, worst_ny, worst_rise])
	Game.unload_level()
	await get_tree().process_frame


## ピロリきんが かべの さいぼうの まわりを まわる とき（2 話の い（胃）、何も 押さない 20 びょう、乱数 1）：
## さいぼうの 中を とおらない（体の まん中どうしの よこの きょり STOMACH_ORBIT_GAP m いじょう）・かべや 急な ひだ（normal.y 0.35 より 急な 面）に
## 0.6 m より 近よらない・ゆかに もぐらない（ゆかから 0.5 m いじょう 上）。いけの そばの さいぼうでは、ピロリきんは いけを よける 円
## （enemy.gd の POOL_CLEAR）に そって まがるので、さいぼうが その 円に 近いと 中を とおる（さいぼう 1 を (1.06, −15.74)・いけ 1 を
## (−8.5, −15) に おいた ときは 0.59 m、20 びょうの 15 ％ さいぼうと かさなった）
const STOMACH_ORBIT_GAP := 1.1

func _check_stomach_germ_orbit() -> void:
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "off")
	seed(1)
	Game.start_episode("ep02", "scene", 2)
	var lvl: Level = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var where := "stomach germ orbit"
	var p = lvl.player
	p.invulnerable = 9999.0
	p.control_enabled = false
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	var cells: Array = []
	for f in get_tree().get_nodes_in_group("friend"):
		if lvl.is_ancestor_of(f) and f.kind == "wallcell":
			cells.append(f)
	var st := {}
	var t := 0.0
	while t < 20.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		p.velocity = Vector3.ZERO
		if t < 1.0:
			continue
		for e in get_tree().get_nodes_in_group("enemy"):
			if not lvl.is_ancestor_of(e) or not e.alive or e.kind != "pylori":
				continue
			var n := String(e.name)
			var s: Dictionary = st.get(n, {"cell": 99.0, "steep": 0, "gap": 99.0})
			var pos: Vector3 = e.global_position
			for c in cells:
				s["cell"] = minf(s["cell"], Vector2(pos.x - c.global_position.x, pos.z - c.global_position.z).length())
			var hh := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 5.0, pos + Vector3.DOWN * 20.0, 1))
			if not hh.is_empty():
				s["gap"] = minf(s["gap"], pos.y - (hh["position"] as Vector3).y)
			for k in 8:
				var ang := k * TAU / 8.0
				var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos, pos + Vector3(cos(ang), 0.0, sin(ang)) * 0.6, 1))
				if not r.is_empty() and (r["normal"] as Vector3).y < 0.35:
					s["steep"] += 1
			st[n] = s
	if st.size() < 4:
		_fail("%s: まわる ピロリきんが %d ひき（この テストが 何も 見て いない）" % [where, st.size()])
	var worst := 99.0
	for n in st:
		var s: Dictionary = st[n]
		worst = minf(worst, s["cell"])
		if s["cell"] < STOMACH_ORBIT_GAP or s["steep"] > 0 or s["gap"] < 0.5:
			_fail("%s %s: かべの さいぼうの まん中まで %.2f m（%.1f m いる）・かべ／急な ひだ 0.6 m いない %d かい・ゆかから %.2f m" % [where, n, s["cell"], STOMACH_ORBIT_GAP, s["steep"], s["gap"]])
	_info("%s: %d ひき、かべの さいぼうの まん中まで いちばん 近くて %.2f m" % [where, st.size(), worst])
	Game.unload_level()
	await get_tree().process_frame


# ================================================================ しょくどうの ミニゲーム（part 2 後半：ついた ときの かぞえ・けっか・文・やさしい だん・はかった 子）
const SlowPilot := preload("res://tests/slow_pilot.gd")
const RouteLine := preload("res://src/ui/route_line.gd")

var _eb_t := 0.0
var _eb_cleared_at := -1.0
var _eb := {}


func _eb_on_cleared(_a, _b) -> void:
	_eb_cleared_at = _eb_t


func _eb_release() -> void:
	for a in ["move_up", "move_left", "move_right"]:
		Input.action_release(a)


const PILOT_THEN_M := 15.0   # "pilot>left"・"pilot>right"：つく 線の この m 手前から キー
## なみに のる 1 回（_eg_ride と 同じ 入力。くわえて "slowN" ＝ おそい 子：tests/slow_pilot.gd、乱数の たね N、
## "pilot>left"・"pilot>right" ＝ 自動操縦で 行って さいごだけ よこへ、"slow1>left" ＝ おそい 子で 行って さいごだけ よこへ）。
## opts：touch（タッチの 画面）、fresh（まっさらな セーブ：てびきが 出る。ふつうは てびき ずみ）、ease（やさしく する かず）、
##       keep（ついた あと 場面を のこす：lvl.cleared を Game から はずし、Game.testing を けして 本物の 長さで まつ。
##       _eb_cleared_at ＝ つぎの 画面へ すすむ しらせが 来た 秒）、limit（秒）
func _eb_ride(ep_id: String, scene: int, mode: String, sets: Dictionary, each: Callable, opts := {}) -> Node:
	seed(20261217)
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "on" if bool(opts.get("touch", false)) else "off")
	if not bool(opts.get("fresh", false)):
		SaveData.data["steer_guide_seen"] = true
	if int(opts.get("ease", 0)) > 0:
		SaveData.data["pass_ease"] = {"esophagus": int(opts["ease"])}
	var s2 := {"saliva": 0}
	s2.merge(sets, true)
	Game.test_overrides = s2
	Game.start_episode(ep_id, "scene", scene)
	Game.test_overrides = {}
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var keep := bool(opts.get("keep", false))
	_eb_cleared_at = -1.0
	_eb_t = 0.0
	if keep:
		if lvl.cleared.is_connected(Game._on_level_cleared):
			lvl.cleared.disconnect(Game._on_level_cleared)
		lvl.cleared.connect(_eb_on_cleared)
		Game.testing = false
	var slow: SlowPilot = SlowPilot.new(int(mode.substr(4).get_slice(">", 0))) if mode.begins_with("slow") else null
	var limit := float(opts.get("limit", 60.0))
	var end_t := -1.0
	while _eb_t < limit:
		if lvl.finished:
			if end_t < 0.0:
				end_t = _eb_t
				_eb_release()
				lvl.player.autopilot_target = Vector3.INF
			if not keep or _eb_cleared_at >= 0.0 or _eb_t - end_t > 6.0:
				break
		elif mode == "pilot":
			Autopilot.drive(lvl, get_tree())
		elif mode.begins_with("pilot>"):
			# 自動操縦で 行き、つく 線の PILOT_THEN_M m 手前から キーを おす（わを もった まま よこで つく 船）
			var pr = lvl.peristalsis
			if pr != null and float(pr._goal_prog) - lvl.path.progress_at(lvl.player.global_position) < PILOT_THEN_M:
				lvl.player.autopilot_target = Vector3.INF
				Input.action_press("move_" + mode.substr(6))
			else:
				Autopilot.drive(lvl, get_tree())
		elif slow != null:
			# "slow1>left"：おそい 子で 行き、つく 線の PILOT_THEN_M m 手前から キー（わ 1 本の まま よこで つく 船）
			var then := mode.find(">")
			var pr2 = lvl.peristalsis
			if then > 0 and pr2 != null and float(pr2._goal_prog) - lvl.path.progress_at(lvl.player.global_position) < PILOT_THEN_M:
				var key := mode.substr(then + 1)
				Input.action_release("move_right" if key == "left" else "move_left")
				Input.action_press("move_" + key)
			else:
				slow.step(lvl, get_physics_process_delta_time())
		elif mode == "left" or mode == "right":
			Input.action_press("move_" + mode)
		elif mode.begins_with("tap"):
			var per := float(mode.substr(3)) / 10.0
			var lft := int(_eb_t / per) % 2 == 0
			Input.action_release("move_right" if lft else "move_left")
			Input.action_press("move_left" if lft else "move_right")
		await get_tree().physics_frame
		_eb_t += get_physics_process_delta_time()
		if each.is_valid():
			each.call(lvl, _eb_t)
	_eb_release()
	if keep:
		Game.testing = true
	return lvl


## ついた あとの 毎コマ：かぞえ（HUD の 子 RideTally）の 字・四角・しるし・音・ほかの HUD との かさなりを 書きとめる
func _eb_tally_each(lvl, t: float) -> void:
	var e := _eb
	var peri = lvl.peristalsis
	if peri == null:
		return
	_eg_count_sounds(e)
	if not lvl.finished:
		e["ring_snd0"] = _eg_snd(e, "tally_ring")
		return
	if not e.has("t0"):
		e["t0"] = t
	var dt: float = t - float(e["t0"])
	var hud = Game.hud
	# あそぶ 場面（おいわいが 出る）：ついた コマに みつかる 場所の カードの しらせは 1 コマも 見せない（前は 札が 船を
	# まつ あいだ 0.2〜1 秒 だけ よみだしの 下に 出て 消えた。カードは つぎの「みつけた ものしりカード」で 見る）
	if not lvl.is_pass():
		var chip0 = hud.card_chip()
		if chip0 != null and is_instance_valid(chip0) and not chip0.is_queued_for_deletion() and chip0.is_visible_in_tree():
			_eg_bad(e, "ついて %.2f 秒：カードの しらせが 出て いる（こさ %.2f）" % [dt, chip0.modulate.a])
	var node := hud.get_node_or_null("RideTally") as Control
	if node == null or not node.is_visible_in_tree():
		if dt < 3.4:
			_eg_bad(e, "ついて %.2f 秒：かぞえ（RideTally）が 出て いない" % dt)
		return
	e["frames"] = int(e.get("frames", 0)) + 1
	var rects: Dictionary = hud.hud_rects()
	if not rects.has("tally"):
		_eg_bad(e, "hud_rects() に かぞえ（tally）が ない")
		return
	var tr: Rect2 = rects["tally"]
	if not e.has("rect"):
		e["rect"] = tr
	elif (e["rect"] as Rect2) != tr:
		_eg_bad(e, "かぞえの 四角が うごいた（%s → %s）" % [e["rect"], tr])
	# 描いた 箱（ふくらみが おちついた あと）が 四角と 同じ
	if dt > Peristalsis.TALLY_POP_SEC + 0.05 and not tr.grow(1.0).encloses(node.get_global_rect()):
		_eg_bad(e, "かぞえの 描いた 箱 %s が hud_rects の 四角 %s の 外" % [node.get_global_rect(), tr])
	# ほかの HUD（題・ミッション・やったね！・よみだし・ふきだし・ハート・タッチの ボタン・ふだ・ほし）と 船に かからない
	for k in rects:
		if k != "tally" and tr.intersects(rects[k]):
			_eg_bad(e, "かぞえ %s が %s %s に かかる" % [tr, k, rects[k]])
	var ship: Rect2 = hud.ship_rect()
	if ship.has_area() and tr.intersects(ship):
		_eg_bad(e, "かぞえ %s が 船 %s に かかる" % [tr, ship])
	# 字：「とった 点 / ぜんぶ」。かずは へらない・TALLY_COUNT_SEC で のぼりきる
	var lab := node.find_child("Count", true, false) as Label
	var m := RegEx.create_from_string("^(\\d+) / (\\d+)$").search(String(lab.text).replace(T.WJ, "")) if lab != null else null
	if m == null:
		_eg_bad(e, "かぞえの 字が「%s」（「かず / ぜんぶ」の はず）" % (lab.text if lab != null else "なし"))
		return
	var n := int(m.get_string(1))
	if int(m.get_string(2)) != peri.points_max:
		_eg_bad(e, "かぞえの ぜんぶ %s ≠ コースの いちばん 多い 点 %d" % [m.get_string(2), peri.points_max])
	if n < int(e.get("n", 0)):
		_eg_bad(e, "かぞえの かずが へった（%d → %d）" % [e.get("n", 0), n])
	if not e.has("n_first"):
		e["n_first"] = n
	e["n"] = n
	if dt < Peristalsis.TALLY_COUNT_SEC * 0.5:
		e["n_half"] = n
	if n == peri.points and not e.has("full_at"):
		e["full_at"] = dt
	# しるし：描く もの（tally_parts）の ともった かず。ともった コマに 音 tally_ring
	var lit := 0
	var parts: Array = peri.tally_parts()
	for pt in parts:
		if bool(pt["won"]):
			lit += 1
		e["k_max"] = maxf(float(e.get("k_max", 1.0)), float(pt["k"]))
	e["parts"] = parts.size()
	var ring_snd: int = _eg_snd(e, "tally_ring") - int(e.get("ring_snd0", 0))
	if lit != int(e.get("lit", 0)):
		(e["lit_at"] as Array).append(dt)
		if ring_snd != lit:
			_eg_bad(e, "しるし %d つめが ともった コマに 音 tally_ring が 鳴らない（%d 回）" % [lit, ring_snd])
	e["lit"] = lit
	e["ring_snd"] = ring_snd
	if lit > 0 and n < peri.points:
		_eg_bad(e, "かずが のぼりきる 前（%d／%d）に しるしが ともった" % [n, peri.points])
	# ピコの ひとこと（ついて 1 秒の ころ）
	if dt > 0.9 and not e.has("pico"):
		e["pico"] = String(hud._msg_label.text).replace(T.WJ, "") if hud._msg_panel.visible else ""
		e["pico_lines"] = hud.msg_lines(String(e["pico"]))
		e["pico_live"] = hud.msg_live_lines()   # 出て いる ふきだしの 行の かず
		e["pico_w"] = hud.msg_rect().size.x
		e["banner"] = rects.has("clear")
		e["missions"] = rects.has("missions")


## ついた ときの かぞえ（設計 7 章・発注の 11 番）。あそぶ 場面（2 話）と とおりみち（3 話）、バリア 2・1・0 まい、タッチ あり なし、
## まっさらな セーブ（てびきが 出る）と てびき ずみ。
##  1 ついた コマから 題の 下の まんなかに かぞえ（HUD の 子 RideTally）。四角は うごかず、hud_rects() の "tally" に 入り、
##    題・ミッション・「やったね！」・よみだし・ふきだし・ハート・タッチの ボタン・船に かからない
##  2 かずは 0 の ほうから TALLY_COUNT_SEC（0.8 秒）で「とった 点 / ぜんぶ」まで のぼる（へらない）
##  3 のぼりきって から バリアの しるしが 1 つずつ ともり（TALLY_RING_AT から TALLY_RING_GAP 秒おき）、ともった コマに 音 tally_ring。
##    とって いない しるしは 灰色で のこる（しるしは いつも 2 つ）
##  4 場面は RESULT_HOLD（3.6 秒）のこる（とおりみちも・バリア 0 まいも）。かぞえは その 1 秒 いじょう 前に おわる
##  5 ピコの ひとこと：場面の clear_say ＋「ねんえきの バリア Nまい！」／ 0 まいは「つぶを もっと あつめると バリアに なるよ。」。2 行まで
##  6 あそぶ 場面は「やったね！」も 出る（かぞえを よけて）。とおりみちは 出ない
func _check_eso_tally() -> void:
	var cases := [
		["ep02", 1, "pilot", {"fresh": true}, 2, true],
		["ep03", 1, "pilot", {"touch": true}, 2, false],
		["ep03", 1, "slow1", {}, 1, false],
		["ep02", 1, "none", {"touch": true}, 0, true],
	]
	for c in cases:
		var where := "eso tally %s:%d %s %s" % [c[0], c[1], c[2], c[3]]
		_eb = {"bad": [], "lit_at": []}
		var opts: Dictionary = (c[3] as Dictionary).duplicate()
		opts["keep"] = true
		var lvl = await _eb_ride(c[0], c[1], c[2], {}, _eb_tally_each, opts)
		var e := _eb
		var peri = lvl.peristalsis
		for b in e["bad"]:
			_fail("%s: %s" % [where, b])
		var hold: float = _eb_cleared_at - float(e.get("t0", 0.0))
		_info("%s: 点 %d／%d・バリア %d まい・かぞえ %s（はじめ %s・半分の ころ %s・のぼりきり %s 秒）・しるし %s つ ともる %s 秒・音 %s 回・はずみ %.2f 倍・場面 %.2f 秒・ピコ「%s」（%s 行）・やったね %s" % [where,
			peri.points, peri.points_max, peri.barriers, e.get("rect"), e.get("n_first"), e.get("n_half"), e.get("full_at"), e.get("lit"), e["lit_at"], e.get("ring_snd"), e.get("k_max", 1.0), hold, e.get("pico", ""), e.get("pico_lines"), e.get("banner")])
		if not lvl.finished or int(e.get("frames", 0)) < 150:
			_fail("%s: つかない か、かぞえが 出て いた コマが %d（3 秒 ぶん いじょう）" % [where, e.get("frames", 0)])
			continue
		if peri.barriers != int(c[4]):
			_fail("%s: バリア %d まい（この しらべは %d まいの ばあい）" % [where, peri.barriers, c[4]])
		# 1 ところ：題の すぐ 下・まんなか・画面の 中
		if not e.has("rect"):
			_fail("%s: かぞえの 四角が 1 回も とれなかった" % where)
			continue
		var tr: Rect2 = e["rect"]
		var title: Rect2 = Game.hud.hud_rects()["title"]
		var view: Vector2 = Game.hud.get_viewport().get_visible_rect().size
		if absf(tr.get_center().x - view.x * 0.5) > 2.0 or tr.position.y < title.end.y or tr.position.y > title.end.y + 24.0 or tr.size.y < 48.0 or tr.size.x < 240.0:
			_fail("%s: かぞえ %s が 題 %s の すぐ 下の まんなかに ない／小さい（高さ 48・はば 240 px いじょう）" % [where, tr, title])
		# 2 かず
		if int(e.get("n", -1)) != peri.points or not e.has("full_at") or float(e["full_at"]) > Peristalsis.TALLY_COUNT_SEC + 0.05:
			_fail("%s: かぞえが %s で とまる／のぼりきるのが %s 秒（%d 点・%.1f 秒まで）" % [where, e.get("n"), e.get("full_at"), peri.points, Peristalsis.TALLY_COUNT_SEC])
		if peri.points >= 10 and (int(e.get("n_first", 99)) * 4 > peri.points or int(e.get("n_half", 0)) >= peri.points or float(e.get("full_at", 0.0)) < Peristalsis.TALLY_COUNT_SEC * 0.6):
			_fail("%s: かぞえが のぼらない（はじめ %s・半分の ころ %s・のぼりきり %s 秒。%d 点）" % [where, e.get("n_first"), e.get("n_half"), e.get("full_at"), peri.points])
		# 3 しるし
		var lit_at: Array = e["lit_at"]
		if int(e.get("parts", 0)) != 2 or int(e.get("lit", -1)) != peri.barriers or int(e.get("ring_snd", -1)) != peri.barriers or lit_at.size() != peri.barriers:
			_fail("%s: しるし %s つの うち %s つ ともる・音 %s 回（2 つの うち %d つ・%d 回）" % [where, e.get("parts"), e.get("lit"), e.get("ring_snd"), peri.barriers, peri.barriers])
		for i in lit_at.size():
			var want: float = Peristalsis.TALLY_RING_AT + Peristalsis.TALLY_RING_GAP * i
			if absf(float(lit_at[i]) - want) > 0.06:
				_fail("%s: しるし %d つめが %.2f 秒で ともる（%.1f 秒）" % [where, i + 1, lit_at[i], want])
		if peri.barriers > 0 and float(e.get("k_max", 1.0)) < 1.2:
			_fail("%s: ともった しるしが はずまない（%.2f 倍）" % [where, e.get("k_max", 1.0)])
		# 4 場面の 長さ
		if _eb_cleared_at < 0.0 or absf(hold - Level.RESULT_HOLD) > 0.1 or absf(lvl.clear_hold(false) - 3.6) > 0.001:
			_fail("%s: ついて から つぎの 画面まで %.2f 秒（%.1f 秒）" % [where, hold, 3.6])
		var done_at: float = maxf(float(e.get("full_at", 9.0)), float(lit_at[-1]) if not lit_at.is_empty() else 0.0) + Peristalsis.TALLY_POP_SEC
		if done_at > hold - 1.0 or not peri.tally_done():
			_fail("%s: かぞえが おわるのが %.2f 秒（場面は %.2f 秒：1 秒 いじょう 前に おわる）" % [where, done_at, hold])
		# 5 ピコの ひとこと
		var say_want: String = String(lvl.stage.get("clear_say", "")) + (("\n" + Peristalsis.BARRIER_SAY % peri.barriers) if peri.barriers > 0 else (" " + Peristalsis.NO_BARRIER_SAY))
		if String(e.get("pico", "")) != say_want or int(e.get("pico_lines", 9)) > 2:
			_fail("%s: ピコの ひとことが「%s」（%s 行）。「%s」・2 行まで" % [where, e.get("pico", ""), e.get("pico_lines"), say_want])
		for prb in EpisodeDB.text_problems(say_want):
			_fail("%s: 文「%s」: %s" % [where, say_want, prb])
		# バリアの 文は 2 行めに まるごと（キーの はばでも タッチの はばでも）：前は キーの はばで「…ついた！ ねんえきの バリア／1まい！」と
		# かずだけが 2 行めに のこった。出て いる ふきだしが 2 行・バリアの 文 だけで 1 行に 入る・ふきだしの はばは 長い ほうの 行まで
		if peri.barriers > 0:
			var b_say: String = Peristalsis.BARRIER_SAY % peri.barriers
			if not String(e.get("pico", "")).ends_with("\n" + b_say) or int(e.get("pico_live", 0)) != 2 or Game.hud.msg_lines(b_say) != 1 or Game.hud.msg_lines(String(lvl.stage.get("clear_say", ""))) != 1:
				_fail("%s: バリアの 文が 2 行めに まるごと 出て いない（出て いる ふきだし %s 行・「%s」）" % [where, e.get("pico_live"), e.get("pico", "")])
			if float(e.get("pico_w", 9999.0)) > 700.0:
				_fail("%s: 2 行の ふきだしの はばが %.0f px（長い ほうの 行に 合わせる：700 まで）" % [where, e.get("pico_w", 0.0)])
		# 6 やったね！
		if bool(e.get("banner", false)) != bool(c[5]):
			_fail("%s: 「やったね！」の 札が %s（あそぶ 場面は 出る・とおりみちは 出ない）" % [where, "出た" if e.get("banner", false) else "出ない"])
		Game.unload_level()
		await get_tree().process_frame


## みちの ちずの スタンプの 段（しょくどう）：しるしの つぎに バリアの しるし（tier − 1 こ）、ことば、つぶの しるしと いちばん よい 点。
## 描く もの（メタ "n"・ラベルの 字）を 読む。ふだは ならびの 箱の 中（tag_problems が かさなりを 見る）
func _hop_stamp_row_ok(scr, tag: String, tier: int, kind: String, value: int) -> void:
	var ln = scr.line
	if ln == null or ln.stamp_box == null:
		_fail("reward pages: %s: ならびに スタンプの ふだが ない" % tag)
		return
	var box: Control = ln.stamp_box
	if kind != "wave":
		if ln.stamp_icons != null or ln.stamp_num != null:
			_fail("reward pages: %s: 口の スタンプに バリアの しるし・点が ついた" % tag)
		return
	var icons: Control = ln.stamp_icons
	var n_icons := int(icons.get_meta("n", 0)) if icons != null and icons.is_visible_in_tree() else 0
	if n_icons != tier - 1:
		_fail("reward pages: %s: バリアの しるしが %d こ（tier %d：%d こ）" % [tag, n_icons, tier, tier - 1])
	if icons != null and (icons.size.x < RouteLine.STAMP_ICON * n_icons - 0.5 or icons.size.y < RouteLine.STAMP_ICON - 0.5):
		_fail("reward pages: %s: バリアの しるしの 箱 %s が 小さい（1 つ %.0f px）" % [tag, icons.size, RouteLine.STAMP_ICON])
	var num: Label = ln.stamp_num
	if num == null or not num.is_visible_in_tree() or String(num.text) != str(value):
		_fail("reward pages: %s: いちばん よい 点が「%s」（%d）" % [tag, num.text if num != null else "なし", value])
	var inner := Rect2(ln.get_global_rect())
	for c in [icons, num, box.find_child("StampBead", true, false)]:
		if c != null and not inner.encloses((c as Control).get_global_rect()):
			_fail("reward pages: %s: スタンプの ふだの 中の %s が ならびの 外（%s）" % [tag, (c as Control).name, (c as Control).get_global_rect()])
	# ふだの 高さは ことばの 字（20 px の 字で 31 px。しるしを 足す 前と 同じ）で きまる：しるし・点が ふだを 高く しない
	if box.size.y > RouteLine.STAMP_ROW_H + 1.5:
		_fail("reward pages: %s: スタンプの ふだの 高さ %.0f px（段は %.0f px。しるしを 足す 前は 31 px）" % [tag, box.size.y, RouteLine.STAMP_ROW_H])


## けっか（設計 7 章・発注の 12 番）。
##  1 result()：kind "wave"、tier ＝ とった バリア ＋ 1、value ＝ 点（バリア 2・1・0 まいの 走りで）。SaveData に のこる いちばん よい
##    けっかも 同じ。よみだしは けっかの ことばに なる
##  2 ことば：「バリア 2まい」「バリア 1まい」「とうちゃく」（文の きまりを まもる）
##  3 みちの ちずの スタンプの 段：バリアの しるしと いちばん よい 点。あとから ひくい けっかで 来ても、いちばん よい 点を 出す
func _check_eso_result() -> void:
	var where := "eso result"
	var words: Array = EpisodeDB.RESULT_WORDS["wave"]
	if words != ["とうちゃく", "バリア 1まい", "バリア 2まい"]:
		_fail("%s: けっかの ことばが %s（とうちゃく・バリア 1まい・バリア 2まい）" % [where, words])
	for w in words:
		for prb in EpisodeDB.text_problems(w):
			_fail("%s: ことば「%s」: %s" % [where, w, prb])
	for c in [["pilot", 2], ["slow1", 1], ["none", 0]]:
		_eb = {}
		var lvl = await _eb_ride("ep03", 1, c[0], {}, Callable(), {})
		var peri = lvl.peristalsis
		var r: Dictionary = lvl.pass_result
		for k in 3:
			await get_tree().physics_frame
		var shown: String = String(peri.readout_text())
		_info("%s %s: けっか %s・点 %d・バリア %d まい・よみだし「%s」" % [where, c[0], r, peri.points, peri.barriers, shown])
		if peri.barriers != int(c[1]):
			_fail("%s %s: バリア %d まい（この しらべは %d まいの ばあい）" % [where, c[0], peri.barriers, c[1]])
		if r.get("kind", "") != "wave" or int(r.get("tier", 0)) != peri.barriers + 1 or int(r.get("value", -1)) != peri.points:
			_fail("%s %s: けっか %s（tier ＝ バリア %d ＋ 1・value ＝ 点 %d）" % [where, c[0], r, peri.barriers, peri.points])
		if EpisodeDB.result_word(r) != words[peri.barriers] or shown != words[peri.barriers]:
			_fail("%s %s: けっかの ことば「%s」・よみだし「%s」（「%s」）" % [where, c[0], EpisodeDB.result_word(r), shown, words[peri.barriers]])
		Game.unload_level()
		await get_tree().process_frame
	# 3 みちの ちず：いちばん よい けっか（バリア 2 まい・82 点）の あとに ひくい けっか（0 まい・20 点）で 来た とき
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	var e3 := EpisodeDB.get_episode("ep03")
	for tier in [1, 2, 3]:
		SaveData.reset()
		SaveData.data["steer_guide_seen"] = true
		SaveData.record_pass("ep03", 1, {"kind": "wave", "tier": 3, "value": 82})
		var now_v: int = [20, 45, 84][tier - 1]
		var rec := SaveData.record_pass("ep03", 1, {"kind": "wave", "tier": tier, "value": now_v})
		Game.last_pass = {"scene": 1, "result": {"kind": "wave", "tier": tier, "value": now_v}, "new": rec["new"], "better": rec["better"]}
		var h = HopScreen.new()
		h.setup(e3, 1, EpisodeDB.next_scene(e3, 1, false))
		Game._set_screen(h)
		await get_tree().process_frame
		h.freeze_at(1.0)
		for k in 3:
			await get_tree().process_frame
		var ln = h.line
		var word: String = String(ln.stamp_word.text).replace(T.WJ, "") if ln.stamp_word != null else ""
		var best: String = String(ln.stamp_num.text) if ln.stamp_num != null else ""
		var want_best := maxi(82, now_v)
		_info("%s hop tier %d: ことば「%s」・しるし %s こ・いちばん よい 点「%s」・%s" % [where, tier, word, ln.stamp_icons.get_meta("n", 0) if ln.stamp_icons != null else 0, best, h.tag_problems()])
		# スタンプの 段：バリアの しるしは いまの けっかの tier − 1 こ、点は のこって いる いちばん（いまが ひくくても）
		_hop_stamp_row_ok(h, "%s hop tier %d" % [where, tier], tier, "wave", want_best)
		if word != EpisodeDB.RESULT_WORDS["wave"][tier - 1] or bool(rec["better"]) != (now_v > 82) or best != str(want_best) or h.tag_problems() != "" or not h.fits():
			_fail("%s hop tier %d: ことば「%s」・いちばん よい 点「%s」（%d）・前より よい %s・%s・%s" % [where, tier, word, best, want_best, rec["better"], h.tag_problems(), h.overflow()])
	Game.last_pass = {}
	SaveData.reset()


## 文（設計 8 章・発注の 13 番）。なみの ある 場所（"waves"）の 文は「つぶを あつめる」：よける では ない。
##  1 場所の intro・ミッション・ヒント、2 話の 場面の 上書き、3 話の to、2 だんめの twist が 設計の 文と 同じ
##  2 どの 話の なみの 場面も、ミッションの 文に「つぶ」が あり「よけ」が ない
##  3 なみの 場面の HUD の 文（intro・ミッション・ヒント・クリアの ひとこと）は、い（胃）での つかいみちを 言わない
##    （「いえき」「まもる」が ない。バリアは とった ものの 名前 だけ）
func _check_eso_texts() -> void:
	var where := "eso texts"
	var eso := StageDB.get_stage("esophagus")
	var want := {
		"intro": "ひかる つぶを あつめよう！",
		"mission": "つぶを あつめて い（胃）へ いこう",
		"hint": "← → キーで つぶの ほうへ うごこう。",
		"hint_touch": "まるを よこに ひいて つぶを とろう。",
		"ep02_intro": "ひかる つぶを あつめよう！ かたまりは よけてね。",
		"twist2": "のみこんだ あわが ならんで くるよ。すきまを とおろう。",
	}
	var got := {
		"intro": String(eso.get("intro", "")),
		"mission": String((eso["missions"] as Array)[0]["text"]),
		"hint": String((eso["hints"] as Array)[0].get("text", "")),
		"hint_touch": String((eso["hints"] as Array)[0].get("text_touch", "")),
		"twist2": String(StageDB.ladder_row(eso, 2).get("twist", "")),
	}
	var n := 0
	for id in EpisodeDB.ids():
		var ep := EpisodeDB.get_episode(id)
		for i in EpisodeDB.scene_count(id):
			var place: String = ep["scenes"][i]["place"]
			if not StageDB.get_stage(place).has("waves"):
				continue
			n += 1
			SaveData.reset()
			var st: Dictionary = EpisodeDB.scene_stage(ep, i)
			var tag := "%s %s:%d" % [where, id, i]
			var texts: Array = [String(st.get("intro", "")), String(st.get("clear_say", ""))]
			var missions: Array = st.get("missions", [])
			if missions.is_empty():
				_fail("%s: ミッションが ない" % tag)
			for ms in missions:
				var mt := String(ms.get("text", ""))
				texts.append(mt)
				if not mt.contains("つぶ") or mt.contains("よけ"):
					_fail("%s: ミッションの 文「%s」に「つぶ」が ない／「よけ」が ある" % [tag, mt])
				if mt != want["mission"]:
					_fail("%s: ミッションの 文「%s」（「%s」）" % [tag, mt, want["mission"]])
			for hn in st.get("hints", []):
				texts.append(String(hn.get("text", "")))
				texts.append(String(hn.get("text_touch", "")))
			for b in [1, 2]:
				texts.append(Peristalsis.BARRIER_SAY % b)
			texts.append(Peristalsis.NO_BARRIER_SAY)
			for tx in texts:
				if tx == "":
					continue
				for prb in EpisodeDB.text_problems(tx):
					_fail("%s: 文「%s」: %s" % [tag, tx, prb])
				for word in ["いえき", "まも", "い（胃）で", "せまい ところ"]:
					if tx.contains(word):
						_fail("%s: 文「%s」に「%s」（しょくどうの 文は い（胃）での つかいみち・せまい ところの かずを 言わない）" % [tag, tx, word])
			if id == "ep02":
				got["ep02_intro"] = String(st.get("intro", ""))
				var hs: Array = st.get("hints", [])
				if hs.is_empty() or String(hs[0].get("text", "")) != want["hint"] or String(hs[0].get("text_touch", "")) != want["hint_touch"] or String(hs[0].get("unless", "")) != "steered":
					_fail("%s: 2 話の ヒントが ちがう：%s" % [tag, hs])
			if id == "ep03" and EpisodeDB.hop_twist(ep, i) != want["twist2"]:
				_fail("%s: 3 話の みちの ちずで 言う 2 だんめの ひとことが「%s」" % [tag, EpisodeDB.hop_twist(ep, i)])
	for k in want:
		if String(got.get(k, "")) != String(want[k]):
			_fail("%s: %s が「%s」（「%s」）" % [where, k, got.get(k, ""), want[k]])
	if String((eso["hints"] as Array)[0].get("unless", "")) != "steered":
		_fail("%s: 場所の ヒントに unless steered が ない" % where)
	if n < 2:
		_fail("%s: なみの 場面が %d つ（2 話と 3 話の 2 つ いじょう）" % [where, n])
	_info("%s: なみの 場面 %d つ、どの ミッションも「%s」" % [where, n, want["mission"]])
	SaveData.reset()


var _eb_stats: BeadStats = null

## 毎コマ：つぶの はかり（BeadStats）と、点が へった コマ・音・つぶ 1 つずつの「とれた／のがした ときの 船との よこの きょり」
func _eb_ride_each(lvl, _t: float) -> void:
	var e := _eb
	var peri = lvl.peristalsis
	if peri == null or peri.beads == null:
		return
	if _eb_stats != null:
		_eb_stats.step(get_physics_process_delta_time(), lvl)
	_eg_count_sounds(e)
	if peri.points < int(e.get("pts", 0)):
		e["drops"] = int(e.get("drops", 0)) + 1
	e["pts"] = peri.points
	if lvl.player.hearts < int(e.get("hearts", lvl.player.hearts)) or lvl.damage_taken:
		e["hurt"] = true
	e["hearts"] = lvl.player.hearts
	if not e.has("dist"):
		return
	# つぶの state（0 まえ・1 とった・2 のがした）が かわった コマの、船との よこの きょり
	var pp: float = lvl.path.progress_at(lvl.player.global_position)
	var side: float = peri._side_of(lvl.player.global_position, pp)
	var seen: Dictionary = e["dist"]
	for i in peri.beads.items.size():
		var it: Dictionary = peri.beads.items[i]
		if int(it["state"]) != 0 and not seen.has(i):
			seen[i] = [absf(float(it["side"]) - side), int(it["state"]) == 1]


## 1 回 はしらせて 数を 返す：{done, t, points, max, marks, barriers, spills, falls, bumps, hurt, drops, snd, eased, reach, spill_n, stats}
func _eb_run(ep_id: String, scene: int, mode: String, sets: Dictionary, opts := {}) -> Dictionary:
	_eb = {}
	if opts.has("dist"):
		_eb["dist"] = {}
	_eb_stats = BeadStats.new() if bool(opts.get("stats", false)) else null
	var lvl = await _eb_ride(ep_id, scene, mode, sets, _eb_ride_each, opts)
	var peri = lvl.peristalsis
	var out := {"done": lvl.finished, "t": _eb_t, "points": peri.points, "max": peri.points_max, "marks": peri.marks.duplicate(), "barriers": peri.barriers,
		"spills": peri.spills, "falls": peri.falls, "bumps": peri.bumps, "hurt": bool(_eb.get("hurt", false)), "drops": int(_eb.get("drops", 0)),
		"snd": (_eb.get("snd", {}) as Dictionary).duplicate(), "eased": peri.eased, "reach": peri.beads.reach if peri.beads != null else 0.0, "spill_n": peri.spill_n,
		"dist": _eb.get("dist", {}), "stats": _eb_stats.summary() if _eb_stats != null else {}, "result": lvl.pass_result.duplicate(), "step": peri.step}
	_eb_stats = null
	return out


## やさしく した なみのり（設計 6 章・発注の 12 番）。やさしく なるのは 前と 同じ きまり（2 回 つづけて バリア 0 まい ＝ tier 1。
## SaveData の pass_ease：_check_save_pass）。やさしく した とき：
##  1 つぶに とどく きょりが EASE_REACH（ふだん 1.8 m）。その ときの 船との よこの きょりで はかる：1.86〜1.94 m の つぶは
##    やさしい ときだけ とれ、2.05 m より 遠い つぶは どちらも とれない
##  2 ぶつかっても こぼさない（点が へる コマが ない・音 bead_spill なし）。ふだんは 同じ コースで こぼす
##  3 コースは 同じ：2 話（1 だんめの まま）は つぶも じゃまものも ふだんと 同じ。3 話は 前の きまりの とおり 1 だんめの コースに
##    下がる（かたまりの 無い 場面なので やわらかい あわ）。からっぽに ならない（つぶ 40 こ いじょう・じゃまもの 2 つ いじょう）
##  4 むずかしく ならない：同じ 入力（なにも おさない・←・→・おそい 子）で、とれる バリアは へらない。コースが 同じ 2 話では 点も へらない
func _check_eso_easy() -> void:
	var where := "eso easy"
	# 1 とどく きょり：よこ 1.74〜2.04 m に ならべた つぶ（レーンの 0.62〜0.73 倍）と 2.2 m の つぶ。なにも おさない
	var course := [{"m": 40.0, "beads": [0.62, 0.64, 0.66, 0.68, 0.7, 0.72]}, {"m": 80.0, "beads": [-0.62, -0.64, -0.66, -0.68, -0.7, -0.72]},
		{"m": 120.0, "beads": [0.63, 0.65, 0.67, 0.69, 0.71, 0.73]}, {"m": 160.0, "beads": [-0.63, -0.65, -0.67, -0.69, -0.71, -0.73]},
		{"m": 200.0, "beads": [0.78, 0.78, 0.78, 0.78, 0.78]}, {"m": 240.0, "beads": [0, 0, 0, 0, 0]}, {"m": 275.0, "bubble": 0}, {"m": 300.0, "beads": [0, 0, 0, 0, 0]}]
	var res := {}
	for ease in [0, 1]:
		var r: Dictionary = await _eb_run("ep03", 1, "none", {"course": course, "lumps": 0}, {"ease": ease, "dist": true})
		res[ease] = r
		var reach: float = r["reach"]
		var band := 0
		var band_got := 0
		var wrong := []
		for idx in r["dist"]:
			var d: float = r["dist"][idx][0]
			var took: bool = r["dist"][idx][1]
			if d > 1.86 and d < 1.94:
				band += 1
				band_got += 1 if took else 0
			if (d < reach - 0.06 and not took) or (d > reach + 0.06 and took):
				wrong.append("%.2f m %s" % [d, "とれた" if took else "のがした"])
		_info("%s ease %d: やさしさ %d・とどく きょり %.2f m・こぼす 点 %d・1.86〜1.94 m の つぶ %d こ（とれた %d）・ぶつかった %d・こぼした %d 回・点が へった コマ %d・音 %s・点 %d" % [where, ease,
			r["eased"], reach, r["spill_n"], band, band_got, r["bumps"], r["spills"], r["drops"], r["snd"].get("bead_spill", 0), r["points"]])
		if not r["done"] or int(r["eased"]) != ease:
			_fail("%s ease %d: つかない か、場面の やさしさが %d" % [where, ease, r["eased"]])
			continue
		var want_reach: float = Peristalsis.EASE_REACH if ease > 0 else 1.8
		if absf(reach - want_reach) > 0.001 or Peristalsis.EASE_REACH < 1.95 or int(r["spill_n"]) != (0 if ease > 0 else Peristalsis.SPILL):
			_fail("%s ease %d: とどく きょり %.2f m（%.1f）・こぼす 点 %d（%d）" % [where, ease, reach, want_reach, r["spill_n"], 0 if ease > 0 else Peristalsis.SPILL])
		if not wrong.is_empty():
			_fail("%s ease %d: とどく きょり %.2f m と 合わない つぶ：%s" % [where, ease, reach, wrong])
		if band < 2 or band_got != (band if ease > 0 else 0):
			_fail("%s ease %d: よこ 1.86〜1.94 m の つぶ %d こ（2 こ いじょう）の うち %d こ とれた（やさしい ときは ぜんぶ・ふだんは 0）" % [where, ease, band, band_got])
		# 2 こぼさない
		if int(r["bumps"]) < 1:
			_fail("%s ease %d: まんなかの あわに ぶつからない（この しらべが 何も 見て いない）" % [where, ease])
		if ease > 0 and (int(r["spills"]) != 0 or int(r["drops"]) != 0 or int(r["snd"].get("bead_spill", 0)) != 0):
			_fail("%s: やさしく したのに こぼした（%d 回・点が へった コマ %d・音 bead_spill %d）" % [where, r["spills"], r["drops"], r["snd"].get("bead_spill", 0)])
		if ease == 0 and (int(r["spills"]) < 1 or int(r["snd"].get("bead_spill", 0)) < 1):
			_fail("%s: ふだんの なみのりで ぶつかっても こぼさない（%d 回）" % [where, r["spills"]])
	# 3 コースは 同じ
	var eso := StageDB.get_stage("esophagus")
	for id in ["ep02", "ep03"]:
		var ep := EpisodeDB.get_episode(id)
		SaveData.reset()
		var st0: Dictionary = EpisodeDB.scene_stage(ep, 1)
		SaveData.data["pass_ease"] = {"esophagus": 1}
		var st1: Dictionary = EpisodeDB.scene_stage(ep, 1)
		SaveData.reset()
		var b0: Array = Peristalsis.course_beads(st0, st0["rung"], Peristalsis.PATH_M)
		var b1: Array = Peristalsis.course_beads(st1, st1["rung"], Peristalsis.PATH_M)
		var o0: Array = Peristalsis.plan(st0, st0["rung"], Peristalsis.PATH_M)
		var o1: Array = Peristalsis.plan(st1, st1["rung"], Peristalsis.PATH_M)
		_info("%s %s: だん %d → %d、つぶ %d → %d、じゃまもの %d → %d、やさしさ %s → %s" % [where, id, st0["step"], st1["step"], b0.size(), b1.size(), o0.size(), o1.size(), st0.get("eased"), st1.get("eased")])
		if int(st0.get("eased", -1)) != 0 or int(st1.get("eased", -1)) != 1:
			_fail("%s %s: 場面の eased が %s → %s（0 → 1）" % [where, id, st0.get("eased"), st1.get("eased")])
		if b1.size() < 40 or o1.size() < 2 or not Peristalsis.course_problems(st1, st1["rung"]).is_empty():
			_fail("%s %s: やさしく した コースが からっぽ／きまりを やぶる（つぶ %d・じゃまもの %d・%s）" % [where, id, b1.size(), o1.size(), Peristalsis.course_problems(st1, st1["rung"])])
		if id == "ep02" and (str(b0) != str(b1) or str(o0) != str(o1) or int(st1["step"]) != 1):
			_fail("%s ep02: やさしく したら コースが かわった（つぶ %d → %d・じゃまもの %d → %d・だん %d）" % [where, b0.size(), b1.size(), o0.size(), o1.size(), st1["step"]])
		if id == "ep03":
			var st_step1: Dictionary = eso.duplicate(true)
			st_step1["lumps"] = 0
			var b_s1: Array = Peristalsis.course_beads(st_step1, StageDB.ladder_row(eso, 1), Peristalsis.PATH_M)
			if int(st1["step"]) != 1 or str(b1) != str(b_s1):
				_fail("%s ep03: やさしく した 3 話が 1 だんめの コースで ない（だん %d・つぶ %d／%d）" % [where, st1["step"], b1.size(), b_s1.size()])
	# 4 むずかしく ならない
	for id in ["ep02", "ep03"]:
		for mode in ["none", "left", "right", "slow1"]:
			var r0: Dictionary = await _eb_run(id, 1, mode, {}, {})
			var r1: Dictionary = await _eb_run(id, 1, mode, {}, {"ease": 1})
			_info("%s %s %s: ふだん %d／%d 点・バリア %d・おちた %d → やさしく %d／%d 点・バリア %d・おちた %d・こぼした %d" % [where, id, mode, r0["points"], r0["max"], r0["barriers"], r0["falls"],
				r1["points"], r1["max"], r1["barriers"], r1["falls"], r1["spills"]])
			if int(r1["barriers"]) < int(r0["barriers"]) or int(r1["falls"]) > int(r0["falls"]) or int(r1["spills"]) != 0 or r1["t"] > r0["t"] + 2.5:
				_fail("%s %s %s: やさしく したら むずかしい（バリア %d → %d・おちた %d → %d・こぼした %d 回・%.1f → %.1f 秒）" % [where, id, mode, r0["barriers"], r1["barriers"], r0["falls"], r1["falls"], r1["spills"], r0["t"], r1["t"]])
			if id == "ep02" and int(r1["points"]) < int(r0["points"]):
				_fail("%s ep02 %s: 同じ コースで やさしく したら 点が へった（%d → %d）" % [where, mode, r0["points"], r1["points"]])
	Game.unload_level()
	await get_tree().process_frame


## はかった 子（設計 11 章の 1〜5・発注の 14 番）。本物の コースで、だん 1（2 話）・だん 2（3 話）を ふだんと やさしく した とき、
## だん 3・4 は 1 回ずつ。数は part2/NOTES.md の 表（table_2b）と 同じ 走り。
##  1 自動操縦：いちばん 多い 点の 85 % いじょう・バリア 2 まい。10 秒に つぶ 12 こ いじょう、レーンを かえる PLAYERS_LANES 回 いじょう、
##    1 秒ごとの くぎりの 3 分の 2 いじょうで かずが かわる、とらない あいだは 3.5 秒まで
##  2 おそい 子（tests/slow_pilot.gd：0.8 秒 おくれ・よこ 5 m/s まで・ねらい ±0.7 m。乱数の たね 1〜3、だえき 0）：バリア 1 まい いじょう・
##    いちばん 多い 点の 45 % いじょう
##  3 なにも おさない・← だけ・→ だけ（だえき 0・2・3）：ふだんは しるし 1 より 5 点 いじょう 下。やさしく した ときは バリアに
##    とどかない（こぼさない ぶん 点は 上がる：2 話の なにも おさない 船は しるし 1 の 1〜3 点 下。NOTES に 書いた）
##  4 ちょんちょん（0.4・0.8 秒）は 自動操縦より 下
##  5 だれでも 40 秒 いないに つき、ハートは へらない
const PLAYERS_LANES := 6       # 自動操縦が レーンを かえる 回数（いまの コースの 数。設計の 目標は 8：NOTES と かしらへの メモ）
const PLAYERS_LAZY_GAP := 5    # うごかさない 子は しるし 1 より この 点 いじょう 下（ふだんの なみのり）

func _check_eso_players() -> void:
	var where := "eso players"
	var rungs := [
		["だん 1（2 話）", "ep02", {}, 0, true],
		["だん 1 やさしい（2 話）", "ep02", {}, 1, true],
		["だん 2（3 話）", "ep03", {}, 0, true],
		["だん 2 やさしい（3 話：1 だんめに 下がる）", "ep03", {}, 1, true],
		["だん 3", "ep03", {"step": 3}, 0, false],
		["だん 4", "ep03", {"step": 4}, 0, false],
	]
	for rg in rungs:
		var tag := "%s %s" % [where, rg[0]]
		var eased: bool = int(rg[3]) > 0
		var full: bool = rg[4]
		var line := []
		# 1 自動操縦
		var pr: Dictionary = await _eb_run(rg[1], 1, "pilot", rg[2], {"ease": rg[3], "stats": true})
		var mark1 := int(pr["marks"][0])
		var st: Dictionary = pr["stats"]
		line.append("自動操縦 %d／%d（しるし %s）バリア %d・10 秒に %.1f こ・レーン %d 回・かわった 秒 %d／%d・あいだ %.2f 秒" % [pr["points"], pr["max"], pr["marks"], pr["barriers"],
			st["per10"], st["lane_changes"], st["sec_changed"], st["sec_n"], st["gap_max"]])
		if not pr["done"] or int(pr["barriers"]) != 2 or int(pr["points"]) * 100 < int(pr["max"]) * 85:
			_fail("%s: 自動操縦 %d／%d 点・バリア %d まい（85 %% いじょう・2 まい）" % [tag, pr["points"], pr["max"], pr["barriers"]])
		if float(st["per10"]) < 12.0 or int(st["lane_changes"]) < PLAYERS_LANES or int(st["sec_changed"]) * 3 < int(st["sec_n"]) * 2 or float(st["gap_max"]) > 3.5:
			_fail("%s: 自動操縦の つぶ 10 秒に %.1f こ（12 いじょう）・レーンを かえた %d 回（%d いじょう）・かずが かわった 秒 %d／%d（3 分の 2 いじょう）・とらない あいだ %.2f 秒（3.5 まで）" % [tag,
				st["per10"], st["lane_changes"], PLAYERS_LANES, st["sec_changed"], st["sec_n"], st["gap_max"]])
		var all: Array = [["自動操縦", pr]]
		# 2 おそい 子
		for sd in ([1, 2, 3] if full else [1]):
			var sr: Dictionary = await _eb_run(rg[1], 1, "slow%d" % sd, rg[2], {"ease": rg[3]})
			all.append(["おそい 子 %d" % sd, sr])
			line.append("おそい 子 %d：%d 点・バリア %d" % [sd, sr["points"], sr["barriers"]])
			if int(sr["barriers"]) < 1 or int(sr["points"]) * 100 < int(sr["max"]) * 45:
				_fail("%s: おそい 子（たね %d）が %d／%d 点・バリア %d まい（1 まい いじょう・45 %% いじょう）" % [tag, sd, sr["points"], sr["max"], sr["barriers"]])
		# 3 うごかさない 子
		for mode in ["none", "left", "right"]:
			var pts := []
			for sv in ([0, 2, 3] if full else [0]):
				var lr: Dictionary = await _eb_run(rg[1], 1, mode, {"saliva": sv}.merged(rg[2]), {"ease": rg[3]})
				all.append(["%s だえき %d" % [mode, sv], lr])
				pts.append(int(lr["points"]))
				if eased:
					if int(lr["barriers"]) > 0 or int(lr["points"]) >= mark1:
						_fail("%s: %s（だえき %d）が %d 点・バリア %d まい（やさしく しても しるし 1 ＝ %d 点に とどかない）" % [tag, mode, sv, lr["points"], lr["barriers"], mark1])
				elif int(lr["points"]) > mark1 - PLAYERS_LAZY_GAP or int(lr["barriers"]) > 0:
					_fail("%s: %s（だえき %d）が %d 点（しるし 1 ＝ %d 点より %d 点 いじょう 下）" % [tag, mode, sv, lr["points"], mark1, PLAYERS_LAZY_GAP])
			line.append("%s %s" % [mode, pts])
		# 4 ちょんちょん
		if full:
			for mode in ["tap04", "tap08"]:
				var pts := []
				for sv in [0, 3]:
					var tr: Dictionary = await _eb_run(rg[1], 1, mode, {"saliva": sv}.merged(rg[2]), {"ease": rg[3]})
					all.append(["%s だえき %d" % [mode, sv], tr])
					pts.append(int(tr["points"]))
					if int(tr["points"]) >= int(pr["points"]) or int(tr["barriers"]) >= 2:
						_fail("%s: %s（だえき %d）が %d 点・バリア %d まい（自動操縦 %d 点より 下・2 まいは とれない）" % [tag, mode, sv, tr["points"], tr["barriers"], pr["points"]])
				line.append("%s %s" % [mode, pts])
		# 5 だれでも つく・ハートは へらない
		for a in all:
			var r: Dictionary = a[1]
			if not r["done"] or float(r["t"]) > 40.0 or bool(r["hurt"]):
				_fail("%s: %s が %.1f 秒（40 秒まで）・%s・ハート %s" % [tag, a[0], r["t"], "ついた" if r["done"] else "つかない", "へった" if r["hurt"] else "そのまま"])
			if int(r["step"]) != int((rg[2] as Dictionary).get("step", r["step"])):
				_fail("%s: %s の だんが %d" % [tag, a[0], r["step"]])
		_info("%s: %s" % [tag, "、".join(line)])
	Game.unload_level()
	await get_tree().process_frame


# ================================================================ しょくどうの ミニゲーム part 3：とった バリアが あとの 場面で きく（設計 9 章・11.8）
##  trip     Game.trip の "barrier" の きまり 1 つずつ（_check_eso_trip）
##  barrier  い（胃）の はじめの ひと場面・いけで つかう・ピコの ひとこと・ハートの ほし・てきには きかない・0 まいは 前の まま（_check_eso_barrier）
##  after    2 話の さいごの あとの はなしの 1 ページ（_check_eso_after）
const E3_AFTER_TEXT := "きみが あつめた つぶは、しょくどうの かべが だす ねんえき（粘液）。\nたべものを つるっと すべらせて いるんだ。"
const E3_SAVED_TEXT := "ねんえきの バリアが いえきから まもって くれた！"
const E3_OPEN_MIN := 0.55        # カメラから 見た わの ひらき（たて ÷ よこ）の 下の かぎり：これより 小さいと 棒に 見える

## い（胃）を はじめる：n ＝ もって きた バリア（場面の "barrier"。−1 は 上書き なし）。
## opts：ep（2 話の 場面と して はじめる）、touch（タッチの 画面）、fresh（まっさらな セーブ：そうじゅうの てびきが 出る）
func _e3_stomach(n: int, opts := {}) -> Node:
	seed(20261217)
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "on" if bool(opts.get("touch", false)) else "off")
	if not bool(opts.get("fresh", false)):
		SaveData.data["steer_guide_seen"] = true
	Game.test_overrides = {"barrier": n} if n >= 0 else {}
	if bool(opts.get("ep", false)):
		Game.start_episode("ep02", "scene", 2)
	else:
		Game.start_stage("stomach")
	Game.test_overrides = {}
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	return lvl


## 場面の いけ（ノードから さがす。座標を テストに 書かない）
func _e3_pools(lvl) -> Array:
	var pools: Array = []
	for n in lvl.get_children():
		if n is HazardPool:
			pools.append(n)
	return pools


## 船の まわりに いま 描かれて いる わ（"BarrierRings" の 子 "Ring…"）の かず
func _e3_rings(p) -> int:
	var root = p.get_node_or_null("BarrierRings")
	var n := 0
	if root != null:
		for c in root.get_children():
			if c is MeshInstance3D and String(c.name).begins_with("Ring") and (c as MeshInstance3D).is_visible_in_tree() and not c.is_queued_for_deletion():
				n += 1
	return n


## わ k（0・1）が 画面に うつる 四角（わの 上の 24 点を うつす。無ければ 空）
func _e3_ring_rect(p, k: int) -> Rect2:
	var root = p.get_node_or_null("BarrierRings")
	var cam := get_viewport().get_camera_3d()
	if root == null or cam == null:
		return Rect2()
	var ring = root.get_node_or_null("Ring%d" % (k + 1))
	if ring == null:
		return Rect2()
	var tm := (ring as MeshInstance3D).mesh as TorusMesh
	var r := (tm.inner_radius + tm.outer_radius) * 0.5
	var out := Rect2()
	for i in 24:
		var a := TAU * i / 24.0
		var q: Vector3 = (ring as Node3D).global_transform * Vector3(cos(a) * r, 0.0, sin(a) * r)
		if cam.is_position_behind(q):
			return Rect2()
		var pp := cam.unproject_position(q)
		out = Rect2(pp, Vector2.ZERO) if i == 0 else out.expand(pp)
	return out


## 船の 子に のこって いる バリアの 見た目（はじけた わ "Pop"・とびちる つぶ "PopSparks…"・あわ "Fizz…"）の かず。[はじけ, あわ]
func _e3_fx(p) -> Array:
	var pop := 0
	var fizz := 0
	for c in p.get_children():
		if c.is_queued_for_deletion():
			continue
		if String(c.name).begins_with("PopSparks"):
			pop += 1
		elif String(c.name).begins_with("Fizz"):
			fizz += 1
	var root = p.get_node_or_null("BarrierRings")
	if root != null:
		for c in root.get_children():
			if String(c.name).begins_with("Pop") and not c.is_queued_for_deletion():
				pop += 1
	return [pop, fizz]


## 船を at（いけの 水面・ゆかの 上 1.2 m）に 置いて とめる
func _e3_put(lvl, at: Vector3) -> void:
	var p = lvl.player
	p.global_position = at + Vector3.UP * 1.2
	p.velocity = Vector3.ZERO
	lvl.camera.snap_to_target()


## 流れの 画面の ボタンを おして、場面 want（Game.scene_index）の Level が はじまる まで すすむ。はじまった Level（だめなら null）
func _e3_walk_to(want: int, limit := 40.0) -> Node:
	var t := 0.0
	while t < limit:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var cur = Game.level
		if cur != null and is_instance_valid(cur) and Game.phase == "scene":
			if cur.started and not cur.finished and Game.scene_index == want:
				return cur
			continue
		var scr = Game.screen()
		if scr != null and scr.has_method("locked") and not scr.locked():
			var fo := _focused_button(scr)
			if fo != null:
				fo.pressed.emit()
	return null


## Game が いまの 場面の クリアを うけとる まで まつ（つぎの 画面に なる）
func _e3_wait_cleared(limit := 12.0) -> bool:
	var t := 0.0
	while t < limit and Game.phase == "scene":
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return Game.phase != "scene"


## いけ h の まんなかに 船を とめて、バリアが 1 まい へる か ハートが 1 つ へる まで まつ。入って からの 秒（だめなら −1）
func _e3_soak(lvl, h: HazardPool, limit := 8.0) -> float:
	var p = lvl.player
	var b0: int = p.barriers
	var h0: int = p.hearts
	var t := 0.0
	_e3_put(lvl, h.global_position)
	while t < limit:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if p.barriers != b0 or p.hearts != h0:
			return t
		p.global_position = h.global_position + Vector3.UP * 1.2
		p.velocity = Vector3.ZERO
	return -1.0


var _e3_open := 1.0          # なみのりの あいだの わの ひらきの いちばん 小さい 値
var _e3_arrive := {}         # ついた コマの わ：{"open", "rect0", "rect1", "ship"}

func _e3_ride_each(lvl, _t: float) -> void:
	var peri = lvl.peristalsis
	if peri == null or peri.ring_count() <= 0:
		return
	var sb: ShipBarrier = ShipBarrier.of(lvl.player, false)
	if sb == null:
		return
	_e3_open = minf(_e3_open, sb.openness())
	if lvl.finished:
		_e3_arrive = {"open": sb.openness(), "rect0": _e3_ring_rect(lvl.player, 0), "rect1": _e3_ring_rect(lvl.player, 1), "ship": Game.hud.ship_rect()}


## Game.trip の "barrier"（game.gd の trip の 説明の きまりを 1 つずつ）：
##  1 とる：3 話の しょくどう（とおりみち）を 自動操縦で おえると、けっかの tier − 1 まい（＝ とった わの かず）。
##    なみのりの あいだ・ついた とき、船の わは カメラから「わ」に 見える（ひらき E3_OPEN_MIN いじょう。前は ついた とき 棒 2 本）
##  2 もって いく：みちの ちずの ボタンを おして い（胃）へ。Level が その まい数を うけとり（barrier_start・barrier_from_trip）、
##    1.2 秒で 船の わと HUD の しるしが その かず。trip には のこった まま
##  3 やりなおす：いけで 1 まい つかって から ポーズの「やりなおす」（Game.retry_stage）：また 同じ まい数から
##  4 クリア：いけで 1 まい つかった まま クリア ＝ trip は 0・つづきの セーブも 0・「ハートを へらさずに」の しるしが つく。
##    つぎの 場面（しょうちょう）は 0 まい（わも しるしの 箱も ない）
##  5 つづきから：セーブに 2 まい → ファイルから 読みなおして resume_episode → い（胃）で 2 まい。バリアの 無い 前の セーブは 0 まい
##  6 とばす：遊びなおしで「とおりみちを とばす」（3 話：口と しょくどうを 遊ばない）→ い（胃）で SKIP_BARRIER まい。
##    2 話（しょくどうは 遊ぶ 場面）では とばしても つけない（しょくどうで とる）
##  7 うけとらない 場面：なみの しょくどう（とおりみちの 3 話・あそぶ 2 話）は trip に 2 まい あっても うけとらず、trip は その まま
##  8 じかに はじめる：場所だけ（start_stage）・話の とちゅうの 場面から（start_episode(…, "scene", 2)）は 0 まい
##  9 2 話：あそぶ しょくどうで とった ぶんも い（胃）へ
func _check_eso_trip() -> void:
	var where := "eso trip"
	# 1
	_e3_open = 1.0
	_e3_arrive = {}
	var ride = await _eb_ride("ep03", 1, "pilot", {}, _e3_ride_each, {})
	var won: int = ride.peristalsis.barriers
	var tier: int = int(ride.pass_result.get("tier", 0))
	if not await _e3_wait_cleared():
		_fail("%s: しょくどうを おえても つぎの 画面に ならない" % where)
		return
	var got: int = int(Game.trip.get("barrier", -1))
	var ar0: Rect2 = _e3_arrive.get("rect0", Rect2())
	var ar1: Rect2 = _e3_arrive.get("rect1", Rect2())
	var ship: Rect2 = _e3_arrive.get("ship", Rect2())
	_info("%s 1: 3 話の しょくどうで わ %d 本（tier %d）→ trip %s。わの ひらき：なみのりの あいだの いちばん 小さい 値 %.2f・ついた とき %.2f（わ 1 %.0f×%.0f px・わ 2 %.0f×%.0f px・船 %.0f×%.0f px）" % [where,
		won, tier, Game.trip, _e3_open, float(_e3_arrive.get("open", 0.0)), ar0.size.x, ar0.size.y, ar1.size.x, ar1.size.y, ship.size.x, ship.size.y])
	if won != 2 or tier != 3 or got != won:
		_fail("%s 1: 自動操縦が わ %d 本・tier %d で、trip の barrier が %d（2・3・2 の はず）" % [where, won, tier, got])
	# つづきの セーブにも のこる（しょくどうの あとで タブを とじても なくならない）：ほんとうの クリアが 書いた 記録を 読む
	var rec1: Dictionary = SaveData.resume()
	_info("%s 1: しょくどうを おえた つづきの 記録 %s" % [where, rec1])
	if String(rec1.get("ep", "")) != "ep03" or int(rec1.get("barrier", -1)) != won:
		_fail("%s 1: しょくどうを おえた つづきの 記録に バリアが のこらない（%s。ep03・barrier %d の はず）" % [where, rec1, won])
	if _e3_open < E3_OPEN_MIN or float(_e3_arrive.get("open", 0.0)) < E3_OPEN_MIN or ar0.size.y < ar0.size.x * (E3_OPEN_MIN - 0.1) or ar1.size.y < ar1.size.x * (E3_OPEN_MIN - 0.1):
		_fail("%s 1: 船の わが 棒に 見える（ひらき：なみのり %.2f・ついた とき %.2f。%.2f いじょう。わ 1 %.0f×%.0f px・わ 2 %.0f×%.0f px）" % [where,
			_e3_open, float(_e3_arrive.get("open", 0.0)), E3_OPEN_MIN, ar0.size.x, ar0.size.y, ar1.size.x, ar1.size.y])
	if ship.has_area() and ar1.size.x > ship.size.x * 2.4:
		_fail("%s 1: ついた ときの 外の わが 船の %.1f 倍の はば（2.4 倍まで：とびらと 船を よこぎらない）" % [where, ar1.size.x / ship.size.x])
	# 2
	var st = await _e3_walk_to(2)
	if st == null:
		_fail("%s 2: みちの ちずから い（胃）へ すすめない" % where)
		return
	var start_n: int = st.barrier_start
	var from_trip: bool = st.barrier_from_trip
	while st.elapsed < 1.2:
		await get_tree().physics_frame
	var p = st.player
	var parts: Array = Game.hud.barrier_parts() if Game.hud.get_node_or_null("BarrierBox") != null else []
	var lit := 0
	for q in parts:
		lit += 1 if bool(q["lit"]) and bool(q["seen"]) else 0
	_info("%s 2: い（胃）の はじめ：うけとった %d まい（trip から %s）・1.2 秒で 船の バリア %d・わ %d 本・HUD の しるし %d こ・trip %s" % [where, start_n, from_trip, p.barriers, _e3_rings(p), lit, Game.trip])
	if start_n != won or not from_trip or p.barriers != won or _e3_rings(p) != won or lit != won or int(Game.trip.get("barrier", -1)) != won:
		_fail("%s 2: しょくどうの %d まいが い（胃）に とどかない（うけとった %d・trip から %s・船 %d・わ %d・しるし %d・trip %s）" % [where, won, start_n, from_trip, p.barriers, _e3_rings(p), lit, Game.trip])
	# 3
	var pools := _e3_pools(st)
	if pools.is_empty():
		_fail("%s 3: いけが ない（この しらべが 何も 見て いない）" % where)
		return
	var used_t: float = await _e3_soak(st, pools[0])
	var left1: int = p.barriers
	var h1: int = p.hearts
	var max_h: int = p.MAX_HEARTS
	Game.retry_stage()
	var st2 = Game.level
	while not st2.started or st2.elapsed < 1.2:
		await get_tree().physics_frame
	var p2 = st2.player
	_info("%s 3: いけで %.2f 秒に 1 まい つかう（のこり %d・ハート %d）→ やりなおす：うけとった %d まい・船 %d・わ %d 本・trip %s" % [where, used_t, left1, h1, st2.barrier_start, p2.barriers, _e3_rings(p2), Game.trip])
	if used_t < 0.0 or left1 != won - 1 or h1 != max_h:
		_fail("%s 3: いけで バリアが 1 まい へらない（%.2f 秒・のこり %d・ハート %d）" % [where, used_t, left1, h1])
	if st2 == st or st2.barrier_start != won or p2.barriers != won or _e3_rings(p2) != won:
		_fail("%s 3: やりなおしたら %d まいに もどらない（うけとった %d・船 %d・わ %d）" % [where, won, st2.barrier_start, p2.barriers, _e3_rings(p2)])
	# 4
	var pools2 := _e3_pools(st2)
	var used2: float = await _e3_soak(st2, pools2[0])
	var dmg: bool = st2.damage_taken
	# ほんとうに クリアする（自動操縦。3 話の い（胃）は てきが いない・いけは よける）
	var t4 := 0.0
	while t4 < 240.0 and not st2.finished:
		Autopilot.drive(st2, get_tree())
		await get_tree().physics_frame
		t4 += get_physics_process_delta_time()
	if not await _e3_wait_cleared():
		_fail("%s 4: い（胃）を クリアしても つぎの 画面に ならない" % where)
		return
	var res: Dictionary = SaveData.resume()
	var flags: Array = SaveData.scene_flags("ep03")
	_info("%s 4: いけで 1 まい つかって（%.2f 秒・damage_taken %s）自動操縦で %.0f 秒で クリア：trip %s・つづき %s・ハートの しるし %s" % [where, used2, dmg, t4, Game.trip, res, flags])
	if int(Game.trip.get("barrier", -1)) != 0 or int(res.get("barrier", -1)) != 0 or int(res.get("cleared", -1)) != 3:
		_fail("%s 4: い（胃）を クリアしても バリアが のこる（trip %s・つづき %s。どちらも 0 の はず）" % [where, Game.trip, res])
	if used2 < 0.0 or dmg or flags.is_empty() or not bool(flags[0]):
		_fail("%s 4: バリアが まもった 場面が「ハートを へらさずに」に 数えられない（つかった %.2f 秒・damage_taken %s・しるし %s）" % [where, used2, dmg, flags])
	var st3 = await _e3_walk_to(3)
	if st3 == null:
		_fail("%s 4: つぎの 場面（しょうちょう）へ すすめない" % where)
		return
	while st3.elapsed < 1.2:
		await get_tree().physics_frame
	_info("%s 4: つぎの 場面（%s）：うけとった %d まい・わ %d 本・しるしの 箱 %s" % [where, st3.stage_id, st3.barrier_start, _e3_rings(st3.player), Game.hud.get_node_or_null("BarrierBox") != null])
	if st3.barrier_start != 0 or st3.player.barriers != 0 or st3.player.get_node_or_null("BarrierRings") != null or Game.hud.get_node_or_null("BarrierBox") != null:
		_fail("%s 4: い（胃）の つぎの 場面に バリアが ある（うけとった %d・船 %d）" % [where, st3.barrier_start, st3.player.barriers])
	Game.unload_level()
	# 5
	for keep in [2, -1]:
		SaveData.reset()
		SaveData.set_setting("volume", 0.0)
		SaveData.set_resume("ep03", 2, "", keep)
		SaveData.load_data()
		var saved: int = int(SaveData.resume().get("barrier", -1))
		Game.resume_episode()
		var t5: int = int(Game.trip.get("barrier", -1))
		var s5 = await _e3_walk_to(2)
		if s5 == null:
			_fail("%s 5: つづきから い（胃）へ すすめない" % where)
			return
		while s5.elapsed < 1.2:
			await get_tree().physics_frame
		var want5: int = maxi(keep, 0)
		_info("%s 5: つづきの セーブ（barrier %d）を 読みなおす：セーブ %d・trip %d → い（胃）で うけとった %d まい（trip から %s）・わ %d 本" % [where, keep, saved, t5, s5.barrier_start, s5.barrier_from_trip, _e3_rings(s5.player)])
		if saved != keep or t5 != keep or s5.barrier_start != want5 or _e3_rings(s5.player) != want5 or s5.barrier_from_trip != (keep >= 0):
			_fail("%s 5: つづきから（セーブの barrier %d）：読みなおした セーブ %d・trip %d・い（胃）で %d まい・わ %d 本（%d の はず）" % [where, keep, saved, t5, s5.barrier_start, _e3_rings(s5.player), want5])
		Game.unload_level()
	# 6
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	Game.start_episode("ep03", "hop", -1)
	var s6 = await _e3_walk_to(2)
	if s6 == null:
		_fail("%s 6: とおりみちを とばして い（胃）へ すすめない" % where)
		return
	while s6.elapsed < 1.2:
		await get_tree().physics_frame
	var skip_n: int = s6.barrier_start
	var skip_rings := _e3_rings(s6.player)
	Game.start_episode("ep02", "hop", -1)
	var s6b = await _e3_walk_to(1)
	var has2: bool = Game.trip.has("barrier")
	var take2: int = s6b.barrier_start if s6b != null else -1
	_info("%s 6: とおりみちを とばす：3 話の い（胃）で %d まい（わ %d 本。SKIP_BARRIER %d）、2 話は しょくどうに 来て trip に barrier %s・うけとった %d" % [where, skip_n, skip_rings, Game.SKIP_BARRIER, "あり" if has2 else "なし", take2])
	if Game.SKIP_BARRIER != 1 or skip_n != Game.SKIP_BARRIER or skip_rings != Game.SKIP_BARRIER:
		_fail("%s 6: しょくどうを とばした 3 話の い（胃）で %d まい・わ %d 本（SKIP_BARRIER ＝ 1 まい の はず）" % [where, skip_n, skip_rings])
	if s6b == null or has2 or take2 != 0:
		_fail("%s 6: 2 話で 口だけ とばした しょくどうに barrier が ある（trip %s・うけとった %d）" % [where, Game.trip, take2])
	# 7
	var kept := []
	for ep_id in ["ep03", "ep02"]:
		Game.start_episode(ep_id, "scene", 1)
		Game.trip["barrier"] = 2
		Game.retry_stage()
		var s7 = Game.level
		while not s7.started or s7.elapsed < 1.0:
			await get_tree().physics_frame
		kept.append("%s：うけとった %d・わ %d 本・trip %d" % [ep_id, s7.barrier_start, _e3_rings(s7.player), int(Game.trip.get("barrier", -1))])
		if s7.barrier_start != 0 or s7.barrier_from_trip or _e3_rings(s7.player) != 0 or int(Game.trip.get("barrier", -1)) != 2:
			_fail("%s 7: %s の しょくどうが バリアを うけとった（うけとった %d・わ %d 本・trip %s。つぎの 場面まで もって いく はず）" % [where, ep_id, s7.barrier_start, _e3_rings(s7.player), Game.trip])
	_info("%s 7: なみの しょくどうは うけとらない：%s" % [where, "、".join(kept)])
	# 8
	var direct := []
	for how in ["place", "ep02", "ep03"]:
		if how == "place":
			Game.start_stage("stomach")
		else:
			Game.start_episode(how, "scene", 2)
		var s8 = Game.level
		while not s8.started or s8.elapsed < 1.0:
			await get_tree().physics_frame
		direct.append("%s %d まい" % [how, s8.barrier_start])
		if s8.barrier_start != 0 or s8.barrier_from_trip or s8.player.barriers != 0 or s8.player.get_node_or_null("BarrierRings") != null or Game.hud.get_node_or_null("BarrierBox") != null:
			_fail("%s 8: じかに はじめた い（胃）（%s）に バリアが ある（うけとった %d・trip から %s・船 %d）" % [where, how, s8.barrier_start, s8.barrier_from_trip, s8.player.barriers])
	_info("%s 8: じかに はじめた い（胃）：%s" % [where, "、".join(direct)])
	# 9
	var ride2 = await _eb_ride("ep02", 1, "pilot", {}, Callable(), {})
	var won2: int = ride2.peristalsis.barriers
	if not await _e3_wait_cleared():
		_fail("%s 9: 2 話の しょくどうを おえても つぎの 画面に ならない" % where)
		return
	var s9 = await _e3_walk_to(2)
	if s9 == null:
		_fail("%s 9: 2 話の しょくどうから い（胃）へ すすめない" % where)
		return
	while s9.elapsed < 1.2:
		await get_tree().physics_frame
	_info("%s 9: 2 話の しょくどう（あそぶ 場面）で %d まい → い（胃）で うけとった %d まい・わ %d 本" % [where, won2, s9.barrier_start, _e3_rings(s9.player)])
	if won2 != 2 or s9.barrier_start != won2 or _e3_rings(s9.player) != won2:
		_fail("%s 9: 2 話の しょくどうの %d まいが い（胃）に とどかない（うけとった %d・わ %d 本）" % [where, won2, s9.barrier_start, _e3_rings(s9.player)])
	Game.unload_level()
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	Game.show_episode_select()
	await get_tree().process_frame


## い（胃）の はじめの 3 秒を 毎コマ 見る（n ＝ もって きた バリア）。返す：{ring_at, icon_at, drop, rings, lit, snd, box, hearts, bad, open, rects…}
func _e3_flourish(n: int, opts: Dictionary) -> Dictionary:
	var lvl = await _e3_stomach(n, opts)
	var p = lvl.player
	var hud = Game.hud
	var e := {}
	var out := {"ring_at": [-1.0, -1.0], "icon_at": [-1.0, -1.0], "drop": [0.0, 0.0], "early": 0, "bad": [], "open": 1.0, "aspect": 9.0, "wide": 0.0,
		"box": Rect2(), "hearts": Rect2(), "rings": 0, "lit": 0, "rest": true, "start": lvl.barrier_start, "drops": 0}
	_eg_count_sounds(e)
	while lvl.elapsed < 3.0:
		await get_tree().physics_frame
		_eg_count_sounds(e)
		var t: float = lvl.elapsed
		var rings := _e3_rings(p)
		var rects: Dictionary = hud.hud_rects()
		var has_box: bool = hud.get_node_or_null("BarrierBox") != null
		var parts: Array = hud.barrier_parts() if has_box else []
		if t < float(lvl.BARRIER_AT[0]) - 0.03 and (rings > 0 or rects.has("barrier")):
			out["early"] = int(out["early"]) + 1
		for k in 2:
			if rings > k and float(out["ring_at"][k]) < 0.0:
				out["ring_at"][k] = t
			if parts.size() > k and bool(parts[k]["seen"]):
				if float(out["icon_at"][k]) < 0.0:
					out["icon_at"][k] = t
				out["drop"][k] = maxf(float(out["drop"][k]), -float(parts[k]["dy"]))
		if rects.has("barrier"):
			var br: Rect2 = rects["barrier"]
			out["box"] = br
			out["hearts"] = rects["hearts"]
			for key in rects:
				if key != "barrier" and (rects[key] as Rect2).intersects(br) and not (out["bad"] as Array).has(key):
					(out["bad"] as Array).append(key)
			var fr: Rect2 = lvl.focus_rect()
			if fr.has_area() and fr.intersects(br) and not (out["bad"] as Array).has("focus"):
				(out["bad"] as Array).append("focus")
			if not Rect2(0, 0, 1280, 720).encloses(br) and not (out["bad"] as Array).has("screen"):
				(out["bad"] as Array).append("screen")
		if t >= 1.0:
			# おちついた あと：わの かず・しるし・わの 見えかた
			out["rings"] = rings
			var lit := 0
			for q in parts:
				if bool(q["lit"]) and bool(q["seen"]):
					lit += 1
					if absf(float(q["dy"])) > 0.6 or absf(float(q["dx"])) > 0.6 or (t >= 1.3 and absf(float(q["k"]) - 1.0) > 0.02):
						out["rest"] = false
			out["lit"] = lit
			var sb: ShipBarrier = ShipBarrier.of(p, false)
			if sb != null and rings > 0:
				out["open"] = minf(float(out["open"]), sb.openness())
				for k in rings:
					var rr := _e3_ring_rect(p, k)
					if rr.has_area():
						out["aspect"] = minf(float(out["aspect"]), rr.size.y / rr.size.x)
						out["wide"] = maxf(float(out["wide"]), rr.size.x / maxf(hud.ship_rect().size.x, 1.0))
	out["snd"] = (e.get("snd", {}) as Dictionary).duplicate()
	out["drops"] = hud.barrier_drops
	out["has_box"] = hud.get_node_or_null("BarrierBox") != null
	out["has_rings"] = p.get_node_or_null("BarrierRings") != null
	out["barriers"] = p.barriers
	var meshes_ok := true
	var root = p.get_node_or_null("BarrierRings")
	if root != null:
		for c in root.get_children():
			if c is MeshInstance3D:
				var tm := (c as MeshInstance3D).mesh as TorusMesh
				if tm == null or tm.outer_radius - tm.inner_radius > 0.3 or tm.inner_radius < 1.2:
					meshes_ok = false
	out["thin"] = meshes_ok
	return out


## い（胃）で バリアが きく（設計 9 章・11.8）。いけと スタートは ノードから さがす。
##  A はじめの ひと場面（2 まい・1 まい）：BARRIER_AT の 秒より 前には わも しるしも 無い。1 本め → 2 本め の じゅんに 出て、1 秒までに
##    船の わ ＝ HUD の しるし ＝ もって きた かず。しるしは 上から おちて きて（20 px いじょう 上から）とまる。音 barrier_up は 1 回。
##    しるしの 箱は ハートの 板の すぐ 右・画面の 中・ほかの HUD の 四角（hud_rects）と はじめに 見せる もの（focus_rect）に かさならない
##    （キー：てびき ずみ・まっさらな セーブ、タッチ：てびき ずみ）。わは 細い わ だけ・カメラから「わ」に 見える（ひらき E3_OPEN_MIN いじょう）
##  B いけ（2 まい）：入った コマから 緑の あわ（船の 子）と しるしの ふるえ。ハートが へる はずの 秒（0 まいの ときと 同じ 秒）に 1 まい
##    つかう：ハートは 3 の まま・hurt_happened なし・damage_taken なし・音 barrier_pop 1 回（hurt 0 回）・わ 1 本・はじけた わと つぶは
##    船の 子で 0.45 秒までに 消える・まもりの 秒 1.5／ひるみ 0.4／はじかれる・船は ちかちか しない・しるしが 1 つ 灰色。
##    そのまま いけに 5 秒 いても 2 まいめは へらない。出て 1.5 秒で また 入ると 2 まいめ（ハート 3）。3 回めは ハートが 1 つ へる
##    （damage_taken・音 hurt）。ぜんぶ つかった 箱は 3.4 秒までに 消える
##  C ピコの ひとこと（E3_SAVED_TEXT）は 場面で 1 回：いけの 中では 言わない・いけの しらせが 出て いる あいだは 言わない（ふきだしが
##    あいて から）。文の きまりを 通る
##  D ハートの ほし：2 話の い（胃）で バリアだけが まもって クリア ＝ cleared の no_damage が true
##  E てき：バリアが 2 まい あっても、てきに ふれると ハートが 1 つ へる（バリアは へらない・音 barrier_pop なし）
##  F 0 まい：箱も わも 作らない・いけで へる 秒も ちかちかも 前の まま（B の 秒と くらべる もと）
func _check_eso_barrier() -> void:
	var where := "eso barrier"
	# A
	var at: Array = Level.BARRIER_AT
	for cs in [[2, {}, "キー"], [2, {"fresh": true}, "キー・まっさらな セーブ"], [2, {"touch": true}, "タッチ"], [1, {}, "1 まい"]]:
		var n: int = cs[0]
		var f: Dictionary = await _e3_flourish(n, cs[1])
		var tag := "%s A（%s）" % [where, cs[2]]
		var box: Rect2 = f["box"]
		var hearts: Rect2 = f["hearts"]
		_info("%s: もって きた %d まい：わ %s 秒・しるし %s 秒（おちた 高さ %s px）・1 秒から わ %d 本・しるし %d こ・音 barrier_up %d・箱 %s（ハート %s）・かさなり %s・わの ひらき %.2f・たて÷よこ %.2f・はば 船の %.1f 倍" % [tag,
			n, f["ring_at"], f["icon_at"], f["drop"], f["rings"], f["lit"], int(f["snd"].get("barrier_up", 0)), box, hearts, f["bad"], f["open"], f["aspect"], f["wide"]])
		if int(f["start"]) != n or int(f["early"]) > 0:
			_fail("%s: うけとった %d まい・%.2f 秒より 前に わか しるしが 出た コマ %d" % [tag, f["start"], float(at[0]), f["early"]])
		for k in n:
			var ra: float = f["ring_at"][k]
			var ia: float = f["icon_at"][k]
			if ra < float(at[k]) - 0.03 or ra > float(at[k]) + 0.12 or ia < 0.0 or absf(ia - ra) > 0.12 or float(f["drop"][k]) < 20.0:
				_fail("%s: %d 本めの わ %.2f 秒（%.2f の はず）・しるし %.2f 秒・おちた 高さ %.0f px（20 いじょう）" % [tag, k + 1, ra, float(at[k]), ia, f["drop"][k]])
		if n < 2 and (float(f["ring_at"][1]) >= 0.0 or float(f["icon_at"][1]) >= 0.0):
			_fail("%s: 1 まいなのに 2 本めが 出た" % tag)
		if float(at[at.size() - 1]) > 0.7:
			_fail("%s: はじめの ひと場面が 1 秒に おさまらない（BARRIER_AT %s）" % [tag, at])
		if int(f["rings"]) != n or int(f["lit"]) != n or int(f["barriers"]) != n or int(f["drops"]) != n or not bool(f["rest"]):
			_fail("%s: 1 秒から あと：わ %d 本・しるし %d こ・船の バリア %d・おちた しるし %d（どれも %d）・とまって いる %s" % [tag, f["rings"], f["lit"], f["barriers"], f["drops"], n, f["rest"]])
		if int(f["snd"].get("barrier_up", 0)) != 1 or int(f["snd"].get("barrier_pop", 0)) != 0:
			_fail("%s: 音 barrier_up %d 回（1 回）・barrier_pop %d 回（0 回）" % [tag, int(f["snd"].get("barrier_up", 0)), int(f["snd"].get("barrier_pop", 0))])
		if not box.has_area() or box.position.x < hearts.end.x - 0.5 or box.position.x > hearts.end.x + 16.0 or box.position.y < hearts.position.y - 1.0 or box.end.y > hearts.end.y + 1.0:
			_fail("%s: しるしの 箱 %s が ハートの 板（%s）の すぐ 右に ない" % [tag, box, hearts])
		if not (f["bad"] as Array).is_empty():
			_fail("%s: しるしの 箱 %s が ほかの ものに かさなる：%s" % [tag, box, f["bad"]])
		if not bool(f["thin"]) or float(f["open"]) < E3_OPEN_MIN or float(f["aspect"]) < E3_OPEN_MIN - 0.1 or float(f["wide"]) > 2.4:
			_fail("%s: 船の わが わに 見えない（細い わ だけ %s・ひらき %.2f・たて÷よこ %.2f：%.2f いじょう・はば 船の %.1f 倍：2.4 倍まで）" % [tag, f["thin"], f["open"], f["aspect"], E3_OPEN_MIN, f["wide"]])
	# F（B と くらべる もと）
	var ctl: Dictionary = await _e3_pool_run(0, where + " F")
	if bool(ctl.get("has_box", true)) or bool(ctl.get("has_rings", true)) or int(ctl.get("fizz", 1)) != 0:
		_fail("%s F: バリア 0 まいの い（胃）に しるしの 箱（%s）・わ（%s）・あわ（%d）が ある" % [where, ctl.get("has_box"), ctl.get("has_rings"), int(ctl.get("fizz", 0))])
	if not (ctl["uses"] as Array).is_empty() or (ctl["hurts"] as Array).size() != 3 or int(ctl.get("hurt_sig", 0)) != 3 or not bool(ctl["blink"]):
		_fail("%s F: 0 まい：いけに 3 回 入って ハートが へった 回数 %d（3 回。hurt_happened %d）・ちかちか %s（前の まま の はず）" % [where, (ctl["hurts"] as Array).size(), int(ctl.get("hurt_sig", 0)), ctl["blink"]])
	if int(ctl["snd"].get("hurt", 0)) != 3 or int(ctl["snd"].get("barrier_pop", 0)) != 0 or int(ctl["said_n"]) != 0:
		_fail("%s F: 0 まい：音 hurt %d（3）・barrier_pop %d（0）・バリアの ひとこと %d 回（0）" % [where, int(ctl["snd"].get("hurt", 0)), int(ctl["snd"].get("barrier_pop", 0)), ctl["said_n"]])
	# B・C
	var b: Dictionary = await _e3_pool_run(2, where + " B")
	var uses: Array = b["uses"]
	var hurts: Array = b["hurts"]
	if uses.size() != 2 or hurts.size() != 1 or int(b["hearts"]) != 2 or not bool(b["dmg"]) or bool(b["dmg_before"]):
		_fail("%s B: 2 まい：バリアを つかった 回数 %d（2）・ハートが へった 回数 %d（1：3 回め だけ）・のこりの ハート %d（2）・damage_taken 3 回めの 前 %s／あと %s" % [where,
			uses.size(), hurts.size(), b["hearts"], b["dmg_before"], b["dmg"]])
	if uses.size() == 2 and hurts.size() == 1 and (ctl["hurts"] as Array).size() == 3:
		var ch: Array = ctl["hurts"]
		if absf(float(uses[0]) - float(ch[0])) > 0.04 or absf(float(uses[1]) - float(ch[1])) > 0.04 or absf(float(hurts[0]) - float(ch[2])) > 0.04:
			_fail("%s B: バリアを つかう 秒 %s・ハートが へる 秒 %s が、0 まいの ときに ハートが へる 秒 %s と ちがう" % [where, uses, hurts, ch])
	if int(b["snd"].get("barrier_pop", 0)) != 2 or int(b["snd"].get("hurt", 0)) != 1:
		_fail("%s B: 音 barrier_pop %d 回（2）・hurt %d 回（1）" % [where, int(b["snd"].get("barrier_pop", 0)), int(b["snd"].get("hurt", 0))])
	if float(b["fizz_at"]) < 0.0 or float(b["fizz_at"]) > 0.2 or float(b["shake_at"]) < 0.0 or float(b["shake_at"]) > 0.25 or int(b["fizz_stray"]) > 0:
		_fail("%s B: いけに 入って あわが 出る まで %.2f 秒（0.2 まで）・しるしが ふるえる まで %.2f 秒（0.25 まで）・船の 子で ない あわ %d" % [where, b["fizz_at"], b["shake_at"], b["fizz_stray"]])
	# はじけの 大きさ（点検の あとで 足した）：つぶは 6 こ まで・画面で コースの つぶの 半分より 小さい、うすい わは 外の わの 1.3 倍まで・0.35 秒まで。
	# 前は つぶ 10 こ（半径 0.16〜0.24 m）が カメラの ほうへも とび、い（胃）の 近い カメラで 90〜100 px（船と 同じ）、わは はば 440 px
	_info("%s B: はじけ：つぶ %d こ・いちばん 大きい %.0f px（その コマの コースの つぶの %.2f 倍）、うすい わ %.0f px（外の わの %.2f 倍）・%.2f 秒" % [where,
		b.get("spark_n", 0), b.get("spark_px", 0.0), b.get("spark_rel", 0.0), b.get("pop_px", 0.0), b.get("pop_rel", 0.0), b.get("pop_life", 0.0)])
	if int(b.get("spark_n", 0)) < 3 or int(b.get("spark_n", 0)) > 6 or float(b.get("spark_rel", 9.0)) > 0.5:
		_fail("%s B: はじける つぶが 多い・大きい（%d こ：3〜6、画面で コースの つぶの %.2f 倍：0.5 まで。%.0f px）" % [where, b.get("spark_n", 0), b.get("spark_rel", 9.0), b.get("spark_px", 0.0)])
	if float(b.get("pop_rel", 0.0)) < 1.02 or float(b.get("pop_rel", 9.0)) > 1.3 or float(b.get("pop_life", 9.0)) > 0.35:
		_fail("%s B: はじける わが 大きい・長い（外の わの %.2f 倍：1.3 まで、%.2f 秒：0.35 まで。%.0f px）" % [where, b.get("pop_rel", 9.0), b.get("pop_life", 9.0), b.get("pop_px", 0.0)])
	var u: Dictionary = b["use0"]
	if u.is_empty():
		_fail("%s B: 1 回めに バリアを つかわなかった（つかった コマを 見られない）" % where)
		u = {"hearts": 3, "hurt_sig": 0, "rings": 1, "fx": 2, "inv": 1.5, "stun": 0.4, "speed": 10.0, "fx_mid": 2, "fx_end": 0, "away": 9.0, "blinked": false, "icon_lit": 1, "icon_pop": true, "hud_pops": 1}
	if int(u["hearts"]) != 3 or int(u["hurt_sig"]) != 0 or int(u["rings"]) != 1 or int(u["fx"]) < 2 or float(u["inv"]) < 1.4 or float(u["stun"]) < 0.3 or float(u["speed"]) < 8.0:
		_fail("%s B: つかった コマ：ハート %d（3）・hurt_happened %d（0）・わ %d 本（1）・はじけた わと つぶ %d（2 いじょう）・まもり %.2f 秒（1.5）・ひるみ %.2f 秒（0.4）・はじかれる はやさ %.1f（10）" % [where,
			u["hearts"], u["hurt_sig"], u["rings"], u["fx"], u["inv"], u["stun"], u["speed"]])
	if int(u["fx_mid"]) < 2 or int(u["fx_end"]) != 0 or float(u["away"]) < 2.0 or bool(u["blinked"]):
		_fail("%s B: つかった あと：0.2 秒の はじけた わと つぶ %d（2 いじょう）・0.5 秒 %d（0）・0.5 秒で はなれた きょり %.1f m（2 いじょう）・ちかちか %s（しない）" % [where, u["fx_mid"], u["fx_end"], u["away"], u["blinked"]])
	if int(u["icon_lit"]) != 1 or not bool(u["icon_pop"]) or int(u["hud_pops"]) != 1:
		_fail("%s B: つかった コマの しるし：緑 %d こ（1）・はじける しるし %s・はじけた 数 %d（1）" % [where, u["icon_lit"], u["icon_pop"], u["hud_pops"]])
	if int(b["sit_left"]) != 1 or int(b["sit_hearts"]) != 3:
		_fail("%s B: 1 まい つかった まま いけに 5 秒：のこり %d まい（1）・ハート %d（3）" % [where, b["sit_left"], b["sit_hearts"]])
	if float(b["box_gone"]) < 0.0 or float(b["box_gone"]) > 3.6 or float(b["box_gone"]) < 1.5:
		_fail("%s B: ぜんぶ つかった しるしの 箱が 消える まで %.2f 秒（1.5〜3.6）" % [where, b["box_gone"]])
	# C
	if int(b["said_n"]) != 1 or bool(b["said_in_pool"]) or bool(b["said_busy"]) or float(b["said_after_use"]) <= 0.0:
		_fail("%s C: ピコの ひとこと %d 回（1 回）・いけの 中で 言った %s・ほかの 文の 上に 言った %s・つかって から %.2f 秒" % [where, b["said_n"], b["said_in_pool"], b["said_busy"], b["said_after_use"]])
	var probs := EpisodeDB.text_problems(Level.BARRIER_SAVED_SAY)
	if Level.BARRIER_SAVED_SAY != E3_SAVED_TEXT or not probs.is_empty():
		_fail("%s C: ひとことの 文「%s」（きまり：%s）" % [where, Level.BARRIER_SAVED_SAY, probs])
	# C2・D：2 話の い（胃）、1 まい。つかって すぐ いけを 出る：いけの しらせ（2.5 秒）が 消える まで ひとことを またせる
	var d: Dictionary = await _e3_pool_run(1, where + " D", {"ep": true, "leave": true})
	if int(d["said_n"]) != 1 or bool(d["said_in_pool"]) or bool(d["said_busy"]) or float(d["said_after_warn"]) < 2.3:
		_fail("%s C: いけを すぐ 出た とき：ひとこと %d 回・ほかの 文の 上に 言った %s・いけの しらせから %.2f 秒（しらせの 2.5 秒が 消えて から）" % [where, d["said_n"], d["said_busy"], d["said_after_warn"]])
	if (d["uses"] as Array).size() != 1 or not (d["hurts"] as Array).is_empty() or not bool(d["no_damage"]) or not bool(d["cleared"]):
		_fail("%s D: バリアだけが まもって クリア：つかった %d 回・ハートが へった %d 回・cleared %s・no_damage %s（true の はず）" % [where, (d["uses"] as Array).size(), (d["hurts"] as Array).size(), d["cleared"], d["no_damage"]])
	# E
	await _e3_enemy_touch(where + " E")
	Game.unload_level()
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	Game.show_episode_select()
	await get_tree().process_frame


var _e3_hurts := 0
var _e3_cleared := []        # cleared の no_damage（うけた 回数だけ）

func _e3_on_hurt() -> void:
	_e3_hurts += 1


func _e3_on_cleared(_place: String, no_damage: bool) -> void:
	_e3_cleared.append(no_damage)


## い（胃）で いけに 3 回 入る（n ＝ もって きた バリア）。いちばん スタートに 近い いけ。
##  1 回め：まんなかに とめる → バリアを つかう か ハートが へる → 0.5 秒 とばされる まま → もどして 5 秒 いる → スタートへ 出て 1.5 秒
##  2 回め：入る → つかう か へる → スタートへ 出て 4 秒（しるしの 箱が 消える）
##  3 回め：入る → つかう か へる
## opts：ep（2 話の 場面）、leave（1 回めの あと いけに もどさず スタートで 6 秒 まち、そこで クリアする：2・3 回めは しない）
## 返す：uses・hurts（入って からの 秒）、hearts、dmg、snd、fizz_at、shake_at、use0（つかった コマの ようす）、sit_left・sit_hearts、box_gone、
##       said_n・said_in_pool・said_busy・said_after_use・said_after_warn、blink、has_box・has_rings、cleared・no_damage
func _e3_pool_run(n: int, tag: String, opts := {}) -> Dictionary:
	var lvl = await _e3_stomach(n, opts)
	var p = lvl.player
	var hud = Game.hud
	var leave := bool(opts.get("leave", false))
	for en in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(en):
			en.queue_free()
	_e3_hurts = 0
	_e3_cleared = []
	p.hurt_happened.connect(_e3_on_hurt)
	lvl.cleared.connect(_e3_on_cleared)
	var out := {"uses": [], "hurts": [], "fizz_at": -1.0, "shake_at": -1.0, "fizz_stray": 0, "use0": {}, "sit_left": -1, "sit_hearts": -1, "box_gone": -1.0,
		"blink_at": [], "said_n": 0, "said_in_pool": false, "said_busy": false, "said_after_use": -1.0, "said_after_warn": -1.0, "blink": false, "dmg_before": false,
		"cleared": false, "no_damage": false}
	var pools := _e3_pools(lvl)
	if pools.is_empty():
		_fail("%s: いけが ない（この しらべが 何も 見て いない）" % tag)
		return out
	var home: Vector3 = lvl.spawn_point
	var h: HazardPool = pools[0]
	for q in pools:
		if (q.global_position - home).length() < (h.global_position - home).length():
			h = q
	# はじめの ひとこと（hold）が いけの しらせを おくらせない ように、ひと場面が おわって ふきだしが あく まで スタートで まつ
	while lvl.elapsed < 3.0 or (Game.hud_busy() and lvl.elapsed < 14.0):
		await get_tree().physics_frame
	h._warn_cd = 0.0
	out["has_box"] = hud.get_node_or_null("BarrierBox") != null
	out["has_rings"] = p.get_node_or_null("BarrierRings") != null
	var e := {}
	_eg_count_sounds(e)
	var said0 := _said.size()
	var c: Vector3 = h.global_position
	var sb: ShipBarrier = ShipBarrier.of(p, false)
	var st := {"t": 0.0, "mode": "", "in_t": 0.0, "busy_prev": false, "pool_prev": false, "use_f": -1, "warn_f": -1}
	# 毎コマ 見る もの（mode："hold" ＝ いけの まんなかに とめる・"home" ＝ スタートに とめる・"free" ＝ さわらない）
	var step := func() -> void:
		# ひとことが 出る 前の コマの ようす（Level は 船より 先に うごく：前の コマの 船の pool_time を 見て 言う）。
		# ほかの 文は「まだ 0.1 秒より 長く 出て いる」で 見る（ちょうど 消える コマを まちがえない）
		var busy: bool = hud._msg_panel.visible and hud._msg_timer > 0.1
		var inpool: bool = p.pool_time > 0.0
		await get_tree().physics_frame
		st["t"] = float(st["t"]) + get_physics_process_delta_time()
		_eg_count_sounds(e)
		if st["mode"] == "hold" and p.hit_stun <= 0.0:   # はじかれた コマ（ひるみ）の うごきは 消さない
			p.global_position = c + Vector3.UP * 1.2
			p.velocity = Vector3.ZERO
		elif st["mode"] == "home":
			p.global_position = home + Vector3.UP * 1.2
			p.velocity = Vector3.ZERO
		if p.model != null and not p.model.visible:
			out["blink"] = true
			if (out["blink_at"] as Array).size() < 6:
				(out["blink_at"] as Array).append("%.2f（まもり %.2f）" % [float(st["t"]), p.invulnerable])
		# あわは 船の 子（その 場に のこさない）
		for ch in lvl.get_children():
			if String(ch.name).begins_with("Fizz") or String(ch.name).begins_with("PopSparks"):
				out["fizz_stray"] = int(out["fizz_stray"]) + 1
		_ef_burst_px(p, out)   # はじける つぶ・わの 画面での 大きさ（点検の あとで 足した。しらべは ファイルの おわり）
		for k in range(said0 + int(st.get("said_seen", 0)), _said.size()):
			var line := String(_said[k][1]).replace(T.WJ, "")
			if line == HazardPool.WARN_TEXT and int(st["warn_f"]) < 0:
				st["warn_f"] = int(_said[k][0])
			if line == E3_SAVED_TEXT:
				out["said_n"] = int(out["said_n"]) + 1
				out["said_in_pool"] = bool(out["said_in_pool"]) or inpool
				out["said_busy"] = bool(out["said_busy"]) or busy
				out["said_after_use"] = float(int(_said[k][0]) - int(st["use_f"])) / Engine.physics_ticks_per_second if int(st["use_f"]) >= 0 else -1.0
				out["said_after_warn"] = float(int(_said[k][0]) - int(st["warn_f"])) / Engine.physics_ticks_per_second if int(st["warn_f"]) >= 0 else -1.0
		st["said_seen"] = _said.size() - said0
	# いけに 入って、バリアか ハートが へる まで。入って からの 秒（だめなら −1）
	var soak := func(first: bool) -> float:
		var b0: int = p.barriers
		var h0: int = p.hearts
		st["mode"] = "hold"
		_e3_put(lvl, c)
		var t := 0.0
		while t < 8.0:
			await step.call()
			t += get_physics_process_delta_time()
			if first and sb != null:
				if float(out["fizz_at"]) < 0.0 and (sb.fizzing and int(_e3_fx(p)[1]) > 0):
					out["fizz_at"] = t
				if float(out["shake_at"]) < 0.0 and hud.barrier_shaking:
					for q in hud.barrier_parts():
						if bool(q["lit"]) and absf(float(q["dx"])) > 0.2:
							out["shake_at"] = t
			if p.barriers != b0:
				(out["uses"] as Array).append(t)
				if int(st["use_f"]) < 0:
					st["use_f"] = Engine.get_physics_frames()
				return t
			if p.hearts != h0:
				(out["hurts"] as Array).append(t)
				return t
		return -1.0
	# 1 回め
	await soak.call(true)
	if n > 0 and (out["uses"] as Array).size() == 1:
		var lit := 0
		var pop := false
		for q in hud.barrier_parts():
			lit += 1 if bool(q["lit"]) else 0
			pop = pop or bool(q["pop"])
		var fx0: Array = _e3_fx(p)
		var u := {"hearts": p.hearts, "hurt_sig": _e3_hurts, "rings": _e3_rings(p), "fx": int(fx0[0]), "inv": p.invulnerable, "stun": p.hit_stun,
			"speed": Vector2(p.velocity.x, p.velocity.z).length(), "icon_lit": lit, "icon_pop": pop, "hud_pops": hud.barrier_pops, "blinked": false}
		st["mode"] = "free"
		out["blink"] = false
		var t2 := 0.0
		while t2 < 0.5:
			await step.call()
			t2 += get_physics_process_delta_time()
			if not u.has("fx_mid") and t2 >= 0.2:
				u["fx_mid"] = int(_e3_fx(p)[0])
		u["fx_end"] = int(_e3_fx(p)[0])
		u["away"] = Vector2(p.global_position.x - c.x, p.global_position.z - c.z).length()
		if not leave:
			# まもりの 秒（1.5）の のこりも ちかちか しない（いけに もどして 見る）
			st["mode"] = "hold"
			_e3_put(lvl, c)
			while t2 < 1.6:
				await step.call()
				t2 += get_physics_process_delta_time()
		u["blinked"] = out["blink"]
		out["use0"] = u
	else:
		st["mode"] = "free"
		var t3 := 0.0
		while t3 < 0.5:
			await step.call()
			t3 += get_physics_process_delta_time()
	if leave:
		# すぐ 出る：スタートで 6 秒（ひとことは いけの しらせが 消えて から）、そこで クリア
		st["mode"] = "home"
		_e3_put(lvl, home)
		var t4 := 0.0
		while t4 < 6.0:
			await step.call()
			t4 += get_physics_process_delta_time()
		out["hearts"] = p.hearts
		out["dmg"] = lvl.damage_taken
		out["snd"] = (e.get("snd", {}) as Dictionary).duplicate()
		# ミッションを して いない 場面を テストが おえる：Game には わたさない（場面の おわりの 文の しらべ _check_says を よばない）
		if lvl.cleared.is_connected(Game._on_level_cleared):
			lvl.cleared.disconnect(Game._on_level_cleared)
		lvl.finish()
		var t5 := 0.0
		while t5 < 8.0 and _e3_cleared.is_empty():
			await get_tree().physics_frame
			t5 += get_physics_process_delta_time()
		out["cleared"] = not _e3_cleared.is_empty()
		out["no_damage"] = not _e3_cleared.is_empty() and bool(_e3_cleared[0])
		_info("%s: 1 まい・すぐ 出る：つかった %s 秒・ひとこと %d 回（つかって から %.2f 秒・いけの しらせから %.2f 秒・ほかの 文の 上 %s）・クリア no_damage %s" % [tag,
			out["uses"], out["said_n"], out["said_after_use"], out["said_after_warn"], out["said_busy"], _e3_cleared])
		return out
	# そのまま いけに 5 秒
	st["mode"] = "hold"
	_e3_put(lvl, c)
	var t6 := 0.0
	while t6 < 5.0:
		await step.call()
		t6 += get_physics_process_delta_time()
	out["sit_left"] = p.barriers
	out["sit_hearts"] = p.hearts
	# 出て 1.5 秒
	st["mode"] = "home"
	_e3_put(lvl, home)
	var t7 := 0.0
	while t7 < 1.5:
		await step.call()
		t7 += get_physics_process_delta_time()
	# 2 回め
	await soak.call(false)
	st["mode"] = "home"
	_e3_put(lvl, home)
	var t8 := 0.0
	while t8 < 4.0:
		await step.call()
		t8 += get_physics_process_delta_time()
		if float(out["box_gone"]) < 0.0 and n > 0 and p.barriers == 0 and not hud.hud_rects().has("barrier"):
			out["box_gone"] = t8
	out["dmg_before"] = lvl.damage_taken
	# 3 回め
	await soak.call(false)
	st["mode"] = "free"
	var t9 := 0.0
	while t9 < 1.0:
		await step.call()
		t9 += get_physics_process_delta_time()
	out["hearts"] = p.hearts
	out["dmg"] = lvl.damage_taken
	out["snd"] = (e.get("snd", {}) as Dictionary).duplicate()
	var sb_end: ShipBarrier = ShipBarrier.of(p, false)
	out["fizz"] = sb_end.fizz_made if sb_end != null else 0
	out["hurt_sig"] = _e3_hurts
	var lines := []
	for k in range(said0, _said.size()):
		lines.append("%.1f「%s」" % [float(int(_said[k][0]) - int(_said[said0][0])) / Engine.physics_ticks_per_second, String(_said[k][1]).replace(T.WJ, "").substr(0, 14)])
	_info("%s: 出た 文：%s・ちかちかの コマ %s" % [tag, lines, out["blink_at"]])
	_info("%s: %d まい：いけ（r%.0f）に 3 回：バリアを つかった 秒 %s・ハートが へった 秒 %s・のこりの ハート %d・あわ %.2f 秒／しるしの ふるえ %.2f 秒・つかった コマ %s・いすわり のこり %d まい・箱が 消える %.2f 秒・ひとこと %d 回（つかって から %.2f 秒・いけの 中 %s・ほかの 文の 上 %s）・音 %s・ちかちか %s" % [tag,
		n, h.radius, out["uses"], out["hurts"], p.hearts, out["fizz_at"], out["shake_at"], out["use0"], out["sit_left"], out["box_gone"], out["said_n"], out["said_after_use"], out["said_in_pool"], out["said_busy"],
		out["snd"], out["blink"]])
	return out


## てきに ふれた ときは バリアを つかわない：2 まい もって、見えて いる てきを 船の よこ 0.9 m に 置く（_check_open_safe と 同じ 置きかた。
## はじめの まもりが おわって、てきを 1.2 秒 見せて から）。ハートが 1 つ へり、バリア・わ・しるしは 2 の まま、音 barrier_pop は 鳴らない
func _e3_enemy_touch(tag: String) -> void:
	var lvl = await _e3_stomach(2, {})
	var p = lvl.player
	var hud = Game.hud
	var foe: Node3D = null
	for en in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(en):
			if foe == null and en.has_method("fair_touch") and en.fair_touch():
				foe = en
			else:
				en.queue_free()
	if foe == null:
		_fail("%s: てきが いない（この しらべが 何も 見て いない）" % tag)
		return
	var home: Vector3 = p.global_position
	var e := {}
	_eg_count_sounds(e)
	while p.opening_safe():
		foe.global_position = home + Vector3(0, 0, 30)
		p.global_position = home
		p.velocity = Vector3.ZERO
		await get_tree().physics_frame
		_eg_count_sounds(e)
	foe.recoil = 0.0
	p.invulnerable = 0.0
	var t := 0.0
	while t < 1.2:
		foe.global_position = p.global_position + (p.heading as Vector3) * 4.0
		p.global_position = home
		p.velocity = Vector3.ZERO
		await get_tree().physics_frame
		_eg_count_sounds(e)
		t += get_physics_process_delta_time()
	var h0: int = p.hearts
	var b0: int = p.barriers
	var in_pool := false
	t = 0.0
	while t < 3.0 and p.hearts == h0:
		var cx: Vector3 = get_viewport().get_camera_3d().global_transform.basis.x
		cx.y = 0.0
		foe.global_position = p.global_position + cx.normalized() * 0.9
		await get_tree().physics_frame
		_eg_count_sounds(e)
		in_pool = in_pool or p.pool_time > 0.0
		t += get_physics_process_delta_time()
	await get_tree().physics_frame
	_eg_count_sounds(e)
	var lit := 0
	for q in hud.barrier_parts():
		lit += 1 if bool(q["lit"]) else 0
	_info("%s: バリア %d まいで てきに ふれる：ハート %d → %d（%.2f 秒）・バリア %d・わ %d 本・しるし %d こ・音 hurt %d／barrier_pop %d・いけの 中 %s" % [tag, b0, h0, p.hearts, t, p.barriers, _e3_rings(p), lit, _eg_snd(e, "hurt"), _eg_snd(e, "barrier_pop"), in_pool])
	if b0 != 2 or in_pool:
		_fail("%s: しらべの 前に バリアが %d まい・いけの 中 %s（2 まい・いけの 外で ためす）" % [tag, b0, in_pool])
	if p.hearts != h0 - 1 or p.barriers != 2 or _e3_rings(p) != 2 or lit != 2 or _eg_snd(e, "hurt") != 1 or _eg_snd(e, "barrier_pop") != 0 or not lvl.damage_taken:
		_fail("%s: てきに ふれた とき：ハート %d → %d（1 つ へる）・バリア %d／わ %d 本／しるし %d こ（2 の まま）・音 hurt %d（1）／barrier_pop %d（0）・damage_taken %s" % [tag,
			h0, p.hearts, p.barriers, _e3_rings(p), lit, _eg_snd(e, "hurt"), _eg_snd(e, "barrier_pop"), lvl.damage_taken])


## 2 話の さいごの 場面（い（胃））の あとの はなしに、あつめた つぶの 1 ページ（設計 8 章の 文の とおり）：
##  1 データ：さいごの ページ・ピコ・文の きまりを 通る・話の データの きまり（validate）を 通る。前の ページが い（胃）の ねんえきを
##    言って いる（「ねんえき」を はじめて 聞く ページに しない：かべの さいぼうの ねんえき → きみが あつめた つぶも ねんえき）
##  2 画面：あとの はなしを ボタンで めくると その ページが 出て、文が 箱に 入る（fits）
func _check_eso_after() -> void:
	var where := "eso after"
	var ep := EpisodeDB.get_episode("ep02")
	var scenes: Array = ep["scenes"]
	var last: int = scenes.size() - 1
	var lines: Array = EpisodeDB.after_lines(ep, last, "")
	var idx := -1
	for i in lines.size():
		if String(lines[i].get("text", "")) == E3_AFTER_TEXT:
			idx = i
	var probs := EpisodeDB.text_problems(E3_AFTER_TEXT)
	var bad := EpisodeDB.validate()
	_info("%s: 2 話の さいごの あとの はなし %d ページ・つぶの ページは %d ページめ・文の きまり %s・話の きまり %s" % [where, lines.size(), idx + 1, probs, bad])
	if idx < 0 or idx != lines.size() - 1 or String(lines[idx].get("who", "")) != "pico":
		_fail("%s: 2 話の さいごの あとの はなしの さいごの ページが つぶの 文で ない（%d ページめ／%d ページ）" % [where, idx + 1, lines.size()])
		return
	if not probs.is_empty() or not bad.is_empty() or lines.size() > EpisodeDB.AFTER_LAST_PAGES:
		_fail("%s: 文の きまり %s・話の きまり %s・ページ %d（%d まで）" % [where, probs, bad, lines.size(), EpisodeDB.AFTER_LAST_PAGES])
	if idx < 1 or not String(lines[idx - 1].get("text", "")).contains("ねんえき"):
		_fail("%s: つぶの ページの 前の ページが ねんえきを 言って いない（話が つながらない）" % where)
	for i in scenes.size() - 1:
		for l in EpisodeDB.after_lines(ep, i, ""):
			if String(l.get("text", "")) == E3_AFTER_TEXT:
				_fail("%s: つぶの ページが さいごの 場面で ない ところ（場面 %d）にも ある" % [where, i])
	# 2
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	Game.start_episode("ep02", "after", last)
	var shown := []
	var fits := true
	var t := 0.0
	while t < 20.0 and Game.phase == "after":
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var scr = Game.screen()
		if not (scr is TalkScreen):
			continue
		var txt := String(scr._text.text).replace(T.WJ, "")
		if shown.is_empty() or String(shown[shown.size() - 1]) != txt:
			shown.append(txt)
			fits = fits and scr.fits()
		if not scr.locked():
			var fo := _focused_button(scr)
			if fo != null:
				fo.pressed.emit()
	var seen_at := -1
	for i in shown.size():
		if String(shown[i]).replace("\n", "") == E3_AFTER_TEXT.replace("\n", ""):
			seen_at = i
	_info("%s: 画面で めくった ページ %d・つぶの ページは %d ページめ・箱に 入る %s" % [where, shown.size(), seen_at + 1, fits])
	if shown.size() != lines.size() or seen_at != shown.size() - 1 or not fits:
		_fail("%s: あとの はなしの 画面：めくった ページ %d（%d）・つぶの ページ %d ページめ（さいご）・箱に 入る %s" % [where, shown.size(), lines.size(), seen_at + 1, fits])
	Game.show_episode_select()
	await get_tree().process_frame


## 話を 通しで 走る とき（場面の はじめに 1 回）：しょくどうで 船に ついた わの 数が、つぎの 場面（ハートの へる 場面）に
## とどいて いるか。なみの 場面では クリアの ときの わの 数を おぼえ、つぎの 場面で Level が うけとった 数・船の バリアと くらべる。
## なみの 場面を 遊ばなかった 走り（とおりみちを とばす・つづきから）は、trip の 数と うけとった 数が 同じか だけ 見る。
var _e3_ep_won := {}         # {"ep", "scene", "n"}：この 話の なみの 場面で とった わ
func _e3_episode_carry(id: String, lvl) -> void:
	if lvl.peristalsis != null:
		if not lvl.cleared.is_connected(_e3_ride_cleared):
			lvl.cleared.connect(_e3_ride_cleared.bind(id, Game.scene_index, lvl))
		return
	if lvl.is_pass():
		return
	var took: int = lvl.barrier_start
	var trip_n: int = int(Game.trip.get("barrier", -1))
	if not _e3_ep_won.is_empty() and String(_e3_ep_won["ep"]) == id and int(_e3_ep_won["scene"]) + 1 == Game.scene_index:
		var won: int = int(_e3_ep_won["n"])
		_e3_ep_won = {}
		_info("%s scene %d: しょくどうで とった バリア %d まい → %s で うけとった %d まい（trip から %s・trip %s）" % [id, Game.scene_index, won, lvl.stage_id, took, lvl.barrier_from_trip, Game.trip])
		if took != won or (won > 0 and not lvl.barrier_from_trip):
			_fail("%s scene %d: しょくどうで とった バリア %d まいが %s に とどかない（うけとった %d・trip %s）" % [id, Game.scene_index, won, lvl.stage_id, took, Game.trip])
		return
	var want: int = clampi(trip_n, 0, 2) if lvl.barrier_from_trip else 0
	if took > 0 or trip_n > 0:
		_info("%s scene %d: %s で うけとった バリア %d まい（しょくどうを 遊ばない 走り。trip %s・とばす %s）" % [id, Game.scene_index, lvl.stage_id, took, Game.trip, Game.skip_pass])
	if took != want or (trip_n > 0 and took != clampi(trip_n, 0, 2)):
		_fail("%s scene %d: %s が うけとった バリア %d まいが trip（%s）と 合わない" % [id, Game.scene_index, lvl.stage_id, took, Game.trip])


func _e3_ride_cleared(_place: String, _no_damage: bool, id: String, scene: int, lvl) -> void:
	if is_instance_valid(lvl) and lvl.peristalsis != null:
		_e3_ep_won = {"ep": id, "scene": scene, "n": int(lvl.peristalsis.barriers)}


# ================================================================ しょくどうの ミニゲーム：点検の あとの 直し（--pack=eso_game:<名前>）
#  lumps   なみの わに はこばれる かたまり（カルテ 2）は つかまった ところで ちぢんで 消える：つかまると すぐ ちぢみはじめる・
#          FoodLump.CARRY_GONE 秒 たったら 描かれない・ついた コマには どの かたまりも 描かれない
#  passed  とりのがした つぶは、ぶつかって 船が とまっても もどっても 消えた まま（はんぶん ぬけた 玉が 船の そばに のこらない・
#          もう とれない つぶが また こく ならない）。まだ とれる つぶは とまって いる あいだも そのまま 見える

## かたまりの 描かれて いる メッシュの かず（見えて いる MeshInstance3D。大きさが 0.02 倍より 小さい ものは 数えない）
func _ef_lump_drawn(lp: Node3D) -> int:
	var n := 0
	for mi in lp.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh != null and m.is_visible_in_tree() and m.global_transform.basis.get_scale().x > 0.02:
			n += 1
	return n


var _ef_l := {}

func _ef_lump_each(lvl, t: float) -> void:
	var peri = lvl.peristalsis
	if peri == null or lvl.finished:
		return
	var e := _ef_l
	var cam: Camera3D = lvl.get_viewport().get_camera_3d()
	var ship: Rect2 = Game.hud.ship_rect()
	# ついた コマの ための かたまり（probe の 走り だけ）：とびらの 30 m 手前で、もう 消えた かたまり 1 つを とびらの 3 m 手前の
	# かべぎわ（船の はんたいがわ）に はこばれて いない ものと して 置く。なみの わは 船の 9 m うしろなので、つく コマまで
	# つかまらない ＝ 描かれた まま つく（ふつうの 走りでは どの かたまりも つく 前に つかまって 消える）
	var pp: float = lvl.path.progress_at(lvl.player.global_position)
	if bool(e["probe"]) and e["probe_lp"] == null and pp > float(peri._goal_prog) - 30.0:
		var plp = peri.lumps[0]
		plp.carried = false
		plp.gone = false
		plp.visible = true
		plp.prog = float(peri._goal_prog) - 3.0
		plp.side = -4.0 if peri._side_of(lvl.player.global_position, pp) > 0.0 else 4.0
		e["probe_lp"] = plp
	if e["probe_lp"] != null:
		e["probe_drawn"] = _ef_lump_drawn(e["probe_lp"])
		e["probe_carried"] = bool(e["probe_lp"].carried)
	for lp in peri.lumps:
		if lp.gone:
			continue
		var id: int = lp.get_instance_id()
		var box: Rect2 = ViewBox.box_of(lp, cam) if _ef_lump_drawn(lp) > 0 else Rect2()
		# 描かれる 大きさ（m）：からだの ノードの 世界での 倍率（3 つの 軸の 平均：ぷるんの ゆれは 軸で 打ち消す）× 半径。
		# 画面の 高さ px では くらべない（船と カメラが 近づく ぶん、ちぢんで いても 大きく うつる）
		var bs: Vector3 = lp._body.global_transform.basis.get_scale()
		var size: float = (bs.x + bs.y + bs.z) / 3.0 * float(lp.radius)
		if not lp.carried:
			e["free_h"][id] = size
			continue
		if not e["since"].has(id):
			e["since"][id] = t
			e["n"] = int(e["n"]) + 1
		var age: float = t - float(e["since"][id])
		var h0: float = float(e["free_h"].get(id, 0.0))
		if age > FoodLump.CARRY_GONE + 0.05:
			e["late"] = int(e["late"]) + 1
			if _ef_lump_drawn(lp) > 0:
				e["late_drawn"] = int(e["late_drawn"]) + 1
				if e["late_at"] == "":
					e["late_at"] = "%.2f 秒（はこばれて %.2f 秒）：%s、船 %s" % [t, age, box, ship]
				if box.has_area() and box.intersects(ship):
					e["late_ship"] = int(e["late_ship"]) + 1
				e["late_px"] = maxf(float(e["late_px"]), box.size.y)
		elif size > h0 * 1.02 or (age >= FoodLump.CARRY_GONE * 0.6 and size > h0 * 0.6):
			e["grew"] = int(e["grew"]) + 1
			if e["grew_at"] == "":
				e["grew_at"] = "%.2f 秒（はこばれて %.2f 秒）：大きさ %.2f m（つかまる 前 %.2f m）" % [t, age, size, h0]


## なみの わに はこばれる かたまり：カルテ 2 の しょくどうを ← おしっぱなし と なにも おさない で 走り（だえき 0：3 回 おちる）、
## 毎コマ、はこばれて いる（carried）かたまりの 描かれた 形を 見る。前は なみの わの すぐ 前に 置きなおして いて、おちた あとの
## 船と ならんで とびらまで ころがり（← おしっぱなしで 2 つ、高さ 225 px）、ついた 絵に すけた かたまりが のこった。
## 3 本めの 走り（none+probe）は、つく コマに まだ つかまって いない かたまりを 1 つ とびらの 前に 置いて、ついた コマに
## 消える こと（Peristalsis.hide_lumps()）を 見る
func _check_eso_lumps() -> void:
	for mode in ["left", "none", "none+probe"]:
		var where := "eso lumps ep02:1 %s" % mode
		_ef_l = {"n": 0, "since": {}, "free_h": {}, "late": 0, "late_drawn": 0, "late_ship": 0, "late_px": 0.0, "late_at": "", "grew": 0, "grew_at": "",
			"probe": mode.ends_with("probe"), "probe_lp": null, "probe_drawn": -1, "probe_carried": false}
		var lvl = await _eg_ride("ep02", 1, mode.get_slice("+", 0), {"saliva": 0}, _ef_lump_each, 45.0)
		var e := _ef_l
		var peri = lvl.peristalsis
		var left := 0
		var left_at := ""
		for lp in peri.lumps:
			if _ef_lump_drawn(lp) > 0:
				left += 1
				left_at = "道 %.0f m・はこばれて %s" % [lp.prog, lp.carried]
		_info("%s: はこばれた かたまり %d こ（おちた %d 回）、ちぢんだ あとの コマ %d（描かれた %d・船の 四角に かかった %d・いちばん 高い %.0f px）、つかまって から ちぢまない コマ %d、ついた コマに 描かれた かたまり %d" % [where,
			e["n"], peri.falls, e["late"], e["late_drawn"], e["late_ship"], e["late_px"], e["grew"], left])
		if not lvl.finished or int(e["n"]) < 2 or int(e["late"]) < 120:
			_fail("%s: つかない か はこばれた かたまりが %d こ（2 こ いじょう）・見た コマが %d（しらべが 何も 見て いない）" % [where, e["n"], e["late"]])
			continue
		if int(e["late_drawn"]) > 0:
			_fail("%s: はこばれて %.2f 秒 たった かたまりが まだ 描かれて いる（%d コマ・船の 四角に かかった %d コマ・高さ %.0f px まで。%s）" % [where,
				FoodLump.CARRY_GONE + 0.05, e["late_drawn"], e["late_ship"], e["late_px"], e["late_at"]])
		if int(e["grew"]) > 0:
			_fail("%s: つかまった かたまりが ちぢまない（%d コマ。つかまる 前より 大きい か、%.2f 秒 たっても 6 わりより 大きい。%s）" % [where, e["grew"], FoodLump.CARRY_GONE * 0.6, e["grew_at"]])
		if left > 0:
			_fail("%s: ついた コマに かたまりが %d こ 描かれて いる（%s）" % [where, left, left_at])
		if bool(e["probe"]):
			_info("%s: とびらの 前に 置いた かたまり：つく 前の コマに 描かれた メッシュ %d（はこばれて %s）" % [where, e["probe_drawn"], e["probe_carried"]])
			if int(e["probe_drawn"]) <= 0 or bool(e["probe_carried"]):
				_fail("%s: とびらの 前に 置いた かたまりが つく 前の コマに 描かれて いない（しらべが 何も 見て いない）" % where)
	Game.unload_level()
	await get_tree().process_frame


var _ef_p := {}

func _ef_passed_each(lvl, t: float) -> void:
	var peri = lvl.peristalsis
	if peri == null or peri.beads == null or lvl.finished:
		return
	var e := _ef_p
	var b = peri.beads
	var pp: float = lvl.path.progress_at(lvl.player.global_position)
	if peri.bumps > 0 and float(e["bump_t"]) < 0.0:
		e["bump_t"] = t
		e["bump_m"] = pp
	var standing: bool = float(e["bump_t"]) >= 0.0 and not peri.riding
	if standing:
		e["back_m"] = maxf(float(e["back_m"]), float(e["bump_m"]) - pp)
	for i in b.items.size():
		var it: Dictionary = b.items[i]
		var st := int(it["state"])
		var sc: float = b.drawn_scale(i)
		if st == 2:
			if not (e["miss_t"] as Dictionary).has(i):
				(e["miss_t"] as Dictionary)[i] = t
			var age: float = t - float((e["miss_t"] as Dictionary)[i])
			if sc <= 0.01:
				(e["gone"] as Dictionary)[i] = true
			elif (e["gone"] as Dictionary).has(i) and e["bad"] == "":
				e["bad"] = "消えた つぶ（%.0f m）が %.2f 秒 あとに また 描かれた（大きさ %.2f・船は %.1f m）" % [it["m"], age, sc, pp]
			if sc > 0.01 and age > b.MISS_HOLD + b.MISS_SHRINK + 0.04 and e["bad"] == "":
				e["bad"] = "とりのがした つぶ（%.0f m）が %.2f 秒 たっても 描かれて いる（大きさ %.2f・こさ %.2f・船は %.1f m・なみの 上 %s）" % [it["m"], age, sc, b.drawn_alpha(i), pp, peri.riding]
			if sc > 0.01 and b.drawn_alpha(i) < 0.99 and e["bad"] == "":
				e["bad"] = "とりのがした つぶ（%.0f m）が あみめで うすく なった（こさ %.2f）" % [it["m"], b.drawn_alpha(i)]
			# 船が とまって いる あいだ、すぐ そば（道の 3 m いない）に ある とりのがした つぶ：描かれて いない コマを 数える
			if standing and absf(pp - float(it["m"])) < b.FADE_BACK and sc <= 0.01:
				e["stand_gone"] = int(e["stand_gone"]) + 1
		elif st == 0 and standing and float(it["m"]) - pp < 8.0:
			# まだ とれる つぶ（船の 前 8 m いない）は とまって いる あいだも そのまま
			e["ahead"] = int(e["ahead"]) + 1
			if (sc < 0.99 or b.drawn_alpha(i) < 0.99) and e["bad"] == "":
				e["bad"] = "まだ とれる つぶ（%.0f m）が とまった 船の 前で うすい・小さい（大きさ %.2f・こさ %.2f）" % [it["m"], sc, b.drawn_alpha(i)]


## とりのがした つぶと とまった 船：ep03 の しょくどう（だん 2）を なにも おさずに、しらべの コースで。まんなかの ひも 5 つ、
## みぎの レーンに つぶ 2 つ（88・94 m）と 大きい つぶ（99 m。わ つき）、まんなかの あわ（101 m）、その 先の まんなかに つぶ 2 つ。
## まんなかの 船は みぎの レーンの 3 つを とりのがし（大きい つぶは ぶつかる 0.1 秒 前）、あわに ぶつかって とまり、はじかれて もどる。
## 前は とりのがした つぶを 船からの きょりで あみめに して いた：とまった 船の すぐ うしろに はんぶん ぬけた 大きな 玉が のこり、
## もどった 船の 前で また こく なった（もう とれない）。いまは とれなく なって 0.2 秒で ちぢんで 消え、もどらない
func _check_eso_passed() -> void:
	var where := "eso passed"
	var sets := {"course": [{"m": 40.0, "beads": [0, 0, 0, 0, 0]}, {"m": 88.0, "beads": [1, 1]}, {"m": 99.0, "big": 1}, {"m": 101.0, "bubble": 0},
		{"m": 105.0, "beads": [0, 0]}], "lumps": 0}
	_ef_p = {"bump_t": -1.0, "bump_m": 0.0, "back_m": 0.0, "miss_t": {}, "gone": {}, "bad": "", "stand_gone": 0, "ahead": 0}
	var lvl = await _eg_ride("ep03", 1, "none", sets, _ef_passed_each, 14.0)
	var e := _ef_p
	var peri = lvl.peristalsis
	_info("%s: ぶつかった %d 回（%.1f m で。もどった %.1f m）、とりのがした %d こ（消えた %d こ）、とまった 船の そばで 消えて いた コマ %d、とまった 船の 前の とれる つぶを 見た コマ %d" % [where,
		peri.bumps, e["bump_m"], e["back_m"], (e["miss_t"] as Dictionary).size(), (e["gone"] as Dictionary).size(), e["stand_gone"], e["ahead"]])
	if peri.bumps != 1 or (e["miss_t"] as Dictionary).size() != 3 or int(e["stand_gone"]) < 20 or int(e["ahead"]) < 20:
		_fail("%s: しらべが 見たい ところを 見て いない（ぶつかった %d 回：1、とりのがした %d こ：3、とまった 船の そばの コマ %d：20 いじょう、前の つぶの コマ %d：20 いじょう）" % [where,
			peri.bumps, (e["miss_t"] as Dictionary).size(), e["stand_gone"], e["ahead"]])
	if e["bad"] != "":
		_fail("%s: %s" % [where, e["bad"]])
	if (e["gone"] as Dictionary).size() != 3:
		_fail("%s: とりのがした つぶ 3 こ の うち 消えたのは %d こ" % [where, (e["gone"] as Dictionary).size()])
	Game.unload_level()
	await get_tree().process_frame


## バリアを つかった ときの はじけ（船の 子 "PopSparks…" の つぶ・"BarrierRings" の 子 "Pop" の わ）の 画面での 大きさを out に ためる
## （_e3_pool_run が 毎コマ よぶ）：spark_n ＝ いちどに 出て いる つぶの かず、spark_px ＝ つぶの 直径の いちばん 大きい px、
## spark_rel ＝ その コマに 船の ところへ コースの つぶ（半径 RideBeads.R）を 置いた ときの 直径 px との 比、pop_px ＝ はじける わの はば px、
## pop_rel ＝ わの 半径 ÷ 外の わの 半径（ShipBarrier.RADII[1]）、pop_life ＝ はじける わが 見えて いた 秒
func _ef_burst_px(p, out: Dictionary) -> void:
	var cam: Camera3D = p.get_viewport().get_camera_3d()
	if cam == null:
		return
	var right := cam.global_basis.x
	var ship: Vector3 = p.global_position + Vector3.UP * ShipBarrier.HEIGHT
	if cam.is_position_behind(ship):
		return
	var bead_px: float = cam.unproject_position(ship + right * RideBeads.R).distance_to(cam.unproject_position(ship - right * RideBeads.R))
	for ch in p.get_children():
		if String(ch.name).begins_with("PopSparks") and not ch.is_queued_for_deletion():
			var n := 0
			for sn in ch.get_children():
				if not (sn is MeshInstance3D) or not (sn as MeshInstance3D).is_visible_in_tree():
					continue
				n += 1
				var at: Vector3 = (sn as Node3D).global_position
				var r: float = (sn as Node3D).global_transform.basis.get_scale().x * ((sn as MeshInstance3D).mesh as SphereMesh).radius
				var d := 9999.0
				if not cam.is_position_behind(at):
					d = cam.unproject_position(at + right * r).distance_to(cam.unproject_position(at - right * r))
				out["spark_px"] = maxf(float(out.get("spark_px", 0.0)), d)
				out["spark_rel"] = maxf(float(out.get("spark_rel", 0.0)), d / maxf(bead_px, 1.0))
			out["spark_n"] = maxi(int(out.get("spark_n", 0)), n)
	var root = p.get_node_or_null("BarrierRings")
	var popping := false
	if root != null:
		for c in root.get_children():
			if String(c.name).begins_with("Pop") and c is MeshInstance3D and not c.is_queued_for_deletion() and (c as MeshInstance3D).is_visible_in_tree():
				popping = true
				var rr: float = ((c as MeshInstance3D).mesh as TorusMesh).outer_radius * (c as Node3D).global_transform.basis.get_scale().x
				out["pop_rel"] = maxf(float(out.get("pop_rel", 0.0)), rr / float(ShipBarrier.RADII[1]))
				var at2: Vector3 = (c as Node3D).global_position
				if not cam.is_position_behind(at2):
					out["pop_px"] = maxf(float(out.get("pop_px", 0.0)), cam.unproject_position(at2 + right * rr).distance_to(cam.unproject_position(at2 - right * rr)))
	if popping:
		out["pop_now"] = float(out.get("pop_now", 0.0)) + get_physics_process_delta_time()
		out["pop_life"] = maxf(float(out.get("pop_life", 0.0)), float(out["pop_now"]))
	else:
		out["pop_now"] = 0.0


## 点検 5：なみの しょくどうの ピコの ひとことは、出て いる あいだ 置き場を かえない。
## 前は はじめの ひとことが タッチで 5.5 秒に 3 か所（上の まんなか → 右の まんなか → 下）、キーで 2 か所、よこへ うごかす 子は
## 6.5 秒に 4〜7 か所：場面の はじめの 1.3 秒は はしりだした 船が 画面の 下の まんなか（ふきだしの いつもの 置き場）に うつって
## いて ふきだしが ほかへ にげ、船が 上がると もどり、船が レーンを かえる たびに いったり きたり した。
## いま（hud.gd の _msg_sticky・level.gd の msg_sticky）：なみの 場面の ふきだしは、船が よこに うごける はば ぜんぶを よけて
## えらんだ 置き場から うごかない。はじめの ひとことは 上（題の 下）に 1 行で 出て、消えるまで そこに いる。あとの ひとこと
## （船が 上がって から）は 下に 出て、ぶつかって おちた 船が 下へ うつった とき だけ 1 回 上へ うつる。
## 走り：2 話・3 話 × キー・タッチ × 何も しない・よこへ うごかす（点検の 役と 同じ 入力）・自動操縦。乱数・セーブ・だえきは きめる。
## 読むのは 出て いる ふきだしの 箱と 字（フラグでは ない）
const _EF_LINE_STEER := [["", 1.0], ["move_right", 0.5], ["", 0.5], ["move_left", 1.0], ["", 0.5], ["move_right", 1.0], ["", 0.5], ["move_left", 0.5], ["", 99.0]]

func _ef_line_run(ep_id: String, scene: int, touch: bool, mode: String, secs: float) -> Dictionary:
	seed(20261217)
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "on" if touch else "off")
	SaveData.data["steer_guide_seen"] = true
	Game.test_overrides = {"saliva": 0}
	Game.start_episode(ep_id, "scene", scene)
	Game.test_overrides = {}
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var hud = Game.hud
	var view := get_viewport().get_visible_rect().size
	var out := {"lines": [], "bumps": lvl.peristalsis.bumps, "gap": INF}
	var t := 0.0
	var cur := ""          # いま 出て いる 文
	var at := Vector2.INF  # その 文の いまの 位置
	var step := 0
	var step_t := 0.0
	var held := ""
	var off_t := 99.0      # 船が なみから おちて いた さいごの コマからの 秒
	var said_next := 8.0
	var said_n := 0
	while t < secs and not lvl.finished:
		if mode == "steer":
			while step < _EF_LINE_STEER.size() and step_t >= float(_EF_LINE_STEER[step][1]):
				step_t -= float(_EF_LINE_STEER[step][1])
				step += 1
			var want: String = _EF_LINE_STEER[step][0] if step < _EF_LINE_STEER.size() else ""
			if want != held:
				if held != "":
					Input.action_release(held)
				if want != "":
					Input.action_press(want)
				held = want
		elif mode == "pilot":
			Autopilot.drive(lvl, get_tree())
			# 船が 上がった あとの ひとこと：しらべが 4 秒ごとに 3 秒の ひとことを 言う（ゲームの 言う 道 Game.say。置き場は 本物が えらぶ）
			if t >= said_next and not hud.is_busy():
				said_next = t + 4.0
				said_n += 1
				Game.say("しらべの ひとこと %d ばんめ。" % said_n, 3.0)
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		step_t += dt
		# はじめの のる 前（船が まだ なみに つかまって いない）は「おちた」に 数えない
		off_t = 0.0 if (not lvl.peristalsis.riding and lvl.peristalsis.bumps > 0) else off_t + dt
		var up: bool = hud._msg_panel.visible and hud._msg_panel.modulate.a > 0.05
		var tx: String = hud._msg_label.text if up else ""
		if tx != cur:
			cur = tx
			at = Vector2.INF
			if tx != "":
				(out["lines"] as Array).append({"text": tx, "from": t, "to": t, "moves": 0, "calm": 0, "places": [], "low": false, "rows": 0, "on_ship": 0,
					"late": lvl.finished or lvl.camera.ride < 0.99})   # late ＝ とびらの 前で カメラが 下がって から（ついた ひとこと）
		if tx == "":
			continue
		var ln: Dictionary = (out["lines"] as Array).back()
		ln["to"] = t
		# 置き場は ふきだしの 箱（出る ときの ぽんと ふくらむ 0.18 秒の 大きさは 入れない）
		var r := Rect2(hud._msg_panel.position, hud._msg_panel.size)
		var ship: Rect2 = hud._ship_rect()
		if ship.has_area() and r.intersects(ship):
			ln["on_ship"] = int(ln["on_ship"]) + 1
		# 下の ふきだしと、なみに のった 船の 四角（よゆう こみ）の あいだ
		if ship.has_area() and off_t > 0.8 and r.end.y >= view.y - HudScreen.MSG_EDGE - 1.0 and lvl.camera.ride >= 0.99:
			out["gap"] = minf(float(out["gap"]), r.position.y - (ship.end.y + HudScreen.MSG_SHIP_PAD))
		if at == Vector2.INF or r.position.distance_to(at) > 2.0:
			if at == Vector2.INF:
				ln["low"] = r.end.y >= view.y - HudScreen.MSG_EDGE - 1.0
				ln["rows"] = hud.msg_live_lines()
				ln["riding"] = off_t > 0.8
			else:
				ln["moves"] = int(ln["moves"]) + 1
				if off_t > 0.8:
					ln["calm"] = int(ln["calm"]) + 1   # なみに のった まま うごいた
			at = r.position
			(ln["places"] as Array).append("%.2f 秒 (%.0f,%.0f %.0f×%.0f)%s" % [t, r.position.x, r.position.y, r.size.x, r.size.y, "" if off_t > 0.8 else "・おちて %.2f 秒" % off_t])
	if held != "":
		Input.action_release(held)
	lvl.player.autopilot_target = Vector3.INF
	out["bumps"] = lvl.peristalsis.bumps
	return out


func _check_eso_first_line() -> void:
	for c in [["ep02", 1], ["ep03", 1]]:
		for touch in [false, true]:
			for mode in ["none", "steer", "pilot"]:
				var where := "eso first line %s:%d %s・%s" % [c[0], c[1], "タッチ" if touch else "キー", {"none": "何も しない", "steer": "よこへ うごかす", "pilot": "自動操縦"}[mode]]
				var o: Dictionary = await _ef_line_run(c[0], c[1], touch, mode, 21.0 if mode == "pilot" else 12.0)
				var lines: Array = o["lines"]
				if lines.is_empty():
					_fail("%s: 12 秒の あいだ ピコの ひとことが 出ない" % where)
					continue
				var ln: Dictionary = lines[0]
				var worst := 0
				for l in lines:
					worst = maxi(worst, int(l["moves"]))
				var low_n := 0
				for l in lines:
					low_n += 1 if bool(l["low"]) else 0
				_info("%s:「%s」%.2f〜%.2f 秒・%d 行・置き場 %d か所 %s、ひとこと ぜんぶで %d つ（下に 出た %d つ・いちばん うごいた ひとことで %d 回）・ぶつかった %d 回" % [where,
					String(ln["text"]).replace("\u2060", ""), ln["from"], ln["to"], ln["rows"], int(ln["moves"]) + 1, ln["places"], lines.size(), low_n, worst, o["bumps"]])
				if mode == "pilot":
					if lines.size() < 4 or low_n < 3:
						_fail("%s: 船が 上がった あとの ひとこと（しらべが 言う 3 つ）が 画面の 下に 出ない（ひとこと %d つ・下に 出た %d つ）" % [where, lines.size(), low_n])
					# 下の ふきだしは なみに のった 船の 四角（よゆう こみ）から 6 px いじょう 下（船が ゆれても ふさがらない）
					_info("%s: 下の ふきだしと 船の 四角（よゆう こみ）の あいだ いちばん せまい %.0f px" % [where, o["gap"]])
					if float(o["gap"]) < 6.0:
						_fail("%s: 下の ふきだしが なみに のった 船の 四角に 近い（あいだ %.0f px：6 いじょう。船が ゆれると ふさがって ふきだしが うつる）" % [where, o["gap"]])
				if float(ln["from"]) > 0.5:
					_fail("%s: はじめの ひとことが %.2f 秒に 出た（0.5 秒まで）" % [where, ln["from"]])
				if int(ln["rows"]) != 1 or int(ln["moves"]) != 0:
					_fail("%s: はじめの ひとことが 1 行で ない か、出て いる あいだに うごいた（%d 行・%d 回）%s" % [where, ln["rows"], ln["moves"], ln["places"]])
				for l in lines:
					if int(l["on_ship"]) > 0:
						_fail("%s: ふきだしが 船に %d コマ かかった「%s」" % [where, l["on_ship"], l["text"]])
					if int(l["moves"]) > 1:
						_fail("%s: ひとことが 出て いる あいだに 置き場を %d 回 かえた（1 回まで）「%s」%s" % [where, l["moves"], l["text"], l["places"]])
					if int(l["calm"]) > 0:
						_fail("%s: 船が なみに のった まま ふきだしが うごいた（%d 回）「%s」%s" % [where, l["calm"], l["text"], l["places"]])
					# なみに のって いる あいだに 出た あとの ひとこと（はじめの 3 秒より あと）は 画面の 下
					if l != ln and bool(l.get("riding", false)) and float(l["from"]) > 3.0 and not bool(l["late"]) and not bool(l["low"]):
						_fail("%s: なみの 上で 出た ひとことが 画面の 下で ない「%s」%s" % [where, l["text"], l["places"]])
	SaveData.set_setting("touch", "off")
	Game.unload_level()
	await get_tree().process_frame


## 点検 4：コースの 線を 知らない 子（見て とる 子：tests/sight_pilot.gd）が、バリア 1 まいめを なみのりの どこで とるか。
## 自動操縦・おそい 子は コースの 手本の 線を おうので、「まんなか までに わが 1 本」は その 2 人でしか たしかめて いなかった。
##  1 見て とる 子（おくれ 0.5 秒・よこ 6 m/s・ずれ ±0.5 m）：たね 1〜5 の どれも、バリア 1 まいめを 道の SIGHT_BY（70 %）より 前に とる。
##    ハートは へらない・かならず つく
##  2 おそい 見て とる 子（おくれ 0.8 秒・よこ 5 m/s・ずれ ±0.7 m：おそい 子と 同じ）：バリア 1 まい いじょう（どこで とるかは 書きとめる だけ）
##  3 もうすぐの しるし：つぎの しるしまで Peristalsis.MARK_NEAR 点 いない の あいだ、棒の その しるし（bar_parts() の "k"：描く 倍）が
##    ふくらんで は ちぢむ（1.15 倍 いじょうに なる・0.1 いじょう うごく）。それより 前と、とった あと（はずみが おわって から）は 1 倍の まま
## 走り：2 話・3 話 × たね 1〜5（乱数・セーブ・だえき 0 は きめる）。読むのは peristalsis の 点・バリア・棒の 描く もの と 船の 道の m
const SightPilot := preload("res://tests/sight_pilot.gd")
const SIGHT_BY := 0.70

func _ef_sight_run(ep_id: String, scene: int, who: String, seed_n: int, sets := {}) -> Dictionary:
	seed(20261217)
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "off")
	var s2 := {"saliva": 0}
	s2.merge(sets, true)
	Game.test_overrides = s2
	Game.start_episode(ep_id, "scene", scene)
	Game.test_overrides = {}
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	var peri = lvl.peristalsis
	var sp = SlowPilot.new(seed_n)
	if who == "sight":
		sp = SightPilot.new(seed_n)
	elif who == "sight_slow":
		sp = SightPilot.new(seed_n, 0.8, 5.0, 0.7)
	var from: float = lvl.path.progress_at(lvl.player.global_position)
	var to := float(peri._cardia.get("prog", Peristalsis.PATH_M))
	# near_n ＝ もうすぐの コマ、near_hi／near_lo ＝ その あいだの しるしの 倍、far_bad ＝ もうすぐで ないのに 1 倍で ない コマ
	var out := {"won_at": -1.0, "won2_at": -1.0, "near_at": -1.0, "hurt": false, "near_n": 0, "near_hi": 0.0, "near_lo": 9.0, "far_bad": 0, "far_n": 0, "won_t": -1.0}
	var hearts0: int = lvl.player.hearts
	var t := 0.0
	while t < 60.0 and not lvl.finished:
		sp.step(lvl, get_physics_process_delta_time())
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var k: float = (lvl.path.progress_at(lvl.player.global_position) - from) / maxf(to - from, 1.0)
		if peri.barriers >= 1 and float(out["won_at"]) < 0.0:
			out["won_at"] = k
			out["won_t"] = t
		if peri.barriers >= 2 and float(out["won2_at"]) < 0.0:
			out["won2_at"] = k
		if peri.points >= int(peri.marks[0]) - Peristalsis.MARK_NEAR and float(out["near_at"]) < 0.0:
			out["near_at"] = k
		if lvl.player.hearts < hearts0 or lvl.damage_taken:
			out["hurt"] = true
		# 1 つめの しるしの 描く 倍
		var m0: Dictionary = (peri.bar_parts()["marks"] as Array)[0]
		var near_now: bool = peri.barriers == 0 and peri.points >= int(peri.marks[0]) - Peristalsis.MARK_NEAR and peri.points < int(peri.marks[0])
		if near_now:
			out["near_n"] = int(out["near_n"]) + 1
			out["near_hi"] = maxf(float(out["near_hi"]), float(m0["k"]))
			out["near_lo"] = minf(float(out["near_lo"]), float(m0["k"]))
		elif peri.barriers == 0 or t > float(out["won_t"]) + 1.0:
			out["far_n"] = int(out["far_n"]) + 1
			if absf(float(m0["k"]) - 1.0) > 0.001:
				out["far_bad"] = int(out["far_bad"]) + 1
	sp.release()
	out.merge({"done": lvl.finished, "t": t, "points": peri.points, "max": peri.points_max, "marks": peri.marks.duplicate(), "barriers": peri.barriers,
		"bumps": peri.bumps, "falls": peri.falls, "got": peri.beads.got, "big": peri.beads.big_got, "strings": peri.beads.strings_whole})
	return out


func _check_eso_sight() -> void:
	var where := "eso sight"
	for c in [["ep02", 1], ["ep03", 1]]:
		for who in ["sight", "sight_slow", "slow"]:
			var name: String = {"sight": "見て とる 子", "sight_slow": "おそい 見て とる 子", "slow": "おそい 子（手本の 線）"}[who]
			var ats := []
			var pts := []
			for sd in [1, 2, 3, 4, 5]:
				var r: Dictionary = await _ef_sight_run(c[0], c[1], who, sd)
				var tag := "%s %s:%d %s たね %d" % [where, c[0], c[1], name, sd]
				ats.append(roundi(float(r["won_at"]) * 100.0))
				pts.append(int(r["points"]))
				_info("%s: %d／%d 点（つぶ %d・ひも %d・大つぶ %d）・バリア %d まい（1 まいめ 道の %.0f %%・しるしの %d 点 手前 %.0f %%・2 まいめ %.0f %%）・ぶつかった %d・%.1f 秒、もうすぐの コマ %d（しるしの 倍 %.2f〜%.2f）・ほかの コマ %d（1 倍で ない %d）" % [tag,
					r["points"], r["max"], r["got"], r["strings"], r["big"], r["barriers"], float(r["won_at"]) * 100.0, Peristalsis.MARK_NEAR, float(r["near_at"]) * 100.0,
					float(r["won2_at"]) * 100.0, r["bumps"], r["t"], r["near_n"], r["near_lo"], r["near_hi"], r["far_n"], r["far_bad"]])
				if not r["done"] or bool(r["hurt"]):
					_fail("%s: つかない か ハートが へった" % tag)
					continue
				if int(r["barriers"]) < 1:
					_fail("%s: バリアを 1 まいも とれない（%d／%d 点・しるし %s）" % [tag, r["points"], r["max"], r["marks"]])
				elif who == "sight" and float(r["won_at"]) >= SIGHT_BY:
					_fail("%s: バリア 1 まいめが 道の %.0f %%（%.0f %% より 前に）" % [tag, float(r["won_at"]) * 100.0, SIGHT_BY * 100.0])
				# 3 もうすぐの しるし
				if int(r["near_n"]) < 12 or int(r["far_n"]) < 200:
					_fail("%s: しらべが もうすぐの ところを 見て いない（もうすぐの コマ %d：12 いじょう、ほかの コマ %d：200 いじょう）" % [tag, r["near_n"], r["far_n"]])
				elif float(r["near_hi"]) < 1.15 or float(r["near_hi"]) - float(r["near_lo"]) < 0.1:
					_fail("%s: しるしまで %d 点 いない なのに 棒の しるしが ふくらまない（倍 %.2f〜%.2f：1.15 いじょう・0.1 いじょう うごく）" % [tag, Peristalsis.MARK_NEAR, r["near_lo"], r["near_hi"]])
				if int(r["far_bad"]) > 0:
					_fail("%s: もうすぐで ない のに 棒の しるしが ふくらんで いる（%d コマ）" % [tag, r["far_bad"]])
			_info("%s %s:%d %s: バリア 1 まいめ 道の %s %%、点 %s" % [where, c[0], c[1], name, ats, pts])
	Game.unload_level()
	await get_tree().process_frame


## 点検 13：2 つめの 大きい つぶの かけ（_check_eso_dare は 1 つめ だけを 見て いた）。
## 2 つめの 大きい つぶ（コースから 読む：2 話 154 m・3 話 157 m、みぎの レーン）の 13 m 手前まで 自動操縦で 行き、そこから 26 m 先まで
## その レーンに いつづける（1 つめの しらべと 同じ はば）。
##  1 大きい つぶは とれる（大きい つぶの 数が 1 ふえる）
##  2 だん 2 から：先の あわ（14〜15 m 先の 同じ レーン）に 1 回 ぶつかって 3 点 こぼす（とりに 出たら もどる、の かけ）
##    だん 1：その 26 m に じゃまものは 無い（ぶつからない）
func _check_eso_dare_far() -> void:
	var where := "eso dare far"
	for c in [["ep02", 1, 1], ["ep03", 1, 2]]:
		_eg_s = _eg_s_new()
		_eg_s["far"] = {"m": -1.0, "side": 0.0, "held": false, "big0": 0, "big": false, "bumps0": 0, "bumps": 0, "bump_m": -1.0, "spills0": 0, "end": false}
		var far := func(l, t: float) -> void:
			_eg_spill_each(l, t)
			var pe = l.peristalsis
			var pp: float = l.path.progress_at(l.player.global_position)
			var sd: float = pe._side_of(l.player.global_position, pp)
			var st: Dictionary = _eg_s["far"]
			if float(st["m"]) < 0.0:
				var bigs: Array = []
				for it in pe.beads.items:
					if bool(it["big"]):
						bigs.append(it)
				bigs.sort_custom(func(a, b): return float(a["m"]) < float(b["m"]))
				st["m"] = float(bigs[1]["m"])
				st["side"] = float(bigs[1]["side"])
			var m: float = st["m"]
			if pp < m - 13.0:
				Autopilot.drive(l, get_tree())
				return
			if not bool(st["held"]):
				st["held"] = true
				l.player.autopilot_target = Vector3.INF
				st["big0"] = pe.beads.big_got
				st["bumps0"] = pe.bumps
				st["spills0"] = (_eg_s["spill_pts"] as Array).size()
			var act := "move_right" if float(st["side"]) > 0.0 else "move_left"
			var short: bool = sd < float(st["side"]) - 0.1 if float(st["side"]) > 0.0 else sd > float(st["side"]) + 0.1
			if pp < m + 26.0 and short and pe.bumps == int(st["bumps0"]):
				Input.action_press(act)
			else:
				Input.action_release(act)
			if pp < m + 11.0:
				st["big"] = pe.beads.big_got > int(st["big0"])
			if pp < m + 31.0:
				st["bumps"] = pe.bumps - int(st["bumps0"])
				if int(st["bumps"]) > 0 and float(st["bump_m"]) < 0.0:
					st["bump_m"] = pp
			else:
				st["end"] = true
		var lvl = await _eg_ride(c[0], c[1], "none", {}, far, 16.0)
		for a in ["move_left", "move_right"]:
			Input.action_release(a)
		var st: Dictionary = _eg_s["far"]
		var pts: Array = (_eg_s["spill_pts"] as Array).slice(int(st["spills0"]))
		_info("%s %s（だん %d）: 2 つめの 大きい つぶ %.0f m・よこ %.1f m：とれた %s・その 先 31 m までに ぶつかった %d 回（%.0f m）・レーンに 出て から こぼした 点（しらべの 先の ぶんも）%s" % [where, c[0], c[2], st["m"], st["side"],
			st["big"], st["bumps"], st["bump_m"], pts])
		if not bool(st["held"]) or not bool(st["end"]):
			_fail("%s: %s で しらべが 2 つめの 大きい つぶの 先まで 行かない（%.0f m）" % [where, c[0], st["m"]])
			continue
		if not bool(st["big"]):
			_fail("%s: %s で レーンへ 出ても 2 つめの 大きい つぶが とれない" % [where, c[0]])
		if int(c[2]) >= 2:
			var first: Array = pts[0] if not pts.is_empty() else [0, 0]
			if int(st["bumps"]) != 1 or float(st["bump_m"]) < float(st["m"]) + 10.0 or float(st["bump_m"]) > float(st["m"]) + 19.0 or int(first[0]) - int(first[1]) != 3:
				_fail("%s: だん %d で 2 つめの 大きい つぶの レーンに いつづけた 船が 先の あわに ぶつからない・3 点 こぼさない（ぶつかった %d 回・%.0f m・点 %s）" % [where, c[2], st["bumps"], st["bump_m"], pts])
		elif int(st["bumps"]) != 0:
			_fail("%s: だん 1 で 2 つめの 大きい つぶの 先に じゃまものが ある（ぶつかった %d 回・%.0f m）" % [where, st["bumps"], st["bump_m"]])
		lvl = null
	Game.unload_level()
	await get_tree().process_frame


# ================================================================ しょくどうに ついた ときの 絵・バリアの わ（--pack=eso_game:arrive・ring）
## ついた あとの 3.6 秒（かぞえが 出て いる あいだ ずっと うつる 絵）を 1 コマずつ はかる（tests/arrive_view.gd）。
## 前は とびらの 1 m 手前（とびらの あつい ふちの 下）で おわり：カメラが ふちの うらに 入って 船と バリアの わが 切れ（わの 3 わりが
## かくれた）、ゴールの 黄色い わが ゆかで 切れた 弓に なり、よこで ついた 船は 36 度の 坂で かたむいた まま 6 わり かくれた。
## 見る もの（どの 走りでも）：
##   船：場所の 面に かくれない（3 % まで）・ついて 1.2 秒から 平ら（かたむき 4 度まで）で まんなか（よこ 0.4 m まで）・
##       画面の はばが のって いる あいだの まん中の 値より 小さく ない
##   バリアの わ：見えて いる わ（こさ 0.05 より こい）は ついた コマから ずっと かくれない（3 % まで）・画面の 外に 出ない。
##       よこで ついた 船の わは ろうとの かべに 入って いる（はかった：ついた コマ 33〜40 %）ので、まんなかへ すべる あいだ
##       見せない（peristalsis.gd の _arrive_begin → ShipBarrier.hold_hidden）。0.8 秒までに こさ 1 に もどる。
##       まんなかで ついた 船（よこ 1 m まで）の わは 1 コマも うすく ならない。つく 前の 12 m（ろうと）でも、見えて いる わは
##       かべに 切れない（3 % まで。かべぎわの わは 線の 3 m 手前から、2 本 もつ 船は 11 m 手前から 見せない：peristalsis.gd の _approach_ring）
##   ゴールの わ：つく 線の 20 m 手前から 見えない（とびらの あなから 見える 切れた 黄色い 弓）・ついた あとも 見えない
##   とびら：あなの ふちが 画面に 入って いる（外は 1 わり まで）
##   HUD：どの 部品も 船の 描かれた 四角に かからない。あそぶ 場面は「やったね！」の 札が 1.4 秒までに 出て、船の ま上（よこの ずれ 80 px まで）
##   ピコの ひとこと：出て 0.4 秒から あと 場所も 行の 数も かわらない
## わざと こわす：EG_BREAK=arrive_line（おわりの 線を 前の 1 m に：船か わが かくれる）、EG_BREAK=goal_fade（近づいても
##   ゴールの わを うすく しない）、EG_BREAK=arrive_ring（よこで ついても わを かくさない：切れた 弓が 見える）
var _ea := {}

func _ea_each(lvl, t: float) -> void:
	var e := _ea
	var peri = lvl.peristalsis
	var cam: Camera3D = get_viewport().get_camera_3d()
	if peri == null or cam == null or lvl.player == null:
		return
	if not lvl.finished:
		if bool(e.get("no_fade", false)):
			peri.goal_fade = false
		if bool(e.get("no_hold", false)):
			peri.ring_hold = false
		if peri.riding and lvl.camera.ride > 0.99:
			(e["ride_w"] as Array).append(ArriveView._box(ArriveView.mesh_points(lvl.player.model, 5), cam).size.x)
		# つく 前の 20 m：ゴールの 黄色い わが 見えない（わは とびらの 先。あなから 見えるのは 切れた 弓）
		var left_m: float = float(peri._goal_prog) - lvl.path.progress_at(lvl.player.global_position)
		if left_m < 20.0:
			e["near_frames"] = int(e["near_frames"]) + 1
			if lvl.goal != null and lvl.goal.ring_shown():
				e["goal_near"] = int(e["goal_near"]) + 1
		# つく 前の 12 m（ろうと）：見えて いる わが かべに 切られない。面は つく 線の あたりを まん中に 1 回 作る
		if left_m < 14.0 and e["occ"] == null and not peri._cardia.is_empty():
			e["occ"] = ArriveView.make_occluder(lvl, lvl.path.sample(float(peri._cardia["prog"]) - 12.0)["position"])
			return
		if left_m < 12.0 and e["occ"] != null:
			e["pre_n"] = int(e["pre_n"]) + 1
			if int(e["pre_n"]) % 2 == 0:
				var pm: Dictionary = ArriveView.measure(lvl, e["occ"])
				if not pm.is_empty():
					for rv in pm["rings"]:
						if float(rv.get("alpha", 1.0)) > 0.05:
							e["pre_hid"] = maxf(float(e["pre_hid"]), float(rv["hidden"]))
						else:
							e["pre_hid0"] = maxf(float(e["pre_hid0"]), float(rv["hidden"]))
		return
	if float(e["t0"]) < 0.0:
		e["t0"] = t
		if e["occ"] == null:
			e["occ"] = ArriveView.make_occluder(lvl, lvl.player.global_position)
		e["side0"] = absf(float(peri._side_of(lvl.player.global_position, lvl.path.progress_at(lvl.player.global_position))))
		# もって いる わの かずと、ついた コマの わの こさ（よこで ついた 船は この コマから 見せない）
		var sb0 := ShipBarrier.of(lvl.player, false)
		if sb0 != null:
			e["rings"] = sb0.count()
			for c in sb0.get_children():
				if c is MeshInstance3D and String(c.name).begins_with("Ring"):
					e["ring_a0"] = maxf(float(e["ring_a0"]), 1.0 if (c as MeshInstance3D).visible else 0.0)
		return
	var dt: float = t - float(e["t0"])
	if dt > 3.5:
		return
	e["frames"] = int(e["frames"]) + 1
	var hud = Game.hud
	# ふきだし：毎コマ
	var msg: Control = hud.get("_msg_panel")
	if msg != null and msg.visible and msg.modulate.a > 0.5:
		if float(e["pico_t0"]) < 0.0:
			e["pico_t0"] = dt
		if dt - float(e["pico_t0"]) >= 0.4:
			var r: Rect2 = msg.get_global_rect()
			var key := "%d,%d %dx%d L%d" % [roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y), hud.get("_msg_label").get_line_count()]
			if not (e["pico"] as Array).has(key):
				(e["pico"] as Array).append(key)
	# 形は 3 コマに 1 回（線を たくさん ひく）
	if int(e["frames"]) % 3 != 1:
		return
	var m: Dictionary = ArriveView.measure(lvl, e["occ"])
	if m.is_empty():
		return
	e["seen"] = int(e["seen"]) + 1
	var sv: Dictionary = m["ship"]
	var box: Rect2 = sv["box"]
	e["hid"] = maxf(float(e["hid"]), float(sv["hidden"]))
	for rv in m["rings"]:
		var ra := float(rv.get("alpha", 1.0))
		e["ring_amin"] = minf(float(e["ring_amin"]), ra)
		if ra < 0.99:
			e["ring_back"] = dt   # さいごに うすかった とき
		if ra > 0.05:
			# 見えて いる わ：いつでも かくれない
			e["ring_hid"] = maxf(float(e["ring_hid"]), float(rv["hidden"]))
		else:
			e["ring_hid0"] = maxf(float(e["ring_hid0"]), float(rv["hidden"]))
		e["ring_off"] = maxf(float(e["ring_off"]), float(rv["off"]))
	if m.has("ring_open"):
		e["open"] = minf(float(e["open"]), float(m["ring_open"]))
	if dt >= 0.05 and m.has("goal"):
		e["goal_late"] = int(e["goal_late"]) + 1
	if dt >= 1.2:
		e["late"] = int(e["late"]) + 1
		e["rings_late"] = mini(int(e["rings_late"]), _e3_rings(lvl.player))
		e["tilt"] = maxf(float(e["tilt"]), float(m["tilt"]))
		e["side"] = maxf(float(e["side"]), absf(float(m["side"])))
		e["w_min"] = minf(float(e["w_min"]), box.size.x)
		if m.has("door"):
			e["door_off"] = maxf(float(e["door_off"]), float(m["door"]["off"]))
		else:
			e["door_off"] = 1.0
	var hr: Dictionary = hud.hud_rects()
	for k in hr:
		if (hr[k] as Rect2).has_area() and box.has_area() and (hr[k] as Rect2).intersects(box):
			if not (e["over"] as Array).has(String(k)):
				(e["over"] as Array).append(String(k))
	if hr.has("clear"):
		if float(e["plate_t"]) < 0.0:
			e["plate_t"] = dt
		e["plate_dx"] = absf((hr["clear"] as Rect2).get_center().x - box.get_center().x)
		e["plate_above"] = (hr["clear"] as Rect2).end.y <= box.position.y + 1.0


func _check_eso_arrive() -> void:
	var where := "eso arrive"
	var broken := _eg_break("arrive_line")
	var no_fade := _eg_break("goal_fade")
	var no_hold := _eg_break("arrive_ring")
	# [話, 入力, タッチ, あそぶ 場面か, わの かず（−1 ＝ 見ない）]。"pilot>right" ＝ わを 2 本 もった まま よこで つく、
	# "slow1>left" ＝ わ 1 本の まま よこで つく（内の わ だけ：つく 線の 3 m 手前まで 見えて いる）
	var cases := [["ep02", "pilot", false, true, 2], ["ep02", "slow1", true, true, 1], ["ep02", "left", false, true, 0],
		["ep02", "pilot>right", false, true, 2], ["ep02", "slow1>left", true, true, 1], ["ep03", "pilot", true, false, 2], ["ep03", "right", false, false, -1]]
	for cs in cases:
		var tag := "%s %s:1 %s%s" % [where, cs[0], cs[1], "・タッチ" if cs[2] else ""]
		_ea = {"t0": -1.0, "occ": null, "ride_w": [], "frames": 0, "seen": 0, "late": 0, "hid": 0.0, "ring_hid": 0.0, "ring_hid0": 0.0, "ring_off": 0.0, "open": 1.0,
			"ring_a0": 0.0, "ring_amin": 1.0, "ring_back": 0.0, "rings_late": 99, "no_hold": no_hold, "pre_n": 0, "pre_hid": 0.0, "pre_hid0": 0.0,
			"goal_late": 0, "goal_near": 0, "near_frames": 0, "no_fade": no_fade, "tilt": 0.0, "side": 0.0, "side0": 0.0, "w_min": INF, "door_off": 0.0, "over": [], "pico": [], "pico_t0": -1.0,
			"plate_t": -1.0, "plate_dx": 0.0, "plate_above": true, "rings": 0}
		var sets := {"finish_before": 1.0} if broken else {}
		var lvl = await _eb_ride(cs[0], 1, cs[1], sets, _ea_each, {"keep": true, "touch": cs[2]})
		var e := _ea
		if e["occ"] != null and is_instance_valid(e["occ"]):
			(e["occ"] as Node).queue_free()
		var rw: Array = e["ride_w"]
		rw.sort()
		var ride_w: float = rw[rw.size() / 2] if not rw.is_empty() else 0.0
		_info("%s: ついて %d コマ（形 %d 回）：ついた ときの よこ %.2f m、船の かくれ %.2f・かたむき %.1f 度・よこ %.2f m・はば %.0f px（のって いる あいだ %.0f）、わ %d 本（見えて いる わの かくれ：つく 前の 12 m %.2f・ついて から %.2f、見せて いない あいだ：つく 前 %.2f・ついて から %.2f、ついた コマの こさ %.0f・いちばん うすい %.2f・さいごに うすかった %.2f 秒・外 %.2f・ひらき %.2f）、ゴールの わが 見えた：つく 前の 20 m %d/%d コマ・ついた あと %d 回、とびらの 外 %.2f、船に かかる HUD %s、札 %.2f 秒（よこの ずれ %.0f px）、ひとこと %s" % [tag,
			e["frames"], e["seen"], e["side0"], e["hid"], e["tilt"], e["side"], e["w_min"], ride_w, e["rings"], e["pre_hid"], e["ring_hid"], e["pre_hid0"], e["ring_hid0"], e["ring_a0"], e["ring_amin"], e["ring_back"], e["ring_off"], e["open"], e["goal_near"], e["near_frames"], e["goal_late"], e["door_off"], e["over"], e["plate_t"], e["plate_dx"], e["pico"]])
		if not lvl.finished or int(e["seen"]) < 40 or int(e["late"]) < 25 or rw.size() < 100:
			_fail("%s: つかなかった・見た コマが 少ない（ついた %s・形 %d 回・1.2 秒から %d 回・のって いる コマ %d）" % [tag, lvl.finished, e["seen"], e["late"], rw.size()])
			Game.unload_level()
			continue
		if float(e["hid"]) > 0.03:
			_fail("%s: 船が 場所の 面（とびらの ふち・ゆか）に かくれた（%.0f %%。3 %% まで）" % [tag, float(e["hid"]) * 100.0])
		if float(e["tilt"]) > 4.0 or float(e["side"]) > 0.4:
			_fail("%s: ついて 1.2 秒から あと 船が かたむいて いる・まんなかに いない（%.1f 度：4 まで、よこ %.2f m：0.4 まで）" % [tag, e["tilt"], e["side"]])
		if float(e["w_min"]) < ride_w * 0.98:
			_fail("%s: ついた 船が のって いる あいだより 小さく うつる（%.0f px。のって いる あいだ %.0f px）" % [tag, e["w_min"], ride_w])
		if int(cs[4]) >= 0 and (int(e["rings"]) != int(cs[4]) or int(e["rings_late"]) != int(cs[4])):
			_fail("%s: ついた ときの バリアの わが %d 本・1.2 秒から 見えて いる わが %d 本（どちらも %d 本の はず）" % [tag, e["rings"], e["rings_late"], cs[4]])
		if float(e["ring_hid"]) > 0.03 or float(e["ring_off"]) > 0.0 or float(e["open"]) < E3_OPEN_MIN:
			_fail("%s: 見えて いる バリアの わが 切れた（ついた コマからの かくれ %.0f %%：3 %% まで、画面の 外 %.0f %%、ひらき %.2f：%.2f いじょう）" % [tag, float(e["ring_hid"]) * 100.0, float(e["ring_off"]) * 100.0, e["open"], E3_OPEN_MIN])
		if float(e["pre_hid"]) > 0.03:
			_fail("%s: つく 前の 12 m（ろうと）で 見えて いる バリアの わが かべに 切れた（かくれ %.0f %%：3 %% まで）" % [tag, float(e["pre_hid"]) * 100.0])
		if int(e["pre_n"]) < 20:
			_fail("%s: つく 前の 12 m を 見て いない（%d コマ）" % [tag, e["pre_n"]])
		if int(e["rings"]) > 0:
			if float(e["ring_back"]) > 0.8:
				_fail("%s: バリアの わが ついて %.2f 秒に まだ うすい（0.8 秒までに こさ 1 の はず）" % [tag, e["ring_back"]])
			if float(e["side0"]) < 1.0 and (float(e["ring_amin"]) < 0.99 or float(e["ring_a0"]) < 1.0):
				_fail("%s: まんなかで ついた 船（よこ %.2f m）の わが うすく なった（いちばん うすい %.2f・ついた コマ %.0f。そのままの はず）" % [tag, e["side0"], e["ring_amin"], e["ring_a0"]])
		if String(cs[1]).contains(">"):
			if float(e["side0"]) < 2.5:
				_fail("%s: よこで つかなかった（ついた ときの よこ %.2f m：2.5 いじょうの はず。この しらべが よこの つきかたを 見て いない）" % [tag, e["side0"]])
			elif (float(e["ring_hid0"]) < 0.1 and float(e["ring_hid"]) < 0.1) or (float(e["pre_hid0"]) < 0.1 and float(e["pre_hid"]) < 0.1):
				_fail("%s: よこで ついた 船の わが かべに 入って いない（かくれ：つく 前 %.2f・%.2f、ついて から %.2f・%.2f：どちらも 0.1 いじょうの はず。この しらべが 切れた わを 見て いない）" % [tag, e["pre_hid0"], e["pre_hid"], e["ring_hid0"], e["ring_hid"]])
		if int(e["near_frames"]) < 20 or int(e["goal_near"]) > 0:
			_fail("%s: つく 前の 20 m に ゴールの 黄色い わが 見えた（%d/%d コマ。とびらの あなから 見える 切れた 弓）" % [tag, e["goal_near"], e["near_frames"]])
		if int(e["goal_late"]) > 0:
			_fail("%s: ついた あとも ゴールの 黄色い わが 見える（%d 回。とびらの ひさしや ゆかで 切れた 弓に なる）" % [tag, e["goal_late"]])
		if float(e["door_off"]) > 0.1:
			_fail("%s: ひらいた とびらが 画面に 入って いない（あなの ふちの %.0f %% が 外）" % [tag, float(e["door_off"]) * 100.0])
		if not (e["over"] as Array).is_empty():
			_fail("%s: HUD が 船に かかった：%s" % [tag, e["over"]])
		if (e["pico"] as Array).size() != 1:
			_fail("%s: ピコの ひとことが うごいた・折りなおした・出なかった（出て 0.4 秒から あとの 四角と 行：%s）" % [tag, e["pico"]])
		if bool(cs[3]) and (float(e["plate_t"]) < 0.0 or float(e["plate_t"]) > 1.4 or float(e["plate_dx"]) > 80.0 or not bool(e["plate_above"])):
			_fail("%s:「やったね！」の 札が %.2f 秒（1.4 まで）・船の まんなかから よこ %.0f px（80 まで）・船の 上 %s" % [tag, e["plate_t"], e["plate_dx"], e["plate_above"]])
		Game.unload_level()
		await get_tree().process_frame
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	Game.show_episode_select()
	await get_tree().process_frame


## い（胃）へ もって きた バリアの わ（ship_barrier.gd）が せまい ところで 画面を ふさがない・ゆかに もぐらない。
##  A  ふだん（スタートで とまって いる・ゲームの カメラ）：1 倍・こさ 1・ゆかに もぐって いない（前と 同じ 絵）
##  B  カメラが 船の 2.2 m うしろ（かべで はねかえった あとの カメラ）：0.4 秒までに わが 見えなく なる。前は 太さ 80 px の 帯が 画面を
##     よこぎった。その あいだ「こく 見えて いて、はば 60 % か 太さ 40 px を こえる」コマは 0.25 秒まで
##  C  カメラが 3.0 m うしろ：こさ 1 の まま ちぢむ（1 倍より 小さい）・はば 60 % まで・太さ 40 px まで・ひらきは そのまま
##  D  ゲームの カメラに もどす：1.2 秒までに 1 倍・こさ 1
##  E  カメラがわの わの ふちの 下に 台（ゆか）を 置く：0.5 秒までに わが 上がって もぐらない（3 cm まで）。台を どけると 3 秒までに もどる
##  F  船の よこ 0.9 m に かべを 立てる（わは かべに 入る：上げても ちぢめても なおせない）：0.4 秒までに わが 見えなく なる
##     （切れた「弓」を 見せない）。かべを どけると 1.2 秒までに こさ 1 に もどる
##  G  かべに おされて 上から 見おろす カメラ（船から 2.0 m。わの 手前の ふちは まんなかより 近く ならない）：0.4 秒までに
##     わが 見えなく なる。前は 画面の はばの 6 わりの わが 船の まわりに のこった（ブラウザ版で 見た）
##  H  いちど 消えた わは、カメラが まだ 近い（うすく なる きょり 2.7 m）あいだ もどらない：かべで 消して から かべを どけ、
##     カメラを 2.7 m に 置いて 0.8 秒：こさ 0 の まま。ゲームの カメラに もどすと 1.2 秒までに こさ 1。
##     前は かべを どけた 0.3 秒 あとに うすい わ（こさ 0.6）が 出て、つぎの かべで また 消えた（0.1〜0.2 秒だけ 出る わ）
##  I  かたむいた かべ（上むきの 成分 0.26：ゆかの なかま。上げても ちぢめても わに 入る）：0.2 秒までに 見えなく なる。
##     前は 上げきって ちぢめきる まで（0.25 秒）数えず、その あいだ こい 切れた 弓が 見えた
##  J  2 話の い（胃）を ↑ だけで 30 秒（わ 2 本）：見えない あいだに はさまれた 0.3 秒より みじかい 出なおしが 無い・
##     こい わ（こさ 0.5 いじょう）の 5 % より 多くが 面の うしろに ある コマは 5 まで（はかった：1。前は 17）
## わざと こわす：EG_BREAK=ring_fit（fit_on を 切る：前の わ）、EG_BREAK=ring_cut（cut_on を 切る：かべに 切られた わが のこる）、
## EG_BREAK=ring_dist（dist_on を 切る：上からの 近い カメラで 大きな わが のこる）、EG_BREAK=ring_back（back_on を 切る：
## 消えた わが すぐ うすく もどる）、EG_BREAK=ring_ahead（ahead_on を 切る：なおせない 坂を 上げきる まで 数えない）
func _check_eso_ring() -> void:
	var where := "eso ring"
	var lvl = await _e3_stomach(2, {})
	var p = lvl.player
	for en in get_tree().get_nodes_in_group("enemy"):
		if lvl.is_ancestor_of(en):
			en.queue_free()
	while lvl.elapsed < 2.2:
		await get_tree().physics_frame
	var sb := ShipBarrier.of(p, false)
	if sb == null or sb.count() != 2:
		_fail("%s: い（胃）に わが 2 本 ない（この しらべが 何も 見て いない）" % where)
		Game.unload_level()
		return
	if _eg_break("ring_fit"):
		sb.fit_on = false
	if _eg_break("ring_cut"):
		sb.cut_on = false
	if _eg_break("ring_dist"):
		sb.dist_on = false
	if _eg_break("ring_back"):
		sb.back_on = false
	if _eg_break("ring_ahead"):
		sb.ahead_on = false
	var game_cam: Camera3D = get_viewport().get_camera_3d()
	# A
	var a: Dictionary = ArriveView.ring_state(lvl)
	_info("%s A: ふだん：倍 %.2f・こさ %.2f・上げた 高さ %.2f m・もぐり %.2f m・はば %.0f %%・太さ %.0f px・カメラから 船 %.2f m" % [where, a["fit"], a["a"], a["lift"], a["bury_floor"], float(a["w"]) * 100.0, a["thick"], a["d"]])
	if float(a["fit"]) < 0.999 or float(a["a"]) < 0.999 or float(a["bury_floor"]) > 0.03 or _e3_rings(p) != 2:
		_fail("%s A: ふだんの わが 前と ちがう（倍 %.2f・こさ %.2f：どちらも 1、もぐり %.2f m、見える わ %d 本）" % [where, a["fit"], a["a"], a["bury_floor"], _e3_rings(p)])
	# B・C：しらべの カメラ（ゲームの カメラと 同じ 画角）を 船の うしろに 置く
	var back: Vector3 = (game_cam.global_position - p.global_position)
	back.y = 0.0
	back = back.normalized()
	var tc := Camera3D.new()
	tc.fov = game_cam.fov
	tc.near = game_cam.near
	tc.far = game_cam.far
	lvl.add_child(tc)
	tc.global_position = p.global_position + back * 2.0 + Vector3.UP * 0.9
	tc.look_at(p.global_position + Vector3.UP * 0.3, Vector3.UP)
	tc.make_current()
	var big_t := 0.0
	var gone_at := -1.0
	var t := 0.0
	while t < 0.8:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var rs: Dictionary = ArriveView.ring_state(lvl)
		if float(rs["a"]) >= 0.5 and (float(rs["w"]) > 0.6 or float(rs["thick"]) > 40.0):
			big_t += get_physics_process_delta_time()
		if gone_at < 0.0 and _e3_rings(p) == 0:
			gone_at = t
	var b: Dictionary = ArriveView.ring_state(lvl)
	_info("%s B: カメラ 2.2 m：%.2f 秒で 見えなく なった・大きく こく 見えた %.2f 秒・こさ %.2f・倍 %.2f（そのままなら はば %.0f %%・太さ %.0f px）" % [where, gone_at, big_t, b["a"], b["fit"], float(b["w"]) * 100.0, b["thick"]])
	if gone_at < 0.0 or gone_at > 0.4 or big_t > 0.25 or float(b["a"]) > 0.02:
		_fail("%s B: カメラが 2.2 m まで よっても わが のこる（見えなく なった %.2f 秒：0.4 まで、大きく こく 見えた %.2f 秒：0.25 まで、こさ %.2f）" % [where, gone_at, big_t, b["a"]])
	tc.global_position = p.global_position + back * 2.85 + Vector3.UP * 1.0
	tc.look_at(p.global_position + Vector3.UP * 0.3, Vector3.UP)
	for i in 60:
		await get_tree().physics_frame
	var c: Dictionary = ArriveView.ring_state(lvl)
	_info("%s C: カメラ 3.0 m：倍 %.2f・こさ %.2f・はば %.0f %%・太さ %.0f px・ひらき %.2f" % [where, c["fit"], c["a"], float(c["w"]) * 100.0, c["thick"], c["open"]])
	if float(c["fit"]) > 0.97 or float(c["fit"]) < ShipBarrier.FIT_MIN - 0.001 or float(c["a"]) < 0.999 or float(c["w"]) > 0.6 or float(c["thick"]) > 40.0 or float(c["open"]) < E3_OPEN_MIN or _e3_rings(p) != 2:
		_fail("%s C: カメラが 3.0 m の わ：倍 %.2f（%.2f〜0.97）・こさ %.2f（1）・はば %.0f %%（60 まで）・太さ %.0f px（40 まで）・ひらき %.2f・見える わ %d 本" % [where, c["fit"], ShipBarrier.FIT_MIN, c["a"], float(c["w"]) * 100.0, c["thick"], c["open"], _e3_rings(p)])
	# D
	game_cam.make_current()
	tc.queue_free()
	for i in 72:
		await get_tree().physics_frame
	var d: Dictionary = ArriveView.ring_state(lvl)
	if float(d["fit"]) < 0.999 or float(d["a"]) < 0.999:
		_fail("%s D: ゲームの カメラに もどして 1.2 秒：倍 %.2f・こさ %.2f（どちらも 1 に もどる）" % [where, d["fit"], d["a"]])
	# E：カメラがわの ふちの 下に 台。上の 面は わの まんなかより 0.42 m 下（たおれた わの 手前の ふちは 0.5〜0.6 m 下）
	var toward: Vector3 = (game_cam.global_position - p.global_position)
	toward.y = 0.0
	toward = toward.normalized()
	var slab := StaticBody3D.new()
	slab.collision_layer = 1
	slab.collision_mask = 0
	var shp := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.0, 0.2, 3.0)
	shp.shape = bx
	slab.add_child(shp)
	lvl.add_child(slab)
	slab.global_position = p.global_position + toward * 2.45 + Vector3.UP * (ShipBarrier.HEIGHT - 0.42 - 0.1)
	slab.look_at(slab.global_position + toward, Vector3.UP)
	await get_tree().physics_frame
	var e0: Dictionary = ArriveView.ring_state(lvl)
	for i in 30:
		await get_tree().physics_frame
	var e1: Dictionary = ArriveView.ring_state(lvl)
	_info("%s E: 台を 置いた コマ：もぐり %.2f m → 0.5 秒 あと：もぐり %.2f m・上げた 高さ %.2f m・倍 %.2f・ひらき %.2f" % [where, e0["bury_floor"], e1["bury_floor"], e1["lift"], e1["fit"], e1["open"]])
	if float(e0["bury_floor"]) < 0.08:
		_fail("%s E: 台が わに 当たって いない（もぐり %.2f m。この しらべが 何も 見て いない）" % [where, e0["bury_floor"]])
	if float(e1["bury_floor"]) > 0.03 or float(e1["lift"]) < 0.05 or float(e1["open"]) < E3_OPEN_MIN:
		_fail("%s E: ゆかに もぐった わが 0.5 秒で 上がらない（もぐり %.2f m：0.03 まで、上げた 高さ %.2f m、ひらき %.2f）" % [where, e1["bury_floor"], e1["lift"], e1["open"]])
	slab.queue_free()
	for i in 180:
		await get_tree().physics_frame
	var e2: Dictionary = ArriveView.ring_state(lvl)
	if float(e2["lift"]) > float(a["lift"]) + 0.03 or float(e2["fit"]) < 0.999:
		_fail("%s E: 台を どけて 3 秒：上げた 高さ %.2f m（はじめ %.2f）・倍 %.2f（もどる はず）" % [where, e2["lift"], a["lift"], e2["fit"]])
	# F：船の よこに かべ（船の 当たり 0.7 m の 外・わの 半径 1.3〜1.6 m の 内がわ）
	var side: Vector3 = toward.cross(Vector3.UP).normalized()
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	var wshp := CollisionShape3D.new()
	var wbx := BoxShape3D.new()
	wbx.size = Vector3(3.0, 4.0, 0.2)
	wshp.shape = wbx
	wall.add_child(wshp)
	lvl.add_child(wall)
	wall.global_position = p.global_position + side * 1.0 + Vector3.UP * 0.5
	wall.look_at(wall.global_position + side, Vector3.UP)
	await get_tree().physics_frame
	var f0: Dictionary = ArriveView.ring_state(lvl)
	var f_gone := -1.0
	t = 0.0
	while t < 0.8:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if f_gone < 0.0 and _e3_rings(p) == 0:
			f_gone = t
	var f1: Dictionary = ArriveView.ring_state(lvl)
	_info("%s F: かべを 立てた コマ：わが かべに 入った 深さ %.2f m・当たる 線 %d 本 → %.2f 秒で 見えなく なった・こさ %.2f・見える わ %d 本" % [where, f0["bury_wall"], sb.cut_rays, f_gone, f1["a"], _e3_rings(p)])
	if float(f0["bury_wall"]) < 0.2:
		_fail("%s F: かべが わに 当たって いない（深さ %.2f m。この しらべが 何も 見て いない）" % [where, f0["bury_wall"]])
	if f_gone < 0.0 or f_gone > 0.4 or float(f1["a"]) > 0.02:
		_fail("%s F: かべに 切られた わが のこる（見えなく なった %.2f 秒：0.4 まで、こさ %.2f、当たる 線 %d 本）" % [where, f_gone, f1["a"], sb.cut_rays])
	wall.queue_free()
	for i in 72:
		await get_tree().physics_frame
	var f2: Dictionary = ArriveView.ring_state(lvl)
	if float(f2["a"]) < 0.999 or _e3_rings(p) != 2:
		_fail("%s F: かべを どけて 1.2 秒：こさ %.2f・見える わ %d 本（こさ 1・2 本に もどる）" % [where, f2["a"], _e3_rings(p)])
	# G：上から 見おろす 近い カメラ
	var tg := Camera3D.new()
	tg.fov = game_cam.fov
	tg.near = game_cam.near
	tg.far = game_cam.far
	lvl.add_child(tg)
	tg.global_position = p.global_position + back * 0.9 + Vector3.UP * 2.1
	tg.look_at(p.global_position + Vector3.UP * 0.3, Vector3.UP)
	tg.make_current()
	await get_tree().physics_frame
	var g0: Dictionary = ArriveView.ring_state(lvl)
	var g_gone := -1.0
	var g_big := 0.0
	t = 0.0
	while t < 0.8:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var rg: Dictionary = ArriveView.ring_state(lvl)
		if float(rg["a"]) >= 0.5 and float(rg["w"]) > 0.5:
			g_big += get_physics_process_delta_time()
		if g_gone < 0.0 and _e3_rings(p) == 0:
			g_gone = t
	_info("%s G: 上から 2.0 m の カメラ：カメラから 船 %.2f m・手前の ふち %.2f m・そのままなら はば %.0f %% → %.2f 秒で 見えなく なった・こく 大きく 見えた %.2f 秒" % [where, g0["d"], g0["near"], float(g0["w"]) * 100.0, g_gone, g_big])
	if g_gone < 0.0 or g_gone > 0.4 or g_big > 0.25:
		_fail("%s G: 上からの 近い カメラで 大きな わが のこる（見えなく なった %.2f 秒：0.4 まで、はば 5 わりより 大きく こく 見えた %.2f 秒：0.25 まで、手前の ふち %.2f m）" % [where, g_gone, g_big, g0["near"]])
	game_cam.make_current()
	tg.queue_free()
	for i in 72:
		await get_tree().physics_frame
	# H：かべで 消す → かべを どけて、カメラは うすく なる きょり（2.7 m）
	var wall2 := StaticBody3D.new()
	wall2.collision_layer = 1
	wall2.collision_mask = 0
	var w2s := CollisionShape3D.new()
	var w2b := BoxShape3D.new()
	w2b.size = Vector3(3.0, 4.0, 0.2)
	w2s.shape = w2b
	wall2.add_child(w2s)
	lvl.add_child(wall2)
	wall2.global_position = p.global_position + side * 1.0 + Vector3.UP * 0.5
	wall2.look_at(wall2.global_position + side, Vector3.UP)
	var h0 := _e3_rings(p)
	for i in 30:
		await get_tree().physics_frame
	var h_hidden := _e3_rings(p) == 0
	var th := Camera3D.new()
	th.fov = game_cam.fov
	th.near = game_cam.near
	th.far = game_cam.far
	lvl.add_child(th)
	th.global_position = p.global_position + back * 2.45 + Vector3.UP * 1.4
	th.look_at(p.global_position + Vector3.UP * 0.3, Vector3.UP)
	th.make_current()
	wall2.queue_free()
	var h_d: float = th.global_position.distance_to(sb.global_position)
	var h_want: float = smoothstep(ShipBarrier.CAM_GONE, ShipBarrier.CAM_FULL, h_d)
	var h_max := 0.0
	t = 0.0
	while t < 0.8:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		h_max = maxf(h_max, sb.alpha)
	game_cam.make_current()
	th.queue_free()
	for i in 72:
		await get_tree().physics_frame
	_info("%s H: かべで 消した（はじめ %d 本・消えた %s）→ かべを どけて カメラ %.2f m（そのままなら こさ %.2f）で 0.8 秒：いちばん こい %.2f → ゲームの カメラで 1.2 秒：こさ %.2f・%d 本" % [where, h0, h_hidden, h_d, h_want, h_max, sb.alpha, _e3_rings(p)])
	if h0 != 2 or not h_hidden or h_want < 0.2 or h_want > 0.95:
		_fail("%s H: しらべが 何も 見て いない（はじめの わ %d 本・かべで 消えた %s・カメラ %.2f m の こさ %.2f：0.2〜0.95 の はず）" % [where, h0, h_hidden, h_d, h_want])
	elif h_max > 0.02:
		_fail("%s H: いちど 消えた わが、カメラが まだ 近い（%.2f m）のに もどった（こさ %.2f：0 の まま の はず。つぎの かべで また 消える 0.1 秒の わ）" % [where, h_d, h_max])
	if sb.alpha < 0.999 or _e3_rings(p) != 2:
		_fail("%s H: ゲームの カメラに もどして 1.2 秒：こさ %.2f・見える わ %d 本（こさ 1・2 本に もどる）" % [where, sb.alpha, _e3_rings(p)])
	# I：かたむいた かべ（上へ 行くほど 船から はなれる。面の 上むきの 成分 sin 15° ＝ 0.26 ＞ FLOOR_NORMAL：ゆかの なかま）。
	#    船の 高さで 面は よこ 0.85 m（船の 当たり 0.7 m の 外）、いちばん よけた わ（0.45 m 上・0.75 倍）の 高さでも 1.05 m で わの 中
	var ramp := StaticBody3D.new()
	ramp.collision_layer = 1
	ramp.collision_mask = 0
	var rps := CollisionShape3D.new()
	var rpb := BoxShape3D.new()
	rpb.size = Vector3(4.0, 4.0, 0.2)
	rps.shape = rpb
	ramp.add_child(rps)
	lvl.add_child(ramp)
	var tilt := deg_to_rad(15.0)
	# 面の 外むき（船の ほう）：よこの はんたい ＋ 上
	var n_face: Vector3 = (-side * cos(tilt) + Vector3.UP * sin(tilt)).normalized()
	# 面は 船の 高さで よこ 0.85 m を とおる。箱の まん中は 面から 0.1 m おく
	var on_face: Vector3 = p.global_position + side * 0.85
	ramp.global_position = on_face - n_face * 0.1 + (Vector3.UP * cos(tilt) + side * sin(tilt)) * 1.2
	ramp.look_at(ramp.global_position - n_face, toward)
	await get_tree().physics_frame
	var i_rays0 := sb.cut_rays
	var i_gone := -1.0
	t = 0.0
	while t < 0.6:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if i_gone < 0.0 and _e3_rings(p) == 0:
			i_gone = t
	var i1: Dictionary = ArriveView.ring_state(lvl)
	_info("%s I: かたむいた かべ（上むき %.2f）：%.2f 秒で 見えなく なった・当たる 線 %d 本・上げた 高さ %.2f m・倍 %.2f・もぐり ゆか %.2f m かべ %.2f m" % [where, n_face.y, i_gone, sb.cut_rays, i1["lift"], i1["fit"], i1["bury_floor"], i1["bury_wall"]])
	if n_face.y <= ShipBarrier.FLOOR_NORMAL or float(i1["lift"]) < ShipBarrier.LIFT_MAX - 0.01 or float(i1["bury_floor"]) < 0.1:
		_fail("%s I: かたむいた かべが「上げきっても わに 入る ゆか」に なって いない（上むき %.2f・上げた 高さ %.2f m・もぐり %.2f m。この しらべが 何も 見て いない）" % [where, n_face.y, i1["lift"], i1["bury_floor"]])
	elif i_gone < 0.0 or i_gone > 0.2:
		_fail("%s I: 上げても ちぢめても なおせない 坂に 切られた わが のこる（見えなく なった %.2f 秒：0.2 まで。はじめの コマの 線 %d 本）" % [where, i_gone, i_rays0])
	ramp.queue_free()
	Game.unload_level()
	await get_tree().process_frame
	# J：↑ だけの 子 30 秒
	lvl = await _e3_stomach(2, {"ep": true})
	p = lvl.player
	var runs: Array = []      # [見えて いるか, コマ]
	var cut5 := 0
	var two := 0
	var frames := 0
	Input.action_press("move_up")
	while lvl.elapsed < 30.0 and is_instance_valid(lvl) and not lvl.finished:
		await get_tree().physics_frame
		# わは 場面が はじまって から つく：見つけた コマから こわす
		sb = ShipBarrier.of(p, false)
		if sb != null:
			if _eg_break("ring_back"):
				sb.back_on = false
			if _eg_break("ring_ahead"):
				sb.ahead_on = false
			if _eg_break("ring_cut"):
				sb.cut_on = false
		var rj: Dictionary = ArriveView.ring_state(lvl)
		if rj.is_empty():
			continue
		frames += 1
		if int(rj["n"]) == 2:
			two += 1
		var seen: bool = float(rj["a"]) > 0.05
		if runs.is_empty() or bool(runs[-1][0]) != seen:
			runs.append([seen, 0])
		runs[-1][1] = int(runs[-1][1]) + 1
		if float(rj["a"]) >= 0.5 and float(rj["cut"]) > 0.05:
			cut5 += 1
	Input.action_release("move_up")
	var blips: Array = []
	var hides := 0
	for i in runs.size():
		if not bool(runs[i][0]):
			hides += 1
		elif i > 0 and i < runs.size() - 1 and int(runs[i][1]) < 18:
			blips.append("%.2f 秒" % (float(runs[i][1]) / 60.0))
	_info("%s J: ↑ だけ 30 秒：わの ある コマ %d（2 本 %d）・見えなく なった %d 回・0.3 秒より みじかい 出なおし %s・こい わが 5 %% より 多く 切れて 見えた コマ %d" % [where, frames, two, hides, blips, cut5])
	if frames < 1200 or hides < 2:
		_fail("%s J: わの ある コマが 少ない・かべで 消えて いない（%d コマ・消えた %d 回。この しらべが 何も 見て いない）" % [where, frames, hides])
	else:
		if not blips.is_empty():
			_fail("%s J: 消えた わが 0.3 秒より みじかく 出て また 消えた：%s（ちらつき）" % [where, blips])
		if cut5 > 5:
			_fail("%s J: こい わが 面に 切られて 見えた コマが %d（5 まで。前は 17、ahead_on を 切ると 9）" % [where, cut5])
	Game.unload_level()
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	Game.show_episode_select()
	await get_tree().process_frame
