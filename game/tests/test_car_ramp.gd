extends SceneTree
## Drives the car at full throttle over the playground jump ramp (CENTER + (4, 5), rising toward -Z,
## top edge at z ~= -14.1) for car level 1 and level 5 and checks launch / arc / landing.
## Run: Godot --headless --path . --script res://tests/test_car_ramp.gd
## Also grep the console output for "must be normalized" (engine errors cannot be caught from script).

const RAMP_X := 79.0
const RAMP_END_Z := -14.1

var gs: Node
var car: Node
var vehicle: CharacterBody3D
var f := 0
var step := -1
var fails := 0
var run := 0
var rf := 0
var was_air := false
var air_frames := 0
var land_z := 0.0
var landed := false
var land_f := 0
var max_y := -999.0
var min_sus := 0.0
var start_y := 0.0
var max_clear := 0.0

# level, start z, frames
var runs := [[1, 6.0, 1100], [5, 26.0, 1100]]


func _initialize() -> void:
	gs = root.get_node("GameState")
	root.add_child(load("res://scenes/main.tscn").instantiate())


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _ground(x: float, z: float) -> float:
	var space := vehicle.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 60.0, z), Vector3(x, -20.0, z), 1)
	var r := space.intersect_ray(q)
	return gs.ground_y(x, z) if r.is_empty() else (r["position"] as Vector3).y


func _process(_d: float) -> bool:
	f += 1
	if step == -1:
		if f < 30:
			return false
		gs.reset_game()
		gs.add_coins(5000, "test")
		step = 0
		f = 0
		return false
	match step:
		0:
			if f == 20:
				car = get_first_node_in_group("car_feature")
				vehicle = car.vehicle
				car.on_shop_select("buy")
				car.enter_car()
				root.get_node("UI").close_panels()
				step = 1
				_start_run()
		1:
			root.get_node("UI").close_panels()
			rf += 1
			if rf == 1:
				return false
			if rf > 40:
				_sample()
			if landed and rf - land_f == 2:
				Input.action_release("move_forward")   # inişten sonra gazı bırak: araç yerleşsin
			if (landed and rf - land_f > 260) or rf >= int(runs[run][2]):
				_finish_run()
				run += 1
				if run >= runs.size():
					Input.action_release("move_forward")
					print("RESULT fails=", fails)
					quit(1 if fails > 0 else 0)
				else:
					_start_run()
	return false


func _start_run() -> void:
	var r: Array = runs[run]
	if int(r[0]) > 1:
		for n in range(2, int(r[0]) + 1):
			car.on_shop_select("up%d" % n)
		root.get_node("UI").close_panels()
	var z: float = r[1]
	vehicle.place(Vector3(RAMP_X, gs.ground_y(RAMP_X, z) + 0.3, z), 0.0)
	Input.action_press("move_forward")
	rf = 0
	was_air = false
	air_frames = 0
	landed = false
	land_z = 0.0
	max_y = -999.0
	min_sus = 0.0
	max_clear = 0.0
	start_y = gs.ground_y(RAMP_X, z)
	print("--- run level ", r[0], " top=", vehicle.top_speed())


func _sample() -> void:
	var p := vehicle.global_position
	max_y = maxf(max_y, p.y)
	min_sus = minf(min_sus, vehicle._sus_y)
	var air: bool = not vehicle.is_grounded()
	if air:
		air_frames += 1
		max_clear = maxf(max_clear, p.y - _ground(p.x, p.z))
	if was_air and not air and not landed:
		landed = true
		land_f = rf
		land_z = p.z
		print("  landed z=", snappedf(p.z, 0.1), " speed=", snappedf(vehicle.speed, 0.1), " impact=", snappedf(vehicle.last_impact, 0.1), " air=", air_frames, "f")
	was_air = air
	if rf % 60 == 0:
		print("  rf=", rf, " pos=", p, " sp=", snappedf(vehicle.speed, 0.1), " gr=", vehicle.is_grounded(), " sus=", snappedf(vehicle._sus_y, 0.001))


func _finish_run() -> void:
	var p := vehicle.global_position
	var lvl: int = runs[run][0]
	_check(air_frames >= 10, "L%d becomes airborne (%d frames)" % [lvl, air_frames])
	_check(landed, "L%d lands again" % lvl)
	_check(landed and land_z < RAMP_END_Z - 2.0, "L%d lands past ramp end (land z=%.1f, ramp end %.1f)" % [lvl, land_z, RAMP_END_Z])
	_check(max_clear > 0.6, "L%d flies a visible arc (max clearance=%.2f m)" % [lvl, max_clear])
	_check(min_sus < -0.06, "L%d landing squash visible (min sus_y=%.3f)" % [lvl, min_sus])
	_check(vehicle.is_grounded(), "L%d ends grounded" % lvl)
	var up: float = vehicle.model.global_transform.basis.y.y
	_check(up > 0.85, "L%d ends upright (model up.y=%.3f)" % [lvl, up])
	_check(absf(p.y - _ground(p.x, p.z)) < 0.15, "L%d rests on ground (y=%.2f ground=%.2f)" % [lvl, p.y, _ground(p.x, p.z)])
	_check(absf(vehicle._sus_y) < 0.03, "L%d suspension settled (sus_y=%.3f)" % [lvl, vehicle._sus_y])
	_check(absf(p.x - RAMP_X) < 1.0, "L%d stays on course (x=%.2f)" % [lvl, p.x])
