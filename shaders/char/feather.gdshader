shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
#include "res://shaders/char/common.gdshaderinc"
// Penas do urubu. A malha vem de Loft (UV em metros).
// COLOR: r = rêmiges (penas de voo: por baixo são prateadas), g = coberteiras
// com borda castanha (escamado), b = pele nua (cabeça e pescoço vermelhos,
// enrugados), a = barra de penas compridas (fios do leque, das pontas).
// A face de baixo da asa (normal -y no espaço da malha) é a parte clara:
// as asas têm as duas faces na malha (Loft.leaf), uma para cima e outra para baixo.

uniform vec3 dark : source_color = vec3(0.075, 0.06, 0.055);
uniform vec3 fringe : source_color = vec3(0.3, 0.21, 0.13);
uniform vec3 silver : source_color = vec3(0.72, 0.71, 0.68);
uniform vec3 skin : source_color = vec3(0.62, 0.15, 0.11);
uniform float juvenile = 0.0;
uniform float seed = 0.0;

varying float topside;
varying vec3 lpos;

void vertex() {
	topside = NORMAL.y;
	lpos = VERTEX;
}

void fragment() {
	vec2 uv = UV;
	float flight = clamp(COLOR.r, 0.0, 1.0);
	float cov = clamp(COLOR.g, 0.0, 1.0);
	float bare = clamp(COLOR.b, 0.0, 1.0);
	float n = ch_fbm(uv * 3.0 + seed);
	// escamas: fileiras de pontas de pena em meia-lua (coberteiras e corpo)
	vec2 g = uv * vec2(26.0, 20.0);
	g.x += floor(g.y) * 0.5;
	vec2 f = fract(g) - vec2(0.5, 0.0);
	float tip = length(f * vec2(1.0, 1.6));
	float scal = smoothstep(0.62, 0.48, tip) - smoothstep(0.48, 0.3, tip);
	// rêmiges: penas compridas lado a lado, com a raque (haste) mais clara
	float fx = fract(uv.x * 9.0 + seed);
	float vane = smoothstep(0.0, 0.08, fx) * smoothstep(1.0, 0.9, fx);
	float shaft = smoothstep(0.06, 0.0, abs(fx - 0.5));
	bool under = topside < 0.0;
	vec3 c = dark * (0.85 + 0.3 * n);
	c = mix(c, fringe * (0.85 + 0.3 * n), scal * cov * 0.7);
	if (under) {
		// por baixo: coberteiras escuras, penas de voo prateadas (duas cores)
		c = mix(c, silver * (0.82 + 0.25 * n) * (0.88 + 0.12 * vane), flight);
	} else {
		c = mix(c, c * (0.82 + 0.2 * vane) + shaft * 0.05, flight);
	}
	// pele nua da cabeça: vermelha com rugas e verrugas (cinza no jovem)
	vec3 sk = mix(skin, vec3(0.2, 0.18, 0.17), juvenile);
	float wr = ch_noise(lpos.xy * 260.0 + lpos.z * 140.0);
	float warts = smoothstep(0.7, 0.85, ch_noise(lpos.xz * 420.0 + 3.0));
	sk *= 0.82 + 0.25 * wr + 0.15 * warts;
	c = mix(c, sk, bare);
	ALBEDO = c;
	ROUGHNESS = mix(mix(0.62, 0.48, flight), 0.45, bare);
	SPECULAR = 0.4;
	float h = scal * cov * 0.0012 + vane * flight * 0.0008 + bare * (wr * 0.0015 + warts * 0.001) + n * 0.0006;
	NORMAL = ch_bump(NORMAL, VERTEX, h);
	// brilho levemente iridescente das penas novas
	// as penas de voo deixam passar a luz (contra o sol ficam claras)
	BACKLIGHT = vec3(0.45, 0.42, 0.38) * flight;
	RIM = 0.25 * (1.0 - bare);
	RIM_TINT = 0.4;
}
