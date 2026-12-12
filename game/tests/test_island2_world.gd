extends SceneTree
## Run: godot --headless --path . --script res://tests/test_island2_world.gd -- --profile=isl2
## Island 2 layout sanity: harbor ground is flat + dry, nothing grows in it, fishing spots reach open water,
## piers stay inside the boundary walls, node count of the harbor stays small (low-end phones).

const HD := preload("res://scripts/features/harbor/harbor_data.gd")

var gs: Node
var failed := false


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true


func _count(n: Node) -> int:
	var c := 1
	for ch in n.get_children():
		c += _count(ch)
	return c


func _run() -> void:
	gs = root.get_node("GameState")
	gs.reset_game()
	gs.set_data("current_map", "autumn")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 6:
		await process_frame
	var w: Node = main.find_child("World2", true, false)
	if w == null:
		w = gs.get_world()
	var h: Node = main.find_child("Harbor", true, false)
	_check(w != null and h != null, "world2 + harbor present")
	# ground at the quay line is flat and above water
	var flat := true
	for x in range(-32, -9, 4):
		var gy: float = w.call("get_height_at", float(x), 50.0)
		if absf(gy - 1.0) > 0.35:
			flat = false
	_check(flat, "quay line z=50 is flat (~1.0)")
	# no tree / rock inside the harbor zone
	var bad := 0
	for p in w.get("tree_pos"):
		var v: Vector2 = p
		if w.call("_in_harbor", v.x, v.y):
			bad += 1
	_check(bad == 0, "no trees in the harbor zone")
	# fishing spots: standing place is solid, cast target is water
	for i in HD.SPOTS.size():
		var sp: Dictionary = HD.SPOTS[i]
		var pos: Vector3 = h.call("spot_world", i)
		var d: Vector2 = sp["dir"]
		var tx: float = pos.x + d.x * HD.CAST_DIST
		var tz: float = pos.z + d.y * HD.CAST_DIST
		var ground: float = w.call("get_height_at", tx, tz)
		_check(ground < -0.4, "spot %s: cast target is open water (ground %.2f)" % [sp["id"], ground])
		if str(sp["zone"]) == "rock":
			_check(w.call("get_height_at", pos.x, pos.z) > -0.2, "rock spot stands on land")
	# piers end inside the boundary wall (superellipse radius R*1.08)
	var rr := 65.0 * 1.08
	for e in [Vector2(HD.PIER_FISH_X, HD.PIER_FISH_Z0 + HD.PIER_FISH_LEN), Vector2(HD.PIER_BERTH_X, HD.PIER_BERTH_Z0 + HD.PIER_BERTH_LEN)]:
		var n4: float = pow(pow(absf(e.x), 4.0) + pow(absf(e.y), 4.0), 0.25)
		_check(n4 < rr - 2.0, "pier end (%.0f, %.0f) inside the wall (%.1f < %.1f)" % [e.x, e.y, n4, rr])
	# ships at both berths are in water, not on the pier
	for s in HD.SHIP_SLOTS:
		var sp2: Vector2 = s
		_check(w.call("get_height_at", sp2.x, sp2.y) < -0.4, "berth at (%.1f, %.1f) is water" % [sp2.x, sp2.y])
	# harbor stays light: few nodes (static meshes are merged)
	var nodes := _count(h)
	_check(nodes < 260, "harbor node count %d < 260" % nodes)
	# map name
	var tr: Node = main.find_child("Travel", true, false)
	_check(tr != null and str(tr.get("MAP_NAMES")["autumn"]) == "Sonbahar Limanı", "map renamed Sonbahar Limanı")
	# ---- north half (village, hall, smokehouse, shipyard, orchard, hill, north pier)
	for k in ["village_square", "fish_hall", "smokehouse", "shipyard", "orchard", "viewpoint", "north_dock"]:
		_check(w.get("poi").has(k), "poi %s exposed" % k)
	for i in 4:
		var hm: Node = w.get_node_or_null("villager_home_%d" % i)
		_check(hm != null, "marker villager_home_%d" % i)
		if hm != null:
			_check(w.call("get_height_at", hm.position.x, hm.position.z) > -0.2, "villager_home_%d on land" % i)
	_check(w.get_node_or_null("BoatSpot3") != null, "BoatSpot3 marker")
	_check(w.get_node_or_null("ViewpointTop") != null, "ViewpointTop marker")
	for k in ["village_square", "fish_hall", "smokehouse", "shipyard", "orchard", "viewpoint"]:
		var pv: Vector3 = w.call("get_poi", k)
		_check(pv.y > -0.2, "poi %s stands on land (y %.2f)" % [k, pv.y])
	var hill: Vector3 = w.call("get_poi", "viewpoint")
	_check(hill.y > 3.0, "lookout hill is high (%.1f)" % hill.y)
	var sp3: Node3D = w.get_node_or_null("BoatSpot3")
	if sp3 != null:
		_check(w.call("get_height_at", sp3.position.x, sp3.position.z) < -0.4, "BoatSpot3 is open water")
	var north: Node = w.get_node_or_null("North")
	_check(north != null and _count(north) < 60, "north node count small")
	# no tree trunks inside any building footprint
	var tc: Node = w.get_node_or_null("TreeColliders")
	var inside := 0
	if tc != null:
		for c in tc.get_children():
			if c is CollisionShape3D:
				var q := Vector2(c.position.x, c.position.z)
				for r in w.get("solids"):
					if (r as Rect2).grow(0.5).has_point(q):
						inside += 1
	_check(inside == 0, "no tree collider inside north solids (%d)" % inside)
	print("RESULT ", "FAIL" if failed else "OK")
	quit(1 if failed else 0)
