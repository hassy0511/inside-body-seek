// stage_clay.gdshader と stage_clay_fade.gdshader の 中身（説明は stage_clay.gdshader）。
render_mode specular_disabled, ambient_light_disabled, cull_back;

uniform vec3 tint : source_color = vec3(1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float tex_amount = 0.0;
uniform float tile = 4.0;
// まわりの 明るさ：上を 向いた 面と 下を 向いた 面で 色を 変える（かげの 中も にごらない）
uniform vec3 hemi_up = vec3(0.6);
uniform vec3 hemi_down = vec3(0.45);
// ふちの やわらかい 明るさ
uniform vec3 rim_color = vec3(1.0, 0.85, 0.85);
uniform float rim = 0.12;
// 光の 受けかた：light_wrap が 大きいほど かげの さかいが やわらかい。light_gain は 明るさの 倍率
uniform float light_gain = 1.0;
uniform float light_wrap = 0.6;
// ミクロごうの ライトなど、たいよう いがいの 光の 倍率（近くの 面が 白く とばない ように）
uniform float lamp_gain = 1.0;
#ifdef NEAR_FADE
// カメラに 近い 所を こまかい あみめで ぬく（m）。かべぎわの かざり（しょうちょうの じゅうもう）が
// カメラと 船の あいだに 入っても 船を かくさない。画面の まん中 〜 下（船が うつる ところ）では near_fade m、
// その 外では near_fade × FADE_EDGE m より 近い 所だけ（カメラに ふれそうな ものだけ）。あみめは その きょりの 3/4 まで の
// せまい 帯だけで、それより 近くは 全部 ぬく（ひろい あみめの 帯は 画面の こわれに 見えた）。
// discard の ある シェーダーは 深さの 先だしが きかなく なるので、この 道を 使う 面だけ stage_clay_fade.gdshader を 使う
uniform float near_fade = 0.0;
const float FADE_EDGE = 0.35;
const vec2 FADE_CENTER = vec2(0.5, 0.55);
const vec2 FADE_RADIUS = vec2(0.17, 0.42);
#endif

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
#ifdef NEAR_FADE
	{
		float e = length((SCREEN_UV - FADE_CENTER) / FADE_RADIUS);
		float fd = near_fade * mix(FADE_EDGE, 1.0, 1.0 - smoothstep(0.75, 1.0, e));
		float k = clamp((length(wpos - CAMERA_POSITION_WORLD) - fd * 0.75) / (fd * 0.25), 0.0, 1.0);
		ivec2 q = ivec2(FRAGCOORD.xy) % 4;
		int i = q.x + q.y * 4;
		// 4×4 の バイエルの 並び（0〜15）
		int b[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
		if (k * 16.0 <= float(b[i]) + 0.5) {
			discard;
		}
	}
#endif
	vec3 n = normalize(wnrm);
	vec3 base = tint;
	if (tex_amount > 0.0) {
		vec3 w = pow(abs(n), vec3(4.0));
		w /= (w.x + w.y + w.z);
		vec3 p = wpos / tile;
		vec3 c = texture(tex, p.zy).rgb * w.x + texture(tex, p.xz).rgb * w.y + texture(tex, p.xy).rgb * w.z;
		base *= mix(vec3(1.0), c, tex_amount);
	}
	base *= COLOR.rgb;
	ALBEDO = base;
	ROUGHNESS = 1.0;
	vec3 amb = mix(hemi_down, hemi_up, n.y * 0.5 + 0.5);
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	EMISSION = base * (amb + rim_color * rim * fres);
}

void light() {
	float nl = max((dot(NORMAL, LIGHT) + light_wrap) / (1.0 + light_wrap), 0.0);
	DIFFUSE_LIGHT += nl * ATTENUATION * LIGHT_COLOR * (light_gain * (LIGHT_IS_DIRECTIONAL ? 1.0 : lamp_gain) / PI);
}
