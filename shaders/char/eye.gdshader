shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://shaders/char/common.gdshaderinc"
// COLOR.r = ângulo a partir do centro da pupila (0..1 = 0..PI)

uniform vec3 iris_color : source_color = vec3(0.35, 0.22, 0.12);

void fragment() {
	float a = COLOR.r * 3.14159;
	float ang = atan(COLOR.g - 0.5, COLOR.b - 0.5);
	float pupil = 1.0 - smoothstep(0.13, 0.16, a);
	float iris = 1.0 - smoothstep(0.42, 0.47, a);
	float ring = smoothstep(0.32, 0.45, a) * iris;
	float stri = ch_noise(vec2(ang * 18.0, a * 8.0));
	vec3 ic = iris_color * (0.65 + 0.7 * stri) * (1.0 - ring * 0.6);
	ic = mix(ic, iris_color * 1.6, (1.0 - smoothstep(0.15, 0.28, a)) * 0.4);
	vec3 sclera = vec3(0.86, 0.82, 0.78) * (1.0 - 0.15 * smoothstep(0.9, 1.4, a));
	sclera = mix(sclera, vec3(0.8, 0.45, 0.4), smoothstep(0.75, 0.95, ch_noise(vec2(ang * 30.0, a * 40.0))) * smoothstep(0.7, 1.2, a) * 0.5);
	vec3 col = mix(sclera, ic, iris);
	col = mix(col, vec3(0.01), pupil);
	ALBEDO = col;
	ROUGHNESS = 0.05;
	SPECULAR = 0.6;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.02;
}
