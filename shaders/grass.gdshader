shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Tufos de capim em cartões (capim alto do vale), com fios finos recortados e vento.

uniform vec3 color_base : source_color = vec3(0.38, 0.32, 0.17);
uniform vec3 color_tip : source_color = vec3(0.86, 0.76, 0.48);
uniform float wind_strength = 0.25;
uniform float wind_time = 0.0;
uniform float blades = 26.0;

varying float vy;

void vertex() {
	vy = 1.0 - UV.y;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(wind_time * 1.7 + wp.x * 0.35 + wp.z * 0.2) + 0.4 * sin(wind_time * 3.3 + wp.z * 0.8);
	VERTEX.x += sway * wind_strength * vy * vy;
	VERTEX.z += sway * wind_strength * 0.4 * vy * vy;
}

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	float x = UV.x * blades;
	float id = floor(x);
	float fx = fract(x) - 0.5;
	float h = 0.55 + hash(id) * 0.45;
	// fios finos que se curvam para um lado
	float lean = (hash(id + 3.1) - 0.5) * 1.6 * vy * vy;
	float width = 0.2 * (1.0 - vy / h) + 0.02;
	float blade = step(abs(fx - lean), width) * step(vy, h);
	if (blade < 0.5) { discard; }
	vec3 col = mix(color_base, color_tip, clamp(vy / h, 0.0, 1.0));
	col *= 0.8 + hash(id * 1.7) * 0.4;
	ALBEDO = col;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	BACKLIGHT = vec3(0.35, 0.3, 0.15);
}
