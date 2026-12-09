extends SceneTree
## Not headless: godot --path . --resolution 1280x720 --script res://tests/shot_house_interior.gd -- <out_dir>

var out_dir := "user://shots"
var gs: Node
var house: Node3D
var player: Node3D
var cam: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String, keep_ui: bool = false) -> void:
	if not keep_ui:
		root.get_node("/root/UI").call("close_panels")
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)


func _cam_at(local_pos: Vector3, look_local: Vector3) -> void:
	cam.global_position = house.to_global(local_pos)
	cam.look_at(house.to_global(look_local))
	cam.make_current()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	gs = root.get_node("/root/GameState")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	gs.reset_game()
	gs.add_coins(5000, "test")
	await create_timer(0.5).timeout
	root.get_node("/root/UI").call("close_panels")
	house = get_first_node_in_group("house")
	player = get_first_node_in_group("player")
	cam = Camera3D.new()
	cam.fov = 70
	root.add_child(cam)
	var fake := Node.new()
	fake.set_script(load("res://tests/fake_plot.gd"))
	fake.add_to_group("farm_plot")
	root.add_child(fake)
	gs.set_level("house_level", 3)
	house.show_level(3)
	house.buy_furniture("table")
	house.call("open_furniture_shop")
	await create_timer(0.6).timeout
	await _shot("furniture_shop_top", true)
	var sc: ScrollContainer = root.get_node("/root/UI").get("_scroll")
	sc.scroll_vertical = 700
	await create_timer(0.3).timeout
	await _shot("furniture_shop_locked", true)
	root.get_node("/root/UI").call("close_panels")
	for id in ["table", "rug", "plant", "picture", "shelf", "toybox", "fridge", "tv"]:
		house.buy_furniture(id)
	await create_timer(1.0).timeout
	# real indoor camera (player inside)
	player.call("teleport", house.to_global(Vector3(-1.6, 0.5, 0.2)))
	await create_timer(2.0).timeout
	await _shot("interior_l3_rigcam")
	# corner cams
	house.call("_set_inside", true)
	cam.fov = 80
	_cam_at(Vector3(-3.0, 2.6, 3.0), Vector3(1.0, 0.7, -1.2))
	await _shot("interior_l3_corner_a")
	_cam_at(Vector3(3.0, 2.6, -2.9), Vector3(-1.5, 0.7, 1.2))
	await _shot("interior_l3_corner_b")
	# shop
	var ui := root.get_node("/root/UI")
	# level 5
	gs.set_level("house_level", 5)
	house.show_level(5)
	house.buy_furniture("piano")
	house.call("_set_inside", true)
	await create_timer(0.8).timeout
	_cam_at(Vector3(-2.6, 2.2, 0.5), Vector3(1.5, 1.6, 2.7))
	await _shot("interior_l5_stairs")
	_cam_at(Vector3(-3.0, 2.8, -2.8), Vector3(1.5, 1.2, 1.5))
	await _shot("interior_l5_corner")
	house.call("_set_inside", false)
	cam.fov = 60
	_cam_at(Vector3(-9.0, 7.0, 10.0), Vector3(0, 3, 0))
	await _shot("house_l5_outside")
	# piano
	player.call("teleport", house.to_global(Vector3(1.0, 0.5, 1.4)))
	await create_timer(1.5).timeout
	var pc := get_first_node_in_group("player").get_viewport().get_camera_3d()
	var rig_cam: Camera3D = null
	for c in root.find_children("*", "Camera3D", true, false):
		if c != cam:
			rig_cam = c
	if rig_cam != null:
		rig_cam.make_current()
	house.play_piano(player)
	house.call("_set_inside", true)
	cam.fov = 70
	_cam_at(Vector3(-0.2, 2.3, 0.0), Vector3(2.8, 1.0, 1.5))
	await create_timer(0.5).timeout
	var pp: Node = house.get("_piano_panel")
	pp.call("press_key", 0)
	await create_timer(0.15).timeout
	pp.call("press_key", 2)
	await create_timer(0.15).timeout
	pp.call("press_key", 4)
	await create_timer(0.3).timeout
	await _shot("piano_panel")
	pp.call("close_panel")
	await create_timer(0.5).timeout
	# tv
	house.activity_time = 4.0
	house.watch_tv(player)
	await create_timer(1.5).timeout
	await _shot("tv_activity")
	await create_timer(3.5).timeout
	# sleep
	house.start_sleep()
	await create_timer(2.6).timeout
	await _shot("sleep_night")
	await create_timer(1.5).timeout
	await _shot("sleep_dawn")
	await create_timer(1.6).timeout
	await _shot("sleep_morning_summary")
	await create_timer(4.0).timeout
	quit(0)
