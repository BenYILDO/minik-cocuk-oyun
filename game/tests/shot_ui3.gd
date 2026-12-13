extends SceneTree
## HUD screenshots of a mid-game island-1 player (NOT headless, MINIK_TOUCH=1): planted field (water can pill),
## unseen store ("Yeni!" badge), touch controls. Landscape phone resolutions:
## godot --path game --resolution 2796x1290 --script res://tests/shot_ui3.gd -- <out_dir> <suffix> --profile=ui3

var out_dir := "user://shots_ui3"
var suffix := ""
var gs: Node
var ui: Node


func _initialize() -> void:
	var n := 0
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			if n == 0:
				out_dir = a
			else:
				suffix = a
			n += 1
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(shot_name: String) -> void:
	await _frames(20)
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(shot_name + suffix + ".png"))
	print("SHOT ", shot_name + suffix)


func _run() -> void:
	await _frames(2)
	gs = root.get_node("GameState")
	ui = root.get_node("UI")
	gs.reset_game()
	gs.add_coins(1250, "test")
	gs.add_gems(40, "test")
	gs.set_flag("tutorial_done", true)
	gs.set_data("current_map", "island")
	if suffix.contains("arr"):   # arrival from Sonbahar Limanı by boat
		gs.set_data("boat", {"boathouse": true, "built": true, "trailer": true, "launched": true, "rowed": true, "level": 2})
		Engine.set_meta("travel_fade", true)
	root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(300)
	for i in 3:
		ui.call("close_panels")
		await _frames(30)
	# plant + water one plot so the water can pill shows
	var plots := get_nodes_in_group("farm_plot")
	if not plots.is_empty():
		gs.add_item("seed_carrot", 2)
		var p: Node = plots[0]
		p.call("plant", "carrot")
		p.call("water")
	await _frames(60)
	ui.call("close_panels")
	await _shot("hud_island")
	if suffix.contains("arr"):
		quit()
		return
	var store := get_first_node_in_group("store_feature")
	store.call("open_panel", "dost")
	await _shot("store_dost")
	ui.call("close_panels")
	quit()
