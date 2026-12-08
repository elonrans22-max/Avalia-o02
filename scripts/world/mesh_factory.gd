class_name MF
extends RefCounted
## Fábrica de malhas, materiais e texturas procedurais (todo o visual do jogo
## é gerado em código — sem modelos externos).

static var _mats := {}
static var _tex := {}
static var _meshes := {}
static var window_mat: StandardMaterial3D
static var lamp_mat: StandardMaterial3D
static var window_in_mat: StandardMaterial3D
static var stained_mat: ShaderMaterial
static var shader_mats: Array[ShaderMaterial] = []   # materiais com wind_time
static var blade_mats: Array[ShaderMaterial] = []    # capim de fios: vento e pisoteio


# ------------------------------------------------------------ texturas
static func noise_tex() -> NoiseTexture2D:
	if _tex.has("noise"):
		return _tex["noise"]
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.012
	n.fractal_octaves = 5
	n.seed = 7
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.noise = n
	t.generate_mipmaps = true
	_tex["noise"] = t
	return t


static func normal_tex() -> NoiseTexture2D:
	if _tex.has("normal"):
		return _tex["normal"]
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.frequency = 0.03
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 3
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	n.seed = 11
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = 6.0
	t.noise = n
	t.generate_mipmaps = true
	_tex["normal"] = t
	return t


static func water_normal_tex(seed: int) -> NoiseTexture2D:
	var key := "wn%d" % seed
	if _tex.has(key):
		return _tex[key]
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = 0.02
	n.fractal_octaves = 3
	n.seed = seed
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = 3.0
	t.noise = n
	_tex[key] = t
	return t


static func cloud_tex() -> NoiseTexture2D:
	if _tex.has("cloud"):
		return _tex["cloud"]
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.006
	n.fractal_octaves = 6
	n.fractal_gain = 0.55
	n.seed = 3
	var t := NoiseTexture2D.new()
	t.width = 1024
	t.height = 1024
	t.seamless = true
	t.noise = n
	_tex["cloud"] = t
	return t


# ------------------------------------------------------------ materiais
static func mat(color: Color, rough := 0.9, metal := 0.0, key_extra := "") -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f%s" % [color.to_html(), rough, metal, key_extra]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	_mats[key] = m
	return m


static func cloth_mat(color: Color) -> StandardMaterial3D:
	var key := "cloth_" + color.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	m.normal_enabled = true
	m.normal_texture = normal_tex()
	m.normal_scale = 0.25
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(4, 4, 4)
	m.rim_enabled = true
	m.rim = 0.15
	_mats[key] = m
	return m


static func skin_mat(color: Color) -> StandardMaterial3D:
	var key := "skin_" + color.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.65
	m.subsurf_scatter_enabled = true
	m.subsurf_scatter_strength = 0.3
	_mats[key] = m
	return m


static func wood_mat(base: Color, alt: Color, axis := 0, paint := 0.0, paint_col := Color(0.6, 0.2, 0.15), width := 0.22) -> ShaderMaterial:
	var key := "wood_%s_%s_%d_%.2f_%s_%.2f" % [base.to_html(), alt.to_html(), axis, paint, paint_col.to_html(), width]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/wood.gdshader")
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("alt_color", alt)
	m.set_shader_parameter("plank_axis", axis)
	m.set_shader_parameter("paint_amount", paint)
	m.set_shader_parameter("paint_color", paint_col)
	m.set_shader_parameter("plank_width", width)
	m.set_shader_parameter("noise_tex", noise_tex())
	wall_textures(m)
	_mats[key] = m
	return m


## Fotos de parede (Poly Haven, CC0): veio de madeira gasta com rachaduras,
## tinta descascada (só a máscara de onde caiu) e reboco de barro rachado.
## Os shaders de madeira, tábuas de Águas Claras e adobe usam o que precisarem.
static func wall_textures(m: ShaderMaterial) -> void:
	m.set_shader_parameter("grain_tex", load("res://textures/walls/rough_wood_diff.jpg"))
	m.set_shader_parameter("grain_nrm", load("res://textures/walls/rough_wood_nor_gl.jpg"))
	m.set_shader_parameter("peel_tex", load("res://textures/walls/wood_peeling_paint_weathered_diff.jpg"))
	m.set_shader_parameter("plaster_tex", load("res://textures/walls/clay_block_wall_diff.jpg"))
	m.set_shader_parameter("plaster_nrm", load("res://textures/walls/clay_block_wall_nor_gl.jpg"))


static func rock_mat(variant := 0) -> ShaderMaterial:
	var key := "rock%d" % variant
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rock.gdshader")
	m.set_shader_parameter("noise_tex", noise_tex())
	m.set_shader_parameter("detail_normal", normal_tex())
	# fotos de rocha (Poly Haven, CC0): paredão em camadas, granito avermelhado
	# manchado e arenito gasto claro
	var ta := "rock_face"
	var tb := "tiger_rock"
	if variant == 1 or variant == 2:  # rocha mais clara/acinzentada
		m.set_shader_parameter("color_a", Color(0.58, 0.47, 0.38))
		m.set_shader_parameter("color_b", Color(0.72, 0.62, 0.5))
		m.set_shader_parameter("color_c", Color(0.4, 0.33, 0.28))
		m.set_shader_parameter("band_scale", 1.4)
		ta = "worn_rock_natural_01"
		m.set_shader_parameter("tex_scale", 0.55)
		m.set_shader_parameter("tex_b_amount", 0.35)
	elif variant == 3:  # pedregulhos caídos das mesas: granito manchado
		ta = "tiger_rock"
		tb = "rock_face"
		m.set_shader_parameter("tex_scale", 0.4)
		m.set_shader_parameter("tex_b_amount", 0.4)
	m.set_shader_parameter("tex_a", load("res://textures/ground/%s_diff.jpg" % ta))
	m.set_shader_parameter("nrm_a", load("res://textures/ground/%s_nor_gl.jpg" % ta))
	m.set_shader_parameter("tex_b", load("res://textures/ground/%s_diff.jpg" % tb))
	m.set_shader_parameter("nrm_b", load("res://textures/ground/%s_nor_gl.jpg" % tb))
	# 0 = mesas, 2 = pedras soltas, 3 = pedregulhos: malhas com oclusão no COLOR
	m.set_shader_parameter("use_vcolor", 0.0 if variant == 1 else 1.0)
	_mats[key] = m
	return m


static func foliage_mat(a: Color, b: Color, sway := 0.05) -> ShaderMaterial:
	var key := "fol_%s_%s_%.2f" % [a.to_html(), b.to_html(), sway]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/foliage.gdshader")
	m.set_shader_parameter("color_a", a)
	m.set_shader_parameter("color_b", b)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("noise_tex", noise_tex())
	shader_mats.append(m)
	_mats[key] = m
	return m


static func metal_mat(color := Color(0.15, 0.14, 0.13)) -> StandardMaterial3D:
	return mat(color, 0.35, 0.85, "metal")


static func get_window_mat() -> StandardMaterial3D:
	if window_mat == null:
		window_mat = StandardMaterial3D.new()
		window_mat.albedo_color = Color(0.08, 0.07, 0.06)
		window_mat.roughness = 0.15
		window_mat.metallic = 0.3
		window_mat.emission_enabled = true
		window_mat.emission = Color(1.0, 0.62, 0.28)
		window_mat.emission_energy_multiplier = 0.0
	return window_mat


## Vidro da janela visto de dentro: claro de dia (céu lá fora), escuro à noite.
static func get_window_in_mat() -> StandardMaterial3D:
	if window_in_mat == null:
		window_in_mat = StandardMaterial3D.new()
		window_in_mat.albedo_color = Color(0.1, 0.1, 0.1)
		window_in_mat.roughness = 0.1
		window_in_mat.emission_enabled = true
		window_in_mat.emission = Color(0.95, 0.9, 0.8)
		window_in_mat.emission_energy_multiplier = 1.2
	return window_in_mat


static func get_stained_mat() -> ShaderMaterial:
	if stained_mat == null:
		stained_mat = ShaderMaterial.new()
		stained_mat.shader = load("res://shaders/stained_glass.gdshader")
	return stained_mat


static func get_lamp_mat() -> StandardMaterial3D:
	if lamp_mat == null:
		lamp_mat = StandardMaterial3D.new()
		lamp_mat.albedo_color = Color(1.0, 0.85, 0.6)
		lamp_mat.emission_enabled = true
		lamp_mat.emission = Color(1.0, 0.65, 0.3)
		lamp_mat.emission_energy_multiplier = 0.3
	return lamp_mat


# ------------------------------------------------------------ primitivas
static func box_mesh(size: Vector3) -> BoxMesh:
	var key := "box_%s" % str(size)
	if _meshes.has(key):
		return _meshes[key]
	var b := BoxMesh.new()
	b.size = size
	_meshes[key] = b
	return b


static func cyl_mesh(top: float, bottom: float, h: float, seg := 12) -> CylinderMesh:
	var key := "cyl_%.5f_%.5f_%.5f_%d" % [top, bottom, h, seg]
	if _meshes.has(key):
		return _meshes[key]
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	_meshes[key] = c
	return c


static func sphere_mesh(r: float, seg := 12) -> SphereMesh:
	var key := "sph_%.5f_%d" % [r, seg]
	if _meshes.has(key):
		return _meshes[key]
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = maxi(4, seg / 2)
	_meshes[key] = s
	return s


static func capsule_mesh(r: float, h: float) -> CapsuleMesh:
	var key := "cap_%.3f_%.3f" % [r, h]
	if _meshes.has(key):
		return _meshes[key]
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0)
	c.radial_segments = 12
	c.rings = 4
	_meshes[key] = c
	return c


static func add_mesh(parent: Node, mesh: Mesh, pos: Vector3, material: Material, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func add_box(parent: Node, size: Vector3, pos: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	return add_mesh(parent, box_mesh(size), pos, material, rot)


static func add_cyl(parent: Node, top: float, bottom: float, h: float, pos: Vector3, material: Material, rot := Vector3.ZERO, seg := 12) -> MeshInstance3D:
	return add_mesh(parent, cyl_mesh(top, bottom, h, seg), pos, material, rot)


static func add_sphere(parent: Node, r: float, pos: Vector3, material: Material, scl := Vector3.ONE, seg := 12) -> MeshInstance3D:
	return add_mesh(parent, sphere_mesh(r, seg), pos, material, Vector3.ZERO, scl)


static func add_collision_box(body: CollisionObject3D, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	cs.rotation = rot
	body.add_child(cs)
	return cs


static func add_collision_cyl(body: CollisionObject3D, r: float, h: float, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	cs.position = pos
	body.add_child(cs)
	return cs


## Junta várias malhas (com transformações) em uma ArrayMesh, uma superfície por material.
## parts: Array de [Mesh, Transform3D, Material]
static func merge(parts: Array) -> ArrayMesh:
	var groups := {}
	var order: Array = []
	for p in parts:
		var m: Material = p[2]
		if not groups.has(m):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[m] = st
			order.append(m)
		var st2: SurfaceTool = groups[m]
		var mesh: Mesh = p[0]
		for s in mesh.get_surface_count():
			st2.append_from(mesh, s, p[1])
	var out := ArrayMesh.new()
	for m in order:
		var st3: SurfaceTool = groups[m]
		st3.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, m)
	return out


static func xf(pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> Transform3D:
	var b := Basis.from_euler(rot).scaled(scl)
	return Transform3D(b, pos)


# ------------------------------------------------------------ malhas orgânicas
## Pedra irregular: elipsoide com lascas planas (planos de fratura), camadas de
## sedimento que recuam em degraus, calombos e aspereza. No COLOR vão a oclusão
## (r: base enterrada e frestas das camadas) e a pátina (g: a casca antiga é
## escura; as faces lascadas, mais novas, ficam claras).
static func rock_mesh(seed: int, radius := 1.0, squash := 0.7, detail := 16) -> ArrayMesh:
	var key := "rock_%d_%.2f_%.2f_%d" % [seed, radius, squash, detail]
	if _meshes.has(key):
		return _meshes[key]
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = detail
	sm.rings = detail / 2
	var arrays := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var cols := PackedColorArray()
	cols.resize(verts.size())
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 0.9
	n.fractal_octaves = 3
	var nf := FastNoiseLite.new()
	nf.seed = seed + 7
	nf.frequency = 3.2
	nf.fractal_octaves = 2
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + 13
	var ax := Vector3(rng.randf_range(0.85, 1.2), 1.0, rng.randf_range(0.75, 1.1))
	# planos de fratura: cada um corta uma "lasca" plana da pedra
	var planes: Array = []
	for k in 7 + rng.randi() % 5:
		var pn := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.3, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
		planes.append([pn, rng.randf_range(0.5, 0.8)])
	var layer_f := rng.randf_range(3.5, 5.5)
	var layer_tilt := Vector2(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.25, 0.25))
	for i in verts.size():
		var v := verts[i]
		var q := v * ax * (1.0 + n.get_noise_3dv(v * 1.3) * 0.16)
		var cut := 0.0
		for pl in planes:
			var pn: Vector3 = pl[0]
			var dd := q.dot(pn) - float(pl[1])
			if dd > 0.0:
				q -= pn * dd
				cut = maxf(cut, minf(dd * 6.0, 1.0))
		# camadas: recuo em degrau na junta entre duas camadas
		var ly := (q.y + q.x * layer_tilt.x + q.z * layer_tilt.y) * layer_f + n.get_noise_2d(q.x * 2.0, q.z * 2.0) * 0.5
		var fr := ly - floorf(ly)
		var joint := smoothstep(0.78, 1.0, fr) + (1.0 - smoothstep(0.0, 0.08, fr))
		joint = minf(joint, 1.0)
		var lf := 1.0 - 0.07 * joint
		q.x *= lf
		q.z *= lf
		# aspereza fina, menor nas faces lascadas
		q += v * nf.get_noise_3dv(v * 2.0) * (0.035 - 0.02 * cut)
		q *= radius
		q.y *= squash
		if q.y < -radius * 0.2:
			q.y = -radius * 0.2 + (q.y + radius * 0.2) * 0.3
		verts[i] = q
		var ao := clampf(0.45 + 0.55 * smoothstep(-0.22 * radius, 0.35 * radius, q.y), 0.0, 1.0) * (1.0 - 0.3 * joint)
		cols[i] = Color(ao, lerpf(0.85, 0.15, cut), 0.0, 1.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in idx:
		st.set_color(cols[i])
		st.add_vertex(verts[i])
	st.generate_normals()
	var out := st.commit()
	_meshes[key] = out
	return out


## Formação de arenito tipo "butte": coluna com degraus/estratos e topo plano.
## Camadas que recuam e ressaltam (cornijas), sulcos verticais de erosão e talude
## de entulho na base; no COLOR vão oclusão e pátina como nas pedras.
static func butte_mesh(seed: int, radius: float, height: float) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 0.6
	n.fractal_octaves = 3
	var ng := FastNoiseLite.new()
	ng.seed = seed + 3
	ng.frequency = 1.0
	ng.fractal_octaves = 2
	var seg := 72
	var rings := 44
	var layers := 7 + seed % 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array = []
	var cgrid: Array = []
	for r in rings + 1:
		var t := float(r) / rings
		var y := t * height
		# perfil: base larga com talude, coluna, leve recuo no topo
		var prof := 1.0
		if t < 0.25:
			prof = lerpf(1.9, 1.05, smoothstep(0.0, 0.25, t))
		elif t > 0.92:
			prof = lerpf(1.0, 0.94, (t - 0.92) / 0.08)
		# degraus de estrato: cada camada tem a sua largura; a dura ressalta
		# (cornija) no topo, a mole recua na junta de baixo
		var lt := t * layers
		var lk := floorf(lt)
		var lfr := lt - lk
		var hard := 0.5 + 0.5 * sin(lk * 2.7 + seed)
		prof *= 1.0 + 0.05 * sin(lk * 2.7 + seed)
		var joint := 1.0 - smoothstep(0.0, 0.12, lfr)
		var cap := smoothstep(0.8, 0.97, lfr) * hard
		prof *= 1.0 - 0.045 * joint + 0.03 * cap
		var row: Array = []
		var crow: Array = []
		for s in seg:
			var a := TAU * s / seg
			var dir := Vector2(cos(a), sin(a))
			var nn := n.get_noise_3d(dir.x * 2.0, t * 3.0, dir.y * 2.0)
			# sulcos verticais (onde a chuva escorre)
			var gul := absf(ng.get_noise_2d(dir.x * 3.0 + dir.y * 0.5, dir.y * 3.0 - dir.x * 0.5 + t * 0.6))
			var gully := 1.0 - 0.09 * (1.0 - smoothstep(0.0, 0.12, gul)) * smoothstep(0.1, 0.35, t)
			var rr := radius * prof * (1.0 + nn * 0.28) * gully
			row.append(Vector3(dir.x * rr, y - 2.0, dir.y * rr))
			var ao := (0.55 + 0.45 * smoothstep(0.0, 0.08, t)) * (1.0 - 0.3 * joint) * (1.0 - 0.25 * (1.0 - gully) / 0.09)
			crow.append(Color(clampf(ao, 0.3, 1.0), 0.75 - 0.35 * cap, 0.0, 1.0))
		grid.append(row)
		cgrid.append(crow)
	for r in rings:
		for s in seg:
			var s2 := (s + 1) % seg
			var a: Vector3 = grid[r][s]
			var b: Vector3 = grid[r][s2]
			var c: Vector3 = grid[r + 1][s]
			var d: Vector3 = grid[r + 1][s2]
			var ca: Color = cgrid[r][s]
			var cb: Color = cgrid[r][s2]
			var cc: Color = cgrid[r + 1][s]
			var cd: Color = cgrid[r + 1][s2]
			st.set_color(ca); st.add_vertex(a)
			st.set_color(cc); st.add_vertex(c)
			st.set_color(cb); st.add_vertex(b)
			st.set_color(cb); st.add_vertex(b)
			st.set_color(cc); st.add_vertex(c)
			st.set_color(cd); st.add_vertex(d)
	# tampa superior
	var top: Array = grid[rings]
	var center := Vector3(0, height - 2.0 + 0.6, 0)
	var ctop := Color(1.0, 0.4, 0.0, 1.0)
	for s in seg:
		var s2 := (s + 1) % seg
		st.set_color(ctop); st.add_vertex(center)
		st.set_color(ctop); st.add_vertex(top[s2])
		st.set_color(ctop); st.add_vertex(top[s])
	st.generate_normals()
	return st.commit()


## Cacto saguaro com braços (malha única).
static func cactus_mesh(variant: int) -> ArrayMesh:
	var key := "cactus%d" % variant
	if _meshes.has(key):
		return _meshes[key]
	var green := cactus_mat()
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + variant
	var parts: Array = []
	var h := rng.randf_range(3.2, 6.0)
	var r := rng.randf_range(0.22, 0.32)
	var trunk := CylinderMesh.new()
	trunk.top_radius = r * 0.9
	trunk.bottom_radius = r
	trunk.height = h
	trunk.radial_segments = 14
	parts.append([trunk, xf(Vector3(0, h * 0.5, 0)), green])
	parts.append([sphere_mesh(r * 0.9, 14), xf(Vector3(0, h, 0)), green])
	var arms := rng.randi_range(0 if variant == 0 else 1, 3)
	for i in arms:
		var ay := rng.randf_range(h * 0.35, h * 0.7)
		var ang := rng.randf() * TAU
		var dir := Vector3(cos(ang), 0, sin(ang))
		var out := rng.randf_range(0.5, 0.8)
		var up := rng.randf_range(0.8, 1.8)
		var ar := r * 0.7
		var horiz := CylinderMesh.new()
		horiz.top_radius = ar
		horiz.bottom_radius = ar
		horiz.height = out
		horiz.radial_segments = 10
		var b := Basis(Vector3(0, 1, 0).cross(dir).normalized(), PI / 2)
		parts.append([horiz, Transform3D(b, Vector3(0, ay, 0) + dir * out * 0.5), green])
		parts.append([sphere_mesh(ar, 10), xf(Vector3(0, ay, 0) + dir * out), green])
		var vert := CylinderMesh.new()
		vert.top_radius = ar * 0.9
		vert.bottom_radius = ar
		vert.height = up
		vert.radial_segments = 10
		parts.append([vert, xf(Vector3(0, ay + up * 0.5, 0) + dir * out), green])
		parts.append([sphere_mesh(ar * 0.9, 10), xf(Vector3(0, ay + up, 0) + dir * out), green])
	var m := merge(parts)
	_meshes[key] = m
	return m


static func cactus_mat() -> StandardMaterial3D:
	if _mats.has("cactus"):
		return _mats["cactus"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.36, 0.44, 0.28)
	m.roughness = 0.75
	m.normal_enabled = true
	m.normal_texture = normal_tex()
	m.normal_scale = 0.6
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.8, 0.15, 0.8)
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.6
	_mats["cactus"] = m
	return m


## Tufo de capim: três planos cruzados com UV para o shader de lâminas.
## Touceira de capim de fios de verdade (geometria fina, sem recorte).
## kind 0: capim seco do deserto (fios finos arqueados, tocos quebrados e
## hastes com espigas); 1: capim verde de pasto (mais baixo e cheio, umas
## espigas); 2: capim rapado pelo gado (curto).
## UV.y: 1 no pé, 0 na ponta. UV.x: sorteio do fio. UV2: x de um lado ao
## outro da lâmina (-1..1), y = 1 nas espiguetas.
## COLOR: r tom do fio, g fase do vento, b haste com semente, a comprimento (m).
static func grass_blades_mesh(kind: int, variant := 0) -> ArrayMesh:
	var key := "gb%d_%d" % [kind, variant]
	if _meshes.has(key):
		return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + kind * 131 + variant * 17
	var A := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(),
		"uv2": PackedVector2Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var nb: int = [58, 52, 46][kind]
	var base_r: float = [0.075, 0.1, 0.13][kind]
	for b in nb:
		var rr := base_r * sqrt(rng.randf())
		var th := rng.randf() * TAU
		var outer := rr / base_r
		var phi := 0.05 + (0.32 if kind == 0 else 0.45) * outer + rng.randf_range(0.0, 0.25)
		var L: float
		match kind:
			0:
				L = rng.randf_range(0.2, 0.48) * (1.15 - 0.35 * outer)
			1:
				L = rng.randf_range(0.13, 0.3) * (1.1 - 0.3 * outer)
			_:
				L = rng.randf_range(0.04, 0.11)
		var tone := rng.randf()
		if kind == 0 and rng.randf() < 0.12:
			L *= 0.3   # toco quebrado
			tone = 0.999
		var w0 := rng.randf_range(0.0032, 0.0062) if kind == 0 else rng.randf_range(0.0045, 0.0085)
		var droop := rng.randf_range(0.25, 1.0) * clampf(L / 0.3, 0.3, 1.6)
		var root := Vector3(cos(th) * rr, 0.0, sin(th) * rr)
		_grass_strip(A, root, th, phi, L, w0, 4 if kind == 0 else 3, droop, rng.randf_range(-0.9, 0.9), tone, rng.randf(), 0.0)
	# hastes com espigas
	var ns: int = [5, 3, 0][kind]
	for k in ns:
		var th := rng.randf() * TAU
		var rr := base_r * 0.5 * sqrt(rng.randf())
		var L := rng.randf_range(0.5, 0.8) if kind == 0 else rng.randf_range(0.3, 0.45)
		var phi := rng.randf_range(0.04, 0.3)
		var pts := _grass_strip(A, Vector3(cos(th) * rr, 0, sin(th) * rr), th, phi, L, 0.0022, 5, 0.12, 0.0, rng.randf(), rng.randf(), 1.0)
		# espiguetas alternadas no último terço
		var spk := 9 if kind == 0 else 7
		for j in spk:
			var t := 0.66 + 0.33 * float(j) / float(spk)
			var fi := t * float(pts.size() - 1)
			var i0 := mini(int(fi), pts.size() - 2)
			var at: Vector3 = (pts[i0] as Vector3).lerp(pts[i0 + 1], fi - float(i0))
			var sdir: Vector3 = ((pts[i0 + 1] as Vector3) - (pts[i0] as Vector3)).normalized()
			var side := Vector3(-sin(th + float(j) * 2.4), 0, cos(th + float(j) * 2.4))
			var d2 := sdir.rotated(side.normalized(), 0.5 * (1.0 if j % 2 == 0 else -1.0))
			var sl := rng.randf_range(0.025, 0.045) * (1.0 - 0.4 * float(j) / float(spk))
			var base: int = A.v.size()
			var sw := 0.0045
			var nrm := (d2.cross(side).normalized() + Vector3.UP * 0.5).normalized()
			for q in [at - side * sw, at + side * sw, at + d2 * sl * 0.55 - side * sw * 0.8, at + d2 * sl * 0.55 + side * sw * 0.8, at + d2 * sl, at + d2 * sl]:
				A.v.append(q)
				A.n.append(nrm)
				A.uv.append(Vector2(rng.randf(), 1.0 - t))
				A.uv2.append(Vector2(0.0, 1.0))
				A.c.append(Color(0.5, 0.5, 1.0, L))
			for tri in [0, 2, 1, 1, 2, 3, 2, 4, 3, 3, 4, 5]:
				A.i.append(base + tri)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = A.v
	arr[Mesh.ARRAY_NORMAL] = A.n
	arr[Mesh.ARRAY_TEX_UV] = A.uv
	arr[Mesh.ARRAY_TEX_UV2] = A.uv2
	arr[Mesh.ARRAY_COLOR] = A.c
	arr[Mesh.ARRAY_INDEX] = A.i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_meshes[key] = m
	return m


## Um fio (tira que afina até a ponta), arqueado para fora e torcido.
## Devolve os pontos do eixo do fio.
static func _grass_strip(A: Dictionary, root: Vector3, th: float, phi: float, L: float, w0: float, segs: int,
		droop: float, twist: float, tone: float, phase: float, stalk: float) -> Array:
	var outv := Vector3(cos(th), 0, sin(th))
	var axis := Vector3(sin(th), 0, -cos(th))
	var dir := Vector3.UP.rotated(axis, phi)
	var p := root
	var pts: Array = [p]
	var base: int = A.v.size()
	for k in segs + 1:
		var t := float(k) / float(segs)
		var side := axis.rotated(dir, twist * t)
		var w := w0 * (1.0 - pow(t, 1.8)) * (0.85 + 0.3 * sin(PI * minf(t * 1.6, 1.0)))
		var fn := dir.cross(side).normalized()
		if fn.y < 0.0:
			fn = -fn
		for sd in [-1.0, 1.0]:
			A.v.append(p + side * w * sd)
			A.n.append((fn + Vector3.UP * 0.45 + side * sd * 0.35).normalized())
			A.uv.append(Vector2(tone, 1.0 - t))
			A.uv2.append(Vector2(sd, 0.0))
			A.c.append(Color(tone, phase, stalk, L))
		if k < segs:
			dir = dir.rotated(axis, droop / float(segs))
			p += dir * (L / float(segs))
			pts.append(p)
	for k in segs:
		var a := base + k * 2
		A.i.append_array(PackedInt32Array([a, a + 2, a + 1, a + 1, a + 2, a + 3]))
	return pts


## Material do capim de fios. dry: capim do deserto; senão, verde de pasto.
static func grass_blade_mat(dry: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/grass_blades.gdshader")
	if not dry:
		m.set_shader_parameter("color_base", Color(0.13, 0.2, 0.06))
		m.set_shader_parameter("color_mid", Color(0.3, 0.44, 0.13))
		m.set_shader_parameter("color_tip", Color(0.5, 0.6, 0.24))
		m.set_shader_parameter("color_alt", Color(0.22, 0.36, 0.12))
		m.set_shader_parameter("color_dead", Color(0.62, 0.56, 0.36))
		m.set_shader_parameter("seed_color", Color(0.5, 0.46, 0.3))
		m.set_shader_parameter("alt_amount", 0.35)
		m.set_shader_parameter("dead_amount", 0.08)
		m.set_shader_parameter("gloss", 0.45)
		m.set_shader_parameter("translucency", 0.75)
	blade_mats.append(m)
	return m


## Touceira antiga em cartões (capim alto do vale): muitos fios finos recortados.
static func grass_clump_mesh() -> ArrayMesh:
	if _meshes.has("grass"):
		return _meshes["grass"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.55
	var h := 0.6
	for i in 3:
		var a := PI * i / 3.0
		var d := Vector3(cos(a), 0, sin(a)) * w
		var p0 := -d
		var p1 := d
		var p2 := d + Vector3(0, h, 0)
		var p3 := -d + Vector3(0, h, 0)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0, 1)); st.add_vertex(p0)
		st.set_uv(Vector2(1, 1)); st.add_vertex(p1)
		st.set_uv(Vector2(1, 0)); st.add_vertex(p2)
		st.set_uv(Vector2(0, 1)); st.add_vertex(p0)
		st.set_uv(Vector2(1, 0)); st.add_vertex(p2)
		st.set_uv(Vector2(0, 0)); st.add_vertex(p3)
	var m := st.commit()
	_meshes["grass"] = m
	return m


## Arbusto (artemísia): aglomerado de esferas achatadas.
static func bush_mesh(variant: int, material: Material) -> ArrayMesh:
	var key := "bush%d" % variant
	if _meshes.has(key):
		return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 300 + variant
	var parts: Array = []
	for i in 6:
		var p := Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.2, 0.5), rng.randf_range(-0.5, 0.5))
		var s := rng.randf_range(0.35, 0.6)
		parts.append([rock_mesh(400 + variant * 10 + i, 1.0, 0.8, 8), xf(p, Vector3.ZERO, Vector3(s, s * 0.8, s)), material])
	var m := merge(parts)
	_meshes[key] = m
	return m


## Árvore morta / galhos secos.
static func dead_tree_mesh(variant: int) -> ArrayMesh:
	var key := "dtree%d" % variant
	if _meshes.has(key):
		return _meshes[key]
	var bark := mat(Color(0.32, 0.27, 0.22), 0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = 500 + variant
	var parts: Array = []
	_branch(parts, bark, rng, Transform3D.IDENTITY, 0.22, 3.5, 0)
	var m := merge(parts)
	_meshes[key] = m
	return m


static func _branch(parts: Array, material: Material, rng: RandomNumberGenerator, base: Transform3D, r: float, length: float, depth: int) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r * 0.6
	c.bottom_radius = r
	c.height = length
	c.radial_segments = 6
	parts.append([c, base * Transform3D(Basis(), Vector3(0, length * 0.5, 0)), material])
	if depth >= 3:
		return
	var tip := base * Transform3D(Basis(), Vector3(0, length, 0))
	var n := rng.randi_range(2, 3)
	for i in n:
		var b := Basis.from_euler(Vector3(rng.randf_range(0.35, 0.8), rng.randf() * TAU, 0))
		_branch(parts, material, rng, tip * Transform3D(b, Vector3.ZERO), r * 0.6, length * rng.randf_range(0.55, 0.75), depth + 1)


## Árvore com folhagem (choupo à beira do rio).
static func cottonwood_mesh(variant: int) -> ArrayMesh:
	var key := "ctree%d" % variant
	if _meshes.has(key):
		return _meshes[key]
	var bark := mat(Color(0.35, 0.3, 0.25), 0.95)
	var leaves := foliage_mat(Color(0.33, 0.42, 0.18), Color(0.55, 0.58, 0.25), 0.03)
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + variant
	var parts: Array = []
	var h := rng.randf_range(5.0, 7.0)
	parts.append([cyl_mesh(0.25, 0.45, h, 8), xf(Vector3(0, h * 0.5, 0)), bark])
	for i in 9:
		var p := Vector3(rng.randf_range(-2.2, 2.2), h + rng.randf_range(-1.0, 2.0), rng.randf_range(-2.2, 2.2))
		var s := rng.randf_range(1.4, 2.3)
		parts.append([rock_mesh(800 + i + variant * 20, 1.0, 0.75, 10), xf(p, Vector3.ZERO, Vector3(s, s * 0.8, s)), leaves])
	var m := merge(parts)
	_meshes[key] = m
	return m
