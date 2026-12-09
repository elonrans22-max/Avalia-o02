shader_type spatial;
render_mode diffuse_burley;
// Madeira de tábuas envelhecidas, procedural e sem UV (coordenadas de mundo).
// plank_axis: 0 = tábuas horizontais (paredes), 1 = verticais, 2 = assoalho
// Cada tábua mostra um pedaço diferente de uma foto de madeira gasta (Poly Haven,
// CC0) como veio, rachaduras e relevo; a tinta descasca seguindo uma foto de
// tinta descascada de verdade.

uniform vec3 base_color : source_color = vec3(0.45, 0.32, 0.22);
uniform vec3 alt_color : source_color = vec3(0.55, 0.47, 0.38);
uniform float plank_width = 0.22;
uniform int plank_axis = 0;
uniform float paint_amount = 0.0;
uniform vec3 paint_color : source_color = vec3(0.6, 0.2, 0.15);
uniform bool local_space = false;   // objetos que se movem (carroça)
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D grain_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D peel_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_on = 1.0;

#include "res://shaders/ground_detail.gdshaderinc"

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = local_space ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = local_space ? NORMAL : normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	vec3 an = abs(wnorm);
	// coordenada ao longo da tábua (u) e através (v), e as direções delas
	float u; float v;
	vec3 du; vec3 dv;
	if (an.y > 0.7) { u = wpos.x; v = wpos.z; du = vec3(1.0, 0.0, 0.0); dv = vec3(0.0, 0.0, 1.0); }
	else if (an.x > an.z) { u = wpos.z; v = wpos.y; du = vec3(0.0, 0.0, 1.0); dv = vec3(0.0, 1.0, 0.0); }
	else { u = wpos.x; v = wpos.y; du = vec3(1.0, 0.0, 0.0); dv = vec3(0.0, 1.0, 0.0); }
	if (plank_axis == 1) { float t = u; u = v; v = t; vec3 td = du; du = dv; dv = td; }
	float pv = v / plank_width;
	float id = floor(pv);
	float f = fract(pv);
	// a junta nunca fica mais fina que ~1 pixel: de longe as tábuas continuam lá
	float sw = max(0.06, fwidth(pv) * 1.2);
	float seam = smoothstep(0.0, sw, f) * smoothstep(1.0, 1.0 - sw, f);
	// juntas de topo
	float seg = floor((u + hash(id) * 3.0) / 2.4);
	float ew = max(0.015, fwidth(u / 2.4) * 1.2);
	float endseam = smoothstep(0.0, ew, fract((u + hash(id) * 3.0) / 2.4)) ;
	float rnd = hash(id * 7.13 + seg * 1.7);
	vec3 col = mix(base_color, alt_color, rnd);
	float grain = texture(noise_tex, vec2(u * 0.08, v * 2.2 + id * 0.37)).r;
	vec3 tn = vec3(0.0, 0.0, 1.0);
	float dist = length((local_space ? (MODEL_MATRIX * vec4(wpos, 1.0)).xyz : wpos) - CAMERA_POSITION_WORLD);
	float near_w = 1.0 - smoothstep(25.0, 90.0, dist);
	if (tex_on > 0.5) {
		// foto: a largura da tábua pega ~45% da largura da foto (0,5 m), o
		// comprimento corre pelo veio; cada pedaço de tábua começa num lugar
		vec2 guv = vec2(f * plank_width / 0.5 + hash(id * 3.1 + seg) * 7.0, u / 0.9 + hash(id * 5.7 + seg * 2.3) * 9.0);
		vec3 gavg = textureLod(grain_tex, vec2(0.5), 11.0).rgb;
		col *= mix(vec3(1.0), gd_ratio_k(texture(grain_tex, guv).rgb, gavg, 0.25, 1.9), 0.6 + 0.4 * near_w) * (0.9 + 0.2 * grain);
		// manchas grandes da mesma foto (veio largo, partes mais escuras): é o que
		// ainda se lê de longe, quando o veio fino já sumiu no mipmap
		col *= mix(vec3(1.0), gd_ratio_k(texture(grain_tex, guv * vec2(0.3, 0.12) + 0.29).rgb, gavg, 0.2, 2.2), 0.35 + 0.4 * (1.0 - near_w));
		// cada tábua com um tom (umas mais novas, outras trocadas, outras mais queimadas)
		col *= 0.9 + 0.2 * hash(id * 3.3 + seg * 1.1);
		tn = texture(grain_nrm, guv).rgb * 2.0 - 1.0;
	} else {
		col *= 0.75 + 0.45 * grain;
	}
	// tinta descascando: segue a foto de tinta descascada (onde aparece madeira)
	float peel = smoothstep(0.7, 0.78, texture(noise_tex, vec2(u * 0.35, v * 0.8) + vec2(id * 0.13, 0.0)).r);
	if (tex_on > 0.5 && paint_amount > 0.0) {
		vec3 pt = texture(peel_tex, vec2(u, v) / 0.76 + vec2(0.0, id * 0.37)).rgb;
		float bare = smoothstep(0.3, 0.7, pt.r);   // máscara: branco = madeira exposta
		float zone = smoothstep(0.3, 0.6, texture(noise_tex, vec2(u, v) * 0.09).r + (1.0 - seam) * 0.3);
		peel = max(peel * 0.5, bare * zone);
	}
	// tinta desbotada pelo sol: perde cor, fica calcária, mais em umas tábuas
	vec3 pcol = paint_color;
	float fade = 0.32 + 0.18 * texture(noise_tex, vec2(u, v) * 0.05 + 0.3).r;
	pcol = mix(pcol, vec3(dot(pcol, vec3(0.3, 0.59, 0.11))) * vec3(1.03, 1.0, 0.95), fade);
	pcol = mix(pcol, pcol * 0.82 + vec3(0.11, 0.1, 0.08), 0.25);
	vec3 painted = pcol * (0.82 + 0.25 * grain) * (0.92 + 0.12 * rnd);
	col = mix(col, painted, paint_amount * (1.0 - peel));
	col *= mix(0.35, 1.0, seam * endseam);
	// escorridos verticais de chuva nas paredes
	if (an.y < 0.7 && !local_space) {
		float streak = texture(noise_tex, vec2(wpos.x * 2.1 + wpos.z * 2.1, wpos.y * 0.08)).r;
		col *= 1.0 - smoothstep(0.55, 0.85, streak) * 0.22;
	}
	ALBEDO = col;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	// relevo: chanfro das bordas da tábua e o veio da foto (some debaixo da tinta)
	float bev = smoothstep(0.08, 0.0, f) - smoothstep(0.92, 1.0, f);
	float gs = 0.9 * (1.0 - paint_amount * (1.0 - peel) * 0.8) * (0.4 + 0.6 * near_w);
	vec3 n = normalize(wnorm + dv * (tn.x * gs * 0.5 - bev * 0.5) + du * tn.y * gs * 0.5 + du * (grain - 0.5) * 0.15);
	if (local_space) {
		n = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
