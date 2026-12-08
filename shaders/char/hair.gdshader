shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/char/common.gdshaderinc"
// Cabelo, barba, crina e cauda. COLOR.a = densidade (bordas desfiadas).
// Os fios correm ao longo de UV.y.

uniform vec3 color : source_color = vec3(0.15, 0.1, 0.07);
uniform float strand_scale = 900.0;
uniform float gray = 0.0;
uniform float clumping = 1.0;
uniform float translucency = 0.3;

void fragment() {
	vec2 uv = UV;
	float s1 = ch_noise(vec2(uv.x * strand_scale, uv.y * 6.0));
	float s2 = ch_noise(vec2(uv.x * strand_scale * 0.27, uv.y * 3.0));
	float clump = ch_noise(vec2(uv.x * 30.0, uv.y * 2.0)) * clumping;
	float dens = COLOR.a;
	float a = dens * (0.55 + 0.6 * s1 * (0.6 + 0.4 * s2)) - 0.2 * clump * (1.0 - dens);
	ALPHA = clamp(a, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 c = color * (0.55 + 0.6 * s1 + 0.2 * s2);
	// fios brancos: a fração cresce com "gray" e o tom geral clareia junto
	float white = step(ch_noise(vec2(uv.x * strand_scale * 0.5, 3.0)), gray * 1.1);
	vec3 gc = vec3(0.66, 0.64, 0.61) * (0.75 + 0.35 * s1);
	c = mix(c, gc, max(white * 0.9, gray * 0.45));
	ALBEDO = c;
	ROUGHNESS = 0.5 + 0.2 * s2;
	SPECULAR = 0.45;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	NORMAL = ch_bump(NORMAL, VERTEX, s1 * 0.0004);
	BACKLIGHT = color * translucency;
}
