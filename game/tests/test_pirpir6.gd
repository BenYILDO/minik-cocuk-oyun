extends SceneTree

var failures := 0

class DemoBridge:
	extends RefCounted
	var status := 0
	func hasDemoAds() -> bool:
		return true
	func beginReward() -> bool:
		return true
	func takeResult() -> int:
		var value := status
		status = 0
		return value


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(value: bool, title: String) -> void:
	print("PASS " if value else "FAIL ", title)
	if not value:
		failures += 1


func _shot(key: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../build/" + key + ".png")


func _run() -> void:
	var gs := root.get_node("GameState")
	var ui := root.get_node("UI")
	gs.reset_game()
	gs.set_flag("tutorial_done", true)
	var main := load("res://scenes/main.tscn") as PackedScene
	var world := main.instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(205)
	ui.close_panels()
	var qm := get_first_node_in_group("quest_manager")
	var hud := get_first_node_in_group("play_hud")
	var store := get_first_node_in_group("store_feature")
	var data: GDScript = load("res://scripts/features/store/store_data.gd")
	gs.add_coins(36, "sell")
	gs.emit_event("sell", {"count":3, "coins":36})
	gs.emit_event("tutorial_done", {"skipped":false})
	_check(qm._q.completed.has("m_sell"), "early sale counts")
	gs.emit_event("request_done", {})
	_check(qm._q.main_progress == 36 and not qm._q.completed.has("m_earn100"), "quest rewards excluded")
	gs.save_game()
	gs.load_game()
	qm._load_state()
	gs.add_coins(64, "sell")
	_check(qm._q.completed.count("m_earn100") == 1, "100 across reload")
	gs.add_coins(100, "sell")
	_check(qm._q.completed.count("m_earn100") == 1, "no duplicate payout")
	data.set_parent_value("ads_allowed", true)
	var start: int = gs.coins
	var apply := func() -> void: gs.spend_coins(10, "field")
	ui.request_upgrade(10, apply)
	ui.find_child("CancelRewardedAd", true, false).pressed.emit()
	_check(gs.coins == start, "cancel without spending")
	store.ad_backend.instant = true
	ui.request_upgrade(10, apply)
	_check(gs.coins == start - 10, "video plus coins")
	var fake: RefCounted = store.ad_backend
	var bridge := DemoBridge.new()
	var backend: GDScript = load("res://scripts/features/store/ios_ad_backend.gd")
	store.ad_backend = backend.new(bridge,self)
	var original_gems: int = gs.gems
	for result in [-1,-2,1]:
		bridge.status = result
		_check(store.watch_ad("gem_well") and not store.watch_ad("gem_well"), "one demo request at a time")
		await _frames(25)
		var granted := 1 if result == 1 else 0
		_check(gs.gems == original_gems+granted*2 and data.ads_left("gem_well")==2-granted, "demo result %d only pays after reward" % result)
	store.ad_backend = fake
	var settings: GDScript = load("res://scripts/ui/settings_panel.gd")
	await _frames(300)
	var requests := get_first_node_in_group("request_manager")
	requests._on_tag_tick(30)
	hud._on_prompt("Konuş")
	await _frames(5)
	var tag_rect: Rect2 = requests._hud.get_child(0).get_global_rect()
	_check(not tag_rect.intersects(hud._prompt_pill.get_global_rect()), "tag and action prompt separated")
	await _shot("tag")
	requests._hud_hide()
	hud._on_prompt("")
	settings._developer()
	await _frames(5)
	settings._adjust(false, 50)
	await _frames(22)
	_check(gs.gems >= 50, "developer balance")
	await _shot("developer")
	settings._adjust(true, -500)
	_check(gs.coins == 0, "developer balance clamps at zero")
	settings._confirm_reset()
	ui._on_dialog_pressed("cancel")
	_check(gs.gems >= 50, "cancel reset keeps current save")
	ui.close_panels()
	hud.teach_menu(true)
	await _frames(8)
	await _shot("menu")
	var tour := hud.get_node("HelpTour").get_child(0)
	tour._advance()
	await _frames(4)
	tour._close()
	await _frames(3)
	_check(not paused, "tour resumes game")
	var tut := get_first_node_in_group("tutorial")
	tut.start(1, true)
	tut._go(2)
	hud.teach_water(true)
	await _frames(10)
	await _shot("water")
	tour = hud.get_node("HelpTour").get_child(0)
	tour._advance()
	await _frames(6)
	await _shot("pump")
	tour._close()
	await _frames(2)
	settings._confirm_reset()
	ui._on_dialog_pressed("reset")
	await _frames(40)
	_check(current_scene != null and gs.coins == gs.START_COINS and gs.gems == 0 and not gs.get_flag("tutorial_done"), "confirmed reset reloads a new game")
	print("RESULT failures=", failures)
	quit(1 if failures else 0)
