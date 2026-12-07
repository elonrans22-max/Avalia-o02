class_name HUD
extends CanvasLayer
## Interface completa construída em código.

var font: SystemFont
var font_body: SystemFont
var post: ColorRect
var post_mat: ShaderMaterial
var root: Control

var compass: Control
var objective_lbl: Label
var clock_lbl: Label
var money_lbl: Label
var ammo_lbl: Label
var weapon_lbl: Label
var prompt_lbl: Label
var subtitle_lbl: RichTextLabel
var _hud_off := false
var notify_box: VBoxContainer
var wanted_lbl: Label
var honor_lbl: Label
var gait_lbl: Label
var duel_lbl: Label
var crosshair: Control
var marks_layer: Control
var bars := {}
var death_panel: Control
var loading_panel: Control
var loading_lbl: Label
var title_panel: Control
var pause_panel: Control
var map_panel: Control
var map_tex: TextureRect
var map_markers: Control
var menu_panel: PanelContainer
var menu_list: VBoxContainer
var menu_title: Label
var quality_btn: Button

var _sub_t := 0.0
var _damage := 0.0
var _hit_t := 0.0
var _hit_head := false
var _weapon_flash := 0.0
var _time := 0.0
var _fade := 0.0
var _focus_vis := 0.0
var waypoint := Vector3.INF
var map_image_ready := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	Game.hud = self
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Rockwell", "Georgia", "DejaVu Serif", "Liberation Serif", "Times New Roman", "serif"])
	font.font_weight = 700
	font_body = SystemFont.new()
	font_body.font_names = PackedStringArray(["Georgia", "DejaVu Serif", "Liberation Serif", "serif"])

	# pós-processamento (camada abaixo do HUD)
	var post_layer := CanvasLayer.new()
	post_layer.layer = 1
	add_child(post_layer)
	post = ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_mat = ShaderMaterial.new()
	post_mat.shader = load("res://shaders/post.gdshader")
	post.material = post_mat
	post_layer.add_child(post)

	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_hud()
	_build_menus()

	Game.money_changed.connect(func(_v): _refresh_money())
	Game.honor_changed.connect(func(_v): _refresh_honor())
	Game.notify.connect(notify)
	Game.subtitle.connect(_on_subtitle)
	Game.objective_changed.connect(func(t): objective_lbl.text = "◆ " + t)
	Game.wanted_changed.connect(_on_wanted)
	_refresh_money()
	_refresh_honor()


# ============================================================ construção
func _label(text: String, size: int, color := Color(0.96, 0.9, 0.76), f: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", f if f else font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03, 0.8))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _panel_style(alpha := 0.78) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.08, 0.05, alpha)
	sb.border_color = Color(0.7, 0.55, 0.32, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 8
	return sb


func _bar(name: String, color: Color, pos: Vector2, w: float) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.03, 0.02, 0.7)
	bg.position = pos
	bg.size = Vector2(w, 12)
	bg.anchor_top = 1.0
	bg.anchor_bottom = 1.0
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var fg := ColorRect.new()
	fg.color = color
	fg.position = Vector2(2, 2)
	fg.size = Vector2(w - 4, 8)
	fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(fg)
	var lbl := _label(name, 14, Color(0.9, 0.85, 0.7))
	lbl.position = Vector2(0, -19)
	bg.add_child(lbl)
	bars[name] = [bg, fg, w - 4]


func _set_bar(name: String, v: float, visible_bar := true) -> void:
	if not bars.has(name):
		return
	var b: Array = bars[name]
	b[0].visible = visible_bar and not _hud_off
	(b[1] as ColorRect).size.x = float(b[2]) * clampf(v, 0.0, 1.0)


func _build_hud() -> void:
	# bússola
	compass = Control.new()
	compass.set_anchors_preset(Control.PRESET_CENTER_TOP)
	compass.position = Vector2(-300, 14)
	compass.size = Vector2(600, 44)
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass.draw.connect(_draw_compass)
	root.add_child(compass)

	objective_lbl = _label("", 19)
	objective_lbl.position = Vector2(28, 84)
	objective_lbl.size = Vector2(420, 60)
	objective_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(objective_lbl)
	clock_lbl = _label("", 17, Color(0.85, 0.8, 0.68))
	clock_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	clock_lbl.position = Vector2(-200, 22)
	root.add_child(clock_lbl)
	honor_lbl = _label("", 15, Color(0.85, 0.8, 0.68))
	honor_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	honor_lbl.position = Vector2(-260, 46)
	root.add_child(honor_lbl)

	# barras (canto inferior esquerdo)
	_bar("VIDA", Color(0.72, 0.15, 0.1), Vector2(32, -110), 240)
	_bar("FÔLEGO", Color(0.88, 0.85, 0.78), Vector2(32, -76), 240)
	_bar("FOCO", Color(0.95, 0.65, 0.15), Vector2(32, -42), 240)
	_bar("CAVALO", Color(0.55, 0.38, 0.2), Vector2(300, -42), 160)
	gait_lbl = _label("", 15, Color(0.85, 0.75, 0.55))
	gait_lbl.anchor_top = 1.0
	gait_lbl.anchor_bottom = 1.0
	gait_lbl.position = Vector2(300, -84)
	root.add_child(gait_lbl)

	# arma e dinheiro (canto inferior direito)
	weapon_lbl = _label("", 18, Color(0.85, 0.8, 0.68))
	weapon_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	weapon_lbl.position = Vector2(-330, -118)
	weapon_lbl.size = Vector2(300, 30)
	weapon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(weapon_lbl)
	ammo_lbl = _label("", 40)
	ammo_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ammo_lbl.position = Vector2(-330, -92)
	ammo_lbl.size = Vector2(300, 50)
	ammo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(ammo_lbl)
	money_lbl = _label("", 26, Color(0.95, 0.85, 0.5))
	money_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	money_lbl.position = Vector2(-330, -44)
	money_lbl.size = Vector2(300, 34)
	money_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(money_lbl)

	# mira
	crosshair = Control.new()
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.draw.connect(_draw_crosshair)
	root.add_child(crosshair)
	marks_layer = Control.new()
	marks_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	marks_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks_layer.draw.connect(_draw_marks)
	root.add_child(marks_layer)

	# prompt de interação
	prompt_lbl = _label("", 22)
	prompt_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_lbl.position = Vector2(-300, -210)
	prompt_lbl.size = Vector2(600, 30)
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(prompt_lbl)

	# legendas
	subtitle_lbl = RichTextLabel.new()
	subtitle_lbl.bbcode_enabled = true
	subtitle_lbl.fit_content = true
	subtitle_lbl.scroll_active = false
	subtitle_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	subtitle_lbl.position = Vector2(-460, -170)
	subtitle_lbl.size = Vector2(920, 80)
	subtitle_lbl.add_theme_font_override("normal_font", font_body)
	subtitle_lbl.add_theme_font_override("bold_font", font)
	subtitle_lbl.add_theme_font_size_override("normal_font_size", 22)
	subtitle_lbl.add_theme_font_size_override("bold_font_size", 22)
	subtitle_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1))
	subtitle_lbl.add_theme_constant_override("shadow_offset_x", 2)
	subtitle_lbl.add_theme_constant_override("shadow_offset_y", 2)
	subtitle_lbl.add_theme_constant_override("outline_size", 5)
	subtitle_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	subtitle_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(subtitle_lbl)

	# notificações
	notify_box = VBoxContainer.new()
	notify_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	notify_box.position = Vector2(-460, 90)
	notify_box.size = Vector2(430, 300)
	notify_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	notify_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(notify_box)

	wanted_lbl = _label("", 24, Color(0.95, 0.3, 0.2))
	wanted_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	wanted_lbl.position = Vector2(-300, 64)
	wanted_lbl.size = Vector2(600, 30)
	wanted_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(wanted_lbl)

	duel_lbl = _label("", 44, Color(1.0, 0.88, 0.6))
	duel_lbl.set_anchors_preset(Control.PRESET_CENTER)
	duel_lbl.position = Vector2(-500, -170)
	duel_lbl.size = Vector2(1000, 60)
	duel_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(duel_lbl)

	# morte
	death_panel = ColorRect.new()
	(death_panel as ColorRect).color = Color(0.25, 0.0, 0.0, 0.0)
	death_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	death_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	death_panel.visible = false
	var dl := _label("VOCÊ MORREU", 72, Color(0.85, 0.15, 0.1))
	dl.set_anchors_preset(Control.PRESET_CENTER)
	dl.position = Vector2(-400, -60)
	dl.size = Vector2(800, 100)
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_panel.add_child(dl)
	root.add_child(death_panel)


func _build_menus() -> void:
	# carregamento
	loading_panel = ColorRect.new()
	(loading_panel as ColorRect).color = Color(0.08, 0.05, 0.03)
	loading_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(loading_panel)
	var lt := _label("POEIRA & PÓLVORA", 84, Color(0.95, 0.75, 0.45))
	lt.set_anchors_preset(Control.PRESET_CENTER)
	lt.position = Vector2(-600, -120)
	lt.size = Vector2(1200, 100)
	lt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_panel.add_child(lt)
	loading_lbl = _label("Carregando o Vale do Escorpião...", 24, Color(0.85, 0.75, 0.6), font_body)
	loading_lbl.set_anchors_preset(Control.PRESET_CENTER)
	loading_lbl.position = Vector2(-600, 10)
	loading_lbl.size = Vector2(1200, 40)
	loading_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_panel.add_child(loading_lbl)

	# título
	title_panel = Control.new()
	title_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_panel.visible = false
	root.add_child(title_panel)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.02, 0.0, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_panel.add_child(shade)
	var t1 := _label("POEIRA & PÓLVORA", 110, Color(0.98, 0.8, 0.5))
	t1.set_anchors_preset(Control.PRESET_CENTER_TOP)
	t1.position = Vector2(-700, 110)
	t1.size = Vector2(1400, 130)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t1.add_theme_constant_override("outline_size", 12)
	title_panel.add_child(t1)
	var t2 := _label("Uma história da fronteira — Vale do Escorpião, 1899", 28, Color(0.95, 0.88, 0.72), font_body)
	t2.set_anchors_preset(Control.PRESET_CENTER_TOP)
	t2.position = Vector2(-700, 245)
	t2.size = Vector2(1400, 40)
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_panel.add_child(t2)
	var t3 := _label("Pressione ENTER para começar", 30, Color(1, 0.95, 0.8))
	t3.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	t3.position = Vector2(-500, -250)
	t3.size = Vector2(1000, 40)
	t3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t3.name = "Blink"
	title_panel.add_child(t3)
	var ctl := _label(
		"WASD mover · Shift correr/esporear · Espaço pular · Mouse olhar · Botão direito mirar · Esquerdo atirar\n" +
		"Q Foco (câmera lenta: marque alvos e solte) · R recarregar · 1/2 trocar arma · E interagir/montar · H assobiar cavalo\n" +
		"T tônico · V trocar ombro · M mapa · Esc pausa · F5 salvar · F9 carregar", 18, Color(0.9, 0.85, 0.72), font_body)
	ctl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ctl.position = Vector2(-700, -180)
	ctl.size = Vector2(1400, 100)
	ctl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_panel.add_child(ctl)

	# pausa
	pause_panel = _center_panel("PAUSA")
	var vb: VBoxContainer = pause_panel.get_meta("vb")
	_button(vb, "Continuar", func(): set_paused(false))
	quality_btn = _button(vb, "", func():
		Game.set_quality((Game.quality + 1) % 4)
		_refresh_quality())
	_refresh_quality()
	var sens_btn := _button(vb, "Sensibilidade do mouse: Normal", func(): pass)
	sens_btn.pressed.connect(func():
		var levels := [0.0015, 0.0025, 0.004]
		var names := ["Baixa", "Normal", "Alta"]
		var i := (levels.find(Game.mouse_sensitivity) + 1) % 3
		Game.mouse_sensitivity = levels[i]
		sens_btn.text = "Sensibilidade do mouse: " + names[i])
	_button(vb, "Salvar jogo", func(): Game.save_game())
	_button(vb, "Carregar jogo", func():
		set_paused(false)
		Game.load_game())
	_button(vb, "Sair", func(): Sfx.quit_game())
	pause_panel.visible = false

	# mapa
	map_panel = ColorRect.new()
	(map_panel as ColorRect).color = Color(0.1, 0.07, 0.04, 0.92)
	map_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_panel.visible = false
	root.add_child(map_panel)
	map_tex = TextureRect.new()
	map_tex.set_anchors_preset(Control.PRESET_CENTER)
	map_tex.size = Vector2(760, 760)
	map_tex.position = Vector2(-380, -400)
	map_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_tex.stretch_mode = TextureRect.STRETCH_SCALE
	map_tex.mouse_filter = Control.MOUSE_FILTER_STOP
	map_tex.gui_input.connect(_on_map_input)
	map_panel.add_child(map_tex)
	map_markers = Control.new()
	map_markers.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_markers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_markers.draw.connect(_draw_map_markers)
	map_tex.add_child(map_markers)
	var mt := _label("VALE DO ESCORPIÃO   —   clique para marcar destino · M para fechar", 22)
	mt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	mt.position = Vector2(-500, -60)
	mt.size = Vector2(1000, 30)
	mt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_panel.add_child(mt)

	# menu genérico (loja, bar etc.)
	menu_panel = PanelContainer.new()
	menu_panel.add_theme_stylebox_override("panel", _panel_style(0.9))
	menu_panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	menu_panel.position = Vector2(60, -220)
	menu_panel.custom_minimum_size = Vector2(440, 0)
	menu_panel.visible = false
	root.add_child(menu_panel)
	var mvb := VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 8)
	menu_panel.add_child(mvb)
	menu_title = _label("", 30, Color(0.98, 0.82, 0.5))
	mvb.add_child(menu_title)
	menu_list = VBoxContainer.new()
	menu_list.add_theme_constant_override("separation", 6)
	mvb.add_child(menu_list)


func _center_panel(title: String) -> Control:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(c)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _panel_style(0.92))
	p.custom_minimum_size = Vector2(460, 0)
	c.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)
	var t := _label(title, 44, Color(0.98, 0.82, 0.5))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	c.set_meta("vb", vb)
	return c


func _button(parent: Container, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", Color(0.95, 0.88, 0.72))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.8, 0.4))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.25, 0.16, 0.09, 0.9)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.6, 0.45, 0.25)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	var sbh := sb.duplicate()
	sbh.bg_color = Color(0.4, 0.25, 0.12, 0.95)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_stylebox_override("focus", sbh)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _refresh_quality() -> void:
	if quality_btn:
		quality_btn.text = "Qualidade gráfica: " + Game.QUALITY_NAMES[Game.quality]


# ============================================================ estados de tela
func show_loading(t: String) -> void:
	loading_panel.visible = true
	loading_lbl.text = t


func hide_loading() -> void:
	var tw := create_tween()
	tw.tween_property(loading_panel, "modulate:a", 0.0, 1.0)
	tw.tween_callback(func(): loading_panel.visible = false)


func show_title() -> void:
	title_panel.visible = true
	_set_game_hud(false)


func hide_title() -> void:
	var tw := create_tween()
	tw.tween_property(title_panel, "modulate:a", 0.0, 0.8)
	tw.tween_callback(func(): title_panel.visible = false)
	_set_game_hud(true)


func _set_game_hud(v: bool) -> void:
	_hud_off = not v
	for n in [compass, objective_lbl, clock_lbl, money_lbl, ammo_lbl, weapon_lbl, honor_lbl, crosshair]:
		n.visible = v
	for k in bars:
		bars[k][0].visible = v


func set_paused(v: bool) -> void:
	if not Game.started:
		return
	get_tree().paused = v
	pause_panel.visible = v
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if v else Input.MOUSE_MODE_CAPTURED)


func toggle_map() -> void:
	if not Game.started:
		return
	var v := not map_panel.visible
	if v and not map_image_ready and Game.terrain:
		map_tex.texture = ImageTexture.create_from_image(Game.terrain.make_map_image(512))
		map_image_ready = true
	map_panel.visible = v
	get_tree().paused = v
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if v else Input.MOUSE_MODE_CAPTURED)


func open_menu(title: String, options: Array) -> void:
	# options: Array de [texto, Callable] ; Callable vazio = fechar
	menu_title.text = title
	for c in menu_list.get_children():
		c.queue_free()
	for o in options:
		var cb: Callable = o[1]
		_button(menu_list, o[0], func():
			if cb.is_valid():
				cb.call()
			else:
				close_menu())
	_button(menu_list, "Sair", close_menu)
	menu_panel.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_menu() -> void:
	menu_panel.visible = false
	if Game.started and not get_tree().paused:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func menu_open() -> bool:
	return menu_panel.visible


# ============================================================ eventos
func _unhandled_input(event: InputEvent) -> void:
	if not Game.started:
		return
	if event.is_action_pressed("pause"):
		if menu_panel.visible:
			close_menu()
		elif map_panel.visible:
			toggle_map()
		else:
			set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("map") and not pause_panel.visible:
		toggle_map()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("quick_save"):
		Game.save_game()
	elif event.is_action_pressed("quick_load"):
		Game.load_game()
	elif event is InputEventMouseButton and event.pressed and not get_tree().paused and not menu_panel.visible:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func notify(t: String) -> void:
	var p := PanelContainer.new()
	var sb := _panel_style(0.75)
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	var l := _label(t, 18, Color(0.95, 0.9, 0.78), font_body)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(390, 0)
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notify_box.add_child(p)
	if notify_box.get_child_count() > 5:
		notify_box.get_child(0).queue_free()
	var tw := p.create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(p, "modulate:a", 0.0, 1.0)
	tw.tween_callback(p.queue_free)


func _on_subtitle(speaker: String, text: String, dur: float) -> void:
	subtitle_lbl.text = "[center][b][color=#f2c36b]%s:[/color][/b] %s[/center]" % [speaker, text]
	_sub_t = dur


func _on_wanted(level: int, b: int) -> void:
	wanted_lbl.text = "" if level == 0 else ("PROCURADO  " + "★".repeat(level) + "   Recompensa $%d" % b)


func _refresh_money() -> void:
	money_lbl.text = "$ %d.00" % Game.money


func _refresh_honor() -> void:
	honor_lbl.text = "Honra: %s (%+d)" % [Game.honor_title(), Game.honor]
	honor_lbl.size = Vector2(240, 24)
	honor_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func set_prompt(t: String) -> void:
	prompt_lbl.text = t


func flash_weapon() -> void:
	_weapon_flash = 1.5


func hit_marker(head: bool) -> void:
	_hit_t = 0.25
	_hit_head = head


func damage_flash(v: float) -> void:
	_damage = maxf(_damage, v)


func show_death() -> void:
	death_panel.visible = true
	death_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(death_panel, "modulate:a", 1.0, 1.2)
	(death_panel as ColorRect).color = Color(0.2, 0.0, 0.0, 0.45)


func hide_death() -> void:
	var tw := create_tween()
	tw.tween_property(death_panel, "modulate:a", 0.0, 1.0)
	tw.tween_callback(func(): death_panel.visible = false)


func duel_text(t: String) -> void:
	duel_lbl.text = t


# ============================================================ desenho
func _draw_compass() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var w := compass.size.x
	var fwd := -cam.global_transform.basis.z
	var heading := atan2(fwd.x, -fwd.z)   # 0 = norte (-Z)
	var bg := Color(0.08, 0.05, 0.03, 0.55)
	compass.draw_rect(Rect2(0, 8, w, 26), bg)
	compass.draw_line(Vector2(0, 8), Vector2(w, 8), Color(0.7, 0.55, 0.32, 0.8), 1.0)
	compass.draw_line(Vector2(0, 34), Vector2(w, 34), Color(0.7, 0.55, 0.32, 0.8), 1.0)
	var span := PI * 0.75
	var labels := {0: "N", 45: "NE", 90: "L", 135: "SE", 180: "S", 225: "SO", 270: "O", 315: "NO"}
	for deg in range(0, 360, 15):
		var a := deg_to_rad(deg)
		var d := wrapf(a - heading, -PI, PI)
		if absf(d) > span * 0.5:
			continue
		var x := w * 0.5 + d / span * w
		var alpha := 1.0 - absf(d) / (span * 0.5)
		if labels.has(deg):
			var s: String = labels[deg]
			var fs := 20 if s.length() == 1 else 15
			compass.draw_string(font, Vector2(x - fs * 0.3 * s.length(), 29), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.92, 0.75, alpha))
		else:
			compass.draw_line(Vector2(x, 14), Vector2(x, 22), Color(0.9, 0.8, 0.6, alpha * 0.7), 1.0)
	compass.draw_line(Vector2(w * 0.5, 4), Vector2(w * 0.5, 38), Color(0.95, 0.75, 0.4), 2.0)
	# objetivo e destino
	var targets: Array = []
	if Game.missions:
		var op: Vector3 = Game.missions.call("objective_pos")
		if op != Vector3.INF:
			targets.append([op, Color(1.0, 0.78, 0.2)])
	if waypoint != Vector3.INF:
		targets.append([waypoint, Color(0.6, 0.85, 1.0)])
	for t in targets:
		var tp: Vector3 = t[0]
		var to := tp - cam.global_position
		var ta := atan2(to.x, -to.z)
		var d2 := clampf(wrapf(ta - heading, -PI, PI), -span * 0.5, span * 0.5)
		var x2 := w * 0.5 + d2 / span * w
		var pts := PackedVector2Array([Vector2(x2, 36), Vector2(x2 - 7, 44), Vector2(x2, 52), Vector2(x2 + 7, 44)])
		compass.draw_colored_polygon(pts, t[1])
		var dist := int(Vector2(to.x, to.z).length())
		compass.draw_string(font_body, Vector2(x2 - 20, 68), "%dm" % dist, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, t[1])


func _draw_crosshair() -> void:
	var p: Node = Game.player
	if p == null or not Game.started or p.get("dead"):
		return
	var aiming: bool = p.get("aiming")
	var col := Color(1, 0.95, 0.85, 0.9)
	if _hit_t > 0.0:
		col = Color(1.0, 0.3, 0.2) if _hit_head else Color(1, 0.6, 0.4)
		var s := 10.0
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			crosshair.draw_line(d * 5.0, d * (5.0 + s), col, 2.0)
	if aiming:
		crosshair.draw_circle(Vector2.ZERO, 2.5, col)
		crosshair.draw_arc(Vector2.ZERO, 12.0, 0, TAU, 32, Color(col.r, col.g, col.b, 0.35), 1.5)
	else:
		crosshair.draw_circle(Vector2.ZERO, 1.8, Color(col.r, col.g, col.b, 0.5))


func _draw_marks() -> void:
	var p: Node = Game.player
	if p == null or not p.get("in_focus"):
		return
	var cam := get_viewport().get_camera_3d()
	for m in p.get("focus_marks"):
		var t: Node3D = m[0]
		if not is_instance_valid(t):
			continue
		var wp: Vector3 = t.global_transform * m[1]
		if cam.is_position_behind(wp):
			continue
		var sp := cam.unproject_position(wp)
		var c := Color(0.85, 0.08, 0.05)
		marks_layer.draw_line(sp + Vector2(-9, -9), sp + Vector2(9, 9), c, 4.0)
		marks_layer.draw_line(sp + Vector2(-9, 9), sp + Vector2(9, -9), c, 4.0)


func _world_to_map(p: Vector3) -> Vector2:
	var s := map_tex.size
	return Vector2((p.x - Terrain.ORIGIN.x) / Terrain.SIZE * s.x, (p.z - Terrain.ORIGIN.y) / Terrain.SIZE * s.y)


func _draw_map_markers() -> void:
	if Game.world == null:
		return
	var pts: Dictionary = Game.world.get("points")
	var names := {"town": "Pedra Seca", "camp": "Acampamento", "ranch": "Rancho Monteiro", "mine": "Mina Esperança",
		"station": "Estação", "lookout": "Velho Mirante", "cemetery": "Cemitério", "village": "Poço Fundo", "valley": "Águas Claras"}
	for k in names:
		var wp: Vector3
		if k == "town":
			wp = Vector3.ZERO
		elif pts.has(k):
			wp = pts[k]
		else:
			var s2: Vector2 = Terrain.SITES[k]
			wp = Vector3(s2.x, 0, s2.y)
		var mp := _world_to_map(wp)
		map_markers.draw_circle(mp, 5, Color(0.2, 0.1, 0.05))
		map_markers.draw_string(font, mp + Vector2(8, 5), names[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.15, 0.08, 0.03))
	if Game.missions:
		var op: Vector3 = Game.missions.call("objective_pos")
		if op != Vector3.INF:
			var m := _world_to_map(op)
			map_markers.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -10), m + Vector2(8, 0), m + Vector2(0, 10), m + Vector2(-8, 0)]), Color(0.95, 0.65, 0.1))
	if waypoint != Vector3.INF:
		var wm := _world_to_map(waypoint)
		map_markers.draw_circle(wm, 7, Color(0.2, 0.5, 0.9))
	if Game.player:
		var pm := _world_to_map(Game.player.global_position)
		var yaw: float = Game.player.get("yaw")
		var f := Vector2(-sin(yaw), -cos(yaw))
		var r := f.orthogonal()
		map_markers.draw_colored_polygon(PackedVector2Array([pm + f * 12, pm - f * 7 + r * 7, pm - f * 3, pm - f * 7 - r * 7]), Color(0.85, 0.1, 0.05))


func _on_map_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			var s := map_tex.size
			var lp: Vector2 = ev.position
			var x := Terrain.ORIGIN.x + lp.x / s.x * Terrain.SIZE
			var z := Terrain.ORIGIN.y + lp.y / s.y * Terrain.SIZE
			waypoint = Vector3(x, Game.terrain.get_height(x, z), z)
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			waypoint = Vector3.INF
		map_markers.queue_redraw()


# ============================================================ atualização
func _process(delta: float) -> void:
	var rd := delta / maxf(Engine.time_scale, 0.05)
	_time += rd
	_sub_t -= rd
	if _sub_t <= 0.0:
		subtitle_lbl.text = ""
	_damage = move_toward(_damage, 0.0, rd * 0.8)
	_hit_t -= rd
	_weapon_flash -= rd
	if title_panel.visible:
		var b: Label = title_panel.get_node("Blink")
		b.modulate.a = 0.55 + 0.45 * sin(_time * 3.0)
	var p: Node = Game.player
	var focus_amt := 0.0
	if p:
		focus_amt = 1.0 if p.get("in_focus") or p.get("_focus_firing") else 0.0
	_focus_vis = lerpf(_focus_vis, focus_amt, 1.0 - exp(-rd * 8.0))
	post_mat.set_shader_parameter("focus_amount", _focus_vis)
	post_mat.set_shader_parameter("damage", _damage + (0.0 if p == null else clampf(1.0 - float(p.get("health")) / 45.0, 0.0, 0.6)))
	post_mat.set_shader_parameter("time", _time)
	if not Game.started or p == null:
		return
	clock_lbl.text = Game.clock_text()
	var hp: float = p.get("health")
	_set_bar("VIDA", hp / 100.0)
	_set_bar("FÔLEGO", float(p.get("stamina")) / 100.0)
	_set_bar("FOCO", float(p.get("focus")) / 100.0)
	var mounted: bool = p.get("mounted")
	var h: Node = Game.horse
	_set_bar("CAVALO", float(h.get("stamina")) / 100.0 if h else 0.0, mounted)
	gait_lbl.text = (Horse.GAIT_NAMES[h.get("gait")] if mounted and h else "")
	var wd: Dictionary = p.call("weapon")
	weapon_lbl.text = wd.name + ("  (recarregando)" if p.get("_reloading") else "")
	ammo_lbl.text = "%d / %d" % [wd.clip, Game.ammo_reserve[p.get("current")]]
	weapon_lbl.modulate.a = 1.0 if _weapon_flash > 0.0 or p.get("aiming") else 0.75
	compass.queue_redraw()
	crosshair.queue_redraw()
	marks_layer.queue_redraw()
	if map_panel.visible:
		map_markers.queue_redraw()
