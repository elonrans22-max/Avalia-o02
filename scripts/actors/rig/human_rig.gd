class_name HumanRig
extends RefCounted
## Esqueleto humano e biblioteca de animações (geradas uma vez e partilhadas).
##
## As animações de locomoção são feitas por cinemática inversa: a trajetória
## de cada pé é calculada para não escorregar no chão (contato pelo calcanhar,
## rolamento do pé, saída pela ponta), o quadril sobe e desce, gira e inclina,
## o tronco gira ao contrário, os braços balançam e a cabeça se estabiliza.
## Todos os ciclos de locomoção duram 1 s (uma passada completa) para que
## possam ser misturados em fase; a velocidade real ajusta a escala de tempo.

const UPPER := ["spine", "chest", "neck", "head", "clav_l", "upperarm_l", "forearm_l", "hand_l", "fingers_l", "fingertips_l", "thumb_l", "clav_r", "upperarm_r", "forearm_r", "hand_r", "fingers_r", "fingertips_r", "thumb_r", "jaw", "index_l", "indextip_l", "index_r", "indextip_r"]
const ARMS := ["clav_l", "upperarm_l", "forearm_l", "hand_l", "fingers_l", "fingertips_l", "thumb_l", "clav_r", "upperarm_r", "forearm_r", "hand_r", "fingers_r", "fingertips_r", "thumb_r", "index_l", "indextip_l", "index_r", "indextip_r"]

# Ciclos de locomoção: velocidade de referência (m/s), período da passada (s),
# fração de apoio, etc.
const GAITS := {
	"stroll": {"v": 0.85, "T": 1.24, "D": 0.66, "bob": 0.01, "run": false, "lift": 0.075, "arm": 0.17, "elbow": 0.24, "lean": 0.025, "yaw": 0.06, "list": 0.045, "sway": 0.022, "width": 0.11, "fist": 0.3, "hs": 0.2, "to": 0.42, "kick": 0.0},
	"walk": {"v": 1.5, "T": 1.06, "D": 0.62, "bob": 0.018, "run": false, "lift": 0.09, "arm": 0.32, "elbow": 0.28, "lean": 0.05, "yaw": 0.09, "list": 0.05, "sway": 0.018, "width": 0.105, "fist": 0.35, "hs": 0.24, "to": 0.55, "kick": 0.0},
	"brisk": {"v": 2.2, "T": 0.86, "D": 0.6, "bob": 0.022, "run": false, "lift": 0.1, "arm": 0.42, "elbow": 0.42, "lean": 0.08, "yaw": 0.1, "list": 0.05, "sway": 0.014, "width": 0.1, "fist": 0.45, "hs": 0.26, "to": 0.62, "kick": 0.0},
	"jog": {"v": 3.6, "T": 0.76, "D": 0.37, "bob": 0.03, "run": true, "lift": 0.2, "arm": 0.45, "elbow": 1.25, "lean": 0.16, "yaw": 0.12, "list": 0.06, "sway": 0.012, "width": 0.08, "fist": 1.1, "hs": 0.12, "to": 0.75, "kick": 0.12},
	"run": {"v": 5.6, "T": 0.68, "D": 0.31, "bob": 0.04, "run": true, "lift": 0.32, "arm": 0.62, "elbow": 1.45, "lean": 0.26, "yaw": 0.14, "list": 0.06, "sway": 0.01, "width": 0.07, "fist": 1.3, "hs": 0.08, "to": 0.85, "kick": 0.22},
	"sprint": {"v": 7.4, "T": 0.62, "D": 0.29, "bob": 0.045, "run": true, "lift": 0.42, "arm": 0.8, "elbow": 1.55, "lean": 0.34, "yaw": 0.15, "list": 0.06, "sway": 0.008, "width": 0.065, "fist": 1.4, "hs": 0.06, "to": 0.9, "kick": 0.3},
}

static var _rig: Rig
static var _lib: AnimationLibrary

## Posição da arma (punho) em relação ao osso da mão direita.
const GUN_XF := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), Vector3(-0.0024, -0.0855, -0.0036))


static func rig() -> Rig:
	if _rig == null:
		_rig = _make_rig()
	return _rig


static func _make_rig() -> Rig:
	var r := Rig.new()
	r.add("hips", "", Vector3(0, 0.98, 0))
	r.add("spine", "hips", Vector3(0, 1.08, 0.008))
	r.add("chest", "spine", Vector3(0, 1.25, 0.012))
	r.add("neck", "chest", Vector3(0, 1.49, 0.004))
	r.add("head", "neck", Vector3(0, 1.6, 0.0))
	for side: Array in [["_l", -1.0], ["_r", 1.0]]:
		var s: String = side[0]
		var x: float = side[1]
		r.add("clav" + s, "chest", Vector3(0.025 * x, 1.45, -0.03))
		r.add("upperarm" + s, "clav" + s, Vector3(0.185 * x, 1.435, 0.0))
		r.add("forearm" + s, "upperarm" + s, Vector3(0.212 * x, 1.15, 0.012))
		r.add("hand" + s, "forearm" + s, Vector3(0.232 * x, 0.89, -0.004))
		r.add("fingers" + s, "hand" + s, Vector3(0.236 * x, 0.795, -0.008))
		r.add("fingertips" + s, "fingers" + s, Vector3(0.238 * x, 0.75, -0.008))
		r.add("thumb" + s, "hand" + s, Vector3(0.226 * x, 0.868, -0.024))
	for side: Array in [["_l", -1.0], ["_r", 1.0]]:
		var s: String = side[0]
		var x: float = side[1]
		r.add("thigh" + s, "hips", Vector3(0.092 * x, 0.935, 0.0))
		r.add("shin" + s, "thigh" + s, Vector3(0.097 * x, 0.505, -0.005))
		r.add("foot" + s, "shin" + s, Vector3(0.102 * x, 0.095, 0.025))
		r.add("toe" + s, "foot" + s, Vector3(0.106 * x, 0.022, -0.11))
	for side: Array in [["_l", -1.0], ["_r", 1.0]]:
		var s: String = side[0]
		var x: float = side[1]
		r.add("skirt_f" + s, "hips", Vector3(0.085 * x, 1.0, -0.06))
		r.add("skirt_b" + s, "hips", Vector3(0.085 * x, 1.0, 0.07))
	# Ossos extras (no fim, para não mudar os índices anteriores): mandíbula
	# (na articulação na frente da orelha) e indicador independente.
	r.add("jaw", "head", HumanMesh.HEAD_C + FaceRig.TMJ)
	for side: Array in [["_l", -1.0], ["_r", 1.0]]:
		var s: String = side[0]
		var x: float = side[1]
		r.add("index" + s, "hand" + s, Vector3(0.234 * x, 0.8, -0.033))
		r.add("indextip" + s, "index" + s, Vector3(0.236 * x, 0.755, -0.037))
	# olhos (giram no centro do globo)
	r.add("eye_l", "head", HumanMesh.HEAD_C + Vector3(-FaceRig.EYE.x, FaceRig.EYE.y, FaceRig.EYE.z))
	r.add("eye_r", "head", HumanMesh.HEAD_C + FaceRig.EYE)
	return r


# ------------------------------------------------------------ utilidades
static func _hand_basis(fingers: Vector3, thumb: Vector3) -> Basis:
	return Rig.aim(Vector3(0, -1, 0), Vector3(0, 0, -1), fingers, thumb)


static func _set_fingers(r: Rig, p: Rig.Pose, curl: float, thumb: float, spread := 0.0) -> void:
	for side: Array in [["_l", 1.0], ["_r", -1.0]]:
		var s: String = side[0]
		var k: float = side[1]
		p.rot[r.b("fingers" + s)] = Rig.E(0, 0, curl * k) * Rig.E(spread, 0, 0)
		p.rot[r.b("fingertips" + s)] = Rig.E(0, 0, curl * 1.1 * k)
		p.rot[r.b("thumb" + s)] = Rig.E(-thumb * 0.6, 0, thumb * 0.5 * k)
		p.rot[r.b("index" + s)] = Rig.E(0, 0, curl * 0.92 * k) * Rig.E(spread * 1.3, 0, 0)
		p.rot[r.b("indextip" + s)] = Rig.E(0, 0, curl * 1.05 * k)


## Indicador esticado (apontar); os outros dedos seguem fechados.
static func _point_side(r: Rig, p: Rig.Pose, s: String, amount := 1.0) -> void:
	var k := 1.0 if s == "_l" else -1.0
	p.rot[r.b("fingers" + s)] = Rig.E(0, 0, 1.45 * k)
	p.rot[r.b("fingertips" + s)] = Rig.E(0, 0, 1.5 * k)
	p.rot[r.b("thumb" + s)] = Rig.E(-0.5, 0, 0.6 * k)
	p.rot[r.b("index" + s)] = Rig.E(0, 0, 1.4 * (1.0 - amount) * k)
	p.rot[r.b("indextip" + s)] = Rig.E(0, 0, 1.4 * (1.0 - amount) * k)


static func _fingers_side(r: Rig, p: Rig.Pose, s: String, curl: float, thumb: float) -> void:
	var k := 1.0 if s == "_l" else -1.0
	p.rot[r.b("fingers" + s)] = Rig.E(0, 0, curl * k)
	p.rot[r.b("fingertips" + s)] = Rig.E(0, 0, curl * 1.1 * k)
	p.rot[r.b("thumb" + s)] = Rig.E(-thumb * 0.6, 0, thumb * 0.5 * k)
	p.rot[r.b("index" + s)] = Rig.E(0, 0, curl * 0.92 * k)
	p.rot[r.b("indextip" + s)] = Rig.E(0, 0, curl * 1.05 * k)


## Põe a mão num alvo (espaço do modelo) com uma orientação, por IK.
static func _arm_to(r: Rig, p: Rig.Pose, g: Array[Transform3D], s: String, target: Vector3, hand: Basis, elbow_pole: Vector3) -> void:
	r.two_bone(p, g, r.b("upperarm" + s), r.b("forearm" + s), r.b("hand" + s), target, elbow_pole, Vector3(0, 0, 1))
	r.set_global(p, g, r.b("hand" + s), hand)


static func _leg_to(r: Rig, p: Rig.Pose, g: Array[Transform3D], s: String, ankle: Vector3, foot: Basis, knee_pole: Vector3) -> void:
	r.two_bone(p, g, r.b("thigh" + s), r.b("shin" + s), r.b("foot" + s), ankle, knee_pole, Vector3(0, 0, -1))
	r.set_global(p, g, r.b("foot" + s), foot)


## Mantém a cabeça olhando para a frente, dividindo a correção com o pescoço.
static func _stabilize_head(r: Rig, p: Rig.Pose, g: Array[Transform3D], target: Basis, neck_share := 0.45) -> void:
	var qc := Quaternion(g[r.b("chest")].basis.orthonormalized())
	var qt := Quaternion(target.orthonormalized())
	r.set_global(p, g, r.b("neck"), Basis(qc.slerp(qt, neck_share)))
	r.set_global(p, g, r.b("head"), target)


# ------------------------------------------------------------ locomoção
## Posição do tornozelo e inclinação do pé durante o apoio (q de 0 a 1).
static func _stance(gp: Dictionary, q: float, z_contact: float) -> Array:
	var v: float = gp["v"]
	var T: float = gp["T"]
	var D: float = gp["D"]
	var hs: float = gp["hs"]
	var to: float = gp["to"]
	var flat_z := z_contact + v * T * D * q
	var heel_off := 0.56 if not gp["run"] else 0.3
	var phi := hs * (1.0 - smoothstep(0.0, 0.16, q)) - to * pow(smoothstep(heel_off, 1.0, q), 1.4)
	var heel := Vector3(0, -0.095, 0.06)
	var ball := Vector3(0, -0.075, -0.13)
	var rot := Basis(Vector3.RIGHT, phi)
	var ankle: Vector3
	if phi >= 0.0:
		var hg := Vector3(0, 0, flat_z) + heel
		hg.y = 0.0
		ankle = hg - rot * heel
	else:
		var bg := Vector3(0, 0, flat_z) + ball
		bg.y = 0.0
		ankle = bg - rot * ball
	return [ankle, phi]


## Pés, giro e inclinação do quadril numa fase do ciclo, mais a altura
## desejada do quadril e a maior altura em que as pernas de apoio ainda
## alcançam o chão.
static func _loco_feet(gp: Dictionary, ph: float) -> Array:
	var r := rig()
	var run: bool = gp["run"]
	var v: float = gp["v"]
	var T: float = gp["T"]
	var D: float = gp["D"]
	var L := v * T * D
	var w := TAU * ph
	var yaw: float = -float(gp["yaw"]) * cos(w)
	var roll: float = -float(gp["list"]) * sin(w) * (0.6 if run else 1.0)
	var sway: float = -float(gp["sway"]) * sin(w)
	var ph0 := 0.0 if not run else D * 0.5
	var bob: float = gp["bob"]
	# andando, o quadril fica mais alto no meio do apoio e mais baixo no
	# apoio duplo; correndo, mais baixo no meio do apoio (o joelho amortece)
	var y_des := 0.965 - bob * cos(2.0 * TAU * (ph - ph0))
	if run:
		y_des = 0.95 - bob * cos(2.0 * TAU * (ph - ph0))
	var feet: Array = []
	# o pé toca o chão pouco à frente do quadril; o resto do apoio fica
	# para trás, onde o calcanhar sobe e a ponta empurra (como nas pessoas)
	var z_contact := -L * (0.42 if not run else 0.34) - 0.02
	for leg: Array in [["_l", -1.0, 0.0], ["_r", 1.0, 0.5]]:
		var x: float = leg[1]
		var lp := fposmod(ph - float(leg[2]), 1.0)
		var ankle: Vector3
		var phi: float
		var toe := 0.0
		var stance := lp < D
		if stance:
			var st := _stance(gp, lp / D, z_contact)
			ankle = st[0]
			phi = st[1]
			toe = clampf(-phi, 0.0, 0.7)
		else:
			var s := (lp - D) / (1.0 - D)
			var a0: Array = _stance(gp, 1.0, z_contact)
			var a1: Array = _stance(gp, 0.0, z_contact)
			var p0: Vector3 = a0[0]
			var p1: Vector3 = a1[0]
			# Hermite com a mesma velocidade do pé apoiado no início e no fim do
			# balanço: o pé não "dispara" ao sair do chão nem freia ao tocar.
			var m := v * T * (1.0 - D)
			var s2 := s * s
			var s3 := s2 * s
			ankle = p0 * (2.0 * s3 - 3.0 * s2 + 1.0) + p1 * (3.0 * s2 - 2.0 * s3)
			ankle.z += m * ((s3 - 2.0 * s2 + s) + (s3 - s2))
			var lift: float = gp["lift"]
			var phi0: float = a0[1]
			var phi1: float = a1[1]
			if run:
				ankle.y += lift * pow(sin(PI * pow(s, 0.8)), 1.3)
				ankle.z += float(gp["kick"]) * pow(sin(PI * s), 2.0) * (1.0 - s) * 1.6
				phi = lerpf(phi0, phi1, smoothstep(0.0, 0.85, s)) - 0.25 * sin(PI * s)
			else:
				# o calcanhar sobe cedo (joelho dobrando), passa baixo no meio
				# e desce suave até o toque do calcanhar
				ankle.y += lift * pow(sin(PI * pow(s, 0.62)), 1.5)
				phi = phi0 * (1.0 - smoothstep(0.0, 0.5, s)) + phi1 * smoothstep(0.45, 0.95, s)
			toe = lerpf(lerpf(clampf(-phi0, 0.0, 0.7), -0.08, smoothstep(0.0, 0.3, s)), 0.0, smoothstep(0.7, 1.0, s))
		ankle.x = x * float(gp["width"])
		# folga no fim do apoio: a ponta do pé de trás pode sair do chão um
		# pouco antes (impulso), em vez de puxar o quadril para baixo
		var tol := 0.0
		if stance:
			var q := lp / D
			tol = (0.07 if run else 0.024 * float(gp["v"])) * smoothstep(0.7, 1.0, q) + 0.012 * (1.0 - smoothstep(0.0, 0.15, q))
		feet.append([ankle, phi, stance, toe, tol])
	# altura máxima do quadril para que as pernas de apoio alcancem o chão
	var leg_len := r.local[r.b("shin_l")].length() + r.local[r.b("foot_l")].length()
	var lim := 9.0
	for i in 2:
		if feet[i][2]:
			var a: Vector3 = feet[i][0]
			var off := Basis.from_euler(Vector3(0, yaw, roll)) * (r.rest[r.b("thigh_l" if i == 0 else "thigh_r")] - r.rest[0])
			var dxz := Vector2(a.x - (sway + off.x), a.z - off.z).length()
			lim = minf(lim, a.y + sqrt(maxf(pow(leg_len * 0.995, 2.0) - dxz * dxz, 0.0)) - off.y + float(feet[i][4]))
	return [feet, yaw, roll, sway, y_des, lim]


static var _hip_cache := {}
const HIP_N := 96


## Altura do quadril ao longo do ciclo, sem trancos: pega o menor entre o
## desejado e o alcance das pernas, "abre" os vales (mínimo numa janela)
## e alisa. Assim o quadril desce cedo e devagar antes do toque do pé, em vez
## de cair de uma vez (o que parecia um pulo a cada passo).
static func _hip_curve(gp: Dictionary) -> PackedFloat32Array:
	var key := "%s_%s_%s" % [gp["v"], gp["T"], gp["D"]]
	if _hip_cache.has(key):
		return _hip_cache[key]
	var raw := PackedFloat32Array()
	var lim := PackedFloat32Array()
	for i in HIP_N:
		var f := _loco_feet(gp, float(i) / HIP_N)
		lim.append(f[5])
		raw.append(minf(f[4], f[5]))
	var win := int(HIP_N * 0.07)
	var er := PackedFloat32Array()
	er.resize(HIP_N)
	for i in HIP_N:
		var m := 9.0
		for k in range(-win, win + 1):
			m = minf(m, raw[posmod(i + k, HIP_N)])
		er[i] = m
	var sig := HIP_N * 0.045
	var out := PackedFloat32Array()
	out.resize(HIP_N)
	for i in HIP_N:
		var acc := 0.0
		var ws := 0.0
		for k in range(-win * 2, win * 2 + 1):
			var wk := exp(-0.5 * pow(k / sig, 2.0))
			acc += er[posmod(i + k, HIP_N)] * wk
			ws += wk
		out[i] = minf(acc / ws, lim[i] + 0.012)
	_hip_cache[key] = out
	return out


static func _hip_y(gp: Dictionary, ph: float) -> float:
	var c := _hip_curve(gp)
	var x := fposmod(ph, 1.0) * HIP_N
	var i := int(x)
	return lerpf(c[i % HIP_N], c[(i + 1) % HIP_N], x - i)


static func _loco_pose(gp: Dictionary, ph: float) -> Rig.Pose:
	var r := rig()
	var p := r.pose()
	var run: bool = gp["run"]
	var w := TAU * ph
	var lf := _loco_feet(gp, ph)
	var feet: Array = lf[0]
	var yaw: float = lf[1]
	var roll: float = lf[2]
	var sway: float = lf[3]
	var y := _hip_y(gp, ph)
	p.root = Vector3(sway, y, 0.0)
	var lean: float = gp["lean"]
	p.rot[0] = Rig.E(0, yaw, roll)
	var g := r.fk(p)
	for i in 2:
		var s: String = "_l" if i == 0 else "_r"
		var a: Vector3 = feet[i][0]
		var phi: float = feet[i][1]
		var toe_out := 0.09 * (-1.0 if i == 0 else 1.0)
		var foot := Basis(Vector3.UP, toe_out) * Basis(Vector3.RIGHT, phi)
		var knee_pole := Basis(Vector3.UP, yaw * 0.5 + toe_out) * Vector3(0, 0, -1)
		_leg_to(r, p, g, s, a, foot, knee_pole)
		p.rot[r.b("toe" + s)] = Rig.E(float(feet[i][3]))
	r.refresh(p, g)
	# ---- tronco
	var chest_yaw := float(gp["yaw"]) * 0.9 * cos(w)
	var tw := chest_yaw - yaw
	p.rot[r.b("spine")] = Rig.E(-lean * 0.45, tw * 0.45, -roll * 0.6)
	# o peito "assenta" logo depois de cada toque do pé (amortece o passo)
	p.rot[r.b("chest")] = Rig.E(-lean * 0.35 + sin(2.0 * w) * 0.008 + cos(2.0 * w - 0.9) * 0.01, tw * 0.55, -roll * 0.3)
	r.refresh(p, g)
	_stabilize_head(r, p, g, Basis(Vector3.RIGHT, lean * 0.45 + (0.06 if run else 0.0)))
	# ---- braços (balanço oposto às pernas, com um pequeno atraso)
	var arm: float = gp["arm"]
	var elbow: float = gp["elbow"]
	var lag := 0.04
	for side: Array in [["_l", -1.0, 0.5], ["_r", 1.0, 0.0]]:
		var s: String = side[0]
		var x: float = side[1]
		var o: float = side[2]
		# o braço é um pêndulo: o ombro puxa, o antebraço e a mão vêm
		# atrasados (o cotovelo dobra na ida e abre na volta; o punho "arrasta")
		var sw := cos(TAU * (ph - lag + o))
		var sw2 := cos(TAU * (ph - lag - 0.07 + o))
		var sw3 := cos(TAU * (ph - lag - 0.13 + o))
		var fwd := maxf(sw2, 0.0)
		var cross := (0.18 * maxf(sw, 0.0)) if run else 0.0
		# o ombro vai junto, para a frente e um tiquinho para cima
		p.rot[r.b("clav" + s)] = Rig.E(0, sw * 0.05 * x, -x * maxf(sw, 0.0) * 0.025)
		p.rot[r.b("upperarm" + s)] = Rig.E(arm * sw + 0.05 + (0.15 if run else 0.0), cross * -x * 0.3, x * (0.09 + (0.06 if run else 0.0)) - x * cross)
		p.rot[r.b("forearm" + s)] = Rig.E(elbow + fwd * (0.35 if not run else 0.25) + (0.0 if run else 0.05 * sw2), 0, 0)
		p.rot[r.b("hand" + s)] = Rig.E(0.05 - 0.12 * sw3 * (0.4 if run else 1.0), -x * 0.15, x * 0.04 * sw3)
	_set_fingers(r, p, gp["fist"], 0.4 if not run else 0.9)
	return p


# ------------------------------------------------------------ poses paradas
static func _stand(sway := 0.0, breath := 0.0, look := 0.0, stagger := 0.0) -> Array:
	var r := rig()
	var p := r.pose()
	p.root = Vector3(sway, 0.968 - absf(sway) * 0.15, 0.0)
	p.rot[0] = Rig.E(0, 0.0, sway * 1.6)
	var g := r.fk(p)
	_leg_to(r, p, g, "_l", Vector3(-0.115, 0.095, -0.005 + stagger), Basis(Vector3.UP, -0.14), Vector3(-0.15, 0, -1))
	_leg_to(r, p, g, "_r", Vector3(0.12, 0.095, 0.02 - stagger), Basis(Vector3.UP, 0.18), Vector3(0.15, 0, -1))
	p.rot[r.b("spine")] = Rig.E(0.02 - breath * 0.01, 0, -sway * 1.2)
	p.rot[r.b("chest")] = Rig.E(0.01 - breath * 0.02, 0, -sway * 0.5)
	r.refresh(p, g)
	_stabilize_head(r, p, g, Rig.EB(0.03, look, 0))
	for side: Array in [["_l", -1.0], ["_r", 1.0]]:
		var s: String = side[0]
		var x: float = side[1]
		p.rot[r.b("clav" + s)] = Rig.E(0, 0, x * breath * 0.012)
		p.rot[r.b("upperarm" + s)] = Rig.E(0.06, 0, x * 0.1)
		p.rot[r.b("forearm" + s)] = Rig.E(0.2, 0, 0)
		p.rot[r.b("hand" + s)] = Rig.E(0.0, -x * 0.2, 0)
	_set_fingers(r, p, 0.45, 0.35)
	r.refresh(p, g)
	return [p, g]


const IDLE_ALIVE_LEN := 16.0


## Parado "vivo" (estilo 4, o do jogador): o peso passa de uma perna para a
## outra, o quadril acompanha e o ombro do lado oposto cai; os braços soltos
## balançam de leve, os dedos mexem, a mão direita vai descansar no cabo do
## revólver e depois o polegar esquerdo engancha no cinturão. A cabeça olha
## em volta. t de 0 a 1 = 16 s.
static func _idle_alive(t: float) -> Rig.Pose:
	var r := rig()
	var w := TAU * t
	# peso: perna direita (0..0,45), passa para a esquerda (0,5..0,95)
	var wt := smoothstep(0.02, 0.1, t) * (1.0 - smoothstep(0.45, 0.55, t)) - smoothstep(0.5, 0.58, t) * (1.0 - smoothstep(0.92, 1.0, t))
	var sway := 0.028 * wt + 0.004 * sin(w * 5.0)
	var breath := 0.5 + 0.5 * sin(w * 4.0)
	var look := 0.22 * sin(w * 2.0 + 1.1) + 0.07 * sin(w * 5.0 + 0.4) - 0.1 * smoothstep(0.62, 0.7, t) * (1.0 - smoothstep(0.78, 0.86, t))
	var st := _stand(sway, breath, look, 0.03 * wt)
	var p: Rig.Pose = st[0]
	var g: Array[Transform3D] = st[1]
	# contrapeso: o peito inclina para o lado contrário do quadril, o ombro
	# do lado do peso cai um pouco
	p.rot[r.b("chest")] = Rig.E(0.01 - breath * 0.02, -0.05 * wt, 0.035 * wt)
	r.refresh(p, g)
	_stabilize_head(r, p, g, Rig.EB(0.03 + 0.04 * sin(w * 3.0), look, -0.03 * wt))
	for side: Array in [["_l", -1.0], ["_r", 1.0]]:
		var s: String = side[0]
		var x: float = side[1]
		p.rot[r.b("clav" + s)] = Rig.E(0, 0, x * (breath * 0.014 - 0.02 * wt * x))
		var swing := 0.03 * sin(w * 3.0 + x) + 0.02 * sin(w * 7.0 + 2.0 * x)
		p.rot[r.b("upperarm" + s)] = Rig.E(0.06 + swing, 0, x * (0.1 + breath * 0.012))
		p.rot[r.b("forearm" + s)] = Rig.E(0.22 + 0.08 * sin(w * 2.0 + x * 1.3), 0, 0)
		p.rot[r.b("hand" + s)] = Rig.E(0.05 * sin(w * 4.0 + x), -x * 0.2, 0)
	r.refresh(p, g)
	# mão direita no cabo do revólver (0,22..0,46)
	var kr := smoothstep(0.2, 0.26, t) * (1.0 - smoothstep(0.43, 0.49, t))
	if kr > 0.0:
		var hb := _hand_basis(Vector3(0.1, -0.85, 0.5).normalized(), Vector3(-0.3, 0.2, -0.9).normalized())
		var rest := g[r.b("hand_r")]
		_arm_to(r, p, g, "_r", rest.origin.lerp(Vector3(0.2, 1.02, 0.02), kr), rest.basis.slerp(hb, kr), Vector3(1, 0.1, 0.7).normalized())
	# polegar esquerdo no cinturão (0,62..0,9)
	var kl := smoothstep(0.6, 0.66, t) * (1.0 - smoothstep(0.86, 0.92, t))
	if kl > 0.0:
		var rest := g[r.b("hand_l")]
		_arm_to(r, p, g, "_l", rest.origin.lerp(Vector3(-0.13, 1.01, -0.11), kl), rest.basis.slerp(Rig.EB(0, -PI / 2, 0.2), kl), Vector3(-1, -0.2, 0.6))
	# dedos: abrem e fecham devagar, cada mão no seu tempo
	var cl := 0.45 + 0.18 * sin(w * 3.0) + 0.1 * sin(w * 11.0)
	var cr := 0.45 + 0.18 * sin(w * 2.0 + 1.7) + 0.1 * sin(w * 9.0 + 0.6)
	_fingers_side(r, p, "_l", lerpf(cl, 0.35, kl), lerpf(0.35, -0.5, kl))
	_fingers_side(r, p, "_r", lerpf(cr, 0.8, kr), 0.35)
	return p


## estilo 0 braços soltos, 1 polegares no cinturão, 2 braços cruzados,
## 3 mãos juntas na frente (o 4, do jogador, é _idle_alive).
static func _idle_pose(style: int, t: float) -> Rig.Pose:
	var r := rig()
	var w := TAU * t
	var sway := 0.014 * sin(w)
	var breath := 0.5 + 0.5 * sin(2.0 * w)
	var look := 0.12 * sin(w * 1.0 + 1.3) + 0.05 * sin(w * 3.0)
	var st := _stand(sway, breath, look, 0.0)
	var p: Rig.Pose = st[0]
	var g: Array[Transform3D] = st[1]
	match style:
		1:
			_arm_to(r, p, g, "_l", Vector3(-0.12, 1.01, -0.115), Rig.EB(0, -PI / 2, 0.2), Vector3(-1, -0.2, 0.6))
			_arm_to(r, p, g, "_r", Vector3(0.12, 1.01, -0.115), Rig.EB(0, PI / 2, -0.2), Vector3(1, -0.2, 0.6))
			_fingers_side(r, p, "_l", 0.35, -0.5)
			_fingers_side(r, p, "_r", 0.35, -0.5)
		2:
			var b := breath * 0.006
			_arm_to(r, p, g, "_l", Vector3(0.115, 1.19 + b, -0.165), Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0)).inverse().transposed(), Vector3(-1, -0.6, 0.3))
			_arm_to(r, p, g, "_r", Vector3(-0.1, 1.23 + b, -0.175), Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)).inverse().transposed(), Vector3(1, -0.6, 0.3))
			_fingers_side(r, p, "_l", 0.6, 0.3)
			_fingers_side(r, p, "_r", 0.3, 0.2)
		3:
			_arm_to(r, p, g, "_l", Vector3(-0.035, 0.97, -0.155), Rig.EB(0.2, -PI / 2 + 0.3, 0.3), Vector3(-1, -0.4, 0.5))
			_arm_to(r, p, g, "_r", Vector3(0.03, 0.985, -0.16), Rig.EB(0.2, PI / 2 - 0.3, -0.3), Vector3(1, -0.4, 0.5))
			_fingers_side(r, p, "_l", 0.7, 0.4)
			_fingers_side(r, p, "_r", 0.7, 0.4)
		_:
			for side: Array in [["_l", -1.0], ["_r", 1.0]]:
				var s: String = side[0]
				var x: float = side[1]
				p.rot[r.b("upperarm" + s)] = Rig.E(0.05 + 0.02 * sin(w + x), 0, x * (0.1 + breath * 0.01))
	return p


static func _aim_pistol_pose() -> Rig.Pose:
	var r := rig()
	var st := _stand(0.0, 0.3, 0.0, 0.06)
	var p: Rig.Pose = st[0]
	var g: Array[Transform3D] = st[1]
	p.rot[r.b("spine")] = Rig.E(-0.02, 0.1, 0)
	p.rot[r.b("chest")] = Rig.E(0.0, 0.08, 0)
	r.refresh(p, g)
	_arm_to(r, p, g, "_r", Vector3(0.13, 1.42, -0.53), _hand_basis(Vector3(0, -0.02, -1), Vector3(0, 1, 0)), Vector3(0.5, -1, 0.3))
	_fingers_side(r, p, "_r", 1.45, 0.6)
	p.rot[r.b("upperarm_l")] = Rig.E(0.15, 0, -0.18)
	p.rot[r.b("forearm_l")] = Rig.E(0.45, 0, 0)
	_fingers_side(r, p, "_l", 0.6, 0.3)
	r.refresh(p, g)
	_stabilize_head(r, p, g, Rig.EB(-0.02, 0.0, 0.06), 0.5)
	return p


static func _aim_rifle_pose() -> Rig.Pose:
	var r := rig()
	var st := _stand(0.0, 0.3, 0.0, 0.1)
	var p: Rig.Pose = st[0]
	var g: Array[Transform3D] = st[1]
	p.rot[r.b("spine")] = Rig.E(-0.04, -0.18, 0)
	p.rot[r.b("chest")] = Rig.E(-0.03, -0.17, 0.03)
	r.refresh(p, g)
	p.rot[r.b("clav_r")] = Rig.E(0.15, -0.15, 0.08)
	r.refresh(p, g)
	_arm_to(r, p, g, "_r", Vector3(0.11, 1.44, -0.13), _hand_basis(Vector3(0.03, -0.04, -1), Vector3(-0.2, 1, 0)), Vector3(1, -0.4, 0.3))
	_support_hand(r, p, g, 0.3)
	_fingers_side(r, p, "_r", 1.4, 0.6)
	_fingers_side(r, p, "_l", 0.9, 0.5)
	_stabilize_head(r, p, g, Rig.EB(-0.14, 0.05, 0.22), 0.5)
	return p


## Mão esquerda por baixo da telha do rifle (a dist cm à frente do punho).
static func _support_hand(r: Rig, p: Rig.Pose, g: Array[Transform3D], dist: float) -> void:
	var gun := g[r.b("hand_r")] * GUN_XF
	var bar := (gun.basis * Vector3(0, 0, -1)).normalized()
	var up := (gun.basis * Vector3(0, 1, 0)).normalized()
	var right := bar.cross(up).normalized()
	var fdir := (bar * 0.8 + right * 0.6).normalized()
	var thumb := up.cross(fdir).normalized()
	var under := gun * Vector3(0.0, 0.012, -dist)
	var wrist := under - fdir * 0.05 - up * 0.018
	_arm_to(r, p, g, "_l", wrist, _hand_basis(fdir, thumb), Vector3(-0.5, -1, 0.1))


static func _hold_pistol_pose() -> Rig.Pose:
	var r := rig()
	var st := _stand()
	var p: Rig.Pose = st[0]
	var g: Array[Transform3D] = st[1]
	_arm_to(r, p, g, "_r", Vector3(0.22, 1.0, -0.17), _hand_basis(Vector3(0, -0.75, -0.65), Vector3(-0.2, 0.6, -0.7)), Vector3(0.4, -0.2, 1))
	_fingers_side(r, p, "_r", 1.45, 0.6)
	return p


static func _carry_rifle_pose() -> Rig.Pose:
	var r := rig()
	var st := _stand()
	var p: Rig.Pose = st[0]
	var g: Array[Transform3D] = st[1]
	var barrel := Vector3(-0.45, 0.62, -0.62).normalized()
	var rh := Vector3(0.15, 1.04, -0.16)
	_arm_to(r, p, g, "_r", rh, _hand_basis(barrel, Vector3(-0.3, 0.3, 0.9).normalized()), Vector3(1, -0.3, 0.6))
	_support_hand(r, p, g, 0.34)
	_fingers_side(r, p, "_r", 1.4, 0.6)
	_fingers_side(r, p, "_l", 1.0, 0.6)
	return p


static func _reload_pose(t: float) -> Rig.Pose:
	var r := rig()
	var st := _stand()
	var p: Rig.Pose = st[0]
	var g: Array[Transform3D] = st[1]
	p.rot[r.b("chest")] = Rig.E(-0.08, 0.05, 0)
	r.refresh(p, g)
	var gun := Vector3(0.05, 1.18, -0.27)
	_arm_to(r, p, g, "_r", gun, _hand_basis(Vector3(-0.5, 0.45, -0.75).normalized(), Vector3(-0.2, 0.75, 0.6)), Vector3(1, -0.5, 0.4))
	# mão esquerda: vai ao cinto buscar balas e volta à arma
	var w := 0.5 - 0.5 * cos(TAU * t)
	var belt := Vector3(-0.14, 1.03, -0.1)
	var load := gun + Vector3(-0.07, 0.03, -0.02)
	var lh := belt.lerp(load, w) + Vector3(0, 0.05 * sin(PI * w), -0.03 * sin(PI * w))
	_arm_to(r, p, g, "_l", lh, _hand_basis(Vector3(0.6, -0.5, -0.6).normalized(), Vector3(0.3, 0.5, -0.8)), Vector3(-1, -0.6, 0.3))
	_fingers_side(r, p, "_r", 1.45, 0.6)
	_fingers_side(r, p, "_l", 0.4 + 0.6 * w, 0.8)
	_stabilize_head(r, p, g, Rig.EB(0.35, 0.05, 0), 0.5)
	return p


## Montado. gallop=0 passo, 1 galope (inclinado, de pé nos estribos).
static func _ride_pose(gallop: float, t: float) -> Rig.Pose:
	var r := rig()
	var p := r.pose()
	var w := TAU * t
	p.root = Vector3(0, 0.98 + gallop * (0.05 + 0.015 * sin(w)), 0.02 + gallop * 0.05)
	p.rot[0] = Rig.E(-0.05 - gallop * 0.15, 0, 0.012 * sin(w) * (1.0 - gallop))
	var g := r.fk(p)
	for side: Array in [["_l", -1.0], ["_r", 1.0]]:
		var s: String = side[0]
		var x: float = side[1]
		var ankle := Vector3(x * 0.4, 0.33 + gallop * 0.02, -0.08 - gallop * 0.04)
		_leg_to(r, p, g, s, ankle, Basis(Vector3.UP, x * 0.35) * Basis(Vector3.RIGHT, 0.12 + gallop * 0.12), Vector3(x * 0.8, 0.2, -1))
		p.rot[r.b("toe" + s)] = Rig.E(0.0)
	r.refresh(p, g)
	var lean := 0.05 + gallop * 0.42
	p.rot[r.b("spine")] = Rig.E(-lean * 0.5 + 0.015 * sin(w), 0, 0)
	p.rot[r.b("chest")] = Rig.E(-lean * 0.5, 0, 0)
	r.refresh(p, g)
	_stabilize_head(r, p, g, Rig.EB(0.04 + gallop * 0.1, 0.0, 0.0))
	# rédeas na mão esquerda à frente do arreio; direita apoiada na coxa ou
	# também nas rédeas no galope
	var rein := Vector3(-0.04, 1.13 - gallop * 0.05, -0.34 - gallop * 0.16) + Vector3(0, 0.015 * sin(w), 0)
	_arm_to(r, p, g, "_l", rein, _hand_basis(Vector3(0.5, -0.3, -0.8).normalized(), Vector3(0.2, 1, 0)), Vector3(-1, -0.6, 0.4))
	var rh := Vector3(0.18, 1.02, -0.2).lerp(rein + Vector3(0.08, 0.01, 0.02), gallop)
	_arm_to(r, p, g, "_r", rh, _hand_basis(Vector3(-0.3, -0.5, -0.8).normalized(), Vector3(-0.3, 1, 0)), Vector3(1, -0.6, 0.4))
	_fingers_side(r, p, "_l", 1.3, 0.7)
	_fingers_side(r, p, "_r", 0.8 + gallop * 0.5, 0.5)
	return p


## Sentado no banco da carroça segurando as guias com as duas mãos sobre os
## joelhos. Ciclo de 6 s: balança com o banco, respira, olha em volta e de
## vez em quando sacode as guias.
## No espaço do modelo o assento fica em y = 0.45 e os pés em y = 0.
static func _sit_pose(t: float) -> Rig.Pose:
	var r := rig()
	var p := r.pose()
	var w := TAU * t
	var bump := 0.006 * sin(w * 6.0) + 0.003 * sin(w * 11.0 + 1.0)
	var breath := 0.5 + 0.5 * sin(w * 2.0)
	p.root = Vector3(0.004 * sin(w * 3.0), 0.555 + bump, 0.06)
	p.rot[0] = Rig.E(0.16, 0.0, 0.01 * sin(w * 3.0))
	var g := r.fk(p)
	for side: Array in [["_l", -1.0], ["_r", 1.0]]:
		var s: String = side[0]
		var x: float = side[1]
		var ankle := Vector3(x * 0.16, 0.095, -0.4 - (0.04 if x > 0.0 else 0.0))
		_leg_to(r, p, g, s, ankle, Basis(Vector3.UP, -x * 0.16), Vector3(x * 0.25, 0.4, -1))
	r.refresh(p, g)
	p.rot[r.b("spine")] = Rig.E(-0.24 - breath * 0.01, 0, 0)
	p.rot[r.b("chest")] = Rig.E(-0.1 - breath * 0.015, 0, 0)
	r.refresh(p, g)
	# olha a estrada, às vezes para um lado e para o outro
	var look := 0.45 * smoothstep(0.25, 0.32, t) * smoothstep(0.45, 0.38, t) - 0.35 * smoothstep(0.62, 0.7, t) * smoothstep(0.84, 0.77, t)
	_stabilize_head(r, p, g, Rig.EB(0.08, look, 0.0))
	# sacudida das guias perto do fim do ciclo
	var flick := sin(PI * clampf((t - 0.9) / 0.08, 0.0, 1.0))
	for side: Array in [["_l", -1.0], ["_r", 1.0]]:
		var s: String = side[0]
		var x: float = side[1]
		var hand := Vector3(x * 0.11, 0.74 + bump * 0.5 + flick * 0.09, -0.4 - flick * 0.08)
		_arm_to(r, p, g, s, hand, _hand_basis(Vector3(-x * 0.25, -0.35, -0.9).normalized(), Vector3(-x * 0.3, 1, 0)), Vector3(x, -0.5, 0.5))
		_fingers_side(r, p, s, 1.35, 0.75)
	return p


static func _air_pose() -> Rig.Pose:
	var r := rig()
	var p := r.pose()
	p.root = Vector3(0, 1.0, 0)
	p.rot[r.b("thigh_l")] = Rig.E(0.9, 0, -0.08)
	p.rot[r.b("shin_l")] = Rig.E(-1.3)
	p.rot[r.b("foot_l")] = Rig.E(0.2)
	p.rot[r.b("thigh_r")] = Rig.E(0.2, 0, 0.06)
	p.rot[r.b("shin_r")] = Rig.E(-0.9)
	p.rot[r.b("foot_r")] = Rig.E(-0.2)
	p.rot[r.b("spine")] = Rig.E(-0.12)
	p.rot[r.b("upperarm_l")] = Rig.E(0.5, 0, -0.5)
	p.rot[r.b("forearm_l")] = Rig.E(0.7)
	p.rot[r.b("upperarm_r")] = Rig.E(-0.3, 0, 0.6)
	p.rot[r.b("forearm_r")] = Rig.E(0.6)
	_set_fingers(r, p, 0.5, 0.4)
	return p


static func _cower_pose(t: float) -> Rig.Pose:
	var r := rig()
	var p := r.pose()
	var shake := 0.012 * sin(TAU * t * 6.0)
	p.root = Vector3(0, 0.56 + shake, 0.1)
	p.rot[0] = Rig.E(-0.5)
	var g := r.fk(p)
	_leg_to(r, p, g, "_l", Vector3(-0.15, 0.1, -0.12), Basis(Vector3.UP, -0.2) * Basis(Vector3.RIGHT, -0.5), Vector3(-0.3, 0, -1))
	_leg_to(r, p, g, "_r", Vector3(0.15, 0.1, -0.05), Basis(Vector3.UP, 0.2) * Basis(Vector3.RIGHT, -0.6), Vector3(0.3, 0, -1))
	p.rot[r.b("spine")] = Rig.E(-0.35)
	p.rot[r.b("chest")] = Rig.E(-0.3)
	r.refresh(p, g)
	_stabilize_head(r, p, g, Rig.EB(-0.9, 0, 0), 0.5)
	var hd := g[r.b("head")].origin
	_arm_to(r, p, g, "_l", hd + Vector3(-0.06, 0.14, -0.04), _hand_basis(Vector3(0.6, 0.2, 0.3).normalized(), Vector3(0, 0.3, -1)), Vector3(-1, 0.3, -0.5))
	_arm_to(r, p, g, "_r", hd + Vector3(0.06, 0.15, -0.02), _hand_basis(Vector3(-0.6, 0.2, 0.3).normalized(), Vector3(0, 0.3, -1)), Vector3(1, 0.3, -0.5))
	_set_fingers(r, p, 0.3, 0.2)
	return p


## Queda: back=true cai de costas, senão de bruços.
static func _death_keys(back: bool) -> Array:
	var r := rig()
	var dir := 1.0 if back else -1.0
	var k0 := _stand()[0] as Rig.Pose
	# golpe: tronco dobra, joelhos cedem
	var k1 := k0.copy()
	k1.root = Vector3(0, 0.86, 0.04 * dir)
	k1.rot[0] = Rig.E(0.15 * dir)
	k1.rot[r.b("spine")] = Rig.E(0.25 * dir if back else -0.35)
	k1.rot[r.b("chest")] = Rig.E(0.2 * dir if back else -0.3)
	k1.rot[r.b("head")] = Rig.E(0.3 * dir, 0.2, 0.1)
	k1.rot[r.b("thigh_l")] = Rig.E(0.5, 0, -0.05)
	k1.rot[r.b("shin_l")] = Rig.E(-0.9)
	k1.rot[r.b("thigh_r")] = Rig.E(0.2, 0, 0.05)
	k1.rot[r.b("shin_r")] = Rig.E(-0.6)
	k1.rot[r.b("upperarm_l")] = Rig.E(0.8 if back else 0.3, 0, -0.6)
	k1.rot[r.b("forearm_l")] = Rig.E(0.9)
	k1.rot[r.b("upperarm_r")] = Rig.E(0.9 if back else 0.4, 0, 0.7)
	k1.rot[r.b("forearm_r")] = Rig.E(0.7)
	# caindo
	var k2 := k1.copy()
	k2.root = Vector3(0.03, 0.5, 0.35 * dir)
	k2.rot[0] = Rig.E(0.9 * dir, 0.1, 0.1)
	k2.rot[r.b("thigh_l")] = Rig.E(0.9, 0, -0.15)
	k2.rot[r.b("shin_l")] = Rig.E(-1.2)
	k2.rot[r.b("thigh_r")] = Rig.E(0.6, 0, 0.2)
	k2.rot[r.b("shin_r")] = Rig.E(-0.8)
	k2.rot[r.b("upperarm_l")] = Rig.E(1.9 if back else 0.9, 0, -0.9)
	k2.rot[r.b("upperarm_r")] = Rig.E(1.7 if back else 1.1, 0, 1.0)
	k2.rot[r.b("forearm_l")] = Rig.E(0.4)
	k2.rot[r.b("forearm_r")] = Rig.E(0.5)
	# no chão
	var k3 := k2.copy()
	k3.root = Vector3(0.05, 0.12, 0.82 * dir)
	k3.rot[0] = Rig.E(1.5 * dir, 0.15, 0.12)
	k3.rot[r.b("spine")] = Rig.E(0.05 * dir)
	k3.rot[r.b("chest")] = Rig.E(0.04 * dir)
	k3.rot[r.b("neck")] = Rig.E(0.1 * dir)
	k3.rot[r.b("head")] = Rig.E(0.15 * dir, 0.7, 0.1)
	k3.rot[r.b("thigh_l")] = Rig.E(0.35, 0, -0.18)
	k3.rot[r.b("shin_l")] = Rig.E(-0.6)
	k3.rot[r.b("foot_l")] = Rig.E(-0.5, -0.4, 0)
	k3.rot[r.b("thigh_r")] = Rig.E(0.05, 0, 0.2)
	k3.rot[r.b("shin_r")] = Rig.E(-0.1)
	k3.rot[r.b("foot_r")] = Rig.E(-0.6, 0.4, 0)
	k3.rot[r.b("upperarm_l")] = Rig.E(2.4 if back else 0.2, 0.3, -1.1)
	k3.rot[r.b("forearm_l")] = Rig.E(0.6)
	k3.rot[r.b("upperarm_r")] = Rig.E(1.9 if back else -0.2, -0.2, 1.3)
	k3.rot[r.b("forearm_r")] = Rig.E(1.1)
	_set_fingers(r, k3, 0.6, 0.3)
	# assentar com um pequeno quique
	var k4 := k3.copy()
	k4.root = k3.root + Vector3(0, 0.03, 0.02 * dir)
	k4.rot[0] = Rig.E(1.45 * dir, 0.15, 0.12)
	return [[0.0, k0], [0.18, k1], [0.5, k2], [0.78, k3], [0.9, k4], [1.05, k3], [1.4, k3]]


# ------------------------------------------------------------ desmontar
const DISMOUNT_LEN := 3.0
## Onde o cavaleiro termina, no espaço do modelo montado (o chão fica em y).
const DISMOUNT_END := Vector3(-0.7, 0.0, 0.02)


## Altura do chão no espaço do modelo do cavaleiro (que fica 0.88 abaixo
## do ponto da sela).
static func ride_ground() -> float:
	return -(HorseMesh.seat_point().y - 0.88)


## Chaves da descida pelo lado esquerdo: [t, raiz, giro, inclinação,
## tornozelo E, tornozelo D, mão E, mão D, olhar].
static func _dismount_keys() -> Array:
	var G := ride_ground()
	var st_l := Vector3(-0.4, 0.33, -0.08)
	var horn := Vector3(-0.02, 1.0, -0.25)
	var seat := Vector3(0.04, 0.95, 0.12)
	var mane := Vector3(-0.08, 1.04, -0.4)
	return [
		[0.0, Vector3(0, 0.98, 0.02), 0.0, 0.05, st_l, Vector3(0.4, 0.33, -0.08), Vector3(-0.04, 1.13, -0.34), Vector3(0.18, 1.02, -0.2), 0.0],
		[0.45, Vector3(-0.04, 1.0, 0.02), -0.1, 0.12, st_l, Vector3(0.44, 0.4, -0.02), horn, Vector3(0.12, 1.0, -0.05), -0.45],
		[1.0, Vector3(-0.16, 1.2, 0.06), -0.55, 0.45, st_l, Vector3(0.34, 1.12, 0.5), mane, seat, -0.2],
		[1.45, Vector3(-0.3, 1.16, 0.08), -1.15, 0.38, st_l, Vector3(-0.2, 1.08, 0.55), mane, seat, 0.1],
		[1.9, Vector3(-0.52, G + 1.02, 0.08), -1.45, 0.2, st_l + Vector3(-0.03, -0.02, 0.02), Vector3(-0.74, G + 0.095, 0.24), horn + Vector3(-0.05, 0, 0), seat + Vector3(-0.08, 0, 0), 0.2],
		[2.35, Vector3(-0.66, G + 0.95, 0.06), -1.5, 0.08, Vector3(-0.6, G + 0.095, -0.14), Vector3(-0.74, G + 0.095, 0.22), horn + Vector3(-0.1, -0.02, 0), Vector3(-0.42, G + 0.98, 0.3), 0.0],
		[DISMOUNT_LEN, Vector3(-0.7, G + 0.968, 0.02), -0.2, 0.0, Vector3(-0.815, G + 0.095, 0.0), Vector3(-0.58, G + 0.095, 0.04), Vector3(-0.95, G + 0.9, 0.02), Vector3(-0.47, G + 0.9, 0.04), -0.3],
	]


static func _key_val(keys: Array, idx: int, t: float):
	var k := 0
	while k < keys.size() - 2 and t > float(keys[k + 1][0]):
		k += 1
	var a: Array = keys[k]
	var b: Array = keys[k + 1]
	var pre: Array = keys[maxi(k - 1, 0)]
	var post: Array = keys[mini(k + 2, keys.size() - 1)]
	var u := clampf((t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001), 0.0, 1.0)
	if a[idx] is Vector3:
		var va: Vector3 = a[idx]
		return va.cubic_interpolate(b[idx], pre[idx], post[idx], u)
	return cubic_interpolate(float(a[idx]), float(b[idx]), float(pre[idx]), float(post[idx]), u)


## Desmontar: firma a mão esquerda no arreio e a direita na sela, fica de pé
## no estribo esquerdo, passa a perna direita por cima da garupa, desce com
## o pé direito, tira o esquerdo do estribo e se ajeita de pé ao lado do
## cavalo, olhando para a frente.
static func _dismount_pose(tn: float) -> Rig.Pose:
	var r := rig()
	var keys := _dismount_keys()
	var t := tn * DISMOUNT_LEN
	if t < 0.03:
		return _ride_pose(0.0, 0.0)
	var root: Vector3 = _key_val(keys, 1, t)
	var yaw: float = _key_val(keys, 2, t)
	var lean: float = _key_val(keys, 3, t)
	var la: Vector3 = _key_val(keys, 4, t)
	var ra: Vector3 = _key_val(keys, 5, t)
	var lh: Vector3 = _key_val(keys, 6, t)
	var rh: Vector3 = _key_val(keys, 7, t)
	var look: float = _key_val(keys, 8, t)
	var p := r.pose()
	p.root = root
	var by := Basis(Vector3.UP, yaw)
	p.rot[0] = Quaternion(by) * Rig.E(-lean * 0.35)
	var g := r.fk(p)
	var fwd := by * Vector3(0, 0, -1)
	var rt := by * Vector3(1, 0, 0)
	# pé esquerdo no estribo (virado para fora) até sair dele
	var in_stirrup := 1.0 - smoothstep(1.95, 2.3, t)
	var fl := Basis(Vector3.UP, lerpf(0.35, yaw - 0.14, smoothstep(1.5, 2.3, t))) * Basis(Vector3.RIGHT, 0.15 * in_stirrup)
	var fr := Basis(Vector3.UP, lerpf(-0.35, yaw + 0.18, smoothstep(0.6, 1.8, t))) * Basis(Vector3.RIGHT, 0.25 * (1.0 - smoothstep(1.6, 1.9, t)))
	_leg_to(r, p, g, "_l", la, fl, (fwd - rt * 0.4).normalized())
	# a perna direita sobe esticada por cima da garupa (joelho para trás e fora)
	var over := smoothstep(0.5, 1.0, t) * (1.0 - smoothstep(1.5, 1.9, t))
	_leg_to(r, p, g, "_r", ra, fr, (fwd * (1.0 - over * 1.4) + rt * 0.3 + Vector3.UP * over * 0.8).normalized())
	r.refresh(p, g)
	p.rot[r.b("spine")] = Rig.E(-lean * 0.35, 0, 0)
	p.rot[r.b("chest")] = Rig.E(-lean * 0.3, 0, 0)
	r.refresh(p, g)
	_stabilize_head(r, p, g, by * Rig.EB(0.12 + lean * 0.3, look, 0.0))
	var grip := 1.0 - smoothstep(2.4, 2.9, t)
	_arm_to(r, p, g, "_l", lh, _hand_basis((Vector3.DOWN * 0.8 + fwd * 0.3).normalized(), (fwd + rt * 0.2).normalized()).slerp(by * Basis(Vector3.UP, -0.2), 1.0 - grip), (-rt + Vector3.DOWN * 0.4 + fwd * 0.3).normalized())
	_arm_to(r, p, g, "_r", rh, _hand_basis((Vector3.DOWN * 0.9 + rt * 0.1).normalized(), fwd).slerp(by * Basis(Vector3.UP, 0.2), 1.0 - grip), (rt + Vector3.DOWN * 0.4 + fwd * 0.2).normalized())
	_fingers_side(r, p, "_l", lerpf(0.45, 1.2, grip), 0.5)
	_fingers_side(r, p, "_r", lerpf(0.45, 0.9, grip), 0.4)
	# os últimos instantes assentam na pose parada (a mesma do jogo)
	var settle := smoothstep(2.55, DISMOUNT_LEN, t)
	if settle > 0.0:
		var sp: Rig.Pose = _stand()[0]
		sp.root += DISMOUNT_END + Vector3(0, ride_ground(), 0)
		p = Rig.pose_lerp(p, sp, settle)
	return p


# ------------------------------------------------------------ atividades
## Atividades do dia a dia (moradores trabalhando, comendo, rezando...).
## Sentado: o assento fica em y = 0.48 no espaço do modelo, mesa em y = 0.8,
## balcão de loja em y = 1.0 e balcão de bar em y = 1.2.
enum Act {SIT, EAT, CARDS, DRINK, PRAY, BAR, WIPE, COOK, BARBER, HAMMER, SWEEP, LIE, TALK, LAUGH, PIANO, WRITE, RECLINE, SORT, DESK, STAND}
const ACT_COUNT := 20
## Ciclo (s) de cada atividade.
const ACT_LEN := [8.0, 6.0, 7.0, 7.0, 8.0, 7.0, 3.0, 2.4, 3.0, 1.2, 1.6, 8.0, 5.0, 2.0, 4.0, 4.0, 8.0, 5.0, 5.0, 8.0]


## Sentado numa cadeira: pernas dobradas, pés no chão. Devolve [pose, globais].
static func _seated(t: float, lean := 0.12, look := 0.0, pitch := 0.0, recline := 0.0) -> Array:
	var r := rig()
	var p := r.pose()
	var w := TAU * t
	var breath := 0.5 + 0.5 * sin(w * 2.0)
	p.root = Vector3(0, 0.6 + recline * 0.02, 0.1 + recline * 0.08)
	p.rot[0] = Rig.E(0.12 + recline, 0.0, 0.0)
	var g := r.fk(p)
	for side: Array in [["_l", -1.0], ["_r", 1.0]]:
		var s: String = side[0]
		var x: float = side[1]
		var ankle := Vector3(x * 0.15, 0.095, -0.36 + (0.03 if x > 0.0 else 0.0) - recline * 0.25)
		_leg_to(r, p, g, s, ankle, Basis(Vector3.UP, -x * 0.12), Vector3(x * 0.2, 0.4, -1))
	r.refresh(p, g)
	p.rot[r.b("spine")] = Rig.E(-0.1 - lean - breath * 0.01 - recline * 0.4, 0, 0)
	p.rot[r.b("chest")] = Rig.E(-0.04 - lean * 0.5 - breath * 0.015 - recline * 0.2, 0, 0)
	r.refresh(p, g)
	_stabilize_head(r, p, g, Rig.EB(pitch, look, 0.0))
	return [p, g]


## Mão segurando um objeto em pé (copo, garfo): polegar para cima.
static func _grip(fwd: Vector3, x: float) -> Basis:
	return _hand_basis((fwd + Vector3(-x * 0.4, 0, 0)).normalized(), Vector3(0, 1, 0.15).normalized())


## Mão apoiada espalmada (mesa, balcão, coxa).
static func _flat(x: float, fwd := Vector3(0, -0.15, -1)) -> Basis:
	return _hand_basis((fwd + Vector3(-x * 0.25, 0, 0)).normalized(), Vector3(-x * 0.6, 0.8, 0).normalized())


static func _rest_on_thighs(r: Rig, p: Rig.Pose, g: Array[Transform3D]) -> void:
	for side: Array in [["_l", -1.0], ["_r", 1.0]]:
		var s: String = side[0]
		var x: float = side[1]
		_arm_to(r, p, g, s, Vector3(x * 0.15, 0.66, -0.27), _flat(x, Vector3(0, -0.5, -1)), Vector3(x, -0.3, 0.6))
		_fingers_side(r, p, s, 0.35, 0.3)


static func _mouth(r: Rig, g: Array[Transform3D]) -> Vector3:
	return g[r.b("head")].origin + g[r.b("head")].basis * Vector3(0, -0.035, -0.13)


## Leva a mão de "a" até a boca e volta, com pico em [t0, t1] (0..1 do ciclo).
static func _to_mouth(t: float, t0: float, t1: float) -> float:
	return smoothstep(t0, t0 + 0.08, t) * (1.0 - smoothstep(t1, t1 + 0.08, t))


static func _act_pose(act: int, t: float) -> Rig.Pose:
	var r := rig()
	var w := TAU * t
	var breath := 0.5 + 0.5 * sin(w * 2.0)
	var glance := 0.25 * sin(w + 1.0) * smoothstep(0.3, 0.5, 0.5 + 0.5 * sin(w * 0.5))
	var st: Array
	var p: Rig.Pose
	var g: Array[Transform3D]
	match act:
		Act.SIT:
			st = _seated(t, 0.0, glance * 1.6, 0.02)
			p = st[0]
			g = st[1]
			_rest_on_thighs(r, p, g)
		Act.EAT, Act.DRINK:
			var k := _to_mouth(t, 0.3, 0.42) if act == Act.EAT else _to_mouth(t, 0.4, 0.58)
			var k2 := _to_mouth(t, 0.75, 0.84) if act == Act.EAT else 0.0
			k = maxf(k, k2)
			st = _seated(t, 0.22 - k * 0.08, glance * (1.0 - k), -0.25 + k * (0.15 if act == Act.EAT else 0.45))
			p = st[0]
			g = st[1]
			_arm_to(r, p, g, "_l", Vector3(-0.17, 0.83, -0.4), _flat(-1.0), Vector3(-1, -0.4, 0.4))
			_fingers_side(r, p, "_l", 0.3, 0.2)
			var rest := Vector3(0.14, 0.86, -0.42)
			var m := _mouth(r, g) + Vector3(0.03, -0.05, -0.06)
			var hp := rest.lerp(m, k)
			_arm_to(r, p, g, "_r", hp, _grip(Vector3(0, 0, -1).lerp(Vector3(-0.6, 0.3, -0.4), k), 1.0), Vector3(1, -0.5, 0.2))
			_fingers_side(r, p, "_r", 1.1, 0.6)
			if act == Act.EAT:
				# mastiga
				var chew := sin(w * 14.0) * 0.03 * smoothstep(0.42, 0.46, t) * (1.0 - smoothstep(0.62, 0.7, t))
				p.rot[r.b("head")] = p.rot[r.b("head")] * Rig.E(chew)
		Act.CARDS:
			var play := _to_mouth(t, 0.55, 0.66)
			st = _seated(t, 0.2, glance * 0.5 + 0.08 * sin(w * 2.0), -0.3)
			p = st[0]
			g = st[1]
			var c := g[r.b("chest")].origin
			_arm_to(r, p, g, "_l", c + Vector3(-0.06, -0.2, -0.3), _hand_basis(Vector3(0.3, 0.9, -0.4).normalized(), Vector3(0.6, 0.2, 0.7).normalized()), Vector3(-1, -0.6, 0.2))
			_fingers_side(r, p, "_l", 0.9, 0.2)
			var hold := c + Vector3(0.05, -0.22, -0.3)
			var table := Vector3(0.12, 0.84, -0.55)
			_arm_to(r, p, g, "_r", hold.lerp(table, play), _flat(1.0, Vector3(-0.4, 0.2, -1).lerp(Vector3(0, -0.4, -1), play)), Vector3(1, -0.6, 0.2))
			_fingers_side(r, p, "_r", 0.5, 0.4)
		Act.PRAY:
			st = _seated(t, 0.25, 0.0, -0.55 - breath * 0.04)
			p = st[0]
			g = st[1]
			var c2 := g[r.b("chest")].origin
			for side: Array in [["_l", -1.0], ["_r", 1.0]]:
				var s: String = side[0]
				var x: float = side[1]
				_arm_to(r, p, g, s, c2 + Vector3(x * 0.03, -0.12 + breath * 0.01, -0.3), _hand_basis(Vector3(0, 0.85, -0.5).normalized(), Vector3(0, 0.3, 1).normalized()), Vector3(x, -0.8, 0.1))
				_fingers_side(r, p, s, 0.25, 0.3)
		Act.BAR:
			var k3 := _to_mouth(t, 0.45, 0.6)
			st = _stand(0.0, breath, glance * 0.8, 0.08)
			p = st[0]
			g = st[1]
			p.rot[r.b("spine")] = Rig.E(-0.12, 0.1, 0)
			r.refresh(p, g)
			_stabilize_head(r, p, g, Rig.EB(-0.05 + k3 * 0.35, glance, 0))
			_arm_to(r, p, g, "_l", Vector3(-0.2, 1.22, -0.42), _flat(-1.0), Vector3(-1, -0.6, 0.6))
			_fingers_side(r, p, "_l", 0.3, 0.2)
			var bm := _mouth(r, g) + Vector3(0.03, -0.05, -0.06)
			_arm_to(r, p, g, "_r", Vector3(0.12, 1.24, -0.45).lerp(bm, k3), _grip(Vector3(0, 0, -1).lerp(Vector3(-0.6, 0.4, -0.3), k3), 1.0), Vector3(1, -0.6, 0.3))
			_fingers_side(r, p, "_r", 1.1, 0.6)
		Act.WIPE, Act.WRITE:
			var bar := act == Act.WIPE
			var top := 1.22 if bar else 1.03
			st = _stand(0.0, breath, 0.0, 0.0)
			p = st[0]
			g = st[1]
			p.rot[r.b("spine")] = Rig.E(-0.2 if bar else -0.14, 0, 0)
			p.rot[r.b("chest")] = Rig.E(-0.1, 0, 0)
			r.refresh(p, g)
			_stabilize_head(r, p, g, Rig.EB(-0.55 + glance * 0.3 * float(t > 0.6), glance * 0.6, 0))
			var cx := cos(w * (1.0 if bar else 2.0))
			var cz := sin(w * (1.0 if bar else 2.0))
			_arm_to(r, p, g, "_l", Vector3(-0.2, top + 0.01, -0.42), _flat(-1.0), Vector3(-1, -0.6, 0.5))
			_fingers_side(r, p, "_l", 0.3, 0.2)
			var hp2 := Vector3(0.1 + cx * (0.16 if bar else 0.03), top + (0.0 if bar else 0.02 + 0.01 * absf(sin(w * 6.0))), -0.47 + cz * (0.1 if bar else 0.02))
			_arm_to(r, p, g, "_r", hp2, _flat(1.0) if bar else _grip(Vector3(-0.2, -0.5, -0.8).normalized(), 1.0), Vector3(1, -0.5, 0.5))
			_fingers_side(r, p, "_r", 0.3 if bar else 1.0, 0.3)
		Act.COOK:
			st = _stand(0.0, breath, 0.0, 0.05)
			p = st[0]
			g = st[1]
			p.rot[r.b("spine")] = Rig.E(-0.12, 0, 0)
			r.refresh(p, g)
			_stabilize_head(r, p, g, Rig.EB(-0.6, 0.05, 0))
			_arm_to(r, p, g, "_l", Vector3(-0.22, 1.02, -0.42), _grip(Vector3(0.2, 0, -1).normalized(), -1.0), Vector3(-1, -0.5, 0.5))
			_fingers_side(r, p, "_l", 1.1, 0.6)
			_arm_to(r, p, g, "_r", Vector3(0.06 + cos(w) * 0.08, 1.08, -0.47 + sin(w) * 0.08), _grip(Vector3(-0.3, -0.7, -0.6).normalized(), 1.0), Vector3(1, -0.4, 0.5))
			_fingers_side(r, p, "_r", 1.1, 0.6)
		Act.BARBER:
			var snip := absf(sin(w * 3.0))
			st = _stand(0.0, breath, 0.0, 0.05)
			p = st[0]
			g = st[1]
			p.rot[r.b("spine")] = Rig.E(-0.1, 0.05 * sin(w), 0)
			r.refresh(p, g)
			_stabilize_head(r, p, g, Rig.EB(-0.4, 0.1 * sin(w), 0))
			var c3 := Vector3(0.0, 1.3, -0.36)
			_arm_to(r, p, g, "_l", c3 + Vector3(-0.1, 0.06, 0.02 * sin(w)), _hand_basis(Vector3(0.3, 0.2, -1).normalized(), Vector3(0, 1, 0)), Vector3(-1, -0.5, 0.3))
			_fingers_side(r, p, "_l", 0.6, 0.3)
			_arm_to(r, p, g, "_r", c3 + Vector3(0.1 + 0.05 * sin(w), 0.08 + 0.04 * cos(w * 2.0), 0.02), _grip(Vector3(-0.6, 0.3, -0.6).normalized(), 1.0), Vector3(1, -0.4, 0.3))
			_fingers_side(r, p, "_r", lerpf(0.6, 1.1, snip), lerpf(0.2, 0.7, snip))
		Act.HAMMER:
			# ergue e bate (bate em t = 0.55)
			var up := smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(0.42, 0.55, t))
			st = _stand(0.0, breath, 0.0, 0.1)
			p = st[0]
			g = st[1]
			p.rot[r.b("spine")] = Rig.E(-0.18 + up * 0.08, -0.08, 0)
			r.refresh(p, g)
			_stabilize_head(r, p, g, Rig.EB(-0.6, 0.0, 0))
			_arm_to(r, p, g, "_l", Vector3(-0.14, 0.98, -0.5), _grip(Vector3(0.4, -0.1, -1).normalized(), -1.0), Vector3(-1, -0.5, 0.5))
			_fingers_side(r, p, "_l", 1.1, 0.6)
			var hit := Vector3(0.12, 1.08, -0.45)
			var top2 := Vector3(0.24, 1.62, -0.18)
			_arm_to(r, p, g, "_r", hit.lerp(top2, up), _grip(Vector3(0, 1, 0.2).lerp(Vector3(0, -0.2, -1), 1.0 - up).normalized(), 1.0), Vector3(1, -0.3, 0.6))
			_fingers_side(r, p, "_r", 1.2, 0.7)
		Act.SWEEP:
			var sw := sin(w)
			st = _stand(sw * 0.01, breath, sw * 0.15, 0.12)
			p = st[0]
			g = st[1]
			p.rot[r.b("spine")] = Rig.E(-0.18, sw * 0.12, 0)
			r.refresh(p, g)
			_stabilize_head(r, p, g, Rig.EB(-0.45, sw * 0.15, 0))
			var base := Vector3(sw * 0.18, 0.0, -0.1)
			_arm_to(r, p, g, "_l", base + Vector3(-0.02, 1.15, -0.2), _grip(Vector3(0.6, 0, -0.6).normalized(), -1.0), Vector3(-1, -0.5, 0.5))
			_arm_to(r, p, g, "_r", base + Vector3(0.06, 0.88, -0.3), _grip(Vector3(-0.6, 0, -0.6).normalized(), 1.0), Vector3(1, -0.5, 0.5))
			_fingers_side(r, p, "_l", 1.2, 0.7)
			_fingers_side(r, p, "_r", 1.2, 0.7)
		Act.LIE:
			# deitado de costas (cabeça para +Z), y = 0 é o colchão
			p = r.pose()
			p.root = Vector3(0, 0.12, 0.0)
			p.rot[0] = Rig.E(PI * 0.5 - 0.06, 0.0, 0.0)
			p.rot[r.b("spine")] = Rig.E(0.02 * breath, 0, 0)
			p.rot[r.b("chest")] = Rig.E(0.03 * breath, 0, 0)
			p.rot[r.b("neck")] = Rig.E(-0.25, 0, 0)
			p.rot[r.b("head")] = Rig.E(-0.1, 0.35, 0)
			for side: Array in [["_l", -1.0], ["_r", 1.0]]:
				var s: String = side[0]
				var x: float = side[1]
				p.rot[r.b("upperarm" + s)] = Rig.E(0.05, 0, x * 0.16)
				p.rot[r.b("forearm" + s)] = Rig.E(0.08, 0, 0)
				p.rot[r.b("thigh" + s)] = Rig.E(0.08, 0, x * 0.05)
				p.rot[r.b("shin" + s)] = Rig.E(-0.12, 0, 0)
				p.rot[r.b("foot" + s)] = Rig.E(0.4, 0, x * 0.2)
			_set_fingers(r, p, 0.5, 0.3)
		Act.TALK, Act.LAUGH, Act.STAND:
			var laugh := act == Act.LAUGH
			var shake := sin(w * 6.0) if laugh else 0.0
			st = _stand(0.0, breath, glance * (0.0 if act == Act.TALK else 1.0), 0.04)
			p = st[0]
			g = st[1]
			if laugh:
				p.rot[r.b("spine")] = Rig.E(0.1 + shake * 0.02, 0, 0)
				p.rot[r.b("chest")] = Rig.E(0.12 + shake * 0.04, 0, 0)
				r.refresh(p, g)
				_stabilize_head(r, p, g, Rig.EB(0.3 + shake * 0.06, 0.1, 0))
				_arm_to(r, p, g, "_l", Vector3(-0.05, 1.02, -0.17), _flat(-1.0, Vector3(1, -0.2, 0)), Vector3(-1, -0.3, 0.5))
				var slap := maxf(0.0, sin(w * 1.0))
				_arm_to(r, p, g, "_r", Vector3(0.2, 0.95 + slap * 0.12, -0.12 - slap * 0.12), _flat(1.0), Vector3(1, -0.3, 0.5))
			elif act == Act.TALK:
				var ga := maxf(0.0, sin(w * 1.0))
				var gb := maxf(0.0, sin(w * 1.0 + 2.6))
				_stabilize_head(r, p, g, Rig.EB(0.03 + 0.05 * sin(w * 4.0), 0.12 * sin(w * 0.5), 0.04 * sin(w * 2.0)))
				_arm_to(r, p, g, "_r", Vector3(0.18, 0.92, -0.12).lerp(Vector3(0.22, 1.12, -0.38), ga), _hand_basis(Vector3(0.1, -0.3, -1).lerp(Vector3(0.3, 0.1, -1), ga).normalized(), Vector3(-0.6, 0.3, 0).normalized()), Vector3(1, -0.4, 0.6))
				_arm_to(r, p, g, "_l", Vector3(-0.18, 0.92, -0.1).lerp(Vector3(-0.2, 1.05, -0.33), gb), _hand_basis(Vector3(-0.1, -0.3, -1).lerp(Vector3(-0.3, 0.1, -1), gb).normalized(), Vector3(0.6, 0.3, 0).normalized()), Vector3(-1, -0.4, 0.6))
				_fingers_side(r, p, "_r", lerpf(0.5, 0.2, ga), 0.3)
				_fingers_side(r, p, "_l", lerpf(0.5, 0.2, gb), 0.3)
			# STAND: só a pose parada com olhares
		Act.PIANO:
			var bob := 0.03 * sin(w * 4.0)
			st = _seated(t, 0.26, 0.15 * sin(w * 0.5), -0.3 + bob)
			p = st[0]
			g = st[1]
			for side: Array in [["_l", -1.0], ["_r", 1.0]]:
				var s: String = side[0]
				var x: float = side[1]
				var run := sin(w * 2.0 + x) * 0.12
				var hop := 0.02 * maxf(0.0, sin(w * (8.0 if x > 0.0 else 4.0) + x))
				_arm_to(r, p, g, s, Vector3(x * 0.2 + run, 0.84 + hop, -0.34), _flat(x, Vector3(0, -0.6, -1)), Vector3(x, -0.6, 0.4))
				_fingers_side(r, p, s, 0.6 + 0.3 * sin(w * 12.0 + x * 2.0), 0.3)
		Act.RECLINE:
			st = _seated(t, 0.0, 0.05 * sin(w), 0.25, 0.35)
			p = st[0]
			g = st[1]
			for side: Array in [["_l", -1.0], ["_r", 1.0]]:
				var s: String = side[0]
				var x: float = side[1]
				_arm_to(r, p, g, s, Vector3(x * 0.28, 0.72, -0.12), _flat(x), Vector3(x, -0.3, 0.6))
				_fingers_side(r, p, s, 0.4, 0.3)
		Act.SORT:
			# pega cartas da mão e põe nos escaninhos em alturas diferentes
			var cyc := fmod(t * 3.0, 1.0)
			var slot_i := floori(t * 3.0)
			var reach := sin(PI * smoothstep(0.15, 0.85, cyc))
			var heights := [1.25, 1.6, 1.45]
			var sx := [0.05, 0.25, -0.12]
			st = _stand(0.0, breath, 0.0, 0.0)
			p = st[0]
			g = st[1]
			var tgt := Vector3(sx[slot_i % 3], heights[slot_i % 3], -0.45)
			_stabilize_head(r, p, g, Rig.EB(lerpf(-0.35, (tgt.y - 1.5) * 0.8, reach), lerpf(0.0, -tgt.x * 1.2, reach), 0))
			_arm_to(r, p, g, "_l", Vector3(-0.12, 1.12, -0.3), _grip(Vector3(0.5, 0.2, -0.8).normalized(), -1.0), Vector3(-1, -0.6, 0.3))
			_fingers_side(r, p, "_l", 0.9, 0.5)
			_arm_to(r, p, g, "_r", Vector3(0.0, 1.14, -0.32).lerp(tgt, reach), _hand_basis(Vector3(0, 0.2, -1).normalized(), Vector3(-0.5, 0.8, 0).normalized()), Vector3(1, -0.5, 0.4))
			_fingers_side(r, p, "_r", 0.4, 0.3)
		Act.DESK:
			st = _seated(t, 0.28, glance * 0.4, -0.5)
			p = st[0]
			g = st[1]
			_arm_to(r, p, g, "_l", Vector3(-0.17, 0.82, -0.4), _flat(-1.0), Vector3(-1, -0.4, 0.4))
			_fingers_side(r, p, "_l", 0.3, 0.2)
			var wx := 0.03 * sin(w * 6.0) + 0.06 * fmod(t * 2.0, 1.0)
			_arm_to(r, p, g, "_r", Vector3(0.08 + wx, 0.83 + 0.008 * absf(sin(w * 18.0)), -0.42), _grip(Vector3(-0.2, -0.5, -0.8).normalized(), 1.0), Vector3(1, -0.5, 0.4))
			_fingers_side(r, p, "_r", 1.0, 0.5)
	return p


static func is_seated(act: int) -> bool:
	return act in [Act.SIT, Act.EAT, Act.CARDS, Act.DRINK, Act.PRAY, Act.PIANO, Act.RECLINE, Act.DESK]


## Objeto na mão direita (e na esquerda) de cada atividade.
static func act_props(act: int) -> Array:
	match act:
		Act.EAT:
			return ["fork", ""]
		Act.DRINK, Act.BAR:
			return ["glass", ""]
		Act.CARDS:
			return ["", "cards"]
		Act.WIPE:
			return ["rag", ""]
		Act.COOK:
			return ["spoon", ""]
		Act.BARBER:
			return ["scissors", "comb"]
		Act.HAMMER:
			return ["hammer", ""]
		Act.SWEEP:
			return ["", "broom"]
		Act.WRITE, Act.DESK:
			return ["pen", ""]
		Act.SORT:
			return ["", "letters"]
	return ["", ""]


# ------------------------------------------------------------ biblioteca
static func library() -> AnimationLibrary:
	if _lib != null:
		return _lib
	var r := rig()
	var lib := AnimationLibrary.new()
	for gname: String in GAITS:
		var gp: Dictionary = GAITS[gname]
		lib.add_animation(gname, r.bake_cycle(func(t: float) -> Rig.Pose: return _loco_pose(gp, t), 1.0, 32))
	for st in 4:
		lib.add_animation("idle_%d" % st, r.bake_cycle(func(t: float) -> Rig.Pose: return _idle_pose(st, t), 8.0, 32))
	# o do jogador é mais longo (16 s) e cheio de pequenas mudanças
	lib.add_animation("idle_4", r.bake_cycle(_idle_alive, IDLE_ALIVE_LEN, 96))
	lib.add_animation("aim_pistol", r.static_anim(_aim_pistol_pose()))
	lib.add_animation("aim_rifle", r.static_anim(_aim_rifle_pose()))
	lib.add_animation("hold_pistol", r.static_anim(_hold_pistol_pose()))
	lib.add_animation("carry_rifle", r.static_anim(_carry_rifle_pose()))
	lib.add_animation("reload", r.bake_cycle(_reload_pose, 0.75, 16))
	lib.add_animation("ride_walk", r.bake_cycle(func(t: float) -> Rig.Pose: return _ride_pose(0.0, t), 1.0, 12))
	lib.add_animation("ride_gallop", r.bake_cycle(func(t: float) -> Rig.Pose: return _ride_pose(1.0, t), 1.0, 12))
	lib.add_animation("dismount", r.bake_cycle(_dismount_pose, DISMOUNT_LEN, 90, false))
	lib.add_animation("sit_drive", r.bake_cycle(_sit_pose, 6.0, 48))
	lib.add_animation("air", r.static_anim(_air_pose()))
	lib.add_animation("cower", r.bake_cycle(_cower_pose, 1.0, 12))
	for a in ACT_COUNT:
		lib.add_animation("act_%d" % a, r.bake_cycle(func(t: float) -> Rig.Pose: return _act_pose(a, t), ACT_LEN[a], 24 if a != Act.HAMMER else 16))
	lib.add_animation("death_back", r.bake_keys(_death_keys(true)))
	lib.add_animation("death_front", r.bake_keys(_death_keys(false)))
	GestureRig.add_to(lib)
	_lib = lib
	return lib


const GAIT_ORDER := ["stroll", "walk", "brisk", "jog", "run", "sprint"]


static func gait_speeds() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for n: String in GAIT_ORDER:
		out.append(float(GAITS[n]["v"]))
	return out


## Ciclos por segundo para uma velocidade (m/s).
static func cadence(speed: float) -> float:
	var vs := gait_speeds()
	if speed <= vs[0]:
		var f0 := 1.0 / float(GAITS[GAIT_ORDER[0]]["T"])
		return f0 * lerpf(0.6, 1.0, clampf(speed / vs[0], 0.0, 1.0))
	for i in vs.size() - 1:
		if speed <= vs[i + 1]:
			var t := (speed - vs[i]) / (vs[i + 1] - vs[i])
			var a: Dictionary = GAITS[GAIT_ORDER[i]]
			var b2: Dictionary = GAITS[GAIT_ORDER[i + 1]]
			# interpola o comprimento da passada, não a frequência
			var la: float = float(a["v"]) * float(a["T"])
			var lb: float = float(b2["v"]) * float(b2["T"])
			return speed / lerpf(la, lb, t)
	var ls: float = float(GAITS["sprint"]["v"]) * float(GAITS["sprint"]["T"])
	return speed / ls
