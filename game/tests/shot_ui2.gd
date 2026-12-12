extends SceneTree
## HUD / button-size screenshots (NOT headless, MINIK_TOUCH=1):
## godot --path game --resolution 1560x720 --script res://tests/shot_ui2.gd -- <out_dir> <suffix> --profile=ui2

var out_dir := "user://shots_ui2"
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
	gs.add_gems(12, "test")
	gs.set_flag("tutorial_done", true)
	root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(300)
	for i in 3:
		ui.call("close_panels")
		await _frames(30)
	for d in [["small", 0.8], ["medium", 1.0], ["large", 1.25]]:
		gs.call("set_button_scale", float(d[1]))
		await _shot("hud_" + str(d[0]))
	gs.call("set_button_scale", 1.0)
	root.get_node("UI").call("close_panels")
	var SP: GDScript = load("res://scripts/ui/settings_panel.gd")
	SP.call("open")
	await _shot("settings")
	ui.call("close_panels")
	gs.add_item("seed_carrot", 1)
	var store := get_first_node_in_group("store_feature")
	store.call("open_panel", "packs")
	await _frames(5)
	await _shot("store_packs")
	var G: GDScript = load("res://scripts/features/store/parent_gate.gd")
	G.call("open", "Aile Paketi  -  99,99 TL", func() -> void: pass)
	await _shot("gate")
	quit()
