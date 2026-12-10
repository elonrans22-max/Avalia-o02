class_name HorseModel
extends Node3D
## Cavalo com esqueleto, malha com pesos de pele e AnimationTree.
## Andaduras (passo, trote, meio-galope e galope) gravadas com a sequência
## real dos cascos e misturadas pela velocidade; parado ele descansa uma
## perna traseira, mexe as orelhas, espanta moscas com a cauda e pasta.
## Depois da animação: o pescoço acompanha as curvas, a cabeça puxa quando o
## cavaleiro freia e o corpo se inclina para dentro da curva.
## O modelo olha para -Z.

var coat := Color(0.4, 0.25, 0.13)
var mane_color := Color(0.1, 0.08, 0.06)
var saddle := false
var harness := false   # arreio de tração (carroça)
var idle_variation := 0.0
var speed := 0.0
var dead := false
var airborne := false
var rear := 0.0
var socks := Vector4(-1, -1, -1, -1)   # < 0 sorteia
var blaze := -1.0
var dapple := -1.0
## Pelagem pelo nome (veja COATS). Vazio = usa coat/mane_color como estão.
var coat_name := ""
var roan := 0.0
var dun := 0.0
var pinto := 0.0
var countershade := 0.6
var bay_points := -1.0    # < 0 decide pela cor da crina

## Pelagens reais de cavalos, com os nomes usados no Brasil. "w" é o peso no
## sorteio (as mais comuns aparecem mais).
const COATS := {
	"castanho": {"coat": Color(0.4, 0.21, 0.11), "mane": Color(0.045, 0.035, 0.03), "bay": 1.0, "w": 22},
	"castanho_escuro": {"coat": Color(0.2, 0.1, 0.05), "mane": Color(0.035, 0.03, 0.025), "bay": 1.0, "w": 12},
	"alazao": {"coat": Color(0.46, 0.2, 0.08), "mane": Color(0.42, 0.18, 0.07), "bay": 0.0, "w": 14},
	"alazao_tostado": {"coat": Color(0.24, 0.115, 0.055), "mane": Color(0.2, 0.1, 0.05), "bay": 0.0, "w": 6},
	"alazao_crina_clara": {"coat": Color(0.56, 0.29, 0.11), "mane": Color(0.8, 0.68, 0.48), "bay": 0.0, "w": 4},
	"preto": {"coat": Color(0.05, 0.042, 0.038), "mane": Color(0.028, 0.025, 0.024), "bay": 0.0, "w": 6},
	"tordilho": {"coat": Color(0.58, 0.6, 0.62), "mane": Color(0.3, 0.3, 0.31), "bay": 0.0, "dapple": 0.85, "grey": true, "w": 7},
	"tordilho_claro": {"coat": Color(0.82, 0.82, 0.8), "mane": Color(0.68, 0.67, 0.64), "bay": 0.0, "dapple": 0.25, "grey": true, "w": 4},
	"baio": {"coat": Color(0.7, 0.55, 0.37), "mane": Color(0.05, 0.04, 0.035), "bay": 1.0, "w": 6},
	"palomino": {"coat": Color(0.82, 0.6, 0.32), "mane": Color(0.92, 0.86, 0.72), "bay": 0.0, "w": 4},
	"gateado": {"coat": Color(0.62, 0.5, 0.35), "mane": Color(0.13, 0.085, 0.055), "bay": 1.0, "dun": 1.0, "w": 5},
	"lobuno": {"coat": Color(0.4, 0.36, 0.31), "mane": Color(0.07, 0.065, 0.06), "bay": 1.0, "dun": 1.0, "w": 3},
	"rosilho": {"coat": Color(0.5, 0.26, 0.14), "mane": Color(0.36, 0.16, 0.07), "bay": 0.0, "roan": 0.6, "w": 4},
	"rosilho_azulego": {"coat": Color(0.1, 0.1, 0.105), "mane": Color(0.035, 0.03, 0.03), "bay": 1.0, "roan": 0.7, "w": 3},
	"pampa_castanho": {"coat": Color(0.38, 0.19, 0.085), "mane": Color(0.05, 0.04, 0.035), "bay": 1.0, "pinto": 1.0, "w": 4},
	"pampa_alazao": {"coat": Color(0.5, 0.24, 0.09), "mane": Color(0.62, 0.45, 0.28), "bay": 0.0, "pinto": 1.0, "w": 3},
	"pampa_preto": {"coat": Color(0.05, 0.042, 0.038), "mane": Color(0.04, 0.035, 0.03), "bay": 0.0, "pinto": 1.0, "w": 2},
}


## Sorteia uma pelagem pelo peso de cada uma.
static func pick_coat(rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k: String in COATS:
		total += float(COATS[k]["w"])
	var x := rng.randf() * total
	for k: String in COATS:
		x -= float(COATS[k]["w"])
		if x <= 0.0:
			return k
	return "castanho"


## Pelagem a partir de um número qualquer (posição, índice): não gasta o
## sorteador de quem chama.
static func coat_from_seed(seed: int) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return pick_coat(r)


func set_coat(name: String) -> void:
	if not COATS.has(name):
		return
	var d: Dictionary = COATS[name]
	coat_name = name
	# pequenas diferenças de tom entre cavalos da mesma pelagem
	var r := RandomNumberGenerator.new()
	r.seed = hash(name + str(get_instance_id()))
	var c: Color = d["coat"]
	var k := r.randf_range(0.9, 1.1)
	var warm := r.randf_range(-0.015, 0.015) * (0.0 if d.get("grey", false) else 1.0)
	coat = Color(clampf(c.r * k + warm, 0.0, 1.0), c.g * k, clampf(c.b * k - warm, 0.0, 1.0))
	mane_color = d["mane"]
	bay_points = float(d.get("bay", 0.0))
	dapple = float(d.get("dapple", 0.0))
	roan = float(d.get("roan", 0.0))
	dun = float(d.get("dun", 0.0))
	pinto = float(d.get("pinto", 0.0))
	if d.get("grey", false):
		socks = Vector4.ZERO
		blaze = 0.0
	if pinto > 0.0:
		blaze = 0.05
	# pelo de verão bem tratado: rodelas brilhantes discretas em parte dos
	# cavalos de cor sólida
	var solid: bool = not d.get("grey", false) and roan == 0.0 and pinto == 0.0 and dun == 0.0
	if solid and r.randf() < 0.35:
		dapple = r.randf_range(0.12, 0.22)

var skeleton: Skeleton3D
var tree: AnimationTree
var body: Node3D           # acompanha o osso do corpo (sobe e desce no galope)
var head: Node3D
var saddle_point: Node3D

var _w := {}
var _acc := 0.0
var _frame := 0
var _death_t := -1.0
var _t := 0.0
var _graze := 0.0
var _graze_timer := 0.0
var _yaw_prev := 0.0
var _turn := 0.0
var _prev_speed := 0.0
var _brake := 0.0
var _coat_mat: ShaderMaterial
var _B := {}


func _ready() -> void:
	_build()


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(coat) + str(mane_color) + str(position.snapped(Vector3.ONE * 0.1)) + str(saddle) + str(harness))
	return rng


func _build() -> void:
	var rng := _rng()
	var r := HorseRig.rig()
	for n in r.names:
		_B[n] = r.b(n)
	skeleton = r.make_skeleton()
	add_child(skeleton)
	var mi := MeshInstance3D.new()
	mi.mesh = HorseMesh.build({"saddle": saddle, "harness": harness and not saddle})
	skeleton.add_child(mi)
	mi.skeleton = NodePath("..")
	var mats := _materials(rng)
	for i in mi.mesh.get_surface_count():
		var n: String = mi.mesh.surface_get_name(i)
		if mats.has(n):
			mi.set_surface_override_material(i, mats[n])
	body = _attach("body")
	head = _attach("head")
	saddle_point = Node3D.new()
	saddle_point.position = HorseMesh.seat_point() - r.rest[_B["body"]]
	body.add_child(saddle_point)
	_build_tree()
	_yaw_prev = global_rotation.y if is_inside_tree() else rotation.y


## Ponto do modelo em repouso (como HorseMesh o descreve) acompanhando o
## osso do corpo: tirantes, passadores das rédeas, peito.
func body_point(p: Vector3) -> Vector3:
	return body.global_transform * (p - HorseRig.rig().rest[_B["body"]])


func _attach(bone: String) -> BoneAttachment3D:
	var a := BoneAttachment3D.new()
	a.bone_name = bone
	skeleton.add_child(a)
	return a


func _shader_mat(path: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


func _materials(rng: RandomNumberGenerator) -> Dictionary:
	var m := {}
	var lum := coat.get_luminance()
	var mlum := mane_color.get_luminance()
	# baio (crina e canelas pretas) quando a crina é bem mais escura que o pelo
	var bay := lum - mlum > 0.12 and mlum < 0.15
	if bay_points >= 0.0:
		bay = bay_points > 0.5
	var grey := lum > 0.55 and coat.s < 0.2
	var mane := mane_color
	if grey and mlum < 0.3:
		mane = coat.darkened(0.25).lerp(Color(0.6, 0.6, 0.6), 0.4)
	if socks.x < 0.0:
		var sv := Vector4.ZERO
		if not grey:
			for i in 4:
				if rng.randf() < (0.35 if i >= 2 else 0.2):
					sv[i] = [0.18, 0.3, 0.45, 0.7][rng.randi() % 4]
		socks = sv
	if blaze < 0.0:
		blaze = 0.0 if grey or rng.randf() < 0.45 else [0.012, 0.022, 0.035, 0.05][rng.randi() % 4]
	if dapple < 0.0:
		dapple = 0.6 if grey else 0.0
	_coat_mat = _shader_mat("res://shaders/char/horse_coat.gdshader", {
		"coat": coat, "points": mane_color.darkened(0.2) if bay else coat.darkened(0.55),
		"points_amount": 1.0 if bay else 0.45, "socks": socks, "blaze": blaze, "dapple": dapple, "dust": 0.4,
		"roan": roan, "dun": dun, "pinto": pinto, "pinto_seed": rng.randf() * 40.0, "countershade": countershade,
		"hair_tex": load("res://textures/horse_hair.png"), "hair_strength": 1.0})
	m["coat"] = _coat_mat
	m["hoof"] = MF.mat(Color(0.16, 0.13, 0.1) if socks == Vector4.ZERO else Color(0.3, 0.26, 0.2), 0.55)
	var eye := StandardMaterial3D.new()
	eye.albedo_color = Color(0.05, 0.03, 0.02)
	eye.roughness = 0.08
	eye.metallic_specular = 0.8
	eye.rim_enabled = true
	eye.rim = 0.3
	m["eye"] = eye
	m["mane"] = _shader_mat("res://shaders/char/hair.gdshader", {"color": mane, "strand_scale": 500.0, "translucency": 0.25})
	var leather := Color(0.36, 0.2, 0.1).lerp(Color(0.22, 0.12, 0.07), rng.randf())
	m["saddle"] = _shader_mat("res://shaders/char/leather.gdshader", {"color": leather, "wear": 0.55, "tooling": 1.0, "dust": 0.3})
	m["tack"] = _shader_mat("res://shaders/char/leather.gdshader", {"color": leather.darkened(0.35), "wear": 0.4})
	m["bags"] = _shader_mat("res://shaders/char/leather.gdshader", {"color": leather.lerp(Color(0.3, 0.22, 0.14), 0.4), "wear": 0.7, "dust": 0.4})
	m["stirrup"] = _shader_mat("res://shaders/char/leather.gdshader", {"color": leather.darkened(0.15), "wear": 0.8})
	var blanket_col: Color = [Color(0.55, 0.14, 0.1), Color(0.2, 0.28, 0.42), Color(0.5, 0.38, 0.2)][rng.randi() % 3]
	m["blanket"] = _shader_mat("res://shaders/char/fabric.gdshader", {"color": blanket_col, "kind": 2, "pattern": 3, "pattern_color": Color(0.85, 0.8, 0.68), "pattern_scale": 9.0, "wear": 0.5, "dust": 0.3})
	m["cinch"] = _shader_mat("res://shaders/char/fabric.gdshader", {"color": Color(0.36, 0.3, 0.22), "kind": 1, "pattern": 2, "pattern_color": Color(0.35, 0.28, 0.2), "pattern_scale": 60.0})
	m["bedroll"] = _shader_mat("res://shaders/char/fabric.gdshader", {"color": Color(0.38, 0.33, 0.25), "kind": 2, "pattern": 1, "pattern_color": Color(0.25, 0.2, 0.15), "pattern_scale": 10.0, "wear": 0.5})
	m["metal"] = MF.metal_mat(Color(0.55, 0.53, 0.5))
	m["collar"] = _shader_mat("res://shaders/char/leather.gdshader", {"color": Color(0.13, 0.09, 0.06), "wear": 0.6, "dust": 0.35})
	m["hame"] = _shader_mat("res://shaders/char/leather.gdshader", {"color": Color(0.32, 0.2, 0.11), "wear": 0.9, "dust": 0.25})
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.62, 0.47, 0.22)
	brass.metallic = 0.85
	brass.roughness = 0.38
	m["brass"] = brass
	return m


# ------------------------------------------------------------ AnimationTree
func _anim(n: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = n
	return a


func _build_tree() -> void:
	tree = AnimationTree.new()
	tree.name = "AnimationTree"
	tree.add_animation_library("", HorseRig.library())
	var bt := AnimationNodeBlendTree.new()
	var gs := HorseRig.gait_speeds()
	var idle := AnimationNodeBlendSpace1D.new()
	idle.blend_mode = AnimationNodeBlendSpace1D.BLEND_MODE_DISCRETE
	idle.min_space = 0.0
	idle.max_space = 1.0
	idle.add_blend_point(_anim("idle"), 0.0, -1, &"idle")
	idle.add_blend_point(_anim("idle_b"), 1.0, -1, &"idle_b")
	var loco := AnimationNodeBlendSpace1D.new()
	loco.min_space = gs[0]
	loco.max_space = gs[3]
	loco.add_blend_point(_anim("walk"), gs[0], -1, &"walk")
	loco.add_blend_point(_anim("trot"), gs[1], -1, &"trot")
	loco.add_blend_point(_anim("canter"), gs[2], -1, &"canter")
	loco.add_blend_point(_anim("gallop"), gs[3], -1, &"gallop")
	loco.sync = true
	bt.add_node("idle", idle)
	bt.add_node("graze_a", _anim("graze"))
	bt.add_node("graze", AnimationNodeBlend2.new())
	bt.add_node("loco", loco)
	bt.add_node("ts", AnimationNodeTimeScale.new())
	bt.add_node("move", AnimationNodeBlend2.new())
	bt.add_node("air_a", _anim("air"))
	bt.add_node("air", AnimationNodeBlend2.new())
	bt.add_node("death_a", _anim("death"))
	bt.add_node("seek", AnimationNodeTimeSeek.new())
	bt.add_node("death", AnimationNodeBlend2.new())
	bt.connect_node("graze", 0, "idle")
	bt.connect_node("graze", 1, "graze_a")
	bt.connect_node("ts", 0, "loco")
	bt.connect_node("move", 0, "graze")
	bt.connect_node("move", 1, "ts")
	bt.connect_node("air", 0, "move")
	bt.connect_node("air", 1, "air_a")
	bt.connect_node("seek", 0, "death_a")
	bt.connect_node("death", 0, "air")
	bt.connect_node("death", 1, "seek")
	bt.connect_node("output", 0, "death")
	tree.tree_root = bt
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	add_child(tree)
	tree.active = true
	for k: String in ["graze", "move", "air", "death"]:
		_w[k] = 0.0
	tree.set("parameters/idle/blend_position", 1.0 if saddle else 0.0)
	_frame = randi() % 8
	_graze_timer = randf_range(4.0, 14.0)
	# começa em pontos diferentes do ciclo de espera
	tree.advance(randf() * 8.0)


# ------------------------------------------------------------ interface
func play_death() -> void:
	if dead:
		return
	dead = true
	_death_t = 0.0
	if tree:
		tree.set("parameters/seek/seek_request", 0.0)


# ------------------------------------------------------------ atualização
func _process(delta: float) -> void:
	if tree == null:
		return
	if _death_t > 2.5:
		return
	_acc += delta
	_frame += 1
	var every := 1
	var cam := get_viewport().get_camera_3d()
	if cam:
		var d := cam.global_position.distance_to(global_position)
		every = 1 if d < 25.0 else (2 if d < 50.0 else (4 if d < 100.0 else 8))
	if _frame % every != 0:
		return
	var dt := minf(_acc, 0.25)
	_acc = 0.0
	if dt <= 0.0:
		return
	_t += dt
	_update_params(dt)
	tree.advance(dt)
	_post(dt)


## Só manda um parâmetro à árvore de animação se ele mudou.
var _pv := {}


func _setp(key: String, v: float) -> void:
	var old: Variant = _pv.get(key)
	if old != null and absf(float(old) - v) < 0.0005:
		return
	_pv[key] = v
	tree.set(HumanoidModel._ppath(key), v)


func _blend(key: String, target: float, rate: float, dt: float) -> float:
	var v: float = move_toward(_w[key], target, rate * dt)
	_w[key] = v
	_setp(key + "/blend_amount", v)
	return v


func _update_params(dt: float) -> void:
	if _death_t >= 0.0:
		_death_t += dt
		_blend("death", 1.0, 6.0, dt)
		return
	var spd := speed
	_blend("move", smoothstep(0.15, 1.2, spd), 3.5, dt)
	_setp("loco/blend_position", clampf(spd, 2.2, 16.5))
	_setp("ts/scale", HorseRig.cadence(maxf(spd, 0.6)))
	_blend("air", 1.0 if airborne else 0.0, 5.0, dt)
	# pastar de vez em quando quando está solto e parado
	_graze_timer -= dt
	if _graze_timer <= 0.0:
		_graze = 0.0 if _graze > 0.5 or spd > 0.3 else (1.0 if not saddle or randf() < 0.5 else 0.0)
		_graze_timer = randf_range(6.0, 16.0) if _graze > 0.5 else randf_range(8.0, 22.0)
	if spd > 0.3:
		_graze = 0.0
	_blend("graze", _graze, 0.7, dt)
	# curva e freada para os ajustes do pescoço
	var yaw := global_rotation.y
	var yr := wrapf(yaw - _yaw_prev, -PI, PI) / dt
	_yaw_prev = yaw
	_turn = lerpf(_turn, clampf(yr, -2.5, 2.5), clampf(dt * 5.0, 0.0, 1.0))
	var acc := (spd - _prev_speed) / dt
	_prev_speed = spd
	_brake = lerpf(_brake, clampf(-acc / 10.0, 0.0, 1.0) * smoothstep(1.0, 4.0, spd), clampf(dt * 6.0, 0.0, 1.0))


func _rot_local(bone: String, q: Quaternion) -> void:
	var i: int = _B[bone]
	skeleton.set_bone_pose_rotation(i, skeleton.get_bone_pose_rotation(i) * q)


func _post(_dt: float) -> void:
	if _death_t >= 0.0:
		return
	var mv: float = _w["move"]
	# o pescoço e a cabeça viram para dentro da curva; o corpo se inclina
	var bend := _turn * 0.09 * (0.4 + 0.6 * mv)
	_rot_local("neck1", Rig.E(0, bend * 0.6, 0))
	_rot_local("neck2", Rig.E(0, bend, 0))
	_rot_local("neck3", Rig.E(0, bend * 0.8, 0))
	_rot_local("head", Rig.E(0, bend * 0.5, 0))
	var lean := _turn * clampf(speed / 14.0, 0.0, 1.0) * 0.07
	_rot_local("body", Rig.E(0, 0, lean))
	# rédea puxada: queixo para dentro, pescoço arqueado
	if _brake > 0.01:
		_rot_local("neck2", Rig.E(0.12 * _brake))
		_rot_local("head", Rig.E(-0.35 * _brake))
	# empinar (usado por cenas)
	if rear > 0.0:
		_rot_local("body", Rig.E(-rear * 0.8))
