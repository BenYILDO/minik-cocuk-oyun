extends SceneTree
## Non-headless: Godot --path . --resolution 1280x720 --script res://tests/shot_villagers.gd -- <out_dir>

var out_dir := "user://villagers"
var gs: Node
var main: Node
var cam: Camera3D
var mgr: Node


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out_dir = a[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	gs = root.get_node("GameState")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _shot(nm: String, pos: Vector3, look: Vector3, fov: float = 60.0) -> void:
	cam.fov = fov
	cam.global_position = pos
	cam.look_at(look, Vector3.UP)
	cam.make_current()
	await process_frame
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(nm + ".png"))
	print("SHOT ", nm)


func _find(pred: Callable) -> Node:
	for v in mgr.get("villagers"):
		if pred.call(v):
			return v
	return null


func _wait_for(pred: Callable, max_frames: int = 6000) -> Node:
	var n := 0
	while n < max_frames:
		var v := _find(pred)
		if v != null:
			return v
		await process_frame
		n += 1
	return null


func _vp(v: Node) -> Vector3:
	return (v as Node3D).global_position


## camera in front of the villager (looking along its facing), offset distance d, height h
func _front_shot(nm: String, v: Node, d: float, h: float, side: float = 0.0, fov: float = 55.0) -> void:
	var yaw: float = ((v.get("visual") as Node3D).rotation.y)
	var f := Vector3(sin(yaw), 0, cos(yaw))
	var r := f.cross(Vector3.UP)
	var p := _vp(v)
	print(nm, " villager ", v.get("vname"), " at ", p, " yaw ", yaw)
	await _shot(nm, p + f * d + r * side + Vector3(0, h, 0), p + Vector3(0, 0.8, 0), fov)


func _run() -> void:
	await create_timer(0.4).timeout
	gs.call("reset_game")
	root.get_node("UI").call("close_panels")
	for cl in root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	cam = Camera3D.new()
	cam.far = 500.0
	root.add_child(cam)
	var we := main.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we != null:
		we.environment.fog_enabled = false
	mgr = main.find_child("Villagers", true, false)
	await create_timer(0.3).timeout
	# seller at the market
	var seller := _find(func(v): return v.get("role") == "seller")
	await _wait_for(func(v): return v.get("role") == "seller" and v.get("activity") == "selling")
	print("seller pos ", _vp(seller), " vis ", (seller as Node3D).visible)
	await _shot("01_seller_market", Vector3(10.5, 2.4, -6.5), Vector3(16, 1.2, -9.2), 58.0)
	await _shot("01b_seller_closeup", Vector3(11.8, 3.4, -9.4), Vector3(16.2, 1.6, -9.2), 50.0)
	Engine.time_scale = 6.0
	# farmers in the field
	var f1 := await _wait_for(func(v): return v.get("activity") == "farming" or v.get("activity") == "watering")
	Engine.time_scale = 1.0
	if f1 != null:
		await create_timer(0.8).timeout
		var fp := _vp(f1)
		await _shot("02_farmers_field", fp + Vector3(0, 3.2, -6.0), fp + Vector3(1.0, 0.5, 1.5), 62.0)
		await _shot("02b_farmer_side", fp + Vector3(3.2, 1.5, 0.5), fp + Vector3(0, 0.7, 0.3), 50.0)
	# street walkers
	Engine.time_scale = 4.0
	var sw := await _wait_for(func(v): return v.get("activity") == "walking" and _vp(v).x > 30.0 and absf(_vp(v).z) < 3.0)
	Engine.time_scale = 1.0
	if sw != null:
		var sp := _vp(sw)
		await _shot("03_street", sp + Vector3(-9, 3.5, 5), sp + Vector3(2, 0.8, 0), 62.0)
		await _front_shot("03b_walker_front", sw, 3.4, 1.3, 0.5)
	# entering a house
	Engine.time_scale = 5.0
	var ent := await _wait_for(func(v): return int(v.get("_phase")) == 2 and v.get("_do_action") == "home" and Vector2(_vp(v).x, _vp(v).z).distance_to(v.get("_door_pos")) < 3.5)
	Engine.time_scale = 1.0
	if ent != null:
		var hp: Vector2 = mgr.call("house_pos", ent.get("home"))
		var hf: Vector2 = mgr.call("house_fwd", ent.get("home"))
		var hc := Vector3(hp.x + hf.x * 3.6, _vp(ent).y, hp.y + hf.y * 3.6)
		var side := Vector3(hf.y, 0, -hf.x)
		await _shot("04_door_approach", hc + Vector3(hf.x, 0, hf.y) * 4.0 + side * 2.0 + Vector3(0, 1.8, 0), hc + Vector3(0, 1.1, 0), 55.0)
		for i in 3:
			await create_timer(0.5).timeout
			await _shot("04_door_%d" % (i + 1), hc + Vector3(hf.x, 0, hf.y) * 4.0 + side * 2.0 + Vector3(0, 1.8, 0), hc + Vector3(0, 1.1, 0), 55.0)
	Engine.time_scale = 6.0
	var sitter := await _wait_for(func(v): return v.get("activity") == "sitting" and float(v.get("_do_t")) > 1.0)
	Engine.time_scale = 1.0
	if sitter != null:
		await create_timer(0.6).timeout
		await _front_shot("07_sitting", sitter, 3.2, 1.6, 0.8, 50.0)
	Engine.time_scale = 6.0
	var kid := await _wait_for(func(v): return v.get("activity") == "playing" and v.get("role") == "kid" and float(v.get("_do_t")) > 1.0)
	Engine.time_scale = 1.0
	if kid != null:
		await create_timer(0.4).timeout
		await _front_shot("08_kid_playing", kid, 3.4, 1.5, 0.5, 55.0)
	# close-up of 3 villagers side by side on the square
	var picks: Array = []
	for nm in ["Ayşe Teyze", "Can", "Ali Dede"]:
		picks.append(_find(func(v): return v.get("vname") == nm))
	var base := Vector3(-3.0, 1.045, 11.0)
	for i in picks.size():
		var v: Node3D = picks[i]
		v.set("inside", false)
		v.visible = true
		v.global_position = base + Vector3(1.6 * i, 0, 0)
		v.set("_talk_t", 9999.0)
		(v.get("visual") as Node3D).rotation.y = 0.0
		(v.get("visual") as Node3D).scale = Vector3.ONE * float(v.get("body_scale"))
	await create_timer(0.8).timeout
	await _shot("05_closeup_three", base + Vector3(1.6, 1.2, 4.2), base + Vector3(1.6, 0.8, 0), 45.0)
	await _shot("05b_closeup_back", base + Vector3(1.6, 1.4, -4.2), base + Vector3(1.6, 0.8, 0), 45.0)
	# all remaining kinds side by side (second row of 4 + speech)
	var talker: Node = picks[0]
	for p in picks:
		p.set("_talk_t", 0.0)
	talker.call("talk", gs.call("get_player"))
	await create_timer(0.5).timeout
	await _shot("06_speech", base + Vector3(-0.4, 1.7, 4.0), base + Vector3(0.0, 1.5, 0), 55.0)
	print("DONE")
	quit(0)
