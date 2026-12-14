extends SceneTree
## Run: godot --headless --path . --script res://tests/test_story.gd -- --profile=test
## Story + quest chain (HIKAYE P6): letters (≤ 2 sentences), Pırpır (guide + letter bird), map board, map pieces,
## the whole main chain Ada 1 -> Ada 3 driven by fake events, boat-part story requests (shown at once, emit
## boat_part_earned), old-save chain migration, daily streak without punishment, Ada 2 villagers + requests.

const QD := preload("res://scripts/features/quests/quest_data.gd")
const SD := preload("res://scripts/features/story/story_data.gd")
const RD := preload("res://scripts/features/requests/request_data.gd")
const VData := preload("res://scripts/features/villagers/villager_data.gd")

var failed := false
var gs: Node
var ui: Node
var main: Node
var events: Array = []


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _on_event(ev: String, p: Dictionary) -> void:
	events.append([ev, p])


func _saw(ev: String, key: String = "", val: Variant = null) -> bool:
	for e in events:
		if str(e[0]) == ev and (key == "" or str((e[1] as Dictionary).get(key, "")) == str(val)):
			return true
	return false


func _load_main() -> void:
	if main != null:
		main.queue_free()
		await _frames(3)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(8)
	ui.call("close_panels")


## Emit whatever the current main quest needs (payload built from its filter / min_level / sum).
func _drive(qm: Node) -> String:
	var q: Dictionary = qm.call("main_quest")
	if q.is_empty():
		return ""
	var p := {}
	var f: Dictionary = q.get("filter", {})
	for k in f:
		p[k] = str(f[k]).trim_prefix("~")
	if q.has("min_level"):
		p["level"] = int(q["min_level"])
	var n := int(q["count"])
	if q.has("sum"):
		p[str(q["sum"])] = n
		n = 1
	if str(q["event"]) == "coins_earned":
		p["reason"] = "sell"
	for i in n:
		gs.call("emit_event", str(q["event"]), p)
	return str(q["id"])


func _drive_until(qm: Node, last_id: String) -> bool:
	var guard := 0
	while guard < 120:
		guard += 1
		if bool(qm.call("is_completed", last_id)):
			return true
		var id := _drive(qm)
		if id == "":
			return false
		ui.call("close_panels")
	return false


func _run() -> void:
	gs = root.get_node("GameState")
	ui = root.get_node("UI")
	gs.connect("game_event", _on_event)
	gs.call("reset_game")
	await _load_main()
	var qm: Node = main.find_child("Quests", true, false)
	var rm: Node = main.find_child("Requests", true, false)
	var story: Node = main.find_child("Story", true, false)
	var guide: Node = root.get_tree().get_first_node_in_group("guide")
	_check(qm != null and rm != null and story != null, "quests, requests and story features exist on Ada 1")
	if qm == null or rm == null or story == null:
		quit(1)
		return

	# ---------------- data rules
	var long_letters := 0
	for n in SD.LETTERS:
		if SD.sentence_count(str(SD.LETTERS[n]["text"])) > 2:
			long_letters += 1
			print("  long letter ", n, ": ", SD.LETTERS[n]["text"])
	_check(long_letters == 0, "every letter has at most 2 sentences")
	var ids := {}
	for q in QD.MAIN:
		ids[str(q["id"])] = true
	_check(ids.size() == QD.MAIN.size(), "main quest ids are unique")
	var order := ["m_house3", "m_boathouse", "m_boat_parts", "m_boat_build", "m_trailer", "m_boat_launch", "m_boat_row",
		"m_pumpkin", "m_sail_cloth", "m_boat2", "m_travel"]
	var mono := true
	for i in range(order.size() - 1):
		if QD.main_index_of(order[i]) >= QD.main_index_of(order[i + 1]):
			mono = false
	_check(mono, "boat chain sits between m_house3 and m_travel in HIKAYE order")
	_check(QD.main_index_of("m_house5") < 0 and not QD.get_side("m_house5").is_empty(), "m_house5 is optional (side goal)")
	_check(QD.main_index_of("m_a2_riza") > QD.main_index_of("m_ship3") and QD.main_index_of("m_a2_sail") > QD.main_index_of("m_a2_boat3"),
		"Ada 2 story quests follow m_ship3 and end with the trip north")
	var w_count := 0
	for q in QD.MAIN:
		if str(q["id"]).begins_with("m_w_"):
			w_count += 1
	_check(w_count == 4, "Ada 3 has four playable quests (%d)" % w_count)

	# ---------------- fresh game: letter 1 waits, Pırpır delivers
	gs.call("reset_game")
	qm.call("_load_state")
	rm.call("_load_state")
	story.call("_load")
	_check((story.call("pending") as Array).has(1), "new game: letter 1 is waiting for Pırpır")
	var n1: int = story.call("deliver_pending_now")
	_check(n1 == 1 and (story.call("letters_read") as Array).has(1) and bool(ui.call("is_panel_open")), "letter 1 opens as a big card")
	_check(_saw("letter_read", "n", 1), "letter_read {n:1} emitted")
	ui.call("close_panels")
	var bird: Node3D = story.find_child("Pirpir", true, false)
	_check(bird != null and bird.find_child("WingL", true, false) != null, "story Pırpır model (body + wings)")
	_check(guide == null or guide.find_child("Pirpir", true, false) == null, "guide arrow no longer carries Pırpır")
	var board: Node3D = story.find_child("MapBoard", true, false)
	_check(board != null and board.find_child("*", true, false) != null, "map board stands in front of the house")
	story.call("open_map_panel")
	_check(bool(ui.call("is_panel_open")), "map board opens Deniz Nine's map")
	ui.call("close_panels")
	# Pırpır flight (real delivery path) works while the panel is closed
	await _frames(3)
	var narration: AudioStreamPlayer = story.get_node("PirpirVoice")
	_check(narration.stream != null, "first letter has a narration stream")
	narration.stop() # fixed FPS runs faster than audio playback
	Engine.set_meta("story_auto", true)
	story.call("queue_letter", 3)
	await _frames(40)
	_check(bool(story.call("is_delivering")) or (story.call("letters_read") as Array).has(3), "Pırpır starts flying with a queued letter")
	var guard := 0
	while not (story.call("letters_read") as Array).has(3) and guard < 40:
		guard += 1
		await create_timer(0.1).timeout
		if guard % 10 == 5:
			ui.call("close_panels")   # other panels (daily reward ...) make Pırpır wait politely
	print("  phase=", story.get("_phase"), " panel=", ui.call("is_panel_open"), " pending=", story.call("pending"), " read=", story.call("letters_read"))
	_check((story.call("letters_read") as Array).has(3), "Pırpır lands and the letter opens")
	ui.call("close_panels")
	Engine.remove_meta("story_auto")
	(story.call("letters_read") as Array).erase(3)

	# ---------------- talk event from villagers
	var vm: Node = main.find_child("Villagers", true, false)
	var v0: Node = (vm.get("villagers") as Array)[0]
	events.clear()
	v0.call("talk", gs.call("get_player"))
	_check(_saw("talk"), "talking to a villager emits talk {who}")
	ui.call("close_panels")

	# ---------------- Ada 1 chain up to the boathouse, then story requests appear at once
	_check(_drive_until(qm, "m_boathouse"), "chain reaches the boathouse by events")
	await _frames(2)
	for part in ["rope", "wood", "nails"]:
		var r: Dictionary = rm.call("find", "story_" + part)
		_check(not r.is_empty() and str(r["state"]) == "new", "story request '%s' shows at once (%s)" % [part, str(r.get("villager", ""))])
		var vr: Dictionary = rm.call("request_for", str(RD.STORY[part]["villager"]))
		_check(str(vr.get("id", "")) == "story_" + part, "%s talks about the story request first" % str(RD.STORY[part]["villager"]))
	# a new day keeps them
	rm.call("new_day", false)
	_check(not (rm.call("find", "story_rope") as Dictionary).is_empty(), "a new day does not replace story requests")
	events.clear()
	gs.call("add_item", "crop_tomato", 5)
	rm.call("accept_request", "story_rope")
	_check(bool(rm.call("deliver_request", "story_rope")), "rope: 5 tomatoes delivered")
	_check(int(gs.call("get_count", "boat_rope")) == 1 and int(gs.call("get_count", "crop_tomato")) == 0, "rope in the backpack, tomatoes gone")
	_check(_saw("boat_part_earned", "part", "rope"), "boat_part_earned {part:rope} emitted")
	gs.call("add_item", "crop_corn", 8)
	rm.call("deliver_request", "story_wood")
	_check(int(gs.call("get_count", "boat_wood")) == 6, "wood: 8 corn -> 6 planks")
	rm.call("_complete", rm.call("find", "story_nails"))
	_check(int(gs.call("get_count", "boat_nails")) == 1 and _saw("boat_part_earned", "part", "nails"), "nails from the tag game")
	rm.call("new_day", false)
	_check((rm.call("find", "story_rope") as Dictionary).is_empty() and rm.call("ensure_story", false) == 0, "earned parts never come back")

	# ---------------- on to house 4 -> sail cloth request
	_check(_drive_until(qm, "m_pumpkin"), "chain reaches the pumpkin harvest")
	await _frames(2)
	_check(str((qm.call("main_quest") as Dictionary).get("id", "")) == "m_sail_cloth", "next quest: sail cloth")
	_check(not (rm.call("find", "story_sail_cloth") as Dictionary).is_empty(), "sail cloth request shows at once")
	gs.call("add_item", "crop_pumpkin", 3)
	rm.call("deliver_request", "story_sail_cloth")
	_check(bool(qm.call("is_completed", "m_sail_cloth")) and int(gs.call("get_count", "sail_cloth")) == 1, "sail cloth delivered -> m_sail_cloth done")
	events.clear()
	gs.call("emit_event", "boat_launched", {})
	_check(bool((story.call("lights") as Dictionary).get("island", false)), "boat launch lights the pier lamp (İskele Feneri)")
	gs.call("emit_event", "map_piece", {"n": 1})
	_check((story.call("pieces") as Array).has(1) and (story.call("pending") as Array).has(2), "map piece 1 -> letter 2 queued")

	# ---------------- Ada 1 -> Ada 2 -> Ada 3 by fake events
	_check(_drive_until(qm, "m_travel"), "Ada 1 chain finishes with the trip to Sonbahar Limanı")
	_check(_drive_until(qm, "m_a2_sail"), "Ada 2 chain (harbor, lighthouse, boat 3) ends with the trip north")
	_check((story.call("pieces") as Array).has(2) and bool((story.call("lights") as Dictionary).get("autumn", false)), "lighthouse_lit -> map piece 2 + light")
	_check(_drive_until(qm, "m_w_lighthouse"), "Ada 3 chain (Nine and key) ends at the North Lighthouse")
	_check((story.call("pieces") as Array).size() == 3, "all three map pieces")
	_check((qm.call("main_quest") as Dictionary).is_empty() and bool((qm.call("get_tracker") as Dictionary)["done"]), "every main quest done")
	ui.call("close_panels")

	# ---------------- old saves: chain resumes at the right place
	gs.call("reset_game")
	var old_done: Array = []
	for q in QD.MAIN:
		if str(q["id"]) == "m_pumpkin":
			break
		if not str(q["id"]).begins_with("m_boat") and str(q["id"]) != "m_trailer":
			old_done.append(str(q["id"]))
	old_done.append("m_pumpkin")
	old_done.append("m_house5")
	gs.call("set_data", "quests", {"main_index": 22, "main_progress": 0, "completed": old_done})
	gs.call("set_data", "unlocked_maps", ["island", "autumn"])
	gs.call("set_level", "house_level", 5)
	qm.call("_load_state")
	_check(str((qm.call("main_quest") as Dictionary).get("id", "")) == "m_travel", "old save (house 5, autumn open, never sailed) -> 'Yelken Aç!'")
	_check(bool(qm.call("is_side_done", "m_house5")), "house 5 counts as the optional goal")
	gs.call("set_data", "quests", {"main_index": 22, "main_progress": 0, "completed": old_done})
	gs.call("set_data", "harbor", {"stars": 0})
	qm.call("_load_state")
	_check(str((qm.call("main_quest") as Dictionary).get("id", "")) == "m_barn", "old save that already visited Ada 2 -> first Ada 2 quest")
	story.call("_load")
	_check(not (story.call("pending") as Array).has(1) and (story.call("pieces") as Array).has(1), "old Ada 2 save: no letter 1 again, piece 1 counted")
	# early old save (house 2): nothing skipped
	gs.call("reset_game")
	gs.call("set_data", "quests", {"main_index": 16, "main_progress": 0, "completed": ["m_walk", "m_jump"]})
	qm.call("_load_state")
	_check(int(qm.call("main_progress_shown")) >= 0 and not bool(qm.call("is_completed", "m_boathouse")), "early old save: boat chain not skipped")

	# ---------------- daily calendar: a missed day does not reset the streak
	gs.call("set_data", "daily", {"last_login": "2000-01-01", "streak": 4, "stars": 4, "milestones": []})
	qm.call("_load_state")
	var dd: Dictionary = gs.call("get_data", "daily", {})
	_check(int(dd.get("streak", 0)) == 5, "missed days: login streak continues (4 -> 5)")

	# ---------------- Ada 2: villagers + requests
	gs.call("reset_game")
	gs.call("set_data", "current_map", "autumn")
	gs.call("set_data", "unlocked_maps", ["island", "autumn"])
	await _load_main()
	vm = main.find_child("Villagers", true, false)
	rm = main.find_child("Requests", true, false)
	story = main.find_child("Story", true, false)
	_check(vm != null and str(vm.get("map_id")) == "autumn", "Ada 2 villager graph chosen by map")
	var names: Array = []
	for v in vm.get("villagers"):
		names.append(str(v.get("vname")))
	_check(names.has("Rıza Dede") and names.has("Memur Selin") and names.has("Ayten") and names.has("Kaan")
		and names.has("Feyyaz Dede") and names.has("Usta Kemal"), "Ada 2 villagers: %s" % str(names))
	var wet := 0
	for nn in vm.call("node_names"):
		var p2: Vector2 = vm.call("node_pos", nn)
		if float(vm.call("ground", p2.x, p2.y)) < -0.1:
			wet += 1
			print("  wet node ", nn, " ", p2)
	_check(wet == 0, "Ada 2 graph nodes are on land / pier")
	await _frames(30)
	var moved := 0
	for v in vm.get("villagers"):
		var pv: Vector3 = (v as Node3D).global_position
		if pv.y > -0.2:
			moved += 1
	_check(moved == names.size(), "Ada 2 villagers stand on the ground")
	_check(str(rm.call("state_key")) == "requests_autumn", "Ada 2 requests saved separately")
	var lst: Array = rm.call("get_list")
	var fishy := 0
	for r in lst:
		_check(VData.request_villagers("autumn").has(str(r["villager"])), "Ada 2 request from an Ada 2 villager (%s)" % str(r["villager"]))
		if str(r.get("need", "")) != "":
			fishy += 1
	_check(lst.size() > 0 and fishy == lst.size(), "Ada 2 requests ask for fish / harbor goods (%d)" % fishy)
	var riza_r: Dictionary = RD.make("deliver", "Rıza Dede", RandomNumberGenerator.new(), rm.call("make_ctx", []), "t_riza")
	_check(str(riza_r["need"]).begins_with("fish_"), "Rıza Dede asks for fish (%s)" % str(riza_r["need"]))
	gs.call("add_item", str(riza_r["need"]), int(riza_r["n"]))
	(rm.call("get_list") as Array).append(riza_r)
	_check(bool(rm.call("deliver_request", "t_riza")) and int(gs.call("get_count", str(riza_r["need"]))) == 0, "fish request delivered")
	_check((story.call("pending") as Array).has(3) or (story.call("letters_read") as Array).has(3), "arriving on Ada 2 queues letter 3")
	events.clear()
	var pl: Node3D = gs.call("get_player")
	pl.global_position = Vector3(-40, float(gs.call("ground_y", -40.0, -26.0)) + 0.5, -26)
	await _frames(45)
	_check(_saw("reach", "place", "village2"), "walking into the fishing village emits reach {village2}")
	for v in vm.get("villagers"):
		if str(v.get("vname")) == "Rıza Dede":
			events.clear()
			v.call("talk", pl)
			_check(_saw("talk", "who", "riza"), "talk {who: riza}")
	ui.call("close_panels")

	# ---------------- Ada 3 graph data (world comes with the travel package)
	for mid in ["autumn", "winter"]:
		var g: Dictionary = VData.graph_for(mid)
		var bad := 0
		for l in g["links"]:
			if not (g["nodes"] as Dictionary).has(l[0]) or not (g["nodes"] as Dictionary).has(l[1]):
				bad += 1
		for d in VData.villagers_for(mid):
			for st in d["steps"]:
				if st.has("n") and not (g["nodes"] as Dictionary).has(str(st["n"])):
					bad += 1
					print("  missing node ", mid, " ", st["n"])
		_check(bad == 0, "%s graph: links + routines use existing nodes" % mid)
	var wn: Array = []
	for d in VData.villagers_for("winter"):
		wn.append(str(d["name"]))
	_check(wn.has("Fındık Teyze") and wn.has("Deniz Nine") and wn.size() == 5, "Ada 3 villagers defined (%s)" % str(wn))

	gs.call("reset_game")
	print("RESULT: ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
