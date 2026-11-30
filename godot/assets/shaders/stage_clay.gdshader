shader_type spatial;
// 場所（ステージ）の 面：つやの ない ねんどの おもちゃの ような 見えかた。
// 色 ＝ 画像（無ければ tint）× 頂点カラー（GLB に 焼きこんだ かげの 倍率）。
// 画像は 世界座標の 3 方向から はる（1 枚 = tile m 四方）。だから GLB を 作りなおさずに 画像を 差しかえられる。
// 使いかたは src/level/stage_look.gd。
// 中身は stage_clay.gdshaderinc（カメラの 近くを ぬく 版は stage_clay_fade.gdshader）
#include "res://assets/shaders/stage_clay.gdshaderinc"
