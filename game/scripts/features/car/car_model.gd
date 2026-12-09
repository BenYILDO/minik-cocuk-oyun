extends Node3D
## Procedural toy car. Front is -Z. build(level) rebuilds the whole look for a level 1..5.

const Props := preload("res://scripts/world/props.gd")

static var _metal_cache: Dictionary = {}

var level: int = 1
var wheel_radius: float = 0.36
## Wheel pivots (centre of each wheel, order: -x/-z(front L), -x/+z, +x/-z, +x/+z) and rest positions.
var wheel_pivots: Array[Node3D] = []
var wheel_rest: Array[Vector3] = []
var tire_half_w: float = 0.15
var _spins: Array[Node3D] = []
var _steer_pivots: Array[Node3D] = []
var _spin_angle: float = 0.0
var _flames: Array[CPUParticles3D] = []


static func body_color(lvl: int) -> Color:
	match lvl:
		1: return Color(0.92, 0.16, 0.16)
		2, 3, 4: return Color(0.1, 0.55, 1.0)
		_: return Color(0.35, 0.15, 0.95)


static func accent_color(lvl: int) -> Color:
	match lvl:
		1: return Color(0.92, 0.16, 0.16)
		2, 3, 4: return Color(1.0, 0.85, 0.15)
		_: return Color(0.97, 0.97, 1.0)


static func metal(color: Color, rough: float = 0.2) -> StandardMaterial3D:
	var key := "%s|%s" % [color.to_html(true), str(rough)]
	if _metal_cache.has(key):
		return _metal_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.9
	m.roughness = rough
	_metal_cache[key] = m
	return m


func build(lvl: int) -> void:
	level = clampi(lvl, 1, 5)
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_spins.clear()
	wheel_pivots.clear()
	wheel_rest.clear()
	_steer_pivots.clear()
	_flames.clear()

	var low := 0.06 if level >= 2 else 0.0
	var big := level >= 3
	wheel_radius = 0.42 if big else 0.36
	var tire_w := 0.4 if big else 0.3
	var body_c := body_color(level)
	var acc_c := accent_color(level)
	var body_m := Props.mat(body_c, "", 0.45)
	var acc_m := Props.mat(acc_c, "", 0.45)
	var dark := Props.mat(Color(0.15, 0.15, 0.18))
	var glass := Props.mat(Color(0.35, 0.6, 0.85), "", 0.15)

	var by := 0.58 - low  # body centre y
	# Lower body + bumpers
	Props.add_box(self, Vector3(1.8, 0.56, 3.5), body_m, Vector3(0, by, 0))
	Props.add_box(self, Vector3(1.9, 0.2, 0.18), dark, Vector3(0, by - 0.18, -1.78))
	Props.add_box(self, Vector3(1.9, 0.2, 0.18), dark, Vector3(0, by - 0.18, 1.78))
	# Hood / trunk accent (two-tone)
	var top_y := by + 0.28
	Props.add_box(self, Vector3(1.6, 0.06, 1.0), acc_m, Vector3(0, top_y + 0.03, -1.1))
	# Side accent line
	if level >= 2:
		Props.add_box(self, Vector3(1.84, 0.1, 3.0), acc_m, Vector3(0, by - 0.02, 0.05))
	# Cabin: glass block + roof
	Props.add_box(self, Vector3(1.46, 0.42, 1.5), glass, Vector3(0, top_y + 0.21, 0.35))
	Props.add_box(self, Vector3(1.58, 0.1, 1.62), acc_m if level >= 2 else body_m, Vector3(0, top_y + 0.47, 0.35))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			Props.add_box(self, Vector3(0.1, 0.44, 0.1), body_m, Vector3(0.74 * sx, top_y + 0.22, 0.35 + 0.74 * sz))
	# Lights (simple units)
	var head_col := Color(1.0, 0.95, 0.6)
	var hl_size := Vector3(0.38, 0.24, 0.1) if level >= 4 else Vector3(0.3, 0.2, 0.08)
	var tl_size := Vector3(0.4, 0.2, 0.08)
	for sx in [-1, 1]:
		Props.add_box(self, hl_size, Props.mat_emissive(head_col, 1.6 if level >= 4 else 0.6), Vector3(0.58 * sx, by + 0.05, -1.77))
		Props.add_box(self, tl_size, Props.mat_emissive(Color(1, 0.1, 0.1), 1.5 if level >= 4 else 0.5), Vector3(0.58 * sx, by + 0.05, 1.77))

	# Wheels
	var wx := 0.95
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_add_wheel(Vector3(wx * sx, wheel_radius, 1.15 * sz), sz < 0, tire_w, big)

	if level >= 4:
		_add_spoiler(top_y, acc_m, dark)
		for sx in [-1, 1]:
			var sp := SpotLight3D.new()
			sp.position = Vector3(0.58 * sx, by + 0.05, -1.9)
			sp.spot_range = 16.0
			sp.spot_angle = 32.0
			sp.light_energy = 2.0
			sp.light_color = head_col
			sp.rotation_degrees = Vector3(-6, 0, 0)
			add_child(sp)
		Props.add_box(self, Vector3(1.2, 0.07, 0.06), Props.mat_emissive(Color(1, 0.1, 0.1), 2.0), Vector3(0, by + 0.2, 1.79))
	if level >= 5:
		_add_turbo(by, acc_m)


func _add_wheel(pos: Vector3, front: bool, tire_w: float, big: bool) -> void:
	var pivot := Node3D.new()
	pivot.position = pos
	add_child(pivot)
	wheel_pivots.append(pivot)
	wheel_rest.append(pos)
	tire_half_w = tire_w * 0.5
	if front:
		_steer_pivots.append(pivot)
	var spin := Node3D.new()
	pivot.add_child(spin)
	_spins.append(spin)
	var tire := CylinderMesh.new()
	tire.top_radius = wheel_radius
	tire.bottom_radius = wheel_radius
	tire.height = tire_w
	tire.radial_segments = 14
	tire.rings = 1
	Props.add_mesh(spin, tire, Props.mat(Color(0.1, 0.1, 0.12)), Vector3.ZERO, Vector3(0, 0, 90))
	var rim := CylinderMesh.new()
	rim.top_radius = wheel_radius * (0.68 if big else 0.5)
	rim.bottom_radius = rim.top_radius
	rim.height = tire_w + 0.04
	rim.radial_segments = 12
	rim.rings = 1
	var rim_mat: Material = metal(Color(0.85, 0.88, 0.95), 0.15) if big else Props.mat(Color(0.7, 0.7, 0.72))
	Props.add_mesh(spin, rim, rim_mat, Vector3.ZERO, Vector3(0, 0, 90))
	var cross_m := Props.mat(Color(0.2, 0.2, 0.25))
	var l := rim.top_radius * 1.7
	Props.add_box(spin, Vector3(tire_w + 0.07, 0.07, l), cross_m, Vector3.ZERO)
	Props.add_box(spin, Vector3(tire_w + 0.07, l, 0.07), cross_m, Vector3.ZERO)


func _add_spoiler(top_y: float, acc_m: Material, dark: Material) -> void:
	for sx in [-1, 1]:
		Props.add_box(self, Vector3(0.1, 0.36, 0.12), dark, Vector3(0.6 * sx, top_y + 0.2, 1.55))
	Props.add_box(self, Vector3(1.9, 0.08, 0.5), acc_m, Vector3(0, top_y + 0.42, 1.58), Vector3(-6, 0, 0))
	for sx in [-1, 1]:
		Props.add_box(self, Vector3(0.06, 0.2, 0.55), acc_m, Vector3(0.97 * sx, top_y + 0.42, 1.58))


func _add_turbo(by: float, acc_m: Material) -> void:
	# Racing stripes along hood, roof and trunk
	var white := acc_m
	for sx in [-1, 1]:
		Props.add_box(self, Vector3(0.2, 0.03, 3.5), white, Vector3(0.28 * sx, by + 0.285, 0))
	# Under-glow
	var neon := Color(0.1, 1.0, 0.9)
	Props.add_box(self, Vector3(1.5, 0.05, 3.0), Props.mat_emissive(neon, 3.0), Vector3(0, 0.2, 0))
	var ol := OmniLight3D.new()
	ol.position = Vector3(0, 0.15, 0)
	ol.light_color = neon
	ol.light_energy = 1.6
	ol.omni_range = 5.0
	add_child(ol)
	# Exhausts + flames
	for sx in [-1, 1]:
		var pipe := CylinderMesh.new()
		pipe.top_radius = 0.1
		pipe.bottom_radius = 0.11
		pipe.height = 0.35
		pipe.radial_segments = 8
		Props.add_mesh(self, pipe, metal(Color(0.8, 0.82, 0.9), 0.25), Vector3(0.5 * sx, by - 0.12, 1.88), Vector3(90, 0, 0))
		_flames.append(_make_flame(Vector3(0.5 * sx, by - 0.12, 2.1)))


func _make_flame(pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.emitting = false
	p.amount = 20
	p.lifetime = 0.3
	p.local_coords = false
	p.direction = Vector3(0, 0.05, 1)
	p.spread = 10.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 5.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var sm := SphereMesh.new()
	sm.radius = 0.1
	sm.height = 0.2
	sm.radial_segments = 6
	sm.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.material = m
	p.mesh = sm
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 0.95, 0.5, 1), Color(1, 0.45, 0.1, 0.8), Color(1, 0.2, 0.1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	p.color_ramp = g
	add_child(p)
	return p


## Vertical extent of a tire below its centre for a given (world) axle axis.
func tire_extent(axis: Vector3) -> float:
	var ay := absf(axis.normalized().y)
	return tire_half_w * ay + wheel_radius * sqrt(maxf(0.0, 1.0 - ay * ay))


## World-space y of the lowest point of wheel i's tyre.
func lowest_tire_y(i: int) -> float:
	var gt := wheel_pivots[i].global_transform
	return gt.origin.y - tire_extent(gt.basis.x)


## Puts every wheel exactly on its own ground hit (world positions in `hits`, `ok` = ray found ground,
## `n` = ground plane normal). The tyre rests tangent to the local ground plane. Wheels without ground
## droop to full extension. Call after the model's own transform is set.
func fit_wheels(hits: PackedVector3Array, ok: Array[bool], n: Vector3, dt: float) -> void:
	var gt := global_transform
	var b := gt.basis
	var r := wheel_radius
	var an := b.x.normalized().dot(n)
	var d := tire_half_w * absf(an) + r * sqrt(maxf(0.0, 1.0 - an * an))
	for i in mini(wheel_pivots.size(), 4):
		var rest := wheel_rest[i]
		var py := rest.y
		var cur := wheel_pivots[i].position.y
		if ok[i] and b.y.y > 0.2 and n.y > 0.3:
			var c := gt * Vector3(rest.x, r, rest.z)
			var h := hits[i]
			var cy := h.y + (d - (c.x - h.x) * n.x - (c.z - h.z) * n.z) / n.y
			# convert the wanted world centre height into the pivot's local y (xz stays at rest)
			py = (cy - gt.origin.y - b.x.y * rest.x - b.z.y * rest.z) / b.y.y
			py = clampf(py, r - 0.3, r + 0.3)
		else:
			py = move_toward(cur, r + 0.14, 1.6 * dt)
		wheel_pivots[i].position.y = py


func set_flames(on: bool) -> void:
	for f in _flames:
		if f.emitting != on:
			f.emitting = on


## speed in m/s (negative = reverse), steer -1..1 (right positive).
func animate(dt: float, speed: float, steer: float) -> void:
	_spin_angle -= speed * dt / wheel_radius
	for s in _spins:
		s.rotation.x = _spin_angle
	for p in _steer_pivots:
		p.rotation.y = lerpf(p.rotation.y, -steer * 0.45, clampf(dt * 12.0, 0.0, 1.0))
