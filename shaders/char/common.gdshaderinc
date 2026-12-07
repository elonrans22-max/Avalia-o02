// Funções comuns dos shaders de personagem: ruído e relevo por derivadas
// (não precisa de tangentes, funciona em malhas com esqueleto).

float ch_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ch_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = ch_hash(i);
	float b = ch_hash(i + vec2(1.0, 0.0));
	float c = ch_hash(i + vec2(0.0, 1.0));
	float d = ch_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float ch_fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * ch_noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return s;
}

// h em metros; P e N no espaço da câmera
vec3 ch_bump(vec3 N, vec3 P, float h) {
	vec3 dpdx = dFdx(P);
	vec3 dpdy = dFdy(P);
	float dhdx = dFdx(h);
	float dhdy = dFdy(h);
	vec3 r1 = cross(dpdy, N);
	vec3 r2 = cross(N, dpdx);
	float det = dot(dpdx, r1);
	vec3 g = sign(det) * (dhdx * r1 + dhdy * r2);
	vec3 n = normalize(abs(det) * N - g);
	return any(isnan(n)) ? N : n;
}

// atenua detalhes finos que causariam serrilhado à distância
float ch_fade(vec2 uv, float scale) {
	vec2 w = fwidth(uv * scale);
	return clamp(1.5 - max(w.x, w.y) * 2.0, 0.0, 1.0);
}

// normal no mundo a partir da normal da câmera
vec3 ch_world_n(mat4 inv_view, vec3 n) {
	return normalize((inv_view * vec4(n, 0.0)).xyz);
}

// respingos: manchas pequenas e irregulares (lama, gotas)
float ch_spots(vec2 p, float density) {
	vec2 i = floor(p);
	vec2 f = fract(p) - 0.5;
	float h = ch_hash(i);
	vec2 o = vec2(ch_hash(i + 7.3), ch_hash(i + 3.1)) - 0.5;
	float r = 0.12 + 0.2 * ch_hash(i + 1.7);
	float d = length(f - o * 0.5) - r * (0.75 + 0.5 * ch_noise(p * 6.0));
	return step(1.0 - density, h) * smoothstep(0.03, -0.03, d);
}
