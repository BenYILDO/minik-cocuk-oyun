extends SceneTree
## Non-headless: Godot --path . --resolution 1280x720 --script res://tests/shot_island3.gd -- <out_dir>
## Island 3 "Kartopu Adası": top-down (orthographic) + a few eye-level views + the game camera at the spawn.

const VIEWS: Array = [
	["ada3_rig_spawn", null, null],
	["ada3_square", Vector3(0, 7, 40), Vector3(0, 2, 14)],
	["ada3_lake", Vector3(14, 8, 6), Vector3(32, 0, -4)],
	["ada3_sled", Vector3(8, 6, 0), Vector3(0, 6, -30)],
	["ada3_cape", Vector3(-18, 9, -20), Vector3(-36, 4, -38)],
	["ada3_forest", Vector3(-10, 5, 8), Vector3(-26, 2, -10)],
]


func _initialize() -> void:
	var out_dir := "user://island3"
	for s in OS.get_cmdline_user_args():
		if not s.begins_with("--"):
			out_dir = s
	DirAccess.make_dir_recursive_absolute(out_dir)
	var gs := root.get_node("GameState")
	gs.reset_game()
	gs.set_data("current_map", "winter")
	gs.set_data("unlocked_maps", ["autumn", "winter"])
	gs.set_data("day_hour", 12.0)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred(main, out_dir)


func _shot(out_dir: String, nm: String) -> void:
	for i in 8:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(nm + ".png"))
	print("SHOT ", nm)


func _run(main: Node, out_dir: String) -> void:
	for i in 600:
		if bool(main.get("loaded")):
			break
		await process_frame
	await create_timer(1.0).timeout
	root.get_node("UI").call("close_panels")
	var dn := main.find_child("DayNight", true, false)
	if dn != null and dn.has_method("set_hour"):
		dn.call("set_hour", 11.5)
	await create_timer(0.5).timeout
	await _shot(out_dir, "ada3_rig_spawn")
	for cl in root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.far = 600.0
	root.add_child(cam)
	cam.make_current()
	for v in VIEWS:
		if v[1] == null:
			continue
		cam.global_position = v[1]
		cam.look_at(v[2], Vector3.UP)
		await _shot(out_dir, v[0])
	var we := main.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we != null:
		we.environment.fog_enabled = false
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 120.0
	cam.global_position = Vector3(0, 200, 0)
	cam.look_at(Vector3(0, 0, 0), Vector3(0, 0, -1))
	await _shot(out_dir, "ada3_top")
	quit()
