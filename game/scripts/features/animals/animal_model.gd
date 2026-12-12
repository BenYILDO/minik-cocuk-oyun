extends RefCounted
## Low-poly meshes for the farm animals, product bubbles, hearts, barn, fence, trough.
## Everything is merged into a few vertex-coloured ArrayMeshes (one draw call per mesh) and cached.
## Animal local space: faces +Z, feet at y = 0. Returned dict per type:
##   {body, head, tail, leg_mesh: ArrayMesh, legs: [hip pivots], head_pos, tail_pos: Vector3, bubble_y: float, radius: float}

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
## Her hayvan: body / head / tail + 4 ortak bacak mesh'i (leg_mesh, "legs" = kalça eksenleri).
## Hepsi birbirine geçer: bacak üstü gövdenin içinde, baş boyun topuyla gövdeye gömülü, kuyruk gövdeye değer.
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


## Pivotu bacak üstü olan, aşağı uzanan bacak.
static func _leg(w: float, length: float, col: Color, hoof: Color, hoof_h: float) -> ArrayMesh:
	return merge([
		part("box", Vector3(w, length, w), Vector3(0, -length * 0.5, 0), col),
		part("box", Vector3(w * 1.08, hoof_h, w * 1.08), Vector3(0, -length + hoof_h * 0.5, 0), hoof),
	])


static func _chicken() -> Dictionary:
	var white := Color(1.0, 0.97, 0.92)
	var cream := Color(0.95, 0.88, 0.74)
	var orange := Color(1.0, 0.72, 0.15)
	var red := Color(0.9, 0.16, 0.16)
	var dark := Color(0.08, 0.08, 0.1)
	var body: Array = [
		part("ball", Vector3(0.4, 0.4, 0.5), Vector3(0, 0.4, 0), white),
		part("ball", Vector3(0.18, 0.26, 0.18), Vector3(0, 0.54, 0.16), white),
		part("ball", Vector3(0.07, 0.2, 0.3), Vector3(0.18, 0.4, -0.02), cream, Vector3(0, 0, -8)),
		part("ball", Vector3(0.07, 0.2, 0.3), Vector3(-0.18, 0.4, -0.02), cream, Vector3(0, 0, 8)),
	]
	var head: Array = [
		part("ball", Vector3(0.2, 0.2, 0.21), Vector3.ZERO, white),
		part("cone", Vector3(0.08, 0.11, 0.08), Vector3(0, -0.01, 0.14), orange, Vector3(90, 0, 0)),
		part("ball", Vector3(0.05, 0.1, 0.14), Vector3(0, 0.1, -0.01), red),
		part("ball", Vector3(0.05, 0.07, 0.05), Vector3(0, -0.08, 0.1), red),
		part("ball", Vector3(0.04, 0.04, 0.04), Vector3(0.09, 0.02, 0.06), dark),
		part("ball", Vector3(0.04, 0.04, 0.04), Vector3(-0.09, 0.02, 0.06), dark),
	]
	var tail: Array = [
		part("ball", Vector3(0.1, 0.24, 0.12), Vector3(0, 0.05, 0.0), cream, Vector3(-25, 0, 0)),
		part("ball", Vector3(0.08, 0.2, 0.1), Vector3(0.06, 0.03, 0.0), white, Vector3(-20, 0, -15)),
		part("ball", Vector3(0.08, 0.2, 0.1), Vector3(-0.06, 0.03, 0.0), white, Vector3(-20, 0, 15)),
	]
	var leg := merge([
		part("cyl", Vector3(0.04, 0.26, 0.04), Vector3(0, -0.13, 0), orange),
		part("box", Vector3(0.09, 0.025, 0.13), Vector3(0, -0.0125, 0.04), orange),
	])
	return {"body": merge(body), "head": merge(head), "tail": merge(tail), "leg_mesh": leg,
		"legs": [Vector3(0.08, 0.26, 0.02), Vector3(-0.08, 0.26, 0.02)], "leg_swing": 0.9,
		"head_pos": Vector3(0, 0.62, 0.2), "tail_pos": Vector3(0, 0.45, -0.22), "bubble_y": 0.95, "radius": 0.9}


static func _sheep() -> Dictionary:
	var wool := Color(0.98, 0.96, 0.92)
	var wool2 := Color(0.93, 0.9, 0.84)
	var dark := Color(0.34, 0.31, 0.33)
	var body: Array = [
		part("ball", Vector3(0.78, 0.68, 0.95), Vector3(0, 0.65, 0), wool),
		part("ball", Vector3(0.46, 0.42, 0.5), Vector3(0.2, 0.87, 0.14), wool2),
		part("ball", Vector3(0.46, 0.42, 0.5), Vector3(-0.2, 0.87, 0.14), wool2),
		part("ball", Vector3(0.5, 0.4, 0.45), Vector3(0, 0.89, -0.24), wool),
		part("ball", Vector3(0.4, 0.4, 0.42), Vector3(0.21, 0.53, 0.3), wool),
		part("ball", Vector3(0.4, 0.4, 0.42), Vector3(-0.21, 0.53, 0.3), wool),
		part("ball", Vector3(0.42, 0.4, 0.42), Vector3(0.21, 0.53, -0.3), wool2),
		part("ball", Vector3(0.42, 0.4, 0.42), Vector3(-0.21, 0.53, -0.3), wool2),
		part("ball", Vector3(0.42, 0.42, 0.4), Vector3(0, 0.75, 0.38), wool),
	]
	var head: Array = [
		part("ball", Vector3(0.28, 0.32, 0.34), Vector3(0, -0.05, 0.12), dark),
		part("ball", Vector3(0.3, 0.18, 0.26), Vector3(0, 0.1, 0.03), wool),
		part("ball", Vector3(0.16, 0.07, 0.1), Vector3(0.16, 0.0, 0.0), dark, Vector3(0, 0, -25)),
		part("ball", Vector3(0.16, 0.07, 0.1), Vector3(-0.16, 0.0, 0.0), dark, Vector3(0, 0, 25)),
		part("ball", Vector3(0.055, 0.055, 0.05), Vector3(0.09, 0.0, 0.25), Color(0.98, 0.98, 0.95)),
		part("ball", Vector3(0.055, 0.055, 0.05), Vector3(-0.09, 0.0, 0.25), Color(0.98, 0.98, 0.95)),
		part("ball", Vector3(0.03, 0.03, 0.03), Vector3(0.09, 0.0, 0.275), Color(0.05, 0.05, 0.08)),
		part("ball", Vector3(0.03, 0.03, 0.03), Vector3(-0.09, 0.0, 0.275), Color(0.05, 0.05, 0.08)),
		part("ball", Vector3(0.09, 0.06, 0.05), Vector3(0, -0.1, 0.285), Color(0.2, 0.17, 0.18)),
	]
	var tail: Array = [part("ball", Vector3(0.2, 0.2, 0.2), Vector3(0, 0.0, -0.06), wool)]
	return {"body": merge(body), "head": merge(head), "tail": merge(tail),
		"leg_mesh": _leg(0.13, 0.45, dark, dark, 0.0001), "leg_swing": 0.55,
		"legs": [Vector3(0.2, 0.45, 0.3), Vector3(-0.2, 0.45, 0.3), Vector3(0.2, 0.45, -0.3), Vector3(-0.2, 0.45, -0.3)],
		"head_pos": Vector3(0, 0.82, 0.42), "tail_pos": Vector3(0, 0.67, -0.46), "bubble_y": 1.4, "radius": 1.2}


static func _cow() -> Dictionary:
	var white := Color(0.98, 0.97, 0.95)
	var dark := Color(0.2, 0.17, 0.17)
	var pink := Color(1.0, 0.72, 0.75)
	var horn := Color(0.98, 0.9, 0.72)
	var black := Color(0.08, 0.08, 0.1)
	var body: Array = [
		part("box", Vector3(0.82, 0.72, 1.3), Vector3(0, 0.8, 0), white),
		part("box", Vector3(0.44, 0.42, 0.3), Vector3(0, 0.95, 0.56), white),
		part("ball", Vector3(0.4, 0.1, 0.44), Vector3(0.12, 1.16, 0.12), dark),
		part("ball", Vector3(0.1, 0.34, 0.34), Vector3(-0.41, 0.85, 0.12), dark),
		part("ball", Vector3(0.1, 0.3, 0.3), Vector3(0.41, 0.93, -0.3), dark),
		part("ball", Vector3(0.1, 0.22, 0.24), Vector3(0.41, 0.68, 0.34), dark),
		part("ball", Vector3(0.28, 0.14, 0.3), Vector3(0, 0.45, -0.35), pink),
	]
	var head: Array = [
		part("box", Vector3(0.5, 0.46, 0.46), Vector3(0, 0.04, 0.25), white),
		part("box", Vector3(0.36, 0.24, 0.14), Vector3(0, -0.07, 0.52), pink),
		part("ball", Vector3(0.06, 0.05, 0.04), Vector3(0.08, -0.05, 0.6), dark),
		part("ball", Vector3(0.06, 0.05, 0.04), Vector3(-0.08, -0.05, 0.6), dark),
		part("ball", Vector3(0.07, 0.08, 0.06), Vector3(0.255, 0.1, 0.38), black),
		part("ball", Vector3(0.07, 0.08, 0.06), Vector3(-0.255, 0.1, 0.38), black),
		part("cone", Vector3(0.09, 0.2, 0.09), Vector3(0.15, 0.3, 0.14), horn, Vector3(0, 0, -22)),
		part("cone", Vector3(0.09, 0.2, 0.09), Vector3(-0.15, 0.3, 0.14), horn, Vector3(0, 0, 22)),
		part("ball", Vector3(0.2, 0.12, 0.14), Vector3(0.33, 0.14, 0.12), pink, Vector3(0, 0, -15)),
		part("ball", Vector3(0.2, 0.12, 0.14), Vector3(-0.33, 0.14, 0.12), pink, Vector3(0, 0, 15)),
	]
	var tail: Array = [
		part("cyl", Vector3(0.06, 0.6, 0.06), Vector3(0, -0.3, -0.03), white),
		part("ball", Vector3(0.14, 0.2, 0.14), Vector3(0, -0.66, -0.03), dark),
	]
	return {"body": merge(body), "head": merge(head), "tail": merge(tail),
		"leg_mesh": _leg(0.2, 0.58, white, dark, 0.1), "leg_swing": 0.45,
		"legs": [Vector3(0.25, 0.58, 0.48), Vector3(-0.25, 0.58, 0.48), Vector3(0.25, 0.58, -0.48), Vector3(-0.25, 0.58, -0.48)],
		"head_pos": Vector3(0, 0.98, 0.58), "tail_pos": Vector3(0, 1.08, -0.62), "bubble_y": 1.9, "radius": 1.6}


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
## Ahır ölçüleri (yerel uzay, merkez = zemin ortası, kapı +Z): iç genişlik 7.4 x 5.8, duvar yüksekliği 3.8.
const BARN_HALF := Vector2(4.0, 3.2)        # dış yarı boyut (x, z)
const DOOR_HALF := 1.3                      # kapı boşluğu yarı genişliği
const WALL_T := 0.3
const WALL_H := 3.8
## Pano (masa) yeri: arka duvarın önü.
const BOARD_POS := Vector3(0.0, 0.0, -2.45)
const CELL_ROWS := [-2.15, -0.65, 0.85]     # hücre orta z'leri (arka, orta, ön); derinlik 1.5
const CELL_ORDER: Array = [[-1, 0], [1, 0], [-1, 1], [1, 1], [-1, 2], [1, 2]]   # [taraf, sıra]


## Duvar çarpıştırıcıları: [size, pos] (kapı boşluğu açık).
static func barn_wall_boxes() -> Array:
	var hw := BARN_HALF.x - WALL_T * 0.5
	var hz := BARN_HALF.y - WALL_T * 0.5
	var seg := BARN_HALF.x - DOOR_HALF
	var h := WALL_H
	return [
		[Vector3(BARN_HALF.x * 2.0, h, WALL_T), Vector3(0, h * 0.5, -hz)],
		[Vector3(WALL_T, h, BARN_HALF.y * 2.0), Vector3(hw, h * 0.5, 0)],
		[Vector3(WALL_T, h, BARN_HALF.y * 2.0), Vector3(-hw, h * 0.5, 0)],
		[Vector3(seg, h, WALL_T), Vector3(DOOR_HALF + seg * 0.5, h * 0.5, hz)],
		[Vector3(seg, h, WALL_T), Vector3(-DOOR_HALF - seg * 0.5, h * 0.5, hz)],
		[Vector3(DOOR_HALF * 2.0, 1.0, WALL_T), Vector3(0, 2.8 + 0.5, hz)],
	]


static func cell_count(level: int) -> int:
	return clampi(2 + level, 3, 6)


static func _cell_z(row: int) -> Array:
	var c: float = CELL_ROWS[row]
	return [c - 0.75, c + 0.75]


## Bölme tahtaları + direkler: [size, pos]. Hem mesh hem çarpıştırıcı bunu kullanır.
static func barn_divider_boxes(level: int) -> Array:
	var out: Array = []
	var seen := {}
	for i in cell_count(level):
		var side: int = CELL_ORDER[i][0]
		var zz := _cell_z(int(CELL_ORDER[i][1]))
		for z in zz:
			var key := "%d_%.2f" % [side, z]
			if seen.has(key) or is_equal_approx(z, -2.9):
				continue
			seen[key] = true
			out.append([Vector3(2.2, 0.9, 0.1), Vector3(side * 2.6, 0.5, z)])
	return out


static func lamp_positions(level: int) -> Array:
	var out: Array = [Vector3(0, 3.0, -1.0), Vector3(0, 3.0, 1.4)]
	if level >= 3:
		out.append(Vector3(0, 3.0, -2.3))
		out.append(Vector3(0, 3.0, 2.6))
	if level >= 5:
		out.append(Vector3(-2.6, 3.0, 0.0))
		out.append(Vector3(2.6, 3.0, 0.0))
	return out


static func _line(a: Vector3, b: Vector3, th: float, col: Color) -> Dictionary:
	var d := b - a
	var ang := rad_to_deg(atan2(d.y, d.x))
	return part("box", Vector3(Vector2(d.x, d.y).length(), th, th), (a + b) * 0.5, col, Vector3(0, 0, ang))


## Dış kabuk: duvarlar (kapı boşluklu), kapı çerçevesi, açık kapı kanatları, üçgen alın, saman yığını.
static func barn_mesh() -> ArrayMesh:
	if _cache.has("barn"):
		return _cache["barn"]
	var red := Color(0.8, 0.24, 0.2)
	var white := Color(0.97, 0.95, 0.9)
	var wood := Color(0.5, 0.3, 0.2)
	var parts: Array = []
	for b in barn_wall_boxes():
		parts.append(part("box", b[0], b[1], red))
	# kapı çerçevesi (dış yüz z = 3.2)
	parts.append(part("box", Vector3(0.18, 2.95, 0.34), Vector3(DOOR_HALF, 1.475, 3.05), white))
	parts.append(part("box", Vector3(0.18, 2.95, 0.34), Vector3(-DOOR_HALF, 1.475, 3.05), white))
	parts.append(part("box", Vector3(DOOR_HALF * 2.0 + 0.18, 0.18, 0.34), Vector3(0, 2.88, 3.05), white))
	# açık kapı kanatları (dışa doğru aralık)
	parts.append(part("box", Vector3(1.25, 2.7, 0.1), Vector3(DOOR_HALF + 0.3, 1.4, 3.55), wood, Vector3(0, -60, 0)))
	parts.append(part("box", Vector3(1.25, 2.7, 0.1), Vector3(-DOOR_HALF - 0.3, 1.4, 3.55), wood, Vector3(0, 60, 0)))
	parts.append(part("box", Vector3(1.25, 0.12, 0.14), Vector3(DOOR_HALF + 0.3, 1.4, 3.55), white, Vector3(0, -60, 0)))
	parts.append(part("box", Vector3(1.25, 0.12, 0.14), Vector3(-DOOR_HALF - 0.3, 1.4, 3.55), white, Vector3(0, 60, 0)))
	# üçgen alın (ön ve arka duvarı kapatır)
	parts.append(part("prism", Vector3(8.0, 2.4, 6.4), Vector3(0, WALL_H + 1.2 - 0.05, 0), red))
	# ön alında saman penceresi
	parts.append(part("box", Vector3(1.5, 1.3, 0.1), Vector3(0, 4.7, 3.22), white))
	parts.append(part("box", Vector3(1.2, 1.0, 0.14), Vector3(0, 4.7, 3.24), Color(0.35, 0.22, 0.15)))
	parts.append(part("box", Vector3(0.9, 0.4, 0.14), Vector3(0.1, 4.48, 3.3), Color(0.95, 0.8, 0.3)))
	# yan pencereler
	for sx in [1.0, -1.0]:
		parts.append(part("box", Vector3(0.1, 0.9, 1.1), Vector3(sx * 4.03, 2.3, 0.0), white))
		parts.append(part("box", Vector3(0.12, 0.7, 0.9), Vector3(sx * 4.04, 2.3, 0.0), Color(0.55, 0.8, 0.95)))
		parts.append(part("box", Vector3(0.25, 3.8, 0.25), Vector3(sx * 4.0, 1.9, 3.2), white))
		parts.append(part("box", Vector3(0.25, 3.8, 0.25), Vector3(sx * 4.0, 1.9, -3.2), white))
	# ahırın yanında saman yığını
	parts.append(part("box", Vector3(1.2, 0.8, 0.9), Vector3(5.2, 0.4, 2.2), Color(0.95, 0.8, 0.3)))
	parts.append(part("box", Vector3(1.0, 0.7, 0.9), Vector3(5.3, 1.15, 2.2), Color(0.9, 0.74, 0.26)))
	var m := merge(parts)
	_cache["barn"] = m
	return m


## Çatı (içerideyken gizlenir). Seviye 3+ yel değirmeni gibi rüzgar gülü, 5'te altın uçlu.
static func barn_roof_mesh(level: int) -> ArrayMesh:
	var key := "barn_roof_%d" % level
	if _cache.has(key):
		return _cache[key]
	var roof := Color(0.42, 0.26, 0.2)
	var trim := Color(0.97, 0.95, 0.9)
	var parts: Array = [
		part("box", Vector3(5.05, 0.2, 7.4), Vector3(2.15, 4.95 + 0.05, 0), roof, Vector3(0, 0, -28.6)),
		part("box", Vector3(5.05, 0.2, 7.4), Vector3(-2.15, 4.95 + 0.05, 0), roof, Vector3(0, 0, 28.6)),
		part("box", Vector3(0.4, 0.2, 7.5), Vector3(0, 6.22, 0), Color(0.34, 0.2, 0.15)),
	]
	if level >= 3:
		var gold := Color(1.0, 0.8, 0.2) if level >= 5 else Color(0.25, 0.25, 0.28)
		parts.append(part("cyl", Vector3(0.08, 0.9, 0.08), Vector3(0, 6.7, 0), gold))
		parts.append(part("box", Vector3(0.9, 0.06, 0.06), Vector3(0, 7.0, 0), gold))
		parts.append(part("prism", Vector3(0.4, 0.3, 0.05), Vector3(0.5, 7.0, 0), Color(0.9, 0.2, 0.15), Vector3(0, 0, -90)))
		parts.append(part("ball", Vector3(0.2, 0.2, 0.2), Vector3(0, 7.1, 0), gold))
	if level >= 2:
		parts.append(part("box", Vector3(1.6, 0.12, 0.1), Vector3(0, 3.95, 3.28), trim))
	var m := merge(parts)
	_cache[key] = m
	return m


## Seviyeye göre iç mekan: zemin, kirişler, bölmeler, saman, panolu masa, süsler (ışıksız, köşeli parçalar).
static func barn_dress_mesh(level: int) -> ArrayMesh:
	var key := "barn_dress_%d" % level
	if _cache.has(key):
		return _cache[key]
	var plank := Color(0.7, 0.52, 0.32)
	var wood := Color(0.55, 0.36, 0.2)
	var tan := Color(0.86, 0.7, 0.45)
	var hay := Color(0.95, 0.8, 0.3)
	var hay2 := Color(0.88, 0.7, 0.24)
	var parts: Array = []
	# zemin + alt lambri
	parts.append(part("box", Vector3(7.6, 0.06, 6.0), Vector3(0, 0.03, 0), plank))
	parts.append(part("box", Vector3(7.4, 0.9, 0.06), Vector3(0, 0.5, -2.87), tan))
	parts.append(part("box", Vector3(0.06, 0.9, 5.8), Vector3(3.67, 0.5, 0), tan))
	parts.append(part("box", Vector3(0.06, 0.9, 5.8), Vector3(-3.67, 0.5, 0), tan))
	# iç duvar kaplaması (sıcak, düz renk; dış kırmızıyı örter)
	var wall := Color(0.93, 0.66, 0.48)
	parts.append(part("box", Vector3(7.4, 3.8, 0.04), Vector3(0, 1.9, -2.89), wall))
	parts.append(part("box", Vector3(0.04, 3.8, 5.8), Vector3(3.69, 1.9, 0), wall))
	parts.append(part("box", Vector3(0.04, 3.8, 5.8), Vector3(-3.69, 1.9, 0), wall))
	parts.append(part("box", Vector3(2.4, 3.8, 0.04), Vector3(2.5, 1.9, 2.89), wall))
	parts.append(part("box", Vector3(2.4, 3.8, 0.04), Vector3(-2.5, 1.9, 2.89), wall))
	parts.append(part("box", Vector3(2.6, 1.0, 0.04), Vector3(0, 3.3, 2.89), wall))
	# tavan kirişleri
	for z in [-2.4, -0.8, 0.8, 2.4]:
		parts.append(part("box", Vector3(7.5, 0.2, 0.25), Vector3(0, 3.62, z), wood))
	# bölmeler
	for b in barn_divider_boxes(level):
		parts.append(part("box", b[0], b[1], wood))
		parts.append(part("box", Vector3(2.2, 0.1, 0.14), Vector3(b[1].x, 1.0, b[1].z), tan))
	for i in cell_count(level):
		var side: int = CELL_ORDER[i][0]
		var c: float = CELL_ROWS[int(CELL_ORDER[i][1])]
		for z in _cell_z(int(CELL_ORDER[i][1])):
			parts.append(part("box", Vector3(0.14, 1.1, 0.14), Vector3(side * 1.45, 0.55, z), wood))
		parts.append(part("box", Vector3(1.9, 0.18, 1.1), Vector3(side * 2.65, 0.15, c), hay))
		parts.append(part("box", Vector3(1.0, 0.14, 0.7), Vector3(side * 2.4, 0.3, c + 0.05), hay2, Vector3(0, 12 * side, 0)))
		parts.append(part("cyl", Vector3(0.4, 0.3, 0.4), Vector3(side * 3.35, 0.2, c + 0.35), Color(0.5, 0.52, 0.56)))
	# kapı yanında saman balyaları
	for bale in [[Vector3(-3.1, 0.25, 2.55), 0.0], [Vector3(-3.1, 0.75, 2.5), 8.0], [Vector3(3.1, 0.25, 2.55), 0.0]]:
		parts.append(part("box", Vector3(1.0, 0.5, 0.7), bale[0], hay, Vector3(0, bale[1], 0)))
		parts.append(part("box", Vector3(1.02, 0.52, 0.06), bale[0] + Vector3(0.0, 0.0, 0.0), Color(0.6, 0.42, 0.2), Vector3(0, bale[1], 0)))
	# pano masası (arka duvarın önünde)
	var bp := BOARD_POS
	parts.append(part("box", Vector3(2.0, 0.1, 0.8), Vector3(bp.x, 0.85, bp.z), wood))
	for sx in [-0.9, 0.9]:
		for sz in [-0.3, 0.3]:
			parts.append(part("box", Vector3(0.1, 0.85, 0.1), Vector3(bp.x + sx, 0.425, bp.z + sz), wood))
	# masa üstünde ürünler
	parts.append(part("ball", Vector3(0.2, 0.27, 0.2), Vector3(-0.6, 1.07, bp.z), Color(1.0, 0.94, 0.8)))
	parts.append(part("ball", Vector3(0.2, 0.27, 0.2), Vector3(-0.35, 1.07, bp.z + 0.1), Color(1.0, 0.94, 0.8)))
	parts.append(part("ball", Vector3(0.36, 0.26, 0.34), Vector3(0.1, 1.08, bp.z), Color(1.0, 0.9, 0.95)))
	parts.append(part("cyl", Vector3(0.2, 0.3, 0.2), Vector3(0.65, 1.1, bp.z), Color(0.95, 0.97, 1.0)))
	parts.append(part("cyl", Vector3(0.22, 0.06, 0.22), Vector3(0.65, 1.27, bp.z), Color(0.3, 0.55, 0.95)))
	# duvardaki pano
	parts.append(part("box", Vector3(2.4, 1.1, 0.08), Vector3(0, 2.0, -2.84), wood))
	parts.append(part("box", Vector3(2.2, 0.9, 0.1), Vector3(0, 2.0, -2.82), Color(1.0, 0.95, 0.8)))
	parts.append(part("box", Vector3(0.5, 0.5, 0.12), Vector3(-0.7, 2.0, -2.78), Color(1.0, 0.94, 0.8)))
	parts.append(part("box", Vector3(0.5, 0.5, 0.12), Vector3(0.0, 2.0, -2.78), Color(0.98, 0.84, 0.92)))
	parts.append(part("box", Vector3(0.5, 0.5, 0.12), Vector3(0.7, 2.0, -2.78), Color(0.85, 0.93, 1.0)))
	# --- seviye süsleri ---
	if level >= 2:
		# bayrakçıklar
		var cols := [Color(0.95, 0.3, 0.3), Color(0.98, 0.8, 0.2), Color(0.3, 0.7, 0.9), Color(0.5, 0.8, 0.35)]
		var prev := Vector3.ZERO
		for k in 9:
			var x := -3.6 + 0.9 * k
			var y := 3.45 - 0.35 * (1.0 - pow(x / 3.7, 2.0))
			var p := Vector3(x, y, 1.9)
			if k > 0:
				parts.append(_line(prev, p, 0.03, Color(0.3, 0.2, 0.12)))
				parts.append(part("prism", Vector3(0.3, 0.32, 0.03), Vector3(x - 0.45, y - 0.16, 1.9), cols[k % 4], Vector3(0, 0, 180)))
			prev = p
		# dış pencere çiçeklikleri
		for sx in [1.0, -1.0]:
			parts.append(part("box", Vector3(0.25, 0.2, 1.2), Vector3(sx * 4.15, 1.7, 0.0), wood))
			for fz in [-0.4, 0.0, 0.4]:
				parts.append(part("ball", Vector3(0.2, 0.2, 0.2), Vector3(sx * 4.15, 1.88, fz), Color(0.95, 0.35, 0.5)))
	if level >= 3:
		# duvar resimleri
		for sx in [1.0, -1.0]:
			for pz in [-0.9, 1.2]:
				parts.append(part("box", Vector3(0.06, 0.62, 0.82), Vector3(sx * 3.63, 2.1, pz), wood))
				parts.append(part("box", Vector3(0.07, 0.5, 0.7), Vector3(sx * 3.62, 2.1, pz), Color(0.55, 0.8, 0.95)))
				parts.append(part("ball", Vector3(0.08, 0.22, 0.22), Vector3(sx * 3.6, 2.05, pz), Color(0.5, 0.78, 0.3)))
		# kapının iki yanında saksı
		for sx in [-1.0, 1.0]:
			parts.append(part("cyl", Vector3(0.42, 0.4, 0.42), Vector3(sx * 1.0, 0.2, 2.85), Color(0.78, 0.4, 0.25)))
			parts.append(part("ball", Vector3(0.5, 0.45, 0.5), Vector3(sx * 1.0, 0.6, 2.85), Color(0.4, 0.75, 0.3)))
	if level >= 4:
		# kırmızı halı
		parts.append(part("box", Vector3(1.5, 0.02, 5.3), Vector3(0, 0.075, 0.1), Color(0.78, 0.2, 0.22)))
		parts.append(part("box", Vector3(1.5, 0.025, 0.1), Vector3(0, 0.08, 2.75), Color(0.98, 0.85, 0.35)))
		parts.append(part("box", Vector3(1.5, 0.025, 0.1), Vector3(0, 0.08, -2.5), Color(0.98, 0.85, 0.35)))
	if level >= 5:
		# altın yıldız tabelası + altın direkler
		parts.append(part("prism", Vector3(0.9, 0.7, 0.1), Vector3(0, 3.0, -2.75), Color(1.0, 0.8, 0.2)))
		parts.append(part("prism", Vector3(0.9, 0.7, 0.1), Vector3(0, 3.0, -2.75), Color(1.0, 0.85, 0.3), Vector3(0, 0, 180)))
		for i in cell_count(level):
			var side: int = CELL_ORDER[i][0]
			for z in _cell_z(int(CELL_ORDER[i][1])):
				parts.append(part("ball", Vector3(0.2, 0.2, 0.2), Vector3(side * 1.45, 1.18, z), Color(1.0, 0.8, 0.2)))
	var m := merge(parts)
	_cache[key] = m
	return m


## Sıcak lamba gövdeleri (ışıksız/unshaded sarı mesh; OmniLight yok).
static func barn_lamp_mesh(level: int) -> ArrayMesh:
	var key := "barn_lamp_%d" % level
	if _cache.has(key):
		return _cache[key]
	var glow := Color(1.0, 0.86, 0.45)
	var cap := Color(0.35, 0.3, 0.28) if level < 5 else Color(1.0, 0.75, 0.2)
	var parts: Array = []
	for p in lamp_positions(level):
		var v: Vector3 = p
		parts.append(part("cyl", Vector3(0.03, 0.62, 0.03), Vector3(v.x, v.y + 0.5, v.z), Color(0.3, 0.25, 0.2)))
		parts.append(part("ball", Vector3(0.34, 0.38, 0.34), Vector3(v.x, v.y, v.z), glow))
		parts.append(part("cone", Vector3(0.44, 0.16, 0.44), Vector3(v.x, v.y + 0.24, v.z), cap))
	var m := merge(parts)
	_cache[key] = m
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
