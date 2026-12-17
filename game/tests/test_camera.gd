extends SceneTree
## Headless camera test: auto-follow convergence, manual-rotation pause, backpedal dead-zone,
## camera never inside bodies / below terrain while spinning 360 deg next to a house wall and a hill.
## Run: Godot --headless --path . --fixed-fps 60 --script res://tests/test_camera.gd

const Layout := preload("res://scripts/core/layout.gd")

var gs: Node
var player: CharacterBody3D
var rig: Node3D
var cam: Camera3D
var f := 0
var phase := 0
var fails := 0
var yaw0 := 0.0
var spin_i := 0
var spin_bad := 0
var spin_min_len := 99.0
var spots: Array = []     # [name, pos(Vector3 player), ...]
var spot_i := 0
var lag_at_release := 0.0


func _initialize() -> void:
	# frame counts below assume ~60 fps: cap headless (otherwise uncapped, so 150 frames < 1.5 s)
	Engine.max_fps = 60
	gs = root.get_node("GameState")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _gy(x: float, z: float) -> float:
	return float(gs.call("ground_y", x, z))


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func camera_near() -> float:
	return cam.near


func camera_far() -> float:
	return cam.far


func _release() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "run"]:
		Input.action_release(a)


func _next(p: int) -> void:
	phase = p
	f = 0
	_release()


## Camera yaw that sits exactly behind the player's model facing.
func _behind_yaw() -> float:
	var vy := (player.get_node("Visual") as Node3D).rotation.y
	return atan2(-sin(vy), -cos(vy))


func _find_wall(from: Vector3, to: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.get("position", Vector3.INF) as Vector3


## First point walking inward from 60 m where terrain is >= 3 m high (a hill slope).
func _slope(c: Vector2, dv: Vector3) -> Vector3:
	var d := 60.0
	while d > 0.0:
		var x := c.x + dv.x * d
		var z := c.y + dv.z * d
		if _gy(x, z) >= 3.0:
			return Vector3(x, 0.0, z)
		d -= 0.5
	return Vector3.INF


func _cam_bad() -> bool:
	var space := player.get_world_3d().direct_space_state
	var p := cam.global_position
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.08
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, p)
	q.collision_mask = 1
	if not space.intersect_shape(q, 1).is_empty():
		return true
	if not space.intersect_point(PhysicsPointQueryParameters3D.new() if false else _pt(p), 1).is_empty():
		return true
	return p.y < _gy(p.x, p.z) + 0.3


func _pt(p: Vector3) -> PhysicsPointQueryParameters3D:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = p
	q.collision_mask = 1
	return q


func _process(_delta: float) -> bool:
	if player == null:
		player = gs.get_player()
		rig = get_first_node_in_group("camera_rig") as Node3D
		if player == null or rig == null:
			return false
		cam = rig.get("camera") as Camera3D
	f += 1
	if phase > 0 and root.get_node('UI').call('is_panel_open'):
		root.get_node('UI').call('close_panels')
	match phase:
		0:
			if f == 59:
				root.get_node("UI").call("close_panels")
				# Keep the steering arc clear of the solid seed stand at (16, 9).
				player.call("teleport", Vector3(-5.0, _gy(-5.0, 6.0) + 0.5, 6.0))
			if f == 160:
				_check(player.is_on_floor(), "player on floor")
				yaw0 = float(rig.get("yaw"))
				_next(1)
		1:  # circle: forward + right for 1.2 s -> yaw must swing
			Input.action_press("move_forward")
			Input.action_press("move_right")
			if f == 72:
				print('  dbg pos=', player.global_position, ' vel=', player.velocity, ' panel=', root.get_node('UI').call('is_panel_open'))
				var d := absf(angle_difference(yaw0, float(rig.get("yaw"))))
				print("  circle yaw change deg=", rad_to_deg(d))
				_check(d > deg_to_rad(40.0), "auto-follow rotates camera while circling (>40 deg)")
				lag_at_release = absf(angle_difference(float(rig.get("yaw")), _behind_yaw()))
				print("  lag at release deg=", rad_to_deg(lag_at_release))
				_next(2)
		2:  # keep forward only: camera must settle behind within 1.5 s
			Input.action_press("move_forward")
			if f == 90:
				var lag := absf(angle_difference(float(rig.get("yaw")), _behind_yaw()))
				print("  settled lag deg=", rad_to_deg(lag))
				_check(lag < deg_to_rad(8.0), "camera yaw behind player within 1.5 s")
				_next(3)
		3:  # backpedal: no spinning
			Input.action_press("move_back")
			if f == 1:
				yaw0 = float(rig.get("yaw"))
			if f == 60:
				var d2 := absf(angle_difference(yaw0, float(rig.get("yaw"))))
				print("  backpedal yaw change deg=", rad_to_deg(d2))
				_check(d2 < deg_to_rad(25.0), "backpedal does not spin the camera")
				_next(4)
		4:  # manual rotate pauses auto-follow
			if f == 1:
				rig.call("_rotate_by", Vector2(150.0, 0.0), 0.005)
				_check(bool(rig.call("is_user_rotating")), "is_user_rotating after drag")
				yaw0 = float(rig.get("yaw"))
			Input.action_press("move_forward")
			Input.action_press("move_right")
			if f == 60:
				var d3 := absf(angle_difference(yaw0, float(rig.get("yaw"))))
				print("  yaw change during pause deg=", rad_to_deg(d3))
				_check(d3 < deg_to_rad(1.0), "auto-follow paused 1 s after manual rotation")
			if f == 150:
				_check(not bool(rig.call("is_user_rotating")), "user-rotating flag clears after pause")
				_next(5)
		5:  # build collision spots
			_release()
			player.call("set_controls_enabled", false)
			var hc := Layout.HOUSES[0][0] as Vector2
			var sides := [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]
			for s in sides:
				var sv := s as Vector3
				var from := Vector3(hc.x, 1.5, hc.y) + sv * 14.0
				var hit := _find_wall(from, Vector3(hc.x, 1.5, hc.y))
				if hit != Vector3.INF:
					var pp := hit + sv * 0.5
					spots.append(["house " + str(sv), Vector3(pp.x, _gy(pp.x, pp.z) + 0.3, pp.z)])
			# player-lot house walls
			var wm := Layout.WINDMILL
			for ang in [0.0, 90.0, 180.0, 270.0]:
				var dv := Vector3(cos(deg_to_rad(ang)), 0, sin(deg_to_rad(ang)))
				var h2 := _slope(wm, dv)
				if h2 != Vector3.INF:
					var p2 := h2 + dv * 0.6
					spots.append(["hill " + str(ang), Vector3(p2.x, _gy(p2.x, p2.z) + 0.3, p2.z)])
			print("  spots=", spots.size())
			_check(spots.size() >= 6, "found wall + hill spots")
			spot_i = 0
			_next(6)
		6:  # teleport to spot
			if spot_i >= spots.size():
				_next(8)
				return false
			var sp := spots[spot_i] as Array
			player.call("teleport", sp[1] as Vector3)
			spin_i = 0
			spin_bad = 0
			spin_min_len = 99.0
			_next(7)
		7:  # spin camera 360 deg over 180 frames, check every frame
			if f < 30:
				return false
			if _cam_bad():
				spin_bad += 1
				if spin_bad <= 3:
					print("    bad cam at ", cam.global_position, " i=", spin_i, " pivot=", rig.get("pitch_pivot").global_position, " len=", cam.position.z, " player=", player.global_position, " hits=", player.get_world_3d().direct_space_state.intersect_point(_pt(cam.global_position), 3), " gy=", _gy(cam.global_position.x, cam.global_position.z))
			spin_i += 1
			var a := -PI + TAU * float(spin_i) / 180.0
			rig.set("yaw", wrapf(a, -PI, PI))
			rig.set("pitch", deg_to_rad(-8.0 if (spin_i / 45) % 2 == 0 else -35.0))
			rig.call("_apply_rotation")
			rig.set("_manual_t", 1.0)
			spin_min_len = minf(spin_min_len, cam.position.z)
			if spin_i >= 180:
				var sp2 := spots[spot_i] as Array
				_check(spin_bad == 0, "camera never inside body/terrain at " + str(sp2[0]) + " (min len " + str(snappedf(spin_min_len, 0.01)) + ")")
				spot_i += 1
				_next(6)
		8:
			rig.call("set_indoor", true)
			if f == 60:
				_check(absf(cam.fov - 78.0) < 2.0, "indoor fov wider (" + str(cam.fov) + ")")
				_check(absf(float(rig.get("_cam_len")) - 3.0) < 0.35 or float(rig.get("_cam_len")) < 3.0, "indoor distance <= 3 m (" + str(rig.get("_cam_len")) + ")")
				rig.call("set_indoor", false)
				_next(9)
		9:  # yakınlaştırma: tekerlek + pinch, sınırlar, dokunma sıfırlama, near/far
			if f == 1:
				rig.set("_manual_t", 0.0)
				rig.set("distance", 6.0)
				rig.call("zoom_by", -100.0)
				_check(is_equal_approx(float(rig.get("distance")), float(rig.get("min_distance"))), "tekerlek zoom alt sınırda kalır")
				rig.call("zoom_by", 100.0)
				_check(is_equal_approx(float(rig.get("distance")), float(rig.get("max_distance"))), "tekerlek zoom üst sınırda kalır")
				rig.set("distance", 6.0)
				var w := get_root().get_visible_rect().size.x
				var a := InputEventScreenTouch.new()
				a.index = 0; a.pressed = true; a.position = Vector2(w * 0.7, 300.0)
				rig.call("_unhandled_input", a)
				var b := InputEventScreenTouch.new()
				b.index = 1; b.pressed = true; b.position = Vector2(w * 0.7 + 100.0, 300.0)
				rig.call("_unhandled_input", b)
				_check(bool(rig.get("_pinching")), "iki parmak: pinch başladı")
				var dr := InputEventScreenDrag.new()
				dr.index = 1; dr.position = Vector2(w * 0.7 + 200.0, 300.0)   # parmaklar açıldı -> yakınlaş
				rig.call("_unhandled_input", dr)
				var d1 := float(rig.get("distance"))
				print("  pinch açılma distance=", d1)
				_check(d1 < 5.0, "parmaklar açılınca kamera yakınlaşır")
				dr = InputEventScreenDrag.new()
				dr.index = 1; dr.position = Vector2(w * 0.7 + 30.0, 300.0)    # kapandı -> uzaklaş
				rig.call("_unhandled_input", dr)
				_check(float(rig.get("distance")) > 6.5 and float(rig.get("distance")) <= 10.0, "parmaklar kapanınca uzaklaşır (sınırlı)")
				rig.call("reset_touch_state")
				_check(not bool(rig.get("_pinching")) and int(rig.get("_cam_touch")) == -1, "dokunma durumu sıfırlandı")
				# panel açıkken dokunuş kamerayı döndürmez
				rig.call("reset_touch_state")
				root.get_node("UI").call("open_dialog", "Test", "Merhaba", [{"id": "ok", "text": "Tamam"}], func(_i): pass)
				var c := InputEventScreenTouch.new()
				c.index = 2; c.pressed = true; c.position = Vector2(w * 0.8, 300.0)
				rig.call("_unhandled_input", c)
				_check(int(rig.get("_cam_touch")) == -1, "panel açıkken dokunuş kamerayı tutmaz")
				root.get_node("UI").call("close_panels")
				_check(is_equal_approx(camera_near(), 0.1) and is_equal_approx(camera_far(), 400.0), "near 0.1, far 400")
				print("RESULT fails=", fails)
				quit(1 if fails > 0 else 0)
	return false
