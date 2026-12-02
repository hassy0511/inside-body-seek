class_name Peristalsis
extends Node3D
## しょくどうの なみ（ぜんどううんどう）。場所の "waves" が ある とき Level が 1 つ 作る。設計は docs/episodes.md 10 章。
##
## ・ごっくん 1 かいで なみ 1 つ：場面が はじまって start_after 秒で 患者が のみこみ（「gulp」の 音）、船の first_back m
##   うしろから なみが 1 つ 来て、だんの はやさ（"rung" の speed）で 道に そって すすむ。時間で なみを 出さない。
##   なみの 先頭（w）では かべの きんにくの わ（GLB の NC_Ring_NNN）が じゅんばんに きゅっと しまる（見た目だけ）。
## ・しまる わの すぐ 前（w − ZONE_BACK 〜 w ＋ ZONE_FRONT）に いる ミクロごうは なみに のる：前への はやさは なみと
##   ぴったり 同じ（player.carry_exact。↑ も ↓ も きかない。うしろの わは しまって いるので もどれない）。よこは じぶんで うごける。
##   のって いる あいだ 船は わの RIDE_AHEAD m 前より 先へ 出ない（なみの ほうが 船に ついて くる）。
## ・おちる のは ぶつかった ときだけ（かたまり・あわ・とびらの ふち）。おちた なみは もう のせない（_lost。ゆるんで 消える）。
##   のって いる なみは 船を おいて いかない（船が おくれても なみの 先頭は 船の ZONE_BACK × 0.5 m 前より 先へ 出ない）。
##   それでも のって いた なみから はなれたら おちた ことに 数える（やさしく なる かずに 入る）。
## ・よこは くだの まんなか ±RIDE_HALF m まで（その 外は やわらかく まんなかへ おしもどす：_keep_in_lane）。かべに こすって
##   なみから おちない ため と、かべぎわに じゃまものの ない みちが できない ため（じゃまものは ±LUMP_SIDE_MAX まで）。
##   しんぞうの となりでは しんぞうの がわの はばが せまい（ふくらみの 中に 船と カメラが 入らない）。
##   船が なみに のって いなくて、うしろから くる なみも ない まま second_delay 秒 たつと、船の second_back m うしろから
##   もう いちど おして くれる（2 つめの なみ。のこった ものが あると しょくどうは そこから また おす：本当）。
##   のせる なみは いつも 1 つ だけ。ハートは へらない（げんきな しょくどうは だれも いためない）。
## ・せまい ところ（ゲート）3 つ：のどの すぐ 下（"narrows" の 0.12）、だいどうみゃくが よこを とおる ところ（0.36）、
##   い（胃）の とびら（NC_Cardia）。そこの わは いつも 少し しまって 見える。前の ゲートから ぶつからずに、なみに のって
##   とおると 船の 前を みどりの 光の 帯が はしり（黄色は ゴールだけ。とおった わ そのものは 光らせない：カメラの 前を ふさぐ）、左上の わの しるしが 1 つ うまる。はたの かわり（はたは 出さない）。
## ・い（胃）の とびら：おちて いない なみが とびらを DOOR_AFTER m こえるまでは ひらき、そうで なければ しまる（見えない かべ）。
##   しまった とびらの 前で 船は まつ（つぎの なみで ひらく。はさまった ことに しない：door_holding）。
##   2 だんめ から、とびらの まんなかから door_half m より 外を とおると ふちに ぶつかる（おちる）。
## ・じゃまもの（_plan）：かたまり（場面の "lumps"。カルテ 2）と のみこんだ くうきの あわ（だんの "bubbles"）。
##   なみの わが かたまりに おいつくと、かたまりを おして いっしょに はこぶ（はこばれる かたまりは 船に ぶつからない）。
## ・しんぞうの となり（だんの "heart"）：かべが 患者の しんぱくに あわせて ふくらむ。いちばん ふくらんだ ときに
##   さわると 船は まんなかへ そっと おされる（おちない・ハートも ゲートも へらない）。
## ・だえき（口で あつめた しずく。Game.trip の "saliva"、テストは 場面の "saliva"）：ぶつかる ときに 1 つ つかって つるん と
##   よこへ すべる（なみに のった まま。おちない）。でも ぶつかったので つぎの せまい ところは 光らない
##   （だえきが あれば なにも しなくても ぜんぶ 光る、には しない）。とびらの ふちでも つかう。
## ・おちる かずが ふえると やさしく なる（A6）：3 かいめ から 2 つめの なみが 0.6 秒で 来て、前の じゃまものが 小さく
##   ゆれなく なる。5 かいめ から 前と よこの じゃまものは すけて ぶつからない（6 かいめは ない）。
## ・とびらの ふちに ぶつかるのは 1 場面に 1 かいまで（もどされた 船は まんなかに おく。同じ ところで なんども はねかえさない）。
## ・こうとうがい（NC_Epiglottis）は ミクロごうが 近づくと とじる（きかんに 入れない）。TracheaPlug は 見えなく する。
##   ゴールは とびらの すぐ 先（光の はしらを 消して カメラへ かたむける）。ゴールの 面（道の m）を こえたら つく。
## ・まんなか（2 つめと 3 つめの せまい ところの あいだ。道の 6 わり）にも じゃまものを ならべる：なみに のった 船が じゃまもの・
##   しんぞうの かべ・せまい ところの どれにも であわない あいだは どの だんでも STRETCH_MAX 秒まで（quiet_stretch。テストが 見る）。
##   かたまりも あわも 無い だん（1 だんめを かたまり なしで）は 場所の "ease_bubbles" の あわ（plan）。その まんなかの あわは
##   やわらかい（だんの "soft_from"。_soft_bump：ぽよん と よこへ はじかれて なみに のった まま。3 つめは 光らない）：
##   やさしく した だんが 2 だんめより おちる かずも つく 時間も ふえない ように。
##   とおりすぎた あわは 船の うしろ BUBBLE_FADE_M m で うすく 消え、カメラの すぐ そばでは あみめで ぬける（air_bubble.gd）。
## ・つくと 左上の よみだしが けっかの スタンプに なる（みちの ちずと 同じ ことばと 色：ひとのみ／なみのり／とうちゃく）。
##   なにも しないで ついた 子と、よけて ついた 子の ちがいが つく しゅんかんに 見える（前は ピコの ひとことの 数だけ）。

const LumpScript := preload("res://src/entities/lump.gd")
const BubbleScript := preload("res://src/entities/air_bubble.gd")
const T := preload("res://src/ui/ui_theme.gd")
const RouteLine := preload("res://src/ui/route_line.gd")

const ZONE_BACK := 2.0       # しまる わより うしろ 2 m まで（わに おいつかれた ところ）
const ZONE_FRONT := 9.0      # しまる わの 前 9 m まで（ここで なみに つかまる）
const RIDE_AHEAD := 6.0      # のって いる 船は わの この m 前まで（なみが 船に ついて くる）
const SQUEEZE := 0.3         # わが いちばん しまった ときに 細く なる 分（0.3 ＝ 30%）
const SQUEEZE_W := 6.0       # しまる はば（m。2〜3 本の わが いっしょに しまる）
const SQUEEZE_GLOW := Color("#FFA0A0")   # しまって いる わが ぽっと 明るく なる 色
const GATE_GLOW := Color("#3FD870")      # きれいに とおった せまい ところの わ（みどり。黄色は ゴールだけ）
const GATE_FLASH_FROM := 16.0  # 光った ゲートの 先 この m から（カメラの すぐ 前の わは 画面を おおうので 光らせない）
const GATE_FLASH_LEN := 52.0   # この m 先まで、みどりの 光の 帯が 前へ はしる（光った わは もう カメラの うしろ。前に 見せる）
const GATE_FLASH_SEC := 0.9    # 帯が はしる 秒
const GATE_FLASH_W := 9.0      # 帯の はば（m。わ 1〜2 本。うすく まぜると ピンクの 上で にごるので こく 光らせて はしらせる）
const GATE_PINCH := 0.84     # せまい ところの わは いつも この 倍に しまって 見える
const LOST_FADE := 1.5       # おちた なみが ゆるんで 消える 秒
const OFF_TIME := 0.5        # ぶつかった あと この 秒は どの なみにも のれない（はねかえって いる あいだ）
const BUMP_SLOW := 1.0       # ぶつかって ゆっくりに なる 秒
const EASE_DELAY := 0.6      # 3 かい おちた あとの 2 つめの なみまでの 秒
const LUMP_SPEED := 4.0      # かたまりの ふだんの はやさ（m/s）
const LUMP_SIDE_MAX := 4.2   # じゃまものの よこの はば（m。ゆかの 平らな ところ）
const RIDE_HALF := 4.2       # 船が いける よこの はば（m。この 外は まんなかへ おしもどす。かべに こすらない）
const LANE_PUSH := 18.0      # はばの 外での おしもどす はやさ（m/s。ダッシュの よこ 14 より 強い）
const LANE_SOFT := 0.4       # はばの 外 この m で おしもどしが いっぱいに なる
const HEART_KEEP := 0.65     # しんぞうの がわの はば：ふくらんで いない かべの ふちから この m 内がわまで
const LUMP_KEEP := 1.4       # かたまりの ふちと 船の あいだに あける きょり（うしろから 来た かたまりは 船を すりぬけない）
const LUMP_END := 6.0        # かたまりは 道の おわりの この m 手前で い（胃）に 入る
const BUBBLE_R := 1.0        # あわの 半径（m）
const SHIP_R := 0.7          # 船の よこの 半分（じゃまものの はかりに つかう）
const EPI_OPEN := 55.0       # こうとうがいが ひらいて いる 角度（度）
const EPI_SHUT := 14.0       # とじた ときも 少し うかせる
const EPI_CLOSE := [14.0, 6.0]   # ふたは わかれ道の この m 手前から この m 手前で とじる
const DOOR_AFTER := 6.0      # なみが とびらを この m こえるまで とびらは ひらいて いる
const DOOR_OPEN_K := 1.12    # ひらいた とびらの わの 大きさ
const DOOR_SHUT_K := 0.6     # しまった とびらの わの 大きさ
const GOAL_PAST := 4.0       # ゴールの 輪は とびらの この m 先（輪の 当たりが FINISH_BEFORE より 手前に とどかない きょり。
                             # 近づけると 輪の 当たりで とびらの ゲートの 前に おわり、ゲートが 数えられない）
## おわり（ゴールの 面）と とびらの ゲート（ふちの はねかえりも）は とびらの この m 手前：船も カメラも とびらの 手前（しょくどうの がわ）に
## いる うちに おわる。前は とびらの 2 m 先で おわり、カメラが とびらの まくの うしろに いて 船が 見えなかった
const FINISH_BEFORE := 1.0
const RIM_BACK := 3.5        # とびらの ふちに ぶつかった 船を もどす ところ（とびらの この m 手前。しまった とびらの かべより 前）
const RIM_IN := 0.9          # ふちに ぶつかった 船を door_half より この m 内がわへ よせる
const HEART_WALL := -1.0     # しんぞうの がわ（道の 右が ＋。ことばでは 言わない）
const HEART_REST := -3.8     # ふくらんで いない ときの かべの ふちの よこ（m）
const HEART_CD := 1.2        # かべに おされた あと この 秒は もう おされない
const SHOVE_SPEED := 7.0     # おされる よこの はやさ（m/s）
const SHOVE_TIME := 0.32     # おされる 秒（7 × 0.32 ≈ 2.2 m）
const SLIDE_SPEED := 12.0    # だえきで つるん と すべる はやさ
const SLIDE_TIME := 0.24     # すべる 秒（船の 加速が あるので じっさいは やく 1.5 m）
const BUBBLE_REACH := 2.5    # 船と あわの よこの あいだが あわの 半径 ＋ これより 大きい ＝ ならぶ までに とどかない
const BUBBLE_FADE_M := 3.0   # 船が とおりすぎた あわは、船の うしろ この m で すっかり 消える（AirBubble.fade）
const STRETCH_MAX := 3.5     # なみに のった 船が なにも であわない あいだ（秒）。これより 長いと まつ だけの くだに 見える
const FALL_SAY := "なみから おちた。つぎの なみを まとう"
const WAIT_TEXT := "なみを まってね"
const GATE_SAY := "せまい ところ クリア！"
const SLIP_SAY := "つるん！"
const HEART_SAY := "となりで しんぞうが どくん どくん！"
const DOOR_SAY := "とびらの まんなかを とおろう"
const RIDE_TEXT := "なみに のってる！"

var level: Node = null
var speed := 20.0
var body_cm := 25.0                   # 本物の からだでの 長さ（cm）。出す 数は ride_m を この 長さに なおす（おとなの 患者だけ）
var show_cm := true                   # 左上に センチを 出すか（こどもの 患者は 出さない：長さが たしかで ない）
var rung: Dictionary = {}             # いまの だんの 数（StageDB の "ladder" の 行）
var step := 1
var start_after := 0.6
var first_back := 8.0
var second_back := 10.0
var second_delay := 1.2
var door_half := 3.0
var door_rim := false
var bpm := 70.0
var saliva := 0                       # もって いる だえきの しずく（0〜3）
var saves := 0                        # だえきで すべった かず
var waves: Array[float] = []          # なみの 先頭の 位置（道の m）
var _wave_ids: Array[int] = []        # waves と 同じ ならびの 番号
var _amp: Array[float] = []           # waves と 同じ ならびの しまる 強さ（おちた なみは 0 へ ゆるむ）
var _lost := {}                       # おちた なみの 番号（その なみには もう のれない）
var _next_id := 0
var waves_made := 0                   # 作った なみの かず（テスト）
var falls := 0                        # なみから おちた かず
var max_carriers := 0                 # 同じ ときに 船を のせられた なみの かず（いちばん 多い とき。1 の はず。テスト）
var swallowed := false
var _swallow_t := 0.0
var _left_t := 0.0                    # 船が なみに のって いなくて、うしろから くる なみも ない 秒
var pickup_max := 0.0                 # おちてから また のるまでの 秒（いちばん 長い とき。テスト）
var _fall_wait := -1.0
var lumps: Array[FoodLump] = []
var bubbles: Array[AirBubble] = []
var riding := false
var ride_m := 0.0                     # なみに のって すすんだ きょり（m）
var ride_count := 0                   # なみに のった 回数
var bumps := 0                        # じゃまものに ぶつかった 回数（だえきで すべった ときは 数えない）
var soft_bumps := 0                   # やわらかい あわに はじかれた 回数（おちない。bumps にも 入る）
var shoves := 0                       # しんぞうの かべに おされた 回数
var _off := 0.0
var _since_ride := 9.0
var _last_prog := 0.0
var _best_prog := -INF
var _goal_prog := INF                 # ゴールの 面（道の m）
var _food_cp: Dictionary = {}         # ものしりカード「food」の 点（いちばん 近い かたまりを さす）
var _boost := 0.0
var _rings: Array[Dictionary] = []    # {node, prog, basis, t, glow, pinch, lit}
var _cardia: Dictionary = {}
var gates: Array[Dictionary] = []     # {prog, ring, lit, done, door}
var _clean := true                    # 前の ゲートから ぶつかって いない
var _gate_show := 0.0                 # 左上に「せまい ところ クリア！」を 出して いる のこりの 秒
const GATE_SHOW_SEC := 1.6
var gate_words := 0                   # よみだしに「せまい ところ クリア！」を 出した 回数（テストが 見る）
var _fall_said := false
var _flash_from := 0.0                # 光った ゲートの 道の m（その 先の わが ぱっと 光る）
var _flash := 0.0                     # のこりの 光（1 → 0）
var door_open := true
var door_holding := false             # しまった とびらの 前で まって いる
var door_hold_max := 0.0              # いちばん 長く まった 秒（テスト）
var door_open_bad := 0                # なみが 無いのに とびらが ひらいて いた フレーム（テスト。0 の はず）
var rim_bumps := 0
var silent_losses := 0                # ぶつからずに なみから はなれた かず（テスト。0 の はず）
var lane_max := 0.0                   # 船が いちばん はしへ いった よこ（m。テスト）
var _hold_t := 0.0
var _door_plug: StaticBody3D = null
var _door_said := false
var heart_zones: Array[Vector2] = []  # しんぞうの となりの ところ（道の m の はんい）
var heart_edge := 0.0                 # いちばん ふくらんだ ときの かべの ふちの よこ（m）
var beat := 0.0                       # いまの ふくらみ（0〜1）
var _beat_t := 0.0
var _beat_n := 0
var _heart_cd := 0.0
var _heart_said := false
var _pads: Array[MeshInstance3D] = []
var _pad_mat: StandardMaterial3D
var _shove_t := 0.0
var _shove_dir := 0.0
var _slide_t := 0.0
var _slide_dir := 0.0
var _flap: Node3D = null
var _flap_basis := Basis.IDENTITY
var _flap_prog := 0.0
var _flap_ang := EPI_OPEN
var _head: Node3D                     # いちばん 近い なみの 先頭（ものしりカード「wave」の 点）
var _readout: PanelContainer
var _readout_label: Label
var _readout_icons: Control
var _pulse := 0.0
var _slip_show := 0.0                 # 左上に「つるん！」を 出して いる のこりの 秒（ピコの ふきだしが ふさがって いても 見える）
var _box_on: StyleBoxFlat = T.rounded(Color(1.0, 0.86, 0.35, 0.92), 18, 0)
var _box_off: StyleBoxFlat = T.rounded(Color(1, 1, 1, 0.82), 18, 0)
var _box_result: StyleBoxFlat = null  # ついた あとの スタンプの 色の わく（_update_readout）
var result_shown := false             # 左上の よみだしが けっかの スタンプに なった（テストが 見る）


func setup(lvl: Node) -> void:
	level = lvl
	var st: Dictionary = lvl.stage
	var cfg: Dictionary = st.get("waves", {})
	step = int(st.get("step", 1))
	rung = st.get("rung", {})
	if rung.is_empty():
		rung = StageDB.ladder_row(st, step)
	speed = float(rung.get("speed", cfg.get("speed", speed)))
	second_delay = float(rung.get("second_delay", second_delay))
	door_half = float(rung.get("door_half", door_half))
	door_rim = bool(rung.get("rim", false))
	body_cm = float(cfg.get("body_cm", body_cm))
	start_after = float(cfg.get("start_after", start_after))
	first_back = float(cfg.get("first_back", first_back))
	second_back = float(cfg.get("second_back", second_back))
	_swallow_t = start_after
	var patient := {}
	if st.has("ep"):
		patient = EpisodeDB.PATIENTS.get(EpisodeDB.get_episode(st["ep"]).get("patient", ""), {})
	# こどもの 患者は センチを 出さない（場所だけ・おとなの 患者は 出す）
	show_cm = bool(patient.get("adult", true))
	bpm = float(patient.get("bpm", 70)) + float(rung.get("bpm_add", 0))
	# だえき：口で あつめた しずく（Game.trip）。テストは 場面の "saliva"。3 こまで
	var trip = Game.get("trip")
	var sv = st.get("saliva", trip.get("saliva", 0) if trip is Dictionary else 0)
	saliva = clampi(int(sv), 0, 3) if (sv is int or sv is float) else 0


func _ready() -> void:
	process_physics_priority = -10      # プレイヤーより 先に（carry を 入れてから 船が うごく）
	var path: LevelPath = level.path
	for n in level.env.find_children("NC_Ring_*", "MeshInstance3D", true, false):
		_rings.append(_ring_entry(n as Node3D))
		_rings[-1]["glow"] = _add_glow(n as MeshInstance3D)
	var c := level.env.find_child("NC_Cardia", true, false) as Node3D
	if c != null:
		_cardia = _ring_entry(c)
		_cardia["glow"] = _add_glow(c as MeshInstance3D)
	# きかんの あなを ふさぐ「当たるだけ」の 面（見えない。船は きかんに 入れない）
	var plug := level.env.find_child("TracheaPlug", true, false) as GeometryInstance3D
	if plug != null:
		plug.visible = false
	_setup_gates()
	_setup_goal()
	_flap = level.env.find_child("NC_Epiglottis", true, false) as Node3D
	if _flap != null:
		_flap_basis = _flap.transform.basis
		_flap_prog = path.progress_at(_flap.global_position)
		_set_flap(_flap_ang)
	_head = Node3D.new()
	_head.name = "WaveHead"
	add_child(_head)
	_head.global_position = path.start() + Vector3.DOWN * 1000.0   # なみが 来るまでは とおくに
	level._add_card_point("wave", Vector3.INF, _head)
	_setup_heart()
	_spawn_obstacles()
	for cp in level.card_points:
		if cp["key"] == "food":
			_food_cp = cp


func _add_glow(n: MeshInstance3D) -> StandardMaterial3D:
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# まぜる（足すと ピンクの 上の みどりが 白っぽく なって みどりに 見えない）。こさは アルファ（_set_glow）
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(1, 1, 1, 0)
	glow.disable_fog = true
	n.material_overlay = glow
	return glow


func _ring_entry(n: Node3D) -> Dictionary:
	var path: LevelPath = level.path
	var p := path.progress_at(n.global_position)
	var a: Vector3 = path.sample(maxf(p - 1.5, 0.0))["position"]
	var b: Vector3 = path.sample(minf(p + 1.5, path.total))["position"]
	var t := (b - a).normalized() if a.distance_to(b) > 0.01 else Vector3.FORWARD
	return {"node": n, "prog": p, "basis": n.global_transform.basis, "t": t, "pinch": 1.0, "lit": 0.0}


## せまい ところ："narrows" の わりに いちばん 近い わ。3 つめは い（胃）の とびら
func _setup_gates() -> void:
	var total: float = level.path.total
	for f in level.stage.get("narrows", []):
		var want := float(f) * total
		var best := {}
		for r in _rings:
			if best.is_empty() or absf(float(r["prog"]) - want) < absf(float(best["prog"]) - want):
				best = r
		if best.is_empty():
			continue
		best["pinch"] = GATE_PINCH
		gates.append({"prog": float(best["prog"]), "ring": best, "lit": false, "done": false, "door": false})
	if not _cardia.is_empty():
		gates.append({"prog": float(_cardia["prog"]) - FINISH_BEFORE, "ring": _cardia, "lit": false, "done": false, "door": true})
		_make_door_plug()
	if not gates.is_empty():
		level._add_card_point("narrow", (gates[0]["ring"]["node"] as Node3D).global_position, null)
	if not _cardia.is_empty():
		level._add_card_point("door", level.path.sample(maxf(float(_cardia["prog"]) - 14.0, 0.0))["position"], null)


## ゴールは とびらの すぐ 先（とびらを とおって い（胃）に 入る）
func _setup_goal() -> void:
	var path: LevelPath = level.path
	if level.goal == null:
		return
	if not _cardia.is_empty():
		var gp := minf(float(_cardia["prog"]) + GOAL_PAST, path.total)
		level.goal.global_position = (path.sample(gp)["position"] as Vector3) + Vector3.DOWN * 1.7
		_goal_prog = float(_cardia["prog"]) - FINISH_BEFORE
	else:
		_goal_prog = path.progress_at(level.goal.global_position)
	# ゴールの 光の はしらは くだの 天井を つきぬけ、輪の うしろの だいだい色の 板に 見える：くだでは 輪だけ（雰囲気画）
	var beam = level.goal.get("_beam")
	if beam is Node3D:
		(beam as Node3D).visible = false
	# 輪を カメラの ほうへ 35 度 かたむける：カメラは 輪と ほぼ 同じ 高さなので、水平の ままだと 黄色い 線に しか 見えない
	var gd: Vector3 = path.direction_at(level.goal.global_position)
	gd.y = 0.0
	if gd.length() > 0.01:
		var rgt := gd.normalized().cross(Vector3.UP)
		level.goal.global_basis = Basis(rgt, deg_to_rad(35.0)) * level.goal.global_basis


## しまった とびらの 見えない かべ（とびらの 面。船だけ とめる。ひらいて いる ときは 当たらない）
func _make_door_plug() -> void:
	var path: LevelPath = level.path
	var p := float(_cardia["prog"]) - 1.0
	var smp: Dictionary = path.sample(p)
	var d: Vector3 = smp["direction"]
	d.y = 0.0
	d = d.normalized()
	_door_plug = StaticBody3D.new()
	_door_plug.name = "DoorPlug"
	_door_plug.collision_layer = 0
	_door_plug.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(16.0, 14.0, 0.6)
	cs.shape = bs
	_door_plug.add_child(cs)
	add_child(_door_plug)
	_door_plug.global_position = smp["position"]
	_door_plug.global_basis = Basis.looking_at(d, Vector3.UP)


## 道の むきを のこして、それに 直角な むきだけ k 倍（わが しまる）、むきは f 倍（わが ふとる）
static func squeeze_basis(b0: Basis, t: Vector3, k: float, f: float) -> Basis:
	var cols: Array[Vector3] = []
	for i in 3:
		var e := Vector3.ZERO
		e[i] = 1.0
		cols.append(e * k + t * (t[i] * (f - k)))
	return Basis(cols[0], cols[1], cols[2]) * b0


func squeeze_at(p: float) -> float:
	var s := 0.0
	for i in waves.size():
		var d := (p - waves[i]) / SQUEEZE_W
		if absf(d) < 3.0:
			s = maxf(s, exp(-d * d) * _amp[i])
	return s


## なみを 1 つ はじめる（道の m）
func _start_wave(at: float) -> void:
	waves.append(at)
	_wave_ids.append(_next_id)
	_amp.append(1.0)
	_next_id += 1
	waves_made += 1


## のせられる なみ（おちて いない なみ）の 先頭。いちばん うしろの もの。なければ INF
func live_wave() -> float:
	var best := INF
	for i in waves.size():
		if not _lost.has(_wave_ids[i]):
			best = minf(best, waves[i])
	return best


## のせられる なみが 船の うしろ（のれる ところ を ふくむ）に あるか
func _live_wave_behind(pp: float) -> bool:
	for i in waves.size():
		if not _lost.has(_wave_ids[i]) and waves[i] <= pp + ZONE_FRONT + 4.0:
			return true
	return false


## いまの 2 つめの なみまでの 秒（3 かい おちたら みじかく）
func second_wait() -> float:
	return EASE_DELAY if falls >= 3 else second_delay


func _physics_process(delta: float) -> void:
	if level == null or not level.started or level.finished:
		_update_readout(delta)
		return
	var path: LevelPath = level.path
	var player: Player = level.player
	if player == null:
		return
	var pp := path.progress_at(player.global_position)
	# ごっくん（場面の はじめに 1 かいだけ）
	if not swallowed:
		_swallow_t -= delta
		if _swallow_t <= 0.0:
			swallowed = true
			Sfx.play("gulp")
			_start_wave(pp - first_back)
	# なみを すすめる。おちた なみは ゆるんで 消える
	for i in range(waves.size() - 1, -1, -1):
		waves[i] += speed * delta
		if _lost.has(_wave_ids[i]):
			_amp[i] = maxf(_amp[i] - delta / LOST_FADE, 0.0)
		if waves[i] > path.total + 12.0 or _amp[i] <= 0.0:
			waves.remove_at(i)
			_lost.erase(_wave_ids[i])
			_wave_ids.remove_at(i)
			_amp.remove_at(i)
	_update_door(pp, delta, player)
	_update_rings(delta)
	# いちばん 近い なみの 先頭（うしろから 来る なみ）
	var near := INF
	for wi in waves.size():
		var w := waves[wi]
		if not _lost.has(_wave_ids[wi]) and w <= pp + ZONE_FRONT and absf(pp - w) < absf(pp - near):
			near = w
	if near != INF:
		_head.global_position = path.sample(clampf(near + ZONE_FRONT * 0.5, 0.0, path.total))["position"]
	# のる
	_off = maxf(_off - delta, 0.0)
	var on := false
	var carriers := 0
	if _off <= 0.0 and player.control_enabled and player.hearts > 0 and pp < path.total - 2.0:
		var front := ZONE_FRONT + (4.0 if riding else 0.0)   # のって いる ときは 少し ゆるく（ふちで ついたり きえたり しない）
		for i in waves.size():
			if pp >= waves[i] - ZONE_BACK and pp <= waves[i] + front and not _lost.has(_wave_ids[i]):
				if not on:
					# なみが 船に ついて くる。船が おくれても なみは 船を おいて いかない（おちるのは ぶつかった ときだけ）
					waves[i] = clampf(waves[i], pp - RIDE_AHEAD, pp + ZONE_BACK * 0.5)
				on = true
				carriers += 1
	max_carriers = maxi(max_carriers, carriers)
	# のこされた 船：うしろから くる なみが ない まま 2 つめの なみの 秒 たつと、もう いちど おして くれる
	if swallowed and not on and not _live_wave_behind(pp):
		_left_t += delta
		if _left_t >= second_wait():
			_left_t = 0.0
			_start_wave(pp - second_back)
	else:
		_left_t = 0.0
	if _fall_wait >= 0.0:
		_fall_wait += delta
		if on:
			pickup_max = maxf(pickup_max, _fall_wait)
			_fall_wait = -1.0
	if on:
		var d: Vector3 = path.direction_at(player.global_position)
		player.carry_dir = d
		player.carry_speed = speed
		player.carry_exact = true
		if not riding and _since_ride > 0.6:
			ride_count += 1
			_pulse = 1.0
			Sfx.play("wave_catch")
		ride_m += maxf(pp - maxf(_best_prog, _last_prog), 0.0)   # もどって もう いちど とおった ところは 数えない
		_since_ride = 0.0
	else:
		_since_ride += delta
	# のって いた なみから はなれた（ぶつかって いないのに）：おちた ことに 数える（やさしく なる かずに 入る）
	if riding and not on and _off <= 0.0 and player.control_enabled and player.hearts > 0 and pp < path.total - 2.0 and falls < 5:
		silent_losses += 1
		_lose_wave(pp)
	riding = on
	_check_gates(pp, player)
	_last_prog = pp
	_best_prog = maxf(_best_prog, pp)
	# ゴールの 面を こえたら つき（とびらの ゲートと 同じ 面：先に ゲートを 数える。ふちで はねかえった コマは 船が もどって
	# いるので、いまの 位置で 見る）
	var gp_now := path.progress_at(player.global_position)
	if gp_now >= _goal_prog and level.goal != null and not level.goal.locked:
		_check_gates(gp_now, player)
		if path.progress_at(player.global_position) >= _goal_prog:
			level.goal.on_player_touch(player)
	_boost = lerpf(_boost, 1.0 if on else 0.0, 1.0 - exp(-4.0 * delta))
	if level.camera != null and "boost" in level.camera:
		level.camera.boost = _boost
	var ship_side := _side_of(player.global_position, pp)
	_keep_in_lane(pp, ship_side, player)
	_update_heart(pp, ship_side, delta, player)
	_update_obstacles(pp, ship_side, delta)
	# よこへの おし（しんぞうの かべ・だえきの つるん）
	var right := _right_at(pp)
	if _shove_t > 0.0:
		_shove_t -= delta
		player.external_push += right * _shove_dir * SHOVE_SPEED
	if _slide_t > 0.0:
		_slide_t -= delta
		player.external_push += right * _slide_dir * SLIDE_SPEED
	# こうとうがい：ミクロごうが 近づくと とじる（一度 とじたら ひらかない）
	if _flap != null:
		var want := lerpf(EPI_OPEN, EPI_SHUT, smoothstep(_flap_prog - EPI_CLOSE[0], _flap_prog - EPI_CLOSE[1], pp))
		_flap_ang = minf(_flap_ang, want)
		_set_flap(_flap_ang)
	_update_readout(delta)


# ---------------------------------------------------------------- わ・ゲート・とびら
func _update_rings(delta: float) -> void:
	_flash = maxf(_flash - delta / GATE_FLASH_SEC, 0.0)
	for r in _rings:
		var a := squeeze_at(r["prog"])
		var k := (1.0 - SQUEEZE * a) * float(r["pinch"])
		(r["node"] as Node3D).global_transform.basis = squeeze_basis(r["basis"], r["t"], k, 1.0 + 0.35 * a)
		# 光った ゲートの わ そのものは 光らせない：光る ときには 船の 位置で、カメラと 船の あいだに 入り 画面の
		# 半分を みどりで ふさいだ（うすく まぜると ピンクの 上で にごった 茶色）。光は 前を はしる 帯と 左上の わの しるしで 見せる
		r["lit"] = 0.0
		var fl := 0.0
		var dp := float(r["prog"]) - _flash_from
		if _flash > 0.0:
			# みどりの 光の 帯が 船の 前を はしる（わ 1〜2 本ずつ こく 光る。帯の ふちだけ 0.15 秒で きりかわる）
			var head := GATE_FLASH_FROM + GATE_FLASH_LEN * (1.0 - _flash)
			fl = clampf((dp - (head - GATE_FLASH_W)) / 1.5, 0.0, 1.0) * clampf((head - dp) / 1.5, 0.0, 1.0)
		_set_glow(r["glow"], 0.3 * a, Color(1, 1, 1), 0.85 * maxf(float(r["lit"]), fl))
	if not _cardia.is_empty():
		var want := DOOR_OPEN_K if door_open else DOOR_SHUT_K
		var cur := float(_cardia.get("k", DOOR_SHUT_K if not door_open else 1.0))
		cur = move_toward(cur, want, delta * 2.5)
		_cardia["k"] = cur
		(_cardia["node"] as Node3D).global_transform.basis = squeeze_basis(_cardia["basis"], _cardia["t"], cur, 1.0)
		_cardia["lit"] = 0.0   # とびらの わも 光らせない（とおりぬける とき 画面いっぱいの みどりに なった）
		var open_a := 0.2 * clampf((cur - DOOR_SHUT_K) / (DOOR_OPEN_K - DOOR_SHUT_K), 0.0, 1.0)
		_set_glow(_cardia["glow"], open_a, Color(1.0, 0.85, 0.9), 0.85 * float(_cardia["lit"]))


## わの 上に まぜる 色：しまる（ぽっと 明るい ピンク、こさ warm）と ゲートの みどり（こさ green）。みどりが 勝つ
func _set_glow(m: StandardMaterial3D, warm: float, warm_col: Color, green: float) -> void:
	var wc := SQUEEZE_GLOW.lerp(warm_col, 0.5).lightened(0.3)
	var a := maxf(warm, green)
	var c := wc.lerp(GATE_GLOW, clampf(green / maxf(a, 0.001), 0.0, 1.0)) if a > 0.0 else wc
	m.albedo_color = Color(c.r, c.g, c.b, a)


## ゲートを こえた しゅんかん：なみに のって いて、前の ゲートから ぶつかって いなければ 光る
func _check_gates(pp: float, player: Player) -> void:
	for g in gates:
		if g["done"] or pp < float(g["prog"]):
			continue
		if g["door"] and _last_prog < float(g["prog"]) and _rim_bump(pp, player):
			return
		g["done"] = true
		g["lit"] = riding and _clean
		_clean = true
		if g["lit"]:
			_flash_from = float(g["prog"])
			_flash = 1.0
			Sfx.play("gate_lit")
			# 左上の よみだしに 出す（ピコの ふきだしには 出さない：よみだしの わが みどりに なるのと 同じ ことを 2 か所で 言わない）。
			# とびらの ゲートは 出さない：すぐ クリアで、ピコが「せまい ところ 3つ ぜんぶ…」と 言う（同じ しらせを 2 か所に 出さない）
			if not g["door"]:
				_gate_show = GATE_SHOW_SEC
				gate_words += 1


## とびらの ふち（2 だんめ から）：まんなかから door_half m より 外を とおると ぶつかって とびらの 前へ もどる。おちる
func _rim_bump(pp: float, player: Player) -> bool:
	# 1 場面に 1 かいまで（↑ や ← だけを おして いる 子が とびらの 前で なんども はねかえされない）
	if not door_rim or falls >= 5 or rim_bumps >= 1:
		return false
	var side := _side_of(player.global_position, pp)
	if absf(side) <= door_half:
		return false
	if saliva > 0:
		# だえきで つるん：ふちを すべって まんなかへ（なみに のった まま。とびらは 光らない）
		_use_saliva(-signf(side), null)
		return false
	rim_bumps += 1
	# ふちは やわらかい：船を とびらの 前（RIM_BACK m）の まんなかへ もどす（つぎの なみで まんなかを とおれる。
	# はしに のこすと、おした まま の 子は また ふちへ いって なんども ぶつかった）
	var back := float(_cardia["prog"]) - RIM_BACK
	var smp: Dictionary = level.path.sample(back)
	var keep_side := 0.0
	player.global_position = (smp["position"] as Vector3) + _right_at(back) * keep_side + Vector3.UP * (player.global_position.y - (smp["position"] as Vector3).y)
	player.bump(player.global_position + (smp["direction"] as Vector3) * 2.0, 5.0, 0.6)
	_lose_wave(pp)
	Sfx.play("bubble_bump")
	_last_prog = back
	return true


## とびら：おちて いない なみが とびらを DOOR_AFTER m こえるまで ひらく。しまって いる ときは 見えない かべ
func _update_door(pp: float, delta: float, player: Player) -> void:
	if _cardia.is_empty():
		return
	var cp := float(_cardia["prog"])
	var lw := live_wave()
	var was := door_open
	door_open = swallowed and lw != INF and lw < cp + DOOR_AFTER
	if door_open and (lw == INF):
		door_open_bad += 1
	if was and not door_open and swallowed:
		Sfx.play("gate_close", 1.0, -6.0)
	elif door_open and not was:
		Sfx.play("gate_open", 1.0, -6.0)
	# 船が とびらを まだ こえて いない ときだけ かべを 出す（とおりぬけて いる とちゅうで はさまない）
	if _door_plug != null:
		_door_plug.collision_layer = 1 if (not door_open and pp < cp - 2.0) else 0
	door_holding = not door_open and not riding and pp > cp - 8.0 and pp < cp
	if door_holding:
		if _hold_t == 0.0:
			Sfx.play("locked", 1.0, -6.0)
		_hold_t += delta
		door_hold_max = maxf(door_hold_max, _hold_t)
	else:
		_hold_t = 0.0
	if door_rim and not _door_said and pp > cp - 45.0 and pp < cp:
		_door_said = true
		Game.say_soft(DOOR_SAY, 2.5)


# ---------------------------------------------------------------- じゃまもの（かたまり・あわ）
## じゃまものの ならび（データから。テストも これで フェアかを しらべる）。[{kind, meet, side, r, v}]
## meet ＝ ずっと なみに のった 船と であう 道の m。かたまりは ゆっくり くだるので、はじめの 位置は であう 時から もどして きめる。
## かたまりの ある 場面では、かたまりに 近すぎる あわは 出さない（じゃまものの あいだを gap_s 秒 いじょう あける）
static func plan(stage: Dictionary, row: Dictionary, total: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var spd := float(row.get("speed", 20.0))
	var gap := float(row.get("gap_s", 1.5)) * spd
	var lump_at: Array = stage.get("lump_at", [])
	var n_lumps := int(stage.get("lumps", 0))
	for i in n_lumps:
		var la: Array = lump_at[i % maxi(lump_at.size(), 1)] if not lump_at.is_empty() else [float(i + 1) / float(n_lumps + 1), 0.0]
		var r := 1.25 + 0.3 * float(i % 3) / 2.0
		out.append({"kind": "lump", "meet": float(la[0]) * total, "side": float(la[1]), "r": r,
			"v": LUMP_SPEED * (0.85 + 0.3 * float((i * 7) % 5) / 4.0)})
	var nb := int(row.get("bubbles", 0))
	# かたまりも あわも 無い だん（1 だんめを かたまり なしで とおる：やさしく した とおりみち・場所だけ）は "ease_bubbles" の
	# あわ（ゆれは だんの まま 0）。なにも しなくて よい くだには しない
	if nb == 0 and n_lumps == 0:
		nb = int(stage.get("ease_bubbles", 0))
	var bub: Array = stage.get("bubble_at", [])
	for i in mini(nb, bub.size()):
		var m := float(bub[i][0]) * total
		var ok := true
		for o in out:
			if o["kind"] == "lump" and absf(float(o["meet"]) - m) < gap:
				ok = false
		if ok:
			out.append({"kind": "bubble", "meet": m, "side": float(bub[i][1]), "r": BUBBLE_R, "v": 0.0,
				"soft": i >= int(row.get("soft_from", 99))})
	out.sort_custom(func(a, b): return a["meet"] < b["meet"])
	return out


## なみに のった 船が なにも であわない いちばん 長い あいだ：{sec, from, to}（道の m）。from_m から さいごの せまい ところ
## （い（胃）の とびら）まで。であう もの ＝ じゃまもの（plan の meet）・せまい ところ・しんぞうの かべの ところ（中は ずっと）。
## 秒は だんの なみの はやさで。gate_at は せまい ところの 道の m（gates の prog）
static func quiet_stretch(stage: Dictionary, row: Dictionary, total: float, gate_at: Array, from_m := 0.0) -> Dictionary:
	var spd := float(row.get("speed", 20.0))
	var end := float(gate_at[-1]) if not gate_at.is_empty() else total
	var pts: Array[float] = [from_m, end]
	for o in plan(stage, row, total):
		pts.append(float(o["meet"]))
	for g in gate_at:
		pts.append(float(g))
	var zones: Array[Vector2] = []
	var hz: Dictionary = stage.get("heart_zones", {})
	for key in row.get("heart", []):
		if hz.has(key):
			var z := Vector2(float(hz[key][0]) * total, float(hz[key][1]) * total)
			zones.append(z)
			pts.append(z.x)
			pts.append(z.y)
	var inside: Array[float] = []
	for q in pts:
		if q >= from_m and q <= end:
			inside.append(q)
	inside.sort()
	var best := {"sec": 0.0, "from": from_m, "to": from_m}
	for i in range(1, inside.size()):
		var a := inside[i - 1]
		var b := inside[i]
		var busy := false
		for z in zones:
			if a >= z.x - 0.01 and b <= z.y + 0.01:
				busy = true
		if busy:
			continue
		if (b - a) / spd > float(best["sec"]):
			best = {"sec": (b - a) / spd, "from": a, "to": b}
	return best


func _spawn_obstacles() -> void:
	var path: LevelPath = level.path
	var sway := float(rung.get("sway", 0.0))
	var spawn := path.progress_at(level.player.global_position) if level.player != null else 4.0
	var k := 0
	for o in plan(level.stage, rung, path.total):
		if o["kind"] == "lump":
			var lp := LumpScript.new()
			lp.peri = self
			lp.radius = o["r"]
			lp.base_speed = o["v"]
			# であう 時（のみこんで ＋ 0.3 秒で のって、そこから なみの はやさ）から もどした はじめの 位置
			var t_meet := start_after + 0.3 + maxf(float(o["meet"]) - spawn, 0.0) / speed
			lp.prog = float(o["meet"]) - lp.base_speed * t_meet
			lp.side = o["side"]
			add_child(lp)
			lumps.append(lp)
			_place_obstacle(lp, 0.0)
			level._add_card_point("food", Vector3.INF, lp)
		else:
			var b := BubbleScript.new()
			b.peri = self
			b.radius = o["r"]
			b.prog = o["meet"]
			b.base_side = o["side"]
			b.side = o["side"]
			b.sway = sway
			b.soft = bool(o.get("soft", false))
			b.phase = float(k) * 1.7
			k += 1
			add_child(b)
			bubbles.append(b)
			_place_obstacle(b, 0.0)
			level._add_card_point("air", Vector3.INF, b)


func _update_obstacles(pp: float, ship_side: float, delta: float) -> void:
	var path: LevelPath = level.path
	var nearest: FoodLump = null
	var nd := INF
	var player: Player = level.player
	var lw := live_wave()
	for lp in lumps:
		if lp.gone:
			continue
		var before := lp.prog
		if lp.carried:
			# なみの わが おして いっしょに はこぶ（わの すぐ 前）
			lp.prog = maxf(lp.prog, lw + 0.5) if lw != INF else lp.prog + speed * delta
		else:
			lp.prog += lp.base_speed * delta
			if lw != INF and lw >= lp.prog - 1.0 and lw < lp.prog + 3.0:
				lp.carried = true
				lp.prog = lw + 0.5
		# うしろから 来て 船に かさなりそうな かたまりは よこへ よける（すりぬけない）
		if not lp.carried:
			var keep := lp.radius + LUMP_KEEP
			if before <= pp and lp.prog > pp - keep and absf(lp.side - ship_side) < keep:
				var away := signf(lp.side - ship_side)
				if away == 0.0:
					away = 1.0 if ship_side <= 0.0 else -1.0
				lp.side = clampf(lp.side + away * 8.0 * delta, -LUMP_SIDE_MAX, LUMP_SIDE_MAX)
				if absf(lp.side - ship_side) < keep:
					lp.prog = minf(lp.prog, pp - keep)
		if lp.prog > path.total - LUMP_END:
			lp.gone = true          # い（胃）に 入った
			lp.visible = false
			continue
		lp.scale = Vector3.ONE * clampf((path.total - LUMP_END - lp.prog) / 10.0, 0.05, 1.0) * _ease_scale(lp.prog, pp)
		_ease_look(lp, pp)
		_place_obstacle(lp, lp.prog - before)
		var dd := lp.global_position.distance_squared_to(player.global_position)
		if dd < nd:
			nd = dd
			nearest = lp
	for b in bubbles:
		b.t += delta
		if b.prog > pp and falls < 3:
			b.side = b.base_side + b.sway * sin(TAU * b.t / 3.0 + b.phase)
		b.scale = Vector3.ONE * _ease_scale(b.prog, pp)
		# とおりすぎた あわは うすく 消える（船の うしろで カメラの よこを 大きな 丸が とおらない）。船の とどかない よこの
		# あわ（かべぎわの はんたいがわ）は 船の 前 BUBBLE_FADE_M m から うすく なり、船と ならぶ ときには 消えて いる
		# （ならんだ ときに カメラの すぐ よこを 大きな 丸が とおった）。とどく あわは ぶつかる まで ふつうに 見せる
		if absf(b.side - ship_side) > b.radius + BUBBLE_REACH:
			b.fade = minf(b.fade, clampf((b.prog - pp) / BUBBLE_FADE_M, 0.0, 1.0)) if b.prog < pp + BUBBLE_FADE_M else 1.0
		else:
			b.fade = clampf(1.0 - (pp - b.prog) / BUBBLE_FADE_M, 0.0, 1.0)
		_ease_look(b, pp)
		_place_obstacle(b, 0.0)
	# ものしりカード「food」は いちばん 近い かたまりで 見つかる
	if nearest != null and not _food_cp.is_empty():
		_food_cp["node"] = nearest


## 3 かい おちたら 前の じゃまものは 0.8 倍
func _ease_scale(prog: float, pp: float) -> float:
	return 0.8 if falls >= 3 and prog > pp else 1.0


## 5 かい おちたら 前と よこの じゃまものは すけて ぶつからない（よこに ならんだ ものも。前だけだと 6 かいめが あった）
func _ease_look(o: Node3D, pp: float) -> void:
	var ghost: bool = falls >= 5 and float(o.get("prog")) > pp - float(o.get("radius")) - 2.0
	if ghost != bool(o.get("ghost")):
		o.set("ghost", ghost)


func _place_obstacle(o: Node3D, moved: float) -> void:
	var path: LevelPath = level.path
	var prog: float = o.get("prog")
	var s: Dictionary = path.sample(clampf(prog, 0.0, path.total))
	var d: Vector3 = s["direction"]
	var flat := Vector3(d.x, 0.0, d.z).normalized()
	var right := flat.cross(Vector3.UP)
	var p: Vector3 = s["position"] + d * minf(prog, 0.0) + right * float(o.get("side"))
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 4.0, p + Vector3.DOWN * 14.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var y: float = hit["position"].y if not hit.is_empty() else p.y - 2.5
	var r: float = o.get("radius")
	if o is FoodLump:
		o.global_position = Vector3(p.x, y + r * 0.72, p.z)
		if flat.length() > 0.1:
			o.look_at(o.global_position + flat, Vector3.UP)
		(o as FoodLump)._body.rotation.x -= moved / r * 0.6
	else:
		o.global_position = Vector3(p.x, y + r + 0.3, p.z)


## かたまり・あわに ふれた（Area3D の on_player_touch から）
func on_lump_touched(lp: Node3D, player: Node) -> void:
	on_obstacle_touched(lp, player)


func on_obstacle_touched(o: Node3D, player: Node) -> void:
	# 5 かい おちたら もう おちない（6 かいめは ない。すけて いない よこや うしろの ものでも）
	if level == null or level.finished or _off > 0.0 or falls >= 5:
		return
	if bool(o.get("carried")) or bool(o.get("ghost")) or float(o.get("spent")) > 0.0:
		return
	var pp: float = level.path.progress_at(player.global_position)
	var ship_side := _side_of(player.global_position, pp)
	var away := signf(ship_side - float(o.get("side")))
	if away == 0.0:
		away = -1.0 if float(o.get("side")) >= 0.0 else 1.0
	if o is AirBubble and (o as AirBubble).soft:
		_soft_bump(away, o, ship_side)
		return
	if saliva > 0:
		_use_saliva(away, o)
		return
	_off = OFF_TIME
	_lose_wave(pp)
	bumps += 1
	o.set("spent", 0.6)
	# じゃまものも ぷるんと よこへ ずれる（同じ ものに なんども ぶつからない）
	if o is FoodLump:
		var lp := o as FoodLump
		lp.side = clampf(lp.side - away * 2.4, -LUMP_SIDE_MAX, LUMP_SIDE_MAX)
		if absf(lp.side - ship_side) < 1.5:
			lp.side = clampf(ship_side + away * 2.6, -LUMP_SIDE_MAX, LUMP_SIDE_MAX)
	elif o is AirBubble:
		# あわも ぷるんと よこへ（かべぎわの あわに、つぎの なみで また ぶつからない。前は おした まま の 子が 5 かい ぶつかった）
		var ab := o as AirBubble
		ab.base_side = clampf(ab.base_side - away * 2.6, -LUMP_SIDE_MAX, LUMP_SIDE_MAX)
		if absf(ab.base_side - ship_side) < 2.0:
			ab.base_side = clampf(ship_side + away * 2.8, -LUMP_SIDE_MAX, LUMP_SIDE_MAX)
		ab.side = ab.base_side
	if o.has_method("wobble"):
		o.wobble()
	(player as Player).bump(o.global_position, 7.0, BUMP_SLOW)
	if o is FoodLump:
		Sfx.play("lump_bump")
	else:
		Sfx.play("bubble_bump")


## だえきで つるん：よこへ やく 1.5 m すべって なみに のった まま（おちない・なくす 時間 なし）。
## ぶつかった ことには かわりないので、つぎの せまい ところは 光らない（_clean ＝ false）
func _use_saliva(away: float, o: Node3D) -> void:
	saliva -= 1
	saves += 1
	_clean = false
	_slide_t = SLIDE_TIME
	_slide_dir = away
	Sfx.play("slip")
	_slip_show = 1.2
	_pulse = 1.0   #「つるん！」は 左上の よみだしだけ（前は ピコの ふきだしにも 出て 2 か所に 同じ ことば）
	if o != null:
		o.set("spent", 1.0)
		if o.has_method("wobble"):
			o.wobble()


## やわらかい あわ（1 だんめの まんなか。やさしく した とおりみち・場所だけ）：ぽよん と よこへ はじかれて なみに のった まま
## （おちない・なくす 時間 なし。だえきは つかわない）。ぶつかった ことには かわりないので、つぎの せまい ところは 光らない
func _soft_bump(away: float, o: Node3D, ship_side: float) -> void:
	bumps += 1
	soft_bumps += 1
	_clean = false
	_slide_t = SLIDE_TIME
	_slide_dir = away
	_pulse = 1.0
	o.set("spent", 1.0)
	if o is AirBubble:
		var ab := o as AirBubble
		ab.base_side = clampf(ab.base_side - away * 2.6, -LUMP_SIDE_MAX, LUMP_SIDE_MAX)
		if absf(ab.base_side - ship_side) < 2.0:
			ab.base_side = clampf(ship_side + away * 2.8, -LUMP_SIDE_MAX, LUMP_SIDE_MAX)
		ab.side = ab.base_side
	if o.has_method("wobble"):
		o.wobble()
	Sfx.play("bubble_bump")


## いま のって いる なみ（と すぐ うしろに 来て いる なみ）から おちる
func _lose_wave(pp: float) -> void:
	for i in waves.size():
		if waves[i] > pp - 12.0 and waves[i] < pp + ZONE_FRONT + 6.0:
			_lost[_wave_ids[i]] = true
	riding = false
	_clean = false
	falls += 1
	_fall_wait = 0.0
	_left_t = 0.0
	# はじめて おちた ときに 言う（ほかの 文が 出て いたら つぎに おちた とき）
	if not _fall_said and not Game.hud_busy():
		_fall_said = true
		Game.say_soft(FALL_SAY, 2.5)


# ---------------------------------------------------------------- しんぞうの となり
func _setup_heart() -> void:
	var total: float = level.path.total
	var zones: Dictionary = level.stage.get("heart_zones", {})
	for key in rung.get("heart", []):
		if zones.has(key):
			heart_zones.append(Vector2(float(zones[key][0]) * total, float(zones[key][1]) * total))
	heart_edge = float(rung.get("heart_edge", -0.8))
	if heart_zones.is_empty():
		return
	_pad_mat = StandardMaterial3D.new()
	_pad_mat.albedo_color = Color("#F6AEBB")
	_pad_mat.roughness = 0.6
	_pad_mat.rim_enabled = true
	_pad_mat.rim = 0.4
	_pad_mat.emission_enabled = true
	_pad_mat.emission = Color("#F6AEBB")
	_pad_mat.emission_energy_multiplier = 0.2
	for z in heart_zones:
		var p := z.x + 3.0
		while p <= z.y - 2.0:
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 1.0
			sm.height = 2.0
			sm.radial_segments = 24
			sm.rings = 12
			mi.mesh = sm
			mi.material_override = _pad_mat
			mi.set_meta("prog", p)
			add_child(mi)
			_pads.append(mi)
			p += 5.5
		level._add_card_point("heart", level.path.sample(z.x + 6.0)["position"], null)
	_place_pads()


## かべの ふちの よこ（m）：ふくらみ b（0〜1）で HEART_REST から heart_edge まで
func heart_reach(b: float) -> float:
	return lerpf(HEART_REST, heart_edge, b)


func in_heart_zone(pp: float) -> bool:
	for z in heart_zones:
		if pp >= z.x and pp <= z.y:
			return true
	return false


## どくん の かたち（1 かいの うちの 時 t 秒）：0.10 秒で ふくらみ、0.10 秒 そのまま、0.22 秒で もどる。あとに 小さい「どっ」
static func beat_shape(t: float, period: float) -> float:
	var main := 0.0
	if t < 0.10:
		main = t / 0.10
	elif t < 0.20:
		main = 1.0
	elif t < 0.42:
		main = 1.0 - (t - 0.20) / 0.22
	var t2 := t - period * 0.42
	var second := 0.0
	if t2 > 0.0 and t2 < 0.3:
		second = 0.3 * sin(PI * t2 / 0.3)
	return maxf(main, second)


func _update_heart(pp: float, ship_side: float, delta: float, player: Player) -> void:
	if heart_zones.is_empty():
		return
	var period := 60.0 / maxf(bpm, 30.0)
	_beat_t += delta
	if _beat_t >= period:
		_beat_t -= period
		_beat_n += 1
		var near := false
		for z in heart_zones:
			if pp > z.x - 40.0 and pp < z.y + 5.0:
				near = true
		if near:
			Sfx.play("heartbeat", 1.0, -6.0)
	beat = beat_shape(_beat_t, period)
	_place_pads()
	_heart_cd = maxf(_heart_cd - delta, 0.0)
	for z in heart_zones:
		if not _heart_said and pp > z.x - 25.0 and pp < z.y:
			_heart_said = true
			Game.say_soft(HEART_SAY, 2.5)
	if not in_heart_zone(pp) or _heart_cd > 0.0 or beat < 0.6:
		return
	var reach := heart_reach(beat)
	# かべの がわ（HEART_WALL）から 見て、船の ふちが かべの ふちより 内がわ なら さわった
	if _touches_wall(ship_side, reach):
		_heart_cd = HEART_CD
		shoves += 1
		_shove_t = SHOVE_TIME
		_shove_dir = -HEART_WALL
		Sfx.play("heartbeat")


## 船（よこ ship_side、半分の はば 0.55）が かべの ふち reach に とどくか
func _touches_wall(ship_side: float, reach: float) -> bool:
	if HEART_WALL < 0.0:
		return ship_side - 0.55 < reach
	return ship_side + 0.55 > -reach


func _place_pads() -> void:
	var path: LevelPath = level.path
	var reach := heart_reach(beat)
	for mi in _pads:
		var p: float = mi.get_meta("prog")
		var smp: Dictionary = path.sample(p)
		var right := _right_at(p)
		var d: Vector3 = smp["direction"]
		var flat := Vector3(d.x, 0.0, d.z).normalized()
		# まるい ふくらみ：かべの 中（よこ 6.4 m）に 中心、よこの 半径で ふちが reach まで とどく
		var cx := 6.4
		var rx := cx - absf(reach)
		var pos: Vector3 = (smp["position"] as Vector3) + right * (HEART_WALL * cx) + Vector3.DOWN * 1.2
		mi.global_position = pos
		mi.global_basis = Basis(right, Vector3.UP, -flat).scaled(Vector3(rx, 2.6, 3.0))
	if _pad_mat != null:
		_pad_mat.emission_energy_multiplier = 0.15 + 0.35 * beat


# ---------------------------------------------------------------- 道の よこ
## 船が いける よこの はば（sgn の がわ。m）。しんぞうの となりでは しんぞうの がわを ふくらみの 手前まで に せまく する
## （前は かべまで いけて、ふくらみの うしろに 入った カメラが 2〜3 秒 ピンク いちめんに なった）
func lane_edge(pp: float, sgn: float) -> float:
	var e := RIDE_HALF
	if sgn == signf(HEART_WALL):
		for z in heart_zones:
			var k := smoothstep(z.x - 10.0, z.x - 2.0, pp) * (1.0 - smoothstep(z.y + 1.0, z.y + 6.0, pp))
			e = minf(e, lerpf(RIDE_HALF, absf(HEART_REST) - HEART_KEEP, k))
	return e


## はばの 外に 出た 船を やわらかく まんなかへ おしもどす（かべに こすって なみから おちない。かべぎわの 道を なくす）
func _keep_in_lane(pp: float, side: float, player: Player) -> void:
	if riding and pp > 20.0:
		lane_max = maxf(lane_max, absf(side))   # なみに のって いる とき（ぶつかって はねた ときは 数えない）
	if pp >= _goal_prog or side == 0.0:
		return
	var sgn := signf(side)
	var over := absf(side) - lane_edge(pp, sgn)
	if over > 0.0:
		var out := _right_at(pp) * sgn
		var k := clampf(over / LANE_SOFT, 0.0, 1.0)
		# 外へ むかう はやさを けしてから（はやい よこの うごきでも 1 m いじょう はみださない）まんなかへ おす
		var vout := player.velocity.dot(out)
		if vout > 0.0:
			player.velocity -= out * vout * k
		player.external_push -= out * LANE_PUSH * k

## 道の まんなかから 右へ 何 m か（左は −）
func _side_of(pos: Vector3, prog: float) -> float:
	var smp: Dictionary = level.path.sample(clampf(prog, 0.0, level.path.total))
	var dd: Vector3 = smp["direction"]
	var right := Vector3(dd.x, 0.0, dd.z).normalized().cross(Vector3.UP)
	return (pos - (smp["position"] as Vector3)).dot(right)


func _right_at(prog: float) -> Vector3:
	var dd: Vector3 = level.path.sample(clampf(prog, 0.0, level.path.total))["direction"]
	return Vector3(dd.x, 0.0, dd.z).normalized().cross(Vector3.UP)


func _set_flap(deg: float) -> void:
	_flap.transform.basis = _flap_basis * Basis(Vector3.RIGHT, deg_to_rad(deg))


# ---------------------------------------------------------------- 自動操縦（テスト）
## 先 look m の じゃまもの・しんぞうの かべ・とびらを よける よこの 位置（m）
func pilot_side(pp: float, cur: float, look := 45.0) -> float:
	var best := cur
	var best_cost := INF
	var cp := float(_cardia.get("prog", INF))
	var x := -3.6
	while x <= 3.61:
		var cost := absf(x - cur) * 0.15 + absf(x) * 0.02
		for o in lumps + bubbles:
			if bool(o.get("gone")) or bool(o.get("carried")) or bool(o.get("ghost")):
				continue
			var op: float = o.prog
			if op < pp - 1.0 or op > pp + look:
				continue
			var reach: float = o.radius * float(o.scale.x) + SHIP_R + 0.6
			var os: float = o.side
			if o is AirBubble:
				reach += (o as AirBubble).sway
				os = (o as AirBubble).base_side
			if absf(x - os) < reach:
				cost += 10.0
		for z in heart_zones:
			if pp + look > z.x and pp < z.y and x - 0.55 < heart_edge + 0.6:
				cost += 5.0
		if cp != INF and pp > cp - 40.0 and absf(x) > door_half - 0.8:
			cost += 20.0
		if cost < best_cost:
			best_cost = cost
			best = x
		x += 0.2
	return best


# ---------------------------------------------------------------- おわり
## クリアの ひとこと：場所の ひとこと ＋ きれいに とおれた せまい ところの かず（とおれなかった かずは 言わない）
func clear_text(base: String) -> String:
	var n := gates_lit()
	if n >= gates.size() and n > 0:
		return "%s せまい ところ %dつ ぜんぶ きれいに とおれた！" % [base, n]
	if n > 0:
		return "%s せまい ところ %dつ きれいに とおれた！" % [base, n]
	return base


func gates_lit() -> int:
	var n := 0
	for g in gates:
		if g["lit"]:
			n += 1
	return n


## テスト・記録用（steer_trace）
func gates_text() -> String:
	var s := ""
	for g in gates:
		s += "O" if g["lit"] else ("x" if g["done"] else "-")
	return s


## 場面の けっか（A5）：kind "wave"、value ＝ 光った ゲートの かず。tier 3 ＝ 3 つ（ひとのみ）、2 ＝ 1〜2（なみのり）、1 ＝ 0（とうちゃく）
func result() -> Dictionary:
	var n := gates_lit()
	return {"kind": "wave", "tier": 3 if n >= 3 else (2 if n >= 1 else 1), "value": n, "falls": falls}


## なみに のって すすんだ 長さを 本物の からだの センチに なおした 数（カードの「やく 25 センチ」と 合う）
func ride_cm() -> int:
	var total: float = level.path.total if level != null and level.path != null else 0.0
	if total <= 0.0:
		return 0
	return int(round(clampf(ride_m / total, 0.0, 1.0) * body_cm))


# ---------------------------------------------------------------- 左上の よみだし
## 1 だんめ：なみの しるしと 文。2 だんめ：せまい ところの わの しるし 3 つ（光ったら みどりで ぬる）と だえきの しずく
func _make_readout() -> void:
	if Game.hud == null or not is_instance_valid(Game.hud):
		return
	_readout = PanelContainer.new()
	_readout.name = "RideReadout"
	_readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_readout.position = Vector2(24, 84)
	_readout.add_theme_stylebox_override("panel", _box_off)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(40, 34)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func(): _draw_wave_icon(icon))
	hb.add_child(icon)
	_readout_label = T.label("", 24, T.INK)
	hb.add_child(_readout_label)
	vb.add_child(hb)
	_readout_icons = Control.new()
	_readout_icons.name = "GateIcons"
	_readout_icons.custom_minimum_size = Vector2(40 + 3 * 34 + 3 * 22 + 8, 30)
	_readout_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_readout_icons.draw.connect(func(): _draw_gate_icons(_readout_icons))
	vb.add_child(_readout_icons)
	_readout.add_child(vb)
	Game.hud.add_child(_readout)


## なみの しるし（字で なく 形で 描く：ブラウザ版の フォントに 無い 記号を つかわない）
func _draw_wave_icon(c: Control) -> void:
	var col := Color(0.93, 0.42, 0.5) if riding else Color(0.75, 0.55, 0.6)
	if result_shown:
		col = RouteLine.EDGE
	for row in 2:
		var pts := PackedVector2Array()
		for i in 21:
			var x := 2.0 + i * 1.8
			pts.append(Vector2(x, 11.0 + row * 12.0 + sin(i * 0.62 + (Time.get_ticks_msec() * 0.008 if riding else 0.0)) * 4.0))
		c.draw_polyline(pts, col, 4.0, true)


## わの しるし 3 つ（まだ ＝ わくだけ、光った ＝ みどりで ぬる。赤には しない）と だえきの しずく（もって いる かず）
func _draw_gate_icons(c: Control) -> void:
	var y := 15.0
	var x := 48.0 + 12.0
	var n := maxi(gates.size(), 3)
	for i in n:
		var lit: bool = i < gates.size() and gates[i]["lit"]
		if lit:
			c.draw_circle(Vector2(x, y), 12.0, GATE_GLOW.lightened(0.2))
		c.draw_arc(Vector2(x, y), 12.0, 0.0, TAU, 32, Color(0.3, 0.62, 0.42) if lit else Color(0.62, 0.5, 0.55), 3.5, true)
		c.draw_circle(Vector2(x, y), 5.0, Color(1, 1, 1, 0.85) if lit else Color(1, 1, 1, 0.0))
		x += 34.0
	x += 6.0
	for i in saliva:
		var cx := x + 8.0
		var pts := PackedVector2Array()
		for k in 17:
			var a := PI * float(k) / 16.0
			pts.append(Vector2(cx + cos(a) * 7.0, y + 4.0 + sin(a) * 7.0))
		pts.append(Vector2(cx, y - 11.0))
		c.draw_colored_polygon(pts, Color(0.55, 0.82, 1.0))
		c.draw_circle(Vector2(cx - 2.5, y + 3.0), 2.0, Color(1, 1, 1, 0.9))
		x += 22.0


func _update_readout(delta: float) -> void:
	if _readout == null:
		_make_readout()   # HUD は Level の あとに できる
	if _readout == null or not is_instance_valid(_readout):
		return
	# ついた：よみだしは けっかの スタンプ（みちの ちずの スタンプと 同じ 色と ことば）。ぽんと 1 かい ふくらむ
	if level != null and level.finished and not result_shown and not gates.is_empty():
		result_shown = true
		_pulse = 1.0
		# ひとのみ（3）は スタンプの 色の まま（うすめると のって いる ときの 黄色と ほとんど 同じに 見えた）
		var tier := int(result()["tier"])
		var sc := RouteLine.stamp_color(tier)
		_box_result = T.rounded(sc if tier >= 3 else sc.lightened(0.35), 18, 3, RouteLine.EDGE)
	_pulse = maxf(_pulse - delta * 2.0, 0.0)
	_slip_show = maxf(_slip_show - delta, 0.0)
	_gate_show = maxf(_gate_show - delta, 0.0)
	_readout_label.text = readout_text()
	_readout.add_theme_stylebox_override("panel", _box_result if result_shown else (_box_on if riding else _box_off))
	_readout.pivot_offset = _readout.size * 0.5
	_readout.scale = Vector2.ONE * (1.0 + Game.HudScene.READOUT_PULSE * _pulse)
	for c in _readout.get_child(0).get_child(0).get_children():
		if not (c is Label):
			c.queue_redraw()
	_readout_icons.queue_redraw()


## 左上の 文：なみに のって いない ときは「なみを まってね」（なみが 来て のせて くれる）。
## のって いる ときの センチは おとなの 患者だけ（こどもの しょくどうの 長さは たしかで ない）
func readout_text() -> String:
	if result_shown:
		return EpisodeDB.result_word(result())
	if _slip_show > 0.0:
		return SLIP_SAY
	if _gate_show > 0.0:
		return GATE_SAY
	if not riding:
		return WAIT_TEXT
	if show_cm:
		return "%s %d センチ" % [RIDE_TEXT, ride_cm()]
	return RIDE_TEXT


func _exit_tree() -> void:
	if _readout != null and is_instance_valid(_readout):
		_readout.queue_free()
