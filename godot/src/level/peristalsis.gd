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
##   い（胃）の とびら（NC_Cardia）。そこの わは いつも 少し しまって 見える。3 つの ところに 大きい つぶが 1 つずつ ある
##   （ひもの となりの レーン・とびらの 前の まんなか）：とると 船の 前を みどりの 光の 帯が はしる（黄色は ゴールだけ。
##   わ そのものは 光らせない：カメラの 前を ふさぐ）。gates_lit() ＝ とった 大きい つぶの かず（前は「前の ゲートから
##   ぶつからずに なみに のって とおった かず」。つぶの 無い コースでは いまも そう）。はたの かわり（はたは 出さない）。
## ・点（points）：つぶ 1・ぜんぶ とれた ひも ＋2・大きい つぶ 5。いちばん 多い 点（points_max）の 45 %・80 %（marks。切り上げ）を
##   こえると バリア 1 まい：船の まわりに 緑の わ（船の モデルの 子。玉で つつまない）が ぱっと 出て、左上の しるしが ともり、
##   船の 上に 1 秒「バリア 1まい！」の ふだ（ピコの ふきだしでは ない）。だえき なしで ぶつかると 3 点 こぼす（もう とった
##   バリアの しるしより 下へは へらない。つぶが 船から よこへ とびだす）。だえきの つるん・とびらの ふちでは こぼさない。
## ・い（胃）の とびら：おちて いない なみが とびらを DOOR_AFTER m こえるまでは ひらき、そうで なければ しまる（見えない かべ）。
##   しまった とびらの 前で 船は まつ（つぎの なみで ひらく。はさまった ことに しない：door_holding）。
##   2 だんめ から、とびらの まんなかから door_half m より 外を とおると ふちに ぶつかる（おちる）。
## ・じゃまもの（plan）：かたまり（場面の "lumps"。カルテ 2。場所の "lump_at"）と のみこんだ くうきの あわ（コースの "bubble"）。
##   どちらも レーン（まんなか・±LANE_W m）の まんなかに おく。2 だんめ からは あわの 列（コースの "row"：となりあう レーン 2 つを
##   ふさぐ あわ 2 つ。のこりの 1 レーンを ひもが とおる。列の あわは ゆれない）。ぶつかった あわは われて 消える（pop_bubble。
##   前は よこへ ずらした：となりの レーンの ひもの 上に 入った）。
## ・ねんえきの つぶ（ride_beads.gd）：だんの "course"（場所の "courses"）の ひも・大きい つぶ。きまりは course_problems()。
##   なみの わが かたまりに おいつくと、かたまりを おして いっしょに はこぶ（はこばれる かたまりは 船に ぶつからない。
##   つかまった ところで 0.25 秒で ちぢんで 見えなく なる：FoodLump.CARRY_GONE。ついた しゅんかんには どの かたまりも 見せない）。
## ・しんぞうの となり（だんの "heart"）：かべが 患者の しんぱくに あわせて ふくらむ。いちばん ふくらんだ ときに
##   さわると 船は まんなかへ そっと おされる（おちない・ハートも ゲートも へらない）。
## ・だえき（口で あつめた しずく。Game.trip の "saliva"、テストは 場面の "saliva"）：ぶつかる ときに 1 つ つかって つるん と
##   よこへ すべる（なみに のった まま。おちない・つぶも こぼさない）。列の あわでは あいた レーンの ほうへ すべる。
##   とびらの ふちでも つかう。
## ・おちる かずが ふえると やさしく なる（A6）：3 かいめ から 2 つめの なみが 0.6 秒で 来て、前の じゃまものが 小さく
##   ゆれなく なる。5 かいめ から 前と よこの じゃまものは すけて ぶつからない（6 かいめは ない）。
## ・とびらの ふちに ぶつかるのは 1 場面に 1 かいまで（もどされた 船は まんなかに おく。同じ ところで なんども はねかえさない）。
## ・こうとうがい（NC_Epiglottis）は ミクロごうが 近づくと とじる（きかんに 入れない）。TracheaPlug は 見えなく する。
##   ゴールは とびらの すぐ 先（光の はしらを 消して カメラへ かたむける）。ゴールの 面（道の m）を こえたら つく。
## ・まんなか（2 つめと 3 つめの せまい ところの あいだ。道の 6 わり）にも じゃまものを ならべる：なみに のった 船が じゃまもの・
##   しんぞうの かべ・せまい ところの どれにも であわない あいだは どの だんでも STRETCH_MAX 秒まで（quiet_stretch。テストが 見る）。
##   かたまりも あわも 無い だん（1 だんめを かたまり なしで）は コースの "no_lumps" の あわ（plan）。その あわは
##   やわらかい（コースの "soft"。_soft_bump：ぽよん と よこへ はじかれて なみに のった まま。つぎの せまい ところは 光らない）：
##   やさしく した だんが 2 だんめより おちる かずも つく 時間も ふえない ように。
##   とおりすぎた あわは 船の うしろ BUBBLE_FADE_M m で うすく 消え、カメラの すぐ そばでは あみめで ぬける（air_bubble.gd）。
## ・左上の よみだし（RideReadout）：つぶの しるしと 点（大きい 字。かわると はずむ・こぼすと ふるえる）、だえきの しずく、
##   文の 行（「なみを まってね」「つるん！」の あいだ だけ）。下に 点の 棒（BAR_W × BAR_H px）と、しるしの ところに バリアの
##   わの しるし 2 つ（とるまで 灰色）。センチと せまい ところの わの しるし 3 つは 出さない（"body_cm" は データに のこす）。
## ・つくと 左上の よみだしが けっかの スタンプに なる（みちの ちずと 同じ ことばと 色：バリア 2まい／バリア 1まい／とうちゃく）。
##   題の 下の まんなかに「かぞえ」（RideTally）：つぶの しるしと「とった 点 / ぜんぶ」が TALLY_COUNT_SEC 秒で のぼり、つづいて
##   バリアの わが 1 つずつ ぽんと 出る（音 tally_ring）。あそぶ 場面でも とおりみちでも 出る（Level.finish() が show_tally() を よぶ）。
##   なにも しないで ついた 子と、あつめて ついた 子の ちがいが つく しゅんかんに 見える（前は ピコの ひとことの 数だけ）。
## ・けっか（result()）：kind "wave"、tier ＝ バリア ＋ 1（3・2・1）、value ＝ 点。みちの ちずの スタンプの 段は バリアの しるしと
##   いちばん よい 点（route_line.gd）。
## ・やさしく した とき（場面の "eased" が 1 いじょう：2 回 つづけて バリア 0 まい。SaveData の pass_ease）：つぶに とどく きょりが
##   EASE_REACH m（ふだん 1.8）に なり、ぶつかっても こぼさない。コースは 同じ（だんが 下がる 場面は 下がった だんの コース）。

const LumpScript := preload("res://src/entities/lump.gd")
const BubbleScript := preload("res://src/entities/air_bubble.gd")
const T := preload("res://src/ui/ui_theme.gd")
const RouteLine := preload("res://src/ui/route_line.gd")
const BeadsScript := preload("res://src/level/ride_beads.gd")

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
## 船が いける よこの はば（m。この 外は まんなかへ おしもどす）。レーンは 3 つ（まんなか・±LANE_W）：←→ を おしつづけた
## 船は RIDE_HALF ＋ 0.2 m で とまり、よこの レーンの つぶ（とれる きょり 1.8 m）に とどく。前は 4.2 m（かべぎわ）
const RIDE_HALF := 3.2
const LANE_W := 2.8          # レーンの はば（まんなかの レーンから よこの レーンの まんなかまで。m。ゆかの 3 つの 谷）
const BEAD_GAP := 6.0        # ひもの 中の つぶの あいだ（m。なみの はやさ 20 m/s で 0.3 秒）
## なみに のる あいだ カメラを 上げて 見おろす（follow_camera.gd の ride）。い（胃）の とびらの CAM_BACK_FROM m 手前から
## CAM_BACK_TO m 手前までで もとの 高さへ もどす（とびらの 前の ついた 絵は 前の まま）
const CAM_BACK_FROM := 40.0
const CAM_BACK_TO := 12.0
const CAM_FOLLOW := 0.5      # カメラが 船の よこの ずれに ついて いく わり（のこりは 船が 画面の 中で よこに うごく）
## カメラの そばの わは カメラを よけて ひらく（しまった わ・せまい ところの わの 中に カメラが 入らない）：カメラが わの
## 厚みの CAM_RING_NEAR m 手前から ひらきはじめ、CAM_RING_AT m 手前では カメラの まわり CAM_RING_GAP m が あく
const CAM_RING_NEAR := 3.0
const CAM_RING_AT := 0.6
const CAM_RING_GAP := 0.7
const RING_SECTORS := 24     # わの 内がわの 半径を はかる 向きの かず（わは まんまるで ない：上が ひくい アーチ）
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
## おわり（ゴールの 面）・とびらの ゲート・ふちの はねかえり・しまった とびらの かべは、どれも とびらの この m 手前（「つく 線」）。
## 船も カメラも とびらの 手前（しょくどうの がわ）に いる うちに おわる。
## ・とびらの 2 m 先で おわった 版：カメラが とびらの まくの うしろに いて 船が 見えなかった。
## ・とびらの 1 m 手前で おわった 版：そこは とびらの わ（NC_Cardia。道に そって ±1.9 m の あつい ひさし）の 下で、
##   ろうとの いちばん せまい ところ。まんなかの 船は バリアの わが ひさしに 切られ（かくれた わり 0.27〜0.35）、
##   よこに よった 船は 36° の かべの 坂の 上で 体の 64 % が ひさしに かくれた（ブラウザ版で こわれて 見えた 絵）。
## いまは ひさしの 手前で つく（かくれた わりは しらべ --pack=eso_game:arrive が 見る）。場面の "finish_before" は はかる とき用
const FINISH_BEFORE := 3.5
const RIM_BACK_GAP := 2.5    # とびらの ふちに ぶつかった 船を もどす ところ（つく 線の この m 手前。しまった とびらの かべより 前）
## ゴールの 黄色い わっかは とびらの 先（GOAL_PAST）に ある：とびらの あなから 見えるのは、いつも ひさしと ゆかに 切られた
## 2 本の 弓。遠い うちは とびらの 両がわの 小さな 黄色い しるし（「あそこが ゴール」）だが、つく 前の 1 秒は 高さ 40〜120 px の
## 「こわれた わ」に 見えた（ブラウザ版の 絵）。つく 線まで GOAL_FADE_FAR m から うすく し、GOAL_FADE_NEAR m で 消す：
## さいごの 1 秒は ひらいた とびら だけ（goal.gd の set_ring_alpha。ついた あとは vanish_on_reach）
const GOAL_FADE_FAR := 40.0
const GOAL_FADE_NEAR := 22.0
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
const FALL_SAY := "なみから おちた。つぎの なみを まとう"   # つぶの 無い コースだけ（つぶの ある コースは 左上の「なみを まってね」と こぼれる つぶが 言う）
const WAIT_TEXT := "なみを まってね"
const SLIP_SAY := "つるん！"
## 点（設計 6 章）：つぶ 1・ぜんぶ とれた ひも ＋2・大きい つぶ 5。バリアの しるしは いちばん 多い 点の MARK_SHARE（切り上げ）。
## しるし 1 は はかって 45 % に きめた（設計は 35〜45 %）：なにも おさない・← だけ・→ だけの 船（ふだんの なみのりで いちばん
## 多くて だん 1：24 点、だん 2：32 点）が しるし 1（36・39 点）より 5 点 いじょう 下で、おそい 子（tests/slow_pilot.gd。
## いちばん 少なくて 40 点・47 点）は とどく。40 % だと だん 2 の → だけ（だえき 3 こ：32 点）が しるし 1（35 点）の 3 点 下。
## 数を かえたら テストの「eso players」（smoke.gd の _check_eso_players）と 表（NOTES の table_2b）を はかりなおす
const PT_BEAD := 1
const PT_STRING := 2
const PT_BIG := 5
const MARK_SHARE := [0.45, 0.8]
const SPILL := 3             # だえき なしで ぶつかった とき こぼす 点
## やさしく した とき つぶに とどく よこの きょり（m。ふだんは RideBeads.REACH 1.8）。設計は 2.4 m だが、2.4 m だと なにも
## おさない 船が やさしく した なみのりで バリアを 1 まい とる（37〜41 点。しるし 1 は 36 点）：2.0 m に した（28〜35 点）
const EASE_REACH := 2.0
const BARRIER_SAY := "ねんえきの バリア %dまい！"      # ついた ときの ピコの ひとこと（場面の clear_say の あと）
const NO_BARRIER_SAY := "つぶを もっと あつめると バリアに なるよ。"   # 20 こ とった 子にも 言う：「あつめて みよう」は 何も とらなかった ように 聞こえた
const PLACARD_SEC := 1.0     # 船の 上の「バリア Nまい！」の ふだが 出て いる 秒
const PLACARD_TEXT := "バリア %dまい！"
const PLACARD_FONT := 28
const PLACARD_GAP := 10.0    # 船の 四角と ふだの あいだ（px）
const PLACARD_POP := 1.25    # ふだが 出る ときの ふくらみ（0.18 秒で 1 倍に もどる）
const SHIP_PULSE := 0.14     # ひもを ぜんぶ とった とき 船が ふくらむ 分
const SHIP_PULSE_SEC := 0.3
const BAR_SPEED := 0.9       # 棒が のびる はやさ（1 秒に 棒の 何倍）
const MARK_BOUNCE_SEC := 0.45
const HEART_SAY := "となりで しんぞうが どくん どくん！"
const DOOR_SAY := "とびらの まんなかを とおろう"

var level: Node = null
var speed := 20.0
var body_cm := 25.0                   # 本物の からだでの 長さ（cm。場所の "waves"。カードの 数と 合う。いまは 画面に 出さない）
var rung: Dictionary = {}             # いまの だんの 数（StageDB の "ladder" の 行）
var step := 1
var start_after := 0.6
var first_back := 8.0
var second_back := 10.0
var second_delay := 0.8
var door_half := 3.0
var finish_before := FINISH_BEFORE     # つく 線（とびらの この m 手前）
var goal_fade := true                  # false ＝ 近づいても ゴールの わっかを うすく しない（しらべが こわして 見る）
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
## なみが 船を はこぶ 向きを 道の わくに 合わせるか（false は 前の はこびかた：しらべが こわして 見る）
var hold_lane := true
var _carry_prev := Vector3.ZERO   # 前の コマの はこぶ 向き（なみに のって いない あいだは ZERO）
var _rings: Array[Dictionary] = []    # {node, prog, basis, t, glow, pinch, lit}
var _cardia: Dictionary = {}
var gates: Array[Dictionary] = []     # {prog, ring, lit, done, door}
var _clean := true                    # 前の ゲートから ぶつかって いない（つぶの 無い コースの ゲートが つかう）
var points := 0                       # いまの 点（よみだしの かず）
var points_max := 0                   # コースの いちばん 多い 点
var marks: Array[int] = []            # バリアの しるしの 点（marks_for()）
var barriers := 0                     # とった バリア（0〜2）
var spill_n := SPILL                  # ぶつかって こぼす 点（やさしく した とき 0）
var eased := 0                        # やさしく した かず（場面の "eased"。1 いじょうで とどく きょり EASE_REACH・こぼさない）
var spills := 0                       # こぼした 回数
var spilled := 0                      # こぼした 点の 合計
var string_bonus := 0                 # ひもの ほうびを もらった 回数（テスト）
var placards := 0                     # ふだを 出した 回数（テスト）
var pops := 0                         # われた あわの かず（テスト）
var _ship_pulse := 0.0                # ひもを ぜんぶ とった とき 船が ふくらむ のこり（1 → 0）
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
var _pulse := 0.0
var _slip_show := 0.0                 # 左上に「つるん！」を 出して いる のこりの 秒（ピコの ふきだしが ふさがって いても 見える）
var _box_on: StyleBoxFlat = T.rounded(Color(1.0, 0.86, 0.35, 0.92), 18, 0)
var _box_off: StyleBoxFlat = T.rounded(Color(1, 1, 1, 0.82), 18, 0)
var _box_result: StyleBoxFlat = null  # ついた あとの スタンプの 色の わく（_update_readout）
var _result_tex: Texture2D = null     # ついた あとの スタンプの 絵（stamp_pass_wave_<段>。無ければ つぶ・なみの しるしの まま）
const RESULT_MARK_R := 12.5           # よみだしの スタンプの 絵（しるしの 箱の まん中。絵の 1 辺 32 px ＝ ROW_H）
var result_shown := false             # 左上の よみだしが けっかの スタンプに なった（テストが 見る）
const BAR_W := 240.0             # 点の 棒（px）
const BAR_H := 24.0
const BAR_ICON := 44.0           # バリアの しるし（わの 形）の 大きさ（px）
const BAR_PAD := 4.0             # 棒の 左右の あき
const BAR_BOX := Vector2(BAR_W + BAR_PAD * 2.0, 48.0)
const DROP_W := 22.0             # だえきの しずく 1 つの はば
const ROW_H := 32.0              # よみだしの 1 だんめの 高さ（px）
const COUNT_BOX := Vector2(48, ROW_H)   # よみだしの かずの 箱（2 けたが 入る）
const COUNT_FONT := 30
const TEXT_FONT := 20            # 文の 行（「なみを まってね」「つるん！」・けっか）
# よみだしの わくの あき（よこ・たて px）と、できごとで ふくらむ 分。よみだしは 272×88 px で いつも 同じ 大きさ：
# 画面の 2.6 %（ふくらんだ とき 2.9 %。HUD ぜんぶで 16 % まで：smoke.gd の HP_COVER_PANELS）
const READOUT_PAD := Vector2(12, 4)
const READOUT_SWELL := 0.06
const COUNT_LABEL_H := 42.0    # かずの 字の 箱の 高さ（行 ROW_H より 高い。上下に 同じだけ はみ出す）
const COUNT_BOUNCE := 0.4      # かずが かわった とき かずが ふくらむ 分
const COUNT_BOUNCE_SEC := 0.22
var _count_box: Control = null
var _count_label: Label = null        # とった つぶの かず（テストが 字・見えるか・ふくらみを 見る）
var _count_shown := -1
var _count_bounce := 0.0
var _count_shake := 0.0               # こぼした とき かずが ふるえる のこり（1 → 0）
const COUNT_SHAKE_SEC := 0.35
const COUNT_SHAKE_PX := 5.0
var _bar: Control = null              # 点の 棒と バリアの しるし（テストが 見る）
var _bar_fill := 0.0                  # 棒の 描いて いる 長さ（0〜1。点へ なめらかに 合わせる）
var _mark_bounce: Array[float] = [0.0, 0.0]   # しるしが ともった ときの はずみ（1 → 0）
var _drops: Control = null            # だえきの しずく
var _bar_back: StyleBoxFlat = null
var _bar_front: StyleBoxFlat = null
var _saliva0 := 0                     # はじめに もって いた だえき（しずくの 箱の はば）
var _placard: PanelContainer = null   # 船の 上の「バリア Nまい！」（HUD の 子 "RidePlacard"）
var _placard_label: Label = null
var _placard_t := 0.0
var _course_beads: Array[Dictionary] = []   # コースの つぶ（course_beads()。自動操縦が ひもを たどる）
var beads: RideBeads = null           # ねんえきの つぶ（コースの データが ある とき。src/level/ride_beads.gd）
var wave_cam := 1.0                   # 0 ＝ カメラを 上げない（くらべる ため。場面の "wave_cam"）
var clock := 0.0                      # 場面が はじまって からの 秒（つぶの 記録）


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
	wave_cam = float(st.get("wave_cam", 1.0))
	var fb = st.get("finish_before", FINISH_BEFORE)
	finish_before = float(fb) if (fb is int or fb is float) else FINISH_BEFORE
	var ev = st.get("eased", 0)
	eased = int(ev) if (ev is int or ev is float) else 0
	if eased > 0:
		spill_n = 0
	_swallow_t = start_after
	var patient := {}
	if st.has("ep"):
		patient = EpisodeDB.PATIENTS.get(EpisodeDB.get_episode(st["ep"]).get("patient", ""), {})
	bpm = float(patient.get("bpm", 70)) + float(rung.get("bpm_add", 0))
	# だえき：口で あつめた しずく（Game.trip）。テストは 場面の "saliva"。3 こまで
	var trip = Game.get("trip")
	var sv = st.get("saliva", trip.get("saliva", 0) if trip is Dictionary else 0)
	saliva = clampi(int(sv), 0, 3) if (sv is int or sv is float) else 0
	_saliva0 = saliva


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
	var cb := course_beads(level.stage, rung, path.total)
	_course_beads = cb
	if not cb.is_empty():
		beads = BeadsScript.new()
		beads.name = "RideBeads"
		beads.peri = self
		beads.setup(cb)
		if eased > 0:
			beads.reach = EASE_REACH
		add_child(beads)
		beads.taken.connect(_on_bead_taken)
		beads.string_done.connect(_on_string_done)
		points_max = score_max(cb)
		marks = marks_for(points_max)
	_set_ride_cam(path.progress_at(level.player.global_position) if level.player != null else 0.0, true)
	# 道の 四角は はじめの コマから（はじめの ひとことの ふきだしは 物理の 1 コマめより 前に 出る）
	_track_points(path.progress_at(level.player.global_position) if level.player != null else 0.0)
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
	var out := {"node": n, "prog": p, "basis": n.global_transform.basis, "t": t, "pinch": 1.0, "lit": 0.0}
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.merge(ring_shape(n as MeshInstance3D, out["basis"], t))
	return out


## わの 形（しまって いない とき）：{inner: じく（道の むき t）からの きょりの いちばん 小さい 値を まわりの 向き（RING_SECTORS の
## おうぎ）ごとに、half: じくに そった 半分の 厚み、u: おうぎ 0 の 向き}。カメラを よける のに つかう（_open_for_camera）
static func ring_shape(n: MeshInstance3D, basis0: Basis, t: Vector3) -> Dictionary:
	var u := t.cross(Vector3.UP).normalized()
	var w := t.cross(u)
	var inner: Array[float] = []
	inner.resize(RING_SECTORS)
	inner.fill(INF)
	var half := 0.0
	for s in n.mesh.get_surface_count():
		var verts: PackedVector3Array = n.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for v in verts:
			var rel := basis0 * v
			var ax := rel.dot(t)
			var rad := rel - t * ax
			var k := int(floor(fposmod(atan2(rad.dot(w), rad.dot(u)), TAU) / TAU * RING_SECTORS)) % RING_SECTORS
			inner[k] = minf(inner[k], rad.length())
			half = maxf(half, absf(ax))
	var out: Array[float] = []
	for k in RING_SECTORS:
		out.append(minf(inner[k], minf(inner[(k + 1) % RING_SECTORS], inner[(k + RING_SECTORS - 1) % RING_SECTORS])))
	return {"inner": out, "half": half, "u": u}


## カメラの そばの わは カメラを よけて ひらく：しまる 倍率 k を、カメラの まわり CAM_RING_GAP m が あく 大きさまで 上げる
## （1 ＝ しまって いない 大きさ まで）。f ＝ わの 厚みの 倍率
func _open_for_camera(r: Dictionary, k: float, f: float, cam_at: Vector3) -> float:
	if not r.has("inner") or cam_at == Vector3.INF:
		return k
	var t: Vector3 = r["t"]
	var rel := cam_at - (r["node"] as Node3D).global_position
	var ax := absf(rel.dot(t))
	var half := float(r["half"]) * f
	if ax > half + CAM_RING_NEAR:
		return k
	var rad := rel - t * rel.dot(t)
	var u: Vector3 = r["u"]
	var sec := int(floor(fposmod(atan2(rad.dot(t.cross(u)), rad.dot(u)), TAU) / TAU * RING_SECTORS)) % RING_SECTORS
	var inner: float = (r["inner"] as Array)[sec]
	if inner == INF:
		return k
	var need := minf((rad.length() + CAM_RING_GAP) / inner, 1.0)
	return maxf(k, lerpf(k, need, 1.0 - smoothstep(half + CAM_RING_AT, half + CAM_RING_NEAR, ax)))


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
		gates.append({"prog": float(_cardia["prog"]) - finish_before, "ring": _cardia, "lit": false, "done": false, "door": true})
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
		_goal_prog = float(_cardia["prog"]) - finish_before
	else:
		_goal_prog = path.progress_at(level.goal.global_position)
	# ついた しゅんかん、わっかは 足もとへ 来ないで その 場で 消える（goal.gd の vanish_on_reach）
	if "vanish_on_reach" in level.goal:
		level.goal.vanish_on_reach = not _cardia.is_empty()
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


## しまった とびらの 見えない かべ（つく 線。船だけ とめる。ひらいて いる ときは 当たらない）
func _make_door_plug() -> void:
	var path: LevelPath = level.path
	var p := float(_cardia["prog"]) - finish_before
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
		# はじまる 前から 道の 四角を 出して おく（はじめの ひとことの ふきだしを 1 コマめから 道の 外へ 置く）
		if level != null and not level.finished and level.player != null and level.path != null and level.path.is_valid():
			_track_points(level.path.progress_at(level.player.global_position))
		if level != null and level.finished:
			_arrive_tick(delta)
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
		# はこぶ 向きは、よこの 位置（_side_of）と つぶの 置き場と 同じ わく：いまの 線分の 向き（平ら）。
		# 前は path.direction_at()（つぎの 線分の 向きへ まぜる）で、何も 押さない 船が まがりかどの 内がわへ
		# 1.2 m まで 流れ、レーンを 6〜8 回 かえて つぶを 半分 とった（「何も しない ＝ まんなかの レーン」に ならない）
		var d := carry_frame(pp)
		if _carry_prev != Vector3.ZERO and hold_lane:
			# 道が まがったら 船の はやさも いっしょに まわす（まえの はやさが よこへ もれない）
			var turn := _carry_prev.signed_angle_to(d, Vector3.UP)
			if absf(turn) > 0.00001:
				player.velocity = player.velocity.rotated(Vector3.UP, turn)
		_carry_prev = d
		player.carry_dir = d if hold_lane else path.direction_at(player.global_position)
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
	if not on:
		_carry_prev = Vector3.ZERO
	riding = on
	_check_gates(pp, player)
	_last_prog = pp
	_best_prog = maxf(_best_prog, pp)
	# ゴールの 面を こえたら つき（とびらの ゲートと 同じ 面：先に ゲートを 数える。ふちで はねかえった コマは 船が もどって
	# いるので、いまの 位置で 見る）
	var gp_now := path.progress_at(player.global_position)
	_fade_goal(gp_now)
	_approach_ring(gp_now, player)
	if gp_now >= _goal_prog and level.goal != null and not level.goal.locked:
		_check_gates(gp_now, player)
		if path.progress_at(player.global_position) >= _goal_prog:
			level.goal.on_player_touch(player)
			if level.finished:
				_arrive_begin()   # ついた コマの うちに（つぎの コマだと、切れた わが 1 コマ 描かれる）
	_boost = lerpf(_boost, 1.0 if on else 0.0, 1.0 - exp(-4.0 * delta))
	if level.camera != null and "boost" in level.camera:
		level.camera.boost = _boost
	_set_ride_cam(pp, false)
	clock += delta
	var ship_side := _side_of(player.global_position, pp)
	if beads != null:
		beads.step(pp, ship_side, delta, player)
	_track_points(pp)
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


## なみの カメラ：場面の はじめから 上げて おく（おちても 下げない：ぶつかる たびに カメラが 上下しない）。
## い（胃）の とびらの 手前で もとの 高さへ もどす（ついた 絵は 前の まま：船・ひらいた とびら・ほし・札）
func _set_ride_cam(pp: float, snap: bool) -> void:
	var cam = level.camera
	if cam == null or not ("ride" in cam):
		return
	var k := wave_cam
	if not _cardia.is_empty():
		var cp := float(_cardia["prog"])
		k *= 1.0 - smoothstep(cp - CAM_BACK_FROM, cp - CAM_BACK_TO, pp)
	cam.ride = k
	# よこは 船の ずれの CAM_FOLLOW ぶん だけ ついて いく（カメラの 見る 点を まんなか よりへ ずらす）
	var p: Player = level.player
	if "ride_shift" in cam and p != null:
		# とびらの 前で カメラが 下がっても、よこは そのまま（船に ぜんぶ ついて いくと、かべぎわの 船の うしろで
		# ひくい カメラが わの 足に 入る：はかった −0.5 m）
		cam.ride_shift = -_right_at(pp) * _side_of(p.global_position, pp) * (1.0 - CAM_FOLLOW) * wave_cam
	if snap and cam.has_method("snap_to_target"):
		cam.snap_to_target()


## ゴールの わっかの こさ：つく 線までの m で（GOAL_FADE_FAR〜GOAL_FADE_NEAR）。とびらの ある しょくどう だけ
func _fade_goal(pp: float) -> void:
	if _cardia.is_empty() or level.goal == null or not level.goal.has_method("set_ring_alpha"):
		return
	level.goal.set_ring_alpha(smoothstep(GOAL_FADE_NEAR, GOAL_FADE_FAR, _goal_prog - pp) if goal_fade else 1.0)


## ついた あと（かぞえが 出て いる 3.6 秒）：なみが 船を とびらの 前の まんなかへ そっと おく。よこに よった まま ついた 船は
## かべの 坂の 上に いて、カメラは よこに ずれた まま（ride_shift は ついた コマで 止まって いた）、船の むこうの とびらは
## 画面の はしに うつった。いまは ARRIVE_GAIN・ARRIVE_SPEED で まんなかの 線へ すべり（3.4 m で 約 0.6 秒）、カメラも
## いっしょに まんなかへ もどる。前後には うごかさない（うしろへ さがると ぶつかって はねかえった ように 見える）
const ARRIVE_GAIN := 6.0     # よこの はやさ ＝ まんなかまでの m × これ（1/s）
const ARRIVE_SPEED := 9.0    # よこの はやさの 上（m/s）
const ARRIVE_NEAR := 0.25    # まんなかから この m いないに 来たら「おいた」（おいわいの 札と ほしは ここから：arriving()）
const ARRIVE_WAIT := 1.0     # おいわいを またせる いちばん 長い 秒（何かに ひっかかって も 札は 出る）
## ついた ときの よこが この m より 大きい 船の バリアの わは、まんなかへ すべって この m に 入る まで 見せない
## （ship_barrier.gd の hold_hidden・release）。よこの レーン（±2.8 m）で ついた 船の わは ろうとの かべに 入って いて、
## ついた コマで わの 33〜40 % が かくれた 弓に なる（はかった：よこ 2.5 m で 外の わの 17〜21 %、1.85 m から 0）。
## まんなかで ついた 船（よこ 0.5 m まで）の わは そのまま
const ARRIVE_RING_SIDE := 1.3
## つく 前の ろうと（とびらへ すぼまる ところ）でも、かべに 切られる わは 見せない（ブラウザ版で、つく 1 コマ 前に 切れた 弓が
## うつった）。はかった（steer_trace の --arrive-log --arrive-ride。船は ここを 1 秒に 18〜22 m で とおる）：
##   よこ 3.4 m（かべぎわ）：外の わが 線の 9.1 m 手前から 10〜21 %（10.9 m 手前は 0）、内の わは 線の 1.7 m 手前から 4〜33 %
##   よこ 3.2 m：線の 2.1 m 手前で 2 %、0.3 m 手前で 25〜29 %　　よこ 2.5 m：線の 上で はじめて 27 %（1.85 m は 0）
## きまり：線の RING_NEAR_M 手前から よこ RING_NEAR_SIDE より 外で かくす。外の わ（2 まいめ）を もって いる 船は、線の
## RING_FAR_M 手前から よこ RING_FAR_SIDE より 外でも（内の わ 1 本 だけなら 遠くでは 切れない：はやく かくさない）。
## いちど かくしたら、よこ RING_NEAR_SIDE − RING_SIDE_BACK より 内がわへ もどるまで 出さない（遠い ほうの はばで 出すと、
## 近い ほうの はばで すぐ また かくれて ちらつく）。ろうとより 前（のって いる あいだ）の わは かえない
const RING_FAR_M := 11.0
const RING_FAR_SIDE := 3.0
const RING_NEAR_M := 3.0
const RING_NEAR_SIDE := 1.8
const RING_SIDE_BACK := 0.3
var arrive_side := 0.0       # ついた あとの 船の よこ（m。テストが 見る）
var ring_hold := true        # false ＝ よこで ついても わを かくさない（しらべが こわして 見る）
var _arrive_t := 0.0         # ついて からの 秒
var _arrive_begun := false
func _arrive_begin() -> void:
	if _arrive_begun:
		return
	_arrive_begun = true
	var player: Player = level.player
	if player == null or level.path == null or not level.path.is_valid() or _cardia.is_empty() or not ring_hold:
		return
	var side := _side_of(player.global_position, level.path.progress_at(player.global_position))
	var sb := ShipBarrier.of(player, false)
	if sb != null and absf(side) > ARRIVE_RING_SIDE:
		sb.hold_hidden()


## つく 前（のって いる あいだの さいごの RING_FAR_M）：かべに 切られる ところの わを かくす・まんなかへ もどったら 出す
func _approach_ring(pp: float, player: Player) -> void:
	if not ring_hold or level.finished or _cardia.is_empty() or player == null:
		return
	var sb := ShipBarrier.of(player, false)
	if sb == null or sb.count() == 0:
		return
	var left := _goal_prog - pp
	if left > RING_FAR_M:
		if sb.held:
			sb.release()
		return
	var side := absf(_side_of(player.global_position, pp))
	var cut := side > RING_NEAR_SIDE if left <= RING_NEAR_M else (sb.count() >= 2 and side > RING_FAR_SIDE)
	if cut:
		if not sb.held:
			sb.hold_hidden()
	elif sb.held and side < RING_NEAR_SIDE - RING_SIDE_BACK:
		sb.release()


func _arrive_tick(delta: float) -> void:
	_arrive_begin()
	_arrive_t += delta
	var player: Player = level.player
	if player == null or level.path == null or not level.path.is_valid() or _cardia.is_empty():
		return
	var pp: float = level.path.progress_at(player.global_position)
	var side := _side_of(player.global_position, pp)
	arrive_side = side
	var sb := ShipBarrier.of(player, false)
	if sb != null and sb.held and (absf(side) <= ARRIVE_RING_SIDE or _arrive_t >= ARRIVE_WAIT):
		sb.release()
	var right := _right_at(pp)
	player.external_push += right * clampf(-side * ARRIVE_GAIN, -ARRIVE_SPEED, ARRIVE_SPEED)
	var cam = level.camera
	if cam != null and "ride_shift" in cam:
		cam.ride_shift = -right * side * (1.0 - CAM_FOLLOW) * wave_cam


## ついた 船が まだ まんなかへ すべって いるか（Level.party_hold()：その あいだ おいわいの 札と ほしを 置かない）
func arriving() -> bool:
	if level == null or not level.finished or _cardia.is_empty() or _arrive_t >= ARRIVE_WAIT:
		return false
	var player: Player = level.player
	if player == null or level.path == null or not level.path.is_valid():
		return false
	return absf(_side_of(player.global_position, level.path.progress_at(player.global_position))) > ARRIVE_NEAR


## 船の 前の 道（つぶが くる ところ）：はしの レーン 2 本の TRACK_SECS 秒 先の 点（つぶの 高さ）。画面の 四角は track_rect()。
## ゆかを さがす 線は 物理の コマで ひく（HUD は 毎コマ 四角だけ 読む）
const TRACK_SECS := [0.45, 1.0, 1.6]
var track_on := true                  # false ＝ 道の 四角を 出さない（しらべが こわして 見る）
var _track_pts := PackedVector3Array()
func _track_points(pp: float) -> void:
	_track_pts.clear()
	var cam = level.camera
	if beads == null or not track_on or cam == null or not ("ride" in cam) or float(cam.ride) < 0.5 or level.finished:
		return
	for sec in TRACK_SECS:
		for side in [-LANE_W, LANE_W]:
			_track_pts.append(beads.spot(pp + speed * float(sec), side))


## 船の 前の 道の 画面の 四角。ピコの ふきだしと カードの しらせは ここに 置かない（Level.track_rect() → hud.track_box()：
## 前は カルテ 2 の はじめの 5 秒、ふきだしと しらせが 船の すぐ 上の レーンを ふさぎ、つぎの つぶが 見えなかった）。
## なみの カメラが 上がって いる あいだ だけ（とびらの 前で カメラが 下がったら 無い）
func track_rect(cam: Camera3D) -> Rect2:
	var out := Rect2()
	if cam == null:
		return out
	var first := true
	for w in _track_pts:
		if cam.is_position_behind(w):
			continue
		var sp := cam.unproject_position(w)
		if first:
			out = Rect2(sp, Vector2.ZERO)
			first = false
		else:
			out = out.expand(sp)
	return out


## 船が よこに うごける はば ぜんぶの 画面の 四角：いまの 道の ところで、船の はこ（hud.gd の _ship_rect と 同じ ±0.7 m）を
## よこ −RIDE_HALF・0・＋RIDE_HALF に 置いた 和。なみの 場面の ふきだしは 置き場を えらぶ とき これを よける
## （Level.ship_sweep_rect() → hud.gd の _place_msg：えらんだ あとで 船が レーンを かえても ふさがらない）
func sweep_rect(cam: Camera3D) -> Rect2:
	var out := Rect2()
	var p: Player = level.player if level != null else null
	if cam == null or p == null or not is_instance_valid(p):
		return out
	var pp: float = level.path.progress_at(p.global_position)
	var right := _right_at(pp)
	var side := _side_of(p.global_position, pp)
	var first := true
	for to in [-RIDE_HALF, 0.0, RIDE_HALF]:
		# カメラは 船の よこの ずれの CAM_FOLLOW ぶん ついて くる：画面では のこりの ぶんだけ よこへ うごく
		var c: Vector3 = p.global_position + right * (float(to) - side) * (1.0 - CAM_FOLLOW) + Vector3.UP * 0.3
		for i in 8:
			var q := c + Vector3(0.7 if i & 1 else -0.7, 0.6 if i & 2 else -0.7, 0.7 if i & 4 else -0.7)
			if cam.is_position_behind(q):
				return Rect2()
			var sp := cam.unproject_position(q)
			out = Rect2(sp, Vector2.ZERO) if first else out.expand(sp)
			first = false
	return out


# ---------------------------------------------------------------- わ・ゲート・とびら
func _update_rings(delta: float) -> void:
	_flash = maxf(_flash - delta / GATE_FLASH_SEC, 0.0)
	var cam3 := get_viewport().get_camera_3d() if is_inside_tree() else null
	var cam_at := cam3.global_position if cam3 != null else Vector3.INF
	for r in _rings:
		var a := squeeze_at(r["prog"])
		var k := _open_for_camera(r, (1.0 - SQUEEZE * a) * float(r["pinch"]), 1.0 + 0.35 * a, cam_at)
		r["k"] = k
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
		if beads != null:
			continue   # つぶの ある コース：光る（lit）のは その ところの 大きい つぶを とった とき（_big_taken）
		g["lit"] = riding and _clean
		_clean = true
		if g["lit"]:
			_flash_from = float(g["prog"])
			_flash = 1.0
			Sfx.play("gate_lit")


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
	# ふちは やわらかい：船を つく 線の 手前（RIM_BACK_GAP m）の まんなかへ もどす（つぎの なみで まんなかを とおれる。
	# はしに のこすと、おした まま の 子は また ふちへ いって なんども ぶつかった）
	var back := float(_cardia["prog"]) - finish_before - RIM_BACK_GAP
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
		_door_plug.collision_layer = 1 if (not door_open and pp < cp - finish_before - 1.0) else 0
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
	# あわは コースの 行（"bubble"：レーン）から。"no_lumps" の あわは かたまりの 無い 場面だけ（1 だんめを かたまり なしで
	# とおる：やさしく した とおりみち・場所だけ。からっぽの くだに しない）。"soft" は やわらかい あわ（おちない）
	var n_lump_out := out.size()
	var row_i := 0
	for e in course_of(stage, row):
		var d: Dictionary = e
		if d.has("row"):
			# あわの 列：ふさぐ レーンごとに あわ 1 つ（"row" ＝ 列の 番号、"gap" ＝ あいた レーンの よこ m。ゆれない）
			var blocked: Array = d["row"]
			var gap_side := NAN
			for ln in [-1.0, 0.0, 1.0]:
				var free := true
				for bl in blocked:
					if absf(float(bl) - ln) < 0.01:
						free = false
				if free and is_nan(gap_side):
					gap_side = ln * LANE_W
			for bl in blocked:
				out.append({"kind": "bubble", "meet": course_m(d, total), "side": float(bl) * LANE_W, "r": BUBBLE_R, "v": 0.0,
					"soft": false, "row": row_i, "gap": gap_side})
			row_i += 1
			continue
		if not d.has("bubble") or (bool(d.get("no_lumps", false)) and n_lumps > 0):
			continue
		# かたまりの ある 場面で かたまりに 近すぎる あわは 出さない（いまの 話には 無い 組み合わせ。データが まちがって いても
		# じゃまものが かさならない。きまりは course_problems() が 文に する）
		var meet := course_m(d, total)
		var crowded := false
		for i in n_lump_out:
			if absf(float(out[i]["meet"]) - meet) < gap:
				crowded = true
		if crowded:
			continue
		out.append({"kind": "bubble", "meet": meet, "side": float(d["bubble"]) * LANE_W, "r": BUBBLE_R, "v": 0.0,
			"soft": bool(d.get("soft", false))})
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
	# つぶも であう もの（ひもの あいだは 9〜17 m。ひもの 中は 6 m おき）
	for bd in course_beads(stage, row, total):
		pts.append(float(bd["m"]))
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


# ---------------------------------------------------------------- コース（つぶの ひも・大きい つぶ・あわ。だんの "course"）
## その だんの コース：だんの "course" は 場所の "courses" の 名前（または ならび そのもの）。場面の "course"（ならび）が
## あれば それ（テストが こわした コースを 入れる）。1 つの 行（"m" ＝ 道の m。"at" ＝ 道の 長さの わり でも 書ける）：
##   {"m": 30, "beads": [0, 0, 0.25, 0.5, 0.75, 1]}   つぶの ひも。m ＝ 1 つめの つぶ、数は つぶ 1 つずつの レーン
##                                                    （−1 ひだり・0 まんなか・1 みぎ × LANE_W m。とちゅうは 小数）。BEAD_GAP m おき
##   {"m": 49, "big": -1}                             大きい つぶ（レーン）
##   {"m": 118, "bubble": 0}                          あわ 1 つ（レーン）。"soft": true ＝ やわらかい（ぶつかっても おちない）、
##                                                    "no_lumps": true ＝ かたまりの 無い 場面だけ 出す
## きまりは course_problems() が しらべる（テストが どの だんも・かたまり あり なしで よぶ）
static func course_of(stage: Dictionary, row: Dictionary) -> Array:
	var c = stage.get("course", null)
	if c is Array:
		return c
	c = row.get("course", null)
	if c is String:
		c = (stage.get("courses", {}) as Dictionary).get(c, null)
	return c if c is Array else []


## コースの 行の 道の m
static func course_m(d: Dictionary, total: float) -> float:
	return float(d["m"]) if d.has("m") else float(d.get("at", 0.0)) * total


## コースの つぶ（道の m の じゅん）：[{m, side, big, string（ひもの 番号。大きい つぶは −1）, k（ひもの 中の 番号）, n（ひもの 長さ）}]
static func course_beads(stage: Dictionary, row: Dictionary, total: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var si := 0
	for e in course_of(stage, row):
		var d: Dictionary = e
		var at := course_m(d, total)
		if d.has("beads"):
			var lanes: Array = d["beads"]
			for k in lanes.size():
				out.append({"m": at + BEAD_GAP * float(k), "side": float(lanes[k]) * LANE_W, "big": false, "string": si, "k": k, "n": lanes.size()})
			si += 1
		if d.has("big"):
			out.append({"m": at, "side": float(d["big"]) * LANE_W, "big": true, "string": -1, "k": 0, "n": 1})
	out.sort_custom(func(a, b): return a["m"] < b["m"])
	return out


## うごかない 船（よこ 0・±LAZY_SIDE に いる だけ）が とれる 点（設計 6 章の 点：つぶ 1・ぜんぶ とれた ひも ＋2・大きい つぶ 5）と、
## コースの いちばん 多い 点。ぶつかって よこへ はねた 船は 数えない（走らせて はかる）。part 2 の バリアの しるし
## （いちばん 多い 点の 45 %。うごかない 船は それより 5 点 いじょう 下）を きめる ときに 使う
## 返す もの：{"max": 点, "lazy": {よこ m: 点}, "beads": {よこ m: とれる ふつうの つぶ}}
static func lazy_points(stage: Dictionary, row: Dictionary, total: float) -> Dictionary:
	var beads := course_beads(stage, row, total)
	var n_strings := {}
	var n_beads := 0
	var n_big := 0
	for bd in beads:
		if bd["big"]:
			n_big += 1
		else:
			n_beads += 1
			n_strings[int(bd["string"])] = true
	var out := {"max": PT_BEAD * n_beads + PT_STRING * n_strings.size() + PT_BIG * n_big, "lazy": {}, "beads": {}}
	for sd in [0.0, -LAZY_SIDE, LAZY_SIDE]:
		var pts := 0
		var got := 0
		var in_string := {}
		for bd in beads:
			if absf(float(bd["side"]) - sd) > BeadsScript.REACH:
				continue
			if bd["big"]:
				pts += PT_BIG
			else:
				got += 1
				in_string[int(bd["string"])] = int(in_string.get(int(bd["string"]), 0)) + 1
				if int(in_string[int(bd["string"])]) == int(bd["n"]):
					pts += PT_STRING
		out["lazy"][sd] = pts + PT_BEAD * got
		out["beads"][sd] = got
	return out


## コースの いちばん 多い 点（course_beads() の ならびから）：つぶ ＋ ひも 1 本ごとに PT_STRING ＋ 大きい つぶ
static func score_max(beads: Array) -> int:
	var n := 0
	var strings := {}
	for bd in beads:
		if bd["big"]:
			n += PT_BIG
		else:
			n += PT_BEAD
			strings[int(bd["string"])] = true
	return n + PT_STRING * strings.size()


## バリアの しるしの 点：いちばん 多い 点の MARK_SHARE（切り上げ。78 点なら 36 と 63、86 点なら 39 と 69）
static func marks_for(max_points: int) -> Array[int]:
	var out: Array[int] = []
	for sh in MARK_SHARE:
		out.append(int(ceil(float(max_points) * float(sh) - 0.0001)))
	return out


## ひもを たどる 船の よこ（m）：道の m の ところの ひもの 位置。ひもの 中は つぶの あいだを まっすぐ、ひもの あいだは
## 前の ひもの おわりの レーン（つぎの ひもは そこから はじまる）。はじめの ひもの 前は まんなか
static func string_side_at(beads: Array, m: float) -> float:
	var prev := {}
	for bd in beads:
		if bd["big"]:
			continue
		if float(bd["m"]) > m:
			if prev.is_empty():
				return 0.0
			if int(prev["string"]) != int(bd["string"]):
				return float(prev["side"])
			var f := (m - float(prev["m"])) / maxf(float(bd["m"]) - float(prev["m"]), 0.001)
			return lerpf(float(prev["side"]), float(bd["side"]), f)
		prev = bd
	return float(prev["side"]) if not prev.is_empty() else 0.0


## コースの きまり（設計 5 章の うち いま ある もの）。まもって いない きまり 1 つに 文 1 つ（空 ＝ よい）。
## stage ＝ 場所か 場面の 辞書（"lumps" の かずで かたまりの ある なしが きまる）、row ＝ だんの 行、total ＝ 道の 長さ（m）。
##  1 ひも：つぶ 5〜7 こ、ぜんぶで COURSE_BEADS_MIN〜MAX こ、レーンで おわり、前の ひもの おわった レーンから はじまる、
##    ひもの あいだは 9〜17 m、よこの はやさ SIDE_SPEED_MAX m/s まで、1 本で レーン 1 つぶん まで
##  2 はじめの ひも：まんなかの レーンで、のって 1.5 秒 いないに はじまり、みぎへ まがる
##  3 じゃまもの：レーンの まんなか、ひも 2 本が すぎて から（大きい つぶの 先の あわ だけは その 前でも よい）、はじめの 1 つは
##    ひもの レーンの よこの 1 つだけの あわ（列で ない）、あいだは gap_s 秒 いじょう（列の 2 つは 1 つに 数える）、
##    せまい ところ・とびらから 12 m いじょう。だんの "bubbles" は 1 つだけの あわの かず
##  4 つぶの ところを とおる 船は、どの じゃまものの ぶつかる きょりからも BEAD_CLEAR m いじょう 外（ずっと のった 船が とおる とき）。
##    ひもの あいだ（つぶの 無い ところ）の 道も じゃまものから LINE_CLEAR m いじょう 外
##  5 だんが つかう しんぞうの ところでは −1.0 m より ひだりに つぶを おかない
##  6 大きい つぶ 3 つ：せまい ところ 2 つ（ひもの レーンの となり：1 つめは ひだり、2 つめは みぎ）と、とびらの 10 m 手前の
##    まんなか。2 だんめ から、1 つめ・2 つめの 大きい つぶの レーンの 14 m（12〜16 m）先に 1 つだけの あわ（もどらせる）
##  7 どの レーンも それだけでは あつまらない：なにも しない・← だけ・→ だけの 船が とどく つぶは LAZY_SHARE まで
##  8 STRETCH_MAX 秒ごとに つぶ（ひも）と、うごく わけ（レーンを かえる・じゃまもの・せまい ところ）が ある
##  9 あわの 列（"row"。だんの "rows" は 列の かず）：となりあう レーン 2 つを ふさぐ。あいた レーンを ひもが とおり、列の 前後
##    6 m に その レーンの つぶが ある。あいた レーンは、ひもが ROW_IN_LANE 秒 いじょう いた レーンか、となりの レーンから
##    ROW_LEAD 秒 いじょうの ひもが つれて くる レーン（とおい レーンへは つれて いかない）。あいた レーンの 船の まんなかが
##    うごける はば（あわの ぶつかる きょり 〜 はばの はし）は ROW_FREE m いじょう。だんが つかう しんぞうの ところには おかない。
##    （列の あわが カメラから かくれない ことは、走らせる しらべ smoke.gd の _check_eso_rows が 見る）
const COURSE_BEADS_MIN := 36
const COURSE_BEADS_MAX := 54       # 2 だんめの コースは 53 こ（列 3 つへ つれて いく まっすぐな ひもの ぶん 前より 6 こ 多い）
const SIDE_SPEED_MAX := 2.25   # ひもの よこの はやさ（m/s）まで：とれる きょり 1.8 m ÷ 0.8 秒
const BEAD_CLEAR := 0.8        # つぶの ところの 船と じゃまものの ぶつかる きょりの あいだ（m）
const LINE_CLEAR := 0.7        # ひもの あいだを すすむ 船の 道と じゃまものの ぶつかる きょりの あいだ（m。となりの レーンの いちばん 大きい かたまりで 0.78）
const RIDE_FROM := 4.3         # 船が なみに のる ところ（道の m。ごっくんの あと）
const LAZY_SHARE := 0.55
const LAZY_SIDE := 3.3         # ← → を おしつづけた 船の よこ（m。RIDE_HALF の 少し 外で とまる）
const PATH_M := 427.9          # しょくどうの 道の 長さ（m。テストが 本物と くらべる）
const ROW_IN_LANE := 1.0       # 列の あいた レーンに ひもが いた 秒（いじょう）
const ROW_LEAD := 1.5          # となりの レーンから つれて くる ひもの 秒（いじょう）
## 列の あいた レーンで 船の まんなかが うごける はば（m）。設計の 2.4 m は はば ±4.2 m の ときの 数：はばを ±3.2 m に した
## （設計 4 章）ので、いちばん 広くて RIDE_HALF −（あわの 当たり 0.9 ＋ 船 0.7）＝ 1.6 m。当たりを 大きく すると 落ちる
const ROW_FREE := 1.6
const DARE_BEHIND := [12.0, 16.0]   # 大きい つぶの 先の あわ（m。設計は 14 m ＝ 0.7 秒）

static func course_problems(stage: Dictionary, row: Dictionary, total := PATH_M) -> Array[String]:
	var out: Array[String] = []
	var course := course_of(stage, row)
	if course.is_empty():
		out.append("コースが ない（だんの \"course\"）")
		return out
	var spd := float(row.get("speed", 20.0))
	var beads := course_beads(stage, row, total)
	var narrows: Array[float] = []
	for f in stage.get("narrows", []):
		narrows.append(float(f) * total)
	var door := float(stage.get("door_at", 1.0)) * total
	# ---- 1・2 ひも
	var strings: Array[Dictionary] = []
	for e in course:
		var d: Dictionary = e
		if d.has("beads"):
			strings.append({"m": course_m(d, total), "lanes": d["beads"]})
	var n_beads := 0
	for i in strings.size():
		var lanes: Array = strings[i]["lanes"]
		var m0 := float(strings[i]["m"])
		var name := "ひも %d（%.0f m）" % [i + 1, m0]
		n_beads += lanes.size()
		if lanes.size() < 5 or lanes.size() > 7:
			out.append("%s：つぶが %d こ（5〜7 こ）" % [name, lanes.size()])
		var last := float(lanes[-1])
		if absf(last - roundf(last)) > 0.001 or absf(last) > 1.0:
			out.append("%s：レーンで おわらない（%.2f）" % [name, last])
		var lo := INF
		var hi := -INF
		for k in lanes.size():
			lo = minf(lo, float(lanes[k]))
			hi = maxf(hi, float(lanes[k]))
			if k > 0:
				var v := absf(float(lanes[k]) - float(lanes[k - 1])) * LANE_W / (BEAD_GAP / spd)
				if v > SIDE_SPEED_MAX + 0.001:
					out.append("%s：よこの はやさが %.2f m/s（%.2f まで。つぶ %d → %d）" % [name, v, SIDE_SPEED_MAX, k, k + 1])
		if hi - lo > 1.001:
			out.append("%s：1 本で レーンを 2 つ かえる（%.2f 〜 %.2f）" % [name, lo, hi])
		if i == 0:
			if absf(float(lanes[0])) > 0.001:
				out.append("%s：はじめの ひもが まんなかの レーンで はじまらない（%.2f）" % [name, float(lanes[0])])
			if m0 > RIDE_FROM + 1.5 * spd + 0.001:
				out.append("%s：はじめの つぶが のって %.2f 秒 あと（1.5 秒 いない）" % [name, (m0 - RIDE_FROM) / spd])
			var turn := 0.0
			for k in lanes.size():
				if absf(float(lanes[k])) > 0.001:
					turn = float(lanes[k])
					break
			if turn <= 0.0:
				out.append("%s：はじめの ひもが みぎへ まがらない" % name)
		else:
			var prev: Dictionary = strings[i - 1]
			var pl: Array = prev["lanes"]
			if absf(float(lanes[0]) - float(pl[-1])) > 0.001:
				out.append("%s：前の ひもの おわった レーン（%.2f）から はじまらない（%.2f）" % [name, float(pl[-1]), float(lanes[0])])
			var rest := m0 - (float(prev["m"]) + BEAD_GAP * float(pl.size() - 1))
			if rest < 9.0 - 0.001 or rest > 17.0 + 0.001:
				out.append("%s：前の ひもとの あいだが %.1f m（9〜17 m）" % [name, rest])
	if n_beads < COURSE_BEADS_MIN or n_beads > COURSE_BEADS_MAX:
		out.append("つぶが ぜんぶで %d こ（%d〜%d こ）" % [n_beads, COURSE_BEADS_MIN, COURSE_BEADS_MAX])
	# ---- 3 じゃまもの
	var obs := plan(stage, row, total)
	var two_passed := INF
	if strings.size() >= 2:
		two_passed = float(strings[1]["m"]) + BEAD_GAP * float((strings[1]["lanes"] as Array).size() - 1)
	var n_bub := 0
	var rows: Array[Dictionary] = []
	for e in course:
		if (e as Dictionary).has("bubble") and not bool((e as Dictionary).get("no_lumps", false)):
			n_bub += 1
		if (e as Dictionary).has("row"):
			rows.append({"m": course_m(e, total), "lanes": (e as Dictionary)["row"]})
	if row.has("bubbles") and int(row["bubbles"]) != n_bub:
		out.append("だんの bubbles が %d、コースの あわは %d こ" % [int(row["bubbles"]), n_bub])
	if int(row.get("rows", 0)) != rows.size():
		out.append("だんの rows が %d、コースの あわの 列は %d こ" % [int(row.get("rows", 0)), rows.size()])
	var big_list: Array[Dictionary] = []
	for bd in beads:
		if bd["big"]:
			big_list.append(bd)
	var sway := float(row.get("sway", 0.0))
	var first_bead := INF
	var last_bead := -INF
	for bd in beads:
		if not bd["big"]:
			first_bead = minf(first_bead, float(bd["m"]))
			last_bead = maxf(last_bead, float(bd["m"]))
	for k in obs.size():
		var o: Dictionary = obs[k]
		var name := "%s（%.0f m）" % ["あわ" if o["kind"] == "bubble" else "かたまり", float(o["meet"])]
		var lane := float(o["side"]) / LANE_W
		if absf(lane - roundf(lane)) > 0.01 or absf(lane) > 1.01:
			out.append("%s：レーンの まんなかに ない（よこ %.1f m）" % [name, float(o["side"])])
		# 大きい つぶの 先の あわ（その レーンの 12〜16 m 先の 1 つだけの あわ）は ひも 2 本の 前でも よい：ひもを たどる 船からは
		# レーン 1 つ はなれて いて、大きい つぶを とりに 出た 船だけが であう（もどらせる）
		var dare := false
		if o["kind"] == "bubble" and not o.has("row"):
			for bg in big_list:
				var behind := float(o["meet"]) - float(bg["m"])
				if absf(float(o["side"]) - float(bg["side"])) < 0.01 and behind >= float(DARE_BEHIND[0]) and behind <= float(DARE_BEHIND[1]):
					dare = true
		if float(o["meet"]) < two_passed and not dare:
			out.append("%s：ひも 2 本が すぎる 前（%.0f m より 前）に ある" % [name, two_passed])
		if k == 0 and absf(float(o["side"]) - string_side_at(beads, float(o["meet"]))) < LANE_W - 0.01:
			out.append("%s：はじめの じゃまものが ひもの レーンの 中（よこ %.1f m、ひもは %.1f m）" % [name, float(o["side"]), string_side_at(beads, float(o["meet"]))])
		if k == 0 and o.has("row"):
			out.append("%s：はじめの じゃまものが あわの 列（はじめは 1 つだけの あわ）" % name)
		var same_row: bool = k > 0 and o.has("row") and obs[k - 1].has("row") and int(o["row"]) == int(obs[k - 1]["row"])
		if k > 0 and not same_row and (float(o["meet"]) - float(obs[k - 1]["meet"])) / spd < float(row.get("gap_s", 1.5)) - 0.01:
			out.append("%s：前の じゃまものとの あいだが %.2f 秒（%.1f 秒 いじょう）" % [name, (float(o["meet"]) - float(obs[k - 1]["meet"])) / spd, float(row.get("gap_s", 1.5))])
		var gates: Array[float] = narrows.duplicate()
		gates.append(door)
		for g in gates:
			if absf(float(o["meet"]) - g) < 12.0:
				out.append("%s：せまい ところ（%.0f m）に 近い（12 m いじょう）" % [name, g])
		# ---- 4 つぶの ところの 船との きょり（ずっと のった 船が つぶを とおる とき。かたまりは ゆっくり くだって いる）
		var bump := (0.85 if o["kind"] == "lump" else 0.9) * float(o["r"]) + SHIP_R
		for bd in beads:
			if bd["big"]:
				continue
			var om := float(o["meet"]) - float(o["v"]) * (float(o["meet"]) - float(bd["m"])) / spd
			var dx := maxf(absf(float(bd["side"]) - float(o["side"])) - (sway if o["kind"] == "bubble" and not o.has("row") else 0.0), 0.0)
			var dist := Vector2(float(bd["m"]) - om, dx).length()
			if dist < bump + BEAD_CLEAR - 0.001:
				out.append("%s：つぶ（%.0f m、よこ %.1f m）の ところの 船との あいだが %.2f m（ぶつかる きょり %.2f ＋ %.1f m いじょう）" % [name, float(bd["m"]), float(bd["side"]), dist, bump, BEAD_CLEAR])
		# ひもの あいだ（つぶの 無い 9〜17 m）も ひもを たどる 船の 道：そこに じゃまものを おかない（よける ひまが ない）
		if first_bead < INF and float(o["meet"]) > first_bead and float(o["meet"]) < last_bead:
			var off := absf(float(o["side"]) - string_side_at(beads, float(o["meet"]))) - (sway if o["kind"] == "bubble" and not o.has("row") else 0.0)
			if off < bump + LINE_CLEAR - 0.001:
				out.append("%s：ひもを たどる 船の 道の 上（道から よこ %.2f m。ぶつかる きょり %.2f ＋ %.1f m いじょう）" % [name, off, bump, LINE_CLEAR])
	# ---- 5 しんぞうの ところ
	var hz: Dictionary = stage.get("heart_zones", {})
	for key in row.get("heart", []):
		if not hz.has(key):
			continue
		for bd in beads:
			if float(bd["m"]) >= float(hz[key][0]) * total and float(bd["m"]) <= float(hz[key][1]) * total and float(bd["side"]) < -1.0 - 0.001:
				out.append("しんぞうの ところ（%s）の つぶ（%.0f m）が よこ %.1f m（−1.0 m より ひだりに おかない）" % [key, float(bd["m"]), float(bd["side"])])
	# ---- 6 大きい つぶ
	var bigs: Array[Dictionary] = []
	for bd in beads:
		if bd["big"]:
			bigs.append(bd)
	if bigs.size() != 3 or narrows.size() != 2:
		out.append("大きい つぶが %d こ（せまい ところ 2 つと とびらの 前の 3 こ）" % bigs.size())
	else:
		for i in 2:
			var bg: Dictionary = bigs[i]
			var name := "大きい つぶ %d（%.0f m）" % [i + 1, float(bg["m"])]
			if absf(float(bg["m"]) - narrows[i]) > 4.0:
				out.append("%s：せまい ところ（%.0f m）に ない" % [name, narrows[i]])
			var lane := float(bg["side"]) / LANE_W
			if absf(lane - roundf(lane)) > 0.01:
				out.append("%s：レーンの まんなかに ない" % name)
			var d := float(bg["side"]) - string_side_at(beads, float(bg["m"]))
			var want := -1.0 if i == 0 else 1.0
			if d * want < 2.4 or d * want > 3.7:
				out.append("%s：ひもの レーンの %s となりに ない（ひもから %.1f m。2.4〜3.7 m）" % [name, "ひだり" if i == 0 else "みぎ", d])
		if int(stage.get("step", row.get("step", 0))) >= 2 or bool(row.get("rim", false)):
			for i in 2:
				var bgi: Dictionary = bigs[i]
				var found := false
				for o in obs:
					var behind := float(o["meet"]) - float(bgi["m"])
					if o["kind"] == "bubble" and not o.has("row") and absf(float(o["side"]) - float(bgi["side"])) < 0.01 and behind >= float(DARE_BEHIND[0]) and behind <= float(DARE_BEHIND[1]):
						found = true
				if not found:
					out.append("大きい つぶ %d（%.0f m）の レーンの %.0f〜%.0f m 先に あわが ない（2 だんめ から）" % [i + 1, float(bgi["m"]), float(DARE_BEHIND[0]), float(DARE_BEHIND[1])])
		var b3: Dictionary = bigs[2]
		if absf(float(b3["side"])) > 0.01 or door - float(b3["m"]) < 8.0 or door - float(b3["m"]) > 12.0:
			out.append("大きい つぶ 3（%.0f m）：とびら（%.0f m）の 8〜12 m 手前の まんなかに ない" % [float(b3["m"]), door])
	# ---- 9 あわの 列
	var row_bump := 0.9 * BUBBLE_R + SHIP_R
	for rw in rows:
		var m := float(rw["m"])
		var name := "あわの 列（%.0f m）" % m
		var ln: Array = (rw["lanes"] as Array).duplicate()
		ln.sort()
		if ln.size() != 2 or absf(float(ln[1]) - float(ln[0]) - 1.0) > 0.01 or absf(float(ln[0]) - roundf(float(ln[0]))) > 0.01 or absf(float(ln[0]) + 0.5) > 0.51:
			out.append("%s：となりあう レーン 2 つを ふさいで いない（%s）" % [name, str(rw["lanes"])])
			continue
		var gs := (1.0 if float(ln[0]) < -0.5 else -1.0) * LANE_W
		var line := string_side_at(beads, m)
		if absf(line - gs) > 0.01:
			out.append("%s：ひもが あいた レーン（よこ %.1f m）を とおらない（ひもは %.1f m）" % [name, gs, line])
		var near := false
		for bd in beads:
			if not bd["big"] and absf(float(bd["m"]) - m) <= BEAD_GAP + 0.001 and absf(float(bd["side"]) - gs) < 0.01:
				near = true
		if not near:
			out.append("%s：あいた レーンに つぶが ない（列の 前後 %.0f m）" % [name, BEAD_GAP])
		# あいた レーンへの つれて きかた：ひもが ROW_IN_LANE 秒 いじょう その レーンに いたか、となりの レーンから ROW_LEAD 秒
		# いじょうの ひも（つぶが つづく）が つれて くる。とおい レーン（2 つ となり）からは つれて こない
		var in_lane := absf(string_side_at(beads, m - ROW_IN_LANE * spd) - gs) < 0.01
		if not in_lane:
			var lead_from := m
			for st in strings:
				var m0s := float(st["m"])
				var m1s := m0s + BEAD_GAP * float((st["lanes"] as Array).size() - 1)
				if m >= m0s - 0.001 and m <= m1s + BEAD_GAP + 0.001:
					lead_from = m0s
			var far := absf(string_side_at(beads, m - ROW_LEAD * spd) - gs) > LANE_W + 0.01
			if (m - lead_from) / spd < ROW_LEAD - 0.001 or far:
				out.append("%s：あいた レーンへ つれて くる ひもが みじかい（その レーンに %.1f 秒 いたか、となりから %.1f 秒の ひも。いまは %.2f 秒%s）" % [
					name, ROW_IN_LANE, ROW_LEAD, (m - lead_from) / spd, "・とおい レーンから" if far else ""])
		var free := RIDE_HALF - row_bump
		if free < ROW_FREE - 0.001 or LANE_W - row_bump < BEAD_CLEAR - 0.001:
			out.append("%s：あいた レーンの 船が うごける はばが %.1f m（%.1f m いじょう。レーンの まんなかから あわの ぶつかる きょりまで %.1f m）" % [name, free, ROW_FREE, LANE_W - row_bump])
		for key in row.get("heart", []):
			if hz.has(key) and m >= float(hz[key][0]) * total - 3.0 and m <= float(hz[key][1]) * total + 3.0:
				out.append("%s：しんぞうの ところ（%s）の 中に ある" % [name, key])
	# ---- 7 どの レーンも それだけでは あつまらない
	for sd in [0.0, -LAZY_SIDE, LAZY_SIDE]:
		var got := 0
		for bd in beads:
			if not bd["big"] and absf(float(bd["side"]) - sd) <= BeadsScript.REACH:
				got += 1
		if n_beads > 0 and float(got) / float(n_beads) > LAZY_SHARE + 0.001:
			out.append("よこ %.1f m に いる だけで つぶの %d／%d が とれる（%d %% まで）" % [sd, got, n_beads, int(LAZY_SHARE * 100.0)])
	# ---- 8 STRETCH_MAX 秒ごとに つぶと うごく わけ
	var bead_at: Array[float] = [RIDE_FROM]
	var steer_at: Array[float] = [RIDE_FROM]
	for bd in beads:
		bead_at.append(float(bd["m"]))
	for st in strings:
		var lanes: Array = st["lanes"]
		for k in range(1, lanes.size()):
			if absf(float(lanes[k]) - float(lanes[k - 1])) > 0.001:
				steer_at.append(float(st["m"]) + BEAD_GAP * float(k))
	for o in obs:
		steer_at.append(float(o["meet"]))
	for g in narrows:
		steer_at.append(g)
	bead_at.append(door)
	steer_at.append(door)
	for pair in [[bead_at, "つぶ"], [steer_at, "うごく わけ（レーンを かえる・じゃまもの・せまい ところ）"]]:
		var pts: Array[float] = pair[0]
		pts.sort()
		for i in range(1, pts.size()):
			if (pts[i] - pts[i - 1]) / spd > STRETCH_MAX + 0.001:
				out.append("%.0f〜%.0f m（%.1f 秒）に %s が ない（%.1f 秒まで）" % [pts[i - 1], pts[i], (pts[i] - pts[i - 1]) / spd, pair[1], STRETCH_MAX])
	return out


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
			b.sway = 0.0 if o.has("row") else sway   # 列の あわは ゆれない（すきまが せまく ならない）
			b.row_gap = float(o.get("gap", NAN))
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
		if lp.carried:
			# はこばれる かたまりは つかまった ところで ちぢんで 消える（lump.gd の CARRY_GONE）。ここでは 数だけ つづける：
			# 置きなおさない（なみの わの 前 ＝ 船の よこ〜カメラと 船の あいだ へ うつすと、船と とびらを かくした）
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
		if b.popped:
			# われた あわ：すっと 消える（もう ぶつからない・自動操縦も 見ない）
			b.fade = maxf(b.fade - delta / AirBubble.POP_SEC, 0.0)
			continue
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


## ついた しゅんかん：のこった かたまりを ぜんぶ 見えなく する（ついた 絵に すけた かたまりを のこさない）。Level.finish() が よぶ
func hide_lumps() -> void:
	for lp in lumps:
		if is_instance_valid(lp):
			lp.visible = false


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
	if o is AirBubble and (o as AirBubble).popped:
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
		# あわの 列では あいた レーンの ほうへ すべる（となりの あわの ほうへ すべると、しずくを 2 つ つかう）
		if o is AirBubble and not is_nan((o as AirBubble).row_gap) and absf((o as AirBubble).row_gap - ship_side) > 0.05:
			away = signf((o as AirBubble).row_gap - ship_side)
		_use_saliva(away, o)
		return
	_off = OFF_TIME
	_lose_wave(pp)
	bumps += 1
	o.set("spent", 0.6)
	_spill(pp)
	if o is FoodLump:
		# かたまりは ぷるんと よこへ ずれる（同じ ものに なんども ぶつからない）
		var lp := o as FoodLump
		lp.side = clampf(lp.side - away * 2.4, -LUMP_SIDE_MAX, LUMP_SIDE_MAX)
		if absf(lp.side - ship_side) < 1.5:
			lp.side = clampf(ship_side + away * 2.6, -LUMP_SIDE_MAX, LUMP_SIDE_MAX)
	elif o is AirBubble:
		# あわは われる（つぎの なみで また ぶつからない。前は よこへ 2.6 m ずらして いて、となりの レーン ＝ つぶの ひもの 上に
		# 入った）。列の あわは 2 つ とも われる（はじかれた 船が となりの あわに もう 1 回 ぶつかって 2 回 こぼさない）
		pop_bubble(o as AirBubble)
	(player as Player).bump(o.global_position, 7.0, BUMP_SLOW)
	if o is FoodLump:
		Sfx.play("lump_bump")
	else:
		Sfx.play("bubble_bump")


## あわが われる：AirBubble.POP_SEC 秒で 消えて、もう ぶつからない（自動操縦も 見ない）。列の あわは 2 つ とも
func pop_bubble(ab: AirBubble) -> void:
	for b in bubbles:
		var same_row: bool = not is_nan(ab.row_gap) and not is_nan(b.row_gap) and absf(b.prog - ab.prog) < 0.01
		if b == ab or same_row:
			b.popped = true
			b.gone = true
			b.wobble()
			pops += 1


## ぶつかって つぶを こぼす（だえきが 無い とき だけ よぶ）：spill_n 点（もう とった バリアの しるしより 下へは へらない）。
## こぼれた つぶは 船から よこへ とびだして 消え（RideBeads.spill）、よみだしの かずが ふるえる
func _spill(pp: float) -> void:
	if beads == null or spill_n <= 0:
		return
	var keep := marks[barriers - 1] if barriers > 0 and barriers <= marks.size() else 0
	var lose := mini(spill_n, points - keep)
	if lose <= 0:
		return
	points -= lose
	spills += 1
	spilled += lose
	_count_shake = 1.0
	Sfx.play("bead_spill")
	if level.player != null:
		beads.spill(level.player, _right_at(pp), lose, 0.0)


## だえきで つるん：よこへ やく 1.5 m すべって なみに のった まま（おちない・なくす 時間 なし・つぶも こぼさない）。
## つぶの 無い コースでは、ぶつかった ことには かわりないので つぎの せまい ところは 光らない（_clean ＝ false）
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
## （おちない・なくす 時間 なし。だえきは つかわない）。あわは われ、だえきを もって いなければ つぶを こぼす（もって いれば
## こぼさない：だえきが ある あいだは なにも なくさない）
func _soft_bump(away: float, o: Node3D, _ship_side: float) -> void:
	bumps += 1
	soft_bumps += 1
	_clean = false
	_slide_t = SLIDE_TIME
	_slide_dir = away
	_pulse = 1.0
	o.set("spent", 1.0)
	if saliva <= 0:
		_spill(float(o.get("prog")))
	if o is AirBubble:
		pop_bubble(o as AirBubble)
	elif o.has_method("wobble"):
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
	# はじめて おちた ときに 言う（ほかの 文が 出て いたら つぎに おちた とき）。つぶの ある コースでは 言わない：左上の
	# 「なみを まってね」と こぼれる つぶが 言う（同じ ことを ふきだしと 2 か所で 言わない。2 つめの なみは 0.8 秒で 来る）
	if beads == null and not _fall_said and not Game.hud_busy():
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


## なみが 船を はこぶ 向き：道の その ところの 線分の 向き（平ら）。_side_of・_right_at・つぶの 置き場と 同じ わく
func carry_frame(prog: float) -> Vector3:
	var dd: Vector3 = level.path.sample(clampf(prog, 0.0, level.path.total))["direction"]
	return Vector3(dd.x, 0.0, dd.z).normalized()


func _right_at(prog: float) -> Vector3:
	var dd: Vector3 = level.path.sample(clampf(prog, 0.0, level.path.total))["direction"]
	return Vector3(dd.x, 0.0, dd.z).normalized().cross(Vector3.UP)


func _set_flap(deg: float) -> void:
	_flap.transform.basis = _flap_basis * Basis(Vector3.RIGHT, deg_to_rad(deg))


# ---------------------------------------------------------------- 自動操縦（テスト）
## 先 look m の じゃまもの・しんぞうの かべ・とびらを よける よこの 位置（m）
func pilot_side(pp: float, cur: float, look := 45.0) -> float:
	if not _course_beads.is_empty():
		return _pilot_string_side(pp, cur)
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


## つぶの ある だんの 自動操縦：ひもを たどる（PILOT_LEAD 秒 先の ひもの よこ）。大きい つぶの 手前では ひもと 大きい つぶの
## あいだへ よる（どちらも とどく ところ。とどかない ほど はなれて いれば 大きい つぶを とる）。じゃまものが その 道に あれば
## いちばん 近い あいた レーンへ（コースは ひもの 道が あいて いる ように 書いて あるので、ふつうは はたらかない）
const PILOT_LEAD := 0.22
const PILOT_BIG_FROM := 0.7    # 大きい つぶの この 秒 手前から よる
const PILOT_BIG_KEEP := 1.3    # 大きい つぶから この m まで よる（とれる きょり 1.8 m の 内がわ）
const PILOT_SEE := 0.6         # じゃまものを 見る 先（秒。大きい つぶの 16 m 先の あわは、大きい つぶを とって から よける）
func _pilot_string_side(pp: float, cur: float) -> float:
	var m := pp + speed * PILOT_LEAD
	var want := string_side_at(_course_beads, m)
	for bd in _course_beads:
		if not bd["big"] or pp > float(bd["m"]) + 0.5 or m < float(bd["m"]) - speed * PILOT_BIG_FROM:
			continue
		var line := string_side_at(_course_beads, float(bd["m"]))
		var d := float(bd["side"]) - line
		if absf(d) <= PILOT_BIG_KEEP:
			want = line
		else:
			want = float(bd["side"]) - signf(d) * PILOT_BIG_KEEP
		break
	var cp := float(_cardia.get("prog", INF))
	if cp != INF and pp > cp - 40.0:
		want = clampf(want, -(door_half - 0.8), door_half - 0.8)
	# じゃまもの：1 秒 先までに ならぶ ものの ぶつかる きょり ＋ 0.3 m の 中なら、近い がわへ 出る
	for o in lumps + bubbles:
		if bool(o.get("gone")) or bool(o.get("carried")) or bool(o.get("ghost")):
			continue
		var op: float = o.prog
		if op < pp - 1.5 or op > pp + speed * PILOT_SEE:
			continue
		var os: float = o.side
		var keep: float = o.radius * float(o.scale.x) + SHIP_R + 0.45
		if o is AirBubble:
			keep += (o as AirBubble).sway
			os = (o as AirBubble).base_side
		if absf(want - os) < keep:
			var a := os - keep
			var b := os + keep
			var lo := -RIDE_HALF
			for z in heart_zones:
				if pp + speed > z.x and pp < z.y:
					lo = heart_edge + 1.2
			var a_ok := a >= lo
			var b_ok := b <= RIDE_HALF
			if a_ok and b_ok:
				want = a if absf(a - cur) < absf(b - cur) else b
			elif a_ok or b_ok:
				want = a if a_ok else b
			else:
				want = a if lo - a < b - RIDE_HALF else b   # どちらも はみ出す：はみ出しの 小さい ほう
	return want


# ---------------------------------------------------------------- おわり
## クリアの ひとこと：場面の ひとこと（clear_say）＋ とった バリアの かず「ねんえきの バリア 2まい！」。1 まいも ない ときは
## 「つぶを もっと あつめると バリアに なるよ。」（しからない：つぶが 何に なるかを 言う）。
## バリアの 文は 行を かえて 出す（「\n」。hud.gd の _fit_msg が その 行で 折る）：あいだを 空白に すると、キーの はば（860）で
## 「…ついた！ ねんえきの バリア／1まい！」と、かずだけが 2 行めに のこった（ついた 絵に 3.6 秒 出る 文）。バリアの 無い
## ときの 文は 長く、行を かえると タッチの はば（720）で 3 行に なるので 空白の まま（「…つぶを もっと／あつめると バリアに なるよ。」）。
## つぶの 無い コース（テスト）は 前の まま：きれいに とおれた せまい ところの かず
func clear_text(base: String) -> String:
	if beads != null:
		return ("%s\n%s" % [base, BARRIER_SAY % barriers]) if barriers > 0 else ("%s %s" % [base, NO_BARRIER_SAY])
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


## 場面の けっか（A5）：kind "wave"、tier ＝ とった バリア ＋ 1（2 まい ＝ 3・1 まい ＝ 2・なし ＝ 1）、value ＝ 点。
## バリアの かずは どこでも tier − 1（SaveData.record_pass は kind・tier・value だけ のこす）。
## つぶの 無い コース（テストの "rung": {}）は 前の まま：value ＝ 光った ゲート、tier 3 ＝ 3 つ・2 ＝ 1〜2・1 ＝ 0
func result() -> Dictionary:
	if beads != null:
		return {"kind": "wave", "tier": clampi(barriers, 0, 2) + 1, "value": points, "falls": falls}
	var n := gates_lit()
	return {"kind": "wave", "tier": 3 if n >= 3 else (2 if n >= 1 else 1), "value": n, "falls": falls}


# ---------------------------------------------------------------- 点・バリア
## つぶを とった：ふつうの つぶは ＋PT_BEAD と 小さい 音（よく 鳴るので みじかい）。大きい つぶは _big_taken。
## かずは _update_readout が よみだしに 出して はずませる
func _on_bead_taken(it: Dictionary) -> void:
	if it["big"]:
		_big_taken(it)
	else:
		points += PT_BEAD
		Sfx.play("bead_pick")
	_check_marks()


## ひも 1 本を ぜんぶ とった：＋PT_STRING。船の 上へ 緑の 光の すじが おうぎに ひらき（ride_beads.gd の burst）、船が ふくらむ
func _on_string_done(_index: int) -> void:
	points += PT_STRING
	string_bonus += 1
	Sfx.play("bead_bonus")
	var player: Player = level.player
	if player != null:
		beads.burst(player, _right_at(level.path.progress_at(player.global_position)))
		_ship_pulse = 1.0
	_check_marks()


## 大きい つぶを とった：＋PT_BIG。その ところの ゲート（せまい ところ 2 つ・とびら）が 光った ことに なり、みどりの 光の 帯が
## 前へ はしる（前は「きれいに とおった せまい ところ」の できごと。gates_lit() ＝ とった 大きい つぶの かず）
func _big_taken(it: Dictionary) -> void:
	points += PT_BIG
	var i := int(it.get("idx", -1))
	if i >= 0 and i < gates.size():
		gates[i]["lit"] = true
	_flash_from = float(it["m"])
	_flash = 1.0
	Sfx.play("gate_lit")
	if level.player != null:
		beads.burst(level.player, _right_at(float(it["m"])), true)


## 点が しるしを こえた：バリア 1 まい
func _check_marks() -> void:
	while barriers < marks.size() and points >= marks[barriers]:
		barriers += 1
		_barrier_won()


## バリアを とった：船の まわりに 細い わが 光と いっしょに 出て、よみだしの しるしが ともって はずみ、船の 上に ふだ、音
func _barrier_won() -> void:
	Sfx.play("barrier_up")
	if barriers - 1 < _mark_bounce.size():
		_mark_bounce[barriers - 1] = 1.0
	_pulse = 1.0
	_add_ring()
	_show_placard()


## 船の まわりの バリアの わ（船の 子 "BarrierRings"。バリア 1 まいに 細い わ 1 本）。形と うごきは src/player/ship_barrier.gd：
## 同じ わが つぎの 場面（い（胃））へ ついて いく。玉で つつまない：うしろの カメラから 船が 見えなく なる
func _add_ring() -> void:
	var sb := ShipBarrier.of(level.player)
	if sb != null:
		sb.add_ring()


## 船の まわりの わの かず（テスト）
func ring_count() -> int:
	var sb := ShipBarrier.of(level.player if level != null else null, false)
	return sb.count() if sb != null else 0


func _update_rings_fx(delta: float) -> void:
	var player: Player = level.player if level != null else null
	if player != null and player.model != null and (_ship_pulse > 0.0 or player.model.scale != Vector3.ONE):
		_ship_pulse = maxf(_ship_pulse - delta / SHIP_PULSE_SEC, 0.0)
		player.model.scale = Vector3.ONE * (1.0 + SHIP_PULSE * sin(_ship_pulse * PI))


## 船の 上の ふだ「バリア Nまい！」（HUD の 子 "RidePlacard"。ピコの ふきだしでは ない：ふきだしが ふさがって いても 出る）
func _show_placard() -> void:
	if Game.hud == null or not is_instance_valid(Game.hud):
		return
	if _placard == null or not is_instance_valid(_placard):
		_placard = PanelContainer.new()
		_placard.name = "RidePlacard"
		_placard.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_placard.add_theme_stylebox_override("panel", T.rounded(Color(1, 1, 1, 0.95), 16, 3, BeadsScript.LINE))
		_placard_label = T.label("", PLACARD_FONT, T.INK, HORIZONTAL_ALIGNMENT_CENTER)
		_placard_label.name = "Text"
		_placard_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_placard.add_child(_placard_label)
		Game.hud.add_child(_placard)
	_placard_label.text = PLACARD_TEXT % barriers
	_placard_t = PLACARD_SEC
	placards += 1
	_placard.visible = true
	_placard.modulate.a = 0.0
	_placard.reset_size()
	_place_placard()


## ふだの 置き場：船の すぐ 上（船の 四角 hud.ship_rect() の 上 PLACARD_GAP px）。ほかの HUD の 部品（ふきだし・題・よみだし…）に
## かかる ときは 船の よこ。どこも あいて いなければ その コマは 見せない（わ・しるし・音が つたえる）
func _place_placard() -> void:
	if _placard == null or not is_instance_valid(_placard) or not _placard.visible:
		return
	var hud = Game.hud
	if hud == null or not is_instance_valid(hud):
		return
	var ship: Rect2 = hud.ship_rect()
	var s := _placard.size.max(_placard.get_combined_minimum_size())
	var view: Vector2 = hud.get_viewport().get_visible_rect().size
	var shown := false
	# 置く あいだは ふくらみを もどす（ふくらんだ まま global_position を 書くと 左上の かどが とまり、下へ ふくらんで 船に かかった）
	_placard.scale = Vector2.ONE
	if ship.has_area():
		var block: Array[Rect2] = []
		var hr: Dictionary = hud.hud_rects()
		for k in hr:
			if k != "placard" and not String(k).begins_with("sparkle"):
				block.append(hr[k])
		var cx := ship.get_center().x - s.x * 0.5
		var top := ship.position.y - PLACARD_GAP - s.y
		var mid := ship.get_center().y - s.y * 0.5
		for p in [Vector2(cx, top), Vector2(ship.position.x - s.x * 0.7, top), Vector2(ship.end.x - s.x * 0.3, top),
				Vector2(ship.end.x + PLACARD_GAP, mid), Vector2(ship.position.x - PLACARD_GAP - s.x, mid)]:
			var q := Vector2(roundf(clampf(p.x, 8.0, view.x - 8.0 - s.x)), roundf(p.y))
			# 出る ときの ふくらみ（PLACARD_POP 倍。下の ふちを 中心に 上と よこへ）も 入れた 四角で あきを 見る
			var grow := PLACARD_POP - 1.0
			var r := Rect2(q.x - s.x * grow * 0.5, q.y - s.y * grow, s.x * PLACARD_POP, s.y * PLACARD_POP)
			if r.position.y < 8.0 or r.end.y > view.y - 8.0 or r.intersects(ship):
				continue
			var free := true
			for b in block:
				if r.intersects(b):
					free = false
					break
			if free:
				_placard.global_position = q
				shown = true
				break
	var t := PLACARD_SEC - _placard_t
	_placard.modulate.a = minf(clampf(t / 0.08, 0.0, 1.0), clampf(_placard_t / 0.15, 0.0, 1.0)) if shown else 0.0
	# ふくらむ 中心は 下の ふちの まんなか（船の ほうへは ふくらまない）
	_placard.pivot_offset = Vector2(s.x * 0.5, s.y)
	_placard.scale = Vector2.ONE * (1.0 + (PLACARD_POP - 1.0) * maxf(1.0 - t / 0.18, 0.0))


func _update_placard(delta: float) -> void:
	if _placard == null or not is_instance_valid(_placard) or not _placard.visible:
		return
	_placard_t -= delta
	# ついた：ふだは すぐ しまう（船の 上は「やったね！」の ところ）
	if _placard_t <= 0.0 or (level != null and level.finished):
		_placard.visible = false
		return
	_place_placard()


## いま 見えて いる ふだの 四角（無ければ 空。テスト）
func placard_rect() -> Rect2:
	if _placard == null or not is_instance_valid(_placard) or not _placard.visible or _placard.modulate.a < 0.05:
		return Rect2()
	return _placard.get_global_rect()


# ---------------------------------------------------------------- ついた ときの かぞえ
## ついた しゅんかんの「かぞえ」（HUD の 子 "RideTally"。題の すぐ 下の まんなか）：つぶの しるし・「とった 点 / ぜんぶ」・バリアの
## わの しるし 2 つ。かずは 0 から TALLY_COUNT_SEC 秒で のぼり（かずの はばは さいごの かずで とって おく：箱は うごかない）、
## のぼりきったら とった バリアの しるしが 1 つずつ ぽんと ともる（TALLY_RING_AT から TALLY_RING_GAP 秒おき。音 tally_ring）。
## とって いない しるしは 灰色の まま のこる（「あと 1 まい とれた」が 見える）。
## あそぶ 場面（2 話）でも とおりみち（3 話）でも 出る。題・ミッションの わく・「やったね！」・左上の よみだしに かからない：
## 四角は hud.hud_rects() の "tally"（「やったね！」の 札と ほしは これを よけて 置かれる：hud.gd の _place_party）。
## Level.finish() が、おいわい（hud.celebrate）より 先に よぶ
const TALLY_COUNT_SEC := 0.8
const TALLY_RING_AT := 1.0
const TALLY_RING_GAP := 0.4
const TALLY_FONT := 40
const TALLY_ICON := 48.0         # バリアの しるし（px）
const TALLY_BEAD := 40.0         # つぶの しるし（px）
const TALLY_GAP := 8.0           # 題の 札の 下から かぞえまで（px）
const TALLY_POP_SEC := 0.3       # かぞえが 出る・しるしが ともる ときの はずみ
var _tally: PanelContainer = null
var _tally_count: Label = null
var _tally_marks: Control = null
var _tally_t := -1.0                  # かぞえが 出て からの 秒（出て いなければ −1）
var tally_value := 0                  # いま かぞえに 出て いる かず（テスト）
var tally_lit := 0                    # ともった バリアの しるし（テスト）
var _tally_pop: Array[float] = [0.0, 0.0]
var _tally_home := Rect2()            # かぞえの 四角（ふくらむ 前。置いた ときに おぼえる：ふくらんで いる あいだの global_position は ずれる）


func show_tally() -> void:
	if beads == null or _tally != null or Game.hud == null or not is_instance_valid(Game.hud):
		return
	var hud: Control = Game.hud
	_tally = PanelContainer.new()
	_tally.name = "RideTally"
	_tally.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := T.rounded(Color(1, 1, 1, 0.95), 24, 4, BeadsScript.LINE)
	sb.content_margin_left = 20
	sb.content_margin_right = 18
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	_tally.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tally.add_child(hb)
	var icon := Control.new()
	icon.name = "Bead"
	icon.custom_minimum_size = Vector2(TALLY_BEAD, TALLY_ICON)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func(): draw_bead_icon(icon, icon.size * 0.5, TALLY_BEAD * 0.5))
	hb.add_child(icon)
	_tally_count = T.label(tally_text(points), TALLY_FONT, T.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_tally_count.name = "Count"
	_tally_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tally_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_tally_count)
	_tally_marks = Control.new()
	_tally_marks.name = "Barriers"
	_tally_marks.custom_minimum_size = Vector2(TALLY_ICON * marks.size() + 6.0 * maxi(marks.size() - 1, 0), TALLY_ICON)
	_tally_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tally_marks.draw.connect(_draw_tally_marks)
	hb.add_child(_tally_marks)
	hud.add_child(_tally)
	# はばは さいごの かず（いちばん はばの 広い 字）で きめて から、0 に もどす：のぼる あいだ 箱が うごかない
	_tally.reset_size()
	_tally_count.custom_minimum_size = Vector2(maxf(_tally_count.get_combined_minimum_size().x, _tally_count.size.x), 0.0)
	_tally_count.text = tally_text(0)
	_tally.reset_size()
	var view: Vector2 = hud.get_viewport().get_visible_rect().size
	var top: float = (hud.hud_rects()["title"] as Rect2).end.y + TALLY_GAP
	_tally.global_position = Vector2(roundf((view.x - _tally.size.x) * 0.5), roundf(top))
	_tally_home = Rect2(_tally.global_position, _tally.size)
	_tally.pivot_offset = _tally.size * 0.5
	_tally_t = 0.0
	tally_value = 0
	tally_lit = 0
	_update_tally(0.0)


## かぞえの 字：「とった 点 / ぜんぶ」
func tally_text(n: int) -> String:
	return "%d / %d" % [n, points_max]


## つぶの しるし（緑の まる・こい ふち・白い 光の てん。よみだし・かぞえ・みちの ちずで 同じ 形）
static func draw_bead_icon(c: CanvasItem, o: Vector2, r: float) -> void:
	c.draw_circle(o, r, BeadsScript.LINE)
	c.draw_circle(o, r * 0.85, BeadsScript.EDGE)
	c.draw_circle(o + Vector2(-r * 0.1, -r * 0.1), r * 0.58, BeadsScript.CORE)
	c.draw_circle(o + Vector2(-r * 0.33, -r * 0.4), r * 0.2, Color(1, 1, 1, 0.95))


## バリアの しるし（わの 形。とる まで 灰色、とったら 緑。よみだしの 棒・かぞえ・みちの ちずで 同じ 形）。o ＝ まんなか、r ＝ 半径
static func draw_barrier_icon(c: CanvasItem, o: Vector2, r: float, won: bool) -> void:
	c.draw_circle(o, r - 1.0, Color(1, 1, 1, 0.96))
	c.draw_arc(o, r - 1.0, 0.0, TAU, 40, BeadsScript.LINE if won else Color(0.5, 0.45, 0.5), 2.0, true)
	c.draw_arc(o, r * 0.56, 0.0, TAU, 40, BeadsScript.CORE if won else Color(0.74, 0.72, 0.75), r * 0.3, true)
	if won:
		c.draw_arc(o, r * 0.56 + r * 0.15, 0.0, TAU, 40, BeadsScript.LINE, maxf(r * 0.07, 1.0), true)
		c.draw_arc(o, r * 0.56 - r * 0.15, 0.0, TAU, 40, BeadsScript.LINE, maxf(r * 0.07, 1.0), true)


## かぞえの しるしの 描く もの（_draw_tally_marks は これを 描く だけ。テストも 読む）：[{"center", "r", "won", "k"}]
func tally_parts() -> Array:
	var out: Array = []
	for i in marks.size():
		var b := _tally_pop[i] if i < _tally_pop.size() else 0.0
		out.append({"center": Vector2(TALLY_ICON * 0.5 + (TALLY_ICON + 6.0) * i, TALLY_ICON * 0.5), "r": TALLY_ICON * 0.5 - 2.0,
			"won": i < tally_lit, "k": 1.0 + 0.4 * sin(b * PI)})
	return out


func _draw_tally_marks() -> void:
	for m in tally_parts():
		_tally_marks.draw_set_transform(m["center"], 0.0, Vector2.ONE * float(m["k"]))
		draw_barrier_icon(_tally_marks, Vector2.ZERO, float(m["r"]), bool(m["won"]))
	_tally_marks.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _update_tally(delta: float) -> void:
	if _tally == null or not is_instance_valid(_tally) or _tally_t < 0.0:
		return
	_tally_t += delta
	# かず：0 → 点（はじめは はやく、おわりは ゆっくり）
	var u := clampf(_tally_t / TALLY_COUNT_SEC, 0.0, 1.0)
	var shown := int(roundf(float(points) * (1.0 - (1.0 - u) * (1.0 - u))))
	if shown != tally_value or _tally_count.text != tally_text(shown):
		tally_value = shown
		_tally_count.text = tally_text(shown)
	# バリアの しるし：かずが のぼりきって から 1 つずつ
	var lit := 0
	for i in barriers:
		if _tally_t >= TALLY_RING_AT + TALLY_RING_GAP * i:
			lit += 1
	while tally_lit < lit:
		if tally_lit < _tally_pop.size():
			_tally_pop[tally_lit] = 1.0
		tally_lit += 1
		Sfx.play("tally_ring")
	for i in _tally_pop.size():
		_tally_pop[i] = maxf(_tally_pop[i] - delta / TALLY_POP_SEC, 0.0)
	_tally_marks.queue_redraw()
	# 出る とき ぽんと ふくらむ（まんなかを 中心に。四角は hud_rects() が ふくらむ 前の 大きさで 返す）
	var k := clampf(_tally_t / TALLY_POP_SEC, 0.0, 1.0)
	_tally.scale = Vector2.ONE * (1.0 + 0.18 * sin(k * PI))
	_tally.modulate.a = clampf(_tally_t / 0.08, 0.0, 1.0)


## かぞえの 四角（ふくらむ 前の 大きさ。出て いなければ 空。hud.gd の hud_rects() と テストが 読む）
func tally_rect() -> Rect2:
	if _tally == null or not is_instance_valid(_tally) or not _tally.visible:
		return Rect2()
	return _tally_home


## かぞえが おわった（かずが のぼりきり、バリアの しるしが ぜんぶ ともった）
func tally_done() -> bool:
	return _tally_t >= 0.0 and tally_value == points and tally_lit == barriers and _tally_t >= TALLY_COUNT_SEC


# ---------------------------------------------------------------- 左上の よみだし
## よみだしの かず ＝ いまの 点（つぶ ＋ ひもの ほうび ＋ 大きい つぶ − こぼした ぶん）
func bead_count() -> int:
	return points


## 1 だんめ：つぶの しるし・かず（点）・だえきの しずく・文（「なみを まってね」「つるん！」・ついた あとの けっか）。
## 2 だんめ：点の 棒と、しるしの ところの バリアの しるし 2 つ（わの 形。とる まで 灰色）。
## つぶの 無い コース（テストの "rung": {} など）は なみの しるし・しずく・文 だけ。
## センチと、せまい ところの わの しるし 3 つは 出さない（とる ものと こたえを 同じ かどに ならべる：かずと 棒が こたえ）
func _make_readout() -> void:
	if Game.hud == null or not is_instance_valid(Game.hud):
		return
	_readout = PanelContainer.new()
	_readout.name = "RideReadout"
	_readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_readout.position = Vector2(24, 84)
	_readout.set_meta("pulse", READOUT_SWELL)   # hud.gd が ふくらんだ ときの 四角を はかる
	for sb in [_box_on, _box_off]:
		_pad_box(sb)
	_readout.add_theme_stylebox_override("panel", _box_off)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.custom_minimum_size = Vector2(0, ROW_H)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(28 if beads != null else 40, ROW_H)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.name = "WaveIcon"
	icon.draw.connect(func(): _draw_wave_icon(icon))
	hb.add_child(icon)
	# かず（つぶの ある だん）。Label は ならべる 入れものの 子に しない（入れものは 子の scale を 1 に もどす）：
	# 大きさの きまった 箱の 中に 置いて、かずが かわると はずませる
	_count_box = Control.new()
	_count_box.name = "BeadCount"
	_count_box.custom_minimum_size = COUNT_BOX
	_count_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_box.visible = beads != null
	_count_label = T.label("0", COUNT_FONT, T.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_count_label.name = "Count"
	_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 字の 箱は 行より 高い（かなの フォントの 行の 高さ）：行の まんなかに 合わせて 上下に はみ出させる（数字は 行に 入る）
	_count_label.size = Vector2(COUNT_BOX.x, COUNT_LABEL_H)
	_count_label.position = Vector2(0, (ROW_H - COUNT_LABEL_H) * 0.5)
	_count_label.pivot_offset = Vector2(COUNT_BOX.x, COUNT_LABEL_H) * 0.5
	_count_box.add_child(_count_label)
	hb.add_child(_count_box)
	# だえきの しずく（口で あつめた かず。つかった しずくは うすい わく：「つるん」で 1 つ へる）
	_drops = Control.new()
	_drops.name = "Drops"
	_drops.custom_minimum_size = Vector2(maxi(_saliva0, saliva) * DROP_W, ROW_H)
	_drops.visible = maxi(_saliva0, saliva) > 0
	_drops.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drops.draw.connect(func(): _draw_drops(_drops))
	hb.add_child(_drops)
	_readout_label = T.label("", TEXT_FONT, T.INK)
	_readout_label.name = "Text"
	_readout_label.visible = false
	_readout_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(_readout_label)
	vb.add_child(hb)
	_bar = Control.new()
	_bar.name = "ScoreBar"
	_bar.custom_minimum_size = BAR_BOX
	_bar.visible = beads != null
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(func(): _draw_bar(_bar))
	vb.add_child(_bar)
	_readout.add_child(vb)
	Game.hud.add_child(_readout)


## わくの あき（T.rounded は 22・12 px。よみだしは 小さく まとめる）
func _pad_box(sb: StyleBoxFlat) -> void:
	sb.content_margin_left = READOUT_PAD.x
	sb.content_margin_right = READOUT_PAD.x
	sb.content_margin_top = READOUT_PAD.y
	sb.content_margin_bottom = READOUT_PAD.y


## なみの しるし（字で なく 形で 描く：ブラウザ版の フォントに 無い 記号を つかわない）
func _draw_wave_icon(c: Control) -> void:
	if result_shown and _result_tex != null:
		# ついた：みちの ちずに おちる のと 同じ スタンプの 絵（つぶ・なみの しるしの ところ。箱の 大きさは かわらない）
		RouteLine.draw_stamp_mark(c, Vector2(c.size.x * 0.5, ROW_H * 0.5), RESULT_MARK_R, "wave", int(result()["tier"]), 0.0, false, _result_tex)
		return
	if beads != null:
		# つぶの ある だん：つぶの しるし（緑の まる・こい ふち・白い 光の てん。つぶと 同じ 色）
		draw_bead_icon(c, Vector2(14.0, ROW_H * 0.5), 13.0)
		return
	var col := Color(0.93, 0.42, 0.5) if riding else Color(0.75, 0.55, 0.6)
	if result_shown:
		col = RouteLine.EDGE
	for row in 2:
		var pts := PackedVector2Array()
		for i in 21:
			var x := 2.0 + i * 1.8
			pts.append(Vector2(x, 11.0 + row * 12.0 + sin(i * 0.62 + (Time.get_ticks_msec() * 0.008 if riding else 0.0)) * 4.0))
		c.draw_polyline(pts, col, 4.0, true)


## だえきの しずく：もって いる かず（水色）と、つかった かず（うすい わく）
func _draw_drops(c: Control) -> void:
	var y := ROW_H * 0.5
	for i in maxi(_saliva0, saliva):
		var cx := DROP_W * (float(i) + 0.5)
		var pts := PackedVector2Array()
		for k in 17:
			var a := PI * float(k) / 16.0
			pts.append(Vector2(cx + cos(a) * 7.0, y + 4.0 + sin(a) * 7.0))
		pts.append(Vector2(cx, y - 11.0))
		if i < saliva:
			c.draw_colored_polygon(pts, Color(0.55, 0.82, 1.0))
			c.draw_circle(Vector2(cx - 2.5, y + 3.0), 2.0, Color(1, 1, 1, 0.9))
		else:
			pts.append(pts[0])
			c.draw_polyline(pts, Color(0.55, 0.62, 0.72, 0.55), 2.0, true)


## 点の 棒の 描く もの（_draw_bar は これを 描く だけ。テストも 読む）：
## {"back": Rect2, "fill": Rect2, "marks": [{"center", "r", "won", "k"（はずみの 倍）, "near"（もうすぐ：ふくらんで いる）}]}
const MARK_NEAR := 5            # つぎの しるしまで この 点 いない で「もうすぐ」
const MARK_NEAR_SWELL := 0.25   # もうすぐの しるしの ふくらみ（1〜1.25 倍）
const MARK_NEAR_SEC := 0.6      # ふくらんで ちぢむ 1 回の 秒
var _near_t := 0.0
func bar_parts() -> Dictionary:
	var y := (BAR_BOX.y - BAR_H) * 0.5
	var back := Rect2(BAR_PAD, y, BAR_W, BAR_H)
	var fill := Rect2(BAR_PAD + 3.0, y + 3.0, (BAR_W - 6.0) * clampf(_bar_fill, 0.0, 1.0), BAR_H - 6.0)
	var mk: Array = []
	for i in marks.size():
		var x := BAR_PAD + BAR_W * float(marks[i]) / float(maxi(points_max, 1))
		var b := _mark_bounce[i] if i < _mark_bounce.size() else 0.0
		# もうすぐ：つぎの しるしまで MARK_NEAR 点 いない なら、その しるしが ゆっくり ふくらんで は ちぢむ（「あと すこしで わ」。字は 出さない）
		var near: bool = i == barriers and points >= int(marks[i]) - MARK_NEAR and points < int(marks[i]) and not (level != null and level.finished)
		var k := 1.0 + 0.35 * sin(b * PI)
		if near:
			k *= 1.0 + MARK_NEAR_SWELL * (0.5 - 0.5 * cos(_near_t * TAU / MARK_NEAR_SEC))
		mk.append({"center": Vector2(x, BAR_BOX.y * 0.5), "r": BAR_ICON * 0.5, "won": i < barriers, "k": k, "near": near})
	return {"back": back, "fill": fill, "marks": mk}


## 点の 棒（白い みぞに 緑が のびる）と バリアの しるし（しるしの 点の ところの わの 形。とる まで 灰色、とったら 緑）
func _draw_bar(c: Control) -> void:
	var bp := bar_parts()
	if _bar_back == null:
		_bar_back = T.rounded(Color(1, 1, 1, 0.92), int(BAR_H * 0.5), 2, Color(0.45, 0.36, 0.4))
		_bar_front = T.rounded(BeadsScript.EDGE.lerp(BeadsScript.CORE, 0.5), int((BAR_H - 6.0) * 0.5), 0)
	c.draw_style_box(_bar_back, bp["back"])
	var f: Rect2 = bp["fill"]
	if f.size.x > 0.5:
		f.size.x = maxf(f.size.x, f.size.y)   # まるい はしが つぶれない はば
		c.draw_style_box(_bar_front, f)
	for m in bp["marks"]:
		var won: bool = m["won"]
		var r: float = m["r"]
		c.draw_set_transform(m["center"], 0.0, Vector2.ONE * float(m["k"]))
		# わの 形（船を かこむ バリアの わと 同じ 緑）
		draw_barrier_icon(c, Vector2.ZERO, r, won)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _update_readout(delta: float) -> void:
	_update_rings_fx(delta)
	_update_placard(delta)
	_update_tally(delta)
	if _readout == null:
		_make_readout()   # HUD は Level の あとに できる
	if _readout == null or not is_instance_valid(_readout):
		return
	# ついた：よみだしは けっかの スタンプ（みちの ちずの スタンプと 同じ 色と ことば）。ぽんと 1 かい ふくらむ
	if level != null and level.finished and not result_shown and not gates.is_empty():
		result_shown = true
		_pulse = 1.0
		# スタンプの 絵が あれば 絵の 水色の わく（みちの ちずの ことばの 箱と 同じ 色）。絵が 無い ときは 前からの 色：
		# いちばん よい けっか（3）は スタンプの 色の まま（うすめると のって いる ときの 黄色と ほとんど 同じに 見えた）
		var tier := int(result()["tier"])
		_result_tex = RouteLine.stamp_art("wave", tier)
		var cols := RouteLine.stamp_box_colors(tier, _result_tex != null, true)
		_box_result = T.rounded(cols[0], 18, 3, cols[1])
		_pad_box(_box_result)
	_pulse = maxf(_pulse - delta * 2.0, 0.0)
	_slip_show = maxf(_slip_show - delta, 0.0)
	# 文の 行は いる ときだけ（「なみを まってね」「つるん！」・けっか）。のって いる あいだは かず・棒・しずく
	var txt := readout_text()
	_readout_label.text = txt
	_readout_label.visible = txt != ""
	if beads != null:
		if points != _count_shown:
			if _count_shown >= 0 and points > _count_shown:
				_count_bounce = 1.0
			_count_shown = points
			_count_label.text = str(points)
		_count_bounce = maxf(_count_bounce - delta / COUNT_BOUNCE_SEC, 0.0)
		_count_label.scale = Vector2.ONE * (1.0 + COUNT_BOUNCE * sin(_count_bounce * PI))
		# こぼした：かずが よこに ふるえる
		_count_shake = maxf(_count_shake - delta / COUNT_SHAKE_SEC, 0.0)
		_count_label.position.x = sin(_count_shake * PI * 5.0) * COUNT_SHAKE_PX * _count_shake
		_count_label.modulate = Color(1.0, 1.0 - 0.55 * _count_shake, 1.0 - 0.55 * _count_shake)
		_bar_fill = move_toward(_bar_fill, float(points) / float(maxi(points_max, 1)), delta * BAR_SPEED)
		for i in _mark_bounce.size():
			_mark_bounce[i] = maxf(_mark_bounce[i] - delta / MARK_BOUNCE_SEC, 0.0)
		_near_t += delta
		_bar.queue_redraw()
	# しずくは「つるん！」の あいだも 見せる（1 つ へる ところ）。「なみを まってね」と けっかの ことばは しずくの ところに 出す
	# （よみだしの 大きさを かえない：なみを まつ あいだと ついた あとは しずくを つかわない）
	var nd := maxi(_saliva0, saliva)
	if _drops.custom_minimum_size.x != nd * DROP_W:
		_drops.custom_minimum_size.x = nd * DROP_W
	_drops.visible = nd > 0 and (beads == null or txt == "" or txt == SLIP_SAY)
	_drops.queue_redraw()
	_readout.add_theme_stylebox_override("panel", _box_result if result_shown else (_box_on if riding else _box_off))
	_readout.pivot_offset = _readout.size * 0.5
	_readout.scale = Vector2.ONE * (1.0 + READOUT_SWELL * _pulse)
	_readout.get_child(0).get_child(0).get_child(0).queue_redraw()


## 左上の 文：なみに のって いない ときは「なみを まってね」（なみが 来て のせて くれる）、だえきで すべったら「つるん！」、
## ついたら けっかの ことば。のって いる あいだは 文なし（かずと 棒が 言う。センチは 出さない）
func readout_text() -> String:
	if result_shown:
		return EpisodeDB.result_word(result())
	if _slip_show > 0.0:
		return SLIP_SAY
	if not riding:
		return WAIT_TEXT
	return ""


func _exit_tree() -> void:
	if _readout != null and is_instance_valid(_readout):
		_readout.queue_free()
	if _placard != null and is_instance_valid(_placard):
		_placard.queue_free()
	if _tally != null and is_instance_valid(_tally):
		_tally.queue_free()
