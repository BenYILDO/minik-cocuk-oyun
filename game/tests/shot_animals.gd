extends SceneTree
## Non-headless: Godot --path . --resolution 1280x720 --script res://tests/shot_animals.gd -- <out_dir> [site]
## Screenshots of the barn area on island 2 (day). `site` = only the unbought plot.

var out_dir := "user://animals"
var gs: Node
var main: Node
var cam: Camera3D
var an: Node
var site_only := false


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0 and not a[0].begins_with("--"):
		out_dir = a[0]
	site_only = a.has("site")
	DirAccess.make_dir_recursive_absolute(out_dir)
	gs = root.get_node("GameState")
	gs.reset_game()
	gs.set_data("current_map", "autumn")
	gs.set_data("day_hour", 12.0)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _shot(nm: String, pos: Vector3, look: Vector3, fov: float = 60.0) -> void:
	cam.fov = fov
	cam.global_position = pos
	cam.look_at(look, Vector3.UP)
	cam.make_current()
	for i in 4:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(nm + ".png"))
	print("SHOT ", nm)


func _run() -> void:
	await create_timer(0.5).timeout
	root.get_node("UI").call("close_panels")
	for cl in root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	var dn := main.find_child("DayNight", true, false)
	if dn != null and dn.has_method("set_hour"):
		dn.call("set_hour", 12.0)
	cam = Camera3D.new()
	cam.far = 500.0
	root.add_child(cam)
	an = main.find_child("Animals", true, false)
	if site_only:
		await _shot("01_site", Vector3(30, 5.0, 12), Vector3(39, 1.5, 1), 60.0)
		await _shot("01b_site_close", Vector3(37, 2.6, 10), Vector3(40, 1.5, 3), 55.0)
		quit()
		return
	gs.add_coins(3000, "test")
	an.call("build_barn")
	for t in ["chicken", "chicken", "chicken", "sheep", "cow"]:
		an.call("buy_animal", t)
	await create_timer(1.2).timeout
	await _shot("02_overview", Vector3(24, 9.0, 24), Vector3(39, 1.0, 8), 62.0)
	await _shot("03_barn_front", Vector3(34, 3.2, 12), Vector3(39, 2.2, 1), 58.0)
	await _shot("04_from_farm", Vector3(14, 3.0, 12), Vector3(36, 1.2, 8), 62.0)
	# feed everything, make some ready
	gs.add_item("animal_feed", 10)
	an.call("feed_all")
	var i := 0
	for a in an.get("animals"):
		if i % 2 == 0:
			(a.get("data") as Dictionary)["ready_at"] = gs.now() - 1.0
		i += 1
	an.call("refresh_all")
	await create_timer(1.0).timeout
	var cow: Node3D = null
	var sheep: Node3D = null
	var chick: Node3D = null
	for a in an.get("animals"):
		match str(a.get("type")):
			"cow": cow = a
			"sheep": sheep = a
			_: chick = a
	await _shot("05_pasture_closer", Vector3(46.5, 5.0, 24.5), Vector3(39, 0.8, 14), 60.0)
	var cp := cow.global_position
	await _shot("06_cow", cp + Vector3(2.4, 1.5, 2.8), cp + Vector3(0, 1.0, 0), 50.0)
	var sp := sheep.global_position
	await _shot("07_sheep", sp + Vector3(1.6, 1.1, 2.0), sp + Vector3(0, 0.7, 0), 50.0)
	var chp := chick.global_position
	await _shot("08_chicken", chp + Vector3(0.9, 0.8, 1.2), chp + Vector3(0, 0.3, 0), 50.0)
	an.call("pet_animal", cow)
	await create_timer(0.35).timeout
	cp = cow.global_position
	await _shot("09_pet_hearts", cp + Vector3(2.8, 1.8, 3.0), cp + Vector3(0, 1.3, 0), 55.0)
	quit()
