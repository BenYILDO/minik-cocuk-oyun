extends SceneTree
## Screenshots: godot --path game --resolution 1280x720 --script res://tests/shot_store.gd -- <out_dir> --profile=magaza

var out_dir := "user://shots"
var gs: Node
var ui: Node
var cam: Camera3D
var StoreData: GDScript


func _process(_d: float) -> bool:
	return false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			out_dir = a
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(shot_name: String, keep_panel: bool = false) -> void:
	await _frames(25)
	if not keep_panel and ui.call("is_panel_open"):
		ui.call("close_panels")
		await _frames(25)
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(shot_name + ".png"))
	print("SHOT ", shot_name)


func _look(from: Vector3, at: Vector3) -> void:
	cam.global_position = from
	cam.look_at(at, Vector3.UP)


func _run() -> void:
	StoreData = load("res://scripts/features/store/store_data.gd")
	await _frames(2)
	gs = root.get_node("GameState")
	ui = root.get_node("UI")
	gs.reset_game()
	gs.add_coins(500, "test")
	gs.set_flag("tutorial_done", true)
	gs.call("set_level", "car_level", 5)
	gs.add_gems(95, "test")
	StoreData.grant("hat_captain")
	StoreData.equip("hat_captain")
	StoreData.grant("car_paint_rainbow")
	StoreData.equip("car_paint_rainbow")
	root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(120)   # the daily-reward card opens by itself after ~1.5 s
	ui.call("close_panels")
	await _frames(5)
	var store := get_first_node_in_group("store_feature")
	var player: Node3D = gs.get_player()
	for tab in ["dost", "alet", "sus"]:
		store.call("open_panel", tab)
		await _shot("gem2_tab_" + tab, true)
	ui.close_panels()
	gs.add_gems(400, "test")
	for id in ["pet_rabbit", "pet_pony", "golden_can", "decor_home"]:
		StoreData.grant(id)
	StoreData.equip("pet_rabbit")
	store.call("open_panel", "alet")
	await _shot("gem2_tab_alet_owned", true)
	ui.close_panels()
	var gate_cls: GDScript = load("res://scripts/features/store/parent_gate.gd")
	gate_cls.call("mark_passed")
	store.call("open_panel", "packs")
	await _shot("gem2_tab_packs", true)
	ui.close_panels()
	cam = Camera3D.new()
	cam.fov = 50
	root.add_child(cam)
	cam.make_current()
	var comp := get_first_node_in_group("companions")
	var pp := player.global_position
	await _frames(30)
	var pet: Node3D = comp.get("pet")
	pet.global_position = pp + Vector3(1.4, 0, 0.9)
	pet.rotation.y = 2.4
	_look(pp + Vector3(0.6, 1.4, 4.2), pp + Vector3(0.5, 0.8, 0))
	await _shot("gem2_rabbit")
	StoreData.equip("pet_pony")
	comp.call("_refresh_all")
	await _frames(20)
	pet = comp.get("pet")
	pet.global_position = pp + Vector3(1.6, 0, 1.2)
	pet.rotation.y = 2.4
	_look(pp + Vector3(0.6, 1.6, 4.6), pp + Vector3(0.5, 0.8, 0))
	await _shot("gem2_pony")
	pet.rotation.y = PI * 0.5
	_look(pet.global_position + Vector3(4.0, 1.3, 0.5), pet.global_position + Vector3(0, 0.7, 0))
	await _shot("gem2_pony_side")
	var d := get_nodes_in_group("house")
	var df := comp.get_node_or_null("HomeDecor")
	if df != null:
		var fp: Vector3 = (df.get_child(0) as Node3D).global_position
		pet.global_position = fp + Vector3(0, 0, 5)
		_look(fp + Vector3(-1, 4.5, 8.0), fp + Vector3(-1, 0.8, 0))
		await _shot("gem2_decor")
	quit()
