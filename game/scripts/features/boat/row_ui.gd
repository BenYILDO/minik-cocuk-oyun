extends CanvasLayer
## Boat mini games (HIKAYE 2.3 #11 and #15). No failure, no timer pressure.
##   mode "hammer": one big "Vur!" button, `goal` taps -> finished.
##   mode "row":    two big buttons (left / right oar). Every stroke counts; alternating sides moves faster.
## Keyboard: left/right arrows (or A/D) = oars, space / E = hammer. Signals: stroked(side, progress 0..1), finished.
## const RowUI := preload("res://scripts/features/boat/row_ui.gd")

signal stroked(side: int, progress: float)
signal finished
signal canceled

var mode: String = "row"
var goal: int = 10
var count: float = 0.0
var done: bool = false
var _last_side: int = 0
var _bar: ProgressBar
var _title: Label
var _buttons: Array[Button] = []


func setup(p_mode: String, p_goal: int) -> void:
	mode = p_mode
	goal = maxi(1, p_goal)


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# top card: title + progress
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.position = Vector2(-300, 24)
	top.custom_minimum_size = Vector2(600, 0)
	top.add_theme_stylebox_override("panel", UI.make_style(Color(1, 0.98, 0.92, 0.95), 24, Color(0.95, 0.75, 0.3), 4))
	root.add_child(top)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	top.add_child(vb)
	_title = UI.make_label("Kürek çek!" if mode == "row" else "Çekiçle vur!", 34, Color(0.72, 0.36, 0.05), true)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_title)
	_bar = UI.make_progress_bar(0.0, float(goal), Color(0.3, 0.75, 0.4), 28.0)
	vb.add_child(_bar)
	# big buttons along the bottom (thumb reach on a landscape phone)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_top = -230
	row.offset_bottom = -30
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 260 if mode == "row" else 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(row)
	if mode == "row":
		_add_btn(row, "Sol kürek", -1, UI.COL_BLUE)
		_add_btn(row, "Sağ kürek", 1, UI.COL_GREEN)
	else:
		_add_btn(row, "Vur!", 0, UI.COL_ORANGE)
	if mode == "row":
		var x: Button = UI.make_button("Vazgeç", Color(0.62, 0.62, 0.66), Vector2(170, 70), 26)
		x.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		x.position = Vector2(-190, 24)
		x.pressed.connect(cancel)
		root.add_child(x)
	var player := GameState.get_player()
	if player != null and player.has_method("set_controls_enabled"):
		player.call("set_controls_enabled", false, "boat_row")


## "Vazgeç": hands the controls back and tells the owner (boat.gd puts the boat and the kid back).
func cancel() -> void:
	if done:
		return
	done = true
	var player := GameState.get_player()
	if player != null and is_instance_valid(player) and player.has_method("set_controls_enabled"):
		player.call("set_controls_enabled", true, "boat_row")
	canceled.emit()
	queue_free()


func _add_btn(row: HBoxContainer, text: String, side: int, col: Color) -> void:
	var b: Button = UI.make_button(text, col, Vector2(300, 180), 36, "hammer" if side == 0 else "boat")
	b.pressed.connect(func() -> void: stroke(side))
	row.add_child(b)
	_buttons.append(b)


func _unhandled_input(event: InputEvent) -> void:
	if done or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k := (event as InputEventKey).keycode
	if mode == "row":
		if k == KEY_LEFT or k == KEY_A:
			stroke(-1)
		elif k == KEY_RIGHT or k == KEY_D:
			stroke(1)
	elif k == KEY_SPACE or k == KEY_E:
		stroke(0)


## One tap. Row: a stroke on the other side than last time counts 1.0, the same side 0.6 (never punishes).
func stroke(side: int) -> void:
	if done:
		return
	var add := 1.0
	if mode == "row" and side == _last_side:
		add = 0.6
	_last_side = side
	count = minf(float(goal), count + add)
	if _bar != null:
		_bar.value = count
	var idx := 0 if side <= 0 else mini(1, _buttons.size() - 1)
	if idx < _buttons.size() and UI.has_method("bounce"):
		UI.bounce(_buttons[idx])
	stroked.emit(side, count / float(goal))
	if count >= float(goal) - 0.001:
		_finish()


## Freed early (scene change): hand the controls back to the player.
func _exit_tree() -> void:
	if done:
		return
	var player := GameState.get_player()
	if player != null and is_instance_valid(player) and player.has_method("set_controls_enabled"):
		player.call("set_controls_enabled", true, "boat_row")


func progress() -> float:
	return count / float(goal)


func _finish() -> void:
	done = true
	if _title != null:
		_title.text = "Harika!"
	for b in _buttons:
		b.disabled = true
	var player := GameState.get_player()
	if player != null and player.has_method("set_controls_enabled"):
		player.call("set_controls_enabled", true, "boat_row")
	finished.emit()
	queue_free()
