// Ajudantes para usar texturas fotográficas (CC0, Poly Haven) sem perder a
// paleta do jogo: a textura entra como "detalhe" (a razão entre o texel e a
// cor média dela, tirada do último nível de mipmap), multiplicada pela cor
// pintada; o normal map entra em espaço de mundo (mistura "whiteout").

float gd_lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

// razão de detalhe: 1 = cor média; chroma 0 = só claro/escuro, 1 = a cor da foto
vec3 gd_ratio(vec3 texel, vec3 avg, float chroma) {
	vec3 r = texel / max(avg, vec3(0.02));
	float l = gd_lum(texel) / max(gd_lum(avg), 0.02);
	return mix(vec3(l), r, chroma);
}

// a mesma razão com o contraste reforçado (k > 1 acentua veio, frestas, manchas)
vec3 gd_ratio_k(vec3 texel, vec3 avg, float chroma, float k) {
	return pow(max(gd_ratio(texel, avg, chroma), vec3(0.02)), vec3(k));
}

// gira um uv (quebra o alinhamento entre as duas escalas)
vec2 gd_rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

// normal de uma textura vista de cima (uv = xz do mundo) aplicada a N (mundo)
vec3 gd_top_normal(vec3 tn, vec3 N, float strength) {
	tn.xy *= strength;
	// whiteout: x do mapa -> x do mundo, y do mapa (V cresce com z) -> z
	vec3 n = vec3(tn.x + N.x, abs(tn.z) * N.y, -tn.y + N.z);
	return normalize(n);
}

// pesos triplanares
vec3 gd_tri_w(vec3 N) {
	vec3 b = pow(abs(N), vec3(4.0));
	return b / (b.x + b.y + b.z);
}

// normal triplanar (whiteout por plano), devolve normal de mundo
vec3 gd_tri_normal(sampler2D nrm, vec3 p, vec3 N, float strength) {
	vec3 w = gd_tri_w(N);
	vec3 tx = texture(nrm, p.zy).rgb * 2.0 - 1.0;
	vec3 ty = texture(nrm, p.xz).rgb * 2.0 - 1.0;
	vec3 tz = texture(nrm, p.xy).rgb * 2.0 - 1.0;
	tx.xy *= strength;
	ty.xy *= strength;
	tz.xy *= strength;
	vec3 nx = vec3(tx.xy + N.zy, abs(tx.z) * N.x).zyx;
	vec3 ny = vec3(ty.xy + N.xz, abs(ty.z) * N.y).xzy;
	vec3 nz = vec3(tz.xy + N.xy, abs(tz.z) * N.z);
	return normalize(nx * w.x + ny * w.y + nz * w.z);
}

vec3 gd_tri_color(sampler2D tex, vec3 p, vec3 N) {
	vec3 w = gd_tri_w(N);
	return texture(tex, p.zy).rgb * w.x + texture(tex, p.xz).rgb * w.y + texture(tex, p.xy).rgb * w.z;
}
