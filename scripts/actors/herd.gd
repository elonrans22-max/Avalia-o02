class_name Herd
extends Node3D
## Manada: guarda os limites do pasto, o bebedouro e o cocho, mantém as reses
## juntas sem se trombarem, espalha o susto (uma dispara, as outras vão
## atrás) e o mugido (uma chama, outras respondem; a mãe responde ao bezerro).

var cows: Array[Cow] = []
var rect := Rect2()              # pasto cercado (x, z); vazio = campo aberto
var center := Vector3.ZERO
var radius := 40.0               # campo aberto: raio em volta do centro
var waters: Array[Vector3] = []
var feeders: Array[Vector3] = []
var always_on := false           # prévia: anda mesmo sem o jogo ter começado
var _com := Vector3.ZERO
var _com_t := 0.0


## Cria as reses: lista de [raça, sexo, variante, chifres].
func spawn(list: Array, rng: RandomNumberGenerator) -> void:
	var last_cow: Cow = null
	for e: Array in list:
		var c := Cow.new()
		var p := pick_spot(center, rng)
		if e[1] == "calf" and last_cow:
			p = last_cow.position + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2))
		c.setup(self, e[0], e[1], e[2], e[3])
		c.rotation.y = rng.randf() * TAU
		add_child(c)
		var gy: float = Game.terrain.get_height(p.x, p.z) if Game.terrain else 0.0
		c.global_position = Vector3(p.x, gy + 0.05, p.z)
		if e[1] == "calf":
			c.mother = last_cow
		elif e[1] == "cow":
			last_cow = c
		cows.append(c)
	_com = center


func _process(delta: float) -> void:
	_com_t -= delta
	if _com_t <= 0.0:
		_com_t = 1.0
		var s := Vector3.ZERO
		var n := 0
		for c in cows:
			if is_instance_valid(c) and c.state != "dead":
				s += c.global_position
				n += 1
		if n > 0:
			_com = s / float(n)


func center_of_mass() -> Vector3:
	return _com


func inside(p: Vector3, margin := 0.0) -> bool:
	if rect.size != Vector2.ZERO:
		return p.x > rect.position.x + margin and p.x < rect.end.x - margin and p.z > rect.position.y + margin and p.z < rect.end.y - margin
	return Vector2(p.x - center.x, p.z - center.z).length() < radius - margin


## Um lugar para pastar: perto do rebanho, dentro do pasto.
func pick_spot(from: Vector3, rng: RandomNumberGenerator = null) -> Vector3:
	for i in 12:
		var a := (rng.randf() if rng else randf()) * TAU
		var d := (rng.randf_range(3.0, 16.0) if rng else randf_range(3.0, 16.0))
		var base := _com if (rng == null and i < 8) else center
		var p := base + Vector3(cos(a) * d, 0, sin(a) * d)
		if i >= 6:
			p = center + Vector3(cos(a), 0, sin(a)) * d * 0.6
		if inside(p, 3.0):
			return p
	return center


func nearest(list: Array[Vector3], p: Vector3) -> Vector3:
	var best := p
	var bd := 1e9
	for q in list:
		var d := q.distance_squared_to(p)
		if d < bd:
			bd = d
			best = q
	return best


## Corrige o rumo: afasta das vizinhas muito perto e da cerca.
func steer(c: Cow, desired: float) -> float:
	var dir := Vector3(-sin(desired), 0, -cos(desired))
	var push := Vector3.ZERO
	var p := c.global_position
	for o in cows:
		if o == c or not is_instance_valid(o) or o.state == "dead":
			continue
		var d := p - o.global_position
		d.y = 0
		var l := d.length()
		var min_d := 2.2 * (c.model.size + o.model.size) * 0.5
		if c.mother == o:
			min_d = 0.9
		if l < min_d and l > 0.01:
			push += d / l * (min_d - l) / min_d
	# cerca / limite do campo
	var ahead := p + dir * 3.0
	if not inside(ahead, 2.0):
		var to_c := center - p
		to_c.y = 0
		push += to_c.normalized() * 1.4
	if not inside(p, 0.5):
		var to_c2 := center - p
		to_c2.y = 0
		push += to_c2.normalized() * 3.0
	var v := dir + push
	if v.length_squared() < 1e-4:
		return desired
	return atan2(-v.x, -v.z)


## Uma rês se assustou: as outras perto disparam também.
func alarm(pos: Vector3, victim: Cow) -> void:
	for o in cows:
		if is_instance_valid(o) and o != victim and o.global_position.distance_to(pos) < 90.0:
			o.startle(pos, 1.0)


## Uma rês mugiu: umas respondem, a mãe responde ao bezerro e o bezerro à mãe.
func heard_moo(c: Cow) -> void:
	for o in cows:
		if o == c or not is_instance_valid(o) or o.state == "dead":
			continue
		var d := o.global_position.distance_to(c.global_position)
		if d > 110.0:
			continue
		var family := (o == c.mother) or (o.mother == c)
		if family:
			o.answer_after(randf_range(0.8, 2.2))
		elif randf() < 0.22:
			o.answer_after(randf_range(1.5, 5.0))
