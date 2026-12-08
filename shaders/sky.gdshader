shader_type sky;
// Céu de faroeste: gradiente por altura do sol, pôr do sol alaranjado, nuvens, estrelas e lua.

uniform vec3 day_top : source_color = vec3(0.22, 0.45, 0.78);
uniform vec3 day_horizon : source_color = vec3(0.74, 0.80, 0.86);
uniform vec3 sunset_top : source_color = vec3(0.28, 0.30, 0.52);
uniform vec3 sunset_horizon : source_color = vec3(1.0, 0.52, 0.22);
uniform vec3 night_top : source_color = vec3(0.01, 0.015, 0.04);
uniform vec3 night_horizon : source_color = vec3(0.05, 0.07, 0.12);
uniform vec3 ground_color : source_color = vec3(0.35, 0.25, 0.18);
uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable;
uniform float cloud_offset = 0.0;
uniform float cloud_cover = 0.45;
uniform vec3 sun_dir = vec3(0.0, 0.3, -1.0);
uniform vec3 moon_dir = vec3(0.0, -0.3, 1.0);
uniform float storm = 0.0;     // nuvens carregadas: céu cinza e nuvens escuras
uniform float dust = 0.0;      // tempestade de areia: céu pardo
uniform float flash = 0.0;     // relâmpago
// céu de manhã cedo fotografado (HDRI "Morning Sky 008 B" do ambientCG, CC0):
// entra perto do nascer e do pôr do sol, girado para o sol da foto (no meio da
// imagem, 2,5° acima do horizonte) ficar no rumo do sol do jogo
uniform sampler2D hdri_tex : filter_linear, repeat_enable;   // HDR linear (sem conversão sRGB)
uniform float hdri_on = 1.0;
uniform float hdri_gain = 1.6;
const float HDRI_SUN_EL = 0.0436;   // 2,5° em radianos

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 d = EYEDIR;
	float sun_h = sun_dir.y;
	float day_k = smoothstep(-0.05, 0.35, sun_h);
	float sunset_k = (1.0 - smoothstep(0.0, 0.4, abs(sun_h - 0.02))) ;
	float night_k = 1.0 - smoothstep(-0.25, 0.02, sun_h);

	float up = clamp(d.y, 0.0, 1.0);
	float hz = pow(1.0 - up, 3.5);
	vec3 day_col = mix(day_top, day_horizon, hz);
	vec3 set_col = mix(sunset_top, sunset_horizon, pow(1.0 - up, 2.2));
	vec3 night_col = mix(night_top, night_horizon, hz);

	// halo direcional do pôr do sol
	float sdot = max(dot(d, normalize(sun_dir)), 0.0);
	vec3 col = mix(night_col, day_col, day_k);
	col = mix(col, set_col, sunset_k * (0.55 + 0.45 * pow(sdot, 2.0)));
	col += sunset_horizon * pow(sdot, 8.0) * 0.6 * (sunset_k + 0.15) * (1.0 - night_k);
	col += vec3(1.0, 0.85, 0.6) * pow(sdot, 64.0) * 0.6 * (1.0 - night_k);

	// disco do sol
	float sun_disc = smoothstep(0.9993, 0.9997, sdot);
	col += vec3(1.0, 0.85, 0.65) * sun_disc * 18.0 * (1.0 - night_k * 0.9);

	// lua
	float mdot = max(dot(d, normalize(moon_dir)), 0.0);
	float moon = smoothstep(0.99955, 0.99975, mdot);
	col += vec3(0.85, 0.88, 0.95) * moon * 3.0 * night_k;
	col += vec3(0.25, 0.3, 0.45) * pow(mdot, 40.0) * 0.4 * night_k;

	if (!AT_CUBEMAP_PASS) {
		// estrelas
		vec3 sp = floor(d * 380.0);
		float st = hash3(sp);
		float star = step(0.9975, st) * (0.5 + 0.5 * hash3(sp + 7.0));
		col += vec3(star) * night_k * smoothstep(0.0, 0.25, d.y) * 1.6;
		// via láctea sutil
		float band = exp(-pow(dot(d, normalize(vec3(0.5, 0.2, 0.84))) * 3.0, 2.0));
		col += vec3(0.12, 0.12, 0.16) * band * night_k * texture(cloud_tex, d.xz * 2.0).r;
	}

	// nuvens (plano projetado)
	if (d.y > 0.0) {
		vec2 cuv = d.xz / (d.y + 0.15) * 0.35 + vec2(cloud_offset, cloud_offset * 0.4);
		float c = texture(cloud_tex, cuv).r * 0.65 + texture(cloud_tex, cuv * 2.7 + 0.3).r * 0.35;
		float cov = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.35, c);
		cov *= smoothstep(0.0, 0.18, d.y);
		vec3 lit = mix(vec3(1.0, 0.97, 0.92), sunset_horizon * 1.1 + vec3(0.2, 0.1, 0.1), sunset_k);
		lit = mix(vec3(0.06, 0.07, 0.1), lit, max(day_k, sunset_k * 0.8));
		vec3 cloud_col = lit * (0.75 + 0.35 * pow(sdot, 4.0)) - vec3(0.12) * c;
		// nuvem de chuva: base escura, chumbo
		cloud_col = mix(cloud_col, lit * vec3(0.36, 0.38, 0.42) * (0.9 - 0.5 * c), storm);
		col = mix(col, cloud_col, cov * mix(0.85, 1.0, storm));
	} else {
		col = mix(col, ground_color * (0.2 + day_k * 0.8), smoothstep(0.0, -0.08, d.y));
	}
	// foto do céu ao amanhecer/entardecer: só com o sol baixo e o tempo aberto
	float hdri_k = hdri_on * smoothstep(-0.16, -0.04, sun_h) * (1.0 - smoothstep(0.1, 0.32, sun_h));
	hdri_k *= (1.0 - storm) * (1.0 - dust);
	if (hdri_k > 0.001) {
		vec3 sd = normalize(sun_dir);
		float phi_s = atan(sd.x, -sd.z);
		float phi = atan(d.x, -d.z);
		float u = fract(0.5 + (phi - phi_s) / (2.0 * PI));
		// o brilho da foto acompanha um pouco a altura do sol
		float dv = clamp((asin(clamp(sd.y, -1.0, 1.0)) - HDRI_SUN_EL) * 0.5, -0.07, 0.07) / PI;
		float v = clamp(acos(clamp(d.y, -1.0, 1.0)) / PI + dv, 0.0, 1.0);
		// sem mipmap (a costura do atan não aparece); o disco do sol da foto é
		// cortado: quem desenha o sol é o próprio céu do jogo
		vec3 h = min(textureLod(hdri_tex, vec2(u, v), 0.0).rgb, vec3(6.0)) * hdri_gain;
		// mais escuro enquanto o sol ainda está abaixo do horizonte
		h *= mix(0.35, 1.0, smoothstep(-0.12, 0.02, sun_h));
		float sky_w = smoothstep(-0.06, 0.01, d.y);
		col = mix(col, h + vec3(1.0, 0.85, 0.65) * sun_disc * 18.0, hdri_k * sky_w);
	}

	// céu fechado (chuva) e areia no ar
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	col = mix(col, vec3(lum) * vec3(0.62, 0.66, 0.72), storm * 0.75);
	col = mix(col, vec3(0.78, 0.6, 0.42) * (0.15 + 0.85 * max(day_k, sunset_k * 0.6)), dust * 0.8);
	col += vec3(0.7, 0.75, 0.9) * flash;
	COLOR = col;
}
