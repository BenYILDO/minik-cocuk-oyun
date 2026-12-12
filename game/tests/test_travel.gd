extends SceneTree
## Run: godot --headless --path . --script res://tests/test_travel.gd -- --profile=travel
## Boat travel between the 3 islands (docs/HIKAYE.md 5.4): lock rules, dialog options, the house no longer
## opens island 2, old-save migration, cover timeout, island 1 -> winter -> island round trip.

const HD := preload("res://scripts/features/harbor/harbor_data.gd")

var gs: Node
var failed := false
var events: Array = []


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true


func _on_event(n: String, p: Dictionary) -> void:
	events.append([n, p])


func _ids(tr: Node) -> Array:
	var out: Array = []
	for o in tr.call("destinations"):
		out.append(str((o as Dictionary)["id"]))
	return out


func _load_map(map_id: String) -> Node:
	gs.set_data("current_map", map_id)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 8:
		await process_frame
	return main


func _free_main(main: Node) -> void:
	root.get_node("UI").close_panels()
	main.queue_free()
	for i in 3:
		await process_frame


func _run() -> void:
	gs = root.get_node("GameState")
	gs.reset_game()
	gs.game_event.connect(_on_event)

	# ---- island 1, fresh save: no boat yet
	var main := await _load_map("island")
	var tr: Node = main.find_child("Travel", true, false)
	_check(tr != null, "travel feature on island")
	_check(str(tr.get("MAP_NAMES")["winter"]) == "Kartopu Adası", "winter is Kartopu Adası")
	_check(not tr.call("has_boat_here"), "no boat on island 1 before launch")
	_check(main.find_child("BoatSign", true, false) != null, "'Kayığın burada bağlanacak' sign shown")
	_check(not tr.call("is_unlocked", "autumn"), "autumn locked without a boat")
	_check(not tr.call("is_unlocked", "winter"), "winter locked without a boat")
	_check(tr.call("is_unlocked", "island"), "island always open")
	_check((tr.call("missing_for", "autumn") as Array).size() == 2, "autumn: 2 missing steps (build+launch, sailboat)")
	_check(_ids(tr) == ["locked_autumn", "locked_winter"], "menu: both islands locked %s" % str(_ids(tr)))

	# ---- house level 5 no longer opens island 2
	var house := get_first_node_in_group("house")
	if house != null and house.has_method("_finish"):
		house.call("_finish", 5)
		_check(not (gs.get_data("unlocked_maps", []) as Array).has("autumn"), "house level 5 does not open autumn")
	root.get_node("UI").close_panels()

	# ---- level-1 rowing boat launched: boat appears, autumn still locked
	gs.set_data("boat", {"built": true, "launched": true, "level": 1})
	gs.emit_event("boat_launched", {})
	for i in 3:
		await process_frame
	_check(tr.call("has_boat_here"), "boat at the pier after launch")
	_check(main.find_child("BoatSign", true, false) == null or main.find_child("BoatSign", true, false).is_queued_for_deletion(), "sign removed after launch")
	var miss1: Array = tr.call("missing_for", "autumn")
	_check(miss1.size() == 1 and str(miss1[0]["text"]).find("yelkenli") >= 0, "autumn needs the sailboat")

	# ---- level 2 sailboat: autumn open (and remembered), winter locked with 3 reasons
	events.clear()
	gs.set_data("boat", {"built": true, "launched": true, "level": 2})
	gs.emit_event("boat_upgraded", {"level": 2})
	for i in 3:
		await process_frame
	_check(tr.call("is_unlocked", "autumn"), "autumn open with boat level 2")
	_check((gs.get_data("unlocked_maps", []) as Array).has("autumn"), "autumn added to unlocked_maps")
	var got_unlock := false
	for e in events:
		if e[0] == "map_unlocked" and str(e[1].get("map")) == "autumn":
			got_unlock = true
	_check(got_unlock, "map_unlocked {autumn} emitted")
	_check((tr.call("missing_for", "winter") as Array).size() == 3, "winter: boat 3 + harbor 3 + lighthouse missing")
	_check(_ids(tr) == ["autumn", "locked_winter"], "menu: autumn open, winter locked")

	# ---- winter rule pieces one by one
	gs.set_data("boat", {"built": true, "launched": true, "level": 3})
	_check(not tr.call("is_unlocked", "winter"), "boat 3 alone is not enough")
	gs.set_data("harbor", {"stars": int(HD.LEVEL_STARS[2])})
	_check(int(tr.call("harbor_level")) >= 3, "harbor level 3 from save")
	_check(not tr.call("is_unlocked", "winter"), "boat 3 + harbor 3 without lighthouse: locked")
	gs.set_flag("lighthouse_lit", true)
	_check(tr.call("is_unlocked", "winter"), "boat 3 + harbor 3 + lighthouse: winter open")
	gs.set_data("harbor", {"stars": 0})
	_check(not tr.call("is_unlocked", "winter"), "harbor level 1: winter locked again (not yet in unlocked_maps)")
	gs.set_data("harbor", {"stars": int(HD.LEVEL_STARS[2])})

	# ---- locked option opens the reasons dialog, not a trip
	gs.set_flag("lighthouse_lit", false)
	tr.call("_on_choice", "locked_winter")
	var ui := root.get_node("UI")
	_check(ui.call("is_modal_open") if ui.has_method("is_modal_open") else true, "locked choice shows reasons")
	_check(str(gs.get_data("current_map", "")) == "island", "locked choice does not travel")
	root.get_node("UI").close_panels()
	gs.set_flag("lighthouse_lit", true)

	# ---- cover timeout: a transition that never covers does not hang the trip
	var dummy := Node.new()
	dummy.add_user_signal("covered")
	root.add_child(dummy)
	var t0 := Time.get_ticks_msec()
	await tr.call("_wait_covered", dummy)
	var waited := Time.get_ticks_msec() - t0
	_check(waited >= 2500 and waited < 4500, "cover wait times out after ~3 s (%d ms)" % waited)
	dummy.queue_free()

	# ---- sail island -> winter
	events.clear()
	tr.call("sail_to", "winter")
	for i in 240:
		await process_frame
		if str(gs.get_data("current_map", "")) == "winter":
			break
	_check(str(gs.get_data("current_map", "")) == "winter", "sailed to winter")
	var travel_ev := false
	for e in events:
		if e[0] == "travel" and str(e[1].get("map")) == "winter":
			travel_ev = true
	_check(travel_ev, "travel {map: winter} emitted")
	_check((gs.get_data("unlocked_maps", []) as Array).has("winter"), "winter remembered in unlocked_maps")
	if Engine.has_meta("travel_title"):
		Engine.remove_meta("travel_title")
	Transition_cleanup()
	await _free_main(main)

	# ---- winter map: boat at BoatSpot, every way back is open
	main = await _load_map("winter")
	tr = main.find_child("Travel", true, false)
	_check(tr != null, "travel feature on winter")
	var spot := main.find_child("BoatSpot", true, false) as Node3D
	_check(spot != null, "winter BoatSpot")
	var boat := tr.get("_boat") as Node3D
	_check(boat != null and spot != null and boat.global_position.distance_to(spot.global_position) < 1.0, "boat moored at the winter BoatSpot")
	_check(_ids(tr) == ["island", "autumn"], "winter menu: island + autumn open %s" % str(_ids(tr)))
	# boat.gd (Paket 2) floating its own "player_boat" next to the berth: travel does not draw a second boat
	var ext := Node3D.new()
	ext.add_to_group("player_boat")
	main.add_child(ext)
	if spot != null:
		ext.global_position = spot.global_position + Vector3(4, 0, 0)
	tr.call("_refresh_boats")
	_check(tr.get("_boat") == null, "no duplicate boat when boat.gd already moors one here")
	ext.queue_free()
	await process_frame
	tr.call("_refresh_boats")
	_check(tr.get("_boat") != null, "own boat back when no other boat is near")
	# going back stays free even if the harbor rule would fail now
	gs.set_flag("lighthouse_lit", false)
	_check(tr.call("is_unlocked", "island") and tr.call("is_unlocked", "autumn"), "return trips always free")
	tr.call("sail_to", "island")
	for i in 240:
		await process_frame
		if str(gs.get_data("current_map", "")) == "island":
			break
	_check(str(gs.get_data("current_map", "")) == "island", "sailed back to island")
	Transition_cleanup()
	await _free_main(main)

	# ---- old save migration: autumn already open -> launched sailboat, island stays open
	var blob: Dictionary = gs.call("_migrate", {"coins": 10, "inventory": {}, "data": {"unlocked_maps": ["autumn"]}})
	var bd: Dictionary = blob["data"].get("boat", {})
	_check(int(bd.get("level", 0)) == 2 and bool(bd.get("launched", false)), "migration: autumn save -> boat level 2 launched")
	_check((blob["data"]["story"]["pieces"] as Array).has(1), "migration: map piece 1")
	var blob2: Dictionary = gs.call("_migrate", {"data": {"unlocked_maps": ["autumn", "winter"], "boat": {"level": 1, "color": 3}}})
	_check(int(blob2["data"]["boat"]["level"]) == 3 and int(blob2["data"]["boat"]["color"]) == 3, "migration: winter save -> level 3, keeps paint")
	var blob3: Dictionary = gs.call("_migrate", {"data": {"unlocked_maps": "bad"}})
	_check(typeof(blob3["data"]["unlocked_maps"]) == TYPE_ARRAY, "migration: bad unlocked_maps type fixed")

	gs.set_data("current_map", "island")
	gs.reset_game()
	print("RESULT ", "FAIL" if failed else "OK")
	quit(1 if failed else 0)


func Transition_cleanup() -> void:
	for n in root.get_children():
		if n.get_script() != null and str((n.get_script() as Script).resource_path).ends_with("transition.gd"):
			n.queue_free()
