extends Node
## Autoload "GameState": single source of truth for economy, progress and save data.
## Every feature stores its persistent state in `data` (via get_data/set_data) so one
## JSON save covers everything. See docs/CONTRACT.md.

signal coins_changed(coins: int)
signal inventory_changed(item_id: String, count: int)
signal data_changed(key: String, value: Variant)
## Generic gameplay event bus. Quests, achievements and tutorials listen to this.
signal game_event(event_name: String, payload: Dictionary)
## Player-facing interaction prompt (empty string = hide).
signal interaction_prompt_changed(text: String)

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1
const AUTOSAVE_INTERVAL := 20.0
const START_COINS := 50

var coins: int = START_COINS
var inventory: Dictionary = {}   # item_id -> int
var data: Dictionary = {}        # feature_key -> any JSON-safe value
var joystick: Node = null        # set by touch UI (KidJoystick, has `output: Vector2`)

var _autosave_t: float = 0.0
var _dirty: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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
		return false
	coins -= amount
	_dirty = true
	coins_changed.emit(coins)
	emit_event("coins_spent", {"amount": amount, "reason": reason})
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
func save_game() -> void:
	var blob := {
		"version": SAVE_VERSION,
		"coins": coins,
		"inventory": inventory,
		"data": data,
		"saved_at": now(),
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("GameState: cannot write save")
		return
	f.store_string(JSON.stringify(blob))
	f.close()
	_dirty = false


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("GameState: save file corrupt, starting fresh")
		return
	var blob: Dictionary = parsed
	coins = int(blob.get("coins", START_COINS))
	inventory = {}
	var inv: Dictionary = blob.get("inventory", {})
	for k in inv:
		inventory[str(k)] = int(inv[k])
	data = blob.get("data", {})


## Wipes progress (used by tests / a settings "new game" button).
func reset_game() -> void:
	coins = START_COINS
	inventory = {}
	data = {}
	_dirty = true
	coins_changed.emit(coins)
	save_game()
