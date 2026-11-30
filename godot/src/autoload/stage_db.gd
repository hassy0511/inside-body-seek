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
		# とおりみち（"pass"）の ときは むしばの あなを ぬりつぶす（ほかの 人の くちに むしばが あるように 見せない）。
		# {メッシュ名: [[中心（GLB の 中の 位置）, 半径 m], …]}。まるの 中の 頂点の 色を まわりの はの 色に する（Level._clean_spots）。
		# GLB を 作りなおす ときは あなを べつの 部品（Cavity_*）に して、これは 消す
		# ゴールの おくの のどの くだを ふさぐ 見えない 箱（[中心, 半分の 大きさ]。Godot の 座標。Level._build_plugs）。
		# ゴール（MK_goal、z ≈ -76）の 3.5 m おく。ゴールの 当たり（半径 2.4 m）には かからない。
		# GLB を 作りなおす ときに blender/stage_mouth.py で のどを ふさいだら、これは 消す
		"plugs": [[Vector3(0.0, -4.0, -79.5), Vector3(12.0, 12.0, 0.5)]],
		"pass_clean": {"Teeth": [[Vector3(-8.38, 0.39, 4.74), 1.5], [Vector3(8.32, 0.26, 4.58), 1.5]]},
		"missions": [
			{"type": "defeat", "target": "mushiba", "count": 4, "text": "むしばきんを やっつけよう"},
			{"type": "reach", "text": "のどの おくの ゴールへ いこう"},
		],
		"intro": "ここは くち（口）の なか。は（歯）の あいだに むしばきんが かくれているよ。おくすりで やっつけよう！",
		"hints": [
			{"at": 1.0, "text": "← → キーで むきを かえるよ。↑ キーで まえへ すすむ。↓ キーで うしろへ。スティックでも できるよ。", "text_touch": "ひだりの まるを ゆびで よこに ひくと むきが かわるよ。うえに ひくと まえへ すすむ。"},
			{"at": 9.0, "text": "スペースキー（Aボタン）で おくすりを だすよ。ミクロごうの まえに いる むしばきんを ねらうんだ！", "text_touch": "みぎの おおきな「おくすり」ボタンで うつよ。ミクロごうの まえに いる むしばきんを ねらうんだ！"},
		],
		"cards": {
			"stage": {"title": "くち（口）", "text": "おとなの は（歯）は 32ほん、\nこどもの は（歯）は 20ほん。\nした（舌）は あじを かんじて、\nたべものを のどへ おくる。\nだえき（つば）は くちの なかを まもり、\nたべものを やわらかく するよ。"},
			"mushiba": {"title": "むしばきん", "text": "むしばの もとに なる ばいきん。\nあまい たべものの のこりかすを たべて、\nは（歯）を とかす「さん」を だすよ。\nはみがきで やっつけよう！"},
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
				"mucus": {"color": Color("#FFC0C0"), "rim": 0.6}, "cartilage": {"color": Color("#F8D2BC"), "rim": 0.2},
				"trachea": {"color": Color("#9A2C3A")}, "deep": {"color": Color("#A6303C")},
			},
		},
		# なみ（ぜんどううんどう）：src/level/peristalsis.gd。かたまり（"lumps"）は 場面の データで 出す（カルテ 2）
		"waves": {"every": 3.0, "speed": 20.0, "body_cm": 25.0},   # body_cm：左上の 数を 本物の 長さに なおす（カードの「やく 25 センチ」。テストが くらべる）
		"missions": [
			{"type": "reach", "text": "しょくどうを くだって い（胃）へ いこう"},
		],
		"intro": "ここは しょくどう（食道）。うしろから くる なみに のって、い（胃）まで くだろう。",
		"hints": [
			{"at": 12.0, "text": "← → キーで よこに うごけるよ。はたの ところから やりなおせるよ。", "text_touch": "ひだりの まるを よこに ひくと よこに うごけるよ。はたの ところから やりなおせるよ。"},
		],
		"clear_say": "い（胃）の いりぐちに ついた！",
		"cards": {
			"stage": {"title": "しょくどう（食道）", "text": "たべものを い（胃）へ おくる くだ。\nながさは やく 25 センチ。\nきんにくで ぎゅっ、ぎゅっと おしおくる。\nこれを「ぜんどううんどう」というよ。\nだから さかだちしても、たべものは\nい（胃）へ いけるんだ！"},
			"food": {"title": "たべものの かたまり", "text": "よく かまないと、おおきな かたまりの まま\nのみこむ ことに なる。\nおおきな かたまりは\nのどや しょくどうに つまりやすいんだ。\nひとくち 30かい かむと いいよ。"},
			"epiglottis": {"title": "のどの わかれみち", "text": "のどには くうきの みち（きかん）と\nたべものの みち（しょくどう）が ある。\nのみこむ とき「ふた」（こうとうがい）が\nしまって、きかんを ふさぐんだ。\nあわてて たべると、ふたが まにあわず\n「むせる」ことが あるよ。"},
			"wave": {"title": "ぜんどううんどう", "text": "きんにくが なみのように じゅんばんに\nちぢんで、たべものを おしおくる うごき。\nい（胃）や ちょう（腸）も、\nおなじ うごきで たべものを おくるよ。"},
		},
		"summary": {"title": "きょうの まとめ", "text": "しょくどうは きんにくの くだ。ぜんどううんどうで たべものを い（胃）へ おくる。\nよく かんで、ゆっくり のみこもう。"},
		"quiz": {"q": "しょくどうは どうやって たべものを おくる？", "choices": ["きんにくで ぎゅっと おす", "かぜで ふきとばす", "ころころ ころがす"], "answer": 0, "explain": "きんにくが なみのように ちぢむ「ぜんどううんどう」で おくるよ。"},
	},
	{
		"id": "stomach", "order": 3, "name": "い", "kanji": "胃", "title": "ぐるぐる いのなか",
		"difficulty": 1, "env": "stage_stomach", "kind": "arena", "bgm": "bgm_tummy",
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
				"floor": {"color": Color("#FDA086"), "tex_tint": Color(0.97, 0.81, 0.79)}, "wall": {"color": Color("#D45E5D"), "tex_tint": Color(1.04, 1.08, 1.0)},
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
		"fog": Color(0.75, 0.15, 0.2), "ambient": Color(1.0, 0.6, 0.6), "fog_density": 0.02,
		"flow_speed": 4.0,
		"missions": [
			{"type": "cheer", "target": "rbc", "count": 5, "text": "せっけっきゅうを おうえんしよう"},
			{"type": "reach", "text": "しんぞうの いりぐちへ いこう"},
		],
		"intro": "えいようは ちに のって はこばれる。ここは けっかん（血管）！ ながれに のって、せっけっきゅうを おうえんしながら しんぞうを めざそう。",
		"hints": [
			{"at": 1.0, "text": "ちの ながれに のると とても はやい！ きいろい かたまりは よけてね。"},
			{"at": 10.0, "text": "あかい せっけっきゅうに さわって おうえんしよう。"},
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
		"intro": "しんぞうの みぎの へやから きた ちが、ここで さんそを もらうよ。ここは はい（肺）の はいほう（肺胞）。かぜウイルスだいおうが いる！ はっけっきゅうを おうえんして、いっしょに たたかおう。",
		"hints": [
			{"at": 1.0, "text": "しろい はっけっきゅうに さわると、いっしょに たたかってくれるよ。"},
			{"at": 12.0, "text": "だいおうは まんなかが ひかった ときだけ おくすりが きくよ！"},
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
		"intro": "ここは のう（脳）。しんけいが ひかる じゅんばんを よく みて、おなじ じゅんばんに さわってね。3かい せいこうすると クリア！",
		"hints": [
			{"at": 1.0, "text": "ひかった じゅんばんを おぼえて、おなじ じゅんばんに しんけいに さわろう。"},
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
	"heart_item": "げんきの つぶ",
}


func get_stage(id: String) -> Dictionary:
	for s in STAGES:
		if s["id"] == id:
			return s
	push_error("unknown stage: %s" % id)
	return {}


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
