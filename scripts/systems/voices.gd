class_name Voices
extends RefCounted
## Falas gravadas em inglês americano (vozes sintetizadas offline e tratadas;
## ver tools/gen_voices.py). Cada fala tem um id e existe em várias vozes:
## m0..m4 (homens) e f0..f3 (mulheres). O texto aparece no balão e na
## legenda (inglês, tradução ou os dois, conforme Game.subtitles). Cada fala
## tem uma emoção, que aparece no rosto e no corpo de quem fala, e um
## envelope de sincronia labial (audio/voice/lipsync.json).

static var _index := {}       # "id" -> {"en": texto, "pt": tradução}
static var _loaded := false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var f := FileAccess.open("res://audio/voice/lines.json", FileAccess.READ)
	if f == null:
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	if data is Dictionary:
		_index = data


static func has(id: String) -> bool:
	_load()
	return _index.has(id)


static func text(id: String) -> String:
	_load()
	var e: Dictionary = _index.get(id, {})
	return str(e.get("en", ""))


static func emotion(id: String) -> String:
	_load()
	var e: Dictionary = _index.get(id, {})
	return str(e.get("emo", ""))


static func translation(id: String) -> String:
	_load()
	var e: Dictionary = _index.get(id, {})
	return str(e.get("pt", ""))


## Ids de uma categoria (ex.: "greet", "bartender").
static func ids(prefix: String) -> Array[String]:
	_load()
	var out: Array[String] = []
	for k: String in _index:
		if k.begins_with(prefix + "_"):
			out.append(k)
	out.sort()
	return out


static func stream(id: String, voice: String) -> AudioStream:
	var path := "res://audio/voice/%s_%s.ogg" % [id, voice]
	if ResourceLoader.exists(path):
		return load(path)
	# a voz pedida não existe: usa a primeira do mesmo sexo
	var g := voice.substr(0, 1)
	for v in ["0", "1", "2", "3", "4"]:
		var p2 := "res://audio/voice/%s_%s%s.ogg" % [id, g, v]
		if ResourceLoader.exists(p2):
			return load(p2)
	return null


## Toca a fala na posição de quem fala, com balão e legenda. Devolve a duração.
static func speak(who: Node3D, speaker: String, id: String, voice: String, pitch := 1.0) -> float:
	_load()
	if who == null or not is_instance_valid(who):
		return 0.0
	var en := text(id)
	if en == "":
		return 0.0
	var st := stream(id, voice)
	var dur := clampf(1.0 + en.length() * 0.06, 1.6, 6.0)
	if st:
		dur = st.get_length() / pitch + 0.4
		var p := AudioStreamPlayer3D.new()
		p.stream = st
		p.unit_size = 6.0
		p.max_distance = 45.0
		p.volume_db = -1.0
		p.max_db = 0.0
		p.pitch_scale = pitch
		p.bus = "Master"
		p.attenuation_filter_cutoff_hz = 6000.0
		who.add_child(p)
		p.position = Vector3(0, 1.6, 0)
		p.play()
		p.finished.connect(p.queue_free)
	var m: Variant = who.get("model")
	if m is HumanoidModel:
		var hm := m as HumanoidModel
		hm.talking = dur
		# a boca acompanha o áudio e o rosto mostra a emoção da fala
		hm.lip_sync(_path_key(st), pitch)
		var emo := emotion(id)
		if emo != "" and emo != "neutral":
			if emo == "laugh":
				hm.set_emotion("happy", 1.0, dur + 1.5)
				hm.laugh(minf(dur, 2.5))
			else:
				hm.set_emotion(emo, 1.0, dur + 2.5)
	var tr := translation(id)
	if Dialogues.inst:
		Dialogues.inst.bubble(who, tr if Game.subtitles == 3 and tr != "" else en, dur)
	var pl: Node3D = Game.player
	if Game.subtitles > 0 and pl and pl.global_position.distance_to(who.global_position) < 14.0 and (Dialogues.inst == null or not Dialogues.inst.quiet):
		var line := en
		if Game.subtitles == 2 and tr != "":
			line = en + "\n(" + tr + ")"
		elif Game.subtitles == 3 and tr != "":
			line = tr
		Game.subtitle.emit(speaker, line, dur)
	return dur


## Chave da sincronia labial ("id_voz") a partir do arquivo de áudio.
static func _path_key(st: AudioStream) -> String:
	if st == null:
		return ""
	return st.resource_path.get_file().get_basename()


## Fala de um morador conforme a profissão (ou um cumprimento).
static func say_job(n: Node3D, job: String, voice: String, speaker: String) -> float:
	var cat := "greet"
	var map := {"barman": "bartender", "garçonete": "waiter", "cozinheiro": "cook", "pianista": "piano", "barbeiro": "barber",
		"recepcionista": "hotel", "arrumadeira": "maid", "agente do correio": "post", "carteiro": "post", "telegrafista": "post",
		"padre": "priest", "caixa do banco": "bank", "ferreiro": "smith", "comerciante": "store", "dona da pensão": "rosa",
		"ajudante do xerife": "deputy", "preso": "prisoner", "costureira": "store", "editor": "store", "agente funerário": "undertaker",
		"enfermeira": "nurse", "armeiro": "smith", "vigia": "deputy", "xerife": "deputy", "armeira": "store",
		"médico": "nurse", "tipógrafo": "store", "gerente do banco": "bank", "cavalariço": "stable",
		"viajante": "traveler", "vaqueiro": "cowboy", "rancheiro": "cowboy", "fazendeiro": "farmer", "jogador": "gambler"}
	if map.has(job):
		cat = map[job]
	var hr: float = Game.time_of_day
	var options: Array[String] = ids(cat)
	if cat == "greet":
		options = ids("morning" if hr < 12.0 else ("evening" if hr >= 18.0 else "greet"))
		# moradores às vezes dão uma dica sobre a cidade
		if job == "" and randf() < 0.45:
			options = ids("info")
	if options.is_empty():
		options = ids("greet")
	if options.is_empty():
		return 0.0
	return speak(n, speaker, options[randi() % options.size()], voice, _pitch_of(n))


## Cada personagem tem um tom de voz próprio (mais grave ou mais agudo).
static func _pitch_of(n: Node) -> float:
	return 0.91 + float(absi(hash(str(n.name))) % 100) * 0.0018
