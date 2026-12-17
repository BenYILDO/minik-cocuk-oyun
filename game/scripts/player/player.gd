extends CharacterBody3D
## Kid player: tuned movement feel, swimming, prop pushing, interaction picking and
## a procedural animation system. Public API: set_controls_enabled, set_body_visible,
## teleport, is_swimming, is_running, bounce, is_carrying, get_carried,
## lock(owner_key) / unlock(owner_key) / is_locked() / get_locks().
## Control lock: a SET of owner keys ("car", "fishing", "house_activity", "travel", "loading" ...): the
## player moves only when the set is empty AND UI.is_blocking() is false, so one system finishing can
## never release another system's lock. set_controls_enabled(on, key="legacy") is the old API.
## Carry mechanic: E picks up a light RigidBody3D prop (layer 3), E again places it, jump throws it.

const WALK_SPEED := 3.5
const RUN_SPEED := 6.5
const SWIM_SPEED := 2.5
const ACCELERATION := 22.0
const DECELERATION := 28.0
const AIR_ACCEL := 0.85
const AIR_DRAG := 0.25
const JUMP_VELOCITY := 6.2
const JUMP_CUT := 0.5
const FALL_MULT := 1.6
const MAX_FALL_SPEED := 26.0
const COYOTE_TIME := 0.12
const JUMP_BUFFER_TIME := 0.12
const TURN_SPEED := 12.0
const LAND_TIME := 0.2
const HIP_Y := 0.38
const STEP_HEIGHT := 0.35

const SEA_Y := -0.4
const RIVER_Y := -0.25
const POND_C := Vector2(20.0, 40.0)
const POND_R := 11.5
const SWIM_DEPTH := 0.45       # feet this far below the surface while swimming
const SWIM_ENTER := 0.55       # terrain must be this far under the surface to start
const SWIM_EXIT := 0.4

const INTERACT_RADIUS := 2.2
const CARRY_REACH := 1.7           # horizontal reach to pick a prop
const CARRY_MAX_MASS := 29.0       # heavier props can only be pushed ("Çok ağır!")
const CARRY_NO_RUN_MASS := 12.0
const THROW_IMPULSE := 70.0        # velocity = impulse / mass, clamped
const THROW_MIN_V := 2.5
const THROW_MAX_V := 12.0
const PROMPT_PICK := "Kaldır"
const PROMPT_CARRY := "Bırak (E) • Fırlat (Space)"
const PUSH_EVENT_GAP_MS := 1000
## Walking villagers yield to fixed spots (shops, stalls) this many metres when picking the target, so a
## customer standing at the counter never steals the shop's prompt.
const VILLAGER_YIELD := 1.0
const LEGACY_LOCK := "legacy"

const COL_SHIRT := Color(1.0, 0.55, 0.15)
const COL_SKIN := Color(1.0, 0.8, 0.62)
const COL_HAIR := Color(0.45, 0.27, 0.12)
const COL_PANTS := Color(0.25, 0.5, 0.8)
const COL_SHOE := Color(0.95, 0.95, 0.95)
const COL_PACK := Color(0.35, 0.68, 0.3)
const COL_EYE := Color(0.1, 0.1, 0.15)
const COL_MOUTH := Color(0.8, 0.2, 0.25)

## Set by main.gd
var camera_rig: Node3D
var joystick: KidJoystick
var spawn_position: Vector3 = Vector3(0, 2, 0)

## Debug: idle, walk, run, jump, fall, land, swim, push
var anim_state: String = "idle"

@onready var visual: Node3D = $Visual

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity") as float
var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _was_on_floor: bool = true
var _prev_vy: float = 0.0
var _land_timer: float = 0.0
var _jumping: bool = false
var _controls_enabled: bool = true   # mirror of _locks.is_empty() (read-only, kept for old callers)
var _locks: Dictionary = {}          # owner_key -> true
var _body_active: bool = true
var _swimming: bool = false
var _swim_cd: float = 0.0
var _surface_y: float = SEA_Y
var _push_timer: float = 0.0
var _last_push_ms: int = -100000
var _on_slide: bool = false
var _slide_cd: float = 0.0
var _running: bool = false
var _walk_acc: float = 0.0
var _visual_off: float = 0.0
var _world: Node = null

# Interaction
var _detector: Area3D
var _marker: MeshInstance3D
var _target: Area3D = null
var _prompt: String = ""
var _scan_t: float = 0.0
var _prop_detector: Area3D
var _carry_target: RigidBody3D = null

# Carrying
var _held: RigidBody3D = null
var _held_layer: int = 0
var _held_mask: int = 0
var _held_freeze: bool = false
var _held_freeze_mode: int = 0
var _held_half: Vector3 = Vector3(0.4, 0.4, 0.4)
var _held_mass: float = 1.0
var pushing_mower := false
var _carry_blend: float = 0.0
var _carry_sway: float = 0.0

# Particles
var _dust_land: CPUParticles3D
var _dust_run: CPUParticles3D
var _splash: CPUParticles3D

# Model parts
var _torso: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _eye_l: MeshInstance3D
var _eye_r: MeshInstance3D

# Animation state
var _time: float = 0.0
var _phase: float = 0.0
var _a_l: float = 0.0
var _a_r: float = 0.0
var _a_z: float = 0.08
var _l_l: float = 0.0
var _l_r: float = 0.0
var _lean: float = 0.0
var _bob: float = 0.0
var _blink_timer: float = 3.0
var _blink_t: float = 0.0
var _tilt_x: float = 0.0
var _tilt_z: float = 0.0


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4 | 16
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	floor_stop_on_slope = true
	floor_constant_speed = true
	_build_model()
	_build_detector()
	_build_marker()
	_build_particles()
	# Others (the car) may write the shared prompt directly: keep our cache equal to what is on screen,
	# otherwise _set_prompt() skips a needed update and a stale "Arabadan in" / empty prompt sticks.
	GameState.interaction_prompt_changed.connect(_on_global_prompt)


# ================================================================= public API
## Old API: false = lock with `owner_key`, true = release that key (default key "legacy").
func set_controls_enabled(on: bool, owner_key: String = LEGACY_LOCK) -> void:
	if on:
		unlock(owner_key)
	else:
		lock(owner_key)


## Freezes movement + interaction until every owner has called unlock(owner_key).
func lock(owner_key: String) -> void:
	_locks[owner_key] = true
	_controls_enabled = false
	_drop_held()
	_set_prompt("")
	_target = null
	_carry_target = null


func unlock(owner_key: String) -> void:
	_locks.erase(owner_key)
	_controls_enabled = _locks.is_empty()


func is_locked() -> bool:
	return not _locks.is_empty()


func get_locks() -> Array:
	return _locks.keys()


## Emergency reset (e.g. after a map reload): drops every lock.
func clear_locks() -> void:
	_locks.clear()
	_controls_enabled = true


func set_body_visible(on: bool) -> void:
	_body_active = on
	if not on:
		_drop_held()
	visual.visible = on
	var cs := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if cs != null:
		cs.set_deferred("disabled", not on)
	if _detector != null:
		_detector.set_deferred("monitoring", on)
	if _prop_detector != null:
		_prop_detector.set_deferred("monitoring", on)
	if not on:
		velocity = Vector3.ZERO
		_swimming = false
		_target = null
		_set_prompt("")
		_marker.visible = false
		_dust_run.emitting = false


func teleport(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	_swimming = false
	_swim_cd = 0.0
	_visual_off = 0.0
	_was_on_floor = false
	_prev_vy = 0.0
	if camera_rig != null and is_instance_valid(camera_rig):
		var off := Vector3(0, 1.2, 0)
		if "target_offset" in camera_rig:
			off = camera_rig.get("target_offset") as Vector3
		camera_rig.global_position = pos + off


func is_swimming() -> bool:
	return _swimming


func is_carrying() -> bool:
	return _held != null and is_instance_valid(_held)


func get_carried() -> RigidBody3D:
	return _held if is_carrying() else null


## True while sprinting on the ground (camera uses it for the FOV kick).
func is_running() -> bool:
	return _running


## Launch the player upward (trampoline etc).
func bounce(v: float) -> void:
	velocity.y = v
	_jumping = false
	_coyote = 0.0
	_jump_buffer = 0.0
	_swimming = false
	_swim_cd = 0.4
	_burst(_dust_land)


# ================================================================= setup
func _build_detector() -> void:
	_detector = Area3D.new()
	_detector.name = "InteractDetector"
	_detector.collision_layer = 0
	_detector.collision_mask = 8
	_detector.monitorable = false
	_detector.monitoring = true
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = INTERACT_RADIUS
	cs.shape = sh
	cs.position = Vector3(0, 0.8, 0)
	_detector.add_child(cs)
	add_child(_detector)
	# Props (layer 3) in reach, for the carry mechanic
	_prop_detector = Area3D.new()
	_prop_detector.name = "PropDetector"
	_prop_detector.collision_layer = 0
	_prop_detector.collision_mask = 4
	_prop_detector.monitorable = false
	_prop_detector.monitoring = true
	var pcs := CollisionShape3D.new()
	var psh := SphereShape3D.new()
	psh.radius = CARRY_REACH + 0.6
	pcs.shape = psh
	pcs.position = Vector3(0, 0.7, 0)
	_prop_detector.add_child(pcs)
	add_child(_prop_detector)


func _build_marker() -> void:
	_marker = MeshInstance3D.new()
	_marker.name = "InteractMarker"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.2
	cone.bottom_radius = 0.0
	cone.height = 0.35
	cone.radial_segments = 4
	cone.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.85, 0.2)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cone.material = m
	_marker.mesh = cone
	_marker.top_level = true
	_marker.visible = false
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_marker)


func _make_particles(amount: int, life: float, one_shot: bool, col: Color, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = one_shot
	p.explosiveness = 0.9 if one_shot else 0.0
	p.emitting = false
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 60.0
	p.gravity = Vector3(0, -3.0, 0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = mat
	p.mesh = sm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func _build_particles() -> void:
	var dust := Color(0.93, 0.88, 0.75, 0.7)
	_dust_land = _make_particles(10, 0.45, true, dust, 0.09)
	_dust_land.position = Vector3(0, 0.08, 0)
	_dust_land.spread = 90.0
	_dust_land.initial_velocity_min = 1.0
	_dust_land.initial_velocity_max = 2.4
	_dust_land.gravity = Vector3(0, -1.0, 0)
	_dust_run = _make_particles(8, 0.5, false, dust, 0.07)
	_dust_run.position = Vector3(0, 0.08, 0)
	_dust_run.initial_velocity_min = 0.3
	_dust_run.initial_velocity_max = 0.9
	_dust_run.gravity = Vector3(0, -0.5, 0)
	_splash = _make_particles(24, 0.7, true, Color(0.75, 0.92, 1.0, 0.85), 0.07)
	_splash.initial_velocity_min = 2.0
	_splash.initial_velocity_max = 4.0
	_splash.spread = 50.0
	_splash.gravity = Vector3(0, -9.0, 0)


func _burst(p: CPUParticles3D) -> void:
	p.restart()
	p.emitting = true


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


func _add_mesh(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(c)
	mi.position = pos
	parent.add_child(mi)
	return mi


func _capsule(radius: float, height: float) -> CapsuleMesh:
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = height
	cm.radial_segments = 12
	cm.rings = 4
	return cm


func _sphere(radius: float) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 14
	sm.rings = 8
	return sm


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _build_model() -> void:
	var off := Vector3(0, -HIP_Y, 0)
	# Torso pivot sits at hip height so leaning rotates around the hips.
	_torso = _pivot(visual, Vector3(0, HIP_Y, 0))
	_add_mesh(_torso, _capsule(0.17, 0.44), COL_SHIRT, Vector3(0, 0.58, 0) + off)
	# Head (big, chibi)
	_add_mesh(_torso, _sphere(0.24), COL_SKIN, Vector3(0, 0.96, 0) + off)
	# Hair cap, fringe and spikes
	var hair := _add_mesh(_torso, _sphere(0.25), COL_HAIR, Vector3(0, 1.04, -0.03) + off)
	hair.scale = Vector3(1.0, 0.75, 1.0)
	var fringe := BoxMesh.new()
	fringe.size = Vector3(0.34, 0.06, 0.1)
	var fr := _add_mesh(_torso, fringe, COL_HAIR, Vector3(0, 1.1, 0.17) + off)
	fr.rotation.x = 0.3
	for sp in [Vector3(0.0, 1.27, 0.02), Vector3(0.08, 1.25, 0.06), Vector3(-0.09, 1.24, 0.0)]:
		var spike := _add_mesh(_torso, _capsule(0.03, 0.12), COL_HAIR, (sp as Vector3) + off)
		spike.rotation = Vector3(0.4, 0.0, (sp as Vector3).x * 4.0)
	# Eyes (face is +Z)
	_eye_l = _add_mesh(_torso, _sphere(0.045), COL_EYE, Vector3(-0.09, 0.95, 0.2) + off)
	_eye_r = _add_mesh(_torso, _sphere(0.045), COL_EYE, Vector3(0.09, 0.95, 0.2) + off)
	# Smile
	var smile := BoxMesh.new()
	smile.size = Vector3(0.08, 0.016, 0.02)
	_add_mesh(_torso, smile, COL_MOUTH, Vector3(0, 0.875, 0.225) + off)
	# Backpack (+ pocket)
	var pack := BoxMesh.new()
	pack.size = Vector3(0.28, 0.32, 0.14)
	_add_mesh(_torso, pack, COL_PACK, Vector3(0, 0.6, -0.24) + off)
	var pocket := BoxMesh.new()
	pocket.size = Vector3(0.2, 0.12, 0.05)
	_add_mesh(_torso, pocket, COL_PACK.darkened(0.15), Vector3(0, 0.54, -0.33) + off)
	# Arms: pivot at shoulder, capsule hangs below
	_arm_l = _pivot(_torso, Vector3(-0.23, 0.74, 0) + off)
	_arm_r = _pivot(_torso, Vector3(0.23, 0.74, 0) + off)
	for arm in [_arm_l, _arm_r]:
		_add_mesh(arm as Node3D, _capsule(0.06, 0.34), COL_SHIRT.lightened(0.15), Vector3(0, -0.14, 0))
		_add_mesh(arm as Node3D, _sphere(0.055), COL_SKIN, Vector3(0, -0.3, 0))
	# Legs: pivot at hip
	_leg_l = _pivot(visual, Vector3(-0.09, HIP_Y, 0))
	_leg_r = _pivot(visual, Vector3(0.09, HIP_Y, 0))
	for leg in [_leg_l, _leg_r]:
		var lg := leg as Node3D
		_add_mesh(lg, _capsule(0.07, 0.38), COL_SKIN, Vector3(0, -0.19, 0))
		var shorts := BoxMesh.new()
		shorts.size = Vector3(0.17, 0.17, 0.18)
		_add_mesh(lg, shorts, COL_PANTS, Vector3(0, -0.07, 0))
		var shoe := BoxMesh.new()
		shoe.size = Vector3(0.13, 0.08, 0.22)
		_add_mesh(lg, shoe, COL_SHOE, Vector3(0, -0.34, 0.04))



# ================================================================= input / helpers
func _get_input_vector() -> Vector2:
	var kb := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var js := Vector2.ZERO
	if joystick != null and is_instance_valid(joystick):
		js = joystick.output
	return js if js.length() > kb.length() else kb


func _is_frozen() -> bool:
	return not _locks.is_empty() or UI.is_blocking()


## True when gameplay input reaches the player (no lock owner, no panel / overlay).
func can_act() -> bool:
	return not _is_frozen() and _body_active


func _water_level(x: float, z: float) -> float:
	# The world owns its water layout (sea, river, pond); ask it first.
	if _world == null or not is_instance_valid(_world):
		_world = GameState.get_world()
	if _world != null:
		if _world.has_method("get_water_level_at"):
			return float(_world.call("get_water_level_at", x, z))
	if Vector2(x - POND_C.x, z - POND_C.y).length() < POND_R:
		return RIVER_Y
	if _world != null:
		var pts: Variant = _world.get("river_pts")
		if pts is PackedVector2Array:
			var p := Vector2(x, z)
			for q in (pts as PackedVector2Array):
				if q.distance_squared_to(p) < 81.0:
					return RIVER_Y
	return SEA_Y


func _update_swim(delta: float) -> void:
	_swim_cd = maxf(0.0, _swim_cd - delta)
	var p := global_position
	var gy := GameState.ground_y(p.x, p.z)
	var should := false
	if gy < -0.45 and _swim_cd <= 0.0:
		var surf := _water_level(p.x, p.z)
		var need := SWIM_EXIT if _swimming else SWIM_ENTER
		if gy < surf - need and p.y < surf + 0.15:
			should = true
			_surface_y = surf
	if should and not _swimming:
		_swimming = true
		_drop_held()
		_splash.global_position = Vector3(p.x, _surface_y, p.z)
		_burst(_splash)
		velocity.y = minf(velocity.y, 0.0) * 0.3
	elif not should and _swimming:
		_swimming = false


func _try_step_up(delta: float) -> bool:
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	if hv.length() < 0.5:
		return false
	var look := hv.normalized() * maxf(hv.length() * delta, 0.16)
	var xf := global_transform
	var col := KinematicCollision3D.new()
	if not test_move(xf, look, col):
		return false
	if col.get_normal().y > 0.6 or col.get_collider() is RigidBody3D:
		return false
	if test_move(xf, Vector3.UP * STEP_HEIGHT):
		return false
	var raised := xf.translated(Vector3.UP * STEP_HEIGHT)
	if test_move(raised, look):
		return false
	var col2 := KinematicCollision3D.new()
	if not test_move(raised.translated(look), Vector3.DOWN * (STEP_HEIGHT + 0.1), col2):
		return false
	if col2.get_normal().y < 0.7:
		return false
	global_position.y += STEP_HEIGHT
	return true


# ================================================================= physics
func _physics_process(delta: float) -> void:
	if not _body_active:
		return
	var frozen := _is_frozen()
	var input_vec := Vector2.ZERO if frozen else _get_input_vector()
	var cam_basis := Basis.IDENTITY
	if camera_rig != null and is_instance_valid(camera_rig) and camera_rig.has_method("get_yaw_basis"):
		cam_basis = camera_rig.call("get_yaw_basis") as Basis
	var dir := cam_basis * Vector3(input_vec.x, 0.0, input_vec.y)
	dir.y = 0.0
	if dir.length() > 1.0:
		dir = dir.normalized()

	_update_swim(delta)
	var on_floor := is_on_floor()
	var carrying := is_carrying()
	var wants_run := not frozen and Input.is_action_pressed("run")
	var weight_mult := 1.0
	if carrying:
		weight_mult = clampf(1.0 - _held_mass / 40.0, 0.45, 1.0)
		if _held_mass > CARRY_NO_RUN_MASS:
			wants_run = false
	var speed := (RUN_SPEED if wants_run else WALK_SPEED) * weight_mult * float(Engine.get_meta("store_walk_mult", 1.0))   # pony: +15 % (set by companions.gd)
	if _swimming:
		speed = SWIM_SPEED
	var target_h := Vector2(dir.x, dir.z) * speed
	if _on_slide and on_floor:
		var n := get_floor_normal()
		var down := Vector3.DOWN - n * Vector3.DOWN.dot(n)
		if down.length() > 0.01:
			down = down.normalized()
			target_h += Vector2(down.x, down.z) * 7.0
	var cur_h := Vector2(velocity.x, velocity.z)
	var has_input := dir.length() > 0.01
	var rate := ACCELERATION if has_input else DECELERATION
	if not on_floor and not _swimming:
		rate = ACCELERATION * AIR_ACCEL if has_input else DECELERATION * AIR_DRAG
	elif _swimming:
		rate = 9.0 if has_input else 6.0
	cur_h = cur_h.move_toward(target_h, rate * delta)
	velocity.x = cur_h.x
	velocity.z = cur_h.y

	var jump_pressed := not frozen and Input.is_action_just_pressed("jump")
	if carrying and jump_pressed:
		_throw_held()
		jump_pressed = false
		carrying = false
	if carrying:
		_jump_buffer = 0.0
	if _swimming:
		# Buoyancy: head stays above water, gentle bobbing, no gravity build-up.
		floor_snap_length = 0.0
		var moving := cur_h.length() > 0.3
		var bob := sin(_time * 2.2) * (0.05 if moving else 0.035)
		var target_y := _surface_y - SWIM_DEPTH + bob
		velocity.y = clampf((target_y - global_position.y) * 8.0, -4.0, 4.0)
		_jumping = false
		_coyote = 0.0
		if jump_pressed:
			velocity.y = 5.5
			_swim_cd = 0.5
			_swimming = false
			GameState.emit_event("jump", {})
	else:
		floor_snap_length = 0.35
		if not on_floor:
			var g := _gravity * (FALL_MULT if velocity.y < 0.0 else 1.0)
			velocity.y = maxf(velocity.y - g * delta, -MAX_FALL_SPEED)
		# Coyote time + jump buffer
		if on_floor:
			_coyote = COYOTE_TIME
		else:
			_coyote -= delta
		if jump_pressed:
			_jump_buffer = JUMP_BUFFER_TIME
		else:
			_jump_buffer -= delta
		if _jump_buffer > 0.0 and _coyote > 0.0 and not frozen:
			velocity.y = JUMP_VELOCITY
			_jump_buffer = 0.0
			_coyote = 0.0
			_jumping = true
			GameState.emit_event("jump", {})
		# Variable jump height: releasing early cuts the rise.
		if _jumping:
			if velocity.y <= 0.0:
				_jumping = false
			elif not Input.is_action_pressed("jump") or frozen:
				velocity.y *= JUMP_CUT
				_jumping = false

	_prev_vy = velocity.y
	var pre_v := Vector3(velocity.x, 0.0, velocity.z)
	var y_before := global_position.y
	var stepped := false
	if on_floor and not _swimming and not _jumping:
		stepped = _try_step_up(delta)
	move_and_slide()
	if stepped:
		_visual_off = clampf(_visual_off - (global_position.y - y_before), -0.45, 0.0)

	# Slide collisions: push props, detect slide surface
	var was_on_slide := _on_slide
	_on_slide = false
	_push_timer = maxf(0.0, _push_timer - delta)
	var pre_speed := pre_v.length()
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var col := c.get_collider()
		if col is RigidBody3D:
			if pre_speed > 0.5 and absf(c.get_normal().y) < 0.7:
				_push_body(col as RigidBody3D, pre_v / pre_speed, pre_speed)
		elif col is Node and c.get_normal().y > 0.5 and (col as Node).is_in_group("slide"):
			_on_slide = true
	if _on_slide and not was_on_slide and _slide_cd <= 0.0:
		_slide_cd = 2.0
		GameState.emit_event("slide_ride", {})
	_slide_cd = maxf(0.0, _slide_cd - delta)

	# Landing detection + dust
	on_floor = is_on_floor()
	if on_floor and not _was_on_floor and _prev_vy < -3.0 and not _swimming:
		_land_timer = LAND_TIME
		_burst(_dust_land)
		Sfx.play("land", null, clampf((-_prev_vy - 6.0) * 0.5, -4.0, 3.0))
	_was_on_floor = on_floor

	var hv := Vector2(velocity.x, velocity.z)
	_running = on_floor and not _swimming and hv.length() > 5.0 and not is_carrying()
	_dust_run.emitting = _running

	# Walked distance event
	if on_floor and not _swimming and hv.length() > 0.3:
		_walk_acc += hv.length() * delta
		Sfx.step_distance(hv.length() * delta, 1.7 if not _running else 2.3)
		while _walk_acc >= 10.0:
			_walk_acc -= 10.0
			GameState.emit_event("walk", {"meters": 10})

	# Face movement direction
	if dir.length() > 0.1 and hv.length() > 0.3:
		var target_yaw := atan2(velocity.x, velocity.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, target_yaw, 1.0 - exp(-TURN_SPEED * delta))

	_update_held(delta, hv)

	# Interaction
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 0.1
		_scan_interactables(frozen)
	if frozen:
		if _target != null or _carry_target != null:
			_target = null
			_carry_target = null
			_set_prompt("")
	elif Input.is_action_just_pressed("interact"):
		if is_carrying():
			_place_held()
		elif _target != null:
			if is_instance_valid(_target) and bool(_target.get("enabled")) and _target.has_method("interact"):
				_target.call("interact", self)
		elif _carry_target != null and is_instance_valid(_carry_target):
			_try_pick(_carry_target)

	# Respawn
	if global_position.y < -20.0:
		global_position = spawn_position
		velocity = Vector3.ZERO
		_swimming = false


func _push_body(body: RigidBody3D, dir: Vector3, speed: float) -> void:
	var dv := maxf(0.0, speed * 1.1 - body.linear_velocity.dot(dir))
	if dv > 0.05:
		var heavy := minf(1.0, 4.0 / maxf(body.mass, 0.1))
		body.apply_central_impulse(dir * dv * body.mass * 0.5 * heavy)
	_push_timer = 0.25
	var now := Time.get_ticks_msec()
	if now - _last_push_ms >= PUSH_EVENT_GAP_MS:
		_last_push_ms = now
		GameState.emit_event("push_prop", {})


# ================================================================= carrying
func _is_carryable(b: Node) -> bool:
	if not (b is RigidBody3D) or not is_instance_valid(b):
		return false
	var rb := b as RigidBody3D
	if rb.has_meta("no_carry") or rb.freeze or rb == _held:
		return false
	if not rb.is_visible_in_tree():
		return false
	return rb.is_in_group("carryable") or (rb.collision_layer & 4) != 0


## Half extents of the prop's first collision shape (local, unscaled).
func _body_half(rb: RigidBody3D) -> Vector3:
	for c in rb.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape != null:
			var sh := (c as CollisionShape3D).shape
			if sh is SphereShape3D:
				var r := (sh as SphereShape3D).radius
				return Vector3(r, r, r)
			if sh is BoxShape3D:
				return (sh as BoxShape3D).size * 0.5
			if sh is CapsuleShape3D:
				var cs := sh as CapsuleShape3D
				return Vector3(cs.radius, cs.height * 0.5, cs.radius)
			if sh is CylinderShape3D:
				var cy := sh as CylinderShape3D
				return Vector3(cy.radius, cy.height * 0.5, cy.radius)
	return Vector3(0.4, 0.4, 0.4)


func _facing() -> Vector3:
	var y := visual.rotation.y
	return Vector3(sin(y), 0.0, cos(y))


func _try_pick(rb: RigidBody3D) -> void:
	if rb.mass > CARRY_MAX_MASS:
		UI.toast("Çok ağır!", Color(1.0, 0.7, 0.3))
		return
	_held = rb
	_held_mass = maxf(rb.mass, 0.05)
	_held_layer = rb.collision_layer
	_held_mask = rb.collision_mask
	_held_freeze = rb.freeze
	_held_freeze_mode = rb.freeze_mode
	_held_half = _body_half(rb)
	rb.linear_velocity = Vector3.ZERO
	rb.angular_velocity = Vector3.ZERO
	rb.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	rb.freeze = true
	rb.collision_layer = 0
	rb.collision_mask = 0
	_carry_target = null
	_target = null
	_set_prompt(PROMPT_CARRY)
	GameState.emit_event("carry_pick", {})


func _release_held() -> RigidBody3D:
	var rb := _held
	_held = null
	if rb == null or not is_instance_valid(rb):
		return null
	rb.collision_layer = _held_layer
	rb.collision_mask = _held_mask
	rb.freeze = _held_freeze
	rb.freeze_mode = _held_freeze_mode as RigidBody3D.FreezeMode
	rb.sleeping = false
	return rb


func _hold_point() -> Vector3:
	var h := _held_half
	return global_position + _facing() * (0.38 + maxf(h.x, h.z)) + Vector3(0.0, 0.5 + h.y, 0.0)


func _update_held(delta: float, hv: Vector2) -> void:
	if _held == null:
		return
	if not is_instance_valid(_held):
		_held = null
		return
	var moving := clampf(hv.length() / WALK_SPEED, 0.0, 1.0)
	var w := clampf(_held_mass / 25.0, 0.1, 1.0)
	_carry_sway = sin(_phase) * 0.03 * w * moving
	var side := _facing().cross(Vector3.UP)
	var tgt := _hold_point() + side * _carry_sway + Vector3(0.0, absf(sin(_phase)) * 0.025 * moving, 0.0)
	var k := 1.0 - exp(-30.0 * delta)
	var yaw_basis := Basis(Vector3.UP, visual.rotation.y)
	var cur := _held.global_transform
	_held.global_transform = Transform3D(cur.basis.slerp(yaw_basis, k), cur.origin.lerp(tgt, k))


## Gentle place in front (or at the feet when blocked) with a shape query.
func _place_held() -> void:
	var rb := _held
	if rb == null or not is_instance_valid(rb):
		_held = null
		return
	var half := _held_half
	var fwd := _facing()
	var base := global_position + fwd * (0.8 + maxf(half.x, half.z))
	var space := get_world_3d().direct_space_state
	var rq := PhysicsRayQueryParameters3D.create(base + Vector3(0, 2.0, 0), base + Vector3(0, -3.0, 0), 1)
	rq.exclude = [get_rid()]
	var hit := space.intersect_ray(rq)
	var pos := base
	var ok := false
	if not hit.is_empty():
		pos.y = (hit["position"] as Vector3).y + half.y + 0.03
		if absf(pos.y - global_position.y) < 1.2:
			var shape_node: CollisionShape3D = null
			for c in rb.get_children():
				if c is CollisionShape3D:
					shape_node = c
					break
			if shape_node != null and shape_node.shape != null:
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = shape_node.shape
				q.transform = Transform3D(Basis(Vector3.UP, visual.rotation.y), pos + shape_node.position)
				q.collision_mask = 1 | 4 | 16 | 32
				q.exclude = [get_rid(), rb.get_rid()]
				q.margin = -0.01
				ok = space.intersect_shape(q, 1).is_empty()
			else:
				ok = true
	if not ok:
		pos = global_position + fwd * 0.25 + Vector3(0.0, 0.25 + half.y, 0.0)
	rb.global_transform = Transform3D(Basis(Vector3.UP, visual.rotation.y), pos)
	_release_held()
	rb.linear_velocity = Vector3.ZERO
	rb.angular_velocity = Vector3.ZERO
	GameState.emit_event("carry_drop", {})


## Drop where it is (used by controls-off, swimming, car entering).
func _drop_held() -> void:
	if _held == null:
		return
	if not is_instance_valid(_held):
		_held = null
		return
	if _body_active and not _swimming:
		_place_held()
		return
	var rb := _release_held()
	if rb != null:
		rb.linear_velocity = Vector3.ZERO
	GameState.emit_event("carry_drop", {})


func _throw_held() -> void:
	var rb := _held
	if rb == null or not is_instance_valid(rb):
		_held = null
		return
	var m := _held_mass
	var v := clampf(THROW_IMPULSE / m, THROW_MIN_V, THROW_MAX_V)
	var ang := lerpf(0.62, 0.35, clampf(m / 20.0, 0.0, 1.0))   # light: higher arc
	var fwd := _facing()
	var dir := fwd * cos(ang) + Vector3.UP * sin(ang)
	rb.global_position = _hold_point()
	_release_held()
	rb.linear_velocity = dir * v + Vector3(velocity.x, 0.0, velocity.z) * 0.5
	rb.angular_velocity = fwd.cross(Vector3.UP) * v * 0.5
	_burst(_dust_land)
	GameState.emit_event("carry_throw", {})


# ================================================================= interaction
func _set_prompt(text: String) -> void:
	if text != _prompt:
		_prompt = text
		GameState.set_interaction_prompt(text)


func _on_global_prompt(text: String) -> void:
	_prompt = text


## Current interaction target (null = none). Used by tests / the tutorial.
func get_target() -> Area3D:
	return _target


## Moving villagers lose ties against fixed things (shops, stalls, pumps).
func _yield_penalty(it: Area3D) -> float:
	var p := it.get_parent()
	return VILLAGER_YIELD if p != null and p.is_in_group("villagers") else 0.0


func _scan_interactables(frozen: bool) -> void:
	var best: Area3D = null
	var best_score := INF
	var carry: RigidBody3D = null
	if is_carrying() and not frozen:
		_target = null
		_carry_target = null
		_set_prompt(PROMPT_CARRY)
		return
	if not frozen and _body_active:
		var gp := global_position
		for a in _detector.get_overlapping_areas():
			if not a.is_in_group("interactable") or not a.is_visible_in_tree():
				continue
			var it := a
			if not bool(it.get("enabled")):
				continue
			var d := Vector2(it.global_position.x - gp.x, it.global_position.z - gp.z).length()
			var score := d - _prio(it) * 0.75 + _yield_penalty(it)
			if score < best_score:
				best_score = score
				best = it
		# Carryable props compete by distance; Interactables win ties.
		var carry_score := INF
		for b in _prop_detector.get_overlapping_bodies():
			if not _is_carryable(b):
				continue
			var rb := b as RigidBody3D
			var d2 := Vector2(rb.global_position.x - gp.x, rb.global_position.z - gp.z).length() - _body_half(rb).x
			if d2 > CARRY_REACH or absf(rb.global_position.y - gp.y) > 2.0:
				continue
			if d2 < carry_score:
				carry_score = d2
				carry = rb
		if carry != null and carry_score >= best_score:
			carry = null
		elif carry != null:
			best = null
	_target = best
	_carry_target = carry
	if best != null:
		_set_prompt(str(best.get("prompt")))
	elif carry != null:
		_set_prompt(PROMPT_PICK)
	else:
		_set_prompt("")


func _prio(it: Area3D) -> float:
	return float(it.get("interact_priority"))


func _update_marker(delta: float) -> void:
	var mt: Node3D = _target
	if mt == null and _carry_target != null and is_instance_valid(_carry_target):
		mt = _carry_target
	if mt == null or not is_instance_valid(mt) or not mt.is_inside_tree():
		_marker.visible = false
		return
	_marker.visible = true
	var p := mt.global_position
	var lift := 1.7 if mt == _target else 0.5 + _body_half(mt as RigidBody3D).y
	_marker.global_position = Vector3(p.x, p.y + lift + sin(_time * 4.0) * 0.12, p.z)
	_marker.rotation.y += delta * 2.5


# ================================================================= animation
func _process(delta: float) -> void:
	_animate(delta)
	_update_marker(delta)


func _animate(delta: float) -> void:
	_time += delta
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var grounded := is_on_floor()

	if _land_timer > 0.0:
		_land_timer -= delta

	var loco := "idle"
	if hspeed > 5.0:
		loco = "run"
	elif hspeed > 0.4:
		loco = "walk"

	if _swimming:
		anim_state = "swim"
	elif not grounded:
		anim_state = "jump" if velocity.y > 0.5 else "fall"
	elif _land_timer > 0.0:
		anim_state = "land"
	elif _push_timer > 0.0 and hspeed > 0.3:
		anim_state = "push"
	else:
		anim_state = loco

	var carrying := is_carrying()
	if carrying and not _swimming and anim_state != "jump" and anim_state != "fall":
		anim_state = "carry"
	var pose := anim_state if (anim_state != "land" and anim_state != "carry") else loco

	if grounded and hspeed > 0.4:
		_phase += delta * hspeed * (2.2 if pose == "run" else 2.4)

	var t_al := 0.0
	var t_ar := 0.0
	var t_az := 0.08
	var t_ll := 0.0
	var t_lr := 0.0
	var t_lean := 0.0
	var t_bob := 0.0

	match pose:
		"idle":
			var breath := sin(_time * 2.0)
			t_al = breath * 0.05
			t_ar = breath * 0.05
			t_bob = breath * 0.01
		"walk":
			var amp := clampf(hspeed / WALK_SPEED, 0.0, 1.3) * 0.7
			var s := sin(_phase) * amp
			t_al = s
			t_ar = -s
			t_ll = -s
			t_lr = s
			t_lean = 0.05
			t_bob = absf(sin(_phase)) * 0.03
		"run":
			var s2 := sin(_phase) * 1.1
			t_al = s2
			t_ar = -s2
			t_ll = -s2
			t_lr = s2
			t_lean = 0.22
			t_bob = absf(sin(_phase)) * 0.06
			t_az = 0.15
		"push":
			var s3 := sin(_phase) * 0.5
			t_al = -1.45
			t_ar = -1.45
			t_az = 0.12
			t_ll = -s3
			t_lr = s3
			t_lean = 0.28
			t_bob = absf(sin(_phase)) * 0.03
		"swim":
			var mv := clampf(hspeed / SWIM_SPEED, 0.25, 1.0)
			var w := _time * (3.0 + 3.0 * mv)
			t_al = -1.1 + sin(w) * 1.0 * mv
			t_ar = -1.1 + sin(w + PI) * 1.0 * mv
			t_az = 0.3
			t_ll = sin(w * 2.0) * 0.4 * mv
			t_lr = -t_ll
			t_lean = 0.3
			t_bob = sin(_time * 2.2) * 0.03
		"jump":
			t_al = -2.7
			t_ar = -2.7
			t_az = 0.3
			t_ll = -0.9
			t_lr = -0.6
		"fall":
			t_al = -0.3
			t_ar = -0.3
			t_az = 1.3
			t_ll = 0.3
			t_lr = -0.3

	if pushing_mower and not carrying and not _swimming:
		t_lean = 0.14
		t_al = -1.22
		t_ar = t_al
		t_az = 0.0
		t_bob *= 0.45
		anim_state = "mow"
	_carry_blend = move_toward(_carry_blend, 1.0 if (carrying and not _swimming) else 0.0, delta * 8.0)
	if _carry_blend > 0.001:
		# Both arms forward/up hugging the load; torso leans back a little with weight.
		var heavy := clampf(_held_mass / 25.0, 0.0, 1.0) if carrying else 0.0
		t_al = lerpf(t_al, -1.45 - heavy * 0.1, _carry_blend)
		t_ar = lerpf(t_ar, -1.45 - heavy * 0.1, _carry_blend)
		t_az = lerpf(t_az, -0.14, _carry_blend)
		t_lean = lerpf(t_lean, -0.08 * heavy, _carry_blend)
		t_bob += _carry_blend * absf(sin(_phase)) * 0.015 * heavy
	var k := 1.0 - exp(-14.0 * delta)
	_a_l = lerpf(_a_l, t_al, k)
	_a_r = lerpf(_a_r, t_ar, k)
	_a_z = lerpf(_a_z, t_az, k)
	_l_l = lerpf(_l_l, t_ll, k)
	_l_r = lerpf(_l_r, t_lr, k)
	_lean = lerpf(_lean, t_lean, k)
	_bob = lerpf(_bob, t_bob, k)

	_arm_l.rotation = Vector3(_a_l, 0.0, -_a_z)
	_arm_r.rotation = Vector3(_a_r, 0.0, _a_z)
	_leg_l.rotation.x = _l_l
	_leg_r.rotation.x = _l_r
	_torso.position.y = HIP_Y + _bob
	_torso.rotation.x = _lean
	_torso.rotation.z = _carry_sway * 1.6 * _carry_blend
	var breathe_y := 1.0 + sin(_time * 2.0) * 0.012
	_torso.scale = Vector3(1.0, breathe_y, 1.0)

	# Smooth step-up: visual catches up with the body instead of popping.
	_visual_off = lerpf(_visual_off, 0.0, 1.0 - exp(-14.0 * delta))
	visual.position.y = _visual_off

	# Subtle slope-aligned tilt
	var tx := 0.0
	var tz := 0.0
	if grounded and not _swimming:
		var n := get_floor_normal()
		var nl := Basis(Vector3.UP, visual.rotation.y).inverse() * n
		tx = clampf(atan2(nl.z, maxf(nl.y, 0.2)), -0.5, 0.5) * 0.5
		tz = clampf(-atan2(nl.x, maxf(nl.y, 0.2)), -0.5, 0.5) * 0.5
	_tilt_x = lerpf(_tilt_x, tx, k)
	_tilt_z = lerpf(_tilt_z, tz, k)
	visual.rotation.x = _tilt_x
	visual.rotation.z = _tilt_z

	# Blink
	_blink_timer -= delta
	if _blink_timer <= 0.0 and _blink_t <= 0.0:
		_blink_t = 0.12
		_blink_timer = randf_range(2.0, 5.0)
	var eye_y := 1.0
	if _blink_t > 0.0:
		_blink_t -= delta
		eye_y = 0.1
	_eye_l.scale.y = eye_y
	_eye_r.scale.y = eye_y

	# Land squash and stretch (0.8 -> 1.0)
	if _land_timer > 0.0:
		var p := 1.0 - clampf(_land_timer / LAND_TIME, 0.0, 1.0)
		var sy := lerpf(0.8, 1.0, p * p * (3.0 - 2.0 * p))
		var sxz := 1.0 + (1.0 - sy) * 0.5
		visual.scale = Vector3(sxz, sy, sxz)
	else:
		visual.scale = visual.scale.lerp(Vector3.ONE, k)


func mower_grip() -> Vector3:
	var hand := Vector3(0, -0.30, 0)
	return (_arm_l.to_global(hand) + _arm_r.to_global(hand)) * 0.5
