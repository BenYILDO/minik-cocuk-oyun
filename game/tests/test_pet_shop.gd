extends SceneTree

var fails := 0

func _initialize() -> void:
	run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func check(ok: bool, title: String) -> void:
	print("PASS " if ok else "FAIL ",title)
	if not ok:
		fails += 1

func shot(id: String) -> void:
	if DisplayServer.get_name() != "headless":
		await frames(24)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../build/"+id+".png")

func run() -> void:
	var gs := root.get_node("GameState")
	var ui := root.get_node("UI")
	var sd: GDScript = load("res://scripts/features/store/store_data.gd")
	gs.reset_game()
	gs.set_flag("tutorial_done",true)
	gs.add_gems(1500,"test")
	Engine.set_meta("story_auto",false)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(210)
	ui.close_panels()
	var hud := get_first_node_in_group("play_hud")
	var pets := get_first_node_in_group("companions")
	var story := get_first_node_in_group("story")
	var g := get_first_node_in_group("guide")
	var store := get_first_node_in_group("store_feature")
	var player: Node3D = gs.get_player()
	var balance: int = gs.gems
	for id in ["car_paint_rainbow","car_legend","sail_rainbow","decor_home","golden_bucket","golden_rod","barn_slot"]:
		check(sd.buy_with_gems(id)=="locked" and gs.gems==balance and not sd.owned(id),"locked "+id)
	check(store._precheck("minik.paket_efsane")=="locked","no pack bypass")
	sd.grant("pet_cat")
	sd.equip("pet_cat")
	await frames(230)
	check(pets.cat.global_position.distance_to(player.global_position)>3.0 and hud._call_btn.visible,"cat at a distance")
	hud._on_call_dog()
	await frames(85)
	check(pets.cat.global_position.distance_to(player.global_position)<1.65,"cat responds")
	pets._called = 0.1
	await frames(180)
	check(pets.cat.global_position.distance_to(player.global_position)>3.0,"cat wanders again")
	g.set_override(player.global_position + Vector3(24,0,0))
	g.set_on(false)
	hud._on_guide_toggle()
	await frames(375)
	check(story._leading and story._phase == "" and story._bird.root.visible,"bird stays for the route")
	await shot("pet-hud")
	var cam := root.get_camera_3d()
	if cam != null:
		var original := cam.global_transform
		for yaw in [0.0,PI/2,PI,PI*1.5]:
			var offset := Vector3(sin(yaw)*6,4,cos(yaw)*6)
			cam.global_position = player.global_position + offset
			cam.look_at(player.global_position+Vector3.UP)
			story._guide_flight(story._bird.root,0.5)
			check(cam.is_position_in_frustum(story._bird.root.global_position),"camera turn "+str(yaw))
		cam.global_transform = original
	g.set_override(player.global_position)
	await frames(20)
	check(not story._leading and not story._bird.root.visible,"stop at destination")
	g.set_override(player.global_position + Vector3(24,0,0))
	for i in 30:
		story._guide_flight(story._bird.root,1.0)
	check(not story._bird.root.visible and story._pending_clip!="hint","idle does not summon")
	sd.set_parent_value("ads_allowed",true)
	store.ad_backend.instant = true
	store.open_panel("alet")
	await frames(6)
	await shot("pet-tools")
	var before: int = gs.gems
	ui.find_child("GemVideo",true,false).pressed.emit()
	await frames(8)
	check(gs.gems == before + 2 and sd.ads_left() == 1, "first store reward")
	check(hud.find_child("GemVideoHUD",true,false) == null, "no gameplay ad button")
	ui.find_child("GemVideo",true,false).pressed.emit()
	await frames(12)
	check(gs.gems == before + 4 and sd.ads_left() == 0, "two store rewards")
	check(ui.find_child("GemVideo",true,false) == null, "store hides spent offer")
	ui.close_panels()
	gs.set_level("car_level",1)
	gs.set_level("house_level",1)
	check(sd.lock_reason("car_paint_rainbow")=="" and sd.lock_reason("car_legend")!="" and sd.lock_reason("decor_home")!="","level 1")
	gs.set_data("current_map","autumn")
	check(sd.lock_reason("golden_rod")=="" and sd.lock_reason("golden_bucket")!="","barn required")
	for i in 3:
		store._suggest_tool("fish_catch")
	check(gs.get_data("tool_tips",{}).has("golden_rod"),"context hint")
	print("RESULT: ALL PASS" if not fails else "RESULT failures=%d" % fails)
	quit(1 if fails else 0)
