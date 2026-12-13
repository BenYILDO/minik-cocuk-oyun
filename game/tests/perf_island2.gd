extends SceneTree
## Non-headless perf probe: MINIK_QUALITY=low Godot --path . --resolution 1280x720 --script res://tests/perf_island2.gd -- --profile=perf
## Walks the player to a few spots on island 2 and prints the PERF lines (Quality prints every 5 s in debug).
const SPOTS: Array = [Vector3(0, 0, 30), Vector3(-20, 0, 50), Vector3(39, 0, 12), Vector3(0, 0, 8)]

func _initialize() -> void:
	var gs := root.get_node("GameState")
	gs.reset_game()
	gs.set_data("current_map", "autumn")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _run() -> void:
	await create_timer(2.0).timeout
	for s in SPOTS:
		var pl := root.get_tree().get_first_node_in_group("player") as Node3D
		var p: Vector3 = s
		p.y = root.get_node("GameState").ground_y(p.x, p.z) + 1.0
		pl.call("teleport", p)
		print("PERFSPOT ", s)
		await create_timer(6.5).timeout
	quit()
