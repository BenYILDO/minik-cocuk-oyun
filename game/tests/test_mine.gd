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
	gs.reset_game()
	gs.set_flag("tutorial_done",true)
	gs.add_coins(10000,"developer")
	Engine.set_meta("story_auto",false)
	await load_map("winter")
	var mine := get_first_node_in_group("mine")
	var p: Node3D = gs.get_player()
	p.teleport(mine.return_pos)
	await frames(18)
	await shot("minegate")
	check(p.get("_target") != null,"entrance reachable")
	if p.get("_target"):
		p.get("_target").interact(p)
	await frames(35)
	check(mine.inside,"enter via prompt")
	mine.enter()
	check(p.get("_target")==null,"no exit prompt at spawn")
	await shot("mine")
	check(not await mine.strike(5),"no remote mining")
	p.teleport(mine.chest.global_position+Vector3(0,0.15,2))
	check(not mine.treasure(),"undiscovered chest locked")
	for i in mine.veins.size():
		p.teleport(mine.veins[i].global_position+Vector3(0,0.15,1.85))
		await frames(9)
		check(p.get("_target")==mine.markers[i],"vein prompt %d"%i)
		mine.markers[i].interact(p)
		await frames(24)
		check(mine.remaining(i)>0,"mine %d"%i)
		check(not await mine.strike(i),"cooldown %d"%i)
	for id in ["iron_ore","copper_ore","gold_ore"]:
		check(gs.get_count(id)==4,id)
	p.teleport(mine.chest.global_position+Vector3(0,0.15,2))
	check(mine.treasure() and not mine.treasure(),"daily chest once")
	p.teleport(mine.interior.position+Vector3(0,0.15,13))
	await frames(10)
	if p.get("_target"):
		p.get("_target").interact(p)
	check(not mine.inside,"exit via prompt")
	mine.leave()
	check(not h.start("iron_bar"),"no smelting in winter")
	gs.save_game()
	gs.load_game()
	await load_map("winter")
	mine = get_first_node_in_group("mine")
	mine.enter()
	check(not mine.chest.visible and mine.remaining(0)>0,"timers persist")
	mine.state.ready["0"]=gs.now()-1
	mine.refresh()
	check(mine.veins[0].visible,"vein regenerates")
	mine.leave()
	await load_map("autumn")
	check(get_first_node_in_group("mine")==null,"winter only")
	h.open_workshops("nal")
	await shot("foundry")
	ui.close_panels()
	check(h.upgrade("nal",1) and h.duration("iron_bar")==48,"shared level")
	for metal in ["iron","copper","gold"]:
		var id: String = metal+"_bar"
		check(h.start(id) and gs.get_count(metal+"_ore")==2,"smelt "+metal)
		check(not h.start("nal") and not h.start("copper_bar") and not h.upgrade("nal",2),"one furnace")
		check(not h.collect(id),"wait for job")
		h.state.jobs[id]=gs.now()-1
		check(h.collect(id) and not h.collect(id) and gs.get_count(id)==1,"collect "+metal)
		check(get_first_node_in_group("farm").sell_crop(id)>0,"sell "+metal)
	check(not h.forge("pick") and not h.forge("bad_id"),"reject insufficient or unknown recipes")
	for metal in ["iron","copper","gold"]:
		gs.add_item(metal+"_bar",6)
	check(not h.forge("motor") and not h.forge("extractor"),"gear requires owned equipment")
	h.homestead.data.tractor=1
	h.homestead.data.apiary=true
	h.homestead.save()
	check(h.start("nal") and not h.forge("pick"),"shared bench prevents overlapping forge")
	h.state.jobs.nal=gs.now()-1
	h.collect("nal")
	h.open_gear()
	await shot("equipment")
	ui.close_panels()
	for id in h.GEAR:
		check(h.forge(id) and not h.forge(id),"fit once "+id)
	check(gs.get_count("iron_bar")==2 and gs.get_count("copper_bar")==1 and gs.get_count("gold_bar")==3,"exact bar cost")
	gs.load_game()
	await load_map("winter")
	mine=get_first_node_in_group("mine")
	mine.enter()
	mine.state.ready["0"]=gs.now()-1
	gs.get_player().teleport(mine.veins[0].global_position+Vector3(0,0.15,1.85))
	var prev: int = gs.get_count("iron_ore")
	check(await mine.strike(0) and gs.get_count("iron_ore")==prev+3,"pick survives reload")
	mine.leave()
	await load_map("island")
	check(not h.forge("pick") and h.homestead.drive_speed()==7.5,"motor fitted")
	var orchard := 3 if h.homestead.level()>=5 else 2
	check(h.homestead.gather("apple") and gs.get_count("apple")==orchard+1,"gloves add fruit")
	check(h.homestead.gather("honey") and gs.get_count("honey")==2,"extractor doubles honey")
	const Icons := preload("res://scripts/core/icons.gd")
	var store_art := load("res://scripts/features/store/store_art.gd")
	var store_ids := ["golden_can","golden_rod","golden_bucket","sail_rainbow","car_legend"]
	for id in Icons.Products.COLORS.keys()+store_ids:
		var tex: Texture2D = store_art.ART.get(id) if id in store_ids else Icons.tex(Icons.resolve(id))
		check(tex!=null and tex.resource_path==Icons.DIR+id+".png" and tex.get_size()==Vector2(256,256),"PNG icon "+id)
		if tex!=null:
			var img := tex.get_image()
			var rect := img.get_used_rect()
			check(img.has_mipmaps() and rect.has_area() and rect.position.x>0 and rect.position.y>0 and rect.end.x<256 and rect.end.y<256,"transparent border and mipmaps "+id)
	ui.open_shop("Test",[{"id":"build","name":"Ev","price":50,"button":"Yap","upgrade":true},{"id":"buy","name":"Araba","price":50,"button":"Al","upgrade":true}],func(_id): pass)
	await frames(12)
	await shot("captions")
	var count := 0
	for b in root.find_children("*","Button",true,false):
		if b.has_meta("upgrade_cost") and b.is_visible_in_tree():
			count+=1
			check(b.text=="Altın + Reklam" and b.tooltip_text=="" and b.find_children("*","Label",true,false).is_empty(),"single upgrade caption")
	check(count==2,"both video buttons tested")
	print("RESULT: ALL PASS" if not failures else "RESULT failures=%d" % failures)
	quit(1 if failures else 0)
