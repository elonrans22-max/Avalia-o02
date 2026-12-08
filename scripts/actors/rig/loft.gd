class_name Loft
extends RefCounted
## Malhas orgânicas feitas de seções (loft), tubos curvos e elipsoides, com
## cor por vértice e UV em metros (U em volta, V ao longo do eixo: os pelos
## correm ao longo de V). Usado pelo gado, pelos urubus e pelas carcaças.
##
## As peças vão para acumuladores (um por material) e viram superfícies de
## uma ArrayMesh no fim (commit).


static func acc() -> Dictionary:
	return {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(),
		"uv2": PackedVector2Array(), "c": PackedColorArray(), "i": PackedInt32Array()}


static func commit(a: Dictionary, mesh: ArrayMesh, material: Material) -> void:
	if a.v.size() == 0:
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = a.v
	arr[Mesh.ARRAY_NORMAL] = a.n
	arr[Mesh.ARRAY_TEX_UV] = a.uv
	arr[Mesh.ARRAY_TEX_UV2] = a.uv2
	arr[Mesh.ARRAY_COLOR] = a.c
	arr[Mesh.ARRAY_INDEX] = a.i
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


static func _cr(p0: float, p1: float, p2: float, p3: float, t: float) -> float:
	var t2 := t * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t2 * t)


## Interpola as seções (Catmull-Rom), sub passos entre cada par.
static func densify(secs: Array, sub: int) -> Array:
	var out: Array = []
	var n := secs.size()
	for i in n - 1:
		var a: Array = secs[maxi(i - 1, 0)]
		var b: Array = secs[i]
		var c: Array = secs[i + 1]
		var d: Array = secs[mini(i + 2, n - 1)]
		for j in sub:
			var t := float(j) / float(sub)
			var row: Array = []
			for f in b.size():
				row.append(_cr(a[f], b[f], c[f], d[f], t))
			out.append(row)
	out.append((secs[n - 1] as Array).duplicate())
	return out


## Loft: secs = [z, topo, base, meia_largura, altura_mais_larga (-1..1), quadratura].
## tf leva o espaço do loft (x lado, y cima, z eixo) para o da peça.
## shade(p: Vector3 na peça, s: -1 base .. 1 topo, c: -1..1 lado, k: 0..1 no eixo) -> Color
## bump(p: Vector3 na peça) -> metros para fora (opcional).
static func loft(a: Dictionary, secs: Array, ring: int, sub: int, tf: Transform3D, shade: Callable,
		bump := Callable(), uv2x := 0.0, caps := true) -> void:
	var ds := densify(secs, sub)
	var rows := ds.size()
	var base: int = a.v.size()
	var P: Array = []
	var C: Array = []
	var zmin: float = ds[0][0]
	var zmax: float = ds[rows - 1][0]
	for i in rows:
		var s: Array = ds[i]
		var z: float = s[0]
		var top: float = s[1]
		var bot: float = s[2]
		var hw: float = maxf(s[3], 0.0)
		var wy: float = s[4]
		var pq: float = maxf(s[5], 1.2)
		var cy := (top + bot) * 0.5
		var hh := maxf((top - bot) * 0.5, 0.0)
		var ex := 2.0 / pq
		var row := PackedVector3Array()
		var cent := tf * Vector3(0, cy, z)
		C.append(cent)
		for r in ring + 1:
			var ang := TAU * float(r % ring) / float(ring) - PI * 0.5
			var sn := sin(ang)
			var cs := cos(ang)
			var sx := signf(cs) * pow(absf(cs), ex)
			var sy := signf(sn) * pow(absf(sn), ex)
			var wm := 1.0 - 0.15 * (sn - wy) * (sn - wy)
			var loc := Vector3(hw * sx * wm, cy + hh * sy, z)
			if bump.is_valid():
				var dirv := Vector3(loc.x, loc.y - cy, 0.0)
				if dirv.length_squared() > 1e-8:
					loc += dirv.normalized() * float(bump.call(tf * loc))
			row.append(tf * loc)
		P.append(row)
	# normais por diferenças centrais, sempre para fora do eixo
	for i in rows:
		var row: PackedVector3Array = P[i]
		var prv: PackedVector3Array = P[maxi(i - 1, 0)]
		var nxt: PackedVector3Array = P[mini(i + 1, rows - 1)]
		var s: Array = ds[i]
		var k := (float(s[0]) - zmin) / maxf(zmax - zmin, 1e-5)
		var arc := 0.0
		for r in ring + 1:
			var p := row[r]
			if r > 0:
				arc += p.distance_to(row[r - 1])
			var tr := row[(r + 1) % ring] - row[(r - 1 + ring) % ring]
			var ta := nxt[r] - prv[r]
			var nrm := tr.cross(ta)
			var out := p - (C[i] as Vector3)
			if nrm.length_squared() < 1e-12:
				nrm = out if out.length_squared() > 1e-12 else (tf.basis * Vector3(0, 0, 1 if i > 0 else -1))
			nrm = nrm.normalized()
			if nrm.dot(out) < 0.0:
				nrm = -nrm
			var ang := TAU * float(r % ring) / float(ring) - PI * 0.5
			a.v.append(p)
			a.n.append(nrm)
			a.uv.append(Vector2(arc, float(s[0])))
			a.uv2.append(Vector2(uv2x, k))
			a.c.append(shade.call(p, sin(ang), cos(ang), k))
	# triângulos no sentido horário visto de fora (frente no Godot)
	var w := ring + 1
	var flip := false
	var mi := rows / 2
	var pa: Vector3 = (P[mi] as PackedVector3Array)[ring / 4]
	var pb: Vector3 = (P[mi] as PackedVector3Array)[ring / 4 + 1]
	var pc: Vector3 = (P[mini(mi + 1, rows - 1)] as PackedVector3Array)[ring / 4]
	var fn := (pb - pa).cross(pc - pa)
	if fn.dot(a.n[base + mi * w + ring / 4]) > 0.0:
		flip = true
	for i in rows - 1:
		for r in ring:
			var i0 := base + i * w + r
			var i1 := i0 + 1
			var i2 := i0 + w
			var i3 := i2 + 1
			if flip:
				a.i.append_array([i0, i2, i1, i1, i2, i3])
			else:
				a.i.append_array([i0, i1, i2, i1, i3, i2])
	if caps:
		for e in 2:
			var ri := 0 if e == 0 else rows - 1
			var s: Array = ds[ri]
			if float(s[3]) < 0.004:
				continue
			var cen: Vector3 = C[ri]
			var ax := tf.basis * Vector3(0, 0, -1.0 if e == 0 else 1.0)
			ax = ax.normalized()
			var ci: int = a.v.size()
			a.v.append(cen + ax * 0.002)
			a.n.append(ax)
			a.uv.append(Vector2(0, float(s[0])))
			a.uv2.append(Vector2(uv2x, float(e)))
			a.c.append(shade.call(cen, 0.0, 0.0, float(e)))
			var rb := base + ri * w
			for r in ring:
				var q0: Vector3 = a.v[rb + r]
				var q1: Vector3 = a.v[rb + r + 1]
				var f2 := (q1 - q0).cross(cen - q0)
				if f2.dot(ax) > 0.0:
					a.i.append_array([rb + r, ci, rb + r + 1])
				else:
					a.i.append_array([rb + r, rb + r + 1, ci])


## Tubo ao longo de um caminho (chifre, osso, costela, cauda), raio por ponto.
## shade(p, k) -> Color, k = 0..1 ao longo do caminho.
static func tube(a: Dictionary, path: Array, radii: Array, ring: int, shade: Callable, uv2x := 0.0, flat := 1.0) -> void:
	var n := path.size()
	if n < 2:
		return
	var base: int = a.v.size()
	var t0: Vector3 = ((path[1] as Vector3) - (path[0] as Vector3)).normalized()
	var up := Vector3.UP if absf(t0.y) < 0.9 else Vector3.RIGHT
	var nx := up.cross(t0).normalized()
	var length := 0.0
	var w := ring + 1
	for i in n:
		var p: Vector3 = path[i]
		var t: Vector3
		if i == 0:
			t = t0
		elif i == n - 1:
			t = (p - (path[i - 1] as Vector3)).normalized()
		else:
			t = ((path[i + 1] as Vector3) - (path[i - 1] as Vector3)).normalized()
		# transporte paralelo do referencial
		nx = (nx - t * nx.dot(t)).normalized()
		var ny := t.cross(nx)
		if i > 0:
			length += p.distance_to(path[i - 1])
		var k := float(i) / float(n - 1)
		var rr: float = radii[i]
		for r in ring + 1:
			var ang := TAU * float(r % ring) / float(ring)
			var d := nx * cos(ang) + ny * sin(ang) * flat
			a.v.append(p + d * rr)
			a.n.append((nx * cos(ang) + ny * sin(ang) / maxf(flat, 0.2)).normalized())
			a.uv.append(Vector2(float(r) / float(ring) * TAU * rr, length))
			a.uv2.append(Vector2(uv2x, k))
			a.c.append(shade.call(p + d * rr, k))
	var pa: Vector3 = a.v[base]
	var pb: Vector3 = a.v[base + 1]
	var pc: Vector3 = a.v[base + w]
	var flip := (pb - pa).cross(pc - pa).dot(a.n[base]) > 0.0
	for i in n - 1:
		for r in ring:
			var i0 := base + i * w + r
			var i1 := i0 + 1
			var i2 := i0 + w
			var i3 := i2 + 1
			if flip:
				a.i.append_array([i0, i2, i1, i1, i2, i3])
			else:
				a.i.append_array([i0, i1, i2, i1, i3, i2])
	# tampa da ponta
	if float(radii[n - 1]) > 0.002:
		var end: Vector3 = path[n - 1]
		var tl := (end - (path[n - 2] as Vector3)).normalized()
		var ci: int = a.v.size()
		a.v.append(end + tl * float(radii[n - 1]) * 0.6)
		a.n.append(tl)
		a.uv.append(Vector2(0, length))
		a.uv2.append(Vector2(uv2x, 1.0))
		a.c.append(shade.call(end, 1.0))
		var rb := base + (n - 1) * w
		for r in ring:
			var q0: Vector3 = a.v[rb + r]
			var q1: Vector3 = a.v[rb + r + 1]
			if (q1 - q0).cross(end - q0).dot(tl) > 0.0:
				a.i.append_array([rb + r, ci, rb + r + 1])
			else:
				a.i.append_array([rb + r, rb + r + 1, ci])


## Elipsoide (úbere, olho, narina, tufo): raios rx, ry, rz em tf.
static func ellipsoid(a: Dictionary, tf: Transform3D, r: Vector3, ring: int, rows: int, shade: Callable, uv2x := 0.0, bump := Callable()) -> void:
	var secs: Array = []
	for i in rows + 1:
		var u := float(i) / float(rows)
		var z := -r.z * cos(u * PI)
		var f := sin(u * PI)
		f = maxf(f, 0.0)
		secs.append([z, r.y * f, -r.y * f, r.x * f, 0.0, 2.0])
	loft(a, secs, ring, 1, tf, func(p, s, c, k): return shade.call(p, s, c, k), bump, uv2x, false)


## Folha chata com contorno dado (orelha, pena, pedaço de couro): pts em XZ
## (y = espessura para cima e para baixo), triangulada em leque a partir do centro.
static func leaf(a: Dictionary, tf: Transform3D, pts: Array, thick: float, shade: Callable, uv2x := 0.0, cup := 0.0) -> void:
	var n := pts.size()
	var cen := Vector3.ZERO
	for p in pts:
		cen += p
	cen /= float(n)
	for side in 2:
		var sy := 1.0 if side == 0 else -1.0
		var base: int = a.v.size()
		var nrm := (tf.basis * Vector3(0, sy, 0)).normalized()
		var cc := cen + Vector3(0, sy * thick - cup, 0)
		a.v.append(tf * cc)
		a.n.append(nrm)
		a.uv.append(Vector2(cc.x, cc.z))
		a.uv2.append(Vector2(uv2x, 0.0))
		a.c.append(shade.call(cc, sy, 0.0, 0.0))
		for p in pts:
			var q: Vector3 = p + Vector3(0, sy * thick * 0.3, 0)
			a.v.append(tf * q)
			a.n.append(nrm)
			a.uv.append(Vector2(q.x, q.z))
			a.uv2.append(Vector2(uv2x, 1.0))
			a.c.append(shade.call(q, sy, 0.0, 1.0))
		for i in n:
			var i0 := base + 1 + i
			var i1 := base + 1 + (i + 1) % n
			var pa: Vector3 = a.v[base]
			var pb: Vector3 = a.v[i0]
			var pc: Vector3 = a.v[i1]
			if (pb - pa).cross(pc - pa).dot(nrm) > 0.0:
				a.i.append_array([base, i1, i0])
			else:
				a.i.append_array([base, i0, i1])
