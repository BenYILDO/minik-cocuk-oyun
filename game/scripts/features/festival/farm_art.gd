extends RefCounted
const K := preload("res://scripts/world2/w2_kit.gd")
const WOOD := Color("884927")
const GOLD := Color("ffb733")
const CREAM := Color("fff3c4")
const BLACK := Color("292939")
const RED := Color("dc4231")
const STEEL := Color("617385")

static func tree(mat: Material, tint: Color) -> Node3D:
	var parts := [K.part("cyl",Vector3(0.64,2.8,0.65),Vector3(0,1.37,0),WOOD)]
	var fruit := []
	for i in 5:
		var a := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/5.0)
		parts.append(K.part("ball",Vector3(2.35,2.24,2.38),a*0.88+Vector3.UP*(2.57+i%2*0.36),Color("50a243") if i%2 else Color("68b544")))
		for j in 2:
			var pos := a.rotated(Vector3.UP,0.2 if j else -0.25)*1.9+Vector3.UP*(2.28+0.67*j+i%2*0.23)
			fruit.append(K.part("ball",Vector3.ONE*0.46,pos,tint))
			fruit.append(K.part("ball",Vector3(0.28,0.12,0.17),pos+Vector3(0.1,0.25,0),Color("2d7437"),Vector3(0,0,30)))
	parts.append(K.part("ball",Vector3(2.76,2.2,2.76),Vector3.UP*3.68,Color("82bf45")))
	var root := K.mesh_node(parts,"FruitTree",mat)
	root.add_child(K.mesh_node(fruit,"Fruit",mat))
	return root

static func apiary(mat: Material) -> Node3D:
	var stand := [K.part("box",Vector3(1.7,0.16,1.4),Vector3.UP*0.48,WOOD)]
	for x in [-0.65,0.65]:
		stand.append(K.part("box",Vector3(0.16,0.5,1.08),Vector3(x,0.24,0),WOOD))
	var root := K.mesh_node(stand,"Apiary",mat)
	var box := [K.part("prism",Vector3(1.74,0.63,1.5),Vector3.UP*1.96,Color("218375"))]
	for i in 3:
		box.append(K.part("box",Vector3(1.4,0.34,1.24),Vector3.UP*(0.76+i*0.37),GOLD if i%2==0 else CREAM))
		box.append(K.part("box",Vector3(0.48,0.09,0.06),Vector3(0,0.76+i*0.37,0.63),WOOD))
	root.add_child(K.mesh_node(box,"Box",mat))
	root.add_child(K.mesh_node([K.part("cyl",Vector3(0.54,0.6,0.54),Vector3.UP*2.55,GOLD),K.part("cyl",Vector3(0.58,0.15,0.58),Vector3.UP*2.91,RED)],"Honey",mat))
	var swarm := []
	for i in 7:
		var pos := Vector3(1.2+0.13*i,1.2+sin(i*2.0)*0.65,0).rotated(Vector3.UP,i*TAU/7)
		swarm.append(K.part("ball",Vector3(0.29,0.2,0.21),pos,GOLD))
		swarm.append(K.part("cyl",Vector3(0.22,0.08,0.22),pos,BLACK,Vector3(0,0,90)))
		swarm.append(K.part("ball",Vector3(0.12,0.09,0.35),pos+Vector3.UP*0.1,CREAM))
	root.add_child(K.mesh_node(swarm,"Bees",mat))
	return root

static func station(mat: Material) -> Node3D:
	return K.mesh_node([K.part("box",Vector3(2.9,0.08,4.2),Vector3.ZERO,Color("d9ad6f")),
		K.part("box",Vector3(0.16,1.55,0.16),Vector3(-1.38,0.78,0),WOOD),
		K.part("box",Vector3(0.76,0.54,0.13),Vector3(-1.38,1.46,0),RED)],"TractorBay",mat)

static func tractor(mat: Material) -> Node3D:
	var parts := [
		K.part("box",Vector3(1.35,0.44,2.56),Vector3(0,0.65,0),BLACK),
		K.part("box",Vector3(1.14,0.82,1.43),Vector3(0,1.13,0.61),RED),
		K.part("box",Vector3(1.54,0.17,1.58),Vector3(0,2.31,-0.59),RED),
		K.part("box",Vector3(0.84,0.48,0.08),Vector3(0,1.05,1.34),BLACK),
		K.part("box",Vector3(0.8,0.68,0.19),Vector3(0,1.35,-1.03),WOOD),
		K.part("cyl",Vector3(0.12,0.83,0.12),Vector3(0.41,1.77,0.88),STEEL)]
	for j in 5:
		parts.append(K.part("box",Vector3(0.05,0.42,0.06),Vector3((j-2)*0.15,1.05,1.39),STEEL))
	for side in [-1,1]:
		parts.append(K.part("box",Vector3(0.11,1.55,0.11),Vector3(side*0.59,1.5,-1.1),STEEL))
		parts.append(K.part("ball",Vector3.ONE*0.23,Vector3(side*0.43,1.43,1.33),CREAM))
		parts.append(K.part("box",Vector3(0.57,0.13,1.49),Vector3(side*0.85,1.48,-0.74),RED))
	var root := K.mesh_node(parts,"Tractor",mat)
	var trailer := [K.part("box",Vector3(0.17,0.18,1.1),Vector3(0,0.42,-1.63),STEEL),
		K.part("box",Vector3(1.5,0.55,1.52),Vector3(0,0.76,-2.48),WOOD)]
	var load_parts := []
	for i in 6:
		load_parts.append(K.part("ball",Vector3.ONE*0.55,Vector3((i%3-1)*0.44,1.1,-2.8+floori(i/3.0)*0.57),GOLD if i%2 else RED))
	var cart := K.mesh_node(trailer,"Trailer",mat)
	cart.add_child(K.mesh_node(load_parts,"Load",mat))
	cart.get_node("Load").hide()
	root.add_child(cart)
	for axle in [Vector2(-0.75,0.69),Vector2(0.92,0.44),Vector2(-2.48,0.39)]:
		var wheels := []
		for side in [-1,1]:
			var x: float = side*0.84
			wheels.append(K.part("cyl",Vector3(axle.y*2,0.42,axle.y*2),Vector3(x,0,0),BLACK,Vector3(0,0,90)))
			wheels.append(K.part("cyl",Vector3(axle.y,0.47,axle.y),Vector3(x,0,0),GOLD,Vector3(0,0,90)))
			for i in 10:
				var a := i*TAU/10
				wheels.append(K.part("box",Vector3(0.44,0.09,0.16),Vector3(x,cos(a)*axle.y,sin(a)*axle.y),BLACK,Vector3(rad_to_deg(a),0,0)))
		var pair := K.mesh_node(wheels,"Axle",mat)
		pair.position = Vector3(0,axle.y,axle.x)
		pair.set_meta("radius",axle.y)
		(cart if axle.x < -2 else root).add_child(pair)
		pair.add_to_group("tractor_axle")
	return root
