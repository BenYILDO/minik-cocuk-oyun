extends RefCounted
## Low-poly meshes for the harbor of island 2. Each function returns ONE vertex-coloured ArrayMesh (one draw call).
## Local space: y = 0 at the ground / water line; fronts face +Z unless noted. const HarborModel := preload(...)

const AnimalModel := preload("res://scripts/features/animals/animal_model.gd")

const WOOD := Color(0.76, 0.54, 0.33)
const WOOD_D := Color(0.5, 0.33, 0.2)
const WHITE := Color(0.98, 0.97, 0.94)
const RED := Color(0.88, 0.22, 0.2)

static var _cache: Dictionary = {}


static func _p(kind: String, size: Vector3, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO) -> Dictionary:
	return AnimalModel.part(kind, size, pos, col, rot)


static func _cached(key: String, parts: Array) -> ArrayMesh:
	if _cache.has(key):
		return _cache[key]
	var m := AnimalModel.merge(parts)
	_cache[key] = m
	return m


## Wooden pier running +Z from z=0 (deck top at y=0), `w` wide. Posts reach down into the water.
static func pier(len: float, w: float) -> ArrayMesh:
	var key := "pier_%d_%d" % [int(len * 10.0), int(w * 10.0)]
	if _cache.has(key):
		return _cache[key]
	var parts: Array = []
	parts.append(_p("box", Vector3(w, 0.2, len), Vector3(0, -0.1, len * 0.5), WOOD))
	var n := maxi(int(len / 1.2), 1)
	for i in n:
		parts.append(_p("box", Vector3(w + 0.1, 0.04, 0.08), Vector3(0, 0.01, (i + 0.5) * len / n), WOOD_D))
	var pairs := int(len / 3.0) + 1
	for i in pairs:
		var z := i * len / maxf(pairs - 1, 1)
		for sx in [-1.0, 1.0]:
			parts.append(_p("box", Vector3(0.24, 3.2, 0.24), Vector3(sx * (w * 0.5 - 0.1), -1.5, z), WOOD_D))
			if i > 0 and i % 2 == 1:
				# bollard / rope post
				parts.append(_p("cyl", Vector3(0.22, 0.4, 0.22), Vector3(sx * (w * 0.5 - 0.15), 0.2, z), Color(0.25, 0.22, 0.2)))
	return _cached(key, parts)


## Small cargo ship (bow +Z, waterline y = 0, ~4.4 wide, 11 long).
static func ship(hull: Color, cabin: Color) -> ArrayMesh:
	var key := "ship_%s_%s" % [hull.to_html(), cabin.to_html()]
	if _cache.has(key):
		return _cache[key]
	var parts: Array = []
	var deck := Color(0.82, 0.68, 0.48)
	parts.append(_p("box", Vector3(4.4, 1.5, 8.2), Vector3(0, 0.35, -0.9), hull))
	parts.append(_p("prism", Vector3(4.4, 3.0, 1.5), Vector3(0, 0.35, 4.6), hull, Vector3(90, 0, 0)))
	parts.append(_p("box", Vector3(4.6, 0.16, 8.3), Vector3(0, 1.15, -0.9), WHITE))
	parts.append(_p("prism", Vector3(4.6, 3.1, 0.16), Vector3(0, 1.15, 4.6), WHITE, Vector3(90, 0, 0)))
	parts.append(_p("box", Vector3(4.0, 0.06, 7.8), Vector3(0, 1.26, -0.9), deck))
	# cabin + funnel + mast
	parts.append(_p("box", Vector3(3.0, 1.7, 2.6), Vector3(0, 2.15, -3.4), cabin))
	parts.append(_p("box", Vector3(3.2, 0.2, 2.8), Vector3(0, 3.1, -3.4), hull.darkened(0.15)))
	parts.append(_p("box", Vector3(2.6, 0.5, 0.06), Vector3(0, 2.4, -2.08), Color(0.55, 0.78, 0.95)))
	parts.append(_p("cyl", Vector3(0.7, 1.3, 0.7), Vector3(0, 3.8, -3.9), Color(0.96, 0.8, 0.2)))
	parts.append(_p("cyl", Vector3(0.74, 0.25, 0.74), Vector3(0, 4.4, -3.9), Color(0.2, 0.2, 0.25)))
	parts.append(_p("cyl", Vector3(0.12, 3.4, 0.12), Vector3(0, 3.0, 1.4), WOOD_D))
	parts.append(_p("prism", Vector3(0.9, 0.6, 0.04), Vector3(0.45, 4.5, 1.4), Color(1.0, 0.85, 0.2), Vector3(0, 0, -90)))
	# cargo crates (colorful, so the ship looks full and happy)
	var cc: Array = [Color(0.95, 0.4, 0.3), Color(0.3, 0.65, 0.95), Color(0.98, 0.78, 0.2), Color(0.45, 0.8, 0.45)]
	for i in 4:
		var cx := -1.0 + (i % 2) * 2.0
		var cz := 0.4 + int(i / 2) * 1.6
		parts.append(_p("box", Vector3(1.5, 1.0, 1.3), Vector3(cx, 1.8, cz), cc[i]))
	# cute eyes on the bow
	for sx in [-1.0, 1.0]:
		parts.append(_p("ball", Vector3(0.5, 0.5, 0.5), Vector3(sx * 1.2, 0.9, 3.4), Color.WHITE))
		parts.append(_p("ball", Vector3(0.25, 0.25, 0.25), Vector3(sx * 1.25, 0.9, 3.6), Color(0.1, 0.1, 0.15)))
	return _cached(key, parts)


## Lighthouse on a rocky base (origin = ground). Red/white stripes; the lamp room is a separate mesh (lamp()).
static func lighthouse() -> ArrayMesh:
	var parts: Array = []
	var rock := Color(0.62, 0.6, 0.58)
	for i in 6:
		var a := i * TAU / 6.0
		parts.append(_p("ball", Vector3(2.6, 1.6, 2.6), Vector3(cos(a) * 2.1, 0.4, sin(a) * 2.1), rock.darkened(0.08 * (i % 3))))
	parts.append(_p("cyl", Vector3(4.2, 0.9, 4.2), Vector3(0, 0.45, 0), rock))
	var h := 0.0
	for k in 5:
		var d := 3.2 - k * 0.42
		var seg := 1.7
		parts.append(_p("cyl", Vector3(d, seg, d), Vector3(0, 0.9 + h + seg * 0.5, 0), RED if k % 2 == 0 else WHITE))
		h += seg
	var top := 0.9 + h
	parts.append(_p("cyl", Vector3(2.5, 0.25, 2.5), Vector3(0, top + 0.12, 0), Color(0.25, 0.25, 0.3)))
	parts.append(_p("cyl", Vector3(1.4, 0.18, 1.4), Vector3(0, top + 1.45, 0), Color(0.25, 0.25, 0.3)))
	for i in 4:
		var a2 := i * TAU / 4.0 + PI * 0.25
		parts.append(_p("box", Vector3(0.1, 1.25, 0.1), Vector3(cos(a2) * 0.62, top + 0.8, sin(a2) * 0.62), Color(0.25, 0.25, 0.3)))
	parts.append(_p("cone", Vector3(1.9, 1.1, 1.9), Vector3(0, top + 2.1, 0), RED))
	parts.append(_p("ball", Vector3(0.25, 0.25, 0.25), Vector3(0, top + 2.75, 0), Color(0.25, 0.25, 0.3)))
	parts.append(_p("box", Vector3(0.7, 1.2, 0.14), Vector3(0, 2.0, 1.6 - 0.2), Color(0.45, 0.28, 0.16)))
	return _cached("lighthouse", parts)


static func lighthouse_top_y() -> float:
	return 0.9 + 5 * 1.7 + 0.85


static func lamp_ball() -> Mesh:
	var s := SphereMesh.new()
	s.radius = 0.55
	s.height = 1.1
	s.radial_segments = 8
	s.rings = 4
	return s


## Thin rotating light cone for the lighthouse (+Z axis), additive-looking unshaded mesh.
static func beam() -> Mesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.1
	c.bottom_radius = 2.6
	c.height = 16.0
	c.radial_segments = 8
	c.rings = 1
	return c


## Order-board hut: wooden hut with a big notice board on the front (+Z).
static func board_hut() -> ArrayMesh:
	var parts: Array = []
	var wall := Color(0.9, 0.78, 0.55)
	parts.append(_p("box", Vector3(3.6, 2.4, 2.6), Vector3(0, 1.2, 0), wall))
	parts.append(_p("prism", Vector3(4.2, 1.3, 3.2), Vector3(0, 3.05, 0), Color(0.2, 0.45, 0.75)))
	parts.append(_p("box", Vector3(0.9, 1.7, 0.1), Vector3(-1.0, 0.85, 1.32), WOOD_D))
	parts.append(_p("box", Vector3(0.7, 0.6, 0.1), Vector3(1.05, 1.4, 1.32), Color(0.6, 0.85, 1.0)))
	# notice board with paper notes
	parts.append(_p("box", Vector3(2.0, 1.4, 0.12), Vector3(0.9, 1.0, 2.0), WOOD_D))
	parts.append(_p("box", Vector3(1.84, 1.24, 0.14), Vector3(0.9, 1.0, 2.0), Color(0.82, 0.65, 0.42)))
	var paper: Array = [Color(1, 0.95, 0.7), Color(0.75, 0.95, 1), Color(1, 0.8, 0.85), Color(0.85, 1, 0.8)]
	for i in 4:
		parts.append(_p("box", Vector3(0.7, 0.5, 0.05), Vector3(0.9 + (i % 2 - 0.5) * 0.85, 1.0 + (int(i / 2) - 0.5) * 0.58, 2.1), paper[i], Vector3(0, 0, (i - 1.5) * 4.0)))
		parts.append(_p("ball", Vector3(0.1, 0.1, 0.1), Vector3(0.9 + (i % 2 - 0.5) * 0.85, 1.22 + (int(i / 2) - 0.5) * 0.58, 2.15), RED))
	parts.append(_p("box", Vector3(0.12, 1.6, 0.12), Vector3(-0.2, 0.8, 2.0), WOOD_D))
	parts.append(_p("box", Vector3(0.12, 1.6, 0.12), Vector3(2.0, 0.8, 2.0), WOOD_D))
	return _cached("board_hut", parts)


## Fish market stall: counter, striped awning, crates of fish.
static func market_stall() -> ArrayMesh:
	var parts: Array = []
	var blue := Color(0.2, 0.5, 0.88)
	parts.append(_p("box", Vector3(5.0, 0.9, 1.6), Vector3(0, 0.45, 0.2), WOOD))
	parts.append(_p("box", Vector3(5.2, 0.12, 1.8), Vector3(0, 0.95, 0.2), WOOD_D))
	for sx in [-2.4, 2.4]:
		parts.append(_p("box", Vector3(0.14, 2.8, 0.14), Vector3(sx, 1.4, -0.5), WOOD_D))
		parts.append(_p("box", Vector3(0.14, 2.3, 0.14), Vector3(sx, 1.15, 0.95), WOOD_D))
	parts.append(_p("box", Vector3(5.0, 1.8, 0.1), Vector3(0, 1.9, -0.6), Color(0.95, 0.9, 0.8)))
	for i in 8:
		var x := -2.2 + i * 0.63
		parts.append(_p("box", Vector3(0.62, 0.1, 2.1), Vector3(x, 2.55 - 0.02 * i * 0.0, 0.2), blue if i % 2 == 0 else WHITE, Vector3(-12, 0, 0)))
	# fish crates on the counter
	var fc: Array = [Color(0.55, 0.75, 0.95), Color(0.95, 0.5, 0.4), Color(1.0, 0.8, 0.3)]
	for i in 3:
		var x2 := -1.5 + i * 1.5
		parts.append(_p("box", Vector3(1.1, 0.3, 0.8), Vector3(x2, 1.15, 0.2), Color(0.85, 0.8, 0.7)))
		for k in 3:
			parts.append(_p("ball", Vector3(0.42, 0.2, 0.2), Vector3(x2 - 0.3 + k * 0.3, 1.36, 0.2 + (k % 2) * 0.1 - 0.05), fc[i]))
	# barrel + crates beside the stall
	parts.append(_p("cyl", Vector3(0.9, 1.0, 0.9), Vector3(3.3, 0.5, 0.5), Color(0.6, 0.4, 0.25)))
	parts.append(_p("box", Vector3(0.9, 0.8, 0.9), Vector3(-3.2, 0.4, 0.6), Color(0.85, 0.65, 0.4)))
	parts.append(_p("box", Vector3(0.7, 0.6, 0.7), Vector3(-3.3, 1.1, 0.5), Color(0.9, 0.72, 0.45), Vector3(0, 20, 0)))
	return _cached("market_stall", parts)


## Bunting: triangular flags on a sagging line between two points (world-space parts, y = height).
static func bunting(a: Vector3, b: Vector3, n: int) -> ArrayMesh:
	var parts: Array = []
	var cols: Array = [RED, Color(1, 0.85, 0.2), Color(0.3, 0.7, 0.95), Color(0.4, 0.85, 0.45), Color(1, 0.6, 0.8)]
	for i in n:
		var t := (i + 0.5) / float(n)
		var p := a.lerp(b, t)
		p.y -= sin(t * PI) * 0.5 + 0.2
		parts.append(_p("prism", Vector3(0.4, 0.45, 0.04), p, cols[i % cols.size()], Vector3(0, 0, 180)))
	parts.append(_p("cyl", Vector3(0.04, a.distance_to(b), 0.04), (a + b) * 0.5 + Vector3(0, -0.12, 0), Color(0.3, 0.25, 0.2),
		Vector3(90, rad_to_deg(atan2(b.x - a.x, b.z - a.z)), 0)))
	return AnimalModel.merge(parts)


## Tall flag mast (level 3 decoration).
static func flag_mast() -> ArrayMesh:
	var parts: Array = []
	parts.append(_p("cyl", Vector3(0.14, 6.0, 0.14), Vector3(0, 3.0, 0), WHITE))
	parts.append(_p("ball", Vector3(0.28, 0.28, 0.28), Vector3(0, 6.1, 0), Color(1, 0.85, 0.2)))
	parts.append(_p("box", Vector3(1.6, 0.9, 0.05), Vector3(0.82, 5.4, 0), RED))
	parts.append(_p("ball", Vector3(0.4, 0.4, 0.06), Vector3(0.8, 5.4, 0.03), WHITE))
	return _cached("flag_mast", parts)


## A few crates / barrels / nets on the quay (decoration, merged).
static func quay_clutter() -> ArrayMesh:
	var parts: Array = []
	parts.append(_p("box", Vector3(0.9, 0.8, 0.9), Vector3(0, 0.4, 0), Color(0.85, 0.65, 0.4)))
	parts.append(_p("box", Vector3(0.8, 0.7, 0.8), Vector3(0.95, 0.35, 0.2), Color(0.8, 0.58, 0.35), Vector3(0, 18, 0)))
	parts.append(_p("box", Vector3(0.7, 0.6, 0.7), Vector3(0.4, 1.1, 0.1), Color(0.9, 0.72, 0.45), Vector3(0, 40, 0)))
	parts.append(_p("cyl", Vector3(0.8, 0.95, 0.8), Vector3(-1.1, 0.48, 0.3), Color(0.55, 0.38, 0.25)))
	parts.append(_p("cyl", Vector3(0.82, 0.08, 0.82), Vector3(-1.1, 0.7, 0.3), Color(0.35, 0.25, 0.18)))
	parts.append(_p("ball", Vector3(1.1, 0.35, 0.9), Vector3(-0.3, 0.17, 1.2), Color(0.35, 0.65, 0.55)))
	return _cached("quay_clutter", parts)


## Bobber + line anchor (a red/white float).
static func bobber() -> ArrayMesh:
	var parts: Array = []
	parts.append(_p("ball", Vector3(0.3, 0.3, 0.3), Vector3(0, 0.0, 0), WHITE))
	parts.append(_p("ball", Vector3(0.3, 0.16, 0.3), Vector3(0, 0.1, 0), RED))
	parts.append(_p("cyl", Vector3(0.03, 0.3, 0.03), Vector3(0, 0.3, 0), Color(0.2, 0.2, 0.25)))
	return _cached("bobber", parts)
