shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Boca por dentro: escuro, com a língua avermelhada embaixo (COLOR.r).

void fragment() {
	vec3 c = mix(vec3(0.04, 0.01, 0.01), vec3(0.2, 0.055, 0.05), COLOR.r);
	ALBEDO = c;
	ROUGHNESS = 0.4;
	SPECULAR = 0.3;
}
