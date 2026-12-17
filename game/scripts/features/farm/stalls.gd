extends RefCounted
## Static builders for the seed shop, market stall and water pump (local coords, front = +Z).

const Props := preload("res://scripts/world/props.gd")
const SignBuilder := preload("res://scripts/core/sign_builder.gd")


static func _stall_frame(root: Node3D, stripe_a: Color, stripe_b: Color, title: String, icon: String, board: Color) -> void:
	# Local coordinates also cover the rotated stalls in Sonbahar Limanı.
	Props.add_box_collider(root, Vector3(2.62, 2.34, 1.66), Vector3(0, 1.17, 0.28))
	var wood := Props.mat(Color(0.6, 0.4, 0.22), "wood")
	var light := Props.mat(Color(0.78, 0.6, 0.35))
	Props.add_box(root, Vector3(2.4, 0.9, 0.8), wood, Vector3(0, 0.45, 0.35))
	Props.add_box(root, Vector3(2.6, 0.08, 1.0), light, Vector3(0, 0.94, 0.35))
	for sx in [-1.25, 1.25]:
		for sz in [-0.5, 1.05]:
			Props.add_box(root, Vector3(0.1, 2.3, 0.1), wood, Vector3(sx, 1.15, sz))
	Props.add_box(root, Vector3(2.5, 1.3, 0.08), Props.mat(Color(0.85, 0.75, 0.55)), Vector3(0, 1.5, -0.5))
	for i in 6:
		var m := Props.mat(stripe_a if i % 2 == 0 else stripe_b)
		Props.add_box(root, Vector3(0.45, 0.07, 1.9), m, Vector3(-1.125 + i * 0.45, 2.35, 0.3), Vector3(14, 0, 0))
	for sx in [-1.15, 1.15]:
		Props.add_box(root, Vector3(0.08, 0.9, 0.08), wood, Vector3(sx, 2.75, 0.3))
	var tabela := SignBuilder.make_board(title, 2.9, 1.0, {"icon": icon, "icon_bg": Color(1, 1, 1),
		"board": board, "border": Color(0.3, 0.16, 0.08), "text": Color(1, 1, 1)})
	tabela.position = Vector3(0, 3.3, 0.3)
	root.add_child(tabela)


static func build_seed_stall() -> Node3D:
	var root := Node3D.new()
	root.name = "SeedShop"
	_stall_frame(root, Color(0.9, 0.25, 0.2), Color(0.98, 0.95, 0.9), "TOHUM", "seed_bag", Color(0.78, 0.2, 0.18))
	var cols := [Color(0.95, 0.5, 0.12), Color(0.9, 0.2, 0.15), Color(0.98, 0.85, 0.2),
		Color(0.95, 0.3, 0.4), Color(0.95, 0.55, 0.1)]
	for i in cols.size():
		var x := -0.95 + i * 0.47
		Props.add_box(root, Vector3(0.3, 0.36, 0.14), Props.mat(cols[i] as Color), Vector3(x, 1.16, 0.45), Vector3(-12, 0, 0))
		Props.add_box(root, Vector3(0.3, 0.06, 0.16), Props.mat(Color(0.95, 0.9, 0.8)), Vector3(x, 1.38, 0.47))
	for sx in [-1.6, 1.6]:
		Props.add_box_collider(root, Vector3(0.5, 0.5, 0.35), Vector3(sx, 0.25, 0.3))
		Props.add_box(root, Vector3(0.5, 0.5, 0.35), Props.mat(Color(0.8, 0.7, 0.45)), Vector3(sx, 0.25, 0.3))
	return root


static func build_market() -> Node3D:
	var root := Node3D.new()
	root.name = "Market"
	_stall_frame(root, Color(0.25, 0.7, 0.3), Color(0.98, 0.95, 0.9), "PAZAR", "basket", Color(0.17, 0.52, 0.24))
	var crate := Props.mat(Color(0.65, 0.45, 0.25))
	var pc := [Color(0.95, 0.5, 0.12), Color(0.9, 0.2, 0.15), Color(0.98, 0.85, 0.2), Color(0.95, 0.55, 0.1)]
	var sm := SphereMesh.new()
	sm.radius = 0.11
	sm.height = 0.22
	sm.radial_segments = 8
	sm.rings = 4
	for i in 4:
		var cx := -0.9 + i * 0.6
		Props.add_box(root, Vector3(0.5, 0.2, 0.4), crate, Vector3(cx, 1.08, 0.4))
		for k in 4:
			Props.add_mesh(root, sm, Props.mat(pc[i] as Color), Vector3(cx - 0.12 + (k % 2) * 0.24, 1.26, 0.3 + (k / 2) * 0.2))
	for side in [-1, 1]:
		var height := 1.0 if side < 0 else 0.6
		Props.add_box_collider(root, Vector3(0.7, height, 0.55), Vector3(side * 1.9, height / 2, 0.9))
	for p in [Vector3(-1.9, 0.2, 0.9), Vector3(-1.9, 0.6, 0.9), Vector3(1.9, 0.2, 0.9)]:
		Props.add_box(root, Vector3(0.7, 0.4, 0.55), crate, p as Vector3)
		Props.add_mesh(root, sm, Props.mat(Color(0.3, 0.7, 0.3)), (p as Vector3) + Vector3(-0.15, 0.25, 0))
		Props.add_mesh(root, sm, Props.mat(Color(0.95, 0.55, 0.1)), (p as Vector3) + Vector3(0.15, 0.25, 0))
	return root


static func build_pump() -> Node3D:
	var root := Node3D.new()
	root.name = "WaterPump"
	var stone := Props.mat(Color(0.6, 0.6, 0.62))
	var blue := Props.mat(Color(0.3, 0.5, 0.8))
	Props.add_box(root, Vector3(0.9, 0.2, 0.9), stone, Vector3(0, 0.1, 0))
	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.12
	cm.bottom_radius = 0.16
	cm.height = 1.2
	cm.radial_segments = 8
	body.mesh = cm
	body.material_override = blue
	body.position = Vector3(0, 0.8, 0)
	root.add_child(body)
	Props.add_box(root, Vector3(0.1, 0.1, 0.4), blue, Vector3(0, 1.2, 0.25))
	Props.add_box(root, Vector3(0.7, 0.07, 0.07), Props.mat(Color(0.5, 0.35, 0.2)), Vector3(-0.3, 1.5, 0), Vector3(0, 0, 20))
	var bucket := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.2
	bm.bottom_radius = 0.15
	bm.height = 0.3
	bm.radial_segments = 8
	bucket.mesh = bm
	bucket.material_override = Props.mat(Color(0.7, 0.55, 0.3))
	bucket.position = Vector3(0, 0.35, 0.55)
	root.add_child(bucket)
	return root
