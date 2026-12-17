extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1


func _run() -> void:
	var gs := root.get_node("GameState")
	var ui := root.get_node("UI")
	var data: GDScript = load("res://scripts/features/store/store_data.gd")
	var model: GDScript = load("res://scripts/features/boat/boat_model.gd")
	gs.reset_game()
	gs.set_flag("tutorial_done", true)
	gs.set_level("car_level", 5)
	gs.add_gems(3000, "test")
	root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(200)
	ui.close_panels()
	var store := get_first_node_in_group("store_feature")
	var companions := get_first_node_in_group("companions")
	var normal: ArrayMesh = model.boat(2, Color.WHITE)
	for id in data.ITEM_ORDER:
		var it: Dictionary = data.item(id)
		store.open_panel(it.tab)
		await _frames(3)
		var before: int = gs.gems
		var buy := ui.find_child("Buy_" + id, true, false)
		if buy == null:
			_check(false, id + " button missing")
			continue
		buy.pressed.emit()
		await _frames(4)
		if id == "pet_cat":
			ui._on_dialog_pressed("no")
			await _frames(3)
			_check(not data.owned(id) and gs.gems == before, "cancel")
			ui.find_child("Buy_" + id, true, false).pressed.emit()
			await _frames(4)
		ui._on_dialog_pressed("yes")
		await _frames(4)
		_check(data.owned(id) and gs.gems == before - it.price and (it.slot == "" or data.is_equipped(id)), id)
		if it.slot == "pet":
			_check(companions.pet_kind == id.trim_prefix("pet_"), "spawn " + id)
		ui.close_panels()
	var rainbow: ArrayMesh = model.boat(2, Color.WHITE)
	_check(rainbow != normal and rainbow.surface_get_array_len(0) > normal.surface_get_array_len(0), "rainbow sail geometry")
	gs.load_game()
	_check(data.premium().owned.size() == data.ITEM_ORDER.size(), "all saved")
	data.unequip("sail")
	_check(model.boat(2, Color.WHITE) == normal, "restore original sail")
	print("RESULT failures=", failures)
	quit(1 if failures else 0)
