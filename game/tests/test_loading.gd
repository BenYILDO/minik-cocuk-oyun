extends SceneTree
## Headless: --headless --path game --script res://tests/test_loading.gd -- --profile=test
## Forces the staged loading flow (animated loading screen + one build stage per frame) and checks that it
## finishes, the player can move afterwards, and the tips list is sane.

# loaded at runtime (not preload): these scripts use the UI autoload, which a --script test cannot resolve at compile time
var LoadingScreen: GDScript
var Transition: GDScript

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func _run() -> void:
	LoadingScreen = load("res://scripts/ui/loading_screen.gd")
	Transition = load("res://scripts/ui/transition.gd")
	# tips
	check(LoadingScreen.get_script_constant_map()["TIPS"].size() >= 15, "at least 15 tips (%d)" % LoadingScreen.get_script_constant_map()["TIPS"].size())
	var tips_ok := true
	for t in LoadingScreen.get_script_constant_map()["TIPS"]:
		if typeof(t) != TYPE_STRING or str(t).strip_edges() == "":
			tips_ok = false
	check(tips_ok, "every tip is a non-empty string")
	var gs := root.get_node("/root/GameState")
	gs.reset_game()
	Engine.set_meta("force_loading", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	check(not main.loaded, "main not loaded right after first frame (staged)")
	var ls: Node = main.loading_screen
	check(ls != null and is_instance_valid(ls), "loading screen is shown")
	var frames := 0
	var t0 := Time.get_ticks_msec()
	var seen_progress := 0.0
	while not main.loaded and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
		frames += 1
		if ls != null and is_instance_valid(ls):
			seen_progress = maxf(seen_progress, float(ls.progress))
	Engine.remove_meta("force_loading")
	check(main.loaded, "loading finished (%d frames, %d ms)" % [frames, Time.get_ticks_msec() - t0])
	check(frames > 10, "build was spread over several frames (%d)" % frames)
	check(seen_progress >= 0.99, "progress bar reached 100%% (%.2f)" % seen_progress)
	check(ls == null or not is_instance_valid(ls), "loading screen removed")
	var player := get_first_node_in_group("player") as CharacterBody3D
	check(player != null, "player exists")
	check(get_first_node_in_group("world") != null, "world exists")
	check(main.stage_log.size() >= 10, "stage log filled (%d stages)" % main.stage_log.size())
	check(not root.get_viewport().disable_3d, "3D rendering re-enabled")
	if player != null:
		var p0 := player.global_position
		Input.action_press("move_forward")
		for i in 40:
			await physics_frame
		Input.action_release("move_forward")
		check(player.global_position.distance_to(p0) > 0.3, "player can move after loading")
	# transition helper
	Transition.set("instant", true)
	var tr: Node = Transition.cover(self, "Deneme…", "boat")
	await tr.covered
	check(Transition.current(self) != null, "transition covers the screen")
	tr.reveal()
	await tr.revealed
	await process_frame
	check(Transition.current(self) == null, "transition frees itself after reveal")
	print("RESULT ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	gs.reset_game()
	quit(fails)
