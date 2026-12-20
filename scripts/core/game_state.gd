extends Node

const RECORDS_PATH: String = "user://alpine_drift_records.json"
const SETTINGS_PATH: String = "user://alpine_drift_settings.json"
const RECORDS_SCHEMA_VERSION: int = 2

var config: RunConfig = RunConfig.new()
var records: Dictionary = {}
var high_graphics: bool = true
var sound_enabled: bool = true
var master_volume: float = 0.85
var fullscreen_pref: bool = false


func _ready() -> void:
	_load_records()
	_load_settings()
	if fullscreen_pref:
		set_fullscreen(true)


func is_fullscreen() -> bool:
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	return (
		mode == DisplayServer.WINDOW_MODE_FULLSCREEN
		or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	)


func set_fullscreen(enabled: bool) -> void:
	fullscreen_pref = enabled
	if enabled:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	save_settings()


func toggle_fullscreen() -> void:
	set_fullscreen(not is_fullscreen())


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
