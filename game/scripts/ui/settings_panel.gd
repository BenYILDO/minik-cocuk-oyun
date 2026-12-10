extends RefCounted
## Settings panel (opened from the HUD gear button). Currently: "Titreşim" (haptics) toggle.


## Gear glyph (no gear icon in the icon set).
class Gear extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		for i in 8:
			var a := TAU * i / 8.0
			draw_line(c + Vector2.from_angle(a) * r * 0.62, c + Vector2.from_angle(a) * r * 0.92, Color.WHITE, r * 0.3)
		draw_circle(c, r * 0.72, Color.WHITE)
		draw_circle(c, r * 0.3, Color(0.45, 0.42, 0.5))


static func open() -> void:
	UI.open_custom("Ayarlar", build(), "heart")


static func build() -> Control:
	var vb := VBoxContainer.new()
	vb.name = "SettingsBody"
	vb.add_theme_constant_override("separation", 16)
	vb.add_child(_toggle_row("Titreşim", "Dokunuş geri bildirimi", Haptics.enabled,
		func(on: bool) -> void: Haptics.set_enabled(on)))
	return vb


static func _toggle_row(title: String, hint: String, value: bool, on_change: Callable) -> Control:
	var card := UI.make_card(Color(1, 1, 1), Color(0.9, 0.85, 0.75))
	card.name = "Row_" + title
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	card.add_child(h)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(tv)
	tv.add_child(UI.make_label(title, 34, UI.COL_INK, true))
	tv.add_child(UI.make_label(hint, 22, UI.COL_MUTED))
	var b := UI.make_button("", UI.COL_GREEN, Vector2(170, 76), 30)
	b.name = "Toggle"
	b.toggle_mode = true
	b.button_pressed = value
	var refresh := func() -> void:
		b.text = "Açık" if b.button_pressed else "Kapalı"
		b.add_theme_stylebox_override("normal", UI._btn_style(UI.COL_GREEN if b.button_pressed else UI.COL_MUTED, Color(1, 1, 1, 0.9)))
		b.add_theme_stylebox_override("hover", UI._btn_style(UI.COL_GREEN if b.button_pressed else UI.COL_MUTED, Color(1, 1, 1, 0.9)))
		b.add_theme_stylebox_override("pressed", UI._btn_style(UI.COL_GREEN if b.button_pressed else UI.COL_MUTED, Color(1, 1, 1, 0.9), true))
	refresh.call()
	b.toggled.connect(func(on: bool) -> void:
		refresh.call()
		on_change.call(on))
	h.add_child(b)
	return card
