extends SceneTree
## Run: godot --headless --path . --script res://tests/test_water_can.gd -- --profile=agent_water
## Watering can: limited charges, empty-can hint, pump refill, persistence, golden can (double capacity,
## ONE charge for the 3x3 block), "water" events (one per plot watered), guide points at the pump when empty.

var WaterCan: GDScript
var StoreData: GDScript

var failed := false
var gs: Node


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true


func _frames(n: int) -> void:
	for i in n:
		await process_frame


var _waters := 0
var _water_counts := 0


func _on_ev(name: String, payload: Dictionary) -> void:
	if name == "water":
		_waters += 1
		_water_counts += int(payload.get("count", 0))


func _plant_all(plots: Array, idx: Array) -> void:
	for i in idx:
		(plots[i] as Node).set("data", {"crop": "carrot", "w": 0, "t": gs.call("now")})
		(plots[i] as Node).call("refresh")


func _load_map(map_id: String) -> Node:
	gs.call("set_data", "current_map", map_id)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(8)
	return main


func _run() -> void:
	WaterCan = load("res://scripts/features/farm/water_can.gd")
	StoreData = load("res://scripts/features/store/store_data.gd")
	gs = root.get_node("GameState")
	gs.call("reset_game")
	gs.call("set_flag", "tutorial_done", true)
	gs.connect("game_event", _on_ev)
	_check(WaterCan.CAPACITY == 6 and WaterCan.GOLDEN_CAPACITY == 12, "capacity consts 6 / golden 12")
	_check(WaterCan.level() == 6 and WaterCan.is_full(), "a fresh save starts with a full can")

	var main := await _load_map("island")
	var farm: Node = get_first_node_in_group("farm")
	var plots: Array = farm.call("all_plots")
	var pill: Node = null
	for n in root.find_children("WaterCanPill", "", true, false):
		pill = n
	_check(pill != null and not pill.visible, "HUD can pill exists and is hidden while nothing is planted")
	_plant_all(plots, [0, 1, 2, 3, 4, 5])
	await _frames(15)
	pill.call("refresh")
	_check(pill != null and pill.visible, "HUD can pill shows once something is planted")

	# ---- limit: 6 waterings, the 7th is refused
	var ok_n := 0
	for i in 6:
		if bool((plots[i] as Node).call("water")):
			ok_n += 1
	_check(ok_n == 6 and WaterCan.level() == 0 and WaterCan.is_empty(), "6 plots watered, can is empty (%d)" % ok_n)
	_check(_waters == 6 and _water_counts == 6, "one 'water' event ({count:1}) per plot watered")
	_plant_all(plots, [0])
	var ui: Node = root.get_node("UI")
	var t0: int = ui.call("toast_count")
	var r := bool((plots[0] as Node).call("water"))
	_check(not r and str(plots[0].call("get_state")) == "dry" and int(plots[0].get("data").get("w", 0)) == 0, "empty can: no water, plot stays dry")
	_check(int(ui.call("toast_count")) >= maxi(t0, 1), "empty can toast shown")
	_check(_waters == 6, "empty can emits no 'water' event")

	# ---- guide points at the pump when empty
	var sources := get_nodes_in_group("water_source")
	_check(sources.size() == 1, "one water source (pump) on island 1")
	var g: Node = get_first_node_in_group("guide")
	if g != null:
		g.call("set_debug_quest", {"id": "m_water", "event": "water", "count": 3, "coins": 1, "title": "x"})
		await _frames(3)
		var tp: Vector3 = g.call("get_target_pos")
		var src := sources[0] as Node3D
		_check(Vector2(tp.x - src.global_position.x, tp.z - src.global_position.z).length() < 0.5, "guide target = pump while the can is empty")
		g.call("set_debug_quest", {})

	# ---- refill at the pump (interactable "Kabı doldur")
	var prompt_ok := false
	for ia in get_nodes_in_group("interactable"):
		if str((ia as Interactable).prompt) == "Kabı doldur":
			prompt_ok = true
			(ia as Interactable).interact(null)
	_check(prompt_ok, "pump has the 'Kabı doldur' interactable")
	_check(WaterCan.level() == 6, "refill fills to full")
	_check(farm.call("refill_can") == 0, "refill on a full can adds nothing")
	_check(bool((plots[0] as Node).call("water")), "watering works again after refill")

	# ---- persistence
	WaterCan.use()
	WaterCan.use()
	_check(WaterCan.level() == 3, "level 3 after 1 + 2 uses")
	gs.call("save_game")
	gs.set("data", {})
	_check(WaterCan.level() == 6, "(sanity) wiped data reads as full")
	gs.call("load_game")
	_check(WaterCan.level() == 3, "can level persisted through save / load (%d)" % WaterCan.level())

	# ---- sleep refills
	gs.call("emit_event", "time_skip", {"seconds": 10.0})
	_check(WaterCan.level() == 6, "sleeping (time_skip) refills the can")

	# ---- golden can: capacity 12, one charge per 3x3 watering
	StoreData.grant("golden_can")
	_check(WaterCan.capacity() == 12, "golden can capacity 12")
	WaterCan.refill()
	_check(WaterCan.level() == 12, "golden can fills to 12")
	_plant_all(plots, [0, 1, 2, 3, 4, 5])
	_waters = 0
	_water_counts = 0
	_check(bool((plots[0] as Node).call("water")), "golden watering")
	_check(WaterCan.level() == 11, "3x3 block costs ONE charge (%d)" % WaterCan.level())
	_check(_waters == 4 and _water_counts == 4, "4 plots watered -> 4 'water' events (count each plot) (%d)" % _waters)
	# the 3x3 only needs a charge, not one per plot: a nearly empty can still waters the block
	gs.call("set_data", WaterCan.KEY, 1)
	_plant_all(plots, [0, 1, 2, 3, 4, 5])
	_check(bool((plots[0] as Node).call("water")) and WaterCan.level() == 0 and int(plots[4].get("data").get("w", 0)) == 1, "last charge still waters the whole block")
	main.queue_free()
	await _frames(4)

	# ---- island 2 (autumn): pump exists too
	var m2 := await _load_map("autumn")
	_check(get_nodes_in_group("water_source").size() == 1, "autumn farm has a water source")
	var f2: Node = get_first_node_in_group("farm")
	_check(f2 != null and bool(f2.get("autumn")), "autumn farm loaded")
	m2.queue_free()
	await _frames(2)

	print("RESULT: ", "FAILED" if failed else "ALL OK")
	quit(1 if failed else 0)
