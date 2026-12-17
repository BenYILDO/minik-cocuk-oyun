extends VBoxContainer
## Store panel content. Tabs: "dost" (companions), "alet" (golden tools + early unlocks), "sus" (decor / cosmetics),
## "packs" is a debug-only purchase simulator. Keep it hidden in shipped builds.
## "closet" (everything owned, wear / take off) is still reachable by id. "gems" is an alias of "dost".
##   StorePanel.open(store_node, "dost")
## Picture first: every card has a big drawn picture (StoreArt), prices are gem pictures + numbers.

const StoreData := preload("res://scripts/features/store/store_data.gd")
const StoreArt := preload("res://scripts/features/store/store_art.gd")

var store: Node = null
var tab: String = "dost"
var _undo_banner: Control = null


static func open(store_node: Node, tab_id: String = "dost") -> void:
	if tab_id == "gems":
		tab_id = "dost"
	var p := new()
	p.store = store_node
	p.tab = tab_id
	if UI.is_custom_open():
		UI.update_custom(p)
	else:
		UI.open_custom("Mağaza", p, "shop")


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_build()
	GameState.gems_changed.connect(_on_gems)


func _on_gems(_g: int) -> void:
	_refresh()


func _refresh() -> void:
	if is_inside_tree():
		_build()


func _process(_d: float) -> void:
	if _undo_banner != null and is_instance_valid(_undo_banner) and store != null and not store.call("undo_available"):
		_undo_banner.queue_free()
		_undo_banner = null


func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_undo_banner = null


func _build() -> void:
	_clear()
	if tab == "packs" and not StoreData.fake_store_enabled():
		tab = "dost"
	_build_tabs()
	if store != null and bool(store.call("undo_available")) and StoreData.refundable(str(store.get("_undo_id"))):
		_build_undo()
	match tab:
		"closet":
			_build_closet()
		"packs":
			_build_packs()
		_:
			_build_items(tab)


# ---------------------------------------------------------------- shared bits
func _build_tabs() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	var defs := [["dost", "Dostlar", "cat", UI.COL_ORANGE], ["alet", "Altın Aletler", "golden_can", Color(0.85, 0.62, 0.1)],
		["sus", "Süsler", "hat_crown", UI.COL_BLUE]]
	if StoreData.fake_store_enabled():
		defs.append(["packs", "Elmas Paketleri", "gems_2", UI.COL_PURPLE])
	for d in defs:
		var id: String = d[0]
		var b := UI.make_button(str(d[1]), d[3], Vector2(0, 76), 22)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var art := StoreArt.make(str(d[2]), 40)
		art.position = Vector2(6, 18)
		b.add_child(art)
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if id == tab:
			b.disabled = true
		b.pressed.connect(func() -> void: open(store, id))
		row.add_child(b)
	row.add_child(_gem_chip())


func _gem_chip() -> Control:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UI.make_style(Color(0.15, 0.12, 0.28, 0.95), 30, Color(0.45, 0.85, 1.0), 4, 14, 4, 8))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	chip.add_child(h)
	h.add_child(StoreArt.make("gem", 44))
	var l := UI.make_label(str(GameState.gems), 34, Color.WHITE, true)
	l.name = "GemCount"
	h.add_child(l)
	return chip


func _build_undo() -> void:
	var it: Dictionary = StoreData.item(str(store.get("_undo_id")))
	var card := UI.make_card(Color(0.9, 1.0, 0.9), Color(0.4, 0.8, 0.4))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)
	h.add_child(StoreArt.tile(str(it.get("art", "gem")), 64, it.get("col", UI.COL_BLUE)))
	var l := UI.make_label("Aldın! Vazgeçersen elmasların geri gelir.", 24, UI.COL_INK, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	var b := UI.make_button("Vazgeç", UI.COL_RED, Vector2(170, 64), 26)
	b.pressed.connect(func() -> void:
		store.call("undo_last")
		_build())
	h.add_child(b)
	add_child(card)
	_undo_banner = card


func _price_row(price: int, size: int = 30) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 6)
	h.add_child(StoreArt.make("gem", size + 8))
	h.add_child(UI.make_label(str(price), size, UI.COL_INK, true))
	return h


func _card_shell(art: String, col: Color, art_size: float = 120.0) -> Array:
	var card := UI.make_card()
	card.custom_minimum_size.x = 330
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	var tile := StoreArt.tile(art, art_size, col)
	tile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(tile)
	return [card, v]


# ---------------------------------------------------------------- tabs: diamond items
func _build_items(tab_id: String) -> void:
	if tab_id == "alet":
		add_child(_note("Elmasla aldığın altın aletler hemen çalışır. Sularken, balık tutarken ve süt sağarken ayrıca seçmen gerekmez."))
	elif tab_id == "sus":
		add_child(_note("Süsünü elmasla al. Takmak için Seç, kaldırmak için Çıkar düğmesine dokun. Boya arabanda, yelken kayığında görünür."))
	else:
		add_child(_note("Günlük ödüllerden ve görevlerden elmas kazan. Bir dost alıp Seç düğmesiyle yanına çağır."))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	add_child(grid)
	for id in StoreData.items_in_tab(tab_id):
		grid.add_child(_item_card(id))
	if StoreData.ad_button_visible():
		var ad := UI.make_button("+%d elmas" % StoreData.AD_GEMS, UI.COL_NIGHT, Vector2(380, 84), 30)
		var film := StoreArt.make("film", 56)
		film.position = Vector2(12, 14)
		ad.add_child(film)
		ad.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var cap := UI.make_label("Reklam", 20, UI.COL_GOLD, true)
		cap.position = Vector2(76, 4)
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ad.add_child(cap)
		ad.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ad.pressed.connect(func() -> void:
			store.call("watch_ad", "gem_well", func(_ok: bool) -> void: _refresh()))
		add_child(ad)


func _item_card(id: String) -> Control:
	var it := StoreData.item(id)
	var parts := _card_shell(str(it["art"]), it["col"] as Color, 130.0)
	var card: Control = parts[0]
	var v: VBoxContainer = parts[1]
	var nm := UI.make_label(str(it["name"]), 26, UI.COL_INK, true)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nm)
	var ds := _note(str(it["desc"]))
	ds.custom_minimum_size.y = 52
	v.add_child(ds)
	var price := int(it["price"])
	var slot := str(it["slot"])
	if StoreData.owned(id):
		var worn := slot == "" or StoreData.is_equipped(id)
		var b := UI.make_button("Kullanılıyor" if worn else "Seç", UI.COL_MUTED if worn else UI.COL_GREEN, Vector2(220, 68), 28, "check")
		b.disabled = worn
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func() -> void:
			StoreData.equip(id)
			_build())
		v.add_child(b)
		if slot != "" and worn:
			var off := UI.make_button("Çıkar", UI.COL_ORANGE, Vector2(140, 48), 22)
			off.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			off.pressed.connect(func() -> void:
				StoreData.unequip(slot)
				_build())
			v.add_child(off)
		var need := int(it.get("req_car_level", 0))
		if need > 0 and not StoreData.usable(id):
			v.add_child(_note("Araba %d. seviye olunca görünür" % need))
		return card
	if id == "plots_plus2" and not StoreData.can_expand_plots():
		v.add_child(_note("Ada 1’de açılacak iki parsel kalmadı."))
		return card
	v.add_child(_price_row(price))
	var need_lvl := int(it.get("req_car_level", 0))
	if need_lvl > 0 and GameState.get_level("car_level") < need_lvl:
		v.add_child(_note("Önce araban %d. seviye olmalı" % need_lvl, true))
		return card
	if GameState.can_afford_gems(price):
		var buy := UI.make_button("Al", UI.COL_GREEN, Vector2(200, 72), 32, "check")
		buy.name = "Buy_" + id
		buy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		buy.pressed.connect(func() -> void: _confirm_buy(id))
		v.add_child(buy)
	else:
		var left := price - GameState.gems
		var bar := UI.make_progress_bar(float(GameState.gems), float(price), Color(0.3, 0.75, 1.0), 22)
		v.add_child(bar)
		var l := UI.make_label("%d elmas kaldı" % left, 24, UI.COL_MUTED, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		if not StoreData.fake_store_enabled():
			var hint := UI.make_label("Her gün elmas kazanabilirsin!", 20, UI.COL_MUTED)
			hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(hint)
			return card
		var more := UI.make_button("Elmas al", UI.COL_PURPLE, Vector2(220, 60), 26, "gift")
		more.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		more.pressed.connect(func() -> void: open(store, "packs"))
		v.add_child(more)
	return card


func _note(text: String, lock: bool = false) -> Label:
	var l := UI.make_label(text, 20, UI.COL_MUTED if not lock else UI.COL_RED, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _confirm_buy(id: String) -> void:
	var it := StoreData.item(id)
	var extra := StoreArt.tile(str(it["art"]), 130, it["col"] as Color)
	var holder := CenterContainer.new()
	holder.add_child(extra)
	var row := _price_row(int(it["price"]), 34)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.add_child(holder)
	box.add_child(row)
	var ask := str(it["name"]) if StoreData.refundable(id) else "%s\nBir kere alınır, geri alınmaz." % str(it["name"])
	UI.open_dialog("Alalım mı?", ask,
		[{"id": "yes", "text": "Evet", "icon": "check"}, {"id": "no", "text": "Hayır", "color": UI.COL_RED}],
		Callable(store, "confirm_item").bind(id, tab),
		box, "gift")


# ---------------------------------------------------------------- tab: closet
func _build_closet() -> void:
	var any := false
	var names := {"hat": "Şapka", "pet": "Dostum", "car_paint": "Araba boyası", "car_legend": "Efsane araba", "sail": "Yelken"}
	for slot in StoreData.SLOTS:
		var ids: Array = []
		for id in StoreData.ITEM_ORDER:
			if str(StoreData.item(id)["slot"]) == slot and StoreData.owned(id):
				ids.append(id)
		if ids.is_empty():
			continue
		any = true
		var head := UI.make_label(str(names.get(slot, slot)), 28, Color(0.72, 0.36, 0.05), true)
		add_child(head)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		add_child(row)
		for id in ids:
			var it := StoreData.item(id)
			var parts := _card_shell(str(it["art"]), it["col"] as Color, 96.0)
			var v: VBoxContainer = parts[1]
			var nm := UI.make_label(str(it["name"]), 24, UI.COL_INK, true)
			nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(nm)
			var worn := StoreData.is_equipped(id)
			var b := UI.make_button("Çıkar" if worn else "Tak", UI.COL_ORANGE if worn else UI.COL_GREEN, Vector2(180, 64), 28, "" if worn else "check")
			b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			b.pressed.connect(func() -> void:
				if worn:
					StoreData.unequip(slot)
				else:
					StoreData.equip(id)
				_build())
			v.add_child(b)
			row.add_child(parts[0])
	if not any:
		var l := UI.make_label("Henüz bir şeyin yok. Elmas topla!", 30, UI.COL_MUTED, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(l)
		add_child(StoreArt.make("gem", 120))


# ---------------------------------------------------------------- tab: packs (parent area)
func _build_packs() -> void:
	var lim := StoreData.monthly_limit()
	var info := UI.make_label("Bu ay: %s / %s" % [StoreData.tl_text(StoreData.month_spent()), StoreData.limit_text(lim)], 28, UI.COL_INK, true)
	add_child(info)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	add_child(grid)
	for sku in StoreData.PRODUCT_ORDER:
		grid.add_child(_product_card(sku))
	add_child(_parent_corner())


func _have_product(sku: String) -> bool:
	var pr: Dictionary = StoreData.PRODUCTS[sku]
	if str(pr["kind"]) != "non_consumable":
		return false
	if bool(pr.get("family", false)):
		return StoreData.family_pack()
	for g in pr.get("grants", []):
		if not StoreData.owned(str(g)):
			return false
	return not (pr.get("grants", []) as Array).is_empty()


func _product_card(sku: String) -> Control:
	var pr: Dictionary = StoreData.PRODUCTS[sku]
	var parts := _card_shell(str(pr["art"]), UI.COL_BLUE if int(pr.get("gems", 0)) > 0 else Color(0.95, 0.5, 0.35), 110.0)
	var v: VBoxContainer = parts[1]
	var nm := UI.make_label(str(pr["name"]), 26, UI.COL_INK, true)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nm)
	v.add_child(_note(str(pr["desc"])))
	var tl := UI.make_label(StoreData.tl_text(float(pr["tl"])), 32, Color(0.72, 0.36, 0.05), true)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tl)
	var check := StoreData.can_spend_tl(float(pr["tl"]))
	var label := "Satın al"
	var dis := false
	if _have_product(sku):
		label = "Sende var"
		dis = true
	elif check == "disabled":
		label = "Kapalı"
		dis = true
	elif check == "limit":
		label = "Aylık sınır"
		dis = true
	var b := UI.make_button(label, UI.COL_GREEN, Vector2(220, 68), 28, "" if dis else "check")
	b.disabled = dis
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void: _confirm_product(sku))
	v.add_child(b)
	return parts[0]


## Real-money purchase: straight to the platform store, which shows its own confirmation / password.
func _confirm_product(sku: String) -> void:
	store.call("purchase_product", sku, func(_st: String) -> void: open(store, "packs"))


## Parent-corner setting change, then the packs tab is rebuilt.
func _change_setting(_why: String, change: Callable) -> void:
	change.call()
	_build()


func _parent_corner() -> Control:
	var card := UI.make_card(Color(0.95, 0.93, 1.0), Color(0.62, 0.42, 0.95))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	v.add_child(UI.make_label("Ebeveyn Köşesi", 28, Color(0.4, 0.25, 0.7), true))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 10)
	v.add_child(row)
	var lim := UI.make_button("Aylık sınır: %s" % StoreData.limit_text(StoreData.monthly_limit()), UI.COL_BLUE, Vector2(330, 64), 24)
	lim.pressed.connect(func() -> void:
		_change_setting("Aylık sınır", func() -> void:
			StoreData.set_parent_value("monthly_limit_tl", StoreData.next_limit())))
	row.add_child(lim)
	var on := StoreData.purchases_enabled()
	var en := UI.make_button("Satın alma: %s" % ("Açık" if on else "Kapalı"), UI.COL_GREEN if on else UI.COL_RED, Vector2(300, 64), 24)
	en.pressed.connect(func() -> void:
		_change_setting("Satın alma açık/kapalı", func() -> void:
			StoreData.set_parent_value("purchases_enabled", not StoreData.purchases_enabled())))
	row.add_child(en)
	if StoreData.fake_store_enabled():
		var a: Variant = StoreData.parent()["ads_allowed"]
		var txt := "Reklam: sorulmadı" if a == null else ("Reklam: izinli" if bool(a) else "Reklam: kapalı")
		var ab := UI.make_button(txt, UI.COL_ORANGE, Vector2(300, 64), 24)
		ab.pressed.connect(func() -> void:
			_change_setting("Reklam izni", func() -> void:
				var cur: Variant = StoreData.parent()["ads_allowed"]
				StoreData.set_parent_value("ads_allowed", true if cur == null else not bool(cur))))
		row.add_child(ab)
	var rs := UI.make_button("Geri yükle", UI.COL_PURPLE, Vector2(240, 64), 24)
	rs.pressed.connect(func() -> void:
		store.call("restore_purchases")
		_build())
	row.add_child(rs)
	var hist := StoreData.premium()["purchases"] as Array
	v.add_child(UI.make_label("Satın alma geçmişi: %d" % hist.size(), 22, UI.COL_MUTED))
	var note := UI.make_label("Test mağazası: gerçek para çekilmez.", 20, UI.COL_MUTED)
	v.add_child(note)
	return card
