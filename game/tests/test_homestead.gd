extends SceneTree

var failures := 0
var gs: Node
var ui: Node
var scene: Node
var h: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, text: String) -> void:
	print("PASS " if ok else "FAIL ",text)
	if not ok:
		failures += 1

func frames(count: int) -> void:
	for i in count:
		await process_frame

func load_map(id: String) -> void:
	if is_instance_valid(scene):
		scene.queue_free()
		await frames(5)
	gs.set_data("current_map",id)
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(210)
	ui.close_panels()
	h = get_first_node_in_group("homestead")

func shot(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await frames(25)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../build/"+id+".png")

func run() -> void:
	gs = root.get_node("GameState")
	ui = root.get_node("UI")
	gs.reset_game()
	gs.set_flag("tutorial_done",true)
	gs.add_coins(10000,"developer")
	Engine.set_meta("story_auto",false)
	await load_map("island")
	var hub := get_first_node_in_group("festival")
	var farm := get_first_node_in_group("farm")
	var qm := get_first_node_in_group("quest_manager")
	var pl: Node3D = gs.get_player()
	for poi in [h.trees.apple,h.trees.orange,h.trees.lemon,h.hive,h.tractor]:
		pl.teleport(poi.global_position + Vector3(1.4,0.2,0))
		await frames(12)
		check(pl.get("_target")==poi.get_node("Use"),"interaction "+poi.name)
	pl.teleport(Vector3(28,gs.ground_y(28,39)+0.2,39))
	check(h.level()==1 and not h.buy_hive() and not h.buy_tractor() and h.dealer_item().disabled,"level locks")
	for key in ["apple","orange","lemon"]:
		check(h.gather(key) and not h.gather(key) and gs.get_count(key)==2,key+" and cooldown")
		h.data.ready[key] = 0
	var old: int = h.data.xp
	gs.emit_event("plant",{"crop":"carrot"})
	gs.emit_event("harvest",{"crop":"carrot","count":3})
	gs.emit_event("fish_catch",{"fish":"hamsi"})
	gs.emit_event("request_done",{})
	gs.emit_event("quest_complete",{"id":"sample"})
	check(h.data.xp==old+65,"xp per action")
	h.earn(100-int(h.data.xp))
	check(h.level()==2 and h.buy_hive() and not h.buy_hive(),"build one hive")
	check(not h.gather("honey"),"no early honey")
	h.data.ready.honey = gs.now()-1
	check(h.gather("honey") and not h.gather("honey"),"honey cycle")
	h.mix("honey_apple")
	h.mix("lemonade")
	ui.close_panels()
	check(gs.get_count("honey_apple")==1 and gs.get_count("lemonade")==1,"garden recipes")
	check(farm.sell_crop("honey_apple")>0 and farm.sell_crop("lemonade")>0,"sell processed products")
	h.earn(100)
	var dealer := get_first_node_in_group("car_feature")
	check(not h.upgrade(0) and not h.machine.visible,"no purchase at parking spot")
	var before: int = gs.coins
	check(dealer._shop_items()[1].id=="tractor" and not h.dealer_item().disabled,"tractor listed without car")
	dealer.on_shop_select("tractor")
	dealer.on_shop_select("tractor")
	check(h.data.tractor==1 and gs.coins==before-600 and h.dealer_item().disabled,"tractor purchased once")
	check(h.machine.visible and h.machine.position==h.home,"delivered at field")
	gs.set_level("car_level",1)
	check(dealer._shop_items()[1].id=="tractor" and dealer._shop_items()[1].disabled,"owned with car")
	gs.set_level("car_level",0)
	var gems: int = gs.gems
	h.claim()
	h.claim()
	check(gs.gems==gems+2,"level rewards once")
	gs.add_item("seed_carrot",20)
	if DisplayServer.get_name() != "headless":
		await frames(150)
	h.open_tractor()
	await shot("tractor-menu")
	ui.close_panels()
	var start: int = gs.get_count("seed_carrot")
	check(await h.run(false,"plant","carrot"),"plant three")
	check(gs.get_count("seed_carrot")==start-3 and h.targets(false,"water","").is_empty(),"spend 3 seeds")
	check(h.upgrade(1),"level 2")
	await h.run(false,"plant","carrot")
	check(gs.get_count("seed_carrot")==start-6,"skip occupied")
	check(h.upgrade(2),"level 3")
	gs.set_data("water_can",2)
	await h.run(false,"water","")
	check(gs.get_data("water_can")==0 and farm.plots[2].get_state()=="dry","water limited")
	farm.refill_can()
	await h.run(false,"water","")
	for plot in farm.plots.slice(0,6):
		plot.fast_forward(90)
	check(h.upgrade(3),"level 4")
	check(await h.run(false,"harvest",""),"harvest six")
	check(gs.get_count("crop_carrot")>=12,"harvest inventory")
	check(h.upgrade(4) and not h.upgrade(5),"level 5 cap")
	farm.buy_field2()
	for plot in [farm.plots[0],farm.plots2[0]]:
		plot.plant("carrot")
		plot._water_one(false)
		plot.fast_forward(80)
	check(h.targets(false,"auto","").size()==2,"both fields")
	h.toggle_auto()
	h.tick = 1
	await frames(3)
	check(h.working,"automatic start")
	while h.working:
		await process_frame
	h.toggle_auto()
	check(farm.plots[0].get_state()=="empty" and farm.plots2[0].get_state()=="empty" and not h.working,"auto load")
	h.earn(200)
	check(h.gather("apple") and gs.get_count("apple")==4,"level five orchard yield")
	h.data.ready.apple = 0
	h.refresh()
	if DisplayServer.get_name() != "headless":
		var camera := Camera3D.new()
		scene.add_child(camera)
		camera.global_position = Vector3(41,12,49)
		camera.look_at(Vector3(26,1.7,40))
		camera.make_current()
		await frames(230)
		await shot("orchard")
		hub.weather_time = 599
		await frames(130)
		check(hub.country.rainbow.visible,"rainbow after rain")
		camera.look_at(Vector3(26,10,40))
		await frames(180)
		await shot("rainbow")
		qm.open_quests_panel()
		await shot("farmer-level")
		ui.close_panels()
	h.save()
	var xp: int = h.data.xp
	gs.save_game()
	gs.load_game()
	await load_map("autumn")
	check(h.data.xp==xp and h.data.tractor==5 and not h.gather("apple"),"save and travel")
	check(get_first_node_in_group("farm").sell_crop("apple")>0,"orchard goods on autumn market")
	# Bootstrap a legacy save from recorded actions exactly once.
	gs.set_data("homestead",{})
	gs.set_data("festival",{"stats":{"harvest":6,"fish_catch":2,"orders":1}})
	await load_map("island")
	var expected: int = gs.get_data("quests",{}).completed.size()*30+48
	check(h.data.xp == expected,"legacy xp")
	await load_map("island")
	check(h.data.xp == expected,"no repeated migration")
	print("RESULT: ALL PASS" if not failures else "RESULT failures=%d" % failures)
	quit(1 if failures else 0)
