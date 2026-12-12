extends SceneTree
## Run: godot --headless --path . --script res://tests/test_island2_harbor.gd -- --profile=isl2
## Island 2 harbor: fishing state machine, rolls, album, market, rod, ships/orders, milestones, save compat.

const HD := preload("res://scripts/features/harbor/harbor_data.gd")
const FS := preload("res://scripts/features/harbor/fishing_session.gd")
const FA := preload("res://scripts/features/harbor/fish_art.gd")
const QD := preload("res://scripts/features/quests/quest_data.gd")

var gs: Node
var failed := false
var main: Node
var events: Array = []


func _init() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true


func _on_event(n: String, p: Dictionary) -> void:
	events.append([n, p])


func _count_events(n: String) -> int:
	var c := 0
	for e in events:
		if e[0] == n:
			c += 1
	return c


func _load_map() -> Node:
	gs.set_data("current_map", "autumn")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(6)
	return main.find_child("Harbor", true, false)


func _unload() -> void:
	root.remove_child(main)
	main.free()
	await _frames(2)


func _run() -> void:
	gs = root.get_node("GameState")
	gs.reset_game()
	gs.game_event.connect(_on_event)
	# ---------------- pure data / state machine
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var seen := {}
	for i in 600:
		seen[HD.roll("pier", 1, rng, 0)] = true
	_check(seen.has("hamsi") and seen.has("cipura") and not seen.has("ahtapot") and not seen.has("yengec"), "pier table: no octopus/crab")
	var rseen := {}
	for i in 900:
		rseen[HD.roll("rock", 1, rng, 0)] = true
	_check(rseen.has("ahtapot") and rseen.has("yengec"), "rock table has octopus + crab")
	var pity_ok := true
	for i in 200:
		if HD.rarity(HD.roll("pier", 1, rng, HD.PITY_AFTER)) < 2:
			pity_ok = false
	_check(pity_ok, "pity: after %d common catches the next is uncommon+" % HD.PITY_AFTER)
	var rare1 := 0
	var rare4 := 0
	var r1 := RandomNumberGenerator.new()
	r1.seed = 11
	for i in 6000:
		if HD.rarity(HD.roll("pier", 1, r1, 0)) >= 3:
			rare1 += 1
		if HD.rarity(HD.roll("pier", 4, r1, 0)) >= 3:
			rare4 += 1
	_check(rare4 > rare1, "better rod -> more rare fish (%d vs %d)" % [rare4, rare1])
	var s := FS.new()
	s.start("pier", 1, 0, 42)
	_check(s.state == "idle", "session idle")
	_check(s.tap() == "ignored", "tap while idle ignored")
	s.cast()
	_check(s.state == "wait", "cast -> wait")
	_check(s.tap() == "ignored" and s.state == "wait", "early tap ignored (no punishment)")
	var guard := 0
	while s.state == "wait" and guard < 2000:
		s.tick(0.1)
		guard += 1
	_check(s.state == "bite" and HD.FISH.has(s.fish), "bite after wait (%s)" % s.fish)
	var w: Array = HD.rod_info(1)["wait"]
	_check(guard * 0.1 <= float(w[1]) + 0.2, "bite within rod wait time")
	# miss the bite: fish swims away, back to wait, never stuck
	var win := float(HD.rod_info(1)["window"])
	s.tick(win + 0.1)
	_check(s.state == "wait" and s.misses == 1, "missed bite -> wait again")
	guard = 0
	while s.state == "wait" and guard < 2000:
		s.tick(0.1)
		guard += 1
	var hooked := s.tap()
	_check(hooked == "hooked" and s.state == "reel" and s.taps_left == s.taps_need, "tap on bite -> reel")
	var res := ""
	for i in 10:
		s.aim()
		res = s.tap()
		if res == "caught":
			break
	_check(res == "caught" and s.state == "caught", "reel taps -> caught")
	_check(HD.reel_taps("altin", 4) < HD.reel_taps("altin", 1) and HD.reel_taps("hamsi", 4) >= 1, "better rod -> fewer taps, min 1")
	# album art
	for f in HD.FISH_ORDER:
		_check(FA.texture(f) != null and FA.texture(f, true) != null, "fish art " + f)
	_check(HD.sell_price("hamsi", "2026-01-01") >= 1, "sell price positive")
	var df := HD.daily_fish("2026-05-05")
	_check(HD.sell_price(df, "2026-05-05") == int(HD.FISH[df]["price"]) * 2, "daily fish sells x2")
	_check(HD.daily_fish("2026-05-05") == df, "daily fish stable for a day")
	# orders deterministic + sane
	var o1 := HD.make_order(1, 1, "2026-05-05")
	_check(o1 == HD.make_order(1, 1, "2026-05-05") and not o1.is_empty(), "order deterministic")
	var easy := true
	for sid in range(1, 3):
		for l in HD.make_order(sid, 1, "2026-05-05"):
			if HD.rarity(str(l["fish"])) > 1:
				easy = false
	_check(easy, "first two ships ask for common fish only")
	_check(HD.order_reward(o1) > 0, "order reward > 0")
	# ---------------- feature on island 2
	var h: Node = await _load_map()
	_check(h != null and h.get("active"), "harbor feature active on island 2")
	_check(h.call("rod_level") == 1 and h.call("harbor_level") == 1 and h.call("album_count") == 0, "fresh harbor state")
	_check(not (h.get("ship_nodes") as Dictionary).is_empty() or (h.call("ship_at", 0) as Dictionary).is_empty(), "ship nodes consistent")
	# first ship arrives right away (next_at = 0)
	h.call("poll_ships")
	await _frames(2)
	var ship: Dictionary = h.call("ship_at", 0)
	_check(not ship.is_empty(), "a ship waits at berth 1")
	_check(h.call("ship_at", 1).is_empty(), "berth 2 locked at harbor level 1")
	# catching
	var r: Dictionary = h.call("add_catch", "hamsi", "pier")
	_check(r["new"] and gs.get_count("fish_hamsi") == 1, "first hamsi: new + in inventory")
	_check(h.call("album_count") == 1, "album 1")
	r = h.call("add_catch", "hamsi", "pier")
	_check(not r["new"] and gs.get_count("fish_hamsi") == 2 and h.call("caught_count", "hamsi") == 2, "second hamsi not new")
	_check(_count_events("fish_catch") == 2 and _count_events("album_new") == 1, "events fish_catch x2, album_new x1")
	# market
	var c0: int = gs.coins
	var got: int = h.call("sell_fish", "hamsi", 1)
	_check(got == HD.sell_price("hamsi", gs.today_key()) and gs.coins == c0 + got, "sell 1 hamsi")
	_check(_count_events("fish_sell") == 1, "event fish_sell")
	_check(h.call("sell_fish", "kilic", 1) == 0, "can't sell fish you don't have")
	# full coin value on island 2 (no island-1 cut)
	_check(gs.island_earn(100) == 100, "island 2: no earn cut")
	# ships
	var line0: Dictionary = (h.call("ship_at", 0) as Dictionary)["lines"][0]
	gs.add_item(HD.item_id(str(line0["fish"])), int(line0["n"]))
	var given: int = h.call("give_to_ship", 0, 0)
	_check(given == int(line0["n"]), "gave the requested fish (%d)" % given)
	var all_done := true
	for l in (h.call("ship_at", 0) as Dictionary).get("lines", []):
		if int(l["got"]) < int(l["n"]):
			all_done = false
	if not (h.call("ship_at", 0) as Dictionary).is_empty():
		_check(not all_done or (h.call("ship_at", 0) as Dictionary)["lines"].size() == 1, "ship still open if more lines")
	# finish whatever is left
	var guard2 := 0
	while not (h.call("ship_at", 0) as Dictionary).is_empty() and guard2 < 6:
		for l in (h.call("ship_at", 0) as Dictionary)["lines"]:
			gs.add_item(HD.item_id(str(l["fish"])), int(l["n"]) - int(l["got"]))
		h.call("give_all_to_ship", 0)
		guard2 += 1
	_check((h.call("ship_at", 0) as Dictionary).is_empty(), "ship leaves after full order")
	_check(_count_events("ship_done") == 1 and h.call("stars") == 1, "ship_done event + 1 star")
	var na: float = float((h.get("save") as Dictionary)["next_at"]["0"])
	_check(na > gs.now() + 30.0, "next ship has a cooldown")
	h.call("poll_ships")
	_check((h.call("ship_at", 0) as Dictionary).is_empty(), "no new ship during cooldown")
	(h.get("save") as Dictionary)["next_at"]["0"] = gs.now() - 1.0
	h.call("poll_ships")
	_check(not (h.call("ship_at", 0) as Dictionary).is_empty(), "new ship after cooldown (also while away)")
	# harbor level -> 2nd berth
	(h.get("save") as Dictionary)["stars"] = 3
	_check(h.call("harbor_level") == 2, "3 stars = harbor level 2")
	h.call("poll_ships")
	_check(not (h.call("ship_at", 1) as Dictionary).is_empty(), "berth 2 opens at level 2")
	# rod
	gs.coins = 10
	_check(not h.call("upgrade_rod"), "rod upgrade needs coins")
	gs.coins = 5000
	_check(h.call("upgrade_rod") and h.call("rod_level") == 2 and gs.coins == 5000 - 150, "rod 2 for 150")
	_check(_count_events("rod_upgrade") == 1, "event rod_upgrade")
	h.call("upgrade_rod")
	h.call("upgrade_rod")
	h.call("upgrade_rod")
	_check(h.call("rod_level") == 5 and not h.call("upgrade_rod"), "rod max 5")
	# milestones
	for f in ["sardalya", "istavrit", "cipura", "levrek", "lufer", "yengec"]:
		h.call("add_catch", f, "pier")
	_check(h.call("album_count") == 7, "7 species in album")
	_check(h.call("milestone_state", 0) == "ready" and h.call("milestone_state", 1) == "ready" and h.call("milestone_state", 2) == "locked", "milestones 3+6 ready, 9 locked")
	var c1: int = gs.coins
	_check(h.call("claim_milestone", 0) and gs.coins == c1 + 60, "claim milestone 3 = +60")
	_check(not h.call("claim_milestone", 0), "milestone only once")
	# menus build
	h.call("open_market")
	_check((h.call("market_items") as Array).size() >= 3, "market menu")
	root.get_node("UI").call("close_panels")
	h.call("open_orders")
	_check((h.call("orders_items") as Array).size() >= 3, "orders menu")
	root.get_node("UI").call("close_panels")
	h.call("open_album")
	_check((h.call("album_items") as Array).size() == HD.MILESTONES.size() + HD.FISH_ORDER.size(), "album menu has every page")
	root.get_node("UI").call("close_panels")
	# fishing flow with the real UI (no frames needed for logic): start, cast, force bite, reel, stop
	var pl: Node = gs.get_player()
	h.call("start_fishing", 0)
	_check(h.get("fishing") and h.get("session").state == "idle", "start_fishing")
	h.call("_on_action")
	_check(h.get("session").state == "wait", "action casts")
	var sess = h.get("session")
	sess.timer = 0.0
	h.call("_process", 0.016)
	_check(sess.state == "bite", "forced bite")
	var caught0: int = h.call("album_count")
	for i in 12:
		sess.aim()
		h.call("_on_action")
		if sess.state == "caught":
			break
	_check(sess.state == "caught" and gs.get_count("fish_" + str(sess.fish)) >= 1, "reel -> catch added to bag")
	_check(h.get("_ui").call("has_card"), "catch card shown")
	h.call("stop_fishing")
	_check(not h.get("fishing"), "stop_fishing")
	# ---------------- save / load
	var album_n: int = h.call("album_count")
	gs.save_game()
	await _unload()
	gs.set_data("harbor", null)
	gs.load_game()
	_check(gs.get_data("harbor") != null, "harbor data back from save file")
	var h2: Node = await _load_map()
	_check(h2.call("album_count") == album_n and h2.call("rod_level") == 5 and h2.call("harbor_level") == 2, "state restored (album, rod, level)")
	_check(not (h2.call("ship_at", 1) as Dictionary).is_empty(), "ship restored at berth 2")
	_check(h2.call("milestone_state", 0) == "claimed", "claimed milestone restored")
	await _unload()
	# old save: no harbor key at all, or garbage
	gs.set_data("harbor", null)
	var h3: Node = await _load_map()
	_check(h3.call("rod_level") == 1 and h3.call("album_count") == 0, "old save without harbor data -> defaults")
	await _unload()
	gs.set_data("harbor", {"rod": 99, "album": {"dragon": {"n": 3}, "hamsi": {"n": -2}}, "ships": [7, {"lines": []}, {"slot": 5, "kind": 99, "lines": [{"fish": "levrek", "n": 2}]}], "stars": -4, "milestones": "x"})
	var h4: Node = await _load_map()
	_check(h4.call("rod_level") == 5 and h4.call("album_count") == 1 and h4.call("stars") == 0, "garbage clamped / dropped")
	_check((h4.get("save")["ships"] as Array).size() == 1, "invalid ships dropped, valid kept")
	await _unload()
	# ---------------- island 1: nothing
	gs.set_data("current_map", "island")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(4)
	_check(main.find_child("Harbor", true, false) == null, "no harbor on island 1")
	# ---------------- quests
	var ids: Array = []
	for q in QD.MAIN:
		ids.append(q["id"])
	_check(ids.has("m_fish1") and ids.has("m_ship1") and ids.has("m_album4") and ids.has("m_rod2") and ids.has("m_fish_sell"), "harbor quests in chain")
	_check(QD.matches(QD.get_main(ids.find("m_fish1")), "fish_catch", {"fish": "hamsi"}), "m_fish1 matches fish_catch")
	_check(QD.item_name("fish_hamsi") == "Hamsi", "item name for fish")
	print("RESULT ", "FAIL" if failed else "OK")
	quit(1 if failed else 0)
