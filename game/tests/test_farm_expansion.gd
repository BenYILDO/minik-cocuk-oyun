extends SceneTree
## Run: godot --headless --path . --script res://tests/test_farm_expansion.gd
## First expansion: purchasable second field (6 plots) behind the start field.

var failed := false
var gs: Node


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _init() -> void:
	call_deferred("_run")


func _load_main() -> Node:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(10)
	root.get_node("UI").call("close_panels")
	return main


func _run() -> void:
	gs = root.get_node("GameState")
	gs.reset_game()
	var main: Node = await _load_main()
	var farm: Node = main.find_child("Farm", true, false)
	_check(farm != null, "farm node found")
	var L := load("res://scripts/core/layout.gd")
	var CD := load("res://scripts/features/farm/crop_data.gd")
	var price: int = CD.FIELD2_PRICE

	# locked initially
	var p2: Array = farm.get("plots2")
	_check(p2.size() == 6, "6 plots in the second field")
	_check(not bool(farm.get("field2_owned")), "field 2 not owned initially")
	_check(p2[0].get_state() == "locked" and p2[5].get_state() == "locked", "field 2 plots locked")
	_check(get_nodes_in_group("farm_plot").size() == 12, "start field group still 12 plots")
	_check(get_nodes_in_group("farm_plot2").size() == 6, "6 plots in group farm_plot2")
	var behind: bool = true
	for p in p2:
		behind = behind and p.global_position.z > (farm.get("plots")[5] as Node3D).global_position.z + 2.0
	_check(behind, "field 2 lies behind (south of) the start field")
	_check(not p2[0].interactable.enabled, "locked field-2 plot has no own interactable")

	# cannot buy without coins
	gs.coins = price - 1
	_check(not farm.call("buy_field2"), "buy fails without enough coins")
	_check(gs.coins == price - 1 and not bool(farm.get("field2_owned")), "coins untouched, still locked")
	farm.call("request_field2")   # friendly 'need more coins' dialog must not crash
	await _frames(2)
	root.get_node("UI").call("close_panels")

	# buy
	gs.coins = price + 50
	var q_before := int(gs.get_level("field2_owned"))
	_check(farm.call("buy_field2"), "buy succeeds with coins")
	_check(gs.coins == 50, "coins deducted (%d)" % price)
	_check(bool(farm.get("field2_owned")) and q_before == 0 and gs.get_level("field2_owned") == 1, "ownership flag set")
	_check(not farm.call("buy_field2"), "cannot buy twice")
	_check(gs.coins == 50, "no double charge")
	for p in p2:
		if p.get_state() != "empty":
			_check(false, "all plots empty after buy (got %s)" % p.get_state())
			break
	_check(p2[3].get_state() == "empty", "field 2 plots usable (empty)")

	# plant -> grow -> harvest
	gs.add_item("seed_carrot", 2)
	var a: Node = p2[4]
	_check(a.plant("carrot"), "plant carrot on field 2")
	_check(a.water(), "water")
	_check(a.get_state() == "growing", "growing")
	farm.call("skip_time", 40.0)   # sleep fast-forward must include field 2
	_check(a.get_state() == "ripe", "ripe after time skip (field 2 included)")
	var n: int = a.harvest()
	_check(n >= 2 and n <= 3 and gs.get_count("crop_carrot") == n, "harvested %d carrots" % n)
	var b: Node = p2[0]
	_check(b.plant("carrot") and b.water(), "second plot planted + watered (kept for save test)")

	# save / load
	var saved: Dictionary = gs.get_data("farm", {})
	_check(bool(saved.get("field2", false)) and (saved.get("plots2", []) as Array).size() == 6, "saved: field2 + plots2")
	_check(((saved["plots2"] as Array)[0] as Dictionary).get("crop", "") == "carrot", "saved: plot state")
	gs.save_game()
	main.queue_free()
	await _frames(3)
	gs.load_game()
	var main2: Node = await _load_main()
	var farm2: Node = main2.find_child("Farm", true, false)
	_check(bool(farm2.get("field2_owned")), "ownership persists after reload")
	var q2: Array = farm2.get("plots2")
	_check(q2[0].get_crop() == "carrot" and q2[0].get_state() == "growing", "plot state persists (growing carrot)")
	_check(q2[1].get_state() == "empty", "other plots empty")
	_check(gs.coins == 50, "coins persist")
	main2.queue_free()
	await _frames(3)

	# old save without field2 keys -> locked
	gs.set_data("farm", {"unlocked": 6, "plots": []})
	gs.set_data("field2_owned", 0)
	var main3: Node = await _load_main()
	var farm3: Node = main3.find_child("Farm", true, false)
	_check(not bool(farm3.get("field2_owned")) and (farm3.get("plots2") as Array)[0].get_state() == "locked", "old save loads with field locked")
	main3.queue_free()
	await _frames(3)
	gs.reset_game()
	print("RESULT: ", "FAILED" if failed else "ALL OK")
	quit(1 if failed else 0)
