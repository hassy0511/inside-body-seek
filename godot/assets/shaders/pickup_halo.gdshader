shader_type spatial;
// ひろうものの うしろの やわらかい ミントの 光（絵の 発注の「共通の 周囲光 #8FE6CB。周囲光は ゲーム側だけ」）。pickup.gd が 出す。
// いつも 画面に 向いた まるい 光で、ひろうものより push m だけ カメラから 遠くに 描く（ひろうものの 前の 面は 色を かえない）。
// 黄色に しない（光る 黄色は ゴールだけ）。カメラの すぐ 前では 消える。
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.561, 0.902, 0.796);
uniform float strength = 0.7;
uniform float push = 0.4;
// カメラの 近くを とおりすぎる ときの こさ（pickup.gd の update_near_fade が モデルの あみめと 合わせて きめる。1 ＝ そのまま）
uniform float near_alpha = 1.0;

void vertex() {
	vec3 c = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec3 p = c + normalize(c) * push;
	p.xy += VERTEX.xy * length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * vec4(p, 1.0);
}

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float near = smoothstep(2.5, 5.0, length(VERTEX));
	ALBEDO = tint;
	ALPHA = strength * smoothstep(1.0, 0.3, d) * near * near_alpha;
}
