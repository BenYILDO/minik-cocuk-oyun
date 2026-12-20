extends Node
## Store feature (fake store, no real money): diamond shop, parent gate, test purchases, rewarded-ad slot, gem sources.
## Group "store_feature". Loaded on every map (main.gd) so diamonds and bought items travel to every island.
## Docs: docs/MAGAZA_AKISI.md. Real Google Play Billing / StoreKit later only replaces `purchase_backend`.
##
## Events emitted: store_grant{item}, store_equip{item}, gems_earned{amount,reason}, gems_spent{amount,item},
##                 store_purchase{sku,tl}, store_ad{slot}
## Events listened: tutorial_done, house_upgrade, car_buy, dog_buy, harbor_level, boat_built, album_new

const StoreData := preload("res://scripts/features/store/store_data.gd")
const StorePanel := preload("res://scripts/features/store/store_panel.gd")
const FakePurchase := preload("res://scripts/features/store/fake_purchase_backend.gd")
const FakeAd := preload("res://scripts/features/store/fake_ad_backend.gd")

var purchase_backend: RefCounted = null
var ad_backend: RefCounted = null
var _undo_id: String = ""
var _undo_until: float = 0.0


func _ready() -> void:
	add_to_group("store_feature")
	purchase_backend = FakePurchase.new()
	if StoreData.ios_demo_ads():
		ad_backend = preload("res://scripts/features/store/ios_ad_backend.gd").new(Engine.get_singleton("MinikNotify"),get_tree())
	else:
		ad_backend = FakeAd.new()
	GameState.game_event.connect(_on_event)
	# a player who already finished the guide gets the daily diamond on arrival
	get_tree().create_timer(2.5).timeout.connect(_claim_daily)


# ---------------------------------------------------------------- gem sources
var _uses := {}

func _suggest_tool(ev: String) -> void:
	var id: String = {"water":"golden_can","fish_catch":"golden_rod","animal_collect":"golden_bucket"}.get(ev,"")
	if id == "" or StoreData.owned(id) or StoreData.lock_reason(id) != "" or not GameState.get_flag("tutorial_done"):
		return
	var tips: Dictionary = GameState.get_data("tool_tips",{})
	if tips.get(id) == GameState.today_key() or GameState.now() - float(tips.get("last",0)) < 300:
		return
	_uses[id] = int(_uses.get(id,0)) + 1
	if _uses[id] < 3:
		return
	tips[id] = GameState.today_key()
	tips.last = GameState.now()
	GameState.set_data("tool_tips",tips)
	var text: String = {
		"golden_can":"Altın Sulama Kabı ile tek seferde 9 parsele kadar sula!",
		"golden_rod":"Altın Olta nadir balık şansını artırır.",
		"golden_bucket":"Altın Kova hazır hayvan ürünlerini birlikte toplar."
	}[id]
	UI.toast_icon("shop","Mağaza • " + text,UI.COL_GOLD)


func _on_event(ev: String, p: Dictionary) -> void:
	if not p.get("rain",false):
		_suggest_tool(ev)
	match ev:
		"tutorial_done":
			_give_milestone("tutorial")
			get_tree().create_timer(3.0).timeout.connect(_claim_daily)
		"quest_complete":
			_first_quest_gift()
		"house_upgrade":
			_give_milestone("house_%d" % int(p.get("level", 0)))
		"car_buy":
			_give_milestone("car_buy")
		"dog_buy":
			_give_milestone("dog_buy")
		"harbor_level":
			_give_milestone("harbor_%d" % int(p.get("level", 0)))
		"boat_built":
			_give_milestone("boat_built")
		"album_new":
			_check_album()


## First finished quest: +30 gems and a hint about what gems are for (shown once).
func _first_quest_gift() -> void:
	if not GameState.get_flag("tutorial_done") or StoreData.premium()["milestones"].has("first_quest"):
		return
	_give_milestone("first_quest")
	get_tree().create_timer(2.4).timeout.connect(func() -> void:
		UI.toast("Elmasla Mağaza'dan dost ve altın alet alırsın!", Color(0.6, 0.9, 1.0)))


func _give_milestone(key: String) -> void:
	if not StoreData.MILESTONES.has(key):
		return
	var n := StoreData.claim_milestone(key)
	if n > 0:
		_gem_toast(n)


func _check_album() -> void:
	var h := get_tree().get_first_node_in_group("harbor_feature")
	if h == null or not h.has_method("album_count"):
		return
	var c := int(h.call("album_count"))
	for k in [3, 6, 9, 12, 13]:
		if c >= k:
			_give_milestone("album_%d" % k)


func _claim_daily() -> void:
	if not GameState.get_flag("tutorial_done"):
		return   # the diamond counter stays hidden until the guide is over
	var n := StoreData.claim_daily_auto()
	if n > 0:
		_gem_toast(n)


func _gem_toast(n: int) -> void:
	UI.toast("+%d elmas!" % n, Color(0.6, 0.9, 1.0))
	Sfx.play("coin")


# ---------------------------------------------------------------- panel
func open_panel(tab: String = "dost") -> void:
	if not StoreData.store_seen():
		StoreData.mark_store_seen()
		GameState.emit_event("store_seen", {})   # the HUD "Yeni!" badge listens
	StorePanel.open(self, tab)


# ---------------------------------------------------------------- diamond items (child-facing, no parent gate)
## Spends gems. Returns StoreData.buy_with_gems result. On success a 5 s undo window starts (not for "no_undo" perks).
func confirm_item(choice: String, id: String, tab: String) -> void:
	if choice == "yes":
		var result := buy_item(id)
		if result == "no_gems":
			UI.toast("Yeterli elmasın yok.", Color(1.0, 0.8, 0.6))
		elif result == "no_space":
			UI.toast("İki parsel için yer kalmadı.")
		elif result == "locked":
			UI.toast("Önce arabanı geliştir.")
	open_panel(tab)


func buy_item(id: String) -> String:
	var r := StoreData.buy_with_gems(id)
	if r == "ok":
		if StoreData.refundable(id):
			_undo_id = id
			_undo_until = Time.get_ticks_msec() / 1000.0 + StoreData.UNDO_SEC
		else:
			_undo_id = ""   # one-shot perks (extra plots / barn slot) cannot be undone
		GameState.save_game()
		var nm := str(StoreData.item(id).get("name", ""))
		UI.celebrate(nm, "Seninle geliyor!" if str(StoreData.item(id).get("slot", "")) == "pet" else "Hemen kullanabilirsin!", "gift")
	return r


func undo_available() -> bool:
	return _undo_id != "" and Time.get_ticks_msec() / 1000.0 <= _undo_until


## "Vazgeç": gives the gems back (only inside the undo window).
func undo_last() -> bool:
	if not undo_available():
		return false
	var id := _undo_id
	_undo_id = ""
	var refunded := StoreData.refund_item(id)
	if refunded:
		GameState.save_game()
	return refunded


# ---------------------------------------------------------------- real-money products (fake)
## Starts the purchase of `sku`. Needs a passed parent gate. cb(status) with
## "ok" | "disabled" | "limit" | "unknown" | "cancelled" | "failed" | "unavailable".
func purchase_product(sku: String, cb: Callable = Callable()) -> String:
	var res := _precheck(sku)
	if res != "ok":
		if cb.is_valid():
			cb.call(res)
		return res
	purchase_backend.call("purchase", sku, func(r: Dictionary) -> void:
		var status := str(r.get("status", "failed"))
		if bool(r.get("ok", false)):
			var nm := StoreData.apply_product(sku, str(r.get("receipt", "")), str(r.get("store", "fake")))
			GameState.emit_event("store_purchase", {"sku": sku, "tl": float(StoreData.PRODUCTS[sku]["tl"])})
			UI.celebrate("Teşekkürler!", nm, "gift")
			status = "ok"
		elif status == "failed":
			UI.toast("Olmadı, hiçbir şey düşmedi.", Color(1.0, 0.8, 0.6))
		if cb.is_valid():
			cb.call(status))
	return "pending"


func _precheck(sku: String) -> String:
	var pr: Dictionary = StoreData.PRODUCTS.get(sku, {})
	if pr.is_empty():
		return "unknown"
	if not bool(purchase_backend.call("is_available")):
		return "unavailable"
	if StoreData.pack_lock(sku) != "":
		return "locked"
	return StoreData.can_spend_tl(float(pr["tl"]))


func restore_purchases() -> int:
	var n := StoreData.restore_purchases()
	if n > 0:
		UI.toast("%d şey geri geldi." % n, Color(0.7, 1.0, 0.7))
	else:
		UI.toast("Geri yüklenecek bir şey yok.", Color.WHITE)
	return n


# Only one video at a time. Ignore duplicate callbacks and stale completions.
var _ad_serial := 0
var _active_ad := 0


func _can_watch(slot: String) -> bool:
	if slot == "upgrade":
		return StoreData.simulated_ads_available() and not StoreData.ios_demo_ads() and StoreData.ads_enabled() and bool(ad_backend.call("is_available"))
	if not StoreData.ad_button_visible(slot) or not ad_backend.call("is_available"):
		return false
	if slot == "daily_x2":
		var quests := get_tree().get_first_node_in_group("quest_manager")
		return quests != null and quests.has_claimable_daily_login()
	return true


func watch_ad(slot: String = "gem_well", done: Callable = Callable()) -> bool:
	if _active_ad != 0 or not _can_watch(slot):
		return false
	if StoreData.parent()["ads_allowed"] == null:
		_ask_ad_permission(slot, done)
	else:
		_run_ad(slot, done)
	return true


func _ask_ad_permission(slot: String, done: Callable) -> void:
	UI.open_dialog("Reklam izni", "Kısa ödüllü reklam izleyebilsin mi? (Reklamlar isteğe bağlıdır.)",
		[{"id": "yes", "text": "Evet", "icon": "check"}, {"id": "no", "text": "Hayır", "color": UI.COL_RED}],
		func(id: String) -> void:
			StoreData.set_parent_value("ads_allowed", id == "yes")
			if id == "yes":
				_run_ad(slot, done)
			elif done.is_valid():
				done.call(false), null, "lock")


func _run_ad(slot: String, done: Callable) -> void:
	if _active_ad != 0 or not _can_watch(slot):
		if done.is_valid():
			done.call(false)
		return
	_ad_serial += 1
	_active_ad = _ad_serial
	ad_backend.call("show_rewarded", slot, _finish_ad.bind(_active_ad, GameState.today_key(), slot, done))


func _finish_ad(completed: bool, ticket: int, day: String, slot: String, done: Callable) -> void:
	if _active_ad != ticket:
		return
	_active_ad = 0
	if slot == "upgrade":
		if done.is_valid():
			done.call(completed and StoreData.ads_enabled())
		return
	var earned := completed and day == GameState.today_key() and StoreData.ad_button_visible(slot)
	if earned and slot == "daily_x2":
		var quests := get_tree().get_first_node_in_group("quest_manager")
		earned = quests != null and quests.has_claimable_daily_login()
	if earned:
		StoreData.record_ad(slot)
		match slot:
			"daily_x2":
				get_tree().get_first_node_in_group("quest_manager")._claim_daily_login(2)
			"coin_pouch":
				GameState.add_coins(StoreData.AD_COINS, "ad")
				UI.toast("+%d altın" % StoreData.AD_COINS, UI.COL_GOLD)
			"gem_well":
				var p := StoreData.premium()
				p["gems_earned_total"] = int(p["gems_earned_total"]) + StoreData.AD_GEMS
				p["hud"] = true
				GameState.set_data("premium", p)
				GameState.add_gems(StoreData.AD_GEMS, "ad")
				_gem_toast(StoreData.AD_GEMS)
		GameState.emit_event("store_ad", {"slot": slot})
		GameState.save_game()
	if done.is_valid():
		done.call(earned)
