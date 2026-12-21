extends Node
## 場所（臓器）の 定義（データ駆動）。GLB・マーカー・霧の色・ものしりカード・既定の ミッションを 持つ。
## カルテ（1 話）の 文と、場面ごとの 上書きは EpisodeDB（episode_db.gd）。設計は docs/episodes.md。
## 文章は ひらがな・カタカナ中心。臓器名は「い（胃）」のように ひらがな＋漢字。
## レベルの形（ゆか・かべ・スポーン位置）は blender/ で生成した GLB 側にある。
## "bgm" は 場所の 曲（godot/assets/audio/<名前>.ogg。ボスの いる 場面は Sfx.stage_music() が bgm_boss に する）。
## tools/build_dashboard.py が この ファイルを 正規表現で 読む（STAGES の キーと 書きかたを 変えない）。

const STAGES: Array[Dictionary] = [
	{
		"id": "mouth", "order": 1, "name": "くち", "kanji": "口", "title": "はじまりは おくちから",
		"difficulty": 1, "env": "stage_mouth", "kind": "arena", "bgm": "bgm_mouth",
		"fog": Color(0.97, 0.75, 0.79), "ambient": Color("#FFE7DC"), "fog_density": 0.009,
		"flow_speed": 0.0,
		# 見た目（納品の 雰囲気画 mood_mouth.png と spec の 色見本。art/concepts/W3_stages/spec.md）。キーの 説明は src/level/stage_look.gd の 先頭
		"look": {
			"background": Color("#681F2E"), "fog_color": Color("#7A1B2E"), "fog_depth": [30.0, 230.0], "fog_curve": 1.1,
			"tonemap": "linear", "exposure": 1.0,
			"sun": Vector3(-74, 6, 0), "sun_color": Color("#FFE7DC"), "light_gain": 0.44, "light_wrap": 0.7, "lamp_gain": 0.45,
			"fill": Vector3(-12, 0, 0), "fill_energy": 0.4, "fill_color": Color("#FFE7DC"),
			"shadows": true, "shadow_opacity": 0.55, "shadow_blur": 3.0, "shadow_distance": 70.0, "shadow_size": 1024,
			"glow": 0.5, "glow_bloom": 0.03,
			"hemi_up": Color(0.5, 0.48, 0.48), "hemi_down": Color(0.66, 0.58, 0.6),
			"surfaces": {
				"floor": {"color": Color("#F9949E"), "tex_tint": Color(1.0, 0.97, 0.98)}, "wall": {"color": Color("#E96571"), "tex_tint": Color(0.79, 0.58, 0.61)},
				"gum": {"color": Color("#FD727F"), "shadow": true}, "tooth": {"color": Color("#FFF2E2"), "shadow": true, "rim": 0.2},
				"soft": {"color": Color("#DB646D"), "shadow": true}, "lip": {"color": Color("#EE5F6A")},
				"sky": {"color": Color("#FFFFFF"), "glow": 1.04},
			},
			"sway": {"NC_Uvula": [4.0, 3.4]},
			"bubbles": {"count": 12, "center": Vector3(0, 3, -2), "extents": Vector3(15, 4, 20), "size": [0.2, 0.5], "color": Color(1.0, 0.96, 0.96, 0.5)},
		},
		# むしばの ある は（CavityTooth）は 1 話の 患者（はなちゃん）の 口だけ。とおりみち（2 話の おとうさん・3 話の はいしゃさんの
		# あとの はなちゃん）は なおった は（ToothWhole）。見せない ほうは 当たりを 作る 前に 消す（Level._hide_variant）
		"pass_hide": ["Cavity"], "play_hide": ["ToothWhole"],
		# むしばの あなの 中の 大きい むしばきん（マーカーの 名前。Enemy.make_big()：2 回 当てる・ほかが いなく なってから 出る）
		"big_enemies": ["enemy_mushiba_4"],
		# おくすりが とどく きょり（Level.aim_range()。ほかの 場所は 16 m）：スタートから うつだけでは は（歯）に とどかない
		"aim_r": 9.0,
		# ゴールの おくの のどの くだを ふさぐ 見えない 箱（[中心, 半分の 大きさ]。Godot の 座標。Level._build_plugs）。
		# ゴール（MK_goal、z ≈ -76）の 3.5 m おく。ゴールの 当たり（半径 2.4 m）には かからない。
		# GLB を 作りなおす ときに blender/stage_mouth.py で のどを ふさいだら、これは 消す
		"plugs": [[Vector3(0.0, -4.0, -79.5), Vector3(12.0, 12.0, 0.5)]],
		# だん（EpisodeDB.place_step()）ごとの 数。口の だんは とおりみちの ときだけ つかう（1 話の 口（遊ぶ 場面）は かわらない）。
		# saliva だえきの しずく（src/level/saliva_run.gd）：spots [道の 長さの わり, よこ m（右が ＋）]。まっすぐ のどへ いく 線
		# （よこ 0）から はなして、おくの は（歯）の よこ・その おくの ほっぺの ちかくの ゆかに おく（は（歯）の 中には おかない）。
		# show／hide：見える 秒・きえる 秒（0 なら ずっと 見える。ぴゅっと でる だんは じゅんばんに 1.5 秒ずつ ずらす）。
		# 1 だんめ（1 話の 口）は とおりみち では ないので つかわない。やさしく した（ease）とおりみちでは 2 だんめと 同じ しずく。
		"ladder": [
			{"saliva": {"spots": [[0.09, -5.0], [0.23, 6.5], [0.39, -5.0]], "show": 0.0, "hide": 0.0}},
			{"saliva": {"spots": [[0.09, -5.0], [0.23, 6.5], [0.39, -5.0]], "show": 0.0, "hide": 0.0},
			 "twist": "くちでは ひかる だえきを あつめよう。しょくどうで やくに たつよ。"},
			{"saliva": {"spots": [[0.07, 5.0], [0.17, -5.5], [0.28, 6.5], [0.41, -4.5]], "show": 4.0, "hide": 2.0},
			 "twist": "こんどの くちは、だえきが ぴゅっ ぴゅっと でるよ。"},
		],
		"missions": [
			{"type": "defeat", "target": "mushiba", "count": 4, "text": "むしばきんを やっつけよう"},
			{"type": "reach", "text": "のどの おくの ゴールへ いこう"},
		],
		"intro": "ここは くち（口）の なか。は（歯）の あいだに むしばきんが かくれているよ。おくすりで やっつけよう！",
		"hints": [
			# そうじゅうの てびき（steer_guide.gd）が 同じ ことを 出して いる あいだと、もう うごかした 子には 出さない（"unless": "steered"。
			# 前は ?place=mouth で てびきと ふきだしが 2 か所で 同じ ことを 言い、↑＋スペースの 子の 大きい むしばきんの たたかいの 下を ふさいだ）
			{"at": 1.0, "unless": "steered", "text": "← → キーで むきを かえるよ。↑ キーで まえへ すすむ。↓ キーで うしろへ。スティックでも できるよ。", "text_touch": "ひだりの まるを ゆびで よこに ひくと むきが かわるよ。うえに ひくと まえへ すすむ。"},
			# うちかたは むしばきんが ミクロごうの まえに きた とき（"on": "aim"。Level の _event_hints）。もう うった 子には 出さない
			# 2 回めは みじかく（"again_text"。ふきだしを 長く ふさがない）
			{"at": 0.0, "on": "aim", "again": 8.0, "unless": "shot", "text": "スペースキー（Aボタン）で おくすりを だすよ。ミクロごうの まえに いる むしばきんを ねらうんだ！", "text_touch": "みぎの おおきな「おくすり」ボタンで うつよ。ミクロごうの まえに いる むしばきんを ねらうんだ！", "again_text": "スペースキー（Aボタン）で うとう！", "again_text_touch": "みぎの「おくすり」ボタンで うとう！"},
		],
		# しまった ゴール（のど）に ↑ だけで きた 子を もどす ときの ひとこと（1 行。Level._goal_back。ある 場所だけ もどす）。
		# 船が まわった あとも ほんとうの ことばに する（「うしろの」は まわった あとは まえ）
		"goal_back_say": "むしばきんは は（歯）の ところだよ。もどろう！",
		"cards": {
			"stage": {"title": "くち（口）", "text": "おとなの は（歯）は 32ほん、\nこどもの は（歯）は 20ほん。\nした（舌）は あじを かんじて、\nたべものを のどへ おくる。\nだえき（つば）は くちの なかを まもり、\nたべものを やわらかく するよ。"},
			"mushiba": {"title": "むしばきん", "text": "むしばの もとに なる ばいきん。\nあまい たべものの のこりかすを たべて、\nは（歯）を とかす「さん」を だすよ。\nはみがきで やっつけよう！"},
			"saliva": {"title": "だえき", "text": "ほっぺの うちがわや、\nした（舌）の したから でる つば。\nたべものを やわらかく して、\nつるっと のみこみやすく するよ。\nおとなは 1にちに やく 1リットル でるんだ。"},
			"tooth": {"title": "は（歯）", "text": "まえの は（歯）は たべものを かみきる。\nおくの は（歯）は すりつぶす。\nいちばん かたいのは「エナメルしつ」。\nほねより かたいんだよ。"},
		},
		"summary": {"title": "きょうの まとめ", "text": "くちは たべものを かみくだいて、だえきで やわらかくする ところ。\nはみがきは 1にち 2かい いじょう！ よく かむと だえきが たくさん でて、むしばきんも へるよ。"},
		"quiz": {"q": "した（舌）の しごとは どれ？", "choices": ["あじを かんじる", "いきを する", "ち（血）を つくる"], "answer": 0, "explain": "したは あじを かんじて、たべものを のどへ おくるよ。"},
	},
	{
		"id": "esophagus", "order": 2, "name": "しょくどう", "kanji": "食道", "title": "つるつる すべりだい",
		"difficulty": 1, "env": "stage_esophagus", "kind": "tube", "bgm": "bgm_tube",
		"fog": Color(0.95, 0.6, 0.6), "ambient": Color("#FFE5E2"), "fog_density": 0.016,
		"flow_speed": 2.0,
		# 見た目（納品の 雰囲気画 mood_esophagus.png と spec の 色見本 順2）。キーの 説明は src/level/stage_look.gd の 先頭。
		# 記録は docs/art_orders/W3_01_食道_取り込みの結果.md
		"look": {
			"background": Color("#A0303C"), "fog_color": Color("#9C2C3A"), "fog_depth": [10.0, 85.0], "fog_curve": 1.0,
			"tonemap": "linear", "exposure": 1.0,
			"sun": Vector3(-70, 10, 0), "sun_color": Color("#FFE5E2"), "light_gain": 0.44, "light_wrap": 0.7, "lamp_gain": 0.45,
			"fill": Vector3(-12, 0, 0), "fill_energy": 0.8, "fill_color": Color("#FFE5E2"),
			"glow": 0.5, "glow_bloom": 0.03,
			"hemi_up": Color(0.65, 0.62, 0.62), "hemi_down": Color(0.86, 0.75, 0.78),
			"surfaces": {
				"floor": {"color": Color("#FAA3A8"), "tex_tint": Color(1.11, 0.99, 0.96)}, "wall": {"color": Color("#E1686F"), "tex_tint": Color(1.2, 0.96, 0.97)},
				"ring": {"color": Color("#FF9496"), "rim": 0.0}, "flap": {"color": Color("#FD7480"), "rim": 0.25},
				# ねんえきの かざり（ゆかの うすい しみ）は ゆかの 色へ よせる：白っぽく 光って いると レーンの 上の「何か」に 見える
				# （とる ものは 緑の つぶだけ。見た目の くらべ part1/look.jpg）。前は #FFC0C0・rim 0.6
				"mucus": {"color": Color("#FBAEB1"), "rim": 0.3}, "cartilage": {"color": Color("#F8D2BC"), "rim": 0.2},
				"trachea": {"color": Color("#9A2C3A")}, "deep": {"color": Color("#A6303C")},
			},
		},
		# なみ（ぜんどううんどう）：src/level/peristalsis.gd。かたまり（"lumps"）は 場面の データで 出す（カルテ 2）。
		# ごっくん 1 かいで なみ 1 つ（start_after 秒で のみこむ。船の first_back m うしろから）。ぶつかって おちたら
		# だんの second_delay 秒 あとに、船の second_back m うしろから もう いちど おして くれる（2 つめの なみ）。
		# body_cm：本物の からだでの 長さ（カードの「おとなで やく 25 センチ」。テストが くらべる。画面には 出さない：よみだしは 点と 棒）
		"waves": {"speed": 20.0, "body_cm": 25.0, "start_after": 0.6, "first_back": 8.0, "second_back": 10.0},
		# はたを 出さない（ハートが へらない 場所。チェックポイントは だまって もどる 点だけ。Level.flags_shown()）
		"flags": false,
		# せまい ところ（ゲート）：道の 長さの わり。3 つめは い（胃）の とびら（NC_Cardia）。ちかくの きんにくの わを いつも 少し しめて 見せる
		"narrows": [0.12, 0.36],
		# しんぞう（と だいどうみゃく）の となりで かべが どくん どくん ふくらむ ところ（道の 長さの わり）。だんの "heart" で つかう
		"heart_zones": {"upper": [0.33, 0.39], "lower": [0.62, 0.78]},
		# い（胃）の とびら（NC_Cardia）の ところ（道の 長さの わり。コースの きまりが つかう。テストが 本物の わと くらべる）
		"door_at": 0.981,
		# かたまり（カルテ 2）：[船と であう ところ（道の 長さの わり）, よこ m]。レーン（まんなか 0・±2.8 m）の まんなかに おく。
		# ひも 2 本が すぎて から（118 m）。ひもの いない レーンに おく：まんなか 3 つ（118・229・339 m。なにも しない 船が であう。
		# どの 3 ぶんの 1 にも 1 つ）、みぎ 3 つ（197・257・285 m。→ だけの 船）、ひだり 3 つ（170・312・366 m。← だけの 船）。
		# あいだは 27 m（1.5 秒）いじょう、せまい ところから 12 m いじょう
		"lump_at": [[0.2758, 0.0], [0.3973, -2.8], [0.4604, 2.8], [0.5352, 0.0], [0.6006, 2.8], [0.6660, 2.8], [0.7291, -2.8], [0.7922, 0.0], [0.8553, -2.8]],
		# コース（ねんえきの つぶの ひも・大きい つぶ・あわ）。だんの "course" が 名前で えらぶ。書きかたは peristalsis.gd の course_of()、
		# きまりは Peristalsis.course_problems()（テストが どの だんも しらべる）。m ＝ 道の m、レーン ＝ −1 ひだり・0 まんなか・1 みぎ。
		# ひもは 6 m おき・5〜7 こ・あいだ 9〜17 m。よこへは 1 つぶに 0.25（18 m/s）／0.2（20 m/s いじょう）レーンまで（2.2 m/s）。
		# 大きい つぶは せまい ところ（49・154 m）の ひもの となりの レーンと、とびらの 10 m 手前の まんなか
		"courses": {
			# 1 だんめ（カルテ 2：かたまり 9 つ。かたまりの 無い 場面は "no_lumps" の やわらかい あわ 6 つ）。つぶ 47 こ・ひも 8 本
			"step1": [
				{"m": 30, "beads": [0, 0, 0, 0.25, 0.5, 0.75, 1]},
				{"m": 49, "big": -1},
				{"m": 82, "beads": [1, 1, 1, 1, 1, 1]},
				{"m": 118, "bubble": 0, "soft": true, "no_lumps": true},
				{"m": 128, "beads": [1, 0.75, 0.5, 0.25, 0, 0]},
				{"m": 154, "big": 1},
				{"m": 170, "bubble": -1, "soft": true, "no_lumps": true},
				{"m": 174, "beads": [0, -0.25, -0.5, -0.75, -1, -1]},
				{"m": 197, "bubble": 1, "soft": true, "no_lumps": true},
				{"m": 220, "beads": [-1, -1, -1, -1, -1]},
				{"m": 229, "bubble": 0, "soft": true, "no_lumps": true},
				{"m": 260, "beads": [-1, -1, -0.75, -0.5, -0.25, 0]},
				{"m": 306, "beads": [0, 0.25, 0.5, 0.75, 1]},
				{"m": 312, "bubble": -1, "soft": true, "no_lumps": true},
				{"m": 339, "bubble": 0, "soft": true, "no_lumps": true},
				{"m": 346, "beads": [1, 1, 0.75, 0.5, 0.25, 0]},
				{"m": 409.5, "big": 0},
			],
			# 2 だんめ から（カルテ 3）：あわの 列（"row"：となりあう レーン 2 つを ふさぐ あわ 2 つ。ゆれない）3 つと、1 つだけの あわ 4 つ。
			# つぶ 53 こ・ひも 9 本（いちばん 多い 点 86）。
			# ・列：ひもが あいた レーンを とおる。118 m（みぎが あく。ひもは 70 m から みぎ）、219 m（ひだりが あく。192 m から ひだり）、
			#   346 m（みぎが あく。312 m から みぎ）。しんぞうの ところ（141〜167・265〜334 m）と せまい ところの そばには おかない
			# ・大きい つぶの レーンの 14〜15 m（0.7 秒）先の あわ（とりに 出た 船は もどる）：1 つめ（49 m・ひだり）→ 64 m（せまい ところ
			#   51 m から 12 m いじょう はなす）、2 つめ（157 m・みぎ）→ 171 m。2 つめの 大きい つぶは せまい ところ（154 m）の 3 m 先：
			#   あわを しんぞうの ところ（167 m まで ＋ 3 m）の 外に おく ため
			# ・しんぞうの ところ（265〜334 m）の 1 つだけの あわは まんなか（316 m。なにも しない 船）だけ：3・4 だんめは かべの ふちが −0.5・−0.2 m まで
			#   ふくらむので、あいて いるのは みぎの レーン だけ。みぎの あわ（→ だけの 船）は しんぞうの ところの 手前（258 m）
			# ・しんぞうの ところは まんなかと みぎの レーンだけ（つぶは −1.0 m より ひだりに おかない）
			# ・じゃまものの あいだは 30 m（20 m/s で 1.5 秒）いじょう：3・4 だんめ（22・23 m/s、gap_s 1.2）でも きまりを まもる
			"step2": [
				{"m": 34, "beads": [0, 0, 0.2, 0.4, 0.6, 0.8, 1]},
				{"m": 49, "big": -1},
				{"m": 64, "bubble": -1},
				{"m": 82, "beads": [1, 1, 1, 1, 1]},
				{"m": 115, "beads": [1, 1, 0.8, 0.6, 0.4, 0.2, 0]},
				{"m": 118, "row": [-1, 0]},
				{"m": 157, "big": 1},
				{"m": 162, "beads": [0, -0.2, -0.4, -0.6, -0.8, -1]},
				{"m": 171, "bubble": 1},
				{"m": 204, "beads": [-1, -1, -1, -1, -1]},
				{"m": 219, "row": [0, 1]},
				{"m": 240, "beads": [-1, -0.8, -0.6, -0.4, -0.2, 0]},
				{"m": 258, "bubble": 1},
				{"m": 282, "beads": [0, 0.2, 0.4, 0.6, 0.8, 1]},
				{"m": 316, "bubble": 0},
				{"m": 324, "beads": [1, 1, 1, 1, 1]},
				{"m": 346, "row": [-1, 0]},
				{"m": 364, "beads": [1, 0.8, 0.6, 0.4, 0.2, 0]},
				{"m": 409.5, "big": 0},
			],
		},
		# だん（何回め に とおるか。EpisodeDB.place_step()）ごとの 数。1 だんに 新しい ことは 1 つまで。のこりの 数は 上がる だけ。
		# course コース（"courses" の 名前）／ speed なみの はやさ m/s ／ second_delay 2 つめの なみまでの 秒（どの だんも 0.8：ぶつかった
		# だいかは こぼれる つぶ。立って まつ 時間で はらわせない）／ door_half とびらの まんなかから この m まで とおれる
		# （rim が false なら ふちに ぶつからない）／ bubbles コースの 1 つだけの あわの かず（"no_lumps" の あわは 数えない）／ rows あわの 列の かず ／
		# sway 1 つだけの あわの ゆれ ±m（3 秒で 1 往復。レーンは 2.8 m おき なので 0.4 m まで：それより ゆれると となりの レーンの 船に とどく。列の あわは ゆれない）／
		# heart どくん どくんの ところ（heart_zones の キー）／ heart_edge いちばん ふくらんだ かべの ふちの よこ（m。かべの がわが −）／ bpm_add 患者の しんぱくに 足す ／ gap_s じゃまものの あいだの 秒（いちばん 少なく）／
		# twist みちの ちずで ピコが いう その だんの 新しい こと（2 だんめ から）
		"ladder": [
			{"course": "step1", "speed": 18.0, "second_delay": 0.8, "door_half": 3.0, "rim": false, "bubbles": 0, "rows": 0, "sway": 0.0, "heart": [], "heart_edge": -0.8, "bpm_add": 0, "gap_s": 1.5},
			{"course": "step2", "speed": 20.0, "second_delay": 0.8, "door_half": 2.4, "rim": true, "bubbles": 4, "rows": 3, "sway": 0.0, "heart": ["lower"], "heart_edge": -0.8, "bpm_add": 0, "gap_s": 1.5, "twist": "のみこんだ あわが ならんで くるよ。すきまを とおろう。"},
			{"course": "step2", "speed": 22.0, "second_delay": 0.8, "door_half": 2.2, "rim": true, "bubbles": 4, "rows": 3, "sway": 0.3, "heart": ["upper", "lower"], "heart_edge": -0.5, "bpm_add": 0, "gap_s": 1.2, "twist": "だいどうみゃくの よこでも かべが どくん どくん ゆれるよ。"},
			{"course": "step2", "speed": 23.0, "second_delay": 0.8, "door_half": 2.0, "rim": true, "bubbles": 4, "rows": 3, "sway": 0.4, "heart": ["upper", "lower"], "heart_edge": -0.2, "bpm_add": 0, "gap_s": 1.2, "twist": "のみこんだ あわが おおきく ゆれるよ。よく みて よけよう。"},
		],
		# ミッションは「つぶを あつめる」（よける では ない：テストが なみの 場面 ぜんぶで「つぶ」の 字を 見る）
		"missions": [
			{"type": "reach", "text": "つぶを あつめて い（胃）へ いこう"},
		],
		# HUD の 文は みじかく（ピコの ふきだしは 画面の 下の まんなかを ふさぐ。なみの 上の 20 秒 ずっと 出て いた）
		"intro": "ひかる つぶを あつめよう！",
		"hints": [
			{"at": 6.0, "unless": "steered", "text": "← → キーで つぶの ほうへ うごこう。", "text_touch": "まるを よこに ひいて つぶを とろう。"},
		],
		"clear_say": "い（胃）の いりぐちに ついた！",
		"cards": {
			"stage": {"title": "しょくどう（食道）", "text": "たべものを い（胃）へ おくる くだ。\nながさは おとなで やく 25 センチ。\nきんにくで ぎゅっ、ぎゅっと おしおくる。\nこれを「ぜんどううんどう」というよ。\nだから さかだちしても、たべものは\nい（胃）へ いけるんだ！"},
			"food": {"title": "たべものの かたまり", "text": "よく かまないと、おおきな かたまりの まま\nのみこむ ことに なる。\nおおきな かたまりは\nのどや しょくどうに つまりやすいんだ。\nひとくち 30かい かむと いいよ。"},
			"epiglottis": {"title": "のどの わかれみち", "text": "のどには くうきの みち（きかん）と\nたべものの みち（しょくどう）が ある。\nのみこむ とき「ふた」（こうとうがい）が\nしまって、きかんを ふさぐんだ。\nあわてて たべると、ふたが まにあわず\n「むせる」ことが あるよ。"},
			"wave": {"title": "ぜんどううんどう", "text": "きんにくが なみのように じゅんばんに\nちぢんで、たべものを おしおくる うごき。\nごっくん 1かいで なみが 1つ。\nのみこんで 10びょう くらいで\nい（胃）に つくよ。\nい（胃）や ちょう（腸）も\nおなじ うごきだよ。"},
			"narrow": {"title": "せまい ところ", "text": "しょくどうには もともと\nせまい ところが 3つ あるよ。\nのどの すぐ したと、\nだいどうみゃくが よこを とおる ところと、\nい（胃）の すぐ てまえ。\nおおきな かたまりは ここで つかえやすいんだ。"},
			"door": {"title": "い（胃）の とびら", "text": "い（胃）の いりぐちは ふだんは しまっているよ。\nのみこむと ひらいて、\nたべものが とおると また しまる。\nだから い（胃）の なかみは\nしょくどうへ もどりにくいんだ。"},
			"air": {"title": "のみこんだ くうき", "text": "のむ ときは、くうきも すこし\nいっしょに のみこむよ。\nくうきは い（胃）に たまって、\n「げっぷ」に なって でて くるんだ。"},
			"heart": {"title": "しんぞうの となり", "text": "しょくどうの すぐ まえには\nしんぞうが あるよ。\nだから しょくどうの かべは\nしんぞうに あわせて どくん どくん ゆれるんだ。\nこどもの しんぞうは\nおとなより はやく うつよ。"},
		},
		"summary": {"title": "きょうの まとめ", "text": "しょくどうは きんにくの くだ。ぜんどううんどうで たべものを い（胃）へ おくる。\nよく かんで、ゆっくり のみこもう。"},
		"quiz": {"q": "しょくどうは どうやって たべものを おくる？", "choices": ["きんにくで ぎゅっと おす", "かぜで ふきとばす", "ころころ ころがす"], "answer": 0, "explain": "きんにくが なみのように ちぢむ「ぜんどううんどう」で おくるよ。"},
	},
	{
		"id": "stomach", "order": 3, "name": "い", "kanji": "胃", "title": "ぐるぐる いのなか",
		"difficulty": 1, "env": "stage_stomach", "kind": "arena", "bgm": "bgm_tummy",
		# はじめの 画面の まと：船から この m いないの てき・なかま（かべの さいぼう 1 と ピロリきん 5）の 上に、場面の はじめは
		# ふきだしと カードの しらせを 出さない（level.gd の _first_look_rect）
		"first_look": 10.0,
		"fog": Color("#9E4B49"), "ambient": Color(0.97, 1.0, 1.06), "fog_density": 0.012,
		"flow_speed": 0.0,
		# 見た目：納品の 雰囲気画 mood_stomach.png に 合わせた（docs/art_orders/W3_01_胃_取り込みの結果.md）。
		# "juice" は いえきの いけの 水面（hazard_pool.gd が 使う。光らない 琥珀色）
		# キャラクターの 光：たいようを 弱く（0.035）、まわりの 光を ほぼ 白（"ambient"、0.54）に して、ゲームの カメラで
		# キャラクターが 自分の 色に 近く 見える ように した（光の 当たる がわ 0.95〜1.1 倍、かげ 0.75〜0.9 倍（船の ライトが とどく 4 m では 0.8〜0.9）。前は 1.3〜1.45 倍で
		# 色が うすく とんだ）。面は たいようを light_gain で うけるので、たいようの 強さ × light_gain ＝ 0.45 を たもつ。
		# ミクロごうの ライト（lamp_gain）と "fill" の 光も 面の シェーダーで light_gain が かかるので、どちらも 0.24 / light_gain に して
		# 面の 見た目は 前と 同じ（docs/art_orders/W2_02_wallcell_3D化の結果.md 9 章）。
		"look": {
			"background": Color("#8E2E36"), "fog_color": Color("#A5313A"), "fog_depth": [22.0, 95.0], "fog_curve": 1.0,
			"tonemap": "linear", "exposure": 1.0,
			"ambient_energy": 0.54, "sun": Vector3(-32, 10, 0), "sun_energy": 0.035, "sun_color": Color("#FFE8D5"),
			"light_gain": 0.45 / 0.035, "light_wrap": 0.7, "lamp_gain": 0.24 * 0.035 / 0.45,
			"fill": Vector3(-12, 0, 0), "fill_energy": 0.24 * 0.035 / 0.45, "fill_color": Color("#FFE8D5"),
			"shadows": true, "shadow_opacity": 0.5, "shadow_blur": 3.0, "shadow_distance": 70.0, "shadow_size": 1024,
			"glow": 0.5, "glow_bloom": 0.03,
			"hemi_up": Color(0.5, 0.48, 0.48), "hemi_down": Color(0.66, 0.58, 0.6),
			"surfaces": {
				# ゆかの "tex_tint" は 前の (0.97, 0.81, 0.79) × FLOOR_MAX（blender/stage_stomach.py。段の 山の 明るい 色を 頂点の 色の 1 で 切らない
				# ために、ゆかの 頂点の 色を FLOOR_MAX で わって ある。平らな ところの 色は 前と 同じ）
				"floor": {"color": Color("#FDA086"), "tex_tint": Color(0.97 * 1.16, 0.81 * 1.40, 0.79 * 1.40)}, "wall": {"color": Color("#D45E5D"), "tex_tint": Color(1.04, 1.08, 1.0)},
				"ring": {"color": Color("#F4927A")}, "juice": {"color": Color("#CC8A26")},
			},
			"bubbles": {"count": 10, "center": Vector3(0, 4, 0), "extents": Vector3(20, 4, 24), "size": [0.2, 0.5], "color": Color(1.0, 0.95, 0.9, 0.45)},
		},
		"missions": [
			{"type": "defeat", "target": "pylori", "count": 4, "text": "ピロリきんを やっつけよう"},
			{"type": "cheer", "target": "wallcell", "count": 3, "text": "い（胃）の かべの さいぼうを おうえんしよう"},
			{"type": "reach", "text": "でぐちの ゴールへ いこう"},
		],
		"intro": "ここは い（胃）。オレンジいろの いけは いえき（胃液）、ミクロごうが とけちゃうから はいらないでね！ ピロリきんが かべを いじめているよ。",
		"hints": [
			{"at": 1.0, "text": "オレンジいろの いけ（いえき）に はいると ハートが へるよ。きをつけて！"},
			{"at": 14.0, "text": "なかまには さわるだけで おうえんできるよ。"},
		],
		"cards": {
			"stage": {"title": "い（胃）", "text": "い（胃）は たべものを ためる ふくろ。\nいえき（胃液）で どろどろに とかすよ。\nいえきは とても つよい「さん」。\nでも い（胃）の かべは ねんえき（粘液）で\nまもられているから だいじょうぶ。\nたべものは 2〜4じかん ここに いるよ。"},
			"pylori": {"title": "ピロリきん", "text": "い（胃）の かべに すみついて、\nかべを よわらせる ばいきん。\nらせんの からだで、しっぽ（べんもう）を\nくるくる まわして およぐよ。"},
			"wallcell": {"title": "い（胃）の かべの さいぼう", "text": "ねんえき（粘液）を だして、い（胃）を じぶんの いえきから まもっている。\nおうえんすると げんきに なるよ！"},
			"acid": {"title": "いえき（胃液）", "text": "たべものを とかす つよい さん。\nたべものと いっしょに はいってきた\nばいきんも たおすよ。\nほんとうの いえきは とうめいだよ。\nゲームでは オレンジいろに しているんだ。\nミクロごうは はいらないでね！"},
		},
		"summary": {"title": "きょうの まとめ", "text": "い（胃）は たべものを いえきで とかす ところ。\nかべは ねんえきで まもられている。よく かんで たべると、い（胃）も らくちん！"},
		"quiz": {"q": "いえき（胃液）の しごとは？", "choices": ["たべものを とかす", "ち（血）を きれいに する", "くうきを すう"], "answer": 0, "explain": "いえきは つよい さんで、たべものを どろどろに とかすよ。"},
	},
	{
		"id": "intestine", "order": 4, "name": "しょうちょう", "kanji": "小腸", "title": "じゅうもうの もり",
		"difficulty": 2, "env": "stage_intestine", "kind": "tube", "bgm": "bgm_tummy",
		"fog": Color("#D25262"), "ambient": Color(0.97, 1.0, 1.04), "fog_density": 0.012,
		"flow_speed": 0.8,
		# 見た目：納品の 雰囲気画 mood_intestine.png に 合わせた（docs/art_orders/W3_01_小腸_取り込みの結果.md）。キーの 説明は src/level/stage_look.gd の 先頭。
		# 形は blender/stage_intestine.py（輪の ひだ・じゅうもうの もり・ねんえきの つぶ）。おくは 赤い ままで 暗い 穴に しない（きりは かべの 色）。
		# キャラクターの 光は 胃と 同じ 作り：たいようを 弱く（0.08）、まわりの 光（0.6）を ほぼ 白に して、キャラクターが 自分の 色で 見える
		# （球で 測って 光の がわ 0.95〜0.98、かげ 0.89〜0.91。記録の 4.5）。面は 3 つの 積を たもつ：たいよう × light_gain ＝ 0.45、
		# "fill" と ミクロごうの ライトは 0.24。じゅうもう・房・ひだは カメラの 近くで あみめで ぬく（"near_fade"。船が うつる 画面の まん中 〜 下だけ。
		# はしは 0.35 倍の きょりまで）。ねんえきの つぶは ミントに 少し よせた 水色（水たまりや 氷に 見えない）。
		"look": {
			"background": Color("#D04F60"), "fog_color": Color("#D45466"), "fog_depth": [16.0, 120.0], "fog_curve": 1.0,
			"tonemap": "linear", "exposure": 1.0,
			"ambient_energy": 0.6, "sun": Vector3(-40, 10, 0), "sun_energy": 0.08, "sun_color": Color("#FFE4D9"),
			"light_gain": 0.45 / 0.08, "light_wrap": 0.7, "lamp_gain": 0.24 * 0.08 / 0.45,
			"fill": Vector3(-12, 0, 0), "fill_energy": 0.24 * 0.08 / 0.45, "fill_color": Color("#FFE4D9"),
			"glow": 0.5, "glow_bloom": 0.03,
			"hemi_up": Color(0.7, 0.68, 0.68), "hemi_down": Color(0.86, 0.78, 0.8),
			"surfaces": {
				"floor": {"color": Color("#FCAEB6"), "tex_tint": Color(1.0, 1.09, 1.07)}, "wall": {"color": Color("#DF7A7C"), "tex_tint": Color(1.06, 0.82, 0.9)},
				"fold": {"color": Color("#EE7682"), "near_fade": 2.4}, "villus": {"color": Color("#BEF06E"), "near_fade": 5.0}, "vbase": {"color": Color("#92BE52"), "near_fade": 5.0},
				"mucus": {"color": Color("#A4E2D8"), "rim": 0.4}, "deep": {"color": Color("#B23A4C")},
			},
		},
		"missions": [
			{"type": "collect", "target": "nutrient", "count": 6, "text": "えいようを あつめよう"},
			{"type": "deliver", "target": "villus", "count": 6, "text": "えいようを じゅうもうに とどけよう"},
			{"type": "reach", "text": "ちょうの おくの ゴールへ いこう"},
		],
		# 話の おわりの ひと場面（src/level/gut_finale.gd）：ゴールが ひらくと あくだまきんの むれが ゴールの 前を ふさぎ、
		# ぜんだまきんが おいはらう。場面で "finale": false に すると その 場面だけ 出ない（とおりみちでは もとから 出ない）
		"finale": {"gang": "akudama", "count": 3, "friends": "zendama",
			"start_say": "あくだまきんだ！ ぜんだまきん、たのむよ！",
			"win_say": "おうえんした なかまが おいはらって くれた！",
			"go_say": "ゴールへ いこう！"},
		"intro": "ここは しょうちょう（小腸）。ピカピカ ひかる えいようを あつめて、おおきな じゅうもうに とどけよう。むらさきの あくだまきんには きをつけて！",
		"hints": [
			{"at": 1.0, "text": "ひかる えいように さわると ひろえるよ。ひろったら みどりの おおきな じゅうもうに とどけよう。"},
			{"at": 15.0, "text": "みどりの ぜんだまきんは なかま。むらさきの あくだまきんは おくすりで やっつけよう。"},
		],
		"cards": {
			"stage": {"title": "しょうちょう（小腸）", "text": "しょうちょうは ながーい くだ。\nのばすと やく 6〜7 m も ある！\nかべには じゅうもう（絨毛）という\nこまかい でっぱりが いっぱい。\nえいよう（栄養）を きゅうしゅうして、\nち（血）に わたすんだ。"},
			"nutrient": {"title": "えいよう（栄養）", "text": "ブドウとう（うごく ちから）、アミノさん（からだを つくる）、ビタミン（からだを ととのえる）。\nどれも からだに ひつような ものだよ。"},
			"villus": {"title": "じゅうもう（絨毛）", "text": "しょうちょうの かべに ある、\nゆびのような でっぱり。\nぜんぶ ひろげると、\nきょうしつの はんぶんくらいの ひろさ。\nやく 30へいほうメートルも あるよ。\nだから えいようを たくさん とれるんだ。"},
			"zendama": {"title": "ぜんだまきん", "text": "おなかの なかに すむ いい きん。\nわるい きんが ふえるのを ふせいでくれる。\nヨーグルトや やさいが だいすき。"},
			"akudama": {"title": "あくだまきん", "text": "おなかの なかの わるい きん。\nふえすぎると おなかを こわすよ。\nあまい ものばかり たべて、\nやさいを たべないと ふえちゃうよ。"},
		},
		"summary": {"title": "きょうの まとめ", "text": "しょうちょうは えいようを きゅうしゅうする ところ。\nやさいや ヨーグルトで ぜんだまきんを ふやそう！"},
		"quiz": {"q": "えいようを きゅうしゅうするのは どこ？", "choices": ["しょうちょう", "ほね", "め"], "answer": 0, "explain": "しょうちょうの じゅうもうが えいようを きゅうしゅうするよ。"},
	},
	{
		"id": "vessel", "order": 5, "name": "けっかん", "kanji": "血管", "title": "どきどき ハイウェイ",
		"difficulty": 2, "env": "stage_vessel", "kind": "tube", "bgm": "bgm_tube",
		"fog": Color("#B02436"), "ambient": Color(0.97, 1.0, 1.04), "fog_density": 0.02,
		"flow_speed": 4.0,
		# 見た目：納品の 雰囲気画 mood_vessel.png に 合わせた（docs/art_orders/W3_01_血管_取り込みの結果.md）。キーの 説明は src/level/stage_look.gd の 先頭。
		# 形は blender/stage_vessel.py（ゆかの すじ 3 本・かべの 弧・流れの 帯・つぶ）。おくは 暗い 赤で 黒い 穴に しない。
		# キャラクターの 光は しょうちょうと 同じ 作り：たいようを 弱く、まわりの 光を ほぼ 白に して、せっけっきゅうが 自分の こい 赤で
		# 見える（ゆかと とけこまない）。面は 3 つの 積を たもつ。つぶ・帯は つやなし（あわに 見えない）。
		"look": {
			"background": Color("#A82034"), "fog_color": Color("#B02436"), "fog_depth": [10.0, 70.0], "fog_curve": 1.0,
			"tonemap": "linear", "exposure": 1.0,
			"ambient_energy": 0.62, "sun": Vector3(-40, 10, 0), "sun_energy": 0.1, "sun_color": Color("#FFD9D0"),
			"light_gain": 0.45 / 0.1, "light_wrap": 0.7, "lamp_gain": 0.24 * 0.1 / 0.45,
			"fill": Vector3(-12, 0, 0), "fill_energy": 0.24 * 0.1 / 0.45, "fill_color": Color("#FFD9D0"),
			"glow": 0.5, "glow_bloom": 0.03,
			"hemi_up": Color(0.7, 0.68, 0.68), "hemi_down": Color(1.0, 0.92, 0.94),
			"surfaces": {
				"floor": {"color": Color("#F87D77"), "tex_tint": Color(1.04, 1.1, 1.15)}, "wall": {"color": Color("#C44C52"), "tex_tint": Color(1.25, 1.2, 1.12)},
				"arc": {"color": Color("#E45159")}, "grain": {"color": Color("#F79593"), "rim": 0.0}, "band": {"color": Color("#F58982")},
				"deep": {"color": Color("#8A1A2A")},
			},
		},
		# ちの ながれ（見た目だけ。src/level/blood_stream.gd）：げんきな せっけっきゅうが くだの 上の ほうを 船より はやく ながれる
		"stream": {"count": 12, "speed": [11.0, 14.0], "ahead": 22.0, "scale": 0.9},
		"missions": [
			{"type": "cheer", "target": "rbc", "count": 5, "text": "せっけっきゅうを おうえんしよう"},
			{"type": "reach", "text": "しんぞうの いりぐちへ いこう"},
		],
		# 文は みじかく・少なく（ながれの ある くだは 17 秒ほどで おわる。場所の 名前は 上の 帯に 出て いる。
		# 前は 68 字の intro が 17 秒 出て、ヒントは 1 つも 出なかった）
		"intro": "せっけっきゅうに さわって おうえんしよう！",
		# せっけっきゅうは 船と 同じ はやさで ながれる：↑ を おさないと だれにも おいつかない（"unless": "cheered"。
		# ひとりでも おうえんした 子には 出さない。level.gd の hint_dropped）
		"hints": [
			{"at": 6.0, "unless": "cheered", "text": "↑ キーで はやく すすむと、せっけっきゅうに おいつけるよ。", "text_touch": "まるを うえに ひくと、はやく すすんで おいつけるよ。"},
			{"at": 8.0, "text": "きいろい かたまりは よけてね。"},
		],
		"cards": {
			"stage": {"title": "けっかん（血管）", "text": "ち（血）は けっかんを とおって からだじゅうを めぐる。\nさんそと えいようを はこび、いらないものを もちかえる。\nからだの けっかんを ぜんぶ つなぐと、ちきゅう 2しゅうはん（やく 10まん km）！"},
			"rbc": {"title": "せっけっきゅう（赤血球）", "text": "さんそを はこぶ あかい さいぼう。まんなかが へこんだ おせんべいの かたち。\nはいで さんそを つんで、からだじゅうに とどけるよ。ちの あかい いろは せっけっきゅうの いろなんだ。"},
			"cholesterol": {"title": "コレステロールの かたまり", "text": "あぶらの かたまり。たまりすぎると けっかんが せまくなって、ちが ながれにくくなる。\nやさいを たべて、からだを うごかそう。"},
		},
		"summary": {"title": "きょうの まとめ", "text": "ちは さんそと えいようを はこぶ。せっけっきゅうは さんその はこびや。\nけっかんは からだじゅうに はりめぐらされている。"},
		"quiz": {"q": "せっけっきゅうが はこぶ ものは？", "choices": ["さんそ", "おと", "ひかり"], "answer": 0, "explain": "せっけっきゅうは はいで さんそを つんで、からだじゅうへ はこぶよ。"},
	},
	{
		"id": "heart", "order": 6, "name": "しんぞう みぎ", "kanji": "右の心臓", "title": "はいへ おくる ポンプ",
		"difficulty": 2, "env": "stage_heart", "kind": "rooms", "bgm": "bgm_pump",
		"fog": Color(0.85, 0.25, 0.3), "ambient": Color(1.0, 0.7, 0.7), "fog_density": 0.015,
		"flow_speed": 1.5,
		"missions": [
			{"type": "gate", "count": 2, "text": "べん（ドア）を とおりぬけよう"},
			{"type": "reach", "text": "はいどうみゃくの でぐちへ いこう"},
		],
		"intro": "ドックン！ ここは しんぞう（心臓）の みぎがわ。からだから もどってきた ちを はいへ おくる ポンプだよ。ドアは ひらいた ときだけ とおれるよ。",
		"hints": [
			{"at": 1.0, "text": "あかい ドアが ひらいたら すすもう！ しまっている ときは まってね。"},
		],
		"cards": {
			"stage": {"title": "しんぞう（心臓）の みぎがわ", "text": "しんぞうは ちを おくりだす ポンプ。にぎりこぶしくらいの おおきさで、おとなで 1ぷんかんに やく 70かい、こどもは もっと はやく うつ。\nみぎの へや（しんぼう と しんしつ）は、からだから もどってきた ちを はいへ おくる。\nはいで さんそを もらった ちは、ひだりの へやに もどってくるよ。"},
			"valve": {"title": "べん（弁）", "text": "ちが さかさまに ながれないように する ドア。\n「ドックン」という しんぞうの おとは、べんが しまる おとなんだよ。"},
		},
		"summary": {"title": "きょうの まとめ", "text": "ちは しんぞうを 2かい とおる。みぎがわは ちを はいへ おくる ポンプ。\nべんが ぎゃくもどりを ふせいでいる。"},
		"quiz": {"q": "しんぞうの みぎの へやから、ちは どこへ いく？", "choices": ["はい", "あし", "くち"], "answer": 0, "explain": "みぎの へやの ちは、はいへ いって さんそを もらうよ。"},
	},
	{
		"id": "lungs", "order": 7, "name": "はい", "kanji": "肺", "title": "ふわふわ はいほうと ウイルスだいおう",
		"difficulty": 3, "env": "stage_lungs", "kind": "arena", "bgm": "bgm_air",
		"fog": Color(0.85, 0.75, 0.9), "ambient": Color(0.95, 0.9, 1.0), "fog_density": 0.01,
		"flow_speed": 0.0,
		"missions": [
			{"type": "cheer", "target": "wbc", "count": 3, "text": "はっけっきゅうを おうえんしよう"},
			{"type": "boss", "target": "boss_virus", "count": 1, "text": "かぜウイルスだいおうを やっつけよう"},
			{"type": "reach", "text": "ゴールへ いこう"},
		],
		# HUD の 文は「いま 何を するか」だけ（2 行まで。前の 5 行は ふきだしが ミクロごうを かくした）。
		# ちが ここで さんそを もらう こと・はいほう（肺胞）は カード "stage"、みぎの へやから くる ことは しんぞう みぎの カード
		# どう おうえんするか（さわる）は 1 びょうの ヒントが 言う（同じ ことを 2 回 言わない）
		"intro": "はっけっきゅうと いっしょに かぜウイルスだいおうを やっつけよう！",
		"hints": [
			# さわりかたの ヒントは、もう ひとりでも おうえんした 子には 出さない（前は 3 つとも おうえんした あとに 出た）
			{"at": 1.0, "text": "しろい はっけっきゅうに さわると、いっしょに たたかってくれるよ。", "unless": "cheered_any"},
			# 「ひかった とき」とは 言わない：おくすりが きくのは ふたが ひらいて いる あいだ（コアは ひかるが、子どもが 見るのは ふた）
			{"at": 12.0, "text": "だいおうは まんなかの ふたが ひらいた ときだけ、おくすりが きくよ！"},
		],
		"cards": {
			"stage": {"title": "はい（肺）", "text": "はいは いきを する ところ。すいこんだ くうきから さんそを ちに わたし、いらない にさんかたんそを だす。\nそれを するのが はいほう（肺胞）という ちいさな ふくろ。3おく〜5おくこも ある！"},
			"wbc": {"title": "はっけっきゅう（白血球）", "text": "ばいきんや ウイルスと たたかう、からだの ぼうえいたい。\nわるいものを たべたり、こうげきしたり する。おうえんすると がんばってくれる！"},
			"virus": {"title": "かぜウイルス", "text": "とても ちいさくて、さいぼうの なかに はいって ふえる。\nてあらい・うがい・マスクで ふせごう。"},
			"boss_virus": {"title": "かぜウイルスだいおう", "text": "ウイルスの ボス。ときどき からだの まんなかが ひらいて ひかる。\nそのときが チャンス！ おくすりを あてよう。"},
		},
		"summary": {"title": "きょうの まとめ", "text": "はいは さんそと にさんかたんそを とりかえる ところ。\nはっけっきゅうは からだを まもる ぼうえいたい。てあらい・うがいで おうえんしよう！"},
		"quiz": {"q": "ばいきんと たたかうのは だれ？", "choices": ["はっけっきゅう", "ほね", "かみのけ"], "answer": 0, "explain": "はっけっきゅうは からだの ぼうえいたい。ばいきんや ウイルスと たたかうよ。"},
	},
	{
		"id": "heart2", "order": 8, "name": "しんぞう ひだり", "kanji": "左の心臓", "title": "からだじゅうへ おくる ポンプ",
		"difficulty": 2, "env": "stage_heart2", "kind": "rooms", "bgm": "bgm_pump",
		"fog": Color(0.82, 0.2, 0.28), "ambient": Color(1.0, 0.68, 0.68), "fog_density": 0.015,
		"flow_speed": 1.8,
		"missions": [
			{"type": "gate", "count": 2, "text": "べん（ドア）を とおりぬけよう"},
			{"type": "reach", "text": "だいどうみゃくの でぐちへ いこう"},
		],
		"intro": "はいから もどってきた！ ここは しんぞうの ひだりがわ。さんそを つんだ ちを、だいどうみゃくから からだじゅうへ おくるよ。",
		"hints": [
			{"at": 1.0, "text": "ひだりの しんしつは いちばん ちからもち。ドアが ひらいたら いっきに すすもう！"},
		],
		"cards": {
			"stage": {"title": "しんぞう（心臓）の ひだりがわ", "text": "ひだりの へや（しんぼう と しんしつ）は、はいで さんそを もらった ちを だいどうみゃくから からだじゅうへ おくりだす。\nからだじゅうに おくるから、ひだりの しんしつの かべは いちばん あつくて つよい。"},
			"aorta": {"title": "だいどうみゃく（大動脈）", "text": "からだで いちばん ふとい けっかん。おとなで ゆびくらいの ふとさ。\nしんぞうから でた ちを、あたまから あしまで からだじゅうに とどける。"},
		},
		"summary": {"title": "きょうの まとめ", "text": "ちの たび：からだ → みぎの しんぞう → はい → ひだりの しんぞう → からだじゅう。\nこれを 1ぷんかんに なんども くりかえしているよ。"},
		"quiz": {"q": "はいで さんそを もらった ちは、つぎに どこへ？", "choices": ["しんぞうの ひだりの へや", "い（胃）", "はな"], "answer": 0, "explain": "はいから もどった ちは ひだりの へやに はいって、からだじゅうへ おくられるよ。"},
	},
	{
		"id": "brain", "order": 9, "name": "のう", "kanji": "脳", "title": "ピカピカ しんけいの もり",
		"difficulty": 3, "env": "stage_brain", "kind": "arena", "bgm": "bgm_spark",
		"fog": Color(0.75, 0.7, 0.95), "ambient": Color(0.9, 0.9, 1.0), "fog_density": 0.012,
		"flow_speed": 0.0,
		"missions": [
			{"type": "sequence", "count": 3, "text": "しんごうの じゅんばんを おぼえよう"},
			{"type": "reach", "text": "ゴールへ いこう"},
		],
		# HUD の 文は「いま 何を するか」だけ（2 行まで）。さいしょの 見本は この ふきだしが きえて から はじまる
		# （Level._sequence_tick）ので、長いと 見本が おそく なる（前は 3 行で 16.5 秒 またせた）。
		# 見本の あとの「きみの ばん！…」が やる ことを もう 一度 言うので、ヒントは 同じ ことを くりかえさない
		"intro": "ひかる じゅんばんを よく みて、おなじ じゅんばんに さわってね。",
		"hints": [
			{"at": 24.0, "text": "わすれても だいじょうぶ。まちがえたら、もう いちど みせて くれるよ。"},
		],
		"cards": {
			"stage": {"title": "のう（脳）", "text": "のうは からだの しれいとう（司令塔）。みる・きく・かんがえる・おぼえる・うごかす、ぜんぶ のうの しごと。\nからだじゅうに しんけい（神経）という でんせんが のびていて、しんごうを びゅんと おくる。\nはやい しんけいだと、そのはやさは びょうそく 100 m いじょう！"},
			"neuron": {"title": "しんけいさいぼう（ニューロン）", "text": "ほかの さいぼうと てを つないで、しんごうを リレーする。\nのうには やく 860おくこ（1000おくこ ちかく）も あるんだよ。"},
		},
		"summary": {"title": "きょうの まとめ", "text": "のうは からだの しれいとう。しんけいで からだじゅうに めいれいを おくる。\nよく ねると、おぼえた ことが あたまに ととのうよ。"},
		"quiz": {"q": "からだを うごかす めいれいを だすのは？", "choices": ["のう", "い（胃）", "つめ"], "answer": 0, "explain": "のうが めいれいを だして、しんけいが それを つたえるよ。"},
	},
	{
		"id": "nose", "order": 10, "name": "はな", "kanji": "鼻", "title": "くしゃみで だっしゅつ！",
		"difficulty": 3, "env": "stage_nose", "kind": "tube", "bgm": "bgm_air",
		"fog": Color(0.98, 0.82, 0.75), "ambient": Color(1.0, 0.95, 0.9), "fog_density": 0.02,
		"flow_speed": 7.0,
		"missions": [
			{"type": "reach", "text": "くしゃみに のって そとへ とびだそう"},
		],
		"intro": "はなちゃんは もう げんき！ さいごは はな（鼻）から だっしゅつだ。くしゃみの かぜに のって、はなげと ほこりを よけながら ゴールへ！",
		"hints": [
			{"at": 1.0, "text": "かぜが つよい！ はなげと ほこりに ぶつからないように ハンドルを きろう。"},
		],
		"cards": {
			"stage": {"title": "はな（鼻）", "text": "はなは くうきの いりぐち。すいこんだ くうきを あたためて、しめらせて、ほこりを とりのぞく。\nはなげと ねんえき（はなみず）が フィルターの やくめを しているよ。においを かんじるのも はなの しごと。"},
			"sneeze": {"title": "くしゃみ", "text": "はなに はいった ほこりや ウイルスを ふきとばす、からだの しくみ。\nはやいものだと じそく 100 km ちかく！ くしゃみは てじゃなく、うでで おさえようね。"},
			"dust": {"title": "ほこり", "text": "くうきの なかの ちいさな ごみ。はなげと はなみずが とりのぞいてくれる。"},
		},
		"summary": {"title": "きょうの まとめ", "text": "はなは くうきを あたためて そうじする フィルター。\nくしゃみは からだを まもる だいじな しくみだよ。"},
		"quiz": {"q": "はなの しごとは どれ？", "choices": ["くうきを あたためて そうじする", "ほねを つくる", "ち（血）を おくる"], "answer": 0, "explain": "はなは くうきを あたためて、しめらせて、ほこりを とる フィルターだよ。"},
	},
]

## 生き物・物の表示名（ずかん・HUD 用）
const KIND_NAMES := {
	"mushiba": "むしばきん", "pylori": "ピロリきん", "akudama": "あくだまきん", "virus": "かぜウイルス",
	"boss_virus": "かぜウイルスだいおう", "cholesterol": "コレステロールの かたまり", "food": "たべものの かたまり",
	"rbc": "せっけっきゅう", "wbc": "はっけっきゅう", "zendama": "ぜんだまきん", "wallcell": "い（胃）の かべの さいぼう",
	"villus": "じゅうもう", "nutrient": "えいよう", "neuron": "しんけいさいぼう", "acid": "いえき",
	"valve": "べん", "wave": "ぜんどううんどう", "dust": "ほこり", "sneeze": "くしゃみ", "tooth": "は", "epiglottis": "のどの わかれみち",
	"heart_item": "げんきの つぶ", "saliva": "だえき",
}


func get_stage(id: String) -> Dictionary:
	for s in STAGES:
		if s["id"] == id:
			return s
	push_error("unknown stage: %s" % id)
	return {}


## 場所の だんの 数（"ladder" の step 番めの 行。1 から。さいごの 行より 先は さいごの 行）。"ladder" が 無ければ 空
func ladder_row(stage: Dictionary, step: int) -> Dictionary:
	var rows: Array = stage.get("ladder", [])
	if rows.is_empty():
		return {}
	return (rows[clampi(step, 1, rows.size()) - 1] as Dictionary).duplicate(true)


func stage_ids() -> Array[String]:
	var out: Array[String] = []
	for s in STAGES:
		out.append(s["id"])
	return out


func card(stage_id: String, key: String) -> Dictionary:
	var s := get_stage(stage_id)
	if s.is_empty():
		return {}
	var cards: Dictionary = s.get("cards", {})
	return cards.get(key, {})


func kind_name(kind: String) -> String:
	return KIND_NAMES.get(kind, kind)
