extends SceneTree
## Visual QA only. Run with -- --profile=qa_icon_audit and a graphical renderer.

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
	h = get_first_node_in_group("festival")

func shot(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await frames(25)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../build/"+id+".png")

func run() -> void:
	gs = root.get_node("GameState")
	ui = root.get_node("UI")
	if not gs.is_test_run or DisplayServer.get_name()=="headless":
		quit(1)
		return
	gs.reset_game()
	gs.set_flag("tutorial_done",true)
	gs.add_coins(10000,"developer")
	Engine.set_meta("story_auto",false)
	await load_map("island")
	var hud := get_first_node_in_group("play_hud")
	var shop := get_first_node_in_group("store_feature")
	var farm := get_first_node_in_group("farm")
	var catalog := preload("res://scripts/features/festival/catalog.gd")
	for id in catalog.NAMES.keys()+["prod_milk","prod_egg","prod_wool","crop_carrot"]:
		gs.add_item(id,5)
	h.homestead.data.apiary=true
	h.homestead.data.xp=220
	h.homestead.data.tractor=3
	await frames(150)
	var screens := {"bag":hud._open_inventory,"market":farm.open_market,"seed":farm.open_seed_shop,
		"hive":h.homestead.open_hive,"tractor":h.homestead.open_tractor,"quest":hud._on_quests_pressed,
		"reward":hud._on_daily_pressed,"wheel":h.open_wheel,"orders":h.open_orders,"badges":h.open_badges,
		"work":h.open_workshops,"pets":shop.open_panel.bind("dost"),"tools":shop.open_panel.bind("alet"),
		"decor":shop.open_panel.bind("sus"),"settings":hud._on_settings_pressed}
	screens["house"]=get_first_node_in_group("house")._open_shop
	screens["dealer"]=get_first_node_in_group("car_feature")._on_dealer_interacted.bind(gs.get_player())
	screens["dog"]=get_first_node_in_group("dog_feature").open_shop
	screens["boat"]=get_first_node_in_group("boat_feature").open_bench
	var dealer_screen: Callable = screens.dealer
	screens.erase("dealer")
	await capture(screens)
	h.homestead.data.tractor=0
	h.homestead.refresh()
	await capture({"dealer":dealer_screen,"parking":screens.tractor})
	gs.set_level("car_level",1)
	await capture({"carup":dealer_screen})
	await load_map("autumn")
	var harbor := get_first_node_in_group("harbor_feature")
	var animals := get_first_node_in_group("animals_feature")
	animals.build_barn()
	await capture({"gear":h.open_gear,"metal":h.open_workshops.bind("nal"),"barn":animals.open_barn_menu,
		"feed":animals.open_feed_menu,"fish":harbor.open_market,"album":harbor.open_album,"tank":harbor.open_aquarium,
		"smoke":harbor.open_smokehouse,"port":harbor.open_orders})
	quit()

func capture(screens: Dictionary) -> void:
	for key in screens:
		ui.close_panels()
		await frames(4)
		screens[key].call()
		await shot("audit_"+key)
		for scroll in root.find_children("*","ScrollContainer",true,false):
			if scroll.is_visible_in_tree() and scroll.get_v_scroll_bar().max_value>scroll.size.y+10:
				if key in ["market","bag","work"]:
					var step := int(scroll.size.y*0.84)
					for offset in range(step,int(scroll.get_v_scroll_bar().max_value)-step,step):
						scroll.scroll_vertical=offset
						await shot("audit_"+key+str(offset))
				scroll.scroll_vertical=10000
				await shot("audit_"+key+"_end")
				break
