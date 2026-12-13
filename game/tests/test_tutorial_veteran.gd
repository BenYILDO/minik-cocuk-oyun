extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/test_tutorial_veteran.gd -- --profile=test_tut_vet
## The first-launch tutorial only shows for genuinely new players: a save with real progress (house built,
## coins changed, crops planted, quests done, island 2 open) counts as done, also through _migrate.

var fails := 0
var gs: Node


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _tut() -> Node:
	return get_first_node_in_group("tutorial")


func _boot() -> Node:
	var m: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await _frames(140)   # tutorial starts 1.2 s after load
	return m


func _unload(m: Node) -> void:
	root.remove_child(m)
	m.free()
	await _frames(3)


func _run() -> void:
	gs = root.get_node("GameState")
	var GS: GDScript = gs.get_script()
	var start: int = int(GS.get_script_constant_map().get("START_COINS", 50))

	# ---- pure rule
	_check(not GS.call("is_veteran_save", start, {}, {}), "empty save is new")
	_check(not GS.call("is_veteran_save", start, {}, {"quests": {"completed": ["m_walk", "m_jump"]}, "daily": {}, "time_of_day": 9.0}),
		"fresh-game bookkeeping (daily, clock, 2 tutorial quests) is still new")
	_check(GS.call("is_veteran_save", start, {}, {"house_level": 1}), "house level -> veteran")
	_check(GS.call("is_veteran_save", 736, {}, {}), "coins changed -> veteran")
	_check(GS.call("is_veteran_save", start, {"carrot": 3}, {}), "items owned -> veteran")
	_check(GS.call("is_veteran_save", start, {}, {"farm": {"plots": [{"crop": "carrot", "w": 0, "t": 1.0}]}}), "crop planted -> veteran")
	_check(GS.call("is_veteran_save", start, {}, {"unlocked_maps": ["island", "autumn"]}), "island 2 open -> veteran")
	_check(not GS.call("is_veteran_save", 60, {"seed_carrot": 2}, {"tutorial_step": 3}),
		"tutorial half-way: its own coins / seeds don't count")
	_check(GS.call("is_veteran_save", 60, {}, {"tutorial_step": 0, "house_level": 2}), "tutorial step + house -> veteran")

	# ---- _migrate marks old saves
	var blob: Dictionary = gs.call("_migrate", {"coins": 736, "data": {"house_level": 3, "car_level": 1}})
	_check(bool((blob["data"] as Dictionary).get("flags", {}).get("tutorial_done", false)), "_migrate sets tutorial_done on a veteran save")
	var blob2: Dictionary = gs.call("_migrate", {"coins": start, "data": {}})
	_check(not bool((blob2["data"] as Dictionary).get("flags", {}).get("tutorial_done", false)), "_migrate leaves a new save alone")

	# ---- live: veteran save never sees the tutorial (forced on like test_tutorial)
	OS.set_environment("MINIK_TUTORIAL", "1")
	gs.call("reset_game")
	gs.set("coins", 736)
	gs.call("set_level", "house_level", 3)
	var m1: Node = await _boot()
	var t1 := _tut()
	_check(t1 != null and not bool(t1.call("is_active")), "veteran save: tutorial not shown")
	_check(bool(gs.call("get_flag", "tutorial_done")), "veteran save: flag written")
	await _unload(m1)

	# autumn veteran (island 2 save)
	gs.call("reset_game")
	gs.call("set_data", "unlocked_maps", ["island", "autumn"])
	gs.call("set_level", "house_level", 5)
	var m2: Node = await _boot()
	_check(not bool(_tut().call("is_active")), "island-2 veteran: tutorial not shown")
	await _unload(m2)

	# ---- brand-new player still gets it
	gs.call("reset_game")
	var m3: Node = await _boot()
	_check(bool(_tut().call("is_active")), "new player: tutorial starts")
	_check(not bool(gs.call("get_flag", "tutorial_done")), "new player: flag not set")
	await _unload(m3)

	OS.set_environment("MINIK_TUTORIAL", "")
	print("RESULT: ", "FAIL" if fails > 0 else "PASS", " (", fails, " fails)")
	quit(1 if fails > 0 else 0)
