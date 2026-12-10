class_name GestureRig
extends RefCounted
## Gestos das pessoas, gerados por cinemática inversa sobre o esqueleto do
## HumanRig (o mesmo método das outras animações).
##
## Gestos em laço (Gest): os de tronco misturam só a parte de cima, então dá
## para andar acenando ou fumando; os de corpo inteiro (dançar, cambalear
## bêbado, tremer de medo) só valem parado.
## Animações de uma vez (Shot): sentar e levantar, deitar e acordar
## espreguiçando, sacar e guardar a arma, tirar o chapéu, montar, coçar a
## cabeça, olhar para trás, sobressalto, tossir, bocejar, espreguiçar em pé,
## tropeçar e cair (com volta), e acenar com a cabeça.

enum Gest {WAVE, POINT, ANGRY, SUSPICIOUS, LOOK_AROUND, CLAP, HANDS_UP, SMOKE, COFFEE, SAD, SHRUG, DANCE, DRUNK, FRIGHT, CUFFED}
const GEST_LEN := [1.1, 2.0, 1.0, 4.0, 4.0, 0.5, 1.6, 7.0, 6.0, 4.0, 1.6, 2.0, 4.0, 0.4, 3.0]
const FULL_GESTS := [Gest.DANCE, Gest.DRUNK, Gest.FRIGHT]
## Objeto na mão direita e na esquerda durante o gesto.
const GEST_PROPS := {Gest.SMOKE: ["cigarette", ""], Gest.COFFEE: ["cup", ""], Gest.DRUNK: ["bottle", ""]}

enum Shot {SIT_DOWN, STAND_UP, LIE_DOWN, WAKE_UP, DRAW, HOLSTER, TIP_HAT, MOUNT, SCRATCH, LOOK_BEHIND, STARTLE, COUGH, YAWN, STRETCH, STUMBLE, NOD,
	CHECK_GUN, SWAT_FLY, HITCH_BELT, WIPE_BROW, DUST_COAT}
const SHOT_LEN := [1.2, 1.3, 2.4, 3.6, 0.55, 0.8, 1.4, 3.0, 1.8, 1.8, 0.9, 1.6, 2.8, 2.4, 2.2, 0.9,
	5.2, 2.6, 1.9, 2.6, 2.4]
const UPPER_SHOTS := [Shot.DRAW, Shot.HOLSTER, Shot.TIP_HAT, Shot.SCRATCH, Shot.LOOK_BEHIND, Shot.COUGH, Shot.YAWN, Shot.NOD,
	Shot.CHECK_GUN, Shot.SWAT_FLY, Shot.HITCH_BELT, Shot.WIPE_BROW, Shot.DUST_COAT]
## Revólver na mão durante CHECK_GUN (segundos do começo ao fim).
const CHECK_GUN_SHOW := Vector2(0.62, 4.5)

## Boca e testa em relação ao osso da cabeça (espaço do osso).
const MOUTH := Vector3(0.0, 0.027, -0.118)


static func is_full(e: int) -> bool:
	return FULL_GESTS.has(e)


static func is_upper_shot(s: int) -> bool:
	return UPPER_SHOTS.has(s)


static func add_to(lib: AnimationLibrary) -> void:
	var r := HumanRig.rig()
	for e in Gest.size():
		var ee := e
		var L: float = GEST_LEN[e]
		var n := 24 if L > 1.0 else 12
		if L >= 4.0 or e == Gest.DANCE:
			n = 48
		lib.add_animation("gest_%d" % e, r.bake_cycle(func(t: float) -> Rig.Pose: return gest_pose(ee, t), L, n))
	for s in Shot.size():
		lib.add_animation("shot_%d" % s, _shot_anim(s))


# ------------------------------------------------------------ utilidades
static func _head_pt(r: Rig, g: Array[Transform3D], off: Vector3) -> Vector3:
	var hg := g[r.b("head")]
	return hg.origin + hg.basis * off


## Mão (pulso) levada perto da boca, com o objeto da mão chegando aos lábios.
static func _hand_to_mouth(r: Rig, p: Rig.Pose, g: Array[Transform3D], s: String, k: float, rest: Vector3, fist := false) -> void:
	var x := -1.0 if s == "_l" else 1.0
	var mouth := _head_pt(r, g, MOUTH)
	var tgt := mouth + Vector3(0.055 * x, -0.07, -0.06) if not fist else mouth + Vector3(0.035 * x, -0.06, -0.05)
	var at_mouth := HumanRig._hand_basis(Vector3(-0.75 * x, 0.6, -0.2).normalized(), Vector3(-0.2 * x, 0.3, -0.9).normalized())
	var low := HumanRig._grip(Vector3(-0.25 * x, 0.15, -1).normalized(), x)
	HumanRig._arm_to(r, p, g, s, rest.lerp(tgt, k), low.slerp(at_mouth, k), Vector3(x, -0.8, 0.25).normalized())


# ------------------------------------------------------------ gestos em laço
static func gest_pose(e: int, t: float) -> Rig.Pose:
	var r := HumanRig.rig()
	var w := TAU * t
	var L: float = GEST_LEN[e]
	var breath := 0.5 + 0.5 * sin(w * (1.0 if L < 3.0 else 2.0))
	match e:
		Gest.WAVE:
			var st := HumanRig._stand(0.0, breath, -0.12, 0.0)
			var p: Rig.Pose = st[0]
			var g: Array[Transform3D] = st[1]
			var a := 0.4 * sin(w * 2.0)
			p.rot[r.b("chest")] = Rig.E(0.02, -0.06, -0.04)
			r.refresh(p, g)
			HumanRig._stabilize_head(r, p, g, Rig.EB(0.05, -0.12, -0.06 + 0.03 * sin(w * 2.0)))
			var fingers := Vector3(sin(a) * -1.0, cos(a), -0.1).normalized()
			var thumb := Vector3(-cos(a), sin(a), 0.0).normalized()
			HumanRig._arm_to(r, p, g, "_r", Vector3(0.31 + 0.04 * sin(w * 2.0), 1.66, -0.1), HumanRig._hand_basis(fingers, thumb), Vector3(1, -0.7, 0.25).normalized())
			HumanRig._fingers_side(r, p, "_r", 0.08, 0.05)
			return p
		Gest.POINT:
			var dir := Vector3(0.38, 0.08, -0.92).normalized()
			var st := HumanRig._stand(0.0, breath, 0.0, 0.05)
			var p: Rig.Pose = st[0]
			var g: Array[Transform3D] = st[1]
			p.rot[r.b("chest")] = Rig.E(0.0, -0.18, 0.0)
			r.refresh(p, g)
			var jab := 0.025 * maxf(0.0, sin(w * 2.0)) * (1.0 - smoothstep(0.5, 0.7, t))
			var sh := g[r.b("upperarm_r")].origin
			HumanRig._arm_to(r, p, g, "_r", sh + dir * (0.53 + jab), HumanRig._hand_basis(dir, Vector3(0, 1, 0)), Vector3(1, -1, 0.4).normalized())
			HumanRig._point_side(r, p, "_r", 1.0)
			HumanRig._stabilize_head(r, p, g, Rig.EB(0.04, -0.38, 0.0), 0.4)
			return p
		Gest.ANGRY:
			var sk := sin(w * 3.0)
			var st := HumanRig._stand(0.0, breath, 0.0, 0.08)
			var p: Rig.Pose = st[0]
			var g: Array[Transform3D] = st[1]
			p.rot[r.b("spine")] = Rig.E(-0.08, 0.05, 0)
			p.rot[r.b("chest")] = Rig.E(-0.1, 0.08, 0)
			r.refresh(p, g)
			HumanRig._stabilize_head(r, p, g, Rig.EB(-0.12, 0.05, 0.05 * sk), 0.6)
			HumanRig._arm_to(r, p, g, "_r", Vector3(0.2, 1.42 + 0.05 * sk, -0.3 - 0.03 * sk), HumanRig._hand_basis(Vector3(0, 0.6, -0.8).normalized(), Vector3(-1, 0, 0)), Vector3(1, -0.8, 0.3).normalized())
			HumanRig._fingers_side(r, p, "_r", 1.65, 0.9)
			p.rot[r.b("upperarm_l")] = Rig.E(0.15, 0, -0.22)
			p.rot[r.b("forearm_l")] = Rig.E(0.55, 0, 0)
			HumanRig._fingers_side(r, p, "_l", 1.6, 0.9)
			return p
		Gest.SUSPICIOUS:
			# mão no queixo, olhos estreitos, cabeça inclinada
			var st := HumanRig._stand(0.0, breath, 0.0, 0.0)
			var p: Rig.Pose = st[0]
			var g: Array[Transform3D] = st[1]
			p.rot[r.b("spine")] = Rig.E(0.05, 0, 0)
			p.rot[r.b("chest")] = Rig.E(0.04, 0.1 * sin(w), 0)
			r.refresh(p, g)
			HumanRig._stabilize_head(r, p, g, Rig.EB(-0.1, 0.35 * sin(w), 0.14), 0.4)
			r.refresh(p, g)
			var chin := _head_pt(r, g, Vector3(0.0, -0.035, -0.1))
			HumanRig._arm_to(r, p, g, "_r", chin + Vector3(0.015, -0.075, -0.01), HumanRig._hand_basis(Vector3(-0.15, 0.85, -0.5).normalized(), Vector3(-0.8, 0, -0.4).normalized()), Vector3(1, -1, 0.4).normalized())
			HumanRig._fingers_side(r, p, "_r", 1.1, 0.4)
			p.rot[r.b("index_r")] = Rig.E(0, 0, -0.5)
			p.rot[r.b("indextip_r")] = Rig.E(0, 0, -0.6)
			HumanRig._arm_to(r, p, g, "_l", Vector3(0.1, 1.16, -0.16), HumanRig._hand_basis(Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(-1, -0.6, 0.3))
			HumanRig._fingers_side(r, p, "_l", 0.6, 0.3)
			return p
		Gest.LOOK_AROUND:
			var scan := 0.85 * sin(w)
			var st := HumanRig._stand(0.0, breath, 0.0, 0.03)
			var p: Rig.Pose = st[0]
			var g: Array[Transform3D] = st[1]
			p.rot[r.b("chest")] = Rig.E(0.02, scan * 0.3, 0)
			r.refresh(p, g)
			HumanRig._stabilize_head(r, p, g, Rig.EB(0.06, scan, 0.0), 0.35)
			r.refresh(p, g)
			# mão em pala na testa, acompanhando a cabeça
			var hb := g[r.b("head")].basis
			var brow := _head_pt(r, g, Vector3(0.03, 0.12, -0.12))
			HumanRig._arm_to(r, p, g, "_r", brow + hb * Vector3(0.075, -0.01, 0.03), hb * HumanRig._hand_basis(Vector3(-1, 0.05, -0.15).normalized(), Vector3(0, 0.2, -1).normalized()), Vector3(1, -0.2, 0.2).normalized())
			HumanRig._fingers_side(r, p, "_r", 0.15, 0.0)
			return p
		Gest.CLAP:
			var st := HumanRig._stand(0.0, breath, 0.0, 0.0)
			var p: Rig.Pose = st[0]
			var g: Array[Transform3D] = st[1]
			var d := 0.012 + 0.11 * (0.5 + 0.5 * cos(w))
			var f := Vector3(0, 0.45, -0.9).normalized()
			var th := Vector3(0, 0.9, 0.45).normalized()
			for x: float in [-1.0, 1.0]:
				var s := "_l" if x < 0.0 else "_r"
				HumanRig._arm_to(r, p, g, s, Vector3(d * x, 1.22, -0.27), HumanRig._hand_basis(f, th), Vector3(x, -0.6, 0.3).normalized())
				HumanRig._fingers_side(r, p, s, 0.1, 0.0)
			HumanRig._stabilize_head(r, p, g, Rig.EB(0.06, 0.0, 0.05 * sin(w)))
			return p
		Gest.HANDS_UP:
			# rendido: mãos para cima, palmas para a frente, tremendo um pouco
			var tr := 0.006 * sin(w * 5.0)
			var st := HumanRig._stand(0.0, breath, 0.0, 0.0)
			var p: Rig.Pose = st[0]
			var g: Array[Transform3D] = st[1]
			p.rot[r.b("spine")] = Rig.E(0.04, 0, 0)
			p.rot[r.b("chest")] = Rig.E(0.02, 0, 0)
			r.refresh(p, g)
			HumanRig._stabilize_head(r, p, g, Rig.EB(0.02, 0.0, 0.0))
			for x: float in [-1.0, 1.0]:
				var s := "_l" if x < 0.0 else "_r"
				HumanRig._arm_to(r, p, g, s, Vector3(0.3 * x, 1.66 + tr, -0.12), HumanRig._hand_basis(Vector3(0.1 * x, 1, 0.05).normalized(), Vector3(-x, 0, -0.25).normalized()), Vector3(x, -0.6, 0.3).normalized())
				HumanRig._fingers_side(r, p, s, 0.12, 0.0)
			return p
		Gest.SMOKE:
			# leva o cigarro à boca, traga, baixa e solta a fumaça
			var up := smoothstep(0.06, 0.16, t) * (1.0 - smoothstep(0.3, 0.42, t))
			var st := HumanRig._stand(0.0, breath, 0.0, 0.0)
			var p: Rig.Pose = st[0]
			var g: Array[Transform3D] = st[1]
			r.refresh(p, g)
			var exhale := smoothstep(0.42, 0.5, t) * (1.0 - smoothstep(0.6, 0.75, t))
			HumanRig._stabilize_head(r, p, g, Rig.EB(0.05 * up + 0.12 * exhale, 0.1 * exhale, 0.0), 0.4)
			r.refresh(p, g)
			_hand_to_mouth(r, p, g, "_r", up, Vector3(0.22, 1.14, -0.2))
			HumanRig._fingers_side(r, p, "_r", 0.5, 0.4)
			# a outra mão no cinto
			HumanRig._arm_to(r, p, g, "_l", Vector3(-0.17, 1.0, -0.1), HumanRig._hand_basis(Vector3(0.4, -0.9, -0.2).normalized(), Vector3(0.2, 0, -1).normalized()), Vector3(-1, -0.3, 0.5).normalized())
			HumanRig._fingers_side(r, p, "_l", 0.6, 0.2)
			return p
		Gest.COFFEE:
			var up := smoothstep(0.1, 0.22, t) * (1.0 - smoothstep(0.36, 0.48, t))
			var st := HumanRig._stand(0.0, breath, 0.0, 0.0)
			var p: Rig.Pose = st[0]
			var g: Array[Transform3D] = st[1]
			HumanRig._stabilize_head(r, p, g, Rig.EB(0.12 * up, 0.0, 0.0), 0.4)
			r.refresh(p, g)
			var mouth := _head_pt(r, g, MOUTH)
			var rest := Vector3(0.16, 1.14, -0.24)
			HumanRig._arm_to(r, p, g, "_r", rest.lerp(mouth + Vector3(0.03, -0.1, -0.06), up), HumanRig._grip(Vector3(-0.6, 0.1, -1).normalized(), 1.0).slerp(HumanRig._grip(Vector3(-0.9, 0.3, -0.3).normalized(), 1.0), up), Vector3(1, -0.8, 0.3).normalized())
			HumanRig._fingers_side(r, p, "_r", 1.1, 0.5)
			HumanRig._arm_to(r, p, g, "_l", Vector3(0.0, 1.1, -0.24), HumanRig._flat(-1.0, Vector3(0.8, 0.0, -0.6).normalized()), Vector3(-1, -0.6, 0.4).normalized())
			HumanRig._fingers_side(r, p, "_l", 0.25, 0.2)
			return p
		Gest.CUFFED:
			# preso: mãos juntas nas costas, cabeça baixa, ombros para trás
			var st := HumanRig._stand(0.0, breath, 0.0, 0.0)
			var p: Rig.Pose = st[0]
			var g: Array[Transform3D] = st[1]
			p.rot[r.b("chest")] = Rig.E(-0.04, 0, 0)
			p.rot[r.b("clav_l")] = Rig.E(0, 0.12, 0)
			p.rot[r.b("clav_r")] = Rig.E(0, -0.12, 0)
			r.refresh(p, g)
			HumanRig._stabilize_head(r, p, g, Rig.EB(-0.3, 0.12 * sin(w), 0.0), 0.6)
			r.refresh(p, g)
			for x: float in [-1.0, 1.0]:
				var sd := "_l" if x < 0.0 else "_r"
				HumanRig._arm_to(r, p, g, sd, Vector3(0.035 * x, 0.96, 0.17), HumanRig._hand_basis(Vector3(-0.7 * x, -0.55, 0.15).normalized(), Vector3(0, 0.1, 1).normalized()), Vector3(x * 0.8, -0.2, 0.7).normalized())
				HumanRig._fingers_side(r, p, sd, 0.7, 0.4)
			return p
		Gest.SAD:
			# ombros caídos, cabeça baixa, de vez em quando a mão na testa
			var hand := smoothstep(0.35, 0.5, t) * (1.0 - smoothstep(0.8, 0.95, t))
			var st := HumanRig._stand(0.0, breath, 0.0, 0.0)
			var p: Rig.Pose = st[0]
			var g: Array[Transform3D] = st[1]
			p.rot[r.b("spine")] = Rig.E(0.12, 0, 0)
			p.rot[r.b("chest")] = Rig.E(0.14, 0, 0)
			r.refresh(p, g)
			HumanRig._stabilize_head(r, p, g, Rig.EB(-0.42 - 0.08 * hand, 0.05 * sin(w), 0.0), 0.5)
			r.refresh(p, g)
			var brow := _head_pt(r, g, Vector3(0.0, 0.1, -0.12))
			var rest := Vector3(0.22, 0.88, -0.02)
			HumanRig._arm_to(r, p, g, "_r", rest.lerp(brow + Vector3(0.03, -0.09, -0.03), hand), HumanRig._flat(1.0, Vector3(0, -1, -0.1)).slerp(HumanRig._hand_basis(Vector3(-0.6, 0.7, -0.2).normalized(), Vector3(0, 0.2, -1).normalized()), hand), Vector3(1, -0.8, 0.3).normalized())
			HumanRig._fingers_side(r, p, "_r", 0.35, 0.2)
			return p
		Gest.SHRUG:
			var k := sin(PI * t)
			var st := HumanRig._stand(0.0, breath, 0.0, 0.0)
			var p: Rig.Pose = st[0]
			var g: Array[Transform3D] = st[1]
			p.rot[r.b("clav_l")] = Rig.E(0, 0, 0.22 * k)
			p.rot[r.b("clav_r")] = Rig.E(0, 0, -0.22 * k)
			r.refresh(p, g)
			HumanRig._stabilize_head(r, p, g, Rig.EB(0.04 * k, 0.0, 0.12 * k))
			for x: float in [-1.0, 1.0]:
				var s := "_l" if x < 0.0 else "_r"
				HumanRig._arm_to(r, p, g, s, Vector3(0.3 * x, 1.0 + 0.05 * k, -0.18 - 0.08 * k), HumanRig._flat(x, Vector3(0.4 * x, 0.1, -1).normalized()) * Basis(Vector3(0, 0, 1), -x * 1.2 * k), Vector3(x, -0.4, 0.4).normalized())
				HumanRig._fingers_side(r, p, s, 0.15, 0.1)
			return p
		Gest.DANCE:
			return _dance(t)
		Gest.DRUNK:
			return _drunk(t)
		Gest.FRIGHT:
			return _fright(t)
	return HumanRig._stand()[0]


## Arrasta-pé: toques de calcanhar alternados, joelhos no compasso, quadril
## balançando, braços dobrados soltos e a cabeça no ritmo.
static func _dance(t: float) -> Rig.Pose:
	var r := HumanRig.rig()
	var b := t * 4.0
	var p := r.pose()
	var bounce := 0.5 + 0.5 * cos(TAU * b)
	var sway := 0.03 * sin(PI * b)
	p.root = Vector3(sway, 0.95 - 0.035 * bounce, 0.0)
	p.rot[0] = Rig.E(0.04, 0.18 * sin(PI * b * 0.5), sway * 2.0)
	var g := r.fk(p)
	var tr := maxf(0.0, sin(PI * b * 0.5)) if b < 2.0 else 0.0
	var tl := maxf(0.0, sin(PI * (b - 2.0) * 0.5)) if b >= 2.0 else 0.0
	for side: Array in [["_l", -1.0, tl], ["_r", 1.0, tr]]:
		var s: String = side[0]
		var x: float = side[1]
		var k: float = side[2]
		var lift := 0.05 * sin(PI * k) * (1.0 - k * 0.6)
		var ankle := Vector3(x * 0.12, 0.095 + lift + 0.02 * k, 0.01 - 0.2 * k)
		var fb := Basis(Vector3.UP, x * 0.15) * Basis(Vector3.RIGHT, 0.55 * k)
		HumanRig._leg_to(r, p, g, s, ankle, fb, Vector3(x * 0.2, 0, -1).normalized())
	r.refresh(p, g)
	p.rot[r.b("spine")] = Rig.E(-0.02, -0.1 * sin(PI * b * 0.5), -sway * 1.5)
	p.rot[r.b("chest")] = Rig.E(0.0, -0.08 * sin(PI * b * 0.5), -sway)
	r.refresh(p, g)
	HumanRig._stabilize_head(r, p, g, Rig.EB(0.08 + 0.06 * sin(TAU * b), 0.25 * sin(PI * b * 0.5), 0.1 * sin(PI * b)), 0.5)
	var hs := sin(PI * b)
	HumanRig._arm_to(r, p, g, "_r", Vector3(0.24, 1.08 + 0.05 * hs, -0.14 - 0.08 * sin(PI * b * 0.5)), HumanRig._hand_basis(Vector3(-0.2, -0.3, -1).normalized(), Vector3(-1, 0.3, 0).normalized()), Vector3(1, -0.5, 0.5).normalized())
	HumanRig._arm_to(r, p, g, "_l", Vector3(-0.24, 1.08 - 0.05 * hs, -0.14 + 0.08 * sin(PI * b * 0.5)), HumanRig._hand_basis(Vector3(0.2, -0.3, -1).normalized(), Vector3(1, 0.3, 0).normalized()), Vector3(-1, -0.5, 0.5).normalized())
	HumanRig._fingers_side(r, p, "_r", 0.6, 0.2)
	HumanRig._fingers_side(r, p, "_l", 0.6, 0.2)
	return p


## Bêbado: o corpo gira num oito, os joelhos cedem, a cabeça pende e um braço
## se abre para buscar equilíbrio; a outra mão segura a garrafa.
static func _drunk(t: float) -> Rig.Pose:
	var r := HumanRig.rig()
	var w := TAU * t
	var sw := 0.045 * sin(w)
	var st := HumanRig._stand(sw, 0.5 + 0.5 * sin(w * 2.0), 0.0, 0.06 * sin(w * 2.0 + 1.0))
	var p: Rig.Pose = st[0]
	var g: Array[Transform3D] = st[1]
	p.root += Vector3(0, -0.02 - 0.015 * absf(sin(w)), 0.03 * sin(w * 2.0 + 1.0))
	p.rot[0] = p.rot[0] * Rig.E(0.04 * sin(w * 2.0), 0.08 * sin(w + 0.7), 0.05 * sin(w + 0.4))
	g = r.fk(p)
	HumanRig._leg_to(r, p, g, "_l", Vector3(-0.13, 0.095, -0.02 + 0.06 * sin(w * 2.0 + 1.0)), Basis(Vector3.UP, -0.25), Vector3(-0.3, 0, -1).normalized())
	HumanRig._leg_to(r, p, g, "_r", Vector3(0.13, 0.095, 0.03 - 0.06 * sin(w * 2.0 + 1.0)), Basis(Vector3.UP, 0.3), Vector3(0.3, 0, -1).normalized())
	p.rot[r.b("spine")] = Rig.E(-0.06, 0.05 * sin(w), -sw * 2.4)
	p.rot[r.b("chest")] = Rig.E(-0.05, 0.06 * sin(w + 1.0), -sw * 1.2)
	r.refresh(p, g)
	HumanRig._stabilize_head(r, p, g, Rig.EB(-0.22 + 0.12 * sin(w * 0.5), 0.3 * sin(w + 1.3), 0.25 * sin(w + 2.0)), 0.6)
	p.rot[r.b("upperarm_l")] = Rig.E(0.15 + 0.1 * sin(w), 0, -0.35 - 0.2 * sin(w))
	p.rot[r.b("forearm_l")] = Rig.E(0.35, 0, 0)
	HumanRig._arm_to(r, p, g, "_r", Vector3(0.18, 1.12 + 0.03 * sin(w), -0.2), HumanRig._grip(Vector3(-0.2, 0.2, -1).normalized(), 1.0), Vector3(1, -0.4, 0.4).normalized())
	HumanRig._fingers_side(r, p, "_r", 1.3, 0.5)
	HumanRig._fingers_side(r, p, "_l", 0.3, 0.2)
	return p


## Medo: joelhos batendo, braços na frente do rosto, tudo tremendo.
static func _fright(t: float) -> Rig.Pose:
	var r := HumanRig.rig()
	var w := TAU * t
	var sk := sin(w * 2.0)
	var p := r.pose()
	p.root = Vector3(0.004 * sk, 0.915 + 0.004 * sin(w * 4.0), 0.05)
	p.rot[0] = Rig.E(-0.08, 0, 0.01 * sk)
	var g := r.fk(p)
	for side: Array in [["_l", -1.0], ["_r", 1.0]]:
		var s: String = side[0]
		var x: float = side[1]
		var knock := 0.5 + 0.5 * sin(w * 2.0 + (0.0 if x < 0.0 else PI))
		HumanRig._leg_to(r, p, g, s, Vector3(x * 0.13, 0.095, 0.02), Basis(Vector3.UP, x * 0.25), Vector3(-x * (0.2 + 0.6 * knock), 0, -1).normalized())
	r.refresh(p, g)
	p.rot[r.b("spine")] = Rig.E(-0.22, 0, 0)
	p.rot[r.b("chest")] = Rig.E(-0.18, 0, 0.02 * sk)
	r.refresh(p, g)
	HumanRig._stabilize_head(r, p, g, Rig.EB(-0.25 + 0.03 * sk, 0.05 * sin(w * 3.0), 0.0), 0.5)
	r.refresh(p, g)
	var hd := g[r.b("head")].origin
	for x: float in [-1.0, 1.0]:
		var s := "_l" if x < 0.0 else "_r"
		HumanRig._arm_to(r, p, g, s, hd + Vector3(0.07 * x + 0.005 * sk, -0.1, -0.2), HumanRig._hand_basis(Vector3(-0.3 * x, 0.9, -0.2).normalized(), Vector3(0, 0, -1)), Vector3(x, -0.8, 0.2).normalized())
		HumanRig._fingers_side(r, p, s, 0.5 + 0.1 * sk, 0.3)
	return p


# ------------------------------------------------------------ de uma vez
static func _kneel() -> Rig.Pose:
	var r := HumanRig.rig()
	var p := r.pose()
	p.root = Vector3(0, 0.56, 0.16)
	p.rot[0] = Rig.E(-0.05)
	var g := r.fk(p)
	HumanRig._leg_to(r, p, g, "_l", Vector3(-0.12, 0.07, 0.6), Basis(Vector3.RIGHT, -1.3), Vector3(-0.1, -1, -0.6).normalized())
	HumanRig._leg_to(r, p, g, "_r", Vector3(0.12, 0.095, -0.16), Basis(Vector3.UP, 0.1), Vector3(0.1, 0.4, -1).normalized())
	p.rot[r.b("spine")] = Rig.E(-0.2)
	p.rot[r.b("chest")] = Rig.E(-0.1)
	r.refresh(p, g)
	HumanRig._stabilize_head(r, p, g, Rig.EB(-0.15, 0, 0))
	HumanRig._arm_to(r, p, g, "_r", Vector3(0.16, 0.62, -0.25), HumanRig._flat(1.0, Vector3(0, -0.6, -1)), Vector3(1, -0.3, 0.6))
	HumanRig._arm_to(r, p, g, "_l", Vector3(-0.2, 0.36, -0.05), HumanRig._flat(-1.0, Vector3(0, -1, -0.3)), Vector3(-1, 0, 0.5))
	HumanRig._set_fingers(r, p, 0.3, 0.3)
	return p


static func _ground_sit(stretch := 0.0) -> Rig.Pose:
	var r := HumanRig.rig()
	var p := r.pose()
	p.root = Vector3(0, 0.15, 0.12)
	p.rot[0] = Rig.E(0.15)
	var g := r.fk(p)
	for x: float in [-1.0, 1.0]:
		var s := "_l" if x < 0.0 else "_r"
		HumanRig._leg_to(r, p, g, s, Vector3(x * 0.16, 0.08, -0.62 + 0.06 * x), Basis(Vector3.UP, x * 0.2) * Basis(Vector3.RIGHT, 0.5), Vector3(x * 0.3, 1, -0.2).normalized())
	r.refresh(p, g)
	p.rot[r.b("spine")] = Rig.E(-0.35 + stretch * 0.25)
	p.rot[r.b("chest")] = Rig.E(-0.1 + stretch * 0.1)
	r.refresh(p, g)
	HumanRig._stabilize_head(r, p, g, Rig.EB(-0.05 + stretch * 0.4, 0, 0))
	for x: float in [-1.0, 1.0]:
		var s := "_l" if x < 0.0 else "_r"
		if stretch > 0.0:
			var hd := g[r.b("head")].origin
			HumanRig._arm_to(r, p, g, s, hd + Vector3(0.14 * x, 0.42, 0.03), HumanRig._hand_basis(Vector3(0, 1, 0), Vector3(-x, 0, -0.3).normalized()), Vector3(x, 0.2, 0.5).normalized())
			HumanRig._fingers_side(r, p, s, 0.2, 0.1)
		else:
			HumanRig._arm_to(r, p, g, s, Vector3(0.2 * x, 0.12, 0.22), HumanRig._flat(x, Vector3(0, -1, 0.5)), Vector3(x, 0.5, 0.6).normalized())
			HumanRig._fingers_side(r, p, s, 0.2, 0.2)
	return p


## Em pé, braços esticados para cima (espreguiçar).
static func _stretch_up(k: float) -> Rig.Pose:
	var r := HumanRig.rig()
	var st := HumanRig._stand(0.0, 0.5, 0.0, 0.0)
	var p: Rig.Pose = st[0]
	var g: Array[Transform3D] = st[1]
	p.rot[r.b("spine")] = Rig.E(0.12 * k, 0, 0)
	p.rot[r.b("chest")] = Rig.E(0.1 * k, 0, 0)
	r.refresh(p, g)
	HumanRig._stabilize_head(r, p, g, Rig.EB(0.3 * k, 0.0, 0.0), 0.5)
	r.refresh(p, g)
	var hd := g[r.b("head")].origin
	for x: float in [-1.0, 1.0]:
		var s := "_l" if x < 0.0 else "_r"
		var rest := Vector3(0.23 * x, 0.9, -0.01)
		HumanRig._arm_to(r, p, g, s, rest.lerp(hd + Vector3(0.16 * x, 0.4, 0.06), k), HumanRig._flat(x, Vector3(0, -1, -0.15)).slerp(HumanRig._hand_basis(Vector3(0.1 * x, 1, 0.1).normalized(), Vector3(-x, 0, 0)), k), Vector3(x, -0.2 + 0.6 * k, 0.4).normalized())
		HumanRig._fingers_side(r, p, s, 0.4 - 0.3 * k, 0.2)
	return p


static func _pose_from(name: String, t := 0.0) -> Rig.Pose:
	match name:
		"stand":
			return HumanRig._stand()[0]
		"sit":
			return HumanRig._act_pose(HumanRig.Act.SIT, t)
		"lie":
			return HumanRig._act_pose(HumanRig.Act.LIE, t)
		"hold":
			return HumanRig._hold_pistol_pose()
		"aim":
			return HumanRig._aim_pistol_pose()
	return HumanRig._stand()[0]


static func _shot_anim(s: int) -> Animation:
	var r := HumanRig.rig()
	var L: float = SHOT_LEN[s]
	match s:
		Shot.MOUNT:
			return r.bake_cycle(func(t: float) -> Rig.Pose: return HumanRig._dismount_pose(1.0 - t), L, 90, false)
		Shot.SCRATCH, Shot.TIP_HAT, Shot.LOOK_BEHIND, Shot.COUGH, Shot.YAWN, Shot.NOD, \
				Shot.CHECK_GUN, Shot.SWAT_FLY, Shot.HITCH_BELT, Shot.WIPE_BROW, Shot.DUST_COAT:
			var ss := s
			return r.bake_cycle(func(t: float) -> Rig.Pose: return _upper_shot(ss, t * L), L, int(L * 30.0), false)
		Shot.STRETCH:
			return r.bake_cycle(func(t: float) -> Rig.Pose: return _stretch_up(smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(0.75, 1.0, t))), L, int(L * 30.0), false)
	return r.bake_keys(_shot_keys(s))


static func _shot_keys(s: int) -> Array:
	var r := HumanRig.rig()
	var stand := _pose_from("stand")
	match s:
		Shot.SIT_DOWN:
			var seat := _pose_from("sit")
			var mid := Rig.pose_lerp(stand, seat, 0.55)
			mid.root = Vector3(0, 0.8, 0.06)
			mid.rot[r.b("spine")] = Rig.E(-0.45)
			return [[0.0, stand], [0.55, mid], [1.2, seat]]
		Shot.STAND_UP:
			var seat := _pose_from("sit")
			var mid := Rig.pose_lerp(seat, stand, 0.45)
			mid.root = Vector3(0, 0.74, 0.02)
			mid.rot[r.b("spine")] = Rig.E(-0.55)
			return [[0.0, seat], [0.6, mid], [1.3, stand]]
		Shot.LIE_DOWN:
			var lie := _pose_from("lie")
			return [[0.0, stand], [0.7, _kneel()], [1.5, _ground_sit()], [2.4, lie]]
		Shot.WAKE_UP:
			var lie := _pose_from("lie")
			return [[0.0, lie], [0.9, _ground_sit()], [1.6, _ground_sit(1.0)], [2.2, _ground_sit(1.0)], [2.9, _kneel()], [3.6, stand]]
		Shot.DRAW:
			var mid := stand.copy()
			var g := r.fk(mid)
			HumanRig._arm_to(r, mid, g, "_r", Vector3(0.215, 0.99, 0.045), HumanRig._hand_basis(Vector3(0, -0.9, 0.3).normalized(), Vector3(0, 0, -1)), Vector3(1, 0.2, 0.6).normalized())
			HumanRig._fingers_side(r, mid, "_r", 1.2, 0.5)
			return [[0.0, stand], [0.2, mid], [0.55, _pose_from("aim")]]
		Shot.HOLSTER:
			var mid := stand.copy()
			var g := r.fk(mid)
			HumanRig._arm_to(r, mid, g, "_r", Vector3(0.215, 1.0, 0.045), HumanRig._hand_basis(Vector3(0, -0.9, 0.3).normalized(), Vector3(0, 0, -1)), Vector3(1, 0.2, 0.6).normalized())
			HumanRig._fingers_side(r, mid, "_r", 1.2, 0.5)
			return [[0.0, _pose_from("hold")], [0.4, mid], [0.55, mid], [0.8, stand]]
		Shot.STARTLE:
			var jump := _fright(0.25)
			jump.root += Vector3(0, 0.05, 0.12)
			jump.rot[r.b("spine")] = Rig.E(0.1)
			return [[0.0, stand], [0.15, jump], [0.45, _fright(0.5)], [0.9, stand]]
		Shot.STUMBLE:
			# tropeça para trás (empurrão), quase cai e se recompõe
			var back := _fright(0.1)
			back.root += Vector3(0, -0.04, 0.28)
			back.rot[0] = Rig.E(0.18, 0.1, 0.06)
			back.rot[r.b("spine")] = Rig.E(0.25)
			var low := _crouch(0.16, 0.0)
			low.root += Vector3(0, 0, 0.35)
			return [[0.0, stand], [0.25, back], [0.7, low], [1.4, low], [2.2, stand]]
	return [[0.0, stand], [1.0, stand]]


static func _crouch(depth: float, arms_back := 0.0) -> Rig.Pose:
	var r := HumanRig.rig()
	var p := r.pose()
	p.root = Vector3(0, 0.968 - depth, 0.04 * depth / 0.25)
	p.rot[0] = Rig.E(-0.5 * depth / 0.25)
	var g := r.fk(p)
	HumanRig._leg_to(r, p, g, "_l", Vector3(-0.12, 0.095, -0.01), Basis(Vector3.UP, -0.14), Vector3(-0.2, 0, -1))
	HumanRig._leg_to(r, p, g, "_r", Vector3(0.12, 0.095, 0.01), Basis(Vector3.UP, 0.18), Vector3(0.2, 0, -1))
	p.rot[r.b("spine")] = Rig.E(-0.2 * depth / 0.25)
	r.refresh(p, g)
	HumanRig._stabilize_head(r, p, g, Rig.EB(0.0, 0, 0))
	for x: float in [-1.0, 1.0]:
		var s := "_l" if x < 0.0 else "_r"
		p.rot[r.b("upperarm" + s)] = Rig.E(-0.9 * arms_back + 0.3 * (1.0 - arms_back), 0, x * 0.15)
		p.rot[r.b("forearm" + s)] = Rig.E(0.4, 0, 0)
	HumanRig._set_fingers(r, p, 0.5, 0.3)
	return p


## Gestos de tronco de uma vez (tempo em segundos).
static func _upper_shot(s: int, tt: float) -> Rig.Pose:
	var r := HumanRig.rig()
	var L: float = SHOT_LEN[s]
	var k := smoothstep(0.0, 0.35, tt) * (1.0 - smoothstep(L - 0.45, L, tt))
	var st := HumanRig._stand(0.0, 0.5, 0.0, 0.0)
	var p: Rig.Pose = st[0]
	var g: Array[Transform3D] = st[1]
	var rest := Vector3(0.23, 0.9, -0.01)
	match s:
		Shot.TIP_HAT:
			var nod := smoothstep(0.4, 0.6, tt) * (1.0 - smoothstep(0.8, 1.0, tt))
			HumanRig._stabilize_head(r, p, g, Rig.EB(-0.25 * nod, 0.0, 0.05 * nod), 0.4)
			r.refresh(p, g)
			var brim := _head_pt(r, g, Vector3(0.03, 0.12, -0.17))
			var hb := g[r.b("head")].basis
			var tgt := rest.lerp(brim + hb * Vector3(0.02, -0.04, 0.02), k)
			HumanRig._arm_to(r, p, g, "_r", tgt, HumanRig._hand_basis(Vector3(-0.3, 0.9, -0.2).normalized(), Vector3(-0.8, 0, -0.5).normalized()).slerp(Basis(), 1.0 - k), Vector3(1, -0.6, 0.2).normalized())
			HumanRig._fingers_side(r, p, "_r", lerpf(0.45, 1.0, k), 0.6)
		Shot.SCRATCH:
			var sc := sin(tt * 26.0) * 0.012 * smoothstep(0.4, 0.5, tt) * (1.0 - smoothstep(L - 0.55, L - 0.45, tt))
			HumanRig._stabilize_head(r, p, g, Rig.EB(-0.08 * k, 0.1 * k, 0.18 * k), 0.4)
			r.refresh(p, g)
			var top := _head_pt(r, g, Vector3(0.07, 0.12, 0.0 + sc))
			HumanRig._arm_to(r, p, g, "_r", rest.lerp(top + Vector3(0.05, 0.0, 0.0), k), HumanRig._hand_basis(Vector3(-0.7, 0.5, -0.1).normalized(), Vector3(0, 0.2, -1).normalized()).slerp(Basis(), 1.0 - k), Vector3(1, -0.4, 0.3).normalized())
			HumanRig._fingers_side(r, p, "_r", lerpf(0.45, 0.9, k), 0.3)
		Shot.LOOK_BEHIND:
			p.rot[r.b("spine")] = Rig.E(0.0, -0.25 * k, 0)
			p.rot[r.b("chest")] = Rig.E(0.0, -0.4 * k, 0)
			r.refresh(p, g)
			HumanRig._stabilize_head(r, p, g, Rig.EB(0.0, -1.35 * k, 0.0), 0.5)
		Shot.COUGH:
			# três trancos do peito com o punho na frente da boca
			var jerk := 0.0
			for c in 3:
				var t0 := 0.35 + 0.32 * float(c)
				jerk += exp(-pow((tt - t0) / 0.06, 2.0))
			p.rot[r.b("spine")] = Rig.E(-0.06 * jerk * k, 0, 0)
			p.rot[r.b("chest")] = Rig.E(-0.12 * jerk * k, 0, 0)
			r.refresh(p, g)
			HumanRig._stabilize_head(r, p, g, Rig.EB(-0.1 * k - 0.12 * jerk * k, 0.0, 0.0), 0.5)
			r.refresh(p, g)
			_hand_to_mouth(r, p, g, "_l", k, Vector3(-0.23, 0.9, -0.01), true)
			HumanRig._fingers_side(r, p, "_l", lerpf(0.4, 1.5, k), 0.8)
		Shot.YAWN:
			# cabeça para trás, peito abre, mão cobrindo a boca
			var y := smoothstep(0.2, 0.9, tt) * (1.0 - smoothstep(2.0, 2.6, tt))
			p.rot[r.b("spine")] = Rig.E(0.08 * y, 0, 0)
			p.rot[r.b("chest")] = Rig.E(0.12 * y, 0, 0)
			p.rot[r.b("clav_l")] = Rig.E(0, 0, 0.08 * y)
			p.rot[r.b("clav_r")] = Rig.E(0, 0, -0.08 * y)
			r.refresh(p, g)
			HumanRig._stabilize_head(r, p, g, Rig.EB(0.3 * y, 0.0, 0.05 * y), 0.5)
			r.refresh(p, g)
			var cover := smoothstep(0.5, 1.0, tt) * (1.0 - smoothstep(1.9, 2.4, tt))
			var mouth := _head_pt(r, g, MOUTH)
			HumanRig._arm_to(r, p, g, "_r", rest.lerp(mouth + Vector3(0.02, -0.06, -0.08), cover), Basis().slerp(HumanRig._hand_basis(Vector3(-0.85, 0.5, -0.1).normalized(), Vector3(0, 0.3, -0.9).normalized()), cover), Vector3(1, -0.8, 0.3).normalized())
			HumanRig._fingers_side(r, p, "_r", lerpf(0.45, 0.2, cover), 0.2)
		Shot.NOD:
			var nd := sin(tt / L * TAU * 1.5) * (1.0 - tt / L)
			HumanRig._stabilize_head(r, p, g, Rig.EB(-0.18 * nd, 0.0, 0.0), 0.3)
		Shot.CHECK_GUN:
			_check_gun(r, p, g, tt)
		Shot.SWAT_FLY:
			_swat_fly(r, p, g, tt)
		Shot.HITCH_BELT:
			# puxa o cinturão para cima com as duas mãos e assenta o peso
			var up := smoothstep(0.35, 0.75, tt) * (1.0 - smoothstep(1.05, 1.4, tt))
			p.rot[r.b("spine")] = Rig.E(0.04 * up, 0, 0)
			p.root += Vector3(0, 0.012 * up, 0)
			r.refresh(p, g)
			HumanRig._stabilize_head(r, p, g, Rig.EB(-0.18 * k, 0.0, 0.0), 0.4)
			for x: float in [-1.0, 1.0]:
				var sd := "_l" if x < 0.0 else "_r"
				var belt := Vector3(0.17 * x, 0.97 + 0.035 * up, -0.07)
				HumanRig._arm_to(r, p, g, sd, Vector3(0.23 * x, 0.9, -0.01).lerp(belt, k), Basis().slerp(Rig.EB(0.3, -x * PI / 2, x * 0.3), k), Vector3(x, -0.2, 0.6).normalized())
				HumanRig._fingers_side(r, p, sd, lerpf(0.45, 1.3, k), 0.2)
		Shot.WIPE_BROW:
			# o sol do deserto: empurra o chapéu para trás com a esquerda e
			# passa o dorso do punho direito na testa
			var tip := smoothstep(0.2, 0.6, tt) * (1.0 - smoothstep(1.9, 2.3, tt))
			HumanRig._stabilize_head(r, p, g, Rig.EB(0.12 * tip, -0.05 * tip, 0.0), 0.4)
			r.refresh(p, g)
			var brim := _head_pt(r, g, Vector3(-0.06, 0.13, -0.14))
			HumanRig._arm_to(r, p, g, "_l", Vector3(-0.23, 0.9, -0.01).lerp(brim + Vector3(-0.03, -0.04, 0.0), tip), Basis().slerp(HumanRig._hand_basis(Vector3(0.3, 0.9, -0.2).normalized(), Vector3(0.8, 0, -0.5).normalized()), tip), Vector3(-1, -0.6, 0.2).normalized())
			HumanRig._fingers_side(r, p, "_l", lerpf(0.45, 1.0, tip), 0.6)
			var wipe := smoothstep(0.7, 0.95, tt) * (1.0 - smoothstep(1.65, 1.95, tt))
			var sweep := smoothstep(0.9, 1.6, tt)
			var brow := _head_pt(r, g, Vector3(lerpf(-0.07, 0.09, sweep), 0.075, -0.13))
			HumanRig._arm_to(r, p, g, "_r", rest.lerp(brow + Vector3(0.02, -0.05, -0.04), wipe), Basis().slerp(HumanRig._hand_basis(Vector3(-0.8, 0.45, -0.3).normalized(), Vector3(0, 0.5, -0.8).normalized()), wipe), Vector3(1, -0.7, 0.2).normalized())
			HumanRig._fingers_side(r, p, "_r", lerpf(0.45, 1.2, wipe), 0.5)
		Shot.DUST_COAT:
			# bate a poeira da manga esquerda e da coxa com a mão direita
			var lift := smoothstep(0.1, 0.45, tt) * (1.0 - smoothstep(1.0, 1.3, tt))
			HumanRig._stabilize_head(r, p, g, Rig.EB(-0.35 * k, 0.35 * lift, 0.0), 0.5)
			p.rot[r.b("chest")] = Rig.E(-0.03 * k, 0.12 * lift, 0)
			r.refresh(p, g)
			var arm_l := Vector3(-0.23, 0.9, -0.01).lerp(Vector3(-0.08, 1.12, -0.3), lift)
			HumanRig._arm_to(r, p, g, "_l", arm_l, Basis().slerp(HumanRig._hand_basis(Vector3(0.5, -0.2, -0.85).normalized(), Vector3(0.2, 1.0, 0).normalized()), lift), Vector3(-1, -0.5, 0.3).normalized())
			r.refresh(p, g)
			var slap := absf(sin(tt * 15.0)) * 0.035
			var sleeve := g[r.b("forearm_l")].origin.lerp(g[r.b("hand_l")].origin, 0.4) + Vector3(0.03, 0.06 + slap, -0.02)
			var thigh := Vector3(0.12, 0.72 + slap, -0.12)
			var where := sleeve.lerp(thigh, smoothstep(1.05, 1.35, tt))
			var kk := smoothstep(0.15, 0.45, tt) * (1.0 - smoothstep(L - 0.5, L - 0.1, tt))
			HumanRig._arm_to(r, p, g, "_r", rest.lerp(where + Vector3(0.0, 0.0, 0.0), kk), Basis().slerp(HumanRig._hand_basis(Vector3(-0.7, -0.5, -0.5).normalized(), Vector3(0, 0.6, -0.8).normalized()), kk), Vector3(1, -0.4, 0.6).normalized())
			HumanRig._fingers_side(r, p, "_r", 0.25, 0.3)
			if tt > 1.2:
				p.rot[r.b("spine")] = Rig.E(-0.12 * kk, 0, 0)
	return p


## Olha o revólver: tira do coldre, traz para a frente do peito, gira a mão
## para ver um lado e o outro, a esquerda roda o tambor, e guarda de volta.
static func _check_gun(r: Rig, p: Rig.Pose, g: Array[Transform3D], tt: float) -> void:
	var holster := Vector3(0.215, 0.99, 0.045)
	var hb_holster := HumanRig._hand_basis(Vector3(0, -0.9, 0.3).normalized(), Vector3(0, 0, -1))
	var front := Vector3(0.07, 1.17, -0.33)
	var rest := g[r.b("hand_r")]
	# 0-0,6 vai ao coldre; 0,6-1,3 sobe; 1,3-4,0 examina; 4,0-4,6 desce; 4,6-5,2 solta
	var reach := smoothstep(0.0, 0.55, tt) * (1.0 - smoothstep(4.55, 5.15, tt))
	var up := smoothstep(0.6, 1.3, tt) * (1.0 - smoothstep(3.95, 4.55, tt))
	var roll := 0.0
	roll += -0.9 * smoothstep(1.4, 1.9, tt) * (1.0 - smoothstep(2.2, 2.6, tt))
	roll += 0.75 * smoothstep(2.4, 2.8, tt) * (1.0 - smoothstep(3.5, 3.9, tt))
	var bar := Vector3(-0.72, 0.12, -0.68).normalized()
	var top := Vector3(0, 1, 0)
	top = (top - bar * top.dot(bar)).normalized().rotated(bar, roll)
	var hb_front := HumanRig._hand_basis(bar, top)
	# cabeça baixa olhando a arma; acompanha o giro
	HumanRig._stabilize_head(r, p, g, Rig.EB(-0.48 * up - 0.06 * reach, 0.12 * up - 0.06 * roll * up, 0.04 * roll * up), 0.45)
	p.rot[r.b("chest")] = Rig.E(-0.04 * up, 0.05 * up, 0)
	r.refresh(p, g)
	var pos := rest.origin.lerp(holster, reach).lerp(front + Vector3(0, 0.01 * sin(tt * 2.3), 0), up)
	var hb := rest.basis.slerp(hb_holster, reach).slerp(hb_front, up)
	HumanRig._arm_to(r, p, g, "_r", pos, hb, Vector3(1, -0.4, 0.5).normalized())
	HumanRig._fingers_side(r, p, "_r", lerpf(0.45, 1.4, smoothstep(0.35, 0.6, tt) * (1.0 - smoothstep(4.6, 4.9, tt))), 0.6)
	r.refresh(p, g)
	# mão esquerda: segura o tambor e roda com o polegar (2,6-3,6)
	var kl := smoothstep(2.3, 2.75, tt) * (1.0 - smoothstep(3.55, 3.95, tt))
	if kl > 0.0:
		var gun := g[r.b("hand_r")] * HumanRig.GUN_XF
		var gx := (gun.basis * Vector3(1, 0, 0)).normalized()
		var gy := (gun.basis * Vector3(0, 1, 0)).normalized()
		var spin := sin(tt * 19.0) * smoothstep(2.75, 2.85, tt) * (1.0 - smoothstep(3.35, 3.45, tt))
		var cyl := gun * Vector3(0, 0.022, -0.035)
		var fing := (gx + gy * 0.3).normalized()
		var wrist := cyl - fing * 0.075 - gy * 0.012 + gy * 0.006 * spin
		var rest_l := g[r.b("hand_l")]
		HumanRig._arm_to(r, p, g, "_l", rest_l.origin.lerp(wrist, kl), rest_l.basis.slerp(HumanRig._hand_basis(fing, (bar + gy * 0.2).normalized()), kl), Vector3(-1, -0.6, 0.3).normalized())
		HumanRig._fingers_side(r, p, "_l", lerpf(0.45, 0.75 + 0.25 * spin, kl), lerpf(0.35, 0.2 + 0.4 * absf(spin), kl))


## Espanta moscas: a cabeça dá um tranco para o lado, a direita abana na
## frente do rosto, depois a esquerda (as moscas voltam), e um tapa no
## pescoço no fim.
static func _swat_fly(r: Rig, p: Rig.Pose, g: Array[Transform3D], tt: float) -> void:
	var jerk := exp(-pow((tt - 0.3) / 0.09, 2.0)) - 0.8 * exp(-pow((tt - 1.25) / 0.09, 2.0))
	var shake := sin(tt * 21.0) * 0.06 * smoothstep(0.2, 0.3, tt) * (1.0 - smoothstep(0.6, 0.8, tt))
	HumanRig._stabilize_head(r, p, g, Rig.EB(-0.05 + 0.08 * jerk, -0.25 * jerk + shake, 0.15 * jerk), 0.5)
	r.refresh(p, g)
	for x: float in [1.0, -1.0]:
		var sd := "_r" if x > 0.0 else "_l"
		var t0 := 0.25 if x > 0.0 else 1.1
		var u := clampf((tt - t0) / 0.75, 0.0, 1.0)
		var k := smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.75, 1.0, u))
		if k <= 0.0:
			continue
		var sw := smoothstep(0.25, 0.55, u) - 0.6 * smoothstep(0.55, 0.75, u)
		var a := _head_pt(r, g, Vector3(0.2 * x, 0.02, -0.12))
		var b := _head_pt(r, g, Vector3(-0.08 * x, -0.04, -0.3))
		var rest := g[r.b("hand" + sd)].origin
		var hb := HumanRig._hand_basis(Vector3(-0.25 * x, 0.85, -0.45).normalized(), Vector3(-0.7 * x, 0.1, -0.7).normalized())
		HumanRig._arm_to(r, p, g, sd, rest.lerp(a.lerp(b, sw), k), g[r.b("hand" + sd)].basis.slerp(hb, k), Vector3(x, -0.7, 0.2).normalized())
		HumanRig._fingers_side(r, p, sd, lerpf(0.45, 0.08, k), lerpf(0.35, -0.2, k))
	# tapa no pescoço (direita)
	var kn := smoothstep(1.85, 2.0, tt) * (1.0 - smoothstep(2.2, 2.5, tt))
	if kn > 0.0:
		var neck := _head_pt(r, g, Vector3(0.08, -0.13, 0.05))
		var rest := g[r.b("hand_r")]
		HumanRig._arm_to(r, p, g, "_r", rest.origin.lerp(neck + Vector3(0.06, -0.02, 0.0), kn), rest.basis.slerp(HumanRig._hand_basis(Vector3(-0.6, 0.7, 0.3).normalized(), Vector3(0, 0.4, -0.9).normalized()), kn), Vector3(1, -0.7, 0.3).normalized())
		HumanRig._fingers_side(r, p, "_r", lerpf(0.45, 0.15, kn), 0.1)
