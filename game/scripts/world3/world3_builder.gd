extends Node3D
## "Kartopu Adası" (map id "winter"): small snowy island (~110 m). Public API: get_height_at(x, z),
## get_water_level_at(x, z). Same pattern as world2_builder.gd (STAGES built one per frame by main.gd).
## Layout constants live in winter_layout.gd (features read them from there). Buildings are merged,
## vertex-coloured meshes (winter_model.gd): one draw call per region + one emissive "glow" mesh.

const Props := preload("res://scripts/world/props.gd")
const WL := preload("res://scripts/world3/winter_layout.gd")
const WM := preload("res://scripts/world3/winter_model.gd")
const InteractableScript := preload("res://scripts/core/interactable.gd")

const N := WL.N
const CELL := WL.CELL
const ORIGIN := WL.ORIGIN
const R := WL.R
const WATER_Y := WL.WATER_Y
const BANK_H := WL.BANK_H
const SUN_EULER := Vector3(-38.0, 35.0, 0.0)
const CAPE_H := 3.4
const TERRACE_H := 3.0

const COL_SNOW := Color(0.93, 0.96, 1.0)
const COL_SNOW_B := Color(0.84, 0.9, 0.98)
const COL_ROCK := Color(0.6, 0.66, 0.76)
const COL_PATH := Color(0.78, 0.84, 0.93)
const COL_SHORE := Color(0.74, 0.86, 0.95)
const SEA_A := Color(0.36, 0.7, 0.8, 0.9)
const SEA_B := Color(0.44, 0.78, 0.86, 0.9)

## Build steps in order; main.gd runs them one per frame while the loading screen animates.
const STAGES: Array[String] = ["_build_heights", "_build_terrain", "_build_water", "_build_dock_and_spawn",
	"_build_trees", "_build_landmarks", "_build_spots", "_build_snow", "_build_sky", "_build_boundary"]

var heights := PackedFloat32Array()
var noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var keepouts: Array[Vector3] = []
var tree_pos: Array[Vector2] = []
var sea: MeshInstance3D
var sea_mat: StandardMaterial3D
var snow: CPUParticles3D
var clouds_root: Node3D
var lighthouse_lamp: MeshInstance3D
var _sweep: Node3D
var _lamp_mat: StandardMaterial3D
var _vmat: StandardMaterial3D
var _glow: Array = []
var _reached: Dictionary = {}
var _reach_t := 0.0
var _t := 0.0


func _ready() -> void:
	rng.seed = 3131
	noise.seed = 9191
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.03
	noise.fractal_octaves = 3
	_vmat = Props.mat(Color.WHITE, "", 0.9, true)
	keepouts.append(Vector3(WL.SQUARE.x, WL.SQUARE.y, WL.SQUARE_R + 1.0))
	keepouts.append(Vector3(0, 36, 7.0))
	keepouts.append(Vector3(0, 46, 6.0))
	keepouts.append(Vector3(WL.GREENHOUSE.x, WL.GREENHOUSE.y + 5.0, 11.0))
	keepouts.append(Vector3(WL.SNOWMAN_GARDEN.x, WL.SNOWMAN_GARDEN.y, 9.5))
	keepouts.append(Vector3(WL.LAKE.x, WL.LAKE.y, WL.LAKE_R + 3.0))
	keepouts.append(Vector3(WL.PENGUIN_COVE.x, WL.PENGUIN_COVE.y, 5.0))
	keepouts.append(Vector3(WL.MINE.x,WL.MINE.y,8.0))
	keepouts.append(Vector3(WL.CABIN.x, WL.CABIN.y, 5.5))
	keepouts.append(Vector3(WL.CAPE.x, WL.CAPE.y, WL.CAPE_R + 2.0))
	keepouts.append(Vector3(WL.TERRACE.x, WL.TERRACE.y, WL.TERRACE_R + 2.0))
	for z in range(-40, -8, 5):
		keepouts.append(Vector3(0, z, 7.5))
	if not GameState.game_event.is_connected(_on_game_event):
		GameState.game_event.connect(_on_game_event)
	if not has_meta("staged"):
		for st in STAGES:
			call(st)


func _process(delta: float) -> void:
	_t += delta
	if _sweep != null:
		var sky := get_tree().get_first_node_in_group("day_night")
		_sweep.visible = is_lighthouse_lit() and sky != null and float(sky.get("_night_f")) > 0.3
		if _sweep.visible:
			_sweep.rotate_y(delta * 0.56)
	if sea != null:
		sea.position.y = WATER_Y + sin(_t * 0.7) * 0.04
		sea_mat.albedo_color = SEA_A.lerp(SEA_B, 0.5 + 0.5 * sin(_t * 0.5))
	if clouds_root != null:
		clouds_root.rotate_y(delta * 0.01)
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if snow != null and pl != null:
		snow.global_position = Vector3(pl.global_position.x, pl.global_position.y + 12.0, pl.global_position.z)
	_reach_t += delta
	if _reach_t >= 0.5 and pl != null:
		_reach_t = 0.0
		_check_places(pl.global_position)


# ---------------------------------------------------------------- height API

func get_water_level_at(_x: float, _z: float) -> float:
	return WATER_Y


func get_height_at(x: float, z: float) -> float:
	if absf(x-WL.CAVERN.x)<25 and absf(z)<25:
		return WL.CAVERN.y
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


func _rnorm(x: float, z: float) -> float:
	var x2 := x * x
	var z2 := z * z
	return sqrt(sqrt(x2 * x2 + z2 * z2)) / R


func _flat(h: float, pos: Vector2, c: Vector2, r0: float, r1: float, target: float = BANK_H) -> float:
	return lerpf(h, target, 1.0 - smoothstep(r0, r1, pos.distance_to(c)))


## Sled hill bump: top at SLED_TOP, long gentle south flank (the run), shorter north flank.
func _hill(x: float, z: float) -> float:
	var dx := (x - WL.SLED_TOP.x) / 1.25
	var dz := z - WL.SLED_TOP.y
	dz = dz / 1.5 if dz > 0.0 else dz / 0.95
	var d := sqrt(dx * dx + dz * dz)
	return WL.SLED_HILL_H * (1.0 - smoothstep(3.0, 17.0, d))


func _compute_height(x: float, z: float) -> float:
	var pos := Vector2(x, z)
	var r := _rnorm(x, z) + noise.get_noise_2d(x * 1.7 + 100.0, z * 1.7) * 0.04
	var n := noise.get_noise_2d(x, z) * 0.5 + 0.5
	var damp := clampf((0.8 - r) / 0.12, 0.0, 1.0)
	var h := 1.0 + n * n * 2.2 * damp
	h = _flat(h, pos, WL.SQUARE, WL.SQUARE_R, WL.SQUARE_R + 8.0)
	h = _flat(h, pos, Vector2(0, 41), 5.0, 11.0)
	h = _flat(h, pos, WL.GREENHOUSE + Vector2(0, 5), 9.0, 14.0)
	h = _flat(h, pos, WL.SNOWMAN_GARDEN, 8.0, 13.0)
	h = _flat(h, pos, WL.LAKE, WL.LAKE_R + 1.0, WL.LAKE_R + 6.0)
	h = _flat(h, pos, WL.PENGUIN_COVE, 3.0, 7.0)
	h = _flat(h, pos, WL.CABIN, 5.0, 9.0)
	h += _hill(x, z)
	h = _flat(h,pos,WL.MINE,5.5,8.0)
	var t := smoothstep(0.0, 1.0, clampf((1.0 - r) / 0.2, 0.0, 1.0))
	var out := lerpf(-2.0, h, t)
	# raised rocky plateaus (after the shore falloff so they stand out as little cliffs)
	out = _flat(out, pos, WL.CAPE, 6.0, 10.0, CAPE_H)
	out = _flat(out, pos, WL.TERRACE, WL.TERRACE_R, WL.TERRACE_R + 4.0, TERRACE_H)
	return out


func _dist_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)


func path_dist(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := 1e9
	for seg in WL.PATHS:
		best = minf(best, _dist_seg(p, seg[0], seg[1]))
	return best


func _build_heights() -> void:
	var w := N + 1
	heights.resize(w * w)
	for j in range(w):
		for i in range(w):
			heights[j * w + i] = _compute_height(ORIGIN + i * CELL, ORIGIN + j * CELL)


func _vertex_color(x: float, z: float, h: float, slope: float) -> Color:
	var gn := noise.get_noise_2d(x * 2.0 + 50.0, z * 2.0) * 0.5 + 0.5
	var c := COL_SNOW.lerp(COL_SNOW_B, smoothstep(0.35, 0.85, gn) * 0.8)
	c = c.lerp(COL_ROCK, smoothstep(0.9, 1.5, slope) * 0.6)
	c = c.lerp(COL_SHORE, 1.0 - smoothstep(0.1, 0.8, h))
	c = c.lerp(COL_ROCK.darkened(0.15), 1.0 - smoothstep(-1.4, -0.3, h))
	var pd := path_dist(x, z)
	c = c.lerp(COL_PATH, (1.0 - smoothstep(1.3, 2.6, pd)) * 0.9)
	var p := Vector2(x, z)
	# packed snow plaza around the festival tree
	c = c.lerp(COL_PATH.lightened(0.15), (1.0 - smoothstep(7.0, 10.0, p.distance_to(WL.SQUARE + Vector2(0, 3)))) * 0.8)
	# sled run: smooth light-blue track with two darker grooves
	var on_run := absf(x) < WL.SLED_WIDTH * 0.5 and z > WL.SLED_START.y - 1.0 and z < WL.SLED_FINISH.y + 1.0
	if on_run:
		c = c.lerp(Color(0.86, 0.93, 1.0), 0.7)
		if absf(absf(x) - 1.4) < 0.9:
			c = c.lerp(Color(0.7, 0.8, 0.95), 0.6)
	# lake shore: icy blue ring
	c = c.lerp(COL_SHORE, (1.0 - smoothstep(WL.LAKE_R, WL.LAKE_R + 2.5, p.distance_to(WL.LAKE))) * 0.6)
	return c


func _build_terrain() -> void:
	var w := N + 1
	var cols := PackedColorArray()
	cols.resize(w * w)
	for j in range(w):
		for i in range(w):
			var idx := j * w + i
			var hx0 := heights[j * w + maxi(i - 1, 0)]
			var hx1 := heights[j * w + mini(i + 1, N)]
			var hz0 := heights[maxi(j - 1, 0) * w + i]
			var hz1 := heights[mini(j + 1, N) * w + i]
			var slope := Vector2(hx1 - hx0, hz1 - hz0).length() / (2.0 * CELL)
			cols[idx] = _vertex_color(ORIGIN + i * CELL, ORIGIN + j * CELL, heights[idx], slope)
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
			var n1 := (c - a).cross(b - a).normalized()
			var col1 := (cols[ia] + cols[ib] + cols[ic]) / 3.0
			verts[k] = a
			verts[k + 1] = b
			verts[k + 2] = c
			var n2 := (c - b).cross(d - b).normalized()
			var col2 := (cols[ib] + cols[id] + cols[ic]) / 3.0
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
	var mi := MeshInstance3D.new()
	mi.name = "TerrainMesh"
	mi.mesh = mesh
	mi.material_override = _vmat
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


func _build_water() -> void:
	sea_mat = StandardMaterial3D.new()
	sea_mat.albedo_color = SEA_A
	sea_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sea_mat.roughness = 0.15
	var pm := PlaneMesh.new()
	pm.size = Vector2(1500, 1500)
	sea = MeshInstance3D.new()
	sea.name = "Sea"
	sea.mesh = pm
	sea.material_override = sea_mat
	sea.position = Vector3(0, WATER_Y, 0)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	# floating ice floes around the shore (one MultiMesh)
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	var tries := 0
	while xf.size() < 34 and tries < 3000:
		tries += 1
		var a := rng.randf() * TAU
		var rr := rng.randf_range(0.98, 1.22)
		var ca := cos(a)
		var sa := sin(a)
		var nrm := pow(pow(absf(ca), 4.0) + pow(absf(sa), 4.0), 0.25)
		var x := ca / nrm * R * rr
		var z := sa / nrm * R * rr
		if absf(x) < 7.0 and z > 40.0:
			continue   # keep the boat lane free
		if get_height_at(x, z) > WATER_Y - 0.3:
			continue
		var s := rng.randf_range(1.0, 2.6)
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.35, s * rng.randf_range(0.7, 1.0))), Vector3(x, WATER_Y + 0.05, z)))
		cols.append(Color(0.9, 0.96, 1.0).lerp(Color(0.72, 0.88, 0.98), rng.randf()))
	var floe := SphereMesh.new()
	floe.radius = 1.0
	floe.height = 2.0
	floe.radial_segments = 6
	floe.rings = 3
	var mm := Props.make_multimesh_chunked(floe, _vmat, xf, cols, false, 60.0)
	mm.name = "IceFloes"
	add_child(mm)


# ---------------------------------------------------------------- dock + spawn

func _build_dock_and_spawn() -> void:
	var s: Array = []
	WM.pier(s, WL.PIER_LEN, 2.6)
	var pier := _mesh_node("Pier", s)
	pier.position = Vector3(WL.PIER_X, 0.7, WL.PIER_Z0)
	add_child(pier)
	var body := StaticBody3D.new()
	body.name = "PierCollider"
	body.collision_layer = 1
	body.collision_mask = 1
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 0.2, WL.PIER_LEN)
	cs.shape = box
	cs.position = Vector3(WL.PIER_X, 0.7, WL.PIER_Z0 + WL.PIER_LEN * 0.5)
	body.add_child(cs)
	add_child(body)
	var spot := Marker3D.new()
	spot.name = "BoatSpot"
	spot.position = WL.BOAT_SPOT
	add_child(spot)
	for sx in [-1.0, 1.0]:
		_place(Props.make_lamp(), sx * 2.2, WL.PIER_Z0 - 2.0)
	var spawn := Marker3D.new()
	spawn.name = "PlayerSpawn"
	spawn.position = Vector3(WL.SPAWN.x, get_height_at(WL.SPAWN.x, WL.SPAWN.y) + 1.0, WL.SPAWN.y)
	add_child(spawn)


func _place(node: Node3D, x: float, z: float, yaw: float = 0.0, dy: float = 0.0) -> void:
	node.position = Vector3(x, get_height_at(x, z) + dy, z)
	node.rotation.y = yaw
	add_child(node)


func _mesh_node(node_name: String, parts: Array) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = WM.merge(parts)
	mi.material_override = _vmat
	return mi


# ---------------------------------------------------------------- trees

func _spot_ok(x: float, z: float, max_r: float, min_d2: float) -> bool:
	if _rnorm(x, z) > max_r:
		return false
	if get_height_at(x, z) < 0.9:
		return false
	for k in keepouts:
		if (x - k.x) * (x - k.x) + (z - k.y) * (z - k.y) < k.z * k.z:
			return false
	if path_dist(x, z) < 3.2:
		return false
	for p in tree_pos:
		if (p.x - x) * (p.x - x) + (p.y - z) * (p.y - z) < min_d2:
			return false
	return true


func _build_trees() -> void:
	var body := StaticBody3D.new()
	body.name = "TreeColliders"
	body.collision_layer = 1
	body.collision_mask = 1
	add_child(body)
	var shp := CylinderShape3D.new()
	shp.radius = 0.45
	shp.height = 3.0
	var xf: Array[Transform3D] = []
	# dense forest west of the square
	var tries := 0
	var forest := 0
	while forest < 40 and tries < 3000:
		tries += 1
		var a := rng.randf() * TAU
		var rr := sqrt(rng.randf()) * WL.FOREST_R
		var x := WL.FOREST.x + cos(a) * rr
		var z := WL.FOREST.y + sin(a) * rr * 1.25
		if not _spot_ok(x, z, 0.86, 9.0):
			continue
		tree_pos.append(Vector2(x, z))
		forest += 1
	# scattered pines elsewhere
	tries = 0
	var scattered := 0
	while scattered < 26 and tries < 4000:
		tries += 1
		var x2 := rng.randf_range(-52.0, 52.0)
		var z2 := rng.randf_range(-52.0, 46.0)
		if not _spot_ok(x2, z2, 0.84, 30.0):
			continue
		tree_pos.append(Vector2(x2, z2))
		scattered += 1
	for p in tree_pos:
		var s := rng.randf_range(0.8, 1.25)
		var h := get_height_at(p.x, p.y)
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.95, 1.15), s)), Vector3(p.x, h - 0.1, p.y)))
		var cs := CollisionShape3D.new()
		cs.shape = shp
		cs.position = Vector3(p.x, h + 1.5, p.y)
		body.add_child(cs)
	var pine := WM.merge(WM.pine_parts())
	var mm := Props.make_multimesh_chunked(pine, _vmat, xf)
	mm.name = "SnowyPines"
	add_child(mm)
	# rocks on the cliffs + snow mounds (decorative, thinned on low quality)
	var rxf: Array[Transform3D] = []
	var rcols: Array[Color] = []
	var mxf: Array[Transform3D] = []
	tries = 0
	while (rxf.size() < 26 or mxf.size() < 30) and tries < 4000:
		tries += 1
		var x3 := rng.randf_range(-54.0, 54.0)
		var z3 := rng.randf_range(-54.0, 50.0)
		var h3 := get_height_at(x3, z3)
		var r3 := _rnorm(x3, z3)
		if path_dist(x3, z3) < 2.5:
			continue
		var blocked := false
		for k in keepouts:
			if (x3 - k.x) * (x3 - k.x) + (z3 - k.y) * (z3 - k.y) < k.z * k.z * 0.8:
				blocked = true
		if r3 > 0.84 and r3 < 0.98 and h3 > -0.6 and rxf.size() < 26 and not (absf(x3) < 6.0 and z3 > 38.0):
			var s3 := rng.randf_range(0.8, 2.0)
			rxf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s3 * 1.3, s3 * 0.8, s3)), Vector3(x3, h3 - 0.1, z3)))
			var g := rng.randf_range(0.58, 0.72)
			rcols.append(Color(g, g * 1.04, g * 1.14))
		elif not blocked and r3 < 0.8 and h3 > 0.9 and mxf.size() < 30:
			var s4 := rng.randf_range(0.5, 1.2)
			mxf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s4 * 1.4, s4 * 0.45, s4)), Vector3(x3, h3, z3)))
	var rsph := SphereMesh.new()
	rsph.radius = 1.0
	rsph.height = 2.0
	rsph.radial_segments = 5
	rsph.rings = 3
	var rocks := Props.make_multimesh_chunked(rsph, _vmat, rxf, rcols, false, 60.0)
	rocks.name = "Rocks"
	add_child(rocks)
	var mcol: Array[Color] = []
	for i in mxf.size():
		mcol.append(Color(0.97, 0.98, 1.0))
	var mounds := Props.make_multimesh_chunked(rsph, _vmat, mxf, mcol, true, 60.0)
	mounds.name = "SnowMounds"
	add_child(mounds)


# ---------------------------------------------------------------- landmarks (merged per region)

func _at(p: Vector2, dy: float = 0.0) -> Vector3:
	return Vector3(p.x, get_height_at(p.x, p.y) + dy, p.y)


func _xf(p: Vector2, yaw_deg: float = 0.0, dy: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), _at(p, dy))


func _region(node_name: String, parts: Array) -> MeshInstance3D:
	var mi := _mesh_node(node_name, parts)
	add_child(mi)
	return mi


func _collider(body: StaticBody3D, size: Vector3, center: Vector3, yaw_deg: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), center)
	body.add_child(cs)


func _cyl_collider(body: StaticBody3D, radius: float, height: float, center: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	cs.shape = c
	cs.position = center
	body.add_child(cs)


func _build_landmarks() -> void:
	var body := StaticBody3D.new()
	body.name = "LandmarkColliders"
	body.collision_layer = 1
	body.collision_mask = 1
	add_child(body)
	_glow.clear()
	_build_square(body)
	_build_greenhouse(body)
	_build_snowman_garden(body)
	_build_lake(body)
	_build_forest_cabin(body)
	_build_sled_hill(body)
	_build_cape(body)
	_build_terrace(body)
	# all warm windows / ornaments / bulbs of the island: one emissive mesh
	var gm := MeshInstance3D.new()
	gm.name = "WarmGlow"
	gm.mesh = WM.merge(_glow)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.material_override = m
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gm)


func _build_square(body: StaticBody3D) -> void:
	var s: Array = []
	var p: Array = []
	var g: Array = []
	WM.cafe(p, g)
	var cafe_xf := _xf(WL.CAFE, 0.0)
	WM.place(p, cafe_xf, s)
	WM.place(g, cafe_xf, _glow)
	_collider(body, Vector3(7.2, 4.0, 5.2), cafe_xf.origin + Vector3(0, 2.0, 0))
	p = []
	g = []
	WM.bakery(p, g)
	var bak_xf := _xf(WL.BAKERY, 0.0)
	WM.place(p, bak_xf, s)
	WM.place(g, bak_xf, _glow)
	_collider(body, Vector3(6.2, 4.0, 5.0), bak_xf.origin + Vector3(0, 2.0, 0))
	_collider(body, Vector3(2.0, 3.0, 2.4), bak_xf.origin + Vector3(3.7, 1.5, 0.6))
	p = []
	g = []
	WM.festival_tree(p, g)
	var tree_xf := _xf(WL.FESTIVAL_TREE)
	WM.place(p, tree_xf, s)
	WM.place(g, tree_xf, _glow)
	_cyl_collider(body, 1.6, 3.0, tree_xf.origin + Vector3(0, 1.5, 0))
	p = []
	WM.market_stall(p, g)
	var mk_xf := _xf(WL.MARKET, 180.0 + 20.0)
	WM.place(p, mk_xf, s)
	_collider(body, Vector3(3.3, 1.2, 1.3), mk_xf.origin + Vector3(0, 0.6, 0), 200.0)
	for bp in WL.SQUARE_BENCHES:
		var b2: Vector2 = bp
		var yaw := rad_to_deg(atan2(WL.FESTIVAL_TREE.x - b2.x, WL.FESTIVAL_TREE.y - b2.y))
		WM.bench(s, _at(b2), yaw)
		_collider(body, Vector3(1.8, 0.9, 0.6), _at(b2, 0.45), yaw)
	WM.signpost(s, _at(Vector2(2.6, 36)), deg_to_rad(15.0))
	_region("CafeSquare", s)
	for lp in WL.SQUARE_LAMPS:
		var l2: Vector2 = lp
		_place(Props.make_lamp(), l2.x, l2.y)


func _build_greenhouse(body: StaticBody3D) -> void:
	var s: Array = []
	var p: Array = []
	var g: Array = []
	WM.greenhouse(p, g, WL.GREENHOUSE_SIZE)
	var xf := _xf(WL.GREENHOUSE)
	WM.place(p, xf, s)
	WM.place(g, xf, _glow)
	_collider(body, Vector3(WL.GREENHOUSE_SIZE.x, 3.0, WL.GREENHOUSE_SIZE.y), xf.origin + Vector3(0, 1.5, 0))
	for bp in WL.GREENHOUSE_PLOTS:
		WM.raised_bed(s, _at(bp))
	_region("Greenhouse", s)


func _build_snowman_garden(body: StaticBody3D) -> void:
	var s: Array = []
	var c := WL.SNOWMAN_GARDEN
	var hx := 7.0
	var hz := 6.0
	var corners := [Vector2(c.x - hx, c.y - hz), Vector2(c.x + hx, c.y - hz), Vector2(c.x + hx, c.y + hz), Vector2(c.x - hx, c.y + hz)]
	# north, east, south (with a gate gap in the middle), west (gap toward the square road)
	var runs := [
		[corners[0], corners[1]], [corners[1], corners[2]],
		[corners[2], Vector2(c.x + 1.5, c.y + hz)], [Vector2(c.x - 1.5, c.y + hz), corners[3]],
		[corners[3], Vector2(c.x - hx, c.y + 1.6)], [Vector2(c.x - hx, c.y - 1.6), corners[0]],
	]
	for r in runs:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		WM.fence(s, _at(a), _at(b))
		var mid := (a + b) * 0.5
		var d := b - a
		_collider(body, Vector3(0.25, 1.1, d.length()), _at(mid, 0.55), rad_to_deg(atan2(d.x, d.y)))
	for pp in WL.SNOWMAN_PEDESTALS:
		WM.pedestal(s, _at(pp))
	# one finished snowman by the gate as an example (Paket 8 builds the real ones on the pedestals)
	WM.snowman(s, _at(Vector2(c.x - 3.5, c.y + hz + 1.6)), 0.3)
	_cyl_collider(body, 0.6, 2.0, _at(Vector2(c.x - 3.5, c.y + hz + 1.6), 1.0))
	_region("SnowmanGarden", s)


func _ice_disc(s: Array, center: Vector3, radius: float) -> void:
	# irregular frozen lake surface: big flat disc + overlapping lobes
	s.append(WM.part("cyl12", Vector3(radius * 2.0, 0.08, radius * 1.8), center, WM.ICE))
	var lobes := [Vector3(-6, 0, 4), Vector3(5, 0, 5), Vector3(7, 0, -4), Vector3(-5, 0, -6)]
	for l in lobes:
		var lv: Vector3 = l
		s.append(WM.part("cyl12", Vector3(9.0, 0.07, 8.0), center + lv * (radius / 12.0) + Vector3(0, -0.005, 0), WM.ICE.lightened(0.08)))
	# cracks / shine streaks
	for i in 5:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(2.0, radius * 0.7)
		s.append(WM.part("box", Vector3(rng.randf_range(2.0, 4.0), 0.02, 0.12), center + Vector3(cos(a) * rr, 0.05, sin(a) * rr), Color(0.9, 0.97, 1.0), Vector3(0, rad_to_deg(a) + 60.0, 0)))


func _build_lake(body: StaticBody3D) -> void:
	var s: Array = []
	var ice_y := get_height_at(WL.LAKE.x, WL.LAKE.y) + 0.05
	_ice_disc(s, Vector3(WL.LAKE.x, ice_y, WL.LAKE.y), WL.LAKE_R)
	for hp in WL.ICE_HOLES:
		var h2: Vector2 = hp
		s.append(WM.part("cyl12", Vector3(2.2, 0.14, 2.2), Vector3(h2.x, ice_y + 0.03, h2.y), WM.SNOW))
		s.append(WM.part("cyl12", Vector3(1.5, 0.15, 1.5), Vector3(h2.x, ice_y + 0.05, h2.y), Color(0.1, 0.28, 0.48)))
		# little stool + fishing rod stand
		s.append(WM.part("box", Vector3(0.6, 0.4, 0.6), Vector3(h2.x - 1.6, ice_y + 0.2, h2.y + 0.4), WM.WOOD))
		s.append(WM.part("cyl", Vector3(0.05, 1.6, 0.05), Vector3(h2.x - 1.1, ice_y + 0.7, h2.y), WM.WOOD_D, Vector3(0, 0, -50)))
	# penguin cove: ice blocks arc around the east shore
	var cove := WL.PENGUIN_COVE
	for i in 9:
		var a := deg_to_rad(-80.0 + i * 20.0)
		var rr := 4.2 + (i % 2) * 0.8
		var bs := rng.randf_range(1.2, 2.0)
		var bp := Vector2(cove.x + cos(a) * rr, cove.y + sin(a) * rr)
		s.append(WM.part("box", Vector3(bs, bs * 0.9, bs), _at(bp, bs * 0.35), Color(0.82, 0.93, 1.0).lerp(WM.ICE, rng.randf()), Vector3(rng.randf_range(-8, 8), rng.randf() * 90.0, rng.randf_range(-8, 8))))
		_collider(body, Vector3(bs * 0.9, bs, bs * 0.9), _at(bp, bs * 0.4))
	_region("FrozenLake", s)
	# placeholder penguins (Paket 8 replaces them with animated ones)
	var pg: Array = []
	var pens := [Vector2(cove.x - 1.0, cove.y - 1.2), Vector2(cove.x + 0.8, cove.y + 0.6), Vector2(cove.x - 0.4, cove.y + 1.8)]
	for i in pens.size():
		WM.penguin(pg, _at(pens[i]), -PI * 0.5 + i * 0.4, 1.0 if i != 2 else 0.7)
	var pn := _mesh_node("PenguinPlaceholders", pg)
	pn.add_to_group("winter_placeholder")
	pn.set_meta("spot_id", "penguins")
	add_child(pn)


func _build_forest_cabin(body: StaticBody3D) -> void:
	var s: Array = []
	var p: Array = []
	var g: Array = []
	WM.log_cabin(p, g)
	var xf := _xf(WL.CABIN, 10.0)
	WM.place(p, xf, s)
	WM.place(g, xf, _glow)
	_collider(body, Vector3(5.2, 4.0, 4.2), xf.origin + Vector3(0, 2.0, 0), 10.0)
	for i in WL.WOOD_PILES.size():
		WM.log_pile(s, _at(WL.WOOD_PILES[i]), 0.4 + i * 1.1)
		_collider(body, Vector3(1.6, 1.3, 1.9), _at(WL.WOOD_PILES[i], 0.65), rad_to_deg(0.4 + i * 1.1))
	_region("ForestCabin", s)


func _build_sled_hill(body: StaticBody3D) -> void:
	var s: Array = []
	var p: Array = []
	var g: Array = []
	WM.sled_hut(p, g)
	var hut_xf := _xf(WL.SLED_TOP + Vector2(-4.2, -1.0), 30.0, -0.1)
	WM.place(p, hut_xf, s)
	WM.place(g, hut_xf, _glow)
	_collider(body, Vector3(3.0, 2.6, 2.6), hut_xf.origin + Vector3(0, 1.3, 0), 30.0)
	var flag_cols: Array[Color] = [Color(0.95, 0.3, 0.3), Color(0.3, 0.55, 1.0), Color(1.0, 0.8, 0.2), Color(0.35, 0.8, 0.4)]
	for i in WL.SLED_FLAGS.size():
		var fp: Vector2 = WL.SLED_FLAGS[i]
		WM.flag(s, _at(fp, -0.05), flag_cols[i % flag_cols.size()], fp.x < 0.0)
	# bunting poles along the run edges
	for z in range(int(WL.SLED_START.y), int(WL.SLED_FINISH.y), 6):
		for sx in [-1.0, 1.0]:
			s.append(WM.part("cyl", Vector3(0.12, 1.2, 0.12), _at(Vector2(sx * (WL.SLED_WIDTH * 0.5 + 0.4), z), 0.55), WM.WOOD_D))
			s.append(WM.part("ball", Vector3(0.32, 0.32, 0.32), _at(Vector2(sx * (WL.SLED_WIDTH * 0.5 + 0.4), z), 1.25), flag_cols[(z + int(sx)) % 4 if (z + int(sx)) % 4 >= 0 else 0]))
	p = []
	WM.finish_arch(p, g, WL.SLED_WIDTH)
	var arch_xf := _xf(WL.SLED_FINISH, 0.0, -0.05)
	var gp: Array = []
	WM.place(p, arch_xf, s)
	WM.place(g.slice(g.size() - 6), arch_xf, gp)
	_glow.append_array(gp)
	for sx in [-1.0, 1.0]:
		_collider(body, Vector3(0.45, 3.4, 0.45), arch_xf.origin + Vector3(sx * WL.SLED_WIDTH * 0.5, 1.7, 0))
	_region("SledHill", s)


func _build_cape(body: StaticBody3D) -> void:
	var s: Array = []
	var p: Array = []
	var g: Array = []
	WM.nine_house(p, g)
	var xf := _xf(WL.NINE_HOUSE, 0.0, 0.0)
	WM.place(p, xf, s)
	WM.place(g, xf, _glow)
	_collider(body, Vector3(6.2, 4.0, 5.0), xf.origin + Vector3(0, 2.0, 0))
	p = []
	g = []
	WM.lighthouse(p, g)
	var lxf := _xf(WL.LIGHTHOUSE, 30.0, -0.2)
	WM.place(p, lxf, s)
	_cyl_collider(body, 1.9, 8.0, lxf.origin + Vector3(0, 4.0, 0))
	# cape fence along the cliff (south side) like the Gemini plan
	var a := WL.CAPE + Vector2(-6.5, 5.5)
	var b := WL.CAPE + Vector2(-0.5, 6.5)
	WM.fence(s, _at(a), _at(b))
	WM.fence(s, _at(WL.NINE_HOUSE + Vector2(3.8, -2.0)), _at(WL.NINE_HOUSE + Vector2(5.0, 2.5)))
	WM.bench(s, _at(WL.NINE_HOUSE + Vector2(-4.0, 3.0)), 20.0)
	_region("NorthCape", s)
	# lighthouse lamp room: separate emissive node, bright once "lighthouse3_lit" (story feature emits it)
	var lamp := CylinderMesh.new()
	lamp.top_radius = 0.75
	lamp.bottom_radius = 0.75
	lamp.height = 1.2
	lamp.radial_segments = 10
	lamp.rings = 1
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = Color(1.0, 0.9, 0.55)
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission = Color(1.0, 0.85, 0.45)
	lighthouse_lamp = MeshInstance3D.new()
	lighthouse_lamp.name = "NorthLighthouseLamp"
	lighthouse_lamp.mesh = lamp
	lighthouse_lamp.material_override = _lamp_mat
	lighthouse_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lighthouse_lamp.position = lxf.origin + Vector3(0, WM.lighthouse_lamp_y(), 0)
	add_child(lighthouse_lamp)
	if Quality.tier != Quality.Tier.LOW:
		_sweep = Node3D.new()
		_sweep.position = lighthouse_lamp.position
		add_child(_sweep)
		var light := Props.mat_unshaded(Color(0.25, 0.23, 0.14))
		light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		light.cull_mode = BaseMaterial3D.CULL_DISABLED
		var cone := preload("res://scripts/features/harbor/harbor_model.gd").beam()
		var ray := Props.add_mesh(_sweep, cone, light, Vector3(0, 0, 8), Vector3(90, 0, 0))
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_lighthouse_lit(GameState.get_flag("lighthouse3_lit"))


func set_lighthouse_lit(on: bool) -> void:
	if _lamp_mat == null:
		return
	_lamp_mat.albedo_color = Color(1.0, 0.92, 0.6) if on else Color(0.62, 0.66, 0.74)
	_lamp_mat.emission_energy_multiplier = 3.0 if on else 0.0
	_lamp_mat.emission_enabled = on


func is_lighthouse_lit() -> bool:
	return _lamp_mat != null and _lamp_mat.emission_enabled


func _build_terrace(body: StaticBody3D) -> void:
	var s: Array = []
	var c := WL.TERRACE
	var segs := 12
	for k in segs:
		var a0 := TAU * k / segs
		var a1 := TAU * (k + 1) / segs
		if k == 7:
			continue   # opening toward the path (south-west)
		var p0 := c + Vector2(cos(a0), sin(a0)) * (WL.TERRACE_R - 0.6)
		var p1 := c + Vector2(cos(a1), sin(a1)) * (WL.TERRACE_R - 0.6)
		WM.fence(s, _at(p0), _at(p1))
		var d := p1 - p0
		_collider(body, Vector3(0.25, 1.1, d.length()), _at((p0 + p1) * 0.5, 0.55), rad_to_deg(atan2(d.x, d.y)))
	WM.bench(s, _at(c + Vector2(-1.5, -2.6)), 200.0)
	WM.telescope(s, _at(c + Vector2(2.0, -1.0)), PI + 0.6)
	_region("Terrace", s)


# ---------------------------------------------------------------- placeholder interactions (Dalga 3 replaces)

func _build_spots() -> void:
	var root := Node3D.new()
	root.name = "WinterSpots"
	add_child(root)
	for id in WL.SPOTS:
		var sp: Dictionary = WL.SPOTS[id]
		var pos: Vector2 = sp["pos"]
		var it: Area3D = InteractableScript.new()
		it.name = "Spot_" + str(id)
		it.set("prompt", str(sp["prompt"]))
		it.set("radius", float(sp.get("radius", 2.2)))
		it.position = _at(pos, 1.0)
		it.add_to_group("winter_placeholder")
		it.set_meta("spot_id", str(id))
		it.connect("interacted", _on_spot.bind(str(id)))
		root.add_child(it)


func _on_spot(_player: Node, id: String) -> void:
	var sp: Dictionary = WL.SPOTS.get(id, {})
	if sp.is_empty():
		return
	GameState.emit_event("winter_spot", {"id": id})
	if id == "lighthouse":
		if GameState.get_flag("lighthouse3_lit"):
			UI.toast("Işık Yolu açık! Tekneler eve dönebiliyor.")
		elif not GameState.get_flag("north_key"):
			UI.toast("Anahtar Deniz Nine’de. Yanındaki evin önünde seni bekliyor!")
		else:
			GameState.set_flag("lighthouse3_lit", true)
			GameState.emit_event("lighthouse3_lit", {})
			GameState.save_game()
		return
	if Engine.has_singleton("UI") or get_tree().root.has_node("UI"):
		UI.open_dialog(str(sp["prompt"]), str(sp["text"]), [{"id": "ok", "text": "Tamam"}], Callable(), null, str(sp.get("icon", "")))


## World position of a placeholder spot (y = ground).
func spot_world(id: String) -> Vector3:
	var sp: Dictionary = WL.SPOTS.get(id, {})
	if sp.is_empty():
		return Vector3.ZERO
	return _at(sp["pos"])


func _check_places(p: Vector3) -> void:
	for id in WL.PLACES:
		if _reached.has(id):
			continue
		var pl: Array = WL.PLACES[id]
		var c: Vector2 = pl[0]
		if Vector2(p.x, p.z).distance_to(c) < float(pl[1]):
			_reached[id] = true
			GameState.emit_event("reach", {"place": id, "map": WL.MAP_ID})


func _on_game_event(event_name: String, _payload: Dictionary) -> void:
	if event_name == "lighthouse3_lit":
		set_lighthouse_lit(true)


# ---------------------------------------------------------------- falling snow

func _build_snow() -> void:
	var amount := 0
	match Quality.tier:
		Quality.Tier.LOW:
			amount = 0
		Quality.Tier.MEDIUM:
			amount = 50
		_:
			amount = 110
	if amount <= 0:
		return
	snow = CPUParticles3D.new()
	snow.name = "Snowfall"
	snow.amount = amount
	snow.lifetime = 8.0
	snow.preprocess = 8.0
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.16)
	snow.mesh = quad
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 1, 1, 0.95)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	snow.material_override = m
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(22, 0.5, 22)
	snow.direction = Vector3(0.2, -1, 0.1)
	snow.spread = 15.0
	snow.initial_velocity_min = 0.8
	snow.initial_velocity_max = 1.4
	snow.gravity = Vector3(0.15, -0.4, 0.05)
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(snow)
	snow.position = Vector3(0, 14, 30)


# ---------------------------------------------------------------- sky / sun / boundary

func _build_sky() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.42, 0.6, 0.9)
	sky_mat.sky_horizon_color = Color(0.86, 0.93, 1.0)
	sky_mat.ground_horizon_color = Color(0.86, 0.93, 1.0)
	sky_mat.ground_bottom_color = Color(0.6, 0.66, 0.75)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.fog_enabled = true
	env.fog_light_color = Color(0.85, 0.92, 1.0)
	env.fog_density = 0.0025
	env.fog_sky_affect = 0.35
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)
	var light := DirectionalLight3D.new()
	light.name = "Sun Light"
	light.rotation_degrees = SUN_EULER
	light.light_color = Color(1.0, 0.96, 0.9)
	light.light_energy = 0.85
	light.shadow_enabled = true
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 60.0
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(light)
	var sun_dir := Basis.from_euler(Vector3(deg_to_rad(SUN_EULER.x), deg_to_rad(SUN_EULER.y), 0.0)).z
	var sun := Props.make_sun(20.0)
	add_child(sun)
	sun.look_at_from_position(sun_dir * 330.0, Vector3.ZERO, Vector3.UP)
	clouds_root = Node3D.new()
	clouds_root.name = "Clouds"
	add_child(clouds_root)
	var puffs: Array[Transform3D] = []
	for i in 6:
		var a := rng.randf() * TAU
		var r := rng.randf_range(50.0, 150.0)
		Props.make_cloud_puffs(rng, Vector3(cos(a) * r, rng.randf_range(60.0, 85.0), sin(a) * r), puffs)
	var csph := SphereMesh.new()
	csph.radius = 1.0
	csph.height = 2.0
	csph.radial_segments = 8
	csph.rings = 4
	var cm := Props.make_multimesh(csph, Props.mat_unshaded(Color(0.96, 0.98, 1.0)), puffs)
	cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds_root.add_child(cm)


func _build_boundary() -> void:
	var body := StaticBody3D.new()
	body.name = "BoundaryWalls"
	body.collision_layer = 1
	body.collision_mask = 1
	add_child(body)
	var segs := 48
	var rr := R * 1.08
	var pts := PackedVector2Array()
	for k in segs + 1:
		var a := TAU * k / segs
		var cx := cos(a)
		var sx := sin(a)
		var nrm := pow(pow(absf(cx), 4.0) + pow(absf(sx), 4.0), 0.25)
		pts.append(Vector2(cx, sx) / nrm * rr)
	for k in segs:
		var p0 := pts[k]
		var p1 := pts[k + 1]
		var d := p1 - p0
		var mid := (p0 + p1) * 0.5
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(d.length() + 1.0, 30.0, 1.0)
		cs.shape = box
		cs.transform = Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)), Vector3(mid.x, 6.0, mid.y))
		body.add_child(cs)
