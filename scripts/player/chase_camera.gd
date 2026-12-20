class_name ChaseCamera
extends Camera3D

var target: Snowboarder = null
var track_data: TrackData = null

var _smooth_forward: Vector3 = Vector3(0.0, -0.25, -0.96)
var _initialized: bool = false
var _shake_strength: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func bind(p_target: Snowboarder, p_track: TrackData) -> void:
	target = p_target
	track_data = p_track
	fov = 72.0
	near = 0.2
	far = 1100.0
	_initialized = false
	_shake_strength = 0.0
	if target != null and not target.impact_occurred.is_connected(_on_impact):
		target.impact_occurred.connect(_on_impact)


func _on_impact(strength: float) -> void:
	_shake_strength = maxf(_shake_strength, clampf(strength, 0.0, 1.0))


func _physics_process(delta: float) -> void:
	if target == null:
		return

	# Follow the actual 3D downhill slope tangent so the camera pitches down with the mountain
	var slope_fwd := Vector3(-sin(target.heading_yaw), -0.24, -cos(target.heading_yaw)).normalized()
	if track_data != null:
		var c: Dictionary = track_data.sample_centerline(target.current_s)
		var c_fwd: Vector3 = c["forward"]
		var rider_flat := Vector3(-sin(target.heading_yaw), 0.0, -cos(target.heading_yaw)).normalized()
		slope_fwd = Vector3(
			lerpf(c_fwd.x, rider_flat.x, 0.48),
			c_fwd.y,
			lerpf(c_fwd.z, rider_flat.z, 0.48)
		).normalized()

	if target.velocity.length() > 6.0:
		slope_fwd = slope_fwd.lerp(target.velocity.normalized(), 0.35).normalized()

	var speed_ratio: float = clampf(target.velocity.length() / 40.0, 0.0, 1.0)
	var dist_back: float = lerpf(5.6, 6.8, speed_ratio)
	var height_up: float = lerpf(2.7, 3.3, speed_ratio)

	if not _initialized:
		_smooth_forward = slope_fwd
		global_position = target.global_position - _smooth_forward * dist_back + Vector3(0.0, height_up, 0.0)
		_initialized = true
	else:
		_smooth_forward = _smooth_forward.lerp(slope_fwd, minf(1.0, delta * 6.5)).normalized()

	var desired_pos: Vector3 = target.global_position - _smooth_forward * dist_back + Vector3(0.0, height_up, 0.0)
	global_position = global_position.lerp(desired_pos, minf(1.0, delta * 18.0))

	# Clamp final camera position cleanly above the snow surface
	if track_data != null:
		var cam_surf: Dictionary = track_data.project_world_pos(global_position, target.current_s - dist_back)
		var min_y: float = float(cam_surf["y"]) + 1.85
		if global_position.y < min_y:
			global_position.y = min_y

	# Aim through the snowboarder down the upcoming slope
	var look_target: Vector3 = target.global_position + _smooth_forward * 9.5 + Vector3(0.0, 0.75, 0.0)
	if _shake_strength > 0.005:
		_shake_strength = move_toward(_shake_strength, 0.0, delta * 3.2)
		var amp: float = _shake_strength * 0.22
		global_position += Vector3(
			_rng.randf_range(-amp, amp),
			_rng.randf_range(-amp * 0.8, amp * 0.8),
			0.0
		)
	if not look_target.is_equal_approx(global_position):
		look_at(look_target, Vector3.UP)

	# Subtle camera bank during carves & dynamic speed FOV
	rotation.z = lerpf(rotation.z, target.carve_roll * 0.14, minf(1.0, delta * 7.0))
	var target_fov: float = lerpf(70.0, 86.0, speed_ratio) + (4.5 if target.boost_timer > 0.0 else 0.0)
	fov = lerpf(fov, target_fov, minf(1.0, delta * 5.5))
