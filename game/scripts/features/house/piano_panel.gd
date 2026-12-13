extends CanvasLayer
## 7-key on-screen piano (big colorful keys). Emits note_pressed(index) for each key (house.gd floats
## 3D notes above the piano) and closed() when done. Keyboard: 1-7 or A S D F G H J, Esc closes.

signal note_pressed(index: int)
signal closed

const Audio := preload("res://scripts/features/house/house_audio.gd")
const Furn := preload("res://scripts/features/house/house_furniture.gd")

const NAMES: Array[String] = ["Do", "Re", "Mi", "Fa", "Sol", "La", "Si"]
const KEYS: Array[int] = [KEY_A, KEY_S, KEY_D, KEY_F, KEY_G, KEY_H, KEY_J]

var _buttons: Array[Button] = []
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _open_t: float = 0.0
var _done: bool = false


func _ready() -> void:
	layer = 18
	# input gate: touch controls hide (the piano keys are the controls), back button / close_panels close it
	UI.push_overlay("piano", self, close_panel)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var vs := get_viewport().get_visible_rect().size
	var k := clampf(vs.y / 720.0, 0.6, 1.5)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.make_style(Color(0.2, 0.15, 0.32, 0.93), 28, Color(1.0, 0.8, 0.3), 5, 18, 14, 10))
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_bottom = -16.0
	root.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	var ic := UI.make_icon("star", 44.0 * k)
	top.add_child(ic)
	var title := UI.make_label("Piyano çal!", int(32 * k), Color(1.0, 0.9, 0.5), true)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var close := UI.make_button("Bitti", UI.COL_RED, Vector2(150, 56) * k, int(26 * k), "check")
	close.pressed.connect(close_panel)
	top.add_child(close)
	v.add_child(top)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", int(8 * k))
	v.add_child(keys)
	for i in 7:
		var b := UI.make_button(NAMES[i], Furn.KEY_COLORS[i], Vector2(118, 190) * k, int(30 * k))
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_BOTTOM
		b.button_down.connect(press_key.bind(i))
		keys.add_child(b)
		_buttons.append(b)
	for i in 4:
		var ap := AudioStreamPlayer.new()
		ap.volume_db = -3.0
		add_child(ap)
		_players.append(ap)


func press_key(i: int) -> void:
	if _done:
		return
	var ap := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	ap.stream = Audio.piano_note(i)
	ap.play()
	var b := _buttons[i]
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(0.94, 0.94), 0.05)
	tw.tween_property(b, "scale", Vector2.ONE, 0.12)
	note_pressed.emit(i)


func _input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc >= KEY_1 and kc <= KEY_7:
			press_key(kc - KEY_1)
			get_viewport().set_input_as_handled()
		elif KEYS.has(kc):
			press_key(KEYS.find(kc))
			get_viewport().set_input_as_handled()
		elif kc == KEY_ESCAPE:
			close_panel()
			get_viewport().set_input_as_handled()


func close_panel() -> void:
	if _done:
		return
	_done = true
	closed.emit()
	queue_free()
