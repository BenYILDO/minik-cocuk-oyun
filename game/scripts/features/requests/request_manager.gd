extends Node
## Köylü İstekleri (villager requests). Group "request_manager". Island map only (needs the villagers).
##  - 3 requests every in-game morning (day/night clock) / real day, from different villagers
##  - "!" bubble above a villager with a new request, "?" while it is in progress
##  - the villager dialog (E) offers / reminds / delivers; activities: mowing, dog play, park play, tag
##  - friendship hearts (0..10) per villager with one-time gifts at 3 / 6 / 10 hearts
## Save: GameState data "requests" {date, gday, list, tracked, cut, done_total}, "villager_hearts" {name: n},
## "friend_gifts" {name: [milestones]}. See docs in request_data.gd for the request dict.

signal requests_changed

const RD := preload("res://scripts/features/requests/request_data.gd")
const Mow := preload("res://scripts/features/requests/mow_lawn.gd")
const TagGame := preload("res://scripts/features/requests/tag_game.gd")
const ReqPanel := preload("res://scripts/features/requests/request_panel.gd")
const Icons := preload("res://scripts/core/icons.gd")
const CropData := preload("res://scripts/features/farm/crop_data.gd")
const Layout := preload("res://scripts/core/layout.gd")
const VDataRef := preload("res://scripts/features/villagers/villager_data.gd")

const STATE_KEY := "requests"
const HEARTS_KEY := "villager_hearts"
const GIFTS_KEY := "friend_gifts"
const MORNING_HOUR := 6.0
const NEAR_DOG_R := 20.0
const LAWN_SIZE := Vector2(7.0, 4.0)
const LAWN_BACK := 6.9
const GIFT_COINS := {3: 50, 6: 100, 10: 200}
const GIFT_FURN := {3: ["plant", "rug"], 6: ["picture", "toybox", "table"], 10: ["shelf", "bed_big", "fridge"]}

var _st: Dictionary = {}
var _vnodes: Dictionary = {}           # villager name -> Node3D
var _marks: Dictionary = {}            # villager name -> Node3D (bubble root)
var _mark_tex: Dictionary = {}
var _lawns: Dictionary = {}            # villager name -> mow_lawn node
var _tag: Node = null
var _tag_req: String = ""
var _t: float = 0.0
var _poll: float = 0.0
var _save_t: float = 0.0
var _cut_dirty: bool = false
var _last_hour: float = -1.0
var _hint_cd: float = 0.0
var _dlg_id: String = ""
var _bound: bool = false
var _hud: CanvasLayer = null
var _hud_title: Label = null
var _hud_bar: ProgressBar = null
var _hud_kind: String = ""
var _celebrated_day: int = -1
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("request_manager")
	rng.randomize()
	_load_state()
	GameState.game_event.connect(_on_event)
	UI.panel_closed.connect(func() -> void: _dlg_id = "")


# ================================================================ state
func _load_state() -> void:
	var raw: Variant = GameState.get_data(state_key(), {})
	_st = raw if typeof(raw) == TYPE_DICTIONARY else {}
	if typeof(_st.get("list")) != TYPE_ARRAY:
		_st["list"] = []
	var clean: Array = []
	for r in _st["list"]:
		if typeof(r) == TYPE_DICTIONARY and (r as Dictionary).has("kind") and (r as Dictionary).has("villager") \
				and RD.KINDS.has(str((r as Dictionary)["kind"])):
			clean.append(_fix(r as Dictionary))
	_st["list"] = clean
	_st["date"] = str(_st.get("date", ""))
	_st["gday"] = int(_st.get("gday", 0))
	_st["tracked"] = str(_st.get("tracked", ""))
	_st["done_total"] = int(_st.get("done_total", 0))
	if typeof(_st.get("cut")) != TYPE_DICTIONARY:
		_st["cut"] = {}
	if typeof(_st.get("story_done")) != TYPE_ARRAY:
		_st["story_done"] = []


## Defaults for every request field (backward compatible with older / partial saves).
func _fix(r: Dictionary) -> Dictionary:
	var base := {"id": "r_%d" % rng.randi(), "state": "new", "help": false, "coins": 0, "item_id": "", "item_n": 0,
		"crop": "", "n": 1, "progress": 0, "need": "", "story": ""}
	for k in base:
		if not r.has(k):
			r[k] = base[k]
	r["state"] = str(r["state"]) if ["new", "active", "done"].has(str(r["state"])) else "new"
	r["n"] = maxi(1, int(r["n"]))
	r["progress"] = int(r["progress"])
	r["coins"] = int(r["coins"])
	r["item_n"] = int(r["item_n"])
	r["help"] = bool(r["help"])
	return r


func _save() -> void:
	GameState.set_data(state_key(), _st)
	requests_changed.emit()


func get_list() -> Array:
	return _st["list"]


func find(id: String) -> Dictionary:
	for r in _st["list"]:
		if str((r as Dictionary)["id"]) == id:
			return r
	return {}


## The request of this villager that is still open (new / active); {} if none.
func request_for(vname: String) -> Dictionary:
	for r in _st["list"]:   # story requests first
		var sd: Dictionary = r
		if str(sd["villager"]) == vname and str(sd["state"]) != "done" and str(sd.get("story", "")) != "":
			return sd
	for r in _st["list"]:
		var d: Dictionary = r
		if str(d["villager"]) == vname and str(d["state"]) != "done":
			return d
	return {}


func open_count() -> int:
	var n := 0
	for r in _st["list"]:
		if str((r as Dictionary)["state"]) != "done":
			n += 1
	return n


func new_count() -> int:
	var n := 0
	for r in _st["list"]:
		if str((r as Dictionary)["state"]) == "new":
			n += 1
	return n


func gday() -> int:
	return int(_st["gday"])


func done_total() -> int:
	return int(_st["done_total"])


func has_attention() -> bool:
	return new_count() > 0


# ================================================================ context + new day
func dog_owned() -> bool:
	var d: Variant = GameState.get_data("dog", null)
	return typeof(d) == TYPE_DICTIONARY and bool((d as Dictionary).get("owned", false))


func dog_name() -> String:
	var d: Variant = GameState.get_data("dog", null)
	if typeof(d) == TYPE_DICTIONARY:
		return str((d as Dictionary).get("name", "Köpeğin"))
	return "Köpeğin"


func make_ctx(exclude: Array = []) -> Dictionary:
	var bond := 1
	var d: Variant = GameState.get_data("dog", null)
	if typeof(d) == TYPE_DICTIONARY and int((d as Dictionary).get("bond_xp", 0)) >= 50:
		bond = 2
	var ctx := {"crops": CropData.unlocked_ids(), "dog": dog_owned(), "bond": bond, "exclude": exclude,
		"day": "%d" % int(_st["gday"])}
	if map_id() != "island":
		ctx["pool"] = villager_pool()
		ctx["goods"] = available_goods()
	return ctx


## A new request day: open ones are replaced by fresh ones (accepted ones stay until finished).
func new_day(announce: bool = true) -> void:
	_st["gday"] = int(_st["gday"]) + 1
	var keep: Array = []
	var excl: Array = []
	for r in _st["list"]:
		var rd: Dictionary = r
		if str(rd["state"]) == "active" or (str(rd.get("story", "")) != "" and str(rd["state"]) != "done"):
			keep.append(r)
			excl.append(str(rd["villager"]))
	var fresh := RD.generate(rng, make_ctx(excl), RD.DAILY_COUNT)
	for fr in fresh:  # island-1 earnings multiplier (shown and paid amount stay the same)
		fr["coins"] = GameState.island_earn(int(fr["coins"]))
	_st["list"] = keep + fresh
	_st["date"] = GameState.today_key()
	ensure_story(false)
	var cut: Dictionary = _st["cut"]
	for k in cut.keys():
		var mr := request_for_kind(str(k), "mow")
		# a fresh (not carried-over) mow request starts with a tall lawn again
		if mr.is_empty() or str(mr["state"]) != "active":
			cut.erase(k)
	if _tracked_gone():
		_st["tracked"] = ""
	_celebrated_day = -1
	_save()
	_sync_lawns()
	_refresh_marks()
	if announce:
		var nt := get_node_or_null("/root/Notifier")
		if nt != null:
			nt.call("notice", "requests_new", "Köylülerin yeni istekleri var!", "heart", 20.0)


func request_for_kind(vname: String, kind: String) -> Dictionary:
	for r in _st["list"]:
		var d: Dictionary = r
		if str(d["villager"]) == vname and str(d["kind"]) == kind:
			return d
	return {}


func _tracked_gone() -> bool:
	var tid := str(_st["tracked"])
	if tid == "":
		return false
	var r := find(tid)
	return r.is_empty() or str(r["state"]) == "done"


# ================================================================ binding to the world
func _bind() -> void:
	var vm := get_tree().get_first_node_in_group("villager_manager")
	if vm == null:
		return
	var vs: Array = vm.get("villagers")
	if vs.is_empty():
		return
	_bound = true
	for v in vs:
		var vn := str(v.get("vname"))
		_vnodes[vn] = v
		_marks[vn] = _make_mark(v as Node3D)
	if (_st["list"] as Array).is_empty() or str(_st["date"]) != GameState.today_key():
		new_day(not (_st["list"] as Array).is_empty())
	else:
		_sync_lawns()
	ensure_story()
	_refresh_marks()


func villager_node(vname: String) -> Node3D:
	return _vnodes.get(vname) as Node3D


func villager_pos(vname: String) -> Vector3:
	var v := villager_node(vname)
	return v.global_position if v != null else Vector3.ZERO


func _player() -> Node3D:
	return GameState.get_player() as Node3D


# ================================================================ bubbles above heads
func _circle_tex(border: Color) -> ImageTexture:
	var key := border.to_html()
	if _mark_tex.has(key):
		return _mark_tex[key]
	var s := 96
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(48, 44)
	for y in s:
		for x in s:
			var p := Vector2(x, y)
			var d := p.distance_to(c)
			var a := 0.0
			var col := Color.WHITE
			if d <= 42.0:
				a = clampf(42.0 - d, 0.0, 1.0)
				if d > 34.0:
					col = border
			# little tail below the circle
			if y >= 78 and y < 94:
				var w := (94.0 - float(y)) * 0.55
				if absf(float(x) - 48.0) < w:
					a = 1.0
					col = border if absf(float(x) - 48.0) > w - 3.0 or y > 90 else Color.WHITE
			if a > 0.0:
				img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	var tex := ImageTexture.create_from_image(img)
	_mark_tex[key] = tex
	return tex


func _make_mark(v: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "ReqMark"
	var tag: Variant = v.get("_tag")
	var top := 1.9
	if tag is Node3D:
		top = (tag as Node3D).position.y + 0.58
	root.position = Vector3(0, top, 0)
	root.visible = false
	var q := QuadMesh.new()
	q.size = Vector2(0.62, 0.62)
	var mi := MeshInstance3D.new()
	mi.name = "Bubble"
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = _circle_tex(Color(1.0, 0.6, 0.1))
	m.no_depth_test = true
	m.render_priority = 4
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 55.0
	root.add_child(mi)
	var lb := Label3D.new()
	lb.name = "Glyph"
	lb.text = "!"
	lb.font_size = 120
	lb.pixel_size = 0.0035
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.render_priority = 5
	lb.outline_size = 0
	lb.modulate = Color(0.95, 0.5, 0.05)
	lb.position = Vector3(0, 0.04, 0.01)
	lb.visibility_range_end = 55.0
	root.add_child(lb)
	v.add_child(root)
	return root


func _set_mark(root: Node3D, glyph: String, col: Color) -> void:
	root.visible = glyph != ""
	if glyph == "":
		return
	(root.get_node("Glyph") as Label3D).text = glyph
	(root.get_node("Glyph") as Label3D).modulate = col.darkened(0.1)
	((root.get_node("Bubble") as MeshInstance3D).material_override as StandardMaterial3D).albedo_texture = _circle_tex(col)


func _refresh_marks() -> void:
	for vn in _marks:
		var root := _marks[vn] as Node3D
		if root == null or not is_instance_valid(root):
			continue
		var r := request_for(str(vn))
		if r.is_empty():
			_set_mark(root, "", Color.WHITE)
		elif str(r["state"]) == "new":
			_set_mark(root, "!", Color(1.0, 0.6, 0.1))
		else:
			_set_mark(root, "?", Color(0.25, 0.55, 0.95))


func mark_glyph(vname: String) -> String:
	var root := _marks.get(vname) as Node3D
	if root == null or not root.visible:
		return ""
	return (root.get_node("Glyph") as Label3D).text


# ================================================================ frame
func _process(delta: float) -> void:
	_t += delta
	_hint_cd = maxf(0.0, _hint_cd - delta)
	if not _bound:
		_poll += delta
		if _poll >= 0.25:
			_poll = 0.0
			_bind()
		return
	# bob + hide while the villager shows a chat bubble
	var k := 0
	for vn in _marks:
		var root := _marks[vn] as Node3D
		if root == null or not is_instance_valid(root) or not root.visible:
			k += 1
			continue
		var v := _vnodes[vn] as Node3D
		var bub: Variant = v.get("_bubble")
		var talking: bool = bub is Label3D and (bub as Label3D).visible
		var tagv: Variant = v.get("_tag")
		var base := 2.0
		if tagv is Node3D:
			base = (tagv as Node3D).position.y + 0.58
		root.position.y = base + sin(_t * 3.0 + float(k)) * 0.06
		(root.get_node("Bubble") as Node3D).visible = not talking
		(root.get_node("Glyph") as Node3D).visible = not talking
		k += 1
	_poll += delta
	if _poll >= 0.5:
		_poll = 0.0
		_check_morning()
		_ensure_mower()
	_save_t += delta
	if _save_t >= 1.5:
		_save_t = 0.0
		if _cut_dirty:
			_cut_dirty = false
			_store_cuts()


## New in-game day when the clock passes 6:00 (or wraps / is set past it, e.g. after sleeping).
func _check_morning() -> void:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn == null:
		return
	var h := float(dn.get("hour"))
	if _last_hour >= 0.0:
		var crossed := (_last_hour < MORNING_HOUR and h >= MORNING_HOUR) or (h < _last_hour - 1.0 and h >= MORNING_HOUR)
		if crossed:
			new_day(true)
	_last_hour = h


# ================================================================ events -> progress
func _on_event(ev: String, p: Dictionary) -> void:
	handle_event(ev, p)


func handle_event(ev: String, p: Dictionary) -> void:
	match ev:
		"quest_complete", "boathouse_build", "house_upgrade":
			if _bound:
				ensure_story()
		"dog_ball_throw":
			_bump("dog_ball", true)
		"dog_trick":
			if str(p.get("trick", "")) != "fetch":
				_bump("dog_trick", true)
		"slide_ride":
			_bump("park_slide", false)
		"tramp_bounce":
			_bump("park_tramp", false)


func _bump(kind: String, needs_near: bool) -> void:
	for r in _st["list"]:
		var d: Dictionary = r
		if str(d["kind"]) != kind or str(d["state"]) != "active":
			continue
		var vn := str(d["villager"])
		var v := villager_node(vn)
		if needs_near and v != null:
			var pl := _player()
			if pl != null and Vector2(pl.global_position.x - v.global_position.x, pl.global_position.z - v.global_position.z).length() > NEAR_DOG_R:
				if _hint_cd <= 0.0:
					_hint_cd = 6.0
					UI.toast("%s seni göremiyor, ona yaklaş!" % vn, Color(1.0, 0.9, 0.6))
				continue
		d["progress"] = mini(int(d["progress"]) + 1, int(d["n"]))
		if v != null and v.has_method("cheer"):
			v.call("cheer")
		if int(d["progress"]) >= int(d["n"]):
			_complete(d)
		else:
			_save()
			UI.toast("%s: Süper! %d/%d" % [vn, int(d["progress"]), int(d["n"])], Color(1.0, 0.9, 0.7))
		return


# ================================================================ dialog
func on_villager_talk(v: Node, _player_node: Node) -> bool:
	var r := request_for(str(v.get("vname")))
	if r.is_empty():
		return false
	open_request_dialog(r)
	return true


func _have(r: Dictionary) -> int:
	return GameState.get_count(RD.need_key(r))


func open_request_dialog(r: Dictionary) -> void:
	var vn := str(r["villager"])
	var kind := str(r["kind"])
	var state := str(r["state"])
	var msg := ""
	var opts: Array = []
	var later := {"id": "later", "text": "Şimdi değil", "icon": "", "color": UI.COL_RED}
	if state == "new":
		msg = RD.offer_text(r, dog_name())
		if kind == "deliver" and _have(r) >= int(r["n"]):
			opts = [{"id": "give", "text": "Ver", "icon": Icons.resolve(RD.need_key(r)), "color": UI.COL_GREEN}, later]
		else:
			var yes_text := "Tamam, getiririm!" if kind == "deliver" else "Tamam, yardım ederim!"
			opts = [{"id": "yes", "text": yes_text, "icon": "check", "color": UI.COL_GREEN}, later]
	else:
		match kind:
			"deliver":
				msg = "Hâlâ %d %s bekliyorum. Sende %d tane var." % [int(r["n"]), RD.need_name(r).to_lower(), _have(r)]
				if _have(r) >= int(r["n"]):
					opts = [{"id": "give", "text": "Ver", "icon": Icons.resolve(RD.need_key(r)), "color": UI.COL_GREEN}, later]
				else:
					opts = [{"id": "ok", "text": "Tamam", "icon": "check", "color": UI.COL_GREEN}]
			"mow":
				msg = "Çimlerin %%%d kadarı biçildi. Makineyle çimlerin üstünde yürümeye devam et!" % int(r["progress"])
				opts = [{"id": "ok", "text": "Tamam", "icon": "check", "color": UI.COL_GREEN}]
			"park_tag":
				msg = "Yakalayamadın mı? Tekrar deneyelim, bu sefer yavaş kaçarım!"
				opts = [{"id": "retry", "text": "Başla!", "icon": "heart", "color": UI.COL_GREEN}, later]
			_:
				msg = "%s Şimdiye kadar %d/%d." % [RD.desc(r), int(r["progress"]), int(r["n"])]
				opts = [{"id": "ok", "text": "Tamam", "icon": "check", "color": UI.COL_GREEN}]
	_dlg_id = str(r["id"])
	var ic := RD.icon(r)
	if not Icons.has(ic):
		ic = "heart"
	# UI closes the panel (panel_closed wipes _dlg_id) BEFORE calling back: carry the request id in the callable
	UI.open_dialog(vn, msg, opts, Callable(self, "_on_dialog").bind(str(r["id"])), ReqPanel.dialog_extra(self, r), ic)


func _on_dialog(id: String, req_id: String = "") -> void:
	var r := find(req_id if req_id != "" else _dlg_id)
	_dlg_id = ""
	if r.is_empty():
		return
	match id:
		"yes":
			accept_request(str(r["id"]))
		"give":
			if str(r["state"]) == "new":
				accept_request(str(r["id"]))
			deliver_request(str(r["id"]))
		"retry":
			_start_tag(r)
		"ok":
			_ensure_mower()


# ================================================================ accept / deliver / complete
func accept_request(id: String) -> bool:
	var r := find(id)
	if r.is_empty() or str(r["state"]) != "new":
		return false
	r["state"] = "active"
	var vn := str(r["villager"])
	var kind := str(r["kind"])
	_save()
	_refresh_marks()
	match kind:
		"deliver":
			UI.toast("Tamam! %d %s götüreceksin." % [int(r["n"]), RD.need_name(r).to_lower()], Color(0.7, 1.0, 0.7))
		"mow":
			_sync_lawns()
			_ensure_mower()
			UI.toast("Çim biçme makinesi sende! Çimlerin üstünde yürü.", Color(0.7, 1.0, 0.7))
		"dog_ball":
			if GameState.get_count("toy_ball") <= 0:
				GameState.add_item("toy_ball", 1)
				UI.toast("%s sana bir oyuncak top verdi!" % vn, Color(1.0, 0.85, 0.5))
			UI.toast("Köpeğine yaklaş, menüden 'Top at'ı seç. (C: çağır)", Color(0.7, 1.0, 0.7))
		"dog_trick":
			UI.toast("Köpeğine yaklaş, menüden bir numara seç. (C: çağır)", Color(0.7, 1.0, 0.7))
		"park_slide", "park_tramp":
			UI.toast("Oyun parkına git!", Color(0.7, 1.0, 0.7))
		"park_tag":
			_start_tag(r)
	return true


func deliver_request(id: String) -> bool:
	var r := find(id)
	if r.is_empty() or str(r["kind"]) != "deliver" or str(r["state"]) == "done":
		return false
	var n := int(r["n"])
	if not GameState.remove_item(RD.need_key(r), n):
		UI.toast("Yeterli %s yok!" % RD.need_name(r).to_lower(), Color(1.0, 0.7, 0.4))
		return false
	r["progress"] = n
	_complete(r)
	return true


## Finish a request: reward, hearts, thank-you, quest event.
func _complete(r: Dictionary) -> void:
	if str(r["state"]) == "done":
		return
	r["state"] = "done"
	r["progress"] = int(r["n"])
	_st["done_total"] = int(_st["done_total"]) + 1
	if str(_st["tracked"]) == str(r["id"]):
		_st["tracked"] = ""
	var vn := str(r["villager"])
	var coins := int(r["coins"])
	var rewards := ""
	if coins > 0:
		GameState.add_coins(coins, "villager_request")
		rewards = "+%d altın" % coins
	elif str(r["item_id"]) != "":
		GameState.add_item(str(r["item_id"]), int(r["item_n"]))
		rewards = "+%d %s" % [int(r["item_n"]), RD.item_label(str(r["item_id"]))]
	var gained := RD.hearts_for(r)
	var v := villager_node(vn)
	if v != null:
		if v.has_method("cheer"):
			v.call("cheer")
		_hearts_fx(v.global_position + Vector3(0, 1.3, 0))
	UI.toast("%s: %s" % [vn, RD.thanks_text(r)], Color(1.0, 0.85, 0.92))
	if rewards != "":
		UI.toast(rewards, Color(1.0, 0.9, 0.3))
	else:
		UI.toast("Yardım ettin! %s +%d kalp" % [vn, gained], Color(1.0, 0.6, 0.75))
	_hud_hide()
	_stop_mowing_if(vn)
	_save()
	_refresh_marks()
	add_hearts(vn, gained)
	GameState.emit_event("request_done", {"villager": vn, "kind": str(r["kind"]), "help": bool(r["help"])})
	var part := str(r.get("story", ""))
	if part != "":
		var sdn: Array = _st["story_done"]
		if not sdn.has(part):
			sdn.append(part)
		_save()
		GameState.emit_event("boat_part_earned", {"part": part, "item": str(r["item_id"]), "n": int(r["item_n"])})
	_check_all_done()


# ================================================================ maps + story requests
func map_id() -> String:
	var vm := get_tree().get_first_node_in_group("villager_manager") if is_inside_tree() else null
	if vm != null and vm.get("map_id") != null:
		return str(vm.get("map_id"))
	return str(GameState.get_data("current_map", "island"))


## Saved per island so trips do not wipe the other island's requests.
func state_key() -> String:
	var m := map_id()
	return STATE_KEY if m == "island" else STATE_KEY + "_" + m


func villager_pool() -> Array:
	var m := map_id()
	if m == "island":
		return RD.VILLAGERS
	return VDataRef.request_villagers(m)


## Goods the player can get on this island (requests never ask for something unreachable).
func available_goods() -> Array:
	var out: Array = []
	var m := map_id()
	if m == "autumn":
		out = ["fish_hamsi", "fish_sardalya", "fish_istavrit"]
		if GameState.get_count("fish_cipura") > 0:
			out.append("fish_cipura")
		if GameState.get_level("barn_level") >= 1:
			out.append_array(["prod_egg", "prod_milk", "prod_wool"])
	elif m == "winter":
		out = ["firewood"]
	for g in ["apple", "smoked_fish", "honey"]:
		if GameState.get_count(g) > 0 or GameState.get_flag("seen_" + g):
			out.append(g)
	return out


func _quests() -> Node:
	return get_tree().get_first_node_in_group("quest_manager") if is_inside_tree() else null


## Is the story request for `part` due now? (its quest gate is passed, the part is not earned yet)
func story_due(part: String) -> bool:
	if map_id() != "island" or not RD.STORY.has(part):
		return false
	if (_st["story_done"] as Array).has(part) or find("story_" + part).size() > 0:
		return false
	var s: Dictionary = RD.STORY[part]
	if GameState.get_count(str(s["item"])) > 0:
		return false
	var b: Variant = GameState.get_data("boat", {})
	var boat: Dictionary = b if typeof(b) == TYPE_DICTIONARY else {}
	var lvl := int(boat.get("level", 0))
	if part == "sail_cloth":
		if lvl >= 2 or bool(boat.get("sail_cloth", false)):
			return false
	elif bool(boat.get("built", false)) or lvl >= 1:
		return false
	elif typeof(boat.get("parts")) == TYPE_DICTIONARY and int((boat["parts"] as Dictionary).get(part, 0)) > 0:
		return false
	var q := _quests()
	if q == null or not q.has_method("is_completed"):
		return false
	return bool(q.call("is_completed", str(s["after"])))


## Add due story requests at once (no waiting for the morning). Returns how many were added.
func ensure_story(announce: bool = true) -> int:
	var added := 0
	for part in RD.STORY:
		if story_due(str(part)):
			var r := RD.make_story(str(part))
			# the villager's daily request (not yet accepted) makes room for the story one
			for o in (_st["list"] as Array).duplicate():
				var od: Dictionary = o
				if str(od["villager"]) == str(r["villager"]) and str(od["state"]) == "new" and str(od.get("story", "")) == "":
					(_st["list"] as Array).erase(o)
			(_st["list"] as Array).append(r)
			added += 1
	if added > 0:
		_save()
		_refresh_marks()
		if announce:
			UI.toast_icon("boat", "Kayık için yardım lazım! Köylülere bak.", Color(1.0, 0.9, 0.6))
	return added


func _check_all_done() -> void:
	if open_count() == 0 and _celebrated_day != int(_st["gday"]) and not (_st["list"] as Array).is_empty():
		_celebrated_day = int(_st["gday"])
		get_tree().create_timer(0.8).timeout.connect(func() -> void:
			UI.celebrate("Bugünkü İstekler Tamam!", "Köylüler sana çok teşekkür ediyor!", "heart"))


# ================================================================ hearts + gifts
func hearts_dict() -> Dictionary:
	var h: Variant = GameState.get_data(HEARTS_KEY, {})
	return h if typeof(h) == TYPE_DICTIONARY else {}


func get_hearts(vname: String) -> int:
	return clampi(int(hearts_dict().get(vname, 0)), 0, RD.MAX_HEARTS)


func gifts_of(vname: String) -> Array:
	var g: Variant = GameState.get_data(GIFTS_KEY, {})
	var out: Array = []
	if typeof(g) == TYPE_DICTIONARY and typeof((g as Dictionary).get(vname)) == TYPE_ARRAY:
		for m in (g as Dictionary)[vname]:
			out.append(int(m))      # JSON round trip gives floats
	return out


func add_hearts(vname: String, n: int) -> int:
	var h := hearts_dict()
	var before := clampi(int(h.get(vname, 0)), 0, RD.MAX_HEARTS)
	var after := mini(RD.MAX_HEARTS, before + n)
	h[vname] = after
	GameState.set_data(HEARTS_KEY, h)
	for m in RD.GIFT_AT:
		if before < int(m) and after >= int(m) and not gifts_of(vname).has(int(m)):
			_give_gift(vname, int(m))
	requests_changed.emit()
	return after - before


func _give_gift(vname: String, milestone: int) -> void:
	var g: Variant = GameState.get_data(GIFTS_KEY, {})
	var gd: Dictionary = g if typeof(g) == TYPE_DICTIONARY else {}
	var arr: Array = gifts_of(vname)
	arr.append(milestone)
	gd[vname] = arr
	GameState.set_data(GIFTS_KEY, gd)
	var coins: int = GameState.island_earn(int(GIFT_COINS[milestone]))
	GameState.add_coins(coins, "villager_gift")
	var extra := ""
	if milestone == 3:
		var crops := CropData.unlocked_ids()
		var seed_id := "seed_" + str(crops[crops.size() - 1])
		GameState.add_item(seed_id, 3)
		extra = ", 3 " + RD.item_label(seed_id)
	elif milestone == 6:
		GameState.add_item("toy_ball", 1)
		extra = ", oyuncak top"
	var house := get_tree().get_first_node_in_group("house")
	if house != null and house.has_method("grant_furniture"):
		for fid in GIFT_FURN[milestone]:
			if bool(house.call("grant_furniture", str(fid))):
				var fd := _furn_name(str(fid))
				extra += ", " + fd
				break
	var text := "%s: %d kalp! Hediye: +%d altın%s" % [vname, milestone, coins, extra]
	get_tree().create_timer(1.1).timeout.connect(func() -> void:
		UI.celebrate("Yeni Arkadaşlık!", text, "gift"))


func _furn_name(id: String) -> String:
	var Furn: GDScript = load("res://scripts/features/house/house_furniture.gd")
	var d: Dictionary = Furn.call("get_def", id)
	return str(d.get("name", id))


func _hearts_fx(pos: Vector3) -> void:
	for i in 4:
		var h := Node3D.new()
		var a := rng.randf() * TAU
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.3, 0.5)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.25, 0.45)
		m.emission_energy_multiplier = 0.8
		for sx in [-1.0, 1.0]:
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.07
			sm.height = 0.14
			sm.radial_segments = 8
			sm.rings = 4
			mi.mesh = sm
			mi.material_override = m
			mi.position = Vector3(sx * 0.05, 0.04, 0)
			h.add_child(mi)
		var cone := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.21, 0.15, 0.08)
		cone.mesh = pm
		cone.material_override = m
		cone.position = Vector3(0, -0.04, 0)
		cone.rotation_degrees = Vector3(0, 0, 180)
		h.add_child(cone)
		add_child(h)
		h.global_position = pos + Vector3(sin(a) * 0.3, 0, cos(a) * 0.3)
		h.scale = Vector3.ONE * 0.1
		var tw := h.create_tween()
		tw.set_parallel(true)
		tw.tween_property(h, "position:y", h.position.y + 1.1, 1.3).set_delay(float(i) * 0.12)
		tw.tween_property(h, "scale", Vector3.ONE * 1.5, 0.4).set_delay(float(i) * 0.12)
		tw.chain().tween_property(h, "scale", Vector3.ZERO, 0.3)
		tw.chain().tween_callback(h.queue_free)


# ================================================================ lawns + mowing
func lawn_for(vname: String) -> Node3D:
	return _lawns.get(vname) as Node3D


## Lawn patch of a house yard behind the villager's house.
func lawn_center(house: int) -> Vector2:
	var hp: Vector2 = Layout.HOUSES[house][0]
	var yaw: float = Layout.HOUSES[house][1]
	var fwd := Vector2(sin(yaw), cos(yaw))
	return hp - fwd * LAWN_BACK


func _sync_lawns() -> void:
	var want: Dictionary = {}
	for r in _st["list"]:
		var d: Dictionary = r
		if str(d["kind"]) == "mow":
			want[str(d["villager"])] = d
	for vn in _lawns.keys():
		if not want.has(vn):
			var old := _lawns[vn] as Node
			if old != null and is_instance_valid(old):
				old.queue_free()
			_lawns.erase(vn)
	if not _bound:
		return
	for vn in want:
		if _lawns.has(vn):
			var cur := _lawns[vn] as Node
			if cur != null and is_instance_valid(cur) and str(cur.get_meta("rid", "")) == str((want[vn] as Dictionary)["id"]):
				continue
			if cur != null and is_instance_valid(cur):
				cur.queue_free()
			_lawns.erase(vn)
		var house := int(RD.MOW_HOUSES.get(vn, 1))
		var lawn := Mow.new()
		lawn.name = "Lawn_" + str(vn).replace(" ", "_")
		lawn.set_meta("rid", str((want[vn] as Dictionary)["id"]))
		add_child(lawn)
		var yaw: float = Layout.HOUSES[house][1]
		lawn.call("setup", lawn_center(house), yaw, LAWN_SIZE, house * 977 + int(_st["gday"]) * 13)
		var d2: Dictionary = want[vn]
		if str(d2["state"]) == "done":
			lawn.call("restore", range(int(lawn.call("total"))))
		else:
			var cuts: Variant = (_st["cut"] as Dictionary).get(vn, [])
			if typeof(cuts) == TYPE_ARRAY:
				lawn.call("restore", cuts)
		lawn.connect("progress_changed", Callable(self, "_on_mow_progress").bind(str(vn)))
		lawn.connect("finished", Callable(self, "_on_mow_finished").bind(str(vn)))
		_lawns[vn] = lawn


## Gives the mower to the player while a mow request is active.
func _ensure_mower() -> void:
	var pl := _player()
	for r in _st["list"]:
		var d: Dictionary = r
		if str(d["kind"]) != "mow" or str(d["state"]) != "active":
			continue
		var lawn := lawn_for(str(d["villager"]))
		if lawn == null or pl == null:
			continue
		if not bool(lawn.call("is_mowing")):
			lawn.call("start_mowing", pl)
		_hud_show("mow", "Çim biçme", float(d["progress"]), 100.0)
		return


func _stop_mowing_if(vn: String) -> void:
	var lawn := lawn_for(vn)
	if lawn != null:
		lawn.call("stop_mowing")
	if _hud_kind == "mow":
		_hud_hide()


func _on_mow_progress(frac: float, vn: String) -> void:
	var r := request_for_kind(vn, "mow")
	if r.is_empty() or str(r["state"]) != "active":
		return
	r["progress"] = int(round(frac * 100.0))
	_cut_dirty = true
	_hud_show("mow", "Çim biçme", float(r["progress"]), 100.0)


func _on_mow_finished(vn: String) -> void:
	var r := request_for_kind(vn, "mow")
	if r.is_empty() or str(r["state"]) != "active":
		return
	var lawn := lawn_for(vn)
	if lawn != null:
		lawn.call("finish_all")
	_store_cuts()
	_complete(r)


func _store_cuts() -> void:
	var cut: Dictionary = _st["cut"]
	for vn in _lawns:
		var lawn := _lawns[vn] as Node
		if lawn != null and is_instance_valid(lawn):
			cut[vn] = lawn.call("cut_indices")
	_save()


# ================================================================ tag game
func _start_tag(r: Dictionary) -> void:
	var v := villager_node(str(r["villager"]))
	var pl := _player()
	if v == null or pl == null:
		return
	if _tag == null:
		_tag = TagGame.new()
		_tag.name = "TagGame"
		add_child(_tag)
		_tag.connect("tick", Callable(self, "_on_tag_tick"))
		_tag.connect("finished", Callable(self, "_on_tag_finished"))
	if bool(_tag.get("running")):
		return
	_tag_req = str(r["id"])
	_tag.call("start", v, pl, RD.TAG_TIME)
	UI.toast("Ebelemece! %s kaçıyor, yakala!" % str(r["villager"]), Color(1.0, 0.9, 0.5))


func _on_tag_tick(left: float) -> void:
	_hud_show("tag", "Ebelemece", RD.TAG_TIME - left, RD.TAG_TIME, "%d sn" % int(ceil(left)))


func _on_tag_finished(caught: bool) -> void:
	_hud_hide()
	var r := find(_tag_req)
	_tag_req = ""
	if r.is_empty():
		return
	if caught:
		_complete(r)
	else:
		UI.toast("Süre doldu! %s ile konuşup tekrar dene." % str(r["villager"]), Color(1.0, 0.8, 0.5))


func is_tag_running() -> bool:
	return _tag != null and bool(_tag.get("running"))


# ================================================================ small activity HUD (mow % / tag timer)
func _ensure_hud() -> void:
	if _hud != null:
		return
	_hud = CanvasLayer.new()
	_hud.layer = 8
	add_child(_hud)
	var pc := PanelContainer.new()
	pc.anchor_left = 0.5
	pc.anchor_right = 0.5
	pc.offset_left = -230.0
	pc.offset_right = 230.0
	pc.anchor_top = 1.0
	pc.anchor_bottom = 1.0
	pc.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pc.offset_bottom = -64.0
	pc.add_theme_stylebox_override("panel", UI.make_style(Color(0.99, 0.96, 0.88, 0.95), 26, UI.COL_ORANGE, 4, 16, 8, 8))
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	pc.add_child(vb)
	_hud_title = UI.make_label("", 26, UI.COL_INK, true)
	_hud_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_hud_title)
	_hud_bar = UI.make_progress_bar(0.0, 100.0, UI.COL_GREEN, 22)
	_hud_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_hud_bar)
	_hud.visible = false


func _hud_show(kind: String, title: String, value: float, max_value: float, suffix: String = "") -> void:
	_ensure_hud()
	_hud_kind = kind
	_hud.visible = true
	_hud_bar.max_value = max_value
	_hud_bar.value = clampf(value, 0.0, max_value)
	if suffix == "":
		suffix = "%%%d" % int(round(value / max_value * 100.0))
	_hud_title.text = "%s  %s" % [title, suffix]


func _hud_hide() -> void:
	_hud_kind = ""
	if _hud != null:
		_hud.visible = false


func hud_text() -> String:
	return _hud_title.text if _hud != null and _hud.visible else ""


# ================================================================ guide / tracking
func track(id: String) -> void:
	_st["tracked"] = "" if str(_st["tracked"]) == id else id
	_save()


func untrack() -> void:
	if str(_st["tracked"]) != "":
		_st["tracked"] = ""
		_save()


func tracked_id() -> String:
	return "" if _tracked_gone() else str(_st["tracked"])


## Quest-shaped dict for the guide while a request is tracked ({} otherwise).
func get_guide_quest() -> Dictionary:
	var tid := tracked_id()
	if tid == "":
		return {}
	var r := find(tid)
	return {"id": "req_" + tid, "title": RD.title(r), "desc": RD.desc(r), "event": "request_target", "count": 1,
		"coins": int(r["coins"]), "icon": RD.icon(r), "villager": str(r["villager"])}


## World position of the nearest villager with an open request (guide for the main quest).
func nearest_request_pos(from: Vector3) -> Dictionary:
	var best := INF
	var pos := Vector3.ZERO
	var found := false
	for r in _st["list"]:
		var d: Dictionary = r
		if str(d["state"]) == "done":
			continue
		var v := villager_node(str(d["villager"]))
		if v == null:
			continue
		var dist := Vector2(v.global_position.x - from.x, v.global_position.z - from.z).length()
		if dist < best:
			best = dist
			pos = v.global_position
			found = true
	return {"pos": pos, "ok": found}


# ================================================================ panel (İstekler tab)
func build_panel() -> Control:
	return ReqPanel.build(self)
