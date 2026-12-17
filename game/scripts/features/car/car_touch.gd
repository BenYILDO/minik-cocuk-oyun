extends Control
## Independent held fingers. Never inject synthetic keyboard events into walking.
var buttons: Dictionary = {}


func setup(button_type: GDScript) -> void:
	name = "CarTouch"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_to_group("car_controls")
	for key in ["left", "right", "brake", "gas"]:
		var b = button_type.new()
		b.name = key.capitalize()
		b.symbol = key
		b.hit_pad = 6.0
		b.color = Color("3484de")
		if key in ["gas", "brake"]:
			b.pedal = load("res://assets/icons/pedal_" + key + ".png")
			b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(b)
		buttons[key] = b
	hide()


func layout(insets: Vector4, scale_factor: float) -> void:
	var available := size - Vector2(insets.x + insets.z, insets.y + insets.w)
	var k := minf(scale_factor, minf(available.x / 900.0, available.y / 575.0))
	var bottom := size.y - insets.w - 34.0 * k
	var right := size.x - insets.z
	for key in buttons:
		var b: Control = buttons[key]
		var extent := Vector2(142, 142)
		var x := insets.x + (36 if key == "left" else 204) * k
		if key == "brake":
			extent = Vector2(164, 146)
			x = right - 350 * k
		elif key == "gas":
			extent = Vector2(128, 192)
			x = right - 158 * k
		b.size = extent * k
		b.position = Vector2(x, bottom - b.size.y)


func reset() -> void:
	for b in buttons.values():
		b.reset_touch()


func axis() -> Vector2:
	if not is_visible_in_tree():
		return Vector2.ZERO
	var throttle := -1 if buttons.brake.is_held() else int(buttons.gas.is_held())
	return Vector2(throttle, int(buttons.right.is_held()) - int(buttons.left.is_held()))
