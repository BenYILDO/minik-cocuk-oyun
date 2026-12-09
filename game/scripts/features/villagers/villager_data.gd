extends RefCounted
## Villager definitions, daily routines and dialogue lines (Turkish).
## Routine steps (Dictionaries):
##   {t:"do", n:<graph node>, s:<Vector2 world spot, optional>, yaw:<facing>, a:<action>, d:<seconds>}
##       actions: farm (hoe + pick), water (can + pick), sell, sit, stand, play, gaze, talk
##   {t:"go", n:<node>}                 walk to a node
##   {t:"home", d:<seconds inside>}     walk to the own house door, go in, wait, come out
##   {t:"basket", on:<bool>}            pick up / drop the produce basket


const TIPS: Array = [
	"Domatesler 50 saniyede büyür!",
	"Pazarda ürünlerini satabilirsin.",
	"Evini büyütünce yeni ada açılır!",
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
				{"t": "do", "n": "FA", "s": Vector2(51.4, 35.4), "yaw": 0.0, "a": "water", "d": 50.0},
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
				{"t": "do", "n": "FB", "s": Vector2(30.0, 52.2), "yaw": 0.0, "a": "farm", "d": 60.0},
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
