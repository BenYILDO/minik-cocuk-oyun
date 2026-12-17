extends Node3D
## Dog feature root: pet shop, kennel (3 levels), bowls, persistent dog data, shop/menu logic.
## Persistent dict (GameState data "dog"): owned, name, color, hunger, thirst (100 = full), happiness,
## bond_xp, bowl_food, bowl_water (0..100), last_update. Kennel level lives in level key "doghouse_level".

const Props := preload("res://scripts/world/props.gd")
const DogScript := preload("res://scripts/features/dog/dog.gd")
const DogModel := preload("res://scripts/features/dog/dog_model.gd")
const Layout := preload("res://scripts/core/layout.gd")
const SignBuilder := preload("res://scripts/core/sign_builder.gd")

const SHOP_POS := Vector3(Layout.PET_SHOP.x, 0, Layout.PET_SHOP.y)
const KENNEL_POS := Vector3(Layout.KENNEL.x, 0, Layout.KENNEL.y)
const BOWL_POS := Vector3(Layout.BOWLS.x, 0, Layout.BOWLS.y)
const NAMES := ["Karabaş", "Boncuk", "Pamuk", "Zeytin", "Fındık", "Tarçın"]
const COLORS := [["brown", "Kahverengi"], ["cream", "Krem"], ["black", "Siyah"], ["white", "Beyaz"]]
const KENNEL_PRICES := [200, 400, 800]
const DOG_PRICE := 250
const BOND_STEPS := [0, 50, 150, 300, 600]
const TRICKS := [
	{"id": "sit", "lvl": 2, "name": "Otur"},
	{"id": "jump", "lvl": 3, "name": "Zıpla"},
	{"id": "fetch", "lvl": 4, "name": "Top getir"},
	{"id": "dance", "lvl": 5, "name": "Dans"},
]
const DECAY_PERIOD := 20.0        # -1 hunger/thirst per 20 s of play
const OFFLINE_PER_HOUR := 10.0

var d: Dictionary = {}
var dog: CharacterBody3D
var _shop: Node3D
var _window_puppy: Node3D
var _kennel_root: Node3D
var _kennel_spot: Node3D
var _kennel_origin: Vector3
var _plate_label: Label3D
var _bowls_root: Node3D
var _bowl_fill: Dictionary = {}
var _bowl_ground: Vector3
var _decay_t: float = 0.0
var _save_t: float = 0.0
var _happy_t: float = 0.0
var _shop_open: bool = false
var _kennel_built_level: int = -1


func _ready() -> void:
	add_to_group("dog_feature")
	_load_data()
	_build_shop()
	_kennel_origin = _grounded(KENNEL_POS)
	_bowl_ground = _grounded(BOWL_POS)
	_refresh_world()


func _exit_tree() -> void:
	if not d.is_empty():
		d["last_update"] = GameState.now()
		GameState.set_data("dog", d)


# ---------------------------------------------------------------- data
func _grounded(p: Vector3) -> Vector3:
	return Vector3(p.x, GameState.ground_y(p.x, p.z), p.z)


func _load_data() -> void:
	var stored: Variant = GameState.get_data("dog", null)
	if typeof(stored) == TYPE_DICTIONARY:
		d = stored
	else:
		d = {}
	var defaults := {"owned": false, "name": "Boncuk", "color": "brown", "hunger": 100.0, "thirst": 100.0,
			"happiness": 80.0, "bond_xp": 0, "bowl_food": 0.0, "bowl_water": 0.0, "last_update": GameState.now()}
	for k in defaults:
		if not d.has(k):
			d[k] = defaults[k]
	if bool(d["owned"]):
		var elapsed := clampf(GameState.now() - float(d["last_update"]), 0.0, 3.0 * 86400.0)
		var loss := elapsed / 3600.0 * OFFLINE_PER_HOUR
		d["hunger"] = maxf(10.0, float(d["hunger"]) - loss)
		d["thirst"] = maxf(10.0, float(d["thirst"]) - loss)
		d["happiness"] = maxf(20.0, float(d["happiness"]) - loss * 0.5)
	d["last_update"] = GameState.now()
	GameState.set_data("dog", d)


func owned() -> bool:
	return bool(d.get("owned", false))


func kennel_level() -> int:
	return GameState.get_level("doghouse_level")


func bond_level() -> int:
	var xp := int(d.get("bond_xp", 0))
	var lv := 1
	for i in BOND_STEPS.size():
		if xp >= BOND_STEPS[i]:
			lv = i + 1
	return lv


func add_stat(key: String, amount: float) -> void:
	d[key] = clampf(float(d.get(key, 0.0)) + amount, 0.0, 100.0)


func add_bond(n: int) -> void:
	var before := bond_level()
	d["bond_xp"] = int(d.get("bond_xp", 0)) + n
	var after := bond_level()
	if after > before:
		if dog != null:
			dog.model.hat_on = after >= 5
		var unlock := ""
		for t in TRICKS:
			if int(t["lvl"]) == after:
				unlock = "Yeni numara: %s!" % t["name"]
		UI.celebrate("Sadakat seviye %d!" % after, "%s seni çok seviyor. %s" % [d["name"], unlock])


func _process(delta: float) -> void:
	if not owned():
		return
	_decay_t += delta
	while _decay_t >= DECAY_PERIOD:
		_decay_t -= DECAY_PERIOD
		_decay_once()
	_save_t += delta
	if _save_t > 10.0:
		_save_t = 0.0
		d["last_update"] = GameState.now()
		GameState.set_data("dog", d)


func _decay_once() -> void:
	add_stat("hunger", -1.0)
	add_stat("thirst", -1.0)
	_happy_t += 1.0
	var h := float(d["hunger"])
	var t := float(d["thirst"])
	if _happy_t >= 3.0 or h < 20.0 or t < 20.0:
		_happy_t = 0.0
		add_stat("happiness", -1.0 if (h > 20.0 and t > 20.0) else -2.0)


## Test helper: simulate `seconds` of play time.
func debug_tick(seconds: float) -> void:
	var n := int(seconds / DECAY_PERIOD)
	for i in n:
		_decay_once()


# ---------------------------------------------------------------- world refresh
func _refresh_world() -> void:
	if _window_puppy != null:
		_window_puppy.visible = not owned()
	if not owned():
		return
	if _bowls_root == null:
		_build_bowls()
	_update_bowls()
	_refresh_kennel()
	if dog == null:
		_spawn_dog()


func _spawn_dog() -> void:
	dog = DogScript.new()
	dog.feature = self
	add_child(dog)
	var p := GameState.get_player()
	if p != null:
		dog.teleport_behind_player()
	else:
		dog.global_position = _grounded(SHOP_POS) + Vector3(0, 0.5, 5)


## "Çağır" button / C key: toggles the dog coming to the player. Returns true if it is now following.
func call_dog() -> bool:
	if not owned() or dog == null:
		return false
	var on: bool = dog.call_to_player()
	if on:
		Sfx.play("whistle", dog.global_position)
		UI.toast("Gel %s, gel kuçu kuçu!" % str(d["name"]), Color(1.0, 0.9, 0.6))
	return on


func set_dog_name(n: String) -> void:
	d["name"] = n
	GameState.set_data("dog", d)
	if dog != null:
		dog.apply_look()
	if _plate_label != null:
		_plate_label.text = n


func set_dog_color(c: String) -> void:
	d["color"] = c
	GameState.set_data("dog", d)
	if dog != null:
		dog.apply_look()


# ---------------------------------------------------------------- shop logic
func _shop_items() -> Array:
	var lvl := kennel_level()
	var has := owned()
	var items: Array = []
	items.append({"id": "puppy", "name": "Yavru köpek", "desc": "Sevimli bir arkadaş! Adını sen seçersin.",
			"price": DOG_PRICE, "color": Color(1.0, 0.75, 0.4), "disabled": has, "badge": "Sahipsin" if has else ""})
	var kdesc := "Önce yavru köpek al."
	var kname := "Köpek kulübesi"
	var kprice := 0
	var kbadge := ""
	if has:
		if lvl >= 3:
			kdesc = "Kulübe en üst seviyede!"
			kbadge = "Seviye 3"
		else:
			kprice = KENNEL_PRICES[lvl]
			kname = "Köpek kulübesi Sv.%d" % (lvl + 1)
			kdesc = ["Basit ahşap kulübe.", "Boyalı çatı, isim tabelası ve yastık.", "Lüks ev: bayrak, veranda ve oyuncak kutusu!"][lvl]
	items.append({"id": "kennel", "name": kname, "desc": kdesc, "price": kprice, "color": Color(0.7, 0.5, 0.3),
			"disabled": (not has) or lvl >= 3, "upgrade": true, "badge": kbadge})
	items.append({"id": "food", "name": "Mama torbası (5 öğün)", "desc": "Çantanda: %d mama" % GameState.get_count("dog_food"),
			"price": 15, "color": Color(0.85, 0.55, 0.25)})
	items.append({"id": "ball", "name": "Top oyuncak", "desc": "Köpeğinle top oyna! Çantanda: %d" % GameState.get_count("toy_ball"),
			"price": 20, "color": Color(0.95, 0.3, 0.25)})
	return items


func open_shop() -> void:
	UI.open_shop("Evcil Hayvan Dükkanı", _shop_items(), Callable(self, "_on_shop_select"))


func _on_shop_select(id: String) -> void:
	if buy_item(id):
		UI.refresh_panel(_shop_items())
		if id == "puppy":
			UI.close_panels()
			call_deferred("_ask_name")


## Returns true if purchased.
func buy_item(id: String) -> bool:
	match id:
		"puppy":
			if owned():
				return false
			if not GameState.spend_coins(DOG_PRICE, "dog"):
				UI.toast("Yetersiz altın!", Color(1, 0.6, 0.5))
				return false
			d["owned"] = true
			d["hunger"] = 100.0
			d["thirst"] = 100.0
			d["happiness"] = 90.0
			d["last_update"] = GameState.now()
			GameState.set_data("dog", d)
			GameState.emit_event("buy", {"item": "dog", "price": DOG_PRICE})
			GameState.emit_event("dog_buy", {})
			_refresh_world()
			UI.toast("Yavru köpeğin geldi! Hoş geldin!", Color(1.0, 0.9, 0.5))
			return true
		"kennel":
			var lvl := kennel_level()
			if not owned() or lvl >= 3:
				return false
			var price: int = KENNEL_PRICES[lvl]
			if not GameState.spend_coins(price, "doghouse"):
				UI.toast("Yetersiz altın!", Color(1, 0.6, 0.5))
				return false
			GameState.set_level("doghouse_level", lvl + 1)
			GameState.emit_event("buy", {"item": "doghouse", "price": price})
			GameState.emit_event("doghouse_upgrade", {"level": lvl + 1})
			_refresh_kennel()
			UI.toast("Köpek kulübesi seviye %d!" % (lvl + 1), Color(0.7, 1.0, 0.7))
			return true
		"food":
			if not GameState.spend_coins(15, "dog_food"):
				UI.toast("Yetersiz altın!", Color(1, 0.6, 0.5))
				return false
			GameState.add_item("dog_food", 5)
			GameState.emit_event("buy", {"item": "dog_food", "price": 15})
			UI.toast("+5 mama", Color(1.0, 0.85, 0.5))
			return true
		"ball":
			if not GameState.spend_coins(20, "toy_ball"):
				UI.toast("Yetersiz altın!", Color(1, 0.6, 0.5))
				return false
			GameState.add_item("toy_ball", 1)
			GameState.emit_event("buy", {"item": "toy_ball", "price": 20})
			UI.toast("Top oyuncak aldın!", Color(1.0, 0.6, 0.5))
			return true
	return false


func _ask_name() -> void:
	var opts: Array = []
	for n in NAMES:
		opts.append({"id": n, "text": n})
	UI.open_dialog("Köpeğinin adı ne olsun?", "Bir isim seç:", opts, Callable(self, "_on_name_picked"))


func _on_name_picked(id: String) -> void:
	set_dog_name(id)
	call_deferred("_ask_color")


func _ask_color() -> void:
	var opts: Array = []
	for c in COLORS:
		opts.append({"id": c[0], "text": c[1]})
	UI.open_dialog("%s'in tüyü hangi renk?" % d["name"], "Bir renk seç:", opts, Callable(self, "_on_color_picked"))


func _on_color_picked(id: String) -> void:
	set_dog_color(id)
	UI.toast("%s çok mutlu!" % d["name"], Color(1.0, 0.9, 0.6))


# ---------------------------------------------------------------- dog menu
func _hearts(n: int) -> String:
	return "♥".repeat(n) + "♡".repeat(5 - n)


func _menu_items() -> Array:
	var lv := bond_level()
	var xp := int(d["bond_xp"])
	var nxt := ""
	if lv < 5:
		nxt = "Sonraki seviye: %d puan" % BOND_STEPS[lv]
	else:
		nxt = "En üst seviye!"
	var items: Array = []
	items.append({"id": "info", "name": "%s - Sadakat %d" % [d["name"], lv], "desc": "%d puan. %s" % [xp, nxt],
			"price": 0, "color": Color(1.0, 0.5, 0.65), "disabled": true, "badge": _hearts(lv)})
	items.append({"id": "pet", "name": "Sev", "desc": "Sevgi dolu bir okşama.", "price": 0, "button": "Sev",
			"color": Color(1.0, 0.6, 0.7)})
	var food := GameState.get_count("dog_food")
	items.append({"id": "feed", "name": "Mama ver", "desc": "Çantanda %d mama var." % food, "price": 0,
			"button": "Ver", "color": Color(0.85, 0.55, 0.25), "disabled": food <= 0})
	items.append({"id": "water", "name": "Su ver", "desc": "Taze su, bedava!", "price": 0, "button": "Ver",
			"color": Color(0.35, 0.65, 1.0)})
	var balls := GameState.get_count("toy_ball")
	items.append({"id": "ball", "name": "Top at", "desc": "Top oyuncak gerekli." if balls <= 0 else "Topu at, %s getirsin!" % d["name"],
			"price": 0, "button": "At", "color": Color(0.95, 0.3, 0.25), "disabled": balls <= 0})
	for t in TRICKS:
		var locked: bool = lv < int(t["lvl"])
		if t["id"] == "fetch" and balls <= 0 and not locked:
			continue
		items.append({"id": "trick_" + str(t["id"]), "name": str(t["name"]),
				"desc": ("Sadakat %d. seviyede açılır." % int(t["lvl"])) if locked else "%s numarası yapsın!" % t["name"],
				"price": 0, "button": "Yap", "color": Color(0.6, 0.5, 1.0), "disabled": locked,
				"badge": "Kilitli" if locked else ""})
	return items


func open_dog_menu() -> void:
	if not owned():
		return
	UI.open_shop(str(d["name"]), _menu_items(), Callable(self, "_on_menu_select"))


func _on_menu_select(id: String) -> void:
	if not owned() or dog == null:
		return
	var nm := str(d["name"])
	match id:
		"pet":
			pet()
			UI.refresh_panel(_menu_items())
		"feed":
			if float(d["hunger"]) >= 95.0:
				UI.toast("%s tok!" % nm)
			elif GameState.remove_item("dog_food", 1):
				add_stat("hunger", 40.0)
				add_stat("happiness", 6.0)
				add_bond(6)
				GameState.emit_event("dog_feed", {})
				UI.toast("%s çok mutlu!" % nm, Color(1.0, 0.9, 0.6))
				dog.start_eat_menu()
			else:
				UI.toast("Mama torban boş!")
			UI.refresh_panel(_menu_items())
		"water":
			if float(d["thirst"]) >= 95.0:
				UI.toast("%s susamamış." % nm)
			else:
				add_stat("thirst", 40.0)
				add_stat("happiness", 3.0)
				add_bond(3)
				GameState.emit_event("dog_water", {})
				UI.toast("%s suyunu içti!" % nm, Color(0.6, 0.85, 1.0))
				dog.start_eat_menu()
			UI.refresh_panel(_menu_items())
		"ball":
			UI.close_panels()
			throw_ball()
		_:
			if id.begins_with("trick_"):
				UI.close_panels()
				do_trick(id.substr(6))


func pet() -> void:
	if dog == null:
		return
	add_stat("happiness", 8.0)
	add_bond(4)
	GameState.emit_event("dog_pet", {})
	dog.start_pet()
	_hearts_fx(dog.global_position + Vector3(0, 0.9, 0))
	dog.model.bark() if randf() < 0.3 else null
	UI.toast("%s çok mutlu!" % d["name"], Color(1.0, 0.75, 0.85))


func do_trick(trick: String) -> void:
	if dog == null:
		return
	var lv := bond_level()
	for t in TRICKS:
		if t["id"] == trick and lv < int(t["lvl"]):
			return
	if trick == "fetch":
		if throw_ball():
			GameState.emit_event("dog_trick", {"trick": "fetch"})
		return
	dog.do_trick(trick)
	add_stat("happiness", 4.0)
	add_bond(3)
	GameState.emit_event("dog_trick", {"trick": trick})
	UI.toast("%s harika!" % d["name"], Color(0.8, 0.9, 1.0))


func throw_ball() -> bool:
	var p := GameState.get_player()
	if p == null or dog == null:
		return false
	if GameState.get_count("toy_ball") <= 0:
		UI.toast("Top oyuncak gerekli!")
		return false
	var f: Vector3 = dog._player_forward(p)
	var ball := RigidBody3D.new()
	ball.collision_layer = 4
	ball.collision_mask = 1 | 2 | 4 | 16 | 32
	ball.mass = 0.2
	ball.linear_damp = 0.25
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.55
	pm.friction = 0.7
	ball.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.14
	cs.shape = sh
	ball.add_child(cs)
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	sm.radial_segments = 12
	sm.rings = 6
	Props.add_mesh(ball, sm, Props.mat(Color(0.95, 0.25, 0.2)), Vector3.ZERO)
	var band := TorusMesh.new()
	band.inner_radius = 0.125
	band.outer_radius = 0.145
	band.rings = 12
	band.ring_segments = 4
	Props.add_mesh(ball, band, Props.mat(Color(1.0, 0.95, 0.4)), Vector3.ZERO)
	add_child(ball)
	ball.global_position = p.global_position + f * 0.9 + Vector3(0, 1.2, 0)
	ball.linear_velocity = f * 8.0 + Vector3(0, 4.5, 0)
	get_tree().create_timer(30.0).timeout.connect(func() -> void:
		if is_instance_valid(ball):
			ball.queue_free())
	dog.start_fetch(ball)
	GameState.emit_event("dog_ball_throw", {})
	return true


func on_fetch_done() -> void:
	add_stat("happiness", 8.0)
	add_bond(4)
	_hearts_fx(dog.global_position + Vector3(0, 0.9, 0))
	UI.toast("%s topu getirdi! Çok mutlu!" % d["name"], Color(1.0, 0.85, 0.5))


func _hearts_fx(pos: Vector3) -> void:
	for i in 4:
		var h := Node3D.new()
		var a := randf() * TAU
		var col := Props.mat_emissive(Color(1.0, 0.3, 0.5), 0.8)
		for sx in [-1.0, 1.0]:
			var sm := SphereMesh.new()
			sm.radius = 0.055
			sm.height = 0.11
			sm.radial_segments = 8
			sm.rings = 4
			Props.add_mesh(h, sm, col, Vector3(sx * 0.04, 0.03, 0))
		var cone := PrismMesh.new()
		cone.size = Vector3(0.17, 0.12, 0.06)
		Props.add_mesh(h, cone, col, Vector3(0, -0.03, 0), Vector3(0, 0, 180))
		add_child(h)
		h.global_position = pos + Vector3(sin(a) * 0.25, 0, cos(a) * 0.25)
		h.scale = Vector3.ONE * 0.1
		var tw := h.create_tween()
		tw.set_parallel(true)
		tw.tween_property(h, "position:y", h.position.y + 1.0, 1.3).set_delay(float(i) * 0.12)
		tw.tween_property(h, "scale", Vector3.ONE * 1.6, 0.4).set_delay(float(i) * 0.12)
		tw.chain().tween_property(h, "scale", Vector3.ZERO, 0.3)
		tw.chain().tween_callback(h.queue_free)


# ---------------------------------------------------------------- positions for the dog AI
func kennel_pos() -> Vector3:
	return _kennel_origin


func kennel_door_out() -> Vector3:
	return _kennel_origin + Vector3(0, 0, 2.1)


func kennel_door_in() -> Vector3:
	return _kennel_origin + Vector3(0, 0, 0.5)


func kennel_inside() -> Vector3:
	var y := 0.12 if kennel_level() >= 2 else 0.04
	return _kennel_origin + Vector3(0, y, -0.2)


func kennel_yaw() -> float:
	return 0.0


func is_inside_kennel(p: Vector3) -> bool:
	var l := p - _kennel_origin
	return absf(l.x) < 1.0 and l.z < 1.1 and l.z > -1.15


func bowl_pos(kind: String) -> Vector3:
	return _bowl_ground + Vector3(-0.5 if kind == "food" else 0.5, 0, 0)


func consume_bowl(kind: String) -> void:
	if kind == "food":
		d["bowl_food"] = maxf(0.0, float(d["bowl_food"]) - 25.0)
		add_stat("hunger", 30.0)
		add_stat("happiness", 3.0)
		UI.toast("%s karnını doyurdu!" % d["name"], Color(1.0, 0.9, 0.6))
	else:
		d["bowl_water"] = maxf(0.0, float(d["bowl_water"]) - 20.0)
		add_stat("thirst", 30.0)
		add_stat("happiness", 2.0)
	_update_bowls()
	GameState.set_data("dog", d)


# ---------------------------------------------------------------- bowls
func _build_bowls() -> void:
	_bowls_root = Node3D.new()
	_bowls_root.position = _bowl_ground
	add_child(_bowls_root)
	# woven mat
	Props.add_box(_bowls_root, Vector3(1.7, 0.03, 0.8), Props.mat(Color(0.65, 0.45, 0.3)), Vector3(0, 0.015, 0))
	for kind in ["food", "water"]:
		var x := -0.5 if kind == "food" else 0.5
		var col := Color(0.9, 0.3, 0.3) if kind == "food" else Color(0.3, 0.6, 0.95)
		var cm := CylinderMesh.new()
		cm.top_radius = 0.26
		cm.bottom_radius = 0.19
		cm.height = 0.14
		cm.radial_segments = 14
		Props.add_mesh(_bowls_root, cm, Props.mat(col), Vector3(x, 0.1, 0))
		var rim := TorusMesh.new()
		rim.inner_radius = 0.235
		rim.outer_radius = 0.275
		rim.rings = 14
		rim.ring_segments = 5
		Props.add_mesh(_bowls_root, rim, Props.mat(col.lightened(0.3)), Vector3(x, 0.17, 0))
		var fm := CylinderMesh.new()
		fm.top_radius = 0.235
		fm.bottom_radius = 0.235
		fm.height = 0.04
		fm.radial_segments = 14
		var fcol := Color(0.55, 0.32, 0.15) if kind == "food" else Color(0.35, 0.75, 1.0)
		var fmat: Material = Props.mat(fcol) if kind == "food" else Props.mat_emissive(fcol, 0.25)
		var fi := Props.add_mesh(_bowls_root, fm, fmat, Vector3(x, 0.1, 0))
		_bowl_fill[kind] = fi
		# bone / drop icon sticks
		if kind == "food":
			_bone(_bowls_root, Vector3(x, 0.02, 0.45), 0.5, 0.0)
		var it := Interactable.new()
		it.prompt = "Mama koy" if kind == "food" else "Su koy"
		it.radius = 0.75
		it.position = Vector3(x, 0.3, 0.1)
		it.interacted.connect(_on_bowl_use.bind(kind))
		_bowls_root.add_child(it)
	_update_bowls()


func _update_bowls() -> void:
	for kind in _bowl_fill:
		var frac := clampf(float(d.get("bowl_food" if kind == "food" else "bowl_water", 0.0)) / 100.0, 0.0, 1.0)
		var fi: MeshInstance3D = _bowl_fill[kind]
		fi.visible = frac > 0.01
		fi.position.y = 0.06 + frac * 0.11
		fi.scale = Vector3(1.0, 1.0, 1.0)


func _on_bowl_use(_player: Node, kind: String) -> void:
	fill_bowl(kind)


func fill_bowl(kind: String) -> bool:
	var nm := str(d["name"])
	if kind == "food":
		if float(d["bowl_food"]) > 60.0:
			UI.toast("Mama kabı dolu!")
			return false
		if not GameState.remove_item("dog_food", 1):
			UI.toast("Mama torban boş! Dükkandan al.", Color(1.0, 0.8, 0.6))
			return false
		d["bowl_food"] = minf(100.0, float(d["bowl_food"]) + 50.0)
		GameState.emit_event("dog_feed", {})
		UI.toast("%s için mama koydun!" % nm, Color(1.0, 0.9, 0.6))
	else:
		if float(d["bowl_water"]) > 80.0:
			UI.toast("Su kabı dolu!")
			return false
		d["bowl_water"] = 100.0
		GameState.emit_event("dog_water", {})
		UI.toast("%s için su koydun!" % nm, Color(0.6, 0.85, 1.0))
	add_stat("happiness", 2.0)
	_update_bowls()
	GameState.set_data("dog", d)
	return true


# ---------------------------------------------------------------- shared builders
func _box(parent: Node3D, size: Vector3, c: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return Props.add_box(parent, size, Props.mat(c), pos, rot)


func _cyl(parent: Node3D, r: float, h: float, c: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, seg: int = 14) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = seg
	return Props.add_mesh(parent, cm, Props.mat(c), pos, rot)


func _sph(parent: Node3D, r: float, c: Color, pos: Vector3) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	return Props.add_mesh(parent, sm, Props.mat(c), pos)


func _bone(parent: Node3D, pos: Vector3, length: float, rot_z_deg: float, col: Color = Color(1.0, 0.96, 0.85)) -> Node3D:
	var b := Node3D.new()
	b.position = pos
	b.rotation_degrees = Vector3(0, 0, rot_z_deg)
	parent.add_child(b)
	var r := length * 0.1
	_cyl(b, r, length, col, Vector3.ZERO, Vector3(0, 0, 90), 8)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			_sph(b, r * 1.5, col, Vector3(sx * length * 0.5, sy * r * 1.1, 0))
	return b


func _paw(parent: Node3D, pos: Vector3, scale: float, col: Color) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	var pad := _cyl(n, 0.2 * scale, 0.03, col, Vector3(0, -0.07 * scale, 0), Vector3(90, 0, 0), 14)
	pad.scale = Vector3(1.15, 1.0, 0.9)
	for i in 4:
		var a := lerpf(-0.95, 0.95, float(i) / 3.0)
		var tx := sin(a) * 0.3 * scale
		var ty := 0.1 * scale + cos(a) * 0.17 * scale
		_cyl(n, 0.075 * scale, 0.03, col, Vector3(tx, ty, 0), Vector3(90, 0, 0), 10)
	return n


func _label(parent: Node3D, text: String, pos: Vector3, px: float, col: Color, fsize: int = 64, outline: int = 0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.pixel_size = px
	l.font_size = fsize
	l.modulate = col
	l.outline_size = outline
	l.outline_modulate = Color(0.1, 0.05, 0.02)
	l.position = pos
	l.double_sided = false
	parent.add_child(l)
	return l


func _interactable(parent: Node3D, pos: Vector3, prompt: String, radius: float, cb: Callable) -> Interactable:
	var it := Interactable.new()
	it.prompt = prompt
	it.radius = radius
	it.position = pos
	it.interacted.connect(cb)
	parent.add_child(it)
	return it


# ---------------------------------------------------------------- pet shop
func _build_shop() -> void:
	var gp := _grounded(SHOP_POS)
	_shop = Node3D.new()
	_shop.name = "PetShop"
	add_child(_shop)
	_shop.position = gp
	# front (counter, sign, door) faces the town square
	_shop.rotation.y = Layout.PET_SHOP_YAW
	var wall := Color(1.0, 0.78, 0.55)
	var trim := Color(0.95, 0.5, 0.35)
	var roofc := Color(0.25, 0.7, 0.75)
	# foundation + walls
	_box(_shop, Vector3(6.4, 1.4, 4.9), Color(0.7, 0.68, 0.64), Vector3(0, -0.2, 0))
	_box(_shop, Vector3(6.0, 3.0, 4.5), wall, Vector3(0, 1.5, 0))
	_box(_shop, Vector3(6.15, 0.25, 4.65), trim, Vector3(0, 0.12, 0))
	_box(_shop, Vector3(6.15, 0.2, 4.65), trim, Vector3(0, 3.0, 0))
	Props.add_box_collider(_shop, Vector3(6.2, 3.6, 4.7), Vector3(0, 1.5, 0))
	# roof (ridge along X)
	var pm := PrismMesh.new()
	pm.size = Vector3(5.3, 1.7, 6.8)
	var roof := Props.add_mesh(_shop, pm, Props.mat(roofc), Vector3(0, 3.95, 0), Vector3(0, 90, 0))
	roof.name = "Roof"
	# chimney-ish bone on the ridge
	_bone(_shop, Vector3(0, 4.95, 0.0), 1.0, 0.0)
	# door
	_box(_shop, Vector3(1.2, 2.1, 0.12), Color(0.55, 0.33, 0.2), Vector3(1.7, 1.05, 2.28))
	_box(_shop, Vector3(1.0, 1.9, 0.14), Color(0.8, 0.55, 0.3), Vector3(1.7, 1.0, 2.3))
	_sph(_shop, 0.06, Color(1.0, 0.85, 0.2), Vector3(1.4, 1.0, 2.4))
	_box(_shop, Vector3(0.6, 0.5, 0.14), Color(0.6, 0.85, 1.0), Vector3(1.7, 1.55, 2.32))
	# awning (stripes)
	for i in 8:
		var sc := Color(0.95, 0.3, 0.35) if i % 2 == 0 else Color(1.0, 0.97, 0.9)
		_box(_shop, Vector3(0.75, 0.08, 1.1), sc, Vector3(-2.65 + float(i) * 0.76, 2.5, 2.8), Vector3(18, 0, 0))
	# sign above awning: board with name + paw
	var tabela := SignBuilder.make_board("PET SHOP", 4.6, 1.05, {"icon": "dog", "icon_bg": Color(1, 1, 1),
		"board": Color(0.55, 0.22, 0.7), "border": Color(1.0, 0.85, 0.3), "text": Color(1, 1, 1)})
	tabela.position = Vector3(0.3, 3.25, 2.85)
	_shop.add_child(tabela)
	# bones on the walls + along the front
	_bone(_shop, Vector3(-3.1, 1.2, 1.0), 0.9, 90.0)
	_bone(_shop, Vector3(3.1, 1.2, 1.0), 0.9, 90.0)
	_bone(_shop, Vector3(-3.1, 2.1, 1.0), 0.7, 60.0, Color(1.0, 0.85, 0.6))
	for i in 4:
		_bone(_shop, Vector3(-3.0 + float(i) * 0.6, 0.12, 3.9 + 0.0), 0.4, 0.0, Color(1.0, 0.96, 0.85))
	# window display case with the puppy
	_box(_shop, Vector3(2.2, 0.5, 1.1), Color(0.55, 0.33, 0.2), Vector3(-1.7, 0.25, 2.85))
	_box(_shop, Vector3(2.4, 0.08, 1.2), Color(1.0, 0.8, 0.45), Vector3(-1.7, 0.52, 2.85))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.85, 0.95, 1.0, 0.1)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	var gbox := BoxMesh.new()
	gbox.size = Vector3(2.4, 1.25, 1.2)
	Props.add_mesh(_shop, gbox, glass, Vector3(-1.7, 1.2, 2.85))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(_shop, Vector3(0.07, 1.3, 0.07), Color(0.95, 0.5, 0.35), Vector3(-1.7 + sx * 1.2, 1.2, 2.85 + sz * 0.6))
	_box(_shop, Vector3(2.5, 0.07, 1.3), Color(0.95, 0.5, 0.35), Vector3(-1.7, 1.85, 2.85))
	_window_puppy = Node3D.new()
	_shop.add_child(_window_puppy)
	_window_puppy.position = Vector3(-1.7, 0.56, 2.85)
	var wp := DogModel.new()
	wp.anim = "sit"
	wp.color_id = "cream"
	_window_puppy.add_child(wp)
	_window_puppy.scale = Vector3.ONE * 0.8
	_window_puppy.rotation.y = 0.3
	_box(_shop, Vector3(0.6, 0.3, 0.05), Color(1.0, 0.95, 0.8), Vector3(-0.9, 0.75, 3.46))
	_label(_shop, "200", Vector3(-0.9, 0.75, 3.5), 0.004, Color(0.4, 0.2, 0.1), 64)
	# a food sack + ball decoration
	_box(_shop, Vector3(0.6, 0.7, 0.4), Color(0.85, 0.6, 0.3), Vector3(2.7, 0.45, 3.0), Vector3(0, 15, 0))
	_paw(_shop, Vector3(2.7, 0.5, 3.22), 0.3, Color(0.4, 0.2, 0.1)).rotation_degrees.y = 15
	_sph(_shop, 0.2, Color(0.95, 0.3, 0.25), Vector3(2.2, 0.2, 3.2))
	_interactable(_shop, Vector3(0.4, 1.0, 3.9), "Evcil Hayvan Dükkanı", 2.6, func(_p: Node) -> void: open_shop())


# ---------------------------------------------------------------- kennel
func _refresh_kennel() -> void:
	var lvl := kennel_level()
	if not owned():
		return
	if lvl == _kennel_built_level and (_kennel_root != null or _kennel_spot != null):
		if _plate_label != null:
			_plate_label.text = str(d["name"])
		return
	_kennel_built_level = lvl
	if _kennel_root != null:
		_kennel_root.queue_free()
		_kennel_root = null
	if _kennel_spot != null:
		_kennel_spot.queue_free()
		_kennel_spot = null
	_plate_label = null
	if lvl <= 0:
		_build_kennel_spot()
	else:
		_build_kennel(lvl)


func _build_kennel_spot() -> void:
	_kennel_spot = Node3D.new()
	_kennel_spot.position = _kennel_origin
	add_child(_kennel_spot)
	_box(_kennel_spot, Vector3(2.4, 0.05, 2.6), Color(0.75, 0.65, 0.45), Vector3(0, 0.03, 0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(_kennel_spot, Vector3(0.1, 0.5, 0.1), Color(0.6, 0.4, 0.25), Vector3(sx * 1.2, 0.25, sz * 1.3))
	_box(_kennel_spot, Vector3(0.12, 1.1, 0.12), Color(0.55, 0.35, 0.2), Vector3(1.6, 0.55, 1.5))
	_box(_kennel_spot, Vector3(1.5, 0.5, 0.1), Color(1.0, 0.93, 0.75), Vector3(1.0, 1.15, 1.5))
	_label(_kennel_spot, "Kulübe yeri", Vector3(1.0, 1.15, 1.57), 0.0045, Color(0.4, 0.2, 0.1), 64)
	_bone(_kennel_spot, Vector3(0, 0.12, 0), 0.8, 0.0, Color(1.0, 0.96, 0.85))
	_interactable(_kennel_spot, Vector3(0, 0.5, 1.8), "Kulübe yeri", 2.0, func(_p: Node) -> void:
		UI.toast("Kulübe için Evcil Hayvan Dükkanı'na git!", Color(1.0, 0.9, 0.6)))


func _wall(parent: Node3D, size: Vector3, pos: Vector3, low: Color, up: Color) -> void:
	# two-tone wall: lower half `low`, upper half `up`
	var h := size.y * 0.5
	_box(parent, Vector3(size.x, h, size.z), low, pos + Vector3(0, -h * 0.5, 0))
	_box(parent, Vector3(size.x, h, size.z), up, pos + Vector3(0, h * 0.5, 0))


func _build_kennel(lvl: int) -> void:
	_kennel_root = Node3D.new()
	_kennel_root.name = "Doghouse"
	_kennel_root.position = _kennel_origin
	add_child(_kennel_root)
	var k := _kennel_root
	var low := Color(0.72, 0.5, 0.3)
	var up := low
	var roofc := Color(0.5, 0.33, 0.2)
	var trim := Color(0.45, 0.3, 0.18)
	if lvl == 2:
		low = Color(0.98, 0.9, 0.7)
		up = low
		roofc = Color(0.88, 0.25, 0.25)
		trim = Color(0.75, 0.55, 0.3)
	elif lvl == 3:
		low = Color(0.3, 0.55, 0.92)
		up = Color(1.0, 0.95, 0.78)
		roofc = Color(0.12, 0.66, 0.6)
		trim = Color(1.0, 1.0, 1.0)
	# foundation + floor
	_box(k, Vector3(2.4, 0.7, 2.7), Color(0.62, 0.6, 0.56), Vector3(0, -0.3, 0))
	_box(k, Vector3(2.0, 0.06, 2.3), Color(0.6, 0.4, 0.25), Vector3(0, 0.04, 0))
	# walls (door gap 1.0 wide in the front, +Z)
	_wall(k, Vector3(2.0, 1.2, 0.12), Vector3(0, 0.6, -1.09), low, up)
	_wall(k, Vector3(0.12, 1.2, 2.3), Vector3(-0.94, 0.6, 0), low, up)
	_wall(k, Vector3(0.12, 1.2, 2.3), Vector3(0.94, 0.6, 0), low, up)
	_wall(k, Vector3(0.5, 1.2, 0.12), Vector3(-0.75, 0.6, 1.09), low, up)
	_wall(k, Vector3(0.5, 1.2, 0.12), Vector3(0.75, 0.6, 1.09), low, up)
	_box(k, Vector3(1.0, 0.3, 0.12), up, Vector3(0, 1.05, 1.09))
	for sx in [-1.0, 1.0]:  # arched door corners
		_box(k, Vector3(0.24, 0.24, 0.13), up, Vector3(sx * 0.4, 0.88, 1.09), Vector3(0, 0, 45))
		_box(k, Vector3(0.1, 1.0, 0.16), trim, Vector3(sx * 0.53, 0.5, 1.1))
	# colliders (door stays open)
	Props.add_box_collider(k, Vector3(2.0, 1.4, 0.12), Vector3(0, 0.7, -1.09))
	Props.add_box_collider(k, Vector3(0.12, 1.4, 2.3), Vector3(-0.94, 0.7, 0))
	Props.add_box_collider(k, Vector3(0.12, 1.4, 2.3), Vector3(0.94, 0.7, 0))
	Props.add_box_collider(k, Vector3(0.5, 1.4, 0.12), Vector3(-0.75, 0.7, 1.09))
	Props.add_box_collider(k, Vector3(0.5, 1.4, 0.12), Vector3(0.75, 0.7, 1.09))
	Props.add_box_collider(k, Vector3(1.0, 0.5, 0.12), Vector3(0, 1.15, 1.09))
	Props.add_box_collider(k, Vector3(2.5, 0.3, 2.8), Vector3(0, 1.45, 0))
	# gabled roof
	var pm := PrismMesh.new()
	pm.size = Vector3(2.6, 0.95, 2.8)
	Props.add_mesh(k, pm, Props.mat(roofc), Vector3(0, 1.67, 0))
	if lvl >= 2:
		_box(k, Vector3(2.7, 0.06, 0.1), Color(1, 1, 1), Vector3(0, 1.22, 1.38))
	# interior: back panel, warm light + cushion
	_box(k, Vector3(1.8, 0.9, 0.02), Color(0.62, 0.42, 0.25), Vector3(0, 0.55, -1.02))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 0.9, 0.2)
	lamp.omni_range = 2.6
	lamp.light_energy = 1.1
	lamp.light_color = Color(1.0, 0.9, 0.7)
	k.add_child(lamp)
	if lvl >= 2:
		var cush := _cyl(k, 0.62, 0.1, Color(0.35, 0.55, 1.0), Vector3(0, 0.1, -0.2), Vector3.ZERO, 16)
		cush.scale = Vector3(1.0, 1.0, 1.1)
		_cyl(k, 0.5, 0.12, Color(0.55, 0.72, 1.0), Vector3(0, 0.12, -0.2), Vector3.ZERO, 16)
		_box(k, Vector3(1.0, 0.24, 0.05), Color(1.0, 0.95, 0.8), Vector3(0, 1.08, 1.17))
		_plate_label = _label(k, str(d["name"]), Vector3(0, 1.08, 1.2), 0.0034, Color(0.4, 0.2, 0.1), 56)
	else:
		_box(k, Vector3(1.4, 0.05, 1.4), Color(0.9, 0.8, 0.45), Vector3(0, 0.08, -0.3))  # straw
	if lvl >= 3:
		# flag
		_cyl(k, 0.025, 0.9, Color(0.9, 0.9, 0.9), Vector3(0, 2.45, 0.0), Vector3.ZERO, 6)
		var fl := _box(k, Vector3(0.45, 0.26, 0.02), Color(1.0, 0.25, 0.35), Vector3(0.25, 2.7, 0.0))
		fl.name = "Flag"
		_sph(k, 0.05, Color(1.0, 0.85, 0.2), Vector3(0, 2.92, 0))
		# porch: deck, posts, little roof
		_box(k, Vector3(2.2, 0.1, 1.1), Color(0.8, 0.6, 0.38), Vector3(0, 0.05, 1.8))
		for sx in [-1.0, 1.0]:
			_box(k, Vector3(0.1, 1.2, 0.1), Color(1, 1, 1), Vector3(sx * 1.0, 0.65, 2.3))
		_box(k, Vector3(2.4, 0.08, 1.4), roofc.darkened(0.1), Vector3(0, 1.28, 1.75), Vector3(12, 0, 0))
		# toy box
		_box(k, Vector3(0.7, 0.4, 0.5), Color(1.0, 0.65, 0.2), Vector3(1.7, 0.2, 0.2))
		_box(k, Vector3(0.76, 0.08, 0.56), Color(0.85, 0.4, 0.1), Vector3(1.7, 0.43, 0.2))
		_sph(k, 0.14, Color(0.95, 0.3, 0.25), Vector3(1.55, 0.58, 0.2))
		_bone(k, Vector3(1.8, 0.62, 0.2), 0.35, 25.0)
		Props.add_box_collider(k, Vector3(0.7, 0.4, 0.5), Vector3(1.7, 0.2, 0.2))
		# lanterns
		for sx2 in [-1.0, 1.0]:
			_sph(k, 0.08, Color(1.0, 0.9, 0.5), Vector3(sx2 * 1.0, 1.15, 2.3))
	_interactable(k, Vector3(0, 0.6, 2.2), "Köpek kulübesi", 1.5, func(_p: Node) -> void:
		UI.toast("%s'in kulübesi" % str(d["name"]), Color(1.0, 0.9, 0.6)))
