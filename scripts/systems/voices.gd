class_name Voices
extends RefCounted
## Falas gravadas em inglês americano (vozes sintetizadas offline e tratadas;
## ver tools/gen_voices.py). Cada fala tem um id e existe em várias vozes:
## m0..m2 (homens) e f0..f2 (mulheres). O texto aparece no balão e na
## legenda (com a tradução).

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
	for v in ["0", "1", "2"]:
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
		(m as HumanoidModel).talking = dur
	if Dialogues.inst:
		Dialogues.inst.bubble(who, en, dur)
	var pl: Node3D = Game.player
	if pl and pl.global_position.distance_to(who.global_position) < 14.0 and (Dialogues.inst == null or not Dialogues.inst.quiet):
		var tr := translation(id)
		Game.subtitle.emit(speaker, en + ("\n(" + tr + ")" if tr != "" else ""), dur)
	return dur


## Fala de um morador conforme a profissão (ou um cumprimento).
static func say_job(n: Node3D, job: String, voice: String, speaker: String) -> float:
	var cat := "greet"
	var map := {"barman": "bartender", "garçonete": "waiter", "cozinheiro": "cook", "pianista": "piano", "barbeiro": "barber",
		"recepcionista": "hotel", "arrumadeira": "maid", "agente do correio": "post", "carteiro": "post", "telegrafista": "post",
		"padre": "priest", "caixa do banco": "bank", "ferreiro": "smith", "comerciante": "store", "dona da pensão": "rosa",
		"ajudante do xerife": "deputy", "preso": "prisoner", "costureira": "store", "editor": "store", "agente funerário": "undertaker",
		"enfermeira": "nurse", "armeiro": "smith", "vigia": "deputy", "xerife": "deputy", "armeira": "store",
		"médico": "nurse", "tipógrafo": "store", "gerente do banco": "bank"}
	if map.has(job):
		cat = map[job]
	var hr: float = Game.time_of_day
	var options: Array[String] = ids(cat)
	if cat == "greet":
		options = ids("morning" if hr < 12.0 else ("evening" if hr >= 18.0 else "greet"))
	if options.is_empty():
		options = ids("greet")
	if options.is_empty():
		return 0.0
	return speak(n, speaker, options[randi() % options.size()], voice, _pitch_of(n))


static func _pitch_of(n: Node) -> float:
	return 0.94 + float(hash(n.name) % 100) * 0.0012
