shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Folhagem em cartões: cada cartão desenha um punhado de folhas recortadas
// (formato lanceolado, nervura central, cabinho), com cor variada por folha,
// luz atravessando por trás e balanço ao vento. As normais dos vértices vêm
// "infladas" a partir do centro da copa, para a copa sombrear como um volume.
//   needles = true: raminho de pinheiro (agulhas em espinha de peixe)
// COLOR.r do vértice = quanto aquele ponto balança (0 no tronco, 1 na ponta).

uniform vec3 color_a : source_color = vec3(0.20, 0.30, 0.09);
uniform vec3 color_b : source_color = vec3(0.46, 0.52, 0.18);
uniform vec3 color_dry : source_color = vec3(0.62, 0.52, 0.24);
uniform float dry_amount = 0.12;
uniform bool needles = false;
uniform float cells = 3.0;
uniform float wind_time = 0.0;
uniform float sway = 0.06;

varying float flex;
varying vec3 wp;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	flex = COLOR.r;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ph = dot(w.xz, vec2(0.21, 0.17));
	float big = sin(wind_time * 0.9 + ph * 0.3) * 0.6 + sin(wind_time * 1.7 + ph) * 0.3;
	float flutter = sin(wind_time * 7.0 + ph * 3.0 + VERTEX.y * 4.0) * 0.25;
	VERTEX.x += (big + flutter * flex) * sway * flex;
	VERTEX.z += (big * 0.6 - flutter * flex * 0.7) * sway * flex;
	VERTEX.y += flutter * sway * flex * 0.3;
	wp = w;
}

void fragment() {
	vec2 uv = UV;
	vec3 col;
	float alpha = 0.0;
	if (needles) {
		// raminho: talo ao longo de u, agulhas inclinadas para fora
		float y = uv.y - 0.5;
		float env = 0.46 * sin(clamp(uv.x, 0.0, 1.0) * 3.14159) * (0.75 + 0.25 * uv.x);
		float stem = step(abs(y), 0.018);
		float k = 34.0;
		float nd = fract(uv.x * k - abs(y) * k * 1.4 + hash(vec2(sign(y), 0.0)) * 0.5);
		float needle = step(nd, 0.38) * step(abs(y), env);
		alpha = max(stem * step(uv.x, 0.97), needle);
		float h = hash(floor(vec2(uv.x * k - abs(y) * k * 1.4, sign(y))));
		col = mix(color_a, color_b, h * 0.6 + abs(y) * 0.8);
		col *= 0.75 + 0.4 * h;
		col = mix(col, vec3(0.25, 0.18, 0.1), stem * 0.6);
	} else {
		vec2 g = uv * cells;
		vec2 id = floor(g);
		vec2 f = fract(g) - 0.5;
		float h = hash(id + UV.yx * 0.0);
		float h2 = hash(id + 17.3);
		float h3 = hash(id + 41.7);
		if (h < 0.92) {
			// folha girada com ponta e base, cabinho até a borda da célula
			float a = h2 * 6.2831;
			vec2 d = vec2(cos(a), sin(a));
			vec2 q = vec2(dot(f, d), dot(f, vec2(-d.y, d.x)));
			q += vec2(h3 - 0.5, h - 0.5) * 0.12;
			float len = 0.44 + h3 * 0.08;
			float t = (q.x + len) / (2.0 * len);          // 0 base .. 1 ponta
			float wdt = 0.2 * pow(sin(clamp(t, 0.0, 1.0) * 3.14159), 0.8) * (0.85 + 0.3 * h2);
			float leaf = step(0.0, t) * step(t, 1.0) * step(abs(q.y), wdt);
			float stalk = step(abs(q.y), 0.012) * step(q.x, -len) * step(-len - 0.12, q.x);
			alpha = max(leaf, stalk);
			// cor da folha: base, variação, uma ou outra amarelada
			col = mix(color_a, color_b, h2 * 0.75 + t * 0.25);
			col = mix(col, color_dry, step(1.0 - dry_amount, h3));
			col *= 0.78 + 0.35 * h;
			// nervura central e metade da folha um pouco mais escura (dobra)
			col *= 1.0 - 0.25 * step(abs(q.y), 0.01) * leaf;
			col *= 1.0 - 0.12 * step(0.0, q.y);
			col = mix(col, vec3(0.3, 0.24, 0.12), stalk);
		} else {
			col = color_a;
		}
	}
	if (alpha < 0.5) {
		discard;
	}
	// as faces de trás usam a mesma normal "inflada" (senão a copa escurece por dentro)
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = col;
	ROUGHNESS = 0.72;
	SPECULAR = 0.3;
	BACKLIGHT = col * vec3(0.7, 0.85, 0.4);
}
