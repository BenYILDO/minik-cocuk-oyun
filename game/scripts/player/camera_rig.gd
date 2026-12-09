extends Node3D
## Third-person camera: right-mouse / touch orbit, wheel zoom, FOV kick, smooth auto-follow
## behind the target's heading, sphere-cast collision (never inside walls/hills) and an
## indoor mode. Public: target, distance, yaw, get_yaw_basis(), set_indoor(), is_user_rotating().

@export var target: Node3D
@export var follow_speed: float = 12.0
@export var target_offset: Vector3 = Vector3(0, 1.2, 0)
@export var mouse_sensitivity: float = 0.005
@export var touch_sensitivity: float = 0.006
@export var min_distance: float = 3.0
@export var max_distance: float = 10.0

const MIN_PITCH := deg_to_rad(-60.0)
const MAX_PITCH := deg_to_rad(-5.0)
const DEFAULT_PITCH := deg_to_rad(-22.0)
const INDOOR_PITCH := deg_to_rad(-16.0)

const FOV_WALK := 65.0
const FOV_RUN := 72.0
const FOV_INDOOR := 78.0

const ARM_RADIUS := 0.3
const MARGIN_OUT := 0.2
const MARGIN_IN := 0.5
const INDOOR_DIST := 3.0
const TERRAIN_CLEARANCE := 0.4

const MANUAL_PAUSE := 1.5        # seconds auto-follow waits after a manual rotation
const FOLLOW_RATE := 2.6         # yaw exponential rate (~1 s settle)
const FOLLOW_RATE_VEHICLE := 4.0
const FOLLOW_MAX_SPEED := 2.4    # rad/s cap, so it never whips around
const FOLLOW_MIN_SPEED := 0.8    # m/s needed to follow
const DEAD_ZONE := deg_to_rad(4.0)
const BACKPEDAL_START := deg_to_rad(110.0)   # beyond this the pull fades out ...
const BACKPEDAL_END := deg_to_rad(150.0)     # ... and is zero (walking toward the camera)
const PITCH_RETURN_RATE := 1.2

@onready var yaw_pivot: Node3D = $YawPivot
@onready var pitch_pivot: Node3D = $YawPivot/PitchPivot
@onready var spring_arm: SpringArm3D = $YawPivot/PitchPivot/SpringArm3D
@onready var camera: Camera3D = $YawPivot/PitchPivot/SpringArm3D/Camera3D

var yaw: float = 0.0
var pitch: float = DEFAULT_PITCH
var distance: float = 6.0

var _cam_len: float = 6.0
var _rmb_down: bool = false
var _cam_touch: int = -1
var _manual_t: float = 0.0
var _pitch_extra: float = 0.0     # extra downward tilt (<= 0) used when the arm is blocked
var _indoor: bool = false
var _indoor_blend: float = 0.0
var _visual: Node3D = null
var _visual_owner: Node3D = null


func _ready() -> void:
	add_to_group("camera_rig")
	var sph := SphereShape3D.new()
	sph.radius = ARM_RADIUS
	spring_arm.shape = sph
	spring_arm.collision_mask = 1      # world only: terrain, buildings, trunks
	spring_arm.margin = MARGIN_OUT
	spring_arm.spring_length = distance
	camera.near = 0.05
	_cam_len = distance
	_apply_rotation()
	if target != null:
		global_position = target.global_position + target_offset


func get_yaw_basis() -> Basis:
	return Basis(Vector3.UP, yaw)


## True while the user drags the camera and for MANUAL_PAUSE seconds afterwards.
func is_user_rotating() -> bool:
	return _rmb_down or _cam_touch != -1 or _manual_t > 0.0


## Closer, lower, wider camera for inside the player's house.
func set_indoor(on: bool) -> void:
	if on == _indoor:
		return
	_indoor = on
	if on:
		pitch = clampf(INDOOR_PITCH, MIN_PITCH, MAX_PITCH)
		_apply_rotation()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_rmb_down = mb.pressed
			if mb.pressed:
				_manual_t = MANUAL_PAUSE
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = clampf(distance - 0.5, min_distance, max_distance)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = clampf(distance + 0.5, min_distance, max_distance)
	elif event is InputEventMouseMotion:
		if _rmb_down:
			var mm := event as InputEventMouseMotion
			_rotate_by(mm.relative, mouse_sensitivity)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			var half_w: float = get_viewport().get_visible_rect().size.x * 0.5
			if _cam_touch == -1 and st.position.x > half_w:
				_cam_touch = st.index
		elif st.index == _cam_touch:
			_cam_touch = -1
			_manual_t = MANUAL_PAUSE
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _cam_touch:
			_rotate_by(sd.relative, touch_sensitivity)


func _rotate_by(rel: Vector2, sens: float) -> void:
	yaw = wrapf(yaw - rel.x * sens, -PI, PI)
	pitch = clampf(pitch - rel.y * sens, MIN_PITCH, MAX_PITCH)
	_manual_t = MANUAL_PAUSE
	_apply_rotation()


func _apply_rotation() -> void:
	yaw_pivot.rotation.y = yaw
	pitch_pivot.rotation.x = pitch


## Heading of the target as a ground direction plus whether it is travelling "forward".
## Returns Vector3.ZERO when there is nothing to follow.
func _target_heading() -> Vector4:
	# x,z = heading dir, y = speed (m/s), w = 1 for vehicles
	if not (target is CharacterBody3D):
		return Vector4(0, 0, 0, 0)
	var body := target as CharacterBody3D
	var v := Vector3(body.velocity.x, 0.0, body.velocity.z)
	var spd := v.length()
	if spd < FOLLOW_MIN_SPEED:
		return Vector4(0, 0, 0, 0)
	if _visual_owner != body:
		_visual_owner = body
		_visual = body.get_node_or_null("Visual") as Node3D
	if _visual != null and is_instance_valid(_visual):
		# Player: model faces +Z at rotation.y == 0 (smoothed, so the camera stays calm).
		var vy := _visual.rotation.y
		return Vector4(sin(vy), spd, cos(vy), 0)
	# Vehicle: forward is -Z of its basis; only follow while driving forward.
	var fwd := -body.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		return Vector4(0, 0, 0, 0)
	fwd = fwd.normalized()
	if v.dot(fwd) < FOLLOW_MIN_SPEED:
		return Vector4(0, 0, 0, 0)
	return Vector4(fwd.x, spd, fwd.z, 1)


func _auto_follow(delta: float) -> void:
	if _manual_t > 0.0:
		_manual_t = maxf(0.0, _manual_t - delta)
	if is_user_rotating() or target == null or not is_instance_valid(target):
		return
	var h := _target_heading()
	if h.y <= 0.0:
		return
	var vehicle := h.w > 0.5
	var want := atan2(-h.x, -h.z)          # camera yaw that looks along the heading
	var diff := angle_difference(yaw, want)
	var ad := absf(diff)
	if ad < DEAD_ZONE:
		return
	# Fade the pull out as the target walks toward the camera (backpedal): no spinning.
	var gain := 1.0
	if not vehicle:
		gain = 1.0 - smoothstep(BACKPEDAL_START, BACKPEDAL_END, ad)
	if gain <= 0.0:
		return
	var rate := FOLLOW_RATE_VEHICLE if vehicle else FOLLOW_RATE
	var step := diff * (1.0 - exp(-rate * gain * delta))
	var cap := FOLLOW_MAX_SPEED * delta * (1.6 if vehicle else 1.0)
	yaw = wrapf(yaw + clampf(step, -cap, cap), -PI, PI)
	# Pitch drifts back to the default view while moving.
	var dp := INDOOR_PITCH if _indoor else DEFAULT_PITCH
	pitch = lerpf(pitch, dp, 1.0 - exp(-PITCH_RETURN_RATE * delta))
	_apply_rotation()


## Free arm length from the pivot along the camera's back direction (sphere cast on layer 1).
func _cast_arm(length: float, margin: float, extra: float = 0.0) -> float:
	var space := get_world_3d().direct_space_state
	var origin := pitch_pivot.global_position
	var p := clampf(pitch + extra, -deg_to_rad(80.0), MAX_PITCH)
	var back := Basis(Vector3.UP, yaw) * Vector3(0.0, -sin(p), cos(p))
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = spring_arm.shape
	q.transform = Transform3D(Basis.IDENTITY, origin)
	q.motion = back * length
	q.collision_mask = 1
	q.margin = 0.0
	var r := space.cast_motion(q)
	if r.size() < 2:
		return length
	return maxf(0.0, length * float(r[0]) - margin)


func _process(delta: float) -> void:
	_auto_follow(delta)
	_indoor_blend = move_toward(_indoor_blend, 1.0 if _indoor else 0.0, delta * 2.5)
	var ib := smoothstep(0.0, 1.0, _indoor_blend)

	if target != null and is_instance_valid(target):
		var goal := target.global_position + target_offset
		global_position = global_position.lerp(goal, 1.0 - exp(-follow_speed * delta))

	var want_dist := lerpf(distance, minf(distance, INDOOR_DIST), ib)
	spring_arm.spring_length = lerpf(spring_arm.spring_length, want_dist, 1.0 - exp(-8.0 * delta))
	spring_arm.margin = lerpf(MARGIN_OUT, MARGIN_IN, ib)

	# Pull in instantly when blocked, ease back out slowly. The sphere cast is done here (not read
	# from the SpringArm's last physics tick) so a fast drag can't put the camera in a wall.
	# When something is right behind the target, tilt the camera up (more top-down) so it keeps
	# some distance instead of sitting inside the character's head.
	var alen := spring_arm.spring_length
	var amar := spring_arm.margin
	var tgt_extra := 0.0
	var hit := _cast_arm(alen, amar)
	var need := minf(alen, 2.6) * 0.8
	if hit < need:
		var best := hit
		for e in [-0.2, -0.4, -0.6, -0.8, -1.0]:
			var h2 := _cast_arm(alen, amar, e as float)
			if h2 > best:
				best = h2
				tgt_extra = e as float
			if h2 >= need:
				break
	_pitch_extra = minf(tgt_extra, lerpf(_pitch_extra, tgt_extra, 1.0 - exp(-2.0 * delta)))
	pitch_pivot.rotation.x = clampf(pitch + _pitch_extra, -deg_to_rad(80.0), MAX_PITCH)
	hit = _cast_arm(alen, amar, _pitch_extra)
	if hit < _cam_len:
		_cam_len = hit
	else:
		_cam_len = lerpf(_cam_len, hit, 1.0 - exp(-2.5 * delta))
	camera.position = Vector3(0.0, 0.0, _cam_len)

	# Terrain safety: never below the ground (hill slopes between arm samples).
	var cp := camera.global_position
	var floor_y := GameState.ground_y(cp.x, cp.z) + TERRAIN_CLEARANCE
	if cp.y < floor_y:
		camera.global_position = Vector3(cp.x, floor_y, cp.z)

	# FOV kick while running, wider indoors.
	var running := false
	if target != null and is_instance_valid(target) and target.has_method("is_running"):
		running = bool(target.call("is_running"))
	var base_fov := lerpf(FOV_WALK, FOV_INDOOR, ib)
	camera.fov = lerpf(camera.fov, (FOV_RUN if running else base_fov), 1.0 - exp(-5.0 * delta))
