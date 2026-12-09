extends SceneTree
## Not headless: godot --path . --resolution 1280x720 --script res://tests/shot_guide.gd --fixed-fps 60 -- <out_dir>
const QD := preload("res://scripts/features/quests/quest_data.gd")
const Layout := preload("res://scripts/core/layout.gd")
var out_dir := "user://shots_guide"
var gs: Node
var g: Node
var player: Node3D
var frame := 0
var jobs: Array = []
var step := 0
var wait := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.add_child(load("res://scenes/main.tscn").instantiate())
	jobs = [
		["reset", 200, "_j_reset"],
		["guide_arrow", 70, "_j_arrow"],
		["guide_walking", 50, "_j_walk"],
		["guide_beacon", 60, "_j_beacon"],
		["guide_edge_back", 60, "_j_edge_back"],
		["guide_edge_side", 60, "_j_edge_side"],
		["guide_off", 40, "_j_off"],
	]


func _q(id: String) -> Dictionary:
	for q in QD.MAIN:
		if q["id"] == id:
			return q
	return {}


func _tp(x: float, z: float, yaw: float = PI) -> void:
	player.call("teleport", Vector3(x, gs.ground_y(x, z) + 0.2, z))
	var rig := get_first_node_in_group("camera_rig")
	if rig != null:
		rig.global_position = player.global_position
		if rig.get("yaw") != null:
			rig.set("yaw", yaw)


func _j_reset() -> void:
	gs = root.get_node("GameState")
	root.get_node("UI").close_panels()
	gs.reset_game()
	root.get_node("UI").close_panels()
	g = get_first_node_in_group("guide")
	player = get_first_node_in_group("player")
	gs.add_item("seed_carrot", 5)
	gs.set_data("guide_on", true)


func _j_arrow() -> void:
	_tp(0, 8)
	g.call("set_on", true)
	g.call("set_debug_quest", _q("m_sell"))


func _j_walk() -> void:
	_tp(4, 4)
	player.call("set", "velocity", Vector3.ZERO)


func _j_beacon() -> void:
	g.call("set_debug_quest", _q("m_plant"))
	_tp(Layout.FARM_CENTER.x, Layout.FARM_CENTER.y + 14)


func _j_edge_back() -> void:
	g.call("set_debug_quest", _q("m_travel"))
	_tp(0, 8)


func _j_edge_side() -> void:
	g.call("set_debug_quest", _q("m_car_buy"))
	_tp(30, 2)


func _j_off() -> void:
	g.call("set_on", false)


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
		root.get_node("UI").close_panels()
		call(job[2])
		wait = int(job[1])
	elif job[0] != "reset":
		root.get_node("UI").close_panels()
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(str(job[0]) + ".png"))
		print("SHOT ", job[0])
	step += 1
	return false
