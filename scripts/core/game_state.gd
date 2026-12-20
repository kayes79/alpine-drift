extends Node

const RECORDS_PATH: String = "user://alpine_drift_records.json"

var config: RunConfig = RunConfig.new()
var records: Dictionary = {}


func _ready() -> void:
	_load_records()


func get_track_record(track_id: String) -> Dictionary:
	if records.has(track_id) and records[track_id] is Dictionary:
		return records[track_id]
	return {
		"best_time": -1.0,
		"best_score": 0,
		"ghost_samples": [],
	}


func save_run_result(track_id: String, time_sec: float, score: int, ghost_samples: Array) -> Dictionary:
	var rec: Dictionary = get_track_record(track_id).duplicate(true)
	var new_best_time: bool = false
	var new_best_score: bool = false

	var prev_time: float = float(rec.get("best_time", -1.0))
	if time_sec > 0.0 and (prev_time < 0.0 or time_sec < prev_time):
		rec["best_time"] = snappedf(time_sec, 0.001)
		rec["ghost_samples"] = ghost_samples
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


func _load_records() -> void:
	if not FileAccess.file_exists(RECORDS_PATH):
		return
	var file: FileAccess = FileAccess.open(RECORDS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		records = parsed


func _save_records() -> void:
	var file: FileAccess = FileAccess.open(RECORDS_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(records, "\t"))
