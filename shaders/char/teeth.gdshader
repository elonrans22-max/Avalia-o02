shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/char/common.gdshaderinc"
// Dentes: faixa com juntas entre os dentes, mais escuros no fundo da boca.
// COLOR.r = 0 no meio do arco, 1 nos cantos.

uniform vec3 tint : source_color = vec3(0.86, 0.8, 0.66);
uniform float stain = 0.35;

void fragment() {
	float u = UV.x / 0.0048;
	float gap = smoothstep(0.42, 0.5, abs(fract(u) - 0.5));
	float n = ch_noise(vec2(floor(u) * 3.1, 0.5));
	vec3 c = tint * (0.88 + 0.2 * n);
	c = mix(c, c * vec3(0.85, 0.72, 0.5), stain * (0.4 + 0.6 * ch_noise(UV * 900.0)));
	c *= 1.0 - 0.6 * gap;
	c *= mix(1.0, 0.25, smoothstep(0.35, 1.0, COLOR.r));
	if (!FRONT_FACING) c *= 0.3;
	ALBEDO = c;
	ROUGHNESS = 0.3;
	SPECULAR = 0.45;
}
