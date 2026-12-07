shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/char/common.gdshaderinc"

uniform vec3 color : source_color = vec3(0.3, 0.18, 0.1);
uniform float wear = 0.5;
uniform float dust = 0.2;
uniform vec3 dust_color : source_color = vec3(0.6, 0.48, 0.34);
uniform float tooling = 0.0;    // desenhos gravados (sela, coldre)
uniform sampler2D detail_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile_m = 0.0;
uniform float tex_contrast = 1.0;
uniform float normal_strength = 1.0;

void fragment() {
	vec2 uv = UV;
	bool photo = tile_m > 0.0;
	vec2 tuv = uv / max(tile_m, 0.001);
	vec3 det = photo ? texture(detail_tex, tuv).rgb : vec3(0.5, 0.6, 1.0);
	float grain = photo ? det.r : ch_noise(uv * 650.0) * ch_fade(uv, 650.0);
	float crease = ch_noise(vec2(uv.x * 40.0, uv.y * 12.0));
	float n = ch_fbm(uv * 11.0);
	vec3 c = color * (0.8 + 0.35 * n);
	if (photo) {
		c *= mix(1.0, det.r * 2.0, tex_contrast) * mix(1.0, det.b, 0.5);
	}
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
	ALBEDO = c;
	ROUGHNESS = photo ? clamp(det.g * 0.9 + w * 0.2 + dk * 0.4, 0.25, 0.95) : clamp(0.5 + 0.25 * grain + w * 0.25 + dk * 0.4, 0.3, 0.95);
	SPECULAR = 0.45;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	NORMAL = ch_bump(NORMAL, VERTEX, (photo ? 0.0 : grain * 0.00015) + crease * 0.0006 - tool * 0.0004);
	if (photo) {
		NORMAL = ch_nmap(NORMAL, VERTEX, tuv, texture(normal_tex, tuv).rgb, normal_strength);
	}
}
