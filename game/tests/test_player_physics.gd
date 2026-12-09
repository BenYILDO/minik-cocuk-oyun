extends SceneTree
## Headless behaviour test for player physics, playground, pushing and swimming.
## Run: Godot --headless --path . --script res://tests/test_player_physics.gd

var player: CharacterBody3D
var gs: Node
var phase := 0
var f := 0                 # frames in current phase
var events := {}
var max_y := -999.0
var ball: RigidBody3D
var ball_start := Vector3.ZERO
var swim_frames := 0
var fails := 0
var started_swim := false


func _initialize() -> void:
	gs = root.get_node("GameState")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	gs.game_event.connect(func(n: String, _p: Dictionary) -> void: events[n] = int(events.get(n, 0)) + 1)


func _gy(x: float, z: float) -> float:
	return float(gs.call("ground_y", x, z))


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func _release_all() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "jump", "run", "interact"]:
		Input.action_release(a)


func _next(p: int) -> void:
	phase = p
	f = 0
	_release_all()


func _process(_delta: float) -> bool:
	if player == null:
		player = gs.get_player()
		if player == null:
			return false
	f += 1
	if phase > 0 and phase != 6 and root.get_node("UI").call("is_panel_open"):
		print("  (closing UI panel opened by other systems)")
		root.get_node("UI").call("close_panels")
	match phase:
		0:  # settle
			if f == 59:
				print("panel_open=", root.get_node("UI").call("is_panel_open"))
				root.get_node("UI").call("close_panels")
				player.call("teleport", Vector3(8.0, _gy(8.0, 6.0) + 0.5, 6.0))
			if f == 200:
				print("settled pos=", player.global_position, " on_floor=", player.is_on_floor(), " anim=", player.anim_state)
				_check(player.is_on_floor(), "player on floor after spawn")
				_next(1)
		1:  # run north to the playground
			Input.action_press("move_forward")
			Input.action_press("run")
			if f % 60 == 0:
				print("  run f=", f, " pos=", player.global_position, " anim=", player.anim_state)
			if player.global_position.z < -22.0 or f > 900:
				print("reached z=", player.global_position.z, " walk events=", events.get("walk", 0))
				_check(player.global_position.z < -22.0, "walked north to playground")
				_check(int(events.get("walk", 0)) >= 1, "walk event emitted")
				_next(2)
		2:  # trampoline: teleport next to it and walk on
			if f == 1:
				var p := Vector3(71.0, _gy(71.0, -9.5) + 0.5, -9.5)  # trampoline = playground CENTER + (-4, 4)
				player.call("teleport", p)
				max_y = -999.0
			if f > 20:
				Input.action_press("move_forward")
			max_y = maxf(max_y, player.global_position.y)
			if f % 30 == 0:
				print("  tramp f=", f, " pos=", player.global_position, " vy=", snappedf(player.velocity.y, 0.1), " anim=", player.anim_state)
			if f > 230:
				var base := _gy(71.0, -13.0)
				print("trampoline max_y=", max_y, " ground=", base, " rise=", max_y - base)
				_check(max_y - base > 4.0, "trampoline launches player high")
				_next(3)
		3:  # push a ball
			if f == 1:
				for n in root.find_children("*", "RigidBody3D", true, false):
					var rb := n as RigidBody3D
					if rb.mass < 1.0:
						ball = rb
						break
				if ball == null:
					_check(false, "found ball")
					_next(4)
					return false
				ball.linear_velocity = Vector3.ZERO
				ball_start = ball.global_position
				var px := ball_start.x + 1.8
				player.call("teleport", Vector3(px, _gy(px, ball_start.z) + 0.3, ball_start.z))
				events["push_prop"] = 0
			if f > 30:
				_hold_cam(PI * 0.5)   # camera-forward = -X (toward the ball)
				Input.action_press("move_forward")
			if f % 30 == 0:
				print("  push f=", f, " player=", player.global_position, " ball=", ball.global_position, " bv=", ball.linear_velocity.length(), " anim=", player.anim_state)
			if f > 240:
				var moved := ball.global_position.distance_to(ball_start)
				print("ball moved ", moved, " push_prop events=", events.get("push_prop", 0))
				_check(moved > 1.0, "ball was pushed")
				_check(int(events.get("push_prop", 0)) >= 1, "push_prop event emitted")
				_next(4)
		4:  # swim in the pond
			if f == 1:
				var x := -4.0
				var z := 32.0
				player.call("teleport", Vector3(x, _gy(x, z) + 0.5, z))
				print("pond edge ground=", _gy(-4.0, 44.0), " centre ground")
			if f > 20:
				_hold_cam(PI)   # camera-forward = +Z (into the pond)
				Input.action_press("move_forward")
			if player.call("is_swimming"):
				swim_frames += 1
			if f % 30 == 0:
				print("  swim f=", f, " pos=", player.global_position, " swimming=", player.call("is_swimming"), " anim=", player.anim_state)
			if f > 240:
				print("is_swimming=", player.call("is_swimming"), " anim_state=", player.anim_state, " pos=", player.global_position)
				_check(bool(player.call("is_swimming")), "swimming in pond")
				_check(player.anim_state == "swim", "anim_state is swim")
				_check(player.global_position.y > -1.0 and player.global_position.y < -0.3, "buoyancy keeps player at surface")
				_next(5)
		5:  # hop out: press jump
			if f == 1:
				Input.action_press("jump")
			if f == 5:
				Input.action_release("jump")
			if f % 10 == 0:
				print("  hop f=", f, " pos=", player.global_position, " swimming=", player.call("is_swimming"), " anim=", player.anim_state)
			if f > 40:
				_next(6)
		6:  # controls disabled / body hidden
			if f == 1:
				player.call("teleport", Vector3(0.0, _gy(0.0, 4.0) + 0.5, 4.0))
				player.call("set_controls_enabled", false)
			if f == 10:
				Input.action_press("move_forward")
			if f == 40:
				var p := player.global_position
				_check(absf(p.z - 4.0) < 0.5, "controls disabled blocks movement (z=%s)" % p.z)
				Input.action_release("move_forward")
				player.call("set_controls_enabled", true)
				player.call("set_body_visible", false)
				_check(not player.get_node("Visual").visible, "body hidden")
				player.call("set_body_visible", true)
				_next(7)
		7:
			print("events: ", events)
			print("RESULT fails=", fails)
			quit(1 if fails > 0 else 0)
	return false


## The camera auto-follows the player now; pin its yaw so camera-relative input maps to a fixed world direction.
func _hold_cam(y: float) -> void:
	var rig := root.get_tree().get_first_node_in_group("camera_rig")
	if rig != null:
		rig.set("yaw", y)
		rig.set("_manual_t", 1.0)
