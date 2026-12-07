shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/char/common.gdshaderinc"
// Materiais das armas, procedurais no espaço do objeto (sem texturas):
//  0 aço oxidado a quente (azulado), com desgaste nas quinas e riscos finos
//  1 aço cementado (manchas azuis, palha e violeta)
//  2 latão (com gravura opcional e pátina nos cantos)
//  3 nogueira envernizada (veios ao longo de grain_axis e poros)
//  4 chumbo (ponta das balas)
//  5 nogueira com quadriculado (cabo)
//  6 latão deflagrado (estojo usado, mais escuro e fosco)
//  7 aço escuro (estrias do tambor, alma do cano)

uniform int kind = 0;
uniform vec3 grain_axis = vec3(0.0, 0.0, 1.0);
uniform float wear = 0.5;
uniform float engraving = 0.0;
uniform float grime = 0.3;

varying vec3 op;
varying vec3 on;

float h3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float n3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm3(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * n3(p);
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return s;
}

void vertex() {
	op = VERTEX;
	on = NORMAL;
}

void fragment() {
	vec3 c = vec3(0.1);
	float rough = 0.3;
	float metal = 1.0;
	float h = 0.0;
	float cc = 0.0;
	// desgaste: manchas grandes mais finas onde a mão e o coldre esfregam
	float wear_n = fbm3(op * 90.0);
	float worn = smoothstep(1.0 - wear * 0.55, 1.05 - wear * 0.45, wear_n + 0.15 * n3(op * 900.0));
	// riscos finos alongados
	float scratch = smoothstep(0.82, 0.95, n3(vec3(op.x * 1600.0, op.y * 1600.0, op.z * 40.0)));
	if (kind == 0 || kind == 7) {
		vec3 blued = vec3(0.035, 0.045, 0.065) * (0.85 + 0.3 * n3(op * 300.0));
		vec3 bare = vec3(0.36, 0.36, 0.38);
		c = mix(blued, bare, worn * 0.85);
		c = mix(c, bare * 0.8, scratch * 0.35);
		rough = mix(0.24, 0.38, worn) + scratch * 0.1;
		if (kind == 7) {
			c *= 0.35;
			rough = 0.5;
		}
		h = scratch * 0.3 - worn * 0.2;
	} else if (kind == 1) {
		float m1 = fbm3(op * 150.0);
		float m2 = fbm3(op * 300.0 + vec3(4.0));
		vec3 c1 = vec3(0.1, 0.12, 0.2);
		vec3 c2 = vec3(0.42, 0.36, 0.24);
		vec3 c3 = vec3(0.22, 0.13, 0.22);
		vec3 c4 = vec3(0.3, 0.31, 0.32);
		c = mix(c1, c2, smoothstep(0.5, 0.78, m1) * 0.85);
		c = mix(c, c3, smoothstep(0.55, 0.75, m2) * 0.7);
		c = mix(c, c4, smoothstep(0.6, 0.8, m1 * m2 * 2.0) * 0.6);
		c = mix(c, vec3(0.42), worn * 0.35);
		rough = 0.22 + 0.1 * m2;
	} else if (kind == 2 || kind == 6) {
		vec3 brass = vec3(0.8, 0.6, 0.3);
		float pat = fbm3(op * 120.0);
		c = mix(brass, brass * vec3(0.55, 0.5, 0.4), smoothstep(0.45, 0.8, pat) * (1.0 - worn) * 0.7);
		rough = 0.28 + 0.15 * pat;
		if (engraving > 0.0) {
			// arabescos: ondas curvas entrelaçadas
			vec2 q = op.zy * 260.0;
			float w1 = sin(q.x + 2.6 * sin(q.y * 0.55 + 1.7 * sin(q.x * 0.31)));
			float w2 = sin(q.y * 1.3 + 2.0 * sin(q.x * 0.7 + 0.8));
			float lines = (1.0 - smoothstep(0.0, 0.22, abs(w1))) * smoothstep(-0.3, 0.6, w2);
			lines *= engraving * smoothstep(0.004, 0.012, abs(op.x) - 0.002);
			c = mix(c, c * 0.35, lines);
			h -= lines * 0.6;
		}
		if (kind == 6) {
			c *= vec3(0.6, 0.5, 0.4);
			rough = 0.55;
		}
	} else if (kind == 3 || kind == 5) {
		metal = 0.0;
		vec3 ax = normalize(grain_axis);
		float t = dot(op, ax);
		vec3 rad = op - ax * t;
		float warp = fbm3(op * vec3(25.0) + ax * 3.0) * 6.0;
		float rings = sin(length(rad.xy + rad.z) * 420.0 + warp + t * 30.0);
		float figure = fbm3(vec3(t * 18.0, rad.x * 120.0, rad.y * 120.0));
		vec3 dark = vec3(0.11, 0.05, 0.022);
		vec3 light = vec3(0.27, 0.13, 0.055);
		c = mix(dark, light, smoothstep(-0.6, 0.9, rings) * 0.6 + figure * 0.5);
		float pores = smoothstep(0.75, 0.9, n3(vec3(t * 60.0, rad.x * 2500.0, rad.y * 2500.0)));
		c *= 1.0 - pores * 0.35;
		c = mix(c, c * 1.35 + vec3(0.03), worn * 0.4);
		rough = 0.32 + pores * 0.2 + worn * 0.15;
		cc = 0.55 * (1.0 - worn * 0.6);
		h = pores * 0.15;
		if (kind == 5) {
			// quadriculado em losangos nas talas do cabo
			float a = abs(fract((op.y + op.z) * 360.0) - 0.5);
			float b = abs(fract((op.y - op.z) * 360.0) - 0.5);
			float g = 1.0 - smoothstep(0.0, 0.14, min(a, b));
			float panel = smoothstep(0.0075, 0.0105, abs(op.x)) * smoothstep(0.004, 0.0, abs(op.y + 0.03) - 0.03);
			c = mix(c, c * 0.45, g * panel);
			h -= g * panel * 0.8;
			rough = mix(rough, 0.6, panel * 0.5);
			cc *= 1.0 - panel * 0.6;
		}
	} else if (kind == 4) {
		c = vec3(0.42, 0.42, 0.44) * (0.85 + 0.3 * n3(op * 800.0));
		rough = 0.55;
		metal = 0.4;
	}
	// sujeira acumulada nos cantos (pouca luz no ponto de vista)
	c = mix(c, c * 0.6 + vec3(0.03, 0.025, 0.02), grime * smoothstep(0.5, 0.8, fbm3(op * 60.0 + vec3(7.0))) * (1.0 - worn));
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	CLEARCOAT = cc;
	CLEARCOAT_ROUGHNESS = 0.25;
	NORMAL = ch_bump(NORMAL, VERTEX, h * 0.00012);
}
