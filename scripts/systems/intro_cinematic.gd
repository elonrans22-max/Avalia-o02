class_name IntroCinematic
extends Node
## Cinemática de abertura: Felgron chega a Pedra Seca pela estrada do oeste,
## a trote, diminui para o passo na entrada da cidade, olha os moradores na
## calçada (que olham de volta), cruza com uma carroça, para na frente da
## cadeia e desce do cavalo. Depois a câmera da cena desliza para a câmera do
## jogo. Nos cortes a cena pula trechos da rua, como na montagem de um filme.
##
## O cavalo é conduzido pela física normal (Horse.scripted), então cascos,
## andaduras e o terreno se comportam como no jogo. A câmera segue uma lista
## de planos que trocam por acontecimentos (posição do cavalo, parada,
## descida), com corte seco entre eles, como num filme.
## Espaço, Enter ou E pulam a cena.

signal finished

# caminho pela mão direita da estrada oeste até a frente da cadeia
const PATH := [Vector2(-234, 8.9), Vector2(-215, 8.2), Vector2(-196, 7.3), Vector2(-176, 6.5), Vector2(-158, 5.5), Vector2(-142, 3.2), Vector2(-128, 2.0), Vector2(-100, 1.9), Vector2(-70, 1.9), Vector2(-45, 1.9), Vector2(-31, 0.4), Vector2(-23, -2.6), Vector2(-16, -4.4)]
const NPC_A := Vector3(-63.0, 0, -6.9)    # calçada do saloon (à esquerda dele)
const NPC_B := Vector3(-47.0, 0, 7.0)
const TROT := 5.5
const WALK := 2.2

var main: Node
var player: Node3D
var horse: Node3D
var cam: Camera3D
var _layer: CanvasLayer
var _bars: Array[ColorRect] = []
var _card: Label
var _card2: Label
var _skip: Label
var _t := 0.0
var _shot := -1
var _shot_t := 0.0
var _stop_t := -1.0
var _dis_t := -1.0
var _blend_t := -1.0
var _blend_from := Transform3D()
var _blend_fov := 50.0
var _npc_a: NPC
var _npc_b: NPC
var _said := {}
var _done := false
var _path: Array[Vector3] = []
var _fixed := Vector3.ZERO
var _shake := 0.0
var _wagon: WagonNPC


func start(m: Node) -> void:
	main = m
	player = m.get("player")
	horse = m.get("horse")
	var t: Terrain = Game.terrain
	for q: Vector2 in PATH:
		_path.append(Vector3(q.x, t.get_height(q.x, q.y), q.y))
	if OS.get_cmdline_user_args().has("--intro-log"):
		var xs := []
		for q in _path:
			xs.append("%.0f:%.1f" % [q.x, q.y])
		print("ALTURAS ", " ".join(xs), " town=", t.town_height)
	# cavalo e cavaleiro no começo da estrada
	var p0 := _path[0]
	var d0 := (_path[1] - _path[0]).normalized()
	if player.get("mounted"):
		player.call("dismount")
	horse.global_position = p0 + Vector3(0, 0.3, 0)
	horse.rotation.y = atan2(-d0.x, -d0.z)
	horse.velocity = Vector3.ZERO
	player.call("teleport", p0 + Vector3(-1.0, 0.3, 0))
	player.call("mount", horse)
	player.set("cinematic", true)
	player.set("yaw", horse.rotation.y)
	horse.set("scripted", true)
	horse.set("script_speed", TROT)
	horse.set("script_target", _path[1])
	horse.set("_speed", TROT)
	_arrange_world()
	if Dialogues.inst:
		Dialogues.inst.quiet = true
	# câmera e moldura de cinema
	cam = Camera3D.new()
	cam.fov = 40.0
	cam.far = 6000.0
	add_child(cam)
	cam.current = true
	_build_ui()
	set_process(true)
	set_physics_process(true)


## Arruma o palco: tira os cavaleiros do caminho, põe a carroça para cruzar
## com Felgron na rua e dois moradores na calçada.
func _arrange_world() -> void:
	var L := RiderNPC.total_len()
	for r in get_tree().get_nodes_in_group("riders"):
		var rn := r as RiderNPC
		# leva os cavaleiros para a ponta leste, longe do caminho dele
		rn.s = randf_range(0.36, 0.48) * L
	for w in get_tree().get_nodes_in_group("wagons"):
		var wn := w as WagonNPC
		if wn.covered:
			_wagon = wn
			wn.s = WagonNPC.find_s(60.0, false)
		else:
			wn.s = WagonNPC.find_s(-430.0, true)
	# moradores: um na calçada sul, outro na norte, perto de onde ele passa
	var civ: Array[NPC] = []
	for n in get_tree().get_nodes_in_group("npcs"):
		var nn := n as NPC
		if nn.role == "civilian" and nn.state != "dead" and not nn.hidden and nn.state in ["idle", "wander", "route"]:
			civ.append(nn)
	civ.sort_custom(func(a: NPC, b: NPC) -> bool: return a.global_position.distance_to(NPC_A) < b.global_position.distance_to(NPC_A))
	var t: Terrain = Game.terrain
	if civ.size() > 0:
		_npc_a = civ[0]
		_place_npc(_npc_a, NPC_A, t)
	if civ.size() > 1:
		_npc_b = civ[1]
		_place_npc(_npc_b, NPC_B, t)


func _place_npc(n: NPC, p: Vector3, t: Terrain) -> void:
	p.y = t.get_height(p.x, p.z) + 0.1
	n.global_position = p
	n.home = p
	n.velocity = Vector3.ZERO
	n.route.clear()
	# fica parado na calçada, de frente para a rua, durante a cena
	n.state = "idle"
	n.set("_wait", 70.0)
	n.model.rotation.y = 0.0 if p.z > 0.0 else PI


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 5
	add_child(_layer)
	for i in 2:
		var r := ColorRect.new()
		r.color = Color.BLACK
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(r)
		_bars.append(r)
	var hud: Node = main.get("hud")
	var f: Font = hud.get("font")
	var fb: Font = hud.get("font_body")
	_card = Label.new()
	_card.text = "PEDRA SECA"
	_card.add_theme_font_override("font", f)
	_card.add_theme_font_size_override("font_size", 54)
	_card.add_theme_color_override("font_color", Color(0.96, 0.9, 0.76))
	_card.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_card.add_theme_constant_override("shadow_offset_x", 3)
	_card.add_theme_constant_override("shadow_offset_y", 3)
	_card.modulate.a = 0.0
	_layer.add_child(_card)
	_card2 = Label.new()
	_card2.text = "Vale do Escorpião, 1899"
	_card2.add_theme_font_override("font", fb)
	_card2.add_theme_font_size_override("font_size", 22)
	_card2.add_theme_color_override("font_color", Color(0.9, 0.84, 0.7))
	_card2.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_card2.modulate.a = 0.0
	_layer.add_child(_card2)
	_skip = Label.new()
	_skip.text = "[Espaço] pular"
	_skip.add_theme_font_override("font", fb)
	_skip.add_theme_font_size_override("font_size", 15)
	_skip.add_theme_color_override("font_color", Color(0.8, 0.76, 0.66, 0.7))
	_layer.add_child(_skip)


func _layout_ui(open: float) -> void:
	var vs := get_viewport().get_visible_rect().size
	var h := vs.y * 0.11 * open
	_bars[0].position = Vector2(0, 0)
	_bars[0].size = Vector2(vs.x, h)
	_bars[1].position = Vector2(0, vs.y - h)
	_bars[1].size = Vector2(vs.x, h)
	_card.position = Vector2(vs.x * 0.07, vs.y * 0.62)
	_card2.position = Vector2(vs.x * 0.07 + 4, vs.y * 0.62 + 66)
	_skip.position = Vector2(vs.x - 150, vs.y - h * 0.5 - 10)
	_skip.visible = open > 0.5 and _blend_t < 0.0


# ------------------------------------------------------------ condução
## Ponto de mira do cavalo: segue o caminho alguns metros à frente.
func _steer() -> void:
	var hp: Vector3 = horse.global_position
	var best := 0
	var bd := INF
	for i in _path.size() - 1:
		var a := _path[i]
		var b := _path[i + 1]
		var ab := b - a
		var u := clampf((hp - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := (a + ab * u).distance_squared_to(hp)
		if d < bd:
			bd = d
			best = i
	var a2 := _path[best]
	var b2 := _path[best + 1]
	var ab2 := b2 - a2
	var u2 := clampf((hp - a2).dot(ab2) / ab2.length_squared(), 0.0, 1.0)
	var along := a2 + ab2 * u2
	# 5 m à frente pelo caminho
	var look := 5.0
	var i := best
	var cur := along
	while look > 0.0 and i < _path.size() - 1:
		var nxt := _path[i + 1]
		var seg := cur.distance_to(nxt)
		if seg >= look:
			cur = cur + (nxt - cur).normalized() * look
			look = 0.0
		else:
			look -= seg
			cur = nxt
			i += 1
	horse.set("script_target", cur)
	var end := _path[_path.size() - 1]
	var to_end := Vector2(hp.x - end.x, hp.z - end.z).length()
	var v := TROT if hp.x < -165.0 else WALK
	if hp.x > -165.0 and hp.x < -150.0:
		v = lerpf(TROT, WALK, (hp.x + 165.0) / 15.0)
	v = minf(v, maxf(to_end * 0.9 - 0.4, 0.0))
	if to_end < 0.8 or _stop_t >= 0.0:
		v = 0.0
		horse.set("script_target", hp + (end - _path[_path.size() - 2]).normalized() * 3.0)
	horse.set("script_speed", v)


func _physics_process(_delta: float) -> void:
	if _done or horse == null:
		return
	if _dis_t < 0.0:
		_steer()


## Leva o cavalo para o ponto do caminho em x, mantendo o passo.
func _jump_to(x: float) -> void:
	for i in _path.size() - 1:
		var a := _path[i]
		var b := _path[i + 1]
		if x >= a.x and x <= b.x:
			var p := a.lerp(b, (x - a.x) / (b.x - a.x))
			p.y = Game.terrain.get_height(p.x, p.z) + 0.15
			var d := (b - a).normalized()
			horse.global_position = p
			horse.rotation.y = atan2(-d.x, -d.z)
			player.call("_ride", 0.0)
			return


# ------------------------------------------------------------ câmera
func _head() -> Vector3:
	var m: HumanoidModel = player.get("model")
	if m and m.skeleton:
		return m.bone_world("head") + Vector3(0, 0.06, 0)
	return player.global_position + Vector3(0, 2.4, 0)


func _frame(pos: Vector3, target: Vector3, fov: float) -> void:
	cam.global_position = pos
	if pos.distance_to(target) > 0.01:
		cam.look_at(target, Vector3.UP)
	cam.fov = fov


func _cut(n: int) -> void:
	_shot = n
	_shot_t = 0.0
	var hp: Vector3 = horse.global_position
	_fixed = Vector3.ZERO
	match n:
		0:
			_fixed = Vector3(-178.0, 0, 17.0)
		3:
			# montagem: pula um trecho da rua
			_jump_to(-81.0)
			if _wagon and is_instance_valid(_wagon):
				_wagon.s = WagonNPC.find_s(-27.0, false)
				_wagon.speed = WagonNPC.WALK
		5:
			_fixed = Vector3(-37.0, 0, -8.4)
		6:
			if hp.x < -32.0:
				_jump_to(-32.0)
			var e := _path[_path.size() - 1]
			_fixed = e + Vector3(1.8, 0, -5.8)
	if _fixed != Vector3.ZERO:
		_fixed.y = Game.terrain.get_height(_fixed.x, _fixed.z)


func _process(delta: float) -> void:
	if _done or horse == null:
		return
	_t += delta
	_shot_t += delta
	if OS.get_cmdline_user_args().has("--intro-log") and floori(_t) != floori(_t - delta):
		print("INTRO t=%.1f shot=%d horse=%s v=%.1f cam=%s alvo=%s" % [_t, _shot, horse.global_position, (horse as CharacterBody3D).velocity.length(), cam.global_position, horse.get("script_target")])
	var hp: Vector3 = horse.global_position
	var hb: Basis = horse.global_transform.basis
	var fwd := -hb.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var rt := fwd.cross(Vector3.UP).normalized()
	var spd: float = (horse as CharacterBody3D).velocity.length()
	var m: HumanoidModel = player.get("model")
	# trocas de plano por acontecimento
	if _shot < 0:
		_cut(0)
	elif _shot == 0 and hp.x > -198.0:
		_cut(1)
	elif _shot == 1 and hp.x > -152.0:
		_cut(2)
	elif _shot == 2 and _shot_t > 5.5:
		_cut(3)
	elif _shot == 3 and hp.x > -71.5:
		_cut(4)
	elif _shot == 4 and hp.x > -62.0:
		_cut(5)
	elif _shot == 5 and (hp.x > -38.0 or _shot_t > 7.0):
		_cut(6)
	# parou: espera um instante e desce
	var end := _path[_path.size() - 1]
	if _stop_t < 0.0 and Vector2(hp.x - end.x, hp.z - end.z).length() < 1.2 and spd < 0.25:
		_stop_t = 0.0
	if _stop_t >= 0.0:
		_stop_t += delta
		if _stop_t > 0.9 and _dis_t < 0.0:
			_dis_t = 0.0
			if _shot != 6:
				_cut(6)
			horse.set("scripted", false)
			player.call("dismount", true)
	if _dis_t >= 0.0:
		_dis_t += delta
		if _dis_t > HumanRig.DISMOUNT_LEN + 0.5 and _blend_t < 0.0:
			_begin_blend()
	# o cavaleiro olha os moradores ao passar
	if m:
		var tgt := Vector3.INF
		for n: NPC in [_npc_a, _npc_b]:
			if n and is_instance_valid(n):
				var to := n.global_position - hp
				if to.length() < 13.0 and to.dot(fwd) > -1.5:
					tgt = n.global_position + Vector3(0, 1.6, 0)
					break
		if _dis_t >= 0.0:
			tgt = Vector3.INF
		m.look_target = tgt
	_lines()
	# letreiro do lugar
	var card := smoothstep(4.0, 5.5, _t) * (1.0 - smoothstep(10.0, 11.5, _t))
	_card.modulate.a = card
	_card2.modulate.a = smoothstep(4.6, 6.2, _t) * (1.0 - smoothstep(10.0, 11.5, _t))
	var open := smoothstep(0.0, 1.2, _t)
	if _blend_t >= 0.0:
		open = 1.0 - smoothstep(0.0, 1.4, _blend_t)
	_layout_ui(open)
	_shake = 0.004 + 0.012 * clampf(spd / TROT, 0.0, 1.0)
	var sway := Vector3(sin(_t * 1.3) * 0.6, sin(_t * 0.9 + 1.0) * 0.4, 0) * _shake
	var head := _head()
	match _shot:
		0:
			# grua na beira da estrada: desce devagar enquanto ele se aproxima
			var k := smoothstep(0.0, 8.0, _shot_t)
			_frame(_fixed + Vector3(0, lerpf(9.0, 3.2, k), 0), hp + Vector3(0, 1.6, 0) + fwd * 2.0, lerpf(34.0, 42.0, k))
		1:
			# travelling baixo pelo lado esquerdo: cascos, poeira, o letreiro passando
			var pos := hp - rt * 3.6 + fwd * lerpf(1.4, -0.6, smoothstep(0.0, 6.0, _shot_t)) + Vector3(0, 0.8, 0)
			_frame(pos + sway, hp + Vector3(0, 1.5, 0) + fwd * 0.4, 54.0)
		2:
			# por cima do ombro: a rua da cidade se abrindo à frente
			var pos := hp - fwd * 3.3 + rt * 0.95 + Vector3(0, 2.75, 0)
			_frame(pos + sway, hp + fwd * 14.0 + Vector3(0, 1.9, 0), 55.0)
		3:
			# rosto de perto, de frente e um pouco de lado, enquanto ele olha
			var pos := head + fwd * 1.75 - rt * 1.0 + Vector3(0, -0.28, 0)
			_frame(pos + sway * 0.5, head + Vector3(0, -0.05, 0), 30.0)
		4:
			# contraplano: por trás do ombro do morador que o observa
			var n := _npc_a if _npc_a and is_instance_valid(_npc_a) else null
			if n:
				var npos := n.global_position
				var to_r := (head - npos)
				to_r.y = 0.0
				to_r = to_r.normalized()
				var side := to_r.cross(Vector3.UP).normalized()
				var pos := npos - to_r * 0.85 + side * 0.45 + Vector3(0, 1.72, 0)
				_frame(pos, head, 38.0)
			else:
				_frame(hp + rt * 5.0 + Vector3(0, 1.7, 0), head, 40.0)
		5:
			# plano geral da rua da calçada: a carroça cruza com ele
			_frame(_fixed + Vector3(0, 1.75, 0), hp + Vector3(0, 1.5, 0), 44.0)
		6:
			# plano médio do lado esquerdo: para e desce do cavalo
			var tgt2: Vector3 = player.global_position + Vector3(0, 1.1, 0)
			if _dis_t >= 0.0:
				tgt2 = (m.bone_world("hips") if m else tgt2) + Vector3(0, 0.25, 0)
			var cur := cam.global_position
			var aim := _fixed + Vector3(0, 1.6, 0)
			if _shot_t < 0.05:
				cur = aim
			_frame(cur.lerp(aim, minf(1.0, delta * 2.0)), tgt2, 46.0)
		_:
			pass
	if _blend_t >= 0.0:
		_blend_t += delta
		var k2 := smoothstep(0.0, 1.6, _blend_t)
		var gcam: Camera3D = player.get("camera")
		var gt := gcam.global_transform
		cam.global_transform = _blend_from.interpolate_with(gt, k2)
		cam.fov = lerpf(_blend_fov, gcam.fov, k2)
		if _blend_t > 1.7:
			_finish()
	if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("start"):
		if _t > 0.5 and _blend_t < 0.0:
			_skip_to_end()


## Falas durante a chegada.
func _lines() -> void:
	if _shot == 1 and not _said.has("a"):
		_said["a"] = true
	if _shot == 4 and not _said.has("b") and _npc_a and is_instance_valid(_npc_a):
		_said["b"] = true
		Game.subtitle.emit(_npc_a.display_name, "Mais um forasteiro... esse tem cara de quem sabe usar o ferro.", 4.0)
	if _dis_t > 1.0 and not _said.has("c"):
		_said["c"] = true
		Game.subtitle.emit("Felgron Alexandre", "Pedra Seca... dizem que o xerife paga bem por homens que sabem atirar.", 5.0)


func _begin_blend() -> void:
	_blend_t = 0.0
	_blend_from = cam.global_transform
	_blend_fov = cam.fov
	# a câmera do jogo já fica atrás dele, olhando para onde ele olha
	var m: HumanoidModel = player.get("model")
	player.set("cinematic", false)
	player.set("yaw", m.rotation.y if m else horse.rotation.y)
	player.set("pitch", -0.12)
	var cr: Node3D = player.get("cam_rig")
	if cr:
		cr.global_position = player.global_position + Vector3(0, 1.62, 0)


func _skip_to_end() -> void:
	var end := _path[_path.size() - 1]
	var d := (end - _path[_path.size() - 2]).normalized()
	horse.set("scripted", false)
	horse.velocity = Vector3.ZERO
	horse.set("_speed", 0.0)
	horse.global_position = end + Vector3(0, 0.3, 0)
	horse.rotation.y = atan2(-d.x, -d.z)
	if player.get("dismounting") > 0.0:
		player.set("dismounting", 0.0001)
	elif player.get("mounted"):
		player.call("dismount")
	player.set("cinematic", false)
	player.set("yaw", horse.rotation.y)
	if not _said.has("c"):
		_said["c"] = true
		Game.subtitle.emit("Felgron Alexandre", "Pedra Seca... dizem que o xerife paga bem por homens que sabem atirar.", 5.0)
	_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	if Dialogues.inst:
		Dialogues.inst.quiet = false
	player.set("cinematic", false)
	horse.set("scripted", false)
	var gcam: Camera3D = player.get("camera")
	gcam.current = true
	var m: HumanoidModel = player.get("model")
	if m:
		m.look_target = Vector3.INF
	finished.emit()
	queue_free()
