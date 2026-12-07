class_name WagonNPC
extends CharacterBody3D
## Carroça que vai e volta pela estrada principal entre a ponta leste de
## Pedra Seca e o vilarejo de Poço Fundo, pela mão direita: a passo dentro
## dos povoados, a trote na estrada, contornando largo nas pontas para dar a
## volta. Para quando há alguém na frente, acompanha cavaleiros mais lentos,
## e a parelha dispara quando ouve tiros. O cocheiro pode ser baleado (cai do
## banco e a parelha sai em disparada até cansar e parar).
## Anda de forma cinemática pela rota, como os cavaleiros.

const WALK := 1.45
const TROT := 3.2
const RUN := 6.0
const X_WEST := -588.0
const X_EAST := 176.0
const LANE := 2.0
const TEAM_D := 2.35       # do eixo dianteiro ao centro da parelha
const TOWN := Vector2(-118.0, 78.0)

static var route := PackedVector3Array()
static var route_len := PackedFloat32Array()

var display_name := "Carroceiro"
var look := {}
var covered := true
var paint := Color(0.25, 0.38, 0.3)
var coats: Array[Color] = []
var s := 0.0
var speed := 0.0
var health := 40.0
var team_health := 180.0
var dead := false

var model: WagonModel
var _shape_body: CollisionShape3D
var _shape_team: CollisionShape3D
var _snd: AudioStreamPlayer3D
var _flee_t := 0.0
var _say_cd := 5.0
var _step_t := 0.0
var _runaway := false
var _fallen: HumanoidModel
var _fall_v := 0.0
var _done := false


# ------------------------------------------------------------ rota
static func _road_z(x: float) -> float:
	var pts := [Vector2(-640, 20), Vector2(-500, 40), Vector2(-300, 10), Vector2(-160, 4), Vector2(0, 0), Vector2(160, -6), Vector2(250, -30)]
	var z := 0.0
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		if x >= a.x and x <= b.x:
			z = lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
	# dentro da cidade a rua é reta em z = 0
	var k := smoothstep(TOWN.x - 22.0, TOWN.x + 4.0, x) * smoothstep(TOWN.y + 22.0, TOWN.y - 4.0, x)
	return lerpf(z, 0.0, k)


static func _chaikin(p: PackedVector3Array, it: int, closed: bool) -> PackedVector3Array:
	var cur := p
	for _i in it:
		var out := PackedVector3Array()
		var n := cur.size()
		var m := n if closed else n - 1
		if not closed:
			out.append(cur[0])
		for i in m:
			var a := cur[i]
			var b := cur[(i + 1) % n]
			out.append(a.lerp(b, 0.25))
			out.append(a.lerp(b, 0.75))
		if not closed:
			out.append(cur[n - 1])
		cur = out
	return cur


static func build_route() -> void:
	var center: Array[Vector3] = []
	var x := X_WEST
	while x <= X_EAST:
		center.append(Vector3(x, 0, _road_z(x)))
		x += 6.0
	var pts := PackedVector3Array()
	var n := center.size()
	# ida para o leste pela mão direita (+Z de quem vai para +X)
	for i in n:
		var tng := (center[mini(i + 1, n - 1)] - center[maxi(i - 1, 0)]).normalized()
		pts.append(center[i] + tng.cross(Vector3.UP).normalized() * LANE)
	_loop(pts, center[n - 1], (center[n - 1] - center[n - 2]).normalized())
	for i in range(n - 1, -1, -1):
		var tng := (center[maxi(i - 1, 0)] - center[mini(i + 1, n - 1)]).normalized()
		pts.append(center[i] + tng.cross(Vector3.UP).normalized() * LANE)
	_loop(pts, center[0], (center[0] - center[1]).normalized())
	route = _chaikin(pts, 3, true)
	route_len = PackedFloat32Array()
	var acc := 0.0
	for i in route.size():
		route_len.append(acc)
		acc += route[i].distance_to(route[(i + 1) % route.size()])
	route_len.append(acc)


## Volta larga na ponta da rota: abre para a direita e contorna pela esquerda.
static func _loop(pts: PackedVector3Array, end: Vector3, t: Vector3) -> void:
	var nr := t.cross(Vector3.UP).normalized()
	var c := end + t * 4.0
	var R := 5.5
	for k in range(1, 12):
		var a := deg_to_rad(lerpf(-60.0, 240.0, float(k) / 12.0))
		pts.append(c + (nr * cos(a) + t * sin(a)) * R)


## Ponto da rota mais perto de x, na ida (para o leste) ou na volta.
static func find_s(x: float, eastbound: bool) -> float:
	var L := total_len()
	var best := 0.0
	var bd := INF
	var d := 0.0
	while d < L:
		var p := sample(d)
		var nx := sample(d + 1.0)
		if (nx.x > p.x) == eastbound and absf(p.x - x) < bd:
			bd = absf(p.x - x)
			best = d
		d += 1.0
	return best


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


# ------------------------------------------------------------ montagem
func _ready() -> void:
	add_to_group("wagons")
	collision_layer = 4
	collision_mask = 0
	_shape_body = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.7, 2.5 if covered else 1.9, 4.0)
	_shape_body.shape = box
	add_child(_shape_body)
	_shape_team = CollisionShape3D.new()
	var tb := BoxShape3D.new()
	tb.size = Vector3(2.0, 2.4, 2.6)
	_shape_team.shape = tb
	add_child(_shape_team)
	model = WagonModel.new()
	model.covered = covered
	model.paint = paint
	if coats.size() > 0:
		model.coats = coats
	model.driver_look = look
	var t: Terrain = Game.terrain
	if t:
		model.ground = func(x: float, z: float) -> float: return t.get_height(x, z)
	add_child(model)
	_snd = AudioStreamPlayer3D.new()
	_snd.unit_size = 7.0
	_snd.max_distance = 90.0
	_snd.volume_db = -6.0
	if Sfx.streams.has("wagon_loop"):
		_snd.stream = Sfx.streams["wagon_loop"]
	add_child(_snd)
	Game.gunshot.connect(_on_gunshot)
	_place(0.0)


func is_headshot(_p: Vector3) -> bool:
	return false


func take_damage(amount: float, from: Vector3, hit_pos: Vector3, attacker: Node) -> void:
	if _done:
		return
	var by_player := attacker != null and attacker.is_in_group("player")
	if by_player and not dead:
		Game.add_wanted(25, "Atacou " + display_name)
		Game.add_honor(-6)
	var drv := model.driver
	if drv and not dead and hit_pos.distance_to(model.driver_seat_world()) < 0.75:
		health -= amount
		if health <= 0.0:
			_driver_dies(from, by_player)
		else:
			drv.play_hit((global_position - from).normalized())
			_flee_t = 16.0
		return
	if hit_pos.distance_to(_shape_team.global_position) < 2.0:
		team_health -= amount
		Sfx.play_3d("neigh", _shape_team.global_position + Vector3(0, 1.8, 0), -2.0, 0.15)
		_flee_t = 16.0
		if team_health <= 0.0:
			_done = true
			for h in model.horses:
				h.play_death()
			if not dead:
				_driver_dies(from, by_player)
			speed = 0.0
			_snd.stop()
			get_tree().create_timer(150.0).timeout.connect(queue_free)
	else:
		# bala na madeira
		_flee_t = maxf(_flee_t, 8.0)


func _driver_dies(from: Vector3, by_player: bool) -> void:
	dead = true
	var gt := model.driver.global_transform
	var d := model.release_driver()
	get_parent().add_child(d)
	d.global_transform = gt
	d.play_death((global_position - from).normalized())
	_fallen = d
	_fall_v = 0.0
	_runaway = true
	_flee_t = 18.0
	get_tree().create_timer(140.0).timeout.connect(func() -> void:
		if is_instance_valid(d):
			d.queue_free())
	if randf() < 0.6:
		Sfx.play_3d("hurt", gt.origin + Vector3(0, 1, 0), -2.0, 0.3)
	if by_player:
		Game.player_killed_npc.emit(self, "civilian")
		Game.add_honor(-12)
		Game.add_wanted(50, "Assassinato")


func _on_gunshot(pos: Vector3, by_player: bool) -> void:
	if _done:
		return
	if by_player and pos.distance_to(global_position) < 60.0:
		_flee_t = randf_range(8.0, 13.0)


# ------------------------------------------------------------ movimento
func _target_speed() -> float:
	var p0 := sample(s)
	if _runaway:
		return RUN if _flee_t > 0.0 else 0.0
	if _flee_t > 0.0:
		return RUN * 0.85
	var vil: Vector2 = Terrain.SITES["village"]
	var in_town := p0.x > TOWN.x - 10.0 and p0.x < TOWN.y + 10.0
	var in_village := Vector2(p0.x, p0.z).distance_to(vil) < 70.0
	var v := WALK if in_town or in_village else TROT
	# curvas fechadas (volta nas pontas) devagar
	var d0 := (sample(s + 2.0) - p0).normalized()
	var d1 := (sample(s + 12.0) - sample(s + 10.0)).normalized()
	if d0.dot(d1) < 0.85:
		v = minf(v, WALK * 0.9)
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


## Velocidade máxima por causa de alguém na frente da parelha.
func _scan_blocked(dir: Vector3) -> float:
	if _runaway:
		return 99.0
	var limit := 99.0
	var front := sample(s + WagonModel.WB + TEAM_D + 1.0)
	var p: Node3D = Game.player
	if p:
		var to := p.global_position - front
		to.y = 0.0
		var d := to.length()
		var lat := (to - dir * to.dot(dir)).length()
		if d < 7.0 and to.dot(dir) > 0.0 and lat < 1.9:
			limit = 0.0 if d < 4.5 else WALK * 0.5
			if d < 4.5 and _say_cd <= 0.0 and model.driver and Dialogues.inst:
				_say_cd = 20.0
				var ri := randi() % Dialogues.RIDER_TO_PLAYER.size()
				Dialogues.inst.voiced(model.driver, display_name, "rider_%d" % (ri % 4), Dialogues.RIDER_TO_PLAYER[ri], false)
	for n in get_tree().get_nodes_in_group("npcs"):
		var to := (n as Node3D).global_position - front
		to.y = 0.0
		var d := to.length()
		var lat := (to - dir * to.dot(dir)).length()
		if d < 5.0 and to.dot(dir) > 0.0 and lat < 1.6 and n.get("state") != "dead":
			limit = minf(limit, 0.0 if d < 3.5 else WALK * 0.5)
	for g: String in ["riders", "wagons"]:
		for r in get_tree().get_nodes_in_group(g):
			if r == self:
				continue
			var rn := r as Node3D
			var to := rn.global_position - front
			to.y = 0.0
			var d := to.length()
			var hd := -(rn.global_transform.basis.z)
			if g == "riders":
				var hm: Node3D = r.get("horse")
				if hm:
					hd = -hm.global_transform.basis.z
			else:
				hd = (WagonNPC.sample(float(r.get("s")) + 2.0) - WagonNPC.sample(float(r.get("s")))).normalized()
			var lat := (to - dir * to.dot(dir)).length()
			if d < 11.0 and to.dot(dir) > 0.0 and lat < 2.2 and hd.dot(dir) > 0.3:
				var rs: float = float(r.get("speed"))
				limit = minf(limit, maxf(rs - 0.3, 0.0) if d < 7.0 else rs + 0.4)
	return limit


func _physics_process(delta: float) -> void:
	if route.is_empty():
		return
	if _fallen:
		_fall_v += 14.0 * delta
		var gp := _fallen.global_position
		var gy: float = Game.terrain.get_height(gp.x, gp.z) if Game.terrain else gp.y - 10.0
		gp.y = maxf(gp.y - _fall_v * delta, gy)
		_fallen.global_position = gp
		if gp.y <= gy:
			_fallen = null
	if _done:
		return
	_say_cd -= delta
	_flee_t -= delta
	var p: Node3D = Game.player
	var far := p != null and p.global_position.distance_to(global_position) > 260.0
	var dir := (sample(s + 1.5) - sample(s)).normalized()
	var target := _target_speed()
	if not far:
		target = minf(target, _blocked(dir))
	var acc := 1.6 if target > speed else 3.0
	speed = move_toward(speed, target, acc * delta)
	s += speed * delta
	_place(delta, far)
	# som: rodando e cascos
	var audible := not far and speed > 0.2
	if audible and not _snd.playing and _snd.stream:
		_snd.play(randf() * 3.0)
	elif not audible and _snd.playing:
		_snd.stop()
	if audible:
		_snd.pitch_scale = clampf(0.75 + speed * 0.09, 0.75, 1.35)
		_snd.volume_db = lerpf(-14.0, -4.0, clampf(speed / RUN, 0.0, 1.0))
		_step_t += delta * speed * 0.55
		if _step_t > 1.0:
			_step_t = 0.0
			Sfx.play_3d("hoof", _shape_team.global_position, -13.0 + minf(speed, 8.0), 0.12, 100.0)
	if _runaway and speed < 0.05 and _flee_t <= 0.0:
		# a parelha cansou e parou sem cocheiro: fica ali um tempo e some
		_done = true
		for h in model.horses:
			h.speed = 0.0
		get_tree().create_timer(90.0).timeout.connect(func() -> void:
			if is_instance_valid(self):
				queue_free())


func _place(delta: float, cheap := false) -> void:
	var rear := sample(s)
	var front := sample(s + WagonModel.WB)
	var team := sample(s + WagonModel.WB + TEAM_D)
	var tdir := sample(s + WagonModel.WB + TEAM_D + 1.0) - sample(s + WagonModel.WB + TEAM_D - 1.0)
	var t: Terrain = Game.terrain
	if t:
		rear.y = t.get_height(rear.x, rear.z)
		front.y = t.get_height(front.x, front.z)
		team.y = t.get_height(team.x, team.z)
	global_position = rear
	if cheap:
		visible = false
		return
	visible = true
	model.pose(rear, front, team, tdir, speed, delta)
	# colisão acompanha o leito e a parelha
	var bt := model.body.global_transform
	_shape_body.global_transform = Transform3D(bt.basis, bt * Vector3(0, 1.0 if covered else 0.95, -1.1))
	var yaw := atan2(-tdir.x, -tdir.z)
	_shape_team.global_transform = Transform3D(Basis(Vector3.UP, yaw), team + Vector3(0, 1.2, 0))
	if model.driver:
		var pl: Node3D = Game.player
		if pl and pl.global_position.distance_squared_to(global_position) < 144.0:
			model.driver.look_target = pl.global_position + Vector3(0, 1.6, 0)
		else:
			model.driver.look_target = Vector3.INF
