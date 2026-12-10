shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley;
#include "res://shaders/char/common.gdshaderinc"
// Barro pisoteado em volta do bebedouro e do cocho: terra escura e úmida no
// meio (brilha), seca e rachada na borda, cheia de pegadas de casco fendido.
// COLOR.a = 1 no meio, 0 na borda. UV = posição no mundo (x, z) em metros.

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float seed = 0.0;

// pegada: duas meias-luas (as duas unhas) numa célula
float hoof(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p) - 0.5;
	float h = ch_hash(cell + seed);
	float a = h * 6.2831;
	mat2 R = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	vec2 q = R * (f - (vec2(ch_hash(cell + 3.1), ch_hash(cell + 7.7)) - 0.5) * 0.4);
	float k = 0.0;
	for (int s = -1; s <= 1; s += 2) {
		vec2 c = q - vec2(float(s) * 0.075, 0.0);
		float e = length(c * vec2(1.6, 1.0)) - 0.11;
		k = max(k, smoothstep(0.02, -0.02, e) * smoothstep(-0.02, 0.0, c.x * float(s) + 0.03));
	}
	return k * step(0.35, h);
}

void fragment() {
	vec2 uv = UV;
	float edge = COLOR.a;
	float n = ch_fbm(uv * 0.9 + seed);
	float m = smoothstep(0.0, 0.55, edge + (n - 0.5) * 0.6);
	if (m < 0.02) {
		discard;
	}
	vec3 t = texture(tex, uv / 2.2).rgb;
	vec3 tn = texture(nrm, uv / 2.2).rgb * 2.0 - 1.0;
	float wet = smoothstep(0.35, 0.85, edge + (ch_fbm(uv * 2.0 + 4.0 + seed) - 0.5) * 0.5);
	float prints = max(hoof(uv * 3.2), hoof(uv * 3.2 + 0.5) * 0.8) * smoothstep(0.1, 0.5, edge);
	vec3 dry = t * vec3(0.78, 0.7, 0.6);
	vec3 wetc = t * vec3(0.32, 0.26, 0.2);
	vec3 c = mix(dry, wetc, wet);
	c *= 1.0 - prints * 0.2;
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.25, wet * (1.0 - prints * 0.4));
	SPECULAR = mix(0.3, 0.6, wet);
	float relief = dot(t, vec3(0.33)) * 0.006 * (1.0 - wet * 0.7) + tn.x * 0.0;
	NORMAL = ch_bump(NORMAL, VERTEX, -prints * 0.012 + n * 0.004 + relief);
	ALPHA = m;
}
