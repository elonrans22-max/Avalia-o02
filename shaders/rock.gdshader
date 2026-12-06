shader_type spatial;
render_mode diffuse_burley;
// Rocha de arenito com estratos horizontais (mesas, pedras e penhascos). Triplanar em espaço de mundo.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 color_a : source_color = vec3(0.66, 0.33, 0.19);
uniform vec3 color_b : source_color = vec3(0.82, 0.55, 0.36);
uniform vec3 color_c : source_color = vec3(0.45, 0.24, 0.15);
uniform float band_scale = 0.55;
uniform vec3 top_color : source_color = vec3(0.70, 0.55, 0.38);

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 triplanar_n(vec3 p, vec3 n) {
	vec3 b = pow(abs(n), vec3(4.0));
	b /= (b.x + b.y + b.z);
	vec3 x = texture(detail_normal, p.zy).rgb;
	vec3 y = texture(detail_normal, p.xz).rgb;
	vec3 z = texture(detail_normal, p.xy).rgb;
	return x * b.x + y * b.y + z * b.z;
}

void fragment() {
	float wob = texture(noise_tex, wpos.xz * 0.01).r;
	float h = wpos.y * band_scale + wob * 4.0;
	float b1 = sin(h) * 0.5 + 0.5;
	float b2 = sin(h * 3.7 + 1.3) * 0.5 + 0.5;
	float b3 = smoothstep(0.85, 0.95, sin(h * 0.37 + 2.0) * 0.5 + 0.5);
	vec3 col = mix(color_a, color_b, b1 * 0.75 + b2 * 0.25);
	col = mix(col, color_c, b3 * 0.7);
	float grain = texture(noise_tex, vec2(wpos.x + wpos.z, wpos.y * 3.0) * 0.12).r;
	col *= 0.78 + 0.35 * grain;
	// manchas escuras de escorrimento (desert varnish)
	float streak = texture(noise_tex, vec2((wpos.x + wpos.z) * 0.15, wpos.y * 0.01)).r;
	col *= 1.0 - smoothstep(0.6, 0.85, streak) * 0.35;
	// topo plano mais claro / poeirento
	col = mix(col, top_color, smoothstep(0.75, 0.95, wnorm.y) * 0.7);
	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	NORMAL_MAP = triplanar_n(wpos * 0.35, wnorm);
	NORMAL_MAP_DEPTH = 2.2;
}
