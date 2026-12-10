extends SceneTree
## End-to-end check with REAL input (E presses through the player's interaction system) and
## real UI. Saves screenshots to the folder given as user arg.
## Run (not headless): Godot --path . --resolution 1280x720 --script res://tests/test_e2e.gd -- <dir>

var out := "user://e2e"
var gs: Node
var ui: Node
var fails := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	gs = root.get_node("GameState")
	ui = root.get_node("UI")
	root.add_child(load("res://scenes/main.tscn").instantiate())
	_run.call_deferred()


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func wait(s: float) -> void:
	await create_timer(s).timeout


func shot(n: String) -> void:
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("SHOT ", n)


func press_e() -> void:
	Input.action_press("interact")
	await physics_frame
	await physics_frame
	Input.action_release("interact")
	await wait(0.3)


func player() -> CharacterBody3D:
	return root.get_tree().get_first_node_in_group("player") as CharacterBody3D


## Put the player 1.2 m from target on the side facing `from`, wait for the interaction scan.
func go_near(target: Vector3, from_dir: Vector3 = Vector3(0, 0, 1)) -> void:
	var p := target + from_dir.normalized() * 1.2
	p.y = float(gs.call("ground_y", p.x, p.z)) + 0.3
	player().call("teleport", p)
	await wait(0.5)


func _run() -> void:
	await wait(0.2)
	gs.call("reset_game")
	gs.call("add_coins", 3000, "test")
	await wait(2.3)
	await shot("01_start_daily_popup")
	check(ui.call("is_panel_open"), "daily reward popup opened on first launch")
	ui.call("close_panels")
	await wait(0.3)

	# --- seed shop through real E press
	var farm := root.get_tree().get_first_node_in_group("farm")
	var seed_it := _find_interactable_near(Vector3(16, 0, 9), 4.0)
	check(seed_it != null, "seed shop interactable exists")
	if seed_it:
		await go_near(seed_it.global_position, Vector3(-1, 0, 0))
		await press_e()
		check(ui.call("is_panel_open"), "E opens the seed shop")
		await shot("02_seed_shop")
		farm.call("buy_seed", "carrot", 5)
		ui.call("close_panels")
	check(int(gs.call("get_count", "seed_carrot")) == 5, "bought 5 carrot seeds")

	# --- plant on first plot through E
	var plot_it := _find_interactable_near(Vector3(34, 0, 40), 5.0)
	if plot_it:
		await go_near(plot_it.global_position, Vector3(-1, 0, 0))
		await press_e()
		check(ui.call("is_panel_open"), "E on a plot opens plant menu")
		await shot("03_plant_menu")
		ui.call("close_panels")

	# --- house upgrade to 2
	var house := root.get_tree().get_first_node_in_group("house")
	house.set("build_time", 0.05)
	house.call("upgrade_house")
	await wait(1.3)
	house.call("upgrade_house")
	await wait(1.3)
	check(int(gs.call("get_level", "house_level")) == 2, "house level 2")

	# --- dog
	var dogf := root.get_tree().get_first_node_in_group("dog_feature")
	dogf.call("buy_item", "puppy")
	await wait(0.2)
	ui.call("close_panels")
	dogf.call("set_dog_name", "Boncuk")
	dogf.call("buy_item", "kennel")
	ui.call("close_panels")
	check(bool(dogf.call("owned")), "dog owned")
	var dg: Node3D = dogf.get("dog")
	check(dg != null and dg.call("get_state_name") != "follow", "dog roams freely by default (not glued to the player)")
	check(not bool(dg.call("is_called")), "dog not called by default")
	await wait(0.3)
	var call_btn_visible := false
	for n in root.find_children("*", "CanvasLayer", true, false):
		if n.has_method("_on_call_dog"):
			call_btn_visible = bool(n.get("_call_btn").visible)
	check(call_btn_visible, "Cagir (call dog) HUD button visible once dog is owned")
	check(bool(dogf.call("call_dog")), "call_dog makes the dog follow")
	check(dg.call("get_state_name") == "follow" and bool(dg.call("is_called")), "called dog is in follow state")
	check(not bool(dogf.call("call_dog")), "calling again sends the dog back to roaming")
	check(dg.call("get_state_name") == "roam", "dog back to roam after second call")

	# --- car: buy, then enter/exit with real E presses
	var carf := root.get_tree().get_first_node_in_group("car_feature")
	carf.call("on_shop_select", "buy")
	ui.call("close_panels")
	await wait(0.3)
	var veh: Node3D = carf.get("vehicle")
	await go_near(veh.global_position, Vector3(-1, 0, 0) * 1.5)
	dg.global_position = player().global_position + Vector3(0.4, 0.2, 0)   # dog right next to the player
	await wait(0.2)
	await press_e()
	check(bool(carf.get("driving")), "E next to the car enters it")
	await wait(0.5)
	check(bool(carf.get("driving")), "still driving 0.5 s later (no instant exit)")
	Input.action_press("move_forward")
	await wait(2.0)
	await shot("04_driving")
	Input.action_release("move_forward")
	await wait(1.0)
	await press_e()
	check(not bool(carf.get("driving")), "E exits the car")
	check(player().visible and player().get_node("Visual").visible, "player visible after exit")

	# --- overview with dog + house
	await go_near(Vector3(66, 0, 16), Vector3(0, 0, -1) * 8.0)
	await wait(2.0)
	await shot("05_house_dog")
	print("coins=", gs.get("coins"), " fails=", fails)
	print("RESULT ", "ALL OK" if fails == 0 else "FAILED")
	gs.call("reset_game")
	quit()


func _find_interactable_near(p: Vector3, r: float) -> Area3D:
	var best: Area3D = null
	var bd := r
	for n in root.get_tree().get_nodes_in_group("interactable"):
		var a := n as Area3D
		var d := Vector2(a.global_position.x - p.x, a.global_position.z - p.z).length()
		if d < bd:
			bd = d
			best = a
	return best
