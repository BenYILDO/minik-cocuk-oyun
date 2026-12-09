extends RefCounted
## Static builders for the player house. Every level is its own Node3D ("L0".."L5") in
## house-local coordinates: origin = plot center at ground level, front door faces -X (west).
## gy: Callable(Vector2 local_xz) -> float local ground height (<= 0 usually).

const Props := preload("res://scripts/world/props.gd")

const MAX_LEVEL := 5
const BASE := 0.3      # top of the foundation slab / base of the walls
const WALL_H := 3.0
const PRICES: Array[int] = [100, 250, 500, 900, 1500]
const NAMES: Array[String] = ["Temel ve duvarlar", "Renkli çatı", "Kapı, pencere ve boya", "Bahçe ve veranda", "İkinci kat"]
const DESCS: Array[String] = [
	"Beton temel, dört duvar, kapı ve pencere boşlukları ve bir yatak.",
	"Renkli eğimli çatı ve yağmur oluğu.",
	"Gerçek kapı, çerçeveli pencereler, panjurlar, boya, basamak ve lamba.",
	"Çit, çiçek bahçesi, küçük ağaç, çatılı veranda, bank ve taş yol.",
	"İkinci kat, baca, balkon ve bayrak. Yeni harita açılır!",
]

static var _glass_mat: StandardMaterial3D = null


# ------------------------------------------------------------------ helpers

static func _new_level(n: String) -> Node3D:
	var lv := Node3D.new()
	lv.name = n
	var b := StaticBody3D.new()
	b.name = "Body"
	b.collision_layer = 1
	b.collision_mask = 1
	lv.add_child(b)
	return lv


static func _box(lv: Node3D, size: Vector3, m: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, solid: bool = false) -> MeshInstance3D:
	var mi := Props.add_box(lv, size, m, pos, rot_deg)
	if solid:
		_col(lv, size, Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), pos))
	return mi


static func _col(lv: Node3D, size: Vector3, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.transform = xf
	lv.get_child(0).add_child(cs)


static func _xbox(lv: Node3D, size: Vector3, m: Material, xf: Transform3D, solid: bool) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.transform = xf
	lv.add_child(mi)
	if solid:
		_col(lv, size, xf)


static func _xf(yaw_deg: float, pos: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), pos)


static func _glass() -> StandardMaterial3D:
	if _glass_mat == null:
		_glass_mat = StandardMaterial3D.new()
		_glass_mat.albedo_color = Color(0.62, 0.86, 1.0, 0.5)
		_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass_mat.roughness = 0.1
	return _glass_mat


## Wall along local X (centered), base at local y=0. holes: [[cx, w, y0, y1], ...] sorted by cx.
static func _wall(lv: Node3D, length: float, h: float, t: float, holes: Array, m: Material, xf: Transform3D, solid: bool) -> void:
	var pieces: Array = []
	var cursor := -length * 0.5
	for hole in holes:
		var c: float = hole[0]
		var w: float = hole[1]
		var y0: float = hole[2]
		var y1: float = hole[3]
		var l := c - w * 0.5
		var r := c + w * 0.5
		if l > cursor + 0.001:
			pieces.append([cursor, l, 0.0, h])
		if y0 > 0.001:
			pieces.append([l, r, 0.0, y0])
		if y1 < h - 0.001:
			pieces.append([l, r, y1, h])
		cursor = r
	if cursor < length * 0.5 - 0.001:
		pieces.append([cursor, length * 0.5, 0.0, h])
	for p in pieces:
		var size := Vector3(p[1] - p[0], p[3] - p[2], t)
		var center := Vector3((p[0] + p[1]) * 0.5, (p[2] + p[3]) * 0.5, 0.0)
		_xbox(lv, size, m, Transform3D(xf.basis, xf * center), solid)


static func _wall_set(lv: Node3D, defs: Array, m: Material, skin: bool, base_y: float, h: float) -> void:
	for d in defs:
		var xf: Transform3D = d["xf"]
		xf.origin.y = base_y
		var holes: Array = d["holes"]
		var len: float = d["len"]
		var t: float = d["t"]
		if skin:
			var sh: Array = []
			for hh in holes:
				var y0: float = hh[2]
				sh.append([hh[0], hh[1] - 0.04, 0.0 if y0 < 0.001 else y0 + 0.02, hh[3] - 0.02])
			_wall(lv, len + 0.08, h + 0.03, t + 0.08, sh, m, xf, false)
		else:
			_wall(lv, len, h, t, holes, m, xf, true)


static func _ground_walls() -> Array:
	return [
		{"xf": _xf(90, Vector3(-3.35, BASE, 0)), "len": 6.4, "t": 0.3, "out": -90.0,
			"holes": [[-2.1, 1.2, 1.1, 2.3], [0.0, 1.6, 0.0, 2.4], [2.1, 1.2, 1.1, 2.3]]},
		{"xf": _xf(90, Vector3(3.35, BASE, 0)), "len": 6.4, "t": 0.3, "out": 90.0,
			"holes": [[0.0, 1.4, 1.1, 2.3]]},
		{"xf": _xf(0, Vector3(0, BASE, -3.35)), "len": 7.0, "t": 0.3, "out": 180.0,
			"holes": [[0.0, 1.6, 1.1, 2.3]]},
		{"xf": _xf(0, Vector3(0, BASE, 3.35)), "len": 7.0, "t": 0.3, "out": 0.0,
			"holes": [[0.0, 1.6, 1.1, 2.3]]},
	]


## Frame + glass + shutters. pos = wall center plane point, yaw so that +Z points outward.
static func _window(lv: Node3D, pos: Vector3, yaw_deg: float, w: float, h: float, shutter_col: Color) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = yaw_deg
	lv.add_child(n)
	var white := Props.mat(Color(1, 1, 1))
	Props.add_box(n, Vector3(w + 0.2, 0.1, 0.4), white, Vector3(0, h * 0.5 + 0.05, 0))
	Props.add_box(n, Vector3(w + 0.3, 0.1, 0.5), white, Vector3(0, -h * 0.5 - 0.05, 0.08))
	for s in [-1.0, 1.0]:
		Props.add_box(n, Vector3(0.1, h, 0.4), white, Vector3(s * (w * 0.5 + 0.05), 0, 0))
	Props.add_box(n, Vector3(w, h, 0.05), _glass(), Vector3.ZERO)
	Props.add_box(n, Vector3(0.05, h, 0.08), white, Vector3.ZERO)
	Props.add_box(n, Vector3(w, 0.05, 0.08), white, Vector3.ZERO)
	var sm := Props.mat(shutter_col)
	for s in [-1.0, 1.0]:
		Props.add_box(n, Vector3(0.42, h, 0.06), sm, Vector3(s * (w * 0.5 + 0.1 + 0.21), 0, 0.2))
		for k in 3:
			Props.add_box(n, Vector3(0.34, 0.04, 0.09), Props.mat(shutter_col.darkened(0.2)), Vector3(s * (w * 0.5 + 0.31), (k - 1) * h * 0.28, 0.2))


static func _windows_for(lv: Node3D, defs: Array, base_y: float, shutter_col: Color) -> void:
	for d in defs:
		var xf: Transform3D = d["xf"]
		for hh in d["holes"]:
			var y0: float = hh[2]
			if y0 < 0.001:
				continue
			var local := Vector3(hh[0], (y0 + float(hh[3])) * 0.5, 0)
			var p: Vector3 = xf * local
			p.y = base_y + local.y
			_window(lv, p, d["out"], hh[1], float(hh[3]) - y0, shutter_col)


## Striped pitched roof (ridge along X). Returns the roof node (no collision).
static func _roof(lv: Node3D, center: Vector3, half: float, rise: float, len_x: float, stripes: int, c1: Color, c2: Color, gx: float, node_name: String) -> Node3D:
	var r := Node3D.new()
	r.name = node_name
	r.position = center
	lv.add_child(r)
	var slope := sqrt(half * half + rise * rise)
	var ang := rad_to_deg(atan2(rise, half))
	var sw := len_x / stripes
	for s in [1.0, -1.0]:
		for i in stripes:
			var x := -len_x * 0.5 + (i + 0.5) * sw
			var m := Props.mat(c1 if i % 2 == 0 else c2)
			Props.add_box(r, Vector3(sw, 0.18, slope + 0.1), m, Vector3(x, rise * 0.5 + 0.09, s * half * 0.5), Vector3(s * ang, 0, 0))
	Props.add_box(r, Vector3(len_x + 0.1, 0.16, 0.4), Props.mat(Color(1.0, 0.85, 0.25)), Vector3(0, rise + 0.12, 0))
	var prism := PrismMesh.new()
	prism.size = Vector3(half * 2.0, rise, 0.14)
	for s in [1.0, -1.0]:
		Props.add_mesh(r, prism, Props.mat(Color(0.98, 0.95, 0.86)), Vector3(s * gx, rise * 0.5, 0), Vector3(0, 90, 0))
	return r


static func _stake(lv: Node3D, p: Vector2, gy: Callable) -> void:
	# short stake driven into the ground (base 0.2 m below the surface)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.05
	cyl.bottom_radius = 0.07
	cyl.height = 0.9
	cyl.radial_segments = 6
	cyl.rings = 1
	var y: float = gy.call(p)
	Props.add_mesh(lv, cyl, Props.mat(Color(0.7, 0.5, 0.3)), Vector3(p.x, y + 0.25, p.y))
	Props.add_box(lv, Vector3(0.22, 0.12, 0.04), Props.mat(Color(1.0, 0.35, 0.2)), Vector3(p.x, y + 0.6, p.y))


## Hazard tape lying on the ground: a thin ribbon sampled every ~0.5 m along a->b, each point
## placed at ground height + 5 cm (follows the terrain), alternating yellow / black stripes.
static func _ground_tape(lv: Node3D, a: Vector2, b: Vector2, gy: Callable) -> void:
	var len := a.distance_to(b)
	var n := maxi(int(round(len / 0.5)), 1)
	var dir := (b - a) / len
	var side := Vector2(-dir.y, dir.x) * 0.09
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var norms := PackedVector3Array()
	var yellow := Color(1.0, 0.8, 0.2)
	var black := Color(0.15, 0.13, 0.1)
	for i in n:
		var p0 := a + dir * (len * float(i) / n)
		var p1 := a + dir * (len * float(i + 1) / n)
		var y0: float = float(gy.call(p0)) + 0.05
		var y1: float = float(gy.call(p1)) + 0.05
		var l0 := Vector3(p0.x + side.x, y0, p0.y + side.y)
		var r0 := Vector3(p0.x - side.x, y0, p0.y - side.y)
		var l1 := Vector3(p1.x + side.x, y1, p1.y + side.y)
		var r1 := Vector3(p1.x - side.x, y1, p1.y - side.y)
		var c := yellow if i % 2 == 0 else black
		for v in [l0, r0, l1, r0, r1, l1]:
			verts.append(v)
			cols.append(c)
			norms.append(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "GroundTape"
	mi.mesh = mesh
	var m := Props.mat(Color.WHITE, "", 0.9, true)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lv.add_child(mi)


# ------------------------------------------------------------------ public API

static func build(level: int, gy: Callable) -> Node3D:
	match level:
		0: return _l0(gy)
		1: return _l1()
		2: return _l2()
		3: return _l3()
		4: return _l4(gy)
		_: return _l5()


# ------------------------------------------------------------------ level 0: empty plot
static func _l0(gy: Callable) -> Node3D:
	var lv := _new_level("L0")
	for sx in [-6.0, 6.0]:
		for sz in [-6.0, 6.0]:
			_stake(lv, Vector2(sx, sz), gy)
	# tape lying on the ground along the plot edge (follows the terrain)
	_ground_tape(lv, Vector2(-6, -6), Vector2(6, -6), gy)
	_ground_tape(lv, Vector2(6, -6), Vector2(6, 6), gy)
	_ground_tape(lv, Vector2(6, 6), Vector2(-6, 6), gy)
	_ground_tape(lv, Vector2(-6, 6), Vector2(-6, -6), gy)
	# "for sale" sign, faces west
	var sg: float = gy.call(Vector2(-5.2, 3.5))
	var wood := Props.mat(Color(0.6, 0.4, 0.25))
	for sz in [-0.9, 0.9]:
		Props.add_box(lv, Vector3(0.14, 1.9, 0.14), wood, Vector3(-5.2, sg + 0.95, 3.5 + sz))
	Props.add_box(lv, Vector3(0.12, 1.0, 2.2), Props.mat(Color(1.0, 0.97, 0.85)), Vector3(-5.2, sg + 1.5, 3.5))
	Props.add_box(lv, Vector3(0.14, 0.12, 2.3), Props.mat(Color(0.9, 0.3, 0.25)), Vector3(-5.2, sg + 2.0, 3.5))
	var lab := Label3D.new()
	lab.text = "Satılık\nArsa"
	lab.font_size = 72
	lab.pixel_size = 0.008
	lab.modulate = Color(0.75, 0.15, 0.1)
	lab.outline_size = 0
	lab.position = Vector3(-5.3, sg + 1.5, 3.5)
	lab.rotation_degrees.y = -90.0
	lv.add_child(lab)
	return lv


# ------------------------------------------------------------------ level 1: slab + bare walls, no roof
static func _l1() -> Node3D:
	var lv := _new_level("L1")
	var slab := Props.mat(Color(0.72, 0.72, 0.75))
	_box(lv, Vector3(7.8, 1.7, 7.8), slab, Vector3(0, -0.55, 0), Vector3.ZERO, true)
	_box(lv, Vector3(0.6, 0.3, 2.0), slab, Vector3(-4.2, 0.15, 0), Vector3.ZERO, true)
	_box(lv, Vector3(6.5, 0.04, 6.5), Props.mat(Color(0.85, 0.65, 0.42)), Vector3(0, 0.32, 0))
	_wall_set(lv, _ground_walls(), Props.mat(Color(0.9, 0.84, 0.7)), false, BASE, WALL_H)
	# inside doormat (furniture, the starter bed and rugs are added by house.gd)
	_box(lv, Vector3(0.9, 0.02, 1.3), Props.mat(Color(0.85, 0.3, 0.35)), Vector3(-2.7, 0.35, 0))
	_box(lv, Vector3(0.7, 0.025, 1.1), Props.mat(Color(1.0, 0.85, 0.4)), Vector3(-2.7, 0.355, 0))
	return lv


# ------------------------------------------------------------------ level 2: colorful roof + gutter
static func _l2() -> Node3D:
	var lv := _new_level("L2")
	_roof(lv, Vector3(0, BASE + WALL_H, 0), 4.3, 2.2, 8.0, 8, Color(0.9, 0.28, 0.28), Color(1.0, 0.62, 0.2), 3.6, "Roof")
	var g := Node3D.new()
	g.name = "Gutter"
	lv.add_child(g)
	var gm := Props.mat(Color(0.6, 0.7, 0.8))
	var y := BASE + WALL_H - 0.08
	for s in [-1.0, 1.0]:
		Props.add_box(g, Vector3(8.0, 0.14, 0.2), gm, Vector3(0, y, s * 4.4))
		Props.add_box(g, Vector3(0.1, WALL_H, 0.1), gm, Vector3(s * 3.7, BASE + WALL_H * 0.5 - 0.08, 4.4))
		Props.add_box(g, Vector3(0.1, WALL_H, 0.1), gm, Vector3(s * 3.7, BASE + WALL_H * 0.5 - 0.08, -4.4))
	return lv


# ------------------------------------------------------------------ level 3: door, windows, paint, step, lamp
static func _l3() -> Node3D:
	var lv := _new_level("L3")
	var defs := _ground_walls()
	_wall_set(lv, defs, Props.mat(Color(1.0, 0.9, 0.55)), true, BASE, WALL_H)
	_windows_for(lv, defs, BASE, Color(0.25, 0.65, 0.6))
	# door frame + door (ajar)
	var white := Props.mat(Color(1, 1, 1))
	Props.add_box(lv, Vector3(0.4, 0.14, 1.9), white, Vector3(-3.35, BASE + 2.45, 0))
	for s in [-1.0, 1.0]:
		Props.add_box(lv, Vector3(0.4, 2.4, 0.12), white, Vector3(-3.35, BASE + 1.2, s * 0.86))
	var hinge := Node3D.new()
	hinge.position = Vector3(-3.4, BASE, -0.78)
	hinge.rotation_degrees.y = -80.0
	lv.add_child(hinge)
	Props.add_box(hinge, Vector3(0.08, 2.3, 1.5), Props.mat(Color(0.3, 0.5, 0.9)), Vector3(0, 1.15, 0.75))
	Props.add_box(hinge, Vector3(0.1, 0.5, 0.9), Props.mat(Color(0.22, 0.4, 0.78)), Vector3(0, 1.6, 0.75))
	var knob := SphereMesh.new()
	knob.radius = 0.07
	knob.height = 0.14
	knob.radial_segments = 6
	knob.rings = 3
	Props.add_mesh(hinge, knob, Props.mat_emissive(Color(1.0, 0.85, 0.2), 0.6), Vector3(-0.07, 1.0, 1.3))
	# front step + welcome mat
	_box(lv, Vector3(0.6, 0.1, 2.0), Props.mat(Color(0.85, 0.6, 0.4)), Vector3(-4.8, 0.05, 0), Vector3.ZERO, false)
	_box(lv, Vector3(0.7, 0.02, 1.0), Props.mat(Color(0.8, 0.25, 0.3)), Vector3(-4.2, 0.21, 0))
	# interior lamp
	var bulb := SphereMesh.new()
	bulb.radius = 0.2
	bulb.height = 0.4
	bulb.radial_segments = 8
	bulb.rings = 4
	Props.add_mesh(lv, bulb, Props.mat_emissive(Color(1.0, 0.9, 0.5), 2.0), Vector3(0, 3.0, 0))
	Props.add_box(lv, Vector3(0.03, 0.4, 0.03), Props.mat(Color(0.3, 0.3, 0.35)), Vector3(0, 3.2, 0))
	var light := OmniLight3D.new()
	light.name = "InteriorLamp"
	light.position = Vector3(0, 2.6, 0)
	light.light_color = Color(1.0, 0.85, 0.55)
	light.light_energy = 1.6
	light.omni_range = 9.0
	lv.add_child(light)
	return lv


# ------------------------------------------------------------------ level 4: garden, fence, porch
static func _l4(gy: Callable) -> Node3D:
	var lv := _new_level("L4")
	var wood := Props.mat(Color(0.98, 0.95, 0.88))
	# picket fence around the 12x12 plot with a gate gap on the west side
	var pxf: Array[Transform3D] = []
	var pick := BoxMesh.new()
	pick.size = Vector3(0.14, 0.95, 0.05)
	var sides: Array = [
		[Vector2(-6, -6), Vector2(6, -6)], [Vector2(-6, 6), Vector2(6, 6)],
		[Vector2(6, -6), Vector2(6, 6)],
		[Vector2(-6, -6), Vector2(-6, -1.3)], [Vector2(-6, 1.3), Vector2(-6, 6)],
	]
	for sd in sides:
		var a: Vector2 = sd[0]
		var b: Vector2 = sd[1]
		var len := a.distance_to(b)
		var dir := (b - a) / len
		var yaw := atan2(-dir.y, dir.x)
		var cnt := int(len / 0.4)
		for i in cnt + 1:
			var p := a + dir * (float(i) / cnt * len)
			var y: float = gy.call(p)
			pxf.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, y + 0.4, p.y)))
		var segs := maxi(int(len / 3.0), 1)
		for k in segs:
			var mid := a + dir * ((k + 0.5) * len / segs)
			var ym: float = gy.call(mid)
			var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, ym, mid.y))
			for ry in [0.35, 0.75]:
				var rx := xf
				rx.origin.y += ry
				_xbox(lv, Vector3(len / segs + 0.05, 0.08, 0.06), wood, rx, false)
		var cx := Transform3D(Basis(Vector3.UP, yaw), Vector3((a.x + b.x) * 0.5, gy.call((a + b) * 0.5) + 0.5, (a.y + b.y) * 0.5))
		_col(lv, Vector3(len, 1.0, 0.2), cx)
	lv.add_child(Props.make_multimesh(pick, wood, pxf))
	# gate posts
	for sz in [-1.3, 1.3]:
		var y: float = gy.call(Vector2(-6, sz))
		Props.add_box(lv, Vector3(0.22, 1.4, 0.22), Props.mat(Color(0.8, 0.6, 0.4)), Vector3(-6, y + 0.6, sz))
		Props.add_box(lv, Vector3(0.3, 0.1, 0.3), Props.mat(Color(0.9, 0.35, 0.3)), Vector3(-6, y + 1.35, sz))
	# flower beds
	var soil := Props.mat(Color(0.45, 0.3, 0.2))
	var beds: Array = [[Vector2(0, -4.9), Vector2(7, 0.9)], [Vector2(0, 4.9), Vector2(7, 0.9)], [Vector2(-4.8, -3.7), Vector2(1.4, 1.0)], [Vector2(-4.8, 3.7), Vector2(1.4, 1.0)]]
	var hxf: Array[Transform3D] = []
	var hcols: Array[Color] = []
	var sxf: Array[Transform3D] = []
	var pal: Array[Color] = [Color(1.0, 0.5, 0.7), Color(1.0, 0.9, 0.3), Color(1, 1, 1), Color(0.7, 0.5, 1.0), Color(1.0, 0.35, 0.35)]
	var idx := 0
	for bd in beds:
		var c: Vector2 = bd[0]
		var sz: Vector2 = bd[1]
		var y: float = gy.call(c)
		_box(lv, Vector3(sz.x, 0.25, sz.y), soil, Vector3(c.x, y + 0.1, c.y))
		var nx := int(sz.x / 0.55)
		for i in nx:
			for j in 2:
				var px := c.x - sz.x * 0.5 + (i + 0.5) * sz.x / nx
				var pz := c.y + (j - 0.5) * 0.4
				sxf.append(Transform3D(Basis.IDENTITY, Vector3(px, y + 0.4, pz)))
				hxf.append(Transform3D(Basis.IDENTITY, Vector3(px, y + 0.66, pz)))
				hcols.append(pal[idx % pal.size()])
				idx += 1
	var head := SphereMesh.new()
	head.radius = 0.16
	head.height = 0.32
	head.radial_segments = 6
	head.rings = 3
	var stem := CylinderMesh.new()
	stem.top_radius = 0.02
	stem.bottom_radius = 0.02
	stem.height = 0.5
	stem.radial_segments = 4
	stem.rings = 1
	var no_cols: Array[Color] = []
	lv.add_child(Props.make_multimesh(stem, Props.mat(Color(0.3, 0.65, 0.3)), sxf, no_cols))
	lv.add_child(Props.make_multimesh(head, Props.mat(Color.WHITE, "", 0.8, true), hxf, hcols))
	# small tree
	var tree := Props.make_tree(Color(0.4, 0.78, 0.35), false, 0.8)
	tree.position = Vector3(4.9, gy.call(Vector2(4.9, -3.2)), -3.2)
	lv.add_child(tree)
	# porch (floor, posts, roof, bench, front step)
	var porch := Props.mat(Color(0.8, 0.58, 0.38))
	_box(lv, Vector3(1.6, 0.3, 4.4), porch, Vector3(-4.7, 0.15, 0), Vector3.ZERO, true)
	_box(lv, Vector3(0.5, 0.15, 3.2), porch, Vector3(-5.75, 0.075, 0), Vector3.ZERO, true)
	for s in [-1.0, 1.0]:
		_box(lv, Vector3(0.16, 2.7, 0.16), Props.mat(Color(1, 1, 1)), Vector3(-5.4, 0.3 + 1.35, s * 2.1))
	var pr := _box(lv, Vector3(2.3, 0.12, 4.8), Props.mat(Color(0.95, 0.5, 0.25)), Vector3(-4.5, 3.0, 0), Vector3(0, 0, 8.5))
	pr.name = "PorchRoof"
	var bench := Props.make_bench()
	bench.position = Vector3(-4.7, 0.3, 1.7)
	bench.rotation_degrees.y = -90.0
	lv.add_child(bench)
	# stepping stones leading away from the gate (curve south-west so the mailbox stays clear)
	var stones: Array[Vector2] = [Vector2(-6.6, 0.5), Vector2(-7.3, 1.5), Vector2(-8.3, 2.2), Vector2(-9.4, 2.6)]
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.4
	cyl.bottom_radius = 0.4
	cyl.height = 0.08
	cyl.radial_segments = 8
	cyl.rings = 1
	for sp in stones:
		var y: float = gy.call(sp)
		Props.add_mesh(lv, cyl, Props.mat(Color(0.7, 0.68, 0.64)), Vector3(sp.x, y + 0.03, sp.y))
	return lv


## Moves lv's children [from..end] into lv/Upper (hidden while the player is inside the house).
static func _group_upper(lv: Node3D, from: int) -> void:
	var up := lv.get_node_or_null("Upper") as Node3D
	if up == null:
		up = Node3D.new()
		up.name = "Upper"
		lv.add_child(up)
	var moving: Array[Node] = []
	for i in range(from, lv.get_child_count()):
		var c := lv.get_child(i)
		if c != up:
			moving.append(c)
	for c in moving:
		lv.remove_child(c)
		up.add_child(c)


## Straight staircase along the south wall, rising toward +X (east): 12 steps of 0.267 m, the top step
## is flush with the deck (top_y). Local x in [-1.0, 3.2], z in [2.25, 3.2]. The foot (x=-1) is
## reached from the west/north. Collision = one smooth wedge (reliable for the kid's capsule);
## the visual steps sit on it.
static func _stairs(lv: Node3D, top_y: float) -> void:
	var n := 12
	var rise := (top_y - BASE) / float(n)
	var depth := 0.35
	var x_start := -1.0
	var wood := Props.mat(Color(0.82, 0.6, 0.38))
	var wood2 := Props.mat(Color(0.7, 0.48, 0.3))
	for i in range(1, n + 1):
		var h := rise * i
		var xc := x_start + depth * (float(i) - 0.5)
		_box(lv, Vector3(depth, h, 0.95), wood if i % 2 == 0 else wood2, Vector3(xc, BASE + h * 0.5, 2.725), Vector3.ZERO, false)
	# wedge collider: foot (x=-1, y=BASE) -> middle of the top step (x=3.025, y=top_y), then flat to the east wall
	var xm := x_start + depth * (float(n) - 0.5)
	var pts := PackedVector3Array()
	for z in [2.25, 3.2]:
		pts.append(Vector3(x_start, BASE, z))
		pts.append(Vector3(3.2, BASE, z))
		pts.append(Vector3(3.2, top_y, z))
		pts.append(Vector3(xm, top_y, z))
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = sh
	cs.name = "StairsWedge"
	lv.get_child(0).add_child(cs)
	var run := xm - x_start
	var ang := rad_to_deg(atan2(top_y - BASE, run))
	var rail := Props.mat(Color(0.95, 0.95, 0.95))
	var mid := Vector3(x_start + run * 0.5, BASE + (top_y - BASE) * 0.5 + 0.95, 2.28)
	Props.add_box(lv, Vector3(sqrt(run * run + pow(top_y - BASE, 2.0)), 0.07, 0.07), rail, mid, Vector3(0, 0, ang))
	for i in [1, 4, 8, 12]:
		var xc := x_start + depth * (float(i) - 0.5)
		Props.add_box(lv, Vector3(0.06, 0.95, 0.06), rail, Vector3(xc, BASE + rise * i + 0.475, 2.28))


# ------------------------------------------------------------------ level 5: second floor, chimney, balcony, flag
static func _l5() -> Node3D:
	var lv := _new_level("L5")
	var deck_y := BASE + WALL_H
	# deck with a stairwell hole (x -1.0..3.2, z 2.25..3.2) over the staircase
	var dm := Props.mat(Color(0.95, 0.5, 0.25))
	var dy := deck_y + 0.1
	for pc in [[-4.0, -1.0, -4.3, 4.3], [-1.0, 4.0, -4.3, 2.25], [-1.0, 4.0, 3.2, 4.3], [3.2, 4.0, 2.25, 3.2]]:
		var dx0: float = pc[0]
		var dx1: float = pc[1]
		var dz0: float = pc[2]
		var dz1: float = pc[3]
		_box(lv, Vector3(dx1 - dx0, 0.2, dz1 - dz0), dm, Vector3((dx0 + dx1) * 0.5, dy, (dz0 + dz1) * 0.5), Vector3.ZERO, true)
	_stairs(lv, deck_y + 0.2)
	var upper_from := lv.get_child_count()
	var fy := deck_y + 0.2
	var cx := 0.6
	var h2 := 2.5
	var defs: Array = [
		{"xf": _xf(90, Vector3(cx - 2.175, fy, 0)), "len": 4.1, "t": 0.25, "out": -90.0, "holes": [[0.0, 1.2, 0.0, 2.1]]},
		{"xf": _xf(90, Vector3(cx + 2.175, fy, 0)), "len": 4.1, "t": 0.25, "out": 90.0, "holes": [[0.0, 1.2, 0.0, 2.1]]},
		{"xf": _xf(0, Vector3(cx, fy, -2.175)), "len": 4.6, "t": 0.25, "out": 180.0, "holes": [[0.0, 1.4, 0.9, 2.0]]},
		{"xf": _xf(0, Vector3(cx, fy, 2.175)), "len": 4.6, "t": 0.25, "out": 0.0, "holes": [[0.0, 1.4, 0.9, 2.0]]},
	]
	_wall_set(lv, defs, Props.mat(Color(0.95, 0.78, 0.82)), false, fy, h2)
	_wall_set(lv, defs, Props.mat(Color(0.95, 0.78, 0.82)), true, fy, h2)
	_windows_for(lv, defs, fy - 0.0, Color(0.25, 0.65, 0.6))
	# balcony glass door (west wall) frame
	var white := Props.mat(Color(1, 1, 1))
	Props.add_box(lv, Vector3(0.3, 0.1, 1.4), white, Vector3(cx - 2.175, fy + 2.15, 0))
	for s in [-1.0, 1.0]:
		Props.add_box(lv, Vector3(0.3, 2.1, 0.1), white, Vector3(cx - 2.175, fy + 1.05, s * 0.65))
	Props.add_box(lv, Vector3(0.04, 2.1, 1.2), _glass(), Vector3(cx - 2.175, fy + 1.05, 0))
	Props.add_box(lv, Vector3(4.2, 0.04, 4.2), Props.mat(Color(0.85, 0.65, 0.42)), Vector3(cx, fy + 0.02, 0))
	# roof of the second floor
	_roof(lv, Vector3(cx, fy + h2, 0), 2.9, 1.5, 5.4, 5, Color(0.25, 0.55, 0.9), Color(0.4, 0.75, 0.95), 2.35, "Roof2")
	# chimney
	var brick := Props.mat(Color(0.8, 0.38, 0.32))
	Props.add_box(lv, Vector3(0.7, 1.9, 0.7), brick, Vector3(1.8, 7.35 + 0.1, -0.9))
	Props.add_box(lv, Vector3(0.92, 0.14, 0.92), Props.mat(Color(0.75, 0.74, 0.7)), Vector3(1.8, 8.4, -0.9))
	var smoke := CPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.position = Vector3(1.8, 8.55, -0.9)
	smoke.amount = 14
	smoke.lifetime = 3.0
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	sm.radial_segments = 6
	sm.rings = 3
	smoke.mesh = sm
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.92, 0.92, 0.95, 0.7)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.vertex_color_use_as_albedo = true
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke.material_override = smat
	smoke.direction = Vector3(0.3, 1, 0)
	smoke.spread = 12.0
	smoke.initial_velocity_min = 0.8
	smoke.initial_velocity_max = 1.2
	smoke.gravity = Vector3(0.25, 0.3, 0)
	smoke.scale_amount_min = 0.7
	smoke.scale_amount_max = 1.2
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.8))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	smoke.color_ramp = grad
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.5))
	sc.add_point(Vector2(1, 2.0))
	smoke.scale_amount_curve = sc
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lv.add_child(smoke)
	# 2nd floor lamp + rug
	var up_light := OmniLight3D.new()
	up_light.name = "UpperLamp"
	up_light.position = Vector3(cx, fy + 2.0, 0)
	up_light.light_color = Color(1.0, 0.85, 0.6)
	up_light.light_energy = 1.0
	up_light.omni_range = 5.0
	lv.add_child(up_light)
	var up_rug := CylinderMesh.new()
	up_rug.top_radius = 1.1
	up_rug.bottom_radius = 1.1
	up_rug.height = 0.02
	up_rug.radial_segments = 16
	up_rug.rings = 1
	Props.add_mesh(lv, up_rug, Props.mat(Color(0.5, 0.7, 0.95)), Vector3(cx, fy + 0.06, 0))
	_group_upper(lv, upper_from)
	# balcony railing around the deck
	var rail := Props.mat(Color(1, 1, 1))
	var ry := fy
	var hx := 3.85
	var hz := 4.15
	for s in [-1.0, 1.0]:
		Props.add_box(lv, Vector3(2 * hx, 0.08, 0.08), rail, Vector3(0, ry + 0.95, s * hz))
		Props.add_box(lv, Vector3(2 * hx, 0.05, 0.05), rail, Vector3(0, ry + 0.5, s * hz))
		Props.add_box(lv, Vector3(0.08, 0.08, 2 * hz), rail, Vector3(s * hx, ry + 0.95, 0))
		Props.add_box(lv, Vector3(0.05, 0.05, 2 * hz), rail, Vector3(s * hx, ry + 0.5, 0))
	var post := BoxMesh.new()
	post.size = Vector3(0.08, 0.95, 0.08)
	var pxf: Array[Transform3D] = []
	for i in 9:
		var x := -hx + i * (2 * hx / 8.0)
		pxf.append(Transform3D(Basis.IDENTITY, Vector3(x, ry + 0.475, -hz)))
		pxf.append(Transform3D(Basis.IDENTITY, Vector3(x, ry + 0.475, hz)))
	for k in 1 + 8:
		var z := -hz + k * (2 * hz / 8.0)
		if k > 0 and k < 8:
			pxf.append(Transform3D(Basis.IDENTITY, Vector3(-hx, ry + 0.475, z)))
			pxf.append(Transform3D(Basis.IDENTITY, Vector3(hx, ry + 0.475, z)))
	lv.add_child(Props.make_multimesh(post, rail, pxf))
	# flag on the second roof (west gable apex)
	var flag_from := lv.get_child_count()
	var top := fy + h2 + 1.5
	var pole := CylinderMesh.new()
	pole.top_radius = 0.03
	pole.bottom_radius = 0.04
	pole.height = 1.6
	pole.radial_segments = 6
	pole.rings = 1
	Props.add_mesh(lv, pole, Props.mat(Color(0.85, 0.85, 0.88)), Vector3(cx - 2.3, top + 0.7, 0))
	var flag := Node3D.new()
	flag.name = "Flag"
	flag.position = Vector3(cx - 2.3, top + 1.2, 0)
	lv.add_child(flag)
	Props.add_box(flag, Vector3(0.04, 0.3, 0.9), Props.mat(Color(0.9, 0.2, 0.25)), Vector3(0, 0.15, 0.45))
	Props.add_box(flag, Vector3(0.04, 0.3, 0.9), Props.mat(Color(1, 1, 1)), Vector3(0, -0.15, 0.45))
	_group_upper(lv, flag_from)
	return lv
