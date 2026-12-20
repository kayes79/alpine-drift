class_name TrackMinimap
extends Control

var _track_data: TrackData = null
var _focus_rider: Snowboarder = null
var _all_riders: Array[Snowboarder] = []
var _ghost_rider: GhostRider = null

var _path_points: PackedVector2Array = PackedVector2Array()
var _min_x: float = -50.0
var _max_x: float = 50.0
var _min_z: float = -1400.0
var _max_z: float = 0.0


func setup(
	track_data: TrackData,
	focus_rider: Snowboarder,
	all_riders: Array[Snowboarder],
	ghost_rider: GhostRider
) -> void:
	_track_data = track_data
	_focus_rider = focus_rider
	_all_riders = all_riders
	_ghost_rider = ghost_rider
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(138, 178)
	_precompute_bounds()
	queue_redraw()


func refresh() -> void:
	queue_redraw()


func _precompute_bounds() -> void:
	if _track_data == null:
		return
	_min_x = INF
	_max_x = -INF
	_min_z = INF
	_max_z = -INF
	_path_points.clear()

	var step: float = 24.0
	var s: float = 0.0
	while s <= _track_data.total_length:
		var c: Dictionary = _track_data.sample_centerline(s)
		var p: Vector3 = c["pos"]
		_min_x = minf(_min_x, p.x)
		_max_x = maxf(_max_x, p.x)
		_min_z = minf(_min_z, p.z)
		_max_z = maxf(_max_z, p.z)
		_path_points.append(Vector2(p.x, p.z))
		s += step

	var end_c: Dictionary = _track_data.sample_centerline(_track_data.total_length)
	var ep: Vector3 = end_c["pos"]
	_path_points.append(Vector2(ep.x, ep.z))
	_min_x = minf(_min_x, ep.x) - 18.0
	_max_x = maxf(_max_x, ep.x) + 18.0
	_min_z = minf(_min_z, ep.z) - 20.0
	_max_z = maxf(_max_z, ep.z) + 20.0


func _world_to_map(wx: float, wz: float) -> Vector2:
	var pad_x: float = 16.0
	var pad_top: float = 14.0
	var pad_bot: float = 28.0
	var w: float = maxf(size.x - pad_x * 2.0, 10.0)
	var h: float = maxf(size.y - pad_top - pad_bot, 10.0)
	var nx: float = (wx - _min_x) / maxf(_max_x - _min_x, 1.0)
	# Start at top of minimap (z=0), finish at bottom (z=-length)
	var nz: float = (_max_z - wz) / maxf(_max_z - _min_z, 1.0)
	return Vector2(pad_x + clampf(nx, 0.0, 1.0) * w, pad_top + clampf(nz, 0.0, 1.0) * h)


func _draw() -> void:
	if _track_data == null or _path_points.size() < 2:
		return

	# Frosted dark alpine card backdrop
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color(0.05, 0.09, 0.16, 0.62), true)
	draw_rect(rect, Color(0.36, 0.64, 0.92, 0.55), false, 1.5)

	# Draw sculpted track curve
	var mapped := PackedVector2Array()
	mapped.resize(_path_points.size())
	for i: int in range(_path_points.size()):
		var pt: Vector2 = _path_points[i]
		mapped[i] = _world_to_map(pt.x, pt.y)

	draw_polyline(mapped, Color(0.74, 0.88, 1.0, 0.85), 5.0, true)
	draw_polyline(mapped, Color(0.18, 0.36, 0.56, 0.9), 2.0, true)

	# Start & Finish markers
	draw_circle(mapped[0], 4.0, Color(0.22, 0.90, 0.48))
	draw_circle(mapped[mapped.size() - 1], 4.5, Color(1.0, 0.38, 0.16))

	# Shortcut boost gates (golden dots)
	for bg: Dictionary in _track_data.boost_gates:
		var bp: Vector3 = bg["pos"]
		draw_circle(_world_to_map(bp.x, bp.z), 2.6, Color(1.0, 0.86, 0.22, 0.9))

	# Ghost dot
	if _ghost_rider != null and _ghost_rider.visible:
		var gp: Vector3 = _ghost_rider.global_position
		draw_circle(_world_to_map(gp.x, gp.z), 3.6, Color(0.55, 0.95, 1.0, 0.72))

	# Other riders
	for r: Snowboarder in _all_riders:
		if r == _focus_rider:
			continue
		var rp: Vector3 = r.global_position
		draw_circle(_world_to_map(rp.x, rp.z), 3.8, r.jacket_color)

	# Focus rider highlighted with white outline
	if _focus_rider != null:
		var fp: Vector3 = _focus_rider.global_position
		var fpos: Vector2 = _world_to_map(fp.x, fp.z)
		draw_circle(fpos, 6.0, Color(1.0, 1.0, 1.0))
		draw_circle(fpos, 4.3, _focus_rider.jacket_color)

		# Remaining distance progress bar along bottom edge
		var bar_y: float = size.y - 14.0
		var bar_w: float = size.x - 20.0
		draw_rect(Rect2(10.0, bar_y, bar_w, 5.0), Color(0.16, 0.24, 0.36, 0.9), true)
		draw_rect(Rect2(10.0, bar_y, bar_w * clampf(_focus_rider.progress, 0.0, 1.0), 5.0), _focus_rider.jacket_color, true)
