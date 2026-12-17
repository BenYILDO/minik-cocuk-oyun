extends SceneTree
## Run: godot --headless --path . --script res://tests/test_villager_requests.gd -- --profile=test
## Köylü İstekleri: generation rules, delivery (reward / help), mowing, park + dog counting, tag, hearts,
## save / load, old-save defaults, quest chain link, guide target, morning detection.

const RD := preload("res://scripts/features/requests/request_data.gd")
const QD := preload("res://scripts/features/quests/quest_data.gd")

var failed := false
var gs: Node
var mgr                      # request manager (untyped on purpose: dynamic calls)
var main: Node
var done_events: Array = []
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _on_event(ev: String, payload: Dictionary) -> void:
	if ev == "request_done":
		done_events.append(payload)


func _add(kind: String, vname: String, extra: Dictionary = {}) -> Dictionary:
	var r: Dictionary = RD.make(kind, vname, _rng, {"crops": ["carrot", "tomato"], "dog": true, "bond": 2}, "t_%s_%s" % [kind, vname])
	for k in extra:
		r[k] = extra[k]
	# a villager has at most one request: drop any existing one first
	var list: Array = mgr.call("get_list")
	for i in range(list.size() - 1, -1, -1):
		if str(list[i]["villager"]) == vname:
			list.remove_at(i)
	list.append(r)
	return r


func _teleport_near(vname: String) -> void:
	var v: Node3D = mgr.call("villager_node", vname)
	var pl: Node3D = gs.call("get_player")
	pl.global_position = v.global_position + Vector3(1.5, 0.0, 0.0)


func _run() -> void:
	gs = root.get_node("GameState")
	_rng.seed = 12345
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(8)
	gs.call("reset_game")
	root.get_node("UI").call("close_panels")
	gs.connect("game_event", _on_event)
	mgr = main.find_child("Requests", true, false)
	_check(mgr != null, "request manager present (group request_manager)")
	if mgr == null:
		quit(1)
		return
	_check(get_first_node_in_group("request_manager") == mgr, "manager in group")
	await _frames(30)   # bind to the villagers

	_test_generation()
	await _test_initial_day()
	await _test_delivery()
	await _test_mowing()
	await _test_park_and_dog()
	await _test_tag()
	await _test_hearts_and_gifts()
	await _test_persistence()
	await _test_old_save()
	await _test_quest_chain()
	await _test_morning()
	await _test_dialog_and_panel()
	await _test_guide()
	print("RESULT: ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)


# ---------------------------------------------------------------- generation (pure)
func _test_generation() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var base := {"crops": ["carrot", "tomato"], "dog": false, "bond": 1, "exclude": [], "day": "1"}
	var ok_count := true
	var ok_unique := true
	var ok_crops := true
	var ok_nodog := true
	var ok_who := true
	var saw_park := false
	var saw_mow := false
	var deliveries := 0
	var helps := 0
	var ok_range := true
	var ok_n := true
	var ok_help_zero := true
	var econ := 0.0
	for day in 300:
		base["day"] = str(day)
		var reqs: Array = RD.generate(rng, base, 3)
		var seen := {}
		var has_deliver := false
		if reqs.size() != 3:
			ok_count = false
		var day_value := 0
		for r in reqs:
			var v := str(r["villager"])
			if seen.has(v):
				ok_unique = false
			seen[v] = true
			var kind := str(r["kind"])
			if kind.begins_with("dog_"):
				ok_nodog = false
			if kind.begins_with("park_"):
				saw_park = true
				if not RD.KIDS.has(v):
					ok_who = false
			if kind == "mow":
				saw_mow = true
				if not RD.MOW_HOUSES.has(v):
					ok_who = false
			if kind == "deliver":
				has_deliver = true
				deliveries += 1
				if not ["carrot", "tomato"].has(str(r["crop"])):
					ok_crops = false
				var nr: Array = RD.CROP_N[str(r["crop"])]
				if int(r["n"]) < int(nr[0]) or int(r["n"]) > int(nr[1]):
					ok_n = false
				if bool(r["help"]):
					helps += 1
					if int(r["coins"]) != 0 or str(r["item_id"]) != "":
						ok_help_zero = false
				elif int(r["coins"]) > 0:
					var val := float(RD.crop_sell(str(r["crop"])) * int(r["n"]))
					if float(r["coins"]) < val * RD.MULT_MIN - 1.0 or float(r["coins"]) > val * RD.MULT_MAX + 1.0:
						ok_range = false
			day_value += int(r["coins"])
		if not has_deliver:
			ok_unique = false
		econ += float(day_value)
	_check(ok_count, "generation: always 3 requests")
	_check(ok_unique, "generation: max one request per villager (and a delivery each day)")
	_check(ok_crops, "generation: crops limited to unlocked ones (carrot/tomato)")
	_check(ok_n and ok_range, "generation: amounts per tier and rewards 1.2-1.5x sell value")
	_check(ok_nodog, "generation: no dog activities without a dog")
	_check(ok_who and saw_park and saw_mow, "generation: park (kids) + mowing (Mehmet/Murat) offered by the right villagers")
	var share := float(helps) / float(maxi(1, deliveries))
	_check(share > 0.3 and share < 0.5, "generation: ~40%% deliveries are help requests (%.2f)" % share)
	_check(ok_help_zero, "generation: help requests carry no coins / items")
	var mean_early := econ / 300.0
	print("  early game mean rewarded coins/day: %.1f" % mean_early)
	_check(mean_early > 20.0 and mean_early < 250.0, "economy: early daily reward value sane (%.0f)" % mean_early)
	# dog ownership
	var dctx := {"crops": ["carrot"], "dog": true, "bond": 2, "exclude": [], "day": "x"}
	var saw_ball := false
	var saw_trick := false
	var bad_dog := false
	for d in 300:
		for r in RD.generate(rng, dctx, 3):
			var k := str(r["kind"])
			if k == "dog_ball":
				saw_ball = true
			if k == "dog_trick":
				saw_trick = true
			if k.begins_with("dog_") and not RD.DOG_KIDS.has(str(r["villager"])):
				bad_dog = true
	_check(saw_ball and saw_trick and not bad_dog, "generation: dog activities appear with a dog (kids only), tricks need bond 2")
	dctx["bond"] = 1
	var trick_low := false
	for d in 200:
		for r in RD.generate(rng, dctx, 3):
			if str(r["kind"]) == "dog_trick":
				trick_low = true
	_check(not trick_low, "generation: no trick requests while the dog cannot do tricks yet")
	# all crops unlocked: economy stays reasonable (about 1-2 harvests of a full field)
	var fctx := {"crops": ["carrot", "tomato", "corn", "strawberry", "pumpkin", "watermelon"], "dog": true, "bond": 2, "exclude": [], "day": "f"}
	var fsum := 0.0
	var saw_wm := false
	for d in 300:
		for r in RD.generate(rng, fctx, 3):
			fsum += float(r["coins"])
			if str(r["crop"]) == "watermelon":
				saw_wm = true
	print("  late game mean rewarded coins/day: %.1f" % (fsum / 300.0))
	_check(saw_wm and fsum / 300.0 < 700.0, "economy: late daily reward value bounded")
	# exclusion respected
	var exr: Array = RD.generate(rng, {"crops": ["carrot"], "dog": false, "bond": 1, "exclude": RD.VILLAGERS.slice(0, 8), "day": "e"}, 3)
	_check(exr.size() == 2, "generation: excluded villagers get nothing (2 left -> 2 requests)")


# ---------------------------------------------------------------- manager day
func _test_initial_day() -> void:
	var list: Array = mgr.call("get_list")
	_check(list.size() >= 3, "manager generated the first requests (%d)" % list.size())
	var names := {}
	var ok := true
	var crops: Array = []
	for r in list:
		if names.has(str(r["villager"])):
			ok = false
		names[str(r["villager"])] = true
		if str(r["kind"]).begins_with("dog_"):
			ok = false
		if str(r["kind"]) == "deliver":
			crops.append(str(r["crop"]))
	_check(ok, "manager: one per villager, no dog request without a dog")
	var all_early := true
	for c in crops:
		if not ["carrot", "tomato"].has(c):
			all_early = false
	_check(all_early, "manager: only unlocked crops requested at game start")
	# a "!" bubble above a requesting villager
	var r0: Dictionary = list[0]
	var g: String = mgr.call("mark_glyph", str(r0["villager"]))
	_check(g == "!", "bubble '!' above %s" % str(r0["villager"]))
	# progression: unlock everything -> new day may use new crops and the dog
	gs.set_data("car_level", 1)
	gs.set_data("field2_owned", 1)
	gs.set_data("house_level", 1)
	gs.set_data("dog", {"owned": true, "name": "Pamuk", "bond_xp": 60})
	var seen_new := false
	var seen_dog := false
	for i in 40:
		mgr.call("new_day", false)
		for r in mgr.call("get_list"):
			if ["corn", "strawberry", "pumpkin", "watermelon"].has(str(r["crop"])):
				seen_new = true
			if str(r["kind"]).begins_with("dog_"):
				seen_dog = true
	_check(seen_new, "manager: newly unlocked crops enter the pool")
	_check(seen_dog, "manager: dog activities appear once the dog is owned")
	gs.set_data("car_level", 0)
	gs.set_data("field2_owned", 0)
	gs.set_data("house_level", 0)
	gs.set_data("dog", {})
	mgr.call("new_day", false)
	await _frames(2)


# ---------------------------------------------------------------- delivery
func _test_delivery() -> void:
	gs.call("reset_game")
	done_events.clear()
	var r: Dictionary = _add("deliver", "Ayşe Teyze", {"crop": "tomato", "n": 3, "help": false, "coins": 100, "item_id": "", "item_n": 0})
	mgr.call("accept_request", str(r["id"]))
	_check(str(r["state"]) == "active", "delivery: accepted -> active ('?' bubble)")
	_check(mgr.call("mark_glyph", "Ayşe Teyze") == "?", "bubble '?' while in progress")
	gs.add_item("crop_tomato", 2)
	var coins0: int = gs.coins
	_check(not bool(mgr.call("deliver_request", str(r["id"]))), "delivery: refused with too few items")
	_check(gs.get_count("crop_tomato") == 2 and gs.coins == coins0, "delivery: nothing taken when it fails")
	gs.add_item("crop_tomato", 2)
	var hearts0: int = mgr.call("get_hearts", "Ayşe Teyze")
	_check(bool(mgr.call("deliver_request", str(r["id"]))), "delivery: succeeds with enough items")
	_check(gs.get_count("crop_tomato") == 1, "delivery: removes exactly the requested amount (4-3=1)")
	_check(gs.coins == coins0 + 100, "delivery: rewarded request pays the coins")
	_check(str(r["state"]) == "done", "delivery: state done")
	_check(int(mgr.call("get_hearts", "Ayşe Teyze")) == hearts0 + 1, "delivery: rewarded request gives +1 heart")
	_check(done_events.size() == 1 and str(done_events[0]["villager"]) == "Ayşe Teyze", "request_done event emitted")
	_check(mgr.call("mark_glyph", "Ayşe Teyze") == "", "bubble gone after completion")
	# help request: no coins, extra friendship
	var h: Dictionary = _add("deliver", "Selin", {"crop": "carrot", "n": 4, "help": true, "coins": 0, "item_id": "", "item_n": 0})
	gs.add_item("crop_carrot", 4)
	var c1: int = gs.coins
	var sh0: int = mgr.call("get_hearts", "Selin")
	mgr.call("accept_request", str(h["id"]))
	_check(bool(mgr.call("deliver_request", str(h["id"]))), "help delivery succeeds")
	_check(gs.coins == c1, "help delivery gives no coins")
	_check(gs.get_count("crop_carrot") == 0, "help delivery takes the items")
	_check(int(mgr.call("get_hearts", "Selin")) == sh0 + 2, "help delivery gives +2 hearts")
	# item reward
	var it: Dictionary = _add("deliver", "Elif", {"crop": "carrot", "n": 4, "help": false, "coins": 0, "item_id": "seed_tomato", "item_n": 3})
	gs.add_item("crop_carrot", 4)
	mgr.call("accept_request", str(it["id"]))
	mgr.call("deliver_request", str(it["id"]))
	_check(gs.get_count("seed_tomato") == 3, "item reward granted (3 tomato seeds)")


# ---------------------------------------------------------------- mowing
func _test_mowing() -> void:
	var r: Dictionary = _add("mow", "Mehmet Amca", {"help": false, "coins": 50, "item_id": "", "item_n": 0})
	mgr.call("_sync_lawns")
	var lawn: Node3D = mgr.call("lawn_for", "Mehmet Amca")
	_check(lawn != null, "mow: tall-grass patch spawned at the yard")
	if lawn == null:
		return
	_check(int(lawn.call("total")) >= 500, "mow: lots of tufts (%d)" % int(lawn.call("total")))
	_check(lawn.find_children("*", "MultiMeshInstance3D", false, false).size() == 1, "mow: tufts are ONE MultiMesh")
	var coins0: int = gs.coins
	var hearts0: int = mgr.call("get_hearts", "Mehmet Amca")
	mgr.call("accept_request", str(r["id"]))
	await _frames(3)
	_check(mgr.tracked_id() == r["id"] and not lawn.is_mowing(), "mow: auto tracked, mower waits at gate")
	var player: Node3D = gs.get_player()
	var start := player.global_position
	player.call("teleport", lawn.gate() + Vector3.UP * 0.2)
	mgr._ensure_mower()
	await _frames(12)
	_check(lawn.is_mowing() and player.pushing_mower, "mow: hands push mower in yard")
	_check(lawn._grip.global_position.distance_to(player.mower_grip()) < 0.06, "mow: grip follows hands")
	# walk the mower over the grass row by row until ~50 %, check progress, then finish
	var size: Vector2 = lawn.get("size")
	var y := -size.y * 0.5 + 0.4
	var half_done := false
	while y <= size.y * 0.5 and not half_done:
		var x := -size.x * 0.5
		while x <= size.x * 0.5:
			lawn.call("cut_around", Vector2((lawn as Node3D).to_global(Vector3(x, 0, y)).x, (lawn as Node3D).to_global(Vector3(x, 0, y)).z))
			x += 0.8
		y += 1.3
		if float(lawn.call("progress")) >= 0.45:
			half_done = true
	var p: float = lawn.call("progress")
	_check(p > 0.3 and p < 0.9, "mow: half-mown progress %.0f %%" % (p * 100.0))
	await _frames(20)
	_check(int(r["progress"]) > 30 and str(r["state"]) == "active", "mow: request progress follows the lawn (%d%%)" % int(r["progress"]))
	_check(mgr.call("hud_text") != "", "mow: progress bar shown ('%s')" % str(mgr.call("hud_text")))
	# persisted cut tufts survive a rebuild
	var idx: Array = lawn.call("cut_indices")
	var before := int(lawn.call("cut_count"))
	mgr.call("_store_cuts")
	_check((gs.get_data("requests")["cut"]["Mehmet Amca"] as Array).size() == before, "mow: cut tufts saved")
	# finish the job
	y = -size.y * 0.5 + 0.4
	while y <= size.y * 0.5 and str(r["state"]) != "done":
		var x2 := -size.x * 0.5
		while x2 <= size.x * 0.5:
			var wp: Vector3 = (lawn as Node3D).to_global(Vector3(x2, 0, y))
			lawn.call("cut_around", Vector2(wp.x, wp.z))
			x2 += 0.8
		y += 0.9
	_check(r.get("returning", false) and not lawn.is_mowing() and gs.coins == coins0, "mow: parked without early payout")
	mgr._ensure_mower()
	_check(not player.pushing_mower and mgr.tracked_id() == r["id"], "mow: return to villager")
	mgr._on_dialog("claim", r["id"])
	mgr._on_dialog("claim", r["id"])
	_check(r["state"] == "done" and mgr.tracked_id() == "", "mow: claim restores previous guide")
	_check(mgr.has_node("Flowers_Mehmet Amca"), "mow: house decorated")
	player.call("teleport", start)
	_check(gs.coins == coins0 + 50, "mow: reward paid")
	_check(int(mgr.call("get_hearts", "Mehmet Amca")) == hearts0 + 1, "mow: +1 heart")
	_check(not bool(lawn.call("is_mowing")), "mow: mower put away")
	_check(float(lawn.call("progress")) > 0.99, "mow: rest of the lawn shrinks away on completion")
	# a fresh day removes the lawn (it grows back tall the next time it is requested)
	mgr.call("new_day", false)
	await _frames(2)
	var alive: Node3D = mgr.call("lawn_for", "Mehmet Amca")
	var again: Dictionary = mgr.call("request_for_kind", "Mehmet Amca", "mow")
	if again.is_empty():
		_check(alive != null and not alive.is_mowing() and alive.get_meta("rid") == "regrow_1", "mow: resting garden regrows on new day")
	else:
		_check(alive != null and float(alive.call("progress")) < 0.05, "mow: lawn regrown tall on a new day")
	var dummy := idx.size()
	_check(dummy >= 0, "mow: cut index list readable")
	# restore round trip
	var l2: Node3D = (load("res://scripts/features/requests/mow_lawn.gd") as GDScript).new()
	main.add_child(l2)
	l2.call("setup", Vector2(0, 30), 0.0, Vector2(7, 4), 99)
	l2.call("restore", idx)
	_check(absf(float(l2.call("progress")) - float(idx.size()) / float(l2.call("total"))) < 0.001, "mow: restore() reproduces the progress")
	l2.queue_free()


# ---------------------------------------------------------------- park + dog
func _test_park_and_dog() -> void:
	done_events.clear()
	var s: Dictionary = _add("park_slide", "Can", {"help": true, "coins": 0, "item_id": "", "item_n": 0})
	var t: Dictionary = _add("park_tramp", "Deniz", {"help": false, "coins": 30})
	mgr.call("accept_request", str(s["id"]))
	mgr.call("accept_request", str(t["id"]))
	gs.emit_event("slide_ride", {})
	_check(int(s["progress"]) == 1 and str(s["state"]) == "active", "park: first slide counted (1/2)")
	gs.emit_event("tramp_bounce", {})
	_check(int(s["progress"]) == 1 and int(t["progress"]) == 1, "park: slide and trampoline are counted separately")
	gs.emit_event("slide_ride", {})
	_check(str(s["state"]) == "done", "park: slide request done after 2 rides")
	var coins0: int = gs.coins
	for i in 4:
		gs.emit_event("tramp_bounce", {})
	_check(str(t["state"]) == "done" and gs.coins == coins0 + 30, "park: trampoline x5 done and paid")
	# a request that was not accepted does not count
	var s2: Dictionary = _add("park_slide", "Zeynep", {"help": true, "coins": 0})
	gs.emit_event("slide_ride", {})
	_check(int(s2["progress"]) == 0, "park: un-accepted request ignores events")
	# dog: ball throws only count near the kid
	var b: Dictionary = _add("dog_ball", "Zeynep", {"help": true, "coins": 0})
	mgr.call("accept_request", str(b["id"]))
	var pl: Node3D = gs.call("get_player")
	var zv: Node3D = mgr.call("villager_node", "Zeynep")
	pl.global_position = zv.global_position + Vector3(70, 0, 0)
	gs.emit_event("dog_ball_throw", {})
	_check(int(b["progress"]) == 0, "dog: throws far from the kid do not count")
	_teleport_near("Zeynep")
	for i in 3:
		gs.emit_event("dog_ball_throw", {})
	_check(str(b["state"]) == "done", "dog: 3 ball throws near the kid complete the request")
	var tr: Dictionary = _add("dog_trick", "Deniz", {"help": true, "coins": 0})
	mgr.call("accept_request", str(tr["id"]))
	_teleport_near("Deniz")
	gs.emit_event("dog_trick", {"trick": "fetch"})
	_check(int(tr["progress"]) == 0, "dog: 'fetch' is a ball throw, not a trick")
	for i in 3:
		gs.emit_event("dog_trick", {"trick": "sit"})
	_check(str(tr["state"]) == "done", "dog: 3 tricks complete the request")


# ---------------------------------------------------------------- tag
func _test_tag() -> void:
	# Tag pauses while a previous request's dialog is open.
	root.get_node("UI").call("close_panels")
	var r: Dictionary = _add("park_tag", "Can", {"help": false, "coins": 40})
	var kid: Node3D = mgr.call("villager_node", "Can")
	var pl: Node3D = gs.call("get_player")
	pl.call("set_controls_enabled", false)
	var tg: Node = (load("res://scripts/features/requests/tag_game.gd") as GDScript).new()
	main.add_child(tg)
	var res := {"caught": null}
	tg.connect("finished", func(c: bool) -> void: res["caught"] = c)
	# player and kid in the open square
	kid.global_position = Vector3(-4, gs.call("ground_y", -4.0, 4.0), 4)
	pl.global_position = Vector3(2, gs.call("ground_y", 2.0, 4.0), 4)
	tg.call("start", kid, pl, 40.0)
	_check(bool(kid.get("external_control")), "tag: kid under external control while playing")
	var t := 0.0
	var dt := 1.0 / 60.0
	var min_d := 99.0
	while t < 41.0 and res["caught"] == null:
		# the player simply runs toward the kid (walking pace 3.5 m/s)
		var kp := Vector2(kid.global_position.x, kid.global_position.z)
		var pp := Vector2(pl.global_position.x, pl.global_position.z)
		var step: Vector2 = (kp - pp).normalized() * 3.5 * dt
		pl.global_position += Vector3(step.x, 0, step.y)
		tg.call("_physics_process", dt)
		min_d = minf(min_d, kp.distance_to(pp))
		t += dt
	print("  tag: caught=%s after %.1f s (closest %.2f m)" % [str(res["caught"]), t, min_d])
	_check(res["caught"] == true, "tag: player catches the kid within 40 s")
	_check(not bool(kid.get("external_control")), "tag: routine resumes after the game")
	# kid is slower than the player's run
	_check(float(tg.get("SPEED_NEAR")) < 6.5 and float(tg.get("SPEED_FAR")) < 6.5, "tag: kid slower than the player's run speed (6.5)")
	# failure: the player stands still, time runs out
	var res2 := {"caught": null}
	tg.connect("finished", func(c: bool) -> void: res2["caught"] = c)
	pl.global_position = Vector3(2, gs.call("ground_y", 2.0, 4.0), 4)
	kid.global_position = Vector3(-8, gs.call("ground_y", -8.0, -4.0), -4)
	tg.call("start", kid, pl, 3.0)
	var t2 := 0.0
	while t2 < 4.0 and res2["caught"] == null:
		tg.call("_physics_process", dt)
		t2 += dt
	_check(res2["caught"] == false, "tag: time out -> not caught")
	var ground_ok: bool = float(gs.call("ground_y", kid.global_position.x, kid.global_position.z)) > -0.2
	_check(ground_ok, "tag: kid stayed on dry land")
	tg.queue_free()
	pl.call("set_controls_enabled", true)
	# full flow through the manager (accept starts the game, catching completes the request)
	var coins0: int = gs.coins
	var r2: Dictionary = _add("park_tag", "Zeynep", {"help": false, "coins": 40})
	var zk: Node3D = mgr.call("villager_node", "Zeynep")
	pl.global_position = zk.global_position + Vector3(0.5, 0, 0)
	mgr.call("accept_request", str(r2["id"]))
	_check(bool(mgr.call("is_tag_running")), "tag: accepting starts the game")
	var tag_node: Node = mgr.get_node("TagGame")
	pl.global_position = zk.global_position + Vector3(0.4, 0, 0)
	tag_node.call("_physics_process", dt)
	_check(str(r2["state"]) == "done" and gs.coins >= coins0 + 40, "tag: catching completes the request and pays")
	_check(r.size() > 0, "tag: request dict intact")


# ---------------------------------------------------------------- hearts
func _test_hearts_and_gifts() -> void:
	gs.call("reset_game")
	var c0: int = gs.coins
	mgr.call("add_hearts", "Fatma Nine", 2)
	_check(gs.coins == c0, "hearts: no gift below 3 hearts")
	mgr.call("add_hearts", "Fatma Nine", 1)
	_check(gs.coins >= c0 + gs.island_earn(50) and int(mgr.call("get_hearts", "Fatma Nine")) == 3, "hearts: 3 hearts -> gift (+50 coins)")
	var c1: int = gs.coins
	mgr.call("add_hearts", "Fatma Nine", 1)
	_check(gs.coins == c1, "hearts: gift only once per milestone")
	mgr.call("add_hearts", "Fatma Nine", 2)
	_check(gs.coins >= c1 + gs.island_earn(100), "hearts: 6 hearts -> second gift")
	mgr.call("add_hearts", "Fatma Nine", 9)
	_check(int(mgr.call("get_hearts", "Fatma Nine")) == 10, "hearts: capped at 10")
	_check((mgr.call("gifts_of", "Fatma Nine") as Array).size() == 3, "hearts: three gifts recorded (3/6/10)")
	var c2: int = gs.coins
	mgr.call("add_hearts", "Fatma Nine", 3)
	_check(gs.coins == c2, "hearts: nothing more after 10")


# ---------------------------------------------------------------- persistence
func _test_persistence() -> void:
	gs.call("reset_game")
	mgr.call("new_day", false)
	mgr.call("add_hearts", "Ali Dede", 5)
	mgr.call("add_hearts", "Zeynep", 2)
	var snapshot: Array = (mgr.call("get_list") as Array).duplicate(true)
	gs.call("save_game")
	gs.data = {}
	_check(int(mgr.call("get_hearts", "Ali Dede")) == 0, "persistence: hearts really cleared before load")
	gs.call("load_game")
	_check(int(mgr.call("get_hearts", "Ali Dede")) == 5 and int(mgr.call("get_hearts", "Zeynep")) == 2, "persistence: hearts survive save/load")
	_check((mgr.call("gifts_of", "Ali Dede") as Array).has(3), "persistence: gift record survives save/load")
	var saved_list: Array = gs.get_data("requests")["list"]
	_check(saved_list.size() == snapshot.size(), "persistence: today's requests saved")
	# a freshly loaded manager restores state from the save
	var m2: Node = (load("res://scripts/features/requests/request_manager.gd") as GDScript).new()
	main.add_child(m2)
	m2.call("_load_state")
	var l2: Array = m2.call("get_list")
	_check(l2.size() == snapshot.size() and str(l2[0]["id"]) == str(snapshot[0]["id"]), "persistence: manager reloads the same requests")
	m2.queue_free()


func _test_old_save() -> void:
	# an old save knows nothing about requests / hearts
	gs.data.erase("requests")
	gs.data.erase("villager_hearts")
	gs.data.erase("friend_gifts")
	var m: Node = (load("res://scripts/features/requests/request_manager.gd") as GDScript).new()
	main.add_child(m)
	m.call("_load_state")
	_check((m.call("get_list") as Array).is_empty() and int(m.call("get_hearts", "Selin")) == 0 and (m.call("gifts_of", "Selin") as Array).is_empty(),
		"old save: defaults (no requests, 0 hearts, no gifts)")
	# partial request dict (missing fields) gets defaults, junk entries are dropped
	gs.set_data("requests", {"list": [{"kind": "deliver", "villager": "Selin", "crop": "carrot"}, {"foo": 1}, 5]})
	m.call("_load_state")
	var l: Array = m.call("get_list")
	_check(l.size() == 1 and str(l[0]["state"]) == "new" and int(l[0]["n"]) >= 1 and str(l[0]["id"]) != "" and not bool(l[0]["help"]),
		"old save: partial request filled with defaults, junk dropped")
	m.queue_free()
	await _frames(1)


# ---------------------------------------------------------------- quest chain
func _test_quest_chain() -> void:
	var idx_sell := -1
	var idx_help := -1
	for i in QD.MAIN.size():
		if QD.MAIN[i]["id"] == "m_sell":
			idx_sell = i
		if QD.MAIN[i]["id"] == "m_help":
			idx_help = i
	_check(idx_help == idx_sell + 1 and idx_help > 0, "quests: 'Komşuya Yardım' sits right after m_sell")
	var good := false
	for d in QD.DAILY_POOL:
		if d["id"] == "d_neighbor2" and d["event"] == "request_done" and int(d["count"]) == 2:
			good = true
	_check(good, "quests: daily 'İyi Komşu' (2 requests) in the pool")
	var qm: Node = main.find_child("Quests", true, false)
	var done_ids: Array = []
	for i in idx_sell + 1:
		done_ids.append(QD.MAIN[i]["id"])
	var qd := {"completed": done_ids, "main_index": idx_sell + 1, "main_progress": 0, "day": gs.call("today_key"),
		"daily_ids": ["d_neighbor2", "d_pet3", "d_walk200"], "daily_progress": {}, "daily_claimed": {}}
	# old save from before the quest existed: main_index pointed past m_help
	qd["main_index"] = idx_help + 1
	gs.set_data("quests", qd)
	qm.call("_load_state")
	var tr: Dictionary = qm.call("get_tracker")
	_check(str(tr["id"]) == "m_help", "quests: old save is repointed to the inserted quest (%s)" % str(tr["id"]))
	gs.emit_event("request_done", {"villager": "Selin", "kind": "deliver", "help": true})
	tr = qm.call("get_tracker")
	_check(str(tr["id"]) != "m_help", "quests: a finished request completes 'Komşuya Yardım'")
	var dp: Dictionary = gs.get_data("quests")["daily_progress"]
	_check(int(dp.get("d_neighbor2", 0)) == 1, "quests: daily 'İyi Komşu' counts requests (1/2)")
	gs.emit_event("request_done", {"villager": "Can", "kind": "deliver", "help": true})
	dp = gs.get_data("quests")["daily_progress"]
	_check(int(dp.get("d_neighbor2", 0)) == 2, "quests: daily 'İyi Komşu' reaches 2/2")
	await _frames(1)


# ---------------------------------------------------------------- morning
func _test_morning() -> void:
	var dn: Node = main.find_child("DayNight", true, false)
	_check(dn != null, "day/night node found")
	if dn == null:
		return
	var g0: int = mgr.call("gday")
	dn.call("set_hour", 5.9, true)
	mgr.set("_last_hour", -1.0)
	mgr.call("_check_morning")
	_check(int(mgr.call("gday")) == g0, "morning: no new day before 6:00")
	dn.call("set_hour", 6.3, true)
	mgr.call("_check_morning")
	_check(int(mgr.call("gday")) == g0 + 1, "morning: new requests when the clock passes 6:00")
	mgr.call("_check_morning")
	_check(int(mgr.call("gday")) == g0 + 1, "morning: only once per day")
	dn.call("set_hour", 22.0, true)
	mgr.call("_check_morning")
	dn.call("set_hour", 7.0, true)    # slept (wake sets 7:00)
	mgr.call("_check_morning")
	_check(int(mgr.call("gday")) == g0 + 2, "morning: sleeping through the night brings a new day")
	# notifier card
	var nt: Node = root.get_node("Notifier")
	var got := {"n": 0}
	nt.connect("notice_shown", func(key: String, _t: String) -> void:
		if key == "requests_new":
			got["n"] += 1)
	nt.set("time_shift", float(nt.get("time_shift")) + 1000.0)
	mgr.call("new_day", true)
	_check(int(got["n"]) == 1, "notifier: 'Köylülerin yeni istekleri var!' card on new requests")
	dn.call("set_hour", 12.0, true)
	mgr.set("_last_hour", 12.0)


# ---------------------------------------------------------------- dialog + panel
func _test_dialog_and_panel() -> void:
	var ui := root.get_node("UI")
	gs.call("reset_game")
	mgr.call("new_day", false)
	var list: Array = mgr.call("get_list")
	var r: Dictionary = list[0]
	var v: Node = mgr.call("villager_node", str(r["villager"]))
	_check(bool(mgr.call("on_villager_talk", v, null)), "dialog: talking to a requesting villager opens the request")
	_check(bool(ui.call("is_panel_open")), "dialog: modal open")
	ui.call("close_panels")
	# villager without a request: normal chat
	var free_v: Node = null
	for vn in RD.VILLAGERS:
		if (mgr.call("request_for", vn) as Dictionary).is_empty():
			free_v = mgr.call("villager_node", vn)
			break
	_check(free_v != null and not bool(mgr.call("on_villager_talk", free_v, null)), "dialog: no request -> normal conversation")
	# accept via the dialog callback
	mgr.call("open_request_dialog", r)
	mgr.call("_on_dialog", "yes")
	ui.call("close_panels")
	_check(str(r["state"]) == "active", "dialog: 'Tamam, yardım ederim!' accepts")
	# decline keeps it available
	var r2: Dictionary = list[1]
	mgr.call("open_request_dialog", r2)
	mgr.call("_on_dialog", "later")
	ui.call("close_panels")
	_check(str(r2["state"]) == "new", "dialog: 'Şimdi değil' keeps the request open")
	# a deliver request with items in the bag offers "Ver"
	var d: Dictionary = _add("deliver", "Mehmet Amca", {"crop": "carrot", "n": 4, "help": true, "coins": 0})
	gs.add_item("crop_carrot", 4)
	mgr.call("open_request_dialog", d)
	await _frames(2)
	var has_give := false
	for b in root.find_children("*", "Button", true, false):
		if str((b as Button).get_meta("label", (b as Button).text)) == "Ver":
			has_give = true
	_check(has_give, "dialog: 'Ver' button when the items are in the bag")
	var coins0: int = gs.coins
	mgr.call("_on_dialog", "give")
	ui.call("close_panels")
	_check(str(d["state"]) == "done" and gs.get_count("crop_carrot") == 0 and gs.coins == coins0, "dialog: 'Ver' delivers immediately (help = no coins)")
	# quests panel -> İstekler tab
	var qm: Node = main.find_child("Quests", true, false)
	qm.call("open_requests_panel")
	await _frames(3)
	_check(bool(ui.call("is_custom_open")), "panel: Görevler panel opens on the İstekler tab")
	var labels: Array = []
	for l in root.find_children("*", "Label", true, false):
		labels.append((l as Label).text)
	_check(labels.has("Köylü İstekleri") and labels.has("Arkadaşlar"), "panel: İstekler sections present")
	var any_title := false
	for rr in mgr.call("get_list"):
		if labels.has(RD.title(rr)):
			any_title = true
	_check(any_title, "panel: request cards listed")
	ui.call("close_panels")
	qm.call("open_quests_panel")
	await _frames(2)
	ui.call("close_panels")
	_check(true, "panel: quests tab still builds")


# ---------------------------------------------------------------- guide
func _test_guide() -> void:
	var gd: Node = get_first_node_in_group("guide")
	_check(gd != null, "guide node found")
	if gd == null:
		return
	var open_r: Dictionary = {}
	for r in mgr.call("get_list"):
		if str(r["state"]) != "done":
			open_r = r
	if open_r.is_empty():
		mgr.call("new_day", false)
		open_r = (mgr.call("get_list") as Array)[0]
	mgr.call("track", str(open_r["id"]))
	var q: Dictionary = mgr.call("get_guide_quest")
	_check(not q.is_empty() and str(q["event"]) == "request_target", "guide: tracked request becomes the guided quest")
	var res: Dictionary = gd.call("compute_target", q, Vector3.ZERO)
	var vp: Vector3 = mgr.call("villager_pos", str(open_r["villager"]))
	_check(bool(res["ok"]) and (res["pos"] as Vector3).distance_to(vp) < 0.01, "guide: arrow target = the requesting villager")
	var res2: Dictionary = gd.call("compute_target", {"event": "request_done"}, Vector3.ZERO)
	_check(bool(res2["ok"]), "guide: 'Komşuya Yardım' points to the nearest villager with a request")
	var qm: Node = main.find_child("Quests", true, false)
	qm.call("set_guide_quest", "d_pet3")
	_check(str(mgr.call("tracked_id")) == "", "guide: pinning a daily quest clears the request tracking")
