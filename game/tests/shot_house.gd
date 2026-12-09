extends SceneTree
## Not headless: godot --path . --resolution 960x540 --script res://tests/shot_house.gd -- <out_dir>

var out_dir := "user://shots"
var gs: Node
var main: Node
var cam: Camera3D
var step := 0
var wait := 0
var jobs: Array = []

func _initialize() -> void:
	_setup.call_deferred()

func _setup() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	gs = root.get_node("/root/GameState")
	gs.reset_game()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	cam = Camera3D.new()
	cam.fov = 55
	root.add_child(cam)
	jobs = [["house", 0], ["house", 1], ["house", 3], ["house", 5], ["house_close", 4], ["autumn", 0], ["dock", 0]]

func _shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)

func _process(_d: float) -> bool:
	if main == null:
		return false
	if wait > 0:
		wait -= 1
		return false
	if step >= jobs.size() * 2:
		quit(0)
		return true
	var job: Array = jobs[step / 2]
	for cl in root.find_children("*", "CanvasLayer", true, false):
		cl.visible = false
	if step % 2 == 0:
		match job[0]:
			"house", "house_close":
				var house: Node3D = get_first_node_in_group("house")
				house.show_level(job[1])
				var base: Vector3 = house.global_position
				if job[0] == "house":
					cam.global_position = base + Vector3(-12, 12, -17)
					cam.look_at(base + Vector3(0, 2, 0))
				else:
					cam.global_position = base + Vector3(-1, 4, -12)
					cam.look_at(base + Vector3(0, 2.2, -1))
				cam.make_current()
			"autumn":
				gs.set_data("current_map", "autumn")
				main.queue_free()
				main = load("res://scenes/main.tscn").instantiate()
				root.add_child(main)
				cam.make_current()
				cam.global_position = Vector3(25, 22, 60)
				cam.look_at(Vector3(0, 0, 10))
			"dock":
				cam.global_position = Vector3(10, 5, 50)
				cam.look_at(Vector3(0, 0, 63))
		wait = 20 if job[0] != "autumn" else 40
	else:
		_shot("%s_%d_%d" % [job[0], job[1], step / 2])
	step += 1
	return false
