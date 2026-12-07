class_name HorseMesh
extends RefCounted
## Malha do cavalo com pesos de pele: tronco em seções (cernelha, dorso,
## garupa), pescoço com crista, cabeça com ganachas, arcadas, narinas e boca,
## pernas com antebraço, joelho, canela com tendões, boleto, quartela e
## casco, orelhas, crina, topete e cauda em mechas.
## Arreios opcionais: manta, sela de vaqueiro com santo-antônio e patilha,
## loros e estribos de madeira, barrigueira, alforjes, cobertor enrolado,
## cabeçada com testeira, focinheira, argolas do freio e rédeas.
##
## COLOR da pelagem (lido por horse_coat.gdshader):
##   r = extremidades escuras, g = 1 - 4 x distância do centro da cara
##   (0 fora da cara),
##   b = altura relativa na perna (1 = corpo), a = número da perna.

# z, topo, base, meia-largura, estreitamento no alto (cernelha)
const BODY := [
	[-0.86, 1.36, 1.05, 0.12, 0.2],
	[-0.7, 1.44, 0.98, 0.16, 0.35],
	[-0.58, 1.53, 0.93, 0.2, 0.5],
	[-0.45, 1.59, 0.9, 0.23, 0.6],
	[-0.32, 1.59, 0.885, 0.26, 0.5],
	[-0.2, 1.54, 0.87, 0.28, 0.3],
	[-0.06, 1.5, 0.86, 0.3, 0.12],
	[0.08, 1.485, 0.87, 0.3, 0.05],
	[0.22, 1.5, 0.93, 0.29, 0.05],
	[0.36, 1.53, 0.99, 0.28, 0.08],
	[0.5, 1.545, 1.03, 0.27, 0.1],
	[0.64, 1.53, 1.045, 0.25, 0.12],
	[0.78, 1.47, 1.06, 0.21, 0.15],
	[0.98, 1.36, 1.1, 0.16, 0.2],
]
const Z_FRONT := -0.82
const Z_BACK := 0.91

# k (segmento + fração), lateral, frente, trás
const FRONT_LEG := [
	[0.0, 0.04, 0.1, 0.1], [0.5, 0.07, 0.09, 0.12], [1.0, 0.088, 0.09, 0.13], [1.5, 0.092, 0.1, 0.135],
	[2.0, 0.078, 0.07, 0.088], [2.2, 0.068, 0.063, 0.066], [2.75, 0.05, 0.042, 0.045], [3.0, 0.05, 0.05, 0.052],
	[3.15, 0.036, 0.03, 0.048], [3.85, 0.034, 0.03, 0.05], [4.0, 0.044, 0.042, 0.06], [4.35, 0.034, 0.034, 0.038],
	[5.0, 0.046, 0.05, 0.05],
]
const HIND_LEG := [
	[0.0, 0.05, 0.1, 0.13], [0.6, 0.09, 0.12, 0.2], [1.0, 0.11, 0.13, 0.27], [1.5, 0.125, 0.12, 0.33], [1.8, 0.115, 0.09, 0.28], [2.0, 0.105, 0.07, 0.22],
	[2.3, 0.085, 0.055, 0.15], [2.6, 0.065, 0.042, 0.1], [2.85, 0.05, 0.036, 0.062], [3.0, 0.05, 0.042, 0.085], [3.15, 0.038, 0.034, 0.052],
	[3.85, 0.035, 0.033, 0.05], [4.0, 0.044, 0.042, 0.062], [4.35, 0.033, 0.034, 0.038], [5.0, 0.045, 0.05, 0.05],
]
# k, lateral, ventral (garganta), dorsal (crista)
const NECK := [
	[0.0, 0.17, 0.22, 0.2], [1.0, 0.15, 0.21, 0.16], [2.0, 0.125, 0.18, 0.14], [3.0, 0.098, 0.13, 0.108],
	[3.6, 0.085, 0.1, 0.085], [4.0, 0.075, 0.08, 0.07],
]
# k, lateral, ganacha/maxilar, chanfro
const HEAD := [
	[0.0, 0.07, 0.1, 0.05], [0.1, 0.095, 0.185, 0.065], [0.22, 0.1, 0.185, 0.075], [0.35, 0.088, 0.13, 0.07],
	[0.5, 0.072, 0.095, 0.065], [0.7, 0.06, 0.075, 0.06], [0.85, 0.064, 0.079, 0.062], [0.94, 0.061, 0.07, 0.056],
	[1.0, 0.036, 0.04, 0.03],
]
const HEAD_DIR := Vector3(0, -0.72, -0.69)
const HEAD_LEN := 0.62
const AABB_H := AABB(Vector3(-1.2, -0.2, -2.0), Vector3(2.4, 2.6, 4.0))

static var _cache := {}


# ============================================================ utilidades
## Interpolação Catmull-Rom numa tabela ordenada pela coluna 0.
static func _cr(tab: Array, x: float, col: int) -> float:
	var n := tab.size()
	if x <= float(tab[0][0]):
		return tab[0][col]
	if x >= float(tab[n - 1][0]):
		return tab[n - 1][col]
	var i := 0
	while i < n - 2 and x > float(tab[i + 1][0]):
		i += 1
	var x0: float = tab[i][0]
	var x1: float = tab[i + 1][0]
	var t := (x - x0) / (x1 - x0)
	var p1: float = tab[i][col]
	var p2: float = tab[i + 1][col]
	var p0: float = tab[maxi(i - 1, 0)][col]
	var p3: float = tab[mini(i + 2, n - 1)][col]
	# tangentes atenuadas evitam ultrapassar os valores da tabela
	var m1 := (p2 - p0) * 0.5 * 0.8
	var m2 := (p3 - p1) * 0.5 * 0.8
	var t2 := t * t
	var t3 := t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * p1 + (t3 - 2.0 * t2 + t) * m1 + (-2.0 * t3 + 3.0 * t2) * p2 + (t3 - t2) * m2


static func _g(x: float, s: float) -> float:
	return exp(-x * x / (s * s))


static func _spow(x: float, e: float) -> float:
	return signf(x) * pow(absf(x), e)


static func _rig() -> Rig:
	return HorseRig.rig()


static func _bi(n: String) -> int:
	return HorseRig.rig().b(n)


## Pesos ao longo de uma cadeia: joints = [[k, osso], ...] em ordem.
static func _w_chain(k: float, joints: Array, bw: float) -> Dictionary:
	var w := {}
	for i in joints.size():
		var a := 1.0 if i == 0 else smoothstep(float(joints[i][0]) - bw, float(joints[i][0]) + bw, k)
		var b := 0.0 if i == joints.size() - 1 else smoothstep(float(joints[i + 1][0]) - bw, float(joints[i + 1][0]) + bw, k)
		var x := a - b
		if x > 0.0005:
			var bone: int = joints[i][1]
			w[bone] = float(w.get(bone, 0.0)) + x
	return w


static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


# ------------------------------------------------------------ cadeias
## Centro e direção de uma cadeia de pontos no parâmetro k (segmento + fração).
static func _chain_at(chain: PackedVector3Array, k: float) -> Array:
	var ns := chain.size() - 1
	var seg := clampi(int(floor(k)), 0, ns - 1)
	var t := clampf(k - float(seg), 0.0, 1.0)
	var a := chain[seg]
	var b := chain[seg + 1]
	var dir := (b - a).normalized()
	if seg > 0 and t < 0.2:
		var pd := (chain[seg] - chain[seg - 1]).normalized()
		dir = pd.lerp(dir, 0.5 + t / 0.4).normalized()
	elif seg < ns - 1 and t > 0.8:
		var nd := (chain[seg + 2] - chain[seg + 1]).normalized()
		dir = dir.lerp(nd, (t - 0.8) / 0.4).normalized()
	return [a.lerp(b, t), dir]


## Ponto de uma seção transversal. rad_fn(k, th) -> Vector2(lateral, eixo v)
## (o chamador escolhe o raio de cada lado pelo sinal de sin(th)).
static func _sec_pt(chain: PackedVector3Array, k: float, th: float, rad_fn: Callable, infl := 0.0, lat := Vector3.RIGHT) -> Vector3:
	var cd := _chain_at(chain, k)
	var c: Vector3 = cd[0]
	var dir: Vector3 = cd[1]
	var u := (lat - dir * lat.dot(dir)).normalized()
	var v := dir.cross(u)
	var rr: Vector2 = rad_fn.call(k, th)
	return c + u * cos(th) * (rr.x + infl) + v * sin(th) * (rr.y + infl)


static func _loft(sm: SkinMesh, slot: String, chain: PackedVector3Array, k0: float, k1: float, rows: int, cols: int, rad_fn: Callable, wfn: Callable, cfn: Callable, close_top := false, close_bot := false, lat := Vector3.RIGHT) -> void:
	var P := PackedVector3Array()
	var C := PackedVector3Array()
	var K := PackedFloat32Array()
	for ri in rows:
		var k := lerpf(k0, k1, float(ri) / float(rows - 1))
		var cd := _chain_at(chain, k)
		C.append(cd[0])
		K.append(k)
		for ci in cols:
			P.append(_sec_pt(chain, k, TAU * float(ci) / float(cols), rad_fn, 0.0, lat))
	# wfn(k) ou wfn(k, th) quando o peso também depende do lado da seção
	var by_th := wfn.get_argument_count() >= 2
	sm.grid(slot, P, rows, cols, true,
		func(_p: Vector3, r: int, c: int) -> Dictionary: return wfn.call(K[r], TAU * float(c) / float(cols)) if by_th else wfn.call(K[r]), C,
		func(p: Vector3, r: int, c: int) -> Color: return cfn.call(p, K[r], TAU * float(c) / float(cols)))
	for end in 2:
		if (end == 0 and not close_top) or (end == 1 and not close_bot):
			continue
		var r := 0 if end == 0 else rows - 1
		var r2 := 1 if end == 0 else rows - 2
		var ring := PackedVector3Array()
		for ci in cols:
			ring.append(P[r * cols + ci])
		sm.cap(slot, ring, C[r], (C[r] - C[r2]).normalized(), wfn.call(K[r], 0.0) if by_th else wfn.call(K[r]), cfn.call(C[r], K[r], 0.0))


## Tira (couro, crina) apoiada sobre pontos com normais.
static func _strap(sm: SkinMesh, slot: String, pts: PackedVector3Array, nrms: PackedVector3Array, width: float, wts: Array) -> void:
	var sf := sm.surf(slot)
	var base := sf.v.size()
	var acc := 0.0
	for i in pts.size():
		var t := pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		var side := nrms[i].cross(t).normalized()
		if i > 0:
			acc += pts[i].distance_to(pts[i - 1])
		var w: Dictionary = wts[i]
		sm.vert(slot, pts[i] - side * width * 0.5, nrms[i], Vector2(0, acc), w)
		sm.vert(slot, pts[i] + side * width * 0.5, nrms[i], Vector2(width, acc), w)
	for i in pts.size() - 1:
		var a := base + i * 2
		sm.tri(slot, a, a + 2, a + 1)
		sm.tri(slot, a + 1, a + 2, a + 3)


## Tubo fino (rédeas, correias soltas).
static func _tube(sm: SkinMesh, slot: String, pts: PackedVector3Array, r: float, wts: Array, sides := 6) -> void:
	var P := PackedVector3Array()
	var C := PackedVector3Array()
	var prev_u := Vector3.UP
	for i in pts.size():
		var t := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var u := (prev_u - t * prev_u.dot(t))
		if u.length_squared() < 1e-6:
			u = Vector3.RIGHT - t * t.x
		u = u.normalized()
		prev_u = u
		var v := t.cross(u)
		for s in sides:
			var a := TAU * float(s) / float(sides)
			P.append(pts[i] + (u * cos(a) + v * sin(a)) * r)
		C.append(pts[i])
	sm.grid(slot, P, pts.size(), sides, true, func(_p: Vector3, row: int, _c: int) -> Dictionary: return wts[row], C)


# ============================================================ tronco
static func _body_dims(z: float) -> Array:
	var top := _cr(BODY, z, 1)
	var bot := _cr(BODY, z, 2)
	var hw := _cr(BODY, z, 3)
	var kt := _cr(BODY, z, 4)
	var ef := 1.0
	if z < -0.62:
		ef = sqrt(maxf(0.02, 1.0 - pow((-0.62 - z) / (-0.62 - Z_FRONT), 2.0)))
	elif z > 0.76:
		ef = sqrt(maxf(0.02, 1.0 - pow((z - 0.76) / (Z_BACK - 0.76), 2.0)))
	return [top, bot, hw, kt, ef]


## Ponto da superfície do tronco. th = PI/2 é o lombo, -PI/2 a barriga,
## 0 o lado direito (+X).
static func body_pt(z: float, th: float, infl := 0.0) -> Vector3:
	var d := _body_dims(z)
	var top: float = d[0]
	var bot: float = d[1]
	var hw: float = d[2]
	var kt: float = d[3]
	var ef: float = d[4]
	var yc := (top + bot) * 0.5
	var hh := (top - bot) * 0.5
	var s := sin(th)
	var c := cos(th)
	var w := hw * (1.0 - kt * pow(maxf(0.0, s), 3.0))
	# peito mais estreito entre as mãos, barriga redonda
	if s < 0.0 and z < -0.55:
		w *= 1.0 - 0.25 * smoothstep(-0.55, -0.85, z) * (-s)
	var x := _spow(c, 0.8) * (w * ef + infl)
	var y := yc + _spow(s, 0.85) * (hh * ef + infl)
	# sulco da coluna na garupa e pontas do ílio
	if s > 0.0:
		y -= 0.012 * _g(x, 0.05) * smoothstep(0.25, 0.45, z) * ef
		x += signf(c) * 0.014 * _g(z - 0.38, 0.08) * _g(y - (top - 0.07), 0.05)
	# costelas e flanco: leve depressão atrás das costelas
	x -= signf(c) * 0.01 * _g(z - 0.26, 0.07) * _g(s - 0.2, 0.3)
	return Vector3(x, y, z)


static func w_body(p: Vector3) -> Dictionary:
	var r := _rig()
	var w := {}
	var z := p.z
	var wc := smoothstep(-0.05, -0.42, z)
	var wp := smoothstep(0.08, 0.42, z)
	var s := "l" if p.x < 0.0 else "r"
	var side := smoothstep(0.05, 0.17, absf(p.x))
	var limb := {}
	var scap := r.b("scap_f" + s)
	var hum := r.b("humerus_f" + s)
	var fem := r.b("femur_h" + s)
	limb[scap] = 0.5 * side * _g(_seg_dist(p, r.rest[scap] + Vector3(0, 0.08, 0.04), r.rest[hum]), 0.11)
	limb[hum] = 0.6 * side * _g(_seg_dist(p, r.rest[hum], r.rest[r.b("forearm_f" + s)]), 0.08)
	limb[fem] = 0.65 * side * _g(_seg_dist(p, r.rest[fem], r.rest[r.b("tibia_h" + s)]), 0.12) * smoothstep(1.45, 1.25, p.y)
	var tot := 0.0
	for k: int in limb:
		tot += float(limb[k])
	var rest_w := maxf(0.0, 1.0 - tot)
	w[r.b("chest")] = wc * rest_w
	w[r.b("pelvis")] = wp * rest_w
	w[r.b("body")] = maxf(0.0, 1.0 - wc - wp) * rest_w
	for k: int in limb:
		w[k] = limb[k]
	return w


static func _body(sm: SkinMesh) -> void:
	var rows := 46
	var cols := 40
	var P := PackedVector3Array()
	var C := PackedVector3Array()
	for ri in rows:
		var u := float(ri) / float(rows - 1)
		var z := lerpf(Z_FRONT, Z_BACK, 0.5 - 0.5 * cos(PI * u) * 0.55 + (u - 0.5) * 0.45)
		var d := _body_dims(z)
		C.append(Vector3(0, (float(d[0]) + float(d[1])) * 0.5, z))
		for ci in cols:
			P.append(body_pt(z, TAU * float(ci) / float(cols) + PI * 0.5))
	sm.grid("coat", P, rows, cols, true, func(p: Vector3, _r: int, _c: int) -> Dictionary: return w_body(p), C,
		func(_p: Vector3, _r: int, _c: int) -> Color: return Color(0, 0, 1, 0))
	for end in 2:
		var r := 0 if end == 0 else rows - 1
		var ring := PackedVector3Array()
		for ci in cols:
			ring.append(P[r * cols + ci])
		sm.cap("coat", ring, C[r], Vector3(0, 0, -1 if end == 0 else 1), w_body(C[r]), Color(0, 0, 1, 0))


# ============================================================ pernas
static func leg_chain(leg: String) -> PackedVector3Array:
	var r := _rig()
	var s := leg[1]
	var x := -1.0 if s == "l" else 1.0
	if leg[0] == "f":
		return PackedVector3Array([Vector3(0.12 * x, 1.42, -0.38), r.rest[r.b("humerus_f" + s)], r.rest[r.b("forearm_f" + s)], r.rest[r.b("cannon_f" + s)], r.rest[r.b("pastern_f" + s)], r.rest[r.b("hoof_f" + s)]])
	return PackedVector3Array([Vector3(0.12 * x, 1.4, 0.68), r.rest[r.b("femur_h" + s)], r.rest[r.b("tibia_h" + s)], r.rest[r.b("cannon_h" + s)], r.rest[r.b("pastern_h" + s)], r.rest[r.b("hoof_h" + s)]])


static func _leg(sm: SkinMesh, leg: String, leg_id: int) -> void:
	var r := _rig()
	var front := leg[0] == "f"
	var s := leg[1]
	var tab: Array = FRONT_LEG if front else HIND_LEG
	var chain := leg_chain(leg)
	var joints: Array
	if front:
		joints = [[0.0, r.b("chest")], [0.35, r.b("scap_f" + s)], [1.0, r.b("humerus_f" + s)], [2.0, r.b("forearm_f" + s)], [3.0, r.b("cannon_f" + s)], [4.0, r.b("pastern_f" + s)]]
	else:
		joints = [[0.0, r.b("pelvis")], [1.0, r.b("femur_h" + s)], [2.0, r.b("tibia_h" + s)], [3.0, r.b("cannon_h" + s)], [4.0, r.b("pastern_h" + s)]]
	var rad := func(k: float, th: float) -> Vector2:
		var lat := _cr(tab, k, 1)
		var v := _cr(tab, k, 3) if sin(th) > 0.0 else _cr(tab, k, 2)
		# tendões: a parte de trás da canela é mais estreita (perfil de lâmina)
		if sin(th) > 0.0 and k > 3.1 and k < 3.9:
			lat *= 1.0 - 0.3 * pow(sin(th), 4.0)
		return Vector2(lat, v)
	# a soldra dobra muito no galope: transição mais larga evita o pinçamento
	var bw := 0.13 if front else 0.2
	var wfn := func(k: float) -> Dictionary: return _w_chain(k, joints, bw)
	var pel := r.b("pelvis")
	var fem := r.b("femur_h" + s)
	# atrás da coxa os músculos (semitendinoso) saem da ponta da nádega: essa
	# parte segue mais a pelve, e a garupa não "salta" quando a perna estica
	var wfn_h := func(k: float, th: float) -> Dictionary:
		var w: Dictionary = _w_chain(k, joints, bw)
		var f := 0.6 * pow(maxf(0.0, sin(th)), 1.5) * smoothstep(0.3, 0.9, k) * (1.0 - smoothstep(1.2, 1.9, k))
		if f > 0.0 and w.has(fem):
			var moved: float = float(w[fem]) * f
			w[fem] = float(w[fem]) - moved
			w[pel] = float(w.get(pel, 0.0)) + moved
		return w
	var cfn := func(p: Vector3, _k: float, _th: float) -> Color:
		var pts := smoothstep(0.62, 0.44, p.y) if front else smoothstep(0.6, 0.48, p.y)
		return Color(pts, 0.0, clampf(p.y / 0.6, 0.0, 1.0), (float(leg_id) + 0.5) / 4.0)
	_loft(sm, "coat", chain, 0.0, 5.0, 46, 16, rad, wfn if front else wfn_h, cfn)
	# castanha (calo na face interna) e esporão
	var x := -1.0 if s == "l" else 1.0
	var hb := r.b("hoof_" + leg[0] + s)
	var hc := r.rest[hb]
	var wh := {r.b("pastern_" + leg[0] + s): 1.0}
	var chest_pos := chain[2].lerp(chain[3], 0.35) if front else chain[3].lerp(chain[4], 0.1)
	sm.prim("hoof", MF.sphere_mesh(0.018, 6), MF.xf(chest_pos + Vector3(-x * 0.045, 0, 0), Vector3.ZERO, Vector3(0.4, 1.3, 0.8)), wfn.call(2.35 if front else 3.1))
	# casco
	_hoof(sm, hc, hb, x, leg_id)
	sm.prim("hoof", MF.sphere_mesh(0.012, 6), MF.xf(r.rest[r.b("pastern_" + leg[0] + s)] + Vector3(0, -0.02, 0.055)), wh)


## Músculos de trás da coxa (semitendinoso e semimembranoso): descem da
## ponta da nádega até o gastrocnêmio, enchendo o vão entre a garupa e a perna,
## e quase se tocam por dentro como num cavalo de verdade.
const HAM := [
	[0.0, 0.06, 0.07], [0.5, 0.11, 0.115], [1.0, 0.13, 0.135], [2.0, 0.11, 0.11], [2.6, 0.08, 0.08], [3.0, 0.05, 0.05],
]


static func _ham(sm: SkinMesh, s: String) -> void:
	var r := _rig()
	var x := -1.0 if s == "l" else 1.0
	var chain := PackedVector3Array([Vector3(0.1 * x, 1.33, 0.78), Vector3(0.145 * x, 1.12, 0.8), Vector3(0.17 * x, 0.92, 0.72), Vector3(0.19 * x, 0.76, 0.62)])
	# presos no ísquio (pelve) e na tíbia: não giram com o fêmur
	var joints := [[0.0, r.b("pelvis")], [1.7, r.b("tibia_h" + s)]]
	_loft(sm, "coat", chain, 0.0, 3.0, 26, 18,
		func(k: float, _th: float) -> Vector2: return Vector2(_cr(HAM, k, 1), _cr(HAM, k, 2)),
		func(k: float) -> Dictionary: return _w_chain(k, joints, 1.0),
		func(_p: Vector3, _k: float, _th: float) -> Color: return Color(0, 0, 1, 0), true, true)


static func _hoof(sm: SkinMesh, c: Vector3, bone: int, _x: float, _leg_id: int) -> void:
	var rows := [[0.004, 0.048, 0.05, 0.046], [-0.03, 0.054, 0.06, 0.05], [-0.07, 0.062, 0.072, 0.056], [-0.088, 0.066, 0.077, 0.058], [-0.09, 0.064, 0.074, 0.056]]
	var cols := 18
	var P := PackedVector3Array()
	var C := PackedVector3Array()
	for rr: Array in rows:
		var y: float = rr[0]
		# a pinça avança conforme desce (parede do casco inclinada)
		var cz := c.z - 0.02 + (-y) * 0.15
		var cc := Vector3(c.x, c.y + y, cz)
		C.append(cc)
		for ci in cols:
			var th := TAU * float(ci) / float(cols)
			var v: float = rr[3] if sin(th) > 0.0 else rr[2]
			var lat: float = rr[1]
			# talões: dois bulbos atrás
			var bulb := 0.006 * _g(sin(th) - 1.0, 0.25) if y > -0.06 else 0.0
			P.append(cc + Vector3(cos(th) * lat, 0, sin(th) * (v + bulb)))
	var w := {bone: 1.0}
	sm.grid("hoof", P, rows.size(), cols, true, func(_p: Vector3, _r: int, _c: int) -> Dictionary: return w, C)
	var ring := PackedVector3Array()
	for ci in cols:
		ring.append(P[(rows.size() - 1) * cols + ci])
	sm.cap("hoof", ring, C[rows.size() - 1], Vector3.DOWN, w)


# ============================================================ pescoço e cabeça
static func neck_chain() -> PackedVector3Array:
	var r := _rig()
	return PackedVector3Array([Vector3(0, 1.24, -0.42), r.rest[r.b("neck1")], r.rest[r.b("neck2")], r.rest[r.b("neck3")], r.rest[r.b("head")]])


static func _neck_rad(k: float, th: float) -> Vector2:
	var s := sin(th)
	var v := _cr(NECK, k, 2) if s > 0.0 else _cr(NECK, k, 3)
	var lat := _cr(NECK, k, 1)
	# crista estreita no alto; sulco da jugular dos lados
	if s < 0.0:
		lat *= 1.0 - 0.25 * pow(-s, 3.0)
	lat -= 0.008 * _g(s - 0.45, 0.2) * smoothstep(0.8, 1.5, k) * smoothstep(3.8, 3.0, k)
	return Vector2(lat, v)


static func neck_pt(k: float, th: float, infl := 0.0) -> Vector3:
	return _sec_pt(neck_chain(), k, th, _neck_rad, infl)


static func _w_neck(k: float) -> Dictionary:
	var r := _rig()
	return _w_chain(k, [[0.0, r.b("chest")], [1.0, r.b("neck1")], [2.0, r.b("neck2")], [3.0, r.b("neck3")], [3.95, r.b("head")]], 0.3)


static func head_chain() -> PackedVector3Array:
	var r := _rig()
	var p0 := r.rest[r.b("head")] + Vector3(0, 0.01, -0.01)
	return PackedVector3Array([p0, p0 + HEAD_DIR.normalized() * HEAD_LEN])


static func _head_rad(k: float, th: float) -> Vector2:
	var s := sin(th)
	var c := cos(th)
	var lat := _cr(HEAD, k, 1)
	var v := _cr(HEAD, k, 2) if s > 0.0 else _cr(HEAD, k, 3)
	var phi := atan2(s, absf(c))   # -PI/2 chanfro, 0 lado, PI/2 maxilar
	var add := 0.0
	add += 0.014 * _g(k - 0.24, 0.05) * _g(phi + 0.55, 0.3)          # arcada sobre o olho
	add -= 0.008 * _g(k - 0.3, 0.05) * _g(phi + 0.15, 0.25)          # cavidade abaixo do olho
	add += 0.007 * _g(k - 0.36, 0.1) * _g(phi - 0.05, 0.18)          # crista facial
	add -= 0.016 * _g(k - 0.925, 0.03) * _g(phi + 0.6, 0.22)         # narina
	add += 0.008 * _g(k - 0.9, 0.05) * _g(phi + 0.6, 0.45)           # asa da narina
	add -= 0.01 * _g(phi - 0.35, 0.07) * smoothstep(0.86, 0.95, k)   # comissura da boca
	add += 0.012 * _g(k - 0.97, 0.03) * _g(phi - 1.2, 0.3)           # beiço inferior
	add -= 0.012 * _g(phi - PI * 0.5, 0.25) * smoothstep(0.3, 0.45, k) * smoothstep(0.85, 0.7, k)   # canal entre as mandíbulas
	add += 0.01 * _g(k - 0.08, 0.06) * _g(phi - 0.75, 0.4)           # ganacha
	var f := 1.0 + add / maxf(0.03, (lat + v) * 0.5)
	return Vector2(lat * f, v * f)


static func head_pt(k: float, th: float, infl := 0.0) -> Vector3:
	return _sec_pt(head_chain(), k, th, _head_rad, infl)


static func _head_color(p: Vector3, k: float, th: float) -> Color:
	var s := sin(th)
	var face := 0.0
	if s < -0.2 and k > 0.05:
		face = clampf(1.0 - absf(p.x) * 4.0, 0.02, 1.0)
	var dark := smoothstep(0.8, 0.95, k) * 0.85
	return Color(dark, face, 1.0, 0.0)


static func _head(sm: SkinMesh) -> void:
	var r := _rig()
	var hb := r.b("head")
	var n3 := r.b("neck3")
	var wfn := func(k: float) -> Dictionary: return {hb: smoothstep(-0.02, 0.1, k), n3: 1.0 - smoothstep(-0.02, 0.1, k)}
	_loft(sm, "coat", head_chain(), 0.0, 1.0, 40, 32, _head_rad, wfn, _head_color, true, true)
	# olhos
	for x: float in [-1.0, 1.0]:
		var th := -0.42 if x > 0.0 else PI + 0.42
		var p := head_pt(0.245, th, -0.013)
		var out := (p - _chain_at(head_chain(), 0.245)[0] as Vector3).normalized()
		var b := Rig.aim(Vector3(0, 0, -1), Vector3.UP, out, HEAD_DIR)
		sm.prim("eye", MF.sphere_mesh(0.02, 10), Transform3D(b.scaled(Vector3(1.0, 0.82, 0.75)), p), {hb: 1.0})
		# pálpebra superior
		var lid := head_pt(0.24, th + (-0.12 if x > 0.0 else 0.12), -0.002)
		sm.prim("coat", MF.sphere_mesh(0.022, 8), Transform3D(b.scaled(Vector3(1.15, 0.55, 0.9)), lid), {hb: 1.0}, Color(0.2, 0, 1, 0))
	# orelhas
	for s: String in ["l", "r"]:
		var eb := r.b("ear_" + s)
		var x := -1.0 if s == "l" else 1.0
		var base := r.rest[eb] + Vector3(0, -0.035, 0.0)
		var tip := base + Vector3(x * 0.04, 0.17, -0.02)
		var chain := PackedVector3Array([base, base.lerp(tip, 0.5) + Vector3(x * 0.006, 0, -0.01), tip])
		var rad := func(k: float, th: float) -> Vector2:
			var t := k / 2.0
			var wdt := 0.034 * sin(PI * clampf(t * 0.9 + 0.12, 0.0, 1.0)) * (1.0 - t * 0.55)
			var dep := (0.022 if sin(th) < 0.0 else 0.008) * (1.0 - t * 0.8)
			return Vector2(wdt, dep)
		var lat := Vector3(1, 0, 0.25 * x).normalized()
		_loft(sm, "coat", chain, 0.0, 2.0, 9, 10, rad,
			func(_k: float) -> Dictionary: return {eb: 1.0, hb: 0.0},
			func(_p: Vector3, k: float, th: float) -> Color: return Color(0.25 * k + (0.45 if sin(th) > 0.0 else 0.0), 0, 1, 0), false, false, lat)


static func _neck(sm: SkinMesh) -> void:
	_loft(sm, "coat", neck_chain(), 0.0, 4.0, 30, 30, _neck_rad, _w_neck,
		func(_p: Vector3, _k: float, _th: float) -> Color: return Color(0, 0, 1, 0), true, false)


# ============================================================ crina e cauda
static func _hair_sheet(sm: SkinMesh, P: PackedVector3Array, rows: int, cols: int, wfn: Callable, dens: Callable) -> void:
	sm.grid("mane", P, rows, cols, false, wfn, PackedVector3Array(),
		func(_p: Vector3, r: int, c: int) -> Color: return Color(0, 0, 0, dens.call(float(r) / float(rows - 1), float(c) / float(cols - 1))),
		func(p: Vector3) -> Vector3: return p - Vector3(0, 1.3, p.z))


static func _mane(sm: SkinMesh) -> void:
	# crina caindo para a direita, em duas camadas, e um tufo no alto
	var layers := [[1.3, 0.012, 0.035, 0.07, 1.0], [1.15, 0.03, 0.05, 0.05, 0.85], [-0.55, 0.008, 0.03, 0.0, 0.8]]
	for L: Array in layers:
		var ang: float = L[0]
		var o0: float = L[1]
		var o1: float = L[2]
		var drop: float = L[3]
		var dmax: float = L[4]
		var rows := 9
		var cols := 34
		var P := PackedVector3Array()
		var K := PackedFloat32Array()
		for ri in rows:
			var s := float(ri) / float(rows - 1)
			for ci in cols:
				var k := lerpf(0.55, 4.05, float(ci) / float(cols - 1))
				var len_f := 0.65 + 0.35 * smoothstep(0.6, 1.6, k) * smoothstep(4.1, 3.2, k)
				var th := -PI * 0.5 + ang * s * len_f
				var p := neck_pt(k, th, o0 + (o1 - o0) * s)
				p.y -= drop * s * s * len_f
				P.append(p)
				if ri == 0:
					K.append(k)
		_hair_sheet(sm, P, rows, cols,
			func(_p: Vector3, _r: int, c: int) -> Dictionary: return _w_neck(K[c]),
			func(s: float, c: float) -> float: return dmax * (1.0 - 0.75 * pow(s, 2.5)) * smoothstep(0.0, 0.08, c))
	# topete entre as orelhas, caindo sobre a testa
	var hb := _bi("head")
	var rows := 8
	var cols := 9
	var P := PackedVector3Array()
	for ri in rows:
		var s := float(ri) / float(rows - 1)
		for ci in cols:
			var a := (float(ci) / float(cols - 1) - 0.5) * 2.0
			var k := -0.02 + s * 0.3
			var th := -PI * 0.5 + a * (0.35 + 0.25 * s)
			P.append(head_pt(k, th, 0.006 + 0.012 * (1.0 - s)))
	_hair_sheet(sm, P, rows, cols, func(_p: Vector3, r: int, _c: int) -> Dictionary: return {hb: 1.0} if r > 1 else {hb: 0.7, _bi("neck3"): 0.3},
		func(s: float, c: float) -> float: return 0.95 * (1.0 - 0.8 * pow(s, 2.0)) * (1.0 - 0.6 * pow(absf(c - 0.5) * 2.0, 3.0)))


static func tail_chain() -> PackedVector3Array:
	var r := _rig()
	var t4 := r.rest[r.b("tail4")]
	# o sabugo termina em tail4; a crina da cauda desce até perto dos boletos
	return PackedVector3Array([r.rest[r.b("tail1")], r.rest[r.b("tail2")], r.rest[r.b("tail3")], t4, t4 + Vector3(0, -0.3, 0.03), t4 + Vector3(0, -0.6, 0.035)])


static func _w_tail(k: float) -> Dictionary:
	var r := _rig()
	return _w_chain(k, [[-0.4, r.b("pelvis")], [0.0, r.b("tail1")], [1.0, r.b("tail2")], [2.0, r.b("tail3")], [3.0, r.b("tail4")]], 0.3)


static func _tail(sm: SkinMesh) -> void:
	var chain := tail_chain()
	# sabugo (raiz da cauda)
	var start := PackedVector3Array([chain[0] + Vector3(0, 0.02, -0.1), chain[0], chain[1], chain[2]])
	var r := _rig()
	_loft(sm, "coat", start, 0.0, 2.3, 10, 10,
		func(k: float, _th: float) -> Vector2: return Vector2(0.05 - 0.008 * k, 0.05 - 0.008 * k),
		func(k: float) -> Dictionary: return _w_chain(k, [[0.0, r.b("pelvis")], [1.0, r.b("tail1")], [2.0, r.b("tail2")]], 0.3),
		func(_p: Vector3, _k: float, _th: float) -> Color: return Color(0.4, 0, 1, 0), false, true)
	# mechas: várias lâminas em volta do eixo, abrindo para baixo
	var n_sheets := 7
	for i in n_sheets:
		var phi := PI * float(i) / float(n_sheets)
		var rows := 26
		var cols := 8
		var P := PackedVector3Array()
		var K := PackedFloat32Array()
		for ri in rows:
			var s := float(ri) / float(rows - 1)
			var k := lerpf(0.15, 5.0, s)
			var cd := _chain_at(chain, k)
			var c: Vector3 = cd[0]
			var dir: Vector3 = cd[1]
			var u := (Vector3.RIGHT - dir * dir.x).normalized()
			var v := dir.cross(u)
			var ax := u * cos(phi) + v * sin(phi)
			# cheia logo abaixo do sabugo, afinando um pouco nas pontas
			var wdt := 0.04 + 0.085 * smoothstep(0.0, 0.45, s) - 0.03 * smoothstep(0.8, 1.0, s)
			# leve ondulação das mechas, diferente em cada lâmina
			c += u * 0.012 * sin(s * 9.0 + float(i) * 1.7) * s
			K.append(k)
			for ci in cols:
				var a := (float(ci) / float(cols - 1) - 0.5) * 2.0
				# leve volume: as bordas curvam para trás
				P.append(c + ax * a * wdt + (v * cos(phi) - u * sin(phi)) * 0.03 * a * a + Vector3(0, 0, 0.012 * float(i % 2)))
		_hair_sheet(sm, P, rows, cols,
			func(_p: Vector3, row: int, _c: int) -> Dictionary: return _w_tail(K[row]),
			func(s: float, c: float) -> float: return (1.0 - 0.5 * smoothstep(0.72, 1.0, s)) * (1.0 - 0.6 * pow(absf(c - 0.5) * 2.0, 2.0)) * smoothstep(0.0, 0.04, s))


# ============================================================ arreios
const SEAT_Z := -0.16


static func seat_point() -> Vector3:
	return body_pt(SEAT_Z, PI * 0.5, _seat_off(SEAT_Z, 0.0) + 0.012)


static func _seat_off(z: float, a: float) -> float:
	var aa := absf(a)
	var base := 0.032 + 0.022 * (1.0 - aa * aa)
	var pommel := 0.09 * _g(z + 0.36, 0.045) * (1.0 - 0.55 * aa * aa)
	var cantle := 0.085 * _g(z - 0.03, 0.03) * (1.0 - 0.4 * aa * aa)
	var edge := smoothstep(-0.47, -0.42, z) * smoothstep(0.12, 0.07, z)
	return 0.02 + (base - 0.02) * edge + pommel + cantle


static func _patch(sm: SkinMesh, slot: String, rows: int, cols: int, pt: Callable, cfn := Callable()) -> PackedVector3Array:
	var P := PackedVector3Array()
	var B := []
	for ri in rows:
		for ci in cols:
			var res: Array = pt.call(float(ri) / float(rows - 1), float(ci) / float(cols - 1))
			P.append(res[0])
			B.append(res[1])
	var cf := cfn if cfn.is_valid() else func(_p: Vector3, _r: int, _c: int) -> Color: return Color(0, 0, 0, 1)
	sm.grid(slot, P, rows, cols, false, func(_p: Vector3, r: int, c: int) -> Dictionary: return w_body(B[r * cols + c]), PackedVector3Array(), cf,
		func(p: Vector3) -> Vector3: return p - Vector3(0, 1.2, p.z))
	return P


static func _tack(sm: SkinMesh) -> void:
	var top := PI * 0.5
	# manta
	_patch(sm, "blanket", 12, 22, func(u: float, v: float) -> Array:
		var z := lerpf(-0.5, 0.17, u)
		var th := top + (v - 0.5) * 2.3
		return [body_pt(z, th, 0.012 + 0.008 * pow(absf(v - 0.5) * 2.0, 2.0)), body_pt(z, th)])
	# saia da sela (cantos arredondados)
	_patch(sm, "saddle", 12, 20, func(u: float, v: float) -> Array:
		var a := (v - 0.5) * 2.0
		var shrink := 0.22 * pow(smoothstep(0.55, 1.0, absf(a)), 2.0)
		var z := lerpf(-0.42 + shrink * 0.4, 0.1 - shrink * 0.3, u)
		var th := top + a * 0.98
		return [body_pt(z, th, 0.026), body_pt(z, th)])
	# assento, santo-antônio e patilha
	_patch(sm, "saddle", 34, 18, func(u: float, v: float) -> Array:
		var a := (v - 0.5) * 2.0
		var z := lerpf(-0.47, 0.12, u)
		var th := top + a * 0.62
		return [body_pt(z, th, _seat_off(z, a)), body_pt(z, th)])
	# chifre da sela
	var horn_base := body_pt(-0.37, top, _seat_off(-0.37, 0.0) - 0.005)
	var wb := w_body(body_pt(-0.37, top))
	sm.prim("saddle", MF.cyl_mesh(0.022, 0.03, 0.07, 10), MF.xf(horn_base + Vector3(0, 0.035, -0.008), Vector3(-0.2, 0, 0)), wb)
	sm.prim("saddle", MF.cyl_mesh(0.05, 0.045, 0.016, 14), MF.xf(horn_base + Vector3(0, 0.075, -0.016), Vector3(-0.2, 0, 0)), wb)
	# barrigueira
	_patch(sm, "cinch", 3, 30, func(u: float, v: float) -> Array:
		var z := -0.31 + (u - 0.5) * 0.06
		var th := top + 0.92 + v * (TAU - 1.84)
		return [body_pt(z, th, 0.014), body_pt(z, th)])
	# loros, abas e estribos
	for x: float in [-1.0, 1.0]:
		var th_e := top - x * 0.6
		var stir := Vector3(x * 0.38, 0.955, -0.2)
		_patch(sm, "saddle", 10, 5, func(u: float, v: float) -> Array:
			var zt := lerpf(-0.27, -0.08, v)
			var p0 := body_pt(zt, th_e, 0.034)
			var wdt := lerpf(0.19, 0.07, pow(u, 1.5)) * (0.75 + 0.25 * sin(PI * u))
			var p1 := stir + Vector3(0, 0.15, (v - 0.5) * wdt)
			var p := p0.lerp(p1, u) + Vector3(x * 0.045 * sin(PI * u), 0, 0)
			if u > 0.25:
				p.z = lerpf(p.z, stir.z + (v - 0.5) * wdt, smoothstep(0.25, 0.7, u))
			return [p, body_pt(lerpf(-0.27, -0.08, v), th_e)])
		var ws := w_body(body_pt(-0.2, th_e))
		var m_tread := MF.box_mesh(Vector3(0.12, 0.022, 0.075))
		sm.prim("stirrup", m_tread, MF.xf(stir), ws)
		for sx: float in [-1.0, 1.0]:
			sm.prim("stirrup", MF.box_mesh(Vector3(0.02, 0.13, 0.05)), MF.xf(stir + Vector3(sx * 0.058, 0.062, 0), Vector3(0, 0, -sx * 0.12)), ws)
		sm.prim("stirrup", MF.box_mesh(Vector3(0.09, 0.022, 0.045)), MF.xf(stir + Vector3(0, 0.13, 0)), ws)
		# alforjes atrás da patilha
		_patch(sm, "bags", 9, 10, func(u: float, v: float) -> Array:
			var z := lerpf(0.1, 0.36, v)
			var th := top - x * lerpf(0.55, 1.35, u)
			var bulge := 0.05 * pow(sin(PI * u), 0.6) * pow(sin(PI * v), 0.6)
			var p := body_pt(z, th, 0.02 + bulge)
			return [p, body_pt(z, th)])
	# cobertor enrolado atrás da sela
	var roll_c := body_pt(0.15, top, 0.075)
	var wr := w_body(body_pt(0.15, top))
	sm.prim("bedroll", MF.cyl_mesh(0.07, 0.07, 0.62, 14), MF.xf(roll_c, Vector3(0, 0, PI * 0.5)), wr)
	for sx: float in [-0.2, 0.2]:
		sm.prim("tack", MF.cyl_mesh(0.074, 0.074, 0.025, 14), MF.xf(roll_c + Vector3(sx, 0, 0), Vector3(0, 0, PI * 0.5)), wr)
	_bridle(sm)


static func _head_strap(sm: SkinMesh, path: Array, width: float, infl := 0.005) -> void:
	var hb := _bi("head")
	var pts := PackedVector3Array()
	var nrms := PackedVector3Array()
	var wts := []
	for kt: Vector2 in path:
		var p := head_pt(kt.x, kt.y, infl)
		var c: Vector3 = _chain_at(head_chain(), kt.x)[0]
		pts.append(p)
		nrms.append((p - c).normalized())
		wts.append({hb: 1.0})
	_strap(sm, "tack", pts, nrms, width, wts)


static func bit_point(x: float) -> Vector3:
	return head_pt(0.875, 0.32 if x > 0.0 else PI - 0.32, 0.006)


static func _bridle(sm: SkinMesh, driving := false) -> void:
	var hb := _bi("head")
	for x: float in [-1.0, 1.0]:
		var path := []
		for i in 14:
			var t := float(i) / 13.0
			var k := lerpf(0.035, 0.86, t)
			var th := lerpf(-PI * 0.5 + 0.15, 0.18, smoothstep(0.0, 0.18, t))
			path.append(Vector2(k, th if x > 0.0 else PI - th))
		_head_strap(sm, path, 0.022)
	# testeira, focinheira e afogador
	var brow := []
	var nose := []
	var throat := []
	for i in 16:
		var t := float(i) / 15.0
		brow.append(Vector2(0.09, lerpf(-0.25, -PI + 0.25, t)))
		throat.append(Vector2(0.06 + 0.04 * sin(PI * t), lerpf(0.0, PI, t)))
	for i in 33:
		nose.append(Vector2(0.66, TAU * float(i) / 32.0))
	_head_strap(sm, brow, 0.02)
	_head_strap(sm, nose, 0.026, 0.006)
	_head_strap(sm, throat, 0.016)
	# argolas do freio e rédeas
	var r := _rig()
	var horn := body_pt(-0.37, PI * 0.5, _seat_off(-0.37, 0.0) + 0.02)
	for x: float in [-1.0, 1.0]:
		var bp := bit_point(x)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.017
		ring.outer_radius = 0.024
		ring.rings = 12
		ring.ring_segments = 6
		sm.prim("metal", ring, MF.xf(bp + Vector3(x * 0.006, 0, 0), Vector3(0, 0, PI * 0.5)), {hb: 1.0})
		var pts := PackedVector3Array()
		var wts := []
		pts.append(bp + Vector3(x * 0.01, -0.012, 0))
		wts.append({hb: 1.0})
		# a rédea sobe pelo pescoço, um pouco frouxa
		var ks := [3.7, 3.3, 2.8, 2.2, 1.6, 1.1, 0.6]
		for i in ks.size():
			var k: float = ks[i]
			var sag := sin(PI * float(i + 1) / 8.0)
			var th := (-0.45 + 0.35 * sag) if x > 0.0 else PI + 0.45 - 0.35 * sag
			var p := neck_pt(k, th, 0.015 + 0.01 * sag)
			p.y -= 0.03 * sag
			pts.append(p)
			wts.append(_w_neck(k))
		if driving:
			pts.append(terret_point(x))
		else:
			pts.append(horn + Vector3(x * 0.035, -0.01, 0.0))
		wts.append(w_body(body_pt(-0.37, PI * 0.5)))
		# suaviza a curva
		var sm_pts := PackedVector3Array()
		var sm_w := []
		for i in pts.size() - 1:
			for j in 3:
				var t := float(j) / 3.0
				sm_pts.append(pts[i].lerp(pts[i + 1], t))
				sm_w.append(wts[i] if t < 0.5 else wts[i + 1])
		sm_pts.append(pts[pts.size() - 1])
		sm_w.append(wts[wts.size() - 1])
		_tube(sm, "tack", sm_pts, 0.0065, sm_w)
	# protetor do freio (barbela)
	var chin := PackedVector3Array()
	var cn := PackedVector3Array()
	var cw := []
	for i in 9:
		var t := float(i) / 8.0
		var th := lerpf(0.32, PI - 0.32, t)
		var p := head_pt(0.875, th, 0.006)
		chin.append(p)
		cn.append((p - (_chain_at(head_chain(), 0.875)[0] as Vector3)).normalized())
		cw.append({hb: 1.0})
	_strap(sm, "tack", chin, cn, 0.01, cw)
	var _unused := r



# ============================================================ arreio de tração
## Coalheira (colar acolchoado) no pé do pescoço, cangalhas de madeira com
## bolas de latão, tirantes ao longo do corpo até o balancim atrás do cavalo,
## selote com passadores das rédeas, barrigueira, retranca em volta da garupa
## e antolhos no cabeçado.
const TRACE_END_Z := 1.5


## Ponta do tirante (onde engata no balancim), em espaço do modelo.
static func trace_end(x: float) -> Vector3:
	return Vector3(x * 0.3, 1.02, TRACE_END_Z)


## Passador da rédea em cima do selote.
static func terret_point(x: float) -> Vector3:
	return body_pt(-0.22, PI * 0.5, 0.075) + Vector3(x * 0.055, 0.035, 0)


## Ponto de baixo da coalheira, onde a canga de pescoço se prende.
static func collar_bottom() -> Vector3:
	return _collar_c(PI * 0.5, 0.11)


static func _collar_k(th: float) -> float:
	# inclinado: em cima encosta na cernelha, embaixo desce sobre o peito
	return lerpf(0.55, 0.95, 0.5 + 0.5 * sin(th))


static func _collar_c(th: float, infl: float) -> Vector3:
	return neck_pt(_collar_k(th), th, infl)


static func _harness(sm: SkinMesh) -> void:
	# --- coalheira: tubo acolchoado em anel, mais grosso embaixo
	var ring_n := 36
	var sec_n := 12
	var P := PackedVector3Array()
	var N := PackedVector3Array()
	var W := []
	for si in sec_n + 1:
		var a := TAU * float(si) / float(sec_n)
		for ri in ring_n:
			var th := TAU * float(ri) / float(ring_n)
			var c := _collar_c(th, 0.055)
			var t := (_collar_c(th + 0.05, 0.055) - _collar_c(th - 0.05, 0.055)).normalized()
			var k := _collar_k(th)
			var axis := _chain_at(neck_chain(), k)[1] as Vector3
			var o := (c - (_chain_at(neck_chain(), k)[0] as Vector3))
			o = (o - t * o.dot(t)).normalized()
			var b := t.cross(o).normalized()
			if b.dot(axis) < 0.0:
				b = -b
			var thick := 0.045 + 0.02 * maxf(0.0, sin(th))
			var ln := 0.07 + 0.015 * maxf(0.0, sin(th))
			var d := o * cos(a) * thick + b * sin(a) * ln
			P.append(c + d)
			N.append((o * cos(a) / thick + b * sin(a) / ln).normalized())
			W.append(_w_neck(k))
	sm.grid("collar", P, sec_n + 1, ring_n, true, func(_p: Vector3, r: int, c: int) -> Dictionary: return W[r * ring_n + c], PackedVector3Array(), Callable(), Callable(), N)
	# --- cangalhas: duas varas curvas na frente da coalheira, bolas e argolas
	for x: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		var wts := []
		for i in 11:
			var u := float(i) / 10.0
			var th := lerpf(-PI * 0.5 - 0.5, PI * 0.5 - 0.25, u)
			if x < 0.0:
				th = PI - th
			var k := _collar_k(th)
			var p := _collar_c(th, 0.1)
			p += (_chain_at(neck_chain(), k)[1] as Vector3) * 0.07
			pts.append(p)
			wts.append(_w_neck(k))
		_tube(sm, "hame", pts, 0.016, wts, 7)
		var topk := _collar_k(-PI * 0.5 - 0.5)
		sm.prim("brass", MF.sphere_mesh(0.03, 10), MF.xf(pts[0] + Vector3(0, 0.03, 0.0)), _w_neck(topk))
		# argola dos tirantes (na altura da ponta do ombro)
		var th_t := 0.15 if x > 0.0 else PI - 0.15
		var tp := _collar_c(th_t, 0.12) + (_chain_at(neck_chain(), _collar_k(th_t))[1] as Vector3) * 0.07
		var ring := TorusMesh.new()
		ring.inner_radius = 0.02
		ring.outer_radius = 0.03
		ring.rings = 12
		ring.ring_segments = 6
		sm.prim("brass", ring, MF.xf(tp, Vector3(0, 0, PI * 0.5)), _w_neck(_collar_k(th_t)))
		# --- tirante: da cangalha ao longo do corpo até o balancim
		var tr := PackedVector3Array()
		var tn := PackedVector3Array()
		var tw := []
		tr.append(tp + Vector3(x * 0.01, 0, 0.03))
		tn.append(Vector3(x, 0, 0))
		tw.append(_w_neck(_collar_k(th_t)))
		var side := 0.02 if x > 0.0 else PI - 0.02
		for i in 9:
			var z := lerpf(-0.55, 0.62, float(i) / 8.0)
			var q := body_pt(z, side, 0.03 + 0.012 * sin(PI * float(i) / 8.0))
			q.y = lerpf(tp.y, 1.08, float(i + 1) / 10.0) - 0.035 * sin(PI * float(i + 1) / 10.0)
			tr.append(q)
			tn.append(Vector3(x, 0, 0))
			tw.append(w_body(body_pt(z, side)))
		var last := tr[tr.size() - 1]
		var endp := trace_end(x)
		for i in 5:
			var u := float(i + 1) / 5.0
			var q := last.lerp(endp, u)
			q.y -= 0.03 * sin(PI * u)
			tr.append(q)
			tn.append(Vector3(x, 0.3, 0).normalized())
			tw.append(w_body(body_pt(0.62, side)))
		_strap(sm, "tack", tr, tn, 0.042, tw)
	# --- selote (com almofadas) e barrigueira
	var top := PI * 0.5
	_patch(sm, "tack", 8, 12, func(u: float, v: float) -> Array:
		var z := lerpf(-0.31, -0.13, u)
		var th := top + (v - 0.5) * 1.5
		var pad := 0.03 + 0.03 * pow(sin(PI * u), 0.5) * (1.0 - pow(absf(v - 0.5) * 2.0, 4.0))
		return [body_pt(z, th, pad), body_pt(z, th)])
	_patch(sm, "cinch", 3, 30, func(u: float, v: float) -> Array:
		var z := -0.22 + (u - 0.5) * 0.07
		var th := top + 0.7 + v * (TAU - 1.4)
		return [body_pt(z, th, 0.012), body_pt(z, th)])
	var wpad := w_body(body_pt(-0.22, top))
	for x: float in [-1.0, 1.0]:
		var tring := TorusMesh.new()
		tring.inner_radius = 0.022
		tring.outer_radius = 0.03
		tring.rings = 12
		tring.ring_segments = 6
		sm.prim("brass", tring, MF.xf(terret_point(x) + Vector3(0, 0.01, 0), Vector3(0, PI * 0.5, 0)), wpad)
	# --- retranca: correia sobre a garupa e em volta das nádegas
	_patch(sm, "tack", 3, 26, func(u: float, v: float) -> Array:
		var z := 0.5 + (u - 0.5) * 0.05
		var th := top + (v - 0.5) * 2.6
		return [body_pt(z, th, 0.012), body_pt(z, th)])
	var br := PackedVector3Array()
	var bn := PackedVector3Array()
	var bw := []
	var lvl := -0.3
	for i in 25:
		var a := PI * float(i) / 24.0        # 0 = lado direito, PI = esquerdo
		var q: Vector3
		var nq: Vector3
		var zz := 0.5 + 0.38 * sin(a)
		var thq := lvl if a < PI * 0.5 else PI - lvl
		q = body_pt(minf(zz, 0.86), thq, 0.03)
		if zz > 0.86:
			q.z += (zz - 0.86) * 1.6
			q.x *= 1.0 - (zz - 0.86) * 4.0
		nq = Vector3(cos(a), 0, sin(a) * 1.3).normalized()
		br.append(q)
		bn.append(nq)
		bw.append(w_body(body_pt(minf(zz, 0.86), thq)))
	_strap(sm, "tack", br, bn, 0.055, bw)
	# alças que ligam a retranca à correia da garupa
	for x: float in [-1.0, 1.0]:
		var sp := PackedVector3Array()
		var sn := PackedVector3Array()
		var sw := []
		for i in 6:
			var u := float(i) / 5.0
			var th := lerpf(top - 1.25, lvl, u) if x > 0.0 else lerpf(top + 1.25, PI - lvl, u)
			var z := lerpf(0.5, 0.55, u)
			var q := body_pt(z, th, 0.014)
			sp.append(q)
			sn.append((q - Vector3(0, 1.25, z)).normalized())
			sw.append(w_body(body_pt(z, th)))
		_strap(sm, "tack", sp, sn, 0.028, sw)
	# --- antolhos
	var hb := _bi("head")
	for x: float in [-1.0, 1.0]:
		var th := -0.5 if x > 0.0 else PI + 0.5
		var p := head_pt(0.25, th, 0.045)
		var out := (p - _chain_at(head_chain(), 0.25)[0] as Vector3).normalized()
		var b := Rig.aim(Vector3(0, 0, -1), Vector3.UP, out, HEAD_DIR)
		sm.prim("tack", MF.box_mesh(Vector3(0.012, 0.085, 0.11)), Transform3D(b, p), {hb: 1.0})
		_head_strap(sm, [Vector2(0.06, th - 0.4 * x), Vector2(0.16, th - 0.1 * x), Vector2(0.24, th)], 0.016, 0.01)
	_bridle(sm, true)


# ============================================================ montagem
static func build(o: Dictionary) -> ArrayMesh:
	var key := str(o)
	if _cache.has(key):
		return _cache[key]
	var sm := SkinMesh.new()
	_body(sm)
	_neck(sm)
	_head(sm)
	for i in 4:
		_leg(sm, HorseRig.LEGS[i], i)
	_mane(sm)
	_tail(sm)
	if o.get("saddle", false):
		_tack(sm)
	elif o.get("harness", false):
		_harness(sm)
	var m := sm.build(AABB_H)
	_cache[key] = m
	return m
