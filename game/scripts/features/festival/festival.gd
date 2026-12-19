extends Node

const C := preload("res://scripts/features/festival/catalog.gd")
const Q := preload("res://scripts/features/quests/quest_data.gd")
const Store := preload("res://scripts/features/store/store_data.gd")
const Wheel := preload("res://scripts/features/festival/wheel.gd")
const Village := preload("res://scripts/features/festival/village.gd")
var state: Dictionary
var island: String
var village: Node3D
var homestead := preload("res://scripts/features/festival/homestead.gd").new()
var elapsed := 0.0
var raining := false
var country: Node3D
var weather_time := 0.0

func _ready() -> void:
	add_to_group("festival")
	island = GameState.get_data("current_map","island")
	state = GameState.get_data("festival",{})
	weather_time = float(state.get("weather",0.0))
	state.merge({"jobs":{}, "stats":{}, "claimed":[], "levels":{}})
	day()
	save()
	add_child(homestead)
	GameState.game_event.connect(event)
	call_deferred("build")

func build() -> void:
	village = Village.new()
	add_child(village)
	village.setup(self)
	homestead.build()
	if island == "winter":
		add_child(preload("res://scripts/features/festival/mine.gd").new())
	if island != "winter" and DisplayServer.get_name() != "headless":
		country = preload("res://scripts/features/festival/countryside.gd").new()
		add_child(country)

func save() -> void:
	GameState.set_data("festival",state)

func day() -> Dictionary:
	var key := GameState.today_key()
	if state.get("day",{}).get("key","") != key:
		state.day = {"key":key,"orders":[],"chests":[],"spin":false,"harvest":{}}
		save()
	return state.day

func _process(delta: float) -> void:
	weather_time += delta
	elapsed += delta
	if elapsed < 1.0 or not is_instance_valid(village):
		return
	elapsed = 0
	state.weather = fmod(weather_time,600.0)
	if get_parent()._d.last_login != GameState.today_key():
		day()
		get_parent()._load_state()
		get_parent()._save()
		village.refresh_chest()
	var farm := get_tree().get_first_node_in_group("farm")
	var lesson := get_tree().get_first_node_in_group("tutorial")
	var rain: bool = farm != null and island != "winter" and GameState.get_flag("tutorial_done") and (lesson == null or not lesson.is_active()) and int(weather_time) % 600 >= 510
	if rain != raining:
		raining = rain
		village.rain.emitting = rain
		if not rain and country != null:
			country.after_rain()
		if rain:
			UI.toast("Yağmur başladı • Tarlalar sulanıyor",UI.COL_BLUE)
	if rain:
		water_fields()

func water_fields() -> void:
	for group in ["farm_plot","farm_plot2"]:
		for plot in get_tree().get_nodes_in_group(group):
			plot._water_one(false,true)

func event(kind: String, p: Dictionary) -> void:
	if kind == "quest_complete":
		if not UI.is_panel_open():
			UI.fly_coins(UI.get_viewport().get_visible_rect().size * 0.5,UI._coin_target(),7)
		return
	if kind == "harvest" and p.has("crop") and int(p.get("count",0)) > 0:
		day().harvest = {"crop":p.crop,"count":int(p.count)}
		bump(kind,int(p.count))
	elif kind in ["fish_catch","travel"]:
		bump(kind)

func bump(key: String, n := 1) -> void:
	state.stats[key] = int(state.stats.get(key,0)) + n
	save()

func progress(key: String) -> int:
	if key == "quests":
		return GameState.get_data("quests",{}).get("completed",[]).size()
	return int(state.stats.get(key,0))

func claim_badge(key: String) -> bool:
	var badge: Array = C.BADGES[key]
	if state.claimed.has(key) or progress(key) < badge[1]:
		return false
	state.claimed.append(key)
	GameState.add_gems(badge[2],"badge")
	save()
	UI.celebrate(badge[0],"+%d elmas" % badge[2],"trophy")
	return true

func chest() -> bool:
	if day().chests.has(island):
		return false
	day().chests.append(island)
	GameState.add_coins(35,"chest")
	GameState.add_gems(1,"chest")
	bump("chests")
	village.refresh_chest()
	UI.celebrate("Gizli sandık","+35 altın  •  +1 elmas","star")
	return true

func stock(id: String) -> int:
	var reserved: Dictionary = preload("res://scripts/features/farm/farm.gd")._reserved()
	return maxi(0,GameState.get_count(id) - int(reserved.get(id,0)))

func orders() -> Array:
	var seed_value := absi(str(day().key).hash())
	var order := [["crop_carrot",3,60],["crop_tomato",2,80],["crop_carrot",5,95]]
	if seed_value % 2:
		order[0] = ["crop_tomato",3,110]
		order[1] = ["crop_carrot",2,45]
	if GameState.get_data("unlocked_maps",[]).has("autumn") or island != "island":
		var key: String = C.GOODS.keys()[seed_value % C.GOODS.size()]
		order[2] = [key,1,int(C.GOODS[key][3])+80]
	elif seed_value % 3 == 0:
		order[2] = ["crop_tomato",4,145]
	return order

func deliver(i: int, date: String, quote: Array) -> bool:
	if date != day().key or day().orders.has(i) or orders()[i] != quote or stock(quote[0]) < quote[1]:
		return false
	day().orders.append(i)
	GameState.remove_item(quote[0],quote[1])
	GameState.add_coins(quote[2],"order")
	bump("orders")
	homestead.earn(20)
	UI.toast("Teslim edildi  +%d altın" % quote[2],UI.COL_GOLD)
	return true

func workshop(id: String) -> String:
	return "nal" if C.BARS.has(id) else id

func busy(id: String) -> bool:
	for job in state.jobs:
		if workshop(job)==workshop(id):
			return true
	return false

func level(id: String) -> int:
	return int(state.levels.get(workshop(id),1))

func upgrade(id: String, expected: int) -> bool:
	id = workshop(id)
	if island != "autumn" or not C.GOODS.has(id) or expected != level(id) or expected >= 3 or busy(id):
		return false
	if not GameState.spend_coins(expected * 250,"workshop"):
		return false
	state.levels[id] = expected + 1
	save()
	UI.celebrate(C.GOODS[id][0],"Seviye %d" % (expected+1))
	return true

func duration(id: String) -> int:
	return ceili(float(C.spec(id)[2]) * (1.0 - (level(id)-1)*0.2))

func start(id: String) -> bool:
	if island != "autumn" or not C.GOODS.has(workshop(id)) or busy(id):
		return false
	var spec := C.spec(id)
	for key in spec[1]:
		if stock(key) < spec[1][key]:
			return false
	if spec[5] > 0 and not GameState.spend_coins(spec[5],"iron"):
		return false
	state.jobs[id] = GameState.now() + duration(id)
	for key in spec[1]:
		GameState.remove_item(key,spec[1][key])
	save()
	return true

func collect(id: String) -> bool:
	if not state.jobs.has(id) or state.jobs[id] > GameState.now():
		return false
	state.jobs.erase(id)
	GameState.add_item(id)
	bump("craft")
	homestead.earn(10)
	UI.toast("+1 " + C.NAMES[id],UI.COL_GOLD)
	return true

func spin() -> int:
	if day().spin and not day().get("extra",false):
		return -1
	day().spin = true
	day().extra = false
	var index := randi_range(0,C.PRIZES.size()-1)
	var prize: Array = C.PRIZES[index]
	day().last = index
	match prize[0]:
		"coin": GameState.add_coins(prize[1],"wheel")
		"gem": GameState.add_gems(prize[1],"wheel")
		_: GameState.add_item(prize[0],prize[1])
	bump("spin")
	GameState.save_game()
	return index

func available(slot: String) -> bool:
	if Store.family_pack():
		return Store.ads_left(slot) > 0
	var store := get_tree().get_first_node_in_group("store_feature")
	return store != null and store._can_watch(slot)

func bonus(slot: String, action: Callable) -> void:
	if not available(slot):
		return
	if Store.family_pack():
		var limits := Store.ads()
		limits.by_slot[slot] = int(limits.by_slot.get(slot,0)) + 1
		GameState.set_data("ads",limits)
		action.call()
	else:
		get_tree().get_first_node_in_group("store_feature").watch_ad(slot,func(ok: bool) -> void:
			if ok and action.is_valid():
				action.call())

func extra_spin() -> void:
	day().extra = true
	save()
	open_wheel()

func double_crop(quote: Dictionary) -> void:
	if quote.is_empty() or quote != day().harvest:
		return
	day().harvest = {}
	GameState.add_item("crop_"+quote.crop,quote.count)
	save()
	UI.toast("+%d %s" % [quote.count,Q.item_name("crop_"+quote.crop)],UI.COL_GREEN)
	get_parent().open_daily_panel()

func speed(id: String, deadline: float) -> void:
	if state.jobs.get(id) == deadline:
		state.jobs[id] = GameState.now()
		save()
	open_workshops(id)

func box() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",10)
	return v

func button(parent: Node, title: String, col: Color, action: Callable, icon := "") -> Button:
	var b := UI.make_button(title,col,Vector2(0,64),22,icon)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func label(parent: Node, title: String, col := UI.COL_INK) -> Label:
	var l := UI.make_label(title,21,col,true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

func row(parent: Node) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation",10)
	parent.add_child(r)
	return r

func suffix() -> String:
	return "  •  Premium" if Store.family_pack() else "  •  Reklam"

func menu(v: Node) -> void:
	var r := row(v)
	button(r,"Şans Çarkı",UI.COL_PURPLE,open_wheel,"star")
	button(r,"Siparişler",UI.COL_BLUE,open_orders,"basket")
	var r2 := row(v)
	button(r2,"Başarımlar",UI.COL_ORANGE,open_badges,"trophy")
	button(r2,"Atölyeler",Color("258b85"),open_workshops,"hammer")
	var crop: Dictionary = day().harvest
	if not crop.is_empty() and available("harvest_x2"):
		button(v,"Son hasadı 2 katına çıkar  +%d %s" % [crop.count,Q.item_name("crop_"+crop.crop)] + suffix(),UI.COL_GREEN,bonus.bind("harvest_x2",double_crop.bind(crop.duplicate())))

func back(v: Node) -> void:
	button(v,"Günlük ödüllere dön",UI.COL_BLUE,get_parent().open_daily_panel,"calendar")

func open_wheel() -> void:
	var v := box()
	var wheel := Wheel.new()
	v.add_child(wheel)
	var info := label(v,"Her gün bir ücretsiz çevirme")
	if day().has("last"):
		var last: int = day().last
		wheel.angle = -last * Wheel.ARC
		info.text = prize_text(last)
	if not day().spin or day().get("extra",false):
		var b := button(v,"Çevir  •  Ücretsiz",UI.COL_PURPLE,roll.bind(wheel,info),"star")
		b.name = "Roll"
	elif available("wheel"):
		button(v,"Bir kez daha çevir" + suffix(),UI.COL_ORANGE,bonus.bind("wheel",extra_spin))
	else:
		label(v,"Yeni hak yarın",UI.COL_MUTED)
	back(v)
	UI.open_custom("Şans Çarkı",v,"star")

func prize_text(index: int) -> String:
	var prize: Array = C.PRIZES[index]
	var name_text: String = {"coin":"altın","gem":"elmas"}.get(prize[0],Q.item_name(prize[0]))
	return "Kazandın!  +%d %s" % [prize[1],name_text]

func roll(wheel: Control, info: Label) -> void:
	var index := spin()
	if index < 0:
		return
	wheel.get_parent().get_node("Roll").disabled = true
	info.text = "Çark dönüyor…"
	wheel.spin(index,func() -> void:
		Sfx.play("celebrate")
		open_wheel())

func open_orders() -> void:
	var v := box()
	label(v,"Gece yarısı yenilenir  •  Görev malzemeleri korunur")
	var items := orders()
	for i in items.size():
		var item: Array = items[i]
		var delivered: bool = day().orders.has(i)
		var qty := stock(item[0])
		var text := "%s  %d/%d     •     %d altın" % [Q.item_name(item[0]),mini(item[1],qty),item[1],item[2]]
		var b := button(v,("Teslim edildi  •  " + Q.item_name(item[0])) if delivered else "Teslim et   "+text,UI.COL_GREEN,submit.bind(i,day().key,item),"check" if delivered else preload("res://scripts/core/icons.gd").resolve(item[0]))
		b.disabled = delivered or qty < item[1]
	label(v,"Her adada bir gizli sandık  •  Bugün %d/3" % day().chests.size())
	back(v)
	UI.open_custom("Sipariş Panosu",v,"basket",true)

func submit(i: int, date: String, quote: Array) -> void:
	deliver(i,date,quote)
	open_orders()

func open_badges() -> void:
	var v := box()
	label(v,"Koleksiyon  •  %d / %d" % [state.claimed.size(),C.BADGES.size()])
	for key in C.BADGES:
		var spec: Array = C.BADGES[key]
		var owned: bool = state.claimed.has(key)
		var card := UI.make_card()
		v.add_child(card)
		var r := row(card)
		r.add_child(UI.make_icon("trophy" if owned else "star",48))
		var l := label(r,"%s   %d/%d" % [spec[0],mini(progress(key),spec[1]),spec[1]])
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b := button(r,"Alındı" if owned else "+%d elmas" % spec[2],UI.COL_PURPLE,take_badge.bind(key))
		b.disabled = owned or progress(key) < spec[1]
	back(v)
	UI.open_custom("Başarımlar",v,"trophy")

func take_badge(key: String) -> void:
	claim_badge(key)
	open_badges()

func job_buttons(r: Node, id: String) -> void:
	var deadline: float = state.jobs[id]
	var b := button(r,"Teslim al",UI.COL_GREEN,work.bind(id,true))
	var fast: Button
	if available("speed"):
		fast = button(r,"Hemen bitir"+suffix(),UI.COL_PURPLE,bonus.bind("speed",speed.bind(id,deadline)))
	var timer := Timer.new()
	b.add_child(timer)
	timer.timeout.connect(countdown.bind(b,fast,deadline))
	countdown(b,fast,deadline)
	timer.autostart = true

func open_workshops(first := "") -> void:
	var v := box()
	label(v,"Sonbahar Adası  •  Tarlanın kuzeydoğusu")
	label(v,"Sonbahar’da üret, her adadan teslim al. Her seviye süreyi %20 kısaltır.",UI.COL_MUTED)
	var ids := C.GOODS.keys()
	var focus := workshop(first)
	if focus in ids:
		ids.erase(focus)
		ids.push_front(focus)
	for id in ids:
		if id == "nal":
			metal_card(v)
			continue
		var spec: Array = C.GOODS[id]
		var card := UI.make_card(Color.WHITE,spec[4])
		v.add_child(card)
		var body := box()
		card.add_child(body)
		var heading := row(body)
		heading.add_child(UI.make_icon(id,40))
		label(heading,"%s   •   Sv. %d     /     %s   •   %d altın" % [spec[0],level(id),C.NAMES[id],GameState.island_earn(spec[3])])
		var parts := PackedStringArray()
		var enough := GameState.can_afford(spec[5])
		for key in spec[1]:
			parts.append("%s %d/%d" % [Q.item_name(key),stock(key),spec[1][key]])
			enough = enough and stock(key) >= spec[1][key]
		if not state.jobs.has(id):
			label(body,"   +   ".join(parts),UI.COL_MUTED)
		var r := row(body)
		if state.jobs.has(id):
			job_buttons(r,id)
		elif island == "autumn":
			button(r,"Üret  •  %d sn" % duration(id),spec[4],work.bind(id,false)).disabled = not enough
			var lv := level(id)
			if lv < 3:
				button(r,UI.upgrade_label("Yükselt %d" % (lv*250)),UI.COL_ORANGE,UI.request_upgrade.bind(lv*250,improve.bind(id,lv))).disabled = not GameState.can_afford(lv*250)
	back(v)
	UI.open_custom("Üretim Atölyeleri",v,"hammer",true)

func metal_card(v: Node) -> void:
	var card := UI.make_card(Color.WHITE,Color("695995"))
	v.add_child(card)
	var body := box()
	card.add_child(body)
	var lv := level("nal")
	var header := row(body)
	var title := label(header,"Metal Atölyesi   •   Sv. %d" % lv)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(header,"Ekipman üret",UI.COL_BLUE,open_gear,"hammer")
	label(body,"Cevherler Kartopu Adası’nda, donmuş gölün kuzeyindeki madende.",UI.COL_MUTED)
	for id in ["nal"]+C.BARS.keys():
		var spec := C.spec(id)
		if busy("nal") and not state.jobs.has(id):
			continue
		var r := row(body)
		var need := "%d altın" % spec[5]
		var enough := GameState.can_afford(spec[5])
		if C.BARS.has(id):
			var key: String = spec[1].keys()[0]
			need = "%s %d/%d" % [C.NAMES[key],stock(key),spec[1][key]]
			enough = stock(key)>=spec[1][key]
		r.add_child(UI.make_icon(id,44))
		var desc := label(r,"%s  •  %d altın" % [C.NAMES[id],GameState.island_earn(spec[3])])
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if state.jobs.has(id):
			job_buttons(r,id)
		elif island == "autumn":
			button(r,"%s   •   Üret %d sn" % [need,duration(id)],spec[4],work.bind(id,false)).disabled = not enough
		else:
			label(r,need,UI.COL_MUTED)
	if lv<3 and island=="autumn" and not busy("nal"):
		button(body,UI.upgrade_label("Atölyeyi yükselt • %d altın" % (lv*250)),UI.COL_ORANGE,UI.request_upgrade.bind(lv*250,improve.bind("nal",lv))).disabled = not GameState.can_afford(lv*250)

func countdown(b: Button, fast: Button, deadline: float) -> void:
	var left := ceili(deadline - GameState.now())
	b.disabled = left > 0
	b.text = "%d sn kaldı" % left if left > 0 else "Teslim al"
	if fast != null:
		fast.visible = left > 0

func work(id: String, take: bool) -> void:
	if take:
		collect(id)
	else:
		start(id)
	open_workshops(id)

func improve(id: String, lv: int) -> void:
	upgrade(id,lv)
	open_workshops(id)

# Permanent gear shares the metal bench. A fitted part never enters sellable inventory.
const GEAR := {
	"motor":["Traktör motoru","Traktör %50 daha hızlı gider.",{"iron_bar":2,"copper_bar":1}],
	"pick":["Güçlü kazma","Her damardan 3 cevher çıkar.",{"iron_bar":1,"gold_bar":1}],
	"gloves":["Bahçıvan eldiveni","Her ağaçtan 1 fazla meyve toplarsın.",{"copper_bar":2,"gold_bar":1}],
	"extractor":["Bal süzme makinesi","Kovandan 2 kavanoz bal alırsın.",{"iron_bar":1,"copper_bar":2,"gold_bar":1}]
}

func equipped(id: String) -> bool:
	return state.get("gear",{}).get(id,false)

func gear_lock(id: String) -> String:
	if not GEAR.has(id):
		return "Geçersiz tarif"
	if equipped(id):
		return "Takılı"
	if island != "autumn":
		return "Sonbahar Adası’na git"
	if busy("nal"):
		return "Metal tezgâhı dolu"
	if id=="motor" and not homestead.data.tractor:
		return "Önce traktör al"
	if id=="extractor" and not homestead.data.apiary:
		return "Önce kovan kur"
	for key in GEAR[id][2]:
		if stock(key)<GEAR[id][2][key]:
			return "Külçe eksik"
	return ""

func forge(id: String) -> bool:
	if gear_lock(id)!="":
		return false
	var recipe: Dictionary = GEAR[id][2]
	for key in recipe:
		GameState.remove_item(key,recipe[key])
	if not state.has("gear"):
		state.gear = {}
	state.gear[id] = true
	save()
	GameState.save_game()
	return true

func fit(id: String) -> void:
	if forge(id):
		UI.toast_icon("check",GEAR[id][0]+" takıldı",UI.COL_GREEN)
	open_gear()

func open_gear() -> void:
	var v := box()
	button(v,"Metal Atölyesi’ne dön",UI.COL_BLUE,open_workshops.bind("nal"),"hammer")
	label(v,"Ürettiğin ekipman kalıcıdır ve kendiliğinden takılır.",UI.COL_MUTED)
	for id in GEAR:
		var spec: Array = GEAR[id]
		var card := UI.make_card(Color.WHITE,Color("8c79be"))
		v.add_child(card)
		var r := row(card)
		r.add_child(UI.make_icon(id,60))
		var body := box()
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(body)
		label(body,spec[0])
		label(body,spec[1],UI.COL_MUTED)
		if not equipped(id):
			var parts := PackedStringArray()
			for key in spec[2]:
				parts.append("%s %d/%d" % [C.NAMES[key].get_slice(" ",0),stock(key),spec[2][key]])
			label(body,"    •    ".join(parts))
		var lock := gear_lock(id)
		var b := button(r,lock if lock!="" else "Üret ve tak",UI.COL_GREEN,fit.bind(id))
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size.x = 240
		b.disabled = lock!=""
	UI.open_custom("Külçeden ekipman",v,"hammer")
