class_name NPC
extends CharacterBody3D
## NPC humano: morador, bandido, homem da lei, comerciante ou duelista.

signal died(npc: NPC)

var role := "civilian"        # civilian, bandit, lawman, vendor, duelist
var display_name := "Morador"
var health := 100.0
var model: HumanoidModel
var hostile := false
var state := "idle"           # idle, wander, talk, flee, combat, dead, duel, scripted, route, act
var talk_partner: Node3D = null
var home := Vector3.ZERO
var waypoints: Array[Vector3] = []
var target_pos := Vector3.ZERO
var accuracy := 0.5
var damage := 8.0
static var combat_count := 0
var loot_money := 0
var looted := false
var interact_text := ""
var interact_cb: Callable
var face_yaw := 0.0
var bounty_kill := 0
var weapon_kind := 1          # 1 revólver, 2 rifle

var _wait := 0.0
var _shoot_cd := 2.0
var _strafe := 1.0
var _strafe_t := 0.0
var _flee_from := Vector3.ZERO
var _flee_t := 0.0
var _scream_cd := 0.0
var _think := 0.0
var _dead_t := 0.0
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO
var _alerted_t := 0.0

# vida na cidade (TownLife)
var life: RefCounted = null
var route: Array[Vector3] = []
var _route_i := 0
var _route_cb: Callable
var _act_pos := Vector3.ZERO
var _act_yaw := 0.0
var _gy := 0.0
var _ray_t := 0.0
var _lantern_t := 0.0
var hidden := false
var _rspd := 0.0
var _door_t := 0.0
## ritmo próprio de cada pessoa (uns andam mais depressa que outros)
var pace := 1.0
## Personalidade, manias e reações (NpcMind)
var mind: NpcMind = null
## Quem o homem da lei está perseguindo (estado "chase")
var chase_target: NPC = null
## Controlado de fora (TownRider: montado, subindo ou descendo do cavalo)
var ext_ctrl := false


var _lod_skip := 0

func setup(r: String, appearance: Dictionary) -> void:
	role = r
	model = HumanoidModel.new()
	for k in appearance:
		model.set(k, appearance[k])
	add_child(model)


func _ready() -> void:
	add_to_group("npcs")
	add_to_group("interactable")
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 16
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.4
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	cs.name = "Shape"
	add_child(cs)
	if model == null:
		setup(role, {})
	model.footstep.connect(_on_footstep)
	home = global_position
	_last_pos = global_position
	Game.gunshot.connect(_on_gunshot)
	if role == "bandit":
		hostile = true
		accuracy = randf_range(0.28, 0.45)
		model.set_holding(weapon_kind)
	if role == "vendor":
		state = "idle"
	if role in ["civilian", "vendor", "lawman"]:
		mind = NpcMind.new(self)
	pace = 0.9 + 0.2 * float(absi(hash(display_name + str(get_instance_id()))) % 1000) / 1000.0
	# os velhos andam mais devagar
	pace *= 1.0 - 0.2 * clampf((model.age - 0.6) / 0.35, 0.0, 1.0)
	face_yaw = rotation.y
	rotation.y = 0.0
	model.rotation.y = face_yaw


# ------------------------------------------------------------ rotina
## Anda pelos pontos (sem física: segue o chão por raio) e chama cb no fim.
func go_route(path: Array[Vector3], cb: Callable) -> void:
	route = path.duplicate()
	_route_i = 0
	# continua do passo em que estava (sem arrancar em velocidade cheia)
	_rspd = minf(Vector2(velocity.x, velocity.z).length(), 1.6) if state in ["route", "wander"] else 0.0
	_route_cb = cb
	state = "route"
	_gy = global_position.y
	_shape_on(true)


## Fica no lugar fazendo a atividade (HumanRig.Act).
func start_act(pos: Vector3, yaw: float, act: int) -> void:
	state = "act"
	_act_pos = pos
	_act_yaw = yaw
	global_position = pos
	velocity = Vector3.ZERO
	model.activity = act
	model.state = "act"
	model.rotation.y = yaw
	# deitado, a cápsula em pé atrapalharia
	_shape_on(act != HumanRig.Act.LIE)


func teleport_to(p: Vector3) -> void:
	var q := p
	var g := _floor_at(q + Vector3(0, 1.0, 0), 3.0)
	if g > -1e8:
		q.y = g
	global_position = q
	_gy = q.y


func set_hidden(h: bool) -> void:
	hidden = h
	visible = not h
	_shape_on(not h)
	# escondido em casa: o modelo nem anima (economiza processamento)
	if model:
		model.process_mode = Node.PROCESS_MODE_DISABLED if h else Node.PROCESS_MODE_INHERIT
	if h:
		state = "scripted"
	elif state == "scripted":
		state = "idle"


func _shape_on(on: bool) -> void:
	var sh := get_node_or_null("Shape") as CollisionShape3D
	if sh:
		sh.set_deferred("disabled", not on)


func _floor_at(from: Vector3, down: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, down, 0), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return -1e9
	return (hit["position"] as Vector3).y


func _route_step(delta: float) -> void:
	if _route_i >= route.size():
		state = "idle"
		route.clear()
		if _route_cb.is_valid():
			var cb := _route_cb
			_route_cb = Callable()
			cb.call()
		return
	var tgt := route[_route_i]
	var pos := global_position
	var to := tgt - pos
	to.y = 0.0
	var dist := to.length()
	var last := _route_i == route.size() - 1
	var nxt := Vector3.ZERO
	if not last:
		nxt = route[_route_i + 1] - tgt
		nxt.y = 0.0
	# chegou no ponto (ou já passou dele rumo ao próximo)
	if dist < (0.12 if last else 0.3) or (not last and dist < 0.8 and nxt.length() > 0.01 and to.dot(nxt) < 0.0):
		_route_i += 1
		if last:
			_rspd = 0.0
		return
	var dir := to / dist
	# curvas arredondadas: perto do ponto já vai virando para o próximo
	if not last and dist < 0.9 and nxt.length() > 0.01:
		dir = dir.lerp(nxt.normalized(), (1.0 - dist / 0.9) * 0.6).normalized()
	var cruise := 1.45 * pace
	var want := cruise
	if last:
		# freia antes de parar
		want = minf(cruise, sqrt(2.0 * 1.4 * dist) + 0.08)
	# se o corpo ainda está virado para outro lado, diminui o passo e vira
	var fwd := Vector3(-sin(model.rotation.y), 0.0, -cos(model.rotation.y))
	var align := fwd.dot(dir)
	want *= clampf(0.35 + 0.65 * align, 0.25, 1.0)
	var acc := 2.4 if want > _rspd else 3.2
	_rspd = move_toward(_rspd, want, acc * delta)
	var stepv := dir * minf(_rspd * delta, dist)
	var np := pos + stepv
	# chão: degraus, calçadas e escadas
	_ray_t -= delta
	if _ray_t <= 0.0:
		_ray_t = 0.08
		var g := _floor_at(Vector3(np.x, _gy + 1.0, np.z), 2.2)
		if g > -1e8 and g < _gy + 0.5:
			_gy = g
		elif g < -1e8 and Game.terrain:
			_gy = Game.terrain.get_height(np.x, np.z)
	np.y = lerpf(pos.y, _gy, 1.0 - exp(-delta * 14.0))
	velocity = stepv / maxf(delta, 0.0001)
	global_position = np
	# portas abrem quando alguém passa (verifica poucas vezes por segundo)
	_door_t -= delta
	if _door_t <= 0.0:
		_door_t = 0.15
		for d: Door in Door.all:
			if d.global_position.distance_squared_to(np) < 6.0:
				d.pass_through(np)
	if dist > 0.05:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-delta * 7.0))
	model.state = "walk"
	model.move_speed = _rspd


func is_headshot(p: Vector3) -> bool:
	return p.y - global_position.y > 1.5


func get_interact_text(_p: Node) -> String:
	if state == "dead":
		return "" if looted or role == "civilian" and loot_money == 0 else "Saquear corpo"
	if mind and mind.stolen > 0:
		return "Agarrar o ladrão"
	if interact_text != "" and not hostile:
		return interact_text
	return ""


func interact(p: Node) -> void:
	if state == "dead":
		if looted:
			return
		looted = true
		var money := loot_money if loot_money > 0 else randi_range(1, 8)
		Game.add_money(money)
		var ammo := randi_range(2, 6)
		Game.ammo_reserve["revolver"] += ammo
		Game.notify.emit("Saqueou $%d e %d balas" % [money, ammo])
		Sfx.play_2d("cash", -8.0)
		return
	if mind and mind.stolen > 0:
		mind.caught()
		return
	if interact_cb.is_valid():
		interact_cb.call(p, self)


func take_damage(amount: float, from: Vector3, hit_pos: Vector3, attacker: Node) -> void:
	if state == "dead":
		return
	health -= amount
	var by_player := attacker != null and attacker.is_in_group("player")
	if by_player:
		if role == "civilian" or role == "vendor" or (role == "lawman" and Game.wanted == 0):
			Game.add_wanted(25 if role != "lawman" else 60, "Atacou " + display_name)
			Game.add_honor(-6)
			for n in get_tree().get_nodes_in_group("npcs"):
				if n.role == "lawman":
					n.hostile = true
					n.state = "combat"
		if role == "lawman":
			Game.refresh_wanted_timer()
		if role != "duelist" and state != "duel":
			hostile = hostile or role in ["bandit", "lawman"]
	if health <= 0.0:
		die(from, by_player)
		return
	model.play_hit((global_position - from).normalized())
	if role in ["civilian", "vendor"]:
		_start_flee(from)
	elif state != "duel" and state != "scripted":
		_alert()


func die(from: Vector3, by_player: bool) -> void:
	state = "dead"
	hostile = false
	health = 0.0
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 1
	$Shape.disabled = true
	var dir := (global_position - from).normalized()
	model.play_death(dir)
	model.set_holding(0)
	if randf() < 0.5:
		Sfx.play_3d("hurt", global_position, -2.0, 0.3)
	died.emit(self)
	# quem está por perto vê o corpo
	var first := true
	for n in get_tree().get_nodes_in_group("npcs"):
		var o := n as NPC
		if o and o != self and o.mind and o.global_position.distance_squared_to(global_position) < 324.0:
			o.mind.saw_body(self, first)
			first = false
	if by_player:
		Game.player_killed_npc.emit(self, role)
		if role == "bandit":
			Game.add_honor(2)
			if Game.player:
				Game.player.set("focus", minf(100.0, float(Game.player.get("focus")) + 8.0))
		elif role in ["civilian", "vendor"]:
			Game.add_honor(-12)
			Game.add_wanted(50, "Assassinato")


func _alert() -> void:
	if state != "combat":
		_shoot_cd = randf_range(1.2, 2.6)
	state = "combat"
	_alerted_t = 30.0


func _on_gunshot(pos: Vector3, by_player: bool) -> void:
	if state == "dead" or state == "duel" or state == "scripted":
		return
	var d := pos.distance_to(global_position)
	if mind:
		mind.on_gunshot(pos, by_player)
	if role in ["civilian", "vendor"] and d < 45.0 and by_player:
		_start_flee(pos)
	elif role == "bandit" and d < 90.0 and by_player:
		_alert()
	elif role == "lawman" and d < 70.0 and Game.wanted > 0:
		hostile = true
		_alert()


func _start_flee(from: Vector3) -> void:
	_shape_on(true)
	route.clear()
	if role == "vendor":
		# comerciantes se abaixam e protegem a cabeça
		_flee_t = 6.0
		state = "flee"
		_flee_from = from
		return
	state = "flee"
	_flee_from = from
	_flee_t = randf_range(7.0, 12.0)
	if _scream_cd <= 0.0 and randf() < 0.6:
		Sfx.play_3d("scream", global_position + Vector3(0, 1.6, 0), -4.0, 0.25)
		_scream_cd = 4.0


func _physics_process(delta: float) -> void:
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity", 20.0)
	if state == "dead":
		_dead_t += delta
		if not is_on_floor():
			velocity.y -= g * delta
			velocity.x = 0
			velocity.z = 0
			move_and_slide()
		if _dead_t > 150.0 and Game.player and global_position.distance_to(Game.player.global_position) > 80.0:
			queue_free()
		return
	if not Game.started or hidden:
		return
	if ext_ctrl:
		return
	if state == "route" or state == "act":
		_life_tick(delta)
		return
	_scream_cd -= delta
	_shoot_cd -= delta
	_think -= delta
	var p: Node3D = Game.player
	# cálculo de desempenho: NPCs muito longe ficam parados
	var pdist := global_position.distance_to(p.global_position) if p else 0.0
	if pdist > 260.0 and state != "combat":
		return
	# longe (só passeando ou parado) pensa e anda a cada 3 passos de física,
	# com passo 3 vezes maior; perto, ou fugindo/lutando, todo passo
	var k := 1
	if pdist > 70.0 and (state == "idle" or state == "wander"):
		_lod_skip += 1
		if _lod_skip % 3 != 0:
			return
		k = 3
		delta *= k
	var move := Vector3.ZERO
	var speed := 0.0
	var face_target := Vector3.INF
	match state:
		"idle":
			if (role == "civilian" or role == "lawman") and _wait <= 0.0 and not waypoints.is_empty():
				target_pos = waypoints[randi() % waypoints.size()]
				state = "wander"
			_wait -= delta
			if role == "lawman" and Game.wanted > 0 and p and p.global_position.distance_to(global_position) < 60.0:
				hostile = true
				state = "combat"
			if role == "bandit" and p and _can_see(p, 38.0):
				_alert()
		"wander":
			var to := target_pos - global_position
			to.y = 0
			if to.length() < 1.0:
				state = "idle"
				_wait = randf_range(3.0, 12.0)
			else:
				move = to.normalized()
				speed = 1.4 * pace
			if role == "lawman" and Game.wanted > 0 and p and p.global_position.distance_to(global_position) < 60.0:
				hostile = true
				state = "combat"
		"flee":
			_flee_t -= delta
			if role == "vendor":
				if _flee_t <= 0.0:
					state = "idle"
			else:
				var away := global_position - _flee_from
				away.y = 0
				move = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
				speed = 5.5
				if _flee_t <= 0.0:
					state = "idle"
					_wait = 4.0
		"seek":
			# corre até o homem da lei para pedir ajuda
			_flee_t -= delta
			var lt := mind.seek_target() if mind else Vector3.INF
			if lt == Vector3.INF or _flee_t <= 0.0:
				state = "idle"
				_wait = 3.0
			else:
				var tl := lt - global_position
				tl.y = 0
				if tl.length() < 2.2:
					mind.reached_law()
					face_yaw = atan2(-tl.x, -tl.z)
					model.rotation.y = face_yaw
				else:
					move = tl.normalized()
					speed = 4.4
		"chase":
			# o homem da lei corre atrás do ladrão até alcançá-lo
			_flee_t -= delta
			var ct := chase_target
			if ct == null or not is_instance_valid(ct) or ct.state == "dead" or ct.mind == null or ct.mind.stolen <= 0 or _flee_t <= 0.0:
				state = "idle"
				_wait = 3.0
				chase_target = null
			else:
				var tc := ct.global_position - global_position
				tc.y = 0
				if tc.length() < 1.5:
					face_yaw = atan2(-tc.x, -tc.z)
					model.rotation.y = face_yaw
					ct.mind.caught_by_law(self)
					state = "idle"
					_wait = 6.0
					chase_target = null
				else:
					move = tc.normalized()
					speed = 5.2
					model.look_target = ct.global_position + Vector3(0, 1.6, 0)
		"escort":
			# leva o preso até a porta da delegacia, logo atrás dele
			_flee_t -= delta
			var et := chase_target
			var door := Vector3.INF
			var jail: Variant = TownLife.places.get("sheriff")
			if jail != null:
				door = (jail as TownLife.Place).door_out
			var done := et == null or not is_instance_valid(et) or et.state in ["dead", "act", "flee"] or et.hidden or _flee_t <= 0.0
			if not done and et.global_position.distance_to(global_position) > 14.0:
				done = true
			if not done and door != Vector3.INF and global_position.distance_to(door) < 1.6:
				# na porta: entra atrás do preso e vai até a cela
				if mind and mind.escort_inside(et):
					return
				done = true
			if done:
				state = "idle"
				_wait = 5.0
				chase_target = null
			else:
				var behind := et.global_position + et.model.global_basis.z * 1.0 + et.model.global_basis.x * 0.35
				var te := behind - global_position
				te.y = 0
				var dd := te.length()
				if dd > 0.3:
					move = te.normalized()
					speed = clampf(dd * 1.6, 0.0, 3.2)
				model.look_target = et.global_position + Vector3(0, 1.4, 0)
		"combat":
			if p == null or p.get("dead"):
				state = "idle"
			else:
				if role == "lawman" and Game.wanted == 0:
					hostile = false
					state = "idle"
				else:
					_combat(delta, p)
					var to_p := p.global_position - global_position
					to_p.y = 0
					var d := to_p.length()
					face_target = p.global_position
					var desired_d := 16.0 if weapon_kind == 1 else 28.0
					_strafe_t -= delta
					if _strafe_t <= 0.0:
						_strafe_t = randf_range(1.0, 2.6)
						_strafe = -_strafe if randf() < 0.6 else _strafe
					var radial := to_p.normalized() * clampf((d - desired_d) / 6.0, -1.0, 1.0)
					var side := to_p.normalized().cross(Vector3.UP) * _strafe * 0.7
					move = (radial + side)
					if move.length() > 1.0:
						move = move.normalized()
					speed = 3.8 if absf(d - desired_d) > 6.0 else 2.2
					if d > 160.0:
						_alerted_t -= delta * 3.0
					_alerted_t -= delta * (0.0 if d < 80.0 else 1.0)
					if _alerted_t < 0.0:
						state = "idle"
		"talk":
			# conversa: parado, virado para o outro (Dialogues controla as falas)
			if role == "lawman" and Game.wanted > 0 and p and p.global_position.distance_to(global_position) < 60.0:
				hostile = true
				state = "combat"
		"duel", "scripted":
			face_target = Vector3.INF

	var resting := speed == 0.0 and is_on_floor() and Vector2(velocity.x, velocity.z).length_squared() < 0.0004
	if resting:
		# parado no chão: não precisa rodar a física de colisão
		velocity = Vector3.ZERO
	elif is_on_floor():
		# acelera e freia aos poucos (sem trancos ao começar ou parar)
		var tv := Vector2(move.x, move.z) * speed
		var cv := Vector2(velocity.x, velocity.z)
		var acc := 9.0 if state in ["flee", "combat", "seek", "chase"] else (5.0 if state == "escort" else 3.0)
		if tv.length() < cv.length():
			acc *= 1.5
		cv = cv.move_toward(tv, acc * delta)
		velocity.x = cv.x
		velocity.z = cv.y
	else:
		velocity.y -= g * delta
	if not resting:
		if k > 1:
			velocity *= k
			move_and_slide()
			velocity /= k
		else:
			move_and_slide()
	# destravar se preso
	if speed > 0.5:
		if global_position.distance_to(_last_pos) < speed * delta * 0.2:
			_stuck_t += delta
			if _stuck_t > 1.2:
				_stuck_t = 0.0
				if state == "wander":
					state = "idle"
					_wait = 1.0
				elif is_on_floor():
					velocity.y = 5.0
					_strafe = -_strafe
		else:
			_stuck_t = 0.0
	_last_pos = global_position

	var hv := Vector2(velocity.x, velocity.z)
	if face_target != Vector3.INF:
		var dir := face_target - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-delta * 10.0))
		model.state = "aim"
		var flat := Vector2(dir.x, dir.z).length()
		model.aim_pitch = atan2(dir.y - 0.2, flat)
	elif hv.length() > 0.3:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-velocity.x, -velocity.z), 1.0 - exp(-delta * 8.0))
		model.state = "walk"
	elif state == "talk" and is_instance_valid(talk_partner):
		var td := talk_partner.global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-td.x, -td.z), 1.0 - exp(-delta * 4.0))
		model.state = "idle"
	elif state != "duel":
		model.state = "cower" if (state == "flee" and role == "vendor") else "idle"
		if role == "vendor":
			model.rotation.y = lerp_angle(model.rotation.y, face_yaw, 1.0 - exp(-delta * 3.0))
	model.move_speed = hv.length()
	# olha para o jogador quando ele está perto
	var pl := Game.player as Node3D
	if state == "talk" and is_instance_valid(talk_partner):
		model.look_target = talk_partner.global_position + Vector3(0, 1.6, 0)
	elif pl and not hostile and (model.state == "idle" or model.state == "walk") and pl.global_position.distance_squared_to(global_position) < 64.0:
		model.look_target = pl.global_position + Vector3(0, 1.6, 0)
	else:
		model.look_target = Vector3.INF
	_extras(delta)


func _on_footstep(_foot: int) -> void:
	var p := Game.player
	if p == null or hidden or p.global_position.distance_squared_to(global_position) > 400.0:
		return
	Sfx.footstep(global_position, model.move_speed, false)


## Lampião dos vigias à noite e o comportamento do morador (NpcMind).
func _extras(delta: float) -> void:
	var p := Game.player
	if p == null:
		return
	if mind:
		mind.tick(delta)
	_lantern_t -= delta
	if _lantern_t <= 0.0:
		_lantern_t = 3.0
		model.set_lantern(role == "lawman" and Game.is_night() and state != "combat" and state != "dead")


func _life_tick(delta: float) -> void:
	var p: Node3D = Game.player
	if p and global_position.distance_to(p.global_position) > 260.0 and state == "route":
		# longe de tudo: chega direto (a agenda segue sem o jogador)
		if not route.is_empty():
			teleport_to(route[route.size() - 1])
			_route_i = route.size()
	if state == "route":
		_route_step(delta)
	else:
		global_position = global_position.lerp(_act_pos, 1.0 - exp(-delta * 6.0))
		model.rotation.y = lerp_angle(model.rotation.y, _act_yaw, 1.0 - exp(-delta * 5.0))
		model.state = "act"
		model.move_speed = 0.0
		velocity = Vector3.ZERO
	# olha para o jogador quando ele chega perto (sem largar o que está fazendo)
	var lookable: bool = state == "route" or model.activity in [HumanRig.Act.SIT, HumanRig.Act.BAR, HumanRig.Act.STAND, HumanRig.Act.TALK, HumanRig.Act.DRINK, HumanRig.Act.LAUGH, HumanRig.Act.WRITE]
	if p and lookable and p.global_position.distance_squared_to(global_position) < 20.0:
		model.look_target = p.global_position + Vector3(0, 1.6, 0)
	else:
		model.look_target = Vector3.INF
	_extras(delta)


func _can_see(p: Node3D, max_d: float) -> bool:
	var d := global_position.distance_to(p.global_position)
	if d > max_d:
		return false
	if _think > 0.0:
		return false
	_think = 0.4
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.6, 0), p.global_position + Vector3(0, 1.4, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _combat(_delta: float, p: Node3D) -> void:
	if _shoot_cd > 0.0:
		return
	_shoot_cd = (randf_range(1.3, 2.6) if weapon_kind == 1 else randf_range(2.0, 3.4)) * (1.0 + 0.22 * maxf(0.0, combat_count - 2))
	var muzzle := global_position + Vector3(0, 1.45, 0) + model.global_transform.basis * Vector3(0.2, 0, -0.6)
	var aim_at := p.global_position + Vector3(0, 1.2, 0)
	var q := PhysicsRayQueryParameters3D.create(muzzle, aim_at, 1)
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		_strafe_t = 0.0
		return
	var d := muzzle.distance_to(aim_at)
	var chance := accuracy * clampf(1.2 - d / 70.0, 0.15, 1.0)
	if p.velocity.length() > 6.0:
		chance *= 0.55
	if p.get("mounted"):
		chance *= 0.7
	if Engine.time_scale < 0.9:
		chance *= 0.6
	var hit := randf() < chance
	var speed := 285.0 if weapon_kind == 1 else 430.0
	# mira com antecipação: onde o alvo estará quando a bala chegar
	var pv: Vector3 = p.get("velocity")
	var end: Vector3 = aim_at + pv * (d / speed)
	if not hit:
		end += Vector3(randf_range(-1.6, 1.6), randf_range(-0.6, 1.3), randf_range(-1.6, 1.6))
	model.fire_recoil()
	var g := model.current_gun()
	if g:
		muzzle = model.muzzle_point(weapon_kind == 2)
		if g.rounds <= 0:
			g.set_rounds(g.capacity)
	var dir: Vector3 = (end - muzzle).normalized()
	Fx.muzzle(muzzle, dir)
	Fx.smoke(muzzle + dir * 0.6, 0.45, Color(0.9, 0.89, 0.86, 0.4))
	Sfx.play_3d("revolver" if weapon_kind == 1 else "rifle", muzzle, 0.0, 0.1, 500.0)
	Game.gunshot.emit(global_position, false)
	var ex: Array[RID] = [get_rid()]
	Ballistics.fire(muzzle, end, speed, damage * randf_range(0.8, 1.2), self, d, 1 | 2 | 16, ex)


## Duelo: o NPC saca e atira após o tempo de reação.
func duel_draw_and_fire(target: Node3D, hit: bool) -> void:
	model.state = "aim"
	model.set_holding(1)
	var dir := target.global_position - global_position
	model.rotation.y = atan2(-dir.x, -dir.z)
	var muzzle := global_position + Vector3(0, 1.45, 0) + dir.normalized() * 0.6
	var end := target.global_position + Vector3(0, 1.3, 0)
	if not hit:
		end += Vector3(0, 1.5, 0)
	model.fire_recoil()
	Fx.muzzle(muzzle, (end - muzzle).normalized())
	Fx.tracer(muzzle, end)
	Sfx.play_3d("revolver", muzzle, 2.0, 0.05, 500.0)
	if hit:
		target.call("take_damage", 200.0, global_position, end, self)
