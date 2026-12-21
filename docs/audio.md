# 音楽（BGM と ジングル）と 効果音

効果音は さいごの 章「[効果音](#効果音)」（`tools/sfx/`）。

ゲームの 音楽は 全部 `tools/music/`（Python）で 楽譜から 作る。人が 聞いて 確かめる 前に、
つなぎ目・音量・ピーク・長さ・ファイルの 大きさを 機械で はかり、楽譜も 読んで 確かめる。

- 置き場所：`godot/assets/audio/bgm_<名前>.ogg`（ループ）、`jingle_<名前>.ogg`（1 回だけ）、
  `clear.wav`（場面クリア。モノラル 16 bit）。それぞれ Godot の `.import` も 作る。
- 楽譜：`tools/music/tracks/<名前>.py`（1 曲 1 ファイル）。お手本は `tracks/bgm_title.py`
  （先頭の コメントに 形式・調・和音・モチーフの 場所）。6/8 の 小さな 例は `tracks/_demo_68.py`、
  ループしない 短い 曲の 例は `tracks/_demo_jingle.py`（`_` で 始まる 名前は 例。ゲームには 入らない）。
- 共通の モチーフ：`tools/music/motif.py`（2 小節・7 音。ハ長調で C G F E | D E G）。
- 作業用の ファイル（WAV・パートごとの 音・MIDI・図・報告）は `tools/music/out/<名前>/`。
  コミットしない（`.gitignore` 済み）。

## 作りなおす

必要な もの（Ubuntu / Debian）：

```bash
sudo apt install fluidsynth musescore-general-soundfont ffmpeg
python3 -m venv ~/music-venv
~/music-venv/bin/pip install mido numpy scipy soundfile pyloudnorm matplotlib
```

リポジトリの 一番上で：

```bash
~/music-venv/bin/python -m tools.music build bgm_title     # 1 曲（書き出して すぐ 確認も する）
~/music-venv/bin/python -m tools.music build               # 全部
~/music-venv/bin/python -m tools.music check [名前...]      # 確認だけ（MUSIC: OK か 失敗の 一覧）
~/music-venv/bin/python -m tools.music seamtest bgm_title   # つなぎ目の 確認が 壊れた ループを 見ぬく ことを 示す
GODOT=/path/to/Godot_v4.7 ~/music-venv/bin/python -m tools.music godot   # Godot で ループ再生を 確かめる
~/music-venv/bin/python -m tools.music table               # この 文書の 表を 書きなおす
```

同じ 入力からは いつも 同じ 音が できる（人間らしい ゆれも 曲名と パート名から 決まる 乱数。
`bgm_title` を 2 回 作って WAV・OGG・パートの 音が バイト単位で 同じ ことを 確かめた）。ただし 道具の 版が 同じ とき：
FluidSynth 2.3.4・ffmpeg 6.1.1（libvorbis 1.3.7）・musescore-general-soundfont 0.2.1（Ubuntu 24.04 の apt）で 確かめた。
版が ちがうと バイトは 変わる ことが ある（確認の 数字は 大きくは 変わらない はず。はかって いない）。

### 音色（サウンドフォント）

`/usr/share/sounds/sf3/MuseScore_General_Full.sf3`（apt の `musescore-general-soundfont`）。
ライセンスは MIT（一部 パブリックドメイン・CC0。全文は
`/usr/share/doc/musescore-general-soundfont/copyright`）。86 MB あるので コミットしない。
別の 場所に ある ときは 環境変数 `MUSIC_SOUNDFONT` で 指す。音は 書き出した OGG / WAV を コミットする。

## しくみ

1. `score.py` で 曲を 書く（小節・拍・和音記号・音階の 度数・パターン・アルペジオ・ドラムの 譜・
   強弱の 曲線・CC 11 の ふくらみ）。
2. `render.py` が スウィング・ゆれ（タイミング：ふつうの パートは 6 ms の ゆれ（2.5 倍で 切る）、打楽器は 2 ms
   （1.5 倍で 切る）。バスドラムと クラッシュ（`STEADY_DRUMS`）は ずらさない。強さ ±4）・
   アーティキュレーションを 付けて MIDI に し、FluidSynth で **パートごとに** 44.1 kHz ステレオで 鳴らす
   （FluidSynth の リバーブと コーラスは 切る）。
3. パートごとに 部屋の 響き（seed つきで 作った 小さな 部屋の インパルス応答。200 Hz 以下は 響かせない）を
   送りの 量だけ 足して 混ぜる。
4. **ループの つなぎ目**：1 周 ぶん と その あとの 響き（4 秒）を 鳴らし、最後の 小節の あとの 響きを
   曲の 頭に 重ねる。2 周 続けて 鳴らして 2 周目を 切り出すのと 同じ 中身だが、サンプル単位で ぴったり 合う。
   - 2 周目を 切り出す やりかたも 試した（`MUSIC_LOOP_METHOD=twopass`）。FluidSynth の MIDI プレーヤーは
     音の 出だしを 64 サンプルの 区切りに、ミリ秒単位の 時計で 合わせるので、2 周目が 1 周目より 最大 63 サンプル
     ずれ、つなぎ目で 響きの 位相が 合わない。前の はかりかた（上限 3）で 7.2 に なって 失敗し、重ねる やりかたでは 0.5 だった
     （はかりかたは その あと 変えた。下の「確認」。今の ループは 0.2〜0.3 ほど）。
   - ループは 1 拍目の 32 サンプル 前から 始まる（つなぎ目が 打楽器の 最初の 1 サンプルに かからないように）。
5. マスター：30 Hz の ハイパス、ゆるい リミッター（先読み、60 ms で 戻る）、音量を そろえる
   （ループ −18 LUFS、短い 曲 −16 LUFS）、トゥルーピークは −2.0 dBTP を ねらう（確認の 上限は −1.5）。
   ループは 輪のまま 処理する（ハイパスも リミッターも つなぎ目を またいで 続く）。
6. 短い 曲（ループしない もの）は おわりの 0.3 秒を なめらかに 消す（二乗余弦。`SHORT_FADE_S`）。
7. 書き出し：作業用 WAV（16 bit）、コミットする OGG（Vorbis `-q:a 2`。ビットが 毎回 同じに なる 設定）、
   Godot の `.import`（ループは `loop=true`、短い 曲は `false`）。`clear.wav` は モノラル 16 bit で、
   今の `.import` を そのまま 使う。
   - ループの OGG：エンコーダーは 曲の おわりの あとを 知らないので、最後の ブロックに 誤差が 出て、つなぎ目で
     プチっと なる（`bgm_clinic`・`bgm_spark` の OGG で はかった。WAV では 出なかった）。そこで ループの あとに
     頭の 4096 サンプル（`OGG_LOOP_EXTRA`）を つけて エンコードし、その ぶんだけの パケットを `tools/music/oggtrim.py` で
     取りのぞいて、さいごの ページの 長さ（グラニュール位置）を ループの 長さに する。oggtrim が わからない 形の
     ストリームだと（ValueError）、つけたし なしで ふつうに エンコードしなおす（報告に 出る）。
   - 戻した OGG の トゥルーピークが −1.6 dBTP（`OGG_TP_MAX`）を こえたら、その ぶん（＋0.2 dB）マスターを 下げて
     もう一度 エンコードする（Vorbis は リミッターの 上限を 少し こえる）。この とき パートごとの 音
     （`out/<名前>/stems/`）と `broken_loop.wav` は 下げない（くらべるのは パートどうしの 比だけ なので 確認は 変わらない）。

1 曲の build は **その 曲の ファイルだけ** 書く（OGG・`.import`・`tools/music/out/<名前>/`）。一時ファイル
（MIDI・パートの WAV・エンコード中の OGG）は `tools/music/out/<名前>/tmp/` に 置き、できあがったら 置きかえる
（`godot/assets/audio/` に 書きかけの ファイルを 残さない。`.import` だけは 同じ フォルダの `*.tmp`、`.gitignore` 済み）。この 文書の 表は `table` だけが 書く。何人かが 同時に
別の 曲を build しても ぶつからない。

## 確認（`python -m tools.music check`）

**失敗に なる もの**（プレイヤーが 聞く ものを 守る）

| 項目 | 内容 |
|---|---|
| つなぎ目 | つなぎ目の 前 50 ms で 線形予測（24 次）を 作り、あとの 4 サンプルの 予測誤差を、前 200 ms の 誤差の 中央値の 6 倍と くらべる（2 倍まで。`SEAM_CLICK_MAX`）。前後 2 ms の 音量が 10 dB 以上 落ちない（頭に 響きが ない＝1 周目を 使った）。最後の 小節の 打楽器が、ファイルの おわりから 数えた 拍に ±3 ms で のる（`SEAM_TIMING_MS`。切る 場所が ずれて いない）。OGG を 戻した ものも 同じく はかる（タイミング 以外）。`seamtest` で、作った ループと 戻した OGG は 通り、1 周目を 使って 1000 サンプル 短い もの・200／1000／5000 サンプル 短く 切った もの・頭を 20 ms 削った ものは 落ちる ことを 示す |
| ピーク | トゥルーピーク（4 倍 オーバーサンプル）−1.5 dBTP 以下。WAV と、OGG を 戻した もの の 両方 |
| 音量 | 目標 ±0.5 LU（ループ −18、短い 曲 −16。モノラルは 両方の スピーカーで 鳴らした ものとして はかる） |
| 無音 | ループの 中に 0.4 秒より 長い デジタル無音が ない |
| 長さ | 小節数 × 拍 × テンポ（MIDI の 整数テンポ）から 決まる サンプル数と ぴったり 同じ |
| OGG | OGG を 戻した 長さが WAV と サンプル単位で 同じ |
| ステレオ | 左右の 差が 中央より 40 dB 以上 小さく ない（clear.wav は モノラルで よい） |
| 直流 | 平均値 0.002 以下 |
| 帯域 | 250 Hz 未満 ≤ 85 %、250 Hz〜4 kHz ≥ 8 %、4 kHz 以上 0.2〜35 % |
| 大きさ | ループ 1 秒 あたり 12,000 バイト まで、短い OGG 90,000、clear.wav 330,000、全部で 8,000,000 バイト まで |
| 作りなおし | 楽譜が 前の build の あとで 変わって いたら 失敗（もう一度 build する） |

**注意（報告に 出る もの。わざと なら そのまま で よい）**：音階にも 和音にも ない 音（`*` で 「わざと」）、
強拍の メロディーが 和音の 音で ない、メロディーと 短 2 度・短 9 度で 8 分音符 以上 重なる、
強拍の ベースが 和音の 外、楽器の 実際の 音域の 外、メロディーの 音域（19 半音 まで・C7 まで）、
前の 小節と 全く 同じ 小節、部分ごとの 1 小節 あたりの 音の 数（うすい・あつい の 交代）、
強さの ばらつき、メロディーより 大きい 伴奏パート（部分ごと、LUFS）、2〜5 kHz・250 Hz 以下・60 Hz 以下の 割合。

図（`tools/music/out/<名前>/`）：`roll.png`（ピアノロール。パートごとの 色、小節線、部分の 名前、和音記号。
メロディーは 黒い ふち）、`spectrogram.png`、`seam.png`（つなぎ目の 前後 15 ms・60 サンプル・3 秒の 音量）。

## ゲームの 中で（Godot）

`godot/src/autoload/sfx.gd`（`Sfx`）が 鳴らす。

| どこ | 曲 | 決める ところ |
|---|---|---|
| タイトル・カルテえらび・ずかん・エンディング | `bgm_title` | `game.gd`（`show_title` など。前からの `Sfx.play_bgm("bgm_title")`） |
| そうだん・よそう・あとの はなし・体に はいる／でる 画面 | `bgm_clinic` | フェーズ（`Sfx.PHASE_MUSIC`） |
| カルテと クイズ | `bgm_karte` | フェーズ `karte` |
| 場面（場所） | 場所の `"bgm"`（`stage_db.gd`） | `Game._start_level()` → `Sfx.stage_music()` |
| ボスの いる 場面（ミッションに `"type": "boss"`） | `bgm_boss` | `Sfx.stage_music()` |
| みちの ちず（フェーズ `hop`） | 鳴って いる 曲の まま：ふつうの 場面の あとは `bgm_clinic`（あとの はなしで 変わる）、あとの はなしが 無い 場面（とおりみちなど）の あとは 通って きた 場所の 曲 | `PHASE_MUSIC` に 書かない |
| 体に はいる／でる 画面 | `jingle_enter`／`jingle_exit`（音楽の 上に） | `Sfx.PHASE_JINGLE` |
| カルテ「かいけつ！」 | `jingle_karte` | `karte.gd` の `_show_solved()` |
| 場面クリア・エンディング | `clear.wav` | `Sfx.play("clear")`（短い 曲として 鳴らす） |

場所の 曲：くち `bgm_mouth`、しょくどう・けっかん `bgm_tube`、い（胃）・しょうちょう `bgm_tummy`、しんぞう（みぎ・ひだり）`bgm_pump`、
はい（肺。ボスが いない とき）・はな `bgm_air`、のう `bgm_spark`。とおりみち（`"pass": true`）も 場所の 曲。

- フェーズは `Game.phase_changed` → `Sfx.on_phase()`（`game.gd` の `_ready` で つなぐ）。`PHASE_MUSIC` に ない フェーズ
  （`scene`・`hop`・しらない 名前）は 今の 曲の まま で、エラーに しない。
- 曲の 切りかえ：2 つの プレーヤーで 0.6 秒の 等パワーの クロスフェード。同じ 曲なら 何も しない（はじめから に もどらない）。
  消えて いく とちゅうの 曲を また 呼ぶと（A → B → A を 0.6 秒の うちに、`stop_bgm()` の すぐ あとに 同じ 曲）、
  はじめから に せず、その 位置から 大きく もどす。
- カルテを 始める とき（`Game.start_episode()`）は `bgm_clinic` に する（そうだんと 同じ 曲なので そうだんでは 変わらない）。
  1 フレームに 2 回 曲を 変えると、プレーヤーが 2 つ しか ないので 消えて いく 曲が ぷつっと 止まる
  （前は ここで `bgm_title` に して いて、カルテから「つぎの カルテへ」で カルテの 曲が 止まった。
  「つづきから」で あとの はなしが 無い 場面から 入ると みちの ちずで タイトルの 曲が 鳴った）。
- 短い 曲（`jingle_*`・`clear`）：`Sfx.play_short()`（`Sfx.play()` で 呼んでも ここへ 来る）。鳴って いる あいだ
  音楽を 24 dB 下げる（0.12 秒で 下げ、0.6 秒で もどす。短い 曲は ハ長調で、場所の 曲とは 調が ちがう。
  少し 下げるだけだと 2 つの 曲が 同時に 聞こえて にごるので、ほとんど 聞こえない ところまで 下げる）。
- 音量：音楽 −5 dB（`MUSIC_DB`）、短い 曲 0 dB。はかった 値：曲は −18 LUFS（短い 曲 −16）。−5 dB で 音楽は
  平均 −23 LUFS（0.4 秒の 大きさの 山で −18〜−19）に なる。効果音は 3 つの 大きさ（0.4 秒の 大きさの 山で −16・−12・−9 LUFS。
  「効果音」の 章）で、どれも 音楽の 大きい 所の 上で 聞こえる ことを はかって ある（`python -m tools.sfx report`）。
- 音楽は 覚えておかない：鳴らして いる 曲と 消えて いく とちゅうの 曲だけを 持ち、消えきったら `stream = null` で 手ばなす。
  効果音（小さい WAV）は 覚えておく。
- テスト（`godot/tests/smoke.gd` の `_check_music`・`_check_phase_music`）：ゲームが 呼ぶ 曲の 名前を 全部 あつめ
  （場所の `"bgm"`・ボス・全カルテの 全場面・`PHASE_MUSIC`・`PHASE_JINGLE`・`src` の 中に 文字で 書いた `play_bgm("…")`／`Sfx.play("jingle_…")`）、
  ファイルが ある・ループは `loop=true`・短い 曲は ループしない・古い `bgm_*.wav` が ない・しらない フェーズで 曲が 変わらない、を 見る。
  全カルテを 通す とき、フェーズごとと 場所ごとに 曲の 名前と、その ファイルが 本当に 鳴って いるかを 見る。くらべる 名前は
  テストに 文字で 書いて ある（`PHASE_WANT`。`PHASE_MUSIC` を 写さない）。場面は 場所の `"bgm"`（ボスの いる 場面は `bgm_boss`）、
  みちの ちずは タイトルの 曲で ない こと。`_check_music_changes` は A → B → A・`stop_bgm()` の あと 同じ 曲・
  カルテ →「つぎの カルテへ」（カルテの 曲が 止まらず 消えて いく）・あとの はなしが 無い 場面からの「つづきから」を 見る。

## ブラウザ版（Web）での 鳴らし方

Godot 4.7 の 文書（Exporting for the Web → Audio playback）と ソース（`servers/audio/audio_server.cpp`、
`platform/web/audio_driver_web.cpp`、`platform/web/js/libs/library_godot_audio.js`、`scene/audio/audio_stream_player_internal.cpp`）で 調べた こと：

- 4.3 から ブラウザ版の 既定は **Sample** 再生（Web Audio の AudioBuffer で 鳴らす）。スレッドなしの 書き出しでも 遅れが 小さいが、
  バスの エフェクトなどは 使えない。プレーヤーの `playback_type` か 設定 `audio/general/default_playback_type.web` で **Stream**
  （Godot 自身が 混ぜる）に できる。スレッドなしでは Stream の 遅れが 大きく なる。
- Sample 再生では、ストリームを はじめて 鳴らす ときに `AudioDriverWeb::register_sample()` が **曲を 丸ごと ほどいて**
  （`mix()` で 全部の サンプルを 作る。メインスレッド）、float の 配列で JavaScript に わたす。60 秒の ステレオで 約 21 MB。
  この 登録を はずす `unregister_stream_as_sample()` は エンジンの どこからも 呼ばれず、GDScript からも 呼べない。
  登録の キーは ストリームの インスタンス ID なので、手ばなして 読みなおすと もう 1 つ 登録される。
- Stream 再生（スレッドなし）は、AudioWorklet が 読んだ ぶんだけ メインスレッドが 混ぜて 送る。リングバッファの 長さは
  `audio/driver/output_latency`（ミリ秒）× 44.1 kHz の 2 の べき。メインスレッドが その 長さより 長く 止まると とぎれる。

そこで：**音楽（ループと 短い 曲）の プレーヤーだけ `PLAYBACK_TYPE_STREAM`**、効果音は 既定の Sample（遅れが 小さい）。
`project.godot` の `audio/driver/output_latency.web=500`（バッファ 16384 フレーム ＝ 約 370 ms。音楽は 遅れても こまらない。
Sample の 効果音は この 設定を 通らない）。

はかった 結果（headless Chromium ＋ SwiftShader。ふだんの 1 フレームが 83〜117 ms と 遅い 環境。destination の 前に
AudioWorklet を はさんで 128 フレームごとの 音の 大きさを 記録。くわしい 数字は 2026-11-24 の 記録）：

| | Sample 再生（既定の まま） | Stream、latency 250 | **Stream、latency 500（採用）** |
|---|---|---|---|
| ループの つなぎ目（`bgm_title` 68.57 秒） | **140 ms の 無音** | すきま なし（前後 1 秒の 10 ms ごとの 最小 −32 dBFS） | すきま なし（最小 −32.5 dBFS） |
| 1 周 71.6 秒の 間の とぎれ（10 ms ごと −60 dBFS 未満。楽譜の 休み 57.0 秒を 除く） | 52.6 秒に 130 ms | 10 ms が 3 回 | **なし** |
| 曲を 変えた あと 1.5 秒の いちばん 長い フレーム | 233〜433 ms（毎回 ほどく） | 83〜117 ms | 83〜133 ms（ふだんと 同じ） |
| メモリ（Chromium 全体の PSS） | 830 → 990 MB（3 周で +160 MB） | 574 → 621 MB（3 周） | 10 周 50 回 切りかえて 540〜694 MB を 上下（ふえつづけない）。wasm 67 MB の まま、JS ヒープ 14〜20 MB |

ブラウザの 確かめは `URL?musictest` の ときだけ 使える `window.godotMusic(name)`（`sfx.gd` の `_web_test_hook`）で 曲を 回す。

## 聞く ページ（ダッシュボードの「おとを きく」）

CI が ffmpeg を 入れて（失敗しても 先へ 進む）、`tools/music_site.sh _site/music` で 曲を 写し（ffmpeg が あれば MP3 も 作る。
無ければ OGG だけ。古い iPhone の Safari は OGG Vorbis を 鳴らせないので MP3 が 要る）、
`tools/build_dashboard.py --music-dir _site/music` が 1 曲 1 つの プレーヤー（名前・どこで 鳴るか・調・テンポ・秒）を 出す。
プレーヤーには OGG と（あれば）MP3 の 両方を 書き、ブラウザが どちらも 鳴らせない とき・ファイルが 読めない ときは
「この ブラウザでは 鳴らせません…」の 文に かわる。1 つ 鳴らすと ほかは 止まる。`tools/run_tests.sh` の ダッシュボードの
試し作りも `--music-dir godot/assets/audio` で この 部分を 通す（ここで こけても ダッシュボードは 出る：「いまは 出せません」）。
ループの 曲には「つなぎ目の 前から」（おわりの 4 秒 前から 鳴らす）。どこで 鳴るかの 文は `build_dashboard.py` の
`MUSIC_SCREENS`／`MUSIC_AFTER` と `stage_db.gd` の `"bgm"`。手元で 見る ときは Range に こたえる サーバーで 出す
（`python3 -m http.server` は Range に こたえないので、シークと「つなぎ目の 前から」が 効かない）。

## 曲の 一覧

<!-- music-table:start (python -m tools.music table) -->

| name | where | tempo | metre | key | bars | seconds | LUFS | true peak (dBTP) | bytes |
|---|---|---|---|---|---|---|---|---|---|
| bgm_air | lungs (no boss), nose | 66 | 6/8 | E major | 32 | 58.18 | -18.0 | -2.0 | 633,092 |
| bgm_boss | scenes with a boss | 138 | 4/4 | D minor | 32 | 55.65 | -18.1 | -4.3 | 576,353 |
| bgm_clinic | consult, guess, the talk after a scene | 84 | 4/4 | F major | 24 | 68.57 | -18.0 | -1.9 | 745,431 |
| bgm_karte | karte and quiz | 92 | 4/4 | G major | 24 | 62.61 | -18.0 | -4.2 | 641,085 |
| bgm_mouth | mouth | 120 | 4/4 | D major | 32 | 64.00 | -18.1 | -2.0 | 712,437 |
| bgm_pump | heart (right and left) | 116 | 4/4 | Eb major | 32 | 66.21 | -18.0 | -3.8 | 717,123 |
| bgm_spark | brain | 108 | 4/4 | Bb lydian | 28 | 62.22 | -18.0 | -1.6 | 673,368 |
| bgm_title | title, episode select, picture book, ending | 112 | 4/4 | C major | 32 | 68.57 | -18.0 | -3.6 | 736,328 |
| bgm_tube | esophagus, blood vessel | 132 | 4/4 | A major | 32 | 58.18 | -18.0 | -5.3 | 651,365 |
| bgm_tummy | stomach, small intestine | 100 | 4/4 | G dorian | 24 | 57.60 | -18.0 | -2.8 | 660,278 |
| clear | scene clear | 160 | 4/4 | C major | 2 | 3.40 | -16.0 | -5.5 | 299,924 |
| jingle_enter | enter-the-body screen | 138 | 4/4 | C major | 2 | 3.98 | -16.0 | -5.2 | 46,596 |
| jingle_exit | leave-the-body screen | 138 | 4/4 | C major | 2 | 3.98 | -16.0 | -5.0 | 43,460 |
| jingle_karte | karte complete | 92 | 4/4 | G major | 1 | 3.31 | -16.0 | -5.5 | 36,776 |

All music files in godot/assets/audio: 7,173,616 bytes (budget 8,000,000).

<!-- music-table:end -->

# 効果音

効果音（44 こ）は 全部 `tools/sfx/`（Python）で、1 つ 1 ファイルの レシピから 作る。前は numpy の サイン波・矩形波・ノイズの
ビープ（22 kHz、`tools/gen_audio.py`。消した）で、新しい 音楽の となりで 安っぽく 聞こえた。いまは 音楽と 同じ 音色
（MuseScore General を FluidSynth で。設定も 同じ）と、その となりに なじむ ように 作った 合成の 音（すべる サイン・こした ノイズ・
やわらかい クリック）を 重ねて いる。だれも 耳で 聞けない ので、音は レシピを 読んで、はかって、図を 見て 確かめる。
よしあしは 持ち主が ダッシュボードの「おとを きく」→「こうかおん」で 聞いて きめる。

- レシピ：`tools/sfx/cues/<名前>.py`。先頭の 説明に 3 つの 層（はじまり transient・からだ body・のこり tail）と 音の 名前。
  `WHEN`（いつ 鳴るか。ダッシュボードに 出る）・`GROUP`・`LEVEL`・`MAX_S`・`ACTION`・`PITCH`（呼ぶ がわの ピッチの はば）・
  `NOTES`・`WHERE` と `make()`。
- 道具：`kit.py`（音色の 音 `inst()`・打楽器 `drum()`・すべる サイン `tone()`・ノイズ `noise()`／`sweep_noise()`・
  音楽と 同じ 部屋の 響き `room()`・仕上げ `finish()`）、`measure.py`（はかりかた）、`check.py`（きまり）、`table.py`（下の 表）、
  `report.py`（音楽の 上での 聞こえ・ピッチの はば・聞きわけ）、`pictures.py`（図）、`calls.py`（ゲームの どこで 鳴らすか）。
- 仕上げ（`finish()`）：40 Hz の ハイパス（直流を のこさない）、頭の 無音を 切る（はじめの 音は 1 ミリ秒 以内）、
  大きさを その 音の 大きさに あわせる、先読みの リミッターで トゥルーピークを 大きさごとの 天井（soft −6・mid −3・big −1.2 dBTP）
  以下に（くりかえして 大きさが 合うまで）、さいごに −50 dBFS を
  下まわってから 12 ms で 切り、20 ms の 二乗余弦で 0 へ。44.1 kHz・16 bit・モノラルの WAV。
- 作業用の ファイル（音色の 書き出しの キャッシュ）は `tools/sfx/out/`。コミットしない（`.gitignore` 済み）。
- `tools/sfx/built.json`：レシピ（と 道具）の ハッシュと 書き出した WAV の md5。`check` が レシピを 直したのに
  作りなおして いない・WAV を 手で かえた を 見つける。

## 作りなおす・確かめる

音楽と 同じ もの（FluidSynth・MuseScore General・ffmpeg と `~/music-venv`。上の「作りなおす」）で：

```bash
~/music-venv/bin/python -m tools.sfx build [名前...]   # WAV（と あたらしい 名前の .import）を 書いて、確認も する
~/music-venv/bin/python -m tools.sfx check             # SFX: OK か 失敗の 一覧
~/music-venv/bin/python -m tools.sfx table             # この 文書の 表を 書きなおす
~/music-venv/bin/python -m tools.sfx report <フォルダ>  # 音楽の 上での 聞こえ・ピッチの はば・聞きわけ（report.md）
~/music-venv/bin/python -m tools.sfx sheet             # docs/screenshots/sfx_before_after.png（前の 音を 上に、新しい 音を 下に）
```

同じ 入力からは 同じ バイト（キャッシュを 消して 全部 作りなおし、33 こ すべて md5 が 同じ ことを 確かめた（そのときの 33 こ。あとから 足した しょくどうと 口と みちの ちずの 7 こ `gulp` `heartbeat` `gate_lit` `slip` `bubble_bump` `saliva` `stamp` と、1 話の 大きい むしばきんの `peek_out`、3 話の おわりの ひと場面の `gang_appear` `zen_ram` `gang_clear` は 1 こずつ build して check を 通した）。
道具の 版は 音楽と 同じ 注意）。全部で 4 分ほど（ほとんどが FluidSynth の 起動。2 回目からは キャッシュで 数秒）。

## 音の ことば

| こと | 形 | 例 |
|---|---|---|
| いい こと | 上がって ひびく（5 度・オクターブ・和音を 上へ）。マリンバ・チェレスタ・ハープ・ピチカート・カリンバ・ビブラフォン・グロッケン | `collect` `cheer` `heal` `checkpoint` `deliver` `card_found` `valve_pass` `wave_catch` `zen_ram`（ぜんだまきんの たいあたり：まるい「ぼいん」と 4 度 上がる マリンバ。はっけっきゅうの `ally_hit` より やわらかい） `gang_clear`（しょうちょうの おわり：おいはらいおえた。ミッションの 音より 大きく、クリアの 曲より 小さい） |
| 大きな できごと | 共通の モチーフ（C G F E \| D E G）を つかった 短い ふし。ハ長調（めったに 鳴らない ので 場所の 調と ちがっても よい） | `mission`（1 小節め）・`quiz_ok`（2 小節め → C）・`goal_open`（グリッサンド → C から G へ とぶ） |
| 「そっちじゃ ない」 | 短く・やわらかく・ひくめ。ブザーに しない | `locked`（木の ノック 2 回）・`wrong`（ピチカートで 3 度 下がる）・`guess_no`（カリンバ 同じ 音 2 回：まちがいでは ない） |
| ちゅうい | いそいで いるが こわく ない：はやい 2 音の くりかえしと あわ | `acid_warn` |
| てきが 出て くる | まんがの 登場：コルクの「ぽん」と ファゴットが 下から すくい上げる「ぶおっ」、ピチカートの 2 音。こわく しない。場所の 調（口は ニ長調、しょうちょうは ト ドリア） | `peek_out` `gang_appear`（あくだまきんの むれ：コルクの「ぽん」3 つと ファゴットの「にゃにゃにゃ」） |
| いたい | まんがの「わぁ」：ゴムの「ぼよーん」（ばねの ゆれが おさまる）と ミュートの トランペットが 4 半音 さがる。ばつでは ない。「そっちじゃ ない」の 音（510〜590 Hz、木と はじく 音）より 高く 金管の 色（約 1000 Hz） | `hurt` |
| あたる・はじける | まるく はずむ：すべる サインと 木の 音、下がる | `hit` `pop` `defeat` `lump_bump` `ally_hit` |
| ボス | まんがの わるもの：チューバ・ファゴット・ミュートの トランペットの おどけた 曲げ。こわく しない | `boss_roar` `boss_weak` `boss_hit` `boss_block` `boss_down` |
| ボタン | ウッドブロックの「とっ」が 先に 立ち、12 ms あとに 小さい サインが すすむ は 上へ、もどる は 下へ すべる | `click` `back` |

- よく 鳴る 音（`shoot` は 1 秒に 3 回 鳴る ことも、`click` は ボタン ごと、`hit`・`collect` は つづけて）は 短く（0.25 秒 まで）、
  はじまりを やわらかく、耳に きつい 2〜5 kHz を すくなく（15 % まで）、音の 高さが のこらない（すべる・打楽器・ひらいた 5 度）。
- 小さい スピーカー（タブレット・ノートパソコン）でも 聞こえる ように、どの 音も 400 Hz より 上に 30 % 以上の 音を もつ
  （ひくい「どん」だけの 音は 小さい スピーカーでは ほとんど 鳴らない）。
- 呼ぶ がわが ピッチを 変える 音（`shoot` 0.95〜1.1、`collect` 0.95〜1.2、`hit` 0.9〜1.2、`defeat` 0.95〜1.1、`cheer` 1.0〜1.1、
  `click` 1.0〜1.1、`gate_*` 0.9〜1.2、`beep` 0.79〜1.33）は、いちばん 低い／高い ピッチでも きまりの 中に いる こと（長さ・大きさ・2〜5 kHz）を
  `check` が 見る。ちがう 音の ふりを する ために ピッチを 変えて いた ところは 本当の 音を 作った（`hit` 0.6 → `boss_block`、
  `cheer` 1.4 → `ally_hit`、`checkpoint` 1.3 → `valve_pass`、`heal` 1.15 → `wave_catch`、`pop` 0.75 → `lump_bump`、`locked` 1.2 → `acid_warn`）。
- しんけいパズルの `beep` は D6 の 1 本を `[0.7937, 0.8909, 1.0, 1.1892, 1.3348]` で 鳴らす：Bb5 C6 D6 F6 G6（のうの 曲 変ロ リディアの 五音音階。
  前の `0.8 + index * 0.12` は 音階に なって いなかった）。

## 3 つの 大きさ

大きさは 0.4 秒の 大きさの 山（BS.1770 の K 特性、0.4 秒の 窓を 1 サンプルずつ ずらす。モノラルは 両方の スピーカーで
鳴らした ものとして はかる ＝ 1 チャンネルより +3 dB）。

| 大きさ | LUFS | どの 音 |
|---|---|---|
| soft（よく 鳴る） | −16 ±1.5 | `shoot` `hit` `click` `back` `collect` `pop` `lump_bump` `boss_block` `gate_open` `gate_close` |
| mid（ふつうの しらせ） | −12 ±1.5 | のこり（いい こと・ちゅうい・ボスの ふつうの 音・画面） |
| big（大きな できごと） | −9 ±1.5 | `mission` `goal_open` `quiz_ok` `boss_down` |

- いちばん 小さい ものと 大きい ものの 差は 7 LU（8 まで）。トゥルーピークは −1.0 dBTP まで。そのうえ よく 鳴る 音ほど 天井を
  ひくく する（soft −6・mid −3・big −1.2 dBTP。`check` は ＋0.3 まで）：ゲームには マスターの リミッターが なく、同じ フレームに
  いくつも 鳴る ことが ある（あたって まだ たおれない ときは `projectile.gd` の `hit` と `enemy.gd` の `hit` 1.2 が 同時）。
  天井が −1.2 の ときは この 2 つが 重なって ＋4.5 dBTP（音が われる）、いまは −1.2 dBTP（ずれて 重なっても −0.1。音量 0.8 の 既定で −2.0）。
- 重ならない 音は レシピで 天井を 上げられる（`TP_CEIL`）。ボタン（`click` `back`）は 重ならないので −3 dBTP：
  ウッドブロックの はじまりを けずらない（リミッターが けずる 量 click 7.7 → 3.2 dB、back 6.2 → 3.7 dB）。
- はじまりの 形は レシピで 作り、リミッターに たよらない：みじかい 音を −16 LUFS に すると 山が 高く なるので、
  層を ずらす（`click` `back` の サインは 12 ms あと、`shoot` の しずくは 20 ms あと）・立ちあがりを ゆるめる（`shoot` 4 ms、`ally_hit` 25 ms）。
  いま リミッターが いちばん けずるのは `gate_close`（8.8 dB）・`pop`（6.9）・`hit`（6.1）・`boss_block`（5.7）。
- いつも ほかの 音と 同じ フレームに 鳴る 音：`ally_hit`（なかまの 体あたり）は かならず てきの `hit` ×1.2 か `defeat` と
  いっしょなので、`friend.gd` が 6 dB 下で 鳴らす（重ねの 音。和は ＋0.6 → −2.1 dBTP、`defeat` と ＋2.2 → −1.0 dBTP）。
  たまで たおした ときの `hit`＋`defeat` は −0.5 dBTP（ずれて 重なると ＋1.0、音量 0.8 の 既定で −0.9）、しんぞうの べんが
  開く・しまるが 同じ フレームに なると −0.7 dBTP（べんは 1.3 秒 ずつ ずれて いて、0 番が しまる ときに 2 番が ひらく）。
  これより 先は 1 つずつの ファイルでは ふせげない：マスター（か 効果音の バス）に リミッターを 置くかは 決めて いない。
- おうえん ずみの なかまに また さわると `cheer` を ×1.1 で 6 dB 小さく 鳴らす（かべの さいぼうに そって すべると 何度も さわる）。
- 音楽は ゲームの 中で 平均 −23 LUFS、大きい 所で −18〜−19。`report` は どの 音も、それが 鳴る 場所 ぜんぶの 曲の
  いちばん 大きい 2 秒に、ゲームと 同じ 音量（音楽 −5 dB、短い 曲 0 dB）で 重ね、音が 鳴って いる あいだの オクターブごとの
  エネルギーを くらべる。音の エネルギーが 10 % 以上 ある 帯の どれかで 音楽より 6 dB 以上 上なら「聞こえる」。
  音は 曲の どこで 鳴るか 分からないので、2 秒の 中を 50 ms ずつ ずらして いちばん わるい ところで はかる。
  いつも 重なって 鳴る 音は 聞こえる とおりの 重ねでも はかる（`hit` は たまが あたると かならず 2 つ、`ally_hit` は
  6 dB 下で `hit` ×1.2 と）。さいしょの 33 こは すべて 聞こえる（あとの 8 こは report を まだ かけて いない）（いちばん ゆとりが ない のは `lump_bump` が `bgm_tube` の 上で
  500 Hz の 帯 ＋6.1 dB、`goal_open` と `heal` が `jingle_enter` の 上で ＋6.2・＋6.3、`cheer` が `jingle_exit` の 上で ＋6.3。
  `hit` は 1 つだけなら `bgm_pump` の 上で ＋5.6 だが、聞こえる とおりの 2 つで ＋9.1）。

## きまり（`python -m tools.sfx check`）

| 項目 | 内容 |
|---|---|
| 名前 | ゲーム（`godot/src` の `Sfx.play("…")` と `journey.gd` の `_sound_once("…")`）が 鳴らす 名前には ファイルが ある。どこからも 鳴らさない ファイル、レシピの ない ファイルは 失敗 |
| 形 | 44.1 kHz・16 bit・モノラル。`.import` が ある |
| 大きさ | 0.4 秒の 大きさの 山が その 音の 大きさ ±1.5 LU。トゥルーピーク −1.0 dBTP まで、soft は −5.7、mid は −2.7 まで（レシピに `TP_CEIL` が あれば それ ＋0.3 まで） |
| はじまり | はじめの 音（−50 dBFS 以上）が、すぐ 返す 音（`shoot` `hit` `click` `back` `collect` `pop` `defeat` `lump_bump` `ally_hit` `boss_hit` `boss_block`）は 5 ms、ほかは 15 ms 以内 |
| おわり | さいごの 音の あとの 静かな ところが 30 ms まで、さいごの サンプルが 0 の まわり（−60 dBFS 未満）、直流 0.002 以下 |
| 長さ | レシピの `MAX_S` まで。soft は 0.25 秒まで（いちばん 低い ピッチでも） |
| 帯域 | 2〜5 kHz が soft 15 %・ほか 35 % まで（いちばん 低い／高い ピッチでも）。400 Hz より 上が 30 % 以上 |
| ピッチ | 呼ぶ がわの いちばん 低い／高い ピッチで、大きさが ±2.5 LU、soft は 0.25 秒まで |
| 大きさの 合計 | 効果音の ファイル 全部で 2,500,000 バイト まで |
| 作りなおし | レシピや 道具を 直した あと 作りなおして いない、WAV が レシピの 書いた ものと ちがう（`built.json`） |

テスト（`godot/tests/smoke.gd` の `_check_sfx_files`）も `src` を 同じ ように 読み、鳴らす 名前に WAV が ある・ループしない・
モノラル 44.1 kHz・どこからも 鳴らさない WAV が ない を 見る（名前が 20 こ より 少なく 見つかったら さがしかたが こわれた として 失敗）。
どちらも 書いて ある 文字の 名前しか 見えない：`Sfx.play` には かならず `"…"` の 名前を じかに 書く（変数で わたすと 見はれない。
`journey.gd` の `_sound_once("…")` は 読む）。

## ゲームの 中で

- `Sfx.play(name, pitch, volume_db)`：`assets/audio/<name>.wav` を 12 この プレーヤーの 輪で 鳴らす（同じ 音が 重なっても よい。
  ファイルが 無い 名前は 何も しない ので、テストと `check` が 名前を 見る）。効果音は 1 回 読んだら 覚えておく。
- ブラウザ版では 効果音は 既定の Sample 再生（Web Audio の AudioBuffer。遅れが 小さい。音楽だけ Stream 再生。上の「ブラウザ版」）。
- `.import` は ほかの 効果音と 同じ（`compress/mode=2`＝QOA、ループ なし）。あたらしい 名前の `.import` は `build` が 書く（uid は 名前から 決まる）。

## 効果音の 一覧

<!-- sfx-table:start (python -m tools.sfx table) -->

| name | group | when it plays | made of | notes, where | level | seconds | loudness peak (LUFS) | true peak (dBTP) | onset (ms) | 2-5 kHz | centroid (Hz) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| `back` (new) | ふつうの そうさ | 「もどる」・カードを とじる | transient: the low wood block, softly: it leads (a "tok", lower than click's), low-passed once at 4 kHz with its 2-5 kHz turned down 6 dB (dip); body: a sine blip 4 dB under it, 12 ms behind the tok, that falls 620 -> 430 Hz and fades in 55 ms (the mirror of click); tail: none | なし（ウッドブロックと 620→430 Hz の すべり）. 画面（ハ・ヘ・ト長調） | soft (-16) | 0.10 | -16.1 | -3.0 | 0.7 | 2 % | 646 |
| `bead_pick` (new) | ふつうの そうさ | しょくどうの なみの 上で ねんえきの つぶを 1 つ とる | transient: a tiny wet tick (noise 700-1800 Hz, 2 ms); body: a little drop: two inharmonic partials (1 : 2.32, no musical pitch) gliding up 560 -> 940 Hz in 30 ms, the upper one softer and dying first; tail: none (dry): a run of beads never smears | なし（ふぞろいな 2 つの 音の しずく、560→940 Hz の すべり）. しょくどう（イ長調） | soft (-16) | 0.08 | -16.2 | -6.0 | 0.1 | 0 % | 680 |
| `click` | ふつうの そうさ | ボタンを おして すすむ（はじめる・つぎへ・えらぶ） | transient: the high wood block from the percussion kit, played softly: it leads (a "tok"), low-passed once at 4 kHz with its 2-5 kHz turned down 6 dB (dip); body: a sine blip 4 dB under it, 12 ms behind the tok (so the two peaks do not stack), that rises 700 -> 950 Hz and fades in 50 ms (a small "on" lift); tail: none (dry), so a run of presses never smears | なし（ウッドブロックと 700→950 Hz の すべり）. 画面（ハ・ヘ・ト長調） (pitch 1-1.1) | soft (-16) | 0.05 → 0.09 | -18.1 → -16.0 | -4.0 → -3.0 | 0.2 → 0.5 | 0 % → 2 % | 1104 → 864 |
| `gate_close` | ふつうの そうさ | しんぞうの べんが しまる | transient: a soft felt thud (noise 60-400 Hz, 15 ms); body: a "dup" — sine 520 -> 300 Hz in 60 ms, and a soft low wood block on top; tail: a short falling puff of air (noise band 700 -> 250 Hz) | なし（ひくい 「どっ」）. しんぞう（変ホ長調） (pitch 0.9-1.2) | soft (-16) | 0.20 → 0.18 | -14.2 → -16.1 | -2.0 → -6.0 | 0.4 → 0.1 | 0 % → 0 % | 190 → 521 |
| `gate_open` | ふつうの そうさ | しんぞうの べんが ひらく | transient: a soft wooden flap (low wood block, very soft, low-passed); body: an airy "fwoo" — noise band rising 250 -> 900 Hz over 0.2 s; tail: none: the valves keep going, so it stays in the background | なし（空気の 音と 木の 音）. しんぞう（変ホ長調） (pitch 0.9-1.2) | soft (-16) | 0.30 → 0.22 | -9.4 → -16.1 | -1.9 → -6.0 | 0.6 → 1.6 | 0 % → 7 % | 457 → 1253 |
| `hit` | ふつうの そうさ | あわの たまが てきに あたる | transient: a wooden tock (percussion kit: low wood block), low-passed at 2.5 kHz; body: a little drum skin: sine 640 -> 320 Hz in 50 ms, with a soft 2nd harmonic; tail: a short thump of low noise (lowpass 500 Hz) for weight on big speakers | なし（640→320 Hz の すべり）. てきの いる 場所 (pitch 0.9-1.2) | soft (-16) | 0.10 → 0.13 | -18.9 → -16.1 | -2.3 → -6.0 | 0.3 → 0.1 | 3 % → 1 % | 780 → 501 |
| `shoot` | ふつうの そうさ | ミクロごうが あわの たまを うつ | transient: a 6 ms puff of air (noise 900-2400 Hz); body: (1) a round "bloop" — a sine with a soft 2nd harmonic rising 360 -> 820 Hz, its attack shaped in the recipe (4 ms rise, 55 ms decay) so the limiter has little to take (2) a water drop 20 ms later, 3 dB under — two inharmonic partials (1 : 2.32, no musical pitch) rising 520 -> 1150 Hz, the upper one dying first (the bubble leaving the nozzle); tail: a few ms of the room | なし（360→820 Hz の すべりと、ふぞろいな 2 つの 音の しずく）. どの 場所でも (pitch 0.95-1.1) | soft (-16) | 0.12 → 0.12 | -13.8 → -16.1 | -2.8 → -6.0 | 0.3 → 0.3 | 0 % → 0 % | 905 → 619 |
| `ally_hit` (new) | いい こと | なかま（はっけっきゅう）が てきを おしかえす | transient: a soft punch — mute conga, low-passed; body: an upward "whup" (sine 260 -> 520 Hz) that swells over 25 ms and dies over 60 ms, behind the punch (its attack is shaped here: the limiter takes 3 dB, not 7), and a wood block; tail: a short puff (noise 400-1800 Hz) and the room | なし（260→520 Hz の すべり）. けっかんなど はっけっきゅうの いる 場所 | mid (-12) | 0.23 | -12.1 | -3.0 | 0.3 | 0 % | 471 |
| `barrier_pop` (new) | いい こと | い（胃）の いえきの いけで、ハートが へる かわりに ねんえきの バリアが 1 まい はじける | transient: a wet pop (sine 320 -> 1300 Hz in 30 ms) with a click of air: the ring bursts; body: vibraphone + celesta D6 -> G6 (the fourth up from the alarm's D to the tonic of the stomach's G Dorian: the alarm is resolved), marimba G4 under the landing; tail: the burst fizzes away (a noise band falling 4500 -> 900 Hz over a quarter of a second, the green sparks), and the G rings with the room | D6・G6（ト ドリアの 5 度から 主音へ 上がる）と G4. い（胃。ト ドリア） | big (-9) | 0.76 | -9.0 | -1.9 | 0.2 | 0 % | 1288 |
| `barrier_up` (new) | いい こと | しょくどうで つぶの 点が しるしを こえて、船の まわりに バリアの わが 1 まい できる。い（胃）の はじめに、もって きた バリアの わが 船に つく（1 回） | transient: a short rising swell of air (noise band 500 -> 3500 Hz over 0.14 s: the ring sweeping round); body: vibraphone + celesta A5 -> E6 -> A6 (the open fifth and the octave of A, 70 ms apart: solid, "a shield"), marimba A4 under the first note, glockenspiel doubling the top A6; tail: the top A rings for half a second with the room | A5・E6・A6（A の 5 度と オクターブを 上へ）と A4. しょくどう（イ長調）・い（胃）の はじめ | big (-9) | 0.87 | -9.0 | -1.2 | 5.5 | 0 % | 1438 |
| `bead_bonus` (new) | いい こと | しょくどうの なみの 上で つぶの ひも 1 本を ぜんぶ とる | transient: celesta strike; body: celesta C#6 -> E6 -> A6 rolled 35 ms apart (the A major chord going up: "all of them!"), kalimba A5 under the first note for the body; tail: short (the last note is cut at 0.25 s) and a little room: it can come every two seconds | C#6・E6・A6（イ長調の 和音を 上へ）と A5. しょくどう（イ長調） | mid (-12) | 0.39 | -12.0 | -4.6 | 0.4 | 0 % | 1356 |
| `beep` | いい こと | のうの しんけいが ひかる（5 つ それぞれの 音） | transient: a 4 ms spark (noise 3-8 kHz, very soft): "nerve"; body: vibraphone D6 doubled by kalimba D6 (warm bar + pluck); tail: the vibraphone's ring, cut at 0.35 s, and the room | D6 の 1 本。しんけいごとに Bb5・C6・D6・F6・G6（変ロ長調の 五音音階）. のう（変ロ リディア） (pitch 0.794-1.335) | mid (-12) | 0.35 → 0.38 | -7.7 → -12.0 | -1.9 → -4.4 | 0.5 → 0.2 | 0 % → 0 % | 456 → 1181 |
| `card_found` (new) | いい こと | あそんで いる とちゅうに ものしりカードを みつける（HUD の ふだ） | transient: a tiny shimmer — high noise 6-12 kHz, 60 ms swell (sparkle, above the harsh band); body: celesta G5 + G6 (octave) struck twice, 70 ms apart ("ti-ting"), and the glockenspiel doubling the second strike (its sound sits above 5 kHz: the glint); tail: the celesta ring and the room | G5・G6 の オクターブを 2 回. どの 場所でも | mid (-12) | 0.54 | -12.0 | -3.3 | 0.5 | 3 % | 1389 |
| `checkpoint` | いい こと | チェックポイントの はたに さわる | transient: glockenspiel strike; body: an octave bell — glockenspiel A5 + A6 struck together (it leads; most of its sound is a glint above 5 kHz that carries over the music), celesta A5 4 dB under it for the body, and marimba A4 underneath (wood, warmth); tail: the glockenspiel and celesta ring (no vibraphone sustain: about 0.5 s) and the room | A4・A5・A6（A の オクターブだけ）. どの 場所でも：A は 口（ニ長調）・しょくどう（イ長調）・い と しょうちょう（ト ドリア）・はい と はな（ホ長調）・のう（変ロ リディア）に ある 音。しんぞう（変ホ長調、A♭）では 明るい 4 度に なって すぐ きえる | mid (-12) | 0.45 → 0.71 | -8.2 → -12.0 | -2.2 → -3.0 | 0.5 → 0.5 | 14 % → 4 % | 1500 → 2450 |
| `cheer` | いい こと | なかまを おうえんする（顔が わらって ハートが でる）・からだから でる 画面で かんじゃさんが げんきに なる | transient: a light shaker; body: pizzicato + marimba G5 D6 G6 hopping up (45 ms apart: "yay!"), open fifth and octave (no third, so it fits most places' keys) and celesta G6 D7 G7 on top (the bright part that carries over a jingle), its 2-5 kHz turned down 10 dB, and the whole mix's 2-5 kHz down 6 dB more gently (26 % in 2-5 kHz before, 12 % now: it can come often, see below; any lower and the cue sinks under the exit screen's jingle); tail: kalimba G6 and the room | G5 D6 G6 と 1 オクターブ 上（ひらいた 5 度と オクターブ）. なかまの いる 場所（い・しょうちょう・けっかん など）、からだから でる 画面（ハ長調の 短い 曲の 上） (pitch 1-1.1) | mid (-12) | 0.36 → 0.38 | -6.4 → -12.0 | -1.9 → -3.0 | 0.8 → 0.3 | 1 % → 12 % | 1228 → 1407 |
| `collect` | いい こと | たべものの つぶや さんその つぶを ひろう | transient: the celesta's hammer; body: celesta C6 then G6 45 ms later (a fifth up: rises, no third; both under 2 kHz); tail: glockenspiel G6 very soft (its sound sits above 5 kHz: a glint) and the room | C6・G6（5 度 上へ。ピッチが ばらつくので 調に とどまらない）. ひろいものの ある 場所（口・い・しょうちょう・はい など） (pitch 0.95-1.2) | soft (-16) | 0.21 → 0.22 | -7.7 → -16.0 | -1.9 → -6.8 | 0.6 → 0.6 | 1 % → 0 % | 1358 → 1292 |
| `defeat` (new) | いい こと | てきを やっつける（ぽんと わと ほし） | transient: a round "pop" — sine 220 -> 900 Hz in 30 ms; body: a puff of smoke (pink noise 300-2500 Hz, 120 ms) and a marimba A5; tail: glockenspiel A5 then E6 (its bright partials sit high, a sparkle) and the room | A5、グロッケンの A5・E6（キラッ）. てきの いる 場所（口・い・しょうちょう など） (pitch 0.95-1.1) | mid (-12) | 0.49 | -12.0 | -3.0 | 0.1 | 2 % | 1565 |
| `deliver` | いい こと | えいようを じゅうもうに とどける | transient: a soft "plop" — sine 420 -> 160 Hz in 40 ms (something set down); body: marimba G4, D5, G5 rolled upward (open fifth and octave: warm, no third); tail: pizzicato G5 and the room | G4 D5 G5（ひらいた 5 度と オクターブ）. しょうちょう（ト ドリア） | mid (-12) | 0.50 → 0.64 | -11.7 → -12.0 | -1.9 → -3.0 | 0.9 → 0.1 | 1 % → 1 % | 679 → 620 |
| `gang_clear` (new) | いい こと | しょうちょうの おわりで ぜんだまきんが あくだまきんの むれを おいはらいおえる（うれしい 顔） | transient: a shaker and a soft wood block; body: marimba + pizzicato G5 Bb5 D6 (G minor, hopping up 60 ms apart: the three friends, one note each), then a landing chord on vibraphone + celesta D6 G6 with harp G4 D5 G5 under it; tail: celesta G6 ringing and the room | G5 Bb5 D6 → D6 G6（ト ドリア の G・Bb・D）. しょうちょう（ト ドリア） | big (-9) | 1.15 | -9.0 | -1.2 | 0.3 | 0 % | 1166 |
| `gate_lit` (new) | いい こと | しょくどうの せまい ところを なみに のった まま きれいに とおる | transient: kalimba pluck; body: kalimba E6 then A6 (a fourth up, 60 ms apart: "through!"), vibraphone A5 + E6 under it, softer and a little later, for the glow; tail: glockenspiel A6 very soft (a glint) and the room | E6・A6（4 度 上へ）と A5 E6（イ長調）. しょくどう（イ長調） | mid (-12) | 0.66 | -12.0 | -3.1 | 0.3 | 0 % | 1452 |
| `goal_open` | いい こと | ミッションが ぜんぶ おわって ゴールが ひらく・からだに はいる 画面で 行き先に つく | transient: a soft swell of air (noise band rising 400 -> 3000 Hz over 0.4 s); body: harp glissando up the C pentatonic C5 D5 E5 G5 A5 C6 D6 E6 G6 (28 ms apart), then the motif's leap C6 -> G6 rung on vibraphone + celesta, the glockenspiel doubling it (its glint, above 5 kHz, carries it over the C-major jingle of the journey screen; with the harp left bright, +6 dB over that jingle at its worst start); tail: the bells' ring (G6 left open, like the motif's question: "go on!") and the room | ハの 五音音階の グリッサンド C5…G6 → モチーフの とびあがり C6 → G6. どの 場所でも（ハ長調。めったに ならない）、からだに はいる 画面（ハ長調の 短い 曲の 上） | big (-9) | 0.60 → 1.39 | -7.9 → -9.0 | -1.9 → -1.4 | 1.0 → 0.7 | 14 % → 4 % | 1156 → 1415 |
| `gulp` (new) | いい こと | かんじゃさんが ごっくんと のみこむ（しょくどうの なみが 1 つ できる） | transient: a soft wet click of the throat (noise 500-2500 Hz, 4 ms); body: two falling gulps like a cartoon throat: "go" sine 520 -> 260 Hz, then "kun" sine 430 -> 190 Hz 0.15 s later, both with a soft 2nd harmonic and an "o" colour; tail: pizzicato A3 under the second gulp (the esophagus' key, A major) and the room | A3（ピチカート）と 520→260・430→190 Hz の すべり. しょくどう（イ長調） | mid (-12) | 0.53 | -12.0 | -3.0 | 0.2 | 0 % | 377 |
| `heal` | いい こと | げんきの つぶで ハートが 1 つ もどる・からだに はいる 画面で ちずが でる | transient: harp pluck; body: harp up the octaves D5 D6 D7 (40 ms apart: "filling up"), celesta D6 then D7 a step behind it (the bright part that carries over the C-major jingle on the journey screen), over a warm sine that swells and rises D4 -> D5 (120 ms attack); tail: the celesta ring and the room | D5 D6 D7（D の オクターブだけ を 上へ）. げんきの つぶの ある 場所：D は 口（ニ長調）・しょくどう（イ長調）・い と しょうちょう（ト ドリア）・しんぞう（変ホ長調）・のう（変ロ リディア）に ある 音。はい と はな（ホ長調、D#）では やわらかい 7 度に なる。からだに はいる 画面（ハ長調の 短い 曲の 上） | mid (-12) | 0.36 → 0.73 | -4.3 → -12.0 | -1.9 → -3.4 | 0.4 → 0.7 | 0 % → 15 % | 1241 → 1151 |
| `mission` | いい こと | ミッションを 1 つ やりとげる | transient: xylophone strike; body: the motif's first bar in C, quick: C6 G6 F6 E6 ("long - lo-ong - short - long") on xylophone + marimba, marimba C4 and G3 underneath; tail: a landing chord C6 E6 G6 on vibraphone + celesta C7, ringing 0.5 s, and the room | モチーフの 1 小節め C6 G6 F6 E6 → C6 E6 G6（ハ長調）. どの 場所でも（場所の 曲の 上で ハ長調。めったに ならない） | big (-9) | 0.48 → 1.24 | -1.9 → -9.0 | 0.1 → -1.4 | 0.4 → 0.4 | 9 % → 4 % | 1372 → 1201 |
| `quiz_ok` | いい こと | クイズで せいかい・よそうが あたり | transient: xylophone + pizzicato strike; body: the motif's second bar D6 E6 G6 ("short-short-looong") and then the answer the motif leaves open: up to C7. Marimba G4 -> C5 underneath.; tail: glockenspiel C7 and vibraphone G6 + C7 ringing, and the room | モチーフの 2 小節め D6 E6 G6 → C7（ハ長調。ト・ヘ長調にも ある 音だけ）. カルテの クイズ（ト長調）、よそうの 画面（ヘ長調） | big (-9) | 0.50 → 1.03 | -6.7 → -9.0 | -2.0 → -1.2 | 0.5 → 0.3 | 1 % → 14 % | 904 → 1131 |
| `saliva` (new) | いい こと | くちで だえきの しずくを ひろう | transient: the celesta's hammer; body: a water drop: sine 700 -> 1500 Hz in 40 ms (the classic "plip"), with celesta; tail: a second smaller plip (sine 900 -> 1700 Hz) and the room | D6・A6（5 度 上へ）と 700→1500 Hz の すべり. くち（ニ長調） | soft (-16) | 0.24 | -16.0 | -6.0 | 0.1 | 0 % | 1178 |
| `slip` (new) | いい こと | だえきの しずくで つるんと すべって なみから おちない | transient: a tiny wet tick (noise 1-3 kHz, 2 ms); body: a quick slippery slide up: sine 500 -> 1300 Hz in 0.12 s with a soft 2nd harmonic, then a little drop back to 1000 Hz (the "ん"); tail: harp A5 plucked at the top, soft, and the room | A5（ハープ）と 500→1300→1000 Hz の すべり. しょくどう（イ長調） | mid (-12) | 0.43 | -12.0 | -3.0 | 0.1 | 0 % | 790 |
| `stamp` (new) | いい こと | みちの ちずに スタンプが ぽんと おされる（はじめて・まえより よい とき） | transient: a wooden "pon" (percussion: high wood block) and a soft low thud; body: marimba D5 then glockenspiel + celesta A5 D6 F#6 up (D major, 50 ms apart): "got it!"; tail: vibraphone D6 + A6 ringing 0.4 s and the room | D5 → A5 D6 F#6（ニ長調の 和音を 上へ）と D6 A6. みちの ちず（くち ニ長調・しょくどう イ長調の 曲の あと） | mid (-12) | 0.85 | -12.0 | -5.4 | 0.4 | 1 % | 1038 |
| `tally_ring` (new) | いい こと | しょくどうに ついた ときの かぞえで、とった バリアの しるしが 1 つ ともる | transient: glockenspiel strike; body: vibraphone E6 -> A6 (the top two notes of barrier_up's A5 E6 A6, 50 ms apart); tail: the A rings for a quarter of a second with a little room | E6・A6（barrier_up の 上の 2 音）. しょくどう（イ長調） | mid (-12) | 0.43 | -12.0 | -4.4 | 0.3 | 0 % | 1777 |
| `valve_pass` (new) | いい こと | しんぞうの べんを とおりぬける | transient: a soft swish (noise band sweeping 500 -> 2000 Hz) = blood rushing through; body: marimba Bb4 then Eb5 (a fourth up: "through!"); tail: vibraphone Eb6 soft, and the room | Bb4 → Eb5、Eb6（変ホ長調）. しんぞう（変ホ長調） | mid (-12) | 0.53 | -12.0 | -3.1 | 2.9 | 1 % | 695 |
| `wave_catch` (new) | いい こと | しょくどうで きんにくの なみに のる | transient: a whoosh building up (noise band 300 -> 1800 Hz over 0.3 s); body: harp A5 C#6 E6 A6 (the A-major chord upward, 45 ms apart, the first pluck at once so the catch is felt at the moment it happens, under the whoosh) — "up we go"; tail: kalimba A6 and the room | A5 C#6 E6 A6（イ長調の 和音を 上へ）. しょくどう（イ長調） | mid (-12) | 0.69 | -12.0 | -3.0 | 0.8 | 6 % | 1534 |
| `zen_ram` (new) | いい こと | おうえんした ぜんだまきんが あくだまきんに たいあたりする（しょうちょうの おわり） | transient: a soft rubber bump (high conga, low-passed at 2 kHz); body: a round "boing" — sine 300 -> 620 Hz with a quick wobble that settles (a body that bounces back), and marimba D5 then G5 on top ("yah!", a fourth up, G dorian); tail: a short puff (noise 500-1600 Hz) and the room | D5 → G5（ト ドリア）と 300→620 Hz の ゆれる すべり. しょうちょう（ト ドリア） | mid (-12) | 0.41 | -12.0 | -3.7 | 0.5 | 0 % | 612 |
| `acid_warn` (new) | ちゅうい | い（胃）の いえきの いけに はいる（ハートが へる 前の しらせ） | transient: xylophone strike; body: xylophone D6 A5 D6 A5 at 70 ms (a quick "ti-ta-ti-ta"), with four bubble blips (sine chirps 300 -> 700 Hz) between the notes; tail: a fizz of low noise (300-1500 Hz) fading over 0.3 s, and the room | D6 A5 D6 A5（ト ドリアに ある 音）. い（胃。ト ドリア） | mid (-12) | 0.51 | -12.0 | -3.0 | 0.4 | 1 % | 1247 |
| `bead_spill` (new) | ちゅうい | しょくどうで だえき なしで ぶつかって、あつめた つぶが 3 つ こぼれる | transient: none of its own (the bump is the transient); it starts 40 ms in; body: three drops like bead_pick turned upside down: inharmonic pairs (1 : 2.32) gliding DOWN, 980 -> 620, 880 -> 540, 760 -> 460 Hz, 70 ms apart, each softer than the one before; tail: a short dull scatter (noise 500-1500 Hz, 60 ms) under the last drop; no room | なし（ふぞろいな 2 つの 音の しずくが 3 つ、下へ すべる）. しょくどう（イ長調） | mid (-12) | 0.24 | -12.0 | -3.0 | 0.3 | 2 % | 881 |
| `bubble_bump` (new) | ちゅうい | しょくどうで のみこんだ くうきの あわに ぶつかる | transient: a soft puff (noise 400-1600 Hz, 6 ms attack); body: a round, wobbly "boing" that goes up and settles: sine 600 -> 900 Hz with a slow 9 Hz wobble and a 10 ms soft attack (airier and higher than lump_bump); tail: a tiny bubble blip (sine 1200 -> 1500 Hz, 40 ms) and no room (it can come in runs) | なし（600→900 Hz の ゆれる すべり）. しょくどう（イ長調） | soft (-16) | 0.22 | -16.0 | -6.0 | 0.3 | 0 % | 764 |
| `gang_appear` (new) | ちゅうい | しょうちょうの おわりで あくだまきんの むれが ゴールの まえに でて くる | transient: three cork pops out of the floor (sine 200 -> 700 Hz in 30 ms, 90 ms apart), each with a soft low wood block; body: bassoon G3 Bb3 G3 ("nya-nya-nya", staccato, the middle one bent up a little), pizzicato doubling it an octave up (the part small speakers carry); tail: a short low rattle (noise 100-700 Hz wobbling at 16 Hz) and the room | G3 Bb3 G3（ト ドリア）と 200→700 Hz の すべり 3 つ. しょうちょう（ト ドリア） | mid (-12) | 0.79 | -12.0 | -4.5 | 0.1 | 0 % | 515 |
| `heartbeat` (new) | ちゅうい | しょくどうの となりで しんぞうが うって かべが ふくらむ | transient: a muffled skin (percussion: low conga), low-passed at 2 kHz; body: two soft thumps "do-kun", 0.13 s apart: sine 760 -> 380 Hz then 640 -> 320 Hz over a low pulse (noise under 300 Hz) so big speakers feel it; most of it sits above 400 Hz so a tablet still plays it; tail: none (dry): it comes once a beat, 70 to 90 times a minute | なし（760→380・640→320 Hz の すべり）. しょくどうの しんぞうの となり（イ長調） | soft (-16) | 0.25 | -16.1 | -6.0 | 0.2 | 0 % | 537 |
| `hurt` | ちゅうい | ミクロごうが ぶつかって ハートが へる | transient: a rubbery bump — the high conga, low-passed (a soft skin, not a crash); body: a rubber "boing" falling 950 -> 600 Hz with a spring wobble that slows and settles (22 -> 7 Hz), and a muted trumpet "waah" 6 dB under it, on G5, bending down four semitones over 0.2 s (the comic "oh no" of a cartoon horn), low-passed at 2.5 kHz with its 2-5 kHz turned down; tail: the room | なし（ゴムの 「ぼよーん」と、ミュートの トランペットが G5 から 4 半音 さがる 「わぁ」。とまる 音が ない）. どの 場所でも | mid (-12) | 0.32 → 0.31 | -5.9 → -12.0 | -0.2 → -3.0 | 0.3 → 0.2 | 4 % → 3 % | 734 → 989 |
| `locked` | ちゅうい | まだ あいて いない ゴールに さわる | transient: two soft knocks on wood (percussion kit: low wood block + mute conga), 110 ms apart; body: a felt thump under each knock (a steady 520 Hz sine, 25 ms decay: no glide); tail: none | なし（木の ノック 2 回）. どの 場所でも | mid (-12) | 0.28 → 0.24 | -5.1 → -12.0 | 0.0 → -3.0 | 0.3 → 0.1 | 2 % → 0 % | 407 → 538 |
| `lump_bump` (new) | ちゅうい | しょくどうで たべものの かたまりに ぶつかる | transient: a soft squelch (band-passed noise 200-1200 Hz, 25 ms); body: a rubbery "boing" that bounces up — sine 380 -> 600 Hz with a 20 Hz wobble and a 15 ms soft attack (squishy, not a hit); tail: none (dry): it can come in quick runs | なし（380→600 Hz の ゆれる すべり）. しょくどう（イ長調） | soft (-16) | 0.22 | -16.0 | -6.0 | 0.2 | 0 % | 490 |
| `peek_out` (new) | ちゅうい | は（歯）の あなから さいごの 大きい むしばきんが 出て くる | transient: a cork pop out of the hole (sine 240 -> 900 Hz in 30 ms) with a low wood block; body: bassoon "bwoop" A2 bending up to D3 and held (the mouth music's key, D major), muted trumpet an octave up doubling it (the comic "wah" small speakers carry); tail: two little pizzicato steps D4 F#4 ("ta-da", cheeky rather than proud) and the room | A2 → D3（上へ まげる）、D4 F#4（ニ長調）. くち（ニ長調） | mid (-12) | 0.74 | -12.0 | -3.0 | 0.1 | 6 % | 995 |
| `wrong` | ちゅうい | クイズの こたえが ちがう・しんけいの じゅんばんが ちがう | transient: pizzicato pluck; body: pizzicato E5 then C5 over marimba E4 then C4 (a third down, "uh-oh"), with a soft sine under the second note that sags 523 -> 466 Hz (a little droop); tail: the room | E5 → C5（ト長調にも 変ロ リディアにも ある 音）. カルテの クイズ（ト長調）、のう（変ロ リディア） | mid (-12) | 0.48 → 0.49 | -2.5 → -12.0 | 0.0 → -3.2 | 0.4 → 0.5 | 4 % → 1 % | 596 → 510 |
| `boss_block` (new) | ボス | まだ かたい ボスに あわの たまが はねかえる | transient: a soft rubber tap (mute conga, low-passed); body: a "boing" that bounces off upward — sine 600 -> 950 Hz with a quick wobble; tail: none | なし（600→950 Hz の ゆれる すべり）. ボスの いる 場面（ニ短調） | soft (-16) | 0.16 | -16.1 | -6.0 | 0.2 | 0 % | 761 |
| `boss_down` | ボス | ボスを やっつける | transient: tuba attack; body: tuba (and bassoon an octave up) "wah - wah - wah - waaah": D3 C#3 C3 then B2 sliding down with a wobble (the villain gives up); tail: at 0.85 s a big round pop (sine 180 -> 900 Hz) and a puff, then glockenspiel and celesta D6 A6 D7 sparkling, and the room | D3 C#3 C3 B2（さがって ゆれる）→ D6 A6 D7（キラキラ）. ボスの いる 場面（ニ短調） | big (-9) | 1.20 → 1.45 | -5.9 → -9.0 | -0.8 → -1.2 | 0.7 → 0.7 | 5 % → 1 % | 803 → 435 |
| `boss_hit` | ボス | ふらふらの ボスに あわの たまが あたる | transient: a muted conga + low wood block slap; body: a big drum skin — sine 520 -> 240 Hz in 90 ms — and timpani D2; tail: bassoon "oof": A3 bending down a tone (100 ms), and the room | なし（ひくい 「ぼよん」と ファゴットの 「おっ」）. ボスの いる 場面（ニ短調） | mid (-12) | 0.20 → 0.39 | -16.5 → -12.0 | -2.8 → -3.0 | 0.3 → 0.1 | 2 % → 0 % | 657 → 436 |
| `boss_roar` | ボス | ボスが なかまの ウイルスを よぶ（わっはっは） | transient: tuba attack + a muted timpani tap; body: tuba "bwaa" D3 bending down to Bb2, then "ha-ha" A2 A2 (staccato), bassoon an octave up doubling it and a muted trumpet an octave up again (the comic "wah" that small speakers carry); tail: a little rattle (low noise wobbling at 18 Hz) under the "bwaa", and the room | D3（Bb2 へ まげる）→ A2 A2（ニ短調）. ボスの いる 場面（ニ短調） | mid (-12) | 0.70 → 0.92 | -7.8 → -12.0 | -1.9 → -3.0 | 1.7 → 1.3 | 1 % → 6 % | 244 → 826 |
| `boss_weak` | ボス | ボスが ふらふらに なる（いまだ！ まんなかを ねらえ） | transient: xylophone strike; body: xylophone run up the D minor pentatonic D5 F5 G5 A5 C6 D6 F6 G6 A6 (30 ms apart): "go!"; tail: vibraphone D6 + A6 (open fifth) ringing, and the room | ニ短調の 五音音階を 上へ D5…A6、D6・A6. ボスの いる 場面（ニ短調） | mid (-12) | 0.61 → 0.79 | -4.5 → -12.0 | -1.9 → -4.2 | 0.6 → 0.4 | 0 % → 1 % | 1216 → 1576 |
| `card` | 画面 | ものしりカードを ひらく（画面・ずかん） | transient: a paper "fwip" — noise through a band-pass sweeping 1500 -> 5000 Hz in 90 ms (a card sliding out), kept soft; body: harp C5 and G5 (fifth, plucked together, slightly rolled); tail: celesta C6 and the room | C5・G5、C6（ハ・ヘ・ト長調に ある 音）. 画面・ずかん（ハ・ヘ・ト長調） | mid (-12) | 0.30 → 0.59 | -10.9 → -12.0 | -1.9 → -3.1 | 1.4 → 2.0 | 2 % → 1 % | 1603 → 783 |
| `guess_no` (new) | 画面 | よそうの 画面で えらんだ ところが 原因では なかった（まちがいでは ない） | transient: a soft felt tap (band-passed noise 300-1500 Hz, 10 ms); body: kalimba G5 twice, 110 ms apart ("pon-pon"), the first over a soft marimba G4; tail: the kalimba ring and the room | G5 を 2 回（ヘ長調の 画面に ある 音）. よそうの 画面（ヘ長調） | mid (-12) | 0.39 | -12.0 | -3.0 | 0.1 | 1 % | 572 |
| `pop` | 画面 | からだに はいる／でる 画面で かんじゃさんの 顔が ぽんと かわる | transient: a soft click of air (noise 600-3000 Hz, 3 ms); body: a mouth pop — sine 250 -> 1100 Hz in 25 ms with a fast decay; tail: a tiny high bubble (sine 1600 Hz, 40 ms) and the room | なし（250→1100 Hz の すべり）. からだに はいる／でる 画面（ハ長調の 短い 曲の 上） | soft (-16) | 0.16 → 0.16 | -13.3 → -16.5 | -2.5 → -6.0 | 0.3 → 0.1 | 0 % → 0 % | 728 → 777 |

All effect files in godot/assets/audio: 2,269,080 bytes (budget 2,500,000). Old values (before →) are the numpy beeps of 22 kHz; `(new)` marks a cue that did not exist.

<!-- sfx-table:end -->
