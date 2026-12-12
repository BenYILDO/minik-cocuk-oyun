extends SceneTree
## Run: godot --headless --path . --script res://tests/test_request_give.gd -- --profile=test
## Regression: a delivery request ("bring me N <crop>") must complete when the player taps "Ver" in the
## dialog. The dialog callback is fired by UI._on_dialog_pressed AFTER close_panels() (which emits
## panel_closed); the request id must survive that (it used to be wiped -> "Ver" did nothing).

const RD := preload("res://scripts/features/requests/request_data.gd")

var failed := false


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var gs: Node = root.get_node("GameState")
	var ui: Node = root.get_node("UI")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(8)
	gs.call("reset_game")
	ui.call("close_panels")
	var mgr = main.find_child("Requests", true, false)
	_check(mgr != null, "request manager present")
	if mgr == null:
		quit(1)
		return
	await _frames(30)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var crops: Array = RD.crops().keys()
	_check(crops.size() >= 6, "crop table has %d crops" % crops.size())
	for crop in crops:
		for state in ["new", "active"]:
			var n := 5
			var list: Array = mgr.call("get_list")
			list.clear()
			var r: Dictionary = RD.make("deliver", "Ayşe Teyze", rng, {"crops": [crop]}, "t_%s_%s" % [crop, state])
			r["crop"] = crop
			r["n"] = n
			r["state"] = state
			r["help"] = true
			r["coins"] = 0
			list.append(r)
			var key := "crop_" + str(crop)
			gs.call("add_item", key, n - int(gs.call("get_count", key)))
			_check(int(gs.call("get_count", key)) == n, "%s/%s: player has exactly %d" % [crop, state, n])
			mgr.call("open_request_dialog", r)
			await _frames(2)
			_check(ui.call("is_panel_open"), "%s/%s: dialog open" % [crop, state])
			# same path as the "Ver" button: UI closes the panel, then calls the callback
			ui.call("_on_dialog_pressed", "give")
			await _frames(2)
			_check(str(r["state"]) == "done", "%s/%s: request completed" % [crop, state])
			_check(int(gs.call("get_count", key)) == 0, "%s/%s: inventory decreased to 0" % [crop, state])
	print("RESULT: ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
