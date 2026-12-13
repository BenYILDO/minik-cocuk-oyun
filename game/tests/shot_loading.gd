extends SceneTree
## Windowed: Godot --path game --resolution 1280x720 --script res://tests/shot_loading.gd -- <outdir> [boat]
## Saves screenshots of the loading screen at a few moments and of a transition mid-way.
var out := "user://loading"


func _initialize() -> void:
	_run.call_deferred()


func _shot(n: String) -> void:
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("SHOT ", n)


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.get_node("GameState").reset_game()
	if a.size() > 1 and a[1] == "boat":
		Engine.set_meta("travel_title", "Sonbahar Adası")
	Engine.set_meta("force_loading", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var t0 := Time.get_ticks_msec()
	var marks := [0.25, 0.8, 1.3, 1.9, 2.3]
	var i := 0
	while not main.loaded:
		await process_frame
		if i < marks.size() and (Time.get_ticks_msec() - t0) / 1000.0 >= marks[i]:
			await _shot("load_%d" % i)
			i += 1
	Engine.remove_meta("force_loading")
	await _shot("game")
	var Tr: GDScript = load("res://scripts/ui/transition.gd")
	var tr: Node = Tr.cover(self, "Sonbahar Adası'na gidiliyor…", "boat")
	await create_timer(0.3).timeout
	await _shot("trans_mid")
	await tr.covered
	await create_timer(0.3).timeout
	await _shot("trans_full")
	tr.reveal()
	await create_timer(0.3).timeout
	await _shot("trans_open")
	await tr.revealed
	quit(0)
