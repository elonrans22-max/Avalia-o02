shader_type canvas_item;
// Radar circular do HUD: recorte redondo do mapa do vale, girado para a
// direção da câmera, em tom de papel envelhecido.

uniform sampler2D map_tex : filter_linear, repeat_disable;
uniform vec2 center_uv = vec2(0.5);
uniform float radius_uv = 0.09;
uniform float heading = 0.0;
uniform float night = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float edge = 1.0 - smoothstep(0.975, 1.0, r);
	float ch = cos(heading);
	float sh = sin(heading);
	vec2 q = vec2(p.x * ch - p.y * sh, p.y * ch + p.x * sh);
	vec2 uv = center_uv + q * radius_uv;
	vec3 c = texture(map_tex, uv).rgb;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		c = vec3(0.62, 0.52, 0.4);
	}
	// papel: sépia com um pouco da cor original (água, estradas, trilhos)
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	vec3 paper = mix(vec3(0.33, 0.25, 0.17), vec3(0.94, 0.86, 0.69), clamp(l * 1.2, 0.0, 1.0));
	c = mix(c, paper, 0.6);
	// fibras do papel
	float grain = fract(sin(dot(floor(UV * 180.0), vec2(12.9898, 78.233))) * 43758.5453);
	c *= 0.96 + 0.06 * grain;
	// borda escurecida e um pouco mais escuro à noite
	c *= 1.0 - 0.38 * smoothstep(0.5, 1.0, r);
	c *= 1.0 - 0.25 * night;
	COLOR = vec4(c, 0.93 * edge);
}
