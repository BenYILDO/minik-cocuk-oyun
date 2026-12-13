extends SceneTree
## Run: godot --headless --path . --script res://tests/test_p1_prices.gd -- --profile=p1prices
## Package P1 (economy ladder): price constants (HIKAYE 2.2), trailer row in the car dealer,
## request reward formula, night-only 120 s sleep skip.

var failed := false
var gs: Node
var skips: Array = []


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _init() -> void:
	call_deferred("_run")


func _consts(path: String) -> Dictionary:
	return (load(path) as GDScript).get_script_constant_map()


func _run() -> void:
	gs = root.get_node("GameState")
	gs.reset_game()
	# ---- price constants
	var cd := _consts("res://scripts/features/farm/crop_data.gd")
	_check(cd["PLOT_PRICES"] == [60, 100, 150, 250, 350, 500], "plot prices 60/100/150/250/350/500")
	_check(int(cd["FIELD2_PRICE"]) == 800, "field 2 costs 800")
	_check(_consts("res://scripts/features/house/house_parts.gd")["PRICES"] == [200, 600, 2000, 4000, 6000], "house prices 200/600/2000/4000/6000")
	var dog := _consts("res://scripts/features/dog/dog_feature.gd")
	_check(int(dog["DOG_PRICE"]) == 250 and dog["KENNEL_PRICES"] == [200, 400, 800], "dog 250, kennel 200/400/800")
	var car_c := _consts("res://scripts/features/car/car.gd")
	_check(int(car_c["BUY_PRICE"]) == 800 and int((car_c["UPGRADES"] as Dictionary)[2]["price"]) == 450 and int(car_c["TRAILER_PRICE"]) == 350,
		"car 800, level 2 450, trailer 350")
	_check(float(_consts("res://scripts/core/game_state.gd")["ISLAND1_EARN_MULT"]) == 0.75, "ISLAND1_EARN_MULT kept at 0.75")
	var rd := _consts("res://scripts/features/requests/request_data.gd")
	_check(float(rd["MULT_MIN"]) == 1.0 and float(rd["MULT_MAX"]) == 1.25, "request multiplier 1.0..1.25")
	_check((rd["CROP_N"] as Dictionary)["pumpkin"] == [2, 2], "pumpkin request = 2 pieces")

	# ---- game scene
	gs.add_coins(5000, "test")
	gs.game_event.connect(func(n: String, p: Dictionary) -> void:
		if n == "time_skip":
			skips.append(float(p.get("seconds", 0.0))))
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(10)
	root.get_node("UI").call("close_panels")
	var car: Node = get_first_node_in_group("car_feature")
	_check(car != null, "car feature found")

	# trailer row: locked without a car
	var items: Array = car.call("_shop_items")
	var tr: Dictionary = {}
	for it in items:
		if str(it["id"]) == "trailer":
			tr = it
	_check(not tr.is_empty() and bool(tr.get("disabled", false)) and int(tr["price"]) == 350, "trailer row locked before the car (%s)" % str(tr.get("desc", "")))
	var c0: int = gs.coins
	car.call("on_shop_select", "trailer")
	_check(gs.coins == c0 and not car.call("trailer_owned"), "trailer cannot be bought without a car")
	car.call("on_shop_select", "buy")
	c0 = gs.coins
	car.call("on_shop_select", "trailer")
	_check(gs.coins == c0 - 350 and car.call("trailer_owned"), "trailer bought: -350, boat.trailer_owned = true")
	_check(bool((gs.get_data("boat", {}) as Dictionary).get("trailer_owned", false)), "saved in data boat.trailer_owned")
	car.call("on_shop_select", "trailer")
	_check(gs.coins == c0 - 350, "trailer cannot be bought twice")
	# the boat feature's other data survives
	gs.set_data("boat", {"built": true, "trailer_owned": true})
	car.call("on_shop_select", "up2")
	_check(bool((gs.get_data("boat", {}) as Dictionary).get("built", false)), "boat data untouched by other purchases")

	# ---- sleep: no skip by day, 120 s at night
	var house: Node = get_first_node_in_group("house")
	_check(house != null and house.has_method("start_sleep"), "house found")
	var dn: Node = get_first_node_in_group("day_night")
	if house.has_method("bed_id") and str(house.call("bed_id")) == "":
		print("INFO no bed in this save: sleep checks skipped")
	else:
		dn.call("set_hour", 12.0, true)
		skips.clear()
		var ok1: bool = house.call("start_sleep")
		await _frames(3)
		_check(ok1 and skips.is_empty(), "sleep by day: no time skip (%s)" % str(skips))
		for n in root.get_children():
			if n is CanvasLayer and n.has_method("skip_to_end"):
				n.call("skip_to_end")
		await create_timer(1.0).timeout
		house.set("_last_sleep_ms", -1)
		dn.call("set_hour", 23.0, true)
		skips.clear()
		var ok2: bool = house.call("start_sleep")
		await _frames(3)
		_check(ok2 and skips == [120.0], "sleep at night: one 120 s skip (%s)" % str(skips))
		for n in root.get_children():
			if n is CanvasLayer and n.has_method("skip_to_end"):
				n.call("skip_to_end")
	print("RESULT: ", "FAILED" if failed else "ALL OK")
	quit(1 if failed else 0)
