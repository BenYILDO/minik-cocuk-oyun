extends Node3D
## Boat travel between the three islands ("island" Ana Ada, "autumn" Sonbahar Limanı, "winter" Kartopu Adası).
## The player's own boat waits at the pier end of every island (model from boat_model.gd when Paket 2 is in,
## otherwise a simple placeholder) with a "Yelken aç" menu: open islands + locked ones with the missing steps.
## Rules (docs/HIKAYE.md 5.4):
##   autumn: boat.level >= 2 (or already in unlocked_maps: old saves)
##   winter: boat.level >= 3 and harbor level >= 3 and flag "lighthouse_lit" (or already in unlocked_maps)
##   going back to an island you have been to is always free; island 1 is always open.
## Ada 1 without a launched boat: no boat, a "Kayığın burada bağlanacak" sign instead.
## Emits: "travel" {map} (before the map change), "map_unlocked" {map} (first time a rule opens an island).
## Listens: boat_built / boat_launch / boat_launched / boat_upgrade / boat_upgraded (refreshes the boat model).

const Props := preload("res://scripts/world/props.gd")
const InteractableScript := preload("res://scripts/core/interactable.gd")
const MainScript := preload("res://scripts/main.gd")
const Layout := preload("res://scripts/core/layout.gd")
const Transition := preload("res://scripts/ui/transition.gd")
const SignBuilder := preload("res://scripts/core/sign_builder.gd")

const MAP_NAMES := {"island": "Ana Ada", "autumn": "Sonbahar Limanı", "winter": "Kartopu Adası"}
## Order of the islands in the menu.
const MAP_ORDER: Array[String] = ["island", "autumn", "winter"]
## "<name>'<suffix>" for the transition caption ("Kartopu Adası'na gidiliyor…").
const MAP_DATIVE := {"island": "Ana Ada'ya", "autumn": "Sonbahar Limanı'na", "winter": "Kartopu Adası'na"}
const MAP_ICONS := {"island": "house", "autumn": "boat", "winter": "star"}

const ISLAND_BOAT := Layout.PIER_BOAT
const ISLAND_PIER_DIR := Layout.PIER_DIR
const AUTUMN_BOAT := Vector3(0.0, -0.4, 65.7)
const WINTER_BOAT := Vector3(0.0, -0.4, 56.4)
const COVER_TIMEOUT_MS := 3000
## Another feature's boat (group "player_boat") this close to a berth replaces our model there.
const EXT_BOAT_RADIUS := 15.0
const BOAT_MODEL_PATH := "res://scripts/features/boat/boat_model.gd"
const BOAT_DATA_PATH := "res://scripts/features/boat/boat_data.gd"
const HARBOR_DATA_PATH := "res://scripts/features/harbor/harbor_data.gd"

var map_id: String = "island"
## One entry per berth on this map: {root: Node3D, base_y: float, boat: Node3D}
var _berths: Array = []
var _boat: Node3D   # first berth's boat (kept for older tests / guide)
var _sign: Node3D
var _base_y: float = -0.4
var _t: float = 0.0
var _busy: bool = false
var _shown_level: int = -1


func _ready() -> void:
	add_to_group("travel")
	map_id = str(GameState.get_data("current_map", "island"))
	_sync_unlocks(false)
	var spots := _berth_spots()
	for sp in spots:
		_add_berth(sp[0], sp[1])
	_refresh_boats()
	_refresh_boats.call_deferred()   # boat.gd may be added after this feature
	GameState.data_changed.connect(func(key: String, _value: Variant) -> void:
		if key == "cosmetics":
			_refresh_boats())
	if not GameState.game_event.is_connected(_on_game_event):
		GameState.game_event.connect(_on_game_event)
	# the arrival iris is opened by main.gd (loading screen) once the new map is loading
	if Engine.has_meta("travel_fade"):
		Engine.remove_meta("travel_fade")
		if map_id == "island":
			_land_on_pier.call_deferred()   # arrived by boat: start on the pier next to the boat, not at the spawn


## Arrival on Ada 1 by boat: the player stands on the pier a few metres behind the moored boat, looking at the boat
## (camera on the land side, so the sail never blocks the view).
func _land_on_pier() -> void:
	var player := GameState.get_player()
	if player == null or not is_instance_valid(player):
		return
	var d := ISLAND_PIER_DIR.normalized()
	var p := Vector2(ISLAND_BOAT.x, ISLAND_BOAT.z) - d * 4.5
	var pos := Vector3(p.x, maxf(GameState.ground_y(p.x, p.y), 0.6) + 0.4, p.y)
	if player.has_method("teleport"):
		player.call("teleport", pos)
	else:
		player.global_position = pos
	var yaw := atan2(-d.x, -d.y)
	# Movement, camera follow and carried props all read Visual's yaw in world axes.
	# Keep the physics parent unrotated. The child faces +Z, the camera looks down -Z.
	player.rotation.y = 0.0
	var model := player.get_node_or_null("Visual") as Node3D
	if model != null:
		model.rotation.y = atan2(d.x, d.y)
	var rig := get_tree().get_first_node_in_group("camera_rig")
	if rig != null and "yaw" in rig:
		rig.set("yaw", yaw)
		if rig.has_method("_apply_rotation"):
			rig.call("_apply_rotation")


func _process(delta: float) -> void:
	_t += delta
	for b in _berths:
		var bd: Dictionary = b
		var boat := bd.get("boat") as Node3D
		if boat == null or not is_instance_valid(boat) or not boat.visible:
			continue
		boat.position.y = 0.12 + sin(_t * 1.6) * 0.07
		boat.rotation.z = sin(_t * 1.3) * 0.05
		boat.rotation.x = sin(_t * 1.1 + 1.0) * 0.03


# ---------------------------------------------------------------- berths

## [[position, yaw], ...] for this map's berths.
func _berth_spots() -> Array:
	var out: Array = []
	match map_id:
		"autumn":
			var spot := _find_marker("BoatSpot")
			out.append([spot.global_position, spot.global_rotation.y] if spot != null else [AUTUMN_BOAT, 0.0])
			# Yelkenli İskelesi (north-east pier built by the island-2 world package): second berth
			var spot3 := _find_marker("BoatSpot3")
			if spot3 != null:
				out.append([spot3.global_position, spot3.global_rotation.y])
		"winter":
			var ws := _find_marker("BoatSpot")
			out.append([ws.global_position, ws.global_rotation.y] if ws != null else [WINTER_BOAT, 0.0])
		_:
			var d := ISLAND_PIER_DIR.normalized()
			out.append([ISLAND_BOAT, atan2(d.x, d.y)])
	return out


func _find_marker(n: String) -> Node3D:
	var w := GameState.get_world()
	var m: Node3D = null
	if w != null:
		m = w.find_child(n, true, false) as Node3D
	if m == null:
		m = get_tree().root.find_child(n, true, false) as Node3D
	return m


func _add_berth(pos: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.name = "Berth%d" % _berths.size()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)
	var it: Area3D = InteractableScript.new()
	it.name = "SailInteract"
	it.set("prompt", "Yelken aç")
	it.set("radius", 3.6)
	it.position = Vector3(0, 1.0, 0)
	it.connect("interacted", _on_interacted)
	root.add_child(it)
	_berths.append({"root": root, "base_y": pos.y, "boat": null, "it": it})
	if _berths.size() == 1:
		_base_y = pos.y


## Rebuilds the boat model of every berth from the save (level / paint). Ada 1 without a launched boat: sign.
func _refresh_boats() -> void:
	var lvl := boat_level()
	var show := has_boat_here()
	var ext := _external_boat_mask()
	var shown_key := lvl * 10 + (1 if show else 0) + ext * 100
	if lvl >= 2 and preload("res://scripts/features/store/cosmetics.gd").sail_is_rainbow():
		shown_key += 2
	if shown_key == _shown_level:
		return
	_shown_level = shown_key
	for i in _berths.size():
		var bd: Dictionary = _berths[i]
		var old := bd.get("boat") as Node3D
		if old != null and is_instance_valid(old):
			old.queue_free()
		bd["boat"] = null
		# boat.gd (Paket 2) already floats the player's boat near this berth: do not draw a second one
		if show and (ext & (1 << i)) == 0:
			var boat := _make_player_boat(maxi(lvl, 1))
			(bd["root"] as Node3D).add_child(boat)
			bd["boat"] = boat
		(bd["it"] as Area3D).set("prompt", "Yelken aç" if show else "İskele")
		# island 1: boat.gd's boat owns the single interaction (row -> sail upgrade -> "Yelken aç" via open_sail_menu)
		(bd["it"] as Area3D).set("enabled", not (map_id == "island" and (ext & (1 << i)) != 0))
	_boat = _berths[0].get("boat") if not _berths.is_empty() else null
	if _sign != null and is_instance_valid(_sign):
		_sign.queue_free()
		_sign = null
	if not show and map_id == "island" and not _berths.is_empty():
		_sign = SignBuilder.make_post_sign("Kayığın burada bağlanacak", 2.6, 0.7, 1.3, {"icon": "boat", "font_size": 72})
		_sign.name = "BoatSign"
		var d := ISLAND_PIER_DIR.normalized()
		var side := Vector2(d.y, -d.x)
		var p := Vector2(ISLAND_BOAT.x, ISLAND_BOAT.z) - d * 2.4 + side * 1.0
		_sign.position = Vector3(p.x, 0.65, p.y)
		_sign.rotation.y = atan2(-d.x, -d.y)
		add_child(_sign)


## Bit i set = a "player_boat" node of another feature (boat.gd) is within EXT_BOAT_RADIUS of berth i.
func _external_boat_mask() -> int:
	var mask := 0
	if not is_inside_tree():
		return mask
	var others := get_tree().get_nodes_in_group("player_boat")
	for i in _berths.size():
		var root := (_berths[i] as Dictionary).get("root") as Node3D
		for o in others:
			var on := o as Node3D
			if on == null or not is_instance_valid(on) or on.is_ancestor_of(root) or root.is_ancestor_of(on):
				continue
			var a := on.global_position
			var b := root.global_position
			# island 1: boat.gd moors its boat at this berth (or is still launching it there): it is the one boat
			if map_id == "island" or Vector2(a.x - b.x, a.z - b.z).length() < EXT_BOAT_RADIUS:
				mask |= 1 << i
				break
	return mask


func _make_player_boat(level: int) -> Node3D:
	if ResourceLoader.exists(BOAT_MODEL_PATH):
		var bm: Script = load(BOAT_MODEL_PATH)
		if bm != null and _script_has(bm, "boat"):
			var paint := Color(0.22, 0.48, 0.85)
			if ResourceLoader.exists(BOAT_DATA_PATH):
				var bdat: Script = load(BOAT_DATA_PATH)
				if bdat != null and _script_has(bdat, "paint_color"):
					paint = bdat.call("paint_color", _boat_state())
			var mesh: Variant = bm.call("boat", level, paint)
			if mesh is Mesh:
				var mi := MeshInstance3D.new()
				mi.name = "Boat"
				mi.mesh = mesh
				mi.material_override = bm.call("vmat") if _script_has(bm, "vmat") else Props.mat(Color.WHITE, "", 0.9, true)
				mi.set_meta("boat_level", level)
				return mi
	var ph := _make_boat()
	ph.set_meta("boat_level", level)
	return ph


static func _script_has(s: Script, method: String) -> bool:
	for m in s.get_script_method_list():
		if str(m.get("name", "")) == method:
			return true
	return false


# ---------------------------------------------------------------- rules

static func _boat_state() -> Dictionary:
	var b: Variant = GameState.get_data("boat", {})
	return b if typeof(b) == TYPE_DICTIONARY else {}


static func _maps() -> Array:
	var m: Variant = GameState.get_data("unlocked_maps", [])
	return m if typeof(m) == TYPE_ARRAY else []


## Player's boat level 0..3 (0 = no boat yet).
static func boat_level() -> int:
	var lv := int(_boat_state().get("level", 0))
	# old saves that already sailed to island 2 count as a sailboat
	if lv < 2 and _maps().has("autumn"):
		lv = 2
	if lv < 3 and _maps().has("winter"):
		lv = 3
	return clampi(lv, 0, 3)


static func boat_launched() -> bool:
	return bool(_boat_state().get("launched", false)) or boat_level() >= 2


## Harbor level of island 2 (1..), read from the live harbor feature or the save.
func harbor_level() -> int:
	var h := get_tree().get_first_node_in_group("harbor_feature")
	if h != null and h.has_method("harbor_level"):
		return int(h.call("harbor_level"))
	return saved_harbor_level()


static func saved_harbor_level() -> int:
	var raw: Variant = GameState.get_data("harbor", {})
	var stars := int((raw as Dictionary).get("stars", 0)) if typeof(raw) == TYPE_DICTIONARY else 0
	if ResourceLoader.exists(HARBOR_DATA_PATH):
		var hd: Script = load(HARBOR_DATA_PATH)
		if hd != null and _script_has(hd, "level_for_stars"):
			return int(hd.call("level_for_stars", stars))
	return 1


## True when the boat can be used from this map at all (Ada 1 needs a launched boat; other islands always).
func has_boat_here() -> bool:
	return map_id != "island" or boat_launched()


## What is missing to sail to `dest`: [{icon, text}] (empty = open).
func missing_for(dest: String) -> Array:
	var out: Array = []
	if dest == "island" or _maps().has(dest):
		return out
	match dest:
		"autumn":
			if not boat_launched():
				out.append({"icon": "hammer", "text": "Kayığını yap ve denize indir"})
			if boat_level() < 2:
				out.append({"icon": "boat", "text": "Kayığın yelkenli olmalı"})
		"winter":
			if boat_level() < 3:
				out.append({"icon": "boat", "text": "Kayığın kabinli olmalı"})
			if harbor_level() < 3:
				out.append({"icon": "star", "text": "Liman 3. seviye olmalı"})
			if not GameState.get_flag("lighthouse_lit"):
				out.append({"icon": "star", "text": "Fener yanmalı"})
		_:
			out.append({"icon": "lock", "text": "Henüz kapalı"})
	return out


func is_unlocked(dest: String) -> bool:
	return MAP_NAMES.has(dest) and missing_for(dest).is_empty()


## Adds every island whose rule is met to unlocked_maps (emits map_unlocked once per island).
func _sync_unlocks(announce: bool) -> void:
	var maps := _maps().duplicate()
	var opened: Array = []
	for m in ["autumn", "winter"]:
		if not maps.has(m) and missing_for(m).is_empty():
			maps.append(m)
			opened.append(m)
	if opened.is_empty():
		return
	# save first so map_unlocked listeners already see the new unlocked_maps
	GameState.set_data("unlocked_maps", maps)
	for m in opened:
		GameState.emit_event("map_unlocked", {"map": m})
		if announce:
			UI.toast_icon(MAP_ICONS.get(m, "boat"), "Yeni ada açıldı: %s!" % MAP_NAMES[m])


## Menu options for the sail dialog: open islands first (green / blue), locked ones grey.
func destinations() -> Array:
	var out: Array = []
	for m in MAP_ORDER:
		if m == map_id:
			continue
		var open := is_unlocked(m)
		var o := {"id": m if open else "locked_" + m, "text": MAP_NAMES[m], "icon": MAP_ICONS[m] if open else "lock",
			"open": open}
		if not open:
			o["color"] = Color(0.62, 0.62, 0.66)
		out.append(o)
	return out


# ---------------------------------------------------------------- dialog

func _on_interacted(_player: Node) -> void:
	open_sail_menu()


## The "Yelken aç" menu (also called by boat.gd's moored boat once the boat is sail-ready).
func open_sail_menu() -> void:
	if _busy:
		return
	_sync_unlocks(true)
	if not has_boat_here():
		var miss := missing_for("autumn")
		UI.open_dialog("Kayık", "Kayığını yapıp denize indirince buradan yelken açacaksın!",
			[{"id": "cancel", "text": "Tamam"}], Callable(self, "_on_choice"), _missing_box(miss), "boat")
		return
	var opts: Array = []
	for o in destinations():
		var od: Dictionary = o
		var e := {"id": od["id"], "text": od["text"], "icon": od["icon"]}
		if od.has("color"):
			e["color"] = od["color"]
		opts.append(e)
	opts.append({"id": "cancel", "text": "Vazgeç"})
	UI.open_dialog("Yelken aç", "Nereye gidelim?", opts, Callable(self, "_on_choice"), null, "boat")


func _missing_box(miss: Array) -> Control:
	if miss.is_empty():
		return null
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	for e in miss:
		var ed: Dictionary = e
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 12)
		row.add_child(UI.make_tile(str(ed["icon"]), 64, UI.COL_ORANGE))
		row.add_child(UI.make_label(str(ed["text"]), 26, UI.COL_INK, true))
		col.add_child(row)
	return col


func _on_choice(id: String) -> void:
	if id == "cancel" or id == "":
		UI.close_panels()
		return
	if id.begins_with("locked_"):
		var dest := id.trim_prefix("locked_")
		UI.open_dialog(str(MAP_NAMES.get(dest, dest)), "Bu adaya gitmek için:",
			[{"id": "cancel", "text": "Tamam"}], Callable(self, "_on_choice"), _missing_box(missing_for(dest)),
			str(MAP_ICONS.get(dest, "lock")))
		return
	UI.close_panels()
	sail_to(id)


## Sails to `dest` if it is open (does nothing when locked / busy / already there).
func sail_to(dest: String) -> void:
	if _busy or dest == map_id or not is_unlocked(dest):
		return
	_busy = true
	_sync_unlocks(false)
	var player := GameState.get_player()
	if player != null and player.has_method("set_controls_enabled"):
		player.call("set_controls_enabled", false, "travel")
	var dest_name: String = MAP_NAMES.get(dest, dest)
	var tr: Node = Transition.cover(get_tree(), "%s gidiliyor…" % MAP_DATIVE.get(dest, dest_name), "boat")
	await _wait_covered(tr)
	GameState.emit_event("travel", {"map": dest, "from": map_id})
	Engine.set_meta("travel_fade", true)
	Engine.set_meta("travel_title", dest_name)
	MainScript.change_map(get_tree(), dest)


## Waits for the transition's "covered" signal, at most COVER_TIMEOUT_MS (never hangs the trip).
func _wait_covered(tr: Node) -> void:
	if tr == null or not is_instance_valid(tr) or not tr.has_signal("covered"):
		return
	var state := {"done": false}
	var cb := func() -> void: state["done"] = true
	tr.connect("covered", cb, CONNECT_ONE_SHOT)
	var t0 := Time.get_ticks_msec()
	while not state["done"] and Time.get_ticks_msec() - t0 < COVER_TIMEOUT_MS:
		await get_tree().process_frame
		if not is_instance_valid(tr):
			break


func _on_game_event(event_name: String, _payload: Dictionary) -> void:
	match event_name:
		"boat_built", "boat_launch", "boat_launched", "boat_upgrade", "boat_upgraded":
			_refresh_boats.call_deferred()
			_sync_unlocks.call_deferred(true)
		"lighthouse_lit", "harbor_level":
			_sync_unlocks.call_deferred(true)


# ---------------------------------------------------------------- placeholder boat (no boat_model.gd yet)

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
