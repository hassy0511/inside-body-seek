shader_type spatial;
// しょくどうの「ねんえきの つぶ」（src/level/ride_beads.gd の MultiMesh）。光・かげ・きりを うけない：ピンクの くだの
// どこでも 同じ こい ミントグリーンに 見える（足す 色・うすい 緑は ピンクの 上で 白っぽく なる。CLAUDE.md）。
// まんなかは 明るく（core）、ふちへ こい 緑（edge）、いちばん 外は 細い こい 線（line）。左上に 白い 光の てん。
// こさ（1 つ 1 つ：INSTANCE の 色の アルファ。とりのがした つぶ）と カメラの 近く（near_gone〜near_full m）は あみめで ぬく。
render_mode unshaded, fog_disabled, shadows_disabled;

uniform vec3 core : source_color = vec3(0.60, 1.0, 0.72);
uniform vec3 edge : source_color = vec3(0.10, 0.80, 0.40);
uniform vec3 line : source_color = vec3(0.02, 0.45, 0.24);
uniform float line_w = 0.2;
uniform float shine = 1.0;
uniform float near_gone = 2.0;
uniform float near_full = 4.5;

varying float v_alpha;

void vertex() {
	v_alpha = COLOR.a;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float nz = clamp(dot(n, normalize(VIEW)), 0.0, 1.0);
	vec3 c = mix(edge, core, smoothstep(0.3, 0.95, nz));
	c = mix(line, c, smoothstep(line_w * 0.5, line_w, nz));
	float h = smoothstep(0.90, 0.95, dot(n, normalize(vec3(-0.45, 0.6, 0.66))));
	c = mix(c, vec3(1.0), h * shine);
	ALBEDO = c;
	float k = v_alpha * smoothstep(near_gone, near_full, length(VERTEX));
	ivec2 q = ivec2(FRAGCOORD.xy) % 4;
	int b[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	if (k * 16.0 <= float(b[q.x + q.y * 4]) + 0.5) {
		discard;
	}
}
