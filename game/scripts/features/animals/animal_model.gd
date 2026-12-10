extends RefCounted
## Low-poly meshes for the farm animals, product bubbles, hearts, barn, fence, trough.
## Everything is merged into a few vertex-coloured ArrayMeshes (one draw call per mesh) and cached.
## Animal local space: faces +Z, feet at y = 0. Returned dict per type:
##   {body, head, tail: ArrayMesh, head_pos, tail_pos: Vector3, bubble_y: float, ear: float}

static var _cache: Dictionary = {}
static var _prim: Dictionary = {}


# ---------------------------------------------------------------- merge helpers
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
			s.radial_segments = 8
			s.rings = 5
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
		"prism":
			var p := PrismMesh.new()
			p.size = Vector3.ONE
			m = p
	_prim[kind] = m
	return m


## One primitive: kind = box | ball | cyl | cone | prism; size is the full extent (cyl/cone: x,z = diameter).
static func part(kind: String, size: Vector3, pos: Vector3, col: Color, rot_deg: Vector3 = Vector3.ZERO) -> Dictionary:
	var b := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	return {"kind": kind, "xf": Transform3D(b.scaled_local(size), pos), "col": col}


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


# ---------------------------------------------------------------- animals
static func get_model(type: String) -> Dictionary:
	if _cache.has(type):
		return _cache[type]
	var d: Dictionary
	match type:
		"chicken":
			d = _chicken()
		"sheep":
			d = _sheep()
		_:
			d = _cow()
	_cache[type] = d
	return d


static func _chicken() -> Dictionary:
	var white := Color(1.0, 0.97, 0.9)
	var cream := Color(0.96, 0.88, 0.72)
	var orange := Color(1.0, 0.6, 0.15)
	var red := Color(0.9, 0.18, 0.18)
	var body: Array = [
		part("ball", Vector3(0.36, 0.34, 0.46), Vector3(0, 0.3, 0), white),
		part("ball", Vector3(0.16, 0.26, 0.18), Vector3(0, 0.42, 0.16), white),
		part("ball", Vector3(0.07, 0.2, 0.3), Vector3(0.18, 0.31, -0.01), cream, Vector3(0, 0, -8)),
		part("ball", Vector3(0.07, 0.2, 0.3), Vector3(-0.18, 0.31, -0.01), cream, Vector3(0, 0, 8)),
		part("cyl", Vector3(0.035, 0.16, 0.035), Vector3(0.07, 0.08, 0.02), orange),
		part("cyl", Vector3(0.035, 0.16, 0.035), Vector3(-0.07, 0.08, 0.02), orange),
		part("box", Vector3(0.08, 0.02, 0.11), Vector3(0.07, 0.012, 0.05), orange),
		part("box", Vector3(0.08, 0.02, 0.11), Vector3(-0.07, 0.012, 0.05), orange),
	]
	var head: Array = [
		part("ball", Vector3(0.2, 0.2, 0.21), Vector3(0, 0.0, 0.0), white),
		part("cone", Vector3(0.075, 0.1, 0.075), Vector3(0, -0.01, 0.14), orange, Vector3(90, 0, 0)),
		part("ball", Vector3(0.05, 0.08, 0.11), Vector3(0, 0.12, 0.0), red),
		part("ball", Vector3(0.045, 0.06, 0.045), Vector3(0, -0.09, 0.1), red),
		part("ball", Vector3(0.04, 0.04, 0.04), Vector3(0.088, 0.02, 0.06), Color(0.1, 0.1, 0.12)),
		part("ball", Vector3(0.04, 0.04, 0.04), Vector3(-0.088, 0.02, 0.06), Color(0.1, 0.1, 0.12)),
	]
	var tail: Array = [
		part("ball", Vector3(0.1, 0.24, 0.12), Vector3(0, 0.1, -0.04), cream, Vector3(-25, 0, 0)),
		part("ball", Vector3(0.08, 0.2, 0.1), Vector3(0.06, 0.08, -0.03), white, Vector3(-20, 0, -15)),
		part("ball", Vector3(0.08, 0.2, 0.1), Vector3(-0.06, 0.08, -0.03), white, Vector3(-20, 0, 15)),
	]
	return {"body": merge(body), "head": merge(head), "tail": merge(tail), "head_pos": Vector3(0, 0.52, 0.17),
		"tail_pos": Vector3(0, 0.3, -0.2), "bubble_y": 0.95, "radius": 0.9}


static func _sheep() -> Dictionary:
	var wool := Color(0.97, 0.95, 0.9)
	var wool2 := Color(0.93, 0.9, 0.84)
	var dark := Color(0.34, 0.31, 0.32)
	var body: Array = [
		part("ball", Vector3(0.7, 0.6, 0.8), Vector3(0, 0.62, 0), wool),
		part("ball", Vector3(0.4, 0.36, 0.42), Vector3(0.23, 0.82, 0.05), wool2),
		part("ball", Vector3(0.4, 0.36, 0.42), Vector3(-0.23, 0.82, 0.05), wool2),
		part("ball", Vector3(0.42, 0.34, 0.4), Vector3(0, 0.86, -0.22), wool),
		part("ball", Vector3(0.38, 0.34, 0.36), Vector3(0.2, 0.62, 0.3), wool),
		part("ball", Vector3(0.38, 0.34, 0.36), Vector3(-0.2, 0.62, 0.3), wool),
		part("ball", Vector3(0.4, 0.36, 0.4), Vector3(0.2, 0.5, -0.3), wool2),
		part("ball", Vector3(0.4, 0.36, 0.4), Vector3(-0.2, 0.5, -0.3), wool2),
		part("cyl", Vector3(0.1, 0.36, 0.1), Vector3(0.18, 0.18, 0.24), dark),
		part("cyl", Vector3(0.1, 0.36, 0.1), Vector3(-0.18, 0.18, 0.24), dark),
		part("cyl", Vector3(0.1, 0.36, 0.1), Vector3(0.18, 0.18, -0.24), dark),
		part("cyl", Vector3(0.1, 0.36, 0.1), Vector3(-0.18, 0.18, -0.24), dark),
	]
	var head: Array = [
		part("ball", Vector3(0.28, 0.3, 0.34), Vector3(0, -0.04, 0.1), dark),
		part("ball", Vector3(0.28, 0.16, 0.24), Vector3(0, 0.12, 0.0), wool),
		part("ball", Vector3(0.14, 0.07, 0.09), Vector3(0.17, 0.0, 0.0), dark, Vector3(0, 0, -25)),
		part("ball", Vector3(0.14, 0.07, 0.09), Vector3(-0.17, 0.0, 0.0), dark, Vector3(0, 0, 25)),
		part("ball", Vector3(0.055, 0.055, 0.05), Vector3(0.09, 0.02, 0.24), Color(0.98, 0.98, 0.95)),
		part("ball", Vector3(0.055, 0.055, 0.05), Vector3(-0.09, 0.02, 0.24), Color(0.98, 0.98, 0.95)),
		part("ball", Vector3(0.03, 0.03, 0.03), Vector3(0.09, 0.02, 0.265), Color(0.05, 0.05, 0.08)),
		part("ball", Vector3(0.03, 0.03, 0.03), Vector3(-0.09, 0.02, 0.265), Color(0.05, 0.05, 0.08)),
		part("ball", Vector3(0.1, 0.07, 0.06), Vector3(0, -0.07, 0.26), Color(0.95, 0.65, 0.7)),
	]
	var tail: Array = [part("ball", Vector3(0.16, 0.16, 0.16), Vector3(0, 0, -0.04), wool)]
	return {"body": merge(body), "head": merge(head), "tail": merge(tail), "head_pos": Vector3(0, 0.78, 0.4),
		"tail_pos": Vector3(0, 0.62, -0.42), "bubble_y": 1.55, "radius": 1.2}


static func _cow() -> Dictionary:
	var white := Color(0.97, 0.96, 0.94)
	var dark := Color(0.22, 0.17, 0.16)
	var pink := Color(1.0, 0.72, 0.75)
	var body: Array = [
		part("ball", Vector3(0.9, 0.82, 1.5), Vector3(0, 1.0, 0), white),
		part("ball", Vector3(0.14, 0.42, 0.5), Vector3(-0.42, 1.08, 0.18), dark),
		part("ball", Vector3(0.14, 0.3, 0.36), Vector3(-0.4, 0.86, -0.4), dark),
		part("ball", Vector3(0.14, 0.46, 0.5), Vector3(0.42, 1.1, -0.28), dark),
		part("ball", Vector3(0.14, 0.3, 0.3), Vector3(0.4, 0.86, 0.36), dark),
		part("ball", Vector3(0.4, 0.12, 0.42), Vector3(0.05, 1.4, 0.1), dark),
		part("ball", Vector3(0.44, 0.5, 0.5), Vector3(0, 1.15, 0.6), white),
		part("ball", Vector3(0.3, 0.2, 0.3), Vector3(0, 0.6, -0.42), pink),
		part("box", Vector3(0.17, 0.56, 0.17), Vector3(0.27, 0.28, 0.5), white),
		part("box", Vector3(0.17, 0.56, 0.17), Vector3(-0.27, 0.28, 0.5), white),
		part("box", Vector3(0.17, 0.56, 0.17), Vector3(0.27, 0.28, -0.5), white),
		part("box", Vector3(0.17, 0.56, 0.17), Vector3(-0.27, 0.28, -0.5), white),
		part("box", Vector3(0.19, 0.1, 0.19), Vector3(0.27, 0.05, 0.5), dark),
		part("box", Vector3(0.19, 0.1, 0.19), Vector3(-0.27, 0.05, 0.5), dark),
		part("box", Vector3(0.19, 0.1, 0.19), Vector3(0.27, 0.05, -0.5), dark),
		part("box", Vector3(0.19, 0.1, 0.19), Vector3(-0.27, 0.05, -0.5), dark),
	]
	var head: Array = [
		part("ball", Vector3(0.44, 0.42, 0.5), Vector3(0, -0.02, 0.2), white),
		part("ball", Vector3(0.36, 0.26, 0.22), Vector3(0, -0.12, 0.46), pink),
		part("ball", Vector3(0.06, 0.06, 0.05), Vector3(0.18, 0.04, 0.38), Color(0.08, 0.08, 0.1)),
		part("ball", Vector3(0.06, 0.06, 0.05), Vector3(-0.18, 0.04, 0.38), Color(0.08, 0.08, 0.1)),
		part("ball", Vector3(0.05, 0.04, 0.04), Vector3(0.07, -0.14, 0.56), dark),
		part("ball", Vector3(0.05, 0.04, 0.04), Vector3(-0.07, -0.14, 0.56), dark),
		part("cone", Vector3(0.08, 0.2, 0.08), Vector3(0.17, 0.24, 0.12), Color(0.98, 0.9, 0.7), Vector3(0, 0, -30)),
		part("cone", Vector3(0.08, 0.2, 0.08), Vector3(-0.17, 0.24, 0.12), Color(0.98, 0.9, 0.7), Vector3(0, 0, 30)),
		part("ball", Vector3(0.22, 0.09, 0.14), Vector3(0.28, 0.08, 0.12), dark, Vector3(0, 0, -15)),
		part("ball", Vector3(0.22, 0.09, 0.14), Vector3(-0.28, 0.08, 0.12), dark, Vector3(0, 0, 15)),
	]
	var tail: Array = [
		part("cyl", Vector3(0.06, 0.7, 0.06), Vector3(0, -0.34, -0.03), white),
		part("ball", Vector3(0.14, 0.2, 0.14), Vector3(0, -0.74, -0.03), dark),
	]
	return {"body": merge(body), "head": merge(head), "tail": merge(tail), "head_pos": Vector3(0, 1.15, 0.7),
		"tail_pos": Vector3(0, 1.3, -0.74), "bubble_y": 2.05, "radius": 1.6}


# ---------------------------------------------------------------- product bubbles / hearts
static func product_mesh(product: String) -> ArrayMesh:
	var key := "prod_" + product
	if _cache.has(key):
		return _cache[key]
	var parts: Array = []
	match product:
		"egg":
			parts = [part("ball", Vector3(0.2, 0.27, 0.2), Vector3.ZERO, Color(1.0, 0.94, 0.8))]
		"milk":
			parts = [part("cyl", Vector3(0.18, 0.26, 0.18), Vector3.ZERO, Color(0.95, 0.97, 1.0)),
				part("cyl", Vector3(0.1, 0.08, 0.1), Vector3(0, 0.16, 0), Color(0.95, 0.97, 1.0)),
				part("cyl", Vector3(0.115, 0.05, 0.115), Vector3(0, 0.22, 0), Color(0.3, 0.55, 0.95))]
		_:
			parts = [part("ball", Vector3(0.28, 0.2, 0.26), Vector3.ZERO, Color(1.0, 0.9, 0.95)),
				part("ball", Vector3(0.18, 0.15, 0.18), Vector3(0.09, 0.09, 0.02), Color(0.98, 0.84, 0.92)),
				part("ball", Vector3(0.16, 0.14, 0.16), Vector3(-0.08, 0.08, -0.03), Color(1.0, 0.95, 0.98))]
	var m := merge(parts)
	_cache[key] = m
	return m


static func heart_mesh() -> ArrayMesh:
	if _cache.has("heart"):
		return _cache["heart"]
	var c := Color.WHITE
	var m := merge([
		part("ball", Vector3(0.17, 0.17, 0.09), Vector3(0.062, 0.035, 0), c),
		part("ball", Vector3(0.17, 0.17, 0.09), Vector3(-0.062, 0.035, 0), c),
		part("cone", Vector3(0.2, 0.17, 0.09), Vector3(0, -0.06, 0), c, Vector3(0, 0, 180)),
	])
	_cache["heart"] = m
	return m


static func feed_mesh() -> ArrayMesh:
	if _cache.has("feed"):
		return _cache["feed"]
	var m := merge([
		part("box", Vector3(0.24, 0.26, 0.14), Vector3.ZERO, Color(0.82, 0.62, 0.3)),
		part("box", Vector3(0.26, 0.06, 0.16), Vector3(0, 0.15, 0), Color(0.55, 0.38, 0.18)),
		part("ball", Vector3(0.12, 0.08, 0.1), Vector3(0, 0.2, 0), Color(0.55, 0.78, 0.25)),
	])
	_cache["feed"] = m
	return m


# ---------------------------------------------------------------- barn / fence / trough
## Barn centred at the origin, door on +Z. Returns {mesh: ArrayMesh, size: Vector3}.
static func barn_mesh() -> ArrayMesh:
	if _cache.has("barn"):
		return _cache["barn"]
	var red := Color(0.8, 0.24, 0.2)
	var white := Color(0.97, 0.95, 0.9)
	var roof := Color(0.42, 0.26, 0.2)
	var parts: Array = [
		part("box", Vector3(8.5, 0.3, 6.9), Vector3(0, 0.15, 0), Color(0.62, 0.6, 0.58)),
		part("box", Vector3(8.0, 3.6, 6.4), Vector3(0, 2.1, 0), red),
		part("prism", Vector3(8.8, 2.8, 7.4), Vector3(0, 5.2, 0), roof),
		part("prism", Vector3(7.8, 2.3, 6.55), Vector3(0, 4.95, 0), red),
		# door + white frame and braces
		part("box", Vector3(3.0, 3.0, 0.1), Vector3(0, 1.8, 3.22), white),
		part("box", Vector3(2.6, 2.7, 0.14), Vector3(0, 1.65, 3.25), Color(0.5, 0.3, 0.2)),
		part("box", Vector3(0.14, 3.2, 0.1), Vector3(0, 1.65, 3.33), white, Vector3(0, 0, 41)),
		part("box", Vector3(0.14, 3.2, 0.1), Vector3(0, 1.65, 3.33), white, Vector3(0, 0, -41)),
		part("box", Vector3(0.14, 2.7, 0.1), Vector3(0, 1.65, 3.33), white),
		# hay loft window
		part("box", Vector3(1.5, 1.3, 0.1), Vector3(0, 4.5, 3.3), white),
		part("box", Vector3(1.2, 1.0, 0.14), Vector3(0, 4.5, 3.32), Color(0.35, 0.22, 0.15)),
		part("box", Vector3(0.9, 0.4, 0.14), Vector3(0.1, 4.28, 3.4), Color(0.95, 0.8, 0.3)),
		# side windows
		part("box", Vector3(0.1, 0.9, 1.1), Vector3(4.03, 2.3, 0.0), white),
		part("box", Vector3(0.12, 0.7, 0.9), Vector3(4.04, 2.3, 0.0), Color(0.55, 0.8, 0.95)),
		part("box", Vector3(0.1, 0.9, 1.1), Vector3(-4.03, 2.3, 0.0), white),
		part("box", Vector3(0.12, 0.7, 0.9), Vector3(-4.04, 2.3, 0.0), Color(0.55, 0.8, 0.95)),
		# corner trims
		part("box", Vector3(0.25, 3.6, 0.25), Vector3(4.0, 2.1, 3.2), white),
		part("box", Vector3(0.25, 3.6, 0.25), Vector3(-4.0, 2.1, 3.2), white),
		# haystack beside the barn
		part("box", Vector3(1.2, 0.8, 0.9), Vector3(5.2, 0.4, 2.2), Color(0.95, 0.8, 0.3)),
		part("box", Vector3(1.0, 0.7, 0.9), Vector3(5.3, 1.15, 2.2), Color(0.9, 0.74, 0.26)),
	]
	var m := merge(parts)
	_cache["barn"] = m
	return m


## Wooden post-and-rail fence along `segs` ([[Vector3 a, Vector3 b], ...] in the parent's space, y = ground).
static func fence_mesh(segs: Array) -> ArrayMesh:
	var wood := Color(0.78, 0.6, 0.38)
	var rail := Color(0.9, 0.78, 0.55)
	var parts: Array = []
	for s in segs:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var len := Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
		var n := maxi(int(round(len / 1.8)), 1)
		var yaw := atan2(-(b.z - a.z), b.x - a.x)
		var yd := rad_to_deg(yaw)
		for i in n + 1:
			var p := a.lerp(b, float(i) / float(n))
			parts.append(part("box", Vector3(0.18, 1.1, 0.18), Vector3(p.x, p.y + 0.55, p.z), wood))
		var mid := (a + b) * 0.5
		for ry in [0.45, 0.85]:
			parts.append(part("box", Vector3(len, 0.09, 0.07), Vector3(mid.x, mid.y + ry, mid.z), rail, Vector3(0, yd, 0)))
	return merge(parts)


static func trough_mesh() -> ArrayMesh:
	if _cache.has("trough"):
		return _cache["trough"]
	var wood := Color(0.62, 0.42, 0.24)
	var parts: Array = [
		part("box", Vector3(2.4, 0.1, 0.8), Vector3(0, 0.45, 0), wood),
		part("box", Vector3(2.4, 0.35, 0.08), Vector3(0, 0.62, 0.36), wood),
		part("box", Vector3(2.4, 0.35, 0.08), Vector3(0, 0.62, -0.36), wood),
		part("box", Vector3(0.08, 0.35, 0.8), Vector3(1.16, 0.62, 0), wood),
		part("box", Vector3(0.08, 0.35, 0.8), Vector3(-1.16, 0.62, 0), wood),
		part("box", Vector3(0.12, 0.45, 0.12), Vector3(1.0, 0.22, 0.28), wood),
		part("box", Vector3(0.12, 0.45, 0.12), Vector3(-1.0, 0.22, 0.28), wood),
		part("box", Vector3(0.12, 0.45, 0.12), Vector3(1.0, 0.22, -0.28), wood),
		part("box", Vector3(0.12, 0.45, 0.12), Vector3(-1.0, 0.22, -0.28), wood),
		part("box", Vector3(2.2, 0.16, 0.6), Vector3(0, 0.62, 0), Color(0.95, 0.8, 0.3)),
		part("ball", Vector3(1.0, 0.25, 0.5), Vector3(-0.4, 0.7, 0), Color(0.55, 0.78, 0.25)),
	]
	var m := merge(parts)
	_cache["trough"] = m
	return m


## Construction-site markers for the unbought barn plot: 4 stakes, planks and a bucket.
static func site_mesh(half: Vector2) -> ArrayMesh:
	var wood := Color(0.62, 0.42, 0.24)
	var rope := Color(0.95, 0.85, 0.3)
	var parts: Array = []
	var corners := [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]
	for i in 4:
		var c: Vector2 = corners[i]
		var d: Vector2 = corners[(i + 1) % 4]
		parts.append(part("box", Vector3(0.14, 1.0, 0.14), Vector3(c.x, 0.5, c.y), wood))
		var mid := (c + d) * 0.5
		var len := c.distance_to(d)
		var yaw := rad_to_deg(atan2(-(d.y - c.y), d.x - c.x))
		parts.append(part("box", Vector3(len, 0.05, 0.05), Vector3(mid.x, 0.18, mid.y), rope, Vector3(0, yaw, 0)))
	for k in 4:
		parts.append(part("box", Vector3(1.6, 0.1, 0.3), Vector3(-1.2, 0.05 + k * 0.1, 0.2 * (k % 2) - 0.6), wood, Vector3(0, 8 * (k % 2) - 4, 0)))
	parts.append(part("box", Vector3(0.9, 0.9, 0.9), Vector3(1.3, 0.45, -0.5), Color(0.8, 0.65, 0.35)))
	return merge(parts)
