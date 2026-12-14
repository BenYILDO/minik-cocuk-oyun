extends RefCounted
## Story data (HIKAYE 1): Deniz Nine's letters, map pieces, lighthouses, reach places. No class_name:
##   const SD := preload("res://scripts/features/story/story_data.gd")
## Save key "story": {letters:[int] (read), pending:[int] (to deliver), pieces:[int], lights:{island, autumn, winter}}

## Letters: max 2 short sentences, a big picture (icon) so a child who can't read still gets it.
const LETTERS: Dictionary = {
	1: {"title": "Deniz Nine'den Mektup", "icon": "star", "pic": "lighthouse",
		"text": "Fenerler söndü, tekneler yolu bulamıyor. Hasadını sat, kayığını yap ve ışıkları yakarak bana ulaş!"},
	2: {"title": "Haritanın İlk Parçası", "icon": "boat", "pic": "map",
		"text": "Eski sandıkta haritamın ilk parçasını buldun! Şimdi kendi kayığını yap."},
	3: {"title": "Sonbahar Limanı", "icon": "boat", "pic": "lighthouse",
		"text": "Sonbahar Limanı'na hoş geldin! Buranın feneri de söndü, Feyyaz Dede'ye yardım et."},
	4: {"title": "Fener Yandı!", "icon": "star", "pic": "map",
		"text": "Deniz Feneri yine parlıyor, ikinci parça senin! Kayığını büyüt, kuzeye yelken aç."},
	5: {"title": "Kartopu Adası", "icon": "heart", "pic": "snow",
		"text": "Fındık Teyze meydanda sana yolu gösterecek. Kuzey Feneri’nin yanında seni bekliyorum!"},
	6: {"title": "Işık Yolu Açıldı!", "icon": "trophy", "pic": "map",
		"text": "Üç fener de yanıyor, artık herkes birbirini ziyaret edebilir! İstediğin adada macerana devam et."},
}

## Map piece -> letter delivered with it.
const PIECE_LETTER := {1: 2, 2: 4, 3: 6}
## Arriving on a map for the first time -> letter.
const MAP_LETTER := {"autumn": 3, "winter": 5}
## Lighthouse per island (HIKAYE 1.4)
const LIGHT_NAMES := {"island": "İskele Feneri", "autumn": "Deniz Feneri", "winter": "Kuzey Feneri"}
const MAP_TITLES := {"island": "Ana Ada", "autumn": "Sonbahar Limanı", "winter": "Kartopu Adası"}

## reach {place} quest places per map: place id -> [centre Vector2, radius]
const PLACES: Dictionary = {
	"autumn": {"village2": [Vector2(-40, -26), 7.0], "lighthouse2": [Vector2(-48.5, 41.5), 6.0],
		"shipyard": [Vector2(-46, -42), 7.0], "viewpoint": [Vector2(0, -44), 6.0]},
	"winter": {"square3": [Vector2(0, 16), 9.0], "lighthouse3": [Vector2(-36, -38), 8.0],
		"sled_hill": [Vector2(0, -30), 7.0]},
}

## Pırpır's short hint lines (shown with the letter delivery / when tapping the map board).
const PIRPIR_LINES: Array = [
	"Pırpır! Bir mektup var!",
	"Gak gak! Nine sana yazdı!",
	"Pırpır geldi, mektup getirdi!",
]

## Map board on Ada 1 (in front of the player's lot, next to the mailbox).
const BOARD_POS := Vector2(58.8, 9.6)


static func letter(n: int) -> Dictionary:
	return LETTERS.get(n, {})


static func sentence_count(text: String) -> int:
	var n := 0
	for ch in [".", "!", "?"]:
		n += text.count(ch)
	# "..." counts once
	n -= text.count("...") * 2
	return n
