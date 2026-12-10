extends SceneTree
## Not headless: godot --path . --resolution 1280x720 --script res://tests/shot_safe_area.gd -- <out_dir>
## Set MINIK_SAFE_INSET="left,top,right,bottom" to fake a notch. Shots: hud, toast, settings.

var out_dir := "user://shots_safe"
var frame := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	print("SHOT ", n)


func _process(_d: float) -> bool:
	frame += 1
	var ui := root.get_node("UI")
	if frame == 5:
		for t in root.find_children("*", "", true, false):
			if t.name == "TouchControls":
				(t as Control).visible = true
	if frame == 50:
		_shot("hud")
		ui.toast("Görev tamam: Havuç ek ve sula! Ödülünü Görevler'den almayı unutma, harika gidiyorsun!", Color(1, 0.9, 0.3))
	if frame == 70:
		_shot("toast")
	if frame == 71:
		var sp = load("res://scripts/ui/settings_panel.gd")
		sp.open()
	if frame == 100:
		_shot("settings")
		quit()
	return false
