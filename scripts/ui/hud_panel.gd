class_name HudPanel
extends Control

var _rider: Snowboarder = null
var _score_enabled: bool = true

var _name_label: Label = null
var _rank_label: Label = null
var _surface_label: Label = null
var _time_label: Label = null
var _progress_label: Label = null
var _score_label: Label = null
var _speed_label: Label = null
var _dist_label: Label = null
var _charge_bar: ProgressBar = null
var _minimap: TrackMinimap = null
var _trick_banner: Label = null
var _trick_flash_timer: float = 0.0
var _split_banner: Label = null
var _split_flash_timer: float = 0.0


func setup(
	rider: Snowboarder,
	score_enabled: bool,
	show_rank: bool,
	track_data: TrackData = null,
	all_riders: Array[Snowboarder] = [],
	ghost_rider: GhostRider = null,
	compact_for_touch: bool = false
) -> void:
	_rider = rider
	_score_enabled = score_enabled
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_hud(show_rank, track_data, all_riders, ghost_rider, compact_for_touch)
	_rider.trick_landed.connect(_on_trick_landed)
	_rider.checkpoint_reached.connect(_on_checkpoint_reached)


func update_hud(delta: float, rank: int, total_riders: int) -> void:
	if _rider == null:
		return

	_rank_label.text = "Platz %d / %d" % [rank, total_riders]
	_time_label.text = GameState.format_time(_rider.run_timer)
	_progress_label.text = "%d%%" % int(round(_rider.progress * 100.0))
	_speed_label.text = "%d km/h" % int(round(_rider.get_speed_kmh()))
	if _dist_label != null and _rider.track_data != null:
		var rem_m: int = maxi(0, int(round(_rider.track_data.total_length - _rider.current_s)))
		_dist_label.text = "%d m bis Ziel" % rem_m
	if _minimap != null:
		_minimap.refresh()
	_charge_bar.value = _rider.crouch_charge * 100.0
	_charge_bar.visible = _rider.crouch_charge > 0.03

	match _rider.surface_type:
		"RAIL":
			_surface_label.text = "RAIL GRIND!"
			_surface_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.22))
		"ICE":
			_surface_label.text = "EIS – WENIG GRIP"
			_surface_label.add_theme_color_override("font_color", Color(0.45, 0.88, 1.0))
		"KICKER":
			_surface_label.text = "KICKER – SPRUNG!"
			_surface_label.add_theme_color_override("font_color", Color(1.0, 0.65, 0.25))
		"OFF_PISTE":
			_surface_label.text = "TIEF-SCHNEE"
			_surface_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.98))
		_:
			_surface_label.text = "BOOST!" if _rider.boost_timer > 0.0 else ""
			_surface_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.60))

	if _score_enabled:
		_score_label.text = "%d Pkt.  (x%d)" % [_rider.total_score, _rider.combo_multiplier]

	if _split_flash_timer > 0.0:
		_split_flash_timer -= delta
		_split_banner.modulate.a = clampf(_split_flash_timer / 0.55, 0.0, 1.0)
		_split_banner.visible = true
	else:
		_split_banner.visible = false

	if (not _rider.is_grounded or _rider.is_grinding) and not _rider.active_trick_text.is_empty():
		_trick_banner.text = _rider.active_trick_text
		_trick_banner.modulate = Color(1.0, 0.92, 0.45, 1.0)
		_trick_banner.visible = true
	elif _trick_flash_timer > 0.0:
		_trick_flash_timer -= delta
		_trick_banner.modulate.a = clampf(_trick_flash_timer / 0.5, 0.0, 1.0)
		_trick_banner.visible = true
	else:
		_trick_banner.visible = false


func _on_trick_landed(label: String, points: int, clean: bool) -> void:
	if points > 0:
		_trick_banner.text = "%s  +%d" % [label, points]
	else:
		_trick_banner.text = label
	_trick_banner.modulate = Color(0.35, 1.0, 0.62, 1.0) if clean else Color(1.0, 0.42, 0.35, 1.0)
	_trick_flash_timer = 1.6


func _on_checkpoint_reached(cp_index: int, split_time: float, delta_time: float, has_delta: bool) -> void:
	if has_delta:
		_split_banner.text = "Checkpoint %d   %s  (%s)" % [cp_index, GameState.format_time(split_time), GameState.format_delta(delta_time)]
		_split_banner.modulate = Color(0.32, 1.0, 0.58, 1.0) if delta_time <= 0.0 else Color(1.0, 0.46, 0.38, 1.0)
	else:
		_split_banner.text = "Checkpoint %d   %s" % [cp_index, GameState.format_time(split_time)]
		_split_banner.modulate = Color(0.75, 0.92, 1.0, 1.0)
	_split_flash_timer = 2.2


func _build_hud(
	show_rank: bool,
	track_data: TrackData,
	all_riders: Array[Snowboarder],
	ghost_rider: GhostRider,
	compact_for_touch: bool
) -> void:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var root := VBoxContainer.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(root)

	# Top Bar
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)

	var tl := VBoxContainer.new()
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(tl)

	_name_label = _make_hud_label(_rider.rider_name, 18, _rider.jacket_color)
	tl.add_child(_name_label)

	_rank_label = _make_hud_label("Platz 1 / 1", 16, Color(0.95, 0.97, 1.0))
	_rank_label.visible = show_rank
	tl.add_child(_rank_label)

	_surface_label = _make_hud_label("", 15, Color(0.5, 0.9, 1.0))
	tl.add_child(_surface_label)

	var top_right := VBoxContainer.new()
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(top_right)

	_time_label = _make_hud_label("00:00.00", 24, Color(1.0, 1.0, 1.0))
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_right.add_child(_time_label)

	_progress_label = _make_hud_label("0%", 14, Color(0.75, 0.88, 1.0))
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_right.add_child(_progress_label)

	_score_label = _make_hud_label("0 Pkt.  (x1)", 17, Color(1.0, 0.86, 0.35))
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_label.visible = _score_enabled
	top_right.add_child(_score_label)

	# Center Trick & Checkpoint Split Banners
	var center_box := CenterContainer.new()
	center_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center_box)

	var center_stack := VBoxContainer.new()
	center_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_stack.add_theme_constant_override("separation", 6)
	center_box.add_child(center_stack)

	_split_banner = _make_hud_label("", 22, Color(0.35, 1.0, 0.62))
	_split_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_split_banner.visible = false
	center_stack.add_child(_split_banner)

	_trick_banner = _make_hud_label("", 28, Color(1.0, 0.95, 0.45))
	_trick_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_trick_banner.visible = false
	center_stack.add_child(_trick_banner)

	# Bottom Left Minimap + Bottom Right Speedometer & Jump Charge
	var bottom := HBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(bottom)

	if track_data != null and not compact_for_touch:
		var bl := VBoxContainer.new()
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bl.alignment = BoxContainer.ALIGNMENT_END
		bottom.add_child(bl)

		_minimap = TrackMinimap.new()
		bl.add_child(_minimap)
		_minimap.setup(track_data, _rider, all_riders, ghost_rider)

		_dist_label = _make_hud_label("0 m bis Ziel", 13, Color(0.84, 0.92, 1.0))
		_dist_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.add_child(_dist_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(spacer)

	if compact_for_touch:
		# Place speed indicator cleanly in top-right stack on touch devices so it never collides with Jump pad
		_charge_bar = ProgressBar.new()
		_charge_bar.custom_minimum_size = Vector2(130, 8)
		_charge_bar.show_percentage = false
		_charge_bar.visible = false
		top_right.add_child(_charge_bar)

		_speed_label = _make_hud_label("0 km/h", 26, Color(0.95, 0.98, 1.0))
		_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		top_right.add_child(_speed_label)
		return

	var br := VBoxContainer.new()
	br.mouse_filter = Control.MOUSE_FILTER_IGNORE
	br.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_child(br)

	_charge_bar = ProgressBar.new()
	_charge_bar.custom_minimum_size = Vector2(140, 10)
	_charge_bar.show_percentage = false
	_charge_bar.visible = false
	br.add_child(_charge_bar)

	_speed_label = _make_hud_label("0 km/h", 30, Color(0.95, 0.98, 1.0))
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	br.add_child(_speed_label)


func _make_hud_label(text: String, font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.10, 0.85))
	lbl.add_theme_constant_override("outline_size", 5)
	return lbl
