extends Node3D
## Builds the whole cheerful island procedurally at _ready().
## North = -Z, East = +X. Public API: get_height_at(x, z).

const Props = preload("res://scripts/world/props.gd")
const Layout = preload("res://scripts/core/layout.gd")

const N := 110                      # quads per side
const CELL := 2.0
const ORIGIN := -110.0              # world coord of grid index 0
const ISLAND_R := 112.0
const WATER_Y := -0.4
const RIVER_Y := -0.25
const BANK_H := 1.0
const WINDMILL_POS := Layout.WINDMILL
const POND_POS := Layout.POND
const POND_R := Layout.POND_R
const PIER_BASE := Layout.PIER_BASE
const SUN_EULER := Vector3(-50.0, -35.0, 0.0)

const COL_GRASS_A := Color(0.47, 0.8, 0.36)
const COL_GRASS_B := Color(0.6, 0.85, 0.38)
const COL_SAND := Color(0.97, 0.89, 0.64)
const COL_DIRT := Color(0.78, 0.62, 0.4)
const COL_STONE := Color(0.66, 0.6, 0.52)
const SEA_A := Color(0.3, 0.72, 0.88, 0.88)
const SEA_B := Color(0.35, 0.78, 0.92, 0.88)

var heights := PackedFloat32Array()
var river_d := PackedFloat32Array()
var path_d := PackedFloat32Array()
var noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var river_pts := PackedVector2Array()
var flat_zones: Array[Vector4] = []
var flat_rects: Array = []          # [cx, cz, hx, hz, yaw, margin]
var terrace_targets: Array[float] = []
var path_lines: Array[PackedVector2Array] = []
var bridge_data: Array[Dictionary] = []
var keepouts: Array[Vector3] = []   # x, z, radius (no scatter inside)
var tree_pos: Array[Vector2] = []

var windmill_blades: Node3D
var clouds_root: Node3D
var sea: MeshInstance3D
var sea_mat: StandardMaterial3D
var river_mat: StandardMaterial3D
var spawn_marker: Marker3D
var _t := 0.0

var _tree_body: StaticBody3D
var _tree_shape: CylinderShape3D
var _trunk_xf: Array[Transform3D] = []
var _round_xf: Array[Transform3D] = []
var _round_cols: Array[Color] = []
var _pine_xf: Array[Transform3D] = []
var _pine_cols: Array[Color] = []


func _ready() -> void:
	rng.seed = 12345
	noise.seed = 12345
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.018
	noise.fractal_octaves = 3
	# Main builds staged (one stage per frame, behind the loading screen) when meta "staged" is set.
	if not has_meta("staged"):
		for st in STAGES:
			call(st)


## Build steps in order; main.gd runs them one per frame while the loading screen animates.
const STAGES: Array[String] = ["_build_river_curve", "_plan_bridges", "_plan_paths", "_setup_zones", "_rasterize_distance_fields", "_build_heights", "_build_terrain", "_build_water", "_build_village", "_build_bridges", "_build_pier_and_farms", "_build_terrace_walls", "_build_trees", "_build_pond", "_build_scatter", "_build_windmill", "_build_sky", "_build_boundary"]


func _process(delta: float) -> void:
	_t += delta
	if windmill_blades != null:
		windmill_blades.rotate_z(delta * 0.7)
	if clouds_root != null:
		clouds_root.rotate_y(delta * 0.01)
	if sea != null:
		sea.position.y = WATER_Y + sin(_t * 0.7) * 0.04
		sea_mat.albedo_color = SEA_A.lerp(SEA_B, 0.5 + 0.5 * sin(_t * 0.5))


# =============================================================== height API

func get_height_at(x: float, z: float) -> float:
	if heights.is_empty():
		return BANK_H
	var fx := clampf((x - ORIGIN) / CELL, 0.0, N - 0.001)
	var fz := clampf((z - ORIGIN) / CELL, 0.0, N - 0.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var w := N + 1
	var ha := heights[iz * w + ix]
	var hb := heights[iz * w + ix + 1]
	var hc := heights[(iz + 1) * w + ix]
	var hd := heights[(iz + 1) * w + ix + 1]
	if tx + tz < 1.0:
		return ha + tx * (hb - ha) + tz * (hc - ha)
	return hd + (1.0 - tx) * (hc - hd) + (1.0 - tz) * (hb - hd)


## Water SURFACE height at (x, z): pond surface inside the pond, river surface within the river's
## width, sea level elsewhere.
func get_water_level_at(x: float, z: float) -> float:
	if Vector2(x, z).distance_to(POND_POS) < POND_R:
		return RIVER_Y
	if not river_d.is_empty():
		var p := Vector2(x, z)
		var best := 999.0
		for k in range(river_pts.size() - 1):
			var d := Geometry2D.get_closest_point_to_segment(p, river_pts[k], river_pts[k + 1]).distance_to(p)
			if d < best:
				best = d
		if best < 4.7:
			return RIVER_Y
	return WATER_Y


func _grid_idx(x: float, z: float) -> int:
	var i := clampi(roundi((x - ORIGIN) / CELL), 0, N)
	var j := clampi(roundi((z - ORIGIN) / CELL), 0, N)
	return j * (N + 1) + i


func _rnorm(x: float, z: float) -> float:
	var x2 := x * x
	var z2 := z * z
	return sqrt(sqrt(x2 * x2 + z2 * z2)) / ISLAND_R


# =============================================================== planning

func _catmull(ctrl: Array[Vector2], per_seg: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := ctrl.size()
	for i in range(n - 1):
		var p0: Vector2 = ctrl[maxi(i - 1, 0)]
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[i + 1]
		var p3: Vector2 = ctrl[mini(i + 2, n - 1)]
		var steps := maxi(int(ceil(p1.distance_to(p2) / per_seg)), 1)
		for s in steps:
			out.append(p1.cubic_interpolate(p2, p0, p3, float(s) / steps))
	out.append(ctrl[n - 1])
	return out


func _build_river_curve() -> void:
	# flows from the west coast, past the village, into the pond
	var c: Array[Vector2] = [
		Vector2(-108, 3), Vector2(-88, 8), Vector2(-66, 11), Vector2(-48, 19),
		Vector2(-30, 27), Vector2(-18, 31), Vector2(-9, 35), Vector2(-5, 40)]
	river_pts = _catmull(c, 3.0)


func _plan_bridges() -> void:
	for tg in Layout.BRIDGE_TARGETS:
		var best := 0
		var bd := 1e9
		for i in river_pts.size():
			var d := river_pts[i].distance_to(tg)
			if d < bd:
				bd = d
				best = i
		var ctr := river_pts[best]
		var tng := (river_pts[mini(best + 2, river_pts.size() - 1)] - river_pts[maxi(best - 2, 0)]).normalized()
		var perp := Vector2(-tng.y, tng.x)
		var e1 := ctr + perp * 10.0
		var e2 := ctr - perp * 10.0
		var near := e1
		var far := e2
		if e2.length() < e1.length():
			near = e2
			far = e1
		bridge_data.append({"center": ctr, "perp": perp, "near": near, "far": far})
		flat_zones.append(Vector4(ctr.x, ctr.y, 9.0, 16.0))


func _plan_paths() -> void:
	var a := bridge_data[0]
	var b := bridge_data[1]
	var an: Vector2 = a["near"]
	var ac: Vector2 = a["center"]
	var af: Vector2 = a["far"]
	var bn: Vector2 = b["near"]
	var bc: Vector2 = b["center"]
	var bf: Vector2 = b["far"]
	var pa: Array[Vector2] = []
	for v in Layout.BRIDGE_ROAD_START:
		pa.append(v)
	pa.append_array([an, ac, af, Vector2(-42, 50), Vector2(-62, 60), PIER_BASE + Vector2(2, -1)])
	var pw: Array[Vector2] = []
	for v in Layout.WEST_ROAD_START:
		pw.append(v)
	pw.append_array([bn, bc, bf, Vector2(-70, 38), Vector2(-74, 58)])
	path_lines.append(_catmull(pa, 4.0))
	path_lines.append(_catmull(pw, 4.0))
	for road in Layout.ROADS:
		var pr: Array[Vector2] = []
		for v in road:
			pr.append(v)
		path_lines.append(_catmull(pr, 4.0))


func _setup_zones() -> void:
	# circles: x, z, full radius, fade radius
	flat_zones.append(Vector4(POND_POS.x, POND_POS.y, 20, 30))
	flat_zones.append(Vector4(-50, 52, 14, 26))
	# rects: cx, cz, hx, hz, yaw, margin
	flat_rects.append([0.0, 0.0, 22.0, 22.0, 0.0, 14.0])                         # town square
	flat_rects.append([-21.0, 5.0, 7.0, 13.0, 0.0, 10.0])                        # dealer + parking
	flat_rects.append([Layout.NEIGHBORHOOD_C.x, Layout.NEIGHBORHOOD_C.y, Layout.NEIGHBORHOOD_HALF.x, Layout.NEIGHBORHOOD_HALF.y, 0.0, 10.0])
	flat_rects.append([Layout.FARM_RECT_C.x, Layout.FARM_RECT_C.y, Layout.FARM_RECT_HALF.x, Layout.FARM_RECT_HALF.y, 0.0, 8.0])
	flat_rects.append([Layout.FARM_RECT_C.x + 5.0, Layout.FARM_RECT_C.y - 18.0, 4.0, 14.0, 0.0, 6.0])   # road to the farm
	flat_rects.append([Layout.PLAYGROUND.x, Layout.PLAYGROUND.y, 12.0, 11.0, 0.0, 6.0])


func _rect_dist(pos: Vector2, c: Vector2, half: Vector2, yaw: float) -> float:
	var d := pos - c
	var cs := cos(yaw)
	var sn := sin(yaw)
	var lx := cs * d.x - sn * d.y
	var lz := sn * d.x + cs * d.y
	var ox := maxf(absf(lx) - half.x, 0.0)
	var oz := maxf(absf(lz) - half.y, 0.0)
	return sqrt(ox * ox + oz * oz)


func _rasterize_distance_fields() -> void:
	var cnt := (N + 1) * (N + 1)
	river_d.resize(cnt)
	river_d.fill(999.0)
	path_d.resize(cnt)
	path_d.fill(999.0)
	_raster_polyline(river_pts, true, 8.0)
	for pl in path_lines:
		_raster_polyline(pl, false, 4.0)


func _raster_polyline(pts: PackedVector2Array, is_river: bool, radius: float) -> void:
	for k in range(pts.size() - 1):
		var a := pts[k]
		var b := pts[k + 1]
		var i0 := clampi(int(floor((minf(a.x, b.x) - radius - ORIGIN) / CELL)), 0, N)
		var i1 := clampi(int(ceil((maxf(a.x, b.x) + radius - ORIGIN) / CELL)), 0, N)
		var j0 := clampi(int(floor((minf(a.y, b.y) - radius - ORIGIN) / CELL)), 0, N)
		var j1 := clampi(int(ceil((maxf(a.y, b.y) + radius - ORIGIN) / CELL)), 0, N)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var p := Vector2(ORIGIN + i * CELL, ORIGIN + j * CELL)
				var d := Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)
				var idx := j * (N + 1) + i
				if is_river:
					if d < river_d[idx]:
						river_d[idx] = d
				elif d < path_d[idx]:
					path_d[idx] = d


# =============================================================== terrain

func _compute_height(x: float, z: float, rd: float, pd: float, use_terraces: bool = true) -> float:
	var pos := Vector2(x, z)
	var r := _rnorm(x, z) + noise.get_noise_2d(x * 1.7 + 100.0, z * 1.7) * 0.06
	var n := noise.get_noise_2d(x, z) * 0.5 + 0.5
	var damp := clampf((0.78 - r) / 0.1, 0.0, 1.0)
	var h := 1.0 + n * n * 4.0 * damp
	var dh := pos.distance_to(WINDMILL_POS)
	# roads: flatten ridges (not on the hill / terraces) and dip slightly
	if pd < 8.0 and dh > 32.0:
		var wp := (1.0 - smoothstep(2.5, 8.0, pd)) * smoothstep(32.0, 38.0, dh)
		h = lerpf(h, clampf(h, 1.0, 1.5), wp)
	if h > 0.5:
		h -= 0.06 * (1.0 - smoothstep(1.2, 2.8, pd))
	for f in flat_zones:
		var d := pos.distance_to(Vector2(f.x, f.y))
		h = lerpf(h, BANK_H, 1.0 - smoothstep(f.z, f.w, d))
	for fr in flat_rects:
		var dr := _rect_dist(pos, Vector2(fr[0], fr[1]), Vector2(fr[2], fr[3]), fr[4])
		h = lerpf(h, BANK_H, 1.0 - smoothstep(0.0, fr[5], dr))
	h = lerpf(h, BANK_H, 1.0 - smoothstep(10.0, 34.0, dh))
	h += 9.5 * (1.0 - smoothstep(4.0, 30.0, dh))
	if use_terraces:
		for k in Layout.TERRACES.size():
			var t: Dictionary = Layout.TERRACES[k]
			var dt := _rect_dist(pos, t["c"], t["half"], t["yaw"])
			h = lerpf(h, terrace_targets[k], 1.0 - smoothstep(0.0, 1.8, dt))
	h = lerpf(h, -1.2, 1.0 - smoothstep(2.5, 7.0, rd))
	var dp := pos.distance_to(POND_POS)
	h = lerpf(h, -1.0, 1.0 - smoothstep(POND_R - 3.8, POND_R + 4.2, dp))
	var t2 := smoothstep(0.0, 1.0, clampf((1.0 - r) / 0.25, 0.0, 1.0))
	return lerpf(-2.0, h, t2)


func _build_heights() -> void:
	var w := N + 1
	# terrace shelf heights: natural height at the lowest terrace, then +1.5 m per step
	terrace_targets.clear()
	var base0 := 0.0
	for k in Layout.TERRACES.size():
		var tc: Vector2 = (Layout.TERRACES[k] as Dictionary)["c"]
		if k == 0:
			base0 = _compute_height(tc.x, tc.y, 999.0, 999.0, false)
		terrace_targets.append(base0 + Layout.TERRACE_STEP * k)
	heights.resize(w * w)
	for j in range(w):
		for i in range(w):
			var idx := j * w + i
			heights[idx] = _compute_height(ORIGIN + i * CELL, ORIGIN + j * CELL, river_d[idx], path_d[idx])


func _vertex_color(x: float, z: float, h: float, pd: float) -> Color:
	var gn := noise.get_noise_2d(x * 2.7 + 50.0, z * 2.7) * 0.5 + 0.5
	var c := COL_GRASS_A.lerp(COL_GRASS_B, gn)
	var r := _rnorm(x, z) + noise.get_noise_2d(x * 1.7 + 100.0, z * 1.7) * 0.06
	var sf := maxf(1.0 - smoothstep(0.2, 0.95, h), smoothstep(0.74, 0.8, r))
	c = c.lerp(COL_SAND, sf)
	var pf := 1.0 - smoothstep(1.6, 3.2, pd)
	c = c.lerp(COL_DIRT, pf * (1.0 - sf * 0.5))
	for t in Layout.TERRACES:
		var dt := _rect_dist(Vector2(x, z), t["c"], t["half"], t["yaw"])
		c = c.lerp(COL_DIRT.darkened(0.15), 1.0 - smoothstep(0.0, 1.6, dt))
	return c


func _build_terrain() -> void:
	var w := N + 1
	var cols := PackedColorArray()
	cols.resize(w * w)
	for j in range(w):
		for i in range(w):
			var idx := j * w + i
			cols[idx] = _vertex_color(ORIGIN + i * CELL, ORIGIN + j * CELL, heights[idx], path_d[idx])
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var vcols := PackedColorArray()
	verts.resize(N * N * 6)
	norms.resize(N * N * 6)
	vcols.resize(N * N * 6)
	var k := 0
	for j in range(N):
		for i in range(N):
			var ia := j * w + i
			var ib := ia + 1
			var ic := ia + w
			var id := ic + 1
			var x0 := ORIGIN + i * CELL
			var z0 := ORIGIN + j * CELL
			var a := Vector3(x0, heights[ia], z0)
			var b := Vector3(x0 + CELL, heights[ib], z0)
			var c := Vector3(x0, heights[ic], z0 + CELL)
			var d := Vector3(x0 + CELL, heights[id], z0 + CELL)
			# triangle a,b,c (clockwise seen from above = front face in Godot)
			var n1 := (c - a).cross(b - a).normalized()
			var col1 := (cols[ia] + cols[ib] + cols[ic]) / 3.0
			col1 = col1.lerp(COL_DIRT.darkened(0.12), smoothstep(0.9, 0.78, n1.y) * smoothstep(0.5, 1.2, (heights[ia] + heights[ib] + heights[ic]) / 3.0))
			verts[k] = a
			verts[k + 1] = b
			verts[k + 2] = c
			# triangle b,d,c
			var n2 := (c - b).cross(d - b).normalized()
			var col2 := (cols[ib] + cols[id] + cols[ic]) / 3.0
			col2 = col2.lerp(COL_DIRT.darkened(0.12), smoothstep(0.9, 0.78, n2.y) * smoothstep(0.5, 1.2, (heights[ib] + heights[id] + heights[ic]) / 3.0))
			verts[k + 3] = b
			verts[k + 4] = d
			verts[k + 5] = c
			for q in 3:
				norms[k + q] = n1
				vcols[k + q] = col1
				norms[k + 3 + q] = n2
				vcols[k + 3 + q] = col2
			k += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = vcols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var tm := Props.mat(Color.WHITE, "", 1.0, true)
	var mi := MeshInstance3D.new()
	mi.name = "TerrainMesh"
	mi.mesh = mesh
	mi.material_override = tm
	var body := StaticBody3D.new()
	body.name = "Terrain"
	body.collision_layer = 1
	body.collision_mask = 1
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(verts)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	body.add_child(mi)
	add_child(body)


# =============================================================== water

func _build_water() -> void:
	sea_mat = StandardMaterial3D.new()
	sea_mat.albedo_color = SEA_A
	sea_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sea_mat.roughness = 0.2
	river_mat = StandardMaterial3D.new()
	river_mat.albedo_color = Color(0.35, 0.75, 0.98, 0.8)
	river_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	river_mat.roughness = 0.15
	river_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pm := PlaneMesh.new()
	pm.size = Vector2(1800, 1800)
	sea = MeshInstance3D.new()
	sea.name = "Sea"
	sea.mesh = pm
	sea.material_override = sea_mat
	sea.position = Vector3(0, WATER_Y, 0)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	# river ribbon
	var n := river_pts.size()
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i in n:
		var tng := (river_pts[mini(i + 1, n - 1)] - river_pts[maxi(i - 1, 0)]).normalized()
		var side := Vector2(-tng.y, tng.x) * 4.7
		var p := river_pts[i]
		left.append(Vector3(p.x + side.x, RIVER_Y, p.y + side.y))
		right.append(Vector3(p.x - side.x, RIVER_Y, p.y - side.y))
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for i in range(n - 1):
		verts.append(left[i])
		verts.append(right[i])
		verts.append(left[i + 1])
		verts.append(right[i])
		verts.append(right[i + 1])
		verts.append(left[i + 1])
	norms.resize(verts.size())
	norms.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	var rm := ArrayMesh.new()
	rm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var rmi := MeshInstance3D.new()
	rmi.name = "River"
	rmi.mesh = rm
	rmi.material_override = river_mat
	rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rmi)


# =============================================================== placement helper

func _place(node: Node3D, x: float, z: float, yaw: float = 0.0, dy: float = 0.0) -> void:
	node.position = Vector3(x, get_height_at(x, z) + dy, z)
	node.rotation.y = yaw
	add_child(node)


func _face_center_yaw(p: Vector2) -> float:
	return atan2(-p.x, -p.y)


# =============================================================== village

func _build_village() -> void:
	var fountain := Props.make_fountain()
	_place(fountain, Layout.FOUNTAIN.x, Layout.FOUNTAIN.y)
	_build_square_paving()
	_build_parking_pad()
	# Keepouts: scatter (trees, bushes, rocks) stays out of every gameplay zone (see layout.gd).
	var ko: Array[Vector3] = [
		Vector3(23,37,7), Vector3(23,47,6), Vector3(28,35,4),
		Vector3(0, 0, 24), Vector3(-21, 6, 12), Vector3(-6, -18, 6),
		Vector3(Layout.PLAYGROUND.x, Layout.PLAYGROUND.y, 12), Vector3(Layout.PLAYER_LOT.x, Layout.PLAYER_LOT.y, 10),
		Vector3(Layout.KENNEL.x, Layout.KENNEL.y + 1.5, 6), Vector3(Layout.FARM_CENTER.x, Layout.FARM_CENTER.y, 11),
		Vector3(Layout.PUMP.x, Layout.PUMP.y, 4), Vector3(48, 40, 8), Vector3(30, 57, 8), Vector3(40, 22, 6),
		Vector3(41, -14, 5), Vector3(42, -26, 5),
	]
	for k in ko:
		keepouts.append(k)
	var sx := Layout.STREET_X0
	while sx <= Layout.STREET_X1:
		keepouts.append(Vector3(sx, Layout.STREET_Z, 6.0))
		sx += 8.0
	for t in Layout.TERRACES:
		var tc: Vector2 = t["c"]
		keepouts.append(Vector3(tc.x, tc.y, 7.0))
	for index in Layout.HOUSES.size():
		var h: Array = Layout.HOUSES[index]
		var p: Vector2 = h[0]
		var house := Props.make_house(h[2], h[3], h[4])
		var fence := Props.make_fence(9.0)
		if index in preload("res://scripts/features/requests/request_data.gd").MOW_HOUSES.values():
			# Side gates beside the two gardens. Keep the full mowing area clear of props.
			fence.position = Vector3(0, 0, -10.0)
			for side in [-1, 1]:
				var rail := Props.make_fence(3.7)
				rail.rotation.y = PI * 0.5
				rail.position = Vector3(side * 4.5, 0, -8.15)
				house.add_child(rail)
			var yard := p - Vector2(sin(float(h[1])), cos(float(h[1]))) * 6.9
			keepouts.append(Vector3(yard.x, yard.y, 7.0))
		else:
			fence.position = Vector3(0, 0, -5.8)
		house.add_child(fence)
		_place(house, p.x, p.y, h[1])
		house.add_to_group("village_chimney")
		keepouts.append(Vector3(p.x, p.y, 8.0))
	# benches + lamps around the square
	for b in Layout.BENCHES:
		var bp: Vector2 = b[0]
		_place(Props.make_bench(), bp.x, bp.y, b[1])
	for lp in Layout.LAMPS:
		var lv: Vector2 = lp
		_place(Props.make_lamp(), lv.x, lv.y)
	# a few hero trees
	for hp in Layout.STREET_TREES:
		var hv: Vector2 = hp
		var t := Props.make_tree(Color(0.4, 0.78, 0.35), false, 1.2)
		_place(t, hv.x, hv.y, rng.randf() * TAU)
		keepouts.append(Vector3(hv.x, hv.y, 3.0))
	# spawn
	spawn_marker = Marker3D.new()
	spawn_marker.name = "PlayerSpawn"
	spawn_marker.position = Vector3(Layout.SPAWN.x, get_height_at(Layout.SPAWN.x, Layout.SPAWN.y) + 1.0, Layout.SPAWN.y)
	spawn_marker.rotation.y = PI   # faces north (-Z), toward the fountain
	add_child(spawn_marker)


## 30 x 30 m paved square: 2 m checker tiles baked into ONE plain vertex-coloured mesh (top faces only, no
## multimesh/instance colours, so it renders the same on every GPU) laid 7 cm above the flattened ground. The
## generous gap matters on LOW (phone): with a 24-bit depth buffer and near=0.05 a 4 cm lift z-fought with the
## terrain and the paving showed up as plain grass.
func _build_square_paving() -> void:
	var half := Layout.SQUARE_HALF
	var n := int(half)
	var y := BANK_H + 0.07
	var a := Color(0.78, 0.73, 0.65)
	var b := Color(0.7, 0.65, 0.57)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var vcols := PackedColorArray()
	for j in n:
		for i in n:
			var x0 := Layout.SQUARE_C.x - half + i * 2.0
			var z0 := Layout.SQUARE_C.y - half + j * 2.0
			var c := a if (i + j) % 2 == 0 else b
			# front face seen from above = clockwise (see _build_terrain)
			var p00 := Vector3(x0, y, z0)
			var p10 := Vector3(x0 + 2.0, y, z0)
			var p01 := Vector3(x0, y, z0 + 2.0)
			var p11 := Vector3(x0 + 2.0, y, z0 + 2.0)
			for v in [p00, p10, p01, p10, p11, p01]:
				verts.append(v)
				norms.append(Vector3.UP)
				vcols.append(c)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = vcols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "SquarePaving"
	mi.mesh = mesh
	if Quality.tier == Quality.Tier.LOW:
		mi.material_override = Props.mat(Color.WHITE, "", 1.0, true)
	else:
		var stone := ShaderMaterial.new()
		stone.shader = preload("res://scripts/world/square.gdshader")
		mi.material_override = stone
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("qvis_skip", true)      # never distance-culled: the square is the hub of the game
	add_child(mi)
	var curb := Props.mat(Color(0.88, 0.84, 0.76))
	var holder := Node3D.new()
	holder.name = "SquareCurb"
	add_child(holder)
	for s in [-1.0, 1.0]:
		Props.add_box(holder, Vector3(2.0 * half + 0.6, 0.14, 0.3), curb, Vector3(Layout.SQUARE_C.x, BANK_H + 0.04, Layout.SQUARE_C.y + s * (half + 0.15)))
		Props.add_box(holder, Vector3(0.3, 0.14, 2.0 * half), curb, Vector3(Layout.SQUARE_C.x + s * (half + 0.15), BANK_H + 0.04, Layout.SQUARE_C.y))


## Asphalt pad + painted slot lines in front of the car dealer (lines lie flat on the pad).
func _build_parking_pad() -> void:
	var c := Layout.PARKING
	var sz := Layout.PARKING_SIZE
	var holder := Node3D.new()
	holder.name = "ParkingLot"
	add_child(holder)
	var gy := get_height_at(c.x, c.y)
	Props.add_box(holder, Vector3(sz.x, 0.05, sz.y), Props.mat(Color(0.42, 0.43, 0.48)), Vector3(c.x, gy + 0.02, c.y))
	var line := Props.mat(Color(0.97, 0.97, 0.95))
	for dz in [-4.4, -1.3, 1.3, 4.4]:
		Props.add_box(holder, Vector3(6.0, 0.02, 0.14), line, Vector3(c.x, gy + 0.05, c.y + dz))


func _build_bridges() -> void:
	for bd in bridge_data:
		var c: Vector2 = bd["center"]
		var perp: Vector2 = bd["perp"]
		var br := Props.make_bridge(15.0, 3.2)
		br.position = Vector3(c.x, 0.97, c.y)
		br.rotation.y = atan2(perp.x, perp.y)
		add_child(br)


func _build_pier_and_farms() -> void:
	var dir := Layout.PIER_DIR.normalized()
	var pier := Props.make_pier(18.0, 2.6)
	pier.position = Vector3(PIER_BASE.x, 0.55, PIER_BASE.y)
	pier.rotation.y = atan2(dir.x, dir.y)
	add_child(pier)
	keepouts.append(Vector3(PIER_BASE.x - 6.0, PIER_BASE.y + 5.0, 14))
	for f in Layout.DECOR_FIELDS:
		var fv: Vector2 = f
		var fld := Props.make_crop_field(10.0, 8.0, rng)
		_place(fld, fv.x, fv.y, 0.0, 0.0)
		keepouts.append(Vector3(fv.x, fv.y, 9.0))
	for hp in Layout.HAY:
		var hv: Vector2 = hp
		_place(Props.make_hay(), hv.x, hv.y, rng.randf() * PI)
		keepouts.append(Vector3(hv.x, hv.y, 3.0))


## Stone retaining wall on the downhill edge of every terrace shelf (visual only).
func _build_terrace_walls() -> void:
	var stone := Props.mat(Color(0.74, 0.7, 0.62))
	var cap := Props.mat(Color(0.86, 0.82, 0.74))
	for k in Layout.TERRACES.size():
		var t: Dictionary = Layout.TERRACES[k]
		var tc: Vector2 = t["c"]
		var half: Vector2 = t["half"]
		var holder := Node3D.new()
		holder.name = "TerraceWall%d" % k
		holder.position = Vector3(tc.x, 0.0, tc.y)
		holder.rotation.y = t["yaw"]
		add_child(holder)
		var top: float = terrace_targets[k]
		Props.add_box(holder, Vector3(half.x * 2.0 + 0.8, 1.6, 0.3), stone, Vector3(0, top - 0.75, half.y + 0.25))
		Props.add_box(holder, Vector3(half.x * 2.0 + 0.9, 0.1, 0.45), cap, Vector3(0, top + 0.02, half.y + 0.25))


# =============================================================== trees

func _spot_ok(x: float, z: float, rd_min: float, pd_min: float, max_r: float) -> bool:
	if _rnorm(x, z) > max_r:
		return false
	var idx := _grid_idx(x, z)
	if river_d[idx] < rd_min or path_d[idx] < pd_min:
		return false
	if get_height_at(x, z) < 0.95:
		return false
	for k in keepouts:
		if (x - k.x) * (x - k.x) + (z - k.y) * (z - k.y) < k.z * k.z:
			return false
	return true


func _add_tree(x: float, z: float, pine: bool, s: float) -> void:
	var h := get_height_at(x, z)
	var yaw := rng.randf() * TAU
	_trunk_xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), Vector3(x, h + s, z)))
	if pine:
		var greens: Array[Color] = [Color(0.18, 0.55, 0.38), Color(0.22, 0.6, 0.4), Color(0.15, 0.5, 0.42)]
		var col := greens[rng.randi_range(0, 2)]
		for k in 3:
			var sc := Vector3(1.5 - k * 0.4, 1.1, 1.5 - k * 0.4) * s
			_pine_xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(sc), Vector3(x, h + (2.0 + k * 1.2) * s, z)))
			_pine_cols.append(col.lerp(Color.WHITE, k * 0.05))
	else:
		var palette: Array[Color] = [Color(0.3, 0.7, 0.35), Color(0.45, 0.8, 0.35), Color(0.25, 0.62, 0.4), Color(0.62, 0.78, 0.28), Color(0.7, 0.82, 0.3), Color(1.0, 0.72, 0.82)]
		var ci := rng.randi_range(0, 4)
		if rng.randf() < 0.06:
			ci = 5
		var sc2 := Vector3(1.7, 1.45, 1.7) * s
		_round_xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(sc2), Vector3(x, h + 2.9 * s, z)))
		_round_cols.append(palette[ci])
	var cs := CollisionShape3D.new()
	cs.shape = _tree_shape
	cs.position = Vector3(x, h + 1.5, z)
	_tree_body.add_child(cs)
	tree_pos.append(Vector2(x, z))


func _tree_spacing_ok(x: float, z: float) -> bool:
	for p in tree_pos:
		if (p.x - x) * (p.x - x) + (p.y - z) * (p.y - z) < 6.0:
			return false
	return true


func _build_trees() -> void:
	_tree_shape = CylinderShape3D.new()
	_tree_shape.radius = 0.4
	_tree_shape.height = 3.0
	_tree_body = StaticBody3D.new()
	_tree_body.name = "TreeColliders"
	_tree_body.collision_layer = 1
	_tree_body.collision_mask = 1
	add_child(_tree_body)
	# forest = north block + west block (dense, as in the concept map)
	keepouts.append(Vector3(WINDMILL_POS.x, WINDMILL_POS.y, 20.0))
	var count := 0
	var tries := 0
	while count < 130 and tries < 6000:
		tries += 1
		var ang := rng.randf() * TAU
		var rr := sqrt(rng.randf())
		var x: float
		var z: float
		if rng.randf() < 0.65:
			x = -5.0 + cos(ang) * rr * 54.0
			z = -68.0 + sin(ang) * rr * 28.0
		else:
			x = -72.0 + cos(ang) * rr * 24.0
			z = -28.0 + sin(ang) * rr * 38.0
		if z > -4.0 and x < -40.0 and z > -8.0:
			continue
		if not _spot_ok(x, z, 10.0, 4.0, 0.72) or not _tree_spacing_ok(x, z):
			continue
		_add_tree(x, z, rng.randf() < 0.22, rng.randf_range(0.85, 1.5))
		count += 1
	# scattered trees on the meadows
	count = 0
	tries = 0
	while count < 28 and tries < 3000:
		tries += 1
		var x2 := rng.randf_range(-92.0, 92.0)
		var z2 := rng.randf_range(-92.0, 92.0)
		if Vector2(x2, z2).length() < 38.0:
			continue
		if not _spot_ok(x2, z2, 9.0, 4.0, 0.7) or not _tree_spacing_ok(x2, z2):
			continue
		_add_tree(x2, z2, false, rng.randf_range(0.8, 1.2))
		count += 1
	# multimeshes
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22
	trunk.bottom_radius = 0.32
	trunk.height = 2.0
	trunk.radial_segments = 6
	trunk.rings = 1
	var empty_cols: Array[Color] = []
	add_child(Props.make_multimesh_chunked(trunk, Props.mat(Color(0.55, 0.38, 0.24), "bark"), _trunk_xf, empty_cols))
	var sph := SphereMesh.new()
	sph.radius = 1.0
	sph.height = 2.0
	sph.radial_segments = 8
	sph.rings = 4
	add_child(Props.make_multimesh_chunked(sph, Props.mat(Color.WHITE, "leaves", 0.9, true), _round_xf, _round_cols))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.0
	cone.height = 2.0
	cone.radial_segments = 8
	cone.rings = 1
	add_child(Props.make_multimesh_chunked(cone, Props.mat(Color.WHITE, "leaves", 0.9, true), _pine_xf, _pine_cols))


# =============================================================== pond

func _build_pond() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = POND_R
	disc.bottom_radius = POND_R
	disc.height = 0.05
	disc.radial_segments = 24
	disc.rings = 1
	var pond := MeshInstance3D.new()
	pond.name = "PondWater"
	pond.mesh = disc
	pond.material_override = river_mat
	pond.position = Vector3(POND_POS.x, RIVER_Y, POND_POS.y)
	pond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pond)
	var pad := CylinderMesh.new()
	pad.top_radius = 0.55
	pad.bottom_radius = 0.55
	pad.height = 0.04
	pad.radial_segments = 8
	pad.rings = 1
	var pxf: Array[Transform3D] = []
	var pcols: Array[Color] = []
	for i in 16:
		var a := rng.randf() * TAU
		var r := rng.randf_range(1.0, POND_R - 2.0)
		var sc := rng.randf_range(0.7, 1.3)
		pxf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, 1, sc)), Vector3(POND_POS.x + cos(a) * r, RIVER_Y + 0.04, POND_POS.y + sin(a) * r)))
		pcols.append(Color(0.3, 0.72, 0.35).lerp(Color(0.5, 0.85, 0.4), rng.randf()))
	add_child(Props.make_multimesh_chunked(pad, Props.mat(Color.WHITE, "", 0.9, true), pxf, pcols))
	var lotus := SphereMesh.new()
	lotus.radius = 0.22
	lotus.height = 0.3
	lotus.radial_segments = 6
	lotus.rings = 3
	var lxf: Array[Transform3D] = []
	var lcols: Array[Color] = []
	for i in 6:
		var a2 := rng.randf() * TAU
		var r2 := rng.randf_range(1.0, POND_R - 2.5)
		lxf.append(Transform3D(Basis.IDENTITY, Vector3(POND_POS.x + cos(a2) * r2, RIVER_Y + 0.12, POND_POS.y + sin(a2) * r2)))
		lcols.append(Color(1.0, 0.65, 0.8))
	add_child(Props.make_multimesh_chunked(lotus, Props.mat(Color.WHITE, "", 0.9, true), lxf, lcols))


# =============================================================== bushes, flowers, rocks

func _build_scatter() -> void:
	# bushes
	var bsph := SphereMesh.new()
	bsph.radius = 1.0
	bsph.height = 2.0
	bsph.radial_segments = 6
	bsph.rings = 3
	var bxf: Array[Transform3D] = []
	var bcols: Array[Color] = []
	var greens: Array[Color] = [Color(0.3, 0.68, 0.32), Color(0.4, 0.75, 0.3), Color(0.25, 0.6, 0.36)]
	var tries := 0
	while bxf.size() < 70 and tries < 1500:
		tries += 1
		var x := rng.randf_range(-95.0, 95.0)
		var z := rng.randf_range(-95.0, 95.0)
		if not _spot_ok(x, z, 6.0, 3.0, 0.74):
			continue
		var s := rng.randf_range(0.7, 1.3)
		bxf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.75, s)), Vector3(x, get_height_at(x, z) + 0.3 * s, z)))
		bcols.append(greens[rng.randi_range(0, 2)])
	add_child(Props.make_multimesh_chunked(bsph, Props.mat(Color.WHITE, "leaves", 0.9, true), bxf, bcols, true))
	# flowers
	var head := SphereMesh.new()
	head.radius = 0.16
	head.height = 0.32
	head.radial_segments = 6
	head.rings = 3
	var stem := CylinderMesh.new()
	stem.top_radius = 0.02
	stem.bottom_radius = 0.02
	stem.height = 0.45
	stem.radial_segments = 4
	stem.rings = 1
	var fpal: Array[Color] = [Color(1.0, 0.5, 0.7), Color(1.0, 0.9, 0.3), Color(1.0, 1.0, 1.0), Color(0.7, 0.5, 1.0), Color(1.0, 0.65, 0.3), Color(1.0, 0.3, 0.35), Color(0.4, 0.55, 1.0)]
	var centers: Array[Vector2] = [Vector2(-70, 30), Vector2(-40, 66), Vector2(4, 68), Vector2(20, 66), Vector2(10, 66), Vector2(50, 30), Vector2(60, 0), Vector2(36, -30), Vector2(-32, 36), Vector2(30, 62)]
	for i in 8:
		centers.append(Vector2(rng.randf_range(-80, 80), rng.randf_range(-40, 80)))
	var hxf: Array[Transform3D] = []
	var hcols: Array[Color] = []
	var sxf: Array[Transform3D] = []
	for c in centers:
		var base_col := fpal[rng.randi_range(0, 6)]
		for k in 18:
			var x2 := c.x + rng.randf_range(-3.5, 3.5)
			var z2 := c.y + rng.randf_range(-3.5, 3.5)
			if not _spot_ok(x2, z2, 5.0, 2.8, 0.78):
				continue
			var h := get_height_at(x2, z2)
			sxf.append(Transform3D(Basis.IDENTITY, Vector3(x2, h + 0.22, z2)))
			hxf.append(Transform3D(Basis.IDENTITY, Vector3(x2, h + 0.46, z2)))
			hcols.append(base_col if rng.randf() < 0.7 else fpal[rng.randi_range(0, 6)])
	var empty_cols: Array[Color] = []
	add_child(Props.make_multimesh_chunked(stem, Props.mat(Color(0.3, 0.65, 0.3)), sxf, empty_cols, true))
	add_child(Props.make_multimesh_chunked(head, Props.mat(Color.WHITE, "", 0.8, true), hxf, hcols, true))
	# rocks (inland small + big beach rocks), collision on bigger ones
	var rsph := SphereMesh.new()
	rsph.radius = 1.0
	rsph.height = 2.0
	rsph.radial_segments = 5
	rsph.rings = 3
	var rxf: Array[Transform3D] = []
	var rcols: Array[Color] = []
	var rock_body := StaticBody3D.new()
	rock_body.name = "RockColliders"
	rock_body.collision_layer = 1
	rock_body.collision_mask = 1
	add_child(rock_body)
	var rshape_cache: Dictionary = {}
	tries = 0
	while rxf.size() < 55 and tries < 4000:
		tries += 1
		var beach := rxf.size() >= 30
		var x3 := rng.randf_range(-100.0, 100.0)
		var z3 := rng.randf_range(-100.0, 100.0)
		var idx := _grid_idx(x3, z3)
		var h3 := get_height_at(x3, z3)
		if river_d[idx] < 7.0 or path_d[idx] < 3.5:
			continue
		if Vector2(x3, z3).distance_to(POND_POS) < POND_R + 2.0 or Vector2(x3, z3).length() < 16.0:
			continue
		if Vector2(x3, z3).distance_to(PIER_BASE) < 14.0:
			continue
		var s3: float
		if beach:
			if h3 < -0.1 or h3 > 0.85:
				continue
			s3 = rng.randf_range(1.2, 2.8)
		else:
			if h3 < 0.95 or _rnorm(x3, z3) > 0.76:
				continue
			var blocked := false
			for k in keepouts:
				if (x3 - k.x) * (x3 - k.x) + (z3 - k.y) * (z3 - k.y) < k.z * k.z:
					blocked = true
					break
			if blocked:
				continue
			s3 = rng.randf_range(0.4, 1.3)
		var sc := Vector3(s3 * rng.randf_range(0.9, 1.3), s3 * rng.randf_range(0.6, 0.9), s3)
		rxf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(sc), Vector3(x3, h3 + sc.y * 0.3, z3)))
		var g := rng.randf_range(0.55, 0.72)
		rcols.append(Color(g, g, g + 0.06))
		if s3 > 0.8:
			var key := snappedf(s3, 0.2)
			var shp: SphereShape3D
			if rshape_cache.has(key):
				shp = rshape_cache[key] as SphereShape3D
			else:
				shp = SphereShape3D.new()
				shp.radius = s3 * 0.8
				rshape_cache[key] = shp
			var cs := CollisionShape3D.new()
			cs.shape = shp
			cs.position = Vector3(x3, h3 + 0.1, z3)
			rock_body.add_child(cs)
	add_child(Props.make_multimesh_chunked(rsph, Props.mat(Color.WHITE, "", 1.0, true), rxf, rcols))


# =============================================================== windmill

func _build_windmill() -> void:
	var wm := Props.make_windmill()
	_place(wm, WINDMILL_POS.x, WINDMILL_POS.y, -PI * 0.5, -0.3)
	windmill_blades = wm.get_node("Blades") as Node3D


# =============================================================== sky, light, sun, clouds

func _build_sky() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.5, 0.92)
	sky_mat.sky_horizon_color = Color(0.72, 0.88, 1.0)
	sky_mat.ground_horizon_color = Color(0.72, 0.88, 1.0)
	sky_mat.ground_bottom_color = Color(0.45, 0.7, 0.9)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.9, 1.0)
	env.fog_density = 0.0015
	env.fog_sky_affect = 0.35
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

	var light := DirectionalLight3D.new()
	light.name = "Sun Light"
	light.rotation_degrees = SUN_EULER
	light.light_color = Color(1.0, 0.96, 0.88)
	light.light_energy = 0.85
	light.shadow_enabled = true
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 60.0
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(light)

	var sun_dir := Basis.from_euler(Vector3(deg_to_rad(SUN_EULER.x), deg_to_rad(SUN_EULER.y), 0.0)).z
	var sun := Props.make_sun(26.0)
	add_child(sun)
	sun.look_at_from_position(sun_dir * 350.0, Vector3.ZERO, Vector3.UP)

	# clouds: one MultiMesh, root rotates slowly
	clouds_root = Node3D.new()
	clouds_root.name = "Clouds"
	add_child(clouds_root)
	var puffs: Array[Transform3D] = []
	for i in 8:
		var a := rng.randf() * TAU
		var r := rng.randf_range(50.0, 160.0)
		Props.make_cloud_puffs(rng, Vector3(cos(a) * r, rng.randf_range(65.0, 90.0), sin(a) * r), puffs)
	var csph := SphereMesh.new()
	csph.radius = 1.0
	csph.height = 2.0
	csph.radial_segments = 8
	csph.rings = 4
	var cm := Props.make_multimesh(csph, Props.mat_unshaded(Color(1, 1, 1)), puffs)
	cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds_root.add_child(cm)


# =============================================================== boundary

func _build_boundary() -> void:
	var body := StaticBody3D.new()
	body.name = "BoundaryWalls"
	body.collision_layer = 1
	body.collision_mask = 1
	add_child(body)
	var segs := 48
	var R := ISLAND_R * 0.9
	var pts := PackedVector2Array()
	for k in segs + 1:
		var a := TAU * k / segs
		var cx := cos(a)
		var sx := sin(a)
		var nrm := pow(pow(absf(cx), 4.0) + pow(absf(sx), 4.0), 0.25)
		pts.append(Vector2(cx, sx) / nrm * R)
	for k in segs:
		var p0 := pts[k]
		var p1 := pts[k + 1]
		var d := p1 - p0
		var mid := (p0 + p1) * 0.5
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(d.length() + 1.0, 14.0, 1.0)
		cs.shape = box
		cs.transform = Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)), Vector3(mid.x, 3.0, mid.y))
		body.add_child(cs)
