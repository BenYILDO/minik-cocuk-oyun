extends SceneTree
## Run: godot --headless --path . --script res://tests/test_store.gd -- --profile=magaza
## Fake store: gems, items, test purchases, restore, ads, daily stamps, milestones, release lock.

var StoreData: GDScript

var failed := false
var gs: Node
var ui: Node


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	StoreData = load("res://scripts/features/store/store_data.gd")
	gs = root.get_node("GameState")
	ui = root.get_node("UI")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(5)
	gs.call("reset_game")
	ui.call("close_panels")
	var store: Node = get_first_node_in_group("store_feature")
	_check(store != null, "store feature loaded")
	if store == null:
		quit(1)
		return
	var pb: RefCounted = store.get("purchase_backend")
	var ab: RefCounted = store.get("ad_backend")
	pb.set("auto_result", "ok")
	ab.set("instant", true)

	# 1. new game: no gems, HUD hidden; guide end gives +10 and shows the counter
	_check(gs.get("gems") == 0, "new game: 0 gems")
	_check(not StoreData.hud_unlocked(), "gem counter hidden at the start")
	gs.call("emit_event", "tutorial_done", {"skipped": false})
	_check(gs.get("gems") == 10, "guide end: +10 gems (%d)" % int(gs.get("gems")))
	_check(StoreData.hud_unlocked(), "gem counter visible after first gems")
	gs.call("emit_event", "tutorial_done", {"skipped": false})
	_check(gs.get("gems") == 10, "milestone is not given twice")
	gs.call("emit_event", "house_upgrade", {"level": 2})
	_check(gs.get("gems") == 13, "house level 2: +3")

	# 2. items with gems
	_check(StoreData.buy_with_gems("pet_cat") == "no_gems", "cat unaffordable with 13 gems")
	_check(not StoreData.owned("pet_cat"), "unaffordable item is not given")
	gs.call("add_gems", 100, "test")
	_check(store.call("buy_item", "hat_captain") == "ok", "buy captain hat")
	_check(gs.get("gems") == 83, "hat costs 30 (%d)" % int(gs.get("gems")))
	_check(StoreData.owned("hat_captain") and StoreData.is_equipped("hat_captain"), "hat owned + worn")
	_check(store.call("buy_item", "hat_captain") == "owned", "no double purchase")
	_check(bool(store.call("undo_available")) and bool(store.call("undo_last")), "5 s undo works")
	_check(gs.get("gems") == 113 and not StoreData.owned("hat_captain"), "undo returns the gems + removes the item")
	_check(StoreData.buy_with_gems("car_legend") == "locked", "Yıldız Turbo needs car level 5")
	gs.call("set_level", "car_level", 5)
	gs.call("add_gems", 100, "test")
	_check(StoreData.buy_with_gems("car_legend") == "ok", "Yıldız Turbo after car level 5")
	StoreData.unequip("car_legend")
	_check(StoreData.equipped("car_legend") == "", "unequip")

	# 2b. new gem catalogue (companions, golden tools, early unlocks, decor pack)
	_check(StoreData.ITEMS["pet_cat"]["price"] == 120 and StoreData.ITEMS["pet_rabbit"]["price"] == 150
		and StoreData.ITEMS["pet_pony"]["price"] == 250, "companion prices 120/150/250")
	_check(StoreData.ITEMS["golden_can"]["price"] == 90 and StoreData.ITEMS["golden_rod"]["price"] == 90
		and StoreData.ITEMS["golden_bucket"]["price"] == 70, "golden tool prices 90/90/70")
	_check(StoreData.ITEMS["plots_plus2"]["price"] == 60 and StoreData.ITEMS["barn_slot"]["price"] == 60
		and StoreData.ITEMS["decor_home"]["price"] == 80 and StoreData.ITEMS["car_legend"]["price"] == 180, "unlock/decor/turbo prices")
	_check(StoreData.items_in_tab("dost").size() == 3 and StoreData.items_in_tab("alet").size() == 5, "tab contents")
	_check(not StoreData.has_perk("golden_can"), "no perk before buying")
	gs.call("add_gems", 500, "test")
	_check(StoreData.buy_with_gems("golden_can") == "ok" and StoreData.has_perk("golden_can"), "buy golden can")
	_check(StoreData.equipped("") == "" and not StoreData.is_equipped("golden_can"), "perks take no wear slot")
	_check(StoreData.buy_with_gems("pet_rabbit") == "ok" and StoreData.active_pet() == "pet_rabbit", "rabbit bought and active")
	StoreData.buy_with_gems("pet_pony")
	_check(StoreData.active_pet() == "pet_pony", "only one companion at a time (pony replaced rabbit)")
	_check(is_equal_approx(StoreData.walk_speed_mult(), 1.15), "pony: +15% walk speed")
	StoreData.equip("pet_rabbit")
	_check(is_equal_approx(StoreData.walk_speed_mult(), 1.0), "rabbit: no speed bonus")
	_check(StoreData.item("car_legend")["desc"] == "En hızlı araba seviyesi", "Yıldız Turbo description")
	# first quest gift
	gs.call("set_flag", "tutorial_done", true)
	var gq := int(gs.get("gems"))
	gs.call("emit_event", "quest_complete", {"id": "x"})
	_check(gs.get("gems") == gq + 30, "first quest: +30 gems (%d)" % (int(gs.get("gems")) - gq))
	gs.call("emit_event", "quest_complete", {"id": "y"})
	_check(gs.get("gems") == gq + 30, "first quest gift only once")
	_check(not StoreData.store_seen(), "store not seen yet (badge shows)")

	# 3. panel opens (all tabs) without errors
	store.call("open_panel", "dost")
	await _frames(3)
	_check(ui.call("is_custom_open"), "store panel opens")
	_check(StoreData.store_seen(), "opening the store clears the Yeni badge")
	for tid in ["alet", "sus", "closet", "gems"]:
		store.call("open_panel", tid)
		await _frames(2)
		_check(ui.call("is_custom_open"), "tab " + tid)
	ui.call("close_panels")
	store.call("open_panel", "packs")   # browsing is free: no gate, the panel itself opens
	await _frames(3)
	_check(ui.call("is_custom_open"), "packs tab opens without a gate")
	ui.call("close_panels")
	# button size setting (HUD + touch buttons + car pedals read it)
	_check(is_equal_approx(float(gs.call("get_button_scale")), 1.0), "button scale defaults to 1.0")
	gs.call("set_button_scale", 1.25)
	_check(is_equal_approx(float((gs.get("data")["settings"] as Dictionary)["button_scale"]), 1.25), "button_scale saved in data.settings")
	gs.call("set_button_scale", 1.0)

	Engine.set_meta("store_platform", "Android")
	StoreData.set_parent_value("ads_allowed", null)
	_check(bool(store.call("watch_ad", "gem_well")) and ui.call("is_panel_open") and StoreData.parent()["ads_allowed"] == null,
		"first ad permission: a simple yes/no dialog (no parent gate)")
	ui.call("close_panels")
	Engine.remove_meta("store_platform")
	var gnow := int(gs.get("gems"))
	gs.call("add_gems", 200, "test")
	_check(StoreData.buy_with_gems("plots_plus2") == "ok" and not StoreData.refundable("plots_plus2"), "plots_plus2 bought, not refundable")
	_check(not StoreData.refund_item("plots_plus2") and StoreData.owned("plots_plus2"), "refund_item refuses plots_plus2")
	gs.set_data("current_map","autumn")
	gs.set_level("barn_level",1)
	StoreData.buy_with_gems("barn_slot")
	gs.set_data("current_map","island")
	_check(not StoreData.refund_item("barn_slot") and StoreData.owned("barn_slot"), "refund_item refuses barn_slot")
	store.call("buy_item", "golden_can")
	_check(not bool(store.call("undo_available")) or str(store.get("_undo_id")) != "plots_plus2", "no undo window for no_undo perks")
	var pr0: Dictionary = StoreData.premium()
	(pr0["owned"] as Array).erase("plots_plus2")
	(pr0["owned"] as Array).erase("barn_slot")
	(pr0["owned"] as Array).erase("golden_can")
	gs.call("set_data", "premium", pr0)
	gs.call("set_data", "cosmetics", {})
	gs.call("spend_gems", int(gs.get("gems")) - gnow, "test")

	# 5. purchases
	var g0 := int(gs.get("gems"))
	_check(store.call("purchase_product", "minik.elmas_60") == "pending", "purchase starts at once (platform store confirms)")
	_check(gs.get("gems") == g0 + 60, "60 gems bought")
	_check(is_equal_approx(StoreData.month_spent(), 29.99), "month spending recorded (%.2f)" % StoreData.month_spent())
	_check((StoreData.premium()["purchases"] as Array).size() == 1, "purchase logged")
	pb.set("auto_result", "failed")
	_check(store.call("purchase_product", "minik.elmas_120") == "pending" and gs.get("gems") == g0 + 60, "failed payment gives nothing")
	pb.set("auto_result", "cancelled")
	store.call("purchase_product", "minik.elmas_120")
	_check(gs.get("gems") == g0 + 60, "cancelled payment gives nothing")
	pb.set("auto_result", "ok")
	StoreData.set_parent_value("monthly_limit_tl", 0)
	_check(store.call("purchase_product", "minik.elmas_60") == "limit", "limit 0: purchase refused")
	StoreData.set_parent_value("monthly_limit_tl", 250)
	StoreData.set_parent_value("purchases_enabled", false)
	_check(store.call("purchase_product", "minik.elmas_60") == "disabled", "purchases switched off")
	StoreData.set_parent_value("purchases_enabled", true)
	# 5b. restore
	store.call("purchase_product", "minik.paket_kedi")
	_check(StoreData.owned("pet_cat"), "cat pack gives the cat")
	var prem: Dictionary = StoreData.premium()
	prem["owned"] = []
	gs.call("set_data", "premium", prem)
	gs.call("set_data", "cosmetics", {})
	_check(not StoreData.owned("pet_cat"), "(save lost the items)")
	var gems_before := int(gs.get("gems"))
	store.call("restore_purchases")
	_check(StoreData.owned("pet_cat"), "restore brings the cat pack back")
	_check(gs.get("gems") == gems_before, "restore never re-gives consumable gems")
	# 5c. family pack
	store.call("purchase_product", "minik.aile_paketi")
	_check(StoreData.family_pack() and gs.get("gems") == gems_before + 60, "family pack: flag + 60 gems")

	# 6. ads
	var prem2: Dictionary = StoreData.premium()
	prem2["family_pack"] = false
	gs.call("set_data", "premium", prem2)
	gs.call("set_data", "ads", {})
	Engine.set_meta("store_platform", "iOS")
	_check(StoreData.ad_button_visible(), "iOS debug: simulated rewards available")
	Engine.set_meta("store_platform", "Android")
	StoreData.set_parent_value("ads_allowed", true)
	_check(StoreData.ad_button_visible(), "Android: ad button visible")
	var g1 := int(gs.get("gems"))
	_check(bool(store.call("watch_ad", "gem_well")), "ad 1 runs")
	_check(bool(store.call("watch_ad", "gem_well")), "ad 2 runs")
	_check(gs.get("gems") == g1 + 4, "2 ads = +4 gems")
	_check(not bool(store.call("watch_ad", "gem_well")) and not StoreData.ad_button_visible(), "3rd ad refused, button gone")
	var qm := get_first_node_in_group("quest_manager")
	qm._d["claimed_date"] = ""
	qm._d["streak"] = 1
	qm._d["stars"] = 1
	qm.open_daily_panel()
	await _frames(2)
	var coins := int(gs.get("coins"))
	_check(ui.find_child("gem_well", true, false).disabled, "shop and calendar share gem limit")
	ab.set("instant", false)
	ui.find_child("daily_x2", true, false).pressed.emit()
	_check(not store.watch_ad("coin_pouch"), "one video at a time")
	ui.find_child("CancelRewardedAd", true, false).pressed.emit()
	await _frames(2)
	_check(qm.has_claimable_daily_login() and gs.coins == coins and StoreData.ads_left("daily_x2") == 1,
		"cancel preserves free reward and double option")
	ab.set("instant", true)
	ui.find_child("daily_x2", true, false).pressed.emit()
	_check(gs.coins == coins + 40 and gs.gems == g1 + 4, "double day one, no extra gems")
	_check(not store.watch_ad("daily_x2"), "cannot double twice")
	qm._claim_daily_login()
	_check(gs.coins == coins + 40, "no normal payout after double")
	_check(store.watch_ad("coin_pouch") and gs.coins == coins + 90, "bonus coins independent")
	_check(not store.watch_ad("coin_pouch"), "coin pouch limited to once")
	ui.close_panels()
	gs.get_data("ads")["day"] = "yesterday"
	_check(StoreData.ads_left() == 2 and StoreData.ads_left("coin_pouch") == 1, "daily reset")
	gs.call("set_data", "ads", {})
	StoreData.set_parent_value("ads_allowed", false)
	_check(not StoreData.ad_button_visible(), "parent said no: no ads")
	StoreData.set_parent_value("ads_allowed", true)
	var prem3: Dictionary = StoreData.premium()
	prem3["family_pack"] = true
	gs.call("set_data", "premium", prem3)
	_check(not StoreData.ad_button_visible(), "family pack: ad button hidden")
	Engine.remove_meta("store_platform")

	# 7. daily stamps never reset
	var p4: Dictionary = StoreData.premium()
	p4["daily_gem_day"] = ""
	p4["stamps"] = 0
	p4["family_pack"] = false
	gs.call("set_data", "premium", p4)
	var days: Array = []
	for i in 7:
		var pp: Dictionary = StoreData.premium()
		pp["daily_gem_day"] = "gecmis-%d" % i   # a different (older) day each time = days skipped in between
		gs.call("set_data", "premium", pp)
		days.append(StoreData.claim_daily_auto())
	_check(days == [1, 1, 3, 1, 1, 1, 8], "7 stamps in a row, skipped days cost nothing: %s" % str(days))
	_check(StoreData.claim_daily_auto() == 0, "only once per real day")
	_check(int(StoreData.premium()["stamps"]) >= 7, "stamp counter keeps counting")

	# 8. release build: fake store disabled
	Engine.set_meta("store_force_release", true)
	_check(not StoreData.ads_enabled(), "no simulated ads in release")
	var balance := int(gs.get("gems"))
	gs.set("gems", 0)
	store.call("open_panel", "packs")
	await _frames(3)
	var buttons := []
	for button in ui.find_children("*", "Button", true, false):
		if button.is_visible_in_tree():
			buttons.append(button.text)
	_check("Dostlar" in buttons and "Elmas Paketleri" not in buttons and "Elmas al" not in buttons,
		"release opens companions without test purchase controls")
	ui.call("close_panels")
	_check(store.call("purchase_product", "minik.elmas_60") == "unavailable", "release build: fake store off")
	Engine.remove_meta("store_force_release")
	gs.set("gems", balance)

	# 9. save round trip
	gs.call("save_game")
	var g_saved := int(gs.get("gems"))
	gs.call("load_game")
	_check(gs.get("gems") == g_saved, "gems survive save/load")

	# The confirmation replaces and frees the original panel before the player replies.
	gs.add_gems(200, "test")
	var before: int = gs.gems
	store.open_panel("sus")
	await _frames(3)
	ui.find_child("Buy_hat_captain", true, false).pressed.emit()
	await _frames(4)
	ui._on_dialog_pressed("yes")
	await _frames(4)
	_check(StoreData.owned("hat_captain") and StoreData.is_equipped("hat_captain") and gs.gems == before - 30,
		"confirmed shop button charges once and equips the captain hat")
	_check(ui.is_custom_open(), "shop reopens after confirmation")

	print("RESULT: ", "FAILED" if failed else "ALL PASS")
	quit(1 if failed else 0)
