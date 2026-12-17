extends SceneTree
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gs := root.get_node("GameState")
	for map in ["island", "autumn"]:
		gs.reset_game()
		gs.set_data("current_map", map)
		var scene: Node = load("res://scenes/main.tscn").instantiate()
		root.add_child(scene)
		for i in 8:
			await physics_frame
		var farm := get_first_node_in_group("farm")
		var pl: CharacterBody3D = gs.get_player()
		for id in ["SeedShop", "Market"]:
			var stall: Node3D = farm.get_node(id)
			pl.global_position = stall.to_global(Vector3(0, 0.15, 2.8))
			var motion := -stall.global_basis.z * 4.0
			var hit := KinematicCollision3D.new()
			var blocked := pl.test_move(pl.global_transform, motion, hit)
			var ok := blocked and stall.is_ancestor_of(hit.get_collider()) and hit.get_travel().length() > 0.4
			print("PASS " if ok else "FAIL ", map, " ", id, " approach ", hit.get_travel() if blocked else motion)
			if not ok:
				failures += 1
		scene.free()
		await process_frame
	gs.reset_game()
	quit(failures)
