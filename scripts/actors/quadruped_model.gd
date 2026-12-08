class_name QuadrupedModel
extends Node3D
## Quadrúpede procedural (cavalo, coiote, cervo) com animação de passo/galope.
## Olha para -Z.

var coat := Color(0.4, 0.25, 0.13)
var mane_color := Color(0.1, 0.08, 0.06)
var belly_color := Color(-1, 0, 0)
var body_len := 1.7
var body_r := 0.36
var leg_upper := 0.48
var leg_lower := 0.52
var neck_len := 0.85
var neck_angle := 0.75
var head_len := 0.58
var head_r := 0.12
var tail_len := 0.8
var ear_len := 0.12
var bushy_tail := false
var antlers := false
var saddle := false
var hoof_color := Color(0.12, 0.1, 0.08)
var idle_variation := 0.0

var legs: Array[Node3D] = []      # FL, FR, BL, BR
var lower_legs: Array[Node3D] = []
var body: Node3D
var neck: Node3D
var head: Node3D
var tail: Node3D
var saddle_point: Node3D

var speed := 0.0
var phase := 0.0
var dead := false
var rear := 0.0
var _t := 0.0


func _ready() -> void:
	_build()


func _part(bone: Node3D, parts: Array) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = MF.merge(parts)
	bone.add_child(mi)


func _build() -> void:
	var m_coat := MF.cloth_mat(coat)
	var m_mane := MF.cloth_mat(mane_color)
	var m_hoof := MF.mat(hoof_color, 0.5)
	var m_eye := MF.mat(Color(0.03, 0.02, 0.02), 0.1)
	var m_belly := m_coat if belly_color.r < 0.0 else MF.cloth_mat(belly_color)
	var body_h := leg_upper + leg_lower + body_r * 0.7
	body = Node3D.new()
	body.position = Vector3(0, body_h, 0)
	add_child(body)
	var bp := [
		[MF.capsule_mesh(body_r, body_len), MF.xf(Vector3.ZERO, Vector3(PI / 2, 0, 0), Vector3(0.88, 1, 1.0)), m_coat],
		[MF.sphere_mesh(body_r * 1.05, 14), MF.xf(Vector3(0, 0.03, -body_len * 0.3), Vector3.ZERO, Vector3(0.9, 1.0, 1.0)), m_coat],
		[MF.sphere_mesh(body_r * 1.02, 14), MF.xf(Vector3(0, 0.02, body_len * 0.3), Vector3.ZERO, Vector3(0.95, 0.95, 1.0)), m_coat],
		[MF.sphere_mesh(body_r * 0.85, 12), MF.xf(Vector3(0, -body_r * 0.35, 0), Vector3.ZERO, Vector3(0.9, 0.6, 1.6)), m_belly],
	]
	_part(body, bp)
	if saddle:
		var m_sad := MF.mat(Color(0.25, 0.13, 0.06), 0.45)
		var m_blanket := MF.cloth_mat(Color(0.55, 0.15, 0.1))
		var m_metal := MF.metal_mat(Color(0.6, 0.55, 0.45))
		_part(body, [
			[MF.box_mesh(Vector3(body_r * 2.25, 0.04, 0.75)), MF.xf(Vector3(0, body_r * 0.86, -0.05), Vector3.ZERO), m_blanket],
			[MF.cyl_mesh(0.3, 0.3, 0.12, 16), MF.xf(Vector3(0, body_r * 0.95, -0.05), Vector3(0, 0, 0), Vector3(0.95, 1, 1.25)), m_sad],
			[MF.cyl_mesh(0.05, 0.06, 0.16, 8), MF.xf(Vector3(0, body_r + 0.12, -0.34)), m_sad],
			[MF.box_mesh(Vector3(0.24, 0.12, 0.08)), MF.xf(Vector3(0, body_r + 0.06, 0.28), Vector3(-0.3, 0, 0)), m_sad],
			[MF.box_mesh(Vector3(0.03, 0.5, 0.05)), MF.xf(Vector3(-body_r * 0.95, -0.05, -0.05)), m_sad],
			[MF.box_mesh(Vector3(0.03, 0.5, 0.05)), MF.xf(Vector3(body_r * 0.95, -0.05, -0.05)), m_sad],
			[MF.cyl_mesh(0.05, 0.05, 0.03, 8), MF.xf(Vector3(-body_r * 0.97, -0.32, -0.05), Vector3(0, 0, PI / 2)), m_metal],
			[MF.cyl_mesh(0.05, 0.05, 0.03, 8), MF.xf(Vector3(body_r * 0.97, -0.32, -0.05), Vector3(0, 0, PI / 2)), m_metal],
			# alforjes
			[MF.box_mesh(Vector3(0.12, 0.28, 0.32)), MF.xf(Vector3(-body_r * 0.95, 0.05, 0.5)), m_sad],
			[MF.box_mesh(Vector3(0.12, 0.28, 0.32)), MF.xf(Vector3(body_r * 0.95, 0.05, 0.5)), m_sad],
			# rolo de cobertor
			[MF.cyl_mesh(0.08, 0.08, body_r * 2.0, 10), MF.xf(Vector3(0, body_r + 0.12, 0.42), Vector3(0, 0, PI / 2)), MF.cloth_mat(Color(0.35, 0.3, 0.22))],
		])
		saddle_point = Node3D.new()
		saddle_point.position = Vector3(0, body_r + 0.08, -0.05)
		body.add_child(saddle_point)

	# pescoço e cabeça
	neck = Node3D.new()
	neck.position = Vector3(0, body_r * 0.35, -body_len * 0.5)
	neck.rotation.x = neck_angle
	body.add_child(neck)
	var np := [
		[MF.cyl_mesh(head_r * 1.15, body_r * 0.62, neck_len, 12), MF.xf(Vector3(0, neck_len * 0.5, 0), Vector3.ZERO, Vector3(0.75, 1, 1.15)), m_coat],
	]
	if not bushy_tail:
		# crina
		for i in 7:
			var t := float(i) / 6.0
			np.append([MF.box_mesh(Vector3(0.05, 0.16, neck_len / 6.0)), MF.xf(Vector3(0, neck_len * (0.1 + t * 0.85), body_r * 0.35 * (1.0 - t * 0.6) + 0.05), Vector3(0.0, 0, 0)), m_mane])
	_part(neck, np)
	head = Node3D.new()
	head.position = Vector3(0, neck_len, 0)
	head.rotation.x = -neck_angle - 0.95
	neck.add_child(head)
	var hp := [
		[MF.capsule_mesh(head_r, head_len), MF.xf(Vector3(0, head_len * 0.42, 0), Vector3.ZERO, Vector3(0.8, 1, 1.05)), m_coat],
		[MF.sphere_mesh(head_r * 0.92, 10), MF.xf(Vector3(0, head_len * 0.85, 0.01), Vector3.ZERO, Vector3(0.85, 0.8, 0.9)), m_coat],
		[MF.sphere_mesh(head_r * 0.18, 6), MF.xf(Vector3(-head_r * 0.75, head_len * 0.15, -head_r * 0.35)), m_eye],
		[MF.sphere_mesh(head_r * 0.18, 6), MF.xf(Vector3(head_r * 0.75, head_len * 0.15, -head_r * 0.35)), m_eye],
		[MF.cyl_mesh(0.0, ear_len * 0.35, ear_len, 6), MF.xf(Vector3(-head_r * 0.45, -ear_len * 0.3, head_r * 0.6), Vector3(-2.6, 0, 0.3)), m_coat],
		[MF.cyl_mesh(0.0, ear_len * 0.35, ear_len, 6), MF.xf(Vector3(head_r * 0.45, -ear_len * 0.3, head_r * 0.6), Vector3(-2.6, 0, -0.3)), m_coat],
	]
	if saddle:
		var m_strap := MF.mat(Color(0.2, 0.1, 0.05), 0.5)
		hp.append([MF.cyl_mesh(head_r * 0.95, head_r * 0.95, 0.03, 12), MF.xf(Vector3(0, head_len * 0.7, 0), Vector3.ZERO, Vector3(0.85, 1, 0.95)), m_strap])
		hp.append([MF.cyl_mesh(head_r * 1.0, head_r * 1.0, 0.03, 12), MF.xf(Vector3(0, head_len * 0.15, 0), Vector3.ZERO, Vector3(0.85, 1, 1.0)), m_strap])
	if antlers:
		var m_ant := MF.mat(Color(0.75, 0.68, 0.55), 0.7)
		for sx in [-1, 1]:
			hp.append([MF.cyl_mesh(0.012, 0.02, 0.35, 5), MF.xf(Vector3(sx * 0.06, -0.1, 0.12), Vector3(-2.3, 0, sx * 0.5)), m_ant])
			hp.append([MF.cyl_mesh(0.008, 0.014, 0.2, 5), MF.xf(Vector3(sx * 0.14, -0.22, 0.26), Vector3(-1.6, 0, sx * 0.9)), m_ant])
			hp.append([MF.cyl_mesh(0.008, 0.014, 0.18, 5), MF.xf(Vector3(sx * 0.12, -0.3, 0.2), Vector3(-2.8, 0, sx * 0.2)), m_ant])
	_part(head, hp)

	# cauda
	tail = Node3D.new()
	tail.position = Vector3(0, body_r * 0.5, body_len * 0.5 + body_r * 0.6)
	tail.rotation.x = -2.6 if not bushy_tail else -2.2
	body.add_child(tail)
	if bushy_tail:
		_part(tail, [[MF.capsule_mesh(0.07, tail_len), MF.xf(Vector3(0, tail_len * 0.5, 0), Vector3.ZERO, Vector3(1, 1, 1)), m_mane]])
	else:
		_part(tail, [
			[MF.cyl_mesh(0.05, 0.03, 0.25, 6), MF.xf(Vector3(0, 0.12, 0)), m_mane],
			[MF.cyl_mesh(0.07, 0.11, tail_len, 8), MF.xf(Vector3(0, 0.25 + tail_len * 0.5, 0.0)), m_mane],
		])

	# pernas
	var lx := body_r * 0.55
	var fz := -body_len * 0.42
	var bz := body_len * 0.42
	for p in [Vector3(-lx, 0, fz), Vector3(lx, 0, fz), Vector3(-lx, 0, bz), Vector3(lx, 0, bz)]:
		var up := Node3D.new()
		up.position = p + Vector3(0, -body_r * 0.4, 0)
		body.add_child(up)
		var thick := body_r * 0.32
		_part(up, [[MF.cyl_mesh(thick * 0.7, thick, leg_upper, 8), MF.xf(Vector3(0, -leg_upper * 0.5 + 0.05, 0)), m_coat]])
		var low := Node3D.new()
		low.position = Vector3(0, -leg_upper + 0.05, 0)
		up.add_child(low)
		_part(low, [
			[MF.cyl_mesh(thick * 0.45, thick * 0.55, leg_lower, 8), MF.xf(Vector3(0, -leg_lower * 0.5, 0)), m_coat],
			[MF.cyl_mesh(thick * 0.6, thick * 0.7, 0.09, 8), MF.xf(Vector3(0, -leg_lower - 0.01, -0.01)), m_hoof],
		])
		legs.append(up)
		lower_legs.append(low)


var _acc := 0.0
var _frame := 0


func _process(delta: float) -> void:
	if dead or body == null:
		return
	# longe da câmera, anima menos vezes (com o tempo acumulado)
	_acc += delta
	_frame += 1
	var cam := get_viewport().get_camera_3d()
	if cam:
		var d2 := cam.global_position.distance_squared_to(global_position)
		var every := 1 if d2 < 1600.0 else (2 if d2 < 6400.0 else (4 if d2 < 25600.0 else 10))
		if (_frame + get_instance_id()) % every != 0:
			return
	delta = minf(_acc, 0.3)
	_acc = 0.0
	_t += delta
	var spd := speed
	var gallop := spd > 9.0
	var freq := clampf(spd * 0.55 + 1.0, 0.0, 9.0) if spd > 0.2 else 0.0
	phase += delta * freq
	var amp := clampf(spd / 5.0, 0.0, 1.0) * (0.55 if not gallop else 0.75)
	var offsets := [0.0, 0.5, 0.5, 0.0] if not gallop else [0.0, 0.12, 0.55, 0.67]
	for i in 4:
		var ph: float = (phase + offsets[i]) * TAU
		legs[i].rotation.x = sin(ph) * amp
		lower_legs[i].rotation.x = -maxf(0.0, cos(ph)) * amp * 1.4 * (1.0 if i < 2 else -0.7)
	var bob := absf(sin(phase * TAU)) * 0.05 * clampf(spd / 4.0, 0.0, 1.5)
	var base_h := leg_upper + leg_lower + body_r * 0.7
	body.position.y = base_h + bob
	body.rotation.x = (sin(phase * TAU) * 0.05 if gallop else 0.0) - rear
	# pescoço e cabeça
	var idle := 1.0 - clampf(spd, 0.0, 1.0)
	var graze := idle * (0.5 + 0.5 * sin(_t * 0.3 + idle_variation * 10.0))
	neck.rotation.x = neck_angle + graze * 0.9 * (1.0 - float(saddle) * 0.6) - (0.15 if gallop else 0.0) + sin(phase * TAU) * 0.06 * amp
	tail.rotation.z = sin(_t * 1.7 + idle_variation * 5.0) * 0.15
	head.rotation.y = sin(_t * 0.5 + idle_variation * 3.0) * 0.15 * idle


func play_death() -> void:
	if dead:
		return
	dead = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "rotation:z", PI / 2.0, 0.8).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position:y", position.y + body_r * 0.8, 0.8)
	for l in legs:
		tw.tween_property(l, "rotation:x", randf_range(-0.5, 0.5), 0.5)
