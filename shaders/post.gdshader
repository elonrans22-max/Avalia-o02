shader_type canvas_item;
// Pós-processamento cinematográfico: tom quente, vinheta, granulação de filme
// e o filtro sépia/avermelhado do modo Foco.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float focus_amount = 0.0;
uniform float damage = 0.0;
uniform float grain = 0.035;
uniform float vignette = 0.25;
uniform float warmth = 0.06;
uniform float time = 0.0;
uniform float fade = 0.0;

float rand(vec2 co) { return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	// leve aberração cromática nas bordas no foco
	vec2 off = (uv - 0.5) * 0.004 * focus_amount;
	vec3 col;
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;
	// tom quente de faroeste
	col *= vec3(1.0 + warmth, 1.0 + warmth * 0.3, 1.0 - warmth);
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 sepia = vec3(lum * 1.15, lum * 0.92, lum * 0.66);
	col = mix(col, sepia, focus_amount * 0.75);
	col = mix(col, col * vec3(1.2, 0.8, 0.7), focus_amount * 0.3);
	float d = distance(uv, vec2(0.5));
	float vig = smoothstep(0.85, 0.25, d * (1.0 + vignette));
	col *= mix(1.0, vig, 0.85);
	col = mix(col, vec3(0.6, 0.02, 0.0), damage * smoothstep(0.25, 0.75, d) * 0.8);
	col += (rand(uv * 813.0 + time) - 0.5) * grain;
	col = mix(col, vec3(0.0), fade);
	COLOR = vec4(col, 1.0);
}
