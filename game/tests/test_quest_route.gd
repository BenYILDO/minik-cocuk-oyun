extends SceneTree
## Real feature actions with supplied funds/materials. Movement, time and travel are accelerated.
const QD := preload("res://scripts/features/quests/quest_data.gd")
const HD := preload("res://scripts/features/harbor/harbor_data.gd")
var gs: Node
var ui: Node
var main: Node
var qm: Node
var guide: Node
var farm: Node
var fails := 0
var seen := {}


func _initialize() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		fails += 1


func load_map(id: String) -> void:
	if is_instance_valid(main):
		ui.close_panels()
		main.queue_free()
		await frames(4)
	gs.set_data("current_map", id)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(65)
	ui.close_panels()
	qm = get_first_node_in_group("quest_manager")
	guide = get_first_node_in_group("guide")
	farm = get_first_node_in_group("farm")


func route(q: Dictionary) -> Dictionary:
	return guide.compute_target(q, gs.get_player().global_position)


func goal(id: String) -> void:
	ui.close_panels()
	var q: Dictionary = qm.main_quest()
	var r := route(q)
	check(q.get("id") == id and r.ok and r.kind != "square", "%s active=%s route=%s" % [id, q.get("id"), r.kind])
	seen[id] = true


func step(kind: String) -> void:
	var r := route(qm.main_quest())
	check(r.kind == kind and r.ok, "%s -> %s (expected %s)" % [qm.main_quest().id, r.kind, kind])


func grow(plot: Node, crop: String) -> void:
	if gs.get_count("seed_" + crop) == 0:
		farm.buy_seed(crop)
	plot.plant(crop)
	for i in 4:
		farm.refill_can()
		plot.water()
		plot.fast_forward(1000)
		if plot.get_state() == "ripe":
			plot.harvest()
			return
	check(false, "grow " + crop)


func _run() -> void:
	gs = root.get_node("GameState")
	ui = root.get_node("UI")
	gs.reset_game()
	gs.set_flag("tutorial_done", true)
	Engine.set_meta("story_auto", false)
	await load_map("island")
	for id in ["d_drive500", "d_pet3", "d_feed2"]:
		check(not QD.is_available(QD.get_daily(id)), id + " locked at start")
	goal("m_walk")
	gs.emit_event("walk", {"meters":30})
	goal("m_jump")
	for i in 5:
		gs.emit_event("jump", {})
	goal("m_buy_seed")
	farm.buy_seed("carrot", 3)
	goal("m_plant")
	for i in 3:
		farm.plots[i].plant("carrot")
	goal("m_water")
	for i in 3:
		farm.plots[i].water()
		farm.plots[i].fast_forward(60)
	goal("m_harvest")
	for i in 3:
		farm.plots[i].harvest()
	goal("m_sell")
	step("market")
	for i in 3:
		farm.sell_crop("carrot")
	goal("m_help")
	var rm := get_first_node_in_group("request_manager")
	var req: Dictionary = rm._fix({"id":"sample", "kind":"deliver", "crop":"carrot", "n":3, "villager":"Mehmet Amca", "coins":5})
	rm.get_list().append(req)
	rm.accept_request("sample")
	gs.remove_item("crop_carrot", gs.get_count("crop_carrot") - 3)
	check(route({"event":"coins_earned"}).kind != "market", "reserved delivery excluded")
	gs.add_item("crop_carrot", 1)
	check(route({"event":"coins_earned"}).kind == "market", "surplus sellable")
	check(rm.deliver_request("sample"), "hand in three carrots")
	goal("m_earn100")
	gs.remove_item("crop_carrot", gs.get_count("crop_carrot"))
	step("seedshop")
	var funds: int = gs.coins
	gs.spend_coins(funds, "developer")
	step("villager")
	gs.add_coins(funds, "developer")
	var before: int = qm.main_progress_shown()
	var p: Node = farm.plots[0]
	farm.buy_seed("carrot")
	step("plot_empty")
	p.plant("carrot")
	gs.set_data("water_can", 0)
	step("pump")
	farm.refill_can()
	step("plot_dry")
	p.water()
	step("plot_growing")
	p.fast_forward(60)
	step("plot_ripe")
	p.harvest()
	step("market")
	farm.sell_crop("carrot", true)
	if not qm.is_completed("m_earn100"):
		step("seedshop")
		check(qm.main_progress_shown() > before, "partial sale kept")
	for i in 4:
		if qm.is_completed("m_earn100"):
			break
		grow(p, "carrot")
		farm.sell_crop("carrot", true)
	goal("m_field2")
	gs.add_coins(100000, "developer")
	farm.buy_field2()
	var home := get_first_node_in_group("house")
	goal("m_house1")
	home.upgrade_house()
	await frames(160)
	var dog := get_first_node_in_group("dog_feature")
	goal("m_dog_buy")
	dog.buy_item("puppy")
	goal("m_dog_feed")
	dog.buy_item("food")
	step("bowls")
	dog.fill_bowl("food")
	goal("m_dog_pet")
	for i in 5:
		dog.pet()
	goal("m_doghouse")
	step("petshop")
	dog.buy_item("kennel")
	goal("m_house2")
	home.upgrade_house()
	await frames(160)
	var car := get_first_node_in_group("car_feature")
	goal("m_car_buy")
	car.on_shop_select("buy")
	goal("m_drive")
	gs.emit_event("drive", {"meters":300})
	goal("m_car_up")
	car.on_shop_select("up2")
	goal("m_house3")
	home.upgrade_house()
	await frames(160)
	var boat := get_first_node_in_group("boat_feature")
	goal("m_boathouse")
	boat.build_boathouse()
	goal("m_boat_parts")
	for id in ["wood","rope","nails","oar","paint"]:
		boat.buy_part(id)
	goal("m_boat_build")
	boat.finish_build()
	goal("m_trailer")
	boat.buy_trailer()
	boat.hitch(true)
	goal("m_boat_launch")
	boat.launch(true)
	await frames(210)
	goal("m_boat_row")
	boat.finish_row()
	check(qm.state_value("boat_rowed") == 1, "saved rowing")
	goal("m_pumpkin")
	step("seedshop")
	grow(p, "pumpkin")
	if not qm.is_completed("m_pumpkin"):
		grow(p, "pumpkin")
	goal("m_sail_cloth")
	boat.trade_sail_cloth()
	goal("m_boat2")
	gs.add_item("boat_wood", 4)
	boat.upgrade_sv2()
	goal("m_travel")
	for i in 2:
		home.upgrade_house()
		await frames(160)
	check(qm.is_side_done("m_house5"), "side quest house level 5")
	for id in ["d_drive500", "d_pet3", "d_feed2"]:
		check(QD.is_available(QD.get_daily(id)), id + " available after purchase")
	dailies()
	gs.emit_event("travel", {"map":"autumn"})
	await load_map("autumn")
	await autumn()
	print("RESULT: ALL PASS" if not fails else "RESULT failures=%d" % fails)
	quit(1 if fails else 0)


func autumn() -> void:
	for dq in QD.DAILY_POOL:
		check(route(dq).ok, "autumn " + dq.id)
	goal("m_barn")
	var an := get_first_node_in_group("animals_feature")
	an.build_barn()
	goal("m_egg")
	an.buy_animal("chicken")
	var a: Node = an.animals[0]
	gs.add_item("animal_feed",20)
	for i in 6:
		an.feed_animal(a)
		a.data.ready_at = gs.now()-1
		an.refresh_one(a)
		an.collect_animal(a)
		if i == 0:
			goal("m_feed_animals")
	goal("m_fish1")
	var h := get_first_node_in_group("harbor_feature")
	h.add_catch("hamsi")
	goal("m_fish_sell")
	h.sell_fish("hamsi")
	step("fish")
	for i in 2:
		h.add_catch("hamsi")
	h.sell_fish("hamsi",2)
	goal("m_album4")
	for id in ["sardalya","istavrit","cipura"]:
		h.add_catch(id)
	check(qm.state_value("album") == 4, "saved album")
	goal("m_ship1")
	ship(h)
	goal("m_rod2")
	h.upgrade_rod()
	check(qm.state_value("rod_level") == 2, "saved rod")
	goal("m_ship3")
	for i in 3:
		ship(h)
	goal("m_a2_riza")
	talk("riza")
	goal("m_a2_village")
	gs.get_player().global_position = route(qm.main_quest()).pos + Vector3.UP * 0.3
	await frames(50)
	goal("m_a2_smoke")
	gs.add_item(HD.item_id("hamsi"),9)
	h.start_smoke()
	h.save.smoke[0] = gs.now()-1
	h.collect_smoke()
	goal("m_a2_bait")
	gs.emit_event("fish_cast", {"bait":"shrimp"})
	h.add_catch("hamsi")
	check(qm.main_progress_shown() == 0, "no credit for cast or worm")
	h.buy_bait("shrimp")
	for i in 3:
		h.add_catch("hamsi","pier",-1,"shrimp")
	goal("m_a2_deep")
	h.add_catch("kalkan","deep")
	goal("m_a2_harbor3")
	for i in 8:
		if h.stars() >= 8:
			break
		ship(h)
	goal("m_a2_lamp")
	h.buy_lamp_glass()
	gs.add_item(HD.SMOKE_ITEM,3)
	h.make_lamp_oil()
	h.repair_lamp()
	goal("m_a2_album12")
	for id in HD.FISH_ORDER:
		if h.album_count() < 12 and not h.save.album.has(id):
			h.add_catch(id)
	goal("m_a2_boat3")
	var boat := get_first_node_in_group("boat_feature")
	boat.yard_buy("cabin")
	boat.yard_buy("bow")
	boat.yard_put("lamp")
	boat.upgrade_sv3()
	goal("m_a2_sail")
	gs.emit_event("travel", {"map":"winter"})
	await load_map("winter")
	for dq in QD.DAILY_POOL:
		check(route(dq).ok, "winter " + dq.id)
	goal("m_w_arrive")
	gs.get_player().global_position = Vector3(0,gs.ground_y(0,16)+0.5,16)
	await frames(45)
	goal("m_w_findik")
	talk("findik")
	goal("m_w_nine")
	talk("nine")
	goal("m_w_lighthouse")
	gs.get_world().find_child("Spot_lighthouse",true,false).interacted.emit(gs.get_player())
	check(qm.is_completed("m_w_lighthouse") and seen.size() == QD.MAIN.size(), "all %d main quests" % seen.size())


func talk(id: String) -> void:
	for v in get_nodes_in_group("villagers"):
		if v.data.get("id","") == id:
			gs.get_player().global_position = v.global_position + Vector3.BACK
			v.talk(gs.get_player())
			return
	check(false, "missing NPC " + id)


func ship(h: Node) -> void:
	if h.ship_at(0).is_empty():
		h._spawn_ship(0,false)
	for line in h.ship_at(0).lines:
		gs.add_item(HD.line_item(line),int(line.n))
	h.give_all_to_ship(0)


func dailies() -> void:
	var actions := {
		"d_harvest10":["harvest", {"count":10}, 1],
		"d_sell150":["sell", {"coins":150}, 1],
		"d_pet3":["dog_pet", {}, 3],
		"d_drive500":["drive", {"meters":500}, 1],
		"d_strawberry5":["plant", {"crop":"strawberry"}, 5],
		"d_push3":["push_prop", {}, 3],
		"d_water8":["water", {}, 8],
		"d_plant5":["plant", {"crop":"carrot"}, 5],
		"d_jump20":["jump", {}, 20],
		"d_walk200":["walk", {"meters":200}, 1],
		"d_feed2":["dog_feed", {}, 2],
		"d_neighbor2":["request_done", {}, 2],
		"d_earn200":["coins_earned", {"amount":200,"reason":"sell"}, 1],
	}
	for dq in QD.DAILY_POOL:
		qm._q.daily_ids = [dq.id]
		qm._q.daily_progress = {}
		qm._q.daily_claimed = {}
		qm.set_guide_quest(dq.id)
		var r := route(dq)
		check(r.ok and r.kind != "square", "%s route=%s" % [dq.id, r.kind])
		var action: Array = actions[dq.id]
		for i in action[2]:
			gs.emit_event(action[0],action[1])
		var before: int = gs.coins
		qm._claim_daily_quest(dq.id)
		qm._claim_daily_quest(dq.id)
		check(gs.coins == before + gs.island_earn(dq.coins), dq.id + " exactly one payout")
	qm.set_guide_quest("")
