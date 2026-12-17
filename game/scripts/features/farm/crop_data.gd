extends RefCounted
## Crop table (from docs/CONTRACT.md economy). Items: seed_<id>, crop_<id>.

const ORDER: Array = ["carrot", "tomato", "corn", "strawberry", "pumpkin", "watermelon", "cocoa"]

## Ladder (docs/HIKAYE.md 2.2): profit per plot-minute at the island-1 x0.75 multiplier rises ~25-30 % per step
## (carrot 22 -> tomato 28 -> corn 35 -> strawberry 45 -> pumpkin 57). Pumpkin is the LAST island-1 crop.
const CROPS := {
	"carrot": {"name": "Havuç", "seed": 5, "sell": 12, "grow": 30.0, "waters": 1, "color": Color(0.95, 0.5, 0.12)},
	"tomato": {"name": "Domates", "seed": 10, "sell": 24, "grow": 55.0, "waters": 1, "color": Color(0.9, 0.2, 0.15)},
	"corn": {"name": "Mısır", "seed": 18, "sell": 46, "grow": 80.0, "waters": 2, "color": Color(0.98, 0.85, 0.2)},
	"strawberry": {"name": "Çilek", "seed": 32, "sell": 85, "grow": 130.0, "waters": 2, "color": Color(0.95, 0.2, 0.3)},
	"pumpkin": {"name": "Balkabağı", "seed": 55, "sell": 155, "grow": 200.0, "waters": 2, "color": Color(0.95, 0.55, 0.1)},
	"watermelon": {"name": "Karpuz", "seed": 80, "sell": 190, "grow": 170.0, "waters": 3, "color": Color(0.25, 0.65, 0.3)},
	"cocoa": {"name": "Kakao", "seed": 30, "sell": 70, "grow": 150.0, "waters": 2, "color": Color(0.5, 0.3, 0.18)},
}

## Crops that exist on ONE map only (crop -> current_map id). They never show up elsewhere:
## not in the seed shop, the plant menu, villager requests or gifts.
const MAP_ONLY := {"watermelon": "autumn", "cocoa": "winter"}

## Prices of extra plots 7..12.
const START_UNLOCKED := 6
const PLOT_PRICES: Array = [60, 100, 150, 250, 350, 500]
## First expansion: the second field behind the start field (6 plots in one purchase).
const FIELD2_PRICE := 800


static func crop_name(id: String) -> String:
	return str((CROPS.get(id, {}) as Dictionary).get("name", id))


## Sell price actually paid for one `id` (island-1 earnings multiplier applied, see GameState).
static func sell_price(id: String) -> int:
	return GameState.island_earn(int((CROPS.get(id, {}) as Dictionary).get("sell", 0)))


# ---------------------------------------------------------------- progressive unlocking
## Single source of truth for which crops may be BOUGHT. All gates are derived from game
## progress (no separate flag), so old saves that are already further along get them for free.
## Data-driven: RULES[crop] = {house:int (min house level), quest:String (main quest id),
## field2:bool (second field owned), car:bool, flag:String (GameState flag), any:bool}.
## With "any" ONE listed condition is enough, otherwise all.
##   carrot, tomato : from the start
##   corn           : first sell quest "m_sell" (Pazar Günü) done - or house level 1 (old saves)
##   strawberry     : house level >= 2 (roof built)
##   pumpkin        : house level >= 3 (doors + windows) - the LAST island-1 crop (boat chain needs it)
##   watermelon     : quest "m_travel" done; exists on island 2 (autumn) only, see MAP_ONLY
##   cocoa          : no progress gate; exists on island 3 (winter) only
## Seeds already in the inventory stay plantable whatever the lock state.
const CORN_QUEST := "m_sell"
const RULES := {
	"corn": {"any": true, "quest": CORN_QUEST, "house": 1},
	"strawberry": {"house": 2},
	"pumpkin": {"house": 3},
	"watermelon": {"quest": "m_travel"},
}
const HINTS := {
	"corn": "Pazar'da ürün satınca açılır",
	"strawberry": "Evin çatısını (seviye 2) yapınca açılır",
	"pumpkin": "Evin kapı ve pencerelerini (seviye 3) yapınca açılır",
	"watermelon": "Yeni adaya gidince açılır",
}
const SEEN_KEY := "crop_unlocks_seen"


## Map the player is on ("island", "autumn", "winter").
static func current_map() -> String:
	return str(GameState.get_data("current_map", "island"))


## False for crops that belong to another map (watermelon / cocoa outside their island).
static func available_on(id: String, map_id: String = "") -> bool:
	if not MAP_ONLY.has(id):
		return true
	return str(MAP_ONLY[id]) == (map_id if map_id != "" else current_map())


static func _house_level() -> int:
	return GameState.get_level("house_level")


static func _car_bought() -> bool:
	if GameState.get_level("car_level") >= 1:
		return true
	var c: Variant = GameState.get_data("car", {})
	return typeof(c) == TYPE_DICTIONARY and bool((c as Dictionary).get("owned", false))


static func _field2_owned() -> bool:
	if GameState.get_level("field2_owned") >= 1:
		return true
	var f: Variant = GameState.get_data("farm", {})
	return typeof(f) == TYPE_DICTIONARY and bool((f as Dictionary).get("field2", false))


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
		"field2":
			return _field2_owned() == bool(want)
		"flag":
			return GameState.get_flag(str(want))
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


## Unlocked crops that exist on the current map (map-only crops of other islands are left out).
static func unlocked_ids() -> Array:
	var out: Array = []
	for id in ORDER:
		if is_unlocked(str(id)) and available_on(str(id)):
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
