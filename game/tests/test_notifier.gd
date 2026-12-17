extends SceneTree
## godot --headless --path . --script res://tests/test_notifier.gd -- --profile=test

var fails := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gs := root.get_node("/root/GameState")
	var nf := root.get_node("/root/Notifier")
	var fresh: Node = nf.get_script().new()
	_check("device defaults off, cards on", not fresh.device_enabled and fresh.in_game_enabled)
	fresh.free()
	gs.reset_game()
	nf.in_game_enabled = true
	nf.device_enabled = true
	nf.ln.verbose = false
	var shown: Array = []
	nf.notice_shown.connect(func(k: String, t: String) -> void: shown.append([k, t]))
	var now: float = gs.now()

	# --- crops: tomato (grow 50, waters 1) + carrot (30, 1) in saved farm data (no live plots here)
	gs.set_data("farm", {"unlocked": 6, "plots": [
		{"crop": "tomato", "w": 1, "t": now - 100.0},
		{"crop": "tomato", "w": 1, "t": now - 90.0},
		{"crop": "", "w": 0, "t": 0.0},
		{"crop": "carrot", "w": 1, "t": now - 5.0},
	]})
	nf.poll()
	_check("one aggregated notice for two ripe tomatoes", shown.size() == 1)
	_check("text uses Turkish plural", shown.size() > 0 and shown[0][1] == "Domatesler hasata hazır!")
	_check("card visible", nf.visible_count() == 1)
	nf.poll()
	_check("no repeat for already-seen ripe plots", shown.size() == 1)

	# de-dup within cooldown, but allowed after
	var a: bool = nf.notice("k_dup2", "aaa", "", 30.0)
	var b: bool = nf.notice("k_dup2", "aaa", "", 30.0)
	_check("de-dup: second identical key suppressed", a and not b)
	nf.time_shift += 31.0
	_check("de-dup: allowed after cooldown", nf.notice("k_dup2", "aaa", "", 30.0))
	# max 3 visible
	for i in 6:
		nf.notice("many%d" % i, "n%d" % i, "", 1.0)
	_check("max 3 cards visible", nf.visible_count() <= 3)

	# carrot ripens later + mixed
	var plots: Array = gs.get_data("farm")["plots"]
	plots[3]["t"] = now - 40.0
	plots.append({"crop": "corn", "w": 2, "t": now - 500.0})
	var before := shown.size()
	nf.poll()
	_check("mixed crops -> '2 tarla hasata hazır!'", shown.size() == before + 1 and shown[-1][1] == "2 tarla hasata hazır!")

	# needs water
	plots.append({"crop": "corn", "w": 1, "t": now - 40.0})   # corn waters 2, phase 35 -> thirsty
	before = shown.size()
	nf.poll()
	_check("thirsty plot notice", shown.size() == before + 1 and shown[-1][1] == "Mısırlar susadı!")

	# --- dog
	gs.set_data("dog", {"owned": true, "name": "Pamuk", "hunger": 20.0, "thirst": 100.0})
	before = shown.size()
	nf.poll()
	_check("dog hungry notice uses name", shown.size() == before + 1 and shown[-1][1].begins_with("Pamuk acıktı"))
	nf.poll()
	_check("dog notice not repeated within 3 min", shown.size() == before + 1)
	nf.time_shift += 181.0
	nf.poll()
	_check("dog notice repeats after 3 min", shown.size() == before + 2)

	# --- disabled in-game
	nf.set_in_game_enabled(false)
	before = shown.size()
	_check("disabled: no in-game notice", not nf.notice("off1", "hi", "", 1.0) and shown.size() == before)
	nf.set_in_game_enabled(true)
	var cf := ConfigFile.new()
	_check("settings stored in user:// config, not save", cf.load(nf._cfg_path) == OK and not nf._cfg_path.ends_with("save.json"))

	# --- desktop toast throttle / sanitizing (dry run: no process)
	_check("dry run in headless", nf.ln.dry_run)
	_check("sanitize strips markup", nf.ln.sanitize("Hi <b>'x'</b>; $(rm) Boncuk!") == "Hi bxb rm Boncuk!")
	var script: String = nf.ln.build_toast_script("T", "a'b & <c>")
	_check("toast script has only sanitized text", script.contains(">T<") and script.contains(">ab  c<") and not script.contains("&") and not script.contains("a'b"))
	_check("toast script has no raw angle text", not script.contains("<c>"))
	if nf.ln.platform() == "windows":
		nf.focused = false
		nf.ln.last_toast = {}
		nf.notice("away1", "Uzaktayken", "", 1.0)
		_check("toast shown when unfocused", nf.ln.last_toast.get("body", "") == "Uzaktayken")
		nf.ln.last_toast = {}
		nf.notice("away2", "Hemen tekrar", "", 1.0)
		_check("toast throttled (2 min)", nf.ln.last_toast.is_empty())
		nf.focused = true

	# --- away schedule: simulated quit at 15:00 local (sod 54000)
	gs.set_data("dog", {"owned": true, "name": "Pamuk", "hunger": 70.0, "thirst": 100.0})
	gs.set_data("farm", {"unlocked": 6, "plots": [{"crop": "tomato", "w": 1, "t": now - 25.0}]})   # ripe in 30 s (tomato grows 55 s)
	var sched: Array = nf.compute_schedule(now, 54000)
	var ids: Array = []
	for e in sched:
		ids.append(e["id"])
	print("schedule: ", sched)
	_check("schedule <= 4 entries", sched.size() <= 4 and sched.size() >= 3)
	_check("crop_ready present, ~30 s, text", ids.has("crop_ready") and _by(sched, "crop_ready")["delay"] == 30 \
		and _by(sched, "crop_ready")["body"] == "Domatesler hasata hazır!")
	_check("daily reward next day 10:00 (19 h)", _by(sched, "daily_reward")["delay"] == 19 * 3600)
	_check("24 h reminder", ids.has("miss_24h") and _by(sched, "miss_24h")["delay"] == 86400)
	_check("dog hungry in 3 h", ids.has("dog_hungry") and _by(sched, "dog_hungry")["delay"] == 3 * 3600)
	_check("sorted by delay", _sorted(sched))

	# two crop batches (>10 min apart) -> still <= 4 total
	gs.set_data("farm", {"unlocked": 6, "plots": [{"crop": "tomato", "w": 1, "t": now - 25.0},
		{"crop": "watermelon", "w": 3, "t": now - 1.0}]})
	sched = nf.compute_schedule(now, 54000)
	_check("<=4 with two crop batches", sched.size() == 4)

	# quit -> schedules; resume -> cancel_all
	gs.set_data("farm", {"unlocked": 6, "plots": [{"crop": "tomato", "w": 1, "t": now - 25.0}]})
	nf.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_check("quit schedules reminders", nf.ln.scheduled.has("crop_ready") and nf.ln.scheduled.has("miss_24h"))
	nf.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_check("resume cancels all", nf.ln.scheduled.is_empty())
	nf.set_device_enabled(false)
	nf.device_enabled = true
	nf._load_settings()
	_check("disabled preference survives reload", not nf.device_enabled)
	nf.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check("device disabled: nothing scheduled", nf.ln.scheduled.is_empty())
	nf.set_device_enabled(true)

	print("RESULT: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(1 if fails > 0 else 0)


func _by(arr: Array, id: String) -> Dictionary:
	for e in arr:
		if e["id"] == id:
			return e
	return {"delay": -1, "body": ""}


func _sorted(arr: Array) -> bool:
	for i in range(1, arr.size()):
		if int(arr[i]["delay"]) < int(arr[i - 1]["delay"]):
			return false
	return true
