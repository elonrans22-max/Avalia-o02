shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://shaders/char/common.gdshaderinc"
// Tecidos: algodão, brim/lona, lã e feltro, seda. Trama, rugas, desgaste,
// estampa xadrez ou listras e poeira perto do chão.

uniform vec3 color : source_color = vec3(0.6, 0.55, 0.5);
uniform int kind = 0;           // 0 algodão, 1 brim/lona, 2 lã, 3 feltro, 4 seda
uniform float wear = 0.35;
uniform float dust = 0.3;
uniform vec3 dust_color : source_color = vec3(0.6, 0.48, 0.34);
uniform int pattern = 0;        // 0 liso, 1 xadrez, 2 listras finas, 3 listras largas
uniform vec3 pattern_color : source_color = vec3(0.3, 0.1, 0.08);
uniform float pattern_scale = 22.0;
// textura fotográfica (tile_m = tamanho real de um ladrilho em metros; 0 = sem)
uniform sampler2D detail_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile_m = 0.0;
uniform float tex_contrast = 1.0;
uniform float normal_strength = 1.0;

void fragment() {
	vec2 uv = UV;
	float scale = kind == 1 ? 950.0 : (kind == 2 ? 520.0 : (kind == 4 ? 1600.0 : 1300.0));
	float fade = ch_fade(uv, scale);
	float weave;
	if (kind == 1) {
		weave = sin((uv.x + uv.y) * scale) * 0.5 + 0.5;          // sarja
	} else if (kind == 3) {
		weave = ch_noise(uv * 700.0);                              // feltro
	} else {
		weave = (sin(uv.x * scale) * sin(uv.y * scale)) * 0.5 + 0.5;
	}
	weave = mix(0.5, weave, fade);
	bool photo = tile_m > 0.0;
	vec2 tuv = uv / max(tile_m, 0.001);
	vec3 det = photo ? texture(detail_tex, tuv).rgb : vec3(0.5, 0.9, 1.0);
	if (photo) {
		weave = 0.5;
	}
	float n = ch_fbm(uv * 9.0);
	float wrink = ch_noise(vec2(uv.x * 26.0, uv.y * 7.0));
	vec3 c = color;
	if (pattern == 1) {
		vec2 g = fract(uv * pattern_scale);
		float lx = step(0.62, g.x) * 0.6 + step(0.9, g.x) * 0.4;
		float ly = step(0.62, g.y) * 0.6 + step(0.9, g.y) * 0.4;
		c = mix(c, pattern_color, clamp((lx + ly) * 0.5, 0.0, 1.0) * fade + 0.0);
	} else if (pattern == 2) {
		c = mix(c, pattern_color, step(0.82, fract(uv.x * pattern_scale * 2.0)) * 0.8 * fade);
	} else if (pattern == 3) {
		c = mix(c, pattern_color, step(0.5, fract(uv.y * pattern_scale * 0.5)));
	}
	c *= 0.86 + 0.2 * n + 0.08 * weave;
	if (photo) {
		c *= mix(1.0, det.r * 2.0, tex_contrast) * mix(1.0, det.b, 0.55);
	}
	// desgaste: fibras claras
	float w = smoothstep(0.62, 0.85, ch_fbm(uv * 18.0 + 3.0)) * wear;
	c = mix(c, c * 1.35 + vec3(0.04), w * 0.6);
	// poeira perto do chão
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = wp.y - NODE_POSITION_WORLD.y;
	float dk = dust * (1.0 - smoothstep(0.0, 0.42, h)) * (0.45 + 0.55 * ch_noise(uv * 40.0));
	dk += dust * 0.18 * smoothstep(0.55, 0.85, ch_fbm(uv * 6.0 + 9.0));
	c = mix(c, c * 0.5 + dust_color * 0.5, clamp(dk, 0.0, 0.7));
	ALBEDO = c;
	ROUGHNESS = photo ? clamp(det.g + dk * 0.3, 0.3, 1.0) : (kind == 4 ? 0.55 : (kind == 3 ? 0.9 : 0.93));
	SPECULAR = kind == 4 ? 0.5 : 0.3;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		ALBEDO *= 0.55;
	}
	NORMAL = ch_bump(NORMAL, VERTEX, weave * 0.00012 + wrink * 0.0018 + n * 0.0008);
	if (photo) {
		NORMAL = ch_nmap(NORMAL, VERTEX, tuv, texture(normal_tex, tuv).rgb, normal_strength);
	}
	RIM = kind == 3 ? 0.35 : 0.18;
	RIM_TINT = 0.6;
}
