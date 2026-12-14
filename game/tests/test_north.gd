extends SceneTree
## End-to-end winter story with actual NPCs and the lighthouse interaction.
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	if not ok:
		failures += 1


func _run() -> void:
	var gs := root.get_node("GameState")
	var ui := root.get_node("UI")
	gs.reset_game()
	gs.set_data("current_map", "winter")
	gs.set_data("unlocked_maps", ["island", "autumn", "winter"])
	gs.set_flag("lighthouse_lit", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	var quests := get_first_node_in_group("quest_manager")
	var story := get_first_node_in_group("story")
	var world: Node = gs.get_world()
	var player: Node3D = gs.get_player()
	var light := world.find_child("Spot_lighthouse", true, false)
	light.interacted.emit(player)
	check(not world.is_lighthouse_lit(), "requires the key")
	player.global_position = Vector3(0, gs.ground_y(0,16) + 0.5, 16)
	for i in 40:
		await process_frame
	check(quests.get_tracker().get("id") == "m_w_findik", "square leads to Fındık")
	for id in ["findik", "nine"]:
		ui.close_panels()
		var found := false
		for v in get_nodes_in_group("villagers"):
			if v.data.get("id", "") == id:
				found = true
				player.global_position = v.global_position + Vector3(0,0,1)
				v.talk(player)
				break
		check(found, "met " + id)
		check(quests.get_tracker().get("id") == ("m_w_nine" if id == "findik" else "m_w_lighthouse"), "next goal after " + id)
	ui.close_panels()
	light.interacted.emit(player)
	check(world.is_lighthouse_lit() and gs.get_flag("lighthouse3_lit"), "north light shines")
	check(quests.get_tracker()["done"] and story.pieces().size() == 3, "route complete")
	var coins: int = gs.coins
	light.interacted.emit(player)
	check(gs.coins == coins, "no repeat reward")
	gs.load_game()
	check(gs.get_flag("lighthouse3_lit") and gs.get_flag("north_key"), "ending persists")
	gs.reset_game()
	quit(1 if failures else 0)
