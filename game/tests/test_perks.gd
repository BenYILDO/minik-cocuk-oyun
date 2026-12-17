extends SceneTree
## Run: godot --headless --path . --script res://tests/test_perks.gd -- --profile=gem2
## Gem perks that work on every island: golden can (3x3 + 20 % head start), golden rod (rare fish + wider green zone),
## golden bucket (collect all), extra plots, extra barn slot, pony speed.

var StoreData: GDScript
var FishingSession: GDScript
var HarborData: GDScript
var failed := false
var gs: Node


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _load_map(map_id: String) -> Node:
	gs.call("set_data", "current_map", map_id)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(8)
	return main


func _run() -> void:
	StoreData = load("res://scripts/features/store/store_data.gd")
	FishingSession = load("res://scripts/features/harbor/fishing_session.gd")
	HarborData = load("res://scripts/features/harbor/harbor_data.gd")
	gs = root.get_node("GameState")
	gs.call("reset_game")
	gs.call("set_flag", "tutorial_done", true)

	# ---- fishing: golden rod (pure session, no scene)
	var rod = FishingSession.new()
	var rare_plain := 0
	var rare_gold := 0
	var plain_luck: float = rod._golden_luck()
	StoreData.grant("golden_rod")
	var gold_luck: float = rod._golden_luck()
	StoreData.refund_item("golden_rod")
	_check(plain_luck == 1.0 and gold_luck == 1.5, "session uses owned rod for rare weight")
	for i in 3000:
		var r := RandomNumberGenerator.new()
		r.seed = i
		if HarborData.rarity(HarborData.roll("rock", 1, r)) >= 3:
			rare_plain += 1
		r.seed = i
		if HarborData.rarity(HarborData.roll("rock", 1, r, 0, false, "worm", gold_luck)) >= 3:
			rare_gold += 1
	_check(rare_gold > rare_plain * 1.25, "luck x1.5 gives clearly more rare fish (%d -> %d)" % [rare_plain, rare_gold])
	var sess = FishingSession.new()
	sess.start("pier", 1, 0, 5)
	sess.cast()
	sess.tick(100.0)
	_check(sess.state == "bite", "session bites")
	sess.tap()
	var w_plain: float = sess.zone_w
	StoreData.grant("golden_rod")
	var sess2 = FishingSession.new()
	sess2.start("pier", 1, 0, 5)
	sess2.cast()
	sess2.tick(100.0)
	sess2.tap()
	_check(sess2.fish == sess.fish and is_equal_approx(sess2.zone_w, w_plain + StoreData.GOLDEN_ROD_ZONE), "golden rod: wider green zone (%.2f -> %.2f)" % [w_plain, sess2.zone_w])

	# ---- island 1: golden can, extra plots
	var main := await _load_map("island")
	var farm: Node = get_first_node_in_group("farm")
	var plots: Array = farm.call("all_plots")
	var unlocked0 := int(farm.get("unlocked"))
	_check(unlocked0 == 6, "island starts with 6 plots")
	for i in [0, 1, 2, 3, 4, 5]:
		(plots[i] as Node).set("data", {"crop": "carrot", "w": 0, "t": gs.call("now")})
		(plots[i] as Node).call("refresh")
	(plots[0] as Node).call("water")
	_check(str(plots[1].call("get_state")) == "dry", "without the golden can only one plot is watered")
	StoreData.grant("golden_can")
	for i in [0, 1, 2, 3, 4, 5]:
		(plots[i] as Node).set("data", {"crop": "carrot", "w": 0, "t": gs.call("now")})
		(plots[i] as Node).call("refresh")
	_check(bool((plots[0] as Node).call("water")), "water with the golden can")
	var watered := 0
	for i in [0, 1, 2, 3, 4, 5]:
		if int((plots[i] as Node).get("data").get("w", 0)) >= 1:
			watered += 1
	_check(watered == 4 and int(plots[2].get("data").get("w", 0)) == 0, "golden can waters the 3x3 block around the plot (plots 1,2,4,5 -> %d of 6)" % watered)
	var left: float = float(plots[0].call("get_time_left"))
	_check(left <= 25.1 and left > 24.0, "golden can: 20%% faster growth (30 s -> %.1f s)" % left)
	var prog_n: float = float(plots[4].call("get_progress"))
	_check(prog_n >= 4.9, "neighbour plot also got the head start (%.1f)" % prog_n)

	gs.call("add_gems", 500, "test")
	var farm_save: Dictionary = gs.get_data("farm", {}).duplicate(true)
	var gems_before: int = gs.gems
	for count in [11, 12]:
		gs.set_data("farm", {"unlocked":count})
		_check(StoreData.buy_with_gems("plots_plus2") == "no_space" and gs.gems == gems_before, "insufficient land: keep gems at %d" % count)
	gs.set_data("farm", farm_save)
	_check(StoreData.buy_with_gems("plots_plus2") == "ok", "buy extra plots")
	await _frames(2)
	_check(int(farm.get("unlocked")) == 8, "extra plots: 6 -> 8 unlocked (%d)" % int(farm.get("unlocked")))
	_check(not bool((plots[7] as Node).get("locked")) and bool((plots[8] as Node).get("locked")), "plots 7-8 free, 9 still locked")
	# gold path stays open: next plot is still bought with coins
	_check(int((plots[8] as Node).get("unlock_price")) > 0, "next plot still has its gold price")
	main.queue_free()
	await _frames(4)

	# ---- island 2: barn slot, golden bucket
	var m2 := await _load_map("autumn")
	var an: Node = get_first_node_in_group("animals_feature")
	gs.call("add_coins", 5000, "test")
	an.call("build_barn")
	await _frames(2)
	var cap0 := int(an.call("slots_of", "chicken"))
	_check(cap0 == 3, "no barn slot perk: chicken capacity 3")
	StoreData.buy_with_gems("barn_slot")
	var cap1 := int(an.call("slots_of", "chicken"))
	_check(cap1 == 4 and int(an.call("slots_of", "cow")) == 2, "barn slot perk: +1 per animal type (%d)" % cap1)
	for k in 3:
		an.call("buy_animal", "chicken")
	await _frames(2)
	var nodes: Array = an.get("animals")
	_check(nodes.size() == 3, "3 chickens")
	for a in nodes:
		(a as Node).get("data")["state"] = "ready"
		(a as Node).call("refresh_view")
	StoreData.grant("golden_bucket")
	var eggs0 := int(gs.call("get_count", "prod_egg"))
	an.call("on_animal_interact", nodes[0])
	var eggs1 := int(gs.call("get_count", "prod_egg"))
	_check(eggs1 - eggs0 == 3, "golden bucket: one touch collects all 3 animals (+%d)" % (eggs1 - eggs0))
	m2.queue_free()
	await _frames(4)

	print("RESULT: ", "FAILED" if failed else "ALL PASS")
	quit(1 if failed else 0)
