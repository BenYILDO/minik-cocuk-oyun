extends Node
## Main story quest chain + 3 daily quests + daily login reward / loyalty stars.
## State: GameState data "quests" (main chain, daily quests) and "daily" (login streak, stars).
## Group "quest_manager"; HUD calls open_quests_panel(), open_daily_panel(), get_tracker().

const QD := preload("res://scripts/features/quests/quest_data.gd")
const Icons := preload("res://scripts/core/icons.gd")
const GuideDraw := preload("res://scripts/features/guide/guide_draw.gd")
const HarborData := preload("res://scripts/features/harbor/harbor_data.gd")
## boat part -> pieces needed for the Sandal (HIKAYE 2.4); "boat_parts" counts finished parts
const BOAT_PARTS := {"wood": 6, "rope": 1, "nails": 1, "oar": 2, "paint": 1}

signal quests_changed

var _q: Dictionary = {}
var _d: Dictionary = {}
var _panel_mode: String = ""
var _tab: String = "quests"            # "quests" | "requests" (tabs of the Görevler panel)
var _new_day_login: bool = false


var festival := preload("res://scripts/features/festival/festival.gd").new()


func _ready() -> void:
	add_to_group("quest_manager")
	_load_state()
	add_child(festival)
	GameState.game_event.connect(_on_event)
	UI.panel_closed.connect(func() -> void: _panel_mode = "")
	var rm := _requests()
	if rm != null and rm.has_signal("requests_changed"):
		rm.connect("requests_changed", _on_requests_changed)
	_check_main_state_complete()
	_save()
	if _new_day_login and not _daily_claimed_today():
		get_tree().create_timer(1.5).timeout.connect(_auto_open_daily)


# ================================================================ state
func _today() -> String:
	return GameState.today_key()


func _load_state() -> void:
	var q: Variant = GameState.get_data("quests", {})
	_q = q if typeof(q) == TYPE_DICTIONARY else {}
	_q["main_index"] = int(_q.get("main_index", 0))
	_q["main_progress"] = int(_q.get("main_progress", 0))
	if typeof(_q.get("completed")) != TYPE_ARRAY:
		_q["completed"] = []
	if typeof(_q.get("side_done")) != TYPE_ARRAY:
		_q["side_done"] = []
	_migrate_chain()
	# Quests inserted into the chain after a save was made: point main_index at the first quest
	# not yet completed (old saves would otherwise skip / repeat quests as the indices shift).
	if not (_q["completed"] as Array).is_empty():
		for i in QD.MAIN.size():
			if not (_q["completed"] as Array).has(QD.MAIN[i]["id"]):
				if i != int(_q["main_index"]):
					_q["main_index"] = i
					_q["main_progress"] = 0
				break
	# Only explicit lifetime goals retain progress before activation.
	if typeof(_q.get("totals")) != TYPE_DICTIONARY:
		_q["totals"] = {}
	var active := QD.get_main(int(_q["main_index"]))
	if active.get("total", false):
		var key := str(active["id"])
		_q["totals"][key] = maxi(int(_q["totals"].get(key, 0)), int(_q["main_progress"]))
	var today := _today()
	if str(_q.get("day", "")) != today or typeof(_q.get("daily_ids")) != TYPE_ARRAY:
		_q["day"] = today
		_q["daily_ids"] = QD.pick_daily(today)
		_q["daily_progress"] = {}
		_q["daily_claimed"] = {}
	# a daily saved earlier today may ask for a crop that is still locked: swap it for an available one
	var ids: Array = _q["daily_ids"]
	for i in ids.size():
		var dq0 := QD.get_daily(str(ids[i]))
		if not dq0.is_empty() and not QD.is_available(dq0):
			for cand in QD.DAILY_POOL:
				if QD.is_available(cand) and not ids.has(cand["id"]):
					ids[i] = cand["id"]
					break
	if typeof(_q.get("daily_progress")) != TYPE_DICTIONARY:
		_q["daily_progress"] = {}
	if typeof(_q.get("daily_claimed")) != TYPE_DICTIONARY:
		_q["daily_claimed"] = {}

	var d: Variant = GameState.get_data("daily", {})
	_d = d if typeof(d) == TYPE_DICTIONARY else {}
	_d["streak"] = int(_d.get("streak", 0))
	_d["stars"] = int(_d.get("stars", 0))
	_d["last_login"] = str(_d.get("last_login", ""))
	_d["claimed_date"] = str(_d.get("claimed_date", ""))
	if typeof(_d.get("milestones")) != TYPE_ARRAY:
		_d["milestones"] = []
	if _d["last_login"] != today:
		_d["consecutive"] = int(_d.get("consecutive",1)) + 1 if _d["last_login"] == _yesterday_key(today) else 1
		# a missed day does not reset the calendar (no streak punishment, MAGAZA_AKISI): next day, next tile
		_d["streak"] = maxi(int(_d["streak"]), 0) + 1
		_d["stars"] += 1
		_d["last_login"] = today
		_new_day_login = true
	elif _d["streak"] < 1:
		_d["streak"] = 1


func _save() -> void:
	GameState.set_data("quests", _q)
	GameState.set_data("daily", _d)
	quests_changed.emit()


func _yesterday_key(today: String) -> String:
	var parts := today.split("-")
	if parts.size() != 3:
		return ""
	var noon := Time.get_unix_time_from_datetime_dict({
		"year": int(parts[0]), "month": int(parts[1]), "day": int(parts[2]), "hour": 12, "minute": 0, "second": 0})
	var y := Time.get_datetime_dict_from_unix_time(int(noon) - 86400)
	return "%04d-%02d-%02d" % [y.year, y.month, y.day]


# ================================================================ events
func _on_event(ev: String, p: Dictionary) -> void:
	if ev == "tutorial_done" and not p.get("skipped", false) and not p.get("replay", false) and not GameState.get_flag("first_harvest_route"):
		GameState.set_flag("first_harvest_route", true)
		# The guided crop replaces the introductory drills. No duplicate payouts on replay.
		var market := QD.main_index_of("m_sell")
		if int(_q["main_index"]) < market:
			for i in market:
				var id: String = QD.MAIN[i]["id"]
				if not _q["completed"].has(id):
					_q["completed"].append(id)
			_q["main_index"] = market
			_q["main_progress"] = 0
			_save()
			_refresh_panel()
	if ev == "quest_complete" or ev == "daily_reward":
		return
	# Rolled over midnight while playing.
	if str(_q.get("day", "")) != _today():
		_q["day"] = _today()
		_q["daily_ids"] = QD.pick_daily(_today())
		_q["daily_progress"] = {}
		_q["daily_claimed"] = {}
		_save()
	var changed := false
	for goal in QD.MAIN:
		if goal.get("total", false) and not _q["completed"].has(goal["id"]) and QD.matches(goal, ev, p):
			var key := str(goal["id"])
			_q["totals"][key] = mini(int(goal["count"]), int(_q["totals"].get(key, 0)) + maxi(0, QD.amount(goal, p)))
			changed = true
	var mq := QD.get_main(int(_q["main_index"]))
	if mq.get("total", false):
		_sync_total(mq)
		if int(_q["main_progress"]) >= int(mq["count"]):
			_complete_main(true)
	elif not mq.is_empty() and QD.matches(mq, ev, p) and not _state_only(mq):
		var a := QD.amount(mq, p)
		if a > 0:
			_q["main_progress"] = int(_q["main_progress"]) + a
			changed = true
			if int(_q["main_progress"]) >= int(mq["count"]):
				_complete_main(true)
	var prog: Dictionary = _q["daily_progress"]
	var claimed: Dictionary = _q["daily_claimed"]
	for id in _q["daily_ids"]:
		var dq := QD.get_daily(str(id))
		if dq.is_empty() or not QD.matches(dq, ev, p):
			continue
		var have := int(prog.get(id, 0))
		if have >= int(dq["count"]):
			continue
		var a2 := QD.amount(dq, p)
		if a2 <= 0:
			continue
		have = mini(have + a2, int(dq["count"]))
		prog[id] = have
		changed = true
		if have >= int(dq["count"]) and not bool(claimed.get(id, false)):
			UI.toast("Günlük görev tamam: %s  (Görevler'den ödülünü al)" % dq["title"], Color(0.6, 1.0, 0.7))
	_check_side(ev, p)
	if changed:
		_save()
		_refresh_panel()
	# state-backed quests (album size, harbor level, boat state ...) can be satisfied by any event
	var cur := QD.get_main(int(_q["main_index"]))
	if not cur.is_empty() and (cur.has("st") or cur.has("state") or cur.has("total")):
		_check_main_state_complete()


func _complete_main(celebrate: bool) -> void:
	var idx := int(_q["main_index"])
	var mq := QD.get_main(idx)
	if mq.is_empty():
		return
	var done: Array = _q["completed"]
	if done.has(mq["id"]):
		return
	done.append(mq["id"])
	var ni := idx + 1
	while ni < QD.MAIN.size() and done.has(QD.MAIN[ni]["id"]):   # quests inserted before an old save's progress
		ni += 1
	_q["main_index"] = ni
	_q["main_progress"] = 0
	_save()
	var coins := GameState.island_earn(int(mq.get("coins", 0)))
	if coins > 0:
		GameState.add_coins(coins, "quest")
	var rewards := "+%d altın" % coins
	if mq.has("item"):
		var it: Dictionary = mq["item"]
		GameState.add_item(str(it["id"]), int(it.get("n", 1)))
		rewards += ", " + QD.item_name(str(it["id"]))
	GameState.emit_event("quest_complete", {"id": mq["id"]})
	var lesson := get_tree().get_first_node_in_group("tutorial")
	if lesson != null and lesson.call("is_active"):
		return
	if not celebrate:
		UI.toast("Görev tamam: %s  %s" % [mq["title"], rewards], Color(1.0, 0.9, 0.3))
	else:
		UI.celebrate("Görev Tamamlandı!", "%s  (%s)" % [mq["title"], rewards])
	var nxt := QD.get_main(ni)
	if not nxt.is_empty():
		var t := get_tree().create_timer(2.8)
		t.timeout.connect(func() -> void:
			var cur := QD.get_main(int(_q["main_index"]))
			if not cur.is_empty():
				UI.toast("Yeni görev: " + str(cur["title"]), Color(0.6, 0.9, 1.0)))
		_check_main_state_complete()
	else:
		UI.toast("Tüm ana görevleri bitirdin! Harikasın!", Color(1.0, 0.9, 0.3))
	_refresh_panel()


## Old saves: quests whose goal is already reached (house level etc.) complete silently.
func _sync_total(goal: Dictionary) -> void:
	if goal.get("total", false):
		_q["main_progress"] = int(_q.get("totals", {}).get(goal["id"], 0))


func _check_main_state_complete() -> void:
	var guard := 0
	while guard < 30:
		guard += 1
		var mq := QD.get_main(int(_q["main_index"]))
		_sync_total(mq)
		if mq.is_empty() or not is_state_done(mq):
			return
		_complete_main(false)


## Quest goal already reached in the save (house level, boat state, album size ...)?
func is_state_done(q: Dictionary) -> bool:
	if q.get("total", false):
		return int(_q.get("totals", {}).get(q["id"], 0)) >= int(q["count"])
	if q.has("state"):
		var st: Array = q["state"]
		if GameState.get_level(str(st[0])) >= int(st[1]):
			return true
	if q.has("st"):
		var st2: Array = q["st"]
		if state_value(str(st2[0])) >= int(st2[1]):
			return true
	return false


## "st_only" quests count only the saved state once the owning package writes it (e.g. boat_part fires per
## piece: 6 wood pieces must not finish "5 parts"); without that state the events still count.
func _state_only(q: Dictionary) -> bool:
	if not bool(q.get("st_only", false)):
		return false
	return typeof(_boat().get("parts")) == TYPE_DICTIONARY


func _boat() -> Dictionary:
	var b: Variant = GameState.get_data("boat", {})
	return b if typeof(b) == TYPE_DICTIONARY else {}


## Numeric state behind "st" quests (other packages write these keys; missing = 0).
func state_value(key: String) -> int:
	var b := _boat()
	var lvl := int(b.get("level", 0))
	match key:
		"has_dog":
			var dog: Variant = GameState.get_data("dog", {})
			return 1 if dog is Dictionary and dog.get("owned", false) else 0
		"boathouse":
			return 1 if bool(b.get("boathouse", false)) or bool(b.get("built", false)) or lvl >= 1 else 0
		"boat_parts":
			if bool(b.get("built", false)) or lvl >= 1:
				return BOAT_PARTS.size()
			var parts: Variant = b.get("parts", {})
			var n := 0
			if typeof(parts) == TYPE_DICTIONARY:
				for k in BOAT_PARTS:
					if int((parts as Dictionary).get(k, 0)) >= int(BOAT_PARTS[k]):
						n += 1
			return n
		"boat_built":
			return 1 if bool(b.get("built", false)) or lvl >= 1 else 0
		"boat_hitched":
			return 1 if bool(b.get("on_trailer", false)) or bool(b.get("launched", false)) or lvl >= 2 else 0
		"boat_launched":
			return 1 if bool(b.get("launched", false)) or GameState.get_flag("boat_launched") or lvl >= 2 else 0
		"boat_rowed":
			return 1 if b.get("rowed", false) or lvl >= 2 else 0
		"rod_level":
			return int(GameState.get_data("harbor", {}).get("rod", 1))
		"boat_level":
			return lvl
		"sail_cloth":
			return 1 if bool(b.get("sail_cloth", false)) or GameState.get_count("sail_cloth") > 0 or lvl >= 2 else 0
		"harbor_level":
			var h: Variant = GameState.get_data("harbor", {})
			if typeof(h) != TYPE_DICTIONARY:
				return 0
			return HarborData.level_for_stars(int((h as Dictionary).get("stars", 0)))
		"album":
			var h2: Variant = GameState.get_data("harbor", {})
			if typeof(h2) != TYPE_DICTIONARY or typeof((h2 as Dictionary).get("album")) != TYPE_DICTIONARY:
				return 0
			return ((h2 as Dictionary)["album"] as Dictionary).size()
		"north_key", "north_directions", "lighthouse_lit", "lighthouse3_lit", "boat_launched_flag":
			return 1 if GameState.get_flag(key) else 0
	return GameState.get_level(key)


## Old saves: a player who already reached Ada 2 (or Ada 3) counts the earlier chain as done, so the
## new boat chain never sends them back to Ada 1. Quests are only ever added to "completed".
func _migrate_chain() -> void:
	var done: Array = _q["completed"]
	var maps: Variant = GameState.get_data("unlocked_maps", [])
	var unlocked: Array = maps if typeof(maps) == TYPE_ARRAY else []
	var cur_map := str(GameState.get_data("current_map", "island"))
	var reached2 := unlocked.has("autumn") or cur_map != "island" or done.has(QD.ISLAND1_LAST) \
			or int(_boat().get("level", 0)) >= 2
	var visited2 := cur_map != "island" or done.has(QD.ISLAND1_LAST) or typeof(GameState.get_data("harbor", null)) == TYPE_DICTIONARY \
			or done.has("m_barn")
	var reached3 := unlocked.has("winter") or cur_map == "winter" or done.has(QD.ISLAND2_LAST)
	var cut := -1
	if reached3:
		cut = QD.main_index_of(QD.ISLAND2_LAST) + (1 if (cur_map == "winter" or done.has(QD.ISLAND2_LAST)) else 0)
	elif reached2:
		cut = QD.main_index_of(QD.ISLAND1_LAST) + (1 if visited2 else 0)
	if cut <= 0:
		return
	var added := false
	for i in mini(cut, QD.MAIN.size()):
		var qid := str(QD.MAIN[i]["id"])
		if not done.has(qid):
			done.append(qid)
			added = true
	if added and int(_q["main_index"]) < cut:
		_q["main_index"] = cut
		_q["main_progress"] = 0


# ================================================================ optional (side) goals
func _check_side(ev: String, p: Dictionary) -> void:
	var sd: Array = _q["side_done"]
	for q in QD.SIDE:
		var qid := str(q["id"])
		if sd.has(qid) or (_q["completed"] as Array).has(qid):
			continue
		if QD.matches(q, ev, p) or is_state_done(q):
			sd.append(qid)
			var coins := GameState.island_earn(int(q.get("coins", 0)))
			if coins > 0:
				GameState.add_coins(coins, "quest")
			GameState.emit_event("quest_complete", {"id": qid})
			UI.toast("Görev tamam: %s  +%d altın" % [q["title"], coins], Color(1.0, 0.9, 0.3))
			_save()


func is_side_done(id: String) -> bool:
	return (_q["side_done"] as Array).has(id) or (_q["completed"] as Array).has(id)


# ================================================================ villager requests link
func _requests() -> Node:
	return get_tree().get_first_node_in_group("request_manager") if get_tree() != null else null


func _on_requests_changed() -> void:
	quests_changed.emit()
	_refresh_panel()


func has_new_requests() -> bool:
	var rm := _requests()
	return rm != null and rm.has_method("has_attention") and bool(rm.call("has_attention"))


## The player pinned a request for the guide: drop any pinned daily quest.
func on_request_tracked() -> void:
	_q["guide_id"] = ""
	_save()


# ================================================================ tracker (HUD)
func get_tracker() -> Dictionary:
	var rm := _requests()
	if rm != null:
		var side: Dictionary = rm.call("get_guide_quest")
		if not side.is_empty():
			return side
	var mq := QD.get_main(int(_q.get("main_index", 0)))
	if mq.is_empty():
		return {"title": "Tüm görevler tamam!", "desc": "", "progress": 1, "target": 1, "done": true, "icon": "trophy"}
	return {"id": mq["id"], "title": mq["title"], "desc": mq["desc"], "progress": main_progress_shown(),
		"target": int(mq["count"]), "done": false, "icon": Icons.resolve_quest(mq), "event": str(mq.get("event", ""))}


## Main quest progress for the UI: state-backed quests (album 7/12, parts 3/5) show the real state.
func main_progress_shown() -> int:
	var mq := QD.get_main(int(_q.get("main_index", 0)))
	var pr := int(_q.get("main_progress", 0))
	if not mq.is_empty() and mq.has("st") and int((mq["st"] as Array)[1]) == int(mq["count"]):
		pr = maxi(pr, state_value(str((mq["st"] as Array)[0])))
	return pr


func main_quest() -> Dictionary:
	return QD.get_main(int(_q.get("main_index", 0)))


func is_completed(id: String) -> bool:
	return (_q["completed"] as Array).has(id)


# ================================================================ guide target
## Quest the guide should lead to: the pinned daily quest (if still open) else the main quest.
## Returns a QD quest dict ({} when everything is done).
func get_guide_quest() -> Dictionary:
	var gid := str(_q.get("guide_id", ""))
	if gid != "":
		var dq := QD.get_daily(gid)
		if not dq.is_empty() and _q["daily_ids"].has(gid) and int(_q["daily_progress"].get(gid, 0)) < int(dq["count"]):
			return dq
	return QD.get_main(int(_q.get("main_index", 0)))


func get_guide_quest_id() -> String:
	var rm := _requests()
	if rm != null and str(rm.call("tracked_id")) != "":
		return ""
	var q := get_guide_quest()
	return str(q.get("id", ""))


## Pin a daily quest (id) for the guide; "" or a main quest id goes back to the main quest.
func set_guide_quest(id: String) -> void:
	var rm := _requests()
	if rm != null:
		rm.call("untrack")
	_q["guide_id"] = "" if id.begins_with("m_") else id
	_save()
	_refresh_panel()


# ================================================================ daily quests
func _claim_daily_quest(id: String) -> void:
	var dq := QD.get_daily(id)
	var claimed: Dictionary = _q["daily_claimed"]
	if dq.is_empty() or bool(claimed.get(id, false)):
		return
	if int(_q["daily_progress"].get(id, 0)) < int(dq["count"]):
		return
	claimed[id] = true
	_save()
	var dcoins := GameState.island_earn(int(dq["coins"]))
	GameState.add_coins(dcoins, "quest")
	GameState.emit_event("quest_complete", {"id": id})
	UI.toast("+%d altın  (%s)" % [dcoins, dq["title"]], Color(1.0, 0.9, 0.3))
	_refresh_panel()


# ================================================================ claimable flags (HUD red dots)
func has_claimable_daily_login() -> bool:
	return not _daily_claimed_today()


func has_claimable_daily_quest() -> bool:
	var prog: Dictionary = _q["daily_progress"]
	var claimed: Dictionary = _q["daily_claimed"]
	for id in _q["daily_ids"]:
		var dq := QD.get_daily(str(id))
		if dq.is_empty():
			continue
		if int(prog.get(id, 0)) >= int(dq["count"]) and not bool(claimed.get(id, false)):
			return true
	return false


# ================================================================ daily login
func _daily_claimed_today() -> bool:
	return str(_d["claimed_date"]) == _today()


func _current_login_day() -> int:
	return ((int(_d["streak"]) - 1) % 7) + 1


func _claim_daily_login(multiplier: int = 1) -> void:
	if _d["last_login"] != _today():
		_load_state()
	if _daily_claimed_today():
		return
	var chain := int(_d.get("consecutive",1))
	var bonus := int({7:3,14:5,30:10}.get((chain-1)%30+1,0))
	if bonus > 0:
		GameState.add_gems(bonus,"streak")
		UI.toast("%d günlük seri  +%d elmas" % [chain,bonus],UI.COL_PURPLE)
	if StoreData.family_pack():
		multiplier = 2
	var day := _current_login_day()
	var coins: int = int(QD.LOGIN_REWARDS[day - 1]) * multiplier
	_d["claimed_date"] = _today()
	_save()
	GameState.add_coins(coins, "daily")
	var msg := "+%d altın" % coins
	if day == 7:
		GameState.add_item(QD.LOGIN_DAY7_ITEM, multiplier)
		msg += " + %d Oyuncak Top" % multiplier
	GameState.emit_event("daily_reward", {"day": day, "coins": coins})
	UI.toast("Günlük ödül: " + msg, Color(1.0, 0.9, 0.3))
	if day == 7:
		UI.celebrate("7. Gün Ödülü!", msg)
	# Loyalty star milestones.
	var got: Array = _d["milestones"]
	for m in QD.STAR_MILESTONES:
		var need := int(m[0])
		if int(_d["stars"]) >= need and not got.has(need):
			got.append(need)
			GameState.add_coins(int(m[1]), "daily")
			UI.toast("Sadakat yıldızı ödülü (%d gün): +%d altın" % [need, int(m[1])], Color(1.0, 0.85, 0.4))
			if day != 7:
				UI.celebrate("%d Gün Sadakat!" % need, "+%d altın" % int(m[1]))
	_save()
	_refresh_panel()


func _auto_open_daily() -> void:
	# first-launch tutorial running: leave the reward in the menu
	var tut := get_tree().get_first_node_in_group("tutorial")
	if tut != null and tut.has_method("is_active") and bool(tut.call("is_active")):
		return
	if not UI.is_panel_open() and not _daily_claimed_today():
		open_daily_panel()


# ================================================================ panels
func _refresh_panel() -> void:
	if _panel_mode == "" or not UI.is_custom_open():
		return
	if _panel_mode == "quests":
		UI.update_custom(_build_quest_panel())
	elif _panel_mode == "daily":
		UI.update_custom(_build_daily_panel())


func open_quests_panel() -> void:
	UI.open_custom("Görevler", _build_quest_panel(), "quest")
	_panel_mode = "quests"


## Opens the Görevler panel on its "İstekler" (villager requests) tab.
func open_requests_panel() -> void:
	_tab = "requests"
	open_quests_panel()


func open_daily_panel() -> void:
	UI.open_custom("Günlük Ödül", _build_daily_panel(), "calendar")
	_panel_mode = "daily"


func _section_title(text: String, icon_name: String = "") -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	if icon_name != "":
		h.add_child(UI.make_icon(icon_name, 40))
	var l := UI.make_label(text, 30, Color(0.72, 0.36, 0.05), true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	return h


## Reward chip: coin icon + amount (+ optional item icon).
func _reward_row(coins: int, item_icon: String = "") -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.add_child(UI.make_price(coins, 28, UI.COL_INK, 36))
	if item_icon != "":
		h.add_child(UI.make_icon(item_icon, 36))
	return h


func _quest_card(q: Dictionary, progress: int, accent: Color, button: Button = null, done: bool = false) -> Control:
	var target := int(q["count"])
	var card := UI.make_card(Color(0.93, 0.99, 0.93) if done else Color(1, 1, 1), accent.darkened(0.05))
	card.custom_minimum_size.y = 150
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(96, 96)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.add_child(UI.make_tile(Icons.resolve_quest(q), 96, accent))
	if done:
		var ck := UI.make_icon("check", 44)
		ck.position = Vector2(58, -8)
		holder.add_child(ck)
	row.add_child(holder)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 4)
	row.add_child(info)
	info.add_child(UI.make_clamped_label(str(q["title"]), 26, UI.COL_INK, 1, true))
	info.add_child(UI.make_clamped_label(str(q["desc"]), 17, UI.COL_MUTED, 2))
	var pr := HBoxContainer.new()
	pr.add_theme_constant_override("separation", 10)
	var bar := UI.make_progress_bar(progress, target, UI.COL_GREEN if done else accent, 24)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pr.add_child(bar)
	pr.add_child(UI.make_chip("", "%d/%d" % [mini(progress, target), target], accent.darkened(0.1), 22, 4))
	info.add_child(pr)
	var item_icon := ""
	if q.has("item"):
		item_icon = Icons.resolve(str(q["item"]["id"]))
	info.add_child(_reward_row(GameState.island_earn(int(q["coins"])), item_icon))
	if button != null:
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(button)
	elif not done:
		row.add_child(_guide_pin(q))
	return card


## "Yol göster" pin: makes the guide lead to this quest.
func _guide_pin(q: Dictionary) -> Control:
	var qid := str(q.get("id", ""))
	var active := get_guide_quest_id() == qid
	var col := UI.COL_ORANGE if active else UI.COL_BLUE
	var b := UI.make_button("", col, Vector2(88, 88), 20)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var d := GuideDraw.new()
	d.set_kind("arrow", Color.WHITE)
	d.outline = col.darkened(0.45)
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	d.offset_left = 22
	d.offset_right = -22
	d.offset_top = 14
	d.offset_bottom = -22
	b.add_child(d)
	b.tooltip_text = "Yol göster"
	b.pressed.connect(func() -> void:
		set_guide_quest(qid)
		var g := get_tree().get_first_node_in_group("guide")
		if g != null and g.has_method("set_on") and not bool(g.call("is_on")):
			g.call("set_on", true)
		var bird := get_tree().get_first_node_in_group("story")
		if bird != null:
			bird.request_flight(true))
	return b


func _tab_button(text: String, icon_name: String, tab: String) -> Button:
	var on := _tab == tab
	var b := UI.make_button(text, UI.COL_ORANGE if on else Color(0.62, 0.6, 0.7), Vector2(260, 72), 28, icon_name)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void:
		if _tab != tab:
			_tab = tab
			_refresh_panel())
	if tab == "requests" and has_new_requests():
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(26, 26)
		dot.size = Vector2(26, 26)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.add_theme_stylebox_override("panel", UI.make_style(UI.COL_RED, 13, Color.WHITE, 3, 0, 0))
		dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		dot.offset_left = -30
		dot.offset_right = -4
		dot.offset_top = 4
		dot.offset_bottom = 30
		b.add_child(dot)
	return b


func _build_quest_panel() -> Control:
	var rm := _requests()
	if rm == null:
		_tab = "quests"
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	if rm != null:
		var tabs := HBoxContainer.new()
		tabs.add_theme_constant_override("separation", 12)
		tabs.add_child(_tab_button("Görevler", "quest", "quests"))
		tabs.add_child(_tab_button("İstekler", "heart", "requests"))
		root.add_child(tabs)
		if _tab == "requests":
			root.add_child(rm.call("build_panel"))
			return root
	root.add_child(_build_quests_tab())
	return root


func _show_route() -> void:
	var story := get_tree().get_first_node_in_group("story")
	if story != null:
		UI.close_panels()
		story.call_deferred("open_map_panel")


func _build_quests_tab() -> Control:
	var vb := VBoxContainer.new()
	festival.homestead.progress_card(vb)
	vb.add_theme_constant_override("separation", 12)
	var story := get_tree().get_first_node_in_group("story")
	if story != null:
		var lit := 0
		for on in story.call("lights").values():
			if on:
				lit += 1
		var unread: Array = story.call("pending")
		var title := "Işık Yolu   •   %d/3 fener   •   Harita ve mektuplar" % lit
		if not unread.is_empty():
			title = "Harita ve mektuplar   •   %d yeni mektup" % unread.size()
		var route := UI.make_button(title, UI.COL_BLUE, Vector2(0, 64), 23, "star")
		route.pressed.connect(_show_route)
		vb.add_child(route)
		var purpose := "Ürünlerini sat, komşularına yardım et ve kayığını yap."
		match str(GameState.get_data("current_map", "island")):
			"autumn": purpose = "Balık tut, limanı büyüt ve kuzeye giden yolu aydınlat."
			"winter": purpose = "Deniz Nine ile son feneri yak, adalar yeniden buluşsun."
		if lit == 3:
			purpose = "Işık Yolu açık! Dilediğin adayı keşfet."
		vb.add_child(UI.make_clamped_label(purpose, 22, UI.COL_INK, 2))
	vb.add_child(_section_title("Ana Görev", "trophy"))
	var mq := QD.get_main(int(_q["main_index"]))
	if mq.is_empty():
		var h := HBoxContainer.new()
		h.add_child(UI.make_icon("trophy", 64))
		h.add_child(UI.make_label("Tüm görevler tamam! Süpersin!", 26, UI.COL_GREEN, true))
		vb.add_child(h)
	else:
		vb.add_child(_quest_card(mq, main_progress_shown(), UI.COL_ORANGE))
	var done_row := HBoxContainer.new()
	done_row.add_theme_constant_override("separation", 8)
	done_row.add_child(UI.make_icon("check", 32))
	done_row.add_child(UI.make_label("%d / %d" % [int(_q["main_index"]), QD.MAIN.size()], 22, UI.COL_MUTED, true))
	vb.add_child(done_row)

	for sq in QD.SIDE:
		if not is_side_done(str(sq["id"])):
			vb.add_child(_section_title("İsteğe bağlı", "star"))
			vb.add_child(_quest_card(sq, 0, UI.COL_BLUE, null, false))
	vb.add_child(_section_title("Günlük Görevler", "calendar"))
	var prog: Dictionary = _q["daily_progress"]
	var claimed: Dictionary = _q["daily_claimed"]
	for id in _q["daily_ids"]:
		var dq := QD.get_daily(str(id))
		if dq.is_empty():
			continue
		var have := int(prog.get(id, 0))
		var cnt := int(dq["count"])
		var btn: Button = null
		var accent := UI.COL_BLUE
		var done := false
		if bool(claimed.get(id, false)):
			btn = UI.make_button("", UI.COL_GREEN, Vector2(110, 80), 26, "check")
			btn.disabled = true
			btn.add_theme_stylebox_override("disabled", UI._btn_style(Color(0.6, 0.82, 0.62), Color(0.4, 0.62, 0.44)))
			accent = UI.COL_GREEN
			done = true
		elif have >= cnt:
			btn = UI.make_button("Al", UI.COL_GREEN, Vector2(130, 80), 28, "gift")
			var sid := str(id)
			btn.pressed.connect(func() -> void: _claim_daily_quest(sid))
			UI.pulse(btn, 0.05, 0.8)
			accent = UI.COL_GOLD
		vb.add_child(_quest_card(dq, have, accent, btn, done))
	var note := HBoxContainer.new()
	note.add_theme_constant_override("separation", 8)
	note.add_child(UI.make_icon("calendar", 28))
	note.add_child(UI.make_label("Her gün yenilenir.", 20, UI.COL_MUTED))
	vb.add_child(note)
	return vb


func _day_tile(day: int, cur: int, claimed_today: bool) -> Control:
	var is_cur := day == cur
	var is_past := day < cur or (is_cur and claimed_today)
	var glow := is_cur and not claimed_today
	var border := UI.COL_GOLD if glow else (UI.COL_GREEN if is_past else Color(0.85, 0.8, 0.7))
	var bg := Color(1, 0.96, 0.75) if glow else (Color(0.88, 0.97, 0.88) if is_past else Color(1, 1, 1))
	var c := UI.make_card(bg, border)
	if glow:
		c.add_theme_stylebox_override("panel", UI.make_style(bg, 22, border, 6, 14, 12, 14))
	c.custom_minimum_size = Vector2(140, 188)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	c.add_child(v)
	var dn := UI.make_label("%d" % day, 24, UI.COL_MUTED, true)
	dn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(dn)
	var ic_c := CenterContainer.new()
	var ic: Control
	if day == 7:
		ic = UI.make_icon("gift", 76, "toy_ball")
	else:
		ic = UI.make_icon("coin", 70)
	if is_past:
		ic.modulate = Color(1, 1, 1, 0.4)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(80, 80)
	holder.add_child(ic)
	if is_past:
		var ck := UI.make_icon("check", 70)
		ck.position = Vector2(5, 5)
		holder.add_child(ck)
	ic_c.add_child(holder)
	v.add_child(ic_c)
	var cr := CenterContainer.new()
	cr.add_child(UI.make_label("+%d" % (int(QD.LOGIN_REWARDS[day - 1]) * (2 if StoreData.family_pack() else 1)), 28, UI.COL_INK, true))
	v.add_child(cr)
	if glow:
		UI.pulse(c, 0.05, 0.9)
	return c


const StoreData := preload("res://scripts/features/store/store_data.gd")
const StoreArt := preload("res://scripts/features/store/store_art.gd")


func _watch_daily(slot: String) -> void:
	var store := get_tree().get_first_node_in_group("store_feature")
	if store == null:
		return
	store.watch_ad(slot, func(_earned: bool) -> void:
		if not UI.is_panel_open():
			open_daily_panel()
		else:
			_refresh_panel())


func _daily_gift(slot: String, title: String, color: Color) -> Control:
	var left := StoreData.ads_left(slot)
	var card := UI.make_card(Color(0.96, 1, 0.95) if left == 0 else Color.WHITE, color)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	row.add_child(StoreArt.make("gems_2", 62) if slot == "gem_well" else UI.make_icon("coin", 62))
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	details.add_child(UI.make_label(title, 28, UI.COL_INK, true))
	var count := "Bugün kalan: %d / %d" % [left, StoreData.AD_LIMITS[slot]]
	details.add_child(UI.make_label(count if left > 0 else "Yarın yenilenir", 22, UI.COL_MUTED))
	var button := UI.make_button("Reklam izle" if left > 0 else "Alındı", color, Vector2(235, 74), 26)
	button.name = slot
	button.disabled = left == 0
	button.pressed.connect(_watch_daily.bind(slot))
	row.add_child(button)
	return card


func _build_daily_panel() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	var streak := int(_d["streak"])
	festival.menu(vb)
	festival.label(vb,"Üst üste %d gün   •   7 / 14 / 30. günlerde 3 / 5 / 10 elmas" % int(_d.get("consecutive",1)))
	var cur := _current_login_day()
	var claimed := _daily_claimed_today()
	var sr0 := HBoxContainer.new()
	sr0.add_theme_constant_override("separation", 8)
	sr0.add_child(UI.make_icon("calendar", 44))
	var sl := UI.make_label("%d" % streak, 34, Color(0.72, 0.36, 0.05), true)
	sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sr0.add_child(sl)
	sr0.add_child(UI.make_label("gün", 24, UI.COL_MUTED))
	vb.add_child(sr0)

	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	vb.add_child(flow)
	for day in range(1, 8):
		flow.add_child(_day_tile(day, cur, claimed))

	var claim: Button
	if claimed:
		claim = UI.make_button("Alındı! Yarın gel", UI.COL_GREEN, Vector2(320, 84), 28, "check")
		claim.disabled = true
		claim.add_theme_stylebox_override("disabled", UI._btn_style(Color(0.6, 0.82, 0.62), Color(0.4, 0.62, 0.44)))
	else:
		claim = UI.make_button("Al  +%d" % (int(QD.LOGIN_REWARDS[cur - 1]) * (2 if StoreData.family_pack() else 1)), UI.COL_GREEN, Vector2(320, 88), 34, "gift")
		claim.pressed.connect(_claim_daily_login)
		UI.pulse(claim, 0.04, 0.8)
	claim.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var actions := HFlowContainer.new()
	actions.alignment = FlowContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("h_separation", 18)
	actions.add_theme_constant_override("v_separation", 10)
	vb.add_child(actions)
	actions.add_child(claim)
	var store := get_tree().get_first_node_in_group("store_feature")
	var show_ads := store != null and StoreData.ads_enabled() and bool(store.ad_backend.is_available())
	if show_ads and not claimed and StoreData.ads_left("daily_x2") > 0:
		var amount := int(QD.LOGIN_REWARDS[cur - 1]) * 2
		var double := UI.make_button("Reklam izle • 2×  +%d" % amount, UI.COL_PURPLE, Vector2(355, 88), 27)
		double.name = "daily_x2"
		double.pressed.connect(_watch_daily.bind("daily_x2"))
		actions.add_child(double)
	if show_ads:
		vb.add_child(_section_title("Günlük hediyeler", "gift"))
		vb.add_child(_daily_gift("gem_well", "+%d elmas" % StoreData.AD_GEMS, UI.COL_PURPLE))
		vb.add_child(_daily_gift("coin_pouch", "+%d altın" % StoreData.AD_COINS, UI.COL_BLUE))

	# Loyalty stars
	vb.add_child(_section_title("Yıldızlar", "star"))
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 10)
	sr.add_child(UI.make_icon("star", 48))
	var stl := UI.make_label("%d" % int(_d["stars"]), 34, UI.COL_INK, true)
	stl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sr.add_child(stl)
	var maxm := int(QD.STAR_MILESTONES[QD.STAR_MILESTONES.size() - 1][0])
	var bar := UI.make_progress_bar(int(_d["stars"]), maxm, UI.COL_GOLD, 28)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sr.add_child(bar)
	vb.add_child(sr)
	var mf := HFlowContainer.new()
	mf.add_theme_constant_override("h_separation", 12)
	mf.add_theme_constant_override("v_separation", 8)
	vb.add_child(mf)
	var got: Array = _d["milestones"]
	for m in QD.STAR_MILESTONES:
		var need := int(m[0])
		var reached := int(_d["stars"]) >= need
		var col := UI.COL_GREEN if got.has(need) else (UI.COL_GOLD if reached else Color(0.7, 0.68, 0.75))
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", UI.make_style(col.lightened(0.5), 24, col, 3, 12, 6))
		var hh := HBoxContainer.new()
		hh.add_theme_constant_override("separation", 6)
		hh.add_child(UI.make_icon("star", 34))
		hh.add_child(UI.make_label("%d" % need, 26, UI.COL_INK, true))
		hh.add_child(UI.make_label(">", 24, UI.COL_MUTED))
		hh.add_child(UI.make_icon("coin", 34))
		hh.add_child(UI.make_label("%d" % int(m[1]), 26, UI.COL_INK, true))
		if got.has(need):
			hh.add_child(UI.make_icon("check", 34))
		chip.add_child(hh)
		mf.add_child(chip)
	return vb
