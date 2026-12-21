extends Node
const Autopilot := preload("res://tests/autopilot.gd")
const BeadStats := preload("res://tests/bead_stats.gd")
const BeadView := preload("res://tests/bead_view.gd")
const ArriveView := preload("res://tests/arrive_view.gd")
## そうじゅうの 記録（ヘッドレスでも 画面つきでも 動く）。決まった 入力を 順に 押して、船と カメラの 向きを 書き出す。
##   godot --headless --fixed-fps 60 --path godot res://tests/steer_trace.tscn -- --stage=mouth --steps=left:1,none:0.5,up:1,down:1
##   --steps=  「なにを:秒」を「,」で ならべる。なにを ＝ none / left / right / up / down / dash / action を「+」で つなぐ（up+left:1）
##   --touch   やじるしの かわりに タッチの スティックを ゆびで 引く（touch_controls.gd に 本物の タッチを 送る）
##   --out=フォルダ  ひとつの 入力が おわる たびに 画面を 撮る（画面つきで 動かす ときだけ。tools/screenshot.sh と 同じ 起動の しかた）
##   --cards-seen  その 場所の ものしりカードを 見た ことに して から（カードの 画面で とまらない）
##   --no-enemies  てきを けして から（地形だけで はさまるか 見る ため）
##   --at=x,y,向き  スタートの かわりに ここから（Blender の 向き：x 右・y おく、向きは 度で 0 ＝ おく、90 ＝ 右。高さは ゆかに 合わせる）
##   --episode=ep02:1  場所だけの かわりに カルテの 場面（話:場面の 番号）から。--stage は 見ない
##   --pilot   入力の かわりに 自動操縦（tests/autopilot.gd。テストと 同じ）。--steps の 秒だけ 動かす
##             手の 名前を「pilot」に すると その 手の あいだ だけ 自動操縦（--steps=pilot:21,right:6：さいごの 1 秒だけ → を おす）
##   --until-done  場面が おわったら（Level.finished）そこで やめる（「DONE t=」を 書く）
##   --shot-events  しょくどうで できごと（ゲートが 光った・おちた・つるん・おされた・ふち）の 0.6 秒 あとに 絵を とる（--out の 下、ev_ で はじまる）
##   --chain  カルテの 場面（--episode）の あと、つぎの 場面まで つづける：さいしょの 場面は 自動操縦で おわらせ、画面の ボタンを
##            おして、つぎの 場面で --steps（--pilot なら 自動操縦）。口で あつめた だえきが しょくどうへ はこばれるのを 見る
##   --set=キー=数,…  場面の 辞書に 書く（しょくどうの テスト用：step=3、saliva=2 など。数は float）
##   --seed=N  ゲームの 乱数を N に して から はじめる（てきの うろうろ など。同じ N なら 同じ 走り）
##   --fight-log  たたかいの できごとを 書く：「KILL t= n=」（やっつけた 数）・「HIT t= hp=」（やっつけて いない 当たり）・
##             「HEART t= hearts=」・「GOAL OPEN t=」・「STILL t= sec=」（↑ か 自動操縦で すすみたいのに 1 秒 いじょう
##             とまって いた あいだ）。おわりに「FIGHT …」（とまった 秒の 合計・てきの 前で とまった 秒・もどした 回数）
##   --child  「うごいて うつ 子」：本物の キーで 矢印の さす ところへ 行く。矢印から 15° より ずれて いたら ←→ で 向き
##             （ゲームの 向きを かえる はやさ）、40° いないなら ↑。てきへ 行く ときは 6 m 手前で ↑ を はなす。うつのは 13 m より
##             近い てきが 画面に（HUD の 札の 下で なく）0.8 秒 つづけて 見えて いた とき だけ、1 回 おしたら 1.0 秒 まつ。
##             やっつけたら 1.5 秒 なにも しない（見て いる）。ダッシュは しない（--steps の 秒だけ 動かす）
##   --big-log  あなの 大きい むしばきん（Enemy.big）が 出て いる あいだ 0.25 秒ごとに「BIG t= state= hd= dy= box= hud= edge=」
##             （船からの よこの きょり・高さの 差・船から おくすりの 球への 線が かべに 当たるか・体の 画面の 四角・
##             fx_center の 画面の 点・かさなる HUD の 札（題も 入れる）・画面の 外に 出た px）
##   --eso-log  しょくどうの できごとを 1 行ずつ 書く（道の じゅんに なにに であったか）：「MEET t= m= kind= side= ship= gap=」
##             （船が じゃまものの 道の m を こえた とき。gap は よこの すきま：0 より 小さいと ぶつかる 位置）・「GATE t= n= lit=」・
##             「FALL t=」・「SLIP t=」・「SHOVE t=」・「ZONE t= in/out」・おわりに「ESO END …」
##   --arrow  --child と 同じ 子だが、行き先は 矢印の さす ところ（Level.arrow_waypoint：いえきの いけを まわる 道）。--child も つく
##   --fight-more  --fight-log に 足す：「DEFEAT t= kind=」（どの てきでも やっつけた）・「RETREAT t= kind= why=hit|touch」（てきが ひきはじめた）・
##             「POOL IN t=」「POOL OUT t=」（いけに 入った・出た）・「HURT t= src=pool|enemy」（ハートが へった わけ）・
##             「CHEER t= kind=」（なかまを おうえんした）と、その あと 1.3 秒の あいだ 0.1 秒ごとの「CHEERV t= face=(x,y) mid=0|1 hud= px= near= n=」
##             （顔の 画面の 点・まん中の 3 ぶんの 1 に あるか・かさなる HUD の 札・ハートの いちばん 大きい px・カメラから いちばん 近い m・ハートの 数）。--fight-log も つく
##   --ease=N  その 場所の やさしく する かず（SaveData の pass_ease。0〜2）を N に して から（カルテの 場面の だんが 下がる）
##   --lead-log  ひとつの 入力で おわりまで 行けるかを 書く：「CARRY t=」（くだの おくから はじめへ はこんだ）・「PUTBACK t= why=」
##             （船が 1 コマで 4 m より とんだ：もどし・チェックポイント・ハートが ぜんぶ なくなった）・「POOL IN t=」（いえきの
##             いけの あぶない ところに 入った）・「LEADING t= on/off」（Level.lead_kind() が かわった）。おわりに
##             「LEAD t= carry= putback= pool= pool_hearts= hearts_lost= led= led_pool=」
##   --goal-open  はじめから ゴールを ひらく（ゴール いがいの ミッションを おわった ことに する。ひらいた あとの みちびきを はかる）
##   --aim-log  「AIM t= in/out busy=」（Level._aim_now() が てきを かえしはじめた／やめた コマ。ふきだしが ふさがって いたか）
##   --dark-until=秒  この 秒まで 画面を 描かない（RenderingServer.render_loop_enabled。ソフトウェア描画で 長い 場面の あとの
##             ほうだけ 撮る。描かない あいだの 手の おわりの 絵は 撮らない）
##   --sign-log  かんばんの 画面の 高さと こさ：「SIGN t= px= a=」（見えて いる あいだ 0.25 秒ごと）、おわりに「SIGN END
##             max_part_px=（うすく なりかけた（0〜0.9）コマの いちばん 大きい 高さ）max_px= vh=」
##   --touch-log  タッチの ボタンと てびき：「TOUCH t= shot= dash= pulse= ghost= over= guide_dy= faded=」（かわった とき）
##   --yaw=度  はじめの 船の 向きを スタートの 向きから この 度 まわす（ひだりまわりが ＋。16 の 向きで はかる ため）
##   --finale-log  1 話の 口の おわり（あなの 大きい むしばきん）を 1 コマごとに はかる：出て いた 1 回ごとに
##             「FINALE OUT n= sec= face_min= face_avg= eyes= hud=」（出て いた 秒・顔の 四角の うち 画面の 中で 見えて いる
##             札（うすく 消えた 札は 入れない）の 下で ない 割合の いちばん 小さい 値と 平均・両目が 見えた コマの 割合
##             （画面の 中・札の 下で ない・は（歯）に かくれない）・かさなった 札）、やっつけた ぽん！は「FINALE POP at=(x,y) r= hud= off=」
##             （わの まん中の 画面の 点・わの いちばん 大きい 半径 px・かさなった 札・画面の 外へ 出た ほし）、おわりに「FINALE END」
##   --clear-shots  --until-done の かわりに、場面が おわった あと 1.3 秒 つづけて 0.1 秒ごとに「CLEARV dt= mp_a= over= guide_a= ring= ring_out= boxes=」
##             （ミッションの わくの こさ・ふきだしが 見えて いる わくに かさなるか・てびきの こさ・ゴールの わの 画面の 四角と
##             画面の 外か カメラの うしろに 出た 点の 数・見えて いる 字の 箱）を 書き、--out の 下に 0.1・0.5・1.2 秒の 絵（clear_*.png）
##   --finale-shots  --out の 下に、はじめて 出て 2.3 秒・1 回め 当たって 0.1 秒・2 回め 出て 1.0 秒・やっつけて 0.15 秒の 絵（fin_*.png）
##   --finale-peek-at=秒  出て から 撮る までの 秒を 1 回め・2 回め とも これに（自動操縦は 出て 1 秒 たたずに 当てるので 0.75）
##   --pick-log  ひろうもの（pickup.gd）と だえきの しずくの 画面での 大きさ：「PICK t= kind= dc= dn= h= w= a=」（画面に
##             うつった 高さが 画面の 8 % より 大きい コマ。dc ＝ カメラから まん中、dn ＝ カメラから いちばん 近い ところ（m）、
##             h・w ＝ 画面に 入った ぶんの 高さ・はば（画面の 高さに たいする %）、a ＝ いちばん 近い ところの こさ（あみめの 割合））・
##             「TAKE t= kind= dc= dn= ship=」（ひろった コマ。ship ＝ カメラから 船）。おわりに「PICK END max_h= max_h_opaque= min_take_dc= min_take_dn=」
##             （あとから 足した：PICK の 行の おわりに「rim=」（ハートの ふちが 見えて いるか 1/0。ふちの 無い ものは -）・「halo=」
##             （うしろの 光の こさ）、PICK END の おわりに「max_h_a09=」（こさ 0.9 いじょうの コマの いちばん 高い）・
##             「rim_pop=」（からだが こさ 0.9 いじょうなのに ふちが 消えて いた コマの かず）、PICK の 行の「af=」・PICK END の
##             「max_h_far09=」（いちばん 遠い 角の こさも 見た こさ 0.9 いじょうの コマの いちばん 高い。画素ごとに ぬくと 手前の
##             はしだけ ぬけて 遠い がわは こい まま））
##   --ride-log  しょくどうの なみの 上の 船を 1 コマずつ：「RIDE t= m= side= va= vs= vy= ride= carry= cam= head= in=」（道の m・
##             まんなかからの よこ・道に そった はやさ・よこの はやさ・上下の はやさ・のって いるか・carry_exact・カメラと 船の
##             向きの 道からの ずれ（度）・押して いる 入力）。↑ と なにも しない を 1 コマずつ くらべる ため
##   --hearts=N  はじめの ハートを N こに する（ハートの ひろうものは ハートが へって いる ときだけ ひろえる：ひろう ところを はかる）
##   --beat-log  しょうちょうの おわりの ひと場面（gut_finale.gd）：「BEAT OPEN t= ship_at= gang_at=」（ゴールが ひらいた）・「BEAT START t=」・
##             「BEAT RAM t= n=」・「BEAT SHOT t= n=」（むれに おくすりが 当たった）・「BEAT HURT t=」（ひと場面の あいだに ハートが へった）・
##             「BEAT END t= len=」、0.5 秒ごとに「BEATV t= ship=… gang=[…] friends=[…]」（画面の 四角 x,y,w,h と かさなる HUD の 札・
##             画面の 外に 出た px）、おわりに「BEAT WAIT max=」（はじめから おわりまでの 秒）
##   --beat-shots  --out の 下に ひと場面の はじめから おわりの 1 秒 あとまで 0.5 秒ごとの 絵（beat_NN_t.png）。--beat-log も つく
##   --beat-usual  船を さいごの じゅうもうの とどけの 位置（HOLD_FRONT 手前）に 置いて から ゴールを ひらく（ふつうの ばあい：
##             さいごに とどけて ひらいた ところ）。--goal-open も つく
##   --no-finale  場所の "finale" を 空に して（ひと場面の ない 前の あそび。くらべる ため）
##   --mock-beads  カメラの 見本：船の レーン（まんなか）と みぎの レーンに つぶを 6 m おきに ずっと ならべる（場面の "course" を さしかえる）
##   --old-cam  なみの カメラを つかわない（前の カメラ。くらべる ため）
##   --bead-log  しょくどうの つぶ あつめ：はじめに「COURSE total= start= gates= door= heart= beads= big= strings= bubbles=」、とる たびに
##             「PICK t= m= side= ship= big= n=」、おわりに 1 行「BEADS t=（ついた 秒）got=とった/ぜんぶ big= strings=ぜんぶ とれた ひも/ひも
##             lane_changes= per10s=（のって いる 10 秒あたり）gap_max=（とらなかった いちばん 長い 秒）sec_changed= falls= bumps= saves= …」
##             （はかりかたは tests/bead_stats.gd）
##   --look  しょくどうの 見た目の くらべ：つぶ・大きい つぶ・あわを よこに ならべた コース（tests/bead_view.gd の look_course。
##             かたまり なし）に さしかえ、--out の 絵 1 まいごとに「LOOK m= bead=(x,y,r) big=… bubble=… floor=(x,y) file=」
##   --cam-log  しょくどうの カメラの 合格の 数（tests/bead_view.gd）：1 秒ごとに「CAMV t= m= side= ship_top= y1s= above= span= vis= next_px= ring= pad=」、
##             おわりに「CAM END frames= above_min= span_min= vis3=（つぶが 3 つ いじょう 見えた コマ）/コマ ring_min= pad_min= end_h= end_pitch= end_dist=」
##             （はかるのは なみに のって いて、カメラが 上がって いる あいだ。ring・pad は ずっと。end_* は ついた ときの カメラ）
##   --slow  しょくどうの おそい 子（キーを 入れる）：自動操縦の ねらい（peristalsis.pilot_side）を 0.8 秒 おくれて おい、
##             よこは 5 m/s まで（キーを コマの 5/9 だけ おす）、ねらいは ±0.7 m（1.5 秒ごとに ひきなおす。数は tests/slow_pilot.gd。
##             自分の 乱数：--seed=N で かえる）。--steps=none:45 --until-done と いっしょに。「ESO END」の 行の おわりに
##             points=点/ぜんぶ marks=しるし barriers= spills=こぼした 回数 spilled=こぼした 点（--eso-log。どの 入力でも 出る）
##   --view-log[=秒]  はじめの この 秒（ない ときは 3）の あいだ、ピロリきんと かべの さいぼうの 画面の 四角を 書く（tests/view_box.gd）：
##             0.5 秒ごとに「VIEW t= kind name d= px= box= inside= hud= ship= clear=」、HUD の 札が かわったら「VIEW HUD」、おわりに
##             1 コマずつ 見た「VIEW BEST kind= px= t= name= sec56=」（画面の 中・札の 下で ない・船に かからない コマで いちばん 大きい 高さと、
##             そういう 56 px いじょうの まとが いた 秒）
##   --guide-seen  ひろい 場所の そうじゅうの てびきを もう おえた セーブで はじめる（1 話の 口で むきを かえて すすんだ 子：2 話より あとの
##             ふつうの ようす。つけないと まっさらな セーブで、てびきが ぜんぶ ひらいて 出る）
##   --clear-at=秒,秒,…  --clear-shots と 同じだが、場面が おわって から この 秒の 絵を 撮る（clear_N.N.png。しょくどうに ついた ときの
##             かぞえ：0.3 ＝ かずが のぼる とちゅう、1.2 ＝ しるし 1 つめ、2.2 ＝ ぜんぶ ともった あと）。さいごの 秒 ＋ 0.2 秒まで 見る
##   --barrier-shots[=秒]  ねんえきの バリアを い（胃）で 見る（--set=barrier=2 と いっしょに）：--out の 下に、はじめの ひと場面の 絵
##             （bar_start_0.20・0.45・0.75・1.10.png：場面の 秒。--episode=ep02:2 で：場所だけ だと はじめの 0.5 秒を またぐ）。この 秒（ない ときは 3.2）に 船を スタートに いちばん 近い いけの ふちの 2.5 m
##             手前に いけへ 向けて 置く（--steps の ↑ で 入る）。入って 0.5 秒（bar_pool_0.50.png：緑の あわ）、つかう 1 コマ 前
##             （bar_use_before.png）、つかって 0.05・0.20・0.45・1.00 秒（bar_use_0.05.png…）、ピコの ひとことが 出て 0.3 秒（bar_say.png）。
##             行：「BARRIER t= n= why=」（かずが かわった）・「BARV t= rings= open= ring=WxH ship=WxH box= hearts=」（0.25 秒ごと）
##   --arrive-log  しょくどうに ついた ときの 絵を はかる（tests/arrive_view.gd）：とびらの 30 m 手前から 0.1 秒ごとに「ARRV t= dt= m= door= side=
##             gap=（ゆかからの 高さ）ftilt=（ゆかの かたむき）tilt=（船の かたむき 度）yaw=（船の 向きの 道からの ずれ）v= | cam back= right= up= dist=
##             pitch= yaw= slope=（道の 坂）| ship=[x,y WxH] hid=（場所の 面に かくれた 割合。つく 前は −1）off= ring1=[…] hid= off= open=
##             goal=[…] r= hid= off= door=[…] off=」（dt ＝ ついて からの 秒。つく 前は −）。ついた あと 3.4 秒まで（--clear-at が あれば その 秒まで）。
##             おわりに「ARR END ride_w=（のって いる あいだの 船の 絵の はばの まん中の 値 px）…」
##   --arrive-ride  --arrive-log と いっしょに：つく 前（とびらの 30 m 手前から）の 行にも かくれた 割合（hid=）を 出す
##             （よこの レーンで くだの かべに 切られる わを はかる）
##   --arrive-views  --arrive-log と いっしょに：ついて 1.5 秒の ところで、外の カメラから 3 まい（--out の 下。arr_side.png ＝ まよこ、
##             arr_top.png ＝ ま上、arr_front.png ＝ とびらの おくから）。船・わ・とびら・ゆかの かさなりを 形で 見る
##   --ring-log  船の バリアの わ（ShipBarrier）を 0.1 秒ごとに：「RINGV t= n= d=（カメラから 船 m）near=（カメラから いちばん 近い わの 点 m）
##             open= lift= fit= a=（こさ）floor= wall=（わの まんなかから ふちへの 線が ゆか・かべに 当たった ところから ふちまで m：
##             もぐった 深さ）cut=（カメラから 見て 場所の 面の うしろに ある 点の 割合）w= h=（わの 画面の 四角。画面に たいする %）thick=（px）off=」、
##             おわりに「RING END frames= floor_max= floor_frames= wall_max= wall_frames= cut_frames= w_max= h_max= thick_max= big_frames=
##             （はば 60 % か 太さ 40 px を こえた コマ）near_min= d_min= fit_min= lift_max= open_min= a_min= faded_frames=」
##             （floor・wall・cut・w・h・thick・big は こさ 0.5 いじょうの コマ だけ。faded_frames ＝ それより うすい コマ）。
##             その 前に「RING RUNS hidden=[見えない ところの はじまり:長さ 秒…] blips=（見えない あいだに はさまれた 0.6 秒より みじかい
##             見えて いる ところ）[はじまり:長さ…] winks=（見えて いる あいだに はさまれた 0.3 秒より みじかい 見えない ところ）[…]
##             cut5_frames=（こさ 0.5 いじょうの わの 5 % より 多くが 面の うしろに ある コマ）cut_max=（その いちばん 大きい 割合）」。
##             その コマごとに「RINGC t= a= cut= floor= wall= rays=（ShipBarrier.cut_rays）lift= fit= d=」
##             --ring-raw を つけると わを 上げない・ちぢめない・うすく しない（前の わ。くらべる ため）
##   --burst-log[=番号,番号,…]  しょくどうの ほうびの 光（ひも 1 本・大きい つぶ：RideBeads.burst）：「BURST t= n= big= strings=」と、出て いる
##             あいだ「BURSTV t= dt= n=（すじの かず）box=（画面の 四角）ship=（船の 四角）gap=（船の まんなかから 見て すじの 無い
##             いちばん 広い 角。度：大きければ わで ない）below=（船の まんなかより 下に ある すじの かず）a=（こさ）」。番号を 書くと
##             その ほうびの 0.03・0.10・0.18・0.26 秒の 絵（--out の 下。burst_番号_秒.png）
##   --ring-shots=秒,秒,…  --ring-log と いっしょに：場面の この 秒の 絵（--out の 下。ring_秒.png）
## 出力：「TRACE t= step= pos= hyaw= cyaw= ...」と、HUD に 出た 文「SAY t= ...」（hyaw ＝ 船の 向き、cyaw ＝ カメラの 向き。どちらも 度。0 ＝ -Z、ひだりまわりが ＋）

var _stage := "mouth"
var _steps: Array = []
var _touch := false
var _out := ""
var _at := ""
var _no_enemies := false
var _cards_seen := false
var _episode := ""
var _pilot := false
var _until_done := false
var _sets := {}
var _shot_events := false
var _chain := false
var _seed := -1
var _fight_log := false
var _child := false
var _big_log := false
var _eso_log := false
var _ease := -1
var _arrow := false
var _fight_more := false
var _finale_log := false
var _finale_shots := false
var _finale_v := false
var _clear_shots := false
var _fm_alive := {}
var _fm_recoil := {}
var _fm_pool := false
var _fm_hp := {}
var _fm_cheer := {}
var _eso_prev := -INF
var _eso_seen := {}
var _eso_last := {}
var _big_next := 0.0
var _big_rects_shown := false
var _child_aim := 0.0
var _child_wait := 0.0
var _fl_kills := 0
var _fl_hearts := -1
var _fl_open := false
var _fl_still := 0.0
var _fl_still_sum := 0.0
var _fl_hp := {}
var _t := 0.0   # ラムダは ローカル変数を 値で つかむので、時間は メンバに おく
var _bead_log := false
var _bead_stats: RefCounted = null
var _cam_log := false
var _look := false
var _cam_view: RefCounted = null
var _cam_next := 1.0
var _cam_sum := {"frames": 0, "above_min": INF, "span_min": INF, "vis3": 0, "ring_min": INF, "pad_min": INF}
var _slow := false


func _ready() -> void:
	Game.testing = true
	var steps := "left:1,none:0.5,up:1,down:1"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--stage="):
			_stage = a.substr(8)
		elif a.begins_with("--steps="):
			steps = a.substr(8)
		elif a == "--touch":
			_touch = true
		elif a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--at="):
			_at = a.substr(5)
		elif a == "--no-enemies":
			_no_enemies = true
		elif a == "--cards-seen":
			_cards_seen = true
		elif a.begins_with("--episode="):
			_episode = a.substr(10)
		elif a == "--pilot":
			_pilot = true
		elif a == "--shot-events":
			_shot_events = true
		elif a == "--chain":
			_chain = true
		elif a == "--until-done":
			_until_done = true
		elif a.begins_with("--burst-log"):
			_burst_log = true
			if a.contains("="):
				for part in a.get_slice("=", 1).split(",", false):
					_burst_pick.append(int(part))
		elif a.begins_with("--ring-shots="):
			_ring_log = true
			for part in a.get_slice("=", 1).split(",", false):
				_ring_shots.append(float(part))
		elif a == "--ring-log":
			_ring_log = true
		elif a == "--ring-raw":
			_ring_raw = true
		elif a.begins_with("--set="):
			for kv in a.substr(6).split(",", false):
				var pr := kv.split("=")
				if pr.size() == 2:
					_sets[pr[0]] = float(pr[1])
		elif a.begins_with("--seed="):
			_seed = int(a.substr(7))
		elif a == "--fight-log":
			_fight_log = true
		elif a == "--child":
			_child = true
		elif a == "--big-log":
			_big_log = true
		elif a == "--eso-log":
			_eso_log = true
		elif a.begins_with("--ease="):
			_ease = int(a.substr(7))
		elif a == "--lead-log":
			_lead_log = true
		elif a.begins_with("--dark-until="):
			_dark_until = float(a.substr(13))
		elif a == "--aim-log":
			_aim_log = true
		elif a == "--goal-open":
			_goal_open = true
		elif a.begins_with("--yaw="):
			_yaw = float(a.substr(6))
		elif a == "--sign-log":
			_sign_log = true
		elif a == "--touch-log":
			_touch_log = true
		elif a == "--arrow":
			_arrow = true
			_child = true
		elif a == "--fight-more":
			_fight_more = true
			_fight_log = true
		elif a == "--finale-log":
			_finale_log = true
		elif a == "--clear-shots":
			_clear_shots = true
			_until_done = true
		elif a == "--finale-v":
			_finale_v = true
			_finale_log = true
		elif a.begins_with("--finale-peek-at="):
			_fin_peek_at = float(a.substr(17))
		elif a == "--finale-shots":
			_finale_shots = true
			_finale_log = true
		elif a == "--pick-log":
			_pick_log = true
		elif a == "--ride-log":
			_ride_log = true
		elif a.begins_with("--hearts="):
			_hearts = int(a.substr(9))
		elif a == "--beat-log":
			_beat_log = true
		elif a == "--beat-shots":
			_beat_log = true
			_beat_shots = true
		elif a == "--no-finale":
			_sets["finale"] = {}
		elif a == "--beat-usual":
			_beat_usual = true
			_goal_open = true
		elif a == "--mock-beads":
			# カメラの 見本：船の レーン（まんなか）と みぎの レーンに、つぶを 6 m おきに ずっと ならべる
			_sets["course"] = BeadView.mock_course()
		elif a == "--old-cam":
			_sets["wave_cam"] = 0.0
		elif a == "--bead-log":
			_bead_log = true
		elif a == "--cam-log":
			_cam_log = true
		elif a == "--look":
			_look = true
			_sets["course"] = BeadView.look_course()
			_sets["lumps"] = 0
		elif a == "--slow":
			_slow = true
		elif a.begins_with("--view-log"):
			_view_log = float(a.substr(11)) if a.length() > 11 else 3.0
		elif a == "--guide-seen":
			_guide_seen = true
		elif a.begins_with("--barrier-shots"):
			_bar_shots = true
			if a.length() > 16:
				_bar_go = float(a.substr(16))
		elif a == "--arrive-views":
			_arrive_views = true
		elif a == "--arrive-ride":
			_arrive_ride = true
		elif a == "--arrive-log":
			_arrive_log = true
			_until_done = true
			if not _clear_shots:
				_clear_shots = true
				_clear_due = []
				_clear_len = 3.4
		elif a.begins_with("--clear-at="):
			_clear_shots = true
			_until_done = true
			_clear_due = []
			for v in a.substr(11).split(",", false):
				_clear_due.append(float(v))
			_clear_len = maxf(1.3, float(_clear_due[-1]) + 0.2)
	for s in steps.split(",", false):
		var kv := s.split(":")
		_steps.append({"keys": kv[0].split("+", false), "sec": float(kv[1]) if kv.size() > 1 else 1.0, "name": s})
	SaveData.use_path("user://save_trace.json")
	SaveData.reset()
	SaveData.set_setting("volume", 0.0)
	SaveData.set_setting("touch", "on" if _touch else "off")
	if _guide_seen:
		SaveData.data["steer_guide_seen"] = true
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	add_child(load("res://src/main.tscn").instantiate())
	await get_tree().process_frame
	if _cards_seen:
		for k in StageDB.get_stage(_stage).get("cards", {}).keys():
			SaveData.mark_card(_stage, k)
	Game.test_overrides = _sets
	if _seed >= 0:
		seed(_seed)
	if _ease >= 0:
		var place: String = _stage
		if _episode != "":
			var ek0 := _episode.split(":")
			place = EpisodeDB.get_episode(ek0[0])["scenes"][int(ek0[1]) if ek0.size() > 1 else 0]["place"]
		var pe: Dictionary = SaveData.data.get("pass_ease", {})
		pe[place] = _ease
		SaveData.data["pass_ease"] = pe
	if _episode != "":
		var ek := _episode.split(":")
		Game.start_episode(ek[0], "scene", int(ek[1]) if ek.size() > 1 else 0)
	else:
		Game.start_stage(_stage)
	var lvl = Game.level
	while not lvl.started:
		await get_tree().physics_frame
	# 出てきた ときの ゆれが おさまるまで まつ（カルテの 場面・自動操縦は またない：はじめの なみを 見る）
	if _episode == "" and not _pilot:
		for i in 30:
			await get_tree().physics_frame
	if _chain:
		# さいしょの 場面：自動操縦で おわらせる
		var t0 := 0.0
		while is_instance_valid(lvl) and not lvl.finished:
			Autopilot.drive(lvl, get_tree())
			await get_tree().physics_frame
			t0 += get_physics_process_delta_time()
			if fmod(t0, 1.0) < get_physics_process_delta_time():
				_trace(t0, "chain0", lvl.player, lvl)
		print("CHAIN first scene done t=%.2f trip=%s last_pass=%s" % [t0, Game.trip, Game.last_pass])
		# つぎの 場面が はじまるまで 画面の ボタンを おす
		while Game.level == null or not is_instance_valid(Game.level) or Game.level == lvl or not Game.level.started:
			await get_tree().physics_frame
			var scr = Game.screen()
			if (Game.level == null or not is_instance_valid(Game.level) or Game.level == lvl) and scr != null and scr.has_method("locked") and not scr.locked():
				var fo = get_viewport().gui_get_focus_owner()
				if fo is Button:
					if _out != "" and Game.phase == "hop":
						await RenderingServer.frame_post_draw
						get_viewport().get_texture().get_image().save_png(_out.path_join("chain_hop.png"))
					print("CHAIN press %s on %s" % [fo.text, Game.phase])
					fo.pressed.emit()
		lvl = Game.level
		print("CHAIN next scene %d %s trip=%s" % [Game.scene_index, lvl.stage_id, Game.trip])
	var p = lvl.player
	if _no_enemies:
		for e in get_tree().get_nodes_in_group("enemy"):
			e.queue_free()
	if _at != "":
		var v := _at.split_floats(",")
		var xz := Vector3(v[0], 0.0, -v[1])
		var q := PhysicsRayQueryParameters3D.create(xz + Vector3.UP * 60.0, xz + Vector3.DOWN * 60.0, 1)
		var hit: Dictionary = lvl.get_world_3d().direct_space_state.intersect_ray(q)
		p.global_position = xz + Vector3.UP * ((hit["position"].y if not hit.is_empty() else 0.0) + 1.2)
		p.velocity = Vector3.ZERO
		var yaw := deg_to_rad(v[2] if v.size() > 2 else 0.0)
		p.heading = Vector3(sin(yaw), 0.0, -cos(yaw))
		lvl.camera.snap_to_target()
		for i in 20:
			await get_tree().physics_frame
	if _beat_usual and lvl.path.is_valid():
		var zs: Array = []
		for z in get_tree().get_nodes_in_group("deliver"):
			if lvl.is_ancestor_of(z):
				zs.append(lvl.path.progress_at(z.global_position))
		zs.sort()
		if not zs.is_empty():
			var c: Vector3 = lvl.path.sample(float(zs[zs.size() - 1]) - DeliverZone.HOLD_FRONT)["position"]
			var q := PhysicsRayQueryParameters3D.create(c + Vector3.UP * 3.0, c + Vector3.DOWN * 10.0, 1)
			var hit: Dictionary = lvl.get_world_3d().direct_space_state.intersect_ray(q)
			p.global_position = (hit["position"] if not hit.is_empty() else c) + Vector3.UP * 1.2
			p.velocity = Vector3.ZERO
			var f: Vector3 = lvl.path.direction_at(p.global_position)
			f.y = 0.0
			p.heading = f.normalized()
			lvl.camera.snap_to_target()
			for i in 20:
				await get_tree().physics_frame
	if _goal_open:
		for m in lvl.missions:
			if not m.is_reach():
				m.current = m.count
				m.done = true
		lvl._update_goal_lock()
		lvl.missions_changed.emit()
		for i in 2:
			await get_tree().physics_frame
	if _yaw != 0.0:
		p.heading = p.heading.rotated(Vector3.UP, deg_to_rad(_yaw)).normalized()
		lvl.camera.snap_to_target()
		await get_tree().physics_frame
	if _clear_shots:
		Game.testing = false   # クリアの おいわいを ほんとうの 長さ（1.6〜2.5 秒）見せる（テストの ときは 0.2 秒）
	if _hearts >= 0:
		p.hearts = _hearts
		if p.has_signal("hearts_changed"):
			p.hearts_changed.emit(p.hearts)
	var t := 0.0
	if _dark_until > 0.0:
		RenderingServer.render_loop_enabled = false
	Game.said.connect(func(text: String): print("SAY t=%5.2f %s" % [_t, text]))
	_trace(t, "start", p, lvl)
	var n := 0
	var done_t := -1.0
	var ev_sig := _ev_sig(lvl)
	var ev_due: Array = []   # [時, なまえ]
	for st in _steps:
		if done_t >= 0.0:
			break
		# 手の 名前「pilot」（--steps=pilot:21,right:6）：その 手の あいだ だけ 自動操縦（とちゅうまで 自動操縦で 行き、さいごに キー。
		# しょくどうで わを もった まま よこで つく 船を 作る）
		var step_pilot: bool = (st["keys"] as Array).has("pilot")
		if not _pilot and not step_pilot:
			_press(st["keys"], true)
		var dt_sum := 0.0
		var next_log := 0.25
		while dt_sum < st["sec"] - 0.0001:
			if (_pilot or step_pilot) and is_instance_valid(lvl):
				Autopilot.drive(lvl, get_tree())
			if _child and is_instance_valid(lvl):
				_child_step(lvl, p)
			if _slow and is_instance_valid(lvl):
				_slow_step(lvl, p)
			await get_tree().physics_frame
			if _fight_log and is_instance_valid(lvl):
				_fight_step(t + get_physics_process_delta_time(), lvl, p, st["keys"])
			if _eso_log and is_instance_valid(lvl):
				_eso_step(t + get_physics_process_delta_time(), lvl)
			if _lead_log and is_instance_valid(lvl):
				_lead_step(t + get_physics_process_delta_time(), lvl, p)
			if _aim_log and is_instance_valid(lvl):
				var aim_now: bool = lvl._aim_now() != null
				if aim_now != _aim_was:
					_aim_was = aim_now
					print("AIM t=%5.2f %s busy=%s" % [t, "in" if aim_now else "out", Game.hud_busy()])
			if _sign_log and is_instance_valid(lvl):
				_sign_step(t, lvl)
			if _touch_log and is_instance_valid(lvl):
				_touch_step(t, lvl, p)
			if _finale_log and is_instance_valid(lvl):
				_finale_step(t, lvl)
				if _finale_shots and _out != "" and not _fin_due.is_empty() and t >= float(_fin_due[0][0]):
					await RenderingServer.frame_post_draw
					var fimg := get_viewport().get_texture().get_image()
					var ffile := _out.path_join("fin_%s.png" % _fin_due[0][1])
					fimg.save_png(ffile)
					print("saved " + ffile)
					_fin_due.pop_front()
			if _pick_log and is_instance_valid(lvl):
				_pick_step(t, lvl, p)
			if _bead_log and is_instance_valid(lvl):
				_bead_step(get_physics_process_delta_time(), lvl)
			if _cam_log and is_instance_valid(lvl):
				_cam_step(t + get_physics_process_delta_time(), lvl)
			if _ride_log and is_instance_valid(lvl):
				_ride_step(t + get_physics_process_delta_time(), lvl, p)
			if _beat_log and is_instance_valid(lvl):
				await _beat_step(t, lvl)
			if _view_log > 0.0 and is_instance_valid(lvl) and t <= _view_log + 0.001:
				_view_step(t + get_physics_process_delta_time(), lvl)
			if _bar_shots and is_instance_valid(lvl):
				await _bar_step(t + get_physics_process_delta_time(), lvl, p)
			if _big_log and is_instance_valid(lvl) and t >= _big_next:
				_big_next = t + 0.25
				_big_step(t, lvl, p)
			if _ring_log and is_instance_valid(lvl):
				await _ring_step(t + get_physics_process_delta_time(), lvl)
			if _burst_log and is_instance_valid(lvl):
				await _burst_step(t + get_physics_process_delta_time(), lvl)
			if _arrive_log and is_instance_valid(lvl):
				await _arrive_step(t + get_physics_process_delta_time(), lvl)
			if _until_done and (not is_instance_valid(lvl) or lvl.finished):
				if _clear_shots and is_instance_valid(lvl) and (_clear_t0 < 0.0 or t < _clear_t0 + _clear_len):
					if _clear_t0 < 0.0:
						_clear_t0 = t
					await _clear_step(t - _clear_t0, lvl)
				else:
					done_t = _clear_t0 if _clear_t0 >= 0.0 else t
					break
			var dt := get_physics_process_delta_time()
			dt_sum += dt
			t += dt
			_t = t
			if _dark_until > 0.0 and t >= _dark_until and not RenderingServer.render_loop_enabled:
				RenderingServer.render_loop_enabled = true
			if _shot_events and is_instance_valid(lvl):
				var sig := _ev_sig(lvl)
				if sig != ev_sig:
					print("EVENT t=%5.2f %s → %s" % [t, ev_sig, sig])
					ev_due.append([t + 0.6, sig.replace(" ", "_")])
					ev_sig = sig
				if not ev_due.is_empty() and t >= float(ev_due[0][0]) and _out != "":
					await RenderingServer.frame_post_draw
					var eimg := get_viewport().get_texture().get_image()
					var efile := _out.path_join("ev_%05.2f_%s.png" % [t, ev_due[0][1]])
					eimg.save_png(efile)
					print("saved " + efile)
					ev_due.pop_front()
			if dt_sum >= next_log - 0.0001 and dt_sum < st["sec"] - 0.0001:
				next_log += 0.25
				if is_instance_valid(lvl):   # つづきの 手が 場面より 長い とき、おわった 場面は もう ない
					_trace(t, st["name"], p, lvl)
		if is_instance_valid(lvl):
			_trace(t, st["name"] + " END", p, lvl)
		if not _pilot and not step_pilot:
			_press(st["keys"], false)
		if step_pilot and not _pilot and is_instance_valid(lvl):
			p.autopilot_target = Vector3.INF
			for a in ["move_up", "move_down", "move_left", "move_right", "action", "dash"]:
				Input.action_release(a)
		if _out != "" and RenderingServer.render_loop_enabled:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var file := _out.path_join("%02d_%s.png" % [n, st["name"].replace(":", "_").replace("+", "_")])
			img.save_png(file)
			print("saved " + file)
			if _look and is_instance_valid(lvl):
				print(BeadView.look_line(lvl) + " file=" + file.get_file())
		n += 1
	if done_t >= 0.0:
		print("DONE t=%.2f %s" % [done_t, _peri_text(lvl) if is_instance_valid(lvl) else ""])
	elif _until_done:
		print("NOT DONE t=%.2f %s" % [t, _peri_text(lvl) if is_instance_valid(lvl) else ""])
	if _fight_log and is_instance_valid(lvl):
		_fight_end(t, lvl)
	if _lead_log and is_instance_valid(lvl):
		print("LEAD t=%.2f carry=%d putback=%d pool=%d pool_hearts=%d hearts_lost=%d led=%.1f led_pool=%d" % [t, int(lvl.get("tube_end_backs")),
			_ll_putbacks, _ll_pool, _ll_pool_hearts, _ll_lost, _ll_led, _ll_led_pool])
	if _sign_log:
		_sign_end()
	if _beat_log:
		_beat_end(t, lvl)
	if _view_log > 0.0:
		for k in ["pylori", "wallcell"]:
			var b: Array = _view_best.get(k, [0.0, -1.0, ""])
			print("VIEW BEST kind=%s px=%d t=%.2f name=%s sec56=%.2f" % [k, int(round(b[0])), b[1], b[2], float(_view_sec56.get(k, 0.0))])
	if _finale_log:
		_finale_close(t)
		print("FINALE END t=%.2f outs=%d pops=%d" % [t, _fin_n, _fin_pops])
	if _pick_log:
		print("PICK END max_h=%.1f max_h_opaque=%.1f min_take_dc=%.2f min_take_dn=%.2f takes=%d max_h_a09=%.1f rim_pop=%d max_h_far09=%.1f" % [_pk_max_h, _pk_max_h_opaque, _pk_min_dc, _pk_min_dn, _pk_takes, _pk_max_h_09, _pk_rim_pop, _pk_max_h_far09])
	if _eso_log and is_instance_valid(lvl) and lvl.get("peristalsis") != null:
		var pe = lvl.peristalsis
		print("ESO END t=%.2f gates=%s falls=%d bumps=%d saves=%d shoves=%d rims=%d result=%s points=%d/%d marks=%s barriers=%d spills=%d spilled=%d" % [t, pe.gates_text(), pe.falls, pe.bumps, pe.saves, pe.shoves, pe.rim_bumps, lvl.pass_result,
			pe.points, pe.points_max, "/".join(pe.marks.map(func(m): return str(m))), pe.barriers, pe.spills, pe.spilled])
	if _bead_log and _bead_stats != null:
		print(_bead_stats.line())
	if _arrive_log:
		_arrive_end()
	_ring_end()
	if _cam_log and is_instance_valid(lvl):
		var fc = lvl.camera
		print("CAM END frames=%d above_min=%.0f span_min=%.0f vis3=%d/%d ring_min=%.2f pad_min=%.2f end_h=%.2f end_pitch=%.1f end_dist=%.2f" % [_cam_sum["frames"], _cam_sum["above_min"],
			_cam_sum["span_min"], _cam_sum["vis3"], _cam_sum["frames"], _cam_sum["ring_min"], _cam_sum["pad_min"], fc._cur_height, rad_to_deg(fc._cur_pitch), fc._cur_distance])
	print("TRACE DONE")
	SaveData.set_setting("touch", "auto")
	var d := DirAccess.open("user://")
	if d:
		d.remove("save_trace.json")
	get_tree().quit(0)


func _trace(t: float, step: String, p, lvl) -> void:
	var cam = lvl.camera
	print("TRACE t=%5.2f step=%-12s pos=(%6.2f, %6.2f) hyaw=%7.1f cyaw=%7.1f myaw=%7.1f speed=%5.2f h=%5.2f hearts=%d" % [
		t, step, p.global_position.x, p.global_position.z,
		rad_to_deg(HoverBody.yaw_for(p.heading)), rad_to_deg(cam.yaw), rad_to_deg(p.model.rotation.y),
		Vector2(p.velocity.x, p.velocity.z).length(), p.global_position.y, p.hearts] + _peri_text(lvl)
		+ (" apt=(%.1f, %.1f) shoot=%s" % [p.autopilot_target.x, p.autopilot_target.z, p.autopilot_shoot] if _pilot and p.autopilot_target != Vector3.INF else ""))


## できごとの しるし（かわったら 絵を とる）
func _ev_sig(lvl) -> String:
	var peri = lvl.get("peristalsis") if is_instance_valid(lvl) else null
	if peri == null:
		return ""
	return "g=%s f=%d s=%d h=%d r=%d" % [peri.gates_text(), peri.falls, peri.saves, peri.shoves, peri.rim_bumps]


## しょくどうの なみの ようす（なみが ない 場所では 空）。古い peristalsis にも ある ものだけ 読む
func _peri_text(lvl) -> String:
	var peri = lvl.get("peristalsis")
	var sr = lvl.get("saliva_run")
	if sr != null:
		return " drops=%d/%d" % [sr.got, sr.drops.size()]
	if peri == null:
		return ""
	var pp: float = lvl.path.progress_at(lvl.player.global_position)
	var out := " prog=%6.1f side=%5.2f ride=%d" % [pp, peri._side_of(lvl.player.global_position, pp), 1 if peri.riding else 0]
	for k in ["bumps", "falls", "gates_lit_count", "saves", "waves_made", "silent_losses", "rim_bumps", "lane_max"]:
		var v = peri.get(k)
		if v != null:
			out += " %s=%s" % [k, v]
	if peri.has_method("gates_text"):
		out += " gates=" + peri.gates_text()
	var lumps = peri.get("lumps")
	if lumps is Array and not lumps.is_empty():
		var nc := 0
		var ng := 0
		for lp in lumps:
			if lp.get("carried"):
				nc += 1
			if lp.get("gone"):
				ng += 1
		out += " lumps_carried=%d lumps_in_stomach=%d" % [nc, ng]
	if peri.get("door_open") != null:
		out += " door=%s" % ("open" if peri.door_open else "shut")
	return out


func _press(keys: Array, on: bool) -> void:
	var v := Vector2.ZERO
	for k in keys:
		match k:
			"left": v.x -= 1.0
			"right": v.x += 1.0
			"up": v.y -= 1.0
			"down": v.y += 1.0
	for k in keys:
		var act := ""
		match k:
			"left": act = "move_left"
			"right": act = "move_right"
			"up": act = "move_up"
			"down": act = "move_down"
			"dash": act = "dash"
			"action": act = "action"
		if act == "" or (_touch and act.begins_with("move_")):
			continue
		if on:
			Input.action_press(act)
		else:
			Input.action_release(act)
	if _touch and v != Vector2.ZERO:
		# スティックの ばしょ（touch_controls.gd の _stick_home）を おして、ゆびを ひく
		var home := Vector2(150, 720 - 150)
		var ev_t := InputEventScreenTouch.new()
		ev_t.index = 0
		ev_t.position = home
		ev_t.pressed = on
		if on:
			get_viewport().push_input(ev_t, true)
			var ev_d := InputEventScreenDrag.new()
			ev_d.index = 0
			ev_d.position = home + v.normalized() * 80.0
			get_viewport().push_input(ev_d, true)
		else:
			ev_t.position = home + v.normalized() * 80.0
			get_viewport().push_input(ev_t, true)


## --child の うごきかた（_child の 説明）。1 コマごと
func _child_step(lvl, p) -> void:
	var dt := get_physics_process_delta_time()
	_child_wait = maxf(_child_wait - dt, 0.0)
	_child_look = maxf(_child_look - dt, 0.0)
	var m = lvl._mission("defeat") if lvl.has_method("_mission") else null
	if m != null and m.current > _fl_kills_child:
		_fl_kills_child = m.current
		_child_look = 1.5
		_child_aim = 0.0
	var tp: Vector3 = lvl.current_target_position()
	if _arrow and tp != Vector3.INF and lvl.has_method("arrow_waypoint"):
		tp = lvl.arrow_waypoint(p.global_position, tp)
	var turn := 0.0
	var go := false
	if tp != Vector3.INF and _child_look <= 0.0 and p.control_enabled:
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
				turn = signf(ang)     # ひだりまわりが ＋：← を おす
			go = absf(ang) < deg_to_rad(40.0) and to.length() > want + 0.5
	for k in [["move_left", turn > 0.0], ["move_right", turn < 0.0], ["move_up", go]]:
		if k[1]:
			Input.action_press(k[0])
		else:
			Input.action_release(k[0])
	_child_up = go
	var sees := false
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.get("alive") and e.get("targetable") and (e as Node3D).global_position.distance_to(p.global_position) < 13.0 \
				and p.on_screen_clear(e.fx_center()):
			sees = true
	_child_aim = _child_aim + dt if sees else 0.0
	Input.action_release("action")
	if _child_aim >= 0.8 and _child_wait <= 0.0 and _child_look <= 0.0:
		Input.action_press("action")
		_child_wait = 1.0
var _child_look := 0.0
var _child_up := false
var _fl_kills_child := 0


## --fight-log の できごと（1 コマごと）
func _fight_step(t: float, lvl, p, keys: Array) -> void:
	var m = lvl._mission("defeat") if lvl.has_method("_mission") else null
	if m != null and m.current != _fl_kills:
		_fl_kills = m.current
		print("KILL t=%5.2f n=%d/%d" % [t, m.current, m.count])
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.get("hp") == null:
			continue
		var id: int = e.get_instance_id()
		if _fl_hp.has(id) and int(e.hp) < int(_fl_hp[id]) and int(e.hp) > 0:
			print("HIT t=%5.2f hp=%d pos=(%.1f, %.1f)" % [t, e.hp, e.global_position.x, e.global_position.z])
		_fl_hp[id] = e.hp
	if _fight_more:
		_fight_more_step(t, lvl, p)
	if p.hearts != _fl_hearts:
		if _fl_hearts >= 0:
			print("HEART t=%5.2f hearts=%d" % [t, p.hearts])
		_fl_hearts = p.hearts
	if not _fl_open and lvl.goal != null and not lvl.goal.locked:
		_fl_open = true
		print("GOAL OPEN t=%5.2f" % t)
	var at: Vector3 = p.autopilot_target
	var wants: bool = (_pilot and at != Vector3.INF and Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length() > 1.0) or keys.has("up") or (_child and _child_up)
	var hv := Vector2(p.velocity.x, p.velocity.z).length()
	if wants and hv < 0.5 and p.control_enabled and not lvl.finished and not bool(lvl.get("_gb_lead")):
		_fl_still += get_physics_process_delta_time()
	else:
		if _fl_still >= 1.0:
			print("STILL t=%5.2f sec=%.1f" % [t, _fl_still])
			_fl_still_sum += _fl_still
		_fl_still = 0.0


## --big-log の 1 行
func _big_step(t: float, lvl, p) -> void:
	var cam := get_viewport().get_camera_3d()
	for e in get_tree().get_nodes_in_group("enemy"):
		if not e.get("big") or not e.get("alive") or not lvl.is_ancestor_of(e):
			continue
		if e.waiting:
			return
		var r := screen_box(e, cam)
		var hud := []
		for k in Game.hud.hud_rects():
			if (Game.hud.hud_rects()[k] as Rect2).intersects(r):
				hud.append(k)
		var vs := get_viewport().get_visible_rect().size
		var edge := maxf(maxf(-r.position.x, -r.position.y), maxf(r.end.x - vs.x, r.end.y - vs.y))
		var hd := Vector2(e.home.x - p.global_position.x, e.home.z - p.global_position.z).length()
		if not _big_rects_shown:
			_big_rects_shown = true
			print("BIG HUD %s" % Game.hud.hud_rects())
		var hc: Vector3 = e.hit_area.global_position
		var q := PhysicsRayQueryParameters3D.create(p.global_position, hc, 1)
		var hit: Dictionary = lvl.get_world_3d().direct_space_state.intersect_ray(q)
		var ray := "open" if hit.is_empty() else "wall %.1f m before the hit centre" % (hit["position"] as Vector3).distance_to(hc)
		print("BIG t=%5.2f state=%s hp=%d hd=%.1f dy=%.1f speed=%.1f ray=%s box=(%d,%d,%d,%d) fx=(%d,%d) hud=%s edge=%d" % [t, e._peek, e.hp, hd,
			e.global_position.y - p.global_position.y, Vector2(p.velocity.x, p.velocity.z).length(), ray,
			r.position.x, r.position.y, r.end.x, r.end.y, cam.unproject_position(e.fx_center()).x, cam.unproject_position(e.fx_center()).y, ",".join(PackedStringArray(hud)), maxf(edge, 0.0)])


## てきの 体（モデルの はこ）の 画面の 四角
static func screen_box(e: Node3D, cam: Camera3D) -> Rect2:
	var m: Node3D = e.get("model")
	var b := ModelLib._aabb(m)
	var out := Rect2()
	for i in 8:
		var sp := cam.unproject_position(m.global_transform * b.get_endpoint(i))
		out = Rect2(sp, Vector2.ZERO) if i == 0 else out.expand(sp)
	return out


func _fight_end(t: float, lvl) -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.get("alive"):
			print("LEFT %s pos=(%.2f, %.2f, %.2f) hp=%d targetable=%s waiting=%s" % [e.kind, e.global_position.x, e.global_position.y, e.global_position.z, e.hp, e.targetable, e.get("waiting")])
	if _fl_still >= 1.0:
		_fl_still_sum += _fl_still
	print("FIGHT t=%.2f kills=%d hearts=%d still=%.1f lead_parked=%.1f goal_backs=%d shots=%d" % [
		t, _fl_kills, _fl_hearts, _fl_still_sum, float(lvl.get("lead_parked")), int(lvl.get("goal_backs")), int(lvl.get("shots"))])


## --eso-log：1 コマごと
func _eso_step(t: float, lvl) -> void:
	var pe = lvl.get("peristalsis")
	if pe == null or lvl.player == null:
		return
	var pp: float = lvl.path.progress_at(lvl.player.global_position)
	var ship: float = pe._side_of(lvl.player.global_position, pp)
	if _eso_prev == -INF:
		_eso_prev = pp
		print("ESO START total=%.1f gates=%s" % [lvl.path.total, str(pe.gates.map(func(g): return snappedf(float(g["prog"]), 0.1)))])
	var k := 0
	for o in pe.lumps + pe.bubbles:
		k += 1
		var op: float = o.prog
		if not _eso_seen.has(k) and _eso_prev < op and pp >= op:
			_eso_seen[k] = true
			var gap: float = absf(float(o.side) - ship) - float(o.radius) * float(o.scale.x) - 0.7
			print("MEET t=%5.2f m=%6.1f kind=%s side=%5.2f ship=%5.2f gap=%5.2f%s" % [t, op, "lump" if o is FoodLump else "bubble", o.side, ship, gap,
				" carried" if o.get("carried") else (" ghost" if o.get("ghost") else "")])
	var cur := {"gates": pe.gates_text(), "falls": pe.falls, "saves": pe.saves, "shoves": pe.shoves, "zone": pe.in_heart_zone(pp)}
	if not _eso_last.is_empty():
		if cur["gates"] != _eso_last["gates"]:
			print("GATE t=%5.2f m=%6.1f gates=%s" % [t, pp, cur["gates"]])
		if cur["falls"] != _eso_last["falls"]:
			print("FALL t=%5.2f m=%6.1f n=%d" % [t, pp, cur["falls"]])
		if cur["saves"] != _eso_last["saves"]:
			print("SLIP t=%5.2f m=%6.1f" % [t, pp])
		if cur["shoves"] != _eso_last["shoves"]:
			print("SHOVE t=%5.2f m=%6.1f ship=%5.2f" % [t, pp, ship])
		if cur["zone"] != _eso_last["zone"]:
			print("ZONE t=%5.2f m=%6.1f %s" % [t, pp, "in" if cur["zone"] else "out"])
	_eso_last = cur
	_eso_prev = maxf(_eso_prev, pp)


## --lead-log（1 コマごと）
var _lead_log := false
var _aim_log := false
var _dark_until := 0.0
var _aim_was := false
var _goal_open := false
var _yaw := 0.0
var _ll_pos := Vector3.INF
var _ll_carry := 0
var _ll_carry_jump := false
var _ll_putbacks := 0
var _ll_pool := 0
var _ll_pool_hearts := 0
var _ll_lost := 0
var _ll_hearts := -1
var _ll_in := false
var _ll_kind := ""
var _ll_led := 0.0
var _ll_led_pool := 0
func _lead_step(t: float, lvl, p) -> void:
	var pos: Vector3 = p.global_position
	var carry := int(lvl.get("tube_end_backs"))
	if carry != _ll_carry:
		_ll_carry = carry
		_ll_carry_jump = true   # はこぶ とびは 0.4 秒 あと（player._respawn の tween）
		print("CARRY t=%5.2f n=%d" % [t, carry])
	if _ll_pos != Vector3.INF and pos.distance_to(_ll_pos) > 4.0 and _ll_carry_jump:
		_ll_carry_jump = false
	elif _ll_pos != Vector3.INF and pos.distance_to(_ll_pos) > 4.0:
		_ll_putbacks += 1
		print("PUTBACK t=%5.2f from=(%.1f, %.1f) to=(%.1f, %.1f)" % [t, _ll_pos.x, _ll_pos.z, pos.x, pos.z])
	_ll_pos = pos
	var inside := false
	for c in lvl.get_children():
		if c is HazardPool and Vector2(pos.x - c.global_position.x, pos.z - c.global_position.z).length() < float(c.radius):
			inside = true
	var kind: String = String(lvl.lead_kind()) if lvl.has_method("lead_kind") else ""
	if kind != _ll_kind:
		print("LEADING t=%5.2f %s" % [t, kind if kind != "" else "off"])
		_ll_kind = kind
	if kind != "":
		_ll_led += get_physics_process_delta_time()
	if inside and not _ll_in:
		_ll_pool += 1
		if kind != "":
			_ll_led_pool += 1
		print("POOL IN t=%5.2f%s" % [t, " led" if kind != "" else ""])
	_ll_in = inside
	if _ll_hearts >= 0 and p.hearts < _ll_hearts:
		_ll_lost += _ll_hearts - p.hearts
		if inside:
			_ll_pool_hearts += _ll_hearts - p.hearts
	_ll_hearts = p.hearts


## --sign-log・--touch-log（1 コマごと）
var _sign_log := false
var _touch_log := false
var _sign_next := 0.0
var _sign_part_max := 0.0
var _sign_max := 0.0
var _touch_last := ""
func _sign_h(cam: Camera3D, s: Node3D) -> float:
	var h := 0.0
	var off := 0.0
	if s is Sprite3D:
		if (s as Sprite3D).texture == null:
			return 0.0
		h = (s as Sprite3D).texture.get_height() * (s as Sprite3D).pixel_size
		off = (s as Sprite3D).offset.y * (s as Sprite3D).pixel_size
	elif s is Label3D:
		h = (s as Label3D).font_size * (s as Label3D).pixel_size * 1.4
	var up := cam.global_transform.basis.y.normalized()
	var c := s.global_position + up * off
	if cam.is_position_behind(c + up * h * 0.5) or cam.is_position_behind(c - up * h * 0.5):
		return 0.0
	return absf(cam.unproject_position(c + up * h * 0.5).y - cam.unproject_position(c - up * h * 0.5).y)


func _sign_step(t: float, lvl) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for s in lvl.signs:
		if not is_instance_valid(s) or not s.visible:
			continue
		var a: float = (s.get("modulate") as Color).a
		if a <= 0.0:
			continue
		var px := _sign_h(cam, s)
		_sign_max = maxf(_sign_max, px)
		if a < 0.9:
			_sign_part_max = maxf(_sign_part_max, px)
		if t >= _sign_next:
			print("SIGN t=%5.2f px=%5.1f a=%.2f d=%.1f" % [t, px, a, cam.global_position.distance_to(s.global_position)])
	if t >= _sign_next:
		_sign_next = t + 0.25


func _sign_end() -> void:
	print("SIGN END max_part_px=%.1f max_px=%.1f vh=%.0f" % [_sign_part_max, _sign_max, get_viewport().get_visible_rect().size.y])


func _touch_step(t: float, lvl, p) -> void:
	var tc = Game.touch_controls
	var g = Game.hud.get_node_or_null("SteerGuide") if Game.hud != null and is_instance_valid(Game.hud) else null
	var line := "shot=%s dash=%s pulse=%s ghost=%s over=%s guide_dy=%s faded=%s" % [
		tc.get("offer_shot") if tc != null else null, tc.get("offer_dash") if tc != null else null,
		tc.get("pulse_on") if tc != null else null, tc.get("ghost_on") if tc != null else null,
		p.get("arrow_over"), roundf(float(g.get("yield_dy"))) if g != null and g.get("yield_dy") != null else null,
		g.get("yield_faded") if g != null else null]
	if line != _touch_last:
		_touch_last = line
		print("TOUCH t=%5.2f %s" % [t, line])


## --fight-more：1 コマごと（_fight_step から。HEART の 行より 先）
var _fm_layout := false
func _fight_more_step(t: float, lvl, p) -> void:
	if not _fm_layout:
		_fm_layout = true
		for h in get_tree().get_nodes_in_group("hazard"):
			if h is HazardPool:
				print("LAYOUT pool pos=(%.1f, %.1f) r=%.1f" % [h.global_position.x, h.global_position.z, h.radius])
		for f in get_tree().get_nodes_in_group("friend"):
			print("LAYOUT friend %s pos=(%.1f, %.1f)" % [f.kind, f.global_position.x, f.global_position.z])
	if int(t * 60.0) % 30 == 0:
		for e in get_tree().get_nodes_in_group("enemy"):
			if e.get("behavior") == "orbit" and e.alive:
				var inside := ""
				for h in get_tree().get_nodes_in_group("hazard"):
					if h is HazardPool:
						var d: float = Vector2(e.global_position.x - h.global_position.x, e.global_position.z - h.global_position.z).length()
						if d < h.radius + 1.0:
							inside = " over_pool d=%.1f r=%.1f" % [d, h.radius]
				print("ORBIT t=%5.2f pos=(%.1f, %.1f)%s" % [t, e.global_position.x, e.global_position.z, inside])
	for e in get_tree().get_nodes_in_group("enemy"):
		var id: int = e.get_instance_id()
		_fm_alive[id] = e
		var rc: float = float(e.get("recoil")) if e.get("recoil") != null else 0.0
		var was: float = float(_fm_recoil.get(id, 0.0))
		if rc > 0.0 and was <= 0.0:
			var why := "hit" if _fm_hp.has(id) and int(e.hp) < int(_fm_hp[id]) else "touch"
			print("RETREAT t=%5.2f kind=%s why=%s len=%.1f" % [t, e.kind, why, rc])
		_fm_recoil[id] = rc
		_fm_hp[id] = int(e.hp)
	for id in _fm_alive.keys():
		var e = _fm_alive[id]
		if not is_instance_valid(e) or e.get("alive") == false:
			print("DEFEAT t=%5.2f kind=%s" % [t, String(e.kind) if is_instance_valid(e) else "?"])
			_fm_alive.erase(id)
	for f in get_tree().get_nodes_in_group("friend"):
		var fid: int = f.get_instance_id()
		if f.is_cheered and not _fm_cheer.has(fid):
			_fm_cheer[fid] = t
			print("CHEER t=%5.2f kind=%s" % [t, f.kind])
		if _fm_cheer.has(fid) and t - float(_fm_cheer[fid]) <= 1.3 and int(round((t - float(_fm_cheer[fid])) * 60.0)) % 6 == 0:
			var cam := get_viewport().get_camera_3d()
			var fc: Vector3 = f.global_position + Vector3.UP * 0.4
			var sp := cam.unproject_position(fc) if cam != null and not cam.is_position_behind(fc) else Vector2(-1, -1)
			var vs := get_viewport().get_visible_rect().size
			var mid := sp.x > vs.x / 3.0 and sp.x < vs.x * 2.0 / 3.0 and sp.y > vs.y / 3.0 and sp.y < vs.y * 2.0 / 3.0
			var hud := []
			if Game.hud != null:
				var rr: Dictionary = Game.hud.hud_rects()
				for k in rr:
					if (rr[k] as Rect2).has_point(sp):
						hud.append(k)
			var hs: Dictionary = f.heart_stats() if f.has_method("heart_stats") else {"px": 0.0, "near": 0.0, "n": 0}
			print("CHEERV t=%5.2f kind=%s face=(%d,%d) mid=%d hud=%s px=%.1f near=%.1f n=%d" % [t, f.kind, sp.x, sp.y, 1 if mid else 0, ",".join(PackedStringArray(hud)), hs["px"], hs["near"], hs["n"]])
	var inp: bool = float(p.get("pool_time")) > 0.0
	if inp != _fm_pool:
		print("POOL %s t=%5.2f" % ["IN" if inp else "OUT", t])
		_fm_pool = inp
	if _fl_hearts >= 0 and p.hearts < _fl_hearts:
		print("HURT t=%5.2f src=%s" % [t, "pool" if inp else "enemy"])


# ---------------------------------------------------------------- --finale-log
var _fin_big: Node3D = null
var _fin_state := ""
var _fin_n := 0
var _fin_t0 := 0.0
var _fin_frames := 0
var _fin_face_min := 1.0
var _fin_face_sum := 0.0
var _fin_eyes := 0
var _fin_hud := {}
var _fin_pops := 0
var _fin_pop: Node3D = null
var _fin_pop_live := false
var _fin_pop_r := 0.0
var _fin_pop_at := Vector2.ZERO
var _fin_pop_hud := {}
var _fin_pop_off := 0
var _fin_pop_frames := 0
var _fin_hits := 0
var _fin_due: Array = []
var _fin_peek_at := -1.0
const FIN_EYE := Vector3(0.2394, 0.0652, -0.617)   # むしばきんの 目の まん中（blender/mushiba.py の EYE_C。メッシュの 中の 座標）
const FIN_R := 0.665


## 見えて いる 札だけ（うすく 消した ミッションの わく・題は 入れない）
func _fin_rects() -> Dictionary:
	var rr: Dictionary = Game.hud.hud_rects()
	var mp = Game.hud.get("_mission_panel")
	if rr.has("missions") and mp != null and (mp as Control).modulate.a < 0.02:
		rr.erase("missions")
	var tp = Game.hud.get("_top")
	if tp != null and (tp as Control).modulate.a < 0.02:
		rr.erase("title")
	return rr


func _fin_mesh(e: Node3D) -> MeshInstance3D:
	var best: MeshInstance3D = null
	for m in e.get("model").find_children("*", "MeshInstance3D", true, false):
		if String(m.name).begins_with("mushiba") and (best == null or String(m.name).length() < String(best.name).length()):
			best = m
	return best


func _finale_step(t: float, lvl) -> void:
	var cam := get_viewport().get_camera_3d()
	var vs := get_viewport().get_visible_rect().size
	if _fin_big == null:
		for e in get_tree().get_nodes_in_group("enemy"):
			if e.get("big") and lvl.is_ancestor_of(e):
				_fin_big = e
	# やっつけた ぽん！（わ）
	if not _fin_pop_live or not is_instance_valid(_fin_pop):
		if _fin_pop_live:
			_fin_pop_live = false
			print("FINALE POP at=(%d,%d) r=%d hud=%s off=%d frames=%d" % [_fin_pop_at.x, _fin_pop_at.y, _fin_pop_r, ",".join(PackedStringArray(_fin_pop_hud.keys())), _fin_pop_off, _fin_pop_frames])
		if _fin_big != null and (not is_instance_valid(_fin_big) or not _fin_big.get("alive")):
			for n in lvl.find_children("DefeatFx*", "Node3D", true, false):
				if not n.has_meta("fin_seen"):
					n.set_meta("fin_seen", true)
					_fin_pop = n
					_fin_pop_live = true
					_fin_pops += 1
					_fin_pop_r = 0.0
					_fin_pop_hud = {}
					_fin_pop_off = 0
					_fin_pop_frames = 0
					_fin_pop_at = cam.unproject_position(n.global_position)
	if _fin_pop_live and is_instance_valid(_fin_pop):
		_fin_pop_frames += 1
		var c: Vector3 = _fin_pop.global_position
		var sp := cam.unproject_position(c)
		var rr := _fin_rects()
		for k in _fin_pop.get_children():
			if k is MeshInstance3D and (k as MeshInstance3D).mesh is TorusMesh:
				var rm: float = (k as Node3D).global_transform.basis.get_scale().x
				var e2 := cam.unproject_position(c + cam.global_transform.basis.x * rm)
				var rpx := e2.distance_to(sp)
				_fin_pop_r = maxf(_fin_pop_r, rpx)
				var box := Rect2(sp - Vector2(rpx, rpx), Vector2(rpx, rpx) * 2.0)
				for key in rr:
					if (rr[key] as Rect2).intersects(box):
						_fin_pop_hud[key] = true
			elif k is Node3D and not (k is MeshInstance3D):
				var stp := cam.unproject_position((k as Node3D).global_position)
				if not Rect2(Vector2.ZERO, vs).has_point(stp):
					_fin_pop_off += 1
				for key in rr:
					if (rr[key] as Rect2).has_point(stp):
						_fin_pop_hud["star:" + key] = true
	if _fin_big == null or not is_instance_valid(_fin_big):
		_finale_close(t)
		return
	var st: String = _fin_big.get("_peek")
	# 出て いる ＝ 出て いる か、あなから 出はじめた（まだ おくで まって いる rise の はじめは 入れない）
	var out: bool = _fin_big.get("alive") and (st == "out" or (st == "rise" and float(_fin_big.get("_peek_k")) < 0.999)) and not _fin_big.get("waiting")
	if int(_fin_big.get("peek_hits")) > _fin_hits:
		_fin_hits = int(_fin_big.get("peek_hits"))
		if _fin_hits == 1:
			_fin_due.append([t + 0.1, "2hit1"])
		else:
			_fin_due.append([t + 0.15, "4defeat"])
	if out and _fin_state == "":
		_fin_state = "out"
		_fin_n += 1
		_fin_t0 = t
		_fin_frames = 0
		_fin_face_min = 1.0
		_fin_face_sum = 0.0
		_fin_eyes = 0
		_fin_hud = {}
		_fin_due.append([t + (_fin_peek_at if _fin_peek_at >= 0.0 else (2.3 if _fin_n == 1 else 1.0)), "1peek" if _fin_n == 1 else "3peek2"])
	elif not out and _fin_state != "":
		_finale_close(t)
	_fin_due.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	if _fin_state == "" or cam == null:
		return
	var mesh := _fin_mesh(_fin_big)
	if mesh == null:
		return
	if _fin_frames == 0 and _fin_n == 1:
		print("FINALE MESH %s aabb=%s scale=%s" % [mesh.name, mesh.get_aabb(), mesh.global_transform.basis.get_scale()])
	_fin_frames += 1
	var rr := _fin_rects()
	# 顔の 四角：まゆから 口まで・目の 外の はしまで（体の 面の 点）
	var face := Rect2()
	var first := true
	for ix in 5:
		for iz in 5:
			var x := lerpf(-0.55, 0.55, ix / 4.0) * FIN_R
			var z := lerpf(-0.3, 0.45, iz / 4.0) * FIN_R
			var y := sqrt(maxf(FIN_R * FIN_R - x * x - z * z, 0.0))
			var wp := mesh.global_transform * Vector3(x, z, -y)
			if cam.is_position_behind(wp):
				continue
			var sp := cam.unproject_position(wp)
			face = Rect2(sp, Vector2.ZERO) if first else face.expand(sp)
			first = false
	var ok := 0
	if first:
		face = Rect2(-9999, -9999, 1, 1)   # カメラの うしろ：見えない
	for gx in 10:
		for gy in 10:
			var pt := face.position + face.size * Vector2((gx + 0.5) / 10.0, (gy + 0.5) / 10.0)
			var good := Rect2(Vector2.ZERO, vs).has_point(pt)
			for key in rr:
				if (rr[key] as Rect2).has_point(pt):
					good = false
					_fin_hud[key] = true
			if good:
				ok += 1
	var share := ok / 100.0
	_fin_face_min = minf(_fin_face_min, share)
	_fin_face_sum += share
	var eyes := 0
	var why := []
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	for sx in [-1.0, 1.0]:
		var ep := mesh.global_transform * (Vector3(FIN_EYE.x * sx, FIN_EYE.y, FIN_EYE.z) * 1.03)
		if cam.is_position_behind(ep):
			continue
		var sp := cam.unproject_position(ep)
		if not Rect2(Vector2.ZERO, vs).has_point(sp):
			why.append("off(%d,%d)" % [sp.x, sp.y])
			continue
		var under := false
		for key in rr:
			if (rr[key] as Rect2).has_point(sp):
				under = true
		if under:
			why.append("hud")
			continue
		var ctr := mesh.global_transform * Vector3.ZERO
		if (ep - ctr).dot(cam.global_position - ep) <= 0.0:
			why.append("back")
			continue
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, ep, 1)
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty() and (hit["position"] as Vector3).distance_to(ep) > 0.05:
			why.append("hidden:" + String((hit["collider"] as Node).name))
			continue
		eyes += 1
	if eyes == 2:
		_fin_eyes += 1
	if _finale_v and _fin_frames % 6 == 1:
		var fc = get_viewport().get_camera_3d().get_parent()
		var tilt = Vector2.ZERO
		while fc != null and fc.get("finale_tilt") == null:
			fc = fc.get_parent()
		if fc != null:
			tilt = fc.finale_tilt
		var tocam := (get_viewport().get_camera_3d().global_position - mesh.global_position).normalized()
		var fwd := -(mesh.global_transform.basis.z).normalized()
		var od: Vector3 = _fin_big.get("open_dir")
		print("FINA t=%.2f face_vs_cam=%.0f open_vs_cam=%.0f open_vs_face=%.0f camh=%.2f eyeh=%.2f open=%s fwd=%s" % [t, rad_to_deg(fwd.angle_to(tocam)), rad_to_deg(od.angle_to(tocam)), rad_to_deg(od.angle_to(fwd)), get_viewport().get_camera_3d().global_position.y, mesh.global_position.y, str(od), str(fwd)])
		print("FINV t=%.2f peek=%s k=%.2f face=(%d,%d)-(%d,%d) share=%.2f eyes=%d %s tilt=(%.2f,%.2f) rise=%.2f ship=%s" % [t, _fin_big.get("_peek"), float(_fin_big.get("_peek_k")), face.position.x, face.position.y, face.end.x, face.end.y, share, eyes, ",".join(PackedStringArray(why)), tilt.x, tilt.y, float(fc.get("_rise")) if fc != null else -1.0, str(Game.hud.ship_rect())])


func _finale_close(t: float) -> void:
	if _fin_state == "":
		return
	_fin_state = ""
	print("FINALE OUT n=%d t0=%.2f sec=%.2f face_min=%.2f face_avg=%.2f eyes=%.2f hud=%s" % [_fin_n, _fin_t0, t - _fin_t0, _fin_face_min,
		_fin_face_sum / maxf(_fin_frames, 1), float(_fin_eyes) / maxf(_fin_frames, 1), ",".join(PackedStringArray(_fin_hud.keys()))])


# ---------------------------------------------------------------- --arrive-log
var _arrive_log := false
var _arrive_ride := false        # つく 前（とびらの 30 m 手前から）も かくれた 割合を はかる（--arrive-ride）
var _arrive_views := false
var _arr_viewed := false
var _arr_next := 0.0
var _arr_t0 := -1.0
var _arr_occ: StaticBody3D = null
var _arr_ride_w: Array[float] = []
var _arr_last := {}
var _ring_log := false
var _ring_raw := false
var _ring_next := 0.0
var _ring_shots: Array = []      # 場面の 秒（--ring-shots）
var _ring_runs: Array = []
## 「見えて いる」わ（こさ 0.5 いじょう）だけで 数える：w_max・h_max・thick_max。こさに かかわらず：bury_*・cut・near_min
var _ring_sum := {"frames": 0, "floor_max": 0.0, "floor_frames": 0, "wall_max": 0.0, "wall_frames": 0, "cut_frames": 0, "w_max": 0.0, "h_max": 0.0, "thick_max": 0.0, "near_min": INF, "d_min": INF, "fit_min": 1.0, "lift_max": 0.0, "open_min": 1.0, "a_min": 1.0, "faded_frames": 0, "big_frames": 0, "cut5_frames": 0, "cut_max": 0.0}
func _ring_step(t: float, lvl) -> void:
	if lvl.player == null:
		return
	var sb := ShipBarrier.of(lvl.player, false)
	if sb != null and _ring_raw:
		sb.fit_on = false
	var rs: Dictionary = ArriveView.ring_state(lvl)
	if rs.is_empty():
		return
	var r := _ring_sum
	var shown: bool = float(rs["a"]) >= 0.5
	r["frames"] += 1
	# 見えて いる（こさ 0.05 より こい）・見えない の つづいた コマ：[見えて いるか, コマ, はじまりの 秒]
	var seen: bool = float(rs["a"]) > 0.05
	if _ring_runs.is_empty() or bool(_ring_runs[-1][0]) != seen:
		_ring_runs.append([seen, 0, t])
	_ring_runs[-1][1] = int(_ring_runs[-1][1]) + 1
	if shown:
		r["floor_max"] = maxf(r["floor_max"], rs["bury_floor"])
		r["wall_max"] = maxf(r["wall_max"], rs["bury_wall"])
		if float(rs["bury_floor"]) > 0.05:
			r["floor_frames"] += 1
		if float(rs["bury_wall"]) > 0.05:
			r["wall_frames"] += 1
		if float(rs["cut"]) > 0.0:
			r["cut_frames"] += 1
		if float(rs["cut"]) > 0.05:
			r["cut5_frames"] += 1
			print("RINGC t=%5.2f a=%.2f cut=%.2f floor=%.2f wall=%.2f rays=%d lift=%.2f fit=%.2f d=%.2f" % [t, rs["a"], rs["cut"], rs["bury_floor"], rs["bury_wall"], sb.cut_rays if sb != null else -1, rs["lift"], rs["fit"], rs["d"]])
		r["cut_max"] = maxf(r["cut_max"], rs["cut"])
		r["w_max"] = maxf(r["w_max"], rs["w"])
		r["h_max"] = maxf(r["h_max"], rs["h"])
		r["thick_max"] = maxf(r["thick_max"], rs["thick"])
		if float(rs["w"]) > 0.6 or float(rs["thick"]) > 40.0:
			r["big_frames"] += 1
	else:
		r["faded_frames"] += 1
	r["near_min"] = minf(r["near_min"], rs["near"])
	r["d_min"] = minf(r["d_min"], rs["d"])
	r["fit_min"] = minf(r["fit_min"], rs["fit"])
	r["lift_max"] = maxf(r["lift_max"], rs["lift"])
	r["open_min"] = minf(r["open_min"], rs["open"])
	r["a_min"] = minf(r["a_min"], rs["a"])
	if not _ring_shots.is_empty() and _out != "" and t >= float(_ring_shots[0]):
		await RenderingServer.frame_post_draw
		var file := _out.path_join("ring_%05.2f.png" % float(_ring_shots[0]))
		get_viewport().get_texture().get_image().save_png(file)
		print("saved " + file)
		_ring_shots.pop_front()
		_ring_next = 0.0
	if t < _ring_next - 0.0001:
		return
	_ring_next = t + 0.1
	print("RINGV t=%5.2f n=%d d=%.2f near=%.2f open=%.2f lift=%.2f fit=%.2f a=%.2f floor=%.2f wall=%.2f cut=%.2f w=%.0f h=%.0f thick=%.0f off=%.2f" % [t, rs["n"], rs["d"], rs["near"], rs["open"], rs["lift"], rs["fit"], rs["a"], rs["bury_floor"], rs["bury_wall"], rs["cut"], float(rs["w"]) * 100.0, float(rs["h"]) * 100.0, rs["thick"], rs["off"]])


func _ring_end() -> void:
	if not _ring_log:
		return
	var r := _ring_sum
	# ちらつき：見えない あいだに はさまれた 見えて いる 0.6 秒より みじかい ところ（blips）と、見えて いる あいだに はさまれた
	# 0.3 秒より みじかい 見えない ところ（winks）。[はじまりの 秒, 長さの 秒]
	var blips: Array = []
	var winks: Array = []
	var hid: Array = []
	for i in _ring_runs.size():
		var run: Array = _ring_runs[i]
		var sec := float(run[1]) / 60.0
		var inner := i > 0 and i < _ring_runs.size() - 1
		if not bool(run[0]):
			hid.append("%.1f:%.1f" % [run[2], sec])
		if inner and bool(run[0]) and sec < 0.6:
			blips.append("%.2f:%.2f" % [run[2], sec])
		if inner and not bool(run[0]) and sec < 0.3:
			winks.append("%.2f:%.2f" % [run[2], sec])
	print("RING RUNS hidden=%s blips=%d %s winks=%d %s cut5_frames=%d cut_max=%.2f" % [hid, blips.size(), blips, winks.size(), winks, r["cut5_frames"], r["cut_max"]])
	print("RING END frames=%d floor_max=%.2f floor_frames=%d wall_max=%.2f wall_frames=%d cut_frames=%d w_max=%.0f h_max=%.0f thick_max=%.0f big_frames=%d near_min=%.2f d_min=%.2f fit_min=%.2f lift_max=%.2f open_min=%.2f a_min=%.2f faded_frames=%d" % [r["frames"], r["floor_max"], r["floor_frames"], r["wall_max"], r["wall_frames"], r["cut_frames"], float(r["w_max"]) * 100.0, float(r["h_max"]) * 100.0, r["thick_max"], r["big_frames"], r["near_min"], r["d_min"], r["fit_min"], r["lift_max"], r["open_min"], r["a_min"], r["faded_frames"]])


# ---------------------------------------------------------------- --burst-log
var _burst_log := false
var _burst_pick: Array = []      # 絵を 撮る ほうびの 番号（1 から。空 ＝ 撮らない）
var _burst_n := 0
var _burst_due: Array = []       # [場面の 秒, 名前]
var _burst_t0 := -1.0
func _burst_step(t: float, lvl) -> void:
	var peri = lvl.get("peristalsis")
	if peri == null or peri.beads == null or lvl.player == null:
		return
	var cam := get_viewport().get_camera_3d()
	var made: int = peri.beads.bursts_made
	if made > _burst_n:
		_burst_n = made
		_burst_t0 = t
		print("BURST t=%5.2f n=%d big=%d strings=%d" % [t, made, peri.beads.big_got, peri.beads.strings_whole])
		if _burst_pick.has(made):
			for dt in [0.03, 0.1, 0.18, 0.26]:
				_burst_due.append([t + float(dt), "burst_%02d_%.2f" % [made, dt]])
	# 出て いる あいだ 0.05 秒ごとに：船の 画面の まんなかから 見た すじの 向きの はば（わに なって いないか）
	if _burst_t0 >= 0.0 and t <= _burst_t0 + 0.34 and cam != null:
		var st: Dictionary = ArriveView.burst_state(lvl)
		if not st.is_empty() and (t - _burst_t0) / 0.05 - floorf((t - _burst_t0) / 0.05 + 0.0001) < 0.34:
			print("BURSTV t=%5.2f dt=%.2f n=%d box=%s ship=%s gap=%.0f below=%d a=%.2f" % [t, t - _burst_t0, st["n"], st["box"], st["ship"], st["gap"], st["below"], st["a"]])
	if not _burst_due.is_empty() and _out != "" and t >= float(_burst_due[0][0]):
		await RenderingServer.frame_post_draw
		var file := _out.path_join("%s.png" % _burst_due[0][1])
		get_viewport().get_texture().get_image().save_png(file)
		print("saved " + file)
		_burst_due.pop_front()


var _arr_over_max := 0
var _arr_hud_n := 0
func _arrive_step(t: float, lvl) -> void:
	var peri = lvl.get("peristalsis")
	if peri == null or lvl.player == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if not lvl.finished:
		# のって いる あいだの 船の 大きさ（なみの カメラが 上がって いる あいだ）
		if peri.riding and lvl.camera.ride > 0.99:
			_arr_ride_w.append(ArriveView._box(ArriveView.mesh_points(lvl.player.model, 5), cam).size.x)
		var door_m: float = float(peri._cardia["prog"]) - lvl.path.progress_at(lvl.player.global_position) if not peri._cardia.is_empty() else INF
		if door_m > 30.0 or t < _arr_next - 0.0001:
			return
		_arr_next = t + 0.1
		if _arrive_ride and _arr_occ == null and not peri._cardia.is_empty():
			# つく 線の あたりを まん中に（半径 30 m：とびらの 30 m 手前から ついた あとまで 同じ 面で はかる）
			_arr_occ = ArriveView.make_occluder(lvl, lvl.path.sample(float(peri._cardia["prog"]) - 12.0)["position"])
			await get_tree().physics_frame
		print("ARRV t=%5.2f dt=- %s" % [t, ArriveView.line(ArriveView.measure(lvl, _arr_occ))])
		return
	if _arr_t0 < 0.0:
		_arr_t0 = t
		_arr_next = t
		if _arr_occ == null:
			_arr_occ = ArriveView.make_occluder(lvl, lvl.player.global_position)
			await get_tree().physics_frame
	if t < _arr_next - 0.0001:
		return
	_arr_next = t + 0.1
	_arr_last = ArriveView.measure(lvl, _arr_occ)
	if _arrive_views and not _arr_viewed and t - _arr_t0 >= 1.5 and _out != "":
		_arr_viewed = true
		await _arrive_view_shots(lvl)
	var hud = Game.hud
	var extra := ""
	if hud != null and is_instance_valid(hud):
		var msg: Control = hud.get("_msg_panel")
		var lbl: Label = hud.get("_msg_label") if hud.get("_msg_label") is Label else null
		if msg != null and msg.visible:
			extra += " pico=[%s]" % ArriveView._r(msg.get_global_rect())
			if lbl != null:
				extra += " lines=%d" % lbl.get_line_count()
		# 船（描かれた 形の 四角）・とびらの あな に かかる HUD の 部品（かぞえ・札・ほし・ふきだし…）
		var hr: Dictionary = hud.hud_rects()
		var sb: Rect2 = (_arr_last.get("ship", {}) as Dictionary).get("box", Rect2())
		var over: Array[String] = []
		for k in hr:
			if (hr[k] as Rect2).has_area() and sb.has_area() and (hr[k] as Rect2).intersects(sb):
				over.append(String(k))
		extra += " over=%s" % ("-" if over.is_empty() else ",".join(over))
		_arr_over_max = maxi(_arr_over_max, over.size())
		var dt := t - _arr_t0
		if _arr_hud_n < 3 and dt >= [0.0, 0.6, 1.6][_arr_hud_n] - 0.001:
			_arr_hud_n += 1
			var parts: Array[String] = []
			for k in hr:
				parts.append("%s:%s" % [k, ArriveView._r(hr[k])])
			extra += "\n  HUD dt=%.2f shiprect=[%s] %s" % [dt, ArriveView._r(hud.ship_rect()), " ".join(parts)]
	print("ARRV t=%5.2f dt=%.2f %s%s" % [t, t - _arr_t0, ArriveView.line(_arr_last), extra])


## 外の カメラから 3 まい（HUD は かくす）
func _arrive_view_shots(lvl) -> void:
	var p: Player = lvl.player
	var peri = lvl.peristalsis
	var pp: float = lvl.path.progress_at(p.global_position)
	var fwd: Vector3 = peri.carry_frame(pp)
	var right: Vector3 = peri._right_at(pp)
	var at := p.global_position
	var game_cam := get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	cam.fov = 50.0
	cam.near = 0.1
	cam.far = 400.0
	lvl.add_child(cam)
	var hud_was: bool = Game.hud.visible
	Game.hud.visible = false
	for v in [["side", at + right * 9.0 + Vector3.UP * 1.0, at + fwd * 0.5], ["side_l", at - right * 9.0 + Vector3.UP * 1.0, at + fwd * 0.5],
			["top", at + Vector3.UP * 11.0 - fwd * 0.5, at + fwd * 0.5], ["front", at + fwd * 9.0 + Vector3.UP * 2.5, at],
			["back", at - fwd * 9.0 + Vector3.UP * 5.0, at + fwd * 1.0]]:
		cam.global_position = v[1]
		cam.look_at(v[2], Vector3.UP if v[0] != "top" else fwd)
		cam.current = true
		for i in 2:
			await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var file := _out.path_join("arr_%s.png" % v[0])
		img.save_png(file)
		print("saved " + file)
	game_cam.current = true
	cam.queue_free()
	Game.hud.visible = hud_was


func _arrive_end() -> void:
	var w := 0.0
	if not _arr_ride_w.is_empty():
		var a := _arr_ride_w.duplicate()
		a.sort()
		w = a[a.size() >> 1]
	var end_w: float = (_arr_last["ship"]["box"] as Rect2).size.x if _arr_last.has("ship") else 0.0
	print("ARR END ride_w=%.0f end_w=%.0f" % [w, end_w])


# ---------------------------------------------------------------- --clear-shots
var _clear_t0 := -1.0
var _clear_next := 0.0
var _clear_due := [0.1, 0.5, 1.2]
var _clear_len := 1.3   # 場面が おわって から 見る 秒（--clear-at で のびる）
func _clear_step(dt: float, lvl) -> void:
	var hud = Game.hud
	if dt >= _clear_next - 0.0001:
		_clear_next += 0.1
		var cam := get_viewport().get_camera_3d()
		var vs := get_viewport().get_visible_rect().size
		var mp: Control = hud.get("_mission_panel")
		var msg: Control = hud.get("_msg_panel")
		var mp_a: float = mp.modulate.a if mp.visible else 0.0
		var over: bool = mp_a > 0.02 and msg.visible and msg.get_global_rect().intersects(mp.get_global_rect())
		var g = hud.get_node_or_null("SteerGuide")
		var g_a: float = (g as CanvasItem).modulate.a if g != null and (g as CanvasItem).visible else 0.0
		var ring_box := Rect2()
		var ring_out := 0
		var gl = lvl.get("goal")
		if gl != null and is_instance_valid(gl) and gl.ring_shown():
			var rg: MeshInstance3D = gl.get("_ring")
			var first := true
			for i in 32:
				var a := TAU * i / 32.0
				var wp := rg.global_transform * Vector3(cos(a) * 2.5, 0.0, sin(a) * 2.5)
				if cam.is_position_behind(wp):
					ring_out += 1
					continue
				var sp := cam.unproject_position(wp)
				if not Rect2(Vector2.ZERO, vs).has_point(sp):
					ring_out += 1
				ring_box = Rect2(sp, Vector2.ZERO) if first else ring_box.expand(sp)
				first = false
		var boxes := []
		if msg.visible and msg.modulate.a > 0.02:
			boxes.append("pico")
		if mp_a > 0.02:
			boxes.append("missions%.2f" % mp_a)
		if g_a > 0.02:
			boxes.append("guide%.2f" % g_a)
		var chip = hud.card_chip() if hud.has_method("card_chip") else null
		if chip != null and is_instance_valid(chip) and chip.visible:
			boxes.append("chip")
		var ban = hud.get("_banner")
		print("CLEARV dt=%.2f mp_a=%.2f over=%s guide_a=%.2f ring=(%d,%d)-(%d,%d) ring_out=%d boxes=%s banner=%s" % [dt, mp_a, over, g_a,
			ring_box.position.x, ring_box.position.y, ring_box.end.x, ring_box.end.y, ring_out, ",".join(PackedStringArray(boxes)),
			str((ban as Control).get_global_rect()) if ban != null and is_instance_valid(ban) else "-"])
	if _out != "" and not _clear_due.is_empty() and dt >= float(_clear_due[0]) - 0.0001:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var file := _out.path_join("clear_%.1f.png" % float(_clear_due[0]))
		img.save_png(file)
		print("saved " + file)
		_clear_due.pop_front()


# ---------------------------------------------------------------- --pick-log
var _pick_log := false
var _pk_max_h := 0.0
var _pk_max_h_opaque := 0.0
var _pk_max_h_09 := 0.0
var _pk_rim_pop := 0
var _pk_max_h_far09 := 0.0
var _pk_min_dc := INF
var _pk_min_dn := INF
var _pk_takes := 0
var _pk_hooked := {}


## ひろうもの・しずくの 見える メッシュの 頂点（世界。1 つの メッシュから 400 こまで。形の とおりの 画面の 大きさを はかる）
static var _pk_verts := {}
static func pick_corners(model: Node3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var key := m.mesh.get_instance_id()
		if not _pk_verts.has(key):
			var vs := PackedVector3Array()
			for s in m.mesh.get_surface_count():
				var arr: PackedVector3Array = m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				for i in range(0, arr.size(), maxi(1, arr.size() / 400)):
					vs.append(arr[i])
			_pk_verts[key] = vs
		var xf := m.global_transform
		for v in _pk_verts[key]:
			out.append(xf * v)
	return out


## 画面に 入った ぶんの 四角（画面の 外は 切る。かどが カメラの うしろなら 画面ぜんぶ と みなす）
static func pick_rect(cam: Camera3D, corners: Array[Vector3], vs: Vector2) -> Rect2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var n := 0
	var cxf := cam.global_transform.affine_inverse()
	for c in corners:
		# カメラの 面より 手前（near の 0.05 m より 近い）の 点は 画面に 出ない。のこりの 点の 四角
		if (cxf * c).z > -0.05:
			continue
		var sp := cam.unproject_position(c)
		lo = lo.min(sp)
		hi = hi.max(sp)
		n += 1
	if n == 0:
		return Rect2()
	var r := Rect2(lo, hi - lo).intersection(Rect2(Vector2.ZERO, vs))
	return r


## カメラから 箱の いちばん 近い ところ（m）
static func pick_near(cam_pos: Vector3, corners: Array[Vector3]) -> float:
	if corners.is_empty():
		return INF
	var ab := AABB(corners[0], Vector3.ZERO)
	for c in corners:
		ab = ab.expand(c)
	var q := cam_pos.clamp(ab.position, ab.end)
	return cam_pos.distance_to(q)


## 材質の 距離フェード（あみめ）から、その きょりの こさ（フェードが 無ければ 1）
static func pick_alpha(model: Node3D, d: float) -> float:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var mat := m.get_active_material(i) as BaseMaterial3D
			# ハートの ふち（殻）は からだより 先に ぬく（pickup.gd）：からだの こさを 見る
			if mat != null and mat.resource_name != "HeartRim" and mat.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED:
				var a := mat.distance_fade_min_distance
				var b := mat.distance_fade_max_distance
				# まどは 逆むき（max < min：遠い ほど うすい）にも なる（pickup.gd の _set_even_fade）
				return clampf((d - a) / (b - a if absf(b - a) > 0.001 else 0.001), 0.0, 1.0)
	return 1.0


## ハートの ふち（HeartRim）が 見えて いるか：1 ＝ 見える、0 ＝ 消して ある（材質の きょりが とおい）、-1 ＝ ふちが 無い
static func pick_rim(model: Node3D) -> int:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var mat := m.get_active_material(i) as BaseMaterial3D
			if mat != null and mat.resource_name == "HeartRim":
				return 0 if (mat.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED and mat.distance_fade_min_distance > 900.0) else 1
	return -1


func _pick_items(lvl) -> Array:
	var out: Array = []
	for pk in get_tree().get_nodes_in_group("pickup"):
		if is_instance_valid(pk) and pk.get("model") != null:
			out.append([pk, pk.model, String(pk.kind)])
	for n in lvl.find_children("*", "Node3D", true, false):
		if n is SalivaDrop:
			out.append([n, n.get("_body"), "saliva"])
	return out


func _pick_step(t: float, lvl, p) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var vs := get_viewport().get_visible_rect().size
	var cp := cam.global_position
	for it in _pick_items(lvl):
		var node: Node3D = it[0]
		var model: Node3D = it[1]
		var kind: String = it[2]
		if model == null:
			continue
		var id := node.get_instance_id()
		if not _pk_hooked.has(id):
			_pk_hooked[id] = true
			var on_take := func(_x = null):
				var cam2 := get_viewport().get_camera_3d()
				var cs := pick_corners(model)
				var dc := cam2.global_position.distance_to(model.global_position)
				var dn := pick_near(cam2.global_position, cs)
				_pk_takes += 1
				_pk_min_dc = minf(_pk_min_dc, dc)
				_pk_min_dn = minf(_pk_min_dn, dn)
				print("TAKE t=%5.2f kind=%s dc=%.2f dn=%.2f ship=%.2f a=%.2f" % [_t, kind, dc, dn, cam2.global_position.distance_to(p.global_position), pick_alpha(model, dn)])
			if node.has_signal("collected"):
				node.collected.connect(on_take)
			elif node.has_signal("taken"):
				node.taken.connect(on_take)
		if not node.is_visible_in_tree() or not model.is_visible_in_tree():
			continue
		if node.get("_taken") == true or node.get("taken_flag") == true:
			continue
		var cs := pick_corners(model)
		if cs.is_empty():
			continue
		var r := pick_rect(cam, cs, vs)
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue
		var h := 100.0 * r.size.y / vs.y
		var w := 100.0 * r.size.x / vs.y
		var dn := pick_near(cp, cs)
		var a := pick_alpha(model, dn)
		# いちばん 遠い 角の こさ（画素ごとに ぬくと 手前だけ ぬけて 遠い がわは こい まま）
		var df := 0.0
		for c in cs:
			df = maxf(df, cp.distance_to(c))
		var af := maxf(a, pick_alpha(model, df))
		if af >= 0.9:
			_pk_max_h_far09 = maxf(_pk_max_h_far09, h)
		_pk_max_h = maxf(_pk_max_h, h)
		if a >= 0.999:
			_pk_max_h_opaque = maxf(_pk_max_h_opaque, h)
		if a >= 0.9:
			_pk_max_h_09 = maxf(_pk_max_h_09, h)
		var rim := pick_rim(model)
		if rim == 0 and a >= 0.9:
			_pk_rim_pop += 1
		var halo_a := 1.0
		var hn = node.get("halo")
		if hn is MeshInstance3D and (hn as MeshInstance3D).material_override is ShaderMaterial:
			var v = ((hn as MeshInstance3D).material_override as ShaderMaterial).get_shader_parameter("near_alpha")
			halo_a = float(v) if v != null else 1.0
		if h > 8.0:
			print("PICK t=%5.2f kind=%s dc=%.2f dn=%.2f h=%.1f w=%.1f a=%.2f at=(%.0f,%.0f) rim=%s halo=%.2f af=%.2f" % [t, kind, cp.distance_to(model.global_position), dn, h, w, a, r.get_center().x, r.get_center().y, "-" if rim < 0 else str(rim), halo_a, af])


# ---------------------------------------------------------------- --ride-log
var _ride_log := false


func _ride_step(t: float, lvl, p) -> void:
	var pe = lvl.get("peristalsis")
	if pe == null:
		return
	var pp: float = lvl.path.progress_at(p.global_position)
	var d: Vector3 = lvl.path.direction_at(p.global_position)
	var df := Vector3(d.x, 0.0, d.z).normalized()
	var right := df.cross(Vector3.UP)
	var v: Vector3 = p.velocity
	var pyaw := atan2(-df.x, -df.z)
	var cam = lvl.camera
	var cyaw: float = cam.global_rotation.y if cam is Node3D else 0.0
	var cam3 := get_viewport().get_camera_3d()
	if cam3 != null:
		cyaw = cam3.global_rotation.y
	var inp := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	print("RIDE t=%6.3f m=%7.2f side=%6.3f va=%6.2f vs=%6.2f vy=%6.2f ride=%d carry=%s cam=%6.2f head=%6.2f in=(%.2f,%.2f) slope=%.3f" % [
		t, pp, pe._side_of(p.global_position, pp), v.dot(df), v.dot(right), v.y, int(pe.riding), p.carry_exact,
		rad_to_deg(wrapf(cyaw - pyaw, -PI, PI)), rad_to_deg(wrapf(HoverBody.yaw_for(p.heading) - pyaw, -PI, PI)), inp.x, inp.y, d.y])
var _hearts := -1


# ---------------------------------------------------------------- --beat-log（しょうちょうの おわりの ひと場面）
var _beat_log := false
var _beat_shots := false
var _beat_usual := false
var _bt_open := false
var _bt_start := -1.0
var _bt_end := -1.0
var _bt_rams := 0
var _bt_shots := 0
var _bt_shot_max := {}
var _bt_hearts := -1
var _bt_next := 0.0
var _bt_shot_n := 0
var _bt_hurt := 0
func _beat_step(t: float, lvl) -> void:
	var fin = lvl.get("finale")
	if fin == null:
		return
	var p = lvl.player
	if not _bt_open and lvl.goal != null and not lvl.goal.locked:
		_bt_open = true
		print("BEAT OPEN t=%5.2f ship_at=%.1f gang_at=%.1f" % [t, lvl.path.progress_at(p.global_position), fin.gang_at])
	if _bt_start < 0.0 and fin.state in ["run", "pop", "happy", "done"]:
		_bt_start = t
		_bt_next = t
		_bt_hearts = p.hearts
		print("BEAT START t=%5.2f ship_at=%.1f friends=%d" % [t, lvl.path.progress_at(p.global_position), fin.friends.size()])
	if _bt_start < 0.0:
		return
	if fin.rams != _bt_rams:
		_bt_rams = fin.rams
		print("BEAT RAM t=%5.2f n=%d" % [t, _bt_rams])
	# 当たった 回数：消えた むれは 数えられないので、1 ぴきずつ いちばん 多かった 数を おぼえて たす
	for e in fin.gang:
		if is_instance_valid(e):
			_bt_shot_max[e.get_instance_id()] = maxi(int(_bt_shot_max.get(e.get_instance_id(), 0)), int(e.gang_shots))
	var sh := 0
	for k in _bt_shot_max:
		sh += int(_bt_shot_max[k])
	if sh != _bt_shots:
		_bt_shots = sh
		print("BEAT SHOT t=%5.2f n=%d" % [t, sh])
	if _bt_end < 0.0:
		if p.hearts < _bt_hearts:
			_bt_hurt += _bt_hearts - p.hearts
			print("BEAT HURT t=%5.2f hearts=%d" % [t, p.hearts])
		_bt_hearts = p.hearts
	if _bt_end < 0.0 and fin.state == "done":
		_bt_end = t
		print("BEAT END t=%5.2f len=%.2f" % [t, t - _bt_start])
	if t + 0.0001 >= _bt_next and (_bt_end < 0.0 or t <= _bt_end + 1.0):
		_bt_next += 0.5
		print("BEATV t=%5.2f %s" % [t, _beat_view(lvl, fin)])
		if _beat_shots and _out != "":
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var file := _out.path_join("beat_%02d_%05.2f.png" % [_bt_shot_n, t - _bt_start])
			img.save_png(file)
			_bt_shot_n += 1


## 画面の 四角（モデルの はこの 8 つの かど）・かさなる HUD の 札・画面の 外に 出た px
func _beat_box(cam: Camera3D, model: Node3D) -> String:
	if model == null or not is_instance_valid(model) or not model.is_visible_in_tree():
		return "-"
	var b := ModelLib._aabb(model)
	var r := Rect2()
	var first := true
	for i in 8:
		var c: Vector3 = model.global_transform * b.get_endpoint(i)
		if cam.is_position_behind(c):
			return "behind"
		var sp := cam.unproject_position(c)
		if first:
			r = Rect2(sp, Vector2.ZERO)
			first = false
		else:
			r = r.expand(sp)
	var vs := get_viewport().get_visible_rect().size
	var over: Array[String] = []
	if Game.hud != null and is_instance_valid(Game.hud):
		var rects: Dictionary = Game.hud.hud_rects()
		for k in rects:
			var hr: Rect2 = rects[k]
			if hr.size.x > 0.0 and hr.intersects(r):
				over.append("%s:%d" % [k, int(hr.intersection(r).get_area() * 100.0 / maxf(r.get_area(), 1.0))])
	var off := maxf(maxf(-r.position.x, r.end.x - vs.x), maxf(-r.position.y, r.end.y - vs.y))
	return "%d,%d,%d,%d%s%s" % [r.position.x, r.position.y, r.size.x, r.size.y, ("|" + "+".join(over)) if over.size() > 0 else "", ("|off%d" % off) if off > 0.0 else ""]


func _beat_view(lvl, fin) -> String:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return ""
	var g: Array[String] = []
	for e in fin.gang:
		g.append(("%s:" % e.gang_state + _beat_box(cam, e.model)) if is_instance_valid(e) else "x")
	var f: Array[String] = []
	for fr in fin.friends:
		f.append(_beat_box(cam, fr.model) if is_instance_valid(fr) else "x")
	return "state=%s mp_a=%.2f top_a=%.2f ship=%s held=%s gang=[%s] friends=[%s] msg=%s" % [fin.state, Game.hud._mission_panel.modulate.a, Game.hud._top.modulate.a, _beat_box(cam, lvl.player.model), lvl.player.finale_held,
		" ".join(g), " ".join(f), Game.hud.get("_msg_panel").get_global_rect() if Game.hud != null and Game.hud.get("_msg_panel") != null and Game.hud._msg_panel.visible else "-"]


func _beat_end(t: float, lvl) -> void:
	if _bt_start >= 0.0:
		print("BEAT WAIT max=%.2f" % ((_bt_end if _bt_end >= 0.0 else t) - _bt_start))
	print("BEAT SUM start=%.2f end=%.2f rams=%d shots=%d hurt=%d" % [_bt_start, _bt_end, _bt_rams, _bt_shots, _bt_hurt])


## --bead-log：つぶ あつめの 記録（はかるのは tests/bead_stats.gd。smoke.gd と 同じ もの）
func _bead_step(dt: float, lvl) -> void:
	var peri = lvl.get("peristalsis")
	if peri == null:
		return
	if _bead_stats == null:
		_bead_stats = BeadStats.new()
		var gs: Array = []
		for g in peri.gates:
			gs.append("%.0f" % float(g["prog"]))
		var hz: Array = []
		for z in peri.heart_zones:
			hz.append("%.0f-%.0f" % [z.x, z.y])
		var b = peri.beads
		print("COURSE total=%.1f start=%.1f gates=%s door=%.1f heart=%s speed=%.0f step=%d beads=%d big=%d strings=%d bubbles=%d lumps=%d" % [
			lvl.path.total, lvl.path.progress_at(lvl.player.global_position), ",".join(gs), float(peri._cardia.get("prog", -1.0)), ",".join(hz),
			peri.speed, peri.step, b.count if b != null else 0, b.big_count if b != null else 0, b.strings.size() if b != null else 0,
			peri.bubbles.size(), peri.lumps.size()])
		if b != null:
			b.taken.connect(func(it: Dictionary):
				var pp: float = lvl.path.progress_at(lvl.player.global_position)
				print("PICK t=%5.2f m=%.1f side=%.1f ship=%.2f big=%s n=%d" % [_t, it["m"], it["side"], peri._side_of(lvl.player.global_position, pp), it["big"], b.got + b.big_got]))
	_bead_stats.step(dt, lvl)



## --cam-log：しょくどうの カメラの 合格の 数（はかるのは tests/bead_view.gd。smoke.gd と 同じ もの）
func _cam_step(t: float, lvl) -> void:
	var peri = lvl.get("peristalsis")
	if peri == null or lvl.finished:
		return
	if _cam_view == null:
		_cam_view = BeadView.new()
	var cam: Camera3D = lvl.get_viewport().get_camera_3d()
	# わ・ふくらみとの すきまは 毎コマ（1 秒ごとの コマの あいだに 入って 出る ことが ある）
	_cam_sum["ring_min"] = minf(_cam_sum["ring_min"], _cam_view.ring_gap(peri, cam.global_position))
	_cam_sum["pad_min"] = minf(_cam_sum["pad_min"], _cam_view.pad_gap(peri, cam.global_position))
	if t < _cam_next:
		return
	_cam_next += 1.0
	var f: Dictionary = _cam_view.frame(lvl)
	var pp: float = lvl.path.progress_at(lvl.player.global_position)
	var counted: bool = peri.riding and (lvl.camera.ride > 0.99 or peri.wave_cam == 0.0)
	print("CAMV t=%5.2f m=%5.1f side=%5.2f ship_top=%.0f y1s=%.0f above=%.0f span=%.0f vis=%d next_px=%.0f ring=%.2f pad=%.2f%s" % [t, pp, peri._side_of(lvl.player.global_position, pp),
		f["ship_top"], f["y_1s"], f["above"], f["span"], f["visible"], f["next_px"], f["ring"], f["pad"], "" if counted else " (not counted)"])
	if counted:
		_cam_sum["frames"] += 1
		if f["y_1s"] != INF:
			_cam_sum["above_min"] = minf(_cam_sum["above_min"], f["above"])
		_cam_sum["span_min"] = minf(_cam_sum["span_min"], f["span"])
		if int(f["visible"]) >= 3:
			_cam_sum["vis3"] += 1


## --slow：しょくどうの おそい 子（tests/slow_pilot.gd。テストの _check_eso_players と 同じ もの）
const SlowPilot := preload("res://tests/slow_pilot.gd")
var _slow_pilot: SlowPilot = null

func _slow_step(lvl, _p) -> void:
	if _slow_pilot == null:
		_slow_pilot = SlowPilot.new(_seed if _seed >= 0 else 1)
	_slow_pilot.step(lvl, get_physics_process_delta_time())


# ---------------------------------------------------------------- --view-log（はじめの 画面の まとの 大きさ）
const ViewBox := preload("res://tests/view_box.gd")
var _view_log := 0.0
var _guide_seen := false   # --guide-seen
var _view_next := 0.0
var _view_best := {}
var _view_hud := ""
var _view_sec56 := {}   # 画面の 中・札の 下で ない・船に かからない・56 px いじょうの まとが いた 秒（種類ごと）


func _view_step(t: float, lvl) -> void:
	var items: Array = ViewBox.targets(lvl, ["pylori", "wallcell"])
	var hs := str(Game.hud.hud_rects())
	if hs != _view_hud:
		_view_hud = hs
		print("VIEW HUD t=%5.2f %s ship=%s" % [t, hs, Game.hud.ship_rect()])
	var ok := {}
	for it in items:
		if it["clear"] and float(it["px"]) > float(_view_best.get(it["kind"], [0.0])[0]):
			_view_best[it["kind"]] = [float(it["px"]), t, it["name"]]
		if it["clear"] and float(it["px"]) >= 56.0:
			ok[it["kind"]] = true
	for k in ok:
		_view_sec56[k] = float(_view_sec56.get(k, 0.0)) + get_physics_process_delta_time()
	if t >= _view_next:
		_view_next = t + 0.5
		for it in items:
			print(ViewBox.line(t, it))


# ---------------------------------------------------------------- --barrier-shots
var _bar_shots := false
var _bar_go := 3.2
var _bar_due: Array = [[0.2, "start_0.20"], [0.45, "start_0.45"], [0.75, "start_0.75"], [1.1, "start_1.10"]]   # [秒, なまえ]
var _bar_placed := false
var _bar_n := -1
var _bar_in := -1.0
var _bar_next := 0.0
var _bar_hooked := false
var _bar_prev: Image = null

func _bar_shot(name: String) -> void:
	if _out == "":
		return
	await RenderingServer.frame_post_draw
	var file := _out.path_join("bar_%s.png" % name)
	get_viewport().get_texture().get_image().save_png(file)
	print("saved " + file)


func _bar_step(t: float, lvl, p) -> void:
	if not _bar_hooked:
		_bar_hooked = true
		_bar_n = p.barriers
		lvl.barrier_changed.connect(func(n: int, why: String): print("BARRIER t=%.2f n=%d why=%s" % [_t, n, why]))
		Game.said.connect(func(text: String):
			if text == lvl.BARRIER_SAVED_SAY:
				_bar_due.append([_t + 0.3, "say"]))
	# いけへ：スタートに いちばん 近い いけの ふちの 2.5 m 手前に、いけへ 向けて 置く
	if not _bar_placed and t >= _bar_go:
		_bar_placed = true
		var best: HazardPool = null
		for n in lvl.get_children():
			if n is HazardPool and (best == null or (n.global_position - lvl.spawn_point).length() < (best.global_position - lvl.spawn_point).length()):
				best = n
		if best != null:
			var d: Vector3 = lvl.spawn_point - best.global_position
			d.y = 0.0
			d = d.normalized()
			p.global_position = best.global_position + d * (best.radius + 2.5) + Vector3.UP * 1.2
			p.velocity = Vector3.ZERO
			p.heading = -d
			lvl.camera.snap_to_target()
			print("BARRIER PLACE t=%.2f pool r=%.1f" % [t, best.radius])
	if p.pool_time > 0.0 and _bar_in < 0.0:
		_bar_in = t
		_bar_due.append([t + 0.5, "pool_0.50"])
	# つかう 1 コマ 前の 絵：いけの 中に いる あいだ 毎コマ 画面を とって おき、かずが へった コマに 書き出す
	if _out != "" and _bar_in >= 0.0 and p.barriers == _bar_n and p.barriers > 0 and p.pool_time > 0.8:
		await RenderingServer.frame_post_draw
		_bar_prev = get_viewport().get_texture().get_image()
	if p.barriers < _bar_n:
		if _bar_prev != null and _out != "":
			_bar_prev.save_png(_out.path_join("bar_use_before.png"))
			_bar_prev = null
		for q in [[0.05, "use_0.05"], [0.2, "use_0.20"], [0.45, "use_0.45"], [1.0, "use_1.00"]]:
			_bar_due.append([t + float(q[0]), "%s_left%d" % [q[1], p.barriers]])
	_bar_n = p.barriers
	for q in _bar_due.duplicate():
		# はじめの ひと場面の 絵は 場面の 秒（lvl.elapsed）で（場所だけの ときは はじまって 0.5 秒 まって から ここへ 来る：--episode=ep02:2 で）
		var now: float = lvl.elapsed if String(q[1]).begins_with("start_") else t
		if now >= float(q[0]) - 0.0001:
			_bar_due.erase(q)
			await _bar_shot(String(q[1]))
	if t >= _bar_next:
		_bar_next = t + 0.25
		var sb: ShipBarrier = ShipBarrier.of(p, false)
		var hud = Game.hud
		var rects: Dictionary = hud.hud_rects()
		var ring := Rect2()
		var cam := get_viewport().get_camera_3d()
		if sb != null and sb.count() > 0 and cam != null:
			var rn: MeshInstance3D = sb.get_node_or_null("Ring%d" % sb.count())
			if rn != null:
				var tm := rn.mesh as TorusMesh
				var r := (tm.inner_radius + tm.outer_radius) * 0.5
				for i in 24:
					var a := TAU * i / 24.0
					var pp := cam.unproject_position(rn.global_transform * Vector3(cos(a) * r, 0.0, sin(a) * r))
					ring = Rect2(pp, Vector2.ZERO) if i == 0 else ring.expand(pp)
		var sr: Rect2 = hud.ship_rect()
		print("BARV t=%.2f rings=%d open=%.2f ring=%.0fx%.0f ship=%.0fx%.0f box=%s hearts=%d" % [t, sb.count() if sb != null else 0, sb.openness() if sb != null else 0.0,
			ring.size.x, ring.size.y, sr.size.x, sr.size.y, str(rects.get("barrier", "-")), p.hearts])
