extends Node
## Gerenciador de áudio: sons 2D/3D com pool, música e ambiente.

const SOUNDS := [
	"revolver", "rifle", "ricochet", "empty", "reload", "lever", "hoof", "step",
	"coyote", "neigh", "whistle", "bell", "cash", "hurt", "scream", "punch",
	"train_whistle", "cock", "gate", "casing", "whiz", "wind_gust", "train_bell",
	"station_bell", "steam_hiss", "brake_squeal", "conductor",
	"talk_m0", "talk_m1", "talk_m2", "talk_f0", "talk_f1", "talk_f2",
	"church_bell", "door_open", "door_close", "door_swing", "door_locked",
	"laugh_m", "laugh_f", "laugh_m2", "laugh_f2", "glass_clink", "thunder",
	"bone_rattle", "teeth_chatter", "skel_whistle",
]
const LOOPS := ["wind_loop", "crickets_loop", "train_loop", "fire_loop",
	"wind_howl_loop", "dust_loop", "windmill_loop", "train_idle_loop", "rail_loop",
	"music_theme", "music_saloon", "music_duel", "wagon_loop",
	"saloon_crowd_loop", "rain_loop", "rain_roof_loop", "flies_loop"]

## Sons com várias gravações: cada vez toca uma diferente.
const VARIANTS := ["revolver", "rifle", "step_dirt", "step_dirt_h", "step_wood", "step_wood_h", "spur", "train_chuff",
	"cow_moo", "cow_snort", "grass_tear", "vulture_hiss", "wing_flap"]
## Sons ouvidos de longe (sino, trem, trovão...) caem devagar com a distância.
const FAR := ["thunder", "church_bell", "train_whistle", "coyote", "station_bell", "train_bell",
	"brake_squeal", "steam_hiss", "conductor", "wind_gust", "cow_moo"]
## Distância (m) em que o som está no volume nominal; abaixo dela ele sobe
## pouco (o teto é max_db = 0). Sons pequenos usam distâncias curtas.
const UNIT := {"step": 3.0, "step_dirt": 3.0, "step_dirt_h": 3.0, "step_wood": 3.0, "step_wood_h": 3.0,
	"spur": 2.0, "cock": 3.0, "lever": 3.0, "gate": 3.0, "casing": 2.0, "whiz": 3.0, "empty": 3.0,
	"revolver": 10.0, "rifle": 12.0, "bone_rattle": 2.5, "teeth_chatter": 2.0, "skel_whistle": 5.0,
	"grass_tear": 1.5, "cow_snort": 3.0, "vulture_hiss": 2.5, "wing_flap": 4.0}
## Ajuste fino de volume por som (dB), somado ao que quem chama pede.
const TRIM := {"revolver": -14.0, "rifle": -14.0, "wind_gust": -4.0, "ricochet": -4.0, "hoof": -2.0}

var streams := {}
var stat_steps := 0
var stat_wood := 0
var stat_shots := 0
var _var := {}
var pool3d: Array[AudioStreamPlayer3D] = []
var pool2d: Array[AudioStreamPlayer] = []
var music: AudioStreamPlayer
var wind: AudioStreamPlayer
var crickets: AudioStreamPlayer
var howl: AudioStreamPlayer
var _gust_cd := 6.0
var music_target_db := -8.0
var _music_name := ""
var _reverb: AudioEffectReverb
var indoor := 0.0            # 0 na rua, 1 dentro de um prédio (reverberação)
var _inside := 0.0
var _inside_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in SOUNDS:
		_load(n, false)
	for n in LOOPS:
		_load(n, true)
	for g: String in VARIANTS:
		var list: Array = []
		for k in ["", "_0", "_1", "_2", "_3", "_4"]:
			var nm: String = g + k
			if not streams.has(nm):
				_load(nm, false)
			if streams.has(nm):
				list.append(streams[nm])
		if not list.is_empty():
			_var[g] = list
			streams[g] = list[0]
	for i in 28:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 6.0
		p.max_db = 0.0
		p.max_distance = 400.0
		p.attenuation_filter_cutoff_hz = 9000.0
		p.attenuation_filter_db = -18.0
		add_child(p)
		pool3d.append(p)
	for i in 8:
		var p2 := AudioStreamPlayer.new()
		add_child(p2)
		pool2d.append(p2)
	music = AudioStreamPlayer.new()
	music.volume_db = -80.0
	add_child(music)
	wind = AudioStreamPlayer.new()
	wind.volume_db = -14.0
	add_child(wind)
	crickets = AudioStreamPlayer.new()
	crickets.volume_db = -80.0
	add_child(crickets)
	howl = AudioStreamPlayer.new()
	howl.volume_db = -80.0
	add_child(howl)
	# reverberação de sala, ligada quando o jogador entra num prédio
	_reverb = AudioEffectReverb.new()
	_reverb.room_size = 0.45
	_reverb.damping = 0.6
	_reverb.dry = 1.0
	_reverb.wet = 0.0
	_reverb.spread = 0.8
	AudioServer.add_bus_effect(0, _reverb)
	# segura os picos: tiros perto, vários sons juntos e o trovão não estouram
	var comp := AudioEffectCompressor.new()
	comp.threshold = -14.0
	comp.ratio = 3.0
	comp.attack_us = 2500.0
	comp.release_ms = 220.0
	comp.gain = 0.0
	AudioServer.add_bus_effect(0, comp)
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -1.0
	lim.release = 0.12
	AudioServer.add_bus_effect(0, lim)


## Som em laço preso a um nó (piano, burburinho do saloon, chuva no telhado).
func loop_at(parent: Node3D, n: String, pos: Vector3, vol_db := 0.0, unit := 6.0, max_dist := 60.0) -> AudioStreamPlayer3D:
	if not streams.has(n):
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = streams[n]
	p.unit_size = unit
	p.max_distance = max_dist
	p.volume_db = vol_db
	p.attenuation_filter_cutoff_hz = 5000.0
	parent.add_child(p)
	p.position = pos
	p.autoplay = true
	if p.is_inside_tree():
		p.play()
	return p


func _load(n: String, loop: bool) -> void:
	var path := "res://audio/%s.wav" % n
	if not ResourceLoader.exists(path):
		return
	var s = load(path)
	if s is AudioStreamWAV and loop:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		# 16 bits mono: 2 bytes por amostra
		w.loop_end = int(w.data.size() / 2) if w.data.size() > 0 else 0
	streams[n] = s


func play_3d(n: String, pos: Vector3, vol_db := 0.0, pitch_var := 0.08, max_dist := 400.0, pitch := 1.0) -> void:
	if not streams.has(n):
		return
	var best: AudioStreamPlayer3D = null
	for p in pool3d:
		if not p.playing:
			best = p
			break
	if best == null:
		best = pool3d[randi() % pool3d.size()]
	if n == "revolver" or n == "rifle":
		stat_shots += 1
	var list: Array = _var.get(n, [])
	best.stream = list[randi() % list.size()] if list.size() > 1 else streams[n]
	best.global_position = pos
	best.volume_db = vol_db + float(TRIM.get(n, 0.0))
	best.unit_size = 12.0 if n in FAR else float(UNIT.get(n, 6.0))
	best.max_distance = max_dist
	best.pitch_scale = pitch * (1.0 + randf_range(-pitch_var, pitch_var)) * clampf(Engine.time_scale * 0.6 + 0.4, 0.4, 1.0)
	best.play()


## Passo de alguém: madeira (calçadas, varandas, assoalho) ou terra, mais
## forte correndo; o jogador às vezes faz as esporas tilintarem.
func footstep(pos: Vector3, speed: float, is_player := false) -> void:
	var wood := _is_wood(pos)
	stat_steps += 1
	if wood:
		stat_wood += 1
	var heavy := speed > 3.2
	var n := ("step_wood" if wood else "step_dirt") + ("_h" if heavy else "")
	var vol := lerpf(-15.0, -7.0, clampf((speed - 0.8) / 6.0, 0.0, 1.0))
	if not is_player:
		vol -= 2.0
	play_3d(n, pos + Vector3(0, 0.05, 0), vol, 0.07, 32.0)
	if is_player and randf() < (0.3 if speed < 3.0 else 0.55):
		play_3d("spur", pos + Vector3(0, 0.15, 0), vol - 5.0, 0.1, 14.0)


func _is_wood(pos: Vector3) -> bool:
	if TownLife.inst and TownLife.place_at(pos) != null:
		return true
	if Game.terrain:
		var dy: float = pos.y - float(Game.terrain.get_height(pos.x, pos.z))
		return dy > 0.12 and dy < 2.5
	return false


func play_2d(n: String, vol_db := 0.0, pitch := 1.0) -> void:
	if not streams.has(n):
		return
	for p in pool2d:
		if not p.playing:
			p.stream = streams[n]
			p.volume_db = vol_db
			p.pitch_scale = pitch
			p.play()
			return


func play_music(n: String, vol_db := -8.0) -> void:
	if _music_name == n and music.playing:
		music_target_db = vol_db
		return
	if not streams.has(n):
		return
	_music_name = n
	music.stream = streams[n]
	music.volume_db = -40.0
	music_target_db = vol_db
	music.play()


func stop_music() -> void:
	music_target_db = -80.0
	_music_name = ""


## Ao fechar o jogo, para tudo que está tocando para o servidor de áudio
## soltar os sons em laço (senão eles ficam presos na saída).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		stop_all()


func stop_all() -> void:
	for p: AudioStreamPlayer in [music, wind, crickets, howl]:
		if p:
			p.stop()
			p.stream = null
	for p in pool2d:
		p.stop()
	for p in pool3d:
		p.stop()


## Sai do jogo depois de soltar os sons (usado pelo menu e pelos testes).
func quit_game() -> void:
	stop_all()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()


func start_ambience() -> void:
	if streams.has("wind_loop") and not wind.playing:
		wind.stream = streams["wind_loop"]
		wind.play()
	if streams.has("wind_howl_loop") and not howl.playing:
		howl.stream = streams["wind_howl_loop"]
		howl.play()
	if streams.has("crickets_loop") and not crickets.playing:
		crickets.stream = streams["crickets_loop"]
		crickets.play()


func _process(delta: float) -> void:
	var rd := delta / maxf(Engine.time_scale, 0.05)
	music.volume_db = move_toward(music.volume_db, music_target_db, rd * 12.0)
	if music_target_db <= -79.0 and music.volume_db <= -79.0 and music.playing:
		music.stop()
	var night := Game.is_night()
	crickets.volume_db = move_toward(crickets.volume_db, -12.0 if night else -80.0, rd * 10.0)
	# vento: o volume acompanha as rajadas; nas fortes entra o uivo agudo e,
	# de vez em quando, uma lufada que passa de um lado para o outro
	var g: float = Game.wind_gust
	var high := 0.0
	if Game.player:
		high = clampf((Game.player.global_position.y - 20.0) / 60.0, 0.0, 1.0)
	if wind.playing:
		wind.volume_db = lerpf(-21.0, -9.0, clampf(g + high * 0.3, 0.0, 1.0))
		wind.pitch_scale = 0.92 + 0.12 * g
	if howl.playing:
		howl.volume_db = lerpf(-60.0, -19.0, clampf((g - 0.55) / 0.45 + high * 0.5, 0.0, 1.0))
	_gust_cd -= rd
	if _gust_cd <= 0.0 and Game.started:
		_gust_cd = randf_range(9.0, 22.0) * (1.4 - g)
		if Game.player:
			var side := Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1)).normalized() * 25.0
			play_3d("wind_gust", (Game.player as Node3D).global_position + side, -8.0 + g * 6.0, 0.15, 120.0)
	music.pitch_scale = clampf(Engine.time_scale * 0.5 + 0.5, 0.5, 1.0)
	# dentro de casa: eco da sala e o vento lá fora fica abafado
	_inside_t -= rd
	if _inside_t <= 0.0:
		_inside_t = 0.25
		_inside = 0.0
		if Game.player and TownLife.inst and TownLife.place_at((Game.player as Node3D).global_position) != null:
			_inside = 1.0
	indoor = move_toward(indoor, _inside, rd * 2.0)
	_reverb.wet = 0.16 * indoor
	if wind.playing:
		wind.volume_db -= 10.0 * indoor
	if howl.playing:
		howl.volume_db -= 12.0 * indoor
