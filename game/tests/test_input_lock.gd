extends SceneTree
## godot --headless --path . --script res://tests/test_input_lock.gd -- --profile=test_input_lock
## Input core: owner-keyed player locks, the UI modal stack (one gate for panels + overlays), touch
## controls that forget their fingers when hidden (first touch after closing a panel works), the touch
## interact button producing a real InputEventAction, notice-card / toast placement.

var fails := 0
var gs: Node
var ui: Node
var touch: Node
var player: Node


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _touch(idx: int, pos: Vector2, down: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.position = pos
	ev.pressed = down
	root.push_input(ev, true)


func _drag(idx: int, pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = idx
	ev.position = pos
	root.push_input(ev, true)


func _centre(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func _run() -> void:
	OS.set_environment("MINIK_TOUCH", "1")
	gs = root.get_node("GameState")
	ui = root.get_node("UI")
	gs.reset_game()
	gs.set_flag("tutorial_done", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 300:
		await process_frame
		player = gs.get_player()
		if player != null and not bool(player.call("is_locked")) and not bool(ui.call("is_blocking")):
			break
	touch = get_first_node_in_group("touch_ui")
	if touch == null:
		for n in main.get_children():
			if n.get("joystick") != null and n.get("interact_button") != null:
				touch = n
	_check("player + touch UI exist", player != null and touch != null)
	if player == null or touch == null:
		quit(1)
		return
	await _frames(5)

	# ---------------------------------------------------------- 1. owner-keyed locks
	player.call("lock", "car")
	player.call("lock", "fishing")
	player.call("unlock", "car")
	_check("one owner releasing keeps the other lock", bool(player.call("is_locked")))
	player.call("unlock", "fishing")
	_check("all owners released -> free", not bool(player.call("is_locked")))
	player.call("set_controls_enabled", false, "car")
	player.call("set_controls_enabled", true)   # legacy key, must not release "car"
	_check("legacy unlock does not release the car lock", bool(player.call("is_locked")))
	player.call("set_controls_enabled", true, "car")
	player.call("set_controls_enabled", false)
	_check("legacy lock works", bool(player.call("is_locked")))
	player.call("set_controls_enabled", true)
	_check("legacy unlock works", not bool(player.call("is_locked")) and bool(player.call("can_act")))

	# ---------------------------------------------------------- 2. modal stack
	var opened := [0]
	var closed := [0]
	var blocked_log: Array = []
	ui.panel_opened.connect(func() -> void: opened[0] += 1)
	ui.panel_closed.connect(func() -> void: closed[0] += 1)
	ui.blocking_changed.connect(func(b: bool) -> void: blocked_log.append(b))
	var croot: Control = touch.get("controls_root")
	_check("touch controls visible (MINIK_TOUCH=1)", croot.visible)
	ui.open_dialog("A", "birinci", [], Callable())
	_check("dialog -> blocking", bool(ui.call("is_blocking")) and bool(ui.call("is_panel_open")))
	_check("dialog -> touch controls hidden", not croot.visible)
	_check("dialog -> player frozen", not bool(player.call("can_act")))
	ui.open_dialog("B", "ikinci", [], Callable())
	_check("panel over panel: one stack entry", (ui.get("modal_stack") as Array).count("panel") == 1)
	_check("panel over panel: closed+opened order (2 opened, 1 closed)", opened[0] == 2 and closed[0] == 1)
	_check("panel over panel: no unblock flicker", blocked_log == [true])
	# a panel_closed listener that opens its own panel while another replaces it: still one modal
	var before_kids: Array = (ui.get("_root") as Control).get_children()
	var once := [true]
	var reopen := func() -> void:
		if once[0]:
			once[0] = false
			ui.open_dialog("C", "dinleyici", [], Callable())
	ui.panel_closed.connect(reopen)
	ui.open_dialog("D", "son", [], Callable())
	ui.panel_closed.disconnect(reopen)
	await _frames(2)
	var modals := 0
	for c in (ui.get("_root") as Control).get_children():
		if is_instance_valid(c) and not c.is_queued_for_deletion() and not before_kids.has(c) \
				and c is Control and (c as Control).mouse_filter == Control.MOUSE_FILTER_STOP \
				and c.get_child_count() > 0 and c.get_child(0) is ColorRect:
			modals += 1
	_check("listener-opened panel never leaves two modals (%d)" % modals, modals == 1)
	ui.close_panels()
	await _frames(2)
	_check("close_panels -> not blocking", not bool(ui.call("is_blocking")) and not bool(ui.call("is_panel_open")))
	_check("close_panels -> touch controls back", croot.visible)
	_check("close_panels -> player free", bool(player.call("can_act")))

	# overlays: closable one closed by close_panels, node-bound one pops when freed
	var piano_closed := [false]
	var holder := Node.new()
	root.add_child(holder)
	ui.push_overlay("piano", holder, func() -> void: piano_closed[0] = true)
	ui.push_overlay("sleep", holder)
	_check("overlays block", bool(ui.call("is_blocking")) and not croot.visible)
	ui.open_dialog("E", "ustte", [], Callable())
	ui.call("_close_modal")
	_check("closing the panel keeps the overlay", bool(ui.call("is_blocking")) and ui.call("has_overlay", "piano"))
	ui.close_panels()
	_check("close_panels closes the closable overlay", piano_closed[0] and not ui.call("has_overlay", "piano"))
	_check("non-closable overlay stays", ui.call("has_overlay", "sleep"))
	holder.queue_free()
	await _frames(2)
	_check("overlay pops when its node is freed %s" % str(ui.get("modal_stack")), not bool(ui.call("is_blocking")) and croot.visible)

	# ---------------------------------------------------------- 3. touch fingers reset by panels
	var joy: Control = touch.get("joystick")
	var ib: Control = touch.get("interact_button")
	var jb: Control = touch.get("jump_button")
	var rb: Control = touch.get("run_button")
	var jr := joy.get_global_rect()
	var jp := jr.position + Vector2(jr.size.x * 0.4, jr.size.y * 0.6)
	_touch(0, jp, true)
	_drag(0, jp + Vector2(80, 0))
	_check("joystick takes the finger", bool(joy.call("is_active")) and (joy.get("output") as Vector2).x > 0.5)
	_touch(1, _centre(ib), true)
	_check("two fingers: interact held together with the stick", bool(ib.call("is_held")) and Input.is_action_pressed("interact"))
	_touch(2, _centre(rb), true)
	_check("run toggled on", bool(rb.get("is_on")) and Input.is_action_pressed("run"))
	ui.open_dialog("F", "panel", [], Callable())
	await _frames(1)
	_check("panel resets the joystick", not bool(joy.call("is_active")) and (joy.get("output") as Vector2) == Vector2.ZERO)
	_check("panel resets the buttons", not bool(ib.call("is_held")) and int(ib.call("touch_index")) == -1)
	_check("panel releases interact + jump + run", not Input.is_action_pressed("interact") \
		and not Input.is_action_pressed("jump") and not Input.is_action_pressed("run") and not bool(rb.get("is_on")))
	# the fingers lift while the panel is up (releases arrive while hidden) and the panel closes
	_touch(0, jp, false)
	_touch(1, _centre(ib), false)
	_touch(2, _centre(rb), false)
	ui.close_panels()
	await _frames(1)
	_touch(0, jp, true)
	_drag(0, jp + Vector2(0, -80))
	_check("first stick touch after closing works", bool(joy.call("is_active")) and (joy.get("output") as Vector2).y < -0.5)
	_touch(3, _centre(jb), true)
	_check("first jump touch after closing works (2 fingers)", bool(jb.call("is_held")) and Input.is_action_pressed("jump"))
	_touch(3, _centre(jb), false)
	_touch(0, jp, false)
	_check("lift -> stick free", not bool(joy.call("is_active")) and (joy.get("output") as Vector2) == Vector2.ZERO)
	# a press with an index we still hold (lost release) replaces the stale record
	_touch(5, _centre(ib), true)
	_touch(5, _centre(ib), true)
	_check("stale finger id re-pressed: still held, one owner", bool(ib.call("is_held")) and int(ib.call("touch_index")) == 5)
	var cancel := InputEventScreenTouch.new()
	cancel.index = 5
	cancel.position = _centre(ib)
	cancel.pressed = false
	cancel.canceled = true
	root.push_input(cancel, true)
	_check("OS cancel releases the button", not bool(ib.call("is_held")) and not Input.is_action_pressed("interact"))
	# app goes to the background with a finger down
	_touch(0, jp, true)
	touch.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check("focus out resets the stick", not bool(joy.call("is_active")))
	_touch(0, jp, false)

	# ---------------------------------------------------------- 4. real interact event
	await _frames(2)   # flush the deferred action events of the presses above
	var src := GDScript.new()
	src.source_code = "extends Node\nvar downs := 0\nvar ups := 0\nfunc _unhandled_input(e: InputEvent) -> void:\n\tif e is InputEventAction and e.action == \"interact\":\n\t\tif e.pressed:\n\t\t\tdowns += 1\n\t\telse:\n\t\t\tups += 1\n"
	src.reload()
	var listener := Node.new()
	listener.set_script(src)
	root.add_child(listener)
	_touch(6, _centre(ib), true)
	await _frames(2)
	_touch(6, _centre(ib), false)
	await _frames(2)
	_check("touch interact reaches _unhandled_input once (down=%d up=%d)" % [listener.get("downs"), listener.get("ups")],
		int(listener.get("downs")) == 1 and int(listener.get("ups")) == 1)
	listener.queue_free()

	# ---------------------------------------------------------- 5. prompt: touch label vs keyboard pill
	gs.set_interaction_prompt("Arabadan in (E)")
	await _frames(1)
	var pl: Label = touch.get("prompt_label")
	_check("touch prompt above the button, no key hint", pl.visible and pl.text == "Arabadan in")
	var hud := get_first_node_in_group("hud")
	if hud == null:
		for n in main.get_children():
			if n.get("_prompt_pill") != null:
				hud = n
	if hud != null:
		_check("bottom pill hidden on touch", not (hud.get("_prompt_pill") as Control).visible)
		var gear: Control = hud.get("_settings_btn")
		_check("settings gear >= 52 px (Küçük)", gear.size.x >= 52.0 and gear.size.y >= 52.0)
	# the car writes the prompt directly: the player's cache follows, so its next write is not skipped
	player.set("_prompt", "x")
	gs.set_interaction_prompt("")
	_check("player prompt cache follows other writers", str(player.get("_prompt")) == "")
	gs.set_interaction_prompt("")

	# ---------------------------------------------------------- 6. message placement
	await _frames(8)
	var nf := root.get_node("/root/Notifier")
	var col: Rect2 = nf.call("card_column_rect")
	var hl: Rect2 = ui.get("hud_left_rect")
	var vs: Vector2 = root.get_visible_rect().size
	_check("cards: top-left column under the HUD panel", col.position.x < vs.x * 0.35 and col.position.y >= hl.end.y)
	_check("cards: layer below UI (modal) and above touch", int(nf.get("layer")) < int(ui.get("layer")) \
		and int(nf.get("layer")) > int(touch.get("layer")))
	var strip: Rect2 = ui.call("toast_strip")
	var run_r := rb.get_global_rect().grow(16)
	var int_r := ib.get_global_rect().grow(16)
	_check("toast strip never reaches the right-hand buttons", strip.end.x <= vs.x and strip.position.y < run_r.position.y \
		and not Rect2(strip.position, Vector2(strip.size.x, 200)).intersects(int_r))
	_check("toast strip width limited", strip.size.x <= 640.0 + 0.5)
	nf.set("in_game_enabled", true)
	ui.open_dialog("G", "kart bekler", [], Callable())
	nf.call("notice", "lock_test", "Deneme kartı", "", 1.0)
	_check("card hidden while a panel is open", not (nf.get_node("Gate") as Control).visible)
	ui.close_panels()
	_check("card back after the panel", (nf.get_node("Gate") as Control).visible)
	for i in 5:
		nf.call("notice", "lk%d" % i, "kart %d" % i, "", 1.0)
	_check("at most 2 cards visible (%d)" % int(nf.call("visible_count")), int(nf.call("visible_count")) <= 2)

	print("RESULT: ", "FAIL" if fails > 0 else "PASS", " (", fails, " fails)")
	quit(1 if fails > 0 else 0)
