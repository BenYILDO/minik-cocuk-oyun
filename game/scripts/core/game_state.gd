extends Node
## Autoload "GameState": single source of truth for economy, progress and save data.
## Every feature stores its persistent state in `data` (via get_data/set_data) so one
## JSON save covers everything. See docs/CONTRACT.md.

signal coins_changed(coins: int)
## Diamonds (premium currency; see docs/MAGAZA_AKISI.md). Profile-level: they travel to every island.
signal gems_changed(gems: int)
signal inventory_changed(item_id: String, count: int)
signal data_changed(key: String, value: Variant)
## Generic gameplay event bus. Quests, achievements and tutorials listen to this.
signal game_event(event_name: String, payload: Dictionary)
## Player-facing interaction prompt (empty string = hide).
signal interaction_prompt_changed(text: String)
## On-screen button size multiplier changed (settings: Küçük 0.8 / Orta 1.0 / Büyük 1.25). Saved in data["settings"]["button_scale"].
signal button_scale_changed(scale: float)

const SaveStoreLocal := preload("res://scripts/core/local_json_store.gd")
const BoatData := preload("res://scripts/features/boat/boat_data.gd")
const REAL_SAVE_PATH := "user://save.json"
const SAVE_VERSION := 2
const AUTOSAVE_INTERVAL := 20.0
const START_COINS := 50
## ECONOMY TUNING (single place): everything the player EARNS while on island 1 ("Ana Ada") is
## multiplied by this: crop/product sales, main + daily quest rewards, the sleep bonus.
## Island 2 and real-time rewards (daily login, loyalty stars) are not affected. Lower = slower.
const ISLAND1_EARN_MULT := 0.75

var coins: int = START_COINS
var gems: int = 0
var inventory: Dictionary = {}   # item_id -> int
var data: Dictionary = {}        # feature_key -> any JSON-safe value
var joystick: Node = null        # set by touch UI (KidJoystick, has `output: Vector2`)

## Active save file. Real game = user://save.json; tests/profiles = user://profiles/<name>/save.json
var save_path: String = REAL_SAVE_PATH
var profile: String = ""          # "" = real player save
var is_test_run: bool = false     # started with --script (headless tests / shot scripts)
var _store = null

var _autosave_t: float = 0.0
var _dirty: bool = false


func _ready() -> void:
	if "--touch-test" in OS.get_cmdline_user_args():
		OS.set_environment("MINIK_TOUCH", "1")
		Input.emulate_touch_from_mouse = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_resolve_profile()
	_store = SaveStoreLocal.new(save_path)
	# Test runs always start from a fresh state; real game loads the player's save.
	if not is_test_run:
		load_game()


func _process(delta: float) -> void:
	_autosave_t += delta
	if _autosave_t >= AUTOSAVE_INTERVAL:
		_autosave_t = 0.0
		if _dirty:
			save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		save_game()


# ---------------------------------------------------------------- coins
## Gold amount `n` as it is actually earned right now (island-1 multiplier; at least 1 for n > 0).
## Use for the shown AND the paid amount, so UI text and balance agree.
func island_earn(n: int) -> int:
	if n <= 0 or str(data.get("current_map", "island")) != "island":
		return n
	return maxi(1, roundi(float(n) * ISLAND1_EARN_MULT))


func add_coins(amount: int, reason: String = "") -> void:
	if amount == 0:
		return
	coins = max(0, coins + amount)
	_dirty = true
	coins_changed.emit(coins)
	if amount > 0:
		emit_event("coins_earned", {"amount": amount, "reason": reason})


func can_afford(amount: int) -> bool:
	return coins >= amount


## Returns false (and changes nothing) if the player cannot afford it.
func spend_coins(amount: int, reason: String = "") -> bool:
	if amount < 0 or coins < amount:
		if amount > 0:
			emit_event("not_enough_coins", {"amount": amount, "reason": reason})
		return false
	coins -= amount
	_dirty = true
	coins_changed.emit(coins)
	emit_event("coins_spent", {"amount": amount, "reason": reason})
	return true


# ---------------------------------------------------------------- gems (diamonds)
func add_gems(amount: int, reason: String = "") -> void:
	if amount <= 0:
		return
	gems += amount
	_dirty = true
	gems_changed.emit(gems)
	emit_event("gems_earned", {"amount": amount, "reason": reason})


func can_afford_gems(amount: int) -> bool:
	return gems >= amount


## Returns false (and changes nothing) if the player cannot afford it.
func spend_gems(amount: int, reason: String = "") -> bool:
	if amount < 0 or gems < amount:
		return false
	gems -= amount
	_dirty = true
	gems_changed.emit(gems)
	emit_event("gems_spent", {"amount": amount, "item": reason})
	return true


# ---------------------------------------------------------------- inventory
func get_count(item_id: String) -> int:
	return int(inventory.get(item_id, 0))


func add_item(item_id: String, count: int = 1) -> void:
	var n := get_count(item_id) + count
	if n <= 0:
		inventory.erase(item_id)
		n = 0
	else:
		inventory[item_id] = n
	_dirty = true
	inventory_changed.emit(item_id, n)


## Returns false (and changes nothing) if there are not enough items.
func remove_item(item_id: String, count: int = 1) -> bool:
	if get_count(item_id) < count:
		return false
	add_item(item_id, -count)
	return true


# ---------------------------------------------------------------- generic data
func get_data(key: String, default: Variant = null) -> Variant:
	return data.get(key, default)


func set_data(key: String, value: Variant) -> void:
	data[key] = value
	_dirty = true
	data_changed.emit(key, value)


## Button size multiplier (default 1.0 = "Orta"). Read from data["settings"]["button_scale"].
func get_button_scale() -> float:
	var st: Variant = data.get("settings", {})
	if st is Dictionary:
		return clampf(float((st as Dictionary).get("button_scale", 1.0)), 0.5, 2.0)
	return 1.0


func set_button_scale(v: float) -> void:
	var st: Dictionary = data.get("settings", {}) if data.get("settings", {}) is Dictionary else {}
	st["button_scale"] = v
	set_data("settings", st)
	button_scale_changed.emit(v)


func get_flag(flag: String) -> bool:
	var flags: Dictionary = data.get("flags", {})
	return bool(flags.get(flag, false))


func set_flag(flag: String, on: bool = true) -> void:
	var flags: Dictionary = data.get("flags", {})
	flags[flag] = on
	set_data("flags", flags)


## Convenience for numeric levels: house_level, car_level, doghouse_level ...
func get_level(key: String) -> int:
	return int(data.get(key, 0))


func set_level(key: String, level: int) -> void:
	set_data(key, level)


# ---------------------------------------------------------------- events
func emit_event(event_name: String, payload: Dictionary = {}) -> void:
	game_event.emit(event_name, payload)


func set_interaction_prompt(text: String) -> void:
	interaction_prompt_changed.emit(text)


# ---------------------------------------------------------------- helpers
## Combined keyboard + on-screen joystick move vector (x = right, y = back), -1..1.
func get_move_input() -> Vector2:
	var kb := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var js := Vector2.ZERO
	if joystick != null and is_instance_valid(joystick):
		js = joystick.get("output") as Vector2
	return js if js.length() > kb.length() else kb


func get_player() -> CharacterBody3D:
	return get_tree().get_first_node_in_group("player") as CharacterBody3D


func get_world() -> Node:
	return get_tree().get_first_node_in_group("world")


## Terrain height at (x, z) of the current world, 0 if unknown.
func ground_y(x: float, z: float) -> float:
	var w := get_world()
	if w != null and w.has_method("get_height_at"):
		return float(w.call("get_height_at", x, z))
	return 0.0


## Current unix time in seconds (for crop growth, daily rewards, pet needs).
func now() -> float:
	return Time.get_unix_time_from_system()


func today_key() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]


# ---------------------------------------------------------------- save / load
## Picks the save file. Priority: `-- --profile=x` user arg, env MINIK_SAVE_PROFILE,
## else "test" when launched with --script, else the real save.
func _resolve_profile() -> void:
	var args := OS.get_cmdline_args()
	is_test_run = args.has("--script") or args.has("-s")
	profile = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--profile="):
			profile = a.substr(10).strip_edges()
	if profile == "":
		profile = OS.get_environment("MINIK_SAVE_PROFILE").strip_edges()
	if profile == "" and is_test_run:
		profile = "test"
	profile = profile.validate_filename().replace(" ", "_")
	if profile == "" or profile == "default":
		save_path = REAL_SAVE_PATH
	else:
		save_path = "user://profiles/%s/save.json" % profile


func get_store():
	return _store


func _migrate(blob: Dictionary) -> Dictionary:
	var out := blob.duplicate(true)
	var v := int(out.get("save_version", out.get("version", 0)))
	if not out.has("coins"):
		out["coins"] = START_COINS
	if typeof(out.get("inventory")) != TYPE_DICTIONARY:
		out["inventory"] = {}
	if typeof(out.get("data")) != TYPE_DICTIONARY:
		out["data"] = {}
	if not out.has("saved_at"):
		out["saved_at"] = 0.0
	# A save that already shows real progress (made before the tutorial existed, or the flag got lost)
	# never shows the first-launch tutorial again.
	var dd: Dictionary = out["data"]
	var fl: Variant = dd.get("flags", {})
	if typeof(fl) != TYPE_DICTIONARY:
		fl = {}
	if not bool((fl as Dictionary).get("tutorial_done", false)) \
			and is_veteran_save(int(out["coins"]), out["inventory"], dd):
		(fl as Dictionary)["tutorial_done"] = true
		dd["flags"] = fl
	# boat chain (HIKAYE 5.2): fill data.boat; a save with "autumn" unlocked counts as a launched level-2 boat
	if dd.has("boat") or (dd.get("unlocked_maps", []) is Array and (dd.get("unlocked_maps", []) as Array).has("autumn")):
		dd["boat"] = BoatData.normalize(dd.get("boat", null), dd.get("unlocked_maps", []))
		if int(dd["boat"].get("level", 0)) >= 1 and bool(dd["boat"].get("launched", false)):
			var bfl: Dictionary = dd.get("flags", {}) if dd.get("flags", {}) is Dictionary else {}
			bfl["boat_launched"] = true
			dd["flags"] = bfl
	# future: if v < 3: ... transform ...
	_migrate_islands(out["data"])
	out["save_version"] = maxi(v, SAVE_VERSION)
	out.erase("version")
	return out


## True when the save shows progress a brand-new player cannot have: something built / upgraded, quests
## done, another island opened, or (when no tutorial is half-way) coins changed, items or crops owned.
static func is_veteran_save(p_coins: int, p_inventory: Dictionary, p_data: Dictionary) -> bool:
	for k in ["house_level", "car_level", "barn_level", "doghouse_level", "field2_owned"]:
		if int(p_data.get(k, 0)) > 0:
			return true
	var q: Variant = p_data.get("quests", {})
	if typeof(q) == TYPE_DICTIONARY:
		var done: Variant = (q as Dictionary).get("completed", [])
		if typeof(done) == TYPE_ARRAY and (done as Array).size() >= 6:   # the tutorial alone can finish ~5 (walk, jump, seed, plant, water)
			return true
	var maps: Variant = p_data.get("unlocked_maps", [])
	if typeof(maps) == TYPE_ARRAY and (maps as Array).size() > 1:
		return true
	if p_data.has("tutorial_step"):
		return false   # the tutorial itself is running: coins / seeds from its steps don't count
	if p_coins != START_COINS:
		return true
	for id in p_inventory:
		if int(p_inventory[id]) > 0:
			return true
	var farm: Variant = p_data.get("farm", {})
	if typeof(farm) == TYPE_DICTIONARY:
		for key in ["plots", "plots2"]:
			var arr: Variant = (farm as Dictionary).get(key, [])
			if typeof(arr) == TYPE_ARRAY:
				for pd in arr:
					if typeof(pd) == TYPE_DICTIONARY and str((pd as Dictionary).get("crop", "")) != "":
						return true
	return false


## Current state shows real progress (see is_veteran_save).
func has_progress() -> bool:
	return is_veteran_save(coins, inventory, data)


## Islands opened by an old save stay open: a player who already reached island 2 ("autumn" in unlocked_maps,
## opened by house level 5 before the boat chain) gets a launched sailboat (boat.level 2) and map piece 1;
## "winter" in unlocked_maps means the cabin boat (level 3). Data-driven, safe to run on every load.
func _migrate_islands(d: Dictionary) -> void:
	var maps: Variant = d.get("unlocked_maps", [])
	if typeof(maps) != TYPE_ARRAY:
		d["unlocked_maps"] = []
		return
	var need := 3 if (maps as Array).has("winter") else (2 if (maps as Array).has("autumn") else 0)
	if need == 0:
		return
	var b: Variant = d.get("boat", {})
	var boat: Dictionary = b if typeof(b) == TYPE_DICTIONARY else {}
	if int(boat.get("level", 0)) < need:
		boat["level"] = need
		boat["built"] = true
		boat["launched"] = true
		d["boat"] = boat
	# map piece 1 comes with island 2 (also when the boat chain migration above already set the level)
	var s: Variant = d.get("story", {})
	var story: Dictionary = s if typeof(s) == TYPE_DICTIONARY else {}
	var pieces: Array = story.get("pieces", []) if typeof(story.get("pieces")) == TYPE_ARRAY else []
	if not pieces.has(1) and not pieces.has(1.0):
		pieces.append(1)
		story["pieces"] = pieces
		d["story"] = story


func save_game() -> void:
	if is_test_run and save_path == REAL_SAVE_PATH:
		push_warning("GameState: refusing to write the real save from a test run")
		return
	var blob := {
		"save_version": SAVE_VERSION,
		"coins": coins,
		"gems": gems,
		"inventory": inventory,
		"data": data,
		"saved_at": now(),
	}
	if _store == null:
		_store = SaveStoreLocal.new(save_path)
	if _store.save_doc(blob):
		_dirty = false
	else:
		push_warning("GameState: cannot write save")


func load_game() -> void:
	if _store == null:
		_resolve_profile()
		_store = SaveStoreLocal.new(save_path)
	var parsed: Dictionary = _store.load_doc()
	print("GameState: save loaded from ", _store.last_source, " (", save_path, ")")
	if parsed.is_empty():
		return
	var blob := _migrate(parsed)
	coins = int(blob.get("coins", START_COINS))
	gems = maxi(0, int(blob.get("gems", 0)))
	inventory = {}
	var inv: Dictionary = blob.get("inventory", {})
	for k in inv:
		inventory[str(k)] = int(inv[k])
	data = blob.get("data", {})


## Dev helper: copy the current save to e.g. "user://exports/save_<timestamp>.json".
func export_save(path: String = "") -> bool:
	if path == "":
		path = "user://exports/save_%d.json" % int(now())
	save_game()
	return _store.export_to(path)


## Wipes progress (used by tests / a settings "new game" button).
func reset_game() -> void:
	coins = START_COINS
	gems = 0
	inventory = {}
	data = {}
	_dirty = true
	coins_changed.emit(coins)
	gems_changed.emit(gems)
	save_game()
