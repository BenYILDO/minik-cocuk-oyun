extends SceneTree
## Not headless: godot --path . --resolution 1280x720 --script res://tests/shot_story.gd --fixed-fps 60 -- <out_dir> [autumn]
## Pırpır on the guide arrow, a letter card, Deniz Nine's map, the map board; with "autumn": Ada 2 villagers.
const QD := preload("res://scripts/features/quests/quest_data.gd")
const SD := preload("res://scripts/features/story/story_data.gd")
var out_dir := "user://shots_story"
var autumn := false
var gs: Node
var player: Node3D
var frame := 0
var jobs: Array = []
var step := 0
var wait := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "autumn":
			autumn = true
		elif not a.begins_with("--"):
			out_dir = a
	DirAccess.make_dir_recursive_absolute(out_dir)
	gs = root.get_node("GameState")
	gs.reset_game()
	gs.set_flag("tutorial_done", true)
	gs.set_data("story", {"letters": [1, 3], "pending": [], "pieces": [], "lights": {}})
	if autumn:
		gs.set_data("current_map", "autumn")
		gs.set_data("unlocked_maps", ["island", "autumn"])
	root.add_child(load("res://scenes/main.tscn").instantiate())
	if autumn:
		jobs = [["wait", 120, "_j_none", false], ["story_ada2_village", 90, "_j_village", false],
			["story_ada2_pier", 90, "_j_pier", false], ["story_ada2_talk", 40, "_j_talk", true]]
	else:
		jobs = [["wait", 120, "_j_none", false], ["story_pirpir_guide", 60, "_j_guide", false],
			["story_letter", 20, "_j_letter", true], ["story_map", 20, "_j_map", true], ["story_board", 60, "_j_board", false]]


func _tp(x: float, z: float, yaw: float) -> void:
	root.get_node("UI").close_panels()
	player = get_first_node_in_group("player")
	player.call("teleport", Vector3(x, gs.ground_y(x, z) + 0.2, z))
	var rig := get_first_node_in_group("camera_rig")
	if rig != null:
		rig.global_position = player.global_position
		if rig.get("yaw") != null:
			rig.set("yaw", yaw)


func _story() -> Node:
	return get_first_node_in_group("story")


func _j_none() -> void:
	root.get_node("UI").close_panels()


func _j_guide() -> void:
	root.get_node("UI").close_panels()
	var g := get_first_node_in_group("guide")
	g.call("set_on", true)
	var q := {}
	for qq in QD.MAIN:
		if qq["id"] == "m_car_buy":
			q = qq
	g.call("set_debug_quest", q)
	_tp(10, 2, -PI * 0.5)


func _j_letter() -> void:
	_story().call("show_letter", 1)


func _j_map() -> void:
	root.get_node("UI").close_panels()
	var s := _story()
	(s.call("pieces") as Array).append_array([1, 2])
	(s.call("lights") as Dictionary)["island"] = true
	(s.call("lights") as Dictionary)["autumn"] = true
	(s.call("letters_read") as Array).append_array([2, 3, 4])
	s.call("open_map_panel")


func _j_board() -> void:
	root.get_node("UI").close_panels()
	_tp(SD.BOARD_POS.x + 0.5, SD.BOARD_POS.y + 3.5, 0.0)


func _j_village() -> void:
	_tp(-28, -12, PI * 0.25)


func _j_pier() -> void:
	_tp(-30, 44, -PI * 0.5)


func _j_talk() -> void:
	var vm := get_first_node_in_group("villager_manager")
	for v in vm.get("villagers"):
		if str(v.get("vname")) == "Memur Selin":
			var p: Vector3 = (v as Node3D).global_position
			_tp(p.x + 1.5, p.z - 2.5, PI)
			v.call("talk", player)


func _process(_d: float) -> bool:
	frame += 1
	if jobs.is_empty() or frame < 5:
		return false
	if wait > 0:
		wait -= 1
		return false
	if step >= jobs.size() * 2:
		quit(0)
		return true
	var job: Array = jobs[step / 2]
	if step % 2 == 0:
		call(job[2])
		wait = int(job[1])
	elif job[0] != "wait":
		if not bool(job[3]):
			root.get_node("UI").close_panels()
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(str(job[0]) + ".png"))
		print("SHOT ", job[0])
	step += 1
	return false
