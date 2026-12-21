shader_type spatial;
// のみこんだ くうきの あわ（src/entities/air_bubble.gd）の ふち：まんなかは すきとおり、ふちへ こい 色の わ。
// 光・きりを うけない（光らない：ピンクの ゆかより 暗い ふちで「よける もの」と わかる。つぶは 明るい 緑）。
// カメラの 近く（near_gone〜near_full m）は うすく 消える。
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(0.27, 0.12, 0.27, 1.0);
uniform float power = 1.6;
uniform float fade = 1.0;
uniform float near_gone = 2.0;
uniform float near_full = 4.5;

void fragment() {
	float nz = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * pow(1.0 - nz, power) * fade * smoothstep(near_gone, near_full, length(VERTEX));
}
