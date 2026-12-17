extends SceneTree
## Run: godot --headless --path . --script res://tests/test_island3_world.gd -- --profile=isl3
## Island 3 "Kartopu Adası" (map "winter") layout sanity: world + every region exists, heights (flat square,
## sled hill, water at the BoatSpot), no trees on paths / in the square, placeholder spots, spawn, walking,
## the boundary keeps the player on the island, and the boat back home is there.

const WL := preload("res://scripts/world3/winter_layout.gd")

var gs: Node
var failed := false


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true


func _rn(p: Vector3) -> float:
	return pow(pow(absf(p.x), 4.0) + pow(absf(p.z), 4.0), 0.25) / WL.R


func _run() -> void:
	gs = root.get_node("GameState")
	gs.reset_game()
	gs.set_data("current_map", "winter")
	gs.set_flag("tutorial_done", true)
	gs.set_data("story", {"letters": [1.0, 2.0, 3.0, 4.0, 5], "pending": [5.0, 6, 6.0, 42], "pieces": [1.0, 1, 2.0, 3]})
	Engine.set_meta("story_auto", true)
	gs.set_data("unlocked_maps", ["autumn", "winter"])
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 8:
		await process_frame
	var w: Node = gs.get_world()
	_check(w != null and w.name == "World3", "winter map loads World3 (%s)" % str(w))
	if w == null:
		quit(1)
		return
	# ---- regions
	for n in ["Terrain", "Sea", "Pier", "PierCollider", "BoatSpot", "PlayerSpawn", "SnowyPines", "IceFloes",
			"CafeSquare", "Greenhouse", "SnowmanGarden", "FrozenLake", "ForestCabin", "SledHill", "NorthCape",
			"NorthLighthouseLamp", "Terrace", "WarmGlow", "WinterSpots", "BoundaryWalls", "WorldEnvironment"]:
		_check(w.find_child(n, true, false) != null, "node " + n)
	# ---- heights
	var h_sq: float = w.call("get_height_at", WL.SQUARE.x, WL.SQUARE.y)
	var h_sq2: float = w.call("get_height_at", WL.SQUARE.x + 8.0, WL.SQUARE.y - 6.0)
	_check(absf(h_sq - WL.BANK_H) < 0.25 and absf(h_sq2 - WL.BANK_H) < 0.35, "cafe square flat (%.2f, %.2f)" % [h_sq, h_sq2])
	var h_top: float = w.call("get_height_at", WL.SLED_TOP.x, WL.SLED_TOP.y)
	var h_fin: float = w.call("get_height_at", WL.SLED_FINISH.x, WL.SLED_FINISH.y)
	_check(h_top > 9.0, "sled hill top high (%.1f m)" % h_top)
	_check(h_top - h_fin > 7.0, "sled run drops %.1f m" % (h_top - h_fin))
	var prev := h_top + 1.0
	var downhill := true
	for z in range(int(WL.SLED_START.y), int(WL.SLED_FINISH.y) + 1, 2):
		var hz: float = w.call("get_height_at", 0.0, float(z))
		if hz > prev + 0.05:
			downhill = false
		prev = hz
	_check(downhill, "sled run goes downhill all the way")
	var bs := w.find_child("BoatSpot", true, false) as Node3D
	_check(bs != null and float(w.call("get_height_at", bs.global_position.x, bs.global_position.z)) < WL.WATER_Y - 0.3, "BoatSpot in water")
	_check(float(w.call("get_water_level_at", 0.0, 0.0)) == WL.WATER_Y, "water level API")
	for k in ["CAFE", "BAKERY", "GREENHOUSE", "SNOWMAN_GARDEN", "LAKE", "CABIN", "NINE_HOUSE", "TERRACE"]:
		var p: Vector2 = (WL as GDScript).get_script_constant_map()[k]
		_check(float(w.call("get_height_at", p.x, p.y)) > 0.5, "%s on dry land" % k)
	# ---- trees keep off the square, paths and the sled run
	var bad := 0
	for tp in w.get("tree_pos"):
		var t2: Vector2 = tp
		if t2.distance_to(WL.SQUARE) < WL.SQUARE_R or float(w.call("path_dist", t2.x, t2.y)) < 3.0 \
				or (absf(t2.x) < WL.SLED_WIDTH * 0.5 + 1.0 and t2.y > WL.SLED_START.y and t2.y < WL.SLED_FINISH.y):
			bad += 1
	_check(bad == 0, "no trees on square / paths / sled run (%d bad)" % bad)
	_check((w.get("tree_pos") as Array).size() >= 50, "at least 50 snowy pines (%d)" % (w.get("tree_pos") as Array).size())
	# ---- placeholder spots
	var spots := w.find_child("WinterSpots", true, false)
	for id in WL.SPOTS:
		_check(spots != null and spots.find_child("Spot_" + str(id), false, false) != null, "spot " + str(id))
	var sw: Vector3 = w.call("spot_world", "cafe")
	_check(sw.distance_to(Vector3(-8, sw.y, 15.2)) < 0.1, "spot_world(cafe)")
	# ---- lighthouse lamp follows the event
	_check(not w.call("is_lighthouse_lit"), "north lighthouse dark at start")
	gs.emit_event("lighthouse3_lit", {})
	_check(w.call("is_lighthouse_lit"), "lighthouse3_lit lights the north lighthouse")
	# ---- travel boat
	var tr := main.find_child("Travel", true, false)
	_check(tr != null and tr.get("_boat") != null, "boat home is moored")
	# ---- player: spawn, stays on the ground, walks
	var pl := gs.get_player() as Node3D
	_check(pl != null, "player")
	var spawn := w.find_child("PlayerSpawn", true, false) as Node3D
	_check(Vector2(spawn.global_position.x, spawn.global_position.z).distance_to(WL.SPAWN) < 0.1, "spawn at (0, 38)")
	await create_timer(1.5).timeout
	var gy: float = w.call("get_height_at", pl.global_position.x, pl.global_position.z)
	_check(absf(pl.global_position.y - gy) < 1.2, "player stands on the snow (y %.2f, ground %.2f)" % [pl.global_position.y, gy])
	print("panel open: ", root.get_node("UI").call("is_panel_open"))
	root.get_node("UI").call("close_panels")
	await process_frame
	var p0 := pl.global_position
	Input.action_press("move_forward")
	await create_timer(2.0).timeout
	Input.action_release("move_forward")
	await create_timer(0.3).timeout
	_check(pl.global_position.distance_to(p0) > 2.0, "player walks (%.1f m)" % pl.global_position.distance_to(p0))
	# ---- boundary: run outward from four shores in every direction, never leave the island
	var max_rn := 0.0
	var min_y := 99.0
	for start in [Vector3(46, 0, 0), Vector3(-46, 0, 0), Vector3(0, 0, -46), Vector3(30, 0, 36)]:
		for act in ["move_forward", "move_back", "move_left", "move_right"]:
			var sp: Vector3 = start
			sp.y = maxf(float(w.call("get_height_at", sp.x, sp.z)), WL.WATER_Y) + 1.0
			root.get_node("UI").call("close_panels")
			pl.call("teleport", sp)
			await physics_frame
			Input.action_press(act)
			Input.action_press("run")
			for f in 150:
				await physics_frame
				max_rn = maxf(max_rn, _rn(pl.global_position))
				min_y = minf(min_y, pl.global_position.y)
			Input.action_release(act)
			Input.action_release("run")
	_check(max_rn < 1.12, "boundary keeps the player in (max r %.2f)" % max_rn)
	_check(min_y > -4.0, "player never falls through (min y %.2f)" % min_y)
	var story := get_first_node_in_group("story")
	var rm := get_first_node_in_group("request_manager")
	var guide := get_first_node_in_group("guide")
	_check(story.pending() == [6] and story.pieces() == [1, 2, 3], "normalize mixed old save ids")
	_check(not story.is_delivering() and story._st.get("winter_notice", false), "no winter popups during exploration")
	story.show_letter(6)
	root.get_node("UI").close_panels()
	story._load()
	story.queue_letter(5)
	story.queue_letter(6)
	_check(story.pending().is_empty(), "no repeated winter letters after reload")
	Engine.remove_meta("story_auto")
	var jobs: Array = rm.get_list()
	jobs.clear()
	jobs.append(rm._fix({"id":"wood", "kind":"deliver", "n":4, "need":"firewood", "villager":"Ayaz Dede"}))
	rm.accept_request("wood")
	var spot: Dictionary = guide.compute_target(rm.get_guide_quest(), pl.global_position)
	_check(spot.kind == "wood" and spot.ok, "winter route to log pile")
	rm._take_wood(pl)
	rm._take_wood(pl)
	spot = guide.compute_target(rm.get_guide_quest(), pl.global_position)
	_check(gs.get_count("firewood") == 4 and spot.kind == "villager" and spot.ok, "return to Ayaz Dede once enough")
	gs.set_data("current_map", "island")
	gs.reset_game()
	print("RESULT ", "FAIL" if failed else "OK")
	quit(1 if failed else 0)
