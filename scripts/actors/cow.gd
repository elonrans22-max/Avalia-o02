class_name Cow
extends CharacterBody3D
## Uma rês do rebanho. Pasta andando devagar e arrancando o capim, vai beber
## no bebedouro, come feno no cocho, rumina em pé ou deitada (deita mais de
## noite e no calor do meio-dia), muge (e as outras respondem; o bezerro
## chama a mãe), espanta moscas com o rabo, as orelhas e a cabeça, lambe o
## focinho, olha quem chega perto, se afasta de quem vem a pé e dispara com
## tiro ou cavaleiro a galope. Atirar no gado do rancho tira honra.

var model: CowModel
var herd: Herd
var mother: Cow
var state := "graze"
var health := 140.0
var voice := 0
var pitch := 1.0
var heading := 0.0

var _t := 0.0
var _move_t := 0.0
var _moving := false
var _bite_t := 1.0
var _swish_t := 3.0
var _ear_t := 1.0
var _toss_t := 20.0
var _lick_t := 30.0
var _moo_cd := 60.0
var _moo_snd := -1.0
var _answer_t := -1.0
var _target := Vector3.ZERO
var _then := "graze"
var _threat := Vector3.ZERO
var _wander := 0.0
var _skip := 0
var _step_ph := 0.0
var _purpose := ""


func setup(h: Herd, breed: String, sex: String, variant: int, horns: int) -> void:
	herd = h
	model = CowModel.new()
	model.configure(breed, sex, variant, horns)
	add_child(model)
	if sex == "calf":
		voice = 4
	elif sex == "bull":
		voice = 3
	else:
		voice = variant % 3
	pitch = 1.0 + (float(variant % 5) - 2.0) * 0.03
	if sex == "calf":
		health = 60.0


func _ready() -> void:
	add_to_group("cattle")
	collision_layer = 4
	collision_mask = 1
	floor_max_angle = deg_to_rad(50.0)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var s := model.size if model else 1.0
	box.size = Vector3(0.75, 1.25, 1.95) * s
	cs.shape = box
	cs.position = Vector3(0, box.size.y * 0.5 + 0.12 * s, 0)
	cs.name = "Shape"
	add_child(cs)
	heading = rotation.y
	_wander = randf_range(-1.0, 1.0)
	_moo_cd = randf_range(20.0, 140.0)
	_swish_t = randf_range(1.0, 6.0)
	_t = randf_range(10.0, 60.0)
	Game.gunshot.connect(_on_gunshot)


func is_headshot(p: Vector3) -> bool:
	return p.y - global_position.y > 1.15 * model.size and (p - global_position).dot(-global_transform.basis.z) > 0.55 * model.size


func get_interact_text(_p: Node) -> String:
	return ""


func take_damage(amount: float, from: Vector3, _hit: Vector3, attacker: Node) -> void:
	if state == "dead":
		return
	health -= amount
	if health <= 0.0:
		state = "dead"
		($Shape as CollisionShape3D).disabled = true
		collision_layer = 0
		velocity = Vector3.ZERO
		var side := 1.0 if (from - global_position).dot(global_transform.basis.x) < 0.0 else -1.0
		model.play_death(side)
		Sfx.play_3d("cow_moo_3", global_position + Vector3(0, 1.2, 0), -4.0, 0.0, 200.0)
		if attacker and attacker.is_in_group("player"):
			Game.add_honor(-2)
			Game.notify.emit("Você matou uma rês do rancho. Isso não vai pegar bem.")
		if herd:
			herd.alarm(global_position, self)
		return
	Sfx.play_3d("cow_snort", global_position + Vector3(0, 1.2, 0), -4.0, 0.1, 60.0)
	if herd:
		herd.alarm(from, null)


func _on_gunshot(pos: Vector3, _bp: bool) -> void:
	if state == "dead" or pos.distance_to(global_position) > 110.0:
		return
	startle(pos, 1.0)


## Assusta: dispara para longe da ameaça (força 0..1).
func startle(from: Vector3, strength: float) -> void:
	if state == "dead":
		return
	_threat = from
	if model.lying:
		model.lying = false
	state = "flee" if strength > 0.4 else "alert"
	_t = randf_range(6.0, 10.0) * strength + (randf_range(5.0, 9.0) if state == "alert" else 0.0)
	model.graze = 0.0
	model.chewing = false
	if randf() < 0.5:
		Sfx.play_3d("cow_snort", global_position + Vector3(0, 1.2, 0), -6.0, 0.12, 60.0)


func moo(answer := false) -> void:
	if state == "dead" or _moo_snd > 0.0:
		return
	var dur: float = [2.0, 1.6, 2.6, 1.8, 1.1][voice]
	model.moo(dur * 0.9)
	_moo_snd = 0.18
	_moo_cd = randf_range(50.0, 160.0) if not answer else randf_range(30.0, 90.0)
	if herd and not answer:
		herd.heard_moo(self)


func answer_after(delay: float) -> void:
	if _answer_t < 0.0 and _moo_cd > 3.0:
		_answer_t = delay


# =============================================================== decisão
func _choose() -> void:
	var r := randf()
	var night := Game.is_night()
	var hot := Game.time_of_day > 12.0 and Game.time_of_day < 15.5
	var lie_p := 0.5 if night else (0.22 if hot else 0.08)
	if model.sex == "calf" and mother and is_instance_valid(mother) and global_position.distance_to(mother.global_position) > 9.0:
		_go(mother.global_position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), "graze")
		return
	if herd and herd.waters.size() > 0 and r < 0.12:
		var w: Vector3 = herd.waters[randi() % herd.waters.size()]
		_go(_approach(w, 1.9), "drink")
	elif herd and herd.feeders.size() > 0 and r < 0.2:
		var f: Vector3 = herd.feeders[randi() % herd.feeders.size()]
		_go(_approach(f, 1.8), "feed")
	elif r < 0.2 + lie_p:
		state = "lie"
		_t = randf_range(60.0, 200.0) * (1.6 if night else 1.0)
		model.lying = true
		model.graze = 0.0
	elif r < 0.38 + lie_p:
		state = "stand"
		_t = randf_range(15.0, 50.0)
	elif r < 0.5 + lie_p and herd:
		# muda de lugar: um pedaço de pasto perto do rebanho
		_go(herd.pick_spot(global_position), "graze")
	else:
		state = "graze"
		_t = randf_range(25.0, 80.0)
		_moving = false
		_move_t = randf_range(1.0, 4.0)


## Lugar para encostar no cocho ou no bebedouro, pelo lado de onde vem.
func _approach(c: Vector3, dist: float) -> Vector3:
	var off := global_position - c
	off.y = 0
	if off.length() < 0.1:
		off = Vector3(1, 0, 0)
	var a := atan2(off.x, off.z) + randf_range(-0.5, 0.5)
	return c + Vector3(sin(a), 0, cos(a)) * dist


func _go(p: Vector3, then: String) -> void:
	state = "walk"
	_target = p
	_then = then
	_t = 40.0


# =============================================================== física
func _physics_process(delta: float) -> void:
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity", 20.0)
	if state == "dead":
		if not is_on_floor():
			velocity = Vector3(0, velocity.y - g * delta, 0)
			move_and_slide()
		return
	if not Game.started and not herd.always_on:
		return
	var p: Node3D = Game.player
	var pd := global_position.distance_to(p.global_position) if p else 999.0
	if pd > 420.0 and not herd.always_on:
		return
	_skip += 1
	var k := 1
	if pd > 110.0 and state != "flee" and not herd.always_on:
		if _skip % 3 != 0:
			return
		k = 3
	delta *= k
	_t -= delta
	_moo_cd -= delta
	var spd := 0.0
	var desired := heading
	var want_move := false
	# ---- o jogador por perto
	var look := 0.0
	var alert := 0.0
	if p and pd < 14.0 and state != "flee":
		var to_p := p.global_position - global_position
		var rel := wrapf(atan2(-to_p.x, -to_p.z) - heading, -PI, PI)
		look = clampf(rel, -0.9, 0.9)
		alert = clampf((14.0 - pd) / 8.0, 0.0, 1.0) * 0.7
		var pv: Vector3 = p.get("velocity") if p.get("velocity") != null else Vector3.ZERO
		var fast := pv.length() > 5.5 or bool(p.get("mounted")) and pv.length() > 3.0
		if fast and pd < 12.0:
			startle(p.global_position, 0.6)
		elif pd < 3.2 and state != "walk" and not model.lying:
			# se afasta de quem chega a pé
			var away := (global_position - p.global_position)
			away.y = 0
			_go(global_position + away.normalized() * randf_range(4.0, 7.0), "stand")
	match state:
		"graze":
			model.graze = 1.0
			model.chewing = false
			_move_t -= delta
			if _move_t <= 0.0:
				_moving = not _moving
				_move_t = randf_range(1.5, 4.0) if _moving else randf_range(3.0, 9.0)
				_wander = clampf(_wander + randf_range(-0.6, 0.6), -1.0, 1.0)
			if _moving:
				want_move = true
				spd = 0.32
				desired = heading + _wander * 0.4 * delta * 4.0
			else:
				_bite_t -= delta
				if _bite_t <= 0.0:
					_bite_t = randf_range(0.9, 2.2)
					model.bite()
					if pd < 22.0:
						Sfx.play_3d("grass_tear", _mouth_pos(), -12.0, 0.15, 24.0)
			if _t <= 0.0:
				_choose()
		"walk":
			model.graze = 0.0
			model.chewing = false
			var to := _target - global_position
			to.y = 0
			if to.length() < 1.0 or _t <= 0.0:
				state = _then
				_t = randf_range(12.0, 30.0) if _then in ["drink", "feed"] else randf_range(15.0, 45.0)
				_moving = false
			else:
				want_move = true
				spd = 1.05 if model.sex != "calf" else 1.3
				desired = atan2(-to.x, -to.z)
		"drink":
			model.graze = 0.0
			model.drink = 1.0
			model.chewing = false
			if herd and herd.waters.size() > 0:
				var near_w: Vector3 = herd.nearest(herd.waters, global_position)
				var to_w := near_w - global_position
				desired = atan2(-to_w.x, -to_w.z)
			if _t <= 0.0:
				model.drink = 0.0
				_choose()
		"feed":
			model.graze = 0.55
			if herd and herd.feeders.size() > 0:
				var near_f: Vector3 = herd.nearest(herd.feeders, global_position)
				var to_f := near_f - global_position
				desired = atan2(-to_f.x, -to_f.z)
			_bite_t -= delta
			if _bite_t <= 0.0:
				_bite_t = randf_range(1.5, 3.0)
				model.bite()
			if _t <= 0.0:
				model.graze = 0.0
				_choose()
		"stand":
			model.graze = 0.0
			model.chewing = true
			if _t <= 0.0:
				_choose()
		"lie":
			model.chewing = model.is_down()
			if _t <= 0.0:
				model.lying = false
				if model.is_up():
					state = "stand"
					_t = randf_range(5.0, 15.0)
		"alert":
			model.graze = 0.0
			model.chewing = false
			alert = 1.0
			var to_t := _threat - global_position
			look = clampf(wrapf(atan2(-to_t.x, -to_t.z) - heading, -PI, PI), -0.9, 0.9)
			if _t <= 0.0:
				_choose()
		"flee":
			model.graze = 0.0
			model.chewing = false
			alert = 1.0
			if model.is_up():
				var away := global_position - _threat
				away.y = 0
				var dir := away.normalized()
				# o rebanho corre junto (puxa para o meio da manada)
				if herd:
					var to_c := herd.center_of_mass() - global_position
					to_c.y = 0
					dir = (dir + to_c.normalized() * 0.35 * clampf(to_c.length() / 15.0, 0.0, 1.0)).normalized()
				desired = atan2(-dir.x, -dir.z)
				want_move = true
				spd = 4.2 if model.sex != "calf" else 4.6
			if _t <= 0.0:
				state = "alert"
				_t = randf_range(4.0, 8.0)
	if state != "drink":
		model.drink = 0.0
	model.alert = alert
	model.look_yaw = look
	# ---- ficar no pasto e não trombar nas outras
	if want_move and herd:
		var steer := herd.steer(self, desired)
		desired = steer
	# ---- virar devagar (gado não gira no lugar)
	var turn_rate := 1.1 if spd < 2.0 else 1.8
	var dh := wrapf(desired - heading, -PI, PI)
	var turn := clampf(dh, -turn_rate * delta, turn_rate * delta)
	heading += turn
	if want_move and absf(dh) > 1.2:
		spd *= 0.35
	rotation.y = heading
	model.turn = turn / maxf(delta, 0.001)
	var fwd := Vector3(-sin(heading), 0, -cos(heading))
	var cur := Vector2(velocity.x, velocity.z).length()
	var tgt := spd if want_move else 0.0
	var ns := move_toward(cur, tgt, delta * (2.5 if tgt > cur else 3.5))
	model.speed = ns
	if is_on_floor():
		velocity.x = fwd.x * ns
		velocity.z = fwd.z * ns
		velocity.y = -0.5
	else:
		velocity.y -= g * delta
	if k > 1:
		velocity *= k
		move_and_slide()
		velocity /= k
	else:
		move_and_slide()
	if is_on_wall() and want_move and state == "walk":
		_target = herd.pick_spot(global_position) if herd else global_position
	# ---- inclinação do terreno
	if Game.terrain and pd < 120.0:
		var L := 0.9 * model.size
		var hf: float = Game.terrain.get_height(global_position.x + fwd.x * L, global_position.z + fwd.z * L)
		var hb: float = Game.terrain.get_height(global_position.x - fwd.x * L, global_position.z - fwd.z * L)
		model.rotation.x = lerpf(model.rotation.x, atan2(hf - hb, 2.0 * L), 0.2)
	# ---- pequenos gestos: rabo, orelhas, cabeça, língua, mugido
	_ambient(delta, pd)


func _mouth_pos() -> Vector3:
	return global_position + Vector3(-sin(heading), 0, -cos(heading)) * 1.25 * model.size + Vector3(0, 0.2, 0)


func _ambient(delta: float, pd: float) -> void:
	var day := not Game.is_night()
	_swish_t -= delta
	if _swish_t <= 0.0:
		_swish_t = randf_range(2.0, 6.0) if day else randf_range(8.0, 20.0)
		model.swish()
	_ear_t -= delta
	if _ear_t <= 0.0:
		_ear_t = randf_range(0.8, 4.0)
		model.flick_ear()
	_toss_t -= delta
	if _toss_t <= 0.0:
		_toss_t = randf_range(12.0, 40.0)
		if state in ["stand", "walk", "lie"]:
			model.toss_head()
	_lick_t -= delta
	if _lick_t <= 0.0:
		_lick_t = randf_range(15.0, 50.0)
		if state in ["stand", "lie", "alert"]:
			model.lick()
	# mugido: sai quando a boca já abriu
	if _moo_snd > 0.0:
		_moo_snd -= delta
		if _moo_snd <= 0.0:
			_moo_snd = -1.0
			if pd < 400.0:
				var nm := "cow_moo_%d" % voice
				Sfx.play_3d(nm, global_position + Vector3(0, 1.3 * model.size, 0) + Vector3(-sin(heading), 0, -cos(heading)) * model.size, -2.0, 0.0, 380.0, pitch)
	if _answer_t >= 0.0:
		_answer_t -= delta
		if _answer_t < 0.0:
			moo(true)
	if _moo_cd <= 0.0 and state != "lie":
		# mais mugidos de manhã cedo, no fim da tarde e longe da manada
		var tod := Game.time_of_day
		var chatty := (tod > 5.5 and tod < 8.0) or (tod > 17.0 and tod < 19.5)
		var lost := herd != null and global_position.distance_to(herd.center_of_mass()) > 22.0
		if model.sex == "calf" and mother and is_instance_valid(mother) and global_position.distance_to(mother.global_position) > 10.0:
			lost = true
		if chatty or lost or randf() < 0.5:
			moo()
		else:
			_moo_cd = randf_range(20.0, 60.0)
	# passos perto do jogador
	if pd < 16.0 and model.speed > 0.2:
		var ph := model.phase * 4.0
		if floorf(ph) != floorf(_step_ph):
			Sfx.play_3d("step_dirt_h" if model.speed > 2.5 else "step_dirt", global_position, -14.0 if model.speed < 2.5 else -8.0, 0.1, 24.0)
		_step_ph = ph
