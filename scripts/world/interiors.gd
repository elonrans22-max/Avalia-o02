class_name Interiors
extends RefCounted
## Interiores dos prédios de Pedra Seca: mobília, papel de parede, luz
## própria (janela de dia, lampiões à noite), escadas e andar de cima no
## hotel e na pensão, e os lugares onde os moradores sentam, trabalham,
## comem, rezam e dormem (TownLife.Slot).
## Tudo no espaço local do prédio: frente em z = 0, fundos em z = -d,
## piso em y = Y (0.4). As malhas de cada prédio são juntadas por material.

var Y := 0.4
const UP := 3.5          # piso do andar de cima (acima de Y)

var tb: TownBuilder
var root: Node3D
var body: StaticBody3D
var place: TownLife.Place
var parts: Array = []
var w := 10.0
var d := 10.0
var h := 4.0
var door_x := 0.0
var rng := RandomNumberGenerator.new()

static var _wall_mats := {}
static var M := {}


static func furnish(builder: TownBuilder, r: Node3D, b: StaticBody3D, kind: String, w_: float, d_: float, h_: float, stories: int, door_x_: float, title: String, floor_y := 0.4) -> TownLife.Place:
	var it := Interiors.new()
	it.Y = floor_y
	it.tb = builder
	it.root = r
	it.body = b
	it.w = w_
	it.d = d_
	it.h = h_
	it.door_x = door_x_
	it.rng.seed = hash(title)
	_mats()
	var pl := TownLife.Place.new()
	pl.id = kind
	pl.title = title
	pl.kind = kind
	pl.root = r
	pl.w = w_
	pl.d = d_
	pl.h = h_
	pl.door_out = r.to_global(Vector3(door_x_, floor_y, 2.0))
	pl.door_in = r.to_global(Vector3(door_x_, floor_y, -1.3))
	it.place = pl
	it._shell(stories)
	match kind:
		"bank":
			it._bank()
		"hotel":
			it._hotel()
		"saloon":
			it._saloon()
		"barber":
			it._barber()
		"sheriff":
			it._sheriff()
		"general":
			it._general()
		"guns":
			it._guns()
		"smithy":
			it._smithy()
		"post":
			it._post()
		"doctor":
			it._doctor()
		"undertaker":
			it._undertaker()
		"boarding":
			it._boarding()
		"tailor":
			it._tailor()
		"newspaper":
			it._newspaper()
		"grocery":
			it._grocery()
		"church":
			it._church()
	it._flush()
	TownLife.link_street(pl)
	TownLife.add_place(pl)
	return pl


static func _mats() -> void:
	if not M.is_empty():
		return
	M["dark"] = MF.wood_mat(Color(0.26, 0.18, 0.12), Color(0.36, 0.26, 0.18))
	M["wood"] = MF.wood_mat(Color(0.42, 0.3, 0.19), Color(0.52, 0.38, 0.25), 0, 0.0, Color.BLACK, 0.12)
	M["polish"] = MF.mat(Color(0.3, 0.17, 0.09), 0.3)
	M["oak"] = MF.mat(Color(0.5, 0.36, 0.22), 0.55)
	M["floor"] = MF.wood_mat(Color(0.36, 0.26, 0.17), Color(0.46, 0.35, 0.24), 2, 0.0, Color.BLACK, 0.16)
	M["iron"] = MF.metal_mat(Color(0.12, 0.11, 0.1))
	M["brass"] = MF.metal_mat(Color(0.72, 0.56, 0.28))
	M["steel"] = MF.metal_mat(Color(0.55, 0.55, 0.55))
	M["linen"] = MF.cloth_mat(Color(0.9, 0.88, 0.82))
	M["red"] = MF.cloth_mat(Color(0.5, 0.1, 0.1))
	M["green"] = MF.cloth_mat(Color(0.18, 0.35, 0.2))
	M["blue"] = MF.cloth_mat(Color(0.2, 0.25, 0.42))
	M["leather"] = MF.mat(Color(0.32, 0.16, 0.08), 0.45)
	M["paper"] = MF.mat(Color(0.92, 0.89, 0.8), 0.9)
	var gl := StandardMaterial3D.new()
	gl.albedo_color = Color(0.75, 0.85, 0.85, 0.3)
	gl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gl.roughness = 0.05
	gl.metallic_specular = 0.8
	M["glass"] = gl
	M["bottle_g"] = MF.mat(Color(0.2, 0.38, 0.18), 0.1, 0.2)
	M["bottle_b"] = MF.mat(Color(0.42, 0.24, 0.1), 0.1, 0.2)
	M["white"] = MF.mat(Color(0.88, 0.87, 0.83), 0.6)
	M["china"] = MF.mat(Color(0.93, 0.92, 0.88), 0.25)
	M["food"] = MF.mat(Color(0.55, 0.32, 0.15), 0.7)
	M["bread"] = MF.mat(Color(0.78, 0.55, 0.28), 0.8)
	M["green_veg"] = MF.mat(Color(0.35, 0.55, 0.2), 0.8)
	M["apple"] = MF.mat(Color(0.65, 0.1, 0.08), 0.4)
	M["orange"] = MF.mat(Color(0.88, 0.5, 0.1), 0.5)
	M["potato"] = MF.mat(Color(0.6, 0.45, 0.28), 0.95)
	M["sack"] = MF.cloth_mat(Color(0.72, 0.64, 0.48))
	M["stone"] = MF.masonry_mat(Color(0.78, 0.74, 0.7), 2.4, 0.1)
	M["brick"] = MF.mat(Color(0.5, 0.25, 0.18), 0.95)
	M["coal"] = MF.mat(Color(0.05, 0.04, 0.04), 0.9)
	var ember := StandardMaterial3D.new()
	ember.albedo_color = Color(0.3, 0.08, 0.02)
	ember.emission_enabled = true
	ember.emission = Color(1.0, 0.35, 0.08)
	ember.emission_energy_multiplier = 3.0
	M["ember"] = ember
	var mirror := StandardMaterial3D.new()
	mirror.albedo_color = Color(0.75, 0.78, 0.8)
	mirror.metallic = 1.0
	mirror.roughness = 0.04
	M["mirror"] = mirror
	M["lamp"] = MF.get_lamp_mat()
	M["candle"] = MF.mat(Color(0.95, 0.92, 0.8), 0.5)
	M["gold"] = MF.metal_mat(Color(0.85, 0.68, 0.3))
	M["safe"] = MF.mat(Color(0.12, 0.2, 0.15), 0.4, 0.5)
	M["felt"] = MF.cloth_mat(Color(0.1, 0.32, 0.18))
	M["velvet"] = MF.cloth_mat(Color(0.42, 0.06, 0.08))
	M["black"] = MF.mat(Color(0.05, 0.05, 0.05), 0.5)


## Papel de parede listrado com florzinhas (textura gerada).
static func wallpaper(a: Color, b: Color) -> StandardMaterial3D:
	var key := a.to_html() + b.to_html()
	if _wall_mats.has(key):
		return _wall_mats[key]
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	var nz := FastNoiseLite.new()
	nz.frequency = 0.15
	for y in 64:
		for x in 64:
			var stripe := 1.0 if (x % 32) < 13 else 0.0
			var c := a.lerp(b, stripe * 0.6)
			# motivo: losango pequeno no meio da faixa clara
			var mx := absf(float(x % 32) - 22.5)
			var my := absf(float(y % 16) - 8.0)
			if mx + my < 3.5 and stripe < 0.5:
				c = b.darkened(0.15)
			c = c.darkened(0.06 * (nz.get_noise_2d(x, y) * 0.5 + 0.5))
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.62, 0.62, 0.62)
	m.roughness = 0.9
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_wall_mats[key] = m
	return m


# ------------------------------------------------------------ primitivas
func box(sz: Vector3, p: Vector3, m: Material, rot := Vector3.ZERO, col := false) -> void:
	parts.append([MF.box_mesh(sz), MF.xf(p + Vector3(0, Y, 0), rot), m])
	if col:
		MF.add_collision_box(body, sz, p + Vector3(0, Y, 0), rot)


func cyl(rt: float, rb: float, hh: float, p: Vector3, m: Material, rot := Vector3.ZERO, seg := 10) -> void:
	parts.append([MF.cyl_mesh(rt, rb, hh, seg), MF.xf(p + Vector3(0, Y, 0), rot), m])


func sph(r: float, p: Vector3, m: Material, scl := Vector3.ONE, seg := 8) -> void:
	parts.append([MF.sphere_mesh(r, seg), MF.xf(p + Vector3(0, Y, 0), Vector3.ZERO, scl), m])


func col(sz: Vector3, p: Vector3, rot := Vector3.ZERO) -> void:
	MF.add_collision_box(body, sz, p + Vector3(0, Y, 0), rot)


func _flush() -> void:
	if parts.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.mesh = ValleyTown.merge_parts(parts)
	mi.name = "Interior"
	mi.visibility_range_end = 75.0
	mi.visibility_range_end_margin = 8.0
	root.add_child(mi)
	parts.clear()


## Lugar para um morador (posição local com y a partir do piso).
func slot(tag: String, p: Vector3, yaw: float, act: int, via := []) -> TownLife.Slot:
	var s := TownLife.Slot.new()
	s.tag = tag
	s.pos = root.to_global(p + Vector3(0, Y, 0))
	s.yaw = yaw + root.global_rotation.y
	s.act = act
	for v: Vector3 in via:
		s.via.append(root.to_global(v + Vector3(0, Y, 0)))
	s.place = place
	place.slots.append(s)
	return s


## Ângulo do modelo para olhar na direção (x, z) local.
static func face(dx: float, dz: float) -> float:
	return atan2(-dx, -dz)


func light(p: Vector3, day := 0.5, night := 1.6, rng_ := 9.0, color := Color(1.0, 0.7, 0.42)) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p + Vector3(0, Y, 0)
	l.light_color = color
	l.omni_range = rng_
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	l.light_specular = 0.3
	l.set_meta("day_energy", day)
	l.set_meta("night_energy", night)
	l.light_energy = night
	l.add_to_group("interior_lights")
	root.add_child(l)
	place.lights.append(l)
	return l


# ------------------------------------------------------------ casca
## Papel de parede, rodapé alto de madeira, sanca e luz geral.
func _shell(stories: int) -> void:
	var pal := [[Color(0.62, 0.5, 0.38), Color(0.72, 0.62, 0.48)], [Color(0.42, 0.5, 0.42), Color(0.55, 0.6, 0.5)],
		[Color(0.55, 0.32, 0.3), Color(0.66, 0.45, 0.4)], [Color(0.4, 0.45, 0.55), Color(0.55, 0.58, 0.62)],
		[Color(0.66, 0.6, 0.45), Color(0.78, 0.72, 0.58)]]
	var pc: Array = pal[rng.randi() % pal.size()]
	var wp: Material = wallpaper(pc[0], pc[1]) if place.kind != "church" else MF.mat(Color(0.88, 0.86, 0.8), 0.95)
	var t := 0.25
	var top := h if stories == 1 else UP - 0.2
	var levels := [[0.0, top]]
	if stories > 1:
		levels.append([UP, h - UP])
	for lv: Array in levels:
		var y0: float = lv[0]
		var hh: float = lv[1]
		var lin := 0.02
		# fundos
		box(Vector3(w - t * 2, hh - 1.0, lin), Vector3(0, y0 + 1.0 + (hh - 1.0) * 0.5, -d + t + lin * 0.5), wp)
		box(Vector3(w - t * 2, 1.0, 0.04), Vector3(0, y0 + 0.5, -d + t + 0.02), M["dark"])
		box(Vector3(w - t * 2, 0.07, 0.07), Vector3(0, y0 + 1.0, -d + t + 0.04), M["wood"])
		for s: float in [-1.0, 1.0]:
			var x := s * (w * 0.5 - t - lin * 0.5)
			box(Vector3(lin, hh - 1.0, d - t * 2), Vector3(x, y0 + 1.0 + (hh - 1.0) * 0.5, -d * 0.5), wp)
			box(Vector3(0.04, 1.0, d - t * 2), Vector3(s * (w * 0.5 - t - 0.02), y0 + 0.5, -d * 0.5), M["dark"])
			box(Vector3(0.07, 0.07, d - t * 2), Vector3(s * (w * 0.5 - t - 0.04), y0 + 1.0, -d * 0.5), M["wood"])
		# sanca
		box(Vector3(w - t * 2, 0.12, 0.12), Vector3(0, y0 + hh - 0.06, -d + t + 0.06), M["wood"])
		# frente por dentro: rodapé dos dois lados da porta
		var gap := 2.4 if place.kind == "saloon" else 1.5
		var segs := [[-w * 0.5 + t, door_x - gap * 0.5], [door_x + gap * 0.5, w * 0.5 - t]]
		for sg: Array in segs:
			var a: float = sg[0]
			var b: float = sg[1]
			if b - a > 0.2 and y0 == 0.0:
				box(Vector3(b - a, 0.9, 0.04), Vector3((a + b) * 0.5, y0 + 0.45, -t - 0.02), M["dark"])
	# luz geral
	var ly := minf(h, UP if stories > 1 else h) - 0.5
	light(Vector3(0, ly, -d * 0.5), 0.55, 1.5, maxf(w, d) * 0.85)
	if stories > 1:
		light(Vector3(0, h - 0.6, -d * 0.5), 0.45, 1.3, maxf(w, d) * 0.8)
		_upper_floor()


## Laje do andar de cima com o vão da escada (escada no lado esquerdo).
func _upper_floor() -> void:
	var t := 0.25
	var sw := 1.25                 # largura da escada
	var x0 := -w * 0.5 + t         # parede esquerda
	var z_bot := -2.8              # pé da escada
	var z_top := z_bot - 6.6       # topo (6.6 m de corrida para 3.5 m de altura)
	var slab_y := UP - 0.1
	# laje inteira menos a faixa da escada
	var rw := w - t * 2 - sw
	box(Vector3(rw, 0.2, d - t * 2), Vector3(x0 + sw + rw * 0.5, slab_y, -d * 0.5), M["floor"], Vector3.ZERO, true)
	# faixa da escada: patamar no fundo e parte da frente
	var land := d - t + z_top
	box(Vector3(sw, 0.2, land), Vector3(x0 + sw * 0.5, slab_y, (z_top + (-d + t)) * 0.5), M["floor"], Vector3.ZERO, true)
	box(Vector3(sw, 0.2, -z_bot - t), Vector3(x0 + sw * 0.5, slab_y, (z_bot - t) * 0.5), M["floor"], Vector3.ZERO, true)
	# escada: degraus, corrimão e rampa de colisão
	var n := 16
	var run := (z_bot - z_top) / n
	var rise := UP / n
	for i in n:
		var z := z_bot - (i + 0.5) * run
		box(Vector3(sw, rise * (i + 1), run), Vector3(x0 + sw * 0.5, rise * (i + 1) * 0.5, z), M["wood"])
		box(Vector3(sw + 0.02, 0.03, run + 0.03), Vector3(x0 + sw * 0.5, rise * (i + 1), z), M["floor"])
	var L := Vector2(z_bot - z_top, UP).length()
	col(Vector3(sw, 0.1, L), Vector3(x0 + sw * 0.5, UP * 0.5 - 0.05, (z_bot + z_top) * 0.5), Vector3(atan2(UP, z_bot - z_top), 0, 0))
	# corrimão com balaústres
	var hx := x0 + sw
	for i in n + 1:
		var z := z_bot - i * run
		box(Vector3(0.04, 0.9, 0.04), Vector3(hx, rise * i + 0.45, z), M["wood"])
	box(Vector3(0.07, 0.06, L + 0.1), Vector3(hx, UP * 0.5 + 0.9, (z_bot + z_top) * 0.5), M["polish"], Vector3(atan2(UP, z_bot - z_top), 0, 0))
	# guarda-corpo no andar de cima, ao lado do vão
	for i in 14:
		var z2 := z_bot - 0.1 - i * (z_bot - z_top - 0.2) / 13.0
		box(Vector3(0.04, 0.9, 0.04), Vector3(hx, UP + 0.45, z2), M["wood"])
	box(Vector3(0.07, 0.06, z_bot - z_top), Vector3(hx, UP + 0.92, (z_bot + z_top) * 0.5), M["polish"])
	col(Vector3(0.1, 1.0, z_bot - z_top), Vector3(hx, UP + 0.5, (z_bot + z_top) * 0.5))


## Pontos do caminho até o andar de cima (do saguão ao corredor).
func stairs_via() -> Array:
	var x := -w * 0.5 + 0.25 + 0.62
	return [Vector3(x + 0.4, 0, -1.8), Vector3(x, 0, -2.4), Vector3(x, UP, -9.6), Vector3(-w * 0.5 + 2.2, UP, -9.9)]


# ------------------------------------------------------------ mobília comum
func chair(p: Vector3, yaw: float, m: Material = null, arm := false) -> void:
	var mm: Material = m if m else M["wood"]
	var b := Basis(Vector3.UP, yaw)
	box(Vector3(0.44, 0.05, 0.42), p + Vector3(0, 0.46, 0), mm, Vector3(0, yaw, 0))
	box(Vector3(0.44, 0.55, 0.04), p + b * Vector3(0, 0.76, 0.2), mm, Vector3(-0.08, yaw, 0))
	for lx: float in [-0.19, 0.19]:
		for lz: float in [-0.18, 0.18]:
			box(Vector3(0.04, 0.46, 0.04), p + b * Vector3(lx, 0.23, lz), mm, Vector3(0, yaw, 0))
	if arm:
		for lx: float in [-0.24, 0.24]:
			box(Vector3(0.05, 0.05, 0.42), p + b * Vector3(lx, 0.68, 0.0), mm, Vector3(0, yaw, 0))


func table(p: Vector3, sx: float, sz: float, m: Material = null, cloth := false) -> void:
	var mm: Material = m if m else M["wood"]
	box(Vector3(sx, 0.05, sz), p + Vector3(0, 0.775, 0), mm)
	if cloth:
		box(Vector3(sx + 0.12, 0.012, sz + 0.12), p + Vector3(0, 0.806, 0), M["linen"])
		box(Vector3(sx + 0.13, 0.25, 0.01), p + Vector3(0, 0.69, sz * 0.5 + 0.065), M["linen"])
		box(Vector3(sx + 0.13, 0.25, 0.01), p + Vector3(0, 0.69, -sz * 0.5 - 0.065), M["linen"])
	for lx: float in [-1.0, 1.0]:
		for lz: float in [-1.0, 1.0]:
			box(Vector3(0.06, 0.75, 0.06), p + Vector3(lx * (sx * 0.5 - 0.06), 0.375, lz * (sz * 0.5 - 0.06)), mm)
	col(Vector3(sx, 0.8, sz), p + Vector3(0, 0.4, 0))


## Prato com comida, copo e talheres sobre a mesa (topo em 0.8).
func place_setting(p: Vector3, yaw: float, food := true) -> void:
	var b := Basis(Vector3.UP, yaw)
	cyl(0.12, 0.1, 0.02, p + Vector3(0, 0.815, 0), M["china"], Vector3.ZERO, 14)
	if food:
		sph(0.06, p + b * Vector3(-0.03, 0.83, 0.0), M["food"], Vector3(1.2, 0.5, 1.0))
		sph(0.035, p + b * Vector3(0.05, 0.83, 0.03), M["green_veg"], Vector3(1, 0.6, 1))
		box(Vector3(0.06, 0.03, 0.04), p + b * Vector3(0.04, 0.835, -0.04), M["bread"], Vector3(0, yaw, 0))
	box(Vector3(0.015, 0.005, 0.16), p + b * Vector3(-0.15, 0.81, 0), M["steel"], Vector3(0, yaw, 0))
	box(Vector3(0.015, 0.005, 0.16), p + b * Vector3(0.15, 0.81, 0), M["steel"], Vector3(0, yaw, 0))
	cyl(0.035, 0.03, 0.1, p + b * Vector3(0.16, 0.86, -0.14), M["glass"], Vector3.ZERO, 8)


func counter(p: Vector3, length: float, depth: float, height: float, yaw := 0.0, top: Material = null) -> void:
	var b := Basis(Vector3.UP, yaw)
	box(Vector3(length, height - 0.05, depth), p + Vector3(0, (height - 0.05) * 0.5, 0), M["dark"], Vector3(0, yaw, 0))
	box(Vector3(length + 0.08, 0.05, depth + 0.1), p + Vector3(0, height - 0.025, 0), top if top else M["polish"], Vector3(0, yaw, 0))
	# painéis na frente
	var n := maxi(1, int(length / 0.9))
	for i in n:
		var x := -length * 0.5 + (i + 0.5) * length / n
		box(Vector3(length / n - 0.12, height - 0.3, 0.02), p + b * Vector3(x, (height - 0.05) * 0.5, depth * 0.5 + 0.01), M["wood"], Vector3(0, yaw, 0))
	col(Vector3(length, height, depth), p + Vector3(0, height * 0.5, 0), Vector3(0, yaw, 0))


## Estante encostada na parede, com prateleiras cheias.
func shelf(p: Vector3, length: float, height: float, yaw := 0.0, goods := "general") -> void:
	var b := Basis(Vector3.UP, yaw)
	var dep := 0.4
	box(Vector3(length, height, 0.03), p + b * Vector3(0, height * 0.5, -dep * 0.5 + 0.015), M["dark"], Vector3(0, yaw, 0))
	for s: float in [-1.0, 1.0]:
		box(Vector3(0.04, height, dep), p + b * Vector3(s * length * 0.5, height * 0.5, 0), M["dark"], Vector3(0, yaw, 0))
	var rows := int(height / 0.45)
	for i in rows + 1:
		var y := 0.1 + i * (height - 0.15) / rows
		box(Vector3(length, 0.03, dep), p + b * Vector3(0, y, 0), M["wood"], Vector3(0, yaw, 0))
		if i == rows:
			break
		_goods(p, b, yaw, length, y + 0.015, dep, goods)
	col(Vector3(length, height, dep), p + Vector3(0, height * 0.5, 0), Vector3(0, yaw, 0))


func _goods(p: Vector3, b: Basis, yaw: float, length: float, y: float, dep: float, kind: String) -> void:
	var x := -length * 0.5 + 0.08
	while x < length * 0.5 - 0.1:
		var r := rng.randf()
		match kind:
			"bottles":
				var m: Material = M["bottle_g"] if r < 0.4 else (M["bottle_b"] if r < 0.8 else M["glass"])
				cyl(0.035, 0.04, 0.24, p + b * Vector3(x, y + 0.12, 0.0), m, Vector3.ZERO, 7)
				cyl(0.012, 0.015, 0.07, p + b * Vector3(x, y + 0.27, 0.0), m, Vector3.ZERO, 5)
				x += 0.1
			"cloth":
				var cc := Color.from_hsv(float(rng.randi() % 8) / 8.0, 0.2 + 0.2 * (rng.randi() % 3), 0.4 + 0.2 * (rng.randi() % 3))
				box(Vector3(0.3, 0.12, dep * 0.8), p + b * Vector3(x + 0.15, y + 0.06, 0.0), MF.cloth_mat(cc), Vector3(0, yaw, 0))
				x += 0.34
			"boxes":
				var bc := Color(0.7, 0.62, 0.45).lerp(Color(0.45, 0.32, 0.2), float(rng.randi() % 4) / 3.0)
				var bs := Vector3(rng.randf_range(0.12, 0.3), rng.randf_range(0.1, 0.3), dep * 0.75)
				box(bs, p + b * Vector3(x + bs.x * 0.5, y + bs.y * 0.5, 0.0), MF.mat(bc, 0.9), Vector3(0, yaw, 0))
				x += bs.x + 0.03
			"letters":
				box(Vector3(0.2, 0.05, dep * 0.6), p + b * Vector3(x + 0.1, y + 0.025, 0.05), M["paper"], Vector3(0, yaw, 0))
				x += 0.25
			_:
				# armazém: latas, potes, caixas e sacos
				if r < 0.4:
					var cm := MF.mat(Color.from_hsv(float(rng.randi() % 10) / 10.0, 0.5, 0.6), 0.5, 0.3)
					for k in 3:
						cyl(0.04, 0.04, 0.11, p + b * Vector3(x + k * 0.085, y + 0.055, -0.05), cm, Vector3.ZERO, 8)
					x += 0.28
				elif r < 0.65:
					cyl(0.06, 0.06, 0.18, p + b * Vector3(x + 0.06, y + 0.09, 0.0), M["glass"], Vector3.ZERO, 8)
					cyl(0.063, 0.063, 0.03, p + b * Vector3(x + 0.06, y + 0.19, 0.0), M["iron"], Vector3.ZERO, 8)
					x += 0.15
				else:
					var bs2 := Vector3(rng.randf_range(0.15, 0.28), rng.randf_range(0.12, 0.25), 0.25)
					box(bs2, p + b * Vector3(x + bs2.x * 0.5, y + bs2.y * 0.5, 0.0), MF.mat(Color(0.75, 0.66, 0.5).lerp(Color(0.55, 0.2, 0.15), float(rng.randi() % 4) / 6.0), 0.9), Vector3(0, yaw, 0))
					x += bs2.x + 0.03


func bed(p: Vector3, yaw: float, wide := false) -> TownLife.Slot:
	var b := Basis(Vector3.UP, yaw)
	var bw := 1.35 if wide else 0.95
	box(Vector3(bw, 0.28, 2.0), p + Vector3(0, 0.3, 0), M["wood"], Vector3(0, yaw, 0))
	box(Vector3(bw - 0.06, 0.16, 1.94), p + Vector3(0, 0.52, 0), M["linen"], Vector3(0, yaw, 0))
	# coberta e travesseiro
	box(Vector3(bw + 0.04, 0.05, 1.25), p + b * Vector3(0, 0.6, -0.33), MF.cloth_mat(Color.from_hsv(float(rng.randi() % 8) / 8.0, 0.45, 0.55)), Vector3(0, yaw, 0))
	box(Vector3(bw - 0.25, 0.1, 0.35), p + b * Vector3(0, 0.65, 0.78), M["white"], Vector3(0, yaw, 0))
	# cabeceira e pés
	box(Vector3(bw + 0.1, 1.1, 0.07), p + b * Vector3(0, 0.55, 1.02), M["polish"], Vector3(0, yaw, 0))
	box(Vector3(bw + 0.1, 0.7, 0.07), p + b * Vector3(0, 0.35, -1.02), M["polish"], Vector3(0, yaw, 0))
	col(Vector3(bw, 0.6, 2.0), p + Vector3(0, 0.3, 0), Vector3(0, yaw, 0))
	return slot("bed", p + b * Vector3(0, 0.58, 0.08), yaw, HumanRig.Act.LIE)


func lamp_table(p: Vector3) -> void:
	cyl(0.07, 0.09, 0.05, p, M["brass"])
	cyl(0.012, 0.012, 0.22, p + Vector3(0, 0.13, 0), M["brass"])
	cyl(0.05, 0.05, 0.12, p + Vector3(0, 0.29, 0), M["lamp"], Vector3.ZERO, 8)
	cyl(0.03, 0.05, 0.12, p + Vector3(0, 0.4, 0), M["glass"], Vector3.ZERO, 8)


func chandelier(p: Vector3, arms := 6) -> void:
	cyl(0.012, 0.012, 0.9, p + Vector3(0, 0.45, 0), M["iron"])
	cyl(0.5, 0.5, 0.05, p, M["iron"], Vector3.ZERO, 16)
	for k in arms:
		var a := k * TAU / arms
		box(Vector3(0.07, 0.14, 0.07), p + Vector3(cos(a) * 0.46, 0.1, sin(a) * 0.46), M["lamp"])


func rug(p: Vector3, sx: float, sz: float, c: Color) -> void:
	box(Vector3(sx, 0.012, sz), p + Vector3(0, 0.006, 0), MF.cloth_mat(c))
	box(Vector3(sx - 0.3, 0.013, sz - 0.3), p + Vector3(0, 0.007, 0), MF.cloth_mat(c.lightened(0.25)))
	box(Vector3(sx - 0.45, 0.014, sz - 0.45), p + Vector3(0, 0.008, 0), MF.cloth_mat(c))


func stove(p: Vector3, yaw := 0.0, big := false) -> void:
	var b := Basis(Vector3.UP, yaw)
	if big:
		box(Vector3(1.4, 0.8, 0.75), p + Vector3(0, 0.45, 0), M["iron"], Vector3(0, yaw, 0))
		box(Vector3(1.5, 0.05, 0.82), p + Vector3(0, 0.86, 0), M["iron"], Vector3(0, yaw, 0))
		for i in 4:
			cyl(0.11, 0.11, 0.015, p + b * Vector3(-0.45 + i * 0.3, 0.89, 0.05), M["black"], Vector3.ZERO, 12)
		box(Vector3(0.5, 0.35, 0.03), p + b * Vector3(-0.3, 0.45, 0.39), M["ember"], Vector3(0, yaw, 0))
		cyl(0.09, 0.09, 2.6, p + b * Vector3(0.5, 2.1, -0.25), M["iron"])
		col(Vector3(1.5, 0.9, 0.82), p + Vector3(0, 0.45, 0), Vector3(0, yaw, 0))
		# panelas
		cyl(0.15, 0.13, 0.18, p + b * Vector3(-0.15, 0.99, 0.05), M["steel"], Vector3.ZERO, 12)
		cyl(0.18, 0.16, 0.08, p + b * Vector3(0.35, 0.93, 0.05), M["iron"], Vector3.ZERO, 12)
	else:
		cyl(0.3, 0.28, 0.75, p + Vector3(0, 0.5, 0), M["iron"], Vector3.ZERO, 12)
		cyl(0.33, 0.33, 0.06, p + Vector3(0, 0.9, 0), M["iron"], Vector3.ZERO, 12)
		for k in 3:
			var a := k * TAU / 3.0
			box(Vector3(0.05, 0.2, 0.05), p + Vector3(cos(a) * 0.22, 0.08, sin(a) * 0.22), M["iron"])
		box(Vector3(0.2, 0.14, 0.02), p + b * Vector3(0, 0.45, 0.3), M["ember"], Vector3(0, yaw, 0))
		cyl(0.07, 0.07, h - 1.0, p + Vector3(0, 0.9 + (h - 1.0) * 0.5, 0), M["iron"])
		col(Vector3(0.6, 0.9, 0.6), p + Vector3(0, 0.45, 0))


func frame(p: Vector3, sz: Vector2, yaw: float, c: Color) -> void:
	var b := Basis(Vector3.UP, yaw)
	box(Vector3(sz.x + 0.1, sz.y + 0.1, 0.03), p, M["polish"], Vector3(0, yaw, 0))
	box(Vector3(sz.x, sz.y, 0.01), p + b * Vector3(0, 0, 0.02), MF.mat(c, 0.8), Vector3(0, yaw, 0))


func barrel(p: Vector3) -> void:
	cyl(0.3, 0.3, 0.85, p + Vector3(0, 0.425, 0), MF.wood_mat(Color(0.4, 0.27, 0.16), Color(0.48, 0.33, 0.2), 1, 0.0, Color.BLACK, 0.12), Vector3.ZERO, 14)
	for y: float in [0.12, 0.72]:
		cyl(0.32, 0.32, 0.04, p + Vector3(0, y, 0), M["iron"], Vector3.ZERO, 14)
	col(Vector3(0.6, 0.85, 0.6), p + Vector3(0, 0.425, 0))


func sack(p: Vector3, rot := 0.0) -> void:
	sph(0.28, p + Vector3(0, 0.3, 0), M["sack"], Vector3(1.0, 1.25, 0.8))
	sph(0.12, p + Vector3(0, 0.66, 0), M["sack"], Vector3(1, 0.7, 1))


func wardrobe(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	box(Vector3(1.1, 2.0, 0.55), p + Vector3(0, 1.0, 0), M["polish"], Vector3(0, yaw, 0), true)
	box(Vector3(1.2, 0.08, 0.6), p + Vector3(0, 2.04, 0), M["polish"], Vector3(0, yaw, 0))
	for s: float in [-1.0, 1.0]:
		box(Vector3(0.48, 1.7, 0.02), p + b * Vector3(s * 0.26, 1.02, 0.285), M["wood"], Vector3(0, yaw, 0))
		sph(0.02, p + b * Vector3(s * 0.05, 1.05, 0.3), M["brass"])


func washstand(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	box(Vector3(0.7, 0.8, 0.45), p + Vector3(0, 0.4, 0), M["polish"], Vector3(0, yaw, 0), true)
	cyl(0.2, 0.12, 0.1, p + b * Vector3(0, 0.85, 0), M["china"], Vector3.ZERO, 14)
	cyl(0.06, 0.09, 0.25, p + b * Vector3(0.22, 0.92, -0.05), M["china"], Vector3.ZERO, 10)
	box(Vector3(0.45, 0.6, 0.03), p + b * Vector3(0, 1.45, -0.2), M["mirror"], Vector3(0, yaw, 0))
	box(Vector3(0.5, 0.65, 0.02), p + b * Vector3(0, 1.45, -0.215), M["polish"], Vector3(0, yaw, 0))


func bathtub(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	parts.append([MF.cyl_mesh(0.42, 0.36, 0.55, 18), MF.xf(p + Vector3(0, Y + 0.45, 0), Vector3(0, yaw, 0), Vector3(1.0, 1.0, 2.1)), M["china"]])
	parts.append([MF.cyl_mesh(0.37, 0.37, 0.02, 18), MF.xf(p + Vector3(0, Y + 0.66, 0), Vector3(0, yaw, 0), Vector3(1.0, 1.0, 2.1)), MF.mat(Color(0.45, 0.55, 0.55), 0.05, 0.1)])
	for lx: float in [-0.28, 0.28]:
		for lz: float in [-0.65, 0.65]:
			sph(0.06, p + b * Vector3(lx, 0.1, lz), M["brass"])
	col(Vector3(0.84, 0.75, 1.8), p + Vector3(0, 0.37, 0), Vector3(0, yaw, 0))


func window_back(x: float, y: float, upper := false) -> void:
	# janela na parede dos fundos (luz do dia entra por ela)
	var z := -d + 0.27
	var yy := y + (UP if upper else 0.0)
	box(Vector3(1.0, 1.4, 0.02), Vector3(x, yy, z), MF.get_window_in_mat())
	box(Vector3(1.2, 0.1, 0.12), Vector3(x, yy + 0.75, z + 0.04), M["wood"])
	box(Vector3(1.25, 0.08, 0.2), Vector3(x, yy - 0.75, z + 0.08), M["wood"])
	box(Vector3(0.04, 1.4, 0.04), Vector3(x, yy, z + 0.02), M["wood"])
	box(Vector3(1.0, 0.04, 0.04), Vector3(x, yy + 0.1, z + 0.02), M["wood"])
	# cortinas
	for s: float in [-1.0, 1.0]:
		box(Vector3(0.28, 1.6, 0.05), Vector3(x + s * 0.62, yy - 0.05, z + 0.1), M["velvet"] if rng.randf() < 0.5 else M["linen"])
	parts.append([MF.box_mesh(Vector3(1.0, 1.4, 0.02)), MF.xf(Vector3(x, yy + Y, -d - 0.005)), MF.get_window_mat()])


# ============================================================ prédios
func _bank() -> void:
	var cz := -6.6
	# balcão com grade de latão e dois guichês, portinhola na direita
	counter(Vector3(-1.4, 0, cz), w - 3.6, 0.7, 1.05)
	for i in 23:
		var x := -w * 0.5 + 0.45 + i * 0.36
		if x > w * 0.5 - 2.3:
			break
		if absf(x + 3.0) < 0.35 or absf(x - 1.2) < 0.35:
			continue
		cyl(0.012, 0.012, 1.1, Vector3(x, 1.6, cz), M["brass"], Vector3.ZERO, 5)
	box(Vector3(w - 3.6, 0.05, 0.05), Vector3(-1.4, 2.15, cz), M["brass"])
	box(Vector3(w - 3.6, 0.3, 0.06), Vector3(-1.4, 2.32, cz), M["polish"])
	for gx: float in [-3.0, 1.2]:
		box(Vector3(0.65, 0.04, 0.3), Vector3(gx, 1.1, cz + 0.25), M["polish"])
		tb._sign(root, "CAIXA", Vector3(gx, Y + 2.32, cz + 0.05), 40, Color(0.95, 0.85, 0.5))
	# cofre nos fundos
	var sz := -d + 1.0
	box(Vector3(1.7, 2.1, 1.2), Vector3(0, 1.05, sz), M["safe"], Vector3.ZERO, true)
	box(Vector3(1.4, 1.8, 0.04), Vector3(0, 1.05, sz + 0.62), M["safe"])
	box(Vector3(1.5, 0.06, 0.05), Vector3(0, 1.98, sz + 0.62), M["gold"])
	cyl(0.14, 0.14, 0.05, Vector3(0.2, 1.15, sz + 0.65), M["gold"], Vector3(PI / 2, 0, 0), 16)
	box(Vector3(0.05, 0.4, 0.05), Vector3(-0.4, 1.0, sz + 0.66), M["gold"], Vector3(0, 0, 0.3))
	tb._sign(root, "COFRE", Vector3(0, Y + 1.75, sz + 0.65), 36, Color(0.95, 0.85, 0.5))
	# mesa do gerente e arquivo
	table(Vector3(-3.6, 0, -10.0), 1.5, 0.8, M["polish"])
	chair(Vector3(-3.6, 0, -10.7), face(0, 1), M["leather"], true)
	lamp_table(Vector3(-3.2, 0.8, -10.0))
	box(Vector3(0.4, 0.02, 0.3), Vector3(-3.8, 0.81, -9.9), M["paper"], Vector3(0, 0.2, 0))
	box(Vector3(0.8, 1.4, 0.5), Vector3(-w * 0.5 + 0.7, 0.7, -12.3), M["polish"], Vector3.ZERO, true)
	box(Vector3(0.8, 1.4, 0.5), Vector3(3.6, 0.7, -d + 0.55), M["polish"], Vector3.ZERO, true)
	# saguão: banco de espera, tapete, relógio, retrato
	rug(Vector3(0, 0, -3.5), 3.0, 4.0, Color(0.4, 0.12, 0.1))
	box(Vector3(0.45, 0.05, 2.2), Vector3(-w * 0.5 + 0.55, 0.46, -3.4), M["polish"])
	box(Vector3(0.05, 0.5, 2.2), Vector3(-w * 0.5 + 0.33, 0.75, -3.4), M["polish"])
	box(Vector3(0.4, 0.46, 2.1), Vector3(-w * 0.5 + 0.55, 0.23, -3.4), M["dark"])
	box(Vector3(0.5, 1.9, 0.3), Vector3(w * 0.5 - 0.5, 0.95, -2.4), M["polish"], Vector3.ZERO, true)
	cyl(0.16, 0.16, 0.03, Vector3(w * 0.5 - 0.5, 1.6, -2.24), M["white"], Vector3(PI / 2, 0, 0), 16)
	frame(Vector3(0, 2.4, -d + 0.3), Vector2(0.8, 1.0), 0.0, Color(0.35, 0.28, 0.2))
	chandelier(Vector3(0, h - 1.0, -4.5))
	# lugares
	var via_t := [Vector3(w * 0.5 - 1.2, 0, -4.8), Vector3(w * 0.5 - 1.2, 0, -8.0)]
	slot("teller", Vector3(-3.0, 0, cz - 0.75), face(0, 1), HumanRig.Act.WRITE, via_t + [Vector3(-3.0, 0, -8.0)])
	slot("teller", Vector3(1.2, 0, cz - 0.75), face(0, 1), HumanRig.Act.WRITE, via_t + [Vector3(1.2, 0, -8.0)])
	slot("manager", Vector3(-3.6, 0, -10.7), face(0, 1), HumanRig.Act.DESK, via_t + [Vector3(-1.8, 0, -9.0), Vector3(-3.6, 0, -11.4)])
	slot("customer", Vector3(-3.0, 0, cz + 0.75), face(0, -1), HumanRig.Act.STAND, [Vector3(-1.0, 0, -3.0)])
	slot("customer", Vector3(1.2, 0, cz + 0.75), face(0, -1), HumanRig.Act.STAND, [Vector3(0.8, 0, -3.0)])
	for i in 3:
		slot("customer", Vector3(-w * 0.5 + 0.62, 0, -2.6 - i * 0.7), face(1, 0), HumanRig.Act.SIT, [Vector3(-2.5, 0, -2.6 - i * 0.7)])
	slot("guard", Vector3(w * 0.5 - 1.3, 0, -1.6), face(-1, 0.3), HumanRig.Act.STAND)
	place.open_from = 9.0
	place.open_to = 17.0


func _hotel() -> void:
	# recepção à direita, chaves na parede
	var rz := -5.6
	counter(Vector3(3.3, 0, rz), 3.2, 0.7, 1.05)
	counter(Vector3(4.85, 0, rz + 1.25), 1.8, 0.6, 1.05, PI / 2)
	var kwx := w * 0.5 - 0.33
	box(Vector3(0.1, 1.2, 2.4), Vector3(kwx, 2.0, -6.4), M["polish"])
	for i in 12:
		var kz := -5.4 - (i % 6) * 0.38
		var ky := 1.65 + floori(i / 6.0) * 0.45
		sph(0.018, Vector3(kwx - 0.07, ky + 0.12, kz), M["brass"])
		box(Vector3(0.01, 0.12, 0.025), Vector3(kwx - 0.08, ky, kz), M["brass"])
	cyl(0.05, 0.06, 0.04, Vector3(2.4, 1.08, rz + 0.1), M["brass"], Vector3.ZERO, 10)
	sph(0.04, Vector3(2.4, 1.12, rz + 0.1), M["brass"])
	box(Vector3(0.5, 0.06, 0.35), Vector3(3.3, 1.08, rz), M["leather"])
	var rs := tb._sign(root, "RECEPÇÃO", Vector3(kwx - 0.08, Y + 2.85, -6.4), 40, Color(0.95, 0.85, 0.5))
	rs.rotation.y = -PI / 2
	# saguão: sofá, poltronas, mesinha, tapete, planta, quadros
	rug(Vector3(-1.3, 0, -3.8), 3.2, 3.4, Color(0.25, 0.3, 0.45))
	var sofa_z := -5.4
	box(Vector3(2.0, 0.45, 0.7), Vector3(-1.2, 0.25, sofa_z), M["velvet"], Vector3.ZERO, true)
	box(Vector3(2.0, 0.6, 0.18), Vector3(-1.2, 0.75, sofa_z - 0.3), M["velvet"])
	for s: float in [-1.0, 1.0]:
		box(Vector3(0.18, 0.35, 0.7), Vector3(-1.2 + s * 0.95, 0.6, sofa_z), M["velvet"])
	table(Vector3(-1.2, -0.35, -3.9), 1.0, 0.55, M["polish"])
	for s: float in [-1.0, 1.0]:
		var ap := Vector3(-1.2 + s * 1.6, 0, -3.3)
		chair(ap, face(-s, -0.4), M["velvet"], true)
	cyl(0.2, 0.15, 0.4, Vector3(0.9, 0.2, -1.0), M["brick"], Vector3.ZERO, 10)
	sph(0.35, Vector3(0.9, 0.75, -1.0), M["green_veg"], Vector3(1, 1.3, 1))
	frame(Vector3(-w * 0.5 + 0.3, 2.1, -4.0), Vector2(0.9, 0.7), PI / 2, Color(0.5, 0.42, 0.3))
	chandelier(Vector3(0.5, UP - 1.0, -4.5))
	# corredor e quartos no andar de cima: três quartos à direita do corredor
	var cx := -w * 0.5 + 2.9
	var xc := -w * 0.5 + 2.2
	var rooms := 3
	var rd := (d - 0.5) / rooms
	for i in rooms:
		var z1 := -0.25 - i * rd
		var z0 := z1 - rd
		var rx := (cx + 0.1 + w * 0.5 - 0.25) * 0.5
		var rw := w * 0.5 - 0.25 - cx
		# parede do corredor com vão de porta
		var dz := z1 - 1.2
		box(Vector3(0.1, h - UP, z1 - (dz + 0.6)), Vector3(cx + 0.1, UP + (h - UP) * 0.5, (z1 + dz + 0.6) * 0.5), M["white"], Vector3.ZERO, false)
		col(Vector3(0.1, h - UP, absf(z1 - (dz + 0.6))), Vector3(cx + 0.1, UP + (h - UP) * 0.5, (z1 + dz + 0.6) * 0.5))
		box(Vector3(0.1, h - UP, absf((dz - 0.6) - z0)), Vector3(cx + 0.1, UP + (h - UP) * 0.5, (dz - 0.6 + z0) * 0.5), M["white"])
		col(Vector3(0.1, h - UP, absf((dz - 0.6) - z0)), Vector3(cx + 0.1, UP + (h - UP) * 0.5, (dz - 0.6 + z0) * 0.5))
		box(Vector3(0.1, h - UP - 2.2, 1.2), Vector3(cx + 0.1, UP + 2.2 + (h - UP - 2.2) * 0.5, dz), M["white"])
		var ns := tb._sign(root, str(i + 1), Vector3(cx + 0.03, Y + UP + 2.4, dz), 40, Color(0.95, 0.85, 0.5))
		ns.rotation.y = -PI / 2
		if i > 0:
			box(Vector3(rw, h - UP, 0.1), Vector3(rx, UP + (h - UP) * 0.5, z1), M["white"], Vector3.ZERO, true)
		# cama, guarda-roupa, mesinha com cadeira, lavatório, tapete
		var bz := (z0 + z1) * 0.5
		var bs := bed(Vector3(w * 0.5 - 1.3, UP, bz), PI / 2, true)
		bs.via = [root.to_global(Vector3(xc, UP + Y, dz)), root.to_global(Vector3(cx + 0.9, UP + Y, dz)), root.to_global(Vector3(w * 0.5 - 2.6, UP + Y, bz))]
		bs.tag = "bed"
		wardrobe(Vector3(cx + 0.75, UP, z0 + 0.45), 0.0)
		table(Vector3(cx + 2.6, UP, z0 + 0.6), 0.9, 0.6, M["polish"])
		chair(Vector3(cx + 2.6, UP, z0 + 1.2), face(0, -1))
		lamp_table(Vector3(cx + 2.9, UP + 0.8, z0 + 0.6))
		washstand(Vector3(w * 0.5 - 0.55, UP, z1 - 0.5), -PI / 2)
		rug(Vector3(rx, UP, bz), 2.0, 1.4, Color(0.45, 0.25, 0.15))
		if i == 0:
			bathtub(Vector3(cx + 2.0, UP, z1 - 0.6), PI / 2)
		var gs := slot("guest", Vector3(cx + 2.6, UP, z0 + 1.2), face(0, -1), HumanRig.Act.DESK)
		gs.via = bs.via.duplicate()
		gs.via[2] = root.to_global(Vector3(cx + 2.6, UP + Y, z0 + 2.0))
		light(Vector3(rx, h - 0.5, bz), 0.4, 1.1, 5.0)
		if i == rooms - 1:
			window_back(rx, 1.6, true)
	# arrumadeira varrendo o corredor
	var sw := slot("maid", Vector3(xc, UP, -6.0), face(0, 1), HumanRig.Act.SWEEP, stairs_via())
	sw.roam = [root.to_global(Vector3(xc, UP + Y, -6.0)), root.to_global(Vector3(xc, UP + Y, -2.0)), root.to_global(Vector3(xc, UP + Y, -12.0))]
	for b in place.slots:
		if b.tag == "bed" or b.tag == "guest":
			var v: Array[Vector3] = []
			for q: Vector3 in stairs_via():
				v.append(root.to_global(q + Vector3(0, Y, 0)))
			v.append_array(b.via)
			b.via = v
	# recepcionista e hóspedes no saguão
	slot("desk", Vector3(3.3, 0, rz - 0.75), face(0, 1), HumanRig.Act.WRITE, [Vector3(1.4, 0, -3.0), Vector3(1.4, 0, -7.2), Vector3(3.3, 0, -7.2)])
	slot("customer", Vector3(3.3, 0, rz + 0.75), face(0, -1), HumanRig.Act.STAND, [Vector3(1.6, 0, -3.0)])
	slot("customer", Vector3(-1.2, 0, sofa_z + 0.15), face(0, 1), HumanRig.Act.SIT, [Vector3(0.2, 0, -2.5), Vector3(-0.2, 0, -4.7)])
	slot("customer", Vector3(-1.9, 0, sofa_z + 0.15), face(0, 1), HumanRig.Act.SIT, [Vector3(0.2, 0, -2.5), Vector3(-0.9, 0, -4.7)])
	slot("customer", Vector3(0.4, 0, -3.3), face(-1, -0.4), HumanRig.Act.SIT, [Vector3(0.6, 0, -2.2)])
	place.open_from = 0.0
	place.open_to = 24.0


func _saloon() -> void:
	# a mobília principal está em TownBuilder._saloon_interior; aqui a cozinha,
	# os banquinhos do bar, a comida nas mesas e os lugares
	var kx0 := 4.2
	var kz := -14.8
	var t := 0.25
	var rx := w * 0.5 - t
	box(Vector3(0.12, h, (d - t) + kz), Vector3(kx0, h * 0.5, (kz + (-d + t)) * 0.5), M["wood"], Vector3.ZERO, true)
	var seg1 := 1.4
	box(Vector3(seg1, h, 0.12), Vector3(kx0 + seg1 * 0.5, h * 0.5, kz), M["wood"], Vector3.ZERO, true)
	var seg2 := rx - (kx0 + seg1 + 1.1)
	box(Vector3(seg2, h, 0.12), Vector3(rx - seg2 * 0.5, h * 0.5, kz), M["wood"], Vector3.ZERO, true)
	box(Vector3(1.1, h - 2.4, 0.12), Vector3(kx0 + seg1 + 0.55, 2.4 + (h - 2.4) * 0.5, kz), M["wood"])
	tb._sign(root, "COZINHA", Vector3(kx0 + seg1 + 0.55, Y + 2.65, kz + 0.07), 34, Color(0.95, 0.85, 0.5))
	stove(Vector3(rx - 1.0, 0, -d + t + 0.5), 0.0, true)
	table(Vector3(kx0 + 1.2, 0, -17.6), 1.4, 0.7)
	for i in 4:
		sph(0.08, Vector3(kx0 + 0.8 + i * 0.25, 0.86, -17.6), M["potato"])
	box(Vector3(0.4, 0.05, 0.3), Vector3(kx0 + 1.5, 0.82, -17.5), M["oak"])
	sph(0.06, Vector3(kx0 + 1.5, 0.87, -17.5), M["green_veg"], Vector3(1.2, 0.8, 1))
	shelf(Vector3(rx - 0.25, 0, -16.2), 1.8, 1.9, -PI / 2, "boxes")
	for i in 5:
		cyl(0.1, 0.1, 0.015, Vector3(kx0 + 0.5, 1.3 + i * 0.02, -19.3), M["china"], Vector3.ZERO, 12)
	light(Vector3(kx0 + 2.0, 2.6, -17.2), 0.5, 1.2, 5.0)
	# banquinhos do bar
	for i in 6:
		var bx := -4.4 + i * 1.3
		cyl(0.2, 0.2, 0.05, Vector3(bx, 0.78, -12.5), M["leather"], Vector3.ZERO, 12)
		cyl(0.03, 0.03, 0.76, Vector3(bx, 0.38, -12.5), M["brass"], Vector3.ZERO, 6)
		cyl(0.18, 0.2, 0.03, Vector3(bx, 0.02, -12.5), M["brass"], Vector3.ZERO, 12)
	# garrafas e copos no balcão
	for gx: float in [-4.0, -2.2, 1.8, 2.6]:
		cyl(0.035, 0.03, 0.1, Vector3(gx, 1.25, -13.3), M["glass"], Vector3.ZERO, 8)
	cyl(0.04, 0.045, 0.28, Vector3(-3.2, 1.33, -13.5), M["bottle_b"], Vector3.ZERO, 8)
	# mesas: as duas da frente são de refeição, a do fundo à esquerda é de pôquer
	var tables := [Vector3(-5.5, 0, -5), Vector3(-1.5, 0, -6), Vector3(3.5, 0, -5), Vector3(-4, 0, -9.5), Vector3(4.5, 0, -10)]
	for ti in tables.size():
		var tp: Vector3 = tables[ti]
		var kind := "cards" if ti == 3 else ("eat" if ti == 1 or ti == 2 else "drink")
		if kind == "cards":
			# feltro verde, fichas e cartas
			cyl(0.7, 0.7, 0.012, tp + Vector3(0, 0.82, 0), M["felt"], Vector3.ZERO, 20)
			for k in 7:
				cyl(0.025, 0.025, 0.04 + 0.01 * (k % 3), tp + Vector3(cos(k * 1.3) * 0.35, 0.845, sin(k * 1.3) * 0.35), M["red"] if k % 2 == 0 else M["white"], Vector3.ZERO, 8)
			box(Vector3(0.06, 0.02, 0.09), tp + Vector3(0, 0.835, 0), M["white"], Vector3(0, 0.4, 0))
		for k in 4:
			var a := k * PI * 0.5 + 0.4
			var cp: Vector3 = tp + Vector3(cos(a), 0, sin(a)) * 1.1
			var yaw := atan2(cos(a), sin(a))
			var to_t := (tp - cp).normalized()
			if kind == "eat":
				place_setting(tp + Vector3(cos(a), 0, sin(a)) * 0.45 + Vector3(0, -0.04, 0), yaw)
			elif kind == "drink":
				cyl(0.035, 0.03, 0.1, tp + Vector3(cos(a), 0, sin(a)) * 0.45 + Vector3(0, 0.86, 0), M["glass"], Vector3.ZERO, 8)
			var act := HumanRig.Act.CARDS if kind == "cards" else (HumanRig.Act.EAT if kind == "eat" else HumanRig.Act.DRINK)
			var out := cp - to_t * 0.9
			slot("cards" if kind == "cards" else ("eat" if kind == "eat" else "drink"), cp - to_t * 0.0, yaw, act, [Vector3(out.x, 0, out.z)])
	# balcão: freguês em pé bebendo
	for bx: float in [-3.75, -2.45, -1.15, 1.45, 2.75]:
		slot("bar", Vector3(bx, 0, -12.6), 0.0, HumanRig.Act.BAR, [Vector3(bx, 0, -11.4)])
	# atendentes
	slot("bartender", Vector3(-3.0, 0, -14.4), PI, HumanRig.Act.WIPE, [Vector3(4.0, 0, -8.0), Vector3(3.6, 0, -12.4), Vector3(3.6, 0, -14.3)])
	slot("cook", Vector3(rx - 1.0, 0, -d + t + 1.45), 0.0, HumanRig.Act.COOK, [Vector3(5.8, 0, -8.0), Vector3(kx0 + seg1 + 0.55, 0, -13.8), Vector3(kx0 + seg1 + 0.55, 0, -16.0)])
	slot("pianist", Vector3(6.55, 0, -8.0), -PI / 2, HumanRig.Act.PIANO, [Vector3(5.6, 0, -7.0)])
	box(Vector3(0.45, 0.48, 0.45), Vector3(6.55, 0.24, -8.0), M["polish"])
	var wt := slot("waiter", Vector3(0.6, 0, -8.0), 0.0, HumanRig.Act.STAND, [])
	for q: Vector3 in [Vector3(0.6, 0, -8.0), Vector3(-2.6, 0, -7.4), Vector3(1.7, 0, -6.4), Vector3(kx0 + seg1 + 0.55, 0, -13.8), Vector3(-3.0, 0, -3.2), Vector3(2.2, 0, -11.5), Vector3(0.0, 0, -3.0)]:
		wt.roam.append(root.to_global(q + Vector3(0, Y, 0)))
	slot("customer", Vector3(-6.8, 0, -12.0), face(1, 0), HumanRig.Act.LAUGH, [Vector3(-6.0, 0, -11.5)])
	slot("customer", Vector3(-7.4, 0, -2.0), face(1, -0.5), HumanRig.Act.TALK, [Vector3(-6.5, 0, -2.2)])
	place.open_from = 9.0
	place.open_to = 3.0


func _barber() -> void:
	var mx := -w * 0.5 + 0.27
	# espelho comprido e bancada com ferramentas
	box(Vector3(0.03, 1.0, 5.0), Vector3(mx + 0.03, 1.7, -5.7), M["mirror"])
	box(Vector3(0.05, 1.1, 5.1), Vector3(mx + 0.01, 1.7, -5.7), M["polish"])
	box(Vector3(0.45, 0.9, 5.0), Vector3(mx + 0.25, 0.45, -5.7), M["polish"], Vector3.ZERO, true)
	box(Vector3(0.5, 0.04, 5.1), Vector3(mx + 0.25, 0.92, -5.7), M["white"])
	for i in 10:
		var bz := -3.6 - i * 0.45
		var m: Material = [M["bottle_g"], M["bottle_b"], M["glass"], M["china"]][i % 4]
		cyl(0.035, 0.04, 0.18 + (i % 3) * 0.05, Vector3(mx + 0.2, 1.03 + (i % 3) * 0.025, bz), m, Vector3.ZERO, 8)
	box(Vector3(0.12, 0.01, 0.06), Vector3(mx + 0.33, 0.945, -4.4), M["steel"])
	box(Vector3(0.1, 0.01, 0.03), Vector3(mx + 0.35, 0.945, -7.1), M["steel"], Vector3(0, 0.5, 0))
	cyl(0.12, 0.1, 0.08, Vector3(mx + 0.25, 0.98, -5.7), M["china"], Vector3.ZERO, 12)
	box(Vector3(0.05, 0.5, 0.08), Vector3(mx + 0.06, 1.3, -6.5), M["leather"])
	# duas cadeiras de barbeiro (couro, encosto alto, apoio de pés)
	for cz: float in [-4.4, -7.1]:
		var cxp := mx + 1.35
		cyl(0.22, 0.28, 0.35, Vector3(cxp, 0.17, cz), M["iron"], Vector3.ZERO, 12)
		box(Vector3(0.6, 0.14, 0.6), Vector3(cxp, 0.43, cz), M["leather"])
		box(Vector3(0.6, 0.85, 0.14), Vector3(cxp + 0.28, 0.85, cz), M["leather"], Vector3(0, 0, -0.35))
		box(Vector3(0.2, 0.2, 0.4), Vector3(cxp + 0.42, 1.38, cz), M["leather"], Vector3(0, 0, -0.35))
		for s: float in [-1.0, 1.0]:
			box(Vector3(0.5, 0.06, 0.08), Vector3(cxp, 0.68, cz + s * 0.32), M["polish"])
		box(Vector3(0.3, 0.05, 0.45), Vector3(cxp - 0.5, 0.15, cz), M["iron"], Vector3(0, 0, 0.3))
		col(Vector3(0.6, 0.8, 0.6), Vector3(cxp, 0.4, cz))
		var c := slot("chair", Vector3(cxp, 0, cz), PI / 2, HumanRig.Act.RECLINE, [Vector3(cxp + 1.0, 0, cz + 0.8), Vector3(cxp + 0.4, 0, cz + 0.6)])
		c.tag = "chair"
		slot("barber", Vector3(cxp + 0.75, 0, cz + 0.08), PI / 2, HumanRig.Act.BARBER, [Vector3(cxp + 1.2, 0, cz + 0.9)])
	# banco de espera, cabideiro, fogareiro, bacia
	var bx := w * 0.5 - 0.6
	box(Vector3(0.45, 0.05, 2.6), Vector3(bx, 0.46, -3.5), M["wood"])
	box(Vector3(0.05, 0.5, 2.6), Vector3(bx + 0.22, 0.75, -3.5), M["wood"])
	box(Vector3(0.4, 0.44, 2.5), Vector3(bx, 0.22, -3.5), M["dark"])
	for i in 3:
		slot("customer", Vector3(bx - 0.08, 0, -2.6 - i * 0.85), PI / 2, HumanRig.Act.SIT, [Vector3(bx - 1.0, 0, -2.6 - i * 0.85)])
	cyl(0.03, 0.03, 1.8, Vector3(bx, 0.9, -1.0), M["polish"])
	for k in 4:
		box(Vector3(0.25, 0.03, 0.03), Vector3(bx, 1.75, -1.0), M["polish"], Vector3(0, k * PI / 4, 0))
	sph(0.18, Vector3(bx + 0.1, 1.82, -1.0), MF.cloth_mat(Color(0.3, 0.22, 0.15)), Vector3(1.4, 0.5, 1.4))
	stove(Vector3(bx - 0.2, 0, -d + 0.8))
	frame(Vector3(w * 0.5 - 0.3, 2.0, -6.5), Vector2(0.6, 0.8), -PI / 2, Color(0.6, 0.55, 0.45))
	tb._sign(root, "CORTE 25¢ · BARBA 15¢", Vector3(0, Y + 2.9, -d + 0.3), 34, Color(0.25, 0.15, 0.08), Color(0.95, 0.9, 0.8))
	chandelier(Vector3(0, h - 0.8, -5.5), 4)
	place.open_from = 8.0
	place.open_to = 19.0
	_barber_pole(Vector3(w * 0.5 - 0.6, 0, 1.0))


func _barber_pole(p: Vector3) -> void:
	# poste listrado vermelho e branco junto da porta (fora)
	cyl(0.1, 0.1, 0.12, p + Vector3(0, 1.0, 0), M["brass"], Vector3.ZERO, 12)
	for i in 12:
		cyl(0.08, 0.08, 0.1, p + Vector3(0, 1.11 + i * 0.1, 0), M["red"] if i % 2 == 0 else M["white"], Vector3(0, i * 0.5, 0.18), 12)
	cyl(0.1, 0.1, 0.12, p + Vector3(0, 2.3, 0), M["brass"], Vector3.ZERO, 12)
	sph(0.09, p + Vector3(0, 2.42, 0), M["brass"])
	box(Vector3(0.06, 1.0, 0.06), p + Vector3(0, 0.5, 0), M["iron"])


func _sheriff() -> void:
	# escritório: mesa, armário de armas, cartazes, fogareiro; celas no fundo
	table(Vector3(2.4, 0, -3.6), 1.6, 0.85, M["polish"])
	chair(Vector3(2.4, 0, -4.35), face(0, 1), M["leather"], true)
	box(Vector3(0.45, 0.02, 0.3), Vector3(2.2, 0.81, -3.5), M["paper"], Vector3(0, -0.3, 0))
	lamp_table(Vector3(3.0, 0.8, -3.8))
	box(Vector3(0.18, 0.1, 0.1), Vector3(1.9, 0.85, -3.8), M["iron"])
	chair(Vector3(2.4, 0, -2.6), face(0, -1))
	# armário de rifles
	var rx := w * 0.5 - 0.45
	box(Vector3(0.4, 2.0, 1.6), Vector3(rx, 1.0, -5.5), M["polish"], Vector3.ZERO, true)
	var rifle := GunModel.static_mesh(GunModel.Kind.RIFLE)
	for i in 4:
		parts.append([rifle, MF.xf(Vector3(rx - 0.22, Y + 1.0, -5.0 - i * 0.33), Vector3(PI / 2 - 0.08, -PI / 2, 0)), null])
	# cartazes de procurados
	for i in 4:
		box(Vector3(0.02, 0.55, 0.42), Vector3(-w * 0.5 + 0.29, 1.8 + (i % 2) * 0.2, -1.8 - i * 0.7), M["paper"])
		box(Vector3(0.02, 0.22, 0.2), Vector3(-w * 0.5 + 0.3, 1.88 + (i % 2) * 0.2, -1.8 - i * 0.7), MF.mat(Color(0.3, 0.25, 0.2)))
	stove(Vector3(-w * 0.5 + 0.9, 0, -5.4))
	# celas: grades com porta, catre, balde
	var cz := -7.8
	var t := 0.25
	for i in 41:
		var x := -w * 0.5 + t + 0.1 + i * 0.25
		if x > w * 0.5 - t:
			break
		cyl(0.018, 0.018, h, Vector3(x, h * 0.5, cz), M["iron"], Vector3.ZERO, 5)
	for y: float in [0.15, 1.1, 2.2, h - 0.1]:
		box(Vector3(w - t * 2, 0.06, 0.06), Vector3(0, y, cz), M["iron"])
	col(Vector3(w - t * 2, h, 0.1), Vector3(0, h * 0.5, cz))
	box(Vector3(0.1, h, (d - t) + cz), Vector3(0, h * 0.5, (cz + (-d + t)) * 0.5), M["stone"], Vector3.ZERO, true)
	for s: float in [-1.0, 1.0]:
		var bx := s * (w * 0.25)
		box(Vector3(1.9, 0.08, 0.75), Vector3(bx, 0.45, -d + 0.7), M["wood"])
		box(Vector3(1.8, 0.08, 0.7), Vector3(bx, 0.52, -d + 0.7), MF.cloth_mat(Color(0.45, 0.4, 0.3)))
		for lx: float in [-0.85, 0.85]:
			box(Vector3(0.06, 0.45, 0.06), Vector3(bx + lx, 0.22, -d + 0.7), M["wood"])
		cyl(0.13, 0.11, 0.28, Vector3(bx + s * 1.3, 0.14, -d + 0.6), M["iron"], Vector3.ZERO, 10)
		box(Vector3(0.55, 0.4, 0.04), Vector3(bx, 2.6, -d + 0.27), MF.get_window_in_mat())
		for k in 4:
			cyl(0.015, 0.015, 0.4, Vector3(bx - 0.2 + k * 0.13, 2.6, -d + 0.3), M["iron"], Vector3.ZERO, 5)
	slot("prisoner", Vector3(-w * 0.25, 0, -d + 0.82), face(0, 1), HumanRig.Act.SIT, [])
	# a outra cela, para quem o ajudante prende (o batedor de carteiras)
	slot("cell", Vector3(w * 0.25, 0, -d + 0.82), face(0, 1), HumanRig.Act.SIT, [])
	# onde o ajudante fica para trancar a grade, de frente para a cela
	slot("cell_guard", Vector3(w * 0.25 + 0.3, 0, cz + 0.75), face(0, -1), HumanRig.Act.STAND, [])
	# portinholas das celas: dobradiças, trinco e cadeado
	for s2: float in [-1.0, 1.0]:
		var gx := s2 * (w * 0.25)
		for hy: float in [0.4, 1.9]:
			box(Vector3(0.05, 0.12, 0.08), Vector3(gx - 0.5, hy, cz), M["iron"])
		box(Vector3(0.1, 0.16, 0.1), Vector3(gx + 0.5, 1.05, cz + 0.03), M["iron"])
		box(Vector3(0.07, 0.09, 0.03), Vector3(gx + 0.5, 0.93, cz + 0.08), M["brass"])
		box(Vector3(0.03, h - 0.3, 0.07), Vector3(gx - 0.52, (h - 0.3) * 0.5, cz), M["iron"])
		box(Vector3(0.03, h - 0.3, 0.07), Vector3(gx + 0.52, (h - 0.3) * 0.5, cz), M["iron"])
	var ps := slot("prisoner_bed", Vector3(-w * 0.25, -0.02, -d + 0.7), -PI / 2, HumanRig.Act.LIE, [])
	ps.pos = root.to_global(Vector3(-w * 0.25, Y + 0.56, -d + 0.7))
	ps.yaw = root.global_rotation.y + PI / 2
	slot("desk", Vector3(2.4, 0, -4.35), face(0, 1), HumanRig.Act.DESK, [Vector3(1.0, 0, -3.0), Vector3(1.0, 0, -5.0), Vector3(2.4, 0, -5.0)])
	slot("customer", Vector3(2.4, 0, -2.6), face(0, -1), HumanRig.Act.SIT, [Vector3(1.2, 0, -2.0)])
	place.open_from = 0.0
	place.open_to = 24.0


func _general() -> void:
	# balcão em L à direita, estantes nos fundos e na lateral, barris,
	# sacos e o fogão com cadeiras para a prosa
	var cx := w * 0.5 - 2.4
	counter(Vector3(cx, 0, -6.5), 6.0, 0.7, 1.0, PI / 2)
	box(Vector3(0.35, 0.3, 0.4), Vector3(cx, 1.15, -5.0), M["brass"])
	box(Vector3(0.3, 0.05, 0.32), Vector3(cx, 1.32, -5.0), M["brass"])
	cyl(0.12, 0.12, 0.03, Vector3(cx, 1.04, -7.8), M["brass"], Vector3.ZERO, 12)
	box(Vector3(0.03, 0.3, 0.03), Vector3(cx, 1.15, -7.8), M["brass"])
	shelf(Vector3(w * 0.5 - 0.48, 0, -6.5), 6.5, 2.6, -PI / 2)
	shelf(Vector3(-1.0, 0, -d + 0.48), w - 4.0, 2.6, 0.0)
	shelf(Vector3(-w * 0.5 + 0.48, 0, -7.0), 4.0, 2.2, PI / 2, "cloth")
	for i in 3:
		barrel(Vector3(-2.2 + i * 0.7, 0, -1.6))
	for i in 5:
		sack(Vector3(-w * 0.5 + 0.9 + (i % 3) * 0.6, 0, -2.0 - floori(i / 3.0) * 0.6))
	# mesa de exposição no meio
	table(Vector3(-1.0, 0, -6.0), 2.2, 1.0)
	for i in 6:
		box(Vector3(0.3, 0.12, 0.4), Vector3(-1.8 + i * 0.32, 0.86, -6.0), MF.cloth_mat(Color.from_hsv(i * 0.15, 0.4, 0.6)))
	# fogão e damas
	var sp := Vector3(-3.4, 0, -10.5)
	stove(sp)
	barrel(Vector3(-1.8, 0, -10.6))
	box(Vector3(0.36, 0.01, 0.36), Vector3(-1.8, 0.86, -10.6), MF.mat(Color(0.8, 0.75, 0.6)))
	for k in 6:
		cyl(0.02, 0.02, 0.012, Vector3(-1.92 + (k % 3) * 0.12, 0.872, -10.7 + floori(k / 3.0) * 0.2), M["black"] if k < 3 else M["red"], Vector3.ZERO, 8)
	chair(Vector3(-1.8, 0, -9.85), face(0, -1))
	chair(Vector3(-1.8, 0, -11.35), face(0, 1))
	slot("customer", Vector3(-1.8, 0, -9.85), face(0, -1), HumanRig.Act.DESK, [Vector3(-1.0, 0, -8.6), Vector3(-1.8, 0, -9.0)])
	slot("customer", Vector3(-1.8, 0, -11.35), face(0, 1), HumanRig.Act.DESK, [Vector3(-1.0, 0, -8.6), Vector3(-0.6, 0, -11.9), Vector3(-1.8, 0, -12.0)])
	slot("clerk", Vector3(cx + 0.75, 0, -6.5), face(-1, 0), HumanRig.Act.WRITE, [Vector3(cx - 1.0, 0, -2.4), Vector3(cx + 0.9, 0, -2.6)])
	slot("customer", Vector3(cx - 0.75, 0, -5.4), face(1, 0), HumanRig.Act.STAND, [Vector3(cx - 1.4, 0, -3.0)])
	slot("customer", Vector3(-1.0, 0, -4.9), face(0, -1), HumanRig.Act.STAND, [Vector3(0.0, 0, -3.0)])
	slot("customer", Vector3(-2.0, 0, -d + 1.3), face(0, -1), HumanRig.Act.STAND, [Vector3(0.6, 0, -8.6), Vector3(0.6, 0, -d + 1.4)])
	chandelier(Vector3(-1.0, h - 0.8, -6.5), 4)
	place.open_from = 7.0
	place.open_to = 20.0


func _guns() -> void:
	var cz := -6.0
	# vitrine: balcão com tampo de vidro e revólveres dentro
	counter(Vector3(0, 0, cz), 6.0, 0.75, 1.0, 0.0, M["glass"])
	var rev := GunModel.static_mesh(GunModel.Kind.REVOLVER)
	for i in 6:
		box(Vector3(0.3, 0.012, 0.22), Vector3(-2.4 + i * 0.9, 1.006, cz), M["velvet"])
		parts.append([rev, MF.xf(Vector3(-2.4 + i * 0.9, Y + 1.03, cz), Vector3(0, PI / 2 + 0.3, PI / 2)), null])
	# rifles na parede dos fundos
	var rifle := GunModel.static_mesh(GunModel.Kind.RIFLE)
	box(Vector3(w - 2.0, 1.4, 0.05), Vector3(0, 1.9, -d + 0.3), M["polish"])
	for i in 6:
		parts.append([rifle, MF.xf(Vector3(0.3, Y + 1.35 + i * 0.2, -d + 0.42), Vector3(0, PI / 2, 0)), null])
	# caixas de munição, alvo, bancada do armeiro
	shelf(Vector3(-w * 0.5 + 0.48, 0, -6.0), 4.0, 2.0, PI / 2, "boxes")
	table(Vector3(w * 0.5 - 1.2, 0, -9.0), 1.6, 0.8)
	box(Vector3(0.2, 0.15, 0.2), Vector3(w * 0.5 - 1.5, 0.88, -9.0), M["iron"])
	cyl(0.25, 0.25, 0.02, Vector3(-w * 0.5 + 0.3, 1.8, -10.0), M["white"], Vector3(0, 0, PI / 2), 18)
	cyl(0.15, 0.15, 0.025, Vector3(-w * 0.5 + 0.31, 1.8, -10.0), M["red"], Vector3(0, 0, PI / 2), 18)
	cyl(0.05, 0.05, 0.03, Vector3(-w * 0.5 + 0.32, 1.8, -10.0), M["black"], Vector3(0, 0, PI / 2), 12)
	slot("clerk", Vector3(0.5, 0, cz - 0.8), face(0, 1), HumanRig.Act.WRITE, [Vector3(3.6, 0, -3.0), Vector3(3.6, 0, -7.2), Vector3(0.5, 0, -7.2)])
	slot("smith", Vector3(w * 0.5 - 1.2, 0, -8.2), face(0, -1), HumanRig.Act.HAMMER, [Vector3(3.6, 0, -3.0), Vector3(3.6, 0, -7.6)])
	slot("customer", Vector3(-1.0, 0, cz + 0.8), face(0, -1), HumanRig.Act.STAND, [Vector3(-1.0, 0, -3.0)])
	slot("customer", Vector3(1.4, 0, cz + 0.8), face(0, -1), HumanRig.Act.STAND, [Vector3(1.4, 0, -3.0)])
	chandelier(Vector3(0, h - 0.8, -4.0), 4)
	place.open_from = 8.0
	place.open_to = 19.0


func _smithy() -> void:
	# forja de tijolo com brasas, fole, bigorna, barril de têmpera
	var fx := -w * 0.5 + 1.4
	var fz := -d + 1.4
	box(Vector3(2.2, 0.9, 1.8), Vector3(fx, 0.45, fz), M["brick"], Vector3.ZERO, true)
	box(Vector3(1.4, 0.06, 1.0), Vector3(fx, 0.91, fz + 0.1), M["ember"])
	for k in 9:
		sph(0.08, Vector3(fx - 0.5 + (k % 3) * 0.5, 0.95, fz - 0.25 + floori(k / 3.0) * 0.3), M["coal"])
	cyl(0.35, 0.9, 1.2, Vector3(fx, 2.0, fz - 0.2), M["brick"], Vector3.ZERO, 4)
	cyl(0.3, 0.3, h - 2.6, Vector3(fx, 2.6 + (h - 2.6) * 0.5, fz - 0.2), M["brick"], Vector3.ZERO, 8)
	box(Vector3(0.9, 0.25, 0.6), Vector3(fx + 1.6, 0.9, fz), M["leather"], Vector3(0, 0, 0.2))
	var fl := light(Vector3(fx, 1.3, fz + 0.4), 0.9, 1.6, 6.0, Color(1.0, 0.45, 0.15))
	fl.set_meta("flicker", true)
	var ax := fx + 1.8
	var az := fz + 2.6
	cyl(0.3, 0.35, 0.55, Vector3(ax, 0.27, az), M["wood"], Vector3.ZERO, 10)
	box(Vector3(0.7, 0.22, 0.25), Vector3(ax, 0.66, az), M["iron"])
	cyl(0.0, 0.12, 0.35, Vector3(ax + 0.5, 0.7, az), M["iron"], Vector3(0, 0, PI / 2), 8)
	col(Vector3(0.75, 0.8, 0.6), Vector3(ax, 0.4, az))
	barrel(Vector3(ax + 1.4, 0, az - 0.6))
	# ferramentas e ferraduras na parede
	box(Vector3(2.5, 1.0, 0.05), Vector3(2.0, 1.8, -d + 0.3), M["wood"])
	for i in 8:
		box(Vector3(0.04, 0.5, 0.04), Vector3(1.0 + i * 0.28, 1.8, -d + 0.36), M["iron"], Vector3(0, 0, (i % 3 - 1) * 0.2))
	for i in 6:
		cyl(0.08, 0.08, 0.02, Vector3(1.2 + i * 0.32, 2.4, -d + 0.36), M["iron"], Vector3(PI / 2, 0, 0), 8)
	table(Vector3(w * 0.5 - 1.2, 0, -5.0), 1.0, 2.2)
	box(Vector3(0.6, 0.1, 0.3), Vector3(w * 0.5 - 1.2, 0.86, -5.5), M["iron"])
	slot("smith", Vector3(ax, 0, az + 0.62), face(0, -1), HumanRig.Act.HAMMER, [Vector3(ax + 0.4, 0, -2.5)])
	slot("customer", Vector3(ax + 1.6, 0, az + 1.2), face(-1, -0.5), HumanRig.Act.STAND, [Vector3(1.5, 0, -2.5)])
	place.open_from = 7.0
	place.open_to = 18.0


func _post() -> void:
	var cz := -5.2
	counter(Vector3(-1.0, 0, cz), w - 4.0, 0.7, 1.05)
	# grade do guichê
	for i in 9:
		cyl(0.01, 0.01, 0.8, Vector3(-2.2 + i * 0.12, 1.5, cz), M["brass"], Vector3.ZERO, 5)
	box(Vector3(1.2, 0.05, 0.05), Vector3(-1.7, 1.92, cz), M["brass"])
	box(Vector3(0.4, 0.3, 0.3), Vector3(0.6, 1.2, cz), M["brass"])
	box(Vector3(0.5, 0.04, 0.4), Vector3(0.6, 1.36, cz), M["brass"])
	# escaninhos com cartas
	var px := -1.5
	box(Vector3(4.0, 2.2, 0.35), Vector3(px, 1.3, -d + 0.45), M["polish"], Vector3.ZERO, true)
	for gy in 7:
		for gx in 12:
			var x := px - 1.85 + gx * 0.335
			var y := 0.38 + gy * 0.3
			box(Vector3(0.3, 0.26, 0.02), Vector3(x, y, -d + 0.64), M["dark"])
			if (gx * 7 + gy * 3) % 5 < 3:
				box(Vector3(0.2, 0.12, 0.02), Vector3(x, y - 0.03, -d + 0.66), M["paper"], Vector3(0, 0, (gx % 3 - 1) * 0.1))
	tb._sign(root, "CORREIO DOS ESTADOS UNIDOS", Vector3(px, Y + 2.65, -d + 0.66), 30, Color(0.95, 0.85, 0.5))
	# telégrafo
	var tx := w * 0.5 - 0.7
	table(Vector3(tx, 0, -8.0), 0.8, 1.6, M["polish"])
	box(Vector3(0.18, 0.06, 0.1), Vector3(tx, 0.83, -7.8), M["brass"])
	box(Vector3(0.12, 0.02, 0.03), Vector3(tx - 0.05, 0.87, -7.8), M["brass"])
	cyl(0.05, 0.05, 0.12, Vector3(tx, 0.87, -8.3), M["iron"], Vector3(0, 0, PI / 2), 8)
	box(Vector3(0.3, 0.02, 0.2), Vector3(tx + 0.1, 0.81, -8.4), M["paper"])
	chair(Vector3(tx - 0.75, 0, -8.0), face(1, 0))
	tb._sign(root, "TELÉGRAFO", Vector3(w * 0.5 - 0.29, Y + 2.3, -8.0), 32, Color(0.95, 0.85, 0.5)).rotation.y = -PI / 2
	# sacos de correio, pacotes, balança, banco
	for i in 3:
		sack(Vector3(1.6 + i * 0.6, 0, -d + 1.0))
	for i in 6:
		box(Vector3(0.4, 0.25, 0.3), Vector3(w * 0.5 - 1.0 + (i % 2) * 0.42, 0.125 + floori(i / 2.0) * 0.25, -1.1), MF.mat(Color(0.65, 0.55, 0.4), 0.9), Vector3(0, (i % 3) * 0.15, 0))
		box(Vector3(0.02, 0.26, 0.31), Vector3(w * 0.5 - 1.0 + (i % 2) * 0.42, 0.125 + floori(i / 2.0) * 0.25, -1.1), M["sack"])
	box(Vector3(2.2, 0.05, 0.45), Vector3(-w * 0.5 + 1.6, 0.46, -1.0), M["wood"])
	box(Vector3(2.1, 0.44, 0.4), Vector3(-w * 0.5 + 1.6, 0.22, -1.0), M["dark"])
	box(Vector3(1.2, 0.8, 0.02), Vector3(-w * 0.5 + 0.28, 1.6, -3.0), M["paper"], Vector3(0, PI / 2, 0))
	chandelier(Vector3(0, h - 0.8, -4.0), 4)
	slot("clerk", Vector3(-1.7, 0, cz - 0.75), face(0, 1), HumanRig.Act.WRITE, [Vector3(w * 0.5 - 1.8, 0, -3.0), Vector3(w * 0.5 - 1.8, 0, -6.4), Vector3(-1.7, 0, -6.4)])
	slot("mailman", Vector3(px + 0.3, 0, -d + 1.25), face(0, -1), HumanRig.Act.SORT, [Vector3(w * 0.5 - 1.8, 0, -3.0), Vector3(w * 0.5 - 1.8, 0, -9.5), Vector3(px + 0.3, 0, -9.5)])
	slot("telegraph", Vector3(tx - 0.75, 0, -8.0), face(1, 0), HumanRig.Act.DESK, [Vector3(w * 0.5 - 1.8, 0, -3.0), Vector3(w * 0.5 - 1.8, 0, -7.2)])
	slot("customer", Vector3(-1.7, 0, cz + 0.75), face(0, -1), HumanRig.Act.STAND, [Vector3(-1.0, 0, -2.6)])
	slot("customer", Vector3(-w * 0.5 + 1.2, 0, -1.1), 0.0, HumanRig.Act.SIT, [Vector3(-w * 0.5 + 1.2, 0, -2.2)])
	slot("customer", Vector3(-w * 0.5 + 2.0, 0, -1.1), 0.0, HumanRig.Act.SIT, [Vector3(-w * 0.5 + 2.0, 0, -2.2)])
	place.open_from = 8.0
	place.open_to = 18.0


func _doctor() -> void:
	# maca, armário de remédios, biombo, mesa
	var bx := w * 0.5 - 0.9
	box(Vector3(0.8, 0.75, 2.0), Vector3(bx, 0.375, -7.5), M["white"], Vector3.ZERO, true)
	box(Vector3(0.82, 0.1, 2.02), Vector3(bx, 0.8, -7.5), M["linen"])
	box(Vector3(0.5, 0.1, 0.3), Vector3(bx, 0.88, -6.7), M["white"])
	var ps := slot("patient", Vector3(bx, 0.85, -7.42), 0.0, HumanRig.Act.LIE, [Vector3(bx - 1.0, 0, -5.0), Vector3(bx - 1.0, 0, -7.5)])
	ps.tag = "patient"
	for i in 3:
		box(Vector3(0.6, 1.6, 0.03), Vector3(bx - 0.9, 0.85, -9.0 - i * 0.55), M["linen"], Vector3(0, 0.3 * (i % 2 * 2 - 1), 0))
	box(Vector3(1.6, 2.0, 0.45), Vector3(-w * 0.5 + 1.2, 1.0, -d + 0.5), M["polish"], Vector3.ZERO, true)
	for gy in 4:
		for gx in 9:
			var m: Material = [M["bottle_g"], M["bottle_b"], M["glass"], M["china"]][(gx + gy) % 4]
			cyl(0.035, 0.04, 0.16, Vector3(-w * 0.5 + 0.6 + gx * 0.15, 0.5 + gy * 0.45, -d + 0.78), m, Vector3.ZERO, 7)
	table(Vector3(-1.5, 0, -4.5), 1.4, 0.8, M["polish"])
	chair(Vector3(-1.5, 0, -5.2), face(0, 1), M["leather"], true)
	chair(Vector3(-1.5, 0, -3.7), face(0, -1))
	lamp_table(Vector3(-1.0, 0.8, -4.6))
	box(Vector3(0.3, 0.12, 0.2), Vector3(-1.8, 0.86, -4.5), M["leather"])
	frame(Vector3(-w * 0.5 + 0.3, 2.0, -3.0), Vector2(0.5, 0.7), PI / 2, Color(0.85, 0.82, 0.75))
	slot("nurse", Vector3(-1.5, 0, -5.2), face(0, 1), HumanRig.Act.DESK, [Vector3(0.3, 0, -3.0), Vector3(0.3, 0, -6.0), Vector3(-1.5, 0, -6.0)])
	slot("customer", Vector3(-1.5, 0, -3.7), face(0, -1), HumanRig.Act.SIT, [Vector3(-0.5, 0, -2.6)])
	place.open_from = 7.0
	place.open_to = 20.0


func _coffin_mesh() -> ArrayMesh:
	# caixão hexagonal (mais largo nos ombros)
	var pts := [Vector2(-0.18, -0.95), Vector2(0.18, -0.95), Vector2(0.3, 0.45), Vector2(0.2, 0.95), Vector2(-0.2, 0.95), Vector2(-0.3, 0.45)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hh := 0.4
	for i in 6:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % 6]
		var n := Vector3(b.y - a.y, 0, -(b.x - a.x)).normalized()
		for v: Vector3 in [Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, hh, b.y), Vector3(a.x, 0, a.y), Vector3(b.x, hh, b.y), Vector3(a.x, hh, a.y)]:
			st.set_normal(-n)
			st.set_uv(Vector2(v.x + v.z, v.y))
			st.add_vertex(v)
	for yv: float in [0.0, hh]:
		for i in range(1, 5):
			var tri := [pts[0], pts[i], pts[i + 1]] if yv > 0.0 else [pts[0], pts[i + 1], pts[i]]
			for q: Vector2 in tri:
				st.set_normal(Vector3(0, 1 if yv > 0.0 else -1, 0))
				st.set_uv(q)
				st.add_vertex(Vector3(q.x, yv, q.y))
	st.generate_tangents()
	return st.commit()


func _undertaker() -> void:
	var cm := _coffin_mesh()
	# caixões encostados na parede e um sobre cavaletes
	for i in 3:
		parts.append([cm, MF.xf(Vector3(-w * 0.5 + 0.55, Y + 1.0, -2.5 - i * 0.8), Vector3(PI / 2 - 0.12, PI / 2, 0)), M["polish"] if i != 1 else M["wood"]])
	parts.append([cm, MF.xf(Vector3(0.5, Y + 0.75, -7.0), Vector3(0, PI / 2, 0)), M["polish"]])
	for s: float in [-0.7, 0.7]:
		box(Vector3(0.08, 0.72, 0.6), Vector3(0.5 + s, 0.36, -7.0), M["wood"])
	col(Vector3(1.9, 1.15, 0.6), Vector3(0.5, 0.57, -7.0))
	# bancada com tábuas e ferramentas
	table(Vector3(w * 0.5 - 1.1, 0, -9.0), 1.0, 2.6)
	for i in 4:
		box(Vector3(0.3, 0.03, 2.0), Vector3(w * 0.5 - 1.1, 0.83 + i * 0.03, -9.0), M["wood"], Vector3(0, 0.02 * i, 0))
	box(Vector3(0.06, 0.06, 0.3), Vector3(w * 0.5 - 1.3, 0.95, -8.2), M["iron"])
	# velas e cortina escura
	for i in 4:
		cyl(0.025, 0.025, 0.25, Vector3(-0.4 + i * 0.3, 1.25, -7.0 + (i % 2) * 0.1), M["candle"], Vector3.ZERO, 6)
		sph(0.015, Vector3(-0.4 + i * 0.3, 1.39, -7.0 + (i % 2) * 0.1), M["lamp"])
	var cl := light(Vector3(0.5, 1.6, -7.0), 0.3, 0.8, 4.0, Color(1.0, 0.65, 0.35))
	cl.set_meta("flicker", true)
	box(Vector3(w - 0.6, h - 0.3, 0.05), Vector3(0, (h - 0.3) * 0.5, -d + 0.45), M["black"])
	slot("smith", Vector3(w * 0.5 - 1.95, 0, -9.0), face(1, 0), HumanRig.Act.HAMMER, [Vector3(2.0, 0, -3.0), Vector3(w * 0.5 - 2.4, 0, -6.5)])
	slot("customer", Vector3(0.5, 0, -5.9), face(0, -1), HumanRig.Act.STAND, [Vector3(0.6, 0, -3.0)])
	place.open_from = 8.0
	place.open_to = 18.0


func _boarding() -> void:
	# sala de jantar com mesa comprida; cozinha no fundo; quartos em cima
	var tz := -5.6
	table(Vector3(0.8, 0, tz), 3.4, 1.0, M["polish"], true)
	for i in 4:
		var x := -0.5 + i * 0.88
		for s: float in [-1.0, 1.0]:
			var cp := Vector3(x, 0, tz + s * 0.82)
			chair(cp, face(0, -s))
			place_setting(Vector3(x, 0, tz + s * 0.3), face(0, -s), i % 2 == 0)
			slot("eat", cp, face(0, -s), HumanRig.Act.EAT, [Vector3(x, 0, tz + s * 1.6)])
	cyl(0.08, 0.1, 0.25, Vector3(0.8, 0.93, tz), M["china"], Vector3.ZERO, 10)
	box(Vector3(0.35, 0.12, 0.2), Vector3(1.6, 0.88, tz), M["bread"])
	chandelier(Vector3(0.8, UP - 1.1, tz), 5)
	stove(Vector3(w * 0.5 - 1.1, 0, -d + 0.8), 0.0, true)
	shelf(Vector3(w * 0.5 - 0.48, 0, -9.2), 2.0, 2.0, -PI / 2, "boxes")
	table(Vector3(2.4, 0, -d + 1.4), 1.2, 0.6)
	slot("cook", Vector3(w * 0.5 - 1.1, 0, -d + 1.75), 0.0, HumanRig.Act.COOK, [Vector3(2.6, 0, -8.0), Vector3(w * 0.5 - 1.1, 0, -9.0)])
	frame(Vector3(w * 0.5 - 0.3, 2.0, -4.5), Vector2(0.9, 0.6), -PI / 2, Color(0.45, 0.5, 0.35))
	# quartos de cima: duas camas por quarto, dois quartos
	var cx := -w * 0.5 + 2.9
	var xc := -w * 0.5 + 2.2
	var rd := (d - 0.5) * 0.5
	for i in 2:
		var z1 := -0.25 - i * rd
		var z0 := z1 - rd
		var dz := z1 - 1.3
		box(Vector3(0.1, h - UP, absf(z1 - (dz + 0.6))), Vector3(cx + 0.1, UP + (h - UP) * 0.5, (z1 + dz + 0.6) * 0.5), M["white"])
		col(Vector3(0.1, h - UP, absf(z1 - (dz + 0.6))), Vector3(cx + 0.1, UP + (h - UP) * 0.5, (z1 + dz + 0.6) * 0.5))
		box(Vector3(0.1, h - UP, absf((dz - 0.6) - z0)), Vector3(cx + 0.1, UP + (h - UP) * 0.5, (dz - 0.6 + z0) * 0.5), M["white"])
		col(Vector3(0.1, h - UP, absf((dz - 0.6) - z0)), Vector3(cx + 0.1, UP + (h - UP) * 0.5, (dz - 0.6 + z0) * 0.5))
		box(Vector3(0.1, h - UP - 2.2, 1.2), Vector3(cx + 0.1, UP + 2.2 + (h - UP - 2.2) * 0.5, dz), M["white"])
		if i > 0:
			box(Vector3(w * 0.5 - 0.25 - cx, h - UP, 0.1), Vector3((cx + w * 0.5) * 0.5, UP + (h - UP) * 0.5, z1), M["white"], Vector3.ZERO, true)
		for k in 2:
			var bz := z1 - 1.4 - k * 2.6
			if bz - 1.0 < z0:
				bz = z0 + 1.1
			var bs := bed(Vector3(w * 0.5 - 1.25, UP, bz), PI / 2)
			bs.via = [root.to_global(Vector3(xc, UP + Y, dz)), root.to_global(Vector3(cx + 0.9, UP + Y, dz)), root.to_global(Vector3(w * 0.5 - 2.4, UP + Y, bz))]
		wardrobe(Vector3(cx + 0.75, UP, z0 + 0.45), 0.0)
		washstand(Vector3(cx + 2.2, UP, z0 + 0.4), 0.0)
		light(Vector3((cx + w * 0.5) * 0.5, h - 0.5, (z0 + z1) * 0.5), 0.4, 1.0, 5.0)
	for b in place.slots:
		if b.tag == "bed":
			var v: Array[Vector3] = []
			for q: Vector3 in stairs_via():
				v.append(root.to_global(q + Vector3(0, Y, 0)))
			v.append_array(b.via)
			b.via = v
	place.open_from = 0.0
	place.open_to = 24.0


func _tailor() -> void:
	# manequins com vestidos e paletós, rolos de tecido, mesa de corte,
	# máquina de costura de pedal, espelho de corpo inteiro
	for i in 3:
		var mp := Vector3(-w * 0.5 + 1.0, 0, -2.2 - i * 1.4)
		var c := Color.from_hsv(0.6 + i * 0.25, 0.45, 0.45)
		cyl(0.02, 0.02, 0.9, mp + Vector3(0, 0.45, 0), M["polish"])
		cyl(0.2, 0.2, 0.03, mp + Vector3(0, 0.02, 0), M["polish"], Vector3.ZERO, 10)
		sph(0.17, mp + Vector3(0, 1.32, 0), MF.cloth_mat(c), Vector3(1.1, 1.5, 0.75))
		if i % 2 == 0:
			cyl(0.16, 0.42, 0.85, mp + Vector3(0, 0.62, 0), MF.cloth_mat(c), Vector3.ZERO, 14)
		else:
			sph(0.18, mp + Vector3(0, 1.0, 0), MF.cloth_mat(c.darkened(0.3)), Vector3(1.0, 1.4, 0.7))
		cyl(0.03, 0.03, 0.08, mp + Vector3(0, 1.6, 0), M["polish"])
	shelf(Vector3(0, 0, -d + 0.48), w - 2.0, 2.4, 0.0, "cloth")
	table(Vector3(0.6, 0, -6.0), 2.0, 1.0)
	box(Vector3(1.4, 0.01, 0.7), Vector3(0.5, 0.81, -6.0), MF.cloth_mat(Color(0.5, 0.45, 0.6)), Vector3(0, 0.1, 0))
	box(Vector3(0.18, 0.01, 0.04), Vector3(1.1, 0.82, -5.8), M["steel"], Vector3(0, 0.6, 0))
	# máquina de costura
	var sx := w * 0.5 - 1.0
	box(Vector3(0.6, 0.04, 1.0), Vector3(sx, 0.78, -8.0), M["polish"])
	for s: float in [-0.4, 0.4]:
		box(Vector3(0.05, 0.76, 0.05), Vector3(sx, 0.38, -8.0 + s), M["iron"], Vector3(0.15, 0, 0))
	box(Vector3(0.3, 0.04, 0.4), Vector3(sx, 0.1, -8.0), M["iron"])
	box(Vector3(0.12, 0.22, 0.4), Vector3(sx + 0.05, 0.95, -8.0), M["black"])
	box(Vector3(0.12, 0.08, 0.15), Vector3(sx + 0.05, 1.1, -7.85), M["black"])
	chair(Vector3(sx - 0.65, 0, -8.0), face(1, 0))
	box(Vector3(0.05, 1.8, 0.6), Vector3(w * 0.5 - 0.35, 1.1, -3.0), M["mirror"])
	box(Vector3(0.08, 1.9, 0.7), Vector3(w * 0.5 - 0.31, 1.1, -3.0), M["polish"])
	# chapeleiro
	cyl(0.03, 0.03, 1.7, Vector3(2.4, 0.85, -1.2), M["polish"])
	for k in 3:
		sph(0.16, Vector3(2.4 + cos(k * 2.1) * 0.2, 1.4 + k * 0.12, -1.2 + sin(k * 2.1) * 0.2), MF.cloth_mat(Color(0.25, 0.18, 0.12)), Vector3(1.3, 0.5, 1.3))
	chandelier(Vector3(0, h - 0.8, -5.0), 4)
	slot("tailor", Vector3(sx - 0.65, 0, -8.0), face(1, 0), HumanRig.Act.DESK, [Vector3(1.8, 0, -3.0), Vector3(2.2, 0, -8.0)])
	slot("customer", Vector3(w * 0.5 - 1.2, 0, -3.0), face(1, 0), HumanRig.Act.STAND, [Vector3(1.4, 0, -2.5)])
	slot("customer", Vector3(-0.4, 0, -6.8), face(0.3, 1), HumanRig.Act.STAND, [Vector3(-0.6, 0, -3.0)])
	place.open_from = 8.0
	place.open_to = 18.0


func _newspaper() -> void:
	# prensa de impressão de ferro, caixas de tipos, mesa do editor, varal de folhas
	var px := 1.2
	var pz := -8.0
	box(Vector3(1.6, 0.9, 1.0), Vector3(px, 0.45, pz), M["iron"], Vector3.ZERO, true)
	for s: float in [-0.75, 0.75]:
		box(Vector3(0.12, 1.9, 0.12), Vector3(px + s, 0.95, pz), M["iron"])
	box(Vector3(1.7, 0.18, 0.3), Vector3(px, 1.9, pz), M["iron"])
	box(Vector3(1.0, 0.1, 0.8), Vector3(px, 1.3, pz), M["steel"])
	cyl(0.04, 0.04, 0.6, Vector3(px, 1.6, pz), M["steel"])
	cyl(0.45, 0.45, 0.06, Vector3(px + 1.0, 1.2, pz), M["iron"], Vector3(0, 0, PI / 2), 16)
	box(Vector3(0.9, 0.02, 0.6), Vector3(px, 0.91, pz), M["paper"])
	# caixas de tipos inclinadas
	box(Vector3(0.7, 1.0, 2.4), Vector3(-w * 0.5 + 0.6, 0.5, -6.0), M["polish"], Vector3.ZERO, true)
	for i in 2:
		box(Vector3(0.6, 0.04, 1.1), Vector3(-w * 0.5 + 0.6, 1.1, -5.4 - i * 1.2), M["wood"], Vector3(0, 0, -0.35))
	# varal com folhas secando
	box(Vector3(w - 1.0, 0.01, 0.01), Vector3(0, 2.6, -3.0), M["sack"])
	for i in 9:
		box(Vector3(0.42, 0.55, 0.005), Vector3(-3.6 + i * 0.85, 2.32, -3.0), M["paper"], Vector3(0, 0, (i % 3 - 1) * 0.04))
	# pilhas de jornal
	for i in 4:
		box(Vector3(0.45, 0.15 + (i % 2) * 0.1, 0.32), Vector3(w * 0.5 - 0.8, 0.1 + i * 0.0, -2.2 - i * 0.6), M["paper"])
	table(Vector3(-1.8, 0, -d + 1.5), 1.6, 0.8, M["polish"])
	chair(Vector3(-1.8, 0, -d + 2.25), face(0, -1), M["leather"], true)
	lamp_table(Vector3(-1.2, 0.8, -d + 1.4))
	box(Vector3(0.5, 0.03, 0.35), Vector3(-2.0, 0.815, -d + 1.5), M["paper"], Vector3(0, 0.3, 0))
	frame(Vector3(w * 0.5 - 0.3, 2.0, -7.0), Vector2(0.8, 1.0), -PI / 2, Color(0.9, 0.88, 0.8))
	chandelier(Vector3(0, h - 0.8, -6.0), 4)
	slot("editor", Vector3(-1.8, 0, -d + 2.25), face(0, -1), HumanRig.Act.DESK, [Vector3(-1.0, 0, -4.0), Vector3(-1.8, 0, -d + 3.0)])
	slot("printer", Vector3(-w * 0.5 + 1.3, 0, -6.0), face(-1, 0), HumanRig.Act.SORT, [Vector3(-1.0, 0, -4.0)])
	slot("customer", Vector3(0.4, 0, -4.2), face(0.3, -1), HumanRig.Act.STAND, [Vector3(0.0, 0, -2.4)])
	place.open_from = 8.0
	place.open_to = 19.0


func _grocery() -> void:
	# bancas inclinadas com frutas e legumes, sacos, barris, balcão com balança
	for i in 3:
		var bp := Vector3(-w * 0.5 + 1.1, 0, -2.4 - i * 1.6)
		box(Vector3(1.2, 0.7, 1.3), bp + Vector3(0, 0.35, 0), M["wood"], Vector3.ZERO, true)
		box(Vector3(1.0, 0.06, 1.2), bp + Vector3(0.05, 0.78, 0), M["wood"], Vector3(0, 0, -0.3))
		var fm: Material = [M["apple"], M["orange"], M["potato"]][i]
		for k in 14:
			sph(0.05 if i < 2 else 0.055, bp + Vector3(-0.32 + (k % 5) * 0.16, 0.86 + (k % 5) * 0.045, -0.4 + floori(k / 5.0) * 0.3), fm)
	for i in 4:
		sph(0.13, Vector3(-w * 0.5 + 0.8 + (i % 2) * 0.28, 0.13, -8.0 - floori(i / 2.0) * 0.28), M["green_veg"])
	for i in 2:
		barrel(Vector3(-1.8 - i * 0.75, 0, -1.6))
	for i in 4:
		sack(Vector3(0.0 + i * 0.55, 0, -d + 1.0))
	counter(Vector3(w * 0.5 - 2.2, 0, -6.0), 4.0, 0.7, 1.0, PI / 2)
	box(Vector3(0.3, 0.2, 0.3), Vector3(w * 0.5 - 2.2, 1.1, -5.0), M["brass"])
	cyl(0.14, 0.14, 0.02, Vector3(w * 0.5 - 2.2, 1.22, -5.0), M["brass"], Vector3.ZERO, 14)
	shelf(Vector3(w * 0.5 - 0.48, 0, -6.5), 5.0, 2.4, -PI / 2)
	# linguiças e alhos pendurados
	box(Vector3(2.0, 0.03, 0.03), Vector3(w * 0.5 - 1.6, 2.6, -2.0), M["polish"])
	for i in 8:
		cyl(0.025, 0.025, 0.35, Vector3(w * 0.5 - 2.5 + i * 0.25, 2.4, -2.0), M["food"] if i % 2 == 0 else M["white"], Vector3.ZERO, 6)
	chandelier(Vector3(0, h - 0.8, -6.0), 4)
	slot("clerk", Vector3(w * 0.5 - 1.45, 0, -6.0), face(-1, 0), HumanRig.Act.WRITE, [Vector3(w * 0.5 - 2.9, 0, -2.6), Vector3(w * 0.5 - 1.3, 0, -3.4)])
	slot("customer", Vector3(w * 0.5 - 2.95, 0, -5.4), face(1, 0), HumanRig.Act.STAND, [Vector3(w * 0.5 - 3.4, 0, -3.0)])
	slot("customer", Vector3(-w * 0.5 + 2.1, 0, -4.0), face(-1, 0), HumanRig.Act.STAND, [Vector3(-1.0, 0, -3.0)])
	slot("customer", Vector3(-w * 0.5 + 2.1, 0, -5.6), face(-1, 0), HumanRig.Act.STAND, [Vector3(-1.0, 0, -4.5)])
	place.open_from = 7.0
	place.open_to = 19.0


func _church() -> void:
	# nave com bancos dos dois lados, corredor no meio, altar elevado,
	# cruz, velas, púlpito, harmônio e vitrais nas laterais
	for row in 7:
		var z := -3.4 - row * 1.5
		for s: float in [-1.0, 1.0]:
			var cxp := s * 2.6
			box(Vector3(3.0, 0.06, 0.42), Vector3(cxp, 0.45, z), M["polish"])
			box(Vector3(3.0, 0.55, 0.05), Vector3(cxp, 0.75, z + 0.22), M["polish"], Vector3(-0.1, 0, 0))
			for lx: float in [-1.4, 0.0, 1.4]:
				box(Vector3(0.05, 0.45, 0.4), Vector3(cxp + lx, 0.22, z), M["dark"])
			col(Vector3(3.0, 0.9, 0.5), Vector3(cxp, 0.45, z))
			for k in 3:
				var sxp := cxp + (k - 1) * 0.85
				slot("pew", Vector3(sxp, 0, z - 0.02), 0.0, HumanRig.Act.PRAY, [Vector3(0.0, 0, z + 0.75), Vector3(sxp, 0, z + 0.75)])
	# altar
	var az := -d + 1.6
	box(Vector3(w - 0.6, 0.3, 2.8), Vector3(0, 0.15, -d + 1.7), M["oak"], Vector3.ZERO, true)
	box(Vector3(2.0, 0.95, 0.8), Vector3(0, 0.78, az - 0.4), M["white"], Vector3.ZERO, true)
	box(Vector3(2.1, 0.03, 0.9), Vector3(0, 1.26, az - 0.4), M["linen"])
	box(Vector3(0.5, 0.9, 0.02), Vector3(0, 0.75, az + 0.01), MF.cloth_mat(Color(0.55, 0.1, 0.12)))
	box(Vector3(0.12, 2.0, 0.08), Vector3(0, 3.0, -d + 0.35), M["gold"])
	box(Vector3(1.0, 0.12, 0.08), Vector3(0, 3.5, -d + 0.35), M["gold"])
	for s: float in [-1.0, 1.0]:
		cyl(0.06, 0.08, 0.06, Vector3(s * 0.75, 1.3, az - 0.4), M["brass"], Vector3.ZERO, 8)
		cyl(0.03, 0.03, 0.4, Vector3(s * 0.75, 1.53, az - 0.4), M["candle"], Vector3.ZERO, 6)
		sph(0.02, Vector3(s * 0.75, 1.75, az - 0.4), M["lamp"])
		# castiçais altos
		cyl(0.02, 0.03, 1.3, Vector3(s * 1.6, 0.95, az), M["brass"], Vector3.ZERO, 6)
		cyl(0.03, 0.03, 0.3, Vector3(s * 1.6, 1.75, az), M["candle"], Vector3.ZERO, 6)
		sph(0.025, Vector3(s * 1.6, 1.92, az), M["lamp"])
	for s: float in [-1.0, 1.0]:
		var cl := light(Vector3(s * 1.0, 1.9, az - 0.2), 0.25, 0.7, 4.0, Color(1.0, 0.7, 0.4))
		cl.set_meta("flicker", true)
	# púlpito e harmônio
	box(Vector3(0.8, 1.2, 0.8), Vector3(-3.4, 0.9, -d + 3.4), M["polish"], Vector3.ZERO, true)
	box(Vector3(0.9, 0.06, 0.6), Vector3(-3.4, 1.55, -d + 3.3), M["polish"], Vector3(0.3, 0, 0))
	box(Vector3(1.3, 1.1, 0.55), Vector3(3.6, 0.85, -d + 3.6), M["polish"], Vector3(0, -PI / 2, 0), true)
	# vitrais (lado de dentro)
	for z: float in [-5.0, -9.0, -13.0]:
		for s: float in [-1.0, 1.0]:
			box(Vector3(0.03, 2.2, 1.0), Vector3(s * (w * 0.5 - 0.27), 2.6, z), MF.get_stained_mat())
			box(Vector3(0.06, 0.1, 1.1), Vector3(s * (w * 0.5 - 0.27), 3.75, z), M["oak"])
			box(Vector3(0.06, 0.1, 1.1), Vector3(s * (w * 0.5 - 0.27), 1.45, z), M["oak"])
	# rosácea nos fundos
	parts.append([MF.cyl_mesh(0.8, 0.8, 0.03, 24), MF.xf(Vector3(0, Y + 4.6, -d + 0.27), Vector3(PI / 2, 0, 0)), MF.get_stained_mat()])
	# corda do sino junto da entrada
	cyl(0.015, 0.015, h - 0.5, Vector3(1.4, (h - 0.5) * 0.5 + 0.5, -1.4), M["sack"], Vector3.ZERO, 5)
	chandelier(Vector3(0, h - 1.0, -6.0), 8)
	chandelier(Vector3(0, h - 1.0, -12.0), 8)
	slot("priest", Vector3(0, 0.3, az + 0.5), PI, HumanRig.Act.TALK, [Vector3(0, 0, -2.0), Vector3(0, 0, az + 1.6)])
	slot("priest_pray", Vector3(0, 0.3, az + 0.4), 0.0, HumanRig.Act.STAND, [Vector3(0, 0, -2.0), Vector3(0, 0, az + 1.6)])
	place.open_from = 6.0
	place.open_to = 21.0
