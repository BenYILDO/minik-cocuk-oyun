extends Node3D
## Boat chain (HIKAYE.md 2.3-2.6, 5.6 P2): the player's own boat.
## Island 1: boathouse lot next to the house (house level >= 3) -> boathouse (walk-in: bench with 5 part slots, old
## chest, boat on the cradle) -> "Kayığı yap" (hammer) -> trailer -> hitch to the car -> pier slipway "Kayığı denize
## indir" -> pier lantern lights -> trial row (row_ui) -> sv2 "Yelkenli" at the pier.
## Island 2 ("autumn"): shipyard spot (P4 node "ShipyardSpot" or fallback marker) -> sv3 "Kabinli Yelkenli".
##
## Persistent: GameState data "boat" (BoatData.default_state). Flags: boat_launched. Items: boat_wood, boat_rope,
## boat_nails, boat_oar, boat_paint, sail_cloth, cabin_plank, iron_bow, boat_lamp.
## Emits: boathouse_build{}, boat_part{part}, boat_built{}, boat_hitch{}, boat_launch{}, boat_launched{},
## boat_row{}, boat_upgrade{level}, boat_upgraded{level}, map_piece{n:1}, map_unlocked{map:"autumn"}, buy{item,price}.
## Listens: boat_part_reward{part,n} (any package can hand out a part), tag_win / tag_game_win (park game -> nails).
## Group "boat_feature". The car is never modified: the trailer is a child node added to car_feature.vehicle.

const BoatData := preload("res://scripts/features/boat/boat_data.gd")
const BoatModel := preload("res://scripts/features/boat/boat_model.gd")
const RowUI := preload("res://scripts/features/boat/row_ui.gd")
const Props := preload("res://scripts/world/props.gd")
const Layout := preload("res://scripts/core/layout.gd")
const SignBuilder := preload("res://scripts/core/sign_builder.gd")

const WATER_Y := -0.4
const TRAILER_Z := 4.7            # trailer origin behind the car (car forward = -Z, rear = +Z)
const BOAT_ON_DECK := 0.32        # boat waterline above the trailer deck

var map_id: String = "island"
var st: Dictionary = {}
var vmat: StandardMaterial3D

# island nodes
var _lot: Node3D                  # boathouse root (floor centre, yaw BOATHOUSE_YAW)
var _plot_mesh: MeshInstance3D
var _plot_ia: Interactable
var _house_root: Node3D
var _roof: MeshInstance3D
var _interior: MeshInstance3D
var _cradle_boat: MeshInstance3D
var _bench_ia: Interactable
var _chest_ia: Interactable
var _hitch_ia: Interactable
var _parked_trailer: Node3D
var _ramp_ia: Interactable
var _lamp_ball: MeshInstance3D
var _lamp_light: OmniLight3D
var _moored: Node3D               # launched boat in the water (island) / boat in the shipyard (autumn)
var _moor_ia: Interactable
var _moor_base := Vector3.ZERO
var _trailer: Node3D              # trailer + boat attached to the car
var _woodpile_ia: Interactable
# autumn
var _yard: Node3D
var _yard_ia: Interactable

var _inside: bool = false
var _busy: bool = false
var _row: CanvasLayer
var _row_tw: Tween
var _rider: Node3D                # the player while sitting in the boat (trial row)
var _row_prev := Vector3.ZERO
var _panel: String = ""
var _t: float = 0.0
var _hint_t: float = 0.0
var _ramp_hinted: bool = false


func _ready() -> void:
	add_to_group("boat_feature")
	map_id = str(GameState.get_data("current_map", "island"))
	st = BoatData.normalize(GameState.get_data(BoatData.SAVE_KEY, null), GameState.get_data("unlocked_maps", []))
	_save()
	vmat = BoatModel.vmat()
	if map_id == "island":
		_build_island()
	elif map_id == "autumn":
		_build_autumn()
	GameState.game_event.connect(_on_game_event)
	GameState.data_changed.connect(_on_data_changed)


func _exit_tree() -> void:
	# the mini game lives under the root: never let it outlive the feature (scene change mid-game)
	if _row != null and is_instance_valid(_row):
		_row.queue_free()
	_row = null
	if _inside:
		_set_inside(false)
	if _trailer != null and is_instance_valid(_trailer):
		_trailer.queue_free()


func _save() -> void:
	GameState.set_data(BoatData.SAVE_KEY, st)


func level() -> int:
	return int(st.get("level", 0))


func state() -> Dictionary:
	return st


func next_step() -> String:
	return BoatData.next_step(st, GameState.get_level("house_level"))


# ================================================================ helpers
func _gy(x: float, z: float) -> float:
	return GameState.ground_y(x, z)


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3 = Vector3.ZERO, yaw: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = vmat
	mi.position = pos
	mi.rotation.y = yaw
	parent.add_child(mi)
	return mi


func _ia(parent: Node3D, prompt: String, pos: Vector3, radius: float, cb: Callable, prio: int = 0) -> Interactable:
	var ia := Interactable.new()
	ia.prompt = prompt
	ia.radius = radius
	ia.position = pos
	ia.interact_priority = prio
	parent.add_child(ia)
	ia.interacted.connect(func(_p: Node) -> void: cb.call())
	return ia


func _car_feature() -> Node:
	return get_tree().get_first_node_in_group("car_feature")


func _vehicle() -> Node3D:
	var cf := _car_feature()
	if cf == null:
		return null
	return cf.get("vehicle") as Node3D


func has_car() -> bool:
	return GameState.get_level("car_level") >= 1


func _car_near(spot: Vector2, rng: float) -> bool:
	var v := _vehicle()
	if v == null or not v.is_inside_tree():
		return false
	var p := v.global_position
	return Vector2(p.x, p.z).distance_to(spot) <= rng


func _toast(text: String, icon: String = "boat") -> void:
	if UI.has_method("toast_icon"):
		UI.toast_icon(icon, text, Color(0.75, 0.9, 1.0))
	else:
		UI.toast(text)


# ================================================================ island build
func _build_island() -> void:
	_lot = Node3D.new()
	_lot.name = "Boathouse"
	var c := BoatData.BOATHOUSE
	var sz := BoatData.BOATHOUSE_SIZE
	var y := _gy(c.x, c.y)
	for sx: float in [-0.5, 0.5]:
		for sz2: float in [-0.5, 0.5]:
			y = maxf(y, _gy(c.x + sx * sz.x, c.y + sz2 * sz.y))
	_lot.position = Vector3(c.x, y, c.y)
	_lot.rotation.y = BoatData.BOATHOUSE_YAW
	add_child(_lot)
	_plot_mesh = _mesh(_lot, BoatModel.plot_marker(sz.x, sz.y))
	_plot_ia = _ia(_lot, "Kayıkhane kur", Vector3(0, 1.0, sz.y * 0.5 + 1.2), 3.2, open_plot)
	_build_ramp()
	_build_pier_lamp()
	_build_woodpile()
	var hx := Vector3(BoatData.HITCH_SPOT.x, _gy(BoatData.HITCH_SPOT.x, BoatData.HITCH_SPOT.y), BoatData.HITCH_SPOT.y)
	var hn := Node3D.new()
	hn.name = "HitchSpot"
	hn.position = hx
	add_child(hn)
	_hitch_ia = _ia(hn, "Kayığı tak", Vector3(0, 1.0, 0), 5.0, hitch_from_ui, 2)
	_refresh_island()
	if bool(st["on_trailer"]) and not bool(st["launched"]):
		_attach_trailer.call_deferred()


## Shows / hides everything from the saved state (cheap; called after every step).
func _refresh_island() -> void:
	var house_ok := GameState.get_level("house_level") >= BoatData.HOUSE_LEVEL_REQ
	var has_bh := bool(st["boathouse"])
	_plot_mesh.visible = house_ok and not has_bh
	_plot_ia.enabled = house_ok and not has_bh
	_plot_ia.visible = _plot_ia.enabled
	if has_bh and _house_root == null:
		_build_boathouse()
	if _house_root != null:
		_refresh_interior()
	var on_cradle := bool(st["built"]) and not bool(st["on_trailer"]) and not bool(st["launched"])
	if _cradle_boat != null:
		_cradle_boat.mesh = BoatModel.boat(1, BoatData.paint_color(st)) if on_cradle else (
			BoatModel.skeleton(BoatData.parts_done_count(st)) if not bool(st["built"]) else null)
		_cradle_boat.visible = _cradle_boat.mesh != null
	_hitch_ia.enabled = bool(st["built"]) and not bool(st["launched"]) and not bool(st["on_trailer"])
	# trailer parked beside the boathouse until it is hitched
	var show_parked := bool(st["trailer"]) and not bool(st["on_trailer"]) and not bool(st["launched"])
	if show_parked and _parked_trailer == null:
		_parked_trailer = _make_trailer_node(false)
		var p := BoatData.HITCH_SPOT + Vector2(-5.5, 2.0)
		_parked_trailer.position = Vector3(p.x, _gy(p.x, p.y), p.y)
		_parked_trailer.rotation.y = PI
		add_child(_parked_trailer)
	elif not show_parked and _parked_trailer != null:
		_parked_trailer.queue_free()
		_parked_trailer = null
	if _ramp_ia != null:
		_ramp_ia.enabled = bool(st["on_trailer"]) and not bool(st["launched"])
	_set_lamp(bool(st["launched"]))
	if bool(st["launched"]) and _moored == null:
		_spawn_moored(Vector3(BoatData.MOOR_ISLAND.x, WATER_Y, BoatData.MOOR_ISLAND.y), BoatData.MOOR_YAW)
	if _moored != null:
		(_moored.get_child(0) as MeshInstance3D).mesh = BoatModel.boat(maxi(1, level()), BoatData.paint_color(st))
		_moor_ia.set_prompt(_moor_prompt())
	if _woodpile_ia != null:
		_woodpile_ia.enabled = has_bh and level() < 2


func _build_boathouse() -> void:
	var sz := BoatData.BOATHOUSE_SIZE
	var hx := sz.x * 0.5
	var hz := sz.y * 0.5
	_house_root = Node3D.new()
	_house_root.name = "Building"
	_lot.add_child(_house_root)
	_mesh(_house_root, BoatModel.boathouse_shell(sz.x, sz.y))
	_roof = _mesh(_house_root, BoatModel.boathouse_roof(sz.x, sz.y))
	_interior = _mesh(_house_root, null)
	_cradle_boat = _mesh(_house_root, null, Vector3(0.4, 0.95, 0.0))
	# collision: floor, back + side walls, front wall pieces (door gap DOOR_W wide), roof block
	var t := BoatModel.WALL_T
	var wh := BoatModel.WALL_H
	Props.add_box_collider(_house_root, Vector3(sz.x, 0.2, sz.y), Vector3(0, -0.01, 0))
	Props.add_box_collider(_house_root, Vector3(sz.x, wh, t), Vector3(0, wh * 0.5, -hz + t * 0.5))
	for sx: float in [-1.0, 1.0]:
		Props.add_box_collider(_house_root, Vector3(t, wh, sz.y), Vector3(sx * (hx - t * 0.5), wh * 0.5, 0))
		var side_w := (sz.x - BoatModel.DOOR_W) * 0.5
		Props.add_box_collider(_house_root, Vector3(side_w, wh, t), Vector3(sx * (hx - side_w * 0.5), wh * 0.5, hz - t * 0.5))
	Props.add_box_collider(_house_root, Vector3(sz.x, 0.3, sz.y), Vector3(0, wh + 0.15, 0))
	# workbench + cradle + chest are solid
	Props.add_box_collider(_house_root, Vector3(1.0, 1.0, 3.2), Vector3(-hx + 0.75, 0.5, -1.2))
	Props.add_box_collider(_house_root, Vector3(1.7, 1.0, 3.2), Vector3(0.4, 0.5, 0.0))
	Props.add_box_collider(_house_root, Vector3(1.0, 0.8, 0.7), Vector3(hx - 0.9, 0.4, -hz + 0.9))
	var sg := SignBuilder.make_board("KAYIKHANE", 2.4, 0.55, {"icon": "boat", "icon_bg": Color(1, 1, 1),
		"board": Color(0.2, 0.45, 0.75), "border": Color(0.98, 0.95, 0.88), "text": Color(1, 1, 1), "font_size": 80})
	sg.position = Vector3(0, BoatModel.WALL_H + 0.12, hz + 0.22)
	_house_root.add_child(sg)
	_bench_ia = _ia(_house_root, "Kayık tezgâhı", Vector3(-hx + 1.7, 1.0, -1.2), 1.9, open_bench, 1)
	_chest_ia = _ia(_house_root, "Eski sandık", Vector3(hx - 0.9, 1.0, -hz + 1.7), 1.5, open_chest, 1)


func _refresh_interior() -> void:
	var have := {}
	for p in BoatData.PARTS:
		have[p["id"]] = int(st["parts"].get(p["id"], 0)) >= int(p["need"])
	var sz := BoatData.BOATHOUSE_SIZE
	_interior.mesh = BoatModel.boathouse_interior(sz.x, sz.y, have, bool(st["chest"]), BoatData.paint_color(st))
	_chest_ia.set_prompt("Eski sandık" if not bool(st["chest"]) else "Sandık (boş)")


func _build_ramp() -> void:
	var a := BoatData.RAMP_TOP
	var b := BoatData.RAMP_END
	var d := b - a
	# the shore is concave: lift both ends a little so the straight slab never dips under the sand
	var top_y := _gy(a.x, a.y) + 0.12
	var end_y := minf(_gy(b.x, b.y) + 0.27, WATER_Y - 0.05)
	var ln := sqrt(d.length_squared() + (top_y - end_y) * (top_y - end_y))
	var rn := Node3D.new()
	rn.name = "BoatRamp"
	rn.position = Vector3(a.x, top_y, a.y)
	rn.rotation = Vector3(atan2(top_y - end_y, d.length()), atan2(d.x, d.y), 0)
	add_child(rn)
	_mesh(rn, BoatModel.ramp(ln, 3.6))
	var post := SignBuilder.make_post_sign("RAMPA", 1.4, 0.5, 1.4, {"icon": "boat", "icon_bg": Color(1, 1, 1),
		"board": Color(0.2, 0.45, 0.75), "border": Color(0.98, 0.95, 0.88), "text": Color(1, 1, 1)})
	var side := Vector2(d.y, -d.x).normalized() * 2.6
	post.position = Vector3(a.x + side.x, _gy(a.x + side.x, a.y + side.y), a.y + side.y)
	post.rotation.y = atan2(-d.x, -d.y)
	add_child(post)
	var holder := Node3D.new()
	holder.name = "RampSpot"
	holder.position = Vector3(a.x, top_y, a.y)
	add_child(holder)
	_ramp_ia = _ia(holder, "Kayığı denize indir", Vector3(0, 1.0, 0), 6.0, launch_from_ui, 2)


func _build_pier_lamp() -> void:
	var dir := Layout.PIER_DIR.normalized()
	var side := Vector2(dir.y, -dir.x)
	var p := Layout.PIER_BASE + dir * BoatData.PIER_LAMP_T + side * 1.05
	var n := Node3D.new()
	n.name = "PierLamp"
	n.position = Vector3(p.x, 0.65, p.y)
	add_child(n)
	_mesh(n, BoatModel.lamp_post())
	_lamp_ball = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.24
	sm.height = 0.48
	sm.radial_segments = 10
	sm.rings = 5
	_lamp_ball.mesh = sm
	_lamp_ball.position = Vector3(0, 3.4, 0)
	n.add_child(_lamp_ball)
	_lamp_light = OmniLight3D.new()
	_lamp_light.light_color = Color(1.0, 0.85, 0.5)
	_lamp_light.omni_range = 7.0
	_lamp_light.light_energy = 1.4
	_lamp_light.shadow_enabled = false
	_lamp_light.position = Vector3(0, 3.4, 0)
	n.add_child(_lamp_light)


func _set_lamp(on: bool) -> void:
	if _lamp_ball == null:
		return
	_lamp_ball.material_override = Props.mat_emissive(Color(1.0, 0.86, 0.4), 2.2) if on else Props.mat(Color(0.75, 0.78, 0.82))
	_lamp_light.visible = on


func lamp_lit() -> bool:
	return _lamp_light != null and _lamp_light.visible


func _build_woodpile() -> void:
	var p := BoatData.WOODPILE
	var n := Node3D.new()
	n.name = "WoodPile"
	n.position = Vector3(p.x, _gy(p.x, p.y), p.y)
	n.rotation.y = 0.5
	add_child(n)
	_mesh(n, BoatModel.wood_pile())
	Props.add_box_collider(n, Vector3(2.4, 1.2, 1.0), Vector3(0, 0.6, 0))
	_woodpile_ia = _ia(n, "Kereste yığını", Vector3(0, 1.0, 1.6), 2.6, open_woodpile)


func _make_trailer_node(with_boat: bool) -> Node3D:
	var n := Node3D.new()
	n.name = "BoatTrailer"
	_mesh(n, BoatModel.trailer())
	if with_boat:
		var bm := _mesh(n, BoatModel.boat(1, BoatData.paint_color(st)), Vector3(0, BoatModel.TRAILER_DECK + BOAT_ON_DECK - 0.3, -0.2))
		bm.name = "Boat"
	return n


func _spawn_moored(pos: Vector3, yaw: float) -> void:
	_moored = Node3D.new()
	_moored.name = "PlayerBoat"
	_moored.add_to_group("player_boat")
	_moored.position = pos
	_moored.rotation.y = yaw
	add_child(_moored)
	_mesh(_moored, BoatModel.boat(maxi(1, level()), BoatData.paint_color(st)))
	_moor_base = pos
	_moor_ia = _ia(_moored, _moor_prompt(), Vector3(0, 1.0, 0), 4.2, open_moored, 1)


func _moor_prompt() -> String:
	if map_id == "autumn":
		return "Tersane"
	if not bool(st["rowed"]):
		return "Kürek çek"
	if level() < 2:
		return "Kayığı yelkenli yap"
	return "Yelken aç"


# ================================================================ boathouse lot
func open_plot() -> void:
	if bool(st["boathouse"]):
		return
	UI.open_dialog("Kayıkhane", "Kayığını burada yapacaksın! Kayıkhane kuralım mı?",
		[{"id": "build", "text": "Kur (%d)" % BoatData.BOATHOUSE_PRICE, "icon": "hammer"}, {"id": "cancel", "text": "Sonra"}],
		func(id: String) -> void:
			if id == "build":
				build_boathouse(), null, "boat")


func build_boathouse() -> bool:
	if bool(st["boathouse"]):
		return true
	if GameState.get_level("house_level") < BoatData.HOUSE_LEVEL_REQ:
		_toast("Önce evini 3. seviye yap!", "house")
		return false
	if not GameState.spend_coins(BoatData.BOATHOUSE_PRICE, "boathouse"):
		_toast("Altının yetmiyor. Biraz daha ürün sat!", "coin")
		return false
	st["boathouse"] = true
	_save()
	GameState.emit_event("buy", {"item": "boathouse", "price": BoatData.BOATHOUSE_PRICE})
	GameState.emit_event("boathouse_build", {})
	_refresh_island()
	UI.celebrate("Kayıkhane hazır!", "İçeri gir, kayık parçalarını topla.", "hammer")
	return true


func open_chest() -> void:
	if bool(st["chest"]):
		_toast("Sandık boş. Haritanın ilk parçası sende!", "star")
		return
	st["chest"] = true
	_save()
	_refresh_interior()
	_give_piece1()
	UI.celebrate("Eski sandık!", "İçinden bir harita parçası çıktı.", "star")


func _give_piece1() -> void:
	if bool(st.get("piece1", false)):
		return
	st["piece1"] = true
	_save()
	GameState.emit_event("map_piece", {"n": 1})


# ================================================================ bench (5 parts)
func open_bench() -> void:
	_panel = "bench"
	UI.open_shop("Kayık Tezgâhı", bench_items(), Callable(self, "_on_bench_select"))


func bench_items() -> Array:
	var items: Array = []
	var col := Color(0.55, 0.75, 1.0)
	if not bool(st["built"]):
		for p in BoatData.PARTS:
			var id: String = p["id"]
			var need: int = int(p["need"])
			var have: int = int(st["parts"].get(id, 0))
			var nm := "%s x%d" % [p["name"], need] if need > 1 else str(p["name"])
			var ic := str(p["icon"])
			if have >= need:
				items.append({"id": "done_" + id, "name": nm, "desc": "Tezgâhta!", "button": "Tamam", "badge": "Tamam",
					"disabled": true, "icon": ic, "color": col})
				continue
			var inv := GameState.get_count(str(p["item"]))
			if inv >= need - have:
				items.append({"id": "put_" + id, "name": nm, "desc": "Çantanda var. Tezgâha koy!", "button": "Koy",
					"button_icon": "check", "icon": ic, "color": Color(0.45, 0.8, 0.5)})
				continue
			items.append({"id": "buy_" + id, "name": nm, "desc": str(p["src"]) + " ya da hemen al.", "price": int(p["coins"]),
				"button": "Al", "icon": ic, "color": col})
			if str(p["crop"]) != "":
				var cn := int(p["crop_n"])
				var ok := GameState.get_count(str(p["crop"])) >= cn
				items.append({"id": "trade_" + id, "name": "%s için %d ürün" % [p["name"], cn],
					"desc": "%d %s ver." % [cn, _crop_name(str(p["crop"]))], "button": "Ver",
					"button_icon": str(p["crop"]).trim_prefix("crop_"), "icon": str(p["crop"]).trim_prefix("crop_"),
					"disabled": not ok, "color": Color(1.0, 0.8, 0.45)})
		var ready := BoatData.parts_complete(st)
		items.append({"id": "build", "name": "Kayığı yap", "desc": "5 parça tamam olunca çekiçle!" if not ready else "Hepsi hazır. Hadi yapalım!",
			"button": "Yap", "icon": "hammer", "disabled": not ready, "color": Color(1.0, 0.65, 0.3)})
	else:
		if not bool(st["launched"]):
			if not bool(st["trailer"]):
				items.append({"id": "trailer", "name": "Römork", "desc": "Kayığı arabayla taşı." if has_car() else "Önce araba al.",
					"price": BoatData.TRAILER_PRICE, "button": "Al", "icon": "car", "disabled": not has_car(), "color": col})
			elif bool(st["on_trailer"]):
				items.append({"id": "fetch", "name": "Kayığımı getir", "desc": "Araba ve kayık kayıkhanenin önüne gelir.",
					"button": "Getir", "icon": "car", "color": col})
			else:
				items.append({"id": "info_hitch", "name": "Kayığı tak", "desc": "Arabanı kapının önüne getir, inip \"Kayığı tak\" de.",
					"button": "Tamam", "icon": "car", "disabled": true, "color": col})
		else:
			items.append({"id": "info_done", "name": "Kayığın denizde!", "desc": "İskeleye git, kayığına bin.",
				"button": "Tamam", "icon": "boat", "disabled": true, "badge": "Tamam", "color": col})
	return items


func _crop_name(item: String) -> String:
	match item:
		"crop_corn":
			return "mısır"
		"crop_tomato":
			return "domates"
		"crop_pumpkin":
			return "balkabağı"
		"crop_strawberry":
			return "çilek"
	return item


func _on_bench_select(id: String) -> void:
	if id.begins_with("put_"):
		put_part(id.substr(4))
	elif id.begins_with("buy_"):
		var pid := id.substr(4)
		if pid == "paint":
			_ask_color()
			return
		buy_part(pid)
	elif id.begins_with("trade_"):
		trade_part(id.substr(6))
	elif id == "build":
		UI.close_panels()
		start_build()
		return
	elif id == "trailer":
		buy_trailer()
	elif id == "fetch":
		UI.close_panels()
		fetch_car()
		return
	if _panel == "bench" and UI.is_panel_open():
		UI.refresh_panel(bench_items())


func _ask_color() -> void:
	var opts: Array = []
	for i in BoatData.COLORS.size():
		opts.append({"id": "c%d" % i, "text": str(BoatData.COLOR_NAMES[i]), "color": BoatData.COLORS[i], "icon": "bp_paint"})
	UI.open_dialog("Boya rengi", "Kayığın hangi renk olsun?", opts, func(cid: String) -> void:
		if cid.begins_with("c"):
			buy_part("paint", int(cid.substr(1)))
			open_bench(), null, "bp_paint")


## Places inventory items on the bench. Returns true when the slot became complete.
func put_part(id: String) -> bool:
	var p := BoatData.part(id)
	if p.is_empty() or bool(st["built"]):
		return false
	var need := int(p["need"]) - int(st["parts"].get(id, 0))
	if need <= 0:
		return true
	var n := mini(need, GameState.get_count(str(p["item"])))
	if n <= 0 or not GameState.remove_item(str(p["item"]), n):
		return false
	st["parts"][id] = int(st["parts"].get(id, 0)) + n
	_part_progress(id)
	return int(st["parts"][id]) >= int(p["need"])


## Board alternative: buy the part for coins (never blocks the chain). `color` only for paint.
func buy_part(id: String, color: int = -1) -> bool:
	var p := BoatData.part(id)
	if p.is_empty() or bool(st["built"]) or int(st["parts"].get(id, 0)) >= int(p["need"]):
		return false
	if not GameState.spend_coins(int(p["coins"]), "boat_part"):
		_toast("Altının yetmiyor.", "coin")
		return false
	GameState.emit_event("buy", {"item": str(p["item"]), "price": int(p["coins"])})
	if color >= 0:
		st["color"] = clampi(color, 0, BoatData.COLORS.size() - 1)
	st["parts"][id] = int(p["need"])
	_part_progress(id)
	return true


## Board alternative: crops instead of coins (wood: corn, rope: tomatoes).
func trade_part(id: String) -> bool:
	var p := BoatData.part(id)
	if p.is_empty() or str(p["crop"]) == "" or bool(st["built"]) or int(st["parts"].get(id, 0)) >= int(p["need"]):
		return false
	if not GameState.remove_item(str(p["crop"]), int(p["crop_n"])):
		_toast("Yeterli ürünün yok.", str(p["crop"]).trim_prefix("crop_"))
		return false
	st["parts"][id] = int(p["need"])
	_part_progress(id)
	return true


func _part_progress(id: String) -> void:
	_save()
	var p := BoatData.part(id)
	if int(st["parts"].get(id, 0)) >= int(p["need"]):
		GameState.emit_event("boat_part", {"part": id})
		_toast("%s tezgâhta! (%d/5)" % [p["name"], BoatData.parts_done_count(st)], str(p["icon"]))
	if map_id == "island":
		_refresh_island()


# ================================================================ build (hammer)
func start_build() -> bool:
	if bool(st["built"]) or not BoatData.parts_complete(st) or _row != null:
		return false
	_row = RowUI.new()
	_row.setup("hammer", BoatData.BUILD_HITS)
	_row.stroked.connect(func(_s: int, _pr: float) -> void: _hammer_fx())
	_row.finished.connect(finish_build)
	get_tree().root.add_child(_row)
	return true


func _hammer_fx() -> void:
	if _cradle_boat != null:
		var tw := create_tween()
		tw.tween_property(_cradle_boat, "scale", Vector3(1.06, 0.94, 1.06), 0.06)
		tw.tween_property(_cradle_boat, "scale", Vector3.ONE, 0.1)


func finish_build() -> void:
	_row = null
	if bool(st["built"]) or not BoatData.parts_complete(st):
		return
	st["built"] = true
	st["level"] = maxi(1, level())
	_save()
	GameState.emit_event("boat_built", {})
	if map_id == "island":
		_refresh_island()
	UI.celebrate("Kayığın hazır!", "Römorkla iskeleye götür.", "boat")


# ================================================================ trailer + hitch
func buy_trailer() -> bool:
	if bool(st["trailer"]):
		return true
	if not has_car():
		_toast("Önce araba al!", "car")
		return false
	if not GameState.spend_coins(BoatData.TRAILER_PRICE, "trailer"):
		_toast("Altının yetmiyor.", "coin")
		return false
	st["trailer"] = true
	st["trailer_owned"] = true
	_save()
	GameState.emit_event("buy", {"item": "trailer", "price": BoatData.TRAILER_PRICE})
	if map_id == "island":
		_refresh_island()
	_toast("Römork senin! Arabanı kayıkhanenin önüne getir.", "car")
	return true


func hitch_from_ui() -> void:
	if not bool(st["built"]) or bool(st["launched"]) or bool(st["on_trailer"]):
		return
	if not bool(st["trailer"]):
		if not has_car():
			UI.open_dialog("Römork", "Kayığı taşımak için önce bir araba al. Oto Galeri meydanda!", [], Callable(), null, "car")
			return
		UI.open_dialog("Römork", "Kayığı taşımak için römork lazım.",
			[{"id": "buy", "text": "Al (%d)" % BoatData.TRAILER_PRICE, "icon": "car"}, {"id": "cancel", "text": "Sonra"}],
			func(id: String) -> void:
				if id == "buy" and buy_trailer():
					hitch_from_ui(), null, "car")
		return
	if not _car_near(BoatData.HITCH_SPOT, BoatData.HITCH_RANGE):
		UI.open_dialog("Kayığı tak", "Arabanı buraya, kapının önüne getir. Sonra inip \"Kayığı tak\" de.", [], Callable(), null, "car")
		return
	hitch()


## Puts the boat on the trailer behind the car. `force` (tests) skips the distance check.
func hitch(force: bool = false) -> bool:
	if not bool(st["built"]) or bool(st["launched"]) or bool(st["on_trailer"]) or not bool(st["trailer"]):
		return false
	if not force and not _car_near(BoatData.HITCH_SPOT, BoatData.HITCH_RANGE):
		return false
	st["on_trailer"] = true
	_save()
	_attach_trailer()
	_refresh_island()
	GameState.emit_event("boat_hitch", {})
	_toast("Kayık römorkta! Şimdi iskeleye sür.", "car")
	return true


func _attach_trailer() -> void:
	if _trailer != null and is_instance_valid(_trailer):
		return
	var v := _vehicle()
	if v == null:
		return
	_trailer = _make_trailer_node(true)
	_trailer.position = Vector3(0, 0, TRAILER_Z)
	_trailer.rotation.y = PI
	v.add_child(_trailer)


func _detach_trailer() -> void:
	if _trailer != null and is_instance_valid(_trailer):
		_trailer.queue_free()
	_trailer = null


func trailer_attached() -> bool:
	return _trailer != null and is_instance_valid(_trailer) and _trailer.is_inside_tree()


## Stuck-car rescue: car (with trailer) back in front of the boathouse.
func fetch_car() -> void:
	var v := _vehicle()
	var cf := _car_feature()
	if v == null or cf == null:
		return
	if bool(cf.get("driving")) and cf.has_method("exit_car"):
		cf.call("exit_car")
	var p := BoatData.HITCH_SPOT
	if v.has_method("place"):
		v.call("place", Vector3(p.x, _gy(p.x, p.y) + 0.3, p.y), 0.0)
	_toast("Araban kayıkhanenin önünde.", "car")


# ================================================================ launch
func launch_from_ui() -> void:
	if not bool(st["on_trailer"]) or bool(st["launched"]):
		return
	if not _car_near(BoatData.RAMP_TOP, BoatData.RAMP_RANGE):
		UI.open_dialog("Rampa", "Kayığı arabayla buraya getir, sonra in ve denize indir.", [], Callable(), null, "car")
		return
	launch()


func launch(force: bool = false) -> bool:
	if not bool(st["on_trailer"]) or bool(st["launched"]) or _busy:
		return false
	if not force and not _car_near(BoatData.RAMP_TOP, BoatData.RAMP_RANGE):
		return false
	_busy = true
	st["on_trailer"] = false
	st["launched"] = true
	st["level"] = maxi(1, level())
	_save()
	GameState.set_flag("boat_launched", true)
	_detach_trailer()
	var a := BoatData.RAMP_TOP
	var e := BoatData.RAMP_END
	var start := Vector3(a.x, _gy(a.x, a.y) + 0.6, a.y)
	_spawn_moored(start, atan2(e.x - a.x, e.y - a.y))
	_moor_ia.enabled = false
	var tw := create_tween()
	tw.tween_property(_moored, "position", Vector3(e.x, WATER_Y, e.y), 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_moored, "position", Vector3(BoatData.MOOR_ISLAND.x, WATER_Y, BoatData.MOOR_ISLAND.y), 1.4).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(_moored, "rotation:y", BoatData.MOOR_YAW, 1.4)
	tw.finished.connect(func() -> void:
		_moor_base = _moored.position
		_moor_ia.enabled = true
		_busy = false)
	_refresh_island()
	GameState.emit_event("boat_launch", {})
	GameState.emit_event("boat_launched", {})
	GameState.emit_event("lighthouse_lit", {"place": "pier"})
	_give_piece1()
	UI.celebrate("Kayık denizde!", "İskele Feneri yandı! Hadi kürek çek.", "boat")
	return true


# ================================================================ moored boat: row + sv2 (island), sv3 (autumn)
func open_moored() -> void:
	if _busy:
		return
	if map_id == "autumn":
		open_yard()
		return
	if not bool(st["rowed"]):
		start_row()
	elif level() < 2:
		open_sv2()
	else:
		# the single entry on the island: the travel feature's "Yelken aç" menu
		var tr := get_tree().get_first_node_in_group("travel") if is_inside_tree() else null
		if tr != null and tr.has_method("open_sail_menu"):
			tr.call("open_sail_menu")
		else:
			UI.open_dialog("Yelkenlim", "Yelkenin hazır! Yelken açabilirsin.", [], Callable(), null, "boat")


func start_row() -> bool:
	if not bool(st["launched"]) or _row != null or _moored == null:
		return false
	_row = RowUI.new()
	_row.setup("row", BoatData.ROW_STROKES)
	_row.stroked.connect(_row_step)
	_row.finished.connect(finish_row)
	_row.canceled.connect(cancel_row)
	_row.tree_exited.connect(_on_row_gone.bind(_row))
	get_tree().root.add_child(_row)
	_board()
	return true


## The player sits in the boat: body parked (no physics, no input), carried along every frame.
func _board() -> void:
	var player := GameState.get_player()
	if player == null:
		return
	_rider = player
	if player.has_method("set_controls_enabled"):
		player.call("set_controls_enabled", false, "boat_row")
	if player.has_method("set_body_visible"):
		player.call("set_body_visible", false)
		var vis: Variant = player.get("visual")
		if vis is Node3D:
			(vis as Node3D).visible = true   # stays visible, sitting in the boat
	_seat_rider()
	_row_prev = _moored.position


func _seat_rider() -> void:
	if _rider == null or not is_instance_valid(_rider) or _moored == null:
		return
	var p := _moored.global_transform * BoatData.SEAT
	if _rider.has_method("teleport"):
		_rider.call("teleport", p)
	else:
		_rider.global_position = p
	_rider.rotation.y = _moored.rotation.y


## Back on the pier (safe ground next to the boat), controls restored.
func _dismount() -> void:
	var player := _rider
	_rider = null
	if player == null or not is_instance_valid(player):
		return
	if player.has_method("set_body_visible"):
		player.call("set_body_visible", true)
	var d := Layout.PIER_DIR.normalized()
	var p := BoatData.MOOR_ISLAND - d * 3.2
	var pos := Vector3(p.x, maxf(_gy(p.x, p.y), 0.6) + 0.4, p.y)
	if player.has_method("teleport"):
		player.call("teleport", pos)
	else:
		player.global_position = pos
	if player.has_method("set_controls_enabled"):
		player.call("set_controls_enabled", true, "boat_row")


func row_path(pr: float) -> Vector3:
	var d := Layout.PIER_DIR.normalized()
	var fwd := Vector3(d.x, 0, d.y)
	var side := Vector3(d.y, 0, -d.x)
	var base := Vector3(BoatData.MOOR_ISLAND.x, WATER_Y, BoatData.MOOR_ISLAND.y)
	var u := clampf(pr, 0.0, 1.0)
	return base + fwd * BoatData.ROW_OUT * sin(PI * u) + side * BoatData.ROW_SWAY * sin(TAU * u) * sin(PI * u)


## Purposeful loop: out along the pier line and back to the berth (progress 0..1).
func _row_step(side: int, pr: float) -> void:
	if _moored == null:
		return
	var target := row_path(pr)
	var mv := target - _row_prev
	if _row_tw != null and _row_tw.is_valid():
		_row_tw.kill()
	_row_tw = create_tween().set_parallel(true)
	_row_tw.tween_property(_moored, "position", target, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if Vector2(mv.x, mv.z).length() > 0.05:
		var yaw := lerp_angle(_moored.rotation.y, atan2(mv.x, mv.z), 1.0)
		_row_tw.tween_property(_moored, "rotation:y", _moored.rotation.y + angle_difference(_moored.rotation.y, yaw), 0.35)
	_moored.rotation.z = side * 0.06
	_row_prev = target


func _park_boat() -> void:
	if _row_tw != null and _row_tw.is_valid():
		_row_tw.kill()
	_row_tw = null
	if _moored != null:
		_moored.position = _moor_base
		_moored.rotation = Vector3(0, BoatData.MOOR_YAW, 0)


func finish_row() -> void:
	_row = null
	_park_boat()
	_dismount()
	if bool(st["rowed"]):
		return
	st["rowed"] = true
	_save()
	GameState.emit_event("boat_row", {})
	if map_id == "island":
		_refresh_island()
	UI.celebrate("Süper kürekçi!", "Kayığını yelkenli yapabilirsin.", "boat")


## Closed early: boat back to the berth, player back on the pier, trial still open.
func cancel_row() -> void:
	var r := _row
	_row = null
	if r != null and is_instance_valid(r):
		r.queue_free()
	_park_boat()
	_dismount()


func _on_row_gone(gone: Node) -> void:
	if _row == gone:
		cancel_row()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and _row != null:
		cancel_row()


func open_sv2() -> void:
	_panel = "sv2"
	UI.open_shop("Yelkenli", sv2_items(), Callable(self, "_on_sv2_select"))


func _sail_ready() -> bool:
	return bool(st["sail_cloth"]) or GameState.get_count("sail_cloth") >= 1


func sv2_items() -> Array:
	var items: Array = []
	var col := Color(0.55, 0.75, 1.0)
	var wood_need := int(BoatData.SV2["wood"])
	if _sail_ready():
		items.append({"id": "done_sail", "name": "Yelken bezi", "desc": "Hazır!", "badge": "Tamam", "button": "Tamam", "disabled": true, "icon": "bp_sail", "color": col})
	else:
		var pk := GameState.get_count("crop_pumpkin") >= BoatData.SAIL_CLOTH_PUMPKINS
		items.append({"id": "trade_sail", "name": "Yelken bezi", "desc": "Terzi teyzeye %d balkabağı ver." % BoatData.SAIL_CLOTH_PUMPKINS,
			"button": "Ver", "button_icon": "pumpkin", "icon": "bp_sail", "disabled": not pk, "color": Color(1.0, 0.8, 0.45)})
	if GameState.get_count("boat_wood") >= wood_need:
		items.append({"id": "done_wood", "name": "Tahta x%d" % wood_need, "desc": "Hazır!", "badge": "Tamam", "button": "Tamam", "disabled": true, "icon": "bp_wood", "color": col})
	else:
		items.append({"id": "buy_wood", "name": "Tahta x%d" % wood_need, "desc": "Kereste yığınından ya da hemen al.", "price": BoatData.SV2_WOOD_COINS,
			"button": "Al", "icon": "bp_wood", "color": col})
	var ok := _sail_ready() and GameState.get_count("boat_wood") >= wood_need
	items.append({"id": "upgrade", "name": "Yelkenli yap", "desc": "Direk ve yelken takılır. Yeni adaya gidebilirsin!",
		"price": int(BoatData.SV2["coins"]), "button": "Yükselt", "upgrade": true, "icon": "boat", "disabled": not ok, "color": Color(1.0, 0.65, 0.3)})
	return items


func _on_sv2_select(id: String) -> void:
	match id:
		"trade_sail":
			trade_sail_cloth()
		"buy_wood":
			if GameState.spend_coins(BoatData.SV2_WOOD_COINS, "boat_wood"):
				GameState.add_item("boat_wood", int(BoatData.SV2["wood"]) - mini(GameState.get_count("boat_wood"), int(BoatData.SV2["wood"])))
				GameState.emit_event("buy", {"item": "boat_wood", "price": BoatData.SV2_WOOD_COINS})
		"upgrade":
			if upgrade_sv2():
				UI.close_panels()
				return
	if _panel == "sv2" and UI.is_panel_open():
		UI.refresh_panel(sv2_items())


func trade_sail_cloth() -> bool:
	if _sail_ready():
		return true
	if not GameState.remove_item("crop_pumpkin", BoatData.SAIL_CLOTH_PUMPKINS):
		_toast("%d balkabağı lazım." % BoatData.SAIL_CLOTH_PUMPKINS, "pumpkin")
		return false
	GameState.add_item("sail_cloth", 1)
	GameState.emit_event("boat_part_earned", {"part":"sail_cloth"})
	_toast("Yelken bezi senin!", "bp_sail")
	return true


func upgrade_sv2() -> bool:
	var wood_need := int(BoatData.SV2["wood"])
	if level() != 1 or not bool(st["launched"]) or not _sail_ready() or GameState.get_count("boat_wood") < wood_need:
		return false
	if not GameState.spend_coins(int(BoatData.SV2["coins"]), "boat_upgrade"):
		_toast("Altının yetmiyor.", "coin")
		return false
	GameState.remove_item("boat_wood", wood_need)
	if GameState.get_count("sail_cloth") >= 1:
		GameState.remove_item("sail_cloth", 1)
	st["sail_cloth"] = true
	st["rowed"] = true
	st["level"] = 2
	_save()
	var maps: Array = (GameState.get_data("unlocked_maps", []) as Array).duplicate() if GameState.get_data("unlocked_maps", []) is Array else []
	if not maps.has("autumn"):
		maps.append("autumn")
		GameState.set_data("unlocked_maps", maps)
		GameState.emit_event("map_unlocked", {"map": "autumn"})
	GameState.emit_event("boat_upgrade", {"level": 2})
	GameState.emit_event("boat_upgraded", {"level": 2})
	if map_id == "island":
		_refresh_island()
	UI.celebrate("Yelkenli hazır!", "Artık Sonbahar Limanı'na gidebilirsin.", "boat")
	return true


# ================================================================ woodpile (Değirmenci trade)
func open_woodpile() -> void:
	var for_sv1 := not bool(st["built"]) and int(st["parts"]["wood"]) < int(BoatData.part("wood")["need"])
	var need_corn: int = int(BoatData.part("wood")["crop_n"]) if for_sv1 else BoatData.SV2_WOOD_CORN
	var planks: int = int(BoatData.part("wood")["need"]) if for_sv1 else int(BoatData.SV2["wood"])
	if not for_sv1 and (level() >= 2 or not bool(st["built"])):
		_toast("Tahtaların tamam!", "bp_wood")
		return
	var have := GameState.get_count("crop_corn")
	if have < need_corn:
		UI.open_dialog("Kereste yığını", "Değirmenci: \"%d mısır getir, sana %d tahta vereyim!\" (Sende %d var)" % [need_corn, planks, have],
			[], Callable(), null, "bp_wood")
		return
	UI.open_dialog("Kereste yığını", "%d mısır ver, %d tahta al?" % [need_corn, planks],
		[{"id": "yes", "text": "Ver", "icon": "corn"}, {"id": "cancel", "text": "Sonra"}],
		func(id: String) -> void:
			if id == "yes":
				trade_woodpile(), null, "bp_wood")


func trade_woodpile() -> bool:
	var for_sv1 := not bool(st["built"]) and int(st["parts"]["wood"]) < int(BoatData.part("wood")["need"])
	var need_corn: int = int(BoatData.part("wood")["crop_n"]) if for_sv1 else BoatData.SV2_WOOD_CORN
	var planks: int = int(BoatData.part("wood")["need"]) if for_sv1 else int(BoatData.SV2["wood"])
	if not GameState.remove_item("crop_corn", need_corn):
		return false
	GameState.add_item("boat_wood", planks)
	GameState.emit_event("wood_trade", {"n": planks})
	_toast("%d tahta çantanda! Kayıkhaneye götür." % planks if for_sv1 else "%d tahta çantanda!" % planks, "bp_wood")
	return true


# ================================================================ autumn: shipyard (sv3)
func _build_autumn() -> void:
	var spot := get_tree().root.find_child("ShipyardSpot", true, false) as Node3D
	_yard = Node3D.new()
	_yard.name = "Shipyard"
	add_child(_yard)
	var yaw := 0.0
	if spot != null:
		_yard.global_position = spot.global_position
		yaw = spot.global_rotation.y
	else:
		var p := BoatData.SHIPYARD
		_yard.position = Vector3(p.x, _gy(p.x, p.y), p.y)
		_mesh(_yard, BoatModel.shipyard_marker())
	_yard.rotation.y = yaw
	_yard_ia = _ia(_yard, "Tersane", Vector3(2.2, 1.0, 3.6), 3.4, open_yard, 1)
	if level() >= 2:
		_moored = Node3D.new()
		_moored.name = "PlayerBoat"
		_moored.add_to_group("player_boat")
		_moored.position = Vector3(0, 0.75, 0)
		_yard.add_child(_moored)
		_mesh(_moored, BoatModel.boat(level(), BoatData.paint_color(st)))


func open_yard() -> void:
	if level() < 2:
		UI.open_dialog("Tersane", "Usta Kemal: \"Yelkenlin olunca gel, onu büyütelim!\"", [], Callable(), null, "boat")
		return
	if level() >= 3:
		UI.open_dialog("Tersane", "Usta Kemal: \"Kabinli yelkenlin harika! Kuzeye hazırsın.\"", [], Callable(), null, "boat")
		return
	_panel = "yard"
	UI.open_shop("Tersane", yard_items(), Callable(self, "_on_yard_select"))


func yard_items() -> Array:
	var items: Array = []
	var col := Color(0.55, 0.75, 1.0)
	var sp: Dictionary = st["sv3_parts"]
	var cab_need := int(BoatData.SV3["cabin"])
	if int(sp.get("cabin", 0)) >= cab_need:
		items.append({"id": "done_cabin", "name": "Kabin tahtası x%d" % cab_need, "desc": "Hazır!", "badge": "Tamam", "button": "Tamam", "disabled": true, "icon": "bp_wood", "color": col})
	elif GameState.get_count("cabin_plank") >= cab_need - int(sp.get("cabin", 0)):
		items.append({"id": "put_cabin", "name": "Kabin tahtası x%d" % cab_need, "desc": "Çantanda var. Koy!", "button": "Koy", "button_icon": "check", "icon": "bp_wood", "color": col})
	else:
		var fish_ok := GameState.get_count("smoked_fish") >= BoatData.CABIN_FISH
		items.append({"id": "trade_cabin", "name": "Kabin tahtası x%d" % cab_need, "desc": "%d füme balık ver." % BoatData.CABIN_FISH,
			"button": "Ver", "icon": "bp_wood", "disabled": not fish_ok, "color": Color(1.0, 0.8, 0.45)})
		items.append({"id": "buy_cabin", "name": "Kabin tahtası x%d" % cab_need, "desc": "Hemen al.", "price": BoatData.CABIN_COINS, "button": "Al", "icon": "bp_wood", "color": col})
	for key in ["bow", "lamp"]:
		var item := "iron_bow" if key == "bow" else "boat_lamp"
		var nm := "Demir burun" if key == "bow" else "Kayık feneri"
		var ic := "bp_bow" if key == "bow" else "bp_lamp"
		if bool(sp.get(key, false)):
			items.append({"id": "done_" + key, "name": nm, "desc": "Hazır!", "badge": "Tamam", "button": "Tamam", "disabled": true, "icon": ic, "color": col})
		elif GameState.get_count(item) >= 1:
			items.append({"id": "put_" + key, "name": nm, "desc": "Çantanda var. Koy!", "button": "Koy", "button_icon": "check", "icon": ic, "color": col})
		else:
			items.append({"id": "buy_" + key, "name": nm, "desc": "Gemiden ödül gelir ya da hemen al.",
				"price": BoatData.BOW_COINS if key == "bow" else BoatData.LAMP_COINS, "button": "Al", "icon": ic, "color": col})
	var ok := BoatData.sv3_complete(st)
	items.append({"id": "upgrade", "name": "Kabinli yelkenli yap", "desc": "Kabin, demir burun ve fener takılır.",
		"price": int(BoatData.SV3["coins"]), "button": "Yükselt", "upgrade": true, "icon": "boat", "disabled": not ok, "color": Color(1.0, 0.65, 0.3)})
	return items


func _on_yard_select(id: String) -> void:
	if id.begins_with("put_"):
		yard_put(id.substr(4))
	elif id.begins_with("buy_"):
		yard_buy(id.substr(4))
	elif id == "trade_cabin":
		yard_trade_cabin()
	elif id == "upgrade":
		if upgrade_sv3():
			UI.close_panels()
			return
	if _panel == "yard" and UI.is_panel_open():
		UI.refresh_panel(yard_items())


func yard_put(key: String) -> bool:
	var sp: Dictionary = st["sv3_parts"]
	match key:
		"cabin":
			var need := int(BoatData.SV3["cabin"]) - int(sp.get("cabin", 0))
			var n := mini(need, GameState.get_count("cabin_plank"))
			if n <= 0 or not GameState.remove_item("cabin_plank", n):
				return false
			sp["cabin"] = int(sp.get("cabin", 0)) + n
		"bow", "lamp":
			if bool(sp.get(key, false)) or not GameState.remove_item("iron_bow" if key == "bow" else "boat_lamp", 1):
				return false
			sp[key] = true
		_:
			return false
	_sv3_progress(key)
	return true


func yard_buy(key: String) -> bool:
	var sp: Dictionary = st["sv3_parts"]
	var price := BoatData.CABIN_COINS if key == "cabin" else (BoatData.BOW_COINS if key == "bow" else BoatData.LAMP_COINS)
	if (key == "cabin" and int(sp.get("cabin", 0)) >= int(BoatData.SV3["cabin"])) or (key != "cabin" and bool(sp.get(key, false))):
		return false
	if not GameState.spend_coins(price, "boat_sv3"):
		_toast("Altının yetmiyor.", "coin")
		return false
	GameState.emit_event("buy", {"item": "boat_" + key, "price": price})
	if key == "cabin":
		sp["cabin"] = int(BoatData.SV3["cabin"])
	else:
		sp[key] = true
	_sv3_progress(key)
	return true


func yard_trade_cabin() -> bool:
	var sp: Dictionary = st["sv3_parts"]
	if int(sp.get("cabin", 0)) >= int(BoatData.SV3["cabin"]):
		return false
	if not GameState.remove_item("smoked_fish", BoatData.CABIN_FISH):
		_toast("%d füme balık lazım." % BoatData.CABIN_FISH, "fish_levrek")
		return false
	sp["cabin"] = int(BoatData.SV3["cabin"])
	_sv3_progress("cabin")
	return true


func _sv3_progress(key: String) -> void:
	_save()
	GameState.emit_event("boat_part", {"part": key, "level": 3})


func upgrade_sv3() -> bool:
	if level() != 2 or not BoatData.sv3_complete(st):
		return false
	if not GameState.spend_coins(int(BoatData.SV3["coins"]), "boat_upgrade"):
		_toast("Altının yetmiyor.", "coin")
		return false
	st["level"] = 3
	_save()
	if _moored != null:
		(_moored.get_child(0) as MeshInstance3D).mesh = BoatModel.boat(3, BoatData.paint_color(st))
	GameState.emit_event("boat_upgrade", {"level": 3})
	GameState.emit_event("boat_upgraded", {"level": 3})
	UI.celebrate("Kabinli yelkenli!", "Demir burun, kabin ve fener. Kuzeye hazırsın!", "boat")
	return true


# ================================================================ events + per-frame
## The dealer (car.gd) may have written trailer_owned: one trailer, never bought twice.
func _sync_trailer_from_data() -> void:
	var raw: Variant = GameState.get_data(BoatData.SAVE_KEY, null)
	if typeof(raw) != TYPE_DICTIONARY:
		return
	var d: Dictionary = raw
	if (bool(d.get("trailer_owned", false)) or bool(d.get("trailer", false))) and not bool(st["trailer"]):
		st["trailer"] = true
		st["trailer_owned"] = true
		_save()
		if map_id == "island":
			_refresh_island()
		if _panel == "bench" and UI.is_panel_open():
			UI.refresh_panel(bench_items())


func _on_game_event(ev: String, payload: Dictionary) -> void:
	match ev:
		"trailer_buy":
			_sync_trailer_from_data()
		"boat_part_reward":
			var p := BoatData.part(str(payload.get("part", "")))
			if not p.is_empty():
				var n := int(payload.get("n", p["need"]))
				GameState.add_item(str(p["item"]), n)
				_toast("%s kazandın! Kayıkhaneye götür." % p["name"], str(p["icon"]))
		"tag_win", "tag_game_win":
			var nails := int(st["parts"].get("nails", 0))
			if not bool(st["built"]) and nails < 1 and GameState.get_count("boat_nails") < 1:
				GameState.add_item("boat_nails", 1)
				_toast("Çocuklar sana çivi kutusu verdi!", "bp_nails")
		"house_upgrade":
			if map_id == "island":
				_refresh_island()
				if int(payload.get("level", 0)) == BoatData.HOUSE_LEVEL_REQ and not bool(st["boathouse"]):
					_toast("Evinin yanında kayıkhane arsası açıldı!", "hammer")


func _on_data_changed(key: String, v: Variant) -> void:
	if key == "cosmetics" and is_instance_valid(_moored) and level() >= 2:
		(_moored.get_child(0) as MeshInstance3D).mesh = BoatModel.boat(level(), BoatData.paint_color(st))
	# someone else (a dealer fallback, an old save loader) wrote data "boat": never let our in-memory state lose it
	if key == BoatData.SAVE_KEY and typeof(v) == TYPE_DICTIONARY and not is_same(v, st):
		_sync_trailer_from_data()
	if key == "car_level" and map_id == "island" and _panel == "bench" and UI.is_panel_open():
		UI.refresh_panel(bench_items())


func _process(delta: float) -> void:
	_t += delta
	if _rider != null:
		_seat_rider()
	if _moored != null and map_id == "island" and not _busy and _row == null:
		_moored.position.y = _moor_base.y + 0.1 + sin(_t * 1.6) * 0.06
		_moored.rotation.z = sin(_t * 1.3) * 0.04
	if _lot == null:
		return
	_hint_t -= delta
	if _hint_t > 0.0:
		return
	_hint_t = 0.25
	var player := GameState.get_player()
	if player != null and _house_root != null:
		var lp := _lot.to_local(player.global_position)
		var sz := BoatData.BOATHOUSE_SIZE
		var inside := absf(lp.x) < sz.x * 0.5 - 0.1 and absf(lp.z) < sz.y * 0.5 - 0.05 and lp.y < BoatModel.WALL_H
		if inside != _inside:
			_set_inside(inside)
	# arriving at the ramp with the boat on the trailer -> one friendly hint
	if bool(st["on_trailer"]) and not bool(st["launched"]) and not _ramp_hinted and _car_near(BoatData.RAMP_TOP, BoatData.RAMP_RANGE):
		_ramp_hinted = true
		_toast("Rampaya geldin! Arabadan in, kayığı denize indir.", "boat")


func _set_inside(on: bool) -> void:
	_inside = on
	if _roof != null:
		_roof.visible = not on
	var rig := get_tree().get_first_node_in_group("camera_rig") if is_inside_tree() else null
	if rig != null and rig.has_method("set_indoor"):
		rig.call("set_indoor", on)


func is_player_inside() -> bool:
	return _inside


## Use the actual interactables: static map coordinates drift as the village changes.
func guide_pos(event: String) -> Variant:
	var point: Node3D
	match event:
		"boathouse_build":
			point = _plot_ia
		"boat_part", "boat_built":
			point = _bench_ia if _bench_ia != null else _plot_ia
		"boat_hitch":
			point = _hitch_ia
		"boat_launch", "boat_launched":
			point = _ramp_ia
		"boat_row":
			point = _moor_ia
		"boat_upgrade", "boat_upgraded":
			point = _yard_ia if map_id == "autumn" else _moor_ia
	return point.global_position if is_instance_valid(point) else null
