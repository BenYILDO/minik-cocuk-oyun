extends SceneTree
## Non-headless: Godot --path . --resolution 1280x720 --script res://tests/shot_animals.gd -- <out_dir> [site]
## Screenshots of the barn area on island 2 (day). `site` = only the unbought plot.

var out_dir := "res://../screenshots/gece"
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
	gs.add_coins(30000, "test")
	an.call("build_barn")
	for t in ["chicken", "chicken", "chicken", "sheep", "cow"]:
		an.call("buy_animal", t)
	await create_timer(1.0).timeout
	# her hayvanı dondur, yüzü +Z'ye çevir; yandan ve önden çek
	var shown := {}
	for a in an.get("animals"):
		var ty := str(a.get("type"))
		if shown.has(ty):
			continue
		shown[ty] = true
		(a as Node3D).set_process(false)
		(a as Node3D).rotation.y = 0.0
		for lg in (a.get("_legs") as Array):
			(lg as Node3D).rotation.x = 0.0
		var p: Vector3 = (a as Node3D).global_position
		var h := 0.5 if ty == "chicken" else (0.8 if ty == "sheep" else 1.0)
		var d := 1.9 if ty == "chicken" else (3.2 if ty == "sheep" else 4.0)
		await _shot("%s_yan" % ty, p + Vector3(d, h, 0.0), p + Vector3(0, h * 0.9, 0), 40.0)
		await _shot("%s_on" % ty, p + Vector3(0.5 * d, h * 1.1, d), p + Vector3(0, h * 0.9, 0), 40.0)
		await _shot("%s_arka" % ty, p + Vector3(-0.8 * d, h * 1.2, -d), p + Vector3(0, h * 0.9, 0), 40.0)
	var barn: Node3D = an.get("barn_root").get_node("Barn")
	var roof: Node3D = barn.get_node("Roof")
	await _shot("ahir_dis_on", barn.to_global(Vector3(-5.0, 2.6, 11.0)), barn.to_global(Vector3(0, 2.2, 0)), 55.0)
	await _shot("ahir_dis_yan", barn.to_global(Vector3(13.0, 4.5, 6.0)), barn.to_global(Vector3(0, 2.2, 0)), 55.0)
	roof.visible = false
	for lv in range(1, 6):
		if lv > 1:
			an.call("upgrade_barn")
			await create_timer(0.3).timeout
			roof.visible = false
		await _shot("ahir_ici_sv%d_a" % lv, barn.to_global(Vector3(2.9, 3.3, 2.9)), barn.to_global(Vector3(-0.8, 0.4, -1.4)), 80.0)
		if lv == 1 or lv == 5:
			await _shot("ahir_ici_sv%d_b" % lv, barn.to_global(Vector3(0.0, 1.8, 2.95)), barn.to_global(Vector3(0, 1.0, -2.5)), 75.0)
	roof.visible = true
	await _shot("ahir_dis_sv5", barn.to_global(Vector3(-6.0, 3.0, 12.0)), barn.to_global(Vector3(0, 3.0, 0)), 55.0)
	quit()
