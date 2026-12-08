class_name HeadGen
extends RefCounted
## Cabeça humana esculpida por campo de distância (SDF): crânio, mandíbula,
## queixo, maçãs do rosto, arcada, nariz com narinas, lábios, órbitas e
## orelhas. A superfície é encontrada lançando raios de fora para dentro em
## torno do centro da cabeça; as normais vêm do gradiente do campo.
## Também gera as cascas de cabelo e barba e a máscara de bandana a partir da
## mesma grade, e as máscaras de cor usadas pelo shader de pele.

const COLS := 120
const ROWS := 92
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
	{"skull": 0.98, "jaw_w": 0.9, "chin_w": 0.88, "cheek": 1.05, "brow": 0.55, "nose_len": 0.15, "nose_w": 0.85, "lips": 1.25, "scale": 0.95, "fem": 1.0},
	# 3: magro, maçãs altas, nariz adunco
	{"skull": 0.99, "jaw_w": 0.95, "chin_w": 0.95, "cheek": 0.85, "brow": 1.05, "nose_len": 1.3, "nose_w": 0.92, "lips": 0.8, "scale": 1.0},
	# 4: jovem, rosto fino, nariz curto
	{"skull": 0.99, "jaw_w": 0.97, "chin_w": 1.0, "cheek": 0.95, "brow": 0.9, "nose_len": 0.3, "nose_w": 0.92, "lips": 1.0, "scale": 0.99},
	# 5: feminino, mais velha, maçãs marcadas
	{"skull": 0.98, "jaw_w": 0.94, "chin_w": 0.9, "cheek": 1.2, "brow": 0.6, "nose_len": 0.5, "nose_w": 0.9, "lips": 1.05, "scale": 0.96, "fem": 1.0},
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
	# mandíbula feminina: mais alta, mais estreita, afinando até o queixo,
	# ossos mais finos e transições mais suaves (sem "papada" nos cantos)
	var fm: float = fp.get("fem", 0.0)
	var lift := 0.007 * fm
	var ax := absf(p.x)
	var q := Vector3(ax, p.y, p.z)    # simetria
	# crânio (testa mais reta na frente, nuca arredondada)
	var d := _ell(q - Vector3(0, 0.028, 0.008), Vector3(0.073, 0.085, 0.098) * sk)
	# massa do rosto (largura nas maçãs, plano do rosto)
	d = _smin(d, _ell(q - Vector3(0, -0.014 + 0.003 * fm, -0.044), Vector3(0.061 * (1.0 - 0.07 * fm), 0.055 * (1.0 - 0.05 * fm), 0.05)), 0.025)
	# maçãs do rosto: arco zigomático do canto do olho até a frente da orelha
	d = _smin(d, _cap(q, Vector3(0.038, -0.008, -0.064), Vector3(0.064, -0.004, -0.018), 0.0095 * ck), 0.018)
	# maxila: volume em volta da boca
	d = _smin(d, _ell(q - Vector3(0, -0.053, -0.067), Vector3(0.03 * (1.0 - 0.08 * fm), 0.027, 0.027)), 0.016)
	# mandíbula: do ângulo (sob a orelha) até o queixo
	var gon := Vector3(0.05 * jw * (1.0 - 0.06 * fm), -0.079 + 0.004 * fm, 0.012)
	var mid := Vector3(0.031 * lerpf(1.0, jw, 0.5) * (1.0 - 0.16 * fm), -0.097 + lift, -0.052 - 0.003 * fm)
	var jr := 1.0 - 0.22 * fm
	d = _smin(d, _cap(q, gon, mid, 0.0098 * jr), 0.026 + 0.008 * fm)
	# nos rostos femininos a ponta do osso entra mais para dentro e para cima
	# do queixo, e o encontro dos dois fica mais suave (sem saliência no canto)
	var chin_end := Vector3(0.012 * cw * (1.0 - 0.5 * fm), -0.103 + lift + 0.003 * fm, -0.071 - 0.002 * fm)
	d = _smin(d, _cap(q, mid, chin_end, 0.0095 * jr * (1.0 - 0.1 * fm)), 0.018 + 0.012 * fm)
	d = _smin(d, _cap(q, gon, gon + Vector3(0.002, 0.042, -0.004), 0.011 * jr), 0.02)
	# volume sob a mandíbula (assoalho da boca) ligando queixo, ramos e pescoço
	d = _smin(d, _ell(q - Vector3(0, -0.068 + 0.005 * fm, -0.018), Vector3(0.036 * jw * (1.0 - 0.14 * fm), 0.03 * (1.0 - 0.12 * fm), 0.042)), 0.02 + 0.006 * fm)
	# queixo
	d = _smin(d, _ell(q - Vector3(0, -0.097 + lift, -0.074), Vector3(0.021 * cw, 0.0145 * (1.0 - 0.1 * fm), 0.0135)), 0.014 + 0.008 * fm)
	# arcada das sobrancelhas e glabela
	d = _smin(d, _cap(q, Vector3(0.0, 0.031, -0.084), Vector3(0.043, 0.029, -0.074), 0.0085 * bw), 0.02)
	# têmpora levemente côncava
	d = maxf(d, -(_ell(q - Vector3(0.08, 0.03, -0.042), Vector3(0.014, 0.022, 0.02)) - 0.001))
	# nariz: raiz, dorso, ponta, columela e asas
	if p.z < -0.06 and p.y < 0.03 and p.y > -0.05 and ax < 0.03:
		var root := Vector3(0, 0.012, -0.087)
		var hump := Vector3(0, -0.01, -0.1 - 0.0035 * nl)
		var tip := Vector3(0, -0.029, -0.1095 - 0.004 * nl)
		d = _smin(d, _cap(q, root, hump, 0.0053 * nw), 0.009)
		d = _smin(d, _cap(q, hump, tip + Vector3(0, 0.004, 0.002), 0.0058 * nw), 0.005)
		d = _smin(d, (q - tip).length() - 0.0076 * nw, 0.005)
		d = _smin(d, _cap(q, tip, Vector3(0, -0.0385, -0.0955), 0.0034), 0.004)
		d = _smin(d, _ell(q - Vector3(0.0105 * nw, -0.0335, -0.0965 - 0.002 * nl), Vector3(0.0062, 0.0058, 0.0068)), 0.006)
		# narinas
		d = maxf(d, -_ell(q - Vector3(0.0062 * nw, -0.0388, -0.0995 - 0.003 * nl), Vector3(0.0036, 0.0017, 0.005)))
	# lábios e boca
	if p.z < -0.07 and p.y < -0.042 and p.y > -0.078 and ax < 0.032:
		# lábio superior com arco do cupido, inferior mais cheio
		var bow := 0.0011 * (1.0 - smoothstep(0.0, 0.006, absf(ax - 0.0045)))
		d = _smin(d, _ell(q - Vector3(0, -0.0532 + bow, -0.0925), Vector3(0.0228, 0.0052 * lp, 0.0074)), 0.0035)
		d = _smin(d, _ell(q - Vector3(0, -0.0628, -0.0905), Vector3(0.0192, 0.0058 * lp, 0.0079)), 0.0035)
		# linha da boca, cantos recolhidos
		d = maxf(d, -_ell(q - Vector3(0, -0.0577, -0.0965), Vector3(0.0235, 0.00075, 0.012)))
		# sulco entre lábio e queixo
		# (nos rostos femininos é mais curto, mais raso e com borda suave,
		# para não deixar covinhas sob os cantos da boca)
		var groove := -(_ell(q - Vector3(0, -0.0735, -0.0905), Vector3(0.014 * (1.0 - 0.3 * fm), 0.0028, 0.0035 * (1.0 - 0.45 * fm))) - 0.0002)
		d = maxf(d, groove) if fm <= 0.0 else -_smin(-d, -groove, 0.003 * fm)
	# filtro (canalzinho entre nariz e boca)
	if p.z < -0.08 and p.y < -0.038 and p.y > -0.05 and ax < 0.008:
		d = maxf(d, -(_ell(q - Vector3(0, -0.044, -0.0955), Vector3(0.0024, 0.006, 0.0018))))
	# base da orelha (a orelha em si é uma malha separada)
	if ax > 0.05 and absf(p.y) < 0.05 and p.z > -0.03 and p.z < 0.06:
		d = _smin(d, _ell(q - Vector3(0.069, -0.004, 0.016), Vector3(0.008, 0.024, 0.014)), 0.008)
	# pescoço com o pomo
	d = _smin(d, _cap(q, Vector3(0, -0.07, 0.022), Vector3(0, -0.26, 0.018), 0.054), 0.028)
	# olhos: órbita aberta e pálpebras como cascas em volta do globo
	if p.z < -0.045 and absf(p.y - EYE.y) < 0.028 and ax < 0.06:
		var e := q - EYE
		d = maxf(d, -_ell(e, Vector3(0.0158, 0.0102, 0.0168)))
		var shell := e.length() - (EYE_R + 0.0014)
		var dx := e.x + 0.0012
		var up_edge := 0.0043 - 24.0 * dx * dx
		var lo_edge := -0.0056 + 16.0 * dx * dx
		var lid_u := maxf(shell, up_edge - e.y)
		var lid_l := maxf(shell, e.y - lo_edge)
		lid_u = maxf(lid_u, absf(e.x) - 0.0158)
		lid_l = maxf(lid_l, absf(e.x) - 0.0152)
		d = _smin(d, lid_u, 0.0028)
		d = _smin(d, lid_l, 0.0022)
		# dobra da pálpebra superior sob a arcada
		d = _smin(d, _ell(e - Vector3(0.0005, 0.0085, -0.006), Vector3(0.0145, 0.0035, 0.008)), 0.004)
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
			# abaixo da linha dos olhos a origem dos raios desce e recua, para
			# que as linhas de baixo alcancem a parte de baixo do queixo e da
			# mandíbula (antes a borda da malha ficava pendurada no queixo)
			var k := smoothstep(0.0, EL_MIN, el)
			var o := Vector3(0, -0.06 * k, -0.01 + 0.012 * k)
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


## Estilos: 1 barba cheia, 2 bigode, 3 cavanhaque com bigode,
## 4 costeletas largas com bigode, 5 bigode de guidão (pontas largas).
static func beard_style_mask(p: Vector3, style: int) -> float:
	if style <= 1:
		return beard_mask(p)
	var ax := absf(p.x)
	var front := smoothstep(-0.062, -0.078, p.z)
	# bigode: entre o nariz e o lábio de cima
	var wide := 0.038 if style == 5 else 0.029
	var top := -0.036 - 0.14 * maxf(0.0, ax - 0.012) * 0.3
	var bot := -0.0515 - (0.9 * maxf(0.0, ax - 0.022) if style == 5 else 0.35 * maxf(0.0, ax - 0.02))
	var mu := smoothstep(top + 0.003, top - 0.002, p.y) * smoothstep(bot - 0.003, bot + 0.001, p.y)
	mu *= smoothstep(wide, wide - 0.006, ax) * front
	# fora do nariz
	mu *= 1.0 - smoothstep(0.012, 0.006, ax) * smoothstep(-0.04, -0.034, p.y)
	var m := mu
	if style == 3:
		var ch := smoothstep(0.02, 0.012, ax) * smoothstep(-0.068, -0.076, p.y) * smoothstep(-0.142, -0.12, p.y)
		m = maxf(m, ch * smoothstep(0.0, -0.03, p.z))
	elif style == 4:
		var chop := smoothstep(0.042, 0.054, ax) * smoothstep(0.006, -0.004, p.y) * smoothstep(-0.11, -0.085, p.y)
		chop *= smoothstep(0.035, 0.012, p.z)
		m = maxf(m, chop)
	# lábios livres
	m *= smoothstep(0.55, 1.0, pow(ax / 0.024, 2.0) + pow((p.y + 0.058) / 0.0095, 2.0)) if p.z < -0.075 else 1.0
	return m


static func beard_mask(p: Vector3) -> float:
	var ax := absf(p.x)
	var line := -0.03 - 0.12 * maxf(0.0, 0.06 - ax)
	var m := smoothstep(line + 0.004, line - 0.012, p.y)
	# costeletas
	var side := smoothstep(0.055, 0.066, ax) * smoothstep(0.005, -0.004, p.y) * smoothstep(0.03, 0.012, p.z) * smoothstep(-0.03, -0.015, p.z)
	m = maxf(m, side)
	m *= smoothstep(0.045, 0.02, p.z)
	m *= smoothstep(-0.142, -0.112, p.y)
	# fora do nariz
	m *= 1.0 - (smoothstep(0.022, 0.012, ax) * smoothstep(-0.044, -0.034, p.y))
	# lábios livres (a boca abre ao falar)
	m *= smoothstep(0.55, 1.0, pow(ax / 0.024, 2.0) + pow((p.y + 0.058) / 0.0095, 2.0)) if p.z < -0.075 else 1.0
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
