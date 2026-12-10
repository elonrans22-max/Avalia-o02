class_name HorseRig
extends RefCounted
## Esqueleto e animações do cavalo.
##
## As andaduras seguem a ordem real de apoio dos cascos:
##   passo      4 tempos, sequência lateral (PE, AE, PD, AD), sempre 2-3 apoios
##   trote      2 tempos, pares diagonais (AE+PD, AD+PE) com suspensão
##   meio-galope 3 tempos, mão direita: PE, (PD+AE), AD e suspensão
##   galope     4 tempos, mão direita: PE, PD, AE, AD e suspensão
## (A = anterior, P = posterior, E/D = esquerda/direita.)
## Cada casco em apoio fica parado no chão; a cinemática inversa resolve
## úmero e antebraço (até o joelho) e fêmur e tíbia (até o jarrete), e a
## canela e a quartela dobram no voo como num cavalo de verdade. O corpo sobe,
## desce e balança conforme a andadura; o pescoço acompanha o ritmo.

const LEGS := ["fl", "fr", "hl", "hr"]
const FRONT_HOME := -0.56
const HIND_HOME := 0.66

# v: velocidade de referência, T: período, D: fração de apoio,
# off: início do apoio de cada pata [AE, AD, PE, PD]
const GAITS := {
	"walk": {"hind_shift": 0.0, "v": 2.2, "T": 1.0, "D": 0.62, "off": [0.25, 0.75, 0.0, 0.5], "bob": 0.018, "bob2": true, "pitch": 0.012, "lift_f": 0.1, "lift_h": 0.08, "fold_f": 1.0, "fold_h": 0.55, "neck": 0.06, "neck2": true, "neck_base": 0.0, "tail": 0.0},
	"trot": {"hind_shift": -0.05, "v": 5.5, "T": 0.62, "D": 0.4, "off": [0.0, 0.5, 0.5, 0.0], "bob": 0.04, "bob2": true, "pitch": 0.01, "lift_f": 0.2, "lift_h": 0.14, "fold_f": 1.75, "fold_h": 0.95, "neck": 0.03, "neck2": true, "neck_base": 0.04, "tail": 0.25},
	"canter": {"hind_shift": -0.13, "v": 10.0, "T": 0.52, "D": 0.27, "off": [0.27, 0.5, 0.0, 0.25], "bob": 0.07, "bob2": false, "pitch": 0.09, "lift_f": 0.24, "lift_h": 0.17, "fold_f": 1.9, "fold_h": 1.1, "neck": 0.14, "neck2": false, "neck_base": -0.06, "tail": 0.45},
	"gallop": {"hind_shift": -0.18, "v": 16.5, "T": 0.4, "D": 0.21, "off": [0.36, 0.48, 0.0, 0.11], "bob": 0.08, "bob2": false, "pitch": 0.08, "lift_f": 0.28, "lift_h": 0.2, "fold_f": 2.05, "fold_h": 1.25, "neck": 0.17, "neck2": false, "neck_base": -0.2, "tail": 0.75},
}

static var _rig: Rig
static var _lib: AnimationLibrary


static func rig() -> Rig:
	if _rig == null:
		_rig = _make_rig()
	return _rig


static func _make_rig() -> Rig:
	var r := Rig.new()
	r.add("body", "", Vector3(0, 1.22, 0.0))
	r.add("pelvis", "body", Vector3(0, 1.32, 0.38))
	r.add("chest", "body", Vector3(0, 1.3, -0.32))
	r.add("neck1", "chest", Vector3(0, 1.36, -0.6))
	r.add("neck2", "neck1", Vector3(0, 1.56, -0.82))
	r.add("neck3", "neck2", Vector3(0, 1.76, -0.98))
	r.add("head", "neck3", Vector3(0, 1.9, -1.06))
	r.add("ear_l", "head", Vector3(-0.055, 1.97, -1.055))
	r.add("ear_r", "head", Vector3(0.055, 1.97, -1.055))
	r.add("tail1", "pelvis", Vector3(0, 1.4, 0.85))
	r.add("tail2", "tail1", Vector3(0, 1.33, 0.95))
	r.add("tail3", "tail2", Vector3(0, 1.14, 1.0))
	r.add("tail4", "tail3", Vector3(0, 0.93, 1.02))
	for side: Array in [["l", -1.0], ["r", 1.0]]:
		var s: String = side[0]
		var x: float = side[1]
		r.add("scap_f" + s, "chest", Vector3(0.14 * x, 1.46, -0.36))
		r.add("humerus_f" + s, "scap_f" + s, Vector3(0.17 * x, 1.12, -0.62))
		r.add("forearm_f" + s, "humerus_f" + s, Vector3(0.17 * x, 0.9, -0.42))
		r.add("cannon_f" + s, "forearm_f" + s, Vector3(0.16 * x, 0.5, -0.45))
		r.add("pastern_f" + s, "cannon_f" + s, Vector3(0.16 * x, 0.22, -0.45))
		r.add("hoof_f" + s, "pastern_f" + s, Vector3(0.16 * x, 0.09, -0.52))
	for side: Array in [["l", -1.0], ["r", 1.0]]:
		var s: String = side[0]
		var x: float = side[1]
		# quadril no terço de trás da garupa, soldra à frente na altura da
		# barriga, jarrete atrás (sob a ponta da nádega) e canela quase a prumo
		r.add("femur_h" + s, "pelvis", Vector3(0.19 * x, 1.24, 0.62))
		r.add("tibia_h" + s, "femur_h" + s, Vector3(0.22 * x, 0.93, 0.4))
		r.add("cannon_h" + s, "tibia_h" + s, Vector3(0.18 * x, 0.58, 0.75))
		r.add("pastern_h" + s, "cannon_h" + s, Vector3(0.17 * x, 0.22, 0.72))
		r.add("hoof_h" + s, "pastern_h" + s, Vector3(0.17 * x, 0.09, 0.66))
	return r


# ------------------------------------------------------------ pernas
## Nomes dos ossos de uma perna ("fl", "fr", "hl", "hr").
static func _leg_bones(leg: String) -> Array:
	var front := leg[0] == "f"
	var s := leg[1]
	if front:
		return ["humerus_f" + s, "forearm_f" + s, "cannon_f" + s, "pastern_f" + s, "hoof_f" + s]
	return ["femur_h" + s, "tibia_h" + s, "cannon_h" + s, "pastern_h" + s, "hoof_h" + s]


## Estado de um casco em apoio: [coroa (Vector3), inclinação do casco,
## ângulo da quartela a partir da vertical].
static func _hoof_stance(q: float, z_flat: float, x: float, front: bool) -> Array:
	# o talão sobe no fim do apoio (o casco "quebra" sobre a pinça)
	var phi := -0.55 * pow(smoothstep(0.72, 1.0, q), 1.3)
	var sole := Vector3(0, -0.09, 0.02)    # centro da sola em relação à coroa
	var toe := Vector3(0, -0.09, -0.06)
	var rot := Basis(Vector3.RIGHT, phi)
	var flat := Vector3(x, 0.0, z_flat)
	var coronet: Vector3
	if phi >= -0.0001:
		coronet = flat - sole
	else:
		var tg := flat - sole + toe
		tg.y = 0.0
		coronet = tg - rot * toe
	var load := sin(PI * clampf(q, 0.0, 1.0))
	var past := deg_to_rad(36.0) + deg_to_rad(16.0 if front else 12.0) * load - deg_to_rad(24.0) * smoothstep(0.75, 1.0, q)
	return [coronet, phi, past]


## Resolve uma perna: coroa do casco, ângulos da quartela e da canela.
static func _solve_leg(r: Rig, p: Rig.Pose, g: Array[Transform3D], leg: String, coronet: Vector3, hoof_phi: float, past_ang: float, cannon_dir: Vector3) -> float:
	var bn := _leg_bones(leg)
	var front := leg[0] == "f"
	var b0 := r.b(bn[0])
	var b1 := r.b(bn[1])
	var b2 := r.b(bn[2])
	var b3 := r.b(bn[3])
	var b4 := r.b(bn[4])
	var lp := r.local[b4].length()
	var lc := r.local[b3].length()
	var pd := Vector3(0, -cos(past_ang), -sin(past_ang))
	var fet := coronet - pd * lp
	var joint := fet - cannon_dir.normalized() * lc
	var pole := Vector3(0, 0, 1) if front else Vector3(0, 0, -1)
	var miss := r.two_bone(p, g, b0, b1, b2, joint, pole, pole)
	r.set_global(p, g, b2, Rig.aim(r.local[b3], Vector3.RIGHT, fet - g[b2].origin, Vector3.RIGHT))
	r.set_global(p, g, b3, Rig.aim(r.local[b4], Vector3.RIGHT, coronet - g[b3].origin, Vector3.RIGHT))
	r.set_global(p, g, b4, Basis(Vector3.RIGHT, hoof_phi))
	return miss


static func _gait_pose(gp: Dictionary, ph: float) -> Rig.Pose:
	var r := rig()
	var v: float = gp["v"]
	var T: float = gp["T"]
	var D: float = gp["D"]
	var L := v * T * D
	var offs: Array = gp["off"]
	var w := TAU * ph
	# ---- corpo
	var bob: float = gp["bob"]
	var y0 := 1.22
	var pitch_amp: float = gp["pitch"]
	var by: float
	var pitch: float
	if gp["bob2"]:
		# dois impulsos por ciclo: mais baixo no meio de cada apoio diagonal
		var ref: float = float(offs[0]) + D * 0.5
		by = y0 - bob * cos(2.0 * TAU * (ph - ref)) - bob * 0.5
		pitch = pitch_amp * sin(2.0 * TAU * (ph - ref))
	else:
		# um impulso: sobe na suspensão (depois da última mão), desce no apoio
		var lead: float = float(offs[1]) + D
		by = y0 - bob * 0.6 + bob * cos(TAU * (ph - lead - 0.08))
		pitch = pitch_amp * sin(TAU * (ph - float(offs[2]) - 0.05))
	var roll := 0.012 * sin(w) if gp["bob2"] else 0.0
	# ---- estado de cada casco
	var states: Array = []
	for i in 4:
		var front := i < 2
		var x := (-1.0 if i % 2 == 0 else 1.0) * (0.16 if front else 0.17)
		# nas andaduras rápidas os posteriores pisam mais à frente, sob a barriga
		var home := FRONT_HOME if front else HIND_HOME + float(gp["hind_shift"])
		var lp := fposmod(ph - float(offs[i]), 1.0)
		var z_on := home - L * 0.5
		if lp < D:
			var q := lp / D
			var st := _hoof_stance(q, z_on + L * q, x, front)
			var cd := Vector3(0, -1, 0)
			states.append([st[0], st[1], st[2], true, q, cd, 0.0])
		else:
			var s := (lp - D) / (1.0 - D)
			var a0 := _hoof_stance(1.0, z_on + L, x, front)
			var a1 := _hoof_stance(0.0, z_on, x, front)
			var e := s * s * (3.0 - 2.0 * s)
			var c0: Vector3 = a0[0]
			var c1: Vector3 = a1[0]
			var cor := c0.lerp(c1, e)
			var lift: float = gp["lift_f"] if front else gp["lift_h"]
			cor.y += lift * pow(sin(PI * pow(s, 0.75)), 1.2)
			var fold: float = gp["fold_f"] if front else gp["fold_h"]
			var k := fold * pow(sin(PI * pow(s, 0.8)), 1.4)
			states.append([cor, lerpf(a0[1], a1[1], e) - k * 0.3, lerpf(a0[2], a1[2], e), false, s, Vector3.ZERO, k])
	# ---- abaixa o corpo até as patas em apoio alcançarem o chão
	var p := r.pose()
	var g: Array[Transform3D]
	for it in 4:
		p = r.pose()
		p.root = Vector3(0, by, 0)
		p.rot[0] = Rig.E(pitch, 0, roll)
		# lombo: flexiona no galope quando os posteriores vêm à frente
		var lumbar := 0.0
		if not gp["bob2"]:
			lumbar = 0.07 * sin(TAU * (ph - float(offs[2]) + 0.15))
		p.rot[r.b("pelvis")] = Rig.E(lumbar)
		g = r.fk(p)
		var worst := 0.0
		for i in 4:
			var front := i < 2
			var leg: String = LEGS[i]
			var st: Array = states[i]
			var cor: Vector3 = st[0]
			# escápula acompanha o movimento da mão
			if front:
				var swing := clampf((FRONT_HOME - cor.z) / maxf(L * 0.5, 0.2), -1.4, 1.4)
				p.rot[r.b("scap_f" + leg[1])] = Rig.E(0.16 * swing)
				r.refresh(p, g)
			var cdir: Vector3
			if st[3]:
				# no apoio a canela fica alinhada entre o ombro/quadril e o boleto
				var top := g[r.b(_leg_bones(leg)[0])].origin
				var past: float = st[2]
				var fet := cor - Vector3(0, -cos(past), -sin(past)) * r.local[r.b(_leg_bones(leg)[4])].length()
				cdir = Vector3(0, -1, 0).lerp((fet - top).normalized(), 0.55 if front else 0.3)
			else:
				var k: float = st[6]
				cdir = Basis(Vector3.RIGHT, -k if front else k * 0.9) * Vector3(0, -1, 0.02 if front else -0.05)
			var miss := _solve_leg(r, p, g, leg, cor, st[1], st[2] + (float(st[6]) * (0.7 if front else 0.5) if not st[3] else 0.0), cdir)
			if st[3]:
				worst = maxf(worst, miss)
		if worst < 0.004:
			break
		by -= worst * 0.85
	# ---- pescoço, cabeça e cauda
	var neck: float = gp["neck"]
	var nb: float = gp["neck_base"]
	var nod := neck * (sin(2.0 * w + 0.6) if gp["neck2"] else sin(w - TAU * float(offs[2]) - 0.6))
	p.rot[r.b("neck1")] = Rig.E(nb * 0.6 + nod * 0.5)
	p.rot[r.b("neck2")] = Rig.E(nb * 0.3 + nod * 0.3, 0, 0)
	p.rot[r.b("neck3")] = Rig.E(nb * 0.2 + nod * 0.2)
	p.rot[r.b("head")] = Rig.E(-nb * 0.8 - nod * 0.6 - pitch)
	var ears := -0.25 if gp["tail"] > 0.6 else 0.05
	p.rot[r.b("ear_l")] = Rig.E(ears, 0.0, -0.1)
	p.rot[r.b("ear_r")] = Rig.E(ears, 0.0, 0.1)
	var tl: float = gp["tail"]
	var sw := 0.12 * sin(w + 0.5) * (1.0 - tl)
	p.rot[r.b("tail1")] = Rig.E(-tl * 0.8 + 0.08 * sin(w * (2.0 if gp["bob2"] else 1.0)), 0, sw)
	p.rot[r.b("tail2")] = Rig.E(-tl * 0.3, 0, sw * 1.2)
	# a crina longa da cauda pesa: o sabugo sobe e os fios caem para trás
	p.rot[r.b("tail3")] = Rig.E(-tl * 0.05 + 0.05 * sin(w - 1.0), 0, sw * 1.4)
	p.rot[r.b("tail4")] = Rig.E(tl * 0.1 + 0.08 * sin(w - 2.0), 0, sw * 1.6)
	return p


# ------------------------------------------------------------ parado
static func _stand_pose(rest_hind: bool, t: float, graze: float) -> Rig.Pose:
	var r := rig()
	var p := r.pose()
	var w := TAU * t
	var breath := sin(w * 3.0)
	var drop := 0.03 if rest_hind else 0.0
	p.root = Vector3(0, 1.21 + breath * 0.003, 0)
	p.rot[0] = Rig.E(0.004 * breath, 0, -drop * 0.6)
	p.rot[r.b("pelvis")] = Rig.E(0, 0, -drop)
	var g := r.fk(p)
	var hooves := [Vector3(-0.16, 0.0, FRONT_HOME + 0.04 * graze), Vector3(0.16, 0.0, FRONT_HOME - 0.16 * graze), Vector3(-0.17, 0.0, HIND_HOME + 0.02), Vector3(0.17, 0.0, HIND_HOME - 0.06)]
	for i in 4:
		var front := i < 2
		var leg: String = LEGS[i]
		var st := _hoof_stance(0.45, (hooves[i] as Vector3).z, (hooves[i] as Vector3).x, front)
		var cor: Vector3 = st[0]
		var phi: float = st[1]
		var past: float = deg_to_rad(38.0)
		var cdir := Vector3(0, -1, 0.02 if front else -0.06)
		if i == 3 and rest_hind:
			# posterior direito descansando, apoiado na pinça
			cor = Vector3(0.16, 0.12, HIND_HOME - 0.12)
			phi = -0.65
			past = deg_to_rad(10.0)
			cdir = Vector3(0, -1, -0.25)
		_solve_leg(r, p, g, leg, cor, phi, past, cdir)
	# pescoço relaxado; ao pastar, a cabeça vai até o capim
	var look := 0.12 * sin(w + 0.7) * (1.0 - graze)
	var chew := 0.03 * sin(w * 9.0) * graze
	p.rot[r.b("neck1")] = Rig.E(-0.06 - graze * 1.2, look * 0.4 + graze * 0.08, 0)
	p.rot[r.b("neck2")] = Rig.E(-0.03 - graze * 0.55, look * 0.4, 0)
	p.rot[r.b("neck3")] = Rig.E(0.02 - graze * 0.25, look * 0.3, 0)
	p.rot[r.b("head")] = Rig.E(0.05 + graze * 0.55 + chew, look * 0.3, 0)
	# orelhas mexendo, cauda espantando moscas
	var twitch_l := smoothstep(0.85, 1.0, sin(w * 2.0 + 0.5))
	var twitch_r := smoothstep(0.85, 1.0, sin(w * 3.0 + 2.0))
	p.rot[r.b("ear_l")] = Rig.E(-0.6 * twitch_l, 0.5 * twitch_l, -0.15)
	p.rot[r.b("ear_r")] = Rig.E(-0.3 * twitch_r, -0.7 * twitch_r, 0.15)
	var swish := pow(maxf(0.0, sin(w * 2.0)), 3.0)
	var side := signf(sin(w))
	p.rot[r.b("tail1")] = Rig.E(0.05, 0, 0.32 * swish * side)
	p.rot[r.b("tail2")] = Rig.E(0.0, 0, 0.3 * swish * side)
	p.rot[r.b("tail3")] = Rig.E(0.0, 0, 0.25 * pow(maxf(0.0, sin(w * 2.0 - 0.5)), 3.0) * side)
	p.rot[r.b("tail4")] = Rig.E(0.0, 0, 0.2 * pow(maxf(0.0, sin(w * 2.0 - 1.0)), 3.0) * side)
	return p


static func _air_pose() -> Rig.Pose:
	var r := rig()
	var p := r.pose()
	p.root = Vector3(0, 1.28, 0)
	p.rot[0] = Rig.E(0.12)
	var g := r.fk(p)
	_solve_leg(r, p, g, "fl", Vector3(-0.16, 0.55, -0.72), -1.6, 0.6, Basis(Vector3.RIGHT, -2.1) * Vector3(0, -1, 0))
	_solve_leg(r, p, g, "fr", Vector3(0.16, 0.5, -0.76), -1.5, 0.6, Basis(Vector3.RIGHT, -1.9) * Vector3(0, -1, 0))
	_solve_leg(r, p, g, "hl", Vector3(-0.17, 0.3, 0.76), -0.5, 0.3, Vector3(0, -1, -0.5))
	_solve_leg(r, p, g, "hr", Vector3(0.17, 0.28, 0.8), -0.5, 0.3, Vector3(0, -1, -0.45))
	p.rot[r.b("neck1")] = Rig.E(-0.15)
	p.rot[r.b("head")] = Rig.E(0.1)
	p.rot[r.b("tail1")] = Rig.E(-0.7)
	p.rot[r.b("tail2")] = Rig.E(-0.3)
	return p


static func _death_keys() -> Array:
	var r := rig()
	var k0 := _stand_pose(false, 0.0, 0.0)
	var k1 := k0.copy()
	k1.root = Vector3(0.05, 1.0, 0.05)
	k1.rot[0] = Rig.E(0.1, 0, 0.25)
	for leg: String in ["forearm_fl", "forearm_fr"]:
		k1.rot[r.b(leg)] = Rig.E(-0.5)
	var k2 := k1.copy()
	k2.root = Vector3(0.35, 0.55, 0.05)
	k2.rot[0] = Rig.E(0.05, 0, 0.95)
	k2.rot[r.b("neck1")] = Rig.E(-0.2, 0, -0.4)
	var k3 := k2.copy()
	k3.root = Vector3(0.62, 0.34, 0.0)
	k3.rot[0] = Rig.E(0.0, 0, 1.5)
	k3.rot[r.b("neck1")] = Rig.E(-0.25, 0.1, -0.15)
	k3.rot[r.b("neck2")] = Rig.E(-0.1, 0.0, -0.1)
	k3.rot[r.b("head")] = Rig.E(0.2, 0.0, -0.2)
	for side in ["l", "r"]:
		k3.rot[r.b("humerus_f" + side)] = Rig.E(0.5 if side == "l" else 0.2)
		k3.rot[r.b("forearm_f" + side)] = Rig.E(-0.3)
		k3.rot[r.b("cannon_f" + side)] = Rig.E(-0.6 if side == "l" else -0.2)
		k3.rot[r.b("femur_h" + side)] = Rig.E(-0.3 if side == "l" else 0.1)
		k3.rot[r.b("tibia_h" + side)] = Rig.E(0.3)
		k3.rot[r.b("cannon_h" + side)] = Rig.E(0.4 if side == "l" else 0.1)
	k3.rot[r.b("tail1")] = Rig.E(0.2, 0, 0.6)
	return [[0.0, k0], [0.35, k1], [0.8, k2], [1.15, k3], [1.6, k3]]


# ------------------------------------------------------------ biblioteca
static func library() -> AnimationLibrary:
	if _lib != null:
		return _lib
	var r := rig()
	var lib := AnimationLibrary.new()
	for gname: String in GAITS:
		var gp: Dictionary = GAITS[gname]
		lib.add_animation(gname, r.bake_cycle(func(t: float) -> Rig.Pose: return _gait_pose(gp, t), 1.0, 30))
	lib.add_animation("idle", r.bake_cycle(func(t: float) -> Rig.Pose: return _stand_pose(true, t, 0.0), 8.0, 48))
	lib.add_animation("idle_b", r.bake_cycle(func(t: float) -> Rig.Pose: return _stand_pose(false, t, 0.0), 8.0, 48))
	lib.add_animation("graze", r.bake_cycle(func(t: float) -> Rig.Pose: return _stand_pose(false, t, 1.0), 8.0, 48))
	lib.add_animation("air", r.static_anim(_air_pose()))
	lib.add_animation("death", r.bake_keys(_death_keys()))
	_lib = lib
	return lib


static func gait_speeds() -> PackedFloat32Array:
	return PackedFloat32Array([GAITS["walk"]["v"], GAITS["trot"]["v"], GAITS["canter"]["v"], GAITS["gallop"]["v"]])


static func cadence(speed: float) -> float:
	var names := ["walk", "trot", "canter", "gallop"]
	var vs := gait_speeds()
	if speed <= vs[0]:
		return 1.0 / float(GAITS["walk"]["T"]) * lerpf(0.5, 1.0, clampf(speed / vs[0], 0.0, 1.0))
	for i in 3:
		if speed <= vs[i + 1]:
			var t := (speed - vs[i]) / (vs[i + 1] - vs[i])
			var a: Dictionary = GAITS[names[i]]
			var b2: Dictionary = GAITS[names[i + 1]]
			return speed / lerpf(float(a["v"]) * float(a["T"]), float(b2["v"]) * float(b2["T"]), t)
	return speed / (float(GAITS["gallop"]["v"]) * float(GAITS["gallop"]["T"]))
