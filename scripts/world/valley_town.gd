class_name ValleyTown
extends RefCounted
## Águas Claras: cidade do vale ao sul, junto ao rio, com as montanhas ao fundo.
## Rua reta e larga de terra batida; sobrados de madeira de dois andares com
## varanda embaixo e sacada com balaústres em cima, telhados de telhas de madeira
## (duas águas de lado ou de frente para a rua) e fachadas falsas com cornija e
## placa; janelas de guilhotina com caixilhos, portas almofadadas com bandeira de
## vidro, vitrines nas lojas. Postes de telégrafo com cruzetas, isoladores de vidro
## e fios em catenária seguem a rua e a estrada até o entroncamento. Catavento num
## cercado de tábuas, casas com cerca de ripas, carroças paradas (uma com parelha),
## cavalos amarrados, barris, caixotes, fardos de feno, choupos e carvalhos com
## folhas de verdade, pinheiros nas encostas e capim alto dourado em volta.
##
## Sistema local: origem no centro da rua; +X segue a rua para o sul (para as
## montanhas), +Z aponta para o lado oeste. Prédios: frente em z = ±FRONT.

const FY := 0.45          # altura do piso sobre os pilares
const STORY := 3.2
const FRONT := 9.5        # recuo da fachada a partir do eixo da rua
const PD := 3.0           # fundo da calçada/varanda
const STREET_END := 76.0

var tb: TownBuilder
var terrain: Terrain
var root: Node3D
var C := Vector3.ZERO
var yaw := 0.0
var rng := RandomNumberGenerator.new()
var waypoints: Array[Vector3] = []
var footprints: Array[Rect2] = []      # áreas (locais) sem capim nem árvore
var P: Array = []                      # peças da malha em construção

# materiais
var m_walls: Array[ShaderMaterial] = []
var m_trim: ShaderMaterial
var m_trim_paint: ShaderMaterial
var m_roof: ShaderMaterial
var m_roof2: ShaderMaterial
var m_floor: ShaderMaterial
var m_door: ShaderMaterial
var m_post: ShaderMaterial
var m_found: ShaderMaterial
var m_fence: ShaderMaterial
var m_glass: StandardMaterial3D
var m_shadow: StandardMaterial3D
var m_iron: StandardMaterial3D
var m_brick: StandardMaterial3D
var m_insul: StandardMaterial3D
var m_wire: StandardMaterial3D
var m_straw: StandardMaterial3D
var m_sack: StandardMaterial3D
var m_stone: ShaderMaterial
var grass_mat: ShaderMaterial

static var _prism_cache := {}


static func build(builder: TownBuilder) -> ValleyTown:
	var v := ValleyTown.new()
	v.tb = builder
	v.terrain = builder.terrain
	v._build()
	return v


# ============================================================ utilidades
func W(lx: float, lz: float, up := 0.0) -> Vector3:
	var p := C + Basis(Vector3.UP, yaw) * Vector3(lx, 0, lz)
	p.y = terrain.get_height(p.x, p.z) + up
	return p


func gy(lx: float, lz: float) -> float:
	return W(lx, lz).y - C.y


func to_local(p: Vector3) -> Vector3:
	return Basis(Vector3.UP, -yaw) * (p - C)


func _node(lx: float, lz: float, face: float, y_off := 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(lx, gy(lx, lz) + y_off, lz)
	n.rotation.y = face
	root.add_child(n)
	return n


func _smat(mode: int, base: Color, alt: Color, weather := 0.6, paint := 0.0, paint_col := Color.WHITE, bw := 0.2) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/siding.gdshader")
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("alt_color", alt)
	m.set_shader_parameter("weather", weather)
	m.set_shader_parameter("paint_amount", paint)
	m.set_shader_parameter("paint_color", paint_col)
	m.set_shader_parameter("board_w", bw)
	m.set_shader_parameter("noise_tex", MF.noise_tex())
	MF.wall_textures(m)
	return m


func _b(size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> void:
	P.append([MF.box_mesh(size), MF.xf(pos, rot), m])


func _bt(t: Transform3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> void:
	P.append([MF.box_mesh(size), t * MF.xf(pos, rot), m])


func _c(rt: float, rb: float, h: float, pos: Vector3, m: Material, rot := Vector3.ZERO, seg := 10) -> void:
	P.append([MF.cyl_mesh(rt, rb, h, seg), MF.xf(pos, rot), m])


## Tábua/viga de a até b: comprimento no eixo a→b, largura no eixo `across`.
func _plank(a: Vector3, b: Vector3, width: float, thick: float, m: Material, across := Vector3.RIGHT) -> void:
	var L := a.distance_to(b)
	if L < 0.001:
		return
	var z := (b - a) / L
	var x := (across - z * across.dot(z)).normalized()
	var y := z.cross(x)
	P.append([MF.box_mesh(Vector3(width, thick, L)), Transform3D(Basis(x, y, z), (a + b) * 0.5), m])


func _flush(parent: Node3D, vis := 0.0, shadows := true) -> MeshInstance3D:
	if P.is_empty():
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = merge_parts(P)
	mi.visibility_range_end = vis
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	P = []
	return mi


## Junta as peças numa malha, uma superfície por material. Peça com material
## null mantém os materiais das superfícies da própria malha (ex.: carroça).
static func merge_parts(parts: Array) -> ArrayMesh:
	var groups := {}
	var order: Array = []
	for p: Array in parts:
		var mesh: Mesh = p[0]
		var xf: Transform3D = p[1]
		for s in mesh.get_surface_count():
			var m: Material = p[2] if p[2] != null else mesh.surface_get_material(s)
			if not groups.has(m):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[m] = st
				order.append(m)
			(groups[m] as SurfaceTool).append_from(mesh, s, xf)
	var out := ArrayMesh.new()
	for m: Material in order:
		(groups[m] as SurfaceTool).commit(out)
		out.surface_set_material(out.get_surface_count() - 1, m)
	return out


## Empena: triângulo extrudado (base w no eixo X, altura rise, espessura para -Z).
static func prism(w: float, rise: float, depth: float) -> ArrayMesh:
	var key := "%.2f_%.2f_%.2f" % [w, rise, depth]
	if _prism_cache.has(key):
		return _prism_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-w * 0.5, 0, 0)
	var b := Vector3(w * 0.5, 0, 0)
	var c := Vector3(0, rise, 0)
	var dz := Vector3(0, 0, -depth)
	var tris := [[a, b, c], [a + dz, c + dz, b + dz], [a, c, c + dz], [a, c + dz, a + dz], [b, b + dz, c + dz], [b, c + dz, c], [a, a + dz, b + dz], [a, b + dz, b]]
	for tri: Array in tris:
		var n: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized()
		for v: Vector3 in tri:
			st.set_normal(n)
			st.set_uv(Vector2(v.x + v.z, v.y))
			st.add_vertex(v)
	st.generate_tangents()
	var m := st.commit()
	_prism_cache[key] = m
	return m


func _add_rect(cx: float, cz: float, sx: float, sz: float) -> void:
	footprints.append(Rect2(cx - sx * 0.5, cz - sz * 0.5, sx, sz))


func _free_spot(lx: float, lz: float, margin := 0.0) -> bool:
	for r in footprints:
		if r.grow(margin).has_point(Vector2(lx, lz)):
			return false
	return true


# ============================================================ construção
func _build() -> void:
	var c2: Vector2 = Terrain.SITES["valley"]
	C = Vector3(c2.x, terrain.get_height(c2.x, c2.y), c2.y)
	var d := Terrain.VALLEY_DIR.normalized()
	yaw = atan2(-d.y, d.x)
	rng.seed = 7731
	root = Node3D.new()
	root.name = "AguasClaras"
	root.position = C
	root.rotation.y = yaw
	tb.add_child(root)
	_materials()

	# rua: área livre de capim e árvores
	_add_rect(0, 0, STREET_END * 2.0 + 20.0, 12.0)
	_street()
	_houses()
	_windmill_yard(47.0, -22.0)
	tb._windmill(W(-74.0, 27.0))
	_add_rect(-74.0, 27.0, 6.0, 6.0)
	_telegraph()
	_parked()
	_entrance_signs()
	_junction_sign()
	_vegetation()
	tb.points["valley"] = W(0, 0)
	tb.points["valley_spawn"] = W(-70.0, -2.0, 0.2)


func _materials() -> void:
	var tan_a := Color(0.5, 0.37, 0.25)
	var tan_b := Color(0.62, 0.48, 0.33)
	m_walls = [
		_smat(0, tan_a, tan_b, 0.55),                                          # 0 madeira natural cor de mel
		_smat(0, Color(0.34, 0.24, 0.16), Color(0.44, 0.32, 0.22), 0.45),       # 1 madeira escura
		_smat(0, Color(0.5, 0.45, 0.39), Color(0.62, 0.57, 0.49), 0.95),        # 2 cinza prateada (velha)
		_smat(0, tan_a, tan_b, 0.7, 0.82, Color(0.84, 0.79, 0.66)),             # 3 creme desbotado
		_smat(0, tan_a, tan_b, 0.6, 0.8, Color(0.55, 0.22, 0.15)),              # 4 vermelho celeiro
		_smat(1, Color(0.46, 0.34, 0.23), Color(0.56, 0.43, 0.3), 0.75),        # 5 tábua e mata-junta
		_smat(0, tan_a, tan_b, 0.65, 0.78, Color(0.56, 0.61, 0.54)),            # 6 verde-acinzentado
	]
	m_trim = _smat(4, Color(0.42, 0.32, 0.22), Color(0.52, 0.41, 0.3), 0.6)
	m_trim_paint = _smat(4, Color(0.42, 0.32, 0.22), Color(0.52, 0.41, 0.3), 0.6, 0.85, Color(0.86, 0.82, 0.72))
	m_roof = _smat(3, Color(0.28, 0.23, 0.19), Color(0.42, 0.35, 0.29), 0.8)
	m_roof2 = _smat(3, Color(0.36, 0.28, 0.21), Color(0.5, 0.4, 0.3), 0.6)
	m_floor = _smat(2, Color(0.44, 0.34, 0.24), Color(0.56, 0.45, 0.33), 0.6)
	m_door = _smat(4, Color(0.26, 0.18, 0.12), Color(0.34, 0.24, 0.16), 0.3)
	m_post = _smat(4, Color(0.4, 0.33, 0.26), Color(0.5, 0.42, 0.34), 0.8)
	m_found = _smat(4, Color(0.25, 0.2, 0.16), Color(0.32, 0.26, 0.2), 0.9)
	m_fence = _smat(1, Color(0.46, 0.38, 0.3), Color(0.58, 0.5, 0.4), 0.9)
	m_glass = MF.get_window_mat()
	m_shadow = MF.mat(Color(0.04, 0.035, 0.03), 1.0)
	m_iron = MF.metal_mat()
	m_brick = MF.mat(Color(0.5, 0.26, 0.18), 0.92, 0.0, "brick")
	m_insul = MF.mat(Color(0.32, 0.55, 0.52), 0.08, 0.0, "insul")
	m_wire = MF.mat(Color(0.12, 0.11, 0.1), 0.5, 0.6, "wire")
	m_straw = MF.mat(Color(0.78, 0.66, 0.36), 1.0)
	m_sack = MF.cloth_mat(Color(0.7, 0.62, 0.48))
	m_stone = MF.masonry_mat(Color(0.86, 0.84, 0.82))


# ------------------------------------------------------------ rua
func _street() -> void:
	# sequências de prédios dos dois lados: [largura, fundo, andares, telhado, extras]
	var east := [
		[9.0, 11.0, 2, "side", {"sign": "HOTEL ÁGUAS CLARAS", "wall": 0, "balcony": true, "chimney": true, "sign_size": 70}],
		[1.2],
		[7.5, 10.0, 1, "false", {"sign": "BARBEARIA", "wall": 3, "ff": 2.4}],
		[0.8],
		[10.0, 13.0, 2, "false", {"sign": "SALOON BOA SORTE", "wall": 1, "balcony": true, "store": true, "ff": 1.6, "sign_size": 78}],
		[3.5],
		[8.0, 10.0, 2, "front", {"sign": "ARMAZÉM", "wall": 2, "store": true}],
		[1.0],
		[7.0, 9.0, 1, "side", {"sign": "CORREIO", "wall": 6}],
		[6.5],
		[9.0, 11.0, 2, "side", {"sign": "PENSÃO DO VALE", "wall": 0, "balcony": true, "chimney": true}],
		[1.5],
		[8.0, 10.0, 1, "front", {"sign": "SELARIA", "wall": 1, "store": true}],
		[4.0],
		[12.0, 15.0, 2, "barn", {"sign": "ESTÁBULO", "wall": 4}],
	]
	var west := [
		[8.0, 10.0, 2, "front", {"sign": "BANCO DO VALE", "wall": 2, "store": true, "sign_size": 66}],
		[1.0],
		[10.0, 12.0, 2, "side", {"sign": "MERCANTIL", "wall": 0, "balcony": true, "chimney": true, "store": true}],
		[0.8],
		[7.0, 9.0, 1, "false", {"sign": "ALFAIATE", "wall": 3, "ff": 2.2}],
		[5.0],
		[9.0, 11.0, 2, "false", {"sign": "XERIFE", "wall": 1, "balcony": true, "ff": 2.0, "bars": true}],
		[1.0],
		[8.0, 10.0, 1, "side", {"sign": "PADARIA", "wall": 2, "store": true, "chimney": true}],
		[3.0],
		[11.0, 12.0, 2, "side", {"sign": "RESTAURANTE", "wall": 5, "balcony": true}],
		[1.2],
		[7.0, 10.0, 1, "front", {"sign": "FERRARIA", "wall": 1, "forge": true}],
	]
	for side_list: Array in [[east, -1, -57.0], [west, 1, -61.0]]:
		var seq: Array = side_list[0]
		var side: int = side_list[1]
		var cur: float = side_list[2]
		for e: Array in seq:
			if e.size() == 1:
				cur += float(e[0])
				continue
			var w: float = e[0]
			var spec: Dictionary = e[4].duplicate()
			spec["w"] = w
			spec["d"] = e[1]
			spec["stories"] = e[2]
			spec["roof"] = e[3]
			_building(cur + w * 0.5, side, spec)
			cur += w
	# cavalos amarrados, cochos, bancos e miudezas na calçada
	var coats := [Color(0.35, 0.2, 0.1), Color(0.12, 0.1, 0.09), Color(0.6, 0.5, 0.38), Color(0.78, 0.74, 0.66), Color(0.45, 0.28, 0.15), Color(0.25, 0.16, 0.1)]
	var rails := [[-33.0, -1], [-21.0, -1], [-35.0, 1], [-2.0, 1], [12.0, -1], [30.0, 1]]
	for i in rails.size():
		var r: Array = rails[i]
		var lx: float = r[0]
		var s: int = r[1]
		_hitch_rail(lx, s * 5.4)
		var hz := s * 4.1
		for k in (2 if i % 2 == 0 else 1):
			var hx := lx - 0.7 + k * 1.4
			tb._decor_horse(W(hx, hz), yaw + (PI if s > 0 else 0.0) + rng.randf_range(-0.12, 0.12), coats[(i * 2 + k) % coats.size()])
	_trough(-28.0, -5.6, 0.0)
	_trough(8.0, 5.6, 0.0)
	_flush(root, 600.0)
	# pontos dos moradores: meio da rua e calçadas
	for x in range(-60, 50, 9):
		waypoints.append(W(float(x), -FRONT - 0.2 + PD * 0.5, FY + 0.05))
		waypoints.append(W(float(x) + 4.0, FRONT + 0.2 - PD * 0.5, FY + 0.05))
		if x % 18 == 0:
			waypoints.append(W(float(x), rng.randf_range(-3.0, 3.0), 0.05))


func _hitch_rail(lx: float, lz: float) -> void:
	var y := gy(lx, lz)
	for s in [-1, 1]:
		_c(0.07, 0.08, 1.15, Vector3(lx + s * 1.3, y + 0.55, lz), m_post, Vector3.ZERO, 7)
	_c(0.05, 0.05, 2.9, Vector3(lx, y + 1.05, lz), m_post, Vector3(0, 0, PI / 2), 7)
	_add_rect(lx, lz, 3.4, 0.6)


func _trough(lx: float, lz: float, rot: float) -> void:
	var y := gy(lx, lz)
	var t := Transform3D(Basis(Vector3.UP, rot), Vector3(lx, y, lz))
	_bt(t, Vector3(2.2, 0.08, 0.7), Vector3(0, 0.12, 0), m_post)
	for s in [-1, 1]:
		_bt(t, Vector3(2.2, 0.5, 0.06), Vector3(0, 0.38, s * 0.33), m_post)
		_bt(t, Vector3(0.06, 0.5, 0.7), Vector3(s * 1.08, 0.38, 0), m_post)
		_bt(t, Vector3(0.1, 0.12, 0.9), Vector3(s * 0.8, 0.06, 0), m_found)
	_bt(t, Vector3(2.1, 0.03, 0.6), Vector3(0, 0.55, 0), MF.mat(Color(0.12, 0.16, 0.14), 0.05))
	_add_rect(lx, lz, 2.6, 1.2)


# ------------------------------------------------------------ prédio
## spec: w, d, stories, roof ("side" duas águas de lado, "front" empena para a rua,
## "false" fachada falsa, "barn" estábulo), sign, wall, balcony, store, chimney, ff, bars, forge
func _building(lx: float, side: int, spec: Dictionary) -> void:
	var lz := side * FRONT
	var face := PI if side > 0 else 0.0
	var n := _node(lx, lz, face)
	n.name = String(spec.get("sign", "Casa")).replace(" ", "_")
	var w: float = spec["w"]
	var d: float = spec["d"]
	var ns: int = spec["stories"]
	var roof: String = spec["roof"]
	var wall: ShaderMaterial = m_walls[int(spec.get("wall", 0))]
	var store: bool = spec.get("store", false)
	var balcony: bool = spec.get("balcony", false) and ns > 1
	var H := ns * STORY + 0.15
	var trim: ShaderMaterial = m_trim_paint if int(spec.get("wall", 0)) in [3, 4, 6] else m_trim
	var body := tb._body(n)
	tb.static_bodies.append(body)
	P = []
	# pilares e saia (cobre o desnível do chão)
	_b(Vector3(w + 0.06, FY + 0.7, d + 0.06), Vector3(0, (FY - 0.7) * 0.5, -d * 0.5), m_found)
	# corpo
	_b(Vector3(w, H, d), Vector3(0, FY + H * 0.5, -d * 0.5), wall)
	MF.add_collision_box(body, Vector3(w, H + FY, d), Vector3(0, (H + FY) * 0.5, -d * 0.5))
	# cantoneiras e faixa entre os andares
	for sx in [-1.0, 1.0]:
		for z in [0.0, -d]:
			_b(Vector3(0.2, H, 0.2), Vector3(sx * w * 0.5, FY + H * 0.5, z), trim)
	_b(Vector3(w + 0.1, 0.16, d + 0.1), Vector3(0, FY + 0.08, -d * 0.5), trim)
	if ns > 1:
		_b(Vector3(w + 0.1, 0.2, d + 0.1), Vector3(0, FY + STORY + 0.05, -d * 0.5), trim)
	_b(Vector3(w + 0.14, 0.24, d + 0.14), Vector3(0, FY + H - 0.12, -d * 0.5), trim)

	# --- térreo
	var door_x := 0.0
	if roof == "barn":
		_barn_front(w, d, H, trim)
		door_x = 0.0
	elif store:
		door_x = 0.0
		_storefront(w, trim, spec.get("bars", false))
	else:
		door_x = -w * 0.22 if rng.randf() < 0.5 else w * 0.22
		_door(Transform3D(Basis(), Vector3(door_x, FY + 1.15, 0.0)), 1.05, 2.25, false, trim)
		var wx := [-w * 0.36, w * 0.36] if w > 7.5 else [-door_x]
		for x: float in wx:
			if absf(x - door_x) > 1.4:
				_window(Transform3D(Basis(), Vector3(x, FY + 1.6, 0.0)), 0.95, 1.55, trim, spec.get("bars", false))
	# --- andar de cima
	if ns > 1 and roof != "barn":
		var y2 := FY + STORY + 1.55
		var cols := maxi(2, int((w - 1.0) / 2.4))
		for i in cols:
			var x := -w * 0.5 + w * (float(i) + 0.5) / cols
			if balcony and absf(x) < 1.0:
				continue
			_window(Transform3D(Basis(), Vector3(x, y2, 0.0)), 0.9, 1.5, trim, false, i % 2 == 0 and not balcony)
		if balcony:
			_door(Transform3D(Basis(), Vector3(0.0, FY + STORY + 1.15, 0.0)), 0.95, 2.2, true, trim)
	# janelas laterais
	for sx in [-1.0, 1.0]:
		var tside := Transform3D(Basis(Vector3.UP, sx * PI / 2), Vector3(sx * w * 0.5, 0, 0))
		var cnt := int(d / 4.5)
		for i in cnt:
			var zz := -d * (float(i) + 0.75) / (cnt + 0.5)
			for k in ns:
				if roof == "barn" and k == 0:
					continue
				_window(tside * Transform3D(Basis(), Vector3(-sx * zz, FY + 1.6 + k * STORY, 0)), 0.85, 1.4, trim)

	# --- calçada / varanda
	_porch(w, H, ns, balcony and roof != "barn", trim, door_x, body)

	# --- telhado
	var y0 := FY + H
	match roof:
		"side":
			_roof_side(w, d, y0, d * 0.3, wall, trim)
		"front":
			_roof_front(w, d, y0, w * 0.38, wall, trim)
		"barn":
			_roof_front(w, d, y0, w * 0.45, wall, trim, true)
		"false":
			_roof_front(w, d, y0, w * 0.16, wall, trim, false, true)
			_false_front(n, w, y0, float(spec.get("ff", 2.0)), wall, trim, body, String(spec.get("sign", "")), int(spec.get("sign_size", 76)))
	if spec.get("chimney", false):
		var cy := y0 + (d * 0.3 * 0.55 if roof == "side" else 0.6)
		_b(Vector3(0.62, 2.1, 0.62), Vector3(w * 0.28, cy + 0.6, -d * 0.62), m_brick)
		_b(Vector3(0.78, 0.12, 0.78), Vector3(w * 0.28, cy + 1.7, -d * 0.62), m_brick)
		_b(Vector3(0.4, 0.06, 0.4), Vector3(w * 0.28, cy + 1.77, -d * 0.62), m_shadow)
	elif ns == 1 and roof != "false":
		_c(0.09, 0.09, 1.4, Vector3(-w * 0.25, y0 + 1.1, -d * 0.7), m_iron, Vector3.ZERO, 8)
		_c(0.0, 0.2, 0.18, Vector3(-w * 0.25, y0 + 1.9, -d * 0.7), m_iron, Vector3.ZERO, 8)
	if spec.get("forge", false):
		_b(Vector3(1.0, 3.0, 1.0), Vector3(w * 0.3, y0 + 0.9, -d * 0.45), m_brick)
		_b(Vector3(0.6, 0.05, 0.6), Vector3(w * 0.3, y0 + 2.42, -d * 0.45), m_shadow)

	# --- placa
	var sign_text: String = spec.get("sign", "")
	if sign_text != "" and roof != "false":
		var sw := minf(w * 0.82, 1.2 + sign_text.length() * 0.42)
		var sy: float
		var sz: float
		if roof == "barn":
			sy = FY + 4.9
			sz = 0.12
		elif balcony:
			sy = FY + STORY + 0.85
			sz = PD + 0.08
		elif ns > 1:
			sy = FY + H + 0.42 if roof == "front" else FY + H - 0.55
			sz = 0.12
		else:
			sy = FY + H + 0.5 if roof == "front" else FY + 3.45
			sz = PD + 0.18 if roof != "front" else 0.12
		_b(Vector3(sw, 0.7, 0.06), Vector3(0, sy, sz), m_door)
		_b(Vector3(sw + 0.12, 0.06, 0.08), Vector3(0, sy + 0.37, sz), trim)
		_b(Vector3(sw + 0.12, 0.06, 0.08), Vector3(0, sy - 0.37, sz), trim)
		tb._sign(n, sign_text, Vector3(0, sy, sz + 0.05), int(spec.get("sign_size", 76)), Color(0.93, 0.86, 0.68))
	# lampião na calçada
	if rng.randf() < 0.55:
		tb._lamp(n, Vector3(door_x + 1.0, FY + 2.5, 0.35), 1.4, 9.0)
	# miudezas na calçada
	if rng.randf() < 0.6:
		_barrel(Vector3(w * 0.5 - 0.55, FY, PD - 0.7))
	if rng.randf() < 0.5:
		_crates(Vector3(-w * 0.5 + 0.7, FY, PD - 0.9))
	if rng.randf() < 0.55:
		_bench(Vector3(door_x + (1.9 if door_x <= 0.0 else -1.9), FY, 0.35))
	_flush(n, 650.0)
	# área ocupada (local da cidade)
	var cz := lz + side * (d * 0.5 - PD * 0.5) - side * 0.6
	_add_rect(lx, cz, w + 1.2, d + PD + 2.0)


func _window(t: Transform3D, ww: float, wh: float, trim: Material, bars := false, shutters := false) -> void:
	# vidro recuado, caixilho de guilhotina com quatro vidraças em cada folha
	_bt(t, Vector3(ww, wh, 0.05), Vector3(0, 0, -0.04), m_glass)
	var sash := m_trim_paint
	for y in [wh * 0.5 - 0.03, 0.0, -wh * 0.5 + 0.03]:
		_bt(t, Vector3(ww, 0.06, 0.05), Vector3(0, y, -0.01), sash)
	for x in [-ww * 0.5 + 0.03, ww * 0.5 - 0.03]:
		_bt(t, Vector3(0.06, wh, 0.05), Vector3(x, 0, -0.01), sash)
	_bt(t, Vector3(0.025, wh, 0.03), Vector3(0, 0, -0.015), sash)
	for y in [wh * 0.25, -wh * 0.25]:
		_bt(t, Vector3(ww, 0.025, 0.03), Vector3(0, y, -0.015), sash)
	# guarnição, cimalha e peitoril
	for x in [-ww * 0.5 - 0.08, ww * 0.5 + 0.08]:
		_bt(t, Vector3(0.14, wh + 0.1, 0.05), Vector3(x, 0, 0.02), trim)
	_bt(t, Vector3(ww + 0.36, 0.17, 0.05), Vector3(0, wh * 0.5 + 0.13, 0.02), trim)
	_bt(t, Vector3(ww + 0.5, 0.05, 0.13), Vector3(0, wh * 0.5 + 0.24, 0.05), trim)
	_bt(t, Vector3(ww + 0.36, 0.06, 0.15), Vector3(0, -wh * 0.5 - 0.05, 0.06), trim)
	_bt(t, Vector3(ww + 0.1, 0.12, 0.03), Vector3(0, -wh * 0.5 - 0.14, 0.02), trim)
	if bars:
		for i in 5:
			_bt(t, Vector3(0.022, wh, 0.022), Vector3(-ww * 0.4 + i * ww * 0.2, 0, 0.04), m_iron)
	if shutters:
		for s in [-1.0, 1.0]:
			var sx: float = s * (ww * 0.5 + 0.16 + ww * 0.25)
			_bt(t, Vector3(ww * 0.5, wh, 0.04), Vector3(sx, 0, 0.03), m_door)
			for k in 7:
				_bt(t, Vector3(ww * 0.44, 0.03, 0.03), Vector3(sx, -wh * 0.4 + k * wh * 0.133, 0.06), m_door, Vector3(0.5, 0, 0))


func _door(t: Transform3D, dw: float, dh: float, glass: bool, trim: Material) -> void:
	# t: centro da porta na face da parede
	_bt(t, Vector3(dw + 0.08, dh + 0.04, 0.06), Vector3(0, 0, -0.05), m_shadow)
	_bt(t, Vector3(dw, dh, 0.05), Vector3(0, 0, -0.02), m_door)
	for sx in [-1.0, 1.0]:
		_bt(t, Vector3(dw * 0.34, dh * 0.3, 0.02), Vector3(sx * dw * 0.21, -dh * 0.2, 0.01), m_door)
		if glass:
			_bt(t, Vector3(dw * 0.34, dh * 0.32, 0.02), Vector3(sx * dw * 0.21, dh * 0.2, 0.0), m_glass)
		else:
			_bt(t, Vector3(dw * 0.34, dh * 0.3, 0.02), Vector3(sx * dw * 0.21, dh * 0.2, 0.01), m_door)
	P.append([MF.sphere_mesh(0.035, 8), t * MF.xf(Vector3(dw * 0.38, -0.05, 0.03)), m_iron])
	# bandeira de vidro e guarnição
	_bt(t, Vector3(dw, 0.34, 0.04), Vector3(0, dh * 0.5 + 0.25, -0.03), m_glass)
	_bt(t, Vector3(dw + 0.1, 0.05, 0.05), Vector3(0, dh * 0.5 + 0.06, 0.0), trim)
	for x in [-dw * 0.5 - 0.08, dw * 0.5 + 0.08]:
		_bt(t, Vector3(0.15, dh + 0.5, 0.05), Vector3(x, 0.25, 0.02), trim)
	_bt(t, Vector3(dw + 0.5, 0.18, 0.06), Vector3(0, dh * 0.5 + 0.52, 0.02), trim)
	_bt(t, Vector3(dw + 0.64, 0.05, 0.14), Vector3(0, dh * 0.5 + 0.63, 0.05), trim)


func _storefront(w: float, trim: Material, bars: bool) -> void:
	# porta dupla envidraçada no meio, vitrines dos lados sobre rodapé almofadado
	var t := Transform3D(Basis(), Vector3(0, FY + 1.2, 0.0))
	for s in [-1.0, 1.0]:
		_door(t * Transform3D(Basis(), Vector3(s * 0.48, 0, 0)), 0.92, 2.35, true, trim)
	var span := (w * 0.5 - 1.3) - 0.5
	if span < 1.0:
		return
	for s in [-1.0, 1.0]:
		var cx: float = s * (1.3 + span * 0.5)
		var wt := Transform3D(Basis(), Vector3(cx, FY + 1.65, 0.0))
		_bt(wt, Vector3(span, 1.75, 0.05), Vector3(0, 0, -0.05), m_glass)
		var panes := maxi(1, int(span / 1.1))
		for i in panes + 1:
			_bt(wt, Vector3(0.07, 1.75, 0.07), Vector3(-span * 0.5 + span * i / panes, 0, 0.0), trim)
		_bt(wt, Vector3(span + 0.1, 0.09, 0.08), Vector3(0, 0.9, 0.0), trim)
		_bt(wt, Vector3(span + 0.2, 0.08, 0.2), Vector3(0, -0.92, 0.07), trim)
		# rodapé almofadado
		_bt(wt, Vector3(span, 0.62, 0.06), Vector3(0, -1.28, 0.0), m_door)
		for i in panes:
			_bt(wt, Vector3(span / panes - 0.2, 0.36, 0.02), Vector3(-span * 0.5 + span * (i + 0.5) / panes, -1.28, 0.04), trim)
		if bars:
			for i in int(span / 0.2):
				_bt(wt, Vector3(0.022, 1.7, 0.022), Vector3(-span * 0.5 + 0.1 + i * 0.2, 0, 0.06), m_iron)
	# toldo de lona listrado? não: cimalha corrida sobre as vitrines
	_bt(t, Vector3(w - 0.4, 0.22, 0.12), Vector3(0, 1.62, 0.04), trim)


func _barn_front(w: float, d: float, H: float, trim: Material) -> void:
	# portão de correr em X, porta do palheiro e polia para içar feno
	var dw := 3.4
	var dh := 3.4
	_b(Vector3(dw + 0.1, dh, 0.05), Vector3(0, FY + dh * 0.5, -0.03), m_shadow)
	for s in [-1.0, 1.0]:
		var cx: float = s * dw * 0.25 + s * 0.4
		_b(Vector3(dw * 0.5, dh, 0.08), Vector3(cx, FY + dh * 0.5, 0.06), m_walls[5])
		for y in [0.1, dh * 0.5, dh - 0.1]:
			_b(Vector3(dw * 0.5, 0.14, 0.05), Vector3(cx, FY + y, 0.12), trim)
		for x in [-dw * 0.25 + 0.07, dw * 0.25 - 0.07]:
			_b(Vector3(0.14, dh, 0.05), Vector3(cx + x, FY + dh * 0.5, 0.12), trim)
		var diag := sqrt(dw * dw * 0.25 + dh * dh) * 0.48
		var ang := atan2(dw * 0.5, dh)
		_b(Vector3(0.14, diag * 2.0 * 0.5, 0.05), Vector3(cx, FY + dh * 0.25, 0.13), trim, Vector3(0, 0, ang * s))
		_b(Vector3(0.14, diag * 2.0 * 0.5, 0.05), Vector3(cx, FY + dh * 0.75, 0.13), trim, Vector3(0, 0, -ang * s))
	_b(Vector3(dw * 2.0, 0.1, 0.1), Vector3(0, FY + dh + 0.15, 0.14), m_iron)
	# palheiro
	_b(Vector3(1.6, 1.5, 0.05), Vector3(0, FY + 6.2, -0.03), m_shadow)
	_b(Vector3(0.8, 1.4, 0.06), Vector3(-0.45, FY + 6.2, 0.05), m_walls[5], Vector3(0, 0.5, 0))
	_b(Vector3(0.2, 0.2, 1.6), Vector3(0, FY + H + 1.2, 0.7), m_post)
	_c(0.12, 0.12, 0.08, Vector3(0, FY + H + 1.0, 1.35), m_iron, Vector3(0, 0, PI / 2), 10)
	_c(0.012, 0.012, 2.4, Vector3(0, FY + H - 0.3, 1.35), MF.mat(Color(0.6, 0.5, 0.35), 0.95), Vector3.ZERO, 5)
	# feno saindo do palheiro
	_b(Vector3(1.2, 0.4, 0.5), Vector3(0.1, FY + 5.6, 0.1), m_straw, Vector3(0.1, 0, 0.05))


func _porch(w: float, H: float, ns: int, balcony: bool, trim: Material, door_x: float, body: StaticBody3D) -> void:
	var pd := PD
	# assoalho, viga de borda e degraus na frente da porta
	_b(Vector3(w + 0.3, 0.1, pd), Vector3(0, FY - 0.05, pd * 0.5), m_floor)
	_b(Vector3(w + 0.3, FY + 0.5, 0.1), Vector3(0, (FY - 0.5) * 0.5 - 0.05, pd - 0.05), m_found)
	MF.add_collision_box(body, Vector3(w + 0.3, FY, pd), Vector3(0, FY * 0.5, pd * 0.5))
	var stx := clampf(door_x, -w * 0.5 + 1.2, w * 0.5 - 1.2)
	_b(Vector3(1.9, 0.3, 0.32), Vector3(stx, 0.15, pd + 0.16), m_floor)
	_b(Vector3(1.9, 0.15, 0.32), Vector3(stx, 0.075, pd + 0.48), m_floor)
	for s in [-1.0, 1.0]:
		_b(Vector3(0.06, 0.32, 0.66), Vector3(stx + s * 0.95, 0.16, pd + 0.32), m_post)
	var ramp := CollisionShape3D.new()
	var rs := BoxShape3D.new()
	rs.size = Vector3(w + 0.3, 0.1, 1.3)
	ramp.shape = rs
	ramp.position = Vector3(0, FY * 0.5 - 0.05, pd + 0.55)
	ramp.rotation.x = atan2(FY, 1.2)
	body.add_child(ramp)
	# esteios com mãos-francesas
	var ph := 3.0
	var posts := maxi(2, int(round(w / 2.9)) + 1)
	for i in posts:
		var px := -w * 0.5 + 0.12 + i * (w - 0.24) / (posts - 1)
		_b(Vector3(0.15, ph, 0.15), Vector3(px, FY + ph * 0.5, pd - 0.12), m_post)
		_b(Vector3(0.22, 0.14, 0.22), Vector3(px, FY + 0.07, pd - 0.12), m_post)
		for s in [-1.0, 1.0]:
			if (s < 0.0 and i == 0) or (s > 0.0 and i == posts - 1):
				continue
			_b(Vector3(0.07, 0.62, 0.07), Vector3(px + s * 0.22, FY + ph - 0.24, pd - 0.12), m_post, Vector3(0, 0, -s * 0.78))
		MF.add_collision_box(body, Vector3(0.15, ph, 0.15), Vector3(px, FY + ph * 0.5, pd - 0.12))
	_b(Vector3(w + 0.3, 0.22, 0.16), Vector3(0, FY + ph + 0.11, pd - 0.12), m_post)
	if balcony:
		# sacada: assoalho sobre a varanda, balaústres e cobertura própria
		var dt := FY + ph + 0.36
		_b(Vector3(w + 0.3, 0.14, pd + 0.1), Vector3(0, dt - 0.07, pd * 0.5), m_floor)
		_b(Vector3(w + 0.36, 0.2, 0.06), Vector3(0, dt - 0.1, pd + 0.06), trim)
		var rail_h := 0.95
		# corrimão da frente e das laterais
		_b(Vector3(w + 0.2, 0.08, 0.12), Vector3(0, dt + rail_h, pd - 0.1), trim)
		_b(Vector3(w + 0.2, 0.06, 0.08), Vector3(0, dt + 0.12, pd - 0.1), trim)
		var nb := int((w + 0.1) / 0.16)
		for i in nb:
			var bx := -w * 0.5 + 0.08 + i * (w - 0.16) / maxf(nb - 1, 1)
			_b(Vector3(0.045, rail_h - 0.15, 0.045), Vector3(bx, dt + 0.12 + (rail_h - 0.15) * 0.5, pd - 0.1), trim)
		for s in [-1.0, 1.0]:
			var sx: float = s * (w * 0.5 + 0.05)
			_b(Vector3(0.12, 0.08, pd), Vector3(sx, dt + rail_h, pd * 0.5 - 0.05), trim)
			for k in int(pd / 0.16):
				_b(Vector3(0.045, rail_h - 0.15, 0.045), Vector3(sx, dt + 0.12 + (rail_h - 0.15) * 0.5, 0.1 + k * 0.16), trim)
		# esteios de cima e telhado da sacada
		var uh := 2.45
		for i in posts:
			var px := -w * 0.5 + 0.12 + i * (w - 0.24) / (posts - 1)
			_b(Vector3(0.13, uh, 0.13), Vector3(px, dt + uh * 0.5, pd - 0.12), m_post)
		_b(Vector3(w + 0.3, 0.18, 0.14), Vector3(0, dt + uh + 0.09, pd - 0.12), m_post)
		var hi := minf(dt + uh + 0.55, FY + H - 0.1)
		_plank(Vector3(0, hi, -0.05), Vector3(0, dt + uh + 0.12, pd + 0.35), w + 0.5, 0.1, m_roof2)
	else:
		var hi2 := FY + ph + 0.55
		if ns == 1:
			hi2 = minf(hi2, FY + H - 0.05)
		_plank(Vector3(0, hi2, -0.05), Vector3(0, FY + ph + 0.18, pd + 0.4), w + 0.5, 0.1, m_roof2)
		_b(Vector3(w + 0.5, 0.16, 0.04), Vector3(0, FY + ph + 0.14, pd + 0.42), trim)


func _roof_side(w: float, d: float, y0: float, rise: float, wall: Material, trim: Material) -> void:
	var ov := 0.45
	var ridge := Vector3(0, y0 + rise + 0.08, -d * 0.5)
	for s in [-1.0, 1.0]:
		var eave := Vector3(0, y0 - ov * rise / (d * 0.5) + 0.05, -d * 0.5 + s * (d * 0.5 + ov))
		_plank(ridge, eave, w + 0.7, 0.12, m_roof)
		# beiral (testeira) ao longo da borda
		_b(Vector3(w + 0.72, 0.2, 0.05), eave + Vector3(0, -0.09, s * 0.03), trim)
	_b(Vector3(w + 0.75, 0.12, 0.3), ridge + Vector3(0, 0.07, 0), trim)
	for s in [-1.0, 1.0]:
		var gx: float = s * w * 0.5 - s * 0.2
		P.append([prism(d, rise, 0.2), MF.xf(Vector3(gx + s * 0.2, y0, -d * 0.5), Vector3(0, s * PI / 2, 0)), wall])
		# tábuas de empena
		for k in [-1.0, 1.0]:
			_plank(Vector3(s * (w * 0.5 + 0.34), y0 - 0.12, -d * 0.5 + k * (d * 0.5 + ov)), Vector3(s * (w * 0.5 + 0.34), y0 + rise + 0.02, -d * 0.5), 0.06, 0.24, trim, Vector3.RIGHT)
		# janelinha do sótão
		_window(Transform3D(Basis(Vector3.UP, s * PI / 2), Vector3(s * w * 0.5 + s * 0.02, y0 + rise * 0.38, -d * 0.5)), 0.6, 0.8, trim)


func _roof_front(w: float, d: float, y0: float, rise: float, wall: Material, trim: Material, barn := false, hidden := false) -> void:
	var ov := 0.4
	var zc := -d * 0.5 + 0.12
	var ridge := Vector3(0, y0 + rise + 0.08, zc)
	for s in [-1.0, 1.0]:
		var eave := Vector3(s * (w * 0.5 + ov), y0 - ov * rise / (w * 0.5) + 0.05, zc)
		_plank(ridge, eave, d + 0.75, 0.12, m_roof, Vector3.BACK)
		_b(Vector3(0.05, 0.2, d + 0.78), eave + Vector3(s * 0.03, -0.09, 0), trim)
	_b(Vector3(0.3, 0.12, d + 0.8), ridge + Vector3(0, 0.07, 0), trim)
	# empenas da frente e de trás
	P.append([prism(w, rise, 0.2), MF.xf(Vector3(0, y0, 0.0)), wall])
	P.append([prism(w, rise, 0.2), MF.xf(Vector3(0, y0, -d + 0.2)), wall])
	# tábuas de empena na frente (com o beiral) e janela no oitão
	if hidden:
		return
	for s in [-1.0, 1.0]:
		_plank(Vector3(s * (w * 0.5 + ov), y0 - ov * rise / (w * 0.5) - 0.06, 0.3), Vector3(0, y0 + rise + 0.02, 0.3), 0.07, 0.26, trim, Vector3.BACK)
	if barn:
		return
	_b(Vector3(w + 0.1, 0.14, 0.1), Vector3(0, y0 + 0.07, 0.05), trim)
	if rise > 1.6:
		_window(Transform3D(Basis(), Vector3(0, y0 + rise * 0.5, 0.0)), 0.7, 0.95, trim)


func _false_front(n: Node3D, w: float, y0: float, ff: float, wall: Material, trim: Material, body: StaticBody3D, sign_text: String, sign_size: int) -> void:
	# fachada falsa retangular com cornija apoiada em cachorros e a placa grande
	var top := y0 + ff
	_b(Vector3(w + 0.2, ff + 0.3, 0.2), Vector3(0, y0 + ff * 0.5 - 0.15, 0.0), wall)
	MF.add_collision_box(body, Vector3(w + 0.2, ff, 0.2), Vector3(0, y0 + ff * 0.5, 0.0))
	_b(Vector3(w + 0.8, 0.22, 0.5), Vector3(0, top + 0.11, 0.12), trim)
	_b(Vector3(w + 0.6, 0.1, 0.36), Vector3(0, top - 0.04, 0.08), trim)
	_b(Vector3(w + 0.4, 0.12, 0.08), Vector3(0, top - 0.52, 0.12), trim)
	var nb := int(w / 0.75)
	for i in nb + 1:
		var x := -w * 0.5 + i * w / nb
		_b(Vector3(0.1, 0.4, 0.26), Vector3(x, top - 0.28, 0.2), trim)
	for s in [-1.0, 1.0]:
		_b(Vector3(0.24, ff + 0.4, 0.26), Vector3(s * (w * 0.5 + 0.02), y0 + ff * 0.5 - 0.1, 0.05), trim)
	# tampa da fachada por trás
	_b(Vector3(w + 0.2, 0.08, 0.3), Vector3(0, top + 0.02, -0.2), m_roof)
	# placa pintada na fachada
	if sign_text != "":
		var sw := minf(w - 0.3, 1.2 + sign_text.length() * 0.42)
		var sy := y0 + (ff - 0.55) * 0.5
		_b(Vector3(sw, minf(0.85, ff - 0.75), 0.05), Vector3(0, sy, 0.13), m_door)
		_b(Vector3(sw + 0.14, 0.06, 0.07), Vector3(0, sy + minf(0.85, ff - 0.75) * 0.5 + 0.02, 0.14), trim)
		_b(Vector3(sw + 0.14, 0.06, 0.07), Vector3(0, sy - minf(0.85, ff - 0.75) * 0.5 - 0.02, 0.14), trim)
		tb._sign(n, sign_text, Vector3(0, sy, 0.17), sign_size, Color(0.93, 0.86, 0.68))


# ------------------------------------------------------------ objetos
func _barrel(p: Vector3) -> void:
	var m := m_trim
	_c(0.3, 0.27, 0.88, p + Vector3(0, 0.44, 0), m, Vector3.ZERO, 14)
	_c(0.27, 0.3, 0.001, p + Vector3(0, 0.44, 0), m, Vector3.ZERO, 14)
	for y in [0.1, 0.32, 0.56, 0.78]:
		var r := 0.3 - absf(y - 0.44) * 0.06 + 0.012
		_c(r, r, 0.04, p + Vector3(0, y, 0), m_iron, Vector3.ZERO, 14)
	_c(0.26, 0.26, 0.02, p + Vector3(0, 0.885, 0), m_door, Vector3.ZERO, 14)


func _crates(p: Vector3) -> void:
	var s := rng.randf_range(0.6, 0.85)
	_crate(p, s, rng.randf_range(-0.3, 0.3))
	if rng.randf() < 0.6:
		_crate(p + Vector3(0.05, s, 0.02), s * 0.8, rng.randf_range(-0.4, 0.4))


func _crate(p: Vector3, s: float, rot: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, rot), p)
	_bt(t, Vector3(s, s, s), Vector3(0, s * 0.5, 0), m_trim)
	for sy in [0.06, s - 0.06]:
		for sz in [-1.0, 1.0]:
			_bt(t, Vector3(s + 0.02, 0.08, 0.03), Vector3(0, sy, sz * (s * 0.5 + 0.01)), m_post)
			_bt(t, Vector3(0.03, 0.08, s + 0.02), Vector3(sz * (s * 0.5 + 0.01), sy, 0), m_post)
	for sz in [-1.0, 1.0]:
		_bt(t, Vector3(s * 1.3, 0.07, 0.02), Vector3(0, s * 0.5, sz * (s * 0.5 + 0.015)), m_post, Vector3(0, 0, 0.78))


func _bench(p: Vector3) -> void:
	_b(Vector3(1.8, 0.06, 0.4), p + Vector3(0, 0.45, 0), m_post)
	_b(Vector3(1.8, 0.3, 0.05), p + Vector3(0, 0.75, -0.18), m_post, Vector3(-0.15, 0, 0))
	for s in [-1.0, 1.0]:
		_b(Vector3(0.06, 0.45, 0.36), p + Vector3(s * 0.8, 0.22, 0), m_post)


func _hay(p: Vector3, rot: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, rot), p)
	_bt(t, Vector3(1.1, 0.5, 0.6), Vector3(0, 0.25, 0), m_straw)
	for x in [-0.25, 0.25]:
		_bt(t, Vector3(0.03, 0.52, 0.62), Vector3(x, 0.25, 0), MF.mat(Color(0.55, 0.45, 0.3), 0.9))


# ------------------------------------------------------------ casas
func _houses() -> void:
	# casas térreas depois das lojas, recuadas, com cerca de ripas e horta
	var list := [[21.0, 1, 0], [35.0, 1, 2]]
	for h: Array in list:
		var lx: float = h[0]
		var side: int = h[1]
		var lz := side * (FRONT + 4.0)
		var n := _node(lx, lz, PI if side > 0 else 0.0)
		var body := tb._body(n)
		_flush(root, 400.0)
		var w := 8.0
		var d := 7.0
		var H := 3.0
		var wall: ShaderMaterial = m_walls[int(h[2])]
		var trim: ShaderMaterial = m_trim_paint if int(h[2]) in [3, 4, 6] else m_trim
		_b(Vector3(w + 0.06, FY + 0.7, d + 0.06), Vector3(0, (FY - 0.7) * 0.5, -d * 0.5), m_found)
		_b(Vector3(w, H, d), Vector3(0, FY + H * 0.5, -d * 0.5), wall)
		MF.add_collision_box(body, Vector3(w, H + FY, d), Vector3(0, (H + FY) * 0.5, -d * 0.5))
		for sx in [-1.0, 1.0]:
			for z in [0.0, -d]:
				_b(Vector3(0.18, H, 0.18), Vector3(sx * w * 0.5, FY + H * 0.5, z), trim)
		_door(Transform3D(Basis(), Vector3(0.0, FY + 1.12, 0.0)), 1.0, 2.2, false, trim)
		for x in [-2.6, 2.6]:
			_window(Transform3D(Basis(), Vector3(x, FY + 1.55, 0.0)), 0.9, 1.4, trim, false, true)
		_porch(w, H, 1, false, trim, 0.0, body)
		_roof_side(w, d, FY + H, 1.9, wall, trim)
		_b(Vector3(0.6, 1.8, 0.6), Vector3(w * 0.3, FY + H + 1.2, -d * 0.6), m_stone)
		# cadeira de balanço na varanda
		_b(Vector3(0.5, 0.05, 0.5), Vector3(-2.0, FY + 0.45, 1.2), m_post)
		_b(Vector3(0.5, 0.6, 0.05), Vector3(-2.0, FY + 0.8, 0.97), m_post, Vector3(-0.2, 0, 0))
		_flush(n, 500.0)
		# cerca de ripas na frente
		var a := Vector2(lx - w * 0.5 - 1.5, lz - side * (PD + 2.2))
		var b := Vector2(lx + w * 0.5 + 1.5, lz - side * (PD + 2.2))
		_picket(a, Vector2(lx - 1.0, a.y))
		_picket(Vector2(lx + 1.0, a.y), b)
		_picket(a, Vector2(a.x, lz + side * d * 0.5))
		_picket(b, Vector2(b.x, lz + side * d * 0.5))
		_add_rect(lx, lz + side * (d * 0.5 - PD * 0.5 - 1.1), w + 3.4, d + PD + 2.6)
		# varal com roupa, um tonel de chuva
		_barrel(Vector3(lx - w * 0.5 - 0.5, gy(lx - w * 0.5 - 0.5, lz - side * 1.0), lz - side * 1.0))
	_flush(root, 400.0)


func _picket(a: Vector2, b: Vector2, h := 1.05) -> void:
	var L := a.distance_to(b)
	var dir := (b - a) / L
	var across := Vector3(dir.x, 0, dir.y)
	var np := maxi(1, int(L / 2.2))
	for i in np + 1:
		var q := a.lerp(b, float(i) / np)
		var y := gy(q.x, q.y)
		_b(Vector3(0.1, h + 0.15, 0.1), Vector3(q.x, y + (h + 0.15) * 0.5, q.y), m_post)
	for i in np:
		var q0 := a.lerp(b, float(i) / np)
		var q1 := a.lerp(b, float(i + 1) / np)
		var y0 := gy(q0.x, q0.y)
		var y1 := gy(q1.x, q1.y)
		for hy in [0.25, h - 0.2]:
			_plank(Vector3(q0.x, y0 + hy, q0.y), Vector3(q1.x, y1 + hy, q1.y), 0.03, 0.08, m_fence, Vector3.UP)
	var cnt := int(L / 0.14)
	for i in cnt:
		var q := a.lerp(b, (float(i) + 0.5) / cnt)
		var y := gy(q.x, q.y)
		var hh := h + rng.randf_range(-0.04, 0.03)
		P.append([MF.box_mesh(Vector3(0.08, hh, 0.022)), Transform3D(Basis(Vector3.UP, atan2(-dir.y, dir.x)), Vector3(q.x, y + hh * 0.5, q.y) + Vector3(-dir.y, 0, dir.x) * 0.06), m_fence])
	_add_rect((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, absf(b.x - a.x) + 0.4, absf(b.y - a.y) + 0.4)


func _board_fence(a: Vector2, b: Vector2, h := 1.9) -> void:
	# cerca alta de tábuas verticais encostadas (como a do catavento)
	var L := a.distance_to(b)
	var dir := (b - a) / L
	var nrm := Vector2(-dir.y, dir.x)
	var np := maxi(1, int(L / 2.4))
	var body := StaticBody3D.new()
	root.add_child(body)
	for i in np + 1:
		var q := a.lerp(b, float(i) / np)
		var y := gy(q.x, q.y)
		_b(Vector3(0.14, h + 0.1, 0.14), Vector3(q.x, y + (h + 0.1) * 0.5, q.y), m_post)
	for i in np:
		var q0 := a.lerp(b, float(i) / np)
		var q1 := a.lerp(b, float(i + 1) / np)
		for hy in [0.3, h - 0.3]:
			_plank(Vector3(q0.x, gy(q0.x, q0.y) + hy, q0.y) + Vector3(nrm.x, 0, nrm.y) * 0.1, Vector3(q1.x, gy(q1.x, q1.y) + hy, q1.y) + Vector3(nrm.x, 0, nrm.y) * 0.1, 0.05, 0.12, m_post, Vector3.UP)
	var cnt := int(L / 0.2)
	for i in cnt:
		var q := a.lerp(b, (float(i) + 0.5) / cnt)
		if rng.randf() < 0.04:
			continue      # tábua faltando
		var y := gy(q.x, q.y) - 0.05
		var hh := h + rng.randf_range(-0.12, 0.04)
		P.append([MF.box_mesh(Vector3(0.19, hh, 0.025)), Transform3D(Basis(Vector3.UP, atan2(-dir.y, dir.x)) * Basis(Vector3.BACK, rng.randf_range(-0.02, 0.02)), Vector3(q.x, y + hh * 0.5, q.y) + Vector3(nrm.x, 0, nrm.y) * 0.16), m_fence])
	var mid := (a + b) * 0.5
	MF.add_collision_box(body, Vector3(L, h, 0.3), Vector3(mid.x, gy(mid.x, mid.y) + h * 0.5, mid.y), Vector3(0, atan2(-dir.y, dir.x), 0))


func _windmill_yard(lx: float, lz: float) -> void:
	tb._windmill(W(lx, lz))
	var r := 7.0
	var c := [Vector2(lx - r, lz - r), Vector2(lx + r, lz - r), Vector2(lx + r, lz + r), Vector2(lx - r, lz + r)]
	_board_fence(c[0], c[1])
	_board_fence(c[1], c[2])
	_board_fence(c[2], c[3] + Vector2(3.0, 0))      # portão aberto
	_board_fence(c[3], c[0])
	_add_rect(lx, lz, r * 2.0 + 1.0, r * 2.0 + 1.0)
	for i in 4:
		_hay(Vector3(lx - 4.5 + i * 1.2, gy(lx - 4.5 + i * 1.2, lz - 5.0), lz - 5.0), rng.randf_range(-0.2, 0.2))
	_flush(root, 500.0)


# ------------------------------------------------------------ telégrafo
func _telegraph() -> void:
	# postes na beira da rua (lado do rio) e seguindo a estrada até o entroncamento
	var poles: Array[Vector3] = []
	var x := 62.0
	while x > -85.0:
		poles.append(W(x, -5.25))
		x -= 29.0
	var road: PackedVector2Array = terrain.roads[terrain.roads.size() - 1]
	var east := Vector2(-Terrain.VALLEY_DIR.y, Terrain.VALLEY_DIR.x) * -1.0
	var pts: Array[Vector2] = []
	for i in road.size() - 1:
		var a := road[i]
		var b := road[i + 1]
		var L := a.distance_to(b)
		var k := maxi(1, int(L / 2.0))
		for s in k:
			pts.append(a.lerp(b, float(s) / k))
	var last := Vector2(poles[poles.size() - 1].x, poles[poles.size() - 1].z)
	var acc := 0.0
	for i in range(pts.size() - 2, -1, -1):
		var p := pts[i]
		if Vector2(p.x, p.y).distance_to(Vector2(C.x, C.z)) < 95.0:
			continue
		var dir := (pts[i + 1] - p).normalized()
		var side := Vector2(-dir.y, dir.x)
		if side.dot(east) < 0.0:
			side = -side
		var q := p + side * 7.5
		acc = q.distance_to(last)
		if acc >= 38.0:
			poles.append(Vector3(q.x, terrain.get_height(q.x, q.y), q.y))
			last = q
	var node := Node3D.new()
	node.name = "Telegrafo"
	tb.add_child(node)
	var body := StaticBody3D.new()
	node.add_child(body)
	var arms: Array = []
	for i in poles.size():
		var p := poles[i]
		var dnext := (poles[mini(i + 1, poles.size() - 1)] - poles[maxi(i - 1, 0)])
		dnext.y = 0.0
		dnext = dnext.normalized()
		var ang := atan2(dnext.x, dnext.z)
		var lean := Vector3(rng.randf_range(-0.025, 0.025), 0, rng.randf_range(-0.025, 0.025))
		var bs := Basis(Vector3.UP, ang) * Basis.from_euler(lean)
		var t := Transform3D(bs, p)
		var h := 8.2
		P.append([MF.cyl_mesh(0.1, 0.15, h + 1.0, 9), t * MF.xf(Vector3(0, h * 0.5 - 0.5, 0)), m_post])
		P.append([MF.cyl_mesh(0.105, 0.105, 0.02, 9), t * MF.xf(Vector3(0, h, 0)), m_shadow])
		# cruzeta com mãos-francesas e quatro isoladores de vidro
		var ay := h - 0.45
		_bt(t, Vector3(2.1, 0.11, 0.13), Vector3(0, ay, 0.12), m_post)
		for s in [-1.0, 1.0]:
			_bt(t, Vector3(0.04, 0.8, 0.03), Vector3(s * 0.3, ay - 0.36, 0.12), m_iron, Vector3(0, 0, s * 0.72))
		var tips: Array[Vector3] = []
		for xx in [-0.95, -0.4, 0.4, 0.95]:
			_bt(t, Vector3(0.03, 0.14, 0.03), Vector3(xx, ay + 0.12, 0.12), m_post)
			P.append([MF.cyl_mesh(0.035, 0.045, 0.1, 8), t * MF.xf(Vector3(xx, ay + 0.24, 0.12)), m_insul])
			P.append([MF.sphere_mesh(0.03, 6), t * MF.xf(Vector3(xx, ay + 0.29, 0.12)), m_insul])
			tips.append(t * Vector3(xx, ay + 0.27, 0.12))
		arms.append(tips)
		# degraus de ferro para o guarda-fios
		for k in 6:
			var ky := 2.4 + k * 0.45
			_bt(t, Vector3(0.24, 0.025, 0.025), Vector3(0, ky, 0.12 if k % 2 == 0 else -0.12), m_iron, Vector3(0, PI / 2 if k % 2 == 0 else 0.0, 0))
		MF.add_collision_cyl(body, 0.16, 3.0, p + Vector3(0, 1.5, 0))
	# fios em catenária (barriga maior nos vãos longos)
	var wire_parts: Array = []
	for i in arms.size() - 1:
		var A: Array = arms[i]
		var B: Array = arms[i + 1]
		for k in 4:
			_wire(A[k], B[k], wire_parts)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for seg: Array in wire_parts:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var dir := (b - a).normalized()
		var u := dir.cross(Vector3.UP).normalized() * 0.014
		var v := Vector3.UP * 0.014
		var q := [a - u, b - u, b + u, a - u, b + u, a + u, a - v, b - v, b + v, a - v, b + v, a + v]
		for k in 12:
			st.set_normal(Vector3.UP if k < 6 else u.normalized())
			st.add_vertex(q[k])
	var wm := MeshInstance3D.new()
	wm.mesh = st.commit()
	wm.material_override = m_wire
	wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wm.visibility_range_end = 260.0
	node.add_child(wm)
	var mi := _flush(node, 900.0)
	if mi:
		mi.name = "Postes"


func _wire(a: Vector3, b: Vector3, out: Array) -> void:
	var L := a.distance_to(b)
	var sag := 0.0035 * L * L / 10.0 + 0.15
	var n := 14
	var prev := a
	for i in range(1, n + 1):
		var t := float(i) / n
		var p := a.lerp(b, t) - Vector3(0, 4.0 * sag * t * (1.0 - t), 0)
		out.append([prev, p])
		prev = p


# ------------------------------------------------------------ carroças paradas
func _parked() -> void:
	# carroção de carga solto na frente do armazém e outro coberto perto do estábulo
	_loose_wagon(-7.0, -4.6, PI * 0.5 + 0.06, false)
	_loose_wagon(55.0, 4.0, PI * 0.5 - 0.3, true)
	_flush(root, 500.0)
	# parelha atrelada esperando na frente do hotel, com o cocheiro no banco
	var pw := ParkedWagon.new()
	pw.at = W(-50.0, -4.3)
	pw.dir = (W(-44.0, -4.3) - W(-50.0, -4.3)).normalized()
	pw.terrain = terrain
	pw.covered = false
	pw.paint = Color(0.2, 0.3, 0.38)
	tb.add_child(pw)
	_add_rect(-48.0, -4.3, 9.0, 3.0)


func _loose_wagon(lx: float, lz: float, rot: float, covered: bool) -> void:
	var wm := WagonModel.new()
	wm.covered = covered
	wm.paint = Color(0.32, 0.36, 0.28) if covered else Color(0.42, 0.18, 0.12)
	var body_mesh := wm._body_mesh()
	wm.free()
	var y := gy(lx, lz)
	var t := Transform3D(Basis(Vector3.UP, rot), Vector3(lx, y, lz))
	P.append([body_mesh, t, null])
	for x: float in [-1.0, 1.0]:
		P.append([WagonModel.wheel_mesh(WagonModel.R_REAR), t * MF.xf(Vector3(x * WagonModel.TRACK, WagonModel.R_REAR, 0), Vector3(0, 0.0 if x > 0.0 else PI, 0)), null])
	var ft := t * Transform3D(Basis(Vector3.UP, 0.25), Vector3(0, 0, -WagonModel.WB))
	P.append([WagonModel._fgear_mesh(), ft, null])
	for x: float in [-1.0, 1.0]:
		P.append([WagonModel.wheel_mesh(WagonModel.R_FRONT), ft * MF.xf(Vector3(x * WagonModel.TRACK, WagonModel.R_FRONT, 0), Vector3(0, 0.0 if x > 0.0 else PI, 0)), null])
	# lança apoiada no chão
	var a := ft * Vector3(0, 0.52, -0.8)
	var b := ft * Vector3(0, 0.08, -3.6)
	_plank(a, b, 0.09, 0.09, m_door, Vector3.RIGHT)
	if not covered:
		# carga: sacos e caixotes
		for i in 4:
			P.append([MF.sphere_mesh(0.3, 8), t * MF.xf(Vector3(rng.randf_range(-0.35, 0.35), 1.15, -0.4 - i * 0.55), Vector3(0, rng.randf() * PI, 0), Vector3(1.0, 0.6, 1.4)), m_sack])
		_crate(t * Vector3(0.1, 0.93, -2.3), 0.6, 0.2)
	var body := StaticBody3D.new()
	root.add_child(body)
	MF.add_collision_box(body, Vector3(1.7, 1.6, 4.2), t * Vector3(0, 0.9, -1.1), Vector3(0, rot, 0))
	_add_rect(lx, lz, 4.5, 4.5)


# ------------------------------------------------------------ placas
func _entrance_signs() -> void:
	var n := _node(-80.0, 8.2, PI / 2)
	P = []
	for s in [-1.0, 1.0]:
		_c(0.11, 0.13, 4.2, Vector3(s * 2.1, 2.0, 0), m_post, Vector3.ZERO, 8)
	_b(Vector3(4.8, 1.3, 0.08), Vector3(0, 3.35, 0), m_walls[2])
	_b(Vector3(4.9, 0.08, 0.12), Vector3(0, 4.03, 0), m_trim)
	_flush(n, 400.0)
	tb._sign(n, "ÁGUAS CLARAS", Vector3(0, 3.55, 0.06), 96)
	tb._sign(n, "Pop. 132", Vector3(0, 3.0, 0.06), 46)
	var back := tb._sign(n, "ÁGUAS CLARAS", Vector3(0, 3.55, -0.06), 96)
	back.rotation.y = PI


func _junction_sign() -> void:
	# placa no entroncamento com a estrada da mina
	var road: PackedVector2Array = terrain.roads[terrain.roads.size() - 1]
	var j := road[0] + (road[1] - road[0]).normalized() * 9.0
	var side := (road[1] - road[0]).normalized().orthogonal()
	var q := j + side * 7.0
	if terrain.road_weight(q.x, q.y) > 0.05:
		q = j - side * 7.0
	var y := terrain.get_height(q.x, q.y)
	var n := Node3D.new()
	n.position = Vector3(q.x, y, q.y)
	tb.add_child(n)
	P = []
	_c(0.08, 0.1, 3.0, Vector3(0, 1.4, 0), m_post, Vector3.ZERO, 7)
	var dirs := [[road[1] - road[0], "ÁGUAS CLARAS"], [Vector2(-1, 0.05), "PEDRA SECA"], [Vector2(0.45, 1.0), "MINA ESPERANÇA"]]
	var y_b := 2.6
	for e: Array in dirs:
		var dv: Vector2 = (e[0] as Vector2).normalized()
		var ang := atan2(-dv.y, dv.x)
		var t := Transform3D(Basis(Vector3.UP, ang), Vector3(0, y_b, 0))
		_bt(t, Vector3(1.9, 0.32, 0.05), Vector3(0.85, 0, 0), m_walls[2])
		_bt(t, Vector3(0.3, 0.32, 0.05), Vector3(1.9, 0, 0), m_walls[2], Vector3(0, 0, 0.0))
		var l := tb._sign(n, String(e[1]), Vector3.ZERO, 34)
		l.transform = t * Transform3D(Basis(), Vector3(0.9, 0, 0.035))
		var l2 := tb._sign(n, String(e[1]), Vector3.ZERO, 34)
		l2.transform = t * Transform3D(Basis(Vector3.UP, PI), Vector3(-0.9, 0, 0.035))
		y_b -= 0.42
	_flush(n, 300.0)


# ------------------------------------------------------------ vegetação
func _vegetation() -> void:
	var node := Node3D.new()
	node.name = "VegetacaoVale"
	tb.add_child(node)
	var body := StaticBody3D.new()
	node.add_child(body)
	var vc := Vector2(C.x, C.z)
	# árvores na cidade: entre as casas, nos fundos e nas pontas da rua
	var town_trees := [Vector2(-24.0, -16.0), Vector2(-4.5, -18.0), Vector2(11.0, -15.0), Vector2(-3.0, 17.0),
		Vector2(-47.0, 25.0), Vector2(-20.0, 30.0), Vector2(14.0, 28.0), Vector2(30.0, 24.0), Vector2(46.0, 18.0),
		Vector2(-62.0, -24.0), Vector2(-38.0, -30.0), Vector2(26.0, -32.0), Vector2(62.0, -6.0), Vector2(70.0, 16.0),
		Vector2(-84.0, -16.0), Vector2(-90.0, 14.0), Vector2(-30.0, -40.0), Vector2(5.0, -42.0), Vector2(40.0, 40.0)]
	var placed := 0
	for p: Vector2 in town_trees:
		var w := W(p.x, p.y)
		_tree(node, body, w, TreeGen.broadleaf(placed % 4, int(placed / 3.0) % 2), rng.randf_range(0.95, 1.35))
		placed += 1
	# vale: choupos e carvalhos no fundo, pinheiros nas encostas
	var tries := 0
	var broad := 0
	var pines := 0
	while tries < 2400 and (broad < 55 or pines < 70):
		tries += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(60.0, 330.0)
		var x := vc.x + cos(a) * r
		var z := vc.y + sin(a) * r
		if absf(x) > 780.0 or absf(z) > 790.0:
			continue
		var lush := terrain.lushness(x, z)
		if lush < 0.35 or rng.randf() > lush:
			continue
		var y := terrain.get_height(x, z)
		if y < Terrain.WATER_LEVEL + 0.6 or terrain.road_weight(x, z) > 0.03:
			continue
		var lp := to_local(Vector3(x, y, z))
		if not _free_spot(lp.x, lp.z, 4.0):
			continue
		var slope := 1.0 - terrain.get_normal(x, z).y
		var high := y - C.y
		if (high > 6.0 or z > C.z + 70.0) and slope < 0.5 and pines < 70:
			_tree(node, body, Vector3(x, y, z), TreeGen.pine(pines % 4), rng.randf_range(0.8, 1.25))
			pines += 1
		elif slope < 0.22 and broad < 55:
			_tree(node, body, Vector3(x, y, z), TreeGen.broadleaf(4 + broad % 4, 1 if broad % 3 == 0 else 0), rng.randf_range(0.85, 1.4))
			broad += 1
	_tall_grass(node)


func _tree(node: Node3D, body: StaticBody3D, p: Vector3, mesh: ArrayMesh, s: float) -> void:
	var mi := MF.add_mesh(node, mesh, p + Vector3(0, -0.15, 0), null, Vector3(0, rng.randf() * TAU, 0), Vector3.ONE * s)
	mi.visibility_range_end = 900.0
	MF.add_collision_cyl(body, 0.35 * s, 4.0, p + Vector3(0, 2.0, 0))


func _tall_grass(node: Node3D) -> void:
	grass_mat = ShaderMaterial.new()
	grass_mat.shader = load("res://shaders/grass.gdshader")
	grass_mat.set_shader_parameter("color_base", Color(0.42, 0.36, 0.16))
	grass_mat.set_shader_parameter("color_tip", Color(0.9, 0.78, 0.46))
	grass_mat.set_shader_parameter("wind_strength", 0.3)
	grass_mat.set_shader_parameter("blades", 28.0)
	MF.shader_mats.append(grass_mat)
	var green := grass_mat.duplicate() as ShaderMaterial
	green.set_shader_parameter("color_base", Color(0.22, 0.28, 0.1))
	green.set_shader_parameter("color_tip", Color(0.6, 0.62, 0.3))
	MF.shader_mats.append(green)
	var mesh := MF.grass_clump_mesh()
	var tile := 40.0
	var R := 170.0
	var vc := Vector2(C.x, C.z)
	var gz := int(ceil(R * 2.0 / tile))
	for tz in gz:
		for tx in gz:
			var ox := vc.x - R + tx * tile
			var oz := vc.y - R + tz * tile
			var xs: Array[Transform3D] = []
			var xg: Array[Transform3D] = []
			for i in 900:
				var x := ox + rng.randf() * tile
				var z := oz + rng.randf() * tile
				if Vector2(x, z).distance_to(vc) > R:
					continue
				var lush := terrain.lushness(x, z)
				if rng.randf() > lush * (0.55 + 0.45 * clampf(terrain.n_grass.get_noise_2d(x, z) * 1.5 + 0.6, 0.0, 1.0)):
					continue
				if terrain.road_weight(x, z) > 0.04:
					continue
				var y := terrain.get_height(x, z)
				if y < Terrain.WATER_LEVEL + 0.4 or 1.0 - terrain.get_normal(x, z).y > 0.4:
					continue
				var lp := to_local(Vector3(x, y, z))
				if not _free_spot(lp.x, lp.z, 0.3):
					continue
				var s := rng.randf_range(0.75, 1.2)
				var tr := Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(s, s * rng.randf_range(1.05, 1.6), s)), Vector3(x, y - 0.05, z))
				if terrain.n_grass.get_noise_2d(x * 2.0, z * 2.0) > 0.15:
					xg.append(tr)
				else:
					xs.append(tr)
			for pair: Array in [[xs, grass_mat], [xg, green]]:
				var arr: Array[Transform3D] = pair[0]
				if arr.is_empty():
					continue
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = mesh
				mm.instance_count = arr.size()
				for k in arr.size():
					mm.set_instance_transform(k, arr[k])
				var mi := MultiMeshInstance3D.new()
				mi.multimesh = mm
				mi.material_override = pair[1]
				mi.visibility_range_end = 110.0
				mi.visibility_range_end_margin = 15.0
				mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.add_child(mi)


# ============================================================ parelha parada
## Carroça com parelha atrelada, parada (os cavalos ficam no idle deles).
class ParkedWagon extends Node3D:
	var at := Vector3.ZERO
	var dir := Vector3.FORWARD
	var terrain: Terrain
	var covered := false
	var paint := Color(0.25, 0.38, 0.3)
	var model: WagonModel
	var _frames := 0

	func _ready() -> void:
		model = WagonModel.new()
		model.covered = covered
		model.paint = paint
		model.driver_look = {"coat_style": 2, "coat": Color(0.3, 0.27, 0.22), "hat_style": 0, "beard": true}
		var t := terrain
		model.ground = func(x: float, z: float) -> float: return t.get_height(x, z)
		add_child(model)
		var body := StaticBody3D.new()
		add_child(body)
		var f := Vector3(dir.x, 0, dir.z).normalized()
		var mid := at + f * 1.6
		MF.add_collision_box(body, Vector3(1.8, 1.8, 7.5), Vector3(mid.x, terrain.get_height(mid.x, mid.z) + 0.9, mid.z), Vector3(0, atan2(f.x, f.z), 0))

	var _lod_t := 0.0

	func _physics_process(dt: float) -> void:
		# longe da câmera: esconde e para a parelha e o cocheiro
		_lod_t -= dt
		if _lod_t > 0.0 or model == null:
			return
		_lod_t = 0.5
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		var far := cam.global_position.distance_to(at) > 220.0
		if far == model.visible:
			model.visible = not far
			model.process_mode = Node.PROCESS_MODE_DISABLED if far else Node.PROCESS_MODE_INHERIT

	func _process(_dt: float) -> void:
		if model == null or model.horses.is_empty() or model.horses[0].body == null:
			return
		var f := Vector3(dir.x, 0, dir.z).normalized()
		var rear := at
		rear.y = terrain.get_height(rear.x, rear.z)
		var front := rear + f * WagonModel.WB
		front.y = terrain.get_height(front.x, front.z)
		var team := rear + f * (WagonModel.WB + 2.6)
		team.y = terrain.get_height(team.x, team.z)
		model.pose(rear, front, team, f, 0.0, 0.0)
		_frames += 1
		if _frames > 3:
			set_process(false)
