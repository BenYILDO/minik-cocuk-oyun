extends SceneTree
#

var out_dir := "user://shots"
var gs: Node
var car: Node
var cam: Camera3D
var frame := 0

func _shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)

func _look(level: int, from: Vector3) -> void:
	gs.set_level("car_level", level)
	car.vehicle.set_level(level)
	car._refresh_owned()
	var c: Vector3 = car.vehicle.global_position + Vector3(0, 0.8, 0)
	cam.global_position = c + from
	cam.look_at(c)

func _process(_d: float) -> bool:
	frame += 1
	if frame == 20 and get_first_node_in_group("car_feature") == null:
		frame = 19      # dünya henüz yüklenmedi: araba özelliği gelene kadar bekle
		return false
	if frame > 5 and root.get_node("UI").is_panel_open(): root.get_node("UI").close_panels()
	if frame == 1:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0 and not args[0].begins_with("--"):
			out_dir = args[0]
		DirAccess.make_dir_recursive_absolute(out_dir)
		gs = root.get_node("GameState")
		gs.reset_game()
		gs.add_coins(3000, "test")
		root.add_child(load("res://scenes/main.tscn").instantiate())
	elif frame == 20:
		car = get_first_node_in_group("car_feature")
		car.on_shop_select("buy")
		root.get_node("UI").close_panels()
		cam = Camera3D.new()
		root.add_child(cam)
		cam.make_current()
		_look(1, Vector3(4.5, 1.8, -4.5))
	elif frame == 50: _shot("level1")
	elif frame == 51: _look(3, Vector3(4.5, 1.8, -4.5))
	elif frame == 80: _shot("level3")
	elif frame == 81: _look(5, Vector3(4.5, 1.8, -4.5))
	elif frame == 110: _shot("level5")
	elif frame == 111: _look(5, Vector3(-4.0, 1.6, 4.5))
	elif frame == 140: _shot("level5_rear")
	elif frame == 141:
		var d: Vector3 = car.vehicle.global_position
		cam.global_position = Vector3(-6, 5, -2)
		cam.look_at(Vector3(-14, 1.5, -10))
	elif frame == 170: _shot("dealer")
	elif frame == 171:
		# Arabaya bin: oyuncu hazır olmalı; ana kamera rig'e geçsin, panel kapalı olsun.
		root.get_node("UI").close_panels()
		print("enter_car owned=", car.is_owned(), " player=", gs.get_player())
		car.enter_car()
		print("driving=", car.driving)
		var rig := get_first_node_in_group("camera_rig")
		rig.camera.make_current()
		cam.queue_free()
	elif frame == 200:
		Input.action_press("move_forward")
	elif frame == 280:
		Input.action_press("move_right")
	elif frame == 320:
		var ct := root.find_child("CarTouch", true, false) as Control
		print("CarTouch vis=", ct.visible, " in_tree=", ct.is_visible_in_tree(), " size=", ct.size, " gas=", ct.btn_gas.get_global_rect(), " left=", ct.btn_left.get_global_rect(), " parentvis=", ct.get_parent().visible)
		_shot("driving_turn")
	elif frame == 321:
		Input.action_release("move_right")
		var rig2 := get_first_node_in_group("camera_rig")
		rig2.call("_rotate_by", Vector2(250.0, 0.0), 0.005)
	elif frame == 340: _shot("driving_cam_side")
	elif frame == 360:
		Input.action_release("move_forward")
		Input.action_press("move_back")
	elif frame == 420: _shot("reversing")
	elif frame == 421:
		print("speed=", car.vehicle.speed, " pos=", car.vehicle.global_position)
		return true
	return false
