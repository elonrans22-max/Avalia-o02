class_name Ranching
extends Node3D
## Pastos com gado.
## - Pasto do Rancho Monteiro: cercado de arame farpado em mourões tortos de
##   cedro (cantos com escora em H), porteira aberta, bebedouro redondo de
##   chapa ondulada com boia, cocho de feno, pedra de sal num toco, barro
##   pisoteado em volta da água, capim e bostas (frescas e secas).
##   Rebanho: vacas cara-branca e pretas mochas, um touro e bezerros.
## - Campo aberto ao sul da cidade: gado crioulo de chifres longos pastando
##   solto no capinzal, bebendo no cocho de um catavento.
## Usa um gerador próprio: não mexe no sorteio do resto do mundo.

var terrain: Terrain
var grass_mat: Material
var rng := RandomNumberGenerator.new()
var herds: Array[Herd] = []
var m_post: ShaderMaterial
var m_wire: ShaderMaterial
var m_wood: ShaderMaterial


func build(t: Terrain, grass: Material) -> void:
	terrain = t
	grass_mat = grass
	rng.seed = 4242
	m_post = MF.wood_mat(Color(0.42, 0.4, 0.37), Color(0.55, 0.53, 0.5), 1, 0.0, Color(), 0.08)
	m_wood = MF.wood_mat(Color(0.4, 0.32, 0.24), Color(0.55, 0.46, 0.36), 0)
	m_wire = ShaderMaterial.new()
	m_wire.shader = preload("res://shaders/galvanized.gdshader")
	m_wire.set_shader_parameter("rust", 0.75)
	_ranch_pasture()
	_open_range()


func _h(x: float, z: float) -> float:
	return terrain.get_height(x, z)


# =============================================================== pasto cercado
func _ranch_pasture() -> void:
	var c: Vector2 = Terrain.SITES["ranch"]
	var r := Rect2(c.x + 30.0, c.y + 4.0, 48.0, 60.0)
	var corners := [Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y),
		Vector3(r.end.x, 0, r.end.y), Vector3(r.position.x, 0, r.end.y)]
	var gate_a := Vector3(r.position.x, 0, c.y + 22.0)
	var gate_b := gate_a + Vector3(0, 0, 4.2)
	var body := StaticBody3D.new()
	add_child(body)
	var posts: Array = []
	var wires := Loft.acc()
	# lados: norte, leste, sul, oeste (o oeste tem a porteira)
	_fence(body, posts, wires, corners[0], corners[1])
	_fence(body, posts, wires, corners[1], corners[2])
	_fence(body, posts, wires, corners[2], corners[3])
	_fence(body, posts, wires, corners[3], gate_b)
	_fence(body, posts, wires, gate_a, corners[0])
	for q in corners:
		_h_brace(posts, q, (Vector3(r.get_center().x, 0, r.get_center().y) - q).normalized())
	_gate(gate_a, gate_b)
	var pm := MeshInstance3D.new()
	pm.mesh = MF.merge(posts)
	add_child(pm)
	var wm := ArrayMesh.new()
	Loft.commit(wires, wm, m_wire)
	var wmi := MeshInstance3D.new()
	wmi.mesh = wm
	wmi.visibility_range_end = 140.0
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wmi)
	# bebedouro, cocho de feno e sal
	var tank_p := Vector3(r.position.x + 9.0, 0, r.position.y + 30.0)
	var feed_p := Vector3(r.position.x + 20.0, 0, r.position.y + 12.0)
	var salt_p := Vector3(r.position.x + 15.0, 0, r.position.y + 40.0)
	_stock_tank(body, tank_p)
	_hay_feeder(body, feed_p)
	_salt_block(salt_p)
	_mud(tank_p, 5.5)
	_mud(feed_p, 4.0)
	_mud((gate_a + gate_b) * 0.5 + Vector3(2.5, 0, 0), 3.5)
	_pasture_grass(r)
	_cow_pies(r, 70)
	var herd := Herd.new()
	herd.name = "RebanhoRancho"
	herd.rect = r
	herd.center = Vector3(r.get_center().x, 0, r.get_center().y)
	herd.waters.append(_ground(tank_p))
	herd.feeders.append(_ground(feed_p))
	add_child(herd)
	var list := [
		["hereford", "cow", 0, 1], ["hereford", "calf", 0, 0],
		["hereford", "cow", 1, 0], ["hereford", "cow", 2, 1], ["hereford", "calf", 2, 0],
		["angus", "cow", 0, 0], ["angus", "calf", 1, 0],
		["hereford", "cow", 3, 0], ["angus", "cow", 2, 0],
		["hereford", "bull", 1, 1],
		["hereford", "cow", 4, 1], ["hereford", "calf", 3, 0],
	]
	herd.spawn(list, rng)
	herds.append(herd)


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, _h(p.x, p.z), p.z)


## Uma linha de cerca: mourões de cedro tortos a cada ~3,2 m e quatro fios de
## arame farpado com barriga entre os mourões e farpas a cada palmo.
func _fence(body: StaticBody3D, posts: Array, wires: Dictionary, a: Vector3, b: Vector3) -> void:
	var d := b - a
	d.y = 0
	var L := d.length()
	var n := maxi(1, int(round(L / 3.2)))
	var tops: Array[Vector3] = []
	var dirn := d / L
	for i in n + 1:
		var p := a + d * (float(i) / n)
		p.y = _h(p.x, p.z)
		var lean := Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05))
		var hgt := rng.randf_range(1.3, 1.45)
		var rad := rng.randf_range(0.055, 0.075)
		var up := (Vector3.UP + lean).normalized()
		var bas := Basis()
		if lean.length() > 0.001:
			bas = Basis(Vector3.UP.cross(up).normalized(), Vector3.UP.angle_to(up))
		bas = bas * Basis(Vector3.UP, rng.randf() * TAU)
		posts.append([MF.cyl_mesh(rad * 0.85, rad, hgt + 0.3, 7), Transform3D(bas, p + up * (hgt * 0.5 - 0.15)), m_post])
		tops.append(p + up * 0.0)
	for i in n:
		var p0: Vector3 = tops[i]
		var p1: Vector3 = tops[i + 1]
		for hy: float in [0.42, 0.68, 0.94, 1.2]:
			var path: Array = []
			var rad: Array = []
			for j in 7:
				var f := float(j) / 6.0
				var q := p0.lerp(p1, f) + Vector3(0, hy - 0.035 * sin(PI * f) + 0.012 * (f - 0.5) * hy, 0)
				# o arame passa por fora do mourão
				q += dirn.cross(Vector3.UP) * 0.07
				path.append(q)
				rad.append(0.0045)
			Loft.tube(wires, path, rad, 4, func(_p, _k): return Color(1, 1, 1), 0.0)
			# farpas: duas pontas cruzadas enroladas no fio
			var seg := p1 - p0
			var nb := int(seg.length() / 0.55)
			for j in nb:
				var f := (float(j) + 0.5) / float(nb)
				var q: Vector3 = p0.lerp(p1, f) + Vector3(0, hy - 0.035 * sin(PI * f) + 0.012 * (f - 0.5) * hy, 0) + dirn.cross(Vector3.UP) * 0.07
				var a1 := Vector3(0, 0.035, 0).rotated(dirn, float(j) * 1.1)
				var a2 := a1.rotated(dirn, PI * 0.5) + dirn * 0.01
				Loft.tube(wires, [q - a1, q + a1], [0.003, 0.0015], 3, func(_p, _k): return Color(1, 1, 1), 0.0)
				Loft.tube(wires, [q - a2, q + a2], [0.003, 0.0015], 3, func(_p, _k): return Color(1, 1, 1), 0.0)
		# barreira (a cerca segura o gado e o jogador)
		var mid := (p0 + p1) * 0.5
		var seg2 := p1 - p0
		var ang := atan2(seg2.x, seg2.z)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.2, 1.4, seg2.length())
		cs.shape = box
		cs.position = mid + Vector3(0, 0.7, 0)
		cs.rotation = Vector3(0, ang, 0)
		body.add_child(cs)


## Escora em H nos cantos (dois mourões, travessa e arame torcido em X).
func _h_brace(posts: Array, q: Vector3, inward: Vector3) -> void:
	var p := Vector3(q.x, _h(q.x, q.z), q.z)
	var p2 := p + inward * 2.4
	p2.y = _h(p2.x, p2.z)
	posts.append([MF.cyl_mesh(0.09, 0.1, 1.8, 8), Transform3D(Basis(), p + Vector3(0, 0.75, 0)), m_post])
	posts.append([MF.cyl_mesh(0.08, 0.09, 1.7, 8), Transform3D(Basis(), p2 + Vector3(0, 0.7, 0)), m_post])
	var mid := (p + p2) * 0.5 + Vector3(0, 1.1, 0)
	var dir := (p2 - p).normalized()
	var bas := Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, PI / 2)
	posts.append([MF.cyl_mesh(0.06, 0.06, 2.4, 7), Transform3D(bas, mid), m_post])


## Porteira de tábuas, aberta, presa por dobradiças de ferro.
func _gate(a: Vector3, b: Vector3) -> void:
	var pa := _ground(a)
	var pb := _ground(b)
	var p: Array = []
	var iron := MF.metal_mat(Color(0.2, 0.18, 0.16))
	for q in [pa, pb]:
		p.append([MF.cyl_mesh(0.1, 0.11, 2.1, 8), Transform3D(Basis(), q + Vector3(0, 0.9, 0)), m_post])
	# folha aberta para dentro do pasto (gira 100 graus na dobradiça de a)
	var leaf := Transform3D(Basis(Vector3.UP, -PI * 0.55), pa + Vector3(0.12, 0, 0))
	var w := 4.0
	for i in 5:
		var y := 0.3 + i * 0.27
		p.append([MF.box_mesh(Vector3(0.04, 0.13, w)), leaf * Transform3D(Basis(), Vector3(0, y, w * 0.5)), m_wood])
	for z in [0.08, w * 0.5, w - 0.08]:
		p.append([MF.box_mesh(Vector3(0.05, 1.3, 0.12)), leaf * Transform3D(Basis(), Vector3(0.04, 0.85, z)), m_wood])
	# travessa diagonal
	var diag := Basis(Vector3.RIGHT, atan2(w - 0.3, 1.05))
	p.append([MF.box_mesh(Vector3(0.04, 0.12, 2.25)), leaf * Transform3D(diag * Basis(Vector3.RIGHT, PI / 2), Vector3(0.05, 0.85, w * 0.5)), m_wood])
	for y in [0.45, 1.3]:
		p.append([MF.box_mesh(Vector3(0.05, 0.05, 0.25)), leaf * Transform3D(Basis(), Vector3(0.06, y, 0.1)), iron])
	var mi := MeshInstance3D.new()
	mi.mesh = MF.merge(p)
	add_child(mi)


## Bebedouro redondo de chapa ondulada galvanizada, com água, boia e cano.
func _stock_tank(body: StaticBody3D, p0: Vector3) -> void:
	var p := _ground(p0)
	var n := Node3D.new()
	n.position = p
	add_child(n)
	var galv := ShaderMaterial.new()
	galv.shader = preload("res://shaders/galvanized.gdshader")
	galv.set_shader_parameter("rust", 0.45)
	var R := 1.25
	var H := 0.62
	# parede ondulada (malha própria: ondas na vertical)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 96
	for side in 2:
		var rr := R if side == 0 else R - 0.025
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var r0 := rr + 0.018 * sin(a0 * 48.0)
			var r1 := rr + 0.018 * sin(a1 * 48.0)
			var v := [Vector3(cos(a0) * r0, 0, sin(a0) * r0), Vector3(cos(a1) * r1, 0, sin(a1) * r1),
				Vector3(cos(a1) * r1, H, sin(a1) * r1), Vector3(cos(a0) * r0, H, sin(a0) * r0)]
			var nn0 := Vector3(cos(a0), 0, sin(a0)) * (1.0 if side == 0 else -1.0)
			var nn1 := Vector3(cos(a1), 0, sin(a1)) * (1.0 if side == 0 else -1.0)
			var ids := [0, 2, 1, 0, 3, 2] if side == 0 else [0, 1, 2, 0, 2, 3]
			for k in ids:
				st.set_normal(nn0 if k == 0 or k == 3 else nn1)
				st.set_uv(Vector2(float(i) / seg * TAU * R, (v[k] as Vector3).y))
				st.add_vertex(v[k])
	var wall := st.commit()
	MF.add_mesh(n, wall, Vector3.ZERO, galv)
	# borda enrolada e fundo
	var rim := TorusMesh.new()
	rim.inner_radius = R - 0.04
	rim.outer_radius = R + 0.03
	rim.rings = 48
	rim.ring_segments = 6
	MF.add_mesh(n, rim, Vector3(0, H, 0), galv, Vector3.ZERO, Vector3(1, 0.6, 1))
	MF.add_cyl(n, R, R, 0.04, Vector3(0, 0.03, 0), galv, Vector3.ZERO, 32)
	# água com reflexo e um pouco de limo verde
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.13, 0.17, 0.12, 0.9)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.roughness = 0.04
	wmat.metallic_specular = 0.7
	wmat.normal_enabled = true
	wmat.normal_texture = MF.water_normal_tex(77)
	wmat.normal_scale = 0.25
	wmat.uv1_scale = Vector3(0.6, 0.6, 0.6)
	MF.add_cyl(n, R - 0.03, R - 0.03, 0.01, Vector3(0, H - 0.1, 0), wmat, Vector3.ZERO, 32)
	# cano da boia e boia
	var iron := MF.metal_mat(Color(0.25, 0.22, 0.2))
	MF.add_cyl(n, 0.03, 0.03, 0.9, Vector3(R - 0.1, 0.5, 0), iron, Vector3(0, 0, 0.0), 8)
	MF.add_cyl(n, 0.025, 0.025, 0.5, Vector3(R - 0.32, H + 0.1, 0), iron, Vector3(0, 0, PI / 2), 8)
	MF.add_sphere(n, 0.09, Vector3(R - 0.55, H - 0.07, 0), MF.mat(Color(0.5, 0.48, 0.44), 0.4, 0.6))
	MF.add_cyl(n, 0.035, 0.035, 6.0, Vector3(R + 3.0, 0.05, 0), iron, Vector3(0, 0, PI / 2), 8)
	MF.add_collision_cyl(body, R + 0.05, H + 0.1, p + Vector3(0, (H + 0.1) * 0.5, 0))


## Cocho de feno: manjedoura de tábuas em V cheia de feno, com fiapos caídos.
func _hay_feeder(body: StaticBody3D, p0: Vector3) -> void:
	var p := _ground(p0)
	var parts: Array = []
	var hay := MF.mat(Color(0.74, 0.63, 0.36), 1.0)
	var hay_d := MF.mat(Color(0.58, 0.48, 0.27), 1.0)
	var L := 3.2
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			parts.append([MF.box_mesh(Vector3(0.12, 1.3, 0.12)), Transform3D(Basis(), p + Vector3(sx * 0.55, 0.65, sz * L * 0.48)), m_wood])
		# grade inclinada de ripas
		for i in 9:
			var z := -L * 0.45 + i * L * 0.9 / 8.0
			parts.append([MF.box_mesh(Vector3(0.04, 0.9, 0.06)), Transform3D(Basis(Vector3.BACK, sx * -0.35), p + Vector3(sx * 0.42, 0.95, z)), m_wood])
		parts.append([MF.box_mesh(Vector3(0.06, 0.12, L)), Transform3D(Basis(), p + Vector3(sx * 0.58, 1.33, 0)), m_wood])
		parts.append([MF.box_mesh(Vector3(0.06, 0.3, L)), Transform3D(Basis(), p + Vector3(sx * 0.3, 0.55, 0)), m_wood])
	parts.append([MF.box_mesh(Vector3(0.66, 0.05, L)), Transform3D(Basis(), p + Vector3(0, 0.45, 0)), m_wood])
	# monte de feno
	for i in 14:
		var q := p + Vector3(rng.randf_range(-0.25, 0.25), 0.78 + rng.randf_range(0.0, 0.3), rng.randf_range(-L * 0.42, L * 0.42))
		parts.append([MF.sphere_mesh(rng.randf_range(0.28, 0.42), 8), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, 0.6, 1.4)), q), hay if i % 3 else hay_d])
	# fiapos caídos no chão
	for i in 60:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.5, 2.2)
		var q := p + Vector3(cos(a) * d * 0.6, 0, sin(a) * d)
		q.y = _h(q.x, q.z) + 0.01
		parts.append([MF.box_mesh(Vector3(0.012, 0.006, rng.randf_range(0.15, 0.35))), Transform3D(Basis(Vector3.UP, rng.randf() * TAU), q), hay if i % 2 else hay_d])
	var mi := MeshInstance3D.new()
	mi.mesh = MF.merge(parts)
	add_child(mi)
	MF.add_collision_box(body, Vector3(1.3, 1.4, L + 0.1), p + Vector3(0, 0.7, 0))


func _salt_block(p0: Vector3) -> void:
	var p := _ground(p0)
	MF.add_cyl(self, 0.22, 0.25, 0.4, p + Vector3(0, 0.2, 0), m_post, Vector3.ZERO, 10)
	# bloco gasto pelas línguas (cantos arredondados)
	var salt := MF.mat(Color(0.82, 0.78, 0.74), 0.55)
	MF.add_box(self, Vector3(0.24, 0.2, 0.24), p + Vector3(0, 0.5, 0), salt, Vector3(0, 0.4, 0))
	MF.add_sphere(self, 0.14, p + Vector3(0, 0.58, 0), salt, Vector3(1.0, 0.45, 1.0), 10)


## Barro pisoteado: malha que acompanha o chão, escura e úmida no meio,
## com pegadas de casco, sumindo nas bordas.
func _mud(p0: Vector3, radius: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/mud.gdshader")
	mat.set_shader_parameter("tex", load("res://textures/ground/cracked_red_ground_diff.jpg"))
	mat.set_shader_parameter("nrm", load("res://textures/ground/cracked_red_ground_nor_gl.jpg"))
	mat.set_shader_parameter("seed", rng.randf() * 50.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 18
	var step := radius * 2.0 / n
	var org := Vector3(p0.x - radius, 0, p0.z - radius)
	for iz in n:
		for ix in n:
			var quad := [Vector2(ix, iz), Vector2(ix + 1, iz), Vector2(ix + 1, iz + 1), Vector2(ix, iz + 1)]
			for k in [0, 1, 2, 0, 2, 3]:
				var g: Vector2 = quad[k]
				var x := org.x + g.x * step
				var z := org.z + g.y * step
				var d := Vector2(x - p0.x, z - p0.z).length() / radius
				st.set_color(Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0)))
				st.set_uv(Vector2(x, z))
				st.set_normal(terrain.get_normal(x, z))
				st.add_vertex(Vector3(x, _h(x, z) + 0.03, z))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _pasture_grass(r: Rect2) -> void:
	var gx: Array[Transform3D] = []
	var grass := MF.grass_clump_mesh()
	for i in 1400:
		var x := rng.randf_range(r.position.x + 0.5, r.end.x - 0.5)
		var z := rng.randf_range(r.position.y + 0.5, r.end.y - 0.5)
		var s := rng.randf_range(0.45, 1.0)
		gx.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(s, s * rng.randf_range(0.5, 1.0), s)), Vector3(x, _h(x, z) - 0.04, z)))
	_mm(grass, gx, grass_mat, 110.0)


## Bostas: frescas (escuras e brilhantes) e secas (claras, rachadas).
func _cow_pies(r: Rect2, count: int) -> void:
	var fresh: Array[Transform3D] = []
	var dry: Array[Transform3D] = []
	for i in count:
		var x := rng.randf_range(r.position.x + 1.0, r.end.x - 1.0)
		var z := rng.randf_range(r.position.y + 1.0, r.end.y - 1.0)
		var s := rng.randf_range(0.7, 1.2)
		var t := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), rng.randf() * TAU, 0)).scaled(Vector3(s, s, s * rng.randf_range(0.8, 1.2))), Vector3(x, _h(x, z), z))
		if rng.randf() < 0.35:
			fresh.append(t)
		else:
			dry.append(t)
	var m_fresh := StandardMaterial3D.new()
	m_fresh.albedo_color = Color(0.16, 0.12, 0.06)
	m_fresh.roughness = 0.28
	var m_dry := StandardMaterial3D.new()
	m_dry.albedo_color = Color(0.42, 0.36, 0.27)
	m_dry.roughness = 0.95
	_mm(_pie_mesh(0), fresh, m_fresh, 60.0)
	_mm(_pie_mesh(1), dry, m_dry, 60.0)


## Bosta: disco irregular em camadas que escorreram uma sobre a outra.
func _pie_mesh(kind: int) -> ArrayMesh:
	var a := Loft.acc()
	var r2 := RandomNumberGenerator.new()
	r2.seed = 77 + kind
	for layer in 3:
		var rad := 0.16 - layer * 0.035
		var h := 0.03 - layer * 0.004
		var secs: Array = []
		for i in 7:
			var u := float(i) / 6.0
			var z := -rad + u * rad * 2.0
			var f := sqrt(maxf(0.0, 1.0 - pow(u * 2.0 - 1.0, 2.0)))
			secs.append([z, h * pow(f, 0.4) + layer * 0.016, 0.0, rad * f * r2.randf_range(0.9, 1.1), 0.6, 3.0])
		Loft.loft(a, secs, 14, 1, Transform3D(Basis(Vector3.UP, layer * 0.9), Vector3(r2.randf_range(-0.02, 0.02), 0, r2.randf_range(-0.02, 0.02))),
			func(_p, _s, _c, _k): return Color(1, 1, 1), Callable(), 0.0)
	var m := ArrayMesh.new()
	Loft.commit(a, m, MF.mat(Color(1, 1, 1)))
	return m


func _mm(mesh: Mesh, xs: Array[Transform3D], material: Material, vis: float) -> void:
	if xs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = material
	mi.visibility_range_end = vis
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# =============================================================== campo aberto
func _open_range() -> void:
	var c := Vector3(-92.0, 0, 552.0)
	var wpos := Vector3(c.x + 14.0, 0, c.z - 6.0)
	wpos.y = _h(wpos.x, wpos.z)
	var w := Windmill.new()
	w.position = wpos
	w.rotation.y = 0.6
	w.tank = true
	w.seed_v = 913
	w.rust = 0.45
	add_child(w)
	# o cocho do catavento fica em (3,3; 0; 2,7) no espaço dele
	var trough := w.transform * Vector3(3.3, 0, 2.7)
	_mud(trough, 5.0)
	_cow_pies(Rect2(c.x - 30.0, c.z - 30.0, 60.0, 60.0), 50)
	var herd := Herd.new()
	herd.name = "GadoSolto"
	herd.center = Vector3(c.x, _h(c.x, c.z), c.z)
	herd.radius = 48.0
	herd.waters.append(_ground(trough))
	add_child(herd)
	var list := [
		["longhorn", "cow", 0, 2], ["longhorn", "calf", 0, 0],
		["longhorn", "cow", 1, 2], ["longhorn", "cow", 2, 2], ["longhorn", "calf", 2, 0],
		["longhorn", "cow", 3, 2], ["longhorn", "bull", 0, 2],
		["longhorn", "cow", 5, 2], ["longhorn", "calf", 1, 0],
		["longhorn", "cow", 6, 2],
	]
	herd.spawn(list, rng)
	herds.append(herd)
