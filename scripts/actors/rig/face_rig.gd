class_name FaceRig
extends RefCounted
## Rosto animado: o que se mexe em cada ponto da cabeça.
##
## Tudo é medido em coordenadas da cabeça (origem em HumanMesh.HEAD_C, sem a
## escala do rosto), as mesmas do campo de distância de HeadGen.
## - a mandíbula é um osso ("jaw") na articulação na frente da orelha; o peso
##   de cada vértice vem de jaw_weight(): queixo, lábio de baixo, dentes de
##   baixo e bochechas (em parte) seguem o osso;
## - os olhos são ossos ("eye_l", "eye_r") no centro de cada globo;
## - o resto são formas (blend shapes) calculadas aqui: piscar, sorriso,
##   tristeza, sobrancelhas, bico, boca larga e apertar os olhos.

const SEAM_Y := -0.0577          # linha entre os lábios
const TMJ := Vector3(0, -0.012, 0.008)   # articulação da mandíbula
const EYE := Vector3(0.031, 0.008, -0.072)
const EYE_R := 0.0122

## Ordem fixa das formas (índice = posição na lista).
const SHAPES := ["blink_l", "blink_r", "smile", "frown", "brow_up", "brow_angry", "brow_sad", "pucker", "wide", "squint", "sneer"]
enum S {BLINK_L, BLINK_R, SMILE, FROWN, BROW_UP, BROW_ANGRY, BROW_SAD, PUCKER, WIDE, SQUINT, SNEER}


static func _g(p: Vector3, c: Vector3, r: Vector3) -> float:
	var d := (p - c) / r
	return exp(-d.length_squared())


## Quanto o ponto acompanha a mandíbula (0 cabeça, 1 mandíbula).
static func jaw_weight(q: Vector3) -> float:
	var ax := absf(q.x)
	# junto da boca a divisão é seca, na linha dos lábios
	var lipzone := (1.0 - smoothstep(0.02, 0.03, ax)) * smoothstep(-0.068, -0.08, q.z)
	var sharp := smoothstep(SEAM_Y + 0.0009, SEAM_Y - 0.0009, q.y)
	# nas bochechas a pele estica aos poucos
	var soft := smoothstep(-0.05, -0.082, q.y)
	var v := lerpf(soft, sharp, lipzone)
	# atrás da articulação nada mexe
	v *= smoothstep(0.025, -0.015, q.z)
	# embaixo do queixo o assoalho da boca vai junto, o pescoço não
	var under := smoothstep(-0.085, -0.105, q.y)
	v *= lerpf(1.0, smoothstep(0.0, -0.045, q.z), under)
	return clampf(v, 0.0, 1.0)


## Região da abertura da boca (o shader de pele recorta ali quando abre).
static func mouth_mask(q: Vector3) -> float:
	var ax := absf(q.x)
	return (1.0 - smoothstep(0.018, 0.024, ax)) * (1.0 - smoothstep(0.004, 0.008, absf(q.y - SEAM_Y))) * smoothstep(-0.074, -0.084, q.z)


## Área dos lábios (para o bico e a boca larga).
static func _lips(q: Vector3) -> float:
	var ax := absf(q.x)
	return (1.0 - smoothstep(0.014, 0.028, ax)) * (1.0 - smoothstep(0.008, 0.017, absf(q.y - SEAM_Y))) * smoothstep(-0.072, -0.086, q.z)


static func _lid(q: Vector3, s: float, upper: bool) -> float:
	if q.x * s <= 0.0:
		return 0.0
	var E := Vector3(EYE.x * s, EYE.y, EYE.z)
	var e := q - E
	var r := e.length()
	# o globo fica de fora; a pálpebra é a casca logo acima dele
	var w := smoothstep(EYE_R + 0.0004, EYE_R + 0.0011, r) * (1.0 - smoothstep(0.0165, 0.0225, r))
	w *= smoothstep(0.006, -0.004, e.z)
	if upper:
		w *= smoothstep(-0.0012, 0.0028, e.y)
	else:
		w *= smoothstep(0.0, -0.0035, e.y)
	return w


static func _rot_about(p: Vector3, c: Vector3, ang: float) -> Vector3:
	return c + Basis(Vector3.RIGHT, ang) * (p - c)


## Posição e normal deformadas pela forma i (coordenadas da cabeça).
## slot: superfície ("skin", "hair", "eyes", "teeth", "mouth"...).
static func shape(i: int, slot: String, q: Vector3, n: Vector3) -> Array:
	if slot == "eyes" or slot == "teeth" or slot == "mouth":
		return [q, n]
	var ax := absf(q.x)
	var s := signf(q.x) if q.x != 0.0 else 1.0
	match i:
		S.BLINK_L, S.BLINK_R:
			var side := -1.0 if i == S.BLINK_L else 1.0
			var E := Vector3(EYE.x * side, EYE.y, EYE.z)
			var wu := _lid(q, side, true)
			var wl := _lid(q, side, false)
			if wu > 0.0:
				var a := -0.7 * wu
				return [_rot_about(q, E, a), Basis(Vector3.RIGHT, a) * n]
			if wl > 0.0:
				var a := 0.1 * wl
				return [_rot_about(q, E, a), Basis(Vector3.RIGHT, a) * n]
		S.SMILE:
			var c := Vector3(0.022 * s, SEAM_Y - 0.0005, -0.087)
			var g := _g(q, c, Vector3(0.016, 0.013, 0.015))
			var ck := _g(q, Vector3(0.036 * s, -0.03, -0.074), Vector3(0.018, 0.016, 0.016))
			var lip := _lips(q) * (1.0 - smoothstep(0.0, 0.016, ax))
			var d := Vector3(0.0065 * s, 0.0105, 0.0085) * g + Vector3(0.0015 * s, 0.0055, -0.0022) * ck
			# o meio do lábio de cima sobe um pouco e mostra os dentes
			d += Vector3(0, 0.0008, 0.0006) * lip * smoothstep(SEAM_Y - 0.001, SEAM_Y + 0.003, q.y)
			return [q + d, n]
		S.FROWN:
			var c := Vector3(0.021 * s, SEAM_Y - 0.001, -0.087)
			var g := _g(q, c, Vector3(0.011, 0.012, 0.012))
			var chin := _g(q, Vector3(0, -0.084, -0.085), Vector3(0.016, 0.012, 0.012))
			return [q + Vector3(0.001 * s, -0.0075, 0.0012) * g + Vector3(0, 0.0018, -0.0015) * chin, n]
		S.BROW_UP:
			var g := _g(q, Vector3(0.034 * s, 0.028, -0.074), Vector3(0.026, 0.014, 0.03))
			var fh := _g(q, Vector3(0.0, 0.055, -0.07), Vector3(0.05, 0.025, 0.04))
			return [q + Vector3(0, 0.0062, -0.0006) * g + Vector3(0, 0.0022, 0) * fh, n]
		S.BROW_ANGRY:
			var g := _g(q, Vector3(0.015 * s, 0.025, -0.082), Vector3(0.013, 0.011, 0.014))
			var outer := _g(q, Vector3(0.045 * s, 0.03, -0.07), Vector3(0.012, 0.01, 0.014))
			var nose := _g(q, Vector3(0.009 * s, -0.025, -0.095), Vector3(0.008, 0.01, 0.01))
			return [q + Vector3(-0.0038 * s, -0.0068, -0.002) * g + Vector3(0, 0.0012, 0) * outer + Vector3(0, 0.0012, 0) * nose, n]
		S.BROW_SAD:
			var g := _g(q, Vector3(0.015 * s, 0.026, -0.082), Vector3(0.012, 0.011, 0.014))
			var outer := _g(q, Vector3(0.047 * s, 0.026, -0.068), Vector3(0.012, 0.01, 0.014))
			return [q + Vector3(-0.0012 * s, 0.0085, 0) * g + Vector3(0, -0.0035, 0) * outer, n]
		S.PUCKER:
			var w := _lips(q)
			return [q + Vector3(-q.x * 0.32, 0, -0.0045) * w, n]
		S.WIDE:
			var c := Vector3(0.022 * s, SEAM_Y, -0.087)
			var g := _g(q, c, Vector3(0.012, 0.01, 0.012))
			return [q + Vector3(0.0058 * s, 0.0004, 0.003) * g, n]
		S.SQUINT:
			var E := Vector3(EYE.x * s, EYE.y, EYE.z)
			var wl := _lid(q, s, false)
			var ck := _g(q, Vector3(0.034 * s, -0.012, -0.075), Vector3(0.016, 0.012, 0.014))
			var p := _rot_about(q, E, 0.22 * wl) if wl > 0.0 else q
			return [p + Vector3(0, 0.0018, -0.0008) * ck, n]
		S.SNEER:
			# um lado do lábio de cima sobe (desdém); só o lado direito
			if q.x <= 0.0:
				return [q, n]
			var g := _g(q, Vector3(0.012, -0.05, -0.093), Vector3(0.012, 0.008, 0.012))
			var nose := _g(q, Vector3(0.011, -0.033, -0.096), Vector3(0.008, 0.008, 0.01))
			return [q + Vector3(0.0005, 0.0026, 0.0008) * g + Vector3(0, 0.0014, 0) * nose, n]
	return [q, n]
