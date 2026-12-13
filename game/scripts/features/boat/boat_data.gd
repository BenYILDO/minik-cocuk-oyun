extends RefCounted
## Boat chain data (HIKAYE.md 2.3-2.6, 3.8, 5.2). Pure constants + small helpers, no scene access.
## const BoatData := preload("res://scripts/features/boat/boat_data.gd")

const SAVE_KEY := "boat"

# ---------------------------------------------------------------- island 1 places (x, z); front yaw
## Boathouse lot: east of the player house / kennel, flat neighbourhood ground (h = 1.0). Front (door) faces north.
const BOATHOUSE := Vector2(83.2, 21.0)
const BOATHOUSE_YAW := PI            # local +Z (door) -> north, toward the street end
const BOATHOUSE_SIZE := Vector2(8.0, 10.0)   # x (width), z (depth)
const HITCH_SPOT := Vector2(83.2, 11.5)      # in front of the door: car parks here to hitch the trailer
const HITCH_RANGE := 14.0                     # car within this distance of HITCH_SPOT counts as "here"
## Slipway next to the pier (Layout.PIER_BASE (-76, 64)): land end -> water end.
const RAMP_TOP := Vector2(-77.5, 70.5)
const RAMP_END := Vector2(-84.0, 80.0)
const RAMP_RANGE := 16.0                      # car with the trailer within this of the ramp centre
const MOOR_ISLAND := Vector2(-92.2, 77.3)     # launched boat moors here: the pier berth (= Layout.PIER_BOAT), reachable on foot
const MOOR_YAW := -0.7                        # atan2(Layout.PIER_DIR.x, Layout.PIER_DIR.y): bow points out to sea
const ROW_OUT := 9.0                          # trial row: how far the boat rows out along the pier line
const ROW_SWAY := 3.5
const SEAT := Vector3(0, 0.3, -0.2)           # rider position in boat-local space
const PIER_LAMP_T := 16.8                     # metres along the pier for the "İskele Feneri"
## Windmill wood pile (Değirmenci trade), next to Layout.WINDMILL (62, -60).
const WOODPILE := Vector2(55.0, -55.0)
## Island 2 shipyard (HIKAYE 3.1 #4). P4 builds the building + a "ShipyardSpot" node; this is the fallback.
const SHIPYARD := Vector2(-46.0, -42.0)

# ---------------------------------------------------------------- prices
const HOUSE_LEVEL_REQ := 3
const BOATHOUSE_PRICE := 1000
const TRAILER_PRICE := 350
const BUILD_HITS := 6                         # hammer taps for "Kayığı yap"
const ROW_STROKES := 10                       # strokes for the trial row (any stroke counts; alternating = faster)

## sv1 "Sandal" parts. item = inventory id; need = count on the bench.
## src = where the part normally comes from (shown as a hint); alt = board alternatives (never blocks the chain).
const PARTS: Array = [
	{"id": "wood", "item": "boat_wood", "name": "Tahta", "need": 6, "icon": "bp_wood",
		"src": "Değirmenin yanındaki kereste: 8 mısır", "coins": 360, "crop": "crop_corn", "crop_n": 8},
	{"id": "rope", "item": "boat_rope", "name": "İp", "need": 1, "icon": "bp_rope",
		"src": "Örgücü teyzeye 5 domates", "coins": 150, "crop": "crop_tomato", "crop_n": 5},
	{"id": "nails", "item": "boat_nails", "name": "Çivi", "need": 1, "icon": "bp_nails",
		"src": "Parkta ebelemece oyna", "coins": 200, "crop": "", "crop_n": 0},
	{"id": "oar", "item": "boat_oar", "name": "Kürek", "need": 2, "icon": "bp_oar",
		"src": "Çarşıdan al", "coins": 450, "crop": "", "crop_n": 0},
	{"id": "paint", "item": "boat_paint", "name": "Boya", "need": 1, "icon": "bp_paint",
		"src": "Pazardan al, rengini seç", "coins": 400, "crop": "", "crop_n": 0},
]

## Boat paint colours (index stored in boat.color).
const COLORS: Array = [
	Color(0.2, 0.5, 0.95), Color(0.92, 0.25, 0.22), Color(0.25, 0.72, 0.4), Color(0.98, 0.78, 0.15), Color(0.65, 0.4, 0.9),
]
const COLOR_NAMES: Array = ["Mavi", "Kırmızı", "Yeşil", "Sarı", "Mor"]

## sv2 "Yelkenli": upgraded at the island 1 pier.
const SV2 := {"coins": 1500, "wood": 4, "sail_cloth": 1}
const SAIL_CLOTH_PUMPKINS := 3                 # Terzi trade (and the boathouse board alternative)
const SV2_WOOD_COINS := 240                    # board alternative for the 4 planks
const SV2_WOOD_CORN := 6

## sv3 "Kabinli Yelkenli": upgraded at the island 2 shipyard (Usta Kemal).
const SV3 := {"coins": 3000, "cabin": 10, "bow": 1, "lamp": 1}
const CABIN_FISH := 6                          # 6 smoked fish -> 10 cabin planks
const CABIN_COINS := 900                       # board alternative (P5 smokehouse late -> chain not blocked)
const BOW_COINS := 800                         # alternative to the "Demirci Gemisi" reward
const LAMP_COINS := 600                        # alternative to Feyyaz's gift

const LEVEL_NAMES: Array = ["", "Sandal", "Yelkenli", "Kabinli Yelkenli"]


static func default_state() -> Dictionary:
	return {
		"v": 1, "boathouse": false, "chest": false,
		"parts": {"wood": 0, "rope": 0, "nails": 0, "oar": 0, "paint": 0},
		"color": 0, "built": false, "level": 0, "launched": false, "rowed": false,
		"trailer": false, "on_trailer": false, "sail_cloth": false,
		"sv3_parts": {"cabin": 0, "bow": false, "lamp": false},
	}


## Fills missing keys (old / partial saves) and applies the island-2 migration: a save that already has
## "autumn" unlocked counts as a launched level-2 boat, so the open island never closes again.
static func normalize(raw: Variant, unlocked_maps: Variant) -> Dictionary:
	var st := default_state()
	if typeof(raw) == TYPE_DICTIONARY:
		for k in (raw as Dictionary):
			if st.has(k) and typeof(st[k]) == TYPE_DICTIONARY and typeof(raw[k]) == TYPE_DICTIONARY:
				var sub: Dictionary = st[k]
				for k2 in (raw[k] as Dictionary):
					sub[k2] = raw[k][k2]
			else:
				st[k] = raw[k]
	# P1 writes the dealer purchase as trailer_owned: treat both the same
	if bool(st.get("trailer_owned", false)):
		st["trailer"] = true
	if typeof(unlocked_maps) == TYPE_ARRAY and (unlocked_maps as Array).has("autumn") and int(st["level"]) < 2:
		st["boathouse"] = true
		st["built"] = true
		st["launched"] = true
		st["rowed"] = true
		st["on_trailer"] = false
		st["level"] = 2
		st["sail_cloth"] = true
		for p in PARTS:
			st["parts"][p["id"]] = int(p["need"])
	st["level"] = clampi(int(st["level"]), 0, 3)
	return st


static func part(id: String) -> Dictionary:
	for p in PARTS:
		if p["id"] == id:
			return p
	return {}


static func parts_complete(st: Dictionary) -> bool:
	var parts: Dictionary = st.get("parts", {})
	for p in PARTS:
		if int(parts.get(p["id"], 0)) < int(p["need"]):
			return false
	return true


static func parts_done_count(st: Dictionary) -> int:
	var n := 0
	var parts: Dictionary = st.get("parts", {})
	for p in PARTS:
		if int(parts.get(p["id"], 0)) >= int(p["need"]):
			n += 1
	return n


static func paint_color(st: Dictionary) -> Color:
	return COLORS[clampi(int(st.get("color", 0)), 0, COLORS.size() - 1)]


static func sv3_complete(st: Dictionary) -> bool:
	var p: Dictionary = st.get("sv3_parts", {})
	return int(p.get("cabin", 0)) >= int(SV3["cabin"]) and bool(p.get("bow", false)) and bool(p.get("lamp", false))


## Next step of the chain as a short kid sentence (for hints / tests). "" when everything is done.
static func next_step(st: Dictionary, house_level: int) -> String:
	if not bool(st["boathouse"]):
		return "Evini 3. seviye yap" if house_level < HOUSE_LEVEL_REQ else "Kayıkhaneyi kur"
	if not bool(st["built"]):
		return "Kayığı yap" if parts_complete(st) else "Kayık parçalarını topla"
	if not bool(st["launched"]):
		if not bool(st["trailer"]):
			return "Römork al"
		return "Kayığı denize indir" if bool(st["on_trailer"]) else "Kayığı arabaya tak"
	if not bool(st["rowed"]):
		return "Kürek çek"
	if int(st["level"]) < 2:
		return "Kayığı yelkenli yap"
	if int(st["level"]) < 3:
		return "Tersanede kayığı büyüt"
	return ""
