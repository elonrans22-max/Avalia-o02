class_name Dialogues
extends Node
## Conversas entre moradores: de tempos em tempos junta dois moradores que
## estão perto um do outro (e perto do jogador), eles param, se viram um para
## o outro e trocam falas. Cada fala aparece num balão sobre a cabeça de quem
## fala, com murmúrio de voz (masculina ou feminina) e, se o jogador está
## perto, também na legenda. Um tiro ou um susto interrompe a conversa.
## Cavaleiros cumprimentam quem passa e falam com o jogador.

static var inst: Dialogues

## Conversas originais: falas alternadas, começando por quem puxou assunto.
const CONVERSATIONS := [
	["Viu o céu hoje? Nem uma nuvem há três semanas.", "O açude do rancho já mostra o fundo. Se não chover até o fim do mês, vendo o gado.", "Vender pra quem? Ninguém tem dinheiro nessa poeira."],
	["O trem das duas chegou atrasado de novo.", "Dizem que tinha vaca deitada no trilho lá pros lados da ponte.", "Vaca ou bandido fingindo de vaca?"],
	["Ouvi tiro de madrugada, pros lados do desfiladeiro.", "Eu também. O xerife diz que é caçador de coiote.", "Caçador de coiote não atira seis vezes seguidas."],
	["O catavento da entrada tá rangendo que nem porta de igreja.", "É a falta de graxa. O ferreiro prometeu subir lá semana que vem.", "Semana que vem ele prometeu na semana passada."],
	["Vai ao baile de sábado no salão?", "Se o pianista estiver sóbrio, vou.", "Então fica em casa."],
	["Quanto o armazém tá pedindo no saco de farinha?", "Dois dólares. Um roubo de luva branca.", "Mais barato que o roubo de revólver na estrada norte."],
	["Chegou carta da minha irmã pelo correio do trem.", "Boas notícias?", "Casou com um mascate de tônico milagroso. Diz que cura até saudade."],
	["Esse vento não para nunca.", "Vento seco é bom pra secar roupa e ruim pro juízo.", "Ontem um redemoinho levou meu chapéu até a cerca do cemitério."],
	["Tem forasteiro novo na cidade.", "Aquele de chapéu? Anda armado até pra ir ao poço.", "Aqui todo mundo anda. A diferença é saber quando não sacar."],
	["O preço do boi caiu de novo na estação.", "Culpa da estrada de ferro: trazem gado do sul mais barato.", "Antes a gente tocava a boiada a cavalo. Era mais honesto, e mais cansativo."],
	["Meu cavalo perdeu uma ferradura na subida.", "Leva no ferreiro antes que manque de vez.", "Levo, mas ele cobra como se a ferradura fosse de prata."],
	["Dizem que acharam ouro no riacho seco.", "Todo ano alguém acha ouro no riacho seco.", "E todo ano alguém volta de lá só com areia nas botas."],
	["A professora pediu ajuda pra consertar o telhado da escola.", "Eu levo umas tábuas do celeiro velho.", "Eu levo os pregos. E a desculpa, se chover dentro."],
	["Bom dia! Já tomou café?", "Café do salão? Aquilo é lama com açúcar.", "Pelo menos é lama quente."],
]

const GREETINGS := ["Bom dia!", "Boa tarde!", "Tudo em paz?", "Como vai a família?", "Que calorão, hein?", "Cuidado com a poeira!"]
const REPLIES := ["Bom dia pra você também!", "Tudo em paz, graças a Deus.", "Vai bem, obrigado!", "Calor de rachar.", "Até mais ver!"]
const RIDER_TO_PLAYER := ["Licença, forasteiro.", "Abre caminho, amigo!", "Bonito cavalo o seu... ah, você está a pé.", "Bom dia. A estrada tá tranquila pro leste?", "Cuidado na estrada norte, tem gente estranha por lá."]

var _cd := 6.0
var quiet := false          # sem legendas (durante a cinemática)
var _talks: Array = []     # [a, b, lines, idx, timer]
var _bubbles := {}         # speaker -> Label3D


func _ready() -> void:
	inst = self


## Balão de fala sobre a cabeça de quem fala (sem som nem legenda).
func bubble(who: Node3D, text: String, dur: float) -> void:
	if who == null or not is_instance_valid(who):
		return
	var lbl: Label3D = _bubbles.get(who)
	if lbl == null or not is_instance_valid(lbl):
		lbl = Label3D.new()
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 44
		lbl.pixel_size = 0.0042
		lbl.outline_size = 16
		lbl.modulate = Color(1.0, 0.97, 0.88)
		lbl.outline_modulate = Color(0.08, 0.06, 0.05, 1.0)
		lbl.width = 560.0
		lbl.visibility_range_end = 28.0
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.no_depth_test = false
		lbl.fixed_size = false
		lbl.render_priority = 2
		lbl.position = Vector3(0, 2.4, 0)
		who.add_child(lbl)
		_bubbles[who] = lbl
	lbl.text = text
	lbl.visible = true
	lbl.set_meta("t", dur)


## Fala avulsa sem gravação: balão, murmúrio e legenda.
func say(who: Node3D, speaker_name: String, text: String, female := false, dur := 0.0) -> void:
	if who == null or not is_instance_valid(who):
		return
	if dur <= 0.0:
		dur = clampf(1.2 + text.length() * 0.055, 1.8, 5.0)
	bubble(who, text, dur)
	var voice := "talk_%s%d" % ["f" if female else "m", randi() % 3]
	Sfx.play_3d(voice, who.global_position + Vector3(0, 1.6, 0), -6.0, 0.12, 30.0)
	var p: Node3D = Game.player
	if p and not quiet and p.global_position.distance_to(who.global_position) < 13.0:
		Game.subtitle.emit(speaker_name, text, dur)


## Voz (m0..m2 / f0..f2) de um morador: a da ficha dele, ou uma fixa pelo nome.
static func voice_of(n: Node) -> String:
	var life: Variant = n.get("life")
	if life != null and life is Object and str((life as Object).get("voice")) != "":
		return str((life as Object).get("voice"))
	var fem := false
	var m: Variant = n if n is HumanoidModel else n.get("model")
	if m is HumanoidModel:
		fem = (m as HumanoidModel).dress or (m as HumanoidModel).hat_style == 4
	return ("f%d" % (absi(hash(str(n.name))) % 4)) if fem else ("m%d" % (absi(hash(str(n.name))) % 5))


## Fala gravada se existir (inglês com tradução na legenda); senão o texto.
func voiced(who: Node3D, speaker_name: String, id: String, fallback: String, female := false) -> float:
	if Voices.has(id):
		return Voices.speak(who, speaker_name, id, voice_of(who), Voices._pitch_of(who))
	say(who, speaker_name, fallback, female)
	return clampf(1.2 + fallback.length() * 0.055, 1.8, 5.0)


func _process(delta: float) -> void:
	# balões somem sozinhos
	for who: Variant in _bubbles.keys():
		var lbl: Label3D = _bubbles[who]
		if not is_instance_valid(lbl):
			_bubbles.erase(who)
			continue
		if lbl.visible:
			var t: float = float(lbl.get_meta("t", 0.0)) - delta
			lbl.set_meta("t", t)
			lbl.modulate.a = clampf(t / 0.3, 0.0, 1.0)
			lbl.outline_modulate.a = lbl.modulate.a
			if t <= 0.0:
				lbl.visible = false
	_run_talks(delta)
	_cd -= delta
	if _cd <= 0.0:
		_cd = randf_range(4.0, 8.0)
		_try_start()


func _is_free(n: Node) -> bool:
	if not is_instance_valid(n) or not (n is NPC):
		return false
	var npc := n as NPC
	if npc.mind and (npc.mind.arrested or npc.mind.hunted):
		return false
	return npc.role == "civilian" and not npc.hostile and (npc.state == "idle" or npc.state == "wander")


func _try_start() -> void:
	var p: Node3D = Game.player
	if p == null or _talks.size() >= 3:
		return
	var near: Array[NPC] = []
	for n in get_tree().get_nodes_in_group("npcs"):
		if _is_free(n) and (n as Node3D).global_position.distance_to(p.global_position) < 45.0:
			near.append(n as NPC)
	near.shuffle()
	for a in near:
		for b in near:
			if a == b:
				continue
			if a.global_position.distance_to(b.global_position) < 7.0:
				_start(a, b)
				return


## Quantas conversas gravadas existem (conv_NN_0, conv_NN_1...).
static var _conv_count := -1


static func conv_count() -> int:
	if _conv_count < 0:
		_conv_count = 0
		while Voices.has("conv_%02d_0" % _conv_count):
			_conv_count += 1
	return _conv_count


func _start(a: NPC, b: NPC) -> void:
	var lines: Array = []
	var cn := conv_count()
	if cn > 0:
		var k := randi() % cn
		var j := 0
		while Voices.has("conv_%02d_%d" % [k, j]):
			lines.append("conv_%02d_%d" % [k, j])
			j += 1
	else:
		var k := randi() % CONVERSATIONS.size()
		lines = (CONVERSATIONS[k] as Array).duplicate()
	for n: NPC in [a, b]:
		n.state = "talk"
		n.talk_partner = b if n == a else a
	_talks.append([a, b, lines, 0, 0.6])


func _female(n: NPC) -> bool:
	return n.model != null and (n.model.dress or n.model.hat_style == 4)


func _run_talks(delta: float) -> void:
	for i in range(_talks.size() - 1, -1, -1):
		var t: Array = _talks[i]
		var a: NPC = t[0] if is_instance_valid(t[0]) else null
		var b: NPC = t[1] if is_instance_valid(t[1]) else null
		# alguém saiu da conversa (tiro, morte, susto): acaba
		if a == null or b == null or a.state != "talk" or b.state != "talk":
			for n: NPC in [a, b]:
				if n:
					n.talk_partner = null
					if n.state == "talk":
						n.state = "idle"
						n._wait = 2.0
			_talks.remove_at(i)
			continue
		t[4] = float(t[4]) - delta
		if float(t[4]) > 0.0:
			continue
		var lines: Array = t[2]
		var idx: int = t[3]
		if idx >= lines.size():
			for n: NPC in [a, b]:
				n.state = "idle"
				n.talk_partner = null
				n._wait = randf_range(2.0, 6.0)
			_talks.remove_at(i)
			continue
		var spk: NPC = a if idx % 2 == 0 else b
		var text: String = lines[idx]
		var dur := 0.0
		if text.begins_with("conv_"):
			dur = Voices.speak(spk, spk.display_name, text, voice_of(spk), Voices._pitch_of(spk))
			# quem ouve se contagia: tristeza, preocupação, susto e raiva
			var lis: NPC = b if spk == a else a
			var emo := Voices.emotion(text)
			if lis.model and emo in ["sad", "worry", "fear", "surprise", "angry", "suspicious"]:
				lis.model.set_emotion(emo, 0.6, dur + 2.0)
			elif lis.model and emo in ["happy", "laugh"]:
				lis.model.set_emotion("happy", 0.7, dur + 2.0)
			# mãos acompanham a fala; quem ouve concorda com a cabeça
			if spk.mind and randf() < 0.45:
				var g: int = [GestureRig.Gest.SHRUG, GestureRig.Gest.POINT, GestureRig.Gest.SHRUG][randi() % 3]
				if emo == "angry":
					g = GestureRig.Gest.ANGRY
				elif emo == "sad":
					g = GestureRig.Gest.SAD
				spk.mind.gesture(g, minf(dur, GestureRig.GEST_LEN[g] * 1.5))
			if lis.mind and randf() < 0.5:
				get_tree().create_timer(dur * 0.6).timeout.connect(func() -> void:
					if is_instance_valid(lis) and lis.state == "talk":
						lis.mind.shot(GestureRig.Shot.NOD))
		else:
			dur = clampf(1.4 + text.length() * 0.06, 2.0, 5.5)
			say(spk, spk.display_name, text, _female(spk), dur)
		# quem ouve às vezes ri da última fala
		if idx == lines.size() - 1:
			var other: NPC = b if spk == a else a
			if randf() < 0.55:
				get_tree().create_timer(dur * 0.85).timeout.connect(func() -> void:
					if is_instance_valid(other) and other.state == "talk":
						laugh(other))
		t[3] = idx + 1
		t[4] = dur + 0.35


## Risada (masculina ou feminina) de um morador.
func laugh(n: Node3D) -> void:
	var fem := voice_of(n).begins_with("f")
	Sfx.play_3d("laugh_f" if fem else "laugh_m", n.global_position + Vector3(0, 1.6, 0), -4.0, 0.12, 35.0)
	var m: Variant = n.get("model")
	if m is HumanoidModel:
		(m as HumanoidModel).laugh(1.8)
		(m as HumanoidModel).set_emotion("happy", 1.0, 4.0)


## Cavaleiro passando por um pedestre: cumprimento e resposta.
func greet(rider: Node3D, rider_name: String, ped: NPC) -> void:
	if not _is_free(ped):
		return
	var gi := randi() % GREETINGS.size()
	var d := voiced(rider, rider_name, "greet_%d" % gi, GREETINGS[gi])
	var ri := randi() % REPLIES.size()
	var fem := _female(ped)
	get_tree().create_timer(d + 0.2).timeout.connect(func() -> void:
		if is_instance_valid(ped) and ped.state != "dead":
			voiced(ped, ped.display_name, "reply_%d" % ri, REPLIES[ri], fem))
