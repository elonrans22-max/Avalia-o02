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


## Fotos de parede, todas do ambientCG (CC0): veio de madeira "Wood 099" (girada
## para o veio correr de cima a baixo; o relevo é tirado do mapa de altura da
## mesma textura, com o veio saltado como em tábua gasta pelo tempo), máscara de
## tinta descascada tirada da "Painted Wood 002" (branco = onde a tinta verde da
## foto caiu e a madeira aparece) e o reboco velho e quebrado "Plaster 007".
## Os shaders de madeira, tábuas de Águas Claras e adobe usam o que precisarem.
static func wall_textures(m: ShaderMaterial) -> void:
	m.set_shader_parameter("grain_tex", load("res://textures/walls/Wood099_1K-JPG_Color.jpg"))
	m.set_shader_parameter("grain_nrm", load("res://textures/walls/Wood099_1K-JPG_NormalGL_veio.jpg"))
	m.set_shader_parameter("peel_tex", load("res://textures/walls/PaintedWood002_1K-JPG_mascara_descascado.jpg"))
	m.set_shader_parameter("plaster_tex", load("res://textures/walls/Plaster007_1K-JPG_Color.jpg"))
	m.set_shader_parameter("plaster_nrm", load("res://textures/walls/Plaster007_1K-JPG_NormalGL.jpg"))


## Fotos de solo e rocha do ambientCG (CC0), pelo papel que fazem no jogo.
const GROUND_PHOTOS := {
	"red_dirt": "Ground031",    # terra seca rachada em placas
	"trail": "Ground079S",      # chão de terra com cascalho fino (estradas)
	"cliff": "Rock029",         # paredão de arenito laranja do deserto
	"boulder": "Rock039",       # rocha manchada (pedregulhos)
	"pale_rock": "Rock052",     # rocha clara em camadas (pedras soltas)
}


static func ground_photo(role: String, map := "Color") -> Texture2D:
	return load("res://textures/ground/%s_1K-JPG_%s.jpg" % [GROUND_PHOTOS[role], map])


## Alvenaria de pedra de arenito irregular (foto "Bricks 084" do ambientCG, CC0).
## tint escurece/avermelha a foto; tile_m = escala (2,4 = pedras de 10 a 25 cm de
## altura); a foto é 2:1 e cobre 0,7 x tile_m de altura e o dobro de largura.
static func masonry_mat(tint := Color(1, 1, 1), tile_m := 2.4, dust := 0.35) -> ShaderMaterial:
	var key := "masonry_%s_%.2f_%.2f" % [tint.to_html(), tile_m, dust]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/masonry.gdshader")
	const T := "res://textures/stone/Bricks084_1K-JPG_%s.jpg"
	m.set_shader_parameter("color_tex", load(T % "Color"))
	m.set_shader_parameter("normal_tex", load(T % "NormalGL"))
	m.set_shader_parameter("rough_tex", load(T % "Roughness"))
	m.set_shader_parameter("ao_tex", load(T % "AmbientOcclusion"))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("tile_m", tile_m * 0.7)
	m.set_shader_parameter("aspect", 2.0)
	m.set_shader_parameter("dust", dust)
	_mats[key] = m
	return m


static func rock_mat(variant := 0) -> ShaderMaterial:
	var key := "rock%d" % variant
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rock.gdshader")
	m.set_shader_parameter("noise_tex", noise_tex())
	m.set_shader_parameter("detail_normal", normal_tex())
	# fotos de rocha (ambientCG, CC0): paredão de arenito, rocha manchada e
	# rocha clara em camadas
	var ta := "cliff"
	var tb := "boulder"
	if variant == 1 or variant == 2:  # rocha mais clara/acinzentada
		m.set_shader_parameter("color_a", Color(0.58, 0.47, 0.38))
		m.set_shader_parameter("color_b", Color(0.72, 0.62, 0.5))
		m.set_shader_parameter("color_c", Color(0.4, 0.33, 0.28))
		m.set_shader_parameter("band_scale", 1.4)
		ta = "pale_rock"
		m.set_shader_parameter("tex_scale", 0.55)
		m.set_shader_parameter("tex_b_amount", 0.35)
	elif variant == 0:  # paredões e mesas: arenito vermelho-alaranjado
		m.set_shader_parameter("color_a", Color(0.72, 0.33, 0.17))
		m.set_shader_parameter("color_b", Color(0.86, 0.5, 0.29))
		m.set_shader_parameter("color_c", Color(0.52, 0.23, 0.13))
		m.set_shader_parameter("top_color", Color(0.74, 0.52, 0.34))
		m.set_shader_parameter("band_scale", 0.9)
		m.set_shader_parameter("tex_scale", 0.16)
		m.set_shader_parameter("tex_b_amount", 0.3)
	elif variant == 4:  # entulho do talude: blocos do mesmo arenito vermelho
		ta = "cliff"
		tb = "pale_rock"
		m.set_shader_parameter("color_a", Color(0.68, 0.34, 0.19))
		m.set_shader_parameter("color_b", Color(0.8, 0.5, 0.31))
		m.set_shader_parameter("color_c", Color(0.5, 0.25, 0.15))
		m.set_shader_parameter("band_scale", 1.6)
		m.set_shader_parameter("tex_scale", 0.45)
		m.set_shader_parameter("tex_b_amount", 0.35)
	elif variant == 3:  # pedregulhos caídos das mesas: granito manchado
		ta = "boulder"
		tb = "cliff"
		m.set_shader_parameter("tex_scale", 0.4)
		m.set_shader_parameter("tex_b_amount", 0.4)
	m.set_shader_parameter("tex_a", ground_photo(ta))
	m.set_shader_parameter("nrm_a", ground_photo(ta, "NormalGL"))
	m.set_shader_parameter("tex_b", ground_photo(tb))
	m.set_shader_parameter("nrm_b", ground_photo(tb, "NormalGL"))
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


## Formação de arenito tipo "butte" (mesas espalhadas e a pedra perto da cidade):
## agora é o mesmo paredão em blocos de cliff_mesh, no estilo butte.
static func butte_mesh(seed: int, radius: float, height: float) -> ArrayMesh:
	var key := "butte_%d_%.1f_%.1f" % [seed, radius, height]
	if not _meshes.has(key):
		_meshes[key] = cliff_mesh(seed, radius, height, 1)[0]
	return _meshes[key]


## Raio de uma elipse de semi-eixos a (X) e b (Z) na direção do ângulo t.
static func _ell_r(t: float, a: float, b: float) -> float:
	return a * b / sqrt(pow(b * cos(t), 2.0) + pow(a * sin(t), 2.0))


## Paredão de arenito como os dos cânions do deserto: camadas duras viram
## paredes a prumo cortadas por juntas verticais (fendas que separam blocos de
## faces planas, cada um um pouco à frente ou atrás do vizinho, alguns caídos
## deixando um nicho); camadas moles recuam em rampa e deixam patamares por cima
## da camada dura de baixo; onde a mole some por baixo da dura fica um balanço.
## Topo plano (rocha de cobertura) com a borda quebrada, leve mergulho dos
## estratos e base enterrada. No COLOR: oclusão (r), pátina/verniz das faces
## (g) e o tom de cada estrato (b: 0 nada, até 0.5 mais escuro/vinho, acima
## creme). style: 0 mesa larga, 1 butte, 2 agulha. ex: alongamento em X.
## detail 0 = horizonte (poucos blocos, sem arbustos).
## Devolve [ArrayMesh, PackedVector3Array pontos de arbusto (locais)].
static func cliff_mesh(seed: int, radius: float, height: float, style := 0, ex := 1.0, detail := 1) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + 17
	var nshape := FastNoiseLite.new()
	nshape.seed = seed
	nshape.frequency = 0.8
	nshape.fractal_octaves = 3
	var s := clampf(radius / 45.0, 0.35, 2.5)   # escala dos degraus em metros
	var a_ax := radius * ex
	var b_ax := radius
	# blocos em volta: cada junta vertical atravessa todas as camadas
	var perim := PI * (a_ax + b_ax)
	var nb := clampi(int(perim / (8.0 * clampf(s, 0.6, 1.6) if detail > 0 else 24.0 * s)), 10 if detail > 0 else 7, 60 if detail > 0 else 22)
	# larguras desiguais: blocos largos e estreitos
	var ang := PackedFloat32Array()
	var wsum := 0.0
	var wl := PackedFloat32Array()
	for b in nb:
		var w := rng.randf_range(0.45, 1.7)
		wl.append(w)
		wsum += w
	var acc := rng.randf() * TAU / nb
	for b in nb:
		ang.append(acc)
		acc += TAU * wl[b] / wsum
	# reentrâncias: gargantas que a erosão abriu no paredão
	var notches: Array = []
	for q in rng.randi_range(1, 3) if style != 2 else 0:
		notches.append([rng.randf() * TAU, rng.randf_range(0.12, 0.3), rng.randf_range(0.12, 0.3)])
	var foot := PackedFloat32Array()   # raio do contorno da base em cada bloco (início/fim)
	foot.resize(nb * 2)
	for b in nb:
		var a0 := ang[b]
		var a1 := ang[(b + 1) % nb] + (TAU if b == nb - 1 else 0.0)
		var gap := 0.55 * s / radius
		var t0 := a0 + gap
		var t1 := a1 - gap
		for q in 2:
			var t := t0 if q == 0 else t1
			var nn := nshape.get_noise_2d(cos(t) * 1.6, sin(t) * 1.6)
			var f := 1.0 + 0.26 * nn
			for nt in notches:
				var da := wrapf(t - float(nt[0]), -PI, PI)
				f -= float(nt[2]) * exp(-pow(da / float(nt[1]), 2.0))
			foot[b * 2 + q] = _ell_r(t, a_ax, b_ax) * f
	# camadas: [espessura relativa, dura?, tom]
	var spec: Array = []
	var cream_k := rng.randi_range(1, 3)
	if style == 2:
		spec.append([0.16, false, 0.3])
		var nl := rng.randi_range(4, 6)
		for k in nl:
			spec.append([rng.randf_range(0.12, 0.2), true, 0.0 if k % 2 == 0 else 0.65])
			if k < nl - 1:
				spec.append([rng.randf_range(0.03, 0.06), false, 0.22])
	else:
		spec.append([rng.randf_range(0.12, 0.2), false, rng.randf_range(0.2, 0.38)])   # rampa de folhelho na base
		var nl := rng.randi_range(2, 3)
		for k in nl:
			var tone := 0.0
			if k == cream_k:
				tone = rng.randf_range(0.62, 0.8)
			elif rng.randf() < 0.3:
				tone = rng.randf_range(0.36, 0.48)
			spec.append([rng.randf_range(0.22, 0.42), true, tone])
			if k < nl - 1:
				spec.append([rng.randf_range(0.03, 0.07), false, rng.randf_range(0.15, 0.35)])
		spec.append([rng.randf_range(0.06, 0.1), true, rng.randf_range(0.55, 0.72)])   # rocha de cobertura
	var tot := 0.0
	for l in spec:
		tot += float(l[0])
	# recuos (m): a mole recua em rampa; a dura de cima pode ficar em balanço
	var insets: Array = []   # [inset_baixo, inset_cima] de cada camada
	var cur := -1.5 * s
	var max_in := radius * (0.55 if style == 2 else 0.4)
	for k in spec.size():
		var hard: bool = spec[k][1]
		var lo := cur
		var hi := cur
		if hard:
			if k > 0:
				lo = cur - rng.randf_range(0.4, 1.6) * s   # balanço sobre a mole
			hi = lo + rng.randf_range(0.0, 0.7) * s
		else:
			if k > 0:
				lo = cur + rng.randf_range(1.2, 4.5) * s   # patamar em cima da dura
			hi = lo + (rng.randf_range(7.0, 13.0) if k == 0 else rng.randf_range(1.5, 4.0)) * s
		if style == 2:
			hi += radius * 0.06
		lo = minf(lo, max_in)
		hi = minf(hi, max_in)
		insets.append([lo, hi])
		cur = hi
	# colunas: o mesmo bloco tende a avançar em todas as camadas duras (pilares
	# altos separados por juntas), e cada lado do paredão recua de um jeito
	var col_off := PackedFloat32Array()
	var side_k := PackedFloat32Array()
	for b in nb:
		col_off.append(rng.randf_range(-1.0, 1.0) * 1.6 * s)
		var t := ang[b]
		side_k.append(clampf(0.55 + 0.9 * nshape.get_noise_2d(cos(t) * 2.3 + 7.0, sin(t) * 2.3), 0.05, 1.6))
	# deslocamento de cada bloco em cada camada (faces que avançam/recuam)
	var offs: Array = []
	var tilts: Array = []
	var cracks: Array = []
	for k in spec.size():
		var hard: bool = spec[k][1]
		var o := PackedFloat32Array()
		var tl := PackedFloat32Array()
		var ck := PackedFloat32Array()
		for b in nb:
			var v := rng.randf_range(-1.0, 1.0) * (0.7 if hard else 0.45) * s + col_off[b] * (1.0 if hard else 0.5)
			if hard and rng.randf() < 0.1:
				v -= rng.randf_range(2.0, 4.5) * s   # bloco caído: nicho
			o.append(v)
			tl.append(rng.randf_range(-0.6, 0.6) * s * (1.0 if hard else 0.4))
			ck.append(rng.randf_range(0.6, 1.8) * s * (1.0 if hard else 0.35))
		offs.append(o)
		tilts.append(tl)
		cracks.append(ck)
	var dip := Vector2(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.03, 0.03))
	# anéis: cada um = [y, PackedFloat32Array raios (3 por bloco), ao, pátina, tom, camada, frac]
	var rings: Array = []
	var nv := nb * 3

	var make_ring := func(y: float, k: int, f: float, wob: float, ao: float, pat: float) -> Array:
		var rr := PackedFloat32Array()
		rr.resize(nv)
		var ins: Array = insets[k]
		var inset := lerpf(float(ins[0]), float(ins[1]), f)
		var o: PackedFloat32Array = offs[k]
		var tl: PackedFloat32Array = tilts[k]
		var ck: PackedFloat32Array = cracks[k]
		for b in nb:
			var w := rng.randf_range(-wob, wob) * s
			var ib := inset * side_k[b]
			var r0 := foot[b * 2] - ib + o[b] + tl[b] + w
			var r1 := foot[b * 2 + 1] - ib + o[b] - tl[b] + w
			rr[b * 3] = r0
			rr[b * 3 + 1] = r1
			rr[b * 3 + 2] = 0.0
		for b in nb:
			var bn := (b + 1) % nb
			rr[b * 3 + 2] = minf(rr[b * 3 + 1], rr[bn * 3]) - ck[b]
		return [y, rr, ao, pat, float(spec[k][2]), k, f]

	var y := -6.0
	rings.append(make_ring.call(y, 0, 0.0, 0.0, 0.45, 0.1))
	var yb := 0.0
	for k in spec.size():
		var hard: bool = spec[k][1]
		var th: float = float(spec[k][0]) / tot * height
		var y0 := yb + (0.3 * s if k > 0 else 0.0)
		var y1 := yb + th
		if hard:
			rings.append(make_ring.call(y0, k, 0.0, 0.15, 0.62, 0.45))
			# paredes altas ganham mais fraturas horizontais (anéis do meio)
			var nm := clampi(1 + int(th / (16.0 * s)), 1, 3)
			for m in nm:
				var fm := (m + rng.randf_range(0.6, 1.4) * 0.5 + 0.25) / (nm + 0.5)
				fm = clampf(fm, 0.15, 0.9)
				rings.append(make_ring.call(lerpf(y0, y1, fm), k, fm, 0.35, 0.9 + 0.1 * fm, 0.55 + 0.35 * fm))
			rings.append(make_ring.call(y1, k, 1.0, 0.1, 1.0, 0.95))
		else:
			rings.append(make_ring.call(y0, k, 0.0, 0.2, 0.85 if k > 0 else 0.7, 0.15))
			rings.append(make_ring.call(lerpf(y0, y1, 0.5), k, 0.62, 0.3, 0.8, 0.2))
			rings.append(make_ring.call(y1, k, 1.0, 0.2, 0.62, 0.3))
		yb = y1
	# borda do topo arredondada e o platô (levemente abaulado, irregular)
	var last: Array = rings[rings.size() - 1]
	var lk: int = last[5]
	var top_r: PackedFloat32Array = last[1]
	var cap: Array = []
	for f in [0.985, 0.8, 0.5, 0.22]:
		var rr := PackedFloat32Array()
		rr.resize(nv)
		for i in nv:
			rr[i] = top_r[i] * f - (0.35 * s if f > 0.9 else 0.0)
		var yy: float = height + (0.35 * s if f > 0.9 else (1.0 - f) * 1.2 * s)
		cap.append([yy, rr, 1.0, 0.05, float(spec[lk][2]) * 0.8, lk, 1.0])
	rings.append_array(cap)

	# vértices
	var vang := PackedFloat32Array()
	vang.resize(nv)
	for b in nb:
		var a0 := ang[b]
		var a1 := ang[(b + 1) % nb] + (TAU if b == nb - 1 else 0.0)
		var gap := 0.55 * s / radius
		vang[b * 3] = a0 + gap
		vang[b * 3 + 1] = a1 - gap
		vang[b * 3 + 2] = a1
	# borda de cima quebrada: cada bloco da rocha de cobertura com a sua altura
	var sky_j := PackedFloat32Array()
	for b in nb:
		var j := rng.randf_range(-1.0, 1.0) * 1.4 * s
		if rng.randf() < 0.12:
			j -= rng.randf_range(2.0, 4.0) * s   # pedaço da borda que caiu
		sky_j.append(j)
	var n_top := rings.size() - 5   # anel do topo da rocha de cobertura
	var grid: Array = []
	var cgrid: Array = []
	for ri in rings.size():
		var R: Array = rings[ri]
		var rr: PackedFloat32Array = R[1]
		var row := PackedVector3Array()
		var crow := PackedColorArray()
		row.resize(nv)
		crow.resize(nv)
		var ry: float = R[0]
		for i in nv:
			var t := vang[i]
			var r := maxf(rr[i], radius * 0.08)
			var p := Vector3(cos(t) * r, ry, sin(t) * r)
			if ri > 0:
				p.y += p.x * dip.x + p.z * dip.y
			if ri > n_top + 1:
				p.y += nshape.get_noise_2d(p.x * 0.05, p.z * 0.05) * 1.5 * s
			if ri >= n_top and style != 2:
				var bj := sky_j[i / 3] if i % 3 != 2 else minf(sky_j[i / 3], sky_j[(i / 3 + 1) % nb])
				p.y += bj * (1.0 if ri < rings.size() - 2 else 0.5)
			row[i] = p
			var ao: float = R[2]
			var pat: float = R[3]
			if i % 3 == 2:   # fenda da junta
				ao *= 0.55 if bool(spec[int(R[5])][1]) else 0.8
				pat *= 0.6
			crow[i] = Color(clampf(ao, 0.25, 1.0), pat, R[4], 1.0)
		grid.append(row)
		cgrid.append(crow)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in rings.size() - 1:
		# faces planas nos paredões (blocos de junta); o platô do topo é suave
		st.set_smooth_group(1 if ri >= n_top + 1 else -1)
		var ra: PackedVector3Array = grid[ri]
		var rb: PackedVector3Array = grid[ri + 1]
		var ca: PackedColorArray = cgrid[ri]
		var cb: PackedColorArray = cgrid[ri + 1]
		for i in nv:
			var j := (i + 1) % nv
			st.set_color(ca[i]); st.add_vertex(ra[i])
			st.set_color(ca[j]); st.add_vertex(ra[j])
			st.set_color(cb[i]); st.add_vertex(rb[i])
			st.set_color(ca[j]); st.add_vertex(ra[j])
			st.set_color(cb[j]); st.add_vertex(rb[j])
			st.set_color(cb[i]); st.add_vertex(rb[i])
	var inner: PackedVector3Array = grid[grid.size() - 1]
	var cc: PackedColorArray = cgrid[cgrid.size() - 1]
	var center := Vector3(0, height + 1.3 * s, 0)
	for i in nv:
		var j := (i + 1) % nv
		st.set_color(cc[i]); st.add_vertex(center)
		st.set_color(cc[i]); st.add_vertex(inner[i])
		st.set_color(cc[j]); st.add_vertex(inner[j])
	st.generate_normals()
	var mesh := st.commit()

	# pontos para zimbros e arbustos: patamares, rampas moles, borda e topo
	var shrubs := PackedVector3Array()
	if detail > 0:
		for ri in range(1, rings.size() - 4):
			var R: Array = rings[ri]
			var k: int = R[5]
			var hard: bool = spec[k][1]
			var row: PackedVector3Array = grid[ri]
			if hard and float(R[6]) >= 1.0 and ri + 1 < rings.size():
				# patamar entre o topo da dura e a base da mole de cima
				var up: PackedVector3Array = grid[ri + 1]
				for b in nb:
					var i := b * 3 + rng.randi_range(0, 1)
					var w := Vector2(row[i].x, row[i].z).length() - Vector2(up[i].x, up[i].z).length()
					if w > 1.1 * s and rng.randf() < 0.6:
						shrubs.append(row[i].lerp(up[i], rng.randf_range(0.35, 0.7)) + Vector3(0, 0.1, 0))
						if w > 2.5 * s and rng.randf() < 0.5:
							var i2 := b * 3 + (1 if i % 3 == 0 else 0)
							shrubs.append(row[i2].lerp(up[i2], rng.randf_range(0.3, 0.8)) + Vector3(0, 0.1, 0))
			elif not hard and float(R[6]) > 0.0 and float(R[6]) < 0.9:
				for b in nb:
					if rng.randf() < 0.3:
						var i := b * 3 + rng.randi_range(0, 1)
						shrubs.append(row[i] * Vector3(0.97, 1.0, 0.97))
		# borda do topo e o platô
		var rim: PackedVector3Array = grid[rings.size() - 4]
		for b in nb:
			if rng.randf() < 0.55:
				var i := b * 3 + rng.randi_range(0, 1)
				var f := rng.randf_range(0.88, 0.96)
				shrubs.append(Vector3(rim[i].x * f, rim[i].y + 0.4 * s, rim[i].z * f))
			if rng.randf() < 0.4:
				var ring2: PackedVector3Array = grid[rings.size() - rng.randi_range(1, 3)]
				var i2 := b * 3 + rng.randi_range(0, 1)
				shrubs.append(ring2[i2] * Vector3(rng.randf_range(0.8, 1.1), 1.0, rng.randf_range(0.8, 1.1)))
	return [mesh, shrubs]


## Zimbro do deserto: tronco torto e copa em tufos escuros e desiguais.
static func juniper_mesh(variant: int) -> ArrayMesh:
	var key := "juniper%d" % variant
	if _meshes.has(key):
		return _meshes[key]
	var bark := mat(Color(0.3, 0.24, 0.19), 0.95)
	var leaves := foliage_mat(Color(0.2, 0.25, 0.15), Color(0.36, 0.4, 0.24), 0.02)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1300 + variant
	var parts: Array = []
	var lean := Vector3(rng.randf_range(-0.3, 0.3), 1.0, rng.randf_range(-0.3, 0.3)).normalized()
	var th := rng.randf_range(0.25, 0.5)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.06
	trunk.bottom_radius = 0.12
	trunk.height = th
	trunk.radial_segments = 6
	var tb := Basis(Vector3.UP.cross(lean).normalized() if lean.cross(Vector3.UP).length() > 0.01 else Vector3.RIGHT, Vector3.UP.angle_to(lean))
	parts.append([trunk, Transform3D(tb, lean * th * 0.5), bark])
	var top := lean * th
	var n := 7 + variant % 3 * 2
	for i in n:
		var a := TAU * i / n + rng.randf_range(-0.3, 0.3)
		var rad := rng.randf_range(0.15, 0.6) if i > 0 else 0.0
		var p := top + Vector3(cos(a) * rad, rng.randf_range(-0.1, 0.45) - rad * 0.4, sin(a) * rad)
		if variant == 2:
			p.y -= 0.2   # arbusto rasteiro
		var sz := rng.randf_range(0.32, 0.55)
		parts.append([rock_mesh(1400 + variant * 10 + i, 1.0, 0.75, 8), xf(p, Vector3(0, rng.randf() * TAU, 0), Vector3(sz, sz * 0.85, sz)), leaves])
	var m := merge(parts)
	_meshes[key] = m
	return m


# ------------------------------------------------------------ cactos
## Geometria acumulada dos cactos (vários tubos numa malha só).
class CactusGeo:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()

	func commit(mat: Material) -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, mat)
		return m


## Tubo canelado ao longo de um caminho (tronco ou braço de cacto).
## pts/rads: eixo e raio em cada anel. nr costelas, spr segmentos por costela,
## depth = fundo do sulco (fração do raio). UV.x = costela (crista nos
## inteiros), UV.y = metros ao longo do eixo; COLOR.r = casca lenhosa da base,
## g = feltro da ponta, b = largura da costela (×4 m), a = 1 (modo costela).
static func _rib_tube(g: CactusGeo, pts: PackedVector3Array, rads: PackedFloat32Array, nr: int, spr: int, depth: float, twist: float, woody_h: float) -> void:
	var seg := nr * spr
	var cols := seg + 1
	var base := g.v.size()
	var rings := pts.size()
	# referenciais por transporte paralelo (sem torcer o tubo nas curvas)
	var t0 := (pts[1] - pts[0]).normalized()
	var nrm := Vector3.FORWARD if absf(t0.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	nrm = (nrm - t0 * nrm.dot(t0)).normalized()
	var arc := 0.0
	var grid := PackedVector3Array()
	grid.resize(rings * cols)
	var tip_len := rads[rings - 1] + rads[maxi(rings - 6, 0)]
	var total := 0.0
	for k in range(1, rings):
		total += pts[k].distance_to(pts[k - 1])
	var prev_t := t0
	for k in rings:
		var t: Vector3
		if k == 0:
			t = t0
		elif k == rings - 1:
			t = (pts[k] - pts[k - 1]).normalized()
		else:
			t = (pts[k + 1] - pts[k - 1]).normalized()
		if k > 0:
			arc += pts[k].distance_to(pts[k - 1])
			# gira o referencial do tangente anterior para o novo
			var ax := prev_t.cross(t)
			if ax.length() > 1e-5:
				nrm = nrm.rotated(ax.normalized(), prev_t.angle_to(t))
			nrm = (nrm - t * nrm.dot(t)).normalized()
		prev_t = t
		var bin := t.cross(nrm)
		var r := rads[k]
		var woody := 1.0 - smoothstep(woody_h * 0.35, woody_h, pts[k].y)
		var tip := smoothstep(total - tip_len * 1.6, total, arc)
		var ribw := clampf(TAU * r / float(nr) * 4.0, 0.0, 1.0)
		for s in cols:
			var th := float(s) / float(seg) * TAU + twist * arc
			var cr := 0.5 + 0.5 * cos(float(nr) * (th - twist * arc))
			var rr := r * (1.0 - depth * (1.0 - pow(cr, 0.55)))
			var p := pts[k] + (nrm * cos(th) + bin * sin(th)) * rr
			grid[k * cols + s] = p
			g.v.append(p)
			g.uv.append(Vector2(float(s) / float(spr), arc))
			g.c.append(Color(woody, tip, ribw, 1.0))
	# normais pelas diferenças da grade (contínuas na emenda)
	for k in rings:
		var k0 := maxi(k - 1, 0)
		var k1 := mini(k + 1, rings - 1)
		for s in cols:
			var sa := (s - 1 + seg) % seg
			var sb := (s + 1) % seg
			var du := grid[k * cols + sb] - grid[k * cols + sa]
			var dv := grid[k1 * cols + s] - grid[k0 * cols + s]
			var nn := du.cross(dv)
			if nn.length_squared() < 1e-12:
				nn = (pts[k1] - pts[k0]).normalized()
			nn = nn.normalized()
			if nn.dot(grid[k * cols + s] - pts[k]) < 0.0 and k < rings - 1:
				nn = -nn
			g.n.append(nn)
	for k in rings - 1:
		for s in seg:
			var a := base + k * cols + s
			var b := a + cols
			g.idx.append_array([a, b, a + 1, a + 1, b, b + 1])


## Refaz o último trecho do caminho (comprimento tl) com anéis bem juntos,
## para a cúpula da ponta sair redonda e não pontuda.
static func _refine_tip(pts: PackedVector3Array, tl: float) -> PackedVector3Array:
	var end := pts[pts.size() - 1]
	var dir := (end - pts[pts.size() - 2]).normalized()
	var out := PackedVector3Array()
	for p in pts:
		if p.distance_to(end) > tl * 1.05:
			out.append(p)
	var s0 := end - dir * tl
	for i in 9:
		var q := float(i) / 8.0
		# mais anéis perto do fim, onde a cúpula vira
		out.append(s0 + dir * tl * sin(q * PI * 0.5))
	return out


## Raios de um tubo com ponta em cúpula: r0 no começo, r1 no fim do corpo.
static func _dome_rads(pts: PackedVector3Array, r0: float, r1: float, neck := 0.0) -> PackedFloat32Array:
	var total := 0.0
	var acc := PackedFloat32Array([0.0])
	for k in range(1, pts.size()):
		total += pts[k].distance_to(pts[k - 1])
		acc.append(total)
	var out := PackedFloat32Array()
	for k in pts.size():
		var f := acc[k] / total
		var r := lerpf(r0, r1, f)
		# estrangulamento no pescoço do braço (onde ele sai do tronco)
		if neck > 0.0:
			r *= 1.0 - neck * (1.0 - smoothstep(0.0, 0.12, f))
		# cúpula: o último trecho (um raio de comprimento) fecha arredondado
		var rem := total - acc[k]
		if rem < r1:
			var q := 1.0 - rem / r1
			r *= sqrt(maxf(1.0 - q * q, 0.0))
		out.append(maxf(r, 0.004))
	return out


## Caminho do braço do saguaro: sai na horizontal (às vezes caindo um pouco),
## faz a curva em J e sobe na vertical.
static func _arm_path(start: Vector3, dir: Vector3, reach: float, droop: float, bend: float, up: float, lean: float, step: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var n := maxi(int(reach / step), 2)
	for i in n:
		var f := float(i) / float(n)
		pts.append(start + dir * reach * f + Vector3.DOWN * droop * sin(f * PI * 0.5))
	var c0 := start + dir * reach + Vector3.DOWN * droop + Vector3.UP * bend
	var na := maxi(int(bend * PI * 0.5 / step), 3)
	for i in na:
		var a := float(i) / float(na) * PI * 0.5
		pts.append(c0 + dir * sin(a) * bend - Vector3.UP * cos(a) * bend)
	var top := c0 + dir * bend
	var nv := maxi(int(up / step), 2)
	for i in nv + 1:
		var f := float(i) / float(nv)
		pts.append(top + Vector3.UP * up * f + dir * lean * f * f)
	return pts


## Saguaro: tronco canelado com braços em J, base lenhosa e espinhos no
## shader. detail 1 = perto (anéis a cada 14 cm), 0 = longe (mais leve).
static func cactus_mesh(variant: int, detail := 1) -> ArrayMesh:
	var key := "cactus%d_%d" % [variant, detail]
	if _meshes.has(key):
		return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + variant
	var spr := 4 if detail == 1 else 2
	var step := 0.14 if detail == 1 else 0.4
	var g := CactusGeo.new()
	var h: float = [5.0, 7.5, 6.2, 8.4][variant % 4] * rng.randf_range(0.92, 1.08)
	var r: float = [0.22, 0.27, 0.25, 0.3][variant % 4]
	var lean := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
	var pts := PackedVector3Array()
	var n := int((h + 0.4) / step)
	for i in n + 1:
		var f := float(i) / float(n)
		pts.append(Vector3(0, -0.4 + (h + 0.4) * f, 0) + lean * f * f)
	pts = _refine_tip(pts, r * 0.9)
	n = pts.size() - 1
	var rads := _dome_rads(pts, r * 0.92, r * 0.9)
	# o tronco engorda um pouco no meio (água guardada) e afina na base
	for i in rads.size():
		var f := float(i) / float(n)
		rads[i] *= 1.0 + 0.08 * sin(f * PI) - 0.06 * (1.0 - smoothstep(0.0, 0.08, f))
	_rib_tube(g, pts, rads, 14, spr, 0.13, 0.0, 0.9)
	var arms: int = [0, 3, 2, 4][variant % 4]
	var a0 := rng.randf() * TAU
	for i in arms:
		var ang := a0 + float(i) * TAU / float(arms) + rng.randf_range(-0.5, 0.5)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var ay: float = h * rng.randf_range(0.38, 0.62)
		var ar: float = r * rng.randf_range(0.68, 0.8)
		var axis := Vector3(0, ay, 0) + lean * pow(ay / h, 2.0)
		var reach: float = r + rng.randf_range(0.12, 0.35)
		var droop := rng.randf_range(0.0, 0.25) if rng.randf() < 0.6 else 0.0
		var bend := rng.randf_range(0.28, 0.48)
		var up := minf(rng.randf_range(1.0, 2.6), h - ay - 0.3)
		var ap := _arm_path(axis, dir, reach, droop, bend, up, rng.randf_range(-0.1, 0.18), step * 0.8)
		ap = _refine_tip(ap, ar * 0.95)
		_rib_tube(g, ap, _dome_rads(ap, ar, ar * 0.95, 0.22), 11, spr, 0.14, 0.0, 0.0)
	var m := g.commit(cactus_mat())
	_meshes[key] = m
	return m


## Cacto-barril: bola canelada e baixa, espinhos fortes e a coroa de feltro.
static func barrel_cactus_mesh(variant: int) -> ArrayMesh:
	var key := "barrel%d" % variant
	if _meshes.has(key):
		return _meshes[key]
	var g := CactusGeo.new()
	var h := 0.55 + 0.25 * float(variant)
	var r := 0.3 + 0.04 * float(variant)
	var pts := PackedVector3Array()
	for i in 13:
		pts.append(Vector3(0.0, -0.15 + (h + 0.15) * float(i) / 12.0, 0.03 * float(i) / 12.0))
	pts = _refine_tip(pts, r)
	var rads := _dome_rads(pts, r * 0.9, r)
	for i in rads.size():
		rads[i] *= 1.0 + 0.1 * sin(float(i) / float(rads.size() - 1) * PI)
	_rib_tube(g, pts, rads, 20, 4, 0.16, 0.0, 0.0)
	# marca de cacto-barril no shader (espinhos grandes e avermelhados)
	for i in g.c.size():
		g.c[i].a = 0.6
	var m := g.commit(cactus_mat())
	_meshes[key] = m
	return m


## Palma (opúncia): raquetes achatadas brotando umas das outras.
## COLOR.a = 0 (modo raquete): UV = coordenada no plano da raquete (m).
static func opuntia_mesh(variant: int) -> ArrayMesh:
	var key := "opuntia%d" % variant
	if _meshes.has(key):
		return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + variant
	var g := CactusGeo.new()
	# cada raquete: (centro da base, direção, tamanho); cresce em ramos
	var pads: Array = []
	var queue: Array = []
	for i in 3 + variant:
		var a := rng.randf() * TAU
		queue.append([Vector3(cos(a) * 0.12, 0.0, sin(a) * 0.12), Vector3(cos(a) * 0.5, 1.0, sin(a) * 0.5).normalized(), 1.0, 0])
	while queue.size() > 0 and pads.size() < 9 + variant * 3:
		var q: Array = queue.pop_front()
		var p: Vector3 = q[0]
		var d: Vector3 = q[1]
		var s: float = q[2]
		pads.append(q)
		if int(q[3]) < 2:
			var tip: Vector3 = p + d * 0.36 * s
			for j in rng.randi_range(1, 2):
				var side := d.cross(Vector3.UP).normalized() if absf(d.y) < 0.99 else Vector3.RIGHT
				var nd := (d + side * rng.randf_range(-0.8, 0.8) + Vector3.UP * rng.randf_range(0.0, 0.4)).normalized()
				queue.append([tip - d * 0.04 + side * rng.randf_range(-0.06, 0.06), nd, s * rng.randf_range(0.78, 0.95), int(q[3]) + 1])
	for q in pads:
		var p: Vector3 = q[0]
		var d: Vector3 = q[1]
		var s: float = q[2]
		var face := d.cross(Vector3.UP)
		if face.length() < 0.1:
			face = Vector3.RIGHT
		face = face.normalized().rotated(d, rng.randf_range(-0.9, 0.9))
		var wdir := d.cross(face).normalized()
		var L := 0.38 * s
		var W := 0.15 * s
		var T := 0.028 * s
		var cen := p + d * L * 0.5
		var base := g.v.size()
		var us := 14
		var vs := 9
		for j in vs + 1:
			var phi := float(j) / float(vs) * PI - PI * 0.5
			for i in us + 1:
				var th := float(i) / float(us) * TAU
				# elipse um pouco mais larga no alto (forma de gota invertida)
				var ly := sin(th)
				var wide := 1.0 + 0.15 * ly
				var lp := Vector3(cos(th) * cos(phi) * W * wide, sin(phi) * T * (0.4 + 0.6 * cos(asin(clampf(ly, -1.0, 1.0)))), ly * cos(phi) * L * 0.5)
				var pos := cen + wdir * lp.x + face * lp.y + d * lp.z
				var nl := Vector3(lp.x / (W * W * wide * wide), lp.y / (T * T), lp.z / (L * L * 0.25)).normalized()
				g.v.append(pos)
				g.n.append((wdir * nl.x + face * nl.y + d * nl.z).normalized())
				g.uv.append(Vector2(lp.x, lp.z) + Vector2(float(pads.find(q)) * 0.37, 0.0))
				g.c.append(Color(0.0, 0.0, 0.0, 0.0))
		for j in vs:
			for i in us:
				var a := base + j * (us + 1) + i
				var b := a + us + 1
				g.idx.append_array([a, b, a + 1, a + 1, b, b + 1])
	var m := g.commit(cactus_mat())
	_meshes[key] = m
	return m


static func cactus_mat() -> ShaderMaterial:
	if _mats.has("cactus"):
		return _mats["cactus"]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/cactus.gdshader")
	m.set_shader_parameter("noise_tex", noise_tex())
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
	var bark := TreeGen.bark_mat(Color(0.4, 0.37, 0.33))   # madeira morta, acinzentada pelo sol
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
	var bark := TreeGen.bark_mat(Color(0.35, 0.3, 0.25))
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
