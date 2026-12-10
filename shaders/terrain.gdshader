shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Terreno desértico: areia, terra vermelha, capim seco, estratos de rocha nas encostas,
// estradas com sulcos de roda e leito de rio úmido.

uniform sampler2D splat_tex : filter_linear, repeat_disable;     // R=estrada G=capim B=umidade(rio) A=vale verde
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap, repeat_enable;
// texturas fotográficas (Poly Haven, CC0): areia com cascalho, terra rachada,
// trilha pedregosa e paredão de rocha em camadas
uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_ao : hint_default_white, filter_linear_mipmap, repeat_enable;   // oclusão das covinhas da areia
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_on = 1.0;
uniform vec2 world_origin = vec2(-800.0, -800.0);
uniform float world_size = 1600.0;
uniform vec3 sand_color : source_color = vec3(0.74, 0.55, 0.38);
uniform vec3 dirt_color : source_color = vec3(0.62, 0.36, 0.22);
uniform vec3 rock_color : source_color = vec3(0.62, 0.33, 0.20);
uniform vec3 rock_color2 : source_color = vec3(0.78, 0.52, 0.34);
uniform vec3 foot_color : source_color = vec3(0.80, 0.50, 0.31);
uniform vec3 foot_color2 : source_color = vec3(0.68, 0.36, 0.22);
uniform vec3 granite_color : source_color = vec3(0.70, 0.54, 0.45);
uniform vec3 granite_color2 : source_color = vec3(0.55, 0.41, 0.35);
uniform vec3 grass_color : source_color = vec3(0.60, 0.55, 0.32);
uniform vec3 road_color : source_color = vec3(0.58, 0.47, 0.36);
uniform vec3 wet_color : source_color = vec3(0.36, 0.30, 0.22);
// vale verde (Águas Claras): terra clara, capim dourado alto com manchas verdes,
// encostas de rocha acinzentada com mato
uniform vec3 lush_soil : source_color = vec3(0.66, 0.56, 0.42);
uniform vec3 lush_dry : source_color = vec3(0.70, 0.60, 0.36);
uniform vec3 lush_green : source_color = vec3(0.38, 0.43, 0.21);
uniform vec3 lush_rock : source_color = vec3(0.50, 0.46, 0.41);
uniform vec3 lush_rock2 : source_color = vec3(0.64, 0.58, 0.50);
// rua de Águas Claras: sulcos de roda e trilha dos cavalos alinhados com a rua
uniform vec2 street_center = vec2(68.0, 515.0);
uniform vec2 street_dir = vec2(-0.3, 0.954);
uniform float street_len = 90.0;

#include "res://shaders/ground_detail.gdshaderinc"

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float n2(vec2 p) { return texture(noise_tex, p).r; }

void fragment() {
	vec2 suv = (wpos.xz - world_origin) / world_size;
	vec4 sp = texture(splat_tex, suv);
	float big = n2(wpos.xz * 0.0021);
	float mid = n2(wpos.xz * 0.013);
	float fine = n2(wpos.xz * 0.11);
	float slope = 1.0 - clamp(wnorm.y, 0.0, 1.0);

	float dist = length(wpos - CAMERA_POSITION_WORLD);
	// duas escalas da mesma foto (perto: ~3 m por repetição; longe: ~19 m,
	// girada), misturadas por uma mancha de ruído: some o "azulejo"
	float near_w = 1.0 - smoothstep(25.0, 110.0, dist);
	vec2 uvn = wpos.xz / 3.2;
	vec2 uvf = gd_rot(wpos.xz, 0.61) / 19.0;
	float tile_mix = smoothstep(0.35, 0.65, mid);

	// solo base: mistura areia / terra vermelha
	float dirt_w = smoothstep(0.35, 0.7, big + (mid - 0.5) * 0.4);
	vec3 ground = mix(sand_color, dirt_color, dirt_w);
	ground *= 0.92 + 0.12 * fine;
	vec3 nt = vec3(0.0, 0.0, 1.0);
	vec3 gdet = vec3(1.0);
	if (tex_on > 0.5) {
		vec3 s_avg = textureLod(sand_tex, vec2(0.5), 11.0).rgb;
		vec3 d_avg = textureLod(dirt_tex, vec2(0.5), 11.0).rgb;
		vec3 s_n = texture(sand_tex, uvn).rgb;
		vec3 s_f = texture(sand_tex, uvf).rgb;
		vec3 d_n = texture(dirt_tex, uvn * 0.8 + 0.37).rgb;
		vec3 d_f = texture(dirt_tex, uvf * 0.9 + 0.11).rgb;
		vec3 rs = mix(gd_ratio(s_f, s_avg, 0.55), gd_ratio(s_n, s_avg, 0.55) * mix(vec3(1.0), gd_ratio(s_f, s_avg, 0.3), 0.5), near_w * (1.0 - tile_mix * 0.4));
		vec3 rd = mix(gd_ratio(d_f, d_avg, 0.55), gd_ratio(d_n, d_avg, 0.55) * mix(vec3(1.0), gd_ratio(d_f, d_avg, 0.3), 0.5), near_w * (1.0 - tile_mix * 0.4));
		gdet = mix(rs, rd, dirt_w);
		// covinhas da areia: a oclusão da foto escurece o fundo de cada uma (só de perto)
		float s_ao = mix(texture(sand_ao, uvf).r, texture(sand_ao, uvn).r, near_w);
		gdet *= mix(1.0, mix(0.82, 1.0, s_ao), (1.0 - dirt_w) * (0.4 + 0.6 * near_w));
		vec3 sn = mix(texture(sand_nrm, uvf).rgb, texture(sand_nrm, uvn).rgb, near_w);
		vec3 dn0 = mix(texture(dirt_nrm, uvf * 0.9 + 0.11).rgb, texture(dirt_nrm, uvn * 0.8 + 0.37).rgb, near_w);
		nt = mix(sn, dn0, dirt_w) * 2.0 - 1.0;
	}
	// pedregulhos escuros espalhados (com a foto de areia fina, só alguns)
	float pebble = smoothstep(0.72, 0.78, n2(wpos.xz * 0.9)) * (1.0 - tex_on * 0.6);
	ground = mix(ground, ground * 0.62, pebble * 0.6);

	// capim seco em manchas
	float g = sp.g * smoothstep(0.35, 0.65, mid + fine * 0.3);
	ground = mix(ground, grass_color * (0.8 + 0.3 * fine), g * 0.75);

	// vale verde: solo mais claro e capim cobrindo quase tudo
	float lush = sp.a;
	if (lush > 0.001) {
		vec3 soil = lush_soil * (0.86 + 0.22 * fine);
		soil = mix(soil, soil * 0.7, pebble * 0.5);
		float cover = smoothstep(0.2, 0.55, mid * 0.8 + fine * 0.4 + 0.15) * (1.0 - sp.r);
		vec3 grassy = mix(lush_dry, lush_green, smoothstep(0.45, 0.75, big * 0.6 + mid * 0.6 - 0.1));
		grassy *= 0.78 + 0.34 * fine;
		vec3 lg = mix(soil, grassy, cover * 0.9);
		ground = mix(ground, lg, lush);
	}
	// detalhe da foto por cima de tudo (no capim fica mais fraco)
	ground *= mix(gdet, mix(vec3(1.0), gdet, 0.55), clamp(g * 0.75 + lush * 0.5, 0.0, 1.0));

	// estratos de rocha (camadas horizontais) nas encostas
	// as listras finas somem com a distância (antes viravam um chiado listrado
	// nas montanhas do horizonte)
	float bfade = 1.0 - smoothstep(80.0, 260.0, dist);
	float bands = mix(0.5, sin(wpos.y * 1.35 + n2(wpos.xz * 0.02) * 6.0) * 0.5 + 0.5, 1.0 - smoothstep(250.0, 700.0, dist));
	float bands2 = mix(0.5, sin(wpos.y * 4.1 + mid * 3.0) * 0.5 + 0.5, bfade);
	vec3 rock = mix(rock_color, rock_color2, bands * 0.7 + bands2 * 0.3);
	// camadas grandes de sedimento (3 a 14 m), cada uma com a sua cor: vermelho
	// fundo, laranja, bege e marrom, quase horizontais, só levemente onduladas
	float ly = wpos.y + (n2(wpos.xz * 0.0021) - 0.5) * 9.0 + (n2(wpos.xz * 0.017) - 0.5) * 1.6;
	float lk = ly / 8.5;
	float lid = floor(lk);
	float lh = fract(sin(lid * 12.9898) * 43758.5453);
	float lh2 = fract(sin(lid * 78.233) * 12345.6789);
	vec3 lcol = lh < 0.4 ? vec3(0.66, 0.29, 0.15) : (lh < 0.7 ? vec3(0.8, 0.43, 0.23) : (lh < 0.84 ? vec3(0.84, 0.6, 0.4) : vec3(0.52, 0.26, 0.16)));
	lcol *= 0.9 + 0.2 * lh2;
	// junta entre camadas: risco escuro
	float joint = smoothstep(0.06, 0.0, fract(lk)) * (0.6 + 0.4 * lh2);
	rock = mix(rock, lcol, 0.62);
	rock *= 1.0 - joint * 0.42;
	// juntas verticais: fendas que racham cada camada em blocos (deslocadas de
	// uma camada para a outra), só nas paredes íngremes e de perto/meia distância
	float ju = abs(wnorm.x) > abs(wnorm.z) ? wpos.z : wpos.x;
	float jf = fract(ju / (6.0 + 4.0 * lh2) + lh * 0.7 + (n2(vec2(ju * 0.02, wpos.y * 0.03)) - 0.5) * 0.35);
	float vj = (1.0 - smoothstep(0.0, 0.03, abs(jf - 0.5))) * smoothstep(0.55, 0.85, slope) * (1.0 - smoothstep(150.0, 450.0, dist));
	rock *= 1.0 - vj * 0.4;
	rock = mix(rock, rock * 1.12, smoothstep(0.03, 0.08, abs(jf - 0.5)) * (1.0 - smoothstep(0.08, 0.2, abs(jf - 0.5))) * smoothstep(0.55, 0.85, slope) * 0.5);
	rock *= 0.8 + 0.3 * n2(vec2(wpos.x + wpos.z, wpos.y) * 0.08);
	if (lush > 0.001) {
		vec3 lr = mix(lush_rock, lush_rock2, bands * 0.6 + bands2 * 0.4) * (0.8 + 0.3 * n2(vec2(wpos.x + wpos.z, wpos.y) * 0.08));
		// manchas de mato nas encostas menos íngremes
		float scrub = smoothstep(0.5, 0.7, n2(wpos.xz * 0.07 + wpos.y * 0.05)) * (1.0 - smoothstep(0.45, 0.75, slope));
		lr = mix(lr, lush_green * (0.6 + 0.4 * fine), scrub * 0.8);
		rock = mix(rock, lr, lush);
	}
	float rockw = smoothstep(0.30, 0.52, slope + (mid - 0.5) * 0.25);
	// serras fora do mapa (ver Terrain.analytic_height):
	// contrafortes = morros redondos de terra laranja, com sulcos de erosão e
	// moitas escuras salpicadas; serra alta = granito rosado-bege recortado
	float ed = max(abs(wpos.x), abs(wpos.z)) + (n2(wpos.xz * 0.0009) - 0.5) * 220.0;
	float fz = smoothstep(780.0, 1000.0, ed) * (1.0 - lush);
	if (fz > 0.001) {
		float pz = smoothstep(1250.0, 1750.0, ed) * smoothstep(110.0, 260.0, wpos.y + (mid - 0.5) * 80.0);
		// terra dos morros: laranja queimado, mais vermelha nos sulcos (onde a
		// encosta é mais íngreme) e mais clara nas lombadas
		vec3 fcol = mix(foot_color, foot_color2, smoothstep(0.08, 0.32, slope + (fine - 0.5) * 0.12));
		fcol *= 0.9 + 0.2 * mid;
		// faixas de sedimento bem suaves e largas, só de cor (nada de degrau)
		fcol *= 0.94 + 0.08 * sin(wpos.y * 0.21 + big * 5.0);
		float dots = smoothstep(0.62, 0.74, n2(wpos.xz * 0.075) * 0.65 + n2(wpos.xz * 0.37) * 0.35) * (1.0 - smoothstep(0.3, 0.55, slope));
		fcol = mix(fcol, vec3(0.25, 0.27, 0.17) * (0.8 + 0.3 * fine), dots * 0.75);
		// granito: blocos rosados com fendas escuras e manchas de líquen claro
		vec3 gcol = mix(granite_color, granite_color2, smoothstep(0.35, 0.7, n2(wpos.xz * 0.011 + wpos.y * 0.004)));
		float crev = smoothstep(0.58, 0.7, n2(vec2(wpos.x - wpos.z, wpos.y * 1.7) * 0.018));
		gcol *= 1.0 - crev * 0.38 * smoothstep(0.3, 0.6, slope);
		gcol *= 0.86 + 0.24 * n2(vec2(wpos.x + wpos.z, wpos.y) * 0.05);
		vec3 scree = mix(granite_color, foot_color, 0.45) * (0.88 + 0.2 * fine);
		scree = mix(scree, vec3(0.28, 0.29, 0.2), dots * 0.5);
		float grock = smoothstep(0.18, 0.4, slope + (mid - 0.5) * 0.2);
		vec3 pcol = mix(scree, gcol, grock);
		vec3 hz = mix(fcol, pcol, pz);
		ground = mix(ground, hz * mix(vec3(1.0), gdet, 0.5), fz);
		rock = mix(rock, mix(fcol * 0.92, gcol, pz), fz);
		// os morros são de terra: rocha só onde for quase a prumo; o granito sim
		rockw = mix(rockw, mix(smoothstep(0.62, 0.85, slope), grock, pz), fz);
	}
	if (tex_on > 0.5 && rockw > 0.01) {
		// paredão em camadas, projetado nos três eixos (sem esticar nas encostas)
		vec3 r_avg = textureLod(rock_tex, vec2(0.5), 11.0).rgb;
		vec3 rp = wpos / 5.5;
		vec3 rr = gd_ratio(gd_tri_color(rock_tex, rp, wnorm), r_avg, 0.45);
		vec3 rr2 = gd_ratio(gd_tri_color(rock_tex, wpos / 23.0 + 0.3, wnorm), r_avg, 0.3);
		rock *= mix(rr2, rr * mix(vec3(1.0), rr2, 0.4), near_w * 0.8 + 0.2);
		// a mesma foto em escala de montanha (~90 m e ~380 m): é o que continua
		// dando textura de rocha quando a foto pequena já virou só a cor média
		float far_w = smoothstep(60.0, 300.0, dist);
		vec3 rr3 = gd_ratio_k(gd_tri_color(rock_tex, wpos / 90.0 + 0.61, wnorm), r_avg, 0.35, 1.35);
		vec3 rr4 = gd_ratio_k(gd_tri_color(rock_tex, wpos / 380.0 + 0.17, wnorm), r_avg, 0.3, 1.5);
		rock *= mix(vec3(1.0), rr3 * mix(vec3(1.0), rr4, 0.7), 0.35 + 0.65 * far_w);
	}
	// escorridos escuros de "verniz do deserto" descendo pelos paredões
	float vstreak = n2(vec2((wpos.x - wpos.z) * 0.035 + wpos.y * 0.002, wpos.y * 0.0025));
	rock *= 1.0 - smoothstep(0.55, 0.8, vstreak) * 0.35 * smoothstep(0.45, 0.8, slope);
	// nos patamares das montanhas: talude de pedra solta (mais claro) e moitas
	// escuras de arbusto espalhadas, que de longe salpicam a encosta
	float mtn = smoothstep(40.0, 90.0, wpos.y) * (1.0 - lush) * (1.0 - fz);
	if (mtn > 0.001) {
		float talus = smoothstep(0.12, 0.3, slope) * (1.0 - rockw);
		ground = mix(ground, mix(rock, sand_color, 0.45) * (0.9 + 0.2 * fine), talus * mtn * 0.7);
		float scrub = smoothstep(0.6, 0.72, n2(wpos.xz * 0.11) * 0.7 + n2(wpos.xz * 0.6) * 0.3) * (1.0 - smoothstep(0.35, 0.6, slope));
		ground = mix(ground, vec3(0.22, 0.27, 0.16) * (0.8 + 0.3 * fine), scrub * mtn * 0.6);
	}
	vec3 col = mix(ground, rock, rockw);

	// estrada com sulcos de rodas
	float road = sp.r;
	float ruts = 1.0 - 0.18 * smoothstep(0.55, 0.9, sin(fine * 12.0 + wpos.x * 0.0) * 0.5 + 0.5);
	vec3 rcol = road_color * (0.9 + 0.15 * fine) * ruts;
	float road_w = smoothstep(0.15, 0.6, road) * (1.0 - rockw * 0.7);
	if (tex_on > 0.5 && road_w > 0.01) {
		vec3 t_avg = textureLod(road_tex, vec2(0.5), 11.0).rgb;
		vec3 rn = gd_ratio(texture(road_tex, uvn * 1.1).rgb, t_avg, 0.5);
		vec3 rf = gd_ratio(texture(road_tex, uvf).rgb, t_avg, 0.4);
		rcol *= mix(rf, rn, near_w);
		vec3 tn = mix(texture(road_nrm, uvf).rgb, texture(road_nrm, uvn * 1.1).rgb, near_w) * 2.0 - 1.0;
		nt = mix(nt, tn, road_w);
	}
	col = mix(col, rcol, road_w);

	// sulcos de roda na rua de Águas Claras (duas mãos) e trilha batida no meio
	vec2 sd = normalize(street_dir);
	vec2 rel = wpos.xz - street_center;
	float along = dot(rel, sd);
	if (abs(along) < street_len && sp.a > 0.5) {
		float across = dot(rel, vec2(-sd.y, sd.x)) + (n2(vec2(along * 0.01, 0.3)) - 0.5) * 1.6;
		float ruts2 = 0.0;
		for (int k = 0; k < 4; k++) {
			float c = (float(k) < 2.0 ? -1.0 : 1.0) * 2.4 + (mod(float(k), 2.0) < 1.0 ? -0.82 : 0.82);
			ruts2 = max(ruts2, smoothstep(0.24, 0.06, abs(across - c)));
		}
		float hoof = smoothstep(0.9, 0.2, abs(abs(across) - 2.4)) * smoothstep(0.55, 0.75, n2(wpos.xz * 1.7));
		float fade = smoothstep(street_len, street_len - 15.0, abs(along)) * smoothstep(0.4, 0.8, road);
		col *= 1.0 - (ruts2 * 0.2 + hoof * 0.08) * fade;
		col = mix(col, col * 1.08 + vec3(0.02), smoothstep(6.0, 4.0, abs(across)) * (1.0 - ruts2) * 0.25 * fade);
	}

	// umidade perto da água
	col = mix(col, wet_color, sp.b * 0.85);

	// variação macro para quebrar repetição
	col *= 0.92 + 0.16 * big;

	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.55, sp.b);
	SPECULAR = 0.25;
	if (tex_on > 0.5) {
		// relevo das fotos em espaço de mundo: chão por cima, rocha triplanar
		vec3 wn = gd_top_normal(nt, wnorm, 1.1 * (0.55 + 0.45 * near_w) * (1.0 - sp.b * 0.5));
		if (rockw > 0.01) {
			vec3 rn = gd_tri_normal(rock_nrm, wpos / 5.5, wnorm, 1.4);
			// relevo da foto em escala de montanha, para os paredões distantes
			vec3 rnf = gd_tri_normal(rock_nrm, wpos / 90.0 + 0.61, wnorm, 1.2);
			rn = normalize(mix(rn, rnf, smoothstep(60.0, 300.0, dist)));
			wn = normalize(mix(wn, rn, rockw));
		}
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
		// o cascalho e as frestas ficam mais escuros perto (oclusão barata)
		AO = mix(1.0, clamp(0.55 + 0.45 * nt.z, 0.0, 1.0), near_w * 0.6);
		AO_LIGHT_AFFECT = 0.25;
	} else {
		float detail_fade = 1.0 - smoothstep(30.0, 140.0, dist);
		vec3 dn = texture(detail_normal, wpos.xz * 0.25).rgb;
		vec3 dn2 = texture(detail_normal, wpos.xz * 0.043).rgb;
		vec3 nm = mix(vec3(0.5, 0.5, 1.0), mix(dn2, dn, detail_fade), 0.6 + rockw * 0.4);
		NORMAL_MAP = nm;
		NORMAL_MAP_DEPTH = 1.0 + rockw * 1.5;
	}
}
