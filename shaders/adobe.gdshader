shader_type spatial;
render_mode diffuse_burley;
// Parede de adobe rebocada: reboco de barro irregular, caiação opcional que
// descasca, tijolos de adobe aparecendo onde o reboco caiu, rachaduras,
// barra de terra e umidade junto ao chão e escorridos sob as vigas.
// Tudo em coordenadas de mundo (projeção nos três eixos), então não depende
// das UVs das caixas.

uniform vec3 plaster : source_color = vec3(0.72, 0.56, 0.4);
uniform vec3 brick : source_color = vec3(0.56, 0.4, 0.27);
uniform vec3 lime : source_color = vec3(0.8, 0.76, 0.68);
uniform float whitewash = 0.0;      // 0 só barro, 1 caiado
uniform float decay = 0.5;          // quanto reboco já caiu
uniform float ground_y = 0.0;       // altura do chão (mundo)
// foto de reboco de barro rachado (Poly Haven, CC0), como detalhe e relevo
uniform sampler2D plaster_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plaster_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_on = 1.0;

#include "res://shaders/ground_detail.gdshaderinc"

varying vec3 wpos;
varying vec3 wnrm;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		s += a * noise(p);
		p = p * 2.03 + 1.7;
		a *= 0.5;
	}
	return s;
}

// rachadura: vale estreito de um ruído
float crack(vec2 p) {
	float n = abs(fbm(p) - 0.5);
	return 1.0 - smoothstep(0.0, 0.025, n);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 an = abs(wnrm);
	// coordenada da face: horizontal ao longo da parede e vertical
	vec2 uv = an.x > an.z ? vec2(wpos.z, wpos.y) : vec2(wpos.x, wpos.y);
	vec3 au = an.x > an.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 av = vec3(0.0, 1.0, 0.0);
	if (an.y > 0.7) {
		uv = wpos.xz;
		au = vec3(1.0, 0.0, 0.0);
		av = vec3(0.0, 0.0, 1.0);
	}
	float h = wpos.y - ground_y;
	float big = fbm(uv * 0.35);
	float mid = fbm(uv * 1.7 + 4.0);
	float fine = noise(uv * 26.0);
	// tijolos de adobe (40 x 10 cm, fiadas alternadas)
	vec2 bq = uv / vec2(0.42, 0.11);
	bq.x += 0.5 * mod(floor(bq.y), 2.0);
	vec2 bf = fract(bq);
	float mortar = max(smoothstep(0.92, 0.98, bf.y) + smoothstep(0.08, 0.02, bf.y), smoothstep(0.96, 0.995, bf.x) + smoothstep(0.04, 0.005, bf.x));
	float bvar = hash(floor(bq));
	vec3 bc = brick * (0.82 + 0.3 * bvar) * (0.9 + 0.2 * fine);
	bc = mix(bc, brick * 0.6 + vec3(0.06), clamp(mortar, 0.0, 1.0) * 0.8);
	// onde o reboco caiu: mais embaixo e nas quinas da mancha grande
	float loss = smoothstep(0.69 - decay * 0.16, 0.74 - decay * 0.16, big * 0.7 + mid * 0.45 + (1.0 - smoothstep(0.0, 1.2, h)) * 0.25 * decay);
	// reboco de barro com manchas e marcas da desempenadeira
	vec3 pc = plaster * (0.86 + 0.22 * mid + 0.08 * fine);
	pc *= 0.96 + 0.06 * sin(uv.x * 9.0 + mid * 6.0);
	// caiação, que também descasca
	float wash = whitewash * smoothstep(0.35, 0.45, fbm(uv * 2.4 + 9.0) + 0.25 * whitewash);
	pc = mix(pc, lime * (0.92 + 0.1 * fine), wash);
	// foto: o reboco de barro (escala real ~2 m) e, mais fina, nos tijolos
	vec3 tn = vec3(0.0, 0.0, 1.0);
	if (tex_on > 0.5) {
		vec3 pavg = textureLod(plaster_tex, vec2(0.5), 11.0).rgb;
		// duas escalas da foto (1,6 m e 2,9 m girada) trocando por manchas de
		// ruído: a repetição some
		vec2 puv = uv / 1.6 + vec2(0.37, 0.11);
		vec2 puv2 = gd_rot(uv, 1.1) / 2.9 + vec2(0.71, 0.53);
		float pm = smoothstep(0.42, 0.58, fbm(uv * 0.42 + 7.3));
		vec3 ptex = mix(texture(plaster_tex, puv).rgb, texture(plaster_tex, puv2).rgb, pm);
		vec3 pr = gd_ratio_k(ptex, pavg, 0.35, 1.6);
		pc *= mix(pr, vec3(1.0) + (pr - 1.0) * 0.5, wash);
		bc *= gd_ratio_k(texture(plaster_tex, uv / 0.7 + 0.5).rgb, pavg, 0.3, 1.4);
		vec3 tn1 = texture(plaster_nrm, puv).rgb * 2.0 - 1.0;
		// o normal da escala girada precisa voltar para os eixos da parede
		vec3 tn2 = texture(plaster_nrm, puv2).rgb * 2.0 - 1.0;
		tn2.xy = gd_rot(tn2.xy, -1.1);
		tn = mix(tn1, tn2, pm);
	}
	vec3 c = mix(pc, bc, loss);
	// rachaduras no reboco
	float cr = crack(uv * 1.3 + 2.0) * (1.0 - loss) * smoothstep(0.3, 0.6, mid);
	c *= 1.0 - cr * 0.45;
	// barra de terra e umidade junto ao chão
	float splash = (1.0 - smoothstep(0.0, 0.55 + 0.25 * big, h));
	c = mix(c, c * 0.62 + vec3(0.07, 0.05, 0.03), splash * 0.75);
	// escorridos verticais escuros
	float streak = smoothstep(0.55, 0.85, noise(vec2(uv.x * 3.5, 0.0) + vec2(0.0, uv.y * 0.15))) * smoothstep(0.4, 2.2, h);
	c *= 1.0 - streak * 0.18;
	ALBEDO = c;
	ROUGHNESS = 0.94 - wash * 0.08;
	SPECULAR = 0.25;
	// relevo: tijolos saltados onde não há reboco, rachaduras fundas
	float bump = (1.0 - loss) * (mid * 0.004 + fine * 0.0008) + loss * (1.0 - mortar) * 0.006 - cr * 0.003;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhdx = dFdx(bump);
	float dhdy = dFdy(bump);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 g = sign(det) * (dhdx * r1 + dhdy * r2);
	vec3 nn = normalize(abs(det) * NORMAL - g * 1.0);
	if (!any(isnan(nn))) {
		// relevo da foto (some um pouco onde a caiação cobre e onde o reboco caiu)
		vec3 tw = (au * tn.x + av * tn.y) * 0.8 * (1.0 - loss * 0.6) * (1.0 - wash * 0.4) * tex_on;
		NORMAL = normalize(nn + (VIEW_MATRIX * vec4(tw, 0.0)).xyz);
	}
}
