class_name Birds
extends Node3D
## Urubus planando em círculos no céu (ambientação).

var birds: Array[Node3D] = []
var data: Array = []
var _t := 0.0


func build() -> void:
	var mat := MF.mat(Color(0.08, 0.07, 0.07), 0.9)
	for i in 7:
		var b := Node3D.new()
		add_child(b)
		MF.add_box(b, Vector3(0.25, 0.18, 0.8), Vector3.ZERO, mat)
		MF.add_sphere(b, 0.09, Vector3(0, 0.05, -0.45), MF.mat(Color(0.55, 0.2, 0.15)))
		for s in [-1, 1]:
			var w := Node3D.new()
			w.position = Vector3(s * 0.12, 0, 0)
			w.name = "W%d" % s
			b.add_child(w)
			MF.add_box(w, Vector3(1.0, 0.03, 0.45), Vector3(s * 0.5, 0, 0), mat)
			MF.add_box(w, Vector3(0.5, 0.025, 0.3), Vector3(s * 1.2, 0.05, 0.05), mat, Vector3(0, 0, s * 0.15))
		birds.append(b)
		var center := Vector3(randf_range(-500, 500), 0, randf_range(-500, 500))
		data.append({"c": center, "r": randf_range(25, 60), "h": randf_range(70, 110), "a": randf() * TAU, "s": randf_range(0.12, 0.22)})


func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d()
	for i in birds.size():
		var d: Dictionary = data[i]
		d.a += delta * d.s
		var c: Vector3 = d.c
		if cam and c.distance_to(cam.global_position) > 700.0:
			d.c = cam.global_position + Vector3(randf_range(-300, 300), 0, randf_range(-300, 300))
		var p := c + Vector3(cos(d.a) * d.r, 0, sin(d.a) * d.r)
		var gy := 0.0
		if Game.terrain:
			gy = Game.terrain.get_height(c.x, c.z)
		p.y = gy + d.h + sin(_t * 0.2 + i) * 4.0
		var b := birds[i]
		var tangent := Vector3(-sin(d.a), 0, cos(d.a))
		b.global_position = p
		b.look_at(p + tangent, Vector3.UP)
		b.rotation.z = 0.25
		var flap := sin(_t * 2.0 + i) * 0.08
		for s in [-1, 1]:
			var w: Node3D = b.get_node("W%d" % s)
			w.rotation.z = s * flap
