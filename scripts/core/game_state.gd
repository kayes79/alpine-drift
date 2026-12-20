extends Node

const RECORDS_PATH: String = "user://alpine_drift_records.json"
const SETTINGS_PATH: String = "user://alpine_drift_settings.json"
const RECORDS_SCHEMA_VERSION: int = 2

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3440, 1440),
	Vector2i(3840, 2160),
]

var config: RunConfig = RunConfig.new()
var records: Dictionary = {}
var high_graphics: bool = true
var sound_enabled: bool = true
var master_volume: float = 0.85
var fullscreen_pref: bool = false
var resolution_index: int = 2 # Default: 1920x1080 (Full HD)
var touch_controls_pref: bool = false
var tilt_steering: bool = false


func _ready() -> void:
	if is_mobile_platform():
		high_graphics = false
		touch_controls_pref = true
	elif DisplayServer.is_touchscreen_available():
		touch_controls_pref = true
	_load_records()
	_load_settings()
	apply_display_settings()


func is_mobile_platform() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios")


func should_show_touch_controls() -> bool:
	return config.player_count == 1 and touch_controls_pref


func is_fullscreen() -> bool:
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	return (
		mode == DisplayServer.WINDOW_MODE_FULLSCREEN
		or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	)


func set_fullscreen(enabled: bool) -> void:
	fullscreen_pref = enabled
	apply_display_settings()
	save_settings()


func toggle_fullscreen() -> void:
	set_fullscreen(not is_fullscreen())


func set_resolution_index(idx: int) -> void:
	resolution_index = clampi(idx, 0, RESOLUTIONS.size() - 1)
	apply_display_settings()
	save_settings()


func get_selected_resolution() -> Vector2i:
	return RESOLUTIONS[clampi(resolution_index, 0, RESOLUTIONS.size() - 1)]


func get_3d_render_scale() -> float:
	if is_mobile_platform():
		return 1.0 if high_graphics else 0.85
	if not is_fullscreen():
		return 1.0
	var screen_id: int = DisplayServer.window_get_current_screen()
	var screen_size: Vector2i = DisplayServer.screen_get_size(screen_id)
	if screen_size.y <= 0:
		return 1.0
	var target_res: Vector2i = get_selected_resolution()
	return clampf(float(target_res.y) / float(screen_size.y), 0.5, 1.5)


func apply_display_settings() -> void:
	if is_mobile_platform():
		return
	var target_res: Vector2i = get_selected_resolution()
	if fullscreen_pref:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var screen_id: int = DisplayServer.window_get_current_screen()
		var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen_id)
		var win_size := Vector2i(mini(target_res.x, usable.size.x), mini(target_res.y, usable.size.y))
		DisplayServer.window_set_size(win_size)
		var centered_pos: Vector2i = usable.position + (usable.size - win_size) / 2
		DisplayServer.window_set_position(centered_pos)


static func get_resolution_label(idx: int) -> String:
	var res: Vector2i = RESOLUTIONS[clampi(idx, 0, RESOLUTIONS.size() - 1)]
	match res:
		Vector2i(1280, 720):
			return "1280 × 720 (720p HD)"
		Vector2i(1600, 900):
			return "1600 × 900 (900p)"
		Vector2i(1920, 1080):
			return "1920 × 1080 (1080p Full HD)"
		Vector2i(2560, 1440):
			return "2560 × 1440 (1440p QHD)"
		Vector2i(3440, 1440):
			return "3440 × 1440 (Ultrawide)"
		Vector2i(3840, 2160):
			return "3840 × 2160 (4K UHD)"
	return "%d × %d" % [res.x, res.y]


func save_settings() -> void:
	var data: Dictionary = {
		"track_id": config.track_id,
		"player_count": config.player_count,
		"split_layout": int(config.split_layout),
		"p1_input": int(config.p1_input),
		"p2_input": int(config.p2_input),
		"enable_score_attack": config.enable_score_attack,
		"enable_ai_opponents": config.enable_ai_opponents,
		"ai_count": config.ai_count,
		"ai_difficulty": int(config.ai_difficulty),
		"enable_ghost": config.enable_ghost,
		"speed_scale": snappedf(config.speed_scale, 0.01),
		"high_graphics": high_graphics,
		"sound_enabled": sound_enabled,
		"master_volume": snappedf(master_volume, 0.01),
		"fullscreen": fullscreen_pref,
		"resolution_index": resolution_index,
		"touch_controls": touch_controls_pref,
		"tilt_steering": tilt_steering,
	}
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data, "\t"))


func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed
	config.track_id = str(d.get("track_id", config.track_id))
	config.player_count = clampi(int(d.get("player_count", config.player_count)), 1, 2)
	config.split_layout = _int_to_split_layout(int(d.get("split_layout", int(config.split_layout))))
	config.p1_input = _int_to_input_scheme(int(d.get("p1_input", int(config.p1_input))))
	config.p2_input = _int_to_input_scheme(int(d.get("p2_input", int(config.p2_input))))
	config.enable_score_attack = bool(d.get("enable_score_attack", config.enable_score_attack))
	config.enable_ai_opponents = bool(d.get("enable_ai_opponents", config.enable_ai_opponents))
	config.ai_count = clampi(int(d.get("ai_count", config.ai_count)), 1, 3)
	config.ai_difficulty = _int_to_ai_diff(int(d.get("ai_difficulty", int(config.ai_difficulty))))
	config.enable_ghost = bool(d.get("enable_ghost", config.enable_ghost))
	config.speed_scale = clampf(float(d.get("speed_scale", config.speed_scale)), 0.60, 1.40)
	high_graphics = bool(d.get("high_graphics", high_graphics))
	sound_enabled = bool(d.get("sound_enabled", sound_enabled))
	master_volume = clampf(float(d.get("master_volume", master_volume)), 0.05, 1.0)
	fullscreen_pref = bool(d.get("fullscreen", false))
	resolution_index = clampi(int(d.get("resolution_index", resolution_index)), 0, RESOLUTIONS.size() - 1)
	touch_controls_pref = bool(d.get("touch_controls", touch_controls_pref))
	tilt_steering = bool(d.get("tilt_steering", tilt_steering))


func _int_to_split_layout(v: int) -> RunConfig.SplitLayout:
	if v == int(RunConfig.SplitLayout.HORIZONTAL):
		return RunConfig.SplitLayout.HORIZONTAL
	return RunConfig.SplitLayout.VERTICAL


func _int_to_input_scheme(v: int) -> RunConfig.InputScheme:
	match v:
		int(RunConfig.InputScheme.AUTO_1P):
			return RunConfig.InputScheme.AUTO_1P
		int(RunConfig.InputScheme.GAMEPAD_0):
			return RunConfig.InputScheme.GAMEPAD_0
		int(RunConfig.InputScheme.GAMEPAD_1):
			return RunConfig.InputScheme.GAMEPAD_1
		int(RunConfig.InputScheme.WASD):
			return RunConfig.InputScheme.WASD
		int(RunConfig.InputScheme.ARROWS):
			return RunConfig.InputScheme.ARROWS
	return RunConfig.InputScheme.AUTO_1P


func _int_to_ai_diff(v: int) -> RunConfig.AiDifficulty:
	match v:
		int(RunConfig.AiDifficulty.EASY):
			return RunConfig.AiDifficulty.EASY
		int(RunConfig.AiDifficulty.HARD):
			return RunConfig.AiDifficulty.HARD
	return RunConfig.AiDifficulty.MEDIUM


func get_track_record(track_id: String) -> Dictionary:
	if records.has(track_id) and records[track_id] is Dictionary:
		return records[track_id]
	return {
		"best_time": -1.0,
		"best_score": 0,
		"best_splits": [],
		"ghost_samples": [],
	}


func save_run_result(
	track_id: String,
	time_sec: float,
	score: int,
	ghost_samples: Array,
	splits: Array = []
) -> Dictionary:
	var rec: Dictionary = get_track_record(track_id).duplicate(true)
	var new_best_time: bool = false
	var new_best_score: bool = false

	var prev_time: float = float(rec.get("best_time", -1.0))
	if time_sec > 0.0 and (prev_time < 0.0 or time_sec < prev_time):
		rec["best_time"] = snappedf(time_sec, 0.001)
		rec["ghost_samples"] = ghost_samples
		rec["best_splits"] = splits
		new_best_time = true

	var prev_score: int = int(rec.get("best_score", 0))
	if score > prev_score:
		rec["best_score"] = score
		new_best_score = true

	if new_best_time or new_best_score:
		records[track_id] = rec
		_save_records()

	return {
		"new_best_time": new_best_time,
		"new_best_score": new_best_score,
	}


func format_time(seconds: float) -> String:
	if seconds < 0.0:
		return "--:--.--"
	var mins: int = int(seconds / 60.0)
	var secs: float = fmod(seconds, 60.0)
	return "%02d:%05.2f" % [mins, secs]


func format_delta(delta_sec: float) -> String:
	var sign_str: String = "+" if delta_sec >= 0.0 else "-"
	return "%s%.2fs" % [sign_str, absf(delta_sec)]


func clear_all_records() -> void:
	records.clear()
	_save_records()


func _load_records() -> void:
	if not FileAccess.file_exists(RECORDS_PATH):
		return
	var file: FileAccess = FileAccess.open(RECORDS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		# Discard outdated v0.1.0 records from before the natural mountainside terrain update
		if int(parsed.get("_schema_version", 1)) == RECORDS_SCHEMA_VERSION:
			records = parsed
		else:
			records = {}
			_save_records()


func _save_records() -> void:
	var file: FileAccess = FileAccess.open(RECORDS_PATH, FileAccess.WRITE)
	if file == null:
		return
	records["_schema_version"] = RECORDS_SCHEMA_VERSION
	file.store_string(JSON.stringify(records, "\t"))
