shader_type spatial;
render_mode cull_disabled, diffuse_burley, world_vertex_coords;
// Capim de fios de verdade (malha em MF.grass_blades_mesh): cada fio é uma
// tira fina e arqueada que afina até a ponta.
// UV.y: 1 no pé, 0 na ponta. UV.x: sorteio do fio. UV2.x: -1..1 de um lado
// ao outro da lâmina; UV2.y = 1 nas espiguetas.
// COLOR: r tom do fio, g fase do vento, b haste com semente, a comprimento (m).
//
// Vento: rajadas que correm pelo campo na direção do vento, mais o tremido
// de cada fio. Pisoteio: quem passa (gado, cavalo, gente) entorta o capim
// para fora e para baixo, e ele volta quando a pata sai.

uniform vec3 color_base : source_color = vec3(0.42, 0.36, 0.22);
uniform vec3 color_mid : source_color = vec3(0.74, 0.64, 0.42);
uniform vec3 color_tip : source_color = vec3(0.9, 0.83, 0.62);
uniform vec3 color_alt : source_color = vec3(0.5, 0.52, 0.4);   // fios verde-acinzentados (ainda vivos)
uniform vec3 color_dead : source_color = vec3(0.47, 0.44, 0.39); // fios mortos acinzentados
uniform vec3 seed_color : source_color = vec3(0.6, 0.47, 0.38);
uniform float alt_amount = 0.22;
uniform float dead_amount = 0.2;
uniform float gloss = 0.0;
uniform float translucency = 0.5;
uniform float wind_strength = 0.25;
uniform float wind_time = 0.0;
uniform vec3 wind_dir = vec3(1.0, 0.0, 0.35);
uniform vec4 pushers[12];   // xyz: posição no chão, w: raio (m)
uniform int push_count = 0;

varying float vy;
varying float tone;
varying float seed;
varying float across;

void vertex() {
	vy = 1.0 - UV.y;
	tone = COLOR.r;
	seed = max(COLOR.b * smoothstep(0.55, 0.7, vy), UV2.y);
	across = UV2.x;
	float len = COLOR.a * length(MODEL_MATRIX[1].xyz);
	float bend = vy * vy;
	vec3 wd = normalize(vec3(wind_dir.x, 0.0, wind_dir.z) + vec3(1e-4, 0.0, 0.0));
	vec3 wp = VERTEX;
	// rajada que corre pelo campo + tremido de cada fio
	float travel = dot(wp.xz, wd.xz) * 0.17 - wind_time * 1.7;
	float gust = 0.5 + 0.5 * sin(travel) * sin(travel * 0.41 + 1.3);
	float flutter = sin(wind_time * (5.0 + 4.0 * COLOR.g) + COLOR.g * 40.0 + wp.x * 0.9 + wp.z * 0.6);
	float sway = (gust * 0.9 + 0.25 + flutter * 0.18) * wind_strength * (0.7 + 0.6 * COLOR.g);
	vec3 disp = wd * sway * len * bend * 1.5;
	disp += vec3(-wd.z, 0.0, wd.x) * flutter * wind_strength * len * bend * 0.35;
	disp.y -= abs(sway) * len * bend * 0.45;
	// pisoteio
	for (int i = 0; i < 12; i++) {
		if (i >= push_count) {
			break;
		}
		vec4 pu = pushers[i];
		vec2 d = wp.xz - pu.xz;
		float dl = length(d);
		float f = (1.0 - smoothstep(pu.w * 0.35, pu.w, dl)) * step(abs(wp.y - pu.y), 1.5);
		vec2 dirp = dl > 0.001 ? d / dl : vec2(1.0, 0.0);
		disp.xz += dirp * f * len * (0.25 + bend) * 0.8;
		disp.y -= f * len * vy * 0.65;
	}
	VERTEX += disp;
}

void fragment() {
	float h = clamp(vy, 0.0, 1.0);
	vec3 c = mix(color_base, color_mid, smoothstep(0.0, 0.45, h));
	c = mix(c, color_tip, smoothstep(0.45, 1.0, h));
	// fios de outro tom: uns verde-acinzentados, outros mortos e cinzentos,
	// e cada fio um pouco mais claro ou escuro
	float r = tone;
	float alt = step(1.0 - alt_amount, fract(r * 7.13));
	c = mix(c, color_alt * mix(0.85, 1.15, h), alt * (1.0 - smoothstep(0.55, 1.0, h) * 0.7));
	float dead = step(1.0 - dead_amount, fract(r * 3.71)) + step(0.995, r);
	c = mix(c, color_dead * (0.8 + 0.35 * h), clamp(dead, 0.0, 1.0));
	c *= 0.8 + 0.4 * fract(r * 13.7);
	// nervura do meio e bordas mais claras; ponta seca e esbranquiçada
	float mid = 1.0 - smoothstep(0.0, 0.4, abs(across));
	c *= 0.92 + 0.14 * mid;
	c = mix(c, color_tip * 1.08, smoothstep(0.85, 1.0, h) * 0.5);
	// espigas
	c = mix(c, seed_color * (0.8 + 0.4 * fract(r * 5.3)), seed);
	// pé da touceira na sombra dos outros fios
	float ao = mix(0.55, 1.0, smoothstep(0.0, 0.4, h));
	ALBEDO = c * ao;
	ROUGHNESS = mix(0.86, 0.5, gloss) + 0.08 * seed;
	SPECULAR = mix(0.18, 0.42, gloss);
	BACKLIGHT = c * translucency;
}
