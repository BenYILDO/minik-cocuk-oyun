extends Control
## Short, dismissible spotlight tour. The game stays paused until the last card closes.
var pages: Array
var index := 0
var paused_before := false
var card: Control
var title: Label
var body: Label
var next: Button
var hole := Rect2()
var map_direction := Vector2.ZERO


func begin(owner_node: Node, steps: Array) -> void:
	var layer := CanvasLayer.new()
	layer.name = "HelpTour"
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	owner_node.add_child(layer)
	layer.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	paused_before = get_tree().paused
	get_tree().paused = true
	pages = steps
	card = UI.make_card(Color(1, 0.98, 0.9), UI.COL_ORANGE)
	add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)
	title = UI.make_label("", 32, UI.COL_INK, true)
	box.add_child(title)
	body = UI.make_label("", 26, UI.COL_INK)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(body)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	if pages.size() > 1:
		var skip := UI.make_button("Geç", UI.COL_BLUE, Vector2(125, 64), 24)
		skip.pressed.connect(_close)
		row.add_child(skip)
	next = UI.make_button("", UI.COL_GREEN, Vector2(210, 64), 26)
	next.pressed.connect(_advance)
	row.add_child(next)
	_show_page()


func _advance() -> void:
	index += 1
	if index == pages.size():
		_close()
	else:
		_show_page()


func _close() -> void:
	set_process(false)
	get_tree().paused = paused_before
	get_parent().queue_free()


func _show_page() -> void:
	title.text = str(pages[index][1])
	body.text = str(pages[index][2])
	next.text = "Tamam" if index == pages.size() - 1 else "Devam   %d/%d" % [index + 1, pages.size()]
	_process(0)


func _process(_delta: float) -> void:
	var target: Variant = pages[index][0]
	if not is_instance_valid(target):
		_close()
		return
	if target is Node3D:
		var cam := get_viewport().get_camera_3d()
		var delta_pos: Vector3 = target.global_position - GameState.get_player().global_position
		var pt := cam.unproject_position(target.global_position + Vector3.UP)
		if not cam.is_position_in_frustum(target.global_position + Vector3.UP) or not Rect2(Vector2.ZERO, size).grow(-66).has_point(pt):
			var local := cam.global_basis.inverse() * delta_pos
			map_direction = Vector2(local.x, -local.y).normalized()
			pt = Vector2(size.x * 0.5, size.y * 0.28)
		hole = Rect2(pt - Vector2(65, 65), Vector2(130, 130))
	else:
		hole = target.get_global_rect().grow(7)
	hole = hole.intersection(Rect2(Vector2.ZERO, size))
	card.size = Vector2(minf(610, size.x - 50), 0)
	var x := (size.x - card.size.x) * 0.5
	var y := size.y - card.size.y - UI.safe_insets.w - 36
	if hole.get_center().y > size.y * 0.5:
		y = UI.safe_insets.y + 30
	card.position = Vector2(x, y)
	queue_redraw()


func _draw() -> void:
	var shade := Color(0, 0, 0, 0.76)
	draw_rect(Rect2(0, 0, size.x, hole.position.y), shade)
	draw_rect(Rect2(0, hole.end.y, size.x, size.y - hole.end.y), shade)
	draw_rect(Rect2(0, hole.position.y, hole.position.x, hole.size.y), shade)
	draw_rect(Rect2(hole.end.x, hole.position.y, size.x - hole.end.x, hole.size.y), shade)
	draw_rect(hole, UI.COL_GOLD, false, 5)
	if map_direction != Vector2.ZERO:
		var center := hole.get_center()
		draw_rect(hole, Color("204762"))
		draw_dashed_line(center - map_direction * 32, center + map_direction * 32, UI.COL_GOLD, 4, 6)
		draw_circle(center - map_direction * 32, 10, Color.WHITE)
		draw_texture_rect(preload("res://scripts/core/icons.gd").tex("water"), Rect2(center + map_direction * 32 - Vector2(20, 20), Vector2(40, 40)), false)
		body.text = "Beyaz nokta sensin. Damla çeşmenin yönünü gösteriyor. Çeşmeye yaklaş ve doldur düğmesine dokun. Su bitince sarı yolu izle."
