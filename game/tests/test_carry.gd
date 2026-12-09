extends SceneTree
## Headless test for pick up / carry / place / throw. Run:
## Godot --headless --fixed-fps 60 --path . --script res://tests/test_carry.gd

var gs: Node
var ui: Node
var player: CharacterBody3D
var fails := 0
var events := {}
var prompt := ""
var toasts: Array[String] = []


func _initialize() -> void:
	gs = root.get_node("GameState")
	ui = root.get_node("UI")
	root.add_child(load("res://scenes/main.tscn").instantiate())
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame
		if ui.is_panel_open():
			ui.close_panels()


func _gy(x: float, z: float) -> float:
	return float(gs.call("ground_y", x, z))


func _press(a: String, n: int = 3) -> void:
	Input.action_press(a)
	await _frames(n)
	Input.action_release(a)
	await _frames(2)


func _find_props() -> Dictionary:
	var out := {"ball": null, "crate": null, "heavy": null}
	for n in root.find_children("*", "RigidBody3D", true, false):
		var rb := n as RigidBody3D
		if rb.has_meta("no_carry") or (rb.collision_layer & 4) == 0:
			continue
		if rb.mass < 1.0 and out["ball"] == null and rb.global_position.y > -5.0 and rb.get_child(0) is CollisionShape3D and (rb.get_child(0) as CollisionShape3D).shape is SphereShape3D and (rb.get_child(0) as CollisionShape3D).shape.radius > 0.3:
			out["ball"] = rb
		elif rb.mass >= 29.5:
			if out["heavy"] == null:
				out["heavy"] = rb
		elif rb.mass >= 12.0 and rb.mass <= 24.0 and out["crate"] == null and rb.global_position.y < _gy(rb.global_position.x, rb.global_position.z) + 0.6:
			out["crate"] = rb
	return out


func _stand_by(rb: RigidBody3D, off: Vector3) -> void:
	var p := rb.global_position + off
	player.call("teleport", Vector3(p.x, _gy(p.x, p.z) + 0.3, p.z))
	await _frames(25)


func _walk_speed(frames: int, run: bool = false) -> float:
	Input.action_press("move_forward")
	if run:
		Input.action_press("run")
	await _frames(frames)
	var v := Vector2(player.velocity.x, player.velocity.z).length()
	Input.action_release("move_forward")
	Input.action_release("run")
	await _frames(20)
	return v


func _throw_range(rb: RigidBody3D) -> float:
	# face +direction of walking first so facing is well defined
	var start := rb.global_position
	await _press("jump", 2)
	var t := 0
	var peak := 0.0
	var landed := false
	var first := Vector3.ZERO
	while t < 240:
		await _frames(1)
		t += 1
		peak = maxf(peak, rb.global_position.y)
		if t > 6 and not landed and rb.global_position.y < _gy(rb.global_position.x, rb.global_position.z) + 0.55 and rb.linear_velocity.y <= 0.0:
			landed = true
			first = rb.global_position
			break
	if not landed:
		first = rb.global_position
	return Vector2(first.x - start.x, first.z - start.z).length()


func _run() -> void:
	await _frames(30)
	gs.reset_game()
	await _frames(5)
	ui.close_panels()
	await _frames(10)
	player = gs.get_player()
	gs.game_event.connect(func(n: String, _p: Dictionary) -> void: events[n] = int(events.get(n, 0)) + 1)
	gs.interaction_prompt_changed.connect(func(t: String) -> void: prompt = t)
	var props := _find_props()
	var ball: RigidBody3D = props["ball"]
	var crate: RigidBody3D = props["crate"]
	var heavy: RigidBody3D = props["heavy"]
	_check(ball != null and crate != null and heavy != null, "found ball / crate / heavy crate (ball %s, crate %s, heavy %s)" % [ball.mass if ball else -1, crate.mass if crate else -1, heavy.mass if heavy else -1])
	if ball == null or crate == null or heavy == null:
		quit(1)
		return

	# --- free speed baseline on open flat ground (plaza)
	player.call("teleport", Vector3(-6.0, _gy(-6.0, 6.0) + 0.3, 6.0))
	await _frames(30)
	var free_v := await _walk_speed(40)
	print("free walk speed=", free_v)

	# --- ball: prompt + pick
	await _stand_by(ball, Vector3(1.2, 0, 0))
	_check(prompt == "Kaldır", "prompt shows Kaldır near ball (got '%s')" % prompt)
	await _press("interact")
	_check(player.call("is_carrying") and player.call("get_carried") == ball, "ball picked up via interact")
	_check(int(events.get("carry_pick", 0)) == 1, "carry_pick emitted")
	_check(prompt.begins_with("Bırak"), "prompt shows drop/throw while carrying ('%s')" % prompt)
	await _frames(15)
	_check(ball.global_position.distance_to(player.global_position + Vector3(0, 1.0, 0)) < 1.4, "ball held near player")
	player.call("teleport", Vector3(-6.0, _gy(-6.0, 6.0) + 0.3, 6.0))
	await _frames(20)
	var ball_v := await _walk_speed(40)
	print("carry ball speed=", ball_v, " ratio=", ball_v / free_v)
	_check(ball_v / free_v > 0.9, "ball barely slows (ratio %.2f)" % (ball_v / free_v))
	var jy := player.global_position.y
	await _press("jump", 2)
	_check(not player.call("is_carrying"), "jump throws the ball (no jump while carrying)")
	_check(int(events.get("carry_throw", 0)) == 1, "carry_throw emitted")
	await _frames(240)

	# --- throw range: ball vs crate, fresh from the same spot
	var fx := -6.0
	var fz := 4.0
	player.call("teleport", Vector3(fx, _gy(fx, fz) + 0.3, fz))
	await _frames(30)
	ball.global_position = player.global_position + Vector3(0, 1.0, 0.8)
	ball.linear_velocity = Vector3.ZERO
	await _frames(30)
	# face north (-Z) by walking a little
	Input.action_press("move_forward")
	await _frames(8)
	Input.action_release("move_forward")
	await _frames(25)
	await _press("interact")
	if not player.call("is_carrying"):
		print("  (re-pick failed, ball at ", ball.global_position, " player ", player.global_position, ")")
	_check(player.call("is_carrying"), "ball picked again")
	var ball_range := await _throw_range(ball)
	print("ball throw range=", ball_range)
	_check(ball_range > 6.0, "light ball flies far (%.1f m)" % ball_range)

	# --- crate: pick, speed, place, throw
	for n in root.find_children("*", "RigidBody3D", true, false):
		var rb2 := n as RigidBody3D
		if rb2.mass >= 18.0 and rb2.mass <= 24.0 and (rb2.collision_layer & 4) != 0:
			crate = rb2
			break
	crate.global_position = Vector3(-3.0, _gy(-3.0, 6.0) + 0.5, 6.0)
	crate.linear_velocity = Vector3.ZERO
	await _frames(30)
	await _stand_by(crate, Vector3(-1.1, 0, 0.0))
	_check(prompt == "Kaldır", "prompt Kaldır near crate ('%s')" % prompt)
	await _press("interact")
	_check(player.call("is_carrying"), "a crate was picked up")
	crate = player.call("get_carried")
	print("  picked crate mass=", crate.mass)
	player.call("teleport", Vector3(-6.0, _gy(-6.0, 6.0) + 0.3, 6.0))
	await _frames(20)
	var crate_v := await _walk_speed(40)
	var crate_run := await _walk_speed(40, true)
	print("carry crate speed=", crate_v, " ratio=", crate_v / free_v, " run attempt=", crate_run)
	_check(crate_v / free_v < 0.75, "crate clearly slower (ratio %.2f)" % (crate_v / free_v))
	_check(crate_run < 3.6, "no running with heavy crate (%.2f)" % crate_run)
	# place
	var pp: Vector3 = player.global_position
	await _press("interact")
	_check(not player.call("is_carrying"), "crate released with E")
	_check(int(events.get("carry_drop", 0)) >= 1, "carry_drop emitted")
	await _frames(40)
	var dist := Vector2(crate.global_position.x - pp.x, crate.global_position.z - pp.z).length()
	_check(dist > 0.5 and dist < 2.3, "crate placed in front (%.2f m)" % dist)
	_check(not crate.freeze and crate.collision_layer == 4, "crate physical again (freeze=%s layer=%d)" % [crate.freeze, crate.collision_layer])
	_check(crate.global_position.y > _gy(crate.global_position.x, crate.global_position.z) - 0.1, "crate sits on ground")
	# throw crate
	await _press("interact")
	var crate_range := 0.0
	if player.call("is_carrying"):
		crate_range = await _throw_range(crate)
	print("crate throw range=", crate_range, " (ball ", ball_range, ")")
	_check(crate_range < ball_range * 0.6, "heavy crate flies shorter than ball")

	# --- heavy crate
	for n in root.find_children("*", "RigidBody3D", true, false):
		var rb := n as RigidBody3D
		if rb.mass >= 29.5 and rb.global_position.x < heavy.global_position.x:
			heavy = rb
	await _stand_by(heavy, Vector3(-1.9, 0, 0))
	toasts.clear()
	await _press("interact")
	_check(not player.call("is_carrying"), "30 kg crate cannot be lifted")

	# --- swimming drops
	ball.global_position = Vector3(-6.0, _gy(-6.0, 6.0) + 1.0, 6.0)
	ball.linear_velocity = Vector3.ZERO
	await _frames(30)
	await _stand_by(ball, Vector3(1.2, 0, 0))
	await _press("interact")
	var swim_ok := false
	print("  swim test: carrying=", player.call("is_carrying"), " ball=", ball.global_position, " player=", player.global_position, " prompt=", prompt)
	if player.call("is_carrying"):
		var wp := Vector2(0.0, 0.0)
		var found := false
		for dx in range(40, 260, 2):
			for ang in [0.0, 1.57, 3.14, 4.71, 0.8, 2.4, 3.9, 5.5]:
				var x := cos(ang) * float(dx)
				var z := sin(ang) * float(dx)
				if _gy(x, z) < -1.2:
					wp = Vector2(x, z)
					found = true
					break
			if found:
				break
		print("  water at ", wp, " gy=", _gy(wp.x, wp.y))
		player.call("teleport", Vector3(wp.x, 0.3, wp.y))
		await _frames(120)
		print("  after: swimming=", player.call("is_swimming"), " carrying=", player.call("is_carrying"), " pos=", player.global_position)
		swim_ok = player.call("is_swimming") and not player.call("is_carrying")
	_check(swim_ok, "swimming drops the carried object")

	# --- entering a car (controls off + body hidden) drops the object
	ball.global_position = Vector3(-6.0, _gy(-6.0, 6.0) + 1.0, 6.0)
	ball.linear_velocity = Vector3.ZERO
	await _frames(30)
	player.call("teleport", Vector3(-7.2, _gy(-7.2, 6.0) + 0.3, 6.0))
	await _frames(30)
	await _press("interact")
	_check(player.call("is_carrying"), "ball picked for car test")
	var drops := int(events.get("carry_drop", 0))
	player.call("set_controls_enabled", false)
	player.call("set_body_visible", false)
	_check(not player.call("is_carrying") and int(events.get("carry_drop", 0)) == drops + 1, "entering car drops carried object")
	player.call("set_controls_enabled", true)
	player.call("set_body_visible", true)
	print("RESULT fails=", fails)
	quit(1 if fails > 0 else 0)
