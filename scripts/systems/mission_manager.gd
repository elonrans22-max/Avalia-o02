class_name MissionManager
extends Node
## História e atividades.
## Protagonista: Felgron Alexandre, pistoleiro errante que chega a Pedra Seca.
##  0  Falar com o Xerife Rocha
##  1  Eliminar a Gangue Varga no acampamento
##  2  Abrir o baú da gangue
##  3  Voltar ao xerife
##  4  Duelo com Silas "Corvo" Mendonça na rua principal
##  5  Pegar um cartaz no quadro de procurados
##  6  Caçar o Bando do Lobo no mirante
##  7  Mundo livre: recompensas aleatórias, caça, emboscadas

var stage := 0
var world: Node
var gang: Array = []
var gang_total := 0
var duelist: NPC = null
var duel_phase := ""        # "", "wait", "draw", "done"
var _duel_timer := 0.0
var _npc_react := 0.0
var bounty_targets: Array = []
var bounty_reward := 0
var bounty_pos := Vector3.ZERO
var _ambush_t := 200.0
var _talking := false


func _ready() -> void:
	Game.missions = self


func get_stage() -> int:
	return stage


func set_stage(s: int) -> void:
	for n in gang:
		if is_instance_valid(n) and n.state != "dead":
			n.queue_free()
	gang.clear()
	stage = s
	_enter_stage()


func start() -> void:
	_enter_stage()


func _objective(t: String) -> void:
	Game.objective_changed.emit(t)


func _enter_stage() -> void:
	match stage:
		0:
			_objective("Fale com o Xerife Rocha em Pedra Seca")
		1:
			_objective("Cavalgue até o acampamento da Gangue Varga (leste)")
			_spawn_gang()
		2:
			_objective("Abra o baú da gangue")
		3:
			_objective("Volte ao Xerife Rocha")
		4:
			_objective("Encontre Silas \"Corvo\" Mendonça na rua principal")
			_spawn_duelist()
		5:
			_objective("Pegue um cartaz no quadro de procurados (em frente ao xerife)")
		6:
			_objective("Elimine o Bando do Lobo no mirante (noroeste)")
			_spawn_wolf_gang()
		7:
			_objective("Mundo livre — cartazes de recompensa, caça e exploração")


func objective_pos() -> Vector3:
	var pts: Dictionary = world.get("points")
	match stage:
		0, 3:
			return pts["sheriff"]
		1:
			return pts["camp"]
		2:
			return pts["camp_chest"]
		4:
			return pts["duel"]
		5:
			return pts["poster_board"]
		6:
			return pts["lookout"]
		7:
			if not bounty_targets.is_empty():
				return bounty_pos
	return Vector3.INF


# ------------------------------------------------------------ diálogos
func say(lines: Array) -> void:
	_talking = true
	for l in lines:
		var dur := clampf(String(l[1]).length() * 0.055, 2.2, 6.0)
		Game.subtitle.emit(l[0], l[1], dur)
		await get_tree().create_timer(dur + 0.25).timeout
	_talking = false


func talk_sheriff(_p: Node, _npc: NPC) -> void:
	if _talking:
		return
	if Game.wanted > 0:
		if Game.money >= Game.bounty:
			Game.add_money(-Game.bounty)
			await say([["Xerife Rocha", "Pagando a multa, é? Muito bem. Desta vez passa, forasteiro."]])
			Game.clear_wanted("Recompensa paga. Você não é mais procurado.")
		else:
			await say([["Xerife Rocha", "Você deve $%d à lei. Volte quando tiver o dinheiro — ou atrás das grades." % Game.bounty]])
		return
	match stage:
		0:
			await say([
				["Xerife Rocha", "Você deve ser o tal Alexandre. Dizem que atira rápido e fala pouco."],
				["Felgron Alexandre", "Dizem muita coisa por aí, xerife."],
				["Xerife Rocha", "A Gangue Varga assaltou a diligência do correio e matou dois dos meus homens."],
				["Xerife Rocha", "Estão acampados a leste, depois do rio. Oito homens, talvez mais."],
				["Xerife Rocha", "Traga paz a esta cidade e a recompensa é sua. Seu cavalo está no estábulo — assobie (H) que ele vem."],
			])
			set_stage(1)
		3:
			await say([
				["Xerife Rocha", "Os Varga... todos? Diabos, Alexandre. Pedra Seca te deve uma."],
				["Xerife Rocha", "Aqui estão os $150 prometidos."],
				["Xerife Rocha", "Mas cuidado: Silas \"Corvo\" Mendonça chegou na cidade. Era sócio dos Varga."],
				["Xerife Rocha", "Ele está esperando você na rua principal. Isso só termina de um jeito."],
			])
			Game.add_money(150)
			Game.add_honor(15)
			Sfx.play_2d("cash", -6.0)
			set_stage(4)
		_:
			var lines := [
				"Fique longe de encrenca, Alexandre. Ou melhor, vá atrás dela — longe daqui.",
				"O trem das cinco nunca chega às cinco.",
				"Tem cartazes de procurados no quadro aqui em frente. Dinheiro honesto, se você não morrer.",
				"Coiotes andam ousados à noite. Ande com a arma carregada.",
			]
			await say([["Xerife Rocha", lines[randi() % lines.size()]]])


func open_chest() -> void:
	if stage != 2:
		return
	Game.add_money(120)
	Game.ammo_reserve["revolver"] += 24
	Game.ammo_reserve["rifle"] += 16
	Sfx.play_2d("cash", -4.0)
	Game.notify.emit("Baú da gangue: $120 e munição")
	set_stage(3)


func take_poster() -> void:
	if stage == 5:
		await say([["Cartaz", "PROCURA-SE: \"LOBO\" Tavares e seu bando. Vistos no velho mirante a noroeste. $300 vivo ou morto."]])
		set_stage(6)
	elif stage >= 7:
		if not bounty_targets.is_empty():
			Game.notify.emit("Você já tem uma recompensa ativa.")
			return
		_random_bounty()
	else:
		Game.notify.emit("Os cartazes estão desbotados. Termine o que começou primeiro.")


# ------------------------------------------------------------ inimigos
func _spawn_gang() -> void:
	var spawns: Array = world.get("town").camp_spawns
	var names := ["Bento Varga", "Caio Varga", "Duda", "Zé Facão", "Rufino", "Tião Torto", "Mudinho", "Vigia"]
	for i in spawns.size():
		var n: NPC = world.call("spawn_bandit", spawns[i], names[i % names.size()], 2 if i == spawns.size() - 1 else 1)
		n.died.connect(_on_gang_died)
		gang.append(n)
	gang_total = gang.size()


func _spawn_wolf_gang() -> void:
	var c: Vector3 = world.get("points")["lookout"]
	var names := ["\"Lobo\" Tavares", "Bigode", "Pé-de-Pato", "Nico", "Sombra"]
	for i in names.size():
		var a := TAU * i / names.size()
		var p := c + Vector3(cos(a), 0, sin(a)) * randf_range(4.0, 10.0)
		p.y = Game.terrain.get_height(p.x, p.z) + 0.2
		var n: NPC = world.call("spawn_bandit", p, names[i], 1 if i > 0 else 2)
		if i == 0:
			n.health = 220.0
			n.accuracy = 0.6
			n.loot_money = 60
		n.died.connect(_on_gang_died)
		gang.append(n)
	gang_total = gang.size()


func _on_gang_died(_n: NPC) -> void:
	var alive := 0
	for g in gang:
		if is_instance_valid(g) and g.state != "dead":
			alive += 1
	if stage == 1:
		_objective("Elimine a Gangue Varga (%d/%d)" % [gang_total - alive, gang_total])
		if alive == 0:
			Game.notify.emit("A Gangue Varga foi eliminada!")
			Game.add_honor(10)
			set_stage(2)
	elif stage == 6:
		_objective("Elimine o Bando do Lobo (%d/%d)" % [gang_total - alive, gang_total])
		if alive == 0:
			Game.add_money(300)
			Game.add_honor(15)
			Sfx.play_2d("cash", -4.0)
			Game.notify.emit("Recompensa do Bando do Lobo: $300")
			say([["Felgron Alexandre", "Mais um bando a menos. O deserto não fica mais limpo... mas fica mais quieto."]])
			set_stage(7)
	elif stage == 7 and not bounty_targets.is_empty():
		var left := 0
		for b in bounty_targets:
			if is_instance_valid(b) and b.state != "dead":
				left += 1
		if left == 0:
			Game.add_money(bounty_reward)
			Game.add_honor(5)
			Sfx.play_2d("cash", -4.0)
			Game.notify.emit("Recompensa recebida: $%d" % bounty_reward)
			bounty_targets.clear()
			_objective("Mundo livre — cartazes de recompensa, caça e exploração")


func _random_bounty() -> void:
	var t: Terrain = Game.terrain
	var tries := 0
	var p := Vector3.ZERO
	while tries < 50:
		tries += 1
		var x := randf_range(-650, 650)
		var z := randf_range(-650, 650)
		if Vector2(x, z).length() < 250.0:
			continue
		var h := t.get_height(x, z)
		if h < Terrain.WATER_LEVEL + 1.0 or 1.0 - t.get_normal(x, z).y > 0.25:
			continue
		p = Vector3(x, h, z)
		break
	var outlaws := ["Jacó \"Mão Leve\"", "Irmãs Quintana", "Velho Bartolomeu", "Gringo Sem-Nome", "Dente-de-Ouro"]
	var who: String = outlaws[randi() % outlaws.size()]
	bounty_reward = randi_range(6, 14) * 10
	bounty_pos = p
	var count := randi_range(2, 4)
	for i in count:
		var sp := p + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
		sp.y = t.get_height(sp.x, sp.z) + 0.2
		var n: NPC = world.call("spawn_bandit", sp, who if i == 0 else "Capanga", 1)
		n.died.connect(_on_gang_died)
		bounty_targets.append(n)
	world.call("spawn_campfire", p + Vector3(2, 0, 2))
	_objective("Recompensa: %s — $%d (siga o marcador)" % [who, bounty_reward])
	Game.notify.emit("Novo cartaz: %s, $%d" % [who, bounty_reward])


# ------------------------------------------------------------ duelo
func _spawn_duelist() -> void:
	var c: Vector3 = world.get("points")["duel"]
	duelist = world.call("spawn_npc", "duelist", c + Vector3(9, 0, 0), {
		"coat": Color(0.08, 0.07, 0.07), "coat_style": 1, "hat_color": Color(0.05, 0.05, 0.05),
		"shirt": Color(0.5, 0.1, 0.08), "pants": Color(0.12, 0.11, 0.1), "beard": false,
		"neckerchief": Color(0.05, 0.05, 0.05), "skin": Color(0.72, 0.55, 0.42)}, "Silas \"Corvo\" Mendonça")
	duelist.state = "scripted"
	duelist.health = 60.0
	duelist.model.rotation.y = PI / 2
	duelist.face_yaw = PI / 2
	duel_phase = ""


var _count_t := 0.0


func _process(delta: float) -> void:
	if not Game.started:
		return
	_count_t -= delta
	if _count_t <= 0.0:
		_count_t = 0.5
		var c := 0
		for n in get_tree().get_nodes_in_group("npcs"):
			if n.state == "combat" and n.hostile:
				c += 1
		NPC.combat_count = c
	var p: Node3D = Game.player
	if p == null:
		return
	# acampamento: aviso de aproximação
	if stage == 1 and p.global_position.distance_to(world.get("points")["camp"]) < 120.0 and not Game.mission_flags.get("camp_warned", false):
		Game.mission_flags["camp_warned"] = true
		say([["Felgron Alexandre", "Fumaça de fogueira... são eles. Mire com o botão direito e use o Foco (Q)."]])
	# duelo
	if stage == 4 and duelist and is_instance_valid(duelist):
		if duel_phase == "" and p.global_position.distance_to(duelist.global_position) < 14.0 and not p.get("mounted"):
			_begin_duel()
		elif duel_phase == "wait":
			_duel_timer -= delta
			if _duel_timer <= 0.0:
				duel_phase = "draw"
				_npc_react = randf_range(0.55, 0.8)
				Sfx.play_2d("bell", 0.0)
				Game.set_slowmo("duel", 0.3)
				p.set("force_aim", true)
				if Game.hud:
					Game.hud.call("duel_text", "SAQUE!")
		elif duel_phase == "draw":
			_npc_react -= delta
			if _npc_react <= 0.0:
				_duel_lost()
	# emboscadas na estrada
	if stage >= 3 and p.get("mounted") and p.global_position.length() > 260.0 and Game.terrain.road_weight(p.global_position.x, p.global_position.z) > 0.3:
		_ambush_t -= delta
		if _ambush_t <= 0.0:
			_ambush_t = randf_range(180.0, 360.0)
			_ambush(p)


func _ambush(p: Node3D) -> void:
	var fwd: Vector3 = -p.global_transform.basis.z
	if p.get("horse"):
		fwd = -(p.get("horse") as Node3D).global_transform.basis.z
	var base := p.global_position + fwd * 55.0
	for i in randi_range(2, 3):
		var sp := base + Vector3(randf_range(-10, 10), 0, randf_range(-10, 10))
		sp.y = Game.terrain.get_height(sp.x, sp.z) + 0.2
		var n: NPC = world.call("spawn_bandit", sp, "Salteador", 1)
		n.state = "combat"
		n._alerted_t = 40.0
	say([["Salteador", "Desce do cavalo e passa a bolsa, forasteiro!"]])


func _begin_duel() -> void:
	duel_phase = "wait"
	var p: Node3D = Game.player
	var c: Vector3 = world.get("points")["duel"]
	p.call("teleport", c + Vector3(-9, 0.1, 0))
	duelist.global_position = c + Vector3(9, 0.1, 0)
	p.set("locked", true)
	p.set("yaw", PI / 2 * -1.0 + PI)  # olhar para +X
	p.set("yaw", -PI / 2)
	p.set("pitch", -0.05)
	duelist.state = "duel"
	duelist.model.rotation.y = PI / 2
	_duel_timer = randf_range(3.5, 6.5)
	Sfx.play_music("music_duel", -6.0)
	say([["Corvo", "Os Varga eram meus sócios, Alexandre. Você me deve um bocado."],
		["Corvo", "Quando o sino tocar... saque."]])
	if Game.hud:
		Game.hud.call("duel_text", "Espere o sino... (clique para sacar)")


func on_duel_fire() -> void:
	var p: Node3D = Game.player
	if stage != 4 or duelist == null:
		return
	if duel_phase == "wait":
		# sacou antes do sinal: desonra
		Game.add_honor(-10)
		if Game.hud:
			Game.hud.call("duel_text", "DESONRA! Você sacou antes do sinal.")
		duel_phase = "done"
		duelist.duel_draw_and_fire(p, true)
		_end_duel_state()
		return
	if duel_phase != "draw":
		return
	p.call("try_fire")
	await get_tree().process_frame
	if duelist.state == "dead":
		_duel_won()


func _duel_won() -> void:
	duel_phase = "done"
	_end_duel_state()
	Game.add_honor(12)
	Game.add_money(100)
	Sfx.play_2d("cash", -6.0)
	if Game.hud:
		Game.hud.call("duel_text", "")
	await say([["Felgron Alexandre", "Descanse, Corvo. Ninguém vai lembrar do seu nome."]])
	Game.notify.emit("Duelo vencido! +$100 (bolsa do Corvo)")
	set_stage(5)


func _duel_lost() -> void:
	duel_phase = "done"
	duelist.duel_draw_and_fire(Game.player, true)
	_end_duel_state()


func _end_duel_state() -> void:
	Game.set_slowmo("duel", 1.0)
	var p: Node3D = Game.player
	p.set("locked", false)
	p.set("force_aim", false)
	Sfx.play_music("music_theme", -14.0)
	Sfx.stop_music()


func on_player_respawn() -> void:
	if stage == 4:
		if duelist and is_instance_valid(duelist):
			duelist.queue_free()
		duelist = null
		_spawn_duelist()
		duel_phase = ""
		if Game.hud:
			Game.hud.call("duel_text", "")
	elif stage == 1 or stage == 6:
		# reaparecem para nova tentativa
		var alive := 0
		for g in gang:
			if is_instance_valid(g) and g.state != "dead":
				alive += 1
		if alive == 0:
			return
