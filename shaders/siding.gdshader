shader_type spatial;
render_mode diffuse_burley;
// Madeira de construção de Águas Claras, procedural e em coordenadas locais do
// prédio (as peças são juntadas numa malha por prédio, então VERTEX já é local).
//   mode 0: tábuas sobrepostas (lap siding): sombra sob o lábio de cada tábua,
//           pregos nos montantes, nós, juntas de topo desencontradas
//   mode 1: tábua e mata-junta (vertical), para celeiros e cercas
//   mode 2: assoalho de calçada/varanda: tábuas atravessadas, frestas, gasto no meio
//   mode 3: telhas de madeira (shingles) em fiadas desencontradas, com limo e falhas
//   mode 4: peça serrada (postes, molduras, vigas): só veio e desgaste
// Envelhecimento: desbotado do sol (cinza prateado, mais no alto), escorridos de
// chuva, respingo de terra perto do chão, tinta descascando se houver.

uniform int mode = 0;
uniform vec3 base_color : source_color = vec3(0.47, 0.35, 0.24);
uniform vec3 alt_color : source_color = vec3(0.58, 0.45, 0.32);
uniform float board_w = 0.2;
uniform float weather = 0.5;           // 0 = madeira nova, 1 = bem castigada
uniform float paint_amount = 0.0;
uniform vec3 paint_color : source_color = vec3(0.85, 0.82, 0.74);
uniform vec3 moss_color : source_color = vec3(0.33, 0.36, 0.22);
uniform float sway = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
// fotos (Poly Haven, CC0): veio de madeira gasta e máscara de tinta descascada
uniform sampler2D grain_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D peel_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_on = 1.0;

#include "res://shaders/ground_detail.gdshaderinc"

varying vec3 lpos;
varying vec3 lnorm;
varying vec3 wpos;

void vertex() {
	lpos = VERTEX;
	lnorm = NORMAL;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(float n) { return fract(sin(n) * 43758.5453); }
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float nz(vec2 p) { return texture(noise_tex, p).r; }

// veio da madeira ao longo de u (u = comprimento da tábua)
float grain(float u, float v, float id) {
	float g = nz(vec2(u * 0.06 + id * 0.31, v * 2.6 + id * 0.17));
	float fine = nz(vec2(u * 0.7, v * 9.0 + id));
	// anéis puxados (linhas onduladas)
	float rings = sin((v * 38.0 + g * 9.0 + id * 3.0)) * 0.5 + 0.5;
	return g * 0.55 + fine * 0.25 + rings * 0.2;
}

void fragment() {
	vec3 an = abs(lnorm);
	float u; float v;
	vec3 col;
	float shade = 1.0;          // sombras de relevo (junta, lábio)
	vec2 nrm = vec2(0.0);       // inclinação do normal (x: ao longo de u, y: ao longo de v)
	float wear_top = 0.0;
	float rough = 0.86;
	// direções (locais) de u e v, e qual peça é (para a foto começar num lugar diferente)
	vec3 du_v = vec3(1.0, 0.0, 0.0);
	vec3 dv_v = vec3(0.0, 1.0, 0.0);
	float bid = 0.0;

	if (mode == 3) {
		// telhado: u ao longo da cumeeira, v descendo a água
		vec3 n = normalize(lnorm);
		vec3 ridge = normalize(cross(vec3(0.0, 1.0, 0.0), n) + vec3(1e-4, 0.0, 0.0));
		vec3 down = normalize(cross(n, ridge));
		u = dot(lpos, ridge);
		v = dot(lpos, down);
		du_v = ridge;
		dv_v = down;
		float row_h = 0.17;
		float rv = v / row_h;
		float row = floor(rv);
		float fr = fract(rv);
		float uo = u / 0.26 + hash(row) * 7.0;
		// larguras variadas: a célula é dividida em 1 ou 2 telhas
		float cell = floor(uo);
		float fu = fract(uo);
		float split = step(0.55, hash(cell * 3.1 + row * 7.7));
		float sid = cell * 2.0 + (split > 0.5 && fu > 0.5 ? 1.0 : 0.0);
		float fu2 = split > 0.5 ? fract(fu * 2.0) : fu;
		float r = hash(sid * 1.37 + row * 11.3);
		bid = sid * 1.37 + row * 11.3;
		col = mix(base_color, alt_color, r);
		col *= 0.8 + 0.35 * nz(vec2(u * 0.8 + sid, v * 0.12));
		// frestas entre telhas e sombra sob a fiada de cima
		float gap = smoothstep(0.0, 0.05, fu2) * smoothstep(1.0, 0.95, fu2);
		float lip = smoothstep(0.0, 0.22, fr);      // perto da borda de cima: sombra da fiada acima
		shade = mix(0.45, 1.0, gap) * mix(0.55, 1.0, lip);
		// telhas empenadas, algumas mais escuras (molhadas) e umas faltando
		float curl = hash(sid * 5.3 + row);
		shade *= 0.85 + 0.25 * curl;
		if (hash(sid * 9.1 + row * 2.3) > 0.985) { col *= 0.35; }
		nrm = vec2((fu2 - 0.5) * 0.25, (fr - 0.5) * 0.6);
		// limo e liquen nas partes que ficam úmidas
		float moss = smoothstep(0.58, 0.75, nz(wpos.xz * 0.09 + vec2(row * 0.01)) + (1.0 - fr) * 0.12) * weather;
		col = mix(col, moss_color * (0.8 + 0.4 * nz(wpos.xz * 1.3)), moss * 0.75);
		float lichen = step(0.82, nz(vec2(u, v) * 2.7)) * weather;
		col = mix(col, vec3(0.62, 0.62, 0.52), lichen * 0.5);
		rough = 0.92;
	} else if (mode == 2) {
		// assoalho: tábuas atravessadas (u ao longo do z local)
		u = lpos.z; v = lpos.x;
		du_v = vec3(0.0, 0.0, 1.0); dv_v = vec3(1.0, 0.0, 0.0);
		if (an.x > an.y && an.x > an.z) { u = lpos.y; v = lpos.z; du_v = vec3(0.0, 1.0, 0.0); dv_v = vec3(0.0, 0.0, 1.0); }
		else if (an.z > an.y) { u = lpos.x; v = lpos.y; du_v = vec3(1.0, 0.0, 0.0); dv_v = vec3(0.0, 1.0, 0.0); }
		float pv = v / 0.15;
		float id = floor(pv);
		bid = id;
		float f = fract(pv);
		float r = hash(id * 7.13);
		col = mix(base_color, alt_color, r) * (0.72 + 0.5 * grain(u, v, id));
		shade = mix(0.25, 1.0, smoothstep(0.0, 0.07, f) * smoothstep(1.0, 0.93, f));
		// juntas de topo
		float seg = fract((u + hash(id) * 5.0) / 3.1);
		shade *= mix(0.4, 1.0, smoothstep(0.0, 0.01, seg));
		// cabeças de prego nas vigas
		float nail = smoothstep(0.035, 0.02, length(vec2((fract(u / 0.9) - 0.5) * 0.9, (f - 0.5) * 0.15)));
		col = mix(col, vec3(0.12, 0.1, 0.09), nail * 0.8);
		// caminho gasto e poeira nas bordas
		float worn = nz(vec2(lpos.x * 0.05, lpos.z * 0.3));
		col = mix(col, col * 1.25 + vec3(0.05), smoothstep(0.45, 0.7, worn) * 0.5);
		col = mix(col, vec3(0.6, 0.5, 0.38), smoothstep(0.55, 0.8, nz(wpos.xz * 0.4)) * 0.35);
		nrm = vec2(0.0, (f - 0.5) * 0.2);
	} else if (mode == 4) {
		// peça serrada: veio ao longo do maior eixo aproximado
		u = an.y > 0.6 ? lpos.x + lpos.z : lpos.y;
		v = an.x > an.z ? lpos.z : lpos.x;
		if (an.y > 0.6) { v = lpos.x - lpos.z; }
		du_v = an.y > 0.6 ? vec3(0.7071, 0.0, 0.7071) : vec3(0.0, 1.0, 0.0);
		dv_v = an.y > 0.6 ? vec3(0.7071, 0.0, -0.7071) : (an.x > an.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0));
		col = mix(base_color, alt_color, nz(vec2(u, v) * 0.3)) * (0.75 + 0.45 * grain(u, v, 0.0));
		// rachaduras longitudinais
		float crack = smoothstep(0.012, 0.0, abs(nz(vec2(v * 1.5, u * 0.05)) - 0.5)) ;
		shade = 1.0 - crack * 0.6;
	} else {
		// paredes: u na horizontal ao longo da parede, v para cima
		u = an.x > an.z ? lpos.z : lpos.x;
		v = lpos.y;
		du_v = an.x > an.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		dv_v = vec3(0.0, 1.0, 0.0);
		if (an.y > 0.7) { u = lpos.x; v = lpos.z; du_v = vec3(1.0, 0.0, 0.0); dv_v = vec3(0.0, 0.0, 1.0); }
		if (mode == 1) {
			// tábua e mata-junta: troca os eixos
			float t = u; u = v; v = t;
			vec3 tdv = du_v; du_v = dv_v; dv_v = tdv;
			float bw = board_w * 1.6;
			float pv = v / bw;
			float id = floor(pv);
			float f = fract(pv);
			float r = hash(id * 3.7);
			bid = id * 3.7;
			col = mix(base_color, alt_color, r) * (0.72 + 0.5 * grain(u, v, id));
			// mata-junta saliente sobre a emenda
			float bat = smoothstep(0.1, 0.06, abs(f - 0.0)) + smoothstep(0.9, 0.94, f);
			shade = mix(1.0, 0.7, smoothstep(0.08, 0.13, f) * smoothstep(0.16, 0.12, f));
			shade *= mix(1.0, 0.7, smoothstep(0.84, 0.88, f) * smoothstep(0.92, 0.88, f));
			col *= 1.0 + bat * 0.08;
			nrm = vec2(0.0, bat * 0.2);
		} else {
			float pv = v / board_w;
			float id = floor(pv);
			float f = fract(pv);       // 0 = borda de baixo (lábio), 1 = topo (sob a tábua de cima)
			float r = hash(id * 7.13);
			float off = hash(id * 1.9) * 4.0;
			float su = (u + off) / 3.6;
			float seg = floor(su);
			float rr = hash(id * 7.13 + seg * 3.3);
			bid = id * 7.13 + seg * 3.3;
			col = mix(base_color, alt_color, rr) * (0.72 + 0.5 * grain(u, v, id + seg * 13.0));
			// lábio da tábua de cima projeta sombra no topo desta
			shade = mix(0.42, 1.0, smoothstep(1.0, 0.86, f));
			shade *= mix(1.18, 1.0, smoothstep(0.0, 0.08, f));      // aresta de baixo pega luz
			// junta de topo
			shade *= mix(0.35, 1.0, smoothstep(0.0, 0.006, fract(su)) * smoothstep(1.0, 0.994, fract(su)));
			// pregos nos montantes (a cada 60 cm), perto da borda de baixo
			vec2 np = vec2((fract(u / 0.6) - 0.5) * 0.6, (f - 0.2) * board_w);
			float nail = smoothstep(0.012, 0.006, length(np));
			col = mix(col, vec3(0.1, 0.08, 0.07), nail * 0.85);
			// escorrido de ferrugem abaixo do prego
			float rust = smoothstep(0.012, 0.0, abs(np.x)) * smoothstep(0.0, -0.08, np.y) * smoothstep(-0.12, -0.05, np.y);
			col = mix(col, vec3(0.32, 0.18, 0.1), rust * 0.35 * weather);
			// nós na madeira
			vec2 kc = vec2(floor(u / 1.3), id);
			float kh = hash2(kc);
			if (kh > 0.8) {
				vec2 kp = vec2((fract(u / 1.3) - 0.3 - kh * 0.4) * 1.3, (f - 0.5) * board_w);
				float knot = smoothstep(0.035, 0.012, length(kp * vec2(0.55, 1.0)));
				col = mix(col, col * 0.35, knot);
			}
			nrm = vec2(0.0, -0.35 + f * 0.15);
		}
	}

	// foto do veio: comprimento da peça ao longo do veio da foto, cada peça num
	// pedaço diferente; vira detalhe de claro/escuro e relevo
	float along = mode == 3 ? v : u;
	float across = mode == 3 ? u : v;
	vec3 tn = vec3(0.0, 0.0, 1.0);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float near_w = 1.0 - smoothstep(25.0, 90.0, dist);
	if (tex_on > 0.5) {
		vec2 guv = vec2(across / 0.5 + hash(bid * 3.1) * 5.0, along / 0.9 + hash(bid * 5.7) * 9.0);
		vec3 gavg = textureLod(grain_tex, vec2(0.5), 11.0).rgb;
		col *= mix(vec3(1.0), gd_ratio_k(texture(grain_tex, guv).rgb, gavg, 0.25, 1.9), 0.6 + 0.4 * near_w);
		// manchas grandes do veio, que ainda aparecem de longe
		col *= mix(vec3(1.0), gd_ratio_k(texture(grain_tex, guv * vec2(0.3, 0.12) + 0.29).rgb, gavg, 0.2, 2.2), 0.35 + 0.4 * (1.0 - near_w));
		col *= 0.9 + 0.2 * hash(bid * 2.9 + 0.7);
		tn = texture(grain_nrm, guv).rgb * 2.0 - 1.0;
	}
	float peel = 1.0;
	// tinta (desbotada e descascando)
	if (paint_amount > 0.0) {
		// descasca em tiras ao longo do veio, mais nas partes baixas e nas bordas das tábuas
		float pn = nz(vec2(u * 0.12, v * 3.5)) * 0.7 + nz(vec2(u * 0.9, v * 7.0)) * 0.3;
		peel = smoothstep(0.7, 0.76, pn + weather * 0.06 + (1.0 - smoothstep(0.0, 1.5, lpos.y)) * 0.08);
		if (tex_on > 0.5) {
			// onde a foto de tinta descascada mostra madeira, em zonas mais castigadas
			vec3 pt = texture(peel_tex, vec2(u, v) / 0.76 + vec2(0.0, bid * 0.37)).rgb;
			float bare = smoothstep(0.3, 0.7, pt.r);   // máscara: branco = madeira exposta
			float zone = smoothstep(0.55, 0.75, nz(vec2(u, v) * 0.09) + weather * 0.15 + (1.0 - smoothstep(0.0, 1.5, lpos.y)) * 0.15);
			peel = max(peel * 0.6, bare * zone);
		}
		vec3 pc = paint_color;
		// desbotada pelo sol (perde cor e fica calcária)
		pc = mix(pc, vec3(dot(pc, vec3(0.3, 0.59, 0.11))) * vec3(1.03, 1.0, 0.95), 0.25 + 0.15 * nz(vec2(u, v) * 0.05 + 0.3));
		pc *= 0.86 + 0.2 * nz(vec2(u * 0.05, v * 0.4));
		pc = mix(pc, pc * 0.75 + vec3(0.12), weather * 0.4);
		col = mix(col, pc, paint_amount * (1.0 - peel));
	}

	// sol: madeira cinza-prateada, mais no alto e nas faces que pegam sol
	float bleach = weather * (0.35 + 0.4 * smoothstep(0.0, 6.0, lpos.y)) * (0.6 + 0.6 * nz(wpos.xz * 0.02 + wpos.y * 0.03));
	vec3 silver = vec3(dot(col, vec3(0.33))) * vec3(1.02, 1.0, 0.96) * 1.12;
	col = mix(col, silver, clamp(bleach, 0.0, 0.75) * (1.0 - paint_amount * 0.6));
	// escorridos verticais de chuva
	if (mode != 2 && mode != 3) {
		float streak = nz(vec2(wpos.x * 2.1 + wpos.z * 2.1, wpos.y * 0.08));
		col *= 1.0 - smoothstep(0.55, 0.85, streak) * 0.28 * weather;
	}
	// respingo de terra perto do chão
	float splash = 1.0 - smoothstep(0.15, 0.9 + nz(wpos.xz * 0.6) * 0.5, lpos.y);
	col = mix(col, vec3(0.5, 0.41, 0.3) * (0.85 + 0.3 * nz(wpos.xz * 3.0)), splash * 0.55 * step(an.y, 0.7));

	ALBEDO = col * shade;
	ROUGHNESS = rough;
	SPECULAR = 0.22;
	// relevo em espaço local -> vista: inclinação das tábuas/juntas e o veio da foto
	vec3 a_v = mode == 3 ? dv_v : du_v;   // direção do comprimento
	vec3 c_v = mode == 3 ? du_v : dv_v;   // direção da largura
	float gs = 0.7 * (1.0 - paint_amount * (1.0 - peel) * 0.8) * (0.4 + 0.6 * near_w) * tex_on;
	vec3 n = normalize(lnorm) + du_v * (nrm.x + (nz(vec2(u * 0.5, v * 6.0)) - 0.5) * 0.5) + dv_v * nrm.y;
	n += (c_v * tn.x + a_v * tn.y) * gs;
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(normalize(n), 0.0))).xyz);
}
