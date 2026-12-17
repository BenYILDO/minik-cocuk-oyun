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
	gs.set_level("house_level", 2)
	gs.set_level("barn_level",1)
	gs.set_data("boat",{"level":2,"built":true,"launched":true})
	gs.add_gems(3000, "test")
	root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(200)
	ui.close_panels()
	var store := get_first_node_in_group("store_feature")
	var companions := get_first_node_in_group("companions")
	var normal: ArrayMesh = model.boat(2, Color.WHITE)
	var player := gs.get_player() as CharacterBody3D
	var field: Array = get_first_node_in_group("farm").all_plots()
	var plot: Node3D = field[0]
	var plain_speed := await _walk(player, gs)
	ui.toast("+3 Havuç", Color.GOLD)
	await _frames(28)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../build/toast-carrot.png")
	for id in data.ITEM_ORDER:
		gs.set_data("current_map","autumn" if id in ["golden_rod","golden_bucket","barn_slot"] else "island")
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
		if id == "pet_cat":
			player.teleport(plot.global_position + Vector3.UP * 0.2)
			plot.data = {"crop":"carrot", "w":1, "t":gs.now() - 90, "starter":true}
			plot.refresh()
			var carrots: int = gs.get_count("crop_carrot")
			companions._collect_t = 9.8
			await _frames(30)
			_check(gs.get_count("crop_carrot") == carrots + 3 and plot.get_state() == "empty", "auto harvest into bag after timer")
		elif id == "pet_rabbit":
			var start: float = gs.now()
			plot.data = {"crop":"carrot", "w":1, "t":start}
			plot.refresh()
			await _frames(70)
			_check(float(plot.data.t) < start - 0.09, "rabbit speeds actual nearby plot on timer")
		elif id == "pet_pony":
			var speed := await _walk(player, gs)
			_check(plain_speed > 0 and absf(speed - 1.15 * plain_speed) < 0.02, "walk speed %.3f -> %.3f" % [plain_speed, speed])
	var rainbow: ArrayMesh = model.boat(2, Color.WHITE)
	_check(rainbow != normal and rainbow.surface_get_array_len(0) > normal.surface_get_array_len(0), "rainbow sail geometry")
	gs.load_game()
	_check(data.premium().owned.size() == data.ITEM_ORDER.size(), "all saved")
	data.unequip("sail")
	_check(model.boat(2, Color.WHITE) == normal, "restore original sail")
	print("RESULT failures=", failures)
	quit(1 if failures else 0)


func _walk(player: CharacterBody3D, gs: Node) -> float:
	player.teleport(Vector3(-4, gs.ground_y(-4, 6) + 0.15, 6))
	await _frames(12)
	Input.action_press("move_right")
	for i in 25:
		await physics_frame
	Input.action_release("move_right")
	return Vector2(player.velocity.x, player.velocity.z).length()
