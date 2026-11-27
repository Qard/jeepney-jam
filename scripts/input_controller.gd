class_name InputController
extends Node

# Unified input for macOS (Keyboard + Gamepad) AND iOS (Landscape Tilt Steering,
# Swipe-and-Hold Rear Swing, Tap Honk, On-Screen Slider fallback & Touch Menus).

const SETTINGS_PATH := "user://ios-settings.json"
const SENSITIVITIES := [0.52, 0.36, 0.25] # rad full-lock (Low 30°, Med 21°, High 14°)
const SENSITIVITY_NAMES := ["LOW", "MEDIUM", "HIGH"]
const TILT_CURVE := 1.0
const DEADZONE := 0.035
const SLIDER_DEADZONE := 0.045
const SLIDER_CURVE := 1.75
const SLIDER_MAX_STEER := 0.78
const SWIPE_THRESHOLD := 28.0
const SWIPE_FULL_LEN := 250.0
const SWIPE_CURVE := 1.0

var is_mobile: bool = false
var has_motion: bool = false
var use_slider: bool = false
var driving_active: bool = false
var sensitivity_idx: int = 1
var saved_location: int = 0
var saved_time_preset: int = 1 # DAY
var saved_auto_steer: bool = true

var steer_axis: float = 0.0
var swing_axis: float = 0.0

var _tilt_zero: float = 0.0
var _tilt_zero_ready: bool = false
var _slider_pos: float = 0.0
var _slider_steer: float = 0.0
var _slider_touch: int = -1
var _swipe_touch: int = -1
var _swipe_start := Vector2.ZERO
var _swipe_cur := Vector2.ZERO
var _swipe_active: bool = false
var _swipe_moved: bool = false
var _swipe_target: float = 0.0
var _swipe_val: float = 0.0
var _mouse_dragging: bool = false
var _mouse_start := Vector2.ZERO
var _mouse_swiped: bool = false

signal action_pressed(action: StringName)
signal screen_tapped(pos: Vector2)
signal swiped(dir: Vector2i)

func _ready() -> void:
	is_mobile = OS.has_feature("ios") or OS.has_feature("android")
	_load_settings()
	var g := Input.get_gravity()
	has_motion = is_mobile and g.length_squared() > 0.1

func show_slider() -> bool:
	return is_mobile and (use_slider or not has_motion)

func slider_value() -> float:
	return _slider_pos

func slider_active() -> bool:
	return _slider_touch != -1

func slider_geometry() -> Dictionary:
	var vp := get_viewport().get_visible_rect().size
	var inset_l := 0.0; var inset_t := 0.0; var inset_r := 0.0; var inset_b := 0.0
	if (OS.has_feature("ios") or OS.has_feature("android")) and get_viewport() == get_tree().root:
		var sa := Rect2(DisplayServer.get_display_safe_area())
		var ws := Vector2(DisplayServer.window_get_size())
		if ws.x > 1.0 and ws.y > 1.0 and sa.size.x > 1.0:
			var sx := vp.x / ws.x
			var sy := vp.y / ws.y
			inset_l = maxf(0.0, sa.position.x * sx)
			inset_t = maxf(0.0, sa.position.y * sy)
			inset_r = maxf(0.0, (ws.x - sa.end.x) * sx)
			inset_b = maxf(0.0, (ws.y - sa.end.y) * sy)
	var rect := Rect2(inset_l, inset_t, maxf(vp.x - inset_l - inset_r, 320.0), maxf(vp.y - inset_t - inset_b, 200.0))
	var s := minf(rect.size.x / 1280.0, rect.size.y / 800.0)
	var sw := clampf(rect.size.x * 0.36, 360.0 * s, 520.0 * s)
	var th := 22.0 * s
	var kr := 26.0 * s
	var x0 := rect.position.x + 28.0 * s
	var cy := rect.end.y - 54.0 * s
	var cx := x0 + sw * 0.5
	var half_travel := maxf(sw * 0.5 - kr, 1.0)
	var track_rect := Rect2(x0, cy - th * 0.5, sw, th)
	var hit_rect := Rect2(x0 - 24.0 * s, cy - 64.0 * s, sw + 48.0 * s, 128.0 * s)
	return {
		"track_rect": track_rect,
		"hit_rect": hit_rect,
		"center_x": cx,
		"center_y": cy,
		"half_travel": half_travel,
		"knob_r": kr,
		"s": s,
	}

func toggle_slider() -> void:
	if has_motion:
		use_slider = not use_slider
		_save_settings()

func cycle_sensitivity() -> void:
	sensitivity_idx = (sensitivity_idx + 1) % 3
	_save_settings()

func sensitivity_label() -> String:
	return SENSITIVITY_NAMES[sensitivity_idx]

func _snap_horizon(g: Vector3) -> float:
	# Snap to the nearest 90° cardinal axis so true horizon level is always 0.0
	# regardless of whether iOS reports raw portrait or rotated landscape gravity.
	return roundf(_raw_roll(g) / (PI * 0.5)) * (PI * 0.5)

func recalibrate_tilt() -> void:
	var g := Input.get_gravity()
	if Vector2(g.x, g.y).length() > 1.5:
		has_motion = true
		_tilt_zero = _snap_horizon(g)
		_tilt_zero_ready = true
	elif g.length_squared() > 0.1:
		has_motion = true
	_cancel_touches()

func _raw_roll(g: Vector3) -> float:
	# Roll angle from gravity vector in the screen plane.
	return atan2(g.x, -g.y)

func _cancel_touches() -> void:
	_slider_touch = -1
	_slider_pos = 0.0
	_slider_steer = 0.0
	_swipe_touch = -1
	_swipe_active = false
	_swipe_target = 0.0
	_swipe_val = 0.0

func _slider_steer_target() -> float:
	var a := absf(_slider_pos)
	if a <= SLIDER_DEADZONE:
		return 0.0
	var mag := clampf((a - SLIDER_DEADZONE) / (1.0 - SLIDER_DEADZONE), 0.0, 1.0)
	return signf(_slider_pos) * pow(mag, SLIDER_CURVE) * SLIDER_MAX_STEER

func refresh_steer() -> void:
	var kb_steer := Input.get_axis(&"steer_left", &"steer_right")
	var mobile_steer := 0.0
	if is_mobile:
		var g := Input.get_gravity()
		var planar := Vector2(g.x, g.y).length()
		if not has_motion and g.length_squared() > 0.1:
			has_motion = true
		if not _tilt_zero_ready and planar > 1.5:
			_tilt_zero = _snap_horizon(g)
			_tilt_zero_ready = true
		if show_slider():
			mobile_steer = _slider_steer
		elif has_motion and _tilt_zero_ready:
			var fade := clampf((planar - 1.5) / 1.5, 0.0, 1.0)
			var delta := wrapf(_raw_roll(g) - _tilt_zero, -PI, PI)
			var norm: float = delta / float(SENSITIVITIES[sensitivity_idx])
			if absf(norm) < DEADZONE:
				mobile_steer = 0.0
			else:
				var mag := clampf((absf(norm) - DEADZONE) / (1.0 - DEADZONE), 0.0, 1.0)
				mobile_steer = signf(norm) * pow(mag, TILT_CURVE) * fade
	steer_axis = clampf(kb_steer + mobile_steer, -1.0, 1.0)

func _process(dt: float) -> void:
	if _slider_touch == -1:
		_slider_pos += (0.0 - _slider_pos) * (1.0 - exp(-dt * 16.0))
		if absf(_slider_pos) < 0.004:
			_slider_pos = 0.0
	var s_target := _slider_steer_target()
	var s_rate := 18.0 if _slider_touch != -1 else 14.0
	_slider_steer += (s_target - _slider_steer) * (1.0 - exp(-dt * s_rate))
	if absf(_slider_steer) < 0.003 and s_target == 0.0:
		_slider_steer = 0.0
	refresh_steer()
	var kb_swing := Input.get_axis(&"swing_left", &"swing_right")
	var swipe_rate := 24.0 if _swipe_target == 0.0 else 16.0
	_swipe_val += (_swipe_target - _swipe_val) * (1.0 - exp(-dt * swipe_rate))
	if absf(_swipe_val) < 0.005 and _swipe_target == 0.0:
		_swipe_val = 0.0
	swing_axis = clampf(kb_swing + _swipe_val, -1.0, 1.0)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		action_pressed.emit(&"back")
	elif event.is_action_pressed(&"confirm"):
		action_pressed.emit(&"confirm")
	elif event.is_action_pressed(&"honk"):
		action_pressed.emit(&"honk")
	elif event.is_action_pressed(&"restart"):
		action_pressed.emit(&"restart")
	elif event.is_action_pressed(&"mute"):
		action_pressed.emit(&"mute")
	elif event.is_action_pressed(&"ui_up"):
		action_pressed.emit(&"up")
	elif event.is_action_pressed(&"ui_down"):
		action_pressed.emit(&"down")
	elif event.is_action_pressed(&"ui_left"):
		action_pressed.emit(&"left")
	elif event.is_action_pressed(&"ui_right"):
		action_pressed.emit(&"right")
	elif event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_handle_drag(event)
	elif event is InputEventMouseButton and not is_mobile:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_mouse_dragging = true
				_mouse_start = event.position
				_mouse_swiped = false
			else:
				var was_tap := _mouse_dragging and not _mouse_swiped
				_mouse_dragging = false
				if was_tap:
					screen_tapped.emit(event.position)
	elif event is InputEventMouseMotion and not is_mobile and _mouse_dragging and not _mouse_swiped:
		var delta: Vector2 = event.position - _mouse_start
		var vp := get_viewport().get_visible_rect().size
		var sc := minf(vp.x / 1280.0, vp.y / 800.0)
		var swipe_min := 54.0 * sc
		if delta.length() >= swipe_min:
			_mouse_swiped = true
			if absf(delta.x) >= absf(delta.y):
				swiped.emit(Vector2i(1 if delta.x > 0.0 else -1, 0))
			else:
				swiped.emit(Vector2i(0, 1 if delta.y > 0.0 else -1))

func _handle_touch(ev: InputEventScreenTouch) -> void:
	if ev.pressed:
		if driving_active and show_slider() and _slider_touch == -1 and (slider_geometry()["hit_rect"] as Rect2).has_point(ev.position):
			_slider_touch = ev.index
			_update_slider(ev.position.x)
			return
		if _swipe_touch == -1:
			_swipe_touch = ev.index
			_swipe_start = ev.position
			_swipe_cur = ev.position
			_swipe_active = false
			_swipe_moved = false
			_swipe_target = 0.0
	else:
		if ev.index == _slider_touch:
			_slider_touch = -1
			return
		if ev.index == _swipe_touch:
			var was_tap := not _swipe_moved
			var delta := _swipe_cur - _swipe_start
			var vp := get_viewport().get_visible_rect().size
			var sc := minf(vp.x / 1280.0, vp.y / 800.0)
			_swipe_touch = -1
			_swipe_active = false
			_swipe_target = 0.0
			_swipe_val = 0.0
			if delta.length() >= 48.0 * sc:
				if absf(delta.x) >= absf(delta.y):
					swiped.emit(Vector2i(1 if delta.x > 0.0 else -1, 0))
				else:
					swiped.emit(Vector2i(0, 1 if delta.y > 0.0 else -1))
			elif was_tap:
				screen_tapped.emit(ev.position)

func _handle_drag(ev: InputEventScreenDrag) -> void:
	if ev.index == _slider_touch:
		_update_slider(ev.position.x)
		return
	if ev.index == _swipe_touch:
		_swipe_cur = ev.position
		var vp := get_viewport().get_visible_rect().size
		var sc := minf(vp.x / 1280.0, vp.y / 800.0)
		var thresh := SWIPE_THRESHOLD * sc
		var full_len := SWIPE_FULL_LEN * sc
		var dx := _swipe_cur.x - _swipe_start.x
		var dy := _swipe_cur.y - _swipe_start.y
		if absf(dx) > thresh or absf(dy) > thresh:
			_swipe_moved = true
		if absf(dx) > thresh:
			_swipe_active = true
		if _swipe_active:
			var mag := clampf((absf(dx) - thresh) / maxf(full_len - thresh, 1.0), 0.0, 1.0)
			_swipe_target = signf(dx) * pow(mag, SWIPE_CURVE)

func _update_slider(px: float) -> void:
	var geo := slider_geometry()
	var cx: float = geo["center_x"]
	var half_travel: float = geo["half_travel"]
	_slider_pos = clampf((px - cx) / half_travel, -1.0, 1.0)

func save_prefs(loc: int, time_preset: int, auto_steer: bool) -> void:
	saved_location = loc
	saved_time_preset = time_preset
	saved_auto_steer = auto_steer
	_save_settings()

func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		use_slider = bool(parsed.get("slider", false))
		sensitivity_idx = clampi(int(parsed.get("sensitivity", 1)), 0, 2)
		saved_location = clampi(int(parsed.get("location", 0)), 0, 2)
		saved_time_preset = clampi(int(parsed.get("time_preset", 1)), 0, 4)
		saved_auto_steer = bool(parsed.get("auto_steer", true))

func _save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"slider": use_slider,
			"sensitivity": sensitivity_idx,
			"location": saved_location,
			"time_preset": saved_time_preset,
			"auto_steer": saved_auto_steer,
		}))
