extends SceneTree
## Layout screenshots (NOT headless):
## Godot --path . --resolution 1280x720 --script res://tests/shot_layout.gd -- <out_dir>

var out_dir := "user://layout"
var gs: Node
var main: Node
var cam: Camera3D


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out_dir = a[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	gs = root.get_node("GameState")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _shot(name: String, pos: Vector3, look: Vector3, fov: float = 60.0, ortho: float = 0.0) -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL if ortho > 0.0 else Camera3D.PROJECTION_PERSPECTIVE
	if ortho > 0.0:
		cam.size = ortho
	cam.fov = fov
	cam.far = 800.0
	cam.global_position = pos
	var up := Vector3.UP
	if absf(look.x - pos.x) < 0.01 and absf(look.z - pos.z) < 0.01:
		up = Vector3(0, 0, -1)
	cam.look_at(look, up)
	cam.make_current()
	await process_frame
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)


func _run() -> void:
	await create_timer(0.3).timeout
	gs.call("reset_game")
	await create_timer(0.5).timeout
	var ui := root.get_node("UI")
	ui.call("close_panels")
	for cl in root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	cam = Camera3D.new()
	root.add_child(cam)
	var we := main.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we != null:
		we.environment.fog_enabled = false
	await create_timer(0.5).timeout
	await _shot("01_overview", Vector3(0, 220, 0), Vector3(0, 0, 0), 50.0, 235.0)
	await _shot("02_square_angled", Vector3(0, 24, 30), Vector3(0, 1, -3), 78.0)
	await _shot("02b_square_ne", Vector3(-26, 22, -30), Vector3(4, 1, 4), 70.0)
	await _shot("02c_square_sw", Vector3(30, 20, 26), Vector3(-4, 1, -4), 70.0)
	await _shot("02d_dealer", Vector3(-6, 4.5, 6), Vector3(-20, 2, 0), 62.0)
	await _shot("02e_petshop", Vector3(-2, 4.5, -4), Vector3(-6, 2.5, -18), 62.0)
	await _shot("02f_market_seed", Vector3(4, 5, 0), Vector3(16, 1.8, 0), 70.0)
	await _shot("03_street", Vector3(22, 6, 4), Vector3(56, 2, -2), 66.0)
	await _shot("03b_street_west", Vector3(80, 7, 4), Vector3(40, 2, -2), 66.0)
	await _shot("04_farm", Vector3(22, 10, 56), Vector3(36, 0, 40), 66.0)
	await _shot("05_terraces", Vector3(34, 11, -26), Vector3(50, 4, -44), 66.0)
	await _shot("05b_hill", Vector3(40, 20, -20), Vector3(62, 6, -58), 60.0)
	await _shot("06_lot", Vector3(60, 5.5, 3), Vector3(66, 0, 16), 62.0)
	await _shot("06b_lot_top", Vector3(66, 24, 16), Vector3(66, 0, 16), 50.0)
	await _shot("07_playground", Vector3(70, 9, -2), Vector3(76, 0, -16), 62.0)
	await _shot("08_pier", Vector3(-58, 12, 48), Vector3(-80, 0, 70), 64.0)
	await _shot("08b_bridge_pond", Vector3(-14, 12, 14), Vector3(-10, 0, 36), 64.0)
	print("RESULT SHOTS DONE")
	quit()
