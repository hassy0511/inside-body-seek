# W4-01 UI（画面の部品）

納品した順：1

## 納品物

- `consult_bg.png`：相談の画面の背景。1920×1080、不透明。
- `panel_9.png`、`bubble_9.png`、`bubble_talk_{pico,hana,kenta,papa,jiji}_9.png`：白い札とふきだし。各192×192、透過。
- `card_9.png`、`karte_paper_9.png`：ものしりカードとカルテの紙。各256×256、透過。
- `chip_9.png`：原因のタイプの札。96×96、透過。
- `button_9.png`、`button_pressed_9.png`、`button_disabled_9.png`、`button_yellow_9.png`、`button_green_9.png`、`button_sky_9.png`：共通形のボタン。各128×128、透過。
- `consult_bg_r2.png`：ハートを加え、丸窓を4:3でも切れない位置に収めた背景。1920×1080、不透明。
- `panel_9_r2.png`、`bubble_9_r2.png`、`bubble_talk_{pico,hana,kenta,papa,jiji}_9_r2.png`、`card_9_r2.png`、`karte_paper_9_r2.png`、`chip_9_r2.png`、`button_9_r2.png`、`button_pressed_9_r2.png`、`button_disabled_9_r2.png`、`button_yellow_9_r2.png`、`button_green_9_r2.png`、`button_sky_9_r2.png`：角丸・ふちを修正した16枚。元画像は残した。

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

2：優先Aの後半。3：優先Bの12枚。4：優先Cの13枚。

## 修正履歴

- 2026-11-30：9分割16枚を `_r2` で追加。外角半径を表の56・60・40・24・44 pxにそろえ、内角も同心にした。外角の1〜2 pxをアンチエイリアスにし、押していないボタン5枚の下ふちを12 px、押したボタンを6 pxにした。原画は画像生成済みのものを使い、発注書2.2で許された画像処理で仕上げた。
- 2026-11-30：`consult_bg_r2.png` を追加。かべ左上に淡いハート1個、丸窓全体を x 1400〜1660・y 30〜195 内へ移動・縮小した。かべ・帯・床の代表色を実際の絵から測って更新した。
