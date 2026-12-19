extends Node3D
## Car feature: "Oto Galeri" dealer, the player's car (buy / upgrade / drive).

const Props := preload("res://scripts/world/props.gd")
const CarModel := preload("res://scripts/features/car/car_model.gd")
const CarVehicle := preload("res://scripts/features/car/car_vehicle.gd")
const Layout := preload("res://scripts/core/layout.gd")
const SignBuilder := preload("res://scripts/core/sign_builder.gd")
const StoreData := preload("res://scripts/features/store/store_data.gd")

const DEALER_XZ := Layout.DEALER
const PARK_XZ := Layout.PARKING
const PARK_YAW := Layout.PARKING_YAW
const BUY_PRICE := 800
## Trailer for carrying the boat (HIKAYE 2.5). Ownership lives in data "boat".trailer_owned (boat feature reads it).
const TRAILER_PRICE := 350
const UPGRADES := {
	2: {"price": 450, "name": "Seviye 2: Boya + hız", "desc": "Parlak yeni boya, daha hızlı!"},
	3: {"price": 400, "name": "Seviye 3: Yeni tekerlekler", "desc": "Büyük parlak jantlar."},
	4: {"price": 700, "name": "Seviye 4: Spoiler + farlar", "desc": "Işıklar ve kanat!"},
	5: {"price": 1100, "name": "Seviye 5: Turbo + neon", "desc": "Alevler ve neon ışık! (Shift = turbo)"},
}

var vehicle: CharacterBody3D
var driving: bool = false

var _player: Node3D
var _rig: Node3D
var _display: Node3D
var _platform: Node3D
var _enter_time: float = 0.0
var _save_t: float = 0.0
var _prompt_t: float = 0.0
var _player_cols: Array[CollisionShape3D] = []


func _ready() -> void:
	add_to_group("car_feature")
	_build_dealer()
	vehicle = CarVehicle.new()
	vehicle.name = "PlayerCar"
	add_child(vehicle)
	vehicle.interactable.interacted.connect(_on_car_interacted)
	var lvl := GameState.get_level("car_level")
	var d: Dictionary = GameState.get_data("car", {})
	if lvl <= 0 and bool(d.get("owned", false)):
		lvl = 1
	if lvl > 0:
		vehicle.set_level(lvl)
		var pos := Vector3(PARK_XZ.x, 0, PARK_XZ.y)
		var yaw := PARK_YAW
		if d.has("x") and d.has("z"):
			pos = Vector3(float(d["x"]), 0, float(d["z"]))
			yaw = float(d.get("yaw", 0.0))
		pos.y = GameState.ground_y(pos.x, pos.z) + 0.3
		vehicle.place(pos, yaw)
	_refresh_owned()
	GameState.game_event.connect(_on_game_event)
	GameState.data_changed.connect(_on_data_changed)


func _on_game_event(ev: String, _p: Dictionary) -> void:
	if ev == "store_grant" or ev == "store_equip" or ev == "store_unequip" or ev == "store_refund" or ev == "car_upgrade" or ev == "car_buy":
		_refresh_legend()


## Equip / unequip / refund all write "cosmetics" or "premium" (unequip emits no event).
func _on_data_changed(key: String, _v: Variant) -> void:
	if key == "cosmetics" or key == "premium":
		_refresh_legend()


## Efsane seviye: Yıldız Turbo (elmasla alınan) sahipliği + 5. seviye araba = arabanın gerçek en hızlı kademesi.
func _refresh_legend() -> void:
	if vehicle != null:
		# same rule as the look (cosmetics.gd): speed only while the legend is worn AND usable
		vehicle.legend = StoreData.usable("car_legend") and StoreData.equipped("car_legend") == "car_legend" \
				and GameState.get_level("car_level") >= 5


func is_owned() -> bool:
	return GameState.get_level("car_level") >= 1


func _refresh_owned() -> void:
	_refresh_legend()
	var owned := is_owned()
	vehicle.visible = owned
	vehicle.process_mode = Node.PROCESS_MODE_INHERIT if owned else Node.PROCESS_MODE_DISABLED
	vehicle.collision_layer = 16 if owned else 0
	vehicle.interactable.enabled = owned and not driving
	vehicle.interactable.monitorable = owned
	if _display != null:
		(_display as Node3D).call("build", maxi(1, GameState.get_level("car_level")))


# ---------------------------------------------------------------- dealer
func _build_dealer() -> void:
	var root := Node3D.new()
	root.name = "OtoGaleri"
	add_child(root)
	root.position = Vector3(DEALER_XZ.x, GameState.ground_y(DEALER_XZ.x, DEALER_XZ.y), DEALER_XZ.y)
	root.rotation.y = Layout.DEALER_YAW  # local +Z (front) faces east, toward the town square

	var wall := Props.mat(Color(0.97, 0.93, 0.82))
	var base := Props.mat(Color(0.85, 0.2, 0.2))
	var floor_m := Props.mat(Color(0.62, 0.64, 0.7))
	var roof_m := Props.mat(Color(0.25, 0.3, 0.55))
	var post_m := Props.mat(Color(1.0, 0.8, 0.2))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.55, 0.8, 1.0, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1

	_box(root, Vector3(8.0, 1.0, 7.0), floor_m, Vector3(0, -0.4, 0), false)  # slab (top at +0.1)
	_box(root, Vector3(7.0, 3.4, 0.25), wall, Vector3(0, 1.8, -3.0), true)
	for sx in [-1, 1]:
		_box(root, Vector3(0.25, 3.4, 6.0), wall, Vector3(3.5 * sx, 1.8, 0), true)
		_box(root, Vector3(0.28, 0.5, 6.05), base, Vector3(3.5 * sx, 0.35, 0), false)
		_box(root, Vector3(2.0, 3.0, 0.08), glass, Vector3(2.5 * sx, 1.6, 3.0), true)
		_box(root, Vector3(0.2, 3.4, 0.2), post_m, Vector3(1.5 * sx, 1.8, 3.0), true)
		_box(root, Vector3(0.25, 3.4, 0.25), post_m, Vector3(3.5 * sx, 1.8, 3.0), true)
	_box(root, Vector3(3.0, 0.5, 0.08), glass, Vector3(0, 3.15, 3.0), false)
	_box(root, Vector3(8.6, 0.3, 7.6), roof_m, Vector3(0, 3.65, 0.2), false)
	# Sign above the roof
	var board := SignBuilder.make_board("OTO GALERİ", 6.4, 1.5, {"icon": "car", "icon_bg": Color(1, 1, 1),
		"board": Color(0.78, 0.12, 0.12), "border": Color(1.0, 0.8, 0.2), "text": Color(1, 1, 1)})
	board.position = Vector3(0, 4.5, 3.2)
	root.add_child(board)

	# Rotating display platform + car
	_platform = Node3D.new()
	_platform.position = Vector3(0, 0.1, -0.3)
	root.add_child(_platform)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.2
	cyl.bottom_radius = 2.3
	cyl.height = 0.3
	cyl.radial_segments = 20
	Props.add_mesh(_platform, cyl, Props.mat(Color(0.9, 0.9, 0.95), "", 0.3), Vector3(0, 0.15, 0))
	Props.add_box(_platform, Vector3(0.3, 0.02, 4.4), post_m, Vector3(0, 0.31, 0))
	_display = CarModel.new()
	_display.position = Vector3(0, 0.3, 0)
	_display.scale = Vector3.ONE * 0.85
	_platform.add_child(_display)
	_display.call("build", 1)

	var it := Interactable.new()
	it.prompt = "Galeri"
	it.radius = 4.0
	it.position = Vector3(0, 1.0, 2.5)
	it.interacted.connect(_on_dealer_interacted)
	root.add_child(it)


func _box(parent: Node3D, size: Vector3, m: Material, pos: Vector3, collide: bool) -> void:
	Props.add_box(parent, size, m, pos)
	if collide:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = pos
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		parent.add_child(body)


func _build_icon(parent: Node3D, pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	Props.add_box(n, Vector3(1.5, 0.4, 0.1), Props.mat(Color(0.9, 0.15, 0.15)), Vector3(0, -0.1, 0))
	Props.add_box(n, Vector3(0.8, 0.35, 0.1), Props.mat(Color(0.35, 0.6, 0.85)), Vector3(0.05, 0.2, 0))
	var wm := CylinderMesh.new()
	wm.top_radius = 0.22
	wm.bottom_radius = 0.22
	wm.height = 0.12
	wm.radial_segments = 10
	for sx in [-1, 1]:
		Props.add_mesh(n, wm, Props.mat(Color(0.1, 0.1, 0.12)), Vector3(0.5 * sx, -0.3, 0.02), Vector3(90, 0, 0))


func _process(dt: float) -> void:
	if _platform != null:
		_platform.rotation.y += dt * 0.6


# ---------------------------------------------------------------- shop
func _shop_items() -> Array:
	var items: Array = []
	var lvl := GameState.get_level("car_level")
	if lvl < 1:
		items.append({"id": "buy", "name": "Araba al", "desc": "Kendi küçük arabanı al!", "price": BUY_PRICE,
				"color": Color(0.9, 0.2, 0.2), "button": "Al"})
		_add_tractor(items)
		items.append(_trailer_item())
		return items
	for n in [2, 3, 4, 5]:
		var u: Dictionary = UPGRADES[n]
		var it := {"id": "up%d" % n, "name": u["name"], "desc": u["desc"], "price": u["price"],
				"color": CarModel.body_color(n)}
		if lvl >= n:
			it["disabled"] = true
			it["badge"] = "Tamamlandı"
			it["button"] = "Tamamlandı"
		elif lvl < n - 1:
			it["disabled"] = true
			it["badge"] = "Kilitli"
		else:
			it["button"] = "Yükselt"
			it["upgrade"] = true
		items.append(it)
	_add_tractor(items)
	items.append(_trailer_item())
	items.append({"id": "bring", "name": "Arabamı buraya getir", "desc": "Araban park yerine gelsin.", "price": 0,
			"color": Color(0.3, 0.75, 0.4), "button": "Getir"})
	return items


func _add_tractor(items: Array) -> void:
	var garden := get_tree().get_first_node_in_group("homestead")
	if garden != null and is_instance_valid(garden.tractor):
		items.insert(1,garden.dealer_item())


func trailer_owned() -> bool:
	var b: Variant = GameState.get_data("boat", {})
	if typeof(b) != TYPE_DICTIONARY:
		return false
	return bool((b as Dictionary).get("trailer_owned", false)) or bool((b as Dictionary).get("trailer", false))


func _trailer_item() -> Dictionary:
	var it := {"id": "trailer", "name": "Römork", "desc": "Kayığı arabana takıp taşırsın!", "price": TRAILER_PRICE,
			"color": Color(0.55, 0.6, 0.7), "icon": "trailer", "button": "Al"}
	if trailer_owned():
		it["disabled"] = true
		it["badge"] = "Sahipsin"
		it["button"] = "Sahipsin"
	elif GameState.get_level("car_level") < 1:
		it["disabled"] = true
		it["badge"] = "Kilitli"
		it["desc"] = "Önce araba al"
	return it


func _on_dealer_interacted(_p: Node) -> void:
	if driving:
		return
	UI.open_shop("Oto Galeri", _shop_items(), on_shop_select)


## Shop callback; also used by tests. ids: buy, up2..up5, bring.
func on_shop_select(id: String) -> void:
	if id == "tractor":
		var garden := get_tree().get_first_node_in_group("homestead")
		if garden != null:
			garden.buy_tractor()
		return
	var lvl := GameState.get_level("car_level")
	if id == "buy":
		if lvl >= 1:
			return
		if not GameState.spend_coins(BUY_PRICE, "car"):
			UI.toast("Yetersiz altın!", Color(1, 0.4, 0.3))
			return
		GameState.set_level("car_level", 1)
		_place_at_parking()
		_refresh_owned()
		_save_car()
		GameState.emit_event("buy", {"item": "car", "price": BUY_PRICE})
		GameState.emit_event("car_buy", {})
		UI.toast("Yeni araban hazır! Park yerinde.", Color(0.5, 1, 0.5))
	elif id == "trailer":
		if lvl < 1 or trailer_owned():
			return
		# one source of truth: the boat feature (when loaded) owns the purchase, so its in-memory state never overwrites it
		var bf := get_tree().get_first_node_in_group("boat_feature")
		if bf != null and bf.has_method("buy_trailer"):
			if not bool(bf.call("buy_trailer")):
				return
		else:
			if not GameState.spend_coins(TRAILER_PRICE, "trailer"):
				UI.toast("Yetersiz altın!", Color(1, 0.4, 0.3))
				return
			var raw: Variant = GameState.get_data("boat", {})
			var b: Dictionary = (raw as Dictionary).duplicate(true) if typeof(raw) == TYPE_DICTIONARY else {}
			b["trailer_owned"] = true
			b["trailer"] = true
			GameState.set_data("boat", b)
			GameState.emit_event("buy", {"item": "trailer", "price": TRAILER_PRICE})
		GameState.emit_event("trailer_buy", {})
		UI.toast("Römork senin!", Color(0.5, 1, 0.5))
	elif id.begins_with("up"):
		var n := int(id.substr(2))
		if not UPGRADES.has(n) or lvl != n - 1:
			return
		var price: int = UPGRADES[n]["price"]
		if not GameState.spend_coins(price, "car_upgrade"):
			UI.toast("Yetersiz altın!", Color(1, 0.4, 0.3))
			return
		GameState.set_level("car_level", n)
		vehicle.set_level(n)
		_refresh_owned()
		_save_car()
		GameState.emit_event("buy", {"item": "car_upgrade_%d" % n, "price": price})
		GameState.emit_event("car_upgrade", {"level": n})
		UI.toast("Araban Seviye %d oldu!" % n, Color(0.5, 1, 0.5))
		if n == 5:
			UI.celebrate("Süper Araba!", "Turbo ve neon hazır!")
	elif id == "bring":
		if lvl < 1:
			return
		if driving:
			UI.toast("Önce arabadan in!")
			return
		_place_at_parking()
		_save_car()
		UI.toast("Araban geldi!")
	UI.refresh_panel(_shop_items())


func _place_at_parking() -> void:
	var y := GameState.ground_y(PARK_XZ.x, PARK_XZ.y) + 0.3
	vehicle.place(Vector3(PARK_XZ.x, y, PARK_XZ.y), PARK_YAW)


func _save_car() -> void:
	var p := vehicle.global_position
	GameState.set_data("car", {
		"owned": is_owned(),
		"color": CarModel.body_color(maxi(1, GameState.get_level("car_level"))).to_html(false),
		"x": p.x, "y": p.y, "z": p.z, "yaw": vehicle.rotation.y,
	})


# ---------------------------------------------------------------- enter / exit
func _on_car_interacted(_p: Node) -> void:
	enter_car()


func enter_car() -> void:
	if driving or not is_owned():
		return
	_player = GameState.get_player()
	if _player == null:
		return
	_rig = get_tree().get_first_node_in_group("camera_rig") as Node3D
	_refresh_legend()
	driving = true
	_enter_time = Time.get_ticks_msec() / 1000.0
	_set_player_active(false)
	if _player.has_method("teleport"):
		_player.call("teleport", vehicle.global_position + Vector3(0, 0.5, 0))
	else:
		_player.global_position = vehicle.global_position + Vector3(0, 0.5, 0)
	vehicle.set_driving(true)
	if _rig != null:
		_rig.set("target", vehicle)
	GameState.set_interaction_prompt("Arabadan in (E)")
	GameState.emit_event("car_enter", {})


func exit_car() -> void:
	if not driving:
		return
	driving = false
	vehicle.set_driving(false)
	var pos := find_exit_point()
	_set_player_active(true)
	if _player != null:
		if _player.has_method("teleport"):
			_player.call("teleport", pos)
		else:
			_player.global_position = pos
	if _rig != null:
		_rig.set("target", _player)
	GameState.set_interaction_prompt("")
	GameState.emit_event("car_exit", {})
	_save_car()
	GameState.save_game()


## Güvenli iniş noktası: sol, sağ, sonra arka; her adayda çarpışma + su kontrolü.
## Hiçbiri uygun değilse araç üstü (hafif yukarıda) döner.
func find_exit_point() -> Vector3:
	var b := vehicle.global_transform.basis
	var c := vehicle.global_position
	var cands: Array[Vector3] = [-b.x * 2.4, b.x * 2.4, -b.x * 3.2, b.x * 3.2, b.z * 3.6, -b.z * 3.6]
	for off in cands:
		var pos := c + off
		pos.y = GameState.ground_y(pos.x, pos.z) + 0.2
		if _exit_ok(pos):
			return pos
	return c + Vector3(0, 1.6, 0)


func _exit_ok(pos: Vector3) -> bool:
	var gy := GameState.ground_y(pos.x, pos.z)
	if gy < -0.3:
		return false   # su / çok alçak
	if absf(gy - vehicle.global_position.y) > 1.8:
		return false   # uçurum ya da dik yamaç
	var space := vehicle.get_world_3d().direct_space_state
	var shp := CapsuleShape3D.new()
	shp.radius = 0.4
	shp.height = 1.4
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shp
	q.transform = Transform3D(Basis.IDENTITY, pos + Vector3(0, 0.95, 0))
	q.collision_mask = 1 | 4 | 16
	q.exclude = [vehicle.get_rid()]
	if not space.intersect_shape(q, 1).is_empty():
		return false
	# araba ile aradaki yol açık mı (duvarın öte yanına inme)
	var from := vehicle.global_position + Vector3(0, 1.0, 0)
	var rq := PhysicsRayQueryParameters3D.create(from, pos + Vector3(0, 1.0, 0), 1 | 4)
	rq.exclude = [vehicle.get_rid()]
	return space.intersect_ray(rq).is_empty()


func _set_player_active(on: bool) -> void:
	if _player == null:
		return
	if _player.has_method("set_controls_enabled"):
		_player.call("set_controls_enabled", on, "car")
	else:
		_player.set_physics_process(on)
	if _player.has_method("set_body_visible"):
		_player.call("set_body_visible", on)
	else:
		(_player as Node3D).visible = on
		if not on:
			_player_cols.clear()
			for c in _player.find_children("*", "CollisionShape3D", true, false):
				var cs := c as CollisionShape3D
				if not cs.disabled:
					_player_cols.append(cs)
					cs.set_deferred("disabled", true)
		else:
			for cs in _player_cols:
				if is_instance_valid(cs):
					cs.set_deferred("disabled", false)
			_player_cols.clear()


func _physics_process(dt: float) -> void:
	if not driving:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if Input.is_action_just_pressed("interact") and now - _enter_time > 0.4 and not UI.is_panel_open():
		exit_car()
		return
	# keep the exit hint visible (player may clear the prompt)
	_prompt_t += dt
	if _prompt_t > 0.2:
		_prompt_t = 0.0
		GameState.set_interaction_prompt("Arabadan in (E)")
	# Oyuncu gövdesi arabayla senkron (görünmez): hayvan/çiftlik/kuş sesi doğru konumu görsün.
	if _player != null and is_instance_valid(_player):
		_player.global_position = vehicle.global_position + Vector3(0, 0.5, 0)
	_save_t += dt
	if _save_t > 3.0:
		_save_t = 0.0
		_save_car()
