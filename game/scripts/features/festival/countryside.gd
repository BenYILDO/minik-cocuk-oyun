extends Node3D
const K := preload("res://scripts/world2/w2_kit.gd")
var dust: CPUParticles3D
var rainbow: MeshInstance3D
var fade: Tween
var birds: Array[Node3D] = []
var clock := 0.0
var hub: Node
var day: Node
var smoke: Array[CPUParticles3D] = []

func _ready() -> void:
	hub = get_parent()
	day = get_tree().get_first_node_in_group("day_night")
	dust = puffs(false)
	add_child(dust)
	rainbow = arc()
	add_child(rainbow)
	if hub.island != "island":
		return
	for house in get_tree().get_nodes_in_group("village_chimney"):
		var plume := puffs(true)
		add_child(plume)
		plume.global_position = house.to_global(Vector3(2,6.85,-1.3))
		smoke.append(plume)
	grass()
	for i in 3:
		var shade: Color = [Color("337bab"),Color("c6612c"),Color("6e527f")][i]
		var bird := K.mesh_node([
			K.part("ball",Vector3(0.48,0.5,0.69),Vector3.ZERO,shade),
			K.part("ball",Vector3(0.42,0.41,0.44),Vector3(0,0.23,0.23),shade),
			K.part("ball",Vector3(0.37,0.36,0.4),Vector3(0,-0.04,0.18),Color("ffefcf")),
			K.part("cone",Vector3(0.18,0.23,0.16),Vector3(0,0.19,0.51),Color("ffc133"),Vector3(90,0,0)),
			K.part("ball",Vector3.ONE*0.09,Vector3(0.16,0.29,0.34),Color.BLACK),
			K.part("ball",Vector3.ONE*0.09,Vector3(-0.16,0.29,0.34),Color.BLACK),
			K.part("box",Vector3(0.21,0.09,0.44),Vector3(0,0.04,-0.41),shade,Vector3(21,0,0))],"Finch",hub.village.mat)
		add_child(bird)
		birds.append(bird)

func puffs(chimney: bool) -> CPUParticles3D:
	var node := CPUParticles3D.new()
	node.emitting = false
	node.amount = 7 if chimney else 5
	node.lifetime = 3.8 if chimney else 0.42
	node.local_coords = false
	node.direction = Vector3.UP
	node.spread = 14 if chimney else 42
	node.gravity = Vector3(0.16,0.14,0) if chimney else Vector3(0,-1.8,0)
	node.initial_velocity_min = 0.52
	node.initial_velocity_max = 0.85
	node.scale_amount_min = 0.46 if chimney else 0.09
	node.scale_amount_max = 0.94 if chimney else 0.2
	node.color_ramp = Gradient.new()
	var color := Color("e4e7f1") if chimney else Color("ead7a4")
	node.color_ramp.colors = PackedColorArray([Color(color,0.43),Color(color,0)])
	var shape := SphereMesh.new()
	shape.radial_segments = 6
	shape.rings = 3
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shape.material = mat
	node.mesh = shape
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 97521
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var blade := PrismMesh.new()
	blade.size = Vector3(0.12,0.41,0.056)
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = "shader_type spatial;\nvoid vertex(){float k = clamp(VERTEX.y*2.44+0.5,0.,1.); VERTEX.x += 0.13*k*sin(TIME*2.8+MODEL_MATRIX[3].x*1.4+MODEL_MATRIX[3].z*0.6);}\nvoid fragment(){ALBEDO=vec3(0.31,0.64,0.12);}"
	blade.material = material
	mm.mesh = blade
	mm.instance_count = [240,480,720][Quality.tier]
	for i in mm.instance_count:
		var x := rng.randf_range(20,25.5)
		var z := rng.randf_range(31,51)
		var size := rng.randf_range(0.48,1.17)
		var pos := Vector3(x,GameState.ground_y(x,z)+0.17*size,z)
		mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size),pos))
	var view := MultiMeshInstance3D.new()
	view.multimesh = mm
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.visibility_range_end = 42
	add_child(view)

func arc() -> MeshInstance3D:
	var mesh := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var colors := ["ef6554","ff9f52","ffe871","79da87","74cdf7","7384f2","ca87eb"]
	for i in colors.size():
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,mat)
		mesh.surface_set_color(Color(colors[i],0.58))
		for j in 61:
			var a := j*PI/60
			for edge in 2:
				mesh.surface_add_vertex(Vector3(cos(a),sin(a),0)*(55.0-(i+edge)*0.95))
		mesh.surface_end()
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.hide()
	return node

func after_rain() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var forward := -cam.global_basis.z
	forward.y = 0
	rainbow.global_position = cam.global_position+forward.normalized()*97
	rainbow.global_position.y = -5
	rainbow.rotation.y = atan2(forward.x,forward.z)
	rainbow.show()
	var mat: StandardMaterial3D = rainbow.mesh.surface_get_material(0)
	mat.albedo_color.a = 0
	if fade != null:
		fade.kill()
	fade = create_tween()
	fade.tween_property(mat,"albedo_color:a",1.0,2)
	fade.tween_interval(43)
	fade.tween_property(mat,"albedo_color:a",0.0,5)
	fade.tween_callback(rainbow.hide)

func _process(delta: float) -> void:
	var pl := GameState.get_player()
	if pl == null:
		return
	clock += delta
	var p := pl.global_position
	dust.global_position = p+Vector3.UP*0.09
	dust.emitting = pl.visible and pl.is_on_floor() and pl.velocity.length_squared()>2.0 and not hub.raining and not UI.is_panel_open()
	for plume in smoke:
		plume.emitting = plume.position.distance_squared_to(p)<1600
	for i in birds.size():
		var tree: Node3D = hub.homestead.trees[["apple","orange","lemon"][i]]
		var bird := birds[i]
		bird.visible = not hub.raining and not (day != null and day.is_night())
		var t := clock+i*3.0
		var hop := maxf(0,sin(t*3.3)) if fmod(t,6.0)<1.7 else 0.0
		bird.position = tree.position+Vector3(0.55,4.92+hop*0.22,0.28)
		bird.rotation.y = 1.6+sin(t*0.9)
