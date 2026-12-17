extends RefCounted
## Villager definitions, daily routines and dialogue lines (Turkish).
## Routine steps (Dictionaries):
##   {t:"do", n:<graph node>, s:<Vector2 world spot, optional>, yaw:<facing>, a:<action>, d:<seconds>}
##       actions: farm (hoe + pick), water (can + pick), sell, sit, stand, play, gaze, talk
##   {t:"go", n:<node>}                 walk to a node
##   {t:"home", d:<seconds inside>}     walk to the own house door, go in, wait, come out
##   {t:"basket", on:<bool>}            pick up / drop the produce basket


const TIPS: Array = [
	"Domatesler 55 saniyede büyür!",
	"Tarlanın batısında meyve ağaçları var!",
	"İkinci çiftçi seviyesinde kovan kurabilirsin!",
	"Pazarda ürünlerini satabilirsin.",
	"Kayığını yapınca yeni adaya yelken açarsın!",
	"Havuç çabuk büyür, sadece 30 saniye!",
	"Su kovasını pompadan doldurabilirsin.",
	"Köpeğine her gün su vermeyi unutma!",
	"Çiftlikte 12 tarla var, hepsini aç!",
	"Karpuz sonbahar adasında yetişir.",
	"Arabayla çok hızlı gidebilirsin!",
	"Mutlu bir çiftçi, bol ürün demektir.",
]

const GREET: Array = ["Merhaba!", "Günaydın!", "Hoş geldin!", "Selam, küçük çiftçi!", "Nasılsın?"]

const ACTIVITY: Dictionary = {
	"farming": ["Tarlada çalışıyorum, bak ne güzel bir gün!", "Toprağı çapalıyorum. Sebzeler büyüsün!"],
	"watering": ["Fidanlara su veriyorum. Susamışlar!", "Su içen bitkiler çabuk büyür."],
	"selling": ["Taze sebzeler! Yarın yine gel.", "Pazar bugün çok güzel!"],
	"sitting": ["Biraz dinleniyorum. Sen de otur!", "Bu bank çok rahat."],
	"playing": ["Hadi oyun oynayalım!", "Kaydırakta çok eğleniyorum!"],
	"gazing": ["Yel değirmeni ne güzel dönüyor!", "Rüzgar bugün tam kıvamında."],
	"walking": ["Bir yere yetişiyorum ama sana vaktim var!", "Yürüyüş sağlığa iyi gelir."],
	"idle": ["Güzel bir gün, değil mi?", "Meydanda hava çok güzel."],
}

# Houses (Layout.HOUSES index): 0 (34,-13), 1 (48,-13), 2 (62,-13), 3 (34,13), 4 (48,13)

static func villagers() -> Array:
	return [
		{"name": "Ayşe Teyze", "house": 0, "speed": 1.6, "scale": 1.0, "role": "farmer",
			"spec": {"skin": Color(1.0, 0.8, 0.64), "hair": Color(0.35, 0.2, 0.1), "hair_style": "bun", "shirt": Color(0.9, 0.35, 0.45),
				"pants": Color(0.35, 0.3, 0.5), "dress": true, "skirt": Color(0.45, 0.35, 0.65), "hat": "straw", "hat_col": Color(0.95, 0.82, 0.4), "bw": 1.1},
			"tool": "hoe", "personal": ["Tarlamın domatesleri bu yıl harika!", "Evde börek yaptım, sonra gel!"],
			"steps": [
				{"t": "do", "n": "FA", "s": Vector2(46.6, 35.4), "yaw": 0.0, "a": "farm", "d": 55.0},
				{"t": "basket", "on": true},
				{"t": "do", "n": "mkF", "s": Vector2(14.3, -8.2), "yaw": PI * 0.5, "a": "sell", "d": 18.0},
				{"t": "do", "n": "bench5", "a": "sit", "d": 25.0},
				{"t": "home", "d": 25.0},
			]},
		{"name": "Selin", "house": 2, "speed": 1.7, "scale": 0.95, "role": "farmer",
			"spec": {"skin": Color(0.96, 0.74, 0.58), "hair": Color(0.15, 0.1, 0.08), "hair_style": "long", "shirt": Color(0.35, 0.7, 0.45),
				"pants": Color(0.25, 0.4, 0.7), "hat": "straw", "hat_col": Color(0.96, 0.85, 0.5)},
			"tool": "can", "personal": ["Fidanlara her sabah su veririm.", "Büyüyünce ben de çiftçi olacağım... aa, zaten çiftçiyim!"],
			"steps": [
				{"t": "do", "n": "FA", "s": Vector2(51.4, 35.4), "yaw": 0.0, "a": "water", "d": 38.0},
				{"t": "do", "n": "orchard", "s": Vector2(25.2,39), "yaw": -PI*0.5, "a": "water", "d": 12.0},
				{"t": "basket", "on": true},
				{"t": "do", "n": "mkF", "s": Vector2(14.3, -9.8), "yaw": PI * 0.5, "a": "sell", "d": 16.0},
				{"t": "do", "n": "bench1", "a": "sit", "d": 20.0},
				{"t": "home", "d": 25.0},
			]},
		{"name": "Mehmet Amca", "house": 1, "speed": 1.5, "scale": 1.05, "role": "farmer",
			"spec": {"skin": Color(0.9, 0.68, 0.5), "hair": Color(0.25, 0.2, 0.18), "hair_style": "short", "shirt": Color(0.3, 0.55, 0.8),
				"pants": Color(0.45, 0.35, 0.25), "hat": "straw", "hat_col": Color(0.92, 0.78, 0.38), "mustache": true, "bw": 1.15},
			"tool": "hoe", "personal": ["Bu toprak altın değerinde!", "Havuç ektim, tavşanlardan korkuyorum."],
			"steps": [
				{"t": "do", "n": "FB", "s": Vector2(30.0, 52.2), "yaw": 0.0, "a": "farm", "d": 50.0},
				{"t": "do", "n": "beehive", "s": Vector2(25.2,49), "yaw": -PI*0.5, "a": "stand", "d": 10.0},
				{"t": "basket", "on": true},
				{"t": "do", "n": "mkF", "s": Vector2(14.3, -8.2), "yaw": PI * 0.5, "a": "sell", "d": 18.0},
				{"t": "go", "n": "sqS"},
				{"t": "do", "n": "sqS", "s": Vector2(3.0, 10.0), "yaw": PI, "a": "talk", "d": 12.0},
				{"t": "home", "d": 30.0},
			]},
		{"name": "Fatma Nine", "house": 2, "speed": 1.0, "scale": 0.92, "role": "grandma",
			"spec": {"skin": Color(0.95, 0.76, 0.62), "hair": Color(0.9, 0.9, 0.92), "hair_style": "bun", "shirt": Color(0.65, 0.4, 0.75),
				"pants": Color(0.5, 0.3, 0.55), "dress": true, "skirt": Color(0.5, 0.3, 0.6), "hat": "scarf", "hat_col": Color(0.95, 0.75, 0.3),
				"bw": 1.2, "brow": Color(0.85, 0.85, 0.88)},
			"tool": "cane", "stoop": 0.16, "personal": ["Ben senin yaşındayken burası orman gibiydi.", "Torunlarım nerede, gördün mü?"],
			"steps": [
				{"t": "home", "d": 14.0},
				{"t": "do", "n": "bench2", "a": "sit", "d": 40.0},
				{"t": "do", "n": "sqNW", "s": Vector2(-6.0, -6.0), "yaw": PI * 0.75, "a": "talk", "d": 12.0},
				{"t": "do", "n": "bench7", "a": "sit", "d": 40.0},
				{"t": "home", "d": 25.0},
			]},
		{"name": "Ali Dede", "house": 1, "speed": 1.1, "scale": 1.0, "role": "grandpa",
			"spec": {"skin": Color(0.88, 0.66, 0.5), "hair": Color(0.92, 0.92, 0.94), "hair_style": "tufts", "shirt": Color(0.55, 0.5, 0.4),
				"pants": Color(0.35, 0.35, 0.4), "hat": "flat", "hat_col": Color(0.45, 0.45, 0.5), "mustache": true,
				"mustache_col": Color(0.95, 0.95, 0.95), "brow": Color(0.9, 0.9, 0.92), "bw": 1.1},
			"tool": "cane", "stoop": 0.2, "personal": ["Yel değirmeni benden yaşlıdır!", "Eskiden buralar hep tarlaydı."],
			"steps": [
				{"t": "do", "n": "bench6", "a": "sit", "d": 35.0},
				{"t": "do", "n": "wm", "s": Vector2(58.0, -58.3), "yaw": -PI * 0.2, "a": "gaze", "d": 30.0},
				{"t": "do", "n": "bench0", "a": "sit", "d": 30.0},
				{"t": "home", "d": 30.0},
			]},
		{"name": "Zeynep", "house": 0, "speed": 2.0, "scale": 0.72, "role": "kid",
			"spec": {"skin": Color(1.0, 0.82, 0.68), "hair": Color(0.25, 0.14, 0.08), "hair_style": "braids", "shirt": Color(0.98, 0.5, 0.7),
				"pants": Color(0.98, 0.5, 0.7), "dress": true, "skirt": Color(0.98, 0.75, 0.85), "kid": true, "head": 1.15, "shoe": Color(0.9, 0.3, 0.4)},
			"personal": ["Salıncakta çok yükseğe çıktım!", "Ayşe Teyze benim annem!"],
			"steps": [
				{"t": "do", "n": "pg", "s": Vector2(72.5, -10.0), "yaw": PI * 0.5, "a": "play", "d": 40.0},
				{"t": "do", "n": "sqE", "s": Vector2(5.0, -3.0), "yaw": -PI * 0.5, "a": "play", "d": 25.0},
				{"t": "do", "n": "pg", "s": Vector2(77.5, -9.5), "yaw": -PI * 0.5, "a": "play", "d": 35.0},
				{"t": "home", "d": 20.0},
			]},
		{"name": "Can", "house": 3, "speed": 2.1, "scale": 0.75, "role": "kid",
			"spec": {"skin": Color(0.95, 0.76, 0.58), "hair": Color(0.2, 0.12, 0.06), "hair_style": "spiky", "shirt": Color(0.95, 0.75, 0.2),
				"pants": Color(0.3, 0.5, 0.85), "kid": true, "head": 1.15, "shoe": Color(0.95, 0.95, 0.95)},
			"personal": ["Seninle yarışırız, hazır mısın?", "Top oynamayı çok seviyorum!"],
			"steps": [
				{"t": "do", "n": "sqSE", "s": Vector2(5.0, 6.0), "yaw": 0.5, "a": "play", "d": 30.0},
				{"t": "do", "n": "pg", "s": Vector2(75.0, -9.5), "yaw": PI, "a": "play", "d": 40.0},
				{"t": "home", "d": 20.0},
			]},
		{"name": "Deniz", "house": 4, "speed": 2.0, "scale": 0.7, "role": "kid",
			"spec": {"skin": Color(0.8, 0.58, 0.42), "hair": Color(0.1, 0.07, 0.05), "hair_style": "curly", "shirt": Color(0.3, 0.8, 0.8),
				"pants": Color(0.9, 0.4, 0.3), "kid": true, "head": 1.18, "hat": "beanie", "hat_col": Color(0.9, 0.3, 0.35)},
			"personal": ["Bir gün astronot olacağım!", "Kaydırak en sevdiğim yer."],
			"steps": [
				{"t": "do", "n": "sqSW", "s": Vector2(-5.0, 5.0), "yaw": -0.7, "a": "play", "d": 30.0},
				{"t": "do", "n": "bench1", "a": "sit", "d": 18.0},
				{"t": "do", "n": "pg", "s": Vector2(74.0, -9.0), "yaw": 0.3, "a": "play", "d": 35.0},
				{"t": "home", "d": 20.0},
			]},
		{"name": "Elif", "house": 3, "speed": 1.6, "scale": 1.12, "role": "seller", "spawn": "first",
			"spec": {"skin": Color(0.98, 0.78, 0.62), "hair": Color(0.45, 0.25, 0.1), "hair_style": "bun", "shirt": Color(0.98, 0.98, 0.95),
				"pants": Color(0.3, 0.65, 0.35), "apron": Color(0.3, 0.7, 0.4), "dress": true, "skirt": Color(0.3, 0.65, 0.35)},
			"personal": ["Pazarın en taze sebzeleri bende!", "Domatesler bugün çok tatlı."],
			"steps": [
				{"t": "do", "n": "mkS", "s": Vector2(16.25, -9.2), "yaw": -PI * 0.5, "a": "sell", "d": 110.0},
				{"t": "do", "n": "bench4", "a": "sit", "d": 25.0},
				{"t": "home", "d": 20.0},
			]},
		{"name": "Murat Usta", "house": 4, "speed": 1.7, "scale": 1.08, "role": "worker",
			"spec": {"skin": Color(0.9, 0.7, 0.52), "hair": Color(0.15, 0.1, 0.08), "hair_style": "short", "shirt": Color(0.9, 0.55, 0.15),
				"pants": Color(0.2, 0.3, 0.55), "hat": "cap", "hat_col": Color(0.2, 0.45, 0.75), "beard": true, "mustache_col": Color(0.2, 0.14, 0.1), "bw": 1.25, "overall": Color(0.2, 0.3, 0.55)},
			"personal": ["Ustalık işi, sabır ister.", "Her şeyi tamir ederim, vallahi!"],
			"steps": [
				{"t": "do", "n": "ssF", "s": Vector2(14.4, 9.0), "yaw": PI * 0.5, "a": "talk", "d": 14.0},
				{"t": "go", "n": "sqSW"},
				{"t": "do", "n": "sqNW", "s": Vector2(-6.0, -4.0), "yaw": 0.0, "a": "stand", "d": 10.0},
				{"t": "do", "n": "bench3", "a": "sit", "d": 30.0},
				{"t": "home", "d": 25.0},
			]},
	]


# ================================================================ other islands (HIKAYE 3.2, 4.5)
## Waypoint graph per map (Ada 1 keeps its hand-built graph in villagers.gd).
##   nodes: name -> Vector2, links: [[a, b], ...], homes: [[Vector2 house centre, yaw], ...]
## World markers named "villager_home_<i>" (world2/world3 builders) override the default homes; with no
## homes at all, "home" routine steps become a short "stand" in the village (no door to vanish into).
const GRAPH_AUTUMN := {
	"nodes": {
		"dock": Vector2(0, 46), "sp": Vector2(2, 32), "fe": Vector2(16, 22), "gw": Vector2(27, 14),
		"past": Vector2(36, 15), "trough": Vector2(42.5, 10.5), "bn": Vector2(39, 5),
		"fw": Vector2(-14, 24), "fnw": Vector2(-16, 4), "smoke": Vector2(-22, -7), "hall": Vector2(-40, -8),
		"vs": Vector2(-32, -16), "well": Vector2(-38, -22), "yard": Vector2(-42, -36),
		"or1": Vector2(-8, -20), "or2": Vector2(12, -28), "apple": Vector2(28, -32),
		"mkt": Vector2(-13.5, 44), "quay": Vector2(-27, 45.5), "pier0": Vector2(-38, 49.5), "pierE": Vector2(-38, 62.5),
		"lh": Vector2(-43, 38), "be1": Vector2(18, 40), "beach": Vector2(33, 37),
	},
	"links": [["dock", "sp"], ["sp", "fe"], ["fe", "gw"], ["gw", "past"], ["past", "trough"], ["past", "bn"],
		["sp", "fw"], ["fw", "fnw"], ["fnw", "smoke"], ["smoke", "vs"], ["vs", "well"], ["smoke", "hall"],
		["hall", "vs"], ["well", "yard"], ["fnw", "or1"], ["or1", "or2"], ["or2", "apple"], ["dock", "mkt"],
		["fw", "mkt"], ["mkt", "quay"], ["quay", "pier0"], ["pier0", "pierE"], ["quay", "lh"], ["sp", "be1"],
		["be1", "beach"]],
	"homes": [[Vector2(-33.5, -19.5), -2.36], [Vector2(-46.5, -19.5), 2.36], [Vector2(-46.5, -32.5), 0.79],
		[Vector2(-33.5, -32.5), -0.79]],
	"pier": [Vector2(-39.3, 51.5), Vector2(-36.7, 65.5)],
}

const GRAPH_WINTER := {
	"nodes": {
		"dock": Vector2(0, 40), "sqS": Vector2(0, 26), "sqW": Vector2(-8, 19), "sqE": Vector2(8, 19), "sqN": Vector2(0, 8),
		"cafe": Vector2(-8, 16), "bakery": Vector2(8, 16), "stall": Vector2(10, 22), "green": Vector2(-20, 22),
		"snow": Vector2(22, 22), "lake": Vector2(22, -2), "forest": Vector2(-24, -9), "sled": Vector2(3, -11),
		"nine": Vector2(-32, -33), "view": Vector2(31, -32),
	},
	"links": [["dock", "sqS"], ["sqS", "sqW"], ["sqS", "sqE"], ["sqW", "cafe"], ["sqE", "bakery"], ["sqE", "stall"],
		["sqW", "green"], ["sqE", "snow"], ["sqW", "sqN"], ["sqE", "sqN"], ["sqN", "sled"], ["snow", "lake"],
		["sled", "lake"], ["sqW", "forest"], ["forest", "nine"], ["lake", "view"]],
	"homes": [],
}

const TIPS_AUTUMN: Array = [
	"Sabahları iskelede balıklar çok aç olur!",
	"Tütsühanede balıklar füme olur.",
	"Elma ağacına dokun, elmalar düşsün!",
	"Gemiler limana yük almaya gelir.",
	"Fener yanarsa kayıklar yolunu bulur.",
	"Karides yem büyük balıkları çeker.",
]
const TIPS_WINTER: Array = [
	"Kafede sıcak çikolata çok sevilir!",
	"Kızakla tepeden kaymayı dene!",
	"Kardan adamın burnu havuçtan olur.",
	"Kuzey Feneri'ni birlikte yakalım!",
]

static func graph_for(map_id: String) -> Dictionary:
	match map_id:
		"autumn": return GRAPH_AUTUMN
		"winter": return GRAPH_WINTER
	return {}


static func tips_for(map_id: String) -> Array:
	match map_id:
		"autumn": return TIPS_AUTUMN
		"winter": return TIPS_WINTER
	return TIPS


## Villagers of a map. "id" is used by the talk {who} quest event; "stationary" ones never leave their spot.
static func villagers_for(map_id: String) -> Array:
	match map_id:
		"autumn": return _autumn()
		"winter": return _winter()
	return villagers()


## Villagers that hand out daily requests on that map (kids get playful ones).
static func request_villagers(map_id: String) -> Array:
	match map_id:
		"autumn": return ["Rıza Dede", "Memur Selin", "Ayten", "Kaan"]
		"winter": return ["Fındık Teyze", "Fırıncı Bora", "Kızakçı Elif", "Ayaz Dede"]
	return []


static func _autumn() -> Array:
	return [
		{"name": "Rıza Dede", "id": "riza", "house": 0, "speed": 1.0, "scale": 1.0, "role": "grandpa",
			"spec": {"skin": Color(0.88, 0.64, 0.48), "hair": Color(0.92, 0.92, 0.94), "hair_style": "tufts", "shirt": Color(0.2, 0.35, 0.6),
				"pants": Color(0.35, 0.3, 0.25), "hat": "flat", "hat_col": Color(0.15, 0.2, 0.35), "beard": true,
				"mustache_col": Color(0.95, 0.95, 0.95), "brow": Color(0.9, 0.9, 0.92), "bw": 1.15},
			"tool": "cane", "stoop": 0.14,
			"personal": ["Balık sabırlı olanı sever, evlat.", "Bir keresinde çizme tuttum, hâlâ gülerim!"],
			"steps": [
				{"t": "do", "n": "pierE", "s": Vector2(-38.0, 63.5), "yaw": 0.0, "a": "gaze", "d": 70.0},
				{"t": "do", "n": "well", "s": Vector2(-37.0, -23.5), "yaw": PI, "a": "talk", "d": 25.0},
				{"t": "home", "d": 25.0},
			]},
		{"name": "Memur Selin", "id": "selin", "house": 1, "speed": 1.6, "scale": 0.98, "role": "worker",
			"spec": {"skin": Color(0.98, 0.78, 0.62), "hair": Color(0.2, 0.12, 0.08), "hair_style": "long", "shirt": Color(0.95, 0.95, 0.98),
				"pants": Color(0.15, 0.25, 0.5), "hat": "cap", "hat_col": Color(0.15, 0.25, 0.5), "overall": Color(0.15, 0.25, 0.5)},
			"personal": ["Gemiler tam vaktinde gelir, düdüğümü duydun mu?", "Liman düzenli olunca herkes mutlu."],
			"steps": [
				{"t": "do", "n": "quay", "s": Vector2(-25.5, 46.5), "yaw": PI, "a": "stand", "d": 50.0},
				{"t": "do", "n": "pier0", "s": Vector2(-36.5, 49.0), "yaw": 0.0, "a": "gaze", "d": 15.0},
				{"t": "do", "n": "hall", "s": Vector2(-41.0, -6.5), "yaw": -PI * 0.5, "a": "talk", "d": 20.0},
				{"t": "home", "d": 20.0},
			]},
		{"name": "Ayten", "id": "ayten", "house": 2, "speed": 1.7, "scale": 1.0, "role": "farmer",
			"spec": {"skin": Color(0.96, 0.74, 0.58), "hair": Color(0.4, 0.22, 0.1), "hair_style": "braids", "shirt": Color(0.95, 0.6, 0.25),
				"pants": Color(0.4, 0.5, 0.3), "dress": true, "skirt": Color(0.45, 0.6, 0.3), "hat": "scarf", "hat_col": Color(0.9, 0.3, 0.35)},
			"tool": "can", "personal": ["Kuzular bugün çok yaramaz!", "İneğim Sarıkız'a şarkı söylüyorum."],
			"steps": [
				{"t": "do", "n": "trough", "s": Vector2(42.0, 10.0), "yaw": PI * 0.5, "a": "water", "d": 40.0},
				{"t": "do", "n": "past", "s": Vector2(36.0, 16.0), "yaw": 0.0, "a": "gaze", "d": 30.0},
				{"t": "do", "n": "well", "s": Vector2(-39.0, -21.0), "yaw": -PI * 0.5, "a": "talk", "d": 15.0},
				{"t": "home", "d": 20.0},
			]},
		{"name": "Kaan", "id": "kaan", "house": 3, "speed": 2.1, "scale": 0.74, "role": "kid",
			"spec": {"skin": Color(0.92, 0.7, 0.52), "hair": Color(0.15, 0.1, 0.06), "hair_style": "spiky", "shirt": Color(0.25, 0.7, 0.9),
				"pants": Color(0.95, 0.75, 0.2), "kid": true, "head": 1.15, "shoe": Color(0.95, 0.3, 0.3)},
			"personal": ["Saklambaçta beni kimse bulamaz!", "Kumsalda deniz kabuğu topluyorum."],
			"steps": [
				{"t": "do", "n": "beach", "s": Vector2(34.0, 38.5), "yaw": 0.3, "a": "play", "d": 40.0},
				{"t": "do", "n": "well", "s": Vector2(-36.5, -21.0), "yaw": -0.8, "a": "play", "d": 30.0},
				{"t": "do", "n": "apple", "s": Vector2(29.0, -33.0), "yaw": 0.0, "a": "play", "d": 25.0},
				{"t": "home", "d": 15.0},
			]},
		{"name": "Feyyaz Dede", "id": "feyyaz", "house": 0, "speed": 0.9, "scale": 0.98, "role": "grandpa", "stationary": true,
			"spec": {"skin": Color(0.9, 0.7, 0.55), "hair": Color(0.85, 0.85, 0.88), "hair_style": "short", "shirt": Color(0.2, 0.25, 0.4),
				"pants": Color(0.2, 0.22, 0.3), "hat": "cap", "hat_col": Color(0.1, 0.15, 0.3), "mustache": true,
				"mustache_col": Color(0.92, 0.92, 0.94), "brow": Color(0.9, 0.9, 0.92)},
			"tool": "cane", "stoop": 0.12,
			"personal": ["Lambanın camı nerede kalmıştı? Unuttum yine!", "Fener yanınca deniz gülümser."],
			"steps": [{"t": "do", "n": "lh", "s": Vector2(-43.5, 39.0), "yaw": -0.8, "a": "stand", "d": 120.0}]},
		{"name": "Usta Kemal", "id": "kemal", "house": 0, "speed": 1.5, "scale": 1.1, "role": "worker", "stationary": true,
			"spec": {"skin": Color(0.86, 0.64, 0.46), "hair": Color(0.12, 0.08, 0.06), "hair_style": "short", "shirt": Color(0.85, 0.3, 0.2),
				"pants": Color(0.3, 0.3, 0.35), "hat": "beanie", "hat_col": Color(0.95, 0.6, 0.15), "beard": true,
				"mustache_col": Color(0.15, 0.1, 0.08), "bw": 1.3, "overall": Color(0.3, 0.3, 0.35)},
			"personal": ["Tak tak tak! Kayık yapmak en güzel iş!", "Kabinli kayıkla buzlu sulara bile gidilir."],
			"steps": [{"t": "do", "n": "yard", "s": Vector2(-42.5, -37.0), "yaw": -PI * 0.75, "a": "stand", "d": 120.0}]},
	]


static func _winter() -> Array:
	return [
		{"name": "Fındık Teyze", "id": "findik", "house": 0, "speed": 1.3, "scale": 1.02, "role": "seller", "stationary": true,
			"spec": {"skin": Color(0.98, 0.78, 0.62), "hair": Color(0.55, 0.3, 0.12), "hair_style": "bun", "shirt": Color(0.85, 0.3, 0.3),
				"pants": Color(0.45, 0.25, 0.2), "apron": Color(0.98, 0.95, 0.88), "dress": true, "skirt": Color(0.6, 0.3, 0.25), "bw": 1.15},
			"personal": ["Gel, ısın biraz! Kakao hazır.", "Sarılmak kalbi ısıtır!"],
			"steps": [{"t": "do", "n": "cafe", "s": Vector2(-8.0, 16.5), "yaw": 0.0, "a": "stand", "d": 120.0}]},
		{"name": "Fırıncı Bora", "id": "bora", "house": 0, "speed": 1.5, "scale": 1.08, "role": "worker",
			"spec": {"skin": Color(0.9, 0.7, 0.52), "hair": Color(0.25, 0.15, 0.1), "hair_style": "short", "shirt": Color(0.98, 0.98, 0.98),
				"pants": Color(0.35, 0.35, 0.4), "apron": Color(0.98, 0.95, 0.9), "mustache": true, "bw": 1.25},
			"personal": ["Fırının anahtarı neredeydi? Hep kaybediyorum!", "Simitler fırından yeni çıktı!"],
			"steps": [
				{"t": "do", "n": "bakery", "s": Vector2(8.0, 16.5), "yaw": 0.0, "a": "stand", "d": 60.0},
				{"t": "do", "n": "stall", "s": Vector2(10.5, 23.0), "yaw": PI, "a": "talk", "d": 30.0},
			]},
		{"name": "Kızakçı Elif", "id": "elif_k", "house": 0, "speed": 2.0, "scale": 0.8, "role": "kid",
			"spec": {"skin": Color(1.0, 0.82, 0.68), "hair": Color(0.85, 0.6, 0.25), "hair_style": "braids", "shirt": Color(0.95, 0.4, 0.6),
				"pants": Color(0.3, 0.35, 0.7), "kid": true, "head": 1.12, "hat": "beanie", "hat_col": Color(0.3, 0.75, 0.9)},
			"personal": ["Bugün rekor kıracağım!", "Kızağımı kırmızıya boyadım."],
			"steps": [
				{"t": "do", "n": "sled", "s": Vector2(4.0, -11.5), "yaw": PI, "a": "play", "d": 45.0},
				{"t": "do", "n": "snow", "s": Vector2(22.5, 21.0), "yaw": 0.4, "a": "play", "d": 30.0},
			]},
		{"name": "Ayaz Dede", "id": "ayaz", "house": 0, "speed": 1.0, "scale": 1.02, "role": "grandpa",
			"spec": {"skin": Color(0.88, 0.66, 0.5), "hair": Color(0.92, 0.92, 0.94), "hair_style": "tufts", "shirt": Color(0.3, 0.5, 0.3),
				"pants": Color(0.35, 0.28, 0.22), "hat": "beanie", "hat_col": Color(0.6, 0.2, 0.2), "beard": true,
				"mustache_col": Color(0.95, 0.95, 0.95), "brow": Color(0.9, 0.9, 0.92), "bw": 1.15},
			"tool": "cane", "stoop": 0.12, "personal": ["Kuşlar bana ormanın sırlarını anlatır.", "Ocağa odun lazım, kafe soğumasın."],
			"steps": [
				{"t": "do", "n": "forest", "s": Vector2(-24.5, -10.0), "yaw": 0.6, "a": "gaze", "d": 60.0},
				{"t": "do", "n": "cafe", "s": Vector2(-9.5, 18.0), "yaw": PI * 0.5, "a": "talk", "d": 20.0},
			]},
		{"name": "Deniz Nine", "id": "nine", "house": 0, "speed": 0.9, "scale": 0.95, "role": "grandma", "stationary": true,
			"spec": {"skin": Color(0.98, 0.8, 0.68), "hair": Color(0.85, 0.85, 0.88), "hair_style": "bun", "shirt": Color(1.0, 0.82, 0.15),
				"pants": Color(0.15, 0.2, 0.4), "hat": "beanie", "hat_col": Color(0.3, 0.5, 0.85), "glasses": true,
				"brow": Color(0.88, 0.88, 0.9), "shoe": Color(0.15, 0.2, 0.4), "bw": 1.1},
			"tool": "cane", "stoop": 0.1,
			"personal": ["Sonunda geldin, minik kaptan!", "Işık Yolu herkesi birbirine bağlar."],
			"steps": [{"t": "do", "n": "nine", "s": Vector2(-32.5, -34.0), "yaw": 0.4, "a": "stand", "d": 120.0}]},
	]
