class_name SkyCycle
extends Node3D
## Ciclo de dia e noite: sol, lua, céu procedural, neblina, luzes da cidade e
## preset de qualidade gráfica.

var env: Environment
var world_env: WorldEnvironment
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var sky_mat: ShaderMaterial
var _update_timer := 0.0
var _cloud := 0.0
var night_factor := 0.0
var _flick_t := 0.0


func _ready() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("cloud_tex", MF.cloud_tex())
	# céu fotografado do amanhecer (HDRI do ambientCG, CC0)
	sky_mat.set_shader_parameter("hdri_tex", load("res://textures/sky/MorningSkyHDRI008B_1K_HDR.exr"))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL

	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 7.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_density = 0.00045
	env.fog_sky_affect = 0.15
	env.fog_sun_scatter = 0.35
	env.fog_aerial_perspective = 0.55
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.14
	env.adjustment_contrast = 1.06
	env.volumetric_fog_density = 0.0011
	env.volumetric_fog_albedo = Color(0.95, 0.82, 0.65)
	env.volumetric_fog_anisotropy = 0.7
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_length = 120.0
	env.volumetric_fog_sky_affect = 0.0
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.6
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 260.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.light_angular_distance = 0.6
	add_child(sun)

	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.55, 0.65, 0.95)
	moon.light_energy = 0.0
	moon.shadow_enabled = false
	moon.directional_shadow_max_distance = 120.0
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(moon)

	Game.quality_changed.connect(apply_quality)
	apply_quality(Game.quality)
	_update(true)


func apply_quality(q: int) -> void:
	env.ssao_enabled = q >= 1
	env.ssil_enabled = q >= 2
	env.volumetric_fog_enabled = q >= 2
	env.sdfgi_enabled = q >= 3
	env.sdfgi_use_occlusion = true
	env.sdfgi_cascades = 4
	env.glow_enabled = q >= 1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = [90.0, 160.0, 260.0, 400.0][q]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 8192, 8192][q], true)
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q < 3 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = q >= 3
	vp.scaling_3d_scale = [0.75, 0.9, 1.0, 1.0][q]
	if Game.terrain:
		Game.terrain.set_lod_distance([280.0, 380.0, 480.0, 640.0][q])
	get_tree().call_group("quality_aware", "apply_quality", q)


var _flick_lights: Array[Node] = []
var _flick_scan := 0.0


func _process(delta: float) -> void:
	# chamas tremulando (forja, velas)
	_flick_t += delta
	if _flick_t > 0.06:
		_flick_t = 0.0
		if _flick_scan <= 0.0:
			_flick_scan = 5.0
			_flick_lights.clear()
			for l in get_tree().get_nodes_in_group("interior_lights"):
				if l.has_meta("flicker"):
					_flick_lights.append(l)
		_flick_scan -= 0.06
		for l in _flick_lights:
			if not is_instance_valid(l):
				continue
			var il := l as Light3D
			if il.visible:
				il.light_energy = float(il.get_meta("night_energy", 1.0)) * randf_range(0.75, 1.1)
	sky_mat.set_shader_parameter("flash", Game.lightning * 0.06)
	_update_timer -= delta
	_cloud += delta * (0.0015 + 0.004 * Game.overcast)
	if _update_timer <= 0.0:
		_update_timer = 0.25
		_update(false)


func sun_direction() -> Vector3:
	var t := Game.time_of_day
	# dia mais longo (nascer 5:30, pôr do sol 19:30) para aproveitar a "hora dourada"
	var a := (t - 5.5) / 14.0 * PI
	return Vector3(cos(a), sin(a), 0.32).normalized()


func _update(_force: bool) -> void:
	var sd := sun_direction()
	var md := -sd
	md.z = -md.z
	md = md.normalized()
	var el := sd.y
	sun.transform.basis = Basis.looking_at(-sd, Vector3.UP)
	moon.transform.basis = Basis.looking_at(-md, Vector3.UP)

	var day_k := smoothstep(-0.06, 0.25, el)
	var low_k := 1.0 - smoothstep(0.02, 0.45, el)
	night_factor = 1.0 - smoothstep(-0.18, 0.04, el)

	var sun_col := Color(1.0, 0.96, 0.88).lerp(Color(1.0, 0.52, 0.26), low_k)
	sun.light_color = sun_col
	sun.light_energy = smoothstep(-0.04, 0.12, el) * lerpf(1.2, 1.25, low_k)
	sun.visible = el > -0.08
	moon.light_energy = 0.22 * night_factor
	moon.shadow_enabled = night_factor > 0.6 and Game.quality >= 2
	moon.visible = night_factor > 0.01

	sky_mat.set_shader_parameter("sun_dir", sd)
	sky_mat.set_shader_parameter("moon_dir", md)
	sky_mat.set_shader_parameter("cloud_offset", _cloud)
	# clima: nuvens carregadas escurecem o sol; a areia fecha o horizonte
	var oc: float = Game.overcast
	var ds: float = Game.dust_storm
	sky_mat.set_shader_parameter("cloud_cover", 0.45 + 0.55 * oc)
	sky_mat.set_shader_parameter("storm", oc)
	sky_mat.set_shader_parameter("dust", ds)
	sun.light_energy *= 1.0 - 0.72 * oc - 0.4 * ds
	sun.shadow_opacity = 1.0 - 0.6 * oc

	var fog_day := Color(0.78, 0.76, 0.72)
	var fog_set := Color(0.95, 0.6, 0.38)
	var fog_night := Color(0.05, 0.07, 0.11)
	var fog_col := fog_day.lerp(fog_set, low_k * day_k)
	fog_col = fog_col.lerp(fog_night, night_factor)
	fog_col = fog_col.lerp(Color(0.5, 0.53, 0.56).lerp(fog_night, night_factor), oc * 0.7)
	fog_col = fog_col.lerp(Color(0.74, 0.56, 0.38).lerp(Color(0.12, 0.09, 0.07), night_factor), ds)
	env.fog_light_color = fog_col
	env.fog_light_energy = lerpf(1.0, 0.4, night_factor)
	env.fog_density = 0.00045 + 0.0016 * oc * Game.rain + 0.011 * ds
	env.fog_sky_affect = 0.15 + 0.35 * oc * Game.rain + 0.8 * ds
	env.ambient_light_energy = lerpf(0.42, 0.3, night_factor) * (1.0 - 0.25 * oc)
	env.volumetric_fog_albedo = Color(0.95, 0.8, 0.62).lerp(Color(0.3, 0.35, 0.5), night_factor)
	env.tonemap_exposure = lerpf(0.85, 1.5, night_factor)

	# luzes de lampiões e janelas
	var lamp_k := smoothstep(0.35, 0.05, el)
	MF.get_window_mat().emission_energy_multiplier = lamp_k * 2.2
	MF.get_lamp_mat().emission_energy_multiplier = 0.3 + lamp_k * 4.0
	var dk := smoothstep(-0.02, 0.25, el)
	MF.get_window_in_mat().emission_energy_multiplier = dk * 1.4 + 0.02
	MF.get_window_in_mat().emission = Color(0.95, 0.9, 0.8).lerp(Color(1.0, 0.7, 0.45), low_k * day_k)
	MF.get_stained_mat().set_shader_parameter("light", dk * 0.9 + 0.05)
	# luz dos interiores: de dia só a claridade das janelas, à noite os lampiões
	var pp: Vector3 = Game.player.global_position if Game.player else Vector3.ZERO
	for l in get_tree().get_nodes_in_group("interior_lights"):
		var il := l as Light3D
		var near := il.global_position.distance_squared_to(pp) < 140.0 * 140.0
		il.visible = near
		if near:
			var e := lerpf(float(il.get_meta("night_energy", 1.4)), float(il.get_meta("day_energy", 0.5)), dk)
			il.light_energy = e
			il.light_color = Color(1.0, 0.68, 0.4).lerp(Color(1.0, 0.92, 0.82), dk) if not il.has_meta("flicker") else il.light_color
	for l in get_tree().get_nodes_in_group("night_lights"):
		var light := l as Light3D
		light.visible = lamp_k > 0.02
		light.light_energy = lamp_k * float(light.get_meta("base_energy", 1.5))
