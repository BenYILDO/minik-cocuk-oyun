extends SceneTree
## Run: godot --headless --path . --fixed-fps 60 --script res://tests/test_villagers.gd

var failed := false
var gs: Node
var talk_events: Array = []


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
	if ev == "villager_talk":
		talk_events.append(payload.get("name", ""))


func _in_house(p: Vector3, layout: Script) -> bool:
	for h in layout.HOUSES:
		var hp: Vector2 = h[0]
		if absf(p.x - hp.x) < 3.7 and absf(p.z - hp.y) < 3.15:
			return true
	return false


func _run() -> void:
	gs = root.get_node("GameState")
	var ui := root.get_node("UI")
	var layout := load("res://scripts/core/layout.gd") as Script
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(5)
	gs.call("reset_game")
	ui.call("close_panels")
	gs.connect("game_event", _on_event)
	var mgr: Node = main.find_child("Villagers", true, false)
	_check(mgr != null, "villagers manager found")
	if mgr == null:
		quit(1)
		return
	var vs: Array = mgr.get("villagers")
	_check(vs.size() >= 8 and vs.size() <= 10, "villager count %d in 8..10" % vs.size())
	var names := {}
	for v in vs:
		names[v.get("vname")] = true
		print("  - %s (%s) house %d" % [v.get("vname"), v.get("role"), v.get("home")])
	_check(names.size() == vs.size(), "unique names")
	# graph sanity: every edge on dry land, outside house footprints
	var bad := 0
	for e in mgr.get("edges"):
		var a: Vector2 = mgr.call("node_pos", e[0])
		var b: Vector2 = mgr.call("node_pos", e[1])
		var n := int(a.distance_to(b) / 0.5) + 1
		for i in range(n + 1):
			var p := a.lerp(b, float(i) / n)
			if float(gs.call("ground_y", p.x, p.y)) < -0.1 or _in_house(Vector3(p.x, 0, p.y), layout):
				bad += 1
				print("   bad edge point ", e, p)
				break
	_check(bad == 0, "graph edges avoid water and houses")
	# connectivity: every node reachable from the square
	var all_ok := true
	var from_id: int = mgr.call("node_id", "sqN")
	for nm in mgr.call("node_names"):
		if (mgr.call("route", from_id, mgr.call("node_id", nm)) as PackedVector3Array).is_empty():
			all_ok = false
			print("   unreachable ", nm)
	_check(all_ok, "all graph nodes reachable")

	Engine.time_scale = 4.0
	var start_pos := {}
	for v in vs:
		start_pos[v.get("vname")] = (v as Node3D).global_position
	var saw_farm := false
	var saw_sell := false
	var saw_sit := false
	var saw_play := false
	var went_in := ""
	var came_out := false
	var ground_bad := 0
	var in_house_bad := 0
	var frames := 0
	var maxf := 9000
	while frames < maxf:
		await process_frame
		frames += 1
		for v in vs:
			var act: String = v.get("activity")
			if act == "farming" or act == "watering":
				saw_farm = true
			elif act == "selling" and v.get("role") != "seller":
				saw_sell = true
			elif act == "sitting":
				saw_sit = true
			elif act == "playing":
				saw_play = true
			if bool(v.get("inside")):
				if went_in == "":
					went_in = v.get("vname")
					_check(not (v as Node3D).visible, "%s invisible while inside" % went_in)
			elif went_in != "" and v.get("vname") == went_in and not came_out and (v as Node3D).visible and act == "walking":
				came_out = true
			if frames % 20 == 0 and not bool(v.get("inside")):
				var p := (v as Node3D).global_position
				if absf(p.y - float(mgr.call("ground", p.x, p.z))) > 0.15:
					ground_bad += 1
				if _in_house(p, layout) and int(v.get("_phase")) != 5 and int(v.get("_phase")) != 7:
					in_house_bad += 1
		if saw_farm and saw_sell and saw_sit and saw_play and came_out:
			var allgoal := true
			for v in vs:
				if not bool(v.get("first_goal_reached")):
					allgoal = false
			if allgoal:
				break
	Engine.time_scale = 1.0
	print("frames used: ", frames, " sim_time=", snappedf(float(mgr.get("sim_time")), 0.1))
	for v in vs:
		print("  %s: act=%s step=%d goal=%s travelled=%.0f m" % [v.get("vname"), v.get("activity"), v.get("step_i"), v.get("first_goal_reached"), v.get("travelled")])
	var moved := 0
	for v in vs:
		if (v as Node3D).global_position.distance_to(start_pos[v.get("vname")]) > 1.0 or float(v.get("travelled")) > 3.0:
			moved += 1
	_check(moved >= vs.size() - 1, "villagers moved along the graph (%d/%d)" % [moved, vs.size()])
	var goals := 0
	for v in vs:
		if bool(v.get("first_goal_reached")):
			goals += 1
	_check(goals == vs.size(), "every villager reached its first goal (%d)" % goals)
	_check(saw_farm, "a farmer reached the field and farmed")
	_check(saw_sell, "a farmer sold at the market")
	_check(saw_sit, "someone sat on a bench")
	_check(saw_play, "a kid played")
	_check(went_in != "", "someone entered a house (%s)" % went_in)
	_check(came_out, "and came out again")
	_check(ground_bad == 0, "feet on the ground (violations %d)" % ground_bad)
	_check(in_house_bad == 0, "nobody walked through a house (violations %d)" % in_house_bad)
	for i in 5:
		_check(absf(float(mgr.call("door_angle", i))) < 3.0, "door %d angle sane" % i)

	# talking
	var player: Node3D = gs.call("get_player")
	var tv: Node = null
	# a villager with a request opens the request dialog instead of chat/gift (intended), so pick one without
	var rm := get_first_node_in_group("request_manager")
	for v in vs:
		if not bool(v.get("inside")) and (rm == null or (rm.call("request_for", str(v.get("vname"))) as Dictionary).is_empty()):
			tv = v
			break
	if tv == null:
		tv = vs[0]
	(tv as Node3D).visible = true
	tv.set("inside", false)
	mgr.set("gift_chance", 1.0)
	var coins_before := int(gs.get("coins"))
	var ia: Node = null
	for c in tv.get_children():
		if c is Interactable:
			ia = c
	_check(ia != null and str(ia.get("prompt")).ends_with("ile konuş"), "interactable prompt: " + str(ia.get("prompt") if ia else ""))
	ia.call("interact", player)
	await _frames(2)
	_check(tv.get("activity") == "talking", "villager enters talking state")
	_check(talk_events.has(tv.get("vname")), "villager_talk event emitted")
	var vd: Dictionary = gs.call("get_data", "villagers", {})
	_check(vd.has(tv.get("vname")), "gift recorded for today")
	var lines := {}
	for i in 6:
		lines[tv.call("_next_line")] = true
	_check(lines.size() >= 4, "lines rotate (%d distinct)" % lines.size())
	ui.call("close_panels")
	print("coins ", coins_before, " -> ", gs.get("coins"))
	print("RESULT: ", "FAILED" if failed else "ALL PASS")
	quit(1 if failed else 0)
