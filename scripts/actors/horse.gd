class_name Horse
extends CharacterBody3D
## Cavalo do jogador. Montado: direção relativa à câmera, andaduras
## (passo, trote, meio-galope, galope com esporas no Shift), fôlego e salto.
## Solto: pasta, e corre até o jogador quando ele assobia (H).

const GAITS := [0.0, 2.2, 5.5, 10.0, 16.5]
const GAIT_NAMES := ["Parado", "Passo", "Trote", "Meio-galope", "Galope"]

var model: HorseModel
var rider: Node3D = null
var gait := 0
var stamina := 100.0
var health := 160.0
var horse_name := "Ventania"
var _speed := 0.0
var _called_by: Node3D = null
var _step_t := 0.0
var _spur_cd := 0.0
var _hold_w := 0.0
var _neigh_t := 8.0
# conduzido por roteiro (cinemática): vai para script_target em script_speed
var scripted := false
var script_target := Vector3.ZERO
var script_speed := 0.0


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 16
	collision_mask = 1 | 2 | 4
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.6
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.9
	cs.shape = cap
	cs.position = Vector3(0, 0.95, 0)
	add_child(cs)
	var cs2 := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.7, 0.8, 2.2)
	cs2.shape = box
	cs2.position = Vector3(0, 1.35, -0.1)
	add_child(cs2)
	model = HorseModel.new()
	model.coat = Color(0.42, 0.24, 0.12)
	model.mane_color = Color(0.08, 0.06, 0.05)
	model.saddle = true
	add_child(model)


func saddle_transform() -> Transform3D:
	if model.saddle_point:
		return model.saddle_point.global_transform
	return global_transform.translated(Vector3(0, 1.6, 0))


func set_rider(r: Node3D) -> void:
	rider = r
	_called_by = null
	if r == null:
		gait = 0


func get_interact_text(p: Node) -> String:
	if rider or p.get("mounted"):
		return ""
	return "Montar em %s" % horse_name


func interact(p: Node) -> void:
	p.call("mount", self)


func call_to(p: Node3D) -> void:
	var d := global_position.distance_to(p.global_position)
	if d > 180.0:
		# aparece fora da vista, atrás do jogador
		var back := p.global_transform.basis.z
		if Game.camera:
			back = Game.camera.global_transform.basis.z
		back.y = 0
		var np := p.global_position + back.normalized() * 45.0
		np.y = Game.terrain.get_height(np.x, np.z) + 0.3
		global_position = np
	_called_by = p
	_neigh_t = 0.5


func take_damage(amount: float, _from: Vector3, _hit: Vector3, _attacker: Node) -> void:
	health -= amount * 0.6
	Sfx.play_3d("neigh", global_position, -2.0, 0.2)
	if health <= 0.0:
		health = 160.0
		if rider:
			rider.call("dismount")
		Game.notify.emit("%s fugiu assustado! Assobie (H) para chamá-lo." % horse_name)
		global_position += Vector3(randf_range(-60, 60), 0, randf_range(-60, 60))
		global_position.y = Game.terrain.get_height(global_position.x, global_position.z) + 0.5


func _physics_process(delta: float) -> void:
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity", 20.0)
	var desired := Vector3.ZERO
	var target_speed := 0.0
	_spur_cd -= delta
	if scripted:
		var to := script_target - global_position
		to.y = 0.0
		if to.length() > 0.3:
			desired = to.normalized()
		target_speed = script_speed
	elif rider and Game.started and not get_tree().paused and not rider.get("locked"):
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var yaw: float = rider.get("yaw")
		var dir := Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y)
		dir.y = 0
		if input.length() > 0.15:
			desired = dir.normalized()
			_hold_w += delta
			if gait < 2:
				gait = 2
			if _hold_w > 1.5 and gait < 3:
				gait = 3
			if Input.is_action_pressed("walk"):
				gait = 1
			if Input.is_action_just_pressed("sprint") and _spur_cd <= 0.0 and stamina > 8.0:
				gait = mini(gait + 1, 4)
				stamina -= 9.0
				_spur_cd = 0.25
				Sfx.play_3d("hoof", global_position, -6.0, 0.3)
			elif gait == 4 and not Input.is_action_pressed("sprint") and _spur_cd < -1.4:
				gait = 3
			if gait == 4 and Input.is_action_pressed("sprint") and _spur_cd < -0.6:
				_spur_cd = 0.0
				stamina -= 3.0
		else:
			_hold_w = 0.0
			gait = 0
		if stamina <= 0.0 and gait > 2:
			gait = 2
			Game.notify.emit("%s está exausto!" % horse_name)
		target_speed = GAITS[gait]
		if is_on_floor() and Input.is_action_just_pressed("jump") and _speed > 3.0:
			velocity.y = 6.8
	elif _called_by and is_instance_valid(_called_by):
		var to := _called_by.global_position - global_position
		to.y = 0
		var d := to.length()
		if d > 3.5:
			desired = to / d
			target_speed = 12.0 if d > 25.0 else 4.0
		else:
			_called_by = null
	# fôlego
	if gait <= 2:
		stamina = minf(100.0, stamina + 9.0 * delta)
	if Game.terrain and Game.terrain.in_water(global_position + Vector3(0, 0.6, 0)):
		target_speed *= 0.5

	# virar em direção desejada
	if desired.length() > 0.1:
		var target_yaw := atan2(-desired.x, -desired.z)
		var turn_rate := lerpf(3.2, 1.6, clampf(_speed / 16.0, 0.0, 1.0))
		var diff := wrapf(target_yaw - rotation.y, -PI, PI)
		rotation.y += clampf(diff, -turn_rate * delta, turn_rate * delta)
		# vira para trás devagar
		if absf(diff) > 2.2:
			target_speed = minf(target_speed, 2.0)
	_speed = move_toward(_speed, target_speed, delta * (6.0 if target_speed > _speed else 10.0))
	var fwd := -global_transform.basis.z
	velocity.x = fwd.x * _speed
	velocity.z = fwd.z * _speed
	if not is_on_floor():
		velocity.y -= g * delta
	move_and_slide()
	if is_on_wall() and _speed > 6.0:
		_speed *= 0.5

	model.speed = Vector2(velocity.x, velocity.z).length()
	model.airborne = not is_on_floor() and velocity.y > 0.5
	# inclinar o modelo conforme o terreno
	if Game.terrain:
		var n: Vector3 = Game.terrain.get_normal(global_position.x, global_position.z)
		var local_n := global_transform.basis.inverse() * n
		model.rotation.x = lerpf(model.rotation.x, -atan2(local_n.z, local_n.y) * 0.8, 1.0 - exp(-delta * 6.0))
	# sons de casco
	if model.speed > 0.5 and is_on_floor():
		_step_t += delta * model.speed * (0.45 if model.speed < 9.0 else 0.32)
		if _step_t > 1.0:
			_step_t = 0.0
			Sfx.play_3d("hoof", global_position, -10.0 + minf(model.speed, 10.0), 0.12)
			if model.speed > 9.0:
				Sfx.play_3d("hoof", global_position + fwd, -12.0, 0.2)
	_neigh_t -= delta
	if _neigh_t <= 0.0:
		_neigh_t = randf_range(25.0, 60.0)
		if _called_by or randf() < 0.3:
			Sfx.play_3d("neigh", global_position + Vector3(0, 1.8, 0), -8.0, 0.1)
