extends Node3D

## Map id -> world scene. GameState data "current_map" picks one (default "island").
const MAPS := {
	"island": "res://scenes/world.tscn",
	"autumn": "res://scenes/world2.tscn",
	"winter": "res://scenes/world3.tscn",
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
		"res://scenes/features/boat.tscn",
		"res://scenes/features/story.tscn",
	],
	"autumn": [
		"res://scenes/features/farm.tscn",
		"res://scenes/features/animals.tscn",
		"res://scenes/features/harbor.tscn",
		"res://scenes/features/travel.tscn",
		"res://scenes/features/boat.tscn",
		"res://scenes/features/villagers.tscn",
		"res://scenes/features/requests.tscn",
		"res://scenes/features/story.tscn",
	],
	# Ada 3 "Kartopu Adası". Features that are not written yet (cafe, winter) are skipped by _add_scene.
	"winter": [
		"res://scenes/features/travel.tscn",
		"res://scenes/features/villagers.tscn",
		"res://scenes/features/requests.tscn",
		"res://scenes/features/story.tscn",
	],
}
## Always-on UI/systems instanced last.
const SYSTEMS := [
	"res://scenes/ui/hud.tscn",
	"res://scenes/features/quests.tscn",
	"res://scenes/features/tutorial.tscn",
	"res://scenes/features/store.tscn",
	"res://scenes/features/companions.tscn",
]
const DayNight := preload("res://scripts/world/day_night.gd")
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const CAMERA_RIG_SCENE := preload("res://scenes/camera_rig.tscn")
const TOUCH_UI_SCENE := preload("res://scenes/touch_ui.tscn")


signal loading_finished

const LoadingScreen := preload("res://scripts/ui/loading_screen.gd")
const Transition := preload("res://scripts/ui/transition.gd")

## True once the world, player, features and UI exist and the loading screen is gone.
var loaded: bool = false
var loading_screen: Node = null
var stage_log: Array = []   # [[name, ms], ...] filled while loading (also printed as "LOAD stage ...")
var _staged: bool = false
var _t_start: int = 0
var _stage_i: int = 0
var _stage_total: int = 1
var _world_scene: PackedScene = null   # lambdas capture locals by value, so shared state lives in members
var _player: CharacterBody3D = null


## Animated loading screen + one build stage per frame, except in tests / headless runs (they build in a
## single synchronous _ready as before). Tests can force the staged flow with Engine.set_meta("force_loading", true).
static func wants_loading_screen() -> bool:
	if Engine.has_meta("force_loading"):
		return true
	var args := OS.get_cmdline_user_args()
	if "--profile=test" in args or "--no-loading" in args:
		return false
	return DisplayServer.get_name() != "headless"


func _ready() -> void:
	_t_start = Time.get_ticks_msec()
	_staged = wants_loading_screen()
	var map_id := str(GameState.get_data("current_map", "island"))
	if not MAPS.has(map_id) or not ResourceLoader.exists(MAPS[map_id]):
		map_id = "island"
	var world_path: String = MAPS[map_id]
	var features: Array = FEATURES.get(map_id, [])
	if _staged:
		loading_screen = LoadingScreen.new()
		if Engine.has_meta("travel_title"):
			loading_screen.set("mode", "boat")
			loading_screen.set("title_text", str(Engine.get_meta("travel_title")))
			Engine.remove_meta("travel_title")
		add_child(loading_screen)
		# 3D is not drawn while we build: keeps the animation smooth and avoids shader-compile spikes mid-build
		get_viewport().disable_3d = true
		await get_tree().process_frame
		# arriving by boat: the transition iris opens onto the loading screen
		var tr := Transition.current(get_tree())
		if tr != null:
			tr.call("reveal")
		await get_tree().process_frame

	var world: Node = null
	await _stage("load world scene", func():
		if ResourceLoader.exists(world_path):
			_world_scene = load(world_path) as PackedScene)
	var stage_names: Array = []
	if _world_scene != null:
		world = _world_scene.instantiate()
		var consts: Dictionary = {}
		if world.get_script() != null:
			consts = (world.get_script() as GDScript).get_script_constant_map()
		if _staged and consts.has("STAGES"):
			stage_names = consts["STAGES"]
			world.set_meta("staged", true)
	_stage_total = maxi(stage_names.size() + features.size() + SYSTEMS.size() + 5, 1)
	if world != null:
		world.add_to_group("world")
		add_child(world)
		for st in stage_names:
			await _stage("world " + str(st).trim_prefix("_"), Callable(world, st))
	else:
		_build_fallback_world()

	await _stage("player+camera+touch ui", func():
		var spawn_pos := Vector3(0, 2, 0)
		var spawn := find_child("PlayerSpawn", true, false) as Node3D
		if spawn != null:
			spawn_pos = spawn.global_position
		_player = PLAYER_SCENE.instantiate() as CharacterBody3D
		_player.add_to_group("player")
		add_child(_player)
		_player.global_position = spawn_pos
		_player.set("spawn_position", spawn_pos)
		var rig := CAMERA_RIG_SCENE.instantiate() as Node3D
		add_child(rig)
		rig.add_to_group("camera_rig")
		rig.set("target", _player)
		rig.global_position = spawn_pos
		_player.set("camera_rig", rig)
		var ui := TOUCH_UI_SCENE.instantiate()
		add_child(ui)
		_player.set("joystick", ui.get("joystick"))
		GameState.joystick = ui.get("joystick")
		if _staged and _player.has_method("set_controls_enabled"):
			_player.call("set_controls_enabled", false, "loading"))

	for path in features:
		await _stage("feature " + str(path).get_file().get_basename(), _add_scene.bind(path))
	for path in SYSTEMS:
		await _stage("system " + str(path).get_file().get_basename(), _add_scene.bind(path))
	# Flush the initial world environment before DayNight replaces its sky (GLES3).
	# Staged loading already yields between stages. Headless tests have no render frame.
	if not _staged and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	await _stage("day/night", func():
		var day_night := DayNight.new()
		day_night.name = "DayNight"
		add_child(day_night)
		day_night.setup(world if world != null else self, map_id)
		if map_id != "winter":
			add_child(preload("res://scripts/world/island_life.gd").new()))

	if _staged:
		# let the renderer compile shaders for the first view while the loading screen still covers it
		get_viewport().disable_3d = false
		if loading_screen != null:
			loading_screen.call("set_progress", float(_stage_i) / float(_stage_total), "Son hazırlıklar…")
		await _stage("warm-up frames", func(): pass)
		for i in 2:
			await get_tree().process_frame
		if _player != null and is_instance_valid(_player) and _player.has_method("set_controls_enabled"):
			_player.call("set_controls_enabled", true, "loading")
	GameState.emit_event("map_loaded", {"map": map_id})
	Sfx.set_ambient(true)
	print("LOAD total ", Time.get_ticks_msec() - _t_start, " ms (staged=", _staged, ")")
	if _staged and loading_screen != null and is_instance_valid(loading_screen):
		loading_screen.call("finish")
		await loading_screen.finished
	loaded = true
	loading_finished.emit()


## Runs one build step, logs its duration, advances the progress bar and (when staged) yields a frame so the
## loading animation keeps running.
func _stage(stage_name: String, step: Callable) -> void:
	var t0 := Time.get_ticks_msec()
	step.call()
	var ms := Time.get_ticks_msec() - t0
	stage_log.append([stage_name, ms])
	print("LOAD stage ", stage_name, " ", ms, " ms")
	_stage_i += 1
	if _staged:
		if loading_screen != null and is_instance_valid(loading_screen):
			loading_screen.call("set_progress", float(_stage_i) / float(_stage_total), "")
		await get_tree().process_frame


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
	# SceneTree test harnesses attach and replace maps themselves.
	if tree.current_scene != null:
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
