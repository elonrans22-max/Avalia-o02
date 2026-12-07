shader_type spatial;
render_mode cull_disabled;
// Vitral: células coloridas separadas por chumbo escuro. A luz do dia
// atravessa o vidro (emissão controlada por "light"), à noite fica escuro.
uniform float light = 1.0;
uniform float cells = 7.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 uv = UV * vec2(cells * 0.5, cells);
	// grade em losango
	vec2 r = vec2(uv.x + uv.y, uv.x - uv.y);
	vec2 id = floor(r);
	vec2 f = fract(r);
	float lead = step(0.92, max(f.x, f.y)) + step(max(1.0 - f.x, 1.0 - f.y), 0.08);
	float h = hash(id);
	vec3 col = h < 0.25 ? vec3(0.75, 0.1, 0.1) : (h < 0.5 ? vec3(0.1, 0.22, 0.7) : (h < 0.75 ? vec3(0.85, 0.65, 0.12) : vec3(0.15, 0.5, 0.2)));
	col *= 0.85 + 0.3 * hash(id + 3.1);
	col = mix(col, vec3(0.04), clamp(lead, 0.0, 1.0));
	ALBEDO = col * 0.25;
	ROUGHNESS = 0.2;
	EMISSION = col * (1.0 - clamp(lead, 0.0, 1.0)) * light * 2.2;
}
