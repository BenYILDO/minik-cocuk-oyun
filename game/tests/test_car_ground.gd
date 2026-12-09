extends SceneTree
## Measures per-wheel gap (lowest tyre point - physics ground under that wheel) while driving.
## Run: Godot --headless --path . --script res://tests/test_car_ground.gd
## Routes: plaza flat, windmill hill climb, playground ramp (jump).

var gs: Node
var car: Node
var vehicle: CharacterBody3D
var f := 0
var step := -1
var route := 0
var rf := 0
var gaps: Array[float] = []
var air_frames := 0
var max_up := 0.0
var fails := 0
var max_y := -999.0
var grounded_frames := 0
var streak := 0

# name, start xz, yaw, frames (60/s)
var routes := [
	["plaza", Vector2(-9.0, 8.0), -PI * 0.5, 150, false],
	["hill", Vector2(36.0, -22.0), -PI * 0.5, 330, false],
	["ramp", Vector2(79.0, 1.0), 0.0, 330, true],  # ramp = playground CENTER + (4, 5)
]


func _initialize() -> void:
	gs = root.get_node("GameState")
	root.add_child(load("res://scenes/main.tscn").instantiate())


func _ground(x: float, z: float) -> float:
	var space := vehicle.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 60.0, z), Vector3(x, -20.0, z), 1)
	var r := space.intersect_ray(q)
	if r.is_empty():
		return gs.ground_y(x, z)
	return (r["position"] as Vector3).y


func _process(_d: float) -> bool:
	f += 1
	if step == -1:
		if f < 30:
			return false
		gs.reset_game()
		gs.add_coins(3000, "test")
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
				f = 0
				_start_route()
		1:
			root.get_node("UI").close_panels()
			rf += 1
			if rf == 1:
				return false
			if rf > 30:
				_sample()
			max_y = maxf(max_y, vehicle.global_position.y)
			if rf % 30 == 0:
				print("  ", routes[route][0], " rf=", rf, " pos=", vehicle.global_position, " sp=", snappedf(vehicle.speed, 0.1), " gr=", vehicle.is_grounded(), " hits=", vehicle.get_slide_collision_count(), " ", (vehicle.get_slide_collision(0).get_collider() if vehicle.get_slide_collision_count() > 0 else null))
			if rf >= int(routes[route][3]):
				_finish_route()
				route += 1
				if route >= routes.size():
					Input.action_release("move_forward")
					print("RESULT fails=", fails)
					quit(1 if fails > 0 else 0)
				else:
					_start_route()
	return false


func _start_route() -> void:
	var r: Array = routes[route]
	var p: Vector2 = r[1]
	vehicle.place(Vector3(p.x, gs.ground_y(p.x, p.y) + 0.3, p.y), r[2])
	vehicle.speed = 0.0
	Input.action_press("move_forward")
	rf = 0
	gaps.clear()
	air_frames = 0
	grounded_frames = 0
	max_y = -999.0


func _sample() -> void:
	var m = vehicle.model
	if not vehicle.is_grounded():
		air_frames += 1
		streak = 0
		return
	streak += 1
	grounded_frames += 1
	if streak < 10 or vehicle.get_slide_collision_count() > 0:
		return   # skip touchdown transients and contact with walls (vertical ground probe is ambiguous there)
	for i in m.wheel_pivots.size():
		var gt: Transform3D = m.wheel_pivots[i].global_transform
		var ax: Vector3 = gt.basis.x.normalized()
		var u: Vector3 = ax.cross(Vector3.UP)
		u = u.normalized() if u.length() > 0.01 else Vector3.FORWARD
		var v: Vector3 = ax.cross(u).normalized()
		var best := 999.0
		for k in [-1.0, 0.0, 1.0]:
			for s in 48:
				var th := float(s) / 48.0 * TAU
				var p: Vector3 = gt.origin + ax * (k * m.tire_half_w) + (u * cos(th) + v * sin(th)) * float(m.wheel_radius)
				best = minf(best, p.y - _ground(p.x, p.z))
		gaps.append(best)
		if absf(best) > 0.03 and route == 2:
			print("   BAD rf=", rf, " w", i, " gap=", snappedf(best, 0.001), " pos=", vehicle.global_position, " ly=", snappedf(m.wheel_pivots[i].position.y, 0.001), " pitch=", snappedf(m.rotation.x, 0.01))


func _finish_route() -> void:
	var n := gaps.size()
	var sum := 0.0
	var mx := 0.0
	var mn := 999.0
	var over := 0
	for g in gaps:
		sum += absf(g)
		mx = maxf(mx, absf(g))
		mn = minf(mn, g)
		if absf(g) > 0.03:
			over += 1
	var nm: String = routes[route][0]
	print("ROUTE ", nm, ": grounded_frames=", grounded_frames, " air_frames=", air_frames, " mean|gap|=", snappedf(sum / maxf(n, 1.0), 0.0001),
		" max|gap|=", snappedf(mx, 0.0001), " min(signed)=", snappedf(mn, 0.0001), " >3cm=", snappedf(100.0 * over / maxf(n, 1.0), 0.1), "% max_y=", snappedf(max_y, 0.01),
		" speed=", snappedf(vehicle.speed, 0.1), " pos=", vehicle.global_position)
	if n > 0 and sum / n > 0.03:
		fails += 1
		print("FAIL mean gap too large on ", nm)
	if bool(routes[route][4]) and air_frames < 5:
		print("NOTE: no airtime on ramp")
