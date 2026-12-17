extends SceneTree
## Run with a disposable --profile and a graphical display.

func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _run() -> void:
	await _frames(2)
	var gs := root.get_node("GameState")
	var ui := root.get_node("UI")
	gs.set_flag("tutorial_done", true)
	root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(195)
	ui.close_panels()
	var quests := get_first_node_in_group("quest_manager")
	quests.open_daily_panel()
	await _frames(20)
	var scroll: ScrollContainer = ui.get("_scroll")
	var path := ProjectSettings.globalize_path("res://../build/")
	DirAccess.make_dir_recursive_absolute(path)
	for shot in ["daily", "gifts"]:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(path + shot + ".png")
		print("SHOT ", shot)
		scroll.scroll_vertical = 340
		await _frames(6)
	quit()
