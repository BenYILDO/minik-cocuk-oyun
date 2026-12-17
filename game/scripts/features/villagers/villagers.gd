extends Node3D
## Villagers feature: waypoint graph along the roads (AStar3D), 10 villagers with daily routines,
## door-swing overlays on the neighborhood houses, coin sparkles at the market.
## Public: villagers (Array), nav, node_id(), node_pos(), route(), ground(), gift_chance, sim_time.

const Layout := preload("res://scripts/core/layout.gd")
const VData := preload("res://scripts/features/villagers/villager_data.gd")
const VillagerScript := preload("res://scripts/features/villagers/villager.gd")
const Model := preload("res://scripts/features/villagers/villager_model.gd")

const DOOR_OPEN_ANGLE := -1.75
const SEPARATION := 1.0
const STEP_H := 0.24

var nav: AStar3D = AStar3D.new()
var villagers: Array = []
var player: Node3D = null
var gift_chance: float = 0.3
var sim_time: float = 0.0
var edges: Array = []                  # [name_a, name_b] for tests / debugging

var _ids: Dictionary = {}
var _pos: Dictionary = {}
var _benches: Array = []
var _doors: Array = []                 # per house: {pivot, angle, count}
var _sparks: Array = []
var _spark_i: int = 0
## Map the villagers live on ("island" = Ada 1 with its hand-built graph, houses and door overlays).
var map_id: String = "island"
var _homes: Array = []                 # other maps: [[Vector2 centre, yaw], ...]
var _pier: Array = []                  # other maps: [min, max] of a walkable pier deck (Vector2)


func _ready() -> void:
	add_to_group("villager_manager")
	map_id = str(GameState.get_data("current_map", "island"))
	if VData.graph_for(map_id).is_empty():
		map_id = "island"
	if map_id == "island":
		_build_graph()
		_build_doors()
		_build_step()
	else:
		_build_map_graph(map_id)
	_build_sparks()
	var defs := defs_for_map()
	for i in defs.size():
		var v := CharacterBody3D.new()
		v.set_script(VillagerScript)
		add_child(v)
		v.call("setup", self, defs[i], i)
		villagers.append(v)
	for i in villagers.size():
		var v: Node = villagers[i]
		var d: Dictionary = defs[i]
		var steps: Array = d["steps"]
		var start_step: Dictionary = steps[0] if str(d.get("spawn", "")) == "first" else steps[steps.size() - 1]
		var sname := "door%d" % int(d["house"])
		if str(start_step["t"]) != "home":
			sname = str(start_step["n"])
		v.call("start_routine", sname)
		# spread villagers that start on the same node
		var jit := Vector2(0.9 * float(i % 3 - 1), 0.9 * float((i / 3) % 3 - 1))
		if str(start_step["t"]) == "home" or str(d.get("spawn", "")) == "first":
			var p: Vector2 = node_pos(sname)
			v.call("_place", p + jit * 0.6)


# ------------------------------------------------------------------ graph
func _find_player() -> void:
	if player == null or not is_instance_valid(player):
		player = GameState.get_player() as Node3D


func _node(nname: String, p: Vector2) -> void:
	var id := nav.get_available_point_id()
	nav.add_point(id, Vector3(p.x, 0.0, p.y))
	_ids[nname] = id
	_pos[nname] = p


func _link(a: String, b: String) -> void:
	nav.connect_points(_ids[a], _ids[b], true)
	edges.append([a, b])


func _chain(names: Array) -> void:
	for i in range(names.size() - 1):
		_link(names[i], names[i + 1])


func house_pos(i: int) -> Vector2:
	if map_id != "island":
		return _homes[i][0] if i >= 0 and i < _homes.size() else Vector2.ZERO
	return Layout.HOUSES[i][0]


func house_fwd(i: int) -> Vector2:
	var yaw: float = Layout.HOUSES[i][1] if map_id == "island" else (float(_homes[i][1]) if i >= 0 and i < _homes.size() else 0.0)
	return Vector2(sin(yaw), cos(yaw))


## Villager definitions for the current map. Without homes, "home" steps become a short stand at the
## villager's first spot (no house to go into).
func defs_for_map() -> Array:
	var defs: Array = VData.villagers_for(map_id)
	if map_id == "island":
		return defs
	var out: Array = []
	for d0 in defs:
		var d: Dictionary = (d0 as Dictionary).duplicate(true)
		var steps: Array = d["steps"]
		var fixed: Array = []
		var first: Dictionary = steps[0]
		for st in steps:
			var sd: Dictionary = st
			if str(sd["t"]) == "home" and (_homes.is_empty() or int(d["house"]) >= _homes.size()):
				var stand := {"t": "do", "n": str(first["n"]), "a": "stand", "d": float(sd.get("d", 15.0)), "yaw": float(first.get("yaw", 0.0))}
				if first.has("s"):
					stand["s"] = first["s"]   # stand on the first spot, not wherever the previous step left _spot
				fixed.append(stand)
			else:
				fixed.append(sd)
		d["steps"] = fixed
		out.append(d)
	return out


## Generic graph for Ada 2 / Ada 3 (VData.GRAPH_*); "villager_home_<i>" world markers override homes.
func _build_map_graph(mid: String) -> void:
	var g: Dictionary = VData.graph_for(mid)
	var nodes: Dictionary = g["nodes"]
	for k in nodes:
		_node(str(k), nodes[k])
	for l in g["links"]:
		_link(str(l[0]), str(l[1]))
	_pier = g.get("pier", [])
	_homes = (g.get("homes", []) as Array).duplicate(true)
	var w := GameState.get_world()
	if w != null:
		var mk: Array = []
		for i in 8:
			var m := w.find_child("villager_home_%d" % i, true, false) as Node3D
			if m == null:
				break
			mk.append([Vector2(m.global_position.x, m.global_position.z), m.global_rotation.y])
		if not mk.is_empty():
			_homes = mk
	for i in _homes.size():
		var hp := house_pos(i)
		var f := house_fwd(i)
		var dn := "door%d" % i
		_node(dn, hp + f * 5.2)
		# link the door to the nearest graph node
		var best := ""
		var bd := INF
		for k in nodes:
			var dd: float = (nodes[k] as Vector2).distance_to(hp + f * 5.2)
			if dd < bd:
				bd = dd
				best = str(k)
		_link(dn, best)


func _build_graph() -> void:
	# town square ring
	var ring := {"sqNW": Vector2(-8, -8), "sqN": Vector2(0, -8), "sqNE": Vector2(8, -8), "sqE": Vector2(8, 0),
		"sqSE": Vector2(8, 8), "sqS": Vector2(0, 8), "sqSW": Vector2(-8, 8), "sqW": Vector2(-8, 0)}
	for k in ring:
		_node(k, ring[k])
	_chain(["sqNW", "sqN", "sqNE", "sqE", "sqSE", "sqS", "sqSW", "sqW", "sqNW"])
	# market + seed shop (fronts face the square)
	var mk: Vector2 = Layout.MARKET
	var ss: Vector2 = Layout.SEED_SHOP
	_node("mkF", mk + Vector2(-2.6, 0.0))
	_node("mkN", mk + Vector2(-2.6, -3.2))
	_node("mkS", mk + Vector2(0.25, -3.2))
	_link("mkF", "sqNE")
	_chain(["mkF", "mkN", "mkS"])
	_node("ssF", ss + Vector2(-2.6, 0.0))
	_link("ssF", "sqSE")
	# benches: approach node in front of the seat
	for b in Layout.BENCHES:
		var bp: Vector2 = b[0]
		var yaw: float = b[1]
		var fwd := Vector2(sin(yaw), cos(yaw))
		var info := {"pos": bp, "fwd": fwd}
		_benches.append(info)
		var nm := "bench%d" % (_benches.size() - 1)
		_node(nm, bp + fwd * 1.4)
		var best := ""
		var bd := INF
		for k in ring:
			var d: float = (ring[k] as Vector2).distance_to(bp + fwd * 1.4)
			if d < bd:
				bd = d
				best = k
		_link(nm, best)
	# main street
	var sx: Array = [24.0, Layout.HOUSES[0][0].x + 2.2, 41.0, Layout.HOUSES[1][0].x + 2.2, Layout.HOUSES[2][0].x + 2.2, 70.0, 77.0]
	var snames: Array = []
	for x in sx:
		var nm2 := "s%d" % int(x)
		_node(nm2, Vector2(x, 0.0))
		snames.append(nm2)
	_link("sqE", snames[0])
	_chain(snames)
	# house doors (front node 5.2 m in front of the house center, along the house axis)
	for i in Layout.HOUSES.size():
		var hp := house_pos(i)
		var f := house_fwd(i)
		_node("door%d" % i, hp + f * 5.2)
		var near := "s%d" % int(hp.x + 2.2)
		_link("door%d" % i, near)
	# farm road -> decorative fields
	_node("fr1", Vector2(41, 14))
	_node("fr2", Vector2(39, 26))
	_node("fr3", Vector2(36, 33.5))
	_node("F1", Vector2(42.5, 34))
	_node("FA", Vector2(49, 34.3))
	_node("G2", Vector2(42.5, 47))
	_node("G3", Vector2(36, 51.5))
	_node("FB", Vector2(30, 51.4))
	_node("gardenPath", Vector2(26,33.5))
	_node("orchard", Vector2(26,39))
	_node("beehive", Vector2(26,49))
	_chain(["fr3","gardenPath","orchard","beehive","FB"])
	_link("s41", "fr1")
	_chain(["fr1", "fr2", "fr3", "F1", "FA"])
	_chain(["F1", "G2", "G3", "FB"])
	# terrace road -> windmill
	_node("t1", Vector2(41, -14))
	_node("t2", Vector2(42, -26))
	_node("t3", Vector2(40, -38))
	_node("t4", Vector2(43, -48))
	_node("t5", Vector2(51, -57))
	_node("wm", Vector2(58.0, -58.8))
	_link("s41", "t1")
	_chain(["t1", "t2", "t3", "t4", "t5", "wm"])
	# playground
	var pg: Vector2 = Layout.PLAYGROUND
	_node("pg", pg + Vector2(0.5, 8.5))
	_link("pg", "s77")


func node_id(nname: String) -> int:
	return int(_ids[nname])


func node_pos(nname: String) -> Vector2:
	return _pos[nname]


func has_node_name(nname: String) -> bool:
	return _ids.has(nname)


func node_names() -> Array:
	return _ids.keys()


func route(a: int, b: int) -> PackedVector3Array:
	return nav.get_point_path(a, b)


func bench_info(k: int) -> Dictionary:
	return _benches[k]


func ground(x: float, z: float) -> float:
	var y := GameState.ground_y(x, z)
	if map_id != "island":
		if _pier.size() == 2:
			var a: Vector2 = _pier[0]
			var b: Vector2 = _pier[1]
			if x > a.x and x < b.x and z > a.y and z < b.y:
				y = maxf(y, 0.85)
		return y
	if absf(x) < 15.0 and absf(z) < 15.0:
		y += 0.045
	# little step behind the market counter so the seller is seen over it
	var c: Vector2 = Layout.MARKET + Vector2(0.2, -0.2)
	var d := maxf(absf(x - c.x) - 0.28, absf(z - c.y) - 0.9)
	if d < 0.5:
		y += STEP_H * (1.0 - smoothstep(0.0, 0.5, maxf(d, 0.0)))
	return y


func market_counter_pos() -> Vector3:
	if map_id != "island":
		return Vector3.ZERO
	var p: Vector2 = Layout.MARKET + Vector2(-0.35, 0.0)
	return Vector3(p.x, ground(p.x, p.y) + 1.15, p.y)


## Soft push away from nearby villagers and the player (2D).
func repulsion(v: Node3D, p: Vector3) -> Vector2:
	var r := Vector2.ZERO
	for o in villagers:
		if o == v or bool(o.get("inside")):
			continue
		var op: Vector3 = (o as Node3D).global_position
		var d := Vector2(p.x - op.x, p.z - op.z)
		var l := d.length()
		if l < SEPARATION and l > 0.001:
			r += d / l * (SEPARATION - l)
	if player != null and is_instance_valid(player):
		var d2 := Vector2(p.x - player.global_position.x, p.z - player.global_position.z)
		var l2 := d2.length()
		if l2 < 1.2 and l2 > 0.001:
			r += d2 / l2 * (1.2 - l2) * 1.5
	return r


# ------------------------------------------------------------------ doors
func _build_doors() -> void:
	for i in Layout.HOUSES.size():
		var h: Array = Layout.HOUSES[i]
		var root := Node3D.new()
		root.name = "DoorFx%d" % i
		var hp: Vector2 = h[0]
		root.position = Vector3(hp.x, GameState.ground_y(hp.x, hp.y), hp.y)
		root.rotation.y = h[1]
		add_child(root)
		var dark := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(1.1, 2.1, 0.02)
		dark.mesh = dm
		dark.material_override = Model.mat(Color(0.18, 0.12, 0.1))
		dark.position = Vector3(0, 1.1, 3.255)
		root.add_child(dark)
		var hinge := Node3D.new()
		hinge.position = Vector3(-0.6, 0.0, 3.30)
		root.add_child(hinge)
		var door := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.2, 2.2, 0.06)
		door.mesh = bm
		door.material_override = Model.mat(h[4])
		door.position = Vector3(0.6, 1.1, 0.0)
		hinge.add_child(door)
		var knob := MeshInstance3D.new()
		var km := SphereMesh.new()
		km.radius = 0.07
		km.height = 0.14
		km.radial_segments = 6
		km.rings = 3
		knob.mesh = km
		knob.material_override = Model.mat(Color(1.0, 0.85, 0.2))
		knob.position = Vector3(1.0, 1.05, 0.06)
		hinge.add_child(knob)
		_doors.append({"pivot": hinge, "angle": 0.0, "count": 0})


func door_request(house: int, delta_count: int) -> void:
	if house < 0 or house >= _doors.size():
		return
	var d: Dictionary = _doors[house]
	d["count"] = maxi(0, int(d["count"]) + delta_count)


func door_angle(house: int) -> float:
	if house < 0 or house >= _doors.size():
		return 0.0
	return float(_doors[house]["angle"])


func _build_step() -> void:
	var c: Vector2 = Layout.MARKET + Vector2(0.2, -0.2)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.56, STEP_H, 1.8)
	mi.mesh = bm
	mi.material_override = Model.mat(Color(0.62, 0.45, 0.27))
	mi.position = Vector3(c.x, GameState.ground_y(c.x, c.y) + STEP_H * 0.5, c.y)
	add_child(mi)


# ------------------------------------------------------------------ sparkles
func _build_sparks() -> void:
	for i in 2:
		var p := CPUParticles3D.new()
		p.amount = 10
		p.lifetime = 0.9
		p.one_shot = true
		p.explosiveness = 0.95
		p.emitting = false
		p.local_coords = false
		p.direction = Vector3.UP
		p.spread = 50.0
		p.gravity = Vector3(0, -4.0, 0)
		p.initial_velocity_min = 1.2
		p.initial_velocity_max = 2.4
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		sm.radial_segments = 6
		sm.rings = 3
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.85, 0.15)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.8, 0.1)
		m.emission_energy_multiplier = 1.5
		sm.material = m
		p.mesh = sm
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_sparks.append(p)


func sparkle(at: Vector3) -> void:
	var p := _sparks[_spark_i % _sparks.size()] as CPUParticles3D
	_spark_i += 1
	p.global_position = at
	p.restart()
	p.emitting = true


# ------------------------------------------------------------------ frame
func _process(delta: float) -> void:
	sim_time += delta
	_find_player()
	for d in _doors:
		var target := DOOR_OPEN_ANGLE if int(d["count"]) > 0 else 0.0
		var a := move_toward(float(d["angle"]), target, delta * 3.2)
		if a != float(d["angle"]):
			d["angle"] = a
			(d["pivot"] as Node3D).rotation.y = a
