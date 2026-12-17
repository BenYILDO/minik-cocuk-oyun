extends RefCounted
## Procedural look of the diamond items: hats (player head), car skins (overlay nodes on the car model),
## sail colors. Everything is attached through the scene tree, so player.gd / car.gd / travel.gd stay untouched.
##   const Cosmetics := preload("res://scripts/features/store/cosmetics.gd")

const Props := preload("res://scripts/world/props.gd")
const StoreData := preload("res://scripts/features/store/store_data.gd")

const RAINBOW: Array[Color] = [Color(0.95, 0.2, 0.22), Color(1.0, 0.55, 0.12), Color(1.0, 0.85, 0.15),
	Color(0.3, 0.8, 0.35), Color(0.25, 0.55, 0.95), Color(0.65, 0.4, 0.95)]
const SKIN_NODE := "StoreSkin"
const HAT_NODE := "StoreHat"
const GOLD := Color(1.0, 0.8, 0.15)


# ---------------------------------------------------------------- hats
## Hat model for `id`, origin = the bottom center of the hat (sits on the top of the head), faces +Z.
static func build_hat(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = HAT_NODE
	match id:
		"hat_captain":
			var navy := Props.mat(Color(0.12, 0.2, 0.5), "", 0.7)
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.2
			cyl.bottom_radius = 0.22
			cyl.height = 0.15
			cyl.radial_segments = 14
			Props.add_mesh(root, cyl, navy, Vector3(0, 0.08, 0))
			var band := CylinderMesh.new()
			band.top_radius = 0.222
			band.bottom_radius = 0.222
			band.height = 0.04
			band.radial_segments = 14
			Props.add_mesh(root, band, Props.mat(Color(1, 1, 1), "", 0.7), Vector3(0, 0.02, 0))
			var visor := Props.add_box(root, Vector3(0.3, 0.025, 0.14), Props.mat(Color(0.06, 0.09, 0.22), "", 0.5), Vector3(0, 0.005, 0.2))
			visor.rotation.x = 0.12
			var anchor := SphereMesh.new()
			anchor.radius = 0.04
			anchor.height = 0.08
			anchor.radial_segments = 8
			anchor.rings = 4
			Props.add_mesh(root, anchor, Props.mat(GOLD, "", 0.4), Vector3(0, 0.1, 0.205))
		"hat_crown":
			var gold := Props.mat(GOLD, "", 0.35)
			var ring := CylinderMesh.new()
			ring.top_radius = 0.2
			ring.bottom_radius = 0.2
			ring.height = 0.08
			ring.radial_segments = 14
			Props.add_mesh(root, ring, gold, Vector3(0, 0.04, 0))
			var jewel_cols: Array[Color] = [Color(0.95, 0.2, 0.25), Color(0.25, 0.55, 0.95), Color(0.3, 0.8, 0.35)]
			for i in 5:
				var a := TAU * float(i) / 5.0
				var p := Vector3(sin(a) * 0.185, 0.14, cos(a) * 0.185)
				var tooth := PrismMesh.new()
				tooth.size = Vector3(0.09, 0.14, 0.05)
				var mi := Props.add_mesh(root, tooth, gold, p, Vector3(0, rad_to_deg(a), 0))
				mi.rotation.y = a
				var gem := SphereMesh.new()
				gem.radius = 0.024
				gem.height = 0.048
				gem.radial_segments = 6
				gem.rings = 3
				Props.add_mesh(root, gem, Props.mat_emissive(jewel_cols[i % 3], 0.5), Vector3(sin(a) * 0.2, 0.2, cos(a) * 0.2))
	return root


## (Re)attach the equipped hat to the player. Safe to call any time; no player = no-op.
static func apply_hat(player: Node) -> void:
	if player == null:
		return
	var host: Node3D = player.get("_torso") as Node3D
	var y_off := 1.12 - 0.38   # head top in `visual` space minus the torso pivot height (HIP_Y)
	if host == null:
		host = player.get("visual") as Node3D
		y_off = 1.12
	if host == null:
		return
	var id := StoreData.equipped("hat")
	var old := host.get_node_or_null(HAT_NODE)
	if old != null and str(old.get_meta("hat_id", "")) == id:
		return
	if old != null:
		host.remove_child(old)
		old.queue_free()
	if id == "":
		return
	var hat := build_hat(id)
	hat.set_meta("hat_id", id)
	hat.position = Vector3(0, y_off, -0.02)
	host.add_child(hat)


# ---------------------------------------------------------------- car skins
## skin: "" / "rainbow" / "legend". Adds or replaces an overlay child on the CarModel `model`.
static func apply_car_skin(model: Node3D, skin: String) -> void:
	if model == null or not is_instance_valid(model):
		return
	var painted := skin == "rainbow" or (skin == "legend" and StoreData.equipped("car_paint") == "car_paint_rainbow")
	var old := model.get_node_or_null(SKIN_NODE)
	if old != null and not old.is_queued_for_deletion():
		if str(old.get_meta("skin", "")) == skin and old.get_meta("painted", false) == painted:
			return
		model.remove_child(old)
		old.queue_free()
	if skin == "":
		return
	var lvl := int(model.get("level"))
	var low := 0.06 if lvl >= 2 else 0.0
	var by := 0.58 - low
	var top_y := by + 0.28
	var root := Node3D.new()
	root.name = SKIN_NODE
	root.set_meta("skin", skin)
	root.set_meta("painted", painted)
	if painted:
		for i in 6:
			var m := Props.mat(RAINBOW[i], "", 0.5)
			var y := by - 0.22 + float(i) * 0.088
			for sx in [-1.0, 1.0]:
				Props.add_box(root, Vector3(0.03, 0.09, 3.2), m, Vector3(0.905 * sx, y, 0.0))
			Props.add_box(root, Vector3(0.265, 0.025, 1.0), m, Vector3(-0.66 + float(i) * 0.264, top_y + 0.075, -1.1))
	if skin == "legend":
		var gold := Props.mat_emissive(GOLD, 0.6)
		var star := Props.mat_emissive(Color(1.0, 0.92, 0.45), 1.2)
		for sx in [-1.0, 1.0]:
			if not painted:
				Props.add_box(root, Vector3(0.03, 0.08, 3.25), gold, Vector3(0.905 * sx, by - 0.02, 0.0))
			for zi in [-0.9, 0.2, 1.1]:
				_star(root, Vector3(0.92 * sx, by + 0.13, zi), 0.2, star)
		_star(root, Vector3(0, top_y + 0.09, -1.1), 0.5, star, true)
		# rear wing on two posts (gold)
		var wing_y := top_y + 0.62
		Props.add_box(root, Vector3(1.8, 0.07, 0.5), gold, Vector3(0, wing_y, 1.7))
		for sx in [-1.0, 1.0]:
			Props.add_box(root, Vector3(0.07, 0.5, 0.1), Props.mat(Color(0.3, 0.3, 0.35)), Vector3(0.6 * sx, wing_y - 0.28, 1.65))
			Props.add_box(root, Vector3(0.05, 0.2, 0.52), gold, Vector3(0.9 * sx, wing_y + 0.05, 1.7))
	model.add_child(root)


## A flat 6-ray "star" made of three crossed bars. `flat` = lying on the ground plane (hood), else standing on a side.
static func _star(parent: Node3D, pos: Vector3, s: float, m: Material, flat: bool = false) -> void:
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	for i in 3:
		var ang := 60.0 * float(i)
		var size := Vector3(0.025, s, 0.05) if not flat else Vector3(s, 0.025, 0.05)
		var bar := Props.add_box(holder, size, m, Vector3.ZERO)
		if flat:
			bar.rotation_degrees = Vector3(0, ang, 0)
		else:
			bar.rotation_degrees = Vector3(ang, 0, 0)


## Bring every player car model in line with the equipped skin (Yıldız Turbo only on a level 5 car).
static func refresh_cars(tree: SceneTree) -> void:
	var skin := ""
	var c := StoreData.cosmetics()
	if str(c.get("car_legend", "")) != "" and StoreData.usable(str(c["car_legend"])):
		skin = "legend"
	elif str(c.get("car_paint", "")) != "":
		skin = "rainbow"
	for f in tree.get_nodes_in_group("car_feature"):
		var v: Variant = f.get("vehicle")
		if v == null or not is_instance_valid(v):
			continue
		var model: Variant = (v as Node).get("model")
		if model is Node3D:
			apply_car_skin(model as Node3D, skin)


# ---------------------------------------------------------------- sail
## Sail colors for the boat models (P2/P3 can call this): rainbow bands when the item is equipped.
static func sail_is_rainbow() -> bool:
	return StoreData.equipped("sail") == "sail_rainbow"


static func sail_color(band: int = 0) -> Color:
	if sail_is_rainbow():
		return RAINBOW[posmod(band, RAINBOW.size())]
	return Color(1.0, 0.95, 0.8)
