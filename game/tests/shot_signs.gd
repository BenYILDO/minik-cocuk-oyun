extends SceneTree
## Sign + plot timer screenshots (NOT headless):
## Godot --path . --resolution 1280x720 --script res://tests/shot_signs.gd -- <out_dir>

var out_dir := "user://signs"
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


func _shot(name: String, pos: Vector3, look: Vector3, fov: float = 60.0, player_at: Variant = null) -> void:
	if player_at != null:
		var pl := get_first_node_in_group("player") as Node3D
		if pl != null:
			pl.global_position = player_at as Vector3
	cam.fov = fov
	cam.far = 800.0
	cam.global_position = pos
	cam.look_at(look, Vector3.UP)
	cam.make_current()
	for i in 8:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)


func _g(x: float, z: float, h: float) -> Vector3:
	return Vector3(x, gs.call("ground_y", x, z) + h, z)


func _run() -> void:
	await create_timer(0.3).timeout
	gs.call("reset_game")
	await create_timer(0.5).timeout
	root.get_node("UI").call("close_panels")
	for cl in root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	cam = Camera3D.new()
	root.add_child(cam)
	await create_timer(0.5).timeout
	# ---- shop signs (12 m, then angled)
	await _shot("seed_12m", _g(4, 9, 2.6), _g(16, 9, 3.0), 55.0)
	await _shot("seed_angle", _g(8, 18, 3.0), _g(16, 9, 3.0), 55.0)
	await _shot("market_12m", _g(4, -9, 2.6), _g(16, -9, 3.0), 55.0)
	await _shot("market_angle", _g(8, 0, 3.0), _g(16, -9, 3.0), 55.0)
	await _shot("dealer_12m", _g(-8, 0, 2.6), _g(-20, 0, 4.2), 55.0)
	await _shot("dealer_angle", _g(-10, 10, 3.5), _g(-20, 0, 4.2), 55.0)
	await _shot("pet_12m", _g(-6, -6, 2.6), _g(-6, -18, 3.0), 55.0)
	await _shot("pet_angle", _g(3, -8, 3.0), _g(-6, -18, 3.0), 55.0)
	# ---- field with plots in all states
	var farm: Node = main.find_child("Farm", true, false)
	var plots: Array = farm.get("plots")
	gs.call("add_item", "seed_carrot", 5)
	gs.call("add_item", "seed_corn", 5)
	gs.call("add_item", "seed_tomato", 5)
	plots[0].plant("carrot")
	plots[0].water()
	plots[0].fast_forward(5)
	plots[1].plant("corn")
	plots[1].water()
	plots[1].fast_forward(10)
	plots[2].plant("tomato")
	plots[3].plant("corn")
	plots[3].water()
	plots[3].fast_forward(40)
	plots[4].plant("carrot")
	plots[4].water()
	plots[4].fast_forward(40)
	await create_timer(0.8).timeout
	var fp := _g(34, 47, 0.0)
	await _shot("field", _g(34, 49.5, 4.0), _g(34, 40, 0.8), 60.0, fp)
	await _shot("field_far", _g(34, 57, 4.5), _g(34, 40, 0.8), 60.0, _g(34, 57, 0.0))
	await _shot("timer_close", (plots[0] as Node3D).global_position + Vector3(0.6, 2.2, 3.0), (plots[0] as Node3D).global_position + Vector3(0, 1.7, 0), 50.0, fp)
	await _shot("timer_water_close", (plots[3] as Node3D).global_position + Vector3(0.6, 2.2, 3.0), (plots[3] as Node3D).global_position + Vector3(0, 1.7, 0), 50.0, fp)
	await _shot("timer_ripe_close", (plots[4] as Node3D).global_position + Vector3(0.6, 2.2, 3.0), (plots[4] as Node3D).global_position + Vector3(0, 1.7, 0), 50.0, fp)
	# ---- locked plots (terraces)
	var p6 := (plots[6] as Node3D).global_position
	var p7 := (plots[7] as Node3D).global_position
	var mid := (p6 + p7) * 0.5
	await _shot("locked_near", mid + Vector3(-3, 3.0, 7.0), mid + Vector3(0, 1.0, 0), 62.0, mid + Vector3(-3, 0, 7))
	await _shot("locked_far", mid + Vector3(-6, 5.0, 14.0), mid + Vector3(0, 1.0, 0), 62.0, mid + Vector3(-6, 0, 14))
	print("RESULT SHOTS DONE")
	quit()
