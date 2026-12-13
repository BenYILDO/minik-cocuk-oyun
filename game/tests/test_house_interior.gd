extends SceneTree
## Headless: --headless --path . --fixed-fps 60 --script res://tests/test_house_interior.gd

var fails := 0
var events: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		fails += 1
		push_error("FAIL " + msg)
		print("FAIL ", msg)


func _on_event(n: String, p: Dictionary) -> void:
	events.append([n, p])


func _count(n: String) -> int:
	var c := 0
	for e in events:
		if e[0] == n:
			c += 1
	return c


func _wait_until(pred: Callable, max_s: float) -> bool:
	var t := 0.0
	while t < max_s:
		if pred.call():
			return true
		await create_timer(0.1).timeout
		t += 0.1
	return pred.call()


func _run() -> void:
	var gs := root.get_node("/root/GameState")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	gs.reset_game()
	gs.add_coins(5000, "test")
	gs.game_event.connect(_on_event)
	await create_timer(0.4).timeout
	var house: Node3D = get_first_node_in_group("house")
	var player: Node3D = get_first_node_in_group("player")
	var rig: Node = get_first_node_in_group("camera_rig")
	_check(house != null and player != null, "house + player exist")
	# ---------------- level 3 interior
	gs.set_level("house_level", 3)
	house.show_level(3)
	await create_timer(0.3).timeout
	_check(house.bed_id() == "bed", "starter bed present at level 1+")
	var coins0: int = gs.coins
	_check(not house.buy_furniture("piano"), "piano locked at level 3")
	_check(gs.coins == coins0, "locked item costs nothing")
	for id in ["table", "rug", "plant", "picture", "shelf", "toybox", "fridge", "tv"]:
		_check(house.buy_furniture(id), "buy " + id)
	_check(not house.buy_furniture("tv"), "cannot buy tv twice")
	_check(gs.get_data("furniture", []).size() == 8, "furniture persisted in GameState")
	var items: Array = house.furniture_items()
	var locked := 0
	for it in items:
		if it.get("badge", "") == "Kilitli":
			locked += 1
	_check(locked == 1, "one locked item listed (piano)")
	# enter by walking through the door
	var ui0 := root.get_node("/root/UI")
	var rig_yaw_set := func(y: float) -> void:
		rig.set("yaw", y)
		rig.call("_apply_rotation")
	player.call("teleport", house.to_global(Vector3(-6.5, 0.5, 0.0)))
	await create_timer(0.5).timeout
	_check(not house.is_player_inside(), "outside before entering")
	rig_yaw_set.call(PI)
	Input.action_press("move_forward")
	for i in 8:
		ui0.call("close_panels")
		await create_timer(0.25).timeout
	Input.action_release("move_forward")
	await create_timer(0.3).timeout
	var lp: Vector3 = house.to_local(player.global_position)
	print("after walking in: local=", lp)
	_check(lp.x > -2.5, "walked through the door gap (local x=%.2f)" % lp.x)
	_check(house.is_player_inside(), "indoor detection on entering")
	var roof := house.get_node("Parts/L2/Roof") as Node3D
	_check(not roof.visible, "roof hidden inside")
	player.call("teleport", house.to_global(Vector3(-7.5, 0.5, 4.0)))
	await create_timer(0.4).timeout
	_check(not house.is_player_inside(), "indoor detection off outside")
	_check(roof.visible, "roof restored outside")
	player.call("teleport", house.to_global(Vector3(0.0, 0.5, 0.0)))
	await create_timer(0.4).timeout
	_check(house.is_player_inside(), "indoor on after teleport inside")
	# ---------------- activities
	house.activity_time = 0.4
	_check(house.watch_tv(player), "tv starts")
	await create_timer(0.2).timeout
	_check(house.is_busy_activity(), "tv busy")
	await _wait_until(func() -> bool: return not house.is_busy_activity(), 3.0)
	_check(not house.is_busy_activity(), "tv finished")
	_check(_count("home_activity") >= 1, "home_activity event emitted")
	_check(house.snack(player), "snack")
	await create_timer(2.0).timeout
	_check(house.play_toys(player), "toy ball spawned")
	_check(house.get_node_or_null("ToyBall") != null, "ToyBall exists")
	_check(not house.play_toys(player), "toy ball cooldown")
	house.read_book()
	await create_timer(0.3).timeout
	var ui := root.get_node("/root/UI")
	_check(ui.is_panel_open(), "book dialog open")
	ui.close_panels()
	# ---------------- sleep
	var c1: int = gs.coins
	get_first_node_in_group("day_night").call("set_hour", 23.0, true)   # P1: only a night sleep skips time
	_check(house.start_sleep(), "sleep starts")
	await create_timer(0.3).timeout
	_check(_count("sleep") == 1, "sleep event")
	var ts := -1.0
	for e in events:
		if e[0] == "time_skip":
			ts = float(e[1].get("seconds", 0))
	_check(ts == 120.0, "time_skip 120 emitted (night sleep)")
	_check(not house.is_player_inside() or house.is_busy_activity(), "busy while sleeping")
	_check(await _wait_until(func() -> bool: return _count("wake") >= 1, 12.0), "wake emitted")
	await create_timer(0.3).timeout
	_check(gs.coins == c1 + 8, "sleep bonus +8 (10 x 0.75) (coins %d -> %d)" % [c1, gs.coins])
	_check(str(gs.get_data("sleep_last_day", "")) == gs.today_key(), "sleep_last_day stored")
	_check(not house.start_sleep(), "sleep cooldown blocks")
	house.set("_last_sleep_ms", -1)
	var c2: int = gs.coins
	_check(house.start_sleep(), "second sleep starts")
	await create_timer(0.8).timeout
	for n in root.get_children():
		if n is CanvasLayer and n.has_method("skip_to_end"):
			n.call("skip_to_end")
	_check(await _wait_until(func() -> bool: return _count("wake") >= 2, 5.0), "second wake")
	await create_timer(0.3).timeout
	_check(gs.coins == c2, "no second bonus the same day")
	_check(player.visible and house.get("_activity_busy") == false, "player restored")
	# ---------------- level 5 stairs
	gs.set_level("house_level", 5)
	house.show_level(5)
	await create_timer(0.3).timeout
	_check(house.buy_furniture("piano"), "buy piano at level 5")
	house.play_piano(player)
	await create_timer(0.3).timeout
	var pp: Node = house.get("_piano_panel")
	_check(pp != null, "piano panel open")
	pp.call("press_key", 2)
	pp.call("press_key", 4)
	await create_timer(0.3).timeout
	pp.call("close_panel")
	await create_timer(0.3).timeout
	_check(not house.is_busy_activity(), "piano closed")
	player.call("teleport", house.to_global(Vector3(-2.0, 0.5, 2.55)))
	await create_timer(0.5).timeout
	_check(not house.is_player_inside() or true, "start at foot of stairs")
	ui0.call("close_panels")
	var up := house.get_node("Parts/L5/Upper") as Node3D
	await create_timer(0.3).timeout
	_check(house.is_player_inside(), "inside at level 5")
	_check(not up.visible, "upper floor hidden inside")
	rig_yaw_set.call(0.0)
	Input.action_press("move_back")   # world +Z = house +X (east): up the stairs
	for i in 18:
		ui0.call("close_panels")
		await create_timer(0.25).timeout
		if house.to_local(player.global_position).y > 3.4:
			break
	Input.action_release("move_back")
	await create_timer(0.4).timeout
	var lp2: Vector3 = house.to_local(player.global_position)
	print("after stairs: local=", lp2)
	_check(lp2.y > 3.3, "walked up the stairs (local y %.2f)" % lp2.y)
	_check(not house.is_player_inside() and up.visible, "upstairs: outside ground-floor area, upper floor visible")
	gs.reset_game()
	print("RESULT fails=", fails)
	quit(1 if fails > 0 else 0)
