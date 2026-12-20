extends SceneTree
## Run: godot --headless --path . --script res://tests/test_companions.gd -- --profile=magaza
## Cat follows on every island, hat on the player, car skins (rainbow / Yıldız Turbo).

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


func _load_map(map_id: String) -> Node:
	gs.call("set_data", "current_map", map_id)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(8)
	return main


func _run() -> void:
	StoreData = load("res://scripts/features/store/store_data.gd")
	gs = root.get_node("GameState")
	ui = root.get_node("UI")
	gs.call("reset_game")
	gs.call("set_level", "car_level", 5)
	StoreData.grant("pet_cat")
	StoreData.grant("hat_crown")
	StoreData.grant("car_legend")
	StoreData.grant("car_paint_rainbow")
	StoreData.equip("pet_cat")
	StoreData.equip("hat_crown")
	StoreData.equip("car_paint_rainbow")
	var main := await _load_map("island")
	var comp: Node = get_first_node_in_group("companions")
	_check(comp != null, "companions loaded on Ada 1")
	var player: Node3D = gs.call("get_player")
	await _frames(40)
	_check(bool(comp.call("has_cat")), "cat spawned")
	var cat: Node3D = comp.get("cat")
	var d0 := cat.global_position.distance_to(player.global_position)
	_check(d0 < 8.0, "cat near the player (%.1f m)" % d0)
	# hat on the head
	var torso: Node3D = player.get("_torso")
	_check(torso != null and torso.get_node_or_null("StoreHat") != null, "hat on the player's head")
	_check(str(torso.get_node("StoreHat").get_meta("hat_id")) == "hat_crown", "crown is worn")
	StoreData.grant("hat_captain")
	StoreData.equip("hat_captain")
	await _frames(3)
	var captain := torso.get_node("StoreHat")
	_check(captain.get_meta("hat_id") == "hat_captain" and captain.get_child_count() >= 4, "captain cap replaces crown on head")
	StoreData.equip("hat_crown")
	# car skin
	var cf: Node = get_first_node_in_group("car_feature")
	var model: Node3D = (cf.get("vehicle") as Node).get("model")
	var skin := model.get_node_or_null("StoreSkin")
	_check(skin != null and str(skin.get_meta("skin")) == "rainbow", "rainbow paint on the car")
	StoreData.equip("car_legend")
	comp.call("_refresh_all")
	skin = model.get_node_or_null("StoreSkin")
	_check(skin != null and str(skin.get_meta("skin")) == "legend", "Yıldız Turbo skin on a level 5 car")
	var both := skin.get_child_count()
	StoreData.unequip("car_paint")
	comp._refresh_all()
	var plain := model.get_node("StoreSkin").get_child_count()
	_check(both > plain and plain > 0, "rainbow bands visible with turbo stars and wing")
	StoreData.equip("car_paint_rainbow")
	gs.call("set_level", "car_level", 3)
	comp.call("_refresh_all")
	skin = model.get_node_or_null("StoreSkin")
	_check(skin != null and str(skin.get_meta("skin")) == "rainbow", "below level 5 only the paint shows")
	gs.call("set_level", "car_level", 5)
	# follows
	player.call("teleport", player.global_position + Vector3(40, 1, 0))
	await _frames(10)
	var d1 := cat.global_position.distance_to(player.global_position)
	_check(d1 < 8.0, "cat catches up after a far teleport (%.1f m)" % d1)
	# stroke
	var strokes0 := int(StoreData.companions()["pets"])
	comp.call("_on_stroke")
	_check(int(StoreData.companions()["pets"]) == strokes0 + 1, "stroking counts")
	# take it off
	StoreData.unequip("pet")
	comp.call("_refresh_all")
	await _frames(2)
	_check(not bool(comp.call("has_cat")), "unequipped cat is gone")
	StoreData.equip("pet_cat")
	# rabbit and pony replace the cat (one companion at a time)
	StoreData.grant("pet_rabbit")
	StoreData.grant("pet_pony")
	StoreData.equip("pet_rabbit")
	comp.call("_refresh_all")
	_check(not bool(comp.call("has_cat")) and bool(comp.call("has_pet")) and str(comp.get("pet_kind")) == "rabbit", "rabbit replaces the cat")
	StoreData.equip("pet_pony")
	comp.call("_refresh_all")
	_check(str(comp.get("pet_kind")) == "pony" and bool(comp.call("has_pet")), "pony replaces the rabbit")
	await _frames(2)
	_check(str(comp.get("pet").name) == "Pony" and comp.get_node_or_null("Pony") != null, "pet node name stays clean (%s)" % str(comp.get("pet").name))
	await _frames(18)
	var pony: Node3D = comp.get("pet")
	_check(pony.global_position.distance_to(player.global_position) < 8.0, "pony follows the player")
	StoreData.equip("pet_cat")
	comp.call("_refresh_all")

	# cat collects ripe crops nearby (6 m), at most 2 per round
	var farm: Node = get_first_node_in_group("farm")
	var plots: Array = farm.call("all_plots")
	var p0: Node3D = plots[0]
	var p1: Node3D = plots[1]
	var pl2: Node3D = plots[2]
	for pl in [p0, p1, pl2]:
		pl.set("data", {"crop": "carrot", "w": 3, "t": gs.call("now") - 100000.0})
		pl.call("refresh")
	_check(str(p0.call("get_state")) == "ripe", "test crop is ripe")
	comp.get("pet").global_position = p0.global_position + Vector3(1, 0, 0)
	var picked := []
	gs.game_event.connect(func(ev: String, detail: Dictionary) -> void:
		if ev == "pet_collect":
			picked.append(detail.count))
	var carrots: int = gs.get_count("crop_carrot")
	var got := int(comp.call("cat_collect"))
	_check(picked == [2] and gs.get_count("crop_carrot") >= carrots + 4, "cat reports two harvests and delivers crops to bag")
	_check(got == 2 and str(p0.call("get_state")) == "empty", "cat harvested 2 ripe plots (%d)" % got)
	var far_plot: Node3D = plots[5]
	far_plot.set("data", {"crop": "carrot", "w": 3, "t": gs.call("now") - 100000.0})
	comp.get("pet").global_position = far_plot.global_position + Vector3(30, 0, 0)
	comp.call("cat_collect")
	_check(str(far_plot.call("get_state")) == "ripe", "cat ignores plots out of range")

	# rabbit: nearby growing plots get 10 % faster
	StoreData.equip("pet_rabbit")
	comp.call("_refresh_all")
	var pg: Node3D = plots[3]
	pg.set("data", {"crop": "carrot", "w": 1, "t": gs.call("now")})
	pg.call("refresh")
	_check(str(pg.call("get_state")) == "growing", "plot is growing")
	var prog0 := float(pg.call("get_progress"))
	comp.get("pet").global_position = pg.global_position + Vector3(1, 0, 1)
	var helped := int(comp.call("rabbit_boost", 10.0))
	var prog1 := float(pg.call("get_progress"))
	_check(helped >= 1 and prog1 - prog0 >= 0.9, "rabbit boosts the growth clock by 10%% of 10 s (+%.2f s)" % (prog1 - prog0))
	comp.get("pet").global_position = pg.global_position + Vector3(40, 0, 0)
	# get_progress() includes wall time. Only fast_forward changes the stored phase start.
	var start_before: float = pg.get("data")["t"]
	comp.call("rabbit_boost", 10.0)
	_check(float(pg.get("data")["t"]) == start_before, "no boost when the rabbit is far")
	StoreData.equip("pet_cat")
	comp.call("_refresh_all")

	# home decor
	StoreData.grant("decor_home")
	comp.call("_refresh_all")
	_check(comp.get_node_or_null("HomeDecor") != null, "home decor pack appears")
	var decor := comp.get_node("HomeDecor")
	_check(decor.get_child_count() == 2 and decor.get_child(1).get_child_count() > 0, "fountain and flower arch")
	main.queue_free()
	await _frames(4)

	# every island
	for map_id in ["autumn"]:
		var m2 := await _load_map(map_id)
		var c2: Node = get_first_node_in_group("companions")
		var p2: Node3D = gs.call("get_player")
		await _frames(40)
		_check(c2 != null and bool(c2.call("has_cat")), "cat on %s too" % map_id)
		var t2: Node3D = p2.get("_torso")
		_check(t2.get_node_or_null("StoreHat") != null, "hat on %s too" % map_id)
		_check(get_first_node_in_group("store_feature") != null, "store on %s too" % map_id)
		m2.queue_free()
		await _frames(4)
	print("RESULT: ", "FAILED" if failed else "ALL PASS")
	quit(1 if failed else 0)
