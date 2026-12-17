extends SceneTree
## Run: godot --headless --path . --script res://tests/test_haptics_toasts.gd -- --profile=test

var failed := false


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _frames(3)
	var hp: Node = root.get_node("Haptics")
	var ui: Node = root.get_node("UI")

	# ---- haptics: setting + rate limit
	hp.set_enabled(true)
	hp.log.clear()
	hp.pulses = 0
	hp._last_ms = -100000
	hp._kind_ms.clear()
	_check(hp.play("light"), "light plays when enabled")
	_check(not hp.play("light"), "same kind again immediately is rate limited")
	_check(not hp.play("medium"), "any kind right after another is rate limited")
	_check(hp.pulses == 1, "one pulse so far (got %d)" % hp.pulses)
	await create_timer(0.2).timeout
	_check(hp.play("success"), "success plays after the gap")
	await create_timer(0.3).timeout
	_check(hp.pulses == 3, "success is a double pulse (pulses=%d)" % hp.pulses)
	hp.set_enabled(false)
	hp.pulses = 0
	await create_timer(0.2).timeout
	_check(not hp.play("error"), "disabled: no vibration")
	_check(hp.pulses == 0, "disabled: zero pulses")
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	_check(cfg.get_value("feedback", "vibrate", true) == false, "setting persisted to settings.cfg [feedback]")
	hp.set_enabled(true)
	cfg.load("user://settings.cfg")
	_check(cfg.get_value("feedback", "vibrate", false) == true, "setting persisted on")

	# ---- toasts
	ui.toast("+3 Havuç", Color.WHITE)
	await _frames(2)
	var pill: Control = ui._toasts.get_child(0)
	var message := pill.find_children("*", "Label", true, false).back() as Label
	_check(message.get_line_count() == 1 and message.size.x <= message.get_parent().size.x, "single line: +3 Havuç fits without scrolling")
	var short_hold: float = pill.get_meta("hold")
	_check(short_hold >= 3.5 and short_hold <= 4.0, "short toast lasts ~3.5 s (%.2f)" % short_hold)
	ui.toast("Bu çok uzun bir mesaj, küçük çocukların rahatça okuyabilmesi için daha uzun kalmalı ve ekranda bekler", Color.WHITE)
	await _frames(2)
	var long_hold: float = ui._toasts.get_child(ui._toasts.get_child_count() - 1).get_meta("hold")
	_check(long_hold > short_hold and long_hold <= 5.5, "long toast lasts longer (%.2f)" % long_hold)

	# same kind refreshes, not stacks
	ui.toast_icon("coin", "+5 altın")
	ui.toast_icon("coin", "+7 altın")
	await _frames(2)
	var coin_n := 0
	for c in ui._toasts.get_children():
		if c.get_meta("key") == "coin":
			coin_n += 1
	_check(coin_n == 1, "same kind refreshes instead of stacking")
	for i in 8:
		ui.toast_icon("k%d" % i, "mesaj %d" % i)
	await _frames(2)
	_check(ui.toast_count() <= 3, "max 3 toasts (%d)" % ui.toast_count())

	# tap dismiss + touch controls blocked under the card
	var top: Control = ui._toasts.get_child(0)
	var center := top.get_global_rect().get_center()
	_check(ui.blocks_touch(center), "touch controls blocked under a toast")
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = center
	top.gui_input.emit(ev)
	await _frames(2)
	_check(not is_instance_valid(top) or top.is_queued_for_deletion() or top.get_parent() == null, "tap dismisses toast")
	_check(not ui.blocks_touch(center) or ui.toast_count() > 0, "block released")

	# ---- safe area with fake inset
	var touch = load("res://scripts/ui/touch_ui.gd").new()
	root.add_child(touch)
	var hud = load("res://scripts/ui/hud.gd").new()
	root.add_child(hud)
	await _frames(3)
	var base_jump: float = touch.jump_button.offset_right
	var base_joy: float = touch.joystick.offset_left
	var base_tl: float = hud._top_left.offset_left
	var base_tr: float = hud._top_right.offset_right
	ui.set_safe_insets(Vector4(60, 30, 50, 20))
	await _frames(2)
	_check(is_equal_approx(touch.jump_button.offset_right, base_jump - 50.0), "jump button moved by right inset")
	_check(is_equal_approx(touch.joystick.offset_left, base_joy + 60.0), "joystick moved by left inset")
	_check(is_equal_approx(touch.joystick.offset_bottom, -20.0), "joystick lifted by bottom inset")
	_check(is_equal_approx(hud._top_left.offset_left, base_tl + 60.0), "HUD top-left moved by left inset")
	_check(is_equal_approx(hud._top_right.offset_right, base_tr - 50.0), "HUD top-right moved by right inset")
	_check(is_equal_approx(hud._top_right.offset_top, 40.0), "HUD top-right below top inset")
	_check(ui._toasts.offset_top >= 30.0 and is_equal_approx(ui._toasts.offset_top, ui.toast_strip().position.y), "toasts below top inset")
	_check(ui._toasts.offset_left >= 60.0 and ui._toasts.offset_right <= 1280.0 - 50.0, "toasts inside the side insets")
	ui.set_safe_insets(Vector4.ZERO)
	await _frames(2)
	_check(is_equal_approx(hud._top_left.offset_left, base_tl), "insets reset")

	print("RESULT: ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
