extends SceneTree
## Klasik araba sürüşü: W ileri, S geri, A/D araç eksenine göre (kameradan bağımsız), yerinde dönüş yok,
## geri giderken ters direksiyon, arkada sabit kamera (+ elle çevirme ve geri dönüş), dokunmatik pedallar
## (çoklu dokunuş), otomatik duruş, sıkışma kurtarma, güvenli iniş, Yıldız Turbo hız kademesi.
## Run: Godot --headless --path game --script res://tests/test_car_drive_kids.gd -- --profile=car2

const START := Vector2(-6.0, 4.0)
var StoreData: GDScript

var gs: Node
var car: Node
var vehicle: CharacterBody3D
var rig: Node3D
var player: Node3D
var tui: Node
var t := 0.0
var step := -1
var fails := 0
var walls: Array[StaticBody3D] = []
var p0 := Vector3.ZERO
var sub := 0
var vmax := 0.0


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
	rig.set("_veh_yaw", yaw)
	rig.set("_veh_off", 0.0)
	rig.set("yaw", yaw)
	p0 = vehicle.global_position
	t = 0.0
	sub = 0
	vmax = 0.0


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
	vmax = 0.0
	step = s
	t = 0.0
	sub = 0
	_release()


func _touch(btn: Control, idx: int, down: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.pressed = down
	ev.position = btn.global_position + btn.size * 0.5
	root.push_input(ev, true)


func _process(delta: float) -> bool:
	t += delta
	if vehicle != null:
		vmax = maxf(vmax, vehicle.speed)
	if step >= 0:
		root.get_node("UI").call("close_panels")
	if step == -1:
		OS.set_environment("MINIK_TOUCH", "1")
		StoreData = load("res://scripts/features/store/store_data.gd")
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
				_check(not ("kids_mode" in vehicle), "kids_mode kaldırıldı")
				_place(0.0)
				_next(1)
		1:  # W: ileri gider
			if sub == 0:
				_place(0.0)
				sub = 1
			Input.action_press("move_forward")
			if t > 1.6:
				var dz := vehicle.global_position.z - p0.z
				print("  W: speed=", snappedf(vehicle.speed, 0.1), " dz=", snappedf(dz, 0.1))
				_check(vehicle.speed > 2.0, "W: araba ileri hızlandı")
				_check(dz < -2.0, "W: araba ileri (-Z) gitti (dz=%.1f)" % dz)
				_check(absf(angle_difference(vehicle.rotation.y, 0.0)) < 0.05, "W: düz gitti, dönmedi")
				_next(2)
		2:  # S: duran araba geri gider
			if sub == 0:
				_place(0.0)
				sub = 1
			Input.action_press("move_back")
			if t > 1.4:
				var dz2 := vehicle.global_position.z - p0.z
				print("  S: speed=", snappedf(vehicle.speed, 0.1), " dz=", snappedf(dz2, 0.1))
				_check(vehicle.speed < -0.8, "S: duran araba geri vitese girdi")
				_check(dz2 > 0.8, "S: araba geri (+Z) gitti")
				_check(absf(angle_difference(rig.yaw, vehicle.rotation.y)) < 0.3, "geri giderken kamera arkada kaldı")
				_next(3)
		3:  # yerinde dönüş yok; D yalnız başına döndürmez
			if sub == 0:
				_place(0.0)
				sub = 1
			Input.action_press("move_right")
			if t > 1.0:
				var dy := absf(angle_difference(0.0, vehicle.rotation.y))
				_check(dy < 0.05 and vehicle.global_position.distance_to(p0) < 0.3, "duruyorken D: yerinde dönmedi")
				_next(4)
		4:  # W+D: kameradan bağımsız sağa döner (kamera 1.5 rad kaymış olsa da)
			if sub == 0:
				_place(0.0)
				rig.set("_veh_off", 1.5)
				rig.set("_manual_t", 99.0)
				sub = 1
			Input.action_press("move_forward")
			Input.action_press("move_right")
			if t > 1.5:
				print("  W+D: yaw=", snappedf(vehicle.rotation.y, 0.01), " speed=", snappedf(vehicle.speed, 0.1))
				_check(vehicle.rotation.y < -0.3, "W+D: araç sağa döndü (kamera açısından bağımsız)")
				_check(vmax > 1.5, "W+D: dönerken ilerledi")
				rig.set("_manual_t", 0.0)
				_next(5)
		5:  # W+A: sola
			if sub == 0:
				_place(0.0)
				sub = 1
			Input.action_press("move_forward")
			Input.action_press("move_left")
			if t > 1.5:
				_check(vehicle.rotation.y > 0.3, "W+A: araç sola döndü")
				_next(6)
		6:  # geri + D: gerçek araba gibi ters (arka sağa değil, burun sola)
			if sub == 0:
				_place(0.0)
				sub = 1
			Input.action_press("move_back")
			Input.action_press("move_right")
			if t > 1.2:
				print("  S+D: yaw=", snappedf(vehicle.rotation.y, 0.01), " speed=", snappedf(vehicle.speed, 0.1))
				_check(vehicle.speed < -0.8 and vehicle.rotation.y > 0.1, "S+D: geri giderken direksiyon ters (gerçek araba gibi)")
				_next(7)
		7:  # kamera: sabit arkada; elle çevir -> bırakınca ~1.5 sn sonra arkaya döner
			if sub == 0:
				_place(0.0)
				sub = 1
			if sub == 1:
				Input.action_press("move_forward")
				Input.action_press("move_right")
				if t > 1.2:
					_release()
					sub = 2
					t = 0.0
			if sub == 2 and t > 3.0:
				var d := absf(angle_difference(rig.yaw, vehicle.rotation.y))
				print("  kamera-araç yaw farkı=", snappedf(d, 0.01))
				_check(d < 0.2, "kamera aracın arkasında (fark %.2f rad)" % d)
				rig.call("_rotate_by", Vector2(300.0, 0.0), 0.005)
				var d2 := absf(angle_difference(rig.yaw, vehicle.rotation.y))
				_check(d2 > 0.8, "sağ tık/sürükleme kamerayı aracın etrafında döndürdü (%.2f rad)" % d2)
				sub = 3
				t = 0.0
			if sub == 3 and t > 0.8:
				var d3 := absf(angle_difference(rig.yaw, vehicle.rotation.y))
				_check(d3 > 0.5, "bırakınca ~1.5 sn bekler (hemen dönmedi)")
				sub = 4
			if sub == 4 and t > 5.0:
				var d4 := absf(angle_difference(rig.yaw, vehicle.rotation.y))
				_check(d4 < 0.2, "sonra yavaşça arkaya geri geldi (%.2f)" % d4)
				_next(8)
		8:
			if sub == 0:
				# Face away from the central fountain so the full turn is clear.
				_place(PI)
				tui = get_first_node_in_group("touch_controls")
				_check(not tui.joystick.visible and tui.car_pad.visible, "pedals replace stick")
				var pad: Dictionary = tui.car_pad.buttons
				for key in pad:
					_check(pad[key].label_text == "" and not pad[key].get_global_rect().intersects(tui.interact_button.get_global_rect()), "icon only, clear of exit " + key)
				_touch(pad.right, 11, true)
				sub = 1
			if sub == 1 and t > 0.4:
				_check(absf(angle_difference(PI, vehicle.rotation.y)) < 0.01 and absf(vehicle.speed) < 0.05, "steering alone never spins car")
				for wheel in vehicle.model._steer_pivots:
					_check(wheel.rotation.y < -0.32, "front wheel visibly turns")
				_touch(tui.car_pad.buttons.gas, 12, true)
				sub = 2
				t = 0.0
			if sub == 2 and t > 0.65:
				_check(vehicle.speed > 2.0 and angle_difference(PI, vehicle.rotation.y) < -0.2 and angle_difference(PI, vehicle.rotation.y) > -1.4, "gas and right turn progressively")
				_touch(tui.car_pad.buttons.right, 11, false)
				sub = 3
				t = 0.0
			if sub == 3 and t > 0.55:
				_check(absf(vehicle.steer) < 0.01 and vehicle.speed > 3.0, "steering returns while gas held")
				_check(absf(angle_difference(rig.yaw, vehicle.rotation.y)) < 0.15, "chase camera follows")
				_touch(tui.car_pad.buttons.gas, 12, false)
				_touch(tui.car_pad.buttons.brake, 13, true)
				sub = 4
				t = 0.0
			if sub == 4 and t > 0.75:
				_check(absf(vehicle.speed) < 0.5, "brake stops forward travel")
				_touch(tui.car_pad.buttons.left, 14, true)
				_check(tui.car_pad.axis() == Vector2(-1, -1), "left and brake together")
				_touch(tui.car_pad.buttons.left, 14, false)
				sub = 5
				t = 0.0
			if sub == 5 and t > 0.75:
				_check(vehicle.speed < -0.2, "held brake reverses after pause")
				tui._release_all()
				_check(tui.car_pad.axis().is_zero_approx(), "all fingers reset")
				_next(9)
		9:  # sıkışma: duvara sür -> kurtarma -> tekrar sıkışırsa yola ışınla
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
				_check(pp.y > -5.0 and pp.y < 20.0, "ışınlanma sonrası araç dünyada")
				_clear_walls()
				_next(10)
		10:  # iniş: sol tarafta duvar varsa sağdan in
			if sub == 0:
				_place(0.0)
				var gy := _gy(START.x, START.y)
				_wall(Vector3(START.x - 2.4, gy + 1.5, START.y), Vector3(0.6, 3.0, 10.0))
				sub = 1
			if sub == 1 and t > 0.5:
				var ep: Vector3 = car.find_exit_point()
				var right := vehicle.global_transform.basis.x
				_check((ep - vehicle.global_position).dot(right) > 1.5, "sol duvar: iniş noktası sağ tarafta")
				_check(car._exit_ok(ep), "iniş noktası boş alanda (çarpışma yok)")
				car.exit_car()
				_check(not car.driving, "araçtan inildi")
				_check(tui.joystick.visible and tui.jump_button.visible, "inince yürüme kontrolleri geri geldi")
				_check((player.global_position - vehicle.global_position).dot(right) > 1.5, "oyuncu sağ tarafa indi")
				_clear_walls()
				_next(11)
		11:  # yeniden bin; oyuncu gövdesi araçla senkron, kamera geniş
			if sub == 0:
				_place(0.0)
				car.enter_car()
				sub = 1
			Input.action_press("move_forward")
			if t > 2.0:
				var d := player.global_position.distance_to(vehicle.global_position)
				var moved2 := vehicle.global_position.distance_to(p0)
				_check(moved2 > 4.0, "araba ilerledi (%.1f m)" % moved2)
				_check(d < 1.5, "oyuncu gövdesi arabayla senkron (%.2f m)" % d)
				_check((rig.get("camera") as Camera3D).fov > 70.0, "araç kamerası FOV hızla açıldı")
				_check(float(rig.get("_arm_len")) > float(rig.get("distance")) + 1.8, "araç kamerası daha uzak")
				_check(float(vehicle.top_speed()) <= 12.0, "normal azami hız sokaklar için makul (<=12 m/s)")
				_check(absf(vehicle.rotation.x) < 0.001 and absf(vehicle.rotation.z) < 0.001, "araba devrilmedi")
				_next(12)
		12:  # Yıldız Turbo: sahip olunca gerçekten en hızlı kademe
			if sub == 0:
				gs.set_level("car_level", 5)
				vehicle.set_level(5)
				var top5: float = vehicle.top_speed()
				_check(absf(top5 - 12.0) < 0.01, "5. seviye araba normal tepe hızı 12")
				StoreData.grant("car_legend")
				StoreData.equip("car_legend")
				var top6: float = vehicle.top_speed()
				print("  legend top=", top6)
				_check(top6 > top5 * 1.15 and top6 < top5 * 1.25, "Yıldız Turbo sahipliği: ~%%20 daha hızlı (%.1f)" % top6)
				_place(0.0)
				sub = 1
			Input.action_press("move_forward")
			if t > 2.2:
				_check(vmax > 12.4, "efsane araba gerçekten 12'nin üstüne çıktı (en yüksek %.1f)" % vmax)
				print("RESULT fails=", fails)
				_release()
				quit(1 if fails > 0 else 0)
	return false
