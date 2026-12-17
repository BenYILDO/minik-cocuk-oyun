extends RefCounted
## Low-poly boat chain meshes. Every function returns ONE vertex-coloured ArrayMesh (one draw call), drawn with
## the shared vertex-colour material (Props.mat(WHITE, "", 0.9, true)).
## Boats: bow +Z, waterline y = 0. Boathouse: origin = floor centre, door at local +Z.
## const BoatModel := preload("res://scripts/features/boat/boat_model.gd")

const Cosmetics := preload("res://scripts/features/store/cosmetics.gd")
const AnimalModel := preload("res://scripts/features/animals/animal_model.gd")

const WOOD := Color(0.78, 0.55, 0.32)
const WOOD_L := Color(0.88, 0.68, 0.42)
const WOOD_D := Color(0.52, 0.34, 0.2)
const WHITE := Color(0.98, 0.97, 0.94)
const RED := Color(0.9, 0.24, 0.2)
const BLUE := Color(0.22, 0.48, 0.85)
const YELLOW := Color(0.98, 0.8, 0.2)
const GREY := Color(0.6, 0.62, 0.66)
const DARK := Color(0.18, 0.18, 0.22)
const SIL := Color(0.55, 0.55, 0.58)          # missing part silhouette

static var _cache: Dictionary = {}


## Mesh accumulator: primitives (AnimalModel kinds) + raw double-sided triangles (sails, stripes).
class Builder:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()

	func prim(kind: String, size: Vector3, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO) -> void:
		var p: Dictionary = AnimalModel.part(kind, size, pos, col, rot)
		var xf: Transform3D = p["xf"]
		var nb := xf.basis.inverse().transposed()
		var arr: Array = AnimalModel._prim_mesh(kind).get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var base := verts.size()
		for i in v.size():
			verts.append(xf * v[i])
			norms.append((nb * n[i]).normalized())
			cols.append(col)
		for i in ix:
			idx.append(base + i)

	## Double-sided flat triangle.
	func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
		var n := (b - a).cross(c - a).normalized()
		for side in 2:
			var base := verts.size()
			var nn := n if side == 0 else -n
			verts.append_array(PackedVector3Array([a, b, c]))
			norms.append_array(PackedVector3Array([nn, nn, nn]))
			cols.append_array(PackedColorArray([col, col, col]))
			if side == 0:
				idx.append_array(PackedInt32Array([base, base + 2, base + 1]))
			else:
				idx.append_array(PackedInt32Array([base, base + 1, base + 2]))

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
		tri(a, b, c, col)
		tri(a, c, d, col)

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		if verts.size() > 0:
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return m


static func vmat() -> StandardMaterial3D:
	var Props := load("res://scripts/world/props.gd")
	return Props.mat(Color.WHITE, "", 0.9, true)


# ================================================================ boats
## Hull of width w, length l (bow +Z). `trim` = rim colour, `band` = optional side band colour.
static func _hull(b: Builder, w: float, l: float, h: float, body: Color, trim: Color, band: Color, inner: Color) -> void:
	var body_l := l * 0.72
	var zc := -l * 0.5 + body_l * 0.5          # body box centre (stern at -l/2)
	var bow_l := l - body_l
	# keel / bottom (narrower)
	b.prim("box", Vector3(w * 0.62, h * 0.4, body_l * 0.92), Vector3(0, -h * 0.25, zc), body.darkened(0.12))
	# sides
	b.prim("box", Vector3(w, h * 0.75, body_l), Vector3(0, h * 0.3, zc), body)
	# bow wedge (prism apex -> +Z)
	b.prim("prism", Vector3(w, bow_l * 2.0, h * 0.75), Vector3(0, h * 0.3, zc + body_l * 0.5 + bow_l * 0.0), body, Vector3(90, 0, 0))
	b.prim("prism", Vector3(w * 0.62, bow_l * 1.6, h * 0.4), Vector3(0, -h * 0.25, zc + body_l * 0.46), body.darkened(0.12), Vector3(90, 0, 0))
	# hollow look: darker floor just below the rim
	b.prim("box", Vector3(w * 0.84, 0.04, body_l * 0.94), Vector3(0, h * 0.66, zc), inner)
	b.prim("prism", Vector3(w * 0.8, bow_l * 1.6, 0.04), Vector3(0, h * 0.66, zc + body_l * 0.48), inner, Vector3(90, 0, 0))
	# rim (gunwale)
	var rt := 0.1
	for sx: float in [-1.0, 1.0]:
		b.prim("box", Vector3(rt, 0.12, body_l), Vector3(sx * (w * 0.5 - rt * 0.4), h * 0.7, zc), trim)
		# rim along the bow edges
		var a := Vector3(sx * (w * 0.5 - rt * 0.4), h * 0.7, zc + body_l * 0.5)
		var tip := Vector3(0, h * 0.72, zc + body_l * 0.5 + bow_l * 0.98)
		var mid := (a + tip) * 0.5
		var ang := rad_to_deg(atan2(tip.x - a.x, tip.z - a.z))
		b.prim("box", Vector3(rt, 0.12, a.distance_to(tip) + 0.05), mid, trim, Vector3(0, ang, 0))
	b.prim("box", Vector3(w, 0.14, rt * 1.6), Vector3(0, h * 0.7, -l * 0.5 + 0.05), trim)
	if band.a > 0.0:
		for sx: float in [-1.0, 1.0]:
			b.prim("box", Vector3(0.03, h * 0.18, body_l * 0.98), Vector3(sx * w * 0.505, h * 0.42, zc), band)
	# plank lines on the sides
	for sx: float in [-1.0, 1.0]:
		b.prim("box", Vector3(0.025, 0.035, body_l * 0.96), Vector3(sx * w * 0.505, h * 0.12, zc), body.darkened(0.2))
	# seats (thwarts)
	for k in 2:
		b.prim("box", Vector3(w * 0.84, 0.07, 0.3), Vector3(0, h * 0.55, zc - body_l * 0.22 + k * body_l * 0.42), WOOD_L)


static func _oars(b: Builder, w: float, h: float, col: Color) -> void:
	for sx: float in [-1.0, 1.0]:
		b.prim("cyl", Vector3(0.06, 1.9, 0.06), Vector3(sx * (w * 0.5 + 0.12), h * 0.62, 0.1), col, Vector3(78, 0, sx * -12))
		b.prim("box", Vector3(0.05, 0.2, 0.55), Vector3(sx * (w * 0.5 + 0.32), h * 0.43, 0.98), col, Vector3(-12, 0, sx * -12))


static func _eyes(b: Builder, w: float, h: float, z: float) -> void:
	for sx: float in [-1.0, 1.0]:
		b.prim("ball", Vector3(0.26, 0.26, 0.12), Vector3(sx * w * 0.36, h * 0.38, z), Color.WHITE, Vector3(0, sx * 32, 0))
		b.prim("ball", Vector3(0.13, 0.13, 0.08), Vector3(sx * w * 0.38, h * 0.38, z + 0.06), DARK, Vector3(0, sx * 32, 0))


## Right-triangle sail in the YZ plane: luff at z = z0 from y0 to y0 + hgt, foot length `foot` toward -Z.
## Optional stripes alternate c1 / c2 in `n` horizontal bands.
static func _sail(b: Builder, z0: float, y0: float, hgt: float, foot: float, c1: Color, c2: Color, n: int, x: float = 0.0) -> void:
	var rainbow := Cosmetics.sail_is_rainbow()
	if rainbow:
		n = Cosmetics.RAINBOW.size()
	for i in n:
		var ya := y0 + hgt * float(i) / n
		var yb := y0 + hgt * float(i + 1) / n
		var la := foot * (1.0 - float(i) / n)
		var lb := foot * (1.0 - float(i + 1) / n)
		var col := Cosmetics.RAINBOW[i] if rainbow else (c1 if i % 2 == 0 else c2)
		if lb <= 0.001:
			b.tri(Vector3(x, ya, z0), Vector3(x, ya, z0 - la), Vector3(x, yb, z0), col)
		else:
			b.quad(Vector3(x, ya, z0), Vector3(x, ya, z0 - la), Vector3(x, yb, z0 - lb), Vector3(x, yb, z0), col)


## Front jib: triangle from the mast top to the bow tip.
static func _jib(b: Builder, top: Vector3, bow: Vector3, foot_z: float, col: Color) -> void:
	b.tri(top, Vector3(0, bow.y, bow.z), Vector3(0, bow.y, foot_z), col)


static func _flag(b: Builder, top: Vector3, col: Color) -> void:
	b.tri(top, top + Vector3(0, -0.36, 0), top + Vector3(0, -0.18, -0.62), col)


## level 1 sandal, 2 sailboat, 3 cabin sailboat. `paint` = chosen paint colour (rim / band).
static func boat(level: int, paint: Color) -> ArrayMesh:
	var key := "boat_%d_%s" % [level, paint.to_html(false)]
	if level >= 2 and Cosmetics.sail_is_rainbow():
		key += "_rainbow"
	if _cache.has(key):
		return _cache[key]
	var b := Builder.new()
	match level:
		2:
			var w := 1.7
			var l := 3.8
			var h := 0.75
			_hull(b, w, l, h, WOOD, paint, Color(0, 0, 0, 0), WOOD_D)
			_oars(b, w, h, WOOD_L)
			var mast_h := 3.2
			b.prim("cyl", Vector3(0.11, mast_h, 0.11), Vector3(0, h * 0.6 + mast_h * 0.5, 0.35), WOOD_D)
			b.prim("cyl", Vector3(0.15, 0.08, 0.15), Vector3(0, h * 0.6 + mast_h * 0.86, 0.35), GREY)
			b.prim("cyl", Vector3(0.07, 1.7, 0.07), Vector3(0, h + 0.55, -0.45), WOOD_D, Vector3(90, 0, 0))
			_sail(b, 0.28, h + 0.62, mast_h * 0.78, 1.55, WHITE, WHITE.darkened(0.04), 2)
			var top := Vector3(0, h * 0.6 + mast_h * 0.84, 0.42)
			_jib(b, top, Vector3(0, h + 0.55, l * 0.48), 0.5, WHITE.darkened(0.03))
			_flag(b, Vector3(0, h * 0.6 + mast_h + 0.02, 0.35), RED)
			_eyes(b, w, h, l * 0.39)
		3:
			var w := 2.1
			var l := 4.6
			var h := 0.9
			_hull(b, w, l, h, WOOD, RED, BLUE, WOOD_D)
			# second (red) band + iron bow tip
			for sx: float in [-1.0, 1.0]:
				b.prim("box", Vector3(0.03, h * 0.07, l * 0.7), Vector3(sx * w * 0.507, h * 0.25, -l * 0.5 + l * 0.36), RED)
			b.prim("prism", Vector3(w * 0.5, 0.7, h * 0.7), Vector3(0, h * 0.25, l * 0.47), GREY, Vector3(90, 0, 0))
			# cabin at the stern
			b.prim("box", Vector3(1.2, 0.95, 1.1), Vector3(0, h + 0.4, -1.35), WOOD_L)
			b.prim("box", Vector3(1.4, 0.12, 1.3), Vector3(0, h + 0.92, -1.35), WOOD_D)
			b.prim("box", Vector3(0.5, 0.4, 0.04), Vector3(0, h + 0.5, -0.78), Color(0.25, 0.4, 0.6))
			for sx: float in [-1.0, 1.0]:
				b.prim("box", Vector3(0.04, 0.36, 0.42), Vector3(sx * 0.61, h + 0.5, -1.35), Color(0.25, 0.4, 0.6))
			# lantern on an arm
			b.prim("box", Vector3(0.05, 0.05, 0.4), Vector3(0.45, h + 1.05, -0.65), DARK)
			b.prim("box", Vector3(0.2, 0.28, 0.2), Vector3(0.45, h + 0.88, -0.48), YELLOW.lightened(0.3))
			b.prim("box", Vector3(0.24, 0.05, 0.24), Vector3(0.45, h + 1.04, -0.48), DARK)
			# life ring on the cabin side
			b.prim("cyl", Vector3(0.5, 0.08, 0.5), Vector3(0.66, h + 0.35, -1.35), WHITE, Vector3(0, 0, 90))
			for k in 4:
				var a := k * TAU / 4.0 + PI * 0.25
				b.prim("box", Vector3(0.09, 0.14, 0.14), Vector3(0.71, h + 0.35 + sin(a) * 0.2, -1.35 + cos(a) * 0.2), RED)
			# rudder
			b.prim("box", Vector3(0.08, 0.9, 0.42), Vector3(0, h * 0.2, -l * 0.5 - 0.15), WOOD_D)
			var mast_h := 4.0
			b.prim("cyl", Vector3(0.13, mast_h, 0.13), Vector3(0, h * 0.6 + mast_h * 0.5, 0.4), WOOD_D)
			for yy: float in [0.45, 0.86]:
				b.prim("cyl", Vector3(0.18, 0.08, 0.18), Vector3(0, h * 0.6 + mast_h * yy, 0.4), GREY)
			b.prim("cyl", Vector3(0.08, 1.9, 0.08), Vector3(0, h + 1.15, -0.5), WOOD_D, Vector3(90, 0, 0))
			_sail(b, 0.32, h + 1.22, mast_h * 0.68, 1.75, RED, WHITE, 6)
			var top := Vector3(0, h * 0.6 + mast_h * 0.84, 0.46)
			# striped jib: two triangles
			b.tri(top, Vector3(0, h + 0.7, l * 0.47), Vector3(0, h + 0.7, 0.55), WHITE)
			b.tri(top, (top + Vector3(0, h + 0.7, l * 0.47)) * 0.5, (top + Vector3(0, h + 0.7, 0.55)) * 0.5, RED)
			_flag(b, Vector3(0, h * 0.6 + mast_h + 0.02, 0.4), RED)
			_eyes(b, w, h, l * 0.4)
		_:
			var w := 1.5
			var l := 3.3
			var h := 0.66
			_hull(b, w, l, h, WOOD, WOOD_D.lerp(paint, 0.55), Color(0, 0, 0, 0), WOOD_D)
			_oars(b, w, h, YELLOW)
			_eyes(b, w, h, l * 0.37)
	var m := b.mesh()
	_cache[key] = m
	return m


## Unbuilt boat on the cradle: keel + ribs, more ribs/planks as parts arrive (0..5 parts done).
static func skeleton(done: int) -> ArrayMesh:
	var key := "skel_%d" % done
	if _cache.has(key):
		return _cache[key]
	var b := Builder.new()
	b.prim("box", Vector3(0.18, 0.18, 3.3), Vector3(0, -0.2, 0), WOOD_D)
	b.prim("box", Vector3(0.14, 1.0, 0.14), Vector3(0, 0.25, 1.6), WOOD_D, Vector3(-18, 0, 0))
	b.prim("box", Vector3(0.14, 0.9, 0.14), Vector3(0, 0.2, -1.6), WOOD_D)
	var ribs := 5
	for i in ribs:
		var z := -1.2 + i * 0.6
		var half := 0.72 * (1.0 - absf(z) / 2.6)
		for sx: float in [-1.0, 1.0]:
			b.prim("box", Vector3(0.08, 0.8, 0.08), Vector3(sx * half, 0.18, z), WOOD, Vector3(0, 0, sx * -22))
		b.prim("box", Vector3(half * 2.0, 0.07, 0.08), Vector3(0, -0.15, z), WOOD)
	# planks appear with progress
	for k in mini(done, 3):
		var y := -0.05 + k * 0.22
		for sx: float in [-1.0, 1.0]:
			b.prim("box", Vector3(0.05, 0.16, 2.6), Vector3(sx * (0.62 + k * 0.06), y, 0), WOOD_L)
	var m := b.mesh()
	_cache[key] = m
	return m


## Trailer (tow bar at +Z, wheels at z = 0). The boat sits on it at y = TRAILER_DECK.
const TRAILER_DECK := 0.95
static func trailer() -> ArrayMesh:
	if _cache.has("trailer"):
		return _cache["trailer"]
	var b := Builder.new()
	for sx: float in [-1.0, 1.0]:
		b.prim("box", Vector3(0.14, 0.14, 3.2), Vector3(sx * 0.62, 0.55, -0.2), YELLOW)
		b.prim("cyl", Vector3(0.62, 0.26, 0.62), Vector3(sx * 0.88, 0.31, 0.0), DARK, Vector3(0, 0, 90))
		b.prim("cyl", Vector3(0.32, 0.28, 0.32), Vector3(sx * 0.9, 0.31, 0.0), YELLOW, Vector3(0, 0, 90))
		b.prim("box", Vector3(0.32, 0.1, 0.62), Vector3(sx * 0.88, 0.67, 0.0), GREY)
		b.prim("box", Vector3(0.16, 0.12, 0.08), Vector3(sx * 0.62, 0.55, -1.82), RED)
		b.prim("box", Vector3(0.28, 0.3, 0.12), Vector3(sx * 0.38, 0.78, -0.6), GREY)
		b.prim("box", Vector3(0.28, 0.3, 0.12), Vector3(sx * 0.38, 0.78, 0.7), GREY)
	b.prim("box", Vector3(1.4, 0.12, 0.14), Vector3(0, 0.55, -1.75), YELLOW)
	b.prim("box", Vector3(1.4, 0.12, 0.14), Vector3(0, 0.55, 0.9), YELLOW)
	# A-frame tow bar
	for sx: float in [-1.0, 1.0]:
		b.prim("box", Vector3(0.12, 0.12, 1.5), Vector3(sx * 0.3, 0.55, 1.95), YELLOW, Vector3(0, sx * -18, 0))
	b.prim("box", Vector3(0.14, 0.14, 0.5), Vector3(0, 0.55, 2.75), GREY)
	b.prim("ball", Vector3(0.16, 0.16, 0.16), Vector3(0, 0.6, 3.0), GREY)
	var m := b.mesh()
	_cache["trailer"] = m
	return m


# ================================================================ boathouse
const WALL_H := 3.2
const WALL_T := 0.25
const DOOR_W := 3.6
const DOOR_H := 2.7
const WALL_COL := Color(0.55, 0.78, 0.92)
const TRIM_COL := Color(0.98, 0.97, 0.94)
const ROOF_COL := Color(0.9, 0.36, 0.25)


## Shell: floor slab, walls with a wide door gap at +Z, windows, trim, sign. (Roof is separate so it can hide.)
static func boathouse_shell(w: float, d: float) -> ArrayMesh:
	var key := "bh_shell_%d_%d" % [int(w * 10), int(d * 10)]
	if _cache.has(key):
		return _cache[key]
	var b := Builder.new()
	var hx := w * 0.5
	var hz := d * 0.5
	# floor slab (goes 1.2 m down so uneven ground never shows a gap) + plank floor
	b.prim("box", Vector3(w + 0.6, 1.3, d + 0.6), Vector3(0, -0.6, 0), Color(0.72, 0.68, 0.62))
	b.prim("box", Vector3(w - 0.3, 0.04, d - 0.3), Vector3(0, 0.07, 0), WOOD_L)
	for i in 6:
		b.prim("box", Vector3(0.03, 0.045, d - 0.4), Vector3(-hx + 0.8 + i * (w - 1.6) / 5.0, 0.075, 0), WOOD)
	# apron in front of the door (slab ramp)
	b.prim("box", Vector3(DOOR_W + 1.0, 0.3, 2.4), Vector3(0, -0.1, hz + 1.4), Color(0.72, 0.68, 0.62))
	# back + side walls
	b.prim("box", Vector3(w, WALL_H, WALL_T), Vector3(0, WALL_H * 0.5, -hz + WALL_T * 0.5), WALL_COL)
	for sx: float in [-1.0, 1.0]:
		b.prim("box", Vector3(WALL_T, WALL_H, d), Vector3(sx * (hx - WALL_T * 0.5), WALL_H * 0.5, 0), WALL_COL)
	# front wall: two pieces + lintel
	var side_w := (w - DOOR_W) * 0.5
	for sx: float in [-1.0, 1.0]:
		b.prim("box", Vector3(side_w, WALL_H, WALL_T), Vector3(sx * (hx - side_w * 0.5), WALL_H * 0.5, hz - WALL_T * 0.5), WALL_COL)
	b.prim("box", Vector3(DOOR_W, WALL_H - DOOR_H, WALL_T), Vector3(0, DOOR_H + (WALL_H - DOOR_H) * 0.5, hz - WALL_T * 0.5), WALL_COL)
	# vertical board lines (outside)
	for i in 7:
		var x := -hx + 0.6 + i * (w - 1.2) / 6.0
		b.prim("box", Vector3(0.04, WALL_H - 0.2, 0.03), Vector3(x, WALL_H * 0.5, -hz - 0.01), WALL_COL.darkened(0.15))
	for sx: float in [-1.0, 1.0]:
		for i in 5:
			var z := -hz + 1.0 + i * (d - 2.0) / 4.0
			b.prim("box", Vector3(0.03, WALL_H - 0.2, 0.04), Vector3(sx * (hx + 0.01), WALL_H * 0.5, z), WALL_COL.darkened(0.15))
	# corner posts + top trim + door frame
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.prim("box", Vector3(0.34, WALL_H + 0.1, 0.34), Vector3(sx * hx, WALL_H * 0.5, sz * hz), TRIM_COL)
		b.prim("box", Vector3(0.2, DOOR_H, 0.36), Vector3(sx * (DOOR_W * 0.5 + 0.08), DOOR_H * 0.5, hz), TRIM_COL)
		b.prim("box", Vector3(0.12, 0.14, d), Vector3(sx * (hx + 0.04), WALL_H - 0.05, 0), TRIM_COL)
	b.prim("box", Vector3(DOOR_W + 0.36, 0.2, 0.36), Vector3(0, DOOR_H + 0.08, hz), TRIM_COL)
	b.prim("box", Vector3(w, 0.14, 0.12), Vector3(0, WALL_H - 0.05, -hz - 0.04), TRIM_COL)
	# open door leaves folded against the front wall
	for sx: float in [-1.0, 1.0]:
		b.prim("box", Vector3(DOOR_W * 0.5 - 0.1, DOOR_H - 0.15, 0.08), Vector3(sx * (DOOR_W * 0.5 + DOOR_W * 0.25 + 0.15), DOOR_H * 0.5, hz + 0.2), RED)
		b.prim("box", Vector3(DOOR_W * 0.5 - 0.3, 0.1, 0.1), Vector3(sx * (DOOR_W * 0.5 + DOOR_W * 0.25 + 0.15), DOOR_H * 0.5, hz + 0.25), WHITE, Vector3(0, 0, sx * 38))
	# side windows (outside + inside face)
	for sx: float in [-1.0, 1.0]:
		for z: float in [-2.0, 1.8]:
			b.prim("box", Vector3(0.32, 1.0, 1.3), Vector3(sx * hx, 1.75, z), TRIM_COL)
			b.prim("box", Vector3(0.36, 0.8, 1.1), Vector3(sx * hx, 1.75, z), Color(0.55, 0.82, 1.0))
	var m := b.mesh()
	_cache[key] = m
	return m


## Gable roof (ridge along Z) with gable triangles; overhangs the walls.
static func boathouse_roof(w: float, d: float) -> ArrayMesh:
	var key := "bh_roof_%d_%d" % [int(w * 10), int(d * 10)]
	if _cache.has(key):
		return _cache[key]
	var b := Builder.new()
	var hx := w * 0.5 + 0.5
	var hz := d * 0.5 + 0.5
	var rise := 2.0
	var y0 := WALL_H
	var slope := atan2(rise, hx)
	var len_s := sqrt(hx * hx + rise * rise)
	for sx: float in [-1.0, 1.0]:
		b.prim("box", Vector3(len_s + 0.1, 0.16, d + 1.0), Vector3(sx * hx * 0.5, y0 + rise * 0.5, 0), ROOF_COL,
			Vector3(0, 0, rad_to_deg(-sx * slope)))
		# shingle rows
		for k in 3:
			var t := 0.25 + k * 0.25
			b.prim("box", Vector3(0.06, 0.06, d + 1.02), Vector3(sx * hx * t, y0 + rise * (1.0 - t) + 0.1, 0), ROOF_COL.darkened(0.15))
	b.prim("box", Vector3(0.3, 0.22, d + 1.1), Vector3(0, y0 + rise + 0.04, 0), ROOF_COL.darkened(0.2))
	var gw := w * 0.5
	for sz: float in [-1.0, 1.0]:
		var z := sz * (d * 0.5 - 0.05)
		b.tri(Vector3(-gw, y0, z), Vector3(gw, y0, z), Vector3(0, y0 + rise * (gw / hx), z), WALL_COL.lightened(0.1))
		# round gable window
		b.prim("cyl", Vector3(0.6, 0.06, 0.6), Vector3(0, y0 + 0.7, z + sz * 0.05), TRIM_COL, Vector3(90, 0, 0))
		b.prim("cyl", Vector3(0.45, 0.08, 0.45), Vector3(0, y0 + 0.7, z + sz * 0.06), Color(0.55, 0.82, 1.0), Vector3(90, 0, 0))
	var m := b.mesh()
	_cache[key] = m
	return m


## Interior: workbench + tool wall + parts shelf (5 parts, grey when missing), cradle, old chest.
## `have` = part id -> bool (placed on the bench), `chest_open`.
static func boathouse_interior(w: float, d: float, have: Dictionary, chest_open: bool, paint: Color) -> ArrayMesh:
	var b := Builder.new()
	var hx := w * 0.5
	var hz := d * 0.5
	# workbench along the left wall
	var bx := -hx + 0.75
	b.prim("box", Vector3(1.0, 0.12, 3.2), Vector3(bx, 0.95, -1.2), WOOD_L)
	for sz: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			b.prim("box", Vector3(0.1, 0.9, 0.1), Vector3(bx + sx * 0.4, 0.47, -1.2 + sz * 1.45), WOOD_D)
	b.prim("box", Vector3(0.9, 0.06, 3.0), Vector3(bx, 0.3, -1.2), WOOD)
	# pegboard + tools above the bench
	b.prim("box", Vector3(0.06, 1.3, 3.2), Vector3(-hx + WALL_T + 0.03, 1.9, -1.2), WOOD.darkened(0.05))
	b.prim("box", Vector3(0.05, 0.5, 0.08), Vector3(-hx + 0.34, 2.0, -2.2), WOOD_D)
	b.prim("box", Vector3(0.08, 0.14, 0.3), Vector3(-hx + 0.34, 2.28, -2.2), GREY)
	b.prim("box", Vector3(0.05, 0.6, 0.08), Vector3(-hx + 0.34, 1.95, -1.6), WOOD_D)
	b.prim("box", Vector3(0.04, 0.08, 0.5), Vector3(-hx + 0.34, 2.28, -1.6), GREY)
	b.prim("cyl", Vector3(0.35, 0.05, 0.35), Vector3(-hx + 0.33, 2.0, -0.6), GREY, Vector3(0, 0, 90))
	# parts laid out on the bench (z from -2.5 to 0.1)
	var z0 := -2.4
	var dz := 0.62
	# wood: plank stack
	var c_wood := WOOD_L if bool(have.get("wood", false)) else SIL
	for k in 3:
		b.prim("box", Vector3(0.5, 0.07, 0.55), Vector3(bx, 1.05 + k * 0.075, z0), c_wood if k % 2 == 0 else c_wood.darkened(0.1), Vector3(0, k * 8, 0))
	# rope coil
	var c_rope := Color(0.9, 0.82, 0.55) if bool(have.get("rope", false)) else SIL
	b.prim("cyl", Vector3(0.38, 0.14, 0.38), Vector3(bx, 1.08, z0 + dz), c_rope)
	b.prim("cyl", Vector3(0.16, 0.16, 0.16), Vector3(bx, 1.1, z0 + dz), c_rope.darkened(0.25))
	# nail box
	var c_nail := Color(0.85, 0.3, 0.25) if bool(have.get("nails", false)) else SIL
	b.prim("box", Vector3(0.36, 0.2, 0.28), Vector3(bx, 1.1, z0 + dz * 2), c_nail)
	b.prim("box", Vector3(0.3, 0.03, 0.22), Vector3(bx, 1.21, z0 + dz * 2), GREY if bool(have.get("nails", false)) else SIL)
	# oars leaning on the bench edge
	var c_oar := YELLOW if bool(have.get("oar", false)) else SIL
	for k in 2:
		b.prim("box", Vector3(0.06, 0.06, 0.9), Vector3(bx - 0.15 + k * 0.25, 1.06, z0 + dz * 3), c_oar)
		b.prim("box", Vector3(0.18, 0.04, 0.28), Vector3(bx - 0.15 + k * 0.25, 1.06, z0 + dz * 3 + 0.5), c_oar)
	# paint bucket
	var c_paint := paint if bool(have.get("paint", false)) else SIL
	b.prim("cyl", Vector3(0.3, 0.32, 0.3), Vector3(bx, 1.17, z0 + dz * 4), GREY if bool(have.get("paint", false)) else SIL)
	b.prim("cyl", Vector3(0.26, 0.03, 0.26), Vector3(bx, 1.34, z0 + dz * 4), c_paint)
	# cradle under the boat (centre of the room, boat along Z)
	for z: float in [-1.0, 1.0]:
		b.prim("box", Vector3(1.6, 0.35, 0.3), Vector3(0.4, 0.25, z), WOOD_D)
		for sx: float in [-1.0, 1.0]:
			b.prim("box", Vector3(0.2, 0.3, 0.3), Vector3(0.4 + sx * 0.7, 0.55, z), WOOD_D)
	# old chest (back right corner)
	var cx := hx - 0.9
	var cz := -hz + 0.9
	var chest := Color(0.6, 0.38, 0.22)
	b.prim("box", Vector3(1.0, 0.55, 0.65), Vector3(cx, 0.36, cz), chest)
	b.prim("box", Vector3(1.04, 0.08, 0.69), Vector3(cx, 0.45, cz), YELLOW)
	if chest_open:
		b.prim("box", Vector3(1.0, 0.1, 0.65), Vector3(cx, 0.95, cz - 0.4), chest.darkened(0.1), Vector3(-75, 0, 0))
		b.prim("box", Vector3(0.6, 0.04, 0.4), Vector3(cx, 0.65, cz), Color(0.96, 0.9, 0.7))
	else:
		b.prim("box", Vector3(1.04, 0.22, 0.69), Vector3(cx, 0.74, cz), chest.darkened(0.1))
		b.prim("box", Vector3(0.16, 0.2, 0.05), Vector3(cx, 0.6, cz + 0.36), YELLOW)
	# rope coil + buoy decorations, lamp on the back wall
	b.prim("cyl", Vector3(0.6, 0.12, 0.6), Vector3(hx - 0.6, 0.15, 1.6), Color(0.9, 0.82, 0.55))
	b.prim("cyl", Vector3(0.6, 0.1, 0.6), Vector3(hx - WALL_T - 0.06, 1.9, 0.4), WHITE, Vector3(0, 0, 90))
	b.prim("box", Vector3(0.3, 0.3, 0.1), Vector3(0.0, 2.6, -hz + WALL_T + 0.06), YELLOW.lightened(0.3))
	return b.mesh()


## Empty lot before the boathouse is built: corner stakes, rope, lumber pile and a sign post.
static func plot_marker(w: float, d: float) -> ArrayMesh:
	var key := "bh_plot_%d_%d" % [int(w * 10), int(d * 10)]
	if _cache.has(key):
		return _cache[key]
	var b := Builder.new()
	var hx := w * 0.5
	var hz := d * 0.5
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.prim("box", Vector3(0.14, 0.9, 0.14), Vector3(sx * hx, 0.45, sz * hz), WOOD_D)
			b.prim("box", Vector3(0.18, 0.12, 0.18), Vector3(sx * hx, 0.92, sz * hz), RED)
	for sz: float in [-1.0, 1.0]:
		b.prim("box", Vector3(w, 0.04, 0.04), Vector3(0, 0.75, sz * hz), Color(1.0, 0.9, 0.3))
	for sx: float in [-1.0, 1.0]:
		b.prim("box", Vector3(0.04, 0.04, d), Vector3(sx * hx, 0.75, 0), Color(1.0, 0.9, 0.3))
	for k in 4:
		b.prim("box", Vector3(2.4, 0.18, 0.3), Vector3(-1.0, 0.1 + k * 0.18, -1.5 + (k % 2) * 0.1), WOOD_L if k % 2 == 0 else WOOD)
	# sign with a boat picture
	b.prim("box", Vector3(0.12, 1.6, 0.12), Vector3(0.0, 0.8, hz + 0.3), WOOD_D)
	b.prim("box", Vector3(1.4, 0.9, 0.08), Vector3(0.0, 1.6, hz + 0.36), WOOD_L)
	b.prim("box", Vector3(0.8, 0.2, 0.04), Vector3(0.0, 1.4, hz + 0.41), BLUE)
	b.tri(Vector3(-0.05, 1.52, hz + 0.43), Vector3(-0.05, 1.92, hz + 0.43), Vector3(0.3, 1.52, hz + 0.43), WHITE)
	var m := b.mesh()
	_cache[key] = m
	return m


## Concrete slipway slab (length along +Z, from y = 0 at z = 0 sloping into the water), local mesh.
static func ramp(len: float, wdt: float) -> ArrayMesh:
	var key := "ramp_%d_%d" % [int(len * 10), int(wdt * 10)]
	if _cache.has(key):
		return _cache[key]
	var b := Builder.new()
	b.prim("box", Vector3(wdt, 0.3, len), Vector3(0, -0.15, len * 0.5), Color(0.78, 0.76, 0.72))
	for i in int(len / 1.2):
		b.prim("box", Vector3(wdt - 0.2, 0.04, 0.12), Vector3(0, 0.01, 0.6 + i * 1.2), Color(0.66, 0.64, 0.6))
	for sx: float in [-1.0, 1.0]:
		b.prim("box", Vector3(0.2, 0.25, len), Vector3(sx * (wdt * 0.5 + 0.1), 0.0, len * 0.5), YELLOW)
	var m := b.mesh()
	_cache[key] = m
	return m


## Pier lantern post ("İskele Feneri"); lamp ball is separate (emissive material when lit).
static func lamp_post() -> ArrayMesh:
	if _cache.has("lamp_post"):
		return _cache["lamp_post"]
	var b := Builder.new()
	b.prim("cyl", Vector3(0.5, 0.3, 0.5), Vector3(0, 0.15, 0), DARK)
	b.prim("cyl", Vector3(0.18, 2.8, 0.18), Vector3(0, 1.6, 0), Color(0.2, 0.42, 0.7))
	b.prim("cyl", Vector3(0.62, 0.12, 0.62), Vector3(0, 3.0, 0), DARK)
	for k in 4:
		var a := k * TAU / 4.0 + PI * 0.25
		b.prim("box", Vector3(0.05, 0.6, 0.05), Vector3(cos(a) * 0.24, 3.35, sin(a) * 0.24), DARK)
	b.prim("cone", Vector3(0.74, 0.4, 0.74), Vector3(0, 3.85, 0), RED)
	b.prim("ball", Vector3(0.14, 0.14, 0.14), Vector3(0, 4.1, 0), YELLOW)
	var m := b.mesh()
	_cache["lamp_post"] = m
	return m


## Small lumber pile for the windmill wood trade.
static func wood_pile() -> ArrayMesh:
	if _cache.has("wood_pile"):
		return _cache["wood_pile"]
	var b := Builder.new()
	for k in 3:
		for i in 3 - k:
			b.prim("cyl", Vector3(0.45, 2.2, 0.45), Vector3(-0.45 + i * 0.46 + k * 0.23, 0.23 + k * 0.4, 0), WOOD if (i + k) % 2 == 0 else WOOD_L, Vector3(0, 0, 90))
	for k in 3:
		b.prim("box", Vector3(1.8, 0.1, 0.4), Vector3(0.2, 0.06 + k * 0.11, 1.0), WOOD_L if k % 2 == 0 else WOOD)
	b.prim("box", Vector3(0.1, 1.3, 0.1), Vector3(-1.4, 0.65, 0.4), WOOD_D)
	b.prim("box", Vector3(0.9, 0.6, 0.06), Vector3(-1.4, 1.25, 0.46), WOOD_L)
	b.prim("box", Vector3(0.5, 0.12, 0.04), Vector3(-1.4, 1.25, 0.5), YELLOW)
	var m := b.mesh()
	_cache["wood_pile"] = m
	return m


## Shipyard marker on island 2 until P4's building exists: slipway beams, half boat ribs, sign.
static func shipyard_marker() -> ArrayMesh:
	if _cache.has("shipyard"):
		return _cache["shipyard"]
	var b := Builder.new()
	for sx: float in [-1.0, 1.0]:
		b.prim("box", Vector3(0.3, 0.25, 6.0), Vector3(sx * 0.9, 0.12, 0), WOOD_D)
	for k in 4:
		b.prim("box", Vector3(2.4, 0.18, 0.3), Vector3(0, 0.3, -2.2 + k * 1.5), WOOD)
	b.prim("box", Vector3(0.14, 1.8, 0.14), Vector3(2.2, 0.9, 2.6), WOOD_D)
	b.prim("box", Vector3(1.4, 0.8, 0.08), Vector3(2.2, 1.7, 2.66), WOOD_L)
	b.prim("box", Vector3(0.8, 0.18, 0.04), Vector3(2.2, 1.55, 2.71), RED)
	b.tri(Vector3(2.15, 1.65, 2.73), Vector3(2.15, 2.0, 2.73), Vector3(2.45, 1.65, 2.73), WHITE)
	for k in 3:
		b.prim("box", Vector3(1.6, 0.12, 0.3), Vector3(-2.4, 0.08 + k * 0.13, 1.6), WOOD_L if k % 2 == 0 else WOOD)
	var m := b.mesh()
	_cache["shipyard"] = m
	return m
