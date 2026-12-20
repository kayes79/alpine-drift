extends Node

const RECORDS_PATH: String = "user://alpine_drift_records.json"
const RECORDS_SCHEMA_VERSION: int = 2

var config: RunConfig = RunConfig.new()
var records: Dictionary = {}
var high_graphics: bool = true
var sound_enabled: bool = true
var master_volume: float = 0.85


func _ready() -> void:
	_load_records()


func is_fullscreen() -> bool:
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	return (
		mode == DisplayServer.WINDOW_MODE_FULLSCREEN
		or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	)


func set_fullscreen(enabled: bool) -> void:
	if enabled:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func toggle_fullscreen() -> void:
	set_fullscreen(not is_fullscreen())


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
