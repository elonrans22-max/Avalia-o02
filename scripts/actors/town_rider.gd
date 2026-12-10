class_name TownRider
extends Node3D
## Morador que mora fora da cidade e vem a cavalo: chega pela estrada,
## encosta no palanque, desce do cavalo (a mesma descida do jogador), amarra
## o animal e segue a agenda a pé. Na hora de ir embora anda até o cavalo,
## sobe pelo estribo esquerdo, sai a passo e pega a estrada a trote.
## Longe do jogador tudo acontece de uma vez (sem cavalgada nem animação).

enum Phase {AWAY, ARRIVE, DISMOUNT, TIED, TO_HORSE, MOUNT, LEAVE, RIDERLESS}

const WALK := 1.7
const TROT := 3.9

var npc: NPC
var life: Object                 # TownLife.Resident
var hitch := Vector3.ZERO        # onde o cavalo fica amarrado
var yaw := 0.0                   # para onde o cavalo olha amarrado
var coat_seed := 0
var horse: HorseModel
var phase := Phase.AWAY

var _path: Array[Vector3] = []
var _i := 0
var _speed := 0.0
var _t := 0.0
var _hy := 0.0
var _cb: Callable
var _keep_text := ""
var _step_t := 0.0


func _ready() -> void:
	horse = HorseModel.new()
	horse.set_coat(HorseModel.coat_from_seed(coat_seed))
	horse.saddle = true
	horse.idle_variation = float(coat_seed % 100) / 100.0
	add_child(horse)
	horse.visible = false


func busy() -> bool:
	return phase in [Phase.ARRIVE, Phase.DISMOUNT, Phase.TO_HORSE, Phase.MOUNT, Phase.LEAVE]


## Lado da rua: os palanques do norte (z < 0) recebem quem anda para -X.
func _dir() -> float:
	return -1.0 if hitch.z < 0.0 else 1.0


func _ground(p: Vector3) -> Vector3:
	if Game.terrain:
		p.y = Game.terrain.get_height(p.x, p.z)
	return p


## Caminho da estrada até o palanque (ou do palanque até a estrada).
func _road_path(arriving: bool) -> Array[Vector3]:
	var d := _dir()
	var lane := -2.1 if d < 0.0 else 2.1
	var out: Array[Vector3] = []
	var rt := RiderNPC.route
	var n := rt.size() / 2
	# pontos da estrada na mão certa, na ordem de quem anda no sentido d
	var lane_pts: Array[Vector3] = []
	if rt.size() > 0:
		for i in n:
			lane_pts.append(rt[i] if d > 0.0 else rt[n + i])
	else:
		for k in 30:
			lane_pts.append(Vector3(-195.0 + k * 13.0, 0, lane) if d > 0.0 else Vector3(195.0 - k * 13.0, 0, lane))
	var gate := hitch.x - d * 9.0
	if arriving:
		for q in lane_pts:
			if (q.x - gate) * d < 0.0:
				out.append(q)
		out.append(Vector3(gate, 0, lane))
		out.append(Vector3(hitch.x - d * 3.0, 0, lerpf(lane, hitch.z, 0.7)))
		out.append(hitch)
	else:
		out.append(Vector3(hitch.x + d * 3.0, 0, lerpf(hitch.z, lane, 0.5)))
		out.append(Vector3(hitch.x + d * 8.0, 0, lane))
		for q in lane_pts:
			if (q.x - (hitch.x + d * 10.0)) * d > 0.0:
				out.append(q)
	for k in out.size():
		out[k] = _ground(out[k])
	return out


func _far_from_player(p: Vector3) -> bool:
	var pl := Game.player as Node3D
	return pl == null or pl.global_position.distance_to(p) > 140.0


func _rider_xf() -> Transform3D:
	var sp := horse.saddle_point.global_transform.origin if horse.saddle_point else horse.global_position + Vector3(0, 1.5, 0)
	return Transform3D(Basis(Vector3.UP, horse.rotation.y), sp - Vector3(0, 0.88, 0))


## Onde a pessoa fica de pé ao lado do cavalo (fim da descida, começo da subida).
func _side_spot() -> Vector3:
	var p := _rider_xf() * (HumanRig.DISMOUNT_END + Vector3(0, HumanRig.ride_ground(), 0))
	return _ground(p)


func _seat_npc() -> void:
	var xf := _rider_xf()
	npc.global_position = xf.origin
	npc.model.rotation.y = horse.rotation.y
	npc.model.rotation.x = horse.body.rotation.x * 0.5 if horse.body else 0.0
	npc.model.move_speed = 0.0
	npc.model.lean = clampf(_speed / 16.0, 0.0, 1.0)


func _take_npc() -> void:
	npc.ext_ctrl = true
	npc.route.clear()
	npc.velocity = Vector3.ZERO
	if npc.hidden:
		npc.set_hidden(false)
	npc.state = "scripted"
	npc._shape_on(true)
	if npc.interact_text != "":
		_keep_text = npc.interact_text
	npc.interact_text = ""


func _release_npc() -> void:
	npc.ext_ctrl = false
	npc.model.rotation.x = 0.0
	npc.model.state = "idle"
	npc.state = "idle"
	npc._wait = 1.0
	if _keep_text != "":
		npc.interact_text = _keep_text


func _place_tied() -> void:
	horse.visible = true
	horse.global_position = _ground(hitch)
	horse.rotation = Vector3(0, yaw, 0)
	horse.speed = 0.0
	_speed = 0.0


# ------------------------------------------------------------ comandos (TownLife)
## Começo do jogo: ou já está na cidade (cavalo amarrado) ou longe.
func settle(in_town: bool) -> void:
	if in_town:
		_place_tied()
		phase = Phase.TIED
	else:
		horse.visible = false
		npc.set_hidden(true)
		phase = Phase.AWAY


## Vem para a cidade; cb é chamado quando a pessoa está de pé no chão.
func arrive(cb: Callable) -> void:
	_cb = cb
	_take_npc()
	_path = _road_path(true)
	if _far_from_player(_path[0]) and _far_from_player(hitch):
		_place_tied()
		_finish_dismount()
		return
	horse.visible = true
	horse.global_position = _path[0]
	_i = 1
	_speed = TROT
	phase = Phase.ARRIVE
	npc.model.state = "ride"
	_seat_npc()


## Vai embora: anda até o cavalo, monta e sai pela estrada.
func leave(path_to_street: Array[Vector3]) -> void:
	if phase == Phase.AWAY or phase == Phase.RIDERLESS:
		return
	if phase != Phase.TIED:
		_place_tied()
	var spot := _side_spot()
	if _far_from_player(npc.global_position) and _far_from_player(hitch):
		_go_away()
		return
	phase = Phase.TO_HORSE
	if npc.hidden:
		npc.set_hidden(false)
		if not path_to_street.is_empty():
			npc.teleport_to(path_to_street[0])
	npc.state = "idle"
	var path: Array[Vector3] = path_to_street.duplicate()
	path.append(spot)
	npc.go_route(path, func() -> void: _start_mount())


func _start_mount() -> void:
	if not is_instance_valid(npc) or npc.state == "dead":
		return
	_take_npc()
	phase = Phase.MOUNT
	_t = 0.0
	npc.model.state = "ride"
	_seat_npc()
	npc.model.play_shot(GestureRig.Shot.MOUNT)
	if randf() < 0.4:
		Sfx.play_3d("neigh", horse.global_position + Vector3(0, 1.6, 0), -12.0, 0.1, 40.0)


func _finish_dismount() -> void:
	var end := _side_spot()
	_release_npc()
	npc.teleport_to(end)
	phase = Phase.TIED
	if _cb.is_valid():
		_cb.call()


func _go_away() -> void:
	horse.visible = false
	npc.ext_ctrl = false
	npc.set_hidden(true)
	if _keep_text != "":
		npc.interact_text = _keep_text
	phase = Phase.AWAY


# ------------------------------------------------------------ quadro a quadro
func _physics_process(delta: float) -> void:
	if not Game.started or npc == null:
		return
	if not is_instance_valid(npc):
		queue_free()
		return
	if npc.state == "dead" and phase in [Phase.ARRIVE, Phase.LEAVE, Phase.MOUNT, Phase.DISMOUNT]:
		# derrubado da sela: o cavalo segue sozinho e some
		npc.ext_ctrl = false
		phase = Phase.RIDERLESS
		_speed = 9.0
		_path = _road_path(false)
		_i = 0
	match phase:
		Phase.ARRIVE:
			_ride(delta, true)
		Phase.LEAVE, Phase.RIDERLESS:
			_ride(delta, false)
		Phase.DISMOUNT:
			_t += delta
			_seat_npc()
			if _t >= HumanRig.DISMOUNT_LEN:
				_finish_dismount()
		Phase.MOUNT:
			_t += delta
			_seat_npc()
			if _t >= GestureRig.SHOT_LEN[GestureRig.Shot.MOUNT]:
				phase = Phase.LEAVE
				_path = _road_path(false)
				_i = 0
				_speed = 0.0
				if randf() < 0.5:
					Voices.speak(npc, npc.display_name, "ride_1", Dialogues.voice_of(npc), Voices._pitch_of(npc))
		Phase.TIED, Phase.TO_HORSE:
			horse.speed = 0.0


func _ride(delta: float, arriving: bool) -> void:
	if _i >= _path.size():
		if arriving:
			# parou no palanque: desce do cavalo
			_place_tied()
			phase = Phase.DISMOUNT
			_t = 0.0
			npc.model.play_dismount()
			_seat_npc()
			if randf() < 0.5:
				Voices.speak(npc, npc.display_name, "ride_%d" % (0 if randf() < 0.5 else 2), Dialogues.voice_of(npc), Voices._pitch_of(npc))
		else:
			_go_away()
		return
	var tgt := _path[_i]
	var to := tgt - horse.global_position
	to.y = 0.0
	var left := 0.0
	for k in range(_i, _path.size() - 1):
		left += _path[k].distance_to(_path[k + 1])
	left += to.length()
	# a passo dentro da cidade, trote na estrada, freia chegando ao palanque
	var want := TROT if absf(horse.global_position.x - hitch.x) > 30.0 else WALK
	if phase == Phase.RIDERLESS:
		want = 9.0
	if arriving:
		want = minf(want, maxf(0.35, left * 0.7))
	_speed = move_toward(_speed, want, (2.2 if want > _speed else 3.5) * delta)
	var step := _speed * delta
	if to.length() <= maxf(step, 0.25):
		_i += 1
		if _i >= _path.size():
			horse.global_position = _ground(tgt)
		return
	var dir := to.normalized()
	var p := _ground(horse.global_position + dir * step)
	horse.global_position = p
	var hy := atan2(-dir.x, -dir.z)
	# chegando, o cavalo já endireita para a posição de amarrado
	if arriving and left < 3.0:
		hy = lerp_angle(hy, yaw, 1.0 - left / 3.0)
	horse.rotation.y = lerp_angle(horse.rotation.y, hy, 1.0 - exp(-delta * 4.0))
	horse.speed = _speed
	if phase != Phase.RIDERLESS:
		npc.model.state = "ride"
		_seat_npc()
	_step_t += delta * _speed * 0.45
	if _step_t > 1.0:
		_step_t = 0.0
		var pl := Game.player as Node3D
		if pl and pl.global_position.distance_squared_to(p) < 3600.0:
			Sfx.play_3d("hoof", p, -14.0 + minf(_speed, 8.0), 0.12, 60.0)
