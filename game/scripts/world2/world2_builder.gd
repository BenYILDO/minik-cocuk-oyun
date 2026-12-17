extends Node3D
## "Sonbahar Limanı" (map id "autumn"): small autumn island (~130 m). Public API: get_height_at(x, z), get_water_level_at(x, z).
## Farm area around (0,12) is flat and clear; dock at the south edge; spawn at (0, h+1, 30).

const Props := preload("res://scripts/world/props.gd")
const AnimalData := preload("res://scripts/features/animals/animal_data.gd")
const HarborData := preload("res://scripts/features/harbor/harbor_data.gd")

const N := 66
const CELL := 2.0
const ORIGIN := -66.0
const R := 65.0
const WATER_Y := -0.4
const BANK_H := 1.0
const FARM := Vector2(0.0, 12.0)
const HILL := Vector2(0.0, -44.0)   # Seyir Tepesi (lookout hill), moved north out of the fishermen's village
const North := preload("res://scripts/world2/world2_north.gd")
## North-half landmarks (x, 0, z) for other packages (villagers, harbor, quests). Ground y: get_poi(key).
const POI := {
	"village_square": Vector3(-34.0, 0.0, -24.0),
	"fish_hall": Vector3(-44.0, 0.0, -6.0),
	"smokehouse": Vector3(-25.0, 0.0, -2.0),
	"shipyard": Vector3(-46.0, 0.0, -40.0),
	"orchard": Vector3(32.0, 0.0, -36.0),
	"viewpoint": Vector3(0.0, 0.0, -44.0),
	"north_dock": Vector3(51.0, 0.0, -34.0),
}
## Dirt road ring (polylines, world x/z), joined to the farm path at (12, 12).
const ROADS: Array = [
	[Vector2(8,-8),Vector2(15,-11),Vector2(27,-11),Vector2(36,-18)],
	[Vector2(12, 12), Vector2(13, 2), Vector2(8, -8), Vector2(-2, -12), Vector2(-12, -14), Vector2(-20, -15), Vector2(-27, -19), Vector2(-34, -24)],
	[Vector2(-2, -12), Vector2(-10, -8), Vector2(-19, -5), Vector2(-21, 1), Vector2(-25, 3)],
	[Vector2(-34, -24), Vector2(-36, -14), Vector2(-38.5, -6)],
	[Vector2(-38.5, -6), Vector2(-40, 6), Vector2(-42, 24), Vector2(-42, 47)],
	[Vector2(-34, -24), Vector2(-37, -32), Vector2(-40.5, -34.5)],
	[Vector2(-34, -24), Vector2(-28, -32), Vector2(-16, -38), Vector2(-5, -36), Vector2(0, -34)],
	[Vector2(0, -34), Vector2(10, -31), Vector2(20, -27), Vector2(32, -27), Vector2(42, -29), Vector2(50, -34)],
	[Vector2(32, -27), Vector2(36, -18), Vector2(40, -8)],
]
## Flattened ground: [center, inner radius, outer radius] (blends to BANK_H).
const FLATS: Array = [
	[Vector2(21,-11),10.0,14.0],
	[Vector2(-34, -24), 9.0, 17.0], [Vector2(-44, -6), 9.0, 15.0], [Vector2(-25, -1), 5.0, 10.0],
	[Vector2(-44, -39), 6.0, 11.0], [Vector2(51, -34), 3.0, 8.0],
]
## Dirt / sand discs: Vector3(x, z, radius)
const YARDS: Array = [Vector3(-34, -24, 6.0), Vector3(-39.5, -6, 4.5), Vector3(-25, 1.5, 3.5), Vector3(-44, -38, 5.5), Vector3(0, -35, 3.5), Vector3(49, -34, 3.0)]
const DOCK_Z0 := 52.5
const DOCK_LEN := 11.0
const SUN_EULER := Vector3(-42.0, 50.0, 0.0)

const COL_A := Color(0.88, 0.72, 0.3)
const COL_B := Color(0.8, 0.56, 0.22)
const COL_RED := Color(0.78, 0.4, 0.2)
const COL_SAND := Color(0.95, 0.85, 0.62)
const COL_DIRT := Color(0.66, 0.48, 0.3)
const SEA_A := Color(0.25, 0.62, 0.72, 0.88)
const SEA_B := Color(0.32, 0.7, 0.78, 0.88)

var heights := PackedFloat32Array()
var noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var keepouts: Array[Vector3] = []
var poi: Dictionary = {}               # POI as Vector2(x, z) + extra anchors added by world2_north.gd
var solids: Array[Rect2] = []          # axis-aligned footprints of north structures (tests / walkability)
var _road_segs: Array = []
var tree_pos: Array[Vector2] = []
var sea: MeshInstance3D
var sea_mat: StandardMaterial3D
var leaves: CPUParticles3D
var clouds_root: Node3D
var _t := 0.0


func _ready() -> void:
	rng.seed = 777
	noise.seed = 4242
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.03
	noise.fractal_octaves = 3
	keepouts.append(Vector3(FARM.x, FARM.y, 24.0))
	keepouts.append(Vector3(0, 30, 6.0))
	keepouts.append(Vector3(0, 46, 6.0))
	keepouts.append(Vector3(0, 58, 8.0))
	keepouts.append(Vector3(-27.0, 50.0, 19.0))   # harbor quay + piers (features/harbor)
	keepouts.append(Vector3(-48.5, 41.5, 7.0))    # lighthouse point
	keepouts.append(Vector3(-12.0, 44.0, 6.0))    # fish market
	keepouts.append(Vector3(AnimalData.AREA_CENTER.x, AnimalData.AREA_CENTER.y, 17.0))   # barn + pasture (east of the farm)
	for k in POI:
		var v: Vector3 = POI[k]
		poi[k] = Vector2(v.x, v.z)
	_prepare_north()
	# Main builds staged (one stage per frame, behind the loading screen) when meta "staged" is set.
	if not has_meta("staged"):
		for st in STAGES:
			call(st)


## Build steps in order; main.gd runs them one per frame while the loading screen animates.
const STAGES: Array[String] = ["_build_heights", "_build_terrain", "_build_water", "_build_dock_and_spawn", "_build_north", "_build_trees", "_build_pumpkins", "_build_hay_and_rocks", "_build_leaves", "_build_sky", "_build_boundary"]


func _process(delta: float) -> void:
	_t += delta
	if sea != null:
		sea.position.y = WATER_Y + sin(_t * 0.7) * 0.04
		sea_mat.albedo_color = SEA_A.lerp(SEA_B, 0.5 + 0.5 * sin(_t * 0.5))
	if clouds_root != null:
		clouds_root.rotate_y(delta * 0.01)
	if leaves != null:
		var pl := get_tree().get_first_node_in_group("player") as Node3D
		var c := pl.global_position if pl != null else Vector3(0, 0, 20)
		leaves.global_position = Vector3(c.x, 13.0, c.z)


# ---------------------------------------------------------------- height API

func get_water_level_at(_x: float, _z: float) -> float:
	return WATER_Y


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


func _rnorm(x: float, z: float) -> float:
	var x2 := x * x
	var z2 := z * z
	return sqrt(sqrt(x2 * x2 + z2 * z2)) / R


func _compute_height(x: float, z: float) -> float:
	var pos := Vector2(x, z)
	var r := _rnorm(x, z) + noise.get_noise_2d(x * 1.7 + 100.0, z * 1.7) * 0.04
	var n := noise.get_noise_2d(x, z) * 0.5 + 0.5
	var damp := clampf((0.8 - r) / 0.12, 0.0, 1.0)
	var h := 1.0 + n * n * 2.5 * damp
	h = lerpf(h, BANK_H, 1.0 - smoothstep(16.0, 28.0, pos.distance_to(FARM)))
	h = lerpf(h, BANK_H, 1.0 - smoothstep(6.0, 14.0, pos.distance_to(Vector2(0, 54))))
	h = lerpf(h, BANK_H, 1.0 - smoothstep(4.0, 9.0, pos.distance_to(Vector2(0, 30))))
	h = lerpf(h, BANK_H, 1.0 - smoothstep(AnimalData.AREA_FLAT_R, AnimalData.AREA_FLAT_R + 8.0, pos.distance_to(AnimalData.AREA_CENTER)))
	h = lerpf(h, BANK_H, 1.0 - smoothstep(8.0, 16.0, _dist_seg(pos, HarborData.HARBOR_A, HarborData.HARBOR_B)))
	for f in FLATS:
		h = lerpf(h, BANK_H, 1.0 - smoothstep(float(f[1]), float(f[2]), pos.distance_to(f[0])))
	h += 4.0 * (1.0 - smoothstep(3.0, 13.0, pos.distance_to(HILL)))
	var t := smoothstep(0.0, 1.0, clampf((1.0 - r) / 0.2, 0.0, 1.0))
	return lerpf(-2.0, h, t)


func _dist_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)


func _in_harbor(x: float, z: float) -> bool:
	return _dist_seg(Vector2(x, z), HarborData.HARBOR_A, HarborData.HARBOR_B) < 12.0 or Vector2(x, z).distance_to(HarborData.LIGHTHOUSE_POS) < 8.0


func _build_heights() -> void:
	var w := N + 1
	heights.resize(w * w)
	for j in range(w):
		for i in range(w):
			heights[j * w + i] = _compute_height(ORIGIN + i * CELL, ORIGIN + j * CELL)


func _vertex_color(x: float, z: float, h: float) -> Color:
	var gn := noise.get_noise_2d(x * 2.2 + 50.0, z * 2.2) * 0.5 + 0.5
	var c := COL_A.lerp(COL_B, gn)
	var rn := noise.get_noise_2d(x * 0.9 + 300.0, z * 0.9) * 0.5 + 0.5
	c = c.lerp(COL_RED, smoothstep(0.62, 0.8, rn) * 0.7)
	c = c.lerp(COL_SAND, 1.0 - smoothstep(0.2, 0.9, h))
	var d := Geometry2D.get_closest_point_to_segment(Vector2(x, z), Vector2(0, 20), Vector2(0, 56)).distance_to(Vector2(x, z))
	c = c.lerp(COL_DIRT, (1.0 - smoothstep(1.4, 2.8, d)) * 0.9)
	# dirt path from the farm to the pasture gate + barn front yard
	var p := Vector2(x, z)
	var d2 := Geometry2D.get_closest_point_to_segment(p, Vector2(12, 12), Vector2(AnimalData.PASTURE_MIN.x - 1.0, AnimalData.GATE_W_Z)).distance_to(p)
	var d3 := Geometry2D.get_closest_point_to_segment(p, Vector2(AnimalData.GATE_N_X, AnimalData.BARN_POS.y + 4.0), Vector2(AnimalData.GATE_N_X, AnimalData.PASTURE_MIN.y + 1.0)).distance_to(p)
	c = c.lerp(COL_DIRT, (1.0 - smoothstep(1.4, 2.6, minf(d2, d3))) * 0.9)
	# dirt path from the farm gate to the harbor quay + boardwalk strip along the quay
	var d4 := _dist_seg(p, Vector2(0, 38), Vector2(-14, 49))
	var d5 := _dist_seg(p, Vector2(-14, 49), Vector2(-44, 51))
	var d6 := _dist_seg(p, Vector2(-27, 49), Vector2(-27, 52))
	c = c.lerp(COL_DIRT, (1.0 - smoothstep(1.4, 2.6, minf(d4, minf(d5, d6)))) * 0.9)
	# north: road ring, yards, orchard grass
	var rd := 99.0
	for sg in _road_segs:
		rd = minf(rd, _dist_seg(p, sg[0], sg[1]))
	c = c.lerp(COL_DIRT, (1.0 - smoothstep(1.4, 2.6, rd)) * 0.9)
	for yd in YARDS:
		var yv: Vector3 = yd
		c = c.lerp(COL_DIRT, (1.0 - smoothstep(yv.z * 0.6, yv.z, p.distance_to(Vector2(yv.x, yv.y)))) * 0.85)
	var og := p.distance_to(Vector2(32, -36))
	c = c.lerp(Color(0.55, 0.66, 0.26), (1.0 - smoothstep(7.0, 12.0, og)) * 0.8)
	# sandy beach between the harbor and the passenger pier
	c = c.lerp(COL_SAND, (1.0 - smoothstep(4.0, 8.0, Vector2(x, z).distance_to(Vector2(-6, 54)))) * 0.8)
	return c


func _build_terrain() -> void:
	var w := N + 1
	var cols := PackedColorArray()
	cols.resize(w * w)
	for j in range(w):
		for i in range(w):
			var idx := j * w + i
			cols[idx] = _vertex_color(ORIGIN + i * CELL, ORIGIN + j * CELL, heights[idx])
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
	mi.material_override = Props.mat(Color.WHITE, "", 1.0, true)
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
	sea_mat.roughness = 0.2
	var pm := PlaneMesh.new()
	pm.size = Vector2(1500, 1500)
	sea = MeshInstance3D.new()
	sea.name = "Sea"
	sea.mesh = pm
	sea.material_override = sea_mat
	sea.position = Vector3(0, WATER_Y, 0)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)


func _place(node: Node3D, x: float, z: float, yaw: float = 0.0, dy: float = 0.0) -> void:
	node.position = Vector3(x, get_height_at(x, z) + dy, z)
	node.rotation.y = yaw
	add_child(node)


# ---------------------------------------------------------------- north half (village, hall, smokehouse, shipyard, orchard, hill, pier)

func _prepare_north() -> void:
	_road_segs.clear()
	for line in ROADS:
		for i in range(line.size() - 1):
			_road_segs.append([line[i], line[i + 1]])
			# keep trees / bushes off the road
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var n := maxi(int(a.distance_to(b) / 3.0), 1)
			for k in n + 1:
				var q := a.lerp(b, float(k) / n)
				keepouts.append(Vector3(q.x, q.y, 3.4))
	for k in poi:
		var q2: Vector2 = poi[k]
		var r2 := 7.0
		match k:
			"village_square": r2 = 15.0
			"fish_hall": r2 = 11.0
			"shipyard": r2 = 12.0
			"orchard": r2 = 13.0
			"viewpoint": r2 = 17.0
			"north_dock": r2 = 7.0
		keepouts.append(Vector3(q2.x, q2.y, r2))
	keepouts.append(Vector3(-8.0, 47.0, 7.0))        # east end of the harbor strip (_in_harbor)
	keepouts.append(Vector3(-24.0, -26.0, 5.0))
	keepouts.append(Vector3(-30.0, -34.0, 5.0))
	keepouts.append(Vector3(-52.0, -48.0, 9.0))      # shipyard slipway
	keepouts.append(Vector3(-31.0, 5.0, 6.0))        # net poles
	keepouts.append(Vector3(42.0, -35.0, 5.0))       # beehives


func _build_north() -> void:
	North.new().build(self)


## Ground-level world position of a north landmark (key in POI / poi).
func get_poi(key: String) -> Vector3:
	var v: Vector2 = poi[key]
	return Vector3(v.x, get_height_at(v.x, v.y), v.y)


# ---------------------------------------------------------------- dock + spawn

func _build_dock_and_spawn() -> void:
	var pier := Props.make_pier(DOCK_LEN, 2.6)
	pier.position = Vector3(0, 0.7, DOCK_Z0)
	add_child(pier)
	var end_z := DOCK_Z0 + DOCK_LEN
	var spot := Marker3D.new()
	spot.name = "BoatSpot"
	spot.position = Vector3(0, WATER_Y, end_z + 2.2)
	add_child(spot)
	for sx in [-1.0, 1.0]:
		_place(Props.make_lamp(), sx * 2.2, DOCK_Z0 - 2.0)
	# harbor lamps (the harbor feature itself builds piers, ships and buildings)
	for lp in [Vector2(-34, 48.5), Vector2(-20, 48.5), Vector2(-8, 47.0)]:
		_place(Props.make_lamp(), lp.x, lp.y)
	var spawn := Marker3D.new()
	spawn.name = "PlayerSpawn"
	spawn.position = Vector3(0, get_height_at(0, 30) + 1.0, 30)
	add_child(spawn)


# ---------------------------------------------------------------- trees

func _spot_ok(x: float, z: float, max_r: float) -> bool:
	if _in_harbor(x,z) or (absf(x-21) < 10 and absf(z+11) < 8):
		return false
	if _rnorm(x, z) > max_r:
		return false
	if get_height_at(x, z) < 0.9:
		return false
	for k in keepouts:
		if (x - k.x) * (x - k.x) + (z - k.y) * (z - k.y) < k.z * k.z:
			return false
	for p in tree_pos:
		if (p.x - x) * (p.x - x) + (p.y - z) * (p.y - z) < 20.0:
			return false
	return true


func _keepout_hit(x: float, z: float) -> bool:
	if absf(x-21) < 10 and absf(z+11) < 8:
		return true
	for k in keepouts:
		if (x - k.x) * (x - k.x) + (z - k.y) * (z - k.y) < k.z * k.z:
			return true
	return false


func _build_trees() -> void:
	var body := StaticBody3D.new()
	body.name = "TreeColliders"
	body.collision_layer = 1
	body.collision_mask = 1
	add_child(body)
	var shp := CylinderShape3D.new()
	shp.radius = 0.4
	shp.height = 3.0
	var trunk_xf: Array[Transform3D] = []
	var round_xf: Array[Transform3D] = []
	var round_cols: Array[Color] = []
	var pine_xf: Array[Transform3D] = []
	var pine_cols: Array[Color] = []
	var pal: Array[Color] = [Color(1.0, 0.55, 0.15), Color(0.9, 0.25, 0.15), Color(1.0, 0.8, 0.2), Color(0.85, 0.4, 0.1), Color(0.95, 0.65, 0.2), Color(0.7, 0.2, 0.15)]
	var count := 0
	var tries := 0
	while count < 60 and tries < 4000:
		tries += 1
		var x := rng.randf_range(-60.0, 60.0)
		var z := rng.randf_range(-60.0, 56.0)
		if not _spot_ok(x, z, 0.8):
			continue
		var s := rng.randf_range(0.9, 1.4)
		var h := get_height_at(x, z)
		var yaw := rng.randf() * TAU
		trunk_xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), Vector3(x, h + s, z)))
		if rng.randf() < 0.2:
			var col := Color(0.55, 0.45, 0.2).lerp(Color(0.7, 0.5, 0.15), rng.randf())
			for k in 3:
				var sc := Vector3(1.5 - k * 0.4, 1.1, 1.5 - k * 0.4) * s
				pine_xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(sc), Vector3(x, h + (2.0 + k * 1.2) * s, z)))
				pine_cols.append(col)
		else:
			var sc2 := Vector3(1.7, 1.45, 1.7) * s
			round_xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(sc2), Vector3(x, h + 2.9 * s, z)))
			round_cols.append(pal[rng.randi_range(0, pal.size() - 1)])
		var cs := CollisionShape3D.new()
		cs.shape = shp
		cs.position = Vector3(x, h + 1.5, z)
		body.add_child(cs)
		tree_pos.append(Vector2(x, z))
		count += 1
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22
	trunk.bottom_radius = 0.32
	trunk.height = 2.0
	trunk.radial_segments = 6
	trunk.rings = 1
	var empty: Array[Color] = []
	add_child(Props.make_multimesh_chunked(trunk, Props.mat(Color(0.45, 0.3, 0.2)), trunk_xf, empty))
	var sph := SphereMesh.new()
	sph.radius = 1.0
	sph.height = 2.0
	sph.radial_segments = 8
	sph.rings = 4
	add_child(Props.make_multimesh_chunked(sph, Props.mat(Color.WHITE, "", 0.9, true), round_xf, round_cols))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.0
	cone.height = 2.0
	cone.radial_segments = 8
	cone.rings = 1
	add_child(Props.make_multimesh_chunked(cone, Props.mat(Color.WHITE, "", 0.9, true), pine_xf, pine_cols))
	# autumn bushes
	var bxf: Array[Transform3D] = []
	var bcols: Array[Color] = []
	tries = 0
	while bxf.size() < 40 and tries < 1500:
		tries += 1
		var x2 := rng.randf_range(-60.0, 60.0)
		var z2 := rng.randf_range(-60.0, 54.0)
		if _rnorm(x2, z2) > 0.82 or get_height_at(x2, z2) < 0.9:
			continue
		var blocked := false
		for k in keepouts:
			if (x2 - k.x) * (x2 - k.x) + (z2 - k.y) * (z2 - k.y) < k.z * k.z:
				blocked = true
		if blocked:
			continue
		var s2 := rng.randf_range(0.6, 1.1)
		bxf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s2, s2 * 0.75, s2)), Vector3(x2, get_height_at(x2, z2) + 0.3 * s2, z2)))
		bcols.append(pal[rng.randi_range(0, pal.size() - 1)].darkened(0.1))
	var bs := SphereMesh.new()
	bs.radius = 1.0
	bs.height = 2.0
	bs.radial_segments = 6
	bs.rings = 3
	add_child(Props.make_multimesh_chunked(bs, Props.mat(Color.WHITE, "", 0.9, true), bxf, bcols, true))


# ---------------------------------------------------------------- pumpkins, hay, rocks

func _build_pumpkins() -> void:
	var centers: Array[Vector2] = [Vector2(30, 28), Vector2(-30, 34), Vector2(44, 40)]
	var pxf: Array[Transform3D] = []
	var pcols: Array[Color] = []
	var sxf: Array[Transform3D] = []
	var vxf: Array[Transform3D] = []
	for c in centers:
		keepouts.append(Vector3(c.x, c.y, 7.0))
		var vine_y := get_height_at(c.x, c.y)
		vxf.append(Transform3D(Basis.from_scale(Vector3(5.0, 0.05, 5.0)), Vector3(c.x, vine_y + 0.03, c.y)))
		for i in 9:
			var x := c.x + rng.randf_range(-4.0, 4.0)
			var z := c.y + rng.randf_range(-4.0, 4.0)
			var h := get_height_at(x, z)
			var s := rng.randf_range(0.5, 0.9)
			var yaw := rng.randf() * TAU
			pxf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s * 0.78, s)), Vector3(x, h + s * 0.7, z)))
			pcols.append(Color(1.0, 0.5, 0.1).lerp(Color(0.95, 0.35, 0.05), rng.randf()))
			sxf.append(Transform3D(Basis.from_scale(Vector3(s, s, s)), Vector3(x, h + s * 1.4, z)))
	var ps := SphereMesh.new()
	ps.radius = 1.0
	ps.height = 2.0
	ps.radial_segments = 8
	ps.rings = 4
	add_child(Props.make_multimesh_chunked(ps, Props.mat(Color.WHITE, "", 0.7, true), pxf, pcols, true))
	var stem := BoxMesh.new()
	stem.size = Vector3(0.12, 0.25, 0.12)
	var empty: Array[Color] = []
	add_child(Props.make_multimesh_chunked(stem, Props.mat(Color(0.35, 0.55, 0.2)), sxf, empty, true))
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 1.0
	disc.radial_segments = 10
	disc.rings = 1
	add_child(Props.make_multimesh_chunked(disc, Props.mat(Color(0.45, 0.6, 0.22)), vxf, empty))


func _build_hay_and_rocks() -> void:
	var hay: Array[Vector2] = [Vector2(24, 4), Vector2(26, 7), Vector2(-24, 6), Vector2(-26, 10), Vector2(-22, 2), Vector2(27, -9), Vector2(-8, -28)]
	for hp in hay:
		_place(Props.make_hay(), hp.x, hp.y, rng.randf() * PI)
	var rsph := SphereMesh.new()
	rsph.radius = 1.0
	rsph.height = 2.0
	rsph.radial_segments = 5
	rsph.rings = 3
	var rxf: Array[Transform3D] = []
	var rcols: Array[Color] = []
	var tries := 0
	while rxf.size() < 25 and tries < 2000:
		tries += 1
		var x := rng.randf_range(-62.0, 62.0)
		var z := rng.randf_range(-62.0, 56.0)
		var h := get_height_at(x, z)
		if h < 0.9 or _rnorm(x, z) > 0.85:
			continue
		if Vector2(x, z).distance_to(FARM) < 20.0 or Vector2(x, z).distance_to(Vector2(0, 40)) < 8.0:
			continue
		if Vector2(x, z).distance_to(AnimalData.AREA_CENTER) < 19.0 or _in_harbor(x, z) or _keepout_hit(x, z):
			continue
		var s := rng.randf_range(0.4, 1.1)
		rxf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * 1.2, s * 0.7, s)), Vector3(x, h + 0.15, z)))
		var g := rng.randf_range(0.55, 0.7)
		rcols.append(Color(g, g * 0.95, g * 0.9))
	add_child(Props.make_multimesh_chunked(rsph, Props.mat(Color.WHITE, "", 1.0, true), rxf, rcols))


# ---------------------------------------------------------------- falling leaves

func _build_leaves() -> void:
	leaves = CPUParticles3D.new()
	leaves.name = "FallingLeaves"
	leaves.amount = 110 if Quality.density >= 0.999 else 40
	leaves.lifetime = 9.0
	leaves.preprocess = 9.0
	var quad := QuadMesh.new()
	quad.size = Vector2(0.28, 0.28)
	leaves.mesh = quad
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaves.material_override = m
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaves.emission_box_extents = Vector3(26, 0.5, 26)
	leaves.direction = Vector3(0.3, -1, 0.2)
	leaves.spread = 35.0
	leaves.initial_velocity_min = 0.6
	leaves.initial_velocity_max = 1.4
	leaves.gravity = Vector3(0.1, -0.35, 0.05)
	leaves.angle_min = 0.0
	leaves.angle_max = 360.0
	leaves.angular_velocity_min = -200.0
	leaves.angular_velocity_max = 200.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.55, 0.1), Color(0.9, 0.2, 0.1), Color(1.0, 0.8, 0.2), Color(0.8, 0.4, 0.1)])
	leaves.color_initial_ramp = g
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(leaves)
	leaves.position = Vector3(0, 13, 20)


# ---------------------------------------------------------------- sky / sun / boundary

func _build_sky() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.38, 0.52, 0.85)
	sky_mat.sky_horizon_color = Color(1.0, 0.84, 0.62)
	sky_mat.ground_horizon_color = Color(1.0, 0.84, 0.62)
	sky_mat.ground_bottom_color = Color(0.6, 0.55, 0.5)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(1.0, 0.88, 0.7)
	env.fog_density = 0.002
	env.fog_sky_affect = 0.35
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)
	var light := DirectionalLight3D.new()
	light.name = "Sun Light"
	light.rotation_degrees = SUN_EULER
	light.light_color = Color(1.0, 0.86, 0.68)
	light.light_energy = 0.95
	light.shadow_enabled = true
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 60.0
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(light)
	var sun_dir := Basis.from_euler(Vector3(deg_to_rad(SUN_EULER.x), deg_to_rad(SUN_EULER.y), 0.0)).z
	var sun := Props.make_sun(22.0)
	add_child(sun)
	sun.look_at_from_position(sun_dir * 330.0, Vector3.ZERO, Vector3.UP)
	clouds_root = Node3D.new()
	clouds_root.name = "Clouds"
	add_child(clouds_root)
	var puffs: Array[Transform3D] = []
	for i in 7:
		var a := rng.randf() * TAU
		var r := rng.randf_range(50.0, 150.0)
		Props.make_cloud_puffs(rng, Vector3(cos(a) * r, rng.randf_range(60.0, 85.0), sin(a) * r), puffs)
	var csph := SphereMesh.new()
	csph.radius = 1.0
	csph.height = 2.0
	csph.radial_segments = 8
	csph.rings = 4
	var cm := Props.make_multimesh(csph, Props.mat_unshaded(Color(1.0, 0.93, 0.85)), puffs)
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
		box.size = Vector3(d.length() + 1.0, 14.0, 1.0)
		cs.shape = box
		cs.transform = Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)), Vector3(mid.x, 3.0, mid.y))
		body.add_child(cs)
