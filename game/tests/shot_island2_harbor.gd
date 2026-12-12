extends SceneTree
## Non-headless: Godot --path . --resolution 1280x720 --script res://tests/shot_island2_harbor.gd -- <out_dir> [night]
## Screenshots of the island-2 harbor (UI hidden for world shots, then the fishing UI with the game camera).

var out_dir := "user://harbor"
var gs: Node
var main: Node
var cam: Camera3D
var h: Node
var night := false


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for s in a:
		if s == "night":
			night = true
		elif not s.begins_with("--"):
			out_dir = s
	DirAccess.make_dir_recursive_absolute(out_dir)
	gs = root.get_node("GameState")
	gs.reset_game()
	gs.set_data("current_map", "autumn")
	gs.set_data("day_hour", 22.0 if night else 12.0)
	var hd := {"stars": 9, "rod": 2}
	gs.set_data("harbor", hd)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _shot(nm: String, pos: Vector3, look: Vector3, fov: float = 60.0) -> void:
	cam.fov = fov
	cam.global_position = pos
	cam.look_at(look, Vector3.UP)
	cam.make_current()
	for i in 5:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(nm + ".png"))
	print("SHOT ", nm)


func _run() -> void:
	await create_timer(1.0).timeout
	h = main.find_child("Harbor", true, false)
	root.get_node("UI").call("close_panels")
	gs.add_coins(500, "test")
	for f in ["hamsi", "hamsi", "sardalya", "levrek", "cipura"]:
		h.call("add_catch", f, "pier")
	h.call("poll_ships")
	await create_timer(5.0).timeout   # ships sail in
	var dn := main.find_child("DayNight", true, false)
	if dn != null and dn.has_method("set_hour"):
		dn.call("set_hour", 22.0 if night else 12.0)
	# fishing UI first (game camera)
	root.get_node("UI").call("close_panels")
	for n in root.find_children("Celebrate", "Control", true, false):
		n.queue_free()
	h.call("start_fishing", 0)
	h.call("_on_action")
	await create_timer(1.0).timeout
	h.get("session").timer = 0.0
	await create_timer(0.6).timeout
	var pre := "n_" if night else ""
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(pre + "04_fishing_bite.png"))
	print("SHOT fishing_bite")
	h.call("_on_action")
	h.call("_on_action")
	h.call("_on_action")
	await create_timer(0.7).timeout
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(pre + "05_fishing_caught.png"))
	print("SHOT fishing_caught")
	h.call("stop_fishing")
	for cl in root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	cam = Camera3D.new()
	cam.far = 500.0
	root.add_child(cam)
	await _shot(pre + "01_overview", Vector3(-4, 22, 30), Vector3(-26, 0, 56), 66.0)
	await _shot(pre + "02_quay_ship", Vector3(-16, 5.5, 44), Vector3(-26, 1.5, 62), 62.0)
	await _shot(pre + "03_lighthouse", Vector3(-36, 6, 52), Vector3(-48, 6, 41), 62.0)
	var hp: Vector2 = h.get("hall_pos")
	var sp: Vector2 = h.get("smoke_pos")
	await _shot(pre + "06_market", Vector3(hp.x + 1, 3.0, hp.y + 9), Vector3(hp.x, 1.5, hp.y), 62.0)
	await _shot(pre + "07_hall_side", Vector3(hp.x + 9, 3.5, hp.y + 6), Vector3(hp.x, 1.5, hp.y), 62.0)
	await _shot(pre + "08_smokehouse", Vector3(sp.x + 1, 3.0, sp.y + 8), Vector3(sp.x, 1.5, sp.y), 62.0)
	quit()
