class_name HumanoidModel
extends Node3D
## Personagem humano procedural com esqueleto simples de nós e animação
## procedural (parado, andar, correr, mirar, cavalgar, sacar, morrer).
## O modelo olha para -Z.

@export var skin := Color(0.82, 0.62, 0.48)
@export var shirt := Color(0.75, 0.7, 0.6)
@export var pants := Color(0.3, 0.27, 0.24)
@export var coat := Color(0.4, 0.3, 0.2)
@export var coat_style := 1        # 0 nenhum, 1 sobretudo longo, 2 colete
@export var hat_color := Color(0.25, 0.18, 0.12)
@export var hat_style := 0         # 0 chapéu de vaqueiro, 1 coco, 2 sem chapéu, 3 abas largas, 4 touca
@export var bandana := Color(0, 0, 0, 0)   # alfa 0 = sem bandana
@export var neckerchief := Color(0.6, 0.15, 0.1)
@export var beard := false
@export var dress := false
@export var boots := Color(0.2, 0.13, 0.08)
@export var hair := Color(0.18, 0.12, 0.08)
@export var body_scale := 1.0
@export var show_rifle := false

var hips: Node3D
var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var fore_l: Node3D
var fore_r: Node3D
var thigh_l: Node3D
var thigh_r: Node3D
var shin_l: Node3D
var shin_r: Node3D
var revolver_hand: Node3D
var revolver_holster: Node3D
var rifle_back: Node3D
var rifle_hand: Node3D

var state := "idle"
var move_speed := 0.0
var aim_pitch := 0.0
var holding := 0       # 0 nada, 1 revólver, 2 rifle
var phase := 0.0
var recoil := 0.0
var _t := 0.0
var dead := false
var lean := 0.0


func _ready() -> void:
	scale = Vector3.ONE * body_scale
	_build()


func _bone(parent: Node3D, pos: Vector3, n: String) -> Node3D:
	var b := Node3D.new()
	b.name = n
	b.position = pos
	parent.add_child(b)
	return b


func _part(bone: Node3D, parts: Array) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = MF.merge(parts)
	bone.add_child(mi)
	return mi


func _build() -> void:
	var m_skin := MF.skin_mat(skin)
	var m_shirt := MF.cloth_mat(shirt)
	var m_pants := MF.cloth_mat(pants)
	var m_coat := MF.cloth_mat(coat)
	var m_boot := MF.mat(boots, 0.5)
	var m_hat := MF.cloth_mat(hat_color)
	var m_band := MF.mat(hat_color.darkened(0.5), 0.6)
	var m_belt := MF.mat(Color(0.28, 0.17, 0.09), 0.55)
	var m_buckle := MF.metal_mat(Color(0.75, 0.62, 0.3))
	var m_hair := MF.mat(hair, 0.8)
	var m_eye := MF.mat(Color(0.05, 0.04, 0.04), 0.2)
	var m_gun := MF.metal_mat(Color(0.18, 0.17, 0.17))
	var m_grip := MF.mat(Color(0.35, 0.22, 0.12), 0.5)
	var m_wood := MF.mat(Color(0.4, 0.24, 0.12), 0.5)

	hips = _bone(self, Vector3(0, 0.95, 0), "Hips")
	torso = _bone(hips, Vector3(0, 0.05, 0), "Torso")
	head = _bone(torso, Vector3(0, 0.58, 0), "Head")

	# quadril e cinto
	var hip_parts := [
		[MF.cyl_mesh(0.17, 0.165, 0.2), MF.xf(Vector3(0, 0, 0), Vector3.ZERO, Vector3(1, 1, 0.72)), m_pants],
		[MF.cyl_mesh(0.175, 0.175, 0.06), MF.xf(Vector3(0, 0.07, 0), Vector3.ZERO, Vector3(1, 1, 0.74)), m_belt],
		[MF.box_mesh(Vector3(0.07, 0.05, 0.02)), MF.xf(Vector3(0, 0.07, -0.13)), m_buckle],
		# coldre
		[MF.box_mesh(Vector3(0.06, 0.2, 0.09)), MF.xf(Vector3(0.19, -0.05, 0.0), Vector3(0, 0, 0.12)), m_belt],
	]
	if dress:
		hip_parts.append([MF.cyl_mesh(0.18, 0.42, 0.9), MF.xf(Vector3(0, -0.4, 0)), m_pants])
	elif coat_style == 1:
		hip_parts.append([MF.cyl_mesh(0.2, 0.3, 0.6), MF.xf(Vector3(0, -0.3, 0.02), Vector3.ZERO, Vector3(1, 1, 0.8)), m_coat])
	_part(hips, hip_parts)
	revolver_holster = Node3D.new()
	revolver_holster.position = Vector3(0.2, 0.0, 0.0)
	hips.add_child(revolver_holster)
	_part(revolver_holster, [
		[MF.box_mesh(Vector3(0.035, 0.11, 0.03)), MF.xf(Vector3(0, 0.08, 0.02), Vector3(-0.3, 0, 0)), m_grip],
	])

	# tronco
	var tp := [
		[MF.cyl_mesh(0.215, 0.17, 0.5), MF.xf(Vector3(0, 0.27, 0), Vector3.ZERO, Vector3(1, 1, 0.62)), m_shirt],
		[MF.cyl_mesh(0.055, 0.06, 0.1), MF.xf(Vector3(0, 0.55, 0)), m_skin],
		[MF.sphere_mesh(0.11, 10), MF.xf(Vector3(-0.2, 0.47, 0), Vector3.ZERO, Vector3(1, 0.8, 0.9)), m_coat if coat_style == 1 else m_shirt],
		[MF.sphere_mesh(0.11, 10), MF.xf(Vector3(0.2, 0.47, 0), Vector3.ZERO, Vector3(1, 0.8, 0.9)), m_coat if coat_style == 1 else m_shirt],
	]
	if neckerchief.a > 0.0:
		tp.append([MF.cyl_mesh(0.075, 0.09, 0.06), MF.xf(Vector3(0, 0.52, 0)), MF.cloth_mat(neckerchief)])
	if coat_style == 1:
		tp.append([MF.cyl_mesh(0.235, 0.19, 0.52), MF.xf(Vector3(0, 0.26, 0.012), Vector3.ZERO, Vector3(1, 1, 0.66)), m_coat])
		tp.append([MF.box_mesh(Vector3(0.36, 0.12, 0.05)), MF.xf(Vector3(0, 0.46, 0.1), Vector3(0.4, 0, 0)), m_coat])
		# lapelas
		tp.append([MF.box_mesh(Vector3(0.06, 0.3, 0.02)), MF.xf(Vector3(-0.08, 0.36, -0.135), Vector3(0, 0, -0.25)), m_coat])
		tp.append([MF.box_mesh(Vector3(0.06, 0.3, 0.02)), MF.xf(Vector3(0.08, 0.36, -0.135), Vector3(0, 0, 0.25)), m_coat])
	elif coat_style == 2:
		tp.append([MF.cyl_mesh(0.225, 0.18, 0.44), MF.xf(Vector3(0, 0.25, 0.005), Vector3.ZERO, Vector3(1, 1, 0.64)), m_coat])
		for i in 3:
			tp.append([MF.sphere_mesh(0.012, 6), MF.xf(Vector3(0.02, 0.15 + i * 0.08, -0.14)), m_buckle])
	_part(torso, tp)

	# cabeça
	var hp := [
		[MF.sphere_mesh(0.105, 14), MF.xf(Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(0.9, 1.12, 1.0)), m_skin],
		[MF.box_mesh(Vector3(0.03, 0.05, 0.04)), MF.xf(Vector3(0, 0.09, -0.105), Vector3(-0.2, 0, 0)), m_skin],
		[MF.sphere_mesh(0.013, 6), MF.xf(Vector3(-0.037, 0.125, -0.092)), m_eye],
		[MF.sphere_mesh(0.013, 6), MF.xf(Vector3(0.037, 0.125, -0.092)), m_eye],
		[MF.box_mesh(Vector3(0.05, 0.01, 0.015)), MF.xf(Vector3(-0.038, 0.148, -0.095)), m_hair],
		[MF.box_mesh(Vector3(0.05, 0.01, 0.015)), MF.xf(Vector3(0.038, 0.148, -0.095)), m_hair],
		[MF.sphere_mesh(0.025, 6), MF.xf(Vector3(-0.098, 0.1, 0), Vector3.ZERO, Vector3(0.5, 1, 0.8)), m_skin],
		[MF.sphere_mesh(0.025, 6), MF.xf(Vector3(0.098, 0.1, 0), Vector3.ZERO, Vector3(0.5, 1, 0.8)), m_skin],
		[MF.sphere_mesh(0.108, 12), MF.xf(Vector3(0, 0.14, 0.02), Vector3.ZERO, Vector3(0.95, 0.9, 1.0)), m_hair],
	]
	if beard:
		hp.append([MF.sphere_mesh(0.085, 10), MF.xf(Vector3(0, 0.03, -0.04), Vector3.ZERO, Vector3(1, 0.85, 0.9)), m_hair])
		hp.append([MF.box_mesh(Vector3(0.08, 0.018, 0.03)), MF.xf(Vector3(0, 0.06, -0.1)), m_hair])
	if bandana.a > 0.0:
		hp.append([MF.cyl_mesh(0.1, 0.12, 0.12), MF.xf(Vector3(0, 0.05, -0.01), Vector3.ZERO, Vector3(1, 1, 1.05)), MF.cloth_mat(bandana)])
		hp.append([MF.cyl_mesh(0.0, 0.07, 0.1), MF.xf(Vector3(0, -0.03, -0.1), Vector3(PI, 0, 0), Vector3(1, 1, 0.4)), MF.cloth_mat(bandana)])
	match hat_style:
		0:
			hp.append([MF.cyl_mesh(0.29, 0.29, 0.018, 20), MF.xf(Vector3(0, 0.2, 0), Vector3.ZERO, Vector3(1, 1, 1.12)), m_hat])
			hp.append([MF.cyl_mesh(0.27, 0.29, 0.02, 20), MF.xf(Vector3(0.0, 0.214, 0), Vector3.ZERO, Vector3(1, 1, 1.12)), m_hat])
			hp.append([MF.cyl_mesh(0.1, 0.125, 0.15, 16), MF.xf(Vector3(0, 0.28, 0), Vector3.ZERO, Vector3(1, 1, 1.15)), m_hat])
			hp.append([MF.cyl_mesh(0.127, 0.127, 0.03, 16), MF.xf(Vector3(0, 0.225, 0), Vector3.ZERO, Vector3(1, 1, 1.15)), m_band])
		1:
			hp.append([MF.cyl_mesh(0.17, 0.17, 0.015, 16), MF.xf(Vector3(0, 0.2, 0)), m_hat])
			hp.append([MF.sphere_mesh(0.12, 14), MF.xf(Vector3(0, 0.23, 0), Vector3.ZERO, Vector3(1, 0.9, 1.05)), m_hat])
		3:
			hp.append([MF.cyl_mesh(0.38, 0.4, 0.02, 24), MF.xf(Vector3(0, 0.2, 0)), m_hat])
			hp.append([MF.cyl_mesh(0.07, 0.12, 0.2, 16), MF.xf(Vector3(0, 0.3, 0)), m_hat])
		4:
			hp.append([MF.sphere_mesh(0.125, 12), MF.xf(Vector3(0, 0.15, 0.02), Vector3(-0.3, 0, 0), Vector3(1, 1, 1.2)), m_hat])
	_part(head, hp)

	# braços
	arm_l = _bone(torso, Vector3(-0.22, 0.46, 0), "ArmL")
	arm_r = _bone(torso, Vector3(0.22, 0.46, 0), "ArmR")
	var sleeve := m_coat if coat_style == 1 else m_shirt
	for a in [arm_l, arm_r]:
		_part(a, [[MF.capsule_mesh(0.055, 0.32), MF.xf(Vector3(0, -0.15, 0)), sleeve]])
	fore_l = _bone(arm_l, Vector3(0, -0.29, 0), "ForeL")
	fore_r = _bone(arm_r, Vector3(0, -0.29, 0), "ForeR")
	for f in [fore_l, fore_r]:
		_part(f, [
			[MF.capsule_mesh(0.048, 0.28), MF.xf(Vector3(0, -0.13, 0)), sleeve],
			[MF.sphere_mesh(0.045, 8), MF.xf(Vector3(0, -0.29, -0.01), Vector3.ZERO, Vector3(0.8, 1.1, 1.0)), m_skin],
		])
	revolver_hand = Node3D.new()
	revolver_hand.position = Vector3(0, -0.3, -0.03)
	fore_r.add_child(revolver_hand)
	_part(revolver_hand, [
		[MF.box_mesh(Vector3(0.035, 0.11, 0.035)), MF.xf(Vector3(0, -0.02, 0.0), Vector3(-0.3, 0, 0)), m_grip],
		[MF.cyl_mesh(0.026, 0.026, 0.05, 8), MF.xf(Vector3(0, -0.075, -0.04), Vector3(PI / 2, 0, 0)), m_gun],
		[MF.cyl_mesh(0.011, 0.011, 0.2, 6), MF.xf(Vector3(0, -0.085, -0.15), Vector3(PI / 2, 0, 0)), m_gun],
	])
	revolver_hand.rotation.x = PI / 2
	revolver_hand.visible = false
	rifle_hand = Node3D.new()
	rifle_hand.position = Vector3(0, -0.3, -0.03)
	fore_r.add_child(rifle_hand)
	var rifle_parts := [
		[MF.box_mesh(Vector3(0.045, 0.1, 0.32)), MF.xf(Vector3(0, -0.02, 0.18)), m_wood],
		[MF.box_mesh(Vector3(0.05, 0.06, 0.25)), MF.xf(Vector3(0, -0.0, -0.08)), m_gun],
		[MF.cyl_mesh(0.013, 0.013, 0.65, 6), MF.xf(Vector3(0, 0.015, -0.5), Vector3(PI / 2, 0, 0)), m_gun],
		[MF.box_mesh(Vector3(0.04, 0.04, 0.4)), MF.xf(Vector3(0, -0.025, -0.4)), m_wood],
	]
	_part(rifle_hand, rifle_parts)
	rifle_hand.rotation.x = PI / 2
	rifle_hand.visible = false
	rifle_back = Node3D.new()
	rifle_back.position = Vector3(0.0, 0.3, 0.17)
	torso.add_child(rifle_back)
	_part(rifle_back, rifle_parts)
	# atravessado nas costas, cano para cima à esquerda
	rifle_back.transform.basis = Basis(Vector3(0, 0, 1), 0.75) * Basis(Vector3(1, 0, 0), PI / 2)

	# pernas
	thigh_l = _bone(hips, Vector3(-0.095, -0.05, 0), "ThighL")
	thigh_r = _bone(hips, Vector3(0.095, -0.05, 0), "ThighR")
	for t in [thigh_l, thigh_r]:
		_part(t, [[MF.capsule_mesh(0.075, 0.46), MF.xf(Vector3(0, -0.21, 0)), m_pants]])
	shin_l = _bone(thigh_l, Vector3(0, -0.43, 0), "ShinL")
	shin_r = _bone(thigh_r, Vector3(0, -0.43, 0), "ShinR")
	for s in [shin_l, shin_r]:
		_part(s, [
			[MF.capsule_mesh(0.062, 0.44), MF.xf(Vector3(0, -0.2, 0)), m_pants],
			[MF.cyl_mesh(0.068, 0.072, 0.26, 10), MF.xf(Vector3(0, -0.33, 0)), m_boot],
			[MF.box_mesh(Vector3(0.1, 0.07, 0.25)), MF.xf(Vector3(0, -0.44, -0.05)), m_boot],
			# espora
			[MF.cyl_mesh(0.02, 0.02, 0.01, 8), MF.xf(Vector3(0, -0.44, 0.08), Vector3(0, 0, PI / 2)), m_buckle],
		])
	set_holding(0)


func set_holding(h: int) -> void:
	holding = h
	if revolver_hand == null:
		return
	revolver_hand.visible = h == 1
	rifle_hand.visible = h == 2
	revolver_holster.visible = h != 1
	rifle_back.visible = h != 2 and show_rifle


func fire_recoil() -> void:
	recoil = 1.0


func _process(delta: float) -> void:
	if dead or hips == null:
		return
	_t += delta
	recoil = move_toward(recoil, 0.0, delta * 6.0)
	var spd := move_speed
	var walk_k := clampf(spd / 2.0, 0.0, 1.0)
	var run_k := clampf((spd - 2.5) / 3.5, 0.0, 1.0)
	phase += delta * (spd * 2.3 + 0.0) * (1.0 - run_k * 0.15)
	var s := sin(phase)
	var c := cos(phase)
	var breathe := sin(_t * 1.6) * 0.012

	if state == "ride":
		hips.position = Vector3(0, 0.95, 0)
		thigh_l.rotation = Vector3(1.25, 0, -0.42)
		thigh_r.rotation = Vector3(1.25, 0, 0.42)
		shin_l.rotation = Vector3(-1.45, 0, 0)
		shin_r.rotation = Vector3(-1.45, 0, 0)
		torso.rotation = Vector3(0.1 + lean * 0.3, 0, 0)
		if holding == 0:
			arm_l.rotation = Vector3(0.7, 0, 0.1)
			arm_r.rotation = Vector3(0.7, 0, -0.1)
			fore_l.rotation = Vector3(0.8, 0, 0)
			fore_r.rotation = Vector3(0.8, 0, 0)
		else:
			_aim_arms(delta)
		head.rotation = Vector3(-0.1, 0, 0)
		return

	# pernas
	var amp := lerpf(0.0, 0.55, walk_k) + run_k * 0.45
	thigh_l.rotation = Vector3(s * amp, 0, 0)
	thigh_r.rotation = Vector3(-s * amp, 0, 0)
	shin_l.rotation = Vector3(-maxf(0.0, -c) * amp * 1.6 - run_k * 0.3, 0, 0)
	shin_r.rotation = Vector3(-maxf(0.0, c) * amp * 1.6 - run_k * 0.3, 0, 0)
	hips.position.y = 0.95 - absf(c) * 0.04 * walk_k - run_k * 0.03 + breathe * 0.5
	torso.rotation = Vector3(run_k * 0.22 + breathe, s * 0.05 * walk_k, 0)
	head.rotation = Vector3(-run_k * 0.15, 0, 0)

	if state == "aim" or state == "draw":
		_aim_arms(delta)
	else:
		var aamp := amp * 0.8
		arm_l.rotation = Vector3(-s * aamp, 0, 0.08)
		arm_r.rotation = Vector3(s * aamp, 0, -0.08)
		fore_l.rotation = Vector3(0.15 + run_k * 1.0 + maxf(0.0, -s) * 0.3, 0, 0)
		fore_r.rotation = Vector3(0.15 + run_k * 1.0 + maxf(0.0, s) * 0.3, 0, 0)
		if holding == 2:
			# segura o rifle na diagonal
			arm_r.rotation = Vector3(0.5, 0, 0.1)
			fore_r.rotation = Vector3(1.2, 0, 0)
			arm_l.rotation = Vector3(0.7, 0, -0.2)
			fore_l.rotation = Vector3(1.1, 0, 0)


func _aim_arms(_delta: float) -> void:
	var p := aim_pitch
	var kick := recoil * 0.35
	if holding == 2:
		arm_r.rotation = Vector3(PI / 2 + p - 0.2 + kick, 0.0, -0.25)
		fore_r.rotation = Vector3(0.2, 0, 0)
		arm_l.rotation = Vector3(PI / 2 + p + 0.1 + kick, 0, 0.55)
		fore_l.rotation = Vector3(0.35, 0, 0)
		head.rotation = Vector3(-p * 0.6, 0, 0.2)
	else:
		arm_r.rotation = Vector3(PI / 2 + p + kick, 0, -0.08)
		fore_r.rotation = Vector3(kick * 0.5, 0, 0)
		arm_l.rotation = Vector3(0.15, 0, 0.1)
		fore_l.rotation = Vector3(0.3, 0, 0)
		head.rotation = Vector3(-p * 0.6, 0, 0)


func play_death(push_dir: Vector3) -> void:
	if dead:
		return
	dead = true
	var tw := create_tween()
	tw.set_parallel(true)
	var local := global_transform.basis.inverse() * push_dir
	var fall_back := local.z > 0.0
	tw.tween_property(self, "rotation:x", rotation.x + (-PI / 2.0 if fall_back else PI / 2.0), 0.7).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position:y", position.y + 0.12, 0.7)
	tw.tween_property(arm_l, "rotation", Vector3(2.6, 0, 0.9), 0.5)
	tw.tween_property(arm_r, "rotation", Vector3(2.4, 0, -1.0), 0.5)
	tw.tween_property(thigh_l, "rotation", Vector3(0.3, 0, -0.2), 0.5)
	tw.tween_property(head, "rotation", Vector3(0.0, 0.6, 0.0), 0.6)
