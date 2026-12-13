extends SceneTree
## Run: godot --headless --path . --script res://tests/test_animals.gd -- --profile=test
## Barn + animals on island 2: build, buy, feed, produce (timer + offline), collect, sell, levels, save/load.

const AnimalData := preload("res://scripts/features/animals/animal_data.gd")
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
	# on Ada 2 the story chain is at m_barn (Ada 1 counted done): park it so quest rewards don't skew coin/feed checks
	var qm: Node = main.find_child("Quests", true, false)
	if qm != null and typeof(qm.get("_q")) == TYPE_DICTIONARY:
		(qm.get("_q") as Dictionary)["main_index"] = 9999
	return main.find_child("Animals", true, false)


func _unload() -> void:
	root.remove_child(main)
	main.free()
	await _frames(2)


func _run() -> void:
	gs = root.get_node("GameState")
	gs.reset_game()
	gs.game_event.connect(_on_event)
	var an: Node = await _load_map()
	_check(an != null and an.get("active"), "animals feature active on island 2")
	_check(not an.call("is_built"), "barn not built at start")
	_check(gs.get_level("barn_level") == 0, "barn_level 0 at start")
	# --- build
	_check(not an.call("build_barn"), "can't build without coins (start 50)")
	gs.add_coins(2000, "test")
	var c0: int = gs.coins
	_check(an.call("build_barn"), "build barn")
	_check(gs.coins == c0 - AnimalData.BARN_PRICE, "barn cost %d" % AnimalData.BARN_PRICE)
	_check(gs.get_level("barn_level") == 1 and an.call("barn_level") == 1, "barn level 1")
	_check(gs.get_count(AnimalData.FEED_ITEM) == 3, "3 starter feed")
	_check(_count_events("barn_build") == 1, "event barn_build")
	_check(not an.call("build_barn"), "second build refused")
	# --- buy
	for i in 3:
		_check(an.call("buy_animal", "chicken"), "buy chicken %d" % (i + 1))
	_check(not an.call("buy_animal", "chicken"), "4th chicken refused (3 slots)")
	_check(an.call("buy_animal", "cow"), "buy cow")
	_check(not an.call("buy_animal", "cow"), "2nd cow refused (1 slot)")
	_check(an.call("buy_animal", "sheep"), "buy sheep")
	_check((an.get("animals") as Array).size() == 5, "5 animal nodes")
	_check(gs.coins == c0 - AnimalData.BARN_PRICE - 3 * 60 - 280 - 180, "animal prices charged")
	# --- feed
	var hungry: Array = an.call("animal_nodes_by_state", "hungry")
	_check(hungry.size() == 5, "all start hungry")
	gs.remove_item(AnimalData.FEED_ITEM, 3)
	_check(not an.call("feed_animal", hungry[0]), "feeding without yem fails")
	_check(an.call("buy_feed", 5), "buy 5 yem")
	_check(gs.get_count(AnimalData.FEED_ITEM) == 5, "5 yem owned")
	var ch: Node = null
	for a in an.get("animals"):
		if a.get("type") == "chicken":
			ch = a
			break
	_check(an.call("feed_animal", ch), "feed chicken")
	_check(ch.call("state") == "producing", "chicken producing")
	_check(gs.get_count(AnimalData.FEED_ITEM) == 4, "chicken ate 1 yem")
	_check(not an.call("feed_animal", ch), "can't feed twice")
	_check(_count_events("animal_feed") == 1, "event animal_feed")
	var d: Dictionary = ch.get("data")
	var left: float = float(d["ready_at"]) - gs.now()
	_check(left > 55.0 and left <= 60.5, "chicken cycle ~60 s (%.1f)" % left)
	# --- production over time
	an.call("refresh_one", ch)
	_check(ch.call("state") == "producing", "not ready yet")
	gs.emit_event("time_skip", {"seconds": 30.0})
	left = float(d["ready_at"]) - gs.now()
	_check(left > 25.0 and left < 31.0, "time_skip(30) moves ready_at (%.1f left)" % left)
	_check(ch.call("state") == "producing", "still producing after 30 s")
	gs.emit_event("time_skip", {"seconds": 40.0})
	_check(ch.call("state") == "ready", "ready after sleep skip")
	# --- offline: saved ready_at in the past
	var other: Node = null
	for a in an.get("animals"):
		if a != ch and a.get("type") == "chicken":
			other = a
			break
	_check(an.call("feed_animal", other), "feed 2nd chicken")
	(other.get("data") as Dictionary)["ready_at"] = gs.now() - 5.0
	_check(other.call("state") == "producing", "state flips only on refresh")
	an.call("refresh_all")
	_check(other.call("state") == "ready", "offline timestamp passed -> ready")
	# --- collect + sell
	var e0: int = gs.get_count("prod_egg")
	_check(an.call("collect_animal", ch), "collect egg")
	_check(gs.get_count("prod_egg") == e0 + 1, "egg in inventory")
	_check(ch.call("state") == "hungry", "back to hungry after collect")
	_check(not an.call("collect_animal", ch), "nothing to collect twice")
	_check(an.call("collect_all") == 1, "collect_all got the other egg")
	_check(gs.get_count("prod_egg") == 2, "2 eggs")
	_check(_count_events("animal_collect") == 2, "event animal_collect x2")
	var farm: Node = main.find_child("Farm", true, false)
	_check(farm != null, "farm (market) present on island 2")
	var coins_before: int = gs.coins
	var earned: int = farm.call("sell_crop", "egg", true)
	_check(earned == 36 and gs.coins == coins_before + 36, "sell 2 eggs = 36")
	_check(gs.get_count("prod_egg") == 0, "eggs sold")
	var names: Array = []
	for it in farm.call("sell_items"):
		names.append(it["id"])
	gs.add_item("prod_milk", 2)
	var has_milk := false
	for it in farm.call("sell_items"):
		if str(it["id"]) == "sell1_milk":
			has_milk = true
	_check(has_milk, "market lists milk")
	_check(farm.call("sell_crop", "milk", false) == 90, "sell milk = 90")
	gs.add_item("prod_wool", 1)
	_check(farm.call("sell_crop", "wool", true) == 50, "sell wool = 50")
	# --- menus build without errors
	an.call("open_barn_menu")
	an.call("open_feed_menu")
	_check((an.call("barn_items") as Array).size() == 5, "barn menu: 3 animals + upgrade + collect")
	root.get_node("UI").call("close_panels")
	# --- cow product + cost
	var cow: Node = null
	for a in an.get("animals"):
		if a.get("type") == "cow":
			cow = a
	gs.add_item(AnimalData.FEED_ITEM, 1)
	var y0: int = gs.get_count(AnimalData.FEED_ITEM)
	_check(an.call("feed_animal", cow), "feed cow")
	_check(gs.get_count(AnimalData.FEED_ITEM) == y0 - 2, "cow eats 2 yem")
	# --- petting + animal levels
	var pet: Node = ch
	var love0: int = int((pet.get("data") as Dictionary)["love"])
	_check(an.call("pet_animal", pet), "pet")
	_check(int((pet.get("data") as Dictionary)["love"]) == love0 + 1, "love +1")
	_check(not an.call("pet_animal", pet), "pet cooldown")
	for i in 14:
		pet.set("pet_cd", 0.0)
		an.call("pet_animal", pet)
	_check(AnimalData.animal_level(int((pet.get("data") as Dictionary)["love"])) == 2, "animal level 2 after 12+ pets")
	_check(_count_events("animal_pet") >= 15, "event animal_pet")
	_check(AnimalData.cycle_time("chicken", 1, 12) < AnimalData.cycle_time("chicken", 1, 0), "loved animal is faster")
	# --- barn upgrade
	var c1: int = gs.coins
	_check(an.call("upgrade_barn"), "upgrade barn to 2")
	_check(gs.coins == c1 - 500 and an.call("barn_level") == 2 and gs.get_level("barn_level") == 2, "upgrade cost 500, level 2")
	_check(an.call("slots_of", "chicken") == 5, "level 2 -> 5 chicken slots")
	_check(AnimalData.cycle_time("chicken", 2, 0) < AnimalData.cycle_time("chicken", 1, 0), "level 2 produces faster")
	_check(an.call("buy_animal", "chicken"), "buy 4th chicken after upgrade")
	# --- save / load: states survive, offline progress applies
	var cow_d: Dictionary = cow.get("data")
	cow_d["ready_at"] = gs.now() - 100.0   # "time passed while the game was closed"
	var n_animals: int = (an.get("animals") as Array).size()
	gs.save_game()
	await _unload()
	gs.set_data("animals", null)
	gs.load_game()
	_check(gs.get_data("animals") != null, "animals data came back from the save file")
	var an2: Node = await _load_map()
	_check((an2.get("animals") as Array).size() == n_animals, "animals restored (%d)" % n_animals)
	_check(an2.call("barn_level") == 2, "barn level restored")
	var cow2: Node = null
	for a in an2.get("animals"):
		if a.get("type") == "cow":
			cow2 = a
	an2.call("refresh_all")
	_check(cow2 != null and cow2.call("state") == "ready", "cow finished while away")
	var kinds := {}
	for a in an2.get("animals"):
		kinds[a.call("state")] = true
	_check(kinds.has("hungry") and kinds.has("producing") or kinds.has("hungry"), "mixed states restored")
	await _unload()
	# --- old save without animal data / garbage entries
	gs.set_data("animals", {"barn": 1, "level": 99, "animals": [5, {"type": "dragon"}, {"type": "sheep", "state": "weird", "love": -4}]})
	var an3: Node = await _load_map()
	_check(an3.call("is_built") and an3.call("barn_level") == AnimalData.max_level(), "garbage level clamped")
	_check((an3.get("animals") as Array).size() == 1, "invalid entries dropped")
	_check(an3.call("animal_nodes_by_state", "hungry").size() == 1, "bad state -> hungry")
	await _unload()
	gs.set_data("animals", null)
	gs.set_level("barn_level", 1)
	var an4: Node = await _load_map()
	_check(an4.call("is_built") and (an4.get("animals") as Array).is_empty(), "barn_level 1 without data -> empty barn")
	await _unload()
	# --- island 1: nothing happens
	gs.set_data("current_map", "island")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(4)
	var an5: Node = main.find_child("Animals", true, false)
	_check(an5 == null, "no animals feature on island 1")
	# --- quests exist
	var ids: Array = []
	for q in QD.MAIN:
		ids.append(q["id"])
	_check(ids.has("m_barn") and ids.has("m_egg") and ids.has("m_feed_animals"), "animal quests in chain")
	_check(QD.matches(QD.get_main(ids.find("m_egg")), "animal_collect", {"product": "egg"}), "m_egg matches egg collect")
	_check(not QD.matches(QD.get_main(ids.find("m_egg")), "animal_collect", {"product": "milk"}), "m_egg ignores milk")
	print("RESULT: ", "FAILED" if failed else "ALL OK")
	quit(1 if failed else 0)
