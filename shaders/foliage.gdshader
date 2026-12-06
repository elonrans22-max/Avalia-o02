shader_type spatial;
render_mode diffuse_burley;
// Folhagem/arbustos com variação de cor e balanço ao vento.
uniform vec3 color_a : source_color = vec3(0.42, 0.45, 0.30);
uniform vec3 color_b : source_color = vec3(0.60, 0.58, 0.42);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float wind_time = 0.0;
uniform float sway = 0.05;
varying vec3 wpos;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = sin(wind_time * 1.3 + wp.x * 0.2 + wp.z * 0.3);
	VERTEX.x += s * sway * max(VERTEX.y, 0.0);
	wpos = wp;
}
void fragment() {
	float n = texture(noise_tex, wpos.xz * 0.6 + wpos.y * 0.3).r;
	vec3 col = mix(color_a, color_b, n);
	col *= 0.7 + 0.5 * texture(noise_tex, wpos.xy * 2.1).r;
	ALBEDO = col;
	ROUGHNESS = 0.9;
	BACKLIGHT = col * 0.3;
}
