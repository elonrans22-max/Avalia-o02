shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/char/common.gdshaderinc"
// Pelagem de cavalo. COLOR: r = extremidades escuras (pontos), g = posição na
// cara (1 - 4 x distância do centro; 0 fora da cara), b = altura relativa na perna (1 = corpo),
// a = número da perna (0.125, 0.375, 0.625, 0.875) ou 0 no corpo.
// Os pelos correm ao longo de UV.y.

uniform vec3 coat : source_color = vec3(0.42, 0.24, 0.12);
uniform vec3 points : source_color = vec3(0.06, 0.05, 0.04);
uniform float points_amount = 1.0;
uniform vec4 socks = vec4(0.0);
uniform float blaze = 0.0;
uniform float dapple = 0.0;
uniform float sweat = 0.0;
uniform float dust = 0.35;
uniform vec3 dust_color : source_color = vec3(0.6, 0.48, 0.34);

void fragment() {
	vec2 uv = UV;
	float hairs = ch_noise(vec2(uv.x * 700.0, uv.y * 40.0)) * ch_fade(uv, 700.0);
	float n = ch_fbm(uv * 4.0);
	vec3 c = coat * (0.82 + 0.3 * n);
	// barriga e focinho mais claros (pangaré)
	c = mix(c, coat * 1.25 + vec3(0.04), smoothstep(0.55, 0.9, COLOR.r) * 0.0);
	// pontos escuros: canelas, crina e focinho
	c = mix(c, points * (0.85 + 0.3 * n), clamp(COLOR.r * points_amount, 0.0, 1.0));
	// tordilho
	if (dapple > 0.0) {
		vec2 g = uv * 7.0;
		float cell = ch_noise(g) * 0.6 + ch_noise(g * 2.3) * 0.4;
		c = mix(c, c * 1.3 + vec3(0.06), smoothstep(0.5, 0.75, cell) * dapple);
	}
	// meias brancas
	int leg = int(COLOR.a * 4.0);
	if (COLOR.a > 0.05) {
		float sh = socks[clamp(leg, 0, 3)];
		float edge = sh + 0.04 * (ch_noise(uv * 30.0) - 0.5);
		c = mix(c, vec3(0.86, 0.84, 0.8), step(COLOR.b, edge) * step(0.001, sh));
	}
	// listra na cara
	if (COLOR.g > 0.01 && blaze > 0.0) {
		float fx = (1.0 - COLOR.g) * 0.25;
		float e = blaze + 0.012 * (ch_noise(uv * 25.0) - 0.5);
		c = mix(c, vec3(0.88, 0.86, 0.82), 1.0 - smoothstep(e - 0.006, e, fx));
	}
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = wp.y - NODE_POSITION_WORLD.y;
	float dk = dust * (1.0 - smoothstep(0.0, 0.7, h)) * (0.5 + 0.5 * ch_noise(uv * 25.0));
	c = mix(c, dust_color, clamp(dk, 0.0, 0.8));
	ALBEDO = c * (0.93 + 0.12 * hairs);
	ROUGHNESS = mix(0.48, 0.32, sweat) + 0.1 * hairs;
	SPECULAR = 0.5;
	NORMAL = ch_bump(NORMAL, VERTEX, hairs * 0.00025 + n * 0.0006);
	RIM = 0.35;
	RIM_TINT = 0.7;
}
