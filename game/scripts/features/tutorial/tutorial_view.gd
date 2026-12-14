extends CanvasLayer
## Tutorial overlay: speech bubble (icon / keys + 1 sentence + step dots + "Geç"), a looping
## joystick-drag hand demo (touch) and a pulsing ring + tapping hand over the interact button.
## Pure presentation; tutorial.gd drives it.

const Icons := preload("res://scripts/core/icons.gd")

signal skip_pressed

const COL_BG := Color(1.0, 0.97, 0.88)
const COL_EDGE := Color(1.0, 0.62, 0.12)
const COL_TEXT := Color(0.28, 0.17, 0.06)

var is_touch: bool = false
var step_total: int = 5
var step_index: int = 0

var _root: Control
var _bubble: PanelContainer
var _icon: TextureRect
var _keys: Control
var _label: Label
var _dots: Control
var _skip: Button
var _demo: Control
var _time: float = 0.0
var _demo_kind: String = ""      # "", "joystick", "interact"
var demo_enabled: bool = true    # tutorial hides the interact hint until the player is near the target


# ------------------------------------------------------------------ small drawing helpers
class Demo extends Control:
	var kind: String = ""
	var t: float = 0.0

	func _draw() -> void:
		if kind == "joystick":
			_draw_joystick()
		elif kind == "interact":
			_draw_interact()

	func _hand(at: Vector2, s: float, press: float) -> void:
		# friendly pointing hand: palm circle + finger capsule, skin colour with orange outline
		var fill := Color(1.0, 0.9, 0.78)
		var edge := Color(0.85, 0.45, 0.1)
		var finger_top := at + Vector2(0, -40 * s)
		for pass_i in 2:
			var grow := 4.0 if pass_i == 0 else 0.0
			var col := edge if pass_i == 0 else fill
			draw_circle(at + Vector2(0, 10 * s), 27 * s + grow, col)
			draw_circle(finger_top, 12 * s + grow, col)
			draw_rect(Rect2(at + Vector2(-12 * s - grow, -40 * s), Vector2(24 * s + 2 * grow, 46 * s)), col)
		for i in 3:
			var x := (-12.0 + i * 12.0) * s
			draw_line(at + Vector2(x, 18 * s), at + Vector2(x, 30 * s), edge, 2.0)
		if press > 0.0:
			draw_arc(finger_top, (18.0 + press * 18.0) * s, 0, TAU, 28, Color(1, 1, 1, 1.0 - press), 4.0)

	func _draw_joystick() -> void:
		var c := size * 0.5
		var r := 84.0
		draw_circle(c, r + 5.0, Color(1.0, 0.62, 0.12, 0.9))
		draw_circle(c, r, Color(1, 1, 1, 0.38))
		var ph := fposmod(t * 0.55, 1.0)
		var dir := Vector2(0.0, -1.0)
		var k := 0.0
		if ph < 0.5:
			k = sin(ph / 0.5 * PI)
		else:
			k = sin((ph - 0.5) / 0.5 * PI)
			dir = Vector2(1.0, 0.0)
		var knob := c + dir * k * 52.0
		draw_circle(knob + Vector2(0, 4), 40.0, Color(0, 0, 0, 0.18))
		draw_circle(knob, 40.0, Color(1.0, 0.75, 0.25))
		draw_arc(knob, 40.0, 0, TAU, 32, Color(1.0, 0.55, 0.1), 5.0)
		draw_circle(knob + Vector2(-10, -12), 10.0, Color(1, 1, 1, 0.55))
		_hand(knob + Vector2(18, 56), 1.0, 0.0)
		var a := 0.5 + 0.5 * sin(t * 6.0)
		var ac := Color(1, 1, 1, 0.4 + a * 0.4)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r - 34), c + Vector2(-14, -r - 12), c + Vector2(14, -r - 12)]), ac)
		draw_colored_polygon(PackedVector2Array([c + Vector2(r + 34, 0), c + Vector2(r + 12, -14), c + Vector2(r + 12, 14)]), ac)

	func _draw_interact() -> void:
		var c := size * 0.5
		var ph := fposmod(t * 1.1, 1.0)
		draw_arc(c, 62.0 + ph * 34.0, 0, TAU, 40, Color(1.0, 0.85, 0.2, 1.0 - ph), 8.0)
		draw_arc(c, 60.0, 0, TAU, 40, Color(1.0, 0.85, 0.2, 0.9), 6.0)
		var tap := absf(sin(t * 4.0))
		_hand(c + Vector2(30, 60 - tap * 14.0), 1.0, tap if tap > 0.85 else 0.0)


class Keys extends Control:
	var mode: String = "wasd"      # "wasd" | "e"
	var t: float = 0.0

	func _key(rect: Rect2, txt: String, lit: float) -> void:
		var base := Color(1, 1, 1).lerp(Color(1.0, 0.85, 0.3), lit)
		draw_rect(Rect2(rect.position + Vector2(0, 5), rect.size), Color(0.55, 0.38, 0.2), true)
		draw_rect(rect, base, true)
		draw_rect(rect, Color(0.5, 0.33, 0.15), false, 3.0)
		var font := ThemeDB.fallback_font
		var fs := 34
		var ts := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(font, rect.position + Vector2((rect.size.x - ts.x) * 0.5, rect.size.y * 0.5 + fs * 0.35),
			txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.28, 0.17, 0.06))

	func _draw() -> void:
		var k := 52.0
		var cx := size.x * 0.5
		if mode == "e":
			_key(Rect2(Vector2(cx - k * 0.5, 24), Vector2(k, k)), "E", 0.5 + 0.5 * sin(t * 5.0))
			return
		var lit := int(t * 2.0) % 4
		_key(Rect2(Vector2(cx - k * 0.5, 0), Vector2(k, k)), "W", 1.0 if lit == 0 else 0.0)
		_key(Rect2(Vector2(cx - k * 1.5 - 4, k + 6), Vector2(k, k)), "A", 1.0 if lit == 3 else 0.0)
		_key(Rect2(Vector2(cx - k * 0.5, k + 6), Vector2(k, k)), "S", 1.0 if lit == 2 else 0.0)
		_key(Rect2(Vector2(cx + k * 0.5 + 4, k + 6), Vector2(k, k)), "D", 1.0 if lit == 1 else 0.0)


class Dots extends Control:
	var total: int = 5
	var index: int = 0

	func _draw() -> void:
		var gap := 26.0
		var x0 := (size.x - gap * (total - 1)) * 0.5
		for i in total:
			var c := Vector2(x0 + gap * i, size.y * 0.5)
			if i < index:
				draw_circle(c, 8.0, Color(0.4, 0.8, 0.3))
			elif i == index:
				draw_circle(c, 10.0, Color(1.0, 0.62, 0.12))
			else:
				draw_circle(c, 7.0, Color(0.85, 0.78, 0.65))


# ------------------------------------------------------------------ build
func _ready() -> void:
	layer = 9
	is_touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.get_environment("MINIK_TOUCH") == "1"
	_root = Control.new()
	_root.name = "Root"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	_demo = Demo.new()
	_demo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_demo.size = Vector2(260, 260)
	_demo.visible = false
	_root.add_child(_demo)

	_bubble = PanelContainer.new()
	_bubble.name = "Bubble"
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_BG
	sb.set_corner_radius_all(30)
	sb.set_border_width_all(6)
	sb.border_color = COL_EDGE
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 14
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 10
	_bubble.add_theme_stylebox_override("panel", sb)
	_bubble.anchor_left = 0.5
	_bubble.anchor_right = 0.5
	_bubble.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bubble.position.y = 22.0 + UI.safe_insets.y
	_root.add_child(_bubble)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.add_child(v)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(h)

	var holder := Control.new()
	holder.custom_minimum_size = Vector2(172, 112)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(holder)
	_icon = TextureRect.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_icon.size = Vector2(112, 112)
	_icon.position = Vector2(30, 0)
	_icon.pivot_offset = Vector2(56, 56)
	holder.add_child(_icon)
	_keys = Keys.new()
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keys.size = Vector2(170, 112)
	_keys.position = Vector2(0, 0)
	_keys.visible = false
	holder.add_child(_keys)

	_label = Label.new()
	_label.custom_minimum_size = Vector2(350, 0)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 32)
	_label.add_theme_color_override("font_color", COL_TEXT)
	h.add_child(_label)

	var bottom := HBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bottom)
	_dots = Dots.new()
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.custom_minimum_size = Vector2(0, 28)
	_dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(_dots)
	_skip = Button.new()
	_skip.name = "SkipButton"
	_skip.text = "Geç"
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.custom_minimum_size = Vector2(84, 40)
	_skip.add_theme_font_size_override("font_size", 22)
	_skip.add_theme_color_override("font_color", Color(0.45, 0.35, 0.25))
	var sk := StyleBoxFlat.new()
	sk.bg_color = Color(0.93, 0.87, 0.75)
	sk.set_corner_radius_all(16)
	sk.content_margin_left = 10
	sk.content_margin_right = 10
	for st in ["normal", "hover", "pressed"]:
		_skip.add_theme_stylebox_override(st, sk)
	_skip.pressed.connect(func() -> void: skip_pressed.emit())
	bottom.add_child(_skip)


# ------------------------------------------------------------------ API
## keys: "wasd" / "e" shows keycaps instead of the icon. demo: "", "joystick", "interact".
func show_step(idx: int, total: int, text: String, icon_name: String, keys: String, demo: String) -> void:
	step_index = idx
	step_total = total
	_label.text = text
	(_dots as Dots).total = total
	(_dots as Dots).index = idx
	_dots.queue_redraw()
	_keys.visible = keys != ""
	(_keys as Keys).mode = keys
	_icon.visible = keys == ""
	_icon.texture = Icons.tex(icon_name)
	_demo_kind = demo if is_touch else ""
	(_demo as Demo).kind = _demo_kind
	_layout_demo()
	_bubble.visible = true
	_bubble.pivot_offset = _bubble.size * 0.5
	_bubble.scale = Vector2(0.7, 0.7)
	var tw := _bubble.create_tween()
	tw.tween_property(_bubble, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func get_text() -> String:
	return _label.text


func get_demo_kind() -> String:
	return _demo_kind


func get_skip_button() -> Button:
	return _skip


func _layout_demo() -> void:
	if _demo_kind == "":
		return
	var controls := get_tree().get_first_node_in_group("touch_controls")
	if controls == null:
		return
	var button: Control = controls.get("interact_button")
	var center := button.get_global_rect().get_center()
	if _demo_kind == "joystick":
		var stick: Control = controls.get("joystick")
		center = stick.global_position + Vector2(stick.call("_rest_center"))
		demo_enabled = not stick.call("is_active")
	_demo.position = center - _demo.size * 0.5


func _process(delta: float) -> void:
	_time += delta
	_layout_demo()
	(_demo as Demo).t = _time
	(_keys as Keys).t = _time
	# demos are hidden while a panel (shop/dialog) is open so they never cover it
	_bubble.visible = not UI.is_panel_open()
	_demo.visible = _demo_kind != "" and demo_enabled and not UI.is_panel_open()
	if _demo.visible:
		_demo.queue_redraw()
	if _keys.visible:
		_keys.queue_redraw()
	if _icon.visible:
		var s := 1.0 + 0.08 * sin(_time * 5.0)
		_icon.scale = Vector2(s, s)
