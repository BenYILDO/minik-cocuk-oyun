extends Node3D
## Player house feature: lot from Layout (end of the main street), levels 0..5, mailbox upgrade flow.

const Parts := preload("res://scripts/features/house/house_parts.gd")
const Props := preload("res://scripts/world/props.gd")
const Layout := preload("res://scripts/core/layout.gd")
const SignBuilder := preload("res://scripts/core/sign_builder.gd")
const InteractableScript := preload("res://scripts/core/interactable.gd")
const Furn := preload("res://scripts/features/house/house_furniture.gd")
const SleepScreen := preload("res://scripts/features/house/sleep_screen.gd")
const PianoPanel := preload("res://scripts/features/house/piano_panel.gd")
const HouseAudio := preload("res://scripts/features/house/house_audio.gd")

const TIPS: Array[String] = [
	"Arılar çiçeklerden bal yapar. Çalışkan küçük arılar!",
	"Havuçlar toprağın altında büyür. Ama bazıları mor olur!",
	"Bir ayçiçeği hep güneşe doğru döner.",
	"Su içmek vücudumuza çok iyi gelir. Bugün kaç bardak içtin?",
	"Ay, Dünya'nın etrafında döner. Bir tur atması yaklaşık bir ay sürer.",
	"Kelebekler önce tırtıl olur, sonra koza yapıp kelebeğe dönüşür.",
	"Domates aslında bir meyvedir, ama salatada kullanırız.",
	"Yağmur bulutlardan yağar. Bulutlar küçük su damlacıklarından oluşur.",
	"Köpekler kuyruklarını sallayarak mutlu olduklarını gösterir.",
	"Karpuzun neredeyse tamamı sudur. Yaz için çok serinletici!",
	"Ağaçlar bize temiz hava verir. Onları korumalıyız.",
	"Çilek, dışında çekirdekleri olan tek meyvedir.",
	"Yıldızlar çok uzaktaki güneşlerdir. Gece parıldarlar.",
	"Güzel bir uyku, sabah bize yeni enerji verir.",
	"Kırmızı, sarı ve mavi renkleri karıştırarak bütün renkleri yapabilirsin.",
]

const CENTER := Layout.PLAYER_LOT
const YAW := Layout.PLAYER_LOT_YAW   # house-part local -X (door) points toward the street

## Seconds the scaffolding/dust effect runs before the new part pops in.
var build_time: float = 1.2
var visual_level: int = -1

var _base_y: float = 1.0
var _parts_root: Node3D
var _busy: bool = false
var _interactable: Node
var _flag: Node3D
var _t: float = 0.0

## --- interior / furniture state
## Seconds an activity (TV...) lasts; tests shorten it.
var activity_time: float = 6.0
var sleep_cooldown_s: float = 120.0
var ball_cooldown_s: float = 60.0
var _inside: bool = false
var _area: Area3D
var _furn_root: Node3D
var _furn_nodes: Dictionary = {}
var _catalog: Node3D
var _activity_busy: bool = false
var _skip_requested: bool = false
var _activity_t0: int = 0
var _last_sleep_ms: int = -1
var _last_ball_ms: int = -1
var _ball: RigidBody3D
var _last_tip: int = -1
var _sleeper: Node3D
var _piano_panel: Node
var _kid: Node3D


func _ready() -> void:
	add_to_group("house")
	var best := -100.0
	for sx in [-4.0, 0.0, 4.0]:
		for sz in [-4.0, 0.0, 4.0]:
			best = maxf(best, GameState.ground_y(CENTER.x + sx, CENTER.y + sz))
	_base_y = best
	position = Vector3(CENTER.x, _base_y, CENTER.y)
	rotation.y = YAW
	_parts_root = Node3D.new()
	_parts_root.name = "Parts"
	add_child(_parts_root)
	_furn_root = Node3D.new()
	_furn_root.name = "Furniture"
	add_child(_furn_root)
	_build_mailbox()
	_build_area()
	show_level(GameState.get_level("house_level"))


func _process(delta: float) -> void:
	_t += delta
	if _flag != null and is_instance_valid(_flag):
		_flag.rotation.y = sin(_t * 2.5) * 0.35
		_flag.rotation.x = sin(_t * 3.1) * 0.08


## House-local (x, z) -> world (x, z) offset from the lot center (node is yawed by YAW).
func _to_world(p: Vector2) -> Vector2:
	return Vector2(cos(YAW) * p.x + sin(YAW) * p.y, -sin(YAW) * p.x + cos(YAW) * p.y)


func _gy(p: Vector2) -> float:
	var w := _to_world(p)
	return GameState.ground_y(CENTER.x + w.x, CENTER.y + w.y) - _base_y


# ---------------------------------------------------------------- visuals

## Rebuild instantly: parts for levels 1..n (or the empty plot for 0).
func show_level(n: int) -> void:
	n = clampi(n, 0, Parts.MAX_LEVEL)
	for c in _parts_root.get_children():
		_parts_root.remove_child(c)
		c.queue_free()
	if n == 0:
		_parts_root.add_child(Parts.build(0, Callable(self, "_gy")))
	else:
		for i in range(1, n + 1):
			_parts_root.add_child(Parts.build(i, Callable(self, "_gy")))
	visual_level = n
	_after_parts_changed()


func _after_parts_changed() -> void:
	_flag = _parts_root.find_child("Flag", true, false) as Node3D
	_apply_inside_visibility()
	_rebuild_furniture()
	if _area != null:
		_area.set_deferred("monitoring", visual_level >= 1)


func _build_mailbox() -> void:
	var mb := Node3D.new()
	mb.name = "Mailbox"
	var wd := Layout.MAILBOX - CENTER   # world offset -> house-local
	var mbl := Vector2(cos(YAW) * wd.x - sin(YAW) * wd.y, sin(YAW) * wd.x + cos(YAW) * wd.y)
	mb.position = Vector3(mbl.x, _gy(mbl), mbl.y)
	add_child(mb)
	# "Evi geliştir" signpost: one opaque framed board with a hammer icon on a post.
	# Rotated so the front faces house-local -X (street side); the back is readable too.
	var post_sign := SignBuilder.make_post_sign("Evi geliştir", 3.0, 0.85, 1.7, {
		"icon": "hammer", "icon_bg": Color(1, 1, 1), "board": Color(1.0, 0.82, 0.25),
		"border": Color(0.45, 0.25, 0.08), "text": Color(0.3, 0.14, 0.04), "font_size": 96})
	post_sign.rotation_degrees.y = -90.0
	mb.add_child(post_sign)
	var it: Area3D = InteractableScript.new()
	it.set("prompt", "Evi geliştir")
	it.set("radius", 2.6)
	it.position = Vector3(0, 1.0, 0)
	it.connect("interacted", _on_interacted)
	mb.add_child(it)
	_interactable = it


# ---------------------------------------------------------------- shop flow

func _on_interacted(_player: Node) -> void:
	if _busy:
		UI.toast("İnşaat sürüyor...", Color(1.0, 0.85, 0.3))
		return
	_open_shop()


func _shop_items() -> Array:
	var lvl := GameState.get_level("house_level")
	var items: Array = []
	if lvl < Parts.MAX_LEVEL:
		var price: int = Parts.PRICES[lvl]
		items.append({
			"id": "next",
			"name": "Seviye %d: %s" % [lvl + 1, Parts.NAMES[lvl]],
			"desc": Parts.DESCS[lvl],
			"price": price,
			"color": Color(1.0, 0.75, 0.25),
			"button": "Yap",
			"disabled": not GameState.can_afford(price),
			"badge": "Yeni",
		})
	for i in range(lvl, 0, -1):
		items.append({
			"id": "done_%d" % i,
			"name": "Seviye %d: %s" % [i, Parts.NAMES[i - 1]],
			"desc": Parts.DESCS[i - 1],
			"price": 0,
			"color": Color(0.6, 0.8, 0.6),
			"button": "Tamamlandı",
			"disabled": true,
			"badge": "Tamam",
		})
	return items


func _open_shop() -> void:
	var lvl := GameState.get_level("house_level")
	var title := "Evini geliştir" if lvl < Parts.MAX_LEVEL else "Evin hazır!"
	UI.open_shop(title, _shop_items(), Callable(self, "_on_shop_select"))


func _on_shop_select(id: String) -> void:
	if id != "next":
		return
	UI.close_panels()
	upgrade_house()


# ---------------------------------------------------------------- upgrade

## Buys the next level. Returns false if maxed, busy or too poor.
func upgrade_house() -> bool:
	if _busy:
		return false
	var lvl := GameState.get_level("house_level")
	if lvl >= Parts.MAX_LEVEL:
		UI.toast("Evin tamamlandı!", Color(0.6, 1.0, 0.6))
		return false
	var price: int = Parts.PRICES[lvl]
	if not GameState.spend_coins(price, "house"):
		UI.toast("Yetersiz altın!", Color(1.0, 0.5, 0.4))
		return false
	GameState.set_level("house_level", lvl + 1)
	_busy = true
	_construct(lvl + 1)
	return true


func _construct(new_level: int) -> void:
	var scaff := _make_scaffold(new_level)
	add_child(scaff)
	scaff.scale = Vector3(1, 0.01, 1)
	var st := create_tween()
	st.tween_property(scaff, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var dust := _make_dust()
	add_child(dust)
	dust.emitting = true
	if build_time > 0.0:
		await get_tree().create_timer(build_time).timeout
	# add the new part with a bounce
	if new_level == 1:
		var l0 := _parts_root.get_node_or_null("L0")
		if l0 != null:
			_parts_root.remove_child(l0)
			l0.queue_free()
	var lv := Parts.build(new_level, Callable(self, "_gy"))
	_parts_root.add_child(lv)
	visual_level = new_level
	_after_parts_changed()
	lv.scale = Vector3.ONE * 0.05
	var tw := create_tween()
	tw.tween_property(lv, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if new_level == 1 and _furn_root != null:
		_furn_root.scale = Vector3.ONE * 0.05
		tw.parallel().tween_property(_furn_root, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var burst := _make_dust()
	add_child(burst)
	burst.one_shot = true
	burst.amount = 30
	burst.emitting = true
	await tw.finished
	dust.emitting = false
	var out := create_tween()
	out.tween_property(scaff, "scale", Vector3(1, 0.01, 1), 0.25)
	await out.finished
	scaff.queue_free()
	get_tree().create_timer(2.0).timeout.connect(dust.queue_free)
	get_tree().create_timer(2.0).timeout.connect(burst.queue_free)
	_finish(new_level)


func _finish(new_level: int) -> void:
	_busy = false
	GameState.emit_event("house_upgrade", {"level": new_level})
	if new_level >= Parts.MAX_LEVEL:
		var maps: Array = GameState.get_data("unlocked_maps", [])
		if not maps.has("autumn"):
			maps.append("autumn")
		GameState.set_data("unlocked_maps", maps)
		GameState.emit_event("map_unlocked", {"map": "autumn"})
		UI.celebrate("Yeni harita açıldı: Sonbahar Adası!", "Ev seviye %d!" % new_level)
	else:
		UI.celebrate("Ev seviye %d!" % new_level, Parts.NAMES[new_level - 1])


func _make_scaffold(new_level: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Scaffold"
	var h := 4.2 if new_level < 5 else 8.2
	var wood := Props.mat(Color(0.7, 0.5, 0.3))
	var pts: Array[Vector2] = []
	for sx in [-4.6, 4.6]:
		for sz in [-4.6, -1.5, 1.5, 4.6]:
			pts.append(Vector2(sx, sz))
	for sz in [-4.6, 4.6]:
		for sx in [-1.5, 1.5]:
			pts.append(Vector2(sx, sz))
	for p in pts:
		Props.add_box(root, Vector3(0.12, h, 0.12), wood, Vector3(p.x, h * 0.5 + _gy(p), p.y))
	for y in [1.4, 2.8]:
		for s in [-1.0, 1.0]:
			Props.add_box(root, Vector3(9.3, 0.1, 0.1), wood, Vector3(0, y, s * 4.6))
			Props.add_box(root, Vector3(0.1, 0.1, 9.3), wood, Vector3(s * 4.6, y, 0))
	return root


func _make_dust() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = Vector3(0, 0.6, 0)
	p.amount = 40
	p.lifetime = 1.3
	p.explosiveness = 0.0
	var sm := SphereMesh.new()
	sm.radius = 0.3
	sm.height = 0.6
	sm.radial_segments = 6
	sm.rings = 3
	p.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.88, 0.8, 0.68, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	p.material_override = mat
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(4.6, 0.2, 4.6)
	p.direction = Vector3(0, 1, 0)
	p.spread = 40.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0, -0.5, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.8))
	g.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	return p


# ================================================================ interior: detection
func _build_area() -> void:
	_area = Area3D.new()
	_area.name = "InteriorArea"
	_area.collision_layer = 0
	_area.collision_mask = 2   # player
	_area.monitoring = false
	_area.monitorable = false
	_area.position = Vector3(0, Parts.BASE + 1.5, 0)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(6.3, 3.0, 6.3)
	cs.shape = sh
	_area.add_child(cs)
	add_child(_area)
	_area.body_entered.connect(_on_area_entered)
	_area.body_exited.connect(_on_area_exited)


func _on_area_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_set_inside(true)


func _on_area_exited(body: Node) -> void:
	if body.is_in_group("player") and not _activity_busy:
		_set_inside(false)


func is_player_inside() -> bool:
	return _inside


func is_busy_activity() -> bool:
	return _activity_busy


func _set_inside(on: bool) -> void:
	if on == _inside:
		return
	_inside = on
	_apply_inside_visibility()
	var rig := get_tree().get_first_node_in_group("camera_rig")
	if rig != null and rig.has_method("set_indoor"):
		rig.call("set_indoor", on)


## Roof / upper floor are hidden while the player is inside so the camera sees into the rooms.
func _apply_inside_visibility() -> void:
	if _parts_root == null:
		return
	var roof := _parts_root.get_node_or_null("L2/Roof") as Node3D
	if roof != null:
		roof.visible = not (_inside or visual_level >= 5)
	var up := _parts_root.get_node_or_null("L5/Upper") as Node3D
	if up != null:
		up.visible = not _inside


func _exit_tree() -> void:
	if _inside:
		var rig := get_tree().get_first_node_in_group("camera_rig") if is_inside_tree() else null
		if rig != null and rig.has_method("set_indoor"):
			rig.call("set_indoor", false)


# ================================================================ furniture
func owned_furniture() -> Array:
	var a: Variant = GameState.get_data("furniture", [])
	return a as Array if a is Array else []


func has_furniture(id: String) -> bool:
	if id == "bed":
		return GameState.get_level("house_level") >= 1
	return owned_furniture().has(id)


## "bed_big" if bought, else the starter "bed" (house level >= 1), else "".
func bed_id() -> String:
	if owned_furniture().has("bed_big"):
		return "bed_big"
	return "bed" if GameState.get_level("house_level") >= 1 else ""


func furniture_items() -> Array:
	var lvl := GameState.get_level("house_level")
	var items: Array = []
	for d in Furn.ITEMS:
		var id: String = d["id"]
		var it := {"id": id, "name": d["name"], "desc": d["desc"], "price": int(d["price"]),
			"color": d["color"], "icon": d["icon"], "button": "Al"}
		var need: int = d["level"]
		if id == "bed" or has_furniture(id):
			it["price"] = 0
			it["disabled"] = true
			it["button"] = "Tamam"
			it["badge"] = "Sende"
			if id == "bed" and owned_furniture().has("bed_big"):
				it["desc"] = "Büyük yatağın var!"
		elif lvl < need:
			it["disabled"] = true
			it["button"] = "Kilitli"
			it["desc"] = "Ev seviye %d gerekli" % need
			it["badge"] = "Kilitli"
			it["icon_badge"] = "lock"
		else:
			it["disabled"] = not GameState.can_afford(int(d["price"]))
		items.append(it)
	return items


func open_furniture_shop() -> void:
	UI.open_shop("Mobilya", furniture_items(), Callable(self, "_on_furniture_select"))


func _on_furniture_select(id: String) -> void:
	buy_furniture(id)
	UI.refresh_panel(furniture_items())


## Buys a furniture item (house level + coins checked). Returns true on success.
func buy_furniture(id: String) -> bool:
	var d := Furn.get_def(id)
	if d.is_empty() or id == "bed":
		return false
	if has_furniture(id):
		UI.toast("Bu eşya zaten evinde!", Color(1.0, 0.85, 0.3))
		return false
	var lvl := GameState.get_level("house_level")
	if lvl < int(d["level"]):
		UI.toast("Ev seviye %d gerekli" % int(d["level"]), Color(1.0, 0.7, 0.3))
		return false
	var price: int = d["price"]
	if not GameState.spend_coins(price, "furniture"):
		UI.toast("Yetersiz altın!", Color(1.0, 0.5, 0.4))
		return false
	var list: Array = owned_furniture().duplicate()
	list.append(id)
	GameState.set_data("furniture", list)
	_add_furniture(id, true)
	UI.toast_icon(str(d["icon"]), "Yeni eşya: %s!" % str(d["name"]), Color(0.6, 1.0, 0.6))
	GameState.emit_event("buy", {"item": "furniture_" + id, "price": price})
	GameState.emit_event("furniture_buy", {"id": id})
	return true


## Gift furniture (villager friendship): free, but only if the house level allows it and it is not owned.
func grant_furniture(id: String) -> bool:
	var d := Furn.get_def(id)
	if d.is_empty() or id == "bed" or has_furniture(id):
		return false
	if GameState.get_level("house_level") < int(d["level"]):
		return false
	var list: Array = owned_furniture().duplicate()
	list.append(id)
	GameState.set_data("furniture", list)
	if _furn_root != null and visual_level >= 1:
		_add_furniture(id, true)
	return true


func _rebuild_furniture() -> void:
	if _furn_root == null:
		return
	for c in _furn_root.get_children():
		_furn_root.remove_child(c)
		c.queue_free()
	_furn_nodes.clear()
	_catalog = null
	if visual_level < 1:
		return
	var b := bed_id()
	if b != "":
		_add_furniture(b, false)
	for id in owned_furniture():
		var sid := str(id)
		if sid != "bed_big" and Furn.is_known(sid):
			_add_furniture(sid, false)
	_catalog = Furn.make_catalog()
	_catalog.transform = Furn.catalog_transform()
	_furn_root.add_child(_catalog)
	_add_interactable(_catalog, "Mobilya", Vector3(0, 0.9, 0), 1.5, Callable(self, "_on_catalog"))


func _add_furniture(id: String, animate: bool) -> void:
	if id == "bed_big" and _furn_nodes.has("bed"):
		var old: Node = _furn_nodes["bed"]
		old.queue_free()
		_furn_nodes.erase("bed")
	var n := Furn.build(id)
	n.transform = Furn.slot_transform(id)
	_furn_root.add_child(n)
	_furn_nodes[id] = n
	match id:
		"bed", "bed_big":
			_add_interactable(n, "Uyu", Vector3(0, 0.8, 0.2), 1.9, Callable(self, "_on_bed"))
		"tv":
			_add_interactable(n, "TV izle", Vector3(0, 0.8, 1.3), 1.8, Callable(self, "_on_tv"))
		"piano":
			_add_interactable(n, "Piyano çal", Vector3(0, 0.8, 0.8), 1.6, Callable(self, "_on_piano"))
		"shelf":
			_add_interactable(n, "Kitap oku", Vector3(0, 1.0, 0.5), 1.4, Callable(self, "_on_book"))
		"fridge":
			_add_interactable(n, "Atıştır", Vector3(0, 1.0, 0.7), 1.4, Callable(self, "_on_fridge"))
		"toybox":
			_add_interactable(n, "Oyna", Vector3(0, 0.5, 0.7), 1.3, Callable(self, "_on_toybox"))
	if animate:
		var final := n.scale
		n.scale = final * 0.05
		var tw := create_tween()
		tw.tween_property(n, "scale", final, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _add_interactable(parent: Node3D, prompt: String, pos: Vector3, radius: float, cb: Callable) -> void:
	var it: Area3D = InteractableScript.new()
	it.set("prompt", prompt)
	it.set("radius", radius)
	it.position = pos
	it.connect("interacted", cb)
	parent.add_child(it)


func _on_catalog(_player: Node) -> void:
	if _activity_busy:
		return
	open_furniture_shop()


# ================================================================ activities: shared helpers
func _player() -> Node:
	return get_tree().get_first_node_in_group("player")


func _begin_activity(player: Node) -> bool:
	if _activity_busy or player == null:
		return false
	_activity_busy = true
	_skip_requested = false
	_activity_t0 = Time.get_ticks_msec()
	player.call("set_controls_enabled", false, "house_activity")
	return true


func _end_activity(player: Node) -> void:
	if player != null and is_instance_valid(player):
		player.call("set_controls_enabled", true, "house_activity")
	_activity_busy = false


## Player body hidden + teleported so the camera follows; a placeholder kid is shown instead.
func _hide_player_at(player: Node, world_pos: Vector3) -> void:
	player.call("set_body_visible", false)
	player.call("teleport", world_pos)


func _show_player_at(player: Node, world_pos: Vector3) -> void:
	player.call("set_body_visible", true)
	player.call("teleport", world_pos)


func _unhandled_input(event: InputEvent) -> void:
	if _activity_busy and _kid != null and Time.get_ticks_msec() - _activity_t0 > 900:
		if event.is_action_pressed("interact") or event.is_action_pressed("cancel_ui"):
			_skip_requested = true


func _wait_activity(seconds: float) -> void:
	var el := 0.0
	while el < seconds and not _skip_requested and is_inside_tree():
		await get_tree().process_frame
		el += get_process_delta_time()


# ================================================================ activity: sleep
const SLEEP_SKIP_S := 120.0


func _is_game_night() -> bool:
	var dn := get_tree().get_first_node_in_group("day_night")
	return dn != null and dn.has_method("is_night") and bool(dn.call("is_night"))


func start_sleep() -> bool:
	var player := _player()
	if player == null or _activity_busy:
		return false
	var bid := bed_id()
	if bid == "":
		UI.toast("Önce bir yatak lazım!", Color(1.0, 0.8, 0.3))
		return false
	var now_ms := Time.get_ticks_msec()
	if _last_sleep_ms >= 0 and float(now_ms - _last_sleep_ms) < sleep_cooldown_s * 1000.0:
		UI.toast_icon("heart", "Henüz uykun yok!", Color(1.0, 0.85, 0.4))
		return false
	_begin_activity(player)
	_last_sleep_ms = now_ms
	var growing := 0
	var all_plots: Array = get_tree().get_nodes_in_group("farm_plot")
	all_plots.append_array(get_tree().get_nodes_in_group("farm_plot2"))
	for p in all_plots:
		if p.has_method("get_state") and str(p.call("get_state")) == "growing":
			growing += 1
	var bonus := 0
	var today := GameState.today_key()
	if str(GameState.get_data("sleep_last_day", "")) != today:
		bonus = GameState.island_earn(10)
		GameState.set_data("sleep_last_day", today)
	var bed_node: Node3D = _furn_nodes.get(bid)
	_kid = null
	if bed_node != null:
		_sleeper = Furn.make_sleeper(bid == "bed_big")
		bed_node.add_child(_sleeper)
		var bl := bed_node.get_node_or_null("Blanket") as Node3D
		if bl != null:
			bl.visible = false
		_hide_player_at(player, bed_node.to_global(Vector3(0, 0.8, 0.2)))
	else:
		_hide_player_at(player, to_global(Vector3(2.3, 0.8, -2.0)))
	GameState.emit_event("sleep", {})
	# Sleeping only fast-forwards crops/animals when it is night in the game (a nap by day does not skip anything),
	# and by 120 s instead of the old 300 s, so it cannot replace watering/waiting. Cooldown + wake-up at 07:00
	# mean a night skip happens at most once per day-night cycle.
	var skip := SLEEP_SKIP_S if _is_game_night() else 0.0
	if skip > 0.0:
		GameState.emit_event("time_skip", {"seconds": skip})
	var scr := SleepScreen.new()
	get_tree().root.add_child(scr)
	scr.start(int(SLEEP_SKIP_S / 60.0) if skip > 0.0 else 0, growing > 0 and skip > 0.0, bonus)
	scr.finished.connect(_on_sleep_finished.bind(bonus))
	return true


func _on_sleep_finished(bonus: int) -> void:
	var player := _player()
	var bid := bed_id()
	var bed_node: Node3D = _furn_nodes.get(bid)
	if _sleeper != null and is_instance_valid(_sleeper):
		_sleeper.queue_free()
	_sleeper = null
	if bed_node != null:
		var bl := bed_node.get_node_or_null("Blanket") as Node3D
		if bl != null:
			bl.visible = true
	if player != null:
		var stand := Vector3(0.6, Parts.BASE + 0.1, -1.6) if bid == "bed_big" else Vector3(1.0, Parts.BASE + 0.1, -1.6)
		_show_player_at(player, to_global(stand))
	_end_activity(player)
	if bonus > 0:
		GameState.add_coins(bonus, "sleep")
		UI.toast_icon("coin", "+%d altın! Günaydın!" % bonus, Color(1.0, 0.9, 0.4))
	else:
		UI.toast_icon("heart", "Günaydın! Çok dinlendin.", Color(1.0, 0.9, 0.6))
	GameState.emit_event("wake", {})
	GameState.emit_event("home_activity", {"id": "sleep"})


func _on_bed(_player_node: Node) -> void:
	start_sleep()


# ================================================================ activity: TV
func _on_tv(player: Node) -> void:
	watch_tv(player)


func watch_tv(player: Node = null) -> bool:
	if player == null:
		player = _player()
	var tv: Node3D = _furn_nodes.get("tv")
	if tv == null or not _begin_activity(player):
		return false
	_tv_run(player, tv)
	return true


func _tv_run(player: Node, tv: Node3D) -> void:
	var sofa := tv.get_node("Sofa") as Node3D
	_kid = Furn.make_kid("sit")
	_kid.position = Vector3(0, 0, 0.02)
	sofa.add_child(_kid)
	_hide_player_at(player, sofa.to_global(Vector3(0, 0.5, 0.0)))
	var scr := tv.get_node("Screen") as MeshInstance3D
	var sm := scr.material_override as ShaderMaterial
	sm.set_shader_parameter("power", 1.0)
	GameState.emit_event("home_activity", {"id": "tv"})
	await _wait_activity(activity_time)
	if is_instance_valid(sm):
		sm.set_shader_parameter("power", 0.0)
	if _kid != null:
		_kid.queue_free()
		_kid = null
	if is_instance_valid(sofa):
		_show_player_at(player, sofa.to_global(Vector3(0, 0.1, 0.95)))
	_end_activity(player)
	UI.toast_icon("heart", "Çizgi film çok eğlenceliydi!", Color(1.0, 0.7, 0.85))


# ================================================================ activity: piano
func _on_piano(player: Node) -> void:
	play_piano(player)


func play_piano(player: Node = null) -> bool:
	if player == null:
		player = _player()
	var pn: Node3D = _furn_nodes.get("piano")
	if pn == null or not _begin_activity(player):
		return false
	_kid = Furn.make_kid("sit")
	_kid.position = Vector3(0, 0, 0.85)
	_kid.rotation_degrees.y = 180.0
	pn.add_child(_kid)
	_hide_player_at(player, pn.to_global(Vector3(0, 0.5, 0.85)))
	_piano_panel = PianoPanel.new()
	add_child(_piano_panel)
	_piano_panel.connect("note_pressed", _on_piano_note)
	_piano_panel.connect("closed", _on_piano_closed)
	GameState.emit_event("home_activity", {"id": "piano"})
	return true


func _on_piano_note(i: int) -> void:
	var pn: Node3D = _furn_nodes.get("piano")
	if pn == null:
		return
	var note := Furn.make_note(Furn.KEY_COLORS[clampi(i, 0, 6)])
	pn.add_child(note)
	var x0 := -0.69 + (float(i) + 0.5) * 0.197
	note.position = Vector3(x0, 1.3, 0.15)
	note.scale = Vector3.ONE * 0.2
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(note, "position:y", 2.9, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(note, "position:x", x0 + (0.3 if i % 2 == 0 else -0.3), 1.5)
	tw.tween_property(note, "scale", Vector3.ONE, 0.2)
	tw.chain().tween_callback(note.queue_free)
	var fade := create_tween()
	fade.tween_interval(1.1)
	fade.tween_property(note, "scale", Vector3.ONE * 0.01, 0.4)


func _on_piano_closed() -> void:
	var player := _player()
	var pn: Node3D = _furn_nodes.get("piano")
	_piano_panel = null
	if _kid != null:
		_kid.queue_free()
		_kid = null
	if player != null and pn != null and is_instance_valid(pn):
		_show_player_at(player, pn.to_global(Vector3(0, 0.1, 1.6)))
	_end_activity(player)
	UI.toast_icon("star", "Ne güzel müzik!", Color(1.0, 0.9, 0.5))


# ================================================================ activity: book / snack / toys
func _on_book(_p: Node) -> void:
	if _activity_busy:
		return
	read_book()


func read_book() -> void:
	var idx := randi() % TIPS.size()
	if idx == _last_tip:
		idx = (idx + 1) % TIPS.size()
	_last_tip = idx
	GameState.emit_event("home_activity", {"id": "book"})
	UI.open_dialog("Kitap oku", TIPS[idx], [
		{"id": "again", "text": "Başka kitap", "icon": "quest"},
		{"id": "ok", "text": "Tamam"},
	], Callable(self, "_on_book_choice"))


func _on_book_choice(id: String) -> void:
	if id == "again":
		read_book()


func _on_fridge(player: Node) -> void:
	snack(player)


func snack(player: Node = null) -> bool:
	if player == null:
		player = _player()
	var fr: Node3D = _furn_nodes.get("fridge")
	if fr == null or _activity_busy:
		return false
	_activity_busy = true
	_snack_run(fr)
	return true


func _snack_run(fr: Node3D) -> void:
	var door := fr.get_node_or_null("Door") as Node3D
	if door != null:
		var tw := create_tween()
		tw.tween_property(door, "rotation_degrees:y", -105.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(1.5)
		tw.tween_property(door, "rotation_degrees:y", 0.0, 0.3)
	_snack_fx()
	GameState.emit_event("home_activity", {"id": "fridge"})
	UI.toast_icon("strawberry", "Nam nam! Çok lezzetli!", Color(1.0, 0.6, 0.6))
	await get_tree().create_timer(1.8).timeout
	_activity_busy = false


## Tomato / strawberry icons pop up in the middle of the screen.
func _snack_fx() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 16
	add_child(cl)
	var vs := get_viewport().get_visible_rect().size
	var names: Array[String] = ["tomato", "strawberry", "tomato", "strawberry", "tomato"]
	for i in names.size():
		var tr := TextureRect.new()
		tr.texture = load("res://assets/icons/%s.png" % names[i]) as Texture2D
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := vs.y * 0.14
		tr.size = Vector2(s, s)
		tr.pivot_offset = tr.size * 0.5
		var x := vs.x * (0.3 + 0.1 * float(i))
		tr.position = Vector2(x - s * 0.5, vs.y * 0.55)
		tr.scale = Vector2.ZERO
		cl.add_child(tr)
		var tw := tr.create_tween()
		tw.tween_interval(0.12 * float(i))
		tw.set_parallel(true)
		tw.tween_property(tr, "scale", Vector2(1.2, 1.2), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.12 * float(i))
		tw.tween_property(tr, "position:y", vs.y * 0.3 - float(i % 2) * 40.0, 0.9).set_delay(0.12 * float(i))
		tw.chain().tween_property(tr, "modulate:a", 0.0, 0.35)
	get_tree().create_timer(2.2).timeout.connect(cl.queue_free)


func _on_toybox(player: Node) -> void:
	play_toys(player)


func play_toys(player: Node = null) -> bool:
	if player == null:
		player = _player()
	var tb: Node3D = _furn_nodes.get("toybox")
	if tb == null:
		return false
	var now_ms := Time.get_ticks_msec()
	if _last_ball_ms >= 0 and float(now_ms - _last_ball_ms) < ball_cooldown_s * 1000.0:
		UI.toast_icon("toy_ball", "Kutuda başka oyuncak yok. Biraz bekle!", Color(1.0, 0.85, 0.4))
		return false
	_last_ball_ms = now_ms
	if _ball != null and is_instance_valid(_ball):
		_ball.queue_free()
	_ball = _make_ball()
	add_child(_ball)
	_ball.global_position = tb.to_global(Vector3(0.0, 1.3, 0.9))
	_ball.linear_velocity = tb.global_transform.basis * Vector3(0.0, 2.0, 1.2)
	var tw := create_tween()
	tw.tween_property(tb, "scale", Vector3(1.0, 1.15, 1.0), 0.12)
	tw.tween_property(tb, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BOUNCE)
	GameState.emit_event("home_activity", {"id": "toybox"})
	UI.toast_icon("toy_ball", "Yeni bir top çıktı! Oyna!", Color(0.6, 0.9, 1.0))
	return true


func _make_ball() -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = "ToyBall"
	rb.collision_layer = 4
	rb.collision_mask = 1 | 2 | 4 | 16 | 32
	rb.mass = 0.6
	rb.add_to_group("carryable")
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.6
	pm.friction = 0.6
	rb.physics_material_override = pm
	rb.linear_damp = 0.15
	rb.angular_damp = 0.4
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.25
	cs.shape = sh
	rb.add_child(cs)
	var sm := SphereMesh.new()
	sm.radius = 0.25
	sm.height = 0.5
	sm.radial_segments = 12
	sm.rings = 6
	var cols: Array[Color] = [Color(0.95, 0.25, 0.25), Color(0.98, 0.7, 0.15), Color(0.3, 0.8, 0.35), Color(0.25, 0.6, 0.95), Color(0.7, 0.4, 0.9), Color(0.98, 0.5, 0.75)]
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = Props.mat(cols[randi() % cols.size()])
	rb.add_child(mi)
	var band := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.255
	bm.bottom_radius = 0.255
	bm.height = 0.07
	bm.radial_segments = 12
	bm.rings = 1
	band.mesh = bm
	band.material_override = Props.mat(Color.WHITE)
	rb.add_child(band)
	return rb
