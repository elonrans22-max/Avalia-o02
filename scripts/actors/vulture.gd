class_name Vulture
extends Node3D
## Um urubu da carniça. Plana em círculos largos nas térmicas (asas em V
## raso, balançando de um lado para o outro, quase sem bater), desce em
## espiral, chega planando e pousa empinado com as pernas para baixo e umas
## batidas de asa; anda aos pulinhos até a carniça, enfia a cabeça e puxa a
## carne, levanta a cabeça para vigiar, briga pelo lugar (asas entreabertas,
## chiado) e às vezes fica de asas abertas ao sol. Se alguém chega perto ou
## atira, corre batendo as asas pesadas e decola; volta quando o caminho
## fica livre. À noite fica quieto no chão ou no galho.

var model: VultureModel
var site: Node3D            # CarrionSite
var state := "soar"
var heading := 0.0
var spot := -1              # lugar na carniça (índice em site.spots)
var perch := -1             # galho (índice em site.perches)

var _t := 0.0
var _ang := 0.0
var _r := 35.0
var _alt := 45.0
var _dir := 1.0
var _v := 10.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _dur := 1.0
var _wait := 0.0
var _tear_t := 1.0
var _look_t := 3.0
var _flap_snd := 0.0
var _last_ph := 0.0
var _climb_v := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func setup(s: Node3D, seed_v: int, juvenile: bool) -> void:
	site = s
	_rng.seed = seed_v
	model = VultureModel.new()
	model.juvenile = juvenile
	model.seed_v = seed_v
	add_child(model)
	model.set_process(false)
	_dir = 1.0 if _rng.randf() < 0.5 else -1.0
	_r = _rng.randf_range(22.0, 50.0)
	_alt = _rng.randf_range(28.0, 70.0)
	_ang = _rng.randf() * TAU
	_v = _rng.randf_range(9.0, 11.5)
	_wait = _rng.randf_range(8.0, 30.0)


func _center() -> Vector3:
	return site.global_position


func _gy(p: Vector3) -> float:
	return float(Game.terrain.get_height(p.x, p.z)) if Game.terrain else 0.0


func _face(dir: Vector3, delta: float, rate := 4.0) -> void:
	if dir.length_squared() < 1e-6:
		return
	var want := atan2(-dir.x, -dir.z)
	heading += clampf(wrapf(want - heading, -PI, PI), -rate * delta, rate * delta)
	rotation = Vector3(0, heading, 0)


# =============================================================== estados
func start_on_ground(i: int) -> void:
	spot = i
	state = "feed"
	var sp: Dictionary = site.spots[i]
	global_position = sp.pos
	_face(sp.look, 1.0, 99.0)
	model.fly = 0.0
	model.feed = 1.0


func start_on_perch(i: int) -> void:
	perch = i
	state = "sun"
	var pp: Dictionary = site.perches[i]
	global_position = pp.pos
	heading = pp.yaw
	rotation.y = heading
	model.fly = 0.0
	model.sun = 1.0
	_t = _rng.randf_range(30.0, 90.0)


func start_soaring() -> void:
	state = "soar"
	var c := _center()
	global_position = c + Vector3(cos(_ang) * _r, _gy(c) - c.y + _alt, sin(_ang) * _r)
	model.fly = 1.0


func scare(from: Vector3) -> void:
	if state in ["feed", "walk", "sun", "rest", "squabble", "wait"]:
		state = "scared"
		_t = -_rng.randf_range(0.0, 0.7)
		_from = from
		_release()


func _release() -> void:
	if spot >= 0:
		site.spots[spot].bird = null
	spot = -1
	if perch >= 0:
		site.perches[perch].bird = null
	perch = -1


func _takeoff() -> void:
	state = "takeoff"
	_t = 0.0
	var away := global_position - _from
	away.y = 0
	if away.length() < 0.1:
		away = Vector3(-sin(heading), 0, -cos(heading))
	heading = atan2(-away.x, -away.z)
	rotation.y = heading
	_climb_v = away.normalized() * 3.5 + Vector3(0, 1.2, 0)
	model.flap = 1.0
	model.flap_rate = 2.7
	model.mantle = 0.0
	model.sun = 0.0
	model.feed = 0.0


func tick(delta: float, player_d: float) -> void:
	_t += delta
	var c := _center()
	var night := Game.is_night()
	match state:
		"soar":
			_ang += _dir * _v / _r * delta
			var target_alt := _alt + sin(_t * 0.07 + float(model.seed_v)) * 6.0
			var p := c + Vector3(cos(_ang) * _r, 0, sin(_ang) * _r)
			var gy := _gy(p)
			var y := lerpf(global_position.y, gy + target_alt, clampf(delta * 0.25, 0.0, 1.0))
			var tangent := Vector3(-sin(_ang), 0, cos(_ang)) * _dir
			global_position = Vector3(p.x, y, p.z)
			heading = atan2(-tangent.x, -tangent.z)
			# inclina na curva e balança de um lado para o outro (o urubu "bambeia")
			var bank := atan(_v * _v / (9.8 * _r)) * _dir
			rotation = Vector3(0, heading, -bank + sin(_t * 1.7 + float(model.seed_v)) * 0.12 + sin(_t * 0.43) * 0.06)
			model.fly = move_toward(model.fly, 1.0, delta * 2.0)
			model.flap = move_toward(model.flap, 0.0, delta * 0.5)
			_wait -= delta
			if _wait <= 0.0 and site.clear and (night or _rng.randf() < 0.5):
				var i: int = site.free_spot(global_position)
				if night and i < 0:
					i = site.free_spot(global_position, true)
				if i >= 0:
					spot = i
					site.spots[i].bird = self
					state = "descend"
					_t = 0.0
					_from = global_position
				else:
					_wait = _rng.randf_range(10.0, 25.0)
			elif _wait <= 0.0:
				_wait = _rng.randf_range(6.0, 20.0)
			if not site.clear:
				_wait = maxf(_wait, _rng.randf_range(10.0, 30.0))
		"descend":
			# espiral apertando e descendo até uns 4 m do chão
			_r = move_toward(_r, 9.0, delta * 2.2)
			_ang += _dir * _v / maxf(_r, 6.0) * delta * 0.8
			var p2 := c + Vector3(cos(_ang) * _r, 0, sin(_ang) * _r)
			var gy2 := _gy(p2)
			var y2 := move_toward(global_position.y, gy2 + 4.5, delta * 3.2)
			var tangent2 := Vector3(-sin(_ang), 0, cos(_ang)) * _dir
			global_position = Vector3(p2.x, y2, p2.z)
			heading = atan2(-tangent2.x, -tangent2.z)
			rotation = Vector3(0, heading, -atan(_v * _v / (9.8 * maxf(_r, 6.0))) * _dir * 0.6)
			if not site.clear:
				_abort()
			elif _r < 9.5 and y2 < gy2 + 5.0:
				state = "approach"
				_from = global_position
				var sp: Dictionary = site.spots[spot]
				_to = sp.pos
				_dur = maxf(_from.distance_to(_to) / 6.0, 1.4)
				_t = 0.0
		"approach":
			var f := clampf(_t / _dur, 0.0, 1.0)
			var q := _from.lerp(_to, f)
			q.y = lerpf(_from.y, _to.y, f * f * (3.0 - 2.0 * f))
			global_position = q
			var d := _to - _from
			d.y = 0
			_face(d, delta, 3.0)
			rotation.z = 0.0
			# pouso: empina, abre a cauda, baixa as pernas, bate as asas
			model.flare = smoothstep(0.55, 0.9, f)
			model.flap = smoothstep(0.7, 0.85, f) * 0.8
			model.flap_rate = 3.0
			model.fly = 1.0 - smoothstep(0.92, 1.0, f)
			if f >= 1.0:
				state = "landed"
				_t = 0.0
				model.hop = 1.0
				if player_d < 70.0:
					Sfx.play_3d("wing_flap", global_position + Vector3(0, 0.5, 0), -8.0, 0.15, 70.0)
			if not site.clear:
				_abort()
		"landed":
			model.flare = move_toward(model.flare, 0.0, delta * 3.0)
			model.flap = move_toward(model.flap, 0.0, delta * 3.0)
			model.fly = move_toward(model.fly, 0.0, delta * 3.0)
			model.mantle = move_toward(model.mantle, 0.4, delta)
			if _t > 1.2:
				state = "feed"
				_t = 0.0
		"feed":
			var sp2: Dictionary = site.spots[spot]
			_face(sp2.look, delta, 3.0)
			model.mantle = move_toward(model.mantle, 0.25 if sp2.get("on_top", false) else 0.0, delta)
			if night:
				state = "rest"
				model.feed = 0.0
			else:
				_tear_t -= delta
				_look_t -= delta
				if _look_t <= 0.0:
					# levanta a cabeça e vigia
					model.feed = 0.0 if model.feed > 0.5 else 1.0
					_look_t = _rng.randf_range(0.8, 2.5) if model.feed < 0.5 else _rng.randf_range(4.0, 10.0)
					model.look = _rng.randf_range(-0.8, 0.8)
					if model.feed > 0.5 and _rng.randf() < 0.3:
						model.shake()
				else:
					model.look = move_toward(model.look, 0.0, delta)
				if _tear_t <= 0.0 and model.feed > 0.5:
					_tear_t = _rng.randf_range(0.9, 2.6)
					model.tear()
				# disputa com o vizinho
				if _rng.randf() < delta * 0.025:
					var other: Vulture = site.neighbour(self)
					if other:
						squabble(other.global_position)
						other.squabble(global_position)
				# cansou: vai tomar sol num galho ou ao lado
				if _t > 60.0 and _rng.randf() < delta * 0.01:
					_go_sun()
		"squabble":
			var to_o := _from - global_position
			to_o.y = 0
			_face(to_o, delta, 5.0)
			model.mantle = move_toward(model.mantle, 1.0, delta * 4.0)
			model.hiss = move_toward(model.hiss, 1.0, delta * 5.0)
			model.feed = 0.0
			if _t > 1.6:
				model.hiss = 0.0
				if _rng.randf() < 0.4:
					# perdeu: pula para trás batendo as asas
					model.hop = 1.0
					var back := global_position - _from
					back.y = 0
					var np := global_position + back.normalized() * 1.2
					np.y = _gy(np)
					global_position = np
					_release()
					if player_d < 60.0:
						Sfx.play_3d("wing_flap", global_position + Vector3(0, 0.4, 0), -10.0, 0.15, 60.0)
					state = "wait"
					_t = 0.0
				else:
					state = "feed"
					_t = 0.0
		"wait":
			# espera a vez perto, encolhido; pega um lugar livre
			model.mantle = move_toward(model.mantle, 0.0, delta)
			model.feed = 0.0
			var to_c := c - global_position
			to_c.y = 0
			_face(to_c, delta, 2.0)
			if _t > 4.0:
				var i2: int = site.free_spot(global_position)
				if i2 >= 0:
					spot = i2
					site.spots[i2].bird = self
					state = "walk"
					_t = 0.0
				elif _t > 15.0:
					_go_sun()
		"walk":
			# anda aos pulinhos desajeitados com as asas meio abertas
			var sp3: Dictionary = site.spots[spot]
			var d3: Vector3 = sp3.pos - global_position
			d3.y = 0
			_face(d3, delta, 4.0)
			model.mantle = 0.45
			if d3.length() < 0.15:
				global_position = sp3.pos
				state = "feed"
				_t = 0.0
				model.mantle = 0.0
			else:
				var step := minf(d3.length(), delta * 0.9)
				var np2 := global_position + d3.normalized() * step
				np2.y = lerpf(global_position.y, (sp3.pos as Vector3).y if d3.length() < 0.6 else _gy(np2), 0.3)
				global_position = np2
				if model.hop <= 0.0 and _rng.randf() < delta * 1.5:
					model.hop = 1.0
		"sun":
			# asas abertas ao sol (seca as penas, esquenta de manhã)
			model.sun = move_toward(model.sun, 1.0, delta * 1.5)
			model.feed = 0.0
			model.look = sin(_t * 0.3) * 0.6
			if _t > 40.0 or night:
				model.sun = 0.0
				state = "rest"
				_t = 0.0
		"rest":
			model.sun = move_toward(model.sun, 0.0, delta)
			model.feed = 0.0
			model.mantle = 0.0
			model.look = sin(_t * 0.2 + float(model.seed_v)) * 0.7
			if not night and _t > 20.0 and spot < 0 and perch < 0:
				state = "wait"
				_t = 0.0
			elif not night and spot >= 0 and _t > 5.0:
				state = "feed"
				_t = 0.0
		"scared":
			model.feed = 0.0
			if _t > 0.0:
				_takeoff()
		"takeoff":
			# corridinha e batidas fortes; sobe em diagonal
			var run := _t < 0.5
			var v := _climb_v * (0.5 if run else 1.0 + _t * 0.25)
			if run:
				v.y = 0.4
			global_position += v * delta
			model.fly = move_toward(model.fly, 1.0, delta * 3.0)
			model.flap = 1.0 if _t < 3.5 else move_toward(model.flap, 0.0, delta)
			rotation = Vector3(-0.15 if not run else 0.0, heading, 0)
			if _t > 4.5:
				state = "soar"
				var off := global_position - c
				_ang = atan2(off.z, off.x)
				_r = clampf(Vector2(off.x, off.z).length(), 18.0, 50.0)
				_alt = _rng.randf_range(30.0, 65.0)
				_wait = _rng.randf_range(15.0, 40.0)
	# som das batidas de asa (uma por ciclo)
	if model.flap > 0.3 and player_d < 80.0:
		var ph := fmod(model._ph, TAU)
		if ph < _last_ph:
			Sfx.play_3d("wing_flap", global_position + Vector3(0, 0.4, 0), -6.0 - player_d * 0.08, 0.15, 90.0)
		_last_ph = ph
	# chiado na briga
	if state == "squabble" and _t < delta * 1.5 and player_d < 45.0:
		Sfx.play_3d("vulture_hiss", global_position + Vector3(0, 0.4, 0), -6.0, 0.12, 40.0)
	model.animate(delta)


func squabble(other_pos: Vector3) -> void:
	if state != "feed":
		return
	state = "squabble"
	_t = 0.0
	_from = other_pos


func _go_sun() -> void:
	var i: int = site.free_perch()
	_release()
	if i >= 0:
		perch = i
		site.perches[i].bird = self
		var pp: Dictionary = site.perches[i]
		global_position = pp.pos
		heading = pp.yaw
		rotation.y = heading
		model.hop = 1.0
	state = "sun"
	_t = 0.0


func _abort() -> void:
	_release()
	state = "soar"
	_r = _rng.randf_range(22.0, 45.0)
	_wait = _rng.randf_range(15.0, 35.0)
	model.flare = 0.0
