extends Node3D
## Farm animals + barn on island 2 ("autumn"): purchasable barn plot, fenced pasture, feed trough,
## chickens / sheep / cows that produce egg / wool / milk after being fed. Products sell at the Pazar (farm.gd).
##
## Persistent: GameState data "animals" = {v, barn: 0|1, level: 1.., next_id, animals: [
##   {id, type, name, state: "hungry"|"producing"|"ready", ready_at: unix s, love: int}]}
## Level key "barn_level" (0 = no barn). Items: animal_feed, prod_egg, prod_wool, prod_milk.
## Events: barn_build{level}, barn_upgrade{level}, animal_buy{type}, animal_feed{type}, animal_pet{type},
## animal_collect{product,type,count}. Group "animals_feature".

const AnimalData := preload("res://scripts/features/animals/animal_data.gd")
const AnimalModel := preload("res://scripts/features/animals/animal_model.gd")
const Animal := preload("res://scripts/features/animals/animal.gd")
const Props := preload("res://scripts/world/props.gd")
const StoreData := preload("res://scripts/features/store/store_data.gd")
const SignBuilder := preload("res://scripts/core/sign_builder.gd")

const POLL := 1.0
const NOTICE_COOLDOWN := 60.0

var active: bool = false
var save: Dictionary = {}
var animals: Array = []          # Animal nodes
var barn_root: Node3D
var site_root: Node3D
var _poll_t: float = -2.0        # first poll after ~3 s so "ready while away" notices appear after the UI is up
var _hearts: Array = []
var _heart_i: int = 0
var _site_ia: Interactable
var _board_ia: Interactable
var _roof: MeshInstance3D
var _dress_root: Node3D
var _inside: bool = false
var _inside_t: float = 0.0
var _trough_ia: Interactable
var _menu: String = ""


func _ready() -> void:
	add_to_group("animals_feature")
	active = str(GameState.get_data("current_map", "island")) == "autumn"
	if not active:
		return
	_load()
	GameState.game_event.connect(_on_game_event)
	_build_hearts()
	if is_built():
		_build_barn(false)
		_spawn_all()
	else:
		_build_site()


func _exit_tree() -> void:
	if active:
		_save()
		if _inside:
			var rig := get_tree().get_first_node_in_group("camera_rig") if is_inside_tree() else null
			if rig != null and rig.has_method("set_indoor"):
				rig.call("set_indoor", false)


# ---------------------------------------------------------------- data
func _load() -> void:
	var raw: Variant = GameState.get_data("animals", null)
	save = raw if typeof(raw) == TYPE_DICTIONARY else {}
	save["v"] = 1
	save["barn"] = 1 if (int(save.get("barn", 0)) > 0 or GameState.get_level("barn_level") > 0) else 0
	save["level"] = clampi(int(save.get("level", 1)), 1, AnimalData.max_level())
	save["next_id"] = maxi(int(save.get("next_id", 1)), 1)
	var clean: Array = []
	var arr: Array = save.get("animals", []) if typeof(save.get("animals", [])) == TYPE_ARRAY else []
	for a in arr:
		if typeof(a) != TYPE_DICTIONARY or not AnimalData.TYPES.has(str((a as Dictionary).get("type", ""))):
			continue
		var d: Dictionary = a
		d["id"] = int(d.get("id", save["next_id"]))
		save["next_id"] = maxi(int(save["next_id"]), int(d["id"]) + 1)
		d["name"] = str(d.get("name", AnimalData.TYPES[d["type"]]["name"]))
		d["state"] = str(d.get("state", "hungry")) if ["hungry", "producing", "ready"].has(str(d.get("state", ""))) else "hungry"
		d["ready_at"] = float(d.get("ready_at", 0.0))
		d["love"] = maxi(int(d.get("love", 0)), 0)
		# clock moved back? never wait longer than one full cycle
		if d["state"] == "producing":
			var cyc := AnimalData.cycle_time(str(d["type"]), int(save["level"]), int(d["love"]))
			d["ready_at"] = minf(float(d["ready_at"]), GameState.now() + cyc)
		clean.append(d)
	save["animals"] = clean
	if is_built():
		GameState.set_level("barn_level", int(save["level"]))
	_save()


func _save() -> void:
	GameState.set_data("animals", save)


func is_built() -> bool:
	return int(save.get("barn", 0)) > 0


func barn_level() -> int:
	return int(save.get("level", 1)) if is_built() else 0


func count_of(type: String) -> int:
	var n := 0
	for d in save.get("animals", []):
		if str((d as Dictionary)["type"]) == type:
			n += 1
	return n


## "barn_slot" is "no_undo" (never refunded), so capacity can not shrink below the animals already owned.
func slots_of(type: String) -> int:
	return AnimalData.slots(maxi(barn_level(), 1), type) + (1 if StoreData.has_perk("barn_slot") else 0)


func animal_nodes_by_state(st: String) -> Array:
	var out: Array = []
	for a in animals:
		if (a as Node).call("state") == st:
			out.append(a)
	return out


## Test/debug helper: data dicts of all animals.
func animal_data() -> Array:
	return save.get("animals", [])


# ---------------------------------------------------------------- world helpers
func _gy(x: float, z: float) -> float:
	return GameState.ground_y(x, z)


func _w(v: Vector2, dy: float = 0.0) -> Vector3:
	return Vector3(v.x, _gy(v.x, v.y) + dy, v.y)


func _make_ia(parent: Node3D, prompt: String, pos: Vector3, radius: float) -> Interactable:
	var ia := Interactable.new()
	ia.prompt = prompt
	ia.radius = radius
	ia.position = pos
	parent.add_child(ia)
	return ia


func _pop_in(n: Node3D) -> void:
	n.scale = Vector3(0.05, 0.05, 0.05)
	var tw := create_tween()
	tw.tween_property(n, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build_site() -> void:
	site_root = Node3D.new()
	site_root.name = "BarnSite"
	site_root.position = _w(AnimalData.BARN_POS)
	add_child(site_root)
	var mi := MeshInstance3D.new()
	mi.mesh = AnimalModel.site_mesh(Vector2(4.4, 3.6))
	mi.material_override = Props.mat(Color.WHITE, "", 0.9, true)
	site_root.add_child(mi)
	var sg := Node3D.new()
	sg.position = Vector3(2.6, 0.0, 4.6)
	sg.rotation.y = -0.35
	site_root.add_child(sg)
	var wood := Props.mat(Color(0.5, 0.32, 0.16))
	for dx in [-1.0, 1.0]:
		Props.add_box(sg, Vector3(0.14, 2.0, 0.14), wood, Vector3(dx, 1.0, 0))
	var top := SignBuilder.make_board("Ahır Arsası", 3.0, 0.85, {"icon": "house", "icon_bg": Color(1, 1, 1),
		"board": Color(1.0, 0.95, 0.8), "border": Color(0.75, 0.2, 0.15), "text": Color(0.7, 0.12, 0.08), "font_size": 96})
	top.position = Vector3(0, 1.85, 0.05)
	sg.add_child(top)
	var bot := SignBuilder.make_board(str(AnimalData.BARN_PRICE), 1.5, 0.62, {"icon": "coin",
		"board": Color(0.12, 0.5, 0.25), "border": Color(0.06, 0.25, 0.12), "text": Color(1, 1, 1)})
	bot.position = Vector3(0, 1.15, 0.09)
	sg.add_child(bot)
	_site_ia = _make_ia(site_root, "Ahır Arsası (%d altın)" % AnimalData.BARN_PRICE, Vector3(1.0, 1.0, 4.0), 3.2)
	_site_ia.interacted.connect(func(_p: Node) -> void: request_build())


func _build_barn(pop: bool) -> void:
	if site_root != null:
		site_root.queue_free()
		site_root = null
	barn_root = Node3D.new()
	barn_root.name = "BarnArea"
	add_child(barn_root)
	var mat := Props.mat(Color.WHITE, "", 0.9, true)
	# barn
	var barn := Node3D.new()
	barn.name = "Barn"
	barn.position = _w(AnimalData.BARN_POS)
	barn_root.add_child(barn)
	var bm := MeshInstance3D.new()
	bm.name = "Shell"
	bm.mesh = AnimalModel.barn_mesh()
	bm.material_override = mat
	barn.add_child(bm)
	# duvarlar ayrı çarpıştırıcılar: kapı boşluğundan içeri girilir
	var walls := Node3D.new()
	walls.name = "Walls"
	barn.add_child(walls)
	for b in AnimalModel.barn_wall_boxes():
		Props.add_box_collider(walls, b[0], b[1])
	_roof = MeshInstance3D.new()
	_roof.name = "Roof"
	_roof.material_override = mat
	barn.add_child(_roof)
	_dress_root = Node3D.new()
	_dress_root.name = "Dress"
	barn.add_child(_dress_root)
	_build_dress()
	var sg := SignBuilder.make_board("AHIR", 2.6, 0.85, {"icon": "house", "icon_bg": Color(1, 1, 1),
		"board": Color(0.55, 0.3, 0.16), "border": Color(0.98, 0.95, 0.88), "text": Color(1, 1, 1)})
	sg.position = Vector3(-4.6, 2.2, 3.4)
	sg.rotation.y = 0.2
	barn.add_child(sg)
	Props.add_box(barn, Vector3(0.12, 2.0, 0.12), Props.mat(Color(0.5, 0.32, 0.16)), Vector3(-4.6, 1.0, 3.3))
	# fence with two gaps
	var mn := AnimalData.PASTURE_MIN
	var mx := AnimalData.PASTURE_MAX
	var gh := AnimalData.GATE_HALF
	var gx := AnimalData.GATE_N_X
	var gz := AnimalData.GATE_W_Z
	var pts: Array = [
		[Vector2(mn.x, mn.y), Vector2(gx - gh, mn.y)],
		[Vector2(gx + gh, mn.y), Vector2(mx.x, mn.y)],
		[Vector2(mx.x, mn.y), Vector2(mx.x, mx.y)],
		[Vector2(mx.x, mx.y), Vector2(mn.x, mx.y)],
		[Vector2(mn.x, mx.y), Vector2(mn.x, gz + gh)],
		[Vector2(mn.x, gz - gh), Vector2(mn.x, mn.y)],
	]
	var segs: Array = []
	var fence := Node3D.new()
	fence.name = "Fence"
	barn_root.add_child(fence)
	for s in pts:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		segs.append([_w(a), _w(b)])
		var len := a.distance_to(b)
		var mid := (a + b) * 0.5
		var body := Props.add_box_collider(fence, Vector3(len, 1.0, 0.3), _w(mid, 0.5))
		body.rotation.y = atan2(-(b.y - a.y), b.x - a.x)
	var fm := MeshInstance3D.new()
	fm.mesh = AnimalModel.fence_mesh(segs)
	fm.material_override = mat
	fence.add_child(fm)
	# trough
	var trough := Node3D.new()
	trough.name = "Trough"
	trough.position = _w(AnimalData.TROUGH_POS)
	barn_root.add_child(trough)
	var tm := MeshInstance3D.new()
	tm.mesh = AnimalModel.trough_mesh()
	tm.material_override = mat
	trough.add_child(tm)
	var tsign := SignBuilder.make_post_sign("YEM", 1.2, 0.5, 1.3, {"icon": "seed_bag", "icon_bg": Color(1, 1, 1),
		"board": Color(0.3, 0.6, 0.25), "border": Color(0.15, 0.3, 0.1), "text": Color(1, 1, 1)})
	tsign.position = Vector3(1.9, 0, 0.1)
	trough.add_child(tsign)
	_trough_ia = _make_ia(trough, "Yem teknesi", Vector3(0, 0.8, 0.6), 2.4)
	_trough_ia.interacted.connect(func(_p: Node) -> void: open_feed_menu())
	if pop:
		_pop_in(barn)
		_pop_in(trough)


## Seviyeye göre iç mekan (bölmeler, süsler, lambalar, pano). Yükseltmede yeniden kurulur.
func _build_dress() -> void:
	for c in _dress_root.get_children():
		c.queue_free()
	var lv := maxi(barn_level(), 1)
	_roof.mesh = AnimalModel.barn_roof_mesh(lv)
	var dm := MeshInstance3D.new()
	dm.mesh = AnimalModel.barn_dress_mesh(lv)
	dm.material_override = _lamp_mat(Color(1.0, 0.96, 0.88))
	_dress_root.add_child(dm)
	var lm := MeshInstance3D.new()
	lm.mesh = AnimalModel.barn_lamp_mesh(lv)
	lm.material_override = _lamp_mat(Color.WHITE)
	lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dress_root.add_child(lm)
	for b in AnimalModel.barn_divider_boxes(lv):
		Props.add_box_collider(_dress_root, b[0], b[1])
	Props.add_box_collider(_dress_root, Vector3(2.0, 0.95, 0.8), Vector3(AnimalModel.BOARD_POS.x, 0.475, AnimalModel.BOARD_POS.z))
	_board_ia = _make_ia(_dress_root, "Ahır panosu", Vector3(0, 1.0, AnimalModel.BOARD_POS.z + 1.0), 2.2)
	_board_ia.interacted.connect(func(_p: Node) -> void: open_barn_menu())


static var _unshaded_mats: Dictionary = {}

## Işıksız (unshaded) köşe-renkli malzeme: iç mekan ve lambalar OmniLight'sız sıcak görünür. Rengiyle paylaşılır.
static func _lamp_mat(tint: Color) -> StandardMaterial3D:
	var key := tint.to_html(false)
	if not _unshaded_mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.albedo_color = tint
		_unshaded_mats[key] = m
	return _unshaded_mats[key]


## Oyuncu ahırın içinde mi? (ahır yerel kutusu; kapı eşiği dahil)
func is_player_inside() -> bool:
	return _inside


func _check_inside() -> void:
	if barn_root == null:
		return
	var barn := barn_root.get_node_or_null("Barn") as Node3D
	var pl := GameState.get_player() as Node3D
	if barn == null or pl == null:
		return
	var l := barn.to_local(pl.global_position)
	var ins := absf(l.x) < AnimalModel.BARN_HALF.x - 0.2 and l.z > -AnimalModel.BARN_HALF.y + 0.1 \
		and l.z < AnimalModel.BARN_HALF.y - 0.1 and l.y > -1.0 and l.y < 4.5
	if ins == _inside:
		return
	_inside = ins
	_roof.visible = not ins
	var rig := get_tree().get_first_node_in_group("camera_rig")
	if rig != null and rig.has_method("set_indoor"):
		rig.call("set_indoor", ins)


func _spawn_all() -> void:
	for d in save["animals"]:
		_spawn(d)


func _spawn(d: Dictionary) -> Node3D:
	var a: Node3D = Animal.new()
	var mn := AnimalData.PASTURE_MIN + Vector2.ONE * AnimalData.WANDER_MARGIN
	var mx := AnimalData.PASTURE_MAX - Vector2.ONE * AnimalData.WANDER_MARGIN
	a.set("bounds_min", mn)
	a.set("bounds_max", mx)
	a.set("avoid", [Vector3(AnimalData.TROUGH_POS.x, AnimalData.TROUGH_POS.y, 2.3)])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(d["id"]) * 31 + 5
	var start := Vector2(rng.randf_range(mn.x, mx.x), rng.randf_range(mn.y + 3.0, mx.y))
	if start.distance_to(AnimalData.TROUGH_POS) < 2.6:
		start.y += 4.0
	a.add_to_group("farm_animal")
	add_child(a)
	a.call("setup", self, d, start)
	animals.append(a)
	return a


# ---------------------------------------------------------------- barn purchase / upgrade
func request_build() -> void:
	if is_built():
		return
	UI.open_dialog("Ahır Arsası", "%d altına ahır yaptıralım mı? Tavuk, inek ve koyun besleyebilirsin!" % AnimalData.BARN_PRICE,
		[{"id": "yes", "text": "Yaptır (%d)" % AnimalData.BARN_PRICE}, {"id": "no", "text": "Vazgeç"}],
		func(id: String) -> void:
			if id == "yes":
				build_barn())


func build_barn() -> bool:
	if is_built() or not active:
		return false
	if not GameState.spend_coins(AnimalData.BARN_PRICE, "barn"):
		UI.toast("Yetersiz altın!", Color(1.0, 0.5, 0.4))
		return false
	save["barn"] = 1
	save["level"] = 1
	GameState.set_level("barn_level", 1)
	GameState.add_item(AnimalData.FEED_ITEM, 3)
	_save()
	_build_barn(true)
	GameState.emit_event("barn_build", {"level": 1})
	UI.celebrate("Ahır Hazır!", "İçeri gir, panodan hayvan al. 3 yem hediye!", "house")
	return true


func upgrade_barn() -> bool:
	var lv := barn_level()
	if lv <= 0 or lv >= AnimalData.max_level():
		return false
	var price := int(AnimalData.level_info(lv + 1)["price"])
	if not GameState.spend_coins(price, "barn"):
		UI.toast("Yetersiz altın!", Color(1.0, 0.5, 0.4))
		return false
	save["level"] = lv + 1
	GameState.set_level("barn_level", lv + 1)
	_save()
	if _dress_root != null:
		_build_dress()
	GameState.emit_event("barn_upgrade", {"level": lv + 1})
	UI.celebrate("Ahır Büyüdü!", "Seviye %d: daha fazla hayvan, daha hızlı ürün" % (lv + 1), "upgrade")
	return true


# ---------------------------------------------------------------- animals
func buy_animal(type: String) -> bool:
	if not is_built() or not AnimalData.TYPES.has(type):
		return false
	if count_of(type) >= slots_of(type):
		UI.toast("Ahırda yer yok! Ahırı büyüt.", Color(1.0, 0.8, 0.4))
		return false
	var info: Dictionary = AnimalData.TYPES[type]
	if not GameState.spend_coins(int(info["price"]), "animal"):
		UI.toast("Yetersiz altın!", Color(1.0, 0.5, 0.4))
		return false
	var names: Array = info["names"]
	var d := {"id": int(save["next_id"]), "type": type, "name": str(names[count_of(type) % names.size()]),
		"state": "hungry", "ready_at": 0.0, "love": 0}
	save["next_id"] = int(save["next_id"]) + 1
	(save["animals"] as Array).append(d)
	_save()
	var a := _spawn(d)
	a.call("hop")
	_hearts_at(a.global_position + Vector3(0, 0.9, 0), 2)
	GameState.emit_event("animal_buy", {"type": type})
	UI.toast("Yeni %s: %s! Yem verirsen %s verir." % [str(info["name"]).to_lower(), d["name"], str(info["pname"]).to_lower()], Color(0.7, 1.0, 0.7))
	return true


func feed_animal(a: Node) -> bool:
	var d: Dictionary = a.get("data")
	if str(d["state"]) != "hungry":
		return false
	var type := str(d["type"])
	var need := int(AnimalData.TYPES[type]["feed"])
	if GameState.get_count(AnimalData.FEED_ITEM) < need:
		return false
	GameState.remove_item(AnimalData.FEED_ITEM, need)
	d["state"] = "producing"
	d["ready_at"] = GameState.now() + AnimalData.cycle_time(type, barn_level(), int(d["love"]))
	a.call("refresh_view")
	a.call("hop")
	_save()
	GameState.emit_event("animal_feed", {"type": type})
	Sfx.play("plant")
	return true


func collect_animal(a: Node) -> bool:
	var d: Dictionary = a.get("data")
	refresh_one(a)
	if str(d["state"]) != "ready":
		return false
	var type := str(d["type"])
	var info: Dictionary = AnimalData.TYPES[type]
	var product := str(info["product"])
	GameState.add_item(AnimalData.product_item(product), 1)
	d["state"] = "hungry"
	d["ready_at"] = 0.0
	a.call("refresh_view")
	a.call("hop")
	_save()
	GameState.emit_event("animal_collect", {"product": product, "type": type, "count": 1})
	UI.toast("+1 %s" % info["pname"], (AnimalData.PRODUCTS[product] as Dictionary)["color"])
	Sfx.play("harvest")
	return true


func pet_animal(a: Node) -> bool:
	if float(a.get("pet_cd")) > 0.0:
		return false
	a.set("pet_cd", AnimalData.PET_COOLDOWN)
	var d: Dictionary = a.get("data")
	var before := AnimalData.animal_level(int(d["love"]))
	d["love"] = int(d["love"]) + 1
	var after := AnimalData.animal_level(int(d["love"]))
	a.call("hop")
	var pl := GameState.get_player()
	if pl != null:
		a.call("face_toward", pl.global_position)
	_hearts_at((a as Node3D).global_position + Vector3(0, 0.9 + 0.5 * float(a.get("_model")["bubble_y"]), 0), 3)
	_save()
	GameState.emit_event("animal_pet", {"type": str(d["type"])})
	if after > before:
		UI.toast("%s artık daha mutlu! Daha hızlı üretiyor. (Seviye %d)" % [d["name"], after], Color(1.0, 0.7, 0.85))
	else:
		UI.toast("%s seni çok seviyor!" % d["name"], Color(1.0, 0.7, 0.85))
	return true


## Player pressed the interact button on an animal.
func on_animal_interact(a: Node) -> void:
	var st := str(a.call("state"))
	if st == "producing":
		refresh_one(a)
		st = str(a.call("state"))
	if st == "ready":
		if StoreData.has_perk("golden_bucket"):
			collect_all()   # Altın Kova: one touch collects every ready animal
		else:
			collect_animal(a)
	elif st == "hungry":
		if not feed_animal(a):
			UI.toast("Yemin yok! Yem teknesinden yem al.", Color(1.0, 0.8, 0.4))
			open_feed_menu()
	else:
		pet_animal(a)


func feed_all() -> int:
	var n := 0
	var hungry := animal_nodes_by_state("hungry")
	for a in hungry:
		if feed_animal(a):
			n += 1
	if n < hungry.size():
		UI.toast("Yem yetmedi! Biraz daha yem al.", Color(1.0, 0.8, 0.4))
	elif n > 0:
		UI.toast("Hepsi doydu!", Color(0.7, 1.0, 0.7))
	return n


func collect_all() -> int:
	var n := 0
	for a in animals.duplicate():
		refresh_one(a)
		if collect_animal(a):
			n += 1
	return n


func buy_feed(qty: int) -> bool:
	var total := AnimalData.FEED_PRICE * qty
	if not GameState.spend_coins(total, "feed"):
		UI.toast("Yetersiz altın!", Color(1.0, 0.5, 0.4))
		return false
	GameState.add_item(AnimalData.FEED_ITEM, qty)
	GameState.emit_event("buy", {"item": AnimalData.FEED_ITEM, "price": total})
	UI.toast("Yem x%d" % qty, Color(0.7, 1.0, 0.7))
	return true


# ---------------------------------------------------------------- production clock
## producing -> ready when the timestamp has passed. Returns true if it just became ready.
func refresh_one(a: Node) -> bool:
	var d: Dictionary = a.get("data")
	if str(d["state"]) == "producing" and GameState.now() >= float(d["ready_at"]):
		d["state"] = "ready"
		a.call("refresh_view")
		return true
	return false


func refresh_all() -> void:
	var ready_types: Array = []
	for a in animals:
		if refresh_one(a) or (str(a.call("state")) == "ready" and not bool(a.get("notified"))):
			a.set("notified", true)
			var t := str(a.get("type"))
			if not ready_types.has(t):
				ready_types.append(t)
	if not ready_types.is_empty():
		_save()
	for t in ready_types:
		_notify_ready(str(t))


func _notify_ready(type: String) -> void:
	var text := "Tavukların yumurtladı!"
	match type:
		"sheep":
			text = "Koyunların yünü hazır!"
		"cow":
			text = "İneğin süt verdi!"
	var n := get_node_or_null("/root/Notifier")
	if n != null and n.has_method("notice"):
		n.call("notice", "animal_" + type, text, "basket", NOTICE_COOLDOWN)
	else:
		UI.toast(text, Color(1.0, 0.9, 0.5))


func _process(delta: float) -> void:
	if not active or not is_built():
		return
	_inside_t += delta
	if _inside_t >= 0.15:
		_inside_t = 0.0
		_check_inside()
	_poll_t += delta
	if _poll_t >= POLL:
		_poll_t = 0.0
		refresh_all()


func _on_game_event(ev: String, p: Dictionary) -> void:
	if ev == "time_skip":
		var s := float(p.get("seconds", 0.0))
		for d in save.get("animals", []):
			if str((d as Dictionary)["state"]) == "producing":
				d["ready_at"] = float(d["ready_at"]) - s
		_save()
		refresh_all()


# ---------------------------------------------------------------- menus
func barn_items() -> Array:
	var items: Array = []
	for t in AnimalData.ORDER:
		var info: Dictionary = AnimalData.TYPES[t]
		var have := count_of(t)
		var cap := slots_of(t)
		var price := int(info["price"])
		items.append({"id": "buy_" + t, "name": "%s al" % info["name"],
			"desc": "%s · her %d sn · yem: %d" % [info["pname"], int(info["time"]), int(info["feed"])],
			"price": price, "color": info["color"], "button": "Al", "badge": "%d/%d" % [have, cap],
			"disabled": have >= cap or not GameState.can_afford(price)})
	var lv := barn_level()
	if lv < AnimalData.max_level():
		var up := int(AnimalData.level_info(lv + 1)["price"])
		items.append({"id": "upgrade", "icon": "upgrade", "name": "Ahırı büyüt (Seviye %d)" % (lv + 1),
			"desc": "Daha çok hayvan, daha hızlı ürün", "price": up, "color": Color(0.95, 0.55, 0.2),
			"button": "Büyüt", "upgrade": true, "badge": "Sv %d" % lv, "disabled": not GameState.can_afford(up)})
	else:
		items.append({"id": "none", "name": "Ahır en büyük seviyede", "desc": "Harikasın!", "price": 0,
			"color": Color(0.7, 0.7, 0.7), "disabled": true, "button": "Büyüt", "badge": "Sv %d" % lv})
	var ready := animal_nodes_by_state("ready").size()
	items.append({"id": "collect_all", "icon": "basket", "name": "Ürünleri topla", "desc": "%d ürün hazır" % ready, "price": 0,
		"color": Color(1.0, 0.9, 0.6), "button": "Topla", "badge": str(ready), "disabled": ready == 0})
	return items


func open_barn_menu() -> void:
	if not is_built():
		return
	_menu = "barn"
	UI.open_shop("Ahır", barn_items(), _on_barn_select)


func _on_barn_select(id: String) -> void:
	if id.begins_with("buy_"):
		buy_animal(id.substr(4))
	elif id == "upgrade":
		upgrade_barn()
	elif id == "collect_all":
		collect_all()
	UI.refresh_panel(barn_items())


func feed_items() -> Array:
	var hungry := animal_nodes_by_state("hungry").size()
	var owned := GameState.get_count(AnimalData.FEED_ITEM)
	var col := Color(0.82, 0.62, 0.3)
	return [
		{"id": "feed1", "name": "Yem x1", "desc": "Hayvanların karnını doyurur", "price": AnimalData.FEED_PRICE,
			"color": col, "button": "Al", "badge": str(owned), "disabled": not GameState.can_afford(AnimalData.FEED_PRICE)},
		{"id": "feed5", "name": "Yem x5", "desc": "Daha ucuza değil ama daha rahat!", "price": AnimalData.FEED_PRICE * 5,
			"color": col, "button": "Al x5", "badge": str(owned), "disabled": not GameState.can_afford(AnimalData.FEED_PRICE * 5)},
		{"id": "feed_all", "name": "Hepsini besle", "desc": "%d hayvan aç" % hungry, "price": 0,
			"color": Color(0.55, 0.78, 0.25), "button": "Besle", "badge": str(hungry), "disabled": hungry == 0 or owned == 0},
	]


func open_feed_menu() -> void:
	if not is_built():
		return
	_menu = "feed"
	UI.open_shop("Yem Teknesi", feed_items(), _on_feed_select)


func _on_feed_select(id: String) -> void:
	match id:
		"feed1":
			buy_feed(1)
		"feed5":
			buy_feed(5)
		"feed_all":
			feed_all()
	UI.refresh_panel(feed_items())


# ---------------------------------------------------------------- hearts
func _build_hearts() -> void:
	var m := Props.mat_emissive(Color(1.0, 0.35, 0.55), 0.9)
	for i in 8:
		var h := MeshInstance3D.new()
		h.mesh = AnimalModel.heart_mesh()
		h.material_override = m
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.visible = false
		add_child(h)
		_hearts.append(h)


func _hearts_at(pos: Vector3, n: int) -> void:
	for i in n:
		var h: MeshInstance3D = _hearts[_heart_i % _hearts.size()]
		_heart_i += 1
		h.global_position = pos + Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3))
		h.scale = Vector3.ONE * 0.4
		h.visible = true
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(h, "global_position:y", pos.y + 1.1, 1.1 + i * 0.15)
		tw.tween_property(h, "scale", Vector3.ONE * 1.6, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(func() -> void: h.visible = false)
