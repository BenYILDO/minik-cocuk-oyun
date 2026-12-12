extends Node3D
## Harbor of island 2 ("autumn" map, shown as "Sonbahar Limanı"): fishing piers, fish album, fish market + rod shop,
## order board with ships that arrive with requests, lighthouse (album milestones). See docs/ADA2_TASARIM.md.
##
## Persistent: GameState data "harbor" = {v, rod: 1.., album: {fish: {n, first}}, caught, bad_streak, stars, ships_done,
##   ships: [{sid, slot, kind, lines: [{fish, n, got}]}], next_sid, next_at: {"0": unix, "1": unix}, milestones: [int]}
## Items: fish_<id>. Events: fish_catch{fish,new,rarity,zone}, album_new{fish}, fish_sell{count,coins}, ship_done{sid,coins},
## rod_upgrade{level}, harbor_level{level}, album_reward{n,coins}. Group "harbor_feature".

const HarborData := preload("res://scripts/features/harbor/harbor_data.gd")
const HarborModel := preload("res://scripts/features/harbor/harbor_model.gd")
const FishingSession := preload("res://scripts/features/harbor/fishing_session.gd")
const FishingUI := preload("res://scripts/features/harbor/fishing_ui.gd")
const Props := preload("res://scripts/world/props.gd")
const SignBuilder := preload("res://scripts/core/sign_builder.gd")
const Icons := preload("res://scripts/core/icons.gd")

const WATER_Y := -0.4
const POLL := 1.0

var active: bool = false
var save: Dictionary = {}
var ship_nodes: Dictionary = {}       # slot -> Node3D
var session: FishingSession
var fishing: bool = false
var spot_i: int = -1
var vmat: StandardMaterial3D
var _poll_t: float = -1.0
var _t: float = 0.0
var _decor_level: int = 0
var _decor_root: Node3D
var _ui: CanvasLayer
var _bobber: Node3D
var _ripple: MeshInstance3D
var _line: MeshInstance3D
var _bang: Label3D
var _bobber_home := Vector3.ZERO
var _player_pos := Vector3.ZERO
var _beam: MeshInstance3D
var _lamp: MeshInstance3D
var _lamp_mat: StandardMaterial3D
var _spot_ias: Array = []
var _card_t: float = 0.0
var _pending_fish: String = ""


func _ready() -> void:
	add_to_group("harbor_feature")
	active = str(GameState.get_data("current_map", "island")) == "autumn"
	if not active:
		return
	_load()
	vmat = Props.mat(Color.WHITE, "", 0.9, true)
	session = FishingSession.new()
	_build_piers()
	_build_buildings()
	_build_spots()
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
			if typeof(l) == TYPE_DICTIONARY and HarborData.FISH.has(str((l as Dictionary).get("fish", ""))):
				lines.append({"fish": str(l["fish"]), "n": maxi(int(l.get("n", 1)), 1), "got": maxi(int(l.get("got", 0)), 0)})
		if lines.is_empty():
			continue
		clean.append({"sid": int(d.get("sid", 0)), "slot": clampi(int(d.get("slot", 0)), 0, 1),
			"kind": int(d.get("kind", 0)) % HarborData.SHIP_KINDS.size(), "lines": lines})
	save["ships"] = clean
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


# ================================================================ world helpers
func _gy(x: float, z: float) -> float:
	return GameState.ground_y(x, z)


func _w(v: Vector2, dy: float = 0.0) -> Vector3:
	return Vector3(v.x, _gy(v.x, v.y) + dy, v.y)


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
	# fish market stall
	var mk := Node3D.new()
	mk.name = "FishMarket"
	mk.position = _w(HarborData.MARKET_POS)
	add_child(mk)
	_mesh(mk, HarborModel.market_stall(), Vector3.ZERO)
	Props.add_box_collider(mk, Vector3(5.0, 1.0, 1.6), Vector3(0, 0.5, 0.2))
	var ms := SignBuilder.make_board("BALIK PAZARI", 3.6, 0.8, {"icon": "fish_levrek", "icon_bg": Color(1, 1, 1),
		"board": Color(0.95, 0.5, 0.2), "border": Color(0.98, 0.95, 0.88), "text": Color(1, 1, 1), "font_size": 84})
	ms.position = Vector3(0, 3.35, 1.2)
	mk.add_child(ms)
	var mia := _make_ia(mk, "Balık Pazarı", Vector3(0, 1.0, 2.2), 2.8)
	mia.interacted.connect(func(_p: Node) -> void: open_market())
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
## Adds a caught fish: inventory, album, counters, events. Returns {new, price, daily}.
func add_catch(fish: String, zone: String = "pier") -> Dictionary:
	var album: Dictionary = save["album"]
	var is_new := not album.has(fish)
	if is_new:
		album[fish] = {"n": 1, "first": GameState.now()}
	else:
		album[fish]["n"] = int(album[fish]["n"]) + 1
	save["caught"] = int(save["caught"]) + 1
	GameState.add_item(HarborData.item_id(fish), 1)
	_save()
	GameState.emit_event("fish_catch", {"fish": fish, "new": is_new, "rarity": HarborData.rarity(fish), "zone": zone})
	if is_new:
		GameState.emit_event("album_new", {"fish": fish})
	return {"new": is_new, "price": HarborData.sell_price(fish, GameState.today_key()), "daily": fish == daily()}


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


func sell_all() -> int:
	var total := 0
	var cnt := 0
	for f in fish_in_bag():
		var n := GameState.get_count(HarborData.item_id(str(f)))
		var c := sell_fish(str(f), n)
		total += c
		cnt += n
	if total > 0:
		UI.toast("%d balık satıldı: +%d altın" % [cnt, total], Color(1.0, 0.9, 0.4))
	return total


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


func market_items() -> Array:
	var items: Array = []
	var dk := GameState.today_key()
	var df := daily()
	items.append({"id": "info_daily", "name": "Günün balığı: %s" % HarborData.fish_name(df),
		"desc": "Bugün 2 kat altın! (%d altın)" % HarborData.sell_price(df, dk), "price": 0, "color": Color(1.0, 0.75, 0.2),
		"icon": "fish_" + df, "disabled": true, "badge": "x2"})
	var lv := rod_level()
	if lv < HarborData.max_rod():
		var up := int(HarborData.rod_info(lv + 1)["price"])
		items.append({"id": "rod_up", "name": HarborData.rod_info(lv + 1)["name"], "desc": "Balık daha çabuk gelir, nadir balık şansı artar",
			"price": up, "color": Color(0.95, 0.55, 0.2), "button": "Yükselt", "icon": "upgrade", "badge": "Olta %d" % lv,
			"disabled": not GameState.can_afford(up)})
	else:
		items.append({"id": "info_rod", "name": "Olta en iyi seviyede", "desc": "Harikasın!", "price": 0, "color": Color(0.7, 0.7, 0.7),
			"icon": "upgrade", "disabled": true, "badge": "Olta %d" % lv})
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
	if bag.is_empty():
		items.append({"id": "info_none", "name": "Henüz balığın yok", "desc": "İskeleye git, olta at!", "price": 0, "color": Color(0.6, 0.8, 0.95),
			"icon": "fish_hamsi", "disabled": true})
	else:
		items.append({"id": "sell_all", "name": "Hepsini sat", "desc": "Toplam %d altın" % total, "price": 0, "color": Color(1.0, 0.85, 0.3),
			"button": "Hepsini sat", "icon": "coin", "badge": str(total)})
	return items


func open_market() -> void:
	UI.open_shop("Balık Pazarı", market_items(), _on_market_select)


func _on_market_select(id: String) -> void:
	if id == "rod_up":
		upgrade_rod()
	elif id == "sell_all":
		sell_all()
	elif id.begins_with("sell1_"):
		var f := id.substr(6)
		var c := sell_fish(f, 1)
		if c > 0:
			UI.toast("+%d altın" % c, Color(1.0, 0.9, 0.4))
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
		var where := "iskele" if float(info["w_pier"]) > 0.0 else ""
		if float(info["w_rock"]) > 0.0:
			where += (" ve " if where != "" else "") + "kayalık"
		if album.has(f):
			items.append({"id": "fish_" + f, "name": str(info["name"]), "desc": "%s · %d altın" % [HarborData.stars_text(int(info["rarity"])), HarborData.sell_price(f, GameState.today_key())],
				"price": 0, "color": HarborData.rarity_color(int(info["rarity"])), "icon": "fish_" + f, "disabled": true, "badge": "x%d" % caught_count(f)})
		else:
			items.append({"id": "unk_" + f, "name": "???", "desc": "Yer: %s" % where, "price": 0, "color": Color(0.55, 0.6, 0.7),
				"icon": "fishsil_" + f, "disabled": true})
	return items


func open_album() -> void:
	UI.open_shop("Balık Albümü (%d/%d)" % [album_count(), HarborData.FISH_ORDER.size()], album_items(), _on_album_select)


func _on_album_select(id: String) -> void:
	if id.begins_with("ms_"):
		claim_milestone(int(id.substr(3)))
	UI.refresh_panel(album_items())


# ================================================================ ships
func _spawn_ship(slot: int, animate: bool) -> void:
	var sid := int(save["next_sid"])
	save["next_sid"] = sid + 1
	var lines := HarborData.make_order(sid, harbor_level(), GameState.today_key())
	(save["ships"] as Array).append({"sid": sid, "slot": slot, "kind": sid % HarborData.SHIP_KINDS.size(), "lines": lines})
	_save()
	_sync_ship(slot, animate)
	var n := get_node_or_null("/root/Notifier")
	if animate and n != null and n.has_method("notice"):
		n.call("notice", "ship_%d" % slot, "Rıhtıma bir gemi geldi!", "boat", 120.0)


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
	return GameState.get_count(HarborData.item_id(str(line["fish"])))


func give_to_ship(slot: int, line_i: int) -> int:
	var d := ship_at(slot)
	if d.is_empty() or line_i < 0 or line_i >= (d["lines"] as Array).size():
		return 0
	var line: Dictionary = d["lines"][line_i]
	var need := int(line["n"]) - int(line["got"])
	var n := mini(need, ship_line_have(line))
	if n <= 0:
		return 0
	GameState.remove_item(HarborData.item_id(str(line["fish"])), n)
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
	var coins := HarborData.order_reward(d["lines"])
	var before := harbor_level()
	(save["ships"] as Array).erase(d)
	save["ships_done"] = int(save["ships_done"]) + 1
	save["stars"] = int(save["stars"]) + 1
	save["next_at"][str(slot)] = GameState.now() + HarborData.SHIP_COOLDOWN
	GameState.add_coins(coins, "ship")
	_save()
	_depart_ship(slot)
	GameState.emit_event("ship_done", {"sid": int(d["sid"]), "coins": coins})
	var lv := harbor_level()
	if lv > before:
		GameState.emit_event("harbor_level", {"level": lv})
		_build_decor()
		_poll_t = 0.0
		get_tree().create_timer(2.8).timeout.connect(func() -> void:
			UI.celebrate("Liman Büyüdü!", "Liman seviye %d" % lv, "star"))
	UI.celebrate("Gemi Yola Çıktı!", "+%d altın, +1 liman yıldızı" % coins, "boat")


func poll_ships() -> void:
	var now := GameState.now()
	for slot in _slot_count():
		if not ship_at(slot).is_empty():
			continue
		var na := float((save["next_at"] as Dictionary).get(str(slot), 0.0))
		# clock moved back? never wait longer than one cooldown
		na = minf(na, now + HarborData.SHIP_COOLDOWN)
		if now >= na:
			_spawn_ship(slot, true)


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
			items.append({"id": "give_%d_%d" % [slot, i], "name": "%s x%d" % [HarborData.fish_name(str(l["fish"])), int(l["n"])],
				"desc": "%s istiyor · sende %d" % [kind["name"], have], "price": 0, "color": HarborData.rarity_color(HarborData.rarity(str(l["fish"]))),
				"icon": "fish_" + str(l["fish"]), "badge": "Tamam" if left <= 0 else "%d/%d" % [int(l["got"]), int(l["n"])],
				"button": "Tamamlandı" if left <= 0 else "Ver", "disabled": left <= 0 or have <= 0})
		items.append({"id": "give_all_%d" % slot, "name": "Hepsini ver", "desc": "Ödül: %d altın + yıldız" % HarborData.order_reward(d["lines"]),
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
func spot_world(i: int) -> Vector3:
	var sp: Dictionary = HarborData.SPOTS[i]
	var p: Vector2 = sp["pos"]
	return Vector3(p.x, HarborData.DECK_Y if str(sp["zone"]) == "pier" else _gy(p.x, p.y), p.y)


func start_fishing(i: int) -> void:
	if fishing or not active:
		return
	var pl := GameState.get_player()
	if pl == null:
		return
	spot_i = i
	fishing = true
	var sp: Dictionary = HarborData.SPOTS[i]
	var d: Vector2 = sp["dir"]
	var pos := spot_world(i)
	_player_pos = pos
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
	var dist := HarborData.CAST_DIST
	var bp := pos + Vector3(d.x, 0, d.y) * dist
	while _gy(bp.x, bp.z) > WATER_Y - 0.3 and dist < 14.0:
		dist += 1.0
		bp = pos + Vector3(d.x, 0, d.y) * dist
	_bobber_home = Vector3(bp.x, WATER_Y + 0.1, bp.z)
	session.start(str(sp["zone"]), rod_level(), int(save["bad_streak"]))
	session.state_changed.connect(_on_session_state)
	_ui = FishingUI.new()
	_ui.action.connect(_on_action)
	_ui.finished.connect(stop_fishing)
	add_child(_ui)
	_ui.set_state("idle")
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
	if _ui != null and is_instance_valid(_ui):
		_ui.queue_free()
	_ui = null
	var pl := GameState.get_player()
	if pl != null:
		pl.call("set_controls_enabled", true, "fishing")
	spot_i = -1


func _on_action() -> void:
	if not fishing:
		return
	if _ui != null and _ui.has_card():
		_ui.hide_catch()
	match session.state:
		"idle":
			session.cast()
		"caught":
			session.reset_for_next()
			session.cast()
		"bite", "reel":
			var r := session.tap()
			Haptics.play("light")
			if r == "reel":
				_ui.set_progress(session.progress())
				_tug()
			elif r == "caught":
				_finish_catch()
		"wait":
			_ui.hint("Biraz sabret, şamandıra batınca bas!")
			_jiggle()


func _on_session_state(s: String) -> void:
	if _ui == null:
		return
	match s:
		"idle":
			_bobber.visible = false
			_line.visible = false
			_ui.set_state("idle")
		"wait":
			_bobber.position = _bobber_home
			_bobber.visible = true
			_bang.visible = false
			_ripple.visible = false
			_ui.set_state("away" if session.misses > 0 and _ui_away() else "wait")
			Sfx.play("splash")
		"bite":
			_bang.visible = true
			_ripple.visible = true
			_ui.set_state("bite")
			Haptics.play("medium")
		"reel":
			_ui.set_state("reel", session.fish, 0.0)
			_bang.visible = false


func _ui_away() -> bool:
	return session.misses > 0 and session.fish == ""


func _finish_catch() -> void:
	var fish := session.fish
	var res := add_catch(fish, session.zone)
	save["bad_streak"] = session.bad_streak
	_save()
	_bobber.visible = false
	_bang.visible = false
	_line.visible = false
	_ui.set_state("caught")
	_ui.show_catch(fish, bool(res["new"]), int(res["price"]), bool(res["daily"]))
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
	for slot in ship_nodes:
		var n: Node3D = ship_nodes[slot]
		if is_instance_valid(n) and n.get_meta("ia") != null and (n.get_meta("ia") as Interactable).enabled:
			n.position.y = float((n.get_meta("home") as Vector3).y) + sin(_t * 1.2 + float(slot)) * 0.05
			n.rotation.z = sin(_t * 0.9 + float(slot)) * 0.02
	if fishing:
		session.tick(delta)
		if _bobber.visible:
			var bob := sin(_t * 3.0) * 0.04
			if session.state == "bite":
				bob = -0.18 + sin(_t * 22.0) * 0.07
				_ripple.scale = Vector3.ONE * (1.0 + fmod(_t * 1.6, 1.0))
			_bobber.position.y = WATER_Y + 0.1 + bob if session.state != "reel" else _bobber.position.y
			var a := _player_pos + Vector3(0, 1.6, 0)
			var b := _bobber.position
			_line.visible = true
			var mid := (a + b) * 0.5
			_line.global_position = mid
			(_line.mesh as CylinderMesh).height = a.distance_to(b)
			_line.look_at_from_position(mid, b, Vector3.UP)
			_line.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	# lighthouse lamp at night
	if _lamp_mat != null:
		var dn := get_tree().get_first_node_in_group("day_night")
		var night := 0.0
		if dn != null:
			night = float(dn.get("_night_f"))
		_lamp_mat.emission_energy_multiplier = night * 2.0
		if _beam != null:
			_beam.visible = night > 0.3 and Quality.tier != Quality.Tier.LOW
			if _beam.visible:
				_beam.get_parent().rotate_y(delta * 0.8)
