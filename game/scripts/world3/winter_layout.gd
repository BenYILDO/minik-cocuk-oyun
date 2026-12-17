extends RefCounted
## Ada 3 "Kartopu Adası" (map id "winter") fixed layout. Pure data, no nodes: features (cafe, sled, snowman,
## penguins, story) preload this instead of guessing coordinates.
##   const WL := preload("res://scripts/world3/winter_layout.gd")
##   WL.CAFE -> Vector2(-8, 12)   (x = east, y = world z / south), ground height: GameState.ground_y(x, z)
## Source: docs/HIKAYE.md 4.7 + img/ada3_plan_gemini.jpeg.

const MAP_ID := "winter"

# ---- terrain shape (superellipse island, see world3_builder.gd)
const N := 56
const CELL := 2.0
const ORIGIN := -56.0
const R := 55.0
const WATER_Y := -0.4
const BANK_H := 1.0

# ---- arrival
const PIER_X := 0.0
const PIER_Z0 := 44.0
const PIER_LEN := 10.0
const BOAT_SPOT := Vector3(0.0, -0.4, 56.4)
const SPAWN := Vector2(0, 38)

# ---- cafe square (flat r14)
const SQUARE := Vector2(0, 16)
const SQUARE_R := 14.0
const CAFE := Vector2(-8, 11)          # Sıcak Kafe (door faces +z, the square)
const CAFE_DOOR := Vector2(-8, 14.6)
const BAKERY := Vector2(8, 11)         # Fırın
const BAKERY_DOOR := Vector2(8, 14.6)
const FESTIVAL_TREE := Vector2(0, 19)
const MARKET := Vector2(10, 24)        # Kış Pazarı tezgâhı
const SQUARE_LAMPS: Array = [Vector2(-5, 7), Vector2(5, 7), Vector2(-7, 27), Vector2(7, 27)]
const SQUARE_BENCHES: Array = [Vector2(-6, 21), Vector2(6, 21)]

# ---- west / east of the square
const GREENHOUSE := Vector2(-26, 20)
const GREENHOUSE_SIZE := Vector2(10, 8)
## 6 raised beds south of the greenhouse (farm_winter plots can sit on these)
const GREENHOUSE_PLOTS: Array = [Vector2(-30, 28), Vector2(-26, 28), Vector2(-22, 28),
	Vector2(-30, 32), Vector2(-26, 32), Vector2(-22, 32)]
const SNOWMAN_GARDEN := Vector2(24, 22)
const SNOWMAN_GARDEN_R := 7.0
const SNOWMAN_PEDESTALS: Array = [Vector2(20, 19), Vector2(24, 18), Vector2(28, 19), Vector2(21, 25), Vector2(27, 25)]

# ---- frozen lake + penguin cove
const LAKE := Vector2(30, -6)
const LAKE_R := 12.0
const ICE_HOLES: Array = [Vector2(25, -11), Vector2(30, 0)]
const PENGUIN_COVE := Vector2(39, 1)

# ---- pine forest + forester cabin
const FOREST := Vector2(-32, -6)
const FOREST_R := 16.0
const CABIN := Vector2(-25, -12)
const WOOD_PILES: Array = [Vector2(-21, -9), Vector2(-28, -16)]

# ---- sled hill (top 12 m above sea, run goes south along x = 0)
const SLED_TOP := Vector2(0, -38)
const SLED_HILL_H := 11.0
const SLED_START := Vector2(0, -34)
const SLED_FINISH := Vector2(0, -12)
const SLED_WIDTH := 10.0
## 8 slalom flags, alternating sides (x offset), from top to bottom
const SLED_FLAGS: Array = [Vector2(-2.6, -31), Vector2(2.6, -28), Vector2(-2.6, -25), Vector2(2.6, -22),
	Vector2(-2.6, -19.5), Vector2(2.6, -17), Vector2(-2.6, -15), Vector2(2.6, -13.5)]

# ---- north-west cape: grandma Deniz's house + north lighthouse
const NINE_HOUSE := Vector2(-31, -37)
const NINE_DOOR := Vector2(-31, -33.6)
const LIGHTHOUSE := Vector2(-41, -40)
const CAPE := Vector2(-36, -38)
const CAPE_R := 8.0

# ---- north-east viewing terrace (northern lights spot)
const TERRACE := Vector2(34, -36)
const TERRACE_R := 6.0
const MINE := Vector2(18,-29)
const CAVERN := Vector3(240,1,0)

## Road ring (polyline segments, 3 m wide packed snow).
const PATHS: Array = [
	[Vector2(21,-19),MINE],
	[Vector2(0, 44), Vector2(0, 30)],
	[Vector2(0, 30), Vector2(0, 4)],
	[Vector2(-6, 22), Vector2(-20, 22)],
	[Vector2(6, 22), Vector2(17, 22)],
	[Vector2(0, 4), Vector2(-7, -3)],
	[Vector2(-7, -3), Vector2(-20, -10)],
	[Vector2(0, 4), Vector2(7, -3)],
	[Vector2(7, -3), Vector2(17, -5)],
	[Vector2(0, 4), Vector2(0, -11)],
	[Vector2(-7, -3), Vector2(-11, -15)],
	[Vector2(-11, -15), Vector2(-20, -27)],
	[Vector2(-20, -27), Vector2(-29, -32)],
	[Vector2(17, -5), Vector2(21, -19)],
	[Vector2(21, -19), Vector2(31, -31)],
	[Vector2(-20, -10), Vector2(-18, 8)],
	[Vector2(-18, 8), Vector2(-8, 18)],
]

## Interaction points for features that come later (cafe, sled, snowman, penguins, story). The world builds a
## placeholder Interactable at each one (group "winter_placeholder", meta "spot_id"); a feature that implements
## a spot frees the placeholder:  for n in get_tree().get_nodes_in_group("winter_placeholder"): if n.get_meta("spot_id") == "cafe": n.queue_free()
const SPOTS: Dictionary = {
	"cafe": {"pos": Vector2(-8, 15.2), "prompt": "Sıcak Kafe", "icon": "shop", "radius": 2.4,
		"text": "Fındık Teyze kapıda. Deniz Nine’ye giden yolu ona sorabilirsin."},
	"bakery": {"pos": Vector2(8, 15.2), "prompt": "Fırın", "icon": "gift", "radius": 2.4,
		"text": "Fırıncı Bora'nın fırını. Mis gibi kek kokusu geliyor!"},
	"market": {"pos": Vector2(10, 26), "prompt": "Kış Pazarı", "icon": "shop", "radius": 2.2,
		"text": "Tarçın, kakao ve sıcacık çörek kokusu bütün meydana yayılıyor."},
	"festival_tree": {"pos": Vector2(0, 22.5), "prompt": "Festival çamı", "icon": "star", "radius": 2.2,
		"text": "Kocaman bir festival çamı! Fenerler yanınca burada şenlik olacak."},
	"greenhouse": {"pos": Vector2(-26, 24.8), "prompt": "Sera", "icon": "sprout", "radius": 2.4,
		"text": "Sıcacık bir sera. Kakao burada büyüyecek."},
	"snowman": {"pos": Vector2(24, 28.5), "prompt": "Kardan Adam Bahçesi", "icon": "star", "radius": 2.4,
		"text": "Bu kardan adamın burnu bizim tarladaki havuçlara benziyor!"},
	"ice_hole_1": {"pos": Vector2(25, -11), "prompt": "Buz deliği", "icon": "fish_levrek", "radius": 2.0,
		"text": "Buzun altında gümüş gibi parlayan balıklar yüzüyor."},
	"ice_hole_2": {"pos": Vector2(30, 0), "prompt": "Buz deliği", "icon": "fish_levrek", "radius": 2.0,
		"text": "Buzun altında gümüş gibi parlayan balıklar yüzüyor."},
	"penguins": {"pos": Vector2(37, 1), "prompt": "Penguenler", "icon": "heart", "radius": 3.0,
		"text": "Penguenler el sallıyor! Balık getirirsen dans ederler."},
	"cabin": {"pos": Vector2(-25, -8.6), "prompt": "Ormancı kulübesi", "icon": "house", "radius": 2.4,
		"text": "Ormancı Ayaz Dede'nin kulübesi. Ocağa odun taşımana yardım edecek."},
	"sled_top": {"pos": Vector2(0, -35.5), "prompt": "Kızak", "icon": "trophy", "radius": 2.6,
		"text": "Bu tepeden bütün ada görünüyor. Kuzey Feneri’ni bulabildin mi?"},
	"nine": {"pos": Vector2(-31, -33.2), "prompt": "Deniz Nine'nin evi", "icon": "heart", "radius": 2.4,
		"text": "Deniz Nine'nin evi. Kapıda tatlı bir kurabiye kokusu var."},
	"lighthouse": {"pos": Vector2(-39, -37.4), "prompt": "Kuzey Feneri", "icon": "star", "radius": 2.6,
		"text": "Kuzey Feneri sönük. Deniz Nine ile birlikte yakacağız!"},
	"telescope": {"pos": Vector2(36, -37), "prompt": "Dürbünle bak", "icon": "star", "radius": 2.2,
		"text": "Dürbünden bakınca uzakta Sonbahar Limanı görünüyor!"},
}

## Named regions: the world emits GameState event "reach" {place} the first time the player walks in.
const PLACES: Dictionary = {
	"square3": [SQUARE, 9.0],
	"lake3": [LAKE, 13.0],
	"sled_top3": [SLED_TOP, 6.0],
	"forest3": [CABIN, 7.0],
	"cape3": [CAPE, 8.0],
	"terrace3": [TERRACE, 6.0],
	"greenhouse3": [GREENHOUSE, 7.0],
	"snowman3": [SNOWMAN_GARDEN, 7.0],
}


static func v3(p: Vector2, y: float = 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)
