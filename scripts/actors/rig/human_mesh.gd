class_name HumanMesh
extends RefCounted
## Malhas do personagem, geradas por código e ligadas ao esqueleto de
## HumanRig. São três peças (corpo e roupas, cabeça, chapéu), guardadas em
## cache por combinação de opções e partilhadas entre os personagens; as cores
## ficam nos materiais de cada personagem.

const HEAD_C := Vector3(0, 1.685, -0.02)     # centro da cabeça (espaço do modelo)
const SEAM_MID := -0.0577                       # linha da boca (coordenadas da cabeça)
const AABB_H := AABB(Vector3(-1.3, -0.3, -1.3), Vector3(2.6, 2.6, 2.6))

static var _cache := {}

# tabela do tronco: y, meia largura, profundidade frente, profundidade costas, z do centro
const TORSO := [
	[0.84, 0.15, 0.082, 0.098, 0.012],
	[0.88, 0.165, 0.092, 0.11, 0.01],
	[0.93, 0.17, 0.1, 0.115, 0.006],
	[0.98, 0.164, 0.1, 0.106, 0.004],
	[1.03, 0.154, 0.098, 0.094, 0.0],
	[1.1, 0.152, 0.103, 0.093, 0.0],
	[1.18, 0.158, 0.11, 0.098, 0.0],
	[1.26, 0.17, 0.117, 0.104, 0.0],
	[1.33, 0.18, 0.12, 0.108, 0.0],
	[1.39, 0.182, 0.113, 0.108, 0.002],
	[1.43, 0.176, 0.098, 0.098, 0.005],
	[1.465, 0.138, 0.08, 0.082, 0.008],
	[1.49, 0.095, 0.066, 0.068, 0.01],
	[1.515, 0.066, 0.058, 0.058, 0.01],
]

# perfil do braço: distância ao longo do braço a partir do ombro, raio lateral, raio frente-trás
const ARM := [
	[-0.036, 0.012, 0.016], [-0.03, 0.03, 0.034], [-0.02, 0.043, 0.046], [-0.006, 0.051, 0.052],
	[0.03, 0.055, 0.054], [0.09, 0.052, 0.05], [0.16, 0.05, 0.05], [0.24, 0.045, 0.044],
	[0.287, 0.041, 0.043], [0.33, 0.043, 0.041], [0.4, 0.04, 0.035], [0.48, 0.033, 0.028],
	[0.54, 0.027, 0.022], [0.556, 0.026, 0.021],
]

# perfil da perna (calça): distância a partir do quadril e raio
const LEG := [
	[-0.07, 0.083], [0.0, 0.088], [0.08, 0.084], [0.2, 0.075], [0.33, 0.063], [0.43, 0.058],
	[0.5, 0.06], [0.6, 0.063], [0.7, 0.06], [0.76, 0.062], [0.8, 0.066], [0.83, 0.07],
]


static func _lerp_table(tab: Array, x: float, col: int) -> float:
	if x <= float(tab[0][0]):
		return tab[0][col]
	for i in tab.size() - 1:
		var a: Array = tab[i]
		var b: Array = tab[i + 1]
		if x <= float(b[0]):
			var t := (x - float(a[0])) / (float(b[0]) - float(a[0]))
			t = t * t * (3.0 - 2.0 * t)
			return lerpf(a[col], b[col], t)
	return tab[tab.size() - 1][col]


# ============================================================ tronco
static func torso_dims(y: float, o: Dictionary) -> Array:
	var hw := _lerp_table(TORSO, y, 1)
	var df := _lerp_table(TORSO, y, 2)
	var db := _lerp_table(TORSO, y, 3)
	var cz := _lerp_table(TORSO, y, 4)
	if o.get("female", false):
		hw -= 0.024 * smoothstep(1.3, 1.4, y) * (1.0 - smoothstep(1.47, 1.5, y))
		hw -= 0.02 * exp(-pow((y - 1.07) / 0.06, 2.0))
		hw += 0.012 * exp(-pow((y - 0.93) / 0.06, 2.0))
		df -= 0.01 * smoothstep(1.2, 1.4, y)
	if int(o.get("build", 0)) == 1:
		var belly := exp(-pow((y - 1.1) / 0.09, 2.0))
		df += 0.045 * belly
		hw += 0.02 * belly
		db += 0.01 * belly
	elif int(o.get("build", 0)) == 2:
		# magro: cintura e peito mais finos, ombros quase iguais
		var mid := smoothstep(0.85, 1.0, y) * (1.0 - smoothstep(1.32, 1.45, y))
		hw -= 0.016 * mid
		df -= 0.014 * mid
		db -= 0.006 * mid
	return [hw, df, db, cz]


static func torso_pt(y: float, th: float, infl: float, o: Dictionary) -> Vector3:
	var d := torso_dims(y, o)
	var hw: float = float(d[0]) + infl
	var df: float = float(d[1]) + infl
	var db: float = float(d[2]) + infl
	var c := cos(th)
	var s := sin(th)
	var e := 0.8
	var x := hw * signf(c) * pow(absf(c), e)
	var z: float = float(d[3]) - signf(s) * pow(absf(s), e) * (df if s > 0.0 else db)
	var ax := absf(x)
	if s > 0.0:
		if o.get("female", false):
			z -= 0.042 * exp(-pow((ax - 0.083) / 0.045, 2.0) - pow((y - 1.29) / 0.05, 2.0))
		else:
			z -= 0.008 * exp(-pow((ax - 0.075) / 0.05, 2.0) - pow((y - 1.32) / 0.045, 2.0))
	else:
		z += 0.008 * exp(-pow((ax - 0.09) / 0.04, 2.0) - pow((y - 1.36) / 0.05, 2.0))
		z -= 0.005 * exp(-pow(x / 0.016, 2.0)) * smoothstep(1.02, 1.1, y) * (1.0 - smoothstep(1.4, 1.46, y))
	return Vector3(x, y, z)


## Pesos de um ponto do tronco (com ombros e virilha).
static func w_torso(p: Vector3) -> Dictionary:
	var r := HumanRig.rig()
	var y := p.y
	var ax := absf(p.x)
	var s := "_l" if p.x < 0.0 else "_r"
	var wh := 1.0 - smoothstep(1.02, 1.16, y)
	var wc := smoothstep(1.2, 1.33, y)
	var ws := maxf(0.0, 1.0 - wh - wc)
	var wn := smoothstep(1.47, 1.53, y) * (1.0 - smoothstep(0.05, 0.09, ax)) * 0.7
	var wcl := smoothstep(0.07, 0.15, ax) * smoothstep(1.37, 1.46, y) * 0.45
	var wua := smoothstep(0.14, 0.195, ax) * smoothstep(1.3, 1.43, y) * 0.55
	var wt := smoothstep(0.96, 0.84, y) * 0.85
	var rest := maxf(0.0, 1.0 - wn - wcl - wua - wt)
	var w := {}
	w[r.b("hips")] = wh * rest
	w[r.b("spine")] = ws * rest
	w[r.b("chest")] = wc * rest
	if wn > 0.0:
		w[r.b("neck")] = wn
	if wcl > 0.0:
		w[r.b("clav" + s)] = wcl
	if wua > 0.0:
		w[r.b("upperarm" + s)] = wua
	if wt > 0.0:
		var share := clampf(0.5 - 0.5 * p.x / 0.07, 0.0, 1.0)
		w[r.b("thigh_l")] = wt * share
		w[r.b("thigh_r")] = wt * (1.0 - share)
	return w


## Saia do sobretudo ou do vestido: quadril em cima, ossos da saia embaixo.
static func w_skirt(p: Vector3, top: float, bottom: float) -> Dictionary:
	var r := HumanRig.rig()
	var wh := smoothstep(bottom, top, p.y)
	var th := atan2(-p.z, p.x)
	var w := {}
	var parts := [["skirt_f_r", PI * 0.25], ["skirt_f_l", PI * 0.75], ["skirt_b_l", PI * 1.25], ["skirt_b_r", PI * 1.75]]
	var tot := 0.0
	var ws: Array[float] = []
	for pr: Array in parts:
		var k := maxf(0.0, cos(th - float(pr[1])))
		k = k * k
		ws.append(k)
		tot += k
	for i in 4:
		w[r.b(parts[i][0])] = (1.0 - wh) * ws[i] / maxf(tot, 0.001)
	if p.y > 0.9:
		var t := w_torso(Vector3(p.x, maxf(p.y, 0.97), p.z))
		for k: int in t:
			w[k] = float(w.get(k, 0.0)) + float(t[k]) * wh
	else:
		w[r.b("hips")] = float(w.get(r.b("hips"), 0.0)) + wh
	return w


## Camada do tronco: linhas de y0 a y1, colunas entre os ângulos dados por
## range_fn(y) -> Vector2 (ou volta completa se wrap).
static func _torso_layer(sm: SkinMesh, slot: String, o: Dictionary, ys: PackedFloat32Array, cols: int, wrap: bool, infl_fn: Callable, range_fn := Callable(), wfn := Callable(), cfn := Callable()) -> void:
	var P := PackedVector3Array()
	var C := PackedVector3Array()
	for y in ys:
		var a := 0.0
		var b := TAU
		if not wrap:
			var rg: Vector2 = range_fn.call(y)
			a = rg.x
			b = rg.y
		for c in cols:
			var th := lerpf(a, b, float(c) / float(cols if wrap else cols - 1))
			var infl: float = infl_fn.call(y, th)
			P.append(torso_pt(y, th, infl, o))
		var d := torso_dims(y, o)
		C.append(Vector3(0, y, float(d[3])))
	sm.grid(slot, P, ys.size(), cols, wrap, wfn if wfn.is_valid() else func(p: Vector3, _r: int, _c: int) -> Dictionary: return w_torso(p), C, cfn)


static func _ys(a: float, b: float, n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in n:
		out.append(lerpf(a, b, float(i) / float(n - 1)))
	return out


# ============================================================ membros
## Tubo ao longo de uma cadeia de pontos. prof: [[dist, rx, rz]...].
## lat: eixo lateral de referência. wfn(dist) -> Dictionary
static func _limb(sm: SkinMesh, slot: String, chain: PackedVector3Array, lat: Vector3, d0: float, d1: float, rows: int, cols: int, rad_fn: Callable, wfn: Callable, close_top := false, close_bot := false) -> void:
	var seg_len := PackedFloat32Array()
	var tot := 0.0
	for i in chain.size() - 1:
		seg_len.append(chain[i].distance_to(chain[i + 1]))
		tot += seg_len[i]
	var P := PackedVector3Array()
	var C := PackedVector3Array()
	var D := PackedFloat32Array()
	for ri in rows:
		var d := lerpf(d0, d1, float(ri) / float(rows - 1))
		# ponto e direção na cadeia
		var acc := 0.0
		var seg := 0
		while seg < seg_len.size() - 1 and d > acc + seg_len[seg]:
			acc += seg_len[seg]
			seg += 1
		var t := (d - acc) / seg_len[seg]
		var a := chain[seg]
		var b := chain[seg + 1]
		var dir := (b - a).normalized()
		# suaviza a direção perto das juntas
		if seg > 0 and t < 0.15:
			var pd := (chain[seg] - chain[seg - 1]).normalized()
			dir = pd.lerp(dir, 0.5 + t / 0.3).normalized()
		elif seg < seg_len.size() - 1 and t > 0.85:
			var nd := (chain[seg + 2] - chain[seg + 1]).normalized()
			dir = dir.lerp(nd, (t - 0.85) / 0.3).normalized()
		var c := a + (b - a) * t
		var u := (lat - dir * lat.dot(dir)).normalized()
		var v := dir.cross(u)
		for ci in cols:
			var th := TAU * float(ci) / float(cols)
			var rr: Vector2 = rad_fn.call(d, th)
			P.append(c + u * cos(th) * rr.x + v * sin(th) * rr.y)
		C.append(c)
		D.append(d)
	sm.grid(slot, P, rows, cols, true, func(_p: Vector3, r: int, _c: int) -> Dictionary: return wfn.call(D[r]), C)
	if close_top:
		var ring := PackedVector3Array()
		for ci in cols:
			ring.append(P[ci])
		sm.cap(slot, ring, C[0], (C[0] - C[1]).normalized(), wfn.call(D[0]))
	if close_bot:
		var ring := PackedVector3Array()
		for ci in cols:
			ring.append(P[(rows - 1) * cols + ci])
		sm.cap(slot, ring, C[rows - 1], (C[rows - 1] - C[rows - 2]).normalized(), wfn.call(D[rows - 1]))


static func _arm_chain(x: float) -> PackedVector3Array:
	var r := HumanRig.rig()
	var s := "_l" if x < 0.0 else "_r"
	var sh := r.rest[r.b("upperarm" + s)]
	var el := r.rest[r.b("forearm" + s)]
	var wr := r.rest[r.b("hand" + s)]
	var up := sh + (sh - el).normalized() * 0.07 + Vector3(x * 0.012, 0, 0)
	return PackedVector3Array([up, sh, el, wr, wr + (wr - el).normalized() * 0.05])


static func w_arm(d: float, s: String) -> Dictionary:
	var r := HumanRig.rig()
	var ua := r.b("upperarm" + s)
	var fa := r.b("forearm" + s)
	var w := {}
	var dd := d - 0.07   # distância a partir do ombro
	var wcl := 0.35 * smoothstep(0.0, -0.06, dd)
	var wf := smoothstep(0.287 - 0.045, 0.287 + 0.04, dd)
	var wh := smoothstep(0.545, 0.575, dd)
	w[r.b("clav" + s)] = wcl
	w[ua] = (1.0 - wf) * (1.0 - wcl)
	w[fa] = wf * (1.0 - wh)
	if wh > 0.0:
		w[r.b("hand" + s)] = wh
	return w


static func _arm_radius(d: float, th: float, add: float, x: float) -> Vector2:
	var dd := d - 0.07
	var rx := _lerp_table(ARM, dd, 1) + add
	var rz := _lerp_table(ARM, dd, 2) + add
	# bíceps um pouco à frente, tríceps atrás
	var bump := 0.004 * exp(-pow((dd - 0.15) / 0.06, 2.0)) * maxf(0.0, -sin(th))
	return Vector2(rx, rz + bump) * (1.0 + 0.0 * x)


static func _leg_chain(x: float) -> PackedVector3Array:
	var r := HumanRig.rig()
	var s := "_l" if x < 0.0 else "_r"
	var h := r.rest[r.b("thigh" + s)]
	var k := r.rest[r.b("shin" + s)]
	var a := r.rest[r.b("foot" + s)]
	return PackedVector3Array([h + Vector3(0, 0.08, 0), h, k, a])


static func w_leg(d: float, s: String) -> Dictionary:
	var r := HumanRig.rig()
	var dd := d - 0.08
	var w := {}
	var whp := 0.65 * smoothstep(0.07, -0.07, dd)
	var ws := smoothstep(0.43 - 0.05, 0.43 + 0.05, dd)
	var wf := 0.25 * smoothstep(0.8, 0.84, dd)
	w[r.b("hips")] = whp
	w[r.b("thigh" + s)] = (1.0 - ws) * (1.0 - whp)
	w[r.b("shin" + s)] = ws * (1.0 - wf)
	if wf > 0.0:
		w[r.b("foot" + s)] = wf
	return w


# ============================================================ mãos
static func _hand(sm: SkinMesh, x: float, glove := false) -> void:
	var r := HumanRig.rig()
	var s := "_l" if x < 0.0 else "_r"
	var slot := "gloves" if glove else "skin"
	var wr := r.rest[r.b("hand" + s)]
	var hb := r.b("hand" + s)
	var fb := r.b("fingers" + s)
	var tb := r.b("fingertips" + s)
	var thb := r.b("thumb" + s)
	var palm := -x    # sinal da direção da palma (para o centro do corpo)
	# palma
	var prof := [[0.03, 0.024, 0.016], [0.0, 0.029, 0.017], [-0.03, 0.037, 0.0165], [-0.06, 0.042, 0.015], [-0.085, 0.043, 0.0142], [-0.1, 0.039, 0.012]]
	var P := PackedVector3Array()
	var C := PackedVector3Array()
	var cols := 16
	for pr: Array in prof:
		var y: float = pr[0]
		var c := wr + Vector3(0, y, -0.002)
		for ci in cols:
			var th := TAU * float(ci) / float(cols)
			var t := float(pr[2]) * cos(th)
			# eminência tenar (lado da palma, perto do polegar)
			if t * palm > 0.0:
				t += palm * 0.006 * exp(-pow((y + 0.035) / 0.025, 2.0)) * maxf(0.0, -sin(th))
			P.append(c + Vector3(t, 0, float(pr[1]) * sin(th)))
		C.append(c)
	sm.grid(slot, P, prof.size(), cols, true, func(p: Vector3, _rr: int, _c: int) -> Dictionary:
		var k := smoothstep(wr.y - 0.075, wr.y - 0.1, p.y)
		var kf := smoothstep(wr.y + 0.01, wr.y + 0.035, p.y)
		var w := {hb: 1.0 - k, fb: k}
		if kf > 0.0:
			w[r.b("forearm" + s)] = kf
		return w, C)
	# dedos: indicador (frente) até o mínimo (trás)
	var fz := [-0.029, -0.0095, 0.0095, 0.027]
	var flen := [0.08, 0.088, 0.083, 0.064]
	var frad := [0.0094, 0.0098, 0.0093, 0.0082]
	for i in 4:
		var base := wr + Vector3(0, -0.09 - (0.004 if i == 1 else 0.0), float(fz[i]) - 0.002)
		var dir := Vector3(0, -1, float(fz[i]) * 0.9).normalized()
		var L: float = flen[i]
		var R: float = frad[i]
		var chain := PackedVector3Array([base + Vector3(0, 0.012, 0), base, base + dir * L])
		_limb(sm, slot, chain, Vector3(1, 0, 0), 0.0, L + 0.012, 9, 8,
			func(d: float, _th: float) -> Vector2:
				var dd := d - 0.012
				var k := R * (1.0 - 0.25 * clampf(dd / L, 0.0, 1.0))
				if dd > L - 0.008:
					k *= sqrt(maxf(0.0, 1.0 - pow((dd - (L - 0.008)) / 0.0085, 2.0)))
				# nós dos dedos
				k *= 1.0 + 0.08 * exp(-pow((dd - L * 0.45) / 0.006, 2.0))
				return Vector2(k * 0.95, k),
			func(d: float) -> Dictionary:
				var dd := d - 0.012
				var wt := smoothstep(L * 0.38, L * 0.52, dd)
				var wh := smoothstep(0.006, -0.008, dd)
				return {hb: wh, fb: (1.0 - wt) * (1.0 - wh), tb: wt})
	# polegar
	var tbase := r.rest[thb] + Vector3(palm * 0.004, 0.004, 0.004)
	var tdir := Vector3(palm * 0.3, -0.62, -0.72).normalized()
	var tchain := PackedVector3Array([tbase - tdir * 0.02, tbase, tbase + tdir * 0.07])
	_limb(sm, slot, tchain, Vector3(0, 1, 0), 0.0, 0.088, 9, 8,
		func(d: float, _th: float) -> Vector2:
			var dd := d - 0.02
			var k := lerpf(0.0125, 0.0092, clampf(dd / 0.065, 0.0, 1.0))
			if dd > 0.06:
				k *= sqrt(maxf(0.0, 1.0 - pow((dd - 0.06) / 0.009, 2.0)))
			return Vector2(k, k),
		func(d: float) -> Dictionary:
			var wh := smoothstep(0.01, -0.01, d - 0.02)
			return {hb: wh, thb: 1.0 - wh})


# ============================================================ botas
static func _boot(sm: SkinMesh, x: float, o: Dictionary) -> void:
	var r := HumanRig.rig()
	var s := "_l" if x < 0.0 else "_r"
	var fb := r.b("foot" + s)
	var tb := r.b("toe" + s)
	var sb := r.b("shin" + s)
	var ank := r.rest[fb]
	var cx := ank.x + x * 0.004
	# seções ao longo do pé: z, meia largura, base, topo
	var prof := [
		[0.082, 0.02, 0.012, 0.11], [0.074, 0.034, 0.0, 0.13], [0.045, 0.041, 0.0, 0.15], [0.01, 0.042, 0.03, 0.15],
		[-0.03, 0.043, 0.022, 0.13], [-0.07, 0.046, 0.014, 0.1], [-0.11, 0.046, 0.012, 0.082], [-0.15, 0.04, 0.012, 0.066],
		[-0.18, 0.03, 0.013, 0.055], [-0.198, 0.017, 0.016, 0.046], [-0.207, 0.004, 0.024, 0.034],
	]
	var cols := 18
	var P := PackedVector3Array()
	var C := PackedVector3Array()
	for pr: Array in prof:
		var z: float = float(pr[0]) + ank.z - 0.025
		var hw: float = pr[1]
		var y0: float = pr[2]
		var y1: float = pr[3]
		var mid := (y0 + y1) * 0.5
		var hh := (y1 - y0) * 0.5
		for ci in cols:
			var th := TAU * float(ci) / float(cols)
			var c := cos(th)
			var sn := sin(th)
			var yy := mid + hh * (signf(sn) * pow(absf(sn), 0.55 if sn < 0.0 else 1.0))
			# a sola é mais larga que o cabedal
			var ww := hw * signf(c) * pow(absf(c), 0.7) * (1.0 + 0.06 * smoothstep(0.0, -0.7, sn))
			P.append(Vector3(cx + ww, yy, z))
		C.append(Vector3(cx, mid, z))
	sm.grid("boots", P, prof.size(), cols, true, func(p: Vector3, _rr: int, _c: int) -> Dictionary:
		var k := smoothstep(ank.z - 0.13, ank.z - 0.17, p.z)
		return {fb: 1.0 - k, tb: k}, C)
	# cano da bota (fica por dentro da barra da calça)
	var chain := PackedVector3Array([ank + Vector3(0, -0.02, 0.0), ank + Vector3(0, 0.25, 0.008)])
	_limb(sm, "boots", chain, Vector3(1, 0, 0), 0.0, 0.27, 6, 14,
		func(d: float, _th: float) -> Vector2: return Vector2(0.046 + d * 0.035, 0.052 + d * 0.03),
		func(d: float) -> Dictionary:
			var k := smoothstep(0.06, 0.12, d)
			return {fb: 1.0 - k, sb: k})
	# salto
	var heel := MF.box_mesh(Vector3(0.055, 0.04, 0.05))
	sm.prim("boots", heel, Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(cx, 0.02, ank.z + 0.022)), {fb: 1.0})
	if o.get("spurs", true):
		var met := {fb: 1.0}
		# correia sobre o peito do pé
		sm.prim("leather", MF.cyl_mesh(0.05, 0.05, 0.012, 14), Transform3D(Basis(Vector3.RIGHT, 0.55).scaled(Vector3(0.95, 1, 1.05)), Vector3(cx, 0.085, ank.z + 0.005)), met)
		sm.prim("brass", MF.cyl_mesh(0.0045, 0.0035, 0.06, 6), Transform3D(Basis(Vector3.RIGHT, PI / 2 + 0.15), Vector3(cx, 0.058, ank.z + 0.085)), met)
		# roseta
		sm.prim("brass", MF.cyl_mesh(0.02, 0.02, 0.003, 10), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(cx, 0.055, ank.z + 0.118)), met)
		sm.prim("brass", MF.cyl_mesh(0.026, 0.026, 0.0012, 5), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(cx, 0.055, ank.z + 0.118)), met)


# ============================================================ corpo
static func build_body(o: Dictionary) -> ArrayMesh:
	var key := "body_%s" % [str(o)]
	if _cache.has(key):
		return _cache[key]
	var sm := SkinMesh.new()
	var r := HumanRig.rig()
	var female: bool = o.get("female", false)
	var dress: bool = o.get("dress", false)
	var coat: int = o.get("coat_style", 0)
	var rolled: bool = coat == 0 and not dress and not female
	var skel: bool = o.get("skeleton", false)
	# (esqueleto: sem pescoço, camisa nem mãos de pele)
	if not skel:
		# --- pescoço
		_limb(sm, "skin", PackedVector3Array([Vector3(0, 1.43, 0.012), Vector3(0, 1.66, -0.004)]), Vector3(1, 0, 0), 0.0, 0.23, 8, 18,
			func(d: float, th: float) -> Vector2:
				var k := 1.0 - 0.06 * smoothstep(0.05, 0.2, d)
				var adam := 0.0 if female else 0.006 * exp(-pow((d - 0.1) / 0.02, 2.0)) * maxf(0.0, sin(th + PI)) * maxf(0.0, -sin(th))
				return Vector2(0.05 * k * (0.92 if female else 1.0), (0.052 + adam) * k * (0.92 if female else 1.0)),
			func(d: float) -> Dictionary:
				var y := 1.43 + d
				var wc := smoothstep(1.5, 1.45, y)
				var wh := smoothstep(1.59, 1.64, y)
				return {r.b("chest"): wc, r.b("neck"): 1.0 - wc - wh, r.b("head"): wh})
		# --- camisa (tronco fechado)
		var shirt_ys := _ys(0.955, 1.515, 28)
		_torso_layer(sm, "shirt", o, shirt_ys, 44, true, func(y: float, th: float) -> float:
			var k := 0.006
			# dobras da camisa presa na calça
			k += 0.004 * (1.0 - smoothstep(1.02, 1.12, y)) * (0.5 + 0.5 * sin(th * 13.0))
			k += 0.0015 * sin(th * 7.0 + y * 40.0)
			return k)
		# gola em pé
		_limb(sm, "shirt", PackedVector3Array([Vector3(0, 1.495, 0.01), Vector3(0, 1.56, 0.0)]), Vector3(1, 0, 0), 0.0, 0.06, 4, 18,
			func(d: float, _th: float) -> Vector2: return Vector2(0.058 + d * 0.08, 0.06 + d * 0.08),
			func(_d: float) -> Dictionary: return {r.b("chest"): 0.5, r.b("neck"): 0.5})
		# carcela e botões
		for i in 5:
			var y := 1.14 + i * 0.075
			var pt := torso_pt(y, PI / 2, 0.009, o)
			sm.prim("buttons", MF.sphere_mesh(0.0055, 6), Transform3D(Basis().scaled(Vector3(1, 1, 0.5)), pt), w_torso(pt))
		# mangas
		for x: float in [-1.0, 1.0]:
			var s := "_l" if x < 0.0 else "_r"
			var chain := _arm_chain(x)
			var end := 0.07 + (0.315 if rolled else 0.548)
			_limb(sm, "shirt", chain, Vector3(x, 0, 0), 0.034, end, 26 if not rolled else 18, 16,
				func(d: float, th: float) -> Vector2:
					var rr := _arm_radius(d, th, 0.007 + 0.002 * sin(th * 5.0 + d * 60.0), x)
					if rolled and d > end - 0.04:
						rr += Vector2.ONE * 0.012 * sin(PI * (d - (end - 0.04)) / 0.04)
					if not rolled and d > end - 0.03:
						rr += Vector2.ONE * 0.003
					return rr,
				func(d: float) -> Dictionary: return w_arm(d, s), false, false)
			if rolled:
				_limb(sm, "skin", chain, Vector3(x, 0, 0), end - 0.05, 0.07 + 0.555, 14, 14,
					func(d: float, th: float) -> Vector2: return _arm_radius(d, th, 0.0, x),
					func(d: float) -> Dictionary: return w_arm(d, s))
			_hand(sm, x, false)
	# --- calça ou saia
	if dress:
		var skirt_ys := _ys(1.06, 0.03, 26)
		var P := PackedVector3Array()
		var C := PackedVector3Array()
		for y in skirt_ys:
			var t := clampf((1.0 - y) / 0.97, 0.0, 1.0)
			for c in 48:
				var th := TAU * float(c) / 48.0
				var p := torso_pt(maxf(y, 0.97), th, 0.012, o)
				var flare := 1.0 + 1.1 * pow(t, 1.15)
				var fold := 0.012 * t * sin(th * 11.0) + 0.006 * t * sin(th * 23.0 + 1.0)
				var dirv := Vector3(p.x, 0, p.z - 0.01).normalized()
				p = Vector3(p.x * flare, y, (p.z - 0.01) * flare + 0.01 + t * 0.03) + dirv * fold
				P.append(p)
			C.append(Vector3(0, y, 0.01))
		sm.grid("dress", P, skirt_ys.size(), 48, true, func(p: Vector3, _rr: int, _c: int) -> Dictionary: return w_skirt(p, 1.02, 0.9), C)
	else:
		var pel_ys := _ys(1.065, 0.845, 10)
		_torso_layer(sm, "pants", o, pel_ys, 40, true, func(y: float, _th: float) -> float: return 0.013 - 0.01 * smoothstep(0.92, 0.85, y))
		var ring := PackedVector3Array()
		for c in 40:
			ring.append(torso_pt(0.845, TAU * float(c) / 40.0, 0.003, o))
		sm.cap("pants", ring, Vector3(0, 0.835, 0.01), Vector3.DOWN, {r.b("thigh_l"): 0.5, r.b("thigh_r"): 0.5})
		for x: float in [-1.0, 1.0]:
			var s := "_l" if x < 0.0 else "_r"
			_limb(sm, "pants", _leg_chain(x), Vector3(x, 0, 0), 0.01, 0.08 + 0.83, 30, 18,
				func(d: float, th: float) -> Vector2:
					var dd := d - 0.08
					var rr := _lerp_table(LEG, dd, 1)
					if int(o.get("build", 0)) == 1:
						rr += 0.008 * (1.0 - smoothstep(0.1, 0.4, dd))
					elif int(o.get("build", 0)) == 2:
						rr -= 0.006 * (1.0 - smoothstep(0.2, 0.6, dd))
					# rugas atrás do joelho e a barra amontoada sobre a bota
					rr += 0.004 * exp(-pow((dd - 0.45) / 0.04, 2.0)) * (0.5 + 0.5 * sin(th * 3.0 + dd * 90.0)) * maxf(0.0, sin(th))
					rr += 0.004 * smoothstep(0.65, 0.83, dd) * sin(dd * 140.0 + th * 2.0)
					return Vector2(rr, rr * 1.03),
				func(d: float) -> Dictionary: return w_leg(d, s))
	for x: float in [-1.0, 1.0]:
		_boot(sm, x, o)
	# --- cinto da calça
	if not dress:
		_torso_layer(sm, "leather", o, _ys(1.025, 1.062, 3), 40, true, func(_y: float, _th: float) -> float: return 0.017)
		var bp := torso_pt(1.044, PI / 2, 0.021, o)
		sm.prim("brass", MF.box_mesh(Vector3(0.05, 0.04, 0.006)), Transform3D(Basis(), bp), w_torso(bp))
	# --- cinturão com cartucheira e coldre
	if o.get("gunbelt", true) and not dress:
		var P := PackedVector3Array()
		var C := PackedVector3Array()
		var cols := 44
		for ri in 3:
			for c in cols:
				var th := TAU * float(c) / float(cols)
				var yc := 0.985 - 0.035 * cos(th) * 0.9 + 0.006 * sin(th)
				var y := yc + (float(ri) - 1.0) * 0.026
				P.append(torso_pt(y, th, 0.03 + 0.004 * float(ri == 1), o))
			C.append(Vector3(0, 0.985 + (float(ri) - 1.0) * 0.026, 0.0))
		sm.grid("leather", P, 3, cols, true, func(p: Vector3, _rr: int, _c: int) -> Dictionary: return w_torso(Vector3(p.x, maxf(p.y, 0.99), p.z)), C)
		# cartuchos nas presilhas
		for i in 26:
			var th := lerpf(PI * 0.62, PI * 1.92, float(i) / 25.0)
			var yc := 0.985 - 0.035 * cos(th) * 0.9 + 0.006 * sin(th)
			var pt := torso_pt(yc, th, 0.038, o)
			var nrm := Vector3(pt.x, 0, pt.z).normalized()
			sm.prim("brass", MF.cyl_mesh(0.0042, 0.0045, 0.038, 6), Transform3D(Basis(), pt + nrm * 0.002), w_torso(Vector3(pt.x, maxf(pt.y, 0.99), pt.z)))
		# fivela
		var fb := torso_pt(0.96, PI * 0.5, 0.036, o)
		sm.prim("brass", MF.box_mesh(Vector3(0.045, 0.05, 0.008)), Transform3D(Basis(Vector3.BACK, 0.12), fb), w_torso(Vector3(fb.x, 0.99, fb.z)))
		# coldre na coxa direita
		var hb := r.b("hips")
		var tb := r.b("thigh_r")
		var hchain := PackedVector3Array([Vector3(0.205, 0.99, 0.035), Vector3(0.212, 0.9, 0.035), Vector3(0.21, 0.76, 0.045)])
		_limb(sm, "holster", hchain, Vector3(1, 0, 0), 0.0, 0.245, 10, 12,
			func(d: float, _th: float) -> Vector2:
				var k := 1.0 - smoothstep(0.05, 0.245, d) * 0.45
				return Vector2(0.021 * k, 0.04 * k),
			func(d: float) -> Dictionary:
				var k := smoothstep(0.02, 0.14, d) * 0.8 + 0.15
				return {hb: 1.0 - k, tb: k}, false, true)
		# correia amarrada na coxa
		_limb(sm, "leather", PackedVector3Array([Vector3(0.105, 0.775, 0.0), Vector3(0.105, 0.795, 0.0)]), Vector3(1, 0, 0), 0.0, 0.02, 2, 18,
			func(_d: float, _th: float) -> Vector2: return Vector2(0.087, 0.084),
			func(_d: float) -> Dictionary: return {tb: 1.0})
	# --- suspensórios (sem casaco)
	if coat == 0 and not dress:
		for x: float in [-1.0, 1.0]:
			var P := PackedVector3Array()
			var C := PackedVector3Array()
			var path: Array = []
			for i in 14:
				var t := float(i) / 13.0
				# frente: sobe do cós até o ombro
				path.append([lerpf(1.05, 1.47, t), PI / 2 - x * lerpf(0.55, 0.85, t)])
			for i in 12:
				var t := float(i + 1) / 12.0
				path.append([lerpf(1.47, 1.07, t), PI * 1.5 + x * lerpf(0.8, 0.08, pow(t, 0.7))])
			for pp: Array in path:
				var y: float = pp[0]
				var th: float = pp[1]
				for k in 2:
					P.append(torso_pt(y, th + (float(k) - 0.5) * 0.13 * (1.0 - smoothstep(1.4, 1.48, y) * 0.5), 0.0105, o))
				C.append(Vector3(0, y, 0))
			sm.grid("leather", P, path.size(), 2, false, func(p: Vector3, _rr: int, _c: int) -> Dictionary: return w_torso(p), C)
	# --- casacos
	if coat == 1 and not dress:
		_duster(sm, o)
	elif coat == 2:
		_vest(sm, o)
	elif coat == 1 and dress:
		_shawl(sm, o)
	# --- lenço no pescoço
	if o.get("neckerchief", false) and skel:
		_skel_kerchief(sm)
	elif o.get("neckerchief", false):
		_limb(sm, "neckerchief", PackedVector3Array([Vector3(0, 1.47, 0.008), Vector3(0, 1.525, 0.004)]), Vector3(1, 0, 0), 0.0, 0.055, 4, 20,
			func(d: float, th: float) -> Vector2:
				var k := (0.044 if skel else 0.066) - d * 0.12 + 0.003 * sin(th * 6.0)
				return Vector2(k, k * 1.06),
			func(d: float) -> Dictionary: return {r.b("chest"): 0.6 - d * 4.0, r.b("neck"): 0.4 + d * 4.0})
		# triângulo caído sobre o peito e nó
		var P := PackedVector3Array()
		for ri in 5:
			var t := float(ri) / 4.0
			for c in 7:
				var u := (float(c) / 6.0 - 0.5) * 2.0 * (1.0 - t)
				var y := lerpf(1.478, 1.405, t)
				var base := torso_pt(y, PI / 2 - u * 0.36, (-0.026 if skel else 0.014) + 0.004 * (1.0 - absf(u)), o)
				P.append(base + Vector3(0, -0.004 * absf(sin(u * 3.0)), 0))
		sm.grid("neckerchief", P, 5, 7, false, func(p: Vector3, _rr: int, _c: int) -> Dictionary: return w_torso(p), PackedVector3Array(), Callable(), func(p: Vector3) -> Vector3: return Vector3(p.x * 0.2, 0, -1))
		var kp := torso_pt(1.468, PI / 2, -0.012 if skel else 0.022, o)
		sm.prim("neckerchief", MF.sphere_mesh(0.013, 8), Transform3D(Basis().scaled(Vector3(1.2, 0.9, 0.8)), kp), {r.b("chest"): 0.5, r.b("neck"): 0.5})
	var mesh := sm.build(AABB_H)
	_cache[key] = mesh
	return mesh


## Lenço amarrado frouxo em volta das vértebras do pescoço do esqueleto,
## com a ponta caindo sobre o esterno.
static func _skel_kerchief(sm: SkinMesh) -> void:
	var r := HumanRig.rig()
	var nb := r.b("neck")
	var cb := r.b("chest")
	_limb(sm, "neckerchief", PackedVector3Array([Vector3(0, 1.5, 0.02), Vector3(0, 1.545, 0.012)]), Vector3(1, 0, 0), 0.0, 0.045, 4, 20,
		func(d: float, th: float) -> Vector2:
			var k := 0.03 - d * 0.1 + 0.003 * sin(th * 6.0)
			return Vector2(k, k * 1.08),
		func(_d: float) -> Dictionary: return {nb: 1.0})
	var P := PackedVector3Array()
	var rows := 7
	for ri in rows:
		var t := float(ri) / float(rows - 1)
		for c in 7:
			var u := (float(c) / 6.0 - 0.5) * 2.0
			var y := lerpf(1.515, 1.4, t)
			var z := lerpf(-0.012, -0.084, smoothstep(0.0, 0.75, t)) - 0.006 * (1.0 - u * u) * t
			P.append(Vector3(u * 0.05 * (1.0 - t * 0.92) + 0.004 * sin(t * 9.0), y - 0.006 * absf(sin(u * 3.0)) * t, z))
	sm.grid("neckerchief", P, rows, 7, false, func(p: Vector3, _rr: int, _c: int) -> Dictionary:
		var k := smoothstep(1.5, 1.44, p.y)
		return {nb: 1.0 - k, cb: k}, PackedVector3Array(), Callable(), func(p: Vector3) -> Vector3: return Vector3(p.x * 0.2, 0, -1))
	sm.prim("neckerchief", MF.sphere_mesh(0.011, 8), Transform3D(Basis().scaled(Vector3(1.3, 0.9, 0.8)), Vector3(0, 1.514, -0.016)), {nb: 1.0})


## Sobretudo longo aberto na frente, com gola, lapelas, mangas e saia.
static func _duster(sm: SkinMesh, o: Dictionary) -> void:
	var ys := PackedFloat32Array()
	var n := 40
	for i in n:
		var t := float(i) / float(n - 1)
		ys.append(lerpf(1.52, 0.36, pow(t, 0.92)))
	var cols := 46
	var P := PackedVector3Array()
	var C := PackedVector3Array()
	for y in ys:
		var gap := 0.11 if y > 1.46 else lerpf(0.045, 0.1, smoothstep(1.25, 1.46, y))
		if y < 1.02:
			gap = lerpf(0.05, 0.1, smoothstep(1.0, 0.4, y))
		if o.get("skeleton", false):
			# no esqueleto o casaco fica bem aberto e mostra as costelas
			gap += 0.045 * smoothstep(0.9, 1.15, y) * (1.0 - smoothstep(1.44, 1.5, y))
		var d := torso_dims(clampf(y, 0.97, 1.6), o)
		var hw: float = d[0]
		var ga := asin(clampf(gap / (hw + 0.04), 0.0, 0.95))
		var a := PI / 2 + ga
		var b := PI * 2.5 - ga
		for c in cols:
			var th := lerpf(a, b, float(c) / float(cols - 1))
			var p: Vector3
			if y >= 0.99:
				p = torso_pt(y, th, 0.026 + 0.008 * smoothstep(1.1, 0.99, y), o)
			else:
				var t := (0.99 - y)
				var top := torso_pt(0.99, th, 0.034, o)
				var flare := 1.0 + t * 0.42
				var side := 0.025 * maxf(0.0, cos(th)) * smoothstep(0.99, 0.85, y) * (1.0 - smoothstep(0.7, 0.5, y))
				var fold := 0.007 * sin(th * 9.0 + t * 3.0) * smoothstep(0.0, 0.3, t)
				var dirv := Vector3(top.x, 0, top.z).normalized()
				p = Vector3(top.x * flare, y, top.z * flare + t * 0.05) + dirv * (fold + side)
			P.append(p)
		C.append(Vector3(0, y, 0.0))
	sm.grid("coat", P, ys.size(), cols, false, func(p: Vector3, _r: int, _c: int) -> Dictionary:
		return w_skirt(p, 1.0, 0.86) if p.y < 1.0 else w_torso(p), C)
	# gola virada
	var r := HumanRig.rig()
	var GP := PackedVector3Array()
	for ri in 4:
		var t := float(ri) / 3.0
		for c in 24:
			var th := lerpf(PI / 2 + 0.5, PI * 2.5 - 0.5, float(c) / 23.0)
			var rr := lerpf(0.072, 0.094, t)
			GP.append(Vector3(cos(th) * rr, lerpf(1.548, 1.49, t), -sin(th) * rr * 1.05 + 0.012))
	sm.grid("coat", GP, 4, 24, false, func(p: Vector3, _r: int, _c: int) -> Dictionary: return {r.b("chest"): 0.6, r.b("neck"): 0.4}, PackedVector3Array(), Callable(), func(p: Vector3) -> Vector3: return Vector3(p.x, 0.3, p.z - 0.01))
	# lapelas
	for x: float in [-1.0, 1.0]:
		var LP := PackedVector3Array()
		for ri in 8:
			var t := float(ri) / 7.0
			var y := lerpf(1.47, 1.22, t)
			var gap := lerpf(0.1, 0.045, smoothstep(1.46, 1.25, y))
			var wdt := 0.06 * (1.0 - t) * (1.0 - 0.3 * smoothstep(0.0, 0.15, 0.15 - t))
			for c in 3:
				var xx := x * (gap + wdt * float(c) / 2.0)
				var d := torso_dims(y, o)
				var th := atan2(1.0, xx / (float(d[0]) + 0.04))
				var pt := torso_pt(y, PI - th if x < 0.0 else th, 0.034, o)
				LP.append(Vector3(xx, y, pt.z))
		sm.grid("coat", LP, 8, 3, false, func(p: Vector3, _r: int, _c: int) -> Dictionary: return w_torso(p), PackedVector3Array(), Callable(), func(p: Vector3) -> Vector3: return Vector3(0, 0, -1))
	# mangas largas
	for x: float in [-1.0, 1.0]:
		var s := "_l" if x < 0.0 else "_r"
		_limb(sm, "coat", _arm_chain(x), Vector3(x, 0, 0), 0.034, 0.07 + 0.54, 28, 16,
			func(d: float, th: float) -> Vector2:
				var rr := _arm_radius(d, th, 0.012 + 0.003 * sin(th * 4.0 + d * 45.0), x)
				var dd := d - 0.07
				rr += Vector2.ONE * 0.012 * smoothstep(0.47, 0.54, dd)
				return rr,
			func(d: float) -> Dictionary: return w_arm(d, s))


static func _vest(sm: SkinMesh, o: Dictionary) -> void:
	var ys := _ys(1.465, 0.975, 22)
	var r := HumanRig.rig()
	# três painéis: frente esquerda, costas, frente direita (cavas abertas)
	var panels := [[-1.0, 0], [0.0, 1], [1.0, 2]]
	for pn: Array in panels:
		var kind: int = pn[1]
		var P := PackedVector3Array()
		var C := PackedVector3Array()
		var cols := 14 if kind != 1 else 20
		for y in ys:
			var vgap := lerpf(0.0035, 0.085, smoothstep(1.24, 1.46, y))
			var d := torso_dims(y, o)
			var hw: float = float(d[0]) + 0.018
			var arm := smoothstep(1.3, 1.4, y) * 0.65 + 0.12
			var a: float
			var b: float
			match kind:
				0:
					a = PI / 2 + asin(clampf(vgap / hw, 0.0, 0.9))
					b = PI + arm * 0.9 - 0.12
				1:
					a = PI + arm
					b = TAU - arm
				_:
					a = arm - 0.12
					b = PI / 2 - asin(clampf(vgap / hw, 0.0, 0.9))
					a = a + TAU
					b = b + TAU
					var tmp := a
					a = b
					b = tmp
			for c in cols:
				var th := lerpf(a, b, float(c) / float(cols - 1))
				var yy := y
				# pontas da frente abaixo da cintura
				if kind != 1 and y < 1.0:
					yy -= 0.03 * maxf(0.0, sin(th)) * smoothstep(1.0, 0.975, y)
				P.append(torso_pt(yy, th, 0.019, o))
			C.append(Vector3(0, y, 0))
		sm.grid("coat", P, ys.size(), cols, false, func(p: Vector3, _r: int, _c: int) -> Dictionary: return w_torso(p), C)
	for i in 4:
		var y := 1.03 + i * 0.055
		var pt := torso_pt(y, PI / 2 - 0.03, 0.024, o)
		sm.prim("brass", MF.sphere_mesh(0.0065, 6), Transform3D(Basis().scaled(Vector3(1, 1, 0.5)), pt), w_torso(pt))
	# corrente do relógio
	var prev := torso_pt(1.135, PI / 2 - 0.05, 0.026, o)
	for i in 10:
		var t := float(i + 1) / 10.0
		var th := lerpf(PI / 2 - 0.05, PI / 2 - 0.55, t)
		var pt := torso_pt(1.135 - sin(t * PI) * 0.03 - t * 0.02, th, 0.025, o)
		var mid := (prev + pt) * 0.5
		var dir := pt - prev
		sm.prim("brass", MF.cyl_mesh(0.0018, 0.0018, dir.length(), 4), Transform3D(Rig.aim(Vector3.UP, Vector3.BACK, dir, Vector3.BACK), mid), w_torso(mid))
		prev = pt


static func _shawl(sm: SkinMesh, o: Dictionary) -> void:
	var P := PackedVector3Array()
	var ys := _ys(1.5, 1.2, 9)
	var cols := 36
	for y in ys:
		for c in cols:
			var th := lerpf(PI / 2 + 0.35, PI * 2.5 - 0.35, float(c) / float(cols - 1))
			var t := (1.5 - y) / 0.3
			var lift := 0.0
			# ponta triangular nas costas
			var back := maxf(0.0, -sin(th))
			var yy := y - back * t * 0.12
			P.append(torso_pt(yy, th, 0.03 + t * 0.012 + lift, o))
	sm.grid("coat", P, ys.size(), cols, false, func(p: Vector3, _r: int, _c: int) -> Dictionary: return w_torso(p), PackedVector3Array(), Callable(), func(p: Vector3) -> Vector3: return Vector3(p.x, 0.2, p.z))


# ============================================================ cabeça
static func _head_gen(face: int) -> HeadGen:
	var key := "headgen_%d" % face
	if not _cache.has(key):
		var hg := HeadGen.new()
		hg.generate(face)
		_cache[key] = hg
	return _cache[key]


static func build_head(o: Dictionary) -> ArrayMesh:
	var key := "head_%s" % [str(o)]
	if _cache.has(key):
		return _cache[key]
	var face: int = o.get("face", 0)
	var female: bool = o.get("female", false)
	var hg := _head_gen(face)
	var sm := SkinMesh.new()
	var r := HumanRig.rig()
	var hb := r.b("head")
	var nb := r.b("neck")
	var C := HEAD_C
	var P := PackedVector3Array()
	P.resize(hg.pts.size())
	for i in hg.pts.size():
		P[i] = hg.pts[i] + C
	var jb := r.b("jaw")
	var sc: float = HeadGen.FACES[face]["scale"]
	var wfn := func(p: Vector3, _r: int, _c: int) -> Dictionary:
		# o pescoço segue o osso do pescoço; a parte de baixo do queixo, mais à
		# frente, continua presa à cabeça
		var k := smoothstep(-0.07, -0.12, p.y - C.y) * smoothstep(-0.072, -0.034, p.z - C.z)
		# queixo, lábio de baixo e parte das bochechas seguem a mandíbula
		var j := FaceRig.jaw_weight((p - C) / sc) * (1.0 - k)
		return {hb: 1.0 - k - j, nb: k, jb: j}
	sm.grid("skin", P, HeadGen.ROWS, HeadGen.COLS, true, wfn, PackedVector3Array(), func(p: Vector3, _r: int, _c: int) -> Color: return HeadGen.skin_mask(p - C), Callable(), hg.nrm)
	# topo
	var ring := PackedVector3Array()
	for c in HeadGen.COLS:
		ring.append(P[(HeadGen.ROWS - 1) * HeadGen.COLS + c])
	var topc := Vector3(0, 0, 0)
	for q in ring:
		topc += q
	topc /= float(ring.size())
	sm.cap("skin", ring, topc + Vector3(0, 0.001, 0), Vector3.UP, {hb: 1.0}, Color(0, 0, 0, 1))
	# olhos (cada globo no seu osso, para olhar em volta)
	for x: float in [-1.0, 1.0]:
		var eb := r.b("eye_r" if x > 0.0 else "eye_l")
		var ec := C + Vector3(HeadGen.EYE.x * x, HeadGen.EYE.y, HeadGen.EYE.z) * sc
		var EP := PackedVector3Array()
		var ER := 10
		var EC := 14
		var cols := PackedColorArray()
		for ri in ER:
			var pol := PI * float(ri) / float(ER - 1)
			for ci in EC:
				var az := TAU * float(ci) / float(EC)
				var d := Vector3(sin(pol) * cos(az), sin(pol) * sin(az), -cos(pol))
				# o olhar diverge um pouquinho para fora
				d = Basis(Vector3.UP, -x * 0.06) * d
				EP.append(ec + d * HeadGen.EYE_R * sc)
				cols.append(Color(pol / PI, 0.5 + 0.5 * cos(az), 0.5 + 0.5 * sin(az), 1))
		var ecent := PackedVector3Array()
		for ri in ER:
			ecent.append(ec)
		sm.grid("eyes", EP, ER, EC, true, func(_p: Vector3, _r: int, _c: int) -> Dictionary: return {eb: 1.0}, ecent, func(_p: Vector3, rr: int, cc: int) -> Color: return cols[rr * EC + cc])
	_mouth(sm, C, sc, wfn)
	# orelhas
	for x: float in [-1.0, 1.0]:
		_ear(sm, C + Vector3(0.071 * x, -0.004, 0.017) * sc, x, sc, hb)
	# cabelo, barba e bandana como cascas sobre a cabeça
	var hair_style: int = o.get("hair_style", 0)
	_shell(sm, "hair", hg, C, func(q: Vector3) -> float: return HeadGen.hair_mask(q, female),
		func(q: Vector3, m: float) -> float: return 0.0025 + m * (0.008 if not female else 0.014) + (0.006 * smoothstep(0.03, 0.09, q.y) if female else 0.0), wfn)
	if hair_style == 1 or (female and hair_style != 2):
		# coque na nuca
		var bun := C + Vector3(0, -0.012, 0.098) * sc
		sm.prim("hair", MF.sphere_mesh(0.042, 12), Transform3D(Basis().scaled(Vector3(1.1, 0.95, 0.85)), bun), {hb: 1.0}, Color(0, 0, 0, 1))
	var bst: int = o.get("beard_style", 1 if o.get("beard", false) else 0)
	if bst == 1:
		_shell(sm, "hair", hg, C, func(q: Vector3) -> float: return HeadGen.beard_mask(q),
			func(q: Vector3, m: float) -> float: return 0.002 + m * (0.005 + 0.011 * smoothstep(-0.04, -0.11, q.y)), wfn)
	elif bst > 1:
		_shell(sm, "hair", hg, C, func(q: Vector3) -> float: return HeadGen.beard_style_mask(q, bst),
			func(q: Vector3, m: float) -> float: return 0.0015 + m * (0.0048 if absf(q.x) < 0.04 else 0.0035), wfn)
	if o.get("bandana", false):
		_shell(sm, "bandana", hg, C, func(q: Vector3) -> float: return HeadGen.bandana_mask(q),
			func(q: Vector3, m: float) -> float: return 0.006 + 0.004 * smoothstep(-0.03, -0.1, q.y) + m * 0.0, wfn, true)
		# ponta caída sob o queixo
		var BP := PackedVector3Array()
		for ri in 5:
			var t := float(ri) / 4.0
			for c in 7:
				var u := (float(c) / 6.0 - 0.5) * 2.0 * (1.0 - t * 0.9)
				BP.append(C + Vector3(u * 0.055, lerpf(-0.105, -0.19, t), lerpf(-0.09, -0.06, t) + absf(u) * 0.035))
		sm.grid("bandana", BP, 5, 7, false, wfn, PackedVector3Array(), Callable(), func(p: Vector3) -> Vector3: return Vector3(0, 0, -1))
	# máscara da boca para o shader de pele (u = peso da mandíbula, v = região
	# da abertura): onde os lábios se separam a pele é recortada
	var sk: SkinMesh.Surf = sm.surfs["skin"]
	sk.uv2.resize(sk.v.size())
	# CUSTOM0: posição no rosto (sem escala) para rugas e cicatrizes no shader
	sk.cu0.resize(sk.v.size() * 4)
	for i in sk.v.size():
		var q := (sk.v[i] - C) / sc
		sk.uv2[i] = Vector2(FaceRig.jaw_weight(q), FaceRig.mouth_mask(q))
		sk.cu0[i * 4] = q.x
		sk.cu0[i * 4 + 1] = q.y
		sk.cu0[i * 4 + 2] = q.z
		sk.cu0[i * 4 + 3] = 1.0
	var shape_fn := func(i: int, slot: String, v: Vector3, n: Vector3) -> Array:
		var res: Array = FaceRig.shape(i, slot, (v - C) / sc, n)
		return [C + (res[0] as Vector3) * sc, res[1]]
	var mesh := sm.build(AABB_H, FaceRig.SHAPES, shape_fn)
	_cache[key] = mesh
	return mesh


## Boca por dentro: cavidade escura, dentes de cima (presos à cabeça) e de
## baixo (na mandíbula). Só aparecem quando os lábios se abrem.
static func _mouth(sm: SkinMesh, C: Vector3, sc: float, wfn: Callable) -> void:
	var cols := 14
	for lower: bool in [false, true]:
		var P := PackedVector3Array()
		var y0 := -0.049 if not lower else -0.0586
		var y1 := -0.0606 if not lower else -0.0668
		for rr in 2:
			for c in cols:
				var x := (float(c) / float(cols - 1) - 0.5) * 0.04
				var z := (-0.0876 if not lower else -0.0852) + 62.0 * x * x
				P.append(C + Vector3(x, y0 if rr == 0 else y1, z) * sc)
		sm.grid("teeth", P, 2, cols, false, wfn, PackedVector3Array(),
			func(_p: Vector3, _r: int, c: int) -> Color:
				# junta entre os dentes e dentes do fundo mais escuros
				var f := absf(float(c) / float(cols - 1) - 0.5) * 2.0
				return Color(f, 0, 0, 1),
			func(_p: Vector3) -> Vector3: return Vector3(0, 0, -1))
	# cavidade: meia casca escura atrás dos dentes, a parte de baixo vai com
	# a mandíbula
	var jb: int = HumanRig.rig().b("jaw")
	var hb: int = HumanRig.rig().b("head")
	var R := 8
	var Q := 12
	var MP := PackedVector3Array()
	for ri in R:
		var el := lerpf(-1.35, 1.35, float(ri) / float(R - 1))
		for ci in Q:
			var az := lerpf(-1.4, 1.4, float(ci) / float(Q - 1))
			var d := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
			MP.append(C + (Vector3(0, SEAM_MID, -0.07) + d * Vector3(0.021, 0.0115, 0.017)) * sc)
	sm.grid("mouth", MP, R, Q, false,
		func(p: Vector3, _r: int, _c: int) -> Dictionary:
			var j := smoothstep(SEAM_MID + 0.002, SEAM_MID - 0.004, (p.y - C.y) / sc)
			return {hb: 1.0 - j, jb: j},
		PackedVector3Array(),
		func(p: Vector3, _r: int, _c: int) -> Color:
			# língua avermelhada embaixo
			return Color(smoothstep(SEAM_MID, SEAM_MID - 0.008, (p.y - C.y) / sc), 0, 0, 1),
		func(p: Vector3) -> Vector3: return (C + Vector3(0, SEAM_MID * sc, -0.07 * sc)) - p)


static func _shell(sm: SkinMesh, slot: String, hg: HeadGen, C: Vector3, mask_fn: Callable, off_fn: Callable, wfn: Callable, solid := false) -> void:
	var P := PackedVector3Array()
	var M := PackedFloat32Array()
	var rows := HeadGen.ROWS
	var cols := HeadGen.COLS
	P.resize(hg.pts.size())
	M.resize(hg.pts.size())
	for i in hg.pts.size():
		var q := hg.pts[i]
		var m: float = mask_fn.call(q)
		M[i] = m
		P[i] = C + q + hg.nrm[i] * float(off_fn.call(q, m))
	# só as linhas que têm alguma parte da máscara
	var r0 := rows
	var r1 := -1
	for r in rows:
		for c in cols:
			if M[r * cols + c] > 0.02:
				r0 = mini(r0, r)
				r1 = maxi(r1, r)
	if r1 < 0:
		return
	r0 = maxi(r0 - 1, 0)
	r1 = mini(r1 + 1, rows - 1)
	var sub := PackedVector3Array()
	var subm := PackedFloat32Array()
	var subn := PackedVector3Array()
	for r in range(r0, r1 + 1):
		for c in cols:
			sub.append(P[r * cols + c])
			subm.append(M[r * cols + c])
			subn.append(hg.nrm[r * cols + c])
	var nr := r1 - r0 + 1
	sm.grid(slot, sub, nr, cols, true, wfn, PackedVector3Array(),
		func(_p: Vector3, rr: int, cc: int) -> Color:
			var m := subm[rr * cols + cc]
			return Color(0, 0, 0, 1.0 if solid and m > 0.5 else m),
		Callable(), subn)
	if solid:
		# corta os triângulos fora da máscara
		var sf: SkinMesh.Surf = sm.surfs[slot]
		var keep := PackedInt32Array()
		for i in range(0, sf.ix.size(), 3):
			var a := sf.c[sf.ix[i]].a + sf.c[sf.ix[i + 1]].a + sf.c[sf.ix[i + 2]].a
			if a > 2.5:
				keep.append(sf.ix[i])
				keep.append(sf.ix[i + 1])
				keep.append(sf.ix[i + 2])
		sf.ix = keep


static func _ear(sm: SkinMesh, base: Vector3, x: float, sc: float, hb: int) -> void:
	var rows := 10
	var cols := 18
	var P := PackedVector3Array()
	var CC := PackedVector3Array()
	var rot := Basis(Vector3.UP, x * 0.42) * Basis(Vector3.BACK, -x * 0.12)
	for ri in rows:
		# metade da frente (de fora) e metade de trás, fechando na borda
		var t := float(ri) / float(rows - 1)
		var rho := sin(t * PI)
		var front := t < 0.5
		for ci in cols:
			var a := TAU * float(ci) / float(cols)
			# contorno: mais largo em cima, lóbulo estreito embaixo
			var hy := 0.031 * sc
			var hz := (0.017 + 0.004 * sin(a)) * sc
			var py := sin(a) * hy * rho - 0.002
			var pz := cos(a) * hz * rho + 0.004 * (1.0 - absf(sin(a)))
			var depth: float
			if front:
				depth = 0.004 + 0.007 * smoothstep(0.6, 0.95, rho) - 0.004 * (1.0 - rho)
			else:
				depth = -0.005 * (1.0 - rho * rho) - 0.001
			var p := rot * Vector3(x * (depth + 0.006), py, pz)
			P.append(base + p)
		CC.append(base + rot * Vector3(x * 0.001, 0, 0))
	sm.grid("skin", P, rows, cols, true, func(_p: Vector3, _r: int, _c: int) -> Dictionary: return {hb: 1.0}, CC, func(_p: Vector3, _r: int, _c: int) -> Color: return Color(0.5, 0, 0, 1))


# ============================================================ chapéus
static func build_hat(style: int, female := false) -> ArrayMesh:
	var key := "hat_%d_%s" % [style, str(female)]
	if _cache.has(key):
		return _cache[key]
	var sm := SkinMesh.new()
	var hb := HumanRig.rig().b("head")
	var w := {hb: 1.0}
	var C := HEAD_C
	var tilt := Basis(Vector3.RIGHT, -0.07)
	var base := C + Vector3(0, 0.052, 0.004)
	var xf := func(p: Vector3) -> Vector3: return base + tilt * p
	match style:
		0, 3:
			var wide := style == 3
			var ri := Vector2(0.083, 0.102)
			var ro := Vector2(0.205, 0.235) if not wide else Vector2(0.27, 0.29)
			var cols := 48
			# aba
			var BP := PackedVector3Array()
			var brows := 8
			for rr in brows:
				var t := float(rr) / float(brows - 1)
				for c in cols:
					var th := TAU * float(c) / float(cols)
					var rad := ri.lerp(ro, t)
					var cx := cos(th)
					var sz := sin(th)
					var y := 0.0
					if not wide:
						y = 0.045 * t * t * pow(absf(cx), 1.6) - 0.012 * t * t * pow(absf(sz), 2.0) * (1.2 if sz > 0.0 else 0.7)
					else:
						y = -0.02 * t * t + 0.008 * t * t * pow(absf(cx), 2.0)
					BP.append(xf.call(Vector3(cx * rad.x, y, -sz * rad.y)))
			sm.grid("hat", BP, brows, cols, true, func(_p: Vector3, _r: int, _c: int) -> Dictionary: return w, PackedVector3Array(), Callable(), func(_p: Vector3) -> Vector3: return Vector3.UP)
			# borda da aba
			var EP := PackedVector3Array()
			for rr in 2:
				for c in cols:
					var p := BP[(brows - 1) * cols + c]
					EP.append(p + Vector3(0, -0.006 * float(rr), 0))
			var ecent := PackedVector3Array([base, base - Vector3(0, 0.006, 0)])
			sm.grid("hatband", EP, 2, cols, true, func(_p: Vector3, _r: int, _c: int) -> Dictionary: return w, ecent)
			# copa
			var h := 0.108 if not wide else 0.13
			var CP := PackedVector3Array()
			var cent := PackedVector3Array()
			var crow := 12
			for rr in crow:
				var t := float(rr) / float(crow - 1)
				var y := t * h
				var shrink := 1.0 - 0.15 * t * t
				for c in cols:
					var th := TAU * float(c) / float(cols)
					var cx := cos(th)
					var sz := sin(th)
					var rad := ri * shrink
					# beliscões na frente, perto do topo
					var pinch := 0.0 if wide else 0.22 * smoothstep(0.5, 1.0, t) * exp(-pow((absf(cx) - 0.55) / 0.25, 2.0)) * maxf(0.0, sz)
					CP.append(xf.call(Vector3(cx * rad.x * (1.0 - pinch * 0.6), y, -sz * rad.y * (1.0 - pinch * 0.25))))
				cent.append(xf.call(Vector3(0, y, 0)))
			sm.grid("hat", CP, crow, cols, true, func(_p: Vector3, _r: int, _c: int) -> Dictionary: return w, cent)
			# topo com o vinco no meio
			var TP := PackedVector3Array()
			var trows := 7
			for rr in trows:
				var t := float(rr) / float(trows - 1)
				for c in cols:
					var p0 := CP[(crow - 1) * cols + c] - base
					p0 = tilt.inverse() * p0
					var q := Vector3(p0.x * (1.0 - t), 0.0, p0.z * (1.0 - t))
					var crease := 0.0 if wide else 0.034 * exp(-pow(q.x / 0.026, 2.0)) * (1.0 - smoothstep(0.06, 0.1, absf(q.z)))
					var dome := 0.01 * (1.0 - t * t) if wide else 0.0
					q.y = h + 0.008 * sin(t * PI) - crease * smoothstep(0.0, 0.6, t) + dome
					if wide:
						q.y = h - 0.018 * smoothstep(0.15, 0.6, t)
					TP.append(xf.call(q))
			sm.grid("hat", TP, trows, cols, true, func(_p: Vector3, _r: int, _c: int) -> Dictionary: return w, PackedVector3Array(), Callable(), func(_p: Vector3) -> Vector3: return Vector3.UP)
			# fita
			var HP := PackedVector3Array()
			for rr in 3:
				for c in cols:
					var th := TAU * float(c) / float(cols)
					var rad := ri + Vector2(0.0025, 0.0025)
					HP.append(xf.call(Vector3(cos(th) * rad.x, 0.006 + rr * 0.012, -sin(th) * rad.y)))
			sm.grid("hatband", HP, 3, cols, true, func(_p: Vector3, _r: int, _c: int) -> Dictionary: return w, PackedVector3Array([base, base, base]))
		1:
			var cols := 40
			var ri := Vector2(0.082, 0.1)
			var BP := PackedVector3Array()
			for rr in 5:
				var t := float(rr) / 4.0
				for c in cols:
					var th := TAU * float(c) / float(cols)
					var rad := ri + Vector2(0.038, 0.034) * t
					var y := 0.03 * t * t * pow(absf(cos(th)), 1.0) + 0.012 * t * t
					BP.append(xf.call(Vector3(cos(th) * rad.x, y, -sin(th) * rad.y)))
			sm.grid("hat", BP, 5, cols, true, func(_p: Vector3, _r: int, _c: int) -> Dictionary: return w, PackedVector3Array(), Callable(), func(_p: Vector3) -> Vector3: return Vector3.UP)
			var CP := PackedVector3Array()
			var rows := 12
			for rr in rows:
				var t := float(rr) / float(rows - 1)
				var a := t * PI / 2
				for c in cols:
					var th := TAU * float(c) / float(cols)
					var k := cos(a) if t > 0.35 else 1.0
					var y := 0.03 + sin(a) * 0.085 if t > 0.35 else t / 0.35 * (0.03 + sin(0.35 * PI / 2) * 0.085)
					CP.append(xf.call(Vector3(cos(th) * ri.x * k * 1.02, y, -sin(th) * ri.y * k * 1.02)))
			sm.grid("hat", CP, rows, cols, true, func(_p: Vector3, _r: int, _c: int) -> Dictionary: return w, PackedVector3Array(), Callable(), func(p: Vector3) -> Vector3: return p - (base + Vector3(0, 0.03, 0)))
			var HP := PackedVector3Array()
			for rr in 2:
				for c in cols:
					var th := TAU * float(c) / float(cols)
					HP.append(xf.call(Vector3(cos(th) * (ri.x * 1.02 + 0.002), 0.004 + rr * 0.016, -sin(th) * (ri.y * 1.02 + 0.002))))
			sm.grid("hatband", HP, 2, cols, true, func(_p: Vector3, _r: int, _c: int) -> Dictionary: return w, PackedVector3Array([base, base]))
		4:
			# touca de pano com aba rígida em volta do rosto
			var hg := _head_gen(2)
			_shell(sm, "hat", hg, C, func(q: Vector3) -> float:
				return smoothstep(-0.07, -0.04, q.z + 0.02 * q.y) * smoothstep(-0.11, -0.06, q.y) if q.z > -0.06 else smoothstep(0.02, 0.05, q.y),
				func(q: Vector3, m: float) -> float: return 0.012 + m * 0.012, func(_p: Vector3, _r: int, _c: int) -> Dictionary: return w, true)
			var FP := PackedVector3Array()
			for rr in 4:
				var t := float(rr) / 3.0
				for c in 24:
					var a := lerpf(-1.45, 1.45, float(c) / 23.0)
					var rad := 0.098 + t * 0.03
					FP.append(C + Vector3(sin(a) * rad * 0.95, 0.04 + cos(a) * 0.035 - absf(sin(a)) * 0.09 + t * 0.012, -cos(a) * rad - t * 0.045 + 0.02))
			sm.grid("hat", FP, 4, 24, false, func(_p: Vector3, _r: int, _c: int) -> Dictionary: return w, PackedVector3Array(), Callable(), func(p: Vector3) -> Vector3: return p - C)
	var mesh := sm.build(AABB_H)
	_cache[key] = mesh
	return mesh
