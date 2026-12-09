extends SceneTree
## Test helper: loads the main scene, drives the player and saves screenshots.
## Usage: Godot --path . --script res://tests/screenshot.gd -- <out_dir>

var out_dir := "user://shots"
var frame := 0
var player: Node3D

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _shot(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	var state := ""
	if player:
		state = str(player.get("anim_state")) + " pos=" + str(player.global_position)
	print("SHOT ", name, " ", state)

func _process(_delta: float) -> bool:
	frame += 1
	if player == null:
		for n in root.find_children("*", "CharacterBody3D", true, false):
			player = n
			break
	match frame:
		40: _shot("01_spawn")
		50: Input.action_press("move_forward")
		110: _shot("02_walk")
		120: Input.action_press("run")
		170: _shot("03_run")
		180: Input.action_press("jump")
		190: _shot("04_jump")
		191: Input.action_release("jump")
		230:
			Input.action_release("run")
			Input.action_release("move_forward")
			Input.action_press("move_left")
		280: _shot("05_turn_left")
		290: Input.action_release("move_left")
		330: _shot("06_idle")
		340: return true
	return false
