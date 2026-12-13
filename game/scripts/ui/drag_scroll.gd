extends Node
## Drag-to-scroll for a ScrollContainer (mouse + touch). Add as a child of the ScrollContainer:
##   UI.enable_drag_scroll(scroll)
## Why: child Buttons/Sliders use mouse_filter STOP, so the ScrollContainer never sees drags that start on them.
## We watch _input while the pointer is inside the scroll rect. After a small threshold along a scrollable axis the
## gesture becomes a scroll: events are eaten, the pressed button is cancelled (so it does not fire on release),
## and a slider that was pressed gets its old value back. Plain taps are untouched. Light momentum on release.
## Touch arrives as ScreenTouch/ScreenDrag (+ emulated mouse events with device -1, which we ignore as sources).

const BASE_THRESHOLD := 12.0
const FRICTION := 3.5            # fling decay (1/s)
const MIN_FLING := 80.0          # px/s needed to start a fling
const MAX_FLING := 4500.0

var scroll: ScrollContainer

var _pressing := false
var _dragging := false
var _locked_out := false         # gesture started on a slider and went along the slider axis: leave it alone
var _source := -2                # -1 = mouse, >= 0 touch index
var _press_pos := Vector2.ZERO
var _origin_pos := Vector2.ZERO
var _origin_scroll := Vector2.ZERO
var _target: Control = null
var _target_value := 0.0
var _snap_target: Control = null   # slider + value seen on a (possibly emulated) mouse press, before the GUI used it
var _snap_value := 0.0
var _snap_msec := -10000
var _last_pos := Vector2.ZERO
var _last_msec := 0
var _vel := Vector2.ZERO
var _fling := Vector2.ZERO
var _applied := Vector2.ZERO     # last values we set (an outside change cancels the fling)
var _sv := Vector2.ZERO          # float scroll position while flinging
var _restore: Array = []         # buttons to re-enable next frame


func _ready() -> void:
	scroll = get_parent() as ScrollContainer
	# we replace the built-in touch drag (it would fight with ours)
	if scroll != null:
		scroll.scroll_deadzone = 1000000
	set_process(false)


func _threshold() -> float:
	var dpi := DisplayServer.screen_get_dpi()
	return BASE_THRESHOLD * clampf(float(dpi) / 160.0, 1.0, 2.0)


func _can_v() -> bool:
	return scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED


func _can_h() -> bool:
	return scroll.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED


func _inside(c: Control, pos: Vector2) -> bool:
	if not c.is_visible_in_tree():
		return false
	var local := c.get_global_transform_with_canvas().affine_inverse() * pos
	return Rect2(Vector2.ZERO, c.size).has_point(local)


func _find_target(node: Node, pos: Vector2) -> Control:
	var kids := node.get_children()
	for i in range(kids.size() - 1, -1, -1):
		var c := kids[i] as Control
		if c == null or not c.visible:
			continue
		if c.mouse_filter != Control.MOUSE_FILTER_IGNORE and _inside(c, pos):
			var deeper := _find_target(c, pos)
			return deeper if deeper != null else c
		var d := _find_target(c, pos)  # an IGNORE container may still hold hit-able children
		if d != null:
			return d
	return null


func _input(event: InputEvent) -> void:
	if scroll == null or not is_instance_valid(scroll):
		return
	if not scroll.is_visible_in_tree():
		if _pressing:
			_reset()
		return
	if event is InputEventScreenTouch:
		_on_button(event.position, event.pressed, event.index)
	elif event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed and not _pressing and _inside(scroll, event.position):
			# On Android the emulated mouse press can reach the slider BEFORE the touch event reaches us:
			# remember the slider's value now, while it is still untouched.
			var t := _find_target(scroll, event.position)
			if t is Range:
				_snap_target = t
				_snap_value = (t as Range).value
				_snap_msec = Time.get_ticks_msec()
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		_on_button(event.position, event.pressed, -1)
	elif event is InputEventScreenDrag:
		if _pressing and event.index == _source:
			_on_move(event.position)
		if _dragging and event.index == _source:
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if _pressing and _source == -1 and event.device != InputEvent.DEVICE_ID_EMULATION:
			_on_move(event.position)
		if _dragging:
			get_viewport().set_input_as_handled()   # also the emulated mouse motion of a touch drag


func _on_button(pos: Vector2, pressed: bool, src: int) -> void:
	if pressed:
		_fling = Vector2.ZERO
		if _pressing or not _inside(scroll, pos):
			return
		for bar in [scroll.get_v_scroll_bar(), scroll.get_h_scroll_bar()]:
			if bar.visible and _inside(bar, pos):
				return
		_pressing = true
		_dragging = false
		_locked_out = false
		_source = src
		_press_pos = pos
		_last_pos = pos
		_last_msec = Time.get_ticks_msec()
		_vel = Vector2.ZERO
		_target = _find_target(scroll, pos)
		_target_value = (_target as Range).value if _target is Range else 0.0
		if _target != null and _target == _snap_target and Time.get_ticks_msec() - _snap_msec < 300:
			_target_value = _snap_value
		_snap_target = null
	else:
		if not _pressing or src != _source:
			return
		var was_dragging := _dragging
		if was_dragging and _target is Range:
			(_target as Range).value = _target_value
		_pressing = false
		_dragging = false
		_target = null
		if was_dragging:
			# release still reaches the (cancelled) child, so it does not fire; momentum afterwards
			_vel.x = _vel.x if _can_h() else 0.0
			_vel.y = _vel.y if _can_v() else 0.0
			if Time.get_ticks_msec() - _last_msec < 120 and _vel.length() > MIN_FLING:
				_fling = _vel.limit_length(MAX_FLING)
				_sv = Vector2(scroll.scroll_horizontal, scroll.scroll_vertical)
				_applied = _sv
			set_process(true)


func _on_move(pos: Vector2) -> void:
	var now := Time.get_ticks_msec()
	if not _dragging:
		if _locked_out:
			return
		var d := pos - _press_pos
		var ax := absf(d.x)
		var ay := absf(d.y)
		var thr := _threshold()
		var start := (_can_v() and ay >= thr and ay > ax) or (_can_h() and ax >= thr and ax > ay)
		if not start:
			# slider dragged along its own axis (sideways): never turn that into a scroll
			if _target is HSlider and ax >= thr and ax > ay:
				_locked_out = true
			return
		_start_drag(pos)
	var dt := maxf(float(now - _last_msec), 1.0) / 1000.0
	var inst := (pos - _last_pos) / dt
	_vel = _vel.lerp(inst, 0.5)
	_last_pos = pos
	_last_msec = now
	var delta := pos - _origin_pos
	if _can_v():
		scroll.scroll_vertical = int(round(_origin_scroll.y - delta.y))
	if _can_h():
		scroll.scroll_horizontal = int(round(_origin_scroll.x - delta.x))
	get_viewport().set_input_as_handled()


func _start_drag(pos: Vector2) -> void:
	_dragging = true
	_origin_pos = pos
	_origin_scroll = Vector2(scroll.scroll_horizontal, scroll.scroll_vertical)
	if _target is Range:
		(_target as Range).value = _target_value     # undo the jump the press made on the slider track
	elif _target is BaseButton:
		var b := _target as BaseButton
		if not b.disabled:
			b.disabled = true      # clears the "pressed down" state, so no pressed/toggled signal on release
			_restore.append(b)
			set_process(true)
	var vp := get_viewport()
	if vp != null:
		vp.gui_release_focus()


func _process(delta: float) -> void:
	for b in _restore:
		if is_instance_valid(b):
			b.disabled = false
	_restore.clear()
	if _fling != Vector2.ZERO and not _pressing and scroll != null and is_instance_valid(scroll):
		if absf(float(scroll.scroll_vertical) - _applied.y) > 2.0 or absf(float(scroll.scroll_horizontal) - _applied.x) > 2.0:
			_fling = Vector2.ZERO   # something else moved the content
			return
		if _can_v():
			_sv.y -= _fling.y * delta
			scroll.scroll_vertical = int(round(_sv.y))
			if absf(float(scroll.scroll_vertical) - _sv.y) > 1.0:
				_fling.y = 0.0
		if _can_h():
			_sv.x -= _fling.x * delta
			scroll.scroll_horizontal = int(round(_sv.x))
			if absf(float(scroll.scroll_horizontal) - _sv.x) > 1.0:
				_fling.x = 0.0
		_applied = Vector2(scroll.scroll_horizontal, scroll.scroll_vertical)
		_fling *= exp(-FRICTION * delta)
		if _fling.length() < 20.0:
			_fling = Vector2.ZERO
	if _fling == Vector2.ZERO and _restore.is_empty() and not _dragging:
		set_process(false)


func _reset() -> void:
	_pressing = false
	_dragging = false
	_target = null
	_fling = Vector2.ZERO
