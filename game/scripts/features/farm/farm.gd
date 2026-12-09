extends Node3D
## Farming loop: field of plots, seed shop, market, water pump. Persistent via
## GameState data "farm" (island) or "farm_autumn" (autumn map).

const CropData := preload("res://scripts/features/farm/crop_data.gd")
const Plot := preload("res://scripts/features/farm/plot.gd")
const Stalls := preload("res://scripts/features/farm/stalls.gd")
const Layout := preload("res://scripts/core/layout.gd")

const SPACING := 2.6
const START_UNLOCKED := 6

var autumn: bool = false
var save_key: String = "farm"
var unlocked: int = START_UNLOCKED
var plots: Array = []
var can_full: bool = false
var _tick: float = 0.0
var _plot_count: int = 12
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
	_build_stalls()


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 0.5:
		_tick = 0.0
		for p in plots:
			(p as Node).call("refresh")
	var pl: Node3D = GameState.get_player()
	var cam := get_viewport().get_camera_3d()
	var ppos := pl.global_position if pl != null else Vector3.ZERO
	var cpos := cam.global_position if cam != null else ppos
	for p in plots:
		(p as Node).call("update_view", ppos, cpos, cam != null)


func _on_game_event(event_name: String, payload: Dictionary) -> void:
	if event_name == "time_skip":
		skip_time(float(payload.get("seconds", 0.0)))


## Sleep: fast-forward every growing plot (growth still pauses while a plot needs water).
func skip_time(seconds: float) -> void:
	if seconds <= 0.0:
		return
	for p in plots:
		(p as Node).call("fast_forward", seconds)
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
	if not autumn:
		var pump := Stalls.build_pump()
		pump.position = _ground(_pump_pos)
		add_child(pump)
		var ia := _make_ia(pump, "Su doldur", Vector3(0, 0.8, 0.6), 1.8)
		ia.interacted.connect(func(_p: Node) -> void:
			can_full = true
			UI.toast("Kova su doldu!", Color(0.5, 0.8, 1.0)))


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
	GameState.set_data(save_key, {"unlocked": unlocked, "plots": arr})


# ---------------------------------------------------------------- plots
func open_plant_menu(plot: Node) -> void:
	var items: Array = []
	for id in CropData.ORDER:
		var n := GameState.get_count("seed_" + str(id))
		if n > 0:
			var info: Dictionary = CropData.CROPS[id]
			items.append({"id": str(id), "name": "%s tohumu" % info["name"],
				"desc": "Satış: %d altın" % int(info["sell"]), "price": 0,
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
		[{"id": "yes", "text": "Aç (%d)" % price}, {"id": "no", "text": "Vazgeç"}],
		func(id: String) -> void:
			if id == "yes":
				unlock_plot(idx))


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
		if id == "watermelon" and not autumn:
			continue
		out.append(id)
	return out


func seed_items() -> Array:
	var items: Array = []
	for id in seed_crops():
		var info: Dictionary = CropData.CROPS[id]
		var price := int(info["seed"])
		var owned := str(GameState.get_count("seed_" + str(id)))
		var desc := "Satış %d altın · %d sn" % [int(info["sell"]), int(info["grow"])]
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
	var total := int(CropData.CROPS[crop]["seed"]) * qty
	if not GameState.spend_coins(total, "seed"):
		UI.toast("Yetersiz altın!", Color(1.0, 0.5, 0.4))
		return false
	GameState.add_item("seed_" + crop, qty)
	GameState.emit_event("buy", {"item": "seed_" + crop, "price": total})
	UI.toast("%s tohumu x%d" % [CropData.crop_name(crop), qty], Color(0.7, 1.0, 0.7))
	return true


# ---------------------------------------------------------------- market
func sell_items() -> Array:
	var items: Array = []
	for id in CropData.ORDER:
		var n := GameState.get_count("crop_" + str(id))
		if n <= 0:
			continue
		var info: Dictionary = CropData.CROPS[id]
		var sell := int(info["sell"])
		items.append({"id": "sell1_" + str(id), "name": "%s (%d adet)" % [info["name"], n],
			"desc": "Tanesi %d altın" % sell, "price": sell, "color": info["color"],
			"button": "Sat (1)", "badge": str(n)})
		items.append({"id": "sellall_" + str(id), "name": "Hepsini sat: %s" % info["name"],
			"desc": "Toplam %d altın" % (sell * n), "price": sell * n, "color": info["color"],
			"button": "Hepsini sat", "badge": str(n)})
	if items.is_empty():
		items.append({"id": "none", "name": "Satacak ürünün yok", "desc": "Önce bir şeyler hasat et!",
			"price": 0, "color": Color(0.7, 0.7, 0.7), "disabled": true, "button": "Sat (1)"})
	return items


func open_market() -> void:
	UI.open_shop("Pazar", sell_items(), _on_sell_select)


func _on_sell_select(id: String) -> void:
	if id.begins_with("sell1_"):
		sell_crop(id.substr(6), false)
	elif id.begins_with("sellall_"):
		sell_crop(id.substr(8), true)
	UI.refresh_panel(sell_items())


## Returns coins earned.
func sell_crop(crop: String, all: bool = false) -> int:
	if not CropData.CROPS.has(crop):
		return 0
	var have := GameState.get_count("crop_" + crop)
	var n := have if all else mini(1, have)
	if n <= 0:
		return 0
	var coins := n * int(CropData.CROPS[crop]["sell"])
	GameState.remove_item("crop_" + crop, n)
	GameState.add_coins(coins, "sell")
	GameState.emit_event("sell", {"crop": crop, "count": n, "coins": coins})
	UI.toast("+%d altın" % coins, Color(1.0, 0.85, 0.2))
	return coins
