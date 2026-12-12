extends RefCounted
## Ev Süsü Paketi: garden fountain + flower arch. Built next to the player's house (Ada 1) or the spawn point on
## other maps, so the pack is visible on every island. Pure decoration: no colliders on the arch, small fountain base.

const Props := preload("res://scripts/world/props.gd")
const Layout := preload("res://scripts/core/layout.gd")


static func build_for(tree: SceneTree) -> Node3D:
	var base := Vector2.ZERO
	var found := false
	var house := tree.get_first_node_in_group("house")
	if house != null:
		base = Layout.PLAYER_LOT + Vector2(0.0, -7.2)   # front yard, between the door and the mailbox
		found = true
	else:
		var sp := tree.root.find_child("PlayerSpawn", true, false) as Node3D
		if sp != null:
			base = Vector2(sp.global_position.x + 6.0, sp.global_position.z + 4.0)
			found = true
	if not found:
		return null
	var root := Node3D.new()
	root.name = "HomeDecor"
	var fx := base.x + 3.2
	var fz := base.y
	var fountain := Props.make_fountain()
	fountain.scale = Vector3.ONE * 0.5
	fountain.position = Vector3(fx, GameState.ground_y(fx, fz), fz)
	root.add_child(fountain)
	var ax := base.x - 2.6
	var arch := make_arch()
	arch.position = Vector3(ax, GameState.ground_y(ax, fz), fz)
	root.add_child(arch)
	return root


## Wooden arch with flowers in rainbow colors.
static func make_arch() -> Node3D:
	var n := Node3D.new()
	var wood := Props.mat(Color(0.65, 0.45, 0.25))
	var green := Props.mat(Color(0.3, 0.7, 0.3))
	for sx in [-1.0, 1.0]:
		Props.add_box(n, Vector3(0.14, 2.3, 0.14), wood, Vector3(1.1 * sx, 1.15, 0))
		Props.add_box(n, Vector3(0.3, 1.9, 0.3), green, Vector3(1.1 * sx, 1.0, 0))
	Props.add_box(n, Vector3(2.5, 0.14, 0.14), wood, Vector3(0, 2.3, 0))
	Props.add_box(n, Vector3(2.4, 0.22, 0.3), green, Vector3(0, 2.3, 0))
	var cols := [Color(0.95, 0.3, 0.4), Color(1.0, 0.85, 0.25), Color(1.0, 0.55, 0.75), Color(0.6, 0.45, 0.95), Color(1.0, 0.6, 0.2)]
	var i := 0
	for sx in [-1.0, 1.0]:
		for k in 5:
			var m := SphereMesh.new()
			m.radius = 0.1
			m.height = 0.2
			m.radial_segments = 6
			m.rings = 3
			Props.add_mesh(n, m, Props.mat(cols[i % cols.size()]), Vector3(1.1 * sx + 0.17 * sx, 0.4 + 0.42 * k, 0.12))
			i += 1
	for k in 7:
		var m2 := SphereMesh.new()
		m2.radius = 0.1
		m2.height = 0.2
		m2.radial_segments = 6
		m2.rings = 3
		Props.add_mesh(n, m2, Props.mat(cols[i % cols.size()]), Vector3(-1.0 + 0.33 * k, 2.42, 0.12))
		i += 1
	return n
