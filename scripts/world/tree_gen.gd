class_name TreeGen
extends RefCounted
## Árvores procedurais do vale de Águas Claras.
##  - broadleaf: choupo/carvalho de copa larga. Tronco que se divide em pernadas,
##    galhos que se abrem e caem com o peso; nas pontas, tufos de cartões de
##    folhas (shader leaves) com normais infladas a partir do centro da copa.
##  - pine: pinheiro em cone, com galhos em verticilos caindo para fora e
##    raminhos de agulhas.
## Os troncos são tubos contínuos (anéis), não cilindros soltos.

static var _cache := {}
static var _mats := {}


## Casca fotografada da Island Tree 02 (Poly Haven, CC0): cor, relevo (normal
## OpenGL), rugosidade e oclusão, projetadas nos três eixos (as fendas correm
## ao longo do tronco e não esticam nos galhos finos). A cor da foto é
## dividida pela média dela, então tint continua mandando no tom.
const BARK := "res://textures/trees/island_tree_02_casca_%s_1k.jpg"
const BARK_MEAN := Color(0.437, 0.401, 0.356)

static func bark_mat(tint := Color(0.36, 0.31, 0.26)) -> StandardMaterial3D:
	var key := "bark_" + tint.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(tint.r / BARK_MEAN.r, tint.g / BARK_MEAN.g, tint.b / BARK_MEAN.b)
	m.albedo_texture = load(BARK % "diff")
	m.uv1_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3(1.1, 0.9, 1.1)   # foto com ~1 m de casca
	m.normal_enabled = true
	m.normal_texture = load(BARK % "nor_gl")
	m.normal_scale = 1.3
	m.roughness_texture = load(BARK % "rough")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.roughness = 1.0
	m.ao_enabled = true
	m.ao_texture = load(BARK % "ao")
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.ao_light_affect = 0.3
	_mats[key] = m
	return m


static func leaf_mat(a: Color, b: Color, needles := false, dry := 0.12, cells := 3.0) -> ShaderMaterial:
	var key := "leaf_%s_%s_%s_%.2f" % [a.to_html(), b.to_html(), str(needles), dry]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/leaves.gdshader")
	m.set_shader_parameter("color_a", a)
	m.set_shader_parameter("color_b", b)
	m.set_shader_parameter("needles", needles)
	m.set_shader_parameter("dry_amount", dry)
	m.set_shader_parameter("cells", cells)
	m.set_shader_parameter("sway", 0.05 if needles else 0.07)
	if not needles:
		# folhas fotografadas da Island Tree 02 (Poly Haven, CC0)
		m.set_shader_parameter("photo", true)
		m.set_shader_parameter("leaf_color", load("res://textures/trees/island_tree_02_folhas_cor_alfa_1k.png"))
		m.set_shader_parameter("leaf_normal", load("res://textures/trees/island_tree_02_folhas_normal_rugosidade_1k.png"))
	MF.shader_mats.append(m)
	_mats[key] = m
	return m


# ------------------------------------------------------------ geometria
## Tubo por uma poligonal, com raio variável; UV v ao longo do comprimento.
static func _tube(st: SurfaceTool, pts: Array[Vector3], radii: Array[float], seg: int) -> void:
	var rings: Array = []
	var v := 0.0
	for i in pts.size():
		var t: Vector3
		if i == 0:
			t = pts[1] - pts[0]
		elif i == pts.size() - 1:
			t = pts[i] - pts[i - 1]
		else:
			t = pts[i + 1] - pts[i - 1]
		t = t.normalized()
		var ref := Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT
		var bx := ref.cross(t).normalized()
		var by := t.cross(bx).normalized()
		var ring: Array = []
		for k in seg + 1:
			var a := TAU * k / seg
			var n := bx * cos(a) + by * sin(a)
			ring.append([pts[i] + n * radii[i], n, Vector2(float(k) / seg, v)])
		if i < pts.size() - 1:
			v += pts[i].distance_to(pts[i + 1]) * 0.5
		rings.append(ring)
	for i in rings.size() - 1:
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for k in seg:
			var q := [r0[k], r1[k], r1[k + 1], r0[k], r1[k + 1], r0[k + 1]]
			for e in q:
				st.set_normal(e[1])
				st.set_uv(e[2])
				st.add_vertex(e[0])


## Cartão de folhas: quadrado centrado em c, com normal n, girado ao redor dela.
static func _card(cards: Array, c: Vector3, n: Vector3, size: float, rot: float, flex: float, stretch := 1.0) -> void:
	var ref := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
	var a := ref.cross(n).normalized()
	var b := n.cross(a).normalized()
	var ca := a * cos(rot) + b * sin(rot)
	var cb := -a * sin(rot) + b * cos(rot)
	cards.append([c, ca * size * 0.5 * stretch, cb * size * 0.5, flex])


static func _write_cards(st: SurfaceTool, cards: Array, center: Vector3, squash: Vector3, inflate := 0.75) -> void:
	for cd in cards:
		var c: Vector3 = cd[0]
		var ea: Vector3 = cd[1]
		var eb: Vector3 = cd[2]
		var flex: float = cd[3]
		var cn := ea.cross(eb).normalized()
		var corners := [c - ea - eb, c + ea - eb, c + ea + eb, c - ea + eb]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		var nrm: Array = []
		for p: Vector3 in corners:
			var radial := ((p - center) / squash).normalized()
			var face := cn if cn.dot(radial) >= 0.0 else -cn
			nrm.append(radial.lerp(face, 1.0 - inflate).normalized())
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_color(Color(flex, 0, 0))
			st.set_normal(nrm[idx])
			st.set_uv(uvs[idx])
			st.add_vertex(corners[idx])


# ------------------------------------------------------------ copa larga
static func broadleaf(variant: int, kind := 0) -> ArrayMesh:
	var key := "bl_%d_%d" % [variant, kind]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + variant * 31 + kind * 977
	var bark := bark_mat(Color(0.38, 0.33, 0.28) if kind == 0 else Color(0.3, 0.26, 0.22))
	var leaves: ShaderMaterial
	if kind == 0:   # choupo: verde mais claro e amarelado
		leaves = leaf_mat(Color(0.24, 0.33, 0.1), Color(0.55, 0.6, 0.22), false, 0.14)
	else:           # carvalho: verde escuro
		leaves = leaf_mat(Color(0.16, 0.24, 0.08), Color(0.36, 0.44, 0.14), false, 0.06)
	var st_b := SurfaceTool.new()
	st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cards: Array = []
	var trunk_h := rng.randf_range(2.4, 3.6)
	var r0 := rng.randf_range(0.32, 0.42)
	# tronco levemente torto, com a base alargada
	var tp: Array[Vector3] = []
	var tr: Array[float] = []
	var lean := Vector3(rng.randf_range(-0.25, 0.25), 1.0, rng.randf_range(-0.25, 0.25)).normalized()
	for i in 6:
		var t := float(i) / 5.0
		var p := lean * trunk_h * t + Vector3(sin(t * 3.0 + variant) * 0.12, 0, cos(t * 2.3 + variant) * 0.1)
		tp.append(p)
		tr.append(r0 * (1.0 + 0.6 * pow(1.0 - t, 4.0)) * (1.0 - 0.25 * t))
	tp[0].y = -0.3
	_tube(st_b, tp, tr, 9)
	var top := tp[tp.size() - 1]
	# pernadas: 3 a 4 galhos grossos abrindo para cima e para fora
	var limbs := rng.randi_range(3, 4)
	var spread := 1.0 if kind == 0 else 1.25
	for i in limbs:
		var az := TAU * (float(i) + rng.randf_range(-0.2, 0.2)) / limbs
		var el := rng.randf_range(0.55, 0.95) / spread
		var dir := Vector3(cos(az) * sin(el), cos(el), sin(az) * sin(el)).normalized()
		_grow(st_b, cards, rng, top - lean * rng.randf_range(0.0, 0.4), dir, rng.randf_range(2.6, 3.6) * spread, tr[tr.size() - 1] * 0.8, 0, kind)
	# centro da copa e achatamento para as normais
	var cc := Vector3.ZERO
	for cd in cards:
		cc += cd[0]
	cc /= maxf(cards.size(), 1)
	var ext := Vector3.ZERO
	for cd in cards:
		var d: Vector3 = cd[0] - cc
		ext = Vector3(maxf(ext.x, absf(d.x)), maxf(ext.y, absf(d.y)), maxf(ext.z, absf(d.z)))
	var sq := Vector3(maxf(ext.x, 1.0), maxf(ext.y, 1.0), maxf(ext.z, 1.0))
	var st_l := SurfaceTool.new()
	st_l.begin(Mesh.PRIMITIVE_TRIANGLES)
	_write_cards(st_l, cards, cc - Vector3(0, sq.y * 0.3, 0), sq)
	var mesh := ArrayMesh.new()
	st_b.generate_tangents()
	st_b.commit(mesh)
	mesh.surface_set_material(0, bark)
	st_l.generate_tangents()
	st_l.commit(mesh)
	mesh.surface_set_material(1, leaves)
	_cache[key] = mesh
	return mesh


static func _grow(st: SurfaceTool, cards: Array, rng: RandomNumberGenerator, base: Vector3, dir: Vector3, length: float, r: float, depth: int, kind: int) -> void:
	var pts: Array[Vector3] = [base]
	var rad: Array[float] = [r]
	var p := base
	var d := dir
	var n := 4
	for i in n:
		# galho serpenteia um pouco e os mais finos cedem ao peso
		d = (d + Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.12, 0.18) - 0.08 * depth, rng.randf_range(-0.25, 0.25))).normalized()
		p += d * length / n
		pts.append(p)
		rad.append(r * (1.0 - 0.6 * float(i + 1) / n))
	_tube(st, pts, rad, 6 if depth == 0 else 5)
	if depth >= 2 or length < 0.8:
		# tufo de folhas na ponta e ao longo do último trecho
		_cluster(cards, rng, p, rng.randf_range(0.9, 1.35), 1.0)
		_cluster(cards, rng, pts[n - 1].lerp(p, 0.3) + Vector3(0, 0.15, 0), rng.randf_range(0.7, 1.0), 0.8)
		return
	var kids := rng.randi_range(2, 3)
	for k in kids:
		var t := rng.randf_range(0.45, 1.0) if k > 0 else 1.0
		var at := pts[int(t * (n - 1))].lerp(pts[mini(int(t * (n - 1)) + 1, n)], fmod(t * (n - 1), 1.0))
		var side := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 0.6), rng.randf_range(-1, 1)).normalized()
		var nd := (d * 0.55 + side * 0.65).normalized()
		if kind == 1:
			nd = (nd + Vector3(0, -0.15, 0)).normalized()
		_grow(st, cards, rng, at, nd, length * rng.randf_range(0.58, 0.75), r * 0.58, depth + 1, kind)
	if depth == 1:
		_cluster(cards, rng, pts[2] + Vector3(0, 0.2, 0), 0.8, 0.6)


static func _cluster(cards: Array, rng: RandomNumberGenerator, c: Vector3, radius: float, flex: float) -> void:
	var cnt := int(10 + radius * 9)
	for i in cnt:
		var o := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.7, 0.9), rng.randf_range(-1, 1))
		if o.length() > 1.0:
			o = o.normalized() * rng.randf()
		var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 1.0), rng.randf_range(-1, 1)).normalized()
		_card(cards, c + o * radius, n, rng.randf_range(0.75, 1.05), rng.randf() * TAU, flex)


# ------------------------------------------------------------ pinheiro
static func pine(variant: int) -> ArrayMesh:
	var key := "pine_%d" % variant
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7300 + variant * 53
	var bark := bark_mat(Color(0.33, 0.25, 0.2))
	var needles := leaf_mat(Color(0.1, 0.18, 0.08), Color(0.24, 0.34, 0.14), true, 0.0)
	var st_b := SurfaceTool.new()
	st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cards: Array = []
	var h := rng.randf_range(10.0, 14.0)
	var tp: Array[Vector3] = []
	var tr: Array[float] = []
	for i in 7:
		var t := float(i) / 6.0
		tp.append(Vector3(sin(t * 4.0 + variant) * 0.08, h * t, cos(t * 3.0) * 0.08))
		tr.append(lerpf(0.3, 0.03, t) * (1.0 + 0.5 * pow(1.0 - t, 5.0)))
	tp[0].y = -0.3
	_tube(st_b, tp, tr, 8)
	var y := 2.2
	while y < h - 0.4:
		var t := (y - 2.2) / (h - 2.2)
		var reach := lerpf(3.2, 0.5, pow(t, 0.9)) * rng.randf_range(0.85, 1.1)
		var count := rng.randi_range(5, 7)
		var a0 := rng.randf() * TAU
		for k in count:
			var az := a0 + TAU * k / count + rng.randf_range(-0.2, 0.2)
			var out := Vector3(cos(az), 0, sin(az))
			var droop := lerpf(-0.35, 0.15, t) + rng.randf_range(-0.1, 0.1)
			var bd := (out + Vector3(0, droop, 0)).normalized()
			var b0 := Vector3(0, y, 0)
			var b1 := b0 + bd * reach
			if reach > 1.2:
				var bp: Array[Vector3] = [b0, b0.lerp(b1, 0.5) + Vector3(0, -0.08 * reach, 0), b1]
				var br: Array[float] = [0.06 * reach / 3.2 + 0.02, 0.03, 0.012]
				_tube(st_b, bp, br, 4)
			# raminhos: cartões quase horizontais ao longo do galho
			var segs := maxi(1, int(reach / 0.9))
			for s in segs:
				var f := (float(s) + 0.6) / segs
				var c := b0.lerp(b1, f) + Vector3(0, -0.12 * reach * f * f, 0)
				var side := bd.cross(Vector3.UP).normalized()
				for j in 2:
					var n := (Vector3.UP + side * rng.randf_range(-0.6, 0.6) + bd * rng.randf_range(-0.3, 0.2)).normalized()
					if j == 1:
						n = (side + Vector3(0, 0.5, 0)).normalized()
					var ref := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
					var a := ref.cross(n).normalized()
					var rot := a.signed_angle_to(bd - n * bd.dot(n), n)
					_card(cards, c, n, rng.randf_range(0.9, 1.25) * clampf(reach / 2.0, 0.6, 1.0), rot, clampf(f * 0.8 + t * 0.4, 0.2, 1.0), 1.4)
		y += rng.randf_range(0.55, 0.8)
	# topo
	_card(cards, Vector3(0, h, 0), Vector3(1, 0.2, 0).normalized(), 0.9, PI / 2, 1.0)
	_card(cards, Vector3(0, h, 0), Vector3(0, 0.2, 1).normalized(), 0.9, PI / 2, 1.0)
	var st_l := SurfaceTool.new()
	st_l.begin(Mesh.PRIMITIVE_TRIANGLES)
	_write_cards(st_l, cards, Vector3(0, h * 0.4, 0), Vector3(3.0, h * 0.6, 3.0), 0.6)
	var mesh := ArrayMesh.new()
	st_b.generate_tangents()
	st_b.commit(mesh)
	mesh.surface_set_material(0, bark)
	st_l.generate_tangents()
	st_l.commit(mesh)
	mesh.surface_set_material(1, needles)
	_cache[key] = mesh
	return mesh
