# W4-01 UI（画面の部品）

納品した順：1、2、3

## 納品物

- `consult_bg.png`：相談の画面の背景。1920×1080、不透明。
- `panel_9.png`、`bubble_9.png`、`bubble_talk_{pico,hana,kenta,papa,jiji}_9.png`：白い札とふきだし。各192×192、透過。
- `card_9.png`、`karte_paper_9.png`：ものしりカードとカルテの紙。各256×256、透過。
- `chip_9.png`：原因のタイプの札。96×96、透過。
- `button_9.png`、`button_pressed_9.png`、`button_disabled_9.png`、`button_yellow_9.png`、`button_green_9.png`、`button_sky_9.png`：共通形のボタン。各128×128、透過。
- `consult_bg_r2.png`：ハートを加え、丸窓を4:3でも切れない位置に収めた背景。1920×1080、不透明。
- `panel_9_r2.png`、`bubble_9_r2.png`、`bubble_talk_{pico,hana,kenta,papa,jiji}_9_r2.png`、`card_9_r2.png`、`karte_paper_9_r2.png`、`chip_9_r2.png`、`button_9_r2.png`、`button_pressed_9_r2.png`、`button_disabled_9_r2.png`、`button_yellow_9_r2.png`、`button_green_9_r2.png`、`button_sky_9_r2.png`：角丸・ふちを修正した16枚。元画像は残した。
- `heart_full.png`、`heart_empty.png`、`star_full.png`、`star_empty.png`：元気と評価の2状態。形と位置を共用し、色だけを切り替える。
- `mission_dot_todo.png`、`mission_dot_done.png`、`icon_pause.png`：HUDの輪、完了チェック、ポーズ記号。
- `ribbon_card.png`、`icon_lock.png`、`icon_karte.png`：見出しリボン、未開放の錠、カルテのしるし。
- `guess_marker_{pink,mint,yellow,done}.png`：からだの地図に置く4色の丸いしるし。
- `karte_clip.png`、`stamp_pattern_{a,b,c,d,e,f}.png`、`stamp_kansei.png`、`result_banner.png`：カルテの金具、原因の6種類のはんこ、はなまる、上部の飾り。
- `mission_dot_done_r2.png`、`result_banner_r2.png`、`stamp_pattern_f_r2.png`：順2の修正版。元画像は残した。
- `title_keyvisual.png`、`title_logo.png`：順3のタイトル背景とロゴ。
- `button_focus_9.png`、`icon_power.png`、`touch_stick_base.png`、`touch_stick_knob.png`、`touch_button_medicine.png`、`touch_button_dash.png`：順3のフォーカス輪、パワーとタッチ操作。
- `talk_banner.png`、`karte_icon_what.png`、`karte_icon_why.png`、`karte_icon_next.png`：順3の見出し札とカルテの見出し記号。
- `stamp_pass_wave_1.png`〜`stamp_pass_wave_3.png`、`stamp_pass_drop_1.png`〜`stamp_pass_drop_3.png`：順3の通過スタンプ6枚。

## デザインの説明

A-model の UI 見本に合わせ、黒い輪郭線、細かな模様、厚い光沢を用いず、広い単色の面と大きな角丸で統一した。文字が重なる中央は明るい1色とし、ふきだしの三角のしっぽと文字は描かなかった。ボタンは同じ形の色違いとし、ピンク・みどり・黄・水色のゲーム内の意味を守った。診療所背景は人物とふきだしを重ねるため、中央を低コントラストのクリーム色にした。

## 色見本・9分割の仕様

| 修正版ファイル | 角の範囲 | 角の丸みの半径（px） | ふちの太さ | 中央の色 | ふちの色 | 材質 |
|---|---:|---:|---:|---|---|---|
| `panel_9_r2.png` | 64 px | 56 | 8 px | #FFFFFF | #FFB8CC | つやなし |
| `bubble_9_r2.png` | 64 px | 56 | 8 px | #FFFFFF | #9EDBFF | つやなし |
| `bubble_talk_pico_9_r2.png` | 64 px | 60 | 12 px | #FFFFFF | #BFEBFF | つやなし |
| `bubble_talk_hana_9_r2.png` | 64 px | 60 | 12 px | #FFFFFF | #FFB8CC | つやなし |
| `bubble_talk_kenta_9_r2.png` | 64 px | 60 | 12 px | #FFFFFF | #9EDBFF | つやなし |
| `bubble_talk_papa_9_r2.png` | 64 px | 60 | 12 px | #FFFFFF | #99E6BF | つやなし |
| `bubble_talk_jiji_9_r2.png` | 64 px | 60 | 12 px | #FFFFFF | #FFDB59 | つやなし |
| `card_9_r2.png` | 80 px | 60 | 12 px | #FFFAF2 | #F2C744 | つやなし |
| `karte_paper_9_r2.png` | 80 px | 40 | 6 px | #FFFAF2 | #D9991A | つやなし |
| `chip_9_r2.png` | 32 px | 24 | 6 px | #FFF5EB | #D96B40 | つやなし |
| `button_9_r2.png` | 48 px | 44 | 6 px（下12 px） | #FFB8CC | #ED8CAD | つやなし |
| `button_pressed_9_r2.png` | 48 px | 44 | 6 px | #ED8CAD | #D9739A | つやなし |
| `button_disabled_9_r2.png` | 48 px | 44 | 6 px（下12 px） | #E0DBDE | #BFB8BD | つやなし |
| `button_yellow_9_r2.png` | 48 px | 44 | 6 px（下12 px） | #FFDB59 | #D9991A | つやなし |
| `button_green_9_r2.png` | 48 px | 44 | 6 px（下12 px） | #99E6BF | #59B380 | つやなし |
| `button_sky_9_r2.png` | 48 px | 44 | 6 px（下12 px） | #9EDBFF | #4D8CCC | つやなし |

`consult_bg_r2.png` の絵から測った代表色：かべ #FCF1E5、かべ下のうすい帯 #FDECD9、ゆか #FEDBBA、ハート #FEBEBC。窓の空は淡い水色、いすは黄とピンク。背景は弱い色の変化があるが、人物・ふきだし・札を置く中央は無地に近い。

## 寸法と配置

9分割の画像は表の寸法・角範囲を守り、中央と伸縮する4辺は1色・1列／1行を繰り返す。四すみは生成された丸みを基に左右上下を対称にした。すべての外辺は画像のふちに接し、丸みの外側は完全透明。`consult_bg.png` は上方右端に丸窓、下の床の左寄りに小さないす2脚を置き、中央の見出し・人物・ふきだし・ボタン用の広い面を空けた。人物の3D化はこの発注の対象外。

## 類似チェック

共通ルールの既存作品と、発注書4章の実在アプリ・病院の赤い十字・有名キャラクターを確認。背景は文字や医療器具を置かず、ハートや丸い家具に近い柔らかい室内とした。札とボタンは既存アプリ固有の印・ロゴ・操作記号を入れず、汎用の角丸面にした。類似を理由とする追加の描き直しは不要だった。

## 画像処理と発注書との差

診療所背景と9分割の元絵は画像生成機能で描いた。9分割は発注書2.2の許可範囲で、画像生成済みの原画を元に角の透明部・ふち・指定色を画像処理した。`bubble_9.png` と5枚の `bubble_talk_*_9.png`、6枚の `button*_9.png` は生成した共通形の色違いとして仕上げた。角のかざりは9分割時の読みやすさを優先して省いた。初回はボタンの下辺を厚くしなかったが、修正版で5枚の下辺を12 pxにした。`consult_bg_r2.png` は原画を参照して画像生成機能で編集し、指定寸法への縮小だけを行った。

## 残りの順

4：優先Cの13枚。

## 順2：色・寸法・材質

順2の23枚はすべて透過PNG。絵は画像生成機能で描き、単色への色合わせ・切り抜き・指定サイズへの縮小・外縁1 pxのアンチエイリアスで仕上げた。面はつやなしの平塗り、外の余白は透明。ハートとほしはそれぞれ同じ生成形状を再利用し、2状態の形・位置・アルファを一致させた。よそうのしるし4枚も同じ生成形状を使った。

| ファイル | 実測寸法と色（hex） | 材質・仕上げ |
|---|---|---|
| `heart_full.png`、`heart_empty.png` | 96×96、外形84×77 px、ふち約6 px。中：#EF6B6B／#D8D0D4、ふち：#FFF9F1 | 平塗り、同形色違い |
| `star_full.png`、`star_empty.png` | 128×128、外形116×111 px、ふち約6 px。中：#FFDB59／#EDE8EB、ふち：#D9991A／#CFC6CC | 平塗り、同形色違い |
| `mission_dot_todo.png`、`mission_dot_done.png` | 48×48、外形約40 px。todo：#8C7F85、輪約4 px。done：#59B380、チェック#FFFFFF | 平塗り |
| `icon_pause.png` | 96×96、#452938、外形69×80 px | 平塗り、丸い棒2本 |
| `ribbon_card.png` | 400×80、外形392×72 px。中：#FFE9A6、ふち：#F2C744 | 平塗りの左右対称リボン、文字なし |
| `icon_lock.png` | 96×96、外形70×84 px。体：#FFFFFF、つる・かぎあな：#A89DAB | 平塗り |
| `icon_karte.png` | 96×96、外形65×84 px。板：#E8B04A、紙：#FFFAF2、金具：#A89DAB、ハート：#EF6B6B | 平塗り |
| `guess_marker_pink.png`、`guess_marker_mint.png`、`guess_marker_yellow.png`、`guess_marker_done.png` | 152×152、外径約144 px、外輪約6 px・白輪約4 px。中／外輪：#FFB8CC／#ED8CAD、#99E6BF／#59B380、#FFDB59／#D9991A、#E6E0E3／#BFB8BD。白輪#FFFFFF | 平塗り、同形色違い、文字なし |
| `karte_clip.png` | 320×120、外形304×62 px。金具：#B8BEC8、ハイライト：#FFFFFF | 平塗り、下辺は水平 |
| `stamp_pattern_a.png`〜`stamp_pattern_f.png` | 各128×128、外径約114〜116 px、輪約6 px。インク：#D96B40 の1色 | 透明地に単色印影。順に、ばいきん・ばんそうこう・カレンダー・警報ベル・場所ピン・ハートの診療所 |
| `stamp_kansei.png` | 256×256、外形234×240 px。#E65980 の1色 | 透明地のうずまきと花びら6枚 |
| `result_banner.png` | 1200×200。紙ふぶきと花：#FFB8CC、#FFDB59、#9EDBFF、#99E6BF | 平塗り。中央 x300〜900 の下2/3は透明 |
| `stamp_pattern_f_r2.png` | 128×128、外径約116 px。インク：#D96B40 の1色 | 平らな屋根の四角い診療所。窓2つ・扉1つ・壁の上部にハート1つ。十字・H・文字なし |

`ribbon_card.png` の左右の切れこみは生成形状を残したため、発注書の左右各60 pxより内側が短い。`mission_dot_todo.png` の輪、`guess_marker_*` の二重輪、`stamp_pattern_*` の外輪も、発注書の指定値より約2 px細い（許容差の下限）。9分割16枚と `consult_bg_r2.png` は、2.5章の決定どおり変更していない。

## 順2：類似チェック

実在のアプリの固有アイコン、赤い十字、ブランドのマーク、文字に見える印を入れていない。はんこのAは短い突起と点の目を持つ汎用のばいきんの記号とし、納品済みの敵や著名キャラクターの固有形を写していない。Fの建物にはハートを置き、十字と「H」は描いていない。

## 修正履歴

- 2026-11-30：9分割16枚を `_r2` で追加。外角半径を表の56・60・40・24・44 pxにそろえ、内角も同心にした。外角の1〜2 pxをアンチエイリアスにし、押していないボタン5枚の下ふちを12 px、押したボタンを6 pxにした。原画は画像生成済みのものを使い、発注書2.2で許された画像処理で仕上げた。
- 2026-11-30：`consult_bg_r2.png` を追加。かべ左上に淡いハート1個、丸窓全体を x 1400〜1660・y 30〜195 内へ移動・縮小した。かべ・帯・床の代表色を実際の絵から測って更新した。
- 2026-12-02：`mission_dot_done_r2.png` のチェック左上にあった37画素の透明な穴を、円と同じ #59B380 で埋めた。チェックと外形は変更していない。`result_banner_r2.png` は下辺で切れていた左下の紙ふぶきと右下の花を削除し、他の形の位置と中央の透明域を保った。`stamp_pattern_f_r2.png` は画像生成で四角い診療所を描き、元の丸枠を保った。順2の表に、実際のはなまるの花びらが6枚であることと、修正版の診療所の絵がらを記録した。

## 順3：色・寸法・仕上げ（2026-12-03）

18枚とも画像生成機能で描いた。背景は指定の1920×1080に縮小し、ロゴとアイコンは透明余白を整理して指定サイズに縮小した。フォーカス輪は画像生成した角を基に、発注書2.2で許された9分割の帯のコピーと色・アルファの調整を行った。タッチ操作の丸は画像生成した外形の内側でふちの色と太さを合わせた。

| ファイル | 実測寸法・主な色（hex） | 材質・仕上げ |
|---|---|---|
| `title_keyvisual.png` | 1920×1080。壁の外側 #E1646F、床の中央 #FB9495、遠くの光 #FEEBDA | 不透明。中央と右下を無地に近くした柔らかい面 |
| `title_logo.png` | 1600×700。文字 #452938・#E65980、ふち #FFF9F1。文字とふちは中央90%以内 | 透過。2行とも指定のひらがな6字 |
| `button_focus_9.png` | 128×128、角の範囲60 px、外角半径約56 px、内角半径約46 px、輪10 px。#5C42B8 | 透過。まん中と外側は透明、四辺の帯は1色 |
| `icon_power.png` | 96×96、外形83×84 px。あわ #8FE6CB、光 #FFF9F1 | 透過。丸いあわと4つの先の光、カプセルなし |
| `touch_stick_base.png` | 256×256、外径約240 px、ふち10 px。#FFFFFF／#C9D6E2 | 透過。4方向の三角を内側に置く |
| `touch_stick_knob.png` | 128×128、外径約112 px、ふち8 px。#FFFFFF／#FFB8CC | 透過。中央は白1色 |
| `touch_button_medicine.png` | 200×200、外径約184 px、ふち8 px。台 #E6FAFF、ふち #7FD3EA、あわ #99E8F7 | 透過。大きなあわ1つと小さなあわ2つ |
| `touch_button_dash.png` | 140×140、外径約128 px、ふち8 px。台 #FFD966、ふちと二重やじるし #FFFFFF | 透過。上向きの二重やじるし |
| `talk_banner.png` | 1200×120。中 #FFFDF5、ふち #8CC7F2 | 透過。左右の折れと小さな星、中央は平らな1色 |
| `karte_icon_what.png`、`karte_icon_why.png`、`karte_icon_next.png` | 各96×96。虫めがね #E65980、もくもく #4D80BF、ふたば #409973 | 透過。太い単純な形、文字なし |
| `stamp_pass_wave_1.png`、`stamp_pass_wave_2.png`、`stamp_pass_wave_3.png` | 各128×128。青い面の代表色は順に #91D9FC・#5AD0FC・#23E2FC。なみ2本、3段目に光の線3本 | 透過。段ごとに外形を変えた達成印 |
| `stamp_pass_drop_1.png`、`stamp_pass_drop_2.png`、`stamp_pass_drop_3.png` | 各128×128。青い面の代表色は順に #8FD8FC・#5AD0FC・#1FE2FC。しずく1つ、3段目に光の線3本 | 透過。段ごとに外形を変えた達成印 |

順3のすべてのアイコンは周囲に4 px以上の透明な余白を取り、円形の操作部品の内部に透明な穴は残していない。スタンプ6枚を40 pxに縮小して外形と絵がらを確認した。『はたらく細胞』の人型細胞、『アンパンマン』のばいきんまん、『星のカービィ』の丸い足付きキャラ、『ドラえもん』の青い丸顔、『ミニオンズ』のゴーグル姿と見比べた。背景の赤血球は手足のない円盤、白血球は球と浅いヘルメット、ピコは暗い顔面と黄玉アンテナで区別した。既存作品の固有ロゴ・人物・医療の赤い十字に似せず、ミクロごうと患者はタイトル背景へ描いていない。類似を理由とする描き直しは不要だった。
