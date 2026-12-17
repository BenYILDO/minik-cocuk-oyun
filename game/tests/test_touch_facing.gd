extends SceneTree
## Check actual world-space facing after arriving at the first island by boat.
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _touch(at: Vector2, pressed: bool, index: int) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.index = index
	event.pressed = pressed
	root.push_input(event, true)


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failed = failed or not ok


func _run() -> void:
	OS.set_environment("MINIK_TOUCH", "1")
	var gs := root.get_node("GameState")
	gs.reset_game()
	gs.set_flag("tutorial_done", true)
	gs.set_data("daily", {"claimed_date": gs.today_key(), "streak": 1})
	gs.set_data("story", {"letters": [1], "pending": []})
	gs.set_data("current_map", "island")
	root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(145)
	root.get_node("UI").close_panels()
	var pl: CharacterBody3D = gs.get_player()
	var rig := get_first_node_in_group("camera_rig")
	var controls := get_first_node_in_group("touch_controls")
	var stick: Control = controls.joystick
	var model: Node3D = pl.get_node("Visual")
	var travel := get_first_node_in_group("travel")
	for arrival in [false, true]:
		if arrival:
			travel.call("_land_on_pier")
			await _frames(12)
			_check(model.global_basis.z.dot(-rig.get_yaw_basis().z) > 0.98, "arrival faces boat")
		for run in [false, true]:
			if run:
				var button: Vector2 = controls.run_button.get_global_rect().get_center()
				_touch(button, true, 2)
				_touch(button, false, 2)
			for dir in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
				pl.teleport(Vector3(-4, gs.ground_y(-4, 6) + 0.15, 6))
				await _frames(12)
				var at := stick.get_global_rect().get_center()
				_touch(at, true, 0)
				var drag := InputEventScreenDrag.new()
				drag.index = 0
				drag.position = at + dir * stick.radius
				root.push_input(drag, true)
				await _frames(34)
				var motion := Vector3(pl.velocity.x, 0, pl.velocity.z)
				var dot := model.global_basis.z.normalized().dot(motion.normalized())
				_check(dot > 0.97 and motion.length() > 1 and pl.is_running() == run,
					"pier=%s run=%s stick=%s speed=%.2f face.dot=%.3f" % [arrival, run, dir, motion.length(), dot])
				_touch(drag.position, false, 0)
				await _frames(24)
			if run:
				var off: Vector2 = controls.run_button.get_global_rect().get_center()
				_touch(off, true, 2)
				_touch(off, false, 2)
	print("RESULT ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
