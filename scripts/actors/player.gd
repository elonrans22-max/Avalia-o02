class_name Player
extends CharacterBody3D
## Pistoleiro controlado pelo jogador: terceira pessoa, câmera sobre o ombro,
## revólver e rifle de alavanca, montaria, e o modo "Foco" (câmera lenta onde
## você marca alvos e dispara em sequência).

## Sem tecla nenhuma o pistoleiro anda (passo firme); Shift corre e,
## segurando, abre em disparada; Ctrl anda devagar.
const STROLL := 1.1
const WALK := 1.85
const JOG := 4.6
const SPRINT := 7.2
const AIM_SPEED := 2.2
const JUMP := 7.0

var weapons := {
	"revolver": {"name": "Revólver Cavalaria", "clip": 6, "size": 6, "dmg": 42.0, "rate": 0.3, "range": 140.0, "spread": 0.012, "snd": "revolver", "reload": 0.38, "zoom": 52.0, "speed": 285.0, "zero": 25.0, "kick": 0.035},
	"rifle": {"name": "Rifle de Alavanca", "clip": 8, "size": 8, "dmg": 80.0, "rate": 0.85, "range": 320.0, "spread": 0.004, "snd": "rifle", "reload": 0.5, "zoom": 34.0, "speed": 430.0, "zero": 100.0, "kick": 0.05},
}
var current := "revolver"

var _run_t := 0.0
var health := 100.0
var max_health := 100.0
var stamina := 100.0
var focus := 100.0
var in_focus := false
var focus_marks: Array = []     # [node, offset_local]
var _focus_firing := false

var cam_rig: Node3D
var cam_pitch: Node3D
var spring: SpringArm3D
var camera: Camera3D
var model: HumanoidModel
var yaw := 0.0
var pitch := -0.15
var shoulder := 1.0
var aiming := false
var mounted := false
var horse: Node3D = null
var locked := false
var cinematic := false     # cinemática: só acompanha o cavalo e as animações
var dismounting := 0.0     # > 0 enquanto desce do cavalo (animação)
var _dis_horse: Node3D
var force_aim := false
var dead := false
var _fire_cd := 0.0
var _reload_t := 0.0
var _reloading := false
var _since_hit := 10.0
var _shake := 0.0
var _interact_target: Node = null
var _cam_dist := 3.4
var _fov := 70.0
var _land_vel := 0.0
var _recoil_back := 0.0
var _reload_anim := false


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4 | 16
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.4
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	add_child(cs)

	model = HumanoidModel.new()
	model.skin = Color(0.78, 0.58, 0.44)
	model.shirt = Color(0.68, 0.64, 0.56)
	model.pants = Color(0.28, 0.25, 0.22)
	model.coat = Color(0.34, 0.25, 0.17)
	model.coat_style = 1
	model.hat_color = Color(0.22, 0.16, 0.11)
	model.neckerchief = Color(0.45, 0.12, 0.08)
	model.beard = true
	model.hair = Color(0.2, 0.14, 0.09)
	model.idle_style = 4
	add_child(model)
	model.footstep.connect(_on_footstep)

	cam_rig = Node3D.new()
	cam_rig.top_level = true
	add_child(cam_rig)
	cam_pitch = Node3D.new()
	cam_rig.add_child(cam_pitch)
	spring = SpringArm3D.new()
	spring.spring_length = _cam_dist
	spring.collision_mask = 1
	spring.margin = 0.2
	var sph := SphereShape3D.new()
	sph.radius = 0.2
	spring.shape = sph
	cam_pitch.add_child(spring)
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.near = 0.08
	camera.far = 6000.0
	spring.add_child(camera)
	camera.current = true
	Game.camera = camera
	spring.add_excluded_object(get_rid())
	cam_rig.global_position = global_position + Vector3(0, 1.6, 0)


func teleport(p: Vector3) -> void:
	if mounted:
		dismount()
	global_position = p
	velocity = Vector3.ZERO
	cam_rig.global_position = p + Vector3(0, 1.6, 0)


func weapon() -> Dictionary:
	return weapons[current]


# ------------------------------------------------------------ entrada
func _unhandled_input(event: InputEvent) -> void:
	if cinematic:
		return
	if not Game.started or get_tree().paused or dead:
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var sens := Game.mouse_sensitivity * (0.6 if aiming else 1.0)
		yaw -= event.relative.x * sens
		pitch = clampf(pitch - event.relative.y * sens, -1.2, 0.9)
	if locked:
		if event.is_action_pressed("fire") and Game.missions:
			Game.missions.call("on_duel_fire")
		return
	if event.is_action_pressed("weapon_1") or event.is_action_pressed("weapon_prev"):
		switch_weapon("revolver")
	elif event.is_action_pressed("weapon_2") or event.is_action_pressed("weapon_next"):
		if Game.has_rifle:
			switch_weapon("rifle")
	elif event.is_action_pressed("reload"):
		start_reload()
	elif event.is_action_pressed("focus"):
		toggle_focus()
	elif event.is_action_pressed("whistle"):
		whistle()
	elif event.is_action_pressed("tonic"):
		use_tonic()
	elif event.is_action_pressed("camera_side"):
		shoulder = -shoulder
	elif event.is_action_pressed("interact"):
		do_interact()
	elif event.is_action_pressed("fire"):
		if in_focus:
			mark_target()
		else:
			try_fire()


func switch_weapon(w: String) -> void:
	if w == current:
		return
	current = w
	_reloading = false
	Sfx.play_2d("reload", -10.0, 1.3)
	if Game.hud:
		Game.hud.call("flash_weapon")


func start_reload() -> void:
	var wd := weapon()
	if _reloading or wd.clip >= wd.size or Game.ammo_reserve[current] <= 0:
		return
	_reloading = true
	_reload_t = wd.reload


# ------------------------------------------------------------ física
func _physics_process(delta: float) -> void:
	_fire_cd -= delta
	_since_hit += delta
	if not Game.started:
		_update_camera(delta)
		return
	if dead:
		_update_camera(delta)
		return
	if cinematic:
		if dismounting > 0.0:
			_dismount_tick(delta)
		elif mounted:
			_ride(delta)
		return

	aiming = (Input.is_action_pressed("aim") or force_aim or in_focus) and not get_tree().paused
	if _reloading:
		_reload_t -= delta
		if _reload_t <= 0.0:
			var wd := weapon()
			if Game.ammo_reserve[current] > 0 and wd.clip < wd.size:
				wd.clip += 1
				Game.ammo_reserve[current] -= 1
				var g := model.current_gun()
				if g:
					g.load_round()
				Sfx.play_2d("reload", -12.0, randf_range(0.95, 1.1))
				_reload_t = wd.reload
			if wd.clip >= wd.size or Game.ammo_reserve[current] <= 0:
				_reloading = false

	# regeneração
	if _since_hit > 5.0:
		health = minf(max_health, health + 5.0 * delta)
	if not in_focus:
		focus = minf(100.0, focus + 1.2 * delta)
	else:
		focus -= 14.0 * delta / maxf(Engine.time_scale, 0.05)
		if focus <= 0.0:
			focus = 0.0
			exit_focus()
	if in_focus and not aiming:
		exit_focus()

	if dismounting > 0.0:
		_dismount_tick(delta)
	elif mounted:
		_ride(delta)
	else:
		_walk(delta)
	_fidgets(delta)
	_gun_sync()
	# coice na mira: o cano sobe e volta em parte
	var back := minf(_recoil_back, delta * 0.9)
	pitch -= back
	_recoil_back -= back
	_update_camera(delta)
	_interact_t -= delta
	if _interact_t <= 0.0:
		_interact_t = 0.1
		_find_interact()


## Mantém a arma da mão em dia com o jogo: cão armado ao mirar, recarga
## animada e cartuchos visíveis no tambor.
func _gun_sync() -> void:
	var g := model.current_gun()
	if g == null:
		return
	var wd := weapon()
	g.auto_cock = aiming and current == "revolver"
	if _reloading and not _reload_anim:
		_reload_anim = true
		g.reload_begin()
	elif not _reloading and _reload_anim:
		_reload_anim = false
		g.reload_end()
	if not _reloading:
		if g.rounds != int(wd.clip):
			g.set_rounds(wd.clip)
		if aiming and not g.is_cocked() and _fire_cd <= 0.0:
			g.cock()


func _walk(delta: float) -> void:
	var input := Vector2.ZERO
	if not locked:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_basis := Basis(Vector3.UP, yaw)
	var dir := (cam_basis * Vector3(input.x, 0, input.y))
	dir.y = 0
	if dir.length() > 1.0:
		dir = dir.normalized()
	var running := Input.is_action_pressed("sprint") and not aiming and input.length() > 0.2
	_run_t = _run_t + delta if running else 0.0
	# depois de 1,2 s correndo (com fôlego) ele abre em disparada
	var sprinting := running and _run_t > 1.2 and stamina > 5.0
	var speed := WALK
	if Input.is_action_pressed("walk"):
		speed = STROLL
	if running:
		speed = JOG
	if sprinting:
		speed = SPRINT
		stamina -= 14.0 * delta
	else:
		stamina = minf(100.0, stamina + 18.0 * delta)
	if aiming:
		speed = AIM_SPEED
	var in_water: bool = Game.terrain != null and Game.terrain.in_water(global_position + Vector3(0, 0.5, 0))
	if in_water:
		speed *= 0.55
	var target := dir * speed
	# aceleração em m/s²: arranca e freia de forma natural, sem trancos
	var cur := Vector2(velocity.x, velocity.z)
	var tv := Vector2(target.x, target.z)
	var accel := 3.0 * speed
	if is_on_floor():
		accel = 10.0 if tv.length() >= cur.length() else 13.0
		if sprinting:
			accel = 8.0
	cur = cur.move_toward(tv, accel * delta)
	velocity.x = cur.x
	velocity.z = cur.y
	if not is_on_floor():
		velocity.y -= ProjectSettings.get_setting("physics/3d/default_gravity", 20.0) * delta
		_land_vel = velocity.y
	else:
		if _land_vel < -14.0:
			take_damage(absf(_land_vel) * 2.2 - 25.0, global_position, global_position, null)
		_land_vel = 0.0
		if Input.is_action_just_pressed("jump") and not locked and not aiming:
			velocity.y = JUMP
	move_and_slide()

	# orientação do modelo
	var hv := Vector2(velocity.x, velocity.z)
	if aiming:
		model.rotation.y = lerp_angle(model.rotation.y, yaw, 1.0 - exp(-delta * 18.0))
	elif hv.length() > 0.3:
		var ang := atan2(-velocity.x, -velocity.z)
		model.rotation.y = lerp_angle(model.rotation.y, ang, 1.0 - exp(-delta * 10.0))
	model.state = "aim" if aiming else "walk"
	model.move_speed = hv.length()
	model.aim_pitch = pitch + 0.08
	var out := aiming or _fire_cd > -1.5 or _reloading
	model.set_holding((1 if current == "revolver" else 2) if out else 0)
	model.rotation.x = 0
	model.position.y = 0.0
	model.show_rifle = Game.has_rifle
	model.airborne = not is_on_floor() and absf(velocity.y) > 1.5
	model.reloading = _reloading


func _ride(_delta: float) -> void:
	if horse == null or not is_instance_valid(horse):
		mounted = false
		return
	var sp: Transform3D = horse.call("saddle_transform")
	global_transform = Transform3D(Basis(), sp.origin - Vector3(0, 0.88, 0))
	velocity = horse.velocity
	model.rotation.y = horse.rotation.y if not aiming else lerp_angle(model.rotation.y, yaw, 0.3)
	model.rotation.x = horse.get("model").body.rotation.x * 0.5 if horse.get("model") else 0.0
	model.state = "ride"
	model.move_speed = 0.0
	model.lean = clampf(horse.velocity.length() / 16.0, 0.0, 1.0)
	model.aim_pitch = pitch + 0.08
	model.airborne = false
	model.reloading = false
	model.set_holding((1 if current == "revolver" else 2) if aiming or _reloading else 0)


func _update_camera(delta: float) -> void:
	var target := global_position + Vector3(0, 1.62, 0)
	var dist := 3.4
	var off_x := 0.55 * shoulder
	var fov := 70.0
	if mounted:
		target = global_position + Vector3(0, 2.4, 0)
		dist = 5.2
		off_x = 0.0
		fov = 72.0 + clampf(velocity.length() - 8.0, 0.0, 10.0) * 0.8
	if aiming:
		dist = 2.0 if not mounted else 2.6
		off_x = 0.85 * shoulder
		target.y += 0.08
		fov = weapon().zoom
		if in_focus:
			fov -= 4.0
	if not Game.started:
		return
	var follow := 1.0 - exp(-delta * 18.0)
	cam_rig.global_position = cam_rig.global_position.lerp(target, follow)
	cam_rig.rotation = Vector3(0, yaw, 0)
	cam_pitch.rotation.x = pitch
	_cam_dist = lerpf(_cam_dist, dist, 1.0 - exp(-delta * 10.0))
	spring.spring_length = _cam_dist
	spring.position = Vector3(lerpf(spring.position.x, off_x, 1.0 - exp(-delta * 10.0)), 0, 0)
	_fov = lerpf(_fov, fov, 1.0 - exp(-delta * 9.0))
	camera.fov = _fov
	_shake = move_toward(_shake, 0.0, delta * 3.0)
	camera.h_offset = randf_range(-1, 1) * _shake * 0.05
	camera.v_offset = randf_range(-1, 1) * _shake * 0.05


func add_shake(v: float) -> void:
	_shake = minf(1.5, _shake + v)


# ------------------------------------------------------------ tiro
func _aim_ray() -> Dictionary:
	var vp := get_viewport()
	var center := vp.get_visible_rect().size * 0.5
	var from := camera.project_ray_origin(center)
	var dir := camera.project_ray_normal(center)
	var wd := weapon()
	var spread: float = wd.spread * (1.0 if aiming else 4.0) * (1.0 + clampf(velocity.length() / 6.0, 0.0, 1.5))
	if in_focus or _focus_firing:
		spread = 0.0
	dir = (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spread).normalized()
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from + dir * 0.5, from + dir * wd.range, 1 | 4 | 8 | 16)
	q.exclude = [get_rid()]
	if mounted and horse:
		q.exclude.append(horse.get_rid())
	return space.intersect_ray(q).merged({"from": from, "dir": dir})


func muzzle_position() -> Vector3:
	var hand: Node3D = model.revolver_hand if current == "revolver" else model.rifle_hand
	if hand and hand.is_visible_in_tree():
		return model.muzzle_point(current == "rifle")
	return global_position + Vector3(0, 1.4, 0)


func try_fire() -> void:
	if dismounting > 0.0:
		return
	if _fire_cd > 0.0 or mounted and not aiming and false:
		return
	var wd := weapon()
	if wd.clip <= 0:
		Sfx.play_2d("empty", -6.0)
		start_reload()
		_fire_cd = 0.25
		return
	_reloading = false
	wd.clip -= 1
	_fire_cd = wd.rate
	if not aiming:
		# atira na direção da câmera mesmo sem mirar (menos preciso)
		model.rotation.y = yaw
	_fire_projectile()


## Tiro comum: a bala é simulada (velocidade, queda, arrasto) por Ballistics.
func _fire_projectile() -> void:
	var wd := weapon()
	var hit := _aim_ray()
	model.fire_recoil()
	var muzzle := muzzle_position()
	var target: Vector3 = hit.get("position", hit["from"] + hit["dir"] * float(wd.range))
	var dir := (target - muzzle).normalized()
	Fx.muzzle(muzzle, dir)
	# pólvora negra: nuvem de fumaça que fica no ar
	Fx.smoke(muzzle + dir * 0.6, 0.5 if current == "revolver" else 0.7, Color(0.9, 0.89, 0.86, 0.42))
	Sfx.play_3d(wd.snd, muzzle, 2.0, 0.06, 600.0)
	Game.gunshot.emit(global_position, true)
	add_shake(0.35 if current == "revolver" else 0.6)
	var k: float = wd.kick * (0.5 if aiming else 1.0)
	pitch += k
	_recoil_back += k * 0.75
	var ex: Array[RID] = [get_rid()]
	if mounted and horse:
		ex.append(horse.get_rid())
	Ballistics.fire(muzzle, target, wd.speed, wd.dmg, self, wd.zero, 1 | 4 | 8 | 16, ex)


func on_bullet_hit(_target: Node, head: bool) -> void:
	if Game.hud:
		Game.hud.call("hit_marker", head)


func _shoot_at(hit: Dictionary, dmg: float) -> void:
	var wd := weapon()
	model.fire_recoil()
	var muzzle := muzzle_position()
	var end: Vector3 = hit.get("position", hit["from"] + hit["dir"] * float(wd.range))
	Fx.muzzle(muzzle, (end - muzzle).normalized())
	Fx.tracer(muzzle, end)
	Sfx.play_3d(wd.snd, muzzle, 2.0, 0.06, 600.0)
	Game.gunshot.emit(global_position, true)
	add_shake(0.35 if current == "revolver" else 0.6)
	if hit.has("collider"):
		var col: Object = hit["collider"]
		var target := _damage_target(col)
		if target:
			var mult := 1.0
			if target.has_method("is_headshot") and target.call("is_headshot", hit["position"]):
				mult = 3.0
			target.call("take_damage", dmg * mult, global_position, hit["position"], self)
			Fx.impact(hit["position"], hit["normal"], true)
			if Game.hud:
				Game.hud.call("hit_marker", mult > 1.0)
		else:
			Fx.impact(hit["position"], hit["normal"], false)


func _damage_target(col: Object) -> Node:
	var n := col as Node
	while n:
		if n.has_method("take_damage"):
			return n
		n = n.get_parent()
	return null


# ------------------------------------------------------------ Foco
func toggle_focus() -> void:
	if in_focus:
		exit_focus()
	elif aiming and focus > 15.0:
		in_focus = true
		focus_marks.clear()
		Game.set_slowmo("focus", 0.28)
		Sfx.play_2d("bell", -18.0, 0.5)


func mark_target() -> void:
	var wd := weapon()
	if focus_marks.size() >= wd.clip:
		Sfx.play_2d("empty", -10.0)
		return
	var hit := _aim_ray()
	if hit.has("collider"):
		var t := _damage_target(hit["collider"])
		if t and t is Node3D:
			var local: Vector3 = (t as Node3D).global_transform.affine_inverse() * hit["position"]
			focus_marks.append([t, local])
			Sfx.play_2d("empty", -4.0, 1.6)
			return
	Sfx.play_2d("empty", -12.0, 0.8)


func exit_focus() -> void:
	if not in_focus:
		return
	in_focus = false
	if focus_marks.is_empty():
		Game.set_slowmo("focus", 1.0)
		return
	_fire_marks()


func _fire_marks() -> void:
	_focus_firing = true
	var marks := focus_marks.duplicate()
	focus_marks.clear()
	for m in marks:
		var t: Node3D = m[0]
		if not is_instance_valid(t) or weapon().clip <= 0:
			continue
		var p: Vector3 = t.global_transform * m[1]
		var muzzle := muzzle_position()
		var dir := (p - muzzle).normalized()
		model.rotation.y = atan2(-dir.x, -dir.z)
		weapon().clip -= 1
		var hit := {"from": muzzle, "dir": dir, "position": p, "normal": -dir, "collider": t}
		_shoot_at(hit, weapon().dmg * 1.6)
		await get_tree().create_timer(0.09, true, false, true).timeout
	_focus_firing = false
	Game.set_slowmo("focus", 1.0)


# ------------------------------------------------------------ dano e vida
func take_damage(amount: float, _from: Vector3, hit_pos: Vector3, _attacker: Node) -> void:
	if dead or amount <= 0.0:
		return
	health -= amount
	_since_hit = 0.0
	add_shake(0.5)
	model.play_hit((global_position - _from).normalized())
	Sfx.play_3d("hurt", global_position, -4.0, 0.15)
	Fx.impact(hit_pos, Vector3.UP, true)
	if Game.hud:
		Game.hud.call("damage_flash", clampf(amount / 30.0, 0.3, 1.0))
	if health <= 0.0:
		die()


func is_headshot(p: Vector3) -> bool:
	return p.y - global_position.y > 1.5


func die() -> void:
	dead = true
	health = 0.0
	if in_focus:
		in_focus = false
		Game.set_slowmo("focus", 1.0)
	if mounted:
		dismount()
	model.play_death(-model.global_transform.basis.z)
	Game.set_slowmo("death", 0.4)
	if Game.hud:
		Game.hud.call("show_death")
	await get_tree().create_timer(3.5, true, false, true).timeout
	Game.set_slowmo("death", 1.0)
	respawn()


func respawn() -> void:
	var lost := int(Game.money * 0.1)
	Game.add_money(-lost)
	Game.clear_wanted()
	dead = false
	health = max_health
	stamina = 100.0
	model.queue_free()
	_rebuild_model()
	var p: Vector3 = Game.world.call("respawn_point")
	teleport(p)
	if Game.hud:
		Game.hud.call("hide_death")
	Game.notify.emit("Você acordou no consultório do Dr. Amaral. (-$%d)" % lost)
	if Game.missions:
		Game.missions.call("on_player_respawn")


## Passo no compasso da animação (o pé toca o chão e o som sai junto).
func _on_footstep(_foot: int) -> void:
	if mounted or not is_on_floor():
		return
	Sfx.footstep(global_position, Vector2(velocity.x, velocity.z).length(), true)


# ------------------------------------------------------------ gestos parado
## Parado, ele não fica estátua: de tempos em tempos olha o revólver, espanta
## as moscas, ajeita o cinturão, enxuga a testa, bate a poeira, coça a cabeça,
## olha para trás... (sorteio próprio; não mexe no mundo).
const FIDGETS := {
	GestureRig.Shot.CHECK_GUN: 3.0, GestureRig.Shot.SWAT_FLY: 3.0, GestureRig.Shot.HITCH_BELT: 2.0,
	GestureRig.Shot.WIPE_BROW: 2.0, GestureRig.Shot.DUST_COAT: 2.0, GestureRig.Shot.SCRATCH: 1.0,
	GestureRig.Shot.LOOK_BEHIND: 1.2, GestureRig.Shot.TIP_HAT: 1.0, GestureRig.Shot.STRETCH: 0.6,
	GestureRig.Shot.YAWN: 0.5, GestureRig.Shot.COUGH: 0.3,
}
var _still_t := 0.0
var _fidget_next := 2.5
var _fidget_hist: Array[int] = []
var _fidget_rng := RandomNumberGenerator.new()
var _fidget_kind := -1
var _fidget_end := 0.0
var _clock := 0.0
var _flies: Node3D
var _flies_t := 0.0
var _flies_buzz: AudioStreamPlayer3D
var _swat_at := -1.0


func _fidgets(delta: float) -> void:
	_clock += delta
	_update_flies(delta)
	var moving := Vector2(velocity.x, velocity.z).length() > 0.4
	var busy := aiming or _reloading or _fire_cd > -1.5 or mounted or dismounting > 0.0 or not is_on_floor()
	var mine := _fidget_kind >= 0 and _clock < _fidget_end
	# sacou a arma, montou, pulou: larga o gesto na hora
	if mine and (busy or (moving and _fidget_kind in [GestureRig.Shot.CHECK_GUN, GestureRig.Shot.STRETCH])):
		model.cancel_shot()
		_fidget_end = 0.0
		_swat_at = -1.0
	if _swat_at >= 0.0 and _clock >= _swat_at:
		_swat_at = -1.0
		if not busy:
			_start_fidget(GestureRig.Shot.SWAT_FLY)
	if moving or busy or locked:
		_still_t = 0.0
		return
	_still_t += delta
	if model.shot_playing() or _swat_at >= 0.0:
		return
	_fidget_next -= delta
	if _fidget_next > 0.0 or _still_t < 1.5:
		return
	var pick := _pick_fidget()
	if pick == GestureRig.Shot.SWAT_FLY:
		# as moscas chegam primeiro, zumbindo; o tapa vem depois
		_spawn_flies(4.6)
		_swat_at = _clock + 1.3
		_fidget_next = 1.3 + _fidget_rng.randf_range(3.5, 6.0)
	else:
		_start_fidget(pick)
		_fidget_next = float(GestureRig.SHOT_LEN[pick]) + _fidget_rng.randf_range(1.5, 4.5)
	_fidget_hist.append(pick)
	if _fidget_hist.size() > 3:
		_fidget_hist.pop_front()


func _pick_fidget() -> int:
	var hour := Game.time_of_day
	var tot := 0.0
	var opts: Array = []
	for k: int in FIDGETS:
		if _fidget_hist.has(k):
			continue
		var wgt: float = FIDGETS[k]
		if k == GestureRig.Shot.WIPE_BROW and (hour < 10.0 or hour > 17.0):
			wgt *= 0.25
		if k == GestureRig.Shot.YAWN and (hour > 21.0 or hour < 6.0):
			wgt *= 4.0
		if k == GestureRig.Shot.STRETCH and _still_t < 12.0:
			wgt *= 0.2
		opts.append([k, wgt])
		tot += wgt
	var x := _fidget_rng.randf() * tot
	for o: Array in opts:
		x -= float(o[1])
		if x <= 0.0:
			return int(o[0])
	return GestureRig.Shot.SCRATCH


func _start_fidget(kind: int) -> void:
	var L := model.play_shot(kind)
	_fidget_kind = kind
	_fidget_end = _clock + L
	if kind == GestureRig.Shot.CHECK_GUN:
		# o tambor com as balas de verdade e os estalos da catraca ao rodar
		get_tree().create_timer(0.75).timeout.connect(func() -> void:
			if model.gun_revolver and _clock < _fidget_end:
				model.gun_revolver.set_rounds(int(weapons["revolver"].clip)))
		for i in 6:
			get_tree().create_timer(2.85 + i * 0.09).timeout.connect(func() -> void:
				if _clock < _fidget_end:
					Sfx.play_3d("empty", global_position + Vector3(0, 1.2, 0), -22.0, 0.15, 20.0, 1.9))
	elif kind == GestureRig.Shot.DUST_COAT:
		get_tree().create_timer(0.5).timeout.connect(func() -> void:
			if _clock < _fidget_end:
				Fx.smoke(model.global_transform * Vector3(-0.12, 1.1, -0.3), 0.25, Color(0.72, 0.6, 0.46, 0.5)))


## Moscas: pontinhos pretos zumbindo em volta da cabeça; espalham com o tapa e
## somem depois.
func _spawn_flies(life: float) -> void:
	if _flies == null:
		_flies = Node3D.new()
		_flies.top_level = true
		add_child(_flies)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.03, 0.03, 0.03)
		mat.roughness = 0.4
		var mesh := MF.sphere_mesh(0.006, 6)
		for i in 4:
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = mat
			mi.scale = Vector3(1.0, 0.8, 1.4)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_flies.add_child(mi)
	_flies.visible = true
	_flies_t = life
	if _flies_buzz == null or not is_instance_valid(_flies_buzz):
		_flies_buzz = Sfx.loop_at(self, "flies_loop", Vector3(0, 1.7, 0), -10.0, 2.0, 15.0)


func _update_flies(delta: float) -> void:
	if _flies == null or not _flies.visible:
		return
	_flies_t -= delta
	if _flies_t <= 0.0:
		_flies.visible = false
		if _flies_buzz and is_instance_valid(_flies_buzz):
			_flies_buzz.queue_free()
		_flies_buzz = null
		return
	var hp := model.bone_world("head") + Vector3(0, 0.05, 0)
	# raio: perto antes do tapa, longe logo depois, e vão embora no fim
	var swat := _fidget_kind == GestureRig.Shot.SWAT_FLY and _clock < _fidget_end
	var rad := 0.22
	if swat:
		rad = 0.22 + 0.5 * smoothstep(_fidget_end - 2.3, _fidget_end - 1.9, _clock) * (1.0 - 0.6 * smoothstep(_fidget_end - 1.6, _fidget_end - 0.8, _clock))
	rad += 2.5 * (1.0 - smoothstep(0.0, 1.2, _flies_t))
	var i := 0
	for f: Node3D in _flies.get_children():
		var a := _clock * (5.0 + i * 1.7) + i * 1.9
		var b := _clock * (3.1 + i * 0.8) + i * 0.7
		var off := Vector3(cos(a) * (0.7 + 0.3 * sin(b * 1.3)), 0.4 * sin(b) + 0.15 * sin(a * 2.7), sin(a) * (0.7 + 0.3 * cos(b))) * rad
		off += Vector3(sin(_clock * 37.0 + i), sin(_clock * 41.0 + i * 2.0), cos(_clock * 33.0 + i)) * 0.012
		f.global_position = hp + off
		i += 1
	if _flies_buzz and is_instance_valid(_flies_buzz):
		_flies_buzz.position = to_local(hp)


func _rebuild_model() -> void:
	var old := model
	model = HumanoidModel.new()
	model.skin = old.skin
	model.shirt = old.shirt
	model.pants = old.pants
	model.coat = old.coat
	model.coat_style = old.coat_style
	model.hat_color = old.hat_color
	model.neckerchief = old.neckerchief
	model.beard = old.beard
	model.hair = old.hair
	model.idle_style = 4
	add_child(model)
	model.footstep.connect(_on_footstep)


func use_tonic() -> void:
	if Game.tonics <= 0:
		Game.notify.emit("Sem tônicos. Compre no Armazém Geral.")
		return
	if health >= max_health and focus >= 100.0:
		return
	Game.tonics -= 1
	health = minf(max_health, health + 60.0)
	focus = minf(100.0, focus + 30.0)
	Game.notify.emit("Tônico do Dr. Amaral: +60 vida, +30 foco")


# ------------------------------------------------------------ cavalo e interação
func whistle() -> void:
	Sfx.play_3d("whistle", global_position, -2.0, 0.05)
	if Game.horse and not mounted:
		Game.horse.call("call_to", self)


func mount(h: Node3D) -> void:
	if mounted:
		return
	horse = h
	mounted = true
	collision_layer = 0
	collision_mask = 0
	h.call("set_rider", self)
	Sfx.play_3d("neigh", h.global_position, -8.0, 0.1)


## Desce do cavalo. Com animated (cavalo parado ou quase), a descida é
## animada pelo lado esquerdo; senão o personagem pula para o lado.
func dismount(animated := false) -> void:
	if not mounted:
		return
	if animated and horse and is_instance_valid(horse) and (horse as CharacterBody3D).velocity.length() < 1.5:
		mounted = false
		_dis_horse = horse
		horse = null
		_dis_horse.call("set_rider", null)
		dismounting = HumanRig.DISMOUNT_LEN
		aiming = false
		model.set_holding(0)
		model.play_dismount()
		return
	mounted = false
	collision_layer = 2
	collision_mask = 1 | 4 | 16
	var h := horse
	horse = null
	if h and is_instance_valid(h):
		h.call("set_rider", null)
		var side := h.global_transform.basis.x * -1.3
		var p := h.global_position + side
		if Game.terrain:
			p.y = Game.terrain.get_height(p.x, p.z) + 0.1
		global_position = p
	model.rotation.x = 0.0
	velocity = Vector3.ZERO


func _dismount_tick(delta: float) -> void:
	dismounting -= delta
	var h := _dis_horse
	if h == null or not is_instance_valid(h):
		dismounting = 0.0
	if dismounting > 0.0:
		# continua preso à sela enquanto a animação desce
		var sp: Transform3D = h.call("saddle_transform")
		global_transform = Transform3D(Basis(), sp.origin - Vector3(0, 0.88, 0))
		velocity = Vector3.ZERO
		model.rotation.y = h.rotation.y
		model.rotation.x = lerpf(model.rotation.x, 0.0, minf(1.0, delta * 4.0))
		return
	# fim: o personagem fica de pé onde a animação terminou
	var end := global_position
	if h and is_instance_valid(h):
		end = model.global_transform * (HumanRig.DISMOUNT_END + Vector3(0, HumanRig.ride_ground(), 0))
	if Game.terrain:
		end.y = Game.terrain.get_height(end.x, end.z) + 0.02
	global_position = end
	model.rotation.x = 0.0
	model.state = "idle"
	collision_layer = 2
	collision_mask = 1 | 4 | 16
	_dis_horse = null
	velocity = Vector3.ZERO


var _interact_t := 0.0


func _find_interact() -> void:
	var best: Node = null
	var best_d := 3.2
	if mounted:
		best_d = 0.0
	for n in get_tree().get_nodes_in_group("interactable"):
		if not n is Node3D or not n.has_method("get_interact_text"):
			continue
		var d := (n as Node3D).global_position.distance_to(global_position)
		if d >= best_d:
			continue
		var t: String = n.call("get_interact_text", self)
		if t == "":
			continue
		if d < best_d:
			best_d = d
			best = n
	_interact_target = best
	if Game.hud:
		var txt := ""
		if mounted:
			txt = "[E] Desmontar"
		elif best:
			txt = "[E] " + best.call("get_interact_text", self)
		Game.hud.call("set_prompt", txt)


func do_interact() -> void:
	if dismounting > 0.0:
		return
	if mounted:
		dismount(true)
		return
	if _interact_target and is_instance_valid(_interact_target):
		_interact_target.call("interact", self)
