extends RefCounted
## Farm animal tables (no class_name: const AnimalData := preload("res://scripts/features/animals/animal_data.gd")).
## Island 2 ("autumn") only. Persistent data: GameState data "animals" (see animals.gd) + level key "barn_level".
## Items: animal_feed (yem), prod_egg / prod_milk / prod_wool (sold at the Pazar).

const ORDER: Array = ["chicken", "sheep", "cow"]

## price: buy price | time: seconds from "fed" to "ready" at barn level 1 | feed: yem per cycle |
## sell: market price of one product | product: id suffix of the item "prod_<product>"
const TYPES := {
	"chicken": {"name": "Tavuk", "price": 60, "time": 60.0, "feed": 1, "product": "egg", "pname": "Yumurta", "acc": "Tavuğu", "pacc": "Yumurtayı",
		"sell": 18, "color": Color(1.0, 0.95, 0.85), "names": ["Cici", "Pıtır", "Gıdak", "Minnoş", "Çiko", "Fındık"]},
	"sheep": {"name": "Koyun", "price": 180, "time": 110.0, "feed": 1, "product": "wool", "pname": "Yün", "acc": "Koyunu", "pacc": "Yünü",
		"sell": 50, "color": Color(0.96, 0.94, 0.9), "names": ["Pamuk", "Bulut", "Kuzu", "Yumak", "Kar", "Tüylü"]},
	"cow": {"name": "İnek", "price": 280, "time": 140.0, "feed": 2, "product": "milk", "pname": "Süt", "acc": "İneği", "pacc": "Sütü",
		"sell": 90, "color": Color(0.95, 0.95, 0.95), "names": ["Sarıkız", "Benek", "Alaca", "Süt", "Lale", "Gelincik"]},
}

const PRODUCTS := {
	"egg": {"name": "Yumurta", "type": "chicken", "color": Color(1.0, 0.93, 0.78)},
	"wool": {"name": "Yün", "type": "sheep", "color": Color(0.96, 0.9, 0.95)},
	"milk": {"name": "Süt", "type": "cow", "color": Color(0.85, 0.93, 1.0)},
}
const PRODUCT_ORDER: Array = ["egg", "wool", "milk"]

# ---- layout (island 2 world coords; x east, z south). Barn door faces +Z (south), pasture lies south of it.
const AREA_CENTER := Vector2(39.0, 11.0)     # terrain is flattened + trees/rocks kept away around this point
const AREA_FLAT_R := 15.0
const BARN_POS := Vector2(39.0, 0.0)
const PASTURE_MIN := Vector2(30.0, 6.0)
const PASTURE_MAX := Vector2(48.0, 22.0)
const GATE_N_X := 39.0                        # gap in the north fence (barn door side)
const GATE_W_Z := 14.0                        # gap in the west fence (path from the farm)
const GATE_HALF := 1.6
const TROUGH_POS := Vector2(43.5, 9.0)
const WANDER_MARGIN := 1.6

const FEED_ITEM := "animal_feed"
const FEED_PRICE := 4

const BARN_PRICE := 350
## Barn levels (index 0 = level 1). price = cost to REACH that level, speed = production-time multiplier,
## slots = max animals per type. Add rows here to extend the long-term loop.
const LEVELS: Array = [
	{"price": 0, "speed": 1.0, "slots": {"chicken": 3, "sheep": 1, "cow": 1}},
	{"price": 500, "speed": 0.9, "slots": {"chicken": 5, "sheep": 2, "cow": 2}},
	{"price": 900, "speed": 0.8, "slots": {"chicken": 7, "sheep": 3, "cow": 3}},
	{"price": 1500, "speed": 0.7, "slots": {"chicken": 9, "sheep": 4, "cow": 4}},
	{"price": 2500, "speed": 0.6, "slots": {"chicken": 12, "sheep": 5, "cow": 5}},
]
## Pets needed (love points) for animal level 2, 3. Each animal level cuts its production time by 10 %.
const LOVE_STEPS: Array = [0, 12, 35]
const PET_COOLDOWN := 4.0


static func max_level() -> int:
	return LEVELS.size()


static func level_info(level: int) -> Dictionary:
	return LEVELS[clampi(level, 1, LEVELS.size()) - 1]


static func slots(level: int, type: String) -> int:
	return int((level_info(level)["slots"] as Dictionary).get(type, 0))


static func animal_level(love: int) -> int:
	var lv := 1
	for i in LOVE_STEPS.size():
		if love >= int(LOVE_STEPS[i]):
			lv = i + 1
	return lv


## Seconds one production cycle takes for an animal with `love` in a barn of `level`.
static func cycle_time(type: String, level: int, love: int) -> float:
	var base := float((TYPES[type] as Dictionary)["time"])
	return base * float(level_info(level)["speed"]) * (1.0 - 0.1 * float(animal_level(love) - 1))


static func product_item(product: String) -> String:
	return "prod_" + product


static func product_sell(product: String) -> int:
	return int((TYPES[(PRODUCTS[product] as Dictionary)["type"]] as Dictionary)["sell"])
