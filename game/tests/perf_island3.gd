extends SceneTree
## Non-headless perf probe for island 3 ("winter"):
##   MINIK_QUALITY=low Godot --path . --resolution 1280x720 --script res://tests/perf_island3.gd -- --profile=perf3
## Walks the player to 4 spots (arrival, cafe square, lake, sled hill), measures draw calls + primitives of the
## frame after settling and prints PERFSPOT lines. Low-quality budget (docs/HIKAYE.md 4.7): < 300 draws, < 50k prims.
const SPOTS: Array = [Vector3(0, 0, 38), Vector3(0, 0, 24), Vector3(22, 0, -2), Vector3(0, 0, -10)]
const MAX_DRAWS := 300
const MAX_PRIMS := 50000

var failed := false


func _initialize() -> void:
	var gs := root.get_node("GameState")
	gs.reset_game()
	gs.set_data("current_map", "winter")
	gs.set_data("unlocked_maps", ["autumn", "winter"])
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _run() -> void:
	await create_timer(2.0).timeout
	var gs := root.get_node("GameState")
	var worst_d := 0
	var worst_p := 0
	for s in SPOTS:
		root.get_node("UI").call("close_panels")
		var pl := root.get_tree().get_first_node_in_group("player") as Node3D
		var p: Vector3 = s
		p.y = gs.ground_y(p.x, p.z) + 1.0
		pl.call("teleport", p)
		await create_timer(2.0).timeout
		var d := 0
		var pr := 0
		var fps_sum := 0.0
		for i in 30:
			await process_frame
			d = maxi(d, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			pr = maxi(pr, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			fps_sum += Engine.get_frames_per_second()
		worst_d = maxi(worst_d, d)
		worst_p = maxi(worst_p, pr)
		print("PERFSPOT %s draws=%d prims=%d fps=%.0f quality=%s" % [str(s), d, pr, fps_sum / 30.0, str(root.get_node("Quality").get("tier"))])
	var low: bool = int(root.get_node("Quality").get("tier")) == 0
	if low and (worst_d >= MAX_DRAWS or worst_p >= MAX_PRIMS):
		failed = true
	print("PERF3 worst draws=%d prims=%d (budget %d / %d on low) low=%s" % [worst_d, worst_p, MAX_DRAWS, MAX_PRIMS, low])
	print("RESULT ", "FAIL" if failed else "OK")
	quit(1 if failed else 0)
