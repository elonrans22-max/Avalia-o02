class_name SkinMesh
extends RefCounted
## Construtor de malhas com pesos de pele (até 4 ossos por vértice).
## Cada "slot" vira uma superfície com o nome do slot, para receber o
## material certo (pele, camisa, couro...).


class Surf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var uv2 := PackedVector2Array()   # opcional (só usado se tiver um por vértice)
	var cu0 := PackedFloat32Array()   # opcional: CUSTOM0 (4 floats por vértice)
	var bo := PackedInt32Array()
	var we := PackedFloat32Array()
	var ix := PackedInt32Array()


var surfs := {}
var order := PackedStringArray()


func surf(slot: String) -> Surf:
	if not surfs.has(slot):
		surfs[slot] = Surf.new()
		order.append(slot)
	return surfs[slot]


static func _push_weights(sf: Surf, w: Dictionary) -> void:
	var bs: Array[int] = []
	var ws: Array[float] = []
	for k: int in w:
		var x: float = w[k]
		if x <= 0.0005:
			continue
		var pos := ws.size()
		for q in ws.size():
			if x > ws[q]:
				pos = q
				break
		bs.insert(pos, k)
		ws.insert(pos, x)
	if bs.is_empty():
		bs.append(0)
		ws.append(1.0)
	while bs.size() > 4:
		bs.pop_back()
		ws.pop_back()
	var tot := 0.0
	for x in ws:
		tot += x
	for q in 4:
		if q < bs.size():
			sf.bo.append(bs[q])
			sf.we.append(ws[q] / tot)
		else:
			sf.bo.append(0)
			sf.we.append(0.0)


func vert(slot: String, p: Vector3, nrm: Vector3, uv: Vector2, w: Dictionary, col := Color(0, 0, 0, 1)) -> int:
	var sf := surf(slot)
	sf.v.append(p)
	sf.n.append(nrm.normalized() if nrm.length_squared() > 1e-12 else Vector3.UP)
	sf.uv.append(uv)
	sf.c.append(col)
	_push_weights(sf, w)
	return sf.v.size() - 1


## Triângulo com orientação automática (a face visível fica do lado da normal).
func tri(slot: String, a: int, b: int, c: int) -> void:
	var sf: Surf = surfs[slot]
	var pa := sf.v[a]
	var fn := (sf.v[b] - pa).cross(sf.v[c] - pa)
	if fn.dot(sf.n[a] + sf.n[b] + sf.n[c]) > 0.0:
		sf.ix.append(a)
		sf.ix.append(c)
		sf.ix.append(b)
	else:
		sf.ix.append(a)
		sf.ix.append(b)
		sf.ix.append(c)


## Grade de pontos (rows x cols). Com wrap, as colunas fecham um anel.
## centers (um por linha) orienta as normais para fora; sem ele, out_hint
## (Callable(p) -> Vector3) dá a direção "para fora".
## wfn: Callable(p: Vector3, r: int, c: int) -> Dictionary {osso: peso}
## cfn: Callable(p, r, c) -> Color (opcional)
func grid(slot: String, P: PackedVector3Array, rows: int, cols: int, wrap: bool, wfn: Callable, centers := PackedVector3Array(), cfn := Callable(), out_hint := Callable(), normals := PackedVector3Array()) -> void:
	var sf := surf(slot)
	var base := sf.v.size()
	var ucols := cols + (1 if wrap else 0)
	# comprimentos para UV em metros
	var vdist := PackedFloat32Array()
	vdist.resize(rows)
	var mid := cols / 2
	for r in rows:
		vdist[r] = 0.0 if r == 0 else vdist[r - 1] + P[r * cols + mid].distance_to(P[(r - 1) * cols + mid])
	for r in rows:
		var ud := 0.0
		for cc in ucols:
			var c := cc % cols
			var p := P[r * cols + c]
			if cc > 0:
				ud += p.distance_to(P[r * cols + (cc - 1) % cols])
			var nrm: Vector3
			if normals.size() > 0:
				nrm = normals[r * cols + c]
			else:
				var cl := c - 1
				var cr := c + 1
				if wrap:
					cl = posmod(cl, cols)
					cr = posmod(cr, cols)
				else:
					cl = maxi(cl, 0)
					cr = mini(cr, cols - 1)
				var ru := maxi(r - 1, 0)
				var rd := mini(r + 1, rows - 1)
				var du := P[r * cols + cr] - P[r * cols + cl]
				var dv := P[rd * cols + c] - P[ru * cols + c]
				nrm = du.cross(dv)
				if nrm.length_squared() < 1e-14:
					nrm = Vector3.UP
				var out := Vector3.ZERO
				if centers.size() > 0:
					out = p - centers[r]
				elif out_hint.is_valid():
					out = out_hint.call(p)
				if out.length_squared() > 0.0 and nrm.dot(out) < 0.0:
					nrm = -nrm
			var col := Color(0, 0, 0, 1)
			if cfn.is_valid():
				col = cfn.call(p, r, c)
			sf.v.append(p)
			sf.n.append(nrm.normalized())
			sf.uv.append(Vector2(ud, vdist[r]))
			sf.c.append(col)
			_push_weights(sf, wfn.call(p, r, c))
	for r in rows - 1:
		for cc in ucols - 1:
			var i0 := base + r * ucols + cc
			var i1 := i0 + 1
			var i2 := i0 + ucols
			var i3 := i2 + 1
			tri(slot, i0, i2, i1)
			tri(slot, i1, i2, i3)


## Tampa (leque) fechando um anel de pontos em torno de um centro.
func cap(slot: String, ring: PackedVector3Array, center: Vector3, nrm: Vector3, w: Dictionary, col := Color(0, 0, 0, 1)) -> void:
	var c := vert(slot, center, nrm, Vector2.ZERO, w, col)
	var first := surf(slot).v.size()
	for p in ring:
		vert(slot, p, nrm, Vector2((p - center).x, (p - center).z), w, col)
	for i in ring.size():
		tri(slot, c, first + i, first + (i + 1) % ring.size())


## Acrescenta uma malha primitiva transformada. w é um Dictionary fixo ou
## Callable(p) -> Dictionary.
func prim(slot: String, mesh: Mesh, xf: Transform3D, w: Variant, col := Color(0, 0, 0, 1)) -> void:
	var arr := mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var nb := xf.basis.inverse().transposed()
	var sf := surf(slot)
	var base := sf.v.size()
	for i in vs.size():
		var p := xf * vs[i]
		var wd: Dictionary = w if w is Dictionary else (w as Callable).call(p)
		vert(slot, p, nb * ns[i], uvs[i] * 0.3 if i < uvs.size() else Vector2.ZERO, wd, col)
	if ix.is_empty():
		for i in range(0, vs.size(), 3):
			tri(slot, base + i, base + i + 1, base + i + 2)
	else:
		for i in range(0, ix.size(), 3):
			tri(slot, base + ix[i], base + ix[i + 1], base + ix[i + 2])


## shapes: nomes das formas (blend shapes); shape_fn(i, slot, v, n) -> [v, n]
## devolve a posição e a normal de cada vértice na forma i.
func build(aabb: AABB, shapes: Array = [], shape_fn := Callable()) -> ArrayMesh:
	var am := ArrayMesh.new()
	for nm: String in shapes:
		am.add_blend_shape(nm)
	am.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for slot in order:
		var sf: Surf = surfs[slot]
		if sf.ix.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = sf.v
		arr[Mesh.ARRAY_NORMAL] = sf.n
		arr[Mesh.ARRAY_TEX_UV] = sf.uv
		if sf.uv2.size() == sf.v.size():
			arr[Mesh.ARRAY_TEX_UV2] = sf.uv2
		arr[Mesh.ARRAY_COLOR] = sf.c
		var flags := 0
		if sf.cu0.size() == sf.v.size() * 4:
			arr[Mesh.ARRAY_CUSTOM0] = sf.cu0
			flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		arr[Mesh.ARRAY_BONES] = sf.bo
		arr[Mesh.ARRAY_WEIGHTS] = sf.we
		arr[Mesh.ARRAY_INDEX] = sf.ix
		var bs := []
		for i in shapes.size():
			var bv := PackedVector3Array()
			var bn := PackedVector3Array()
			bv.resize(sf.v.size())
			bn.resize(sf.v.size())
			for k in sf.v.size():
				var r: Array = shape_fn.call(i, slot, sf.v[k], sf.n[k])
				bv[k] = r[0]
				bn[k] = r[1]
			var ba := []
			ba.resize(Mesh.ARRAY_MAX)
			ba[Mesh.ARRAY_VERTEX] = bv
			ba[Mesh.ARRAY_NORMAL] = bn
			bs.append(ba)
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, bs, {}, flags)
		am.surface_set_name(am.get_surface_count() - 1, slot)
	am.custom_aabb = aabb
	return am


func vertex_count() -> int:
	var t := 0
	for s: String in surfs:
		t += (surfs[s] as Surf).v.size()
	return t
