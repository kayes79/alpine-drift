extends Control

signal return_to_menu_requested
signal restart_requested

var _track_data: TrackData = null
var _world_root: Node3D = null
var _human_riders: Array[Snowboarder] = []
var _all_riders: Array[Snowboarder] = []
var _ghost_rider: GhostRider = null
var _huds: Array[HudPanel] = []

var _countdown_label: Label = null
var _countdown_timer: float = 3.2
var _last_countdown_num: int = 4
var _race_active: bool = false
var _is_paused: bool = false
var _results_shown: bool = false

var _pause_overlay: Control = null
var _results_overlay: Control = null
var _results_body: Label = null
var _touch_overlay: TouchControlsOverlay = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_race()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not _results_shown:
		_toggle_pause()


func _exit_tree() -> void:
	SoundManager.stop_riding_ambience()


func _setup_race() -> void:
	var cfg: RunConfig = GameState.config
	var track_def: Dictionary = TrackCatalog.get_track(cfg.track_id)
	_track_data = TrackData.generate(track_def)

	# Root Split-Screen BoxContainer (Horizontal or Vertical)
	var split_box := BoxContainer.new()
	split_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	split_box.vertical = (cfg.player_count == 2 and cfg.split_layout == RunConfig.SplitLayout.HORIZONTAL)
	split_box.add_theme_constant_override("separation", 0)
	add_child(split_box)

	# --- VIEWPORT 1 (Player 1 + Shared 3D World) ---
	var cell1 := Control.new()
	cell1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell1.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split_box.add_child(cell1)

	var svc1 := SubViewportContainer.new()
	svc1.stretch = true
	svc1.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cell1.add_child(svc1)

	var shared_world := World3D.new()

	var vp1 := SubViewport.new()
	vp1.name = "ViewportP1"
	vp1.world_3d = shared_world
	vp1.handle_input_locally = false
	vp1.msaa_3d = Viewport.MSAA_4X if GameState.high_graphics else Viewport.MSAA_2X
	vp1.scaling_3d_scale = GameState.get_3d_render_scale()
	vp1.positional_shadow_atlas_size = 4096 if GameState.high_graphics else 2048
	svc1.add_child(vp1)

	_world_root = Node3D.new()
	_world_root.name = "AlpineWorld3D"
	_world_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	vp1.add_child(_world_root)

	TrackBuilder.build_track_world(_world_root, _track_data, GameState.high_graphics)

	# --- SPAWN RIDERS ---
	var is_2p: bool = (cfg.player_count == 2)
	var track_theme: String = str(track_def.get("theme", "day_alpine"))
	var p1_lat: float = -2.4 if is_2p else 0.0
	var p1 := _spawn_rider("Spieler 1", Color(0.14, 0.80, 0.98), p1_lat, false, cfg.p1_input)
	var snow1: GPUParticles3D = TrackBuilder.create_snowfall_particles(track_theme)
	snow1.position = Vector3(0.0, 9.0, -10.0)
	p1.add_child(snow1)
	_human_riders.append(p1)

	var cam1 := ChaseCamera.new()
	cam1.name = "CameraP1"
	cam1.current = true
	cam1.process_mode = Node.PROCESS_MODE_PAUSABLE
	vp1.add_child(cam1)
	cam1.bind(p1, _track_data)

	var p2: Snowboarder = null
	var cell2: Control = null
	var vp2: SubViewport = null

	if is_2p:
		var divider := ColorRect.new()
		divider.color = Color(0.05, 0.08, 0.14, 1.0)
		divider.custom_minimum_size = Vector2(3, 3)
		split_box.add_child(divider)

		cell2 = Control.new()
		cell2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell2.size_flags_vertical = Control.SIZE_EXPAND_FILL
		split_box.add_child(cell2)

		var svc2 := SubViewportContainer.new()
		svc2.stretch = true
		svc2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cell2.add_child(svc2)

		vp2 = SubViewport.new()
		vp2.name = "ViewportP2"
		vp2.handle_input_locally = false
		vp2.msaa_3d = Viewport.MSAA_4X if GameState.high_graphics else Viewport.MSAA_2X
		vp2.scaling_3d_scale = GameState.get_3d_render_scale()
		vp2.positional_shadow_atlas_size = 4096 if GameState.high_graphics else 2048
		vp2.world_3d = shared_world
		svc2.add_child(vp2)

		p2 = _spawn_rider("Spieler 2", Color(1.0, 0.48, 0.14), 2.4, false, cfg.p2_input)
		var snow2: GPUParticles3D = TrackBuilder.create_snowfall_particles(track_theme)
		snow2.position = Vector3(0.0, 9.0, -10.0)
		p2.add_child(snow2)
		_human_riders.append(p2)

		var cam2 := ChaseCamera.new()
		cam2.name = "CameraP2"
		cam2.current = true
		cam2.process_mode = Node.PROCESS_MODE_PAUSABLE
		vp2.add_child(cam2)
		cam2.bind(p2, _track_data)

	# Optional AI Opponents
	if cfg.enable_ai_opponents:
		var ai_colors: Array[Color] = [
			Color(0.35, 0.92, 0.48),
			Color(0.92, 0.34, 0.78),
			Color(0.98, 0.85, 0.24),
		]
		var ai_lanes: Array[float] = [-5.5, 5.5, -8.5]
		for i: int in range(clampi(cfg.ai_count, 1, 3)):
			var bot := _spawn_rider(
				"KI-Pro %d" % (i + 1),
				ai_colors[i % ai_colors.size()],
				ai_lanes[i % ai_lanes.size()],
				true,
				RunConfig.InputScheme.AUTO_1P,
				cfg.ai_difficulty,
				float(i + 1) * 1.9
			)
			var _unused: Snowboarder = bot

	# Optional Best-Time Ghost
	if cfg.enable_ghost:
		var rec: Dictionary = GameState.get_track_record(cfg.track_id)
		var ghost_data: Array = rec.get("ghost_samples", [])
		if ghost_data.size() >= 2:
			_ghost_rider = GhostRider.new()
			_ghost_rider.name = "BestTimeGhost"
			_ghost_rider.process_mode = Node.PROCESS_MODE_PAUSABLE
			_world_root.add_child(_ghost_rider)
			_ghost_rider.setup(ghost_data)

	# Per-player HUDs layered cleanly on top of each player's viewport cell
	var show_rank: bool = _all_riders.size() > 1
	var use_touch: bool = GameState.should_show_touch_controls()
	var hud1 := HudPanel.new()
	cell1.add_child(hud1)
	hud1.setup(p1, cfg.enable_score_attack, show_rank, _track_data, _all_riders, _ghost_rider, use_touch)
	_huds.append(hud1)

	if is_2p and p2 != null and cell2 != null:
		var hud2 := HudPanel.new()
		cell2.add_child(hud2)
		hud2.setup(p2, cfg.enable_score_attack, show_rank, _track_data, _all_riders, _ghost_rider, false)
		_huds.append(hud2)

	if use_touch:
		_touch_overlay = TouchControlsOverlay.new()
		_touch_overlay.tilt_steering = GameState.tilt_steering
		add_child(_touch_overlay)

	# --- OVERLAYS (Countdown, Pause, Finish) ---
	_build_overlays()


func _spawn_rider(
	p_name: String,
	p_color: Color,
	start_lat: float,
	is_ai: bool,
	scheme: RunConfig.InputScheme,
	ai_diff: RunConfig.AiDifficulty = RunConfig.AiDifficulty.MEDIUM,
	ai_seed: float = 0.0
) -> Snowboarder:
	var rider := Snowboarder.new()
	rider.name = p_name.replace(" ", "_")
	rider.process_mode = Node.PROCESS_MODE_PAUSABLE
	_world_root.add_child(rider)
	var rec: Dictionary = GameState.get_track_record(GameState.config.track_id)
	var ref_splits: Array = rec.get("best_splits", [])
	rider.setup(
		_track_data,
		p_name,
		p_color,
		start_lat,
		is_ai,
		scheme,
		GameState.config.enable_score_attack,
		ai_diff,
		ai_seed,
		ref_splits,
		GameState.config.speed_scale
	)
	rider.finished_race.connect(_on_rider_finished)
	_all_riders.append(rider)
	return rider


func _process(delta: float) -> void:
	if _is_paused:
		SoundManager.update_riding_ambience(delta, 0.0, 0.0, false, false, false)
		return

	if not _race_active:
		_countdown_timer -= delta
		if _countdown_timer > 0.2:
			var sec_num: int = int(ceil(_countdown_timer - 0.2))
			_countdown_label.text = str(sec_num)
			_countdown_label.visible = true
			if sec_num < _last_countdown_num:
				_last_countdown_num = sec_num
				SoundManager.play_countdown(false)
		else:
			_race_active = true
			_countdown_label.text = "GO!"
			SoundManager.play_countdown(true)
			for r: Snowboarder in _all_riders:
				r.race_started = true
			if _ghost_rider != null:
				_ghost_rider.start()
			var tw: Tween = create_tween()
			tw.tween_property(_countdown_label, "modulate:a", 0.0, 0.75)
			tw.tween_callback(func() -> void: _countdown_label.visible = false)

	# Update dynamic wind / snow / ice / rail-grind audio from active human riders
	var max_kmh: float = 0.0
	var max_carve: float = 0.0
	var any_grounded: bool = false
	var any_ice: bool = false
	var any_grinding: bool = false
	for hr: Snowboarder in _human_riders:
		max_kmh = maxf(max_kmh, hr.get_speed_kmh())
		if hr.is_grinding:
			any_grinding = true
		if hr.is_grounded:
			any_grounded = true
			max_carve = maxf(max_carve, hr.get_carve_intensity())
			if hr.surface_type == "ICE":
				any_ice = true
	SoundManager.update_riding_ambience(delta, max_kmh, max_carve, any_grounded, any_ice, _race_active and not _results_shown, any_grinding)

	# Compute live rankings
	var sorted_riders: Array[Snowboarder] = _all_riders.duplicate()
	sorted_riders.sort_custom(_compare_riders)

	for i: int in range(_human_riders.size()):
		var hr: Snowboarder = _human_riders[i]
		var rank: int = sorted_riders.find(hr) + 1
		_huds[i].update_hud(delta, rank, sorted_riders.size())


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: InputEventKey = event
		if k.keycode == KEY_ESCAPE and not _results_shown:
			_toggle_pause()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_R:
			get_tree().paused = false
			restart_requested.emit()
			get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed:
		var jb: InputEventJoypadButton = event
		if jb.button_index == JOY_BUTTON_START and not _results_shown:
			_toggle_pause()
			get_viewport().set_input_as_handled()


func _compare_riders(a: Snowboarder, b: Snowboarder) -> bool:
	if a.has_finished and b.has_finished:
		return a.finish_time < b.finish_time
	if a.has_finished != b.has_finished:
		return a.has_finished
	return a.current_s > b.current_s


func _on_rider_finished(_rider: Snowboarder) -> void:
	if _results_shown:
		return
	for hr: Snowboarder in _human_riders:
		if not hr.has_finished:
			return
	_show_results()


func _show_results() -> void:
	_results_shown = true
	SoundManager.play_finish()
	var cfg: RunConfig = GameState.config
	var sorted_riders: Array[Snowboarder] = _all_riders.duplicate()
	sorted_riders.sort_custom(_compare_riders)

	var lines: Array[String] = []
	for i: int in range(sorted_riders.size()):
		var r: Snowboarder = sorted_riders[i]
		var t_str: String = GameState.format_time(r.finish_time) if r.has_finished else "Unterwegs (%d%%)" % int(r.progress * 100.0)
		var badge: String = ""
		if not r.is_ai and r.has_finished:
			var saved: Dictionary = GameState.save_run_result(
				cfg.track_id,
				r.finish_time,
				r.total_score if cfg.enable_score_attack else 0,
				r.ghost_samples,
				r.checkpoint_splits
			)
			if bool(saved["new_best_time"]):
				badge += "  ★ NEUE BESTZEIT!"
			if cfg.enable_score_attack and bool(saved["new_best_score"]):
				badge += "  ★ HIGHSCORE!"

		if cfg.enable_score_attack:
			lines.append("%d.  %-12s   Zeit: %s   |   Punkte: %d%s" % [i + 1, r.rider_name, t_str, r.total_score, badge])
		else:
			lines.append("%d.  %-12s   Zeit: %s%s" % [i + 1, r.rider_name, t_str, badge])

	_results_body.text = "\n".join(lines)
	_results_overlay.visible = true
	if _touch_overlay != null:
		_touch_overlay.visible = false


func _toggle_pause() -> void:
	_is_paused = not _is_paused
	get_tree().paused = _is_paused
	_pause_overlay.visible = _is_paused
	if _touch_overlay != null:
		_touch_overlay.visible = not _is_paused and not _results_shown


func _build_overlays() -> void:
	# Always-accessible top-center Pause / Menu button
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_top = 10
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_bar)

	var pause_btn := Button.new()
	pause_btn.text = "⏸ Pause / Menü (Esc)"
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.add_theme_font_size_override("font_size", 14)
	pause_btn.pressed.connect(func() -> void:
		if not _results_shown:
			_toggle_pause()
	)
	top_bar.add_child(pause_btn)

	# Countdown Center Label
	var cd_center := CenterContainer.new()
	cd_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cd_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cd_center)

	_countdown_label = Label.new()
	_countdown_label.text = "3"
	_countdown_label.add_theme_font_size_override("font_size", 96)
	_countdown_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
	_countdown_label.add_theme_color_override("font_outline_color", Color(0.05, 0.10, 0.18, 0.9))
	_countdown_label.add_theme_constant_override("outline_size", 12)
	cd_center.add_child(_countdown_label)

	# Pause Overlay
	_pause_overlay = _make_modal_overlay("PAUSE", "")
	var p_btns: VBoxContainer = _pause_overlay.get_meta("buttons_box")
	p_btns.add_child(_make_action_btn("Weiterfahren", _toggle_pause))
	if not GameState.is_mobile_platform():
		p_btns.add_child(_make_action_btn("Vollbild umschalten (F11)", func() -> void: GameState.toggle_fullscreen()))
	p_btns.add_child(_make_action_btn("Ton An / Aus", func() -> void:
		GameState.sound_enabled = not GameState.sound_enabled
		SoundManager.apply_audio_settings()
		GameState.save_settings()
	))
	p_btns.add_child(_make_action_btn("Strecke neu starten (R)", func() -> void:
		get_tree().paused = false
		restart_requested.emit()
	))
	p_btns.add_child(_make_action_btn("Zurück ins Hauptmenü", func() -> void:
		get_tree().paused = false
		return_to_menu_requested.emit()
	))
	p_btns.add_child(_make_action_btn("Spiel beenden", func() -> void:
		get_tree().paused = false
		GameState.save_settings()
		get_tree().quit()
	))
	_pause_overlay.visible = false
	add_child(_pause_overlay)

	# Results Overlay
	_results_overlay = _make_modal_overlay("ZIEL ERREICHT!", "")
	_results_body = _results_overlay.get_meta("body_label")
	var r_btns: VBoxContainer = _results_overlay.get_meta("buttons_box")
	r_btns.add_child(_make_action_btn("Nochmal fahren", func() -> void:
		get_tree().paused = false
		restart_requested.emit()
	))
	r_btns.add_child(_make_action_btn("Zurück zur Streckenauswahl", func() -> void:
		get_tree().paused = false
		return_to_menu_requested.emit()
	))
	_results_overlay.visible = false
	add_child(_results_overlay)


func _make_modal_overlay(title_text: String, body_text: String) -> Control:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.06, 0.12, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.13, 0.22, 0.96)
	style.border_color = Color(0.32, 0.62, 0.92, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	vbox.add_child(title)

	var body := Label.new()
	body.text = body_text
	body.add_theme_font_size_override("font_size", 16)
	body.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0))
	vbox.add_child(body)

	var btns := VBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	vbox.add_child(btns)

	dim.set_meta("body_label", body)
	dim.set_meta("buttons_box", btns)
	return dim


func _make_action_btn(label: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size.y = 44
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(callback)
	return b
