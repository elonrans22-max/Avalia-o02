class_name TownBuilder
extends Node3D
## Constrói a cidade de Pedra Seca e os demais locais do mapa
## (estação, ferrovia, rancho, acampamento, mina, cemitério, mirante e o
## vilarejo de Poço Fundo, em village.gd, e a cidade de Águas Claras, em valley_town.gd).

var terrain: Terrain
var H := 0.0                    # altura da cidade
var points := {}                # pontos de interesse para NPCs e missões
var crop_waypoints: Array[Vector3] = []
var civ_waypoints: Array[Vector3] = []
var village_waypoints: Array[Vector3] = []
var valley_waypoints: Array[Vector3] = []
var camp_spawns: Array[Vector3] = []
var static_bodies: Array = []
var rng := RandomNumberGenerator.new()

# materiais
var m_weathered: ShaderMaterial
var m_dark: ShaderMaterial
var m_roof: ShaderMaterial
var m_floor: ShaderMaterial
var m_trim: StandardMaterial3D
var m_iron: StandardMaterial3D
var m_stone: Material
var m_grave: StandardMaterial3D
var m_canvas: StandardMaterial3D
var m_rope: StandardMaterial3D
var font: SystemFont


func build(t: Terrain) -> void:
	terrain = t
	H = t.town_height
	rng.seed = 2024
	m_weathered = MF.wood_mat(Color(0.42, 0.33, 0.25), Color(0.58, 0.50, 0.42))
	m_dark = MF.wood_mat(Color(0.26, 0.18, 0.12), Color(0.36, 0.26, 0.18))
	m_roof = MF.wood_mat(Color(0.25, 0.2, 0.17), Color(0.33, 0.27, 0.22), 0, 0.0, Color.BLACK, 0.14)
	m_floor = MF.wood_mat(Color(0.38, 0.29, 0.2), Color(0.5, 0.4, 0.3), 2, 0.0, Color.BLACK, 0.18)
	m_trim = MF.mat(Color(0.86, 0.8, 0.68), 0.8)
	m_iron = MF.metal_mat()
	# alvenaria de arenito (foto do ambientCG); lápides seguem lisas
	m_stone = MF.masonry_mat(Color(0.92, 0.88, 0.84))
	m_grave = MF.mat(Color(0.5, 0.45, 0.4), 0.95)
	m_canvas = MF.cloth_mat(Color(0.82, 0.76, 0.62))
	m_rope = MF.mat(Color(0.6, 0.5, 0.35), 0.95)
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Rockwell", "Georgia", "DejaVu Serif", "Liberation Serif", "Times New Roman", "serif"])
	font.font_weight = 800

	_build_town()
	_build_station_and_rail()
	_build_ranch()
	_build_camp()
	_build_mine()
	_build_cemetery()
	_build_lookout()
	var vil := Village.build(self)
	village_waypoints = vil.waypoints
	var vt := ValleyTown.build(self)
	valley_waypoints = vt.waypoints


# ============================================================ utilidades
func _node(pos: Vector3, rot_y := 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = rot_y
	add_child(n)
	return n


func _body(parent: Node3D) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	parent.add_child(b)
	return b


func _sign(parent: Node3D, text: String, pos: Vector3, size := 96, color := Color(0.95, 0.9, 0.75), outline := Color(0.15, 0.08, 0.04)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = size
	l.pixel_size = 0.0085
	l.outline_size = 14
	l.modulate = color
	l.outline_modulate = outline
	l.position = pos
	l.double_sided = false
	l.shaded = true
	parent.add_child(l)
	return l


func _paint(c: Color, amount := 0.85) -> ShaderMaterial:
	return MF.wood_mat(Color(0.42, 0.33, 0.25), Color(0.55, 0.47, 0.38), 0, amount, c)


func _lamp(parent: Node3D, pos: Vector3, energy := 2.5, rng_range := 14.0, shadow := false) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color(1.0, 0.62, 0.3)
	l.omni_range = rng_range
	l.omni_attenuation = 1.6
	l.shadow_enabled = shadow
	l.set_meta("base_energy", energy)
	l.add_to_group("night_lights")
	parent.add_child(l)
	MF.add_box(parent, Vector3(0.18, 0.26, 0.18), pos, MF.get_lamp_mat())


# ============================================================ prédios
## Prédio de fachada falsa. Frente voltada para +Z local, com a porta em z=0.
func building(pos: Vector3, facing: float, w: float, d: float, h: float, ff: float, sign_text: String, wall: Material, opts := {}) -> Node3D:
	var root := _node(pos, facing)
	var body := _body(root)
	var floor_y := 0.4
	var interior: String = opts.get("interior", "")
	var hollow: bool = opts.get("hollow", false) or interior != ""
	var swing: bool = opts.get("hollow", false)
	var door: Door = null
	var porch: bool = opts.get("porch", true)
	var stories: int = opts.get("stories", 1)
	var door_x: float = opts.get("door_x", 0.0)

	# fundação
	MF.add_box(root, Vector3(w + 0.2, floor_y, d + 0.2), Vector3(0, floor_y * 0.5, -d * 0.5), m_stone)
	# paredes
	if hollow:
		var t := 0.25
		MF.add_box(root, Vector3(w, h, t), Vector3(0, floor_y + h * 0.5, -d + t * 0.5), wall)
		MF.add_box(root, Vector3(t, h, d), Vector3(-w * 0.5 + t * 0.5, floor_y + h * 0.5, -d * 0.5), wall)
		MF.add_box(root, Vector3(t, h, d), Vector3(w * 0.5 - t * 0.5, floor_y + h * 0.5, -d * 0.5), wall)
		var gap := 2.4 if swing else 1.4
		var dh := 3.0 if swing else 2.45
		var gx := 0.0 if swing else door_x
		var lw := (w * 0.5 + gx) - gap * 0.5
		var rw := (w * 0.5 - gx) - gap * 0.5
		MF.add_box(root, Vector3(lw, h, t), Vector3(-w * 0.5 + lw * 0.5, floor_y + h * 0.5, -t * 0.5), wall)
		MF.add_box(root, Vector3(rw, h, t), Vector3(w * 0.5 - rw * 0.5, floor_y + h * 0.5, -t * 0.5), wall)
		MF.add_box(root, Vector3(gap, h - dh, t), Vector3(gx, floor_y + dh + (h - dh) * 0.5, -t * 0.5), wall)
		MF.add_collision_box(body, Vector3(w, h, t), Vector3(0, floor_y + h * 0.5, -d + t * 0.5))
		MF.add_collision_box(body, Vector3(t, h, d), Vector3(-w * 0.5 + t * 0.5, floor_y + h * 0.5, -d * 0.5))
		MF.add_collision_box(body, Vector3(t, h, d), Vector3(w * 0.5 - t * 0.5, floor_y + h * 0.5, -d * 0.5))
		MF.add_collision_box(body, Vector3(lw, h, t), Vector3(-w * 0.5 + lw * 0.5, floor_y + h * 0.5, -t * 0.5))
		MF.add_collision_box(body, Vector3(rw, h, t), Vector3(w * 0.5 - rw * 0.5, floor_y + h * 0.5, -t * 0.5))
		MF.add_collision_box(body, Vector3(gap, h - dh, t), Vector3(gx, floor_y + dh + (h - dh) * 0.5, -t * 0.5))
		# piso e teto internos
		MF.add_box(root, Vector3(w - 0.4, 0.06, d - 0.4), Vector3(0, floor_y + 0.03, -d * 0.5), m_floor)
		MF.add_box(root, Vector3(w, 0.2, d), Vector3(0, floor_y + h, -d * 0.5), m_dark)
		MF.add_collision_box(body, Vector3(w, floor_y, d), Vector3(0, floor_y * 0.5, -d * 0.5))
		# portas: vaivém no saloon, porta de verdade nos outros
		if swing:
			door = Door.make(root, Vector3(0, floor_y, 0.04), gap, 2.0, m_dark, m_trim, {"swing": true})
		else:
			door = Door.make(root, Vector3(gx - 0.65, floor_y, -0.12), 1.3, 2.4, m_dark, m_trim)
	else:
		MF.add_box(root, Vector3(w, h, d), Vector3(0, floor_y + h * 0.5, -d * 0.5), wall)
		MF.add_collision_box(body, Vector3(w, h + floor_y, d), Vector3(0, (h + floor_y) * 0.5, -d * 0.5))
		# porta
		MF.add_box(root, Vector3(1.3, 2.4, 0.1), Vector3(door_x, floor_y + 1.2, 0.03), m_dark)
		MF.add_sphere(root, 0.05, Vector3(door_x + 0.45, floor_y + 1.15, 0.12), m_iron)
	# moldura da porta
	MF.add_box(root, Vector3(1.7, 0.15, 0.14), Vector3(door_x, floor_y + 2.5, 0.06), m_trim)
	for s in [-1, 1]:
		MF.add_box(root, Vector3(0.14, 2.5, 0.14), Vector3(door_x + s * 0.8, floor_y + 1.25, 0.06), m_trim)

	# janelas
	var win_xs: Array = []
	var wn := int((w - 3.0) / 3.0)
	for i in wn:
		var x := -w * 0.5 + 1.8 + i * ((w - 3.6) / maxf(wn - 1, 1))
		if absf(x - door_x) > 1.6:
			win_xs.append(x)
	if win_xs.is_empty():
		win_xs = [-w * 0.3, w * 0.3]
	for s in stories:
		var wy := floor_y + 1.6 + s * 3.3
		for x in win_xs:
			_window(root, Vector3(x, wy, 0.0), opts.get("bars", false) and s == 0)
			if hollow:
				MF.add_box(root, Vector3(1.0, 1.5, 0.02), Vector3(x, wy, -0.26), MF.get_window_in_mat())
				MF.add_box(root, Vector3(1.25, 0.08, 0.18), Vector3(x, wy - 0.78, -0.33), m_trim)
		if s == 1:
			_window(root, Vector3(door_x, wy, 0.0))
			if hollow:
				MF.add_box(root, Vector3(1.0, 1.5, 0.02), Vector3(door_x, wy, -0.26), MF.get_window_in_mat())

	# telhado em duas águas (cumeeira de frente para trás)
	var rise := w * 0.22
	var half := w * 0.5 + 0.35
	var ang := atan2(rise, w * 0.5)
	var slope_len := half / cos(ang)
	for s in [-1, 1]:
		MF.add_box(root, Vector3(slope_len, 0.14, d + 0.6), Vector3(s * half * 0.5, floor_y + h + rise * 0.5, -d * 0.5), m_roof, Vector3(0, 0, -s * ang))
	# empena traseira
	var gable := MF.add_mesh(root, _prism_mesh(w, rise, 0.2), Vector3(0, floor_y + h, -d + 0.1), wall)
	gable.name = "gable"

	# fachada falsa
	var ff_h := ff + rise
	MF.add_box(root, Vector3(w + 0.3, ff_h, 0.22), Vector3(0, floor_y + h + ff_h * 0.5, 0.0), wall)
	MF.add_collision_box(body, Vector3(w + 0.3, ff_h, 0.22), Vector3(0, floor_y + h + ff_h * 0.5, 0.0))
	MF.add_box(root, Vector3(w + 0.7, 0.28, 0.5), Vector3(0, floor_y + h + ff_h, 0.1), m_trim)
	MF.add_box(root, Vector3(w + 0.5, 0.12, 0.35), Vector3(0, floor_y + h + ff_h - 0.3, 0.08), m_dark)
	for s in [-1, 1]:
		MF.add_box(root, Vector3(0.25, ff_h + h, 0.3), Vector3(s * (w * 0.5 + 0.05), floor_y + (h + ff_h) * 0.5, 0.05), m_trim)
	# placa
	if sign_text != "":
		var sy := floor_y + h + ff_h * 0.5
		if stories > 1:
			sy = floor_y + h + ff_h * 0.55
		var sw := minf(w * 0.85, 1.0 + sign_text.length() * 0.62)
		MF.add_box(root, Vector3(sw, 1.15, 0.08), Vector3(0, sy, 0.15), opts.get("sign_mat", m_dark))
		_sign(root, sign_text, Vector3(0, sy, 0.21), opts.get("sign_size", 110))

	# varanda / calçada de tábuas
	if porch:
		var pd := 3.2
		var ph := 3.0 + (3.3 if stories > 1 else 0.0) * 0.0
		MF.add_box(root, Vector3(w + 0.2, 0.14, pd), Vector3(0, floor_y - 0.07, pd * 0.5), m_floor)
		MF.add_box(root, Vector3(w + 0.2, floor_y - 0.14, 0.12), Vector3(0, (floor_y - 0.14) * 0.5, pd - 0.06), m_dark)
		MF.add_collision_box(body, Vector3(w + 0.2, floor_y, pd), Vector3(0, floor_y * 0.5, pd * 0.5))
		# rampa invisível para subir na calçada
		var ramp := CollisionShape3D.new()
		var rs := BoxShape3D.new()
		rs.size = Vector3(w + 0.2, 0.1, 1.4)
		ramp.shape = rs
		ramp.position = Vector3(0, floor_y * 0.5 - 0.05, pd + 0.6)
		ramp.rotation.x = atan2(floor_y, 1.3)
		body.add_child(ramp)
		var posts := maxi(2, int(w / 3.5) + 1)
		for i in posts:
			var px := -w * 0.5 + 0.15 + i * (w - 0.3) / (posts - 1)
			MF.add_box(root, Vector3(0.16, ph, 0.16), Vector3(px, floor_y + ph * 0.5, pd - 0.15), m_weathered)
			MF.add_collision_box(body, Vector3(0.16, ph, 0.16), Vector3(px, floor_y + ph * 0.5, pd - 0.15))
		MF.add_box(root, Vector3(w + 0.4, 0.1, pd + 0.4), Vector3(0, floor_y + ph + 0.15, pd * 0.5), m_roof, Vector3(0.1, 0, 0))
		MF.add_box(root, Vector3(w + 0.2, 0.2, 0.12), Vector3(0, floor_y + ph, pd - 0.15), m_weathered)
		if stories > 1:
			# sacada com grade no segundo andar
			var by := floor_y + ph + 0.25
			for i in int(w / 0.5):
				MF.add_box(root, Vector3(0.05, 0.9, 0.05), Vector3(-w * 0.5 + 0.25 + i * 0.5, by + 0.45, pd), m_trim)
			MF.add_box(root, Vector3(w + 0.2, 0.08, 0.1), Vector3(0, by + 0.92, pd), m_trim)
		# poste de amarrar cavalos
		var hx := door_x + (w * 0.3 if door_x <= 0.0 else -w * 0.3)
		_hitching_post(root, Vector3(hx, 0, pd + 1.6))
		if rng.randf() < 0.6:
			_barrel(root, Vector3(w * 0.5 - 0.6, floor_y, pd - 0.8))
		if rng.randf() < 0.4:
			_crate(root, Vector3(-w * 0.5 + 0.8, floor_y, pd - 0.9), 0.8)
		_lamp(root, Vector3(door_x + 1.3, floor_y + 2.6, 0.4), 1.6, 10.0)
	else:
		_lamp(root, Vector3(door_x + 1.3, floor_y + 2.6, 0.3), 1.2, 8.0)
	static_bodies.append(body)
	if interior != "":
		var st := stories if interior in ["hotel", "boarding"] else 1
		var pl := Interiors.furnish(self, root, body, interior, w, d, h, st, door_x, sign_text)
		pl.door = door
		door.place_name = interior
		var pl_ref := pl
		door.locked_fn = func() -> bool: return not pl_ref.is_open(Game.time_of_day)
		door.closed_text = "Fechado (abre às %dh)" % int(pl.open_from)
	return root


func _prism_mesh(w: float, rise: float, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-w * 0.5, 0, 0)
	var b := Vector3(w * 0.5, 0, 0)
	var c := Vector3(0, rise, 0)
	var dz := Vector3(0, 0, -depth)
	for tri in [[a, c, b], [a + dz, b + dz, c + dz], [a, a + dz, c + dz], [a, c + dz, c], [b, c, c + dz], [b, c + dz, b + dz]]:
		for v in tri:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _window(root: Node3D, p: Vector3, bars := false) -> void:
	MF.add_box(root, Vector3(1.0, 1.5, 0.06), p + Vector3(0, 0, 0.02), MF.get_window_mat())
	MF.add_box(root, Vector3(1.2, 0.12, 0.12), p + Vector3(0, 0.8, 0.05), m_trim)
	MF.add_box(root, Vector3(1.3, 0.1, 0.22), p + Vector3(0, -0.8, 0.08), m_trim)
	for s in [-1, 1]:
		MF.add_box(root, Vector3(0.1, 1.6, 0.1), p + Vector3(s * 0.55, 0, 0.05), m_trim)
	MF.add_box(root, Vector3(0.05, 1.5, 0.07), p + Vector3(0, 0, 0.05), m_trim)
	MF.add_box(root, Vector3(1.0, 0.05, 0.07), p + Vector3(0, 0.1, 0.05), m_trim)
	if bars:
		for i in 5:
			MF.add_cyl(root, 0.025, 0.025, 1.5, p + Vector3(-0.4 + i * 0.2, 0, 0.12), m_iron)


# ============================================================ objetos de cena
func _barrel(parent: Node3D, p: Vector3) -> void:
	MF.add_cyl(parent, 0.33, 0.33, 0.9, p + Vector3(0, 0.45, 0), MF.wood_mat(Color(0.4, 0.27, 0.16), Color(0.48, 0.33, 0.2), 1, 0.0, Color.BLACK, 0.12), Vector3.ZERO, 14)
	for y in [0.15, 0.75]:
		MF.add_cyl(parent, 0.35, 0.35, 0.05, p + Vector3(0, y, 0), m_iron, Vector3.ZERO, 14)


func _crate(parent: Node3D, p: Vector3, s := 0.9) -> void:
	MF.add_box(parent, Vector3(s, s, s), p + Vector3(0, s * 0.5, 0), MF.wood_mat(Color(0.55, 0.42, 0.28), Color(0.62, 0.5, 0.35), 0, 0.0, Color.BLACK, 0.15), Vector3(0, rng.randf() * 0.5, 0))


## Palanques da rua principal (posição no mundo), para os moradores que
## chegam a cavalo amarrarem o animal.
var hitch_spots: Array[Vector3] = []


func _hitching_post(parent: Node3D, p: Vector3) -> void:
	var gp := position + parent.transform * p
	if absf(gp.z) < 14.0 and gp.x > -120.0 and gp.x < 80.0:
		hitch_spots.append(gp)
	for s in [-1, 1]:
		MF.add_box(parent, Vector3(0.14, 1.1, 0.14), p + Vector3(s * 1.2, 0.55, 0), m_weathered)
	MF.add_box(parent, Vector3(2.7, 0.12, 0.12), p + Vector3(0, 1.05, 0), m_weathered)


func _trough(parent: Node3D, p: Vector3, rot := 0.0) -> void:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = rot
	parent.add_child(n)
	MF.add_box(n, Vector3(2.2, 0.6, 0.8), Vector3(0, 0.3, 0), m_weathered)
	var water := MF.mat(Color(0.18, 0.24, 0.22), 0.05)
	MF.add_box(n, Vector3(2.0, 0.05, 0.6), Vector3(0, 0.55, 0), water)


func _wagon(parent: Node3D, p: Vector3, rot := 0.0, covered := true) -> void:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = rot
	parent.add_child(n)
	var b := _body(n)
	MF.add_box(n, Vector3(1.6, 0.5, 3.6), Vector3(0, 1.0, 0), m_weathered)
	MF.add_collision_box(b, Vector3(1.7, 1.6, 3.8), Vector3(0, 0.9, 0))
	var wheel := MF.wood_mat(Color(0.3, 0.2, 0.12), Color(0.36, 0.25, 0.15), 1)
	for sx in [-0.9, 0.9]:
		for sz in [-1.2, 1.2]:
			var r := 0.6 if sz > 0 else 0.5
			MF.add_cyl(n, r, r, 0.1, Vector3(sx, r, sz), wheel, Vector3(0, 0, PI / 2), 16)
			MF.add_cyl(n, r * 0.18, r * 0.18, 0.16, Vector3(sx, r, sz), m_iron, Vector3(0, 0, PI / 2), 8)
	if covered:
		for i in 4:
			var z := -1.4 + i * 0.93
			MF.add_cyl(n, 0.02, 0.02, 0.1, Vector3(0, 1.3, z), m_rope)
		var cover := MF.add_cyl(n, 0.95, 0.95, 3.3, Vector3(0, 1.3, 0), m_canvas, Vector3(PI / 2, 0, 0), 16)
		cover.scale = Vector3(1, 1, 1.2)
	MF.add_box(n, Vector3(0.1, 0.1, 2.4), Vector3(0, 0.6, 2.9), m_weathered, Vector3(-0.15, 0, 0))


func _fence_line(parent: Node3D, a: Vector3, b: Vector3, height := 1.3) -> void:
	var dir := b - a
	var L := dir.length()
	var n := maxi(1, int(L / 2.6))
	var b_body := _body(parent)
	for i in n + 1:
		var p := a + dir * (float(i) / n)
		p.y = _ground(p.x, p.z)
		MF.add_box(parent, Vector3(0.14, height, 0.14), p + Vector3(0, height * 0.5, 0), m_weathered)
	var ang := atan2(dir.x, dir.z)
	for i in n:
		var p0 := a + dir * (float(i) / n)
		var p1 := a + dir * (float(i + 1) / n)
		p0.y = _ground(p0.x, p0.z)
		p1.y = _ground(p1.x, p1.z)
		var mid := (p0 + p1) * 0.5
		var seg := p1 - p0
		var pitch := -atan2(seg.y, Vector2(seg.x, seg.z).length())
		for hy in [0.5, 1.05]:
			MF.add_box(parent, Vector3(0.06, 0.12, seg.length() + 0.1), mid + Vector3(0, hy * height / 1.3, 0), m_weathered, Vector3(pitch, ang, 0))
		MF.add_collision_box(b_body, Vector3(0.15, height, seg.length()), mid + Vector3(0, height * 0.5, 0), Vector3(pitch, ang, 0))


func _ground(x: float, z: float) -> float:
	return terrain.get_height(x, z)


func _street_lamp(p: Vector3) -> void:
	var n := _node(p)
	MF.add_box(n, Vector3(0.16, 3.4, 0.16), Vector3(0, 1.7, 0), m_dark)
	MF.add_box(n, Vector3(0.8, 0.1, 0.1), Vector3(0.3, 3.3, 0), m_dark)
	MF.add_box(n, Vector3(0.3, 0.4, 0.3), Vector3(0.6, 3.0, 0), MF.get_lamp_mat())
	MF.add_cyl(n, 0.0, 0.25, 0.2, Vector3(0.6, 3.3, 0), m_iron, Vector3.ZERO, 6)
	var l := OmniLight3D.new()
	l.position = Vector3(0.6, 2.9, 0)
	l.light_color = Color(1.0, 0.6, 0.28)
	l.omni_range = 16.0
	l.omni_attenuation = 1.4
	l.set_meta("base_energy", 3.0)
	l.shadow_enabled = Game.quality >= 2
	l.add_to_group("night_lights")
	n.add_child(l)
	var b := _body(n)
	MF.add_collision_box(b, Vector3(0.2, 3.4, 0.2), Vector3(0, 1.7, 0))


func _decor_horse(p: Vector3, rot: float, coat: Color) -> void:
	var hm := HorseModel.new()
	hm.coat = coat
	# pelagem real sorteada pela posição (não mexe no sorteio da cidade)
	hm.set_coat(HorseModel.coat_from_seed(hash(p.snapped(Vector3.ONE * 0.1))))
	hm.saddle = rng.randf() < 0.65
	hm.position = p
	hm.rotation.y = rot
	add_child(hm)
	hm.idle_variation = rng.randf()


# ============================================================ cidade
func _build_town() -> void:
	var y := H
	var cream := Color(0.85, 0.79, 0.64)
	# lado norte (frente para +Z)
	var north := [
		[-96.0, 12.0, 14.0, 4.2, 2.4, "BANCO", _paint(Color(0.55, 0.22, 0.16), 0.95), {"stories": 1, "bars": true, "interior": "bank"}],
		[-76.0, 13.0, 16.0, 6.6, 1.8, "HOTEL ESTRELA", _paint(Color(0.52, 0.6, 0.6)), {"stories": 2, "interior": "hotel"}],
		[-52.0, 17.0, 20.0, 7.0, 2.2, "SALOON  O ESCORPIÃO", _paint(Color(0.82, 0.68, 0.42), 0.7), {"hollow": true, "stories": 2, "sign_size": 120, "interior": "saloon"}],
		[-30.0, 9.0, 11.0, 3.8, 2.0, "BARBEIRO", _paint(cream), {"interior": "barber"}],
		[-12.0, 11.0, 12.0, 4.0, 2.2, "XERIFE", m_weathered, {"bars": true, "door_x": -1.5, "interior": "sheriff"}],
		[8.0, 14.0, 14.0, 4.4, 2.6, "ARMAZÉM GERAL", _paint(Color(0.45, 0.55, 0.42)), {"interior": "general"}],
		[30.0, 10.0, 12.0, 4.0, 1.8, "ARMAS & MUNIÇÃO", m_dark, {"interior": "guns"}],
		[50.0, 12.0, 13.0, 4.0, 2.0, "FERREIRO", m_weathered, {"interior": "smithy"}],
	]
	var south := [
		[-92.0, 12.0, 12.0, 4.0, 2.0, "CORREIO & TELÉGRAFO", _paint(cream), {"sign_size": 90, "interior": "post"}],
		[-68.0, 11.0, 12.0, 4.0, 2.0, "DR. AMARAL — MÉDICO", _paint(Color(0.92, 0.9, 0.86), 0.9), {"sign_size": 90, "interior": "doctor"}],
		[-46.0, 12.0, 12.0, 4.0, 2.2, "FUNERÁRIA", m_dark, {"interior": "undertaker"}],
		[-24.0, 12.0, 13.0, 6.6, 1.6, "PENSÃO DONA ROSA", _paint(Color(0.7, 0.45, 0.4)), {"stories": 2, "sign_size": 95, "interior": "boarding"}],
		[0.0, 10.0, 12.0, 4.0, 2.0, "ALFAIATE", _paint(Color(0.62, 0.59, 0.63), 0.8), {"interior": "tailor"}],
		[20.0, 12.0, 12.0, 4.2, 2.2, "O ECO DO DESERTO", _paint(cream, 0.9), {"sign_size": 90, "interior": "newspaper"}],
		[42.0, 12.0, 14.0, 4.0, 1.8, "MERCEARIA", _paint(Color(0.75, 0.6, 0.3)), {"interior": "grocery"}],
	]
	for b in north:
		var node := building(Vector3(b[0], y, -13.0), 0.0, b[1], b[2], b[3], b[4], b[5], b[6], b[7])
		node.name = b[5]
	for b in south:
		var node2 := building(Vector3(b[0], y, 13.0), PI, b[1], b[2], b[3], b[4], b[5], b[6], b[7])
		node2.name = b[5]

	# pontos de interação (do lado de fora, na calçada)
	points["sheriff"] = Vector3(-13.5, y + 0.4, -11.0)
	points["store"] = Vector3(8.0, y + 0.4, -11.0)
	points["gunsmith"] = Vector3(30.0, y + 0.4, -11.0)
	points["doctor"] = Vector3(-68.0, y + 0.4, 11.0)
	points["saloon_bar"] = Vector3(-52.0, y + 0.4, -27.0)
	points["saloon_inside"] = Vector3(-52.0, y + 0.4, -20.0)
	points["duel"] = Vector3(70.0, y, 0.0)
	points["spawn"] = Vector3(78.0, y, 6.0)
	points["horse_spawn"] = Vector3(82.0, y, 2.0)
	points["respawn"] = Vector3(-68.0, y, 7.0)
	points["poster_board"] = Vector3(-4.0, y, -9.0)

	_saloon_interior(Vector3(-52.0, y, -13.0))
	_blacksmith_yard(Vector3(50.0, y, -13.0))
	_stable(Vector3(84.0, y, -20.0))
	_church(Vector3(118.0, y, 0.0))
	_water_tower(Vector3(96.0, y, 26.0))
	_windmill(Vector3(-118.0, y, -32.0))
	_entrance_windmills()
	_gallows(Vector3(-18.0, y, 30.0))
	_poster_board(points["poster_board"])
	_town_sign(Vector3(-140.0, terrain.get_height(-140, 14), 14.0), Vector3(150.0, terrain.get_height(150, -18), -18.0))

	# casas pequenas atrás das ruas
	var houses := [Vector3(-80, 0, -48), Vector3(-30, 0, -50), Vector3(20, 0, -46), Vector3(-60, 0, 46),
		Vector3(-10, 0, 48), Vector3(40, 0, 44), Vector3(70, 0, 40), Vector3(-110, 0, 40)]
	for i in houses.size():
		var hp: Vector3 = houses[i]
		hp.y = terrain.get_height(hp.x, hp.z)
		var _r := rng.randf() * TAU
		_house(hp, (0.0 if hp.z < 0.0 else PI) + rng.randf_range(-0.25, 0.25), i)

	# postes de luz, cochos, cavalos amarrados e carroças
	for x in range(-100, 61, 20):
		_street_lamp(Vector3(x, y, -9.2 + 0.0))
		_street_lamp(Vector3(x + 10, y, 9.2))
	_trough(self, Vector3(-40, y, -8.5))
	_trough(self, Vector3(14, y, 8.3))
	_trough(self, Vector3(62, y, -8.0))
	var coats := [Color(0.35, 0.2, 0.1), Color(0.12, 0.1, 0.09), Color(0.6, 0.5, 0.38), Color(0.8, 0.78, 0.72), Color(0.45, 0.28, 0.15)]
	var tied := [Vector3(-58, y, -7.5), Vector3(-46, y, -7.5), Vector3(4, y, -7.6), Vector3(-66, y, 7.6), Vector3(26, y, 7.6)]
	for i in tied.size():
		_decor_horse(tied[i], PI * 0.5 + (PI if tied[i].z > 0 else 0.0), coats[i % coats.size()])
	_wagon(self, Vector3(-30, y, 6.5), 1.45)
	_wagon(self, Vector3(66, y, 12), 0.2, false)
	_wagon(self, Vector3(-104, y, -6), -1.3)
	for i in 14:
		var bp := Vector3(rng.randf_range(-100, 60), y, (1 if rng.randf() < 0.5 else -1) * rng.randf_range(16.5, 18.0))
		if rng.randf() < 0.5:
			_barrel(self, bp)
		else:
			_crate(self, bp, rng.randf_range(0.6, 1.0))
	# feno
	for i in 6:
		var hp2 := Vector3(78 + rng.randf_range(-5, 5), y, -4 + rng.randf_range(-3, 3) - 30)
		MF.add_box(self, Vector3(1.2, 0.6, 0.8), hp2 + Vector3(0, 0.3, 0), MF.mat(Color(0.8, 0.68, 0.35), 1.0), Vector3(0, rng.randf() * PI, 0))

	# caminhos para NPCs (calçadas e rua)
	for x in range(-100, 61, 8):
		civ_waypoints.append(Vector3(x, y + 0.4, -10.8))
		civ_waypoints.append(Vector3(x + 4, y + 0.4, 10.8))
		if x % 24 == 0:
			civ_waypoints.append(Vector3(x, y, rng.randf_range(-4, 4)))
	# praça com coreto no fim da rua (moradores passeiam e sentam nos bancos)
	_plaza(Vector3(83.0, y, 19.0))
	for a in 6:
		civ_waypoints.append(Vector3(83.0, y, 19.0) + Vector3(cos(a * TAU / 6.0), 0, sin(a * TAU / 6.0)) * 6.5)


## Praça central: calçamento de pedra, coreto octogonal, bancos, canteiros,
## postes de luz e um bebedouro. Registrada como lugar com bancos para os
## moradores sentarem e conversarem.
func _plaza(c: Vector3) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1888
	var n := _node(c)
	n.name = "Praca"
	var b := _body(n)
	var P: Array = []
	# calçamento e alvenaria em blocos de arenito (ambientCG, CC0)
	var stone := MF.masonry_mat(Color(1.0, 0.97, 0.92), 2.0, 0.45)
	var stone2 := MF.masonry_mat(Color(0.84, 0.8, 0.76), 2.4)
	var white := MF.mat(Color(0.9, 0.88, 0.82), 0.7)
	var green := MF.mat(Color(0.25, 0.4, 0.2), 0.9)
	var soil := MF.mat(Color(0.32, 0.22, 0.14), 1.0)
	var flower := [MF.mat(Color(0.85, 0.2, 0.2), 0.8), MF.mat(Color(0.95, 0.8, 0.2), 0.8), MF.mat(Color(0.7, 0.35, 0.75), 0.8)]
	# calçamento: anéis de pedra
	P.append([MF.cyl_mesh(9.0, 9.2, 0.12, 40), MF.xf(Vector3(0, 0.06, 0)), stone])
	P.append([MF.cyl_mesh(7.2, 7.2, 0.125, 40), MF.xf(Vector3(0, 0.062, 0)), stone2])
	P.append([MF.cyl_mesh(5.6, 5.6, 0.13, 40), MF.xf(Vector3(0, 0.064, 0)), stone])
	# coreto: base de alvenaria com degraus, 8 colunas, guarda-corpo e telhado
	var R := 3.6
	P.append([MF.cyl_mesh(R + 0.2, R + 0.35, 0.75, 8), MF.xf(Vector3(0, 0.375, 0), Vector3(0, PI / 8, 0)), MF.masonry_mat(Color(1.05, 1.0, 0.95), 2.0)])
	P.append([MF.cyl_mesh(R + 0.1, R + 0.1, 0.08, 8), MF.xf(Vector3(0, 0.79, 0), Vector3(0, PI / 8, 0)), m_dark])
	MF.add_collision_cyl(b, R + 0.3, 0.8, Vector3(0, 0.4, 0))
	for i in 3:
		P.append([MF.box_mesh(Vector3(1.6, 0.25, 0.4)), MF.xf(Vector3(0, 0.125 + i * 0.25, -(R + 0.95 - i * 0.4))), stone2])
	# rampa invisível dos degraus (para subir andando)
	var rs := CollisionShape3D.new()
	var rb := BoxShape3D.new()
	rb.size = Vector3(1.6, 0.1, 1.6)
	rs.shape = rb
	rs.position = Vector3(0, 0.38, -(R + 0.6))
	rs.rotation.x = -0.45
	b.add_child(rs)
	for i in 8:
		var a := i * TAU / 8.0 + PI / 8.0
		var pp := Vector3(cos(a), 0, sin(a)) * R
		P.append([MF.cyl_mesh(0.09, 0.11, 2.8, 8), MF.xf(pp + Vector3(0, 0.8 + 1.4, 0)), white])
		MF.add_collision_cyl(b, 0.12, 2.8, pp + Vector3(0, 2.2, 0))
		# guarda-corpo (menos no vão da escada, que fica em -Z, virado para a rua)
		var a2 := a + TAU / 8.0
		var mid := (pp + Vector3(cos(a2), 0, sin(a2)) * R) * 0.5
		if absf(wrapf(a + PI / 8.0 + PI / 2.0, -PI, PI)) < 0.1:
			continue
		var seg := 2.0 * R * sin(PI / 8.0)
		var yaw := -(a + PI / 8.0) + PI / 2.0
		P.append([MF.box_mesh(Vector3(seg, 0.07, 0.08)), MF.xf(mid + Vector3(0, 1.75, 0), Vector3(0, yaw, 0)), white])
		P.append([MF.box_mesh(Vector3(seg, 0.05, 0.06)), MF.xf(mid + Vector3(0, 0.95, 0), Vector3(0, yaw, 0)), white])
		for k in 7:
			var t := (k + 0.5) / 7.0 - 0.5
			P.append([MF.box_mesh(Vector3(0.035, 0.8, 0.035)), MF.xf(mid + Basis(Vector3.UP, yaw) * Vector3(t * seg, 1.35, 0)), white])
		MF.add_collision_box(b, Vector3(seg, 1.0, 0.1), mid + Vector3(0, 1.3, 0))
		b.get_child(b.get_child_count() - 1).rotation.y = yaw
		# lambrequim (renda de madeira) sob o beiral
		P.append([MF.box_mesh(Vector3(seg, 0.2, 0.04)), MF.xf(mid + Vector3(0, 3.42, 0), Vector3(0, yaw, 0)), white])
	P.append([MF.box_mesh(Vector3(2.0 * R * sin(PI / 8.0), 0.2, 0.04)), MF.xf(Vector3(0, 3.42, -R * cos(PI / 8.0))), white])
	# telhado octogonal (cone) com beiral, lanternim e catavento
	P.append([MF.cyl_mesh(R + 0.15, R + 0.15, 0.12, 8), MF.xf(Vector3(0, 3.6, 0), Vector3(0, PI / 8, 0)), white])
	P.append([MF.cyl_mesh(0.25, R + 0.55, 1.7, 8), MF.xf(Vector3(0, 4.5, 0), Vector3(0, PI / 8, 0)), MF.mat(Color(0.45, 0.18, 0.14), 0.8)])
	P.append([MF.cyl_mesh(0.35, 0.35, 0.5, 8), MF.xf(Vector3(0, 5.55, 0), Vector3(0, PI / 8, 0)), white])
	P.append([MF.cyl_mesh(0.0, 0.5, 0.6, 8), MF.xf(Vector3(0, 6.1, 0), Vector3(0, PI / 8, 0)), MF.mat(Color(0.45, 0.18, 0.14), 0.8)])
	P.append([MF.cyl_mesh(0.015, 0.015, 0.8, 5), MF.xf(Vector3(0, 6.7, 0)), m_iron])
	P.append([MF.box_mesh(Vector3(0.5, 0.12, 0.02)), MF.xf(Vector3(0.1, 6.95, 0)), m_iron])
	# luz pendurada no meio do coreto
	P.append([MF.box_mesh(Vector3(0.25, 0.35, 0.25)), MF.xf(Vector3(0, 3.0, 0)), MF.get_lamp_mat()])
	var gl := OmniLight3D.new()
	gl.position = Vector3(0, 2.9, 0)
	gl.light_color = Color(1.0, 0.62, 0.3)
	gl.omni_range = 9.0
	gl.set_meta("base_energy", 2.2)
	gl.add_to_group("night_lights")
	n.add_child(gl)
	# bancos em volta, virados para o coreto
	var benches: Array[Vector3] = []
	for i in 8:
		var a := i * TAU / 8.0 - PI / 2.0 + PI / 8.0
		var bp := Vector3(cos(a), 0, sin(a)) * 6.6
		var yaw := atan2(bp.x, bp.z)
		var bb := Basis(Vector3.UP, yaw)
		P.append([MF.box_mesh(Vector3(1.8, 0.06, 0.45)), MF.xf(bp + Vector3(0, 0.46, 0), Vector3(0, yaw, 0)), m_dark])
		P.append([MF.box_mesh(Vector3(1.8, 0.4, 0.05)), MF.xf(bp + bb * Vector3(0, 0.75, 0.22), Vector3(-0.15, yaw, 0)), m_dark])
		for sx: float in [-0.8, 0.8]:
			P.append([MF.box_mesh(Vector3(0.06, 0.46, 0.45)), MF.xf(bp + bb * Vector3(sx, 0.23, 0), Vector3(0, yaw, 0)), m_iron])
		MF.add_collision_box(b, Vector3(1.8, 0.5, 0.5), bp + Vector3(0, 0.25, 0))
		b.get_child(b.get_child_count() - 1).rotation.y = yaw
		benches.append(bp)
	# canteiros floridos e árvores de sombra
	for i in 4:
		var a := i * TAU / 4.0 + PI / 4.0
		var fp := Vector3(cos(a), 0, sin(a)) * 8.2
		P.append([MF.cyl_mesh(0.9, 0.95, 0.35, 12), MF.xf(fp + Vector3(0, 0.175, 0)), stone2])
		P.append([MF.cyl_mesh(0.82, 0.82, 0.05, 12), MF.xf(fp + Vector3(0, 0.34, 0)), soil])
		for k in 9:
			var q := fp + Vector3(r.randf_range(-0.6, 0.6), 0.42, r.randf_range(-0.6, 0.6))
			P.append([MF.sphere_mesh(0.12, 6), MF.xf(q), green])
			P.append([MF.sphere_mesh(0.06, 5), MF.xf(q + Vector3(0, 0.1, 0)), flower[k % 3]])
		MF.add_collision_cyl(b, 0.95, 0.4, fp + Vector3(0, 0.2, 0))
	for tp: Vector3 in [Vector3(-10.5, 0, 6.0), Vector3(10.5, 0, 5.0), Vector3(-9.0, 0, -8.5), Vector3(10.0, 0, -8.0)]:
		P.append([MF.cyl_mesh(0.14, 0.22, 3.2, 8), MF.xf(tp + Vector3(0, 1.6, 0)), m_dark])
		for k in 5:
			P.append([MF.sphere_mesh(1.0, 8), MF.xf(tp + Vector3(r.randf_range(-0.8, 0.8), 3.4 + r.randf_range(0, 0.9), r.randf_range(-0.8, 0.8)), Vector3.ZERO, Vector3.ONE * r.randf_range(0.9, 1.4)), MF.mat(Color(0.3, 0.42, 0.2).lerp(Color(0.42, 0.45, 0.22), float(k) / 4.0), 0.9)])
		MF.add_collision_cyl(b, 0.25, 3.0, tp + Vector3(0, 1.5, 0))
	# bebedouro de pedra
	var wpos := Vector3(-7.0, 0, -6.0)
	P.append([MF.box_mesh(Vector3(0.5, 1.0, 0.5)), MF.xf(wpos + Vector3(0, 0.5, 0)), stone2])
	P.append([MF.cyl_mesh(0.3, 0.25, 0.15, 10), MF.xf(wpos + Vector3(0, 1.05, 0)), stone])
	P.append([MF.cyl_mesh(0.02, 0.02, 0.2, 5), MF.xf(wpos + Vector3(0, 1.2, 0.12), Vector3(0.8, 0, 0)), m_iron])
	MF.add_collision_box(b, Vector3(0.5, 1.1, 0.5), wpos + Vector3(0, 0.55, 0))
	var mi := MeshInstance3D.new()
	mi.mesh = ValleyTown.merge_parts(P)
	mi.name = "Coreto"
	n.add_child(mi)
	var sg := _sign(n, "PRAÇA DA CONCÓRDIA", Vector3(0, 3.42, -R * cos(PI / 8.0) - 0.04), 44)
	sg.rotation.y = PI
	for lp: Vector3 in [Vector3(-8.6, 0, 0.0), Vector3(8.6, 0, 0.0)]:
		_street_lamp(c + lp)
	# lugar para os moradores: bancos e o coreto
	var pl := TownLife.Place.new()
	pl.id = "plaza"
	pl.title = "Praça"
	pl.kind = "plaza"
	pl.root = n
	pl.w = 1.0
	pl.d = 1.0
	pl.h = -5.0          # não conta como "dentro" de um prédio
	pl.open_from = 6.0
	pl.open_to = 23.0
	pl.door_out = c + Vector3(0, 0, -9.5)
	pl.door_in = c + Vector3(0, 0, -7.6)
	TownLife.link_street(pl)
	for bp in benches:
		var yaw2 := atan2(bp.x, bp.z)
		for sx: float in [-0.45, 0.45]:
			var s := TownLife.Slot.new()
			s.tag = "customer"
			s.pos = c + bp + Basis(Vector3.UP, yaw2) * Vector3(sx, 0.0, 0.0) + Vector3(0, H - c.y, 0)
			s.yaw = yaw2
			s.act = HumanRig.Act.SIT if absi(int(bp.x * 10.0)) % 3 != 0 else HumanRig.Act.TALK
			# contorna o coreto pelo anel entre ele e os bancos
			var th := atan2(bp.z, bp.x)
			var diff := wrapf(th - (-PI / 2.0), -PI, PI)
			var steps := int(absf(diff) / (PI / 4.0))
			for k in range(1, steps + 1):
				var ang := -PI / 2.0 + signf(diff) * k * PI / 4.0
				s.via.append(c + Vector3(cos(ang), 0, sin(ang)) * 5.1)
			s.via.append(c + bp * 0.85)
			s.place = pl
			pl.slots.append(s)
	TownLife.add_place(pl)


func _saloon_interior(front: Vector3) -> void:
	var n := _node(front)
	var y0 := 0.4
	var b := _body(n)
	# balcão do bar
	MF.add_box(n, Vector3(8.0, 1.15, 0.9), Vector3(-1.0, y0 + 0.575, -13.5), m_dark)
	MF.add_box(n, Vector3(8.2, 0.08, 1.1), Vector3(-1.0, y0 + 1.19, -13.5), MF.mat(Color(0.3, 0.18, 0.1), 0.35))
	MF.add_collision_box(b, Vector3(8.0, 1.2, 0.9), Vector3(-1.0, y0 + 0.6, -13.5))
	MF.add_cyl(n, 0.04, 0.04, 8.0, Vector3(-1.0, y0 + 0.2, -12.95), MF.metal_mat(Color(0.7, 0.55, 0.3)), Vector3(0, 0, PI / 2))
	# estante e garrafas
	MF.add_box(n, Vector3(8.0, 3.0, 0.5), Vector3(-1.0, y0 + 1.5, -16.6), m_dark)
	MF.add_box(n, Vector3(3.0, 1.6, 0.05), Vector3(-1.0, y0 + 2.4, -16.32), MF.mat(Color(0.7, 0.72, 0.75), 0.05, 0.9))
	var glass := [Color(0.25, 0.45, 0.2), Color(0.45, 0.25, 0.1), Color(0.6, 0.55, 0.4), Color(0.2, 0.15, 0.1)]
	for row in 2:
		for i in 18:
			var gx := -4.8 + i * 0.45
			if absf(gx + 1.0) < 1.6 and row == 1:
				continue
			var gm := MF.mat(glass[(i + row) % glass.size()], 0.1, 0.2)
			MF.add_cyl(n, 0.05, 0.07, 0.32, Vector3(gx, y0 + 1.0 + row * 1.3 + 0.16, -16.25), gm, Vector3.ZERO, 8)
	# mesas e cadeiras
	var tables := [Vector3(-5.5, 0, -5), Vector3(-1.5, 0, -6), Vector3(3.5, 0, -5), Vector3(-4, 0, -9.5), Vector3(4.5, 0, -10)]
	for t: Vector3 in tables:
		MF.add_cyl(n, 0.75, 0.75, 0.06, t + Vector3(0, y0 + 0.78, 0), m_dark, Vector3.ZERO, 16)
		MF.add_cyl(n, 0.08, 0.15, 0.78, t + Vector3(0, y0 + 0.39, 0), m_dark)
		MF.add_collision_box(b, Vector3(1.2, 0.8, 1.2), t + Vector3(0, y0 + 0.4, 0))
		for k in 4:
			var a := k * PI * 0.5 + 0.4
			var cp := t + Vector3(cos(a), 0, sin(a)) * 1.1
			MF.add_box(n, Vector3(0.45, 0.06, 0.45), cp + Vector3(0, y0 + 0.47, 0), m_weathered)
			MF.add_box(n, Vector3(0.45, 0.6, 0.06), cp + Vector3(cos(a), 0, sin(a)) * 0.22 + Vector3(0, y0 + 0.77, 0), m_weathered, Vector3(0, -a + PI * 0.5, 0))
			for lx in [-0.18, 0.18]:
				for lz in [-0.18, 0.18]:
					MF.add_box(n, Vector3(0.05, 0.47, 0.05), cp + Vector3(lx, y0 + 0.23, lz), m_weathered)
		# cartas e copos
		MF.add_box(n, Vector3(0.3, 0.01, 0.2), t + Vector3(0.1, y0 + 0.82, 0.1), m_trim, Vector3(0, 0.5, 0))
		MF.add_cyl(n, 0.04, 0.035, 0.1, t + Vector3(-0.3, y0 + 0.86, -0.2), MF.mat(Color(0.7, 0.55, 0.3), 0.1, 0.2))
	# piano
	MF.add_box(n, Vector3(1.6, 1.3, 0.6), Vector3(7.5, y0 + 0.65, -8.0), MF.mat(Color(0.15, 0.08, 0.05), 0.4), Vector3(0, -PI / 2, 0))
	MF.add_box(n, Vector3(1.4, 0.06, 0.25), Vector3(7.1, y0 + 0.82, -8.0), m_trim, Vector3(0, -PI / 2, 0))
	MF.add_collision_box(b, Vector3(0.7, 1.3, 1.7), Vector3(7.5, y0 + 0.65, -8.0))
	# lustres
	for lp in [Vector3(-3, 0, -6), Vector3(3, 0, -11)]:
		MF.add_cyl(n, 0.6, 0.6, 0.08, lp + Vector3(0, y0 + 5.6, 0), m_iron, Vector3.ZERO, 16)
		for k in 6:
			var a2 := k * TAU / 6.0
			MF.add_box(n, Vector3(0.08, 0.16, 0.08), lp + Vector3(cos(a2) * 0.55, y0 + 5.75, sin(a2) * 0.55), MF.get_lamp_mat())
		var l := OmniLight3D.new()
		l.position = lp + Vector3(0, y0 + 5.2, 0)
		l.light_color = Color(1.0, 0.68, 0.35)
		l.light_energy = 2.2
		l.omni_range = 11.0
		l.shadow_enabled = Game.quality >= 2
		n.add_child(l)
	# escada para o andar de cima (decorativa)
	for i in 10:
		MF.add_box(n, Vector3(1.4, 0.2, 0.35), Vector3(-8.2, y0 + 0.1 + i * 0.3, -3.0 - i * 0.35), m_dark)
	# som do piano
	var piano := AudioStreamPlayer3D.new()
	piano.position = Vector3(6.0, 2.0, -8.0)
	piano.unit_size = 6.0
	piano.max_distance = 60.0
	piano.volume_db = -4.0
	piano.autoplay = false
	n.add_child(piano)
	piano.set_meta("loop_name", "music_saloon")
	piano.add_to_group("ambient_emitters")
	piano.add_to_group("saloon_piano")
	# burburinho das mesas (volume segue quantos fregueses há lá dentro)
	var crowd := AudioStreamPlayer3D.new()
	crowd.position = Vector3(-1.0, 1.6, -9.0)
	crowd.unit_size = 5.0
	crowd.max_distance = 45.0
	crowd.volume_db = -80.0
	n.add_child(crowd)
	crowd.set_meta("loop_name", "saloon_crowd_loop")
	crowd.add_to_group("ambient_emitters")
	crowd.add_to_group("saloon_crowd")


func _blacksmith_yard(front: Vector3) -> void:
	var n := _node(front + Vector3(9, 0, 3))
	var b := _body(n)
	MF.add_box(n, Vector3(1.6, 1.0, 1.2), Vector3(0, 0.5, 0), m_stone)
	MF.add_collision_box(b, Vector3(1.6, 1.0, 1.2), Vector3(0, 0.5, 0))
	var ember := MF.mat(Color(1.0, 0.4, 0.1))
	ember.emission_enabled = true
	ember.emission = Color(1.0, 0.35, 0.05)
	ember.emission_energy_multiplier = 3.0
	MF.add_box(n, Vector3(1.0, 0.1, 0.7), Vector3(0, 1.02, 0), ember)
	var l := OmniLight3D.new()
	l.position = Vector3(0, 1.6, 0)
	l.light_color = Color(1.0, 0.45, 0.15)
	l.light_energy = 1.5
	l.omni_range = 6.0
	n.add_child(l)
	MF.add_box(n, Vector3(0.7, 0.35, 0.25), Vector3(1.8, 0.75, 0.4), m_iron)
	MF.add_box(n, Vector3(0.3, 0.55, 0.3), Vector3(1.8, 0.28, 0.4), m_dark)


func _stable(p: Vector3) -> void:
	var n := _node(p, 0.0)
	var b := _body(n)
	var red := _paint(Color(0.5, 0.16, 0.11), 0.9)
	var w := 16.0
	var d := 12.0
	var h := 5.0
	MF.add_box(n, Vector3(w, h, 0.25), Vector3(0, h * 0.5, -d), red)
	MF.add_box(n, Vector3(0.25, h, d), Vector3(-w * 0.5, h * 0.5, -d * 0.5), red)
	MF.add_box(n, Vector3(0.25, h, d), Vector3(w * 0.5, h * 0.5, -d * 0.5), red)
	MF.add_collision_box(b, Vector3(w, h, 0.25), Vector3(0, h * 0.5, -d))
	MF.add_collision_box(b, Vector3(0.25, h, d), Vector3(-w * 0.5, h * 0.5, -d * 0.5))
	MF.add_collision_box(b, Vector3(0.25, h, d), Vector3(w * 0.5, h * 0.5, -d * 0.5))
	var rise := 3.5
	var ang := atan2(rise, w * 0.5)
	for s in [-1, 1]:
		MF.add_box(n, Vector3((w * 0.5 + 0.5) / cos(ang), 0.15, d + 0.8), Vector3(s * (w * 0.25 + 0.2), h + rise * 0.5, -d * 0.5), m_roof, Vector3(0, 0, -s * ang))
	MF.add_mesh(n, _prism_mesh(w, rise, 0.2), Vector3(0, h, 0.1), red)
	MF.add_mesh(n, _prism_mesh(w, rise, 0.2), Vector3(0, h, -d + 0.1), red)
	_sign(n, "ESTÁBULO", Vector3(0, h + 1.2, 0.25), 110)
	# baias
	for i in 4:
		var x := -6.0 + i * 4.0
		MF.add_box(n, Vector3(0.12, 1.4, 4.0), Vector3(x + 2.0, 0.7, -d + 2.0), m_weathered)
	_decor_horse(Vector3(p.x - 4, p.y, p.z - 9), PI, Color(0.3, 0.18, 0.1))
	_decor_horse(Vector3(p.x + 4, p.y, p.z - 9), PI, Color(0.85, 0.82, 0.75))
	_fence_line(self, Vector3(p.x - 8, 0, p.z + 0.5), Vector3(p.x - 8, 0, p.z + 12))
	_fence_line(self, Vector3(p.x + 8, 0, p.z + 0.5), Vector3(p.x + 14, 0, p.z + 0.5))


func _church(p: Vector3) -> void:
	var n := _node(p, -PI / 2)
	var b := _body(n)
	var white := _paint(Color(0.9, 0.88, 0.82), 0.95)
	var w := 10.0
	var d := 18.0
	var h := 5.5
	var fy := 0.5
	var t := 0.25
	MF.add_box(n, Vector3(w, fy, d), Vector3(0, fy * 0.5, -d * 0.5), m_stone)
	MF.add_collision_box(b, Vector3(w, fy, d), Vector3(0, fy * 0.5, -d * 0.5))
	MF.add_box(n, Vector3(w - 0.4, 0.04, d - 0.4), Vector3(0, fy + 0.02, -d * 0.5), m_floor)
	# paredes ocas com porta dupla na frente
	var gap := 2.0
	var dh := 3.0
	var lw := (w - gap) * 0.5
	for wall: Array in [[Vector3(w, h, t), Vector3(0, fy + h * 0.5, -d + t * 0.5)], [Vector3(t, h, d), Vector3(-w * 0.5 + t * 0.5, fy + h * 0.5, -d * 0.5)],
			[Vector3(t, h, d), Vector3(w * 0.5 - t * 0.5, fy + h * 0.5, -d * 0.5)], [Vector3(lw, h, t), Vector3(-w * 0.5 + lw * 0.5, fy + h * 0.5, -t * 0.5)],
			[Vector3(lw, h, t), Vector3(w * 0.5 - lw * 0.5, fy + h * 0.5, -t * 0.5)], [Vector3(gap, h - dh, t), Vector3(0, fy + dh + (h - dh) * 0.5, -t * 0.5)]]:
		MF.add_box(n, wall[0], wall[1], white)
		MF.add_collision_box(b, wall[0], wall[1])
	MF.add_box(n, Vector3(w, 0.2, d), Vector3(0, fy + h, -d * 0.5), m_dark)
	var rise := 3.8
	var ang := atan2(rise, w * 0.5)
	for s in [-1, 1]:
		MF.add_box(n, Vector3((w * 0.5 + 0.4) / cos(ang), 0.15, d + 0.6), Vector3(s * (w * 0.25 + 0.15), fy + h + rise * 0.5, -d * 0.5), m_roof, Vector3(0, 0, -s * ang))
	MF.add_mesh(n, _prism_mesh(w, rise, 0.2), Vector3(0, fy + h, 0.1), white)
	MF.add_mesh(n, _prism_mesh(w, rise, 0.2), Vector3(0, fy + h, -d + 0.1), white)
	# torre do sino
	MF.add_box(n, Vector3(3.2, 6.0, 3.2), Vector3(0, fy + h + rise + 1.5, -1.6), white)
	MF.add_box(n, Vector3(3.6, 0.2, 3.6), Vector3(0, fy + h + rise + 4.6, -1.6), m_trim)
	MF.add_cyl(n, 0.0, 2.4, 4.0, Vector3(0, fy + h + rise + 6.7, -1.6), m_roof, Vector3.ZERO, 4)
	MF.add_cyl(n, 0.35, 0.55, 0.7, Vector3(0, fy + h + rise + 3.2, -1.6), MF.metal_mat(Color(0.55, 0.42, 0.2)))
	MF.add_box(n, Vector3(0.12, 1.4, 0.12), Vector3(0, fy + h + rise + 9.3, -1.6), m_dark)
	MF.add_box(n, Vector3(0.7, 0.12, 0.12), Vector3(0, fy + h + rise + 9.5, -1.6), m_dark)
	points["church_bell"] = n.to_global(Vector3(0, fy + h + rise + 3.2, -1.6))
	# portas duplas
	var dl := Door.make(n, Vector3(-gap * 0.5, fy, -0.12), gap * 0.5, dh - 0.05, m_dark, m_trim)
	var dr := Door.make(n, Vector3(gap * 0.5, fy, -0.12), gap * 0.5, dh - 0.05, m_dark, m_trim, {"flip": true})
	MF.add_box(n, Vector3(gap + 0.4, 0.18, 0.16), Vector3(0, fy + dh + 0.05, 0.06), m_trim)
	for s in [-1, 1]:
		MF.add_box(n, Vector3(0.18, dh, 0.16), Vector3(s * (gap * 0.5 + 0.1), fy + dh * 0.5, 0.06), m_trim)
	# degraus
	for i in 2:
		MF.add_box(n, Vector3(gap + 1.6 - i * 0.4, 0.25, 0.6 - i * 0.25), Vector3(0, 0.125 + i * 0.25, 0.4 - i * 0.12), m_stone)
	var ramp := CollisionShape3D.new()
	var rs := BoxShape3D.new()
	rs.size = Vector3(gap + 1.6, 0.1, 1.4)
	ramp.shape = rs
	ramp.position = Vector3(0, fy * 0.5 - 0.05, 0.6)
	ramp.rotation.x = atan2(fy, 1.3)
	b.add_child(ramp)
	# vitrais (lado de fora)
	for z in [-5.0, -9.0, -13.0]:
		for s in [-1, 1]:
			MF.add_box(n, Vector3(0.04, 2.2, 1.0), Vector3(s * (w * 0.5 + 0.01), fy + 2.6, z), MF.get_stained_mat())
			MF.add_box(n, Vector3(0.1, 0.12, 1.15), Vector3(s * (w * 0.5 + 0.03), fy + 3.75, z), m_trim)
	_sign(n, "IGREJA DE SÃO JUDAS", Vector3(0, fy + h + 1.2, 0.2), 80)
	var pl := Interiors.furnish(self, n, b, "church", w, d, h, 1, 0.0, "IGREJA DE SÃO JUDAS", fy)
	pl.door = dl
	for dd: Door in [dl, dr]:
		dd.locked_fn = func() -> bool: return not pl.is_open(Game.time_of_day)
		dd.closed_text = "Igreja fechada (abre às 6h)"
	# as duas folhas abrem juntas
	dl.partner = dr
	dr.partner = dl


func _water_tower(p: Vector3) -> void:
	var n := _node(p)
	var b := _body(n)
	for sx in [-1.6, 1.6]:
		for sz in [-1.6, 1.6]:
			MF.add_box(n, Vector3(0.3, 8.0, 0.3), Vector3(sx, 4.0, sz), m_weathered, Vector3(sz * 0.02, 0, -sx * 0.02))
			MF.add_collision_box(b, Vector3(0.3, 8.0, 0.3), Vector3(sx, 4.0, sz))
	for y in [2.5, 5.5]:
		MF.add_box(n, Vector3(3.6, 0.15, 0.15), Vector3(0, y, 1.6), m_weathered, Vector3(0, 0, 0.6))
		MF.add_box(n, Vector3(3.6, 0.15, 0.15), Vector3(0, y, -1.6), m_weathered, Vector3(0, 0, -0.6))
	MF.add_cyl(n, 2.6, 2.6, 4.0, Vector3(0, 10.0, 0), MF.wood_mat(Color(0.4, 0.3, 0.22), Color(0.5, 0.4, 0.3), 1, 0.0, Color.BLACK, 0.2), Vector3.ZERO, 20)
	for y in [8.5, 10.0, 11.5]:
		MF.add_cyl(n, 2.65, 2.65, 0.08, Vector3(0, y, 0), m_iron, Vector3.ZERO, 20)
	MF.add_cyl(n, 0.0, 2.9, 1.4, Vector3(0, 12.7, 0), m_roof, Vector3.ZERO, 20)


func _windmill(p: Vector3, tank := true) -> void:
	var w := Windmill.new()
	w.position = p
	w.rotation.y = rng.randf() * TAU
	w.tank = tank
	w.seed_v = rng.randi()
	w.rust = rng.randf_range(0.2, 0.6)
	add_child(w)


## Cataventos nas duas entradas da cidade, fora da estrada.
func _entrance_windmills() -> void:
	for c: Vector2 in [Vector2(-128, 28), Vector2(-152, -26), Vector2(140, 30), Vector2(162, -34)]:
		var q := c
		for k in 12:
			var clear := true
			for a in 8:
				var o := Vector2(6.0, 0).rotated(TAU * a / 8.0)
				if terrain.road_weight(q.x + o.x, q.y + o.y) > 0.02 or terrain.road_weight(q.x, q.y) > 0.02:
					clear = false
			if clear:
				break
			q.y += 3.0 * signf(c.y)
		_windmill(Vector3(q.x, terrain.get_height(q.x, q.y), q.y), int(q.x) % 2 == 0)


func _gallows(p: Vector3) -> void:
	var n := _node(p, 0.3)
	var b := _body(n)
	MF.add_box(n, Vector3(4.0, 0.15, 4.0), Vector3(0, 2.2, 0), m_weathered)
	MF.add_collision_box(b, Vector3(4.0, 2.3, 4.0), Vector3(0, 1.15, 0))
	for sx in [-1.9, 1.9]:
		for sz in [-1.9, 1.9]:
			MF.add_box(n, Vector3(0.18, 2.2, 0.18), Vector3(sx, 1.1, sz), m_weathered)
	MF.add_box(n, Vector3(0.22, 3.4, 0.22), Vector3(-1.2, 3.9, 0), m_dark)
	MF.add_box(n, Vector3(2.4, 0.2, 0.2), Vector3(-0.1, 5.5, 0), m_dark)
	MF.add_cyl(n, 0.02, 0.02, 1.4, Vector3(0.8, 4.8, 0), m_rope)
	MF.add_cyl(n, 0.16, 0.16, 0.05, Vector3(0.8, 4.05, 0), m_rope, Vector3(PI / 2, 0, 0), 10)
	for i in 8:
		MF.add_box(n, Vector3(1.0, 0.12, 0.3), Vector3(0, 0.1 + i * 0.27, 2.2 + i * 0.28), m_weathered)


func _poster_board(p: Vector3) -> void:
	var n := _node(p)
	MF.add_box(n, Vector3(2.2, 1.6, 0.08), Vector3(0, 1.9, 0), m_dark)
	for s in [-1, 1]:
		MF.add_box(n, Vector3(0.12, 2.8, 0.12), Vector3(s * 1.05, 1.4, -0.05), m_weathered)
	var paper := MF.mat(Color(0.88, 0.82, 0.66), 1.0)
	for i in 3:
		MF.add_box(n, Vector3(0.55, 0.75, 0.02), Vector3(-0.65 + i * 0.65, 1.95, 0.06), paper, Vector3(0, 0, (i - 1) * 0.06))
		var l := _sign(n, "PROCURA-SE", Vector3(-0.65 + i * 0.65, 2.15, 0.08), 18, Color(0.15, 0.08, 0.04), Color(0, 0, 0, 0))
		l.outline_size = 0
		var l2 := _sign(n, "$%d" % [150, 80, 300][i], Vector3(-0.65 + i * 0.65, 1.7, 0.08), 30, Color(0.3, 0.05, 0.02), Color(0, 0, 0, 0))
		l2.outline_size = 0


func _town_sign(a: Vector3, b: Vector3) -> void:
	for pp in [[a, PI * 0.5], [b, -PI * 0.5]]:
		var n := _node(pp[0], pp[1])
		for s in [-1, 1]:
			MF.add_box(n, Vector3(0.25, 4.5, 0.25), Vector3(s * 2.0, 2.25, 0), m_dark)
		MF.add_box(n, Vector3(4.6, 1.2, 0.1), Vector3(0, 3.6, 0), m_weathered)
		_sign(n, "PEDRA SECA", Vector3(0, 3.8, 0.07), 100)
		_sign(n, "Pop. 214", Vector3(0, 3.25, 0.07), 50)


func _house(p: Vector3, rot: float, variant: int) -> void:
	var n := _node(p, rot)
	var b := _body(n)
	var cols := [Color(0.6, 0.5, 0.4), Color(0.5, 0.55, 0.6), Color(0.75, 0.7, 0.6), Color(0.55, 0.35, 0.3)]
	var wall := _paint(cols[variant % cols.size()], 0.6 if variant % 2 == 0 else 0.0)
	var w := 7.0 + (variant % 3)
	var d := 6.0 + (variant % 2) * 2.0
	var h := 3.2
	MF.add_box(n, Vector3(w + 0.2, 0.4, d + 0.2), Vector3(0, 0.0, 0), m_stone)
	MF.add_box(n, Vector3(w, h, d), Vector3(0, h * 0.5 + 0.2, 0), wall)
	MF.add_collision_box(b, Vector3(w, h + 0.4, d), Vector3(0, h * 0.5, 0))
	var rise := 1.8
	var ang := atan2(rise, d * 0.5)
	for s in [-1, 1]:
		MF.add_box(n, Vector3(w + 0.6, 0.12, (d * 0.5 + 0.4) / cos(ang)), Vector3(0, h + 0.2 + rise * 0.5, s * (d * 0.25 + 0.1)), m_roof, Vector3(s * ang, 0, 0))
	for s in [-1, 1]:
		var gm := MF.add_mesh(n, _prism_mesh(d, rise, 0.15), Vector3(s * w * 0.5, h + 0.2, 0), wall, Vector3(0, PI * 0.5, 0))
		gm.position.x += s * 0.07
	MF.add_box(n, Vector3(1.1, 2.1, 0.08), Vector3(0, 1.25, d * 0.5 + 0.02), m_dark)
	_window(n, Vector3(-w * 0.3, 1.8, d * 0.5))
	_window(n, Vector3(w * 0.3, 1.8, d * 0.5))
	# chaminé
	MF.add_box(n, Vector3(0.6, 2.0, 0.6), Vector3(w * 0.35, h + 1.6, -d * 0.2), m_stone)
	# casa de morador (quem mora aqui entra e some até de manhã)
	var pl := TownLife.Place.new()
	pl.id = "house%d" % variant
	pl.title = "Casa"
	pl.kind = "house"
	pl.root = n
	pl.w = w
	pl.d = d
	pl.hide_inside = true
	pl.door_out = n.to_global(Vector3(0, 0.2, d * 0.5 + 0.9))
	pl.door_in = pl.door_out
	pl.open_from = 0.0
	pl.open_to = 24.0
	TownLife.link_street(pl)
	TownLife.add_place(pl)
	# luz na janela à noite (alguém em casa)
	_lamp(n, Vector3(0, 2.0, d * 0.5 - 0.6), 0.8, 6.0)
	# varal ou cerca
	if variant % 2 == 1:
		_fence_line(self, p + Vector3(-6, 0, 6).rotated(Vector3.UP, rot), p + Vector3(6, 0, 6).rotated(Vector3.UP, rot), 1.0)


# ============================================================ ferrovia e estação
func _build_station_and_rail() -> void:
	var z := Terrain.RAIL_Z
	# dormentes (MultiMesh)
	var tie_mm := MultiMesh.new()
	tie_mm.transform_format = MultiMesh.TRANSFORM_3D
	tie_mm.mesh = MF.box_mesh(Vector3(0.25, 0.16, 2.6))
	var count := int(1600.0 / 0.8)
	tie_mm.instance_count = count
	for i in count:
		var x := -800.0 + i * 0.8
		var y := terrain.rail_height(x)
		tie_mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(-0.03, 0.03), 0)), Vector3(x, y - 0.5, z)))
	var tmi := MultiMeshInstance3D.new()
	tmi.multimesh = tie_mm
	tmi.material_override = MF.wood_mat(Color(0.25, 0.18, 0.12), Color(0.32, 0.24, 0.16), 1)
	tmi.visibility_range_end = 500.0
	add_child(tmi)
	# trilhos (segmentos acompanhando o perfil)
	var steel := MF.metal_mat(Color(0.3, 0.27, 0.25))
	var seg := 8.0
	var x0 := -800.0
	while x0 < 800.0:
		var ya := terrain.rail_height(x0)
		var yb := terrain.rail_height(x0 + seg)
		var mid := Vector3(x0 + seg * 0.5, (ya + yb) * 0.5 - 0.35, z)
		var pitch := atan2(yb - ya, seg)
		for s in [-0.72, 0.72]:
			MF.add_box(self, Vector3(seg + 0.02, 0.12, 0.08), mid + Vector3(0, 0, s), steel, Vector3(0, 0, pitch))
		x0 += seg
	# cascalho do leito
	# ponte de cavaletes sobre o rio
	var bridge_x := 262.0
	var bridge := _node(Vector3(bridge_x, 0, z))
	var bb := _body(bridge)
	for i in range(-12, 13):
		var x := bridge_x + i * 3.5
		var top := terrain.rail_height(x) - 0.6
		var ground := terrain.get_height(x, z)
		var hgt := top - ground + 0.5
		if hgt > 1.2:
			for s in [-1.6, 1.6]:
				MF.add_box(bridge, Vector3(0.3, hgt, 0.3), Vector3(i * 3.5, ground + hgt * 0.5 - 0.5, s), m_dark, Vector3(s * 0.04, 0, 0))
			MF.add_box(bridge, Vector3(0.2, 0.2, 3.6), Vector3(i * 3.5, top - 0.5, 0), m_dark)
			if hgt > 4.0:
				MF.add_box(bridge, Vector3(0.15, 0.15, 3.4), Vector3(i * 3.5, ground + hgt * 0.4, 0), m_dark, Vector3(0.9, 0, 0))
		MF.add_box(bridge, Vector3(3.6, 0.3, 3.2), Vector3(i * 3.5, top - 0.25, 0), m_dark)
		MF.add_collision_box(bb, Vector3(3.6, 0.4, 3.4), Vector3(i * 3.5, top - 0.25, 0))
	# estação
	var st := SITES_station()
	building(Vector3(st.x, terrain.get_height(st.x, st.y + 7), st.y - 8.5), 0.0, 14.0, 8.0, 4.0, 1.8, "ESTAÇÃO PEDRA SECA", _paint(Color(0.55, 0.4, 0.25), 0.8), {"sign_size": 80})
	var ph := terrain.rail_height(st.x)
	var plat := _node(Vector3(st.x, ph - 0.5, z - 3.5))
	var pb := _body(plat)
	MF.add_box(plat, Vector3(30.0, 0.6, 3.6), Vector3(0, 0.3, 0), m_floor)
	MF.add_collision_box(pb, Vector3(30.0, 0.6, 3.6), Vector3(0, 0.3, 0))
	# caixa d'água da locomotiva
	_water_tower(Vector3(st.x + 30, terrain.get_height(st.x + 30, z - 8), z - 8))
	# postes de telégrafo
	for x in range(-780, 781, 45):
		var tp := Vector3(x, terrain.get_height(x, z - 6.0), z - 6.0)
		var t := _node(tp)
		MF.add_cyl(t, 0.1, 0.13, 7.0, Vector3(0, 3.5, 0), m_weathered, Vector3.ZERO, 6)
		MF.add_box(t, Vector3(0.12, 0.12, 1.6), Vector3(0, 6.6, 0), m_weathered)
		for s in [-0.6, 0.6]:
			MF.add_cyl(t, 0.04, 0.05, 0.12, Vector3(0, 6.75, s), MF.mat(Color(0.3, 0.5, 0.45), 0.1))
	points["station"] = Vector3(st.x, ph, z - 3.5)
	# sino da plataforma (o agente toca quando o trem se aproxima)
	var bell := _node(Vector3(st.x + 9.0, ph + 0.1, z - 4.6))
	MF.add_box(bell, Vector3(0.14, 2.6, 0.14), Vector3(0, 1.3, 0), m_dark)
	MF.add_box(bell, Vector3(0.12, 0.12, 0.7), Vector3(0, 2.55, 0.25), m_dark)
	var bronze := MF.metal_mat(Color(0.55, 0.4, 0.2))
	MF.add_cyl(bell, 0.08, 0.2, 0.3, Vector3(0, 2.3, 0.5), bronze, Vector3.ZERO, 14)
	MF.add_cyl(bell, 0.01, 0.01, 0.9, Vector3(0, 1.85, 0.5), m_rope, Vector3.ZERO, 4)
	points["station_bell"] = Vector3(st.x + 9.0, ph + 2.4, z - 4.1)


func SITES_station() -> Vector2:
	return Terrain.SITES["station"]


# ============================================================ rancho
func _build_ranch() -> void:
	var c: Vector2 = Terrain.SITES["ranch"]
	var y := terrain.get_height(c.x, c.y)
	var house := building(Vector3(c.x - 12, y, c.y - 10), PI * 0.15, 12.0, 10.0, 3.6, 0.6, "RANCHO MONTEIRO", _paint(Color(0.82, 0.78, 0.68), 0.7), {"sign_size": 80})
	house.name = "Rancho"
	_stable(Vector3(c.x + 16, terrain.get_height(c.x + 16, c.y + 4), c.y + 4))
	_windmill(Vector3(c.x - 4, terrain.get_height(c.x - 4, c.y + 18), c.y + 18))
	# curral circular
	var cc := Vector3(c.x + 4, 0, c.y + 34)
	var pts: Array[Vector3] = []
	for i in 14:
		var a := TAU * i / 14.0
		pts.append(cc + Vector3(cos(a), 0, sin(a)) * 14.0)
	for i in pts.size():
		if i == 3:
			continue
		_fence_line(self, pts[i], pts[(i + 1) % pts.size()])
	for i in 3:
		_decor_horse(Vector3(cc.x + rng.randf_range(-6, 6), terrain.get_height(cc.x, cc.z), cc.z + rng.randf_range(-6, 6)), rng.randf() * TAU, [Color(0.4, 0.25, 0.12), Color(0.15, 0.12, 0.1), Color(0.7, 0.6, 0.45)][i])
	# poço
	var wp := Vector3(c.x - 2, terrain.get_height(c.x - 2, c.y), c.y)
	MF.add_cyl(self, 0.9, 0.9, 0.9, wp + Vector3(0, 0.45, 0), m_stone, Vector3.ZERO, 14)
	for s in [-0.8, 0.8]:
		MF.add_box(self, Vector3(0.12, 2.2, 0.12), wp + Vector3(s, 1.1, 0), m_weathered)
	MF.add_box(self, Vector3(2.0, 0.12, 1.2), wp + Vector3(0, 2.3, 0), m_roof, Vector3(0.2, 0, 0))
	_wagon(self, Vector3(c.x + 4, terrain.get_height(c.x + 4, c.y - 14), c.y - 14), 0.8)
	for i in 8:
		var hp := Vector3(c.x + 22 + rng.randf_range(-3, 3), 0, c.y + 18 + rng.randf_range(-3, 3))
		hp.y = terrain.get_height(hp.x, hp.z)
		MF.add_cyl(self, 0.6, 0.6, 1.2, hp + Vector3(0, 0.6, 0), MF.mat(Color(0.82, 0.7, 0.38), 1.0), Vector3(PI / 2, rng.randf() * PI, 0), 12)
	points["ranch"] = Vector3(c.x - 8, y, c.y - 2)
	_crops(c)


## Plantações do rancho: milharal e trigal em fileiras sobre a terra arada,
## cercados, com espantalho e um carrinho de mão.
func _crops(c: Vector2) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 7311
	var soil := MF.mat(Color(0.36, 0.25, 0.16), 1.0)
	var soil_dark := MF.mat(Color(0.28, 0.19, 0.12), 1.0)
	var fields := [[Vector2(c.x - 44, c.y - 4), Vector2(14, 30), "corn"], [Vector2(c.x - 26, c.y + 2), Vector2(9, 22), "wheat"]]
	var corn := _corn_mesh()
	var wheat := _wheat_mesh()
	var pts: Array[Vector3] = []
	for f: Array in fields:
		var fc: Vector2 = f[0]
		var sz: Vector2 = f[1]
		var kind: String = f[2]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = corn if kind == "corn" else wheat
		var xs: Array[Transform3D] = []
		var row_gap := 1.1 if kind == "corn" else 0.7
		var step := 0.55 if kind == "corn" else 0.32
		var x := fc.x - sz.x * 0.5 + 0.4
		var P: Array = []
		while x < fc.x + sz.x * 0.5:
			# sulco de terra arada
			var z0 := fc.y - sz.y * 0.5
			var nseg := 6
			for k in nseg:
				var za := z0 + sz.y * k / nseg
				var zb := z0 + sz.y * (k + 1) / nseg
				var ya := terrain.get_height(x, (za + zb) * 0.5)
				P.append([MF.box_mesh(Vector3(0.55, 0.14, zb - za + 0.05)), MF.xf(Vector3(x, ya + 0.02, (za + zb) * 0.5)), soil if k % 2 == 0 else soil_dark])
			var z := z0 + 0.3
			while z < fc.y + sz.y * 0.5 - 0.2:
				var px := x + r.randf_range(-0.08, 0.08)
				var pz := z + r.randf_range(-0.1, 0.1)
				var sc := r.randf_range(0.8, 1.15)
				var b := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(sc, sc * r.randf_range(0.9, 1.1), sc))
				b = Basis(Vector3(1, 0, 0), r.randf_range(-0.05, 0.05)) * b
				xs.append(Transform3D(b, Vector3(px, terrain.get_height(px, pz) + 0.05, pz)))
				z += step
			x += row_gap
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.name = "Plantacao_" + kind
		mmi.visibility_range_end = 260.0
		add_child(mmi)
		var gm := MeshInstance3D.new()
		gm.mesh = ValleyTown.merge_parts(P)
		gm.visibility_range_end = 300.0
		add_child(gm)
		# cerca em volta (com porteira aberta no lado do rancho)
		var x0 := fc.x - sz.x * 0.5 - 0.6
		var x1 := fc.x + sz.x * 0.5 + 0.6
		var z0b := fc.y - sz.y * 0.5 - 0.6
		var z1b := fc.y + sz.y * 0.5 + 0.6
		var corners := [Vector3(x0, 0, z0b), Vector3(x1, 0, z0b), Vector3(x1, 0, z1b), Vector3(x0, 0, z1b)]
		for i in 4:
			var a: Vector3 = corners[i]
			var bq: Vector3 = corners[(i + 1) % 4]
			a.y = terrain.get_height(a.x, a.z)
			bq.y = terrain.get_height(bq.x, bq.z)
			if i == 1:
				# porteira: deixa um vão no meio do lado leste
				var m1 := a.lerp(bq, 0.42)
				var m2 := a.lerp(bq, 0.58)
				m1.y = terrain.get_height(m1.x, m1.z)
				m2.y = terrain.get_height(m2.x, m2.z)
				_fence_line(self, a, m1, 1.1)
				_fence_line(self, m2, bq, 1.1)
			else:
				_fence_line(self, a, bq, 1.1)
		for k in 4:
			pts.append(Vector3(x1 + 1.5, 0, fc.y - sz.y * 0.3 + k * sz.y * 0.2))
	points["crop_field"] = Vector3(c.x - 34, terrain.get_height(c.x - 34, c.y), c.y)
	for q in pts:
		q.y = terrain.get_height(q.x, q.z)
		crop_waypoints.append(q)
	# espantalho no meio do milharal
	var sp := Vector3(c.x - 44, 0, c.y - 2)
	sp.y = terrain.get_height(sp.x, sp.z)
	var sn := _node(sp, 0.4)
	MF.add_box(sn, Vector3(0.1, 2.4, 0.1), Vector3(0, 1.2, 0), m_weathered)
	MF.add_box(sn, Vector3(1.6, 0.08, 0.08), Vector3(0, 1.85, 0), m_weathered)
	MF.add_box(sn, Vector3(0.5, 0.7, 0.28), Vector3(0, 1.75, 0), MF.cloth_mat(Color(0.55, 0.3, 0.2)))
	for sx: float in [-0.5, 0.5]:
		MF.add_box(sn, Vector3(0.55, 0.16, 0.16), Vector3(sx, 1.85, 0), MF.cloth_mat(Color(0.55, 0.3, 0.2)))
		MF.add_box(sn, Vector3(0.12, 0.2, 0.1), Vector3(sx * 1.6, 1.82, 0), MF.mat(Color(0.82, 0.7, 0.38), 1.0))
	MF.add_sphere(sn, 0.2, Vector3(0, 2.3, 0), MF.cloth_mat(Color(0.8, 0.72, 0.55)))
	MF.add_cyl(sn, 0.18, 0.32, 0.18, Vector3(0, 2.52, 0), MF.mat(Color(0.75, 0.62, 0.35), 1.0), Vector3.ZERO, 10)
	MF.add_cyl(sn, 0.42, 0.42, 0.02, Vector3(0, 2.44, 0), MF.mat(Color(0.75, 0.62, 0.35), 1.0), Vector3.ZERO, 14)


func _corn_mesh() -> ArrayMesh:
	var P: Array = []
	var stalk := MF.mat(Color(0.42, 0.55, 0.22), 0.8)
	var leaf := MF.mat(Color(0.38, 0.52, 0.2), 0.75)
	var dry := MF.mat(Color(0.7, 0.62, 0.35), 0.9)
	var cob := MF.mat(Color(0.85, 0.72, 0.3), 0.8)
	P.append([MF.cyl_mesh(0.018, 0.028, 1.9, 5), MF.xf(Vector3(0, 0.95, 0)), stalk])
	for i in 6:
		var a := i * 2.3
		var y := 0.35 + i * 0.26
		P.append([MF.box_mesh(Vector3(0.07, 0.01, 0.62)), MF.xf(Vector3(cos(a) * 0.2, y, sin(a) * 0.2), Vector3(-0.55, -a + PI * 0.5, 0)), leaf if i < 4 else dry])
	P.append([MF.cyl_mesh(0.025, 0.035, 0.2, 6), MF.xf(Vector3(0.05, 1.15, 0), Vector3(0, 0, -0.35)), cob])
	for k in 4:
		P.append([MF.box_mesh(Vector3(0.012, 0.22, 0.012)), MF.xf(Vector3(0, 2.0, 0), Vector3(0.35 * cos(k * 1.6), 0, 0.35 * sin(k * 1.6))), dry])
	return ValleyTown.merge_parts(P)


func _wheat_mesh() -> ArrayMesh:
	var P: Array = []
	var gold := MF.mat(Color(0.84, 0.7, 0.36), 0.9)
	var head := MF.mat(Color(0.78, 0.6, 0.28), 0.9)
	for k in 9:
		var a := k * 2.4
		var lean := 0.08 + 0.04 * (k % 3)
		var bx := Basis(Vector3(cos(a), 0, sin(a)).cross(Vector3.UP).normalized(), lean)
		var top := bx * Vector3(0, 0.85, 0) + Vector3(cos(a), 0, sin(a)) * 0.05
		P.append([MF.box_mesh(Vector3(0.01, 0.85, 0.01)), Transform3D(bx, top * 0.5), gold])
		P.append([MF.box_mesh(Vector3(0.025, 0.12, 0.025)), Transform3D(bx, top + bx * Vector3(0, 0.05, 0)), head])
	return ValleyTown.merge_parts(P)


# ============================================================ acampamento de bandidos
func _build_camp() -> void:
	var c: Vector2 = Terrain.SITES["camp"]
	var y := terrain.get_height(c.x, c.y)
	var center := Vector3(c.x, y, c.y)
	# fogueira
	_campfire(center)
	# barracas
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		var tp := center + Vector3(cos(a), 0, sin(a)) * 11.0
		tp.y = terrain.get_height(tp.x, tp.z)
		_tent(tp, a + PI * 0.5)
	# caixotes, carroça e torre de vigia
	_wagon(self, center + Vector3(-16, terrain.get_height(c.x - 16, c.y + 6) - y, 6), 0.4)
	for i in 8:
		var cp := center + Vector3(rng.randf_range(-14, 14), 0, rng.randf_range(-14, 14))
		if Vector2(cp.x - c.x, cp.z - c.y).length() < 5.0:
			continue
		cp.y = terrain.get_height(cp.x, cp.z)
		if i % 2 == 0:
			_crate(self, cp, 0.9)
		else:
			_barrel(self, cp)
	var tw := center + Vector3(18, 0, -12)
	tw.y = terrain.get_height(tw.x, tw.z)
	var tn := _node(tw)
	var tb := _body(tn)
	for sx in [-1.2, 1.2]:
		for sz in [-1.2, 1.2]:
			MF.add_box(tn, Vector3(0.2, 6.0, 0.2), Vector3(sx, 3.0, sz), m_weathered)
	MF.add_box(tn, Vector3(3.0, 0.2, 3.0), Vector3(0, 6.0, 0), m_weathered)
	MF.add_collision_box(tb, Vector3(3.0, 0.3, 3.0), Vector3(0, 6.0, 0))
	for sx in [-1.2, 1.2]:
		for sz in [-1.2, 1.2]:
			MF.add_collision_box(tb, Vector3(0.3, 6.0, 0.3), Vector3(sx, 3.0, sz))
	for s in 4:
		var a2 := s * PI * 0.5
		MF.add_box(tn, Vector3(3.0, 0.9, 0.08), Vector3(cos(a2) * 1.5, 6.55, sin(a2) * 1.5), m_weathered, Vector3(0, a2 + PI * 0.5, 0))
	# baú do tesouro da gangue
	var chest := center + Vector3(0, 0, -13.5)
	chest.y = terrain.get_height(chest.x, chest.z)
	var ch := _node(chest)
	MF.add_box(ch, Vector3(1.1, 0.6, 0.7), Vector3(0, 0.3, 0), m_dark)
	MF.add_box(ch, Vector3(1.12, 0.08, 0.72), Vector3(0, 0.45, 0), m_iron)
	MF.add_cyl(ch, 0.35, 0.35, 1.1, Vector3(0, 0.6, 0), m_dark, Vector3(0, 0, PI / 2), 10).scale = Vector3(1, 1, 0.6)
	points["camp_chest"] = chest
	points["camp"] = center
	# posições de bandidos
	for i in 7:
		var a3 := TAU * i / 7.0
		var bp := center + Vector3(cos(a3), 0, sin(a3)) * rng.randf_range(4.5, 9.0)
		bp.y = terrain.get_height(bp.x, bp.z)
		camp_spawns.append(bp)
	camp_spawns.append(tw + Vector3(0, 6.2, 0))


func _campfire(p: Vector3) -> void:
	var n := _node(p)
	for i in 8:
		var a := TAU * i / 8.0
		MF.add_mesh(n, MF.rock_mesh(900 + i, 0.25, 0.7, 8), Vector3(cos(a), 0.05, sin(a)) * 0.7, MF.rock_mat(1))
	for i in 4:
		MF.add_cyl(n, 0.07, 0.07, 1.1, Vector3(0, 0.15, 0), m_dark, Vector3(PI / 2, i * PI / 4, 0), 6)
	var fire := GPUParticles3D.new()
	fire.amount = 40
	fire.lifetime = 0.8
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 15.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, 0.8, 0)
	pm.scale_min = 0.3
	pm.scale_max = 0.6
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.25
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.8, 0.3, 1.0))
	grad.set_color(1, Color(0.6, 0.1, 0.0, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	fire.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.7)
	var fm := StandardMaterial3D.new()
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.vertex_color_use_as_albedo = true
	fm.albedo_texture = _radial_tex()
	q.material = fm
	fire.draw_pass_1 = q
	fire.position = Vector3(0, 0.3, 0)
	n.add_child(fire)
	var l := OmniLight3D.new()
	l.position = Vector3(0, 1.0, 0)
	l.light_color = Color(1.0, 0.55, 0.2)
	l.light_energy = 3.0
	l.omni_range = 14.0
	l.shadow_enabled = true
	l.add_to_group("flicker")
	n.add_child(l)
	var snd := AudioStreamPlayer3D.new()
	snd.set_meta("loop_name", "fire_loop")
	snd.unit_size = 4.0
	snd.max_distance = 40.0
	snd.add_to_group("ambient_emitters")
	n.add_child(snd)


static var _radial: GradientTexture2D
func _radial_tex() -> GradientTexture2D:
	if _radial:
		return _radial
	_radial = GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	_radial.gradient = g
	_radial.fill = GradientTexture2D.FILL_RADIAL
	_radial.fill_from = Vector2(0.5, 0.5)
	_radial.fill_to = Vector2(1.0, 0.5)
	_radial.width = 64
	_radial.height = 64
	return _radial


func _tent(p: Vector3, rot: float) -> void:
	var n := _node(p, rot)
	var b := _body(n)
	var cloth := MF.cloth_mat(Color(0.72, 0.66, 0.52).darkened(rng.randf() * 0.2))
	var m := _prism_mesh(3.0, 2.0, 3.6)
	var mi := MF.add_mesh(n, m, Vector3(0, 0, 1.8), cloth)
	mi.name = "tent"
	MF.add_collision_box(b, Vector3(3.0, 1.6, 3.6), Vector3(0, 0.8, 0))
	MF.add_box(n, Vector3(0.08, 2.2, 0.08), Vector3(0, 1.1, 1.85), m_weathered)
	MF.add_box(n, Vector3(0.08, 2.2, 0.08), Vector3(0, 1.1, -1.85), m_weathered)


# ============================================================ mina
func _build_mine() -> void:
	var c: Vector2 = Terrain.SITES["mine"]
	var y := terrain.get_height(c.x, c.y)
	# grande rochedo com a entrada
	var rock := _node(Vector3(c.x + 22, y - 1.0, c.y + 18))
	var bm := MF.butte_mesh(77, 16.0, 26.0)
	MF.add_mesh(rock, bm, Vector3.ZERO, MF.rock_mat(0))
	var rb := _body(rock)
	var cs := CollisionShape3D.new()
	cs.shape = bm.create_trimesh_shape()
	rb.add_child(cs)
	# entrada da mina (moldura de madeira)
	var ent := _node(Vector3(c.x + 8, y, c.y + 6), atan2(-14.0, -12.0))
	for s in [-1.4, 1.4]:
		MF.add_box(ent, Vector3(0.35, 3.2, 0.35), Vector3(s, 1.6, 0), m_dark)
	MF.add_box(ent, Vector3(3.6, 0.4, 0.4), Vector3(0, 3.3, 0), m_dark)
	MF.add_box(ent, Vector3(2.5, 2.9, 0.2), Vector3(0, 1.45, -0.4), MF.mat(Color(0.02, 0.02, 0.02)))
	_sign(ent, "MINA ESPERANÇA", Vector3(0, 3.8, 0.25), 60)
	# trilhos e vagonete
	var steel := MF.metal_mat(Color(0.3, 0.27, 0.25))
	for i in 8:
		MF.add_box(ent, Vector3(1.4, 0.1, 0.2), Vector3(0, 0.05, 1.0 + i * 0.8), m_dark)
	for s in [-0.45, 0.45]:
		MF.add_box(ent, Vector3(0.06, 0.08, 6.5), Vector3(s, 0.13, 3.8), steel)
	var cart := _node(ent.position + Vector3(0, 0, 0).rotated(Vector3.UP, ent.rotation.y))
	cart.rotation.y = ent.rotation.y
	MF.add_box(cart, Vector3(1.2, 0.8, 1.6), Vector3(0, 0.7, 4.5), MF.metal_mat(Color(0.35, 0.22, 0.14)))
	MF.add_box(cart, Vector3(1.0, 0.3, 1.4), Vector3(0, 1.0, 4.5), MF.mat(Color(0.35, 0.3, 0.28)))
	# barracão
	building(Vector3(c.x - 14, terrain.get_height(c.x - 14, c.y - 4), c.y - 4), 0.5, 8.0, 7.0, 3.2, 0.8, "ESCRITÓRIO", m_weathered, {"sign_size": 70})
	points["mine"] = Vector3(c.x, y, c.y)


# ============================================================ cemitério
func _build_cemetery() -> void:
	var c: Vector2 = Terrain.SITES["cemetery"]
	var y := terrain.get_height(c.x, c.y)
	var a := Vector3(c.x - 14, 0, c.y - 10)
	var b := Vector3(c.x + 14, 0, c.y + 10)
	_fence_line(self, Vector3(a.x, 0, a.z), Vector3(b.x, 0, a.z), 1.0)
	_fence_line(self, Vector3(b.x, 0, a.z), Vector3(b.x, 0, b.z), 1.0)
	_fence_line(self, Vector3(b.x, 0, b.z), Vector3(a.x + 6, 0, b.z), 1.0)
	_fence_line(self, Vector3(a.x, 0, b.z), Vector3(a.x, 0, a.z), 1.0)
	var names := ["J. CARDOSO", "M. FONTES", "\"DOIS DEDOS\"", "E. VIEIRA", "DESCONHECIDO", "T. BRAGA", "R. SALES", "A. LUZ"]
	var k := 0
	for ix in 4:
		for iz in 3:
			var gp := Vector3(c.x - 9 + ix * 6 + rng.randf_range(-0.5, 0.5), 0, c.y - 5 + iz * 5)
			gp.y = terrain.get_height(gp.x, gp.z)
			var gn := _node(gp, rng.randf_range(-0.15, 0.15))
			if (ix + iz) % 2 == 0:
				MF.add_box(gn, Vector3(0.12, 1.3, 0.1), Vector3(0, 0.65, 0), m_weathered, Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.1, 0.1)))
				MF.add_box(gn, Vector3(0.7, 0.12, 0.1), Vector3(0, 0.95, 0), m_weathered)
			else:
				MF.add_box(gn, Vector3(0.7, 0.9, 0.18), Vector3(0, 0.45, 0), m_grave, Vector3(rng.randf_range(-0.1, 0.1), 0, 0))
				var l := _sign(gn, names[k % names.size()], Vector3(0, 0.6, 0.1), 16, Color(0.2, 0.18, 0.16), Color(0, 0, 0, 0))
				l.outline_size = 0
				k += 1
			MF.add_box(gn, Vector3(0.9, 0.18, 1.9), Vector3(0, 0.05, 1.1), MF.mat(Color(0.5, 0.38, 0.28)))
	var tree := MF.add_mesh(self, MF.dead_tree_mesh(1), Vector3(c.x + 10, y, c.y - 7), null)
	tree.scale = Vector3.ONE * 1.4


# ============================================================ mirante
func _build_lookout() -> void:
	var c: Vector2 = Terrain.SITES["lookout"]
	var y := terrain.get_height(c.x, c.y)
	var n := _node(Vector3(c.x, y, c.y), 0.7)
	var b := _body(n)
	var wall := MF.wood_mat(Color(0.35, 0.3, 0.26), Color(0.45, 0.4, 0.35))
	MF.add_box(n, Vector3(6, 3, 0.2), Vector3(0, 1.5, -2.5), wall)
	MF.add_box(n, Vector3(0.2, 3, 5), Vector3(-3, 1.5, 0), wall)
	MF.add_box(n, Vector3(0.2, 2.2, 5), Vector3(3, 1.1, 0), wall, Vector3(0.1, 0, 0.08))
	MF.add_box(n, Vector3(6.4, 0.12, 5.4), Vector3(0.0, 3.1, 0), m_roof, Vector3(0.12, 0, 0.18))
	MF.add_collision_box(b, Vector3(6, 3, 0.2), Vector3(0, 1.5, -2.5))
	MF.add_collision_box(b, Vector3(0.2, 3, 5), Vector3(-3, 1.5, 0))
	_campfire(Vector3(c.x + 6, terrain.get_height(c.x + 6, c.y + 4), c.y + 4))
	points["lookout"] = Vector3(c.x, y, c.y)
