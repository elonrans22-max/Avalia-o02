shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://shaders/char/common.gdshaderinc"
// Carniça. mode: 0 osso, 1 carne, 2 couro seco.
// UV em metros. COLOR: r = restos de carne seca (no osso) ou gordura (na
// carne), g = sujeira de terra, b = umidade (sangue fresco brilha), a = livre.

uniform int mode = 0;
uniform float age = 0.5;      // 0 fresco, 1 velho e seco ao sol
uniform float seed = 0.0;

void fragment() {
	vec2 uv = UV;
	float n = ch_fbm(uv * 6.0 + seed);
	float n2 = ch_fbm(uv * 22.0 + seed * 1.3);
	vec3 c;
	float rough;
	float h;
	float spec = 0.4;
	if (mode == 0) {
		// osso: creme manchado, rachaduras finas, poros; velho = branqueado
		vec3 bone = mix(vec3(0.78, 0.72, 0.6), vec3(0.88, 0.86, 0.8), age);
		c = bone * (0.85 + 0.25 * n);
		float crack = smoothstep(0.03, 0.0, abs(ch_noise(uv * vec2(40.0, 9.0) + seed) - 0.5)) * age;
		c *= 1.0 - crack * 0.4;
		c = mix(c, vec3(0.45, 0.36, 0.26) * (0.8 + 0.3 * n2), clamp(COLOR.g * (0.6 + 0.6 * n), 0.0, 1.0));
		float meat = clamp(COLOR.r * smoothstep(0.35, 0.6, n + n2 * 0.3), 0.0, 1.0);
		vec3 dried = mix(vec3(0.42, 0.08, 0.06), vec3(0.22, 0.1, 0.07), age);
		c = mix(c, dried * (0.8 + 0.4 * n2), meat);
		rough = mix(0.7, 0.35, meat * COLOR.b);
		h = n2 * 0.0015 - crack * 0.001 + meat * 0.002;
	} else if (mode == 1) {
		// carne: vermelho escuro com tendões, gordura amarelada; seca nas bordas
		vec3 red = vec3(0.4, 0.05, 0.04) * (0.7 + 0.5 * n);
		float sinew = smoothstep(0.55, 0.75, ch_noise(uv * vec2(8.0, 50.0) + seed));
		red = mix(red, vec3(0.5, 0.26, 0.22), sinew * 0.3);
		float fat = clamp((COLOR.r - 0.4) * 1.6 * smoothstep(0.55, 0.75, n2), 0.0, 1.0);
		red = mix(red, vec3(0.78, 0.68, 0.46), fat);
		float dry = clamp(age + (n - 0.5) * 0.6 - COLOR.b * 0.6, 0.0, 1.0);
		c = mix(red, vec3(0.18, 0.06, 0.04), dry * 0.8);
		rough = mix(0.22, 0.75, dry);
		spec = mix(0.6, 0.3, dry);
		h = n2 * 0.003 + sinew * 0.001;
	} else {
		// couro seco: castanho, encolhido, com rugas
		c = vec3(0.4, 0.28, 0.17) * (0.75 + 0.4 * n);
		float wr = ch_noise(uv * vec2(18.0, 60.0) + seed);
		c *= 0.85 + 0.25 * wr;
		c = mix(c, vec3(0.5, 0.42, 0.32), COLOR.g * 0.6);
		rough = 0.85;
		h = wr * 0.003 + n * 0.002;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = spec;
	NORMAL = ch_bump(NORMAL, VERTEX, h);
}
