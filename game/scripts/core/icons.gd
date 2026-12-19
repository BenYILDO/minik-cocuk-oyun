extends RefCounted
## Icon lookup for the kid-friendly UI. No class_name:
##   const Icons := preload("res://scripts/core/icons.gd")
##   Icons.tex("carrot")            -> Texture2D (cached, null if missing)
##   Icons.resolve("seed_carrot")   -> "carrot"   (icon name for an item / shop id / prompt text)
##   Icons.badge_for("seed_carrot") -> "seed_bag" (small overlay icon, "" if none)
## NOTE: the function is called `tex` (not `get`) because `get` would clash with Object.get().

const Products := preload("res://scripts/core/product_icons.gd")
const DIR := "res://assets/icons/"
const CROPS: Array = ["carrot", "tomato", "corn", "strawberry", "pumpkin", "watermelon"]
const NAMES: Array = ["carrot", "tomato", "corn", "strawberry", "pumpkin", "watermelon", "seed_bag",
	"watering_can", "dog_food", "toy_ball", "bone", "coin", "heart", "star", "water", "sprout", "quest",
	"backpack", "gift", "house", "car", "dog", "hammer", "shop", "lock", "check", "trophy", "calendar",
	"boat", "tap", "upgrade", "basket"]

const FishArt := preload("res://scripts/features/harbor/fish_art.gd")
const BoatIcons := preload("res://scripts/features/boat/boat_icons.gd")
## Boat chain items -> procedural "bp_" icons (boat feature).
const BOAT_ITEMS := {"boat_wood": "bp_wood", "boat_rope": "bp_rope", "boat_nails": "bp_nails", "boat_oar": "bp_oar",
	"boat_paint": "bp_paint", "sail_cloth": "bp_sail", "cabin_plank": "bp_wood", "iron_bow": "bp_bow", "boat_lamp": "bp_lamp"}

static var _cache: Dictionary = {}


static func tex(icon_name: String) -> Texture2D:
	if icon_name == "":
		return null
	if _cache.has(icon_name):
		return _cache[icon_name]
	var path := DIR + icon_name + ".png"
	var t: Texture2D = null
	if icon_name.begins_with("fish_") or icon_name.begins_with("fishsil_"):
		# procedural fish pictures (harbor feature): "fish_<id>" and "fishsil_<id>" (undiscovered silhouette)
		var sil := icon_name.begins_with("fishsil_")
		t = FishArt.texture(icon_name.substr(8 if sil else 5), sil)
	elif icon_name.begins_with("bp_"):
		t = BoatIcons.texture(icon_name.substr(3))
	elif ResourceLoader.exists(path):
		t = load(path) as Texture2D
	if t == null and Products.COLORS.has(icon_name):
		t = Products.texture(icon_name)
	_cache[icon_name] = t
	return t


static func has(icon_name: String) -> bool:
	return Products.COLORS.has(icon_name) or NAMES.has(icon_name) or icon_name.begins_with("fish_") or icon_name.begins_with("fishsil_") or icon_name.begins_with("bp_")


static func _crop_in(s: String) -> String:
	for c in CROPS:
		if s.find(str(c)) >= 0:
			return str(c)
	# Turkish names (item / button text)
	var l := s.to_lower()
	var tr := {"havuç": "carrot", "domates": "tomato", "mısır": "corn", "çilek": "strawberry",
		"balkabağı": "pumpkin", "karpuz": "watermelon"}
	for k in tr:
		if l.find(str(k)) >= 0:
			return str(tr[k])
	return ""


static func _has_any(s: String, words: Array) -> bool:
	for w in words:
		if s.find(str(w)) >= 0:
			return true
	return false


## Maps an item id / shop id / prompt text / title to an icon name ("" when nothing fits).
## `context` is usually the shop or dialog title and disambiguates generic ids (buy, up2, next ...).
static func resolve(id: String, context: String = "") -> String:
	var s := id.to_lower().strip_edges()
	var ctx := context.to_lower()
	if s == "":
		return resolve_title(context) if context != "" else ""
	if s.begins_with("fish_") or s.begins_with("fishsil_"):
		return s
	if s.begins_with("bp_"):
		return s
	if s in ["feed1","feed5","feed_all"]:
		return "animal_feed"
	if s in ["buy_chicken","buy_sheep","buy_cow"]:
		return s.trim_prefix("buy_")
	if Products.COLORS.has(s):
		return s
	if BOAT_ITEMS.has(s):
		return str(BOAT_ITEMS[s])
	# ---- exact / generic ids
	if s == "buy" or s == "bring" or (s.begins_with("up") and s.length() == 3 and s.substr(2).is_valid_int()):
		if ctx.find("galeri") >= 0 or ctx.find("oto") >= 0 or _has_car(ctx) or ctx == "":
			return "upgrade" if s.begins_with("up") else "car"
		return "upgrade" if s.begins_with("up") else "basket"
	if s.begins_with("done_") or s == "check":
		return "check"
	if s == "next":
		return "hammer" if (ctx.find("ev") >= 0 or ctx == "") else "upgrade"
	# ---- crops (seed_x, crop_x, x5_x, sell1_x, sellall_x)
	var crop := _crop_in(s)
	if crop != "":
		return crop
	# ---- dog
	if s == "puppy" or s == "köpek" or s.begins_with("dog_buy"):
		return "dog"
	if s == "kennel" or s.find("doghouse") >= 0 or s.find("kulübe") >= 0:
		return "house"
	if s == "dog_food" or s == "food" or s == "feed" or s.find("mama") >= 0:
		return "dog_food"
	if s == "toy_ball" or s == "ball" or s == "dog_ball" or (s.find("top") >= 0 and s.find("topla") < 0):
		return "toy_ball"
	if s == "pet" or s == "info" or s == "sev":
		return "heart"
	if s == "water" or s.find("su ver") >= 0 or s.find("su koy") >= 0:
		return "water"
	if s.begins_with("trick_") or s.find("numara") >= 0:
		return "star"
	if s == "bone":
		return "bone"
	# ---- travel / quests / daily
	if s.find("yelken") >= 0 or s.find("travel") >= 0 or s.begins_with("map_") or s == "island" or s == "autumn":
		return "boat"
	if s.find("daily") >= 0 or s.find("günlük") >= 0 or s.find("ödül") >= 0:
		return "gift"
	if s.find("quest") >= 0 or s.find("görev") >= 0:
		return "quest"
	if s == "plot" or s == "unlock" or s.begins_with("plot_") or s.find("parsel") >= 0:
		return "lock"
	# ---- interaction prompts (Turkish)
	return _resolve_text(s)


## True when the text mentions "araba" as a word start ("Karabaş" must not match).
static func _has_car(s: String) -> bool:
	return s.begins_with("araba") or s.find(" araba") >= 0


static func _resolve_text(s: String) -> String:
	if s.begins_with("[e]"):
		s = s.substr(3).strip_edges()
	if s.find("balık") >= 0:
		return "fish_levrek" if s.find("albüm") < 0 else "star"
	if s.find("liman") >= 0 or s.begins_with("gemi") or s.find("rıhtım") >= 0:
		return "boat"
	if s == "ek" or s.begins_with("ek ") or s.find("ekelim") >= 0 or s.find("tohum ek") >= 0:
		return "sprout"
	if s.find("büyüyor") >= 0:
		return "sprout"
	if s.begins_with("sula"):
		return "watering_can"
	if s.find("hasat") >= 0:
		return "basket"
	if s.find("tohum dükkan") >= 0:
		return "seed_bag"
	if s.find("pazar") >= 0 or (s.find("dükkan") >= 0 and s.find("evcil") < 0):
		return "shop"
	if s.find("evcil") >= 0 or s.find("köpek") >= 0 or s.find("ile ilgilen") >= 0:
		return "dog"
	if s.find("evi geliştir") >= 0 or s.find("evin") >= 0:
		return "hammer"
	if _has_car(s) or s.find("galeri") >= 0 or s.find("oto") >= 0:
		return "car"
	if s.begins_with("kaldır") or s.begins_with("bırak") or s.find("fırlat") >= 0:
		return "tap"
	if s.find("mama") >= 0:
		return "dog_food"
	if s.find("su doldur") >= 0 or s.find("pompa") >= 0 or s.find("musluk") >= 0:
		return "tap"
	if s.find("su koy") >= 0 or s.begins_with("su"):
		return "water"
	if s.find("yelken") >= 0 or s.find("tekne") >= 0 or s.find("iskele") >= 0:
		return "boat"
	if s.find("kayı") >= 0 or s.find("kayığ") >= 0 or s.find("tersane") >= 0 or s.find("rampa") >= 0:
		return "boat"
	if s.find("kereste") >= 0 or s.find("tezgâh") >= 0:
		return "bp_wood" if s.find("kereste") >= 0 else "hammer"
	if s.find("sandık") >= 0:
		return "gift"
	if s.find("parsel") >= 0:
		return "lock"
	if s.begins_with("ev "):
		return "house"
	return ""


## Icon for a shop / dialog / panel title.
static func resolve_title(title: String) -> String:
	var t := title.to_lower()
	if t.find("tohum") >= 0 or t.find("ekelim") >= 0:
		return "seed_bag"
	if t.find("pazar") >= 0:
		return "shop"
	if t.find("evcil") >= 0 or t.find("köpek") >= 0 or t.find("tüyü") >= 0:
		return "dog"
	if t.find("galeri") >= 0 or _has_car(t) or t.find("oto") >= 0:
		return "car"
	if t.find("ev") >= 0 and (t.find("geliş") >= 0 or t.find("hazır") >= 0 or t.begins_with("ev")):
		return "house"
	if t.find("parsel") >= 0:
		return "lock"
	if t.find("tarla") >= 0:
		return "sprout"
	if t.find("yelken") >= 0 or t.find("harita") >= 0:
		return "boat"
	if t.find("günlük ödül") >= 0 or t.find("ödül") >= 0:
		return "gift"
	if t.find("görev") >= 0:
		return "quest"
	if t.find("çanta") >= 0:
		return "backpack"
	if t.find("isim") >= 0:
		return "dog"
	var c := _crop_in(t)
	if c != "":
		return c
	if t.find("dükkan") >= 0:
		return "shop"
	if t.find("ev") >= 0:
		return "house"
	return ""


## Small overlay icon for an id ("" if none).
static func badge_for(id: String) -> String:
	var s := id.to_lower()
	if s.begins_with("seed_"):
		return "seed_bag"
	if s.begins_with("sell1_") or s.begins_with("sellall_"):
		return "coin"
	if s == "kennel" or s.find("doghouse") >= 0:
		return "dog"
	if s == "puppy":
		return "heart"
	return ""


## Short text overlay ("x5") for multi-buy ids.
static func badge_text_for(id: String) -> String:
	if id.begins_with("x5_"):
		return "x5"
	return ""


## Full resolution of a shop item dict: {icon, badge, badge_text}. Explicit "icon" key wins.
static func resolve_item(it: Dictionary, context: String = "") -> Dictionary:
	var id := str(it.get("id", ""))
	var icon := str(it.get("icon", ""))
	var badge := str(it.get("icon_badge", ""))
	if icon == "":
		icon = resolve(id, context)
		if badge == "":
			badge = badge_for(id)
	if icon == "":
		icon = resolve(str(it.get("name", "")), context)
	if icon == "" and context != "":
		icon = resolve_title(context)
	return {"icon": icon, "badge": badge, "badge_text": str(it.get("icon_badge_text", badge_text_for(id)))}


## Icon for a toast message ("+12 altın" -> coin, "Havuç tohumu x1" -> carrot ...).
static func resolve_toast(text: String) -> String:
	var l := text.to_lower()
	var c := _crop_in(l)
	if c != "":
		return c
	if l.find("altın") >= 0 or l.find("yetersiz") >= 0:
		return "coin"
	if l.find("görev") >= 0:
		return "quest"
	if l.find("ödül") >= 0 or l.find("hediye") >= 0:
		return "gift"
	if l.find("mama") >= 0:
		return "dog_food"
	if l.find("köpek") >= 0 or l.find("yavru") >= 0:
		return "dog"
	if _has_car(l):
		return "car"
	if l.find("ev") >= 0 and (l.find("seviye") >= 0 or l.find("evin") >= 0):
		return "house"
	if l.find("parsel") >= 0 or l.find("tarla") >= 0:
		return "sprout"
	if l.find("top") >= 0 and l.find("oyuncak") >= 0:
		return "toy_ball"
	if l.find("su ") >= 0:
		return "water"
	if l.find("yıldız") >= 0:
		return "star"
	return ""


## Icon for a quest dict (uses its event / title).
static func resolve_quest(q: Dictionary) -> String:
	if q.has("icon"):
		return str(q["icon"])
	var ev := str(q.get("event", ""))
	var f: Dictionary = q.get("filter", {})
	match ev:
		"walk", "jump":
			return "star"
		"buy":
			var c := _crop_in(str(f.get("item", "")))
			return c if c != "" else "seed_bag"
		"plant":
			var c2 := _crop_in(str(f.get("crop", "")))
			return c2 if c2 != "" else "sprout"
		"water":
			return "watering_can"
		"harvest":
			return "basket"
		"sell":
			return "coin"
		"coins_earned", "coins_spent":
			return "coin"
		"house_upgrade":
			return "house"
		"dog_buy", "dog_pet":
			return "dog" if ev == "dog_buy" else "heart"
		"dog_feed":
			return "dog_food"
		"barn_build", "barn_upgrade":
			return "house"
		"animal_collect":
			return "basket"
		"animal_feed", "animal_buy":
			return "sprout"
		"animal_pet":
			return "heart"
		"fish_catch", "fish_sell":
			return "fish_levrek"
		"album_new":
			return "star"
		"ship_done":
			return "boat"
		"rod_upgrade":
			return "upgrade"
		"dog_water":
			return "water"
		"doghouse_upgrade":
			return "house"
		"car_buy", "drive", "car_enter":
			return "car"
		"car_upgrade":
			return "upgrade"
		"travel", "map_unlocked":
			return "boat"
		"push_prop":
			return "toy_ball"
		"request_done", "request_target":
			return "heart"
		"plot_unlock":
			return "lock"
		"field_buy":
			return "sprout"
	return "quest"


## Icon for a celebrate() banner (house level -> house, car -> car, quest -> trophy, new map -> boat ...).
static func resolve_celebrate(title: String, subtitle: String = "") -> String:
	var l := (title + " " + subtitle).to_lower()
	if l.find("tarla") >= 0 and l.find("görev") < 0:
		return "sprout"
	if l.find("görev") >= 0:
		return "trophy"
	if _has_car(l) or l.find("turbo") >= 0:
		return "car"
	if l.find("ada") >= 0 or l.find("harita") >= 0 or l.find("tekne") >= 0 or l.find("yelken") >= 0:
		return "boat"
	if l.find("ödül") >= 0 or l.find("hediye") >= 0:
		return "gift"
	if l.find("sadakat") >= 0 or l.find("yıldız") >= 0:
		return "star"
	if l.find("köpek") >= 0 or l.find("yavru") >= 0:
		return "dog"
	if l.find("ev") >= 0 or l.find("seviye") >= 0 or l.find("hayal") >= 0:
		return "house"
	return "trophy"
