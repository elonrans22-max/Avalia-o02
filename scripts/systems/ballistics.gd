class_name Ballistics
extends Node
## Simulação de projéteis: cada bala sai do cano com a velocidade da arma,
## cai pela gravidade, perde velocidade com o arrasto do ar e é testada contra
## o mundo a cada passo de física (por segmento, então não atravessa nada).
## As miras são "zeradas" a uma distância (o cano aponta um pouco para cima),
## como numa arma de verdade: mais perto a bala passa um pouco alta, mais
## longe ela cai. Balas que raspam numa superfície dura podem ricochetear.
## Quem está perto da trajetória ouve o estalo da bala passando.

const G := 9.81
const MAX_LIFE := 3.0

static var inst: Ballistics

class Bullet:
	var pos: Vector3
	var vel: Vector3
	var dmg := 10.0
	var drag := 0.0004
	var shooter: Node
	var mask := 1
	var exclude: Array[RID] = []
	var life := MAX_LIFE
	var whizzed := false
	var ricochets := 0
	var tracer: MeshInstance3D

var bullets: Array[Bullet] = []
var _tracer_mat: StandardMaterial3D
var _tracer_mesh: BoxMesh
var _pool: Array[MeshInstance3D] = []


func _ready() -> void:
	inst = self
	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_mat.albedo_color = Color(1.0, 0.88, 0.6, 0.35)
	_tracer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tracer_mat.emission_enabled = true
	_tracer_mat.emission = Color(1.0, 0.75, 0.4)
	_tracer_mat.emission_energy_multiplier = 2.0
	_tracer_mesh = BoxMesh.new()
	_tracer_mesh.size = Vector3(0.008, 0.008, 1.0)


## Dispara uma bala de `from` em direção a `target`.
## speed em m/s; zero = distância em que a bala cruza a linha de mira.
static func fire(from: Vector3, target: Vector3, speed: float, dmg: float, shooter: Node, zero := 25.0, mask := 1 | 4 | 8 | 16, exclude: Array[RID] = []) -> void:
	if inst == null:
		return
	var b := Bullet.new()
	var dir := (target - from).normalized()
	# compensação da queda na distância de zeragem
	var t0 := zero / speed
	var lift := 0.5 * G * t0 * t0 / zero
	var flat := Vector3(dir.x, 0, dir.z).length()
	b.vel = (dir + Vector3.UP * lift * flat).normalized() * speed
	b.pos = from
	b.dmg = dmg
	b.shooter = shooter
	b.mask = mask
	b.exclude = exclude
	b.tracer = inst._get_tracer()
	inst.bullets.append(b)


func _get_tracer() -> MeshInstance3D:
	var mi: MeshInstance3D
	if _pool.is_empty():
		mi = MeshInstance3D.new()
		mi.mesh = _tracer_mesh
		mi.material_override = _tracer_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	else:
		mi = _pool.pop_back()
	mi.visible = false
	return mi


func _release(b: Bullet) -> void:
	if b.tracer:
		b.tracer.visible = false
		_pool.append(b.tracer)
		b.tracer = null


func _physics_process(delta: float) -> void:
	if bullets.is_empty():
		return
	var space := get_viewport().world_3d.direct_space_state if get_viewport() else null
	if space == null:
		return
	var listener := Vector3.INF
	var p: Node3D = Game.player
	if p:
		listener = p.global_position + Vector3(0, 1.6, 0)
	for i in range(bullets.size() - 1, -1, -1):
		var b := bullets[i]
		b.life -= delta
		var spd := b.vel.length()
		b.vel += Vector3.DOWN * G * delta
		b.vel -= b.vel * minf(b.drag * spd * delta, 0.5)
		var np := b.pos + b.vel * delta
		var q := PhysicsRayQueryParameters3D.create(b.pos, np, b.mask)
		q.exclude = b.exclude
		var hit := space.intersect_ray(q)
		var end := np if hit.is_empty() else (hit["position"] as Vector3)
		_near_miss(b, b.pos, end, listener)
		_draw(b, b.pos, end)
		if not hit.is_empty():
			if _on_hit(b, hit):
				_release(b)
				bullets.remove_at(i)
				continue
		else:
			b.pos = np
		if b.life <= 0.0 or b.pos.y < -50.0:
			_release(b)
			bullets.remove_at(i)


func _draw(b: Bullet, a: Vector3, c: Vector3) -> void:
	var t := b.tracer
	if t == null:
		return
	var L := a.distance_to(c)
	if L < 0.05:
		t.visible = false
		return
	var dir := (c - a) / L
	var len := minf(L, 5.0)
	t.visible = true
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	t.global_transform = Transform3D(Basis.looking_at(dir, up).scaled(Vector3(1, 1, len)), c - dir * len * 0.5)


func _near_miss(b: Bullet, a: Vector3, c: Vector3, listener: Vector3) -> void:
	if b.whizzed or listener == Vector3.INF or b.shooter == Game.player:
		return
	var ab := c - a
	var L2 := ab.length_squared()
	if L2 < 1e-6:
		return
	var t := clampf((listener - a).dot(ab) / L2, 0.0, 1.0)
	var cp := a + ab * t
	var d := cp.distance_to(listener)
	if d < 3.0 and d > 0.25:
		b.whizzed = true
		Sfx.play_3d("whiz", cp, -2.0 - d * 2.0, 0.15, 30.0)


## Retorna true se a bala parou.
func _on_hit(b: Bullet, hit: Dictionary) -> bool:
	var col: Object = hit["collider"]
	var pos: Vector3 = hit["position"]
	var nrm: Vector3 = hit["normal"]
	var target := _damage_target(col)
	if target and target != b.shooter:
		var mult := 1.0
		if b.shooter == Game.player and target.has_method("is_headshot") and target.call("is_headshot", pos):
			mult = 3.0
		var from := (b.shooter as Node3D).global_position if b.shooter is Node3D and is_instance_valid(b.shooter) else pos - b.vel.normalized() * 10.0
		target.call("take_damage", b.dmg * mult, from, pos, b.shooter)
		Fx.impact(pos, nrm, true)
		if is_instance_valid(b.shooter) and b.shooter.has_method("on_bullet_hit"):
			b.shooter.call("on_bullet_hit", target, mult > 1.0)
		return true
	# superfície: rasante em coisa dura ricocheteia
	var dir := b.vel.normalized()
	var graze := -dir.dot(nrm)
	if b.ricochets == 0 and graze < 0.3 and randf() < 0.7:
		b.ricochets += 1
		b.vel = (dir - 2.0 * dir.dot(nrm) * nrm + Vector3(randf_range(-0.15, 0.15), randf_range(0.0, 0.2), randf_range(-0.15, 0.15))).normalized() * b.vel.length() * 0.45
		b.pos = pos + nrm * 0.02
		b.dmg *= 0.4
		b.exclude = []
		Fx.smoke(pos + nrm * 0.05, 0.15, Color(0.75, 0.62, 0.45, 0.6))
		Sfx.play_3d("ricochet", pos, -4.0, 0.2, 120.0)
		return false
	Fx.impact(pos, nrm, false)
	return true


static func _damage_target(col: Object) -> Node:
	var n := col as Node
	while n:
		if n.has_method("take_damage"):
			return n
		n = n.get_parent()
	return null
