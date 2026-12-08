shader_type spatial;
render_mode cull_back;

// Pele dos cactos (saguaro, barril e palma), toda procedural:
// - modo costela (COLOR.a = 1): UV.x = costela (crista nos inteiros),
//   UV.y = metros ao longo do eixo; COLOR.r = casca lenhosa da base,
//   COLOR.g = feltro da ponta, COLOR.b = largura da costela (×4 m)
// - modo raquete (COLOR.a = 0, palma): UV = metros no plano da raquete
// Aréolas (tufos de feltro) em fila nas cristas, com espinhos em estrela; de
// longe viram só um véu cinza-claro por cima do verde, como no cacto de verdade.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 skin_ridge : source_color = vec3(0.50, 0.58, 0.40);
uniform vec3 skin_valley : source_color = vec3(0.30, 0.39, 0.26);
uniform vec3 pad_color : source_color = vec3(0.40, 0.48, 0.30);
uniform vec3 wood_color : source_color = vec3(0.47, 0.42, 0.34);
uniform vec3 felt_color : source_color = vec3(0.80, 0.76, 0.66);
uniform vec3 spine_color : source_color = vec3(0.80, 0.76, 0.66);
uniform vec3 barrel_spine : source_color = vec3(0.80, 0.52, 0.30);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float n2(vec2 p) { return texture(noise_tex, p).r; }

void fragment() {
	float rib_mode = step(0.5, COLOR.a);
	// COLOR.a ~0,6 = cacto-barril: aréolas mais espaçadas e espinhos grandes
	float barrel = rib_mode * (1.0 - step(0.8, COLOR.a));
	float ks = mix(1.0, 1.9, barrel);
	vec2 uv = UV;
	// variação por planta (posição no mundo), sem sorteio
	float plant = fract(sin(dot(floor(wpos.xz * 0.25), vec2(12.9898, 78.233))) * 43758.5453);
	float dist = length(VERTEX);

	vec3 col;
	float ridge = 0.0;
	vec2 ap;          // metros até a aréola mais próxima
	float cell_id;
	if (rib_mode > 0.5) {
		float w = max(COLOR.b * 0.25, 0.02);
		float ru = fract(uv.x + 0.5) - 0.5;
		ridge = 1.0 - smoothstep(0.0, 0.42, abs(ru));
		col = mix(skin_valley, skin_ridge, pow(ridge, 0.8));
		// faixas de crescimento e manchas do sol
		col *= 0.93 + 0.1 * n2(vec2(uv.x * 0.07, uv.y * 0.18)) + 0.04 * sin(uv.y * 3.1 + plant * 6.0);
		col = mix(col, col * vec3(1.08, 1.05, 0.86), smoothstep(0.55, 0.8, n2(vec2(uv.x * 0.05 + plant, uv.y * 0.05))) * 0.5);
		float sp = 0.042 * ks;
		float row = floor(uv.y / sp + (mod(floor(uv.x + 0.5), 2.0)) * 0.5);
		ap = vec2(ru * w, (fract(uv.y / sp + mod(floor(uv.x + 0.5), 2.0) * 0.5) - 0.5) * sp);
		cell_id = row * 7.3 + floor(uv.x + 0.5) * 3.1;
		// base lenhosa (casca rachada, acinzentada) e coroa de feltro
		float wood = COLOR.r * smoothstep(0.25, 0.6, COLOR.r + (n2(vec2(uv.x * 0.11, uv.y * 0.4)) - 0.5) * 0.5);
		vec3 bark = wood_color * (0.75 + 0.4 * n2(vec2(uv.x * 0.6, uv.y * 3.0)));
		bark *= 1.0 - 0.3 * smoothstep(0.65, 0.8, n2(vec2(uv.x * 1.3, uv.y * 6.0)));
		col = mix(col, bark, wood);
		ridge *= 1.0 - wood;
		col = mix(col, felt_color * (0.85 + 0.2 * n2(uv * 0.9)), COLOR.g * 0.55 * smoothstep(0.3, 1.0, ridge + COLOR.g * 0.5));
	} else {
		col = pad_color * (0.88 + 0.18 * n2(uv * 0.6 + plant));
		// borda da raquete mais amarelada
		col = mix(col, col * vec3(1.12, 1.08, 0.75), 0.3 * smoothstep(0.08, 0.15, abs(uv.x)));
		vec2 g = uv / 0.045;
		g.x += mod(floor(g.y), 2.0) * 0.5;
		ap = (fract(g) - 0.5) * 0.045;
		cell_id = floor(g.x) * 3.7 + floor(g.y) * 9.1;
		ridge = 0.6;
	}

	// aréolas e espinhos (somem com a distância para não chuviscar)
	float pix = fwidth(uv.y) + fwidth(uv.x) * 0.05;
	float ar = 0.0055 * ks;
	float fade = 1.0 - smoothstep(ar * 0.7, ar * 2.4, pix);
	float d = length(ap);
	float areole = (1.0 - smoothstep(ar * 0.65, ar, d)) * (rib_mode > 0.5 ? smoothstep(0.4, 0.8, ridge) : 1.0);
	float ang = atan(ap.y, ap.x) + fract(sin(cell_id) * 437.5) * 6.28;
	// espinhos em estrela: N raios finos de largura fixa em metros (quando
	// ficam mais finos que um pixel, viram só um traço mais fraco)
	float N = rib_mode > 0.5 ? mix(9.0, 12.0, barrel) : 3.0;
	float sa = ang / 6.2832 * N;
	float perp = d * abs(fract(sa) - 0.5) * 6.2832 / N;
	float sw = rib_mode > 0.5 ? mix(0.0011, 0.0024, barrel) : 0.0009;
	float wpx = max(sw, pix);
	float slen = rib_mode > 0.5 ? (0.026 + 0.008 * COLOR.g) * ks * (0.75 + 0.5 * fract(sa * 0.37 + cell_id)) : 0.026;
	float spine = (1.0 - smoothstep(wpx * 0.5, wpx, perp)) * (sw / wpx) * (1.0 - smoothstep(slen * 0.8, slen, d)) * smoothstep(ar * 0.6, ar * 1.1, d);
	spine *= rib_mode > 0.5 ? smoothstep(0.3, 0.7, ridge) : 1.0;
	spine *= 1.0 - smoothstep(0.012, 0.03, pix);
	vec3 sc = mix(spine_color, barrel_spine, barrel) * (0.8 + 0.3 * fract(sin(cell_id * 1.7) * 91.3));
	col = mix(col, felt_color * 0.9, areole * fade);
	col = mix(col, sc, clamp(spine, 0.0, 1.0) * 0.9);
	// de longe: o véu de espinhos clareia e acinzenta o verde
	col = mix(col, spine_color * 0.75, (1.0 - fade) * (0.16 + 0.14 * barrel) * (rib_mode > 0.5 ? ridge : 0.6));

	ALBEDO = col;
	// cera nas cristas: brilho leve; vale e casca foscos
	ROUGHNESS = mix(0.78, 0.5, ridge) + spine * 0.2;
	SPECULAR = 0.35;
	// sombra de contato nos sulcos (o vale fica escuro mesmo sem sol direto)
	AO = mix(0.72, 1.0, rib_mode > 0.5 ? smoothstep(0.0, 0.6, ridge) : 0.95);
	AO_LIGHT_AFFECT = 0.35;
}
