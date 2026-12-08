class_name Village
extends RefCounted
## Vilarejo de Poço Fundo, na estrada oeste, a uns 470 m de Pedra Seca.
## Diferente da cidade (madeira e fachadas falsas), aqui tudo é adobe: casas
## de teto plano com parapeito, vigas saindo da fachada, calhas de madeira,
## varandas cobertas de varas (ramadas), fornos de barro, réstias de pimenta e
## potes. Na praça de terra batida fica o poço que dá nome ao lugar; a capela
## de Santa Luzia tem campanário de parede (espadanha) com sino; do outro lado
## da estrada, a cantina com mesas na sombra; atrás dela, o curral.
##
## Sistema local: origem no centro do vilarejo, sobre a estrada; +X segue a
## estrada para oeste e +Z aponta para o lado da praça (norte).

var tb: TownBuilder
var root: Node3D
var C := Vector3.ZERO           # centro em coordenadas de mundo
var yaw := 0.0
var m_mud: ShaderMaterial
var m_wash: ShaderMaterial
var m_old: ShaderMaterial
var m_beam: ShaderMaterial
var m_pole: ShaderMaterial
var m_door: ShaderMaterial
var m_clay: StandardMaterial3D
var m_chili: StandardMaterial3D
var m_shadow: StandardMaterial3D
var waypoints: Array[Vector3] = []


static func build(builder: TownBuilder) -> Village:
	var v := Village.new()
	v.tb = builder
	v._build()
	return v


func _adobe_mat(col: Color, wash: float, decay: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/adobe.gdshader")
	m.set_shader_parameter("plaster", col)
	m.set_shader_parameter("whitewash", wash)
	m.set_shader_parameter("decay", decay)
	m.set_shader_parameter("ground_y", C.y)
	MF.wall_textures(m)
	return m


## Ponto local -> mundo, já na altura do chão.
func W(lx: float, lz: float, up := 0.0) -> Vector3:
	var p := C + Basis(Vector3.UP, yaw) * Vector3(lx, 0, lz)
	p.y = tb.terrain.get_height(p.x, p.z) + up
	return p


## Altura local do chão sob um ponto local.
func gy(lx: float, lz: float) -> float:
	return W(lx, lz).y - C.y


func _node(lx: float, lz: float, face: float) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(lx, gy(lx, lz), lz)
	n.rotation.y = face
	root.add_child(n)
	return n


func _build() -> void:
	var c2: Vector2 = Terrain.SITES["village"]
	C = Vector3(c2.x, tb.terrain.get_height(c2.x, c2.y), c2.y)
	# direção da estrada (oeste) a partir do traçado
	var d := Vector2(-200, 30).normalized()
	yaw = atan2(-d.y, d.x)
	root = Node3D.new()
	root.name = "PocoFundo"
	root.position = C
	root.rotation.y = yaw
	tb.add_child(root)
	m_mud = _adobe_mat(Color(0.7, 0.53, 0.37), 0.0, 0.55)
	m_wash = _adobe_mat(Color(0.74, 0.6, 0.45), 0.7, 0.4)
	m_old = _adobe_mat(Color(0.64, 0.48, 0.34), 0.25, 0.85)
	m_beam = MF.wood_mat(Color(0.3, 0.2, 0.13), Color(0.42, 0.3, 0.2), 1, 0.0, Color.BLACK, 0.1)
	m_pole = MF.wood_mat(Color(0.45, 0.36, 0.26), Color(0.58, 0.48, 0.36), 1, 0.0, Color.BLACK, 0.06)
	m_door = MF.wood_mat(Color(0.32, 0.22, 0.15), Color(0.4, 0.29, 0.2), 1, 0.55, Color(0.25, 0.38, 0.45), 0.12)
	m_clay = MF.mat(Color(0.66, 0.36, 0.22), 0.85)
	m_chili = MF.mat(Color(0.55, 0.06, 0.04), 0.55)
	m_shadow = MF.mat(Color(0.03, 0.025, 0.02), 1.0)

	_well(0.0, 12.0)
	_chapel(0.0, 26.0)
	_cantina(0.0, -7.5)
	# casas ao longo da estrada e em volta da praça
	var houses := [
		# x, z, virada, largura, fundo, altura, material, ramada, forno
		[16.5, 13.0, -PI / 2, 7.0, 6.0, 3.1, 1, true, false],
		[-16.5, 13.5, PI / 2, 6.5, 6.5, 3.0, 0, false, true],
		[27.0, 7.5, PI, 8.0, 6.5, 3.2, 0, true, true],
		[41.0, 8.0, PI, 6.0, 5.5, 2.9, 2, false, false],
		[-27.0, 7.5, PI, 7.5, 6.0, 3.3, 1, false, false],
		[-41.0, 8.5, PI, 6.5, 6.0, 3.0, 2, true, true],
		[19.0, -8.0, 0.0, 7.0, 6.0, 3.0, 2, false, true],
		[34.0, -8.5, 0.0, 8.5, 6.5, 3.4, 1, true, false],
		[-20.0, -7.5, 0.0, 6.5, 6.0, 3.0, 0, true, false],
		[-36.0, -8.0, 0.0, 7.0, 6.5, 3.2, 2, false, true],
	]
	for i in houses.size():
		var h: Array = houses[i]
		var mat: ShaderMaterial = [m_mud, m_wash, m_old][int(h[6])]
		_house(h[0], h[1], h[2], h[3], h[4], h[5], mat, h[7], h[8], i)
	_corral(-6.0, -27.0)
	# carroção parado ao lado da cantina e catavento atrás das casas
	var wg := W(12.0, -13.5)
	tb._wagon(tb, wg, yaw + 0.4)
	var wm := W(48.0, -19.0)
	tb._windmill(wm)
	# placas nas duas pontas
	for e: Array in [[58.0, 5.2, PI / 2], [-58.0, -5.2, -PI / 2]]:
		var n := _node(e[0], e[1], e[2])
		for s in [-1, 1]:
			MF.add_box(n, Vector3(0.18, 3.4, 0.18), Vector3(s * 1.5, 1.7, 0), tb.m_dark)
		MF.add_box(n, Vector3(3.5, 0.95, 0.08), Vector3(0, 2.8, 0), tb.m_weathered)
		tb._sign(n, "POÇO FUNDO", Vector3(0, 2.95, 0.05), 84)
		tb._sign(n, "Pop. 46", Vector3(0, 2.52, 0.05), 44)
	# potes, bancos e lenha espalhados
	var rng := tb.rng
	for i in 10:
		var lx := rng.randf_range(-44, 44)
		var lz := (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(4.6, 5.6)
		if absf(lx) < 9.0:
			continue
		_pot(lx, lz, rng.randf_range(0.18, 0.3))
	# caminhos dos moradores: praça, frente das casas e da cantina
	for p: Vector2 in [Vector2(0, 7), Vector2(-6, 10), Vector2(6, 10), Vector2(-5, 16), Vector2(5, 17), Vector2(0, 21),
			Vector2(-14, 4.5), Vector2(14, 4.5), Vector2(-28, 4.6), Vector2(28, 4.6), Vector2(-40, 4.8), Vector2(40, 4.8),
			Vector2(-8, -4.2), Vector2(8, -4.2), Vector2(-20, -4.4), Vector2(20, -4.4), Vector2(-34, -4.6), Vector2(34, -4.6), Vector2(2, -5.6)]:
		waypoints.append(W(p.x, p.y, 0.05))
	tb.points["village"] = W(0, 9)
	tb.points["village_well"] = W(0, 12)
	tb.points["village_cantina"] = W(0, -4.2, 0.1)


# ------------------------------------------------------------ peças
func _beams(n: Node3D, w: float, h: float, z: float, count: int) -> void:
	# vigas redondas do teto saindo pela fachada, com as pontas gastas
	for i in count:
		var x := -w * 0.5 + w * (float(i) + 0.5) / count
		MF.add_cyl(n, 0.085, 0.095, 0.55, Vector3(x, h - 0.32, z + 0.22), m_beam, Vector3(PI / 2, 0, 0), 8)


func _parapet(n: Node3D, w: float, d: float, h: float, mat: Material) -> void:
	# parapeito irregular em volta do teto plano, com o teto por dentro
	var t := 0.28
	var hp := 0.42
	for s in [-1, 1]:
		MF.add_box(n, Vector3(w, hp, t), Vector3(0, h + hp * 0.5, -d * 0.5 + s * (d * 0.5 - t * 0.5)), mat)
		MF.add_box(n, Vector3(t, hp, d), Vector3(s * (w * 0.5 - t * 0.5), h + hp * 0.5, -d * 0.5), mat)
	MF.add_box(n, Vector3(w - 0.3, 0.12, d - 0.3), Vector3(0, h + 0.06, -d * 0.5), tb.m_roof)
	# ombros arredondados nas quinas da frente
	for s in [-1, 1]:
		MF.add_box(n, Vector3(0.5, 0.18, 0.5), Vector3(s * (w * 0.5 - 0.25), h + hp + 0.06, -0.25), mat)
	# calhas de madeira para a água da chuva
	for s in [-0.3, 0.3]:
		MF.add_box(n, Vector3(0.16, 0.12, 0.8), Vector3(s * w, h + 0.1, -d - 0.32), m_beam, Vector3(-0.12, 0, 0))


func _door(n: Node3D, x: float, h := 2.05, w := 1.0) -> void:
	MF.add_box(n, Vector3(w + 0.1, h + 0.05, 0.12), Vector3(x, h * 0.5, -0.05), m_shadow)
	MF.add_box(n, Vector3(w, h, 0.07), Vector3(x, h * 0.5, 0.0), m_door)
	# verga de madeira saliente
	MF.add_box(n, Vector3(w + 0.7, 0.18, 0.24), Vector3(x, h + 0.12, 0.06), m_beam)
	MF.add_sphere(n, 0.035, Vector3(x + w * 0.35, h * 0.48, 0.06), tb.m_iron)


func _small_window(n: Node3D, x: float, y: float) -> void:
	MF.add_box(n, Vector3(0.72, 0.82, 0.1), Vector3(x, y, 0.0), m_shadow)
	MF.add_box(n, Vector3(1.1, 0.14, 0.22), Vector3(x, y + 0.5, 0.06), m_beam)
	MF.add_box(n, Vector3(0.9, 0.08, 0.2), Vector3(x, y - 0.46, 0.06), m_beam)
	for i in 3:
		MF.add_cyl(n, 0.022, 0.022, 0.8, Vector3(x - 0.2 + i * 0.2, y, 0.05), m_pole, Vector3.ZERO, 6)
	# postigos de madeira abertos
	for s in [-1, 1]:
		MF.add_box(n, Vector3(0.34, 0.78, 0.04), Vector3(x + s * 0.56, y, 0.07), m_door, Vector3(0, s * 0.12, 0))


func _ristra(n: Node3D, p: Vector3) -> void:
	# réstia de pimentas vermelhas penduradas
	MF.add_cyl(n, 0.012, 0.012, 0.25, p + Vector3(0, -0.1, 0), tb.m_rope, Vector3.ZERO, 5)
	MF.add_cyl(n, 0.08, 0.055, 0.85, p + Vector3(0, -0.65, 0), m_chili, Vector3.ZERO, 7)
	MF.add_cyl(n, 0.0, 0.055, 0.12, p + Vector3(0, -1.13, 0), m_chili, Vector3(PI, 0, 0), 7)


func _ramada(n: Node3D, w: float, depth: float, h: float) -> void:
	# varanda de postes e varas finas (latillas) na frente da casa
	for s in [-1, 1]:
		MF.add_cyl(n, 0.08, 0.1, h, Vector3(s * (w * 0.5 - 0.3), h * 0.5, depth), m_pole, Vector3.ZERO, 7)
	MF.add_cyl(n, 0.09, 0.09, w, Vector3(0, h, depth), m_beam, Vector3(0, 0, PI / 2), 7)
	var cnt := int(depth / 0.5)
	for i in cnt + 1:
		var z := depth * float(i) / cnt
		MF.add_cyl(n, 0.05, 0.05, w, Vector3(0, h + 0.1, z), m_pole, Vector3(0, 0, PI / 2), 5)
	for i in 9:
		var x := -w * 0.5 + w * float(i) / 8.0
		MF.add_cyl(n, 0.035, 0.035, depth + 0.4, Vector3(x, h + 0.17, depth * 0.5), m_pole, Vector3(PI / 2, 0, 0), 5)
	# banco encostado na parede
	MF.add_box(n, Vector3(1.8, 0.08, 0.4), Vector3(-w * 0.25, 0.45, 0.35), m_beam)
	for s in [-1, 1]:
		MF.add_box(n, Vector3(0.08, 0.45, 0.35), Vector3(-w * 0.25 + s * 0.8, 0.22, 0.35), m_beam)


func _horno(n: Node3D, p: Vector3) -> void:
	# forno de barro em forma de colmeia
	MF.add_cyl(n, 0.95, 1.0, 0.45, p + Vector3(0, 0.22, 0), m_old, Vector3.ZERO, 14)
	MF.add_sphere(n, 0.85, p + Vector3(0, 0.45, 0), m_mud, Vector3(1, 0.85, 1), 14)
	MF.add_box(n, Vector3(0.42, 0.42, 0.2), p + Vector3(0, 0.66, 0.74), m_shadow)
	MF.add_cyl(n, 0.07, 0.07, 0.2, p + Vector3(0.1, 1.2, -0.1), m_shadow, Vector3.ZERO, 6)


func _pot(lx: float, lz: float, r: float) -> void:
	var n := _node(lx, lz, tb.rng.randf() * TAU)
	MF.add_sphere(n, r, Vector3(0, r * 1.1, 0), m_clay, Vector3(1, 1.15, 1), 10)
	MF.add_cyl(n, r * 0.55, r * 0.6, r * 0.35, Vector3(0, r * 2.35, 0), m_clay, Vector3.ZERO, 10)


func _house(lx: float, lz: float, face: float, w: float, d: float, h: float, mat: ShaderMaterial, ramada: bool, horno: bool, idx: int) -> void:
	var n := _node(lx, lz, face)
	var body := tb._body(n)
	# rodapé de pedra e corpo de adobe com paredes levemente inclinadas
	MF.add_box(n, Vector3(w + 0.16, 0.3, d + 0.16), Vector3(0, 0.08, -d * 0.5), tb.m_stone)
	MF.add_box(n, Vector3(w, h, d), Vector3(0, h * 0.5, -d * 0.5), mat)
	MF.add_box(n, Vector3(w + 0.14, h * 0.45, d + 0.14), Vector3(0, h * 0.22, -d * 0.5), mat)
	MF.add_collision_box(body, Vector3(w, h + 0.4, d), Vector3(0, (h + 0.4) * 0.5, -d * 0.5))
	_parapet(n, w, d, h, mat)
	_beams(n, w, h, 0.0, int(w / 0.85))
	var dx := (-0.9 if idx % 2 == 0 else 0.8)
	_door(n, dx)
	_small_window(n, dx + (1.9 if dx < 0 else -1.9), 1.45)
	if w > 7.0:
		_small_window(n, -dx * 1.6 + (1.0 if dx < 0 else -1.0), 1.45)
	_ristra(n, Vector3(dx + 0.85, h - 0.32, 0.45))
	if idx % 3 == 0:
		_ristra(n, Vector3(dx - 0.85, h - 0.32, 0.45))
	if ramada:
		_ramada(n, w * 0.8, 2.4, 2.45)
	if horno:
		_horno(n, Vector3(w * 0.5 + 1.4, 0, -1.2))
	# chaminé baixa de adobe
	MF.add_box(n, Vector3(0.6, 0.9, 0.6), Vector3(w * 0.3, h + 0.6, -d * 0.7), mat)
	MF.add_box(n, Vector3(0.3, 0.1, 0.3), Vector3(w * 0.3, h + 1.07, -d * 0.7), m_shadow)


func _chapel(lx: float, lz: float) -> void:
	var n := _node(lx, lz, PI)
	var body := tb._body(n)
	var w := 8.0
	var d := 14.0
	var h := 6.0
	var mat := m_wash
	MF.add_box(n, Vector3(w + 0.2, 0.35, d + 0.2), Vector3(0, 0.1, -d * 0.5), tb.m_stone)
	MF.add_box(n, Vector3(w, h, d), Vector3(0, h * 0.5, -d * 0.5), mat)
	MF.add_collision_box(body, Vector3(w, h + 0.5, d), Vector3(0, (h + 0.5) * 0.5, -d * 0.5))
	_parapet(n, w, d, h, mat)
	# contrafortes inclinados nas quinas da frente e nas laterais
	for s in [-1, 1]:
		MF.add_box(n, Vector3(1.0, h * 0.85, 1.3), Vector3(s * (w * 0.5 + 0.2), h * 0.42, -0.4), mat, Vector3(0, 0, s * 0.06))
		for z in [-5.0, -10.0]:
			MF.add_box(n, Vector3(0.9, h * 0.7, 1.0), Vector3(s * (w * 0.5 + 0.25), h * 0.33, z), mat, Vector3(0, 0, s * 0.07))
	# espadanha: parede do campanário sobre a fachada, com arco e sino
	var eb := h + 0.4
	MF.add_box(n, Vector3(4.2, 1.2, 0.6), Vector3(0, eb + 0.6, -0.3), mat)
	for s in [-1, 1]:
		MF.add_box(n, Vector3(1.1, 1.8, 0.6), Vector3(s * 1.55, eb + 2.1, -0.3), mat)
	MF.add_box(n, Vector3(4.2, 0.7, 0.6), Vector3(0, eb + 3.35, -0.3), mat)
	MF.add_cyl(n, 1.0, 1.0, 0.6, Vector3(0, eb + 3.7, -0.3), mat, Vector3(PI / 2, 0, 0), 16)
	MF.add_box(n, Vector3(2.0, 0.3, 0.62), Vector3(0, eb + 3.6, -0.3), mat)
	# sino de bronze pendurado no arco, com a trave
	MF.add_cyl(n, 0.05, 0.05, 2.2, Vector3(0, eb + 2.9, -0.3), m_beam, Vector3(0, 0, PI / 2), 6)
	var bronze := MF.metal_mat(Color(0.5, 0.38, 0.18))
	MF.add_cyl(n, 0.16, 0.36, 0.55, Vector3(0, eb + 2.5, -0.3), bronze, Vector3.ZERO, 14)
	MF.add_cyl(n, 0.37, 0.37, 0.06, Vector3(0, eb + 2.2, -0.3), bronze, Vector3.ZERO, 14)
	MF.add_sphere(n, 0.06, Vector3(0, eb + 2.17, -0.3), tb.m_iron)
	# cruz no alto
	MF.add_box(n, Vector3(0.14, 1.3, 0.14), Vector3(0, eb + 5.15, -0.3), m_beam)
	MF.add_box(n, Vector3(0.7, 0.14, 0.14), Vector3(0, eb + 5.4, -0.3), m_beam)
	# porta dupla em arco, janela redonda (óculo) e sacada de madeira
	MF.add_box(n, Vector3(2.4, 3.0, 0.14), Vector3(0, 1.5, -0.05), m_shadow)
	MF.add_cyl(n, 1.2, 1.2, 0.14, Vector3(0, 3.0, -0.05), m_shadow, Vector3(PI / 2, 0, 0), 16)
	for s in [-1, 1]:
		MF.add_box(n, Vector3(1.05, 2.9, 0.08), Vector3(s * 0.56, 1.45, 0.02), m_door)
	MF.add_cyl(n, 0.55, 0.55, 0.12, Vector3(0, 4.7, 0.0), m_shadow, Vector3(PI / 2, 0, 0), 14)
	MF.add_cyl(n, 0.62, 0.62, 0.1, Vector3(0, 4.7, 0.04), m_beam, Vector3(PI / 2, 0, 0), 14)
	_beams(n, w, h, 0.0, 9)
	tb._sign(n, "CAPELA DE SANTA LUZIA", Vector3(0, 5.75, 0.18), 64, Color(0.3, 0.22, 0.15), Color(0.95, 0.92, 0.85))
	tb._lamp(n, Vector3(1.7, 3.0, 0.3), 1.8, 12.0)
	# murinho do adro
	for s in [-1, 1]:
		MF.add_box(n, Vector3(0.45, 0.9, 5.0), Vector3(s * (w * 0.5 + 1.4), 0.45, 2.6), m_old)


func _cantina(lx: float, lz: float) -> void:
	var n := _node(lx, lz, 0.0)
	var body := tb._body(n)
	var w := 13.0
	var d := 8.5
	var h := 3.6
	var mat := m_mud
	MF.add_box(n, Vector3(w + 0.16, 0.3, d + 0.16), Vector3(0, 0.08, -d * 0.5), tb.m_stone)
	MF.add_box(n, Vector3(w, h, d), Vector3(0, h * 0.5, -d * 0.5), mat)
	MF.add_collision_box(body, Vector3(w, h + 0.4, d), Vector3(0, (h + 0.4) * 0.5, -d * 0.5))
	_parapet(n, w, d, h, mat)
	_beams(n, w, h, 0.0, 14)
	# frontão escalonado com o nome
	MF.add_box(n, Vector3(5.0, 0.9, 0.3), Vector3(0, h + 0.85, -0.15), mat)
	MF.add_box(n, Vector3(2.6, 0.5, 0.3), Vector3(0, h + 1.5, -0.15), mat)
	tb._sign(n, "CANTINA DO POÇO", Vector3(0, h + 0.85, 0.05), 74, Color(0.35, 0.12, 0.08), Color(0.95, 0.85, 0.6))
	_door(n, 0.0, 2.3, 1.6)
	for x in [-4.2, -2.2, 2.2, 4.2]:
		_small_window(n, x, 1.5)
	_ristra(n, Vector3(-1.3, h - 0.32, 0.45))
	_ristra(n, Vector3(1.3, h - 0.32, 0.45))
	_ramada(n, w * 0.92, 3.0, 2.6)
	tb._lamp(n, Vector3(0, 2.4, 2.9), 2.2, 14.0)
	# mesas e banquinhos na sombra, barris e uma carroça de lenha
	for x in [-4.0, 3.5]:
		MF.add_cyl(n, 0.6, 0.6, 0.06, Vector3(x, 0.78, 1.9), m_beam, Vector3.ZERO, 12)
		MF.add_cyl(n, 0.07, 0.1, 0.78, Vector3(x, 0.39, 1.9), m_beam, Vector3.ZERO, 6)
		for a in 3:
			var o := Vector3(cos(a * 2.1), 0, sin(a * 2.1)) * 0.95
			MF.add_cyl(n, 0.2, 0.2, 0.45, Vector3(x, 0.22, 1.9) + o, m_pole, Vector3.ZERO, 8)
		MF.add_cyl(n, 0.05, 0.04, 0.22, Vector3(x + 0.15, 0.92, 1.85), MF.mat(Color(0.25, 0.4, 0.3), 0.15), Vector3.ZERO, 8)
	tb._barrel(n, Vector3(w * 0.5 - 0.6, 0, 0.6))
	tb._barrel(n, Vector3(w * 0.5 - 0.6, 0, 1.4))
	tb._hitching_post(n, Vector3(-w * 0.5 + 1.5, 0, 4.0))


func _well(lx: float, lz: float) -> void:
	var n := _node(lx, lz, 0.0)
	var body := tb._body(n)
	var stone := MF.masonry_mat(Color(0.9, 0.86, 0.82), 1.8)
	# bocal de pedra, água escura lá no fundo
	MF.add_cyl(n, 1.15, 1.25, 0.85, Vector3(0, 0.42, 0), stone, Vector3.ZERO, 20)
	MF.add_cyl(n, 1.2, 1.2, 0.12, Vector3(0, 0.88, 0), tb.m_stone, Vector3.ZERO, 20)
	MF.add_cyl(n, 0.85, 0.85, 0.05, Vector3(0, 0.92, 0), m_shadow, Vector3.ZERO, 18)
	MF.add_collision_cyl(body, 1.25, 0.95, Vector3(0, 0.47, 0))
	# armação com telhadinho, sarilho com corda e balde
	for s in [-1, 1]:
		MF.add_box(n, Vector3(0.18, 2.5, 0.18), Vector3(s * 1.15, 1.25, 0), m_beam)
	MF.add_cyl(n, 0.11, 0.11, 2.5, Vector3(0, 1.85, 0), m_pole, Vector3(0, 0, PI / 2), 10)
	MF.add_box(n, Vector3(0.05, 0.4, 0.05), Vector3(1.32, 1.68, 0.0), tb.m_iron)
	MF.add_cyl(n, 0.13, 0.13, 0.7, Vector3(0, 1.85, 0), tb.m_rope, Vector3(0, 0, PI / 2), 10)
	MF.add_cyl(n, 0.015, 0.015, 0.55, Vector3(0, 1.5, 0), tb.m_rope, Vector3.ZERO, 5)
	MF.add_cyl(n, 0.17, 0.14, 0.3, Vector3(0, 1.1, 0), MF.wood_mat(Color(0.4, 0.28, 0.17), Color(0.5, 0.36, 0.22), 1), Vector3.ZERO, 10)
	for s in [-1, 1]:
		MF.add_box(n, Vector3(2.9, 0.1, 1.05), Vector3(0, 2.7, s * 0.42), tb.m_roof, Vector3(s * 0.55, 0, 0))
	tb._sign(n, "POÇO", Vector3(0, 2.25, 0.12), 46)
	# cocho para os animais ao lado
	tb._trough(n, Vector3(2.6, 0, 0.6), PI / 2)


func _corral(lx: float, lz: float) -> void:
	var c := Vector2(lx, lz)
	var pts: Array[Vector3] = []
	for i in 12:
		var a := TAU * i / 12.0
		var q := c + Vector2(cos(a) * 10.5, sin(a) * 8.0)
		pts.append(W(q.x, q.y))
	for i in pts.size():
		if i == 3:
			continue      # porteira aberta
		tb._fence_line(tb, pts[i], pts[(i + 1) % pts.size()], 1.25)
	var coats := [Color(0.5, 0.42, 0.34), Color(0.22, 0.16, 0.12), Color(0.72, 0.66, 0.58)]
	for i in 3:
		var q := W(lx + tb.rng.randf_range(-5, 5), lz + tb.rng.randf_range(-3.5, 3.5))
		tb._decor_horse(q, tb.rng.randf() * TAU, coats[i])
	for i in 5:
		var q := W(lx + 6.5 + tb.rng.randf_range(-1.5, 1.5), lz - 4.0 + tb.rng.randf_range(-1.5, 1.5))
		MF.add_box(tb, Vector3(1.2, 0.6, 0.8), q + Vector3(0, 0.3, 0), MF.mat(Color(0.8, 0.68, 0.35), 1.0), Vector3(0, tb.rng.randf() * PI, 0))
