extends SceneTree
## Headless check: godot --headless --path . --script res://tests/test_ui_quests.gd

var frame := 0
var mgr: Node

func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _process(_d: float) -> bool:
	frame += 1
	var gs := root.get_node("GameState")
	if frame == 5:
		mgr = root.find_child("Quests", true, false)
		print("manager: ", mgr)
		gs.emit_event("walk", {"meters": 30})
		for i in 5:
			gs.emit_event("jump", {})
		print("tracker after walk+jump: ", mgr.get_tracker())
		gs.emit_event("buy", {"item": "seed_carrot", "price": 5})
		for i in 3:
			gs.emit_event("plant", {"crop": "carrot"})
		print("tracker: ", mgr.get_tracker())
		print("quests data: ", gs.get_data("quests"))
		root.get_node("UI").toast("test")
		root.get_node("UI").open_shop("Test", [{"id": "a", "name": "Havuç", "desc": "x", "price": 5, "color": Color.ORANGE}], func(id): print("sel ", id))
		print("panel open: ", root.get_node("UI").is_panel_open())
		root.get_node("UI").close_panels()
		root.get_node("UI").celebrate("Hey", "sub")
		mgr.open_daily_panel()
		mgr.open_quests_panel()
	if frame == 20:
		quit()
	return false
