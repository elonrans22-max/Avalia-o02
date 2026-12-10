shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley;
#include "res://shaders/char/common.gdshaderinc"
// Mancha de sangue e fluidos no chão embaixo da carniça: escura e úmida no
// meio, seca e rachada na borda, com respingos em volta.
// COLOR.a = 1 no meio, 0 na borda. UV = posição no mundo (x, z) em metros.

uniform float age = 0.3;
uniform float seed = 0.0;

void fragment() {
	vec2 uv = UV;
	float n = ch_fbm(uv * 1.3 + seed);
	float m = smoothstep(0.0, 0.45, COLOR.a + (n - 0.5) * 0.7);
	float spl = ch_spots(uv * 7.0 + seed, 0.25) * smoothstep(0.05, 0.35, COLOR.a);
	m = max(m, spl);
	if (m < 0.02) {
		discard;
	}
	float core = smoothstep(0.45, 0.9, COLOR.a + (n - 0.5) * 0.3);
	vec3 dry = vec3(0.24, 0.12, 0.08);
	vec3 wet = vec3(0.16, 0.02, 0.02);
	float w = core * (1.0 - age * 0.8);
	ALBEDO = mix(dry, wet, w) * (0.8 + 0.3 * ch_noise(uv * 30.0));
	ROUGHNESS = mix(0.9, 0.15, w);
	SPECULAR = mix(0.3, 0.7, w);
	float crack = smoothstep(0.05, 0.0, abs(ch_noise(uv * 12.0 + seed) - 0.5)) * (1.0 - w);
	ALBEDO *= 1.0 - crack * 0.3;
	ALPHA = m * mix(0.75, 0.95, core);
}
