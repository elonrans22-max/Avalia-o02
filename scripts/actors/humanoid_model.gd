class_name HumanoidModel
extends Node3D
## Personagem humano com esqueleto (Skeleton3D), malha com pesos de pele e
## animações misturadas por uma AnimationTree: parado (4 estilos), andar,
## trotar, correr, disparar a correr, mirar revólver ou rifle, segurar a arma,
## recarregar, cavalgar (passo e galope), salto, encolher-se de medo e quedas.
## Depois da AnimationTree, ajustes por código: inclinação da mira, coice da
## arma, tremor ao levar tiro, cabeça que acompanha o jogador e a saia do
## sobretudo, que balança com as pernas e com o vento.
## O modelo olha para -Z.

@export var skin := Color(0.82, 0.62, 0.48)
@export var shirt := Color(0.75, 0.7, 0.6)
@export var pants := Color(0.3, 0.27, 0.24)
@export var coat := Color(0.4, 0.3, 0.2)
@export var coat_style := 1        # 0 nenhum (suspensórios), 1 sobretudo longo, 2 colete
@export var hat_color := Color(0.25, 0.18, 0.12)
@export var hat_style := 0         # 0 chapéu de vaqueiro, 1 coco, 2 sem chapéu, 3 abas largas, 4 touca
@export var bandana := Color(0, 0, 0, 0)   # alfa 0 = sem bandana
@export var neckerchief := Color(0.6, 0.15, 0.1)
@export var beard := false
@export var dress := false
@export var boots := Color(0.2, 0.13, 0.08)
@export var hair := Color(0.18, 0.12, 0.08)
@export var body_scale := 1.0
@export var show_rifle := false
@export var face := -1             # -1 escolhe pelo visual
@export var build := -1            # 0 normal, 1 robusto
@export var idle_style := -1       # 0 braços soltos, 1 polegares no cinto, 2 braços cruzados, 3 mãos juntas
@export var shirt_pattern := -1    # 0 liso, 1 xadrez, 2 listras
@export var eye_color := Color(0, 0, 0, 0)

var skeleton: Skeleton3D
var tree: AnimationTree
var torso: Node3D
var head: Node3D
var revolver_hand: Node3D
var revolver_holster: Node3D
var rifle_back: Node3D
var rifle_hand: Node3D
var gun_revolver: GunModel     # criadas na primeira vez que a arma sai do coldre
var gun_rifle: GunModel

var state := "idle"
var move_speed := 0.0
var aim_pitch := 0.0
var holding := 0       # 0 nada, 1 revólver, 2 rifle
var recoil := 0.0
var dead := false
var lean := 0.0
var airborne := false
var reloading := false
var look_target := Vector3.INF
var activity := 0          # HumanRig.Act, usado no estado "act"
var talking := 0.0         # > 0 enquanto fala (cabeça e mãos acompanham)
var prop_r: Node3D         # objetos nas mãos (copo, garfo, vassoura...)
var prop_l: Node3D
var _prop_act := -1
var hand_l_att: Node3D
var _lantern: Node3D

var _female := false
var _w := {}          # pesos atuais das misturas
var _pv := {}         # últimos valores mandados para a AnimationTree
var _acc := 0.0
var _frame := 0
var _flinch := Vector3.ZERO
var _look := Vector2.ZERO
var _death_t := -1.0
var _skirt := false
var _skirt_ang: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _skirt_vel: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _last_pos := Vector3.ZERO
var _vel := Vector3.ZERO
var _B := {}          # índices dos ossos
# camada de vida (ajustes procedurais depois da AnimationTree)
var _yaw_last := 0.0
var _turn_lean := 0.0
var _acc_lean := 0.0
var _spd_last := 0.0
var _glance := Vector2.ZERO
var _glance_to := Vector2.ZERO
var _glance_t := 2.0
var _exert := 0.0
var _life_t := 0.0
# andar em outra direção que não a da frente (mirando): o quadril e as pernas
# viram para o lado do movimento e o tronco continua para a frente; para trás
# o ciclo toca ao contrário
var _hip_yaw := 0.0
var _back := false
var _loco_lo := 1.5
var _loco_hi := 7.4


func _ready() -> void:
	scale = Vector3.ONE * body_scale
	_build()


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(skin) + str(shirt) + str(hat_color) + str(coat) + str(pants) + str(beard))
	return rng


func _build() -> void:
	var rng := _rng()
	_female = dress or hat_style == 4
	if face < 0:
		face = [2, 2, 5][rng.randi() % 3] if _female else [0, 0, 1, 3, 4, 4][rng.randi() % 6]
	if build < 0:
		build = 1 if (not _female and rng.randf() < 0.18) else 0
	if idle_style < 0:
		idle_style = 3 if _female else [0, 0, 1, 1, 2][rng.randi() % 5]
	if shirt_pattern < 0:
		shirt_pattern = 0 if _female else [0, 0, 0, 1, 1, 2][rng.randi() % 6]
	var r := HumanRig.rig()
	for n in r.names:
		_B[n] = r.b(n)
	skeleton = r.make_skeleton()
	add_child(skeleton)

	# ---- malhas
	var body_opts := {"female": _female, "dress": dress, "coat_style": coat_style, "build": build, "gunbelt": not dress, "neckerchief": neckerchief.a > 0.0 and bandana.a <= 0.0, "spurs": not _female}
	var head_opts := {"face": face, "female": _female, "beard": beard, "bandana": bandana.a > 0.0, "hair_style": 1 if _female else 0}
	var mats := _materials(rng)
	_add_mesh(HumanMesh.build_body(body_opts), mats)
	var hm := _add_mesh(HumanMesh.build_head(head_opts), mats)
	hm.name = "Head"
	if hat_style != 2:
		_add_mesh(HumanMesh.build_hat(hat_style, _female), mats)
	_skirt = (coat_style == 1 and not dress) or dress

	# ---- pontos de fixação
	torso = _attach("chest")
	head = _attach("head")
	var hand_r := _attach("hand_r")
	var hand_l := _attach("hand_l")
	hand_l_att = hand_l
	prop_r = Node3D.new()
	prop_r.transform = HumanRig.GUN_XF
	hand_r.add_child(prop_r)
	prop_l = Node3D.new()
	prop_l.transform = Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), Vector3(0.0024, -0.0855, -0.0036))
	hand_l.add_child(prop_l)
	revolver_hand = Node3D.new()
	revolver_hand.transform = HumanRig.GUN_XF
	hand_r.add_child(revolver_hand)
	rifle_hand = Node3D.new()
	rifle_hand.transform = revolver_hand.transform
	hand_r.add_child(rifle_hand)
	var thigh := _attach("thigh_r")
	revolver_holster = Node3D.new()
	revolver_holster.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2 - 0.12), Vector3(0.209, 0.985, 0.058) - r.rest[_B["thigh_r"]])
	thigh.add_child(revolver_holster)
	_gun_mesh(revolver_holster, GunModel.static_mesh(GunModel.Kind.REVOLVER))
	rifle_back = Node3D.new()
	var bdir := Vector3(-0.55, 0.83, 0.0).normalized()
	var rb := Rig.aim(Vector3(0, 0, -1), Vector3(0, 1, 0), bdir, Vector3(0, 0, 1))
	rifle_back.transform = Transform3D(rb, Vector3(0.0, 1.26, 0.165) - bdir * 0.1 - r.rest[_B["chest"]])
	torso.add_child(rifle_back)
	_gun_mesh(rifle_back, GunModel.static_mesh(GunModel.Kind.RIFLE))
	revolver_holster.visible = not dress
	set_holding(0)
	_build_tree()
	_last_pos = global_position


func _attach(bone: String) -> BoneAttachment3D:
	var a := BoneAttachment3D.new()
	a.bone_name = bone
	skeleton.add_child(a)
	return a


func _gun_mesh(parent: Node3D, m: Mesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	parent.add_child(mi)


func _add_mesh(mesh: ArrayMesh, mats: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	skeleton.add_child(mi)
	mi.skeleton = NodePath("..")
	for i in mesh.get_surface_count():
		var n := mesh.surface_get_name(i)
		if mats.has(n):
			mi.set_surface_override_material(i, mats[n])
	return mi


func _shader_mat(path: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


func _fabric(c: Color, kind: int, extra := {}) -> ShaderMaterial:
	var p := {"color": c, "kind": kind}
	p.merge(extra)
	return _shader_mat("res://shaders/char/fabric.gdshader", p)


func _leather(c: Color, wear := 0.5, tooling := 0.0) -> ShaderMaterial:
	return _shader_mat("res://shaders/char/leather.gdshader", {"color": c, "wear": wear, "tooling": tooling})


func _materials(rng: RandomNumberGenerator) -> Dictionary:
	var m := {}
	var older := face == 1 or face == 5
	m["skin"] = _shader_mat("res://shaders/char/skin.gdshader", {
		"skin_color": skin, "hair_color": hair, "stubble": 0.0 if _female else (0.3 if beard else rng.randf_range(0.35, 0.75)),
		"age": 0.6 if older else 0.15, "brows": 0.85 if _female else 1.0})
	var ec := eye_color
	if ec.a <= 0.0:
		ec = [Color(0.3, 0.19, 0.1), Color(0.22, 0.14, 0.08), Color(0.3, 0.42, 0.5), Color(0.33, 0.38, 0.25), Color(0.4, 0.4, 0.42)][rng.randi() % 5]
	m["eyes"] = _shader_mat("res://shaders/char/eye.gdshader", {"iris_color": ec})
	m["hair"] = _shader_mat("res://shaders/char/hair.gdshader", {"color": hair, "gray": 0.45 if older else 0.0})
	var pat_col := shirt.darkened(0.45).lerp(Color(0.45, 0.1, 0.08), 0.4)
	m["shirt"] = _fabric(shirt, 0, {"pattern": shirt_pattern, "pattern_color": pat_col, "pattern_scale": 18.0 if shirt_pattern == 1 else 30.0, "wear": 0.3})
	m["buttons"] = MF.mat(Color(0.85, 0.82, 0.74), 0.35)
	m["pants"] = _fabric(pants, 1, {"wear": 0.45})
	m["dress"] = _fabric(pants, 0, {"pattern": 2 if rng.randf() < 0.4 else 0, "pattern_color": pants.lightened(0.25), "pattern_scale": 22.0, "dust": 0.6})
	m["coat"] = _fabric(coat, 2, {"wear": 0.5, "dust": 0.55})
	m["boots"] = _leather(boots, 0.6)
	var belt := Color(0.28, 0.17, 0.09)
	m["leather"] = _leather(belt, 0.55)
	m["holster"] = _leather(belt.darkened(0.1), 0.5, 1.0)
	m["gloves"] = _leather(Color(0.45, 0.32, 0.2), 0.4)
	m["hat"] = _fabric(hat_color, 3, {"wear": 0.4, "dust": 0.3})
	m["hatband"] = _leather(hat_color.darkened(0.55), 0.3)
	m["neckerchief"] = _fabric(neckerchief.darkened(0.15), 0, {"wear": 0.2, "dust": 0.15})
	m["bandana"] = _fabric(bandana, 0, {"pattern": 2, "pattern_color": bandana.lightened(0.5), "pattern_scale": 40.0, "dust": 0.2})
	m["brass"] = MF.metal_mat(Color(0.72, 0.58, 0.3))
	return m


# ------------------------------------------------------------ AnimationTree
func _anim(n: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = n
	return a


func _bs(points: Array, discrete := false, sync := false) -> AnimationNodeBlendSpace1D:
	var bs := AnimationNodeBlendSpace1D.new()
	var lo := 1e9
	var hi := -1e9
	for p: Array in points:
		lo = minf(lo, p[1])
		hi = maxf(hi, p[1])
	bs.min_space = lo
	bs.max_space = hi
	for p: Array in points:
		bs.add_blend_point(_anim(p[0]), p[1], -1, StringName(p[0]))
	if discrete:
		bs.blend_mode = AnimationNodeBlendSpace1D.BLEND_MODE_DISCRETE
	bs.sync = sync
	return bs


func _filtered(bones: Array) -> AnimationNodeBlend2:
	var b := AnimationNodeBlend2.new()
	b.filter_enabled = true
	for n: String in bones:
		b.set_filter_path(NodePath("Skeleton:" + n), true)
	return b


func _build_tree() -> void:
	tree = AnimationTree.new()
	tree.name = "AnimationTree"
	tree.add_animation_library("", HumanRig.library())
	var bt := AnimationNodeBlendTree.new()
	var gaits: Array = []
	for g: Array in HumanRig.gait_list():
		gaits.append([g[0], float(g[1]["v"])])
	var gs := HumanRig.gait_speeds()
	_loco_lo = gs[0]
	_loco_hi = gs[gs.size() - 1]
	bt.add_node("idle", _bs([["idle_0", 0.0], ["idle_1", 1.0], ["idle_2", 2.0], ["idle_3", 3.0]], true))
	bt.add_node("loco", _bs(gaits, false, true))
	bt.add_node("ts", AnimationNodeTimeScale.new())
	bt.add_node("move", AnimationNodeBlend2.new())
	bt.add_node("air_a", _anim("air"))
	bt.add_node("air", AnimationNodeBlend2.new())
	bt.add_node("ride", _bs([["ride_walk", 0.0], ["ride_gallop", 1.0]]))
	bt.add_node("riding", AnimationNodeBlend2.new())
	bt.add_node("sit_a", _anim("sit_drive"))
	bt.add_node("sitting", AnimationNodeBlend2.new())
	var acts: Array = []
	for a in HumanRig.ACT_COUNT:
		acts.append(["act_%d" % a, float(a)])
	bt.add_node("act_bs", _bs(acts, true))
	bt.add_node("act", AnimationNodeBlend2.new())
	bt.add_node("cower_a", _anim("cower"))
	bt.add_node("cower", AnimationNodeBlend2.new())
	bt.add_node("carry_bs", _bs([["hold_pistol", 1.0], ["carry_rifle", 2.0]], true))
	bt.add_node("carry", _filtered(HumanRig.ARMS))
	bt.add_node("aim_bs", _bs([["aim_pistol", 1.0], ["aim_rifle", 2.0]], true))
	bt.add_node("aim", _filtered(HumanRig.UPPER))
	bt.add_node("reload_a", _anim("reload"))
	bt.add_node("reload", _filtered(HumanRig.ARMS + ["chest", "neck", "head"]))
	bt.add_node("dis_a", _anim("dismount"))
	bt.add_node("dis_seek", AnimationNodeTimeSeek.new())
	bt.add_node("dis", AnimationNodeBlend2.new())
	bt.add_node("death_bs", _bs([["death_back", 0.0], ["death_front", 1.0]], true))
	bt.add_node("seek", AnimationNodeTimeSeek.new())
	bt.add_node("death", AnimationNodeBlend2.new())
	bt.connect_node("ts", 0, "loco")
	bt.connect_node("move", 0, "idle")
	bt.connect_node("move", 1, "ts")
	bt.connect_node("air", 0, "move")
	bt.connect_node("air", 1, "air_a")
	bt.connect_node("riding", 0, "air")
	bt.connect_node("riding", 1, "ride")
	bt.connect_node("sitting", 0, "riding")
	bt.connect_node("sitting", 1, "sit_a")
	bt.connect_node("act", 0, "sitting")
	bt.connect_node("act", 1, "act_bs")
	bt.connect_node("cower", 0, "act")
	bt.connect_node("cower", 1, "cower_a")
	bt.connect_node("carry", 0, "cower")
	bt.connect_node("carry", 1, "carry_bs")
	bt.connect_node("aim", 0, "carry")
	bt.connect_node("aim", 1, "aim_bs")
	bt.connect_node("reload", 0, "aim")
	bt.connect_node("reload", 1, "reload_a")
	bt.connect_node("seek", 0, "death_bs")
	bt.connect_node("dis_seek", 0, "dis_a")
	bt.connect_node("dis", 0, "reload")
	bt.connect_node("dis", 1, "dis_seek")
	bt.connect_node("death", 0, "dis")
	bt.connect_node("death", 1, "seek")
	bt.connect_node("output", 0, "death")
	tree.tree_root = bt
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	add_child(tree)
	tree.active = true
	tree.set("parameters/idle/blend_position", float(idle_style))
	for k: String in ["move", "air", "riding", "sitting", "act", "cower", "carry", "aim", "reload", "dis", "death"]:
		_w[k] = 0.0
	# começa já posado
	_frame = randi() % 8
	tree.advance(0.0)


# ------------------------------------------------------------ interface
## Posição de um osso no mundo (para prender rédeas, guias etc.).
func bone_world(bone: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(_B[bone]).origin


func set_holding(h: int) -> void:
	holding = h
	if revolver_hand == null:
		return
	if h == 1 and gun_revolver == null:
		gun_revolver = GunModel.create(GunModel.Kind.REVOLVER)
		revolver_hand.add_child(gun_revolver)
	elif h == 2 and gun_rifle == null:
		gun_rifle = GunModel.create(GunModel.Kind.RIFLE)
		rifle_hand.add_child(gun_rifle)
	revolver_hand.visible = h == 1
	rifle_hand.visible = h == 2
	revolver_holster.visible = h != 1 and not dress
	rifle_back.visible = h != 2 and show_rifle


func fire_recoil() -> void:
	recoil = 1.0
	var g := current_gun()
	if g:
		g.fire()


## Arma visível na mão (ou null).
func current_gun() -> GunModel:
	if holding == 1:
		return gun_revolver
	if holding == 2:
		return gun_rifle
	return null


func play_hit(from_dir := Vector3.ZERO) -> void:
	var local := global_transform.basis.inverse() * from_dir
	_flinch = Vector3(clampf(-local.z, -1.0, 1.0) * 0.25 + 0.1, randf_range(-0.2, 0.2), clampf(local.x, -1.0, 1.0) * 0.2)


func muzzle_point(rifle := false) -> Vector3:
	var g := gun_rifle if rifle else gun_revolver
	if g and g.muzzle and g.is_inside_tree():
		return g.muzzle.global_position
	var hand := rifle_hand if rifle else revolver_hand
	if hand and hand.is_inside_tree():
		return hand.global_transform * (Vector3(0, 0.05, -0.74) if rifle else Vector3(0, 0.046, -0.19))
	return global_position + Vector3(0, 1.45, 0)


func play_death(push_dir: Vector3) -> void:
	if dead:
		return
	dead = true
	var local := global_transform.basis.inverse() * push_dir
	var back := local.z > 0.0
	if tree:
		tree.set("parameters/death_bs/blend_position", 0.0 if back else 1.0)
		tree.set("parameters/seek/seek_request", 0.0)
	_death_t = 0.0
	reloading = false


## Toca a descida do cavalo (estado "dismount"; quem chama volta para
## "idle" ao fim de HumanRig.DISMOUNT_LEN).
func play_dismount() -> void:
	state = "dismount"
	if tree:
		tree.set("parameters/dis_seek/seek_request", 0.0)
		_w["dis"] = 1.0
		tree.set("parameters/dis/blend_amount", 1.0)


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
		every = 1 if d < 22.0 else (2 if d < 45.0 else (4 if d < 90.0 else 8))
		# fora da tela anima menos (a sombra ainda aparece, então não para)
		if d > 6.0 and every < 4 and not cam.is_position_in_frustum(global_position + Vector3(0, 1.0, 0)):
			every = 4
	if _frame % every != 0:
		return
	var dt := minf(_acc, 0.25)
	_acc = 0.0
	if dt <= 0.0:
		return
	var gp := global_position
	_vel = _vel.lerp((gp - _last_pos) / dt, clampf(dt * 8.0, 0.0, 1.0))
	_last_pos = gp
	_update_params(dt)
	tree.advance(dt)
	_post(dt)


## Caminhos dos parâmetros da AnimationTree, montados uma vez (formatar o
## texto a cada quadro, para cada personagem, custava caro).
static var _paths := {}


static func _amount_path(key: String) -> StringName:
	var p: Variant = _paths.get(key)
	if p == null:
		p = StringName("parameters/%s/blend_amount" % key)
		_paths[key] = p
	return p


func _blend(key: String, target: float, rate: float, dt: float) -> float:
	var old: float = _w[key]
	var v := move_toward(old, target, rate * dt)
	if v != old:
		_w[key] = v
		tree.set(_amount_path(key), v)
	return v


## Muda um parâmetro só quando o valor muda.
func _param(path: StringName, v: float) -> void:
	if _pv.get(path, INF) != v:
		_pv[path] = v
		tree.set(path, v)


func _update_params(dt: float) -> void:
	recoil = move_toward(recoil, 0.0, dt * 5.0)
	_flinch = _flinch.lerp(Vector3.ZERO, clampf(dt * 6.0, 0.0, 1.0))
	if _death_t >= 0.0:
		_death_t += dt
		_blend("death", 1.0, 8.0, dt)
		return
	var sitting := state == "sit"
	var acting := state == "act"
	var riding := state == "ride" or sitting or acting
	var aiming := state == "aim" or state == "draw"
	var spd := move_speed
	_blend("move", 0.0 if riding else smoothstep(0.08, 0.7, spd), 5.0, dt)
	_update_direction(dt, aiming and not riding)
	if float(_w["move"]) > 0.0:
		_param(&"parameters/loco/blend_position", clampf(spd, _loco_lo, _loco_hi))
		_param(&"parameters/ts/scale", HumanRig.cadence(maxf(spd, 0.3)) * (-1.0 if _back else 1.0))
	_blend("air", 1.0 if airborne and not riding else 0.0, 6.0, dt)
	_blend("riding", 1.0 if riding and not acting else 0.0, 6.0, dt)
	_blend("sitting", 1.0 if sitting else 0.0, 6.0, dt)
	_blend("act", 1.0 if acting else 0.0, 3.0, dt)
	if acting:
		_param(&"parameters/act_bs/blend_position", float(activity))
	var want := activity if acting and float(_w["act"]) > 0.6 else -1
	if want != _prop_act:
		_set_props(want)
	_param(&"parameters/ride/blend_position", clampf(lean * 1.6 - 0.3, 0.0, 1.0))
	_blend("cower", 1.0 if state == "cower" else 0.0, 4.0, dt)
	var hold := maxi(holding, 1)
	_blend("carry", 1.0 if holding > 0 and not aiming else 0.0, 6.0, dt)
	_param(&"parameters/carry_bs/blend_position", float(hold))
	_blend("aim", 1.0 if aiming else 0.0, 9.0, dt)
	_param(&"parameters/aim_bs/blend_position", float(hold))
	_blend("reload", 1.0 if reloading and not riding else 0.0, 6.0, dt)
	_blend("dis", 1.0 if state == "dismount" else 0.0, 20.0, dt)


## Direção do movimento em relação à frente do corpo. Só conta mirando (fora
## disso o corpo vira para onde anda). Até ~100° as pernas andam para a frente
## viradas para o lado; além disso andam de costas.
func _update_direction(dt: float, strafe: bool) -> void:
	var want := 0.0
	var hv := Vector2(_vel.x, _vel.z)
	if strafe and move_speed > 0.3 and hv.length() > 0.3:
		var fwd := -global_transform.basis.z
		var ang := wrapf(atan2(-_vel.x, -_vel.z) - atan2(-fwd.x, -fwd.z), -PI, PI)
		var lim := 1.66 if _back else 1.83   # histerese entre frente e costas
		_back = absf(ang) > lim
		want = wrapf(ang - PI, -PI, PI) if _back else ang
	else:
		_back = false
	_hip_yaw = lerp_angle(_hip_yaw, want, clampf(dt * 10.0, 0.0, 1.0))


func _rot_global(b: int, r: Basis) -> void:
	var parent := skeleton.get_bone_parent(b)
	var pb := skeleton.get_bone_global_pose(parent).basis if parent >= 0 else Basis()
	var lb := Basis(skeleton.get_bone_pose_rotation(b))
	var nb := pb.inverse() * r * pb * lb
	skeleton.set_bone_pose_rotation(b, Quaternion(nb.orthonormalized()))


func _post(dt: float) -> void:
	var aw: float = _w["aim"]
	if _death_t < 0.0:
		# pernas viradas para o lado do movimento, tronco de volta para a frente
		var hy := _hip_yaw * float(_w["move"])
		if absf(hy) > 0.002:
			_rot_global(_B["hips"], Basis(Vector3.UP, hy))
			_rot_global(_B["spine"], Basis(Vector3.UP, -hy * 0.45))
			_rot_global(_B["chest"], Basis(Vector3.UP, -hy * 0.55))
		# mira: o tronco acompanha a inclinação da câmera
		if aw > 0.01:
			var pitch := clampf(aim_pitch, -1.1, 1.1) * aw
			_rot_global(_B["spine"], Basis(Vector3.RIGHT, pitch * 0.35))
			_rot_global(_B["chest"], Basis(Vector3.RIGHT, pitch * 0.45))
			_rot_global(_B["neck"], Basis(Vector3.RIGHT, pitch * 0.1))
		if recoil > 0.0:
			var k := recoil * recoil
			if holding == 2:
				_rot_global(_B["chest"], Basis(Vector3.RIGHT, k * 0.07))
				_rot_global(_B["clav_r"], Basis(Vector3.RIGHT, k * 0.1))
			else:
				_rot_global(_B["upperarm_r"], Basis(Vector3.RIGHT, k * 0.25))
				_rot_global(_B["hand_r"], Basis(Vector3.RIGHT, k * 0.35))
		if _flinch.length_squared() > 0.0001:
			_rot_global(_B["spine"], Rig.EB(_flinch.x * 0.5, _flinch.y * 0.5, _flinch.z * 0.5))
			_rot_global(_B["chest"], Rig.EB(_flinch.x, _flinch.y, _flinch.z))
		# cabeça acompanha um ponto de interesse
		var tgt := Vector2.ZERO
		if look_target != Vector3.INF and aw < 0.1 and state != "cower" and not (state == "act" and activity == HumanRig.Act.LIE):
			var hp := skeleton.get_bone_global_pose(_B["head"]).origin
			var to := (skeleton.global_transform.affine_inverse() * look_target) - hp
			var yaw := atan2(-to.x, -to.z)
			if absf(yaw) < 1.9:
				tgt = Vector2(clampf(yaw, -1.0, 1.0), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.4, 0.35))
		_look = _look.lerp(tgt, clampf(dt * 3.0, 0.0, 1.0))
		if _look.length_squared() > 0.0001:
			if state == "ride" or state == "sit" or state == "act":
				# montado ou sentado o tronco também gira um pouco
				_rot_global(_B["chest"], Basis(Vector3.UP, _look.x * 0.25))
			_rot_global(_B["neck"], Basis(Vector3.UP, _look.x * 0.4) * Basis(Vector3.RIGHT, -_look.y * 0.4))
			_rot_global(_B["head"], Basis(Vector3.UP, _look.x * 0.6) * Basis(Vector3.RIGHT, -_look.y * 0.6))
		_life(dt)
		if talking > 0.0:
			_talk_motion(dt)
	if _skirt:
		_update_skirt(dt)


## Pequenos movimentos que dão vida: inclina o corpo para dentro das curvas e
## para a frente ao acelerar (para trás ao frear), olhares espontâneos quando
## não há nada para olhar, e fôlego mais forte depois de correr.
func _life(dt: float) -> void:
	_life_t += dt
	var ground := state == "idle" or state == "walk" or state == "run"
	var yaw := global_rotation.y
	var yr := wrapf(yaw - _yaw_last, -PI, PI) / dt
	_yaw_last = yaw
	var hv := Vector2(_vel.x, _vel.z).length()
	var turn := clampf(yr * hv * 0.035, -0.22, 0.22) if ground else 0.0
	_turn_lean = lerpf(_turn_lean, turn, clampf(dt * 6.0, 0.0, 1.0))
	var acc := (hv - _spd_last) / dt
	_spd_last = hv
	_acc_lean = lerpf(_acc_lean, clampf(acc * 0.03, -0.12, 0.12) if ground else 0.0, clampf(dt * 4.0, 0.0, 1.0))
	if absf(_turn_lean) > 0.002 or absf(_acc_lean) > 0.002:
		var fwd := Vector3(0, 0, -1)
		_rot_global(_B["hips"], Basis(fwd, -_turn_lean * 0.6))
		_rot_global(_B["spine"], Basis(Vector3.RIGHT, -_acc_lean * 0.6) * Basis(fwd, -_turn_lean * 0.3))
		_rot_global(_B["chest"], Basis(Vector3.RIGHT, -_acc_lean * 0.4))
	# fôlego: sobe com a corrida e volta devagar
	_exert = clampf(_exert + (dt * 0.25 if hv > 4.5 else -dt * 0.06), 0.0, 1.0)
	if _exert > 0.02 and float(_w["aim"]) < 0.5:
		var br := sin(_life_t * lerpf(2.2, 6.5, _exert)) * _exert
		_rot_global(_B["chest"], Basis(Vector3.RIGHT, br * 0.035))
		_rot_global(_B["clav_l"], Basis(Vector3(0, 0, 1), br * 0.03))
		_rot_global(_B["clav_r"], Basis(Vector3(0, 0, 1), -br * 0.03))
	# olhares: de tempos em tempos a cabeça procura alguma coisa em volta
	var free: bool = look_target == Vector3.INF and float(_w["aim"]) < 0.1 and (state == "idle" or state == "walk" or state == "ride" or state == "sit")
	_glance_t -= dt
	if _glance_t <= 0.0:
		_glance_t = randf_range(1.8, 5.5)
		_glance_to = Vector2(randf_range(-0.55, 0.55), randf_range(-0.15, 0.12)) if randf() < 0.6 else Vector2.ZERO
	if not free:
		_glance_to = Vector2.ZERO
	# sacada rápida e depois segura
	var g := _glance.move_toward(_glance_to, dt * 2.6)
	_glance = _glance.lerp(g, 0.6)
	if _glance.length_squared() > 0.0001:
		_rot_global(_B["neck"], Basis(Vector3.UP, _glance.x * 0.35) * Basis(Vector3.RIGHT, -_glance.y * 0.4))
		_rot_global(_B["head"], Basis(Vector3.UP, _glance.x * 0.45) * Basis(Vector3.RIGHT, -_glance.y * 0.5))


## Fala: a cabeça acompanha o ritmo das sílabas (acenos curtos) e o queixo
## desce e sobe um pouco.
func _talk_motion(dt: float) -> void:
	talking = maxf(0.0, talking - dt)
	var t := _life_t
	var k := clampf(talking * 3.0, 0.0, 1.0)
	var syl := maxf(0.0, sin(t * 11.0)) * (0.6 + 0.4 * sin(t * 2.3))
	_rot_global(_B["head"], Basis(Vector3.RIGHT, (0.05 * syl - 0.02 * sin(t * 1.7)) * k) * Basis(Vector3(0, 0, 1), 0.03 * sin(t * 1.3) * k))
	_rot_global(_B["neck"], Basis(Vector3.UP, 0.05 * sin(t * 0.9) * k))


## Lampião aceso na mão esquerda (vigias de madrugada).
func set_lantern(on: bool) -> void:
	if on == (_lantern != null):
		return
	if not on:
		_lantern.queue_free()
		_lantern = null
		return
	_lantern = Node3D.new()
	_lantern.position = Vector3(0.0, -0.13, 0.0)
	hand_l_att.add_child(_lantern)
	var iron := MF.metal_mat(Color(0.12, 0.11, 0.1))
	MF.add_cyl(_lantern, 0.004, 0.004, 0.1, Vector3(0, -0.03, 0), iron)
	MF.add_cyl(_lantern, 0.06, 0.07, 0.03, Vector3(0, -0.1, 0), iron)
	MF.add_cyl(_lantern, 0.05, 0.05, 0.13, Vector3(0, -0.18, 0), MF.get_lamp_mat())
	MF.add_cyl(_lantern, 0.075, 0.075, 0.025, Vector3(0, -0.26, 0), iron)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.3)
	l.light_energy = 1.4
	l.omni_range = 7.0
	l.omni_attenuation = 1.5
	l.position = Vector3(0, -0.18, 0)
	_lantern.add_child(l)


## Troca os objetos das mãos conforme a atividade.
func _set_props(act: int) -> void:
	_prop_act = act
	for c in prop_r.get_children():
		c.queue_free()
	for c in prop_l.get_children():
		c.queue_free()
	if act < 0:
		return
	var pr: Array = HumanRig.act_props(act)
	if str(pr[0]) != "":
		HandProps.attach(prop_r, str(pr[0]))
	if str(pr[1]) != "":
		HandProps.attach(prop_l, str(pr[1]))


func _update_skirt(dt: float) -> void:
	var tl := skeleton.get_bone_pose_rotation(_B["thigh_l"]).get_euler()
	var tr := skeleton.get_bone_pose_rotation(_B["thigh_r"]).get_euler()
	var hips := skeleton.get_bone_pose_rotation(_B["hips"]).get_euler()
	var fwd_speed := (-(global_transform.basis.z) * Vector3(1, 0, 1)).normalized().dot(_vel)
	var drag := -clampf(fwd_speed, -2.0, 9.0) * (0.035 if not dress else 0.02)
	var t := Time.get_ticks_msec() * 0.001
	var flutter := sin(t * 7.0 + position.x) * 0.02 * clampf(absf(fwd_speed) / 5.0, 0.0, 1.0)
	var bones := ["skirt_f_l", "skirt_f_r", "skirt_b_l", "skirt_b_r"]
	var seated := state == "sit" or (state == "act" and HumanRig.is_seated(activity))
	for i in 4:
		var th: Vector3 = tl if i % 2 == 0 else tr
		var front := i < 2
		var x := th.x
		var target := Vector2.ZERO
		if seated:
			target.x = x * (0.95 if front else 0.55)
		elif front:
			target.x = maxf(x, -0.3) * (0.82 if not dress else 0.5) + drag * 0.4
		else:
			target.x = minf(x, 0.6) * (0.55 if not dress else 0.4) + drag + flutter
		target.y = th.z * 0.85 + (hips.z * -0.5)
		if dress and not seated:
			target.x *= 0.7
		target.x = clampf(target.x, -1.7 if seated else -1.2, 1.5)
		var a := _skirt_ang[i]
		var v := _skirt_vel[i]
		# mola amortecida, em passos pequenos para ficar estável
		var steps := ceili(dt / 0.012)
		var h := dt / float(steps)
		for _s in steps:
			v += ((target - a) * 70.0 - v * 11.0) * h
			a += v * h
		_skirt_ang[i] = a
		_skirt_vel[i] = v
		skeleton.set_bone_pose_rotation(_B[bones[i]], Quaternion.from_euler(Vector3(a.x, 0.0, a.y)))
