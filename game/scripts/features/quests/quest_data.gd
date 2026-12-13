extends RefCounted
## Static quest / reward / item-name data. No class_name: use
## const QD := preload("res://scripts/features/quests/quest_data.gd").
##
## Quest dict: {id, title, desc, event, filter:{key:value}, sum:"payload_key"(opt), count, coins,
##   item:{id,n}(opt), min_level:int(opt), state:[data_key, min](opt)}
## filter values starting with "~" mean "payload value contains".
## state = already satisfied if GameState data[data_key] >= min (for old saves).

const HarborData := preload("res://scripts/features/harbor/harbor_data.gd")

const MAIN: Array = [
	{"id": "m_walk", "title": "İlk Adımlar", "desc": "WASD veya joystick ile 30 metre yürü.",
		"event": "walk", "sum": "meters", "count": 30, "coins": 10},
	{"id": "m_jump", "title": "Zıpla Zıpla!", "desc": "5 kere zıpla.",
		"event": "jump", "count": 5, "coins": 10},
	{"id": "m_buy_seed", "title": "Tohum Zamanı", "desc": "Tohum tezgahından havuç tohumu al.",
		"event": "buy", "filter": {"item": "~carrot"}, "count": 1, "coins": 15},
	{"id": "m_plant", "title": "Minik Çiftçi", "desc": "Tarlaya 3 tohum ek.",
		"event": "plant", "count": 3, "coins": 15},
	{"id": "m_water", "title": "Susuz Kalmasın", "desc": "Ekinlere 3 kere su ver.",
		"event": "water", "count": 3, "coins": 15},
	{"id": "m_harvest", "title": "İlk Hasat", "desc": "3 ürün hasat et.",
		"event": "harvest", "sum": "count", "count": 3, "coins": 20},
	{"id": "m_sell", "title": "Pazar Günü", "desc": "Ürünlerini Pazar'da sat.",
		"event": "sell", "sum": "count", "count": 3, "coins": 25},
	{"id": "m_help", "title": "Komşuya Yardım", "desc": "Bir köylünün isteğini yerine getir. (Başında ! olan köylüyle konuş)",
		"event": "request_done", "count": 1, "coins": 30},
	{"id": "m_earn100", "title": "Cebim Doluyor", "desc": "Toplam 100 altın kazan.",
		"event": "coins_earned", "sum": "amount", "count": 100, "coins": 30},
	{"id": "m_field2", "title": "Yeni Tarla", "desc": "Çiftliğin arkasındaki Satılık Tarla'yı satın al (6 yeni yer).",
		"event": "field_buy", "count": 1, "coins": 60, "state": ["field2_owned", 1]},
	{"id": "m_house1", "title": "Ev Yapımı Başlıyor", "desc": "Evin temelini ve duvarlarını yaptır.",
		"event": "house_upgrade", "min_level": 1, "count": 1, "coins": 50, "state": ["house_level", 1]},
	{"id": "m_dog_buy", "title": "En Yakın Dost", "desc": "Evcil Hayvan Dükkanı'ndan bir köpek yavrusu al.",
		"event": "dog_buy", "count": 1, "coins": 40},
	{"id": "m_dog_feed", "title": "Karnı Doysun", "desc": "Köpeğini besle.",
		"event": "dog_feed", "count": 1, "coins": 20},
	{"id": "m_dog_pet", "title": "Sevgi Zamanı", "desc": "Köpeğini 5 kere sev.",
		"event": "dog_pet", "count": 5, "coins": 25},
	{"id": "m_doghouse", "title": "Köpek Evi", "desc": "Köpeğin için bir kulübe al.",
		"event": "doghouse_upgrade", "min_level": 1, "count": 1, "coins": 40, "state": ["doghouse_level", 1]},
	{"id": "m_house2", "title": "Çatı Zamanı", "desc": "Evine çatı yaptır (seviye 2).",
		"event": "house_upgrade", "min_level": 2, "count": 1, "coins": 80, "state": ["house_level", 2]},
	{"id": "m_car_buy", "title": "Vroom Vroom!", "desc": "Oto Galeri'den arabanı al.",
		"event": "car_buy", "count": 1, "coins": 60},
	{"id": "m_drive", "title": "Uzun Yol", "desc": "Arabayla 300 metre git.",
		"event": "drive", "sum": "meters", "count": 300, "coins": 80},
	{"id": "m_car_up", "title": "Daha Hızlı", "desc": "Arabanı geliştir.",
		"event": "car_upgrade", "min_level": 2, "count": 1, "coins": 100, "state": ["car_level", 2]},
	{"id": "m_house3", "title": "Kapı ve Pencereler", "desc": "Evini seviye 3'e yükselt.",
		"event": "house_upgrade", "min_level": 3, "count": 1, "coins": 150, "state": ["house_level", 3]},
	# ---- Bölüm 1 "Kendi Kayığım" (HIKAYE 2.3): kayıkhane -> parçalar -> kayık -> römork -> deniz -> yelken
	{"id": "m_boathouse", "title": "Kayıkhane", "desc": "Evinin yanına kayıkhane kur.", "icon": "hammer",
		"event": "boathouse_build", "count": 1, "coins": 100, "st": ["boathouse", 1], "map": "island"},
	{"id": "m_boat_parts", "title": "Kayık Parçaları", "desc": "5 parçayı topla: tahta, ip, çivi, kürek, boya.", "icon": "boat",
		"event": "boat_part", "count": 5, "coins": 150, "st": ["boat_parts", 5], "st_only": true, "map": "island"},
	{"id": "m_boat_build", "title": "Kayığı Yap", "desc": "Kayıkhanede çekiçle kayığını yap.", "icon": "hammer",
		"event": "boat_built", "count": 1, "coins": 200, "st": ["boat_built", 1], "map": "island"},
	{"id": "m_trailer", "title": "Römork", "desc": "Oto Galeri'den römork al, kayığı arabana tak.", "icon": "car",
		"event": "boat_hitch", "count": 1, "coins": 100, "st": ["boat_hitched", 1], "map": "island"},
	{"id": "m_boat_launch", "title": "Denize İndir", "desc": "Kayığı iskeleye götür ve denize indir.", "icon": "boat",
		"event": "boat_launch", "alt": ["boat_launched"], "count": 1, "coins": 250, "st": ["boat_launched", 1], "map": "island"},
	{"id": "m_boat_row", "title": "Deneme Turu", "desc": "Kürek çek, kayıkla küçük bir tur at.", "icon": "boat",
		"event": "boat_row", "count": 1, "coins": 150, "st": ["boat_level", 2], "map": "island"},
	# (was "m_house4": house 4 is optional now; pumpkin opens at house 3. Same slot keeps old saves' main_index valid.)
	{"id": "m_pumpkin", "title": "Balkabağı Hasadı", "desc": "Balkabağı ek, 3 balkabağı topla.", "icon": "pumpkin",
		"event": "harvest", "filter": {"crop": "pumpkin"}, "sum": "count", "count": 3, "coins": 150, "map": "island"},
	{"id": "m_sail_cloth", "title": "Yelken Bezi", "desc": "Ayşe Teyze'ye 3 balkabağı götür, yelken bezi diksin.", "icon": "pumpkin",
		"event": "boat_part_earned", "filter": {"part": "sail_cloth"}, "count": 1, "coins": 150, "st": ["sail_cloth", 1], "map": "island"},
	{"id": "m_boat2", "title": "Yelkenli Kayık", "desc": "Kayığına direk ve yelken taktır.", "icon": "boat",
		"event": "boat_upgrade", "alt": ["boat_upgraded"], "min_level": 2, "count": 1, "coins": 300, "st": ["boat_level", 2], "map": "island"},
	{"id": "m_travel", "title": "Yelken Aç!", "desc": "Kayığınla Sonbahar Limanı'na yelken aç!", "icon": "boat",
		"event": "travel", "filter": {"map": "autumn"}, "count": 1, "coins": 500, "item": {"id": "toy_ball", "n": 1}},
	{"id": "m_barn", "title": "Çiftlik Ahırı", "desc": "Sonbahar Adası'nda Ahır Arsası'nı satın al ve ahırı yaptır.",
		"event": "barn_build", "count": 1, "coins": 100, "item": {"id": "animal_feed", "n": 5}, "state": ["barn_level", 1]},
	{"id": "m_egg", "title": "İlk Yumurta", "desc": "Ahırdan bir tavuk al, yem ver ve ilk yumurtayı topla.",
		"event": "animal_collect", "filter": {"product": "egg"}, "count": 1, "coins": 80},
	{"id": "m_feed_animals", "title": "Karınlar Doysun", "desc": "Çiftlik hayvanlarını 5 kere besle.",
		"event": "animal_feed", "count": 5, "coins": 100},
	{"id": "m_fish1", "title": "İlk Balık", "desc": "Limandaki iskeleye git ve olta at. Şamandıra batınca ÇEK'e bas!",
		"event": "fish_catch", "count": 1, "coins": 80},
	{"id": "m_fish_sell", "title": "Balık Pazarı", "desc": "Tuttuğun balıkları Balık Pazarı'nda sat.",
		"event": "fish_sell", "sum": "count", "count": 3, "coins": 100},
	{"id": "m_album4", "title": "Balık Albümü", "desc": "Albümde 4 farklı balık topla. Kayalıkta başka balıklar var!",
		"event": "album_new", "count": 4, "coins": 150},
	{"id": "m_ship1", "title": "Gemi Geldi!", "desc": "Rıhtıma gelen geminin istediği balıkları ver.",
		"event": "ship_done", "count": 1, "coins": 200},
	{"id": "m_rod2", "title": "Daha İyi Olta", "desc": "Balık Pazarı'ndan yeni bir olta al.",
		"event": "rod_upgrade", "count": 1, "coins": 150},
	{"id": "m_ship3", "title": "Liman Ustası", "desc": "3 gemiyi uğurla.",
		"event": "ship_done", "count": 3, "coins": 400, "item": {"id": "animal_feed", "n": 10}},
	# ---- Bölüm 2 "Sonbahar Limanı" hikâyesi (HIKAYE 3.7)
	{"id": "m_a2_riza", "title": "Balıkçı Dede", "desc": "İskeledeki Rıza Dede ile konuş.", "icon": "heart",
		"event": "talk", "filter": {"who": "riza"}, "count": 1, "coins": 100, "map": "autumn"},
	{"id": "m_a2_village", "title": "Balıkçı Köyü", "desc": "Kuzeydeki köyün kuyusuna git.", "icon": "house",
		"event": "reach", "filter": {"place": "village2"}, "count": 1, "coins": 80, "map": "autumn"},
	{"id": "m_a2_smoke", "title": "Tütsü Kokusu", "desc": "Tütsühanede 1 füme balık yap.", "icon": "fish_istavrit",
		"event": "smoke_done", "count": 1, "coins": 150, "map": "autumn"},
	{"id": "m_a2_bait", "title": "Yemli Olta", "desc": "Karides yemle 3 balık tut.", "icon": "fish_hamsi",
		"event": "bait_use", "count": 3, "coins": 120, "map": "autumn"},
	{"id": "m_a2_deep", "title": "Açık Deniz", "desc": "Kayıkla açığa çık, derin deniz balığı tut.", "icon": "boat",
		"event": "deep_fish", "count": 1, "coins": 250, "map": "autumn"},
	{"id": "m_a2_harbor3", "title": "Büyüyen Liman", "desc": "Limanı seviye 3'e çıkar (8 yıldız).", "icon": "star",
		"event": "harbor_level", "min_level": 3, "count": 1, "coins": 300, "st": ["harbor_level", 3], "map": "autumn"},
	{"id": "m_a2_lamp", "title": "Fener Yansın", "desc": "Fener lambasını tamir et, Feyyaz Dede'ye ver.", "icon": "star",
		"event": "lighthouse_lit", "count": 1, "coins": 500, "st": ["lighthouse_lit", 1], "map": "autumn"},
	{"id": "m_a2_album12", "title": "Balık Uzmanı", "desc": "Albümde 12 farklı balık topla.", "icon": "fish_levrek",
		"event": "album_new", "count": 12, "coins": 300, "st": ["album", 12], "map": "autumn"},
	{"id": "m_a2_boat3", "title": "Büyük Kayık", "desc": "Tersanede Usta Kemal ile kayığını kabinli yap.", "icon": "boat",
		"event": "boat_upgrade", "alt": ["boat_upgraded"], "min_level": 3, "count": 1, "coins": 600, "st": ["boat_level", 3], "map": "autumn"},
	{"id": "m_a2_sail", "title": "Kuzeye Yelken", "desc": "Yelkenli İskelesi'nden Kartopu Adası'na git.", "icon": "boat",
		"event": "travel", "filter": {"map": "winter"}, "count": 1, "coins": 800, "map": "autumn"},
	# ---- Bölüm 3 "Kartopu Adası" (HIKAYE 4.6); kafe olayları sonraki dalgada gelir, gelmezse görev bekler
	{"id": "m_w_arrive", "title": "Kar Var!", "desc": "Pırpır'ı takip et, kafe meydanına git.", "icon": "star",
		"event": "reach", "filter": {"place": "square3"}, "count": 1, "coins": 100, "map": "winter"},
	{"id": "m_w_findik", "title": "Sıcak Kafe", "desc": "Fındık Teyze ile konuş.", "icon": "heart",
		"event": "talk", "filter": {"who": "findik"}, "count": 1, "coins": 100, "map": "winter"},
	{"id": "m_w_cook1", "title": "İlk Tarif", "desc": "Kafede patlamış mısır pişir.", "icon": "corn",
		"event": "cook", "filter": {"recipe": "popcorn"}, "count": 1, "coins": 150, "map": "winter"},
	{"id": "m_w_serve3", "title": "Garson Minik", "desc": "3 müşteriye yemek götür.", "icon": "basket",
		"event": "cafe_serve", "count": 3, "coins": 200, "map": "winter"},
	{"id": "m_w_greenhouse", "title": "Kakao Serası", "desc": "Serayı kur ve kakao ek.", "icon": "sprout",
		"event": "greenhouse_build", "count": 1, "coins": 200, "map": "winter"},
	{"id": "m_w_choco", "title": "Sıcak Çikolata", "desc": "Sıcak çikolata pişir.", "icon": "gift",
		"event": "cook", "filter": {"recipe": "cocoa"}, "count": 1, "coins": 250, "map": "winter"},
	{"id": "m_w_sled", "title": "Kızak Zamanı", "desc": "Kızakla tepeden aşağı kay.", "icon": "star",
		"event": "sled_run", "count": 1, "coins": 150, "map": "winter"},
	{"id": "m_w_snowman", "title": "Kardan Adam", "desc": "Kardan adam yap, havuç burun tak.", "icon": "carrot",
		"event": "snowman_build", "count": 1, "coins": 200, "map": "winter"},
	{"id": "m_w_wood", "title": "Ormancının Yardımcısı", "desc": "Ayaz Dede'ye 5 odun taşı.", "icon": "basket",
		"event": "wood_deliver", "count": 5, "coins": 250, "map": "winter"},
	{"id": "m_w_cafe2", "title": "Büyüyen Kafe", "desc": "Kafeyi seviye 2 yap.", "icon": "upgrade",
		"event": "cafe_upgrade", "min_level": 2, "count": 1, "coins": 400, "map": "winter"},
	{"id": "m_w_lighthouse", "title": "Işık Yolu", "desc": "Kuzey Feneri'ne git, Deniz Nine ile feneri yak.", "icon": "trophy",
		"event": "lighthouse3_lit", "count": 1, "coins": 1000, "st": ["lighthouse3_lit", 1], "map": "winter"},
]

## Optional goals outside the story chain (shown under "İsteğe bağlı" in the quest panel).
const SIDE: Array = [
	{"id": "m_house5", "title": "Hayallerin Evi", "desc": "Evini seviye 5'e yükselt.",
		"event": "house_upgrade", "min_level": 5, "count": 1, "coins": 300, "state": ["house_level", 5]},
]
## Ada 1 chain ends with the trip to Ada 2: a save that already reached Ada 2 counts every quest up to here as done.
const ISLAND1_LAST := "m_travel"
## Ada 2 chain ends with the trip to Ada 3.
const ISLAND2_LAST := "m_a2_sail"

const DAILY_POOL: Array = [
	{"id": "d_harvest10", "title": "Bol Hasat", "desc": "10 ürün hasat et.",
		"event": "harvest", "sum": "count", "count": 10, "coins": 40},
	{"id": "d_sell150", "title": "İyi Satıcı", "desc": "Ürün satarak 150 altın kazan.",
		"event": "sell", "sum": "coins", "count": 150, "coins": 50},
	{"id": "d_pet3", "title": "Sevimli Dost", "desc": "Köpeğini 3 kere sev.",
		"event": "dog_pet", "count": 3, "coins": 30},
	{"id": "d_drive500", "title": "Hız Tutkunu", "desc": "Arabayla 500 metre git.",
		"event": "drive", "sum": "meters", "count": 500, "coins": 50},
	{"id": "d_strawberry5", "title": "Çilek Bahçesi", "desc": "5 çilek tohumu ek.",
		"event": "plant", "filter": {"crop": "strawberry"}, "count": 5, "coins": 60},
	{"id": "d_push3", "title": "Oyun Parkı", "desc": "Oyun parkında 3 nesneyi it.",
		"event": "push_prop", "count": 3, "coins": 30},
	{"id": "d_water8", "title": "Sulama Görevi", "desc": "8 kere su ver.",
		"event": "water", "count": 8, "coins": 35},
	{"id": "d_plant5", "title": "Tohum Serpen", "desc": "5 tohum ek.",
		"event": "plant", "count": 5, "coins": 35},
	{"id": "d_jump20", "title": "Zıplayan Kurbağa", "desc": "20 kere zıpla.",
		"event": "jump", "count": 20, "coins": 25},
	{"id": "d_walk200", "title": "Gezgin", "desc": "200 metre yürü.",
		"event": "walk", "sum": "meters", "count": 200, "coins": 30},
	{"id": "d_feed2", "title": "Aç Kalmasın", "desc": "Köpeğini 2 kere besle.",
		"event": "dog_feed", "count": 2, "coins": 30},
	{"id": "d_neighbor2", "title": "İyi Komşu", "desc": "2 köylü isteğini tamamla.",
		"event": "request_done", "count": 2, "coins": 45},
	{"id": "d_earn200", "title": "Altın Avcısı", "desc": "200 altın kazan.",
		"event": "coins_earned", "sum": "amount", "count": 200, "coins": 50},
]

## 7-day login calendar (coins). Day 7 also gives a toy ball.
const LOGIN_REWARDS: Array = [20, 30, 40, 60, 80, 100, 200]
const LOGIN_DAY7_ITEM := "toy_ball"
## Loyalty star milestones: stars -> bonus coins.
const STAR_MILESTONES: Array = [[7, 100], [14, 250], [30, 600]]

const CROPS := {
	"carrot": ["Havuç", Color(1.0, 0.55, 0.1)],
	"tomato": ["Domates", Color(0.9, 0.22, 0.2)],
	"corn": ["Mısır", Color(0.98, 0.85, 0.2)],
	"strawberry": ["Çilek", Color(0.95, 0.25, 0.4)],
	"pumpkin": ["Balkabağı", Color(0.95, 0.5, 0.1)],
	"watermelon": ["Karpuz", Color(0.25, 0.7, 0.35)],
}
const MISC := {
	"toy_ball": ["Oyuncak Top", Color(0.95, 0.3, 0.5)],
	"dog_food": ["Köpek Maması", Color(0.65, 0.45, 0.25)],
	"dog_ball": ["Köpek Topu", Color(0.3, 0.6, 0.95)],
	"ball": ["Top", Color(0.3, 0.6, 0.95)],
	"animal_feed": ["Hayvan Yemi", Color(0.82, 0.62, 0.3)],
	"prod_egg": ["Yumurta", Color(1.0, 0.93, 0.78)],
	"prod_milk": ["Süt", Color(0.85, 0.93, 1.0)],
	"prod_wool": ["Yün", Color(0.96, 0.9, 0.95)],
	"boat_wood": ["Kayık Tahtası", Color(0.72, 0.5, 0.28)],
	"boat_rope": ["İp", Color(0.9, 0.8, 0.55)],
	"boat_nails": ["Çivi Kutusu", Color(0.6, 0.62, 0.68)],
	"boat_oar": ["Kürek", Color(0.8, 0.6, 0.35)],
	"boat_paint": ["Boya", Color(0.3, 0.6, 0.95)],
	"sail_cloth": ["Yelken Bezi", Color(0.98, 0.97, 0.92)],
	"cabin_plank": ["Kabin Tahtası", Color(0.62, 0.42, 0.25)],
	"smoked_fish": ["Füme Balık", Color(0.75, 0.45, 0.25)],
	"apple": ["Elma", Color(0.9, 0.2, 0.2)],
	"honey": ["Bal", Color(1.0, 0.75, 0.15)],
	"firewood": ["Odun", Color(0.55, 0.35, 0.2)],
}


static func get_main(index: int) -> Dictionary:
	if index < 0 or index >= MAIN.size():
		return {}
	return MAIN[index]


static func main_index_of(id: String) -> int:
	for i in MAIN.size():
		if str(MAIN[i]["id"]) == id:
			return i
	return -1


static func get_side(id: String) -> Dictionary:
	for q in SIDE:
		if q["id"] == id:
			return q
	return {}


static func get_daily(id: String) -> Dictionary:
	for d in DAILY_POOL:
		if d["id"] == id:
			return d
	return {}


## A quest that needs a specific crop is only offered once that crop is unlocked.
static func is_available(q: Dictionary) -> bool:
	var f: Dictionary = q.get("filter", {})
	if not f.has("crop"):
		return true
	# loaded lazily: crop_data uses the GameState autoload, so it must not be a parse-time dependency
	# of this pure-data script (tests preload quest_data before the autoloads exist)
	var cd: GDScript = load("res://scripts/features/farm/crop_data.gd")
	return bool(cd.call("is_unlocked", str(f["crop"])))


## Deterministic for a given day key + unlock state: same 3 quest ids.
static func pick_daily(day_key: String, n: int = 3) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = day_key.hash()
	var idx: Array = []
	for i in DAILY_POOL.size():
		idx.append(i)
	for i in range(idx.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = idx[i]
		idx[i] = idx[j]
		idx[j] = t
	var out: Array = []
	for i in idx.size():
		if out.size() >= n:
			break
		if is_available(DAILY_POOL[idx[i]]):
			out.append(DAILY_POOL[idx[i]]["id"])
	return out


## Does `ev`/payload `p` count toward quest `q`?
static func matches(q: Dictionary, ev: String, p: Dictionary) -> bool:
	if q.get("event", "") != ev and not (q.get("alt", []) as Array).has(ev):
		return false
	if ev == "coins_earned" and str(p.get("reason", "")) in ["quest", "daily"]:
		return false
	var f: Dictionary = q.get("filter", {})
	for k in f:
		var want := str(f[k])
		var have := str(p.get(k, ""))
		if want.begins_with("~"):
			if have.find(want.substr(1)) < 0:
				return false
		elif have != want:
			return false
	if q.has("min_level") and int(p.get("level", 0)) < int(q["min_level"]):
		return false
	return true


static func amount(q: Dictionary, p: Dictionary) -> int:
	if q.has("sum"):
		var v := float(p.get(str(q["sum"]), 0))
		if v <= 0.0:
			return 0
		return maxi(1, roundi(v))
	return 1


# ---------------------------------------------------------------- item names
static func item_name(id: String) -> String:
	if id.begins_with("fish_"):
		return HarborData.fish_name(id.substr(5))
	if MISC.has(id):
		return MISC[id][0]
	if id.begins_with("seed_"):
		var c := id.substr(5)
		return (CROPS[c][0] if CROPS.has(c) else c.capitalize()) + " Tohumu"
	if id.begins_with("crop_"):
		var c2 := id.substr(5)
		return CROPS[c2][0] if CROPS.has(c2) else c2.capitalize()
	return id.replace("_", " ").capitalize()


static func item_color(id: String) -> Color:
	if id.begins_with("fish_") and HarborData.FISH.has(id.substr(5)):
		return (HarborData.FISH[id.substr(5)] as Dictionary)["c1"]
	if MISC.has(id):
		return MISC[id][1]
	var c := id
	if id.begins_with("seed_"):
		c = id.substr(5)
	elif id.begins_with("crop_"):
		c = id.substr(5)
	if CROPS.has(c):
		var col: Color = CROPS[c][1]
		return col.darkened(0.25) if id.begins_with("seed_") else col
	return Color.from_hsv(float(id.hash() % 360) / 360.0, 0.55, 0.9)
