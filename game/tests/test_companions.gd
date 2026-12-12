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
	# car skin
	var cf: Node = get_first_node_in_group("car_feature")
	var model: Node3D = (cf.get("vehicle") as Node).get("model")
	var skin := model.get_node_or_null("StoreSkin")
	_check(skin != null and str(skin.get_meta("skin")) == "rainbow", "rainbow paint on the car")
	StoreData.equip("car_legend")
	comp.call("_refresh_all")
	skin = model.get_node_or_null("StoreSkin")
	_check(skin != null and str(skin.get_meta("skin")) == "legend", "Yıldız Turbo skin on a level 5 car")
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
