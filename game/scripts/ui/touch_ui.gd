extends CanvasLayer

const Icons := preload("res://scripts/core/icons.gd")
const Layout := preload("res://scripts/core/layout.gd")

## Touch controls: floating joystick (left), jump + run-toggle + interact buttons (right).
## Buttons are custom multi-touch aware controls (the built-in Button only
## receives the first finger through emulated mouse events).
## Input gate: whenever UI.is_blocking() (modal panel, sleep, piano, fishing, transition, loading) the
## controls hide and every finger / action is reset, so the first touch after closing always works.
## MINIK_TOUCH=1 forces the touch layout on desktop (screenshots / tests).

var joystick: KidJoystick
var car_pad := preload("res://scripts/features/car/car_touch.gd").new()
var _in_car := false
var jump_button: TouchButton
var run_button: TouchButton
var interact_button: TouchButton
var prompt_label: Label          # short interaction text above the interact button (touch only)
var hint_label: Label
var controls_root: Control
var is_touch: bool = false
## "Orta" (button_scale 1.0) draws the touch buttons at this fraction of the old layout (they were too big);
## effective factor = BASE_SCALE * GameState.get_button_scale() (Küçük 0.8 / Orta 1.0 / Büyük 1.25).
const BASE_SCALE := 0.72
var _k: float = 1.0


class TouchButton extends Control:
	signal state_changed(down: bool)

	var label_text: String = ""
	var symbol: String = ""
	var pedal: Texture2D
	var icon_name: String = ""
	var enabled_look: bool = true
	var color: Color = Color.WHITE
	var toggle_mode: bool = false
	var is_on: bool = false
	## Extra hit margin (px) around the drawn circle: small fingers slide off the edge.
	var hit_pad: float = 16.0
	var _held: bool = false
	var _touch_index: int = -1

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _circle_center() -> Vector2:
		return size * 0.5

	func _circle_radius() -> float:
		return minf(size.x, size.y) * 0.5

	func is_held() -> bool:
		return _held

	func touch_index() -> int:
		return _touch_index

	## Forgets the finger (panel opened, control hidden, app backgrounded, touch canceled).
	## A held (non-toggle) button reports the release so its action is let go too.
	func reset_touch() -> void:
		var was_held := _held
		_touch_index = -1
		_held = false
		if was_held and not toggle_mode:
			state_changed.emit(false)
		queue_redraw()

	func _notification(what: int) -> void:
		match what:
			NOTIFICATION_VISIBILITY_CHANGED:
				if not is_visible_in_tree():
					reset_touch()
			NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
				reset_touch()

	func _input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed and not st.canceled:
				if st.index == _touch_index:
					reset_touch()   # the OS never gives one id to two fingers: our record is stale
				if _touch_index != -1 or not is_visible_in_tree():
					return
				var local := st.position - global_position
				var inside := Rect2(Vector2.ZERO, size).grow(hit_pad).has_point(local) if pedal != null else local.distance_to(_circle_center()) <= _circle_radius() + hit_pad
				if inside:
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
				# releases are always processed (also while hidden) and never consumed, so the
				# joystick / camera can clean up the same finger too
				_touch_index = -1
				_held = false
				if not toggle_mode:
					state_changed.emit(false)
				queue_redraw()
		elif event is InputEventScreenDrag:
			var sd := event as InputEventScreenDrag
			if sd.index == _touch_index and is_visible_in_tree():
				get_viewport().set_input_as_handled()

	func _poly(c: Vector2, r: float, pts: Array, col: Color) -> void:
		var arr := PackedVector2Array()
		for p in pts:
			arr.append(c + (p as Vector2) * r)
		draw_colored_polygon(arr, col)

	func _draw() -> void:
		var c := _circle_center()
		if pedal != null:
			var ratio := size / pedal.get_size()
			var extent := pedal.get_size() * minf(ratio.x, ratio.y) * (0.91 if _held else 1.0)
			var rect := Rect2(c - extent * 0.5, extent)
			if _held:
				rect.position.y += 5.0
			draw_texture_rect(pedal, rect, false, Color(0.78, 0.78, 0.78) if _held else Color.WHITE)
			return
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
			"left", "right":
				var dirx := -1.0 if symbol == "left" else 1.0
				var tri := [Vector2(0.82 * dirx, 0), Vector2(-0.04 * dirx, -0.78),
					Vector2(-0.04 * dirx, -0.35), Vector2(-0.72 * dirx, -0.35), Vector2(-0.72 * dirx, 0.35),
					Vector2(-0.04 * dirx, 0.35), Vector2(-0.04 * dirx, 0.78)]
				var tri_o := []
				for p in tri:
					tri_o.append((p as Vector2) * 1.16)
				_poly(cc, r * 0.7, tri_o, edge)
				_poly(cc, r * 0.7, tri, white)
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
				var lines := label_text.split("\n")
				var y0 := c.y + fs * 0.35 - (lines.size() - 1) * fs * 0.55
				for ln in lines:
					var ts := font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
					draw_string(font, Vector2(c.x - ts.x * 0.5, y0), ln,
						HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
					y0 += fs * 1.1


static func touch_mode() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") \
		or OS.get_environment("MINIK_TOUCH") == "1"


func _ready() -> void:
	add_to_group("touch_controls")
	layer = 6
	is_touch = touch_mode()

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

	# Joystick zone: left half, lower part of the screen (notice cards sit above it, top-left).
	joystick = KidJoystick.new()
	joystick.name = "VirtualJoystick"
	joystick.anchor_left = 0.0
	joystick.anchor_right = 0.5
	joystick.anchor_top = Layout.UI_JOYSTICK_TOP
	joystick.anchor_bottom = 1.0
	joystick.offset_left = 0.0
	joystick.offset_right = 0.0
	joystick.offset_top = 0.0
	joystick.offset_bottom = 0.0
	controls_root.add_child(joystick)

	# hit pads keep the enlarged hit circles from overlapping (jump/run centres are 150 px apart)
	jump_button = _make_button("Zıpla", Color(1.0, 0.55, 0.15), false,
		-180.0, -40.0, -180.0, -40.0)
	jump_button.name = "JumpButton"
	jump_button.symbol = "jump"
	jump_button.hit_pad = 12.0
	jump_button.state_changed.connect(_on_jump_changed)
	controls_root.add_child(jump_button)

	run_button = _make_button("Koş", Color(0.2, 0.6, 1.0), true,
		-170.0, -50.0, -320.0, -200.0)
	run_button.name = "RunButton"
	run_button.symbol = "run"
	run_button.hit_pad = 8.0
	run_button.state_changed.connect(_on_run_changed)
	controls_root.add_child(run_button)

	interact_button = _make_button("Etkileşim", Color(0.2, 0.75, 0.4), false,
		-350.0, -210.0, -260.0, -120.0)
	interact_button.name = "InteractButton"
	interact_button.symbol = "icon"
	interact_button.icon_name = "tap"
	interact_button.enabled_look = false
	interact_button.hit_pad = 20.0
	GameState.interaction_prompt_changed.connect(_on_prompt_changed)
	interact_button.state_changed.connect(_on_interact_changed)
	controls_root.add_child(interact_button)

	# Short "what will happen" text right above the interact button (replaces the bottom pill on touch).
	prompt_label = Label.new()
	prompt_label.name = "InteractPrompt"
	prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt_label.max_lines_visible = 2
	prompt_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	prompt_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	prompt_label.add_theme_font_size_override("font_size", 22)
	prompt_label.add_theme_color_override("font_color", Color.WHITE)
	prompt_label.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.18, 0.95))
	prompt_label.add_theme_constant_override("outline_size", 8)
	prompt_label.set_meta("base", [-390.0, -170.0, -320.0, -266.0])
	prompt_label.set_meta("base0", [-390.0, -170.0, -320.0, -266.0])
	prompt_label.visible = false
	controls_root.add_child(prompt_label)

	controls_root.add_child(car_pad)
	car_pad.setup(TouchButton)
	controls_root.resized.connect(apply_safe_area)
	GameState.game_event.connect(_on_game_event)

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

	UI.safe_area_changed.connect(apply_safe_area)
	GameState.button_scale_changed.connect(func(_v: float) -> void: apply_button_scale())
	apply_button_scale()
	# a new scene (island travel reload) must not inherit held actions from the old one
	_release_all()
	# One gate for everything that owns the screen: hide + reset while blocked.
	UI.blocking_changed.connect(_on_blocking_changed)
	_on_blocking_changed(UI.is_blocking())
	var cf := get_tree().get_first_node_in_group("car_feature")
	if cf != null and bool(cf.get("driving")):
		_set_car_mode(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if joystick != null:
			_release_all()


func _on_game_event(ev: String, _payload: Dictionary) -> void:
	if ev == "car_enter":
		_set_car_mode(true)
	elif ev == "car_exit":
		_set_car_mode(false)


## Vehicle controls replace the walking stick until exit.
func _set_car_mode(on: bool) -> void:
	_release_all()
	_in_car = on
	joystick.visible = not on
	car_pad.visible = on
	apply_safe_area()
	jump_button.visible = not on
	run_button.visible = not on
	hint_label.text = "W/↑: gaz • S/↓: fren-geri • A/D ←/→: direksiyon • Boşluk: korna • E: in • Sağ tık: kamera" \
		if on else "WASD: yürü • Shift: koş • Space: zıpla • E: etkileşim • Sağ tık: kamera"


func _on_blocking_changed(blocked: bool) -> void:
	_release_all()
	controls_root.visible = is_touch and not blocked


## Resizes joystick + action buttons by BASE_SCALE * GameState.get_button_scale() (live; also called from settings).
func apply_button_scale() -> void:
	_k = BASE_SCALE * GameState.get_button_scale()
	if joystick != null:
		joystick.radius = 90.0 * _k
		joystick.call("_on_resized")
		joystick.queue_redraw()
	for b in [jump_button, run_button, interact_button, prompt_label]:
		if b == null:
			continue
		var b0: Array = b.get_meta("base0")
		var l: float = b0[0] * _k
		var r: float = b0[1] * _k
		if b == prompt_label:
			var cx := (l + r) * 0.5
			l = cx - 110.0
			r = cx + 110.0
		b.set_meta("base", [l, r, b0[2] * _k, b0[3] * _k])
	apply_safe_area()


## Moves joystick zone, action buttons and the keyboard hint out of notch / home-indicator areas.
func apply_safe_area() -> void:
	var s: Vector4 = UI.safe_insets
	joystick.offset_left = s.x
	joystick.offset_bottom = -s.w
	for b in [jump_button, run_button, interact_button, prompt_label]:
		var base: Array = b.get_meta("base")
		b.offset_left = base[0] - s.z
		b.offset_right = base[1] - s.z
		b.offset_top = base[2] - s.w
		b.offset_bottom = base[3] - s.w
	car_pad.layout(s, _k / BASE_SCALE)
	if _in_car:
		var k := minf(_k / BASE_SCALE, (controls_root.size.y - s.y - s.w) / 575.0)
		var center := Vector2(controls_root.size.x - s.z - 118 * k, controls_root.size.y - s.w - 313 * k)
		interact_button.size = Vector2.ONE * 102 * k
		interact_button.position = center - interact_button.size * 0.5
		prompt_label.size = Vector2(212 * k, 54 * k)
		prompt_label.position = center - Vector2(106, 110) * k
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
	b.set_meta("base0", [left, right, top, bottom])
	return b


## Prompt text without keyboard hints ("Arabadan in (E)" -> "Arabadan in").
static func clean_prompt(text: String) -> String:
	var t := text.strip_edges()
	if t.begins_with("[E]"):
		t = t.substr(3)
	return t.replace("(E)", "").strip_edges()


func _on_prompt_changed(text: String) -> void:
	var t := clean_prompt(text)
	var ic := Icons.resolve(t) if t != "" else ""
	if ic == "":
		ic = "tap"
	interact_button.icon_name = ic
	interact_button.enabled_look = t != ""
	interact_button.queue_redraw()
	prompt_label.text = t
	prompt_label.visible = t != ""


func _on_jump_changed(down: bool) -> void:
	_send_action("jump", down)


func _on_run_changed(on: bool) -> void:
	if on:
		Input.action_press("run")
	else:
		Input.action_release("run")


func _on_interact_changed(down: bool) -> void:
	_send_action("interact", down)


## Presses / releases an action like a real key would: the Input state changes right away (polling code:
## player, car) AND an InputEventAction travels through _input / _unhandled_input (event code: TV skip,
## fishing). The event is pushed deferred so it never re-enters the touch event being handled.
func _send_action(action: String, down: bool) -> void:
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = down
	ev.strength = 1.0 if down else 0.0
	_push_event.call_deferred(ev)


func _push_event(ev: InputEventAction) -> void:
	if is_inside_tree():
		get_viewport().push_input(ev, false)


## Lets go of every finger and every action (interact, jump AND run).
func _release_all() -> void:
	car_pad.reset()
	for b in [jump_button, run_button, interact_button]:
		if b != null:
			(b as TouchButton).reset_touch()
	if run_button != null and run_button.is_on:
		run_button.is_on = false
		run_button.queue_redraw()
	if joystick != null:
		joystick.cancel_touch()
	for a in ["interact", "jump", "run"]:
		Input.action_release(a)
