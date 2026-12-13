extends SceneTree
## Non-headless: Godot --path . --resolution 1280x720 --script res://tests/shot_boat.gd -- <out_dir>
## Boat chain screenshots: lot, boathouse outside / inside, trailer on the car, ramp + lamp + moored boat, 3 boat levels.

const BD := preload("res://scripts/features/boat/boat_data.gd")
const BM := preload("res://scripts/features/boat/boat_model.gd")

var out_dir := "user://boat"
var gs: Node
var main: Node
var cam: Camera3D


func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		if not s.begins_with("--"):
			out_dir = s
	DirAccess.make_dir_recursive_absolute(out_dir)
	gs = root.get_node("GameState")
	gs.reset_game()
	gs.set_data("current_map", "island")
	gs.set_data("day_hour", 12.0)
	gs.set_level("house_level", 3)
	gs.set_level("car_level", 2)
	gs.coins = 50000
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _hide_ui(on: bool) -> void:
	for n in root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = not on


func _shot(nm: String, pos: Vector3, look: Vector3, fov: float = 60.0) -> void:
	cam.fov = fov
	cam.global_position = pos
	cam.look_at(look, Vector3.UP)
	cam.make_current()
	for i in 6:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(nm + ".png"))
	print("SHOT ", nm)


func _run() -> void:
	var b: Node = null
	for i in 200:
		await create_timer(0.1).timeout
		b = get_first_node_in_group("boat_feature")
		if b != null and get_first_node_in_group("car_feature") != null:
			break
	await create_timer(1.5).timeout
	root.get_node("UI").call("close_panels")
	cam = Camera3D.new()
	root.add_child(cam)
	_hide_ui(true)
	var c := BD.BOATHOUSE
	var gy: float = gs.ground_y(c.x, c.y)
	await _shot("boat_01_lot", Vector3(c.x - 4, gy + 9, c.y - 16), Vector3(c.x, gy, c.y))
	b.call("build_boathouse")
	b.call("open_chest")
	gs.add_item("boat_rope", 1)
	b.call("put_part", "rope")
	b.call("buy_part", "oar")
	b.call("buy_part", "paint", 1)
	root.get_node("UI").call("close_panels")
	await create_timer(0.3).timeout
	_hide_ui(true)
	await _shot("boat_02_boathouse", Vector3(c.x - 9, gy + 7, c.y - 15), Vector3(c.x, gy + 1.5, c.y))
	# interior from above with the roof hidden
	(b.get("_roof") as Node3D).visible = false
	await _shot("boat_03_inside", Vector3(c.x + 0.5, gy + 9.5, c.y - 5.5), Vector3(c.x, gy, c.y + 0.5), 62)
	b.call("buy_part", "wood")
	b.call("buy_part", "nails")
	b.call("finish_build")
	b.call("buy_trailer")
	root.get_node("UI").call("close_panels")
	await create_timer(0.3).timeout
	_hide_ui(true)
	await _shot("boat_04_built_inside", Vector3(c.x + 0.5, gy + 9.5, c.y - 5.5), Vector3(c.x, gy, c.y + 0.5), 62)
	(b.get("_roof") as Node3D).visible = true
	var cf: Node = get_first_node_in_group("car_feature")
	var veh: Node3D = cf.get("vehicle")
	var hs := BD.HITCH_SPOT
	veh.call("place", Vector3(hs.x, gs.ground_y(hs.x, hs.y) + 0.3, hs.y), 0.0)
	await create_timer(0.4).timeout
	await _shot("boat_045_hitch_spot", Vector3(hs.x - 10, gy + 7, hs.y - 10), Vector3(hs.x, gy + 1, hs.y + 4))
	b.call("hitch", true)
	veh.call("place", Vector3(50, gs.ground_y(50, 1) + 0.3, 1), PI * 0.5)
	await create_timer(0.5).timeout
	var vp := veh.global_position
	var rear := veh.global_transform.basis.z
	await _shot("boat_05_trailer", vp + rear * 3.0 + Vector3(0, 4, 9), vp + rear * 3.0 + Vector3(0, 0.8, 0))
	var rt := BD.RAMP_TOP
	veh.call("place", Vector3(rt.x + 1.0, gs.ground_y(rt.x + 1.0, rt.y - 3.0) + 0.3, rt.y - 3.0), PI + 0.6)
	await create_timer(0.4).timeout
	await _shot("boat_06_ramp_before", Vector3(rt.x + 8, 8, rt.y - 6), Vector3(rt.x - 3, 0, rt.y + 5))
	b.call("launch", true)
	root.get_node("UI").call("close_panels")
	await create_timer(3.5).timeout
	_hide_ui(true)
	await _shot("boat_07_launched", Vector3(rt.x + 6, 9, rt.y - 4), Vector3(BD.MOOR_ISLAND.x, -0.4, BD.MOOR_ISLAND.y - 4))
	# the single boat at the pier berth, seen from the pier
	await _shot("boat_075_berth", Vector3(BD.MOOR_ISLAND.x + 7, 3.5, BD.MOOR_ISLAND.y - 2), Vector3(BD.MOOR_ISLAND.x, 0.2, BD.MOOR_ISLAND.y))
	# three boat levels side by side (for the model look)
	var row := Node3D.new()
	root.add_child(row)
	var base := Vector3(BD.MOOR_ISLAND.x - 8, -0.3, BD.MOOR_ISLAND.y + 8)
	for lv in [1, 2, 3]:
		var mi := MeshInstance3D.new()
		mi.mesh = BM.boat(lv, BD.COLORS[1])
		mi.material_override = BM.vmat()
		mi.position = base + Vector3((lv - 2) * 6.0, 0, 0)
		mi.rotation.y = -PI * 0.5
		row.add_child(mi)
	await _shot("boat_08_levels", base + Vector3(0, 4.5, 13), base + Vector3(0, 1.4, 0), 55)
	quit()
