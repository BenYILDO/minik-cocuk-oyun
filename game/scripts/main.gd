extends Node3D

## Map id -> world scene. GameState data "current_map" picks one (default "island").
const MAPS := {
	"island": "res://scenes/world.tscn",
	"autumn": "res://scenes/world2.tscn",
}
## Feature scenes instanced after the world, per map. Missing files are skipped.
const FEATURES := {
	"island": [
		"res://scenes/features/playground.tscn",
		"res://scenes/features/farm.tscn",
		"res://scenes/features/house.tscn",
		"res://scenes/features/car.tscn",
		"res://scenes/features/dog.tscn",
		"res://scenes/features/travel.tscn",
		"res://scenes/features/villagers.tscn",
		"res://scenes/features/requests.tscn",
	],
	"autumn": [
		"res://scenes/features/farm.tscn",
		"res://scenes/features/animals.tscn",
		"res://scenes/features/travel.tscn",
	],
}
## Always-on UI/systems instanced last.
const SYSTEMS := [
	"res://scenes/ui/hud.tscn",
	"res://scenes/features/quests.tscn",
]
const DayNight := preload("res://scripts/world/day_night.gd")
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const CAMERA_RIG_SCENE := preload("res://scenes/camera_rig.tscn")
const TOUCH_UI_SCENE := preload("res://scenes/touch_ui.tscn")


func _ready() -> void:
	var map_id := str(GameState.get_data("current_map", "island"))
	if not MAPS.has(map_id) or not ResourceLoader.exists(MAPS[map_id]):
		map_id = "island"
	var world_path: String = MAPS[map_id]
	var world: Node = null
	if ResourceLoader.exists(world_path):
		var world_scene := load(world_path) as PackedScene
		if world_scene != null:
			world = world_scene.instantiate()
	if world != null:
		world.add_to_group("world")
		add_child(world)
	else:
		_build_fallback_world()

	var spawn_pos := Vector3(0, 2, 0)
	var spawn := find_child("PlayerSpawn", true, false) as Node3D
	if spawn != null:
		spawn_pos = spawn.global_position

	var player := PLAYER_SCENE.instantiate() as CharacterBody3D
	player.add_to_group("player")
	add_child(player)
	player.global_position = spawn_pos
	player.set("spawn_position", spawn_pos)

	var rig := CAMERA_RIG_SCENE.instantiate() as Node3D
	add_child(rig)
	rig.add_to_group("camera_rig")
	rig.set("target", player)
	rig.global_position = spawn_pos
	player.set("camera_rig", rig)

	var ui := TOUCH_UI_SCENE.instantiate()
	add_child(ui)
	player.set("joystick", ui.get("joystick"))
	GameState.joystick = ui.get("joystick")

	for path in FEATURES.get(map_id, []):
		_add_scene(path)
	for path in SYSTEMS:
		_add_scene(path)
	var day_night := DayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	day_night.setup(world if world != null else self, map_id)
	GameState.emit_event("map_loaded", {"map": map_id})
	Sfx.set_ambient(true)


func _add_scene(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var ps := load(path) as PackedScene
	if ps != null:
		add_child(ps.instantiate())


## Switch to another map (saves first). Called by the travel feature.
static func change_map(tree: SceneTree, map_id: String) -> void:
	GameState.set_data("current_map", map_id)
	var dn := tree.get_first_node_in_group("day_night")
	if dn != null:
		dn.call("store")
	GameState.save_game()
	tree.reload_current_scene()


func _build_fallback_world() -> void:
	var ground := StaticBody3D.new()
	ground.name = "FallbackGround"
	ground.collision_layer = 1
	ground.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	ground.add_child(shape)
	var mesh_inst := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(100, 1, 100)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.75, 0.35)
	box_mesh.material = mat
	mesh_inst.mesh = box_mesh
	mesh_inst.position = Vector3(0, -0.5, 0)
	ground.add_child(mesh_inst)
	add_child(ground)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = true
	add_child(sun)

	var sky_mat := ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
