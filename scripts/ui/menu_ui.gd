extends Control

signal start_requested

var _track_buttons: Dictionary = {}
var _gamepad_status_label: Label = null
var _btn_1p: Button = null
var _btn_2p: Button = null
var _split_row: Control = null
var _btn_split_v: Button = null
var _btn_split_h: Button = null
var _p1_input_opt: OptionButton = null
var _p2_row: Control = null
var _p2_input_opt: OptionButton = null
var _swap_btn: Button = null

var _chk_score: CheckButton = null
var _chk_ai: CheckButton = null
var _ai_details_row: Control = null
var _ai_count_spin: SpinBox = null
var _ai_diff_opt: OptionButton = null
var _chk_ghost: CheckButton = null
var _chk_fullscreen: CheckButton = null
var _chk_high_gfx: CheckButton = null

const INPUT_SCHEMES_1P: Array[RunConfig.InputScheme] = [
	RunConfig.InputScheme.AUTO_1P,
	RunConfig.InputScheme.GAMEPAD_0,
	RunConfig.InputScheme.WASD,
	RunConfig.InputScheme.ARROWS,
]

const INPUT_SCHEMES_2P: Array[RunConfig.InputScheme] = [
	RunConfig.InputScheme.GAMEPAD_0,
	RunConfig.InputScheme.WASD,
	RunConfig.InputScheme.ARROWS,
	RunConfig.InputScheme.GAMEPAD_1,
]

const AI_DIFFICULTIES: Array[RunConfig.AiDifficulty] = [
	RunConfig.AiDifficulty.EASY,
	RunConfig.AiDifficulty.MEDIUM,
	RunConfig.AiDifficulty.HARD,
]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_sync_ui_from_config()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_update_gamepad_status()


func _build_ui() -> void:
	# Alpine gradient-like dark slate background
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.09, 0.16, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 18)
	margin.add_child(root_vbox)

	# --- HEADER ---
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	root_vbox.add_child(header)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_box)

	var title := Label.new()
	title.text = "ALPINE DRIFT"
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	title_box.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "3D Arcade Snowboard  •  Singleplayer & 2P Split-Screen"
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", Color(0.58, 0.78, 0.95))
	title_box.add_child(subtitle)

	_gamepad_status_label = Label.new()
	_gamepad_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gamepad_status_label.add_theme_font_size_override("font_size", 14)
	header.add_child(_gamepad_status_label)

	# --- MAIN TWO-COLUMN BODY ---
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 24)
	root_vbox.add_child(body)

	# Left Column: Track Selection
	var left_panel: PanelContainer = _make_card_panel()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.05
	body.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 12)
	left_panel.add_child(left_vbox)

	left_vbox.add_child(_make_section_title("1. ABFAHRTSSTRECKE WÄHLEN"))

	var track_scroll := ScrollContainer.new()
	track_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vbox.add_child(track_scroll)

	var track_list := VBoxContainer.new()
	track_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_list.add_theme_constant_override("separation", 12)
	track_scroll.add_child(track_list)

	for track: Dictionary in TrackCatalog.get_all_tracks():
		var tid: String = str(track["id"])
		var card_btn: Button = _create_track_card(track)
		card_btn.pressed.connect(_on_track_selected.bind(tid))
		track_list.add_child(card_btn)
		_track_buttons[tid] = card_btn

	# Right Column: Mode, Controls & Modular Options
	var right_panel: PanelContainer = _make_card_panel()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.0
	body.add_child(right_panel)

	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_child(right_scroll)

	var right_vbox := VBoxContainer.new()
	right_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vbox.add_theme_constant_override("separation", 14)
	right_scroll.add_child(right_vbox)

	# Mode selection
	right_vbox.add_child(_make_section_title("2. SPIELMODUS & STEUERUNG"))

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 10)
	right_vbox.add_child(mode_row)

	_btn_1p = Button.new()
	_btn_1p.text = "Singleplayer (1P)"
	_btn_1p.toggle_mode = true
	_btn_1p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_1p.custom_minimum_size.y = 42
	_btn_1p.pressed.connect(_on_player_count_selected.bind(1))
	mode_row.add_child(_btn_1p)

	_btn_2p = Button.new()
	_btn_2p.text = "Split-Screen (2P)"
	_btn_2p.toggle_mode = true
	_btn_2p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_2p.custom_minimum_size.y = 42
	_btn_2p.pressed.connect(_on_player_count_selected.bind(2))
	mode_row.add_child(_btn_2p)

	# Split-screen layout row (2P only)
	var split_hbox := HBoxContainer.new()
	split_hbox.add_theme_constant_override("separation", 10)
	var split_lbl := Label.new()
	split_lbl.text = "Split-Screen:"
	split_lbl.custom_minimum_size.x = 125
	split_hbox.add_child(split_lbl)

	_btn_split_v = Button.new()
	_btn_split_v.text = "Links / Rechts"
	_btn_split_v.toggle_mode = true
	_btn_split_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_split_v.pressed.connect(_on_split_layout_selected.bind(RunConfig.SplitLayout.VERTICAL))
	split_hbox.add_child(_btn_split_v)

	_btn_split_h = Button.new()
	_btn_split_h.text = "Oben / Unten"
	_btn_split_h.toggle_mode = true
	_btn_split_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_split_h.pressed.connect(_on_split_layout_selected.bind(RunConfig.SplitLayout.HORIZONTAL))
	split_hbox.add_child(_btn_split_h)
	_split_row = split_hbox
	right_vbox.add_child(split_hbox)

	# Player 1 Input Row
	var p1_row := HBoxContainer.new()
	p1_row.add_theme_constant_override("separation", 10)
	var p1_lbl := Label.new()
	p1_lbl.text = "Spieler 1 (Cyan):"
	p1_lbl.custom_minimum_size.x = 150
	p1_lbl.add_theme_color_override("font_color", Color(0.32, 0.88, 1.0))
	p1_row.add_child(p1_lbl)

	_p1_input_opt = OptionButton.new()
	_p1_input_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p1_input_opt.item_selected.connect(_on_p1_input_changed)
	p1_row.add_child(_p1_input_opt)
	right_vbox.add_child(p1_row)

	# Player 2 Input Row (2P only)
	var p2_hbox := HBoxContainer.new()
	p2_hbox.add_theme_constant_override("separation", 10)
	var p2_lbl := Label.new()
	p2_lbl.text = "Spieler 2 (Orange):"
	p2_lbl.custom_minimum_size.x = 150
	p2_lbl.add_theme_color_override("font_color", Color(1.0, 0.62, 0.25))
	p2_hbox.add_child(p2_lbl)

	_p2_input_opt = OptionButton.new()
	_p2_input_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p2_input_opt.item_selected.connect(_on_p2_input_changed)
	p2_hbox.add_child(_p2_input_opt)

	_swap_btn = Button.new()
	_swap_btn.text = "Tauschen"
	_swap_btn.pressed.connect(_on_swap_inputs)
	p2_hbox.add_child(_swap_btn)
	_p2_row = p2_hbox
	right_vbox.add_child(p2_hbox)

	var sep := HSeparator.new()
	right_vbox.add_child(sep)

	# Modular Run Options (independently toggleable!)
	right_vbox.add_child(_make_section_title("3. MODULARE OPTIONEN (ZU- / ABSCHALTBAR)"))

	_chk_score = CheckButton.new()
	_chk_score.text = "Score-Attack & Trick-Wertung (Spins, Grabs, Multiplikator)"
	_chk_score.toggled.connect(func(v: bool) -> void: GameState.config.enable_score_attack = v)
	right_vbox.add_child(_chk_score)

	_chk_ghost = CheckButton.new()
	_chk_ghost.text = "Bestzeit-Ghost auf der Strecke anzeigen"
	_chk_ghost.toggled.connect(func(v: bool) -> void: GameState.config.enable_ghost = v)
	right_vbox.add_child(_chk_ghost)

	_chk_ai = CheckButton.new()
	_chk_ai.text = "KI-Gegner aktivieren"
	_chk_ai.toggled.connect(_on_ai_toggled)
	right_vbox.add_child(_chk_ai)

	var ai_hbox := HBoxContainer.new()
	ai_hbox.add_theme_constant_override("separation", 12)
	var ai_cnt_lbl := Label.new()
	ai_cnt_lbl.text = "Anzahl Bots:"
	ai_hbox.add_child(ai_cnt_lbl)

	_ai_count_spin = SpinBox.new()
	_ai_count_spin.min_value = 1
	_ai_count_spin.max_value = 3
	_ai_count_spin.step = 1
	_ai_count_spin.value_changed.connect(func(v: float) -> void: GameState.config.ai_count = int(v))
	ai_hbox.add_child(_ai_count_spin)

	var ai_diff_lbl := Label.new()
	ai_diff_lbl.text = "Stärke:"
	ai_hbox.add_child(ai_diff_lbl)

	_ai_diff_opt = OptionButton.new()
	_ai_diff_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ai_diff_opt.add_item("Leicht", RunConfig.AiDifficulty.EASY)
	_ai_diff_opt.add_item("Mittel", RunConfig.AiDifficulty.MEDIUM)
	_ai_diff_opt.add_item("Schwer", RunConfig.AiDifficulty.HARD)
	_ai_diff_opt.item_selected.connect(_on_ai_diff_changed)
	ai_hbox.add_child(_ai_diff_opt)

	_ai_details_row = ai_hbox
	right_vbox.add_child(ai_hbox)

	var sep_gfx := HSeparator.new()
	right_vbox.add_child(sep_gfx)

	right_vbox.add_child(_make_section_title("4. ANZEIGE & GRAFIK"))

	var gfx_row := HBoxContainer.new()
	gfx_row.add_theme_constant_override("separation", 16)
	right_vbox.add_child(gfx_row)

	_chk_fullscreen = CheckButton.new()
	_chk_fullscreen.text = "Vollbildmodus (F11)"
	_chk_fullscreen.toggled.connect(func(v: bool) -> void: GameState.set_fullscreen(v))
	gfx_row.add_child(_chk_fullscreen)

	_chk_high_gfx = CheckButton.new()
	_chk_high_gfx.text = "Hohe Grafik (SSAO & 4-Split-Schatten)"
	_chk_high_gfx.toggled.connect(func(v: bool) -> void: GameState.high_graphics = v)
	gfx_row.add_child(_chk_high_gfx)

	# --- FOOTER ---
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 20)
	root_vbox.add_child(footer)

	var controls_hint := Label.new()
	controls_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls_hint.text = "Gamepad: Stick = Carven | RT/LT = Tempo/Bremsen | A = Ducken/Sprung | RB/B = Grab\nWASD: A/D = Carven | W/S = Tempo/Bremsen | Space = Ducken/Sprung | Shift/E = Grab  |  F11 = Vollbild  |  R = Neustart  |  Esc = Pause"
	controls_hint.add_theme_font_size_override("font_size", 13)
	controls_hint.add_theme_color_override("font_color", Color(0.70, 0.80, 0.92))
	footer.add_child(controls_hint)

	var start_btn := Button.new()
	start_btn.text = "ABFAHRT STARTEN  ▶"
	start_btn.custom_minimum_size = Vector2(270, 58)
	start_btn.add_theme_font_size_override("font_size", 20)
	var start_style := StyleBoxFlat.new()
	start_style.bg_color = Color(0.14, 0.56, 0.88)
	start_style.corner_radius_top_left = 10
	start_style.corner_radius_top_right = 10
	start_style.corner_radius_bottom_left = 10
	start_style.corner_radius_bottom_right = 10
	start_btn.add_theme_stylebox_override("normal", start_style)
	var start_hover := start_style.duplicate() as StyleBoxFlat
	start_hover.bg_color = Color(0.20, 0.66, 0.96)
	start_btn.add_theme_stylebox_override("hover", start_hover)
	start_btn.pressed.connect(func() -> void: start_requested.emit())
	footer.add_child(start_btn)


func _create_track_card(track: Dictionary) -> Button:
	var tid: String = str(track["id"])
	var rec: Dictionary = GameState.get_track_record(tid)
	var best_time_str: String = GameState.format_time(float(rec.get("best_time", -1.0)))
	var best_score: int = int(rec.get("best_score", 0))

	var btn := Button.new()
	btn.toggle_mode = true
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(0, 118)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.text = "%s   [%s • %d m]\n%s\nBestzeit: %s   |   Highscore: %d Pkt." % [
		str(track["name"]),
		str(track["difficulty"]),
		int(track["length"]),
		str(track["subtitle"]),
		best_time_str,
		best_score,
	]
	btn.add_theme_font_size_override("font_size", 15)
	return btn


func _make_card_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.14, 0.23, 0.95)
	style.border_color = Color(0.22, 0.34, 0.50, 0.8)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _make_section_title(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color(0.45, 0.80, 1.0))
	return lbl


func _sync_ui_from_config() -> void:
	var cfg: RunConfig = GameState.config

	for tid: String in _track_buttons.keys():
		var b: Button = _track_buttons[tid]
		b.button_pressed = (tid == cfg.track_id)

	_btn_1p.button_pressed = (cfg.player_count == 1)
	_btn_2p.button_pressed = (cfg.player_count == 2)

	var is_2p: bool = (cfg.player_count == 2)
	_split_row.visible = is_2p
	_p2_row.visible = is_2p

	_btn_split_v.button_pressed = (cfg.split_layout == RunConfig.SplitLayout.VERTICAL)
	_btn_split_h.button_pressed = (cfg.split_layout == RunConfig.SplitLayout.HORIZONTAL)

	_populate_input_dropdown(_p1_input_opt, INPUT_SCHEMES_2P if is_2p else INPUT_SCHEMES_1P, cfg.p1_input)
	_populate_input_dropdown(_p2_input_opt, INPUT_SCHEMES_2P, cfg.p2_input)

	_chk_score.button_pressed = cfg.enable_score_attack
	_chk_ghost.button_pressed = cfg.enable_ghost
	_chk_ai.button_pressed = cfg.enable_ai_opponents
	_ai_details_row.visible = cfg.enable_ai_opponents
	_ai_count_spin.value = cfg.ai_count
	_ai_diff_opt.select(int(cfg.ai_difficulty))
	if _chk_fullscreen != null:
		_chk_fullscreen.set_pressed_no_signal(GameState.is_fullscreen())
	if _chk_high_gfx != null:
		_chk_high_gfx.set_pressed_no_signal(GameState.high_graphics)


func _populate_input_dropdown(opt: OptionButton, schemes: Array[RunConfig.InputScheme], current_val: RunConfig.InputScheme) -> void:
	opt.clear()
	var selected_idx: int = 0
	for i: int in range(schemes.size()):
		var sc: RunConfig.InputScheme = schemes[i]
		opt.add_item(RunConfig.get_input_label(sc), int(sc))
		if sc == current_val:
			selected_idx = i
	opt.select(selected_idx)


func _on_track_selected(track_id: String) -> void:
	GameState.config.track_id = track_id
	_sync_ui_from_config()


func _on_player_count_selected(count: int) -> void:
	GameState.config.player_count = count
	if count == 2:
		if GameState.config.p1_input == RunConfig.InputScheme.AUTO_1P:
			GameState.config.p1_input = RunConfig.InputScheme.GAMEPAD_0
		if GameState.config.p2_input == GameState.config.p1_input:
			GameState.config.p2_input = RunConfig.InputScheme.WASD if GameState.config.p1_input != RunConfig.InputScheme.WASD else RunConfig.InputScheme.GAMEPAD_0
	else:
		GameState.config.p1_input = RunConfig.InputScheme.AUTO_1P
	_sync_ui_from_config()


func _on_split_layout_selected(layout: RunConfig.SplitLayout) -> void:
	GameState.config.split_layout = layout
	_sync_ui_from_config()


func _on_p1_input_changed(index: int) -> void:
	var list: Array[RunConfig.InputScheme] = INPUT_SCHEMES_2P if GameState.config.player_count == 2 else INPUT_SCHEMES_1P
	if index >= 0 and index < list.size():
		GameState.config.p1_input = list[index]


func _on_p2_input_changed(index: int) -> void:
	if index >= 0 and index < INPUT_SCHEMES_2P.size():
		GameState.config.p2_input = INPUT_SCHEMES_2P[index]


func _on_swap_inputs() -> void:
	var tmp: RunConfig.InputScheme = GameState.config.p1_input
	GameState.config.p1_input = GameState.config.p2_input
	GameState.config.p2_input = tmp
	_sync_ui_from_config()


func _on_ai_toggled(enabled: bool) -> void:
	GameState.config.enable_ai_opponents = enabled
	_ai_details_row.visible = enabled


func _on_ai_diff_changed(index: int) -> void:
	if index >= 0 and index < AI_DIFFICULTIES.size():
		GameState.config.ai_difficulty = AI_DIFFICULTIES[index]


func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	_update_gamepad_status()


func _update_gamepad_status() -> void:
	if _gamepad_status_label == null:
		return
	var pads: Array[int] = Input.get_connected_joypads()
	if pads.is_empty():
		_gamepad_status_label.text = "🎮 Kein Gamepad verbunden (WASD bereit)"
		_gamepad_status_label.add_theme_color_override("font_color", Color(0.85, 0.72, 0.45))
	else:
		var names: Array[String] = []
		for d: int in pads:
			names.append(Input.get_joy_name(d))
		_gamepad_status_label.text = "🎮 Gamepad aktiv: " + ", ".join(names)
		_gamepad_status_label.add_theme_color_override("font_color", Color(0.36, 0.92, 0.58))
