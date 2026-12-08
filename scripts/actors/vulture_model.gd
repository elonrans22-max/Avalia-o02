class_name VultureModel
extends Node3D
## Urubu-de-cabeça-vermelha procedural (olha para -Z): corpo de penas escuras
## com borda castanha nas coberteiras, cabeça pelada vermelha e enrugada,
## bico cor de marfim curvo com a narina vazada, colar de penas na base do
## pescoço, asas compridas com os "dedos" das rêmiges primárias separados,
## de duas cores por baixo (coberteiras pretas, penas de voo prateadas),
## cauda arredondada e pernas claras.
##
## Poses misturadas por pesos: pousado (corpo empinado, asas fechadas ao
## lado do corpo), voo (asas abertas em V raso, cauda aberta), bater de asas,
## asas entreabertas caídas (disputa na carniça), asas abertas ao sol,
## pescoço esticado comendo (bica e puxa a carne), chiado (bico aberto).

var juvenile := false
var seed_v := 0

var body: Node3D
var neck: Node3D
var head: Node3D
var beak_low: Node3D
var tail: Node3D
var wings: Array[Node3D] = []     # ombro (asa interna)
var hands: Array[Node3D] = []     # mão (primárias)
var legs: Array[Node3D] = []

# --- o que o controle pede (0..1)
var fly := 0.0          # 0 pousado, 1 voando
var flap := 0.0         # amplitude do bater de asas
var flap_rate := 2.6    # batidas por segundo
var mantle := 0.0       # asas entreabertas e caídas, corpo baixo
var sun := 0.0          # asas abertas ao sol, pousado
var feed := 0.0         # pescoço esticado para baixo
var hiss := 0.0         # bico aberto, pescoço para a frente
var flare := 0.0        # pouso: corpo empinado, asas para a frente, pernas abaixadas
var look := 0.0         # vira a cabeça (rad)
var hop := 0.0          # pulinho (0..1, consumido)

var _t := 0.0
var _ph := 0.0
var _tear := 0.0
var _shake := 0.0
var _mat: ShaderMaterial
var _acc := 0.0
var _frame := 0

static var _cache := {}
static var _mats := {}


func _ready() -> void:
	if body == null:
		_build()


func _feather_mat() -> ShaderMaterial:
	var key := "j" if juvenile else "a"
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/char/feather.gdshader")
		m.set_shader_parameter("juvenile", 1.0 if juvenile else 0.0)
		_mats[key] = m
	return _mats[key]


func _bill_mat() -> StandardMaterial3D:
	var key := "bill_j" if juvenile else "bill"
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.35
		_mats[key] = m
	return _mats[key]


func _eye_mat() -> StandardMaterial3D:
	if not _mats.has("eye"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.12, 0.07, 0.04)
		m.roughness = 0.05
		m.metallic_specular = 0.9
		_mats["eye"] = m
	return _mats["eye"]


func _node(parent: Node3D, pos: Vector3, rot := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation = rot
	parent.add_child(n)
	return n


func _mesh(n: Node3D, key: String, build: Callable) -> void:
	var k := key + ("_j" if juvenile else "")
	var mesh: ArrayMesh
	if _cache.has(k):
		mesh = _cache[k]
	else:
		var accs := {"f": Loft.acc(), "b": Loft.acc(), "e": Loft.acc()}
		build.call(accs)
		mesh = ArrayMesh.new()
		Loft.commit(accs.f, mesh, _feather_mat())
		Loft.commit(accs.b, mesh, _bill_mat())
		Loft.commit(accs.e, mesh, _eye_mat())
		_cache[k] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.visibility_range_end = 380.0
	n.add_child(mi)


static func _col(r: float, g: float, b: float, a := 0.0) -> Callable:
	return func(_p, _s = 0.0, _c = 0.0, _k = 0.0) -> Color: return Color(r, g, b, a)


func _build() -> void:
	body = _node(self, Vector3(0, 0.3, 0))
	# ------------------------------------------------ corpo
	_mesh(body, "body", func(a: Dictionary) -> void:
		var secs := [
			[-0.2, 0.03, -0.02, 0.03, 0.0, 2.0],
			[-0.17, 0.06, -0.07, 0.07, -0.2, 2.2],
			[-0.1, 0.08, -0.1, 0.095, -0.3, 2.2],
			[0.0, 0.085, -0.09, 0.1, -0.2, 2.2],
			[0.1, 0.07, -0.065, 0.085, 0.0, 2.2],
			[0.18, 0.045, -0.04, 0.055, 0.0, 2.2],
			[0.23, 0.02, -0.015, 0.03, 0.0, 2.0],
		]
		Loft.loft(a.f, secs, 18, 2, Transform3D(), func(p: Vector3, s: float, _c: float, _k: float) -> Color:
			return Color(0, 0.6 if s > 0.0 else 0.2, 0, 0), Callable(), 0.0)
		# colar de penas eriçadas na base do pescoço
		Loft.ellipsoid(a.f, Transform3D(Basis(), Vector3(0, 0.03, -0.17)), Vector3(0.06, 0.055, 0.04), 12, 6, _col(0, 0.4, 0), 0.0,
			func(p: Vector3) -> float: return 0.006 * sin(atan2(p.x, p.y) * 11.0)))
	# ------------------------------------------------ pescoço e cabeça
	neck = _node(body, Vector3(0, 0.04, -0.17), Vector3(0.35, 0, 0))
	_mesh(neck, "neck", func(a: Dictionary) -> void:
		Loft.tube(a.f, [Vector3(0, 0, 0.02), Vector3(0, 0.0, -0.04), Vector3(0, 0.005, -0.08)], [0.03, 0.022, 0.02], 10, _col(0, 0, 0.85), 0.0))
	head = _node(neck, Vector3(0, 0.005, -0.085), Vector3(-0.35, 0, 0))
	beak_low = _node(head, Vector3(0, -0.012, -0.055))
	_mesh(head, "head", func(a: Dictionary) -> void:
		var secs := [
			[-0.055, 0.012, -0.012, 0.012, 0.0, 2.0],
			[-0.045, 0.018, -0.016, 0.018, 0.0, 2.2],
			[-0.02, 0.024, -0.02, 0.024, 0.0, 2.2],
			[0.01, 0.028, -0.022, 0.026, 0.0, 2.2],
			[0.03, 0.022, -0.018, 0.022, 0.0, 2.2],
			[0.045, 0.01, -0.008, 0.012, 0.0, 2.0],
		]
		Loft.loft(a.f, secs, 14, 2, Transform3D(), _col(0, 0, 1), func(p: Vector3) -> float: return 0.002 * sin(p.z * 300.0) * sin(p.x * 200.0), 0.0)
		# bico: marfim com ponta em gancho, base (cera) avermelhada; narina vazada escura
		var bill := Color(0.86, 0.82, 0.7) if not juvenile else Color(0.25, 0.22, 0.2)
		Loft.tube(a.b, [Vector3(0, 0.004, -0.045), Vector3(0, 0.006, -0.065), Vector3(0, 0.004, -0.08), Vector3(0, -0.004, -0.09), Vector3(0, -0.014, -0.092)],
			[0.011, 0.01, 0.008, 0.005, 0.0015], 8, func(_p: Vector3, k: float) -> Color: return bill.lerp(Color(0.6, 0.25, 0.2), clampf(0.3 - k, 0.0, 1.0) * 2.0), 0.0, 0.8)
		for sx in [-1.0, 1.0]:
			Loft.ellipsoid(a.e, Transform3D(Basis(), Vector3(sx * 0.0095, 0.009, -0.065)), Vector3(0.002, 0.003, 0.006), 6, 4, _col(1, 1, 1))
			Loft.ellipsoid(a.e, Transform3D(Basis(), Vector3(sx * 0.02, 0.012, -0.03)), Vector3(0.006, 0.006, 0.006), 8, 5, _col(1, 1, 1))
	)
	_mesh(beak_low, "beak_low", func(a: Dictionary) -> void:
		var bill := Color(0.82, 0.78, 0.66) if not juvenile else Color(0.25, 0.22, 0.2)
		Loft.tube(a.b, [Vector3(0, 0, 0.012), Vector3(0, -0.002, -0.015), Vector3(0, -0.004, -0.03)], [0.008, 0.006, 0.002], 6, func(_p, _k): return bill, 0.0, 0.7))
	# ------------------------------------------------ cauda
	tail = _node(body, Vector3(0, 0.02, 0.2), Vector3(-0.1, 0, 0))
	_mesh(tail, "tail", func(a: Dictionary) -> void:
		var pts: Array = []
		for i in 13:
			var ang := lerpf(-0.55, 0.55, float(i) / 12.0)
			var r := 0.27 + 0.012 * cos(float(i) * 2.7)
			pts.append(Vector3(sin(ang) * r * 0.55, 0, cos(ang) * r))
		pts.append(Vector3(0.035, 0, 0))
		pts.append(Vector3(-0.035, 0, 0))
		Loft.leaf(a.f, Transform3D(), pts, 0.006, func(p: Vector3, _s: float, _c: float, _k: float) -> Color:
			return Color(clampf(p.z * 4.0, 0.0, 1.0), 0.3, 0, 0), 0.0, 0.0))
	# ------------------------------------------------ asas
	for sx in [-1.0, 1.0]:
		var w := _node(body, Vector3(sx * 0.06, 0.05, -0.09))
		var hnd := _node(w, Vector3(sx * 0.36, 0, 0.0))
		wings.append(w)
		hands.append(hnd)
		_mesh(w, "arm%d" % int(sx), func(a: Dictionary) -> void:
			# asa interna: bordo de ataque grosso, secundárias com pontas
			var pts: Array = []
			pts.append(Vector3(0, 0, -0.035))
			pts.append(Vector3(0.12, 0, -0.05))
			pts.append(Vector3(0.26, 0, -0.055))
			pts.append(Vector3(0.37, 0, -0.05))
			pts.append(Vector3(0.38, 0, 0.2))
			for i in 9:
				var x := 0.36 - float(i) * 0.042
				pts.append(Vector3(x, 0, 0.235 + 0.012 * float(i % 2)))
				pts.append(Vector3(x - 0.021, 0, 0.215))
			pts.append(Vector3(0.0, 0, 0.16))
			var mp: Array = []
			for q in pts:
				mp.append(Vector3(q.x * sx, 0, q.z))
			Loft.leaf(a.f, Transform3D(), mp, 0.008, func(p: Vector3, _s: float, _c: float, _k: float) -> Color:
				return Color(clampf((p.z - 0.04) * 8.0, 0.0, 1.0), 0.8, 0, 0), 0.0, 0.004)
			Loft.tube(a.f, [Vector3(0, 0.0, -0.03), Vector3(0.18 * sx, 0.004, -0.045), Vector3(0.37 * sx, 0.0, -0.045)], [0.022, 0.016, 0.012], 8, _col(0, 0.7, 0), 0.0, 0.5)
		)
		_mesh(hnd, "hand%d" % int(sx), func(a: Dictionary) -> void:
			# mão: base larga e seis primárias separadas como dedos
			var base: Array = [Vector3(0, 0, -0.045), Vector3(0.12, 0, -0.045), Vector3(0.2, 0, -0.035), Vector3(0.24, 0, 0.0),
				Vector3(0.22, 0, 0.12), Vector3(0.12, 0, 0.18), Vector3(0.0, 0, 0.2)]
			var mp: Array = []
			for q in base:
				mp.append(Vector3(q.x * sx, 0, q.z))
			Loft.leaf(a.f, Transform3D(), mp, 0.007, func(p: Vector3, _s: float, _c: float, _k: float) -> Color:
				return Color(clampf((p.z + 0.01) * 7.0, 0.0, 1.0), 0.7, 0, 0), 0.0, 0.003)
			for i in 6:
				var ang := -0.32 + float(i) * 0.14
				var L := 0.2 + 0.06 * sin(float(i) / 5.0 * PI) - 0.012 * float(i)
				var root := Vector3(0.18 + 0.01 * float(i), 0, -0.025 + float(i) * 0.035)
				var dir := Vector3(cos(ang), 0, sin(ang))
				var side := Vector3(-dir.z, 0, dir.x)
				var fp: Array = []
				for t in [0.0, 0.25, 0.6, 0.9, 1.0]:
					var wdt: float = (0.036 if t < 0.5 else lerpf(0.036, 0.012, (t - 0.5) / 0.5)) * (1.0 if t > 0.0 else 0.9)
					fp.append(root + dir * L * t + side * wdt * 0.5)
				for t in [1.0, 0.9, 0.6, 0.25, 0.0]:
					var wdt2: float = (0.034 if t < 0.5 else lerpf(0.034, 0.01, (t - 0.5) / 0.5))
					fp.append(root + dir * L * t - side * wdt2 * 0.5)
				var mf: Array = []
				for q in fp:
					mf.append(Vector3(q.x * sx, 0.002 * float(i), q.z))
				Loft.leaf(a.f, Transform3D(), mf, 0.004, _col(1, 0.2, 0), 0.0, 0.0)
		)
	# ------------------------------------------------ pernas
	for sx in [-1.0, 1.0]:
		var lg := _node(body, Vector3(sx * 0.035, -0.07, 0.03))
		legs.append(lg)
		_mesh(lg, "leg%d" % int(sx), func(a: Dictionary) -> void:
			var lc := Color(0.78, 0.68, 0.6)
			Loft.tube(a.f, [Vector3(0, 0.03, 0), Vector3(0, -0.06, 0.005)], [0.022, 0.018], 8, _col(0, 0.4, 0), 0.0)
			Loft.tube(a.b, [Vector3(0, -0.05, 0.005), Vector3(0, -0.15, 0.01), Vector3(0, -0.2, 0.0)], [0.009, 0.008, 0.008], 6, func(_p, _k): return lc, 0.0)
			for ang in [-0.45, 0.0, 0.45, PI]:
				var d := Vector3(sin(ang), 0, -cos(ang)) * (0.06 if ang != PI else 0.03)
				Loft.tube(a.b, [Vector3(0, -0.2, 0), Vector3(0, -0.205, 0) + d * 0.6, Vector3(0, -0.21, 0) + d], [0.006, 0.005, 0.003], 5, func(_p, _k): return lc.darkened(0.1), 0.0)
		)


# ================================================================ ações
func tear() -> void:
	_tear = 1.0


func shake() -> void:
	_shake = 1.0


# ================================================================ animação
func _process(delta: float) -> void:
	if body == null:
		return
	_acc += delta
	_frame += 1
	var cam := get_viewport().get_camera_3d()
	if cam:
		var d2 := cam.global_position.distance_squared_to(global_position)
		var every := 1 if d2 < 2500.0 else (2 if d2 < 10000.0 else 4)
		if (_frame + get_instance_id()) % every != 0:
			return
	delta = minf(_acc, 0.25)
	_acc = 0.0
	animate(delta)


func animate(delta: float) -> void:
	_t += delta
	_ph += delta * flap_rate * TAU * clampf(flap * 3.0, 0.0, 1.0)
	var perch := 1.0 - fly
	# corpo: empinado pousado, horizontal no voo, empina no pouso
	var hop_y := 0.0
	if hop > 0.0:
		hop = maxf(0.0, hop - delta * 2.2)
		hop_y = sin(PI * (1.0 - hop)) * 0.18
	body.position.y = lerpf(0.29 - mantle * 0.05 - feed * 0.03, 0.0, fly) + hop_y
	body.rotation.x = lerpf(0.5 - mantle * 0.25 - feed * 0.35, 0.0, fly) + flare * 0.55 + sin(_ph) * 0.04 * flap
	# asas: fechadas (deitadas ao lado do corpo) <-> abertas
	var open := clampf(fly + sun + mantle * 0.55 + flare * 0.6 + hop * 0.6, 0.0, 1.0)
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var beat := sin(_ph) * flap
		var dihedral := lerpf(-0.1, 0.18, fly) - mantle * 0.45 - sun * 0.05
		var q_open := Quaternion(Basis.from_euler(Vector3(flare * 0.3, sx * (-flare * 0.25), sx * (dihedral + beat * 0.85))))
		var q_fold := Quaternion(Basis(Vector3.BACK, sx * 1.35) * Basis(Vector3.UP, sx * -1.48))
		var q := q_fold.slerp(q_open, smoothstep(0.0, 1.0, open))
		wings[i].basis = Basis(q)
		# a asa dobrada encolhe (o cotovelo e o pulso dobram)
		var ws := lerpf(0.42, 1.0, open)
		wings[i].scale = Vector3(ws, 1.0, 1.0)
		hands[i].scale = Vector3(1.0 / ws, 1.0, lerpf(0.3, 1.0, open))
		var hbeat := sin(_ph - 0.7) * flap
		hands[i].rotation = Vector3(0, sx * (0.12 * fly - 0.05 * open + flare * 0.2) , sx * (hbeat * 0.55 + fly * 0.05 - mantle * 0.3))
	# cauda: aberta no voo e no pouso, balança no planeio
	tail.scale = Vector3(lerpf(0.45, 1.0 + flare * 0.3, maxf(fly, flare)), 1.0, 1.0)
	tail.rotation = Vector3(lerpf(-0.25, 0.0, fly) - flare * 0.4, 0, sin(_t * 1.3) * 0.08 * fly)
	# pescoço e cabeça
	var nx := lerpf(0.55, 0.2, fly)
	var hx := lerpf(-0.75, -0.2, fly)
	nx = lerpf(nx, -0.9, feed)
	hx = lerpf(hx, -0.3, feed)
	nx = lerpf(nx, -0.2, hiss)
	hx = lerpf(hx, 0.1, hiss)
	if _tear > 0.0:
		_tear = maxf(0.0, _tear - delta * 2.5)
		var tt := 1.0 - _tear
		# enfia o bico, puxa para trás com força
		var jab := sin(clampf(tt / 0.35, 0.0, 1.0) * PI * 0.5)
		var pull := smoothstep(0.35, 0.7, tt) * (1.0 - smoothstep(0.75, 1.0, tt))
		nx += -0.35 * jab * (1.0 - pull) + 0.55 * pull
		hx += -0.25 * jab + 0.3 * pull
	var sh := 0.0
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 3.0)
		sh = sin(_shake * 40.0) * _shake * 0.5
	neck.rotation = Vector3(nx, look * 0.6 + sh, sh * 0.5)
	head.rotation = Vector3(hx, look * 0.4 + sin(_t * 0.9 + float(seed_v)) * 0.15 * perch * (1.0 - feed), 0)
	beak_low.rotation.x = 0.35 * hiss + (0.15 if _tear > 0.4 else 0.0)
	# pernas: recolhidas no voo, abaixadas no pouso
	for i in 2:
		legs[i].rotation = Vector3(lerpf(-0.4, -1.45, fly * (1.0 - flare)), 0, 0)
		legs[i].position.y = -0.07
