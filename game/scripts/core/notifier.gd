extends CanvasLayer
## Autoload "Notifier": transient in-game notice cards + OS notifications (see docs/NOTIFICATIONS.md).
## Polls the game state ~1 Hz (crops ripe / thirsty, dog needs, unclaimed daily reward, quest hint) and
## schedules away-from-game reminders when the app goes to the background / quits.

signal notice_shown(key: String, text: String)

const Icons := preload("res://scripts/core/icons.gd")
const CropData := preload("res://scripts/features/farm/crop_data.gd")
const QD := preload("res://scripts/features/quests/quest_data.gd")
const LocalNotifications := preload("res://scripts/core/local_notifications.gd")
const Layout := preload("res://scripts/core/layout.gd")

## Placement: a column in the TOP-LEFT corner right under the HUD coin / quest panel (UI.hud_left_rect),
## inside the safe area, far from the right-hand touch buttons. Layer 9: above the HUD (5) and touch
## controls (6), below UI toasts / modal panels (10) - a card never covers or closes a panel. While
## anything blocks the screen (UI.is_blocking) the cards hide and their timers wait.
const MAX_VISIBLE := Layout.UI_MAX_CARDS
const SHOW_TIME := 7.0          # long enough for pre-readers
const POLL_PERIOD := 1.0
const TITLE := "Minik Dünya"
const DOG_COOLDOWN := 180.0
const QUEST_IDLE := 300.0
const DAILY_COOLDOWN := 600.0
const DAILY_GRACE := 45.0          # don't nag right at start (the daily panel auto-opens)
const HUNGRY_BELOW := 40.0
const DOG_OFFLINE_PER_HOUR := 10.0   # mirrors DogFeature.OFFLINE_PER_HOUR
const MAX_SCHEDULED := 4
const MIN_DELAY := 30
const DAILY_HOUR := 10
const PLURALS := {"carrot": "Havuçlar", "tomato": "Domatesler", "corn": "Mısırlar", "strawberry": "Çilekler",
	"pumpkin": "Balkabakları", "watermelon": "Karpuzlar"}

var in_game_enabled: bool = true
var device_enabled: bool = true
var ln = LocalNotifications.new()
var focused: bool = true
## Test hook: seconds added to the internal clock.
var time_shift: float = 0.0

var _stack: VBoxContainer
var _gate: Control                   # parent of _stack: hidden while a panel / overlay owns the screen
var _cards: Array = []
var _last_shown: Dictionary = {}     # key -> clock time
var _ripe_seen: Dictionary = {}      # plot key -> true
var _thirst_seen: Dictionary = {}
var _poll_t: float = 0.0
var _session_t: float = 0.0
var _quest_sig: String = ""
var _quest_idle: float = 0.0
var _cfg_path: String = "user://notify.cfg"
var perm_asked: bool = false         # OS permission prompt already shown once (persisted)
var _first_quest_id: String = ""
var _debug_delay: int = 0            # `-- --notify-test[=secs]`: also schedule a test reminder when backgrounded


func _ready() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	_gate = Control.new()
	_gate.name = "Gate"
	_gate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gate.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_gate)
	_stack = VBoxContainer.new()
	_stack.name = "Stack"
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack.add_theme_constant_override("separation", int(Layout.UI_CARD_GAP))
	_gate.add_child(_stack)
	UI.safe_area_changed.connect(_apply_safe_area)
	if UI.has_signal("hud_rects_changed"):
		UI.hud_rects_changed.connect(_apply_safe_area)
	if UI.has_signal("blocking_changed"):
		UI.blocking_changed.connect(_on_blocking_changed)
	_apply_safe_area()
	_cfg_path = GameState.save_path.get_base_dir().path_join("notify.cfg")
	_load_settings()
	ln.verbose = true
	ln.cancel_all()   # fresh start: anything scheduled earlier is obsolete
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--notify-test"):
			_debug_delay = int(a.get_slice("=", 1)) if "=" in a else 45
			if _debug_delay <= 0:
				_debug_delay = 45
			print("NOTIFY debug test armed: %ds after backgrounding" % _debug_delay)
			ln.request_permission()


# ---------------------------------------------------------------- settings
func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(_cfg_path) == OK:
		in_game_enabled = bool(cf.get_value("notify", "in_game", true))
		device_enabled = bool(cf.get_value("notify", "device", true))
		perm_asked = bool(cf.get_value("notify", "perm_asked", false))


func _save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("notify", "in_game", in_game_enabled)
	cf.set_value("notify", "device", device_enabled)
	cf.set_value("notify", "perm_asked", perm_asked)
	DirAccess.make_dir_recursive_absolute(_cfg_path.get_base_dir())
	cf.save(_cfg_path)


func set_in_game_enabled(on: bool) -> void:
	in_game_enabled = on
	_save_settings()


func set_device_enabled(on: bool) -> void:
	device_enabled = on
	_save_settings()
	if on:
		request_device_permission()
	else:
		ln.cancel_all()


## Ask the OS for notification permission (Android 13+ / iOS). Call from the settings toggle; also
## called automatically at a friendly moment (first quest done / after a while of play).
func request_device_permission() -> void:
	perm_asked = true
	_save_settings()
	ln.request_permission()


## Early in the game we stay quiet; ask once after the first quest moved on, or after ~8 min of play.
func _maybe_ask_permission(quest_id: String) -> void:
	if perm_asked or not device_enabled or not ln.has_plugin():
		return
	if UI.is_panel_open():
		return
	if _first_quest_id == "" and quest_id != "":
		_first_quest_id = quest_id
	var moved := quest_id != "" and _first_quest_id != "" and quest_id != _first_quest_id
	if moved or _session_t >= 480.0:
		request_device_permission()


# ---------------------------------------------------------------- clock / lifecycle
func _clock() -> float:
	return Time.get_ticks_msec() / 1000.0 + time_shift


func _process(delta: float) -> void:
	_session_t += delta
	_quest_idle += delta
	_poll_t += delta
	if _poll_t >= POLL_PERIOD:
		_poll_t = 0.0
		poll()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			focused = false
			schedule_away()
		NOTIFICATION_WM_CLOSE_REQUEST:
			schedule_away()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			focused = true
			ln.cancel_all()


## Compute and hand the away-reminders to the platform backend.
func schedule_away() -> void:
	if not device_enabled:
		return
	ln.cancel_all()
	for e in compute_schedule():
		ln.schedule(str(e["id"]), str(e["title"]), str(e["body"]), int(e["delay"]))
	if _debug_delay > 0:
		ln.schedule("notify_test", TITLE, "Deneme bildirimi: oyun kapalıyken geldi!", _debug_delay)


# ---------------------------------------------------------------- polling
func poll() -> void:
	_poll_crops()
	_poll_dog()
	_poll_daily()
	_poll_quest()


# ---------- crops
## Plot data dicts to look at: live plot nodes if the farm is loaded, else the saved farm data.
## Each entry: {key, crop, w, t}
func _plot_dicts() -> Array:
	var out: Array = []
	var tree := get_tree()
	var live := false
	if tree != null:
		for grp in ["farm_plot", "farm_plot2"]:
			for p in tree.get_nodes_in_group(grp):
				live = true
				if bool(p.get("locked")):
					continue
				var d: Variant = p.get("data")
				if typeof(d) == TYPE_DICTIONARY:
					out.append(_plot_entry("%s:%d" % [grp, int(p.get("index"))], d))
	if live:
		return out
	var key := "farm_autumn" if str(GameState.get_data("current_map", "island")) == "autumn" else "farm"
	var f: Variant = GameState.get_data(key, {})
	if typeof(f) != TYPE_DICTIONARY:
		return out
	var unlocked := int((f as Dictionary).get("unlocked", 6))
	var arr: Array = (f as Dictionary).get("plots", []) if typeof((f as Dictionary).get("plots", [])) == TYPE_ARRAY else []
	for i in arr.size():
		if i < unlocked and typeof(arr[i]) == TYPE_DICTIONARY:
			out.append(_plot_entry("p1:%d" % i, arr[i]))
	if bool((f as Dictionary).get("field2", false)):
		var arr2: Array = (f as Dictionary).get("plots2", []) if typeof((f as Dictionary).get("plots2", [])) == TYPE_ARRAY else []
		for i in arr2.size():
			if typeof(arr2[i]) == TYPE_DICTIONARY:
				out.append(_plot_entry("p2:%d" % i, arr2[i]))
	return out


func _plot_entry(key: String, d: Dictionary) -> Dictionary:
	return {"key": key, "crop": str(d.get("crop", "")), "w": int(d.get("w", 0)), "t": float(d.get("t", 0.0))}


## Same rules as Plot.get_state(), for a plot entry at unix time `now`.
## Returns {state, at}: state "growing"/"ripe"/"needs_water"/"dry"/"empty"; `at` = unix time the
## current phase ends (when ripe / thirsty), 0 if not applicable.
static func plot_phase(e: Dictionary, now: float) -> Dictionary:
	var c := str(e["crop"])
	if c == "" or not CropData.CROPS.has(c):
		return {"state": "empty", "at": 0.0}
	var info: Dictionary = CropData.CROPS[c]
	var w := int(e["w"])
	if w <= 0:
		return {"state": "dry", "at": 0.0}
	var phase := float(info["grow"]) / float(info["waters"])
	var end := float(e["t"]) + phase
	if now >= end:
		return {"state": "ripe" if w >= int(info["waters"]) else "needs_water", "at": end}
	return {"state": "growing", "at": end}


static func plural(crop: String) -> String:
	if PLURALS.has(crop):
		return PLURALS[crop]
	var nm := CropData.crop_name(crop)
	var vowel := ""
	for i in range(nm.length() - 1, -1, -1):
		if "aıouAIOU".contains(nm[i]):
			vowel = "a"
			break
		if "eiöüEİÖÜ".contains(nm[i]):
			vowel = "e"
			break
	return nm + ("lar" if vowel != "e" else "ler")


func _poll_crops() -> void:
	var now := GameState.now()
	var ripe_now: Dictionary = {}
	var thirst_now: Dictionary = {}
	var new_ripe: Array = []
	var new_thirst: Array = []
	for e in _plot_dicts():
		var ph := plot_phase(e, now)
		var k := str(e["key"])
		if ph["state"] == "ripe":
			ripe_now[k] = true
			if not _ripe_seen.has(k):
				new_ripe.append(str(e["crop"]))
		elif ph["state"] == "needs_water":
			thirst_now[k] = true
			if not _thirst_seen.has(k):
				new_thirst.append(str(e["crop"]))
	_ripe_seen = ripe_now
	_thirst_seen = thirst_now
	if not new_ripe.is_empty():
		var s := _crop_text(new_ripe, "hasata hazır!")
		notice("ripe:" + _crop_key(new_ripe), s, _crop_icon(new_ripe, "basket"), 30.0)
	if not new_thirst.is_empty():
		var s2 := _crop_text(new_thirst, "susadı!")
		notice("thirst:" + _crop_key(new_thirst), s2, "water", 60.0)


func _crop_key(crops: Array) -> String:
	var u := _unique(crops)
	return u[0] if u.size() == 1 else "mixed"


func _crop_icon(crops: Array, fallback: String) -> String:
	var u := _unique(crops)
	return u[0] if u.size() == 1 and Icons.has(u[0]) else fallback


func _unique(a: Array) -> Array:
	var out: Array = []
	for x in a:
		if not out.has(x):
			out.append(x)
	return out


func _crop_text(crops: Array, tail: String) -> String:
	var u := _unique(crops)
	if u.size() == 1:
		return "%s %s" % [plural(u[0]), tail]
	return "%d tarla %s" % [crops.size(), tail]


# ---------- dog
func _poll_dog() -> void:
	var d: Variant = GameState.get_data("dog", null)
	if typeof(d) != TYPE_DICTIONARY or not bool((d as Dictionary).get("owned", false)):
		return
	var nm := str((d as Dictionary).get("name", "Köpek"))
	var hungry := float((d as Dictionary).get("hunger", 100.0)) < HUNGRY_BELOW
	var thirsty := float((d as Dictionary).get("thirst", 100.0)) < HUNGRY_BELOW
	if hungry and thirsty:
		notice("dog_needs", "%s acıktı ve susadı! Kapları doldur." % nm, "dog_food", DOG_COOLDOWN)
	elif hungry:
		notice("dog_hungry", "%s acıktı! Mama kabını doldur." % nm, "dog_food", DOG_COOLDOWN)
	elif thirsty:
		notice("dog_thirsty", "%s susadı! Su kabını doldur." % nm, "water", DOG_COOLDOWN)


# ---------- daily reward / loyalty stars
func _poll_daily() -> void:
	if _session_t < DAILY_GRACE:
		return
	var qm := get_tree().get_first_node_in_group("quest_manager") if get_tree() != null else null
	if qm == null or not qm.has_method("has_claimable_daily_login") or not bool(qm.call("has_claimable_daily_login")):
		return
	if UI.is_panel_open():
		return
	var dd: Variant = GameState.get_data("daily", {})
	var star_ready := false
	if typeof(dd) == TYPE_DICTIONARY:
		var got: Array = (dd as Dictionary).get("milestones", []) if typeof((dd as Dictionary).get("milestones", [])) == TYPE_ARRAY else []
		for m in QD.STAR_MILESTONES:
			if int((dd as Dictionary).get("stars", 0)) >= int(m[0]) and not got.has(int(m[0])):
				star_ready = true
	if star_ready:
		notice("loyalty", "Sadakat yıldızı ödülün seni bekliyor!", "star", DAILY_COOLDOWN)
	else:
		notice("daily", "Günlük ödülün seni bekliyor!", "gift", DAILY_COOLDOWN)


# ---------- quest hint
func _poll_quest() -> void:
	var qm := get_tree().get_first_node_in_group("quest_manager") if get_tree() != null else null
	if qm == null or not qm.has_method("get_tracker"):
		return
	var tr: Dictionary = qm.call("get_tracker")
	_maybe_ask_permission(str(tr.get("id", "")))
	if bool(tr.get("done", false)):
		return
	var sig := "%s:%d" % [str(tr.get("id", "")), int(tr.get("progress", 0))]
	if sig != _quest_sig:
		_quest_sig = sig
		_quest_idle = 0.0
		return
	if _quest_idle >= QUEST_IDLE:
		_quest_idle = 0.0
		notice("quest", "Görev ipucu: %s" % str(tr.get("title", "")), str(tr.get("icon", "quest")), QUEST_IDLE)


# ---------------------------------------------------------------- notices
## Show a transient card (and a desktop toast if the window is unfocused). De-duplicated per `key`
## within `cooldown` seconds. Returns true if shown.
func notice(key: String, text: String, icon_name: String = "", cooldown: float = 30.0) -> bool:
	var now := _clock()
	if _last_shown.has(key) and now - float(_last_shown[key]) < cooldown:
		return false
	_last_shown[key] = now
	if not focused and device_enabled:
		ln.show_now(TITLE, text, now)
	if not in_game_enabled:
		return false
	_add_card(text, icon_name)
	notice_shown.emit(key, text)
	return true


func visible_count() -> int:
	return _cards.size()


## Screen rect of the card column (top-left, under the HUD coin / quest panel, inside the safe area).
func card_column_rect() -> Rect2:
	var s: Vector4 = UI.safe_insets
	var hl: Rect2 = UI.hud_left_rect if "hud_left_rect" in UI else Rect2(0, 0, Layout.UI_HUD_LEFT_W, Layout.UI_HUD_LEFT_H)
	var x := maxf(s.x + Layout.UI_MARGIN, hl.position.x)
	var y := maxf(s.y + Layout.UI_MARGIN, hl.end.y + Layout.UI_CARD_GAP)
	return Rect2(x, y, Layout.UI_CARD_W, 0.0)


## Keeps the card column out of the notch / rounded corner and right below the HUD panel.
func _apply_safe_area() -> void:
	if _stack == null:
		return
	var r := card_column_rect()
	_stack.anchor_left = 0.0
	_stack.anchor_right = 0.0
	_stack.offset_left = r.position.x
	_stack.offset_right = r.end.x
	_stack.offset_top = r.position.y


## Modal panel / overlay open: cards hide under it and their countdown waits until it closes.
func _on_blocking_changed(blocked: bool) -> void:
	if _gate != null:
		_gate.visible = not blocked
	for c in _cards:
		if is_instance_valid(c) and c.has_meta("tween"):
			var tw: Tween = c.get_meta("tween")
			if tw != null and tw.is_valid():
				if blocked:
					tw.pause()
				else:
					tw.play()


func blocks_touch(pos: Vector2) -> bool:
	if _gate != null and not _gate.visible:
		return false
	for c in _cards:
		if is_instance_valid(c) and (c as Control).get_global_rect().has_point(pos):
			return true
	return false


func _add_card(text: String, icon_name: String) -> void:
	# same message kind refreshes instead of stacking
	for old in _cards.duplicate():
		if is_instance_valid(old) and str(old.get_meta("icon", "")) == icon_name:
			_dismiss(old, true)
	while _cards.size() >= MAX_VISIBLE:
		_dismiss(_cards[0], true)
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.custom_minimum_size.x = Layout.UI_CARD_W
	card.add_theme_stylebox_override("panel", UI.make_style(Color(0.99, 0.96, 0.88, 0.97), 24, UI.COL_ORANGE, 4, 14, 10, 8))
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)
	if icon_name != "" and Icons.has(icon_name):
		h.add_child(UI.make_icon(icon_name, 48))
	var l := UI.make_label(text, 22, UI.COL_INK, true)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			card.accept_event()
			_dismiss(card, false))
	card.set_meta("icon", icon_name)
	card.modulate.a = 0.0
	_stack.add_child(card)
	_cards.append(card)
	var tw := card.create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.2)
	tw.tween_interval(SHOW_TIME)
	tw.tween_callback(_dismiss.bind(card, false))
	card.set_meta("tween", tw)
	if UI.has_method("is_blocking") and UI.is_blocking():
		tw.pause()   # shown (and counted down) only once the panel / overlay is gone
	Sfx.play("pop")


func _dismiss(card: Control, instant: bool) -> void:
	if not is_instance_valid(card) or not _cards.has(card):
		return
	_cards.erase(card)
	if card.has_meta("tween"):
		var old: Tween = card.get_meta("tween")
		if old != null and old.is_valid():
			old.kill()
	if instant:
		_stack.remove_child(card)
		card.queue_free()
		return
	var tw := card.create_tween()
	tw.tween_property(card, "modulate:a", 0.0, 0.25)
	tw.tween_callback(card.queue_free)


# ---------------------------------------------------------------- away schedule
## Seconds until the next local DAILY_HOUR:00 that is on a later calendar day than now.
static func secs_to_next_daily(sod: int) -> int:
	return 86400 - sod + DAILY_HOUR * 3600


## Future events from the current state. Returns Array of {id, title, body, delay} sorted by delay,
## at most MAX_SCHEDULED. `now` = unix seconds (-1 = real), `sod` = local seconds-of-day (-1 = real).
func compute_schedule(now: float = -1.0, sod: int = -1) -> Array:
	if now < 0.0:
		now = GameState.now()
	if sod < 0:
		var t := Time.get_time_dict_from_system()
		sod = int(t.hour) * 3600 + int(t.minute) * 60 + int(t.second)
	var cand: Array = []   # {prio, id, title, body, delay}
	# crops: earliest "needs attention" moment(s), aggregated into at most 2 notifications
	var events: Array = []   # {at, crop, kind}
	var ripe_now := 0
	for e in _plot_dicts():
		var ph := plot_phase(e, now)
		match str(ph["state"]):
			"growing":
				var info: Dictionary = CropData.CROPS[str(e["crop"])]
				events.append({"at": float(ph["at"]), "crop": str(e["crop"]),
					"kind": "ripe" if int(e["w"]) >= int(info["waters"]) else "thirst"})
			"ripe":
				ripe_now += 1
				events.append({"at": now + 900.0, "crop": str(e["crop"]), "kind": "ripe"})
	events.sort_custom(func(a, b) -> bool: return float(a["at"]) < float(b["at"]))
	if not events.is_empty():
		var first_at := float(events[0]["at"])
		var b1: Array = []
		var b2: Array = []
		for ev in events:
			if float(ev["at"]) <= first_at + 600.0:
				b1.append(ev)
			else:
				b2.append(ev)
		cand.append(_crop_entry(1, "crop_ready", b1, now))
		if not b2.is_empty():
			cand.append(_crop_entry(5, "crop_ready2", b2, now, true))
	# dog
	var d: Variant = GameState.get_data("dog", null)
	if typeof(d) == TYPE_DICTIONARY and bool((d as Dictionary).get("owned", false)):
		var nm := str((d as Dictionary).get("name", "Köpek"))
		var hunger := float((d as Dictionary).get("hunger", 100.0))
		var delay := 3600
		if hunger > HUNGRY_BELOW:
			delay = maxi(600, int((hunger - HUNGRY_BELOW) / DOG_OFFLINE_PER_HOUR * 3600.0))
		cand.append({"prio": 3, "id": "dog_hungry", "title": TITLE, "delay": delay,
			"body": "%s acıktı! Gel de mama verelim." % nm})
	# daily reward: next local day 10:00
	cand.append({"prio": 2, "id": "daily_reward", "title": TITLE, "delay": secs_to_next_daily(sod),
		"body": "Günlük ödülün seni bekliyor!"})
	# miss-you reminders
	cand.append({"prio": 4, "id": "miss_24h", "title": TITLE, "delay": 24 * 3600,
		"body": "Minik Dünya'da seni özledik! Tarlan ve dostların seni bekliyor."})
	cand.append({"prio": 6, "id": "miss_72h", "title": TITLE, "delay": 72 * 3600,
		"body": "Gel oynayalım! Minik Dünya'da yeni maceralar var."})
	cand.sort_custom(func(a, b) -> bool: return int(a["prio"]) < int(b["prio"]))
	var out: Array = []
	for c in cand:
		if out.size() >= MAX_SCHEDULED:
			break
		c["delay"] = maxi(int(c["delay"]), MIN_DELAY)
		out.append(c)
	out.sort_custom(func(a, b) -> bool: return int(a["delay"]) < int(b["delay"]))
	return out


func _crop_entry(prio: int, id: String, batch: Array, now: float, use_last: bool = false) -> Dictionary:
	var crops: Array = []
	var kinds: Array = []
	var at := 0.0
	for ev in batch:
		crops.append(ev["crop"])
		if not kinds.has(ev["kind"]):
			kinds.append(ev["kind"])
		at = maxf(at, float(ev["at"])) if use_last else (float(ev["at"]) if at == 0.0 else minf(at, float(ev["at"])))
	var body := ""
	if kinds.size() > 1:
		body = "Tarlanda yapacak işler var!"
	elif kinds[0] == "ripe":
		body = _crop_text(crops, "hasata hazır!")
	else:
		body = _crop_text(crops, "susadı!")
	return {"prio": prio, "id": id, "title": TITLE, "delay": int(ceil(at - now)), "body": body}
