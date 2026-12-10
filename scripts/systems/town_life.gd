class_name TownLife
extends Node
## Vida da cidade de Pedra Seca: cada morador tem nome, profissão, casa, voz
## e uma agenda por hora do dia. De manhã eles acordam e vão trabalhar
## (as lojas abrem), à tarde a rua fica cheia, à noite o saloon lota e os
## moradores voltam para casa; de madrugada só os vigias andam com lampião.
## Os lugares (prédios, assentos, postos de trabalho) são registrados pela
## construção dos interiores; os moradores andam de porta em porta pelas
## calçadas, entram, ocupam um lugar e fazem a atividade (comer, beber,
## jogar cartas, cortar cabelo, rezar, dormir...). Longe do jogador a agenda
## continua: quem está longe "pula" direto para onde deveria estar.

static var inst: TownLife
static var places := {}                 # id -> Place
## O pianista está tocando (o esqueleto dança quando ouve).
static var piano_on := false

const LANE_N := -4.6
const LANE_S := 4.6
## Vãos entre os prédios (para ir às casas de trás)
const GAPS_N := [-106.0, -86.0, -65.0, -39.0, -21.5, -2.75, 20.0, 39.5, 60.0]
const GAPS_S := [-102.0, -79.75, -57.0, -35.0, -11.5, 9.5, 31.0, 52.0]


class Slot:
	var pos := Vector3.ZERO
	var yaw := 0.0
	var act := 0
	var tag := ""
	var via: Array[Vector3] = []        # do centro do prédio até o lugar
	var roam: Array[Vector3] = []       # garçom: pontos que visita em sequência
	var user: Node = null
	var place: Place


class Place:
	var id := ""
	var title := ""
	var kind := "shop"
	var root: Node3D
	var w := 10.0
	var d := 10.0
	var h := 4.0
	var door_out := Vector3.ZERO
	var door_in := Vector3.ZERO
	var anchor := Vector3.ZERO
	var to_door: Array[Vector3] = []
	var slots: Array[Slot] = []
	var open_from := 7.0
	var open_to := 20.0
	var door: Door
	var hide_inside := false
	var lights: Array[Light3D] = []

	func contains(p: Vector3) -> bool:
		if root == null or hide_inside:
			return false
		var l := root.to_local(p)
		return l.x > -w * 0.5 and l.x < w * 0.5 and l.z > -d and l.z < 0.05 and l.y > -0.6 and l.y < h + 0.5

	func is_open(hr: float) -> bool:
		if open_from <= open_to:
			return hr >= open_from and hr < open_to
		return hr >= open_from or hr < open_to

	func free_slot(tag: String, who: Node = null) -> Slot:
		var c: Array[Slot] = []
		for s in slots:
			if s.tag == tag and (s.user == null or s.user == who or not is_instance_valid(s.user)):
				c.append(s)
		if c.is_empty():
			return null
		return c[randi() % c.size()]


class Resident:
	var npc: NPC
	var name := ""
	var job := ""
	var voice := "m0"
	var female := false
	var home: Place
	var bed: Slot
	var sched: Array = []                # [[hora, alvo], ...]
	var target := ""
	var place: Place                     # onde está (ou para onde vai)
	var slot: Slot
	var hidden := false
	var timer := 0.0                     # tempo de visita / próxima volta do garçom
	var roam_i := 0
	var pious := false
	var mount: TownRider = null          # mora fora e vem a cavalo (alvo "away" = longe)
	var jailed_until := -1.0             # hora absoluta (dia * 24 + hora) em que sai da cadeia


var residents: Array[Resident] = []
var _tick := 0.0
var _bell_hour := -1
var _bell_left := 0
var _bell_t := 0.0
var bell_pos := Vector3.ZERO


func _ready() -> void:
	inst = self


# ------------------------------------------------------------ registro
static func add_place(pl: Place) -> void:
	places[pl.id] = pl


static func place_at(p: Vector3) -> Place:
	for k: String in places:
		var pl: Place = places[k]
		if pl.contains(p):
			return pl
	return null


## Calçada/rua mais próxima de um ponto (lado norte ou sul).
static func lane_point(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, -112.0, 112.0), p.y, LANE_N if p.z < 0.0 else LANE_S)


## Liga um lugar à rua: âncora na faixa e pontos até a porta.
static func link_street(pl: Place) -> void:
	var dz := pl.door_out.z
	if absf(dz) < 20.0 or absf(pl.door_out.x) > 100.0:
		# de frente para a rua principal (ou nas pontas da cidade)
		pl.anchor = lane_point(pl.door_out)
		pl.to_door = []
		return
	# atrás das fileiras de prédios: entra pelo vão mais próximo
	var gaps: Array = GAPS_N if dz < 0.0 else GAPS_S
	var best := 0.0
	var bd := 1e9
	for gx: float in gaps:
		var dd := absf(gx - pl.door_out.x)
		if dd < bd:
			bd = dd
			best = gx
	var lane := LANE_N if dz < 0.0 else LANE_S
	var behind := -31.0 if dz < 0.0 else 31.0
	if best > -45.0 and best < -33.0 and dz < 0.0:
		behind = -36.0      # atrás do saloon (mais fundo)
	pl.anchor = Vector3(best, 0, lane)
	pl.to_door = [Vector3(best, 0, signf(dz) * 18.5), Vector3(best, 0, behind), Vector3(pl.door_out.x, 0, behind)]
	# chega à porta pela frente da casa
	var front := pl.door_out + (pl.door_out - pl.root.global_position).normalized() * 1.5
	front.y = 0.0
	pl.to_door.append(front)


# ------------------------------------------------------------ moradores
func add_resident(npc: NPC, name_: String, job: String, voice: String, home_id: String, sched: Array, keep_cb := false) -> Resident:
	var r := Resident.new()
	r.npc = npc
	r.name = name_
	r.job = job
	r.voice = voice
	r.female = voice.begins_with("f")
	r.home = places.get(home_id)
	r.sched = sched
	r.pious = randf() < 0.4
	npc.life = r
	npc.display_name = name_
	if keep_cb and npc.interact_cb.is_valid():
		# comerciante antigo: fala uma frase e abre a loja / a missão de sempre
		var old: Callable = npc.interact_cb
		npc.interact_cb = func(pl: Node, np: NPC) -> void:
			_face_player(np)
			Voices.say_job(np, job, voice, name_)
			old.call(pl, np)
	else:
		npc.interact_text = "Conversar com " + name_.split(" ")[0] if job == "" else "Falar com %s (%s)" % [name_.split(" ")[0], job]
		npc.interact_cb = func(_pl: Node, np: NPC) -> void: talk_to(np)
	if r.home and r.home.kind != "house":
		r.bed = r.home.free_slot("bed", npc)
		if r.bed:
			r.bed.user = npc
	residents.append(r)
	return r


## Preso pelo ajudante: passa umas horas na delegacia.
func jail(r: Resident) -> void:
	r.jailed_until = Game.day * 24.0 + Game.time_of_day + 10.0
	var pp := Game.player.global_position if Game.player else Vector3.ZERO
	_set_target(r, _want(r, Game.time_of_day), pp)


func _want(r: Resident, hr: float) -> String:
	if r.jailed_until > 0.0:
		if Game.day * 24.0 + hr < r.jailed_until:
			return "sheriff:cell"
		r.jailed_until = -1.0
		if r.npc.mind:
			r.npc.mind.arrested = false
	var best := ""
	var best_h := -1.0
	var last := ""
	var last_h := -1.0
	for e: Array in r.sched:
		var eh: float = e[0]
		if eh <= hr and eh > best_h:
			best_h = eh
			best = e[1]
		if eh > last_h:
			last_h = eh
			last = e[1]
	var w := best if best != "" else last
	# chuva forte ou areia: quem ia ficar na rua procura abrigo
	if w == "street" and (Game.rain > 0.4 or Game.dust_storm > 0.5):
		w = "shop"
	return w


## Põe todo mundo direto onde deveria estar agora (início do jogo, carregar).
func settle() -> void:
	var hr: float = Game.time_of_day
	for r in residents:
		if is_instance_valid(r.npc):
			r.target = ""
			var w := _want(r, hr)
			if r.mount:
				r.mount.settle(w != "away")
				if w == "away":
					r.target = "away"
					_release(r)
					continue
			_set_target(r, w, Vector3(1e6, 0, 1e6))


func _process(delta: float) -> void:
	if not Game.started:
		return
	# durante a cinemática de abertura a cena controla os moradores
	if Game.player and bool(Game.player.get("cinematic")):
		return
	_bell(delta)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	_ambience()
	var hr: float = Game.time_of_day
	var pp := Game.player.global_position if Game.player else Vector3.ZERO
	for r in residents:
		var n := r.npc
		if not is_instance_valid(n) or n.state == "dead":
			continue
		# ocupado com outra coisa (susto, briga, conversa, cena); quem está
		# escondido em casa fica em "scripted" e segue a agenda normalmente
		# quem vem a cavalo: chega pela estrada e vai embora montado
		if r.mount:
			if r.mount.busy():
				continue
			var wm := _want(r, hr)
			if wm == "away":
				if r.target != "away" and n.state not in ["flee", "combat", "talk", "duel", "seek", "chase", "escort"]:
					r.target = "away"
					var ex: Array[Vector3] = _exit_path(r)
					ex.append(lane_point(ex[ex.size() - 1] if not ex.is_empty() else n.global_position))
					_release(r)
					r.place = null
					r.hidden = false
					r.mount.leave(ex)
				continue
			if r.target == "away":
				r.target = "arriving"
				r.mount.arrive(func() -> void: r.target = "")
				continue
			if r.target == "arriving":
				continue
		# o ladrão com a lei atrás não volta para a rotina até ser pego
		if n.mind and n.mind.hunted:
			continue
		if n.state in ["flee", "combat", "talk", "duel", "seek", "chase", "escort"] or (n.state == "scripted" and not r.hidden):
			if r.hidden:
				_unhide(r)
			continue
		var want := _want(r, hr)
		# lugares fechados: quem ia trabalhar fica na rua
		if want != r.target:
			_set_target(r, want, pp)
			continue
		r.timer -= 0.5
		# garçom e fregueses trocam de lugar de tempos em tempos
		if n.state == "act" and r.slot and not r.slot.roam.is_empty() and r.timer <= 0.0:
			r.roam_i = (r.roam_i + 1) % r.slot.roam.size()
			var nxt: Vector3 = r.slot.roam[r.roam_i]
			n.go_route([nxt], func() -> void: _arrive_roam(r))
		elif n.state == "act" and r.timer <= 0.0 and (r.target == "shop" or r.target.ends_with(":visit")):
			_set_target(r, r.target, pp, true)
		elif n.state == "idle" and r.slot and not r.hidden and n._wait <= 0.0:
			# saiu do lugar (susto, conversa): volta e retoma o trabalho
			if n.global_position.distance_to(r.slot.pos) > 1.5:
				_go(r, r.slot.place, r.slot, pp)
			else:
				_arrive(r)


func _set_target(r: Resident, want: String, pp: Vector3, again := false) -> void:
	r.target = want
	var n := r.npc
	var old := r.slot
	var dest_place: Place = null
	var dest_slot: Slot = null
	if want == "home":
		dest_place = r.home
		dest_slot = r.bed
	elif want == "street" or want == "patrol":
		_release(r)
		_leave_to_street(r, pp)
		return
	elif want == "shop":
		var opts: Array[Slot] = []
		for k: String in places:
			var pl: Place = places[k]
			var bad_weather: bool = Game.rain > 0.2 or Game.dust_storm > 0.3
			if pl.is_open(Game.time_of_day) and pl.kind != "house" and not (pl.kind == "plaza" and bad_weather):
				for s in pl.slots:
					if s.tag == "customer" and (s.user == null or s.user == n or not is_instance_valid(s.user)) and s != old:
						opts.append(s)
		if opts.is_empty():
			_release(r)
			_leave_to_street(r, pp)
			return
		dest_slot = opts[randi() % opts.size()]
		dest_place = dest_slot.place
		r.timer = randf_range(40.0, 110.0)
	else:
		var parts := want.split(":")
		dest_place = places.get(parts[0])
		if dest_place == null:
			return
		var tag := parts[1] if parts.size() > 1 else "customer"
		if tag == "visit":
			tag = "customer"
			r.timer = randf_range(50.0, 140.0)
		dest_slot = dest_place.free_slot(tag, n)
		if dest_slot == null:
			# sem lugar: tenta qualquer lugar de freguês, senão fica na rua
			dest_slot = dest_place.free_slot("customer", n)
		if dest_slot == null and not dest_place.hide_inside:
			_release(r)
			_leave_to_street(r, pp)
			return
	_release(r)
	if dest_slot:
		dest_slot.user = n
	r.slot = dest_slot
	_go(r, dest_place, dest_slot, pp)


func _release(r: Resident) -> void:
	if r.slot and r.slot.user == r.npc and r.slot != r.bed:
		r.slot.user = null
	r.slot = null


func _leave_to_street(r: Resident, pp: Vector3) -> void:
	var n := r.npc
	var path: Array[Vector3] = _exit_path(r)
	var start := n.global_position if path.is_empty() else path[path.size() - 1]
	path.append(lane_point(start))
	r.place = null
	var cb := func() -> void:
		n.state = "idle"
		n._wait = randf_range(0.0, 3.0)
	if r.hidden:
		_unhide(r)
		n.teleport_to(path[0])
	if _far(n.global_position, pp) and _far(path[path.size() - 1], pp):
		n.teleport_to(path[path.size() - 1])
		cb.call()
		return
	n.go_route(path, cb)


static func nearest_slot(pl: Place, p: Vector3) -> Slot:
	var sl: Slot = null
	var bd := 2.5
	for s in pl.slots:
		var dd := s.pos.distance_to(p)
		if dd < bd:
			bd = dd
			sl = s
	return sl


## Caminho de dentro do lugar atual até a calçada em frente a ele.
func _exit_path(r: Resident) -> Array[Vector3]:
	var n := r.npc
	var path: Array[Vector3] = []
	var cur: Place = place_at(n.global_position)
	if cur == null and r.place and r.place.hide_inside and r.hidden:
		cur = r.place
	if cur == null and r.place and r.place.kind == "plaza" and n.global_position.distance_to(r.place.door_in) < 12.0:
		cur = r.place
	if cur == null:
		return path
	var sl := nearest_slot(cur, n.global_position)
	if sl:
		for i in range(sl.via.size() - 1, -1, -1):
			path.append(sl.via[i])
	if not cur.hide_inside:
		path.append(cur.door_in)
	path.append(cur.door_out)
	for i in range(cur.to_door.size() - 1, -1, -1):
		path.append(cur.to_door[i])
	path.append(cur.anchor)
	return path


func _go(r: Resident, pl: Place, sl: Slot, pp: Vector3) -> void:
	var n := r.npc
	if pl == null:
		return
	var path: Array[Vector3] = []
	var cur: Place = place_at(n.global_position)
	if r.hidden and r.place:
		cur = r.place
	if cur == null and r.place and r.place.kind == "plaza" and n.global_position.distance_to(r.place.door_in) < 12.0:
		cur = r.place
	if cur != pl:
		path = _exit_path(r)
		if path.is_empty():
			path.append(lane_point(n.global_position))
		path.append(pl.anchor)
		for q in pl.to_door:
			path.append(q)
		path.append(pl.door_out)
		if not pl.hide_inside:
			path.append(pl.door_in)
	elif not r.hidden:
		# muda de lugar dentro do mesmo prédio: volta ao corredor e vai
		var old := nearest_slot(pl, n.global_position)
		if old:
			for i in range(old.via.size() - 1, -1, -1):
				path.append(old.via[i])
		path.append(pl.door_in)
	if sl:
		for q in sl.via:
			path.append(q)
		path.append(sl.pos)
	r.place = pl
	var cb := func() -> void: _arrive(r)
	var dest := path[path.size() - 1] if not path.is_empty() else n.global_position
	if r.hidden and cur != pl:
		_unhide(r)
		n.teleport_to(path[0])
	if _far(n.global_position, pp) and _far(dest, pp):
		n.teleport_to(dest)
		cb.call()
		return
	if path.is_empty():
		cb.call()
		return
	n.go_route(path, cb)


func _far(p: Vector3, pp: Vector3) -> bool:
	return p.distance_to(pp) > 140.0 or not Game.started


func _arrive(r: Resident) -> void:
	var n := r.npc
	if r.slot:
		n.start_act(r.slot.pos, r.slot.yaw, r.slot.act)
		if not r.slot.roam.is_empty():
			r.roam_i = 0
			r.timer = randf_range(4.0, 8.0)
	elif r.place and r.place.hide_inside:
		_hide(r)
	else:
		n.state = "idle"


func _arrive_roam(r: Resident) -> void:
	var n := r.npc
	var to: Vector3 = r.slot.roam[(r.roam_i + 1) % r.slot.roam.size()]
	var yaw := atan2(-(to.x - n.global_position.x), -(to.z - n.global_position.z))
	# vira para a mesa mais próxima e conversa
	var best := 1e9
	for s in r.slot.place.slots:
		if s.user and s.user != n and is_instance_valid(s.user):
			var dd := s.pos.distance_to(n.global_position)
			if dd < best and dd < 2.5:
				best = dd
				yaw = atan2(-(s.pos.x - n.global_position.x), -(s.pos.z - n.global_position.z))
	n.start_act(n.global_position, yaw, HumanRig.Act.TALK if best < 2.5 else HumanRig.Act.STAND)
	r.timer = randf_range(4.0, 9.0)


func _hide(r: Resident) -> void:
	r.hidden = true
	r.npc.set_hidden(true)


func _unhide(r: Resident) -> void:
	if not r.hidden:
		return
	r.hidden = false
	r.npc.set_hidden(false)


# ------------------------------------------------------------ conversa com o jogador
func talk_to(n: NPC) -> void:
	var r := n.life as Resident
	if r == null:
		return
	_face_player(n)
	Voices.say_job(n, r.job, r.voice, r.name)
	if Game.world and Game.world.has_method("job_menu"):
		Game.world.call("job_menu", n, r.job)


func _face_player(n: NPC) -> void:
	if Game.player == null:
		return
	var face := Game.player.global_position - n.global_position
	if n.state != "act" or not HumanRig.is_seated(n.model.activity):
		n.model.rotation.y = atan2(-face.x, -face.z)


# ------------------------------------------------------------ sons do saloon
## O piano só toca com o pianista sentado nele; o burburinho cresce com a
## casa cheia. De fora (pela parede) os dois chegam abafados.
func _ambience() -> void:
	var sal: Place = places.get("saloon")
	if sal == null:
		return
	var busy := 0
	var playing := false
	for s in sal.slots:
		var u: Node = s.user
		if u and is_instance_valid(u) and u is NPC and (u as NPC).state == "act" and (u as NPC).global_position.distance_to(s.pos) < 1.0:
			busy += 1
			if s.tag == "pianist":
				playing = true
	piano_on = playing
	var inside := Game.player != null and sal.contains(Game.player.global_position)
	var piano := get_tree().get_first_node_in_group("saloon_piano") as AudioStreamPlayer3D
	if piano:
		piano.volume_db = move_toward(piano.volume_db, -2.0 if playing else -80.0, 12.0)
		piano.stream_paused = piano.volume_db <= -79.0
		piano.attenuation_filter_cutoff_hz = 9000.0 if inside else 1800.0
	var crowd := get_tree().get_first_node_in_group("saloon_crowd") as AudioStreamPlayer3D
	if crowd:
		var tgt := -80.0 if busy < 2 else lerpf(-16.0, -2.0, clampf(busy / 14.0, 0.0, 1.0))
		crowd.volume_db = move_toward(crowd.volume_db, tgt, 10.0)
		crowd.stream_paused = crowd.volume_db <= -79.0
		crowd.attenuation_filter_cutoff_hz = 9000.0 if inside else 1500.0
		# de vez em quando alguém ri alto ou um copo tilinta
		if busy >= 3 and inside and randf() < 0.08:
			Sfx.play_3d("laugh_m2" if randf() < 0.6 else "laugh_f2", crowd.global_position + Vector3(randf_range(-6, 6), 0, randf_range(-4, 4)), -6.0, 0.15, 30.0)
		elif busy >= 2 and inside and randf() < 0.1:
			Sfx.play_3d("glass_clink", crowd.global_position + Vector3(randf_range(-6, 6), -0.6, randf_range(-4, 4)), -10.0, 0.2, 20.0)
	# falas das mesas (pôquer, brindes, pedidos)
	if inside and busy >= 2 and randf() < 0.05:
		var s2: Slot = sal.slots[randi() % sal.slots.size()]
		if s2.tag in ["cards", "drink", "eat", "bar"] and s2.user and is_instance_valid(s2.user) and (s2.user as NPC).state == "act":
			var u2 := s2.user as NPC
			Voices.speak(u2, u2.display_name, "table_%d" % (randi() % 6), Dialogues.voice_of(u2), Voices._pitch_of(u2))


# ------------------------------------------------------------ sino da igreja
## Toca às 6h, ao meio-dia e às 18h (uma badalada por hora do relógio,
## até 6), e chama para a missa das 9h aos domingos.
func _bell(delta: float) -> void:
	var hr := int(Game.time_of_day)
	if hr != _bell_hour:
		var first := _bell_hour < 0
		_bell_hour = hr
		if not first and hr in [6, 9, 12, 18]:
			_bell_left = 6 if hr != 9 else 9
			_bell_t = 0.0
	if _bell_left > 0:
		_bell_t -= delta
		if _bell_t <= 0.0:
			_bell_t = 2.6
			_bell_left -= 1
			Sfx.play_3d("church_bell", bell_pos, 6.0, 0.01, 1400.0)
