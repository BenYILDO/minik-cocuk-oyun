extends CanvasLayer

const Icons := preload("res://scripts/core/icons.gd")

## Touch controls: floating joystick (left), jump + run-toggle buttons (right).
## Buttons are custom multi-touch aware controls (the built-in Button only
## receives the first finger through emulated mouse events).

var joystick: KidJoystick
var jump_button: TouchButton
var run_button: TouchButton
var interact_button: TouchButton
var hint_label: Label
var controls_root: Control


class TouchButton extends Control:
	signal state_changed(down: bool)

	var label_text: String = ""
	var symbol: String = ""
	var icon_name: String = ""
	var enabled_look: bool = true
	var color: Color = Color.WHITE
	var toggle_mode: bool = false
	var is_on: bool = false
	var _held: bool = false
	var _touch_index: int = -1

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _circle_center() -> Vector2:
		return size * 0.5

	func _circle_radius() -> float:
		return minf(size.x, size.y) * 0.5

	func _input(event: InputEvent) -> void:
		if not is_visible_in_tree():
			return
		if event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed:
				if _touch_index == -1 and not UI.blocks_touch(st.position):
					var local := st.position - global_position
					if local.distance_to(_circle_center()) <= _circle_radius():
						_touch_index = st.index
						_held = true
						if toggle_mode:
							is_on = not is_on
							state_changed.emit(is_on)
						else:
							state_changed.emit(true)
						queue_redraw()
						get_viewport().set_input_as_handled()
			elif st.index == _touch_index:
				_touch_index = -1
				_held = false
				if not toggle_mode:
					state_changed.emit(false)
				queue_redraw()
				get_viewport().set_input_as_handled()
		elif event is InputEventScreenDrag:
			var sd := event as InputEventScreenDrag
			if sd.index == _touch_index:
				get_viewport().set_input_as_handled()

	func _poly(c: Vector2, r: float, pts: Array, col: Color) -> void:
		var arr := PackedVector2Array()
		for p in pts:
			arr.append(c + (p as Vector2) * r)
		draw_colored_polygon(arr, col)

	func _draw() -> void:
		var c := _circle_center()
		var r := _circle_radius() - 4.0
		var lit := _held or (toggle_mode and is_on)
		var fill := color.lightened(0.22) if lit else color
		fill.a = 0.92 if lit else 0.8
		if not enabled_look:
			fill = fill.lerp(Color(0.5, 0.5, 0.55), 0.45)
		# soft shadow + chunky bottom edge
		draw_circle(c + Vector2(0, 7), r, Color(0, 0, 0, 0.25))
		draw_circle(c + Vector2(0, 5), r, color.darkened(0.35))
		draw_circle(c + Vector2(0, 0 if not _held else 3), r, fill)
		draw_arc(c + Vector2(0, 0 if not _held else 3), r - 2.0, 0.0, TAU, 48, Color(1, 1, 1, 0.95), 5.0, true)
		if lit and toggle_mode:
			draw_arc(c, r + 3.0, 0.0, TAU, 48, Color(1, 0.95, 0.4, 0.9), 5.0, true)
		var cc := c + Vector2(0, 0 if not _held else 3)
		var white := Color.WHITE
		var edge := color.darkened(0.45)
		match symbol:
			"jump":
				var pts := [Vector2(0, -0.5), Vector2(0.5, 0.02), Vector2(0.22, 0.02), Vector2(0.22, 0.5),
					Vector2(-0.22, 0.5), Vector2(-0.22, 0.02), Vector2(-0.5, 0.02)]
				var outline := []
				for p in pts:
					outline.append((p as Vector2) * 1.14)
				_poly(cc, r * 0.62, outline, edge)
				_poly(cc, r * 0.62, pts, white)
			"run":
				# sneaker pointing right + speed lines
				var sh := cc + Vector2(r * 0.14, 0)
				var upper := [Vector2(-0.5, 0.2), Vector2(-0.5, -0.32), Vector2(-0.18, -0.38), Vector2(0.02, -0.1),
					Vector2(0.38, -0.02), Vector2(0.55, 0.1), Vector2(0.55, 0.2)]
				_poly(sh, r * 0.62, upper, white)
				_poly(sh, r * 0.62, [Vector2(-0.52, 0.2), Vector2(0.58, 0.2), Vector2(0.58, 0.36), Vector2(-0.52, 0.36)],
					Color(0.85, 0.9, 1.0))
				for i in 3:
					var y := -0.18 + i * 0.22
					draw_line(cc + Vector2(-r * 0.92, y * r), cc + Vector2(-r * (0.6 - i * 0.04), y * r), white, 5.0, true)
			"icon":
				var tx := Icons.tex(icon_name)
				if tx != null:
					var sz := r * 1.3
					var tint := Color(1, 1, 1, 1.0 if enabled_look else 0.65)
					draw_texture_rect(tx, Rect2(cc - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, tint)
			_:
				var font := ThemeDB.fallback_font
				var fs := 30
				var ts := font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
				draw_string(font, Vector2(c.x - ts.x * 0.5, c.y + fs * 0.35), label_text,
					HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


func _ready() -> void:
	layer = 6
	var is_touch := DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")

	var root := Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	controls_root = Control.new()
	controls_root.name = "TouchControls"
	controls_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	controls_root.visible = is_touch
	root.add_child(controls_root)

	# Joystick zone: left half, lower 65% of the screen.
	joystick = KidJoystick.new()
	joystick.name = "VirtualJoystick"
	joystick.anchor_left = 0.0
	joystick.anchor_right = 0.5
	joystick.anchor_top = 0.35
	joystick.anchor_bottom = 1.0
	joystick.offset_left = 0.0
	joystick.offset_right = 0.0
	joystick.offset_top = 0.0
	joystick.offset_bottom = 0.0
	controls_root.add_child(joystick)

	jump_button = _make_button("Zıpla", Color(1.0, 0.55, 0.15), false,
		-180.0, -40.0, -180.0, -40.0)
	jump_button.name = "JumpButton"
	jump_button.symbol = "jump"
	jump_button.state_changed.connect(_on_jump_changed)
	controls_root.add_child(jump_button)

	run_button = _make_button("Koş", Color(0.2, 0.6, 1.0), true,
		-170.0, -50.0, -320.0, -200.0)
	run_button.name = "RunButton"
	run_button.symbol = "run"
	run_button.state_changed.connect(_on_run_changed)
	controls_root.add_child(run_button)

	interact_button = _make_button("Etkileşim", Color(0.2, 0.75, 0.4), false,
		-350.0, -210.0, -260.0, -120.0)
	interact_button.name = "InteractButton"
	interact_button.symbol = "icon"
	interact_button.icon_name = "tap"
	interact_button.enabled_look = false
	GameState.interaction_prompt_changed.connect(_on_prompt_changed)
	interact_button.state_changed.connect(_on_interact_changed)
	controls_root.add_child(interact_button)

	hint_label = Label.new()
	hint_label.name = "HintLabel"
	hint_label.text = "WASD: yürü • Shift: koş • Space: zıpla • E: etkileşim • Sağ tık: kamera"
	hint_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint_label.offset_left = 16.0
	hint_label.offset_bottom = -10.0
	hint_label.offset_top = -40.0
	hint_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint_label.add_theme_font_size_override("font_size", 18)
	hint_label.add_theme_color_override("font_color", Color.WHITE)
	hint_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	hint_label.add_theme_constant_override("outline_size", 6)
	hint_label.visible = not is_touch
	root.add_child(hint_label)

	# Hide on-screen controls while a modal panel is open.
	UI.safe_area_changed.connect(apply_safe_area)
	apply_safe_area()
	UI.panel_opened.connect(func() -> void: controls_root.visible = false; _release_all())
	UI.panel_closed.connect(func() -> void: controls_root.visible = is_touch)


## Moves joystick zone, action buttons and the keyboard hint out of notch / home-indicator areas.
func apply_safe_area() -> void:
	var s: Vector4 = UI.safe_insets
	joystick.offset_left = s.x
	joystick.offset_bottom = -s.w
	for b in [jump_button, run_button, interact_button]:
		var base: Array = b.get_meta("base")
		b.offset_left = base[0] - s.z
		b.offset_right = base[1] - s.z
		b.offset_top = base[2] - s.w
		b.offset_bottom = base[3] - s.w
	hint_label.offset_left = 16.0 + s.x
	hint_label.offset_bottom = -10.0 - s.w
	hint_label.offset_top = -40.0 - s.w


func _make_button(text: String, col: Color, toggle: bool,
		left: float, right: float, top: float, bottom: float) -> TouchButton:
	var b := TouchButton.new()
	b.label_text = text
	b.color = col
	b.toggle_mode = toggle
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.offset_left = left
	b.offset_right = right
	b.offset_top = top
	b.offset_bottom = bottom
	b.set_meta("base", [left, right, top, bottom])
	return b


func _on_prompt_changed(text: String) -> void:
	var t := text.strip_edges().replace("(E)", "").strip_edges()
	var ic := Icons.resolve(t) if t != "" else ""
	if ic == "":
		ic = "tap"
	interact_button.icon_name = ic
	interact_button.enabled_look = t != ""
	interact_button.queue_redraw()


func _on_jump_changed(down: bool) -> void:
	if down:
		Input.action_press("jump")
	else:
		Input.action_release("jump")


func _on_run_changed(on: bool) -> void:
	if on:
		Input.action_press("run")
	else:
		Input.action_release("run")


func _on_interact_changed(down: bool) -> void:
	if down:
		Input.action_press("interact")
	else:
		Input.action_release("interact")


func _release_all() -> void:
	Input.action_release("interact")
	Input.action_release("jump")
