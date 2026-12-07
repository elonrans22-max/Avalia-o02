class_name Door
extends Node3D
## Porta de verdade: gira na dobradiça quando o jogador ou um morador chega
## perto e fecha sozinha depois. Faz o rangido ao abrir e a batida ao fechar.
## Portas de lojas ficam trancadas fora do horário (o jogador vê "Fechado").
## swing = true: portas vaivém de saloon (duas folhas, abrem para os dois lados).
## O nó fica na dobradiça; a folha vai para +X (ou é espelhada com flip).

static var all: Array[Door] = []

var width := 1.2
var height := 2.4
var swing := false
var flip := false
var place_name := ""
var locked_fn: Callable          # devolve true quando a porta está trancada
var partner: Door                # outra folha da porta dupla
var leaf: Node3D
var leaf2: Node3D
var _shape: CollisionShape3D
var _ang := 0.0
var _target := 0.0
var _hold := 0.0
var _check := 0.0
var _open_dir := 1.0
var _was_open := false


static func make(parent: Node3D, hinge: Vector3, w: float, h: float, mat: Material, trim: Material, opts := {}) -> Door:
	var d := Door.new()
	d.position = hinge
	d.width = w
	d.height = h
	d.swing = opts.get("swing", false)
	d.flip = opts.get("flip", false)
	d.place_name = opts.get("place", "")
	parent.add_child(d)
	d._build(mat, trim)
	return d


func _build(mat: Material, trim: Material) -> void:
	if swing:
		# duas folhas baixas presas nas laterais do vão
		leaf = Node3D.new()
		leaf.position = Vector3(-width * 0.5, 0, 0)
		add_child(leaf)
		leaf2 = Node3D.new()
		leaf2.position = Vector3(width * 0.5, 0, 0)
		add_child(leaf2)
		var lw := width * 0.5 - 0.03
		for k in 2:
			var l: Node3D = leaf if k == 0 else leaf2
			var s := 1.0 if k == 0 else -1.0
			MF.add_box(l, Vector3(lw, 1.1, 0.045), Vector3(s * lw * 0.5, 1.35, 0), mat)
			MF.add_box(l, Vector3(lw, 0.09, 0.06), Vector3(s * lw * 0.5, 1.86, 0), trim)
			MF.add_box(l, Vector3(lw, 0.09, 0.06), Vector3(s * lw * 0.5, 0.84, 0), trim)
			# venezianas (ripas inclinadas)
			for i in 6:
				MF.add_box(l, Vector3(lw - 0.1, 0.04, 0.06), Vector3(s * lw * 0.5, 0.98 + i * 0.13, 0), trim, Vector3(0.6, 0, 0))
		return
	leaf = Node3D.new()
	add_child(leaf)
	var sx := -1.0 if flip else 1.0
	var lw2 := width - 0.04
	MF.add_box(leaf, Vector3(lw2, height - 0.04, 0.07), Vector3(sx * lw2 * 0.5, height * 0.5, 0), mat)
	# almofadas e travessas
	for y in [0.55, 1.6]:
		MF.add_box(leaf, Vector3(lw2 - 0.3, 0.75, 0.03), Vector3(sx * lw2 * 0.5, y, 0.045), trim)
		MF.add_box(leaf, Vector3(lw2 - 0.3, 0.75, 0.03), Vector3(sx * lw2 * 0.5, y, -0.045), trim)
	# maçaneta dos dois lados
	MF.add_sphere(leaf, 0.04, Vector3(sx * (lw2 - 0.12), 1.05, 0.07), MF.metal_mat(Color(0.7, 0.55, 0.3)))
	MF.add_sphere(leaf, 0.04, Vector3(sx * (lw2 - 0.12), 1.05, -0.07), MF.metal_mat(Color(0.7, 0.55, 0.3)))
	var body := StaticBody3D.new()
	body.collision_layer = 1
	leaf.add_child(body)
	_shape = MF.add_collision_box(body, Vector3(lw2, height, 0.08), Vector3(sx * lw2 * 0.5, height * 0.5, 0))


func _ready() -> void:
	all.append(self)
	add_to_group("interactable")
	_check = randf() * 0.25


var closed_text := "Fechado"


func get_interact_text(_p: Node) -> String:
	return closed_text if is_locked() else ""


func interact(_p: Node) -> void:
	Sfx.play_3d("door_locked", global_position + Vector3(0, 1.1, 0), -8.0, 0.1, 25.0)


func _exit_tree() -> void:
	all.erase(self)


func is_locked() -> bool:
	return locked_fn.is_valid() and bool(locked_fn.call())


## Mantém a porta aberta por um tempo (moradores passando). dir: de que lado
## vem quem passa (+1 de fora, -1 de dentro).
func pass_through(from: Vector3) -> void:
	if _hold < 2.0 and partner:
		partner._hold = 2.2
	_hold = 2.2
	_open_dir = 1.0
	if swing:
		_open_dir = 1.0 if to_local(from).z > 0.0 else -1.0


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.2
		var p: Node3D = Game.player
		if p and p.global_position.distance_squared_to(global_position) < 3.2 and not is_locked():
			pass_through(p.global_position)
	_hold -= delta
	_target = (1.45 if not swing else 1.25) * _open_dir if _hold > 0.0 else 0.0
	var prev := _ang
	if swing:
		# portas vaivém balançam e voltam com uma mola
		_ang = lerpf(_ang, _target, 1.0 - exp(-delta * (9.0 if _target != 0.0 else 4.0)))
		if _target == 0.0:
			_ang = _ang * (1.0 - delta * 0.5) + sin(Time.get_ticks_msec() * 0.012) * absf(_ang) * 0.06
	else:
		_ang = move_toward(_ang, _target, delta * 2.6)
	if prev == _ang and not swing:
		return
	var sx := -1.0 if flip else 1.0
	leaf.rotation.y = _ang * sx
	if leaf2:
		leaf2.rotation.y = -_ang
	if _shape:
		_shape.disabled = absf(_ang) > 0.35
	var open := absf(_ang) > 0.15
	if open != _was_open:
		_was_open = open
		if Game.started:
			if open:
				Sfx.play_3d("door_open" if not swing else "door_swing", global_position + Vector3(0, 1.2, 0), -10.0, 0.1, 40.0)
			elif not swing:
				Sfx.play_3d("door_close", global_position + Vector3(0, 1.2, 0), -9.0, 0.1, 40.0)
