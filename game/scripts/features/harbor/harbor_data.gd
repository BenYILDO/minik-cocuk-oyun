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
}
const FISH_ORDER: Array = ["hamsi", "sardalya", "istavrit", "cipura", "levrek", "lufer", "yengec", "yildiz", "kalkan", "ahtapot", "kilic", "altin", "cizme"]
const ITEM_PREFIX := "fish_"
## Soft guarantee: after this many catches in a row with rarity 1 the next one is at least rarity 2.
const PITY_AFTER := 5
## Daily special fish sells for x2 (market) and is requested more often by ships.
const DAILY_MULT := 2.0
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
]

# ---------------------------------------------------------------- harbor level (from harbor stars)
## stars needed for level 1.. (index = level - 1). Level 2 unlocks the 2nd berth + bunting, 3 flag mast + crates, 4 bigger orders.
const LEVEL_STARS: Array = [0, 3, 8, 16, 30]

# ---------------------------------------------------------------- album milestones
## species discovered -> reward coins
const MILESTONES: Array = [[3, 60], [6, 150], [9, 300], [12, 600], [13, 1000]]

# ---------------------------------------------------------------- ships
const SHIP_COOLDOWN := 75.0          # seconds after a ship leaves until the next one arrives (at that berth)
const SHIP_FIRST_DELAY := 8.0
const SHIP_KINDS: Array = [
	{"name": "Kırmızı Mavna", "hull": Color(0.88, 0.25, 0.22), "cabin": Color(1.0, 0.95, 0.85)},
	{"name": "Mavi Yelkenli", "hull": Color(0.2, 0.5, 0.9), "cabin": Color(1.0, 0.98, 0.9)},
	{"name": "Sarı Kargo", "hull": Color(0.97, 0.75, 0.15), "cabin": Color(0.95, 0.95, 1.0)},
	{"name": "Yeşil Feribot", "hull": Color(0.2, 0.7, 0.4), "cabin": Color(1.0, 0.95, 0.85)},
]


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


## Market price of one fish today (daily special x2).
static func sell_price(fish: String, day_key: String) -> int:
	if not FISH.has(fish):
		return 0
	var p := float((FISH[fish] as Dictionary)["price"]) * SELL_MULT
	if fish == daily_fish(day_key):
		p *= DAILY_MULT
	return maxi(1, roundi(p))


## Weighted roll. `bad_streak` = catches in a row with rarity 1. Returns a fish id.
static func roll(zone: String, rod_level: int, rng: RandomNumberGenerator, bad_streak: int = 0) -> String:
	var luck := float(rod_info(rod_level)["luck"])
	var key := "w_rock" if zone == "rock" else "w_pier"
	var min_r := 2 if bad_streak >= PITY_AFTER else 1
	var total := 0.0
	var ws: Dictionary = {}
	for id in FISH_ORDER:
		var f: Dictionary = FISH[id]
		if int(f["rarity"]) < min_r:
			continue
		var w := float(f[key])
		if w <= 0.0:
			continue
		if int(f["rarity"]) >= 3:
			w *= luck
		ws[id] = w
		total += w
	var r := rng.randf() * total
	for id in ws:
		r -= float(ws[id])
		if r <= 0.0:
			return str(id)
	return "hamsi"


## Reel taps needed for `fish` with rod `rod_level`.
static func reel_taps(fish: String, rod_level: int) -> int:
	var t := int((FISH[fish] as Dictionary)["taps"]) - int(rod_info(rod_level)["taps_cut"])
	return maxi(t, 1)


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


## Gold for a finished order: fish value x1.6 + 10 per line. Island 2 pays full (no island-1 cut).
static func order_reward(lines: Array) -> int:
	var sum := 0.0
	for l in lines:
		sum += float((FISH[str((l as Dictionary)["fish"])] as Dictionary)["price"]) * float((l as Dictionary)["n"])
	return roundi(sum * 1.6) + 10 * lines.size()
