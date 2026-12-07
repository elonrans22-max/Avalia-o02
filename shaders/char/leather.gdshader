shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/char/common.gdshaderinc"

uniform vec3 color : source_color = vec3(0.3, 0.18, 0.1);
uniform float wear = 0.5;
uniform float dust = 0.2;
uniform vec3 dust_color : source_color = vec3(0.6, 0.48, 0.34);
uniform float tooling = 0.0;    // desenhos gravados (sela, coldre)
uniform float matte = 0.0;      // couro velho, ressecado: brilha menos

void fragment() {
	vec2 uv = UV;
	float grain = ch_noise(uv * 650.0) * ch_fade(uv, 650.0);
	float crease = ch_noise(vec2(uv.x * 40.0, uv.y * 12.0));
	float n = ch_fbm(uv * 11.0);
	vec3 c = color * (0.8 + 0.35 * n);
	float w = smoothstep(0.55, 0.85, ch_fbm(uv * 14.0 + 5.0)) * wear;
	c = mix(c, c * 1.6 + vec3(0.05, 0.03, 0.0), w * 0.55);
	float tool = 0.0;
	if (tooling > 0.0) {
		vec2 g = fract(uv * 45.0) - 0.5;
		tool = smoothstep(0.08, 0.0, abs(length(g) - 0.32)) * tooling;
		c *= 1.0 - tool * 0.35;
	}
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = wp.y - NODE_POSITION_WORLD.y;
	float dk = dust * (1.0 - smoothstep(0.0, 0.5, h)) * (0.5 + 0.5 * ch_noise(uv * 50.0));
	c = mix(c, c * 0.6 + dust_color * 0.4, clamp(dk, 0.0, 0.6));
	// arranhões finos e claros
	float sc = smoothstep(0.985, 1.0, sin(uv.x * 230.0 + ch_noise(uv * 14.0) * 9.0) * ch_noise(uv * 18.0 + 2.0) * 1.4);
	c = mix(c, c * 1.7 + vec3(0.05, 0.035, 0.02), sc * 0.5 * wear);
	// vincos de dobra escurecem; poeira assenta no que está virado para cima
	c *= 0.86 + 0.18 * smoothstep(0.2, 0.8, crease);
	vec3 wn = ch_world_n(INV_VIEW_MATRIX, NORMAL);
	float top = smoothstep(0.5, 0.95, wn.y) * dust;
	c = mix(c, c * 0.7 + dust_color * 0.3, top * 0.5 * ch_noise(uv * 25.0));
	ALBEDO = c;
	// couro ensebado brilha mais onde é mais usado
	ROUGHNESS = clamp(0.5 + 0.25 * grain + w * 0.25 + dk * 0.4 + top * 0.2 - (1.0 - w) * 0.08 + matte, 0.28, 0.95);
	SPECULAR = 0.45;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	NORMAL = ch_bump(NORMAL, VERTEX, grain * 0.00015 + crease * 0.0006 - tool * 0.0004);
}
