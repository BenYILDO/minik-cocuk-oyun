extends SceneTree
## Non-headless: side-view low camera screenshots of the car on flat ground / slope / landing.
## Run: Godot --path . --script res://tests/shot_car_ground.gd -- <out_dir>

var out_dir := "C:/Users/Yildiray/AppData/Local/Temp/claude/s/730630494773/scratchpad/shots"
var gs: Node
var car: Node
var vehicle: CharacterBody3D
var cam: Camera3D
var f := 0
var phase := -1
var pf := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	gs = root.get_node("GameState")
	root.add_child(load("res://scenes/main.tscn").instantiate())


func _shot(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name, " pos=", vehicle.global_position, " grounded=", vehicle.is_grounded())


func _place_cam() -> void:
	var right := vehicle.global_transform.basis.x
	var p := vehicle.global_position + right * 5.2 + Vector3(0, 0.55, 0)
	cam.global_position = p
	cam.look_at(vehicle.global_position + Vector3(0, 0.55, 0), Vector3.UP)


func _start(x: float, z: float, yaw: float) -> void:
	vehicle.place(Vector3(x, gs.ground_y(x, z) + 0.3, z), yaw)
	pf = 0
	Input.action_press("move_forward")


func _process(_d: float) -> bool:
	f += 1
	if phase == -1:
		if f == 30:
			gs.reset_game()
			gs.add_coins(3000, "t")
		if f == 40:
			car = get_first_node_in_group("car_feature")
			vehicle = car.vehicle
			car.on_shop_select("buy")
			car.on_shop_select("up3")
			car.enter_car()
			cam = Camera3D.new()
			cam.fov = 55.0
			root.add_child(cam)
			cam.current = true
			phase = 0
			_start(-9.0, 8.0, -PI * 0.5)
		return false
	root.get_node("UI").close_panels()
	pf += 1
	_place_cam()
	match phase:
		0:
			if pf == 80:
				_shot("car_flat")
				phase = 1
				_start(34.0, -22.0, -PI * 0.5)
		1:
			if pf == 70:
				_shot("car_slope")
			if pf == 110:
				_shot("car_slope2")
				phase = 2
				_start(-2.0, -12.0, 0.0)
		2:
			if pf == 128:
				_shot("car_ramp_top")
			if pf == 140:
				_shot("car_air")
			if pf == 168:
				_shot("car_land")
			if pf == 175:
				_shot("car_land2")
				return true
	return false
