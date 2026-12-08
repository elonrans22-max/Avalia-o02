class_name Terrain
extends Node3D
## Terreno procedural do Vale do Escorpião: planícies desérticas, mesas de arenito,
## montanhas nas bordas, cânion com rio, estradas de terra e leito da ferrovia.

const SIZE := 1600.0
const RES := 2.0
const N := 801
const ORIGIN := Vector2(-800.0, -800.0)
const WATER_LEVEL := 4.0
const CHUNK := 50
const RAIL_Z := -170.0

## Locais importantes do mapa
const SITES := {
	"town": Vector2(0, 0),
	"camp": Vector2(440, -400),
	"ranch": Vector2(-430, 330),
	"mine": Vector2(390, 430),
	"station": Vector2(-70, -170),
	"cemetery": Vector2(-150, 60),
	"lookout": Vector2(-380, -420),
	"village": Vector2(-470, 35.5),     # vilarejo de Poço Fundo, na estrada oeste
	"valley": Vector2(68, 515),         # cidade de Águas Claras, no vale ao sul, junto ao rio
}
## Direção da rua principal de Águas Claras (do norte, por onde chega a estrada, para o sul).
const VALLEY_DIR := Vector2(-0.3, 0.954)

var heights := PackedFloat32Array()
var base_heights := PackedFloat32Array()
var road_w := PackedFloat32Array()
var wet_w := PackedFloat32Array()
var lush_w := PackedFloat32Array()   # 1 = vale mais verde (capim alto, árvores) em volta de Águas Claras
var keepout := PackedFloat32Array()   # grade grossa 8 m: 1 = não colocar mesas/obstáculos
const KO_N := 201

var roads: Array = []     # Array de PackedVector2Array
var river: PackedVector2Array
var rail_profile := PackedFloat32Array()   # altura do trilho a cada 2 m em X (-800..800)
var town_height := 0.0

var n_base := FastNoiseLite.new()
var n_ridge := FastNoiseLite.new()
var n_mesa := FastNoiseLite.new()
var n_detail := FastNoiseLite.new()
var n_grass := FastNoiseLite.new()
var n_gully := FastNoiseLite.new()   # espigões e sulcos de erosão das montanhas
var n_joint := FastNoiseLite.new()   # células de junta: blocos de rocha em degrau nas encostas

## Mesas soltas no meio do mapa (as mesmas posições de sempre).
const BUTTE_SPOTS := [
	Vector2(-260, -560), Vector2(-560, -200), Vector2(560, 120), Vector2(120, -620),
	Vector2(-620, 520), Vector2(620, -620), Vector2(-90, 600), Vector2(560, 560),
	Vector2(-420, -40), Vector2(660, -280), Vector2(-660, -640), Vector2(40, 380),
]
## Áreas que os paredões não podem invadir (pasto aberto do gado).
const CLIFF_CLEAR := [[Vector2(-92, 552), 52.0]]
## Paredões de arenito (malhas de MF.cliff_mesh), definidos com um sorteio
## próprio para não mudar o resto do mundo. Cada um é um Dictionary:
## pos (Vector2), y (base), r, h, style, ex, rot, seed, far (horizonte, sem
## colisão), spot (índice em BUTTE_SPOTS ou -1).
var cliffs: Array = []

var terrain_mat: ShaderMaterial
var splat_image: Image
var near_chunks: Array[MeshInstance3D] = []
var far_chunks: Array[MeshInstance3D] = []
var water_mat: ShaderMaterial


func _init() -> void:
	n_base.seed = 1877
	n_base.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n_base.frequency = 0.0016
	n_base.fractal_octaves = 5
	n_ridge.seed = 42
	n_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n_ridge.frequency = 0.0028
	n_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n_ridge.fractal_octaves = 5
	n_mesa.seed = 99
	n_mesa.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n_mesa.frequency = 0.0042
	n_mesa.fractal_octaves = 3
	n_detail.seed = 5
	n_detail.frequency = 0.045
	n_detail.fractal_octaves = 3
	n_grass.seed = 77
	n_grass.frequency = 0.012
	n_grass.fractal_octaves = 3
	n_gully.seed = 313
	n_gully.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n_gully.frequency = 0.0075
	n_gully.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n_gully.fractal_octaves = 4
	n_joint.seed = 4242
	n_joint.noise_type = FastNoiseLite.TYPE_CELLULAR
	n_joint.frequency = 0.045
	n_joint.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	n_joint.cellular_jitter = 0.9
	n_joint.fractal_type = FastNoiseLite.FRACTAL_NONE
	_define_paths()


func _define_paths() -> void:
	# estradas (coordenadas de mundo XZ)
	roads = [
		# rua principal leste-oeste atravessando a cidade
		PackedVector2Array([Vector2(-300, 10), Vector2(-160, 4), Vector2(0, 0), Vector2(160, -6), Vector2(250, -30), Vector2(330, -120), Vector2(400, -260), Vector2(440, -380)]),
		# para o rancho (sudoeste)
		PackedVector2Array([Vector2(-160, 4), Vector2(-240, 90), Vector2(-330, 200), Vector2(-420, 320)]),
		# para a mina (sudeste)
		PackedVector2Array([Vector2(160, -6), Vector2(220, 120), Vector2(300, 260), Vector2(370, 400)]),
		# para a estação (norte)
		PackedVector2Array([Vector2(-40, 0), Vector2(-60, -80), Vector2(-70, -160)]),
		# trilha para o mirante (noroeste)
		PackedVector2Array([Vector2(-70, -170), Vector2(-200, -260), Vector2(-300, -350), Vector2(-380, -420)]),
		# continuação da estrada oeste
		PackedVector2Array([Vector2(-300, 10), Vector2(-500, 40), Vector2(-640, 20)]),
		# para Águas Claras (sai da estrada da mina e desce o vale pela margem do rio)
		PackedVector2Array([Vector2(175, 25.5), Vector2(168, 140), Vector2(150, 262), Vector2(130, 350),
			Vector2(108, 410), Vector2(93, 435), Vector2(68, 515), Vector2(45, 588), Vector2(36, 620)]),
	]
	river = PackedVector2Array([
		Vector2(260, -900), Vector2(250, -600), Vector2(300, -400), Vector2(270, -200),
		Vector2(230, -40), Vector2(260, 120), Vector2(200, 320), Vector2(150, 520), Vector2(180, 900),
	])


# ------------------------------------------------------------ funções de altura
func _edge(x: float, z: float) -> float:
	return maxf(absf(x), absf(z))


func analytic_height(x: float, z: float, ko := 0.0) -> float:
	var h := 22.0 + n_base.get_noise_2d(x, z) * 18.0
	var e := _edge(x, z)
	var ridge := n_ridge.get_noise_2d(x, z) * 0.5 + 0.5
	# colinas suaves no interior
	h += ridge * ridge * 18.0 * (1.0 - ko)
	# mesas: platôs de arenito com paredão a prumo, um patamar no meio e talude
	# na base; o contorno anda em blocos (células de junta), como paredes que
	# racham em colunas
	var m := n_mesa.get_noise_2d(x, z)
	var jc := n_joint.get_noise_2d(x, z)
	# as mesas do relevo agora são paredões de malha (ver _mesa_cliffs); aqui
	# fica só um calombo baixo de entulho onde elas ficam, para a base assentar
	var mj := m - ko * 0.6
	h += smoothstep(0.2, 0.3, mj) * 4.0
	# montanhas nas bordas do mapa
	var wall := smoothstep(600.0, 820.0, e)
	h += wall * wall * 150.0 + wall * ridge * ridge * 90.0
	var far := smoothstep(850.0, 2500.0, e)
	h += far * (ridge * 260.0 + 40.0)
	# montanhas mais reais: espigões separados por sulcos de erosão e degraus de
	# estrato (paredão íngreme + patamar de talude), como as serras do deserto
	var mt := clampf(wall + far * 1.5, 0.0, 1.5)
	if mt > 0.001:
		var g := n_gully.get_noise_2d(x, z) * 0.5 + 0.5
		h += mt * (g * g * 34.0 - 10.0)
		# blocos de junta: cada célula um pouco mais alta ou mais baixa, o que
		# vira degraus e colunas quando os estratos cortam a encosta
		h += mt * jc * 9.0
		var S := 22.0
		var k := (h + ridge * 7.0) / S
		var fl := floorf(k)
		var th := (fl + smoothstep(0.38, 0.56, k - fl)) * S - ridge * 7.0
		h = lerpf(h, th, clampf(mt, 0.0, 1.0) * 0.82)
	return maxf(h, WATER_LEVEL + 1.6)


func _idx(ix: int, iz: int) -> int:
	return iz * N + ix


func _ko_sample(x: float, z: float) -> float:
	var fx := clampf((x - ORIGIN.x) / 8.0, 0.0, KO_N - 1.001)
	var fz := clampf((z - ORIGIN.y) / 8.0, 0.0, KO_N - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var a := keepout[iz * KO_N + ix]
	var b := keepout[iz * KO_N + ix + 1]
	var c := keepout[(iz + 1) * KO_N + ix]
	var d := keepout[(iz + 1) * KO_N + ix + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


func _stamp_keepout(p: Vector2, radius: float) -> void:
	var cx := (p.x - ORIGIN.x) / 8.0
	var cz := (p.y - ORIGIN.y) / 8.0
	var r := ceili(radius / 8.0) + 1
	for dz in range(-r, r + 1):
		var iz := int(cz) + dz
		if iz < 0 or iz >= KO_N:
			continue
		for dx in range(-r, r + 1):
			var ix := int(cx) + dx
			if ix < 0 or ix >= KO_N:
				continue
			var d := Vector2(ix - cx, iz - cz).length() * 8.0
			var w := 1.0 - smoothstep(radius * 0.6, radius, d)
			var k := iz * KO_N + ix
			keepout[k] = maxf(keepout[k], w)


func _walk(path: PackedVector2Array, step: float, cb: Callable) -> void:
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		var L := a.distance_to(b)
		var n := maxi(1, int(L / step))
		for s in n:
			cb.call(a.lerp(b, float(s) / n))
	cb.call(path[path.size() - 1])


func generate() -> void:
	var t0 := Time.get_ticks_msec()
	keepout.resize(KO_N * KO_N)
	keepout.fill(0.0)
	for r in roads:
		_walk(r, 6.0, func(p): _stamp_keepout(p, 42.0))
	_walk(river, 6.0, func(p): _stamp_keepout(p, 46.0))
	for x in range(-800, 801, 6):
		_stamp_keepout(Vector2(x, RAIL_Z), 40.0)
	for k in SITES:
		_stamp_keepout(SITES[k], 260.0 if k == "town" else (150.0 if k == "village" or k == "valley" else 110.0))

	# 1) alturas base
	heights.resize(N * N)
	road_w.resize(N * N)
	road_w.fill(0.0)
	wet_w.resize(N * N)
	wet_w.fill(0.0)
	for iz in N:
		var z := ORIGIN.y + iz * RES
		for ix in N:
			var x := ORIGIN.x + ix * RES
			var ko := _ko_sample(x, z)
			var h := analytic_height(x, z, ko)
			h += n_detail.get_noise_2d(x, z) * 0.9
			heights[_idx(ix, iz)] = h
	# paredões de arenito e o talude de entulho em volta da base de cada um
	_define_cliffs()
	for c in cliffs:
		if not c["far"]:
			_talus_stamp(c)
	base_heights = heights.duplicate()

	# 2) achatar cidade e locais
	town_height = get_height(0, 0)
	_flatten(SITES["town"], 150.0, 260.0, town_height)
	for k in SITES:
		if k != "town":
			var p: Vector2 = SITES[k]
			if k == "village":
				_flatten(p, 62.0, 130.0, _avg_height(p, 40.0))
			elif k == "valley":
				_flatten(p, 80.0, 150.0, _avg_height(p, 30.0))
			else:
				_flatten(p, 40.0, 95.0, _avg_height(p, 30.0))

	# rua principal larga e batida
	for x in range(-130, 131, 2):
		_flat_stamp(Vector2(x, 0.0), town_height, 9.0, 12.0, 1.0)
		road_w[_idx(int((x - ORIGIN.x) / RES), int((0.0 - ORIGIN.y) / RES))] = 1.0

	# 3) ferrovia (leito plano e suave)
	rail_profile.resize(N)
	for ix in N:
		var x := ORIGIN.x + ix * RES
		rail_profile[ix] = get_height(x, RAIL_Z)
	rail_profile = _smooth_1d(rail_profile, 40)
	for ix in N:
		rail_profile[ix] = maxf(rail_profile[ix], WATER_LEVEL + 3.0)
	for ix in N:
		var x := ORIGIN.x + ix * RES
		_flat_stamp(Vector2(x, RAIL_Z), rail_profile[ix] - 0.6, 4.0, 14.0, 0.0)

	# 4) estradas
	for r in roads:
		var pts: Array = []
		_walk(r, 2.0, func(p): pts.append(p))
		var prof := PackedFloat32Array()
		for p in pts:
			prof.append(get_height(p.x, p.y))
		prof = _smooth_1d(prof, 12)
		for i in pts.size():
			_flat_stamp(pts[i], prof[i], 3.6, 10.0, 1.0)

	# praça de terra batida do vilarejo (ao norte da estrada)
	var vc: Vector2 = SITES["village"]
	var vh := get_height(vc.x, vc.y)
	for q in [Vector2(0, 0), Vector2(-6, -9), Vector2(6, -10), Vector2(0, -14)]:
		_flat_stamp(vc + q, vh, 7.0, 13.0, 0.85)

	# rua principal de Águas Claras: larga, batida e reta
	var vv: Vector2 = SITES["valley"]
	var vy := get_height(vv.x, vv.y)
	for i in range(-84, 76, 2):
		_flat_stamp(vv + VALLEY_DIR * float(i), vy, 7.5, 11.0, 1.0)

	# 5) rio (cânion)
	_walk(river, 2.5, func(p): _river_stamp(p))

	# vale verde: mais capim e árvores perto de Águas Claras e da beira do rio ali
	lush_w.resize(N * N)
	for iz in N:
		for ix in N:
			var p := Vector2(ORIGIN.x + ix * RES, ORIGIN.y + iz * RES)
			var d := p.distance_to(vv)
			var l := 1.0 - smoothstep(170.0, 360.0, d + n_grass.get_noise_2d(p.x * 1.7, p.y * 1.7) * 60.0)
			lush_w[_idx(ix, iz)] = clampf(l, 0.0, 1.0)

	_build_splat()
	print("Terreno gerado em %d ms" % (Time.get_ticks_msec() - t0))


## Escolhe onde ficam os paredões: as mesas soltas, uma muralha de paredões
## ao longo da borda do mapa (com gargantas entre eles) e, no horizonte, mesas
## e agulhas distantes que somem na névoa.
func _define_cliffs() -> void:
	cliffs.clear()
	var cr := RandomNumberGenerator.new()
	cr.seed = 18770
	# mesas soltas
	for i in BUTTE_SPOTS.size():
		var p: Vector2 = BUTTE_SPOTS[i]
		var st := 1 if i % 3 != 2 else 0
		var r := cr.randf_range(17.0, 30.0) if st == 1 else cr.randf_range(26.0, 40.0)
		var hh := cr.randf_range(38.0, 64.0) if st == 1 else cr.randf_range(30.0, 46.0)
		var ex := cr.randf_range(1.0, 1.35) if st == 1 else cr.randf_range(1.3, 1.8)
		var rot := cr.randf() * TAU
		if _ko_sample(p.x, p.y) > 0.3:
			continue
		for z in CLIFF_CLEAR:
			var zc: Vector2 = z[0]
			var need: float = float(z[1]) + r * ex + 6.0
			if p.distance_to(zc) < need:
				p = zc + (p - zc).normalized() * need
		cliffs.append(_cliff(p, r, hh, st, ex, rot, 500 + i * 13, false, i))
	_mesa_cliffs(cr)
	# muralha na borda
	for side in 4:
		var t := -640.0 + cr.randf_range(0.0, 40.0)
		while t < 640.0:
			var r := cr.randf_range(46.0, 74.0)
			var ex := cr.randf_range(1.35, 1.9)
			var e := cr.randf_range(675.0, 705.0)
			var hh := cr.randf_range(130.0, 210.0)
			var st := 0 if cr.randf() < 0.75 else 1
			var jr := cr.randf_range(-0.25, 0.25)
			var skip := cr.randf() < 0.14   # garganta: deixa ver o horizonte
			var seed := cr.randi() % 100000
			var p := Vector2(t, -e) if side == 0 else (Vector2(e, t) if side == 1 else (Vector2(t, e) if side == 2 else Vector2(-e, t)))
			var rot := (0.0 if side % 2 == 0 else PI * 0.5) + jr
			t += r * ex * cr.randf_range(1.15, 1.6)
			if skip:
				continue
			if _in_clear(p, r * ex + 10.0):
				continue
			var reach := r * ex + 30.0
			if _river_distance(p.x, p.y) < reach + 40.0:
				continue
			var inward := -p.normalized() * r
			if _ko_sample(p.x, p.y) > 0.2 or _ko_sample(p.x + inward.x, p.y + inward.y) > 0.2 \
					or _ko_sample(p.x + inward.x * 1.6, p.y + inward.y * 1.6) > 0.2:
				continue
			cliffs.append(_cliff(p, r, hh, st, ex, rot, seed, false, -1))
	# horizonte: mesas e agulhas longe, sobre as serras de fora
	for i in 46:
		var a := cr.randf() * TAU
		var d := cr.randf_range(880.0, 1450.0)
		var p := Vector2(cos(a), sin(a)) * d / maxf(absf(cos(a)), absf(sin(a)))
		var st := 2 if cr.randf() < 0.18 else (0 if cr.randf() < 0.6 else 1)
		var r := cr.randf_range(30.0, 50.0) if st == 2 else cr.randf_range(60.0, 140.0)
		var hh := cr.randf_range(70.0, 120.0) if st == 2 else cr.randf_range(90.0, 200.0)
		var ex := 1.0 if st == 2 else cr.randf_range(1.0, 2.0)
		var rot := cr.randf() * TAU
		var seed := cr.randi() % 100000
		if _river_distance(p.x, p.y) < r * ex + 120.0:
			continue
		var c := _cliff(p, r, hh, st, ex, rot, seed, true, -1)
		c["y"] = _carve_outer(p.x, p.y, analytic_height(p.x, p.y)) - 12.0
		cliffs.append(c)


## Mesas do relevo: acha as manchas do ruído de mesa numa grade de 16 m, separa
## cada mancha em pedaços que caibam numa elipse (dividindo pelo eixo maior) e
## põe um paredão em cada pedaço.
func _mesa_cliffs(cr: RandomNumberGenerator) -> void:
	var G := 16.0
	var n := int(SIZE / G)
	var mark := PackedByteArray()
	mark.resize(n * n)
	var mval := PackedFloat32Array()
	mval.resize(n * n)
	for j in n:
		for i in n:
			var x := ORIGIN.x + (i + 0.5) * G
			var z := ORIGIN.y + (j + 0.5) * G
			var mj := n_mesa.get_noise_2d(x, z) - _ko_sample(x, z) * 0.6
			mval[j * n + i] = mj
			mark[j * n + i] = 1 if mj > 0.29 and _edge(x, z) < 610.0 else 0
	var seen := PackedByteArray()
	seen.resize(n * n)
	for j0 in n:
		for i0 in n:
			var k0 := j0 * n + i0
			if mark[k0] == 0 or seen[k0] == 1:
				continue
			# mancha conectada
			var cells: Array[Vector2] = []
			var top := 0.0
			var stack: Array[int] = [k0]
			seen[k0] = 1
			while not stack.is_empty():
				var k: int = stack.pop_back()
				var ci := k % n
				var cj := k / n
				cells.append(Vector2(ORIGIN.x + (ci + 0.5) * G, ORIGIN.y + (cj + 0.5) * G))
				top = maxf(top, mval[k])
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var ni: int = ci + d.x
					var nj: int = cj + d.y
					if ni < 0 or nj < 0 or ni >= n or nj >= n:
						continue
					var nk := nj * n + ni
					if mark[nk] == 1 and seen[nk] == 0:
						seen[nk] = 1
						stack.append(nk)
			if cells.size() < 3:
				continue
			var hh := 30.0 + 14.0 * smoothstep(0.4, 0.62, top)
			_fit_mesas(cells, G, hh, cr, 0)


func _fit_mesas(cells: Array[Vector2], G: float, hh: float, cr: RandomNumberGenerator, depth: int) -> void:
	var c := Vector2.ZERO
	for p in cells:
		c += p
	c /= cells.size()
	var sxx := 0.0
	var szz := 0.0
	var sxz := 0.0
	for p in cells:
		var d := p - c
		sxx += d.x * d.x
		szz += d.y * d.y
		sxz += d.x * d.y
	sxx /= cells.size()
	szz /= cells.size()
	sxz /= cells.size()
	var tr := sxx + szz
	var det := sxx * szz - sxz * sxz
	var disc := sqrt(maxf(tr * tr * 0.25 - det, 0.0))
	var l1 := tr * 0.5 + disc
	var l2 := maxf(tr * 0.5 - disc, 1.0)
	var ang := 0.5 * atan2(2.0 * sxz, sxx - szz)
	var a := 2.0 * sqrt(l1) + G * 0.5
	var b := 2.0 * sqrt(l2) + G * 0.5
	var area := cells.size() * G * G
	# a elipse cobre mal a mancha (forma de L, comprida demais): divide
	if depth < 4 and cells.size() > 8 and (PI * a * b > area * 1.7 or a > 150.0):
		var axis := Vector2(cos(ang), sin(ang))
		var h1: Array[Vector2] = []
		var h2: Array[Vector2] = []
		for p in cells:
			if (p - c).dot(axis) < 0.0:
				h1.append(p)
			else:
				h2.append(p)
		if h1.size() >= 2 and h2.size() >= 2:
			_fit_mesas(h1, G, hh, cr, depth + 1)
			_fit_mesas(h2, G, hh, cr, depth + 1)
			return
	var r := clampf(b, 14.0, 90.0)
	var ex := clampf(a / r, 1.0, 2.4)
	var seed := cr.randi() % 100000
	var rot := ang
	# não invadir cidade, estrada nem trilho: encolhe ou desiste
	for tries in 4:
		var ok := true
		for k in 10:
			var t := TAU * k / 10.0
			var q := c + Vector2(cos(t) * r * ex, sin(t) * r).rotated(rot)
			if _ko_sample(q.x, q.y) > 0.35 or _in_clear(q, 4.0):
				ok = false
				break
		if ok:
			cliffs.append(_cliff(c, r, hh * cr.randf_range(0.9, 1.15), 0 if r > 24.0 else 1, ex, rot, seed, false, -1))
			return
		r *= 0.8
		if r < 12.0:
			return


func _in_clear(p: Vector2, margin: float) -> bool:
	for z in CLIFF_CLEAR:
		if p.distance_to(z[0]) < float(z[1]) + margin:
			return true
	return false


func _cliff(p: Vector2, r: float, hh: float, st: int, ex: float, rot: float, seed: int, far: bool, spot: int) -> Dictionary:
	var y := INF
	if not far:
		# base no ponto mais baixo do contorno: nada fica flutuando
		for k in 12:
			var a := TAU * k / 12.0
			var q := Vector2(cos(a) * r * ex * 0.95, sin(a) * r * 0.95).rotated(rot)
			y = minf(y, get_height(p.x + q.x, p.y + q.y))
		y = minf(y, get_height(p.x, p.y)) - 1.5
	return {"pos": p, "y": y, "r": r, "h": hh, "style": st, "ex": ex, "rot": rot, "seed": seed, "far": far, "spot": spot}


## Rampa de entulho (talude) em volta da base do paredão: o chão sobe até
## cobrir o pé da rocha, com caroços de blocos caídos.
func _talus_stamp(c: Dictionary) -> void:
	var p: Vector2 = c["pos"]
	var r: float = c["r"]
	var ex: float = c["ex"]
	var rot: float = c["rot"]
	var y0: float = c["y"]
	var A := clampf(r * 0.28, 6.0, 18.0)
	var reach := r * ex * 1.9
	var ix0 := maxi(int((p.x - reach - ORIGIN.x) / RES), 0)
	var ix1 := mini(int((p.x + reach - ORIGIN.x) / RES) + 1, N)
	var iz0 := maxi(int((p.y - reach - ORIGIN.y) / RES), 0)
	var iz1 := mini(int((p.y + reach - ORIGIN.y) / RES) + 1, N)
	for iz in range(iz0, iz1):
		for ix in range(ix0, ix1):
			var w := Vector2(ORIGIN.x + ix * RES, ORIGIN.y + iz * RES)
			var l := (w - p).rotated(-rot)
			var q := sqrt(pow(l.x / (r * ex), 2.0) + pow(l.y / r, 2.0))
			if q > 1.85:
				continue
			var lump := n_joint.get_noise_2d(w.x * 3.0, w.y * 3.0) * 0.6 + n_detail.get_noise_2d(w.x * 2.0, w.y * 2.0) * 0.8
			var t := pow(1.0 - smoothstep(0.78, 1.85, q), 1.6)
			var k := _idx(ix, iz)
			heights[k] = maxf(heights[k], y0 + A * t + lump * t)


## 1 dentro da base de um paredão (para não pôr nada lá dentro).
func in_cliff(x: float, z: float, margin := 0.0) -> bool:
	for c in cliffs:
		if c["far"]:
			continue
		var p: Vector2 = c["pos"]
		var r: float = c["r"]
		var ex: float = c["ex"]
		if absf(x - p.x) > r * ex * 1.4 + margin or absf(z - p.y) > r * ex * 1.4 + margin:
			continue
		var l := (Vector2(x, z) - p).rotated(-float(c["rot"]))
		if sqrt(pow(l.x / (r * ex + margin), 2.0) + pow(l.y / (r + margin), 2.0)) < 1.0:
			return true
	return false


func _avg_height(p: Vector2, r: float) -> float:
	var s := 0.0
	var c := 0
	for dz in [-r, 0.0, r]:
		for dx in [-r, 0.0, r]:
			s += get_height(p.x + dx, p.y + dz)
			c += 1
	return s / c


func _smooth_1d(a: PackedFloat32Array, radius: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(a.size())
	for i in a.size():
		var s := 0.0
		var c := 0
		for k in range(maxi(0, i - radius), mini(a.size(), i + radius + 1)):
			s += a[k]
			c += 1
		out[i] = s / c
	return out


func _flatten(center: Vector2, r_in: float, r_out: float, target: float) -> void:
	var ix0 := int((center.x - r_out - ORIGIN.x) / RES)
	var ix1 := int((center.x + r_out - ORIGIN.x) / RES) + 1
	var iz0 := int((center.y - r_out - ORIGIN.y) / RES)
	var iz1 := int((center.y + r_out - ORIGIN.y) / RES) + 1
	for iz in range(maxi(iz0, 0), mini(iz1, N)):
		for ix in range(maxi(ix0, 0), mini(ix1, N)):
			var p := Vector2(ORIGIN.x + ix * RES, ORIGIN.y + iz * RES)
			var d := p.distance_to(center)
			if d > r_out:
				continue
			var w := 1.0 - smoothstep(r_in, r_out, d)
			var k := _idx(ix, iz)
			heights[k] = lerpf(heights[k], target + (heights[k] - target) * 0.04, w)


func _flat_stamp(p: Vector2, target: float, r_in: float, r_out: float, road_mark: float) -> void:
	var cx := (p.x - ORIGIN.x) / RES
	var cz := (p.y - ORIGIN.y) / RES
	var r := ceili(r_out / RES)
	for dz in range(-r, r + 1):
		var iz := roundi(cz) + dz
		if iz < 0 or iz >= N:
			continue
		for dx in range(-r, r + 1):
			var ix := roundi(cx) + dx
			if ix < 0 or ix >= N:
				continue
			var d := Vector2(ix - cx, iz - cz).length() * RES
			if d > r_out:
				continue
			var w := 1.0 - smoothstep(r_in, r_out, d)
			var k := _idx(ix, iz)
			heights[k] = lerpf(heights[k], target, w)
			if road_mark > 0.0:
				var rw := (1.0 - smoothstep(r_in * 0.6, r_in * 1.25, d)) * road_mark
				road_w[k] = maxf(road_w[k], rw)


func _river_stamp(p: Vector2) -> void:
	var cx := (p.x - ORIGIN.x) / RES
	var cz := (p.y - ORIGIN.y) / RES
	var r_out := 30.0
	var r := ceili(r_out / RES)
	var bed := WATER_LEVEL - 1.4
	for dz in range(-r, r + 1):
		var iz := roundi(cz) + dz
		if iz < 0 or iz >= N:
			continue
		for dx in range(-r, r + 1):
			var ix := roundi(cx) + dx
			if ix < 0 or ix >= N:
				continue
			var d := Vector2(ix - cx, iz - cz).length() * RES
			if d > r_out:
				continue
			var k := _idx(ix, iz)
			var t := smoothstep(7.0, r_out, d)
			# perfil de cânion: margens íngremes com degrau
			var target := bed + pow(t, 1.6) * maxf(heights[k] - bed, 0.0)
			if target < heights[k]:
				heights[k] = target
			wet_w[k] = maxf(wet_w[k], 1.0 - smoothstep(9.0, 20.0, d))


func _build_splat() -> void:
	var data := PackedByteArray()
	data.resize(N * N * 4)
	for iz in N:
		for ix in N:
			var k := _idx(ix, iz)
			var x := ORIGIN.x + ix * RES
			var z := ORIGIN.y + iz * RES
			var g := clampf(n_grass.get_noise_2d(x, z) * 0.9 + 0.45, 0.0, 1.0)
			g *= 1.0 - road_w[k]
			var o := k * 4
			data[o] = int(road_w[k] * 255.0)
			data[o + 1] = int(g * 255.0)
			data[o + 2] = int(wet_w[k] * 255.0)
			data[o + 3] = int(lush_w[k] * 255.0) if lush_w.size() == N * N else 0
	splat_image = Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, data)


# ------------------------------------------------------------ consultas
func get_height(x: float, z: float) -> float:
	var fx := (x - ORIGIN.x) / RES
	var fz := (z - ORIGIN.y) / RES
	if fx < 0.0 or fz < 0.0 or fx >= N - 1 or fz >= N - 1:
		return analytic_height(x, z)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var k := _idx(ix, iz)
	var a := heights[k]
	var b := heights[k + 1]
	var c := heights[k + N]
	var d := heights[k + N + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


func get_normal(x: float, z: float) -> Vector3:
	var e := 1.5
	var hl := get_height(x - e, z)
	var hr := get_height(x + e, z)
	var hd := get_height(x, z - e)
	var hu := get_height(x, z + e)
	return Vector3(hl - hr, 2.0 * e, hd - hu).normalized()


func road_weight(x: float, z: float) -> float:
	var ix := clampi(int(round((x - ORIGIN.x) / RES)), 0, N - 1)
	var iz := clampi(int(round((z - ORIGIN.y) / RES)), 0, N - 1)
	return road_w[_idx(ix, iz)]


func wetness(x: float, z: float) -> float:
	var ix := clampi(int(round((x - ORIGIN.x) / RES)), 0, N - 1)
	var iz := clampi(int(round((z - ORIGIN.y) / RES)), 0, N - 1)
	return wet_w[_idx(ix, iz)]


func lushness(x: float, z: float) -> float:
	var ix := clampi(int(round((x - ORIGIN.x) / RES)), 0, N - 1)
	var iz := clampi(int(round((z - ORIGIN.y) / RES)), 0, N - 1)
	return lush_w[_idx(ix, iz)]


func is_keepout(x: float, z: float) -> float:
	return _ko_sample(x, z)


func rail_height(x: float) -> float:
	var fx := clampf((x - ORIGIN.x) / RES, 0.0, N - 1.001)
	var i := int(fx)
	return lerpf(rail_profile[i], rail_profile[i + 1], fx - i)


func in_water(p: Vector3) -> bool:
	return p.y < WATER_LEVEL and get_height(p.x, p.z) < WATER_LEVEL


# ------------------------------------------------------------ malhas
func build_meshes() -> void:
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = load("res://shaders/terrain.gdshader")
	var splat_tex := ImageTexture.create_from_image(splat_image)
	terrain_mat.set_shader_parameter("splat_tex", splat_tex)
	terrain_mat.set_shader_parameter("noise_tex", MF.noise_tex())
	terrain_mat.set_shader_parameter("detail_normal", MF.normal_tex())
	terrain_mat.set_shader_parameter("world_origin", ORIGIN)
	terrain_mat.set_shader_parameter("world_size", SIZE)
	terrain_mat.set_shader_parameter("street_center", SITES["valley"])
	terrain_mat.set_shader_parameter("street_dir", VALLEY_DIR)
	# fotos de solo e rocha (Poly Haven, CC0) entram como detalhe sobre a paleta
	for pair in [["sand", "gravelly_sand"], ["dirt", "cracked_red_ground"], ["road", "rocky_trail_02"], ["rock", "rock_face"]]:
		terrain_mat.set_shader_parameter(pair[0] + "_tex", load("res://textures/ground/%s_diff.jpg" % pair[1]))
		terrain_mat.set_shader_parameter(pair[0] + "_nrm", load("res://textures/ground/%s_nor_gl.jpg" % pair[1]))

	var chunks := (N - 1) / CHUNK
	for cz in chunks:
		for cx in chunks:
			var near := MeshInstance3D.new()
			near.mesh = _chunk_mesh(cx, cz, 1, false)
			near.material_override = terrain_mat
			near.visibility_range_end = 460.0
			near.visibility_range_end_margin = 20.0
			add_child(near)
			near_chunks.append(near)
			var far := MeshInstance3D.new()
			far.mesh = _chunk_mesh(cx, cz, 5, true)
			far.material_override = terrain_mat
			far.visibility_range_begin = 440.0
			far.visibility_range_begin_margin = 20.0
			far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(far)
			far_chunks.append(far)
	_build_outer()
	_build_collision()
	_build_water()


func _vertex_normal(ix: int, iz: int) -> Vector3:
	var l := heights[_idx(maxi(ix - 1, 0), iz)]
	var r := heights[_idx(mini(ix + 1, N - 1), iz)]
	var d := heights[_idx(ix, maxi(iz - 1, 0))]
	var u := heights[_idx(ix, mini(iz + 1, N - 1))]
	return Vector3(l - r, 2.0 * RES, d - u).normalized()


func _chunk_mesh(cx: int, cz: int, step: int, skirt: bool) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var cnt := CHUNK / step + 1
	var x0 := cx * CHUNK
	var z0 := cz * CHUNK
	verts.resize(cnt * cnt)
	norms.resize(cnt * cnt)
	for j in cnt:
		for i in cnt:
			var ix := x0 + i * step
			var iz := z0 + j * step
			var k := j * cnt + i
			verts[k] = Vector3(ORIGIN.x + ix * RES, heights[_idx(ix, iz)], ORIGIN.y + iz * RES)
			norms[k] = _vertex_normal(ix, iz)
	for j in cnt - 1:
		for i in cnt - 1:
			var a := j * cnt + i
			var b := a + 1
			var c := a + cnt
			var d := c + 1
			idx.append_array([a, b, c, b, d, c])
	if skirt:
		var edges := [[], [], [], []]
		for i in cnt:
			edges[0].append(i)
			edges[1].append((cnt - 1) * cnt + i)
			edges[2].append(i * cnt)
			edges[3].append(i * cnt + cnt - 1)
		for e in edges:
			for s in cnt - 1:
				var a: int = e[s]
				var b: int = e[s + 1]
				var va := verts[a]
				var vb := verts[b]
				var base := verts.size()
				verts.append(va - Vector3(0, 6, 0))
				verts.append(vb - Vector3(0, 6, 0))
				norms.append(norms[a])
				norms.append(norms[b])
				idx.append_array([a, base, b, b, base, base + 1, a, b, base, b, base + 1, base])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _build_outer() -> void:
	# anel de montanhas distantes (horizonte)
	var step := 25.0
	var half := 3200.0
	var cnt := int(half * 2.0 / step) + 1
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	verts.resize(cnt * cnt)
	for j in cnt:
		for i in cnt:
			var x := -half + i * step
			var z := -half + j * step
			var h := analytic_height(x, z)
			if _edge(x, z) < 799.0:
				h = get_height(x, z) - 4.0
			else:
				h = _carve_outer(x, z, h)
			verts[j * cnt + i] = Vector3(x, h, z)
	for j in cnt - 1:
		for i in cnt - 1:
			var a := j * cnt + i
			idx.append_array([a, a + 1, a + cnt, a + 1, a + cnt + 1, a + cnt])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in idx:
		st.add_vertex(verts[k])
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = terrain_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _river_distance(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := INF
	for i in river.size() - 1:
		var a := river[i]
		var b := river[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	# o rio continua reto além das bordas
	var first := river[0]
	var last := river[river.size() - 1]
	if z < first.y:
		best = minf(best, absf(x - first.x))
	if z > last.y:
		best = minf(best, absf(x - last.x))
	return best


func _carve_outer(x: float, z: float, h: float) -> float:
	var d := _river_distance(x, z)
	if d > 120.0:
		return h
	var bed := WATER_LEVEL - 1.4
	return lerpf(bed, h, smoothstep(10.0, 120.0, d))


func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = N
	hm.map_depth = N
	var data := PackedFloat32Array()
	data.resize(N * N)
	for k in N * N:
		data[k] = heights[k] / RES
	hm.map_data = data
	cs.shape = hm
	cs.scale = Vector3(RES, RES, RES)
	body.add_child(cs)
	# centro do heightmap fica no meio do mapa (0,0)
	body.position = Vector3(ORIGIN.x + SIZE * 0.5, 0, ORIGIN.y + SIZE * 0.5)
	add_child(body)
	# paredes invisíveis nas bordas
	for s in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var wall := StaticBody3D.new()
		var wcs := CollisionShape3D.new()
		var plane := WorldBoundaryShape3D.new()
		plane.plane = Plane(-s, 0.0)
		wcs.shape = plane
		wall.add_child(wcs)
		wall.position = s * 790.0
		add_child(wall)


func _build_water() -> void:
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water.gdshader")
	water_mat.set_shader_parameter("normal_a", MF.water_normal_tex(1))
	water_mat.set_shader_parameter("normal_b", MF.water_normal_tex(2))
	var pm := PlaneMesh.new()
	pm.size = Vector2(SIZE, SIZE)
	pm.subdivide_depth = 0
	pm.subdivide_width = 0
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = water_mat
	mi.position = Vector3(0, WATER_LEVEL, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _process(_delta: float) -> void:
	if water_mat:
		water_mat.set_shader_parameter("flow_time", Time.get_ticks_msec() / 1000.0)


func set_lod_distance(near_end: float) -> void:
	for c in near_chunks:
		c.visibility_range_end = near_end
	for c in far_chunks:
		c.visibility_range_begin = near_end - 20.0


# ------------------------------------------------------------ mapa
func make_map_image(size := 512) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var light := Vector3(-0.6, 0.7, -0.4).normalized()
	for py in size:
		for px in size:
			var x := ORIGIN.x + (px + 0.5) / size * SIZE
			var z := ORIGIN.y + (py + 0.5) / size * SIZE
			var h := get_height(x, z)
			var n := get_normal(x, z)
			var shade := clampf(n.dot(light) * 0.8 + 0.35, 0.2, 1.2)
			var c := Color(0.86, 0.74, 0.55).lerp(Color(0.62, 0.38, 0.24), clampf((h - 20.0) / 60.0, 0.0, 1.0))
			c = c.lerp(Color(0.45, 0.33, 0.26), clampf((h - 90.0) / 120.0, 0.0, 1.0))
			if road_weight(x, z) > 0.3:
				c = c.lerp(Color(0.45, 0.32, 0.2), 0.7)
			if h < WATER_LEVEL - 0.2:
				c = Color(0.25, 0.4, 0.45)
				shade = 1.0
			if absf(z - RAIL_Z) < 2.5:
				c = Color(0.2, 0.17, 0.15)
			# linhas de contorno
			if fmod(h, 10.0) < 0.5 and h > WATER_LEVEL:
				c = c.darkened(0.12)
			img.set_pixel(px, py, Color(c.r * shade, c.g * shade, c.b * shade))
	return img
