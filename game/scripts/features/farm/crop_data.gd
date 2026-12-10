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


# ---------------------------------------------------------------- progressive unlocking
## Single source of truth for which crops may be BOUGHT. All gates are derived from game
## progress (no separate flag), so old saves that are already further along get them for free.
##   carrot, tomato : from the start
##   corn           : first sell quest "m_sell" (Pazar Günü) done - or any later milestone reached
##   strawberry     : house level >= 1
##   pumpkin        : second field bought (data "field2_owned")
##   watermelon     : car bought
## Seeds already in the inventory stay plantable whatever the lock state.
const CORN_QUEST := "m_sell"
const HINTS := {
	"corn": "Pazar'da ürün satınca açılır",
	"strawberry": "Evi geliştirince açılır",
	"pumpkin": "Yeni tarlayı alınca açılır",
	"watermelon": "Araba alınca açılır",
}
const SEEN_KEY := "crop_unlocks_seen"


static func _house_started() -> bool:
	return GameState.get_level("house_level") >= 1


static func _field2_bought() -> bool:
	if GameState.get_level("field2_owned") >= 1:
		return true
	var f: Variant = GameState.get_data("farm", {})
	return typeof(f) == TYPE_DICTIONARY and bool((f as Dictionary).get("field2", false))


static func _car_bought() -> bool:
	if GameState.get_level("car_level") >= 1:
		return true
	var c: Variant = GameState.get_data("car", {})
	return typeof(c) == TYPE_DICTIONARY and bool((c as Dictionary).get("owned", false))


static func _sold_quest_done() -> bool:
	var q: Variant = GameState.get_data("quests", {})
	if typeof(q) != TYPE_DICTIONARY:
		return false
	var done: Variant = (q as Dictionary).get("completed", [])
	return typeof(done) == TYPE_ARRAY and (done as Array).has(CORN_QUEST)


static func is_unlocked(id: String) -> bool:
	match id:
		"carrot", "tomato":
			return true
		"corn":
			return _sold_quest_done() or _house_started() or _field2_bought() or _car_bought()
		"strawberry":
			return _house_started()
		"pumpkin":
			return _field2_bought()
		"watermelon":
			return _car_bought()
	return false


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
