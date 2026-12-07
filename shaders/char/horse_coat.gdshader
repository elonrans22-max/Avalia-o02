shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/char/common.gdshaderinc"
// Pelagem de cavalo. COLOR: r = extremidades escuras (pontos), g = posição na
// cara (1 - 4 x distância do centro; 0 fora da cara), b = altura relativa na perna (1 = corpo),
// a = número da perna (0.125, 0.375, 0.625, 0.875) ou 0 no corpo.
// Os pelos correm ao longo de UV.y (UV em metros).
// hair_tex: R tom do fio, G relevo, B número do fio, A brilho.

uniform vec3 coat : source_color = vec3(0.42, 0.24, 0.12);
uniform vec3 points : source_color = vec3(0.06, 0.05, 0.04);
uniform float points_amount = 1.0;
uniform vec4 socks = vec4(0.0);
uniform float blaze = 0.0;
uniform float dapple = 0.0;
uniform float sweat = 0.0;
uniform float dust = 0.35;
uniform vec3 dust_color : source_color = vec3(0.6, 0.48, 0.34);
// padrões novos (0 = desligado: cervos e coiotes não mudam)
uniform float roan = 0.0;          // fios brancos misturados no corpo (rosilho)
uniform float dun = 0.0;           // listra no lombo e zebrado nas pernas (gateado, lobuno)
uniform float pinto = 0.0;         // manchas brancas grandes (pampa)
uniform float pinto_seed = 0.0;
uniform float countershade = 0.0;  // barriga e flancos mais claros, lombo mais escuro
uniform float body_top = 1.45;     // altura do lombo no modelo (m)
uniform sampler2D hair_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float hair_tile = 4.5;     // repetições por metro
uniform float hair_strength = 0.0;  // 0 sem a textura de fios
uniform float sheen = 0.45;        // reflexo esticado de lado aos fios (cetim)

varying vec3 mpos;
varying vec3 mnrm;

void vertex() {
	mpos = VERTEX;
	mnrm = NORMAL;
}

void fragment() {
	vec2 uv = UV;
	vec4 ht = texture(hair_tex, uv * hair_tile);
	float hairs = ch_noise(vec2(uv.x * 700.0, uv.y * 40.0)) * ch_fade(uv, 700.0);
	float n = ch_fbm(uv * 4.0);
	bool on_body = COLOR.a < 0.05 && COLOR.g < 0.01;
	vec3 base = coat * (0.86 + 0.24 * n);
	vec3 c = base;
	// sombreado natural: lombo mais escuro, barriga e flancos baixos mais claros
	float up = clamp(mnrm.y, -1.0, 1.0);
	c *= 1.0 + countershade * (0.16 * smoothstep(0.1, -0.7, up) - 0.08 * smoothstep(0.3, 0.9, up));
	// pontos escuros: canelas, crina e focinho
	c = mix(c, points * (0.85 + 0.3 * n), clamp(COLOR.r * points_amount, 0.0, 1.0));
	// gateado/lobuno: listra no lombo e listras nas pernas
	if (dun > 0.0) {
		float stripe = smoothstep(0.045, 0.02, abs(mpos.x)) * smoothstep(0.55, 0.85, up) * step(body_top - 0.25, mpos.y);
		c = mix(c, points, stripe * dun * (on_body ? 0.85 : 0.0));
		if (COLOR.a > 0.05) {
			float bars = smoothstep(0.55, 0.9, sin(COLOR.b * 70.0)) * smoothstep(0.35, 0.55, COLOR.b) * smoothstep(0.85, 0.7, COLOR.b);
			c = mix(c, points, bars * dun * 0.5);
		}
	}
	// tordilho: rodelas claras separadas por uma rede mais escura (como o
	// pelo tordilho real), no espaço do modelo para não ter costuras
	if (dapple > 0.0) {
		vec2 g = vec2(mpos.z + mpos.x * 0.6, mpos.y * 1.1) * 11.0;
		g += vec2(ch_noise(g * 0.7), ch_noise(g * 0.7 + 9.1)) * 0.6;
		vec2 gi = floor(g);
		float f1 = 9.0;
		float f2 = 9.0;
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec2 cid = gi + vec2(float(i), float(j));
				vec2 o = vec2(ch_hash(cid), ch_hash(cid + 4.7)) * 0.8 + 0.1;
				float d = length(g - cid - o);
				if (d < f1) { f2 = f1; f1 = d; } else if (d < f2) { f2 = d; }
			}
		}
		float edge = f2 - f1;
		float net = 1.0 - smoothstep(0.0, 0.75, edge + 0.2 * (ch_noise(g * 2.0) - 0.5));
		float center = smoothstep(0.55, 0.05, f1);
		// mais rodelas no corpo e na anca; cabeça e pernas mais lisas
		float amt = dapple * (on_body ? 1.0 : 0.35) * smoothstep(0.2, 0.6, COLOR.b);
		c = mix(c, c * 0.74, net * amt * 0.6);
		c = mix(c, c * 1.1 + vec3(0.03), center * amt * 0.5);
	}
	// rosilho: fios brancos espalhados no corpo; cabeça e pernas ficam escuras
	if (roan > 0.0) {
		// de longe: mistura por igual (rosado ou azulado); de perto: cada fio
		float where = on_body ? 1.0 : (COLOR.a > 0.05 ? smoothstep(0.55, 0.85, COLOR.b) * 0.7 : 0.0);
		where *= 1.0 - clamp(COLOR.r, 0.0, 1.0) * 0.8;
		float near_hair = ch_noise(vec2(uv.x * 900.0, uv.y * 60.0));
		float fade = ch_fade(uv, 900.0);
		float hairmask = mix(roan * 0.3, step(1.0 - roan * 0.4, near_hair), fade);
		c = mix(c, vec3(0.8, 0.79, 0.78), clamp(hairmask, 0.0, 1.0) * where);
	}
	// pampa: manchas brancas grandes com borda irregular
	if (pinto > 0.0) {
		float pn = ch_fbm(vec2(mpos.z * 1.15 + pinto_seed, mpos.y * 1.5 + mpos.x * 0.4)) + ch_noise(vec2(mpos.z, mpos.y) * 8.0) * 0.06;
		float legs = COLOR.a > 0.05 ? 0.25 : 0.0;
		float face = COLOR.g > 0.01 ? -0.4 : 0.0;
		float m = smoothstep(0.53, 0.545, pn + legs + face);
		c = mix(c, vec3(0.88, 0.86, 0.82) * (0.95 + 0.1 * n), m * pinto);
	}
	// meias brancas
	int leg = int(COLOR.a * 4.0);
	if (COLOR.a > 0.05) {
		float sh = socks[clamp(leg, 0, 3)];
		float edge = sh + 0.04 * (ch_noise(uv * 30.0) - 0.5);
		c = mix(c, vec3(0.86, 0.84, 0.8), step(COLOR.b, edge) * step(0.001, sh));
	}
	// listra na cara
	if (COLOR.g > 0.01 && blaze > 0.0) {
		float fx = (1.0 - COLOR.g) * 0.25;
		float e = blaze + 0.012 * (ch_noise(uv * 25.0) - 0.5);
		c = mix(c, vec3(0.88, 0.86, 0.82), 1.0 - smoothstep(e - 0.006, e, fx));
	}
	// fios: tom de cada fio e das mechas (a textura detalhada)
	float strand = mix(1.0, 0.84 + 0.32 * ht.r, hair_strength);
	c *= strand;
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = wp.y - NODE_POSITION_WORLD.y;
	float dk = dust * (1.0 - smoothstep(0.0, 0.7, h)) * (0.5 + 0.5 * ch_noise(uv * 25.0));
	c = mix(c, dust_color, clamp(dk, 0.0, 0.8));
	ALBEDO = c * (0.95 + 0.08 * hairs);
	// pelo curto e liso brilha como cetim; as mechas quebram o reflexo
	// os fios quebram o reflexo em faixas finas; poeira e pelo seco o apagam
	ROUGHNESS = mix(0.6, 0.38, sweat) - 0.16 * (ht.a - 0.5) * hair_strength + 0.06 * hairs + dk * 0.3;
	SPECULAR = 0.4;
	NORMAL = ch_bump(NORMAL, VERTEX, ht.g * 0.0008 * hair_strength + hairs * 0.0001 + n * 0.0006);
	// direção dos fios (UV.y) a partir das derivadas: reflexo anisotrópico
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
			ANISOTROPY = sheen * (1.0 - dk) * (1.0 - smoothstep(0.0, 0.25, length(dpx) + length(dpy)));
		}
	}
	RIM = 0.35;
	RIM_TINT = 0.7;
}
