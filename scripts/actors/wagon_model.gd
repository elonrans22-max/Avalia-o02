class_name WagonModel
extends Node3D
## Carroça de carga puxada por uma parelha de cavalos com arreio de tração.
##
## Leito de tábuas com fueiros, banco com encosto e estribo, freio de alavanca,
## rodas de madeira raiadas com aro de ferro (as dianteiras menores), jogo
## dianteiro que esterça na direção da parelha, lança, balancins, canga de
## pescoço e guias que vão dos passadores dos arreios até as mãos do cocheiro.
## Toldo de lona sobre arcos ou leito aberto com carga.
##
## Quem move a carroça chama pose() com os pontos no chão do eixo traseiro e
## do dianteiro e o centro da parelha; o resto (esterço, rodas girando,
## correias) sai daí. O modelo olha para -Z.

const WB := 2.2            # distância entre eixos
const R_REAR := 0.62
const R_FRONT := 0.46
const TRACK := 0.8         # meia bitola
const TEAM_GAP := 0.6      # meio espaço entre os cavalos
const SEAT := Vector3(0.27, 1.1, -2.18)

var covered := true
var paint := Color(0.25, 0.38, 0.3)
var coats: Array[Color] = [Color(0.4, 0.25, 0.13), Color(0.36, 0.22, 0.12)]
var driver_look := {}
var ground := func(_x: float, _z: float) -> float: return 0.0

var body: Node3D
var fgear: Node3D
var horses: Array[HorseModel] = []
var driver: HumanoidModel
var _wheels_r: Array[Node3D] = []
var _wheels_f: Array[Node3D] = []
var _spin_r := 0.0
var _spin_f := 0.0
var _single: Array[MeshInstance3D] = []
var _double: MeshInstance3D
var _tongue: MeshInstance3D
var _yoke: MeshInstance3D
var _chains: Array[MeshInstance3D] = []
var _reins: MeshInstance3D
var _im: ImmediateMesh
var _steer := 0.0
var _jolt := 0.0
var _jolt_v := 0.0
var _seat_node: Node3D

static var _mats := {}
static var _meshes := {}


# ------------------------------------------------------------ materiais
static func _wood(base: Color, alt: Color, axis := 0, paint_amt := 0.0, paint_col := Color.BLACK, width := 0.2) -> ShaderMaterial:
	var key := "w%s%s%d%.2f%s%.2f" % [base.to_html(), alt.to_html(), axis, paint_amt, paint_col.to_html(), width]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/wood.gdshader")
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("alt_color", alt)
	m.set_shader_parameter("plank_axis", axis)
	m.set_shader_parameter("paint_amount", paint_amt)
	m.set_shader_parameter("paint_color", paint_col)
	m.set_shader_parameter("plank_width", width)
	m.set_shader_parameter("noise_tex", MF.noise_tex())
	m.set_shader_parameter("local_space", true)
	MF.wall_textures(m)
	_mats[key] = m
	return m


static func _iron() -> StandardMaterial3D:
	return MF.mat(Color(0.12, 0.11, 0.1), 0.55, 0.7, "wagon_iron")


static func _canvas() -> StandardMaterial3D:
	if _mats.has("canvas"):
		return _mats["canvas"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.8, 0.75, 0.62)
	m.roughness = 0.95
	m.normal_enabled = true
	m.normal_texture = MF.normal_tex()
	m.normal_scale = 0.35
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(3, 3, 3)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	_mats["canvas"] = m
	return m


static func _leather() -> StandardMaterial3D:
	return MF.mat(Color(0.16, 0.1, 0.06), 0.7, 0.0, "wagon_lines")


# ------------------------------------------------------------ malhas
static func _box(parts: Array, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> void:
	parts.append([MF.box_mesh(size), MF.xf(pos, rot), m])


## Viga de seção retangular entre dois pontos.
static func _beam(parts: Array, a: Vector3, b: Vector3, w: float, h: float, m: Material) -> void:
	var d := b - a
	var L := d.length()
	var z := -d / L
	var x := Vector3.UP.cross(z)
	if x.length() < 0.01:
		x = Vector3.RIGHT
	x = x.normalized()
	var y := z.cross(x).normalized()
	parts.append([MF.box_mesh(Vector3(w, h, L)), Transform3D(Basis(x, y, z), (a + b) * 0.5), m])


## Roda raiada no plano YZ (eixo X), centrada na origem.
static func wheel_mesh(r: float) -> ArrayMesh:
	var key := "wheel%.2f" % r
	if _meshes.has(key):
		return _meshes[key]
	var wood := _wood(Color(0.36, 0.25, 0.15), Color(0.44, 0.31, 0.19), 1)
	var dark := _wood(Color(0.26, 0.18, 0.11), Color(0.3, 0.21, 0.13), 1)
	var iron := _iron()
	var parts := []
	# cubo com cintas de ferro
	parts.append([MF.cyl_mesh(0.085, 0.1, 0.26, 14), MF.xf(Vector3.ZERO, Vector3(0, 0, PI * 0.5)), dark])
	for sx: float in [-0.1, 0.06, 0.12]:
		parts.append([MF.cyl_mesh(0.104, 0.104, 0.022, 14), MF.xf(Vector3(sx, 0, 0), Vector3(0, 0, PI * 0.5)), iron])
	parts.append([MF.cyl_mesh(0.04, 0.05, 0.05, 8), MF.xf(Vector3(0.15, 0, 0), Vector3(0, 0, PI * 0.5)), iron])
	# raios, levemente afunilados e com prato (abertos para fora)
	var n := 12 if r > 0.5 else 10
	var felloe_in := r - 0.075
	for i in n:
		var a := TAU * float(i) / float(n)
		var dirv := Vector3(0, cos(a), sin(a))
		var p0 := dirv * 0.09 + Vector3(-0.01, 0, 0)
		var p1 := dirv * (felloe_in + 0.01) + Vector3(0.035, 0, 0)
		_beam(parts, p0, p1, 0.034, 0.042, wood)
	# cambotas (anel de madeira em segmentos) e aro de ferro
	var segs := 24
	var rm := r - 0.045
	for i in segs:
		var a := TAU * (float(i) + 0.5) / float(segs)
		var seg_len := TAU * rm / float(segs) * 1.06
		parts.append([MF.box_mesh(Vector3(0.06, 0.06, seg_len)), Transform3D(Basis(Vector3.RIGHT, a), Vector3(0.035, cos(a) * rm, sin(a) * rm)), wood])
	var tire := TorusMesh.new()
	tire.inner_radius = r - 0.024
	tire.outer_radius = r
	tire.rings = 40
	tire.ring_segments = 6
	parts.append([tire, MF.xf(Vector3(0.035, 0, 0), Vector3(0, 0, PI * 0.5), Vector3(2.6, 1.0, 1.0)), iron])
	var m := MF.merge(parts)
	_meshes[key] = m
	return m


## Toldo de lona sobre arcos: perfil em arco, ondulado entre os arcos e
## franzido nas pontas.
static func _cover_mesh() -> ArrayMesh:
	if _meshes.has("cover"):
		return _meshes["cover"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 40
	var cols := 24
	var z0 := 0.62
	var z1 := -1.92
	var bows := 5
	var P := []
	for ri in rows + 1:
		var u := float(ri) / float(rows)
		var z := lerpf(z0, z1, u)
		var bu := u * float(bows - 1)
		var sag := 0.03 * pow(sin(PI * fposmod(bu, 1.0)), 1.5)
		var end := maxf(smoothstep(0.08, 0.0, u), smoothstep(0.92, 1.0, u))
		var row := []
		for ci in cols + 1:
			var v := float(ci) / float(cols)
			var a := PI * v
			var rx := 0.64 + end * 0.05
			var ry := 0.98 + end * 0.04
			var k := 1.0 - sag
			var pucker := end * 0.03 * sin(a * 18.0)
			var p := Vector3(cos(a) * rx * k + cos(a) * pucker, 1.32 + sin(a) * ry * k + sin(a) * pucker, z)
			row.append(p)
		P.append(row)
	for ri in rows + 1:
		for ci in cols + 1:
			var p: Vector3 = P[ri][ci]
			var a := PI * float(ci) / float(cols)
			st.set_normal(Vector3(cos(a), sin(a), 0))
			# sujeira: mais escura embaixo e nas pontas
			var dirt := 0.82 + 0.18 * smoothstep(1.3, 2.1, p.y)
			st.set_color(Color(dirt, dirt * 0.98, dirt * 0.95))
			st.set_uv(Vector2(float(ci) / float(cols), float(ri) / float(rows)))
			st.add_vertex(p)
	var w := cols + 1
	for ri in rows:
		for ci in cols:
			var i0 := ri * w + ci
			st.add_index(i0)
			st.add_index(i0 + 1)
			st.add_index(i0 + w)
			st.add_index(i0 + 1)
			st.add_index(i0 + w + 1)
			st.add_index(i0 + w)
	var m := st.commit()
	m.surface_set_material(0, _canvas())
	_meshes["cover"] = m
	return m


func _body_mesh() -> ArrayMesh:
	var key := "body%s%s" % [str(covered), paint.to_html()]
	if _meshes.has(key):
		return _meshes[key]
	var side := _wood(Color(0.4, 0.29, 0.19), Color(0.33, 0.23, 0.15), 0, 0.7, paint, 0.2)
	var floor_m := _wood(Color(0.42, 0.31, 0.2), Color(0.36, 0.26, 0.17), 2, 0.0, Color.BLACK, 0.18)
	var frame := _wood(Color(0.3, 0.21, 0.13), Color(0.36, 0.25, 0.16), 0)
	var gear := _wood(Color(0.42, 0.18, 0.1), Color(0.36, 0.16, 0.09), 0, 0.6, Color(0.5, 0.16, 0.1))
	var iron := _iron()
	var parts := []
	# jogo traseiro: eixo, almofada e o pau de ligação até o dianteiro
	_box(parts, Vector3(1.74, 0.1, 0.11), Vector3(0, R_REAR, 0), gear)
	_box(parts, Vector3(1.3, 0.14, 0.15), Vector3(0, 0.745, 0), gear)
	_box(parts, Vector3(0.09, 0.08, WB + 0.5), Vector3(0, 0.62, -WB * 0.5 + 0.15), gear)
	for x: float in [-1.0, 1.0]:
		_beam(parts, Vector3(x * 0.55, 0.62, 0.0), Vector3(0, 0.6, -0.9), 0.06, 0.06, gear)
	# leito: longarinas, assoalho, laterais de duas tábuas, frente e tampa
	var zb := 0.58
	var zf := -2.78
	var L := zb - zf
	var zc := (zb + zf) * 0.5
	for x: float in [-0.48, 0.48]:
		_box(parts, Vector3(0.09, 0.09, L), Vector3(x, 0.84, zc), frame)
	_box(parts, Vector3(1.2, 0.05, L), Vector3(0, 0.905, zc), floor_m)
	for x: float in [-1.0, 1.0]:
		for hy: float in [1.03, 1.25]:
			_box(parts, Vector3(0.035, 0.2, L), Vector3(x * 0.6, hy, zc), side)
		# fueiros e ferragens
		for z: float in [zb - 0.06, -0.35, -1.25, -2.05, zf + 0.06]:
			_box(parts, Vector3(0.05, 0.5, 0.06), Vector3(x * 0.635, 1.12, z), frame)
			_box(parts, Vector3(0.012, 0.42, 0.05), Vector3(x * 0.663, 1.13, z), iron)
		_box(parts, Vector3(0.05, 0.04, L + 0.04), Vector3(x * 0.625, 1.37, zc), frame)
		# degrau de ferro para subir no banco
		_box(parts, Vector3(0.16, 0.015, 0.1), Vector3(x * 0.72, 0.68, -1.95), iron)
		_beam(parts, Vector3(x * 0.6, 0.88, -1.95), Vector3(x * 0.72, 0.68, -1.95), 0.025, 0.02, iron)
	for z: float in [zf, zb]:
		for hy: float in [1.03, 1.25]:
			_box(parts, Vector3(1.24, 0.2, 0.035), Vector3(0, hy, z), side)
	_box(parts, Vector3(0.025, 0.025, 1.36), Vector3(0, 1.2, zb + 0.03), iron, Vector3(0, PI * 0.5, 0))
	# banco do cocheiro, encosto e estribo para os pés
	for x: float in [-1.0, 1.0]:
		_box(parts, Vector3(0.04, 0.5, 0.42), Vector3(x * 0.55, 1.29, -2.13), frame)
		_beam(parts, Vector3(x * 0.55, 1.55, -1.93), Vector3(x * 0.58, 1.83, -1.88), 0.035, 0.035, frame)
	_box(parts, Vector3(1.2, 0.05, 0.42), Vector3(0, 1.545, -2.13), frame)
	_box(parts, Vector3(1.16, 0.2, 0.03), Vector3(0, 1.74, -1.9), side, Vector3(0.15, 0, 0))
	_box(parts, Vector3(1.16, 0.035, 0.3), Vector3(0, 1.08, -2.56), floor_m)
	_box(parts, Vector3(1.16, 0.3, 0.03), Vector3(0, 1.28, -2.76), side, Vector3(-0.45, 0, 0))
	# freio: alavanca ao lado do banco, varão e sapatas na frente das rodas traseiras
	_beam(parts, Vector3(0.66, 1.0, -1.98), Vector3(0.68, 1.68, -2.08), 0.035, 0.035, iron)
	_box(parts, Vector3(0.06, 0.05, 0.08), Vector3(0.68, 1.7, -2.09), frame)
	_beam(parts, Vector3(0.66, 0.92, -1.98), Vector3(0.66, 0.62, -0.75), 0.02, 0.02, iron)
	_box(parts, Vector3(1.66, 0.08, 0.08), Vector3(0, 0.62, -0.74), frame)
	for x: float in [-1.0, 1.0]:
		_box(parts, Vector3(0.09, 0.24, 0.06), Vector3(x * TRACK, R_REAR + 0.02, -R_REAR - 0.04), frame)
	# barril d'água amarrado do lado esquerdo e um balde pendurado
	var barrel := _wood(Color(0.42, 0.29, 0.17), Color(0.36, 0.24, 0.14), 1, 0.0, Color.BLACK, 0.09)
	parts.append([MF.cyl_mesh(0.19, 0.19, 0.5, 14), MF.xf(Vector3(-0.83, 1.12, -0.95)), barrel])
	parts.append([MF.cyl_mesh(0.21, 0.21, 0.42, 14), MF.xf(Vector3(-0.83, 1.12, -0.95), Vector3.ZERO, Vector3(0.98, 1.0, 0.98)), barrel])
	for hy: float in [0.92, 1.12, 1.32]:
		parts.append([MF.cyl_mesh(0.214, 0.214, 0.03, 14), MF.xf(Vector3(-0.83, hy, -0.95)), iron])
	_box(parts, Vector3(0.3, 0.03, 0.4), Vector3(-0.8, 0.86, -0.95), frame)
	parts.append([MF.cyl_mesh(0.12, 0.09, 0.2, 10), MF.xf(Vector3(0.66, 0.78, 0.35)), iron])
	# lampião pendurado no canto do banco
	_beam(parts, Vector3(-0.58, 1.55, -2.32), Vector3(-0.7, 1.75, -2.32), 0.02, 0.02, iron)
	_box(parts, Vector3(0.12, 0.17, 0.12), Vector3(-0.72, 1.6, -2.32), iron)
	parts.append([MF.cyl_mesh(0.0, 0.08, 0.06, 8), MF.xf(Vector3(-0.72, 1.71, -2.32)), iron])
	if covered:
		# arcos do toldo
		for i in 5:
			var z := lerpf(0.55, -1.85, float(i) / 4.0)
			var prev := Vector3(0.6, 1.3, z)
			for k in 9:
				var a := PI * float(k + 1) / 9.0
				var q := Vector3(cos(a) * 0.62, 1.32 + sin(a) * 0.96, z)
				_beam(parts, prev, q, 0.035, 0.035, frame)
				prev = q
		parts.append([_cover_mesh(), Transform3D.IDENTITY, _canvas()])
	else:
		# carga: caixotes, sacos e barris
		var crate := _wood(Color(0.55, 0.43, 0.28), Color(0.48, 0.37, 0.24), 0, 0.0, Color.BLACK, 0.12)
		var sack := MF.cloth_mat(Color(0.62, 0.55, 0.42))
		_box(parts, Vector3(0.55, 0.42, 0.5), Vector3(-0.27, 1.14, -1.4), crate, Vector3(0, 0.05, 0))
		_box(parts, Vector3(0.5, 0.38, 0.45), Vector3(0.26, 1.12, -1.38), crate, Vector3(0, -0.08, 0))
		_box(parts, Vector3(0.45, 0.34, 0.42), Vector3(-0.2, 1.52, -1.42), crate, Vector3(0, 0.2, 0))
		for i in 5:
			var sp := Vector3(-0.32 + 0.3 * float(i % 3), 1.03 + (0.18 if i >= 3 else 0.0), -0.6 + (0.48 if i >= 3 else 0.0))
			parts.append([MF.sphere_mesh(0.25, 10), MF.xf(sp, Vector3(0, 0.4 * float(i), 0.1), Vector3(1.0, 0.5, 1.3)), sack])
		for x: float in [-0.3, 0.3]:
			parts.append([MF.cyl_mesh(0.2, 0.2, 0.52, 12), MF.xf(Vector3(x, 1.19, 0.25)), barrel])
	var m := MF.merge(parts)
	_meshes[key] = m
	return m


static func _fgear_mesh() -> ArrayMesh:
	if _meshes.has("fgear"):
		return _meshes["fgear"]
	var gear := _wood(Color(0.42, 0.18, 0.1), Color(0.36, 0.16, 0.09), 0, 0.6, Color(0.5, 0.16, 0.1))
	var iron := _iron()
	var parts := []
	_box(parts, Vector3(1.74, 0.1, 0.11), Vector3(0, R_FRONT, 0), gear)
	_box(parts, Vector3(1.15, 0.13, 0.13), Vector3(0, 0.585, 0), gear)
	_box(parts, Vector3(1.3, 0.14, 0.15), Vector3(0, 0.765, 0), gear)
	parts.append([MF.cyl_mesh(0.03, 0.03, 0.4, 8), MF.xf(Vector3(0, 0.7, 0)), iron])
	# braços da lança (abraçam o eixo e se juntam na frente)
	for x: float in [-1.0, 1.0]:
		_beam(parts, Vector3(x * 0.5, R_FRONT, 0.05), Vector3(x * 0.07, 0.5, -0.85), 0.06, 0.06, gear)
	_beam(parts, Vector3(0, 0.6, 0.4), Vector3(0, 0.5, -0.6), 0.07, 0.07, gear)
	var m := MF.merge(parts)
	_meshes["fgear"] = m
	return m


# ------------------------------------------------------------ montagem
func _ready() -> void:
	body = Node3D.new()
	body.name = "Body"
	add_child(body)
	var bm := MeshInstance3D.new()
	bm.mesh = _body_mesh()
	body.add_child(bm)
	for x: float in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		w.mesh = wheel_mesh(R_REAR)
		w.position = Vector3(x * TRACK, R_REAR, 0)
		w.rotation.y = 0.0 if x > 0.0 else PI
		body.add_child(w)
		_wheels_r.append(w)
	fgear = Node3D.new()
	fgear.position = Vector3(0, 0, -WB)
	body.add_child(fgear)
	var fm := MeshInstance3D.new()
	fm.mesh = _fgear_mesh()
	fgear.add_child(fm)
	for x: float in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		w.mesh = wheel_mesh(R_FRONT)
		w.position = Vector3(x * TRACK, R_FRONT, 0)
		w.rotation.y = 0.0 if x > 0.0 else PI
		fgear.add_child(w)
		_wheels_f.append(w)
	# cocheiro
	_seat_node = Node3D.new()
	_seat_node.position = SEAT
	body.add_child(_seat_node)
	driver = HumanoidModel.new()
	for k: String in driver_look:
		driver.set(k, driver_look[k])
	_seat_node.add_child(driver)
	driver.state = "sit"
	# parelha (os dois da mesma pelagem, como se usava)
	var team_coat := HorseModel.coat_from_seed(randi())
	for i in 2:
		var h := HorseModel.new()
		h.harness = true
		h.coat = coats[i % coats.size()]
		h.mane_color = h.coat.darkened(0.6)
		h.set_coat(team_coat)
		h.idle_variation = randf()
		h.top_level = true
		add_child(h)
		horses.append(h)
	# peças que dependem da posição dos cavalos (atualizadas a cada quadro)
	var gear := _wood(Color(0.42, 0.18, 0.1), Color(0.36, 0.16, 0.09), 0, 0.6, Color(0.5, 0.16, 0.1))
	_tongue = _dyn(MF.box_mesh(Vector3(0.08, 0.08, 1.0)), gear)
	_yoke = _dyn(MF.cyl_mesh(0.03, 0.03, 1.0, 8), gear)
	_double = _dyn(MF.box_mesh(Vector3(1.0, 0.07, 0.07)), gear)
	for i in 2:
		_single.append(_dyn(MF.box_mesh(Vector3(0.68, 0.055, 0.055)), gear))
		_chains.append(_dyn(MF.box_mesh(Vector3(0.025, 0.025, 1.0)), _iron()))
	_im = ImmediateMesh.new()
	_reins = MeshInstance3D.new()
	_reins.mesh = _im
	_reins.top_level = true
	_reins.material_override = _leather()
	_reins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_reins)


func _dyn(mesh: Mesh, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.top_level = true
	add_child(mi)
	return mi


## Põe uma peça entre dois pontos (o eixo Z da malha vira o segmento).
static func _span(mi: MeshInstance3D, a: Vector3, b: Vector3, axis := 2) -> void:
	var d := b - a
	var L := maxf(d.length(), 0.001)
	var dir := d / L
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var x := up.cross(dir).normalized()
	var y := dir.cross(x).normalized()
	var bs: Basis
	match axis:
		0:
			bs = Basis(dir * L, y, -x)
		1:
			bs = Basis(x, dir * L, -y)
		_:
			bs = Basis(x, y, dir * L)
	mi.global_transform = Transform3D(bs, (a + b) * 0.5)


# ------------------------------------------------------------ pose
## rear/front: pontos no chão sob os eixos; team: centro da parelha no chão;
## team_dir: direção da parelha.
func pose(rear: Vector3, front: Vector3, team: Vector3, team_dir: Vector3, spd: float, dt: float) -> void:
	if body == null:
		return
	var f := (front - rear).normalized()
	var right := f.cross(Vector3.UP).normalized()
	var up := right.cross(f).normalized()
	# solavancos: mola amortecida chutada pela velocidade
	if dt > 0.0:
		if randf() < dt * spd * 0.6:
			_jolt_v += randf_range(-1.0, 1.0) * 0.5
		_jolt_v += (-_jolt * 90.0 - _jolt_v * 9.0) * dt
		_jolt += _jolt_v * dt
	var roll := Basis(f, _jolt * 0.04)
	global_position = rear
	body.global_transform = Transform3D(roll * Basis(right, up, -f), rear + up * _jolt * 0.01)
	# parelha
	var td := Vector3(team_dir.x, 0, team_dir.z).normalized()
	var yaw := atan2(-td.x, -td.z)
	var tr := td.cross(Vector3.UP).normalized()
	for i in horses.size():
		var h := horses[i]
		var side := -1.0 if i == 0 else 1.0
		var hp := team + tr * TEAM_GAP * side
		hp.y = ground.call(hp.x, hp.z)
		var hb := Basis(Vector3.UP, yaw)
		var ahead := hp - td * 1.0
		var behind := hp + td * 1.0
		var pitch := atan2(ground.call(ahead.x, ahead.z) - ground.call(behind.x, behind.z), 2.0)
		h.global_transform = Transform3D(hb * Basis(Vector3.RIGHT, pitch * 0.8), hp)
		h.speed = spd
	# esterço do jogo dianteiro na direção da canga
	var chest: Array[Vector3] = []
	var single_c: Array[Vector3] = []
	for h in horses:
		if h.body == null:
			return
		chest.append(h.body_point(HorseMesh.collar_bottom()))
		single_c.append(h.body_point(HorseMesh.trace_end(0.0)))
	var yoke_c := (chest[0] + chest[1]) * 0.5
	var fpos := fgear.global_position
	var lp := body.global_transform.basis.inverse() * (yoke_c - fpos)
	var steer := clampf(atan2(-lp.x, -lp.z), -1.0, 1.0)
	_steer = steer if dt <= 0.0 else lerp_angle(_steer, steer, 1.0 - exp(-dt * 12.0))
	fgear.rotation.y = _steer
	# rodas
	_spin_r -= spd * dt / R_REAR
	_spin_f -= spd * dt / R_FRONT
	for w in _wheels_r:
		w.rotation.x = _spin_r if w.rotation.y == 0.0 else -_spin_r
	for w in _wheels_f:
		w.rotation.x = _spin_f if w.rotation.y == 0.0 else -_spin_f
	# lança da ponta do jogo dianteiro até a canga; canga entre os peitos
	var hitch := fgear.global_transform * Vector3(0, 0.52, -0.8)
	_span(_tongue, hitch, yoke_c + (yoke_c - hitch).normalized() * 0.25)
	_span(_yoke, chest[0], chest[1], 1)
	# balancins atrás de cada cavalo e o balancim duplo na lança
	var back := -td
	var dc := (single_c[0] + single_c[1]) * 0.5 + back * 0.28
	var dl := dc - tr * TEAM_GAP
	var dr := dc + tr * TEAM_GAP
	dl.y = single_c[0].y - 0.04
	dr.y = single_c[1].y - 0.04
	_span(_double, dl, dr, 0)
	for i in 2:
		var hb2 := horses[i].global_transform.basis
		var c := single_c[i]
		_single[i].global_transform = Transform3D(hb2, c)
		_span(_chains[i], c, dl if i == 0 else dr)
	_draw_reins()


## Guias: dos passadores de cada cavalo até as mãos do cocheiro, com barriga.
func _draw_reins() -> void:
	_im.clear_surfaces()
	if driver == null or driver.skeleton == null or not is_instance_valid(driver) or driver.get_parent() != _seat_node:
		return
	var hands := [driver.bone_world("hand_l") + Vector3(0, -0.03, 0), driver.bone_world("hand_r") + Vector3(0, -0.03, 0)]
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for h in horses:
		for x: float in [-1.0, 1.0]:
			var a := h.body_point(HorseMesh.terret_point(x))
			var b: Vector3 = hands[0] if x < 0.0 else hands[1]
			_rope(a, b, 0.006, 0.12)
	_im.surface_end()


func _rope(a: Vector3, b: Vector3, r: float, sag: float) -> void:
	var n := 10
	var pts: Array[Vector3] = []
	for i in n + 1:
		var t := float(i) / float(n)
		pts.append(a.lerp(b, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0))
	for i in n:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var d := (p1 - p0).normalized()
		var s1 := d.cross(Vector3.UP).normalized() * r
		var s2 := d.cross(s1).normalized() * r
		var ring0 := [p0 + s1, p0 + s2, p0 - s1, p0 - s2]
		var ring1 := [p1 + s1, p1 + s2, p1 - s1, p1 - s2]
		for k in 4:
			var k2 := (k + 1) % 4
			var nrm: Vector3 = ((ring0[k] + ring0[k2]) * 0.5 - p0).normalized()
			_im.surface_set_normal(nrm)
			_im.surface_add_vertex(ring0[k])
			_im.surface_add_vertex(ring1[k])
			_im.surface_add_vertex(ring0[k2])
			_im.surface_add_vertex(ring0[k2])
			_im.surface_add_vertex(ring1[k])
			_im.surface_add_vertex(ring1[k2])


## Solta o cocheiro (quando é baleado): devolve o modelo para quem chamou.
func release_driver() -> HumanoidModel:
	var d := driver
	if d == null:
		return null
	_seat_node.remove_child(d)
	driver = null
	_im.clear_surfaces()
	return d


func driver_seat_world() -> Vector3:
	return _seat_node.global_position + Vector3(0, 0.9, 0)
