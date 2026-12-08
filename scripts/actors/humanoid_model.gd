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
@export var idle_style := -1       # 0 braços soltos, 1 polegares no cinto, 2 braços cruzados, 3 mãos juntas, 4 vivo (jogador)
@export var shirt_pattern := -1    # 0 liso, 1 xadrez, 2 listras
@export var eye_color := Color(0, 0, 0, 0)
@export var age := -1.0            # 0 jovem .. 1 velho (-1 escolhe pelo rosto)
@export var beard_style := -1      # -1 sorteia; 0 nada, 1 cheia, 2 bigode, 3 cavanhaque, 4 costeletas, 5 guidão
@export var braid := -1            # -1 sorteia (mulheres), 0 não, 1 trança
@export var scar := -1             # -1 sorteia, 0 sem, 1 bochecha, 2 sobrancelha, 3 queixo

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
## Pé que tocou o chão (0 esquerdo, 1 direito), no mesmo compasso da
## animação da passada: quem ouve toca o som do passo.
signal footstep(foot: int)
var gait_phase := 0.0
var _phase := randi() % 30
const _GS_MIN := 0.85
const _GS_MAX := 7.4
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
var _acc := 0.0
var _frame := 0
var _flinch := Vector3.ZERO
var _look := Vector2.ZERO
var _death_t := -1.0
var _skirt := false
## Trança com mola (algumas mulheres): balança com o andar e as viradas
var _braid: Node3D
var _braid_dir := Vector3.DOWN
var _braid_dv := Vector3.ZERO
var _braid_prev := Vector3.INF
var _braid_style := false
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
## ---- gestos (GestureRig): em laço (gesture, -1 nenhum) e de uma vez
var gesture := -1
var shot_until := 0.0
var _shot_t := 0.0
var _gest_props := -1
var _smoke_t := 0.0
var _jaw_pulse: Array = []      # [início, fim, abertura] (bocejo, tosse)
var _gun_show := Vector2.ZERO   # janela (em _shot_t) com o revólver na mão sem sacar
var _gun_peek := false
## ---- rosto
## Emoção atual (ver EMOTIONS) e quanto dela aparece (0..1). emotion_time > 0
## faz a emoção voltar sozinha para "neutral" depois desse tempo.
var emotion := "neutral"
var emotion_amt := 0.0
var emotion_time := 0.0
var face_extra := {}       # pesos fixos somados (prévia e cenas)
var jaw_extra := 0.0       # abertura extra da boca (bocejo, susto...)
var laughing := 0.0        # > 0: gargalhando por esse tempo
var face_mi: MeshInstance3D
var _bsi := PackedInt32Array()
var _fw := PackedFloat32Array()   # pesos atuais das formas
var _jaw := 0.0
var _blink := 0.0
var _blink_t := 2.0
var _blink_dir := 0
var _eye := Vector2.ZERO
var _sacc := Vector2.ZERO
var _sacc_t := 0.5
var _look_tgt := Vector2.ZERO
var _lip := PackedByteArray()
var _lip_tim := PackedByteArray()
var _lip_t := -1.0
var _lip_rate := 30.0
var _face_near := false
var _gest := Vector3.ZERO     # gesto das mãos ao falar (lado, força, fase)
var _gest_t := 0.0
var _emo_body := 0.0
static var _lipsync: Dictionary = {}
static var EYE_DIV := 0.16
static var _lipsync_loaded := false

## Expressões: pesos das formas (FaceRig.SHAPES), abertura da boca e postura.
const EMOTIONS := {
	"neutral": {},
	"happy": {"smile": 0.75, "squint": 0.35, "brow_up": 0.12},
	"laugh": {"smile": 1.0, "squint": 0.75, "brow_up": 0.25, "jaw": 0.1},
	"sad": {"frown": 0.75, "brow_sad": 0.95, "squint": 0.1},
	"angry": {"brow_angry": 1.0, "frown": 0.35, "sneer": 0.35, "squint": 0.3},
	"fear": {"brow_up": 0.75, "brow_sad": 0.7, "wide": 0.55, "jaw": 0.05},
	"surprise": {"brow_up": 1.0, "pucker": 0.25, "jaw": 0.13},
	"worry": {"brow_sad": 0.65, "frown": 0.3, "pucker": 0.12},
	"suspicious": {"squint": 0.65, "sneer": 0.35, "brow_angry": 0.35},
	"tired": {"brow_sad": 0.25, "blink": 0.45, "frown": 0.15},
}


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
		# magros e compridos (pelo hash: não muda o resto do sorteio)
		if build == 0 and absi(hash(str(shirt) + str(skin) + "magro")) % 6 == 0:
			build = 2
	var hh := absi(hash(str(skin) + str(hair) + str(shirt) + str(coat)))
	if age < 0.0:
		var older := face == 1 or face == 5
		age = (0.62 + float(hh % 33) / 100.0) if older else (0.05 + float(hh % 48) / 100.0)
		if hair.r > 0.5 and hair.g > 0.45:
			age = maxf(age, 0.6)
	if beard_style < 0:
		if _female:
			beard_style = 0
		elif beard:
			beard_style = [1, 1, 1, 3, 4, 5][(hh / 11) % 6]
		else:
			beard_style = [0, 0, 0, 2, 2, 5][(hh / 13) % 6]
	if scar < 0:
		var odds := 2 if bandana.a > 0.0 else (5 if not _female else 25)
		scar = 1 + (hh / 7) % 3 if (hh / 3) % odds == 0 else 0
	if idle_style < 0:
		idle_style = 3 if _female else [0, 0, 1, 1, 2][rng.randi() % 5]
	if shirt_pattern < 0:
		shirt_pattern = 0 if _female else [0, 0, 0, 1, 1, 2][rng.randi() % 6]
	var r := HumanRig.rig()
	for n in r.names:
		_B[n] = r.b(n)
	skeleton = r.make_skeleton()
	add_child(skeleton)

	_build_meshes(rng)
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
	if _braid_style:
		_make_braid(r.rest[_B["head"]])
	set_holding(0)
	_build_tree()
	_last_pos = global_position
	_face_setup()


## Malhas do corpo, da cabeça e do chapéu (subclasses podem trocar).
func _build_meshes(rng: RandomNumberGenerator) -> void:
	var body_opts := {"female": _female, "dress": dress, "coat_style": coat_style, "build": build, "gunbelt": not dress, "neckerchief": neckerchief.a > 0.0 and bandana.a <= 0.0, "spurs": not _female}
	_braid_style = braid == 1 or (braid < 0 and _female and absi(hash(str(hair) + str(pants) + "trança")) % 2 == 0)
	var head_opts := {"face": face, "female": _female, "beard": beard, "beard_style": beard_style, "bandana": bandana.a > 0.0, "hair_style": (2 if _braid_style else 1) if _female else 0}
	var mats := _materials(rng)
	_add_mesh(HumanMesh.build_body(body_opts), mats)
	var hm := _add_mesh(HumanMesh.build_head(head_opts), mats)
	hm.name = "Head"
	if hat_style != 2:
		_add_mesh(HumanMesh.build_hat(hat_style, _female), mats)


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
	# a partir daqui a pessoa é só um pontinho: não desenha (nem a sombra)
	mi.visibility_range_end = 320.0
	mi.visibility_range_end_margin = 20.0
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
	# cabelos brancos com a idade (barba por fazer e sobrancelhas também)
	var gray := clampf((age - 0.45) * 1.6, 0.0, 0.85)
	var hair_g := hair.lerp(Color(0.66, 0.64, 0.61), gray)
	var hh := absi(hash(str(hair) + str(skin) + "cicatriz"))
	var side := 1.0 if hh % 2 == 0 else -1.0
	var sv := Vector4.ZERO
	match scar:
		1: sv = Vector4(0.036 * side, -0.022, 0.9 * side, 1.0)
		2: sv = Vector4(0.03 * side, 0.03, -0.35 * side, 0.9)
		3: sv = Vector4(0.012 * side, -0.088, 0.25, 0.8)
	m["skin"] = _shader_mat("res://shaders/char/skin.gdshader", {
		"skin_color": skin, "hair_color": hair_g, "stubble": 0.0 if _female else (0.3 if beard else rng.randf_range(0.35, 0.75)),
		"age": age, "brows": 0.85 if _female else 1.0, "scar": sv, "frown_lines": float(hh % 10) / 10.0})
	var ec := eye_color
	if ec.a <= 0.0:
		ec = [Color(0.3, 0.19, 0.1), Color(0.22, 0.14, 0.08), Color(0.3, 0.42, 0.5), Color(0.33, 0.38, 0.25), Color(0.4, 0.4, 0.42)][rng.randi() % 5]
	m["eyes"] = _shader_mat("res://shaders/char/eye.gdshader", {"iris_color": ec})
	m["teeth"] = _shader_mat("res://shaders/char/teeth.gdshader", {"stain": rng.randf_range(0.15, 0.7)})
	m["mouth"] = _shader_mat("res://shaders/char/mouth.gdshader", {})
	m["hair"] = _shader_mat("res://shaders/char/hair.gdshader", {"color": hair, "gray": gray})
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
	var gs := HumanRig.gait_speeds()
	bt.add_node("idle", _bs([["idle_0", 0.0], ["idle_1", 1.0], ["idle_2", 2.0], ["idle_3", 3.0], ["idle_4", 4.0]], true))
	var loco_pts: Array = []
	for i in gs.size():
		loco_pts.append([HumanRig.GAIT_ORDER[i], gs[i]])
	bt.add_node("loco", _bs(loco_pts, false, true))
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
	# gestos: os de corpo inteiro por cima de tudo que é "parado", os de
	# tronco só na parte de cima (dá para andar acenando)
	var full_pts: Array = []
	var up_pts: Array = []
	for e in GestureRig.Gest.size():
		(full_pts if GestureRig.is_full(e) else up_pts).append(["gest_%d" % e, float(e)])
	bt.add_node("gest_f_bs", _bs(full_pts, true))
	bt.add_node("gest_f", AnimationNodeBlend2.new())
	bt.add_node("gest_u_bs", _bs(up_pts, true))
	bt.add_node("gest_u", _filtered(HumanRig.UPPER))
	bt.connect_node("gest_f", 0, "cower")
	bt.connect_node("gest_f", 1, "gest_f_bs")
	bt.connect_node("gest_u", 0, "gest_f")
	bt.connect_node("gest_u", 1, "gest_u_bs")
	bt.connect_node("carry", 0, "gest_u")
	bt.connect_node("carry", 1, "carry_bs")
	bt.connect_node("aim", 0, "carry")
	bt.connect_node("aim", 1, "aim_bs")
	bt.connect_node("reload", 0, "aim")
	bt.connect_node("reload", 1, "reload_a")
	bt.connect_node("seek", 0, "death_bs")
	bt.connect_node("dis_seek", 0, "dis_a")
	bt.connect_node("dis", 0, "reload")
	bt.connect_node("dis", 1, "dis_seek")
	var fpts: Array = []
	var upts: Array = []
	for sh in GestureRig.Shot.size():
		(upts if GestureRig.is_upper_shot(sh) else fpts).append(["shot_%d" % sh, float(sh)])
	bt.add_node("shot_f_bs", _bs(fpts, true))
	bt.add_node("shot_u_bs", _bs(upts, true))
	var osf := AnimationNodeOneShot.new()
	osf.fadein_time = 0.2
	osf.fadeout_time = 0.3
	bt.add_node("shot_f", osf)
	var osu := AnimationNodeOneShot.new()
	osu.fadein_time = 0.15
	osu.fadeout_time = 0.25
	osu.filter_enabled = true
	for n: String in HumanRig.UPPER:
		osu.set_filter_path(NodePath("Skeleton:" + n), true)
	bt.add_node("shot_u", osu)
	bt.connect_node("shot_f", 0, "dis")
	bt.connect_node("shot_f", 1, "shot_f_bs")
	bt.connect_node("shot_u", 0, "shot_f")
	bt.connect_node("shot_u", 1, "shot_u_bs")
	bt.connect_node("death", 0, "shot_u")
	bt.connect_node("death", 1, "seek")
	bt.connect_node("output", 0, "death")
	tree.tree_root = bt
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	add_child(tree)
	tree.active = true
	tree.set("parameters/idle/blend_position", float(idle_style))
	for k: String in ["move", "air", "riding", "sitting", "act", "cower", "carry", "aim", "reload", "dis", "death", "gest_f", "gest_u"]:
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
	revolver_hand.visible = h == 1 or _gun_peek
	rifle_hand.visible = h == 2
	revolver_holster.visible = h != 1 and not _gun_peek and not dress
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


## Toca uma animação de uma vez (GestureRig.Shot). Devolve a duração.
func play_shot(kind: int) -> float:
	if tree == null or dead:
		return 0.0
	var up := GestureRig.is_upper_shot(kind)
	var node := "shot_u" if up else "shot_f"
	tree.set("parameters/%s_bs/blend_position" % node, float(kind))
	tree.set("parameters/%s/request" % node, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	var L: float = GestureRig.SHOT_LEN[kind]
	shot_until = _shot_t + L
	# o rosto acompanha
	match kind:
		GestureRig.Shot.YAWN:
			_jaw_pulse = [_shot_t + 0.5, _shot_t + 2.1, 0.26]
			set_emotion("tired", 0.8, L + 1.0)
		GestureRig.Shot.COUGH:
			_jaw_pulse = [_shot_t + 0.3, _shot_t + 1.3, 0.09]
			set_emotion("worry", 0.5, L)
		GestureRig.Shot.STARTLE, GestureRig.Shot.STUMBLE:
			set_emotion("surprise", 1.0, 1.6)
		GestureRig.Shot.STRETCH, GestureRig.Shot.WAKE_UP:
			_jaw_pulse = [_shot_t + 0.6, _shot_t + 1.6, 0.18]
			set_emotion("tired", 0.6, L)
		GestureRig.Shot.CHECK_GUN:
			_gun_show = Vector2(_shot_t, _shot_t) + GestureRig.CHECK_GUN_SHOW
			set_emotion("suspicious", 0.35, L)
		GestureRig.Shot.SWAT_FLY:
			set_emotion("angry", 0.45, L + 0.5)
			_jaw_pulse = [_shot_t + 0.25, _shot_t + 0.6, 0.04]
		GestureRig.Shot.WIPE_BROW:
			set_emotion("tired", 0.55, L + 0.5)
	return L


## Interrompe o gesto de uma vez em andamento (sacar a arma, montar...).
func cancel_shot() -> void:
	if tree == null:
		return
	if shot_playing():
		tree.set("parameters/shot_u/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
		tree.set("parameters/shot_f/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	shot_until = _shot_t
	_gun_show = Vector2.ZERO


func shot_playing() -> bool:
	return _shot_t < shot_until


## Toca a descida do cavalo (estado "dismount"; quem chama volta para
## "idle" ao fim de HumanRig.DISMOUNT_LEN).
func play_dismount() -> void:
	state = "dismount"
	if tree:
		tree.set("parameters/dis_seek/seek_request", 0.0)
		_w["dis"] = 1.0
		_setp("dis/blend_amount", 1.0)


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
		# perto: todo quadro (movimento liso); longe: menos vezes. Atrás da
		# câmera quase não precisa animar.
		var rel := global_position - cam.global_position
		var d2 := rel.length_squared()
		# de longe não se vê o rosto nem a trança balançando
		_far = d2 > 625.0
		every = 1 if d2 < 900.0 else (2 if d2 < 3600.0 else (3 if d2 < 12100.0 else (5 if d2 < 40000.0 else 10)))
		if d2 > 64.0 and rel.dot(-cam.global_transform.basis.z) < -4.0:
			every = maxi(every * 2, 6)
	if (_frame + _phase) % every != 0:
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


## Caminhos dos parâmetros já prontos (montar a string todo quadro custa).
static var _paths := {}
## Último valor mandado a cada parâmetro: só manda de novo se mudou.
var _pv := {}
var _far := false


static func _ppath(key: String) -> StringName:
	var sn: Variant = _paths.get(key)
	if sn == null:
		sn = StringName("parameters/%s" % key)
		_paths[key] = sn
	return sn


func _setp(key: String, v: float) -> void:
	var old: Variant = _pv.get(key)
	if old != null and absf(float(old) - v) < 0.0005:
		return
	_pv[key] = v
	tree.set(_ppath(key), v)


func _blend(key: String, target: float, rate: float, dt: float) -> float:
	var v: float = move_toward(_w[key], target, rate * dt)
	_w[key] = v
	_setp(key + "/blend_amount", v)
	return v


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
	_setp("loco/blend_position", clampf(spd, _GS_MIN, _GS_MAX))
	var cad := HumanRig.cadence(maxf(spd, 0.3))
	_setp("ts/scale", cad)
	# a fase acompanha o relógio da animação (só anda quando ela anda)
	var mw: float = _w["move"]
	if mw > 0.0 and not riding and float(_w["air"]) < 1.0 and float(_w["act"]) < 1.0 and float(_w["sitting"]) < 1.0:
		var prev := gait_phase
		gait_phase = fposmod(gait_phase + dt * cad, 1.0)
		if mw > 0.45 and not airborne:
			if gait_phase < prev:
				footstep.emit(0)
			elif prev < 0.5 and gait_phase >= 0.5:
				footstep.emit(1)
	_blend("air", 1.0 if airborne and not riding else 0.0, 6.0, dt)
	_blend("riding", 1.0 if riding and not acting else 0.0, 6.0, dt)
	_blend("sitting", 1.0 if sitting else 0.0, 6.0, dt)
	_blend("act", 1.0 if acting else 0.0, 3.0, dt)
	if acting:
		_setp("act_bs/blend_position", float(activity))
	var want := activity if acting and float(_w["act"]) > 0.6 else -1
	if want != _prop_act:
		_set_props(want)
	_setp("ride/blend_position", clampf(lean * 1.6 - 0.3, 0.0, 1.0))
	_blend("cower", 1.0 if state == "cower" else 0.0, 4.0, dt)
	var hold := maxi(holding, 1)
	_blend("carry", 1.0 if holding > 0 and not aiming else 0.0, 6.0, dt)
	_setp("carry_bs/blend_position", float(hold))
	_blend("aim", 1.0 if aiming else 0.0, 9.0, dt)
	_setp("aim_bs/blend_position", float(hold))
	_blend("reload", 1.0 if reloading and not riding else 0.0, 6.0, dt)
	_blend("dis", 1.0 if state == "dismount" else 0.0, 20.0, dt)
	# gestos: só com as mãos livres (sem arma, sem cavalo, sem atividade)
	_shot_t += dt
	# revólver na mão enquanto a pessoa olha a arma (CHECK_GUN)
	var peek := holding == 0 and _shot_t >= _gun_show.x and _shot_t < _gun_show.y
	if peek != _gun_peek:
		_gun_peek = peek
		if peek and gun_revolver == null and revolver_hand:
			gun_revolver = GunModel.create(GunModel.Kind.REVOLVER)
			revolver_hand.add_child(gun_revolver)
		set_holding(holding)
	var free := not riding and not aiming and state != "cower" and state != "dismount" and holding == 0
	var full := gesture >= 0 and GestureRig.is_full(gesture)
	_blend("gest_f", 1.0 if (full and free and not acting) else 0.0, 4.0, dt)
	if full:
		# os de corpo inteiro somem quando a pessoa anda
		_w["gest_f"] = minf(float(_w["gest_f"]), 1.0 - mw)
		_setp("gest_f/blend_amount", _w["gest_f"])
		_setp("gest_f_bs/blend_position", float(gesture))
	var gu := _blend("gest_u", 1.0 if (gesture >= 0 and not full and free and not acting) else 0.0, 5.0, dt)
	if gesture >= 0 and not full:
		_setp("gest_u_bs/blend_position", float(gesture))
	# objetos do gesto (cigarro, xícara, garrafa)
	var gp := gesture if (gesture >= 0 and GestureRig.GEST_PROPS.has(gesture) and maxf(gu, float(_w["gest_f"])) > 0.5) else -1
	if gp != _gest_props and _prop_act < 0:
		_gest_props = gp
		for c in prop_r.get_children():
			c.queue_free()
		for c in prop_l.get_children():
			c.queue_free()
		if gp >= 0:
			var pr: Array = GestureRig.GEST_PROPS[gp]
			if str(pr[0]) != "":
				HandProps.attach(prop_r, str(pr[0]))
			if str(pr[1]) != "":
				HandProps.attach(prop_l, str(pr[1]))
	# fumaça: solta a baforada depois de tragar
	if gesture == GestureRig.Gest.SMOKE and gp >= 0:
		var L: float = GestureRig.GEST_LEN[gesture]
		var ph := fposmod(_shot_t, L) / L
		if ph > 0.44 and _smoke_t < 0.44:
			Fx.smoke_puff(head.global_position + global_transform.basis * Vector3(0, 0.0, -0.15), global_transform.basis * Vector3(0.0, 0.25, -0.6))
		_smoke_t = ph


func _rot_global(b: int, r: Basis) -> void:
	var parent := skeleton.get_bone_parent(b)
	var pb := skeleton.get_bone_global_pose(parent).basis if parent >= 0 else Basis()
	var lb := Basis(skeleton.get_bone_pose_rotation(b))
	var nb := pb.inverse() * r * pb * lb
	skeleton.set_bone_pose_rotation(b, Quaternion(nb.orthonormalized()))


func _post(dt: float) -> void:
	var aw: float = _w["aim"]
	if _death_t < 0.0:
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
		_look_tgt = tgt
		_look = _look.lerp(tgt, clampf(dt * 3.0, 0.0, 1.0))
		if _look.length_squared() > 0.0001:
			if state == "ride" or state == "sit" or state == "act":
				# montado ou sentado o tronco também gira um pouco
				_rot_global(_B["chest"], Basis(Vector3.UP, _look.x * 0.25))
			_rot_global(_B["neck"], Basis(Vector3.UP, _look.x * 0.4) * Basis(Vector3.RIGHT, -_look.y * 0.4))
			_rot_global(_B["head"], Basis(Vector3.UP, _look.x * 0.6) * Basis(Vector3.RIGHT, -_look.y * 0.6))
		_life(dt)
		_age_posture()
		_emotion_body(dt)
		if talking > 0.0:
			_talk_motion(dt)
		_face(dt)
		if _braid and not _far:
			_update_braid(dt)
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


# ------------------------------------------------------------ rosto
func _face_setup() -> void:
	for c in skeleton.get_children():
		if c is MeshInstance3D and c.name == "Head":
			face_mi = c
	if face_mi == null or face_mi.mesh == null:
		return
	_bsi.resize(FaceRig.SHAPES.size())
	_fw.resize(FaceRig.SHAPES.size())
	for i in FaceRig.SHAPES.size():
		_bsi[i] = face_mi.find_blend_shape_by_name(FaceRig.SHAPES[i])
	_blink_t = randf_range(0.5, 4.0)


## Muda a emoção (com tempo para voltar ao normal; 0 = fica).
func set_emotion(e: String, amount := 1.0, hold := 0.0) -> void:
	if not EMOTIONS.has(e):
		e = "neutral"
	emotion = e
	emotion_amt = amount
	emotion_time = hold


## Gargalhada: rosto, boca abrindo em soluços e ombros sacudindo.
func laugh(t := 2.2) -> void:
	laughing = maxf(laughing, t)


## Carrega a sincronia labial de uma fala (envelope gravado por
## tools/gen_voices.py). rate acompanha o pitch com que o áudio toca.
func lip_sync(key: String, rate := 1.0) -> void:
	if not _lipsync_loaded:
		_lipsync_loaded = true
		var f := FileAccess.open("res://audio/voice/lipsync.json", FileAccess.READ)
		if f:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_lipsync = d
	if not _lipsync.has(key):
		_lip = PackedByteArray()
		_lip_t = -1.0
		return
	var e: Variant = _lipsync[key]
	if e is Dictionary:
		_lip = str(e.get("e", "")).to_ascii_buffer()
		_lip_tim = str(e.get("t", "")).to_ascii_buffer()
	else:
		_lip = str(e).to_ascii_buffer()
		_lip_tim = PackedByteArray()
	_lip_t = 0.0
	_lip_rate = 30.0 * rate


func _face(dt: float) -> void:
	if face_mi == null or _bsi.is_empty():
		return
	if emotion_time > 0.0:
		emotion_time -= dt
		if emotion_time <= 0.0:
			emotion = "neutral"
	laughing = maxf(0.0, laughing - dt)
	# longe da câmera o rosto não aparece: deixa neutro uma vez e para
	var cam := get_viewport().get_camera_3d()
	var near := cam != null and global_position.distance_squared_to(cam.global_position) < 700.0
	if not near:
		if _face_near:
			_face_near = false
			for i in _bsi.size():
				if _bsi[i] >= 0:
					face_mi.set_blend_shape_value(_bsi[i], 0.0)
			face_mi.set_instance_shader_parameter("mouth_open", 0.0)
			skeleton.set_bone_pose_rotation(_B["jaw"], Quaternion.IDENTITY)
		return
	_face_near = true
	var want := PackedFloat32Array()
	want.resize(_bsi.size())
	var emo: Dictionary = EMOTIONS.get(emotion, {})
	var ea := emotion_amt
	var jaw_t := 0.0
	var blink_hold := 0.0
	if laughing > 0.0:
		emo = EMOTIONS["laugh"]
		ea = clampf(laughing * 2.0, 0.0, 1.0)
	for k: String in emo:
		var v: float = emo[k] * ea
		if k == "jaw":
			jaw_t += v
		elif k == "blink":
			blink_hold = v
		else:
			var i := FaceRig.SHAPES.find(k)
			if i >= 0:
				want[i] += v
	for k: String in face_extra:
		if k == "jaw":
			jaw_t += float(face_extra[k])
		else:
			var i := FaceRig.SHAPES.find(k)
			if i >= 0:
				want[i] += float(face_extra[k])
	if dead:
		want.fill(0.0)
		blink_hold = 0.7
		jaw_t = 0.08
	# ---- fala: mandíbula pelo volume, boca larga ou em bico pelo timbre
	if _lip_t >= 0.0:
		_lip_t += dt
		var fi := _lip_t * _lip_rate
		var i0 := int(fi)
		if i0 + 1 >= _lip.size():
			_lip_t = -1.0
		else:
			var f := fi - float(i0)
			var a := lerpf(float(_lip[i0] - 97), float(_lip[i0 + 1] - 97), f) / 25.0
			jaw_t += a * 0.16
			if _lip_tim.size() > i0 + 1:
				var tm := lerpf(float(_lip_tim[i0] - 97), float(_lip_tim[i0 + 1] - 97), f) / 25.0
				want[FaceRig.S.WIDE] += clampf((tm - 0.5) * 1.6, 0.0, 0.7) * minf(a * 2.0, 1.0)
				want[FaceRig.S.PUCKER] += clampf((0.45 - tm) * 1.6, 0.0, 0.6) * minf(a * 2.0, 1.0)
	elif talking > 0.0:
		# sem envelope gravado: sílabas no ritmo da fala
		var t := _life_t
		var syl := maxf(0.0, sin(t * 13.0)) * (0.55 + 0.45 * sin(t * 3.1))
		jaw_t += syl * 0.11 * clampf(talking * 3.0, 0.0, 1.0)
		want[FaceRig.S.WIDE] += maxf(0.0, sin(t * 4.3)) * 0.25
	if laughing > 0.0:
		# "ha-ha-ha": a boca abre e fecha em soluços
		jaw_t += (0.1 + 0.08 * absf(sin(_life_t * 17.0))) * clampf(laughing * 2.0, 0.0, 1.0)
	jaw_t += jaw_extra
	if _jaw_pulse.size() == 3:
		var a0: float = _jaw_pulse[0]
		var a1: float = _jaw_pulse[1]
		if _shot_t > a1:
			_jaw_pulse = []
		elif _shot_t > a0:
			jaw_t += float(_jaw_pulse[2]) * sin(PI * (_shot_t - a0) / (a1 - a0))
	# ---- olhos: vão antes da cabeça e dão pequenas sacadas
	_sacc_t -= dt
	if _sacc_t <= 0.0:
		_sacc_t = randf_range(0.35, 2.2) if talking <= 0.0 else randf_range(0.6, 1.6)
		_sacc = Vector2(randf_range(-0.09, 0.09), randf_range(-0.05, 0.04))
		if emotion == "fear" or emotion == "suspicious":
			_sacc *= 3.0
			_sacc_t *= 0.5
	var eye_t := (_look_tgt - _look) * 1.1 + (_glance_to - _glance) * 1.2 + _sacc
	eye_t = Vector2(clampf(eye_t.x, -0.45, 0.45), clampf(eye_t.y, -0.3, 0.25))
	_eye = _eye.lerp(eye_t, clampf(dt * 22.0, 0.0, 1.0))
	# cada olho diverge um pouquinho para fora (olhar paralelo, não vesgo)
	skeleton.set_bone_pose_rotation(_B["eye_l"], Quaternion(Basis(Vector3.UP, _eye.x + EYE_DIV) * Basis(Vector3.RIGHT, _eye.y)))
	skeleton.set_bone_pose_rotation(_B["eye_r"], Quaternion(Basis(Vector3.UP, _eye.x - EYE_DIV) * Basis(Vector3.RIGHT, _eye.y)))
	# ---- piscar (mais quando fala, com medo ou cansado; às vezes duas vezes)
	_blink_t -= dt
	if _blink_t <= 0.0 and _blink_dir == 0:
		_blink_dir = 1
		var base := 3.8 if talking <= 0.0 else 2.4
		if emotion == "fear":
			base = 1.4
		_blink_t = randf_range(0.18, 0.3) if randf() < 0.18 else randf_range(base * 0.4, base * 1.6)
	if _blink_dir == 1:
		_blink = minf(1.0, _blink + dt * 16.0)
		if _blink >= 1.0:
			_blink_dir = -1
	elif _blink_dir == -1:
		_blink = maxf(0.0, _blink - dt * 9.0)
		if _blink <= 0.0:
			_blink_dir = 0
	# olhando para baixo a pálpebra acompanha
	var lid := maxf(_blink, blink_hold) + maxf(0.0, -_eye.y) * 0.9
	want[FaceRig.S.BLINK_L] += lid
	want[FaceRig.S.BLINK_R] += lid
	# ---- aplica com suavidade
	var rate := clampf(dt * 9.0, 0.0, 1.0)
	for i in _bsi.size():
		var w := clampf(want[i], 0.0, 1.0)
		if i == FaceRig.S.BLINK_L or i == FaceRig.S.BLINK_R:
			_fw[i] = w
		else:
			_fw[i] = lerpf(_fw[i], w, rate)
		if _bsi[i] >= 0:
			face_mi.set_blend_shape_value(_bsi[i], _fw[i])
	_jaw = lerpf(_jaw, clampf(jaw_t, 0.0, 0.32), clampf(dt * 18.0, 0.0, 1.0))
	skeleton.set_bone_pose_rotation(_B["jaw"], Quaternion(Vector3.RIGHT, -_jaw))
	face_mi.set_instance_shader_parameter("mouth_open", _jaw)


## A emoção também muda o corpo: triste encolhe e baixa a cabeça, bravo
## projeta o peito, com medo se encolhe e olha em volta, alegre fica mais
## solto; gargalhando os ombros sacodem e a cabeça vai para trás.
func _emotion_body(dt: float) -> void:
	var tgt := emotion_amt if emotion != "neutral" else 0.0
	if laughing > 0.0:
		tgt = 1.0
	_emo_body = move_toward(_emo_body, tgt, dt * 2.0)
	if _emo_body < 0.01 or float(_w["aim"]) > 0.3:
		return
	var k := _emo_body
	var t := _life_t
	var e := "laugh" if laughing > 0.0 else emotion
	match e:
		"sad":
			_rot_global(_B["chest"], Basis(Vector3.RIGHT, -0.12 * k))
			_rot_global(_B["neck"], Basis(Vector3.RIGHT, -0.18 * k))
			_rot_global(_B["clav_l"], Basis(Vector3(0, 0, 1), 0.06 * k))
			_rot_global(_B["clav_r"], Basis(Vector3(0, 0, 1), -0.06 * k))
		"angry":
			_rot_global(_B["chest"], Basis(Vector3.RIGHT, -0.06 * k))
			_rot_global(_B["neck"], Basis(Vector3.RIGHT, -0.08 * k))
			_rot_global(_B["clav_l"], Basis(Vector3(0, 0, 1), -0.05 * k))
			_rot_global(_B["clav_r"], Basis(Vector3(0, 0, 1), 0.05 * k))
		"fear", "worry":
			var tr := sin(t * 23.0) * 0.012 * k if e == "fear" else 0.0
			_rot_global(_B["chest"], Basis(Vector3.RIGHT, -0.08 * k + tr))
			_rot_global(_B["clav_l"], Basis(Vector3(0, 0, 1), -0.09 * k))
			_rot_global(_B["clav_r"], Basis(Vector3(0, 0, 1), 0.09 * k))
		"happy":
			_rot_global(_B["chest"], Basis(Vector3.RIGHT, 0.03 * k))
			_rot_global(_B["head"], Basis(Vector3(0, 0, 1), 0.05 * sin(t * 1.3) * k))
		"laugh":
			var sh := absf(sin(t * 17.0)) * k
			_rot_global(_B["chest"], Basis(Vector3.RIGHT, 0.05 * k + 0.025 * sh))
			_rot_global(_B["neck"], Basis(Vector3.RIGHT, 0.12 * k))
			_rot_global(_B["clav_l"], Basis(Vector3(0, 0, 1), -0.05 * sh))
			_rot_global(_B["clav_r"], Basis(Vector3(0, 0, 1), 0.05 * sh))
		"suspicious":
			_rot_global(_B["head"], Basis(Vector3(0, 0, 1), 0.1 * k) * Basis(Vector3.RIGHT, -0.05 * k))


## Os mais velhos andam curvados, com a cabeça erguida para ver o caminho.
func _age_posture() -> void:
	var k := smoothstep(0.66, 0.95, age)
	if k <= 0.0 or float(_w["aim"]) > 0.3 or state == "ride":
		return
	_rot_global(_B["spine"] if _B.has("spine") else _B["chest"], Basis(Vector3.RIGHT, -0.1 * k))
	_rot_global(_B["chest"], Basis(Vector3.RIGHT, -0.08 * k))
	_rot_global(_B["neck"], Basis(Vector3.RIGHT, 0.1 * k))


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
	_gest_props = -1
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


## Trança: gomos de cabelo presos na nuca com um laço na ponta.
func _make_braid(head_rest: Vector3) -> void:
	var hmat: Material = null
	var hm := skeleton.get_node_or_null("Head") as MeshInstance3D
	if hm == null:
		for c in skeleton.get_children():
			if c.name == "Head":
				hm = c as MeshInstance3D
	if hm:
		for i in hm.mesh.get_surface_count():
			if hm.mesh.surface_get_name(i) == "hair":
				hmat = hm.get_surface_override_material(i) if hm.get_surface_override_material(i) else hm.mesh.surface_get_material(i)
	_braid = Node3D.new()
	_braid.position = HumanMesh.HEAD_C + Vector3(0, -0.03, 0.082) - head_rest
	head.add_child(_braid)
	var n := 12
	for i in n:
		var t := float(i) / float(n - 1)
		var sgn := 1.0 if i % 2 == 0 else -1.0
		var mi := MeshInstance3D.new()
		mi.mesh = MF.sphere_mesh(lerpf(0.024, 0.0135, t), 8)
		mi.scale = Vector3(0.9, 1.9, 0.8)
		mi.position = Vector3(0.006 * sgn, -0.025 - t * 0.27, 0)
		mi.rotation.z = 0.5 * sgn
		if hmat:
			mi.material_override = hmat
		_braid.add_child(mi)
	var tie := MeshInstance3D.new()
	tie.mesh = MF.cyl_mesh(0.013, 0.013, 0.014, 8)
	tie.position = Vector3(0, -0.31, 0)
	tie.material_override = MF.mat(neckerchief if neckerchief.a > 0.0 else Color(0.5, 0.12, 0.12), 0.8)
	_braid.add_child(tie)
	var tip := MeshInstance3D.new()
	tip.mesh = MF.cyl_mesh(0.012, 0.004, 0.06, 6)
	tip.position = Vector3(0, -0.345, 0)
	if hmat:
		tip.material_override = hmat
	_braid.add_child(tip)


func _update_braid(dt: float) -> void:
	if dt <= 0.0:
		return
	var p := _braid.global_position
	if _braid_prev == Vector3.INF:
		_braid_prev = p
	var v := (p - _braid_prev) / dt
	_braid_prev = p
	if v.length() > 20.0:
		v = Vector3.ZERO
	var back := head.global_basis.z.normalized()
	# pendurada para baixo, afastada das costas, e arrastada pelo movimento
	var tgt := (Vector3.DOWN + back * 0.45 - v * 0.09).normalized()
	var steps := ceili(dt / 0.012)
	var h := dt / float(steps)
	for _s in steps:
		_braid_dv += ((tgt - _braid_dir) * 55.0 - _braid_dv * 7.0) * h
		_braid_dir = (_braid_dir + _braid_dv * h).normalized()
	var k := _braid_dir.dot(back)
	if k < 0.3:
		_braid_dir = (_braid_dir + back * (0.3 - k)).normalized()
	var yv := -_braid_dir
	var xv := yv.cross(back)
	if xv.length_squared() < 1e-6:
		return
	xv = xv.normalized()
	var zv := xv.cross(yv)
	_braid.global_basis = Basis(xv, yv, zv).scaled(Vector3.ONE * body_scale)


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
