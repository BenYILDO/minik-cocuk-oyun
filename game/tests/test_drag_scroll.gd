extends SceneTree
## godot --headless --path . --script res://tests/test_drag_scroll.gd -- --profile=test
## Drag-to-scroll: mouse drag and touch drag starting on a button / slider scroll the panel and do not click;
## a plain tap still clicks.

const DragScroll := preload("res://scripts/ui/drag_scroll.gd")

var _fails := 0
var _vp: SubViewport
var _mouse_first := false   # emulated mouse event delivered before the touch event (as seen on Android)
var _scroll: ScrollContainer
var _btns: Array = []
var _clicks: Array = []
var _slider: HSlider
var _slider_changes := 0


func _check(ok: bool, what: String) -> void:
	if ok:
		print("PASS ", what)
	else:
		_fails += 1
		print("FAIL ", what)


func _frames(n: int = 3) -> void:
	for i in n:
		await process_frame


func _initialize() -> void:
	_run()


func _mouse(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	_vp.push_input(e)


func _mouse_move(pos: Vector2, rel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	e.relative = rel
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	_vp.push_input(e)


func _touch(pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = pos
	e.pressed = pressed
	if not _mouse_first:
		_vp.push_input(e)
	# like Android with emulate_mouse_from_touch: an emulated mouse event follows (device -1)
	var m := InputEventMouseButton.new()
	m.device = InputEvent.DEVICE_ID_EMULATION
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = pressed
	m.position = pos
	m.global_position = pos
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	_vp.push_input(m)
	if _mouse_first:
		_vp.push_input(e)


func _touch_move(pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = pos
	e.relative = rel
	_vp.push_input(e)
	var m := InputEventMouseMotion.new()
	m.device = InputEvent.DEVICE_ID_EMULATION
	m.position = pos
	m.global_position = pos
	m.relative = rel
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	_vp.push_input(m)


## press at `from`, move in steps to `to`, release. kind = "mouse" | "touch"
func _gesture(kind: String, from: Vector2, to: Vector2) -> void:
	var steps := 8
	if kind == "mouse":
		_mouse_move(from, Vector2.ZERO)
		await _frames(1)
		_mouse(from, true)
	else:
		_touch(from, true)
	await _frames(1)
	var prev := from
	for i in range(1, steps + 1):
		var p := from.lerp(to, float(i) / steps)
		if kind == "mouse":
			_mouse_move(p, p - prev)
		else:
			_touch_move(p, p - prev)
		prev = p
		await _frames(1)
	if kind == "mouse":
		_mouse(to, false)
	else:
		_touch(to, false)
	await _frames(3)


func _center(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func _run() -> void:
	# headless root window is only 64x64: use our own SubViewport and push events into it
	_vp = SubViewport.new()
	_vp.size = Vector2i(1152, 648)
	root.add_child(_vp)
	var holder: Node = _vp
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(100, 60)
	_scroll.size = Vector2(420, 300)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	holder.add_child(_scroll)
	_scroll.add_child(DragScroll.new())
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(v)
	for i in 12:
		if i == 5:
			_slider = HSlider.new()
			_slider.min_value = 0.0
			_slider.max_value = 1.0
			_slider.step = 0.05
			_slider.value = 0.2
			_slider.custom_minimum_size = Vector2(0, 70)
			_slider.value_changed.connect(func(_x: float) -> void: _slider_changes += 1)
			v.add_child(_slider)
		var b := Button.new()
		b.text = "B%d" % i
		b.custom_minimum_size = Vector2(0, 70)
		b.pressed.connect(func() -> void: _clicks.append(i))
		v.add_child(b)
		_btns.append(b)
	await _frames(4)
	_check(_scroll.get_v_scroll_bar().max_value > _scroll.size.y, "content is taller than the scroll area")

	# 1. tap on a button still clicks (mouse)
	await _gesture("mouse", _center(_btns[1]), _center(_btns[1]))
	_check(_clicks == [1], "mouse tap clicks the button (%s)" % str(_clicks))
	_clicks.clear()
	# touch tap
	await _gesture("touch", _center(_btns[2]), _center(_btns[2]))
	_check(_clicks == [2], "touch tap clicks the button (%s)" % str(_clicks))
	_clicks.clear()
	_check(_scroll.scroll_vertical == 0, "taps do not scroll")

	# 2. mouse drag starting on a button scrolls and does not click
	var c: Vector2 = _center(_btns[2])
	await _gesture("mouse", c, c + Vector2(0, -120))
	var sv1 := _scroll.scroll_vertical
	_check(sv1 > 60, "mouse drag scrolled the panel (scroll_vertical=%d)" % sv1)
	_check(_clicks.is_empty(), "mouse drag did not click the button (%s)" % str(_clicks))
	await create_timer(2.0).timeout  # let momentum finish

	# 3. touch drag starting on a button scrolls back and does not click
	_scroll.scroll_vertical = 150
	await _frames(2)
	var base := _scroll.scroll_vertical
	c = _center(_btns[2])
	await _gesture("touch", c, c + Vector2(0, 100))
	_check(_scroll.scroll_vertical < base - 40, "touch drag scrolled the panel (%d -> %d)" % [base, _scroll.scroll_vertical])
	_check(_clicks.is_empty(), "touch drag did not click the button (%s)" % str(_clicks))
	await create_timer(2.0).timeout

	# 4. drag with the finger starting on the slider: scrolls, value unchanged
	_scroll.scroll_vertical = 0
	await _frames(3)
	var sc := _center(_slider)
	if not _scroll.get_global_rect().has_point(sc):
		_scroll.scroll_vertical = 120
		await _frames(3)
		sc = _center(_slider)
	var before := _scroll.scroll_vertical
	var val := _slider.value
	await _gesture("touch", sc, sc + Vector2(8, -110))
	_check(_scroll.scroll_vertical > before + 40, "vertical touch drag on the slider scrolled (%d -> %d)" % [before, _scroll.scroll_vertical])
	_check(is_equal_approx(_slider.value, val), "slider value unchanged by vertical touch drag (%.2f -> %.2f)" % [val, _slider.value])
	await create_timer(2.0).timeout
	# touch again, emulated mouse press delivered first (slider jumps to the touch point before we see the touch)
	_mouse_first = true
	_scroll.scroll_vertical = 120
	await _frames(3)
	sc = _center(_slider)
	before = _scroll.scroll_vertical
	await _gesture("touch", sc + Vector2(100, 0), sc + Vector2(106, -110))
	_mouse_first = false
	_check(_scroll.scroll_vertical > before + 40, "vertical touch drag on the slider (mouse-first order) scrolled")
	_check(is_equal_approx(_slider.value, val), "slider value unchanged (mouse-first order) (%.2f)" % _slider.value)
	await create_timer(2.0).timeout
	# same with the mouse
	_scroll.scroll_vertical = 120
	await _frames(3)
	sc = _center(_slider)
	before = _scroll.scroll_vertical
	await _gesture("mouse", sc, sc + Vector2(6, -100))
	_check(_scroll.scroll_vertical > before + 40, "vertical mouse drag on the slider scrolled")
	_check(is_equal_approx(_slider.value, val), "slider value unchanged by vertical mouse drag (%.2f)" % _slider.value)
	await create_timer(2.0).timeout

	# 5. horizontal drag on the slider still moves it and does not scroll
	_scroll.scroll_vertical = 120
	await _frames(3)
	sc = _center(_slider)
	before = _scroll.scroll_vertical
	var sr := _slider.get_global_rect()
	await _gesture("mouse", Vector2(sr.position.x + sr.size.x * 0.2, sc.y), Vector2(sr.position.x + sr.size.x * 0.8, sc.y + 6))
	_check(not is_equal_approx(_slider.value, val) and _slider.value > 0.6, "horizontal drag moves the slider (%.2f)" % _slider.value)
	_check(_scroll.scroll_vertical == before, "horizontal slider drag does not scroll")

	# 6. mouse wheel still works
	_scroll.scroll_vertical = 0
	await _frames(2)
	var w := InputEventMouseButton.new()
	w.button_index = MOUSE_BUTTON_WHEEL_DOWN
	w.pressed = true
	w.position = _center(_btns[0])
	w.global_position = w.position
	_vp.push_input(w)
	await _frames(25)
	_check(_scroll.scroll_vertical > 0, "mouse wheel still scrolls (%d)" % _scroll.scroll_vertical)

	print("RESULT: ", "PASS" if _fails == 0 else "FAIL (%d)" % _fails)
	quit(0 if _fails == 0 else 1)
