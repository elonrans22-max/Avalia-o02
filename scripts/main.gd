extends Node3D
## Monta o mundo: terreno, céu, cidade, vegetação, trem, personagens e missões.

var terrain: Terrain
var town: TownBuilder
var props: Props
var sky: SkyCycle
var train: Train
var birds: Birds
var hud: HUD
var missions: MissionManager
var player: Player
var horse: Horse
var points := {}
var title_cam: Camera3D
var _title_t := 0.0
var _animal_t := 5.0
var _rider_t := 30.0
var rng := RandomNumberGenerator.new()

const SKINS := [Color(0.86, 0.68, 0.55), Color(0.78, 0.58, 0.44), Color(0.62, 0.44, 0.32), Color(0.45, 0.3, 0.22), Color(0.9, 0.74, 0.62)]
const CLOTH := [Color(0.6, 0.55, 0.45), Color(0.35, 0.3, 0.25), Color(0.55, 0.25, 0.18), Color(0.3, 0.35, 0.4), Color(0.7, 0.66, 0.58),
	Color(0.4, 0.42, 0.3), Color(0.22, 0.2, 0.18), Color(0.5, 0.4, 0.3)]


func _ready() -> void:
	rng.seed = 18990
	Game.world = self
	hud = HUD.new()
	add_child(hud)
	hud.show_loading("Carregando o Vale do Escorpião...")
	await get_tree().process_frame
	await get_tree().process_frame

	terrain = Terrain.new()
	terrain.name = "Terrain"
	add_child(terrain)
	Game.terrain = terrain
	terrain.generate()
	hud.show_loading("Esculpindo mesas e cânions...")
	await get_tree().process_frame
	terrain.build_meshes()

	sky = SkyCycle.new()
	sky.name = "Sky"
	add_child(sky)

	hud.show_loading("Erguendo a cidade de Pedra Seca...")
	await get_tree().process_frame
	town = TownBuilder.new()
	town.name = "Town"
	add_child(town)
	town.build(terrain)
	points = town.points

	hud.show_loading("Espalhando cactos, capim e poeira...")
	await get_tree().process_frame
	props = Props.new()
	props.name = "Props"
	add_child(props)
	props.build(terrain)
	hud.show_loading("Soltando o gado no pasto...")
	await get_tree().process_frame
	var ranching := Ranching.new()
	ranching.name = "Ranching"
	add_child(ranching)
	ranching.build(terrain, props.grass_mat)
	hud.show_loading("Urubus rondando a carniça...")
	await get_tree().process_frame
	CarrionSite.spawn_all(self, terrain)

	train = Train.new()
	train.name = "Train"
	add_child(train)
	train.build(terrain)
	train.station_bell = points.get("station_bell", Vector3(-61, 0, -174))
	weather = Weather.new()
	weather.name = "Weather"
	add_child(weather)
	birds = Birds.new()
	add_child(birds)
	birds.build()
	var bal := Ballistics.new()
	bal.name = "Ballistics"
	add_child(bal)
	var dlg := Dialogues.new()
	dlg.name = "Dialogues"
	add_child(dlg)

	hud.show_loading("Chamando os moradores...")
	await get_tree().process_frame
	_spawn_player()
	_spawn_town_people()
	_spawn_riders()
	_spawn_wagons()
	_spawn_interactables()
	# espera a física registrar o chão e põe cada morador no lugar da hora
	await get_tree().physics_frame
	await get_tree().physics_frame
	life.settle()
	_tune_lights()
	for i in 26:
		_spawn_random_animal(true)

	missions = MissionManager.new()
	missions.world = self
	add_child(missions)

	sky.apply_quality(Game.quality)
	for e in get_tree().get_nodes_in_group("ambient_emitters"):
		var n: String = e.get_meta("loop_name", "")
		if Sfx.streams.has(n):
			e.stream = Sfx.streams[n]
			e.play()

	# câmera da tela de título
	title_cam = Camera3D.new()
	title_cam.fov = 55.0
	title_cam.far = 6000.0
	add_child(title_cam)
	title_cam.current = true
	hud.prepare_map()
	hud.hide_loading()
	hud.show_title()
	Sfx.play_music("music_theme", -6.0)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_debug_args()


## Opções de linha de comando para testes:
##   godot -- --autostart [--intro] --time=18.5 --stage=1 --at=x,z,yaw --shot=user://shot.png --quit=8
func _debug_args() -> void:
	var args := OS.get_cmdline_user_args()
	var shot := ""
	var quit_after := -1.0
	for a in args:
		if a.begins_with("--time="):
			Game.time_of_day = float(a.substr(7))
			life.settle()
		elif a == "--autostart":
			start_game("--intro" in args)
		elif a.begins_with("--stage="):
			missions.set_stage(int(a.substr(8)))
		elif a.begins_with("--at="):
			var v := a.substr(5).split(",")
			var x := float(v[0])
			var z := float(v[1])
			player.teleport(Vector3(x, terrain.get_height(x, z) + 0.3, z))
			if v.size() > 2:
				player.yaw = deg_to_rad(float(v[2]))
			if v.size() > 3:
				player.pitch = deg_to_rad(float(v[3]))
		elif a.begins_with("--in="):
			# --in=lugar,dx,dz,yaw,pitch: dentro de um prédio (coordenadas locais)
			var v2 := a.substr(5).split(",")
			var pl: TownLife.Place = TownLife.places.get(v2[0])
			if pl:
				var lp := Vector3(float(v2[1]) if v2.size() > 1 else 0.0, 0.6, float(v2[2]) if v2.size() > 2 else -2.0)
				player.teleport(pl.root.to_global(lp))
				player.yaw = pl.root.global_rotation.y + (deg_to_rad(float(v2[3])) if v2.size() > 3 else 0.0)
				if v2.size() > 4:
					player.pitch = deg_to_rad(float(v2[4]))
		elif a.begins_with("--weather="):
			weather.force(a.substr(10))
		elif a == "--mount":
			horse.global_position = player.global_position + Vector3(1, 0, 0)
			player.mount(horse)
		elif a == "--aim":
			player.force_aim = true
		elif a == "--autowalk":
			Input.action_press("move_forward")
		elif a == "--autofire":
			var t := Timer.new()
			t.wait_time = 0.7
			t.autostart = true
			add_child(t)
			t.timeout.connect(func():
				if player.locked:
					missions.on_duel_fire()
				else:
					player.try_fire())
		elif a == "--talk":
			# dois moradores conversando na frente do jogador
			var fwd := Vector3(-sin(player.yaw), 0, -cos(player.yaw))
			var side := fwd.cross(Vector3.UP)
			var civ: Array[NPC] = []
			for n in get_tree().get_nodes_in_group("npcs"):
				if n.role == "civilian" and civ.size() < 2:
					civ.append(n as NPC)
			for i in civ.size():
				var q := player.global_position + fwd * 4.5 + side * (0.9 if i == 0 else -0.9)
				civ[i].global_position = Vector3(q.x, terrain.get_height(q.x, q.z) + 0.1, q.z)
			if civ.size() == 2:
				(get_node("Dialogues") as Dialogues)._start(civ[0], civ[1])
		elif a.begins_with("--train="):
			train.start_at(float(a.substr(8)))
		elif a == "--perf":
			# a cada 3 s: tempo de CPU por quadro (lógica e física), nós e
			# corpos físicos ativos
			var pt := Timer.new()
			pt.wait_time = 3.0
			pt.autostart = true
			add_child(pt)
			pt.timeout.connect(func() -> void:
				print("PERF fps=%d processo=%.2fms fisica=%.2fms nos=%d objetos=%d corpos_ativos=%d" % [
					Engine.get_frames_per_second(),
					Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
					Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
					Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
					Performance.get_monitor(Performance.OBJECT_COUNT),
					Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)]))
		elif a == "--watch-tumble":
			# a cada 2 s: velocidade, altura do chão e giro de cada rolo de capim
			var tw := Timer.new()
			tw.wait_time = 2.0
			tw.autostart = true
			add_child(tw)
			tw.timeout.connect(func() -> void:
				var out := ""
				for rb in props.tumbleweeds:
					var hv := Vector2(rb.linear_velocity.x, rb.linear_velocity.z).length()
					var h: float = rb.global_position.y - terrain.get_height(rb.global_position.x, rb.global_position.z)
					out += "[v=%.1f h=%.2f giro=%.1f] " % [hv, h, rb.angular_velocity.length()]
				print("TESTE rolos rajada=%.2f %s" % [Game.wind_gust, out]))
		elif a == "--watch-train":
			# a cada 2 s: fase, velocidade, regulador e o que está tocando
			var tt := Timer.new()
			tt.wait_time = 2.0
			tt.autostart = true
			add_child(tt)
			tt.timeout.connect(func() -> void:
				if train.running:
					print("TESTE trem fase=%d x=%.0f vel=%.1f regulador=%.2f baforadas=%d laço=%s %.0fdB trilho=%s %.0fdB" % [train.phase, train.x, train.speed, train._throttle, train._chuff_n, train._loop_name, train.loop_snd.volume_db, train.rail_snd.playing, train.rail_snd.volume_db]))
		elif a.begins_with("--camxf="):
			# câmera fixa para fotos: --camxf=x,y,z,alvo_x,alvo_y,alvo_z
			var cv := a.substr(8).split(",")
			var cam := Camera3D.new()
			cam.far = 3000.0
			cam.fov = 60.0
			add_child(cam)
			var from := Vector3(float(cv[0]), float(cv[1]), float(cv[2]))
			var to := Vector3(float(cv[3]), float(cv[4]), float(cv[5]))
			cam.look_at_from_position(from, to)
			var keep := func(): cam.make_current()
			var tk := Timer.new()
			tk.wait_time = 0.2
			tk.autostart = true
			add_child(tk)
			tk.timeout.connect(keep)
		elif a.begins_with("--quality="):
			Game.set_quality(int(a.substr(10)))
		elif a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--quit="):
			quit_after = float(a.substr(7))
		elif a.begins_with("--steal="):
			# teste: o batedor de carteiras rouba o jogador depois de S segundos
			get_tree().create_timer(float(a.substr(8))).timeout.connect(func() -> void:
				for n in get_tree().get_nodes_in_group("npcs"):
					if n is NPC and n.mind and n.mind.thief:
						n.set_hidden(false)
						n.teleport_to(player.global_position + Vector3(1.0, 0, 0))
						n.state = "idle"
						n.mind.call("_steal", player)
						print("TESTE roubo: dinheiro=", Game.money)
						var tick := Timer.new()
						tick.wait_time = 3.0
						tick.autostart = true
						add_child(tick)
						var who: Array[NPC] = []
						tick.timeout.connect(func() -> void:
							var law := ""
							for o in get_tree().get_nodes_in_group("npcs"):
								if o is NPC and o.state in ["chase", "escort"] and who.is_empty():
									who.append(o)
							if not who.is_empty() and is_instance_valid(who[0]):
								var o: NPC = who[0]
								var inside := ""
								var jp: Variant = TownLife.places.get("sheriff")
								if jp != null:
									var lp: Vector3 = (jp as TownLife.Place).root.to_local(o.global_position)
									var pw: float = (jp as TownLife.Place).w
									var pd: float = (jp as TownLife.Place).d
									inside = " dentro" if absf(lp.x) < pw * 0.5 and lp.z < 0.0 and lp.z > -pd else " fora"
								law = "%s (%s%s) a %.1f m" % [o.display_name, o.state, inside, o.global_position.distance_to(n.global_position)]
							var cell: Variant = TownLife.places.get("sheriff")
							var dj: float = n.global_position.distance_to((cell as TownLife.Place).door_out) if cell != null else -1.0
							print("TESTE ladrão=%s gesto=%d roubado=%d lei=%s porta_cadeia=%.0f m dinheiro=%d" % [n.state, n.model.gesture, n.mind.stolen, law, dj, Game.money]))
						break)
		elif a == "--watch-riders":
			# teste: fase de cada morador que vem a cavalo, a cada 3 s
			var wt := Timer.new()
			wt.wait_time = 3.0
			wt.autostart = true
			add_child(wt)
			wt.timeout.connect(func() -> void:
				var parts: Array[String] = []
				for c in get_children():
					if c is TownRider:
						var tr := c as TownRider
						parts.append("%s:%s npc=%s %s cavalo=(%.0f,%.0f)" % [tr.npc.display_name.split(" ")[0], TownRider.Phase.keys()[tr.phase], tr.npc.state, "oculto" if tr.npc.hidden else "", tr.horse.global_position.x, tr.horse.global_position.z])
				print("CAVALEIROS %s %s" % [Game.clock_text(), " | ".join(parts)]))
		elif a.begins_with("--bang="):
			# teste: um tiro de bandido a D m do jogador depois de S segundos (--bang=S[,D])
			var bv := a.substr(7).split(",")
			var bt := float(bv[0])
			var bdist := float(bv[1]) if bv.size() > 1 else 12.0
			get_tree().create_timer(bt).timeout.connect(func() -> void:
				var bp := player.global_position + Vector3(bdist, 0, 0)
				Game.gunshot.emit(bp, false)
				print("TESTE tiro em ", bp))
	if quit_after > 0.0:
		await get_tree().create_timer(quit_after).timeout
		if "--report" in args:
			var states := {}
			for n in get_tree().get_nodes_in_group("npcs"):
				var k: String = n.role + ":" + n.state
				states[k] = int(states.get(k, 0)) + 1
			print("RELATORIO sons: passos=%d madeira=%d tiros=%d" % [Sfx.stat_steps, Sfx.stat_wood, Sfx.stat_shots])
			print("RELATORIO vida=%.0f morto=%s dinheiro=%d estagio=%d npcs=%s animais=%d" % [player.health, player.dead, Game.money, missions.stage, states, get_tree().get_nodes_in_group("animals").size()])
			if "--report-riders" in args:
				for w in town.get_children():
					if w is Windmill:
						print("  catavento ", w.global_position)
			var rs: Array = []
			for r in get_tree().get_nodes_in_group("riders"):
				rs.append("(%.0f,%.0f v=%.1f)" % [r.global_position.x, r.global_position.z, r.speed])
				if "--report-riders" in args:
					print("  cavaleiro ", r.global_position, " cavalo ", r.horse.global_position, r.horse.is_visible_in_tree(), " homem ", r.human.global_position if r.human else Vector3.ZERO, " jogador ", player.global_position)
			if life:
				var lines: Array[String] = []
				for r in life.residents:
					var d := -1.0
					if r.slot:
						d = r.npc.global_position.distance_to(r.slot.pos)
					lines.append("%s[%s|%s%s d=%.1f]" % [r.name.split(" ")[0], r.target, r.npc.state, "|oculto" if r.hidden else "", d])
				print("RELATORIO moradores: ", ", ".join(lines))
			var cst := {}
			for cw in get_tree().get_nodes_in_group("cattle"):
				cst[cw.state] = int(cst.get(cw.state, 0)) + 1
			print("RELATORIO gado=%s" % [cst])
			var ust := {}
			for site in get_tree().get_nodes_in_group("carrion"):
				for vb in (site as CarrionSite).birds:
					ust[vb.state] = int(ust.get(vb.state, 0)) + 1
			print("RELATORIO urubus=%s" % [ust])
			print("RELATORIO clima=%s chuva=%.2f areia=%.2f fps=%d" % [Game.weather, Game.rain, Game.dust_storm, Engine.get_frames_per_second()])
			print("RELATORIO cavaleiros=%s conversas=%d trem: fase=%d x=%.1f v=%.1f redemoinhos=%d" % [rs, (get_node("Dialogues") as Dialogues)._talks.size(), train.phase, train.x, train.speed, props.devils.size()])
		if shot != "":
			var img := get_viewport().get_texture().get_image()
			img.save_png(shot)
			print("screenshot salvo: ", shot)
		Sfx.quit_game()


func respawn_point() -> Vector3:
	return points.get("respawn", Vector3.ZERO) + Vector3(0, 0.2, 0)


# ------------------------------------------------------------ jogador e cavalo
func _spawn_player() -> void:
	player = Player.new()
	player.name = "Player"
	add_child(player)
	Game.player = player
	player.teleport(points["spawn"] + Vector3(0, 0.3, 0))
	player.yaw = PI * 0.5
	horse = Horse.new()
	horse.name = "Horse"
	add_child(horse)
	horse.global_position = points["horse_spawn"] + Vector3(0, 0.3, 0)
	horse.rotation.y = PI * 0.5
	Game.horse = horse
	Game.has_rifle = false


# ------------------------------------------------------------ NPCs
func _random_look(rough := false) -> Dictionary:
	var hats := [0, 0, 0, 1, 3, 2] if not rough else [0, 0, 3, 0]
	return {
		"skin": SKINS[rng.randi() % SKINS.size()],
		"shirt": CLOTH[rng.randi() % CLOTH.size()],
		"pants": CLOTH[rng.randi() % CLOTH.size()].darkened(0.3),
		"coat": CLOTH[rng.randi() % CLOTH.size()].darkened(0.15),
		"coat_style": rng.randi() % 3,
		"hat_color": CLOTH[rng.randi() % CLOTH.size()].darkened(0.35),
		"hat_style": hats[rng.randi() % hats.size()],
		"beard": rng.randf() < 0.45,
		"hair": [Color(0.15, 0.1, 0.07), Color(0.35, 0.22, 0.12), Color(0.6, 0.55, 0.5), Color(0.08, 0.06, 0.05)][rng.randi() % 4],
		"neckerchief": [Color(0.6, 0.15, 0.1), Color(0.2, 0.25, 0.4), Color(0, 0, 0, 0)][rng.randi() % 3],
		"body_scale": rng.randf_range(0.94, 1.06),
	}


func spawn_npc(role: String, pos: Vector3, look: Dictionary, name_: String) -> NPC:
	var n := NPC.new()
	n.role = role
	n.display_name = name_
	n.setup(role, look)
	add_child(n)
	n.global_position = pos + Vector3(0, 0.2, 0)
	n.home = n.global_position
	return n


func spawn_bandit(pos: Vector3, name_: String, weapon_kind := 1) -> NPC:
	var look := _random_look(true)
	look["bandana"] = [Color(0.55, 0.1, 0.08), Color(0.15, 0.12, 0.1), Color(0.35, 0.3, 0.45)][rng.randi() % 3]
	look["coat"] = Color(0.3, 0.22, 0.15).lerp(Color(0.15, 0.12, 0.1), rng.randf())
	var n := NPC.new()
	n.role = "bandit"
	n.display_name = name_
	n.weapon_kind = weapon_kind
	n.loot_money = rng.randi_range(4, 22)
	look["show_rifle"] = weapon_kind == 2
	n.setup("bandit", look)
	add_child(n)
	n.global_position = pos + Vector3(0, 0.3, 0)
	n.home = n.global_position
	n.model.rotation.y = rng.randf() * TAU
	return n


func spawn_campfire(pos: Vector3) -> void:
	pos.y = terrain.get_height(pos.x, pos.z)
	town._campfire(pos)


func _vendor(key: String, name_: String, text: String, cb: Callable, look: Dictionary, yaw := PI) -> NPC:
	var p: Vector3 = points[key]
	var n := spawn_npc("vendor", p, look, name_)
	n.interact_text = text
	n.interact_cb = cb
	n.face_yaw = yaw
	n.model.rotation.y = yaw
	return n


var life: TownLife
var weather: Weather
var _vendors := {}


func _resident_vendor(nm: String, job: String, voice: String, home: String, sched: Array) -> void:
	var n: NPC = _vendors.get(nm)
	if n:
		n.waypoints = town.civ_waypoints
		life.add_resident(n, nm, job, voice, home, sched, true)


## Um ponto qualquer da rua de Pedra Seca (a agenda leva cada um ao seu lugar).
func _town_spot() -> Vector3:
	return town.civ_waypoints[rng.randi() % town.civ_waypoints.size()]


## k-ésimo palanque sem cavalo de enfeite por perto (para os que vêm a cavalo).
func _free_hitch(k: int) -> int:
	var tied := [Vector3(-58, 0, -7.5), Vector3(-46, 0, -7.5), Vector3(4, 0, -7.6), Vector3(-66, 0, 7.6), Vector3(26, 0, 7.6)]
	var free: Array[int] = []
	for i in town.hitch_spots.size():
		var hs: Vector3 = town.hitch_spots[i]
		var ok := true
		for t: Vector3 in tied:
			if absf(t.x - hs.x) < 3.5 and signf(t.z) == signf(hs.z):
				ok = false
		if ok:
			free.append(i)
	if free.is_empty():
		return k % town.hitch_spots.size()
	# espalha pela rua (um perto do saloon, outro do armazém...)
	var step := maxi(1, free.size() / 3)
	return free[(1 + k * step) % free.size()]


## Aparência fixa pelo nome (usa um gerador próprio: não mexe na semente
## do mundo, então o resto da cidade continua igual).
func _seeded_look(nm: String, fem: bool, dress_cols: Array) -> Dictionary:
	var keep := rng
	rng = RandomNumberGenerator.new()
	rng.seed = hash(nm)
	var lk := _look_for(fem, dress_cols)
	rng = keep
	return lk


func _look_for(fem: bool, dress_cols: Array) -> Dictionary:
	var look := _random_look()
	if fem:
		look["dress"] = true
		look["pants"] = dress_cols[rng.randi() % dress_cols.size()]
		look["hat_style"] = 4 if rng.randf() < 0.6 else 2
		look["beard"] = false
		look["coat_style"] = 0
	return look


func _spawn_town_people() -> void:
	# o modelo olha para -Z; yaw PI = olhando para +Z (a rua, lado norte)
	var sheriff_look := {"coat": Color(0.3, 0.24, 0.18), "coat_style": 2, "hat_color": Color(0.55, 0.45, 0.32),
		"shirt": Color(0.75, 0.72, 0.62), "beard": true, "hair": Color(0.6, 0.58, 0.55), "skin": Color(0.8, 0.6, 0.46)}
	var s := _vendor("sheriff", "Xerife Rocha", "Falar com o Xerife Rocha", func(pl, np): missions.talk_sheriff(pl, np), sheriff_look)
	var star := MF.add_mesh(s.model.torso, MF.cyl_mesh(0.03, 0.03, 0.006, 6), Vector3(-0.088, 0.085, -0.152), MF.metal_mat(Color(0.9, 0.75, 0.35)), Vector3(PI / 2, 0, 0))
	star.name = "Star"
	_vendors["Seu Joaquim"] = _vendor("store", "Seu Joaquim", "Comprar e vender (Armazém)", func(_pl, _np): _open_store(),
		{"coat_style": 2, "coat": Color(0.25, 0.3, 0.25), "hat_style": 2, "shirt": Color(0.85, 0.82, 0.75), "beard": false, "hair": Color(0.3, 0.2, 0.1)})
	_vendors["Dona Inês"] = _vendor("gunsmith", "Dona Inês", "Loja de armas", func(_pl, _np): _open_gunsmith(),
		{"coat_style": 0, "dress": true, "pants": Color(0.35, 0.18, 0.15), "shirt": Color(0.8, 0.75, 0.68), "hat_style": 2, "hair": Color(0.12, 0.08, 0.05), "neckerchief": Color(0, 0, 0, 0)})
	_vendors["Dr. Amaral"] = _vendor("doctor", "Dr. Amaral", "Consultar o Dr. Amaral", func(_pl, _np): _open_doctor(),
		{"coat_style": 1, "coat": Color(0.1, 0.1, 0.1), "hat_style": 1, "hat_color": Color(0.08, 0.08, 0.08), "shirt": Color(0.9, 0.9, 0.88), "beard": true}, 0.0)
	_vendors["Lola"] = _vendor("saloon_bar", "Lola", "Pedir uma bebida", func(_pl, _np): _open_bar(),
		{"dress": true, "pants": Color(0.55, 0.1, 0.12), "shirt": Color(0.7, 0.15, 0.18), "coat_style": 0, "hat_style": 2, "hair": Color(0.45, 0.15, 0.08), "neckerchief": Color(0.1, 0.1, 0.1)}, PI)
	var dress_cols := [Color(0.45, 0.3, 0.45), Color(0.3, 0.4, 0.5), Color(0.55, 0.5, 0.35), Color(0.6, 0.3, 0.25)]
	# vida da cidade: cada morador de Pedra Seca tem nome, profissão, casa,
	# voz e agenda (ver TownLife)
	life = TownLife.new()
	life.name = "TownLife"
	life.bell_pos = points.get("church_bell", Vector3(0, 12, 40))
	add_child(life)
	# os comerciantes que já existiam também seguem uma rotina de trabalho
	life.add_resident(s, "Xerife Rocha", "xerife", "m1", "sheriff",
		[[0.0, "sheriff:desk"], [12.5, "boarding:eat"], [13.5, "sheriff:desk"]], true)
	_resident_vendor("Seu Joaquim", "comerciante", "m2", "house0", [[6.5, "general:clerk"], [20.0, "saloon:drink"], [21.5, "home"]])
	_resident_vendor("Dona Inês", "armeira", "f2", "house1", [[7.5, "guns:clerk"], [12.0, "boarding:eat"], [13.0, "guns:clerk"], [19.0, "church:visit"], [20.0, "home"]])
	_resident_vendor("Dr. Amaral", "médico", "m0", "house2", [[7.0, "doctor:nurse"], [20.0, "saloon:cards"], [22.5, "home"]])
	_resident_vendor("Lola", "barman", "f1", "hotel", [[3.5, "home"], [10.0, "saloon:bartender"]])
	# trabalhadores (nomes em inglês: a cidade cresceu com a ferrovia)
	var crew := [
		["Big Sam Porter", "cozinheiro", "m1", "house3", [[8.5, "saloon:cook"], [23.0, "home"]], false],
		["Jeremiah Cole", "pianista", "m0", "house2", [[2.5, "home"], [12.0, "boarding:eat"], [13.0, "saloon:pianist"]], false],
		["Daisy Moore", "garçonete", "f0", "boarding", [[2.0, "home"], [10.0, "saloon:waiter"]], true],
		["Walter Briggs", "barbeiro", "m3", "house4", [[7.0, "boarding:eat"], [8.0, "barber:barber"], [19.0, "saloon:drink"], [21.0, "home"]], false],
		["Eleanor Wright", "recepcionista", "f3", "house5", [[6.0, "hotel:desk"], [22.0, "home"]], true],
		["Molly Flynn", "arrumadeira", "f0", "house3", [[7.0, "hotel:maid"], [16.0, "street"], [19.0, "home"]], true],
		["Henry Lowell", "agente do correio", "m0", "house4", [[7.5, "post:clerk"], [18.0, "saloon:cards"], [22.0, "home"]], false],
		["Thomas Reed", "telegrafista", "m2", "house3", [[8.0, "post:telegraph"], [18.0, "street"], [20.0, "home"]], false],
		["Billy Kerr", "carteiro", "m0", "boarding", [[7.0, "boarding:eat"], [8.0, "post:mailman"], [12.0, "street"], [14.0, "post:mailman"], [18.0, "saloon:bar"], [22.0, "home"]], false],
		["Father Michael", "padre", "m1", "house5", [[6.0, "church:priest_pray"], [9.0, "church:priest"], [12.0, "boarding:eat"], [13.0, "church:priest_pray"], [17.0, "street"], [21.0, "home"]], false],
		["Charles Whitmore", "gerente do banco", "m2", "house6", [[8.5, "bank:manager"], [17.0, "saloon:cards"], [22.0, "home"]], false],
		["Ada Pierce", "caixa do banco", "f1", "boarding", [[7.5, "boarding:eat"], [8.5, "bank:teller"], [17.0, "street"], [19.0, "boarding:eat"], [20.5, "home"]], true],
		["Frank Dawson", "vigia", "m1", "house7", [[8.5, "bank:guard"], [17.0, "saloon:bar"], [23.0, "home"]], false],
		["Gus Hammond", "ferreiro", "m4", "house6", [[6.5, "smithy:smith"], [12.0, "saloon:eat"], [13.0, "smithy:smith"], [18.0, "saloon:bar"], [22.0, "home"]], false],
		["Otto Brandt", "armeiro", "m4", "house7", [[8.0, "guns:smith"], [19.0, "home"]], false],
		["Rosa Lima", "dona da pensão", "f2", "boarding", [[5.0, "boarding:cook"], [21.0, "home"]], true],
		["Clara Bell", "costureira", "f0", "house0", [[8.0, "tailor:tailor"], [18.0, "street"], [19.5, "home"]], true],
		["Edgar Finch", "editor", "m0", "house1", [[8.0, "newspaper:editor"], [19.0, "saloon:drink"], [21.0, "home"]], false],
		["Ned Finch", "tipógrafo", "m2", "house1", [[8.0, "newspaper:printer"], [18.0, "street"], [20.0, "home"]], false],
		["Mabel Grant", "comerciante", "f1", "house6", [[6.5, "grocery:clerk"], [19.0, "home"]], true],
		["Silas Crane", "agente funerário", "m2", "house7", [[8.0, "undertaker:smith"], [18.0, "church:visit"], [19.0, "home"]], false],
		["Rusty Malone", "preso", "m0", "sheriff", [[7.0, "sheriff:prisoner"], [22.0, "sheriff:prisoner_bed"]], false],
	]
	for c: Array in crew:
		var fem: bool = c[5]
		var lk := _look_for(fem, dress_cols)
		if c[1] == "preso":
			lk["hat_style"] = 0
			lk["coat_style"] = 0
			lk["shirt"] = Color(0.55, 0.5, 0.42)
		elif c[1] == "padre":
			lk["coat_style"] = 1
			lk["coat"] = Color(0.06, 0.06, 0.07)
			lk["hat_style"] = 1
			lk["hat_color"] = Color(0.05, 0.05, 0.05)
			lk["beard"] = false
		var n := spawn_npc("civilian", _town_spot(), lk, c[0])
		n.waypoints = town.civ_waypoints
		life.add_resident(n, c[0], c[1], c[2], c[3], c[4])
	# moradores: compras, igreja, almoço na pensão, rua à tarde e saloon à noite
	var folk := [
		["Martha Collins", "f0", "house1", [[7.0, "street"], [9.0, "shop"], [11.0, "church:visit"], [12.0, "boarding:eat"], [13.5, "street"], [16.0, "shop"], [18.0, "home"]]],
		["John Avery", "m0", "house1", [[6.5, "street"], [8.0, "smithy:customer"], [10.0, "street"], [12.0, "saloon:eat"], [14.0, "shop"], [17.0, "street"], [19.0, "saloon:cards"], [23.0, "home"]]],
		["Ruth Baker", "f1", "house2", [[8.0, "shop"], [10.0, "tailor:customer"], [12.0, "street"], [15.0, "shop"], [17.0, "church:pew"], [18.5, "home"]]],
		["Amos Tate", "m2", "house3", [[7.0, "boarding:eat"], [9.0, "street"], [11.0, "barber:chair"], [12.5, "street"], [16.0, "saloon:drink"], [20.0, "home"]]],
		["Hattie Simms", "f2", "house4", [[7.0, "church:pew"], [8.5, "shop"], [11.0, "street"], [13.0, "shop"], [16.0, "street"], [18.0, "home"]]],
		["Luke Barlow", "m1", "boarding", [[1.0, "home"], [8.0, "boarding:eat"], [9.0, "street"], [11.0, "shop"], [13.0, "saloon:eat"], [15.0, "street"], [18.0, "saloon:bar"]]],
		["Jake Morrow", "m0", "hotel", [[3.0, "home"], [11.0, "street"], [13.0, "saloon:cards"]]],
		["Pete Hollis", "m3", "house5", [[6.0, "street"], [8.0, "post:customer"], [9.0, "street"], [12.0, "boarding:eat"], [13.0, "shop"], [16.0, "barber:customer"], [17.0, "saloon:drink"], [22.0, "home"]]],
		["Nora Quinn", "f3", "house6", [[8.0, "street"], [9.5, "shop"], [12.0, "street"], [14.0, "hotel:customer"], [15.5, "shop"], [18.0, "home"]]],
		["Will Carver", "m4", "house7", [[0.0, "home"], [7.0, "street"], [9.0, "bank:customer"], [10.0, "street"], [12.0, "saloon:eat"], [13.5, "shop"], [17.0, "street"], [20.0, "saloon:cards"]]],
		["Abigail Shaw", "f1", "house0", [[8.0, "shop"], [10.0, "street"], [12.0, "boarding:eat"], [13.0, "doctor:patient"], [14.0, "street"], [16.0, "shop"], [19.0, "home"]]],
		["Caleb Rhodes", "m0", "hotel", [[8.0, "hotel:customer"], [9.0, "street"], [12.0, "saloon:eat"], [13.0, "shop"], [15.0, "street"], [18.0, "saloon:customer"], [22.0, "home"]]],
		["Emma Doyle", "f2", "house5", [[7.5, "church:pew"], [9.0, "shop"], [11.0, "street"], [14.0, "shop"], [17.0, "street"], [18.5, "home"]]],
		["Tom Pruitt", "m1", "house4", [[6.0, "street"], [10.0, "grocery:customer"], [11.0, "street"], [12.0, "saloon:eat"], [14.0, "street"], [18.0, "saloon:drink"], [23.5, "home"]]],
	]
	for f: Array in folk:
		var fem2: bool = str(f[1]).begins_with("f")
		var n := spawn_npc("civilian", _town_spot(), _look_for(fem2, dress_cols), f[0])
		n.waypoints = town.civ_waypoints
		n._wait = rng.randf_range(0.0, 6.0)
		life.add_resident(n, f[0], "", f[1], f[2], f[3])
	# gente nova na cidade: cavalariço, viajantes, vaqueiro, fazendeiro, um
	# jogador de pôquer e um batedor de carteiras (aparência fixa pelo nome)
	var extra := [
		["Hank Dobbs", "cavalariço", "m3", "boarding", [[5.5, "street"], [12.0, "saloon:eat"], [13.0, "street"], [19.0, "saloon:bar"], [22.0, "home"]], 3],
		["Mr. Ellis Graves", "viajante", "m4", "hotel", [[7.5, "hotel:customer"], [9.0, "street"], [11.0, "shop"], [12.5, "saloon:eat"], [14.0, "post:customer"], [15.0, "street"], [18.0, "saloon:drink"], [21.0, "home"]], 11],
		["Mrs. Lydia Graves", "viajante", "f3", "hotel", [[8.0, "hotel:customer"], [9.0, "shop"], [11.0, "church:visit"], [12.5, "boarding:eat"], [14.0, "tailor:customer"], [16.0, "street"], [18.5, "home"]], 17],
		["Dusty Reyes", "vaqueiro", "m4", "boarding", [[0.0, "away"], [6.5, "boarding:eat"], [7.5, "street"], [11.0, "smithy:customer"], [12.0, "street"], [17.0, "saloon:bar"], [23.0, "away"]], 23],
		["Amos Pickett", "fazendeiro", "m3", "house2", [[0.0, "away"], [7.0, "street"], [8.0, "grocery:customer"], [9.0, "general:customer"], [10.5, "street"], [12.0, "boarding:eat"], [13.0, "bank:customer"], [14.0, "street"], [16.5, "away"]], 29],
		["Wade Calloway", "rancheiro", "m1", "hotel", [[0.0, "away"], [9.5, "street"], [10.5, "post:customer"], [11.5, "saloon:drink"], [12.5, "saloon:eat"], [14.0, "bank:customer"], [15.0, "street"], [18.0, "saloon:cards"], [21.5, "away"]], 37],
		["Lucky Jim Sloane", "jogador", "m0", "hotel", [[4.0, "home"], [12.0, "barber:chair"], [13.0, "saloon:eat"], [14.0, "saloon:cards"]], 5],
		["Sly Pete Varga", "ladrão", "m2", "boarding", [[2.0, "home"], [9.0, "street"], [12.0, "saloon:eat"], [13.0, "street"], [19.0, "saloon:drink"]], 31],
	]
	var cw: Array = town.civ_waypoints
	var riders_free := 0
	for e: Array in extra:
		var fem3: bool = str(e[2]).begins_with("f")
		var lk3 := _seeded_look(e[0], fem3, dress_cols)
		match e[1]:
			"vaqueiro", "cavalariço", "rancheiro":
				lk3["hat_style"] = 0
				lk3["neckerchief"] = Color(0.6, 0.15, 0.1)
				lk3["coat_style"] = 0
			"fazendeiro":
				lk3["hat_style"] = 3
				lk3["coat_style"] = 0
				lk3["shirt"] = Color(0.55, 0.5, 0.42)
			"jogador":
				lk3["coat_style"] = 1
				lk3["coat"] = Color(0.12, 0.1, 0.12)
				lk3["hat_style"] = 1
				lk3["hat_color"] = Color(0.06, 0.06, 0.06)
			"viajante":
				lk3["coat_style"] = 1 if not fem3 else 0
				lk3["hat_style"] = 1 if not fem3 else 4
			"ladrão":
				lk3["hat_style"] = 2
				lk3["coat"] = Color(0.28, 0.24, 0.2)
		var n := spawn_npc("civilian", cw[int(e[5]) % cw.size()], lk3, e[0])
		n.waypoints = town.civ_waypoints
		var res := life.add_resident(n, e[0], e[1], e[2], e[3], e[4])
		# quem mora fora vem a cavalo e amarra o animal num palanque livre
		if str(e[4][0][1]) == "away" and riders_free < town.hitch_spots.size():
			var tr := TownRider.new()
			tr.name = "Montaria_" + str(e[0]).split(" ")[0]
			tr.npc = n
			tr.life = res
			tr.coat_seed = absi(hash(str(e[0]) + "cavalo"))
			var hs: Vector3 = town.hitch_spots[_free_hitch(riders_free)]
			riders_free += 1
			# o cavalo fica na rua, de frente para o palanque... de lado, como os outros
			tr.hitch = Vector3(hs.x, hs.y, hs.z + (0.9 if hs.z < 0.0 else -0.9))
			tr.yaw = PI * 0.5 + (PI if hs.z > 0.0 else 0.0)
			add_child(tr)
			res.mount = tr
		if e[1] == "ladrão":
			# ninguém sabe que ele é ladrão
			n.mind.thief = true
			n.mind.social = 0.9
			n.interact_text = "Conversar com Pete"
	# ajudantes do xerife (de dia na rua; o da noite anda com lampião)
	var deputies := [["Ajudante Cody Ward", [[0.0, "patrol"]]], ["Ajudante Jesse Hart", [[6.0, "patrol"], [22.0, "sheriff:customer"]]],
		["Vigia Abe Turner", [[0.0, "patrol"], [7.0, "home"], [19.0, "patrol"]]]]
	for i in deputies.size():
		var look := _random_look()
		look["coat_style"] = 2
		look["hat_style"] = 0
		var n := spawn_npc("lawman", _town_spot(), look, deputies[i][0])
		n.waypoints = town.civ_waypoints
		n.model.set_holding(0)
		life.add_resident(n, deputies[i][0], "ajudante do xerife", ["m0", "m1", "m2"][i], "house%d" % (i + 2), deputies[i][1])
	# moradores do vilarejo de Poço Fundo
	var vw: Array[Vector3] = town.village_waypoints
	if not vw.is_empty():
		var vmen := ["Velho Tobias", "Seu Bento", "Aldeão", "Lavrador", "Aldeão"]
		var vwomen := ["Dona Carmela", "Dona Ester", "Aldeã"]
		for i in 8:
			var look := _random_look(true)
			var fem := i % 3 == 1
			if fem:
				look["dress"] = true
				look["pants"] = dress_cols[rng.randi() % dress_cols.size()]
				look["hat_style"] = 4
				look["beard"] = false
				look["coat_style"] = 0
			else:
				look["coat_style"] = [0, 2, 0][rng.randi() % 3]
				look["hat_style"] = [3, 0, 3, 2][rng.randi() % 4]
			var nm: String = vwomen[floori(i / 3.0) % vwomen.size()] if fem else vmen[(i - floori(i / 3.0)) % vmen.size()]
			var vp: Vector3 = vw[rng.randi() % vw.size()]
			var n := spawn_npc("civilian", vp, look, nm)
			n.waypoints = vw
			n._wait = rng.randf_range(0.0, 8.0)
	# moradores de Águas Claras
	var aw: Array[Vector3] = town.valley_waypoints
	if not aw.is_empty():
		var amen := ["Seu Aurélio", "Tonico", "Morador", "Vaqueiro", "Seu Firmino", "Morador"]
		var awomen := ["Dona Zefa", "Dona Lúcia", "Moradora"]
		for i in 12:
			var look := _random_look()
			var fem := i % 3 == 2
			if fem:
				look["dress"] = true
				look["pants"] = dress_cols[rng.randi() % dress_cols.size()]
				look["hat_style"] = 4
				look["beard"] = false
				look["coat_style"] = 0
			var nm: String = awomen[floori(i / 3.0) % awomen.size()] if fem else amen[i % amen.size()]
			var ap: Vector3 = aw[rng.randi() % aw.size()]
			var n := spawn_npc("civilian", ap, look, nm)
			n.waypoints = aw
			n._wait = rng.randf_range(0.0, 8.0)
	# trabalhadores do rancho
	for i in 3:
		var rp: Vector3 = points["ranch"] + Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-6, 20))
		rp.y = terrain.get_height(rp.x, rp.z)
		var n := spawn_npc("civilian", rp, _random_look(), "Vaqueiro")
		var wps: Array[Vector3] = []
		for k in 5:
			var q: Vector3 = points["ranch"] + Vector3(rng.randf_range(-15, 25), 0, rng.randf_range(-10, 40))
			q.y = terrain.get_height(q.x, q.z)
			wps.append(q)
		# e também cuidam das plantações
		wps.append_array(town.crop_waypoints)
		n.waypoints = wps


func _spawn_interactables() -> void:
	var board := Interactable.new()
	board.text = "Ler cartazes de procurados"
	board.action = func(_p): missions.take_poster()
	add_child(board)
	board.global_position = points["poster_board"] + Vector3(0, 1.0, 0)
	var chest := Interactable.new()
	chest.text = "Abrir baú da gangue"
	chest.action = func(_p): missions.open_chest()
	chest.condition = func(): return missions.stage == 2
	add_child(chest)
	chest.global_position = points["camp_chest"] + Vector3(0, 0.5, 0)


func _spawn_random_animal(initial := false) -> void:
	var center := Vector3.ZERO if initial or player == null else player.global_position
	for tries in 20:
		var a := rng.randf() * TAU
		var d := rng.randf_range(120.0, 650.0) if initial else rng.randf_range(140.0, 260.0)
		var x := clampf(center.x + cos(a) * d, -740, 740)
		var z := clampf(center.z + sin(a) * d, -740, 740)
		if Vector2(x, z).length() < 160.0:
			continue
		var h := terrain.get_height(x, z)
		if h < Terrain.WATER_LEVEL + 0.5 or 1.0 - terrain.get_normal(x, z).y > 0.3:
			continue
		var sp := "coyote" if rng.randf() < 0.55 else "deer"
		var count := rng.randi_range(1, 3) if sp == "coyote" else rng.randi_range(1, 2)
		for k in count:
			var an := Animal.new()
			an.setup(sp)
			add_child(an)
			an.global_position = Vector3(x + rng.randf_range(-4, 4), h + 0.5, z + rng.randf_range(-4, 4))
		return


# ------------------------------------------------------------ serviços dos moradores
var _prayed_day := -1


## Menu de serviço conforme a profissão de quem o jogador chamou.
func job_menu(n: NPC, job: String) -> void:
	match job:
		"barbeiro":
			hud.open_menu("Barbearia — " + n.display_name, [
				["Corte de cabelo — $2", func(): _buy(2, func(): Game.add_honor(1), "Corte de cabelo")],
				["Barba feita na navalha — $1", func(): _buy(1, func(): player.focus = 100.0, "Barba (Foco cheio)")],
			])
		"recepcionista":
			hud.open_menu("Hotel Estrela — " + n.display_name, [
				["Quarto e uma noite de sono — $4 (acorda às 7h, saúde cheia)", func(): _buy(4, func(): _sleep_until(7.0), "Quarto de hotel")],
				["Banho quente — $1", func(): _buy(1, func(): player.health = minf(player.max_health, player.health + 25.0), "Banho")],
			])
		"dona da pensão", "garçonete", "cozinheiro":
			hud.open_menu("Refeição — " + n.display_name, [
				["Ensopado com pão de milho — $3 (recupera a saúde)", func(): _buy(3, func(): player.health = player.max_health, "Refeição")],
				["Café preto — $1 (enche o Foco)", func(): _buy(1, func(): player.focus = 100.0, "Café")],
				["Dormir na pensão — $2 (acorda às 6h)", func(): _buy(2, func(): _sleep_until(6.0), "Cama na pensão")],
			])
		"padre":
			hud.open_menu("Igreja — " + n.display_name, [
				["Rezar", func():
					if _prayed_day == Game.day:
						Game.notify.emit("Você já rezou hoje.")
					else:
						_prayed_day = Game.day
						Game.add_honor(2)
						Game.notify.emit("Você reza em silêncio. (+2 de honra)")
					hud.close_menu()],
				["Doar $5 para a igreja", func(): _buy(5, func(): Game.add_honor(3), "Doação")],
			])
		"agente do correio", "telegrafista", "carteiro":
			var news := ["O telégrafo de Fort Rocha diz: diligência assaltada perto do Cânion Vermelho.",
				"Telegrama da companhia: o pagamento da mina chega no trem de quinta.",
				"Chegou aviso do condado: recompensa dobrada pelos irmãos Calhoun.",
				"Carta sem remetente para 'o forasteiro de chapéu'. Diz só: 'cuidado com a estrada norte'."]
			hud.open_menu("Correio & Telégrafo", [
				["Ler os telegramas do dia — $1", func(): _buy(1, func(): Game.subtitle.emit("Telégrafo", news[rng.randi() % news.size()], 6.0), "Telegramas")],
			])
		"editor", "tipógrafo":
			var heads := ["O ECO DO DESERTO: 'Seca castiga os ranchos do vale'.", "O ECO DO DESERTO: 'Ferrovia promete nova estação em Águas Claras'.",
				"O ECO DO DESERTO: 'Xerife Rocha pede ajuda contra bandidos da estrada norte'."]
			hud.open_menu("O Eco do Deserto", [
				["Comprar o jornal — $1", func(): _buy(1, func(): Game.subtitle.emit("Jornal", heads[rng.randi() % heads.size()], 6.0), "Jornal")],
			])
		"ferreiro":
			hud.open_menu("Ferraria — " + n.display_name, [
				["Ferrar o cavalo — $3 (cavalo descansado)", func(): _buy(3, func():
					if horse and horse.get("stamina") != null:
						horse.set("stamina", 100.0), "Ferraduras novas")],
			])
		"caixa do banco", "gerente do banco":
			hud.open_menu("Banco de Pedra Seca", [
				["Ver o saldo", func():
					Game.notify.emit("Você carrega $%d. O banco agradece a preferência." % Game.money)
					hud.close_menu()],
			])
		"costureira":
			hud.open_menu("Alfaiataria — " + n.display_name, [
				["Escovar e remendar as roupas — $2", func(): _buy(2, func(): Game.add_honor(1), "Roupas remendadas")],
			])
		"cavalariço":
			hud.open_menu("Estrebaria — " + n.display_name, [
				["Escovar e alimentar o cavalo — $1 (cavalo descansado)", func(): _buy(1, func():
					if horse and horse.get("stamina") != null:
						horse.set("stamina", 100.0), "Cavalo escovado")],
			])
		"jogador":
			hud.open_menu("Pôquer com " + n.display_name, [
				["Jogar uma mão — aposta de $5", func():
					if Game.money < 5:
						Game.notify.emit("Dinheiro insuficiente.")
						return
					hud.close_menu()
					n.model.play_shot(GestureRig.Shot.NOD)
					if randf() < 0.42:
						Game.add_money(10)
						Sfx.play_2d("cash", -8.0)
						Game.notify.emit("Full house! Você ganhou $10.")
						n.model.set_emotion("angry", 1.0, 4.0)
					else:
						Game.add_money(-5)
						Game.notify.emit("%s mostra um flush. Você perdeu $5." % n.display_name)
						n.model.set_emotion("happy", 1.0, 4.0)
						n.model.laugh(1.5)],
			])
		"comerciante":
			if n.display_name == "Mabel Grant":
				hud.open_menu("Mercearia — Mabel Grant", [
					["Carne seca e biscoitos — $2 (+30 de saúde)", func(): _buy(2, func(): player.health = minf(player.max_health, player.health + 30.0), "Carne seca")],
					["Café em pó — $1 (enche o Foco)", func(): _buy(1, func(): player.focus = 100.0, "Café")],
				])


## Dorme até a hora pedida: o relógio avança e a cidade se reorganiza.
func _sleep_until(hr: float) -> void:
	if Game.time_of_day > hr:
		Game.day += 1
	Game.time_of_day = hr
	player.health = player.max_health
	if life:
		life.settle()
	Game.notify.emit("Você dormiu bem. Agora são %s." % Game.clock_text())


# ------------------------------------------------------------ lojas
func _open_store() -> void:
	var cp: int = int(Game.mission_flags.get("pelt_coyote", 0))
	var dp: int = int(Game.mission_flags.get("pelt_deer", 0))
	var pelt_value := cp * 6 + dp * 14
	hud.open_menu("Armazém Geral", [
		["Munição de revólver x12 — $5", func(): _buy(5, func(): Game.ammo_reserve["revolver"] += 12, "12 balas de revólver")],
		["Munição de rifle x10 — $8", func(): _buy(8, func(): Game.ammo_reserve["rifle"] += 10, "10 balas de rifle")],
		["Tônico do Dr. Amaral — $10  (tem %d)" % Game.tonics, func(): _buy(10, func(): Game.tonics += 1, "Tônico")],
		["Vender peles: %d coiote, %d cervo — $%d" % [cp, dp, pelt_value], func():
			if pelt_value <= 0:
				Game.notify.emit("Você não tem peles para vender.")
				return
			Game.add_money(pelt_value)
			Game.mission_flags["pelt_coyote"] = 0
			Game.mission_flags["pelt_deer"] = 0
			Game.pelts = 0
			Sfx.play_2d("cash", -6.0)
			Game.notify.emit("Peles vendidas por $%d" % pelt_value)
			hud.close_menu()],
	])


func _open_gunsmith() -> void:
	var opts := []
	if not Game.has_rifle:
		opts.append(["Rifle de Alavanca — $90", func(): _buy(90, func():
			Game.has_rifle = true
			Game.notify.emit("Rifle comprado! Tecla 2 para equipar."), "Rifle de Alavanca")])
	opts.append(["Munição de revólver x24 — $9", func(): _buy(9, func(): Game.ammo_reserve["revolver"] += 24, "24 balas de revólver")])
	opts.append(["Munição de rifle x20 — $15", func(): _buy(15, func(): Game.ammo_reserve["rifle"] += 20, "20 balas de rifle")])
	hud.open_menu("Armas & Munição — Dona Inês", opts)


func _open_doctor() -> void:
	hud.open_menu("Consultório do Dr. Amaral", [
		["Tratamento completo — $5", func(): _buy(5, func(): player.health = player.max_health, "Tratamento")],
		["Tônico — $12", func(): _buy(12, func(): Game.tonics += 1, "Tônico")],
	])


func _open_bar() -> void:
	var rumors := [
		"Dizem que a velha Mina Esperança ainda tem ouro... e fantasmas.",
		"O Rancho Monteiro perdeu três cavalos para os coiotes este mês.",
		"Um forasteiro de preto anda perguntando por você, querido.",
		"O trem traz o pagamento da mina toda semana. Os bandidos sabem disso.",
		"Se for beber, beba. Se for brigar, lá fora.",
	]
	hud.open_menu("Saloon O Escorpião — Lola", [
		["Dose de uísque — $2 (enche o Foco)", func(): _buy(2, func(): player.focus = 100.0, "Uísque")],
		["Ouvir boatos", func():
			Game.subtitle.emit("Lola", rumors[rng.randi() % rumors.size()], 5.0)
			hud.close_menu()],
	])


func _buy(price: int, give: Callable, what: String) -> void:
	if Game.money < price:
		Game.notify.emit("Dinheiro insuficiente.")
		return
	Game.add_money(-price)
	give.call()
	Sfx.play_2d("cash", -8.0)
	Game.notify.emit("Comprou: %s (-$%d)" % [what, price])
	hud.close_menu()


# ------------------------------------------------------------ laço principal
const RIDER_COUNT := 4
const RIDER_NAMES := ["Cavaleiro", "Vaqueiro", "Tropeiro", "Viajante"]


## Moradores a cavalo pela estrada principal, espaçados ao longo da rota.
func _spawn_riders() -> void:
	RiderNPC.build_route(terrain)
	var L := RiderNPC.total_len()
	for i in RIDER_COUNT:
		_spawn_rider(L * (float(i) + rng.randf_range(0.0, 0.4)) / RIDER_COUNT)


func _spawn_rider(at: float) -> void:
	var r := RiderNPC.new()
	var look := _random_look()
	var female := rng.randf() < 0.25
	if female:
		look["hat_style"] = 4
		look["beard"] = false
		look["coat_style"] = 0
	look["show_rifle"] = rng.randf() < 0.3
	r.look = look
	r.display_name = "Amazona" if female else RIDER_NAMES[rng.randi() % RIDER_NAMES.size()]
	r.coat_name = HorseModel.coat_from_seed(rng.randi())
	r.s = at
	add_child(r)


func _keep_riders() -> void:
	var alive := get_tree().get_nodes_in_group("riders").size()
	if alive >= RIDER_COUNT or player == null:
		return
	# nasce num ponto da rota longe da vista do jogador
	var L := RiderNPC.total_len()
	for k in 12:
		var at := rng.randf() * L
		if RiderNPC.sample(at).distance_to(player.global_position * Vector3(1, 0, 1)) > 130.0:
			_spawn_rider(at)
			return


const WAGON_COUNT := 2
const WAGON_NAMES := ["Carroceiro", "Mascate", "Colono", "Fretista"]
const WAGON_PAINTS := [Color(0.25, 0.38, 0.3), Color(0.27, 0.33, 0.45), Color(0.5, 0.2, 0.14), Color(0.42, 0.36, 0.26)]


## Carroças indo e voltando entre a cidade e o vilarejo de Poço Fundo.
func _spawn_wagons() -> void:
	WagonNPC.build_route()
	var L := WagonNPC.total_len()
	# uma chega à cidade logo no começo, a outra está do lado do vilarejo
	_spawn_wagon(L * 0.24, true)
	_spawn_wagon(L * 0.9, false)


func _spawn_wagon(at: float, covered: bool) -> void:
	var w := WagonNPC.new()
	var look := _random_look()
	look["coat_style"] = [0, 2][rng.randi() % 2]
	w.look = look
	w.covered = covered
	w.display_name = WAGON_NAMES[rng.randi() % WAGON_NAMES.size()]
	w.paint = WAGON_PAINTS[rng.randi() % WAGON_PAINTS.size()]
	var coats := [Color(0.42, 0.24, 0.12), Color(0.18, 0.12, 0.08), Color(0.55, 0.53, 0.5), Color(0.3, 0.17, 0.1), Color(0.5, 0.33, 0.18)]
	var c0: Color = coats[rng.randi() % coats.size()]
	# parelha parecida, mas não idêntica
	w.coats = [c0, c0.lerp(coats[rng.randi() % coats.size()], 0.3)]
	w.s = at
	add_child(w)


func _keep_wagons() -> void:
	if get_tree().get_nodes_in_group("wagons").size() >= WAGON_COUNT or player == null:
		return
	var L := WagonNPC.total_len()
	for k in 12:
		var at := rng.randf() * L
		if WagonNPC.sample(at).distance_to(player.global_position * Vector3(1, 0, 1)) > 160.0:
			_spawn_wagon(at, rng.randf() < 0.5)
			return


func _process(delta: float) -> void:
	if title_cam == null:
		return
	if not Game.started:
		_title_t += delta
		var a := _title_t * 0.05 + 0.6
		var c := Vector3(-10, terrain.town_height, 0)
		title_cam.global_position = c + Vector3(cos(a) * 95.0, 26.0 + sin(_title_t * 0.1) * 4.0, sin(a) * 95.0)
		title_cam.look_at(c + Vector3(0, 6, 0), Vector3.UP)
		if Input.is_action_just_pressed("start") or Input.is_action_just_pressed("interact"):
			start_game(true)
		return
	_rider_t -= delta
	if _rider_t <= 0.0:
		_rider_t = 30.0
		_keep_riders()
		_keep_wagons()
	# manter população de animais
	_animal_t -= delta
	if _animal_t <= 0.0:
		_animal_t = 20.0
		var near := 0
		for an in get_tree().get_nodes_in_group("animals"):
			if an.state != "dead" and an.global_position.distance_to(player.global_position) < 300.0:
				near += 1
		if near < 6:
			_spawn_random_animal(false)


## Começa o jogo. Com intro, passa antes a cinemática de chegada à cidade.
func start_game(intro := false) -> void:
	if Game.started:
		return
	Game.started = true
	title_cam.current = false
	hud.hide_title()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	Sfx.start_ambience()
	if intro:
		hud._set_game_hud(false)
		Sfx.play_music("music_theme", -12.0)
		var ic := IntroCinematic.new()
		ic.name = "Intro"
		add_child(ic)
		ic.start(self)
		ic.finished.connect(func() -> void:
			hud._set_game_hud(true)
			Sfx.stop_music()
			missions.start())
		return
	player.camera.current = true
	Sfx.stop_music()
	missions.start()
	Game.subtitle.emit("Felgron Alexandre", "Pedra Seca... dizem que o xerife paga bem por homens que sabem atirar.", 5.0)


## Desempenho: luzes pontuais somem suavemente com a distância (a GPU deixa
## de calcular as que estão longe) e as sombras delas acabam antes.
func _tune_lights() -> void:
	for n in find_children("*", "OmniLight3D", true, false):
		var l := n as OmniLight3D
		if l.distance_fade_enabled:
			continue
		var inside := l.is_in_group("interior_lights")
		l.distance_fade_enabled = true
		l.distance_fade_begin = 55.0 if inside else maxf(70.0, l.omni_range * 7.0)
		l.distance_fade_length = 15.0 if inside else 25.0
		l.distance_fade_shadow = 30.0
