extends RefCounted
## Island 2 ("autumn", shown as "Sonbahar Limanı") harbor tables: fish species, rods, ship orders, layout.
## No class_name: const HarborData := preload("res://scripts/features/harbor/harbor_data.gd")
## Persistent data lives in GameState data "harbor" (see harbor.gd). Items: fish_<id> (inventory).

# ---------------------------------------------------------------- layout (island 2 world coords)
const PIER_FISH_X := -38.0
const PIER_FISH_Z0 := 51.5
const PIER_FISH_LEN := 14.0
const PIER_BERTH_X := -22.0
const PIER_BERTH_Z0 := 51.5
const PIER_BERTH_LEN := 16.0
const DECK_Y := 0.85
const SHIP_SLOTS: Array = [Vector2(-26.7, 61.5), Vector2(-17.3, 61.5)]
const BOARD_POS := Vector2(-27.0, 47.5)
const MARKET_POS := Vector2(-13.5, 47.5)
const LIGHTHOUSE_POS := Vector2(-48.5, 41.5)
const HARBOR_A := Vector2(-42.0, 50.0)       # flattened quay line (segment A-B), also used by the world builder
const HARBOR_B := Vector2(-10.0, 50.0)
## Fishing spots: id, position (x,z), cast direction (x,z; normalized), zone ("pier" | "rock")
const SPOTS: Array = [
	{"id": "pier_end", "pos": Vector2(-38.0, 64.2), "dir": Vector2(0, 1), "zone": "pier", "name": "İskele ucu"},
	{"id": "pier_w", "pos": Vector2(-39.9, 58.5), "dir": Vector2(-1, 0), "zone": "pier", "name": "İskele"},
	{"id": "pier_e", "pos": Vector2(-36.1, 58.5), "dir": Vector2(1, 0), "zone": "pier", "name": "İskele"},
	{"id": "rocks", "pos": Vector2(-47.0, 47.5), "dir": Vector2(-0.7, 0.7), "zone": "rock", "name": "Kayalık"},
]
const CAST_DIST := 7.0
## Balık Hali (fish hall: market, aquarium) and smokehouse: world2 POI names "fish_hall" / "smokehouse", these are the fallbacks.
const FISH_HALL_DEFAULT := Vector2(-46.0, -8.0)
const SMOKEHOUSE_DEFAULT := Vector2(-26.0, -4.0)
## Deep-sea boat (needs boat level >= DEEP_BOAT_LEVEL): floats just past the fishing pier, inside the island boundary.
const DEEP_BOAT_POS := Vector2(-33.0, 67.5)
const DEEP_BOAT_LEVEL := 2
const DEEP_CAST_DIST := 8.0

# ---------------------------------------------------------------- fish
## rarity 1 common, 2 uncommon, 3 rare, 4 epic, 5 legendary. w = weight in the pier / rock tables (0 = never there).
## kind = drawing shape (fish_art.gd). price = coins at the fish market.
const FISH := {
	"hamsi": {"name": "Hamsi", "rarity": 1, "price": 6, "w_pier": 30, "w_rock": 8, "kind": "fish", "c1": Color(0.55, 0.75, 0.95), "c2": Color(0.85, 0.93, 1.0), "taps": 2},
	"sardalya": {"name": "Sardalya", "rarity": 1, "price": 8, "w_pier": 28, "w_rock": 8, "kind": "fish", "c1": Color(0.45, 0.62, 0.85), "c2": Color(0.92, 0.95, 1.0), "taps": 2},
	"istavrit": {"name": "İstavrit", "rarity": 1, "price": 10, "w_pier": 22, "w_rock": 10, "kind": "fish", "c1": Color(0.4, 0.7, 0.7), "c2": Color(0.95, 0.9, 0.7), "taps": 2},
	"cipura": {"name": "Çipura", "rarity": 2, "price": 20, "w_pier": 12, "w_rock": 12, "kind": "fish", "c1": Color(0.78, 0.8, 0.85), "c2": Color(1.0, 0.85, 0.3), "taps": 3},
	"levrek": {"name": "Levrek", "rarity": 2, "price": 26, "w_pier": 10, "w_rock": 14, "kind": "fish", "c1": Color(0.62, 0.7, 0.78), "c2": Color(0.95, 0.95, 0.95), "taps": 3},
	"lufer": {"name": "Lüfer", "rarity": 2, "price": 32, "w_pier": 8, "w_rock": 6, "kind": "fish", "c1": Color(0.3, 0.55, 0.65), "c2": Color(1.0, 0.85, 0.55), "taps": 3},
	"kalkan": {"name": "Kalkan", "rarity": 3, "price": 55, "w_pier": 4, "w_rock": 6, "kind": "flat", "c1": Color(0.75, 0.62, 0.45), "c2": Color(0.9, 0.78, 0.6), "taps": 4},
	"ahtapot": {"name": "Ahtapot", "rarity": 3, "price": 70, "w_pier": 0, "w_rock": 8, "kind": "octopus", "c1": Color(0.9, 0.4, 0.5), "c2": Color(1.0, 0.7, 0.75), "taps": 4},
	"yengec": {"name": "Yengeç", "rarity": 2, "price": 30, "w_pier": 0, "w_rock": 14, "kind": "crab", "c1": Color(0.95, 0.4, 0.25), "c2": Color(1.0, 0.65, 0.4), "taps": 3},
	"kilic": {"name": "Kılıç Balığı", "rarity": 4, "price": 120, "w_pier": 1.5, "w_rock": 2, "kind": "sword", "c1": Color(0.35, 0.45, 0.75), "c2": Color(0.85, 0.9, 1.0), "taps": 5},
	"altin": {"name": "Altın Balık", "rarity": 5, "price": 250, "w_pier": 0.5, "w_rock": 0.8, "kind": "fish", "c1": Color(1.0, 0.78, 0.15), "c2": Color(1.0, 0.95, 0.5), "taps": 6},
	"yildiz": {"name": "Deniz Yıldızı", "rarity": 2, "price": 15, "w_pier": 2, "w_rock": 10, "kind": "star", "c1": Color(1.0, 0.55, 0.3), "c2": Color(1.0, 0.8, 0.4), "taps": 2},
	"cizme": {"name": "Eski Çizme", "rarity": 1, "price": 2, "w_pier": 5, "w_rock": 3, "kind": "boot", "c1": Color(0.45, 0.35, 0.28), "c2": Color(0.62, 0.5, 0.4), "taps": 2},
	# --- night fish (only while DayNight says night)
	"kalamar": {"name": "Kalamar", "rarity": 2, "price": 34, "w_pier": 10, "w_rock": 6, "kind": "octopus", "c1": Color(0.95, 0.75, 0.85), "c2": Color(1.0, 0.92, 0.95), "taps": 3, "night": true},
	"ay_baligi": {"name": "Ay Balığı", "rarity": 3, "price": 80, "w_pier": 3, "w_rock": 3, "kind": "flat", "c1": Color(0.75, 0.82, 0.95), "c2": Color(0.95, 0.97, 1.0), "taps": 4, "night": true},
	# --- deep sea (boat level 2): w_deep only
	"orkinos": {"name": "Orkinos", "rarity": 4, "price": 150, "w_pier": 0, "w_rock": 0, "w_deep": 8, "kind": "fish", "c1": Color(0.2, 0.3, 0.6), "c2": Color(0.8, 0.85, 0.95), "taps": 5},
	"vatoz": {"name": "Vatoz", "rarity": 3, "price": 90, "w_pier": 0, "w_rock": 0, "w_deep": 10, "kind": "flat", "c1": Color(0.55, 0.5, 0.7), "c2": Color(0.85, 0.8, 0.95), "taps": 4},
	"denizati": {"name": "Deniz Atı", "rarity": 3, "price": 100, "w_pier": 0, "w_rock": 0, "w_deep": 8, "kind": "fish", "c1": Color(1.0, 0.7, 0.2), "c2": Color(1.0, 0.9, 0.5), "taps": 4},
	"fener_baligi": {"name": "Fener Balığı", "rarity": 4, "price": 140, "w_pier": 0, "w_rock": 0, "w_deep": 6, "kind": "fish", "c1": Color(0.3, 0.2, 0.55), "c2": Color(0.5, 1.0, 0.9), "taps": 5, "night": true},
	"mavi_yengec": {"name": "Mavi Yengeç", "rarity": 3, "price": 75, "w_pier": 0, "w_rock": 0, "w_deep": 10, "kind": "crab", "c1": Color(0.25, 0.5, 0.95), "c2": Color(0.6, 0.8, 1.0), "taps": 4},
}
## Length range in cm (random size on every catch; the biggest is a record). Missing = [10, 30].
const SIZES := {
	"hamsi": [8, 14], "sardalya": [12, 22], "istavrit": [14, 26], "cipura": [22, 40], "levrek": [30, 60], "lufer": [28, 52],
	"kalkan": [40, 80], "ahtapot": [40, 120], "yengec": [8, 16], "kilic": [120, 260], "altin": [18, 34], "yildiz": [6, 14],
	"cizme": [25, 38], "kalamar": [18, 40], "ay_baligi": [50, 110], "orkinos": [150, 300], "vatoz": [60, 140],
	"denizati": [10, 20], "fener_baligi": [25, 60], "mavi_yengec": [12, 24],
}
const FISH_ORDER: Array = ["hamsi", "sardalya", "istavrit", "cipura", "levrek", "lufer", "yengec", "yildiz", "kalkan", "ahtapot", "kilic", "altin", "cizme",
	"kalamar", "ay_baligi", "orkinos", "vatoz", "denizati", "fener_baligi", "mavi_yengec"]
## Deep-sea table (boat) also catches these regular species.
const DEEP_EXTRA := {"cipura": 8.0, "levrek": 8.0, "kalkan": 6.0, "kilic": 3.0, "altin": 1.5}
const ITEM_PREFIX := "fish_"
## Soft guarantee: after this many catches in a row with rarity 1 the next one is at least rarity 2.
const PITY_AFTER := 5
## Daily special fish sells for x2 (market) and is requested more often by ships. The "wanted" fish pays x1.5.
const DAILY_MULT := 2.0
const WANTED_MULT := 1.5
## The market pays a fixed share on every fish. (Island 2 has no island-1 earn cut: GameState.island_earn is a no-op here.)
const SELL_MULT := 1.0

# ---------------------------------------------------------------- rods
## price = cost to REACH the level; wait = [min, max] seconds until a bite; window = seconds to react;
## luck = multiplier on the weight of rarity >= 3 fish; taps_cut = fewer reel taps (min 1).
const RODS: Array = [
	{"name": "Bambu Olta", "price": 0, "wait": [2.5, 5.0], "window": 3.0, "luck": 1.0, "taps_cut": 0},
	{"name": "Fiberglas Olta", "price": 150, "wait": [2.0, 4.0], "window": 3.4, "luck": 1.4, "taps_cut": 0},
	{"name": "Usta Olta", "price": 400, "wait": [1.5, 3.0], "window": 3.8, "luck": 1.9, "taps_cut": 1},
	{"name": "Altın Olta", "price": 900, "wait": [1.0, 2.2], "window": 4.2, "luck": 2.6, "taps_cut": 1},
	{"name": "Gökkuşağı Olta", "price": 2000, "wait": [0.8, 1.8], "window": 4.6, "luck": 3.2, "taps_cut": 1},
]

# ---------------------------------------------------------------- baits
## item = inventory id ("" = free, unlimited). wait_mult shortens the wait for a bite; mid multiplies the weight of rarity >= 2 fish.
## pack / pack_price = what the fish market sells in one go.
const BAITS := {
	"worm": {"name": "Solucan", "item": "", "wait_mult": 1.0, "mid": 1.0, "pack": 0, "pack_price": 0, "icon": "sprout"},
	"bread": {"name": "Ekmek", "item": "bait_bread", "wait_mult": 0.55, "mid": 1.0, "pack": 5, "pack_price": 10, "icon": "basket"},
	"shrimp": {"name": "Karides", "item": "bait_shrimp", "wait_mult": 0.8, "mid": 2.0, "pack": 5, "pack_price": 50, "icon": "seed_bag"},
}
const BAIT_ORDER: Array = ["worm", "bread", "shrimp"]

# ---------------------------------------------------------------- smokehouse / lighthouse / special order
const SMOKE_ITEM := "smoked_fish"
const SMOKE_PRICE := 60
const SMOKE_TIME := 180.0
const SMOKE_RACKS := 3
const SMOKE_NEED := 3
const SMOKE_FISH: Array = ["hamsi", "sardalya", "istavrit"]
const LAMP_GLASS_PRICE := 400
const LAMP_OIL_SMOKED := 3
const BLACKSMITH_LEVEL := 3

# ---------------------------------------------------------------- harbor level (from harbor stars)
## stars needed for level 1.. (index = level - 1). Level 2 unlocks the 2nd berth + bunting, 3 flag mast + crates, 4 bigger orders.
const LEVEL_STARS: Array = [0, 3, 8, 16, 30]

# ---------------------------------------------------------------- album milestones
## species discovered -> reward coins
const MILESTONES: Array = [[3, 60], [6, 150], [9, 300], [12, 600], [16, 900], [20, 1800]]

# ---------------------------------------------------------------- ships
const SHIP_COOLDOWN := 75.0          # seconds after a ship leaves until the next one arrives (at that berth)
const SHIP_FIRST_DELAY := 8.0
const SHIP_KINDS: Array = [
	{"name": "Kırmızı Mavna", "hull": Color(0.88, 0.25, 0.22), "cabin": Color(1.0, 0.95, 0.85)},
	{"name": "Mavi Yelkenli", "hull": Color(0.2, 0.5, 0.9), "cabin": Color(1.0, 0.98, 0.9)},
	{"name": "Sarı Kargo", "hull": Color(0.97, 0.75, 0.15), "cabin": Color(0.95, 0.95, 1.0)},
	{"name": "Yeşil Feribot", "hull": Color(0.2, 0.7, 0.4), "cabin": Color(1.0, 0.95, 0.85)},
	{"name": "Demirci Gemisi", "hull": Color(0.35, 0.38, 0.45), "cabin": Color(1.0, 0.6, 0.2)},
]
const NORMAL_KINDS := 4
const SPECIAL_KIND := 4


static func item_id(fish: String) -> String:
	return ITEM_PREFIX + fish


static func fish_from_item(item: String) -> String:
	return item.substr(ITEM_PREFIX.length()) if item.begins_with(ITEM_PREFIX) else ""


static func fish_name(fish: String) -> String:
	return str((FISH[fish] as Dictionary)["name"]) if FISH.has(fish) else fish


static func rarity(fish: String) -> int:
	return int((FISH[fish] as Dictionary)["rarity"]) if FISH.has(fish) else 1


static func stars_text(r: int) -> String:
	return "★".repeat(clampi(r, 1, 5))


static func rarity_color(r: int) -> Color:
	match r:
		1:
			return Color(0.55, 0.7, 0.55)
		2:
			return Color(0.3, 0.65, 0.95)
		3:
			return Color(0.65, 0.4, 0.95)
		4:
			return Color(1.0, 0.55, 0.15)
		_:
			return Color(1.0, 0.8, 0.1)


static func rod_info(level: int) -> Dictionary:
	return RODS[clampi(level, 1, RODS.size()) - 1]


static func max_rod() -> int:
	return RODS.size()


static func level_for_stars(stars: int) -> int:
	var lv := 1
	for i in LEVEL_STARS.size():
		if stars >= int(LEVEL_STARS[i]):
			lv = i + 1
	return lv


static func max_level() -> int:
	return LEVEL_STARS.size()


## Fish chosen for today (same for every player on the same date): one of the mid-value species.
static func daily_fish(day_key: String) -> String:
	var pool: Array = ["sardalya", "istavrit", "cipura", "levrek", "lufer", "yengec", "kalkan", "yildiz"]
	return str(pool[absi(day_key.hash()) % pool.size()])


## "Aranan balık" of the day (x1.5): never the same as the daily x2 fish.
static func wanted_fish(day_key: String) -> String:
	var pool: Array = ["hamsi", "istavrit", "cipura", "levrek", "lufer", "yengec", "kalkan", "ahtapot", "yildiz", "sardalya"]
	var i := absi((day_key + "_aranan").hash()) % pool.size()
	if str(pool[i]) == daily_fish(day_key):
		i = (i + 1) % pool.size()
	return str(pool[i])


## Market price of one fish today (daily special x2, wanted fish x1.5).
static func sell_price(fish: String, day_key: String) -> int:
	if not FISH.has(fish):
		return 0
	var p := float((FISH[fish] as Dictionary)["price"]) * SELL_MULT
	if fish == daily_fish(day_key):
		p *= DAILY_MULT
	elif fish == wanted_fish(day_key):
		p *= WANTED_MULT
	return maxi(1, roundi(p))


static func is_night_only(fish: String) -> bool:
	return FISH.has(fish) and bool((FISH[fish] as Dictionary).get("night", false))


static func is_deep(fish: String) -> bool:
	return FISH.has(fish) and float((FISH[fish] as Dictionary).get("w_deep", 0.0)) > 0.0


## Where a fish lives, short Turkish text for the album.
static func where_text(fish: String) -> String:
	var info: Dictionary = FISH[fish]
	var parts: Array = []
	if float(info["w_pier"]) > 0.0:
		parts.append("iskele")
	if float(info["w_rock"]) > 0.0:
		parts.append("kayalık")
	if float(info.get("w_deep", 0.0)) > 0.0:
		parts.append("açık deniz")
	var t := " ve ".join(parts)
	if bool(info.get("night", false)):
		t += " (gece)"
	return t


## Weight of `id` in `zone` ("pier" | "rock" | "deep") or 0.
static func zone_weight(id: String, zone: String) -> float:
	var f: Dictionary = FISH[id]
	match zone:
		"rock":
			return float(f["w_rock"])
		"deep":
			var w := float(f.get("w_deep", 0.0))
			return w if w > 0.0 else float(DEEP_EXTRA.get(id, 0.0))
		_:
			return float(f["w_pier"])


## Weighted roll. `bad_streak` = catches in a row with rarity 1. Night-only species need `night`. Returns a fish id.
static func roll(zone: String, rod_level: int, rng: RandomNumberGenerator, bad_streak: int = 0, night: bool = false, bait: String = "worm", luck_mult: float = 1.0) -> String:
	var luck := float(rod_info(rod_level)["luck"]) * luck_mult
	var mid := float((BAITS.get(bait, BAITS["worm"]) as Dictionary)["mid"])
	var min_r := 2 if bad_streak >= PITY_AFTER else 1
	var total := 0.0
	var ws: Dictionary = {}
	for id in FISH_ORDER:
		var f: Dictionary = FISH[id]
		if int(f["rarity"]) < min_r:
			continue
		if bool(f.get("night", false)) and not night:
			continue
		var w := zone_weight(id, zone)
		if w <= 0.0:
			continue
		if int(f["rarity"]) >= 3:
			w *= luck
		if int(f["rarity"]) >= 2:
			w *= mid
		ws[id] = w
		total += w
	var r := rng.randf() * total
	for id in ws:
		r -= float(ws[id])
		if r <= 0.0:
			return str(id)
	return "hamsi" if zone != "deep" else "levrek"


## Successful reel presses needed (the mini game): 2 for common fish, 3 otherwise, one less for good rods.
static func reel_taps(fish: String, rod_level: int) -> int:
	var base := 2 if rarity(fish) <= 1 else 3
	return clampi(base - int(rod_info(rod_level)["taps_cut"]), 1, 3)


## Width of the green zone (0..1 of the bar): wide for common fish, narrow for rare ones; a better rod widens it.
static func zone_width(fish: String, rod_level: int, extra: float = 0.0) -> float:
	var base: Array = [0.36, 0.30, 0.24, 0.19, 0.15]
	return minf(float(base[clampi(rarity(fish), 1, 5) - 1]) + 0.015 * float(clampi(rod_level, 1, RODS.size()) - 1) + extra, 0.5)


## Marker speed (bar lengths per second): faster for rare fish.
static func marker_speed(fish: String) -> float:
	return 0.8 + 0.14 * float(rarity(fish))


static func roll_size(fish: String, rng: RandomNumberGenerator) -> int:
	var r: Array = SIZES.get(fish, [10, 30])
	return rng.randi_range(int(r[0]), int(r[1]))


static func bait_name(b: String) -> String:
	return str((BAITS[b] as Dictionary)["name"]) if BAITS.has(b) else b


static func bait_item(b: String) -> String:
	return str((BAITS[b] as Dictionary)["item"]) if BAITS.has(b) else ""


# ---------------------------------------------------------------- ship orders
## Order lines for a ship: Array of {fish, n, got}. `seed_i` makes it deterministic. Early ships ask for easy fish.
static func make_order(seed_i: int, harbor_level: int, day_key: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i * 7919 + 13
	var lines_n := clampi(1 + harbor_level / 2 + rng.randi_range(0, 1), 1, 3)
	var pool: Array = ["hamsi", "sardalya", "istavrit"]
	if harbor_level >= 1 and seed_i > 2:
		pool.append_array(["cipura", "levrek", "lufer", "yengec"])
	if harbor_level >= 3:
		pool.append_array(["kalkan", "ahtapot", "yildiz"])
	if harbor_level >= 5:
		pool.append("kilic")
	var daily := daily_fish(day_key)
	var lines: Array = []
	var used: Array = []
	for i in lines_n:
		var f := str(pool[rng.randi_range(0, pool.size() - 1)])
		if i == 0 and seed_i % 3 == 0 and pool.has(daily):
			f = daily
		if used.has(f):
			continue
		used.append(f)
		var rar := rarity(f)
		var n := rng.randi_range(2, 4) if rar == 1 else (rng.randi_range(1, 3) if rar == 2 else 1)
		lines.append({"fish": f, "n": n, "got": 0})
	return lines


## Special "Demirci Gemisi" order: 2 kalkan + 4 füme balık -> demir burun (iron_bow) + coins.
static func blacksmith_order() -> Array:
	return [{"fish": "kalkan", "n": 2, "got": 0}, {"item": SMOKE_ITEM, "n": 4, "got": 0}]


const BLACKSMITH_COINS := 400
const BLACKSMITH_STARS := 2


## Inventory id of an order line (fish line or item line).
static func line_item(line: Dictionary) -> String:
	var it := str(line.get("item", ""))
	return it if it != "" else item_id(str(line.get("fish", "")))


static func line_name(line: Dictionary) -> String:
	return "Füme Balık" if str(line.get("item", "")) == SMOKE_ITEM else fish_name(str(line.get("fish", "")))


static func line_icon(line: Dictionary) -> String:
	return "fish_levrek" if str(line.get("item", "")) == SMOKE_ITEM else "fish_" + str(line.get("fish", ""))


static func line_price(line: Dictionary) -> float:
	if str(line.get("item", "")) == SMOKE_ITEM:
		return float(SMOKE_PRICE)
	return float((FISH[str(line["fish"])] as Dictionary)["price"])


## Gold for a finished order: fish value x1.6 + 10 per line. Island 2 pays full (no island-1 cut).
static func order_reward(lines: Array) -> int:
	var sum := 0.0
	for l in lines:
		sum += line_price(l) * float((l as Dictionary)["n"])
	return roundi(sum * 1.6) + 10 * lines.size()
