extends Node3D
## Persistent progression on every island. The orchard, hive and tractor live on island one.
const Art := preload("res://scripts/features/festival/farm_art.gd")
const Crops := preload("res://scripts/features/farm/crop_data.gd")
const Water := preload("res://scripts/features/farm/water_can.gd")
const C := preload("res://scripts/features/festival/catalog.gd")
const XP := {"plant":2,"harvest":5,"fish_catch":8,"request_done":20,"quest_complete":30}
const TIMES := {"apple":120,"orange":180,"lemon":240,"honey":300}
const PRICES := [600,350,500,750,1000]
const SKILLS := ["3 parsel ek","6 parsel ek","Toplu sula","Toplu hasat","Otomatik yükle"]
const PARK := Vector2(28,35)
var hub: Node
var farm: Node
var data: Dictionary
var trees := {}
var hive: Node3D
var tractor: Node3D
var machine: Node3D
var home: Vector3
var working := false
var tick := 0.0

func _ready() -> void:
	add_to_group("homestead")
	hub = get_parent()
	data = GameState.get_data("homestead",{})
	if not data.has("xp"):
		var stats: Dictionary = hub.state.stats
		var done: Array = GameState.get_data("quests",{}).get("completed",[])
		# Old saves have crop quantities but no per-plot action history.
		data.xp = done.size()*30 + int(stats.get("orders",0))*20 + int(stats.get("fish_catch",0))*8 + int(stats.get("harvest",0))*2
	data.merge({"paid":1,"tractor":0,"apiary":false,"ready":{}})
	save()
	GameState.game_event.connect(on_event)
	set_process(false)

func save() -> void:
	GameState.set_data("homestead",data)

func level() -> int:
	return 1 + floori(float(data.xp)/100.0)

func on_event(ev: String, _p: Dictionary) -> void:
	if XP.has(ev):
		earn(XP[ev])

func earn(n: int) -> void:
	var old := level()
	data.xp = int(data.xp)+n
	save()
	if level() > old:
		var info: String = {2:"Arıcılık açıldı",3:"Oto Galeri’de traktör açıldı",5:"Ağaç başına +1 meyve"}.get(level(),"Görevler’de ödülün var")
		UI.toast_icon("star","Seviye %d • %s" % [level(),info],UI.COL_GOLD)

func claim() -> void:
	var n := level()-int(data.paid)
	if n <= 0:
		return
	data.paid = level()
	save()
	GameState.add_gems(n,"level")
	UI.toast("+%d elmas" % n,UI.COL_PURPLE)
	hub.get_parent()._refresh_panel()

func progress_card(parent: Node) -> void:
	var card := UI.make_card(Color("fff9e6"),Color("edbe57"))
	parent.add_child(card)
	var v: VBoxContainer = hub.box()
	card.add_child(v)
	var r: HBoxContainer = hub.row(v)
	r.add_child(UI.make_icon("star",44))
	var l := UI.make_label("Çiftçi seviyesi  %d     •     %d / 100 XP" % [level(),int(data.xp)%100],24,UI.COL_INK,true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(l)
	if level() > int(data.paid):
		hub.button(r,"+%d elmas al" % (level()-int(data.paid)),UI.COL_PURPLE,claim)
	v.add_child(UI.make_progress_bar(int(data.xp)%100,100,UI.COL_GREEN,18))
	var note := UI.make_label("İlk adada tarlanın batısında meyve bahçesi var. Sv. 2 kovan • Sv. 3 traktör • Sv. 5 bereketli hasat",19,UI.COL_MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)

func build() -> void:
	farm = get_tree().get_first_node_in_group("farm")
	if hub.island != "island" or farm == null:
		return
	var mat: Material = hub.village.mat
	var i := 0
	for id in ["apple","orange","lemon"]:
		var tree := Art.tree(mat,C.PRODUCE[id][1])
		place(tree,Vector2(23,34+i*5),gather.bind(id),0.52)
		trees[id] = tree
		i += 1
	hive = Art.apiary(mat)
	place(hive,Vector2(23,49),open_hive,0.62)
	tractor = Art.station(mat)
	place(tractor,PARK,open_tractor,0)
	machine = Art.tractor(mat)
	add_child(machine)
	home = tractor.position
	machine.position = home
	refresh()
	set_process(true)

func place(node: Node3D, point: Vector2, action: Callable, radius: float) -> void:
	add_child(node)
	node.position = Vector3(point.x,GameState.ground_y(point.x,point.y),point.y)
	var ia := Interactable.new()
	ia.name = "Use"
	ia.position.y = 0.85
	ia.radius = 2.2
	ia.interacted.connect(func(_pl: Node) -> void: action.call())
	node.add_child(ia)
	if radius > 0:
		var body := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var cylinder := CylinderShape3D.new()
		cylinder.radius = radius
		cylinder.height = 2.3
		collider.shape = cylinder
		collider.position.y = 1.1
		body.add_child(collider)
		node.add_child(body)

func remaining(id: String) -> int:
	return maxi(0,ceili(float(data.ready.get(id,0))-GameState.now()))

func refresh() -> void:
	if not is_instance_valid(tractor):
		return
	for id in trees:
		var tree: Node3D = trees[id]
		tree.get_node("Fruit").visible = remaining(id)==0
		tree.get_node("Use").set_prompt(C.NAMES[id] + (" topla" if remaining(id)==0 else " • %d sn" % remaining(id)))
	hive.get_node("Bees").visible = data.apiary
	hive.get_node("Box").visible = data.apiary
	hive.get_node("Honey").visible = data.apiary and remaining("honey")==0
	hive.get_node("Use").set_prompt(("Bal al" if remaining("honey")==0 else "Kovan • %d sn" % remaining("honey")) if data.apiary else "Kovan kur")
	tractor.get_node("Use").set_prompt("Traktör • Sv. %d" % data.tractor if data.tractor else "Traktör parkı")
	tractor.get_node("Use").enabled = not working
	machine.visible = data.tractor>0
	machine.get_node("Trailer").visible = data.tractor>=5

func _process(delta: float) -> void:
	tick += delta
	if tick >= 1:
		tick = 0
		refresh()
		if data.tractor==5 and data.get("auto",false) and not working and not UI.is_panel_open() and not targets(false,"auto","").is_empty():
			run(false,"auto","")
	if data.apiary:
		hive.get_node("Bees").rotate_y(delta*1.8)
	if working:
		for axle in get_tree().get_nodes_in_group("tractor_axle"):
			axle.rotate_x(delta*5.0/float(axle.get_meta("radius")))

func gather(id: String) -> bool:
	if not is_instance_valid(tractor) or not TIMES.has(id) or (id=="honey" and not data.apiary):
		return false
	if remaining(id)>0:
		UI.toast("%s • %d sn kaldı" % [C.NAMES[id],remaining(id)])
		return false
	var qty := 1 if id=="honey" else (3 if level()>=5 else 2)
	if hub.equipped("extractor" if id=="honey" else "gloves"):
		qty += 1
	data.ready[id] = GameState.now()+int(TIMES[id])
	GameState.add_item(id,qty)
	earn(10 if id=="honey" else 5)
	refresh()
	Sfx.play("harvest")
	UI.toast_icon(id,"+%d %s" % [qty,C.NAMES[id]],UI.COL_GREEN)
	return true

const RECIPES := {"honey_apple":["apple","honey"],"lemonade":["orange","lemon"]}

func take_honey() -> void:
	gather("honey")
	open_hive()

func can_mix(id: String) -> bool:
	if not data.apiary or not RECIPES.has(id) or not is_instance_valid(hive):
		return false
	for key in RECIPES[id]:
		if GameState.get_count(key)<1:
			return false
	return true

func mix(id: String) -> void:
	if not can_mix(id):
		return
	for key in RECIPES[id]:
		GameState.remove_item(key,1)
	GameState.add_item(id)
	earn(5)
	UI.toast_icon(id,"+1 "+C.NAMES[id])
	open_hive()

func buy_hive() -> bool:
	if not is_instance_valid(hive) or data.apiary or level()<2 or not GameState.spend_coins(180,"hive"):
		return false
	data.apiary = true
	data.ready.honey = GameState.now()+TIMES.honey
	save()
	refresh()
	UI.close_panels()
	UI.toast("Kovan kuruldu • İlk bal 5 dakika sonra",UI.COL_GOLD)
	return true

func open_hive() -> void:
	if data.apiary:
		var body: VBoxContainer = hub.box()
		hub.button(body,"Bal al" if remaining("honey")==0 else "Bal • %d sn kaldı" % remaining("honey"),UI.COL_ORANGE,take_honey,"honey").disabled = remaining("honey")>0
		for key in RECIPES:
			var recipe: Array = RECIPES[key]
			var caption := "%s   •   %s + %s" % [C.NAMES[key],C.NAMES[recipe[0]],C.NAMES[recipe[1]]]
			hub.button(body,caption,UI.COL_GREEN,mix.bind(key),key).disabled = not can_mix(key)
		UI.open_custom("Kovan ve bahçe tezgâhı",body,"basket")
		return
	var v: VBoxContainer = hub.box()
	hub.label(v,"Arılar 5 dakikada bir kavanoz bal yapar.")
	hub.label(v,"Balı pazarda sat veya burada ballı elma yap.")
	hub.button(v,"Kovan kur • 180 altın" if level()>=2 else "Çiftçi seviyesi 2 gerekli",UI.COL_GREEN,buy_hive).disabled = level()<2 or not GameState.can_afford(180)
	UI.open_custom("Arıcılık",v,"star",true)

func dealer_item() -> Dictionary:
	var owned := int(data.tractor)>0
	var ready := level()>=3
	return {"id":"tractor","name":"Traktör","icon":"tractor","color":Color("79bf53"),
		"price":0 if owned else PRICES[0],"button":"Sahipsin" if owned else "Al",
		"desc":"Tarlanın yanındaki parkta." if owned else "3 parsel eker. Tarlaya teslim edilir.",
		"badge":"Sv. %d" % data.tractor if owned else ("Yeni" if ready else "Çiftçi Sv. 3"),
		"disabled":owned or not ready or not GameState.can_afford(PRICES[0])}

func buy_tractor() -> bool:
	if not is_instance_valid(tractor) or data.tractor!=0 or level()<3:
		return false
	if not GameState.spend_coins(PRICES[0],"tractor"):
		return false
	data.tractor = 1
	machine.position = home
	save()
	refresh()
	GameState.emit_event("buy",{"item":"tractor","price":PRICES[0]})
	GameState.save_game()
	UI.close_panels()
	UI.celebrate("Traktörün hazır!","Tarlanın yanındaki parkta","tractor")
	return true

func upgrade(old: int) -> bool:
	if old<1:
		return false
	if not is_instance_valid(tractor) or working or old != data.tractor or old >= 5 or level()<3:
		return false
	if not GameState.spend_coins(PRICES[old],"tractor"):
		return false
	data.tractor = old+1
	save()
	refresh()
	UI.close_panels()
	UI.celebrate("Traktör • Sv. %d" % data.tractor,SKILLS[old])
	return true

func open_tractor(second := false) -> void:
	if working:
		return
	var v: VBoxContainer = hub.box()
	var lv := int(data.tractor)
	if lv==0:
		hub.label(v,"Traktörü Oto Galeri’den al. Buraya teslim edilir.")
		hub.label(v,"Çiftçi seviyesi 3   •   %d altın" % PRICES[0],UI.COL_MUTED)
		for i in SKILLS.size():
			hub.label(v,"Sv. %d   •   %s" % [i+1,SKILLS[i]],UI.COL_MUTED)
	if lv>0:
		hub.label(v,"Güçlü motor takılı • %50 daha hızlı" if hub.equipped("motor") else "Motoru Sonbahar’daki Metal Atölyesi’nde güçlendir.",UI.COL_MUTED)
		if farm.field2_owned:
			var r: HBoxContainer = hub.row(v)
			hub.button(r,"İlk tarla",UI.COL_BLUE,open_tractor.bind(false)).disabled = not second
			hub.button(r,"İkinci tarla",UI.COL_BLUE,open_tractor.bind(true)).disabled = second
		hub.label(v,"İlk %d uygun parsel • Her ekim için 1 tohum" % (3 if lv==1 else 6))
		var has_seed := false
		for crop in farm.seed_crops():
			if GameState.get_count("seed_"+crop)>0 and Crops.is_unlocked(crop):
				option(v,second,"plant",crop,Crops.crop_name(crop)+" ek")
				has_seed = true
		if not has_seed:
			hub.label(v,"Ekim için tohum dükkânına uğra.",UI.COL_MUTED)
		if lv>=3:
			option(v,second,"water","","Sula • %d su" % Water.level())
		if lv>=4:
			option(v,second,"harvest","","Hasat et ve yükle" if lv==5 else "Hasat et")
		if lv==5:
			var status := "Açık" if data.get("auto",false) else "Kapalı"
			hub.button(v,"Tüm tarlalarda otomatik hasat • "+status,UI.COL_BLUE,toggle_auto)
	if lv>0 and lv<5:
		var price: int = PRICES[lv]
		var caption := UI.upgrade_label("Yükselt • %d altın" % price)
		hub.label(v,"Sv. %d   •   %s" % [lv+1,SKILLS[lv]])
		hub.button(v,caption,UI.COL_ORANGE,UI.request_upgrade.bind(price,upgrade.bind(lv))).disabled = not GameState.can_afford(price)
	UI.open_custom("Traktör" if lv else "Traktör parkı",v,"tractor",true)

func toggle_auto() -> void:
	if data.tractor != 5:
		return
	data.auto = not data.get("auto",false)
	save()
	UI.close_panels()
	UI.toast("Otomatik hasat açık" if data.auto else "Otomatik hasat kapalı")


func option(v: Node, second: bool, action: String, crop: String, title: String) -> void:
	var n := targets(second,action,crop).size()
	hub.button(v,"%s   •   %d parsel" % [title,n],UI.COL_GREEN,run.bind(second,action,crop)).disabled = n==0

func targets(second: bool, action: String, crop: String) -> Array:
	var lv := int(data.tractor)
	var needed := {"plant":1,"water":3,"harvest":4,"auto":5}
	if not is_instance_valid(tractor) or not needed.has(action) or lv<needed[action]:
		return []
	var plots: Array = farm.plots2 if second else farm.plots.slice(0,6)
	var cap := 3 if lv==1 else 6
	if action=="plant":
		if not farm.seed_crops().has(crop) or not Crops.is_unlocked(crop):
			return []
		cap = mini(cap,GameState.get_count("seed_"+crop))
	elif action=="water":
		cap = mini(cap,Water.level())
	elif action=="auto":
		plots = farm.plots.slice(0,6) + farm.plots2
		cap = plots.size()
	var list := []
	for plot in plots:
		if list.size()>=cap:
			break
		var st: String = plot.get_state()
		if (action=="plant" and st=="empty") or (action=="water" and st in ["dry","needs_water"]) or (action in ["harvest","auto"] and st=="ripe"):
			list.append(plot)
	return list

func run(second: bool, action: String, crop: String) -> bool:
	if working:
		return false
	var list := targets(second,action,crop)
	if list.is_empty():
		return false
	working = true
	UI.close_panels()
	refresh()
	var count := 0
	var inside := false
	for plot in list:
		if not inside and plot.field2:
			await drive(Vector3(34,0,42.7))
			await drive(Vector3(34,0,46.2))
			inside = true
		await drive(plot.global_position)
		match action:
			"plant":
				if plot.plant(crop,false):
					count += 1
			"water":
				if not Water.is_empty() and plot._water_one(false):
					Water.use()
					count += 1
			_:
				count += plot.harvest(false)
				if data.tractor==5 and count>0:
					machine.get_node("Trailer/Load").show()
	if inside:
		await drive(Vector3(34,0,46.2))
		await drive(Vector3(34,0,42.7))
	await drive(home)
	machine.get_node("Trailer/Load").hide()
	machine.rotation.y = 0
	working = false
	refresh()
	Sfx.play("harvest" if action in ["auto","harvest"] else action)
	UI.toast({"plant":"%d parsel ekildi","water":"%d parsel sulandı"}.get(action,"%d ürün çantaya yüklendi") % count,UI.COL_GREEN)
	return true

func drive_speed() -> float:
	return 7.5 if hub.equipped("motor") else 5.0

func drive(to: Vector3) -> void:
	var target := Vector3(to.x,GameState.ground_y(to.x,to.z),to.z)
	var d := target-machine.global_position
	machine.rotation.y = atan2(d.x,d.z)
	var tween := create_tween()
	tween.tween_property(machine,"global_position",target,maxf(0.25,d.length()/drive_speed()))
	await tween.finished
