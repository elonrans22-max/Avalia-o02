shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/char/common.gdshaderinc"
// COLOR: r vermelhidão, g região da barba, b lábios, a = 1 - sobrancelha

uniform vec3 skin_color : source_color = vec3(0.78, 0.58, 0.44);
uniform vec3 hair_color : source_color = vec3(0.2, 0.14, 0.09);
uniform float stubble = 0.0;
uniform float brows = 1.0;
uniform float sss = 0.35;
uniform float age = 0.0;
uniform float dirt = 0.25;
// abertura da boca (por personagem): recorta a pele entre os lábios
instance uniform float mouth_open = 0.0;

void fragment() {
	// UV2: x = peso da mandíbula, y = região da abertura da boca
	if (mouth_open > 0.003 && UV2.y > 0.5 && UV2.x > 0.1 && UV2.x < 0.9) {
		discard;
	}
	vec2 uv = UV;
	float n_low = ch_fbm(uv * 14.0);
	float pores = ch_noise(uv * 520.0) * ch_fade(uv, 520.0);
	float fine = ch_noise(uv * 1500.0) * ch_fade(uv, 1500.0);
	vec3 base = skin_color * (0.9 + 0.16 * n_low);
	// manchas de sol e vermelhidão
	base = mix(base, base * vec3(1.1, 0.8, 0.75), COLOR.r * 0.5);
	base *= 1.0 - 0.06 * smoothstep(0.55, 0.8, ch_noise(uv * 90.0)) * (0.4 + age);
	// lábios
	base = mix(base, skin_color * vec3(0.8, 0.52, 0.5), COLOR.b * 0.7);
	// barba por fazer
	float stub = COLOR.g * stubble * smoothstep(0.3, 0.75, ch_noise(uv * 1100.0) * 0.6 + ch_noise(uv * 260.0) * 0.6);
	base = mix(base, hair_color * 0.7, clamp(stub * 0.65 + COLOR.g * stubble * 0.12, 0.0, 1.0));
	// sobrancelhas: fios curtos
	float brow = (1.0 - COLOR.a) * brows;
	float strands = ch_noise(vec2(uv.x * 900.0, uv.y * 120.0));
	base = mix(base, hair_color * 0.75, clamp(brow * (0.55 + 0.6 * strands), 0.0, 1.0));
	// variação de tom: sardas e pintas, vasinhos e sombra de veias finas
	float freck = ch_spots(uv * 160.0, 0.18) * (0.35 + 0.65 * smoothstep(0.4, 0.7, n_low));
	base = mix(base, base * vec3(0.78, 0.62, 0.52), freck * 0.35);
	float mottle = ch_fbm(uv * 45.0 + 4.0);
	base *= vec3(1.0 + 0.04 * (mottle - 0.5), 1.0 - 0.03 * (mottle - 0.5), 1.0 - 0.05 * (mottle - 0.5));
	// poeira do caminho
	base = mix(base, base * vec3(0.92, 0.85, 0.75), dirt * smoothstep(0.45, 0.8, ch_fbm(uv * 30.0)));
	ALBEDO = base;
	// pele oleosa no nariz e nas maçãs; suor em manchas que brilham
	float sweat = smoothstep(0.62, 0.8, ch_fbm(uv * 22.0 + 8.0)) * 0.12;
	float oil = COLOR.r * 0.25 + sweat;
	ROUGHNESS = clamp(0.58 - oil - 0.1 * COLOR.b + 0.15 * pores + brow * 0.25, 0.25, 0.95);
	SPECULAR = 0.42;
	NORMAL = ch_bump(NORMAL, VERTEX, (pores * 0.00012 + fine * 0.00004 - n_low * 0.0003 * age));
	SSS_STRENGTH = sss;
	BACKLIGHT = vec3(0.55, 0.18, 0.1) * 0.25;
}
