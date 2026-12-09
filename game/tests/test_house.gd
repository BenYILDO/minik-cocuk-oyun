extends SceneTree
## Headless: --headless --path . --script res://tests/test_house.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gs := root.get_node("/root/GameState")
	gs.reset_game()
	gs.add_coins(5000, "test")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	var house := get_first_node_in_group("house")
	if house == null:
		push_error("TEST: house node not found")
		quit(1)
		return
	house.build_time = 0.05
	for i in 5:
		var ok: bool = house.upgrade_house()
		print("upgrade ", i + 1, " ok=", ok)
		await create_timer(1.2).timeout
	print("house_level=", gs.get_level("house_level"), " unlocked_maps=", gs.get_data("unlocked_maps", []), " coins=", gs.coins)
	# autumn map
	gs.set_data("current_map", "autumn")
	main.queue_free()
	await create_timer(0.2).timeout
	var main2: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main2)
	await create_timer(0.8).timeout
	var w := get_first_node_in_group("world")
	print("autumn world=", w, " h(0,12)=", w.get_height_at(0, 12), " spawn=", main2.find_child("PlayerSpawn", true, false).global_position)
	print("boat spot=", main2.find_child("BoatSpot", true, false) != null, " travel=", main2.find_child("Travel", true, false) != null)
	gs.set_data("current_map", "island")
	gs.reset_game()
	quit(0)
