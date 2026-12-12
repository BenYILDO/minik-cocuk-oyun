extends SceneTree
## Run: godot --headless --path . --script res://tests/test_farm_timer.gd

var failed := false


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var gs: Node = root.get_node("GameState")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	gs.reset_game()
	await _frames(10)
	var ui: Node = root.get_node("UI")
	ui.call("close_panels")
	var farm: Node = main.find_child("Farm", true, false)
	var plots: Array = farm.get("plots")
	_check(get_nodes_in_group("farm_plot").size() == 12, "12 plots in group farm_plot")
	_check(plots[0].get_state() == "empty" and plots[0].get_time_left() == 0.0, "empty: time_left 0")
	_check(plots[6].get_state() == "locked", "locked state")
	gs.add_item("seed_carrot", 3)
	gs.add_item("seed_corn", 2)
	var a: Node = plots[0]
	var b: Node = plots[1]
	var c: Node = plots[2]
	_check(a.plant("carrot"), "plant carrot")
	_check(a.get_state() == "dry", "planted = dry")
	_check(absf(a.get_time_left() - 30.0) < 0.5, "dry: time_left = full grow (30)")
	a.water()
	_check(a.get_state() == "growing", "growing")
	_check(a.get_time_left() > 29.0 and a.get_time_left() <= 30.0, "growing: ~30 s left (%.1f)" % a.get_time_left())
	a.fast_forward(10)
	_check(absf(a.get_time_left() - 20.0) < 1.0, "10 s later ~20 s left (%.1f)" % a.get_time_left())
	await _frames(40)   # farm refresh tick + update_view run without errors
	# corn: 2 waters, 80 s (40 s per phase)
	b.plant("corn")
	b.water()
	c.plant("carrot")
	c.water()
	# time_skip event: carrot ripens; corn stops at the first phase and needs water
	gs.emit_event("time_skip", {"seconds": 100.0})
	_check(a.get_state() == "ripe" and a.get_time_left() == 0.0, "time_skip: carrot ripe")
	_check(c.get_state() == "ripe", "time_skip: second carrot ripe")
	_check(b.get_state() == "needs_water", "time_skip: corn waits for water")
	_check(absf(b.get_time_left() - 40.0) < 1.0, "corn: 40 s left after phase 1 (%.1f)" % b.get_time_left())
	b.water()
	_check(b.get_state() == "growing", "corn growing after 2nd water")
	gs.emit_event("time_skip", {"seconds": 20.0})
	_check(absf(b.get_time_left() - 20.0) < 1.0, "20 s skip -> 20 s left (%.1f)" % b.get_time_left())
	gs.emit_event("time_skip", {"seconds": 500.0})
	_check(b.get_state() == "ripe", "corn ripe after long sleep")
	var saved: Dictionary = gs.get_data("farm", {})
	_check(saved.has("plots"), "farm saved after skip")
	print("RESULT: ", "FAILED" if failed else "ALL OK")
	quit(1 if failed else 0)
