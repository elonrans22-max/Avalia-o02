extends Node3D
## Visualizador de personagens e cavalos (para testar modelos e animações).
## Uso: godot --path . res://scenes/preview.tscn -- [opções]
##   --what=human|horse|lineup   --state=idle|walk|aim|ride|cower
##   --speed=M/S  --holding=0|1|2  --pitch=RAD  --t=SEGUNDOS  --death=1
##   --cam=yaw,altura,distancia,alvo_y  --out=arquivo.png  --look=npc
## Sem --out, a janela fica aberta e a câmera gira com o mouse.

var args := {}
var models: Array[Node3D] = []
var cam: Camera3D
var cam_yaw := 0.6
var cam_h := 1.4
var cam_d := 3.2
var cam_ty := 1.0
var cam_tz := 0.0
var t_total := 2.0
var _t := 0.0
var _shot := false
var guns: Array = []
var _gun_done := {}
var wagon: WagonModel


## --set=age:0.9+beard_style:5+scar:1 muda campos do visual.
func _apply_set(lk: Dictionary) -> void:
	if not args.has("set"):
		return
	for kv in str(args["set"]).split("+"):
		var p2 := kv.split(":")
		lk[p2[0]] = float(p2[1]) if p2[1].contains(".") else int(p2[1])


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.6, 0.66)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.6, 0.58)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 6.0
	e.ssao_enabled = true
	if args.get("what", "") in ["guns", "cacti"]:
		# céu para os reflexos do metal (e para os cactos)
		var sky := Sky.new()
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = Color(0.35, 0.5, 0.75)
		sm.sky_horizon_color = Color(0.8, 0.72, 0.6)
		sm.ground_bottom_color = Color(0.3, 0.24, 0.18)
		sm.ground_horizon_color = Color(0.7, 0.6, 0.48)
		sky.sky_material = sm
		e.background_mode = Environment.BG_SKY
		e.sky = sky
		e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, float(args.get("sun", "2.5")), 0)
	sun.light_energy = 1.6
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 20.0
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.58, 0.47, 0.34)
	gm.roughness = 1.0
	ground.material_override = gm
	add_child(ground)
	cam = Camera3D.new()
	cam.fov = float(args.get("fov", "40"))
	add_child(cam)
	if args.has("cam"):
		var c: PackedStringArray = str(args["cam"]).split(",")
		cam_yaw = float(c[0])
		cam_h = float(c[1])
		cam_d = float(c[2])
		if c.size() > 3:
			cam_ty = float(c[3])
		if c.size() > 4:
			cam_tz = float(c[4])
	t_total = float(args.get("t", "2.0"))
	if args.has("eyediv"):
		HumanoidModel.EYE_DIV = float(args["eyediv"])
	var what: String = args.get("what", "human")
	if what == "lineup":
		var looks := _looks()
		for i in looks.size():
			var m := _human(looks[i])
			m.position = Vector3((float(i) - float(looks.size() - 1) * 0.5) * 0.85, 0, 0)
	elif what == "devil":
		var dd := DustDevil.new()
		dd.life = 60.0
		dd.move = false
		add_child(dd)
	elif what == "windmill":
		var w := Windmill.new()
		w.rust = 0.4
		add_child(w)
	elif what == "faces":
		# seis rostos lado a lado, sem chapéu
		for i in 6:
			if args.has("only") and int(args["only"]) != i:
				continue
			var lk: Dictionary = _looks()[[4, 1, 2, 4, 0, 5][i]].duplicate()
			lk["hat_style"] = 2
			lk["beard"] = i == 1
			lk["bandana"] = Color(0, 0, 0, 0)
			lk["face"] = i
			var hm := _human(lk)
			hm.position = Vector3.ZERO if args.has("only") else Vector3((float(i) - 2.5) * 0.55, 0, 0)
	elif what == "gest":
		# --what=gest --list=g0,g7@2.5,s11@0.7,... : pessoas lado a lado; gN gesto
		# em laço (parado no tempo T), sN animação de uma vez parada no tempo T
		var items: PackedStringArray = str(args.get("list", "g0,g1")).split(",")
		var gap := float(args.get("gap", "0.9"))
		for k in items.size():
			var lk: Dictionary = _looks()[int(args.get("lk", "4"))].duplicate()
			var hm := _human(lk)
			hm.position = Vector3((float(k) - float(items.size() - 1) * 0.5) * gap, 0, 0)
			hm.set_process(false)
			hm.set_meta("strip", true)
			if args.has("horse"):
				# --horse=1: cavalo selado sob cada pessoa (para montar/descer)
				var hz := HorseModel.new()
				hz.saddle = true
				add_child(hz)
				hz.position = hm.position - (HorseMesh.seat_point() - Vector3(0, 0.88, 0))
				hm.position.y = hz.position.y + HorseMesh.seat_point().y - 0.88
				hm.state = "ride"
			var it := items[k]
			var tv := it.split("@")
			var tt := float(tv[1]) if tv.size() > 1 else 0.5
			var kind := tv[0].substr(0, 1)
			var idx := int(tv[0].substr(1))
			if kind == "g":
				hm.gesture = idx
			for i in 30:
				hm.call("_update_params", 0.05)
				hm.tree.advance(0.05)
			if kind == "g":
				hm.call("_update_params", 0.0)
				hm.tree.advance(fposmod(tt, GestureRig.GEST_LEN[idx]))
			else:
				hm.play_shot(idx)
				var t2 := 0.0
				while t2 < tt - 0.001:
					var d := minf(0.05, tt - t2)
					hm.call("_update_params", d)
					hm.tree.advance(d)
					t2 += d
			hm.call("_post", 0.05)
	elif what == "expr":
		# --what=expr --list=neutral,happy,jaw:0.2+smile:1,... [--face=N]:
		# a mesma cabeça com expressões diferentes, lado a lado
		var items: PackedStringArray = str(args.get("list", "neutral,happy,sad,angry,fear,surprise")).split(",")
		var gap := float(args.get("gap", "0.3"))
		for i in items.size():
			var lk: Dictionary = _looks()[int(args.get("lk", "4"))].duplicate()
			lk["hat_style"] = 2
			lk["bandana"] = Color(0, 0, 0, 0)
			_apply_set(lk)
			var hm := _human(lk)
			hm.position = Vector3((float(i) - float(items.size() - 1) * 0.5) * gap, 0, 0)
			var it := items[i]
			if it.contains(":"):
				for kv in it.split("+"):
					var p2 := kv.split(":")
					hm.face_extra[p2[0]] = float(p2[1])
			else:
				hm.set_emotion(it, 1.0)
	elif what == "guns":
		# armas ampliadas, vistas de lado (cano para a esquerda)
		var rv := GunModel.create(GunModel.Kind.REVOLVER)
		rv.scale = Vector3.ONE * 5.0
		rv.position = Vector3(-0.15, 1.35, 0)
		rv.rotation.y = PI / 2
		add_child(rv)
		var rf := GunModel.create(GunModel.Kind.RIFLE)
		rf.scale = Vector3.ONE * 2.2
		rf.position = Vector3(0.05, 0.55, 0)
		rf.rotation.y = PI / 2
		add_child(rf)
		guns = [rv, rf]
	elif what == "wagon":
		wagon = WagonModel.new()
		wagon.covered = args.get("covered", "1") == "1"
		wagon.driver_look = _looks()[int(args.get("look", "1"))]
		add_child(wagon)
	elif what == "horse":
		var h := HorseModel.new()
		h.saddle = args.get("saddle", "1") == "1"
		h.harness = args.get("harness", "0") == "1"
		if args.has("coat"):
			var cc: PackedStringArray = str(args["coat"]).split(",")
			if cc.size() >= 3:
				h.coat = Color(float(cc[0]), float(cc[1]), float(cc[2]))
			else:
				h.set_coat(cc[0])
		if args.has("mane"):
			var mc: PackedStringArray = str(args["mane"]).split(",")
			h.mane_color = Color(float(mc[0]), float(mc[1]), float(mc[2]))
		add_child(h)
		models.append(h)
		if args.get("rider", "0") == "1":
			var m := _human(_looks()[0])
			m.state = "ride"
			m.set_meta("rider_of", h)
	elif what == "acts":
		# todas as atividades lado a lado, com cadeira, mesa ou balcão
		var only := int(args.get("only", "-1"))
		var wood := MF.mat(Color(0.35, 0.24, 0.15), 0.8)
		for a in HumanRig.ACT_COUNT:
			if only >= 0 and a != only:
				continue
			var m := _human(_looks()[a % 6])
			m.state = "act"
			m.activity = a
			m.set_meta("act", a)
			var col := a % 5
			var row := floori(a / 5.0)
			m.position = Vector3((col - 2) * 1.6, 0, row * 1.8) if only < 0 else Vector3.ZERO
			var seated := a in [HumanRig.Act.SIT, HumanRig.Act.EAT, HumanRig.Act.CARDS, HumanRig.Act.DRINK, HumanRig.Act.PRAY, HumanRig.Act.PIANO, HumanRig.Act.RECLINE, HumanRig.Act.DESK]
			if seated:
				MF.add_box(self, Vector3(0.44, 0.05, 0.44), m.position + Vector3(0, 0.455, 0.08), wood)
			if a in [HumanRig.Act.EAT, HumanRig.Act.CARDS, HumanRig.Act.DRINK, HumanRig.Act.PIANO, HumanRig.Act.DESK]:
				MF.add_box(self, Vector3(0.9, 0.05, 0.5), m.position + Vector3(0, 0.79, -0.62), wood)
			elif a in [HumanRig.Act.BAR, HumanRig.Act.WIPE]:
				MF.add_box(self, Vector3(0.9, 1.2, 0.5), m.position + Vector3(0, 0.6, -0.72), wood)
			elif a in [HumanRig.Act.WRITE, HumanRig.Act.COOK, HumanRig.Act.HAMMER]:
				MF.add_box(self, Vector3(0.9, 1.0 if a == HumanRig.Act.WRITE else 0.9, 0.5), m.position + Vector3(0, 0.5 if a == HumanRig.Act.WRITE else 0.45, -0.72), wood)
			elif a == HumanRig.Act.LIE:
				m.position.y = 0.5
				MF.add_box(self, Vector3(0.9, 0.5, 2.0), m.position + Vector3(0, -0.25, 0.3), wood)
	elif what == "tumbleweed":
		# --what=tumbleweed: os dois rolos de capim, lado a lado, num chão de terra
		MF.add_box(self, Vector3(6, 0.1, 6), Vector3(0, -0.05, 0), MF.mat(Color(0.66, 0.52, 0.36)))
		for k in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = Props._tumbleweed_mesh(4242 if k == 0 else 5151)
			mi.position = Vector3(-0.3 + k * 0.6, 0.19, 0)
			mi.rotation = Vector3(0.4 * k, 0.7 * k, 0)
			add_child(mi)
	elif what == "walls":
		# --what=walls: amostras de parede lado a lado (da esquerda p/ direita):
		# Pedra Seca crua e pintada, Águas Claras crua, creme e vermelho celeiro,
		# tábua e mata-junta, adobe de barro e caiado; telhado de tabuinhas em cima
		MF.add_box(self, Vector3(20, 0.1, 6), Vector3(0, -0.05, 1), MF.mat(Color(0.66, 0.52, 0.36)))
		var sm := func(mode: int, a: Color, b: Color, wth: float, paint := 0.0, pc := Color.WHITE) -> ShaderMaterial:
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/siding.gdshader")
			m.set_shader_parameter("mode", mode)
			m.set_shader_parameter("base_color", a)
			m.set_shader_parameter("alt_color", b)
			m.set_shader_parameter("weather", wth)
			m.set_shader_parameter("paint_amount", paint)
			m.set_shader_parameter("paint_color", pc)
			m.set_shader_parameter("board_w", 0.2)
			m.set_shader_parameter("noise_tex", MF.noise_tex())
			MF.wall_textures(m)
			return m
		var ad := func(col: Color, wash: float, decay: float) -> ShaderMaterial:
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/adobe.gdshader")
			m.set_shader_parameter("plaster", col)
			m.set_shader_parameter("whitewash", wash)
			m.set_shader_parameter("decay", decay)
			m.set_shader_parameter("ground_y", 0.0)
			MF.wall_textures(m)
			return m
		var ta := Color(0.6, 0.45, 0.3)
		var tb := Color(0.7, 0.55, 0.38)
		var mats: Array = [
			MF.wood_mat(Color(0.42, 0.33, 0.25), Color(0.58, 0.50, 0.42)),
			MF.wood_mat(Color(0.42, 0.33, 0.25), Color(0.55, 0.47, 0.38), 0, 0.85, Color(0.55, 0.2, 0.15)),
			sm.call(0, ta, tb, 0.55),
			sm.call(0, ta, tb, 0.7, 0.82, Color(0.84, 0.79, 0.66)),
			sm.call(0, ta, tb, 0.6, 0.8, Color(0.55, 0.22, 0.15)),
			sm.call(1, Color(0.46, 0.34, 0.23), Color(0.56, 0.43, 0.3), 0.75),
			ad.call(Color(0.7, 0.53, 0.37), 0.0, 0.55),
			ad.call(Color(0.72, 0.58, 0.42), 0.85, 0.4),
		]
		for k in mats.size():
			if args.has("notex"):  # comparação: sem as fotos
				mats[k] = (mats[k] as ShaderMaterial).duplicate()
				mats[k].set_shader_parameter("tex_on", 0.0)
			MF.add_box(self, Vector3(2.0, 3.0, 0.2), Vector3(-7.35 + k * 2.1, 1.5, 0), mats[k])
		MF.add_box(self, Vector3(16.8, 0.1, 2.2), Vector3(0, 3.6, -0.4), sm.call(3, Color(0.28, 0.23, 0.19), Color(0.42, 0.35, 0.29), 0.8), Vector3(0.45, 0, 0))
	elif what == "trees":
		# --what=trees: casca e folhas fotografadas (Island Tree 02, Poly Haven):
		# choupo e carvalho do vale, pinheiro, choupo do rio e árvore morta
		MF.add_mesh(self, TreeGen.broadleaf(0, 0), Vector3(-6, 0, 0), null)
		MF.add_mesh(self, TreeGen.broadleaf(1, 1), Vector3(0, 0, -2), null)
		MF.add_mesh(self, TreeGen.pine(0), Vector3(7, 0, -5), null)
		MF.add_mesh(self, MF.cottonwood_mesh(0), Vector3(6, 0, 4), null)
		MF.add_mesh(self, MF.dead_tree_mesh(1), Vector3(-2, 0, 5), null)
	elif what == "masonry":
		# --what=masonry: alvenaria de arenito (ambientCG): calçamento, fundação,
		# chaminé, degraus, bocal de poço e parede da cadeia
		MF.add_cyl(self, 4.5, 4.6, 0.12, Vector3(0, 0.06, 0), MF.masonry_mat(Color(1.0, 0.97, 0.92), 2.0, 0.45), Vector3.ZERO, 40)
		MF.add_box(self, Vector3(4.2, 0.5, 2.2), Vector3(-1.6, 0.25, -1.6), MF.masonry_mat(Color(0.92, 0.88, 0.84)))
		MF.add_box(self, Vector3(0.6, 2.2, 0.6), Vector3(-2.6, 1.6, -2.0), MF.masonry_mat(Color(0.92, 0.88, 0.84)))
		for i in 3:
			MF.add_box(self, Vector3(1.6, 0.25, 0.4), Vector3(1.4, 0.125 + i * 0.25, 1.4 - i * 0.4), MF.masonry_mat(Color(0.84, 0.8, 0.76)))
		MF.add_cyl(self, 1.15, 1.25, 0.85, Vector3(2.0, 0.42, -1.4), MF.masonry_mat(Color(0.9, 0.86, 0.82), 1.8), Vector3.ZERO, 20)
		MF.add_box(self, Vector3(3.0, 3.0, 0.2), Vector3(0.6, 1.5, -3.6), MF.masonry_mat(Color(0.78, 0.74, 0.7), 2.4, 0.1))
	elif what == "cows":
		# --what=cows --list=hereford:cow:0:1,angus:calf:1:0,... [--pose=stand|graze|moo|lie|walk|trot|dead|bloat]
		# [--gap=2.8]: gado lado a lado, de lado para a câmera (olhando para -X)
		var lst := str(args.get("list", "holstein:cow:0:0,holstein:bull:1:1,holstein:calf:0:0,hereford:cow:0:1,angus:cow:0:0,longhorn:cow:3:2")).split(",")
		var gap := float(args.get("gap", "2.8"))
		var pose := str(args.get("pose", "stand"))
		for k in lst.size():
			var f := lst[k].split(":")
			var cm := CowModel.new()
			cm.configure(f[0], f[1], int(f[2]), int(f[3]))
			cm.position = Vector3((k - (lst.size() - 1) * 0.5) * gap, 0, 0)
			cm.rotation.y = PI / 2.0
			add_child(cm)
			match pose:
				"graze":
					cm.graze = 1.0
				"moo":
					cm.moo(99.0)
				"lie":
					cm.lying = true
					cm.chewing = true
				"walk":
					cm.speed = 1.05
				"trot":
					cm.speed = 4.2
				"alert":
					cm.alert = 1.0
				"dead":
					cm.set_dead_pose(1.0, 0.0)
				"bloat":
					cm.set_dead_pose(1.0, 1.0)
	elif what == "grass":
		# --what=grass: capim do deserto (esquerda) e pasto verde (direita),
		# com uma vaca pisando o capim verde
		var r := RandomNumberGenerator.new()
		r.seed = 5
		var dry := MF.grass_blade_mat(true)
		var green := MF.grass_blade_mat(false)
		var sets := [[0, dry, Rect2(-7, -4, 6.5, 8), 110], [1, green, Rect2(0.5, -4, 6.5, 8), 420], [2, green, Rect2(0.5, -4, 6.5, 8), 90]]
		for gset: Array in sets:
			var xs: Array[Transform3D] = []
			var rc: Rect2 = gset[2]
			for i in int(gset[3]):
				var sc := r.randf_range(0.8, 1.5)
				xs.append(Transform3D(Basis.from_euler(Vector3(0, r.randf() * TAU, 0)).scaled(Vector3(sc, sc * r.randf_range(0.8, 1.3), sc)),
					Vector3(r.randf_range(rc.position.x, rc.end.x), 0, r.randf_range(rc.position.y, rc.end.y))))
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = MF.grass_blades_mesh(int(gset[0]), 0)
			mm.instance_count = xs.size()
			for k in xs.size():
				mm.set_instance_transform(k, xs[k])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = gset[1]
			add_child(mi)
		var cmg := CowModel.new()
		cmg.configure("holstein", "cow", 2, 0)
		cmg.position = Vector3(4.0, 0, 1.5)
		cmg.rotation.y = 0.4
		cmg.graze = 1.0
		add_child(cmg)
		var pu: Array[Vector4] = []
		for k in 12:
			pu.append(Vector4(4.0, 0.0, 1.5, 0.95) if k == 0 else Vector4(0, -999, 0, 0))
		for m in [dry, green]:
			m.set_shader_parameter("pushers", pu)
			m.set_shader_parameter("push_count", 1)
			m.set_shader_parameter("wind_strength", 0.3)
	elif what == "carrion":
		# --what=carrion --kind=fresh|opened|skeleton [--birds=N]: carniça com urubus
		var cs := CarrionSite.new()
		cs.kind = str(args.get("kind", "opened"))
		cs.always_on = true
		add_child(cs)
		cs.build(int(args.get("birds", "6")), 77)
		for v in cs.birds:
			if v.state == "soar":
				v._alt = 6.0
				v._r = 9.0
				v.start_soaring()
	elif what == "vultures":
		# --what=vultures [--gap=1.4]: urubus nas poses: pousado, comendo, briga,
		# ao sol, voo planado, batendo asa, pousando
		var poses: Array = str(args.get("poses", "perch,feed,mantle,sun,soar,flap,flare")).split(",")
		var gap2 := float(args.get("gap", "1.5"))
		for k in poses.size():
			var vm := VultureModel.new()
			vm.juvenile = k == 2
			vm.position = Vector3((k - (poses.size() - 1) * 0.5) * gap2, 0, 0)
			vm.rotation.y = PI / 2.0
			add_child(vm)
			match poses[k]:
				"feed":
					vm.feed = 1.0
				"mantle":
					vm.mantle = 1.0
					vm.hiss = 1.0
				"sun":
					vm.sun = 1.0
				"soar":
					vm.fly = 1.0
					vm.position.y = 0.9
				"flap":
					vm.fly = 1.0
					vm.flap = 1.0
					vm.position.y = 0.9
				"flare":
					vm.fly = 0.6
					vm.flare = 1.0
					vm.flap = 0.3
					vm.position.y = 0.3
	elif what == "rocks":
		# --what=rocks: pedregulhos (granito), pedras soltas (arenito gasto) e um
		# pedaço de mesa, sobre um chão de terra
		MF.add_box(self, Vector3(14, 0.1, 10), Vector3(0, -0.05, 0), MF.mat(Color(0.66, 0.52, 0.36)))
		for k in 3:
			MF.add_mesh(self, MF.rock_mesh(k * 20 + 3, 1.0, 0.75, 28), Vector3(-2.6 + k * 2.4, -0.15, 0), MF.rock_mat(3), Vector3(0, k * 1.3, 0), Vector3.ONE * (1.0 - 0.15 * k))
		for k in 3:
			MF.add_mesh(self, MF.rock_mesh(31 + k, 1.0, [0.6, 0.8, 0.5][k], 16), Vector3(-1.6 + k * 1.4, -0.05, 1.8), MF.rock_mat(2), Vector3(0, k * 2.0, 0), Vector3.ONE * 0.45)
		MF.add_mesh(self, MF.butte_mesh(5, 3.0, 9.0), Vector3(-9.0, -0.5, -8.0), MF.rock_mat(0))
	elif what == "cacti":
		# --what=cacti: saguaros (malha de perto e de longe), cactos-barril e
		# palmas, ao sol baixo da tarde
		sun.rotation = Vector3(-0.45, float(args.get("sun", "2.2")), 0)
		sun.light_color = Color(1.0, 0.84, 0.66)
		sun.light_energy = 1.8
		ground.mesh.size = Vector2(200, 200)
		gm.albedo_color = Color(0.66, 0.44, 0.3)
		for v in 4:
			MF.add_mesh(self, MF.cactus_mesh(v, 1), Vector3(-6.0 + v * 4.0, -0.2, -2.0 - (v % 2) * 3.0), null, Vector3(0, v * 1.1, 0), Vector3.ONE * 0.62)
		MF.add_mesh(self, MF.cactus_mesh(1, 0), Vector3(10.0, -0.2, -6.0), null, Vector3.ZERO, Vector3.ONE * 0.62)
		for k in 2:
			MF.add_mesh(self, MF.barrel_cactus_mesh(k), Vector3(-2.5 + k * 1.6, -0.04, 2.6), null, Vector3(0, k, 0), Vector3.ONE * 0.8)
			MF.add_mesh(self, MF.opuntia_mesh(k), Vector3(1.6 + k * 2.4, -0.04, 2.2), null, Vector3(0, k * 2.0, 0), Vector3.ONE * 0.8)
	elif what == "walkstrip":
		# --what=walkstrip [--speed=V --n=N --look=L]: N quadros de um ciclo de
		# passada lado a lado, vistos de lado; cada um avançado pela distância
		# percorrida, então o pé de apoio deve ficar parado no mesmo lugar.
		var v := float(args.get("speed", "1.5"))
		var nq := int(args.get("n", "8"))
		var cad := HumanRig.cadence(v)
		for k in nq:
			var m := _human(_looks()[int(args.get("look", "0"))])
			m.set_meta("strip", true)
			m.rotation.y = -PI / 2.0
			m.state = "walk"
			m.move_speed = v
			m.set_process(false)
			for i in 30:
				m.call("_update_params", 0.05)
				m.tree.advance(0.05)
			var f := float(k) / nq
			m.tree.advance(f / cad)
			m.position = Vector3(k * float(args.get("gap", "1.0")) + v * f / cad, 0, 0)
	elif what == "horsestrip":
		# --what=horsestrip --speed=V [--n=6 --gap=2.4]: N quadros de um ciclo
		# da andadura do cavalo lado a lado, para conferir a anca e a cauda.
		var v := float(args.get("speed", "16.5"))
		var nq := int(args.get("n", "6"))
		var cad := HorseRig.cadence(v)
		for k in nq:
			var h := HorseModel.new()
			h.saddle = args.get("saddle", "0") == "1"
			h.set_coat(str(args.get("coat", "castanho")))
			h.rotation.y = PI / 2.0
			h.position = Vector3(k * float(args.get("gap", "2.4")), 0, 0)
			add_child(h)
			h.speed = v
			h.set_process(false)
			for i in 30:
				h.call("_update_params", 0.05)
				h.tree.advance(0.05)
			h.tree.advance(float(k) / nq / cad)
	elif what == "horses":
		# --what=horses --coats=castanho,alazao,... [--gap=2.6]: cavalos de
		# lado, um ao lado do outro, para comparar as pelagens.
		var names: PackedStringArray = str(args.get("coats", "castanho,alazao,preto,tordilho")).split(",")
		var gap := float(args.get("gap", "2.6"))
		for k in names.size():
			var h := HorseModel.new()
			h.saddle = args.get("saddle", "0") == "1"
			h.set_coat(names[k])
			h.rotation.y = PI / 2.0
			h.position = Vector3(k * gap, 0, 0)
			add_child(h)
			models.append(h)
	else:
		_human(_looks()[int(args.get("look", "0"))])


## --gunact=cock|fire|reload: ações das armas para conferir as animações.
## O disparo acontece --firedt segundos antes da captura.
func _gun_actions() -> void:
	if guns.is_empty():
		return
	var act: String = args.get("gunact", "")
	for g: GunModel in guns:
		if act == "spent" and not _gun_done.has("s"):
			g.set_rounds(3)
		if act == "cock" and _t > 0.3 and not _gun_done.has("c"):
			g.cock()
		if act == "fire" and _t > 0.3 and not _gun_done.has("c"):
			g.cock()
		if act == "fire" and _t > t_total - float(args.get("firedt", "0.05")) and not _gun_done.has("f"):
			g.fire()
		if act == "reload":
			if _t > 0.2 and not _gun_done.has("r"):
				g.fire()
				g.fire()
			if _t > 0.4 and not _gun_done.has("rb"):
				g.reload_begin()
			if _t > t_total - 0.12 and not _gun_done.has("l"):
				g.load_round()
	if act == "spent":
		_gun_done["s"] = true
	if act == "cock" and _t > 0.3 or act == "fire" and _t > 0.3:
		_gun_done["c"] = true
	if act == "fire" and _t > t_total - float(args.get("firedt", "0.05")):
		_gun_done["f"] = true
	if act == "reload":
		if _t > 0.2:
			_gun_done["r"] = true
		if _t > 0.4:
			_gun_done["rb"] = true
		if _t > t_total - 0.12:
			_gun_done["l"] = true


func _looks() -> Array:
	return [
		{"skin": Color(0.78, 0.58, 0.44), "shirt": Color(0.68, 0.64, 0.56), "pants": Color(0.28, 0.25, 0.22), "coat": Color(0.34, 0.25, 0.17), "coat_style": 1, "hat_color": Color(0.22, 0.16, 0.11), "neckerchief": Color(0.45, 0.12, 0.08), "beard": true, "hair": Color(0.2, 0.14, 0.09), "show_rifle": true},
		{"coat": Color(0.3, 0.24, 0.18), "coat_style": 2, "hat_color": Color(0.55, 0.45, 0.32), "shirt": Color(0.75, 0.72, 0.62), "beard": true, "hair": Color(0.6, 0.58, 0.55), "skin": Color(0.8, 0.6, 0.46)},
		{"coat_style": 0, "dress": true, "pants": Color(0.35, 0.18, 0.15), "shirt": Color(0.8, 0.75, 0.68), "hat_style": 2, "hair": Color(0.12, 0.08, 0.05), "neckerchief": Color(0, 0, 0, 0)},
		{"coat_style": 0, "shirt": Color(0.55, 0.3, 0.25), "pants": Color(0.25, 0.28, 0.35), "hat_style": 0, "hat_color": Color(0.4, 0.3, 0.2), "bandana": Color(0.6, 0.1, 0.08), "skin": Color(0.6, 0.42, 0.3)},
		{"coat_style": 1, "coat": Color(0.1, 0.1, 0.1), "hat_style": 1, "hat_color": Color(0.08, 0.08, 0.08), "shirt": Color(0.9, 0.9, 0.88), "beard": false},
		{"coat_style": 0, "dress": true, "pants": Color(0.25, 0.3, 0.42), "shirt": Color(0.85, 0.82, 0.76), "hat_style": 4, "hat_color": Color(0.85, 0.82, 0.7), "neckerchief": Color(0, 0, 0, 0)},
	]


func _human(look: Dictionary) -> HumanoidModel:
	var m := HumanoidModel.new()
	if args.has("face"):
		m.face = int(args["face"])
	for k: String in look:
		m.set(k, look[k])
	if args.has("style"):
		m.idle_style = int(args["style"])
	add_child(m)
	models.append(m)
	return m


func _process(delta: float) -> void:
	_t += delta
	for m in models:
		if m is HumanoidModel:
			var h := m as HumanoidModel
			if h.has_meta("strip"):
				continue
			if h.has_meta("rider_of"):
				var horse: Node3D = h.get_meta("rider_of")
				var sp: Transform3D = (horse as HorseModel).saddle_point.global_transform
				h.global_position = sp.origin - Vector3(0, 0.88, 0)
				if args.has("dismount"):
					if h.state != "dismount":
						h.play_dismount()
						h.set_process(false)
						h.tree.advance(0.0)
						h.tree.advance(float(args["dismount"]))
					continue
				h.state = "ride"
				h.lean = clampf(float(args.get("speed", "0")) / 16.0, 0.0, 1.0)
			elif h.has_meta("act"):
				h.state = "act"
				h.activity = int(h.get_meta("act"))
			else:
				h.state = args.get("state", "idle")
				h.move_speed = float(args.get("speed", "0"))
				if args.has("act"):
					h.state = "act"
					h.activity = int(args["act"])
			h.aim_pitch = float(args.get("pitch", "0"))
			if args.has("holding"):
				h.set_holding(int(args["holding"]))
			h.reloading = args.get("reload", "0") == "1"
			if args.get("look", "") == "cam":
				h.look_target = cam.global_position
			if args.has("death") and _t > t_total - 1.6 and not h.dead:
				h.play_death(Vector3(0, 0, 1) if args["death"] == "1" else Vector3(0, 0, -1))
		elif m is HorseModel:
			(m as HorseModel).speed = float(args.get("speed", "0"))
			if args.has("death") and _t > t_total - 2.0:
				(m as HorseModel).play_death()
	if wagon:
		var tx := float(args.get("turn", "0"))
		wagon.pose(Vector3(0, 0, 2.0), Vector3(0, 0, 2.0 - WagonModel.WB), Vector3(tx, 0, 2.0 - WagonModel.WB - 2.35), Vector3(tx * 0.3, 0, -1).normalized(), float(args.get("speed", "0")), delta)
	_gun_actions()
	var tgt := Vector3(float(args.get("tx", "0")), cam_ty, cam_tz)
	if args.has("ortho"):
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = float(args["ortho"])
	if args.has("follow") and models.size() > 0:
		tgt += models[0].global_position * Vector3(1, 0, 1)
	if args.has("headcam") and models.size() > 0 and models[0] is HumanoidModel:
		# a câmera acompanha a cabeça (closes de expressões)
		var hd: Node3D = (models[0] as HumanoidModel).head
		if hd:
			tgt = hd.global_position + hd.global_transform.basis * Vector3(0, 0.07, -0.02)
	cam.position = tgt + Vector3(sin(cam_yaw) * cam_d, cam_h - cam_ty, -cos(cam_yaw) * cam_d)
	cam.look_at(tgt)
	if args.has("out") and _t >= t_total and not _shot:
		_shot = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args["out"])
		get_tree().quit()
	if not args.has("out") and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		cam_yaw += delta


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		cam_yaw += (event as InputEventMouseMotion).relative.x * 0.01
