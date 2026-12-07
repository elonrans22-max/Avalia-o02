shader_type spatial;
render_mode diffuse_burley;
// Madeira de tábuas envelhecidas, procedural e sem UV (coordenadas de mundo).
// plank_axis: 0 = tábuas horizontais (paredes), 1 = verticais, 2 = assoalho

uniform vec3 base_color : source_color = vec3(0.45, 0.32, 0.22);
uniform vec3 alt_color : source_color = vec3(0.55, 0.47, 0.38);
uniform float plank_width = 0.22;
uniform int plank_axis = 0;
uniform float paint_amount = 0.0;
uniform vec3 paint_color : source_color = vec3(0.6, 0.2, 0.15);
uniform bool local_space = false;   // objetos que se movem (carroça)
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = local_space ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = local_space ? NORMAL : normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	vec3 an = abs(wnorm);
	// coordenada ao longo da tábua (u) e através (v)
	float u; float v;
	if (an.y > 0.7) { u = wpos.x; v = wpos.z; }
	else if (an.x > an.z) { u = wpos.z; v = wpos.y; }
	else { u = wpos.x; v = wpos.y; }
	if (plank_axis == 1) { float t = u; u = v; v = t; }
	float pv = v / plank_width;
	float id = floor(pv);
	float f = fract(pv);
	float seam = smoothstep(0.0, 0.06, f) * smoothstep(1.0, 0.94, f);
	// juntas de topo
	float seg = floor((u + hash(id) * 3.0) / 2.4);
	float endseam = smoothstep(0.0, 0.015, fract((u + hash(id) * 3.0) / 2.4)) ;
	float rnd = hash(id * 7.13 + seg * 1.7);
	vec3 col = mix(base_color, alt_color, rnd);
	float grain = texture(noise_tex, vec2(u * 0.08, v * 2.2 + id * 0.37)).r;
	col *= 0.75 + 0.45 * grain;
	// tinta descascando
	float peel = smoothstep(0.7, 0.78, texture(noise_tex, vec2(u * 0.35, v * 0.8) + vec2(id * 0.13, 0.0)).r);
	vec3 painted = paint_color * (0.82 + 0.25 * grain) * (0.92 + 0.12 * rnd);
	col = mix(col, painted, paint_amount * (1.0 - peel));
	col *= mix(0.35, 1.0, seam * endseam);
	ALBEDO = col;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	NORMAL_MAP = normalize(vec3(0.5 + (grain - 0.5) * 0.3, 0.5 + (1.0 - seam) * 0.35, 1.0));
}
