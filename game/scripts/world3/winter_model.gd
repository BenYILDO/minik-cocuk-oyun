extends RefCounted
## Low-poly, vertex-coloured building shells for Ada 3 "Kartopu Adası". Every building is a list of primitive
## parts (box / ball / cyl / cone / prism) that the world merges into ONE ArrayMesh per region (one draw call),
## same idea as animal_model.gd / harbor_model.gd. Warm windows, ornaments and lamps go to a separate "glow"
## list (merged into one emissive mesh for the whole island).
## Local space of every recipe: ground at y = 0, front (door) faces +Z.

static var _prim: Dictionary = {}

const SNOW := Color(0.96, 0.98, 1.0)
const SNOW_SH := Color(0.84, 0.9, 0.98)
const WOOD := Color(0.62, 0.4, 0.24)
const WOOD_D := Color(0.42, 0.27, 0.16)
const STONE := Color(0.68, 0.7, 0.76)
const PINE := Color(0.18, 0.5, 0.36)
const PINE_D := Color(0.12, 0.4, 0.3)
const RED := Color(0.9, 0.25, 0.25)
const WHITE := Color(1, 1, 1)
const GLASS := Color(0.72, 0.9, 0.96)
const WARM := Color(1.0, 0.82, 0.4)
const ICE := Color(0.7, 0.88, 0.98)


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
		"lowball":
			var s2 := SphereMesh.new()
			s2.radius = 0.5
			s2.height = 1.0
			s2.radial_segments = 6
			s2.rings = 3
			m = s2
		"cyl":
			var c := CylinderMesh.new()
			c.top_radius = 0.5
			c.bottom_radius = 0.5
			c.height = 1.0
			c.radial_segments = 8
			c.rings = 0
			m = c
		"cyl12":
			var c2 := CylinderMesh.new()
			c2.top_radius = 0.5
			c2.bottom_radius = 0.5
			c2.height = 1.0
			c2.radial_segments = 12
			c2.rings = 0
			m = c2
		"taper":
			var t := CylinderMesh.new()
			t.top_radius = 0.4
			t.bottom_radius = 0.5
			t.height = 1.0
			t.radial_segments = 10
			t.rings = 0
			m = t
		"cone":
			var k := CylinderMesh.new()
			k.top_radius = 0.0
			k.bottom_radius = 0.5
			k.height = 1.0
			k.radial_segments = 8
			k.rings = 0
			k.cap_top = false
			m = k
		"pcone":
			# pine tier: 6 sides, no caps (never seen from below)
			var pc := CylinderMesh.new()
			pc.top_radius = 0.0
			pc.bottom_radius = 0.5
			pc.height = 1.0
			pc.radial_segments = 6
			pc.rings = 0
			pc.cap_top = false
			pc.cap_bottom = false
			m = pc
		"ptrunk":
			var pt := CylinderMesh.new()
			pt.top_radius = 0.5
			pt.bottom_radius = 0.5
			pt.height = 1.0
			pt.radial_segments = 5
			pt.rings = 0
			pt.cap_top = false
			pt.cap_bottom = false
			m = pt
		"prism":
			var p := PrismMesh.new()
			p.size = Vector3.ONE
			m = p
	_prim[kind] = m
	return m


## One primitive. size = full extent (cyl/cone: x,z = diameter). rot in degrees.
static func part(kind: String, size: Vector3, pos: Vector3, col: Color, rot_deg: Vector3 = Vector3.ZERO) -> Dictionary:
	var b := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	if kind == "ball" and maxf(size.x, maxf(size.y, size.z)) < 0.55:
		kind = "lowball"   # eyes / buttons / bulbs: nobody sees the extra facets (low-end phones)
	return {"kind": kind, "xf": Transform3D(b.scaled_local(size), pos), "col": col}


## Moves parts by `xf` (place a recipe in the world). Appends to `out`.
static func place(parts: Array, xf: Transform3D, out: Array) -> void:
	for p in parts:
		out.append({"kind": p["kind"], "xf": xf * (p["xf"] as Transform3D), "col": p["col"]})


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
		var c: Color = p["col"]
		for i in v.size():
			verts.append(xf * v[i])
			norms.append((nb * n[i]).normalized())
			cols.append(c)
		for i in ix:
			idx.append(base + i)
	var mesh := ArrayMesh.new()
	if verts.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# ---------------------------------------------------------------- shared bits

## Gable roof (ridge along X) with a snow layer and eaves. w = width (x), d = depth (z), y = wall top.
static func _gable(s: Array, w: float, d: float, y: float, h: float, roof_col: Color) -> void:
	s.append(part("prism", Vector3(d + 0.5, h, w + 0.6), Vector3(0, y + h * 0.5, 0), roof_col, Vector3(0, 90, 0)))
	s.append(part("prism", Vector3(d + 0.7, h * 0.55, w + 0.75), Vector3(0, y + h * 0.78, 0), SNOW, Vector3(0, 90, 0)))
	# icicle-ish snow lip along both eaves
	for sz in [-1.0, 1.0]:
		s.append(part("box", Vector3(w + 0.7, 0.16, 0.34), Vector3(0, y + 0.05, sz * (d * 0.5 + 0.25)), SNOW))


static func _window(g: Array, s: Array, pos: Vector3, size: Vector2, frame: Color) -> void:
	s.append(part("box", Vector3(size.x + 0.2, size.y + 0.2, 0.08), pos - Vector3(0, 0, 0.02), frame))
	g.append(part("box", Vector3(size.x, size.y, 0.08), pos + Vector3(0, 0, 0.03), WARM))
	s.append(part("box", Vector3(0.07, size.y, 0.1), pos + Vector3(0, 0, 0.06), frame))
	s.append(part("box", Vector3(size.x + 0.3, 0.12, 0.25), pos + Vector3(0, -size.y * 0.5 - 0.1, 0.1), SNOW))


static func _awning(s: Array, w: float, y: float, z: float, a: Color, b: Color) -> void:
	var n := int(round(w / 0.7))
	var sw := w / n
	for i in n:
		var x := -w * 0.5 + (i + 0.5) * sw
		s.append(part("box", Vector3(sw + 0.01, 0.08, 1.3), Vector3(x, y, z + 0.55), a if i % 2 == 0 else b, Vector3(22, 0, 0)))
	for i in n:
		var x2 := -w * 0.5 + (i + 0.5) * sw
		s.append(part("cone", Vector3(sw * 0.9, 0.3, 0.1), Vector3(x2, y - 0.4, z + 1.17), a if i % 2 == 0 else b, Vector3(180, 0, 0)))


static func bench(s: Array, pos: Vector3, yaw_deg: float) -> void:
	var p: Array = []
	p.append(part("box", Vector3(1.8, 0.12, 0.5), Vector3(0, 0.5, 0), WOOD))
	p.append(part("box", Vector3(1.8, 0.45, 0.1), Vector3(0, 0.85, -0.22), WOOD, Vector3(-8, 0, 0)))
	p.append(part("box", Vector3(1.85, 0.08, 0.5), Vector3(0, 0.6, 0), SNOW))
	for sx in [-0.75, 0.75]:
		p.append(part("box", Vector3(0.1, 0.5, 0.45), Vector3(sx, 0.25, 0), Color(0.3, 0.32, 0.38)))
	place(p, Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), pos), s)


## Snowy pine (one merged mesh used by the tree MultiMesh). Height ~5.2 at scale 1.
static func pine_parts() -> Array:
	var p: Array = []
	p.append(part("ptrunk", Vector3(0.45, 1.2, 0.45), Vector3(0, 0.6, 0), WOOD_D))
	var tiers := [[2.9, 1.0, 1.7], [2.3, 2.0, 1.6], [1.6, 3.0, 1.5], [0.9, 3.9, 1.2]]
	for t in tiers:
		var dia: float = t[0]
		var y: float = t[1]
		var h: float = t[2]
		p.append(part("pcone", Vector3(dia, h, dia), Vector3(0, y + h * 0.5, 0), PINE))
		# snow cap: smaller white cone sitting on the upper half of the tier
		p.append(part("pcone", Vector3(dia * 0.62, h * 0.55, dia * 0.62), Vector3(0, y + h * 0.74, 0), SNOW))
	return p


# ---------------------------------------------------------------- buildings (front = +Z)

static func cafe(s: Array, g: Array) -> void:
	s.append(part("box", Vector3(7.6, 0.4, 5.6), Vector3(0, 0.2, 0), STONE))
	s.append(part("box", Vector3(7.0, 3.2, 5.0), Vector3(0, 2.0, 0), Color(1.0, 0.86, 0.62)))
	s.append(part("box", Vector3(7.1, 0.35, 5.1), Vector3(0, 0.55, 0), Color(0.75, 0.45, 0.3)))
	# flat roof with a thick snow pillow + parapet
	s.append(part("box", Vector3(7.5, 0.3, 5.5), Vector3(0, 3.75, 0), Color(0.75, 0.45, 0.3)))
	s.append(part("box", Vector3(7.3, 0.4, 5.3), Vector3(0, 4.05, 0), SNOW))
	s.append(part("lowball", Vector3(3.0, 0.7, 2.2), Vector3(-1.6, 4.2, -0.6), SNOW))
	s.append(part("lowball", Vector3(2.6, 0.6, 2.0), Vector3(1.9, 4.18, 0.5), SNOW))
	s.append(part("box", Vector3(0.7, 1.4, 0.7), Vector3(2.4, 4.6, -1.4), STONE))
	s.append(part("box", Vector3(0.85, 0.2, 0.85), Vector3(2.4, 5.35, -1.4), SNOW))
	# sign board with a big cup (no text needed)
	s.append(part("box", Vector3(3.2, 1.1, 0.16), Vector3(0, 4.75, 2.55), Color(0.5, 0.25, 0.15)))
	s.append(part("cyl", Vector3(0.6, 0.62, 0.6), Vector3(-0.2, 4.72, 2.68), WHITE))
	s.append(part("box", Vector3(0.22, 0.34, 0.12), Vector3(0.22, 4.74, 2.68), WHITE))
	g.append(part("box", Vector3(0.5, 0.1, 0.1), Vector3(-0.2, 5.1, 2.7), WARM))
	# door + two big shop windows
	s.append(part("box", Vector3(1.3, 2.2, 0.1), Vector3(0, 1.5, 2.52), Color(0.55, 0.3, 0.2)))
	g.append(part("box", Vector3(0.7, 0.8, 0.06), Vector3(0, 1.95, 2.58), WARM))
	_window(g, s, Vector3(-2.3, 1.9, 2.52), Vector2(1.8, 1.3), Color(0.55, 0.3, 0.2))
	_window(g, s, Vector3(2.3, 1.9, 2.52), Vector2(1.8, 1.3), Color(0.55, 0.3, 0.2))
	_awning(s, 7.0, 3.1, 2.5, RED, WHITE)
	# outdoor table + 2 stools (front left)
	s.append(part("cyl", Vector3(0.12, 0.8, 0.12), Vector3(-3.0, 0.4, 4.2), WOOD_D))
	s.append(part("cyl", Vector3(1.0, 0.08, 1.0), Vector3(-3.0, 0.82, 4.2), WOOD))
	for sx in [-0.9, 0.9]:
		s.append(part("cyl", Vector3(0.45, 0.5, 0.45), Vector3(-3.0 + sx, 0.25, 4.2), RED))
	# menu board
	s.append(part("box", Vector3(0.7, 0.9, 0.08), Vector3(1.6, 0.55, 3.6), Color(0.2, 0.22, 0.25), Vector3(-10, 0, 0)))


static func bakery(s: Array, g: Array) -> void:
	var wall := Color(0.88, 0.74, 0.58)
	s.append(part("box", Vector3(6.6, 0.4, 5.4), Vector3(0, 0.2, 0), STONE))
	s.append(part("box", Vector3(6.0, 3.0, 4.8), Vector3(0, 1.9, 0), wall))
	# timber frame
	for x in [-2.9, -1.0, 1.0, 2.9]:
		s.append(part("box", Vector3(0.2, 3.0, 0.08), Vector3(x, 1.9, 2.42), WOOD_D))
	s.append(part("box", Vector3(6.0, 0.2, 0.08), Vector3(0, 3.3, 2.42), WOOD_D))
	_gable(s, 6.0, 4.8, 3.4, 2.0, Color(0.6, 0.32, 0.22))
	# brick oven + tall chimney on the east side
	var brick := Color(0.72, 0.35, 0.25)
	s.append(part("box", Vector3(1.8, 2.4, 2.2), Vector3(3.7, 1.2, 0.6), brick))
	s.append(part("box", Vector3(1.0, 5.4, 1.0), Vector3(3.7, 3.4, 0.2), brick))
	s.append(part("box", Vector3(1.2, 0.25, 1.2), Vector3(3.7, 6.2, 0.2), SNOW))
	g.append(part("box", Vector3(0.9, 0.7, 0.08), Vector3(3.7, 0.9, 1.72), Color(1.0, 0.55, 0.2)))
	s.append(part("box", Vector3(2.0, 0.2, 2.4), Vector3(3.7, 2.5, 0.6), SNOW))
	s.append(part("box", Vector3(1.2, 2.1, 0.1), Vector3(-1.9, 1.45, 2.47), WOOD_D))
	_window(g, s, Vector3(1.0, 1.9, 2.47), Vector2(2.2, 1.2), WOOD_D)
	_awning(s, 3.6, 3.0, 2.45, Color(1.0, 0.78, 0.2), WHITE)
	# bread crates
	s.append(part("box", Vector3(0.9, 0.5, 0.6), Vector3(2.0, 0.25, 3.4), WOOD))
	for i in 3:
		s.append(part("ball", Vector3(0.35, 0.22, 0.25), Vector3(1.75 + i * 0.25, 0.58, 3.4), Color(0.85, 0.55, 0.25)))


static func festival_tree(s: Array, g: Array) -> void:
	s.append(part("cyl12", Vector3(3.2, 0.4, 3.2), Vector3(0, 0.2, 0), STONE))
	s.append(part("cyl12", Vector3(3.3, 0.12, 3.3), Vector3(0, 0.44, 0), SNOW))
	s.append(part("cyl", Vector3(0.6, 1.2, 0.6), Vector3(0, 1.0, 0), WOOD_D))
	var tiers := [[4.4, 1.2, 2.4], [3.6, 2.6, 2.2], [2.7, 3.9, 2.0], [1.8, 5.1, 1.7], [1.0, 6.1, 1.4]]
	for t in tiers:
		var dia: float = t[0]
		var y: float = t[1]
		var h: float = t[2]
		s.append(part("cone", Vector3(dia, h, dia), Vector3(0, y + h * 0.5, 0), PINE_D))
		s.append(part("cone", Vector3(dia * 0.5, h * 0.4, dia * 0.5), Vector3(0, y + h * 0.82, 0), SNOW))
	# ornaments (glow) spiralling up
	var pal: Array[Color] = [Color(1.0, 0.3, 0.3), Color(1.0, 0.85, 0.3), Color(0.4, 0.7, 1.0), Color(1.0, 0.5, 0.9)]
	for i in 18:
		var t2 := float(i) / 18.0
		var y2 := 1.6 + t2 * 5.0
		var rr := lerpf(2.05, 0.55, t2)
		var a := i * 2.4
		g.append(part("ball", Vector3(0.3, 0.3, 0.3), Vector3(cos(a) * rr, y2, sin(a) * rr), pal[i % pal.size()]))
	# star
	g.append(part("prism", Vector3(0.9, 0.8, 0.2), Vector3(0, 7.85, 0), Color(1.0, 0.9, 0.3)))
	g.append(part("prism", Vector3(0.9, 0.8, 0.2), Vector3(0, 7.65, 0), Color(1.0, 0.9, 0.3), Vector3(0, 0, 180)))
	# gift boxes
	var gifts := [[Vector3(1.5, 0.3, 1.1), RED], [Vector3(-1.4, 0.3, 1.0), Color(0.3, 0.6, 1.0)], [Vector3(0.3, 0.3, -1.6), Color(0.4, 0.8, 0.4)]]
	for gi in gifts:
		var gp: Vector3 = gi[0]
		s.append(part("box", Vector3(0.6, 0.5, 0.6), gp + Vector3(0, 0.25, 0), gi[1]))
		s.append(part("box", Vector3(0.62, 0.52, 0.12), gp + Vector3(0, 0.25, 0), Color(1.0, 0.9, 0.3)))


static func market_stall(s: Array, _g: Array) -> void:
	s.append(part("box", Vector3(3.2, 1.0, 1.2), Vector3(0, 0.5, 0), WOOD))
	s.append(part("box", Vector3(3.3, 0.1, 1.3), Vector3(0, 1.05, 0), WOOD_D))
	for sx in [-1.5, 1.5]:
		for sz in [-0.55, 0.55]:
			s.append(part("box", Vector3(0.12, 2.6, 0.12), Vector3(sx, 1.3, sz), WOOD_D))
	var n := 5
	for i in n:
		var x := -1.6 + (i + 0.5) * 3.2 / n
		s.append(part("box", Vector3(3.2 / n + 0.01, 0.1, 1.8), Vector3(x, 2.7, 0.1), RED if i % 2 == 0 else WHITE, Vector3(-12, 0, 0)))
	s.append(part("box", Vector3(3.4, 0.14, 1.9), Vector3(0, 2.85, -0.05), SNOW, Vector3(-12, 0, 0)))
	# goods
	var goods: Array[Color] = [Color(1.0, 0.5, 0.1), Color(0.9, 0.2, 0.2), Color(0.95, 0.8, 0.3), Color(0.5, 0.3, 0.2)]
	for i in 4:
		var gx := -1.1 + i * 0.75
		s.append(part("box", Vector3(0.6, 0.25, 0.5), Vector3(gx, 1.22, 0.1), WOOD_D))
		for k in 3:
			s.append(part("ball", Vector3(0.2, 0.2, 0.2), Vector3(gx - 0.15 + k * 0.15, 1.42, 0.1), goods[i]))
	s.append(part("box", Vector3(0.8, 0.6, 0.6), Vector3(2.1, 0.3, 0.4), WOOD))
	s.append(part("box", Vector3(0.6, 0.5, 0.5), Vector3(-2.0, 0.25, 0.5), WOOD))


static func greenhouse(s: Array, g: Array, size: Vector2) -> void:
	var w := size.x
	var d := size.y
	var frame := Color(0.3, 0.5, 0.45)
	s.append(part("box", Vector3(w + 0.3, 0.5, d + 0.3), Vector3(0, 0.25, 0), WOOD))
	s.append(part("box", Vector3(w, 2.4, d), Vector3(0, 1.7, 0), GLASS))
	s.append(part("prism", Vector3(d + 0.1, 1.8, w + 0.1), Vector3(0, 3.8, 0), GLASS, Vector3(0, 90, 0)))
	s.append(part("box", Vector3(w + 0.3, 0.25, 0.6), Vector3(0, 4.62, 0), SNOW))
	# frame lines
	var cols := 5
	for i in cols + 1:
		var x := -w * 0.5 + i * w / cols
		for sz in [-1.0, 1.0]:
			s.append(part("box", Vector3(0.12, 2.5, 0.12), Vector3(x, 1.7, sz * d * 0.5), frame))
	for sx in [-1.0, 1.0]:
		for k in 3:
			s.append(part("box", Vector3(0.12, 2.5, 0.12), Vector3(sx * w * 0.5, 1.7, -d * 0.5 + (k + 1) * d / 4.0), frame))
	for y in [0.5, 2.9]:
		s.append(part("box", Vector3(w + 0.1, 0.12, d + 0.1), Vector3(0, y, 0), frame))
	# door (front) + green plants peeking behind the glass
	s.append(part("box", Vector3(1.4, 2.2, 0.12), Vector3(0, 1.6, d * 0.5 + 0.02), frame))
	s.append(part("box", Vector3(1.1, 1.9, 0.1), Vector3(0, 1.55, d * 0.5 + 0.06), Color(0.55, 0.78, 0.82)))
	for i in 4:
		g.append(part("ball", Vector3(0.9, 0.7, 0.9), Vector3(-3.0 + i * 2.0, 1.0, d * 0.5 + 0.1), Color(0.35, 0.75, 0.35)))


static func raised_bed(s: Array, pos: Vector3) -> void:
	s.append(part("box", Vector3(3.1, 0.3, 3.1), pos + Vector3(0, 0.15, 0), WOOD))
	s.append(part("box", Vector3(2.7, 0.06, 2.7), pos + Vector3(0, 0.31, 0), Color(0.42, 0.28, 0.2)))
	for k in 3:
		s.append(part("lowball", Vector3(0.7, 0.25, 0.7), pos + Vector3(-0.8 + k * 0.8, 0.35, 0.0), SNOW))


static func snowman(s: Array, pos: Vector3, yaw: float) -> void:
	var p: Array = []
	p.append(part("ball", Vector3(1.3, 1.2, 1.3), Vector3(0, 0.55, 0), SNOW))
	p.append(part("ball", Vector3(0.95, 0.9, 0.95), Vector3(0, 1.45, 0), SNOW))
	p.append(part("ball", Vector3(0.7, 0.68, 0.7), Vector3(0, 2.15, 0), SNOW))
	p.append(part("cone", Vector3(0.14, 0.45, 0.14), Vector3(0, 2.15, 0.48), Color(1.0, 0.5, 0.1), Vector3(90, 0, 0)))
	for sx in [-0.13, 0.13]:
		p.append(part("ball", Vector3(0.09, 0.09, 0.09), Vector3(sx, 2.27, 0.31), Color(0.1, 0.1, 0.12)))
	for k in 3:
		p.append(part("ball", Vector3(0.1, 0.1, 0.1), Vector3(0, 1.25 + k * 0.2, 0.45), Color(0.1, 0.1, 0.12)))
	p.append(part("cyl", Vector3(0.8, 0.14, 0.8), Vector3(0, 1.85, 0), RED))
	p.append(part("box", Vector3(0.18, 0.5, 0.06), Vector3(0.25, 1.62, 0.36), RED, Vector3(0, 0, 10)))
	p.append(part("cyl", Vector3(0.62, 0.06, 0.62), Vector3(0, 2.46, 0), Color(0.15, 0.15, 0.2)))
	p.append(part("cyl", Vector3(0.42, 0.42, 0.42), Vector3(0, 2.68, 0), Color(0.15, 0.15, 0.2)))
	p.append(part("cyl", Vector3(0.06, 0.8, 0.06), Vector3(0.6, 1.6, 0), WOOD_D, Vector3(0, 0, 55)))
	p.append(part("cyl", Vector3(0.06, 0.8, 0.06), Vector3(-0.6, 1.6, 0), WOOD_D, Vector3(0, 0, -55)))
	place(p, Transform3D(Basis(Vector3.UP, yaw), pos), s)


static func pedestal(s: Array, pos: Vector3) -> void:
	s.append(part("cyl12", Vector3(1.7, 0.45, 1.7), pos + Vector3(0, 0.22, 0), Color(0.62, 0.72, 0.85)))
	s.append(part("cyl12", Vector3(1.5, 0.12, 1.5), pos + Vector3(0, 0.5, 0), SNOW))


## Straight fence from a to b (world xz), posts every ~1.5 m. y = ground height function result per post.
static func fence(s: Array, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var L := Vector2(d.x, d.z).length()
	var n := maxi(int(ceil(L / 1.6)), 1)
	var yaw := atan2(d.x, d.z)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		s.append(part("box", Vector3(0.16, 1.0, 0.16), p + Vector3(0, 0.5, 0), WOOD))
		s.append(part("box", Vector3(0.22, 0.1, 0.22), p + Vector3(0, 1.04, 0), SNOW))
	var mid := (a + b) * 0.5
	var bs := Basis(Vector3.UP, yaw)
	for y in [0.4, 0.8]:
		s.append({"kind": "box", "xf": Transform3D(bs.scaled_local(Vector3(0.07, 0.1, L)), mid + Vector3(0, y, 0)), "col": WOOD})


static func log_cabin(s: Array, g: Array) -> void:
	var log_c := Color(0.56, 0.36, 0.22)
	s.append(part("box", Vector3(5.4, 0.4, 4.4), Vector3(0, 0.2, 0), STONE))
	s.append(part("box", Vector3(5.0, 2.6, 4.0), Vector3(0, 1.7, 0), log_c))
	for k in 5:
		var y := 0.65 + k * 0.5
		for sz in [-1.0, 1.0]:
			s.append(part("cyl", Vector3(0.32, 5.3, 0.32), Vector3(0, y, sz * 2.02), log_c.darkened(0.12), Vector3(0, 0, 90)))
	_gable(s, 5.0, 4.0, 3.0, 1.8, WOOD_D)
	s.append(part("box", Vector3(0.7, 1.6, 0.7), Vector3(-1.6, 4.0, -0.8), STONE))
	s.append(part("box", Vector3(0.85, 0.2, 0.85), Vector3(-1.6, 4.85, -0.8), SNOW))
	s.append(part("box", Vector3(1.1, 2.0, 0.1), Vector3(0.9, 1.4, 2.05), WOOD_D))
	_window(g, s, Vector3(-1.2, 1.8, 2.1), Vector2(0.9, 0.8), WOOD_D)
	# chopping block + axe
	s.append(part("cyl", Vector3(0.7, 0.6, 0.7), Vector3(2.6, 0.3, 3.0), WOOD))
	s.append(part("box", Vector3(0.08, 0.7, 0.08), Vector3(2.6, 0.9, 3.0), WOOD_D, Vector3(20, 0, 0)))


static func log_pile(s: Array, pos: Vector3, yaw: float) -> void:
	var p: Array = []
	var rows := [[3, 0.25], [2, 0.65], [1, 1.05]]
	for r in rows:
		var n: int = r[0]
		var y: float = r[1]
		for i in n:
			var x := (i - (n - 1) * 0.5) * 0.48
			p.append(part("cyl", Vector3(0.45, 1.8, 0.45), Vector3(x, y, 0), Color(0.6, 0.4, 0.25), Vector3(90, 0, 0)))
	p.append(part("box", Vector3(1.5, 0.12, 1.7), Vector3(0, 1.32, 0), SNOW))
	place(p, Transform3D(Basis(Vector3.UP, yaw), pos), s)


static func sled_hut(s: Array, g: Array) -> void:
	s.append(part("box", Vector3(3.0, 2.2, 2.6), Vector3(0, 1.1, 0), Color(0.85, 0.3, 0.3)))
	_gable(s, 3.0, 2.6, 2.2, 1.3, Color(0.6, 0.2, 0.2))
	s.append(part("box", Vector3(1.0, 1.7, 0.1), Vector3(0, 0.85, 1.32), WHITE))
	_window(g, s, Vector3(-0.9, 1.4, 1.32), Vector2(0.5, 0.5), WHITE)
	# two sleds leaning on the wall
	for sx in [0.9, 1.4]:
		s.append(part("box", Vector3(0.45, 1.2, 0.08), Vector3(sx, 0.62, 1.4), Color(0.3, 0.6, 1.0) if sx < 1.0 else Color(1.0, 0.75, 0.2), Vector3(-15, 0, 0)))


static func flag(s: Array, pos: Vector3, col: Color, left: bool) -> void:
	s.append(part("cyl", Vector3(0.09, 1.9, 0.09), pos + Vector3(0, 0.95, 0), WHITE))
	var dx := -0.35 if left else 0.35
	s.append(part("box", Vector3(0.7, 0.45, 0.04), pos + Vector3(dx, 1.62, 0), col))


static func finish_arch(s: Array, g: Array, w: float) -> void:
	for sx in [-1.0, 1.0]:
		s.append(part("box", Vector3(0.4, 3.4, 0.4), Vector3(sx * w * 0.5, 1.7, 0), WOOD))
		s.append(part("box", Vector3(0.5, 0.18, 0.5), Vector3(sx * w * 0.5, 3.45, 0), SNOW))
	s.append(part("box", Vector3(w + 0.8, 0.5, 0.45), Vector3(0, 3.3, 0), WOOD_D))
	s.append(part("box", Vector3(w + 0.9, 0.18, 0.55), Vector3(0, 3.62, 0), SNOW))
	# checkered banner on a red backing (the white squares would vanish against the snow otherwise)
	s.append(part("box", Vector3(w * 0.84, 0.64, 0.04), Vector3(0, 2.8, 0.21), RED))
	for i in 8:
		var x := -w * 0.35 + i * w * 0.1
		s.append(part("box", Vector3(w * 0.1, 0.5, 0.06), Vector3(x, 2.8, 0.25), WHITE if i % 2 == 0 else Color(0.15, 0.15, 0.2)))
	for i in 6:
		g.append(part("ball", Vector3(0.18, 0.18, 0.18), Vector3(-w * 0.4 + i * w * 0.16, 3.05, 0.26), Color(1.0, 0.85, 0.3) if i % 2 == 0 else Color(1.0, 0.35, 0.35)))


static func nine_house(s: Array, g: Array) -> void:
	var wall := Color(0.78, 0.55, 0.36)
	s.append(part("box", Vector3(6.4, 0.4, 5.2), Vector3(0, 0.2, 0), STONE))
	s.append(part("box", Vector3(6.0, 2.8, 4.8), Vector3(0, 1.8, 0), wall))
	for x in [-3.0, 3.0]:
		s.append(part("box", Vector3(0.25, 2.8, 4.9), Vector3(x, 1.8, 0), WOOD_D))
	_gable(s, 6.0, 4.8, 3.2, 2.2, Color(0.35, 0.45, 0.7))
	s.append(part("box", Vector3(0.8, 2.0, 0.8), Vector3(1.8, 4.4, -1.0), STONE))
	s.append(part("box", Vector3(0.95, 0.2, 0.95), Vector3(1.8, 5.45, -1.0), SNOW))
	s.append(part("box", Vector3(1.2, 2.0, 0.1), Vector3(0, 1.4, 2.45), Color(0.35, 0.45, 0.7)))
	_window(g, s, Vector3(-1.8, 1.9, 2.45), Vector2(1.0, 0.9), WHITE)
	_window(g, s, Vector3(1.8, 1.9, 2.45), Vector2(1.0, 0.9), WHITE)
	# porch roof + steps + flower box
	s.append(part("box", Vector3(2.2, 0.15, 1.2), Vector3(0, 2.75, 3.0), WOOD_D))
	s.append(part("box", Vector3(2.3, 0.15, 1.3), Vector3(0, 2.88, 3.0), SNOW))
	for sx in [-1.0, 1.0]:
		s.append(part("box", Vector3(0.14, 2.7, 0.14), Vector3(sx, 1.35, 3.5), WOOD))
	s.append(part("box", Vector3(1.6, 0.25, 0.8), Vector3(0, 0.12, 3.2), STONE))
	s.append(part("box", Vector3(1.2, 0.25, 0.3), Vector3(-1.8, 1.28, 2.62), WOOD))


static func lighthouse(s: Array, _g: Array) -> void:
	var blue := Color(0.28, 0.48, 0.88)
	s.append(part("cyl12", Vector3(4.0, 0.8, 4.0), Vector3(0, 0.4, 0), STONE))
	s.append(part("cyl12", Vector3(4.1, 0.15, 4.1), Vector3(0, 0.85, 0), SNOW))
	var y := 0.8
	var r := 1.5
	for i in 5:
		var h := 1.4
		s.append(part("taper", Vector3(r * 2.0, h, r * 2.0), Vector3(0, y + h * 0.5, 0), blue if i % 2 == 0 else WHITE))
		y += h
		r *= 0.92
	# gallery + railing
	s.append(part("cyl12", Vector3(3.0, 0.2, 3.0), Vector3(0, y + 0.1, 0), Color(0.25, 0.27, 0.32)))
	s.append(part("cyl12", Vector3(3.05, 0.08, 3.05), Vector3(0, y + 0.2, 0), SNOW))
	for k in 10:
		var a := TAU * k / 10.0
		s.append(part("box", Vector3(0.07, 0.6, 0.07), Vector3(cos(a) * 1.42, y + 0.5, sin(a) * 1.42), Color(0.25, 0.27, 0.32)))
	# lamp room frame (the glass itself is a separate emissive node: NorthLighthouseLamp)
	for k in 6:
		var a2 := TAU * k / 6.0
		s.append(part("box", Vector3(0.1, 1.3, 0.1), Vector3(cos(a2) * 0.85, y + 0.85, sin(a2) * 0.85), Color(0.2, 0.22, 0.28)))
	s.append(part("cone", Vector3(2.2, 1.0, 2.2), Vector3(0, y + 2.0, 0), blue))
	s.append(part("ball", Vector3(0.3, 0.3, 0.3), Vector3(0, y + 2.6, 0), Color(1.0, 0.85, 0.3)))
	# door
	s.append(part("box", Vector3(0.9, 1.6, 0.2), Vector3(0, 1.6, 1.42), Color(0.35, 0.45, 0.7)))


## Height of the lamp room centre above the lighthouse base.
static func lighthouse_lamp_y() -> float:
	var y := 0.8 + 1.4 * 5.0
	return y + 0.85


static func telescope(s: Array, pos: Vector3, yaw: float) -> void:
	var p: Array = []
	for k in 3:
		var a := TAU * k / 3.0
		p.append(part("cyl", Vector3(0.07, 1.3, 0.07), Vector3(cos(a) * 0.25, 0.6, sin(a) * 0.25), WOOD_D, Vector3(cos(a + PI * 0.5) * 12, 0, sin(a + PI * 0.5) * 12)))
	p.append(part("cyl", Vector3(0.24, 1.0, 0.24), Vector3(0, 1.35, 0.15), Color(0.85, 0.65, 0.25), Vector3(70, 0, 0)))
	p.append(part("cyl", Vector3(0.32, 0.18, 0.32), Vector3(0, 1.52, 0.62), Color(0.3, 0.3, 0.35), Vector3(70, 0, 0)))
	place(p, Transform3D(Basis(Vector3.UP, yaw), pos), s)


## Wooden pier along +Z from local origin (deck top at y = 0.1). One merged mesh incl. posts.
static func pier(s: Array, length: float, width: float) -> void:
	s.append(part("box", Vector3(width, 0.2, length), Vector3(0, 0, length * 0.5), Color(0.72, 0.52, 0.34)))
	var planks := maxi(int(length / 1.1), 1)
	for i in planks:
		s.append(part("box", Vector3(width + 0.1, 0.04, 0.08), Vector3(0, 0.11, (i + 0.5) * length / planks), WOOD_D))
	# snow drifts on the deck edges
	for i in 4:
		s.append(part("lowball", Vector3(0.9, 0.18, 1.6), Vector3((-1.0 if i % 2 == 0 else 1.0) * (width * 0.5 - 0.35), 0.12, 1.5 + i * 2.3), SNOW))
	var pairs := int(length / 3.0) + 1
	for i in pairs:
		var z := i * length / maxf(pairs - 1, 1)
		for sx in [-1.0, 1.0]:
			s.append(part("cyl", Vector3(0.28, 3.2, 0.28), Vector3(sx * (width * 0.5 - 0.05), -1.3, z), WOOD_D))
			s.append(part("cyl", Vector3(0.34, 0.12, 0.34), Vector3(sx * (width * 0.5 - 0.05), 0.32, z), SNOW))
	# rope bollards at the end
	for sx in [-1.0, 1.0]:
		s.append(part("cyl", Vector3(0.3, 0.5, 0.3), Vector3(sx * (width * 0.5 - 0.3), 0.35, length - 0.4), Color(0.3, 0.3, 0.35)))


static func signpost(s: Array, pos: Vector3, yaw: float) -> void:
	var p: Array = []
	p.append(part("box", Vector3(0.14, 1.8, 0.14), Vector3(0, 0.9, 0), WOOD_D))
	p.append(part("box", Vector3(1.2, 0.35, 0.08), Vector3(0.35, 1.5, 0), WOOD, Vector3(0, 0, 4)))
	p.append(part("box", Vector3(1.0, 0.3, 0.08), Vector3(-0.3, 1.1, 0), WOOD, Vector3(0, 0, -6)))
	p.append(part("box", Vector3(1.25, 0.1, 0.14), Vector3(0.35, 1.72, 0), SNOW))
	place(p, Transform3D(Basis(Vector3.UP, yaw), pos), s)


static func penguin(s: Array, pos: Vector3, yaw: float, k: float = 1.0) -> void:
	var p: Array = []
	p.append(part("ball", Vector3(0.7, 0.95, 0.6) * k, Vector3(0, 0.5, 0) * k, Color(0.12, 0.14, 0.22)))
	p.append(part("ball", Vector3(0.5, 0.75, 0.3) * k, Vector3(0, 0.46, 0.17) * k, WHITE))
	p.append(part("ball", Vector3(0.5, 0.48, 0.48) * k, Vector3(0, 1.1, 0) * k, Color(0.12, 0.14, 0.22)))
	p.append(part("cone", Vector3(0.14, 0.24, 0.14) * k, Vector3(0, 1.06, 0.3) * k, Color(1.0, 0.6, 0.15), Vector3(90, 0, 0)))
	for sx in [-0.11, 0.11]:
		p.append(part("ball", Vector3(0.1, 0.1, 0.06) * k, Vector3(sx, 1.17, 0.22) * k, WHITE))
		p.append(part("box", Vector3(0.18, 0.06, 0.26) * k, Vector3(sx * 1.4, 0.03, 0.1) * k, Color(1.0, 0.6, 0.15)))
		p.append(part("ball", Vector3(0.14, 0.5, 0.3) * k, Vector3(sx * 3.4, 0.6, 0) * k, Color(0.12, 0.14, 0.22), Vector3(0, 0, sx * 120)))
	p.append(part("cyl", Vector3(0.56, 0.12, 0.56) * k, Vector3(0, 0.88, 0) * k, RED))
	place(p, Transform3D(Basis(Vector3.UP, yaw), pos), s)
