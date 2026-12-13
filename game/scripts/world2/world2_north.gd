extends RefCounted
## Island 2 north half (HIKAYE 3.1): fishermen's village, fish hall shell, smokehouse + nets, shipyard,
## apple orchard + hives, lookout hill, north-east sailing pier. Every structure is ONE merged vertex-coloured
## mesh (see w2_kit.gd) + simple box colliders. Called by world2_builder.gd (stage "_build_north").
## `w` = the world2 builder node (height API, POI table, solids list, markers go under it).

const Kit := preload("res://scripts/world2/w2_kit.gd")
const Props := preload("res://scripts/world/props.gd")

const WOOD := Color(0.74, 0.5, 0.3)
const WOOD_D := Color(0.5, 0.33, 0.2)
const STONE := Color(0.64, 0.62, 0.58)
const GLASS := Color(0.6, 0.88, 0.95)
const WARM := Color(1.0, 0.92, 0.58)

const HUTS: Array = [
	{"pos": Vector2(-43.0, -29.0), "wall": Color(0.9, 0.32, 0.28), "roof": Color(0.42, 0.26, 0.22)},
	{"pos": Vector2(-44.0, -19.0), "wall": Color(0.3, 0.52, 0.85), "roof": Color(0.9, 0.9, 0.92)},
	{"pos": Vector2(-30.0, -34.0), "wall": Color(0.98, 0.8, 0.3), "roof": Color(0.7, 0.3, 0.2)},
	{"pos": Vector2(-24.0, -26.0), "wall": Color(0.28, 0.68, 0.6), "roof": Color(0.35, 0.3, 0.3)},
]
const NET_POLES: Array = [Vector2(-31.0, 1.5), Vector2(-33.5, 5.5), Vector2(-30.0, 9.5)]

var w: Variant
var mat: StandardMaterial3D
var root: Node3D
var cols: StaticBody3D


func build(world: Node3D) -> void:
	w = world
	mat = Props.mat(Color.WHITE, "", 0.9, true)
	root = Node3D.new()
	root.name = "North"
	w.add_child(root)
	cols = StaticBody3D.new()
	cols.name = "NorthColliders"
	cols.collision_layer = 1
	cols.collision_mask = 1
	root.add_child(cols)
	_village()
	_fish_hall()
	_smokehouse()
	_shipyard()
	_orchard()
	_viewpoint()
	_north_dock()


# ---------------------------------------------------------------- helpers

func _gy(x: float, z: float) -> float:
	return w.get_height_at(x, z)


func _face(from: Vector2, to: Vector2) -> float:
	return atan2(to.x - from.x, to.y - from.y)


func _fwd(yaw: float) -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


func _right(yaw: float) -> Vector2:
	return Vector2(cos(yaw), -sin(yaw))


func _solid(center: Vector2, half: Vector2, yaw: float, height: float = 3.0) -> void:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(half.x * 2.0, height, half.y * 2.0)
	cs.shape = bx
	cs.position = Vector3(center.x, _gy(center.x, center.y) + height * 0.5, center.y)
	cs.rotation.y = yaw
	cols.add_child(cs)
	var hx := absf(cos(yaw)) * half.x + absf(sin(yaw)) * half.y
	var hz := absf(sin(yaw)) * half.x + absf(cos(yaw)) * half.y
	w.solids.append(Rect2(center.x - hx, center.y - hz, hx * 2.0, hz * 2.0))


func _marker(nm: String, x: float, z: float, y: float = INF) -> Marker3D:
	var m := Marker3D.new()
	m.name = nm
	m.position = Vector3(x, _gy(x, z) if y == INF else y, z)
	w.add_child(m)
	return m


func _emit(parts: Array, nm: String, shadow: bool = true) -> MeshInstance3D:
	var mi := Kit.mesh_node(parts, nm, mat)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


func _p(kind: String, size: Vector3, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO) -> Dictionary:
	return Kit.part(kind, size, pos, col, rot)


# ---------------------------------------------------------------- small models (local space, y = 0 ground, door/front +Z)

func _hut(wall: Color, roof: Color) -> Array:
	var ww := 3.6
	var dd := 3.2
	var hh := 2.2
	var out: Array = []
	out.append(_p("box", Vector3(ww + 0.25, 0.3, dd + 0.25), Vector3(0, 0.15, 0), STONE.darkened(0.15)))
	out.append(_p("box", Vector3(ww, hh, dd), Vector3(0, 0.3 + hh * 0.5, 0), wall))
	out.append(_p("prism", Vector3(ww + 0.9, 1.5, dd + 0.9), Vector3(0, 0.3 + hh + 0.75, 0), roof))
	out.append(_p("box", Vector3(0.9, 1.5, 0.12), Vector3(0.6, 0.3 + 0.75, dd * 0.5 + 0.03), WOOD_D))
	out.append(_p("box", Vector3(1.5, 0.16, 0.7), Vector3(0.6, 0.08, dd * 0.5 + 0.35), STONE))
	out.append(_p("box", Vector3(0.7, 0.6, 0.12), Vector3(-0.95, 1.7, dd * 0.5 + 0.03), WARM))
	out.append(_p("box", Vector3(0.12, 0.6, 0.7), Vector3(ww * 0.5 + 0.03, 1.7, 0.0), WARM))
	out.append(_p("box", Vector3(0.12, 0.6, 0.7), Vector3(-ww * 0.5 - 0.03, 1.7, 0.0), WARM))
	out.append(_p("box", Vector3(0.55, 1.1, 0.55), Vector3(ww * 0.5 - 0.7, 3.35, -0.6), Color(0.55, 0.3, 0.25)))
	return out


func _bench() -> Array:
	return [
		_p("box", Vector3(1.8, 0.1, 0.5), Vector3(0, 0.5, 0), WOOD),
		_p("box", Vector3(1.8, 0.45, 0.08), Vector3(0, 0.85, -0.23), WOOD, Vector3(-8, 0, 0)),
		_p("box", Vector3(0.1, 0.5, 0.45), Vector3(-0.75, 0.25, 0), WOOD_D),
		_p("box", Vector3(0.1, 0.5, 0.45), Vector3(0.75, 0.25, 0), WOOD_D),
	]


func _well() -> Array:
	return [
		_p("cyl", Vector3(1.7, 0.9, 1.7), Vector3(0, 0.45, 0), STONE),
		_p("cyl", Vector3(1.2, 0.04, 1.2), Vector3(0, 0.88, 0), Color(0.25, 0.55, 0.75)),
		_p("box", Vector3(0.14, 1.9, 0.14), Vector3(-0.8, 1.2, 0), WOOD_D),
		_p("box", Vector3(0.14, 1.9, 0.14), Vector3(0.8, 1.2, 0), WOOD_D),
		_p("prism", Vector3(2.3, 0.8, 1.7), Vector3(0, 2.55, 0), Color(0.78, 0.35, 0.25), Vector3(0, 90, 0)),
		_p("cyl", Vector3(0.12, 1.8, 0.12), Vector3(0, 1.85, 0), WOOD, Vector3(0, 0, 90)),
		_p("cyl", Vector3(0.35, 0.4, 0.35), Vector3(0.0, 1.45, 0), Color(0.55, 0.4, 0.25)),
	]


func _barrel(col: Color = WOOD_D) -> Array:
	return [_p("cyl", Vector3(0.7, 0.9, 0.7), Vector3(0, 0.45, 0), col), _p("cyl", Vector3(0.74, 0.1, 0.74), Vector3(0, 0.5, 0), STONE.darkened(0.4))]


func _crate(col: Color = WOOD) -> Array:
	return [_p("box", Vector3(0.8, 0.7, 0.8), Vector3(0, 0.35, 0), col), _p("box", Vector3(0.84, 0.1, 0.84), Vector3(0, 0.7, 0), col.darkened(0.2))]


# ---------------------------------------------------------------- village

func _village() -> void:
	var c: Vector2 = w.poi["village_square"]
	var parts: Array = []
	for i in HUTS.size():
		var hd: Dictionary = HUTS[i]
		var pos: Vector2 = hd["pos"]
		var yaw := _face(pos, c)
		parts.append_array(Kit.place(_hut(hd["wall"], hd["roof"]), Vector3(pos.x, _gy(pos.x, pos.y), pos.y), yaw))
		_solid(pos, Vector2(1.95, 1.75), yaw, 3.5)
		var door := pos + _fwd(yaw) * 3.1 + _right(yaw) * 0.6
		_marker("villager_home_%d" % i, door.x, door.y)
		# a barrel + crate beside each door
		var side := pos + _fwd(yaw) * 2.3 - _right(yaw) * 1.9
		parts.append_array(Kit.place(_barrel() if i % 2 == 0 else _crate(), Vector3(side.x, _gy(side.x, side.y), side.y), yaw))
	parts.append_array(Kit.place(_well(), Vector3(c.x, _gy(c.x, c.y), c.y), 0.0))
	_solid(c, Vector2(0.95, 0.95), 0.0, 1.0)
	for bp in [Vector2(3.0, 3.0), Vector2(-3.2, -2.6)]:
		var bpos: Vector2 = c + bp
		var byaw := _face(bpos, c)
		parts.append_array(Kit.place(_bench(), Vector3(bpos.x, _gy(bpos.x, bpos.y), bpos.y), byaw))
		_solid(bpos, Vector2(0.95, 0.35), byaw, 0.9)
	# washing line between two huts' side
	var wl := c + Vector2(5.5, -5.5)
	for k in 2:
		var px := wl.x + k * 3.6
		parts.append(_p("cyl", Vector3(0.14, 2.2, 0.14), Vector3(px, _gy(px, wl.y) + 1.1, wl.y), WOOD_D))
	var lx := wl.x + 1.8
	parts.append(_p("box", Vector3(3.6, 0.04, 0.04), Vector3(lx, _gy(lx, wl.y) + 2.1, wl.y), WOOD_D))
	var cl: Array[Color] = [Color(0.95, 0.35, 0.35), Color(0.98, 0.9, 0.4), Color(0.4, 0.7, 0.95)]
	for k in 3:
		parts.append(_p("box", Vector3(0.5, 0.6, 0.03), Vector3(lx - 1.1 + k * 1.1, _gy(lx, wl.y) + 1.75, wl.y), cl[k]))
	_emit(parts, "VillageMesh")


# ---------------------------------------------------------------- fish hall (outer shell)

func _fish_hall() -> void:
	var c: Vector2 = w.poi["fish_hall"]
	var yaw := PI * 0.5
	var ww := 14.0
	var dd := 7.0
	var hh := 3.0
	var l: Array = []
	l.append(_p("box", Vector3(ww + 0.4, 0.3, dd + 0.4), Vector3(0, 0.15, 0), STONE.darkened(0.25)))
	l.append(_p("box", Vector3(ww, hh, dd), Vector3(0, 0.3 + hh * 0.5, 0), Color(0.78, 0.55, 0.34)))
	l.append(_p("prism", Vector3(dd + 1.2, 2.3, ww + 1.2), Vector3(0, 0.3 + hh + 1.15, 0), Color(0.42, 0.27, 0.2), Vector3(0, 90, 0)))
	# two aquarium windows + big door in the long front wall (+Z)
	for sx in [-4.2, 4.2]:
		l.append(_p("box", Vector3(3.2, 1.7, 0.14), Vector3(sx, 1.85, dd * 0.5 + 0.04), GLASS))
		l.append(_p("box", Vector3(3.5, 0.14, 0.2), Vector3(sx, 0.95, dd * 0.5 + 0.1), WOOD_D))
		l.append(_p("box", Vector3(3.5, 0.14, 0.2), Vector3(sx, 2.75, dd * 0.5 + 0.1), WOOD_D))
		l.append(_p("ball", Vector3(0.8, 0.4, 0.2), Vector3(sx - 0.5, 1.8, dd * 0.5 + 0.14), Color(1.0, 0.6, 0.2)))
		l.append(_p("cone", Vector3(0.35, 0.3, 0.35), Vector3(sx - 1.0, 1.8, dd * 0.5 + 0.14), Color(1.0, 0.6, 0.2), Vector3(0, 0, 90)))
		l.append(_p("ball", Vector3(0.55, 0.28, 0.2), Vector3(sx + 0.7, 1.35, dd * 0.5 + 0.14), Color(0.95, 0.9, 0.4)))
	l.append(_p("box", Vector3(1.8, 2.3, 0.16), Vector3(0, 0.3 + 1.15, dd * 0.5 + 0.04), WOOD_D))
	l.append(_p("box", Vector3(2.6, 0.2, 0.9), Vector3(0, 0.1, dd * 0.5 + 0.55), STONE))
	# sign board with a fish
	l.append(_p("box", Vector3(3.4, 0.7, 0.16), Vector3(0, 3.0, dd * 0.5 + 0.14), Color(0.25, 0.5, 0.85)))
	l.append(_p("ball", Vector3(1.0, 0.45, 0.2), Vector3(-0.2, 3.0, dd * 0.5 + 0.28), Color(1.0, 0.85, 0.3)))
	l.append(_p("cone", Vector3(0.45, 0.4, 0.4), Vector3(0.5, 3.0, dd * 0.5 + 0.28), Color(1.0, 0.85, 0.3), Vector3(0, 0, -90)))
	# crates + barrels at the side, hanging lamp posts
	var side := [[-6.0, 4.3, 0], [-5.0, 4.6, 1], [5.5, 4.4, 0], [6.4, 4.2, 1]]
	for s in side:
		l.append_array(Kit.place(_crate(Color(0.6, 0.75, 0.9)) if s[2] == 0 else _barrel(), Vector3(s[0], 0.0, s[1]), s[0] * 0.3))
	var parts := Kit.place(l, Vector3(c.x, _gy(c.x, c.y), c.y), yaw)
	_emit(parts, "FishHallMesh")
	_solid(c, Vector2(ww * 0.5, dd * 0.5), yaw, 4.0)
	var door := c + _fwd(yaw) * (dd * 0.5 + 2.0)
	w.poi["fish_hall_door"] = door
	_marker("FishHallDoor", door.x, door.y)


# ---------------------------------------------------------------- smokehouse + net poles

func _smokehouse() -> void:
	var c: Vector2 = w.poi["smokehouse"]
	var l: Array = []
	l.append(_p("box", Vector3(3.4, 0.3, 3.4), Vector3(0, 0.15, 0), STONE.darkened(0.2)))
	l.append(_p("box", Vector3(3.0, 2.3, 3.0), Vector3(0, 1.45, 0), Color(0.6, 0.45, 0.32)))
	l.append(_p("prism", Vector3(4.0, 1.3, 4.0), Vector3(0, 3.1 + 0.15, 0), Color(0.3, 0.28, 0.3)))
	l.append(_p("box", Vector3(0.8, 1.6, 0.12), Vector3(-0.6, 1.1, 1.53), Color(0.2, 0.15, 0.15)))
	l.append(_p("box", Vector3(0.7, 3.2, 0.7), Vector3(0.9, 3.0, -0.8), STONE))
	l.append(_p("box", Vector3(0.9, 0.2, 0.9), Vector3(0.9, 4.7, -0.8), STONE.darkened(0.25)))
	l.append(_p("box", Vector3(0.6, 0.5, 0.12), Vector3(0.7, 1.6, 1.53), Color(1.0, 0.55, 0.2)))   # fire glow window
	# fish drying on a rack at the side
	l.append(_p("box", Vector3(0.1, 1.6, 0.1), Vector3(2.2, 0.8, 1.2), WOOD_D))
	l.append(_p("box", Vector3(0.1, 1.6, 0.1), Vector3(2.2, 0.8, -0.2), WOOD_D))
	l.append(_p("box", Vector3(0.12, 0.1, 1.6), Vector3(2.2, 1.6, 0.5), WOOD_D))
	for k in 3:
		l.append(_p("ball", Vector3(0.18, 0.45, 0.1), Vector3(2.2, 1.35, 0.1 + k * 0.4), Color(0.85, 0.65, 0.35)))
	l.append_array(Kit.place(_crate(), Vector3(-2.2, 0, 1.4), 0.3))
	var wp := Vector3(c.x, _gy(c.x, c.y), c.y)
	var parts := Kit.place(l, wp, 0.0)
	# net poles + sagging nets (world space)
	for i in NET_POLES.size():
		var pp: Vector2 = NET_POLES[i]
		var py := _gy(pp.x, pp.y)
		parts.append(_p("cyl", Vector3(0.22, 3.4, 0.22), Vector3(pp.x, py + 1.7, pp.y), WOOD_D))
		parts.append(_p("ball", Vector3(0.3, 0.3, 0.3), Vector3(pp.x, py + 3.45, pp.y), Color(1.0, 0.5, 0.15)))
		_solid(pp, Vector2(0.25, 0.25), 0.0, 3.0)
		if i + 1 < NET_POLES.size():
			var q: Vector2 = NET_POLES[i + 1]
			var mid := (pp + q) * 0.5
			var ln := pp.distance_to(q)
			var yw := atan2(q.x - pp.x, q.y - pp.y)
			parts.append(_p("box", Vector3(0.05, 1.2, ln), Vector3(mid.x, _gy(mid.x, mid.y) + 2.5, mid.y), Color(0.25, 0.5, 0.55), Vector3(0, rad_to_deg(yw), 0)))
			parts.append(_p("box", Vector3(0.07, 0.12, ln), Vector3(mid.x, _gy(mid.x, mid.y) + 3.15, mid.y), Color(0.9, 0.8, 0.6), Vector3(0, rad_to_deg(yw), 0)))
	_emit(parts, "SmokehouseMesh")
	_solid(c, Vector2(1.7, 1.7), 0.0, 4.0)
	_solid(c + Vector2(2.2, 0.5), Vector2(0.3, 0.9), 0.0, 1.8)
	var door := c + Vector2(-0.6, 3.0)
	w.poi["smokehouse_door"] = door
	_marker("SmokehouseDoor", door.x, door.y)
	# chimney smoke (few particles, cheap)
	var sm := CPUParticles3D.new()
	sm.name = "Smoke"
	sm.amount = 7 if Quality.density < 0.999 else 12
	sm.lifetime = 3.2
	sm.preprocess = 3.0
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	sm.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.88, 0.88, 0.9, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.material_override = m
	sm.direction = Vector3(0.3, 1, 0.1)
	sm.spread = 12.0
	sm.initial_velocity_min = 0.8
	sm.initial_velocity_max = 1.3
	sm.gravity = Vector3(0.25, 0.3, 0)
	sm.scale_amount_min = 0.6
	sm.scale_amount_max = 1.6
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sm.position = Vector3(c.x + 0.9, wp.y + 4.9, c.y - 0.8)
	root.add_child(sm)


# ---------------------------------------------------------------- shipyard + slipway

func _shipyard() -> void:
	var c: Vector2 = w.poi["shipyard"]
	var yaw := _face(Vector2.ZERO, Vector2(-1.0, -1.0))
	var f := _fwd(yaw)
	var r := _right(yaw)
	var base := Vector3(c.x, _gy(c.x, c.y), c.y)
	# shed: 4 posts, lean-to roof, back wall (local frame, +Z toward the sea)
	var l: Array = []
	for sx in [-3.0, 3.0]:
		for sz in [-5.5, -0.5]:
			l.append(_p("box", Vector3(0.28, 3.2, 0.28), Vector3(sx, 1.6, sz), WOOD_D))
	l.append(_p("box", Vector3(7.0, 0.2, 6.4), Vector3(0, 3.3, -3.1), Color(0.5, 0.32, 0.25), Vector3(-8, 0, 0)))
	l.append(_p("box", Vector3(6.0, 2.8, 0.25), Vector3(0, 1.4, -5.4), WOOD))
	l.append(_p("box", Vector3(1.6, 0.9, 0.12), Vector3(-1.6, 1.8, -5.25), Color(0.85, 0.85, 0.8)))   # blueprint
	l.append(_p("box", Vector3(2.0, 0.7, 1.0), Vector3(1.7, 0.35, -4.4), WOOD))                          # bench
	l.append(_p("box", Vector3(1.4, 0.5, 0.7), Vector3(-2.0, 0.25, -4.5), Color(0.82, 0.68, 0.42)))   # plank pile
	l.append(_p("box", Vector3(1.3, 0.4, 0.6), Vector3(-2.0, 0.7, -4.5), Color(0.9, 0.75, 0.48)))
	l.append_array(Kit.place(_barrel(Color(0.3, 0.45, 0.7)), Vector3(3.9, 0, -1.5), 0.0))
	l.append_array(Kit.place(_barrel(), Vector3(4.5, 0, -2.3), 0.0))
	var parts := Kit.place(l, base, yaw)
	# slipway (rails + sleepers follow the ground) down to the water
	var wp := func(lx: float, lz: float) -> Vector2: return c + r * lx + f * lz
	var z0 := 1.5
	var seg := 2.0
	var nseg := 7
	for side in [-1.0, 1.0]:
		for k in nseg:
			var a: Vector2 = wp.call(side * 1.1, z0 + k * seg)
			var b: Vector2 = wp.call(side * 1.1, z0 + (k + 1) * seg)
			var ya := _gy(a.x, a.y) + 0.12
			var yb := _gy(b.x, b.y) + 0.12
			var mid := (a + b) * 0.5
			var hl := a.distance_to(b)
			var pitch := rad_to_deg(atan2(ya - yb, hl))
			parts.append(_p("box", Vector3(0.22, 0.2, hl + 0.1), Vector3(mid.x, (ya + yb) * 0.5, mid.y), Color(0.45, 0.3, 0.2), Vector3(pitch, rad_to_deg(yaw), 0)))
	for k in nseg * 2:
		var s: Vector2 = wp.call(0.0, z0 + 0.5 + k * 1.0)
		parts.append(_p("box", Vector3(2.7, 0.1, 0.3), Vector3(s.x, _gy(s.x, s.y) + 0.05, s.y), Color(0.62, 0.43, 0.27), Vector3(0, rad_to_deg(yaw), 0)))
	# boat skeleton on the upper slip (hull ribs, keel, stem), local Z = bow direction
	var bl: Array = []
	var by := 0.55
	bl.append(_p("box", Vector3(0.22, 0.24, 5.4), Vector3(0, by, 0), Color(0.65, 0.42, 0.25)))
	for k in 6:
		var z := -2.2 + k * 0.9
		var half := 0.95 - absf(z - 0.2) * 0.12
		for sx in [-1.0, 1.0]:
			bl.append(_p("box", Vector3(0.1, 1.15, 0.1), Vector3(sx * half * 0.55, by + 0.5, z), Color(0.8, 0.58, 0.35), Vector3(0, 0, sx * -35)))
	bl.append(_p("box", Vector3(0.16, 0.2, 5.0), Vector3(0.95, by + 1.0, 0.0), Color(0.78, 0.55, 0.33)))
	bl.append(_p("box", Vector3(0.16, 0.2, 5.0), Vector3(-0.95, by + 1.0, 0.0), Color(0.78, 0.55, 0.33)))
	bl.append(_p("box", Vector3(0.2, 1.2, 0.2), Vector3(0, by + 0.65, 2.75), Color(0.65, 0.42, 0.25), Vector3(-30, 0, 0)))
	bl.append(_p("box", Vector3(1.8, 0.06, 1.5), Vector3(0, by + 0.25, -1.7), Color(0.9, 0.72, 0.45)))      # first planks
	var bp: Vector2 = wp.call(0.0, 5.0)
	parts.append_array(Kit.place(bl, Vector3(bp.x, _gy(bp.x, bp.y) + 0.25, bp.y), yaw))
	_emit(parts, "ShipyardMesh")
	_solid(c + f * -5.4, Vector2(3.1, 0.3), yaw, 3.0)
	_solid(bp, Vector2(1.3, 2.9), yaw, 1.6)
	_solid(c + r * -2.0 + f * -4.5, Vector2(0.8, 0.5), yaw, 1.0)
	_solid(c + r * 1.7 + f * -4.4, Vector2(1.1, 0.6), yaw, 1.0)
	var spot := c + r * 3.6 + f * 1.0
	w.poi["shipyard_spot"] = spot
	_marker("ShipyardSpot", spot.x, spot.y)
	var slip_end: Vector2 = wp.call(0.0, z0 + nseg * seg)
	w.poi["slip_end"] = slip_end
	_marker("SlipEnd", slip_end.x, slip_end.y, w.WATER_Y)


# ---------------------------------------------------------------- orchard + hives

func _apple_tree() -> Array:
	var l: Array = []
	l.append(_p("cyl", Vector3(0.5, 1.7, 0.5), Vector3(0, 0.85, 0), Color(0.5, 0.33, 0.2)))
	l.append(_p("ball", Vector3(3.4, 2.7, 3.4), Vector3(0, 2.7, 0), Color(0.42, 0.62, 0.2)))
	l.append(_p("ball", Vector3(2.2, 1.8, 2.2), Vector3(0.5, 3.8, 0.3), Color(0.52, 0.7, 0.26)))
	var ap := [Vector3(1.3, 2.4, 0.9), Vector3(-1.2, 2.8, 0.9), Vector3(0.2, 2.2, -1.5), Vector3(-0.6, 3.6, 1.0), Vector3(1.4, 3.3, -0.5), Vector3(-1.5, 2.3, -0.5), Vector3(0.9, 4.1, 0.6), Vector3(-0.1, 1.9, 1.5)]
	for a in ap:
		l.append(_p("ball", Vector3(0.36, 0.36, 0.36), a, Color(0.88, 0.14, 0.1)))
	return l


func _orchard() -> void:
	var c: Vector2 = w.poi["orchard"]
	var orch := Node3D.new()
	orch.name = "Orchard"
	w.add_child(orch)
	var tmesh := Kit.merge(_apple_tree())
	var xf: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var shp := CylinderShape3D.new()
	shp.radius = 0.45
	shp.height = 3.0
	var i := 0
	for gx in 3:
		for gz in 3:
			var x := c.x + (gx - 1) * 5.2 + rng.randf_range(-0.6, 0.6)
			var z := c.y + (gz - 1) * 5.0 + rng.randf_range(-0.6, 0.6)
			var s := rng.randf_range(0.92, 1.15)
			var gy := _gy(x, z)
			xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(x, gy, z)))
			var cs := CollisionShape3D.new()
			cs.shape = shp
			cs.position = Vector3(x, gy + 1.5, z)
			cols.add_child(cs)
			w.solids.append(Rect2(x - 0.6, z - 0.6, 1.2, 1.2))
			var mk := Marker3D.new()
			mk.name = "AppleTree_%d" % i
			mk.position = Vector3(x, gy, z)
			orch.add_child(mk)
			i += 1
	var mmi := Props.make_multimesh(tmesh, mat, xf)
	mmi.name = "AppleTrees"
	root.add_child(mmi)
	# hives, crates, picking basket
	var parts: Array = []
	var hives := [Vector2(41.5, -33.0), Vector2(43.5, -36.0), Vector2(41.0, -38.5)]
	for k in hives.size():
		var hp: Vector2 = hives[k]
		var hy := _gy(hp.x, hp.y)
		var hl: Array = []
		for lg in [Vector2(-0.3, -0.25), Vector2(0.3, -0.25), Vector2(-0.3, 0.25), Vector2(0.3, 0.25)]:
			hl.append(_p("box", Vector3(0.1, 0.4, 0.1), Vector3(lg.x, 0.2, lg.y), WOOD_D))
		hl.append(_p("box", Vector3(0.9, 0.35, 0.7), Vector3(0, 0.55, 0), Color(0.98, 0.82, 0.3)))
		hl.append(_p("box", Vector3(0.9, 0.35, 0.7), Vector3(0, 0.9, 0), Color(0.95, 0.95, 0.9)))
		hl.append(_p("box", Vector3(1.0, 0.1, 0.8), Vector3(0, 1.12, 0), Color(0.7, 0.35, 0.25)))
		hl.append(_p("box", Vector3(0.4, 0.07, 0.04), Vector3(0, 0.5, 0.36), WOOD_D))
		parts.append_array(Kit.place(hl, Vector3(hp.x, hy, hp.y), -PI * 0.5 + k * 0.2))
		_solid(hp, Vector2(0.55, 0.55), 0.0, 1.2)
		var mk2 := Marker3D.new()
		mk2.name = "Beehive_%d" % k
		mk2.position = Vector3(hp.x, hy, hp.y)
		orch.add_child(mk2)
	for cp in [Vector2(c.x - 8.5, c.y + 9.5), Vector2(c.x - 7.4, c.y + 9.2)]:
		var cl := _crate(Color(0.7, 0.5, 0.3))
		for k2 in 4:
			cl.append(_p("ball", Vector3(0.22, 0.22, 0.22), Vector3(-0.25 + (k2 % 2) * 0.5, 0.78, -0.2 + (k2 / 2) * 0.4), Color(0.88, 0.14, 0.1)))
		parts.append_array(Kit.place(cl, Vector3(cp.x, _gy(cp.x, cp.y), cp.y), 0.4))
		_solid(cp, Vector2(0.45, 0.45), 0.0, 0.9)
	# rustic fence along the south edge of the orchard
	for k3 in 7:
		var fx := c.x - 9.0 + k3 * 3.0
		var fy := _gy(fx, c.y + 8.0)
		parts.append(_p("box", Vector3(0.14, 1.0, 0.14), Vector3(fx, fy + 0.5, c.y + 8.0), WOOD_D))
		if k3 < 6:
			parts.append(_p("box", Vector3(3.0, 0.1, 0.07), Vector3(fx + 1.5, fy + 0.75, c.y + 8.0), WOOD))
	_emit(parts, "OrchardDecor")


# ---------------------------------------------------------------- lookout hill

func _viewpoint() -> void:
	var c: Vector2 = w.poi["viewpoint"]
	var ty := _gy(c.x, c.y)
	var parts: Array = []
	# log steps up the south face (hill rises toward -Z)
	for k in 9:
		var z := c.y + 10.5 - k * 1.15
		var y := _gy(c.x, z)
		parts.append(_p("box", Vector3(3.0, 0.22, 0.55), Vector3(c.x, y + 0.08, z), Color(0.62, 0.42, 0.25)))
		parts.append(_p("box", Vector3(0.14, 0.5, 0.14), Vector3(c.x - 1.6, y + 0.25, z), WOOD_D))
		parts.append(_p("box", Vector3(0.14, 0.5, 0.14), Vector3(c.x + 1.6, y + 0.25, z), WOOD_D))
	for sx in [-1.6, 1.6]:
		parts.append(_p("box", Vector3(0.07, 0.07, 10.4), Vector3(c.x + sx, _gy(c.x, c.y + 5.5) + 0.95, c.y + 5.5), WOOD, Vector3(-18, 0, 0)))
	# railing arc on the north side of the summit
	var rr := 4.2
	var n := 9
	for k in n + 1:
		var a := deg_to_rad(200.0 + k * (140.0 / n))
		var px := c.x + cos(a) * rr
		var pz := c.y + sin(a) * rr
		var py := _gy(px, pz)
		parts.append(_p("cyl", Vector3(0.16, 1.1, 0.16), Vector3(px, py + 0.55, pz), WOOD_D))
		if k < n:
			var a2 := deg_to_rad(200.0 + (k + 1) * (140.0 / n))
			var qx := c.x + cos(a2) * rr
			var qz := c.y + sin(a2) * rr
			var mid := Vector2((px + qx) * 0.5, (pz + qz) * 0.5)
			var ln := Vector2(px, pz).distance_to(Vector2(qx, qz))
			var yw := atan2(qx - px, qz - pz)
			parts.append(_p("box", Vector3(0.08, 0.1, ln), Vector3(mid.x, _gy(mid.x, mid.y) + 0.95, mid.y), WOOD, Vector3(0, rad_to_deg(yw), 0)))
			parts.append(_p("box", Vector3(0.08, 0.1, ln), Vector3(mid.x, _gy(mid.x, mid.y) + 0.55, mid.y), WOOD, Vector3(0, rad_to_deg(yw), 0)))
	# binocular stand, sign, bench, flag
	var bx := c.x
	var bz := c.y - 3.2
	var by := _gy(bx, bz)
	parts.append(_p("cyl", Vector3(0.2, 1.3, 0.2), Vector3(bx, by + 0.65, bz), Color(0.35, 0.38, 0.45)))
	parts.append(_p("cyl", Vector3(0.28, 0.7, 0.28), Vector3(bx - 0.17, by + 1.45, bz - 0.1), Color(0.2, 0.22, 0.28), Vector3(75, 0, 0)))
	parts.append(_p("cyl", Vector3(0.28, 0.7, 0.28), Vector3(bx + 0.17, by + 1.45, bz - 0.1), Color(0.2, 0.22, 0.28), Vector3(75, 0, 0)))
	_solid(Vector2(bx, bz), Vector2(0.3, 0.3), 0.0, 1.5)
	var sp := Vector2(c.x + 2.6, c.y + 2.8)
	var sy := _gy(sp.x, sp.y)
	parts.append(_p("box", Vector3(0.18, 1.9, 0.18), Vector3(sp.x, sy + 0.95, sp.y), WOOD_D))
	parts.append(_p("box", Vector3(1.5, 0.9, 0.12), Vector3(sp.x, sy + 1.95, sp.y), Color(0.3, 0.55, 0.85), Vector3(0, -20, 0)))
	parts.append(_p("cyl", Vector3(0.3, 0.3, 0.14), Vector3(sp.x - 0.3, sy + 1.95, sp.y + 0.1), Color(0.95, 0.95, 1.0), Vector3(90, -20, 0)))
	parts.append(_p("cyl", Vector3(0.3, 0.3, 0.14), Vector3(sp.x + 0.3, sy + 1.95, sp.y + 0.1), Color(0.95, 0.95, 1.0), Vector3(90, -20, 0)))
	_solid(sp, Vector2(0.25, 0.25), 0.0, 2.0)
	var bp := Vector2(c.x - 3.2, c.y + 0.8)
	var byw := _face(bp, c + Vector2(0, -6))
	parts.append_array(Kit.place(_bench(), Vector3(bp.x, _gy(bp.x, bp.y), bp.y), byw))
	_solid(bp, Vector2(0.95, 0.35), byw, 0.9)
	var fp := Vector2(c.x + 3.0, c.y - 1.2)
	var fy := _gy(fp.x, fp.y)
	parts.append(_p("cyl", Vector3(0.12, 3.2, 0.12), Vector3(fp.x, fy + 1.6, fp.y), Color(0.9, 0.9, 0.9)))
	parts.append(_p("box", Vector3(0.9, 0.5, 0.04), Vector3(fp.x + 0.5, fy + 2.9, fp.y), Color(0.95, 0.3, 0.25)))
	_emit(parts, "ViewpointMesh")
	var top := Marker3D.new()
	top.name = "ViewpointTop"
	top.position = Vector3(c.x, ty, c.y)
	w.add_child(top)


# ---------------------------------------------------------------- north-east sailing pier (Island 3)

func _north_dock() -> void:
	var c: Vector2 = w.poi["north_dock"]
	var len := 14.0
	var wd := 2.8
	var l: Array = []
	l.append(_p("box", Vector3(wd, 0.2, len), Vector3(0, 0, len * 0.5), Color(0.74, 0.52, 0.32)))
	for k in int(len / 1.2):
		l.append(_p("box", Vector3(wd + 0.1, 0.04, 0.08), Vector3(0, 0.11, (k + 0.5) * len / int(len / 1.2)), WOOD_D))
	for k in 5:
		for sx in [-1.0, 1.0]:
			l.append(_p("cyl", Vector3(0.24, 3.2, 0.24), Vector3(sx * (wd * 0.5 - 0.1), -1.3, k * len / 4.0), WOOD_D))
	for sx in [-1.0, 1.0]:
		l.append(_p("cyl", Vector3(0.3, 0.5, 0.3), Vector3(sx * (wd * 0.5 - 0.15), 0.4, len - 0.3), Color(0.3, 0.3, 0.35)))
	l.append_array(Kit.place(_crate(Color(0.6, 0.45, 0.3)), Vector3(-0.8, 0.1, 2.0), 0.2))
	l.append_array(Kit.place(_barrel(Color(0.3, 0.45, 0.7)), Vector3(0.9, 0.1, 3.2), 0.0))
	# sign at the landward end: white sail on a blue board
	l.append(_p("box", Vector3(0.16, 2.0, 0.16), Vector3(-1.5, 1.0, -0.3), WOOD_D))
	l.append(_p("box", Vector3(1.1, 1.1, 0.12), Vector3(-1.5, 2.3, -0.3), Color(0.3, 0.55, 0.85)))
	l.append(_p("prism", Vector3(0.7, 0.8, 0.14), Vector3(-1.5, 2.3, -0.2), Color(0.98, 0.98, 0.95)))
	l.append(_p("prism", Vector3(0.7, 0.8, 0.14), Vector3(-1.5, 2.3, -0.4), Color(0.98, 0.98, 0.95)))
	var yaw := PI * 0.5
	var base := Vector3(c.x, 0.85, c.y)
	_emit(Kit.place(l, base, yaw), "NorthDockMesh")
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(len, 0.2, wd)
	cs.shape = bx
	cs.position = Vector3(base.x + len * 0.5, base.y, base.z)
	cols.add_child(cs)
	var spot := Marker3D.new()
	spot.name = "BoatSpot3"
	spot.position = Vector3(base.x + len + 2.2, w.WATER_Y, base.z)
	w.add_child(spot)
	w.poi["boat_spot3"] = Vector2(spot.position.x, spot.position.z)
