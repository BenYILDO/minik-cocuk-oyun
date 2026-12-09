extends SceneTree
## Run: Godot --headless --path . --script res://tests/test_car.gd

var gs: Node
var car: Node
var t := 0.0
var step := -1
var drives := 0
var vehicle: CharacterBody3D

func _process(delta: float) -> bool:
	t += delta
	if step == -1:
		gs = root.get_node("GameState")
		gs.reset_game()
		gs.add_coins(3000, "test")
		gs.game_event.connect(func(n, _p): if n == "drive": drives += 1)
		root.add_child(load("res://scenes/main.tscn").instantiate())
		step = 0; t = 0.0
		return false
	match step:
		0:
			if t > 0.5:
				car = get_first_node_in_group("car_feature")
				vehicle = car.vehicle
				print("coins before buy=", gs.coins)
				car.on_shop_select("buy")
				print("coins=", gs.coins, " owned=", car.is_owned(), " lvl=", gs.get_level("car_level"), " pos=", vehicle.global_position)
				car.enter_car()
				print("driving=", car.driving, " player visible=", gs.get_player().visible)
				Input.action_press("move_forward")
				step = 1; t = 0.0
		1:
			print("panel=", root.get_node("UI").is_panel_open()); root.get_node("UI").close_panels()
			print("  h=", snappedf(gs.ground_y(-10.0, vehicle.global_position.z-2.0),0.01), " y=", snappedf(vehicle.global_position.y,0.01), " t=", snappedf(t,0.1), " sp=", snappedf(vehicle.speed,0.1), " z=", snappedf(vehicle.global_position.z,0.1), " in=", gs.get_move_input(), " floor=", vehicle.is_on_floor())
			if t > 3.0:
				for i in vehicle.get_slide_collision_count(): print("hit ", vehicle.get_slide_collision(i).get_collider(), vehicle.get_slide_collision(i).get_normal())
				print("speed=", vehicle.speed, " pos=", vehicle.global_position, " meters=", vehicle.meters_total, " drive events=", drives)
				Input.action_press("move_left")
				step = 2; t = 0.0
		2:
			if t > 1.5:
				print("after steer: yaw=", vehicle.rotation.y, " pos=", vehicle.global_position)
				Input.action_release("move_left"); Input.action_release("move_forward")
				step = 3; t = 0.0
		3:
			if t > 1.5:
				print("stopped speed=", vehicle.speed)
				Input.action_press("interact")
				step = 4; t = 0.0
		4:
			if t > 0.6:
				Input.action_release("interact")
				print("after E: driving=", car.driving, " player pos=", gs.get_player().global_position)
				for n in [2, 3, 4, 5]:
					car.on_shop_select("up%d" % n)
				print("car_level=", gs.get_level("car_level"), " coins=", gs.coins, " top=", vehicle.top_speed())
				print("car data=", gs.get_data("car", {}))
				quit()
	return false
