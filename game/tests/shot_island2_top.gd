extends SceneTree
## Non-headless: Godot --path . --resolution 1280x720 --script res://tests/shot_island2_top.gd -- <out_dir> [name]
## Top-down (orthographic) screenshot of island 2 (clouds + UI hidden) for layout planning.

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var out_dir := "user://island2"
	var nm := "ada2_top"
	for s in a:
		if not s.begins_with("--"):
			if out_dir == "user://island2":
				out_dir = s
			else:
				nm = s
	DirAccess.make_dir_recursive_absolute(out_dir)
	var gs := root.get_node("GameState")
	gs.reset_game()
	gs.set_data("current_map", "autumn")
	gs.set_data("day_hour", 12.0)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred(main, out_dir, nm)


func _run(main: Node, out_dir: String, nm: String) -> void:
	await create_timer(1.0).timeout
	root.get_node("UI").call("close_panels")
	for cl in root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	var cl2 := main.find_child("Clouds", true, false)
	if cl2 != null:
		cl2.visible = false
	var dn := main.find_child("DayNight", true, false)
	if dn != null and dn.has_method("set_hour"):
		dn.call("set_hour", 12.0)
	var we := main.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we != null:
		we.environment.fog_enabled = false
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 150.0
	cam.far = 800.0
	root.add_child(cam)
	cam.global_position = Vector3(0, 200, 0)
	cam.look_at(Vector3(0, 0, 0), Vector3(0, 0, -1))
	cam.make_current()
	for i in 6:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(nm + ".png"))
	print("SHOT ", nm)
	quit()
