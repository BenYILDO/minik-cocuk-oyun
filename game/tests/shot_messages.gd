extends SceneTree
## Not headless. Message placement check (toasts, notice cards, touch prompt) on the target screens:
##   MINIK_TOUCH=1 godot --path . --resolution 1560x720 --script res://tests/shot_messages.gd -- <out_dir> <name> [l,t,r,b]
## The optional insets (canvas px) fake a notch / Dynamic Island.

var out_dir := "user://shots_msg"
var shot_name := "msg"
var insets := Vector4.ZERO
var frame := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		shot_name = args[1]
	if args.size() > 2:
		var p := str(args[2]).split(",")
		if p.size() == 4:
			insets = Vector4(float(p[0]), float(p[1]), float(p[2]), float(p[3]))
	DirAccess.make_dir_recursive_absolute(out_dir)
	var gs := root.get_node("GameState")
	gs.call("reset_game")
	gs.call("set_flag", "tutorial_done", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	var ui := root.get_node("UI")
	var nf := root.get_node("Notifier")
	if frame == 10 and insets != Vector4.ZERO:
		ui.call("set_safe_insets", insets)
	if frame == 120:
		ui.call("close_panels")
		root.get_node("GameState").call("set_interaction_prompt", "Konuş (E)")
		nf.set("in_game_enabled", true)
		nf.call("notice", "shot1", "Domatesler hasata hazır!", "tomato", 1.0)
		nf.call("notice", "shot2", "Köpeğin acıktı, onu besle!", "dog", 1.0)
		ui.call("toast_icon", "coin", "+25 altın kazandın! Harika gidiyorsun, çiftçi!")
		ui.call("toast", "Görev tamam: Havuç ek ve sula!", Color(1, 0.9, 0.3))
	if frame == 140 or frame == 160:
		ui.call("close_panels")   # the daily reward panel may auto-open: messages are checked on the game view
	if frame == 175:
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(shot_name + ".png"))
		print("SHOT ", shot_name, " ", root.get_visible_rect().size)
		quit()
	return false
