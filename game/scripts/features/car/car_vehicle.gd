extends CharacterBody3D
## Arcade car controller. Body only yaws (can never flip); the model child tilts to the ground.
## Front is -Z. Layer 5 (vehicle), mask 1|3.
## Ground contact is done with 4 wheel raycasts (world layer 1): the body origin is glued to the
## mean wheel-ground height while grounded, becomes airborne only when the ground really drops away
## (ramps / big jumps), each wheel visual follows its own hit and the sprung body squashes on landing.

const CarModel := preload("res://scripts/features/car/car_model.gd")
const Layout := preload("res://scripts/core/layout.gd")
## Sokaklar dar (yarı genişlik 3 m), meydan 30 m: hızlar çocuk için makul tutuldu.
const TOP_SPEEDS := [8.0, 9.0, 10.0, 11.0, 12.0]
const TURBO_MULT := 1.3
const KIDS_TURN_MAX := 3.0     # rad/s, yavaşken (yerinde dönüş dahil)
const KIDS_TURN_MIN := 1.5     # rad/s, tam hızda
const KIDS_REV_ENTER := deg_to_rad(140.0)
const KIDS_REV_EXIT := deg_to_rad(105.0)
const KIDS_REV_MAX_T := 1.6    # kısa geri manevra süresi (sn)
const STUCK_TIME := 2.0
const RESCUE_PUSH_T := 0.9
const RESCUE_AGAIN_WINDOW := 8.0
const GRAVITY := 13.0          # a bit floaty on purpose (kids game): longer, readable arcs
const LAUNCH_GAIN := 1.3       # ramp-lip vertical speed boost
const LAUNCH_MAX_VY := 7.0     # cap so full-speed upgraded cars still land on valid ground
const LAUNCH_MIN_VY := 1.2     # below this upward ground speed the car just rolls off (no launch)
const AIR_CONTROL := 0.35      # steering authority while airborne
const AIR_THROTTLE := 0.1      # throttle/brake authority while airborne
const LAND_SQUASH := 0.5       # landing impact speed -> spring velocity
const SQUASH_MAX_V := 4.0
const RAY_UP := 1.0          # rays start this far above the body origin
const RAY_DOWN := 2.5        # ... and reach this far below it
const SNAP := 0.28           # ground may fall away this much per frame before we call it airborne
const MAX_STEP_UP := 0.55    # ground jumping up more than this in one frame = wall, block it
const SUS_K := 230.0
const SUS_C := 15.0

var level: int = 1
var speed: float = 0.0
var steer: float = 0.0
var driving: bool = false
var boosting: bool = false
var meters_total: float = 0.0
var model: Node3D
var interactable: Interactable

var _dust: CPUParticles3D
var _horn: AudioStreamPlayer
var _ground_n: Vector3 = Vector3.UP
var _lean: float = 0.0
var _pitch: float = 0.0
var _prev_speed: float = 0.0
var _meter_acc: float = 0.0
var _settled: bool = false
var _grounded: bool = false
var _hull: CollisionShape3D
var _fit_n: Vector3 = Vector3.UP
var _vy: float = 0.0
var _gvy_pk: float = 0.0       # decaying peak of _gvy (the lip frames drag _gvy down just before a launch)
var _gvy: float = 0.0          # smoothed vertical speed of the ground under the car (for lip launches)
var _ema_dy: float = 0.0
var _sus_y: float = 0.0        # sprung body offset (visual)
var _sus_v: float = 0.0
var _air_pitch: float = 0.0
var _air_n: Vector3 = Vector3.UP
var _puff: CPUParticles3D
var air_time: float = 0.0
var last_impact: float = 0.0
var _hits: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _hit_ok: Array[bool] = [false, false, false, false]
var _anchors: Array[Vector2] = [Vector2(-0.95, -1.15), Vector2(-0.95, 1.15), Vector2(0.95, -1.15), Vector2(0.95, 1.15)]
var _ground_t: float = 0.0
var _ground_valid: bool = false
var _rays: Array[PhysicsRayQueryParameters3D] = []
var _horn_cd: float = 0.0
var _spawn_pos: Vector3 = Vector3.ZERO
## Çocuk modu: joystick yönü = arabanın gitmek istediği yön (kameraya göre).
var kids_mode: bool = true
## Kamera, araba hedef yöne yeterince dönmeden (joystick yana itiliyken) arkasına geçmesin.
var follow_allowed: bool = true
var rescue_count: int = 0
var teleport_count: int = 0
var _rev: bool = false
var _rev_t: float = 0.0
var _rev_lock: bool = false
var _stuck_t: float = 0.0
var _rescue_t: float = 0.0
var _since_rescue: float = 99.0
var _drive_yaw_rate: float = 0.0
static var _horn_stream: AudioStreamWAV


func _ready() -> void:
	collision_layer = 16
	collision_mask = 5
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	max_slides = 6
	# Hull collider sits above the wheels (the wheels themselves are raycasts), so slopes and
	# curbs never lift the car by a box corner.
	_hull = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.7, 0.7, 2.9)
	_hull.shape = box
	_hull.position = Vector3(0, 0.9, 0)
	add_child(_hull)
	model = CarModel.new()
	add_child(model)
	model.build(level)
	for i in 4:
		var q := PhysicsRayQueryParameters3D.new()
		q.collision_mask = 1
		q.exclude = [get_rid()]
		_rays.append(q)
	_dust = _make_dust()
	add_child(_dust)
	_puff = _make_puff()
	add_child(_puff)
	_horn = AudioStreamPlayer.new()
	_horn.stream = _get_horn()
	_horn.volume_db = -6.0
	add_child(_horn)
	interactable = Interactable.new()
	interactable.prompt = "Arabaya bin"
	interactable.radius = 2.6
	interactable.position = Vector3(0, 0.8, 0)
	add_child(interactable)


func set_level(lvl: int) -> void:
	level = clampi(lvl, 1, 5)
	if model != null:
		model.build(level)


func top_speed() -> float:
	return TOP_SPEEDS[level - 1] as float


func place(pos: Vector3, yaw: float) -> void:
	global_position = pos
	rotation = Vector3(0, yaw, 0)
	speed = 0.0
	velocity = Vector3.ZERO
	_settled = false
	_grounded = false
	_vy = 0.0
	_gvy = 0.0
	_gvy_pk = 0.0
	_sus_y = 0.0
	_sus_v = 0.0
	_air_pitch = 0.0
	_air_n = Vector3.UP
	_ground_n = Vector3.UP
	air_time = 0.0
	_spawn_pos = pos


func set_driving(on: bool) -> void:
	driving = on
	_settled = false
	if not on:
		Sfx.set_engine(false)
	if interactable != null:
		interactable.enabled = not on


func is_grounded() -> bool:
	return _grounded


func honk() -> void:
	if _horn_cd > 0.0:
		return
	_horn_cd = 0.4
	Sfx.play("horn", global_position)


func _physics_process(dt: float) -> void:
	_horn_cd = maxf(0.0, _horn_cd - dt)
	if not driving and _settled:
		return
	var throttle := 0.0
	var steer_in := 0.0
	var want_boost := false
	var kids := false
	_drive_yaw_rate = 0.0
	_since_rescue += dt
	if driving:
		var inp := GameState.get_move_input()
		if not UI.is_panel_open():
			if kids_mode:
				kids = true
				var kd := _kids_control(inp, dt)
				throttle = kd.x
				_drive_yaw_rate = kd.y
			else:
				throttle = -inp.y
				steer_in = inp.x
			want_boost = level >= 5 and Input.is_action_pressed("run") and throttle > 0.1
			if Input.is_action_just_pressed("jump"):
				honk()
		else:
			follow_allowed = true
		throttle = _stuck_rescue(throttle, inp, dt)
	boosting = want_boost
	var top := top_speed()
	var vmax := top * (TURBO_MULT if boosting else 1.0)
	var accel := 6.0 + level * 0.8
	if boosting:
		accel *= 2.2
	var brake := 16.0
	var air := not _grounded
	if air:
		accel *= AIR_THROTTLE
		brake *= AIR_THROTTLE
	if throttle > 0.05:
		if speed < -0.5:
			speed = minf(speed + brake * dt, 0.0)
		else:
			speed = move_toward(speed, vmax * minf(throttle, 1.0), accel * dt)
	elif throttle < -0.05:
		if speed > 0.5:
			speed = move_toward(speed, 0.0, brake * dt)
		else:
			speed = move_toward(speed, -top * 0.4 * minf(-throttle, 1.0), accel * 0.7 * dt)
	else:
		speed = move_toward(speed, 0.0, (0.4 if air else (5.0 if driving else 14.0)) * dt)

	if kids:
		# Doğrudan yön: dönüş hızı yaw'a yazılır, yerinde de döner (alt sınır).
		var yr := _drive_yaw_rate * (AIR_CONTROL if air else 1.0)
		rotation.y = wrapf(rotation.y + yr * dt, -PI, PI)
		var sv := 1.0 if speed >= -0.3 else -1.0
		steer = move_toward(steer, clampf(-yr / KIDS_TURN_MAX, -1.0, 1.0) * sv, 8.0 * dt)
	else:
		steer = move_toward(steer, steer_in, 5.0 * dt)
		var sf := clampf(absf(speed) / 3.0, 0.0, 1.0)
		var rate := lerpf(2.3, 1.1, clampf(absf(speed) / (top * 1.4), 0.0, 1.0)) * sf
		if air:
			rate *= AIR_CONTROL
		rotation.y -= steer * rate * signf(speed) * dt
	# Devrilme olmaz: gövde sadece yaw yapar; bir şey bozarsa otomatik düzelt.
	if absf(rotation.x) > 0.001 or absf(rotation.z) > 0.001:
		rotation = Vector3(0.0, rotation.y, 0.0)

	var fwd := -global_transform.basis.z
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	if _grounded:
		velocity.y = 0.0
	else:
		_vy -= GRAVITY * dt
		velocity.y = _vy
	var prev := global_position
	move_and_slide()
	if not _grounded:
		_vy = velocity.y

	var hit_wall := false
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var col := c.get_collider()
		if col is RigidBody3D:
			var rb := col as RigidBody3D
			var dir := fwd * signf(speed)
			var n := c.get_normal()
			var flat := Vector3(-n.x, 0.0, -n.z)
			if flat.length() > 0.1:
				dir = flat.normalized()
			var s := minf(absf(speed), 14.0)
			rb.apply_impulse(dir * s * rb.mass * 0.9 + Vector3.UP * rb.mass * s * 0.04, c.get_position() - rb.global_position)
		elif absf(c.get_normal().y) < 0.5:
			hit_wall = true
	if hit_wall:
		var along := get_real_velocity().dot(fwd)
		if absf(along) < absf(speed):
			speed = lerpf(speed, along, 0.6)

	_follow_ground(prev, dt)

	if driving:
		var d := Vector2(global_position.x - prev.x, global_position.z - prev.z).length()
		meters_total += d
		_meter_acc += d
		while _meter_acc >= 10.0:
			_meter_acc -= 10.0
			GameState.emit_event("drive", {"meters": 10})
	elif absf(speed) < 0.05 and _grounded:
		speed = 0.0
		_settled = true

	_update_visual(dt, top)
	Sfx.set_engine(driving, absf(speed) / maxf(top, 0.1))
	if global_position.y < -30.0:
		place(_spawn_pos, rotation.y)


## Çocuk sürüşü: joystick yönü (kameraya göre) = gitmek istenen yön.
## Döner: x = gaz (-1..1), y = yaw hızı (rad/s). Geri vites otomatik: çok ters yöndeyse kısa geri manevra.
func _kids_control(inp: Vector2, dt: float) -> Vector2:
	var mag := minf(inp.length(), 1.0)
	if mag < 0.12:
		_rev = false
		_rev_t = 0.0
		_rev_lock = false
		follow_allowed = true
		return Vector2.ZERO
	var dir := _cam_basis() * Vector3(inp.x, 0.0, inp.y)
	var want := atan2(-dir.x, -dir.z)
	var fd := angle_difference(rotation.y, want)
	var ad := absf(fd)
	if _rev:
		_rev_t += dt
		if ad < KIDS_REV_EXIT:
			_rev = false
		elif _rev_t > KIDS_REV_MAX_T:
			_rev = false
			_rev_lock = true     # yeter geri gitmek: ileri dönerek yön değiştir
	else:
		if ad < KIDS_REV_EXIT:
			_rev_lock = false
		elif ad > KIDS_REV_ENTER and not _rev_lock and absf(speed) < 4.0:
			_rev = true
			_rev_t = 0.0
	var vr := clampf(absf(speed) / top_speed(), 0.0, 1.0)
	var maxrate := lerpf(KIDS_TURN_MAX, KIDS_TURN_MIN, vr)
	var low := clampf(absf(speed) / 2.0, 0.8, 1.0)
	if _rev:
		var fb := angle_difference(rotation.y, want + PI)
		var thr := -mag * 0.7 * (1.0 - 0.5 * minf(absf(fb) / deg_to_rad(90.0), 1.0))
		follow_allowed = false
		return Vector2(thr, clampf(fb * 4.0, -maxrate, maxrate) * low)
	var k := clampf(ad / deg_to_rad(100.0), 0.0, 1.0)
	var thr2 := mag * (1.0 - smoothstep(0.3, 1.0, k))
	follow_allowed = absf(inp.x) < 0.35 and inp.y < 0.0
	return Vector2(thr2, clampf(fd * 5.0, -maxrate, maxrate) * low)


func _cam_basis() -> Basis:
	var rig := get_tree().get_first_node_in_group("camera_rig") if is_inside_tree() else null
	if rig != null and rig.has_method("get_yaw_basis"):
		return rig.call("get_yaw_basis") as Basis
	return Basis.IDENTITY


## Sıkışma kurtarma: gaz var ama araba ~2 sn kıpırdamadıysa hafif geri it; kısa sürede tekrar
## olursa en yakın yola ışınla.
func _stuck_rescue(throttle: float, inp: Vector2, dt: float) -> float:
	if _rescue_t > 0.0:
		_rescue_t -= dt
		return -0.7
	var real := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if absf(throttle) > 0.3 and real < 0.4 and _grounded and inp.length() > 0.3:
		_stuck_t += dt
	else:
		_stuck_t = maxf(0.0, _stuck_t - dt * 2.0)
	if _stuck_t >= STUCK_TIME:
		_stuck_t = 0.0
		rescue(_since_rescue < RESCUE_AGAIN_WINDOW)
		if _rescue_t > 0.0:
			return -0.7
	return throttle


## Kurtarma: hafif geri itme; teleport=true ise en yakın yola ışınlama.
func rescue(do_teleport: bool = false) -> void:
	_since_rescue = 0.0
	rescue_count += 1
	if do_teleport:
		teleport_to_road()
	else:
		_rescue_t = RESCUE_PUSH_T
		speed = -2.5


func teleport_to_road() -> void:
	var p := Vector2(global_position.x, global_position.z)
	var best := Vector2.ZERO
	var best_dir := Vector2(0, -1)
	var best_d := 1.0e9
	for road in Layout.ROADS:
		var pts: Array = road
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var ab := b - a
			var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
			var c := a + ab * t
			var d := p.distance_squared_to(c)
			if d < best_d:
				best_d = d
				best = c
				best_dir = ab.normalized()
	if best_d > 80.0 * 80.0:
		best = Layout.PARKING
		best_dir = Vector2(1, 0)
	var fwd := Vector2(-sin(rotation.y), -cos(rotation.y))
	if fwd.dot(best_dir) < 0.0:
		best_dir = -best_dir
	teleport_count += 1
	var y := GameState.ground_y(best.x, best.y) + 0.3
	place(Vector3(best.x, y, best.y), atan2(-best_dir.x, -best_dir.y))
	_rescue_t = 0.0


## Casts the 4 wheel rays from the current pose. Sets _hits/_hit_ok/_ground_t/_ground_valid and _ground_n target.
func _probe() -> Vector3:
	var space := get_world_3d().direct_space_state
	var b := global_transform.basis
	var org := global_position
	var sum := 0.0
	var n_ok := 0
	var pc := clampf(cos(model.rotation.x), 0.6, 1.0)   # tilted wheelbase is shorter in plan view
	for i in 4:
		var a := _anchors[i]
		var base := org + b * Vector3(a.x, 0.0, a.y * pc)
		var q := _rays[i]
		q.from = base + Vector3.UP * RAY_UP
		q.to = base + Vector3.DOWN * RAY_DOWN
		var r := space.intersect_ray(q)
		if r.is_empty():
			_hit_ok[i] = false
			_hits[i] = base + Vector3.DOWN * RAY_DOWN
		else:
			_hit_ok[i] = true
			_hits[i] = r["position"] as Vector3
			sum += _hits[i].y
			n_ok += 1
	_ground_valid = n_ok >= 3
	if n_ok == 0:
		return Vector3.UP
	_ground_t = sum / float(n_ok)
	if n_ok == 4:
		var f := (_hits[0] + _hits[2]) * 0.5 - (_hits[1] + _hits[3]) * 0.5
		var s := (_hits[2] + _hits[3]) * 0.5 - (_hits[0] + _hits[1]) * 0.5
		var n := s.cross(f)
		if n.length_squared() > 0.000001:
			n = n.normalized()
			if n.y < 0.0:
				n = -n
			return n
	return Vector3.UP


## Glue to the ground (or fly / land) after the horizontal move.
func _follow_ground(prev: Vector3, dt: float) -> void:
	var n := _probe()
	_fit_n = n
	var y0 := prev.y
	var y := global_position.y
	if _grounded:
		if _ground_valid and y0 - _ground_t <= SNAP and _ground_t - y0 <= MAX_STEP_UP:
			y = _ground_t
			_gvy = lerpf(_gvy, (y - y0) / maxf(dt, 0.0001), 0.35)
			_gvy_pk = maxf(_gvy, _gvy_pk - 15.0 * dt)
			_ground_n = _blend_n(_ground_n, n, 1.0 - exp(-14.0 * dt))
		elif _ground_valid and _ground_t - y0 > MAX_STEP_UP:
			# Wall-like step: undo the move.
			global_position = prev
			speed *= 0.3
			y = y0
		else:
			# Ground fell away: launch along the slope we were driving up (momentum is kept because the
			# horizontal velocity comes from `speed`), plain roll-off when the slope was gentle.
			_grounded = false
			air_time = 0.0
			if _gvy_pk > LAUNCH_MIN_VY:
				_vy = minf(_gvy_pk * LAUNCH_GAIN, LAUNCH_MAX_VY)
			else:
				_vy = clampf(_gvy, -4.0, LAUNCH_MIN_VY)
	else:
		air_time += dt
		if _ground_valid and y <= _ground_t + 0.02 and _vy <= 1.0:
			var impact := -_vy
			y = _ground_t
			_grounded = true
			_gvy = 0.0
			_gvy_pk = 0.0
			last_impact = impact
			if impact > 2.0 and air_time > 0.25:
				Sfx.play("car_land", global_position, clampf((impact - 6.0) * 0.8, -8.0, 4.0), 0.05)
			_sus_v -= clampf(impact * LAND_SQUASH, 0.0, SQUASH_MAX_V)
			_ground_n = _air_n
			if impact > 3.0 and driving:
				_puff.restart()
				_puff.emitting = true
			_vy = 0.0
		elif _ground_valid and y < _ground_t - 0.3:
			y = _ground_t
			_grounded = true
	if absf(y - global_position.y) > 0.00001:
		global_position.y = y
	var dy := y - y0
	if _grounded:
		# Absorb sudden (high-frequency) height changes in the sprung body instead of popping.
		_ema_dy = lerpf(_ema_dy, dy, 0.25)
		_sus_y = clampf(_sus_y - (dy - _ema_dy), -0.16, 0.12)
	else:
		_ema_dy = 0.0


func _update_visual(dt: float, top: float) -> void:
	# sprung body
	_sus_v += (-SUS_K * _sus_y - SUS_C * _sus_v) * dt
	_sus_y = clampf(_sus_y + _sus_v * dt, -0.3, 0.14)
	var target_n := _ground_n
	if not _grounded:
		# Nose follows the flight path (up while rising, down while falling), then levels out
		# to the ground plane just before touching down.
		var dirn := 1.0 if speed >= 0.0 else -1.0
		var arc := clampf(atan2(_vy, maxf(absf(speed), 3.0)) * 0.7, -0.5, 0.5) * dirn
		_air_pitch = lerpf(_air_pitch, arc, 1.0 - exp(-5.0 * dt))
		target_n = Vector3(0.0, cos(_air_pitch), sin(_air_pitch)).rotated(Vector3.UP, rotation.y)
		if _vy < 0.0 and _ground_valid:
			var h := global_position.y - _ground_t
			target_n = _blend_n(target_n, _fit_n, clampf(1.0 - h / 1.4, 0.0, 1.0))
		_air_n = target_n
	else:
		_air_pitch = lerpf(_air_pitch, 0.0, 1.0 - exp(-10.0 * dt))
	var ln := global_transform.basis.inverse() * target_n
	var k := 1.0 - exp(-8.0 * dt)
	_lean = lerpf(_lean, steer * clampf(speed / top, -1.0, 1.0) * 0.1, k)
	var accel := (speed - _prev_speed) / maxf(dt, 0.0001)
	_prev_speed = speed
	_pitch = lerpf(_pitch, clampf(accel * 0.004, -0.06, 0.06), k)
	_hull.rotation.x = clampf(model.rotation.x * 0.9, -0.7, 0.7)
	model.position.y = _sus_y
	model.rotation = Vector3(atan2(ln.z, ln.y) + _pitch, 0.0, -atan2(ln.x, ln.y) + _lean)
	model.fit_wheels(_hits, _hit_ok, _fit_n, dt)
	model.animate(dt, speed, steer)
	model.set_flames(boosting)
	var dusty := driving and _grounded and absf(speed) > 3.0
	if _dust.emitting != dusty:
		_dust.emitting = dusty


## Safe replacement for Vector3.slerp (its internal axis check errors on near-parallel vectors).
static func _blend_n(a: Vector3, b: Vector3, w: float) -> Vector3:
	var v := a.lerp(b, clampf(w, 0.0, 1.0))
	if v.length_squared() < 0.000001:
		return b
	return v.normalized()


func _make_puff() -> CPUParticles3D:
	var p := _make_dust()
	p.position = Vector3(0, 0.2, 0)
	p.one_shot = true
	p.amount = 16
	p.lifetime = 0.8
	p.explosiveness = 1.0
	p.direction = Vector3(0, 0.4, 0)
	p.spread = 90.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.0
	return p


func _make_dust() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = Vector3(0, 0.15, 1.5)
	p.emitting = false
	p.amount = 20
	p.lifetime = 0.7
	p.local_coords = false
	p.direction = Vector3(0, 1, 0.5)
	p.spread = 35.0
	p.gravity = Vector3(0, 0.5, 0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.5
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.8
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	sm.radial_segments = 6
	sm.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = m
	p.mesh = sm
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.85, 0.78, 0.62, 0.6), Color(0.85, 0.78, 0.62, 0.0)])
	p.color_ramp = g
	return p


static func _get_horn() -> AudioStreamWAV:
	if _horn_stream != null:
		return _horn_stream
	var rate := 22050
	var notes := [[523.0, 0.12], [0.0, 0.05], [659.0, 0.2]]
	var data := PackedByteArray()
	for n in notes:
		var freq: float = n[0]
		var count := int(rate * (n[1] as float))
		for i in count:
			var t := float(i) / rate
			var env := minf(1.0, minf(float(i) / 200.0, float(count - i) / 400.0))
			var v := 0.0
			if freq > 0.0:
				v = (sin(TAU * freq * t) + 0.35 * sin(TAU * freq * 2.0 * t)) * 0.45 * env
			var s := int(clampf(v, -1.0, 1.0) * 32000.0)
			data.append(s & 0xFF)
			data.append((s >> 8) & 0xFF)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	_horn_stream = w
	return w
