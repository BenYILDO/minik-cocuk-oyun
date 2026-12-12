extends RefCounted
## Pırpır, Deniz Nine's seagull (img/karakterler_ref_gemini.jpeg): white low-poly gull, yellow beak, grey
## wing tips, blue knitted scarf, little brown satchel, orange feet. Faces local -Z, ~0.65 m long at scale 1.
## Body = one merged mesh (one surface per colour); the two wings are separate merged meshes so they can flap.
##   const Pirpir := preload("res://scripts/features/story/pirpir_model.gd")
##   var parts := Pirpir.build(node)   # {"root", "wing_l", "wing_r"};  Pirpir.flap(parts, t, speed)

const WHITE := Color(0.97, 0.97, 0.96)
const GREY := Color(0.32, 0.33, 0.36)
const BEAK := Color(1.0, 0.8, 0.15)
const FEET := Color(1.0, 0.55, 0.15)
const SCARF := Color(0.3, 0.5, 0.85)
const BAG := Color(0.72, 0.52, 0.32)
const EYE := Color(0.08, 0.08, 0.1)

static var _mats: Dictionary = {}


static func mat(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	_mats[key] = m
	return m


static func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 8
	s.rings = 4
	return s


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func _cyl(top: float, bottom: float, h: float, seg: int = 6) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _xf(pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Transform3D:
	var b := Basis.from_euler(rot).scaled(scl)
	return Transform3D(b, pos)


## [[Mesh, Transform3D, Color], ...] -> one ArrayMesh with one surface per colour.
static func merge(parts: Array) -> ArrayMesh:
	var by_col: Dictionary = {}
	for p in parts:
		var key := (p[2] as Color).to_html()
		if not by_col.has(key):
			by_col[key] = [p[2], []]
		(by_col[key][1] as Array).append(p)
	var am := ArrayMesh.new()
	for key in by_col:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in by_col[key][1]:
			st.append_from(p[0] as Mesh, 0, p[1] as Transform3D)
		st.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, mat(by_col[key][0]))
	return am


static func build(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "Pirpir"
	parent.add_child(root)
	var body: Array = []
	body.append([_sphere(0.16), _xf(Vector3(0, 0.26, 0.02), Vector3.ZERO, Vector3(0.95, 0.85, 1.55)), WHITE])
	body.append([_sphere(0.115), _xf(Vector3(0, 0.43, -0.2)), WHITE])
	body.append([_cyl(0.0, 0.04, 0.15), _xf(Vector3(0, 0.41, -0.34), Vector3(-PI * 0.5, 0, 0)), BEAK])
	for sx in [-1.0, 1.0]:
		body.append([_sphere(0.022), _xf(Vector3(sx * 0.075, 0.46, -0.27)), EYE])
		body.append([_cyl(0.014, 0.014, 0.14), _xf(Vector3(sx * 0.05, 0.07, 0.02)), FEET])
		body.append([_box(0.06, 0.015, 0.08), _xf(Vector3(sx * 0.05, 0.008, -0.01)), FEET])
	body.append([_box(0.15, 0.035, 0.16), _xf(Vector3(0, 0.29, 0.29), Vector3(0.25, 0, 0)), GREY])
	# knitted scarf: ring around the neck + one hanging end
	var tm := TorusMesh.new()
	tm.inner_radius = 0.075
	tm.outer_radius = 0.115
	tm.rings = 10
	tm.ring_segments = 5
	body.append([tm, _xf(Vector3(0, 0.34, -0.14), Vector3(0.35, 0, 0)), SCARF])
	body.append([_box(0.05, 0.13, 0.025), _xf(Vector3(0.06, 0.26, -0.22), Vector3(0.2, 0, 0.15)), SCARF])
	# satchel + strap
	body.append([_box(0.035, 0.09, 0.1), _xf(Vector3(0.155, 0.2, -0.02)), BAG])
	body.append([_box(0.012, 0.2, 0.02), _xf(Vector3(0.1, 0.3, -0.08), Vector3(0, 0, -0.6)), BAG])
	var bmi := MeshInstance3D.new()
	bmi.name = "Body"
	bmi.mesh = merge(body)
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bmi)
	var wings: Array = []
	for sx in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.name = "WingL" if sx < 0 else "WingR"
		pivot.position = Vector3(sx * 0.12, 0.31, 0.0)
		root.add_child(pivot)
		var wm := MeshInstance3D.new()
		wm.mesh = merge([
			[_box(0.3, 0.028, 0.2), _xf(Vector3(sx * 0.15, 0, 0.03)), WHITE],
			[_box(0.13, 0.03, 0.15), _xf(Vector3(sx * 0.33, 0, 0.07)), GREY],
		])
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(wm)
		wings.append(pivot)
	return {"root": root, "wing_l": wings[0], "wing_r": wings[1]}


## Wing flap: speed 0 = folded (sitting), 1 = flying.
static func flap(parts: Dictionary, t: float, speed: float) -> void:
	var a := sin(t * 13.0) * 0.75 * speed + (1.0 - speed) * -0.15
	(parts["wing_l"] as Node3D).rotation.z = -a
	(parts["wing_r"] as Node3D).rotation.z = a
