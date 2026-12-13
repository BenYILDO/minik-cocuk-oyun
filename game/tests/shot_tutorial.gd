extends SceneTree
## Windowed: godot --path . --resolution 1280x720 --script res://tests/shot_tutorial.gd -- --profile=tut <outdir> [touch]
var out := "user://tut"


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for x in a:
		if not x.begins_with("--") and x != "touch":
			out = x
	if a.has("touch"):
		OS.set_environment("MINIK_TOUCH", "1")
	OS.set_environment("MINIK_TUTORIAL", "1")
	DirAccess.make_dir_recursive_absolute(out)
	root.get_node("GameState").call("reset_game")
	root.add_child(load("res://scenes/main.tscn").instantiate())
	_run.call_deferred()


func shot(n: String) -> void:
	await create_timer(0.5).timeout
	root.get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("SHOT ", n)


func until(c: Callable) -> void:
	for i in 600:
		if c.call():
			return
		await process_frame


func _run() -> void:
	var gs := root.get_node("GameState")
	await create_timer(2.5).timeout
	root.get_node("UI").call("close_panels")
	var t := get_first_node_in_group("tutorial")
	var player := get_first_node_in_group("player") as Node3D
	await shot("1_walk")
	for i in 20:
		player.global_position += Vector3(0, 0, -1.5)
		await process_frame
	await until(func(): return str(t.call("current_step_id")) == "talk")
	var tg: Dictionary = t.call("get_target")
	player.global_position = tg["pos"] + Vector3(4, 0, 0)
	await shot("2_talk")
	gs.call("emit_event", "villager_talk", {"name": "x"})
	await until(func(): return str(t.call("current_step_id")) == "plant")
	await shot("3_plant")
	gs.call("emit_event", "plant", {"crop": "carrot"})
	await until(func(): return str(t.call("current_step_id")) == "water")
	await shot("4_water")
	gs.call("emit_event", "water", {})
	await until(func(): return str(t.call("current_step_id")) == "done")
	await create_timer(0.8).timeout
	await shot("5_done")
	gs.call("reset_game")
	quit()
