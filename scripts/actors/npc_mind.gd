class_name NpcMind
extends RefCounted
## Comportamento de cada morador além da agenda (TownLife): personalidade,
## manias (fumar, café de manhã, tossir, bocejar, espreguiçar), como reage
## ao jogador (cumprimenta, levanta as mãos sob a mira, estranha quem encara,
## reclama do esbarrão), ao perigo (tiro, corpo no chão: susto, fuga ou
## corre chamar a lei) e comentários sobre o dia (chuva, calor, trem...).
## A personalidade sai do nome: o mesmo morador é sempre o mesmo.

const G := GestureRig.Gest
const S := GestureRig.Shot

## Último tiro ouvido na cidade (para "ouviu o tiroteio?")
static var last_shot_ms := -1000000
static var last_train_ms := -1000000
## Uma fala de cada vez na rua (evita todo mundo falando junto)
static var _street_ms := 0
static var _chat_cd := 25.0

var npc: NPC
var brave := 0.5          # 0 medroso .. 1 valente
var social := 0.5         # cumprimenta e puxa assunto
var temper := 0.5         # se irrita fácil
var smoker := false
var coffee := false
var thief := false        # batedor de carteira
var stolen := 0           # quanto tem do jogador no bolso
var hunted := false       # a lei está atrás dele
var arrested := false     # preso: não conversa, não cumprimenta, mãos nas costas

var _habit_t := 0.0
var _gest_t := 0.0
var _greet_cd := 0.0
var _react_cd := 0.0
var _aim_t := 0.0
var _hands_up := false
var _stare_t := 0.0
var _gun_seen := false
var _bump_cd := 0.0
var _steal_cd := 60.0
var _stolen_t := 0.0
var _seek: NPC = null
var _danger := Vector3.ZERO


func _init(n: NPC) -> void:
	npc = n
	var h := absi(hash(n.display_name + "#mind"))
	brave = float(h % 97) / 96.0
	social = float((h / 97) % 89) / 88.0
	temper = float((h / 8633) % 83) / 82.0
	smoker = (h / 7) % 3 == 0
	coffee = (h / 11) % 2 == 0
	if n.role == "lawman":
		brave = maxf(brave, 0.8)
	_habit_t = 6.0 + float(h % 40)


func busy() -> bool:
	var m := npc.model
	return m == null or m.talking > 0.0 or m.shot_playing()


static func _street_free(gap := 2.5) -> bool:
	return Time.get_ticks_msec() - _street_ms > int(gap * 1000.0)


## Fala uma linha gravada desta categoria ("react_aim" -> react_aim_N).
func say(cat: String, force := false) -> float:
	if not force and (busy() or not _street_free()):
		return 0.0
	var ids := Voices.ids(cat)
	if ids.is_empty():
		return 0.0
	_street_ms = Time.get_ticks_msec()
	var id: String = ids[randi() % ids.size()]
	return Voices.speak(npc, npc.display_name, id, Dialogues.voice_of(npc), Voices._pitch_of(npc))


## Gesto em laço por um tempo (some sozinho).
func gesture(g: int, dur: float) -> void:
	if npc.model == null:
		return
	npc.model.gesture = g
	_gest_t = dur


func shot(s: int) -> void:
	if npc.model and not npc.model.shot_playing():
		npc.model.play_shot(s)


# ------------------------------------------------------------ a cada quadro
func tick(dt: float) -> void:
	var m := npc.model
	if m == null or npc.hidden or npc.state in ["dead", "duel", "scripted", "combat"]:
		return
	_react_cd -= dt
	_greet_cd -= dt
	_bump_cd -= dt
	_steal_cd -= dt
	if _gest_t > 0.0:
		_gest_t -= dt
		if _gest_t <= 0.0:
			m.gesture = -1
			_hands_up = false
	if stolen > 0:
		_stolen_t -= dt
		if _stolen_t <= 0.0:
			stolen = 0
	var p := Game.player as Node3D
	if p == null or bool(p.get("cinematic")):
		return
	var d2 := p.global_position.distance_squared_to(npc.global_position)
	if d2 > 1600.0:
		return
	if npc.state == "seek" or arrested:
		return
	if npc.role in ["civilian", "vendor"] and not npc.hostile:
		_react_player(dt, p, d2)
	if d2 < 900.0:
		_habits(dt)
		_chatter(dt, d2)


func _react_player(dt: float, p: Node3D, d2: float) -> void:
	var m := npc.model
	var mounted := bool(p.get("mounted"))
	# ---- sob a mira: mãos ao alto, medo, e foge se durar
	var aimed := false
	if bool(p.get("aiming")) and Game.camera and d2 < 900.0:
		var cam := Game.camera
		var f := -cam.global_basis.z
		var v := npc.global_position + Vector3(0, 1.3, 0) - cam.global_position
		var t := v.dot(f)
		aimed = t > 0.0 and (v - f * t).length() < 0.55 + t * 0.012
	if aimed:
		_aim_t += dt
		if _aim_t > 0.35 and not _hands_up:
			_hands_up = true
			if npc.state != "act":
				gesture(G.HANDS_UP, 30.0)
			m.set_emotion("fear", 1.0, 5.0)
			say("react_aim", true)
		if _hands_up:
			_gest_t = maxf(_gest_t, 1.0)
		if _aim_t > 4.0 + brave * 5.0 and npc.state in ["idle", "wander", "talk", "route"]:
			_aim_t = 0.0
			gesture(-1, 0.0)
			npc._start_flee(p.global_position)
		return
	elif _aim_t > 0.0:
		_aim_t = maxf(0.0, _aim_t - dt * 2.0)
		if _hands_up and _aim_t < 0.2:
			_hands_up = false
			_gest_t = 0.4
	# ---- arma na mão por perto
	var pm: Variant = p.get("model")
	var gun_out := pm is HumanoidModel and (pm as HumanoidModel).holding > 0 and not mounted
	if gun_out and d2 < 49.0:
		if not _gun_seen and _react_cd <= 0.0:
			_gun_seen = true
			_react_cd = 8.0
			m.set_emotion("worry" if brave < 0.5 else "suspicious", 0.9, 4.0)
			say("react_gun")
	elif not gun_out:
		_gun_seen = false
	# ---- esbarrão: tropeça e reclama
	var pv: Variant = p.get("velocity")
	var pspeed := Vector2((pv as Vector3).x, (pv as Vector3).z).length() if pv is Vector3 else 0.0
	if d2 < 0.72 and pspeed > 2.2 and _bump_cd <= 0.0 and not mounted:
		_bump_cd = 5.0
		var push := npc.global_position - p.global_position
		push.y = 0.0
		if npc.state in ["idle", "wander"]:
			npc.velocity += push.normalized() * minf(pspeed, 4.0) * 0.7
			npc.velocity.y = 0.5
			shot(S.STUMBLE if pspeed > 4.0 else S.STARTLE)
		else:
			shot(S.STARTLE)
		m.set_emotion("angry" if temper > 0.35 else "surprise", 1.0, 3.5)
		npc.get_tree().create_timer(0.5).timeout.connect(func() -> void:
			if is_instance_valid(npc) and npc.state != "dead":
				say("react_bump", true))
		return
	# ---- batedor de carteira
	if thief and stolen == 0 and _steal_cd <= 0.0 and d2 < 1.7 and not mounted and Game.money >= 5:
		_steal(p)
		return
	# ---- encarar: o jogador parado olhando para o morador
	if d2 < 20.0 and pspeed < 0.4 and Game.camera:
		var to := (npc.global_position + Vector3(0, 1.5, 0) - Game.camera.global_position).normalized()
		if to.dot(-Game.camera.global_basis.z) > 0.985:
			_stare_t += dt
		else:
			_stare_t = maxf(0.0, _stare_t - dt)
		if _stare_t > 3.5 and _react_cd <= 0.0:
			_stare_t = 0.0
			_react_cd = 25.0
			m.set_emotion("suspicious", 1.0, 4.0)
			if npc.state == "idle" and social < 0.4:
				gesture(G.SUSPICIOUS, 3.0)
			say("react_stare")
			return
	else:
		_stare_t = 0.0
	# ---- cumprimento
	if d2 < 25.0 and _greet_cd <= 0.0 and npc.state in ["idle", "wander", "route", "act"] and not busy():
		_greet_cd = 60.0 + (1.0 - social) * 120.0
		if randf() > 0.35 + social * 0.6:
			return
		var cat := "react_hello"
		if Game.wanted > 0:
			cat = "react_wanted"
			m.set_emotion("fear", 0.9, 4.0)
			if brave < 0.6 and npc.state in ["idle", "wander"]:
				npc.get_tree().create_timer(1.5).timeout.connect(func() -> void:
					if is_instance_valid(npc) and npc.state in ["idle", "wander"]:
						seek_law(p.global_position))
		elif Game.honor >= 40:
			cat = "react_hero"
			m.set_emotion("happy", 0.8, 3.5)
		elif Game.honor <= -40:
			cat = "react_villain"
			m.set_emotion("angry" if brave > 0.5 else "fear", 0.8, 3.5)
		else:
			m.set_emotion("happy", 0.45, 3.0)
		if say(cat) > 0.0:
			if npc.state == "act":
				shot(S.NOD)
			elif m.hat_style in [0, 1, 3] and not m.dress and randf() < 0.6:
				shot(S.TIP_HAT)
			elif randf() < 0.5:
				gesture(G.WAVE, 1.2)
			else:
				shot(S.NOD)


func _steal(p: Node3D) -> void:
	var amt := clampi(int(Game.money * 0.15), 3, 25)
	Game.add_money(-amt)
	stolen = amt
	_stolen_t = 150.0
	_steal_cd = 420.0
	say("thief", true)
	npc.model.set_emotion("happy", 0.8, 2.0)
	Game.notify.emit("Alguém mexeu no seu bolso! (-$%d)  Pegue o ladrão com E" % amt)
	npc.get_tree().create_timer(1.6).timeout.connect(func() -> void:
		if not is_instance_valid(npc) or npc.state == "dead":
			return
		npc._start_flee(p.global_position)
		npc._flee_t = 14.0
		# o ajudante do xerife mais perto ouve e corre atrás
		npc.get_tree().create_timer(1.2).timeout.connect(func() -> void:
			if is_instance_valid(npc) and stolen > 0:
				call_law_on_thief())
		npc.get_tree().create_timer(2.0).timeout.connect(func() -> void:
			if is_instance_valid(npc) and npc.state == "flee":
				Voices.speak(npc, npc.display_name, "thief_2", Dialogues.voice_of(npc), Voices._pitch_of(npc))))


## Chama o homem da lei mais perto para perseguir este ladrão.
func call_law_on_thief() -> void:
	var best: NPC = null
	var bd := 120.0
	for n in npc.get_tree().get_nodes_in_group("npcs"):
		var o := n as NPC
		if o and o.role == "lawman" and not o.hidden and not o.hostile and o.state in ["idle", "wander", "route", "act"]:
			var dd := o.global_position.distance_to(npc.global_position)
			if dd < bd:
				bd = dd
				best = o
	if best == null:
		return
	hunted = true
	best.route.clear()
	best._shape_on(true)
	best.chase_target = npc
	best.state = "chase"
	best._flee_t = 70.0
	best.model.set_emotion("angry", 1.0, 6.0)
	Voices.speak(best, best.display_name, "chase_%d" % (randi() % 3), Dialogues.voice_of(best), Voices._pitch_of(best))
	if Game.player and Game.player.global_position.distance_to(best.global_position) < 60.0:
		Game.notify.emit("%s viu o ladrão e corre atrás dele!" % best.display_name)


## O homem da lei alcançou o ladrão: mãos ao alto, devolve o dinheiro ao
## jogador e vai com o ajudante para a cadeia.
func caught_by_law(law: NPC) -> void:
	if stolen <= 0:
		return
	var amt := stolen
	stolen = 0
	hunted = false
	arrested = true
	_steal_cd = 900.0
	Game.add_money(amt)
	Game.notify.emit("%s pegou o ladrão e devolveu seus $%d" % [law.display_name, amt])
	Sfx.play_2d("cash", -10.0)
	npc.route.clear()
	npc.state = "idle"
	npc._wait = 8.0
	npc.model.set_emotion("fear", 1.0, 6.0)
	gesture(G.HANDS_UP, 3.0)
	var lv := Dialogues.voice_of(law)
	var d := Voices.speak(law, law.display_name, "caught_0", lv, Voices._pitch_of(law))
	npc.get_tree().create_timer(d + 0.2).timeout.connect(func() -> void:
		if not is_instance_valid(npc) or npc.state == "dead":
			return
		var d2 := Voices.speak(npc, npc.display_name, "thief_1", Dialogues.voice_of(npc), Voices._pitch_of(npc))
		npc.get_tree().create_timer(d2 + 0.3).timeout.connect(func() -> void:
			# o ladrão vai preso, mãos nas costas, com o ajudante logo atrás
			var r: Variant = npc.life
			if TownLife.inst and r != null and is_instance_valid(npc) and npc.state != "dead":
				gesture(G.CUFFED, 120.0)
				npc.model.set_emotion("sad", 1.0, 60.0)
				TownLife.inst.jail(r)
				if is_instance_valid(law) and law.state in ["idle", "wander"] and npc.state == "route":
					law.route.clear()
					law.chase_target = npc
					law.state = "escort"
					law._flee_t = 120.0
			if is_instance_valid(law) and law.state != "dead" and Game.player and Game.player.global_position.distance_to(law.global_position) < 25.0:
				Voices.speak(law, law.display_name, "caught_1", lv, Voices._pitch_of(law))))


## (homem da lei) Entra na delegacia atrás do preso, vai até a frente da
## cela, espera ele sentar, tranca a grade e volta para a rua.
func escort_inside(prisoner: NPC) -> bool:
	var pl: TownLife.Place = TownLife.places.get("sheriff")
	if pl == null:
		return false
	var guard: TownLife.Slot = null
	for sl in pl.slots:
		if sl.tag == "cell_guard":
			guard = sl
	if guard == null:
		return false
	npc.chase_target = null
	var path: Array[Vector3] = [pl.door_out]
	if not pl.hide_inside:
		path.append(pl.door_in)
	path.append(guard.pos)
	npc.go_route(path, func() -> void: _guard_cell(prisoner, guard, pl))
	return true


func _guard_cell(prisoner: NPC, guard: TownLife.Slot, pl: TownLife.Place) -> void:
	if not is_instance_valid(npc) or npc.state == "dead":
		return
	npc.start_act(guard.pos, guard.yaw, HumanRig.Act.STAND)
	if is_instance_valid(prisoner):
		npc.model.look_target = prisoner.global_position + Vector3(0, 1.0, 0)
	# espera o preso chegar ao catre (até uns 12 s)
	var waited := 0.0
	while waited < 12.0 and is_instance_valid(prisoner) and prisoner.state != "act" and prisoner.state != "dead":
		await npc.get_tree().create_timer(0.5).timeout
		waited += 0.5
		if not is_instance_valid(npc) or npc.state != "act":
			return
	# fecha a grade e passa o trinco
	Sfx.play_3d("gate", guard.pos + Vector3(-0.3, 1.1, -0.7), -6.0, 0.1, 30.0)
	npc.model.play_shot(GestureRig.Shot.NOD)
	await npc.get_tree().create_timer(0.6).timeout
	if not is_instance_valid(npc) or npc.state == "dead":
		return
	var d := say("jail", true)
	await npc.get_tree().create_timer(d + 1.2).timeout
	if not is_instance_valid(npc) or npc.state != "act":
		return
	npc.model.look_target = Vector3.INF
	# volta para a rua e retoma a ronda
	var out: Array[Vector3] = []
	if not pl.hide_inside:
		out.append(pl.door_in)
	out.append(pl.door_out)
	out.append(TownLife.lane_point(pl.door_out) if TownLife.inst else pl.door_out)
	npc.go_route(out, func() -> void:
		npc.state = "idle"
		npc._wait = 2.0)


## O jogador agarrou o ladrão: devolve o dinheiro.
func caught() -> void:
	if stolen <= 0:
		return
	hunted = false
	Game.add_money(stolen)
	Game.notify.emit("Recuperou $%d" % stolen)
	Sfx.play_2d("cash", -8.0)
	stolen = 0
	npc.state = "idle"
	npc._wait = 3.0
	npc.model.set_emotion("fear", 1.0, 4.0)
	gesture(G.HANDS_UP, 2.5)
	Voices.speak(npc, npc.display_name, "thief_1", Dialogues.voice_of(npc), Voices._pitch_of(npc))


# ------------------------------------------------------------ manias
func _habits(dt: float) -> void:
	var m := npc.model
	_habit_t -= dt
	if _habit_t > 0.0 or busy() or m.gesture >= 0:
		return
	_habit_t = randf_range(18.0, 45.0)
	var hr: float = Game.time_of_day
	var standing := npc.state == "idle"
	var walking := npc.state in ["wander", "route"]
	var acting := npc.state == "act"
	if not (standing or walking or acting):
		return
	var r := randf()
	if smoker and (standing or walking) and r < 0.35 and Game.rain < 0.3:
		gesture(G.SMOKE, randf_range(14.0, 28.0))
	elif coffee and standing and hr > 5.5 and hr < 10.0 and r < 0.5:
		gesture(G.COFFEE, randf_range(12.0, 24.0))
	elif r < 0.5 and (hr < 7.5 or hr > 22.0):
		shot(S.YAWN)
		if randf() < 0.25 and _street_free(6.0):
			say("yawn")
	elif r < 0.6 and (smoker or Game.dust_storm > 0.3):
		shot(S.COUGH)
	elif r < 0.7 and standing and hr < 9.5:
		shot(S.STRETCH)
	elif r < 0.8:
		shot(S.SCRATCH)
	elif standing and r < 0.92:
		gesture(G.LOOK_AROUND, 4.0)
	elif standing and m.hat_style in [0, 1, 3]:
		shot(S.TIP_HAT)


# ------------------------------------------------------------ comentários do dia
func _chatter(dt: float, d2: float) -> void:
	# um morador perto do jogador comenta o tempo, o trem, a hora ou o tiroteio
	if d2 > 144.0 or npc.state not in ["idle", "wander", "act"] or busy():
		return
	_chat_cd -= dt / 3.0          # vários moradores somam o relógio
	if _chat_cd > 0.0:
		return
	_chat_cd = randf_range(35.0, 80.0)
	if randf() > 0.3 + social * 0.6:
		return
	var hr: float = Game.time_of_day
	var now := Time.get_ticks_msec()
	var cat := ""
	if now - last_shot_ms < 150000 and now - last_shot_ms > 20000:
		cat = "ev_after"
	elif now - last_train_ms < 90000:
		cat = "ev_train"
	elif Game.lightning > 0.0 or (Game.rain > 0.6 and Game.overcast > 0.7):
		cat = "ev_storm"
	elif Game.rain > 0.25:
		cat = "ev_rain"
	elif Game.dust_storm > 0.3:
		cat = "ev_dust"
	elif hr >= 22.5 or hr < 4.0:
		cat = "ev_late"
	elif hr >= 6.0 and hr < 8.5:
		cat = "ev_morning"
	elif hr >= 12.0 and hr < 15.5 and Game.overcast < 0.3 and randf() < 0.5:
		cat = "ev_heat"
	else:
		cat = "info"
	var dur := say(cat)
	if dur > 0.0 and npc.state == "idle" and randf() < 0.5:
		gesture(G.POINT if cat == "info" else G.SHRUG, minf(dur, 2.0))


# ------------------------------------------------------------ perigo
## Tiro por perto (de qualquer um).
func on_gunshot(pos: Vector3, by_player: bool) -> void:
	last_shot_ms = Time.get_ticks_msec()
	if npc.state in ["dead", "duel", "scripted", "combat"] or npc.hidden:
		return
	var d := pos.distance_to(npc.global_position)
	if d > 45.0:
		return
	var m := npc.model
	m.set_emotion("fear", 1.0, 6.0)
	if npc.role == "lawman":
		m.set_emotion("angry", 1.0, 5.0)
		return
	shot(S.STARTLE)
	if d < 6.0 and randf() < 0.5:
		npc.get_tree().create_timer(0.6).timeout.connect(func() -> void:
			if is_instance_valid(npc) and npc.state != "dead":
				say("react_shot_near", true))
	elif randf() < 0.3:
		npc.get_tree().create_timer(0.8).timeout.connect(func() -> void:
			if is_instance_valid(npc) and npc.state != "dead":
				say("ev_shots"))
	if npc.state == "act":
		# dentro de casa: se encolhe onde está
		return
	if not by_player and npc.state in ["idle", "wander", "route", "talk"]:
		if brave > 0.55 and d > 12.0:
			seek_law(pos)
		else:
			npc._start_flee(pos)


## Viu um corpo caído por perto.
func saw_body(body: Node3D, first: bool) -> void:
	if npc.state in ["dead", "duel", "scripted", "combat"] or npc.hidden:
		return
	npc.model.set_emotion("sad" if brave > 0.4 else "fear", 1.0, 8.0)
	if first:
		npc.get_tree().create_timer(1.2).timeout.connect(func() -> void:
			if is_instance_valid(npc) and npc.state != "dead":
				say("ev_body", true)
				npc.model.look_target = body.global_position if is_instance_valid(body) else Vector3.INF)


## Corre até o homem da lei mais perto e pede ajuda.
func seek_law(danger: Vector3) -> void:
	var best: NPC = null
	var bd := 90.0
	for n in npc.get_tree().get_nodes_in_group("npcs"):
		var o := n as NPC
		if o and o != npc and o.role == "lawman" and o.state != "dead" and not o.hidden:
			var dd := o.global_position.distance_to(npc.global_position)
			if dd < bd:
				bd = dd
				best = o
	if best == null:
		npc._start_flee(danger)
		return
	_seek = best
	_danger = danger
	npc.route.clear()
	npc.state = "seek"
	npc._flee_t = 25.0


## Passo do estado "seek" (chamado pelo NPC). Devolve o ponto aonde ir.
func seek_target() -> Vector3:
	if not is_instance_valid(_seek) or _seek.state == "dead":
		return Vector3.INF
	return _seek.global_position


func reached_law() -> void:
	var law := _seek
	_seek = null
	npc.state = "idle"
	npc._wait = 6.0
	if not is_instance_valid(law):
		return
	var dur := say("help", true)
	npc.model.set_emotion("fear", 1.0, dur + 2.0)
	gesture(G.POINT, dur)
	var danger := _danger
	npc.get_tree().create_timer(dur + 0.3).timeout.connect(func() -> void:
		if not is_instance_valid(law) or law.state == "dead":
			return
		Voices.speak(law, law.display_name, "law_reply_%d" % (randi() % 2), Dialogues.voice_of(law), Voices._pitch_of(law))
		law.model.set_emotion("angry", 0.8, 4.0)
		# vai ver o que houve
		if law.state in ["idle", "wander", "route"]:
			law.route.clear()
			law.target_pos = danger
			law.state = "wander")
