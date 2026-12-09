extends SceneTree
## Non-headless: screenshot of the player carrying a crate. Run: Godot --path . --fixed-fps 60 --script res://tests/shot_carry.gd -- <out_dir>
var out_dir := "C:/Users/Yildiray/AppData/Local/Temp/claude/s/730630494773/scratchpad/shots"
var f := 0
var player: Node3D

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out_dir = a[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.add_child(load("res://scenes/main.tscn").instantiate())

func _process(_d: float) -> bool:
	f += 1
	var gs := root.get_node("GameState")
	var ui := root.get_node("UI")
	if f == 30:
		gs.reset_game()
	if f > 30 and ui.is_panel_open():
		ui.close_panels()
	if f == 40:
		player = gs.get_player()
		var crate: RigidBody3D = null
		for n in root.find_children("*", "RigidBody3D", true, false):
			var rb := n as RigidBody3D
			if rb.mass >= 18.0 and rb.mass <= 24.0:
				crate = rb
				break
		crate.global_position = Vector3(-3.0, gs.ground_y(-3.0, 6.0) + 0.5, 6.0)
		player.call("teleport", Vector3(-4.2, gs.ground_y(-4.2, 6.0) + 0.3, 6.0))
	if f == 80:
		Input.action_press("interact")
	if f == 83:
		Input.action_release("interact")
		Input.action_press("move_forward")
	if f == 130:
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join("carry_crate.png"))
		print("SHOT carrying=", player.call("is_carrying"), " anim=", player.anim_state)
		return true
	return false
