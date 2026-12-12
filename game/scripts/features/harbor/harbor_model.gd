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


# ================================================================ P5: fish hall, smokehouse, rowboat, fish bits
## Appends a tiny fish (nose +X) to `parts`. len = body length.
static func _fish_parts(parts: Array, pos: Vector3, c1: Color, c2: Color, len: float, yaw_deg: float = 0.0) -> void:
	var b := Basis.from_euler(Vector3(0, deg_to_rad(yaw_deg), 0))
	var h := len * 0.42
	parts.append(_p("ball", Vector3(len, h, h * 0.8), pos, c1, Vector3(0, yaw_deg, 0)))
	parts.append(_p("ball", Vector3(len * 0.7, h * 0.5, h * 0.7), pos + b * Vector3(0.0, -h * 0.12, 0.0), c2, Vector3(0, yaw_deg, 0)))
	parts.append(_p("cone", Vector3(h * 0.9, len * 0.32, h * 0.2), pos + b * Vector3(-len * 0.55, 0, 0), c1.darkened(0.15), Vector3(0, yaw_deg, -90)))
	parts.append(_p("ball", Vector3(h * 0.2, h * 0.2, h * 0.2), pos + b * Vector3(len * 0.3, h * 0.12, h * 0.34), Color(0.08, 0.08, 0.12)))


## One small merged fish (nose +X, length `len`), cached by colours. For the aquarium and the market display.
static func fish_mesh(c1: Color, c2: Color, len: float = 0.5) -> ArrayMesh:
	var key := "fish_%s_%s_%d" % [c1.to_html(), c2.to_html(), int(len * 100.0)]
	if _cache.has(key):
		return _cache[key]
	var parts: Array = []
	_fish_parts(parts, Vector3.ZERO, c1, c2, len)
	return _cached(key, parts)


## Row of fish lying on the market counter; `cols` = Array of [c1, c2]. Merged, one draw call. Origin = counter top centre.
static func fish_row(cols: Array, spacing: float = 0.62) -> ArrayMesh:
	var parts: Array = []
	var n := cols.size()
	for i in n:
		var c: Array = cols[i]
		var x := (i - (n - 1) * 0.5) * spacing
		parts.append(_p("box", Vector3(0.56, 0.05, 0.4), Vector3(x, 0.03, 0), Color(0.95, 0.93, 0.88)))
		_fish_parts(parts, Vector3(x, 0.16, 0), c[0], c[1], 0.5, -90.0 + (i % 2) * 20.0)
	return AnimalModel.merge(parts)


## Fish hall ("Balık Hali"): long wooden hall, front (+Z) open. Local x -6..6, z -3.5..3.5. Back wall = aquarium wall
## (blue glass bays), counter at z = 0.7, side walls, gable roof.
static func fish_hall() -> ArrayMesh:
	var parts: Array = []
	var wall := Color(0.86, 0.7, 0.48)
	var wall_d := Color(0.7, 0.52, 0.34)
	var roof := Color(0.2, 0.5, 0.75)
	parts.append(_p("box", Vector3(12.6, 0.5, 7.6), Vector3(0, -0.15, 0), Color(0.55, 0.48, 0.42)))
	parts.append(_p("box", Vector3(12.0, 0.1, 7.0), Vector3(0, 0.12, 0), Color(0.78, 0.7, 0.58)))
	parts.append(_p("box", Vector3(12.0, 3.4, 0.3), Vector3(0, 1.85, -3.35), wall))
	for i in 6:
		var x := -4.5 + i * 1.8
		parts.append(_p("box", Vector3(1.5, 1.5, 0.1), Vector3(x, 1.5, -3.15), Color(0.35, 0.8, 0.95)))
		parts.append(_p("box", Vector3(1.64, 0.1, 0.14), Vector3(x, 0.72, -3.1), wall_d))
		parts.append(_p("box", Vector3(1.64, 0.1, 0.14), Vector3(x, 2.28, -3.1), wall_d))
		parts.append(_p("box", Vector3(0.1, 1.6, 0.14), Vector3(x - 0.8, 1.5, -3.1), wall_d))
		parts.append(_p("box", Vector3(0.1, 1.6, 0.14), Vector3(x + 0.8, 1.5, -3.1), wall_d))
		parts.append(_p("box", Vector3(1.5, 0.22, 0.5), Vector3(x, 0.84, -2.95), Color(0.95, 0.88, 0.6)))
	for sx in [-1.0, 1.0]:
		parts.append(_p("box", Vector3(0.3, 3.4, 7.0), Vector3(sx * 5.85, 1.85, 0), wall))
		parts.append(_p("box", Vector3(0.36, 0.2, 7.2), Vector3(sx * 5.85, 3.5, 0), wall_d))
		for z in [-2.0, 1.0]:
			parts.append(_p("box", Vector3(0.4, 1.0, 0.9), Vector3(sx * 5.85, 2.0, z), Color(0.6, 0.85, 1.0)))
	for sx in [-5.6, -1.6, 1.6, 5.6]:
		parts.append(_p("box", Vector3(0.3, 3.6, 0.3), Vector3(sx, 1.9, 3.3), wall_d))
	parts.append(_p("box", Vector3(12.4, 0.35, 0.4), Vector3(0, 3.65, 3.3), wall_d))
	parts.append(_p("prism", Vector3(8.2, 2.2, 13.0), Vector3(0, 4.7, 0), roof, Vector3(0, 90, 0)))
	parts.append(_p("box", Vector3(13.0, 0.18, 0.3), Vector3(0, 5.8, 0), WHITE))
	for i in 6:
		parts.append(_p("box", Vector3(0.9, 0.08, 1.7), Vector3(-4.5 + i * 1.8, 3.0, 2.2), RED if i % 2 == 0 else WHITE, Vector3(-14, 0, 0)))
	parts.append(_p("box", Vector3(6.4, 1.0, 1.3), Vector3(0, 0.62, 0.7), WOOD))
	parts.append(_p("box", Vector3(6.6, 0.12, 1.5), Vector3(0, 1.17, 0.7), WOOD_D))
	parts.append(_p("box", Vector3(0.9, 0.8, 0.9), Vector3(-5.0, 0.55, 2.2), Color(0.85, 0.65, 0.4)))
	parts.append(_p("box", Vector3(0.7, 0.6, 0.7), Vector3(-5.0, 1.25, 2.2), Color(0.9, 0.72, 0.45), Vector3(0, 25, 0)))
	parts.append(_p("cyl", Vector3(0.9, 1.0, 0.9), Vector3(5.0, 0.62, 2.0), Color(0.6, 0.4, 0.25)))
	parts.append(_p("cyl", Vector3(0.92, 0.08, 0.92), Vector3(5.0, 1.14, 2.0), Color(0.35, 0.25, 0.18)))
	parts.append(_p("ball", Vector3(0.4, 0.4, 0.4), Vector3(0, 3.1, 0.4), Color(1.0, 0.9, 0.5)))
	return _cached("fish_hall", parts)


## Smokehouse: small brick hut with a chimney (door at +Z), drying-net poles beside it.
static func smokehouse() -> ArrayMesh:
	var parts: Array = []
	var brick := Color(0.8, 0.45, 0.32)
	parts.append(_p("box", Vector3(3.4, 2.4, 3.0), Vector3(0, 1.2, 0), brick))
	parts.append(_p("prism", Vector3(3.5, 1.3, 3.9), Vector3(0, 3.05, 0), Color(0.35, 0.3, 0.3), Vector3(0, 90, 0)))
	parts.append(_p("box", Vector3(0.7, 3.0, 0.7), Vector3(0.9, 3.0, -0.6), Color(0.62, 0.35, 0.26)))
	parts.append(_p("box", Vector3(0.9, 0.18, 0.9), Vector3(0.9, 4.55, -0.6), Color(0.3, 0.27, 0.27)))
	parts.append(_p("box", Vector3(0.9, 1.6, 0.1), Vector3(-0.6, 0.8, 1.52), WOOD_D))
	parts.append(_p("box", Vector3(0.6, 0.5, 0.1), Vector3(0.9, 1.5, 1.52), Color(0.6, 0.85, 1.0)))
	for i in 3:
		parts.append(_p("ball", Vector3(0.2, 0.34, 0.1), Vector3(0.55 + i * 0.25, 0.8, 1.54), Color(0.85, 0.55, 0.2)))
	for px in [3.0, 4.6, 6.2]:
		parts.append(_p("cyl", Vector3(0.14, 2.6, 0.14), Vector3(px, 1.3, 0.2), WOOD_D))
	for i in 2:
		parts.append(_p("box", Vector3(1.5, 1.2, 0.05), Vector3(3.8 + i * 1.6, 1.7, 0.2), Color(0.5, 0.75, 0.7), Vector3(0, 0, (i - 0.5) * 6.0)))
	parts.append(_p("box", Vector3(0.9, 0.6, 0.9), Vector3(-2.3, 0.3, 1.2), Color(0.85, 0.65, 0.4)))
	return _cached("smokehouse", parts)


## Small open rowboat (bow +Z), waterline y = 0, ~2.2 wide, 5 long.
static func rowboat() -> ArrayMesh:
	var parts: Array = []
	var hull := Color(0.9, 0.35, 0.25)
	parts.append(_p("box", Vector3(2.0, 0.5, 3.8), Vector3(0, 0.15, -0.2), hull))
	parts.append(_p("prism", Vector3(2.0, 1.2, 0.5), Vector3(0, 0.15, 2.05), hull, Vector3(90, 0, 0)))
	parts.append(_p("box", Vector3(2.2, 0.1, 3.9), Vector3(0, 0.45, -0.2), WHITE))
	parts.append(_p("box", Vector3(1.7, 0.06, 3.6), Vector3(0, 0.36, -0.2), Color(0.8, 0.62, 0.4)))
	parts.append(_p("box", Vector3(1.7, 0.1, 0.4), Vector3(0, 0.7, -0.8), WOOD_D))
	parts.append(_p("box", Vector3(1.7, 0.1, 0.4), Vector3(0, 0.7, 0.8), WOOD_D))
	return _cached("rowboat", parts)


## Fishing rod held by the player: handle at the origin, the rod points along +Z, ~2.4 m long.
static func rod() -> ArrayMesh:
	var parts: Array = []
	parts.append(_p("cyl", Vector3(0.06, 2.4, 0.06), Vector3(0, 0, 1.0), Color(0.55, 0.36, 0.2), Vector3(90, 0, 0)))
	parts.append(_p("cyl", Vector3(0.1, 0.5, 0.1), Vector3(0, 0, -0.1), Color(0.25, 0.25, 0.3), Vector3(90, 0, 0)))
	parts.append(_p("ball", Vector3(0.12, 0.12, 0.12), Vector3(0, -0.08, 0.3), Color(0.9, 0.85, 0.3)))
	return _cached("rod", parts)


static func rod_len() -> float:
	return 2.2


static func smoke_puff() -> Mesh:
	var s := SphereMesh.new()
	s.radius = 0.35
	s.height = 0.6
	s.radial_segments = 6
	s.rings = 3
	return s
