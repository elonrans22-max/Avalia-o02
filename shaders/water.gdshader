shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec3 shallow : source_color = vec3(0.35, 0.42, 0.33);
uniform vec3 deep : source_color = vec3(0.08, 0.16, 0.15);
uniform float flow_time = 0.0;

varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 uv1 = wpos.xz * 0.05 + vec2(flow_time * 0.02, flow_time * 0.01);
	vec2 uv2 = wpos.xz * 0.11 - vec2(flow_time * 0.015, -flow_time * 0.02);
	vec3 n = normalize(mix(texture(normal_a, uv1).rgb, texture(normal_b, uv2).rgb, 0.5));
	float depth_raw = texture(depth_tex, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	vec4 world = INV_PROJECTION_MATRIX * ndc;
	float scene_depth = -world.z / world.w;
	float water_depth = clamp((scene_depth + VERTEX.z) * 0.35, 0.0, 1.0);
	vec3 refr = texture(screen_tex, SCREEN_UV + (n.xy - 0.5) * 0.03).rgb;
	vec3 col = mix(refr * shallow * 1.6, deep, water_depth);
	float foam = 1.0 - smoothstep(0.0, 0.08, water_depth);
	ALBEDO = col + foam * 0.25;
	ALPHA = clamp(0.55 + water_depth * 0.45, 0.0, 1.0);
	ROUGHNESS = 0.05;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 0.6;
}
