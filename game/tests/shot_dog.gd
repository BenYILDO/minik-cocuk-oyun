extends SceneTree
## Screenshots: godot --path . --resolution 960x540 --script res://tests/shot_dog.gd -- <out_dir>

var out_dir := "user://shots"
var gs: Node
var feat: Node
var player: Node3D
var dog: Node3D
var cam: Camera3D

func _process(_d: float) -> bool:
	return false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String) -> void:
	root.get_node("UI").close_panels()
	await _frames(30)
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)

func _look(from: Vector3, at: Vector3) -> void:
	cam.global_position = from
	cam.look_at(at, Vector3.UP)

func _run() -> void:
	await _frames(2)
	gs = root.get_node("GameState")
	gs.reset_game()
	gs.add_coins(3000, "test")
	root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(10)
	feat = get_first_node_in_group("dog_feature")
	player = gs.get_player()
	cam = Camera3D.new()
	cam.fov = 55
	root.add_child(cam)
	cam.make_current()
	# --- shop before purchase
	var sp: Vector3 = feat._shop.global_position
	var fwd: Vector3 = feat._shop.global_transform.basis.z
	player.teleport(sp - fwd * 9.0 + Vector3(0, 2, 0))
	await _frames(20)
	_look(sp + fwd * 7.5 + Vector3(0, 2.0, 0) + feat._shop.global_transform.basis.x * 1.0, sp + Vector3(0, 1.8, 0))
	await _shot("01_shop")
	_look(sp + fwd * 5.2 + Vector3(0, 1.3, 0) - feat._shop.global_transform.basis.x * 1.7, sp + fwd * 3.0 + Vector3(-0.0, 0.9, 0) - feat._shop.global_transform.basis.x * 1.7)
	await _shot("02_shop_window_puppy")
	# --- buy everything
	feat.buy_item("puppy")
	feat.set_dog_name("Boncuk")
	feat.set_dog_color("brown")
	feat.buy_item("kennel")
	feat.fill_bowl("food") if gs.get_count("dog_food") > 0 else null
	feat.buy_item("food")
	feat.fill_bowl("food")
	feat.fill_bowl("water")
	dog = feat.dog
	var kp: Vector3 = feat.kennel_pos()
	player.teleport(kp + Vector3(-4, 2, 6))
	await _frames(40)
	dog.set_physics_process(false)
	dog.global_position = kp + Vector3(-2.5, 0.2, 5.5)
	dog.model.rotation.y = 0.5
	_look(kp + Vector3(1.5, 1.8, 9.0), kp + Vector3(0, 0.7, 2.0))
	await _shot("03_kennel_lvl1_bowls")
	feat.buy_item("kennel")
	await _frames(5)
	_look(kp + Vector3(1.5, 1.8, 9.0), kp + Vector3(0, 0.7, 2.0))
	await _shot("04_kennel_lvl2")
	feat.buy_item("kennel")
	await _frames(5)
	_look(kp + Vector3(3.5, 2.2, 8.0), kp + Vector3(0, 0.9, 1.5))
	await _shot("05_kennel_lvl3")
	# --- dog poses (AI paused)
	var dp: Vector3 = kp + Vector3(-5, 0, 8)
	dog.global_position = Vector3(dp.x, GameState_ground(dp), dp.z)
	dog.model.rotation.y = 0.0
	for a in ["idle", "sit", "lie", "eat", "happy", "run", "dance"]:
		dog.model.anim = a
		dog.model.speed = 6.0 if a == "run" else 0.0
		await _frames(40)
		var dpos := dog.global_position
		_look(dpos + Vector3(1.6, 0.9, 2.2), dpos + Vector3(0, 0.4, 0))
		await _shot("06_dog_" + a)
	dog.model.rotation.y = 0.0
	dog.model.anim = "idle"
	feat.d.bond_xp = 600
	dog.apply_look()
	player.teleport(dog.global_position + Vector3(0, 1.0, 3.5))
	await _frames(10)
	var dpos2 := dog.global_position
	_look(dpos2 + Vector3(0.0, 1.2, 3.0), dpos2 + Vector3(0, 0.6, 0))
	await _shot("07_dog_hat_hud")
	# --- sleeping in kennel (real AI)
	dog.set_physics_process(true)
	player.teleport(kp + Vector3(0, 2, 7))
	await _frames(30)
	dog.start_sleep()
	for i in 20:
		await _frames(30)
		if dog.get_state_name() == "sleep":
			break
	await _frames(60)
	print("dog state: ", dog.get_state_name(), " inside=", feat.is_inside_kennel(dog.global_position))
	_look(kp + Vector3(0.0, 0.7, 3.2), kp + Vector3(0, 0.35, 0))
	await _shot("08_sleep_in_kennel")
	_look(kp + Vector3(3.5, 1.5, 4.5), kp + Vector3(0, 0.6, 0))
	await _shot("09_kennel_sleep_wide")
	quit()

func GameState_ground(p: Vector3) -> float:
	return gs.ground_y(p.x, p.z) + 0.1
