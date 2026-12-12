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
	# 1. store panel
	store.call("open_panel", "gems")
	await _shot("store_1_gems", true)
	store.call("open_panel", "closet")
	await _shot("store_2_closet", true)
	ui.close_panels()
	var gate_cls: GDScript = load("res://scripts/features/store/parent_gate.gd")
	gate_cls.call("reset")
	store.call("open_panel", "packs")
	await _shot("store_3_gate", true)
	ui.close_panels()
	gate_cls.call("mark_passed")
	store.call("open_panel", "packs")
	await _shot("store_4_packs", true)
	ui.close_panels()
	# 2. world: cat + hat, car skins
	StoreData.grant("pet_cat")
	StoreData.equip("pet_cat")
	await _frames(40)
	cam = Camera3D.new()
	cam.fov = 50
	root.add_child(cam)
	cam.make_current()
	var comp := get_first_node_in_group("companions")
	var cat: Node3D = comp.get("cat")
	for h in get_nodes_in_group("hud"):
		pass
	var pp := player.global_position
	cat.global_position = pp + Vector3(1.3, 0, 0.9)
	cat.rotation.y = 2.4
	comp.set("_idle_t", 0.0)
	_look(pp + Vector3(0.6, 1.4, 4.2), pp + Vector3(0.5, 0.8, 0))
	await _shot("store_5_cat_hat")
	StoreData.grant("hat_crown")
	StoreData.equip("hat_crown")
	comp.call("_on_stroke")
	await _frames(10)
	_look(pp + Vector3(0.6, 1.4, 4.2), pp + Vector3(0.5, 0.8, 0))
	await _shot("store_6_crown_hearts")
	# car: rainbow, then legend
	var cf := get_first_node_in_group("car_feature")
	var veh: Node3D = cf.get("vehicle")
	veh.visible = true
	veh.global_position = pp + Vector3(9, 0.2, 5)
	veh.set_physics_process(false)
	comp.call("_refresh_all")
	var base := veh.global_position
	_look(base + Vector3(5.0, 2.4, 3.5), base + Vector3(0, 0.7, 0))
	await _shot("store_7_car_rainbow")
	StoreData.grant("car_legend")
	StoreData.equip("car_legend")
	comp.call("_refresh_all")
	_look(base + Vector3(5.0, 2.4, 3.5), base + Vector3(0, 0.7, 0))
	await _shot("store_8_car_legend")
	_look(base + Vector3(-4.5, 2.6, 5.0), base + Vector3(0, 0.9, 0.5))
	await _shot("store_9_car_legend_back")
	quit()
