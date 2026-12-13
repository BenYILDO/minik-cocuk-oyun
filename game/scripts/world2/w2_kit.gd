extends RefCounted
## Tiny "merge" kit for island 2 north buildings: boxes / balls / cylinders / cones / prisms with
## vertex colours, merged into ONE ArrayMesh per structure (one draw call).
## const Kit := preload("res://scripts/world2/w2_kit.gd")

static var _prim: Dictionary = {}


static func _prim_mesh(kind: String) -> Mesh:
	if _prim.has(kind):
		return _prim[kind]
	var m: Mesh
	match kind:
		"box":
			var b := BoxMesh.new()
			b.size = Vector3.ONE
			m = b
		"ball":
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 7
			s.rings = 4
			m = s
		"cyl":
			var c := CylinderMesh.new()
			c.top_radius = 0.5
			c.bottom_radius = 0.5
			c.height = 1.0
			c.radial_segments = 7
			c.rings = 1
			m = c
		"cone":
			var k := CylinderMesh.new()
			k.top_radius = 0.0
			k.bottom_radius = 0.5
			k.height = 1.0
			k.radial_segments = 6
			k.rings = 1
			m = k
		_:
			var p := PrismMesh.new()
			p.size = Vector3.ONE
			m = p
	_prim[kind] = m
	return m


## One primitive: kind = box | ball | cyl | cone | prism; size = full extent (cyl/cone: x,z = diameter).
static func part(kind: String, size: Vector3, pos: Vector3, col: Color, rot_deg: Vector3 = Vector3.ZERO) -> Dictionary:
	var b := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	return {"kind": kind, "xf": Transform3D(b.scaled_local(size), pos), "col": col}


## Moves local parts into world space (yaw about Y, then translate).
static func place(parts: Array, pos: Vector3, yaw: float) -> Array:
	var t := Transform3D(Basis(Vector3.UP, yaw), pos)
	var out: Array = []
	for p in parts:
		out.append({"kind": p["kind"], "xf": t * (p["xf"] as Transform3D), "col": p["col"]})
	return out


static func merge(parts: Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for p in parts:
		var xf: Transform3D = p["xf"]
		var nb := xf.basis.inverse().transposed()
		var arr: Array = _prim_mesh(str(p["kind"])).get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var base := verts.size()
		for i in v.size():
			verts.append(xf * v[i])
			norms.append((nb * n[i]).normalized())
			cols.append(p["col"])
		for i in ix:
			idx.append(base + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func mesh_node(parts: Array, node_name: String, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = merge(parts)
	mi.material_override = mat
	return mi
