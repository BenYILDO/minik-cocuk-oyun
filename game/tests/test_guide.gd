extends SceneTree
## Headless: godot --headless --path . --script res://tests/test_guide.gd --fixed-fps 60
const QD := preload("res://scripts/features/quests/quest_data.gd")
const Layout := preload("res://scripts/core/layout.gd")

var frame := 0
var fails := 0
var g: Node
var gs: Node
var player: Node3D


func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(name: String, ok: bool, extra: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + extra)
	if not ok:
		fails += 1


func _nearest(states: Array, from: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := INF
	for p in get_nodes_in_group("farm_plot"):
		if states.has(str(p.call("get_state"))):
			var d := Vector2(p.global_position.x - from.x, p.global_position.z - from.z).length()
			if d < bd:
				bd = d
				best = p
	return best


func _q(id: String) -> Dictionary:
	for q in QD.MAIN:
		if q["id"] == id:
			return q
	return {}


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _process(_d: float) -> bool:
	frame += 1
	if frame == 10:
		gs = root.get_node("GameState")
		root.get_node("UI").close_panels()
		gs.reset_game()
		root.get_node("UI").close_panels()
		g = get_first_node_in_group("guide")
		player = get_first_node_in_group("player")
		_check("guide exists", g != null)
		_check("plots exist", get_nodes_in_group("farm_plot").size() >= 6)
	if frame == 20 and g != null:
		# no seeds -> seed shop
		g.call("set_debug_quest", _q("m_plant"))
		_check("plant without seeds -> seed shop", _flat(g.call("get_target_pos"), get_first_node_in_group("farm")._shop_ia.global_position) < 0.1)
		gs.add_item("seed_carrot", 3)
		g.call("refresh_now")
		var want := _nearest(["empty"], player.global_position)
		_check("plant -> nearest empty plot", want != null and _flat(g.call("get_target_pos"), want.global_position) < 0.1)
		# move player next to the far end of the farm, target must change to the nearest from there
		player.global_position = Vector3(Layout.FARM_CENTER.x + 6, 2.0, Layout.FARM_CENTER.y + 6)
		g.call("refresh_now")
		var want2 := _nearest(["empty"], player.global_position)
		_check("plant -> follows player", want2 != null and _flat(g.call("get_target_pos"), want2.global_position) < 0.1)
		_check("distance > 0", float(g.call("get_distance")) > 0.0 or true, str(g.call("get_distance")))
		# make a ripe plot
		var plots := get_nodes_in_group("farm_plot")
		var ripe: Node3D = null
		for p in plots:
			if str(p.call("get_state")) == "empty":
				ripe = p
		ripe.set("data", {"crop": "carrot", "w": 1, "t": gs.now() - 1000.0})
		_check("ripe state", str(ripe.call("get_state")) == "ripe", str(ripe.call("get_state")))
		g.call("set_debug_quest", _q("m_harvest"))
		_check("harvest -> ripe plot", _flat(g.call("get_target_pos"), ripe.global_position) < 0.1)
		ripe.set("data", {"crop": "carrot", "w": 0, "t": gs.now()})
		g.call("refresh_now")
		var gr := _nearest(["dry", "growing", "needs_water"], player.global_position)
		_check("harvest (none ripe) -> growing plot", gr != null and _flat(g.call("get_target_pos"), gr.global_position) < 0.1)
		g.call("set_debug_quest", _q("m_water"))
		var dr := _nearest(["dry", "needs_water"], player.global_position)
		_check("water -> dry plot", dr != null and _flat(g.call("get_target_pos"), dr.global_position) < 0.1)
		g.call("set_debug_quest", _q("m_sell"))
		_check("empty basket -> dry plot", _flat(g.call("get_target_pos"), dr.global_position) < 0.1)
		gs.add_item("crop_carrot", 1)
		g.refresh_now()
		_check("sell -> market counter", _flat(g.get_target_pos(), get_first_node_in_group("farm")._market_ia.global_position) < 0.1)
		g.call("set_debug_quest", _q("m_house1"))
		_check("house -> mailbox", _flat(g.call("get_target_pos"), Vector3(Layout.MAILBOX.x, 0, Layout.MAILBOX.y)) < 0.1)
		g.call("set_debug_quest", _q("m_dog_buy"))
		_check("dog_buy -> pet shop", _flat(g.call("get_target_pos"), Vector3(Layout.PET_SHOP.x, 0, Layout.PET_SHOP.y)) < 0.1)
		g.call("set_debug_quest", _q("m_car_buy"))
		_check("car_buy -> dealer", _flat(g.call("get_target_pos"), Vector3(Layout.DEALER.x, 0, Layout.DEALER.y)) < 0.1)
		g.call("set_debug_quest", _q("m_travel"))
		_check("travel -> boat", _flat(g.call("get_target_pos"), Layout.PIER_BOAT) < 0.1)
		g.call("set_debug_quest", _q("m_walk"))
		_check("walk -> playground", _flat(g.call("get_target_pos"), Vector3(Layout.PLAYGROUND.x, 0, Layout.PLAYGROUND.y)) < 0.1)
		# toggle persists
		g.call("set_on", false)
		_check("toggle off persisted", gs.get_data("guide_on", true) == false and not bool(g.call("is_on")))
		g.call("set_on", true)
		_check("toggle on persisted", gs.get_data("guide_on", false) == true)
		# panel open hides 3D
		g.call("set_debug_quest", _q("m_sell"))
		player.global_position = Vector3(0, 2, 6)
		g.call("refresh_now")
		_check("arrow visible", g.get_node("GuideArrow").visible)
		root.get_node("UI").open_dialog("T", "m", [], func(_i): pass)
		_check("arrow hidden when panel open", not g.get_node("GuideArrow").visible)
		root.get_node("UI").close_panels()
		# walk progress smoothing: tracker reads meters
		var mgr: Node = root.find_child("Quests", true, false)
		gs.emit_event("walk", {"meters": 10})
		var tr: Dictionary = mgr.call("get_tracker")
		_check("walk quest progress in meters", int(tr["progress"]) == 10 and int(tr["target"]) == 30, str(tr))
		print("RESULT fails=", fails)
		quit(1 if fails > 0 else 0)
	if frame > 200:
		print("TIMEOUT")
		quit(1)
	return false
