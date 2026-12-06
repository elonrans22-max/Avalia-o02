extends Node
## Gerenciador de áudio: sons 2D/3D com pool, música e ambiente.

const SOUNDS := [
	"revolver", "rifle", "ricochet", "empty", "reload", "lever", "hoof", "step",
	"coyote", "neigh", "whistle", "bell", "cash", "hurt", "scream", "punch",
	"train_whistle",
]
const LOOPS := ["wind_loop", "crickets_loop", "train_loop", "fire_loop",
	"music_theme", "music_saloon", "music_duel"]

var streams := {}
var pool3d: Array[AudioStreamPlayer3D] = []
var pool2d: Array[AudioStreamPlayer] = []
var music: AudioStreamPlayer
var wind: AudioStreamPlayer
var crickets: AudioStreamPlayer
var music_target_db := -8.0
var _music_name := ""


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


func start_ambience() -> void:
	if streams.has("wind_loop") and not wind.playing:
		wind.stream = streams["wind_loop"]
		wind.play()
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
	music.pitch_scale = clampf(Engine.time_scale * 0.5 + 0.5, 0.5, 1.0)
