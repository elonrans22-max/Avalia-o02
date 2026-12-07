class_name GunModel
extends Node3D
## Revólver de ação simples e rifle de alavanca com peças móveis.
##
## Espaço da arma: cano para -Z, cabo para baixo (-Y), origem no punho.
## Revólver: o cão arma e gira o tambor 60 graus; cada câmara mostra o
## cartucho (vivo, deflagrado ou vazia); para recarregar abre a portinhola,
## a vareta joga fora os estojos usados um a um e os cartuchos entram girando
## o tambor. Rifle: depois do tiro a alavanca abre, o ferrolho recua, o estojo
## salta para fora girando e o cão fica armado; a recarga empurra cartuchos
## pela portinhola lateral. Os estojos têm física e tilintam ao cair.

enum Kind { REVOLVER, RIFLE }

const BORE_Y_REV := 0.046
const CYL_C := Vector3(0, 0.0355, -0.022)
const CH_R := 0.0105
const BORE_Y_RIF := 0.05
const MAX_CASINGS := 24

static var _mats := {}
static var _meshes := {}
static var _casings: Array[RigidBody3D] = []

var kind := Kind.REVOLVER
var animated := true
var muzzle: Node3D
var auto_cock := false        # o atirador arma o cão de novo depois do tiro
var rounds := 6               # cartuchos vivos
var capacity := 6

var _body: Node3D             # recebe o coice
var _cyl: Node3D
var _hammer: Node3D
var _trigger: Node3D
var _gate: Node3D
var _lever: Node3D
var _bolt: Node3D
var _feed: Node3D             # cartucho entrando na recarga
var _chambers: Array[Node3D] = []
var _state: Array[int] = []   # 0 vazio, 1 vivo, 2 deflagrado
var _top := 0                 # câmara alinhada com o cano

var _hammer_a := 0.0
var _hammer_t := 0.0
var _cyl_a := 0.0
var _cyl_t := 0.0
var _gate_a := 0.0
var _gate_t := 0.0
var _trig := 0.0
var _kick := 0.0
var _kick_v := 0.0
var _lever_ph := -1.0
var _ejected := false
var _feed_t := -1.0
var _queue: Array = []        # [tempo, Callable]
var _reloading := false


static func create(k: int, anim := true) -> GunModel:
	var g := GunModel.new()
	g.kind = k
	g.animated = anim
	return g


func _ready() -> void:
	capacity = 6 if kind == Kind.REVOLVER else 8
	rounds = mini(rounds, capacity)
	_body = Node3D.new()
	add_child(_body)
	if not animated:
		_mi(_body, static_mesh(kind))
		set_process(false)
		return
	if kind == Kind.REVOLVER:
		_build_revolver()
	else:
		_build_rifle()
	muzzle = Node3D.new()
	muzzle.position = Vector3(0, BORE_Y_REV, -0.192) if kind == Kind.REVOLVER else Vector3(0, BORE_Y_RIF, -0.735)
	_body.add_child(muzzle)
	set_rounds(rounds)


# ============================================================ materiais
static func mat(k: int, extra := {}) -> ShaderMaterial:
	var key := str(k) + str(extra)
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/weapons/gun.gdshader")
	m.set_shader_parameter("kind", k)
	for p: String in extra:
		m.set_shader_parameter(p, extra[p])
	_mats[key] = m
	return m


## Transformação com escala nos eixos da própria peça.
static func X(pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot) * Basis.from_scale(scl), pos)


## Caixa afunilada (tronco de pirâmide) ao longo de Z: seção w0 x h0 em z0 e
## w1 x h1 em z1.
static func taper(w0: float, h0: float, w1: float, h1: float, length: float) -> Mesh:
	var key := "taper_%.4f_%.4f_%.4f_%.4f_%.4f" % [w0, h0, w1, h1, length]
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := [Vector3(-w0, -h0, 0), Vector3(w0, -h0, 0), Vector3(w0, h0, 0), Vector3(-w0, h0, 0)]
	var b := [Vector3(-w1, -h1, length), Vector3(w1, -h1, length), Vector3(w1, h1, length), Vector3(-w1, h1, length)]
	var quads := [[a[0], a[1], b[1], b[0]], [a[1], a[2], b[2], b[1]], [a[2], a[3], b[3], b[2]], [a[3], a[0], b[0], b[3]], [a[3], a[2], a[1], a[0]], [b[0], b[1], b[2], b[3]]]
	for q: Array in quads:
		var p0: Vector3 = q[0]
		var p1: Vector3 = q[1]
		var p2: Vector3 = q[2]
		var p3: Vector3 = q[3]
		var n := (p1 - p0).cross(p3 - p0).normalized()
		var c := (p0 + p1 + p2 + p3) * 0.25
		if n.dot(c - Vector3(0, 0, length * 0.5)) < 0.0:
			n = -n
		for tri: Array in [[p0, p1, p2], [p0, p2, p3]]:
			var t0: Vector3 = tri[0]
			var t1: Vector3 = tri[1]
			var t2: Vector3 = tri[2]
			# frente visível do lado da normal (sentido horário no Godot)
			if (t1 - t0).cross(t2 - t0).dot(n) > 0.0:
				var tmp := t1
				t1 = t2
				t2 = tmp
			for v: Vector3 in [t0, t1, t2]:
				st.set_normal(n)
				st.set_uv(Vector2(v.x + v.z, v.y + v.z))
				st.add_vertex(v)
	var m := st.commit()
	_meshes[key] = m
	return m


static func torus(inner: float, outer: float) -> TorusMesh:
	var key := "torus_%.4f_%.4f" % [inner, outer]
	if _meshes.has(key):
		return _meshes[key]
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 18
	t.ring_segments = 8
	_meshes[key] = t
	return t


## Sólido "esticado" ao longo de uma espinha: em cada ponto uma seção
## superelíptica (meia largura em X, meia profundidade no plano da espinha).
## Usado no cabo do revólver (curva de arado) e na coronha.
static func loft(key: String, pts: PackedVector3Array, half_w: PackedFloat32Array, half_d: PackedFloat32Array, expo := 2.6, seg := 20) -> ArrayMesh:
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	var n := pts.size()
	for i in n:
		var tan := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := Vector3.RIGHT
		var fwd := side.cross(tan).normalized()
		var ring := PackedVector3Array()
		for j in seg:
			var a := TAU * float(j) / float(seg)
			var ca := cos(a)
			var sa := sin(a)
			var px := signf(ca) * pow(absf(ca), 2.0 / expo) * half_w[i]
			var pd := signf(sa) * pow(absf(sa), 2.0 / expo) * half_d[i]
			ring.append(pts[i] + side * px + fwd * pd)
		rings.append(ring)
	var tris: Array = []
	for i in n - 1:
		var r0: PackedVector3Array = rings[i]
		var r1: PackedVector3Array = rings[i + 1]
		var c := (pts[i] + pts[i + 1]) * 0.5
		for j in seg:
			var j1 := (j + 1) % seg
			tris.append([r0[j], r0[j1], r1[j1], c])
			tris.append([r0[j], r1[j1], r1[j], c])
	# tampas nas pontas
	for e: int in [0, n - 1]:
		var r: PackedVector3Array = rings[e]
		var out := (pts[e] - pts[1 if e == 0 else n - 2]).normalized()
		for j in seg:
			tris.append([pts[e], r[j], r[(j + 1) % seg], pts[e] - out])
	for t: Array in tris:
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c2: Vector3 = t[2]
		var inside: Vector3 = t[3]
		# sentido horário visto de fora (frente no Godot)
		if (b - a).cross(c2 - a).dot((a + b + c2) / 3.0 - inside) > 0.0:
			var tmp := b
			b = c2
			c2 = tmp
		for v: Vector3 in [a, b, c2]:
			st.set_uv(Vector2(v.x + v.z, v.y))
			st.add_vertex(v)
	st.index()
	st.generate_normals()
	var m := st.commit()
	_meshes[key] = m
	return m


## Espinha do cabo do revólver: de cima (junto da armação) até a base.
static func _rev_grip_spine() -> Array:
	var pts := PackedVector3Array()
	var w := PackedFloat32Array()
	var d := PackedFloat32Array()
	var n := 9
	for i in n:
		var t := float(i) / float(n - 1)
		# curva de "cabo de arado": desce e vai para trás, abrindo na base
		var y := 0.016 - t * 0.092
		var z := 0.028 + t * 0.018 + t * t * t * 0.012
		pts.append(Vector3(0, y, z))
		w.append(0.0118 + 0.0022 * t)
		d.append(0.0165 + 0.0035 * t * t - 0.002 * sin(t * PI))
	return [pts, w, d]


## Arredonda os cantos de um contorno 2D (z, y) com curvas (filetes).
static func round_poly(pts: PackedVector2Array, r: float, n := 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	var m := pts.size()
	for i in m:
		var p := pts[i]
		var a := pts[(i - 1 + m) % m]
		var b := pts[(i + 1) % m]
		var u := (a - p)
		var v := (b - p)
		var lu := u.length()
		var lv := v.length()
		u /= lu
		v /= lv
		var ang := acos(clampf(u.dot(v), -1.0, 1.0))
		if ang > PI - 0.05:
			out.append(p)
			continue
		var t := minf(r / tan(ang * 0.5), minf(lu, lv) * 0.45)
		var p0 := p + u * t
		var p1 := p + v * t
		for k in n + 1:
			var f := float(k) / float(n)
			out.append(p0.lerp(p, f).lerp(p.lerp(p1, f), f))
	return out


## Peça de metal "recortada" de perfil: o contorno lateral (z, y) é
## extrudado na largura (eixo X, de -half_w a +half_w) com as quinas
## arredondadas em toda a volta (chanfro curvo de raio bevel).
static func slab(key: String, profile: PackedVector2Array, half_w: float, bevel: float, fillet := 0.002, nb := 3) -> ArrayMesh:
	if _meshes.has(key):
		return _meshes[key]
	var poly := round_poly(profile, fillet)
	var m := poly.size()
	# orientação do contorno (área com sinal) para achar o lado de fora
	var area := 0.0
	for i in m:
		var a := poly[i]
		var b := poly[(i + 1) % m]
		area += a.x * b.y - b.x * a.y
	var ccw := area > 0.0
	var out_n := PackedVector2Array()   # normal de fora em cada vértice
	var edge_n := PackedVector2Array()  # normal de fora de cada aresta
	for i in m:
		var d := (poly[(i + 1) % m] - poly[i]).normalized()
		edge_n.append(Vector2(d.y, -d.x) if ccw else Vector2(-d.y, d.x))
	for i in m:
		var n0 := edge_n[(i - 1 + m) % m]
		var n1 := edge_n[i]
		var nn := (n0 + n1).normalized()
		var c := maxf(nn.dot(n1), 0.35)
		out_n.append(nn / c)
	# camadas ao longo da largura: chanfro curvo nas duas faces
	var lx := PackedFloat32Array()
	var lin := PackedFloat32Array()
	var lnx := PackedFloat32Array()
	for k in nb + 1:
		var ph := PI * 0.5 * (1.0 - float(k) / float(nb))
		lx.append(-(half_w - bevel + bevel * sin(ph)))
		lin.append(bevel * (1.0 - cos(ph)))
		lnx.append(-sin(ph))
	for k in nb + 1:
		var ph := PI * 0.5 * float(k) / float(nb)
		lx.append(half_w - bevel + bevel * sin(ph))
		lin.append(bevel * (1.0 - cos(ph)))
		lnx.append(sin(ph))
	var L := lx.size()
	var ring := func(k: int, i: int) -> Vector3:
		var q := poly[i] - out_n[i] * lin[k]
		return Vector3(lx[k], q.y, q.x)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, nout: Vector3) -> void:
		if (b - a).cross(c - a).dot(nout) > 0.0:
			var tmp := b
			b = c
			c = tmp
		for v: Vector3 in [a, b, c]:
			st.set_uv(Vector2(v.z + v.x, v.y))
			st.add_vertex(v)
	for k in L - 1:
		var nx := (lnx[k] + lnx[k + 1]) * 0.5
		var cs := sqrt(maxf(1.0 - nx * nx, 0.0))
		for i in m:
			var j := (i + 1) % m
			var en := edge_n[i]
			var nout := Vector3(nx, en.y * cs, en.x * cs)
			var a: Vector3 = ring.call(k, i)
			var b: Vector3 = ring.call(k, j)
			var c: Vector3 = ring.call(k + 1, j)
			var d: Vector3 = ring.call(k + 1, i)
			tri.call(a, b, c, nout)
			tri.call(a, c, d, nout)
	# faces laterais
	var inset := PackedVector2Array()
	for i in m:
		inset.append(poly[i] - out_n[i] * bevel)
	var ids := Geometry2D.triangulate_polygon(inset)
	for side: int in [0, L - 1]:
		var nout := Vector3(-1.0 if side == 0 else 1.0, 0, 0)
		for t in range(0, ids.size(), 3):
			tri.call(ring.call(side, ids[t]), ring.call(side, ids[t + 1]), ring.call(side, ids[t + 2]), nout)
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	_meshes[key] = mesh
	return mesh


## Cilindro com as bordas chanfradas (tambor, escudo).
static func round_cyl(r: float, h: float, ch: float, seg := 24) -> Array:
	return [
		[MF.cyl_mesh(r, r, h - ch * 2.0, seg), Transform3D()],
		[MF.cyl_mesh(r - ch, r, ch, seg), Transform3D(Basis(), Vector3(0, h * 0.5 - ch * 0.5, 0))],
		[MF.cyl_mesh(r, r - ch, ch, seg), Transform3D(Basis(), Vector3(0, -h * 0.5 + ch * 0.5, 0))],
	]


static func _hammer_mesh_parts_static() -> Array:
	var out := []
	for hp: Array in _hammer_parts():
		out.append([hp[0], Transform3D(Basis(), Vector3(0, 0.041, 0.011)) * (hp[1] as Transform3D), hp[2]])
	return out


## Cão: corpo recortado arredondado, crista serrilhada e percussor.
static func _hammer_mesh() -> ArrayMesh:
	if _meshes.has("rev_hammer"):
		return _meshes["rev_hammer"]
	var m := MF.merge(_hammer_parts())
	_meshes["rev_hammer"] = m
	return m


static func _hammer_parts() -> Array:
	var parts := [
		[slab("rev_hammer_body", _hammer_profile(), 0.0035, 0.0011, 0.0012), Transform3D(), mat(1)],
		[MF.box_mesh(Vector3(0.0022, 0.0028, 0.0035)), X(Vector3(0, 0.019, -0.0065)), mat(0, {"wear": 0.6})],
	]
	for i in 5:
		var z := 0.0085 + 0.0024 * i
		var y := 0.0292 + (0.0013 if i > 0 else 0.0) - 0.0002 * i
		parts.append([MF.box_mesh(Vector3(0.0068, 0.0009, 0.0011)), X(Vector3(0, y + 0.0004, z), Vector3(-0.12, 0, 0)), mat(1)])
	return parts


## Perfil lateral (z, y) do cão, no espaço do pivô, em repouso.
static func _hammer_profile() -> PackedVector2Array:
	return PackedVector2Array([Vector2(-0.0045, -0.004), Vector2(0.0045, -0.0045), Vector2(0.0075, 0.008),
		Vector2(0.0105, 0.0175), Vector2(0.0175, 0.0225), Vector2(0.0215, 0.0265), Vector2(0.0195, 0.0305),
		Vector2(0.0085, 0.0292), Vector2(0.0015, 0.0262), Vector2(-0.0045, 0.0222), Vector2(-0.0058, 0.008)])


func _mi(parent: Node3D, m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	parent.add_child(mi)
	return mi


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


# ============================================================ revólver
static func _rev_frame_parts() -> Array:
	var blued := mat(0, {"wear": 0.55})
	var ch := mat(1, {"wear": 0.4})
	var dark := mat(7)
	var grip := mat(5, {"grain_axis": Vector3(0, 1, 0.3), "wear": 0.5})
	var brass := mat(2, {"wear": 0.3})
	var by := BORE_Y_REV
	var parts := [
		# cano redondo com coroa, alma e massa de mira
		[MF.cyl_mesh(0.0078, 0.0078, 0.145, 16), X(Vector3(0, by, -0.1175), Vector3(PI / 2, 0, 0)), blued],
		[MF.cyl_mesh(0.0083, 0.0083, 0.004, 16), X(Vector3(0, by, -0.0475), Vector3(PI / 2, 0, 0)), blued],
		[MF.cyl_mesh(0.0058, 0.0058, 0.004, 12), X(Vector3(0, by, -0.1895), Vector3(PI / 2, 0, 0)), dark],
		[MF.box_mesh(Vector3(0.0024, 0.0068, 0.012)), X(Vector3(0, by + 0.0102, -0.182)), blued],
		# capa e vareta do extrator (lado direito, sob o cano)
		[MF.cyl_mesh(0.0042, 0.0042, 0.098, 10), X(Vector3(0.004, by - 0.0118, -0.098), Vector3(PI / 2, 0, 0)), blued],
		[MF.sphere_mesh(0.0046, 8), X(Vector3(0.004, by - 0.0118, -0.142), Vector3.ZERO, Vector3(1, 1, 0.8)), blued],
		[MF.cyl_mesh(0.0016, 0.0016, 0.02, 6), X(Vector3(0.0075, by - 0.0118, -0.06), Vector3(0, 0, PI / 2)), blued],
		# entalhe de mira na ponte e pino do tambor
		[MF.box_mesh(Vector3(0.0028, 0.0016, 0.022)), X(Vector3(0, 0.0596, 0.0015)), dark],
		[MF.cyl_mesh(0.0023, 0.0023, 0.024, 8), X(Vector3(0, 0.0355, -0.034), Vector3(PI / 2, 0, 0)), blued],
		# parafusos da armação
		[MF.cyl_mesh(0.0022, 0.0022, 0.024, 8), X(Vector3(0, 0.022, -0.035), Vector3(0, 0, PI / 2)), blued],
		[MF.cyl_mesh(0.0022, 0.0022, 0.0275, 8), X(Vector3(0, 0.04, 0.003), Vector3(0, 0, PI / 2)), blued],
		[MF.cyl_mesh(0.0019, 0.0019, 0.0235, 8), X(Vector3(0, 0.0175, 0.008), Vector3(0, 0, PI / 2)), blued],
		# guarda-mato de latão e frente do cabo
		[torus(0.0105, 0.0138), X(Vector3(0, 0.0045, -0.008), Vector3(0, 0, PI / 2), Vector3(1, 1, 1.15)), brass],
		# cabo de nogueira quadriculada em curva de arado, alça traseira de aço
		# acompanhando o dorso e chapa da base
	]
	var sp: Array = _rev_grip_spine()
	var pts: PackedVector3Array = sp[0]
	var hw: PackedFloat32Array = sp[1]
	var hd: PackedFloat32Array = sp[2]
	parts.append([loft("rev_grip", pts, hw, hd), Transform3D(), grip])
	# alça traseira (dorso, aço) e frente do cabo (latão) acompanhando a curva
	var bp := PackedVector3Array()
	var bw := PackedFloat32Array()
	var bd := PackedFloat32Array()
	var fp := PackedVector3Array()
	var fw := PackedFloat32Array()
	var fd := PackedFloat32Array()
	for i in pts.size():
		var tan := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var fwd := Vector3.RIGHT.cross(tan).normalized()
		bp.append(pts[i] - fwd * (hd[i] - 0.0006))
		bw.append(0.0056)
		bd.append(0.0024)
		if i < 4:
			fp.append(pts[i] + fwd * (hd[i] - 0.0004))
			fw.append(0.005)
			fd.append(0.0019)
	parts.append([loft("rev_backstrap", bp, bw, bd, 2.2, 14), Transform3D(), blued])
	parts.append([loft("rev_frontstrap", fp, fw, fd, 2.2, 14), Transform3D(), brass])
	# armação cementada recortada de perfil, com as quinas arredondadas:
	# base sob o tambor + escudo + dorso que contorna o cão até o cabo
	var frame := PackedVector2Array([
		Vector2(-0.054, 0.0168), Vector2(-0.054, 0.0058), Vector2(-0.046, 0.0034), Vector2(0.008, 0.0034),
		Vector2(0.0125, 0.0105), Vector2(0.0465, 0.0122), Vector2(0.0478, 0.0225), Vector2(0.0435, 0.0325),
		Vector2(0.0335, 0.0415), Vector2(0.0205, 0.0482), Vector2(0.0105, 0.0545), Vector2(-0.0026, 0.0545),
		Vector2(-0.0026, 0.0168)])
	parts.append([slab("rev_frame_body", frame, 0.0106, 0.0028, 0.0026), Transform3D(), ch])
	# ponte superior sobre o tambor, até a frente
	var strap := PackedVector2Array([Vector2(-0.054, 0.0535), Vector2(0.0125, 0.0535), Vector2(0.0125, 0.0582),
		Vector2(0.002, 0.0606), Vector2(-0.054, 0.0606)])
	parts.append([slab("rev_topstrap", strap, 0.0079, 0.0022, 0.0018), Transform3D(), ch])
	# frente da armação onde o cano rosqueia
	var front := PackedVector2Array([Vector2(-0.0548, 0.0165), Vector2(-0.0405, 0.0165), Vector2(-0.0405, 0.0606),
		Vector2(-0.0548, 0.0606)])
	parts.append([slab("rev_frame_front", front, 0.0097, 0.0028, 0.003), Transform3D(), ch])
	# escudo de recuo redondo atrás do tambor
	for rp: Array in round_cyl(0.0198, 0.0085, 0.0018, 28):
		parts.append([rp[0], Transform3D(Basis(Vector3.RIGHT, PI / 2), CYL_C + Vector3(0, 0, 0.0232)) * (rp[1] as Transform3D), ch])
	var bot := pts[pts.size() - 1]
	parts.append([MF.cyl_mesh(0.0022, 0.0022, 0.0285, 8), X(Vector3(0, -0.028, 0.035), Vector3(0, 0, PI / 2)), blued])
	parts.append([MF.box_mesh(Vector3(0.0255, 0.003, 0.042)), X(bot + Vector3(0, -0.0003, 0.0), Vector3(-0.15, 0, 0)), blued])
	return parts


static func _rev_cylinder_parts() -> Array:
	var blued := mat(0, {"wear": 0.7})
	var dark := mat(7)
	var parts := []
	for rp: Array in round_cyl(0.0185, 0.038, 0.0016, 32):
		parts.append([rp[0], Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO) * (rp[1] as Transform3D), blued])
	parts += [
		[MF.cyl_mesh(0.0055, 0.0055, 0.008, 10), X(Vector3(0, 0, -0.022), Vector3(PI / 2, 0, 0)), blued],
	]
	for i in 6:
		var a := TAU * float(i) / 6.0 + PI / 6.0
		var r := 0.0178
		# estrias entre as câmaras
		parts.append([MF.box_mesh(Vector3(0.0034, 0.0016, 0.026)), X(Vector3(cos(a) * r, sin(a) * r, 0.003), Vector3(0, 0, a + PI / 2)), dark])
		# bocas das câmaras (vistas pela frente e por trás)
		var ca := TAU * float(i) / 6.0 + PI / 2
		for zf: float in [-0.0191, 0.0191]:
			parts.append([MF.cyl_mesh(0.0053, 0.0053, 0.0004, 12), X(Vector3(cos(ca) * CH_R, sin(ca) * CH_R, zf), Vector3(PI / 2, 0, 0)), dark])
	return parts


func _build_revolver() -> void:
	_mi(_body, _merged("rev_frame", _rev_frame_parts()))
	_cyl = _pivot(_body, CYL_C)
	_mi(_cyl, _merged("rev_cyl", _rev_cylinder_parts()))
	var live := MF.merge([[MF.cyl_mesh(0.0052, 0.0052, 0.036, 10), X(Vector3(0, 0, 0.0008), Vector3(PI / 2, 0, 0)), mat(2)],
		[MF.cyl_mesh(0.0062, 0.0062, 0.0013, 12), X(Vector3(0, 0, 0.0189), Vector3(PI / 2, 0, 0)), mat(2)],
		[MF.cyl_mesh(0.0018, 0.0018, 0.0005, 8), X(Vector3(0, 0, 0.0197), Vector3(PI / 2, 0, 0)), mat(0)],
		[MF.sphere_mesh(0.0049, 10), X(Vector3(0, 0, -0.018), Vector3.ZERO, Vector3(1, 1, 1.2)), mat(4)]])
	var spent := MF.merge([[MF.cyl_mesh(0.0052, 0.0052, 0.036, 10), X(Vector3(0, 0, 0.0008), Vector3(PI / 2, 0, 0)), mat(6)],
		[MF.cyl_mesh(0.0062, 0.0062, 0.0013, 12), X(Vector3(0, 0, 0.0189), Vector3(PI / 2, 0, 0)), mat(6)],
		[MF.cyl_mesh(0.0042, 0.0042, 0.001, 10), X(Vector3(0, 0, -0.0175), Vector3(PI / 2, 0, 0)), mat(7)]])
	for i in 6:
		var ca := TAU * float(i) / 6.0 + PI / 2
		var ch := _pivot(_cyl, Vector3(cos(ca) * CH_R, sin(ca) * CH_R, 0))
		var a := _mi(ch, live)
		a.name = "Live"
		var b := _mi(ch, spent)
		b.name = "Spent"
		_chambers.append(ch)
		_state.append(0)
	# cão com crista serrilhada
	_hammer = _pivot(_body, Vector3(0, 0.041, 0.011))
	var blued := mat(0, {"wear": 0.6})
	var ch_mat := mat(1)
	_mi(_hammer, _hammer_mesh())
	# gatilho
	_trigger = _pivot(_body, Vector3(0, 0.0175, -0.005))
	_mi(_trigger, MF.merge([[MF.box_mesh(Vector3(0.0038, 0.017, 0.0032)), X(Vector3(0, -0.009, 0.002), Vector3(0.35, 0, 0)), blued]]))
	# portinhola de recarga (lado direito, atrás do tambor)
	_gate = _pivot(_body, Vector3(0.0118, 0.022, -0.002))
	_mi(_gate, MF.merge([[MF.box_mesh(Vector3(0.0022, 0.016, 0.0115)), X(Vector3(0.0, 0.008, 0)), ch_mat]]))
	_feed = _pivot(_body, CYL_C)
	var fm := _mi(_feed, live)
	fm.name = "Feed"
	_feed.visible = false


# ============================================================ rifle
static func _rifle_parts() -> Array:
	var blued := mat(0, {"wear": 0.45})
	var dark := mat(7)
	var brass := mat(2, {"engraving": 1.0, "wear": 0.35})
	var stock := mat(3, {"grain_axis": Vector3(0, -0.15, 1), "wear": 0.45})
	var fore := mat(3, {"grain_axis": Vector3(0, 0, 1), "wear": 0.5})
	var by := BORE_Y_RIF
	var parts := [
		# caixa da culatra de latão gravado, com parafusos e argola de sela
		[MF.box_mesh(Vector3(0.03, 0.05, 0.13)), X(Vector3(0, 0.035, -0.048)), brass],
		[MF.box_mesh(Vector3(0.024, 0.012, 0.13)), X(Vector3(0, 0.064, -0.048)), brass],
		[taper(0.015, 0.025, 0.0125, 0.017, 0.03), X(Vector3(0, 0.025, 0.012)), brass],
		[MF.cyl_mesh(0.0024, 0.0024, 0.032, 8), X(Vector3(0, 0.022, -0.09), Vector3(0, 0, PI / 2)), blued],
		[MF.cyl_mesh(0.0024, 0.0024, 0.032, 8), X(Vector3(0, 0.046, -0.02), Vector3(0, 0, PI / 2)), blued],
		[MF.cyl_mesh(0.0024, 0.0024, 0.032, 8), X(Vector3(0, 0.03, 0.006), Vector3(0, 0, PI / 2)), blued],
		[torus(0.009, 0.012), X(Vector3(-0.0165, 0.03, -0.004), Vector3(0, 0, PI / 2)), blued],
		[MF.cyl_mesh(0.0024, 0.0024, 0.006, 8), X(Vector3(-0.0165, 0.03, -0.004), Vector3(0, 0, PI / 2)), blued],
		# portinhola de carregar (direita)
		[MF.box_mesh(Vector3(0.0016, 0.013, 0.032)), X(Vector3(0.0158, 0.028, -0.07)), blued],
		# janela de ejeção (topo)
		[MF.box_mesh(Vector3(0.012, 0.0008, 0.045)), X(Vector3(0, 0.0703, -0.065)), dark],
		# cano oitavado, alma, alça e massa de mira
		[MF.cyl_mesh(0.0108, 0.0098, 0.62, 8), X(Vector3(0, by, -0.425), Vector3(PI / 2, PI / 8, 0)), blued],
		[MF.cyl_mesh(0.0058, 0.0058, 0.004, 12), X(Vector3(0, by, -0.7345), Vector3(PI / 2, 0, 0)), dark],
		[MF.box_mesh(Vector3(0.0025, 0.0085, 0.01)), X(Vector3(0, by + 0.0135, -0.718)), brass],
		[MF.box_mesh(Vector3(0.028, 0.004, 0.018)), X(Vector3(0, by + 0.012, -0.22)), blued],
		[MF.box_mesh(Vector3(0.006, 0.009, 0.004)), X(Vector3(-0.0085, by + 0.0175, -0.225)), blued],
		[MF.box_mesh(Vector3(0.006, 0.009, 0.004)), X(Vector3(0.0085, by + 0.0175, -0.225)), blued],
		# tubo do carregador com tampa e braçadeiras
		[MF.cyl_mesh(0.0076, 0.0076, 0.5, 12), X(Vector3(0, 0.027, -0.365), Vector3(PI / 2, 0, 0)), blued],
		[MF.cyl_mesh(0.0085, 0.0085, 0.012, 12), X(Vector3(0, 0.027, -0.612), Vector3(PI / 2, 0, 0)), blued],
		[MF.cyl_mesh(0.0042, 0.0042, 0.016, 8), X(Vector3(0.0, 0.035, -0.6), Vector3(0, 0, PI / 2)), blued],
		[MF.cyl_mesh(0.0175, 0.0175, 0.008, 16), X(Vector3(0, 0.0385, -0.6), Vector3(PI / 2, 0, 0), Vector3(0.75, 1.35, 1)), blued],
		[MF.cyl_mesh(0.0175, 0.0175, 0.008, 16), X(Vector3(0, 0.0385, -0.368), Vector3(PI / 2, 0, 0), Vector3(0.75, 1.35, 1)), blued],
		# guarda-mão de nogueira
		[taper(0.0145, 0.016, 0.013, 0.0145, 0.25), X(Vector3(0, 0.036, -0.362)), fore],
	]
	# coronha inteiriça: punho estreito abrindo até a soleira de aço
	var pts := PackedVector3Array()
	var hw := PackedFloat32Array()
	var hd := PackedFloat32Array()
	var n := 12
	for i in n:
		var t := float(i) / float(n - 1)
		var top := 0.038 - 0.02 * t
		var bot := 0.006 - 0.1 * pow(maxf(t - 0.15, 0.0) / 0.85, 0.85)
		pts.append(Vector3(0, (top + bot) * 0.5, 0.008 + 0.322 * t))
		hw.append(0.0118 + 0.0075 * t)
		hd.append((top - bot) * 0.5)
	parts.append([loft("rifle_stock", pts, hw, hd, 2.4, 22), Transform3D(), stock])
	var e := pts[n - 1]
	var tan := (pts[n - 1] - pts[n - 2]).normalized()
	var bas := Basis(Vector3.RIGHT, Vector3.RIGHT.cross(tan).normalized() * -1.0, tan)
	parts.append([MF.box_mesh(Vector3(hw[n - 1] * 2.0 + 0.001, hd[n - 1] * 2.0 + 0.001, 0.006)), Transform3D(bas, e + tan * 0.002), blued])
	parts.append([MF.cyl_mesh(0.0025, 0.0025, hw[n - 1] * 2.0 + 0.003, 8), X(e + tan * 0.001 + Vector3(0, hd[n - 1] * 0.6, 0), Vector3(0, 0, PI / 2)), blued])
	return parts


func _build_rifle() -> void:
	_mi(_body, _merged("rifle", _rifle_parts()))
	var blued := mat(0, {"wear": 0.5})
	var ch_mat := mat(1)
	# ferrolho (desliza para trás ao abrir a alavanca)
	_bolt = _pivot(_body, Vector3(0, 0.061, -0.04))
	_mi(_bolt, MF.merge([
		[MF.box_mesh(Vector3(0.0115, 0.0115, 0.072)), X(Vector3(0, 0, 0)), blued],
		[MF.cyl_mesh(0.0028, 0.0028, 0.006, 8), X(Vector3(0, 0, 0.038), Vector3(PI / 2, 0, 0)), blued],
	]))
	# cão
	_hammer = _pivot(_body, Vector3(0, 0.046, 0.008))
	_mi(_hammer, MF.merge([
		[MF.box_mesh(Vector3(0.0075, 0.03, 0.0095)), X(Vector3(0, 0.015, 0.004), Vector3(-0.2, 0, 0)), ch_mat],
		[MF.box_mesh(Vector3(0.008, 0.005, 0.017)), X(Vector3(0, 0.029, 0.014), Vector3(-0.6, 0, 0)), ch_mat],
	]))
	# gatilho
	_trigger = _pivot(_body, Vector3(0, 0.012, -0.002))
	_mi(_trigger, MF.merge([[MF.box_mesh(Vector3(0.004, 0.016, 0.0035)), X(Vector3(0, -0.008, 0.002), Vector3(0.3, 0, 0)), blued]]))
	# alavanca com argola para os dedos
	_lever = _pivot(_body, Vector3(0, 0.012, -0.098))
	_mi(_lever, MF.merge([
		[MF.box_mesh(Vector3(0.008, 0.006, 0.1)), X(Vector3(0, -0.002, 0.05)), ch_mat],
		[MF.box_mesh(Vector3(0.007, 0.03, 0.007)), X(Vector3(0, -0.017, 0.1), Vector3(0.25, 0, 0)), ch_mat],
		[torus(0.0185, 0.0235), X(Vector3(0, -0.038, 0.122), Vector3(0, 0, PI / 2), Vector3(1, 1, 1.25)), ch_mat],
	]))
	_feed = _pivot(_body, Vector3(0.017, 0.028, -0.07))
	var cart := MF.merge([[MF.cyl_mesh(0.0055, 0.0055, 0.033, 10), X(Vector3(0, 0, 0), Vector3(PI / 2, 0, 0)), mat(2)],
		[MF.sphere_mesh(0.0045, 8), X(Vector3(0, 0, -0.018), Vector3.ZERO, Vector3(1, 1, 1.4)), mat(4)]])
	_mi(_feed, cart)
	_feed.visible = false


func _merged(key: String, parts: Array) -> ArrayMesh:
	if _meshes.has(key):
		return _meshes[key]
	var m := MF.merge(parts)
	_meshes[key] = m
	return m


## Malha única da arma em repouso (coldre, costas, armeiro).
static func static_mesh(k: int) -> ArrayMesh:
	var key := "static_%d" % k
	if _meshes.has(key):
		return _meshes[key]
	var parts: Array
	if k == Kind.REVOLVER:
		parts = _rev_frame_parts()
		for p: Array in _rev_cylinder_parts():
			parts.append([p[0], Transform3D(Basis(), CYL_C) * (p[1] as Transform3D), p[2]])
		for hp: Array in _hammer_mesh_parts_static():
			parts.append(hp)
		parts.append([MF.box_mesh(Vector3(0.0038, 0.017, 0.0032)), X(Vector3(0, 0.009, -0.003), Vector3(0.35, 0, 0)), mat(0)])
	else:
		parts = _rifle_parts()
		parts.append([MF.box_mesh(Vector3(0.0115, 0.0115, 0.072)), X(Vector3(0, 0.061, -0.04)), mat(0)])
		parts.append([MF.box_mesh(Vector3(0.0075, 0.03, 0.0095)), X(Vector3(0, 0.061, 0.012), Vector3(-0.2, 0, 0)), mat(1)])
		parts.append([MF.box_mesh(Vector3(0.008, 0.006, 0.1)), X(Vector3(0, 0.01, -0.048)), mat(1)])
		parts.append([torus(0.0185, 0.0235), X(Vector3(0, -0.026, 0.024), Vector3(0, 0, PI / 2), Vector3(1, 1, 1.25)), mat(1)])
	var m := MF.merge(parts)
	_meshes[key] = m
	return m


# ============================================================ interface
func is_cocked() -> bool:
	return _hammer_t > 0.5


## Ajusta os cartuchos sem animar (ao trocar de arma ou ao criar o NPC).
func set_rounds(n: int) -> void:
	rounds = clampi(n, 0, capacity)
	if kind != Kind.REVOLVER or _chambers.is_empty():
		return
	for i in 6:
		var idx := (_top + i) % 6
		_state[idx] = 1 if i < rounds else (2 if _state[idx] == 2 else 0)
	_refresh_chambers()


func cock() -> void:
	if not animated or is_cocked() or _reloading:
		return
	if kind == Kind.REVOLVER:
		_advance()
		_hammer_t = 1.0
	else:
		_hammer_t = 1.0
	Sfx.play_3d("cock", global_position, -10.0, 0.08, 40.0)


func decock() -> void:
	if _hammer_t > 0.0 and not _reloading:
		_hammer_t = 0.0


## Disparo: o cão cai, o gatilho recua, a arma dá o coice.
func fire() -> void:
	rounds = maxi(rounds - 1, 0)
	if not animated:
		return
	_trig = 1.0
	_kick_v += 26.0 if kind == Kind.REVOLVER else 14.0
	if kind == Kind.REVOLVER and not is_cocked():
		# ação dupla rápida: o tambor gira junto com o disparo
		_advance()
	_hammer_t = 0.0
	_hammer_a = 0.0
	if kind == Kind.REVOLVER:
		_state[_top] = 2
		_refresh_chambers()
		if auto_cock:
			_after(0.16, func() -> void: cock())
	else:
		_after(0.09, func() -> void: _lever_ph = 0.0; _ejected = false; Sfx.play_3d("lever", global_position, -8.0, 0.06, 40.0))


func reload_begin() -> void:
	if not animated or _reloading:
		return
	_reloading = true
	_hammer_t = 0.35 if kind == Kind.REVOLVER else _hammer_t
	if kind == Kind.REVOLVER:
		_gate_t = 1.0
		Sfx.play_3d("gate", global_position, -12.0, 0.05, 30.0)
		# a vareta joga fora os estojos usados, um por vez
		var delay := 0.15
		for i in 6:
			var idx := (_top + i) % 6
			if _state[idx] == 2:
				var k := idx
				_after(delay, func() -> void: _eject_chamber(k))
				delay += 0.13


func load_round() -> void:
	rounds = mini(rounds + 1, capacity)
	if not animated:
		return
	if kind == Kind.REVOLVER:
		# gira até a próxima câmara vazia, na altura da portinhola
		for i in 6:
			var idx := (_top + 1 + i) % 6
			if _state[idx] != 1:
				_top = idx
				_state[idx] = 1
				break
		_cyl_t = -float(_top) * TAU / 6.0 - TAU / 3.0
		_refresh_chambers()
	_feed_t = 0.0
	_feed.visible = true


func reload_end() -> void:
	if not _reloading:
		return
	_reloading = false
	if kind == Kind.REVOLVER:
		_gate_t = 0.0
		_hammer_t = 0.0
		_cyl_t = -float(_top) * TAU / 6.0
		Sfx.play_3d("gate", global_position, -14.0, 0.05, 30.0)


# ============================================================ animação
func _after(t: float, cb: Callable) -> void:
	_queue.append([t, cb])


func _advance() -> void:
	_top = (_top + 1) % 6
	_cyl_t = -float(_top) * TAU / 6.0


func _refresh_chambers() -> void:
	for i in _chambers.size():
		var ch := _chambers[i]
		(ch.get_node("Live") as Node3D).visible = _state[i] == 1
		(ch.get_node("Spent") as Node3D).visible = _state[i] == 2


func _eject_chamber(idx: int) -> void:
	if _state[idx] != 2:
		return
	_state[idx] = 0
	_refresh_chambers()
	_cyl_t = -float(idx) * TAU / 6.0 - TAU / 3.0
	var p := _chambers[idx].global_position
	spawn_casing(self, p, global_transform.basis * Vector3(0.3, -0.5, 0.6), 1)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	# fila de eventos
	for i in range(_queue.size() - 1, -1, -1):
		var q: Array = _queue[i]
		q[0] = float(q[0]) - delta
		if float(q[0]) <= 0.0:
			_queue.remove_at(i)
			(q[1] as Callable).call()
	# cão: arma devagar (polegar), cai de uma vez
	var cock_a := 0.82 if kind == Kind.REVOLVER else 0.62
	var target := _hammer_t * cock_a
	_hammer_a = move_toward(_hammer_a, target, delta * (9.0 if target > _hammer_a else 60.0))
	_hammer.rotation.x = _hammer_a
	_trig = move_toward(_trig, 0.0, delta * 6.0)
	_trigger.rotation.x = _trig * 0.3 + (0.12 if is_cocked() else 0.0)
	# coice: mola amortecida (o cano sobe e volta)
	# subpassos: a mola é rígida e um quadro lento a faria explodir
	var steps := ceili(delta / 0.008)
	var h := delta / float(steps)
	for _i in steps:
		_kick_v += (-_kick * 260.0 - _kick_v * 22.0) * h
		_kick += _kick_v * h
	_kick = clampf(_kick, -0.5, 0.8)
	_body.rotation.x = _kick * 0.5
	_body.position = Vector3(0, 0, _kick * 0.06)
	if kind == Kind.REVOLVER:
		var d := wrapf(_cyl_t - _cyl_a, -PI, PI)
		_cyl_a += clampf(d, -delta * 14.0, delta * 14.0)
		_cyl.rotation.z = _cyl_a
		_gate_a = move_toward(_gate_a, _gate_t, delta * 7.0)
		_gate.rotation.z = -_gate_a * 1.4
	else:
		if _lever_ph >= 0.0:
			_lever_ph += delta / 0.34
			var o := sin(PI * clampf(_lever_ph, 0.0, 1.0))
			_lever.rotation.x = o * 0.95
			_bolt.position.z = -0.04 + o * 0.052
			if o > 0.6:
				_hammer_t = 1.0
			if not _ejected and _lever_ph > 0.42:
				_ejected = true
				spawn_casing(self, _bolt.global_position + global_transform.basis * Vector3(0, 0.012, -0.03), global_transform.basis * Vector3(0.9, 2.6, 0.4), 2)
			if _lever_ph >= 1.0:
				_lever_ph = -1.0
				_lever.rotation.x = 0.0
				_bolt.position.z = -0.04
	if _feed_t >= 0.0:
		_feed_t += delta / 0.2
		var e := clampf(_feed_t, 0.0, 1.0)
		if kind == Kind.REVOLVER:
			# entra por trás da câmara alinhada com a portinhola
			var ca := -PI / 6.0
			_feed.position = CYL_C + Vector3(cos(ca) * CH_R + 0.006 * (1.0 - e), sin(ca) * CH_R, 0.05 * (1.0 - e))
		else:
			_feed.position = Vector3(0.017 + 0.02 * (1.0 - e), 0.028, -0.07 + 0.02 * (1.0 - e))
			_feed.rotation = Vector3(0, 0.6 * (1.0 - e), 0)
		if _feed_t >= 1.0:
			_feed_t = -1.0
			_feed.visible = false


# ============================================================ estojos
static func spawn_casing(from: Node, pos: Vector3, vel: Vector3, k: int) -> void:
	var root := from.get_tree().current_scene
	if root == null:
		return
	var rb: RigidBody3D
	if _casings.size() >= MAX_CASINGS:
		rb = _casings.pop_front()
		if not is_instance_valid(rb):
			rb = null
	if rb == null:
		rb = RigidBody3D.new()
		rb.collision_layer = 0
		rb.collision_mask = 1
		rb.mass = 0.012
		rb.continuous_cd = true
		rb.contact_monitor = true
		rb.max_contacts_reported = 1
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.006
		sh.height = 0.034
		cs.shape = sh
		rb.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = MF.merge([[MF.cyl_mesh(0.0055, 0.0055, 0.034, 10), Transform3D(), mat(6)], [MF.cyl_mesh(0.0062, 0.0062, 0.0014, 10), X(Vector3(0, -0.017, 0)), mat(6)]])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rb.add_child(mi)
		var pm := PhysicsMaterial.new()
		pm.bounce = 0.45
		pm.friction = 0.6
		rb.physics_material_override = pm
		rb.body_entered.connect(func(_b: Node) -> void:
			var hits: int = rb.get_meta("hits", 0)
			if hits < 2 and rb.linear_velocity.length() > 0.4:
				Sfx.play_3d("casing", rb.global_position, -16.0 - hits * 5.0, 0.15, 25.0)
			rb.set_meta("hits", hits + 1))
		root.add_child(rb)
	rb.set_meta("hits", 0)
	rb.freeze = false
	rb.global_position = pos
	rb.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
	rb.linear_velocity = vel + Vector3(randf_range(-0.3, 0.3), randf_range(0, 0.4), randf_range(-0.3, 0.3))
	rb.angular_velocity = Vector3(randf_range(-25, 25), randf_range(-25, 25), randf_range(-25, 25))
	rb.sleeping = false
	_casings.append(rb)
