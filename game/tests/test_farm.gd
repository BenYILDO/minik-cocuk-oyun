extends SceneTree
## Run: godot --headless --path . --script res://tests/test_farm.gd

func _init() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _status(tag: String) -> void:
	var inv := {}
	for k in gs.get("inventory"):
		inv[k] = gs.get("inventory")[k]
	print("[%s] coins=%d inv=%s" % [tag, int(gs.get("coins")), str(inv)])


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true

var failed := false
var gs: Node


func _run() -> void:
	gs = root.get_node("GameState")
	gs.reset_game()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(10)
	var farm: Node = main.find_child("Farm", true, false)
	_check(farm != null, "farm node found")
	if farm == null:
		quit(1)
		return
	gs.add_coins(50, "test")
	_status("start")
	var plots: Array = farm.get("plots")
	_check(plots.size() == 12, "12 plots")
	_check(farm.call("buy_seed", "carrot", 1), "buy carrot seed")
	_check(farm.call("buy_seed", "carrot", 5), "buy 5 carrot seeds")
	_check(not farm.call("buy_seed", "watermelon", 1), "watermelon not sold on island")
	_status("after buy")
	var p: Node = plots[0]
	_check(p.get_state() == "empty", "plot empty")
	_check(p.plant("carrot"), "plant carrot")
	_check(p.get_state() == "dry", "planted = dry")
	_check(p.water(), "water")
	_check(p.get_state() == "growing", "growing")
	await _frames(5)
	p.fast_forward(15)
	_check(p.get_state() == "growing", "still growing at 15s (stage %d)" % p.get_stage())
	p.fast_forward(20)
	_check(p.get_state() == "ripe", "ripe after 35s")
	var n: int = p.harvest()
	_check(n >= 2 and n <= 3, "harvested %d" % n)
	_status("after harvest")
	# two-water crop
	gs.add_item("seed_corn", 1)
	var p2: Node = plots[1]
	_check(p2.plant("corn"), "plant corn")
	p2.water()
	p2.fast_forward(40)
	_check(p2.get_state() == "needs_water", "corn needs second water")
	p2.water()
	p2.fast_forward(40)
	_check(p2.get_state() == "ripe", "corn ripe")
	p2.harvest()
	# persistence
	var saved: Dictionary = gs.get_data("farm", {})
	_check(saved.has("plots") and int(saved.get("unlocked", 0)) == 6, "saved in data 'farm'")
	# locked plot
	_check(plots[6].get_state() == "locked", "plot 7 locked")
	_check(not farm.call("unlock_plot", 7), "can't skip plots")
	gs.add_coins(100, "test")
	_check(farm.call("unlock_plot", 6), "unlock plot 7 (40)")
	_status("after unlock")
	# sell
	_check(farm.call("sell_crop", "carrot", false) == 9, "sell 1 carrot = 9 (island 1: 12 x 0.75)")
	var earned: int = farm.call("sell_crop", "carrot", true)
	var earned2: int = farm.call("sell_crop", "corn", true)
	print("sold rest carrot=", earned, " corn=", earned2)
	_status("after sell")
	gs.add_item("crop_carrot", 8)
	gs.add_item("crop_tomato", 2)
	gs.set_data("requests", {"list": [{"kind": "deliver", "state": "active", "n": 3, "need": "crop_carrot"}]})
	var stock: Array = farm.sell_items()
	var carrots := 0
	for it in stock:
		if it.crop == "carrot":
			carrots += 1
			_check(it.n == 5 and it.held == 3, "reserve quest items")
	_check(carrots == 1, "one carrot card")
	var cash: int = gs.coins
	farm._finish_market("back", stock)
	_check(gs.coins == cash, "cancel all")
	farm.sell_crop("carrot", false)
	farm._finish_market("sell", stock)
	_check(gs.coins == cash + 9, "stale quote blocked")
	farm._finish_market("sell", farm.sell_items())
	_check(gs.get_count("crop_carrot") == 3 and gs.get_count("crop_tomato") == 0, "sell basket excludes reserved")
	_check(farm.sell_crop("carrot", true) == 0, "bulk protects reserved")
	# UI menus
	farm.call("open_seed_shop")
	farm.call("open_market")
	farm.call("open_plant_menu", plots[2])
	print("RESULT: ", "FAILED" if failed else "ALL OK")
	quit(1 if failed else 0)
