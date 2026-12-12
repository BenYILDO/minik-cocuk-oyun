extends SceneTree
## Run: godot --headless --path . --script res://tests/test_crop_unlock.gd
## Progressive crop unlocking: carrot/tomato at start, corn after the first sell quest,
## strawberry = house lvl 2, pumpkin = house lvl 4 (last island-1 crop), watermelon = quest m_travel
## (island 2 only), cocoa = island 3 only. Also the rule engine branches field2 / flag.

# loaded at runtime: the scripts reference the GameState autoload, which does not exist at parse time here
var CD: GDScript
var QD: GDScript
var failed := false
var gs: Node
var announced: Array = []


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


func _on_event(ev: String, p: Dictionary) -> void:
	if ev == "crop_unlocked":
		announced.append(str(p.get("crop", "")))


func _run() -> void:
	CD = load("res://scripts/features/farm/crop_data.gd")
	QD = load("res://scripts/features/quests/quest_data.gd")
	gs = root.get_node("GameState")
	gs.game_event.connect(_on_event)
	gs.reset_game()
	var main: Node = await _load_main()
	var farm: Node = main.find_child("Farm", true, false)
	_check(farm != null, "farm node found")
	if farm == null:
		quit(1)
		return

	# ---- fresh save
	_check(CD.unlocked_ids() == ["carrot", "tomato"], "fresh save: only carrot + tomato unlocked (%s)" % str(CD.unlocked_ids()))
	_check(CD.unlock_hint("carrot") == "", "no hint for an unlocked crop")
	for id in ["corn", "strawberry", "pumpkin", "watermelon"]:
		_check(CD.unlock_hint(id) != "", "locked %s has a hint: %s" % [id, CD.unlock_hint(id)])
	_check(announced.is_empty(), "nothing announced on a fresh start")

	# ---- buying a locked seed fails
	gs.coins = 1000
	for id in ["corn", "strawberry", "pumpkin", "watermelon"]:
		_check(not farm.call("buy_seed", id, 1), "buy %s seed refused while locked" % id)
	_check(gs.coins == 1000 and gs.get_count("seed_corn") == 0, "coins and inventory untouched")
	_check(farm.call("buy_seed", "tomato", 1), "tomato seed buyable")

	# ---- seed shop cards: locked crops visible, greyed, hint as desc
	var items: Array = farm.call("seed_items")
	var by_id := {}
	for it in items:
		by_id[str(it["id"])] = it
	_check(by_id.has("seed_corn") and by_id.has("seed_strawberry") and by_id.has("seed_pumpkin"), "locked crops still listed in the shop")
	_check(not by_id.has("seed_watermelon") and not by_id.has("seed_cocoa"), "watermelon / cocoa not in the island-1 shop")
	var c: Dictionary = by_id["seed_corn"]
	_check(bool(c["disabled"]) and bool(c.get("locked", false)) and str(c["desc"]) == CD.unlock_hint("corn"),
		"locked corn card: disabled, locked, hint as desc")
	_check(not by_id.has("x5_corn"), "no x5 card for a locked crop")
	_check(not bool(by_id["seed_carrot"]["disabled"]) and by_id.has("x5_carrot"), "carrot card normal")
	farm.call("open_seed_shop")   # must not crash with locked cards
	await _frames(2)
	root.get_node("UI").call("close_panels")

	# ---- seeds already owned stay plantable
	gs.add_item("seed_pumpkin", 1)
	var plot: Node = (farm.get("plots") as Array)[0]
	_check(plot.call("plant", "pumpkin"), "pumpkin seed from inventory plantable while pumpkin is locked")

	# ---- gate: corn <- first sell quest
	announced.clear()
	gs.set_data("quests", {"main_index": 7, "completed": ["m_walk", "m_jump", "m_buy_seed", "m_plant", "m_water", "m_harvest", "m_sell"]})
	gs.emit_event("quest_complete", {"id": "m_sell"})
	_check(CD.is_unlocked("corn") and not CD.is_unlocked("strawberry"), "m_sell done -> corn unlocked only")
	_check(announced == ["corn"], "corn announced once (%s)" % str(announced))
	gs.emit_event("quest_complete", {"id": "x"})
	_check(announced == ["corn"], "no re-announcement")
	_check(farm.call("buy_seed", "corn", 1), "corn seed now buyable")

	# ---- gate: house level 1 does not unlock anything new (corn already open)
	gs.set_level("house_level", 1)
	gs.emit_event("house_upgrade", {"level": 1})
	_check(not CD.is_unlocked("strawberry") and not CD.is_unlocked("pumpkin"), "house lvl 1 -> strawberry still locked")
	_check(announced == ["corn"], "nothing new announced at house lvl 1 (%s)" % str(announced))

	# ---- the second field no longer unlocks pumpkin
	gs.coins = 1000
	_check(farm.call("buy_field2"), "buy field 2")
	_check(not CD.is_unlocked("pumpkin"), "field 2 does NOT unlock pumpkin any more")

	# ---- gate: strawberry <- house level 2
	gs.set_level("house_level", 2)
	gs.emit_event("house_upgrade", {"level": 2})
	_check(CD.is_unlocked("strawberry") and not CD.is_unlocked("pumpkin"), "house lvl 2 -> strawberry only")
	_check(announced == ["corn", "strawberry"], "strawberry announced (%s)" % str(announced))

	# ---- gate: pumpkin <- house level 3
	gs.set_level("house_level", 3)
	gs.emit_event("house_upgrade", {"level": 3})
	_check(not CD.is_unlocked("pumpkin"), "house lvl 3 -> pumpkin still locked")
	gs.set_level("house_level", 4)
	gs.emit_event("house_upgrade", {"level": 4})
	_check(CD.is_unlocked("pumpkin") and not CD.is_unlocked("watermelon"), "house lvl 4 -> pumpkin only")
	_check(announced == ["corn", "strawberry", "pumpkin"], "pumpkin announced (%s)" % str(announced))
	_check(CD.unlock_hint("pumpkin") == "" and CD.unlock_hint("watermelon") != "", "hints follow the lock state")

	# ---- sell price: island 1 pays 75 %, island 2 full price
	gs.set_data("current_map", "island")
	_check(CD.sell_price("carrot") == 9 and CD.sell_price("pumpkin") == 116, "island 1 sell price x0.75 (carrot %d, pumpkin %d)" % [CD.sell_price("carrot"), CD.sell_price("pumpkin")])
	gs.set_data("current_map", "autumn")
	_check(CD.sell_price("carrot") == 12 and CD.sell_price("watermelon") == 190, "island 2 sell price unchanged")
	gs.set_data("current_map", "island")
	gs.add_item("crop_carrot", 4)
	var c0: int = gs.coins
	_check(int(farm.call("sell_crop", "carrot", true)) == 36 and gs.coins == c0 + 36, "selling 4 carrots on island 1 pays 36")

	# ---- gate: watermelon <- quest m_travel (car alone does nothing); never visible on island 1
	gs.set_level("car_level", 1)
	gs.emit_event("car_buy", {})
	_check(not CD.is_unlocked("watermelon"), "car alone does NOT unlock watermelon")
	var qd: Dictionary = (gs.get_data("quests", {}) as Dictionary).duplicate(true)
	(qd["completed"] as Array).append("m_travel")
	gs.set_data("quests", qd)
	_check(CD.is_unlocked("watermelon"), "m_travel done -> watermelon progress-unlocked")
	_check(not CD.unlocked_ids().has("watermelon") and not CD.unlocked_ids().has("cocoa"), "island 1: unlocked_ids has no watermelon / cocoa")
	_check(not (farm.call("seed_crops") as Array).has("watermelon") and not farm.call("buy_seed", "watermelon", 1), "island 1: watermelon seed not buyable")
	gs.add_item("seed_watermelon", 1)
	farm.call("open_plant_menu", plot)
	await _frames(2)
	root.get_node("UI").call("close_panels")
	_check(CD.available_on("watermelon", "autumn") and not CD.available_on("watermelon", "island") and CD.available_on("cocoa", "winter") and not CD.available_on("cocoa", "autumn"),
		"map-only crops: watermelon autumn, cocoa winter")
	_check(CD.unlocked_ids() == ["carrot", "tomato", "corn", "strawberry", "pumpkin"], "island 1 ladder ends with pumpkin (%s)" % str(CD.unlocked_ids()))
	gs.set_data("current_map", "autumn")
	_check(CD.unlocked_ids().has("watermelon") and not CD.unlocked_ids().has("cocoa"), "autumn: watermelon yes, cocoa no")
	gs.set_data("current_map", "winter")
	_check(CD.unlocked_ids().has("cocoa") and not CD.unlocked_ids().has("watermelon"), "winter: cocoa yes, watermelon no")
	gs.set_data("current_map", "island")

	# ---- villager requests / gifts never contain island-2/3 crops on island 1
	var RD: GDScript = load("res://scripts/features/requests/request_data.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var leak := false
	var ctx := {"crops": CD.unlocked_ids(), "dog": true, "bond": 3, "exclude": [], "day": "t"}
	for i in 300:
		for rq in RD.generate(rng, ctx, 3):
			var d: Dictionary = rq
			if str(d["crop"]) in ["watermelon", "cocoa"] or str(d["item_id"]).ends_with("watermelon") or str(d["item_id"]).ends_with("cocoa"):
				leak = true
	_check(not leak, "300 days of requests/gifts on island 1: no watermelon or cocoa")

	# ---- rule engine: field2 and flag branches
	gs.reset_game()
	_check(not CD.call("_rule_met", "field2", true), "field2 rule: not owned")
	gs.set_level("field2_owned", 1)
	_check(CD.call("_rule_met", "field2", true) and not CD.call("_rule_met", "field2", false), "field2 rule: owned (level key)")
	gs.set_level("field2_owned", 0)
	gs.set_data("farm", {"unlocked": 6, "plots": [], "field2": true, "plots2": []})
	_check(CD.call("_rule_met", "field2", true), "field2 rule: owned (farm data)")
	_check(not CD.call("_rule_met", "flag", "boat_launched"), "flag rule: off")
	gs.set_flag("boat_launched", true)
	_check(CD.call("_rule_met", "flag", "boat_launched"), "flag rule: on")
	gs.set_flag("boat_launched", false)

	# ---- daily quests never ask for a locked crop
	gs.reset_game()
	var ok_daily := true
	for d in 40:
		var ids: Array = QD.pick_daily("2030-01-%02d" % (d + 1))
		ok_daily = ok_daily and ids.size() == 3 and not ids.has("d_strawberry5")
	_check(ok_daily, "pick_daily skips the strawberry quest while strawberry is locked")
	gs.set_level("house_level", 2)
	var any_straw := false
	for d in 40:
		any_straw = any_straw or QD.pick_daily("2030-02-%02d" % (d + 1)).has("d_strawberry5")
	_check(any_straw, "strawberry daily appears once strawberry is unlocked")

	# ---- old save: progress already made -> everything unlocked, no announcements
	main.queue_free()
	await _frames(3)
	gs.reset_game()
	gs.set_level("house_level", 4)
	gs.set_data("farm", {"unlocked": 6, "plots": [], "field2": true, "plots2": []})
	gs.set_data("car", {"owned": true})
	gs.set_level("car_level", 1)
	announced.clear()
	var main2: Node = await _load_main()
	_check(CD.unlocked_ids() == ["carrot", "tomato", "corn", "strawberry", "pumpkin"], "old save: all island-1 crops unlocked")
	_check(announced.is_empty(), "old save: no unlock announcements on load")
	var seen: Array = gs.get_data(CD.SEEN_KEY, [])
	_check(seen.size() == 5, "old save: unlock set recorded silently (%s)" % str(seen))
	gs.emit_event("house_upgrade", {"level": 4})
	_check(announced.is_empty(), "old save: later events do not re-announce")
	main2.queue_free()

	print("RESULT: ", "FAILED" if failed else "ALL OK")
	quit(1 if failed else 0)
