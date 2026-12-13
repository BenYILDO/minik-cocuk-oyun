extends SceneTree
## Run: godot --headless --path . --fixed-fps 60 --script res://tests/test_tutorial.gd -- --profile=test
## Forces the tutorial on with MINIK_TUTORIAL=1 (it is auto-skipped under --script otherwise).
var Tutorial: GDScript  # loaded at runtime: autoloads are not known at parse time of a --script

var fails := 0
var gs: Node


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


func until(c: Callable, max_frames: int = 400) -> void:
	for i in max_frames:
		if c.call():
			return
		await process_frame


func _step_is(id: String) -> bool:
	return str(_tut().call("current_step_id")) == id


func _tut() -> Node:
	return get_first_node_in_group("tutorial")


func _load_main() -> Node:
	var m: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	return m


func _unload(m: Node) -> void:
	root.remove_child(m)
	m.free()


func _run() -> void:
	Tutorial = load("res://scripts/features/tutorial/tutorial.gd")
	gs = root.get_node("GameState")
	var ui := root.get_node("UI")

	# ---- 0. auto-skip when run via --script without the force flag
	OS.set_environment("MINIK_TUTORIAL", "")
	gs.call("reset_game")
	var m0 := _load_main()
	await frames(100)
	check(not bool(_tut().call("is_active")), "auto-skipped under --script without MINIK_TUTORIAL")
	check(gs.call("get_flag", "tutorial_done") == false, "auto-skip does not set the done flag")
	_unload(m0)
	await frames(3)

	# ---- 1. fresh save -> tutorial starts
	OS.set_environment("MINIK_TUTORIAL", "1")
	gs.call("reset_game")
	var m := _load_main()
	await frames(100)
	ui.call("close_panels")
	var t := _tut()
	check(t != null and bool(t.call("is_active")), "fresh save starts the tutorial")
	check(str(t.call("current_step_id")) == "walk", "step 1 = walk")
	var view: Node = t.get("_view")
	check(view != null and str(view.call("get_text")) != "", "bubble has text: " + str(view.call("get_text")))
	var g := get_first_node_in_group("guide")
	var player := get_first_node_in_group("player") as Node3D

	# ---- 2. walking advances
	for i in 40:
		if float(t.call("get_walked")) >= 6.0:
			break
		player.global_position += Vector3(0, 0, -2.0)
		await frames(2)
	check(float(t.call("get_walked")) >= 6.0, "walked %.1f m" % float(t.call("get_walked")))
	await until(func(): return _step_is("talk"))
	check(str(t.call("current_step_id")) == "talk", "walking -> step 2 (talk)")
	var tg: Dictionary = t.call("get_target")
	check(bool(tg["ok"]), "talk step has a villager target")

	# ---- 3. talk
	gs.call("emit_event", "villager_talk", {"name": "Test"})
	await until(func(): return _step_is("plant"))
	check(str(t.call("current_step_id")) == "plant", "talk -> step 3 (plant)")
	check(gs.call("get_count", "seed_carrot") >= 1, "seed gifted for planting")
	var plant_t: Dictionary = t.call("get_target")
	check(bool(plant_t["ok"]) and str(plant_t["icon"]) == "sprout", "plant step points at a plot")
	check(g != null and bool(g.call("has_target")), "guide override shows a target")

	# ---- 4. plant (real plot) + water
	var plot: Node3D = null
	for p in get_nodes_in_group("farm_plot"):
		if str(p.call("get_state")) == "empty":
			plot = p
			break
	check(plot != null and bool(plot.call("plant", "carrot")), "planted on a real plot")
	await until(func(): return _step_is("water"))
	check(str(t.call("current_step_id")) == "water", "plant -> step 4 (water)")
	gs.call("emit_event", "water", {})
	await until(func(): return _step_is("done"))
	check(str(t.call("current_step_id")) == "done", "water -> step 5 (celebration)")
	check(bool(t.call("is_active")), "still active during celebration (daily reward waits)")

	# ---- 5. finish + flag saved
	await until(func(): return not bool(t.call("is_active")), 1200)
	check(not bool(t.call("is_active")), "tutorial ended")
	check(gs.call("get_flag", "tutorial_done"), "flag tutorial_done set")
	var txt := FileAccess.get_file_as_string(str(gs.get("save_path")))
	var parsed: Variant = JSON.parse_string(txt)
	check(typeof(parsed) == TYPE_DICTIONARY and bool(parsed["data"].get("flags", {}).get("tutorial_done", false)), "flag saved to disk")
	check(t.get("_view") == null, "overlay removed")
	ui.call("close_panels")
	_unload(m)
	await frames(3)

	# ---- 6. reload: not shown again
	gs.call("load_game")
	var m2 := _load_main()
	await frames(120)
	check(not bool(_tut().call("is_active")), "not shown again after reload")
	ui.call("close_panels")

	# ---- 7. restart() replays, skip works
	Tutorial.restart()
	await frames(2)
	check(bool(_tut().call("is_active")) and str(_tut().call("current_step_id")) == "walk", "restart() replays from step 1")
	var skip: Button = _tut().get("_view").call("get_skip_button")
	check(skip != null and skip.visible, "skip button present")
	skip.pressed.emit()
	await frames(3)
	check(not bool(_tut().call("is_active")) and gs.call("get_flag", "tutorial_done"), "skip ends tutorial + sets flag")
	_unload(m2)

	# ---- 8. skip on a fresh save: flag + no overlay + guide override cleared
	gs.call("reset_game")
	var m3 := _load_main()
	await frames(100)
	_tut().call("skip")
	await frames(3)
	check(gs.call("get_flag", "tutorial_done"), "skip on fresh save sets flag")
	gs.call("reset_game")
	print("RESULT fails=", fails)
	quit(1 if fails > 0 else 0)
