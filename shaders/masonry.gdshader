shader_type spatial;
render_mode diffuse_burley;
// Alvenaria de pedra (fundações, chaminés, degraus, poços, praça, cadeia).
// Foto de pedra de arenito irregular com rejunte largo "Bricks 084" (ambientCG,
// CC0): cor, relevo (normal OpenGL), rugosidade e oclusão. A foto é 2:1
// (mais larga que alta), então a largura dela cobre 2x tile_m.
// Projeção nos três eixos no espaço da própria peça, então as fiadas ficam
// alinhadas com as quinas da caixa e não dependem das UVs da malha.

uniform sampler2D color_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);   // multiplica a cor da foto
uniform float tile_m = 1.6;                     // altura da foto em metros
uniform float aspect = 2.0;                     // largura/altura da foto
uniform float normal_strength = 1.0;
uniform float dust = 0.35;                      // poeira assentada no topo e embaixo
uniform vec3 dust_color : source_color = vec3(0.72, 0.58, 0.43);
uniform float sharp = 6.0;                      // dureza da transição entre eixos

varying vec3 lpos;
varying vec3 lnrm;
varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(lnrm);
	vec3 w = pow(abs(n), vec3(sharp));
	w /= (w.x + w.y + w.z);
	// cada peça começa num ponto diferente da foto
	vec2 seed = vec2(hash(NODE_POSITION_WORLD.xz), hash(NODE_POSITION_WORLD.zx + 7.1));
	vec3 p = lpos / tile_m;
	vec2 uvx = vec2(p.z / aspect, -p.y) + seed;
	vec2 uvy = vec2(p.x / aspect, p.z) + seed.yx;
	vec2 uvz = vec2(p.x / aspect, -p.y) + seed;

	vec3 col = texture(color_tex, uvx).rgb * w.x + texture(color_tex, uvy).rgb * w.y + texture(color_tex, uvz).rgb * w.z;
	float rough = texture(rough_tex, uvx).r * w.x + texture(rough_tex, uvy).r * w.y + texture(rough_tex, uvz).r * w.z;
	float ao = texture(ao_tex, uvx).r * w.x + texture(ao_tex, uvy).r * w.y + texture(ao_tex, uvz).r * w.z;

	// relevo: normal da foto em cada projeção, levada ao espaço da peça
	vec3 tx = texture(normal_tex, uvx).rgb * 2.0 - 1.0;
	vec3 ty = texture(normal_tex, uvy).rgb * 2.0 - 1.0;
	vec3 tz = texture(normal_tex, uvz).rgb * 2.0 - 1.0;
	tx.xy *= normal_strength;
	ty.xy *= normal_strength;
	tz.xy *= normal_strength;
	vec3 nx = vec3(0.0, 0.0, 1.0) * tx.x + vec3(0.0, 1.0, 0.0) * tx.y + n * tx.z;
	vec3 ny = vec3(1.0, 0.0, 0.0) * ty.x + vec3(0.0, 0.0, -1.0) * ty.y + n * ty.z;
	vec3 nz = vec3(1.0, 0.0, 0.0) * tz.x + vec3(0.0, 1.0, 0.0) * tz.y + n * tz.z;
	vec3 nl = normalize(nx * w.x + ny * w.y + nz * w.z);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(nl, 0.0)).xyz);

	// manchas largas para as pedras não ficarem idênticas de longe
	float big = noise(wpos.xz * 0.35 + wpos.y * 0.2);
	col *= tint * (0.9 + 0.2 * big);
	// poeira do deserto: assenta nas faces de cima e sobe da base
	float up = clamp(n.y, 0.0, 1.0);
	float d = dust * (0.6 * up + 0.4 * noise(wpos.xz * 2.3 + wpos.y * 3.1));
	d *= smoothstep(0.35, 0.85, ao) * 0.6 + 0.4;
	col = mix(col, dust_color, clamp(d, 0.0, 0.75));

	ALBEDO = col;
	ROUGHNESS = clamp(mix(rough, 1.0, 0.25 + d * 0.5), 0.0, 1.0);
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
}
