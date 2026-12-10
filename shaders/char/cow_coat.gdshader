shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/char/common.gdshaderinc"
// Pelagem de gado. A malha vem de Loft (UV em metros, os pelos correm ao longo de UV.y).
// COLOR: r = áreas brancas (cara, crista, peito, barriga, canelas), g = manchas
// escuras/coloridas, b = pele nua (focinho, úbere, beiço), a = poeira e esterco.
// UV2.x = região (0 corpo, 1 cabeça, 2 pernas, 3 cauda e vassoura, 4 orelha).
// Os limites entre as cores são cortados aqui, com ruído, para ficarem
// nítidos e irregulares como os de uma vaca de verdade.

uniform vec3 coat : source_color = vec3(0.5, 0.22, 0.1);
uniform vec3 white : source_color = vec3(0.9, 0.87, 0.8);
uniform vec3 spot : source_color = vec3(0.12, 0.08, 0.06);
uniform vec3 nose : source_color = vec3(0.78, 0.56, 0.52);
uniform float nose_freckles = 0.0;  // pintas escuras no focinho rosado
uniform float speckle = 0.0;        // pelos brancos salpicados (mosqueado)
uniform float gloss = 0.0;          // pelo curto e brilhante (gado preto bem tratado)
uniform float sun_bleach = 0.15;    // lombo queimado de sol, mais claro
uniform float curls = 0.0;          // pelo crespo na testa e no pescoço
uniform float dust = 0.5;
uniform vec3 dust_color : source_color = vec3(0.55, 0.43, 0.3);
uniform vec3 mud_color : source_color = vec3(0.24, 0.18, 0.1);
uniform float seed = 0.0;
uniform sampler2D hair_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float hair_tile = 4.0;

varying vec3 mnrm;

void vertex() {
	mnrm = NORMAL;
}

void fragment() {
	vec2 uv = UV;
	float region = UV2.x;
	vec4 ht = texture(hair_tex, uv * hair_tile);
	vec4 ht2 = texture(hair_tex, uv * hair_tile * 0.37 + vec2(0.31, 0.17));
	float n = ch_fbm(uv * 2.2 + seed);
	float en = (ch_fbm(uv * 7.0 + seed * 1.7) - 0.5) * 0.42 + (ch_noise(uv * 31.0) - 0.5) * 0.08;
	float w = smoothstep(0.47, 0.53, COLOR.r + en);
	float sp = smoothstep(0.47, 0.53, COLOR.g + en * 0.9);
	float skin = clamp(COLOR.b, 0.0, 1.0);
	vec3 c = coat * (0.82 + 0.3 * n);
	// lombo mais claro (sol) e barriga um pouco mais escura
	float up = clamp(mnrm.y, -1.0, 1.0);
	c = mix(c, c * 1.18 + vec3(0.03, 0.02, 0.0), sun_bleach * smoothstep(0.35, 0.95, up));
	c = mix(c, spot * (0.85 + 0.3 * n), sp);
	// pelos brancos salpicados (mosqueado do gado crioulo)
	if (speckle > 0.0) {
		float fl = ch_noise(uv * vec2(70.0, 26.0) + seed);
		float fade = ch_fade(uv, 70.0);
		float m = mix(speckle * 0.25, step(1.0 - speckle * 0.45, fl), fade);
		c = mix(c, white * 0.93, clamp(m, 0.0, 1.0) * (1.0 - w));
	}
	c = mix(c, white * (0.9 + 0.12 * n), w);
	// pele nua: focinho úmido com pintas, úbere
	vec3 sk = nose * (0.88 + 0.22 * ch_noise(uv * 40.0));
	float fr = step(0.72, ch_noise(uv * 55.0 + 3.3)) * nose_freckles;
	sk = mix(sk, vec3(0.12, 0.08, 0.07), fr);
	c = mix(c, sk, skin);
	// fios: tom de cada fio e das mechas; vassoura e testa crespa mais marcadas
	float strand = 0.8 + 0.36 * ht.r;
	strand *= 0.92 + 0.16 * ht2.r;
	float crisp = curls * float(region > 0.5 && region < 1.5);
	strand *= 1.0 - crisp * 0.25 * (ch_noise(uv * vec2(38.0, 38.0)) - 0.5);
	c *= mix(strand, 1.0, skin);
	// poeira das canelas e da barriga, esterco seco nas ancas
	float dk = COLOR.a * dust * (0.45 + 0.7 * ch_fbm(uv * 5.0 + seed * 2.0));
	c = mix(c, dust_color, clamp(dk, 0.0, 0.8));
	float mud = smoothstep(0.75, 1.0, COLOR.a) * step(0.55, ch_fbm(uv * 3.0 + 7.0));
	// a.97+: pelo gasto e manchado de terra (joelhos e jarretes de quem deita)
	float worn = smoothstep(0.93, 0.97, COLOR.a) * smoothstep(0.25, 0.5, ch_fbm(uv * 9.0 + seed));
	mud = max(mud, worn);
	c = mix(c, mix(mud_color, vec3(0.4, 0.27, 0.15), worn * 0.6), mud * mix(0.6 * dust, 0.85, worn));
	ALBEDO = c;
	float rough = mix(0.74, 0.46, gloss) - 0.14 * (ht.a - 0.5) + dk * 0.25;
	ROUGHNESS = mix(rough, 0.32, skin * float(region > 0.5 && region < 1.5));
	SPECULAR = mix(0.35, 0.5, skin);
	float h = ht.g * 0.0011 * (1.0 - skin) + ht2.g * 0.0009 * (1.0 - skin) + n * 0.0008 + crisp * ch_noise(uv * 30.0) * 0.002;
	h += skin * ch_noise(uv * 90.0) * 0.0004;
	NORMAL = ch_bump(NORMAL, VERTEX, h);
	// reflexo esticado ao longo dos pelos
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec2 dtx = dFdx(UV);
	vec2 dty = dFdy(UV);
	float det = dtx.x * dty.y - dtx.y * dty.x;
	if (abs(det) > 1e-12) {
		vec3 hdir = (dpy * dtx.x - dpx * dty.x) / det;
		hdir = hdir - NORMAL * dot(hdir, NORMAL);
		if (dot(hdir, hdir) > 1e-12) {
			TANGENT = normalize(hdir);
			BINORMAL = normalize(cross(NORMAL, TANGENT));
			ANISOTROPY = (0.25 + 0.4 * gloss) * (1.0 - skin) * (1.0 - clamp(dk, 0.0, 1.0)) * (1.0 - smoothstep(0.0, 0.25, length(dpx) + length(dpy)));
		}
	}
	RIM = 0.3;
	RIM_TINT = 0.6;
}
