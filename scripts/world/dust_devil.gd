class_name DustDevil
extends Node3D
## Redemoinho de poeira: coluna de grãos e nuvenzinhas subindo em espiral,
## mais larga no alto, que anda com o vento, cresce, se mantém e se desfaz.
## As partículas são calculadas na CPU num MultiMesh (poucas dezenas), o que
## dá controle total da espiral. Arrasta as macegas (tumbleweeds) próximas.

const N := 100
const SKIRT := 18

var terrain: Terrain
var life := 30.0
var vel := Vector3.ZERO
var strength := 0.0
var height := 14.0
var move := true

var _age := 0.0
var _mm: MultiMesh
var _h := PackedFloat32Array()
var _a := PackedFloat32Array()
var _s := PackedFloat32Array()
var _snd: AudioStreamPlayer3D
var _wander := 0.0
var _mat: StandardMaterial3D

static var _tex: GradientTexture2D


func _ready() -> void:
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.instance_count = N
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_mm.mesh = q
	if _tex == null:
		_tex = GradientTexture2D.new()
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.add_point(0.45, Color(1, 1, 1, 0.45))
		g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
		_tex.gradient = g
		_tex.fill = GradientTexture2D.FILL_RADIAL
		_tex.fill_from = Vector2(0.5, 0.5)
		_tex.fill_to = Vector2(1.0, 0.5)
		_tex.width = 64
		_tex.height = 64
	_mat = StandardMaterial3D.new()
	_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_mat.billboard_keep_scale = true
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.vertex_color_use_as_albedo = true
	_mat.albedo_texture = _tex
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	mmi.material_override = _mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-10, -2, -10), Vector3(20, height + 8, 20))
	add_child(mmi)
	for i in N:
		_h.append(randf())
		_a.append(randf() * TAU)
		_s.append(randf_range(0.6, 1.4))
	_wander = randf() * TAU
	_snd = AudioStreamPlayer3D.new()
	_snd.position = Vector3(0, 1.5, 0)
	_snd.unit_size = 10.0
	_snd.max_distance = 120.0
	_snd.volume_db = -40.0
	add_child(_snd)
	if Sfx.streams.has("dust_loop"):
		_snd.stream = Sfx.streams["dust_loop"]
		_snd.play()


func _process(delta: float) -> void:
	_age += delta
	# cresce, mantém e desfaz
	strength = clampf(minf(_age / 4.0, (life - _age) / 5.0), 0.0, 1.0)
	if _age >= life:
		queue_free()
		return
	# anda com o vento, serpenteando
	_wander += delta * 0.4
	var wd := Game.wind_dir
	var side := Vector3(-wd.z, 0, wd.x)
	vel = wd * (3.0 + 2.5 * Game.wind_gust) + side * sin(_wander) * 2.0
	var p := global_position + (vel * delta if move else Vector3.ZERO)
	if terrain:
		p.y = terrain.get_height(p.x, p.z)
	global_position = p
	_snd.volume_db = linear_to_db(maxf(strength, 0.001)) - 2.0
	# espiral: sobe girando, o raio abre com a altura
	var spin := 3.2
	for i in N:
		if i < SKIRT:
			# saia de poeira rente ao chão, girando rápido em volta da base
			_a[i] += delta * spin * 1.6 / _s[i]
			var rr := (1.0 + 2.2 * _s[i] + 0.4 * sin(_age * 1.7 + i)) * (0.4 + 0.6 * strength)
			var sp := Vector3(cos(_a[i]) * rr, 0.25 + 0.4 * _s[i], sin(_a[i]) * rr)
			_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * (1.2 + 1.3 * _s[i])), sp))
			_mm.set_instance_color(i, Color(0.74, 0.6, 0.43, 0.22 * strength))
			continue
		var h := _h[i] + delta * (0.09 + 0.05 * _s[i])
		var a := _a[i] + delta * spin * (1.4 - h * 0.6) * _s[i]
		if h > 1.0:
			h = 0.0
			a = randf() * TAU
		_h[i] = h
		_a[i] = a
		var y := h * height * (0.6 + 0.4 * strength)
		var r := (0.35 + h * h * 3.6 + 0.3 * sin(_age * 2.0 + i)) * (0.5 + 0.5 * strength)
		# a coluna inclina um pouco para onde o vento sopra
		var lean := wd * h * h * 2.5
		var pos := Vector3(cos(a) * r, y, sin(a) * r) + lean
		var size := (0.6 + h * 2.8) * _s[i]
		_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * size), pos))
		var fade := sin(h * PI) * strength
		var tint := 0.82 + 0.12 * _s[i]
		_mm.set_instance_color(i, Color(0.78 * tint, 0.64 * tint, 0.46 * tint, 0.38 * fade))


## Empurra corpos leves (macegas) que estão perto: gira em volta e levanta.
func push(rb: RigidBody3D) -> void:
	var d := rb.global_position - global_position
	d.y = 0.0
	var L := d.length()
	if L > 7.0 or L < 0.05:
		return
	var k := (1.0 - L / 7.0) * strength
	var tang := Vector3(-d.z, 0, d.x) / L
	rb.apply_central_force((tang * 9.0 - d / L * 3.0 + Vector3.UP * 7.0) * k)
