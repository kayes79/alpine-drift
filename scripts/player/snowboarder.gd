class_name Snowboarder
extends Node3D

signal trick_landed(label: String, points: int, clean: bool)
signal finished_race(rider: Snowboarder)

const GRAVITY: float = 25.5
const MAX_TRAIL_POINTS: int = 110

var rider_name: String = "Spieler 1"
var jacket_color: Color = Color(0.12, 0.78, 0.96)
var is_ai: bool = false
var ai_difficulty: RunConfig.AiDifficulty = RunConfig.AiDifficulty.MEDIUM
var ai_preferred_lane: float = 0.0
var ai_seed: float = 0.0
var input_scheme: RunConfig.InputScheme = RunConfig.InputScheme.AUTO_1P
var score_enabled: bool = true

var track_data: TrackData = null
var race_started: bool = false
var has_finished: bool = false
var finish_time: float = -1.0
var run_timer: float = 0.0

# Physics state
var velocity: Vector3 = Vector3.ZERO
var current_s: float = 0.0
var current_lateral: float = 0.0
var progress: float = 0.0
var surface_type: String = "SNOW"
var surface_normal: Vector3 = Vector3.UP
var heading_yaw: float = 0.0
var carve_roll: float = 0.0
var is_grounded: bool = true
var air_time: float = 0.0
var crouch_charge: float = 0.0
var prev_jump_held: bool = false
var boost_timer: float = 0.0
var wobble_timer: float = 0.0
var hit_cooldown: float = 0.0

# Trick & score state
var total_score: int = 0
var combo_multiplier: int = 1
var air_spin_deg: float = 0.0
var grab_time: float = 0.0
var active_trick_text: String = ""
var last_surface_y: float = 0.0

# Ghost recording
var ghost_samples: Array = []
var _ghost_record_accum: float = 0.0

# Visual nodes
var _visual_root: Node3D = null
var _body_pivot: Node3D = null
var _board_mesh_node: Node3D = null
var _spray_particles: GPUParticles3D = null
var _trail_mesh_inst: MeshInstance3D = null
var _trail_mesh: ImmediateMesh = null
var _trail_points: Array[Dictionary] = []
var _trail_sample_accum: float = 0.0


func setup(
	p_track: TrackData,
	p_name: String,
	p_color: Color,
	p_start_lat: float,
	p_is_ai: bool,
	p_scheme: RunConfig.InputScheme,
	p_score_enabled: bool,
	p_ai_diff: RunConfig.AiDifficulty = RunConfig.AiDifficulty.MEDIUM,
	p_ai_seed: float = 0.0
) -> void:
	track_data = p_track
	rider_name = p_name
	jacket_color = p_color
	is_ai = p_is_ai
	input_scheme = p_scheme
	score_enabled = p_score_enabled
	ai_difficulty = p_ai_diff
	ai_preferred_lane = p_start_lat
	ai_seed = p_ai_seed

	_build_rider_visuals()
	_build_snow_spray()
	_build_carve_trail()
	reset_to_start(p_start_lat)


func reset_to_start(start_lat: float) -> void:
	current_s = 0.0
	current_lateral = start_lat
	progress = 0.0
	has_finished = false
	finish_time = -1.0
	run_timer = 0.0
	velocity = Vector3.ZERO
	carve_roll = 0.0
	is_grounded = true
	air_time = 0.0
	crouch_charge = 0.0
	prev_jump_held = false
	boost_timer = 0.0
	wobble_timer = 0.0
	hit_cooldown = 0.0
	total_score = 0
	combo_multiplier = 1
	air_spin_deg = 0.0
	grab_time = 0.0
	active_trick_text = ""
	ghost_samples.clear()
	_ghost_record_accum = 0.0
	_trail_points.clear()

	if track_data != null:
		var surf: Dictionary = track_data.sample_surface(0.0, start_lat)
		global_position = surf["pos"]
		surface_normal = surf["normal"]
		last_surface_y = float(surf["y"])
		var fwd: Vector3 = surf["forward"]
		heading_yaw = atan2(-fwd.x, -fwd.z)
		_update_visual_transform(0.0, false)


func get_speed_kmh() -> float:
	return velocity.length() * 3.6


func _physics_process(delta: float) -> void:
	if track_data == null:
		return

	if not race_started:
		_update_visual_transform(delta, false)
		return

	if not has_finished:
		run_timer += delta

	hit_cooldown = maxf(0.0, hit_cooldown - delta)
	boost_timer = maxf(0.0, boost_timer - delta)
	wobble_timer = maxf(0.0, wobble_timer - delta)

	var inp: Dictionary
	if has_finished:
		# Smooth auto-brake after finish line
		inp = {
			"steer": clampf(-current_lateral * 0.08, -0.4, 0.4),
			"throttle": -0.85,
			"jump_held": false,
			"grab_held": false,
		}
	elif is_ai:
		inp = InputProvider.sample_ai_input(
			current_s,
			current_lateral,
			velocity.length(),
			is_grounded,
			track_data,
			ai_preferred_lane,
			ai_difficulty,
			ai_seed
		)
	else:
		inp = InputProvider.sample_player_input(input_scheme)

	var steer: float = float(inp["steer"])
	var throttle: float = float(inp["throttle"])
	var jump_held: bool = bool(inp["jump_held"])
	var grab_held: bool = bool(inp["grab_held"])

	var surf: Dictionary = track_data.project_world_pos(global_position, current_s)
	current_s = float(surf["s"])
	current_lateral = float(surf["lateral"])
	progress = float(surf["progress"])
	surface_type = str(surf["surface_type"])
	surface_normal = surf["normal"]
	var ground_y: float = float(surf["y"])
	var half_w: float = float(surf["half_width"])
	var on_kicker_lip: bool = bool(surf["kicker_lip"])

	if is_grounded:
		_step_grounded(delta, steer, throttle, jump_held, surf, ground_y, half_w, on_kicker_lip)
	else:
		_step_airborne(delta, steer, grab_held, ground_y)

	_check_obstacle_collisions()

	# Prevent going past outer canyon bounds
	var max_lat: float = half_w * 2.15
	if absf(current_lateral) > max_lat:
		var s_right: Vector3 = surf["right"]
		var push_in: Vector3 = -s_right * signf(current_lateral)
		global_position += push_in * (absf(current_lateral) - max_lat)
		velocity += push_in * 8.0

	# Check finish line crossing
	if not has_finished and current_s >= track_data.total_length:
		has_finished = true
		finish_time = run_timer
		finished_race.emit(self)

	# Record ghost samples every 0.1s for human players
	if not is_ai and not has_finished:
		_ghost_record_accum += delta
		if _ghost_record_accum >= 0.1:
			_ghost_record_accum -= 0.1
			ghost_samples.append([
				snappedf(run_timer, 0.01),
				snappedf(global_position.x, 0.05),
				snappedf(global_position.y, 0.05),
				snappedf(global_position.z, 0.05),
				snappedf(heading_yaw, 0.02),
				snappedf(carve_roll, 0.02),
			])

	prev_jump_held = jump_held
	last_surface_y = ground_y
	_update_visual_transform(delta, grab_held)
	_update_particles(steer, throttle)
	_update_carve_trail(delta)


func _step_grounded(
	delta: float,
	steer: float,
	throttle: float,
	jump_held: bool,
	surf: Dictionary,
	ground_y: float,
	_half_w: float,
	on_kicker_lip: bool
) -> void:
	var grip: float = 1.0
	var base_drag: float = 0.0042
	if surface_type == "ICE":
		grip = 0.36
		base_drag = 0.0022
	elif surface_type == "OFF_PISTE":
		grip = 0.78
		base_drag = 0.0115

	# Smoothly rotate heading with steer input
	var speed: float = velocity.length()
	var turn_speed: float = lerpf(1.75, 2.35, clampf(speed / 28.0, 0.0, 1.0)) * lerpf(0.55, 1.0, grip)
	if wobble_timer > 0.0:
		turn_speed *= 0.45
	heading_yaw -= steer * turn_speed * delta

	# Keep rider generally facing downhill (prevent spinning 180 uphill forever)
	var track_fwd: Vector3 = surf["forward"]
	var track_yaw: float = atan2(-track_fwd.x, -track_fwd.z)
	var yaw_diff: float = wrapf(heading_yaw - track_yaw, -PI, PI)
	yaw_diff = clampf(yaw_diff, -1.22, 1.22)
	heading_yaw = track_yaw + yaw_diff

	var board_fwd_flat := Vector3(-sin(heading_yaw), 0.0, -cos(heading_yaw)).normalized()
	var board_fwd: Vector3 = (board_fwd_flat - surface_normal * board_fwd_flat.dot(surface_normal)).normalized()
	var board_right: Vector3 = board_fwd.cross(surface_normal).normalized()

	# Downhill gravity projected onto slope
	var grav_vec := Vector3(0.0, -GRAVITY, 0.0)
	var slope_accel: Vector3 = grav_vec - surface_normal * grav_vec.dot(surface_normal)

	# Forward push / tuck boost / brake
	var tuck_push: float = 0.0
	if throttle > 0.0:
		tuck_push = throttle * 6.8
		base_drag *= 0.72
	elif throttle < 0.0:
		# Hard braking carve
		var brake_force: float = absf(throttle) * lerpf(8.0, 18.5, grip)
		velocity = velocity.move_toward(Vector3.ZERO, brake_force * delta)

	if boost_timer > 0.0:
		tuck_push += 12.0

	# Kick off smoothly from standstill
	if speed < 10.0 and not has_finished:
		tuck_push += 11.0

	velocity += (slope_accel + board_fwd * tuck_push) * delta

	# Decompose velocity along board axes for snappy carving physics
	var fwd_speed: float = velocity.dot(board_fwd)
	var lat_speed: float = velocity.dot(board_right)
	var edge_bite: float = lerpf(1.6, 8.8, grip)
	lat_speed = move_toward(lat_speed, 0.0, (absf(lat_speed) * edge_bite + 3.5 * grip) * delta)

	# Carving slows down gently on sharp edges
	var carve_drag: float = absf(steer) * 0.0022 * grip
	var total_drag: float = (base_drag + carve_drag) * fwd_speed * absf(fwd_speed)
	fwd_speed = maxf(0.0, fwd_speed - total_drag * delta)
	var max_speed: float = 47.0 if boost_timer > 0.0 else (43.0 if surface_type == "ICE" else 39.5)
	fwd_speed = minf(fwd_speed, max_speed)

	velocity = board_fwd * fwd_speed + board_right * lat_speed

	# Charge jump crouch
	if jump_held:
		crouch_charge = minf(1.0, crouch_charge + delta * 2.8)
	var jump_released: bool = (not jump_held) and prev_jump_held

	# Apply horizontal motion and snap to snow
	global_position += velocity * delta
	var next_surf: Dictionary = track_data.project_world_pos(global_position, current_s)
	var next_y: float = float(next_surf["y"])

	var launch_vy: float = 0.0
	if jump_released and not has_finished:
		launch_vy = lerpf(8.8, 13.8, crouch_charge)
		if surface_type == "KICKER" or on_kicker_lip:
			launch_vy += 4.6
		crouch_charge = 0.0
	elif on_kicker_lip and speed > 16.0:
		# Natural kicker launch even without manually releasing jump
		launch_vy = clampf(speed * 0.34, 7.5, 13.5)
		crouch_charge = 0.0

	if launch_vy > 0.0:
		is_grounded = false
		air_time = 0.0
		air_spin_deg = 0.0
		grab_time = 0.0
		active_trick_text = ""
		velocity.y = maxf(velocity.y, 0.0) + launch_vy
		global_position.y = next_y + 0.18
	else:
		# Check if cresting a steep drop fast enough to catch air
		var natural_drop: float = (global_position.y - next_y)
		if natural_drop > 0.65 and speed > 22.0:
			is_grounded = false
			air_time = 0.0
			air_spin_deg = 0.0
			grab_time = 0.0
		else:
			global_position.y = next_y

	# Smooth visual carve lean angle
	var target_roll: float = -steer * clampf(speed / 18.0, 0.25, 1.0) * 0.58
	if throttle < -0.3:
		target_roll += signf(steer if absf(steer) > 0.1 else 1.0) * 0.25
	carve_roll = lerpf(carve_roll, target_roll, minf(1.0, delta * 9.5))


func _step_airborne(delta: float, steer: float, grab_held: bool, ground_y: float) -> void:
	air_time += delta
	crouch_charge = lerpf(crouch_charge, 1.0 if grab_held else 0.0, delta * 10.0)

	# Spin & grab tricks in the air
	if absf(steer) > 0.08:
		var spin_rate: float = 340.0 if grab_held else 390.0
		air_spin_deg += steer * spin_rate * delta

	if grab_held and air_time > 0.12:
		grab_time += delta

	if score_enabled and air_time > 0.2:
		active_trick_text = _build_trick_label()

	# Ballistic motion
	velocity.y -= GRAVITY * delta
	global_position += velocity * delta

	var next_surf: Dictionary = track_data.project_world_pos(global_position, current_s)
	var next_y: float = float(next_surf["y"])
	if global_position.y <= next_y:
		global_position.y = next_y
		is_grounded = true
		_handle_landing(next_surf)
	else:
		carve_roll = lerpf(carve_roll, -steer * 0.35, delta * 5.0)
	var _unused: float = ground_y


func _handle_landing(surf: Dictionary) -> void:
	var n: Vector3 = surf["normal"]
	# Project velocity cleanly along landing slope
	velocity = velocity - n * minf(0.0, velocity.dot(n))

	var spin_abs: float = absf(air_spin_deg)
	var did_trick: bool = (spin_abs >= 140.0 or grab_time >= 0.22) and air_time >= 0.32

	# Forgiving alignment check: within 48 deg of straight or 180-switch landing
	var mod_angle: float = fposmod(spin_abs, 180.0)
	var align_error: float = minf(mod_angle, 180.0 - mod_angle)
	var clean: bool = align_error < 48.0 or spin_abs < 65.0

	if did_trick:
		var label: String = _build_trick_label()
		if clean:
			boost_timer = 1.1
			velocity *= 1.09
			if score_enabled:
				var spin_steps: int = int(round(spin_abs / 180.0))
				var pts: int = (spin_steps * 250 + int(grab_time * 420.0) + int(air_time * 160.0)) * combo_multiplier
				total_score += pts
				combo_multiplier = mini(combo_multiplier + 1, 5)
				trick_landed.emit(label + "!", pts, true)
		else:
			wobble_timer = 0.55
			velocity *= 0.78
			combo_multiplier = 1
			if score_enabled:
				trick_landed.emit("Unsauber gelandet!", 0, false)
	elif air_time > 0.35:
		# Smooth jump landing bonus
		if score_enabled:
			var air_pts: int = int(air_time * 140.0)
			total_score += air_pts
			trick_landed.emit("Big Air", air_pts, true)

	air_spin_deg = 0.0
	grab_time = 0.0
	active_trick_text = ""


func _build_trick_label() -> String:
	var parts: Array[String] = []
	var spins: int = int(round(absf(air_spin_deg) / 180.0)) * 180
	if spins >= 180:
		parts.append("%d° Spin" % spins)
	if grab_time >= 0.18:
		parts.append("Indy Grab")
	if parts.is_empty():
		return "Air Time"
	return " + ".join(parts)


func _check_obstacle_collisions() -> void:
	if hit_cooldown > 0.0:
		return
	for obs: Dictionary in track_data.obstacles:
		var obs_s: float = float(obs["s"])
		if absf(obs_s - current_s) > 5.5:
			continue
		var obs_pos: Vector3 = obs["pos"]
		var obs_r: float = float(obs["radius"])
		var obs_h: float = float(obs["height"])
		if global_position.y > obs_pos.y + obs_h * 0.72:
			continue
		var dx: float = global_position.x - obs_pos.x
		var dz: float = global_position.z - obs_pos.z
		var dist_sq: float = dx * dx + dz * dz
		var min_dist: float = obs_r + 0.62
		if dist_sq < min_dist * min_dist:
			var push_dir := Vector3(dx, 0.0, dz)
			if push_dir.length_squared() < 0.001:
				push_dir = Vector3(1.0, 0.0, 0.0)
			push_dir = push_dir.normalized()
			global_position += push_dir * (min_dist - sqrt(dist_sq) + 0.35)
			velocity = velocity * 0.56 + push_dir * 7.5
			wobble_timer = 0.6
			hit_cooldown = 0.45
			combo_multiplier = 1
			if score_enabled and not is_ai:
				trick_landed.emit("Hindernis gestreift!", 0, false)
			break


func _update_visual_transform(_delta: float, grab_held: bool) -> void:
	if _visual_root == null:
		return
	var board_fwd_flat := Vector3(-sin(heading_yaw), 0.0, -cos(heading_yaw)).normalized()
	var up_axis: Vector3 = surface_normal if is_grounded else Vector3.UP
	var fwd_axis: Vector3 = (board_fwd_flat - up_axis * board_fwd_flat.dot(up_axis)).normalized()
	if fwd_axis.length_squared() < 0.001:
		fwd_axis = board_fwd_flat
	var right_axis: Vector3 = fwd_axis.cross(up_axis).normalized()
	up_axis = right_axis.cross(fwd_axis).normalized()

	var aligned_basis := Basis(right_axis, up_axis, -fwd_axis)
	var spin_rad: float = deg_to_rad(-air_spin_deg) if not is_grounded else 0.0
	var wobble_roll: float = sin(Time.get_ticks_msec() * 0.04) * 0.32 * wobble_timer if wobble_timer > 0.0 else 0.0
	var grab_pitch: float = 0.28 if (not is_grounded and grab_held) else 0.0

	_visual_root.basis = aligned_basis * Basis.from_euler(Vector3(grab_pitch, spin_rad, carve_roll + wobble_roll))

	if _body_pivot != null:
		# Crouch rider knees when charging jump or grabbing in air
		_body_pivot.position.y = lerpf(0.0, -0.34, crouch_charge)
		_body_pivot.rotation.x = lerpf(0.0, 0.36, crouch_charge)


func _update_particles(steer: float, throttle: float) -> void:
	if _spray_particles == null:
		return
	var speed: float = velocity.length()
	var carve_intensity: float = absf(steer) + (0.85 if throttle < -0.25 else 0.0)
	_spray_particles.emitting = is_grounded and speed > 8.5 and carve_intensity > 0.22


func _update_carve_trail(delta: float) -> void:
	if _trail_mesh == null:
		return
	_trail_sample_accum += delta
	if _trail_sample_accum >= 0.045:
		_trail_sample_accum = 0.0
		if is_grounded and velocity.length() > 3.0:
			var board_fwd := Vector3(-sin(heading_yaw), 0.0, -cos(heading_yaw)).normalized()
			var rgt: Vector3 = board_fwd.cross(surface_normal).normalized()
			_trail_points.append({
				"pos": global_position + surface_normal * 0.06,
				"right": rgt,
				"break": false,
			})
			if _trail_points.size() > MAX_TRAIL_POINTS:
				_trail_points.pop_front()
		elif not _trail_points.is_empty():
			_trail_points[_trail_points.size() - 1]["break"] = true

	_trail_mesh.clear_surfaces()
	if _trail_points.size() < 2:
		return

	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_w: float = 0.24
	for i: int in range(_trail_points.size() - 1):
		var p0: Dictionary = _trail_points[i]
		if bool(p0["break"]):
			continue
		var p1: Dictionary = _trail_points[i + 1]
		var pos0: Vector3 = p0["pos"]
		var rgt0: Vector3 = p0["right"]
		var pos1: Vector3 = p1["pos"]
		var rgt1: Vector3 = p1["right"]
		var a0: Vector3 = pos0 - rgt0 * half_w
		var b0: Vector3 = pos0 + rgt0 * half_w
		var a1: Vector3 = pos1 - rgt1 * half_w
		var b1: Vector3 = pos1 + rgt1 * half_w

		# Clockwise upward facing ribbon
		_trail_mesh.surface_set_normal(Vector3.UP)
		_trail_mesh.surface_add_vertex(a0)
		_trail_mesh.surface_set_normal(Vector3.UP)
		_trail_mesh.surface_add_vertex(a1)
		_trail_mesh.surface_set_normal(Vector3.UP)
		_trail_mesh.surface_add_vertex(b0)

		_trail_mesh.surface_set_normal(Vector3.UP)
		_trail_mesh.surface_add_vertex(b0)
		_trail_mesh.surface_set_normal(Vector3.UP)
		_trail_mesh.surface_add_vertex(a1)
		_trail_mesh.surface_set_normal(Vector3.UP)
		_trail_mesh.surface_add_vertex(b1)
	_trail_mesh.surface_end()


func _build_rider_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	# Snowboard
	var board_mat := StandardMaterial3D.new()
	board_mat.albedo_color = jacket_color.darkened(0.18)
	board_mat.metallic = 0.25
	board_mat.roughness = 0.25

	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(0.42, 0.07, 1.85)
	_board_mesh_node = MeshInstance3D.new()
	_board_mesh_node.mesh = board_mesh
	_board_mesh_node.material_override = board_mat
	_board_mesh_node.position = Vector3(0.0, 0.06, 0.0)
	_visual_root.add_child(_board_mesh_node)

	# Bright nose accent stripe on snowboard
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(1.0, 1.0, 1.0)
	stripe_mat.emission_enabled = true
	stripe_mat.emission = jacket_color
	stripe_mat.emission_energy_multiplier = 0.45
	var stripe := MeshInstance3D.new()
	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(0.32, 0.08, 0.45)
	stripe.mesh = stripe_mesh
	stripe.material_override = stripe_mat
	stripe.position = Vector3(0.0, 0.07, -0.58)
	_visual_root.add_child(stripe)

	# Articulated rider body (turned ~42 deg in snowboard stance)
	_body_pivot = Node3D.new()
	_body_pivot.rotation.y = deg_to_rad(38.0)
	_visual_root.add_child(_body_pivot)

	var pants_mat := StandardMaterial3D.new()
	pants_mat.albedo_color = Color(0.14, 0.17, 0.24)
	pants_mat.roughness = 0.8

	var jacket_mat := StandardMaterial3D.new()
	jacket_mat.albedo_color = jacket_color
	jacket_mat.roughness = 0.55

	var helmet_mat := StandardMaterial3D.new()
	helmet_mat.albedo_color = Color(0.94, 0.96, 1.0)
	helmet_mat.roughness = 0.28

	var goggle_mat := StandardMaterial3D.new()
	goggle_mat.albedo_color = Color(1.0, 0.55, 0.12)
	goggle_mat.metallic = 0.85
	goggle_mat.roughness = 0.12

	# Boots & legs
	var leg_mesh := CapsuleMesh.new()
	leg_mesh.radius = 0.12
	leg_mesh.height = 0.72
	for z_off: float in [-0.30, 0.30]:
		var leg := MeshInstance3D.new()
		leg.mesh = leg_mesh
		leg.material_override = pants_mat
		leg.position = Vector3(0.0, 0.44, z_off)
		_body_pivot.add_child(leg)

	# Torso / Alpine Jacket
	var torso := MeshInstance3D.new()
	var torso_mesh := BoxMesh.new()
	torso_mesh.size = Vector3(0.46, 0.66, 0.54)
	torso.mesh = torso_mesh
	torso.material_override = jacket_mat
	torso.position = Vector3(0.0, 1.08, 0.0)
	_body_pivot.add_child(torso)

	# Arms extended slightly for snowboard balance
	var arm_mesh := CapsuleMesh.new()
	arm_mesh.radius = 0.09
	arm_mesh.height = 0.56
	for side_z: float in [-0.40, 0.40]:
		var arm := MeshInstance3D.new()
		arm.mesh = arm_mesh
		arm.material_override = jacket_mat
		arm.position = Vector3(0.02, 1.15, side_z)
		arm.rotation.x = side_z * 1.15
		_body_pivot.add_child(arm)

	# Helmet
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.21
	head_mesh.height = 0.42
	head.mesh = head_mesh
	head.material_override = helmet_mat
	head.position = Vector3(0.0, 1.62, 0.0)
	_body_pivot.add_child(head)

	# Ski goggles facing downhill
	var goggles := MeshInstance3D.new()
	var goggle_mesh := BoxMesh.new()
	goggle_mesh.size = Vector3(0.26, 0.11, 0.18)
	goggles.mesh = goggle_mesh
	goggles.material_override = goggle_mat
	goggles.position = Vector3(-0.12, 1.64, -0.14)
	goggles.rotation.y = deg_to_rad(-38.0)
	_body_pivot.add_child(goggles)


func _build_snow_spray() -> void:
	_spray_particles = GPUParticles3D.new()
	_spray_particles.name = "SnowSpray"
	_spray_particles.amount = 48
	_spray_particles.lifetime = 0.52
	_spray_particles.emitting = false
	_spray_particles.position = Vector3(0.0, 0.16, 0.55)

	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, 0.85, 1.0)
	pmat.spread = 38.0
	pmat.initial_velocity_min = 3.0
	pmat.initial_velocity_max = 7.5
	pmat.gravity = Vector3(0.0, -11.0, 0.0)
	pmat.scale_min = 0.10
	pmat.scale_max = 0.26
	pmat.color = Color(0.94, 0.97, 1.0, 0.85)
	_spray_particles.process_material = pmat

	var flake := SphereMesh.new()
	flake.radius = 0.5
	flake.height = 1.0
	flake.radial_segments = 6
	flake.rings = 4
	var flake_mat := StandardMaterial3D.new()
	flake_mat.albedo_color = Color(0.96, 0.98, 1.0)
	flake_mat.roughness = 0.9
	flake.material = flake_mat
	_spray_particles.draw_pass_1 = flake

	_visual_root.add_child(_spray_particles)


func _build_carve_trail() -> void:
	_trail_mesh = ImmediateMesh.new()
	_trail_mesh_inst = MeshInstance3D.new()
	_trail_mesh_inst.name = "CarveTrail"
	_trail_mesh_inst.top_level = true
	_trail_mesh_inst.mesh = _trail_mesh
	_trail_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var trail_mat := StandardMaterial3D.new()
	trail_mat.albedo_color = Color(0.68, 0.78, 0.92, 0.52)
	trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	trail_mat.roughness = 0.95
	trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail_mesh_inst.material_override = trail_mat

	add_child(_trail_mesh_inst)
