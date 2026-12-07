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
]
const LOOPS := ["wind_loop", "crickets_loop", "train_loop", "fire_loop",
	"wind_howl_loop", "dust_loop", "windmill_loop", "train_idle_loop",
	"music_theme", "music_saloon", "music_duel", "wagon_loop",
	"saloon_crowd_loop", "rain_loop", "rain_roof_loop"]

var streams := {}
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
	for i in 24:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 12.0
		p.max_distance = 400.0
		p.attenuation_filter_cutoff_hz = 9000.0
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


func play_3d(n: String, pos: Vector3, vol_db := 0.0, pitch_var := 0.08, max_dist := 400.0) -> void:
	if not streams.has(n):
		return
	var best: AudioStreamPlayer3D = null
	for p in pool3d:
		if not p.playing:
			best = p
			break
	if best == null:
		best = pool3d[randi() % pool3d.size()]
	best.stream = streams[n]
	best.global_position = pos
	best.volume_db = vol_db
	best.max_distance = max_dist
	best.pitch_scale = (1.0 + randf_range(-pitch_var, pitch_var)) * clampf(Engine.time_scale * 0.6 + 0.4, 0.4, 1.0)
	best.play()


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
		wind.volume_db = lerpf(-22.0, -9.0, clampf(g + high * 0.3, 0.0, 1.0))
		wind.pitch_scale = 0.85 + 0.3 * g
	if howl.playing:
		howl.volume_db = lerpf(-60.0, -15.0, clampf((g - 0.55) / 0.45 + high * 0.5, 0.0, 1.0))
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
