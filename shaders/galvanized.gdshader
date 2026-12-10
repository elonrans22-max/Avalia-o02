shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Chapa galvanizada envelhecida: cinza com "flores" de zinco, manchas de
// ferrugem escorrendo para baixo e poeira nas faces de cima.
uniform vec3 base_color : source_color = vec3(0.56, 0.57, 0.56);
uniform float rust = 0.35;
uniform float paint = 0.0;
uniform vec3 paint_color : source_color = vec3(0.55, 0.12, 0.08);

varying vec3 wp;
varying vec3 wn;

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

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float spangle = n3(wp * 60.0);
	vec3 c = base_color * (0.85 + 0.25 * spangle);
	if (paint > 0.0) {
		c = mix(c, paint_color * (0.85 + 0.2 * n3(wp * 9.0)), paint * smoothstep(0.25, 0.4, n3(wp * 4.0 + vec3(3.0)) + 0.3));
	}
	// escorridos: ruído esticado na vertical
	float streak = n3(vec3(wp.x * 14.0, wp.y * 1.6, wp.z * 14.0));
	float blot = n3(wp * 3.5 + vec3(7.0));
	float r = smoothstep(0.55, 0.85, streak * 0.6 + blot * 0.6) * rust;
	vec3 rc = mix(vec3(0.36, 0.17, 0.07), vec3(0.55, 0.3, 0.12), n3(wp * 40.0));
	c = mix(c, rc, r);
	float dust = smoothstep(0.4, 0.9, wn.y) * 0.5;
	c = mix(c, vec3(0.62, 0.5, 0.36), dust);
	ALBEDO = c;
	METALLIC = mix(0.75, 0.1, max(r, dust)) * (1.0 - paint * 0.7);
	ROUGHNESS = mix(0.38 + 0.15 * spangle, 0.85, max(r, dust));
}
