extends SceneTree
## Run: godot --headless --path . --script res://tests/test_boat_flow.gd -- --profile=agent_boat
## Owner-reported bugs: (A) trailer bought at the dealer is not asked again at the boathouse (and vice versa),
## (B) after launch exactly ONE boat on island 1 (moored at the pier berth), trial row seats the player in the boat
## and puts him back on the pier (finish + cancel), (C) Yildiz Turbo speed follows the equip state.

const BD := preload("res://scripts/features/boat/boat_data.gd")

var gs: Node
var ui: Node
var failed := false
var main: Node
var SD: GDScript


func _init() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true


func _load_map(map: String) -> void:
	gs.set_data("current_map", map)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(8)


func _unload() -> void:
	ui.call("close_panels")
	root.remove_child(main)
	main.free()
	await _frames(3)


func _close() -> void:
	ui.call("close_panels")
	for n in root.find_children("Celebrate*", "", true, false):
		n.queue_free()


func _boat_count() -> int:
	# the player's boats on island 1: boat.gd's moored node + every boat model travel.gd drew at a berth
	var n := get_nodes_in_group("player_boat").size()
	var tr := get_first_node_in_group("travel")
	if tr != null:
		for bd in tr.get("_berths"):
			var bo: Variant = (bd as Dictionary).get("boat")
			if bo != null and is_instance_valid(bo) and (bo as Node3D).visible:
				n += 1
	return n


func _run() -> void:
	gs = root.get_node("GameState")
	ui = root.get_node("UI")
	SD = load("res://scripts/features/store/store_data.gd")
	gs.reset_game()
	gs.coins = 20000
	gs.set_level("house_level", 3)
	gs.set_level("car_level", 1)

	# ---------------- A: dealer trailer -> boathouse never asks again
	await _load_map("island")
	var b: Node = get_first_node_in_group("boat_feature")
	var cf: Node = get_first_node_in_group("car_feature")
	_check(b != null and cf != null, "boat + car features on island")
	cf.call("_refresh_owned")
	var c0: int = gs.coins
	cf.call("on_shop_select", "trailer")
	_check(gs.coins == c0 - 350, "dealer trailer costs 350")
	_check(bool(b.call("state")["trailer"]), "boat.gd knows the dealer trailer (one source of truth)")
	_check(bool(cf.call("trailer_owned")), "dealer card says Sahipsin")
	_check(bool(b.call("buy_trailer")) and gs.coins == c0 - 350, "boathouse never charges again")
	b.call("_save")
	_check(bool((gs.get_data("boat", {}) as Dictionary).get("trailer_owned", false)), "saved boat data keeps trailer_owned after a boat save")
	var again: int = gs.coins
	cf.call("on_shop_select", "trailer")
	_check(gs.coins == again, "dealer does not charge twice")
	_close()
	await _unload()

	# old save: only trailer_owned written by the dealer
	gs.set_data("boat", {"trailer_owned": true, "built": true, "boathouse": true})
	await _load_map("island")
	b = get_first_node_in_group("boat_feature")
	_check(bool(b.call("state")["trailer"]), "old save with trailer_owned only counts as owning the trailer")
	c0 = gs.coins
	_check(bool(b.call("buy_trailer")) and gs.coins == c0, "old save: no second charge")
	# dealer fallback write while boat.gd is loaded (other writer) must not be lost
	b.get("st")["trailer"] = false
	b.get("st")["trailer_owned"] = false
	gs.set_data("boat", {"trailer_owned": true})
	_check(bool(b.call("state")["trailer"]), "external write of trailer_owned is picked up by boat.gd")
	await _unload()

	# ---------------- B: launch -> one boat at the pier berth
	gs.set_data("boat", {"built": true, "boathouse": true, "trailer": true, "on_trailer": true, "level": 1})
	await _load_map("island")
	b = get_first_node_in_group("boat_feature")
	_check(bool(b.call("launch", true)), "launch")
	await _frames(3)
	await create_timer(3.4).timeout
	_check(_boat_count() == 1, "exactly one boat after launch (%d)" % _boat_count())
	var moored: Node3D = b.get("_moored")
	var berth := Vector2(-92.2, 77.3)
	_check(Vector2(moored.position.x, moored.position.z).distance_to(berth) < 0.6, "boat moors at the pier berth")
	var tr := get_first_node_in_group("travel")
	var berth_it: Interactable = (tr.get("_berths")[0] as Dictionary)["it"]
	_check(not berth_it.enabled, "travel's own interaction is off on island 1 (single prompt)")
	_close()

	# trial row: player in the boat, then back on the pier
	var player: Node3D = gs.call("get_player")
	player.call("teleport", Vector3(-88, 1.0, 74))
	_check(bool(b.call("start_row")), "row starts")
	await _frames(2)
	var seat := moored.global_transform * BD.SEAT
	_check(player.global_position.distance_to(seat) < 0.6, "player sits in the boat")
	_check(player.call("is_locked"), "player controls locked while rowing")
	var row: Node = b.get("_row")
	var far := 0.0
	for i in BD.ROW_STROKES:
		row.call("stroke", -1 if i % 2 == 0 else 1)
		await create_timer(0.4).timeout
		far = maxf(far, Vector2(moored.position.x, moored.position.z).distance_to(berth))
		_check(player.global_position.distance_to(moored.global_transform * BD.SEAT) < 0.8, "rider follows the boat (stroke %d)" % i) if i == 4 else null
	await _frames(3)
	_check(far > 5.0, "boat rows out and back (max distance %.1f)" % far)
	_check(Vector2(moored.position.x, moored.position.z).distance_to(berth) < 0.6, "boat back at the berth")
	_check(bool(b.call("state")["rowed"]), "rowed")
	_check(not player.call("is_locked"), "controls restored after rowing")
	_check(Vector2(player.global_position.x, player.global_position.z).distance_to(berth) < 6.0 and player.global_position.y > 0.2, "player back on the pier")
	_close()

	# cancel mid-way (trial not done)
	var st: Dictionary = b.call("state")
	st["rowed"] = false
	_check(bool(b.call("start_row")), "row starts again")
	(b.get("_row")).call("stroke", 1)
	await create_timer(0.4).timeout
	b.get("_row").call("cancel")
	await _frames(3)
	_check(b.get("_row") == null and not bool(st["rowed"]), "cancel: no progress saved")
	_check(not player.call("is_locked"), "cancel: controls restored")
	_check(Vector2(moored.position.x, moored.position.z).distance_to(berth) < 0.6, "cancel: boat back at the berth")
	_check(Vector2(player.global_position.x, player.global_position.z).distance_to(berth) < 6.0, "cancel: player on the pier")
	# row_ui freed from outside
	_check(bool(b.call("start_row")), "row starts a third time")
	b.get("_row").queue_free()
	await _frames(3)
	_check(not player.call("is_locked") and b.get("_row") == null, "row_ui freed: controls + state restored")
	_close()

	# level 2: one interaction -> travel menu, still exactly one boat
	st["rowed"] = true
	st["level"] = 2
	b.call("_refresh_island")
	b.call("open_moored")
	await _frames(2)
	_check(ui.call("is_panel_open"), "level 2: boat opens the Yelken aç menu")
	_close()
	_check(_boat_count() == 1, "still one boat at level 2")
	gs.save_game()
	await _unload()

	# old save launched=true: boat appears at the berth, one boat
	await _load_map("island")
	b = get_first_node_in_group("boat_feature")
	moored = b.get("_moored")
	_check(moored != null and Vector2(moored.position.x, moored.position.z).distance_to(berth) < 0.6, "reload: boat at the berth")
	_check(_boat_count() == 1, "reload: exactly one boat")
	await _unload()

	# autumn: shipyard still opens, travel berth still draws its boat
	await _load_map("autumn")
	b = get_first_node_in_group("boat_feature")
	_check(b != null and b.get("_yard") != null, "autumn: shipyard")
	tr = get_first_node_in_group("travel")
	var it2: Interactable = (tr.get("_berths")[0] as Dictionary)["it"]
	_check(it2.enabled, "autumn: travel berth interaction unchanged")
	await _unload()

	# ---------------- C: legend speed follows equip
	gs.reset_game()
	gs.set_level("car_level", 5)
	await _load_map("island")
	cf = get_first_node_in_group("car_feature")
	var veh: Node = cf.get("vehicle")
	SD.call("grant", "car_legend")
	SD.call("equip", "car_legend")
	await _frames(1)
	_check(bool(veh.get("legend")), "legend speed while equipped")
	SD.call("unequip", "car_legend")
	await _frames(1)
	_check(not bool(veh.get("legend")), "unequipped: normal speed (same as the look)")
	SD.call("equip", "car_legend")
	_check(bool(veh.get("legend")), "re-equipped: legend speed")
	SD.call("refund_item", "car_legend")
	_check(not bool(veh.get("legend")), "refunded: normal speed")
	await _unload()

	print("RESULT: ", "FAIL" if failed else "OK")
	quit(1 if failed else 0)
