extends RefCounted
## Köylü İstekleri: static data, texts (Turkish) and the daily request generator. No class_name:
##   const RD := preload("res://scripts/features/requests/request_data.gd")
## Pure functions only (no autoload access at parse time) so tests can drive them with a custom ctx.
##
## Request dict (saved in GameState data "requests"."list"):
##   {id, kind, villager, state:"new"|"active"|"done", help:bool, coins:int, item_id:String, item_n:int,
##    crop:String (deliver), n:int (target), progress:int}
## kinds: deliver | mow | dog_ball | dog_trick | park_slide | park_tramp | park_tag

const VILLAGERS: Array = ["Ayşe Teyze", "Selin", "Mehmet Amca", "Fatma Nine", "Ali Dede", "Zeynep", "Can", "Deniz", "Elif", "Murat Usta"]
const KIDS: Array = ["Zeynep", "Can", "Deniz"]
## villager -> Layout.HOUSES index of the yard that gets the overgrown lawn
const MOW_HOUSES: Dictionary = {"Mehmet Amca": 1, "Murat Usta": 4}
const DOG_KIDS: Array = ["Zeynep", "Deniz"]

const DAILY_COUNT := 3
const HELP_CHANCE_DELIVER := 0.4
const HELP_CHANCE_ACTIVITY := 0.35
## reward = raw sell value x n x [MIN, MAX] (island-1 market pays only x0.75 of raw, so still a bonus)
const MULT_MIN := 1.0
const MULT_MAX := 1.25
const ITEM_CHANCE := 0.22              # of the rewarded requests: a small item instead of coins
const MOW_DONE_AT := 0.9
const GIFT_AT: Array = [3, 6, 10]
const MAX_HEARTS := 10
const TAG_TIME := 40.0

## crop -> [min, max] amount (scaled by crop tier: cheap crops need more)
const CROP_N: Dictionary = {"carrot": [4, 6], "tomato": [3, 5], "corn": [3, 4], "strawberry": [3, 4],
	"pumpkin": [2, 2], "watermelon": [2, 3], "cocoa": [3, 4]}
## kind -> {target, coins:[min,max], icon, title, hint}
const KINDS: Dictionary = {
	"deliver": {"target": 3, "coins": [0, 0], "icon": "basket", "title": "Teslimat"},
	"mow": {"target": 100, "coins": [45, 70], "icon": "sprout", "title": "Çim biçme"},
	"dog_ball": {"target": 3, "coins": [30, 45], "icon": "toy_ball", "title": "Köpekle top"},
	"dog_trick": {"target": 3, "coins": [35, 50], "icon": "dog", "title": "Köpek numarası"},
	"park_slide": {"target": 2, "coins": [25, 35], "icon": "star", "title": "Kaydırak"},
	"park_tramp": {"target": 5, "coins": [25, 35], "icon": "star", "title": "Trambolin"},
	"park_tag": {"target": 1, "coins": [35, 50], "icon": "heart", "title": "Ebelemece"},
}

const THANKS: Array = [
	"Çok teşekkür ederim, canım! Kalbim ısındı.",
	"Sen çok iyi bir komşusun!",
	"Allah razı olsun, çok yardımcı oldun!",
	"Sana minnettarım, minik kahraman!",
	"Ne tatlı bir çocuksun, sağ ol!",
	"İyi ki varsın, bütün köy seni seviyor!",
]
const THANKS_REWARD: Array = [
	"Harika! İşte hak ettiğin ödül.",
	"Eline sağlık! Bu da küçük bir teşekkür.",
	"Tam istediğim gibi, bravo sana!",
	"Sen olmasan ne yapardım? Al bakalım!",
]


static func _cd() -> GDScript:
	return load("res://scripts/features/farm/crop_data.gd")


## Crop table constant of CropData read lazily (it depends on the GameState autoload at parse time).
static func crops() -> Dictionary:
	var m: Dictionary = _cd().get_script_constant_map()
	return m["CROPS"]


static func crop_name(id: String) -> String:
	return str((crops().get(id, {}) as Dictionary).get("name", id))


static func crop_sell(id: String) -> int:
	return int((crops().get(id, {}) as Dictionary).get("sell", 10))


static func is_kid(vname: String) -> bool:
	return KIDS.has(vname)


# ---------------------------------------------------------------- generation
## [[kind, weight], ...] a villager may ask for, given the progress context.
static func kinds_for(vname: String, ctx: Dictionary) -> Array:
	var out: Array = []
	var kid := KIDS.has(vname)
	out.append(["deliver", 2.0 if kid else 6.0])
	if MOW_HOUSES.has(vname):
		out.append(["mow", 5.0])
	if DOG_KIDS.has(vname) and bool(ctx.get("dog", false)):
		out.append(["dog_ball", 5.0])
		if int(ctx.get("bond", 1)) >= 2:
			out.append(["dog_trick", 3.0])
	if kid:
		out.append(["park_slide", 3.0])
		out.append(["park_tramp", 3.0])
		out.append(["park_tag", 3.0])
	return out


static func _weighted(rng: RandomNumberGenerator, opts: Array) -> String:
	var total := 0.0
	for o in opts:
		total += float((o as Array)[1])
	var r := rng.randf() * total
	for o in opts:
		r -= float((o as Array)[1])
		if r <= 0.0:
			return str((o as Array)[0])
	return str((opts[opts.size() - 1] as Array)[0])


## Up to `count` requests from different villagers (max 1 per villager), respecting progression:
## ctx = {crops:Array (unlocked crop ids), dog:bool, bond:int, exclude:Array (villager names), day:String}
static func generate(rng: RandomNumberGenerator, ctx: Dictionary, count: int = DAILY_COUNT) -> Array:
	var excl: Array = ctx.get("exclude", [])
	var pool: Array = []
	for v in VILLAGERS:
		if not excl.has(v):
			pool.append(v)
	# Fisher-Yates
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	var out: Array = []
	var day := str(ctx.get("day", "0"))
	for i in mini(count, pool.size()):
		var vname := str(pool[i])
		var kind := _weighted(rng, kinds_for(vname, ctx))
		out.append(make(kind, vname, rng, ctx, "%s_%d" % [day, i]))
	# always at least one delivery (the classic request) when there is something to deliver
	var has_deliver := false
	for r in out:
		if str((r as Dictionary)["kind"]) == "deliver":
			has_deliver = true
	if not has_deliver and not out.is_empty():
		var k := 0
		for i in out.size():
			if not KIDS.has(str(out[i]["villager"])):
				k = i
				break
		out[k] = make("deliver", str(out[k]["villager"]), rng, ctx, str(out[k]["id"]))
	return out


static func make(kind: String, vname: String, rng: RandomNumberGenerator, ctx: Dictionary, id: String) -> Dictionary:
	var info: Dictionary = KINDS[kind]
	var r := {"id": id, "kind": kind, "villager": vname, "state": "new", "help": false, "coins": 0,
		"item_id": "", "item_n": 0, "crop": "", "n": int(info["target"]), "progress": 0}
	var rewarded_roll := rng.randf()
	if kind == "deliver":
		var avail: Array = ctx.get("crops", ["carrot"])
		if avail.is_empty():
			avail = ["carrot"]
		var crop := str(avail[rng.randi_range(0, avail.size() - 1)])
		var nr: Array = CROP_N.get(crop, [3, 4])
		var n := rng.randi_range(int(nr[0]), int(nr[1]))
		r["crop"] = crop
		r["n"] = n
		r["help"] = rewarded_roll < HELP_CHANCE_DELIVER
		if not r["help"]:
			var value := float(crop_sell(crop) * n)
			if rng.randf() < ITEM_CHANCE:
				_pick_item(r, rng, ctx, crop)
			else:
				r["coins"] = maxi(5, roundi(value * rng.randf_range(MULT_MIN, MULT_MAX)))
		return r
	# activities
	r["help"] = rewarded_roll < HELP_CHANCE_ACTIVITY
	if not r["help"]:
		if rng.randf() < ITEM_CHANCE:
			_pick_item(r, rng, ctx, "")
		else:
			var cr: Array = info["coins"]
			r["coins"] = rng.randi_range(int(cr[0]) / 5, int(cr[1]) / 5) * 5
	return r


static func _pick_item(r: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary, crop: String) -> void:
	var opts: Array = []
	var avail: Array = ctx.get("crops", ["carrot"])
	var seed_crop := crop if crop != "" else str(avail[rng.randi_range(0, avail.size() - 1)])
	opts.append(["seed_" + seed_crop, 3])
	opts.append(["toy_ball", 1])
	if bool(ctx.get("dog", false)):
		opts.append(["dog_food", 1])
	var pick: Array = opts[rng.randi_range(0, opts.size() - 1)]
	r["item_id"] = str(pick[0])
	r["item_n"] = int(pick[1])


# ---------------------------------------------------------------- texts
static func title(r: Dictionary) -> String:
	match str(r["kind"]):
		"deliver": return "%d %s getir" % [int(r["n"]), crop_name(str(r["crop"])).to_lower()]
		"mow": return "Çimleri biç"
		"dog_ball": return "Köpekle top oyna"
		"dog_trick": return "Köpeğe numara yaptır"
		"park_slide": return "Kaydıraktan kay"
		"park_tramp": return "Trambolinde zıpla"
		"park_tag": return "Ebelemece oyna"
	return "İstek"


static func icon(r: Dictionary) -> String:
	if str(r["kind"]) == "deliver":
		return str(r["crop"])
	return str((KINDS[str(r["kind"])] as Dictionary)["icon"])


## Short instruction shown on the request card.
static func desc(r: Dictionary) -> String:
	var n := int(r["n"])
	match str(r["kind"]):
		"deliver": return "%d %s ver." % [n, crop_name(str(r["crop"])).to_lower()]
		"mow": return "Bahçedeki çimlerin %%%d'ini biç." % int(MOW_DONE_AT * 100.0)
		"dog_ball": return "Köpeğine %d kere top at." % n
		"dog_trick": return "Köpeğine %d numara yaptır." % n
		"park_slide": return "Oyun parkında %d kere kaydıraktan kay." % n
		"park_tramp": return "Oyun parkında trambolinde %d kere zıpla." % n
		"park_tag": return "%s'i %d saniyede yakala!" % [str(r["villager"]), int(TAG_TIME)]
	return ""


static func reward_text(r: Dictionary) -> String:
	if int(r["coins"]) > 0:
		return "%d altın" % int(r["coins"])
	if str(r["item_id"]) != "":
		return "%d %s" % [int(r["item_n"]), item_label(str(r["item_id"]))]
	return "Yardım: ödül yok, sadece teşekkür!"


static func item_label(id: String) -> String:
	if id.begins_with("seed_"):
		return crop_name(id.substr(5)) + " tohumu"
	match id:
		"toy_ball": return "oyuncak top"
		"dog_food": return "köpek maması"
	return id


## What the villager says when asking.
static func offer_text(r: Dictionary, dog_name: String = "köpeğin") -> String:
	var v := str(r["villager"])
	var n := int(r["n"])
	var body := ""
	match str(r["kind"]):
		"deliver":
			var cn := crop_name(str(r["crop"])).to_lower()
			if bool(r["help"]):
				var opts := ["Bugün yemek yapacağım ama %d %s eksik. Bana getirir misin?",
					"Komşuların yardımına ihtiyacı var: %d %s lazım. Getirebilir misin?",
					"Elim ayağıma dolaştı! Bana %d %s getirir misin?"]
				body = str(opts[absi(v.hash()) % opts.size()]) % [n, cn]
				body += "\nBu bir yardım, karşılığında sadece teşekkür!"
			else:
				body = "Bana %d %s getirir misin?" % [n, cn]
		"mow":
			body = "Bahçemdeki çimler boy atmış! Çim biçme makinesini sana vereyim, biçer misin?"
		"dog_ball":
			body = "%s'in top oynadığını görmek istiyorum! Topu %d kere at, getirsin." % [dog_name, n]
		"dog_trick":
			body = "%s numara yapabiliyor mu? Bana %d numara göster, çok merak ediyorum!" % [dog_name, n]
		"park_slide":
			body = "Oyun parkına gel! Kaydıraktan %d kere kayalım!" % n
		"park_tramp":
			body = "Trambolinde zıplayalım! Gel, %d kere zıpla, bakalım kim daha yükseğe çıkacak!" % n
		"park_tag":
			body = "Ebelemece oynayalım! Ben kaçarım, sen %d saniyede beni yakalayabilir misin?" % int(TAG_TIME)
	if bool(r["help"]) and str(r["kind"]) != "deliver":
		body +="\nBu bir oyun, ödül yok ama çok eğleneceğiz!"
	return body


static func thanks_text(r: Dictionary) -> String:
	var arr: Array = THANKS if (bool(r["help"]) or (int(r["coins"]) <= 0 and str(r["item_id"]) == "")) else THANKS_REWARD
	if str(r["kind"]) == "mow":
		return "Bahçem tertemiz oldu, eline sağlık!"
	return str(arr[absi(str(r["id"]).hash()) % arr.size()])


## Friendship hearts earned by finishing `r` (heartfelt help / pure fun gives more).
static func hearts_for(r: Dictionary) -> int:
	return 2 if (int(r["coins"]) <= 0 and str(r["item_id"]) == "") else 1


## Upper bound of the daily coin value (for the economy check in tests).
static func coin_value(r: Dictionary) -> int:
	return int(r["coins"])
