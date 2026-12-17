extends RefCounted
## Procedural low-poly prop factory. All functions are static; nothing needs textures.
## Optional textures are looked up in res://assets/textures/<name>.png

const TEX_DIR := "res://assets/textures/"

static var _mat_cache: Dictionary = {}
static var _window_mat: StandardMaterial3D = null
static var _house_glass: StandardMaterial3D = null


# ---------------------------------------------------------------- materials

static func mat(color: Color, tex: String = "", rough: float = 0.9, vcol: bool = false) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [color.to_html(true), tex, str(rough), str(vcol)]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.vertex_color_use_as_albedo = vcol
	m.vertex_color_is_srgb = vcol
	if tex != "":
		var p := TEX_DIR + tex + ".png"
		if ResourceLoader.exists(p):
			var t := load(p) as Texture2D
			if t != null:
				m.albedo_texture = t
				m.uv1_triplanar = true
				m.uv1_scale = Vector3(0.25, 0.25, 0.25)
				m.albedo_color = color.lerp(Color.WHITE, 0.55)
	_mat_cache[key] = m
	return m


static func mat_emissive(color: Color, energy: float = 1.5) -> StandardMaterial3D:
	var key := "emis|%s|%s" % [color.to_html(true), str(energy)]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	_mat_cache[key] = m
	return m


## Shared window glass of village houses; DayNight raises its emission at night.
static func window_material() -> StandardMaterial3D:
	if _window_mat == null:
		_window_mat = StandardMaterial3D.new()
		_window_mat.albedo_color = Color(0.62, 0.86, 1.0)
		_window_mat.roughness = 0.2
		_window_mat.emission_enabled = true
		_window_mat.emission = Color(1.0, 0.8, 0.42)
		_window_mat.emission_energy_multiplier = 0.0
	return _window_mat


## Semi-transparent glass of the player's house (see through to the rooms by day); DayNight raises
## its emission and opacity at night so the windows glow warm like the villagers' houses.
static func house_glass_material() -> StandardMaterial3D:
	if _house_glass == null:
		_house_glass = StandardMaterial3D.new()
		_house_glass.albedo_color = Color(0.62, 0.86, 1.0, 0.5)
		_house_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_house_glass.roughness = 0.1
		_house_glass.emission_enabled = true
		_house_glass.emission = Color(1.0, 0.8, 0.42)
		_house_glass.emission_energy_multiplier = 0.0
	return _house_glass


static func mat_unshaded(color: Color) -> StandardMaterial3D:
	var key := "unsh|%s" % color.to_html(true)
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.disable_fog = true
	_mat_cache[key] = m
	return m


# ---------------------------------------------------------------- helpers

static func add_mesh(parent: Node3D, mesh: Mesh, m: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func add_box(parent: Node3D, size: Vector3, m: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return add_mesh(parent, bm, m, pos, rot_deg)


static func add_box_collider(parent: Node3D, size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body


static func add_cylinder_collider(parent: Node3D, radius: float, height: float, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body


## `thin` = purely decorative instances: only the first Quality.density fraction is drawn.
static func make_multimesh(mesh: Mesh, m: Material, xf: Array[Transform3D], cols: Array[Color] = [], thin: bool = false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var use_cols: bool = xf.size() > 0 and cols.size() == xf.size()
	mm.use_colors = use_cols
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		if use_cols:
			mm.set_instance_color(i, cols[i])
	if thin and Quality.density < 0.999:
		mm.visible_instance_count = int(ceil(xf.size() * Quality.density))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m
	if thin:
		mmi.set_meta("thin_total", xf.size())   # Quality re-applies density live
	return mmi


## Same as make_multimesh but split into spatial cells (frustum culling per cell, optional far
## visibility range on LOW). Returns a Node3D holding one MultiMeshInstance3D per non-empty cell.
static func make_multimesh_chunked(mesh: Mesh, m: Material, xf: Array[Transform3D], cols: Array[Color] = [], thin: bool = false, cell: float = 36.0) -> Node3D:
	var root := Node3D.new()
	root.name = "MMChunks"
	var use_cols: bool = xf.size() > 0 and cols.size() == xf.size()
	var cells := {}
	for i in xf.size():
		var o := xf[i].origin
		var key := Vector2i(int(floor(o.x / cell)), int(floor(o.z / cell)))
		# NB: packed arrays are value types; `(cells[key] as PackedInt32Array).append(i)` appends to a copy.
		var bucket: PackedInt32Array = cells.get(key, PackedInt32Array())
		bucket.append(i)
		cells[key] = bucket
	var vis := Quality.vis_range * 1.6 if Quality.vis_range > 0.0 else 0.0
	for key in cells:
		var idx: PackedInt32Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = use_cols
		mm.mesh = mesh
		mm.instance_count = idx.size()
		for k in idx.size():
			mm.set_instance_transform(k, xf[idx[k]])
			if use_cols:
				mm.set_instance_color(k, cols[idx[k]])
		if thin and Quality.density < 0.999:
			mm.visible_instance_count = int(ceil(idx.size() * Quality.density))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = m
		if vis > 0.0:
			mmi.visibility_range_end = vis
		mmi.set_meta("qvis_mm", true)           # Quality re-applies the visibility range live
		if thin:
			mmi.set_meta("thin_total", idx.size())
		root.add_child(mmi)
	return root


# ---------------------------------------------------------------- house

static func make_house(wall: Color, roof: Color, door: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "House"
	var w := 7.0
	var d := 6.0
	var wall_m := mat(wall, "wall")
	var roof_m := mat(roof, "roof")
	var trim_m := mat(Color(0.78, 0.76, 0.72), "wall")
	var door_m := mat(door, "wood")
	var glass_m := window_material()
	var frame_m := mat(Color(1.0, 1.0, 1.0))
	var brick_m := mat(Color(0.8, 0.38, 0.32), "wall")

	add_box(root, Vector3(w, 3.9, d), wall_m, Vector3(0, 1.65, 0))
	add_box(root, Vector3(w + 0.3, 0.8, d + 0.3), trim_m, Vector3(0, 0.1, 0))
	var prism := PrismMesh.new()
	prism.size = Vector3(w + 1.0, 2.6, d + 0.9)
	add_mesh(root, prism, roof_m, Vector3(0, 4.9, 0))
	# chimney
	add_box(root, Vector3(0.8, 2.4, 0.8), brick_m, Vector3(2.0, 5.4, -1.3))
	add_box(root, Vector3(1.0, 0.2, 1.0), trim_m, Vector3(2.0, 6.65, -1.3))
	# door
	add_box(root, Vector3(1.5, 2.4, 0.1), frame_m, Vector3(0, 1.2, d * 0.5 + 0.12))
	add_box(root, Vector3(1.2, 2.2, 0.14), door_m, Vector3(0, 1.1, d * 0.5 + 0.17))
	var knob := SphereMesh.new()
	knob.radius = 0.07
	knob.height = 0.14
	knob.radial_segments = 6
	knob.rings = 3
	add_mesh(root, knob, mat_emissive(Color(1.0, 0.85, 0.2), 0.6), Vector3(0.38, 1.05, d * 0.5 + 0.28))
	add_box(root, Vector3(1.9, 0.15, 0.8), trim_m, Vector3(0, 0.0, d * 0.5 + 0.4))
	# windows (front)
	for sx in [-2.2, 2.2]:
		add_box(root, Vector3(1.5, 1.5, 0.1), frame_m, Vector3(sx, 2.3, d * 0.5 + 0.02))
		add_box(root, Vector3(1.1, 1.1, 0.12), glass_m, Vector3(sx, 2.3, d * 0.5 + 0.05))
		if Quality.tier == Quality.Tier.HIGH:
			# Recessed muntins and a stone sill catch the changing sunlight.
			add_box(root, Vector3(1.74,0.12,0.34), trim_m, Vector3(sx,1.54,3.15))
			add_box(root, Vector3(0.065,1.16,0.06), frame_m, Vector3(sx,2.3,3.125))
			add_box(root, Vector3(1.16,0.065,0.06), frame_m, Vector3(sx,2.38,3.125))
	# windows (sides)
	for sgn in [-1.0, 1.0]:
		add_box(root, Vector3(0.1, 1.5, 1.5), frame_m, Vector3(sgn * (w * 0.5 + 0.02), 2.3, 0))
		add_box(root, Vector3(0.12, 1.1, 1.1), glass_m, Vector3(sgn * (w * 0.5 + 0.05), 2.3, 0))
	add_box_collider(root, Vector3(w + 0.3, 6.5, d + 0.3), Vector3(0, 3.0, 0))
	return root


# ---------------------------------------------------------------- tree (single, standalone)

static func make_tree(canopy: Color = Color(0.35, 0.75, 0.35), pine: bool = false, s: float = 1.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Tree"
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22
	trunk.bottom_radius = 0.32
	trunk.height = 2.0
	trunk.radial_segments = 6
	trunk.rings = 1
	add_mesh(root, trunk, mat(Color(0.55, 0.38, 0.24), "bark"), Vector3(0, 1.0 * s, 0)).scale = Vector3(s, s, s)
	var leaf_m := mat(canopy, "leaves")
	if pine:
		for k in 3:
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 1.5 - k * 0.4
			cone.height = 2.0
			cone.radial_segments = 8
			cone.rings = 1
			add_mesh(root, cone, leaf_m, Vector3(0, (1.8 + k * 1.1) * s, 0)).scale = Vector3(s, s, s)
	else:
		var sph := SphereMesh.new()
		sph.radius = 1.5
		sph.height = 3.0
		sph.radial_segments = 8
		sph.rings = 4
		add_mesh(root, sph, leaf_m, Vector3(0, 3.0 * s, 0)).scale = Vector3(s, s * 0.9, s)
	add_cylinder_collider(root, 0.4 * s, 3.0, Vector3(0, 1.5, 0))
	return root


# ---------------------------------------------------------------- windmill

static func make_windmill() -> Node3D:
	var root := Node3D.new()
	root.name = "Windmill"
	var wall_m := mat(Color(0.98, 0.93, 0.82), "wall")
	var roof_m := mat(Color(0.9, 0.3, 0.3), "roof")
	var wood_m := mat(Color(0.6, 0.4, 0.25), "wood")
	var body := CylinderMesh.new()
	body.top_radius = 1.7
	body.bottom_radius = 2.5
	body.height = 7.5
	body.radial_segments = 8
	body.rings = 1
	add_mesh(root, body, wall_m, Vector3(0, 3.75, 0))
	var cap := CylinderMesh.new()
	cap.top_radius = 0.0
	cap.bottom_radius = 2.3
	cap.height = 2.6
	cap.radial_segments = 8
	cap.rings = 1
	add_mesh(root, cap, roof_m, Vector3(0, 8.8, 0))
	# door + windows (front is +Z)
	add_box(root, Vector3(1.1, 2.0, 0.2), wood_m, Vector3(0, 1.0, 2.2))
	var glass_m := mat(Color(0.62, 0.86, 1.0), "", 0.2)
	add_box(root, Vector3(0.8, 0.9, 0.1), glass_m, Vector3(0, 3.6, 1.95))
	# blades
	var pivot := Node3D.new()
	pivot.name = "Blades"
	pivot.position = Vector3(0, 7.0, 2.7)
	root.add_child(pivot)
	var axle := CylinderMesh.new()
	axle.top_radius = 0.25
	axle.bottom_radius = 0.25
	axle.height = 1.8
	axle.radial_segments = 6
	axle.rings = 1
	add_mesh(root, axle, wood_m, Vector3(0, 7.0, 1.9), Vector3(90, 0, 0))
	var hub := SphereMesh.new()
	hub.radius = 0.5
	hub.height = 1.0
	hub.radial_segments = 8
	hub.rings = 4
	add_mesh(pivot, hub, roof_m, Vector3.ZERO)
	var sail_cols: Array[Color] = [Color(1.0, 0.96, 0.85), Color(1.0, 0.8, 0.85), Color(1.0, 0.96, 0.85), Color(0.8, 0.9, 1.0)]
	for k in 4:
		var arm := Node3D.new()
		arm.rotation_degrees = Vector3(0, 0, k * 90.0)
		pivot.add_child(arm)
		add_box(arm, Vector3(0.22, 5.0, 0.12), wood_m, Vector3(0, 2.5, 0))
		add_box(arm, Vector3(1.1, 3.6, 0.05), mat(sail_cols[k]), Vector3(0.7, 2.8, 0.06))
	add_cylinder_collider(root, 2.4, 8.0, Vector3(0, 4.0, 0))
	return root


# ---------------------------------------------------------------- bridge (local Z = walking direction)

static func make_bridge(length: float, width: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Bridge"
	var wood := mat(Color(0.74, 0.52, 0.32), "wood")
	var dark := mat(Color(0.55, 0.37, 0.22), "wood")
	add_box(root, Vector3(width, 0.3, length), wood, Vector3.ZERO)
	var planks := maxi(int(length / 1.5), 1)
	for i in planks:
		add_box(root, Vector3(width + 0.1, 0.04, 0.1), dark, Vector3(0, 0.16, -length * 0.5 + (i + 0.5) * length / planks))
	for sx in [-1.0, 1.0]:
		var x: float = sx * (width * 0.5 - 0.08)
		add_box(root, Vector3(0.12, 0.12, length), wood, Vector3(x, 1.0, 0))
		add_box(root, Vector3(0.1, 0.1, length), wood, Vector3(x, 0.6, 0))
		add_box(root, Vector3(0.3, 0.5, length), dark, Vector3(sx * (width * 0.5 - 0.4), -0.4, 0))
		var posts := int(length / 2.5) + 1
		for i in posts:
			var z := -length * 0.5 + i * length / (posts - 1)
			add_box(root, Vector3(0.16, 1.1, 0.16), dark, Vector3(x, 0.55, z))
		add_box_collider(root, Vector3(0.2, 1.2, length), Vector3(sx * (width * 0.5), 0.6, 0))
	add_box_collider(root, Vector3(width, 0.3, length), Vector3.ZERO)
	return root


# ---------------------------------------------------------------- fence (runs along local X)

static func make_fence(length: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Fence"
	var m := mat(Color(0.96, 0.9, 0.78), "wood")
	var posts := int(ceil(length / 1.5)) + 1
	for i in posts:
		var x := -length * 0.5 + i * length / (posts - 1)
		add_box(root, Vector3(0.16, 1.1, 0.16), m, Vector3(x, 0.55, 0))
	add_box(root, Vector3(length, 0.1, 0.06), m, Vector3(0, 0.45, 0))
	add_box(root, Vector3(length, 0.1, 0.06), m, Vector3(0, 0.85, 0))
	add_box_collider(root, Vector3(length, 1.0, 0.2), Vector3(0, 0.5, 0))
	return root


# ---------------------------------------------------------------- bench (seat faces +Z)

static func make_bench() -> Node3D:
	var root := Node3D.new()
	root.name = "Bench"
	var wood := mat(Color(0.8, 0.55, 0.32), "wood")
	var dark := mat(Color(0.4, 0.4, 0.45))
	add_box(root, Vector3(1.8, 0.12, 0.5), wood, Vector3(0, 0.5, 0))
	add_box(root, Vector3(1.8, 0.5, 0.1), wood, Vector3(0, 0.85, -0.22), Vector3(-8, 0, 0))
	for sx in [-0.75, 0.75]:
		add_box(root, Vector3(0.1, 0.5, 0.45), dark, Vector3(sx, 0.25, 0))
	add_box_collider(root, Vector3(1.8, 0.9, 0.6), Vector3(0, 0.45, -0.05))
	return root


# ---------------------------------------------------------------- lamp post

static func make_lamp() -> Node3D:
	var root := Node3D.new()
	root.name = "Lamp"
	root.add_to_group("street_lamp")
	var post := CylinderMesh.new()
	post.top_radius = 0.07
	post.bottom_radius = 0.1
	post.height = 3.4
	post.radial_segments = 6
	post.rings = 1
	add_mesh(root, post, mat(Color(0.3, 0.32, 0.38)), Vector3(0, 1.7, 0))
	var bulb := SphereMesh.new()
	bulb.radius = 0.3
	bulb.height = 0.6
	bulb.radial_segments = 8
	bulb.rings = 4
	add_mesh(root, bulb, mat_emissive(Color(1.0, 0.9, 0.5), 1.6), Vector3(0, 3.6, 0)).name = "Bulb"
	var cap := CylinderMesh.new()
	cap.top_radius = 0.0
	cap.bottom_radius = 0.4
	cap.height = 0.35
	cap.radial_segments = 8
	cap.rings = 1
	add_mesh(root, cap, mat(Color(0.3, 0.32, 0.38)), Vector3(0, 4.0, 0))
	add_cylinder_collider(root, 0.15, 3.4, Vector3(0, 1.7, 0))
	return root


# ---------------------------------------------------------------- well

static func make_well() -> Node3D:
	var root := Node3D.new()
	root.name = "Well"
	var stone := mat(Color(0.75, 0.75, 0.78), "wall")
	var wood := mat(Color(0.65, 0.45, 0.28), "wood")
	var roof_m := mat(Color(0.9, 0.35, 0.35), "roof")
	for k in 8:
		var a := TAU * k / 8.0
		add_box(root, Vector3(1.1, 0.9, 0.55), stone, Vector3(cos(a) * 1.25, 0.45, sin(a) * 1.25), Vector3(0, -rad_to_deg(a) + 90.0, 0))
	var water := CylinderMesh.new()
	water.top_radius = 1.05
	water.bottom_radius = 1.05
	water.height = 0.05
	water.radial_segments = 12
	water.rings = 1
	add_mesh(root, water, mat(Color(0.3, 0.65, 0.95), "", 0.1), Vector3(0, 0.45, 0))
	for sx in [-1.3, 1.3]:
		add_box(root, Vector3(0.2, 2.4, 0.2), wood, Vector3(sx, 1.2, 0))
	add_box(root, Vector3(2.8, 0.14, 0.14), wood, Vector3(0, 1.9, 0))
	var prism := PrismMesh.new()
	prism.size = Vector3(3.6, 1.0, 2.4)
	add_mesh(root, prism, roof_m, Vector3(0, 2.9, 0))
	add_cylinder_collider(root, 1.6, 1.0, Vector3(0, 0.5, 0))
	return root


# ---------------------------------------------------------------- clouds (puff transforms for one MultiMesh)

static func make_cloud_puffs(rng: RandomNumberGenerator, center: Vector3, out: Array[Transform3D]) -> void:
	var count := rng.randi_range(4, 6)
	var base := rng.randf_range(5.0, 8.0)
	for i in count:
		var off := Vector3(rng.randf_range(-8.0, 8.0), rng.randf_range(-0.8, 1.2), rng.randf_range(-4.0, 4.0))
		var r := base * rng.randf_range(0.7, 1.2)
		var b := Basis.from_scale(Vector3(r * 1.3, r * 0.65, r))
		out.append(Transform3D(b, center + off))


# ---------------------------------------------------------------- cute sun (face on local -Z)
## Add to tree, then call look_at_from_position(pos, Vector3.ZERO) so -Z faces the island.

static func make_sun(radius: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Sun"
	var glow := mat_unshaded(Color(1.0, 0.92, 0.25))
	var dark := mat_unshaded(Color(0.25, 0.12, 0.05))
	var pink := mat_unshaded(Color(1.0, 0.6, 0.5))
	var R := radius
	var sph := SphereMesh.new()
	sph.radius = R
	sph.height = R * 2.0
	sph.radial_segments = 24
	sph.rings = 12
	add_mesh(root, sph, glow, Vector3.ZERO)
	var dot := SphereMesh.new()
	dot.radius = 1.0
	dot.height = 2.0
	dot.radial_segments = 8
	dot.rings = 4
	# eyes
	for sx in [-1.0, 1.0]:
		var ex: float = sx * 0.3 * R
		var ey := 0.2 * R
		var ez := -sqrt(R * R - ex * ex - ey * ey) + 0.01 * R
		add_mesh(root, dot, dark, Vector3(ex, ey, ez)).scale = Vector3(0.08 * R, 0.13 * R, 0.04 * R)
		# cheeks
		var cx: float = sx * 0.55 * R
		var cy := -0.08 * R
		var cz := -sqrt(R * R - cx * cx - cy * cy) + 0.01 * R
		add_mesh(root, dot, pink, Vector3(cx, cy, cz)).scale = Vector3(0.1 * R, 0.07 * R, 0.03 * R)
	# smile
	for i in 9:
		var u := (i - 4.0) / 4.0
		var mx := u * 0.4 * R
		var my := -0.12 * R - 0.2 * R * (1.0 - u * u)
		var mz := -sqrt(R * R - mx * mx - my * my) + 0.01 * R
		add_mesh(root, dot, dark, Vector3(mx, my, mz)).scale = Vector3(0.045 * R, 0.045 * R, 0.03 * R)
	# rays
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = R * 0.12
	cone.height = R * 0.35
	cone.radial_segments = 6
	cone.rings = 1
	for k in 12:
		var a := TAU * k / 12.0
		var dist := R * 1.22
		add_mesh(root, cone, glow, Vector3(cos(a) * dist, sin(a) * dist, 0), Vector3(0, 0, rad_to_deg(a) - 90.0))
	for c in root.get_children():
		var mi := c as MeshInstance3D
		if mi != null:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


# ---------------------------------------------------------------- fountain (village square centerpiece)

static func make_fountain() -> Node3D:
	var root := Node3D.new()
	root.name = "Fountain"
	var stone := mat(Color(0.82, 0.82, 0.86), "wall")
	var water_m := mat(Color(0.35, 0.7, 0.98), "", 0.1)
	var base := CylinderMesh.new()
	base.top_radius = 2.8
	base.bottom_radius = 3.0
	base.height = 0.8
	base.radial_segments = 10
	base.rings = 1
	add_mesh(root, base, stone, Vector3(0, 0.4, 0))
	var rim := TorusMesh.new()
	rim.inner_radius = 2.3
	rim.outer_radius = 2.9
	rim.rings = 10
	rim.ring_segments = 4
	add_mesh(root, rim, stone, Vector3(0, 0.85, 0))
	var water := CylinderMesh.new()
	water.top_radius = 2.4
	water.bottom_radius = 2.4
	water.height = 0.05
	water.radial_segments = 10
	water.rings = 1
	var surface := add_mesh(root, water, water_m, Vector3(0, 0.84, 0))
	if Quality.tier != Quality.Tier.LOW:
		var pool := ShaderMaterial.new()
		pool.shader = preload("res://scripts/world/fountain.gdshader")
		surface.material_override = pool
		var spray := CPUParticles3D.new()
		spray.name = "Cascade"
		spray.position.y = 2.64
		spray.amount = 144 if Quality.tier == Quality.Tier.HIGH else 80
		spray.lifetime = 0.68
		spray.preprocess = 0.7
		spray.gravity = Vector3(0,-9.8,0)
		spray.spread = 0.0
		spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_DIRECTED_POINTS
		var points := PackedVector3Array()
		var dirs := PackedVector3Array()
		for i in 8:
			var radial := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0)
			points.append(radial * 1.02)
			dirs.append(radial)
		spray.emission_points = points
		spray.emission_normals = dirs
		spray.direction = Vector3.BACK
		spray.initial_velocity_min = 1.39
		spray.initial_velocity_max = 1.55
		spray.visibility_range_end = 27.0
		spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var drop := SphereMesh.new()
		drop.radius = 0.048
		drop.height = 0.16
		drop.radial_segments = 5
		drop.rings = 2
		drop.material = mat(Color("76d8f4"), "", 0.14)
		spray.mesh = drop
		root.add_child(spray)
	var pillar := CylinderMesh.new()
	pillar.top_radius = 0.3
	pillar.bottom_radius = 0.45
	pillar.height = 1.8
	pillar.radial_segments = 8
	pillar.rings = 1
	add_mesh(root, pillar, stone, Vector3(0, 1.7, 0))
	var bowl := CylinderMesh.new()
	bowl.top_radius = 1.1
	bowl.bottom_radius = 0.3
	bowl.height = 0.45
	bowl.radial_segments = 10
	bowl.rings = 1
	add_mesh(root, bowl, stone, Vector3(0, 2.4, 0))
	var top := SphereMesh.new()
	top.radius = 0.4
	top.height = 0.8
	top.radial_segments = 8
	top.rings = 4
	add_mesh(root, top, water_m, Vector3(0, 2.75, 0))
	add_cylinder_collider(root, 3.0, 1.4, Vector3(0, 0.7, 0))
	return root


# ---------------------------------------------------------------- wooden pier (runs along local +Z from origin)

static func make_pier(length: float, width: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Pier"
	var wood := mat(Color(0.74, 0.52, 0.32), "wood")
	var dark := mat(Color(0.5, 0.34, 0.2), "wood")
	add_box(root, Vector3(width, 0.2, length), wood, Vector3(0, 0, length * 0.5))
	var planks := maxi(int(length / 1.2), 1)
	for i in planks:
		add_box(root, Vector3(width + 0.1, 0.04, 0.08), dark, Vector3(0, 0.11, (i + 0.5) * length / planks))
	var pairs := int(length / 3.0) + 1
	for i in pairs:
		var z := i * length / maxf(pairs - 1, 1)
		for sx in [-1.0, 1.0]:
			add_box(root, Vector3(0.22, 3.2, 0.22), dark, Vector3(sx * (width * 0.5 - 0.1), -1.3, z))
	add_box_collider(root, Vector3(width, 0.2, length), Vector3(0, 0, length * 0.5))
	return root


# ---------------------------------------------------------------- crop field (rows along X, flat at local y=0)

static func make_crop_field(w: float, d: float, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "CropField"
	var soil := mat(Color(0.5, 0.33, 0.2), "path")
	var rows := maxi(int(d / 1.4), 1)
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	var palette: Array[Color] = [Color(0.3, 0.75, 0.3), Color(1.0, 0.6, 0.2), Color(0.45, 0.8, 0.3), Color(0.9, 0.3, 0.3)]
	var pal := palette[rng.randi_range(0, 3)]
	for r in rows:
		var z := -d * 0.5 + (r + 0.5) * d / rows
		add_box(root, Vector3(w, 0.25, 0.8), soil, Vector3(0, 0.1, z))
		var cnt := int(w / 0.9)
		for k in cnt:
			var x := -w * 0.5 + (k + 0.5) * w / cnt
			var s := rng.randf_range(0.8, 1.2)
			xf.append(Transform3D(Basis.from_scale(Vector3(0.28 * s, 0.3 * s, 0.28 * s)), Vector3(x, 0.4, z)))
			cols.append(pal.lerp(Color(0.35, 0.8, 0.3), rng.randf_range(0.0, 0.5)))
	var sph := SphereMesh.new()
	sph.radius = 1.0
	sph.height = 2.0
	sph.radial_segments = 6
	sph.rings = 3
	root.add_child(make_multimesh(sph, mat(Color.WHITE, "", 0.9, true), xf, cols))
	return root


# ---------------------------------------------------------------- hay bale

static func make_hay() -> Node3D:
	var root := Node3D.new()
	root.name = "Hay"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.8
	cyl.bottom_radius = 0.8
	cyl.height = 1.4
	cyl.radial_segments = 10
	cyl.rings = 1
	add_mesh(root, cyl, mat(Color(0.95, 0.8, 0.35)), Vector3(0, 0.8, 0), Vector3(0, 0, 90))
	add_box_collider(root, Vector3(1.4, 1.5, 1.6), Vector3(0, 0.75, 0))
	return root
