extends Node3D
## Farming loop: field of plots, seed shop, market, water pump. Persistent via
## GameState data "farm" (island) or "farm_autumn" (autumn map).

const CropData := preload("res://scripts/features/farm/crop_data.gd")
const Plot := preload("res://scripts/features/farm/plot.gd")
const Stalls := preload("res://scripts/features/farm/stalls.gd")
const Layout := preload("res://scripts/core/layout.gd")
const AnimalData := preload("res://scripts/features/animals/animal_data.gd")
const HouseParts := preload("res://scripts/features/house/house_parts.gd")
const SignBuilder := preload("res://scripts/core/sign_builder.gd")
const Props := preload("res://scripts/world/props.gd")
const StoreData := preload("res://scripts/features/store/store_data.gd")
const WaterCan := preload("res://scripts/features/farm/water_can.gd")

const SPACING := 2.6
const START_UNLOCKED := CropData.START_UNLOCKED

var autumn: bool = false
var save_key: String = "farm"
var unlocked: int = START_UNLOCKED
var plots: Array = []
## First expansion: second field behind the start field (island only). Bought as a whole.
var field2_owned: bool = false
var plots2: Array = []
var _f2_locked_root: Node3D = null
var _f2_fence: Node3D = null
var _f2_ia: Interactable = null
var can_full: bool = false
var _tick: float = 0.0
var _plot_count: int = START_UNLOCKED + CropData.PLOT_PRICES.size()
var _cols: int = Layout.FARM_COLS
var _center := Vector3(Layout.FARM_CENTER.x, 0, Layout.FARM_CENTER.y)
var _shop_pos := Vector3(Layout.SEED_SHOP.x, 0, Layout.SEED_SHOP.y)
var _market_pos := Vector3(Layout.MARKET.x, 0, Layout.MARKET.y)
var _pump_pos := Vector3(Layout.PUMP.x, 0, Layout.PUMP.y)
var _shop_ia: Interactable
var _market_ia: Interactable


func _ready() -> void:
	add_to_group("farm")
	GameState.game_event.connect(_on_game_event)
	CropData.take_new_unlocks(true)   # record what is already unlocked (old saves) without announcing
	autumn = str(GameState.get_data("current_map", "island")) == "autumn"
	if autumn:
		save_key = "farm_autumn"
		_plot_count = 6
		_cols = 3
		_center = Vector3(0, 0, 12)
		_shop_pos = Vector3(-8, 0, 6)
		_market_pos = Vector3(8, 0, 6)
	var d: Variant = GameState.get_data(save_key, {})
	var saved: Dictionary = d if typeof(d) == TYPE_DICTIONARY else {}
	unlocked = _plot_count if autumn else clampi(int(saved.get("unlocked", START_UNLOCKED)), START_UNLOCKED, _plot_count)
	var saved_plots: Array = saved.get("plots", []) if typeof(saved.get("plots", [])) == TYPE_ARRAY else []
	var rows := _plot_count / _cols
	for i in _plot_count:
		var col := i % _cols
		var row := i / _cols
		var x := _center.x + (col - (_cols - 1) * 0.5) * SPACING
		var z := _center.z + (row - (rows - 1) * 0.5) * SPACING
		var yaw := 0.0
		if not autumn:
			# island: plots 1-6 = main field (3x2), plots 7-12 = terraces on the windmill hill (2 per terrace)
			if i < START_UNLOCKED:
				x = _center.x + ((i % Layout.FARM_COLS) - (Layout.FARM_COLS - 1) * 0.5) * SPACING
				z = _center.z + ((i / Layout.FARM_COLS) - 0.5) * SPACING
			else:
				var t: Dictionary = Layout.TERRACES[(i - START_UNLOCKED) / 2]
				var tc: Vector2 = t["c"]
				yaw = float(t["yaw"])
				var lx := ((i - START_UNLOCKED) % 2 - 0.5) * 2.0 * Layout.TERRACE_PLOT_DX
				x = tc.x + cos(yaw) * lx
				z = tc.y - sin(yaw) * lx
		var gy := -INF
		for o in [Vector2(0, 0), Vector2(1.1, 1.1), Vector2(-1.1, 1.1), Vector2(1.1, -1.1), Vector2(-1.1, -1.1)]:
			gy = maxf(gy, GameState.ground_y(x + (o as Vector2).x, z + (o as Vector2).y))
		var pd: Dictionary = {}
		if i < saved_plots.size() and typeof(saved_plots[i]) == TYPE_DICTIONARY:
			pd = (saved_plots[i] as Dictionary).duplicate()
		var price := 0
		if i >= START_UNLOCKED:
			price = int(CropData.PLOT_PRICES[i - START_UNLOCKED])
		var p := Plot.new()
		p.setup(self, i, i >= unlocked, price, pd)
		p.position = Vector3(x, gy, z)
		p.rotation.y = yaw
		add_child(p)
		plots.append(p)
	if not autumn:
		field2_owned = bool(saved.get("field2", false))
		if field2_owned:
			GameState.set_level("field2_owned", 1)
		var saved2: Array = saved.get("plots2", []) if typeof(saved.get("plots2", [])) == TYPE_ARRAY else []
		_build_field2(saved2)
	_build_stalls()
	_apply_extra_plots()


## Ekstra Tarla Parseli (gem item): once bought, unlocks the next 2 locked plots of this farm for free (an early
## unlock only: the same plots can still be bought with coins). Applied once per save ("plots_plus2_applied").
## The item is "no_undo" (StoreData.refundable): no 5 s refund, so the opened plots can never be left open after a refund.
func _apply_extra_plots() -> void:
	if autumn or not StoreData.has_perk("plots_plus2"):
		return
	var pr := StoreData.premium()
	if bool(pr.get("plots_plus2_applied", false)):
		return
	pr["plots_plus2_applied"] = true
	GameState.set_data("premium", pr)
	for k in 2:
		if unlocked < _plot_count:
			(plots[unlocked] as Node).call("set_locked", false)
			unlocked += 1
	for p in plots:
		(p as Node).call("refresh")
	save_data()


func all_plots() -> Array:
	return plots + plots2


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 0.5:
		_tick = 0.0
		for p in all_plots():
			(p as Node).call("refresh")
	var pl: Node3D = GameState.get_player()
	var cam := get_viewport().get_camera_3d()
	var ppos := pl.global_position if pl != null else Vector3.ZERO
	var cpos := cam.global_position if cam != null else ppos
	for p in all_plots():
		(p as Node).call("update_view", ppos, cpos, cam != null)


func _on_game_event(event_name: String, payload: Dictionary) -> void:
	if event_name == "time_skip":
		skip_time(float(payload.get("seconds", 0.0)))
	elif event_name == "store_grant" and str(payload.get("item", "")) == "plots_plus2":
		_apply_extra_plots()
	elif event_name in ["house_upgrade", "field_buy", "car_buy", "quest_complete"]:
		_announce_unlocks()


## Toast + celebrate for each seed that just became buyable (once per crop, tracked in the save).
func _announce_unlocks() -> void:
	for id in CropData.take_new_unlocks():
		var nm := CropData.crop_name(str(id))
		UI.toast("Yeni tohum açıldı: %s!" % nm, Color(0.7, 1.0, 0.7))
		GameState.emit_event("crop_unlocked", {"crop": str(id)})
		# the purchase / quest banner that caused this one lasts 2.5 s: show ours right after it
		get_tree().create_timer(2.7).timeout.connect(func() -> void:
			UI.celebrate("Yeni tohum açıldı!", "%s tohumu artık Tohum Dükkanı'nda" % nm, str(id)))


## Sleep: fast-forward every growing plot (growth still pauses while a plot needs water).
func skip_time(seconds: float) -> void:
	if seconds <= 0.0:
		return
	for p in all_plots():
		(p as Node).call("fast_forward", seconds)
	WaterCan.refill()   # a night's sleep: the can is full again in the morning (never strands a child)
	save_data()


func _ground(v: Vector3) -> Vector3:
	return Vector3(v.x, GameState.ground_y(v.x, v.z), v.z)


func _face(n: Node3D, target: Vector3) -> void:
	var d := target - n.position
	n.rotation.y = atan2(d.x, d.z)


func _build_stalls() -> void:
	var shop := Stalls.build_seed_stall()
	shop.position = _ground(_shop_pos)
	if autumn:
		_face(shop, Vector3(0, 0, 0))
	else:
		shop.rotation.y = Layout.SEED_SHOP_YAW   # front faces the town square
	add_child(shop)
	_shop_ia = _make_ia(shop, "Tohum Dükkanı", Vector3(0, 1.0, 1.8), 2.2)
	_shop_ia.interacted.connect(func(_p: Node) -> void: open_seed_shop())
	var market := Stalls.build_market()
	market.position = _ground(_market_pos)
	if autumn:
		_face(market, Vector3(0, 0, 0))
	else:
		market.rotation.y = Layout.MARKET_YAW   # front faces the town square
	add_child(market)
	_market_ia = _make_ia(market, "Pazar", Vector3(0, 1.0, 1.8), 2.2)
	_market_ia.interacted.connect(func(_p: Node) -> void: open_market())
	# water source for the watering can: island = the pump beside the field, autumn = a pump east of the plots
	var pump := Stalls.build_pump()
	pump.position = _ground(_pump_pos if not autumn else Vector3(_center.x + 5.6, 0, _center.z))
	pump.add_to_group(WaterCan.GROUP)
	add_child(pump)
	var ia := _make_ia(pump, "Kabı doldur", Vector3(0, 0.8, 0.6), 1.8)
	ia.interacted.connect(func(_p: Node) -> void: refill_can())


## Fills the watering can at the pump (splash toast + haptics); a full can just says so.
func refill_can() -> int:
	var added := WaterCan.refill()
	if added > 0:
		can_full = true
		Haptics.play("medium")
		UI.toast("Kap su doldu!", Color(0.5, 0.8, 1.0))
		_splash()
	else:
		UI.toast("Kabın zaten dolu!", Color(0.5, 0.8, 1.0))
	return added


func _splash() -> void:
	var pl: Node3D = GameState.get_player()
	if pl == null or not pl.is_inside_tree():
		return
	var ps := CPUParticles3D.new()
	ps.amount = 24
	ps.lifetime = 0.6
	ps.one_shot = true
	ps.explosiveness = 0.9
	ps.direction = Vector3.UP
	ps.spread = 50.0
	ps.initial_velocity_min = 1.5
	ps.initial_velocity_max = 3.0
	ps.gravity = Vector3(0, -9, 0)
	var pm := SphereMesh.new()
	pm.radius = 0.05
	pm.height = 0.1
	pm.radial_segments = 4
	pm.rings = 2
	ps.mesh = pm
	ps.material_override = Props.mat_unshaded(Color(0.4, 0.7, 1.0))
	add_child(ps)
	ps.global_position = pl.global_position + Vector3(0, 0.8, 0)
	ps.emitting = true
	get_tree().create_timer(1.2).timeout.connect(ps.queue_free)


func _make_ia(parent: Node3D, prompt: String, pos: Vector3, radius: float) -> Interactable:
	var ia := Interactable.new()
	ia.prompt = prompt
	ia.radius = radius
	ia.position = pos
	parent.add_child(ia)
	return ia


# ---------------------------------------------------------------- persistence
func save_data() -> void:
	var arr: Array = []
	for p in plots:
		arr.append((p as Node).get("data"))
	var arr2: Array = []
	for p in plots2:
		arr2.append((p as Node).get("data"))
	GameState.set_data(save_key, {"unlocked": unlocked, "plots": arr, "field2": field2_owned, "plots2": arr2})


# ---------------------------------------------------------------- field 2 (first expansion)
func _field2_gy(p: Vector2) -> float:
	var c := Layout.FIELD2_CENTER
	return GameState.ground_y(c.x + p.x, c.y + p.y)


func _build_field2(saved2: Array) -> void:
	var c := Layout.FIELD2_CENTER
	for i in 6:
		var x := c.x + ((i % 3) - 1) * SPACING
		var z := c.y + ((i / 3) - 0.5) * SPACING
		var gy := -INF
		for o in [Vector2(0, 0), Vector2(1.1, 1.1), Vector2(-1.1, 1.1), Vector2(1.1, -1.1), Vector2(-1.1, -1.1)]:
			gy = maxf(gy, GameState.ground_y(x + (o as Vector2).x, z + (o as Vector2).y))
		var pd: Dictionary = {}
		if i < saved2.size() and typeof(saved2[i]) == TYPE_DICTIONARY:
			pd = (saved2[i] as Dictionary).duplicate()
		var p := Plot.new()
		p.setup(self, 100 + i, not field2_owned, CropData.FIELD2_PRICE, pd, true)
		p.position = Vector3(x, gy, z)
		add_child(p)
		plots2.append(p)
	_f2_ia = _make_ia(self, "", Vector3(c.x, GameState.ground_y(c.x, c.y) + 0.8, c.y), 4.2)
	_f2_ia.interacted.connect(func(_p: Node) -> void: request_field2())
	_refresh_field2_visuals()


## Swaps the "for sale" markers (stakes, tape, sign) for the finished fence.
func _refresh_field2_visuals() -> void:
	if _f2_locked_root != null:
		_f2_locked_root.queue_free()
		_f2_locked_root = null
	if _f2_fence != null:
		_f2_fence.queue_free()
		_f2_fence = null
	var c := Layout.FIELD2_CENTER
	var base := Vector3(c.x, 0, c.y)
	var gy := Callable(self, "_field2_gy")
	if field2_owned:
		_f2_fence = Node3D.new()
		_f2_fence.name = "Field2Fence"
		_f2_fence.position = base
		add_child(_f2_fence)
		_build_field2_fence(_f2_fence, gy)
		if _f2_ia != null:
			_f2_ia.enabled = false
		return
	_f2_locked_root = Node3D.new()
	_f2_locked_root.name = "Field2ForSale"
	_f2_locked_root.position = base
	add_child(_f2_locked_root)
	var h := Layout.FIELD2_HALF
	var corners := [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]
	for i in 4:
		HouseParts._stake(_f2_locked_root, corners[i], gy)
		HouseParts._ground_tape(_f2_locked_root, corners[i], corners[(i + 1) % 4], gy)
	# "for sale" sign on two posts at the east edge, turned toward the street / start field
	var sp := Vector2(h.x + 0.6, -0.6)
	var sg: float = gy.call(sp)
	var wood := Props.mat(Plot.WOOD)
	for dz in [-1.1, 1.1]:
		Props.add_box(_f2_locked_root, Vector3(0.14, 1.9, 0.14), wood, Vector3(sp.x, sg + 0.95, sp.y + dz))
	var sign_root := Node3D.new()
	sign_root.position = Vector3(sp.x, sg, sp.y)
	sign_root.rotation.y = PI * 0.5
	_f2_locked_root.add_child(sign_root)
	var top := SignBuilder.make_board("Satılık Tarla", 3.0, 0.85, {"icon": "sprout", "icon_bg": Color(1, 1, 1),
		"board": Color(1.0, 0.95, 0.8), "border": Color(0.75, 0.2, 0.15), "text": Color(0.7, 0.12, 0.08),
		"font_size": 96})
	top.position = Vector3(0, 1.75, 0)
	sign_root.add_child(top)
	var bot := SignBuilder.make_board(str(CropData.FIELD2_PRICE), 1.5, 0.62, {"icon": "coin",
		"board": Color(0.12, 0.5, 0.25), "border": Color(0.06, 0.25, 0.12), "text": Color(1, 1, 1)})
	bot.position = Vector3(0, 1.05, 0.04)
	sign_root.add_child(bot)
	if _f2_ia != null:
		_f2_ia.enabled = true
		_f2_ia.set_prompt("Satılık Tarla (%d)" % CropData.FIELD2_PRICE)


## Low post-and-rail fence in the plots' wood colour; west / east / south closed, wide gate on the north.
func _build_field2_fence(root: Node3D, gy: Callable) -> void:
	var m := Props.mat(Plot.WOOD)
	var h := Layout.FIELD2_HALF
	var segs: Array = [
		[Vector2(-h.x, h.y), Vector2(h.x, h.y)],
		[Vector2(-h.x, -h.y), Vector2(-h.x, h.y)],
		[Vector2(h.x, -h.y), Vector2(h.x, h.y)],
		[Vector2(-h.x, -h.y), Vector2(-1.6, -h.y)],
		[Vector2(1.6, -h.y), Vector2(h.x, -h.y)],
	]
	for s in segs:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var len := a.distance_to(b)
		var n := maxi(int(round(len / 1.6)), 1)
		var mid := (a + b) * 0.5
		var along_x := absf(a.y - b.y) < 0.01
		var y0: float = gy.call(mid)
		for i in n + 1:
			var p := a.lerp(b, float(i) / float(n))
			Props.add_box(root, Vector3(0.16, 0.9, 0.16), m, Vector3(p.x, float(gy.call(p)) + 0.4, p.y))
		for ry in [0.35, 0.68]:
			var sz := Vector3(len, 0.09, 0.06) if along_x else Vector3(0.06, 0.09, len)
			Props.add_box(root, sz, m, Vector3(mid.x, y0 + ry, mid.y))


func request_field2() -> void:
	if field2_owned:
		return
	var price := CropData.FIELD2_PRICE
	if not GameState.can_afford(price):
		GameState.emit_event("not_enough_coins", {"amount": price, "reason": "field2"})
		var need := price - GameState.coins
		UI.open_dialog("Satılık Tarla", "Bu tarla %d altın. %d altın daha biriktirince alabiliriz! Ürünlerini Pazar'da satmayı unutma." % [price, need],
			[{"id": "no", "text": "Tamam"}], func(_id: String) -> void: pass)
		return
	UI.open_dialog("Satılık Tarla", "Arkadaki tarlayı %d altına alalım mı? 6 yeni yer, daha çok ekin!" % price,
		[{"id": "yes", "text": UI.upgrade_label("Satın al (%d)" % price)}, {"id": "no", "text": "Vazgeç"}],
		func(id: String) -> void:
			if id == "yes":
				UI.request_upgrade(price, buy_field2))


func buy_field2() -> bool:
	if field2_owned or autumn:
		return false
	var price := CropData.FIELD2_PRICE
	if not GameState.spend_coins(price, "field"):
		UI.toast("Yetersiz altın!", Color(1.0, 0.5, 0.4))
		return false
	field2_owned = true
	for p in plots2:
		(p as Node).call("set_locked", false)
	_refresh_field2_visuals()
	save_data()
	UI.toast("Yeni tarla senin! 6 yeni yer var.", Color(0.6, 1.0, 0.6))
	UI.celebrate("Yeni Tarla!", "6 yeni ekim yeri açıldı", "sprout")
	GameState.set_level("field2_owned", 1)
	GameState.emit_event("field_buy", {"price": price})
	return true


# ---------------------------------------------------------------- plots
func open_plant_menu(plot: Node) -> void:
	var items: Array = []
	for id in CropData.ORDER:
		var n := GameState.get_count("seed_" + str(id))
		if n > 0 and CropData.available_on(str(id)):
			var info: Dictionary = CropData.CROPS[id]
			items.append({"id": str(id), "name": "%s tohumu" % info["name"],
				"desc": "Satış: %d altın" % CropData.sell_price(str(id)), "price": 0,
				"color": info["color"], "button": "Ek", "badge": str(n)})
	if items.is_empty():
		items.append({"id": "none", "name": "Tohumun yok", "desc": "Tohum Dükkanı'ndan tohum al!",
			"price": 0, "color": Color(0.7, 0.7, 0.7), "disabled": true, "button": "Ek"})
	UI.open_shop("Ne ekelim?", items, func(id: String) -> void:
		if id != "none" and plot.call("plant", id):
			UI.close_panels())


func request_unlock(plot: Node) -> void:
	var idx: int = plot.get("index")
	if idx != unlocked:
		UI.toast("Önce önceki parseli aç!", Color(1.0, 0.8, 0.4))
		return
	var price: int = plot.get("unlock_price")
	UI.open_dialog("Yeni parsel", "%d altına bu parseli açalım mı?" % price,
		[{"id": "yes", "text": UI.upgrade_label("Aç (%d)" % price)}, {"id": "no", "text": "Vazgeç"}],
		func(id: String) -> void:
			if id == "yes":
				UI.request_upgrade(price, unlock_plot.bind(idx)))


func unlock_plot(idx: int) -> bool:
	if idx != unlocked or idx >= _plot_count:
		return false
	var price := int(CropData.PLOT_PRICES[idx - START_UNLOCKED])
	if not GameState.spend_coins(price, "plot"):
		UI.toast("Yetersiz altın!", Color(1.0, 0.5, 0.4))
		return false
	unlocked += 1
	(plots[idx] as Node).call("set_locked", false)
	for p in plots:
		(p as Node).call("refresh")
	save_data()
	GameState.emit_event("plot_unlock", {"index": idx + 1})
	UI.toast("Yeni parsel açıldı!", Color(0.6, 1.0, 0.6))
	return true


# ---------------------------------------------------------------- seed shop
func seed_crops() -> Array:
	var out: Array = []
	for id in CropData.ORDER:
		if not CropData.available_on(str(id)):
			continue    # watermelon only on island 2, cocoa only on island 3
		out.append(id)
	return out


func seed_items() -> Array:
	var items: Array = []
	for id in seed_crops():
		var info: Dictionary = CropData.CROPS[id]
		var price := int(info["seed"])
		var owned := str(GameState.get_count("seed_" + str(id)))
		var desc := "Satış %d altın · %d sn" % [CropData.sell_price(str(id)), int(info["grow"])]
		if not CropData.is_unlocked(str(id)):
			# visible goal, but greyed out with a lock (ui.gd treats "açılır" descs as locked cards)
			desc = CropData.unlock_hint(str(id))
			items.append({"id": "seed_" + str(id), "name": "%s tohumu" % info["name"], "desc": desc,
				"price": price, "color": info["color"], "button": "Al", "badge": "Kilitli",
				"disabled": true, "locked": true})
			continue
		items.append({"id": "seed_" + str(id), "name": "%s tohumu" % info["name"], "desc": desc,
			"price": price, "color": info["color"], "button": "Al", "badge": owned,
			"disabled": not GameState.can_afford(price)})
		items.append({"id": "x5_" + str(id), "name": "%s tohumu x5" % info["name"], "desc": desc,
			"price": price * 5, "color": info["color"], "button": "Al x5", "badge": owned,
			"disabled": not GameState.can_afford(price * 5)})
	return items


func open_seed_shop() -> void:
	UI.open_shop("Tohum Dükkanı", seed_items(), _on_seed_select)


func _on_seed_select(id: String) -> void:
	if id.begins_with("x5_"):
		buy_seed(id.substr(3), 5)
	elif id.begins_with("seed_"):
		buy_seed(id.substr(5), 1)
	UI.refresh_panel(seed_items())


func buy_seed(crop: String, qty: int = 1) -> bool:
	if not seed_crops().has(crop):
		return false
	if not CropData.is_unlocked(crop):
		UI.toast(CropData.unlock_hint(crop), Color(1.0, 0.8, 0.4))
		return false
	var total := int(CropData.CROPS[crop]["seed"]) * qty
	if not GameState.spend_coins(total, "seed"):
		UI.toast("Yetersiz altın!", Color(1.0, 0.5, 0.4))
		return false
	GameState.add_item("seed_" + crop, qty)
	GameState.emit_event("buy", {"item": "seed_" + crop, "price": total})
	UI.toast("%s tohumu x%d" % [CropData.crop_name(crop), qty], Color(0.7, 1.0, 0.7))
	return true


# ---------------------------------------------------------------- market
const RequestData := preload("res://scripts/features/requests/request_data.gd")


# A delivery remains reserved even when another island or another quest is selected.
static func _reserved() -> Dictionary:
	var held := {}
	for key in ["requests", "requests_autumn", "requests_winter"]:
		var state: Variant = GameState.get_data(key, {})
		if not state is Dictionary or not state.get("list") is Array:
			continue
		for r in state["list"]:
			if r is Dictionary and r.get("state") == "active" and r.get("kind") == "deliver":
				var item := RequestData.need_key(r)
				held[item] = int(held.get(item, 0)) + maxi(0, int(r.get("n", 0)))
	return held


func sell_items() -> Array:
	var items := []
	var held := _reserved()
	for id in CropData.ORDER + AnimalData.PRODUCT_ORDER:
		var animal := AnimalData.PRODUCTS.has(id)
		var key := AnimalData.product_item(id) if animal else "crop_" + str(id)
		var stock := GameState.get_count(key)
		if stock <= 0:
			continue
		var reserved := mini(stock, int(held.get(key, 0)))
		var info: Dictionary = AnimalData.PRODUCTS[id] if animal else CropData.CROPS[id]
		var price := GameState.island_earn(AnimalData.product_sell(id)) if animal else CropData.sell_price(id)
		items.append({"id": "sell1_" + str(id), "crop": id, "item": key, "name": info["name"],
			"color": info["color"], "price": price, "n": stock - reserved, "held": reserved})
	const Catalog := preload("res://scripts/features/festival/catalog.gd")
	for id in Catalog.PRODUCE:
		var n := GameState.get_count(id)
		if n > 0:
			var item: Array = Catalog.PRODUCE[id]
			items.append({"id":"sell1_"+id,"crop":id,"item":id,"name":Catalog.NAMES[id],
				"color":item[1],"price":GameState.island_earn(item[0]),"n":n,"held":0})
	for id in Catalog.GOODS.keys()+Catalog.BARS.keys():
		var n := GameState.get_count(id)
		if n > 0:
			var spec := Catalog.spec(id)
			items.append({"id":"sell1_"+id,"crop":id,"item":id,"name":Catalog.NAMES[id],
				"color":spec[4],"price":GameState.island_earn(spec[3]),"n":n,"held":0})
	return items


func _market_view() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	var items := sell_items()
	var total := 0
	var count := 0
	for it in items:
		var n := int(it.n)
		var price := int(it.price)
		total += price * n
		count += n
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UI.make_style(Color.WHITE, 22, Color("edd6b1"), 2, 14, 12))
		vb.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)
		var icon := "basket" if not CropData.CROPS.has(it.crop) else str(it.crop)
		row.add_child(UI.make_tile(icon, 80, it.color))
		var label := VBoxContainer.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(label)
		label.add_child(UI.make_label("%s  ×%d" % [it.name, n + int(it.held)], 27, UI.COL_INK, true))
		var detail := "%d görev için ayrıldı" % it.held if it.held else "Tanesi %d altın" % price
		label.add_child(UI.make_label(detail, 20))
		for bulk in [false, true]:
			var qty := n if bulk else 1
			var title := "Hepsini sat (%d)" % n if bulk else "1 tane sat"
			var b := UI.make_button(title + "\n%d altın" % (qty * price), UI.COL_ORANGE if bulk else UI.COL_GREEN, Vector2(218, 82), 22)
			b.disabled = n <= 0 or (bulk and n == 1)
			b.pressed.connect(_sell_row.bind(it.crop, bulk))
			row.add_child(b)
	if items.is_empty():
		vb.add_child(UI.make_label("Sepetin boş. Hasattan sonra yine gel!", 26))
	elif total == 0:
		vb.add_child(UI.make_label("Tüm ürünlerin teslimat için ayrıldı.", 23))
	else:
		var all_btn := UI.make_button("Tüm ürünleri sat   •   %d adet   •   %d altın" % [count, total], Color("e29916"), Vector2(0, 82), 26, "basket")
		all_btn.pressed.connect(_confirm_market.bind(items, count, total))
		vb.add_child(all_btn)
	return vb


func open_market() -> void:
	UI.open_custom("Pazar", _market_view(), "basket", true)


func _sell_row(id: String, bulk: bool) -> void:
	sell_crop(id, bulk)
	UI.update_custom(_market_view())


func _confirm_market(items: Array, count: int, total: int) -> void:
	UI.open_dialog("Tüm ürünleri sat", "%d ürünü %d altına satalım mı? Görev ürünleri sende kalacak." % [count, total],
		[{"id": "sell", "text": "Evet, sat", "icon": "coin", "color": UI.COL_GREEN},
		{"id": "back", "text": "Vazgeç", "color": UI.COL_BLUE}], _finish_market.bind(items), null, "basket")


func _finish_market(choice: String, quoted: Array) -> void:
	open_market()
	if choice != "sell":
		return
	if quoted != sell_items():
		UI.toast("Sepetin değişti. Yeni toplamı kontrol et.")
		return
	_sell(quoted, true)
	UI.update_custom(_market_view())


func sell_crop(crop: String, all: bool = false) -> int:
	for it in sell_items():
		if it.crop == crop:
			return _sell([it], all)
	return 0


func _sell(items: Array, bulk: bool) -> int:
	var total := 0
	var events := []
	for it in items:
		var n := int(it.n) if bulk else mini(1, int(it.n))
		if n <= 0 or not GameState.remove_item(it.item, n):
			continue
		var earned := n * int(it.price)
		total += earned
		events.append({"crop": it.crop, "count": n, "coins": earned})
	if total > 0:
		GameState.add_coins(total, "sell")
		for payload in events:
			GameState.emit_event("sell", payload)
		UI.toast("+%d altın" % total, Color(1.0, 0.85, 0.2))
	return total
