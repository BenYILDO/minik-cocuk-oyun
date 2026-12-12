extends SceneTree
## Çocuk dostu sürüş testi: joystick yönüne dönüş, yerinde dönüş, otomatik geri vites, sıkışma kurtarma,
## güvenli iniş noktası, oyuncu-araba senkronu, araç kamerası (uzak + geniş).
## Run: Godot --headless --path game --script res://tests/test_car_drive_kids.gd -- --profile=kids

const START := Vector2(-6.0, 4.0)

var gs: Node
var car: Node
var vehicle: CharacterBody3D
var rig: Node3D
var player: Node3D
var t := 0.0
var step := -1
var fails := 0
var walls: Array[StaticBody3D] = []
var p0 := Vector3.ZERO
var yaw0 := 0.0
var sub := 0


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func _release() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "run"]:
		Input.action_release(a)


func _gy(x: float, z: float) -> float:
	return float(gs.call("ground_y", x, z))


func _place(yaw: float) -> void:
	vehicle.place(Vector3(START.x, _gy(START.x, START.y) + 0.3, START.y), yaw)
	rig.set("yaw", 0.0)
	rig.call("_apply_rotation")
	p0 = vehicle.global_position
	t = 0.0
	sub = 0


func _wall(pos: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	root.add_child(b)
	b.global_position = pos
	walls.append(b)


func _clear_walls() -> void:
	for w in walls:
		w.queue_free()
	walls.clear()


func _next(s: int) -> void:
	step = s
	t = 0.0
	sub = 0
	_release()


func _process(delta: float) -> bool:
	t += delta
	if step >= 0:
		root.get_node("UI").call("close_panels")
		if rig != null:
			rig.set("_manual_t", 99.0)   # kamera takibi yaw'ı oynatmasın
	if step == -1:
		gs = root.get_node("GameState")
		gs.reset_game()
		gs.add_coins(3000, "test")
		root.add_child(load("res://scenes/main.tscn").instantiate())
		step = 0
		t = 0.0
		return false
	match step:
		0:
			if t > 0.6:
				car = get_first_node_in_group("car_feature")
				vehicle = car.vehicle
				car.on_shop_select("buy")
				player = gs.get_player()
				rig = get_first_node_in_group("camera_rig") as Node3D
				car.enter_car()
				_check(vehicle.kids_mode, "çocuk modu varsayılan açık")
				_place(0.0)
				_next(1)
		1:  # joystick sağa: araba sağa döner ve gider (yerinde dönüş)
			if sub == 0 and t > 0.4:
				_place(0.0)
				sub = 1
			if sub == 1:
				Input.action_press("move_right")
				if t > 0.35 and sub == 1:
					var dyaw := absf(angle_difference(0.0, vehicle.rotation.y))
					var moved := vehicle.global_position.distance_to(p0)
					print("  0.35s dyaw=", snappedf(dyaw, 0.01), " moved=", snappedf(moved, 0.01))
					_check(dyaw > 0.4 and moved < 1.5, "yerinde dönüş: 0.35 sn'de >0.4 rad döndü, <1.5 m gitti")
					sub = 2
			if sub == 2:
				Input.action_press("move_right")
				if t > 2.0:
					var err := absf(angle_difference(vehicle.rotation.y, -PI * 0.5))
					var dx := vehicle.global_position.x - p0.x
					print("  2s heading err=", snappedf(err, 0.01), " dx=", snappedf(dx, 0.1), " speed=", snappedf(vehicle.speed, 0.1))
					_check(err < 0.25, "joystick sağ: araba doğuya (sağa) döndü")
					_check(dx > 2.0, "joystick sağ: araba sağa doğru gitti (dx=%.1f)" % dx)
					_next(2)
		2:  # joystick geri: otomatik geri vites
			if sub == 0:
				_place(0.0)
				sub = 1
			Input.action_press("move_back")
			if sub == 1 and t > 0.9:
				print("  geri: speed=", snappedf(vehicle.speed, 0.1), " dz=", snappedf(vehicle.global_position.z - p0.z, 0.1))
				_check(vehicle.speed < -0.5, "joystick geri: araba geri vitese girdi")
				_check(vehicle.global_position.z > p0.z + 0.3, "geri giderken joystick yönüne (arkaya) gitti")
				sub = 2
			if sub == 2 and t > 3.6:
				var err2 := absf(angle_difference(vehicle.rotation.y, PI))
				print("  3.6s heading err (to +Z)=", snappedf(err2, 0.01))
				_check(err2 < 0.6, "geri manevradan sonra araba joystick yönüne döndü")
				_next(3)
		3:  # sıkışma: duvara sür -> kurtarma -> tekrar sıkışırsa yola ışınla
			if sub == 0:
				_place(0.0)
				_wall(Vector3(START.x, _gy(START.x, START.y) + 1.5, START.y - 7.0), Vector3(16.0, 3.0, 1.0))
				sub = 1
			Input.action_press("move_forward")
			if sub == 1 and t > 4.2:
				_check(vehicle.rescue_count >= 1, "2 sn sıkışınca kurtarma çalıştı (rescue=%d)" % vehicle.rescue_count)
				sub = 2
			if sub == 2 and t > 11.0:
				_check(vehicle.teleport_count >= 1, "tekrar sıkışınca yola ışınlandı (teleport=%d)" % vehicle.teleport_count)
				var pp := vehicle.global_position
				print("  ışınlanma sonrası pos=", pp)
				_check(pp.y > -5.0 and pp.y < 20.0, "ışınlanma sonrası araç dünyada")
				_clear_walls()
				_next(4)
		4:  # iniş: sol tarafta duvar varsa sağdan in
			if sub == 0:
				_place(0.0)
				var gy := _gy(START.x, START.y)
				_wall(Vector3(START.x - 2.4, gy + 1.5, START.y), Vector3(0.6, 3.0, 10.0))
				sub = 1
			if sub == 1 and t > 0.5:
				var ep: Vector3 = car.find_exit_point()
				var right := vehicle.global_transform.basis.x
				print("  iniş noktası=", ep, " car=", vehicle.global_position)
				_check((ep - vehicle.global_position).dot(right) > 1.5, "sol duvar: iniş noktası sağ tarafta")
				_check(car._exit_ok(ep), "iniş noktası boş alanda (çarpışma yok)")
				car.exit_car()
				_check(not car.driving, "araçtan inildi")
				var pd := player.global_position
				_check((pd - vehicle.global_position).dot(right) > 1.5, "oyuncu sağ tarafa indi")
				_clear_walls()
				_next(5)
		5:  # yeniden bin; oyuncu gövdesi araçla senkron, kamera geniş
			if sub == 0:
				_place(0.0)
				car.enter_car()
				sub = 1
			Input.action_press("move_forward")
			if t > 2.0:
				var d := player.global_position.distance_to(vehicle.global_position)
				var moved2 := vehicle.global_position.distance_to(p0)
				print("  senkron mesafe=", snappedf(d, 0.01), " moved=", snappedf(moved2, 0.1), " fov=", snappedf((rig.get("camera") as Camera3D).fov, 0.1), " arm=", snappedf(float(rig.get("_arm_len")), 0.1))
				_check(moved2 > 4.0, "araba ilerledi (%.1f m)" % moved2)
				_check(d < 1.5, "oyuncu gövdesi arabayla senkron (%.2f m)" % d)
				_check((rig.get("camera") as Camera3D).fov > 70.0, "araç kamerası FOV hızla açıldı")
				_check(float(rig.get("_arm_len")) > float(rig.get("distance")) + 1.8, "araç kamerası daha uzak")
				_check(float(vehicle.top_speed()) <= 12.0, "azami hız sokaklar için makul (<=12 m/s)")
				_check(absf(vehicle.rotation.x) < 0.001 and absf(vehicle.rotation.z) < 0.001, "araba devrilmedi")
				_release()
				print("RESULT fails=", fails)
				quit(1 if fails > 0 else 0)
	return false
