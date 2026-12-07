class_name Weather
extends Node3D
## Clima dinâmico do vale: céu limpo na maior parte do tempo, às vezes nuvens
## carregadas, chuva de verão, tempestade com raios e trovões, ou uma
## tempestade de areia que fecha o horizonte. O clima muda sozinho a cada
## poucas horas do jogo, com transições suaves. Dentro dos prédios a chuva
## some (só se ouve no telhado).

const KINDS := ["clear", "cloudy", "rain", "storm", "dust"]
const CHANCE := [0.52, 0.17, 0.12, 0.07, 0.12]

var kind := "clear"
var _left := 2.5             # horas de jogo até a próxima mudança
var _last_hr := -1.0
var _rain: GPUParticles3D
var _splash: GPUParticles3D
var _sand: GPUParticles3D
var _flash: DirectionalLight3D
var _rain_snd: AudioStreamPlayer
var _roof_snd: AudioStreamPlayer
var _bolt_cd := 8.0
var _flash_t := 0.0
var _thunder_q: Array = []   # [tempo restante, posição]


func _ready() -> void:
	_rain = _make_rain()
	add_child(_rain)
	_splash = _make_splash()
	add_child(_splash)
	_sand = _make_sand()
	add_child(_sand)
	_flash = DirectionalLight3D.new()
	_flash.light_color = Color(0.8, 0.85, 1.0)
	_flash.light_energy = 0.0
	_flash.shadow_enabled = false
	_flash.rotation = Vector3(-1.1, 0.4, 0)
	add_child(_flash)
	_rain_snd = AudioStreamPlayer.new()
	_rain_snd.volume_db = -80.0
	add_child(_rain_snd)
	_roof_snd = AudioStreamPlayer.new()
	_roof_snd.volume_db = -80.0
	add_child(_roof_snd)


## Muda o clima já (usado pelos testes: --weather=storm).
func force(k: String) -> void:
	kind = k
	Game.weather = k
	_left = 4.0
	var t := _targets()
	Game.overcast = t[0]
	Game.rain = t[1]
	Game.dust_storm = t[2]
	Game.weather_wind = t[3]


func _targets() -> Array:
	match kind:
		"cloudy": return [0.55, 0.0, 0.0, 0.05]
		"rain": return [0.8, 0.6, 0.0, 0.1]
		"storm": return [1.0, 1.0, 0.0, 0.3]
		"dust": return [0.15, 0.0, 1.0, 0.55]
	return [0.0, 0.0, 0.0, 0.0]


func _pick() -> String:
	var r := randf()
	for i in KINDS.size():
		r -= CHANCE[i]
		if r <= 0.0:
			return KINDS[i]
	return "clear"


func _process(delta: float) -> void:
	var hr: float = Game.time_of_day
	if _last_hr >= 0.0 and Game.started:
		var dh := hr - _last_hr
		if dh < 0.0:
			dh += 24.0
		_left -= dh
		if _left <= 0.0:
			var nk := _pick()
			# depois de chuva ou areia o céu volta a abrir
			if kind != "clear" and randf() < 0.5:
				nk = "clear"
			kind = nk
			Game.weather = nk
			_left = randf_range(2.0, 5.0)
			if nk == "storm" or nk == "dust":
				_left = randf_range(1.0, 2.0)
	_last_hr = hr
	# transição suave (alguns minutos reais)
	var t := _targets()
	var k := delta * 0.05
	Game.overcast = move_toward(Game.overcast, t[0], k)
	Game.rain = move_toward(Game.rain, t[1] if Game.overcast > 0.6 else 0.0, k)
	Game.dust_storm = move_toward(Game.dust_storm, t[2], k * 0.8)
	Game.weather_wind = move_toward(Game.weather_wind, t[3], k)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	var indoor: float = Sfx.indoor
	# chuva caindo em volta da câmera (some dentro de casa)
	var rain_on := Game.rain > 0.02 and indoor < 0.5
	_rain.emitting = rain_on
	_splash.emitting = rain_on
	if rain_on:
		_rain.global_position = cp + Vector3(0, 14.0, 0) + Game.wind_dir * 3.0
		_rain.amount_ratio = Game.rain
		var gy: float = Game.terrain.get_height(cp.x, cp.z) if Game.terrain else cp.y - 1.6
		_splash.global_position = Vector3(cp.x, gy + 0.05, cp.z)
		_splash.amount_ratio = Game.rain
	_sand.emitting = Game.dust_storm > 0.05 and indoor < 0.5
	if _sand.emitting:
		_sand.global_position = cp - Game.wind_dir * 18.0
		_sand.amount_ratio = Game.dust_storm
	_sounds(indoor)
	_lightning(delta, cp)


func _sounds(indoor: float) -> void:
	if Game.rain > 0.01 and Game.started:
		if not _rain_snd.playing and Sfx.streams.has("rain_loop"):
			_rain_snd.stream = Sfx.streams["rain_loop"]
			_rain_snd.play()
		if not _roof_snd.playing and Sfx.streams.has("rain_roof_loop"):
			_roof_snd.stream = Sfx.streams["rain_roof_loop"]
			_roof_snd.play()
		var v := linear_to_db(maxf(Game.rain, 0.001))
		_rain_snd.volume_db = v - 6.0 - 20.0 * indoor
		_roof_snd.volume_db = v - 4.0 - 30.0 * (1.0 - indoor)
	else:
		_rain_snd.stop()
		_roof_snd.stop()


## Tempestade: clarões e trovões (o som chega depois, conforme a distância).
func _lightning(delta: float, cp: Vector3) -> void:
	_flash_t -= delta
	_flash.light_energy = maxf(0.0, _flash_t) * 18.0 * (1.0 if _flash_t > 0.12 or randf() < 0.5 else 0.3)
	Game.lightning = _flash.light_energy
	for i in range(_thunder_q.size() - 1, -1, -1):
		var e: Array = _thunder_q[i]
		e[0] = float(e[0]) - delta
		if float(e[0]) <= 0.0:
			Sfx.play_3d("thunder", e[1], 10.0, 0.15, 3000.0)
			_thunder_q.remove_at(i)
	if Game.rain < 0.85 or kind != "storm":
		return
	_bolt_cd -= delta
	if _bolt_cd <= 0.0:
		_bolt_cd = randf_range(7.0, 20.0)
		var dist := randf_range(300.0, 1600.0)
		var a := randf() * TAU
		var at := cp + Vector3(cos(a), 0, sin(a)) * dist + Vector3(0, 80, 0)
		_flash_t = 0.22 if dist < 900.0 else 0.12
		_flash.rotation = Vector3(-randf_range(0.6, 1.2), -a + PI * 0.5, 0)
		# o som viaja a 340 m/s; toca mais perto para ser ouvido
		_thunder_q.append([dist / 340.0, cp + (at - cp).normalized() * 120.0])


# ------------------------------------------------------------ partículas
func _make_rain() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 6000
	p.lifetime = 1.0
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 40, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22, 1, 22)
	pm.direction = Vector3(0.08, -1, 0.03)
	pm.spread = 2.0
	pm.initial_velocity_min = 16.0
	pm.initial_velocity_max = 20.0
	pm.gravity = Vector3(0, -9.8, 0)
	pm.particle_flag_align_y = true
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.022, 0.7)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.78, 0.82, 0.9, 0.38)
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _make_splash() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 900
	p.lifetime = 0.25
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 10, 40))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(14, 0.05, 14)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.4
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.8, 0.82, 0.86, 0.35)
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Tempestade de areia: nuvens grandes de poeira varrendo o chão.
func _make_sand() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 260
	p.lifetime = 5.0
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-70, -20, -70), Vector3(140, 40, 140))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(35, 4, 35)
	pm.direction = Game.wind_dir
	pm.spread = 15.0
	pm.initial_velocity_min = 7.0
	pm.initial_velocity_max = 12.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 4.0
	pm.scale_max = 9.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 2.0
	pm.turbulence_noise_scale = 6.0
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.2, Color(1, 1, 1, 1))
	fade.add_point(0.8, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.78, 0.6, 0.42, 0.22)
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = gt
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
