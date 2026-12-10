extends Node3D
## Playground around CENTER (neighborhood): bouncy balls, crates, see-saw, ramps, trampoline, slide.

const CENTER := Vector2(75.0, -17.0)   # = Layout.PLAYGROUND (neighborhood, north side of the main street)
const PROP_LAYER := 4                    # physics layer 3
const PROP_MASK := 1 | 2 | 4 | 16 | 32   # world, player, props, vehicle, pet
const BALL_COLORS := [
	Color(0.95, 0.25, 0.25), Color(0.98, 0.7, 0.15), Color(0.3, 0.8, 0.35),
	Color(0.25, 0.6, 0.95), Color(0.7, 0.4, 0.9), Color(0.98, 0.5, 0.75),
]
const COL_WOOD := Color(0.8, 0.58, 0.32)
const COL_WOOD_DARK := Color(0.6, 0.4, 0.22)

var _props: Array[RigidBody3D] = []
var _starts: Array[Transform3D] = []
var _tramp: Area3D
var _tramp_top: MeshInstance3D
var _tramp_squash: float = 0.0
var _check_t: float = 0.0
var _mats: Dictionary = {}


func _ready() -> void:
	_build_balls()
	_build_crates()
	_build_seesaw()
	_build_ramp(CENTER + Vector2(4.0, 5.0), 0.0, 3.2, 4.2, 18.0)
	_build_ramp(CENTER + Vector2(-7.5, -4.0), -PI * 0.5, 3.2, 4.2, 18.0)
	_build_trampoline(CENTER + Vector2(-4.0, 4.0))
	_build_slide(CENTER + Vector2(6.0, -6.0))


func _gy(x: float, z: float) -> float:
	return GameState.ground_y(x, z)


func _mat(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	_mats[key] = m
	return m


# ------------------------------------------------------------------ helpers
func _static_box(pos: Vector3, size: Vector3, col: Color, rot: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	body.rotation = rot
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(col)
	body.add_child(mi)
	add_child(body)
	return body


func _register(rb: RigidBody3D) -> void:
	_props.append(rb)
	_starts.append(rb.global_transform)


func _new_prop(pos: Vector3, mass: float) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = PROP_LAYER
	rb.collision_mask = PROP_MASK
	rb.mass = mass
	rb.position = pos
	rb.can_sleep = true
	add_child(rb)
	return rb


# ------------------------------------------------------------------ balls
func _build_balls() -> void:
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.6
	pm.friction = 0.6
	var sm := SphereMesh.new()
	sm.radius = 0.4
	sm.height = 0.8
	sm.radial_segments = 12
	sm.rings = 6
	var shape := SphereShape3D.new()
	shape.radius = 0.4
	for i in 6:
		var a := float(i) / 6.0 * TAU
		var x := CENTER.x + cos(a) * 3.0
		var z := CENTER.y + sin(a) * 3.0
		var rb := _new_prop(Vector3(x, _gy(x, z) + 0.6, z), 0.8)
		rb.physics_material_override = pm
		rb.linear_damp = 0.15
		rb.angular_damp = 0.4
		var cs := CollisionShape3D.new()
		cs.shape = shape
		rb.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = _mat(BALL_COLORS[i])
		rb.add_child(mi)
		_register(rb)


# ------------------------------------------------------------------ crates
func _make_crate(pos: Vector3, size: float, mass: float, col: Color) -> RigidBody3D:
	var rb := _new_prop(pos, mass)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	pm.bounce = 0.05
	rb.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(size, size, size)
	cs.shape = shape
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size, size, size)
	mi.mesh = bm
	mi.material_override = _mat(col)
	rb.add_child(mi)
	rb.add_to_group("carryable")
	_register(rb)
	return rb


## Crates: a pyramid of medium crates (10-24 kg), a few small light ones (8-9 kg) and two
## big heavy crates (30 kg) that can be pushed but are too heavy to lift.
func _build_crates() -> void:
	var size := 0.8
	var base := Vector2(CENTER.x - 6.5, CENTER.y + 3.0)
	var layout := [[4, 0], [3, 1], [1, 2]]  # crates per row, row index
	var masses := [[12.0, 16.0, 20.0, 24.0], [10.0, 14.0, 18.0], [8.0]]
	for row in layout:
		var n: int = row[0]
		var r: int = row[1]
		for i in n:
			var x := base.x + (float(i) - float(n - 1) * 0.5) * (size + 0.04)
			var z := base.y
			_make_crate(Vector3(x, _gy(x, z) + size * 0.5 + 0.05 + float(r) * (size + 0.02), z), size,
				(masses[r] as Array)[i] as float, COL_WOOD if (i + r) % 2 == 0 else COL_WOOD.darkened(0.12))
	# small light crates
	for k in 3:
		var x2 := base.x + 3.4 + float(k) * 0.7
		var z2 := base.y + 1.4 + float(k % 2) * 0.5
		_make_crate(Vector3(x2, _gy(x2, z2) + 0.3, z2), 0.5, 8.0 + float(k), COL_WOOD.lightened(0.15))
	# big heavy crates (push only)
	for k in 2:
		var x3 := base.x - 3.2 - float(k) * 1.6
		var z3 := base.y + 0.6
		_make_crate(Vector3(x3, _gy(x3, z3) + 0.7, z3), 1.3, 30.0, COL_WOOD_DARK)


# ------------------------------------------------------------------ see-saw
func _build_seesaw() -> void:
	var x := CENTER.x + 1.0
	var z := CENTER.y - 5.0
	var gy := _gy(x, z)
	var pivot_h := 0.7
	var base := _static_box(Vector3(x, gy + (pivot_h - 0.1) * 0.5 - 0.1, z), Vector3(0.3, pivot_h - 0.1 + 0.2, 0.9), Color(0.85, 0.3, 0.3))
	base.name = "SeesawBase"
	var plank := _new_prop(Vector3(x, gy + pivot_h, z), 6.0)
	plank.name = "SeesawPlank"
	plank.set_meta("no_carry", true)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4.0, 0.14, 0.9)
	cs.shape = bs
	plank.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bs.size
	mi.mesh = bm
	mi.material_override = _mat(Color(0.3, 0.7, 0.95))
	plank.add_child(mi)
	# seats at the ends
	for sx in [-1.8, 1.8]:
		var seat := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.3, 0.1, 0.9)
		seat.mesh = sb
		seat.material_override = _mat(Color(0.98, 0.8, 0.2))
		seat.position = Vector3(sx as float, 0.12, 0)
		plank.add_child(seat)
	plank.angular_damp = 1.0
	_starts.append(plank.global_transform)
	_props.append(plank)
	var joint := HingeJoint3D.new()
	joint.name = "SeesawHinge"
	joint.position = Vector3(x, gy + pivot_h, z)
	add_child(joint)
	joint.node_a = joint.get_path_to(base)
	joint.node_b = joint.get_path_to(plank)
	joint.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
	joint.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, 0.35)
	joint.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -0.35)


# ------------------------------------------------------------------ ramps
## Ramp rising toward its local -Z; yaw rotates it around Y.
func _build_ramp(pos: Vector2, yaw: float, width: float, length: float, deg: float) -> void:
	var th := 0.3
	var a := deg_to_rad(deg)
	var gy := _gy(pos.x, pos.y)
	var cy := gy + length * 0.5 * sin(a) - th * 0.5 * cos(a) + 0.02
	var body := _static_box(Vector3(pos.x, cy, pos.y), Vector3(width, th, length), Color(0.95, 0.6, 0.2))
	body.rotation = Vector3(a, 0.0, 0.0)
	body.rotate(Vector3.UP, yaw)
	body.name = "Ramp"
	# Rotate in world: apply yaw first, then pitch about the local x.
	body.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, a)


# ------------------------------------------------------------------ trampoline
func _build_trampoline(pos: Vector2) -> void:
	var gy := _gy(pos.x, pos.y)
	var root := Node3D.new()
	root.position = Vector3(pos.x, gy, pos.y)
	add_child(root)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.5
	cyl.height = 0.6
	cs.shape = cyl
	cs.position = Vector3(0, 0.0, 0)
	body.add_child(cs)
	root.add_child(body)
	var ring := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 1.5
	rm.bottom_radius = 1.5
	rm.height = 0.5
	rm.radial_segments = 20
	rm.rings = 1
	ring.mesh = rm
	ring.material_override = _mat(Color(0.25, 0.35, 0.8))
	ring.position = Vector3(0, 0.05, 0)
	root.add_child(ring)
	_tramp_top = MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 1.25
	tm.bottom_radius = 1.25
	tm.height = 0.06
	tm.radial_segments = 20
	tm.rings = 1
	_tramp_top.mesh = tm
	_tramp_top.material_override = _mat(Color(0.98, 0.85, 0.25))
	_tramp_top.position = Vector3(0, 0.33, 0)
	root.add_child(_tramp_top)
	_tramp = Area3D.new()
	_tramp.collision_layer = 0
	_tramp.collision_mask = 2 | 4
	_tramp.monitorable = false
	var acs := CollisionShape3D.new()
	var ash := CylinderShape3D.new()
	ash.radius = 1.3
	ash.height = 0.6
	acs.shape = ash
	acs.position = Vector3(0, 0.55, 0)
	_tramp.add_child(acs)
	root.add_child(_tramp)


# ------------------------------------------------------------------ slide
func _build_slide(pos: Vector2) -> void:
	var gy := _gy(pos.x, pos.y)
	var top := 1.4
	var plat := _static_box(Vector3(pos.x, gy + top * 0.5 - 0.2, pos.y), Vector3(1.8, top + 0.4, 1.8), COL_WOOD_DARK)
	plat.name = "SlidePlatform"
	# steps on the west side (3 steps, each 0.35 high)
	for k in 3:
		var h := top - 0.35 * float(k + 1)
		var sx := pos.x - 0.9 - 0.3 - 0.6 * float(k)
		_static_box(Vector3(sx, gy + h * 0.5 - 0.2, pos.y), Vector3(0.6, h + 0.4, 1.8), COL_WOOD)
	# slide surface toward +Z
	var length := 4.0
	var a := asin(top / length)
	var th := 0.2
	var z0 := pos.y + 0.9
	var cz := z0 + length * cos(a) * 0.5
	var cy := gy + top - length * sin(a) * 0.5 - th * 0.5 * cos(a)
	var sl := _static_box(Vector3(pos.x, cy, cz), Vector3(1.4, th, length), Color(0.95, 0.35, 0.45))
	sl.rotation = Vector3(a, 0.0, 0.0)
	sl.add_to_group("slide")
	sl.name = "SlideSurface"
	# side rails
	for sx in [-0.75, 0.75]:
		var rail := _static_box(Vector3(pos.x + (sx as float), cy + 0.2, cz), Vector3(0.1, 0.3, length), Color(0.98, 0.8, 0.2))
		rail.rotation = Vector3(a, 0.0, 0.0)


# ------------------------------------------------------------------ runtime
func _physics_process(delta: float) -> void:
	if _tramp != null:
		for b in _tramp.get_overlapping_bodies():
			if b is CharacterBody3D and b.has_method("bounce"):
				if (b as CharacterBody3D).velocity.y < 1.0:
					b.call("bounce", 11.0)
					_tramp_squash = 1.0
					if b.is_in_group("player"):
						GameState.emit_event("tramp_bounce", {})
			elif b is RigidBody3D:
				var rb := b as RigidBody3D
				if rb.linear_velocity.y < 1.0:
					rb.linear_velocity.y = 9.0
					_tramp_squash = 0.6
		_tramp_squash = maxf(0.0, _tramp_squash - delta * 5.0)
		_tramp_top.position.y = 0.33 - 0.12 * sin(_tramp_squash * PI * 0.5)
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.5
		for i in _props.size():
			var rb := _props[i]
			if rb.global_position.y < -10.0:
				rb.linear_velocity = Vector3.ZERO
				rb.angular_velocity = Vector3.ZERO
				rb.global_transform = _starts[i]
