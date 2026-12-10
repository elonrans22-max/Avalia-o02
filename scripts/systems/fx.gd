class_name Fx
extends RefCounted
## Efeitos visuais rápidos: traçante de bala, clarão do cano, poeira/sangue no impacto.

static var _tracer_mat: StandardMaterial3D
static var _flash_mat: StandardMaterial3D
static var _puff_mat: StandardMaterial3D


static func _root() -> Node:
	return Engine.get_main_loop().current_scene


static func tracer(from: Vector3, to: Vector3) -> void:
	if _tracer_mat == null:
		_tracer_mat = StandardMaterial3D.new()
		_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tracer_mat.albedo_color = Color(1.0, 0.85, 0.5, 0.8)
		_tracer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_tracer_mat.emission_enabled = true
		_tracer_mat.emission = Color(1.0, 0.7, 0.3)
		_tracer_mat.emission_energy_multiplier = 4.0
	var L := from.distance_to(to)
	if L < 0.5:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.015, 0.015, minf(L, 6.0))
	mi.mesh = bm
	mi.material_override = _tracer_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root().add_child(mi)
	var dir := (to - from).normalized()
	mi.global_position = from + dir * minf(L, 6.0) * 0.5
	mi.look_at(mi.global_position + dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position", to - dir * minf(L, 6.0) * 0.5, clampf(L / 600.0, 0.02, 0.25))
	tw.tween_callback(mi.queue_free)


static func muzzle(pos: Vector3, dir: Vector3) -> void:
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.albedo_color = Color(1.0, 0.8, 0.4)
		_flash_mat.emission_enabled = true
		_flash_mat.emission = Color(1.0, 0.65, 0.25)
		_flash_mat.emission_energy_multiplier = 8.0
		_flash_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var n := Node3D.new()
	_root().add_child(n)
	n.global_position = pos + dir * 0.1
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.35, 0.35)
	q.mesh = qm
	q.material_override = _flash_mat
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(q)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.7, 0.35)
	l.light_energy = 4.0
	l.omni_range = 7.0
	n.add_child(l)
	var tw := n.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.07)
	tw.parallel().tween_property(q, "scale", Vector3.ONE * 0.2, 0.07)
	tw.tween_callback(n.queue_free)
	smoke(pos + dir * 0.2, 0.25, Color(0.8, 0.78, 0.74, 0.35))


static func smoke(pos: Vector3, size: float, color: Color) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 8
	p.lifetime = 1.2
	p.explosiveness = 0.9
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.0
	p.gravity = Vector3(0.4, 0.4, 0)
	p.scale_amount_min = size
	p.scale_amount_max = size * 2.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 1.5))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, color)
	grad.set_color(1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = grad
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	if _puff_mat == null:
		_puff_mat = StandardMaterial3D.new()
		_puff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_puff_mat.vertex_color_use_as_albedo = true
		_puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var gt := GradientTexture2D.new()
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		_puff_mat.albedo_texture = gt
	qm.material = _puff_mat
	p.mesh = qm
	_root().add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)


## Baforada de fumaça de cigarro ou cachimbo: fiapo azulado que sai da boca
## para a frente e sobe se abrindo.
static func smoke_puff(pos: Vector3, vel: Vector3) -> void:
	smoke(pos, 0.04, Color(0.82, 0.84, 0.88, 0.35))
	var last := _root().get_child(_root().get_child_count() - 1) as CPUParticles3D
	if last:
		last.amount = 10
		last.lifetime = 2.2
		last.explosiveness = 0.55
		last.direction = vel.normalized()
		last.spread = 18.0
		last.initial_velocity_min = vel.length() * 0.6
		last.initial_velocity_max = vel.length()
		last.gravity = Vector3(0, 0.12, 0)
		last.damping_min = 0.6
		last.damping_max = 1.0


static func impact(pos: Vector3, normal: Vector3, blood: bool) -> void:
	if blood:
		smoke(pos, 0.12, Color(0.45, 0.02, 0.01, 0.9))
	else:
		smoke(pos + normal * 0.05, 0.3, Color(0.75, 0.62, 0.45, 0.7))
