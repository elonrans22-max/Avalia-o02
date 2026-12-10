class_name Windmill
extends Node3D
## Catavento de fazenda: torre treliçada de madeira com escada e plataforma,
## roda de pás de chapa galvanizada, leme que vira a roda contra o vento,
## manivela que sobe e desce a vara da bomba e caixa d'água com cocho.
## A roda acelera e desacelera com as rajadas (Game.wind_gust) com inércia;
## quando o vento passa do limite o leme dobra e a roda sai do vento (como
## os de verdade fazem para não se quebrar). O rangido acompanha a rotação
## (volume e tom do som em laço sobem com a velocidade da roda).

const TOWER_H := 9.0
const BASE_HALF := 1.35
const TOP_HALF := 0.38
const WHEEL_R := 1.85
const BLADES := 18
const STROKE := 0.09

var tank := true
var rust := 0.35
var seed_v := 0

var _head: Node3D
var _rotor: Node3D
var _tail: Node3D
var _rod: Node3D
var _crank: Node3D
var _water: MeshInstance3D
var _snd: AudioStreamPlayer3D
var _omega := 0.0
var _angle := 0.0
var _yaw := 0.0
var _furl := 0.0
var _t := 0.0

static var _cache := {}


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	_angle = rng.randf() * TAU
	_build(rng)
	_yaw = atan2(Game.wind_dir.x, Game.wind_dir.z)
	_head.rotation.y = _yaw
	_snd = AudioStreamPlayer3D.new()
	_snd.position = Vector3(0, TOWER_H, 0)
	_snd.unit_size = 6.0
	_snd.max_distance = 70.0
	_snd.volume_db = -8.0
	_snd.bus = &"Master"
	_snd.set_meta("loop_name", "windmill_loop")
	_snd.add_to_group("ambient_emitters")
	add_child(_snd)


# ------------------------------------------------------------ geometria
static func _beam(parts: Array, a: Vector3, b: Vector3, w: float, d: float, m: Material) -> void:
	var dir := b - a
	var L := dir.length()
	var y := dir / L
	var x := Vector3.UP.cross(y)
	if x.length() < 0.01:
		x = Vector3.RIGHT
	x = x.normalized()
	var z := x.cross(y).normalized()
	parts.append([MF.box_mesh(Vector3(w, L, d)), Transform3D(Basis(x, y, z), (a + b) * 0.5), m])


static func _leg(i: int, t: float) -> Vector3:
	var ang := PI * 0.25 + PI * 0.5 * i
	var h := lerpf(BASE_HALF, TOP_HALF, t) * sqrt(2.0)
	return Vector3(cos(ang) * h, t * TOWER_H, sin(ang) * h)


static func _tower_mesh(rust_v: float) -> ArrayMesh:
	var key := "tower_%.2f" % rust_v
	if _cache.has(key):
		return _cache[key]
	var wood := MF.wood_mat(Color(0.4, 0.33, 0.26), Color(0.56, 0.49, 0.41), 1)
	var dark := MF.wood_mat(Color(0.3, 0.24, 0.19), Color(0.44, 0.37, 0.3), 0)
	var iron := _galv(rust_v + 0.25)
	var parts: Array = []
	# pernas (inclinadas para dentro) com sapatas de pedra
	for i in 4:
		_beam(parts, _leg(i, 0.0), _leg(i, 1.0), 0.15, 0.15, wood)
		parts.append([MF.box_mesh(Vector3(0.45, 0.3, 0.45)), Transform3D(Basis(), _leg(i, 0.0) + Vector3(0, 0.05, 0)), MF.rock_mat(1)])
	# cintas horizontais e diagonais em X em cada face
	var levels := [0.06, 0.26, 0.47, 0.68, 0.86, 1.0]
	for li in levels.size():
		var t: float = levels[li]
		for i in 4:
			_beam(parts, _leg(i, t), _leg((i + 1) % 4, t), 0.09, 0.05, wood)
		if li > 0:
			var t0: float = levels[li - 1]
			for i in 4:
				_beam(parts, _leg(i, t0), _leg((i + 1) % 4, t), 0.035, 0.035, iron)
				_beam(parts, _leg((i + 1) % 4, t0), _leg(i, t), 0.035, 0.035, iron)
	# escada numa face (entre as pernas 0 e 1)
	var la := _leg(0, 0.0).lerp(_leg(1, 0.0), 0.3)
	var lb := _leg(0, 0.0).lerp(_leg(1, 0.0), 0.7)
	var ta := _leg(0, 1.0).lerp(_leg(1, 1.0), 0.3)
	var tb := _leg(0, 1.0).lerp(_leg(1, 1.0), 0.7)
	var out := (la + lb).normalized() * Vector3(1, 0, 1)
	out = out.normalized() * 0.12
	_beam(parts, la + out, ta + out, 0.06, 0.04, dark)
	_beam(parts, lb + out, tb + out, 0.06, 0.04, dark)
	var rungs := 26
	for r in rungs:
		var t := (float(r) + 0.6) / float(rungs + 0.5)
		var p0 := (la + out).lerp(ta + out, t)
		var p1 := (lb + out).lerp(tb + out, t)
		_beam(parts, p0, p1, 0.035, 0.035, dark)
	# plataforma de tábuas e guarda-corpo
	var py := TOWER_H - 0.35
	for k in 7:
		var x := -0.85 + k * 0.283
		parts.append([MF.box_mesh(Vector3(0.26, 0.04, 1.8)), Transform3D(Basis(), Vector3(x, py, 0)), dark])
	for i in 4:
		var c := _leg(i, 1.0) * Vector3(2.35, 1.0, 2.35)
		c.y = py
		_beam(parts, c, c + Vector3(0, 0.9, 0), 0.06, 0.06, dark)
		var c2 := _leg((i + 1) % 4, 1.0) * Vector3(2.35, 1.0, 2.35)
		c2.y = py
		_beam(parts, c + Vector3(0, 0.88, 0), c2 + Vector3(0, 0.88, 0), 0.05, 0.05, dark)
	# cano da bomba e base da bomba
	parts.append([MF.cyl_mesh(0.07, 0.07, 0.9, 10), Transform3D(Basis(), Vector3(0, 0.45, 0)), iron])
	parts.append([MF.cyl_mesh(0.12, 0.14, 0.18, 12), Transform3D(Basis(), Vector3(0, 0.09, 0)), iron])
	parts.append([MF.cyl_mesh(0.035, 0.035, 0.9, 8), X(Vector3(0.45, 0.72, 0), Vector3(0, 0, PI / 2)), iron])
	parts.append([MF.cyl_mesh(0.045, 0.045, TOWER_H - 1.0, 8), Transform3D(Basis(), Vector3(0, 0.95 + (TOWER_H - 1.0) * 0.5 - 0.5, 0)), iron])
	var m := MF.merge(parts)
	_cache[key] = m
	return m


static func X(pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot) * Basis.from_scale(scl), pos)


static func _galv(r: float, paint := 0.0) -> ShaderMaterial:
	var key := "galv_%.2f_%.2f" % [r, paint]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/galvanized.gdshader")
	m.set_shader_parameter("rust", r)
	m.set_shader_parameter("paint", paint)
	_cache[key] = m
	return m


static func _wheel_mesh(rust_v: float) -> ArrayMesh:
	var key := "wheel_%.2f" % rust_v
	if _cache.has(key):
		return _cache[key]
	var iron := _galv(rust_v)
	var dark := _galv(rust_v + 0.3)
	var parts: Array = []
	# cubo
	parts.append([MF.cyl_mesh(0.14, 0.14, 0.22, 14), X(Vector3.ZERO, Vector3(PI / 2, 0, 0)), dark])
	parts.append([MF.cyl_mesh(0.06, 0.1, 0.12, 10), X(Vector3(0, 0, -0.16), Vector3(PI / 2, 0, 0)), dark])
	# braços (6) e dois aros
	for i in 6:
		var a := TAU * i / 6.0
		var d := Vector3(cos(a), sin(a), 0)
		_beam(parts, d * 0.12 + Vector3(0, 0, 0.05), d * WHEEL_R + Vector3(0, 0, 0.0), 0.05, 0.02, dark)
		_beam(parts, d * 0.12 + Vector3(0, 0, -0.08), d * WHEEL_R * 0.55 + Vector3(0, 0, 0.0), 0.035, 0.015, dark)
	for ring: float in [0.55, 1.0]:
		var rr := ring * WHEEL_R
		var segs := 36
		for s in segs:
			var a0 := TAU * s / segs
			var a1 := TAU * (s + 1) / segs
			_beam(parts, Vector3(cos(a0), sin(a0), 0) * rr, Vector3(cos(a1), sin(a1), 0) * rr, 0.035, 0.012, dark)
	# pás curvas: duas chapas em ângulos diferentes (perfil arqueado)
	for i in BLADES:
		var a := TAU * (i + 0.5) / BLADES
		var rot := Basis(Vector3.BACK, a - PI / 2)
		for half in 2:
			var r0 := lerpf(WHEEL_R * 0.5, WHEEL_R * 0.98, half * 0.5)
			var r1 := lerpf(WHEEL_R * 0.5, WHEEL_R * 0.98, half * 0.5 + 0.5)
			var w := lerpf(0.2, 0.36, (r0 + r1) * 0.5 / WHEEL_R)
			var pitch := 0.62 - half * 0.14
			var b := rot * Basis(Vector3.UP, pitch)
			parts.append([MF.box_mesh(Vector3(w, r1 - r0 + 0.01, 0.008)), Transform3D(b, rot * Vector3(0, (r0 + r1) * 0.5, 0)), iron])
	var m := MF.merge(parts)
	_cache[key] = m
	return m


func _build(rng: RandomNumberGenerator) -> void:
	var tm := MeshInstance3D.new()
	tm.mesh = _tower_mesh(rust)
	add_child(tm)
	var body := StaticBody3D.new()
	add_child(body)
	MF.add_collision_box(body, Vector3(2.0, TOWER_H, 2.0), Vector3(0, TOWER_H * 0.5, 0))
	var iron := _galv(rust)
	var dark := _galv(rust + 0.3)
	# cabeça giratória (caixa de engrenagens, eixo, manivela)
	_head = Node3D.new()
	_head.position = Vector3(0, TOWER_H + 0.1, 0)
	add_child(_head)
	var hp: Array = []
	hp.append([MF.cyl_mesh(0.16, 0.2, 0.28, 12), Transform3D(Basis(), Vector3(0, 0.1, 0)), dark])
	hp.append([MF.box_mesh(Vector3(0.34, 0.36, 0.7)), Transform3D(Basis(), Vector3(0, 0.42, -0.12)), iron])
	hp.append([MF.cyl_mesh(0.2, 0.2, 0.36, 14), X(Vector3(0, 0.62, -0.12), Vector3(0, 0, PI / 2), Vector3(1, 1, 1)), iron])
	hp.append([MF.cyl_mesh(0.05, 0.05, 0.5, 8), X(Vector3(0, 0.52, -0.6), Vector3(PI / 2, 0, 0)), dark])
	# lança do leme com tirantes
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.45, 0.2)
	_head.add_child(_tail)
	var tp: Array = []
	_beam(tp, Vector3.ZERO, Vector3(0, 0.1, 2.6), 0.07, 0.07, dark)
	_beam(tp, Vector3(0, 0.3, 0), Vector3(0, 0.14, 2.3), 0.025, 0.025, dark)
	_beam(tp, Vector3(0, -0.2, 0), Vector3(0, 0.06, 2.3), 0.025, 0.025, dark)
	tp.append([MF.box_mesh(Vector3(0.02, 1.05, 1.5)), Transform3D(Basis(), Vector3(0, 0.25, 2.9)), _galv(rust, 0.85)])
	tp.append([MF.box_mesh(Vector3(0.03, 1.1, 0.04)), Transform3D(Basis(), Vector3(0, 0.25, 2.15)), dark])
	var tmi := MeshInstance3D.new()
	tmi.mesh = MF.merge(tp)
	_tail.add_child(tmi)
	var hmi := MeshInstance3D.new()
	hmi.mesh = MF.merge(hp)
	_head.add_child(hmi)
	# roda (frente = -Z, contra o vento)
	_rotor = Node3D.new()
	_rotor.position = Vector3(0, 0.52, -0.95)
	_head.add_child(_rotor)
	var wm := MeshInstance3D.new()
	wm.mesh = _wheel_mesh(rust)
	_rotor.add_child(wm)
	# manivela na caixa e vara da bomba (sobe e desce no centro da torre)
	_crank = Node3D.new()
	_crank.position = Vector3(0.2, 0.62, -0.12)
	_head.add_child(_crank)
	var cm := MeshInstance3D.new()
	cm.mesh = MF.merge([[MF.box_mesh(Vector3(0.03, STROKE * 2.0 + 0.06, 0.05)), Transform3D(Basis(), Vector3(0.02, 0, 0)), dark]])
	_crank.add_child(cm)
	_rod = Node3D.new()
	add_child(_rod)
	var rm := MeshInstance3D.new()
	rm.mesh = MF.merge([[MF.box_mesh(Vector3(0.04, TOWER_H - 1.2, 0.04)), Transform3D(Basis(), Vector3(0, (TOWER_H - 1.2) * 0.5, 0)), MF.wood_mat(Color(0.3, 0.24, 0.19), Color(0.44, 0.37, 0.3), 1)]])
	_rod.add_child(rm)
	_rod.position = Vector3(0.0, 1.0, 0.0)
	if tank:
		_build_tank(rng)


func _build_tank(rng: RandomNumberGenerator) -> void:
	# caixa d'água de aduelas com aros de ferro, ao lado da torre, e cocho
	var off := Vector3(2.9, 0, 0.4)
	var staves := MF.wood_mat(Color(0.36, 0.28, 0.2), Color(0.5, 0.41, 0.32), 1, 0.0, Color(), 0.12)
	var iron := _galv(rust + 0.4)
	var p: Array = []
	# aduelas: cilindro aberto em cima, com a parede interna visível
	var outer := CylinderMesh.new()
	outer.top_radius = 1.5
	outer.bottom_radius = 1.55
	outer.height = 1.25
	outer.radial_segments = 28
	outer.cap_top = false
	var inner := CylinderMesh.new()
	inner.top_radius = 1.44
	inner.bottom_radius = 1.49
	inner.height = 1.2
	inner.radial_segments = 28
	inner.cap_top = false
	inner.cap_bottom = false
	inner.flip_faces = true
	p.append([outer, Transform3D(Basis(), off + Vector3(0, 0.625, 0)), staves])
	p.append([inner, Transform3D(Basis(), off + Vector3(0, 0.65, 0)), staves])
	var rim := TorusMesh.new()
	rim.inner_radius = 1.43
	rim.outer_radius = 1.51
	rim.rings = 28
	rim.ring_segments = 6
	p.append([rim, X(off + Vector3(0, 1.25, 0), Vector3.ZERO, Vector3(1, 0.4, 1)), staves])
	for y: float in [0.18, 0.62, 1.06]:
		var hoop := TorusMesh.new()
		hoop.inner_radius = 1.53 - y * 0.04
		hoop.outer_radius = 1.58 - y * 0.04
		hoop.rings = 28
		hoop.ring_segments = 4
		p.append([hoop, X(off + Vector3(0, y, 0), Vector3.ZERO, Vector3(1, 1.2, 1)), iron])
	# cocho comprido de tábuas
	var trough := MF.wood_mat(Color(0.33, 0.26, 0.2), Color(0.46, 0.38, 0.3), 0)
	var tc := off + Vector3(0.4, 0, 2.3)
	p.append([MF.box_mesh(Vector3(2.4, 0.06, 0.7)), Transform3D(Basis(), tc + Vector3(0, 0.25, 0)), trough])
	for s: float in [-1.0, 1.0]:
		p.append([MF.box_mesh(Vector3(2.4, 0.45, 0.06)), Transform3D(Basis(), tc + Vector3(0, 0.45, s * 0.34)), trough])
		p.append([MF.box_mesh(Vector3(0.06, 0.45, 0.7)), Transform3D(Basis(), tc + Vector3(s * 1.18, 0.45, 0)), trough])
		p.append([MF.box_mesh(Vector3(0.1, 0.3, 0.8)), Transform3D(Basis(), tc + Vector3(s * 0.95, 0.12, 0)), trough])
	# cano da bomba até a caixa
	_beam(p, Vector3(0.9, 0.72, 0), off + Vector3(-1.3, 1.3, -0.1), 0.06, 0.06, iron)
	var mi := MeshInstance3D.new()
	mi.mesh = MF.merge(p)
	add_child(mi)
	# superfícies de água (refletem o céu)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.16, 0.2, 0.18, 0.88)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.roughness = 0.05
	wmat.metallic = 0.2
	_water = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.46
	disc.bottom_radius = 1.46
	disc.height = 0.01
	disc.radial_segments = 24
	_water.mesh = disc
	_water.material_override = wmat
	_water.position = off + Vector3(0, 1.05 + rng.randf() * 0.1, 0)
	add_child(_water)
	var tw := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.28, 0.01, 0.6)
	tw.mesh = bm
	tw.material_override = wmat
	tw.position = tc + Vector3(0, 0.55, 0)
	add_child(tw)
	var body := StaticBody3D.new()
	add_child(body)
	MF.add_collision_cyl(body, 1.55, 1.25, off + Vector3(0, 0.625, 0))
	MF.add_collision_box(body, Vector3(2.4, 0.7, 0.75), tc + Vector3(0, 0.35, 0))


# ------------------------------------------------------------ animação
func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(global_position) > 260.0 * 260.0:
		if _snd.playing:
			_snd.stream_paused = true
		return
	if _snd.stream_paused:
		_snd.stream_paused = false
	_t += delta
	var gust := Game.wind_gust
	var wd := Game.wind_dir
	# leme: segue a direção do vento com atraso e um leve balanço
	var target_yaw := atan2(wd.x, wd.z) + sin(_t * 0.7 + seed_v) * 0.06 * gust
	_yaw = lerp_angle(_yaw, target_yaw, minf(delta * 0.6, 1.0))
	# rajada forte: o leme dobra e a roda sai um pouco do vento (proteção)
	_furl = move_toward(_furl, clampf((gust - 0.85) * 4.0, 0.0, 0.7), delta * 0.3)
	_head.rotation.y = _yaw + _furl
	_tail.rotation.y = -_furl * 1.4
	# roda com inércia: torque do vento menos atrito e carga da bomba
	var eff := cos(_furl)
	var drive := (0.6 + gust * 4.2) * eff
	_omega += ((drive - _omega) * 0.55) * delta
	_angle = fmod(_angle + _omega * delta, TAU * 1000.0)
	_rotor.rotation.z = -_angle
	# engrenagem reduz ~3:1 para a manivela; a vara segue o pino
	var ca := _angle / 3.2
	_crank.rotation.x = ca
	_rod.position.y = 1.0 + sin(ca) * STROKE
	_snd.volume_db = linear_to_db(clampf(0.25 + _omega * 0.14, 0.05, 1.0)) - 8.0
	_snd.pitch_scale = 0.8 + clampf(_omega * 0.06, 0.0, 0.35)
	if _water:
		_water.position.y += sin(_t * 1.3) * 0.0004
