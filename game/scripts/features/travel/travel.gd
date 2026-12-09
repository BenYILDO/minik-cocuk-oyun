extends Node3D
## Boat travel between maps. Island: boat at the pier end -> "autumn" (needs house level 5).
## Autumn map: boat at the dock -> back to "island".

const Props := preload("res://scripts/world/props.gd")
const InteractableScript := preload("res://scripts/core/interactable.gd")
const MainScript := preload("res://scripts/main.gd")
const Layout := preload("res://scripts/core/layout.gd")

const ISLAND_BOAT := Layout.PIER_BOAT
const ISLAND_PIER_DIR := Layout.PIER_DIR
const AUTUMN_BOAT := Vector3(0.0, -0.4, 65.7)

var map_id: String = "island"
var _boat: Node3D
var _base_y: float = -0.4
var _t: float = 0.0
var _busy: bool = false


func _ready() -> void:
	map_id = str(GameState.get_data("current_map", "island"))
	var pos := ISLAND_BOAT
	var yaw := atan2(ISLAND_PIER_DIR.normalized().x, ISLAND_PIER_DIR.normalized().y)
	if map_id == "autumn":
		pos = AUTUMN_BOAT
		yaw = 0.0
		var spot := get_tree().root.find_child("BoatSpot", true, false) as Node3D
		if spot != null:
			pos = spot.global_position
			yaw = spot.global_rotation.y
	_base_y = pos.y
	_boat = _make_boat()
	_boat.position = pos
	_boat.rotation.y = yaw
	add_child(_boat)
	var it: Area3D = InteractableScript.new()
	it.set("prompt", "Yelken aç")
	it.set("radius", 3.6)
	it.position = Vector3(0, 1.0, 0)
	it.connect("interacted", _on_interacted)
	_boat.add_child(it)
	# fade in after arriving from another map
	if Engine.has_meta("travel_fade"):
		Engine.remove_meta("travel_fade")
		_fade(1.0, 0.0, 0.9)


func _process(delta: float) -> void:
	_t += delta
	if _boat != null:
		_boat.position.y = _base_y + 0.12 + sin(_t * 1.6) * 0.07
		_boat.rotation.z = sin(_t * 1.3) * 0.05
		_boat.rotation.x = sin(_t * 1.1 + 1.0) * 0.03


func _unlocked() -> bool:
	var maps: Array = GameState.get_data("unlocked_maps", [])
	return maps.has("autumn")


func _on_interacted(_player: Node) -> void:
	if _busy:
		return
	if map_id == "autumn":
		UI.open_dialog("Yelken aç", "Ana adaya geri dönelim mi?",
			[{"id": "island", "text": "Ana Ada"}, {"id": "cancel", "text": "Vazgeç"}],
			Callable(self, "_on_choice"))
		return
	if not _unlocked():
		var lvl := GameState.get_level("house_level")
		UI.open_dialog("Yelken aç", "Evini 5. seviyeye çıkarınca yeni ada açılır! Şu an evin seviye %d." % lvl,
			[{"id": "cancel", "text": "Tamam"}], Callable(self, "_on_choice"))
		return
	UI.open_dialog("Yelken aç", "Nereye gidelim?",
		[{"id": "autumn", "text": "Sonbahar Adası"}, {"id": "cancel", "text": "Vazgeç"}],
		Callable(self, "_on_choice"))


func _on_choice(id: String) -> void:
	if id == "cancel" or id == "":
		UI.close_panels()
		return
	UI.close_panels()
	sail_to(id)


func sail_to(dest: String) -> void:
	if _busy:
		return
	_busy = true
	var player := GameState.get_player()
	if player != null and player.has_method("set_controls_enabled"):
		player.call("set_controls_enabled", false)
	var tw := _fade(0.0, 1.0, 0.8)
	await tw.finished
	GameState.emit_event("travel", {"map": dest})
	Engine.set_meta("travel_fade", true)
	MainScript.change_map(get_tree(), dest)


func _fade(from_a: float, to_a: float, dur: float) -> Tween:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var rect := ColorRect.new()
	rect.color = Color(0, 0, 0, from_a)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	var tw := create_tween()
	tw.tween_property(rect, "color:a", to_a, dur)
	if to_a <= 0.0:
		tw.tween_callback(layer.queue_free)
	return tw


func _make_boat() -> Node3D:
	var root := Node3D.new()
	root.name = "Boat"
	var hull := Props.mat(Color(0.9, 0.3, 0.3))
	var white := Props.mat(Color(1, 1, 1))
	var wood := Props.mat(Color(0.7, 0.5, 0.3))
	# bow points to +Z
	Props.add_box(root, Vector3(1.8, 0.7, 2.6), hull, Vector3(0, 0.3, -0.2))
	var bow := PrismMesh.new()
	bow.size = Vector3(1.8, 1.0, 0.7)
	Props.add_mesh(root, bow, hull, Vector3(0, 0.3, 1.6), Vector3(90, 0, 0))
	Props.add_box(root, Vector3(1.9, 0.12, 2.7), white, Vector3(0, 0.68, -0.2))
	Props.add_box(root, Vector3(1.5, 0.05, 2.3), wood, Vector3(0, 0.62, -0.2))
	Props.add_box(root, Vector3(1.0, 0.4, 0.5), wood, Vector3(0, 0.85, -1.1))
	var mast := CylinderMesh.new()
	mast.top_radius = 0.05
	mast.bottom_radius = 0.07
	mast.height = 2.6
	mast.radial_segments = 6
	mast.rings = 1
	Props.add_mesh(root, mast, wood, Vector3(0, 1.9, 0.2))
	var sail := PrismMesh.new()
	sail.size = Vector3(1.6, 2.0, 0.05)
	Props.add_mesh(root, sail, Props.mat(Color(1.0, 0.95, 0.8)), Vector3(0, 2.0, 0.2), Vector3(0, 90, 0))
	Props.add_box(root, Vector3(0.04, 0.3, 0.5), Props.mat(Color(1.0, 0.8, 0.2)), Vector3(0, 3.3, 0.3))
	# cute eyes on the bow
	var eye := SphereMesh.new()
	eye.radius = 0.16
	eye.height = 0.32
	eye.radial_segments = 8
	eye.rings = 4
	var pupil := SphereMesh.new()
	pupil.radius = 0.08
	pupil.height = 0.16
	pupil.radial_segments = 6
	pupil.rings = 3
	for s in [-1.0, 1.0]:
		Props.add_mesh(root, eye, white, Vector3(s * 0.7, 0.45, 1.15))
		Props.add_mesh(root, pupil, Props.mat(Color(0.1, 0.1, 0.15)), Vector3(s * 0.75, 0.45, 1.28))
	return root
