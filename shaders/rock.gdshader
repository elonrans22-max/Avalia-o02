shader_type spatial;
render_mode diffuse_burley;
// Rocha de arenito com estratos horizontais (mesas, pedras e penhascos). Triplanar em espaço de mundo.
// Por cima da paleta entram duas fotos de rocha (Poly Haven, CC0) como detalhe de
// claro/escuro e relevo; a malha traz no COLOR a oclusão das frestas (r) e a
// "pátina" das faces expostas (g).

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_scale = 0.28;      // repetições por metro da foto principal
uniform float tex_b_amount = 0.5;    // quanto da segunda foto aparece (em manchas)
uniform float tex_on = 1.0;
uniform float use_vcolor = 0.0;      // 1 nas malhas de pedra que trazem oclusão no COLOR
uniform vec3 color_a : source_color = vec3(0.66, 0.33, 0.19);
uniform vec3 color_b : source_color = vec3(0.82, 0.55, 0.36);
uniform vec3 color_c : source_color = vec3(0.45, 0.24, 0.15);
uniform float band_scale = 0.55;
uniform vec3 top_color : source_color = vec3(0.70, 0.55, 0.38);
uniform vec3 lichen_color : source_color = vec3(0.62, 0.60, 0.38);
uniform vec3 cream_color : source_color = vec3(0.88, 0.70, 0.50);   // estrato claro (COLOR.b acima de 0.5)

#include "res://shaders/ground_detail.gdshaderinc"

varying vec3 wpos;
varying vec3 wnorm;
varying vec4 vcol;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vcol = mix(vec4(1.0, 0.5, 0.0, 1.0), COLOR, use_vcolor);
}

vec3 triplanar_n(vec3 p, vec3 n) {
	vec3 b = pow(abs(n), vec3(4.0));
	b /= (b.x + b.y + b.z);
	vec3 x = texture(detail_normal, p.zy).rgb;
	vec3 y = texture(detail_normal, p.xz).rgb;
	vec3 z = texture(detail_normal, p.xy).rgb;
	return x * b.x + y * b.y + z * b.z;
}

void fragment() {
	float wob = texture(noise_tex, wpos.xz * 0.01).r;
	float h = wpos.y * band_scale + wob * 4.0;
	float b1 = sin(h) * 0.5 + 0.5;
	float b2 = sin(h * 3.7 + 1.3) * 0.5 + 0.5;
	float b3 = smoothstep(0.85, 0.95, sin(h * 0.37 + 2.0) * 0.5 + 0.5);
	vec3 col = mix(color_a, color_b, b1 * 0.75 + b2 * 0.25);
	col = mix(col, color_c, b3 * 0.7);
	float grain = texture(noise_tex, vec2(wpos.x + wpos.z, wpos.y * 3.0) * 0.12).r;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float near_w = 1.0 - smoothstep(20.0, 120.0, dist);

	vec3 wn = wnorm;
	if (tex_on > 0.5) {
		col *= 0.9 + 0.15 * grain;
		// manchas onde a segunda foto aparece
		float bw = smoothstep(0.42, 0.62, texture(noise_tex, wpos.xz * 0.05 + wpos.y * 0.03).r) * tex_b_amount;
		vec3 p = wpos * tex_scale;
		vec3 a_avg = textureLod(tex_a, vec2(0.5), 11.0).rgb;
		vec3 b_avg = textureLod(tex_b, vec2(0.5), 11.0).rgb;
		vec3 ra = gd_ratio(gd_tri_color(tex_a, p, wnorm), a_avg, 0.5);
		vec3 ra2 = gd_ratio(gd_tri_color(tex_a, p * 0.23 + 0.37, wnorm), a_avg, 0.35);
		vec3 rb = gd_ratio(gd_tri_color(tex_b, p * 1.3 + 0.21, wnorm), b_avg, 0.5);
		vec3 r = mix(ra, rb, bw);
		col *= mix(ra2, r * mix(vec3(1.0), ra2, 0.35), near_w * 0.75 + 0.25);
		vec3 na = gd_tri_normal(nrm_a, p, wnorm, 1.3);
		vec3 nb = gd_tri_normal(nrm_b, p * 1.3 + 0.21, wnorm, 1.3);
		wn = normalize(mix(na, nb, bw));
		wn = normalize(mix(wnorm, wn, 0.45 + 0.55 * near_w));
	} else {
		col *= 0.78 + 0.35 * grain;
	}
	// tom de cada estrato que a malha marca no COLOR.b: até 0.5 mais escuro e
	// vinho (folhelho), acima de 0.5 arenito creme
	float tone = vcol.b;
	float dark_k = clamp(tone * 2.0, 0.0, 1.0) * (1.0 - step(0.5, tone));
	float cream_k = clamp((tone - 0.5) * 2.0, 0.0, 1.0);
	col = mix(col, col * vec3(0.78, 0.6, 0.6), dark_k * 0.85);
	col = mix(col, cream_color * (0.86 + 0.28 * grain) * mix(vec3(1.0), col / max(color_b, vec3(0.05)), 0.35), cream_k * 0.8);
	// manchas escuras de escorrimento (desert varnish): listras verticais que
	// descem das bordas, mais fortes nas faces expostas (COLOR.g)
	float streak = texture(noise_tex, vec2((wpos.x + wpos.z) * 0.15, wpos.y * 0.01)).r;
	float streak2 = texture(noise_tex, vec2((wpos.x - wpos.z) * 0.37 + 0.31, wpos.y * 0.004)).r;
	float vert = 1.0 - smoothstep(0.35, 0.7, abs(wnorm.y));
	col *= 1.0 - smoothstep(0.6, 0.85, streak) * (0.25 + 0.25 * vcol.g);
	col = mix(col, col * vec3(0.42, 0.33, 0.3), smoothstep(0.58, 0.8, streak2) * vcol.g * vert * 0.55);
	// líquen claro em pontinhos, só nas faces de cima e protegidas
	float lich = smoothstep(0.66, 0.74, texture(noise_tex, wpos.xz * 0.9 + wpos.y * 0.7).r)
		* smoothstep(0.3, 0.8, wnorm.y) * (1.0 - vcol.g) * tex_on;
	col = mix(col, lichen_color * (0.8 + 0.3 * grain), lich * 0.45);
	// topo plano mais claro / poeirento (poeira assentada)
	col = mix(col, top_color, smoothstep(0.75, 0.95, wnorm.y) * 0.55);
	// oclusão das frestas e da base enterrada
	float ao = vcol.r;
	col *= 0.55 + 0.45 * ao;
	ALBEDO = col;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	if (tex_on > 0.5) {
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
		AO = ao;
		AO_LIGHT_AFFECT = 0.3;
	} else {
		NORMAL_MAP = triplanar_n(wpos * 0.35, wnorm);
		NORMAL_MAP_DEPTH = 2.2;
	}
}
