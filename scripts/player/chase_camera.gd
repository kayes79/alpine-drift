class_name ChaseCamera
extends Camera3D

var target: Snowboarder = null
var track_data: TrackData = null

var _smooth_forward: Vector3 = Vector3(0.0, 0.0, -1.0)
var _initialized: bool = false


func bind(p_target: Snowboarder, p_track: TrackData) -> void:
	target = p_target
	track_data = p_track
	fov = 70.0
	near = 0.2
	far = 1100.0
	_initialized = false


func _physics_process(delta: float) -> void:
	if target == null:
		return

	var desired_fwd := Vector3(-sin(target.heading_yaw), 0.0, -cos(target.heading_yaw)).normalized()
	if target.velocity.length() > 6.0:
		var vel_flat := Vector3(target.velocity.x, 0.0, target.velocity.z)
		if vel_flat.length_squared() > 0.1:
			desired_fwd = desired_fwd.lerp(vel_flat.normalized(), 0.55).normalized()

	if not _initialized:
		_smooth_forward = desired_fwd
		global_position = target.global_position - _smooth_forward * 7.8 + Vector3(0.0, 3.6, 0.0)
		_initialized = true
	else:
		_smooth_forward = _smooth_forward.lerp(desired_fwd, minf(1.0, delta * 5.2)).normalized()

	var speed_ratio: float = clampf(target.velocity.length() / 40.0, 0.0, 1.0)
	var dist_back: float = lerpf(6.8, 8.6, speed_ratio)
	var height_up: float = lerpf(3.2, 3.9, speed_ratio)

	var desired_pos: Vector3 = target.global_position - _smooth_forward * dist_back + Vector3(0.0, height_up, 0.0)

	# Keep camera cleanly above the snow terrain
	if track_data != null:
		var cam_surf: Dictionary = track_data.project_world_pos(desired_pos, target.current_s - 8.0)
		var min_y: float = float(cam_surf["y"]) + 1.5
		if desired_pos.y < min_y:
			desired_pos.y = min_y

	global_position = global_position.lerp(desired_pos, minf(1.0, delta * 9.5))

	var look_target: Vector3 = target.global_position + _smooth_forward * 7.5 + Vector3(0.0, 1.15, 0.0)
	look_at(look_target, Vector3.UP)

	# Subtle camera bank during carves & FOV speed sensation
	rotation.z = lerpf(rotation.z, target.carve_roll * 0.16, minf(1.0, delta * 7.0))
	var target_fov: float = lerpf(68.0, 86.0, speed_ratio) + (5.0 if target.boost_timer > 0.0 else 0.0)
	fov = lerpf(fov, target_fov, minf(1.0, delta * 5.0))
