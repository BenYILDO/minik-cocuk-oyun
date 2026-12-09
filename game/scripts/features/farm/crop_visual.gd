extends RefCounted
## Builds primitive-mesh crop models. Returns {root: Node3D, fruit: Node3D}; the fruit
## group is shown from stage 2 on. The whole root is scaled per growth stage.

const Props := preload("res://scripts/world/props.gd")
const STAGE_SCALE: Array = [0.3, 0.55, 0.8, 1.0]

static var _meshes: Dictionary = {}

const GREEN := Color(0.3, 0.7, 0.25)
const DGREEN := Color(0.2, 0.55, 0.22)


static func _sphere_mesh(r: float) -> SphereMesh:
	var k := "s%s" % r
	if not _meshes.has(k):
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2.0
		m.radial_segments = 10
		m.rings = 6
		_meshes[k] = m
	return _meshes[k] as SphereMesh


static func _cyl_mesh(top: float, bottom: float, h: float) -> CylinderMesh:
	var k := "c%s|%s|%s" % [top, bottom, h]
	if not _meshes.has(k):
		var m := CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = bottom
		m.height = h
		m.radial_segments = 8
		m.rings = 1
		_meshes[k] = m
	return _meshes[k] as CylinderMesh


static func _sph(parent: Node3D, r: float, col: Color, pos: Vector3, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := Props.add_mesh(parent, _sphere_mesh(r), Props.mat(col), pos)
	mi.scale = sc
	return mi


static func _cyl(parent: Node3D, top: float, bottom: float, h: float, col: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return Props.add_mesh(parent, _cyl_mesh(top, bottom, h), Props.mat(col), pos, rot)


static func build(crop: String) -> Dictionary:
	var root := Node3D.new()
	var fruit := Node3D.new()
	root.add_child(fruit)
	match crop:
		"carrot": _carrot(root, fruit)
		"tomato": _tomato(root, fruit)
		"corn": _corn(root, fruit)
		"strawberry": _strawberry(root, fruit)
		"pumpkin": _pumpkin(root, fruit)
		"watermelon": _watermelon(root, fruit)
		_: _sph(root, 0.2, GREEN, Vector3(0, 0.2, 0))
	return {"root": root, "fruit": fruit}


static func _carrot(root: Node3D, fruit: Node3D) -> void:
	for p in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
		var pv := p as Vector2
		for k in 4:
			var pivot := Node3D.new()
			pivot.position = Vector3(pv.x, 0.0, pv.y)
			pivot.rotation_degrees.y = k * 90.0 + 20.0
			root.add_child(pivot)
			var leaf := Props.add_box(pivot, Vector3(0.07, 0.42, 0.025), Props.mat(GREEN if k % 2 == 0 else DGREEN),
				Vector3(0.05, 0.22, 0), Vector3(0, 0, -22))
			leaf.name = "Leaf"
		_cyl(fruit, 0.13, 0.0, 0.3, Color(0.95, 0.5, 0.12), Vector3(pv.x, 0.02, pv.y))


static func _tomato(root: Node3D, fruit: Node3D) -> void:
	for sx in [-0.5, 0.5]:
		var x := float(sx)
		_cyl(root, 0.02, 0.02, 1.1, Color(0.6, 0.45, 0.25), Vector3(x, 0.55, 0))
		for i in 3:
			_sph(root, 0.2, GREEN if i % 2 == 0 else DGREEN, Vector3(x + (0.1 if i % 2 == 0 else -0.1), 0.3 + i * 0.28, 0), Vector3(1, 0.8, 1))
		for fp in [Vector3(0.2, 0.35, 0.1), Vector3(-0.2, 0.6, -0.1), Vector3(0.15, 0.85, 0.12), Vector3(-0.15, 0.3, 0.15)]:
			_sph(fruit, 0.12, Color(0.9, 0.2, 0.15), Vector3(x, 0, 0) + (fp as Vector3))


static func _corn(root: Node3D, fruit: Node3D) -> void:
	for p in [Vector2(-0.55, 0.35), Vector2(0.55, 0.35), Vector2(0.0, -0.45)]:
		var pv := p as Vector2
		_cyl(root, 0.05, 0.08, 1.5, GREEN, Vector3(pv.x, 0.75, pv.y))
		for i in 3:
			var pivot := Node3D.new()
			pivot.position = Vector3(pv.x, 0.45 + i * 0.3, pv.y)
			pivot.rotation_degrees.y = i * 120.0 + pv.x * 40.0
			root.add_child(pivot)
			Props.add_box(pivot, Vector3(0.5, 0.03, 0.12), Props.mat(DGREEN), Vector3(0.25, 0.05, 0), Vector3(0, 0, -20))
		var cob := _cyl(fruit, 0.07, 0.09, 0.4, Color(0.98, 0.85, 0.2), Vector3(pv.x + 0.1, 0.9, pv.y), Vector3(0, 0, -12))
		cob.name = "Cob"


static func _strawberry(root: Node3D, fruit: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for p in [Vector2(-0.5, -0.4), Vector2(0.5, -0.3), Vector2(0.0, 0.5)]:
		var pv := p as Vector2
		_sph(root, 0.3, GREEN, Vector3(pv.x, 0.12, pv.y), Vector3(1, 0.6, 1))
		_sph(root, 0.2, DGREEN, Vector3(pv.x + 0.12, 0.2, pv.y - 0.08), Vector3(1, 0.6, 1))
		for i in 3:
			var a := rng.randf() * TAU
			_sph(fruit, 0.075, Color(0.95, 0.2, 0.3), Vector3(pv.x + cos(a) * 0.28, 0.14, pv.y + sin(a) * 0.28), Vector3(1, 1.2, 1))


static func _pumpkin(root: Node3D, fruit: Node3D) -> void:
	_cyl(root, 0.03, 0.03, 1.2, GREEN, Vector3(0, 0.06, -0.1), Vector3(0, 0, 90))
	for lp in [Vector3(-0.5, 0.25, -0.3), Vector3(0.5, 0.25, 0.3), Vector3(-0.2, 0.3, 0.5)]:
		_sph(root, 0.25, DGREEN, lp as Vector3, Vector3(1, 0.2, 1))
	_sph(fruit, 0.4, Color(0.95, 0.55, 0.1), Vector3(0.15, 0.3, 0.1), Vector3(1.1, 0.78, 1.1))
	_cyl(fruit, 0.04, 0.05, 0.14, Color(0.3, 0.5, 0.2), Vector3(0.15, 0.62, 0.1))


static func _watermelon(root: Node3D, fruit: Node3D) -> void:
	_cyl(root, 0.03, 0.03, 1.3, GREEN, Vector3(0, 0.06, -0.3), Vector3(0, 0, 90))
	for lp in [Vector3(-0.6, 0.25, -0.35), Vector3(0.6, 0.25, 0.4), Vector3(-0.3, 0.3, 0.55)]:
		_sph(root, 0.25, DGREEN, lp as Vector3, Vector3(1, 0.2, 1))
	var melon := Node3D.new()
	melon.position = Vector3(0.1, 0.36, 0.1)
	melon.scale = Vector3(1.25, 0.9, 1.0)
	fruit.add_child(melon)
	_sph(melon, 0.4, Color(0.2, 0.55, 0.25), Vector3.ZERO)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.36
	tm.outer_radius = 0.43
	tm.rings = 12
	tm.ring_segments = 6
	for k in 3:
		Props.add_mesh(melon, tm, Props.mat(Color(0.1, 0.4, 0.15)), Vector3.ZERO, Vector3(90, k * 60.0, 0))
