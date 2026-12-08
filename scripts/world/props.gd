class_name Props
extends Node3D
## Espalha vegetação e rochas pelo deserto usando MultiMesh por blocos
## (com distância de visibilidade), além de mesas/buttes gigantes, árvores,
## bolas de feno (tumbleweeds) e partículas de poeira no vento.

const TILE := 100.0

var terrain: Terrain
var rng := RandomNumberGenerator.new()
var grass_mat: ShaderMaterial
var tumbleweeds: Array[RigidBody3D] = []
var dust: GPUParticles3D
var wind_dir := Vector3(1.0, 0.0, 0.35).normalized()
var _wind_time := 0.0
var drift: GPUParticles3D        # lençóis de poeira rasteira nas rajadas
var devils: Array[DustDevil] = []
var _devil_cd := 25.0
var _dust_q := 1.0
var grass_tiles: Array[MultiMeshInstance3D] = []


func build(t: Terrain) -> void:
	terrain = t
	rng.seed = 1999
	add_to_group("quality_aware")
	grass_mat = MF.grass_blade_mat(true)
	_buttes()
	_scatter()
	_trees()
	_tumbleweeds()
	_dust()


## Área das plantações e do pasto do rancho: nada de pedra, cacto ou capim lá dentro.
## (filtrado depois de sortear, para não mudar o resto do cenário)
static func _keep_out(x: float, z: float) -> bool:
	var c: Vector2 = Terrain.SITES["ranch"]
	if x > c.x - 53.0 and x < c.x - 19.5 and z > c.y - 21.0 and z < c.y + 14.5:
		return true
	# pasto cercado do gado (Ranching)
	return x > c.x + 27.0 and x < c.x + 81.0 and z > c.y + 1.0 and z < c.y + 67.0


func _ok_spot(x: float, z: float, max_slope := 0.35, avoid_roads := true) -> bool:
	if absf(x) > 770.0 or absf(z) > 770.0:
		return false
	var h := terrain.get_height(x, z)
	if h < Terrain.WATER_LEVEL + 0.3:
		return false
	var n := terrain.get_normal(x, z)
	if 1.0 - n.y > max_slope:
		return false
	if avoid_roads and terrain.road_weight(x, z) > 0.05:
		return false
	if absf(z - Terrain.RAIL_Z) < 6.0:
		return false
	# não dentro da cidade nem do vilarejo
	if absf(x) < 130.0 and absf(z) < 60.0:
		return false
	var vc: Vector2 = Terrain.SITES["village"]
	if Vector2(x, z).distance_to(vc) < 66.0:
		return false
	var vv: Vector2 = Terrain.SITES["valley"]
	if Vector2(x, z).distance_to(vv) < 100.0:
		return false
	return true


# ------------------------------------------------------------ paredões/mesas
## Paredões de arenito em blocos (Terrain.cliffs): mesas soltas, a muralha da
## borda e as mesas do horizonte. Em volta de cada um, blocos caídos no talude e
## zimbros nos patamares e na borda do topo. Os sorteios do rng do mundo que as
## mesas antigas faziam continuam iguais (o resto do cenário não muda); o
## formato dos paredões vem do sorteio próprio do terreno.
func _buttes() -> void:
	var mat := MF.rock_mat(0)
	var boulder_mat := MF.rock_mat(3)
	var by_spot := {}
	for c in terrain.cliffs:
		if int(c["spot"]) >= 0:
			by_spot[int(c["spot"])] = c
	for i in Terrain.BUTTE_SPOTS.size():
		var sp: Vector2 = Terrain.BUTTE_SPOTS[i]
		if terrain.is_keepout(sp.x, sp.y) > 0.3:
			continue
		var r := rng.randf_range(14.0, 34.0)
		var _h := rng.randf_range(30.0, 70.0)
		var _rot := rng.randf() * TAU
		var c: Dictionary = by_spot.get(i, {})
		var cr: float = c.get("r", r)
		var cex: float = c.get("ex", 1.0)
		var crot: float = c.get("rot", 0.0)
		# pedregulhos caídos em volta
		for k in 10:
			var a := rng.randf() * TAU
			var d := rng.randf_range(1.6, 2.6) * r
			var s := rng.randf_range(1.0, 3.2)
			var brot := rng.randf() * TAU
			if c.is_empty():
				continue
			var l := Vector2(cos(a) * cr * cex, sin(a) * cr) * (d / r * 0.55 + 0.25)
			var q: Vector2 = sp + l.rotated(crot)
			var bp := Vector3(q.x, terrain.get_height(q.x, q.y) - 0.3, q.y)
			var rm := MF.add_mesh(self, MF.rock_mesh(k + i * 20, 1.0, 0.75, 28), bp, boulder_mat, Vector3(0, brot, 0), Vector3.ONE * s)
			rm.visibility_range_end = 700.0
			var sb := StaticBody3D.new()
			var sc := CollisionShape3D.new()
			var sph := SphereShape3D.new()
			sph.radius = 0.75
			sc.shape = sph
			sb.add_child(sc)
			rm.add_child(sb)
	var jun: Array[ArrayMesh] = [MF.juniper_mesh(0), MF.juniper_mesh(1), MF.juniper_mesh(2)]
	var rubble: Array[ArrayMesh] = [MF.rock_mesh(71, 1.0, 0.55, 10), MF.rock_mesh(72, 1.0, 0.7, 10), MF.rock_mesh(73, 1.0, 0.45, 10)]
	var rubble_mat := MF.rock_mat(4)
	for c in terrain.cliffs:
		var far: bool = c["far"]
		var p2: Vector2 = c["pos"]
		var res: Array = MF.cliff_mesh(int(c["seed"]), float(c["r"]), float(c["h"]), int(c["style"]), float(c["ex"]), 0 if far else 1)
		var mesh: ArrayMesh = res[0]
		var pos := Vector3(p2.x, float(c["y"]), p2.y)
		var mi := MF.add_mesh(self, mesh, pos, mat, Vector3(0, -float(c["rot"]), 0))
		mi.visibility_range_end = 0.0
		if far:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)
		var xf := mi.transform
		var lr := RandomNumberGenerator.new()
		lr.seed = int(c["seed"]) * 31 + 7
		# zimbros nos patamares, nas rampas e na borda do topo
		var pts: PackedVector3Array = res[1]
		var jx: Array = [[], [], []]
		for q in pts:
			var v := lr.randi() % 3
			var sc := lr.randf_range(1.8, 3.8) * (0.7 if v == 2 else 1.0)
			var b := Basis(Vector3.UP, lr.randf() * TAU).scaled(Vector3(sc, sc * lr.randf_range(0.8, 1.15), sc))
			jx[v].append(Transform3D(b, xf * q))
		for v in 3:
			var arr: Array[Transform3D] = []
			arr.assign(jx[v])
			if arr.size() > 0:
				_mm(jun[v], arr, null, 520.0, true)
		# blocos caídos no talude: maiores perto da parede, menores longe
		var rx: Array = [[], [], []]
		var r: float = c["r"]
		var ex: float = c["ex"]
		for k in int(clampf(r * 1.1, 24.0, 70.0)):
			var a := lr.randf() * TAU
			var f := lr.randf_range(0.92, 1.75)
			var l := Vector2(cos(a) * r * ex, sin(a) * r) * f
			var q: Vector2 = p2 + l.rotated(float(c["rot"]))
			if terrain.road_weight(q.x, q.y) > 0.05 or absf(q.y - Terrain.RAIL_Z) < 8.0:
				continue
			var sz := lr.randf_range(0.5, 2.0) * (1.8 - f * 0.6) * clampf(r / 40.0, 0.7, 1.4)
			var b := Basis.from_euler(Vector3(lr.randf_range(-0.4, 0.4), lr.randf() * TAU, lr.randf_range(-0.4, 0.4))).scaled(Vector3(sz * lr.randf_range(0.9, 1.5), sz, sz * lr.randf_range(0.8, 1.3)))
			var y := terrain.get_height(q.x, q.y) - sz * 0.25
			rx[k % 3].append(Transform3D(b, Vector3(q.x, y, q.y)))
		for v in 3:
			var arr: Array[Transform3D] = []
			arr.assign(rx[v])
			if arr.size() > 0:
				_mm(rubble[v], arr, rubble_mat, 600.0, true)


# ------------------------------------------------------------ dispersão
func _scatter() -> void:
	var cactus_meshes: Array[ArrayMesh] = []
	for v in 4:
		cactus_meshes.append(MF.cactus_mesh(v))
	var bush_mat := MF.foliage_mat(Color(0.42, 0.45, 0.33), Color(0.62, 0.62, 0.5), 0.04)
	var dry_mat := MF.foliage_mat(Color(0.52, 0.42, 0.28), Color(0.7, 0.6, 0.42), 0.03)
	var bush_meshes := [MF.bush_mesh(0, bush_mat), MF.bush_mesh(1, bush_mat), MF.bush_mesh(2, dry_mat)]
	var rock_mat := MF.rock_mat(2)
	var rock_meshes := [MF.rock_mesh(31, 1.0, 0.6, 16), MF.rock_mesh(32, 1.0, 0.8, 16), MF.rock_mesh(33, 1.0, 0.5, 16)]
	var grass_meshes := [MF.grass_blades_mesh(0, 0), MF.grass_blades_mesh(0, 1), MF.grass_blades_mesh(0, 2)]
	var tiles := int(Terrain.SIZE / TILE)
	var cactus_body := StaticBody3D.new()
	add_child(cactus_body)
	for tz in tiles:
		for tx in tiles:
			var ox := Terrain.ORIGIN.x + tx * TILE
			var oz := Terrain.ORIGIN.y + tz * TILE
			var center := Vector3(ox + TILE * 0.5, 0, oz + TILE * 0.5)
			# capim
			var gx: Array[Transform3D] = []
			var gx1: Array[Transform3D] = []
			var gx2: Array[Transform3D] = []
			var gxv: Array = [gx, gx1, gx2]
			for i in 520:
				var x := ox + rng.randf() * TILE
				var z := oz + rng.randf() * TILE
				var gw := clampf(terrain.n_grass.get_noise_2d(x, z) * 0.9 + 0.45, 0.0, 1.0)
				if rng.randf() > gw * 0.9 + terrain.wetness(x, z):
					continue
				if not _ok_spot(x, z, 0.3):
					continue
				var s := rng.randf_range(0.7, 1.5)
				# a variante sai da posição (não gasta sorteio: o mundo continua igual)
				var gv := int(absf(x * 12.9898 + z * 78.233)) % 3
				(gxv[gv] as Array[Transform3D]).append(Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(s, s * rng.randf_range(0.8, 1.4), s)), Vector3(x, terrain.get_height(x, z) - 0.02, z)))
			for gv in 3:
				var gmi := _mm(grass_meshes[gv], gxv[gv], grass_mat, 110.0, false)
				if gmi:
					grass_tiles.append(gmi)
			# arbustos
			for v in bush_meshes.size():
				var bx: Array[Transform3D] = []
				for i in 26:
					var x := ox + rng.randf() * TILE
					var z := oz + rng.randf() * TILE
					if not _ok_spot(x, z, 0.4):
						continue
					var s := rng.randf_range(0.5, 1.3)
					bx.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3.ONE * s), Vector3(x, terrain.get_height(x, z) - 0.1, z)))
				_mm(bush_meshes[v], bx, null, 320.0, true)
			# pedras pequenas
			for v in rock_meshes.size():
				var rx: Array[Transform3D] = []
				for i in 14:
					var x := ox + rng.randf() * TILE
					var z := oz + rng.randf() * TILE
					if not _ok_spot(x, z, 0.8):
						continue
					var s := rng.randf_range(0.15, 0.9)
					var n := terrain.get_normal(x, z)
					var basis := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))).scaled(Vector3.ONE * s)
					rx.append(Transform3D(basis, Vector3(x, terrain.get_height(x, z) - s * 0.15, z) + n * 0.0))
				_mm(rock_meshes[v], rx, rock_mat, 260.0, true)
			# cactos (com colisão)
			for v in cactus_meshes.size():
				var cx: Array[Transform3D] = []
				for i in 3:
					var x := ox + rng.randf() * TILE
					var z := oz + rng.randf() * TILE
					if not _ok_spot(x, z, 0.25) or terrain.wetness(x, z) > 0.1 or terrain.lushness(x, z) > 0.3:
						continue
					var s := rng.randf_range(0.8, 1.25)
					var y := terrain.get_height(x, z) - 0.2
					var cb := Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), rng.randf() * TAU, rng.randf_range(-0.05, 0.05)))
					# só uns 30% ficam, e menores (1,5 a 4,5 m); o sorteio segue
					# igual para não mudar o resto do cenário
					if _thin(x, z, 0.3):
						continue
					s *= 0.58
					cx.append(Transform3D(cb.scaled(Vector3.ONE * s), Vector3(x, y, z)))
					if not _keep_out(x, z):
						MF.add_collision_cyl(cactus_body, 0.3 * s, 5.0 * s, Vector3(x, y + 2.5 * s, z))
				_mm(cactus_meshes[v], cx, null, 650.0, true)
			# cactos baixos tipo "palma" (opúncia) — reaproveita arbusto verde achatado
			var px: Array[Transform3D] = []
			for i in 8:
				var x := ox + rng.randf() * TILE
				var z := oz + rng.randf() * TILE
				if not _ok_spot(x, z, 0.3):
					continue
				var s := rng.randf_range(0.4, 0.8)
				if _thin(x, z, 0.5):
					continue
				s *= 0.75
				px.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(s * 0.7, s * 1.3, s * 0.7)), Vector3(x, terrain.get_height(x, z) - 0.05, z)))
			_mm(MF.bush_mesh(9, MF.foliage_mat(Color(0.3, 0.42, 0.22), Color(0.42, 0.5, 0.28), 0.0)), px, null, 220.0, true)


## Descarta um ponto de forma fixa (pela posição), sem gastar o sorteio.
static func _thin(x: float, z: float, keep: float) -> bool:
	var hsh := hash(Vector2i(int(x * 10.0), int(z * 10.0)))
	return float(hsh % 1000) / 1000.0 >= keep


func _mm(mesh: Mesh, xforms_in: Array[Transform3D], material: Material, vis_end: float, shadows: bool) -> MultiMeshInstance3D:
	var xforms: Array[Transform3D] = []
	for t in xforms_in:
		if not _keep_out(t.origin.x, t.origin.z):
			xforms.append(t)
	if xforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if material:
		mi.material_override = material
	mi.visibility_range_end = vis_end
	mi.visibility_range_end_margin = 15.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


# ------------------------------------------------------------ árvores
func _trees() -> void:
	# choupos ao longo do rio
	var body := StaticBody3D.new()
	add_child(body)
	var pts := terrain.river
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var L := a.distance_to(b)
		for k in int(L / 22.0):
			var p := a.lerp(b, rng.randf())
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var perp := (b - a).normalized().orthogonal() * side * rng.randf_range(16.0, 30.0)
			var x := p.x + perp.x
			var z := p.y + perp.y
			if absf(x) > 770 or absf(z) > 770:
				continue
			var y := terrain.get_height(x, z)
			if y < Terrain.WATER_LEVEL + 0.5 or 1.0 - terrain.get_normal(x, z).y > 0.35:
				continue
			var mi := MF.add_mesh(self, MF.cottonwood_mesh(rng.randi() % 4), Vector3(x, y - 0.2, z), null, Vector3(0, rng.randf() * TAU, 0), Vector3.ONE * rng.randf_range(0.8, 1.3))
			mi.visibility_range_end = 900.0
			MF.add_collision_cyl(body, 0.45, 6.0, Vector3(x, y + 3.0, z))
	# árvores mortas espalhadas
	for i in 140:
		var x := rng.randf_range(-760, 760)
		var z := rng.randf_range(-760, 760)
		if not _ok_spot(x, z, 0.3) or terrain.lushness(x, z) > 0.5:
			continue
		var y := terrain.get_height(x, z)
		var mi := MF.add_mesh(self, MF.dead_tree_mesh(rng.randi() % 5), Vector3(x, y - 0.1, z), null, Vector3(0, rng.randf() * TAU, 0), Vector3.ONE * rng.randf_range(0.7, 1.3))
		mi.visibility_range_end = 600.0
		if _keep_out(x, z):
			mi.queue_free()
			continue
		MF.add_collision_cyl(body, 0.25, 3.0, Vector3(x, y + 1.5, z))


# ------------------------------------------------------------ tumbleweeds
## Tubo fino de 3 lados ao longo de uma linha (fio de capim seco).
static func _strand(st: SurfaceTool, pts: PackedVector3Array, r0: float, r1: float, col: Color) -> void:
	var n := pts.size()
	var rings: Array = []
	for i in n:
		var tan := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var ref := Vector3.UP if absf(tan.y) < 0.9 else Vector3.RIGHT
		var side := tan.cross(ref).normalized()
		var up := side.cross(tan).normalized()
		var rr := lerpf(r0, r1, float(i) / maxf(n - 1, 1))
		var ring: Array = []
		for k in 3:
			var a := TAU * k / 3.0
			var nrm := side * cos(a) + up * sin(a)
			ring.append([pts[i] + nrm * rr, nrm])
		rings.append(ring)
	for i in n - 1:
		for k in 3:
			var k2 := (k + 1) % 3
			var a: Array = rings[i][k]
			var b: Array = rings[i][k2]
			var c: Array = rings[i + 1][k]
			var d: Array = rings[i + 1][k2]
			for v: Array in [a, c, b, b, c, d]:
				st.set_color(col)
				st.set_normal(v[1])
				st.add_vertex(v[0])


## Rolo de capim seco: um emaranhado vazado de fios finos e curvos que
## dão voltas em torno de uma bola (uns 45 cm), alguns talos mais grossos
## saindo do miolo e espinhos curtinhos espetados para fora.
static func _tumbleweed_mesh(seed_v: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var R := 0.21
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tips: Array[Vector3] = []
	# fios em arco ao redor da bola
	for i in 170:
		var nax := Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)).normalized()
		var u := nax.cross(Vector3.UP if absf(nax.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := nax.cross(u)
		var th0 := r.randf() * TAU
		var span := r.randf_range(1.0, 2.8)
		var rad := R * r.randf_range(0.62, 1.04)
		var wob := r.randf_range(0.06, 0.18)
		var ph := r.randf() * TAU
		var pts := PackedVector3Array()
		var segs := 12
		for k in segs + 1:
			var th := th0 + span * k / segs
			var rr := rad * (1.0 + 0.07 * sin(th * 4.0 + ph))
			var p := (u * cos(th) + v * sin(th)) * rr + nax * rad * wob * sin(th * 2.0 + ph)
			pts.append(Vector3(p.x, p.y * 0.86, p.z))
		var tone := r.randf()
		var col := Color(0.78, 0.67, 0.47).lerp(Color(0.58, 0.5, 0.38), tone)
		_strand(st, pts, r.randf_range(0.0012, 0.0018), 0.0007, col)
		for k in 3:
			tips.append(pts[r.randi_range(1, segs)])
	# talos do miolo, um pouco mais grossos e escuros
	for i in 22:
		var dir := Vector3(r.randf_range(-1, 1), r.randf_range(-0.6, 1), r.randf_range(-1, 1)).normalized()
		var bend := Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)) * 0.25
		var pts := PackedVector3Array()
		# cada talo nasce num ponto diferente do miolo (não numa estrela)
		var base := Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)) * R * 0.22
		var reach := r.randf_range(0.75, 0.95)
		for k in 6:
			var t := float(k) / 5.0
			var p := base * (1.0 - t) + (dir + bend * t * t).normalized() * R * lerpf(0.05, reach, t)
			pts.append(Vector3(p.x, p.y * 0.86 - 0.02 * (1.0 - t), p.z))
		_strand(st, pts, 0.003, 0.0012, Color(0.5, 0.4, 0.28))
	# espinhos curtos para fora (o "pelo" do rolo visto de perto)
	for p in tips:
		var out := (p.normalized() + Vector3(r.randf_range(-0.6, 0.6), r.randf_range(-0.6, 0.6), r.randf_range(-0.6, 0.6))).normalized()
		var ln := r.randf_range(0.015, 0.05)
		var mid := p + out * ln * 0.5 + Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)) * ln * 0.15
		var pts := PackedVector3Array([p, mid, p + out * ln])
		_strand(st, pts, 0.0008, 0.0003, Color(0.84, 0.74, 0.54))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	# a luz atravessa um pouco os fios secos
	mat.backlight_enabled = true
	mat.backlight = Color(0.35, 0.28, 0.18)
	st.set_material(mat)
	return st.commit()


func _tumbleweeds() -> void:
	var meshes := [_tumbleweed_mesh(4242), _tumbleweed_mesh(5151)]
	for i in 12:
		# sorteia as 12 posições como antes, mas só 4 rolos existem
		var px := rng.randf_range(-100, 100)
		var pz := rng.randf_range(-100, 100)
		if i >= 4:
			continue
		var sc: float = [1.0, 0.85, 1.12, 0.94][i]
		var rb := RigidBody3D.new()
		# leve: capim seco quase não pesa (uns 150 g)
		rb.mass = 0.15
		rb.collision_layer = 8
		rb.collision_mask = 1
		rb.linear_damp = 0.15
		rb.angular_damp = 0.6
		rb.continuous_cd = true
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.19 * sc
		cs.shape = sh
		rb.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[i % 2]
		mi.scale = Vector3.ONE * sc
		mi.visibility_range_end = 110.0
		mi.visibility_range_end_margin = 10.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		rb.add_child(mi)
		var pm := PhysicsMaterial.new()
		pm.bounce = 0.3
		pm.friction = 0.9
		pm.rough = true
		rb.physics_material_override = pm
		rb.set_meta("sc", sc)
		# cada rolo pega o vento do seu jeito (fase das rajadas e "pegada")
		rb.set_meta("ph", float(i) * 2.37 + 0.6)
		rb.set_meta("grip", [0.5, 0.36, 0.62, 0.44][i])
		add_child(rb)
		tumbleweeds.append(rb)
		rb.global_position = Vector3(px, terrain.get_height(px, pz) + 0.3, pz)


func _dust() -> void:
	dust = GPUParticles3D.new()
	dust.amount = 300
	dust.lifetime = 6.0
	dust.visibility_aabb = AABB(Vector3(-60, -10, -60), Vector3(120, 30, 120))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(40, 6, 40)
	pm.direction = wind_dir
	pm.spread = 20.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 5.0
	pm.gravity = Vector3(0, -0.05, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.5
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.5
	pm.turbulence_noise_scale = 4.0
	dust.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.9, 0.78, 0.6, 0.5)
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = gt
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = m
	dust.draw_pass_1 = q
	add_child(dust)
	# poeira rasteira: nuvens grandes e ralas que varrem o chão nas rajadas
	drift = GPUParticles3D.new()
	drift.amount = 70
	drift.lifetime = 5.0
	drift.visibility_aabb = AABB(Vector3(-70, -5, -70), Vector3(140, 20, 140))
	var dpm := ParticleProcessMaterial.new()
	dpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dpm.emission_box_extents = Vector3(45, 0.6, 45)
	dpm.direction = wind_dir + Vector3(0, 0.05, 0)
	dpm.spread = 8.0
	dpm.initial_velocity_min = 6.0
	dpm.initial_velocity_max = 10.0
	dpm.gravity = Vector3(0, 0.05, 0)
	dpm.scale_min = 3.0
	dpm.scale_max = 6.5
	var dsc := Curve.new()
	dsc.add_point(Vector2(0, 0.5))
	dsc.add_point(Vector2(1, 1.4))
	var dsct := CurveTexture.new()
	dsct.curve = dsc
	dpm.scale_curve = dsct
	var dgr := Gradient.new()
	dgr.set_color(0, Color(1, 1, 1, 0))
	dgr.add_point(0.3, Color(1, 1, 1, 1))
	dgr.set_color(dgr.get_point_count() - 1, Color(1, 1, 1, 0))
	var dgt := GradientTexture1D.new()
	dgt.gradient = dgr
	dpm.color_ramp = dgt
	drift.process_material = dpm
	var dq := QuadMesh.new()
	dq.size = Vector2(1.0, 0.45)
	var dm := StandardMaterial3D.new()
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.vertex_color_use_as_albedo = true
	dm.albedo_color = Color(0.8, 0.66, 0.48, 0.16)
	dm.albedo_texture = gt
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.proximity_fade_enabled = true
	dm.proximity_fade_distance = 1.5
	dq.material = dm
	drift.draw_pass_1 = dq
	add_child(drift)


## Vento e pisoteio do capim de fios: o jogador, os cavalos e o gado perto
## da câmera entortam o capim por onde passam.
func _update_grass(gust: float, cam: Camera3D) -> void:
	var pushers: Array[Vector4] = []
	if cam:
		var cp := cam.global_position
		var cands: Array = []
		for n in get_tree().get_nodes_in_group("player"):
			cands.append([n, 0.55])
		if Game.player and Game.player.get("horse") is Node3D:
			cands.append([Game.player.get("horse"), 0.9])
		for n in get_tree().get_nodes_in_group("cattle"):
			cands.append([n, 0.95])
		var near: Array = []
		for cd: Array in cands:
			var nd := cd[0] as Node3D
			if nd == null or not nd.is_inside_tree():
				continue
			var d2 := nd.global_position.distance_squared_to(cp)
			if d2 < 3600.0:
				near.append([d2, nd.global_position, cd[1]])
		near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for k in mini(near.size(), 12):
			var gp: Vector3 = near[k][1]
			pushers.append(Vector4(gp.x, gp.y, gp.z, near[k][2]))
	while pushers.size() < 12:
		pushers.append(Vector4(0, -9999, 0, 0))
	var cnt := 0
	for v in pushers:
		if v.w > 0.0:
			cnt += 1
	for m in MF.blade_mats:
		m.set_shader_parameter("wind_time", _wind_time)
		m.set_shader_parameter("wind_strength", 0.18 + 0.32 * gust)
		m.set_shader_parameter("wind_dir", wind_dir)
		m.set_shader_parameter("pushers", pushers)
		m.set_shader_parameter("push_count", cnt)


func apply_quality(q: int) -> void:
	for g in grass_tiles:
		g.visibility_range_end = [45.0, 80.0, 110.0, 140.0][q]
	if dust:
		dust.amount = [80, 180, 300, 400][q]
	if drift:
		drift.amount = [20, 40, 70, 100][q]
	_dust_q = [0.0, 0.6, 1.0, 1.0][q]


var _spinners: Array[Node] = []
var _flicker: Array[Node] = []
var _group_t := 0.0


func _physics_process(delta: float) -> void:
	_wind_time += delta
	# vento de fundo que muda devagar, mais rajadas curtas de vez em quando
	var gust := 0.55 + 0.3 * sin(_wind_time * 0.23) * sin(_wind_time * 0.61 + 1.0)
	gust += 0.3 * maxf(0.0, sin(_wind_time * 1.3) * sin(_wind_time * 0.29 + 2.0) - 0.2)
	gust = clampf(gust + Game.weather_wind, 0.15, 1.0)
	Game.wind_gust = gust
	Game.wind_dir = wind_dir
	for m in MF.shader_mats:
		m.set_shader_parameter("wind_time", _wind_time)
	var cam := get_viewport().get_camera_3d()
	_update_grass(gust, cam)
	if cam == null:
		return
	var cp := cam.global_position
	if dust:
		dust.global_position = cp - wind_dir * 15.0
		dust.amount_ratio = 0.3 + 0.7 * gust
	if drift:
		drift.global_position = Vector3(cp.x, terrain.get_height(cp.x, cp.z) + 0.6, cp.z) - wind_dir * 20.0
		drift.amount_ratio = smoothstep(0.45, 0.95, gust)
	_update_devils(delta, cp)
	for rb in tumbleweeds:
		var d := Vector2(rb.global_position.x - cp.x, rb.global_position.z - cp.z)
		if d.length() > 120.0 or rb.global_position.y < -20.0:
			# recicla na direção do vento, à frente do jogador
			var a := rng.randf_range(-1.2, 1.2)
			var off := (-wind_dir).rotated(Vector3.UP, a) * rng.randf_range(50.0, 90.0)
			var np := cp + off
			np.x = clampf(np.x, -760, 760)
			np.z = clampf(np.z, -760, 760)
			np.y = terrain.get_height(np.x, np.z) + 0.4
			rb.global_position = np
			rb.linear_velocity = Vector3.ZERO
		# leve como é, o rolo vai quase na velocidade do vento rente ao chão
		# (arrasto: empurra pela diferença de velocidade, não com força fixa).
		# Rola girando, dá pulinhos nas lombadas e nas rajadas, oscila de
		# lado (não é uma bola perfeita) e quase para quando o vento cai.
		var gh := terrain.get_height(rb.global_position.x, rb.global_position.z)
		var hgt := rb.global_position.y - gh
		var air := clampf((hgt - 0.22) / 0.9, 0.0, 1.0)
		var wid: float = rb.get_meta("ph", 0.0)
		var gust2 := gust * (0.75 + 0.5 * sin(_wind_time * (0.7 + 0.11 * wid) + wid))
		var wind_v := wind_dir.rotated(Vector3.UP, 0.25 * sin(_wind_time * 0.37 + wid)) * (0.6 + 5.4 * gust2 * gust2)
		var hv := Vector3(rb.linear_velocity.x, 0.0, rb.linear_velocity.z)
		var drag := (wind_v - hv) * float(rb.get_meta("grip", 0.5)) * (1.0 - air * 0.6)
		rb.apply_central_force(drag)
		var spd := hv.length()
		if air < 0.05 and spd > 1.0:
			# pulinho baixo de vez em quando (lombada, galho pegando no chão)
			var hop := sin(_wind_time * (2.1 + wid * 0.013) + wid)
			if hop > 0.985:
				rb.apply_central_impulse(Vector3.UP * 0.12 * clampf(spd / 4.0, 0.3, 1.0))
			# bamboleio: o rolo torto gira um pouco em volta do próprio rumo
			rb.apply_torque(hv.normalized() * 0.0015 * sin(_wind_time * 5.0 + wid))
		if rb.linear_velocity.y > 1.6:
			rb.linear_velocity.y = 1.6
		if air < 0.5:
			for dd in devils:
				dd.push(rb)
	# girar moinhos e piscar fogueiras
	if _group_t <= 0.0:
		_group_t = 5.0
		_spinners = get_tree().get_nodes_in_group("spinners")
		_flicker = get_tree().get_nodes_in_group("flicker")
	_group_t -= delta
	for s in _spinners:
		if is_instance_valid(s):
			s.rotation.z += delta * float(s.get_meta("spin", 1.0)) * gust
	for f in _flicker:
		if not is_instance_valid(f):
			continue
		f.light_energy = 2.6 + sin(_wind_time * 17.0 + f.get_instance_id()) * 0.4 + randf() * 0.4


## Redemoinhos de poeira aparecem de tempos em tempos perto do jogador,
## a barlavento, e atravessam a paisagem levados pelo vento.
func _update_devils(delta: float, cp: Vector3) -> void:
	for i in range(devils.size() - 1, -1, -1):
		if not is_instance_valid(devils[i]):
			devils.remove_at(i)
	if _dust_q <= 0.0:
		return
	_devil_cd -= delta
	if _devil_cd > 0.0 or devils.size() >= 2:
		return
	_devil_cd = rng.randf_range(35.0, 80.0)
	var off := (-wind_dir).rotated(Vector3.UP, rng.randf_range(-1.1, 1.1)) * rng.randf_range(45.0, 100.0)
	var p := cp + off
	p.x = clampf(p.x, -740, 740)
	p.z = clampf(p.z, -740, 740)
	if terrain.wetness(p.x, p.z) > 0.3:
		return
	var d := DustDevil.new()
	d.terrain = terrain
	d.life = rng.randf_range(22.0, 40.0)
	d.height = rng.randf_range(9.0, 18.0)
	add_child(d)
	d.global_position = Vector3(p.x, terrain.get_height(p.x, p.z), p.z)
	devils.append(d)
