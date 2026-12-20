class_name TouchControlsOverlay
extends Control

var tilt_steering: bool = false

var _left_rect: Rect2 = Rect2()
var _right_rect: Rect2 = Rect2()
var _tuck_rect: Rect2 = Rect2()
var _brake_rect: Rect2 = Rect2()
var _jump_rect: Rect2 = Rect2()
var _grab_rect: Rect2 = Rect2()

# Maps finger index (-1 for desktop mouse test) -> action name
var _active_fingers: Dictionary = {}
var _btn_state: Dictionary = {
	"left": false,
	"right": false,
	"tuck": false,
	"brake": false,
	"jump": false,
	"grab": false,
}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_recompute_rects()


func _exit_tree() -> void:
	InputProvider.clear_touch_state()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_recompute_rects()
		queue_redraw()


func _recompute_rects() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 100.0 or h < 100.0:
		return

	var pad: float = clampf(minf(w, h) * 0.032, 16.0, 34.0)
	var btn_w: float = clampf(w * 0.105, 86.0, 148.0)
	var btn_h: float = clampf(h * 0.145, 72.0, 118.0)

	# Bottom-left carve pads (shifted cleanly above bottom margin so minimap can sit top-left or clear)
	var steer_y: float = h - pad - btn_h
	_left_rect = Rect2(pad, steer_y, btn_w, btn_h)
	_right_rect = Rect2(pad + btn_w + 14.0, steer_y, btn_w, btn_h)

	# Compact Tuck / Brake / Flip pads stacked above steering
	var sub_h: float = btn_h * 0.68
	var sub_y: float = steer_y - sub_h - 12.0
	_tuck_rect = Rect2(pad, sub_y, btn_w, sub_h)
	_brake_rect = Rect2(pad + btn_w + 14.0, sub_y, btn_w, sub_h)

	# Bottom-right Jump & Grab action pads
	var action_w: float = clampf(w * 0.12, 102.0, 165.0)
	var action_h: float = clampf(h * 0.165, 84.0, 132.0)
	_jump_rect = Rect2(w - pad - action_w, h - pad - action_h, action_w, action_h)
	_grab_rect = Rect2(w - pad - action_w, _jump_rect.position.y - sub_h - 14.0, action_w, sub_h)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			var act: String = _hit_test(st.position)
			if not act.is_empty():
				_active_fingers[st.index] = act
				accept_event()
		else:
			if _active_fingers.has(st.index):
				_active_fingers.erase(st.index)
				accept_event()
		_rebuild_button_states()
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		if _active_fingers.has(sd.index):
			var act: String = _hit_test(sd.position)
			if act.is_empty():
				_active_fingers.erase(sd.index)
			else:
				_active_fingers[sd.index] = act
			_rebuild_button_states()
			accept_event()
	elif event is InputEventMouseButton and not DisplayServer.is_touchscreen_available():
		# Allow desktop mouse testing when user explicitly enables Touch Preview
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var act: String = _hit_test(mb.position)
				if not act.is_empty():
					_active_fingers[-1] = act
					accept_event()
			else:
				if _active_fingers.has(-1):
					_active_fingers.erase(-1)
					accept_event()
			_rebuild_button_states()


func _hit_test(pos: Vector2) -> String:
	if not tilt_steering:
		if _left_rect.has_point(pos):
			return "left"
		if _right_rect.has_point(pos):
			return "right"
	if _tuck_rect.has_point(pos):
		return "tuck"
	if _brake_rect.has_point(pos):
		return "brake"
	if _jump_rect.has_point(pos):
		return "jump"
	if _grab_rect.has_point(pos):
		return "grab"
	return ""


func _rebuild_button_states() -> void:
	for k: String in _btn_state.keys():
		_btn_state[k] = false
	for act: String in _active_fingers.values():
		_btn_state[act] = true
	queue_redraw()


func _process(_delta: float) -> void:
	if not visible:
		InputProvider.clear_touch_state()
		return

	var steer: float = 0.0
	if tilt_steering:
		var acc: Vector3 = Input.get_accelerometer()
		if acc.length_squared() > 0.1:
			# In Android Landscape orientation, acc.y tracks left/right phone tilt
			var raw_tilt: float = clampf(acc.y / 3.6, -1.0, 1.0)
			if absf(raw_tilt) > 0.12:
				steer = signf(raw_tilt) * clampf((absf(raw_tilt) - 0.12) / 0.88, 0.0, 1.0)
	else:
		if bool(_btn_state["left"]):
			steer -= 1.0
		if bool(_btn_state["right"]):
			steer += 1.0

	var throttle: float = 0.0
	if bool(_btn_state["tuck"]):
		throttle += 1.0
	if bool(_btn_state["brake"]):
		throttle -= 1.0

	InputProvider.set_touch_state(
		steer,
		throttle,
		bool(_btn_state["jump"]),
		bool(_btn_state["grab"])
	)


func _draw() -> void:
	if not visible:
		return
	var font: Font = ThemeDB.fallback_font
	if not tilt_steering:
		_draw_pad(_left_rect, "◀", bool(_btn_state["left"]), Color(0.20, 0.78, 0.98), font, 28)
		_draw_pad(_right_rect, "▶", bool(_btn_state["right"]), Color(0.20, 0.78, 0.98), font, 28)
	_draw_pad(_tuck_rect, "▲ GAS / FLIP", bool(_btn_state["tuck"]), Color(0.32, 0.92, 0.56), font, 14)
	_draw_pad(_brake_rect, "▼ BREMS / BACK", bool(_btn_state["brake"]), Color(1.0, 0.55, 0.28), font, 14)
	_draw_pad(_jump_rect, "SPRUNG", bool(_btn_state["jump"]), Color(0.22, 0.84, 1.0), font, 20)
	_draw_pad(_grab_rect, "GRAB", bool(_btn_state["grab"]), Color(1.0, 0.82, 0.24), font, 17)


func _draw_pad(rect: Rect2, label: String, pressed: bool, accent: Color, font: Font, font_size: int) -> void:
	var bg_col: Color = Color(accent.r, accent.g, accent.b, 0.45) if pressed else Color(0.06, 0.11, 0.20, 0.42)
	var border_col: Color = Color(accent.r, accent.g, accent.b, 0.95) if pressed else Color(accent.r, accent.g, accent.b, 0.65)
	draw_rect(rect, bg_col, true)
	draw_rect(rect, border_col, false, 2.5 if pressed else 1.8)

	var text_size: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	var text_pos := Vector2(
		rect.position.x + (rect.size.x - text_size.x) * 0.5,
		rect.position.y + (rect.size.y + text_size.y * 0.65) * 0.5
	)
	draw_string(font, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.96, 0.98, 1.0, 0.95))
