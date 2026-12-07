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

	train = Train.new()
	train.name = "Train"
	add_child(train)
	train.build(terrain)
	train.station_bell = points.get("station_bell", Vector3(-61, 0, -174))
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
		elif a == "--mount":
			horse.global_position = player.global_position + Vector3(1, 0, 0)
			player.mount(horse)
		elif a == "--aim":
			player.force_aim = true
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
	if quit_after > 0.0:
		await get_tree().create_timer(quit_after).timeout
		if "--report" in args:
			var states := {}
			for n in get_tree().get_nodes_in_group("npcs"):
				var k: String = n.role + ":" + n.state
				states[k] = int(states.get(k, 0)) + 1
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


func _spawn_town_people() -> void:
	# o modelo olha para -Z; yaw PI = olhando para +Z (a rua, lado norte)
	var sheriff_look := {"coat": Color(0.3, 0.24, 0.18), "coat_style": 2, "hat_color": Color(0.55, 0.45, 0.32),
		"shirt": Color(0.75, 0.72, 0.62), "beard": true, "hair": Color(0.6, 0.58, 0.55), "skin": Color(0.8, 0.6, 0.46)}
	var s := _vendor("sheriff", "Xerife Rocha", "Falar com o Xerife Rocha", func(pl, np): missions.talk_sheriff(pl, np), sheriff_look)
	var star := MF.add_mesh(s.model.torso, MF.cyl_mesh(0.03, 0.03, 0.006, 6), Vector3(-0.088, 0.085, -0.152), MF.metal_mat(Color(0.9, 0.75, 0.35)), Vector3(PI / 2, 0, 0))
	star.name = "Star"
	_vendor("store", "Seu Joaquim", "Comprar e vender (Armazém)", func(_pl, _np): _open_store(),
		{"coat_style": 2, "coat": Color(0.25, 0.3, 0.25), "hat_style": 2, "shirt": Color(0.85, 0.82, 0.75), "beard": false, "hair": Color(0.3, 0.2, 0.1)})
	_vendor("gunsmith", "Dona Inês", "Loja de armas", func(_pl, _np): _open_gunsmith(),
		{"coat_style": 0, "dress": true, "pants": Color(0.35, 0.18, 0.15), "shirt": Color(0.8, 0.75, 0.68), "hat_style": 2, "hair": Color(0.12, 0.08, 0.05), "neckerchief": Color(0, 0, 0, 0)})
	_vendor("doctor", "Dr. Amaral", "Consultar o Dr. Amaral", func(_pl, _np): _open_doctor(),
		{"coat_style": 1, "coat": Color(0.1, 0.1, 0.1), "hat_style": 1, "hat_color": Color(0.08, 0.08, 0.08), "shirt": Color(0.9, 0.9, 0.88), "beard": true}, 0.0)
	_vendor("saloon_bar", "Lola", "Pedir uma bebida", func(_pl, _np): _open_bar(),
		{"dress": true, "pants": Color(0.55, 0.1, 0.12), "shirt": Color(0.7, 0.15, 0.18), "coat_style": 0, "hat_style": 2, "hair": Color(0.45, 0.15, 0.08), "neckerchief": Color(0.1, 0.1, 0.1)}, PI)
	# frequentadores do saloon
	var ins: Vector3 = points["saloon_inside"]
	for i in 3:
		var look := _random_look()
		var n := spawn_npc("civilian", ins + Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-3, 3)), look, "Freguês")
		n.waypoints = [ins + Vector3(-4, 0, 1), ins + Vector3(3, 0, -2), ins + Vector3(0, 0, -5)]
	# moradores andando pela cidade
	var dress_cols := [Color(0.45, 0.3, 0.45), Color(0.3, 0.4, 0.5), Color(0.55, 0.5, 0.35), Color(0.6, 0.3, 0.25)]
	for i in 16:
		var look := _random_look()
		if i % 4 == 0:
			look["dress"] = true
			look["pants"] = dress_cols[rng.randi() % dress_cols.size()]
			look["hat_style"] = 4
			look["beard"] = false
			look["coat_style"] = 0
		var wp: Vector3 = town.civ_waypoints[rng.randi() % town.civ_waypoints.size()]
		var n := spawn_npc("civilian", wp, look, "Morador")
		n.waypoints = town.civ_waypoints
		n._wait = rng.randf_range(0.0, 6.0)
	# ajudantes do xerife
	for i in 3:
		var look := _random_look()
		look["coat_style"] = 2
		look["hat_style"] = 0
		var wp2: Vector3 = town.civ_waypoints[rng.randi() % town.civ_waypoints.size()]
		var n := spawn_npc("lawman", wp2, look, "Ajudante do Xerife")
		n.waypoints = town.civ_waypoints
		n.model.set_holding(0)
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
	var coats := [Color(0.42, 0.24, 0.12), Color(0.18, 0.12, 0.08), Color(0.6, 0.42, 0.24), Color(0.55, 0.53, 0.5), Color(0.3, 0.17, 0.1), Color(0.75, 0.62, 0.42)]
	r.coat = coats[rng.randi() % coats.size()]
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
	Game.subtitle.emit("Elias Ventura", "Pedra Seca... dizem que o xerife paga bem por homens que sabem atirar.", 5.0)
