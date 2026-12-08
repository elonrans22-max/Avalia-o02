shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/char/common.gdshaderinc"
// COLOR: r vermelhidão, g região da barba, b lábios, a = 1 - sobrancelha

uniform vec3 skin_color : source_color = vec3(0.78, 0.58, 0.44);
uniform vec3 hair_color : source_color = vec3(0.2, 0.14, 0.09);
uniform float stubble = 0.0;
uniform float brows = 1.0;
uniform float sss = 0.35;
uniform float age = 0.0;
uniform float dirt = 0.25;
// cicatriz: xy posição no rosto, z ângulo, w força (0 = sem)
uniform vec4 scar = vec4(0.0);
// testa franzida de quem vive bravo (marcas entre as sobrancelhas)
uniform float frown_lines = 0.3;
// abertura da boca (por personagem): recorta a pele entre os lábios
instance uniform float mouth_open = 0.0;

// CUSTOM0: posição do vértice no rosto (xyz) e w = 1 na cabeça
varying vec4 hq;

void vertex() {
	hq = CUSTOM0;
}

float crease(float d, float w) {
	return exp(-d * d / (w * w));
}

float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

void fragment() {
	// UV2: x = peso da mandíbula, y = região da abertura da boca
	if (mouth_open > 0.003 && UV2.y > 0.5 && UV2.x > 0.1 && UV2.x < 0.9) {
		discard;
	}
	vec2 uv = UV;
	float n_low = ch_fbm(uv * 14.0);
	float pores = ch_noise(uv * 520.0) * ch_fade(uv, 520.0);
	float fine = ch_noise(uv * 1500.0) * ch_fade(uv, 1500.0);
	vec3 base = skin_color * (0.9 + 0.16 * n_low);
	// manchas de sol e vermelhidão
	base = mix(base, base * vec3(1.1, 0.8, 0.75), COLOR.r * 0.5);
	base *= 1.0 - 0.06 * smoothstep(0.55, 0.8, ch_noise(uv * 90.0)) * (0.4 + age);
	// lábios
	base = mix(base, skin_color * vec3(0.8, 0.52, 0.5), COLOR.b * 0.7);
	// barba por fazer
	float stub = COLOR.g * stubble * smoothstep(0.42, 0.7, ch_noise(uv * 1100.0) * 0.6 + ch_noise(uv * 260.0) * 0.5);
	// sombra azulada dos pelos sob a pele e os pelos curtos por cima
	base = mix(base, base * vec3(0.72, 0.74, 0.8), clamp(COLOR.g * stubble * 0.55, 0.0, 0.5));
	base = mix(base, hair_color * 0.45, clamp(stub * 0.8, 0.0, 1.0));
	// sobrancelhas: fios curtos
	float brow = (1.0 - COLOR.a) * brows;
	float strands = ch_noise(vec2(uv.x * 900.0, uv.y * 120.0));
	base = mix(base, hair_color * 0.75, clamp(brow * (0.55 + 0.6 * strands), 0.0, 1.0));
	// variação de tom: sardas e pintas, vasinhos e sombra de veias finas
	float freck = ch_spots(uv * 160.0, 0.18) * (0.35 + 0.65 * smoothstep(0.4, 0.7, n_low));
	base = mix(base, base * vec3(0.78, 0.62, 0.52), freck * 0.35);
	float mottle = ch_fbm(uv * 45.0 + 4.0);
	base *= vec3(1.0 + 0.04 * (mottle - 0.5), 1.0 - 0.03 * (mottle - 0.5), 1.0 - 0.05 * (mottle - 0.5));
	// poeira do caminho
	base = mix(base, base * vec3(0.92, 0.85, 0.75), dirt * smoothstep(0.45, 0.8, ch_fbm(uv * 30.0)));
	// ---- rugas (pela posição no rosto): testa, pés de galinha, bigode
	// chinês, bolsas sob os olhos e marcas entre as sobrancelhas
	vec3 q = hq.xyz;
	float head = step(0.5, hq.w);
	float ax = abs(q.x);
	float front = smoothstep(-0.04, -0.065, q.z) * head;
	float side = smoothstep(-0.02, -0.045, q.z) * head;
	float wr = 0.0;
	float jit = ch_noise(q.xy * 700.0) - 0.5;
	// testa: linhas horizontais onduladas
	float fh = front * smoothstep(0.03, 0.042, q.y) * (1.0 - smoothstep(0.066, 0.082, q.y)) * (1.0 - smoothstep(0.03, 0.052, ax));
	float wav = q.y + 0.0012 * sin(q.x * 160.0) + 0.0009 * jit;
	wr += fh * pow(0.5 + 0.5 * cos(wav * 6.2832 / 0.0085), 6.0) * smoothstep(0.15, 0.7, age);
	// pés de galinha no canto de fora dos olhos
	vec2 cf = vec2(ax - 0.045, q.y - 0.005);
	float cr = length(cf);
	float fan = pow(0.5 + 0.5 * cos(atan(cf.y, cf.x) * 13.0 + jit * 1.5), 5.0);
	// só o leque que sai para fora do olho, mais forte perto do canto
	fan *= smoothstep(0.003, 0.006, cr) * (1.0 - smoothstep(0.009, 0.017, cr)) * smoothstep(0.2, 0.7, cf.x / max(cr, 1e-4));
	wr += fan * side * smoothstep(0.3, 0.9, age) * 0.45;
	// bigode chinês: do nariz ao canto da boca
	float nd = seg_dist(vec2(ax, q.y), vec2(0.017, -0.027), vec2(0.031, -0.063));
	wr += crease(nd + 0.0004 * jit, 0.0016) * front * smoothstep(0.1, 0.65, age) * 0.9;
	// bolsas sob os olhos
	float ud = abs(length(vec2(ax - 0.031, (q.y + 0.001) * 1.25)) - 0.0145);
	wr += crease(ud, 0.0011) * (1.0 - smoothstep(-0.006, -0.002, q.y)) * (1.0 - smoothstep(0.006, 0.012, abs(ax - 0.031))) * front * smoothstep(0.4, 0.95, age) * 0.4;
	// marcas entre as sobrancelhas
	float gb = crease(ax - 0.0055, 0.0008) * smoothstep(0.016, 0.021, q.y) * (1.0 - smoothstep(0.027, 0.034, q.y));
	wr += gb * front * clamp(frown_lines * 0.4 + age * 0.4, 0.0, 0.7);
	// pescoço e queixo com a pele mais frouxa
	wr += head * smoothstep(-0.1, -0.13, q.y) * pow(0.5 + 0.5 * cos((q.y + 0.0015 * sin(q.x * 90.0)) * 6.2832 / 0.012), 8.0) * smoothstep(0.5, 1.0, age) * 0.5;
	base *= 1.0 - 0.3 * clamp(wr, 0.0, 1.0);
	// ---- cicatriz: risco claro e levantado, de bordas irregulares
	float sc_m = 0.0;
	if (scar.w > 0.0) {
		vec2 sp = vec2(q.x, q.y) - scar.xy;
		float ca = cos(scar.z);
		float sa = sin(scar.z);
		sp = vec2(ca * sp.x + sa * sp.y, -sa * sp.x + ca * sp.y);
		float sd = seg_dist(sp, vec2(-0.014, 0.0), vec2(0.014, 0.0));
		sc_m = crease(sd + 0.0005 * (ch_noise(sp * 1800.0) - 0.5), 0.0013) * scar.w * side;
		// pontos da costura antiga
		float st = crease(abs(sp.y), 0.0028) * pow(0.5 + 0.5 * cos(sp.x * 6.2832 / 0.0055), 18.0) * step(abs(sp.x), 0.013);
		sc_m = max(sc_m, st * 0.5 * scar.w * side);
		base = mix(base, skin_color * vec3(1.15, 0.84, 0.8), sc_m * 0.9);
	}
	ALBEDO = base;
	// pele oleosa no nariz e nas maçãs; suor em manchas que brilham
	float sweat = smoothstep(0.62, 0.8, ch_fbm(uv * 22.0 + 8.0)) * 0.12;
	float oil = COLOR.r * 0.25 + sweat;
	ROUGHNESS = clamp(0.58 - oil - 0.1 * COLOR.b + 0.15 * pores + brow * 0.25, 0.25, 0.95);
	SPECULAR = 0.42;
	ROUGHNESS = clamp(ROUGHNESS - sc_m * 0.25 + wr * 0.08 + age * 0.06, 0.2, 0.95);
	NORMAL = ch_bump(NORMAL, VERTEX, (pores * 0.00012 + fine * 0.00004 - n_low * 0.0003 * age - wr * 0.00045 + sc_m * 0.00025));
	SSS_STRENGTH = sss;
	BACKLIGHT = vec3(0.55, 0.18, 0.1) * 0.25;
}
