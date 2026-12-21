class_name Level
extends Node3D
## ステージ本体（カルテの 場面 1 つ、または 場所モードの 場所 1 つ）。
## 1. GLB（blender/ で生成）を読み、MK_ で始まる Empty をスポーン位置として使う
## 2. ミッションを組み立てて進行を見る
## 3. はじめて出会ったものの「ものしりカード」を出す
##
## Level は カルテ（話）を 知らない。setup() に わたされた stage 辞書だけを 読む：
## 場所の 辞書（StageDB）か、それに 場面の 上書きを 重ねた もの（EpisodeDB.scene_stage()）。
## 場面が 上書きできる キー：missions・intro・hints・spawn（skip／swap）・arrow・goal_say・goal_back_say・clear_say・flow_speed・bgm など。
## "pass": true（とおりみち）の ときは、やる ことも あぶない ものも 出さない（PASS_KEEP の マーカーだけ）。ゴールは はじめから 開く。
##
## マーカー名のきまり: MK_<種類>_<名前>[_<番号>]
##   MK_player            プレイヤーの開始位置
##   MK_goal              ゴール
##   MK_checkpoint_1      チェックポイント
##   MK_path_000 ...      道（くだステージの中心線。番号順）
##   MK_enemy_<kind>_1    敵      (mushiba / pylori / akudama / virus)
##   MK_boss_<kind>       ボス    (boss_virus)
##   MK_friend_<kind>_1   なかま  (wallcell / zendama / rbc / wbc)
##   MK_pickup_<kind>_1   ひろうもの (nutrient / heart_item)
##   MK_deliver_<kind>_1  とどけ先 (villus)
##   MK_hazard_acid_r5_1  いえきの いけ（r のあとは半径）
##   MK_gate_1            べん（ドア）。向きは Empty の回転
##   MK_neuron_1          しんけい
##   MK_sign_<key>        かんばん（文字は SIGN_TEXT）
##   MK_card_<key>        近づくとカードが出るだけの点

signal cleared(stage_id: String, no_damage: bool)
signal missions_changed
signal hearts_changed(hearts: int)
## ねんえきの バリアの かずが かわった（player.gd の barrier_changed を そのまま わたす。HUD の しるしが 見る）
signal barrier_changed(n: int, why: String)

const PlayerScene := preload("res://src/player/player.tscn")
const FollowCameraScript := preload("res://src/player/follow_camera.gd")
const EnemyScript := preload("res://src/entities/enemy.gd")
const BossScript := preload("res://src/entities/boss.gd")
const FriendScript := preload("res://src/entities/friend.gd")
const PickupScript := preload("res://src/entities/pickup.gd")
const DeliverScript := preload("res://src/entities/deliver_zone.gd")
const GoalScript := preload("res://src/entities/goal.gd")
const CheckpointScript := preload("res://src/entities/checkpoint.gd")
const HazardScript := preload("res://src/entities/hazard_pool.gd")
const PeristalsisScript := preload("res://src/level/peristalsis.gd")
const SalivaRunScript := preload("res://src/level/saliva_run.gd")
const GutFinaleScript := preload("res://src/level/gut_finale.gd")
const BloodStreamScript := preload("res://src/level/blood_stream.gd")
const GateScript := preload("res://src/entities/valve_gate.gd")
const NeuronScript := preload("res://src/entities/neuron.gd")
const LevelPathScript := preload("res://src/level/level_path.gd")
const MissionScript := preload("res://src/level/mission.gd")
const ProjectileScript := preload("res://src/player/projectile.gd")

## spawn の ルール（skip／swap）で かえられない マーカーの 種類（EpisodeDB.SPAWN_LOCKED と 同じ）
const SPAWN_LOCKED := ["player", "goal", "path", "checkpoint"]
## とおりみちで 出す マーカーの 種類（てき・ボス・いえき・ドア・しんけい・なかま・とどけ先は 出さない）。
## ひろうもの は げんきの つぶ（heart_item）だけ（ミッションが 数える ものは 出さない）
const PASS_KEEP := ["player", "goal", "path", "checkpoint", "sign", "card"]
## マーカー名に 種類の ことばが 無い ときの 種類（MK_enemy_1 → mushiba）
const DEFAULT_KIND := {"enemy": "mushiba", "friend": "zendama", "pickup": "nutrient", "deliver": "villus"}

const CHECKPOINT_SAY := "チェックポイント！ ここから やりなおせるよ。"
const SIGN_TEXT := {
	"ra": "みぎの しんぼう", "rv": "みぎの しんしつ", "la": "ひだりの しんぼう", "lv": "ひだりの しんしつ",
	"lung": "→ はいへ", "aorta": "だいどうみゃく\n（からだじゅうへ）", "start": "スタート", "goal": "ゴール", "heart": "→ しんぞうへ",
	"vein": "だいじょうみゃく\n（からだから）", "pa": "はいどうみゃく\n（はいへ）", "pv": "はいじょうみゃく\n（はいから）",
	"throat": "のど", "trachea": "きかん（くうきの みち）", "esophagus": "しょくどう（たべものの みち）",
}

var stage: Dictionary = {}
var stage_id := ""
var flow_speed := 0.0
var player: Player
var camera: Node3D
var path: LevelPath
var missions: Array[Mission] = []
var goal: Goal = null
var env: Node3D = null
var started := false
var finished := false
var elapsed := 0.0
var damage_taken := false
var respawn_point := Vector3.ZERO
var spawn_point := Vector3.ZERO
var markers: Array[Dictionary] = []
var card_points: Array[Dictionary] = []   # {key, position, node}。同じ key の 点が いくつも ある（なかま・てき 1 体ずつ）
var neurons: Array[Neuron] = []
var gates: Array[ValveGate] = []
var _hints: Array = []
var _steered := 0.0                   # ひだり・みぎを おして いた 秒（よこに うごかす ヒントを 出すか）
const STEERED_ENOUGH := 0.4
var _sped := 0.0                      # うえを おして いた 秒（「↑ で おいつこう」の ヒント（"unless": "cheered"）を 出すか）
var _hint_shown: Dictionary = {}      # さいごに 出した "unless" の ある ヒント（もう いらなく なったら はやく 消す）
## できごとの ヒント（"on" の ある ヒント）。時間（"at"）では なく、その ことが おきた ときに 出す：
##   "on": "aim"  てきが 船の まえに いて、うてば あたる とき（_aim_now：まえ AIM_CONE 度・AIM_R m いない、画面に うつって いて
##                HUD の わくの 下に ない、かべの かげに ない）。その コマに いる ときだけ（前に 見えた てきは 数えない）。
##   "again": 秒  1 回 出した あと、まだ "unless" に ならない まま この 秒が たって、また てきが まえに いたら もう 1 回だけ。
##                2 回めは "again_text"（"again_text_touch"）が あれば その みじかい 文（ふきだしを 長く ふさがない）。
##   "at" は いちばん はやい 時（EpisodeDB が かならず 書かせる）。ふきだしが あくまで まち（はじめの ひとことも 上書きしない）、
##   時間の ヒントが 出る 時に なって いれば そちらが 先（何も おさない 子には さきに うごかしかたを 言う）。
var _event_hints: Array = []          # [{"h": ヒント, "shown": 出した 回数, "when": さいごに 出した elapsed}]
const AIM_CONE := 40.0                # Player.AIM_CONE（のりものの じどうで ねらう はんい）と 同じ
const AIM_R := 16.0                   # Player._auto_aim の とどく きょり（場所の "aim_r" が あれば そちら：aim_range()）
var shots := 0                        # 船が うった おくすりの 数（"unless": "shot"。テストも 見る）
## しまった ゴールから もどす（場所／場面に "goal_back_say" が あって、道（MK_path）の ある ひろい 場所だけ。いまは 口）：
## ↑ だけで ゴールへ きた 船を 道を もどる 向きへ 向けなおす（goal.gd は わっかを 見せない）。ゴールに GOAL_BACK_R m まで
## ちかづき、ゴールの ほうを 向いて いたら：ひとこと 1 行（"goal_back_say"。おとずれ 1 回に 1 回。GOAL_BACK_LEAVE m より
## はなれたら つぎの おとずれ）、船を ゆっくりに して 道を GOAL_BACK_PATH m もどった ところへ まわす（GOAL_BACK_TURN rad/s。
## 角が GOAL_BACK_DONE 度に なるか GOAL_BACK_MAX 秒で おわり）。子どもが ←→ を おしたら まわすのを やめる（さからわない）。
## 行き先が ゴールの 近くに ある とき・行き先が ない ときは しない。
## 前は しまった ゴールの 白い わっかを ↑ だけで くぐり、わっかが 画面を よこぎって「まだ やることが あるよ」で はねかえり、
## また のどへ 行った（1 話の 口で 40 びょう 0/4）。くだの 場所は ここで なく _check_tube_end。
## い（胃）では ↑ だけの 道が いえきの いけを よける ように 作って あるので しない（もどすと いけと ピロリきんへ はこび、
## ハートが へった）。ほかの 場所で 使う ときは ↑ だけの 走りで ハートと ミッションを くらべてから
const GOAL_BACK_R := 12.0
const GOAL_BACK_LEAVE := 22.0
const GOAL_BACK_TURN := 2.6
const GOAL_BACK_SLOW := 0.3
const GOAL_BACK_DONE := 3.0
const GOAL_BACK_MAX := 3.0
const GOAL_BACK_PATH := 25.0          # 道を この m もどった ところを 向く
var _gb_visit := false
var _gb_turning := false
var _gb_t := 0.0
var goal_backs := 0                   # もどした 回数（テストが 見る）
## もどした あと（←→ を おさない 子）、船を いちばん 近い てきの 前へ みちびく（_gb_lead）：てきの すみかから LEAD_SLOW m で
## ゆっくりに なり、LEAD_STOP m で とまって、てきの ほうを 向く（てきは すみかから 2.6 m まで うごき、ふれるのは 1.6 m。
## LEAD_STOP は その 外。おくすりは 16 m まで とどく）。うつ 子は やっつけると つぎの てきへ。ぜんぶ やっつけて ゴールが
## ひらいたら、道を GOAL_BACK_PATH m 先の ほうへ 向ける（↑ の まま ゴールへ 行ける）。←→ ・↓ を おすと おわり。
## 前は もどった 船が ↑ の まま 口の まえまで 行き、くちびるの かべの はねかえりで まえばの むしばきんに ぶつかって
## 23 びょうから ハートが へった（10 本 中 10 本）。うつ 子は 4/4 の あと くちびるの まえを 30 びょう まわった
const LEAD_SLOW := 14.0
const LEAD_STOP := 8.5
const LEAD_TURN := 1.5                # てきの ほうを 向く はやさ（rad/s）
## ←→・↓ を おして いる あいだは みちびかない（その 子の じゃまを しない）。はなして LEAD_RESUME 秒 たつと また みちびく
## （前は 1 回 ←→ を おすと もう みちびかず、また ↑ だけに した 子は むしばきんに ぶつかって ハートが へった。点検 2 の のこり）
const LEAD_RESUME := 1.5
var _lead_pause := 0.0
var _gb_lead := false
var lead_parked := 0.0                # 船が てきの 前で とまって いた 秒（テストが 見る）
var _locked_sfx_cd := 0.0
## くだの おく（道の おわり TUBE_END_ZONE m）で、まだ やる ことが のこって いる とき（けっかんで せっけっきゅうを おいこした など）：
## おくに いた 時間で TUBE_END_FIRST 秒に 1 行の しらせ（TUBE_END_TEXT。のこりの ミッションは わくに ある）、TUBE_END_BACK 秒で
## 道の はじめへ はこぶ（ながれる なかまは おわりまで 行くと はじめに もどるので、もう いちど おいつける）。
## 前は 5 秒・14 秒・23 秒（ふきだしが あくまで まつ）で、↑ だけの 子は しょうちょうの おくの 平らな ふたの 前で
## 3 行の ふきだし（「↓ キーで もどれるよ。」＋ のこりの ミッション ぜんぶ）に 船を かくされて 24 秒より 長く まった
const TUBE_END_ZONE := 6.0
const TUBE_END_FIRST := 2.0
const TUBE_END_BACK := 6.0
const TUBE_END_SAYS := 1
const TUBE_END_RESET := 60.0          # ここより うしろへ もどったら 数えなおす（m）
const TUBE_END_TEXT := "まだ のこって いるよ。はじめへ もどるね！"
const TUBE_END_TEXT_TOUCH := TUBE_END_TEXT   # すぐ はこぶので「↓／まるを したに」は もう 教えない（タッチも 同じ 文）
const TUBE_END_BACK_TEXT := "もどったよ。もう いちど さがそう！"
var _end_wait := 0.0
var _end_says := 0
var _end_got := -1                    # おわった 数（おうえん など。ふえたら 数えなおす）
var _to_path_start := false           # つぎの respawn_position() は 道の はじめ（一度だけ）
var _carried_back := false            # くだの おくから はじめへ はこんだ（もどった ときの ひとこと）
var tube_end_backs := 0               # くだの おくから はじめへ はこんだ 回数（テストが 見る）
var _card_cd := 0.0
var _card_queue: Array[String] = []   # みつけたが まだ しらせて いない カード（しらせの 3 秒の あいだに みつけた もの）
var _card_check := 0.0
var peristalsis: Peristalsis = null   # しょくどうの なみ（場所の "waves" が ある とき）
var saliva_run: SalivaRun = null      # 口の とおりみちの だえきの しずく（だんの 行に "saliva" が ある とき）
var blood_stream: BloodStream = null  # けっかんの ちの ながれ（見た目だけ。場所の "stream" が ある とき）
var _seq: Array[int] = []
var _seq_input := 0
var _seq_round := 0
var _seq_showing := false
var _seq_input_started := 0.0
var _seq_pending := false
var _spawn_heading := Vector3.FORWARD
var _sign_font: Font
## かんばん（板の Sprite3D か 文字だけの Label3D）。カメラが 近づくと うすく する（_fade_signs）
var signs: Array[GeometryInstance3D] = []
## とおる 遊びの けっか（A5。しょくどうは peristalsis.result()）：{"kind", "tier"（1〜3。3 が いちばん）, "value", "falls"}。無ければ 空
var pass_result: Dictionary = {}
var data_warnings: Array[String] = []   # データの まちがい（テストが 失敗に する）
## ねんえきの バリア（しょくどうで とって もって きた ぶん。Game.trip の "barrier"。きまりは game.gd の trip の 説明）。
## はじめの 1 秒の ひと場面：BARRIER_AT の 秒に 1 まいずつ、船の まわりに わが 出て（ship_barrier.gd）、ハートの 右の 箱に しるしが
## おちて くる（hud.gd の BarrierBox）。音 barrier_up は 1 回。
## いけで 1 まい つかったら、いけの しらせが 消えて ふきだしが あいた ときに ピコが 1 回 言う（BARRIER_SAVED_SAY。say_soft では ない：
## ほかの 文が 消える まで BARRIER_SAY_WAIT 秒 まつ。つかった しゅんかんには 言わない：いけの しらせ（にげかた）を 消さない）
const BARRIER_AT := [0.3, 0.62]
const BARRIER_SAVED_SAY := "ねんえきの バリアが いえきから まもって くれた！"
const BARRIER_SAY_WAIT := 10.0
var barrier_start := 0             # この 場面に もって きた まい数（0〜2）
var barrier_from_trip := false     # Game.trip から うけとった（クリアで trip から 消す。game.gd の _on_level_cleared）
var barrier_said := false          # ピコの ひとことを 言った（場面で 1 回）
var _barrier_given := 0
var _barrier_say := -1.0           # バリアを つかって からの 秒（ひとことを まって いる あいだ。まって いなければ −1）


func setup(s: Dictionary) -> void:
	stage = s
	stage_id = s["id"]
	flow_speed = float(s.get("flow_speed", 0.0))
	_hints.clear()
	_event_hints.clear()
	for h in s.get("hints", []):
		if (h as Dictionary).has("on"):
			_event_hints.append({"h": h, "shown": 0, "when": -100.0})
		else:
			_hints.append(h)
			if String((h as Dictionary).get("unless", "")) == "steered" and (h as Dictionary).has("text_touch") and _stick_text == "":
				_stick_text = String(h["text_touch"])


func _ready() -> void:
	_sign_font = Game.font_bold
	_build_environment()
	_load_env()
	_collect_markers()
	_build_path()
	_spawn_all()
	_build_missions()
	_spawn_player()
	if stage.has("waves") and path.is_valid():
		peristalsis = PeristalsisScript.new()
		peristalsis.setup(self)
		add_child(peristalsis)
	if SalivaRunScript.wanted(stage, is_pass()) and path.is_valid():
		saliva_run = SalivaRunScript.new()
		saliva_run.setup(self)
		add_child(saliva_run)
	_take_barriers()
	if finale_wanted():
		finale = GutFinaleScript.new()
		finale.name = "GutFinale"
		add_child(finale)
		finale.setup(self, stage["finale"])
	if BloodStreamScript.wanted(stage, path.is_valid()):
		blood_stream = BloodStreamScript.new()
		blood_stream.setup(self, stage["stream"])
		add_child(blood_stream)
	# おくすりは 船が Level の 子に する（player._shoot）。うった 数を 数える（"unless": "shot"）
	child_entered_tree.connect(func(n: Node):
		if n.get_script() == ProjectileScript:
			shots += 1)


## すぐ 遊びはじめる（場所の カードは クリアの あとに Game が 出す。遊ぶ 前の 文を へらす）
func begin() -> void:
	started = true
	var intro: String = stage.get("intro", "")
	if intro != "":
		if peristalsis != null:
			_ride_intro = intro   # なみの しょくどう：カメラが 置かれて から（はじめの 物理の コマ。_ride_intro_tick）
		else:
			say_story(intro, 6.0)


## なみの しょくどうの はじめの ひとこと：begin() の 中で なく、場面の はじめの 物理の コマで 出す（begin() の ときは カメラが まだ
## 置かれて いなくて、船の 画面の 四角が でたらめ：ふきだしの 置き場を えらべず、つぎの コマで うつった）。なみの 場面の あいだ、
## ふきだしは えらんだ 置き場から うごかない（msg_sticky()。hud.gd の _place_msg：船が よこに うごける はば ぜんぶを よけて えらび、
## よい 置き場が あいても もどらない）。前は、はしりだした 船が 画面の 下の まんなか（ふきだしの いつもの 置き場）に 大きく うつる
## はじめの 1.3 秒に ふきだしが 上や よこへ にげ、船が 上がると 下へ もどり、船が レーンを かえる たびに いったり きたり した
## （はかった：はじめの ひとことの 6.5 秒に、キーで 2 か所、タッチで 3 か所、よこへ うごかす 子は 4〜7 か所。読んで いる 文が うごく）
var _ride_intro := ""
func _ride_intro_tick() -> void:
	if _ride_intro == "":
		return
	var tx := _ride_intro
	_ride_intro = ""
	say_story(tx, 6.0)


## なみの 場面の あいだ：出て いる ふきだしは、いまの 置き場が ふさがった ときだけ うつす（あいた よい 置き場へ もどさない）
func msg_sticky() -> bool:
	return peristalsis != null and started and not finished


## 読む 時間：1 字 0.25 秒（6〜7 さいの 読む はやさ）。base より 短くは しない
static func read_time(text: String, base: float) -> float:
	return maxf(base, text.length() * 0.25)


## 物語の ひとこと（intro・each_say・done_say・goal_say・clear_say）。長さに 合わせて 出し、出てから 2 秒は ほかの 文に 上書きさせない
func say_story(text: String, base := 3.0) -> void:
	Game.say(text, read_time(text, base), 2.0)


# ---------------------------------------------------------------- 環境
func _build_environment() -> void:
	# 光・きり・たいよう。場所の "look" で 変えられる（無ければ いままでの 値。stage_look.gd）
	StageLook.environment(self, stage)


func _load_env() -> void:
	env = ModelLib.instance("stages/" + stage["env"])
	if env == null:
		push_warning("stage model not found: %s (fallback arena)" % stage["env"])
		env = _fallback_env()
	env.name = "Env"
	_hide_variant(env, stage.get("pass_hide" if is_pass() else "play_hide", []))
	add_child(env)
	_ensure_collisions(env)
	StageLook.apply(env, stage)


## 場面で 見せない 部品（場所の "pass_hide"：とおりみちで、"play_hide"：ほかの 場面で）：名前が どれかで 始まる ノードを
## 当たりを 作る 前に 消す（見えない ものに 船が ぶつからない・ゆかに しない）。口：むしばの ある は（CavityTooth）は 1 話の 患者だけ、
## ほかの 人の 口（2・3 話の とおりみち）は なおった は（ToothWhole）
func _hide_variant(root: Node, prefixes: Array) -> void:
	for pre in prefixes:
		var found := false
		for n in root.find_children(String(pre) + "*", "", true, false):
			found = true
			if not is_instance_valid(n) or n.get_parent() == null:
				continue
			n.get_parent().remove_child(n)
			n.free()
		if not found:
			data_warnings.append("%s: 「%s」で 始まる 部品が GLB に ない" % [stage_id, pre])


## GLB が無いときの代わりの広場（平らな円＋かべ）。マーカーも適当に置く。
func _fallback_env() -> Node3D:
	var root := Node3D.new()
	var floor_mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 40.0
	cm.bottom_radius = 40.0
	cm.height = 1.0
	floor_mi.mesh = cm
	floor_mi.position = Vector3(0, -0.5, 0)
	floor_mi.material_override = ModelLib.flat_material(stage.get("fog", Color(0.9, 0.7, 0.7)).darkened(0.2))
	root.add_child(floor_mi)
	var wall := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 38.0
	tm.outer_radius = 44.0
	wall.mesh = tm
	wall.position = Vector3(0, 0, 0)
	wall.material_override = ModelLib.flat_material(stage.get("fog", Color(0.9, 0.7, 0.7)).darkened(0.35))
	root.add_child(wall)
	var mk := func(n: String, p: Vector3):
		var m := Node3D.new()
		m.name = n
		m.position = p
		root.add_child(m)
	mk.call("MK_player", Vector3(0, 0, 20))
	mk.call("MK_goal", Vector3(0, 0, -30))
	mk.call("MK_checkpoint_1", Vector3(0, 0, -5))
	var i := 1
	for m in stage.get("missions", []):
		var kind: String = m.get("target", "")
		var n: int = int(m.get("count", 1))
		var prefix := ""
		match m.get("type", ""):
			"defeat": prefix = "MK_enemy_"
			"cheer": prefix = "MK_friend_"
			"collect": prefix = "MK_pickup_"
			"deliver": prefix = "MK_deliver_"; n = 1
			"boss": prefix = "MK_boss_"; n = 1
			"sequence": prefix = "MK_neuron_"; kind = ""; n = 5
			"gate": prefix = "MK_gate_"; kind = ""; n = 4
		if prefix == "":
			continue
		for j in n:
			var a := TAU * (i * 0.37 + j * 0.13)
			var r := randf_range(8.0, 26.0)
			var nm := prefix + (kind + "_" if kind != "" else "") + str(j + 1)
			mk.call(nm, Vector3(cos(a) * r, 0, sin(a) * r))
			i += 1
	for j in 12:
		var a := TAU * j / 12.0
		mk.call("MK_path_%03d" % j, Vector3(cos(a) * 20.0, 0, sin(a) * 20.0))
	return root


func _ensure_collisions(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.name.begins_with("NC_") or m.mesh == null:
			continue
		var has_body := false
		for c in m.get_children():
			if c is StaticBody3D:
				has_body = true
		if not has_body:
			m.create_trimesh_collision()
		# 名前が ShipOnly の 面（しょうちょうの もりの 手前の さく）は 見えない、船だけが 当たる 面（レイヤー 128。カメラ・ゆかさがしには 当たらない）
		var ship_only := m.name.begins_with("ShipOnly")
		if ship_only:
			m.visible = false
		for c in m.get_children():
			if c is StaticBody3D:
				(c as StaticBody3D).collision_layer = Friend.SOLID_LAYER if ship_only else 1
				(c as StaticBody3D).collision_mask = 0


func _collect_markers() -> void:
	markers.clear()
	var rules: Dictionary = stage.get("spawn", {})
	var used := {}
	for n in env.find_children("MK_*", "Node3D", true, false):
		(n as Node3D).visible = false
		var mk_name := _apply_spawn_rules(String(n.name), rules, used)
		if mk_name == "":
			continue
		var parts: PackedStringArray = mk_name.split("_")
		if parts.size() < 2:
			continue
		var kind := String(parts[1])
		var rest: Array = Array(parts.slice(2))
		if is_pass() and not PASS_KEEP.has(kind) and not (kind == "pickup" and _kind_and_index(rest, DEFAULT_KIND["pickup"])["kind"] == "heart_item"):
			continue
		# なみの 場所（しょくどう）には ハートの ひろいものを 出さない：ここでは ハートは へらないので とれず、うしろの 光で
		# 「とる もの」（ねんえきの つぶ）に 見える
		if stage.has("waves") and kind == "pickup" and _kind_and_index(rest, DEFAULT_KIND["pickup"])["kind"] == "heart_item":
			continue
		markers.append({"node": n, "kind": kind, "rest": rest, "name": mk_name, "position": (n as Node3D).global_position, "basis": (n as Node3D).global_transform.basis})
	for p in rules.get("skip", []) + rules.get("swap", {}).keys():
		if not used.has(p):
			data_warnings.append("%s: spawn の「%s」に 合う マーカーが ない" % [stage_id, p])


## 場面の spawn ルールを マーカー名に かける。"" を 返したら その マーカーは 出さない。
##   "skip": ["enemy_pylori"]                       名前が この 語で 始まる マーカーを 出さない
##   "swap": {"friend_rbc_2": "friend_wbc"}        種類を 読みかえる（番号は のこる：MK_friend_wbc_2）
## 合わせかた：「MK_」を 取った 名前が p と 同じ、または p + "_" で 始まる（spawn_rule_matches）。
## えいようの マーカーは 番号が 2 つ（MK_pickup_nutrient_<しゅるい>_<通し番号>）。"pickup_nutrient_1" は しゅるい 1 の 全部に 合う。
## player・goal・path・checkpoint は かえられない（SPAWN_LOCKED）。used には 合った ルールを 書きこむ。
static func _apply_spawn_rules(mk_name: String, rules: Dictionary, used: Dictionary) -> String:
	var key := mk_name.substr(3)
	if rules.is_empty() or key.get_slice("_", 0) in SPAWN_LOCKED:
		return mk_name
	for p in rules.get("skip", []):
		if spawn_rule_matches(key, p):
			used[p] = true
			return ""
	var swap: Dictionary = rules.get("swap", {})
	for p in swap.keys():
		if spawn_rule_matches(key, p):
			used[p] = true
			# 番号は のこす：前方一致なら のこり全部（"_2"）、ぴったり 同じなら さいごの 番号
			var tail := key.substr(String(p).length())
			var last := key.get_slice("_", key.get_slice_count("_") - 1)
			if tail == "" and last.is_valid_int():
				tail = "_" + last
			return "MK_" + String(swap[p]) + tail
	return mk_name


## spawn の ルール p が マーカー（「MK_」を 取った 名前 key）に 合うか：同じ、または p + "_" で 始まる
static func spawn_rule_matches(key: String, p: String) -> bool:
	return key == p or key.begins_with(p + "_")


## とおりみち（とおるだけの 場面）か
## チェックポイントの はたを 見せるか（A4）：ハートが へる 場面だけ。とおりみちと "flags": false の 場所（しょくどう）は
## はたも「チェックポイント！」も 出さない（マーカーは ゆかが 無い ときの だまった もどり点として のこる）
func flags_shown() -> bool:
	if stage.get("flags_force", false) is bool and stage.get("flags_force", false):
		return true   # テストだけ（旗の うすく なる しらべを とおりみちの 道で する。smoke.gd の _check_sign_fade）
	var f = stage.get("flags", true)
	return not is_pass() and not (f is bool and not f)


func is_pass() -> bool:
	var v = stage.get("pass", false)
	return v is bool and v


func _markers_of(kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in markers:
		if m["kind"] == kind:
			out.append(m)
	out.sort_custom(func(a, b): return a["name"] < b["name"])
	return out


func _build_path() -> void:
	path = LevelPathScript.new()
	var pts: Array = []
	for m in _markers_of("path"):
		pts.append(m["position"])
	if pts.size() < 2:
		var ps := _markers_of("player")
		var gs := _markers_of("goal")
		if ps.size() > 0 and gs.size() > 0:
			pts = [ps[0]["position"], gs[0]["position"]]
	path.setup(pts)


# ---------------------------------------------------------------- スポーン
func _spawn_all() -> void:
	var cards: Dictionary = stage.get("cards", {})
	for m in markers:
		var kind: String = m["kind"]
		var rest: Array = m["rest"]
		var pos: Vector3 = m["position"]
		match kind:
			"player":
				spawn_point = pos
				respawn_point = pos
			"goal":
				goal = GoalScript.new()
				goal.level = self
				goal.position = pos
				add_child(goal)
				goal.reached.connect(_on_goal_reached)
				_add_card_point("goal", pos, goal)
			"checkpoint":
				var cp := CheckpointScript.new()
				cp.level = self
				cp.position = pos
				cp.hidden = not flags_shown()
				add_child(cp)
				cp.activated.connect(func(c):
					if not path.is_valid() or path.progress_at(c.global_position) >= path.progress_at(respawn_point):
						respawn_point = c.global_position
					if not c.hidden:
						Game.say_soft(CHECKPOINT_SAY, 2.5))
			"enemy":
				var big: bool = String(m["name"]).substr(3) in stage.get("big_enemies", [])
				var en := spawn_enemy_at(_kind_and_index(rest, DEFAULT_KIND["enemy"])["kind"], pos, big)
				if big:
					en.set("open_dir", (m["basis"] as Basis).y.normalized())
			"boss":
				var b := BossScript.new()
				b.level = self
				b.position = pos
				add_child(b)
				b.died.connect(_on_enemy_died)
				_add_card_point("boss_virus", pos, b)
			"friend":
				var fk: String = _kind_and_index(rest, DEFAULT_KIND["friend"])["kind"]
				var f := FriendScript.create(fk)
				f.level = self
				f.position = pos
				add_child(f)
				f.cheered.connect(_on_friend_cheered)
				_add_card_point(fk, pos, f)
			"pickup":
				var ki := _kind_and_index(rest, DEFAULT_KIND["pickup"])
				var pk: String = ki["kind"]
				var idx: int = ki["index"]
				var p := PickupScript.create(pk, idx)
				p.level = self
				p.position = pos
				add_child(p)
				p.collected.connect(_on_pickup_collected)
				_add_card_point(pk, pos, p)
			"deliver":
				var dk: String = _kind_and_index(rest, DEFAULT_KIND["deliver"])["kind"]
				var d := DeliverScript.new()
				d.kind = dk
				d.level = self
				d.position = pos
				add_child(d)
				d.delivered.connect(_on_delivered)
				_add_card_point(dk, pos, d)
			"hazard":
				var hk := String(rest[0]) if rest.size() > 0 else "acid"
				var h := HazardScript.new()
				h.kind = hk
				for r in rest:
					var rs := String(r)
					if rs.begins_with("r") and rs.substr(1).is_valid_float():
						h.radius = float(rs.substr(1))
				h.level = self
				h.position = pos
				add_child(h)
				_add_card_point(hk, pos, h)
			"gate":
				var g := GateScript.new()
				g.index = gates.size()
				g.level = self
				g.position = pos
				add_child(g)
				g.global_transform.basis = m["basis"]
				g.passed.connect(_on_gate_passed)
				gates.append(g)
				_add_card_point("valve", pos, g)
			"neuron":
				var nn := NeuronScript.new()
				nn.index = neurons.size()
				nn.level = self
				nn.position = pos
				add_child(nn)
				nn.touched.connect(_on_neuron_touched)
				neurons.append(nn)
				_add_card_point("neuron", pos, nn)
			"sign":
				var key := String(rest[0]) if rest.size() > 0 else ""
				_spawn_sign(SIGN_TEXT.get(key, key), pos)
			"card":
				var ck := String(rest[0]) if rest.size() > 0 else ""
				if cards.has(ck):
					_add_card_point(ck, pos, null)
			"path":
				pass
	if goal == null and path.is_valid():
		goal = GoalScript.new()
		goal.level = self
		goal.position = path.end()
		add_child(goal)
		goal.reached.connect(_on_goal_reached)
	_build_plugs()


## 場所の "plugs"：[[中心, 半分の 大きさ], …]（Godot の 座標・m）。見えない 当たるだけの 箱（ゆかと かべと 同じ レイヤー 1。
## 船の かべの はねかえり（player.gd の _wall_glide）も これを かべと 見る）。GLB の 形が まだ ふさいで いない ところを
## 遊ぶ 時に ふさぐ（口：ゴールの おくの のどの くだ。前は ↑ だけで ゴールを とおりこして、くだの おくで 30 びょう かべだけ 見えた）
func _build_plugs() -> void:
	for pl in stage.get("plugs", []):
		var body := StaticBody3D.new()
		body.name = "StagePlug"
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = pl[0]
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = (pl[1] as Vector3) * 2.0
		cs.shape = box
		body.add_child(cs)
		add_child(body)


## big：大きい 1 ぴき（場所の "big_enemies" に 名前（「MK_」を とった マーカーの 名前）を 書いた マーカー。Enemy.make_big()）
func spawn_enemy_at(kind: String, pos: Vector3, big := false) -> Node:
	var e := EnemyScript.create(kind)
	e.level = self
	if big:
		e.make_big()
	e.position = pos
	add_child(e)
	e.died.connect(_on_enemy_died)
	_add_card_point(kind, pos, e)
	return e


## マーカー名の のこり（["heart", "item", "1"] など）を 種類と番号に分ける
static func _kind_and_index(rest: Array, default_kind: String) -> Dictionary:
	var words: Array = []
	var nums: Array = []
	for r in rest:
		if String(r).is_valid_int():
			nums.append(int(r))
		else:
			words.append(String(r))
	var kind: String = "_".join(PackedStringArray(words)) if words.size() > 0 else default_kind
	return {"kind": kind, "index": (nums[0] if nums.size() > 1 else 0), "nums": nums}


func _spawn_sign(text: String, pos: Vector3) -> void:
	if not SIGN_TEXT.values().has(text):
		push_warning("sign text not found for marker: %s" % text)
	var board := _sign_board(text)
	if board != null:
		board.position = pos + Vector3.UP * 3.0
		add_child(board)
		signs.append(board)
		return
	var l := Label3D.new()
	l.text = text
	l.font = _sign_font
	l.font_size = 64
	l.pixel_size = 0.02
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color(1, 1, 1)
	l.outline_modulate = Color(0.3, 0.1, 0.15)
	l.outline_size = 14
	l.position = pos + Vector3.UP * 3.0
	add_child(l)
	signs.append(l)


## かんばんの 板：res://assets/ui/sign_board.png（クリーム色の まるい ふきだし、下に しっぽ）に 文字を のせた 絵。
## 板は 文字の 長さに あわせて よこに のばす（まるい はしと しっぽは そのまま、あいだの まっすぐな ところだけ）。
## 板と 文字を 1 まいの 絵（SubViewport）に して から 出す（重なりの 順が くずれない）。画像が 無ければ null（文字だけの かんばん）
const SIGN_BOARD := "res://assets/ui/sign_board.png"
## 画像の 中の 板の 外形（px。2048 四方の 画像の まま）と、のばさない 部分（左の はし、しっぽ、右の はし）
const SIGN_RECT := Rect2i(421, 698, 1204, 729)
const SIGN_BODY_PX := 652.0          # しっぽを のぞいた 板の 高さ
const SIGN_PARTS := [Vector2i(0, 380), Vector2i(439, 639), Vector2i(873, 1204)]   # 左はし・しっぽ・右はし（SIGN_RECT の 中の x）
const SIGN_FILL := Vector2i(392, 428)                                             # のばす たての 帯
const SIGN_INK := Color("#5A2630")
const SIGN_EM_M := 1.28              # 文字の 大きさ m（前の 文字だけの かんばんと 同じ）
const SIGN_MAX_W := 7.0            # 板の はばの 上限 m
## カメラが かんばんに 近づくと うすく して、とおりぬける 前に 消す（ついて くる カメラが 板を くぐると 画面が 板で ふさがる）。
## SIGN_FADE_FAR m より 遠い ときは そのまま 読める。SIGN_HIDE_NEAR m より 近い ときは 見えない。あいだは なめらかに うすく。
## （visibility_range の フェードは この 描画方式・ブラウザ版では きかず、4 m の 手前で 画面の 3 分の 1 を ふさいで いた）
const SIGN_FADE_FAR := 9.0
const SIGN_HIDE_NEAR := 4.0
const SIGN_SCALE := 2                # 画像を この 分の 1 に してから つかう（かるく する）
static var _sign_src: Image = null


func _sign_board(text: String) -> Sprite3D:
	if _sign_src == null:
		if not ResourceLoader.exists(SIGN_BOARD):
			return null
		var tex := load(SIGN_BOARD) as Texture2D
		if tex == null:
			return null
		_sign_src = tex.get_image().get_region(SIGN_RECT)
		_sign_src.decompress()
		_sign_src.convert(Image.FORMAT_RGBA8)
		_sign_src.resize(SIGN_RECT.size.x / SIGN_SCALE, SIGN_RECT.size.y / SIGN_SCALE, Image.INTERPOLATE_LANCZOS)
	var k := 1.0 / SIGN_SCALE
	var h := _sign_src.get_height()
	var body := SIGN_BODY_PX * k
	# 文字（板の 絵の px で）
	var lab := Label.new()
	lab.text = text
	lab.add_theme_font_override("font", _sign_font)
	lab.add_theme_font_size_override("font_size", 64)
	lab.add_theme_color_override("font_color", SIGN_INK)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var ts := _sign_font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 64)
	# 板の 高さ ＝ 文字の 高さ ＋ よはく。絵ごと 大きさを 変える（2 行の 板は まるい はしも 大きく なる）
	var grow := (ts.y + 64.0 * 0.8) / body
	var fixed := int((SIGN_PARTS[0].y - SIGN_PARTS[0].x + SIGN_PARTS[1].y - SIGN_PARTS[1].x + SIGN_PARTS[2].y - SIGN_PARTS[2].x) * k)
	var want := int((ts.x + body * grow * 0.75) / grow)          # 文字の よこに まるい はしの よはく
	var fill := maxi(int((want - fixed) / 2), 2)
	var img := Image.create(fixed + fill * 2, h, false, Image.FORMAT_RGBA8)
	var strip := _sign_src.get_region(Rect2i(int(SIGN_FILL.x * k), 0, int((SIGN_FILL.y - SIGN_FILL.x) * k), h))
	strip.resize(fill, h, Image.INTERPOLATE_BILINEAR)
	var x := 0
	for i in 3:
		var part: Vector2i = SIGN_PARTS[i]
		var w := int((part.y - part.x) * k)
		img.blit_rect(_sign_src, Rect2i(int(part.x * k), 0, w, h), Vector2i(x, 0))
		x += w
		if i < 2:
			img.blit_rect(strip, Rect2i(0, 0, fill, h), Vector2i(x, 0))
			x += fill
	img.resize(int(img.get_width() * grow), int(h * grow), Image.INTERPOLATE_BILINEAR)
	var vp := SubViewport.new()
	vp.name = "SignView"
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.size = img.get_size()
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(img)
	tr.size = Vector2(img.get_size())
	vp.add_child(tr)
	lab.position = Vector2.ZERO
	lab.size = Vector2(img.get_width(), body * grow)
	vp.add_child(lab)
	var sp := Sprite3D.new()
	sp.name = "SignBoard"
	sp.add_child(vp)
	sp.texture = vp.get_texture()
	# 長い かんばんは 小さく（くだの かべに はしが うまらない ように。前は 文字だけでも はしが かくれた）
	sp.pixel_size = minf(SIGN_EM_M / 64.0, SIGN_MAX_W / float(img.get_width()))
	sp.offset = Vector2(0, (h - body) * grow * 0.5)     # 板の まんなかを マーカーの 上に（しっぽは 下に 出る）
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.modulate = Color(0.94, 0.94, 0.94)      # つやなし。光る ゴールより 明るく しない
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sp


## カメラからの きょりで かんばんの こさを きめる（0 ＝ 見えない、1 ＝ そのまま）
static func sign_alpha(dist: float) -> float:
	return smoothstep(SIGN_HIDE_NEAR, SIGN_FADE_FAR, dist)


## しまった ゴールから もどす 場所（goal_back_on()。口）の かんばんは 道の さき（おく）へ 行く 子の ための しるし（「のど」）。カメラが 道を もどる 向きを
## 見て いる ときは 出さない（SIGN_BACK_DOT。よこ むきは そのまま）。前は のどから もどる 船が むしばきんの 前で ゆっくりに なり
## （_lead_tick）、ちょうど かんばんの 下を のろのろ とおって、カメラの まえで「のど」の 板が 画面の 上を ふさいだ
const SIGN_BACK_DOT := [-0.55, -0.2]
func sign_back_alpha(s: Node3D, cam_forward: Vector3) -> float:
	if not goal_back_on():
		return 1.0      # のどから もどす 場所（いまは 口）だけ。くだの 場所の かんばんは 前と 同じ
	var d := path_direction_at(s.global_position)
	var f := Vector2(cam_forward.x, cam_forward.z)
	var pd := Vector2(d.x, d.z)
	if f.length() < 0.01 or pd.length() < 0.01:
		return 1.0
	return smoothstep(SIGN_BACK_DOT[0], SIGN_BACK_DOT[1], f.normalized().dot(pd.normalized()))


## かんばんを カメラからの きょりで うすく する。毎フレーム 木を さがさない（spawn の ときに signs に 入れた ものだけ）
func _fade_signs() -> void:
	if signs.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var vh := get_viewport().get_visible_rect().size.y
	for s in signs:
		var a := sign_alpha(cp.distance_to(s.global_position)) * sign_back_alpha(s, fwd)
		if a > 0.0 and vh > 0.0:
			a *= sign_tall_alpha(sign_screen_h(cam, s) / vh)
		s.visible = a > 0.0
		var m: Color = s.get("modulate")
		m.a = a
		s.set("modulate", m)
		if s is Label3D:
			(s as Label3D).outline_modulate.a = a


func _process(_delta: float) -> void:
	_fade_signs()
	_touch_buttons()


## ものしりカードの 点：もの 1 つずつ ぜんぶ おぼえる（前は key ごとに はじめの 1 つだけで、その そばを
## しらせの 3 秒の あいだに とおると 二度と みつからなかった。い（胃）の かべの さいぼう・小腸の ぜんだまきん）
func _add_card_point(key: String, pos: Vector3, node: Node) -> void:
	if not stage.get("cards", {}).has(key):
		return
	if SaveData.card_seen(stage_id, key):
		return
	card_points.append({"key": key, "position": pos, "node": node, "has_node": node != null})


func _spawn_player() -> void:
	player = PlayerScene.instantiate()
	player.level = self
	add_child(player)
	player.global_position = spawn_point + Vector3.UP * 1.0
	var ps := _markers_of("player")
	if ps.size() > 0:
		var b: Basis = ps[0]["basis"]
		var fwd := -b.z
		fwd.y = 0.0
		if fwd.length() > 0.1:
			player.heading = fwd.normalized()
	elif path.is_valid():
		player.heading = path.direction_at(spawn_point)
	camera = FollowCameraScript.new()
	camera.target = player
	camera.level = self
	camera.tube_mode = stage.get("kind", "arena") == "tube"
	add_child(camera)
	camera.snap_to_target()
	player.camera = camera
	player.hearts_changed.connect(func(h): hearts_changed.emit(h))
	player.hurt_happened.connect(func(): damage_taken = true)
	player.barrier_changed.connect(_on_barrier_changed)
	_spawn_heading = player.heading
	player.respawned.connect(func():
		if _carried_back:
			_carried_back = false
			Game.say(TUBE_END_BACK_TEXT, 3.0)
		elif player.inventory.size() > 0:
			Game.say("ちょっと きゅうけい。ポケットの えいようは そのままだよ！", 3.0)
		else:
			Game.say("ちょっと きゅうけい。もういっかい いこう！", 3.0))


# ---------------------------------------------------------------- ミッション
func _build_missions() -> void:
	missions.clear()
	for d in stage.get("missions", []):
		var m := MissionScript.from_dict(d)
		if m.type == "sequence":
			m.count = int(d.get("count", 3))
		m.progressed.connect(_on_mission_progressed)
		m.completed.connect(_on_mission_completed)
		missions.append(m)
	_fit_missions()
	missions_changed.emit()
	_update_goal_lock()


## 出る マーカーの 数（種類 kind、その 中の 種類 sub）。spawn の ルールを かけた あとの markers から 数える。
## グループからは 数えない：前の Level の ノードは queue_free しても フレームの 終わりまで グループに のこる。
func _count_markers(kind: String, sub := "") -> int:
	var n := 0
	for m in markers:
		if m["kind"] == kind and (sub == "" or _kind_and_index(m["rest"], DEFAULT_KIND.get(kind, ""))["kind"] == sub):
			n += 1
	return n


## 出てこない ものを 数える ミッションが あると ゴールが 開かない。出る 数に 合わせ、0 なら 外す。
## 合わせた ときは data_warnings に 書く（子どもは 詰まらず、テストは 失敗に なる）。
func _fit_missions() -> void:
	var keep: Array[Mission] = []
	for m in missions:
		var have := m.count
		match m.type:
			"defeat": have = _count_markers("enemy", m.target)
			"boss": have = _count_markers("boss")
			"cheer": have = _count_markers("friend", m.target)
			"collect": have = _count_markers("pickup", m.target)
			"deliver": have = _count_markers("pickup", "nutrient") if _count_markers("deliver") > 0 else 0
			"gate": have = gates.size()
			"sequence": have = m.count if neurons.size() >= 2 else 0
		if have < m.count:
			data_warnings.append("%s: ミッション「%s」は %d こ いるが、出るのは %d こ" % [stage_id, m.text, m.count, have])
			m.count = have
		if m.count > 0 or m.is_reach():
			keep.append(m)
	missions = keep


func _mission(type: String, target := "") -> Mission:
	for m in missions:
		if m.type == type and (target == "" or m.target == target or m.target == ""):
			return m
	return null


func _on_mission_progressed(m: Mission) -> void:
	missions_changed.emit()
	if m.current < m.count and m.current >= 1 and m.current <= m.each_say.size():
		say_story(m.each_say[m.current - 1], 3.0)


func _on_mission_completed(m: Mission) -> void:
	Sfx.play("mission")
	if not m.is_reach() and not _non_reach_done():
		say_story(m.done_say if m.done_say != "" else "やったね！「%s」クリア！" % m.text, 3.5)
	_update_goal_lock()
	missions_changed.emit()


func _non_reach_done() -> bool:
	for m in missions:
		if not m.is_reach() and not m.done:
			return false
	return true


func _update_goal_lock() -> void:
	if goal:
		var was := goal.locked
		goal.set_locked(not _non_reach_done())
		if was and not goal.locked and finale != null and finale.goal_opened():
			return   # 話の おわりの ひと場面が すぐ はじまる（ひとことは gut_finale.gd が 言う）
		if was and not goal.locked and started:
			say_story(stage.get("goal_say", "やったね！ ぜんぶ できた！ きいろい わっかの ゴールへ いこう！"), 5.0)


func remaining_text() -> String:
	var parts: Array[String] = []
	for m in missions:
		if not m.done and not m.is_reach():
			parts.append(m.text)
	return "、".join(parts)


func _on_enemy_died(e: Node) -> void:
	var kind: String = e.get("kind")
	_find_card_of(kind)
	var m := _mission("boss", kind) if kind == "boss_virus" else _mission("defeat", kind)
	if m:
		m.add(1)


func _on_friend_cheered(f: Node) -> void:
	_find_card_of(String(f.get("kind")))
	var m := _mission("cheer", f.get("kind"))
	if m:
		m.add(1)


func _on_pickup_collected(p: Node) -> void:
	_find_card_of(String(p.get("kind")))
	var m := _mission("collect", p.get("kind"))
	if m:
		m.add(1)
	missions_changed.emit()


func _on_delivered(zone: Node, n: int) -> void:
	_find_card_of(String(zone.get("kind")))
	# 先に 言う（m.add() の 中で 出る done_say／goal_say を 上書きしない）
	Game.say_soft("えいようを とどけた！ からだが げんきに なるよ。", 2.5)
	var m := _mission("deliver")
	if m:
		m.add(n)


func _on_gate_passed(_g: Node) -> void:
	var m := _mission("gate")
	if m:
		m.add(1)


func _on_goal_reached() -> void:
	if finished or not started:
		return
	if not _non_reach_done() or finale_running():
		return
	var rm := _mission("reach")
	if rm:
		rm.add(1)
	_flush_cards()
	finish()


func finish() -> void:
	if finished:
		return
	finished = true
	var no_damage := not damage_taken
	player.control_enabled = false
	player.velocity = Vector3.ZERO
	player.invulnerable = 1.0e9   # player.CLEAR_SAFE より 大きい：船は ちかちか せずに 見えた まま
	player.hitbox.set_deferred("monitoring", false)
	for e in get_tree().get_nodes_in_group("enemy"):
		e.set_physics_process(false)
	Sfx.play("clear")
	var cs: String = stage.get("clear_say", "クリア！")
	if peristalsis != null:
		cs = peristalsis.clear_text(cs)   # とった バリアの かず（つぶの 無い コースは きれいに とおれた せまい ところの かず）
		pass_result = peristalsis.result()
		peristalsis.hide_lumps()   # ついた 絵に かたまりを のこさない
		# 題の 下の「かぞえ」（とった 点と バリア）。おいわいの 札より 先に 置く（札と ほしは かぞえを よけて 置かれる）。
		# あそぶ 場面でも とおりみちでも 出す
		peristalsis.show_tally()
	elif saliva_run != null:
		cs = saliva_run.clear_text(cs)   # あつめた だえきの かず
		pass_result = saliva_run.result()
	say_story(cs, 3.0)
	if stage.has("ep"):
		Game.find_card(stage_id, "stage", true)   # 場所の カードは はじめて クリアした ときに みつかる（カルテの 場面だけ）。音は クリアの 曲に まかせる
	# おいわい（HUD の「やったね！」と 船の まわりの ほし）。とおりみちは いままで どおり ひとことだけ。
	# 話の さいごの 場面は 題の 顔が げんきな 顔に なり、少し 長く 見せる
	var last := is_last_scene()
	if not is_pass() and Game.hud != null and is_instance_valid(Game.hud):
		Game.hud.celebrate(last)
	var t := create_tween()
	t.tween_interval(0.2 if Game.testing else clear_hold(last))
	t.tween_callback(func(): cleared.emit(stage_id, no_damage))


## おいわいの 札と ほしを 置くのを まつか（hud.gd の _place_party が 毎コマ きく）：しょくどうに ついた 船が とびらの 前の
## まんなかへ すべって いる あいだ（peristalsis.gd の arriving()。長くて ARRIVE_WAIT 秒）
func party_hold() -> bool:
	return finished and peristalsis != null and peristalsis.arriving()


## クリアして から つぎの 画面までの 秒。とおる 遊びの けっかが ある ときは 長めに 見せる：しょくどうは いつも（かぞえが のぼって
## バリアの しるしが ともる まで 1.8 秒。前は ゲートが 1 つも 光らなかった とおりみちは 1.6 秒で、何も とれなかった 子は
## 「つぶを もっと…」を 読む 前に 画面が かわった）、口は だえきを とった とき
const RESULT_HOLD := 3.6

func clear_hold(last: bool) -> float:
	if peristalsis != null or (saliva_run != null and saliva_run.got > 0):
		return RESULT_HOLD
	return 2.5 if last else 1.6


## カルテの 話の さいごの 場面か（ここを クリアすると 患者が げんきに なる）。場所モードは false
func is_last_scene() -> bool:
	if not stage.has("ep"):
		return false
	var ep := EpisodeDB.get_episode(stage["ep"])
	return not ep.is_empty() and int(stage.get("scene", -1)) == EpisodeDB.scene_count(ep["id"]) - 1


func respawn_position() -> Vector3:
	if _respawn_at != Vector3.INF:
		var at := _respawn_at
		_respawn_at = Vector3.INF
		return at + Vector3.UP * 1.0
	if _to_path_start and path.is_valid():
		_to_path_start = false
		return path.start() + Vector3.UP * 1.0
	return respawn_point + Vector3.UP * 1.0


## やりなおし（きゅうけい・チェックポイントへの もどし）の あと 船が むく 向き：くだは 道の まえ、
## ほかは いまの 行き先（矢印と おなじ）、なければ 場面の はじめの 向き（どちらも いけを とおるなら よける）。
## 前は 前の 向きの まま もどしたので、かべを むいた 画面から はじまる ことが あった
func respawn_heading(at: Vector3) -> Vector3:
	if stage.get("kind", "arena") == "tube" and path.is_valid():
		var pd: Vector3 = path.direction_at(at)
		pd.y = 0.0
		if pd.length() > 0.1:
			return pd.normalized()
	var want := _spawn_heading
	var tp := current_target_position()
	if tp != Vector3.INF:
		var to := tp - at
		to.y = 0.0
		if to.length() > 0.5:
			want = to.normalized()
	return _clear_of_pools(at, want)


## やりなおした 船が ↑ の まま 3 びょう ほど すすむ 道（RESPAWN_LOOK m）が いけを とおる ときは、近い がわへ 10° ずつ まわして よける
## （い（胃）の 入口から 行き先への まっすぐの 道に いけが あり、↑ を おした ままの 子どもが すぐ ハートを へらして いた）。
## 90° まわしても だめなら はじめの 向きの まま。20 m だと、いけの ふちを まわる ピロリきんを ねらった 船が 2.6 びょうで いけに 入り、
## 24・36 m だと 2 話の い（胃）で ↑＋うつ だけの 子が 150 びょうで おわらなかった（2026-12-03 に はかった）
const RESPAWN_LOOK := 22.0
func _clear_of_pools(at: Vector3, want: Vector3) -> Vector3:
	var pools: Array = []
	for c in get_children():
		if c is HazardPool:
			pools.append(c)
	var block = _pool_on_line(at, want, pools)
	if block == null:
		return want
	var to_pool: Vector3 = (block as Node3D).global_position - at
	# いけの まんなかが ひだりに あれば みぎへ（－）、みぎに あれば ひだりへ（＋）まわす ほうが 近い
	var away := -signf(want.cross(to_pool).y) if absf(want.cross(to_pool).y) > 0.001 else 1.0
	for k in range(1, 10):
		for s in [away, -away]:
			var h := want.rotated(Vector3.UP, deg_to_rad(10.0 * k) * s)
			if _pool_on_line(at, h, pools) == null:
				return h
	return want


func _pool_on_line(at: Vector3, h: Vector3, pools: Array):
	var a := Vector2(at.x, at.z)
	var d := Vector2(h.x, h.z)
	for pool in pools:
		var c := Vector2(pool.global_position.x, pool.global_position.z)
		var t := clampf((c - a).dot(d), 0.0, RESPAWN_LOOK)
		if (a + d * t).distance_to(c) < float(pool.radius) + 1.0:
			return pool
	return null


## 矢印（と テストの 自動操縦）が いけを よけて 指す ところ。from から target への まっすぐの 道が いけの
## あぶない 円（radius）＋ DETOUR_MARGIN を とおる ときは、近い がわから 円に ふれる 線（接線）の 先を かえす。
## 船が すすむ たびに 接線が かわるので、矢印に ついて いくと 円の まわりを まわって target へ むかう。
## target が 円の 中に ある とき（いけの 上の てき）は、円の ふちの いちばん 近い ところを target に する
## （船が もう 円の 中に いる ときは そのまま）。まわる がわは いけごとに おぼえて ゆれない
const DETOUR_MARGIN := 1.5
var _pool_nodes: Array = []
var _detour_side := {}   # いけの instance id → まわる がわ（±1。2D の 回す 向き）


func arrow_waypoint(from: Vector3, target: Vector3) -> Vector3:
	if target == Vector3.INF:
		return target
	if _pool_nodes.is_empty():
		for c in get_children():
			if c is HazardPool:
				_pool_nodes.append(c)
		if _pool_nodes.is_empty():
			_pool_nodes.append(null)   # いけの ない 場所：もう さがさない
	var a := Vector2(from.x, from.z)
	var b := Vector2(target.x, target.z)
	# 行き先が いけの 上（ピロリきんが いけの 上を うろうろ）：いけの ふちの いちばん 近い ところまで
	for pool in _pool_nodes:
		if pool == null or not is_instance_valid(pool):
			continue
		var pc := Vector2(pool.global_position.x, pool.global_position.z)
		var pr: float = float(pool.radius) + DETOUR_MARGIN
		if b.distance_to(pc) < pr and a.distance_to(pc) >= pr:
			b = pc + ((b - pc).normalized() if b.distance_to(pc) > 0.01 else (a - pc).normalized()) * (pr + 0.05)
			target = Vector3(b.x, target.y, b.y)
	var ab := b - a
	var L := ab.length()
	if L < 0.5:
		return target
	var d := ab / L
	# いちばん 手前で ぶつかる いけ
	var hit = null
	var hit_t := INF
	for pool in _pool_nodes:
		if pool == null or not is_instance_valid(pool):
			continue
		var c := Vector2(pool.global_position.x, pool.global_position.z)
		var R: float = float(pool.radius) + DETOUR_MARGIN
		var id: int = pool.get_instance_id()
		if b.distance_to(c) < R:
			_detour_side.erase(id)
			continue
		var t := clampf((c - a).dot(d), 0.0, L)
		if (c - a).dot(d) <= 0.0 or (a + d * t).distance_to(c) >= R:   # うしろの いけ・とおらない いけ
			_detour_side.erase(id)
			continue
		if t < hit_t:
			hit_t = t
			hit = pool
	if hit == null:
		return target
	var c: Vector2 = Vector2(hit.global_position.x, hit.global_position.z)
	var R: float = float(hit.radius) + DETOUR_MARGIN
	var id: int = hit.get_instance_id()
	var ac := c - a
	if not _detour_side.has(id):
		# 道から 見て 円の まんなかと はんたいの がわを まわる ほうが 近い（2D は x と z）
		_detour_side[id] = 1.0 if d.cross(ac) > 0.0 else -1.0
	var side: float = _detour_side[id]
	var dist := ac.length()
	var dir: Vector2
	if dist <= R + 0.05:
		# 円の 中（ふちの そば）：まわる がわへ 円に そって、すこし 外へ
		var out := (a - c).normalized() if dist > 0.01 else -d
		var tang := Vector2(out.y, -out.x)
		if tang.dot(d) < 0.0:   # target の ほうへ すすむ 向きの 接線
			tang = -tang
		dir = (tang + out * 0.5).normalized()
	else:
		# 接線：まんなかへの 向きから asin(R / dist) だけ まわる がわへ（まんなかと はんたいの がわ）
		var ang := asin(clampf(R / dist, 0.0, 1.0))
		dir = (ac / dist).rotated(-ang * side)
	var reach := maxf(sqrt(maxf(dist * dist - R * R, 0.0)), 6.0)
	var w := a + dir * reach
	return Vector3(w.x, target.y, w.y)


## 矢印が指す「いま向かうところ」
func current_target_position() -> Vector3:
	if stage.get("arrow", "") == "nearest":
		var near := _nearest_open_target()
		if near != Vector3.INF:
			return near
	for m in missions:
		if m.done:
			continue
		match m.type:
			"defeat":
				return _nearest_in_group("enemy", func(n): return n.get("kind") == m.target and n.get("alive") and n.get("waiting") != true)
			"boss":
				return _nearest_in_group("enemy", func(n): return n.get("kind") == "boss_virus" and n.get("alive"))
			"cheer":
				return _nearest_in_group("friend", func(n): return n.get("kind") == m.target and not n.get("is_cheered"))
			"collect":
				if player.inventory.size() > 0 and _mission("deliver") != null:
					return _nearest_in_group("deliver", func(_n): return true)
				return _nearest_in_group("pickup", func(n): return n.get("kind") == m.target)
			"deliver":
				if player.inventory.size() > 0:
					return _nearest_in_group("deliver", func(_n): return true)
				return _nearest_in_group("pickup", func(_n): return true)
			"gate":
				for g in gates:
					if not g._counted:
						return g.global_position
			"sequence":
				# こたえを 教えないように、しんけいの まんなかを 遠くからだけ指す
				if neurons.is_empty():
					return Vector3.INF
				var c := Vector3.ZERO
				for nn in neurons:
					c += nn.global_position
				c /= neurons.size()
				return c if c.distance_to(player.global_position) > 16.0 else Vector3.INF
			"reach":
				# 口の とおりみち：先に ある だえきの しずくを 指す（ひろわなくても ゴールへ いける）
				if saliva_run != null:
					var sd := saliva_run.target()
					if sd != Vector3.INF:
						return sd
				if goal:
					return goal.global_position
	return Vector3.INF


## いま 矢印が つれて いく ミッション（current_target_position と 同じ えらびかた。読むだけ。HUD の たたんだ ミッションの 行）。
## 無ければ null
func current_target_mission() -> Mission:
	if player == null:
		return null
	if stage.get("arrow", "") == "nearest":
		var near := _nearest_open_target()
		if near != Vector3.INF:
			for m in missions:
				if not m.done and m.type in ["defeat", "cheer", "collect", "deliver"]:
					var d := _mission_target(m)
					if d != Vector3.INF and d.is_equal_approx(near):
						return m
	for m in missions:
		if not m.done:
			return _deliver_or(m)
	return null


## あつめる ミッションで ポケットに もう ある とき、矢印は とどけ先：とどける 行を 見せる
func _deliver_or(m: Mission) -> Mission:
	if m.type == "collect" and player.inventory.size() > 0:
		var dm := _mission("deliver")
		if dm != null and not dm.done:
			return dm
	return m


## ミッション m の いちばん 近い 相手（_nearest_open_target と 同じ）
func _mission_target(m: Mission) -> Vector3:
	match m.type:
		"defeat":
			return _nearest_in_group("enemy", func(n): return n.get("kind") == m.target and n.get("alive") and n.get("waiting") != true)
		"cheer":
			return _nearest_in_group("friend", func(n): return n.get("kind") == m.target and not n.get("is_cheered"))
		"collect":
			return _nearest_in_group("pickup", func(n): return n.get("kind") == m.target)
		"deliver":
			if player.inventory.size() > 0:
				return _nearest_in_group("deliver", func(_n): return true)
	return Vector3.INF


## "arrow": "nearest" の 場面：開いている ミッションの 相手の うち、いちばん 近い ものを 指す
## （リストの 順だと、あとの ミッションの 相手を 通りすぎてから もどる ことに なる 場面で 使う）
func _nearest_open_target() -> Vector3:
	var best := Vector3.INF
	var bd := INF
	for m in missions:
		if m.done:
			continue
		var t := Vector3.INF
		match m.type:
			"defeat":
				t = _nearest_in_group("enemy", func(n): return n.get("kind") == m.target and n.get("alive") and n.get("waiting") != true)
			"cheer":
				t = _nearest_in_group("friend", func(n): return n.get("kind") == m.target and not n.get("is_cheered"))
			"collect":
				t = _nearest_in_group("pickup", func(n): return n.get("kind") == m.target)
			"deliver":
				if player.inventory.size() > 0:
					t = _nearest_in_group("deliver", func(_n): return true)
		if t != Vector3.INF and t.distance_to(player.global_position) < bd:
			bd = t.distance_to(player.global_position)
			best = t
	return best


func _nearest_in_group(group: String, pred: Callable) -> Vector3:
	var best := Vector3.INF
	var bd := INF
	for n in get_tree().get_nodes_in_group(group):
		if not (n is Node3D) or not pred.call(n):
			continue
		var d: float = (n as Node3D).global_position.distance_to(player.global_position)
		if d < bd:
			bd = d
			best = (n as Node3D).global_position
	return best


# ---------------------------------------------------------------- 道・流れ
func path_direction_at(pos: Vector3) -> Vector3:
	return path.direction_at(pos) if path.is_valid() else Vector3.FORWARD


func path_sample(dist: float) -> Dictionary:
	return path.sample(dist)


func path_is_end(pos: Vector3) -> bool:
	return path.is_valid() and path.progress_at(pos) >= path.total - 4.0


## ミクロごうの スタート（MK_player。なかまが はじめに むく ところ。スポーンの とちゅうでも 使える）
func player_start() -> Vector3:
	var ps := _markers_of("player")
	return ps[0]["position"] if ps.size() > 0 else spawn_point


func path_start_position() -> Vector3:
	return path.start() if path.is_valid() else spawn_point


# ---------------------------------------------------------------- 進行
func _physics_process(delta: float) -> void:
	if not started or finished:
		return
	elapsed += delta
	_ride_intro_tick()
	# 流れ
	if flow_speed > 0.0 and path.is_valid() and player:
		player.external_push += path.direction_at(player.global_position) * flow_speed
	# ヒント
	if (_hints.size() > 0 or _event_hints.size() > 0) and missions.size() > 1 and _non_reach_done():
		_hints.clear()   # やる ことが 全部 おわったら、もう ヒントは 出さない（「さわってね」と 言われて もどって しまう）
		_event_hints.clear()
	# よこに うごかす ヒント（"unless": "steered"）は、もう よこに うごかして いる 子には 出さない（ふきだしが 道を ふさぐ だけ）
	if absf(Input.get_axis("move_left", "move_right")) > 0.3:
		_steered += delta
	if Input.get_action_strength("move_up") > 0.3:
		_sped += delta
	if _hints.size() > 0 and hint_dropped(_hints[0]):
		_hints.remove_at(0)
	# 出て いる「↑ で おいつこう」は、おいついた（おうえんした）・↑ を おした ら すぐ 消す（しめた あとも 1 びょう のこす）
	if not _hint_shown.is_empty() and String(_hint_shown.get("unless", "")) in ["cheered", "cheered_any", "shot"] and hint_dropped(_hint_shown):
		if Game.hud != null and is_instance_valid(Game.hud) and Game.hud.has_method("cut_say"):
			Game.hud.cut_say(_hint_text(_hint_shown), 1.0)
		_hint_shown = {}
	_sequence_tick()
	# ねんえきの バリア（はじめの ひと場面と、つかった あとの ひとこと）。時間の ヒントより 先：ふきだしが あいた コマに ヒントが
	# 先に 出ると、ひとことが 10 秒 またされて 出ない まま おわった（い（胃）の ヒントは いけの しらせが 消えた コマに 出る）
	_barrier_tick(delta)
	if _hints.size() > 0 and elapsed >= float(_hints[0]["at"]) and not Game.hud_busy() and not _seq_showing:
		var h: Dictionary = _hints[0]
		_hints.remove_at(0)
		var ht := _hint_text(h)
		Game.say(ht, read_time(ht, 5.0))
		_hint_shown = h if h.has("unless") else {}
		if String(h.get("unless", "")) == "steered":
			_steer_line_until = elapsed + read_time(ht, 5.0)
	_event_hint_tick()   # 時間の ヒントの あと（同じ コマで 出る 時に なって いれば 時間の ヒントが 先）
	_stick_nudge_tick()
	_goal_back(delta)
	_check_tube_end(delta)
	_tube_lead(delta)
	_exit_lead(delta)
	# カード
	_card_cd = maxf(_card_cd - delta, 0.0)
	_card_check -= delta
	if _card_check <= 0.0:
		_card_check = 0.3
		_check_cards()
	_show_queued_card()


## ヒントの "unless"：もう いらない ヒントは 出さずに すてる
##   "steered"：よこに うごかした 子には 出さない。くだの てびき（steer_guide.gd）が「ひだり・みぎ：よこへ うごく」を
##              出して いる あいだも 出さない（同じ ことを 2 か所で 言わない。てびきは 道を ふさがず、ふきだしは 画面の
##              下の まんなか（かたまりが くる ところ）を ふさぐので、てびきが 言う）
##   "cheered"：だれか ひとりでも おうえんした 子・もう ↑ を おした 子には 出さない（けっかんで ↑ を おさないと
##              せっけっきゅうに おいつけない）。出て いる あいだに そう なったら すぐ 消す
##   "cheered_any"：だれか ひとりでも おうえんした 子には 出さない（↑ は 見ない。ひろい 場所の「さわると たたかってくれるよ」。
##              はいでは ↑ を おすのは あたりまえなので "cheered" だと だれにも 出ない）。出て いる あいだに おうえんしたら すぐ 消す
##   "shot"：もう おくすりを うった 子には 出さない（うちかたの ヒント）。出て いる あいだに うったら すぐ 消す
func hint_dropped(h: Dictionary) -> bool:
	match String(h.get("unless", "")):
		"steered":
			if _steered >= STEERED_ENOUGH:
				return true
			var g = Game.hud.get_node_or_null("SteerGuide") if Game.hud != null and is_instance_valid(Game.hud) else null
			# てびきが 同じ ことを 言って いる あいだ（くだ：「よこ」の 行。ひろい 場所：むき・すすむの 行）は 出さない
			return g != null and g.has_method("teaching") and (g.teaching("slide") or g.teaching("steer"))
		"cheered":
			if _sped >= STEERED_ENOUGH:
				return true
			return _cheered_any()
		"cheered_any":
			return _cheered_any()
		"shot":
			return shots > 0
	return false


## できごとの ヒント（_event_hints の 説明）を 出す
func _event_hint_tick() -> void:
	if _event_hints.is_empty() or player == null or _seq_showing:
		return
	for eh in _event_hints.duplicate():
		var h: Dictionary = eh["h"]
		var times := 2 if h.has("again") else 1
		# 2 回 出した あとも、みちびきで てきの 前に とまって いる あいだは PARKED_AGAIN 秒ごとに（_parked_remind の 説明）
		var parked_rep := h.has("again") and int(eh["shown"]) >= times and String(h.get("unless", "")) == "shot"
		if hint_dropped(h) or (int(eh["shown"]) >= times and not (parked_rep and goal_back_on())):
			_event_hints.erase(eh)
			continue
		if elapsed < float(h.get("at", 0.0)) or Game.hud_busy():
			continue
		if parked_rep:
			if not lead_parked_now() or elapsed - float(eh["when"]) < PARKED_AGAIN:
				continue
		elif int(eh["shown"]) > 0 and elapsed - float(eh["when"]) < float(h["again"]):
			continue
		match String(h["on"]):
			"aim":
				if _aim_now() == null and not (parked_rep and player._auto_aim(true) != null):
					continue
			_:
				continue
		var ht := _hint_text(h)
		if int(eh["shown"]) > 0 and h.has("again_text"):
			ht = String(h.get("again_text_touch", h["again_text"])) if _touch_on() else String(h["again_text"])
		if not _say_now(ht, read_time(ht, 5.0)):
			continue   # 物語の ひとことの hold で 出なかった（数えない）
		eh["shown"] = int(eh["shown"]) + 1
		eh["when"] = elapsed
		if parked_rep:
			parked_reminders += 1
		_hint_shown = h if h.has("unless") else {}


## てきが 船の まえに いて、うてば あたる（"on": "aim"）：まえ AIM_CONE 度・AIM_R m いない（Player._auto_aim(true) と 同じ）で、
## 画面の 中（はしの 8% より 内がわ）に うつり、HUD の わく（hud_rects）の 下に なく、かべの かげ（レイヤー 1）に ない てき。
## 見つからなければ null（テストも 同じ 答えを 自分で はかる：smoke.gd の _fm_aim_in_view）
func _aim_now() -> Node3D:
	if player == null or not player.control_enabled:
		return null
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var vs := get_viewport().get_visible_rect().size
	var rects: Dictionary = Game.hud.hud_rects() if Game.hud != null and is_instance_valid(Game.hud) and Game.hud.has_method("hud_rects") else {}
	var space := get_world_3d().direct_space_state
	for e in get_tree().get_nodes_in_group("enemy"):
		if not (e is Node3D) or not e.get("alive") or not e.get("targetable"):
			continue
		var to: Vector3 = (e as Node3D).global_position - player.global_position
		to.y = 0.0
		if to.length() < 0.1 or to.length() > aim_range_for(e) or rad_to_deg(player.heading.angle_to(to.normalized())) > AIM_CONE:
			continue
		var ep: Vector3 = (e as Node3D).global_position
		if cam.is_position_behind(ep):
			continue
		var sp := cam.unproject_position(ep)
		if sp.x < vs.x * 0.08 or sp.x > vs.x * 0.92 or sp.y < vs.y * 0.08 or sp.y > vs.y * 0.92:
			continue
		var under := false
		for k in rects:
			if k != "pico" and (rects[k] as Rect2).has_point(sp):
				under = true
		if under:
			continue
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, ep, 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and (hit["position"] as Vector3).distance_to(ep) > 1.0:
			continue
		return e
	return null


## おくすりが じどうで ねらう きょり（m）：場所の "aim_r"、無ければ AIM_R。口は 9 m（前は 16 m で、スタートから うつだけで
## はの すきまの 2 ひきに とどき、たたかいが 3 びょうで おわった。いまは は（歯）の そばまで 行く）。Player._auto_aim・
## うちかたの ヒント（_aim_now）・もどした あと とめる きょり（lead_stop()）が みんな これを 使う
func aim_range() -> float:
	return float(stage.get("aim_r", AIM_R))


## てき 1 ぴきに とどく きょり：aim_range() ＋ てきの aim_extra（あなの 大きい むしばきん）
func aim_range_for(e: Node) -> float:
	var x = e.get("aim_extra") if e != null else null
	return aim_range() + (float(x) if x != null else 0.0)


## いま 見て ほしい てきが 画面に うつる 四角（無ければ 大きさ 0）。HUD が ミッションの わくを どける（hud.gd の
## _focus_under_missions）。いまは は（歯）の あなから 出た 大きい むしばきん（Enemy の behavior "peek"。まって いる あいだは 入れない）と、
## しょうちょうの おわりの ひと場面の むれと なかま（gut_finale.gd の screen_rect）と、場面の はじめの まと（_first_look_rect）
func focus_rect() -> Rect2:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Rect2()
	if finale_running():
		return finale.screen_rect(cam)   # 話の おわりの ひと場面：むれと なかま（gut_finale.gd）
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.get("behavior") != "peek" or not e.get("alive") or e.get("waiting") == true or not is_ancestor_of(e):
			continue
		var r: Rect2 = e.screen_box(cam)
		if r.has_area():
			return r
	return _first_look_rect(cam)


## 場面の はじめの まと（場所の "first_look"：船から この m いないの てき・なかま）の 画面の 四角。はじめの ひとことが 出て いる
## あいだ（FIRST_LOOK_MAX 秒まで）、船が まだ はじめの 所に いる うちだけ：ピコの ふきだしと カードの しらせを まとの 上に 出さない。
## い（胃）で、てびきを もう おえた 子の タッチの 画面では、ふきだしが ひだり上に 出て ピロリきんの 上はんぶんを 3 秒 ずっと かくした
## （まっさらな セーブでは てびきが ひだり上を ふさぐので 起きない：しらべは 両方で 見る）。船が うごいたら おわり（もう もどらない：
## うごく まとを おいかけて ふきだしが とびまわらない）
const FIRST_LOOK_MAX := 10.0
const FIRST_LOOK_MOVE := 1.5      # 船が はじめの 所から これだけ うごいたら おわり（m）
const FIRST_LOOK_TURN := 20.0     # 向きが これだけ かわったら おわり（度）
var _first_look_done := false
var _first_look_from := Vector3.INF
var _first_look_dir := Vector3.ZERO
func _first_look_rect(cam: Camera3D) -> Rect2:
	var within := float(stage.get("first_look", 0.0))
	if within <= 0.0 or _first_look_done or not started or player == null or not is_instance_valid(player):
		return Rect2()
	if _first_look_from == Vector3.INF:
		_first_look_from = player.global_position
		_first_look_dir = player.heading
	var intro: String = stage.get("intro", "")
	if elapsed > minf(FIRST_LOOK_MAX, read_time(intro, 6.0)) \
			or player.global_position.distance_to(_first_look_from) > FIRST_LOOK_MOVE \
			or rad_to_deg(player.heading.angle_to(_first_look_dir)) > FIRST_LOOK_TURN:
		_first_look_done = true
		return Rect2()
	var view := get_viewport().get_visible_rect()
	var out := Rect2()
	for g in ["enemy", "friend"]:
		for n in get_tree().get_nodes_in_group(g):
			if not is_ancestor_of(n) or n.get("alive") == false or not (n is Node3D):
				continue
			if (n as Node3D).global_position.distance_to(player.global_position) > within:
				continue
			var r: Rect2 = GutFinale.box_of(cam, n.get("model")).intersection(view)
			if r.has_area():
				out = r if not out.has_area() else out.merge(r)
	return out


## ふきだしと カードの しらせを 置かない 画面の 四角（無ければ 大きさ 0）：なみの しょくどうの 船の 前の 道（つぶが くる
## ところ。peristalsis.gd の track_rect）。focus_rect と ちがって 題と ミッションの わくは 消さない
func track_rect() -> Rect2:
	var cam := get_viewport().get_camera_3d()
	if cam == null or peristalsis == null:
		return Rect2()
	return peristalsis.track_rect(cam)


## なみの 場面で 船が よこに うごける はば ぜんぶの 画面の 四角（無ければ 大きさ 0。peristalsis.gd の sweep_rect）
func ship_sweep_rect() -> Rect2:
	var cam := get_viewport().get_camera_3d()
	if cam == null or peristalsis == null:
		return Rect2()
	return peristalsis.sweep_rect(cam)


## いま ふきだしに 出せたか（物語の ひとことの hold の あいだは 出ない）
func _say_now(text: String, seconds: float, hold := 0.0) -> bool:
	if Game.hud == null or not is_instance_valid(Game.hud):
		return false
	var said := [false]
	var cb := func(t: String): said[0] = said[0] or t == text
	Game.said.connect(cb)
	Game.say(text, seconds, hold)
	Game.said.disconnect(cb)
	return said[0]


## しまった ゴールから もどす 場所か（GOAL_BACK_R の 説明）
func goal_back_on() -> bool:
	return stage.has("goal_back_say") and path.is_valid() and stage.get("kind", "arena") == "arena" and not is_pass()


## ひろい 場所の しまった ゴールから 道を もどす（GOAL_BACK_R の 説明）
func _goal_back(delta: float) -> void:
	_locked_sfx_cd = maxf(_locked_sfx_cd - delta, 0.0)
	if goal == null or player == null or not goal_back_on() or player.autopilot_target != Vector3.INF \
			or not player.control_enabled or bool(player.get("_respawning")):
		_gb_turning = false
		_gb_lead = false
		return
	var steering := absf(Input.get_axis("move_left", "move_right")) > 0.05
	if not goal.locked:
		_gb_turning = false
		_lead_open(delta, steering)
		return
	_lead_tick(delta, steering)
	var to_goal: Vector3 = goal.global_position - player.global_position
	to_goal.y = 0.0
	var d := to_goal.length()
	if d > GOAL_BACK_LEAVE:
		_gb_visit = false
		_gb_turning = false
		return
	var tp := current_target_position()
	if tp == Vector3.INF or Vector2(tp.x - goal.global_position.x, tp.z - goal.global_position.z).length() < GOAL_BACK_R + 4.0:
		_gb_turning = false
		return
	# 道（MK_path。口は のどから まんなかの 線）を GOAL_BACK_PATH m もどった ところを 向く：行き先へ まっすぐ 向くと
	# せまい のどの かべに あたり、かべの はねかえり（player の _wall_glide）で のどの 中を いったり きたり した。
	# 口の まんなかの 線は した（舌）の 上の むしばきんの 5 m よこを とおる（その 前で _lead_tick が とめる）
	var pt: Vector3 = path.sample(maxf(path.progress_at(player.global_position) - GOAL_BACK_PATH, 0.0)).position
	var want := pt - player.global_position
	want.y = 0.0
	if want.length() < 0.5:
		_gb_turning = false
		return
	want = want.normalized()
	if not _gb_turning:
		if d > GOAL_BACK_R or d < 0.01 or player.heading.dot(to_goal / d) < 0.3 or steering:
			return
		_gb_turning = true
		_gb_t = 0.0
		goal_backs += 1
		_gb_lead = true
		if not _gb_visit:
			_gb_visit = true
			_play_locked()
			var line := String(stage["goal_back_say"])
			_say_now(line, read_time(line, 3.5), 1.5)
	_gb_t += delta
	var ang := player.heading.signed_angle_to(want, Vector3.UP)
	if steering or absf(rad_to_deg(ang)) < GOAL_BACK_DONE or _gb_t > GOAL_BACK_MAX:
		_gb_turning = false
		return
	var step := signf(ang) * minf(absf(ang), GOAL_BACK_TURN * delta)
	player.heading = player.heading.rotated(Vector3.UP, step).normalized()
	if absf(ang) > deg_to_rad(60.0):
		player.speed_mult = minf(player.speed_mult, GOAL_BACK_SLOW)


## てきの 前で とまる きょり（m）：とどく きょり（aim_range()）より 3 m 手前（てきは すみかから 2.6 m まで うごく）。
## LEAD_STOP より 遠く しない
func lead_stop(e: Node = null) -> float:
	if e != null and e.get("behavior") == "peek":
		return minf(LEAD_STOP_PEEK, aim_range_for(e) - 1.5)
	return minf(LEAD_STOP, aim_range() - 3.0)


## あなの 大きい むしばきん（うごかない。は（歯）の 上で 船より 3.5 m 高い）の 前で とまる きょり。6 m では カメラ（見おろす 角
## 19 ど）から 見て 頭が 画面の 上の 場所の 名前の 帯と ミッションの 札に かかった（smoke.gd の _check_tooth_frame）。
## うごかないので とどく きょり（aim_range_for()。12 m）の 1.5 m 手前
const LEAD_STOP_PEEK := 10.5


## ←→・↓ を おして いる（LEAD_RESUME の 説明）。おして いる・はなして まだ LEAD_RESUME 秒 たたない あいだ true
func _lead_held(delta: float, steering: bool) -> bool:
	if _lead_steering(steering):
		_lead_pause = LEAD_RESUME
		return true
	_lead_pause = maxf(_lead_pause - delta, 0.0)
	return _lead_pause > 0.0


func _lead_steering(steering: bool) -> bool:
	return steering or Input.is_action_pressed("move_down")


## みちびく 相手に なる てき：いきて いて、あなで まって いない（Enemy.waiting）。もぐって いる 大きい むしばきんは 相手の まま
static func _lead_target_ok(e: Node) -> bool:
	return e is Node3D and e.get("alive") and e.get("waiting") != true and (e.get("targetable") or e.get("behavior") == "peek")


## もどした あと、まだ うって いない 子の 船を いちばん 近い てきの 前で とめる（LEAD_SLOW の 説明）
func _lead_tick(delta: float, steering: bool) -> void:
	if not _gb_lead or _gb_turning:
		return
	var held := _lead_held(delta, steering)
	if held and _lead_steering(steering):
		return
	# はなした あとの LEAD_RESUME 秒は 向きは かえず、むしばきんの 手前で ゆっくりに する だけ（前に とまって いた 船が ←
	# で すこし まわった あと ↑ の まま すすんで、むしばきんに ぶつかった：1 本で ハート 1 つ）
	var best: Node3D = null
	var bd := INF
	for e in get_tree().get_nodes_in_group("enemy"):
		if not _lead_target_ok(e):
			continue
		var home = e.get("home")
		var hp: Vector3 = home if home is Vector3 else (e as Node3D).global_position
		var dd := Vector2(hp.x - player.global_position.x, hp.z - player.global_position.z).length()
		if dd < bd:
			bd = dd
			best = e
	if best == null:
		# あなの 大きい むしばきんが まだ まって いる（さいごの 1 ぴきを やっつけた すぐ あと）：やめずに まつ
		for e in get_tree().get_nodes_in_group("enemy"):
			if e is Node3D and e.get("alive") and is_ancestor_of(e):
				return
		_gb_lead = false
		return
	if bd > LEAD_SLOW:
		return
	var home2 = best.get("home")
	var to: Vector3 = (home2 if home2 is Vector3 else best.global_position) - player.global_position
	to.y = 0.0
	if to.length() > 0.1 and not held:
		var ang := player.heading.signed_angle_to(to.normalized(), Vector3.UP)
		player.heading = player.heading.rotated(Vector3.UP, signf(ang) * minf(absf(ang), LEAD_TURN * delta)).normalized()
	var stop := lead_stop(best)
	player.speed_mult = minf(player.speed_mult, clampf((bd - stop) / (LEAD_SLOW - stop), 0.0, 1.0))
	if bd <= stop + 0.5:
		lead_parked += delta
		_parked_t = elapsed
		_parked_enemy = best


## ゴールが ひらいた あと：道を GOAL_BACK_PATH m 先の ほうへ 向ける（LEAD_SLOW の 説明）
func _lead_open(delta: float, steering: bool) -> void:
	if not _gb_lead:
		return
	if _lead_held(delta, steering):
		return
	var pt: Vector3 = path.sample(minf(path.progress_at(player.global_position) + GOAL_BACK_PATH, path.total)).position
	var to := pt - player.global_position
	to.y = 0.0
	if to.length() < 0.5:
		return
	var ang := player.heading.signed_angle_to(to.normalized(), Vector3.UP)
	player.heading = player.heading.rotated(Vector3.UP, signf(ang) * minf(absf(ang), GOAL_BACK_TURN * delta)).normalized()
	if absf(ang) > deg_to_rad(60.0):
		player.speed_mult = minf(player.speed_mult, GOAL_BACK_SLOW)


## しまった ゴールに 船が ふれた（goal.gd が よぶ。4 秒に 1 回まで）：音と ことば。もどす 場所（goal_back_on）は もどす ひとこと
## （まだ 言って いなければ。←→ で じぶんで ゴールへ きた 子）、ほかの ひろい 場所は「まだ やることが あるよ：…」（前と 同じ）。
## くだは おくの しらせ（_check_tube_end）が 言うので 音だけ
func locked_goal_touched() -> void:
	_play_locked()
	if goal_back_on():
		if not _gb_visit:
			_gb_visit = true
			var line := String(stage["goal_back_say"])
			_say_now(line, read_time(line, 3.5), 1.5)
	elif stage.get("kind", "arena") == "arena" and not is_pass():
		Game.say("まだ やることが あるよ：" + remaining_text(), 4.0)


func _play_locked() -> void:
	if _locked_sfx_cd <= 0.0:
		_locked_sfx_cd = 3.0
		Sfx.play("locked")


func _cheered_any() -> bool:
	for m in missions:
		if m.type == "cheer" and m.current > 0:
			return true
	return false


## ヒントの 文（タッチの ときは "text_touch"）
func _hint_text(h: Dictionary) -> String:
	return String(h.get("text_touch", h["text"])) if _touch_on() else String(h["text"])


func _touch_on() -> bool:
	return Game.touch_controls != null and is_instance_valid(Game.touch_controls) and Game.touch_controls.visible


## くだの おくで やる ことが のこって いる（TUBE_END_ZONE の 説明）。なみが はこぶ しょくどう・とおりみちは 見ない
## （しょくどうは ↓ が きかない。とおりみちには ミッションが ない）
func _check_tube_end(delta: float) -> void:
	if stage.get("kind", "arena") != "tube" or peristalsis != null or not path.is_valid() or player == null:
		return
	_check_past_goal(delta)
	var got := 0
	for m in missions:
		if not m.is_reach():
			got += m.current
	var at := path.progress_at(player.global_position)
	# 何か できた・ずっと うしろへ もどった：数えなおす。おくの 少し 手前（↓ で ちょっと もどった）では 時間を とめる だけ
	# （前は おくを はなれる たびに 数えなおしたので、↓ と ↑ を くりかえす 子は いつまでも はこばれなかった）
	if missions.size() <= 1 or _non_reach_done() or got != _end_got or at < path.total - TUBE_END_RESET:
		_end_got = got
		_end_wait = 0.0
		_end_says = 0
		return
	if at < path.total - TUBE_END_ZONE:
		return
	if bool(player.get("_respawning")):
		return
	_end_wait += delta
	if _end_wait >= TUBE_END_BACK:
		_end_wait = 0.0
		_end_says = 0
		_to_path_start = true
		_carried_back = true
		tube_end_backs += 1
		player._respawn()
		return
	# しらせは 1 回。ヒント・とっさの ひとことの 上には 出す（3 秒しか ない）。物語の ひとことの hold の あいだは つぎの コマで
	if _end_wait >= TUBE_END_FIRST and _end_says < TUBE_END_SAYS:
		var t := tube_end_text(_touch_on())
		if _say_now(t, TUBE_END_BACK - _end_wait + 0.5):
			_end_says += 1


## ものしりカードの 点に ちかづいた（9 m）：カードを みつける（Game.find_card：音と HUD の 小さい しらせ）。
## ゲームは 止めない・ポップアップも 出さない。読むのは クリアの あと（「みつけた ものしりカード」）と ずかん。
## しらせの 3 秒の あいだに みつけた ものは _card_queue に ためて、あいたら 出す（すてない）
func _check_cards() -> void:
	if elapsed < 2.5:
		return
	for cp in card_points:
		var key: String = cp["key"]
		if SaveData.card_seen(stage_id, key) or _card_queue.has(key):
			continue
		var pos: Vector3 = cp["position"]
		var node = cp["node"]
		if node != null and is_instance_valid(node) and node is Node3D:
			pos = (node as Node3D).global_position
		elif cp.get("has_node", false):
			continue   # やっつけた てき・ひろった もの（その とき _find_card_of で みつけて いる）
		if pos == Vector3.INF:
			continue
		if pos.distance_to(player.global_position) < 9.0:
			_card_queue.append(key)


## おうえんした・やっつけた・ひろった・とどけた ものの カード（まだ みて いない とき）。しらせは _show_queued_card が 出す
func _find_card_of(key: String) -> void:
	if key == "" or not stage.get("cards", {}).has(key) or SaveData.card_seen(stage_id, key) or _card_queue.has(key):
		return
	_card_queue.append(key)
	_show_queued_card()


## たまった カードを 1 まいずつ しらせる（しらせが 重ならない ように 3 秒 あける）。
## 前の しらせが まだ ある あいだは 出さない：置く ところが 無くて まって いる しらせ（hud.gd の _chip_tick）は
## 出る までに 6 秒まで かかり、3 秒で つぎを 出すと、見せる 前に 入れかえて しまう（音だけ 鳴って 何も 出ない）
func _show_queued_card() -> void:
	# なみの しょくどうでは、のって いる あいだ しらせを 出さない（つぶの こたえ ＝ 左上の かずと 棒 と 同じ かどで とりあう）。
	# みつけた カードは ためて おき、ついた ときに _flush_cards が しらせる（「みつけた ものしりカード」と ずかんにも 入る）
	if peristalsis != null and not finished:
		return
	while not _card_queue.is_empty() and _card_cd <= 0.0 and elapsed >= 2.5 and not _chip_up():
		var key: String = _card_queue.pop_front()
		if SaveData.card_seen(stage_id, key):
			continue
		_card_cd = 3.0      # しらせ（2.5 秒）が 重ならない
		Game.find_card(stage_id, key)


func _chip_up() -> bool:
	return Game.hud != null and is_instance_valid(Game.hud) and Game.hud.card_chip() != null


## クリアの 前に、まだ しらせて いない カードを みつけた ことに する（しらせは 入れかわるが、
## 「みつけた ものしりカード」と ずかんには 入る）
func _flush_cards() -> void:
	while not _card_queue.is_empty():
		var key: String = _card_queue.pop_front()
		if not SaveData.card_seen(stage_id, key):
			Game.find_card(stage_id, key, true)


# ---------------------------------------------------------------- しんけいパズル
## さいしょの 見本は、ピコの ふきだし（はじめの せつめい）が きえて から 見せる（ふきだしの 下に 下の しんけいが
## かくれ、せつめいを 読んで いる あいだに 見本が おわって しまう）。ふきだしが ずっと きえない ときも 20 秒で はじめる。
## ヒントより 先に 見る（同じ コマで ヒントが ふきだしを とらない ように）
const SEQ_FIRST_WAIT_MAX := 20.0


func _sequence_tick() -> void:
	var sm := _mission("sequence")
	if sm != null and not sm.done and _seq.is_empty() and not _seq_showing and not _seq_pending and not neurons.is_empty():
		var c := Vector3.ZERO
		for nn in neurons:
			c += nn.global_position
		c /= neurons.size()
		var near := elapsed > 8.0 or player.global_position.distance_to(c) < 16.0
		if near and (not Game.hud_busy() or elapsed > SEQ_FIRST_WAIT_MAX):
			_start_sequence_round()


func _start_sequence_round() -> void:
	if neurons.is_empty():
		return
	var length := 3 + _seq_round
	_seq = []
	var last := -1
	for i in length:
		var n := randi() % neurons.size()
		if n == last:
			n = (n + 1) % neurons.size()
		_seq.append(n)
		last = n
	_seq_input = 0
	_show_sequence()


const SEQ_SAY_SEC := 1.4
const SEQ_LEAD := 1.6


func _show_sequence() -> void:
	_seq_showing = true
	for nn in neurons:
		nn.armed = false
	# カメラを 上から見る位置にして、ぜんぶの しんけいを 見せる（プレイヤーは その場で待つ）
	player.control_enabled = false
	player.velocity = Vector3.ZERO
	var c := Vector3.ZERO
	for nn in neurons:
		c += nn.global_position
	c /= neurons.size()
	camera.set_overview(c, overview_yaw(c))
	# ふきだしは しんけいが ひかる 前に きえる（SEQ_SAY_SEC ＜ SEQ_LEAD。ひかる あいだ 画面の 下を ふさがない）
	Game.say("よく みてね！", SEQ_SAY_SEC)
	var t := create_tween()
	t.tween_interval(SEQ_LEAD)
	for idx in _seq:
		var n := neurons[idx]
		t.tween_callback(func(): n.light_up(0.6))
		t.tween_interval(0.75)
	t.tween_callback(func():
		_seq_showing = false
		_seq_input = 0
		_seq_input_started = elapsed
		for nn in neurons:
			nn.armed = true
		camera.clear_overview()
		if not finished:
			player.control_enabled = true
		Game.say("きみの ばん！ おなじ じゅんばんに さわろう。", 3.0)
	)


## 俯瞰の 向き：まんなかから どれかの しんけいを まっすぐ 見る 向きの うち、いまの カメラに いちばん 近い もの。
## しんけいは まんなかを かこむ 正五角形なので、どの 向きでも ならびかたが はじめの 画面と 同じに なり、
## 上の 文字の わく（ミッション・そうじゅうの しかた）や 下の ふきだしに しんけいが かくれない（まわるのは 36° まで）
func overview_yaw(center: Vector3) -> float:
	var best := INF
	var best_d := INF
	for nn in neurons:
		var d := nn.global_position - center
		if Vector2(d.x, d.z).length() < 0.5:
			continue
		var y := atan2(-d.x, -d.z)
		var diff := absf(angle_difference(camera.yaw, y))
		if diff < best_d:
			best_d = diff
			best = y
	return best


func _on_neuron_touched(n: Neuron) -> void:
	if _seq.is_empty() or _seq_showing:
		return
	var m := _mission("sequence")
	if m == null or m.done:
		return
	if n.index == _seq[_seq_input]:
		n.light_up(0.5)
		_seq_input += 1
		if _seq_input >= _seq.size():
			_seq_round += 1
			m.add(1)
			_seq = []
			if not m.done:
				_seq_pending = true
				Game.say("せいかい！ つぎは もっと ながいよ。", 2.0)
				var t := create_tween()
				t.tween_interval(2.0)
				t.tween_callback(func():
					_seq_pending = false
					_start_sequence_round())
	elif elapsed - _seq_input_started < 0.6 and _seq_input == 0:
		# はじまった しゅんかんに たまたま 乗っていた しんけいは 数えない
		n.armed = false
	else:
		Sfx.play("wrong")
		Game.say("ざんねん！ もういちど みてね。", 2.0)
		_seq_input = 0
		_seq_showing = true  # もう一度見せるまで さわっても数えない
		for nn in neurons:
			nn.armed = false
		var t := create_tween()
		t.tween_interval(1.5)
		t.tween_callback(_show_sequence)


## テスト用：いまの正解の順番
func sequence_expected() -> Array[int]:
	return _seq


# ---------------------------------------------------------------- ひとつの 入力の 子を おわりまで つれて いく
## くだの おくの しらせ（_check_tube_end）：のこって いる いちばん はじめの ものと、とりかたを 1 行で。
## 「えいようが あと 2こ。← → キーで よってね！」（タッチは「えいよう あと 2こ。まるを よこへ！」：スティックの 名前「まる」を
## 言う。前の「まるで よろう！」は「まるで（〜の ようだ）」と 読めた。タッチは はばが 720 なので「が」を はぶく：「が」を のこすと
## 「ぜんだまきんが あと 1ぴき。」で 2 行に なった）。
## どちらも ふきだしの ふつうの はばで 1 行（キーは 860、タッチは 720。smoke.gd の _check_tube_end_line）。
## のこりが ない（ゴール いがいが みんな おわった）ときは 前の TUBE_END_TEXT。
## 前は「まだ のこって いるよ。はじめへ もどるね！」だけで、↑ だけの 子は 同じ ものを 同じ 線で 見のがし つづけた
## （しょうちょうで 150 びょうに 5 しゅう）
const TUBE_END_HOW := "← → キーで よってね！"
const TUBE_END_HOW_TOUCH := "まるを よこへ！"
## きん（いきもの）は ひき、ほかは こ
const LIVING_KINDS := ["zendama", "akudama", "mushiba", "pylori", "virus", "boss_virus"]
## くだの おくの しらせか（前の 文・のこりを 言う 文。テストが 見る）
static func is_tube_end_line(t: String) -> bool:
	t = t.replace("\u2060", "")
	return t == TUBE_END_TEXT or t == TUBE_END_TEXT_TOUCH or t.ends_with(TUBE_END_HOW) or t.ends_with(TUBE_END_HOW_TOUCH)


func tube_end_text(touch := false) -> String:
	var what := tube_end_missing(touch)
	if what == "":
		return TUBE_END_TEXT_TOUCH if touch else TUBE_END_TEXT
	return what + "。" + (TUBE_END_HOW_TOUCH if touch else TUBE_END_HOW)


## のこって いる いちばん はじめの もの（ミッションの じゅん）：「えいようが あと 2こ」「ぜんだまきんが あと 1ぴき」
## 「じゅうもうに とどけよう」。タッチは「が」を はぶく（はばが せまい）。無ければ ""
func tube_end_missing(touch := false) -> String:
	var ga := " " if touch else "が "
	for m in missions:
		if m.done or m.is_reach():
			continue
		match m.type:
			"collect", "deliver":
				var dm := _mission("deliver")
				if player != null and player.inventory.size() > 0 and dm != null and not dm.done:
					return "%sに とどけよう" % _thing_name(dm.target)
				if m.type == "deliver":
					continue   # ひろう ほうの ミッションが 言う
				return "%s%sあと %s" % [_thing_name(m.target), ga, count_word(m.count - m.current, m.target)]
			"cheer", "defeat":
				return "%s%sあと %s" % [_thing_name(m.target), ga, count_word(m.count - m.current, m.target)]
	return ""


## ものしりカードの 題から（ ）を とった 名前（「えいよう（栄養）」→「えいよう」）。無ければ キー
func _thing_name(key: String) -> String:
	var c: Dictionary = stage.get("cards", {}).get(key, {})
	var t := String(c.get("title", key))
	var i := t.find("（")
	return t.substr(0, i) if i > 0 else t


## 「2こ」「1ぴき」「3びき」
static func count_word(n: int, key: String) -> String:
	if not LIVING_KINDS.has(key):
		return "%dこ" % n
	if n in [1, 6, 8, 10]:
		return "%dぴき" % n
	if n == 3:
		return "%dびき" % n
	return "%dひき" % n


## くだの おくから はじめへ はこんだ あと（tube_end_backs が 1 いじょう。1 しゅうめは その 子の もの）、←→ を おして いない 子の
## 船を、道の 先に ある のこりの もの（いちばん 近い えいよう・おうえん して いない なかま・ポケットに えいようが あれば
## じゅうもう）の よこの 位置へ ゆっくり よせる（player.lead_side。船の はなが よる がわへ 向くので 見える）。
## ←→ を おすと すぐ やめ、はなして LEAD_RESUME 秒で また よせる（口の みちびきと 同じ）。
## とどけの ために とまって いる あいだ（player._hold_for_delivery）・かべを すべって いる あいだ（_flow_wall_slide）は よせない。
## よせる 先の 線が、道の 先 TUBE_LEAD_FOE m いないの てきに TUBE_LEAD_CLEAR m より 近いと、てきの よこ TUBE_LEAD_CLEAR m の
## 線へ ずらす（よけて とおれる てきへ はこばない）。かべの もりへは TUBE_LEAD_EDGE m より 外へ よせない
const TUBE_LEAD_SIDE := 0.6      # よせる つよさ（よこの 入力。0.6 で よこ 約 4.6 m/s）
const TUBE_LEAD_FULL := 2.0      # この m より はなれて いれば TUBE_LEAD_SIDE、ちかづくと よわく
const TUBE_LEAD_DEAD := 0.3      # この m より 近ければ よせない
const TUBE_LEAD_LOOK := 32.0     # 道の 先 この m までの ものを 見る
const TUBE_LEAD_EDGE := 5.0      # まんなかから この m より 外へ よせない（見えない さくは 約 6.2 m）
const TUBE_LEAD_FOE := 22.0       # 道の 先 この m までの てきを よける（よこ 4.6 m/s で 3 m よけるのに 0.7 秒。てきも 2.8 m/s で よって くる）
const TUBE_LEAD_CLEAR := 3.0     # てき（半径 0.8・ふれる 0.6）と 船（0.7）の あいだを あける
const TUBE_LEAD_DELIVER_IN := 1.4   # じゅうもうへは まんなかがわ この m 手前の 線（とどけ先の 輪 2.6 m の 中）
var _tube_lead_pause := 0.0
var _tube_lead_was := false
var tube_lead_on := false        # いま よせて いる（テストが 見る）
var tube_lead_target := Vector3.INF
func _tube_lead(delta: float) -> void:
	tube_lead_on = false
	tube_lead_target = Vector3.INF
	if tube_end_backs < 1 or player == null or stage.get("kind", "arena") != "tube" or peristalsis != null or is_pass() or finale_running() \
			or not path.is_valid() or not player.control_enabled or bool(player.get("_respawning")) or player.autopilot_target != Vector3.INF:
		return
	if absf(Input.get_axis("move_left", "move_right")) > 0.05:
		_tube_lead_pause = LEAD_RESUME
		return
	if _tube_lead_pause > 0.0:
		_tube_lead_pause = maxf(_tube_lead_pause - delta, 0.0)
		return
	if player.deliver_hold != null or player.wall_sliding:
		return
	var pp := path.progress_at(player.global_position)
	var best := Vector3.INF
	var best_at := INF
	var best_in := 0.0
	for c in _tube_lead_candidates():
		var cp: Vector3 = c[0]
		var at := path.progress_at(cp)
		if at < pp + 1.5 or at > pp + TUBE_LEAD_LOOK or at >= best_at:
			continue
		best = cp
		best_at = at
		best_in = c[1]
	var me := _lat(player.global_position)
	var want := me   # よせる 先が ない（ゴールへ いく だけ）：いまの 線の まま、てきだけ よける
	if best != Vector3.INF:
		want = _lat(best)
		want -= signf(want) * minf(best_in, absf(want))
		want = clampf(want, -TUBE_LEAD_EDGE, TUBE_LEAD_EDGE)
	# よけて とおれる てきへ はこばない
	for e in get_tree().get_nodes_in_group("enemy"):
		if not (e is Node3D) or not e.get("alive") or not is_ancestor_of(e):
			continue
		var ep: Vector3 = (e as Node3D).global_position
		var ea := path.progress_at(ep)
		if ea < pp - 1.0 or ea > pp + TUBE_LEAD_FOE:
			continue
		var el := _lat(ep)
		if absf(want - el) >= TUBE_LEAD_CLEAR:
			continue
		var side := signf(want - el) if absf(want - el) > 0.3 else signf(me - el)
		if side == 0.0:
			side = 1.0
		var w2 := el + side * TUBE_LEAD_CLEAR
		if absf(w2) > TUBE_LEAD_EDGE:
			w2 = el - side * TUBE_LEAD_CLEAR
		want = clampf(w2, -TUBE_LEAD_EDGE, TUBE_LEAD_EDGE)
	var gap := want - me
	tube_lead_target = best
	# 線の ちかくで ついたり きえたり しない（つける のは TUBE_LEAD_DEAD より 遠い とき、やめるのは その 半分より 近い とき）
	var dead := TUBE_LEAD_DEAD * (0.5 if _tube_lead_was else 1.0)
	_tube_lead_was = absf(gap) >= dead
	if absf(gap) < dead:
		return
	tube_lead_on = true
	player.lead_side = signf(gap) * TUBE_LEAD_SIDE * clampf(absf(gap) / TUBE_LEAD_FULL, 0.35, 1.0)


## よせる 先の こうほ：[位置, じゅうもうなら まんなかがわへ ずらす m]
func _tube_lead_candidates() -> Array:
	var out := []
	var dm := _mission("deliver")
	var carrying := player.inventory.size() > 0 and dm != null and not dm.done
	for m in missions:
		if m.done or m.is_reach():
			continue
		match m.type:
			"collect":
				for n in get_tree().get_nodes_in_group("pickup"):
					if n is Node3D and is_ancestor_of(n) and not n.is_queued_for_deletion() and n.get("kind") == m.target:
						out.append([(n as Node3D).global_position, 0.0])
			"cheer":
				for n in get_tree().get_nodes_in_group("friend"):
					if n is Node3D and is_ancestor_of(n) and n.get("kind") == m.target and not n.get("is_cheered"):
						out.append([(n as Node3D).global_position, 0.0])
	if carrying:
		for n in get_tree().get_nodes_in_group("deliver"):
			if n is Node3D and is_ancestor_of(n):
				out.append([(n as Node3D).global_position, TUBE_LEAD_DELIVER_IN])
	if goal != null and not goal.locked:
		out.append([goal.global_position, 0.0])   # ひらいた ゴールの わっかを はずさない
	return out


## 道の まんなかの 線からの よこの ずれ（m。右が ＋。player._tube_heading と 同じ 右）
func _lat(p: Vector3) -> float:
	var at := path.progress_at(p)
	var c: Vector3 = path.sample(at).get("position", p)
	var f := path.direction_at(p)
	f.y = 0.0
	if f.length() < 0.01:
		return 0.0
	f = f.normalized()
	return (p - c).dot(Vector3(-f.z, 0.0, f.x))


## ゴールが ひらいた あとの いけの ある ひろい 場所（いまは い（胃））：↑ だけ（と うつ だけ）の 子の 船を、矢印と 同じ
## いけを よける 道（arrow_waypoint）で ゴールへ むける。←→・↓ を おすと すぐ やめ、はなして LEAD_RESUME 秒で また
## （口の みちびきと 同じ）。まがる はやさ・まがる あいだ おそく するのは 口の もどしと 同じ（GOAL_BACK_TURN・GOAL_BACK_SLOW）。
## ゴールが ひらく 前は なにも しない（前に 胃で ↑ だけの 子を むしばきんの ように みちびいたら いけへ はこんだ）。
## 前は ひらいた あとも ↑ だけの 船が おわんの 中を はねまわり、いけに すべりこんだ（3 話 114 びょう、2 話 ↑＋うつ 48 びょう）
var _exit_pause := 0.0
var exit_lead_on := false        # いま ゴールへ みちびいて いる（テストが 見る）
func _exit_lead(delta: float) -> void:
	exit_lead_on = false
	if goal == null or goal.locked or player == null or finished or stage.get("kind", "arena") != "arena" or is_pass() or goal_back_on() \
			or not player.control_enabled or bool(player.get("_respawning")) or player.autopilot_target != Vector3.INF:
		return
	if not _has_pools():
		return
	if _lead_steering(absf(Input.get_axis("move_left", "move_right")) > 0.05):
		_exit_pause = LEAD_RESUME
		return
	if _exit_pause > 0.0:
		_exit_pause = maxf(_exit_pause - delta, 0.0)
		return
	if Input.get_action_strength("move_up") < 0.3:
		return
	var wp := arrow_waypoint(player.global_position, goal.global_position)
	var to := wp - player.global_position
	to.y = 0.0
	if to.length() < 0.5:
		return
	exit_lead_on = true
	var ang := player.heading.signed_angle_to(to.normalized(), Vector3.UP)
	player.heading = player.heading.rotated(Vector3.UP, signf(ang) * minf(absf(ang), GOAL_BACK_TURN * delta)).normalized()
	if absf(ang) > deg_to_rad(60.0):
		player.speed_mult = minf(player.speed_mult, GOAL_BACK_SLOW)


func _has_pools() -> bool:
	for c in get_children():
		if c is HazardPool:
			return true
	return false


## いま どの みちびきが はたらいて いるか（テストと 記録）："mouth"（口の もどした あと）・"tube"（くだの よせ）・"exit"（ゴールへ）・""
func lead_kind() -> String:
	if exit_lead_on:
		return "exit"
	if tube_lead_on:
		return "tube"
	if _gb_lead:
		return "mouth"
	return ""


## くだの ひらいた ゴールを とおりすぎて、おくの ふたの 前に いる（↑ だけでは もどれない）：TUBE_END_BACK 秒で ゴールの
## PAST_GOAL_BACK m 手前の 道の まん中へ もどす（ひとこと TUBE_PAST_GOAL_TEXT）。
## 前は ゴールの わっかの よこを とおった ↑ だけの 船が おくで ずっと まった（しょうちょう。のこりが ないので おくの しらせも ない）
const PAST_GOAL_BACK := 14.0
const TUBE_PAST_GOAL_TEXT := "ゴールを とおりすぎたよ。もどるね！"
var _past_goal_wait := 0.0
var _respawn_at := Vector3.INF        # つぎの respawn_position()（一度だけ）
var past_goal_backs := 0              # テストが 見る
func _check_past_goal(delta: float) -> void:
	if goal == null or goal.locked or finished or bool(player.get("_respawning")):
		_past_goal_wait = 0.0
		return
	var gp := path.progress_at(goal.global_position)
	var at := path.progress_at(player.global_position)
	if at < gp + 2.0 or at < path.total - TUBE_END_ZONE:
		_past_goal_wait = 0.0
		return
	_past_goal_wait += delta
	if _past_goal_wait >= TUBE_END_FIRST and _past_goal_wait - delta < TUBE_END_FIRST:
		_say_now(TUBE_PAST_GOAL_TEXT, TUBE_END_BACK - TUBE_END_FIRST + 0.5)
	if _past_goal_wait >= TUBE_END_BACK:
		_past_goal_wait = 0.0
		past_goal_backs += 1
		_respawn_at = path.sample(maxf(gp - PAST_GOAL_BACK, 0.0)).get("position", goal.global_position)
		player._respawn()


# ---------------------------------------------------------------- タッチの 子（見なおし 3 の 4・10・12）
## かんばんを 画面での 大きさでも うすく する（_fade_signs）：画面の 高さの SIGN_TALL より 大きく うつる かんばんは うすく しはじめ、
## SIGN_TALL_GONE で 消す（大きく うつった まま はんぶん うすい 板を 描かない）。前は きょり（SIGN_FADE_FAR〜SIGN_HIDE_NEAR）だけで、
## ↑ だけの 子が 3 秒で「のど」に 着くと、7 m の 板が ふだんの 3〜4 倍の 大きさで はんぶん うすく、カードの ふだの うしろに
## 見えた（見なおし 3 の D2）
const SIGN_TALL := 0.12          # 720 px の 画面で 86 px
const SIGN_TALL_GONE := 0.17     # 122 px（↑ だけの 子が「のど」に 3.6 秒で ここまで くる）
static func sign_tall_alpha(h_share: float) -> float:
	return 1.0 - smoothstep(SIGN_TALL, SIGN_TALL_GONE, h_share)


## かんばんが 画面に うつる 高さ（px。画像の しっぽと よはくも 入れた 高さ）。上か 下の はしが カメラの うしろ（カメラが 板の
## すぐ そば）なら とても 大きい 数（消す）
func sign_screen_h(cam: Camera3D, s: Node3D) -> float:
	var h := 0.0
	var off := 0.0
	if s is Sprite3D:
		var sp := s as Sprite3D
		if sp.texture == null:
			return 0.0
		h = sp.texture.get_height() * sp.pixel_size
		off = sp.offset.y * sp.pixel_size
	elif s is Label3D:
		var l := s as Label3D
		h = l.font_size * l.pixel_size * 1.4
	else:
		return 0.0
	var up := cam.global_transform.basis.y.normalized()
	var c := s.global_position + up * off
	var top := c + up * h * 0.5
	var bot := c - up * h * 0.5
	if cam.is_position_behind(top) or cam.is_position_behind(bot):
		return 1.0e6
	return absf(cam.unproject_position(top).y - cam.unproject_position(bot).y)


## うてる ものが いるか（ひとつの ところで きめる）：この 場面に いきて いる てき（あなで まつ 大きい むしばきん・だいおうも）が
## いれば true。タッチの「おくすり」ボタン（_touch_buttons）・船が うつか（player.gd）・そうじゅうの てびきの うつ 行（steer_guide.gd）が
## これを 見る。とおりみち・しょくどう・3 話の い（胃）では false（前は ボタンが 出て、おしても 何も ない ところに とんだ。見なおし 3 の A4）。
## あとから 出る てき（だいおうの ウイルス）も その とき いきて いれば 入る
func can_shoot() -> bool:
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.get("alive") and is_ancestor_of(e):
			return true
	return false


## タッチの ボタンを この 場面に 合わせる：うつ ものが いない 場面は「おくすり」を 出さない。なみに はこばれる しょくどう
## （↑ ↓ が きかない）は「ダッシュ」を 出さない。うてる てきが まえに いる あいだ「おくすり」を ふくらませる（pulse）：
## まだ 一度も うって いない 子と、みちびきで てきの 前に とまって いる 子（_parked_remind の 説明）
var _touch_snapped := false
func _touch_buttons() -> void:
	var tc: Control = Game.touch_controls
	if tc == null or not is_instance_valid(tc) or not tc.visible or not ("offer_shot" in tc):
		return
	if Game.level != self:
		return
	tc.offer_shot = can_shoot()
	tc.offer_dash = peristalsis == null
	if not _touch_snapped:
		_touch_snapped = true
		tc.snap_offer()   # 場面の はじめは すぐ（うつ ものが いない 場面で ボタンが うすく 消えて いくのを 見せない）
	var want := false
	if started and not finished and tc.offer_shot and (shots == 0 or lead_parked_now()):
		want = _aim_now() != null or (lead_parked_now() and player != null and player._auto_aim(true) != null)
	tc.pulse_on = want


## みちびき（_lead_tick）で てきの 前に とまって いて、まだ うって いない 子には、うちかたの ヒント（"on": "aim"・"again"・
## "unless": "shot"）を 2 回 出した あとも PARKED_AGAIN 秒ごとに みじかい 文（"again_text"）で 言いつづける。前は 16.6 秒と
## 27.9 秒の 2 回で おわり、のこりの 1 分 なにも 言わなかった（タッチで うえだけ。見なおし 3 の A5）。矢印は てきの 上に 出る
## （player.gd の _update_arrow）
const PARKED_AGAIN := 12.0
var _parked_t := -100.0
var _parked_enemy: Node3D = null
var parked_reminders := 0             # とまって いる あいだに くりかえした 回数（テストが 見る）
func lead_parked_now() -> bool:
	return elapsed - _parked_t < 0.1 and _parked_enemy != null and is_instance_valid(_parked_enemy) and bool(_parked_enemy.get("alive"))


## みちびきで とまって いる 船の 前の てき（いなければ null。player.gd の 矢印が 見る）
func lead_parked_enemy() -> Node3D:
	return _parked_enemy if lead_parked_now() else null


## タッチで スティックを さわらない 子（おくすりの ボタンだけ たたく 子）：ひろい 場所で そうじゅうの てびきが まだ
## むき・すすむを 教えて いる（steer_guide.gd の teaching("steer")）あいだ、うごかさない まま STICK_NUDGE_SEC 秒 たつか、
## うごかさずに STICK_NUDGE_SHOTS 回 うったら、ふきだしで 1 回だけ タッチの うごかしかた（場所の "unless": "steered" の
## ヒントの "text_touch"）を 言う。前は てびきが 出て いる あいだ その ヒントを すてて いたので、ボタンだけの 子は 120 秒
## なにも 聞かなかった（見なおし 3 の A2）。スティックの まるは 手本の うごきを 見せる（touch_controls.gd の ゴースト）。
## キーボードは かわらない
const STICK_NUDGE_SEC := 6.0
const STICK_NUDGE_SHOTS := 2
const STICK_TEXT := "ひだりの まるを ゆびで うえに ひくと すすむよ。"
var _stick_text := ""
var _moved := false
var stick_nudges := 0                 # 言った 回数（テストが 見る）
var stick_nudge_t := -1.0             # 言った elapsed（テストが 見る）
var _steer_line_until := -1.0
## ピコが うごかしかたを 言って いる あいだか（タッチの ひとこと・"unless": "steered" の ヒント）。そうじゅうの てびきは その
## あいだ てきに ゆずって うすく ならない（言って いる ことを てびきが 見せて いる）
func steer_line_up() -> bool:
	return elapsed < _steer_line_until
func _stick_nudge_tick() -> void:
	if stick_nudges > 0 or _moved or player == null:
		return
	if player.autopilot_target != Vector3.INF:
		_moved = true   # 自動操縦（テスト）は うごかして いる 子と 同じ
		return
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		if Input.is_action_pressed(a):
			_moved = true
			return
	if not _touch_on() or is_pass() or stage.get("kind", "arena") != "arena":
		return
	var g = Game.hud.get_node_or_null("SteerGuide") if Game.hud != null and is_instance_valid(Game.hud) else null
	if g == null or not g.has_method("teaching") or not g.teaching("steer"):
		return
	if elapsed < STICK_NUDGE_SEC and shots < STICK_NUDGE_SHOTS:
		return
	if Game.hud_busy() or _seq_showing:
		return
	var t := _stick_text if _stick_text != "" else STICK_TEXT
	if _say_now(t, read_time(t, 5.0)):
		stick_nudges += 1
		stick_nudge_t = elapsed
		_steer_line_until = elapsed + read_time(t, 5.0)


# ---------------------------------------------------------------- 話の おわりの ひと場面（gut_finale.gd）
## 場所の "finale"（{"gang": てきの 種類, "count": かず, "friends": なかまの 種類, "start_say": …, "win_say": …}）。
## 場面の "finale": false で その 場面だけ 切る（EpisodeDB.scene_stage は 場面の キーで 上書きする）。とおりみち・
## ミッションの ない 場面・道の ない 場所では はたらかない
var finale: GutFinale = null
func finale_wanted() -> bool:
	var c = stage.get("finale", null)
	if not (c is Dictionary) or (c as Dictionary).is_empty() or is_pass() or not path.is_valid() or goal == null:
		return false
	for m in missions:
		if not m.is_reach():
			return true
	return false


## いま ひと場面の あいだ（矢印を 出さない・くだの よせを しない・ほかの てきも ハートを へらさない）
func finale_running() -> bool:
	return finale != null and finale.running()


# ---------------------------------------------------------------- ねんえきの バリア（しょくどうから もって きた ぶん）
## この 場面が バリアを うけとるか：ハートが へる ことの ある 場面だけ（とおりみちと なみの しょくどうは うけとらない：つぎの 場面まで
## もって いく）。場面の "barrier"（テスト・撮影。steer_trace の --set=barrier=2）が あれば それ、無ければ Game.trip の "barrier"
func _take_barriers() -> void:
	if is_pass() or stage.has("waves"):
		return
	if stage.has("barrier"):
		barrier_start = clampi(int(stage["barrier"]), 0, 2)
	elif stage.has("ep"):
		var trip = Game.get("trip")
		if trip is Dictionary and typeof(trip.get("barrier")) in [TYPE_INT, TYPE_FLOAT]:
			barrier_start = clampi(int(trip["barrier"]), 0, 2)
			barrier_from_trip = true


func _on_barrier_changed(n: int, why: String) -> void:
	if why == "used" and not barrier_said and _barrier_say < 0.0:
		_barrier_say = 0.0
	barrier_changed.emit(n, why)


func _barrier_tick(delta: float) -> void:
	# はじめの ひと場面：1 まいずつ つける
	while _barrier_given < barrier_start and elapsed >= float(BARRIER_AT[mini(_barrier_given, BARRIER_AT.size() - 1)]):
		if _barrier_given == 0:
			Sfx.play("barrier_up")
		_barrier_given += 1
		player.give_barrier()
	# つかった あとの ひとこと：船が いけの 外に いて（いけの しらせは もう 出ない）、ふきだしが あいて から
	if _barrier_say >= 0.0:
		_barrier_say += delta
		if _barrier_say > BARRIER_SAY_WAIT:
			_barrier_say = -1.0   # ずっと ほかの 文が 出て いた：もう 言わない（つぎに つかった とき また ためす）
		elif player.pool_time <= 0.0 and not Game.hud_busy() and _say_now(BARRIER_SAVED_SAY, 3.5):
			barrier_said = true
			_barrier_say = -1.0


## いま もって いる バリア（まだ つけて いない はじめの ぶんも 数える。テスト・HUD）
func barriers_left() -> int:
	return (player.barriers if player != null else 0) + (barrier_start - _barrier_given)
