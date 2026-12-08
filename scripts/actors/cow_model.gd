class_name CowModel
extends Node3D
## Gado procedural: vaca, touro e bezerro em três raças (cara-branca vermelha,
## chifruda crioula de chifres longos e preta mocha). Olha para -Z.
##
## A malha é feita de seções (Loft): tronco com cernelha, costelas, ancas
## (ossos do quadril e da ponta da anca aparecendo), barbela, úbere com tetas;
## pescoço com papada; cabeça com testa larga, órbitas, focinho úmido com
## narinas, mandíbula que mastiga de lado; orelhas, chifres curvos com anéis;
## pernas com joelho (frente) e jarrete (trás) dobrando como os de verdade,
## boleto, unhas fendidas e unhas de trás; cauda em gomos com vassoura.
## A pelagem (cow_coat.gdshader) desenha as manchas de cada raça.
##
## Animação procedural: passo lateral em quatro tempos (TE, DE, TD, DD),
## trote de fuga, pastar (arranca o capim com um puxão), ruminar (mandíbula
## de lado), deitar (dobra a frente primeiro) e levantar (traseiro primeiro),
## mugir (pescoço esticado, boca aberta), lamber o focinho, espantar moscas
## (rabo, orelhas e cabeça), respirar e olhar o que chama atenção.

const BODY_Y := 0.92

var breed := "hereford"     # hereford, longhorn, angus
var sex := "cow"            # cow, bull, calf
var variant := 0            # padrão de manchas (0..3)
var horns := 1              # 0 mocho, 1 curtos, 2 longos
var size := 1.0
var leg_k := 1.0
var opened := false        # carniça: flanco aberto pelos urubus, costelas à mostra
var colors := {}

var rig: Node3D
var body: Node3D
var neck: Node3D
var head: Node3D
var jaw: Node3D
var tongue: Node3D
var ears: Array[Node3D] = []
var tail: Array[Node3D] = []
var legs: Array[Node3D] = []      # FE, FD, TE, TD (frente/trás, esquerda/direita)
var lower: Array[Node3D] = []
var _mats := {}

# --- o que o controle pede
var speed := 0.0            # m/s
var turn := 0.0             # rad/s (inclina o corpo na curva)
var graze := 0.0            # 0 cabeça erguida, 1 boca no chão
var drink := 0.0
var alert := 0.0            # cabeça alta, orelhas para a frente
var lying := false
var chewing := false
var look_yaw := 0.0         # para onde a cabeça vira (rad, -0.8..0.8)
var dead := false

# --- estado da animação
var phase := 0.0
var _t := 0.0
var _lie_f := 0.0           # frente abaixada (0..1)
var _lie_h := 0.0           # traseiro abaixado (0..1)
var _moo := 0.0
var _moo_t := 0.0
var _bite := 0.0
var _lick := 0.0
var _toss := 0.0
var _toss_side := 1.0
var _swish := 0.0
var _swish_side := 1.0
var _ear_flick := [0.0, 0.0]
var _chew_ph := 0.0
var _gr := 0.0
var _dr := 0.0
var _al := 0.0
var _yaw := 0.0
var _side := 1.0
var _acc := 0.0
var _frame := 0
var _seed_f := 0.0

static var _cache := {}
static var _shared_mats := {}


func configure(b: String, s: String, v: int, h: int) -> void:
	breed = b
	sex = s
	variant = v
	horns = h
	match sex:
		"bull":
			size = 1.1
		"calf":
			size = 0.52
			leg_k = 1.3
			horns = 0
		_:
			size = 1.0
	_seed_f = float(v) * 7.31 + (3.0 if b == "longhorn" else 0.0)


func _ready() -> void:
	if rig == null:
		_build()


# ================================================================ cores
func _palette() -> Dictionary:
	var p := {"coat": Color(0.48, 0.21, 0.1), "white": Color(0.9, 0.87, 0.8), "spot": Color(0.12, 0.08, 0.06),
		"nose": Color(0.8, 0.58, 0.54), "freck": 0.35, "speckle": 0.0, "gloss": 0.1, "curls": 0.6, "white_amt": 0.0,
		"pattern": "hereford", "horn": Color(0.85, 0.8, 0.68), "tip": Color(0.18, 0.15, 0.12), "hoof": Color(0.22, 0.18, 0.14)}
	match breed:
		"angus":
			p.coat = Color(0.055, 0.05, 0.048)
			p.nose = Color(0.12, 0.1, 0.1)
			p.freck = 0.0
			p.gloss = 0.65
			p.curls = 0.2
			p.pattern = "solid"
			p.hoof = Color(0.1, 0.09, 0.08)
		"longhorn":
			p.curls = 0.0
			p.freck = 0.6
			p.pattern = "spots"
			match variant % 4:
				0:
					p.coat = Color(0.5, 0.23, 0.11)
					p.white_amt = 0.48
				1:
					p.coat = Color(0.68, 0.5, 0.3)
					p.white_amt = 0.3
					p.speckle = 0.35
				2:
					p.coat = Color(0.36, 0.22, 0.13)
					p.spot = Color(0.1, 0.07, 0.05)
					p.pattern = "brindle"
					p.white_amt = 0.22
				3:
					p.coat = Color(0.84, 0.8, 0.72)
					p.white = Color(0.86, 0.82, 0.74)
					p.spot = Color(0.42, 0.2, 0.1)
					p.pattern = "pinto"
					p.speckle = 0.25
			p.nose = Color(0.55, 0.4, 0.36) if variant % 2 == 0 else Color(0.25, 0.2, 0.18)
			p.horn = Color(0.82, 0.76, 0.62)
			p.tip = Color(0.12, 0.1, 0.08)
	return p


func _mxf(n: Node3D) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p != null and p != rig and p is Node3D:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


var _ln: FastNoiseLite
var _ln2: FastNoiseLite


## Máscaras da pelagem no espaço do modelo em pé (independe de animação).
## part: "body", "neck", "head", "leg", "tail", "switch", "ear", "udder"
func _coat(mp: Vector3, part: String, s: float, k: float, lp: Vector3) -> Color:
	var pal := colors
	var w := 0.0
	var g := 0.0
	var b := 0.0
	var a := 0.0
	# poeira nas canelas e na barriga; esterco seco atrás das ancas
	a = clampf((0.62 - mp.y) / 0.5, 0.0, 1.0) * 0.7
	if part == "body" and s < -0.55:
		a = maxf(a, 0.35)
	if (part == "body" or part == "leg") and mp.z > 0.72 and mp.y < 1.12 and mp.y > 0.35:
		a = maxf(a, 0.78 + 0.2 * clampf((mp.z - 0.72) * 5.0, 0.0, 1.0))
	match pal.pattern:
		"hereford":
			match part:
				"head":
					w = 1.0
					# manchas vermelhas em volta dos olhos em alguns
					if variant % 2 == 1 and absf(lp.x) > 0.07 and lp.z > -0.22 and lp.z < -0.06:
						w = 0.2
				"neck":
					w = clampf((s - 0.55) * 3.0, 0.0, 1.0) * clampf(k * 4.0 - 0.4, 0.0, 1.0)
					w = maxf(w, clampf((-s - 0.3) * 3.0, 0.0, 1.0))
				"body":
					w = clampf((-s - 0.62) * 3.5, 0.0, 1.0)
					if mp.z < -0.6 and mp.y < 1.02:
						w = maxf(w, clampf((-0.6 - mp.z) * 8.0, 0.0, 1.0) * clampf((1.02 - mp.y) * 6.0, 0.0, 1.0))
					if mp.z < -0.45 and s > 0.82:
						w = maxf(w, clampf((-0.45 - mp.z) * 6.0, 0.0, 1.0))
				"leg":
					w = clampf((0.5 - mp.y) * 4.0, 0.0, 1.0)
				"switch":
					w = 1.0
				"udder":
					w = 1.0
		"spots", "pinto", "brindle":
			var nv := _ln.get_noise_3d(mp.x * 1.4, mp.y * 1.6, mp.z * 1.2) * 0.5 + 0.5
			var amt: float = pal.white_amt
			w = clampf(0.5 + (nv - (1.0 - amt)) * 4.0, 0.0, 1.0) if amt > 0.0 else 0.0
			if part == "head" and variant % 3 == 0:
				w = maxf(w, clampf(0.5 + (0.05 - absf(lp.x)) * 14.0, 0.0, 1.0))
			if part == "body" and s < -0.7:
				w = maxf(w, 0.6)
			if part == "switch":
				w = 0.8 if variant % 2 == 0 else 0.0
			# linha branca no lombo (comum no gado crioulo)
			if variant % 4 == 1 and (part == "body" or part == "neck") and s > 0.9:
				w = 1.0
			if pal.pattern == "pinto":
				var nv2 := _ln2.get_noise_3d(mp.x * 1.8, mp.y * 1.8, mp.z * 1.5) * 0.5 + 0.5
				g = clampf(0.5 + (nv2 - 0.55) * 5.0, 0.0, 1.0)
				if part == "head" or part == "ear":
					g = maxf(g, 0.7 if (absf(lp.x) > 0.06 or part == "ear") else 0.0)
			elif pal.pattern == "brindle":
				var st := sin(mp.z * 34.0 + mp.y * 9.0 + _ln2.get_noise_3d(mp.x * 3.0, mp.y * 3.0, mp.z * 3.0) * 6.0)
				g = clampf(0.5 + st * 1.4, 0.0, 1.0) * clampf(1.0 - w, 0.0, 1.0)
				if part == "leg" or part == "head":
					g *= 0.5
		"solid":
			if part == "udder" and variant % 2 == 0:
				w = 0.7
	if part == "udder":
		b = 1.0 if s < 0.2 else 0.3
		if breed == "angus":
			w = 0.0
	if part == "ear":
		a = 0.0
		if s < 0.0:
			w = maxf(w, 0.42)
	return Color(w, g, b, a)


# ================================================================ malha
func _shared(key: String, make: Callable) -> Material:
	if not _shared_mats.has(key):
		_shared_mats[key] = make.call()
	return _shared_mats[key]


func _materials() -> void:
	var pal := colors
	var coat := ShaderMaterial.new()
	coat.shader = load("res://shaders/char/cow_coat.gdshader")
	coat.set_shader_parameter("coat", pal.coat)
	coat.set_shader_parameter("white", pal.white)
	coat.set_shader_parameter("spot", pal.spot)
	coat.set_shader_parameter("nose", pal.nose)
	coat.set_shader_parameter("nose_freckles", pal.freck)
	coat.set_shader_parameter("speckle", pal.speckle)
	coat.set_shader_parameter("gloss", pal.gloss)
	coat.set_shader_parameter("curls", pal.curls)
	coat.set_shader_parameter("seed", _seed_f)
	coat.set_shader_parameter("dust", 0.55 if sex != "calf" else 0.35)
	coat.set_shader_parameter("hair_tex", load("res://textures/horse_hair.png"))
	_mats["coat"] = coat
	_mats["horn"] = _shared("horn", func():
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.42
		m.metallic_specular = 0.55
		return m)
	_mats["hoof"] = _shared("hoof", func():
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.6
		return m)
	_mats["eye"] = _shared("eye", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.06, 0.035, 0.025)
		m.roughness = 0.05
		m.metallic_specular = 0.9
		m.clearcoat_enabled = true
		m.clearcoat = 1.0
		m.clearcoat_roughness = 0.02
		return m)
	_mats["mouth"] = _shared("mouth", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.28, 0.08, 0.08)
		m.roughness = 0.35
		return m)
	_mats["meat"] = _shared("meat", func():
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/carrion.gdshader")
		m.set_shader_parameter("mode", 1)
		m.set_shader_parameter("age", 0.45)
		return m)
	_mats["bone"] = _shared("bone_fresh", func():
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/carrion.gdshader")
		m.set_shader_parameter("mode", 0)
		m.set_shader_parameter("age", 0.1)
		return m)
	_mats["tongue"] = _shared("tongue", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.45, 0.32, 0.36)
		m.roughness = 0.3
		return m)


func _node(parent: Node3D, pos: Vector3, rot := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation = rot
	parent.add_child(n)
	return n


func _key(part: String) -> String:
	return "%s_%s_%d_%d_%s%s" % [breed, sex, variant, horns, part, "_o" if opened else ""]


## Monta (ou pega do cache) a malha de uma peça e a pendura no nó.
func _mesh(n: Node3D, part: String, build: Callable) -> MeshInstance3D:
	var key := _key(part)
	var mesh: ArrayMesh
	if _cache.has(key):
		mesh = _cache[key]
	else:
		var accs := {}
		build.call(accs)
		mesh = ArrayMesh.new()
		for mk in ["coat", "horn", "hoof", "eye", "mouth", "tongue", "meat", "bone"]:
			if accs.has(mk):
				Loft.commit(accs[mk], mesh, _mats[mk])
		_cache[key] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.visibility_range_end = 450.0
	n.add_child(mi)
	# a malha guardada no cache leva o material da primeira vaca; cada uma usa o seu
	for si in mesh.get_surface_count():
		var m := mesh.surface_get_material(si)
		if m is ShaderMaterial:
			mi.set_surface_override_material(si, _mats["coat"])
	return mi


func _a(accs: Dictionary, k: String) -> Dictionary:
	if not accs.has(k):
		accs[k] = Loft.acc()
	return accs[k]


func _shade_for(n: Node3D, part: String) -> Callable:
	var M := _mxf(n)
	return func(p: Vector3, s: float, _c: float, k: float) -> Color:
		return _coat(M * p, part, s, k, p)


func _build() -> void:
	colors = _palette()
	_ln = FastNoiseLite.new()
	_ln.seed = 900 + variant * 37 + (500 if breed == "longhorn" else 0)
	_ln.frequency = 1.0
	_ln.fractal_octaves = 3
	_ln2 = FastNoiseLite.new()
	_ln2.seed = 1300 + variant * 53
	_ln2.frequency = 1.0
	_ln2.fractal_octaves = 2
	_materials()
	_side = 1.0 if variant % 2 == 0 else -1.0
	rig = _node(self, Vector3.ZERO)
	rig.scale = Vector3.ONE * size
	body = _node(rig, Vector3(0, BODY_Y + (leg_k - 1.0) * 1.0, 0))
	var bull := sex == "bull"
	var calf := sex == "calf"
	var lean := 1.0 if breed == "longhorn" else (0.3 if breed == "hereford" else 0.0)
	var wk := 0.9 if breed == "longhorn" else (1.06 if breed == "angus" else 1.0)
	if calf:
		wk *= 0.88

	# ------------------------------------------------ tronco
	_mesh(body, "body", func(accs: Dictionary) -> void:
		var secs := [
			[-0.97, 1.06, 0.84, 0.1 * wk, -0.2, 2.2],
			[-0.88, 1.2, 0.68, 0.19 * wk, -0.3, 2.3],
			[-0.72, 1.3, 0.62, 0.24 * wk, -0.1, 2.4],
			[-0.55, 1.335, 0.6, 0.27 * wk, -0.15, 2.5],
			[-0.38, 1.315, 0.575, 0.3 * wk, -0.25, 2.5],
			[-0.18, 1.295, 0.54, 0.335 * wk, -0.35, 2.4],
			[0.02, 1.295, 0.525, 0.35 * wk, -0.4, 2.4],
			[0.22, 1.305, 0.56, 0.34 * wk, -0.3, 2.5],
			[0.38, 1.33, 0.66, 0.3 * wk, -0.05, 2.7],
			[0.52, 1.35, 0.72, 0.285 * wk, 0.1, 2.9],
			[0.66, 1.335, 0.7, 0.255 * wk, 0.0, 2.8],
			[0.8, 1.3, 0.7, 0.2 * wk, -0.1, 2.6],
			[0.9, 1.24, 0.78, 0.13 * wk, 0.1, 2.4],
			[0.965, 1.16, 0.92, 0.06 * wk, 0.2, 2.0],
		]
		if bull:
			secs[1][1] = 1.27
			secs[2][1] = 1.38
			secs[3][1] = 1.4
			secs[1][2] = 0.6
		var bump := func(p: Vector3) -> float:
			var q := p + Vector3(0, BODY_Y, 0)
			var d := 0.0
			for sx in [-1.0, 1.0]:
				# ossos do quadril (ancas) e da ponta da anca
				d += 0.03 * exp(-(q - Vector3(sx * 0.25 * wk, 1.31, 0.5)).length_squared() / 0.004)
				d += 0.022 * exp(-(q - Vector3(sx * 0.12 * wk, 1.2, 0.87)).length_squared() / 0.0025)
				# escápula e ponta do ombro
				d += 0.016 * exp(-(q - Vector3(sx * 0.25 * wk, 1.12, -0.6)).length_squared() / 0.012)
				d += 0.02 * exp(-(q - Vector3(sx * 0.16 * wk, 0.95, -0.9)).length_squared() / 0.003)
				# vazio do flanco
				d -= 0.022 * exp(-(q - Vector3(sx * 0.3 * wk, 1.13, 0.3)).length_squared() / 0.008)
			# costelas no gado magro
			if q.z > -0.4 and q.z < 0.28 and q.y > 0.72 and q.y < 1.18:
				var fall := sin(PI * (q.y - 0.72) / 0.46) * sin(PI * (q.z + 0.4) / 0.68)
				d += 0.006 * lean * fall * sin(q.z * TAU / 0.105 + q.y * 1.5)
			# espinha marcada
			d += 0.01 * lean * exp(-q.x * q.x / 0.002) * clampf((q.y - 1.2) * 8.0, 0.0, 1.0)
			return d
		Loft.loft(_a(accs, "coat"), secs, 34, 3, Transform3D(Basis(), Vector3(0, -BODY_Y, 0)), _shade_for(body, "body"), bump, 0.0)
		if opened:
			_open_flank(accs, secs)
		# úbere com quatro tetas
		if sex == "cow":
			var ua := _a(accs, "coat")
			var ush := _shade_for(body, "udder")
			Loft.ellipsoid(ua, Transform3D(Basis(), Vector3(0, 0.62 - BODY_Y, 0.56)), Vector3(0.13, 0.11, 0.16), 16, 10, ush, 0.0)
			for tx in [-0.055, 0.055]:
				for tz in [0.49, 0.62]:
					Loft.tube(ua, [Vector3(tx, 0.55 - BODY_Y, tz), Vector3(tx * 1.05, 0.5 - BODY_Y, tz), Vector3(tx * 1.08, 0.46 - BODY_Y, tz + 0.005)],
						[0.016, 0.013, 0.011], 8, func(p: Vector3, _k: float) -> Color: return Color(0, 0, 1, 0.2), 0.0)
	)

	# ------------------------------------------------ pescoço
	neck = _node(body, Vector3(0, 1.12 - BODY_Y, -0.78), Vector3(0.2, 0, 0))
	var crest := 0.07 if bull else 0.0
	_mesh(neck, "neck", func(accs: Dictionary) -> void:
		var secs := [
			[-0.66, 0.12, -0.12, 0.105, 0.0, 2.2],
			[-0.58, 0.13 + crest * 0.3, -0.19, 0.12, -0.1, 2.3],
			[-0.46, 0.14 + crest * 0.7, -0.26, 0.13, -0.2, 2.3],
			[-0.32, 0.155 + crest, -0.33, 0.145, -0.3, 2.3],
			[-0.16, 0.175 + crest, -0.39, 0.165, -0.3, 2.4],
			[0.0, 0.2 + crest * 0.8, -0.43, 0.19, -0.3, 2.4],
			[0.16, 0.22, -0.45, 0.2, -0.3, 2.4],
		]
		Loft.loft(_a(accs, "coat"), secs, 26, 2, Transform3D(), _shade_for(neck, "neck"), Callable(), 0.0, false)
	)

	# ------------------------------------------------ cabeça
	head = _node(neck, Vector3(0, 0.02, -0.6), Vector3(-1.2, 0, 0))
	if calf:
		head.scale = Vector3.ONE * 1.22
	_mesh(head, "head", func(accs: Dictionary) -> void:
		var secs := [
			[-0.572, 0.03, -0.04, 0.06, 0.0, 2.0],
			[-0.55, 0.07, -0.062, 0.096, -0.1, 2.7],
			[-0.49, 0.086, -0.072, 0.102, -0.1, 2.8],
			[-0.42, 0.09, -0.076, 0.093, 0.0, 2.5],
			[-0.34, 0.095, -0.088, 0.092, 0.0, 2.4],
			[-0.25, 0.105, -0.118, 0.106, 0.1, 2.4],
			[-0.16, 0.115, -0.152, 0.128, 0.2, 2.4],
			[-0.08, 0.118, -0.162, 0.136, 0.3, 2.5],
			[0.0, 0.105, -0.142, 0.125, 0.3, 2.5],
			[0.08, 0.085, -0.12, 0.105, 0.2, 2.2],
		]
		var bump := func(p: Vector3) -> float:
			var d := 0.0
			for sx in [-1.0, 1.0]:
				d += 0.022 * exp(-(p - Vector3(sx * 0.12, 0.03, -0.14)).length_squared() / 0.0012)   # órbitas
				d -= 0.016 * exp(-(p - Vector3(sx * 0.046, 0.045, -0.56)).length_squared() / 0.0003)  # narinas
				d += 0.012 * exp(-(p - Vector3(sx * 0.1, -0.1, -0.1)).length_squared() / 0.004)     # bochechas
			# crista entre os chifres e o "remoinho" da testa
			d += 0.012 * exp(-(p - Vector3(0, 0.11, 0.02)).length_squared() / 0.002)
			return d
		var hs := _shade_for(head, "head")
		var shade := func(p: Vector3, s: float, c: float, k: float) -> Color:
			var col: Color = hs.call(p, s, c, k)
			if p.z < -0.47:
				col.b = clampf((-0.47 - p.z) * 30.0, 0.0, 1.0)
			return col
		Loft.loft(_a(accs, "coat"), secs, 28, 3, Transform3D(), shade, bump, 1.0)
		# olhos (de lado, saltados), boca por dentro e narinas escuras
		var ea := _a(accs, "eye")
		for sx in [-1.0, 1.0]:
			Loft.ellipsoid(ea, Transform3D(Basis.from_euler(Vector3(0, sx * 0.4, 0)), Vector3(sx * 0.128, 0.035, -0.145)), Vector3(0.017, 0.021, 0.024), 10, 6,
				func(_p, _s, _c, _k): return Color(1, 1, 1))
			Loft.ellipsoid(ea, Transform3D(Basis.from_euler(Vector3(0, 0, sx * 0.5)), Vector3(sx * 0.046, 0.035, -0.566)), Vector3(0.018, 0.009, 0.01), 8, 4,
				func(_p, _s, _c, _k): return Color(1, 1, 1))
		Loft.ellipsoid(_a(accs, "mouth"), Transform3D(Basis(), Vector3(0, -0.055, -0.38)), Vector3(0.06, 0.025, 0.15), 10, 6,
			func(_p, _s, _c, _k): return Color(1, 1, 1))
		# chifres: sobem de um nó que anula a inclinação da cabeça em pé
		if horns > 0:
			var hr := _a(accs, "horn")
			var tilt := Basis.from_euler(Vector3(1.0, 0, 0))
			var pal := colors
			for sx in [-1.0, 1.0]:
				var path: Array = []
				var rad: Array = []
				var pts: Array
				var r0: float
				if horns == 2:
					pts = [Vector3(0, 0, 0), Vector3(0.1, 0.0, -0.01), Vector3(0.22, 0.012, -0.04), Vector3(0.36, 0.035, -0.07),
						Vector3(0.5, 0.075, -0.09), Vector3(0.62, 0.135, -0.09), Vector3(0.7, 0.21, -0.07), Vector3(0.745, 0.3, -0.03)]
					r0 = 0.048 if not bull else 0.056
				else:
					pts = [Vector3(0, 0, 0), Vector3(0.06, 0.01, -0.005), Vector3(0.12, 0.0, -0.03), Vector3(0.16, -0.025, -0.07),
						Vector3(0.165, -0.06, -0.11), Vector3(0.15, -0.09, -0.13)]
					r0 = 0.034 if not bull else 0.044
				var sc := 0.9 + 0.12 * float(variant % 3)
				for i in pts.size():
					var q: Vector3 = pts[i] * sc
					path.append(Vector3(0.1 * sx, 0.075, 0.01) + tilt * Vector3(q.x * sx, q.y, q.z))
					var f := float(i) / float(pts.size() - 1)
					rad.append(lerpf(r0, 0.006, pow(f, 0.9)))
				Loft.tube(hr, path, rad, 12, func(p: Vector3, k: float) -> Color:
					var base: Color = pal.horn
					var col := base.lerp(Color(0.62, 0.55, 0.42), k * 0.6).lerp(pal.tip, smoothstep(0.62, 1.0, k))
					# anéis de crescimento e veios
					col = col.darkened(0.12 * (0.5 + 0.5 * sin(k * 60.0)) * (1.0 - k))
					col = col.darkened(0.1 * absf(sin(p.x * 140.0 + p.z * 90.0)))
					return col)
	)

	# mandíbula (mastiga de lado) e língua
	jaw = _node(head, Vector3(0, -0.068, -0.1))
	_mesh(jaw, "jaw", func(accs: Dictionary) -> void:
		var secs := [
			[-0.46, -0.004, -0.014, 0.03, 0.0, 2.0],
			[-0.44, 0.004, -0.034, 0.062, 0.0, 2.5],
			[-0.37, 0.006, -0.042, 0.07, 0.0, 2.6],
			[-0.26, 0.004, -0.038, 0.066, 0.0, 2.5],
			[-0.12, 0.008, -0.055, 0.085, 0.0, 2.4],
			[0.02, 0.012, -0.07, 0.1, 0.0, 2.4],
		]
		var js := _shade_for(jaw, "head")
		var shade := func(p: Vector3, s: float, c: float, k: float) -> Color:
			var col: Color = js.call(p, s, c, k)
			if p.z < -0.36 and s > -0.2:
				col.b = 0.85
			return col
		Loft.loft(_a(accs, "coat"), secs, 18, 2, Transform3D(), shade, Callable(), 1.0)
	)
	tongue = _node(head, Vector3(0, -0.07, -0.42))
	_mesh(tongue, "tongue", func(accs: Dictionary) -> void:
		Loft.tube(_a(accs, "tongue"), [Vector3(0, 0, 0.08), Vector3(0, 0.0, 0.0), Vector3(0, 0.005, -0.06), Vector3(0, 0.015, -0.1)],
			[0.022, 0.024, 0.02, 0.01], 10, func(_p, _k): return Color(1, 1, 1), 0.0, 0.45)
	)
	tongue.visible = false

	# orelhas
	for sx in [-1.0, 1.0]:
		var ear := _node(head, Vector3(sx * 0.122, -0.01, 0.0), Vector3(0.0, sx * -0.25, sx * -0.35))
		ears.append(ear)
		_mesh(ear, "ear%d" % int(sx), func(accs: Dictionary) -> void:
			var pts: Array = []
			for q in [Vector3(0, 0, 0.028), Vector3(0.06, 0, 0.05), Vector3(0.13, 0, 0.05), Vector3(0.19, 0, 0.022), Vector3(0.205, 0, -0.002),
				Vector3(0.18, 0, -0.025), Vector3(0.11, 0, -0.042), Vector3(0.05, 0, -0.036), Vector3(0, 0, -0.022)]:
				pts.append(Vector3(q.x * sx, 0, q.z))
			var es := _shade_for(ear, "ear")
			Loft.leaf(_a(accs, "coat"), Transform3D(Basis.from_euler(Vector3(-0.5, 0, 0)), Vector3.ZERO), pts, 0.009, es, 4.0, 0.012)
		)

	# ------------------------------------------------ cauda
	var tp: Node3D = _node(body, Vector3(0, 1.27 - BODY_Y, 0.93), Vector3(-0.95, 0, 0))
	var seg_rot := [0.0, 0.5, 0.3, 0.12, 0.05]
	for i in 5:
		var seg := tp if i == 0 else _node(tail[i - 1], Vector3(0, -0.17, 0), Vector3(seg_rot[i], 0, 0))
		tail.append(seg)
		var r0 := 0.042 - i * 0.004
		var last := i == 4
		_mesh(seg, "tail%d" % i, func(accs: Dictionary) -> void:
			var ts := _shade_for(seg, "tail")
			Loft.tube(_a(accs, "coat"), [Vector3(0, 0.02, 0), Vector3(0, -0.09, 0), Vector3(0, -0.19, 0)], [r0, r0 * 0.93, r0 * 0.88], 10,
				func(p: Vector3, k: float) -> Color: return ts.call(p, 0.0, 0.0, k), 3.0)
			if last:
				# vassoura: tufo de pelos compridos
				var ws := _shade_for(seg, "switch")
				var sw := func(p: Vector3, s: float, c: float, k: float) -> Color: return ws.call(p, s, c, k)
				Loft.ellipsoid(_a(accs, "coat"), Transform3D(Basis.from_euler(Vector3(PI / 2, 0, 0)), Vector3(0, -0.34, 0)), Vector3(0.066, 0.06, 0.2), 12, 8, sw, 3.0)
				for j in 16:
					var ang := TAU * float(j) / 16.0 + 0.3 * float(j % 2)
					var o := Vector3(cos(ang), 0, sin(ang)) * (0.03 + 0.012 * float(j % 3))
					Loft.tube(_a(accs, "coat"), [Vector3(0, -0.24, 0) + o, Vector3(0, -0.4, 0) + o * 1.3, Vector3(0, -0.53 - 0.025 * (j % 4), 0) + o * 0.8],
						[0.016, 0.012, 0.003], 5, func(p: Vector3, k: float) -> Color: return ws.call(p, 0.0, 0.0, k), 3.0)
		)

	# ------------------------------------------------ pernas
	# frente: ombro -> joelho (dobra para trás) -> boleto -> unhas
	# trás: anca -> jarrete (dobra o contrário) -> boleto -> unhas
	var down := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0))
	for li in 4:
		var front := li < 2
		var sx := -1.0 if li % 2 == 0 else 1.0
		var piv := Vector3(sx * 0.165 * wk, 1.06, -0.6) if front else Vector3(sx * 0.19 * wk, 1.1, 0.6)
		var up := _node(body, piv - Vector3(0, BODY_Y, 0), Vector3(0.0 if front else -0.3, 0, 0))
		up.scale = Vector3(1, leg_k, 1)
		var upper_len := 0.63 if front else 0.607
		var lo := _node(up, Vector3(0, -upper_len, 0), Vector3(0.0 if front else 0.3, 0, 0))
		legs.append(up)
		lower.append(lo)
		var nm := "leg%d" % li
		_mesh(up, nm + "u", func(accs: Dictionary) -> void:
			var secs: Array
			if front:
				secs = [[0.0, 0.12, -0.12, 0.1, 0.0, 2.4], [0.2, 0.11, -0.115, 0.095, 0.0, 2.4], [0.28, 0.09, -0.125, 0.085, -0.2, 2.5],
					[0.38, 0.072, -0.072, 0.07, 0.0, 2.4], [0.5, 0.054, -0.05, 0.055, 0.0, 2.6], [0.6, 0.05, -0.048, 0.056, 0.0, 2.8],
					[0.66, 0.045, -0.042, 0.05, 0.0, 2.6]]
			else:
				secs = [[0.0, 0.17, -0.17, 0.13, 0.0, 2.4], [0.15, 0.16, -0.17, 0.125, 0.0, 2.4], [0.3, 0.12, -0.13, 0.105, 0.0, 2.4],
					[0.4, 0.08, -0.1, 0.08, 0.0, 2.4], [0.5, 0.055, -0.07, 0.06, 0.0, 2.6], [0.58, 0.045, -0.078, 0.052, 0.0, 2.8],
					[0.64, 0.04, -0.05, 0.048, 0.0, 2.6]]
			Loft.loft(_a(accs, "coat"), secs, 16, 2, Transform3D(down, Vector3.ZERO), _shade_for(up, "leg"), Callable(), 2.0)
		)
		var ground := -(1.06 - 0.63) if front else -(1.1 - 0.607 * cos(0.3))
		_mesh(lo, nm + "l", func(accs: Dictionary) -> void:
			var L := -ground
			var secs := [[0.0, 0.045, -0.05, 0.052, 0.0, 2.6], [0.07, 0.036, -0.038, 0.042, 0.0, 2.6], [0.17, 0.03, -0.033, 0.034, 0.0, 2.6],
				[L - 0.15, 0.032, -0.035, 0.036, 0.0, 2.6], [L - 0.11, 0.043, -0.047, 0.046, 0.0, 2.6], [L - 0.07, 0.038, -0.04, 0.044, 0.0, 2.6],
				[L - 0.045, 0.034, -0.03, 0.045, 0.0, 2.6]]
			Loft.loft(_a(accs, "coat"), secs, 14, 2, Transform3D(down, Vector3.ZERO), _shade_for(lo, "leg"), Callable(), 2.0)
			# unhas fendidas: duas metades com a pinça para a frente; unhas de trás
			var pal := colors
			var hcol: Color = pal.hoof
			if breed == "hereford":
				hcol = Color(0.42, 0.36, 0.28)
			var ha := _a(accs, "hoof")
			for cx in [-1.0, 1.0]:
				var csecs := [[0.04, 0.05, 0.0, 0.016, 0.0, 2.6], [0.0, 0.075, 0.0, 0.024, 0.0, 3.0], [-0.04, 0.052, 0.0, 0.023, 0.0, 3.0],
					[-0.07, 0.022, 0.0, 0.014, 0.0, 2.6], [-0.08, 0.006, 0.0, 0.004, 0.0, 2.0]]
				var hsh := func(p: Vector3, s: float, _c: float, _k: float) -> Color:
					var hy := p.y - ground
					var col := hcol.darkened(0.25 * clampf(1.0 - hy / 0.07, 0.0, 1.0))
					col = col.lerp(Color(0.5, 0.42, 0.32), 0.3 * clampf(1.0 - hy / 0.025, 0.0, 1.0))
					return col.darkened(0.08 * absf(sin(hy * 400.0)))
				Loft.loft(ha, csecs, 12, 2, Transform3D(Basis(), Vector3(cx * 0.025, ground, -0.005)), hsh, Callable(), 0.0)
				Loft.ellipsoid(ha, Transform3D(Basis(), Vector3(cx * 0.026, ground + 0.1, 0.042)), Vector3(0.011, 0.014, 0.016), 8, 5,
					func(_p, _s, _c, _k): return hcol.darkened(0.2))
		)


# ---------------------------------------------------------------- carniça
func _open_mask(q: Vector3) -> float:
	if q.x < 0.04:
		return 0.0
	var e := pow((q.z + 0.05) / 0.5, 2.0) + pow((q.y - 0.93) / 0.34, 2.0)
	e += _ln.get_noise_3d(q.x * 9.0, q.y * 9.0, q.z * 9.0) * 0.35
	return 1.0 if e < 1.0 else 0.0


## Seção do tronco num z (interpolação linear das seções) e ponto no ângulo.
static func _sec_point(secs: Array, z: float, ang: float) -> Vector3:
	var a: Array = secs[0]
	var b: Array = secs[secs.size() - 1]
	for i in secs.size() - 1:
		if z >= float(secs[i][0]) and z <= float(secs[i + 1][0]):
			a = secs[i]
			b = secs[i + 1]
			break
	var f := clampf((z - float(a[0])) / maxf(float(b[0]) - float(a[0]), 1e-4), 0.0, 1.0)
	var top := lerpf(a[1], b[1], f)
	var bot := lerpf(a[2], b[2], f)
	var hw := lerpf(a[3], b[3], f)
	var wy := lerpf(a[4], b[4], f)
	var pq := lerpf(a[5], b[5], f)
	var cy := (top + bot) * 0.5
	var hh := (top - bot) * 0.5
	var sn := sin(ang)
	var cs := cos(ang)
	var ex := 2.0 / pq
	var wm := 1.0 - 0.15 * (sn - wy) * (sn - wy)
	return Vector3(hw * signf(cs) * pow(absf(cs), ex) * wm, cy + hh * signf(sn) * pow(absf(sn), ex), z)


## Abre o flanco de cima (o urubu come por ali): tira o couro, põe as
## costelas com restos de carne e a cavidade escura por dentro.
func _open_flank(accs: Dictionary, secs: Array) -> void:
	var ca: Dictionary = accs["coat"]
	var keep := PackedInt32Array()
	var idx: PackedInt32Array = ca.i
	var vv: PackedVector3Array = ca.v
	for t in range(0, idx.size(), 3):
		var inside := 0
		for j in 3:
			if _open_mask(vv[idx[t + j]] + Vector3(0, BODY_Y, 0)) > 0.0:
				inside += 1
		if inside < 2:
			keep.append(idx[t])
			keep.append(idx[t + 1])
			keep.append(idx[t + 2])
	ca.i = keep
	# cavidade (carne por dentro)
	var S := Basis().scaled(Vector3(0.9, 0.9, 0.94))
	var c := Vector3(0, 0.93, 0)
	var tf := Transform3D(S, -(S * c) + c - Vector3(0, BODY_Y, 0))
	var inner: Array = []
	for sc: Array in secs:
		inner.append(sc.duplicate())
	Loft.loft(_a(accs, "meat"), inner, 24, 2, tf, func(p: Vector3, _s: float, _c: float, _k: float) -> Color:
		return Color(0.5 + 0.5 * sin(p.z * 23.0), 0, 0.6, 0), Callable(), 0.0)
	# costelas: arcos do lombo até a barriga, do lado aberto
	var ba := _a(accs, "bone")
	var z := -0.42
	while z < 0.32:
		var path: Array = []
		var rad: Array = []
		for k in 9:
			var ang := lerpf(1.35, -0.95, float(k) / 8.0)
			var q := _sec_point(secs, z + 0.03 * float(k) / 8.0, ang)
			q = c + (q - c) * 0.965
			path.append(q - Vector3(0, BODY_Y, 0))
			rad.append(lerpf(0.02, 0.014, float(k) / 8.0))
		Loft.tube(ba, path, rad, 7, func(p: Vector3, k2: float) -> Color:
			return Color(clampf(0.45 - k2 * 0.35, 0.0, 1.0), 0.0, 0.6, 0), 0.0, 0.55)
		z += 0.082
	# vértebras do lombo à mostra
	Loft.tube(ba, [Vector3(0.03, 1.24 - BODY_Y, -0.48), Vector3(0.03, 1.25 - BODY_Y, -0.1), Vector3(0.03, 1.27 - BODY_Y, 0.34)],
		[0.03, 0.03, 0.028], 8, func(_p, _k): return Color(0.8, 0, 0.5, 0), 0.0)


# ================================================================ ações
func moo(dur: float) -> void:
	_moo_t = dur


func bite() -> void:
	_bite = 1.0


func lick() -> void:
	_lick = 1.0


func toss_head() -> void:
	_toss = 1.0
	_toss_side = 1.0 if randf() < 0.5 else -1.0


func swish() -> void:
	_swish = 1.0
	_swish_side = 1.0 if randf() < 0.5 else -1.0


func flick_ear(i := -1) -> void:
	if i < 0:
		i = randi() % 2
	_ear_flick[i] = 1.0


func is_down() -> bool:
	return _lie_h > 0.95


func is_up() -> bool:
	return _lie_f < 0.02 and _lie_h < 0.02


## Boca aberta agora (para o som do mugido sair na hora certa).
func mouth_open() -> float:
	return _moo


# ================================================================ animação
func _process(delta: float) -> void:
	if dead or body == null:
		return
	_acc += delta
	_frame += 1
	var cam := get_viewport().get_camera_3d()
	if cam:
		var d2 := cam.global_position.distance_squared_to(global_position)
		var every := 1 if d2 < 1600.0 else (2 if d2 < 6400.0 else (4 if d2 < 25600.0 else 10))
		if (_frame + get_instance_id()) % every != 0:
			return
	delta = minf(_acc, 0.3)
	_acc = 0.0
	animate(delta)


func animate(delta: float) -> void:
	_t += delta
	var spd := speed
	# ---- deitar e levantar: frente primeiro ao deitar, traseiro primeiro ao levantar
	if lying:
		if _lie_f < 1.0:
			_lie_f = move_toward(_lie_f, 1.0, delta * 0.7)
		elif _lie_h < 1.0:
			_lie_h = move_toward(_lie_h, 1.0, delta * 0.8)
		spd = 0.0
	else:
		if _lie_h > 0.0:
			_lie_h = move_toward(_lie_h, 0.0, delta * 0.9)
		elif _lie_f > 0.0:
			_lie_f = move_toward(_lie_f, 0.0, delta * 0.8)
		if _lie_f > 0.0:
			spd = 0.0
	var lf := smoothstep(0.0, 1.0, _lie_f)
	var lh := smoothstep(0.0, 1.0, _lie_h)
	# ---- marcha
	var trot := spd > 2.6
	var stride := 1.35 if not trot else 2.1
	var freq := spd / stride
	phase = fmod(phase + delta * freq, 1.0)
	var amp := clampf(spd / 1.3, 0.0, 1.0) * (0.3 if not trot else 0.5)
	# passo lateral: TE 0, FE 0.25, TD 0.5, FD 0.75; trote: diagonais juntas
	var offs := [0.25, 0.75, 0.0, 0.5] if not trot else [0.0, 0.5, 0.5, 0.0]
	var duty := 0.65 if not trot else 0.45
	for i in 4:
		var p: float = fmod(phase + offs[i], 1.0)
		var sw: float
		var lift := 0.0
		if p < duty:
			sw = lerpf(1.0, -1.0, p / duty)
		else:
			var s := (p - duty) / (1.0 - duty)
			sw = lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, s))
			lift = sin(PI * s)
		var front := i < 2
		var rest_up := 0.0 if front else -0.3
		var rest_lo := 0.0 if front else 0.3
		var ux := rest_up + sw * amp
		var lx := rest_lo
		if front:
			lx += -lift * amp * 2.6
			ux += lift * amp * 0.5
		else:
			ux += lift * amp * 0.6
			lx += -lift * amp * 1.6
		# deitado: joelhos dobrados debaixo do peito, pernas de trás para um lado
		if front:
			ux = lerpf(ux, 0.95, lf)
			lx = lerpf(lx, -2.55, lf)
		else:
			ux = lerpf(ux, 1.15, lh)
			lx = lerpf(lx, -2.35, lh)
		legs[i].rotation.x = ux
		lower[i].rotation.x = lx
		var sgn := -1.0 if i % 2 == 0 else 1.0
		legs[i].rotation.z = (sgn * 0.35 * lh * (1.0 if sgn == _side else 0.4)) if not front else sgn * 0.08 * lf
	# corpo: balanço do passo, deitar, respiração
	var bob := (absf(sin(phase * TAU * 2.0)) * 0.025 if not trot else absf(sin(phase * TAU * 2.0)) * 0.05) * clampf(spd, 0.0, 1.5)
	var dy_f := lf * 0.5
	var dy_h := lh * 0.52
	body.position.y = BODY_Y + (leg_k - 1.0) * 1.0 + bob - (dy_f + dy_h) * 0.5 * leg_k
	body.rotation.x = -atan((dy_f - dy_h) / 1.25)
	body.rotation.z = lerpf(sin(phase * TAU) * 0.02 * amp - turn * 0.04, _side * 0.1, lh)
	var breath := sin(_t * (1.6 if spd < 2.0 else 3.4))
	body.scale = Vector3(1.0 + 0.012 * breath, 1.0 + 0.006 * breath, 1.0)
	# ---- cabeça: pastar, beber, alerta, mugir, olhar
	_gr = move_toward(_gr, graze, delta * 1.4)
	_dr = move_toward(_dr, drink, delta * 1.2)
	_al = move_toward(_al, alert, delta * 2.5)
	if _moo_t > 0.0:
		_moo_t -= delta
		_moo = move_toward(_moo, 1.0, delta * 4.0)
	else:
		_moo = move_toward(_moo, 0.0, delta * 2.5)
	var gs := smoothstep(0.0, 1.0, _gr) * (1.0 - _moo)
	var ds := smoothstep(0.0, 1.0, _dr) * (1.0 - _moo)
	var nx := 0.2
	var hx := -1.2
	nx = lerpf(nx, -1.05, gs)
	hx = lerpf(hx, -0.45, gs)
	nx = lerpf(nx, -0.62, ds)
	hx = lerpf(hx, -0.8, ds)
	nx += _al * 0.3 * (1.0 - gs)
	hx += _al * 0.08
	nx = lerpf(nx, 0.38, _moo)
	hx = lerpf(hx, -0.62, _moo)
	# deitada: cabeça baixa, às vezes encostada no flanco (dormindo)
	nx = lerpf(nx, -0.15, lh * (1.0 - _moo))
	# aceno do passo e o puxão ao arrancar o capim
	nx += sin(phase * TAU * 2.0) * 0.06 * amp * (1.0 - gs)
	if _bite > 0.0:
		_bite = maxf(0.0, _bite - delta * 3.2)
		var b := sin(PI * (1.0 - _bite))
		nx += b * 0.1 * gs
		hx -= b * 0.18 * gs
	if _toss > 0.0:
		_toss = maxf(0.0, _toss - delta * 2.2)
	var toss := sin(PI * (1.0 - _toss)) * _toss_side if _toss > 0.0 else 0.0
	_yaw = move_toward(_yaw, clampf(look_yaw, -0.85, 0.85) * (1.0 - gs * 0.6), delta * 1.8)
	neck.rotation = Vector3(nx, _yaw * 0.6 + toss * 0.55, -toss * 0.2)
	head.rotation = Vector3(hx, _yaw * 0.4 + sin(_t * 0.37 + _seed_f) * 0.05, toss * 0.4 + _moo * sin(_t * 9.0) * 0.03)
	# ---- mandíbula: ruminar (mastiga de lado), mugir (abre), pastar (fecha no capim)
	var chew := 0.0
	var chew_side := 0.0
	if chewing or gs > 0.5:
		_chew_ph += delta * (1.15 if chewing else 1.6) * TAU
		chew = (0.5 + 0.5 * sin(_chew_ph)) * 0.07
		chew_side = sin(_chew_ph + 0.9) * 0.05 * (1.0 if chewing else 0.4)
	jaw.rotation = Vector3(chew + _moo * 0.32 + (_bite * 0.12 * gs), chew_side, 0)
	# ---- língua: lambe a narina de vez em quando
	if _lick > 0.0:
		_lick = maxf(0.0, _lick - delta * 1.4)
		var lk := sin(PI * (1.0 - _lick))
		tongue.visible = true
		tongue.position = Vector3(0, -0.07 + lk * 0.03, -0.42 - lk * 0.12)
		tongue.rotation = Vector3(lk * 0.9, sin(_t * 6.0) * 0.4 * lk, 0)
		jaw.rotation.x += lk * 0.1
	else:
		tongue.visible = false
	# ---- orelhas: para a frente no alerta, abanando as moscas
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		_ear_flick[i] = maxf(0.0, _ear_flick[i] - delta * 5.0)
		var fl: float = sin(PI * (1.0 - _ear_flick[i])) if _ear_flick[i] > 0.0 else 0.0
		ears[i].rotation = Vector3(_al * 0.5 + fl * 0.5 - lh * 0.15, sx * (-0.25 - _al * 0.45 + fl * 0.4), sx * (-0.35 + _al * 0.15 - fl * 0.3 - _moo * 0.25))
	# ---- cauda: balança, espanta moscas, levanta no trote
	if _swish > 0.0:
		_swish = maxf(0.0, _swish - delta * 0.9)
	var sw_amp := _swish * 0.7
	for i in tail.size():
		var lag := float(i) * 0.55
		var z := sin(_t * 1.3 + _seed_f - lag) * 0.05 + sin(_t * 7.0 - lag) * sw_amp * _swish_side
		tail[i].rotation.z = z * (0.4 + 0.25 * i)
		if i == 0:
			tail[i].rotation.x = -0.95 - (0.25 if trot else 0.0) + lh * 0.25
	# o controle consome as ações já usadas
	turn = 0.0


# ================================================================ morte
## Pose de bicho morto: deitado de lado, pernas duras, pescoço para trás.
## bloat 0..1 (inchado depois de uns dias ao sol).
func set_dead_pose(side := 1.0, bloat := 0.0, t := 1.0) -> void:
	dead = true
	if rig == null:
		_build()
	var th := side * 1.5 * t
	var c := Vector3(0, body.position.y, 0)
	rig.rotation = Vector3(0, 0, th)
	var lay_h := 0.33 + bloat * 0.06
	var target_y := lerpf(c.y, lay_h, t)
	rig.position = Vector3(c.y * sin(th) * size, (target_y - c.y * cos(th)) * size, 0)
	body.scale = Vector3(1.0 + 0.22 * bloat, 1.0 + 0.12 * bloat, 1.0 + 0.03 * bloat)
	body.rotation = Vector3.ZERO
	neck.rotation = Vector3(lerpf(0.2, 0.55, t), 0, side * -0.25 * t)
	head.rotation = Vector3(lerpf(-1.2, -0.5, t), 0, 0)
	jaw.rotation = Vector3(0.12 * t, 0, 0)
	for i in 4:
		var front := i < 2
		var spread := (0.25 + 0.25 * bloat) * (1.0 if front else -1.0)
		legs[i].rotation = Vector3(lerpf(legs[i].rotation.x, spread + (0.0 if front else -0.1), t), 0, 0)
		lower[i].rotation = Vector3(lerpf(lower[i].rotation.x, (-0.15 if front else 0.15) * (1.0 - bloat), t), 0, 0)
	for i in tail.size():
		tail[i].rotation.z = 0.0
	tail[0].rotation.x = -1.4


func play_death(side := 1.0) -> void:
	if dead:
		return
	dead = true
	var tw := create_tween()
	tw.tween_method(func(v: float): set_dead_pose(side, 0.0, v), 0.0, 1.0, 1.1).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
