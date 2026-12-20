class_name InputProvider
extends RefCounted

const STICK_DEADZONE: float = 0.16

static var _touch_active: bool = false
static var _touch_steer: float = 0.0
static var _touch_throttle: float = 0.0
static var _touch_jump: bool = false
static var _touch_grab: bool = false


static func set_touch_state(steer: float, throttle: float, jump_held: bool, grab_held: bool) -> void:
	_touch_active = true
	_touch_steer = clampf(steer, -1.0, 1.0)
	_touch_throttle = clampf(throttle, -1.0, 1.0)
	_touch_jump = jump_held
	_touch_grab = grab_held


static func clear_touch_state() -> void:
	_touch_active = false
	_touch_steer = 0.0
	_touch_throttle = 0.0
	_touch_jump = false
	_touch_grab = false


static func sample_player_input(scheme: RunConfig.InputScheme) -> Dictionary:
	match scheme:
		RunConfig.InputScheme.AUTO_1P:
			var kb: Dictionary = _sample_wasd()
			var gp: Dictionary = _sample_gamepad(0)
			var steer: float = gp["steer"] if absf(float(gp["steer"])) > absf(float(kb["steer"])) else kb["steer"]
			var throttle: float = gp["throttle"] if absf(float(gp["throttle"])) > absf(float(kb["throttle"])) else kb["throttle"]
			var jump_h: bool = bool(kb["jump_held"]) or bool(gp["jump_held"])
			var grab_h: bool = bool(kb["grab_held"]) or bool(gp["grab_held"])
			if _touch_active:
				if absf(_touch_steer) > absf(steer):
					steer = _touch_steer
				if absf(_touch_throttle) > absf(throttle):
					throttle = _touch_throttle
				jump_h = jump_h or _touch_jump
				grab_h = grab_h or _touch_grab
			return {
				"steer": steer,
				"throttle": throttle,
				"jump_held": jump_h,
				"grab_held": grab_h,
			}
		RunConfig.InputScheme.GAMEPAD_0:
			return _sample_gamepad(0)
		RunConfig.InputScheme.GAMEPAD_1:
			return _sample_gamepad(1)
		RunConfig.InputScheme.WASD:
			return _sample_wasd()
		RunConfig.InputScheme.ARROWS:
			return _sample_arrows()
	return _empty_input()


static func sample_ai_input(
	rider_s: float,
	rider_lateral: float,
	rider_speed: float,
	is_grounded: bool,
	track_data: TrackData,
	preferred_lane: float,
	difficulty: RunConfig.AiDifficulty,
	ai_seed: float
) -> Dictionary:
	var look_s: float = rider_s + clampf(rider_speed * 0.85, 16.0, 38.0)
	var ahead_center: Dictionary = track_data.sample_centerline(look_s)
	var hw: float = float(ahead_center["half_width"])
	var target_lat: float = clampf(preferred_lane + sin(rider_s * 0.017 + ai_seed) * (hw * 0.35), -hw * 0.72, hw * 0.72)

	# Steer around upcoming obstacles
	for obs: Dictionary in track_data.obstacles:
		var ds: float = float(obs["s"]) - rider_s
		if ds > 2.0 and ds < 30.0:
			var obs_lat: float = float(obs["lateral"])
			var clearance: float = float(obs["radius"]) + 2.8
			if absf(target_lat - obs_lat) < clearance:
				var dodge_dir: float = 1.0 if target_lat >= obs_lat else -1.0
				if absf(obs_lat + dodge_dir * clearance) > hw * 0.85:
					dodge_dir = -dodge_dir
				target_lat = obs_lat + dodge_dir * clearance

	var lat_err: float = target_lat - rider_lateral
	var steer: float = clampf(lat_err * 0.16, -1.0, 1.0)

	var throttle: float = 0.55
	match difficulty:
		RunConfig.AiDifficulty.EASY:
			throttle = 0.12 if rider_speed < 27.0 else -0.18
		RunConfig.AiDifficulty.MEDIUM:
			throttle = 0.65 if rider_speed < 34.5 else 0.0
		RunConfig.AiDifficulty.HARD:
			throttle = 1.0

	var grab_held: bool = not is_grounded
	var jump_held: bool = false
	if is_grounded:
		for k: Dictionary in track_data.kickers:
			var ks: float = float(k["s_start"])
			var klen: float = float(k["length"])
			if rider_s > ks and rider_s < ks + klen * 0.82 and absf(rider_lateral - float(k["lat_center"])) < float(k["half_width"]):
				jump_held = true
				break

	return {
		"steer": steer,
		"throttle": throttle,
		"jump_held": jump_held,
		"grab_held": grab_held,
	}


static func _sample_wasd() -> Dictionary:
	var steer: float = 0.0
	if Input.is_physical_key_pressed(KEY_A):
		steer -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		steer += 1.0

	var throttle: float = 0.0
	if Input.is_physical_key_pressed(KEY_W):
		throttle += 1.0
	if Input.is_physical_key_pressed(KEY_S):
		throttle -= 1.0

	return {
		"steer": steer,
		"throttle": throttle,
		"jump_held": Input.is_physical_key_pressed(KEY_SPACE),
		"grab_held": Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_physical_key_pressed(KEY_E),
	}


static func _sample_arrows() -> Dictionary:
	var steer: float = 0.0
	if Input.is_physical_key_pressed(KEY_LEFT):
		steer -= 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT):
		steer += 1.0

	var throttle: float = 0.0
	if Input.is_physical_key_pressed(KEY_UP):
		throttle += 1.0
	if Input.is_physical_key_pressed(KEY_DOWN):
		throttle -= 1.0

	return {
		"steer": steer,
		"throttle": throttle,
		"jump_held": Input.is_physical_key_pressed(KEY_ENTER) or Input.is_physical_key_pressed(KEY_KP_ENTER),
		"grab_held": Input.is_physical_key_pressed(KEY_CTRL),
	}


static func _sample_gamepad(device_id: int) -> Dictionary:
	var pads: Array[int] = Input.get_connected_joypads()
	if not pads.has(device_id):
		return _empty_input()

	var raw_x: float = Input.get_joy_axis(device_id, JOY_AXIS_LEFT_X)
	var steer: float = _apply_deadzone(raw_x)
	if Input.is_joy_button_pressed(device_id, JOY_BUTTON_DPAD_LEFT):
		steer = -1.0
	elif Input.is_joy_button_pressed(device_id, JOY_BUTTON_DPAD_RIGHT):
		steer = 1.0

	var raw_y: float = -Input.get_joy_axis(device_id, JOY_AXIS_LEFT_Y)
	var rt: float = maxf(0.0, Input.get_joy_axis(device_id, JOY_AXIS_TRIGGER_RIGHT))
	var lt: float = maxf(0.0, Input.get_joy_axis(device_id, JOY_AXIS_TRIGGER_LEFT))
	var throttle: float = clampf(_apply_deadzone(raw_y) + rt - lt, -1.0, 1.0)
	if Input.is_joy_button_pressed(device_id, JOY_BUTTON_DPAD_UP):
		throttle = 1.0
	elif Input.is_joy_button_pressed(device_id, JOY_BUTTON_DPAD_DOWN):
		throttle = -1.0

	var jump_held: bool = Input.is_joy_button_pressed(device_id, JOY_BUTTON_A)
	var grab_held: bool = (
		Input.is_joy_button_pressed(device_id, JOY_BUTTON_RIGHT_SHOULDER)
		or Input.is_joy_button_pressed(device_id, JOY_BUTTON_B)
		or Input.is_joy_button_pressed(device_id, JOY_BUTTON_X)
	)

	return {
		"steer": steer,
		"throttle": throttle,
		"jump_held": jump_held,
		"grab_held": grab_held,
	}


static func _apply_deadzone(value: float) -> float:
	if absf(value) < STICK_DEADZONE:
		return 0.0
	var sign_v: float = signf(value)
	return sign_v * clampf((absf(value) - STICK_DEADZONE) / (1.0 - STICK_DEADZONE), 0.0, 1.0)


static func _empty_input() -> Dictionary:
	return {
		"steer": 0.0,
		"throttle": 0.0,
		"jump_held": false,
		"grab_held": false,
	}
