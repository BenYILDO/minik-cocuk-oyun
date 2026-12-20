extends RefCounted
## Store data + pure logic (no nodes). Static functions work on GameState, so tests and UI share one code path.
## const StoreData := preload("res://scripts/features/store/store_data.gd")
##
## Save keys (GameState.data):
##   premium    {owned:[ids], family_pack:bool, milestones:[keys], hud:bool, daily_gem_day:String,
##               gems_earned_total, gems_spent_total, gems_bought_total, purchases:[{id,t,tl,store,receipt,kind}]}
##   cosmetics  {hat, pet, car_paint, car_legend, sail : equipped item id or "", car_skin : "", "rainbow", "legend"}
##   companions {pet_name:String, pets:int (cat strokes)}
##   parent     {purchases_enabled, monthly_limit_tl, month_key, month_spent_tl, ads_allowed(null/bool), gate_fail_until}
##   ads        {day, count, by_slot:{}}
## Gems themselves live in GameState.gems (like coins).

const SLOTS := ["hat", "pet", "car_paint", "car_legend", "sail"]
const AD_LIMITS := {"gem_well": 2, "daily_x2": 1, "coin_pouch": 1, "speed": 3, "wheel": 1, "harvest_x2": 2}
const AD_COINS := 50
const AD_GEMS := 2
const MONTHLY_LIMITS := [0, 100, 250, 500, -1]
const DEFAULT_LIMIT := 250
const GATE_FAIL_MAX := 3
const UNDO_SEC := 5.0
const FAMILY_BONUS_GEMS := 60

## Diamond items (docs/MAGAZA_AKISI.md 2.3). slot = one equipped item per slot ("" = always active perk / unlock).
## tab: "dost" (companions), "alet" (golden tools + early unlocks), "sus" (decor). Basic progress never needs gems.
const ITEMS := {
	"pet_cat": {"name": "Kedi Pamuk", "slot": "pet", "price": 120, "art": "cat", "tab": "dost",
		"desc": "Serbest gezer. Çağırınca gelir. 10 sn’de en fazla 2 hazır ürün toplar.", "col": Color(0.98, 0.6, 0.3)},
	"pet_rabbit": {"name": "Tavşan Fıstık", "slot": "pet", "price": 150, "art": "rabbit", "tab": "dost",
		"desc": "Yakınındaki ekinler %10 daha hızlı büyür.", "col": Color(0.75, 0.6, 0.45)},
	"pet_pony": {"name": "Midilli Bulut", "slot": "pet", "price": 250, "art": "pony", "tab": "dost",
		"desc": "Yanında %15 daha hızlı yürürsün.", "col": Color(0.85, 0.65, 0.95)},
	"golden_can": {"name": "Altın Sulama Kabı", "slot": "", "price": 90, "art": "golden_can", "tab": "alet", "perk": true,
		"desc": "Bir defada en fazla 9 komşu parseli sular.", "col": Color(1.0, 0.8, 0.2)},
	"golden_rod": {"name": "Altın Olta", "slot": "", "price": 90, "art": "golden_rod", "tab": "alet", "perk": true,
		"desc": "Nadir balık bulmak kolaylaşır!", "col": Color(1.0, 0.8, 0.2)},
	"golden_bucket": {"name": "Altın Kova", "slot": "", "price": 70, "art": "golden_bucket", "tab": "alet", "perk": true,
		"desc": "Bütün hayvanların ürününü tek dokunuşta toplar!", "col": Color(1.0, 0.8, 0.2)},
	"plots_plus2": {"name": "Ekstra Tarla Parseli", "slot": "", "price": 60, "art": "plots", "tab": "alet", "perk": true, "no_undo": true,
		"desc": "Ada 1'de 2 parsel daha, hemen!", "col": Color(0.55, 0.8, 0.35)},
	"barn_slot": {"name": "Ekstra Ahır Bölmesi", "slot": "", "price": 60, "art": "barn", "tab": "alet", "perk": true, "no_undo": true,
		"desc": "Ahırda her hayvandan 1 tane daha yer!", "col": Color(0.9, 0.45, 0.35)},
	"hat_captain": {"name": "Kaptan Şapkası", "slot": "hat", "price": 30, "art": "hat_captain", "tab": "sus",
		"desc": "Başına tak!", "col": Color(0.2, 0.4, 0.85)},
	"hat_crown": {"name": "Minik Taç", "slot": "hat", "price": 60, "art": "hat_crown", "tab": "sus",
		"desc": "Altın taç!", "col": Color(1.0, 0.75, 0.1)},
	"car_paint_rainbow": {"name": "Gökkuşağı Boya", "slot": "car_paint", "price": 60, "art": "car_rainbow", "tab": "sus",
		"desc": "Arabana renkler!", "col": Color(0.95, 0.4, 0.6)},
	"sail_rainbow": {"name": "Gökkuşağı Yelken", "slot": "sail", "price": 60, "art": "sail_rainbow", "tab": "sus",
		"desc": "2. seviyeden itibaren kayığına renkli yelken!", "col": Color(0.3, 0.7, 0.95)},
	"car_legend": {"name": "Yıldız Turbo", "slot": "car_legend", "price": 180, "art": "car_legend", "tab": "sus",
		"desc": "En hızlı araba seviyesi", "col": Color(0.55, 0.35, 0.95), "req_car_level": 5},
	"decor_home": {"name": "Ev Süsü Paketi", "slot": "", "price": 80, "art": "fountain", "tab": "sus", "decor": true,
		"desc": "Bahçene çeşme ve çiçek kemeri!", "col": Color(0.45, 0.8, 0.95)},
}
const ITEM_ORDER := ["pet_cat", "pet_rabbit", "pet_pony", "golden_can", "golden_rod", "golden_bucket", "plots_plus2",
	"barn_slot", "hat_captain", "hat_crown", "car_paint_rainbow", "sail_rainbow", "car_legend", "decor_home"]
const TABS := [["dost", "Dostlar"], ["alet", "Altın Aletler"], ["sus", "Süsler"]]
const PET_RABBIT_RADIUS := 8.0
const PET_RABBIT_BONUS := 0.10
const PONY_SPEED_BONUS := 0.15
const GOLDEN_CAN_BONUS := 0.20
const GOLDEN_ROD_LUCK := 1.5
const GOLDEN_ROD_ZONE := 0.06

## Real-money products (fake store for now). Prices in TL, 1 gem ~ 0.45 TL.
const PRODUCTS := {
	"minik.aile_paketi": {"name": "Aile Paketi", "kind": "non_consumable", "tl": 99.99, "gems": 0, "family": true,
		"art": "family", "desc": "Reklamsız yükseltme, ek çark, hızlı üretim, 2× hasat ve günlük ödül + 60 elmas", "grants": []},
	"minik.elmas_60": {"name": "60 Elmas", "kind": "consumable", "tl": 29.99, "gems": 60, "art": "gems_1",
		"desc": "60 elmas", "grants": []},
	"minik.elmas_120": {"name": "120 Elmas", "kind": "consumable", "tl": 54.99, "gems": 120, "art": "gems_2",
		"desc": "120 elmas", "grants": []},
	"minik.elmas_240": {"name": "240 Elmas", "kind": "consumable", "tl": 99.99, "gems": 240, "art": "gems_3",
		"desc": "240 elmas", "grants": []},
	"minik.paket_kedi": {"name": "Kedi Paketi", "kind": "non_consumable", "tl": 54.99, "gems": 0, "art": "cat",
		"desc": "Kedi Pamuk", "grants": ["pet_cat"]},
	"minik.paket_kaptan": {"name": "Kaptan Paketi", "kind": "non_consumable", "tl": 49.99, "gems": 0, "art": "hat_captain",
		"desc": "Kaptan Şapkası + Gökkuşağı Yelken", "grants": ["hat_captain", "sail_rainbow"]},
	"minik.paket_efsane": {"name": "Efsane Araba Paketi", "kind": "non_consumable", "tl": 79.99, "gems": 0, "art": "car_legend",
		"desc": "Yıldız Turbo + Gökkuşağı Boya (Turbo 5. seviye arabada açılır)",
		"grants": ["car_legend", "car_paint_rainbow"]},
}
const PRODUCT_ORDER := ["minik.aile_paketi", "minik.elmas_60", "minik.elmas_120", "minik.elmas_240",
	"minik.paket_kedi", "minik.paket_kaptan", "minik.paket_efsane"]

## One-time gem rewards for milestones (key -> gems). Claimed through claim_milestone(); never twice.
const MILESTONES := {
	"tutorial": 10, "house_2": 3, "house_3": 3, "house_4": 3, "house_5": 3, "car_buy": 3, "dog_buy": 3,
	"harbor_2": 3, "harbor_3": 3, "harbor_4": 3, "harbor_5": 3,
	"first_quest": 30, "album_3": 3, "album_6": 3, "album_9": 5, "album_12": 5, "album_13": 10, "boat_built": 10,
}


# ---------------------------------------------------------------- platform
## "Android" / "iOS" / "Windows" ... Tests override it with Engine.set_meta("store_platform", "iOS").
static func platform() -> String:
	if Engine.has_meta("store_platform"):
		return str(Engine.get_meta("store_platform"))
	return OS.get_name()


## The fake store only exists in debug builds and test runs.
static func fake_store_enabled() -> bool:
	if Engine.has_meta("store_force_release"):
		return false
	return OS.is_debug_build() or GameState.is_test_run


# ---------------------------------------------------------------- state access
static func _dict(key: String, defaults: Dictionary) -> Dictionary:
	var d: Variant = GameState.get_data(key, null)
	var out: Dictionary = d if typeof(d) == TYPE_DICTIONARY else {}
	for k in defaults:
		if not out.has(k):
			var dv: Variant = defaults[k]
			out[k] = dv.duplicate(true) if (typeof(dv) == TYPE_ARRAY or typeof(dv) == TYPE_DICTIONARY) else dv
	return out


static func premium() -> Dictionary:
	return _dict("premium", {"owned": [], "family_pack": false, "milestones": [], "hud": false, "daily_gem_day": "",
		"stamps": 0, "gems_earned_total": 0, "gems_spent_total": 0, "gems_bought_total": 0, "purchases": []})


static func cosmetics() -> Dictionary:
	return _dict("cosmetics", {"hat": "", "pet": "", "car_paint": "", "car_legend": "", "sail": "", "car_skin": ""})


static func companions() -> Dictionary:
	return _dict("companions", {"pet_name": "Pamuk", "pets": 0})


static func parent() -> Dictionary:
	var p := _dict("parent", {"purchases_enabled": true, "monthly_limit_tl": DEFAULT_LIMIT, "month_key": "",
		"month_spent_tl": 0.0, "ads_allowed": null, "gate_fail_until": 0})
	var mk := GameState.today_key().substr(0, 7)
	if str(p["month_key"]) != mk:
		p["month_key"] = mk
		p["month_spent_tl"] = 0.0
	return p


static func ads() -> Dictionary:
	var a := _dict("ads", {"day": "", "count": 0, "by_slot": {}})
	if str(a["day"]) != GameState.today_key():
		a["day"] = GameState.today_key()
		a["count"] = 0
		a["by_slot"] = {}
	return a


static func _save(key: String, d: Dictionary) -> void:
	GameState.set_data(key, d)


## The gem counter + store button appear after the first gem was ever earned (not before the guide ends).
static func hud_unlocked() -> bool:
	return GameState.gems > 0 or bool(premium().get("hud", false))


static func unlock_hud() -> void:
	var p := premium()
	if not bool(p["hud"]):
		p["hud"] = true
		_save("premium", p)


# ---------------------------------------------------------------- ownership / equipment
static func item(id: String) -> Dictionary:
	return ITEMS.get(id, {})


static func owned(id: String) -> bool:
	return (premium()["owned"] as Array).has(id)


## Is the always-on item (golden tool, early unlock) owned? Works on every island.
static func has_perk(id: String) -> bool:
	return bool(item(id).get("perk", false)) and owned(id)


## Equipped companion id ("pet_cat" / "pet_rabbit" / "pet_pony") or "" if none is worn and owned.
static func active_pet() -> String:
	var id := equipped("pet")
	return id if id != "" and owned(id) else ""


## Walk speed multiplier (Midilli Bulut = +15 %).
static func walk_speed_mult() -> float:
	return 1.0 + PONY_SPEED_BONUS if active_pet() == "pet_pony" else 1.0


static func items_in_tab(tab: String) -> Array:
	var out: Array = []
	for id in ITEM_ORDER:
		if str(ITEMS[id]["tab"]) == tab:
			out.append(id)
	return out


## One-time "store seen" flag for the "Yeni!" badge on the store button.
static func store_seen() -> bool:
	return bool(premium().get("store_seen", false))


static func mark_store_seen() -> void:
	var p := premium()
	if not bool(p.get("store_seen", false)):
		p["store_seen"] = true
		_save("premium", p)


static func grant(id: String) -> bool:
	if not ITEMS.has(id) or owned(id):
		return false
	var p := premium()
	(p["owned"] as Array).append(id)
	_save("premium", p)
	GameState.emit_event("store_grant", {"item": id})
	return true


static func equipped(slot: String) -> String:
	return str(cosmetics().get(slot, ""))


static func is_equipped(id: String) -> bool:
	var it := item(id)
	return not it.is_empty() and equipped(str(it["slot"])) == id


# Only new purchases are gated. Previously owned items and restores are retained.
static func lock_reason(id: String) -> String:
	var car := GameState.get_level("car_level")
	var barn := GameState.get_level("barn_level")
	match id:
		"car_paint_rainbow":
			if car < 1:
				return "Önce bir araba al."
		"car_legend":
			if car < int(ITEMS[id].req_car_level):
				return "Arabanı 5. seviyeye yükselt."
		"sail_rainbow":
			if int(GameState.get_data("boat",{}).get("level",0)) < 2:
				return "Kayığını 2. seviyeye yükselt."
		"decor_home":
			if GameState.get_level("house_level") < 2:
				return "Evini 2. seviyeye yükselt."
		"golden_rod", "golden_bucket", "barn_slot":
			if GameState.get_data("current_map","island") != "autumn":
				return "Sonbahar Adası’nda alabilirsin."
			if id != "golden_rod" and barn < 1:
				return "Önce ahırını kur."
	return ""


static func pack_lock(sku: String) -> String:
	for id in PRODUCTS.get(sku,{}).get("grants",[]):
		if not owned(id) and lock_reason(id) != "":
			return lock_reason(id)
	return ""


## Can the item be worn right now? (Yıldız Turbo needs a level 5 car.)
static func usable(id: String) -> bool:
	var it := item(id)
	if it.is_empty() or not owned(id):
		return false
	return GameState.get_level("car_level") >= int(it.get("req_car_level", 0))


static func equip(id: String) -> bool:
	if not owned(id) or str(item(id)["slot"]) == "":
		return false
	var it := item(id)
	var c := cosmetics()
	c[str(it["slot"])] = id
	_refresh_car_skin(c)
	_save("cosmetics", c)
	GameState.emit_event("store_equip", {"item": id})
	return true


static func unequip(slot: String) -> void:
	var c := cosmetics()
	c[slot] = ""
	_refresh_car_skin(c)
	_save("cosmetics", c)


static func _refresh_car_skin(c: Dictionary) -> void:
	if str(c.get("car_legend", "")) != "":
		c["car_skin"] = "legend"
	elif str(c.get("car_paint", "")) != "":
		c["car_skin"] = "rainbow"
	else:
		c["car_skin"] = ""


static func can_expand_plots() -> bool:
	const Crops := preload("res://scripts/features/farm/crop_data.gd")
	var farm: Dictionary = GameState.get_data("farm", {})
	var unlocked := int(farm.get("unlocked", Crops.START_UNLOCKED))
	return Crops.START_UNLOCKED + Crops.PLOT_PRICES.size() - unlocked >= 2


## Spend gems on an item. Returns "ok", "owned", "unknown", "locked" (needs a better car) or "no_gems".
static func buy_with_gems(id: String) -> String:
	var it := item(id)
	if it.is_empty():
		return "unknown"
	if owned(id):
		return "owned"
	if lock_reason(id) != "":
		return "locked"
	if id == "plots_plus2" and not can_expand_plots():
		return "no_space"
	if not GameState.spend_gems(int(it["price"]), id):
		return "no_gems"
	var p := premium()
	p["gems_spent_total"] = int(p["gems_spent_total"]) + int(it["price"])
	_save("premium", p)
	grant(id)
	equip(id)
	return "ok"


## Items with "no_undo" are one-shot perks that change the world when bought (extra plots are opened, barn capacity
## grows): they have no 5 s undo window and refund_item refuses them (a refund would leave the plots open / animals over capacity).
static func refundable(id: String) -> bool:
	var it := item(id)
	return not it.is_empty() and not bool(it.get("no_undo", false))


## Undo window after a gem purchase: gives the gems back and removes the item.
static func refund_item(id: String) -> bool:
	var it := item(id)
	if it.is_empty() or not owned(id) or not refundable(id):
		return false
	var p := premium()
	(p["owned"] as Array).erase(id)
	p["gems_spent_total"] = maxi(0, int(p["gems_spent_total"]) - int(it["price"]))
	_save("premium", p)
	var slot := str(it["slot"])
	if slot != "" and equipped(slot) == id:
		unequip(slot)
	GameState.add_gems(int(it["price"]), "refund")
	return true


# ---------------------------------------------------------------- gems earned
## One-time milestone gems. Returns the amount given (0 if already claimed / unknown).
static func claim_milestone(key: String, amount: int = -1) -> int:
	var p := premium()
	var got: Array = p["milestones"]
	if got.has(key):
		return 0
	var n := amount if amount >= 0 else int(MILESTONES.get(key, 0))
	if n <= 0:
		return 0
	got.append(key)
	p["gems_earned_total"] = int(p["gems_earned_total"]) + n
	p["hud"] = true
	_save("premium", p)
	GameState.add_gems(n, key)
	return n


static func family_pack() -> bool:
	return bool(premium().get("family_pack", false)) or (simulated_ads_available() and bool(Engine.get_meta("test_premium",false)))


## Daily-login gems (day = 1..7 stamp of the daily card). Once per calendar day; Aile Paketi doubles it.
static func claim_daily_gems(day: int) -> int:
	var p := premium()
	var today := GameState.today_key()
	if str(p["daily_gem_day"]) == today:
		return 0
	var n := 1
	if day == 3:
		n = 3
	elif day == 7:
		n = 8
	if family_pack():
		n *= 2
	p["daily_gem_day"] = today
	p["gems_earned_total"] = int(p["gems_earned_total"]) + n
	p["hud"] = true
	_save("premium", p)
	GameState.add_gems(n, "daily")
	return n


## Daily login gems with an own, never-resetting stamp counter (missed days are simply not counted, nothing is lost).
## Stamp 3 = 3 gems, stamp 7 = 8 gems, others 1; Aile Paketi doubles it. Returns the gems given (0 = already today).
static func claim_daily_auto() -> int:
	var p := premium()
	if str(p["daily_gem_day"]) == GameState.today_key():
		return 0
	var stamp := int(p["stamps"]) + 1
	p["stamps"] = stamp
	_save("premium", p)
	return claim_daily_gems(((stamp - 1) % 7) + 1)


# ---------------------------------------------------------------- parent settings / spending
static func monthly_limit() -> int:
	return int(parent()["monthly_limit_tl"])


static func month_spent() -> float:
	return float(parent()["month_spent_tl"])


static func purchases_enabled() -> bool:
	return bool(parent()["purchases_enabled"])


## "ok", "disabled" (parent switched purchases off) or "limit" (monthly limit reached).
static func can_spend_tl(tl: float) -> String:
	var p := parent()
	if not bool(p["purchases_enabled"]):
		return "disabled"
	var lim := int(p["monthly_limit_tl"])
	if lim >= 0 and float(p["month_spent_tl"]) + tl > float(lim) + 0.001:
		return "limit"
	return "ok"


static func set_parent_value(key: String, value: Variant) -> void:
	var p := parent()
	p[key] = value
	_save("parent", p)


static func next_limit() -> int:
	var i := MONTHLY_LIMITS.find(monthly_limit())
	return int(MONTHLY_LIMITS[(i + 1) % MONTHLY_LIMITS.size()])


static func tl_text(tl: float) -> String:
	return ("%.2f" % tl).replace(".", ",") + " TL"


static func limit_text(lim: int) -> String:
	return "Sınırsız" if lim < 0 else ("%d TL" % lim)


## Give the product after a successful payment and record it. Returns a short result text (for the toast).
static func apply_product(sku: String, receipt: String, store_name: String) -> String:
	var pr: Dictionary = PRODUCTS.get(sku, {})
	if pr.is_empty():
		return ""
	var p := premium()
	var log: Array = p["purchases"]
	log.append({"id": sku, "t": int(GameState.now()), "tl": float(pr["tl"]), "store": store_name,
		"receipt": receipt, "kind": str(pr["kind"])})
	var gems := int(pr.get("gems", 0))
	if bool(pr.get("family", false)) and not bool(p["family_pack"]):
		p["family_pack"] = true
		gems += FAMILY_BONUS_GEMS
	if gems > 0:
		p["gems_bought_total"] = int(p["gems_bought_total"]) + gems
	p["hud"] = true
	_save("premium", p)
	if gems > 0:
		GameState.add_gems(gems, "purchase")
	for g in pr.get("grants", []):
		if grant(str(g)):
			equip(str(g))   # Yıldız Turbo is applied only once the car reaches level 5 (see usable())
	var pa := parent()
	pa["month_spent_tl"] = float(pa["month_spent_tl"]) + float(pr["tl"])
	_save("parent", pa)
	return str(pr["name"])


## Re-apply non-consumable products from the purchase log (new phone / lost save). Gems are never re-given.
static func restore_purchases() -> int:
	var n := 0
	var p := premium()
	for e in p["purchases"]:
		var d: Dictionary = e
		var pr: Dictionary = PRODUCTS.get(str(d.get("id", "")), {})
		if pr.is_empty() or str(pr["kind"]) != "non_consumable":
			continue
		if bool(pr.get("family", false)) and not bool(p["family_pack"]):
			p["family_pack"] = true
			n += 1
		for g in pr.get("grants", []):
			if grant(str(g)):
				n += 1
	_save("premium", p)
	return n


# Independent daily limits. The shop and daily panel share gem_well.
static func ads_left(slot: String = "gem_well") -> int:
	var used := int(ads()["by_slot"].get(slot, 0))
	return maxi(0, int(AD_LIMITS.get(slot, 0)) - used)


static func simulated_ads_available() -> bool:
	return fake_store_enabled() or (OS.has_feature("pirpir_playtest") and not Engine.has_meta("store_force_release"))


static func ios_demo_ads() -> bool:
	if not OS.has_feature("ios") or not Engine.has_singleton("MinikNotify"):
		return false
	var bridge := Engine.get_singleton("MinikNotify")
	return bridge.has_method("hasDemoAds") and bridge.call("hasDemoAds")


static func ads_enabled() -> bool:
	var allowed: Variant = parent()["ads_allowed"]
	return (simulated_ads_available() or ios_demo_ads()) and not family_pack() and (allowed == null or bool(allowed))


static func ad_button_visible(slot: String = "gem_well") -> bool:
	return ads_enabled() and ads_left(slot) > 0


static func record_ad(slot: String) -> void:
	var a := ads()
	a["count"] = int(a["count"]) + 1
	var by: Dictionary = a["by_slot"]
	by[slot] = int(by.get(slot, 0)) + 1
	_save("ads", a)


# ---------------------------------------------------------------- Turkish number words (parent gate)
const _ONES := ["", "bir", "iki", "üç", "dört", "beş", "altı", "yedi", "sekiz", "dokuz"]
const _TENS := ["", "on", "yirmi", "otuz", "kırk", "elli", "altmış", "yetmiş", "seksen", "doksan"]


static func number_words(n: int) -> String:
	n = clampi(n, 1, 99)
	var t := n / 10
	var o := n % 10
	var s := str(_TENS[t])
	if o > 0:
		s += (" " if s != "" else "") + str(_ONES[o])
	return s
