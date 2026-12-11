extends RefCounted
## Crop table (from docs/CONTRACT.md economy). Items: seed_<id>, crop_<id>.

const ORDER: Array = ["carrot", "tomato", "corn", "strawberry", "pumpkin", "watermelon"]

const CROPS := {
	"carrot": {"name": "Havuç", "seed": 5, "sell": 12, "grow": 30.0, "waters": 1, "color": Color(0.95, 0.5, 0.12)},
	"tomato": {"name": "Domates", "seed": 10, "sell": 24, "grow": 50.0, "waters": 1, "color": Color(0.9, 0.2, 0.15)},
	"corn": {"name": "Mısır", "seed": 15, "sell": 36, "grow": 70.0, "waters": 2, "color": Color(0.98, 0.85, 0.2)},
	"strawberry": {"name": "Çilek", "seed": 25, "sell": 60, "grow": 90.0, "waters": 2, "color": Color(0.95, 0.2, 0.3)},
	"pumpkin": {"name": "Balkabağı", "seed": 40, "sell": 100, "grow": 120.0, "waters": 2, "color": Color(0.95, 0.55, 0.1)},
	"watermelon": {"name": "Karpuz", "seed": 60, "sell": 160, "grow": 150.0, "waters": 3, "color": Color(0.25, 0.65, 0.3)},
}

## Prices of extra plots 7..12.
const PLOT_PRICES: Array = [40, 60, 80, 100, 130, 160]
## First expansion: the second field behind the start field (6 plots in one purchase).
const FIELD2_PRICE := 200


static func crop_name(id: String) -> String:
	return str((CROPS.get(id, {}) as Dictionary).get("name", id))


## Sell price actually paid for one `id` (island-1 earnings multiplier applied, see GameState).
static func sell_price(id: String) -> int:
	return GameState.island_earn(int((CROPS.get(id, {}) as Dictionary).get("sell", 0)))


# ---------------------------------------------------------------- progressive unlocking
## Single source of truth for which crops may be BOUGHT. All gates are derived from game
## progress (no separate flag), so old saves that are already further along get them for free.
## Data-driven: RULES[crop] = {house:int (min house level), quest:String (main quest id),
## field2:bool, car:bool, any:bool}. With "any" ONE listed condition is enough, otherwise all.
##   carrot, tomato : from the start
##   corn           : first sell quest "m_sell" (Pazar Günü) done - or house level 1 (old saves)
##   strawberry     : house level >= 2 (roof built)
##   pumpkin        : house level >= 3 (doors + windows) - mid game, ~850 gold of house spending
##   watermelon     : car bought (sold on island 2 only)
## Seeds already in the inventory stay plantable whatever the lock state.
const CORN_QUEST := "m_sell"
const RULES := {
	"corn": {"any": true, "quest": CORN_QUEST, "house": 1},
	"strawberry": {"house": 2},
	"pumpkin": {"house": 3},
	"watermelon": {"car": true},
}
const HINTS := {
	"corn": "Pazar'da ürün satınca açılır",
	"strawberry": "Evin çatısını (seviye 2) yapınca açılır",
	"pumpkin": "Evin kapı ve pencerelerini (seviye 3) yapınca açılır",
	"watermelon": "Araba alınca açılır",
}
const SEEN_KEY := "crop_unlocks_seen"


static func _house_level() -> int:
	return GameState.get_level("house_level")


static func _car_bought() -> bool:
	if GameState.get_level("car_level") >= 1:
		return true
	var c: Variant = GameState.get_data("car", {})
	return typeof(c) == TYPE_DICTIONARY and bool((c as Dictionary).get("owned", false))


static func _quest_done(id: String) -> bool:
	var q: Variant = GameState.get_data("quests", {})
	if typeof(q) != TYPE_DICTIONARY:
		return false
	var done: Variant = (q as Dictionary).get("completed", [])
	return typeof(done) == TYPE_ARRAY and (done as Array).has(id)


static func _rule_met(key: String, want: Variant) -> bool:
	match key:
		"house":
			return _house_level() >= int(want)
		"quest":
			return _quest_done(str(want))
		"car":
			return _car_bought() == bool(want)
	return false


static func is_unlocked(id: String) -> bool:
	if not CROPS.has(id):
		return false
	if not RULES.has(id):
		return true     # carrot, tomato
	var rule: Dictionary = RULES[id]
	var any := bool(rule.get("any", false))
	for k in rule:
		if k == "any":
			continue
		var met := _rule_met(str(k), rule[k])
		if any and met:
			return true
		if not any and not met:
			return false
	return not any


## Kid-friendly Turkish hint on how to unlock `id` ("" when already unlocked).
static func unlock_hint(id: String) -> String:
	if is_unlocked(id):
		return ""
	return str(HINTS.get(id, "Önce ilerle, sonra açılır"))


static func unlocked_ids() -> Array:
	var out: Array = []
	for id in ORDER:
		if is_unlocked(str(id)):
			out.append(id)
	return out


## Crops unlocked now that were never announced. Marks them as seen and returns them.
## `silent` (load / old saves) records them without returning anything.
static func take_new_unlocks(silent: bool = false) -> Array:
	var raw: Variant = GameState.get_data(SEEN_KEY, null)
	var first := typeof(raw) != TYPE_ARRAY
	var seen: Array = (raw as Array).duplicate() if not first else []
	var fresh: Array = []
	for id in unlocked_ids():
		if not seen.has(id):
			seen.append(id)
			fresh.append(id)
	if not fresh.is_empty() or first:
		GameState.set_data(SEEN_KEY, seen)
	return [] if (silent or first) else fresh
