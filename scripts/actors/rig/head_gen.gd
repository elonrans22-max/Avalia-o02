class_name HeadGen
extends RefCounted
## Cabeça humana esculpida por campo de distância (SDF): crânio, mandíbula,
## queixo, maçãs do rosto, arcada, nariz com narinas, lábios, órbitas e
## orelhas. A superfície é encontrada lançando raios de fora para dentro em
## torno do centro da cabeça; as normais vêm do gradiente do campo.
## Também gera as cascas de cabelo e barba e a máscara de bandana a partir da
## mesma grade, e as máscaras de cor usadas pelo shader de pele.

const COLS := 84
const ROWS := 60
const EL_MIN := -0.98    # radianos (abaixo do queixo, já no pescoço)
const EL_MAX := 1.5
const EYE := Vector3(0.031, 0.008, -0.072)   # centro do olho direito
const EYE_R := 0.0122

# Variações de rosto
const FACES := [
	# 0: queixo forte, arcada marcada
	{"skull": 1.0, "jaw_w": 1.06, "chin_w": 1.15, "cheek": 1.0, "brow": 1.15, "nose_len": 0.6, "nose_w": 1.0, "lips": 0.9, "scale": 1.0},
	# 1: mais velho, rosto cheio, nariz maior
	{"skull": 1.01, "jaw_w": 1.1, "chin_w": 1.0, "cheek": 1.2, "brow": 1.0, "nose_len": 1.0, "nose_w": 1.18, "lips": 0.85, "scale": 1.0},
	# 2: feminino, traços suaves
	{"skull": 0.98, "jaw_w": 0.9, "chin_w": 0.8, "cheek": 1.05, "brow": 0.55, "nose_len": 0.15, "nose_w": 0.85, "lips": 1.25, "scale": 0.95},
	# 3: magro, maçãs altas, nariz adunco
	{"skull": 0.99, "jaw_w": 0.95, "chin_w": 0.95, "cheek": 0.85, "brow": 1.05, "nose_len": 1.3, "nose_w": 0.92, "lips": 0.8, "scale": 1.0},
]

var fp: Dictionary
var pts := PackedVector3Array()
var nrm := PackedVector3Array()
var rows := ROWS
var cols := COLS
var top := Vector3.ZERO


static func _ell(p: Vector3, r: Vector3) -> float:
	var k0 := (p / r).length()
	var k1 := (p / (r * r)).length()
	return k0 * (k0 - 1.0) / maxf(k1, 1e-6)


static func _cap(p: Vector3, a: Vector3, b: Vector3, r: float) -> float:
	var pa := p - a
	var ba := b - a
	var h := clampf(pa.dot(ba) / ba.dot(ba), 0.0, 1.0)
	return (pa - ba * h).length() - r


static func _smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)


func sdf(p: Vector3) -> float:
	var sk: float = fp["skull"]
	var jw: float = fp["jaw_w"]
	var cw: float = fp["chin_w"]
	var ck: float = fp["cheek"]
	var bw: float = fp["brow"]
	var nl: float = fp["nose_len"]
	var nw: float = fp["nose_w"]
	var lp: float = fp["lips"]
	var ax := absf(p.x)
	var q := Vector3(ax, p.y, p.z)    # simetria
	# crânio
	var d := _ell(q - Vector3(0, 0.025, 0.005), Vector3(0.074, 0.083, 0.1) * sk)
	# parte de baixo do rosto
	d = _smin(d, _ell(q - Vector3(0, -0.046, -0.03), Vector3(0.05 * jw, 0.06, 0.06)), 0.03)
	# maxila: volume em volta da boca e do nariz
	d = _smin(d, _ell(q - Vector3(0, -0.047, -0.058), Vector3(0.035, 0.03, 0.034)), 0.02)
	# mandíbula e maçãs
	d = _smin(d, _cap(q, Vector3(0.052 * jw, -0.052, 0.0), Vector3(0.018 * cw, -0.103, -0.068), 0.012), 0.022)
	d = _smin(d, _ell(q - Vector3(0.045, -0.006, -0.054), Vector3(0.019, 0.013, 0.018) * ck), 0.022)
	# queixo
	d = _smin(d, _ell(q - Vector3(0, -0.1, -0.074), Vector3(0.02 * cw, 0.016, 0.015)), 0.016)
	# arcada das sobrancelhas
	d = _smin(d, _cap(q, Vector3(0.0, 0.03, -0.081), Vector3(0.04, 0.03, -0.074), 0.011 * bw), 0.022)
	# nariz: dorso, ponta e asas
	if p.z < -0.05 and p.y < 0.05 and p.y > -0.06 and ax < 0.04:
		var tip := Vector3(0, -0.028, -0.107 - 0.005 * nl)
		var hump := Vector3(0, -0.002, -0.098 - 0.004 * nl)
		d = _smin(d, _cap(q, Vector3(0, 0.024, -0.084), hump, 0.0072 * nw), 0.012)
		d = _smin(d, _cap(q, hump, tip + Vector3(0, 0.005, 0.003), 0.0078 * nw), 0.006)
		d = _smin(d, (q - tip).length() - 0.0112 * nw, 0.008)
		d = _smin(d, (q - Vector3(0.0138 * nw, -0.033, -0.093 - 0.003 * nl)).length() - 0.0088, 0.008)
		# narinas
		d = maxf(d, -((q - Vector3(0.007 * nw, -0.0395, -0.099 - 0.004 * nl)) / Vector3(1.0, 0.5, 1.4)).length() + 0.0036)
	# lábios e boca
	if p.z < -0.06 and p.y < -0.035 and p.y > -0.085 and ax < 0.035:
		d = _smin(d, _ell(q - Vector3(0, -0.052, -0.0905), Vector3(0.021, 0.0062 * lp, 0.0085)), 0.007)
		d = _smin(d, _ell(q - Vector3(0, -0.0634, -0.0875), Vector3(0.0185, 0.0068 * lp, 0.0082)), 0.007)
		d = maxf(d, -_ell(q - Vector3(0, -0.0575, -0.097), Vector3(0.022, 0.0009, 0.0125)))
	# base da orelha (a orelha em si é uma malha separada)
	if ax > 0.05 and absf(p.y) < 0.05 and p.z > -0.03 and p.z < 0.06:
		d = _smin(d, _ell(q - Vector3(0.069, -0.004, 0.016), Vector3(0.008, 0.024, 0.014)), 0.008)
	# pescoço
	d = _smin(d, _cap(q, Vector3(0, -0.06, 0.03), Vector3(0, -0.26, 0.025), 0.05), 0.03)
	# órbitas
	if p.z < -0.04 and absf(p.y - 0.008) < 0.03:
		d = maxf(d, -_ell(q - EYE, Vector3(0.0148, 0.0082, 0.0165)))
		# pálpebra superior: dobra macia sobre o olho
		d = _smin(d, _ell(q - EYE - Vector3(0, 0.005, -0.0025), Vector3(0.0148, 0.0052, 0.0118)), 0.0035)
	return d


func _normal(p: Vector3) -> Vector3:
	var e := 0.0007
	var k1 := Vector3(1, -1, -1)
	var k2 := Vector3(-1, -1, 1)
	var k3 := Vector3(-1, 1, -1)
	var k4 := Vector3(1, 1, 1)
	return (k1 * sdf(p + k1 * e) + k2 * sdf(p + k2 * e) + k3 * sdf(p + k3 * e) + k4 * sdf(p + k4 * e)).normalized()


static func _warp(t: float, a: float) -> float:
	# t em [-1, 1]; mais densidade perto de 0
	return a * t + (1.0 - a) * t * t * t


func generate(face: int) -> void:
	fp = FACES[clampi(face, 0, FACES.size() - 1)]
	pts.resize(ROWS * COLS)
	nrm.resize(ROWS * COLS)
	for r in ROWS:
		var tr := float(r) / float(ROWS - 1)
		# elevação: mais linhas na faixa do rosto
		var el := lerpf(EL_MIN, EL_MAX, tr)
		var mid := -0.25
		var tt := (el - mid) / (EL_MAX - mid) if el > mid else (el - mid) / (mid - EL_MIN)
		el = mid + _warp(tt, 0.55) * ((EL_MAX - mid) if tt > 0.0 else (mid - EL_MIN))
		for c in COLS:
			var t := float(c) / float(COLS) * 2.0 - 1.0
			var az := _warp(t, 0.42) * PI
			var dir := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
			var o := Vector3(0, 0.0, -0.01)
			var rr := 0.2
			var steps := 0
			var dval := sdf(o + dir * rr)
			while dval > 0.0005 and steps < 40 and rr > 0.0:
				rr -= maxf(dval * 0.9, 0.0008)
				dval = sdf(o + dir * rr)
				steps += 1
			# refina entre dentro e fora
			var lo := rr
			var hi := rr + maxf(dval * 0.9, 0.0016) + 0.0016
			for _i in 6:
				var m := (lo + hi) * 0.5
				if sdf(o + dir * m) > 0.0:
					hi = m
				else:
					lo = m
			var p := o + dir * ((lo + hi) * 0.5)
			pts[r * COLS + c] = p
			nrm[r * COLS + c] = _normal(p)
	top = pts[(ROWS - 1) * COLS]
	var sc: float = fp["scale"]
	if sc != 1.0:
		for i in pts.size():
			pts[i] *= sc


# ------------------------------------------------------------ máscaras
static func _g(p: Vector3, c: Vector3, w: float) -> float:
	return exp(-(p - c).length_squared() / (w * w))


## Cor de vértice para o shader de pele: r vermelhidão, g barba, b lábios,
## a = 1 - sobrancelha.
static func skin_mask(p: Vector3) -> Color:
	var ax := absf(p.x)
	var q := Vector3(ax, p.y, p.z)
	var red := 0.65 * _g(q, Vector3(0.045, -0.018, -0.066), 0.024)
	red += 0.7 * _g(q, Vector3(0, -0.03, -0.112), 0.016)
	red += 0.45 * smoothstep(0.066, 0.078, ax) * (1.0 - smoothstep(0.035, 0.05, absf(p.y)))
	var lips := 1.0 - smoothstep(0.6, 1.0, pow(ax / 0.023, 2.0) + pow((p.y + 0.058) / 0.0115, 2.0))
	lips *= smoothstep(-0.07, -0.082, p.z)
	var beard := beard_mask(p) * (1.0 - lips)
	var bx := (ax - 0.036) / 0.02
	var by := (p.y - 0.026 + 0.09 * (ax - 0.036)) / 0.0058
	var brow := (1.0 - smoothstep(0.55, 1.0, bx * bx + by * by)) * smoothstep(-0.055, -0.07, p.z)
	return Color(clampf(red, 0.0, 1.0), beard, lips, 1.0 - brow)


static func beard_mask(p: Vector3) -> float:
	var ax := absf(p.x)
	var line := -0.03 - 0.12 * maxf(0.0, 0.06 - ax)
	var m := smoothstep(line + 0.004, line - 0.012, p.y)
	# costeletas
	var side := smoothstep(0.055, 0.066, ax) * smoothstep(0.005, -0.004, p.y) * smoothstep(0.03, 0.012, p.z) * smoothstep(-0.03, -0.015, p.z)
	m = maxf(m, side)
	m *= smoothstep(0.045, 0.02, p.z)
	m *= smoothstep(-0.16, -0.118, p.y)
	# fora do nariz
	m *= 1.0 - (smoothstep(0.022, 0.012, ax) * smoothstep(-0.044, -0.034, p.y))
	return m


static func hair_mask(p: Vector3, female: bool) -> float:
	var ax := absf(p.x)
	var front := smoothstep(0.052 - 0.25 * maxf(0.0, ax - 0.025), 0.064 - 0.25 * maxf(0.0, ax - 0.025), p.y)
	var side := smoothstep(0.022, 0.034, p.y) * smoothstep(-0.07, -0.04, p.z)
	var burn := smoothstep(0.058, 0.067, ax) * smoothstep(-0.016, -0.006, p.y) * smoothstep(-0.04, -0.028, p.z) * smoothstep(0.012, 0.0, p.z)
	var back := smoothstep(-0.075, -0.058, p.y) * smoothstep(0.02, 0.04, p.z)
	if female:
		back = smoothstep(-0.12, -0.1, p.y) * smoothstep(0.0, 0.03, p.z)
		burn *= 0.0
	var m := maxf(maxf(front, side), maxf(burn, back))
	# orelhas livres
	var ear := smoothstep(0.066, 0.072, ax) * (1.0 - smoothstep(0.022, 0.034, absf(p.y - 0.003))) * smoothstep(-0.012, -0.004, p.z) * smoothstep(0.05, 0.038, p.z)
	return m * (1.0 - ear)


static func bandana_mask(p: Vector3) -> float:
	var m := smoothstep(-0.006, -0.016, p.y) * smoothstep(0.035, 0.015, p.z)
	return m * smoothstep(-0.2, -0.14, p.y)
