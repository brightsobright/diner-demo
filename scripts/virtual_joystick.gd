class_name VirtualJoystick
extends Control
## Responsive multi-touch left-thumb virtual joystick with warm Occult Cozy Diner styling.

const OUTER_RADIUS: float = 76.0
const KNOB_RADIUS: float = 34.0
const DEADZONE: float = 0.12

var output: Vector2 = Vector2.ZERO

var _touch_index: int = -1
var _mouse_active: bool = false
var _base_center: Vector2 = Vector2.ZERO
var _knob_offset: Vector2 = Vector2.ZERO
var _is_pressed: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_reset_base_center()
	resized.connect(_reset_base_center)


func _reset_base_center() -> void:
	_base_center = Vector2(maxf(OUTER_RADIUS + 20.0, size.x * 0.44), maxf(OUTER_RADIUS + 20.0, size.y * 0.56))
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return

	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		var local_pos: Vector2 = get_global_transform().affine_inverse() * ev.position
		if ev.pressed:
			if _touch_index == -1 and Rect2(Vector2.ZERO, size).has_point(local_pos):
				_touch_index = ev.index
				_is_pressed = true
				_base_center = Vector2(
					clampf(local_pos.x, OUTER_RADIUS + 8.0, size.x - OUTER_RADIUS - 8.0),
					clampf(local_pos.y, OUTER_RADIUS + 8.0, size.y - OUTER_RADIUS - 8.0)
				)
				_update_knob(local_pos)
		elif ev.index == _touch_index:
			_release()

	elif event is InputEventScreenDrag:
		var ev := event as InputEventScreenDrag
		if ev.index == _touch_index:
			var local_pos: Vector2 = get_global_transform().affine_inverse() * ev.position
			_update_knob(local_pos)


func _gui_input(event: InputEvent) -> void:
	# Desktop mouse fallback (when no multi-touch finger is driving the joystick)
	if _touch_index != -1:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_mouse_active = true
				_is_pressed = true
				_update_knob(mb.position)
				accept_event()
			else:
				_release()
				accept_event()
	elif event is InputEventMouseMotion and _mouse_active:
		_update_knob((event as InputEventMouseMotion).position)
		accept_event()


func _update_knob(local_pos: Vector2) -> void:
	var delta := local_pos - _base_center
	var dist := delta.length()
	if dist > OUTER_RADIUS:
		delta = delta.normalized() * OUTER_RADIUS
		dist = OUTER_RADIUS
	_knob_offset = delta

	var norm := delta / OUTER_RADIUS
	if norm.length() < DEADZONE:
		output = Vector2.ZERO
	else:
		var scaled := (norm.length() - DEADZONE) / (1.0 - DEADZONE)
		output = norm.normalized() * clampf(scaled, 0.0, 1.0)
	queue_redraw()


func _release() -> void:
	_touch_index = -1
	_mouse_active = false
	_is_pressed = false
	_knob_offset = Vector2.ZERO
	output = Vector2.ZERO
	_reset_base_center()


func _draw() -> void:
	var ring_alpha := 0.72 if _is_pressed else 0.48
	# Soft outer dark ink well
	draw_circle(_base_center, OUTER_RADIUS, Color(0.11, 0.08, 0.16, ring_alpha * 0.78))
	draw_arc(_base_center, OUTER_RADIUS, 0.0, TAU, 40, Color(0.96, 0.85, 0.68, ring_alpha), 4.0, true)
	draw_arc(_base_center, OUTER_RADIUS * 0.52, 0.0, TAU, 28, Color(0.96, 0.85, 0.68, ring_alpha * 0.25), 2.0, true)

	# Subtle cardinal pips
	for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_circle(_base_center + dir * (OUTER_RADIUS - 14.0), 4.0, Color(1.0, 0.86, 0.62, ring_alpha * 0.65))

	# Tactile chunky thumb knob
	var knob_pos := _base_center + _knob_offset
	draw_circle(knob_pos + Vector2(0.0, 5.0), KNOB_RADIUS, Color(0.16, 0.11, 0.11, 0.72))
	draw_circle(knob_pos, KNOB_RADIUS, Color("E07A3F") if _is_pressed else Color("F5E8D3"))
	draw_arc(knob_pos, KNOB_RADIUS, 0.0, TAU, 32, Color("2A1E1C"), 4.0, true)
	draw_circle(knob_pos - Vector2(7.0, 8.0), KNOB_RADIUS * 0.28, Color(1.0, 0.98, 0.94, 0.45))
