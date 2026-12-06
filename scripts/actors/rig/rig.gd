class_name Rig
extends RefCounted
## Esqueleto procedural. Cada osso tem uma posição de repouso no espaço do
## modelo e rotação de repouso nula, então girar um osso em X, Y ou Z segue
## os eixos do próprio personagem. Inclui cinemática direta, cinemática
## inversa de dois ossos e a gravação de poses como animações do Godot.

var names := PackedStringArray()
var parents := PackedInt32Array()
var rest := PackedVector3Array()      # posição global de repouso
var local := PackedVector3Array()     # posição relativa ao pai
var idx := {}


class Pose:
	var rot: Array[Quaternion] = []
	var root := Vector3.ZERO

	func _init(n: int, root_pos: Vector3) -> void:
		rot.resize(n)
		rot.fill(Quaternion())
		root = root_pos

	func copy() -> Pose:
		var p := Pose.new(rot.size(), root)
		for i in rot.size():
			p.rot[i] = rot[i]
		return p


func add(n: String, parent: String, pos: Vector3) -> int:
	var i := names.size()
	var p: int = idx[parent] if parent != "" else -1
	names.append(n)
	parents.append(p)
	rest.append(pos)
	local.append(pos - (rest[p] if p >= 0 else Vector3.ZERO))
	idx[n] = i
	return i


func b(n: String) -> int:
	return idx[n]


func count() -> int:
	return names.size()


func pose() -> Pose:
	return Pose.new(count(), rest[0])


func make_skeleton() -> Skeleton3D:
	var sk := Skeleton3D.new()
	sk.name = "Skeleton"
	for i in count():
		sk.add_bone(names[i])
	for i in count():
		if parents[i] >= 0:
			sk.set_bone_parent(i, parents[i])
		sk.set_bone_rest(i, Transform3D(Basis(), local[i]))
	sk.reset_bone_poses()
	return sk


# ------------------------------------------------------------ cinemática
func fk(p: Pose) -> Array[Transform3D]:
	var g: Array[Transform3D] = []
	g.resize(count())
	refresh(p, g, 0)
	return g


func refresh(p: Pose, g: Array[Transform3D], from := 0) -> void:
	for j in range(from, count()):
		var t := Transform3D(Basis(p.rot[j]), p.root if parents[j] < 0 else local[j])
		g[j] = t if parents[j] < 0 else g[parents[j]] * t


## Define a rotação global de um osso (no espaço do modelo).
func set_global(p: Pose, g: Array[Transform3D], i: int, basis: Basis) -> void:
	var pb := g[parents[i]].basis if parents[i] >= 0 else Basis()
	p.rot[i] = Quaternion((pb.inverse() * basis).orthonormalized())
	refresh(p, g, i)


## Gira um osso por uma rotação expressa no espaço do modelo.
func rotate_global(p: Pose, g: Array[Transform3D], i: int, r: Basis) -> void:
	set_global(p, g, i, r * g[i].basis)


static func frame(d: Vector3, f: Vector3) -> Basis:
	var y := d.normalized()
	var z := f - y * f.dot(y)
	if z.length_squared() < 1e-9:
		z = y.cross(Vector3.RIGHT) if absf(y.x) < 0.9 else y.cross(Vector3.UP)
	z = z.normalized()
	return Basis(y.cross(z), y, z)


## Rotação que leva a direção d0 para d1 e a referência f0 para f1.
static func aim(d0: Vector3, f0: Vector3, d1: Vector3, f1: Vector3) -> Basis:
	return frame(d1, f1) * frame(d0, f0).transposed()


static func E(x: float, y := 0.0, z := 0.0) -> Quaternion:
	return Quaternion.from_euler(Vector3(x, y, z))


static func EB(x: float, y := 0.0, z := 0.0) -> Basis:
	return Basis.from_euler(Vector3(x, y, z))


## Cinemática inversa de dois ossos: a (raiz), m (meio) e e (ponta).
## pole indica para onde a articulação do meio deve apontar e rest_pole é a
## mesma referência na pose de repouso.
func two_bone(p: Pose, g: Array[Transform3D], a: int, m: int, e: int, target: Vector3, pole: Vector3, rest_pole: Vector3) -> float:
	var A := g[a].origin
	var l1 := local[m].length()
	var l2 := local[e].length()
	var d := target - A
	var full := d.length()
	var dist := clampf(full, absf(l1 - l2) + 0.002, (l1 + l2) * 0.9995)
	var dir := d / maxf(full, 0.0001)
	var pp := pole - dir * pole.dot(dir)
	if pp.length_squared() < 1e-8:
		pp = rest_pole - dir * rest_pole.dot(dir)
	pp = pp.normalized()
	var ax := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var h := sqrt(maxf(l1 * l1 - ax * ax, 0.0))
	var K := A + dir * ax + pp * h
	var T := A + dir * dist
	set_global(p, g, a, aim(local[m], rest_pole, K - A, pp))
	set_global(p, g, m, aim(local[e], rest_pole, T - K, pp))
	return full - dist


static func pose_lerp(a: Pose, b2: Pose, t: float) -> Pose:
	var p := a.copy()
	for i in a.rot.size():
		p.rot[i] = a.rot[i].slerp(b2.rot[i], t)
	p.root = a.root.lerp(b2.root, t)
	return p


# ------------------------------------------------------------ animação
## Grava uma lista de poses (amostradas em tempos crescentes) como Animation.
func bake(poses: Array, times: PackedFloat32Array, length: float, loop: bool, skel := "Skeleton") -> Animation:
	var an := Animation.new()
	an.length = length
	an.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var n := poses.size()
	var tp := an.add_track(Animation.TYPE_POSITION_3D)
	an.track_set_path(tp, NodePath(skel + ":" + names[0]))
	var same := true
	for f in n:
		if not (poses[f] as Pose).root.is_equal_approx((poses[0] as Pose).root):
			same = false
	for f in (1 if same else n):
		an.position_track_insert_key(tp, times[f], (poses[f] as Pose).root)
	for i in count():
		var tr := an.add_track(Animation.TYPE_ROTATION_3D)
		an.track_set_path(tr, NodePath(skel + ":" + names[i]))
		var constant := true
		var q0: Quaternion = (poses[0] as Pose).rot[i]
		for f in n:
			if absf((poses[f] as Pose).rot[i].dot(q0)) < 0.99999:
				constant = false
				break
		var prev := q0
		for f in (1 if constant else n):
			var q: Quaternion = (poses[f] as Pose).rot[i]
			if q.dot(prev) < 0.0:
				q = -q
			prev = q
			an.rotation_track_insert_key(tr, times[f], q)
	return an


## Amostra uma função de pose (Callable(fase) -> Pose) num ciclo.
func bake_cycle(fn: Callable, length: float, samples: int, loop := true) -> Animation:
	var poses: Array = []
	var times := PackedFloat32Array()
	for f in samples + 1:
		var t := float(f) / float(samples)
		poses.append(fn.call(fposmod(t, 1.0) if loop else t))
		times.append(t * length)
	if loop:
		poses[samples] = poses[0]
	return bake(poses, times, length, loop)


## Interpola poses-chave [[tempo, Pose], ...] com suavização e grava.
func bake_keys(keys: Array, fps := 30.0, loop := false) -> Animation:
	var length: float = keys[keys.size() - 1][0]
	var poses: Array = []
	var times := PackedFloat32Array()
	var steps := maxi(1, int(ceilf(length * fps)))
	for f in steps + 1:
		var t := length * float(f) / float(steps)
		var k := 0
		while k < keys.size() - 2 and t > keys[k + 1][0]:
			k += 1
		var t0: float = keys[k][0]
		var t1: float = keys[k + 1][0]
		var u := clampf((t - t0) / maxf(t1 - t0, 0.0001), 0.0, 1.0)
		u = u * u * (3.0 - 2.0 * u)
		poses.append(pose_lerp(keys[k][1], keys[k + 1][1], u))
		times.append(t)
	return bake(poses, times, length, loop)


func static_anim(p: Pose) -> Animation:
	var an := bake([p, p], PackedFloat32Array([0.0, 1.0]), 1.0, true)
	return an
