extends SceneTree
## Run: godot --headless --path . --script res://tests/test_boat.gd -- --profile=boat
## Boat chain (HIKAYE 2.3-2.6, 5.5): data + migration, boathouse, parts (inventory / coins / crops), hammer build,
## trailer, hitch (car distance), launch block without trailer, launch -> flag + lamp, row, sv2 -> autumn,
## autumn shipyard sv3, walk-in boathouse, draw-call budget, icons.

const BD := preload("res://scripts/features/boat/boat_data.gd")
const Icons := preload("res://scripts/core/icons.gd")

var gs: Node
var ui: Node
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


func _has_event(n: String) -> bool:
	for e in events:
		if e[0] == n:
			return true
	return false


func _load_map(map: String) -> Node:
	gs.set_data("current_map", map)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(8)
	return get_first_node_in_group("boat_feature")


func _unload() -> void:
	ui.call("close_panels")
	root.remove_child(main)
	main.free()
	await _frames(3)


func _close() -> void:
	ui.call("close_panels")
	for n in root.find_children("Celebrate*", "", true, false):
		n.queue_free()


func _run() -> void:
	gs = root.get_node("GameState")
	ui = root.get_node("UI")
	gs.reset_game()
	gs.game_event.connect(_on_event)

	# ---------------- pure data + migration
	var d0 := BD.normalize(null, [])
	_check(int(d0["level"]) == 0 and not bool(d0["boathouse"]) and d0["parts"].size() == 5, "default state")
	var mig := BD.normalize({"boathouse": true}, ["island", "autumn"])
	_check(int(mig["level"]) == 2 and bool(mig["launched"]) and BD.parts_complete(mig), "migration: autumn unlocked -> level 2 launched boat")
	var part := BD.normalize({"parts": {"wood": 3}}, [])
	_check(int(part["parts"]["wood"]) == 3 and part["parts"].has("paint"), "normalize keeps partial parts + fills missing")
	var blob: Dictionary = gs.call("_migrate", {"data": {"unlocked_maps": ["island", "autumn"]}})
	_check(int(blob["data"]["boat"]["level"]) == 2 and bool(blob["data"]["flags"]["boat_launched"]), "GameState._migrate writes boat + flag for old island-2 saves")
	var blob2: Dictionary = gs.call("_migrate", {"data": {"house_level": 3}})
	_check(not blob2["data"].has("boat"), "GameState._migrate leaves fresh saves alone")
	_check(BD.next_step(d0, 1) == "Evini 3. seviye yap" and BD.next_step(d0, 3) == "Kayıkhaneyi kur", "next_step hints")
	_check(Icons.tex("bp_wood") != null and Icons.resolve("boat_rope") == "bp_rope" and Icons.resolve("Kayığı tak") == "boat", "procedural part icons + prompt icons")

	# ---------------- island: lot + boathouse
	gs.set_level("house_level", 2)
	gs.coins = 20000
	var b: Node = await _load_map("island")
	_check(b != null, "boat feature instanced on island")
	if b == null:
		_finish()
		return
	var plot_ia: Interactable = b.get("_plot_ia")
	_check(not plot_ia.enabled, "boathouse lot hidden below house level 3")
	_check(not bool(b.call("build_boathouse")), "cannot build boathouse below house level 3")
	gs.set_level("house_level", 3)
	gs.emit_event("house_upgrade", {"level": 3})
	await _frames(2)
	_check(plot_ia.enabled, "lot appears at house level 3")
	var c0: int = gs.coins
	_check(bool(b.call("build_boathouse")) and gs.coins == c0 - BD.BOATHOUSE_PRICE, "boathouse costs 1000")
	_check(_has_event("boathouse_build") and not plot_ia.enabled, "boathouse_build event, lot marker gone")
	_close()
	# walk-in: player inside the boathouse -> roof hidden, indoor; collision door gap
	var player: Node3D = gs.call("get_player")
	var lot: Node3D = b.get("_lot")
	var door_out := lot.to_global(Vector3(0, 0.3, BD.BOATHOUSE_SIZE.y * 0.5 + 2.5))
	player.call("teleport", door_out)
	await _frames(3)
	var space := (player as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(lot.to_global(Vector3(0, 1.0, BD.BOATHOUSE_SIZE.y * 0.5 + 2.0)), lot.to_global(Vector3(0, 1.0, 2.6)))
	q.collision_mask = 1
	_check(space.intersect_ray(q).is_empty(), "door gap is open (no wall in the doorway)")
	var q2 := PhysicsRayQueryParameters3D.create(lot.to_global(Vector3(3.0, 1.0, BD.BOATHOUSE_SIZE.y * 0.5 + 2.0)), lot.to_global(Vector3(3.0, 1.0, 0.5)))
	q2.collision_mask = 1
	_check(not space.intersect_ray(q2).is_empty(), "front wall beside the door blocks")
	player.call("teleport", lot.to_global(Vector3(1.8, 0.4, 2.8)))
	await create_timer(0.6).timeout
	_check(bool(b.call("is_player_inside")) and not (b.get("_roof") as Node3D).visible, "walking in -> inside, roof hidden")
	player.call("teleport", door_out)
	await create_timer(0.6).timeout
	_check(not bool(b.call("is_player_inside")) and (b.get("_roof") as Node3D).visible, "walking out -> roof back")
	# draw calls: boathouse + boat + interior meshes (each MeshInstance3D = 1 surface, shared material)
	var dc := 0
	for mi in (b.get("_house_root") as Node).find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).mesh != null and (mi as MeshInstance3D).visible:
			dc += (mi as MeshInstance3D).mesh.get_surface_count()
	for s3 in (b.get("_house_root") as Node).find_children("*", "Sprite3D", true, false):
		dc += 1
	for l3 in (b.get("_house_root") as Node).find_children("*", "Label3D", true, false):
		dc += 1
	print("boathouse draw calls ~", dc)
	_check(dc < 25, "boathouse + boat < 25 draw calls (%d)" % dc)

	# chest -> map piece 1
	b.call("open_chest")
	_check(bool(b.call("state")["chest"]) and _has_event("map_piece"), "old chest -> map_piece event")
	_close()

	# ---------------- parts: inventory, coins, crops
	_check(not bool(b.call("start_build")), "cannot build with missing parts")
	gs.add_item("boat_rope", 1)
	_check(bool(b.call("put_part", "rope")) and gs.get_count("boat_rope") == 0, "rope from inventory -> bench")
	gs.add_item("crop_corn", 8)
	_check(bool(b.call("trade_woodpile")) and gs.get_count("boat_wood") == 6, "woodpile: 8 corn -> 6 planks")
	_check(bool(b.call("put_part", "wood")), "planks -> bench")
	gs.emit_event("tag_win", {})
	_check(gs.get_count("boat_nails") == 1 and bool(b.call("put_part", "nails")), "park game reward -> nails")
	c0 = gs.coins
	_check(bool(b.call("buy_part", "oar")) and gs.coins == c0 - int(BD.part("oar")["coins"]), "oars bought on the board")
	_check(bool(b.call("buy_part", "paint", 1)) and int(b.call("state")["color"]) == 1, "paint bought with colour choice")
	_check(BD.parts_complete(b.call("state")), "all 5 parts on the bench")
	var items: Array = b.call("bench_items")
	var build_ok := false
	for it in items:
		if it["id"] == "build" and not bool(it.get("disabled", false)):
			build_ok = true
	_check(build_ok, "bench panel offers 'Kayığı yap'")
	# hammer mini game via its touch button handler
	_check(bool(b.call("start_build")), "hammer mini game starts")
	var row: Node = b.get("_row")
	for i in BD.BUILD_HITS:
		row.call("stroke", 0)
	await _frames(2)
	_check(bool(b.call("state")["built"]) and int(b.call("level")) == 1 and _has_event("boat_built"), "6 hammer taps -> boat built (level 1)")
	_close()

	# ---------------- trailer, hitch, launch
	_check(not bool(b.call("launch", true)), "launch blocked without the trailer")
	_check(not bool(b.call("buy_trailer")), "trailer needs a car")
	gs.set_level("car_level", 1)
	var cf: Node = get_first_node_in_group("car_feature")
	if cf != null and cf.has_method("_refresh_owned"):
		cf.call("_refresh_owned")
	await _frames(2)
	_check(bool(b.call("buy_trailer")) and bool(b.call("state")["trailer"]), "trailer bought (350)")
	await _frames(1)
	_check(b.get("_parked_trailer") != null, "trailer parked by the boathouse")
	var veh: Node3D = cf.get("vehicle") if cf != null else null
	_check(veh != null, "car vehicle found")
	if veh != null:
		veh.call("place", Vector3(0, gs.ground_y(0, 6) + 0.3, 6), 0.0)
		await _frames(2)
		_check(not bool(b.call("hitch")), "hitch refused while the car is far away")
		var hs := BD.HITCH_SPOT
		veh.call("place", Vector3(hs.x, gs.ground_y(hs.x, hs.y) + 0.3, hs.y), 0.0)
		await _frames(2)
		_check(bool(b.call("hitch")), "hitch with the car at the boathouse door")
		_check(bool(b.call("trailer_attached")) and veh.find_child("BoatTrailer", true, false) != null, "trailer + boat follow the car (child of vehicle)")
		_check(_has_event("boat_hitch") and b.get("_parked_trailer") == null, "boat_hitch event, parked trailer gone")
		_check(not bool(b.call("launch")), "launch refused far from the ramp")
		var rt := BD.RAMP_TOP
		veh.call("place", Vector3(rt.x, gs.ground_y(rt.x, rt.y) + 0.3, rt.y + 3.0), 0.0)
		await _frames(2)
		_check(bool(b.call("launch")), "launch at the ramp")
	else:
		b.call("hitch", true)
		b.call("launch", true)
	await create_timer(3.4).timeout
	var stt: Dictionary = b.call("state")
	_check(bool(stt["launched"]) and not bool(stt["on_trailer"]) and gs.call("get_flag", "boat_launched"), "launched: flag boat_launched")
	_check(_has_event("boat_launch") and _has_event("boat_launched"), "boat_launch + boat_launched events")
	_check(bool(b.call("lamp_lit")), "pier lantern is lit")
	_check(not bool(b.call("trailer_attached")), "trailer detached after launch")
	var moored: Node3D = b.get("_moored")
	_check(moored != null and Vector2(moored.position.x, moored.position.z).distance_to(BD.MOOR_ISLAND) < 1.0, "boat floats at the mooring")
	_close()

	# ---------------- trial row
	_check(bool(b.call("start_row")), "row mini game starts")
	row = b.get("_row")
	var n := 0
	while is_instance_valid(row) and not bool(row.get("done")) and n < 40:
		row.call("stroke", -1 if n % 2 == 0 else 1)
		n += 1
	await _frames(2)
	_check(n == BD.ROW_STROKES and bool(b.call("state")["rowed"]) and _has_event("boat_row"), "alternating strokes finish the trial row (%d)" % n)
	_close()

	# ---------------- sv2
	_check(not bool(b.call("upgrade_sv2")), "sv2 blocked without sail cloth + wood")
	gs.add_item("crop_pumpkin", 3)
	_check(bool(b.call("trade_sail_cloth")) and gs.get_count("sail_cloth") == 1, "3 pumpkins -> sail cloth")
	gs.add_item("crop_corn", BD.SV2_WOOD_CORN)
	_check(bool(b.call("trade_woodpile")) and gs.get_count("boat_wood") >= 4, "woodpile: corn -> 4 planks for sv2")
	c0 = gs.coins
	_check(bool(b.call("upgrade_sv2")) and int(b.call("level")) == 2 and gs.coins == c0 - int(BD.SV2["coins"]), "sv2 Yelkenli: 1500 + cloth + 4 planks")
	_check((gs.get_data("unlocked_maps", []) as Array).has("autumn") and _has_event("boat_upgraded"), "sv2 unlocks autumn, boat_upgraded event")
	_check(int((gs.get_data("boat", {}) as Dictionary).get("level", 0)) == 2, "GameState data.boat.level == 2")
	_close()
	gs.save_game()
	await _unload()

	# ---------------- reload island: state persists
	b = await _load_map("island")
	_check(b != null and b.get("_moored") != null and bool(b.call("lamp_lit")) and b.get("_house_root") != null, "reload: boathouse, moored boat, lamp")
	await _unload()

	# ---------------- autumn shipyard: sv3
	b = await _load_map("autumn")
	_check(b != null and b.get("_yard") != null, "shipyard on autumn map")
	if b != null:
		_check(b.get("_moored") != null, "player boat shown at the shipyard")
		_check(not bool(b.call("upgrade_sv3")), "sv3 blocked without parts")
		gs.add_item("smoked_fish", BD.CABIN_FISH)
		_check(bool(b.call("yard_trade_cabin")), "6 smoked fish -> cabin planks")
		gs.add_item("iron_bow", 1)
		_check(bool(b.call("yard_put", "bow")), "iron bow from inventory")
		_check(bool(b.call("yard_buy", "lamp")), "boat lamp bought (alternative)")
		c0 = gs.coins
		_check(bool(b.call("upgrade_sv3")) and int(b.call("level")) == 3 and gs.coins == c0 - int(BD.SV3["coins"]), "sv3 Kabinli Yelkenli")
		_close()
	await _unload()
	_finish()


func _finish() -> void:
	print("RESULT: ", "FAIL" if failed else "OK")
	quit(1 if failed else 0)
