class_name HandProps
extends RefCounted
## Objetos pequenos que os moradores seguram nas atividades. O nó pai está no
## espaço da "empunhadura" (o mesmo das armas): o eixo Y segue o polegar e o
## -Z aponta para onde os dedos apontam.

static var _cache := {}


static func attach(parent: Node3D, kind: String) -> void:
	var mesh: ArrayMesh = _cache.get(kind)
	if mesh == null:
		mesh = _build(kind)
		_cache[kind] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static func _build(kind: String) -> ArrayMesh:
	var P: Array = []
	var wood := MF.mat(Color(0.42, 0.28, 0.16), 0.7)
	var steel := MF.metal_mat(Color(0.62, 0.62, 0.6))
	var paper := MF.mat(Color(0.93, 0.9, 0.8), 0.9)
	match kind:
		"glass":
			P.append([MF.cyl_mesh(0.034, 0.03, 0.095, 10), MF.xf(Vector3(0, 0.0, -0.035)), MF.mat(Color(0.75, 0.78, 0.75, 1.0), 0.05, 0.1, "glass")])
			P.append([MF.cyl_mesh(0.03, 0.027, 0.05, 10), MF.xf(Vector3(0, -0.02, -0.035)), MF.mat(Color(0.55, 0.3, 0.08), 0.1)])
		"fork":
			P.append([MF.box_mesh(Vector3(0.014, 0.006, 0.13)), MF.xf(Vector3(0, 0.0, -0.06)), steel])
			for i in 3:
				P.append([MF.box_mesh(Vector3(0.003, 0.004, 0.04)), MF.xf(Vector3(-0.006 + i * 0.006, 0.005, -0.14), Vector3(0.3, 0, 0)), steel])
		"cards":
			for i in 5:
				var a := -0.5 + i * 0.25
				P.append([MF.box_mesh(Vector3(0.058, 0.085, 0.002)), MF.xf(Vector3(sin(a) * 0.03, 0.04 + cos(a) * 0.01, -0.02 - i * 0.002), Vector3(0, 0, -a)), MF.mat(Color(0.95, 0.94, 0.9), 0.6) if i % 2 == 0 else MF.mat(Color(0.92, 0.9, 0.86), 0.6)])
			P.append([MF.box_mesh(Vector3(0.02, 0.02, 0.0025)), MF.xf(Vector3(0.0, 0.07, -0.03)), MF.mat(Color(0.7, 0.1, 0.1), 0.6)])
		"rag":
			P.append([MF.box_mesh(Vector3(0.12, 0.02, 0.11)), MF.xf(Vector3(0, -0.03, -0.03), Vector3(0.1, 0.3, 0.05)), MF.cloth_mat(Color(0.85, 0.82, 0.74))])
		"spoon":
			P.append([MF.cyl_mesh(0.009, 0.011, 0.42, 6), MF.xf(Vector3(0, -0.12, 0)), wood])
			P.append([MF.sphere_mesh(0.03, 8), MF.xf(Vector3(0, -0.34, 0), Vector3.ZERO, Vector3(1, 0.5, 1.4)), wood])
		"scissors":
			for s in [-1.0, 1.0]:
				P.append([MF.box_mesh(Vector3(0.008, 0.005, 0.1)), MF.xf(Vector3(s * 0.006, 0.0, -0.075), Vector3(0, s * 0.12, 0)), steel])
				P.append([MF.cyl_mesh(0.012, 0.012, 0.005, 8), MF.xf(Vector3(s * 0.012, 0.0, -0.01), Vector3(PI / 2, 0, 0)), steel])
		"comb":
			P.append([MF.box_mesh(Vector3(0.012, 0.03, 0.12)), MF.xf(Vector3(0, 0.0, -0.05)), MF.mat(Color(0.12, 0.08, 0.05), 0.4)])
		"hammer":
			P.append([MF.cyl_mesh(0.014, 0.016, 0.34, 6), MF.xf(Vector3(0, 0.07, 0)), wood])
			P.append([MF.box_mesh(Vector3(0.045, 0.045, 0.14)), MF.xf(Vector3(0, 0.23, -0.02)), MF.metal_mat(Color(0.2, 0.2, 0.2))])
		"broom":
			P.append([MF.cyl_mesh(0.014, 0.014, 1.35, 6), MF.xf(Vector3(0, -0.4, 0)), wood])
			P.append([MF.box_mesh(Vector3(0.28, 0.26, 0.06)), MF.xf(Vector3(0, -1.15, 0)), MF.mat(Color(0.72, 0.6, 0.35), 1.0)])
		"pen":
			P.append([MF.cyl_mesh(0.004, 0.003, 0.14, 5), MF.xf(Vector3(0, 0.02, -0.04), Vector3(-0.6, 0, 0)), MF.mat(Color(0.1, 0.08, 0.06), 0.4)])
		"cup":
			# xícara de ágata com alça e café
			var enamel := MF.mat(Color(0.82, 0.84, 0.8), 0.35)
			P.append([MF.cyl_mesh(0.036, 0.03, 0.07, 12), MF.xf(Vector3(0, 0.0, -0.035)), enamel])
			P.append([MF.cyl_mesh(0.032, 0.032, 0.004, 12), MF.xf(Vector3(0, 0.03, -0.035)), MF.mat(Color(0.16, 0.08, 0.04), 0.15)])
			P.append([MF.cyl_mesh(0.0045, 0.0045, 0.045, 6), MF.xf(Vector3(0, 0.0, 0.0), Vector3(0, 0, 0)), enamel])
		"cigarette":
			# cigarro de palha entre os dedos, com a brasa acesa
			P.append([MF.cyl_mesh(0.0042, 0.0042, 0.07, 6), MF.xf(Vector3(0.0, 0.006, -0.085), Vector3(PI / 2, 0, 0)), MF.mat(Color(0.86, 0.8, 0.62), 0.9)])
			var ember := MF.mat(Color(1.0, 0.35, 0.08), 0.6, 0.0, "ember")
			ember.emission_enabled = true
			ember.emission = Color(1.0, 0.3, 0.05)
			ember.emission_energy_multiplier = 3.0
			P.append([MF.cyl_mesh(0.0044, 0.0044, 0.006, 6), MF.xf(Vector3(0.0, 0.006, -0.122), Vector3(PI / 2, 0, 0)), ember])
		"pipe":
			P.append([MF.cyl_mesh(0.014, 0.012, 0.035, 8), MF.xf(Vector3(0, 0.02, -0.03)), MF.mat(Color(0.32, 0.18, 0.08), 0.5)])
			P.append([MF.cyl_mesh(0.0035, 0.004, 0.1, 6), MF.xf(Vector3(0.0, 0.006, -0.08), Vector3(PI / 2, 0, 0)), MF.mat(Color(0.08, 0.06, 0.05), 0.3)])
		"bottle":
			var glass := MF.mat(Color(0.22, 0.32, 0.16, 1.0), 0.05, 0.1, "glass")
			P.append([MF.cyl_mesh(0.03, 0.03, 0.17, 10), MF.xf(Vector3(0, -0.02, -0.035)), glass])
			P.append([MF.cyl_mesh(0.011, 0.014, 0.07, 8), MF.xf(Vector3(0, 0.1, -0.035)), glass])
			P.append([MF.cyl_mesh(0.012, 0.012, 0.015, 8), MF.xf(Vector3(0, 0.14, -0.035)), MF.mat(Color(0.55, 0.42, 0.28), 0.8)])
		"letters":
			for i in 4:
				P.append([MF.box_mesh(Vector3(0.1, 0.004, 0.06)), MF.xf(Vector3(0.002 * i, -0.01 - i * 0.005, -0.04), Vector3(0, 0.1 * i, 0)), paper])
	return MF.merge(P)
