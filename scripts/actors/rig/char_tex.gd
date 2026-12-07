class_name CharTex
extends RefCounted
## Texturas fotográficas de tecido e couro (Poly Haven, CC0) aplicadas sobre
## os shaders procedurais dos personagens e dos arreios. Cada material guarda
## dois arquivos: *_detail.jpg (R luminância relativa, G rugosidade, B oclusão)
## e *_normal.jpg (normais OpenGL). A cor continua vindo do personagem; a
## textura dá a trama, o grão, o relevo e o brilho reais.

const DIR := "res://assets/textures/polyhaven/"

## nome -> tamanho real de um ladrilho (m), contraste da cor, força do relevo
const SETS := {
	"rough_linen": [0.27, 0.7, 0.9],         # camisas e lenços de algodão
	"denim_fabric": [0.10, 0.55, 1.0],       # calças de brim
	"caban": [0.27, 0.6, 0.9],               # casacos e mantas de lã
	"scuba_suede": [0.28, 0.45, 0.6],        # feltro do chapéu
	"crepe_satin": [0.26, 0.5, 0.6],         # vestidos
	"brown_leather": [0.40, 0.55, 1.0],      # botas, cinto, coldre, sela
	"fabric_leather_02": [0.50, 0.5, 0.9],   # luvas, rédeas e alforjes
	"hessian_230": [0.27, 0.65, 1.0],        # barrigueira e rolo de dormir
}

## tipo de tecido do shader -> textura
const FABRIC_BY_KIND := ["rough_linen", "denim_fabric", "caban", "scuba_suede", "crepe_satin"]

static var enabled := true
static var _cache := {}


static func _tex(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


## Liga a textura 'set_name' no material (fabric ou leather).
static func apply(m: ShaderMaterial, set_name: String) -> ShaderMaterial:
	if not enabled or not SETS.has(set_name):
		return m
	var d := _tex(DIR + set_name + "_detail.jpg")
	var n := _tex(DIR + set_name + "_normal.jpg")
	if d == null or n == null:
		return m
	var s: Array = SETS[set_name]
	m.set_shader_parameter("detail_tex", d)
	m.set_shader_parameter("normal_tex", n)
	m.set_shader_parameter("tile_m", float(s[0]))
	m.set_shader_parameter("tex_contrast", float(s[1]))
	m.set_shader_parameter("normal_strength", float(s[2]))
	return m


static func fabric_set(kind: int) -> String:
	return FABRIC_BY_KIND[clampi(kind, 0, FABRIC_BY_KIND.size() - 1)]
