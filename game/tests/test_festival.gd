extends SceneTree
var gs: Node
var ui: Node
var scene: Node
var hub: Node
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	print("PASS " if value else "FAIL ", label)
	if not value:
		failures += 1

func frames(n: int) -> void:
	for i in n:
		await process_frame

func load_map(id: String) -> void:
	if is_instance_valid(scene):
		ui.close_panels()
		scene.queue_free()
		await frames(5)
	gs.set_data("current_map",id)
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(65 if DisplayServer.get_name() == "headless" else 205)
	ui.close_panels()
	hub = get_first_node_in_group("festival")

func shot(id: String) -> void:
	if DisplayServer.get_name() != "headless":
		await frames(25)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../build/"+id+".png"))

func run() -> void:
	gs = root.get_node("GameState")
	ui = root.get_node("UI")
	gs.reset_game()
	gs.set_flag("tutorial_done",true)
	gs.add_coins(5000,"developer")
	gs.set_data("daily",{"last_login":"2000-01-01","consecutive":12})
	Engine.set_meta("story_auto",false)
	await load_map("island")
	var qm := get_first_node_in_group("quest_manager")
	var store := get_first_node_in_group("store_feature")
	store.ad_backend.instant = true
	var sd: GDScript = load("res://scripts/features/store/store_data.gd")
	sd.set_parent_value("ads_allowed",true)
	Engine.set_meta("test_premium",true)
	check(sd.family_pack() and not ui.upgrade_video(),"session premium")
	Engine.remove_meta("test_premium")
	check(not sd.family_pack() and ui.upgrade_video(),"session premium off")
	check(qm._d.consecutive == 1,"missed day")
	qm._d.last_login = qm._yesterday_key(gs.today_key())
	qm._d.consecutive = 6
	qm._save()
	qm._load_state()
	var gems: int = gs.gems
	qm._claim_daily_login()
	qm._claim_daily_login()
	check(gs.gems == gems+3,"streak paid once")
	if DisplayServer.get_name() != "headless":
		await frames(165)
	qm.open_daily_panel()
	await shot("festival")
	hub.open_wheel()
	await shot("wheel")
	var roll := root.find_child("Roll",true,false)
	roll.pressed.emit()
	await frames(245)
	check(hub.spin() == -1,"no double spin")
	hub.bonus("wheel",hub.extra_spin)
	check(hub.spin() >= 0 and not hub.available("wheel"),"one extra spin")
	check(hub.chest() and not hub.chest(),"one chest per island")
	var order: Array = hub.orders()[0]
	gs.add_item(order[0],order[1])
	hub.open_orders()
	await frames(3)
	check(hub.deliver(0,gs.today_key(),order) and not hub.deliver(0,gs.today_key(),order),"one delivery")
	var farm := get_first_node_in_group("farm")
	var plot: Node = farm.plots[0]
	gs.add_item("seed_carrot",1)
	plot.plant("carrot")
	gs.set_data("water_can",0)
	ui.close_panels()
	hub.weather_time = 520
	await frames(75)
	check(hub.raining and plot.get_state()=="growing" and gs.get_data("water_can")==0,"rain without can")
	plot.fast_forward(100)
	var old: int = gs.get_count("crop_carrot")
	var n: int = plot.harvest()
	var quote: Dictionary = hub.day().harvest.duplicate()
	hub.bonus("harvest_x2",hub.double_crop.bind(quote))
	hub.double_crop(quote)
	check(n>0 and gs.get_count("crop_carrot")==old+n*2,"harvest doubled once")
	check(not hub.start("nal"),"no off-island production")
	await load_map("autumn")
	if DisplayServer.get_name() != "headless":
		var camera := Camera3D.new()
		scene.add_child(camera)
		camera.global_position = Vector3(7,14,5)
		camera.look_at(Vector3(21,1,-11))
		camera.make_current()
		await shot("production")
		camera.queue_free()
	check(hub.chest(),"second island chest")
	var other := get_first_node_in_group("store_feature")
	other.ad_backend.instant = true
	check(not hub.start("peynir"),"missing milk")
	for id in hub.C.GOODS:
		var spec: Array = hub.C.GOODS[id]
		for key in spec[1]:
			gs.add_item(key,spec[1][key])
		check(hub.start(id) and not hub.start(id) and not hub.collect(id),id+" timed job")
	hub.open_workshops()
	await shot("workshops")
	hub.bonus("speed",hub.speed.bind("un",hub.state.jobs.un))
	check(hub.collect("un") and not hub.collect("un"),"instant finish")
	var prev: int = gs.coins
	ui.request_upgrade(250,hub.improve.bind("un",1))
	check(hub.level("un")==2 and gs.coins==prev-250 and other.ad_backend.shown==2,"video before upgrade")
	var premium: Dictionary = sd.premium()
	premium.family_pack = true
	gs.set_data("premium",premium)
	ui.request_upgrade(500,hub.improve.bind("un",2))
	check(hub.level("un")==3 and other.ad_backend.shown==2,"premium bypass")
	for id in hub.state.jobs:
		hub.state.jobs[id] = gs.now()-1
	hub.save()
	gs.save_game()
	gs.load_game()
	await load_map("island")
	check(not hub.chest() and hub.spin()==-1,"daily limits after reload")
	for id in hub.C.GOODS:
		if id != "un":
			check(hub.collect(id),"collect on island 1 "+id)
		var f := get_first_node_in_group("farm")
		check(f.sell_crop(id)>0,"market "+id)
	hub.open_badges()
	await frames(4)
	check(hub.claim_badge("craft") and not hub.claim_badge("craft"),"one achievement reward")
	await load_map("winter")
	check(hub.chest() and hub.claim_badge("chests"),"winter chest")
	hub.open_orders()
	await frames(4)
	print("RESULT: ALL PASS" if not failures else "RESULT failures=%d" % failures)
	quit(1 if failures else 0)
