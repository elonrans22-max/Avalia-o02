class_name Train
extends Node3D
## Trem a vapor que cruza o vale periodicamente pela ferrovia (com fumaça,
## apito, farol à noite e colisão perigosa). Ele para na estação de Pedra
## Seca: apita de longe, o agente toca a sineta da plataforma, o sino da
## locomotiva badala enquanto ela freia, os freios guincham nos últimos metros
## e o vapor escapa quando para. Depois de meio minuto o condutor chama os
## passageiros, o trem apita e sai acelerando, soltando mais fumaça.

const CRUISE := 15.0
const BRAKE := 0.6          # m/s² de desaceleração na chegada
const ACCEL := 0.45         # m/s² na saída
const DWELL := 32.0
## posição da locomotiva parada: os dois carros de passageiros na plataforma
const STOP_X := -51.5

var terrain: Terrain
var x := -900.0
var speed := 15.0
var running := false
var wait := 20.0
var smoke: GPUParticles3D
var cars: Array[Node3D] = []
var loop_snd: AudioStreamPlayer3D
var chuff_snd: AudioStreamPlayer3D    # baforadas uma a uma (arrancada)
var rail_snd: AudioStreamPlayer3D     # rodas nas juntas dos trilhos
var _chuff_ph := 0.0
var _chuff_n := 0
var _throttle := 0.6
var headlight: SpotLight3D
var _whistled := false
var wheels: Array[Node3D] = []
var station_bell := Vector3(-61.0, 0.0, -174.0)
## fases: 0 chegando, 1 parado, 2 saindo
var phase := 0
var _dwell := 0.0
var _flags := {}
var _bell_cd := 0.0
var _sbell_cd := 0.0
var _hiss_cd := 0.0
var _loop_name := ""
var _pm_smoke: ParticleProcessMaterial


func build(t: Terrain) -> void:
	terrain = t
	var black := MF.metal_mat(Color(0.08, 0.08, 0.08))
	var red := MF.mat(Color(0.5, 0.1, 0.06), 0.5, 0.2)
	var brass := MF.metal_mat(Color(0.75, 0.6, 0.3))
	var wood := MF.wood_mat(Color(0.45, 0.25, 0.14), Color(0.52, 0.3, 0.18))
	var green := MF.wood_mat(Color(0.2, 0.3, 0.22), Color(0.25, 0.36, 0.27), 0, 0.0, Color.BLACK, 0.12)
	# locomotiva
	var loco := Node3D.new()
	add_child(loco)
	cars.append(loco)
	MF.add_cyl(loco, 0.9, 0.9, 5.0, Vector3(1.0, 2.3, 0), black, Vector3(0, 0, PI / 2), 18)
	MF.add_cyl(loco, 0.95, 0.95, 0.15, Vector3(-1.4, 2.3, 0), brass, Vector3(0, 0, PI / 2), 18)
	MF.add_cyl(loco, 0.95, 0.95, 0.15, Vector3(1.2, 2.3, 0), brass, Vector3(0, 0, PI / 2), 18)
	MF.add_cyl(loco, 0.55, 0.3, 1.4, Vector3(2.7, 3.6, 0), black, Vector3.ZERO, 12)   # chaminé em funil
	MF.add_cyl(loco, 0.3, 0.3, 0.6, Vector3(1.0, 3.4, 0), brass, Vector3.ZERO, 12)   # domo
	MF.add_box(loco, Vector3(2.4, 2.6, 2.4), Vector3(-2.4, 2.6, 0), red)               # cabine
	MF.add_box(loco, Vector3(2.8, 0.15, 2.8), Vector3(-2.4, 4.0, 0), black)
	MF.add_box(loco, Vector3(7.0, 0.4, 2.2), Vector3(0.0, 1.1, 0), black)
	MF.add_cyl(loco, 0.0, 1.0, 1.0, Vector3(4.0, 0.8, 0), MF.mat(Color(0.5, 0.1, 0.06)), Vector3(0, 0, -PI / 2), 4) # limpa-trilhos
	MF.add_box(loco, Vector3(0.4, 0.5, 0.5), Vector3(3.6, 3.0, 0), brass)               # farol
	for i in 3:
		var w := MF.add_cyl(loco, 0.75, 0.75, 0.15, Vector3(-1.2 + i * 1.6, 0.75, 1.05), red, Vector3(PI / 2, 0, 0), 16)
		wheels.append(w)
		var w2 := MF.add_cyl(loco, 0.75, 0.75, 0.15, Vector3(-1.2 + i * 1.6, 0.75, -1.05), red, Vector3(PI / 2, 0, 0), 16)
		wheels.append(w2)
	MF.add_box(loco, Vector3(3.4, 0.12, 0.12), Vector3(0.4, 0.8, 1.15), MF.metal_mat())
	headlight = SpotLight3D.new()
	headlight.position = Vector3(3.9, 3.0, 0)
	headlight.rotation.y = -PI / 2
	headlight.spot_range = 70.0
	headlight.spot_angle = 22.0
	headlight.light_color = Color(1.0, 0.85, 0.6)
	headlight.set_meta("base_energy", 6.0)
	headlight.add_to_group("night_lights")
	loco.add_child(headlight)
	# tênder e vagões
	var tender := Node3D.new()
	add_child(tender)
	cars.append(tender)
	MF.add_box(tender, Vector3(4.0, 1.8, 2.4), Vector3(0, 1.9, 0), black)
	MF.add_box(tender, Vector3(3.6, 0.5, 2.0), Vector3(0, 2.9, 0), MF.mat(Color(0.05, 0.05, 0.05), 1.0))
	for k in 3:
		var car := Node3D.new()
		add_child(car)
		cars.append(car)
		var body_mat := green if k < 2 else wood
		MF.add_box(car, Vector3(9.0, 2.6, 2.6), Vector3(0, 2.6, 0), body_mat)
		MF.add_box(car, Vector3(9.6, 0.25, 3.0), Vector3(0, 4.0, 0), black)
		MF.add_box(car, Vector3(9.0, 0.4, 2.2), Vector3(0, 1.1, 0), black)
		if k < 2:
			for i in 6:
				for s in [-1.31, 1.31]:
					MF.add_box(car, Vector3(0.8, 0.7, 0.04), Vector3(-3.5 + i * 1.4, 2.9, s), MF.get_window_mat())
		for wx in [-3.2, -2.2, 2.2, 3.2]:
			MF.add_cyl(car, 0.45, 0.45, 2.3, Vector3(wx, 0.55, 0), black, Vector3(PI / 2, 0, 0), 12)
	# fumaça
	smoke = GPUParticles3D.new()
	smoke.amount = 120
	smoke.lifetime = 5.0
	smoke.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 6.0
	pm.gravity = Vector3(0.6, 0.6, 0)
	pm.scale_min = 1.0
	pm.scale_max = 2.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.5))
	sc.add_point(Vector2(1, 3.5))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var grad := Gradient.new()
	grad.set_color(0, Color(0.25, 0.24, 0.23, 0.8))
	grad.set_color(1, Color(0.6, 0.58, 0.55, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	smoke.process_material = pm
	_pm_smoke = pm
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	var rt := GradientTexture2D.new()
	var g2 := Gradient.new()
	g2.set_color(0, Color(1, 1, 1, 1))
	g2.set_color(1, Color(1, 1, 1, 0))
	rt.gradient = g2
	rt.fill = GradientTexture2D.FILL_RADIAL
	rt.fill_from = Vector2(0.5, 0.5)
	rt.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = rt
	q.material = m
	smoke.draw_pass_1 = q
	smoke.visibility_aabb = AABB(Vector3(-60, -5, -30), Vector3(120, 60, 60))
	loco.add_child(smoke)
	smoke.position = Vector3(2.7, 4.3, 0)
	# som
	loop_snd = AudioStreamPlayer3D.new()
	loop_snd.unit_size = 25.0
	loop_snd.max_distance = 500.0
	loop_snd.attenuation_filter_cutoff_hz = 6000.0
	loco.add_child(loop_snd)
	chuff_snd = AudioStreamPlayer3D.new()
	chuff_snd.unit_size = 22.0
	chuff_snd.max_distance = 600.0
	chuff_snd.max_polyphony = 5
	chuff_snd.attenuation_filter_cutoff_hz = 6000.0
	loco.add_child(chuff_snd)
	chuff_snd.position = Vector3(2.7, 4.3, 0)
	rail_snd = AudioStreamPlayer3D.new()
	rail_snd.unit_size = 16.0
	rail_snd.max_distance = 400.0
	rail_snd.attenuation_filter_cutoff_hz = 5000.0
	cars[2].add_child(rail_snd)
	rail_snd.position = Vector3(0, 0.5, 0)
	# área perigosa
	var area := Area3D.new()
	area.collision_mask = 2 | 16
	var acs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8.0, 4.0, 3.0)
	acs.shape = box
	acs.position = Vector3(0.5, 2.0, 0)
	area.add_child(acs)
	loco.add_child(area)
	area.body_entered.connect(_on_hit)
	visible = false


func _on_hit(b: Node) -> void:
	if not running:
		return
	if b.is_in_group("player"):
		b.call("take_damage", 400.0, b.global_position, b.global_position, null)
	elif b.has_method("take_damage"):
		b.call("take_damage", 400.0, b.global_position, b.global_position, null)


func _process(delta: float) -> void:
	if not running:
		wait -= delta
		if wait <= 0.0:
			running = true
			x = -900.0
			speed = CRUISE
			phase = 0
			_flags.clear()
			visible = true
			_whistled = false
			smoke.emitting = true
			_set_loop("train_loop")
		return
	_schedule(delta)
	x += speed * delta
	var offs := 0.0
	var lens := [8.5, 5.0, 10.0, 10.0, 10.0]
	for i in cars.size():
		var cx := x - offs
		var y := terrain.rail_height(clampf(cx, -799.0, 799.0)) - 0.45
		cars[i].global_position = Vector3(cx, y, Terrain.RAIL_Z)
		var y2 := terrain.rail_height(clampf(cx + 2.0, -799.0, 799.0))
		cars[i].rotation.z = atan2(y2 - y - 0.45, 2.0)
		offs += lens[i]
	for w in wheels:
		w.rotation.y += speed * delta / 0.75
	_train_audio(delta)
	var p: Node3D = Game.player
	if p and not _whistled and phase != 0 and absf(p.global_position.x - x) < 220.0 and absf(p.global_position.z - Terrain.RAIL_Z) < 200.0:
		_whistled = true
		_whistle()
	if x > 960.0:
		running = false
		visible = false
		smoke.emitting = false
		loop_snd.stop()
		rail_snd.stop()
		_loop_name = ""
		wait = randf_range(90.0, 160.0)


## Som da locomotiva conforme a velocidade e o regulador:
## - arrancando, cada baforada toca sozinha, no ritmo das rodas (quatro por
##   volta da roda motriz): "tchff ... tchff ... tchff";
## - rápido, as baforadas se juntam no laço de cruzeiro;
## - freando, o maquinista fecha o vapor: some a baforada, fica o rolar;
## - os vagões batem nas juntas dos trilhos ("ta-tac") mais rápido quanto
##   maior a velocidade.
func _train_audio(delta: float) -> void:
	var want := 0.0
	if phase == 2:
		want = lerpf(1.0, 0.55, clampf(speed / CRUISE, 0.0, 1.0))
	elif phase == 0 and speed >= CRUISE - 0.5:
		want = 0.55
	_throttle = move_toward(_throttle, want, delta * 0.8)
	if _loop_name == "train_loop":
		var run := clampf((speed - 6.5) / 4.5, 0.0, 1.0) * _throttle / 0.55
		loop_snd.pitch_scale = clampf(speed / 12.0, 0.6, 1.3)
		loop_snd.volume_db = linear_to_db(maxf(clampf(run, 0.0, 1.0) * 0.9, 0.001))
	# baforadas avulsas abaixo de ~10 m/s
	var single := 1.0 - clampf((speed - 6.5) / 4.0, 0.0, 1.0)
	_chuff_ph += speed * delta / (TAU * 0.75) * 4.0
	if _chuff_ph >= 1.0:
		_chuff_ph = fmod(_chuff_ph, 1.0)
		_chuff_n += 1
		if single > 0.02 and _throttle > 0.05 and Sfx._var.has("train_chuff"):
			var list: Array = Sfx._var["train_chuff"]
			chuff_snd.stream = list[_chuff_n % list.size()]
			var accent := 1.0 if _chuff_n % 4 == 0 else (0.82 if _chuff_n % 2 == 0 else 0.7)
			# arrancando, as baforadas são longas e graves; depois afinam
			chuff_snd.pitch_scale = lerpf(0.88, 1.12, clampf(speed / 9.0, 0.0, 1.0)) * randf_range(0.97, 1.03)
			chuff_snd.volume_db = linear_to_db(accent * single * clampf(_throttle * 1.2, 0.0, 1.0)) + 4.0
			chuff_snd.play()
	# trilhos
	var roll := clampf(speed / 6.0, 0.0, 1.0)
	if roll > 0.01:
		if not rail_snd.playing and Sfx.streams.has("rail_loop"):
			rail_snd.stream = Sfx.streams["rail_loop"]
			rail_snd.play()
		rail_snd.pitch_scale = clampf(speed / 15.0, 0.35, 1.2)
		rail_snd.volume_db = linear_to_db(roll * 0.8)
	elif rail_snd.playing:
		rail_snd.stop()


## Põe o trem em movimento já numa posição (testes e cenas).
func start_at(px: float) -> void:
	wait = 0.0
	_process(0.0)
	x = px


func _set_loop(n: String) -> void:
	if _loop_name == n or not Sfx.streams.has(n):
		return
	_loop_name = n
	loop_snd.stream = Sfx.streams[n]
	loop_snd.pitch_scale = 1.0
	loop_snd.volume_db = 0.0
	loop_snd.play()


func _whistle(blasts := 1) -> void:
	if blasts > 1:
		NpcMind.last_train_ms = Time.get_ticks_msec()
	for i in blasts:
		get_tree().create_timer(i * 1.6).timeout.connect(func() -> void:
			if running:
				Sfx.play_3d("train_whistle", cars[0].global_position + Vector3(2.7, 4.2, 0), 9.0, 0.02, 900.0))


func _once(k: String) -> bool:
	if _flags.has(k):
		return false
	_flags[k] = true
	return true


func _near_station(r: float) -> bool:
	var p: Node3D = Game.player
	return p != null and p.global_position.distance_to(station_bell) < r


## Chegada, parada e partida na estação.
func _schedule(delta: float) -> void:
	var bell_pos := cars[0].global_position + Vector3(1.0, 3.9, 0)
	if phase == 0:
		var dist := STOP_X - x
		# perfil de frenagem: v = sqrt(2·a·d), sem passar da velocidade de cruzeiro
		var vmax := sqrt(2.0 * BRAKE * maxf(dist, 0.0))
		speed = minf(CRUISE, maxf(vmax, 0.35 if dist > 0.3 else 0.0))
		if dist < 420.0 and _once("w1"):
			_whistle(2)
		# o agente da estação toca a sineta enquanto o trem chega
		if dist < 300.0:
			_sbell_cd -= delta
			if _sbell_cd <= 0.0:
				_sbell_cd = 3.2
				Sfx.play_3d("station_bell", station_bell, -2.0, 0.03, 260.0)
		# sino da locomotiva badala durante a frenagem
		if speed < CRUISE - 0.5:
			_bell_cd -= delta
			if _bell_cd <= 0.0:
				_bell_cd = 1.15
				Sfx.play_3d("train_bell", bell_pos, -1.0, 0.02, 300.0)
		if dist < 55.0 and speed > 1.0 and _once("brake"):
			Sfx.play_3d("brake_squeal", cars[2].global_position + Vector3(0, 0.6, 0), 5.0, 0.05, 300.0)
		if dist < 18.0 and speed > 0.5 and _once("brake2"):
			Sfx.play_3d("brake_squeal", cars[3].global_position + Vector3(0, 0.6, 0), 2.0, 0.05, 300.0)
		_smoke(0.35)
		if dist <= 0.3:
			x = STOP_X
			speed = 0.0
			phase = 1
			_dwell = 0.0
			_hiss_cd = 0.4
			_set_loop("train_idle_loop")
	elif phase == 1:
		_dwell += delta
		speed = 0.0
		_smoke(0.15)
		_hiss_cd -= delta
		if _hiss_cd <= 0.0:
			_hiss_cd = randf_range(6.0, 10.0)
			Sfx.play_3d("steam_hiss", cars[0].global_position + Vector3(0.5, 1.0, 1.2), 0.0, 0.1, 200.0)
		if _dwell > 3.0 and _once("call1"):
			Sfx.play_3d("conductor", station_bell + Vector3(-8, -1, 0), 2.0, 0.03, 120.0)
			if _near_station(70.0):
				Game.subtitle.emit("Condutor", "Pedra Seca! Parada de meio minuto! Desembarque pela plataforma!", 4.0)
		if _dwell > DWELL - 7.0 and _once("call2"):
			Sfx.play_3d("conductor", station_bell + Vector3(-12, -1, 0), 3.0, 0.03, 120.0)
			if _near_station(70.0):
				Game.subtitle.emit("Condutor", "Todos a bordo! Próxima parada, Vale das Cinzas!", 4.0)
		if _dwell > DWELL - 2.5 and _once("w2"):
			_whistle(2)
		if _dwell >= DWELL:
			phase = 2
			_set_loop("train_loop")
			Sfx.play_3d("steam_hiss", cars[0].global_position + Vector3(0.5, 1.0, -1.2), 3.0, 0.1, 250.0)
	else:
		speed = minf(CRUISE, speed + ACCEL * delta)
		# arrancada: baforadas grossas que vão afinando
		_smoke(1.0 - 0.6 * speed / CRUISE)


func _smoke(power: float) -> void:
	smoke.amount_ratio = clampf(0.25 + power, 0.1, 1.0)
	if _pm_smoke:
		_pm_smoke.initial_velocity_min = 3.0 + power * 4.0
		_pm_smoke.initial_velocity_max = 5.0 + power * 6.0
