extends Node3D

const Kit := preload("res://scripts/world2/w2_kit.gd")
const C := preload("res://scripts/features/festival/catalog.gd")
const WOOD := Color("78422e")
const CREAM := Color("fff0c2")
const GOLD := Color("ffbf43")
const SPOTS := {
	"island":[Vector2(-12,11),Vector2(12,-16),Vector2(57,16)],
	"autumn":[Vector2(11,-30),Vector2(-14,-10),Vector2(14,20)],
	"winter":[Vector2(-6,19),Vector2(6,11),Vector2(3,-22)]
}
var hub: Node
var chest_node: Node3D
var blades: Node3D
var rain := CPUParticles3D.new()
var mat := StandardMaterial3D.new()

func setup(owner_hub: Node) -> void:
	hub = owner_hub
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.84
	rain.emitting = false
	rain.amount = 380
	rain.lifetime = 0.8
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(10,1,10)
	rain.direction = Vector3.DOWN
	rain.gravity = Vector3(0,-4,0)
	rain.initial_velocity_min = 12
	rain.initial_velocity_max = 15
	rain.spread = 4
	var drop := BoxMesh.new()
	drop.size = Vector3(0.018,0.32,0.018)
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color("abdfff")
	drop.material = blue
	rain.mesh = drop
	add_child(rain)
	refresh_chest()
	if hub.island == "autumn":
		var i := 0
		for key in C.GOODS:
			stall(key,Vector2(15+6*(i%3),-16 if i<3 else -6),i>=3)
			i += 1

func _process(_delta: float) -> void:
	if blades != null:
		blades.rotate_z(_delta * 0.7)
	if rain.emitting and GameState.get_player() != null:
		rain.global_position = GameState.get_player().global_position + Vector3.UP*8

func prop(parts: Array, title: String, p: Vector2, action: Callable, offset: float) -> Node3D:
	var node := Kit.mesh_node(parts,title,mat)
	add_child(node)
	node.global_position = Vector3(p.x,GameState.ground_y(p.x,p.y),p.y)
	var ia := Interactable.new()
	ia.radius = 2.1
	ia.prompt = title
	ia.position = Vector3(0,0.8,offset)
	ia.interacted.connect(func(_player: Node) -> void: action.call())
	node.add_child(ia)
	return node

func refresh_chest() -> void:
	if is_instance_valid(chest_node):
		chest_node.queue_free()
	if hub.day().chests.has(hub.island) or not SPOTS.has(hub.island):
		return
	var places: Array = SPOTS[hub.island]
	var p: Vector2 = places[absi(GameState.today_key().hash()) % places.size()]
	var parts := [
		Kit.part("box",Vector3(1.15,0.62,0.8),Vector3(0,0.33,0),WOOD),
		Kit.part("box",Vector3(1.21,0.26,0.86),Vector3(0,0.76,0),Color("be483f")),
		Kit.part("box",Vector3(1.24,0.08,0.9),Vector3(0,0.62,0),GOLD),
		Kit.part("box",Vector3(0.22,0.23,0.1),Vector3(0,0.57,0.46),GOLD)]
	for x in [-0.44,0.44]:
		parts.append(Kit.part("box",Vector3(0.1,0.9,0.9),Vector3(x,0.46,0),GOLD))
	chest_node = prop(parts,"Gizli sandık",p,hub.chest,0)

func stall(id: String, p: Vector2, reverse: bool) -> void:
	var spec: Array = C.GOODS[id]
	var col: Color = spec[4]
	var parts := [
		Kit.part("box",Vector3(4,0.4,3.6),Vector3(0,0,0),WOOD),
		Kit.part("box",Vector3(3.6,2.6,2.9),Vector3(0,1.45,0),CREAM),
		Kit.part("prism",Vector3(4.4,1.35,3.6),Vector3(0,3.4,0),col),
		Kit.part("box",Vector3(1.0,2.05,0.1),Vector3(0,1.22,1.46),WOOD),
		Kit.part("ball",Vector3.ONE*0.15,Vector3(0.3,1.2,1.55),GOLD)]
	for x in [-1.16,1.16]:
		parts.append(Kit.part("box",Vector3(0.88,1.05,0.1),Vector3(x,1.55,1.47),WOOD))
		parts.append(Kit.part("box",Vector3(0.69,0.87,0.1),Vector3(x,1.55,1.53),Color("7ad1da")))
		parts.append(Kit.part("box",Vector3(0.99,0.14,0.28),Vector3(x,1,1.6),col))
	for j in 9:
		parts.append(Kit.part("box",Vector3(0.44,0.14,0.98),Vector3((j-4)*0.44,2.47,1.84),col if j%2 else CREAM,Vector3(18,0,0)))
	# Shutters and beams on the rear walls facing the farm.
	for side in [-1,1]:
		parts.append(Kit.part("box",Vector3(0.18,2.6,3.02),Vector3(side*1.74,1.45,0),WOOD))
		parts.append(Kit.part("box",Vector3(0.1,1.05,1.1),Vector3(side*1.85,1.46,0),Color("86cbd1")))
		parts.append(Kit.part("box",Vector3(0.24,0.16,1.25),Vector3(side*1.89,0.91,0),col))
		parts.append(Kit.part("box",Vector3(0.94,1.12,0.12),Vector3(side*0.9,1.5,-1.47),WOOD))
		parts.append(Kit.part("box",Vector3(0.78,0.92,0.1),Vector3(side*0.9,1.5,-1.56),Color("ffcf74")))
		parts.append(Kit.part("box",Vector3(0.09,1.04,0.12),Vector3(side*0.9,1.5,-1.62),WOOD))
		parts.append(Kit.part("box",Vector3(0.94,0.09,0.12),Vector3(side*0.9,1.5,-1.62),WOOD))
	parts.append(Kit.part("box",Vector3(3.65,0.2,3.15),Vector3(0,2.64,0),WOOD))
	var rotor := []
	if id == "un":
		for deg in [32,122]:
			rotor.append(Kit.part("box",Vector3(0.23,3.2,0.13),Vector3.ZERO,CREAM,Vector3(0,0,deg)))
		parts.append(Kit.part("ball",Vector3.ONE*0.44,Vector3(0,3.66,2.1),WOOD))
	elif id in ["nal","ekmek"]:
		parts.append(Kit.part("box",Vector3(0.62,1.9,0.65),Vector3(1,3.65,0),WOOD))
		parts.append(Kit.part("box",Vector3(0.86,0.26,0.87),Vector3(1,4.6,0),col))
	elif id == "meyve_suyu":
		parts.append(Kit.part("box",Vector3(1.36,0.6,0.72),Vector3(1.1,0.37,1.89),WOOD))
		for i in 8:
			parts.append(Kit.part("ball",Vector3.ONE*0.35,Vector3(0.64+(i%4)*0.31,0.72,1.73+floori(i/4.0)*0.31),GOLD if i%3 else col))
	elif id == "kumas":
		for i in 4:
			parts.append(Kit.part("cyl",Vector3(0.32,1.22,0.32),Vector3(1.24,0.38+i*0.3,1.8),col if i%2 else GOLD,Vector3(0,0,90)))
	elif id == "peynir":
		for x in [0.95,1.55]:
			parts.append(Kit.part("cyl",Vector3(0.54,0.9,0.54),Vector3(x,0.52,1.85),Color("d8e6e9")))
			parts.append(Kit.part("cyl",Vector3(0.4,0.2,0.4),Vector3(x,1,1.85),col))
	var n := prop(parts,spec[0],p,hub.open_workshops.bind(id),2.5)
	if not rotor.is_empty():
		blades = Kit.mesh_node(rotor,"Blades",mat)
		n.add_child(blades)
		blades.position = Vector3(0,3.66,1.98)
	if reverse:
		n.rotation.y = PI
	var body := StaticBody3D.new()
	n.add_child(body)
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(3.8,3.2,3.3)
	shape.shape = bounds
	shape.position.y = 1.5
	body.add_child(shape)
	var sign := Label3D.new()
	sign.text = spec[0]
	sign.position = Vector3(0,5,0)
	sign.font_size = 54
	sign.outline_size = 12
	sign.pixel_size = 0.009
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.visibility_range_end = 32
	n.add_child(sign)
