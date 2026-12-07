shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Terreno desértico: areia, terra vermelha, capim seco, estratos de rocha nas encostas,
// estradas com sulcos de roda e leito de rio úmido.

uniform sampler2D splat_tex : filter_linear, repeat_disable;     // R=estrada G=capim B=umidade(rio) A=vale verde
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec2 world_origin = vec2(-800.0, -800.0);
uniform float world_size = 1600.0;
uniform vec3 sand_color : source_color = vec3(0.74, 0.55, 0.38);
uniform vec3 dirt_color : source_color = vec3(0.62, 0.36, 0.22);
uniform vec3 rock_color : source_color = vec3(0.62, 0.33, 0.20);
uniform vec3 rock_color2 : source_color = vec3(0.78, 0.52, 0.34);
uniform vec3 grass_color : source_color = vec3(0.60, 0.55, 0.32);
uniform vec3 road_color : source_color = vec3(0.58, 0.47, 0.36);
uniform vec3 wet_color : source_color = vec3(0.36, 0.30, 0.22);
// vale verde (Águas Claras): terra clara, capim dourado alto com manchas verdes,
// encostas de rocha acinzentada com mato
uniform vec3 lush_soil : source_color = vec3(0.66, 0.56, 0.42);
uniform vec3 lush_dry : source_color = vec3(0.70, 0.60, 0.36);
uniform vec3 lush_green : source_color = vec3(0.38, 0.43, 0.21);
uniform vec3 lush_rock : source_color = vec3(0.50, 0.46, 0.41);
uniform vec3 lush_rock2 : source_color = vec3(0.64, 0.58, 0.50);
// rua de Águas Claras: sulcos de roda e trilha dos cavalos alinhados com a rua
uniform vec2 street_center = vec2(68.0, 515.0);
uniform vec2 street_dir = vec2(-0.3, 0.954);
uniform float street_len = 90.0;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float n2(vec2 p) { return texture(noise_tex, p).r; }

void fragment() {
	vec2 suv = (wpos.xz - world_origin) / world_size;
	vec4 sp = texture(splat_tex, suv);
	float big = n2(wpos.xz * 0.0021);
	float mid = n2(wpos.xz * 0.013);
	float fine = n2(wpos.xz * 0.11);
	float slope = 1.0 - clamp(wnorm.y, 0.0, 1.0);

	// solo base: mistura areia / terra vermelha
	vec3 ground = mix(sand_color, dirt_color, smoothstep(0.35, 0.7, big + (mid - 0.5) * 0.4));
	ground *= 0.86 + 0.22 * fine;
	// pedregulhos escuros espalhados
	float pebble = smoothstep(0.72, 0.78, n2(wpos.xz * 0.9));
	ground = mix(ground, ground * 0.62, pebble * 0.6);

	// capim seco em manchas
	float g = sp.g * smoothstep(0.35, 0.65, mid + fine * 0.3);
	ground = mix(ground, grass_color * (0.8 + 0.3 * fine), g * 0.75);

	// vale verde: solo mais claro e capim cobrindo quase tudo
	float lush = sp.a;
	if (lush > 0.001) {
		vec3 soil = lush_soil * (0.86 + 0.22 * fine);
		soil = mix(soil, soil * 0.7, pebble * 0.5);
		float cover = smoothstep(0.2, 0.55, mid * 0.8 + fine * 0.4 + 0.15) * (1.0 - sp.r);
		vec3 grassy = mix(lush_dry, lush_green, smoothstep(0.45, 0.75, big * 0.6 + mid * 0.6 - 0.1));
		grassy *= 0.78 + 0.34 * fine;
		vec3 lg = mix(soil, grassy, cover * 0.9);
		ground = mix(ground, lg, lush);
	}

	// estratos de rocha (camadas horizontais) nas encostas
	float bands = sin(wpos.y * 1.35 + n2(wpos.xz * 0.02) * 6.0) * 0.5 + 0.5;
	float bands2 = sin(wpos.y * 4.1 + mid * 3.0) * 0.5 + 0.5;
	vec3 rock = mix(rock_color, rock_color2, bands * 0.7 + bands2 * 0.3);
	rock *= 0.8 + 0.3 * n2(vec2(wpos.x + wpos.z, wpos.y) * 0.08);
	if (lush > 0.001) {
		vec3 lr = mix(lush_rock, lush_rock2, bands * 0.6 + bands2 * 0.4) * (0.8 + 0.3 * n2(vec2(wpos.x + wpos.z, wpos.y) * 0.08));
		// manchas de mato nas encostas menos íngremes
		float scrub = smoothstep(0.5, 0.7, n2(wpos.xz * 0.07 + wpos.y * 0.05)) * (1.0 - smoothstep(0.45, 0.75, slope));
		lr = mix(lr, lush_green * (0.6 + 0.4 * fine), scrub * 0.8);
		rock = mix(rock, lr, lush);
	}
	float rockw = smoothstep(0.30, 0.52, slope + (mid - 0.5) * 0.25);
	vec3 col = mix(ground, rock, rockw);

	// estrada com sulcos de rodas
	float road = sp.r;
	float ruts = 1.0 - 0.18 * smoothstep(0.55, 0.9, sin(fine * 12.0 + wpos.x * 0.0) * 0.5 + 0.5);
	vec3 rcol = road_color * (0.9 + 0.15 * fine) * ruts;
	col = mix(col, rcol, smoothstep(0.15, 0.6, road) * (1.0 - rockw * 0.7));

	// sulcos de roda na rua de Águas Claras (duas mãos) e trilha batida no meio
	vec2 sd = normalize(street_dir);
	vec2 rel = wpos.xz - street_center;
	float along = dot(rel, sd);
	if (abs(along) < street_len && sp.a > 0.5) {
		float across = dot(rel, vec2(-sd.y, sd.x)) + (n2(vec2(along * 0.01, 0.3)) - 0.5) * 1.6;
		float ruts2 = 0.0;
		for (int k = 0; k < 4; k++) {
			float c = (float(k) < 2.0 ? -1.0 : 1.0) * 2.4 + (mod(float(k), 2.0) < 1.0 ? -0.82 : 0.82);
			ruts2 = max(ruts2, smoothstep(0.24, 0.06, abs(across - c)));
		}
		float hoof = smoothstep(0.9, 0.2, abs(abs(across) - 2.4)) * smoothstep(0.55, 0.75, n2(wpos.xz * 1.7));
		float fade = smoothstep(street_len, street_len - 15.0, abs(along)) * smoothstep(0.4, 0.8, road);
		col *= 1.0 - (ruts2 * 0.2 + hoof * 0.08) * fade;
		col = mix(col, col * 1.08 + vec3(0.02), smoothstep(6.0, 4.0, abs(across)) * (1.0 - ruts2) * 0.25 * fade);
	}

	// umidade perto da água
	col = mix(col, wet_color, sp.b * 0.85);

	// variação macro para quebrar repetição
	col *= 0.92 + 0.16 * big;

	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.55, sp.b);
	SPECULAR = 0.25;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float detail_fade = 1.0 - smoothstep(30.0, 140.0, dist);
	vec3 dn = texture(detail_normal, wpos.xz * 0.25).rgb;
	vec3 dn2 = texture(detail_normal, wpos.xz * 0.043).rgb;
	vec3 nm = mix(vec3(0.5, 0.5, 1.0), mix(dn2, dn, detail_fade), 0.6 + rockw * 0.4);
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = 1.0 + rockw * 1.5;
}
