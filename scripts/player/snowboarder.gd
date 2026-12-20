class_name Snowboarder
extends Node3D

signal trick_landed(label: String, points: int, clean: bool)
signal checkpoint_reached(cp_index: int, split_time: float, delta_time: float, has_delta: bool)
signal impact_occurred(strength: float)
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
var speed_scale: float = 1.0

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
var landing_squash: float = 0.0
var prev_jump_held: bool = false
var boost_timer: float = 0.0
var wobble_timer: float = 0.0
var hit_cooldown: float = 0.0
var _last_steer: float = 0.0
var _last_throttle: float = 0.0

# Checkpoints & Splits
var next_checkpoint_idx: int = 0
var checkpoint_splits: Array = []
var reference_splits: Array = []

# Trick, grind & score state
var total_score: int = 0
var combo_multiplier: int = 1
var air_spin_deg: float = 0.0
var air_flip_deg: float = 0.0
var grab_time: float = 0.0
var active_trick_text: String = ""
var last_surface_y: float = 0.0
var is_grinding: bool = false
var _active_rail: Dictionary = {}
var _grind_dist: float = 0.0
var _grind_time: float = 0.0
var _rail_cooldown: float = 0.0
var _triggered_boost_gates: Dictionary = {}

# Ghost recording
var ghost_samples: Array = []
var _ghost_record_accum: float = 0.0

# Visual nodes
var _visual_root: Node3D = null
var _rider_rig: RiderRig = null
var _spray_particles: GPUParticles3D = null
var _burst_particles: GPUParticles3D = null
var _spark_particles: GPUParticles3D = null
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
	p_ai_seed: float = 0.0,
	p_ref_splits: Array = [],
	p_speed_scale: float = 1.0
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
	reference_splits = p_ref_splits
	speed_scale = clampf(p_speed_scale, 0.55, 1.50)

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
	landing_squash = 0.0
	prev_jump_held = false
	boost_timer = 0.0
	wobble_timer = 0.0
	hit_cooldown = 0.0
	next_checkpoint_idx = 0
	checkpoint_splits.clear()
	total_score = 0
	combo_multiplier = 1
	air_spin_deg = 0.0
	air_flip_deg = 0.0
	grab_time = 0.0
	active_trick_text = ""
	is_grinding = false
	_active_rail = {}
	_grind_dist = 0.0
	_grind_time = 0.0
	_rail_cooldown = 0.0
	_triggered_boost_gates.clear()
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
		_update_visual_transform(0.016, false)


func get_speed_kmh() -> float:
	return velocity.length() * 3.6


func get_carve_intensity() -> float:
	return absf(_last_steer) + (0.85 if _last_throttle < -0.25 else 0.0)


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
	_rail_cooldown = maxf(0.0, _rail_cooldown - delta)
	landing_squash = move_toward(landing_squash, 0.0, delta * 3.6)

	var inp: Dictionary
	if has_finished:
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
	_last_steer = steer
	_last_throttle = throttle

	var surf: Dictionary = track_data.project_world_pos(global_position, current_s)
	current_s = float(surf["s"])
	current_lateral = float(surf["lateral"])
	progress = float(surf["progress"])
	surface_type = str(surf["surface_type"])
	surface_normal = surf["normal"]
	var ground_y: float = float(surf["y"])
	var half_w: float = float(surf["half_width"])
	var on_kicker_lip: bool = bool(surf["kicker_lip"])

	if is_grinding:
		_step_grinding(delta, steer, jump_held)
	elif is_grounded:
		_step_grounded(delta, steer, throttle, jump_held, surf, ground_y, half_w, on_kicker_lip)
	else:
		_step_airborne(delta, steer, throttle, grab_held, ground_y)

	if not is_grinding:
		_try_engage_rail()

	_check_obstacle_collisions()
	_check_checkpoints()
	_check_boost_gates()

	# Natural off-piste boundary: deep snow slows you down, straying too far over valley returns you gently to piste edge
	var max_lat: float = half_w * 2.05
	if absf(current_lateral) > max_lat:
		var return_lat: float = signf(current_lateral) * (half_w * 0.86)
		var safe_surf: Dictionary = track_data.sample_surface(current_s, return_lat)
		global_position = safe_surf["pos"]
		surface_normal = safe_surf["normal"]
		is_grounded = true
		var s_fwd: Vector3 = safe_surf["forward"]
		heading_yaw = atan2(-s_fwd.x, -s_fwd.z)
		velocity = s_fwd * minf(velocity.length() * 0.65, 18.0)
		wobble_timer = 0.4
		if not is_ai:
			trick_landed.emit("Zurück auf die Piste!", 0, false)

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
	_ground_y: float,
	_half_w: float,
	on_kicker_lip: bool
) -> void:
	var grip: float = 1.0
	var base_drag: float = 0.0042
	if surface_type == "ICE":
		grip = 0.36
		base_drag = 0.0022
	elif surface_type == "OFF_PISTE":
		grip = 0.72
		base_drag = 0.0145

	var speed: float = velocity.length()
	var turn_speed: float = lerpf(1.75, 2.35, clampf(speed / 28.0, 0.0, 1.0)) * lerpf(0.55, 1.0, grip)
	if wobble_timer > 0.0:
		turn_speed *= 0.45
	heading_yaw -= steer * turn_speed * delta

	var track_fwd: Vector3 = surf["forward"]
	var track_yaw: float = atan2(-track_fwd.x, -track_fwd.z)
	var yaw_diff: float = wrapf(heading_yaw - track_yaw, -PI, PI)
	yaw_diff = clampf(yaw_diff, -1.22, 1.22)
	heading_yaw = track_yaw + yaw_diff

	var board_fwd_flat := Vector3(-sin(heading_yaw), 0.0, -cos(heading_yaw)).normalized()
	var board_fwd: Vector3 = (board_fwd_flat - surface_normal * board_fwd_flat.dot(surface_normal)).normalized()
	var board_right: Vector3 = board_fwd.cross(surface_normal).normalized()

	var grav_vec := Vector3(0.0, -GRAVITY * speed_scale, 0.0)
	var slope_accel: Vector3 = grav_vec - surface_normal * grav_vec.dot(surface_normal)

	var tuck_push: float = 0.0
	if throttle > 0.0:
		tuck_push = throttle * 6.8 * speed_scale
		base_drag *= 0.72
	elif throttle < 0.0:
		var brake_force: float = absf(throttle) * lerpf(8.0, 18.5, grip)
		velocity = velocity.move_toward(Vector3.ZERO, brake_force * delta)

	if boost_timer > 0.0:
		tuck_push += 12.0 * speed_scale

	if speed < 10.0 * speed_scale and not has_finished:
		tuck_push += 11.0 * speed_scale

	velocity += (slope_accel + board_fwd * tuck_push) * delta

	var fwd_speed: float = velocity.dot(board_fwd)
	var lat_speed: float = velocity.dot(board_right)
	var edge_bite: float = lerpf(1.6, 8.8, grip)
	lat_speed = move_toward(lat_speed, 0.0, (absf(lat_speed) * edge_bite + 3.5 * grip) * delta)

	var carve_drag: float = absf(steer) * 0.0022 * grip
	var total_drag: float = (base_drag + carve_drag) * fwd_speed * absf(fwd_speed)
	fwd_speed = maxf(0.0, fwd_speed - total_drag * delta)
	var max_speed: float = (47.0 if boost_timer > 0.0 else (43.0 if surface_type == "ICE" else 39.5)) * speed_scale
	fwd_speed = minf(fwd_speed, max_speed)

	velocity = board_fwd * fwd_speed + board_right * lat_speed

	if jump_held:
		crouch_charge = minf(1.0, crouch_charge + delta * 2.8)
	var jump_released: bool = (not jump_held) and prev_jump_held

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
		launch_vy = clampf(speed * 0.34, 7.5, 13.5)
		crouch_charge = 0.0

	if launch_vy > 0.0:
		is_grounded = false
		air_time = 0.0
		air_spin_deg = 0.0
		air_flip_deg = 0.0
		grab_time = 0.0
		active_trick_text = ""
		velocity.y = maxf(velocity.y, 0.0) + launch_vy
		global_position.y = next_y + 0.18
		if not is_ai:
			SoundManager.play_jump()
	else:
		var natural_drop: float = (global_position.y - next_y)
		if natural_drop > 0.65 and speed > 22.0:
			is_grounded = false
			air_time = 0.0
			air_spin_deg = 0.0
			air_flip_deg = 0.0
			grab_time = 0.0
		else:
			global_position.y = next_y

	var target_roll: float = -steer * clampf(speed / 18.0, 0.25, 1.0) * 0.54
	if throttle < -0.3:
		target_roll += signf(steer if absf(steer) > 0.1 else 1.0) * 0.22
	carve_roll = lerpf(carve_roll, target_roll, minf(1.0, delta * 9.5))


func _step_airborne(delta: float, steer: float, throttle: float, grab_held: bool, _ground_y: float) -> void:
	air_time += delta
	crouch_charge = lerpf(crouch_charge, 1.0 if grab_held else 0.0, delta * 10.0)

	if absf(steer) > 0.08:
		var spin_rate: float = 340.0 if grab_held else 390.0
		air_spin_deg += steer * spin_rate * delta

	# Frontflip (Forward/W) & Backflip (Back/S) while airborne
	if absf(throttle) > 0.28 and air_time > 0.08:
		var flip_rate: float = 335.0 if grab_held else 365.0
		air_flip_deg += throttle * flip_rate * delta

	if grab_held and air_time > 0.12:
		grab_time += delta

	if score_enabled and air_time > 0.18:
		active_trick_text = _build_trick_label()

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


func _try_engage_rail() -> void:
	if _rail_cooldown > 0.0 or has_finished:
		return

	for r: Dictionary in track_data.rails:
		var s0: float = float(r["s_start"])
		var s1: float = float(r["s_end"])
		# Quick broad-phase cull along track s
		if current_s < s0 - 7.5 or current_s > s1 + 2.0:
			continue

		var p0: Vector3 = r["p0"]
		var dir: Vector3 = r["dir"]
		var span: float = float(r["span"])
		var r_hw: float = float(r["half_width"])
		var r_right: Vector3 = dir.cross(Vector3.UP).normalized()

		var rel: Vector3 = global_position - p0
		var along: float = rel.dot(dir)
		var lat_offset: float = rel.dot(r_right)
		var abs_lat: float = absf(lat_offset)

		# 1. Approaching via the front entry ramp (-4.4m .. +2.5m): smoothly lock onto top deck even while grounded!
		if along >= -4.4 and along <= 2.8 and abs_lat <= r_hw + 0.90:
			var clamped_along: float = clampf(along, 0.0, maxf(span - 1.5, 0.1))
			var lock_pt: Vector3 = p0 + dir * clamped_along
			if global_position.y >= lock_pt.y - 1.55 and global_position.y <= lock_pt.y + 1.85:
				_engage_rail(r, clamped_along, lock_pt)
				return

		# 2. Jumping/dropping onto the rail/box anywhere along its deck
		if along >= 0.0 and along <= span - 1.0:
			var deck_pt: Vector3 = p0 + dir * along
			var dy: float = global_position.y - deck_pt.y
			if abs_lat <= r_hw + 0.85 and dy >= -0.55 and dy <= 1.75 and velocity.y <= 7.5:
				_engage_rail(r, along, deck_pt)
				return

			# 3. Solid side collision when grounded below the deck so rider NEVER passes through a rail or box!
			if abs_lat < r_hw + 0.58 and dy < -0.50 and hit_cooldown <= 0.0:
				var push_sign: float = 1.0 if lat_offset >= 0.0 else -1.0
				var push_vec: Vector3 = r_right * push_sign
				var overlap: float = (r_hw + 0.65) - abs_lat
				global_position += push_vec * overlap
				velocity = velocity * 0.72 + push_vec * 6.5
				wobble_timer = 0.4
				hit_cooldown = 0.35
				_trigger_snow_burst()
				impact_occurred.emit(0.65)
				if not is_ai:
					SoundManager.play_trick(false)
				return


func _engage_rail(r: Dictionary, start_dist: float, lock_pt: Vector3) -> void:
	is_grinding = true
	is_grounded = true
	_active_rail = r
	_grind_dist = start_dist
	_grind_time = 0.0
	air_spin_deg = 0.0
	air_flip_deg = 0.0
	grab_time = 0.0
	global_position = lock_pt + Vector3(0.0, 0.08, 0.0)
	if not is_ai:
		SoundManager.play_land(0.35)


func _step_grinding(delta: float, steer: float, jump_held: bool) -> void:
	_grind_time += delta
	var p0: Vector3 = _active_rail["p0"]
	var dir: Vector3 = _active_rail["dir"]
	var span: float = float(_active_rail["span"])
	var is_box: bool = str(_active_rail["kind"]) == "box"

	var speed: float = maxf(velocity.length(), 20.0 * speed_scale)
	speed = minf(speed + 3.6 * speed_scale * delta, 44.0 * speed_scale)

	_grind_dist += speed * delta
	var clamped_d: float = minf(_grind_dist, span)
	var rail_pos: Vector3 = p0 + dir * clamped_d

	heading_yaw = atan2(-dir.x, -dir.z)
	var r_right: Vector3 = dir.cross(Vector3.UP).normalized()
	surface_normal = r_right.cross(dir).normalized()
	if surface_normal.y < 0.0:
		surface_normal = -surface_normal

	velocity = dir * speed
	global_position = rail_pos + Vector3(0.0, 0.08, 0.0)

	var proj: Dictionary = track_data.project_world_pos(global_position, current_s)
	current_s = float(proj["s"])
	current_lateral = float(proj["lateral"])
	progress = float(proj["progress"])
	surface_type = "RAIL"
	carve_roll = lerpf(carve_roll, -steer * 0.28, delta * 10.0)

	var label: String = "50-50 BOX GRIND" if is_box else "BOARDSLIDE"
	var live_pts: int = int(_grind_time * 340.0) * combo_multiplier
	if score_enabled:
		active_trick_text = "%s!  +%d" % [label, live_pts]

	var jump_pressed: bool = jump_held and not prev_jump_held
	if jump_pressed or _grind_dist >= span:
		is_grinding = false
		_rail_cooldown = 0.45
		is_grounded = false
		air_time = 0.0
		air_spin_deg = 0.0
		air_flip_deg = 0.0
		grab_time = 0.0
		active_trick_text = ""
		velocity.y = maxf(velocity.y, 0.0) + (11.2 if jump_pressed else 4.8)
		boost_timer = maxf(boost_timer, 0.85)
		if score_enabled and _grind_time > 0.12:
			total_score += live_pts
			combo_multiplier = mini(combo_multiplier + 1, 5)
			trick_landed.emit(label + "!", live_pts, true)
		if not is_ai:
			SoundManager.play_jump()
			if _grind_time > 0.18:
				SoundManager.play_trick(true)
		_active_rail = {}


func _handle_landing(surf: Dictionary) -> void:
	var n: Vector3 = surf["normal"]
	velocity = velocity - n * minf(0.0, velocity.dot(n))

	# Dynamic knee suspension & landing snow burst proportional to air time
	var impact_strength: float = clampf(air_time * 0.9, 0.15, 1.0)
	landing_squash = impact_strength
	if air_time > 0.25:
		_trigger_snow_burst()
		impact_occurred.emit(impact_strength * 0.55)
		if not is_ai:
			SoundManager.play_land(impact_strength)

	var spin_abs: float = absf(air_spin_deg)
	var flip_abs: float = absf(air_flip_deg)
	var did_trick: bool = (spin_abs >= 140.0 or flip_abs >= 260.0 or grab_time >= 0.22) and air_time >= 0.30

	var mod_angle: float = fposmod(spin_abs, 180.0)
	var align_error: float = minf(mod_angle, 180.0 - mod_angle)
	var spin_clean: bool = align_error < 48.0 or spin_abs < 65.0

	var flip_mod: float = fposmod(flip_abs, 360.0)
	var flip_err: float = minf(flip_mod, 360.0 - flip_mod)
	var flip_clean: bool = flip_err < 58.0 or flip_abs < 60.0
	var clean: bool = spin_clean and flip_clean

	if did_trick:
		var label: String = _build_trick_label()
		if clean:
			boost_timer = 1.25
			velocity *= 1.10
			if score_enabled:
				var spin_steps: int = int(round(spin_abs / 180.0))
				var flip_steps: int = int(round(flip_abs / 360.0))
				var pts: int = (spin_steps * 250 + flip_steps * 480 + int(grab_time * 420.0) + int(air_time * 160.0)) * combo_multiplier
				total_score += pts
				combo_multiplier = mini(combo_multiplier + 1, 5)
				trick_landed.emit(label + "!", pts, true)
			if not is_ai:
				SoundManager.play_trick(true)
		else:
			wobble_timer = 0.55
			velocity *= 0.78
			combo_multiplier = 1
			impact_occurred.emit(0.85)
			if not is_ai:
				SoundManager.play_trick(false)
			if score_enabled:
				trick_landed.emit("Unsauber gelandet!", 0, false)
	elif air_time > 0.38:
		if score_enabled:
			var air_pts: int = int(air_time * 140.0)
			total_score += air_pts
			trick_landed.emit("Big Air", air_pts, true)

	air_spin_deg = 0.0
	air_flip_deg = 0.0
	grab_time = 0.0
	active_trick_text = ""


func _build_trick_label() -> String:
	var parts: Array[String] = []
	var flips: int = int(round(absf(air_flip_deg) / 360.0))
	if flips >= 1:
		var flip_name: String = "Frontflip" if air_flip_deg > 0.0 else "Backflip"
		parts.append("%s" % flip_name if flips == 1 else "%dx %s" % [flips, flip_name])
	var spins: int = int(round(absf(air_spin_deg) / 180.0)) * 180
	if spins >= 180:
		parts.append("%d° Spin" % spins)
	if grab_time >= 0.18:
		parts.append("Indy Grab")
	if parts.is_empty():
		return "Air Time"
	return " + ".join(parts)


func _check_boost_gates() -> void:
	for bg: Dictionary in track_data.boost_gates:
		var gid: int = int(bg["id"])
		if _triggered_boost_gates.has(gid):
			continue
		if absf(current_s - float(bg["s"])) < 4.0 and absf(current_lateral - float(bg["lateral"])) < float(bg["half_width"]) + 0.9:
			_triggered_boost_gates[gid] = true
			boost_timer = maxf(boost_timer, 1.65)
			velocity *= 1.14
			if score_enabled:
				var pts: int = 300 * combo_multiplier
				total_score += pts
				trick_landed.emit("ABKÜRZUNG! TURBO BOOST!", pts, true)
			elif not is_ai:
				trick_landed.emit("ABKÜRZUNG! TURBO BOOST!", 0, true)
			if not is_ai:
				SoundManager.play_boost()
			break


func _check_checkpoints() -> void:
	if next_checkpoint_idx >= track_data.checkpoints.size():
		return
	var cp: Dictionary = track_data.checkpoints[next_checkpoint_idx]
	if current_s >= float(cp["s"]):
		var split_t: float = snappedf(run_timer, 0.01)
		checkpoint_splits.append(split_t)
		var has_delta: bool = next_checkpoint_idx < reference_splits.size()
		var delta_t: float = 0.0
		if has_delta:
			delta_t = split_t - float(reference_splits[next_checkpoint_idx])
		checkpoint_reached.emit(next_checkpoint_idx + 1, split_t, delta_t, has_delta)
		if not is_ai:
			SoundManager.play_checkpoint(has_delta and delta_t <= 0.0)
		next_checkpoint_idx += 1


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
			_trigger_snow_burst()
			impact_occurred.emit(1.0)
			if score_enabled and not is_ai:
				trick_landed.emit("Hindernis gestreift!", 0, false)
			break


func _trigger_snow_burst() -> void:
	if _burst_particles != null:
		_burst_particles.restart()
		_burst_particles.emitting = true


func _update_visual_transform(delta: float, grab_held: bool) -> void:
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
	var spin_rad: float = deg_to_rad(-air_spin_deg) if not is_grounded else (deg_to_rad(58.0) if is_grinding else 0.0)
	var flip_rad: float = deg_to_rad(-air_flip_deg) if not is_grounded else 0.0
	var wobble_roll: float = sin(Time.get_ticks_msec() * 0.04) * 0.30 * wobble_timer if wobble_timer > 0.0 else 0.0
	var grab_pitch: float = 0.22 if (not is_grounded and grab_held) else 0.0

	_visual_root.basis = aligned_basis * Basis.from_euler(Vector3(flip_rad + grab_pitch, spin_rad, carve_roll + wobble_roll))

	if _rider_rig != null:
		var tuck: float = maxf(0.0, _last_throttle) if is_grounded else 0.0
		_rider_rig.update_pose(
			delta,
			_last_steer,
			crouch_charge,
			landing_squash,
			tuck,
			grab_held,
			is_grounded,
			velocity.length()
		)


func _update_particles(steer: float, throttle: float) -> void:
	if _spray_particles != null:
		var speed: float = velocity.length()
		var carve_intensity: float = absf(steer) + (0.85 if throttle < -0.25 else 0.0)
		_spray_particles.emitting = is_grounded and not is_grinding and speed > 8.5 and carve_intensity > 0.22
	if _spark_particles != null:
		_spark_particles.emitting = is_grinding


func _update_carve_trail(delta: float) -> void:
	if _trail_mesh == null:
		return
	_trail_sample_accum += delta
	if _trail_sample_accum >= 0.045:
		_trail_sample_accum = 0.0
		if is_grounded and not is_grinding and velocity.length() > 3.0:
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

	_rider_rig = RiderRig.new()
	_rider_rig.name = "RiderRig"
	_visual_root.add_child(_rider_rig)
	_rider_rig.build(jacket_color)


func _build_snow_spray() -> void:
	var flake := SphereMesh.new()
	flake.radius = 0.5
	flake.height = 1.0
	flake.radial_segments = 6
	flake.rings = 4
	var flake_mat := StandardMaterial3D.new()
	flake_mat.albedo_color = Color(0.94, 0.97, 1.0)
	flake_mat.roughness = 0.9
	flake.material = flake_mat

	# Continuous carving snow spray
	_spray_particles = GPUParticles3D.new()
	_spray_particles.name = "SnowSpray"
	_spray_particles.amount = 54
	_spray_particles.lifetime = 0.52
	_spray_particles.emitting = false
	_spray_particles.position = Vector3(0.0, 0.16, 0.55)

	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, 0.85, 1.0)
	pmat.spread = 38.0
	pmat.initial_velocity_min = 3.0
	pmat.initial_velocity_max = 7.5
	pmat.gravity = Vector3(0.0, -11.0, 0.0)
	pmat.scale_min = 0.09
	pmat.scale_max = 0.24
	pmat.color = Color(0.94, 0.97, 1.0, 0.85)
	_spray_particles.process_material = pmat
	_spray_particles.draw_pass_1 = flake
	_visual_root.add_child(_spray_particles)

	# One-shot snow puff burst on jump landings & obstacle hits
	_burst_particles = GPUParticles3D.new()
	_burst_particles.name = "LandingBurst"
	_burst_particles.amount = 36
	_burst_particles.lifetime = 0.58
	_burst_particles.one_shot = true
	_burst_particles.explosiveness = 0.9
	_burst_particles.emitting = false
	_burst_particles.position = Vector3(0.0, 0.18, 0.0)

	var bmat := ParticleProcessMaterial.new()
	bmat.direction = Vector3(0.0, 1.0, 0.2)
	bmat.spread = 72.0
	bmat.initial_velocity_min = 3.5
	bmat.initial_velocity_max = 8.5
	bmat.gravity = Vector3(0.0, -13.0, 0.0)
	bmat.scale_min = 0.12
	bmat.scale_max = 0.32
	_burst_particles.process_material = bmat
	_burst_particles.draw_pass_1 = flake
	_visual_root.add_child(_burst_particles)

	# Glowing metallic sparks when grinding rails/boxes
	_spark_particles = GPUParticles3D.new()
	_spark_particles.name = "GrindSparks"
	_spark_particles.amount = 36
	_spark_particles.lifetime = 0.32
	_spark_particles.emitting = false
	_spark_particles.position = Vector3(0.0, 0.06, 0.25)

	var smat := ParticleProcessMaterial.new()
	smat.direction = Vector3(0.0, 0.45, 1.0)
	smat.spread = 42.0
	smat.initial_velocity_min = 4.0
	smat.initial_velocity_max = 9.0
	smat.gravity = Vector3(0.0, -14.0, 0.0)
	smat.scale_min = 0.04
	smat.scale_max = 0.09
	_spark_particles.process_material = smat

	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.35, 0.35, 0.9)
	var spark_mat := StandardMaterial3D.new()
	spark_mat.albedo_color = Color(1.0, 0.85, 0.25)
	spark_mat.emission_enabled = true
	spark_mat.emission = Color(1.0, 0.72, 0.14)
	spark_mat.emission_energy_multiplier = 3.2
	spark_mesh.material = spark_mat
	_spark_particles.draw_pass_1 = spark_mesh
	_visual_root.add_child(_spark_particles)


func _build_carve_trail() -> void:
	_trail_mesh = ImmediateMesh.new()
	_trail_mesh_inst = MeshInstance3D.new()
	_trail_mesh_inst.name = "CarveTrail"
	_trail_mesh_inst.top_level = true
	_trail_mesh_inst.mesh = _trail_mesh
	_trail_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var trail_mat := StandardMaterial3D.new()
	trail_mat.albedo_color = Color(0.60, 0.72, 0.88, 0.52)
	trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	trail_mat.roughness = 0.95
	trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail_mesh_inst.material_override = trail_mat

	add_child(_trail_mesh_inst)
