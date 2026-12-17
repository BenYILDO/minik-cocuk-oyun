extends Node3D
## Harbor of island 2 ("autumn" map, shown as "Sonbahar Limanı"): fishing piers + deep-sea boat, fish album, the fish hall
## (market with seller, display, wanted fish, aquarium), smokehouse, order board with ships (and the special blacksmith ship),
## lighthouse (album milestones + lamp repair). See docs/ADA2_TASARIM.md and docs/HIKAYE.md (3.3, 3.4, 3.6-3.8).
##
## Persistent: GameState data "harbor" = {v, rod: 1.., album: {fish: {n, first}}, caught, bad_streak, stars, ships_done,
##   ships: [{sid, slot, kind, lines: [{fish|item, n, got}], special?}], next_sid, next_at: {"0": unix, "1": unix}, milestones: [int],
##   bait_sel: "worm"|"bread"|"shrimp", records: {fish: cm}, day_big: {day, fish, size}, aquarium: [fish], smoke: [ready_at unix],
##   lamp: {glass, oil}, special: {blacksmith: "none"|"open"|"done"}}
## Items: fish_<id>, bait_bread, bait_shrimp, smoked_fish, iron_bow (reward), boat_lamp (reward). Flag: lighthouse_lit.
## Events out: fish_catch{fish,new,rarity,zone,size,night}, album_new{fish}, fish_sell{count,coins}, ship_done{sid,coins},
##   rod_upgrade{level}, harbor_level{level}, album_reward{n,coins}, bait_use{bait}, deep_fish{fish}, smoke_start{}, smoke_done{count},
##   aquarium_add{fish}, lighthouse_lit{}, map_piece{n:2}, special_order_done{id}, fish_record{fish,size}.
## Events in: none. Group "harbor_feature".

const HarborData := preload("res://scripts/features/harbor/harbor_data.gd")
const HarborModel := preload("res://scripts/features/harbor/harbor_model.gd")
const FishingSession := preload("res://scripts/features/harbor/fishing_session.gd")
const FishingUI := preload("res://scripts/features/harbor/fishing_ui.gd")
const VillagerModel := preload("res://scripts/features/villagers/villager_model.gd")
const Props := preload("res://scripts/world/props.gd")
const SignBuilder := preload("res://scripts/core/sign_builder.gd")
const Icons := preload("res://scripts/core/icons.gd")

const WATER_Y := -0.4
const POLL := 1.0
const AQ_BAYS := 6

var active: bool = false
var save: Dictionary = {}
var ship_nodes: Dictionary = {}       # slot -> Node3D
var session: FishingSession
var fishing: bool = false
var spot_i: int = -1
var vmat: StandardMaterial3D
var hall_pos := Vector2.ZERO
var smoke_pos := Vector2.ZERO
var _poll_t: float = -1.0
var _t: float = 0.0
var _decor_level: int = 0
var _decor_root: Node3D
var _ui: CanvasLayer
var _bobber: Node3D
var _ripple: MeshInstance3D
var _line: MeshInstance3D
var _bang: Label3D
var _rod: MeshInstance3D
var _bobber_home := Vector3.ZERO
var _player_pos := Vector3.ZERO
var _return_pos := Vector3.ZERO
var _beam: MeshInstance3D
var _lamp: MeshInstance3D
var _lamp_mat: StandardMaterial3D
var _spot_ias: Array = []
var _card_t: float = 0.0
var _pending_fish: String = ""
# fish hall
var _hall: Node3D
var _hall_y: float = 0.0
var _vendor_parts: Dictionary = {}
var _display_mi: MeshInstance3D
var _demand_daily: Sprite3D
var _demand_wanted: Sprite3D
var _aq_nodes: Array = []             # [{node, bay_x, phase}]
var _day_shown: String = ""
# smokehouse
var _smoke_root: Node3D
var _puffs: Array = []
# deep sea boat
var _deep_boat: Node3D
var _deep_ia: Interactable


func _ready() -> void:
	add_to_group("harbor_feature")
	active = str(GameState.get_data("current_map", "island")) == "autumn"
	if not active:
		return
	_load()
	vmat = Props.mat(Color.WHITE, "", 0.9, true)
	session = FishingSession.new()
	hall_pos = _poi("fish_hall", HarborData.FISH_HALL_DEFAULT)
	smoke_pos = _poi("smokehouse", HarborData.SMOKEHOUSE_DEFAULT)
	_build_piers()
	_build_buildings()
	_build_fish_hall()
	_build_smokehouse()
	_build_spots()
	_build_deep_boat()
	_build_fishing_gear()
	_build_decor()
	for slot in _slot_count():
		_sync_ship(slot, false)
	if not GameState.get_flag("harbor_welcome"):
		get_tree().create_timer(4.0).timeout.connect(func() -> void:
			if is_inside_tree() and not GameState.get_flag("harbor_welcome"):
				GameState.set_flag("harbor_welcome", true)
				UI.toast("Limana hoş geldin! İskeleye git, olta at, balık tut.", Color(0.7, 0.9, 1.0)))


func _exit_tree() -> void:
	if active:
		_save()


# ================================================================ data
func _load() -> void:
	var raw: Variant = GameState.get_data("harbor", null)
	save = raw if typeof(raw) == TYPE_DICTIONARY else {}
	save["v"] = 1
	save["rod"] = clampi(int(save.get("rod", 1)), 1, HarborData.max_rod())
	save["caught"] = maxi(int(save.get("caught", 0)), 0)
	save["bad_streak"] = maxi(int(save.get("bad_streak", 0)), 0)
	save["stars"] = maxi(int(save.get("stars", 0)), 0)
	save["ships_done"] = maxi(int(save.get("ships_done", 0)), 0)
	save["next_sid"] = maxi(int(save.get("next_sid", 1)), 1)
	var album: Dictionary = {}
	var raw_album: Variant = save.get("album", {})
	if typeof(raw_album) == TYPE_DICTIONARY:
		for k in (raw_album as Dictionary):
			if HarborData.FISH.has(str(k)) and typeof(raw_album[k]) == TYPE_DICTIONARY:
				album[str(k)] = {"n": maxi(int((raw_album[k] as Dictionary).get("n", 1)), 1), "first": float((raw_album[k] as Dictionary).get("first", 0.0))}
	save["album"] = album
	var ms: Array = []
	if typeof(save.get("milestones", [])) == TYPE_ARRAY:
		for m in save.get("milestones", []):
			ms.append(int(m))
	save["milestones"] = ms
	var na: Dictionary = save.get("next_at", {}) if typeof(save.get("next_at", {})) == TYPE_DICTIONARY else {}
	save["next_at"] = {"0": float(na.get("0", 0.0)), "1": float(na.get("1", 0.0))}
	var clean: Array = []
	var arr: Array = save.get("ships", []) if typeof(save.get("ships", [])) == TYPE_ARRAY else []
	for s in arr:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = s
		var lines: Array = []
		for l in d.get("lines", []):
			if typeof(l) != TYPE_DICTIONARY:
				continue
			var ld: Dictionary = l
			if str(ld.get("item", "")) == HarborData.SMOKE_ITEM:
				lines.append({"item": HarborData.SMOKE_ITEM, "n": maxi(int(ld.get("n", 1)), 1), "got": maxi(int(ld.get("got", 0)), 0)})
			elif HarborData.FISH.has(str(ld.get("fish", ""))):
				lines.append({"fish": str(ld["fish"]), "n": maxi(int(ld.get("n", 1)), 1), "got": maxi(int(ld.get("got", 0)), 0)})
		if lines.is_empty():
			continue
		var ship := {"sid": int(d.get("sid", 0)), "slot": clampi(int(d.get("slot", 0)), 0, 1),
			"kind": int(d.get("kind", 0)) % HarborData.SHIP_KINDS.size(), "lines": lines}
		if str(d.get("special", "")) == "blacksmith":
			ship["special"] = "blacksmith"
			ship["kind"] = HarborData.SPECIAL_KIND
		clean.append(ship)
	save["ships"] = clean
	# --- P5 fields
	var bs := str(save.get("bait_sel", "worm"))
	save["bait_sel"] = bs if HarborData.BAITS.has(bs) else "worm"
	var rec: Dictionary = {}
	if typeof(save.get("records", {})) == TYPE_DICTIONARY:
		for k in (save.get("records", {}) as Dictionary):
			if HarborData.FISH.has(str(k)):
				rec[str(k)] = maxi(int((save.get("records", {}) as Dictionary)[k]), 0)
	save["records"] = rec
	var db: Dictionary = save.get("day_big", {}) if typeof(save.get("day_big", {})) == TYPE_DICTIONARY else {}
	save["day_big"] = {"day": str(db.get("day", "")), "fish": str(db.get("fish", "")), "size": maxi(int(db.get("size", 0)), 0)}
	var aq: Array = []
	if typeof(save.get("aquarium", [])) == TYPE_ARRAY:
		for f in save.get("aquarium", []):
			if HarborData.FISH.has(str(f)) and not aq.has(str(f)) and aq.size() < AQ_BAYS:
				aq.append(str(f))
	save["aquarium"] = aq
	var sm: Array = []
	if typeof(save.get("smoke", [])) == TYPE_ARRAY:
		for r in save.get("smoke", []):
			if (typeof(r) == TYPE_FLOAT or typeof(r) == TYPE_INT) and sm.size() < HarborData.SMOKE_RACKS:
				sm.append(float(r))
	save["smoke"] = sm
	var lp: Dictionary = save.get("lamp", {}) if typeof(save.get("lamp", {})) == TYPE_DICTIONARY else {}
	save["lamp"] = {"glass": bool(lp.get("glass", false)), "oil": bool(lp.get("oil", false))}
	var sp: Dictionary = save.get("special", {}) if typeof(save.get("special", {})) == TYPE_DICTIONARY else {}
	var bsm := str(sp.get("blacksmith", "none"))
	save["special"] = {"blacksmith": bsm if ["none", "open", "done"].has(bsm) else "none"}
	_save()


func _save() -> void:
	GameState.set_data("harbor", save)


func rod_level() -> int:
	return int(save.get("rod", 1))


func stars() -> int:
	return int(save.get("stars", 0))


func harbor_level() -> int:
	return HarborData.level_for_stars(stars())


func album_count() -> int:
	return (save["album"] as Dictionary).size()


func caught_count(fish: String) -> int:
	return int(((save["album"] as Dictionary).get(fish, {}) as Dictionary).get("n", 0))


func record_size(fish: String) -> int:
	return int((save["records"] as Dictionary).get(fish, 0))


func _slot_count() -> int:
	return 2 if harbor_level() >= 2 else 1


func ship_at(slot: int) -> Dictionary:
	for s in save["ships"]:
		if int((s as Dictionary)["slot"]) == slot:
			return s
	return {}


func fish_in_bag() -> Dictionary:
	var out: Dictionary = {}
	for id in HarborData.FISH_ORDER:
		var n := GameState.get_count(HarborData.item_id(id))
		if n > 0:
			out[id] = n
	return out


func daily() -> String:
	return HarborData.daily_fish(GameState.today_key())


func wanted() -> String:
	return HarborData.wanted_fish(GameState.today_key())


## Boat level from the boat feature's save ("boat" data), 0 when that feature does not exist yet.
func boat_level() -> int:
	var b: Variant = GameState.get_data("boat", null)
	if typeof(b) == TYPE_DICTIONARY:
		return maxi(int((b as Dictionary).get("level", 0)), 0)
	return 0


func is_night() -> bool:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("is_night"):
		return bool(dn.call("is_night"))
	return false


func lamp_lit() -> bool:
	return GameState.get_flag("lighthouse_lit")


# ================================================================ world helpers
func _gy(x: float, z: float) -> float:
	return GameState.ground_y(x, z)


func _w(v: Vector2, dy: float = 0.0) -> Vector3:
	return Vector3(v.x, _gy(v.x, v.y) + dy, v.y)


## Point of interest of the island-2 world builder ("fish_hall", "smokehouse"...), `default` when it does not publish one.
func _poi(poi_name: String, default: Vector2) -> Vector2:
	var w := GameState.get_world()
	if w == null:
		return default
	var src: Variant = null
	if w.has_method("get_poi"):
		src = w.call("get_poi", poi_name)
	if src == null and "poi" in w and typeof(w.get("poi")) == TYPE_DICTIONARY and (w.get("poi") as Dictionary).has(poi_name):
		src = (w.get("poi") as Dictionary)[poi_name]
	if src == null and w.get_script() != null:
		var cm: Dictionary = (w.get_script() as Script).get_script_constant_map()
		for key in ["POI", "POIS", "poi"]:
			if cm.has(key) and typeof(cm[key]) == TYPE_DICTIONARY and (cm[key] as Dictionary).has(poi_name):
				src = (cm[key] as Dictionary)[poi_name]
				break
	if typeof(src) == TYPE_DICTIONARY:
		var sd: Dictionary = src
		src = sd.get("pos", sd.get("center", Vector2(float(sd.get("x", default.x)), float(sd.get("z", default.y)))))
	if typeof(src) == TYPE_VECTOR2:
		return src
	if typeof(src) == TYPE_VECTOR3:
		return Vector2((src as Vector3).x, (src as Vector3).z)
	if typeof(src) == TYPE_ARRAY and (src as Array).size() >= 2:
		return Vector2(float(src[0]), float(src[1]))
	return default


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, yaw: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = vmat
	mi.position = pos
	mi.rotation.y = yaw
	parent.add_child(mi)
	return mi


func _make_ia(parent: Node3D, prompt: String, pos: Vector3, radius: float) -> Interactable:
	var ia := Interactable.new()
	ia.prompt = prompt
	ia.radius = radius
	ia.position = pos
	parent.add_child(ia)
	return ia


# ================================================================ build
func _build_piers() -> void:
	var specs: Array = [
		[HarborData.PIER_FISH_X, HarborData.PIER_FISH_Z0, HarborData.PIER_FISH_LEN, 2.8],
		[HarborData.PIER_BERTH_X, HarborData.PIER_BERTH_Z0, HarborData.PIER_BERTH_LEN, 4.0],
	]
	for s in specs:
		var root := Node3D.new()
		root.name = "Pier"
		root.position = Vector3(float(s[0]), HarborData.DECK_Y, float(s[1]))
		add_child(root)
		_mesh(root, HarborModel.pier(float(s[2]), float(s[3])), Vector3.ZERO)
		Props.add_box_collider(root, Vector3(float(s[3]), 0.2, float(s[2])), Vector3(0, -0.1, float(s[2]) * 0.5))


func _build_buildings() -> void:
	# order board hut
	var hut := Node3D.new()
	hut.name = "BoardHut"
	hut.position = _w(HarborData.BOARD_POS)
	add_child(hut)
	_mesh(hut, HarborModel.board_hut(), Vector3.ZERO)
	Props.add_box_collider(hut, Vector3(3.6, 3.0, 2.6), Vector3(0, 1.5, 0))
	var sg := SignBuilder.make_board("LİMAN İLANLARI", 3.4, 0.8, {"icon": "boat", "icon_bg": Color(1, 1, 1),
		"board": Color(0.2, 0.45, 0.75), "border": Color(0.98, 0.95, 0.88), "text": Color(1, 1, 1), "font_size": 80})
	sg.position = Vector3(0, 4.3, 1.5)
	hut.add_child(sg)
	var ia := _make_ia(hut, "Liman İlanları", Vector3(0.9, 1.0, 3.4), 3.0)
	ia.interacted.connect(func(_p: Node) -> void: open_orders())
	# lighthouse
	var lh := Node3D.new()
	lh.name = "Lighthouse"
	lh.position = _w(HarborData.LIGHTHOUSE_POS)
	add_child(lh)
	_mesh(lh, HarborModel.lighthouse(), Vector3.ZERO)
	Props.add_cylinder_collider(lh, 1.9, 6.0, Vector3(0, 3.0, 0))
	var top := HarborModel.lighthouse_top_y()
	_lamp_mat = Props.mat_emissive(Color(1.0, 0.9, 0.5), 0.0)
	_lamp = MeshInstance3D.new()
	_lamp.mesh = HarborModel.lamp_ball()
	_lamp.material_override = _lamp_mat
	_lamp.position = Vector3(0, top + 0.85, 0)
	lh.add_child(_lamp)
	_beam = MeshInstance3D.new()
	_beam.mesh = HarborModel.beam()
	var bm := Props.mat_unshaded(Color(0.32, 0.29, 0.14, 1.0))
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam.material_override = bm
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.set_meta("qvis_skip", true)
	_beam.visible = false
	var pivot := Node3D.new()
	pivot.name = "BeamPivot"
	pivot.position = Vector3(0, top + 0.85, 0)
	lh.add_child(pivot)
	_beam.position = Vector3(0, 0, 8.0)
	_beam.rotation.x = deg_to_rad(90.0)
	pivot.add_child(_beam)
	var lsg := SignBuilder.make_post_sign("ALBÜM", 1.7, 0.55, 1.5, {"icon": "star", "icon_bg": Color(1, 1, 1),
		"board": Color(0.2, 0.45, 0.75), "border": Color(0.98, 0.95, 0.88), "text": Color(1, 1, 1)})
	lsg.position = Vector3(2.0, 0, 3.2)
	lh.add_child(lsg)
	var lia := _make_ia(lh, "Balık Albümü", Vector3(0, 1.0, 2.6), 3.2)
	lia.interacted.connect(func(_p: Node) -> void: open_album())
	var lamp_ia := _make_ia(lh, "Fener lambası", Vector3(-1.8, 1.0, 2.2), 2.6)
	lamp_ia.interacted.connect(func(_p: Node) -> void: open_lamp())


## Balık Hali: market with the seller, counter display, wanted-fish signs, aquarium wall.
func _build_fish_hall() -> void:
	var hp := hall_pos
	var corners: Array = [Vector2(-6, -3.5), Vector2(6, -3.5), Vector2(-6, 3.5), Vector2(6, 3.5), Vector2(0, 0)]
	var y := -100.0
	for c in corners:
		y = maxf(y, _gy(hp.x + float((c as Vector2).x), hp.y + float((c as Vector2).y)))
	_hall_y = y + 0.05
	_hall = Node3D.new()
	_hall.name = "FishHall"
	_hall.position = Vector3(hp.x, _hall_y, hp.y)
	add_child(_hall)
	_mesh(_hall, HarborModel.fish_hall(), Vector3.ZERO)
	# floor + walls + counter colliders (front is open)
	Props.add_box_collider(_hall, Vector3(12.6, 0.3, 7.6), Vector3(0, -0.05, 0))
	Props.add_box_collider(_hall, Vector3(12.0, 3.4, 0.4), Vector3(0, 1.85, -3.35))
	Props.add_box_collider(_hall, Vector3(0.4, 3.4, 7.0), Vector3(-5.85, 1.85, 0))
	Props.add_box_collider(_hall, Vector3(0.4, 3.4, 7.0), Vector3(5.85, 1.85, 0))
	Props.add_box_collider(_hall, Vector3(6.4, 1.2, 1.3), Vector3(0, 0.7, 0.7))
	Props.add_box_collider(_hall, Vector3(1.0, 1.2, 1.0), Vector3(-5.0, 0.7, 2.2))
	Props.add_box_collider(_hall, Vector3(1.0, 1.2, 1.0), Vector3(5.0, 0.7, 2.0))
	var sg := SignBuilder.make_board("BALIK HALİ", 4.4, 0.95, {"icon": "fish_levrek", "icon_bg": Color(1, 1, 1),
		"board": Color(0.95, 0.5, 0.2), "border": Color(0.98, 0.95, 0.88), "text": Color(1, 1, 1), "font_size": 84})
	sg.position = Vector3(0, 4.35, 4.1)
	_hall.add_child(sg)
	# seller: Balıkçı Hasan behind the counter
	var vis := Node3D.new()
	vis.name = "Hasan"
	vis.position = Vector3(0.6, 0.12, -0.45)
	_hall.add_child(vis)
	_vendor_parts = VillagerModel.build(vis, {"skin": Color(0.9, 0.68, 0.5), "hair": Color(0.9, 0.9, 0.92), "hair_style": "short",
		"shirt": Color(0.25, 0.55, 0.85), "pants": Color(0.25, 0.3, 0.45), "hat": "cap", "hat_col": Color(0.95, 0.85, 0.2),
		"mustache": true, "apron": Color(0.95, 0.95, 0.95), "bw": 1.15})
	var mia := _make_ia(_hall, "Balıkçı Hasan: Balık Pazarı", Vector3(0, 1.0, 2.5), 3.0)
	mia.interacted.connect(func(_p: Node) -> void: open_market())
	# counter display: the 4 species you caught most
	_display_mi = MeshInstance3D.new()
	_display_mi.material_override = vmat
	_display_mi.position = Vector3(-1.5, 1.23, 0.75)
	_hall.add_child(_display_mi)
	# demand signs on the beam: daily x2 (right) and wanted x1.5 (left)
	_demand_daily = _demand_sign(Vector3(2.6, 2.55, 1.3), "Günün balığı", "x2", Color(1.0, 0.78, 0.2))
	_demand_wanted = _demand_sign(Vector3(-2.6, 2.55, 1.3), "Aranan balık", "x1,5", Color(0.4, 0.9, 0.55))
	# aquarium: interactable in front of the glass wall
	var aia := _make_ia(_hall, "Akvaryum", Vector3(-3.0, 1.0, -1.8), 2.8)
	aia.interacted.connect(func(_p: Node) -> void: open_aquarium())
	_sync_aquarium()
	_refresh_hall_display()


func _demand_sign(pos: Vector3, title: String, mult: String, col: Color) -> Sprite3D:
	var root := Node3D.new()
	root.position = pos
	_hall.add_child(root)
	Props.add_box(root, Vector3(1.5, 1.45, 0.08), Props.mat(col.darkened(0.35)), Vector3(0, 0, -0.06))
	Props.add_box(root, Vector3(1.38, 1.33, 0.06), Props.mat(Color(1, 0.97, 0.88)), Vector3(0, 0, -0.02))
	var sp := Sprite3D.new()
	sp.pixel_size = 0.0085
	sp.shaded = false
	sp.position = Vector3(0, 0.1, 0.03)
	root.add_child(sp)
	var l1 := Label3D.new()
	l1.text = title
	l1.font_size = 34
	l1.pixel_size = 0.0075
	l1.modulate = Color(0.25, 0.2, 0.15)
	l1.outline_size = 0
	l1.position = Vector3(0, 0.54, 0.04)
	root.add_child(l1)
	var l2 := Label3D.new()
	l2.text = mult
	l2.font_size = 72
	l2.pixel_size = 0.0075
	l2.modulate = col.darkened(0.15)
	l2.outline_size = 8
	l2.outline_modulate = Color.WHITE
	l2.position = Vector3(0.42, -0.42, 0.04)
	root.add_child(l2)
	return sp


func _refresh_hall_display() -> void:
	if _hall == null:
		return
	_day_shown = GameState.today_key()
	var album: Dictionary = save["album"]
	var ids: Array = album.keys()
	ids.sort_custom(func(a: Variant, b: Variant) -> bool:
		var na := int((album[a] as Dictionary)["n"])
		var nb := int((album[b] as Dictionary)["n"])
		return na > nb if na != nb else str(a) < str(b))
	var show: Array = []
	for f in ids:
		if show.size() < 4:
			show.append(str(f))
	for f in ["hamsi", "levrek", "cipura", "sardalya"]:
		if show.size() < 4 and not show.has(f):
			show.append(f)
	var cols: Array = []
	for f in show:
		cols.append([(HarborData.FISH[f] as Dictionary)["c1"], (HarborData.FISH[f] as Dictionary)["c2"]])
	_display_mi.mesh = HarborModel.fish_row(cols, 0.78)
	_demand_daily.texture = Icons.tex("fish_" + daily())
	_demand_wanted.texture = Icons.tex("fish_" + wanted())


func _build_smokehouse() -> void:
	var sp := smoke_pos
	_smoke_root = Node3D.new()
	_smoke_root.name = "Smokehouse"
	var y := maxf(_gy(sp.x, sp.y), _gy(sp.x + 2, sp.y + 2)) + 0.02
	_smoke_root.position = Vector3(sp.x, y, sp.y)
	add_child(_smoke_root)
	_mesh(_smoke_root, HarborModel.smokehouse(), Vector3.ZERO)
	Props.add_box_collider(_smoke_root, Vector3(3.4, 3.0, 3.0), Vector3(0, 1.5, 0))
	var sg := SignBuilder.make_board("TÜTSÜHANE", 3.0, 0.7, {"icon": "fish_levrek", "icon_bg": Color(1, 1, 1),
		"board": Color(0.75, 0.38, 0.28), "border": Color(0.98, 0.95, 0.88), "text": Color(1, 1, 1), "font_size": 80})
	sg.position = Vector3(0, 3.0, 1.9)
	_smoke_root.add_child(sg)
	var ia := _make_ia(_smoke_root, "Tütsühane", Vector3(0, 1.0, 2.6), 3.0)
	ia.interacted.connect(func(_p: Node) -> void: open_smokehouse())
	var pm := Props.mat_unshaded(Color(0.75, 0.75, 0.78, 0.55))
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = HarborModel.smoke_puff()
		mi.material_override = pm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("qvis_skip", true)
		mi.position = Vector3(0.9, 4.7, -0.6)
		mi.visible = false
		_smoke_root.add_child(mi)
		_puffs.append(mi)


func _build_spots() -> void:
	for i in HarborData.SPOTS.size():
		var sp: Dictionary = HarborData.SPOTS[i]
		var p: Vector2 = sp["pos"]
		var on_pier := str(sp["zone"]) == "pier"
		var y := HarborData.DECK_Y if on_pier else _gy(p.x, p.y)
		var d: Vector2 = sp["dir"]
		var node := Node3D.new()
		node.name = "Spot_" + str(sp["id"])
		node.position = Vector3(p.x, y, p.y)
		add_child(node)
		var board := SignBuilder.make_post_sign("BALIK", 1.5, 0.5, 1.15, {"icon": "fish_hamsi", "icon_bg": Color(1, 1, 1),
			"board": Color(0.25, 0.6, 0.85), "border": Color(0.98, 0.95, 0.88), "text": Color(1, 1, 1)})
		board.position = Vector3(-d.y * 1.1 - d.x * 0.2, 0, d.x * 1.1 - d.y * 0.2)
		board.rotation.y = atan2(d.x, d.y)
		node.add_child(board)
		var ia := _make_ia(node, "Balık tut", Vector3(0, 1.0, 0), 2.2)
		var idx := i
		ia.interacted.connect(func(_pl: Node) -> void: start_fishing(idx))
		_spot_ias.append(ia)


## A rowboat moored past the fishing pier: deep-sea fishing (needs boat level 2).
func _build_deep_boat() -> void:
	var bp := HarborData.DEEP_BOAT_POS
	_deep_boat = Node3D.new()
	_deep_boat.name = "DeepBoat"
	_deep_boat.position = Vector3(bp.x, WATER_Y + 0.05, bp.y)
	add_child(_deep_boat)
	_mesh(_deep_boat, HarborModel.rowboat(), Vector3.ZERO)
	Props.add_box_collider(_deep_boat, Vector3(1.8, 0.4, 3.6), Vector3(0, 0.1, -0.2))
	var board := SignBuilder.make_post_sign("AÇIK DENİZ", 1.9, 0.55, 1.2, {"icon": "boat", "icon_bg": Color(1, 1, 1),
		"board": Color(0.15, 0.35, 0.65), "border": Color(0.98, 0.95, 0.88), "text": Color(1, 1, 1)})
	board.position = Vector3(HarborData.PIER_FISH_X + 1.8 - bp.x, HarborData.DECK_Y - (WATER_Y + 0.05), HarborData.PIER_FISH_Z0 + HarborData.PIER_FISH_LEN - 1.0 - bp.y)
	_deep_boat.add_child(board)
	_deep_ia = _make_ia(self, "Açık denize çık", Vector3(HarborData.PIER_FISH_X, HarborData.DECK_Y + 1.0, HarborData.PIER_FISH_Z0 + HarborData.PIER_FISH_LEN - 2.8), 2.2)
	_deep_ia.interacted.connect(func(_p: Node) -> void: start_deep())


func _build_fishing_gear() -> void:
	_bobber = Node3D.new()
	_bobber.name = "Bobber"
	_bobber.visible = false
	add_child(_bobber)
	_mesh(_bobber, HarborModel.bobber(), Vector3.ZERO)
	var rm := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.35
	tm.outer_radius = 0.42
	tm.rings = 12
	tm.ring_segments = 4
	rm.mesh = tm
	rm.material_override = Props.mat_unshaded(Color(1, 1, 1, 0.8))
	rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rm.position.y = -0.05
	rm.visible = false
	_bobber.add_child(rm)
	_ripple = rm
	_bang = Label3D.new()
	_bang.text = "!"
	_bang.font_size = 160
	_bang.pixel_size = 0.006
	_bang.modulate = Color(1, 0.25, 0.2)
	_bang.outline_size = 24
	_bang.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bang.no_depth_test = true
	_bang.position = Vector3(0, 1.1, 0)
	_bang.visible = false
	_bobber.add_child(_bang)
	_line = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.012
	cyl.bottom_radius = 0.012
	cyl.height = 1.0
	cyl.radial_segments = 3
	cyl.rings = 1
	_line.mesh = cyl
	_line.material_override = Props.mat_unshaded(Color(0.95, 0.95, 0.9))
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.top_level = true
	_line.visible = false
	add_child(_line)
	_rod = MeshInstance3D.new()
	_rod.name = "HeldRod"
	_rod.mesh = HarborModel.rod()
	_rod.material_override = vmat
	_rod.visible = false
	add_child(_rod)


func _build_decor() -> void:
	var lv := harbor_level()
	if _decor_root != null and is_instance_valid(_decor_root):
		_decor_root.queue_free()
	_decor_level = lv
	_decor_root = Node3D.new()
	_decor_root.name = "Decor"
	add_child(_decor_root)
	# crates / barrels on the quay (always)
	for p in [Vector2(-32.0, 52.5), Vector2(-17.0, 53.0), Vector2(-42.0, 53.0)]:
		_mesh(_decor_root, HarborModel.quay_clutter(), _w(p), p.x * 0.3)
	if lv >= 2:
		var a := Vector3(-38.0, HarborData.DECK_Y + 3.2, 52.0)
		var b := Vector3(-22.0, HarborData.DECK_Y + 3.2, 52.0)
		var hp1 := Node3D.new()
		_decor_root.add_child(hp1)
		for px in [-38.0, -30.0, -22.0, -14.0]:
			Props.add_box(_decor_root, Vector3(0.14, 3.4, 0.14), Props.mat(Color(0.5, 0.33, 0.2)), Vector3(px, HarborData.DECK_Y + 1.6, 52.0))
		_mesh(_decor_root, HarborModel.bunting(a, b, 14), Vector3.ZERO)
		_mesh(_decor_root, HarborModel.bunting(b, Vector3(-14.0, HarborData.DECK_Y + 3.2, 52.0), 8), Vector3.ZERO)
	if lv >= 3:
		var mast := Node3D.new()
		mast.position = Vector3(HarborData.PIER_BERTH_X, HarborData.DECK_Y, HarborData.PIER_BERTH_Z0 + HarborData.PIER_BERTH_LEN - 1.2)
		_decor_root.add_child(mast)
		_mesh(mast, HarborModel.flag_mast(), Vector3.ZERO)


# ================================================================ albums + catching
## Adds a caught fish: inventory, album, counters, records, events.
## Returns {new, price, daily, wanted, size, record}. `size` < 0 = random length.
func add_catch(fish: String, zone: String = "pier", size: int = -1, bait: String = "worm") -> Dictionary:
	var album: Dictionary = save["album"]
	var is_new := not album.has(fish)
	if is_new:
		album[fish] = {"n": 1, "first": GameState.now()}
	else:
		album[fish]["n"] = int(album[fish]["n"]) + 1
	if size < 0:
		size = HarborData.roll_size(fish, session.rng if session != null else RandomNumberGenerator.new())
	var records: Dictionary = save["records"]
	var is_record := size > int(records.get(fish, 0))
	if is_record:
		records[fish] = size
	var big: Dictionary = save["day_big"]
	var today := GameState.today_key()
	if str(big["day"]) != today or size > int(big["size"]):
		save["day_big"] = {"day": today, "fish": fish, "size": size}
	save["caught"] = int(save["caught"]) + 1
	GameState.add_item(HarborData.item_id(fish), 1)
	_save()
	GameState.emit_event("fish_catch", {"fish": fish, "bait": bait, "new": is_new, "rarity": HarborData.rarity(fish), "zone": zone, "size": size, "night": is_night()})
	if is_new:
		GameState.emit_event("album_new", {"fish": fish})
	if is_record and not is_new:
		GameState.emit_event("fish_record", {"fish": fish, "size": size})
	if zone == "deep":
		GameState.emit_event("deep_fish", {"fish": fish})
	if _hall != null and is_new:
		_refresh_hall_display()
	return {"new": is_new, "price": HarborData.sell_price(fish, today), "daily": fish == daily(), "wanted": fish == wanted(),
		"size": size, "record": is_record}


func milestone_state(i: int) -> String:
	var need := int((HarborData.MILESTONES[i] as Array)[0])
	if (save["milestones"] as Array).has(need):
		return "claimed"
	return "ready" if album_count() >= need else "locked"


func claim_milestone(i: int) -> bool:
	if i < 0 or i >= HarborData.MILESTONES.size() or milestone_state(i) != "ready":
		return false
	var need := int((HarborData.MILESTONES[i] as Array)[0])
	var coins := int((HarborData.MILESTONES[i] as Array)[1])
	(save["milestones"] as Array).append(need)
	GameState.add_coins(coins, "album")
	_save()
	GameState.emit_event("album_reward", {"n": need, "coins": coins})
	UI.celebrate("Albüm Ödülü!", "%d farklı balık: +%d altın" % [need, coins], "star")
	return true


# ================================================================ market
func sell_fish(fish: String, n: int = 1) -> int:
	var have := GameState.get_count(HarborData.item_id(fish))
	n = mini(n, have)
	if n <= 0:
		return 0
	var price := HarborData.sell_price(fish, GameState.today_key())
	GameState.remove_item(HarborData.item_id(fish), n)
	var total := price * n
	GameState.add_coins(total, "fish")
	GameState.emit_event("fish_sell", {"fish": fish, "count": n, "coins": total})
	GameState.emit_event("sell", {"crop": HarborData.item_id(fish), "count": n, "coins": total})
	Sfx.play("coin")
	return total


func sell_smoked(n: int = -1) -> int:
	var have := GameState.get_count(HarborData.SMOKE_ITEM)
	n = have if n < 0 else mini(n, have)
	if n <= 0:
		return 0
	GameState.remove_item(HarborData.SMOKE_ITEM, n)
	var total := HarborData.SMOKE_PRICE * n
	GameState.add_coins(total, "fish")
	GameState.emit_event("sell", {"crop": HarborData.SMOKE_ITEM, "count": n, "coins": total})
	Sfx.play("coin")
	return total


func sell_all() -> int:
	var total := 0
	var cnt := 0
	var flying: Array = []
	for f in fish_in_bag():
		var n := GameState.get_count(HarborData.item_id(str(f)))
		var c := sell_fish(str(f), n)
		total += c
		cnt += n
		flying.append(str(f))
	var sm := GameState.get_count(HarborData.SMOKE_ITEM)
	if sm > 0:
		total += sell_smoked(sm)
		cnt += sm
	if total > 0:
		UI.toast("%d balık satıldı: +%d altın" % [cnt, total], Color(1.0, 0.9, 0.4))
		_fly_to_box(flying)
	return total


## Sold fish hop one by one into the crate on the counter (cosmetic, max 6).
func _fly_to_box(fish_ids: Array) -> void:
	if _hall == null or not is_inside_tree():
		return
	var pl := GameState.get_player()
	if pl == null:
		return
	var from := pl.global_position + Vector3(0, 1.2, 0)
	var to := _hall.global_position + Vector3(1.8, 1.5, 0.75)
	var n := mini(fish_ids.size(), 6)
	for i in n:
		var s := Sprite3D.new()
		s.texture = Icons.tex("fish_" + str(fish_ids[i]))
		s.pixel_size = 0.008
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.shaded = false
		s.no_depth_test = true
		s.position = from
		s.visible = false
		add_child(s)
		var tw := s.create_tween()
		tw.tween_interval(0.12 * i)
		tw.tween_callback(func() -> void: s.visible = true)
		tw.tween_method(func(t: float) -> void:
			s.position = from.lerp(to, t) + Vector3(0, sin(t * PI) * 1.6, 0), 0.0, 1.0, 0.55)
		tw.tween_callback(s.queue_free)


func upgrade_rod() -> bool:
	var lv := rod_level()
	if lv >= HarborData.max_rod():
		return false
	var price := int(HarborData.rod_info(lv + 1)["price"])
	if not GameState.spend_coins(price, "rod"):
		UI.toast("Yetersiz altın!", Color(1.0, 0.5, 0.4))
		return false
	save["rod"] = lv + 1
	_save()
	GameState.emit_event("rod_upgrade", {"level": lv + 1})
	UI.celebrate("Yeni Olta!", "%s: balıklar daha çabuk gelir" % HarborData.rod_info(lv + 1)["name"], "fish_levrek")
	return true


func buy_bait(b: String) -> bool:
	if not HarborData.BAITS.has(b) or int(HarborData.BAITS[b]["pack"]) <= 0:
		return false
	var info: Dictionary = HarborData.BAITS[b]
	if not GameState.spend_coins(int(info["pack_price"]), "bait"):
		UI.toast("Yetersiz altın!", Color(1.0, 0.5, 0.4))
		return false
	GameState.add_item(str(info["item"]), int(info["pack"]))
	GameState.emit_event("buy", {"item": str(info["item"]), "price": int(info["pack_price"])})
	UI.toast("%d %s yemi aldın!" % [int(info["pack"]), str(info["name"])], Color(1.0, 0.9, 0.6))
	return true


func bait_count(b: String) -> int:
	if b == "worm":
		return -1
	return GameState.get_count(HarborData.bait_item(b))


func bait_ready(b: String) -> bool:
	return b == "worm" or bait_count(b) > 0


## The bait that will really be used (selected one if you still have it, otherwise the free worm).
func bait_in_use() -> String:
	var sel := str(save["bait_sel"])
	return sel if bait_ready(sel) else "worm"


func cycle_bait() -> String:
	var order: Array = HarborData.BAIT_ORDER
	var i := order.find(bait_in_use())
	for k in order.size():
		var nb := str(order[(i + 1 + k) % order.size()])
		if bait_ready(nb):
			save["bait_sel"] = nb
			_save()
			return nb
	return "worm"


func buy_lamp_glass() -> bool:
	var lamp: Dictionary = save["lamp"]
	if bool(lamp["glass"]) or lamp_lit():
		return false
	if not GameState.spend_coins(HarborData.LAMP_GLASS_PRICE, "lamp"):
		UI.toast("Yetersiz altın!", Color(1.0, 0.5, 0.4))
		return false
	lamp["glass"] = true
	_save()
	UI.toast("Fener camını aldın! Şimdi lamba yağı lazım.", Color(0.7, 0.95, 1.0))
	return true


func market_items() -> Array:
	var items: Array = []
	var dk := GameState.today_key()
	var df := daily()
	var wf := wanted()
	items.append({"id": "info_daily", "name": "Günün balığı: %s" % HarborData.fish_name(df),
		"desc": "Bugün 2 kat altın! (%d altın)" % HarborData.sell_price(df, dk), "price": 0, "color": Color(1.0, 0.75, 0.2),
		"icon": "fish_" + df, "disabled": true, "badge": "x2"})
	items.append({"id": "info_wanted", "name": "Aranan balık: %s" % HarborData.fish_name(wf),
		"desc": "1,5 kat altın! (%d altın)" % HarborData.sell_price(wf, dk), "price": 0, "color": Color(0.4, 0.85, 0.55),
		"icon": "fish_" + wf, "disabled": true, "badge": "x1,5"})
	var lv := rod_level()
	if lv < HarborData.max_rod():
		var up := int(HarborData.rod_info(lv + 1)["price"])
		items.append({"id": "rod_up", "name": HarborData.rod_info(lv + 1)["name"], "desc": "Balık daha çabuk gelir, nadir balık şansı artar",
			"price": up, "color": Color(0.95, 0.55, 0.2), "button": "Yükselt", "upgrade": true, "icon": "upgrade", "badge": "Olta %d" % lv,
			"disabled": not GameState.can_afford(up)})
	else:
		items.append({"id": "info_rod", "name": "Olta en iyi seviyede", "desc": "Harikasın!", "price": 0, "color": Color(0.7, 0.7, 0.7),
			"icon": "upgrade", "disabled": true, "badge": "Olta %d" % lv})
	for b in ["bread", "shrimp"]:
		var bi: Dictionary = HarborData.BAITS[b]
		var pp := int(bi["pack_price"])
		items.append({"id": "bait_" + b, "name": "%s yemi (%d)" % [bi["name"], int(bi["pack"])],
			"desc": "Balık çabuk gelir" if b == "bread" else "Nadir balık şansı 2 kat", "price": pp,
			"color": Color(0.95, 0.75, 0.35), "button": "Al", "icon": str(bi["icon"]), "badge": "Sende %d" % bait_count(b),
			"disabled": not GameState.can_afford(pp)})
	var lamp: Dictionary = save["lamp"]
	if not lamp_lit() and not bool(lamp["glass"]):
		items.append({"id": "lamp_glass", "name": "Fener camı", "desc": "Deniz fenerinin lambası için", "price": HarborData.LAMP_GLASS_PRICE,
			"color": Color(0.6, 0.85, 1.0), "button": "Al", "icon": "star", "disabled": not GameState.can_afford(HarborData.LAMP_GLASS_PRICE)})
	var bag := fish_in_bag()
	var total := 0
	for f in HarborData.FISH_ORDER:
		if not bag.has(f):
			continue
		var p := HarborData.sell_price(f, dk)
		total += p * int(bag[f])
		items.append({"id": "sell1_" + f, "name": HarborData.fish_name(f), "desc": "Tanesi %d altın" % p, "price": 0,
			"color": HarborData.rarity_color(HarborData.rarity(f)), "button": "Sat", "icon": "fish_" + f, "badge": "x%d" % int(bag[f]),
			"button_icon": "coin"})
	var sm := GameState.get_count(HarborData.SMOKE_ITEM)
	if sm > 0:
		total += HarborData.SMOKE_PRICE * sm
		items.append({"id": "sell_smoked", "name": "Füme Balık", "desc": "Tanesi %d altın" % HarborData.SMOKE_PRICE, "price": 0,
			"color": Color(0.85, 0.5, 0.2), "button": "Hepsini sat", "icon": "fish_levrek", "badge": "x%d" % sm, "button_icon": "coin"})
	if bag.is_empty() and sm <= 0:
		items.append({"id": "info_none", "name": "Henüz balığın yok", "desc": "İskeleye git, olta at!", "price": 0, "color": Color(0.6, 0.8, 0.95),
			"icon": "fish_hamsi", "disabled": true})
	else:
		items.append({"id": "sell_all", "name": "Hepsini sat", "desc": "Toplam %d altın" % total, "price": 0, "color": Color(1.0, 0.85, 0.3),
			"button": "Hepsini sat", "icon": "coin", "badge": str(total)})
	return items


func open_market() -> void:
	if _hall != null and _day_shown != GameState.today_key():
		_refresh_hall_display()
	UI.open_shop("Balık Pazarı", market_items(), _on_market_select)


func _on_market_select(id: String) -> void:
	if id == "rod_up":
		upgrade_rod()
	elif id == "sell_all":
		sell_all()
	elif id == "sell_smoked":
		var c := sell_smoked()
		if c > 0:
			UI.toast("+%d altın" % c, Color(1.0, 0.9, 0.4))
	elif id == "lamp_glass":
		buy_lamp_glass()
	elif id.begins_with("bait_"):
		buy_bait(id.substr(5))
	elif id.begins_with("sell1_"):
		var f := id.substr(6)
		var c2 := sell_fish(f, 1)
		if c2 > 0:
			UI.toast("+%d altın" % c2, Color(1.0, 0.9, 0.4))
	UI.refresh_panel(market_items())


# ================================================================ album UI
func album_items() -> Array:
	var items: Array = []
	for i in HarborData.MILESTONES.size():
		var need := int((HarborData.MILESTONES[i] as Array)[0])
		var coins := int((HarborData.MILESTONES[i] as Array)[1])
		var st := milestone_state(i)
		items.append({"id": "ms_%d" % i, "name": "%d farklı balık" % need, "desc": "Ödül: %d altın" % coins, "price": 0,
			"color": Color(1.0, 0.8, 0.2), "icon": "trophy", "badge": "Tamam" if st == "claimed" else "%d/%d" % [mini(album_count(), need), need],
			"button": "Tamamlandı" if st == "claimed" else "Al", "disabled": st != "ready", "locked": false})
	var album: Dictionary = save["album"]
	for f in HarborData.FISH_ORDER:
		var info: Dictionary = HarborData.FISH[f]
		if album.has(f):
			var rec := record_size(f)
			items.append({"id": "fish_" + f, "name": str(info["name"]),
				"desc": "%s · %d altın%s" % [HarborData.stars_text(int(info["rarity"])), HarborData.sell_price(f, GameState.today_key()), (" · rekor %d cm" % rec) if rec > 0 else ""],
				"price": 0, "color": HarborData.rarity_color(int(info["rarity"])), "icon": "fish_" + f, "disabled": true, "badge": "x%d" % caught_count(f)})
		else:
			items.append({"id": "unk_" + f, "name": "???", "desc": "Yer: %s" % HarborData.where_text(f), "price": 0, "color": Color(0.55, 0.6, 0.7),
				"icon": "fishsil_" + f, "disabled": true})
	return items


func open_album() -> void:
	UI.open_shop("Balık Albümü (%d/%d)" % [album_count(), HarborData.FISH_ORDER.size()], album_items(), _on_album_select)


func _on_album_select(id: String) -> void:
	if id.begins_with("ms_"):
		claim_milestone(int(id.substr(3)))
	UI.refresh_panel(album_items())


# ================================================================ aquarium (fish hall)
func aquarium() -> Array:
	return save["aquarium"]


func aquarium_add(fish: String) -> bool:
	var aq: Array = save["aquarium"]
	if aq.size() >= AQ_BAYS or aq.has(fish) or not HarborData.FISH.has(fish):
		return false
	if GameState.get_count(HarborData.item_id(fish)) <= 0:
		return false
	GameState.remove_item(HarborData.item_id(fish), 1)
	aq.append(fish)
	_save()
	_sync_aquarium()
	GameState.emit_event("aquarium_add", {"fish": fish})
	return true


func aquarium_remove(fish: String) -> bool:
	var aq: Array = save["aquarium"]
	if not aq.has(fish):
		return false
	aq.erase(fish)
	GameState.add_item(HarborData.item_id(fish), 1)
	_save()
	_sync_aquarium()
	return true


func _sync_aquarium() -> void:
	for e in _aq_nodes:
		if is_instance_valid(e["node"]):
			(e["node"] as Node).queue_free()
	_aq_nodes.clear()
	if _hall == null:
		return
	var aq: Array = save["aquarium"]
	for i in aq.size():
		var info: Dictionary = HarborData.FISH[str(aq[i])]
		var big := 0.55 + 0.1 * float(int(info["rarity"]))
		var mi := MeshInstance3D.new()
		mi.mesh = HarborModel.fish_mesh(info["c1"], info["c2"], big)
		mi.material_override = vmat
		var bx := -4.5 + i * 1.8
		mi.position = Vector3(bx, 1.5, -2.95)
		_hall.add_child(mi)
		_aq_nodes.append({"node": mi, "bay_x": bx, "phase": float(i) * 1.7})


func aquarium_items() -> Array:
	var items: Array = []
	var aq: Array = save["aquarium"]
	items.append({"id": "info_aq", "name": "Akvaryum", "desc": "Her türden 1 balık bırak, yüzerken izle", "price": 0,
		"color": Color(0.4, 0.8, 0.95), "icon": "fish_levrek", "disabled": true, "badge": "%d/%d" % [aq.size(), AQ_BAYS]})
	for f in aq:
		items.append({"id": "aqr_" + str(f), "name": HarborData.fish_name(str(f)), "desc": "Akvaryumda yüzüyor", "price": 0,
			"color": HarborData.rarity_color(HarborData.rarity(str(f))), "button": "Geri al", "icon": "fish_" + str(f)})
	var bag := fish_in_bag()
	for f in HarborData.FISH_ORDER:
		if bag.has(f) and not aq.has(f):
			items.append({"id": "aqa_" + f, "name": HarborData.fish_name(f), "desc": "Akvaryuma bırak", "price": 0,
				"color": HarborData.rarity_color(HarborData.rarity(f)), "button": "Bırak", "icon": "fish_" + f, "badge": "x%d" % int(bag[f]),
				"disabled": aq.size() >= AQ_BAYS})
	if aq.is_empty() and bag.is_empty():
		items.append({"id": "info_aq_none", "name": "Önce balık tut!", "desc": "İskeleden balık getir", "price": 0,
			"color": Color(0.6, 0.8, 0.95), "icon": "fish_hamsi", "disabled": true})
	return items


func open_aquarium() -> void:
	UI.open_shop("Akvaryum", aquarium_items(), _on_aquarium_select)


func _on_aquarium_select(id: String) -> void:
	if id.begins_with("aqr_"):
		aquarium_remove(id.substr(4))
	elif id.begins_with("aqa_"):
		if aquarium_add(id.substr(4)):
			Sfx.play("splash")
	UI.refresh_panel(aquarium_items())


# ================================================================ smokehouse
## One entry per rack: {state: "empty"|"cooking"|"ready", left: seconds}.
func smoke_racks() -> Array:
	var out: Array = []
	var now := GameState.now()
	var arr: Array = save.get("smoke", [])
	for i in HarborData.SMOKE_RACKS:
		if i >= arr.size():
			out.append({"state": "empty", "left": 0.0})
			continue
		var left := float(arr[i]) - now
		# clock moved back? never wait longer than one smoking time
		left = minf(left, HarborData.SMOKE_TIME)
		out.append({"state": "ready" if left <= 0.0 else "cooking", "left": maxf(left, 0.0)})
	return out


func smoke_cooking() -> bool:
	for r in smoke_racks():
		if str((r as Dictionary)["state"]) != "empty":
			return true
	return false


func smoke_fish_have() -> int:
	var n := 0
	for f in HarborData.SMOKE_FISH:
		n += GameState.get_count(HarborData.item_id(str(f)))
	return n


func start_smoke() -> bool:
	var arr: Array = save.get("smoke", [])
	if arr.size() >= HarborData.SMOKE_RACKS:
		UI.toast("Raflar dolu! Önce füme balıkları al.", Color(1.0, 0.85, 0.4))
		return false
	if smoke_fish_have() < HarborData.SMOKE_NEED:
		UI.toast("3 hamsi, sardalya ya da istavrit lazım!", Color(1.0, 0.85, 0.4))
		return false
	var need := HarborData.SMOKE_NEED
	while need > 0:
		var best := ""
		var best_n := 0
		for f in HarborData.SMOKE_FISH:
			var c := GameState.get_count(HarborData.item_id(str(f)))
			if c > best_n:
				best_n = c
				best = str(f)
		GameState.remove_item(HarborData.item_id(best), 1)
		need -= 1
	arr.append(GameState.now() + HarborData.SMOKE_TIME)
	_save()
	GameState.emit_event("smoke_start", {})
	Sfx.play("harvest")
	return true


## Takes every ready rack. Returns how many smoked fish you got.
func collect_smoke() -> int:
	var now := GameState.now()
	var arr: Array = save.get("smoke", [])
	var keep: Array = []
	var got := 0
	for r in arr:
		if minf(float(r), now + HarborData.SMOKE_TIME) <= now:
			got += 1
		else:
			keep.append(r)
	if got <= 0:
		return 0
	save["smoke"] = keep
	GameState.add_item(HarborData.SMOKE_ITEM, got)
	_save()
	GameState.emit_event("smoke_done", {"count": got})
	Sfx.play("harvest")
	UI.celebrate("Füme Balık Hazır!", "+%d füme balık (tanesi %d altın)" % [got, HarborData.SMOKE_PRICE], "fish_levrek")
	return got


func make_lamp_oil() -> bool:
	var lamp: Dictionary = save["lamp"]
	if bool(lamp["oil"]) or lamp_lit():
		return false
	if GameState.get_count(HarborData.SMOKE_ITEM) < HarborData.LAMP_OIL_SMOKED:
		UI.toast("Lamba yağı için 3 füme balık lazım!", Color(1.0, 0.85, 0.4))
		return false
	GameState.remove_item(HarborData.SMOKE_ITEM, HarborData.LAMP_OIL_SMOKED)
	lamp["oil"] = true
	_save()
	UI.toast("Lamba yağı hazır! Fenere götür.", Color(0.7, 0.95, 1.0))
	return true


func smoke_items() -> Array:
	var items: Array = []
	var racks := smoke_racks()
	var have := smoke_fish_have()
	items.append({"id": "info_smoke", "name": "Tütsühane", "desc": "3 küçük balık = 1 füme balık (%d altın)" % HarborData.SMOKE_PRICE, "price": 0,
		"color": Color(0.85, 0.5, 0.25), "icon": "fish_levrek", "disabled": true, "badge": "Sende %d" % have})
	for i in racks.size():
		var r: Dictionary = racks[i]
		match str(r["state"]):
			"empty":
				items.append({"id": "smoke_start", "name": "Raf %d: boş" % (i + 1), "desc": "3 hamsi / sardalya / istavrit", "price": 0,
					"color": Color(0.7, 0.75, 0.8), "button": "Başlat", "icon": "fish_hamsi", "disabled": have < HarborData.SMOKE_NEED})
			"cooking":
				var left := int(ceil(float(r["left"])))
				items.append({"id": "info_cook_%d" % i, "name": "Raf %d: pişiyor" % (i + 1), "desc": "%d dk %02d sn kaldı" % [left / 60, left % 60],
					"price": 0, "color": Color(0.95, 0.65, 0.3), "icon": "fish_levrek", "disabled": true, "badge": "…"})
			_:
				items.append({"id": "smoke_take", "name": "Raf %d: hazır!" % (i + 1), "desc": "Füme balık seni bekliyor", "price": 0,
					"color": Color(0.4, 0.85, 0.45), "button": "Al", "icon": "fish_levrek", "badge": "Hazır"})
	var lamp: Dictionary = save["lamp"]
	if not lamp_lit():
		items.append({"id": "lamp_oil", "name": "Lamba yağı", "desc": "3 füme balıktan yapılır (fener için)", "price": 0,
			"color": Color(1.0, 0.85, 0.35), "button": "Yap", "icon": "star", "badge": "Hazır" if bool(lamp["oil"]) else "%d/3" % mini(GameState.get_count(HarborData.SMOKE_ITEM), 3),
			"disabled": bool(lamp["oil"]) or GameState.get_count(HarborData.SMOKE_ITEM) < HarborData.LAMP_OIL_SMOKED})
	return items


func open_smokehouse() -> void:
	# a ready rack is handed over right away: kids don't have to find a button
	collect_smoke()
	UI.open_shop("Tütsühane", smoke_items(), _on_smoke_select)


func _on_smoke_select(id: String) -> void:
	if id == "smoke_start":
		start_smoke()
	elif id == "smoke_take":
		collect_smoke()
	elif id == "lamp_oil":
		make_lamp_oil()
	UI.refresh_panel(smoke_items())


# ================================================================ lighthouse lamp
func lamp_items() -> Array:
	var items: Array = []
	var lamp: Dictionary = save["lamp"]
	if lamp_lit():
		items.append({"id": "info_lit", "name": "Fener yanıyor!", "desc": "Gemiler yolunu buluyor", "price": 0, "color": Color(1.0, 0.85, 0.3),
			"icon": "star", "disabled": true, "badge": "Tamam"})
		return items
	items.append({"id": "info_glass", "name": "Fener camı", "desc": "Balık Hali'nden al (%d altın)" % HarborData.LAMP_GLASS_PRICE, "price": 0,
		"color": Color(0.6, 0.85, 1.0), "icon": "star", "disabled": true, "badge": "Tamam" if bool(lamp["glass"]) else "Yok"})
	items.append({"id": "info_oil", "name": "Lamba yağı", "desc": "Tütsühanede 3 füme balıktan yap", "price": 0,
		"color": Color(1.0, 0.85, 0.35), "icon": "fish_levrek", "disabled": true, "badge": "Tamam" if bool(lamp["oil"]) else "Yok"})
	items.append({"id": "lamp_fix", "name": "Lambayı yak", "desc": "Cam ve yağ varsa fener yanar", "price": 0, "color": Color(0.95, 0.6, 0.2),
		"button": "Yak", "icon": "hammer", "disabled": not (bool(lamp["glass"]) and bool(lamp["oil"]))})
	return items


func open_lamp() -> void:
	UI.open_shop("Fener Lambası", lamp_items(), _on_lamp_select)


func _on_lamp_select(id: String) -> void:
	if id == "lamp_fix":
		repair_lamp()
	UI.refresh_panel(lamp_items())


func repair_lamp() -> bool:
	var lamp: Dictionary = save["lamp"]
	if lamp_lit() or not (bool(lamp["glass"]) and bool(lamp["oil"])):
		return false
	GameState.set_flag("lighthouse_lit", true)
	GameState.add_item("boat_lamp", 1)        # Feyyaz's gift: the boat lantern (kayık sv3 part)
	_save()
	GameState.emit_event("lighthouse_lit", {})
	GameState.emit_event("map_piece", {"n": 2})
	UI.celebrate("Fener Yandı!", "Harita parçası 2 ve kayık feneri senin!", "star")
	return true


# ================================================================ ships
func _spawn_ship(slot: int, animate: bool, special: bool = false) -> void:
	var sid := int(save["next_sid"])
	save["next_sid"] = sid + 1
	var ship: Dictionary
	if special:
		ship = {"sid": sid, "slot": slot, "kind": HarborData.SPECIAL_KIND, "lines": HarborData.blacksmith_order(), "special": "blacksmith"}
		(save["special"] as Dictionary)["blacksmith"] = "open"
	else:
		var lines := HarborData.make_order(sid, harbor_level(), GameState.today_key())
		ship = {"sid": sid, "slot": slot, "kind": sid % HarborData.NORMAL_KINDS, "lines": lines}
	(save["ships"] as Array).append(ship)
	_save()
	_sync_ship(slot, animate)
	var n := get_node_or_null("/root/Notifier")
	if animate and n != null and n.has_method("notice"):
		n.call("notice", "ship_%d" % slot, "Rıhtıma Demirci Gemisi geldi!" if special else "Rıhtıma bir gemi geldi!", "boat", 120.0)


## Makes the ship node of `slot` match the saved data (creates / removes it).
func _sync_ship(slot: int, animate: bool) -> void:
	var d := ship_at(slot)
	var node: Node3D = ship_nodes.get(slot, null)
	if d.is_empty():
		if node != null and is_instance_valid(node):
			node.queue_free()
		ship_nodes.erase(slot)
		return
	if node != null and is_instance_valid(node):
		return
	var kind: Dictionary = HarborData.SHIP_KINDS[int(d["kind"])]
	node = Node3D.new()
	node.name = "Ship%d" % slot
	var sp: Vector2 = HarborData.SHIP_SLOTS[slot]
	var home := Vector3(sp.x, WATER_Y + 0.1, sp.y)
	node.set_meta("home", home)
	node.position = home + (Vector3(0, 0, 50) if animate else Vector3.ZERO)
	add_child(node)
	_mesh(node, HarborModel.ship(kind["hull"], kind["cabin"]), Vector3.ZERO)
	var ia := _make_ia(node, "Gemi: %s" % kind["name"], Vector3(-1.0 if slot == 1 else 1.0, 2.0, 0), 6.0)
	ia.interacted.connect(func(_p: Node) -> void: open_orders())
	ia.enabled = not animate
	node.set_meta("ia", ia)
	ship_nodes[slot] = node
	if animate:
		var tw := node.create_tween()
		tw.tween_property(node, "position", home, 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void:
			if is_instance_valid(ia):
				ia.enabled = true)


func _depart_ship(slot: int) -> void:
	var node: Node3D = ship_nodes.get(slot, null)
	ship_nodes.erase(slot)
	if node != null and is_instance_valid(node):
		(node.get_meta("ia") as Interactable).enabled = false
		var tw := node.create_tween()
		tw.tween_property(node, "position", (node.get_meta("home") as Vector3) + Vector3(0, 0, 55), 5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(node.queue_free)


func ship_line_have(line: Dictionary) -> int:
	return GameState.get_count(HarborData.line_item(line))


func give_to_ship(slot: int, line_i: int) -> int:
	var d := ship_at(slot)
	if d.is_empty() or line_i < 0 or line_i >= (d["lines"] as Array).size():
		return 0
	var line: Dictionary = d["lines"][line_i]
	var need := int(line["n"]) - int(line["got"])
	var n := mini(need, ship_line_have(line))
	if n <= 0:
		return 0
	GameState.remove_item(HarborData.line_item(line), n)
	line["got"] = int(line["got"]) + n
	_save()
	Sfx.play("harvest")
	_check_ship_done(slot)
	return n


func give_all_to_ship(slot: int) -> int:
	var d := ship_at(slot)
	if d.is_empty():
		return 0
	var total := 0
	for i in (d["lines"] as Array).size():
		total += give_to_ship(slot, i)
		if ship_at(slot).is_empty():
			break
	return total


func _check_ship_done(slot: int) -> void:
	var d := ship_at(slot)
	if d.is_empty():
		return
	for l in d["lines"]:
		if int(l["got"]) < int(l["n"]):
			return
	var is_special := str(d.get("special", "")) == "blacksmith"
	var coins := HarborData.BLACKSMITH_COINS if is_special else HarborData.order_reward(d["lines"])
	var gain_stars := HarborData.BLACKSMITH_STARS if is_special else 1
	var before := harbor_level()
	(save["ships"] as Array).erase(d)
	save["ships_done"] = int(save["ships_done"]) + 1
	save["stars"] = int(save["stars"]) + gain_stars
	save["next_at"][str(slot)] = GameState.now() + HarborData.SHIP_COOLDOWN
	GameState.add_coins(coins, "ship")
	if is_special:
		(save["special"] as Dictionary)["blacksmith"] = "done"
		GameState.add_item("iron_bow", 1)
	_save()
	_depart_ship(slot)
	GameState.emit_event("ship_done", {"sid": int(d["sid"]), "coins": coins})
	if is_special:
		GameState.emit_event("special_order_done", {"id": "blacksmith"})
	var lv := harbor_level()
	if lv > before:
		GameState.emit_event("harbor_level", {"level": lv})
		_build_decor()
		_poll_t = 0.0
		get_tree().create_timer(2.8).timeout.connect(func() -> void:
			UI.celebrate("Liman Büyüdü!", "Liman seviye %d" % lv, "star"))
	if is_special:
		UI.celebrate("Demir Burun!", "Demirci Gemisi yola çıktı: +%d altın, demir burun senin!" % coins, "hammer")
	else:
		UI.celebrate("Gemi Yola Çıktı!", "+%d altın, +1 liman yıldızı" % coins, "boat")


func special_state() -> String:
	return str((save["special"] as Dictionary)["blacksmith"])


func poll_ships() -> void:
	var now := GameState.now()
	for slot in _slot_count():
		if not ship_at(slot).is_empty():
			continue
		var na := float((save["next_at"] as Dictionary).get(str(slot), 0.0))
		# clock moved back? never wait longer than one cooldown
		na = minf(na, now + HarborData.SHIP_COOLDOWN)
		if now >= na:
			var want_special := special_state() == "none" and harbor_level() >= HarborData.BLACKSMITH_LEVEL
			_spawn_ship(slot, true, want_special)


func orders_items() -> Array:
	var items: Array = []
	var lv := harbor_level()
	var nxt: int = int(HarborData.LEVEL_STARS[lv]) if lv < HarborData.max_level() else -1
	items.append({"id": "info_level", "name": "Liman seviye %d" % lv,
		"desc": ("Yıldız: %d/%d" % [stars(), int(nxt)]) if nxt >= 0 else "Liman en büyük seviyede!", "price": 0,
		"color": Color(1.0, 0.8, 0.2), "icon": "star", "disabled": true, "badge": "Sv %d" % lv})
	for slot in _slot_count():
		var d := ship_at(slot)
		if d.is_empty():
			var wait := maxi(int(float((save["next_at"] as Dictionary).get(str(slot), 0.0)) - GameState.now()), 0)
			items.append({"id": "info_wait%d" % slot, "name": "Rıhtım %d boş" % (slot + 1), "desc": "Yeni gemi yolda… (~%d sn)" % wait,
				"price": 0, "color": Color(0.6, 0.8, 0.95), "icon": "boat", "disabled": true})
			continue
		var kind: Dictionary = HarborData.SHIP_KINDS[int(d["kind"])]
		for i in (d["lines"] as Array).size():
			var l: Dictionary = d["lines"][i]
			var left := int(l["n"]) - int(l["got"])
			var have := ship_line_have(l)
			var is_item := str(l.get("item", "")) != ""
			items.append({"id": "give_%d_%d" % [slot, i], "name": "%s x%d" % [HarborData.line_name(l), int(l["n"])],
				"desc": "%s istiyor · sende %d" % [kind["name"], have],
				"price": 0, "color": Color(0.85, 0.5, 0.2) if is_item else HarborData.rarity_color(HarborData.rarity(str(l["fish"]))),
				"icon": HarborData.line_icon(l), "badge": "Tamam" if left <= 0 else "%d/%d" % [int(l["got"]), int(l["n"])],
				"button": "Tamamlandı" if left <= 0 else "Ver", "disabled": left <= 0 or have <= 0})
		var special := str(d.get("special", "")) == "blacksmith"
		items.append({"id": "give_all_%d" % slot, "name": "Hepsini ver",
			"desc": "Ödül: demir burun + %d altın" % HarborData.BLACKSMITH_COINS if special else "Ödül: %d altın + yıldız" % HarborData.order_reward(d["lines"]),
			"price": 0, "color": Color(0.3, 0.75, 0.4), "button": "Hepsini ver", "icon": "gift", "badge": kind["name"]})
	items.append({"id": "open_album", "name": "Balık Albümü", "desc": "%d/%d balık keşfettin" % [album_count(), HarborData.FISH_ORDER.size()],
		"price": 0, "color": Color(0.35, 0.65, 0.95), "button": "Aç", "icon": "star"})
	return items


func open_orders() -> void:
	UI.open_shop("Liman İlanları", orders_items(), _on_orders_select)


func _on_orders_select(id: String) -> void:
	if id.begins_with("give_all_"):
		var n := give_all_to_ship(int(id.substr(9)))
		if n == 0:
			UI.toast("Gemiye verecek balığın yok. İskeleden balık tut!", Color(1.0, 0.85, 0.4))
	elif id.begins_with("give_"):
		var parts := id.split("_")
		give_to_ship(int(parts[1]), int(parts[2]))
	elif id == "open_album":
		open_album()
		return
	UI.refresh_panel(orders_items())


# ================================================================ fishing
## Spot description by index; the last index (= SPOTS.size()) is the deep-sea boat.
func spot_info(i: int) -> Dictionary:
	if i >= HarborData.SPOTS.size():
		return {"id": "deep", "pos": HarborData.DEEP_BOAT_POS, "dir": Vector2(0, 1), "zone": "deep", "name": "Açık deniz"}
	return HarborData.SPOTS[i]


func deep_spot_index() -> int:
	return HarborData.SPOTS.size()


func spot_world(i: int) -> Vector3:
	var sp := spot_info(i)
	var p: Vector2 = sp["pos"]
	if str(sp["zone"]) == "deep":
		return Vector3(p.x, WATER_Y + 0.4, p.y)
	return Vector3(p.x, HarborData.DECK_Y if str(sp["zone"]) == "pier" else _gy(p.x, p.y), p.y)


func start_deep() -> void:
	if boat_level() < HarborData.DEEP_BOAT_LEVEL:
		UI.toast("Açık denize çıkmak için kayığın 2. seviye olmalı!", Color(1.0, 0.85, 0.4))
		return
	start_fishing(deep_spot_index())


func start_fishing(i: int) -> void:
	if fishing or not active:
		return
	var pl := GameState.get_player()
	if pl == null:
		return
	if i >= HarborData.SPOTS.size() and boat_level() < HarborData.DEEP_BOAT_LEVEL:
		UI.toast("Açık denize çıkmak için kayığın 2. seviye olmalı!", Color(1.0, 0.85, 0.4))
		return
	spot_i = i
	fishing = true
	var sp := spot_info(i)
	var zone := str(sp["zone"])
	var d: Vector2 = sp["dir"]
	var pos := spot_world(i)
	_player_pos = pos
	_return_pos = Vector3.ZERO
	if zone == "deep":
		_return_pos = Vector3(HarborData.PIER_FISH_X, HarborData.DECK_Y + 0.3, HarborData.PIER_FISH_Z0 + HarborData.PIER_FISH_LEN - 1.2)
	pl.call("teleport", pos + Vector3(0, 0.3, 0))
	if "visual" in pl and pl.get("visual") != null:
		(pl.get("visual") as Node3D).rotation.y = atan2(d.x, d.y)
	pl.call("set_controls_enabled", false, "fishing")
	var rig := get_tree().get_first_node_in_group("camera_rig")
	if rig != null and "yaw" in rig:
		rig.set("yaw", atan2(-d.x, -d.y))   # look out over the water, at the bobber
		if rig.has_method("_apply_rotation"):
			rig.call("_apply_rotation")
	# bobber lands a few metres out on the water
	var dist := HarborData.DEEP_CAST_DIST if zone == "deep" else HarborData.CAST_DIST
	var bp := pos + Vector3(d.x, 0, d.y) * dist
	while _gy(bp.x, bp.z) > WATER_Y - 0.3 and dist < 14.0:
		dist += 1.0
		bp = pos + Vector3(d.x, 0, d.y) * dist
	_bobber_home = Vector3(bp.x, WATER_Y + 0.1, bp.z)
	session.start(zone, rod_level(), int(save["bad_streak"]))
	session.state_changed.connect(_on_session_state)
	_ui = FishingUI.new()
	_ui.action.connect(_on_action)
	_ui.bait_cycle.connect(_on_bait_cycle)
	_ui.finished.connect(stop_fishing)
	add_child(_ui)
	_ui.set_state("idle")
	_update_bait_ui()
	# the rod in the player's hands, pointing out over the water
	_rod.position = pos + Vector3(d.x, 0, d.y) * 0.35 + Vector3(0, 1.05, 0)
	_rod.rotation = Vector3(-0.75, atan2(d.x, d.y), 0)
	_rod.visible = true
	GameState.emit_event("fish_start", {"spot": str(sp["id"])})


func stop_fishing() -> void:
	if not fishing:
		return
	fishing = false
	if session.state_changed.is_connected(_on_session_state):
		session.state_changed.disconnect(_on_session_state)
	session.state = "idle"
	_bobber.visible = false
	_line.visible = false
	_rod.visible = false
	if _ui != null and is_instance_valid(_ui):
		_ui.queue_free()
	_ui = null
	var pl := GameState.get_player()
	if pl != null:
		if _return_pos != Vector3.ZERO:
			pl.call("teleport", _return_pos)
		pl.call("set_controls_enabled", true, "fishing")
	_return_pos = Vector3.ZERO
	spot_i = -1


func _update_bait_ui() -> void:
	if _ui == null:
		return
	var b := bait_in_use()
	_ui.set_bait(HarborData.bait_name(b), bait_count(b))


func _on_bait_cycle() -> void:
	if not fishing or session.state not in ["idle", "caught"]:
		return
	var b := cycle_bait()
	_update_bait_ui()
	Sfx.play("coin")
	UI.toast("Yem: %s" % HarborData.bait_name(b), Color(1.0, 0.9, 0.6))


func _on_action() -> void:
	if not fishing:
		return
	if _ui != null and _ui.has_card():
		_ui.hide_catch()
	match session.state:
		"idle":
			_cast()
		"caught":
			session.reset_for_next()
			_cast()
		"bite", "reel":
			var r := session.tap()
			Haptics.play("light")
			if r == "hooked":
				_rod_bend(0.25)
			elif r == "reel":
				_ui.set_progress(session.progress())
				_tug()
				Sfx.play("coin")
			elif r == "slip":
				_ui.hint("Yeşile gelince bas!")
				_jiggle()
			elif r == "caught":
				_finish_catch()
		"wait":
			_ui.hint("Biraz sabret, şamandıra batınca bas!")
			_jiggle()


func _cast() -> void:
	var b := bait_in_use()
	session.bait = b
	session.night = is_night()
	if b != "worm":
		GameState.remove_item(HarborData.bait_item(b), 1)
		GameState.emit_event("bait_use", {"bait": b})
		_update_bait_ui()
	session.cast()
	# cast animation: swing the rod back and forward
	var tw := create_tween()
	tw.tween_property(_rod, "rotation:x", -1.35, 0.14)
	tw.tween_property(_rod, "rotation:x", -0.45, 0.16)
	tw.tween_property(_rod, "rotation:x", -0.75, 0.2)


func _rod_bend(amount: float) -> void:
	var tw := create_tween()
	tw.tween_property(_rod, "rotation:x", -0.75 - amount, 0.08)
	tw.tween_property(_rod, "rotation:x", -0.75, 0.18)


func _on_session_state(s: String) -> void:
	if _ui == null:
		return
	match s:
		"idle":
			_bobber.visible = false
			_line.visible = false
			_ui.set_state("idle")
			_update_bait_ui()
		"wait":
			_bobber.position = _bobber_home
			_bobber.visible = true
			_bang.visible = false
			_ripple.visible = false
			if session.escaped:
				_ui.set_state("escaped")
			else:
				_ui.set_state("away" if session.misses > 0 and _ui_away() else "wait")
			Sfx.play("splash")
		"bite":
			_bang.visible = true
			_ripple.visible = true
			_ui.set_state("bite")
			Haptics.play("medium")
		"reel":
			_ui.set_state("reel", session.fish, 0.0)
			_ui.set_reel(session.marker, session.zone_c, session.zone_w)
			_bang.visible = false


func _ui_away() -> bool:
	return session.misses > 0 and session.fish == ""


func _finish_catch() -> void:
	var fish := session.fish
	var res := add_catch(fish, session.zone, session.size_cm, session.bait)
	save["bad_streak"] = session.bad_streak
	_save()
	_bobber.visible = false
	_bang.visible = false
	_line.visible = false
	_ui.set_state("caught")
	_ui.show_catch(fish, bool(res["new"]), int(res["price"]), bool(res["daily"]), int(res["size"]), bool(res["record"]) and not bool(res["new"]), bool(res["wanted"]))
	Sfx.play("harvest")
	Haptics.play("success" if bool(res["new"]) else "medium")
	if bool(res["new"]):
		UI.toast("Yeni balık: %s! Albüme eklendi." % HarborData.fish_name(fish), Color(0.7, 1.0, 0.9))
	var cnt := album_count()
	for i in HarborData.MILESTONES.size():
		if milestone_state(i) == "ready" and bool(res["new"]) and int((HarborData.MILESTONES[i] as Array)[0]) == cnt:
			UI.toast("Albüm ödülün hazır! Deniz fenerine git.", Color(1.0, 0.9, 0.4))
	_fly_fish(fish)


func _tug() -> void:
	var tw := create_tween()
	var p0 := _bobber_home.lerp(_player_pos, session.progress() * 0.6)
	tw.tween_property(_bobber, "position", Vector3(p0.x, WATER_Y + 0.0, p0.z), 0.12)
	_rod_bend(0.3)


func _jiggle() -> void:
	var tw := create_tween()
	tw.tween_property(_bobber, "scale", Vector3(1.2, 0.8, 1.2), 0.08)
	tw.tween_property(_bobber, "scale", Vector3.ONE, 0.12)


func _fly_fish(fish: String) -> void:
	var s := Sprite3D.new()
	s.texture = Icons.tex("fish_" + fish)
	s.pixel_size = 0.012
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.no_depth_test = true
	s.position = _bobber.position + Vector3(0, 0.3, 0)
	add_child(s)
	var end := _player_pos + Vector3(0, 2.4, 0)
	var tw := s.create_tween()
	tw.tween_method(func(t: float) -> void:
		s.position = Vector3(lerpf(_bobber.position.x, end.x, t), lerpf(_bobber.position.y + 0.3, end.y, t) + sin(t * PI) * 2.0, lerpf(_bobber.position.z, end.z, t)),
		0.0, 1.0, 0.8)
	tw.tween_interval(0.6)
	tw.tween_callback(s.queue_free)


# ================================================================ per-frame
func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	_poll_t += delta
	if _poll_t >= POLL:
		_poll_t = 0.0
		poll_ships()
		if _hall != null and _day_shown != GameState.today_key():
			_refresh_hall_display()
	for slot in ship_nodes:
		var n: Node3D = ship_nodes[slot]
		if is_instance_valid(n) and n.get_meta("ia") != null and (n.get_meta("ia") as Interactable).enabled:
			n.position.y = float((n.get_meta("home") as Vector3).y) + sin(_t * 1.2 + float(slot)) * 0.05
			n.rotation.z = sin(_t * 0.9 + float(slot)) * 0.02
	if _deep_boat != null:
		_deep_boat.position.y = WATER_Y + 0.05 + sin(_t * 1.1) * 0.05
		_deep_boat.rotation.z = sin(_t * 0.8) * 0.03
	if fishing:
		session.tick(delta)
		if session.state == "reel" and _ui != null:
			_ui.set_reel(session.marker, session.zone_c, session.zone_w)
		if _bobber.visible:
			var bob := sin(_t * 3.0) * 0.04
			if session.state == "bite":
				bob = -0.18 + sin(_t * 22.0) * 0.07
				_ripple.scale = Vector3.ONE * (1.0 + fmod(_t * 1.6, 1.0))
			_bobber.position.y = WATER_Y + 0.1 + bob if session.state != "reel" else _bobber.position.y
			var a := _rod.to_global(Vector3(0, 0, HarborModel.rod_len()))
			var b := _bobber.position
			_line.visible = true
			var mid := (a + b) * 0.5
			_line.global_position = mid
			(_line.mesh as CylinderMesh).height = a.distance_to(b)
			_line.look_at_from_position(mid, b, Vector3.UP)
			_line.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	# aquarium fish swim to and fro; the seller nods
	for e in _aq_nodes:
		var mi: Node3D = e["node"]
		if is_instance_valid(mi):
			var ph := float(e["phase"])
			var s := sin(_t * 0.7 + ph)
			mi.position.x = float(e["bay_x"]) + s * 0.5
			mi.position.y = 1.5 + sin(_t * 1.3 + ph) * 0.18
			mi.rotation.y = 0.0 if cos(_t * 0.7 + ph) > 0.0 else PI
	if _vendor_parts.has("head"):
		(_vendor_parts["head"] as Node3D).rotation.z = sin(_t * 1.4) * 0.05
	# smokehouse smoke while something is cooking (not on low quality)
	var cooking := smoke_cooking() and Quality.tier != Quality.Tier.LOW
	for i in _puffs.size():
		var pf: MeshInstance3D = _puffs[i]
		pf.visible = cooking
		if cooking:
			var ph2 := fposmod(_t * 0.35 + float(i) / 3.0, 1.0)
			pf.position = Vector3(0.9 + sin(_t + i) * 0.2, 4.7 + ph2 * 3.0, -0.6)
			pf.scale = Vector3.ONE * (0.5 + ph2 * 1.1)
	# lighthouse lamp at night (once repaired)
	if _lamp_mat != null:
		var dn := get_tree().get_first_node_in_group("day_night")
		var night := 0.0
		if dn != null:
			night = float(dn.get("_night_f"))
		var lit := lamp_lit()
		_lamp_mat.emission_energy_multiplier = night * 2.0 if lit else 0.0
		if _beam != null:
			_beam.visible = lit and night > 0.3 and Quality.tier != Quality.Tier.LOW
			if _beam.visible:
				_beam.get_parent().rotate_y(delta * 0.8)
