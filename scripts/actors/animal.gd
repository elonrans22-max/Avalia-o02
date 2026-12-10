class_name Animal
extends CharacterBody3D
## Fauna: coiotes (atacam à noite ou quando feridos) e cervos (fogem).
## Depois de abatidos podem ser esfolados para vender as peles.

var species := "coyote"
var model: QuadrupedModel
var health := 40.0
var state := "wander"     # wander, flee, attack, dead
var skinned := false
var _target := Vector3.ZERO
var _t := 0.0
var _bite_cd := 0.0
var _howl_cd := 0.0
var home := Vector3.ZERO


var _skip := 0

func setup(sp: String) -> void:
	species = sp
	match sp:
		"coyote":
			model = CoyoteModel.new()
			health = 35.0
		"deer":
			model = DeerModel.new()
			health = 55.0
		_:
			model = CoyoteModel.new()
	add_child(model)


func _ready() -> void:
	add_to_group("animals")
	add_to_group("interactable")
	collision_layer = 4
	collision_mask = 1
	floor_max_angle = deg_to_rad(55.0)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 0.6, 0.9) if species == "coyote" else Vector3(0.5, 1.1, 1.3)
	cs.shape = box
	cs.position = Vector3(0, box.size.y * 0.5 + 0.1, 0)
	cs.name = "Shape"
	add_child(cs)
	if model == null:
		setup(species)
	home = global_position
	_pick()
	_howl_cd = randf_range(20.0, 60.0)
	Game.gunshot.connect(_on_gunshot)


func _pick() -> void:
	_target = home + Vector3(randf_range(-30, 30), 0, randf_range(-30, 30))
	_t = randf_range(4.0, 10.0)


func is_headshot(p: Vector3) -> bool:
	return p.y - global_position.y > (0.5 if species == "coyote" else 1.1)


func get_interact_text(_p: Node) -> String:
	if state == "dead" and not skinned:
		return "Esfolar %s" % ("coiote" if species == "coyote" else "cervo")
	return ""


func interact(_p: Node) -> void:
	if state != "dead" or skinned:
		return
	skinned = true
	Game.pelts += 1
	var key := "pelt_" + species
	Game.mission_flags[key] = int(Game.mission_flags.get(key, 0)) + 1
	Game.notify.emit("Pele de %s obtida. Venda no Armazém Geral." % ("coiote" if species == "coyote" else "cervo"))
	Sfx.play_2d("punch", -10.0)
	var tw := create_tween()
	tw.tween_interval(2.0)
	tw.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), 1.0)
	tw.tween_callback(queue_free)


func take_damage(amount: float, from: Vector3, _hit: Vector3, attacker: Node) -> void:
	if state == "dead":
		return
	health -= amount
	if health <= 0.0:
		state = "dead"
		$Shape.disabled = true
		collision_layer = 0
		model.play_death()
		velocity = Vector3.ZERO
		if attacker and attacker.is_in_group("player"):
			Game.add_honor(0)
		return
	if species == "coyote":
		state = "attack"
	else:
		state = "flee"
		_target = global_position + (global_position - from).normalized() * 60.0
		_t = 6.0


func _on_gunshot(pos: Vector3, _bp: bool) -> void:
	if state == "dead" or pos.distance_to(global_position) > 70.0:
		return
	if species == "deer" or (species == "coyote" and not Game.is_night()):
		state = "flee"
		_target = global_position + (global_position - pos).normalized() * 60.0
		_t = 6.0


func _physics_process(delta: float) -> void:
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity", 20.0)
	if state == "dead":
		if not is_on_floor():
			velocity = Vector3(0, velocity.y - g * delta, 0)
			move_and_slide()
		return
	if not Game.started:
		return
	var p: Node3D = Game.player
	var far_d := global_position.distance_to(p.global_position) if p else 0.0
	if far_d > 300.0:
		return
	# longe do jogador (e sem caçar ninguém) o bicho pensa e anda a cada
	# 3 passos de física, com passo 3 vezes maior
	_skip += 1
	var k := 1
	if far_d > 90.0 and state != "attack":
		if _skip % 3 != 0:
			return
		k = 3
	delta *= k
	_t -= delta
	_bite_cd -= delta
	_howl_cd -= delta
	var speed := 0.0
	var dir := Vector3.ZERO
	var pd := 999.0
	if p and not p.get("dead"):
		pd = global_position.distance_to(p.global_position)
	match state:
		"wander":
			var to := _target - global_position
			to.y = 0
			if to.length() < 1.5 or _t < 0.0:
				_pick()
			dir = to.normalized()
			speed = 1.3 if species == "coyote" else 1.0
			if _t > 6.0:
				speed = 0.0
			if species == "deer" and pd < 28.0 and p.velocity.length() > 2.5:
				state = "flee"
				_target = global_position + (global_position - p.global_position).normalized() * 70.0
				_t = 7.0
			if species == "coyote" and Game.is_night() and pd < 32.0:
				state = "attack"
			if species == "coyote" and Game.is_night() and _howl_cd < 0.0:
				_howl_cd = randf_range(30.0, 80.0)
				Sfx.play_3d("coyote", global_position, 2.0, 0.15, 500.0)
		"flee":
			var to2 := _target - global_position
			to2.y = 0
			dir = to2.normalized()
			speed = 9.0 if species == "deer" else 7.5
			if _t < 0.0:
				state = "wander"
				home = global_position
				_pick()
		"attack":
			if p == null or p.get("dead") or pd > 60.0:
				state = "wander"
			else:
				var to3 := p.global_position - global_position
				to3.y = 0
				dir = to3.normalized()
				speed = 8.0 if pd > 1.6 else 0.0
				if pd < 1.9 and _bite_cd <= 0.0:
					_bite_cd = 1.1
					var target: Node = p
					if p.get("mounted") and p.get("horse"):
						target = p.get("horse")
					target.call("take_damage", 7.0, global_position, p.global_position + Vector3(0, 0.6, 0), self)
	if is_on_floor():
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
	else:
		velocity.y -= g * delta
	if k > 1:
		velocity *= k
		move_and_slide()
		velocity /= k
	else:
		move_and_slide()
	if is_on_wall() and speed > 0.0 and state != "attack":
		_pick()
	var hv := Vector2(velocity.x, velocity.z)
	if hv.length() > 0.2:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-velocity.x, -velocity.z), 1.0 - exp(-delta * 8.0))
	model.speed = hv.length() * (1.6 if species == "coyote" else 1.2)
