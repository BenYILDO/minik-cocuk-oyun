extends SceneTree
## Camera screenshots (NOT headless):
## Godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/shot_camera.gd -- <out_dir>

const Layout := preload("res://scripts/core/layout.gd")
var out_dir := "user://camera"
var gs: Node
var player: CharacterBody3D
var rig: Node3D


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out_dir = a[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	gs = root.get_node("GameState")
	root.add_child(load("res://scenes/main.tscn").instantiate())
	_run.call_deferred()


func _shot(n: String) -> void:
	for i in 4:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	print("SHOT ", n)


func _wall(from: Vector3, to: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return player.get_world_3d().direct_space_state.intersect_ray(q).get("position", Vector3.INF) as Vector3


func _put(pos: Vector3, yaw: float, pitch: float) -> void:
	player.call("teleport", Vector3(pos.x, float(gs.call("ground_y", pos.x, pos.z)) + 0.3, pos.z))
	rig.set("yaw", yaw)
	rig.set("pitch", pitch)
	rig.call("_apply_rotation")
	rig.set("_manual_t", 5.0)
	await create_timer(0.7).timeout


func _run() -> void:
	await create_timer(1.0).timeout
	gs.call("reset_game")
	await create_timer(0.5).timeout
	root.get_node("UI").call("close_panels")
	player = gs.get_player()
	rig = get_first_node_in_group("camera_rig") as Node3D
	player.call("teleport", Vector3(8, 1.0, 6))
	await create_timer(1.0).timeout
	# 1. turning: circle right+forward
	Input.action_press("move_forward")
	Input.action_press("move_right")
	await create_timer(0.7).timeout
	await _shot("01_turning_a")
	await create_timer(0.6).timeout
	await _shot("01_turning_b")
	Input.action_release("move_right")
	await create_timer(1.5).timeout
	await _shot("01_turning_settled")
	Input.action_release("move_forward")
	player.call("set_controls_enabled", false)
	# 2. next to a house wall, camera looking at the wall from behind the player
	var hc := Layout.HOUSES[0][0] as Vector2
	var h := _wall(Vector3(hc.x, 1.5, hc.y - 14.0), Vector3(hc.x, 1.5, hc.y))
	await _put(h + Vector3(0, 0, -0.6), 0.0, deg_to_rad(-20))
	await _shot("02_wall_behind")
	await _put(h + Vector3(0, 0, -0.6), PI * 0.75, deg_to_rad(-30))
	await _shot("02_wall_diag")
	# 3. in front of the windmill hill, camera toward the hill
	var wm := Layout.WINDMILL
	var h2 := Vector3.INF
	var dd := 60.0
	while dd > 0.0:
		if float(gs.call("ground_y", wm.x, wm.y + dd)) >= 3.0:
			h2 = Vector3(wm.x, 0.0, wm.y + dd)
			break
		dd -= 0.5
	await _put(h2 + Vector3(0, 0, 0.6), PI, deg_to_rad(-12))
	await _shot("03_hill_into")
	await _put(h2 + Vector3(0, 0, 0.6), 0.0, deg_to_rad(-20))
	await _shot("03_hill_front")
	print("RESULT SHOTS DONE")
	quit()
