extends Node
## Estado global do jogo: dinheiro, honra, procurado, hora do dia, inventário,
## qualidade gráfica e salvamento. Também registra os controles.

signal money_changed(value: int)
signal honor_changed(value: int)
signal wanted_changed(level: int, bounty: int)
signal notify(text: String)
signal subtitle(speaker: String, text: String, duration: float)
signal objective_changed(text: String)
signal quality_changed(level: int)
signal gunshot(pos: Vector3, by_player: bool)
signal player_killed_npc(npc: Node, role: String)

const SAVE_PATH := "user://savegame.cfg"
const QUALITY_NAMES := ["Baixa", "Média", "Alta", "Ultra"]

var money: int = 40
var honor: int = 0
var pelts: int = 0
var tonics: int = 2
var focus_tonics: int = 1
var ammo_reserve := {"revolver": 36, "rifle": 24}
var has_rifle := true

var wanted: int = 0
var bounty: int = 0
var wanted_cooldown := 0.0

## Hora do dia em horas (0..24). 1 hora de jogo = 50 s reais.
var time_of_day: float = 17.2
var day: int = 1
var time_speed: float = 1.0 / 50.0

var quality: int = 2
var mouse_sensitivity: float = 0.0025
## Legendas das falas: 0 desligadas, 1 só inglês, 2 inglês + português,
## 3 só português.
var subtitles := 2
const SUBTITLE_NAMES := ["Desligadas", "Só inglês", "Inglês + português", "Só português"]
var started := false
var paused_by_menu := false

# Referências preenchidas pelo mundo
var world: Node3D
var terrain: Node
var player: Node3D
var horse: Node3D
var hud: Node
var missions: Node
var camera: Camera3D

# Câmera lenta (Foco)
var slowmo_sources := {}
var wind_dir := Vector3(1.0, 0.0, 0.35).normalized()   # atualizado por Props
var wind_gust := 0.6                                    # 0..1, força das rajadas
# clima (ver Weather): "clear", "cloudy", "rain", "storm", "dust"
var weather := "clear"
var overcast := 0.0        # 0..1 nuvens carregadas (escurece o sol)
var rain := 0.0            # 0..1 intensidade da chuva
var dust_storm := 0.0      # 0..1 tempestade de areia
var weather_wind := 0.0    # vento extra do clima
var lightning := 0.0       # clarão do relâmpago

var mission_flags := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_inputs()


func _process(delta: float) -> void:
	if not started or get_tree().paused:
		return
	time_of_day += delta * time_speed
	if time_of_day >= 24.0:
		time_of_day -= 24.0
		day += 1
	if wanted > 0:
		wanted_cooldown -= delta
		if wanted_cooldown <= 0.0:
			clear_wanted("Você despistou a lei.")


# ------------------------------------------------------------ economia/honra
func add_money(v: int) -> void:
	money = maxi(0, money + v)
	money_changed.emit(money)


func add_honor(v: int) -> void:
	honor = clampi(honor + v, -100, 100)
	honor_changed.emit(honor)


func honor_title() -> String:
	if honor >= 60:
		return "Lenda Honrada"
	if honor >= 25:
		return "Homem de Palavra"
	if honor > -25:
		return "Andarilho"
	if honor > -60:
		return "Fora-da-lei"
	return "Terror da Fronteira"


func add_wanted(amount: int, reason: String) -> void:
	var was := wanted
	wanted = clampi(wanted + 1, 1, 3)
	bounty += amount
	wanted_cooldown = 45.0 + wanted * 20.0
	wanted_changed.emit(wanted, bounty)
	if was == 0:
		notify.emit("PROCURADO: " + reason)


func clear_wanted(msg: String = "") -> void:
	if wanted == 0:
		return
	wanted = 0
	bounty = 0
	wanted_changed.emit(0, 0)
	if msg != "":
		notify.emit(msg)


func refresh_wanted_timer() -> void:
	if wanted > 0:
		wanted_cooldown = 45.0 + wanted * 20.0


# ------------------------------------------------------------ câmera lenta
func set_slowmo(source: String, scale: float) -> void:
	if scale >= 1.0:
		slowmo_sources.erase(source)
	else:
		slowmo_sources[source] = scale
	var s := 1.0
	for k in slowmo_sources:
		s = minf(s, slowmo_sources[k])
	Engine.time_scale = s


func is_night() -> bool:
	return time_of_day < 5.5 or time_of_day > 19.6


func clock_text() -> String:
	var h := int(time_of_day)
	var m := int((time_of_day - h) * 60.0)
	return "Dia %d  %02d:%02d" % [day, h, m]


func set_quality(q: int) -> void:
	quality = clampi(q, 0, 3)
	quality_changed.emit(quality)


# ------------------------------------------------------------ salvar/carregar
func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("p", "money", money)
	cfg.set_value("p", "honor", honor)
	cfg.set_value("p", "pelts", pelts)
	cfg.set_value("p", "tonics", tonics)
	cfg.set_value("p", "focus_tonics", focus_tonics)
	cfg.set_value("p", "ammo", ammo_reserve)
	cfg.set_value("p", "time", time_of_day)
	cfg.set_value("p", "day", day)
	cfg.set_value("p", "flags", mission_flags)
	cfg.set_value("p", "quality", quality)
	if player:
		cfg.set_value("p", "pos", player.global_position)
	if missions and missions.has_method("get_stage"):
		cfg.set_value("p", "stage", missions.get_stage())
	cfg.save(SAVE_PATH)
	notify.emit("Jogo salvo.")


func load_game() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		notify.emit("Nenhum jogo salvo encontrado.")
		return false
	money = cfg.get_value("p", "money", money)
	honor = cfg.get_value("p", "honor", honor)
	pelts = cfg.get_value("p", "pelts", pelts)
	tonics = cfg.get_value("p", "tonics", tonics)
	focus_tonics = cfg.get_value("p", "focus_tonics", focus_tonics)
	ammo_reserve = cfg.get_value("p", "ammo", ammo_reserve)
	time_of_day = cfg.get_value("p", "time", time_of_day)
	day = cfg.get_value("p", "day", day)
	mission_flags = cfg.get_value("p", "flags", mission_flags)
	set_quality(cfg.get_value("p", "quality", quality))
	if player and cfg.has_section_key("p", "pos"):
		player.call("teleport", cfg.get_value("p", "pos"))
	if missions and cfg.has_section_key("p", "stage"):
		missions.call("set_stage", cfg.get_value("p", "stage"))
	money_changed.emit(money)
	honor_changed.emit(honor)
	notify.emit("Jogo carregado.")
	# a cidade se reorganiza para a hora carregada
	if world and world.get("life") != null:
		(world.get("life") as Node).call("settle")
	return true


# ------------------------------------------------------------ controles
func _add_key(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _add_mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _setup_inputs() -> void:
	_add_key("move_forward", [KEY_W, KEY_UP])
	_add_key("move_back", [KEY_S, KEY_DOWN])
	_add_key("move_left", [KEY_A, KEY_LEFT])
	_add_key("move_right", [KEY_D, KEY_RIGHT])
	_add_key("sprint", [KEY_SHIFT])
	_add_key("jump", [KEY_SPACE])
	_add_key("interact", [KEY_E])
	_add_key("reload", [KEY_R])
	_add_key("focus", [KEY_Q])
	_add_key("whistle", [KEY_H])
	_add_key("weapon_1", [KEY_1])
	_add_key("weapon_2", [KEY_2])
	_add_key("map", [KEY_M])
	_add_key("tonic", [KEY_T])
	_add_key("pause", [KEY_ESCAPE, KEY_P])
	_add_key("walk", [KEY_CTRL])
	_add_key("camera_side", [KEY_V])
	_add_key("start", [KEY_ENTER, KEY_KP_ENTER])
	_add_key("quick_save", [KEY_F5])
	_add_key("quick_load", [KEY_F9])
	_add_key("subtitles", [KEY_L])
	_add_mouse("fire", MOUSE_BUTTON_LEFT)
	_add_mouse("aim", MOUSE_BUTTON_RIGHT)
	_add_mouse("weapon_next", MOUSE_BUTTON_WHEEL_UP)
	_add_mouse("weapon_prev", MOUSE_BUTTON_WHEEL_DOWN)
