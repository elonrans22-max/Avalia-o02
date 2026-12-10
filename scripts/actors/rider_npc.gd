class_name RiderNPC
extends CharacterBody3D
## Morador a cavalo que percorre a estrada principal: atravessa a cidade a
## passo, sai a trote pela estrada, dá meia-volta e volta pela outra mão.
## Respeita quem está na frente (para para o jogador e para pedestres, guarda
## distância de outros cavaleiros), cumprimenta quem passa, foge a galope
## quando ouve tiros e pode ser derrubado (o cavalo segue sozinho e some).
## Anda sobre o terreno de forma cinemática pela rota (sem física), o que é
## barato e não deixa o cavalo enroscar nas casas.

const WALK := 1.7
const TROT := 3.9
const CANTER := 7.2
const GALLOP := 11.5
const TOWN_X0 := -112.0
const TOWN_X1 := 72.0

static var route := PackedVector3Array()
static var route_len := PackedFloat32Array()

var display_name := "Cavaleiro"
var look := {}
var coat := Color(0.4, 0.24, 0.12)
var coat_name := ""
var s := 0.0                 # posição ao longo da rota (m)
var speed := 0.0
var health := 45.0
var horse_health := 110.0
var dead := false

var horse: HorseModel
var human: HumanoidModel
var _shape: CollisionShape3D
var _yaw := 0.0
var _step_t := 0.0
var _flee_t := 0.0
var _say_cd := 4.0
var _greet_cd := 6.0
var _canter := false
var _canter_t := 0.0
var _riderless_t := -1.0
var _fall_v := 0.0
var _fallen: HumanoidModel


static func build_route(t: Terrain) -> void:
	# centro da estrada: reto dentro da cidade, fora dela segue o leito da estrada
	var center: Array[Vector3] = []
	var z := 0.0
	var x := -195.0
	while x <= 195.0:
		if x > TOWN_X0 + 8.0 and x < TOWN_X1 - 8.0:
			z = 0.0
		else:
			var best := -1.0
			var bz := z
			for k in range(-6, 7):
				var w := t.road_weight(x, z + k)
				if w > best + 0.01:
					best = w
					bz = z + k
			if best > 0.15:
				z = lerpf(z, bz, 0.7)
		center.append(Vector3(x, 0, z))
		x += 5.0
	var pts := PackedVector3Array()
	for c in center:
		pts.append(c + Vector3(0, 0, 2.1))      # ida (+X), mão direita
	for i in range(center.size() - 1, -1, -1):
		pts.append(center[i] + Vector3(0, 0, -2.1))   # volta (-X)
	route = pts
	route_len = PackedFloat32Array()
	var acc := 0.0
	for i in pts.size():
		route_len.append(acc)
		acc += pts[i].distance_to(pts[(i + 1) % pts.size()])
	route_len.append(acc)


static func total_len() -> float:
	return route_len[route_len.size() - 1] if route_len.size() > 0 else 1.0


static func sample(d: float) -> Vector3:
	var L := total_len()
	d = fposmod(d, L)
	var lo := 0
	var hi := route.size() - 1
	while lo < hi:
		var mid := (lo + hi + 1) >> 1
		if route_len[mid] <= d:
			lo = mid
		else:
			hi = mid - 1
	var a := route[lo]
	var b := route[(lo + 1) % route.size()]
	var seg := route_len[lo + 1] - route_len[lo]
	return a.lerp(b, (d - route_len[lo]) / maxf(seg, 0.001))


func _ready() -> void:
	add_to_group("riders")
	collision_layer = 4
	collision_mask = 0
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 2.7, 2.3)
	_shape.shape = box
	_shape.position = Vector3(0, 1.35, 0)
	add_child(_shape)
	horse = HorseModel.new()
	horse.coat = coat
	horse.mane_color = coat.darkened(0.6)
	if coat_name != "":
		horse.set_coat(coat_name)
	horse.saddle = true
	horse.idle_variation = randf()
	add_child(horse)
	human = HumanoidModel.new()
	for k in look:
		human.set(k, look[k])
	add_child(human)
	human.state = "ride"
	Game.gunshot.connect(_on_gunshot)
	_place(0.0)


func is_headshot(p: Vector3) -> bool:
	return p.y - global_position.y > 2.5


func take_damage(amount: float, from: Vector3, hit_pos: Vector3, attacker: Node) -> void:
	if horse_health <= 0.0:
		return
	var by_player := attacker != null and attacker.is_in_group("player")
	var hit_rider := not dead and hit_pos.y - global_position.y > 1.85
	if by_player and not dead:
		Game.add_wanted(25, "Atacou " + display_name)
		Game.add_honor(-6)
	if hit_rider:
		health -= amount
		if health <= 0.0:
			_rider_dies(from, by_player)
		else:
			human.play_hit((global_position - from).normalized())
			_flee_t = 14.0
		return
	horse_health -= amount
	Sfx.play_3d("neigh", global_position + Vector3(0, 1.8, 0), -2.0, 0.15)
	_flee_t = 14.0
	if horse_health <= 0.0:
		horse.play_death()
		if not dead:
			_rider_dies(from, by_player)
		_riderless_t = 9999.0
		speed = 0.0
		collision_layer = 0
		get_tree().create_timer(120.0).timeout.connect(queue_free)


func _rider_dies(from: Vector3, by_player: bool) -> void:
	dead = true
	var gt := human.global_transform
	remove_child(human)
	get_parent().add_child(human)
	human.global_transform = gt
	human.play_death((global_position - from).normalized())
	_fallen = human
	_fall_v = 0.0
	human = null
	_riderless_t = 0.0
	_flee_t = 30.0
	var fallen := _fallen
	get_tree().create_timer(140.0).timeout.connect(func() -> void:
		if is_instance_valid(fallen):
			fallen.queue_free())
	if randf() < 0.6:
		Sfx.play_3d("hurt", global_position + Vector3(0, 2, 0), -2.0, 0.3)
	if by_player:
		Game.player_killed_npc.emit(self, "civilian")
		Game.add_honor(-12)
		Game.add_wanted(50, "Assassinato")


func _on_gunshot(pos: Vector3, by_player: bool) -> void:
	if horse_health <= 0.0:
		return
	if by_player and pos.distance_to(global_position) < 60.0:
		_flee_t = randf_range(10.0, 16.0)


func _target_speed() -> float:
	var p0 := sample(s)
	var in_town := p0.x > TOWN_X0 and p0.x < TOWN_X1
	if _flee_t > 0.0:
		return GALLOP
	var v := WALK if in_town else (CANTER if _canter else TROT)
	# perto das pontas da rota (meia-volta) vai devagar
	var ahead := sample(s + 8.0)
	var dir_now := (sample(s + 1.0) - p0).normalized()
	var dir_next := (sample(s + 9.0) - ahead).normalized()
	if dir_now.dot(dir_next) < 0.6:
		v = minf(v, WALK)
	return v


var _blk_t := 0.0
var _blk := 99.0


## Resultado de _scan_blocked guardado por um instante (não precisa
## varrer todo mundo a cada quadro).
func _blocked(dir: Vector3) -> float:
	_blk_t -= get_physics_process_delta_time()
	if _blk_t <= 0.0:
		_blk_t = 0.12
		_blk = _scan_blocked(dir)
	return _blk


func _scan_blocked(dir: Vector3) -> float:
	## Velocidade máxima por causa de alguém na frente.
	var limit := 99.0
	var me := global_position
	var p: Node3D = Game.player
	if p:
		var to := p.global_position - me
		to.y = 0.0
		var d := to.length()
		if d < 6.0 and to.dot(dir) > d * 0.55:
			limit = 0.0 if d < 4.5 else WALK
			if d < 4.5 and _say_cd <= 0.0 and human and Dialogues.inst:
				_say_cd = 22.0
				var ri := randi() % Dialogues.RIDER_TO_PLAYER.size()
				Dialogues.inst.voiced(human, display_name, "rider_%d" % (ri % 4), Dialogues.RIDER_TO_PLAYER[ri], human.dress or human.hat_style == 4)
	for n in get_tree().get_nodes_in_group("npcs"):
		var nn := n as Node3D
		var to := nn.global_position - me
		to.y = 0.0
		var d := to.length()
		if d < 4.0 and to.dot(dir) > d * 0.6 and n.get("state") != "dead":
			limit = minf(limit, 0.0 if d < 3.0 else WALK * 0.6)
		elif d < 7.0 and _greet_cd <= 0.0 and human and _flee_t <= 0.0 and n is NPC and Dialogues.inst:
			_greet_cd = randf_range(14.0, 30.0)
			if randf() < 0.45:
				Dialogues.inst.greet(human, display_name, n as NPC)
	for r in get_tree().get_nodes_in_group("riders"):
		if r == self:
			continue
		var to := (r as Node3D).global_position - me
		to.y = 0.0
		var d := to.length()
		if d < 9.0 and to.dot(dir) > d * 0.7:
			limit = minf(limit, maxf(float(r.get("speed")) - 0.3, 0.0) if d < 6.0 else float(r.get("speed")) + 0.5)
	# carroça na frente, na mesma mão: vai atrás dela
	for w in get_tree().get_nodes_in_group("wagons"):
		var wn := w as WagonNPC
		var to := wn.global_position - me
		to.y = 0.0
		var d := to.length()
		var wd := (WagonNPC.sample(wn.s + 2.0) - WagonNPC.sample(wn.s)).normalized()
		if d < 10.0 and to.dot(dir) > d * 0.8 and wd.dot(dir) > 0.3:
			limit = minf(limit, maxf(wn.speed - 0.3, 0.0) if d < 5.0 else wn.speed + 0.5)
	return limit


func _physics_process(delta: float) -> void:
	if not Game.started or route.is_empty():
		return
	if _fallen:
		# o cavaleiro morto cai da sela até o chão
		_fall_v += 14.0 * delta
		var gp := _fallen.global_position
		var gy: float = Game.terrain.get_height(gp.x, gp.z) if Game.terrain else gp.y - 10.0
		gp.y = maxf(gp.y - _fall_v * delta, gy)
		_fallen.global_position = gp
		if gp.y <= gy:
			_fallen = null
	if horse_health <= 0.0:
		return
	var p: Node3D = Game.player
	if p and p.global_position.distance_to(global_position) > 300.0 and _riderless_t < 0.0:
		# longe do jogador: só anda pela rota, sem animação
		s += TROT * delta
		_place(delta, true)
		return
	_say_cd -= delta
	_greet_cd -= delta
	_flee_t -= delta
	_canter_t -= delta
	if _canter_t <= 0.0:
		_canter_t = randf_range(8.0, 20.0)
		_canter = randf() < 0.3
	if _riderless_t >= 0.0:
		_riderless_t += delta
		if _riderless_t > 25.0 and (p == null or p.global_position.distance_to(global_position) > 70.0):
			queue_free()
			return
	var dir := (sample(s + 1.5) - sample(s)).normalized()
	var target := minf(_target_speed(), _blocked(dir))
	var acc := 2.6 if target > speed else 4.5
	speed = move_toward(speed, target, acc * delta)
	s += speed * delta
	_place(delta)


func _place(delta: float, cheap := false) -> void:
	var p := sample(s)
	var ahead := sample(s + 2.5)
	var t: Terrain = Game.terrain
	if t:
		p.y = t.get_height(p.x, p.z)
	global_position = p
	var d := ahead - sample(s - 0.5)
	if d.length() > 0.01:
		var yaw := atan2(-d.x, -d.z)
		_yaw = yaw if delta == 0.0 else lerp_angle(_yaw, yaw, 1.0 - exp(-delta * 5.0))
	horse.rotation.y = _yaw
	_shape.rotation.y = _yaw
	if cheap:
		horse.speed = TROT
		if human:
			human.visible = true
		_seat()
		return
	horse.speed = speed
	if t:
		var n: Vector3 = t.get_normal(p.x, p.z)
		var ln: Vector3 = Basis(Vector3.UP, _yaw).inverse() * n
		horse.rotation.x = lerpf(horse.rotation.x, -atan2(ln.z, ln.y) * 0.8, 1.0 - exp(-delta * 6.0))
	_seat()
	# cascos
	if speed > 0.4:
		_step_t += delta * speed * (0.45 if speed < 9.0 else 0.32)
		if _step_t > 1.0:
			_step_t = 0.0
			Sfx.play_3d("hoof", global_position, -12.0 + minf(speed, 10.0), 0.12, 120.0)


func _seat() -> void:
	if human == null or horse.saddle_point == null:
		return
	var sp := horse.saddle_point.global_transform
	human.global_transform = Transform3D(Basis(Vector3.UP, _yaw), sp.origin - Vector3(0, 0.88, 0))
	human.rotation.x = horse.body.rotation.x * 0.5 if horse.body else 0.0
	human.state = "ride"
	human.move_speed = 0.0
	human.lean = clampf(speed / 16.0, 0.0, 1.0)
	var pl: Node3D = Game.player
	if pl and _flee_t <= 0.0 and pl.global_position.distance_squared_to(global_position) < 100.0:
		human.look_target = pl.global_position + Vector3(0, 1.6, 0)
	else:
		human.look_target = Vector3.INF
