class_name KidJoystick
extends Control

## Floating virtual joystick. Occupies a zone of the screen; the base appears
## where the finger first touches. `output` is a Vector2 in -1..1.
## The finger is forgotten (output back to zero) when the control hides (a panel opened), the app goes
## to the background, the OS cancels the touch, or cancel_touch() is called: the player never keeps
## walking on its own after a panel closes.

@export var radius: float = 90.0
@export var dead_zone: float = 0.15

var output: Vector2 = Vector2.ZERO

var _touch_index: int = -1
var _center: Vector2 = Vector2.ZERO
var _knob: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center = _rest_center()
	resized.connect(_on_resized)


func _rest_center() -> Vector2:
	return Vector2(radius + 50.0, size.y - radius - 50.0)


func _on_resized() -> void:
	if _touch_index == -1:
		_center = _rest_center()
		queue_redraw()


func is_active() -> bool:
	return _touch_index != -1


func touch_index() -> int:
	return _touch_index


## Drops the current finger and zeroes the output.
func cancel_touch() -> void:
	_release()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_VISIBILITY_CHANGED:
			if not is_visible_in_tree():
				_release()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_release()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and not st.canceled:
			if st.index == _touch_index:
				_release()   # stale record: the OS reuses an id only after the finger lifted
			if not is_visible_in_tree():
				return
			# the stick wins over notice cards in its zone (cards only auto-hide there)
			if _touch_index == -1 and get_global_rect().has_point(st.position):
				_touch_index = st.index
				_center = st.position - global_position
				_update_knob(st.position)
				get_viewport().set_input_as_handled()
		elif st.index == _touch_index:
			# always processed (also while hidden) and never consumed: other controls may track it too
			_release()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _touch_index:
			if not is_visible_in_tree():
				_release()
				return
			_update_knob(sd.position)
			get_viewport().set_input_as_handled()


func _update_knob(screen_pos: Vector2) -> void:
	var offset := (screen_pos - global_position) - _center
	if offset.length() > radius:
		offset = offset.normalized() * radius
	_knob = offset
	var raw := offset / radius
	var mag := raw.length()
	if mag < dead_zone:
		output = Vector2.ZERO
	else:
		output = raw.normalized() * clampf((mag - dead_zone) / (1.0 - dead_zone), 0.0, 1.0)
	queue_redraw()


func _release() -> void:
	_touch_index = -1
	_knob = Vector2.ZERO
	output = Vector2.ZERO
	_center = _rest_center()
	queue_redraw()


func _draw() -> void:
	var active := _touch_index != -1
	var base_alpha := 0.28 if active else 0.16
	draw_circle(_center, radius, Color(1, 1, 1, base_alpha))
	draw_arc(_center, radius, 0.0, TAU, 48, Color(1, 1, 1, 0.55), 3.0, true)
	var knob_alpha := 0.85 if active else 0.5
	draw_circle(_center + _knob, 38.0, Color(1.0, 0.85, 0.3, knob_alpha))
	draw_arc(_center + _knob, 38.0, 0.0, TAU, 32, Color(1, 1, 1, 0.8), 2.0, true)
