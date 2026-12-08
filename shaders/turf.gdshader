shader_type spatial;
render_mode cull_back, diffuse_burley;
#include "res://shaders/char/common.gdshaderinc"
// Pasto verde rente ao chão dentro da cerca: capim baixo e cheio (o que as
// touceiras de fios não cobrem), manchas mais verdes e mais amareladas,
// trilhas de terra batida onde o gado anda e falhas peladas perto da água e
// do cocho. A borda some em recortes irregulares no deserto.
// COLOR.a = 1 dentro, 0 na borda. UV = posição no mundo (x, z) em metros.

uniform sampler2D dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 green_a : source_color = vec3(0.2, 0.3, 0.08);
uniform vec3 green_b : source_color = vec3(0.36, 0.44, 0.14);
uniform vec3 straw : source_color = vec3(0.62, 0.56, 0.32);
uniform float seed = 0.0;
uniform vec4 bare[8];    // xy: centro (x, z), z: raio, w: força
uniform int bare_count = 0;
uniform vec4 trails[6];  // segmento de trilha: (x0, z0, x1, z1)
uniform int trail_count = 0;

float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0);
	return length(p - (a + ab * t));
}

void fragment() {
	vec2 p = UV;
	float n_big = ch_fbm(p * 0.06 + seed);
	float n_mid = ch_fbm(p * 0.35 + seed * 1.7);
	float edge = COLOR.a + (n_mid - 0.5) * 0.5;
	if (edge < 0.25) {
		discard;
	}
	// falhas e trilhas
	float worn = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= bare_count) {
			break;
		}
		float d = length(p - bare[i].xy) / bare[i].z;
		worn = max(worn, (1.0 - smoothstep(0.55, 1.0, d + (n_mid - 0.5) * 0.4)) * bare[i].w);
	}
	for (int i = 0; i < 6; i++) {
		if (i >= trail_count) {
			break;
		}
		float d = seg_dist(p, trails[i].xy, trails[i].zw) + (ch_fbm(p * 0.8 + float(i)) - 0.5) * 0.5;
		worn = max(worn, (1.0 - smoothstep(0.25, 0.7, d)) * 0.85);
	}
	worn = max(worn, 1.0 - smoothstep(0.25, 0.6, edge));
	// capim rente: fios em várias escalas (pontinhos alongados), manchas
	float f1 = ch_noise(p * vec2(55.0, 23.0));
	float f2 = ch_noise(p * vec2(19.0, 47.0) + 3.7);
	float f3 = ch_noise(p * 140.0);
	float fade = ch_fade(p, 60.0);
	float blades = mix(0.5, (f1 * 0.45 + f2 * 0.35 + f3 * 0.2), fade);
	vec3 g = mix(green_a, green_b, smoothstep(0.3, 0.7, n_big + (n_mid - 0.5) * 0.3));
	g = mix(g, straw, smoothstep(0.62, 0.85, n_mid) * 0.55);
	g *= 0.72 + 0.56 * blades;
	// terra batida
	vec3 t = texture(dirt, p / 2.4).rgb * vec3(0.82, 0.74, 0.62);
	float wm = smoothstep(0.3, 0.7, worn + (f2 - 0.5) * 0.35);
	vec3 c = mix(g, t, wm);
	ALBEDO = c;
	ROUGHNESS = mix(0.78, 0.95, wm);
	SPECULAR = mix(0.3, 0.2, wm);
	NORMAL = ch_bump(NORMAL, VERTEX, (blades - 0.5) * 0.004 * (1.0 - wm) + n_mid * 0.003);
	BACKLIGHT = g * 0.25 * (1.0 - wm);
}
