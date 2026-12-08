class_name CarrionSite
extends Node3D
## Carniça no meio do campo, com urubus.
##   fresh    - rês morta há poucos dias, inchada, de lado, pernas duras;
##              os urubus começaram pelas partes moles (traseiro, olhos).
##   opened   - rês meio comida: flanco aberto, costelas e vísceras à mostra,
##              mancha de sangue grande; galho seco ao lado com urubu ao sol.
##   skeleton - ossada velha branqueada: crânio com chifres, mandíbula,
##              coluna, costelas desabadas, bacia, ossos das pernas
##              espalhados e restos de couro seco.
## Moscas zumbindo em volta (som e pontinhos), mancha no chão.
## Usa um gerador próprio: não mexe no sorteio do resto do mundo.

const SITES := [
	[Vector2(-170, 185), "fresh", 4],
	[Vector2(-360, -60), "opened", 7],
	[Vector2(560, -360), "skeleton", 2],
]

var kind := "fresh"
var spots: Array[Dictionary] = []     # {pos, look, bird, on_top}
var perches: Array[Dictionary] = []   # {pos, yaw, bird}
var birds: Array[Vulture] = []
var clear := true
var always_on := false
var _rng := RandomNumberGenerator.new()
var _flies: MultiMesh
var _fly_data: Array = []
var _fly_t := 0.0
var _clear_t := 0.0
var _carcass_c := Vector3.ZERO      # meio da carniça (local)
var _m_bone: ShaderMaterial
var _m_meat: ShaderMaterial
var _m_hide: ShaderMaterial


## Procura um lugar plano perto do ponto pedido e monta as três carniças.
static func spawn_all(parent: Node, t: Terrain) -> Array:
	var out: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = 5150
	for e: Array in SITES:
		var c: Vector2 = e[0]
		var best := c
		var bs := 9.0
		for i in 40:
			var q := c + Vector2(r.randf_range(-40, 40), r.randf_range(-40, 40))
			var s: float = (1.0 - t.get_normal(q.x, q.y).y) + t.is_keepout(q.x, q.y) * 0.5
			if t.get_height(q.x, q.y) < Terrain.WATER_LEVEL + 2.0:
				continue
			if s < bs:
				bs = s
				best = q
		var site := CarrionSite.new()
		site.kind = e[1]
		site.name = "Carnica_" + str(e[1])
		parent.add_child(site)
		site.global_position = Vector3(best.x, t.get_height(best.x, best.y), best.y)
		site.rotation.y = r.randf() * TAU
		site.build(int(e[2]), r.randi())
		out.append(site)
	return out


func _mat(mode: int, age: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/carrion.gdshader")
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("age", age)
	m.set_shader_parameter("seed", _rng.randf() * 20.0)
	return m


func _gy(lp: Vector3) -> float:
	var w := to_global(Vector3(lp.x, 0, lp.z))
	return (float(Game.terrain.get_height(w.x, w.z)) if Game.terrain else 0.0) - global_position.y


func build(n_birds: int, seed_v: int) -> void:
	add_to_group("carrion")
	_rng.seed = seed_v
	_m_bone = _mat(0, 0.9 if kind == "skeleton" else 0.15)
	_m_meat = _mat(1, 0.5)
	_m_hide = _mat(2, 0.8)
	match kind:
		"fresh":
			_cow_carcass(false, 0.85)
			_stain(1.9, 0.5)
			_spot(Vector3(0.15, 0, 1.45), Vector3(0, 0.35, 0.95))
			_spot(Vector3(0.95, 0, 0.35), Vector3(0.3, 0.3, 0.3))
			_spot(Vector3(0.9, 0, -0.35), Vector3(0.3, 0.3, -0.35))
			_spot(Vector3(0.35, 0, -1.75), Vector3(0.1, 0.25, -1.35))
			_spot(Vector3(-0.85, 0, 0.6), Vector3(-0.3, 0.3, 0.5))
		"opened":
			_cow_carcass(true, 0.1)
			_stain(2.6, 0.25)
			_guts(Vector3(0.95, 0, 0.05))
			_spot(Vector3(0.05, 0.6, 0.05), Vector3(0.05, 0.4, -0.25), true)
			_spot(Vector3(0.1, 0.62, -0.35), Vector3(0.05, 0.4, 0.05), true)
			_spot(Vector3(1.0, 0, -0.45), Vector3(0.4, 0.3, -0.1))
			_spot(Vector3(1.55, 0, 0.3), Vector3(1.0, 0.05, 0.1))
			_spot(Vector3(0.2, 0, 1.5), Vector3(0, 0.35, 0.95))
			_spot(Vector3(-0.9, 0, -0.2), Vector3(-0.3, 0.3, 0.0))
			_snag(Vector3(-4.5, 0, 3.0))
		"skeleton":
			_skeleton()
			_stain(1.6, 1.0)
	_flies_setup()
	if kind != "skeleton":
		Sfx.loop_at(self, "flies_loop", _carcass_c + Vector3(0, 0.5, 0), -4.0, 2.0, 16.0)
	# urubus: alguns já no chão comendo, um no galho, o resto planando
	var on_ground := 0 if kind == "skeleton" else mini(spots.size(), n_birds - 2 - (1 if perches.size() > 0 else 0))
	for i in n_birds:
		var v := Vulture.new()
		add_child(v)
		v.setup(self, seed_v + i * 31, _rng.randf() < 0.18)
		birds.append(v)
		if i < on_ground:
			spots[i].bird = v
			v.start_on_ground(i)
		elif perches.size() > 0 and i == on_ground:
			perches[0].bird = v
			v.start_on_perch(0)
		else:
			v.start_soaring()
	Game.gunshot.connect(_on_gunshot)


func _spot(lp: Vector3, look_at_lp: Vector3, on_top := false) -> void:
	var p := lp
	if not on_top:
		p.y = _gy(lp)
	var look := to_global(look_at_lp) - to_global(p)
	look.y = 0
	spots.append({"pos": to_global(p), "look": look, "bird": null, "on_top": on_top})


func free_spot(from: Vector3, any := false) -> int:
	var best := -1
	var bd := 1e9
	for i in spots.size():
		if spots[i].bird != null:
			continue
		if not any and spots[i].on_top and _rng.randf() < 0.3:
			continue
		var d := (spots[i].pos as Vector3).distance_squared_to(from)
		if d < bd:
			bd = d
			best = i
	return best


func free_perch() -> int:
	for i in perches.size():
		if perches[i].bird == null:
			return i
	return -1


func neighbour(v: Vulture) -> Vulture:
	for o in birds:
		if o != v and o.state == "feed" and o.global_position.distance_to(v.global_position) < 1.6:
			return o
	return null


# =============================================================== carcaças
func _cow_carcass(open: bool, bloat: float) -> void:
	var cm := CowModel.new()
	var breeds := ["hereford", "holstein", "longhorn"]
	var b: String = breeds[_rng.randi() % 3]
	cm.configure(b, "cow", _rng.randi() % 4, 2 if b == "longhorn" else (_rng.randi() % 2 if b == "hereford" else 0))
	cm.opened = open
	add_child(cm)
	cm.set_dead_pose(1.0, bloat)
	cm.position.y = _gy(Vector3.ZERO) - 0.04
	_carcass_c = Vector3(0, 0.35, 0)
	# feridas abertas pelos bicos: traseiro e olho
	var a := Loft.acc()
	var red := func(_p, _s, _c, _k): return Color(0.3, 0, 0.8, 0)
	Loft.ellipsoid(a, Transform3D(Basis(), Vector3(0.05, 0.42, 0.95)), Vector3(0.11, 0.1, 0.05), 10, 6, red, 0.0,
		func(p: Vector3) -> float: return 0.012 * sin(p.x * 90.0) * sin(p.y * 70.0))
	if not open:
		Loft.ellipsoid(a, Transform3D(Basis(), Vector3(0.18, 0.34, 0.25)), Vector3(0.05, 0.16, 0.2), 10, 6, red, 0.0)
	var m := ArrayMesh.new()
	Loft.commit(a, m, _m_meat)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position.y = cm.position.y
	add_child(mi)


## Vísceras puxadas para fora, no chão ao lado do flanco aberto.
func _guts(lp: Vector3) -> void:
	var a := Loft.acc()
	var y0 := _gy(lp)
	for k in 4:
		var path: Array = []
		var rad: Array = []
		var q := lp + Vector3(_rng.randf_range(-0.25, 0.25), 0, _rng.randf_range(-0.35, 0.35))
		var ang := _rng.randf() * TAU
		var turn := _rng.randf_range(-1.2, 1.2)
		var n := 34 if k < 2 else 18
		var thick := 0.034 if k == 0 else (0.024 if k == 1 else 0.045)
		for i in n:
			var f := float(i) / float(n - 1)
			# alça irregular: a curvatura muda de sinal de vez em quando,
			# como intestino largado (não uma espiral perfeita)
			if _rng.randf() < 0.18:
				turn = _rng.randf_range(-1.6, 1.6)
			ang += turn * 0.45
			q += Vector3(cos(ang), 0, sin(ang)) * 0.07
			# fica perto do monte: puxa de volta se se afastar
			var back := lp - q
			back.y = 0
			if back.length() > 0.55:
				q += back * 0.15
			var pile := 1.0 - clampf(Vector2(q.x - lp.x, q.z - lp.z).length() / 0.6, 0.0, 1.0)
			var p2 := q
			p2.y = _gy(q) + thick + pile * 0.05 * (1.0 + sin(f * 7.0 + k))
			path.append(p2)
			rad.append(thick * (0.85 + 0.3 * sin(f * 13.0 + k * 2.0)))
		var tone := 0.2 if k < 2 else 0.05
		Loft.tube(a, path, rad, 8, func(_p, kk): return Color(tone * kk, 0, 0.9 - 0.3 * float(k == 3), 0), 0.0, 0.8)
	var m := ArrayMesh.new()
	Loft.commit(a, m, _m_meat)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	add_child(mi)
	var _u := y0


## Mancha no chão: malha que acompanha o terreno.
func _stain(radius: float, age: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/blood_stain.gdshader")
	mat.set_shader_parameter("age", age)
	mat.set_shader_parameter("seed", _rng.randf() * 40.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 14
	var step := radius * 2.0 / n
	for iz in n:
		for ix in n:
			var quad := [Vector2(ix, iz), Vector2(ix + 1, iz), Vector2(ix + 1, iz + 1), Vector2(ix, iz + 1)]
			for k in [0, 1, 2, 0, 2, 3]:
				var g: Vector2 = quad[k]
				var x := -radius + g.x * step
				var z := -radius * 1.3 + g.y * step * 1.3
				var d := Vector2(x / radius, z / (radius * 1.3)).length()
				var w := to_global(Vector3(x, 0, z))
				st.set_color(Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0)))
				st.set_uv(Vector2(w.x, w.z))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(x, _gy(Vector3(x, 0, z)) + 0.025, z))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Galho seco (árvore morta) onde um urubu pousa de asas abertas ao sol.
func _snag(lp: Vector3) -> void:
	var a := Loft.acc()
	var base := Vector3(lp.x, _gy(lp) - 0.2, lp.z)
	var top := base + Vector3(0.3, 3.2, -0.2)
	var wood := func(_p, _k): return Color(1, 1, 1)
	Loft.tube(a, [base, base + Vector3(0.05, 1.2, 0.0), base + Vector3(0.18, 2.3, -0.1), top], [0.17, 0.13, 0.1, 0.07], 10, wood, 0.0)
	var tips: Array[Vector3] = []
	for b in [[Vector3(0.05, 1.8, 0.0), Vector3(1.3, 2.6, 0.4)], [Vector3(0.15, 2.4, -0.1), Vector3(-1.1, 3.3, -0.5)], [top, top + Vector3(0.4, 0.5, 0.6)]]:
		var s0: Vector3 = base + (b[0] as Vector3) if b[0] != top else top
		var s1: Vector3 = base + (b[1] as Vector3) if b[0] != top else (b[1] as Vector3)
		var mid := (s0 + s1) * 0.5 + Vector3(0, 0.2, 0)
		Loft.tube(a, [s0, mid, s1], [0.07, 0.05, 0.03], 7, wood, 0.0)
		tips.append(mid)
	var mat := MF.wood_mat(Color(0.5, 0.47, 0.43), Color(0.64, 0.61, 0.56), 1, 0.0, Color(), 0.06)
	var m := ArrayMesh.new()
	Loft.commit(a, m, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	add_child(mi)
	for t in [tips[2], tips[0]]:
		var yaw := global_rotation.y + _rng.randf_range(-1, 1)
		perches.append({"pos": to_global(t + Vector3(0, 0.04, 0)), "yaw": yaw, "bird": null})


# =============================================================== ossada
func _skeleton() -> void:
	var a := Loft.acc()       # osso
	var hd := Loft.acc()      # couro seco
	var hn := Loft.acc()      # chifres (queratina)
	var dark := Loft.acc()    # buracos (órbitas, narinas)
	var y0 := _gy(Vector3.ZERO)
	var bone := func(p: Vector3, _s = 0.0, _c = 0.0, _k = 0.0) -> Color:
		return Color(0.15, clampf(0.25 - (p.y - y0) * 2.0, 0.0, 1.0), 0.0, 0)
	var bone2 := func(p: Vector3, _k: float) -> Color: return bone.call(p)
	# coluna: vértebras ao longo de uma curva no chão
	var spine: Array[Vector3] = []
	for i in 24:
		var f := float(i) / 23.0
		var q := Vector3(sin(f * 2.2) * 0.35, 0, -1.0 + f * 2.2)
		q.y = _gy(q) + 0.06 + 0.04 * sin(f * PI)
		spine.append(q)
	for i in spine.size() - 1:
		var p: Vector3 = spine[i]
		var d: Vector3 = (spine[i + 1] - p).normalized()
		Loft.tube(a, [p, p + d * 0.06], [0.04, 0.038], 8, bone2, 0.0)
		# espinhos dorsais e apófises laterais
		var up := Vector3(0, 1, 0)
		var side := d.cross(up).normalized()
		var hgt := 0.16 if i < 9 else 0.07
		Loft.tube(a, [p + Vector3(0, 0.03, 0), p + up * hgt + d * 0.03], [0.012, 0.007], 5, bone2, 0.0, 0.4)
		if i > 8 and i < 16:
			for sx in [-1.0, 1.0]:
				Loft.tube(a, [p, p + side * sx * 0.09], [0.012, 0.008], 5, bone2, 0.0, 0.4)
	# costelas: um lado ainda em arco, o outro desabado no chão
	for i in 12:
		var p: Vector3 = spine[2 + i]
		for sx in [-1.0, 1.0]:
			if _rng.randf() < 0.2:
				continue
			var path: Array = []
			var rad: Array = []
			var L := 0.55 - absf(float(i) - 5.0) * 0.03
			var standing: bool = sx > 0.0 and _rng.randf() < 0.75
			for k in 7:
				var f := float(k) / 6.0
				var q: Vector3
				if standing:
					q = p + Vector3(sx * sin(f * 1.9) * L * 0.65, sin(f * PI * 0.85) * L * 0.55, f * 0.08)
				else:
					q = p + Vector3(sx * f * L, 0, f * 0.12 + sin(f * 3.0) * 0.04)
					q.y = _gy(q) + 0.015
				path.append(q)
				rad.append(lerpf(0.017, 0.01, f))
			Loft.tube(a, path, rad, 6, bone2, 0.0, 0.5)
	# bacia: duas asas largas e o buraco do meio
	var pel: Vector3 = spine[spine.size() - 4]
	for sx in [-1.0, 1.0]:
		var pts: Array = []
		for k in 10:
			var ang := float(k) / 10.0 * TAU
			pts.append(Vector3(cos(ang) * 0.12 + sx * 0.16, 0, sin(ang) * 0.2 * (1.0 if sin(ang) > 0.0 else 0.6)))
		Loft.leaf(a, Transform3D(Basis.from_euler(Vector3(0.2, 0, sx * 0.5)), pel + Vector3(0, 0.12, 0.05)), pts, 0.018, bone, 0.0, 0.03)
	# crânio
	var sk := Transform3D(Basis.from_euler(Vector3(-0.15, 0.4, 0.25)), Vector3(-0.55, y0 + 0.13, -1.45))
	var secs := [
		[-0.25, 0.02, -0.03, 0.04, 0.0, 2.0], [-0.22, 0.05, -0.05, 0.06, 0.0, 2.4], [-0.1, 0.06, -0.06, 0.06, 0.0, 2.4],
		[0.02, 0.08, -0.08, 0.09, 0.0, 2.4], [0.12, 0.1, -0.09, 0.12, 0.2, 2.5], [0.22, 0.1, -0.07, 0.12, 0.2, 2.5],
		[0.28, 0.08, -0.05, 0.1, 0.0, 2.2], [0.31, 0.03, -0.02, 0.05, 0.0, 2.0],
	]
	Loft.loft(a, secs, 18, 2, sk, bone, Callable(), 0.0)
	var black := func(_p, _s = 0.0, _c = 0.0, _k = 0.0): return Color(1, 1, 1)
	for sx in [-1.0, 1.0]:
		Loft.ellipsoid(dark, sk * Transform3D(Basis(), Vector3(sx * 0.1, 0.05, 0.13)), Vector3(0.035, 0.04, 0.04), 8, 5, black)
		Loft.ellipsoid(dark, sk * Transform3D(Basis(), Vector3(sx * 0.02, 0.03, -0.235)), Vector3(0.015, 0.012, 0.02), 6, 4, black)
		# núcleos dos chifres (osso) e a capa do chifre caída ao lado
		Loft.tube(a, [sk * Vector3(sx * 0.11, 0.07, 0.26), sk * Vector3(sx * 0.2, 0.09, 0.25), sk * Vector3(sx * 0.27, 0.13, 0.2)], [0.03, 0.022, 0.012], 7, bone2, 0.0)
	Loft.tube(hn, [Vector3(0.1, y0 + 0.03, -1.9), Vector3(0.3, y0 + 0.05, -1.95), Vector3(0.5, y0 + 0.07, -1.88), Vector3(0.62, y0 + 0.12, -1.75)],
		[0.04, 0.032, 0.02, 0.006], 10, func(_p, k): return Color(0.74, 0.68, 0.55).lerp(Color(0.2, 0.17, 0.13), smoothstep(0.6, 1.0, k)), 0.0)
	# dentes (molares) na arcada de cima
	for i in 6:
		Loft.ellipsoid(a, sk * Transform3D(Basis(), Vector3(0.0, -0.055, -0.05 - i * 0.025) + Vector3(0.045, 0, 0)), Vector3(0.008, 0.012, 0.011), 6, 4, bone)
		Loft.ellipsoid(a, sk * Transform3D(Basis(), Vector3(0.0, -0.055, -0.05 - i * 0.025) + Vector3(-0.045, 0, 0)), Vector3(0.008, 0.012, 0.011), 6, 4, bone)
	# mandíbula: duas lâminas em V caídas mais adiante
	var jb := Transform3D(Basis.from_euler(Vector3(0, -0.6, PI / 2 - 0.15)), Vector3(-0.2, y0 + 0.05, -2.15))
	for sx in [-1.0, 1.0]:
		var pts2: Array = [Vector3(0, 0, -0.2), Vector3(sx * 0.05, 0, 0.0), Vector3(sx * 0.07, 0, 0.12), Vector3(sx * 0.09, 0, 0.18),
			Vector3(sx * 0.06, 0, 0.2), Vector3(sx * 0.03, 0, 0.0), Vector3(0, 0, -0.18)]
		Loft.leaf(a, jb, pts2, 0.012, bone, 0.0, 0.0)
	# ossos das pernas espalhados (com as cabeças dos ossos)
	for i in 6:
		var c := Vector3(_rng.randf_range(-1.6, 1.6), 0, _rng.randf_range(-1.5, 1.8))
		var dir := Vector3(cos(_rng.randf() * TAU), 0, sin(_rng.randf() * TAU))
		var L := _rng.randf_range(0.22, 0.38)
		var p0 := c - dir * L * 0.5
		var p1 := c + dir * L * 0.5
		p0.y = _gy(p0) + 0.03
		p1.y = _gy(p1) + 0.03
		Loft.tube(a, [p0, (p0 + p1) * 0.5, p1], [0.026, 0.02, 0.026], 8, bone2, 0.0)
		Loft.ellipsoid(a, Transform3D(Basis(), p0), Vector3(0.04, 0.035, 0.04), 8, 5, bone)
		Loft.ellipsoid(a, Transform3D(Basis(), p1), Vector3(0.035, 0.03, 0.04), 8, 5, bone)
	# restos de couro seco, encolhido, sobre a coluna
	for i in 3:
		var c2: Vector3 = spine[4 + i * 6] + Vector3(_rng.randf_range(-0.2, 0.2), 0.0, 0)
		var pts3: Array = []
		for k in 11:
			var ang := float(k) / 11.0 * TAU
			var r := _rng.randf_range(0.18, 0.34)
			pts3.append(Vector3(cos(ang) * r, 0, sin(ang) * r * 0.8))
		Loft.leaf(hd, Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3))), c2 + Vector3(0, 0.08, 0)),
			pts3, 0.006, func(_p, s, _c, _k): return Color(0, 0.5 if s < 0.0 else 0.0, 0, 0), 0.0, 0.08)
	var m := ArrayMesh.new()
	Loft.commit(a, m, _m_bone)
	Loft.commit(hd, m, _m_hide)
	var hm := StandardMaterial3D.new()
	hm.vertex_color_use_as_albedo = true
	hm.roughness = 0.5
	Loft.commit(hn, m, hm)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.06, 0.05, 0.04)
	dm.roughness = 1.0
	Loft.commit(dark, m, dm)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	add_child(mi)
	_carcass_c = Vector3(0, y0 + 0.1, 0)


# =============================================================== moscas
func _flies_setup() -> void:
	if kind == "skeleton":
		return
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.009)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.03, 0.04, 0.035)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = m
	_flies = MultiMesh.new()
	_flies.transform_format = MultiMesh.TRANSFORM_3D
	_flies.mesh = q
	_flies.instance_count = 60
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _flies
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 30.0
	mi.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 4, 6))
	add_child(mi)
	for i in 60:
		_fly_data.append({"a": _rng.randf_range(1.5, 4.0), "b": _rng.randf_range(2.0, 5.0), "c": _rng.randf_range(1.5, 4.5),
			"ph": _rng.randf() * TAU, "r": _rng.randf_range(0.25, 1.3), "land": Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf_range(0.25, 0.7), _rng.randf_range(-0.9, 0.9)),
			"sit": _rng.randf() < 0.35, "sw": _rng.randf_range(1.0, 6.0)})


func _update_flies(delta: float) -> void:
	_fly_t += delta
	var y0 := _carcass_c + Vector3(0, _gy(Vector3.ZERO), 0)
	for i in _fly_data.size():
		var d: Dictionary = _fly_data[i]
		d.sw -= delta
		if d.sw <= 0.0:
			d.sit = not d.sit
			d.sw = _rng.randf_range(0.5, 2.0) if not d.sit else _rng.randf_range(1.5, 6.0)
		var p: Vector3
		if d.sit:
			p = Vector3(d.land.x, d.land.y + _gy(Vector3.ZERO), d.land.z)
		else:
			var t: float = _fly_t
			p = y0 + Vector3(sin(t * d.a + d.ph) * d.r, 0.2 + 0.35 * sin(t * d.b + d.ph * 1.7) + 0.15 * sin(t * 13.0 + d.ph), cos(t * d.c + d.ph * 0.6) * d.r * 1.3)
			p += Vector3(sin(t * 23.0 + d.ph), sin(t * 19.0 + d.ph * 2.0), cos(t * 21.0 + d.ph)) * 0.04
		_flies.set_instance_transform(i, Transform3D(Basis(), p))


# =============================================================== ciclo
func _on_gunshot(pos: Vector3, _bp: bool) -> void:
	if pos.distance_to(global_position) < 140.0:
		for v in birds:
			v.scare(pos)
		_clear_t = 25.0


func _process(delta: float) -> void:
	var p: Node3D = Game.player
	var pd := 999.0
	if p:
		pd = p.global_position.distance_to(global_position)
	elif not always_on:
		return
	if pd > 600.0 and not always_on:
		return
	# alguém perto espanta os urubus; a cavalo ou correndo, de mais longe
	var threat := 0.0
	if p:
		var pv: Vector3 = p.get("velocity") if p.get("velocity") != null else Vector3.ZERO
		threat = 40.0 if (bool(p.get("mounted")) or pv.length() > 5.0) else 24.0
	if p and pd < threat:
		for v in birds:
			v.scare(p.global_position)
		_clear_t = 20.0
	_clear_t -= delta
	clear = _clear_t <= 0.0 and pd > 50.0
	# longe, atualiza menos vezes
	var dt := delta
	if pd > 200.0:
		_fly_t += delta
		if Engine.get_process_frames() % 4 != get_instance_id() % 4:
			return
		dt = delta * 4.0
	for v in birds:
		v.tick(dt, pd)
	if _flies and pd < 30.0:
		_update_flies(delta)
