extends SceneTree
## Audio tour: plays a scripted sequence of gameplay actions ~1.5 s apart and prints
## "TOUR <label> t=<msec since start> vt=<game msec> abs=<ticks>" before each step, then quits.
## Needs a window (not headless). Plain run:
##   Godot_v4.7.2-stable_win64.exe --path game --script res://tests/demo_sfx_tour.gd
## Record video + audio with Movie Maker:
##   Godot_v4.7.2-stable_win64.exe --path game --write-movie out.avi --fixed-fps 30 --script res://tests/demo_sfx_tour.gd
## Set SFX_LOG=1 to also print "SFX <name> t=<msec>" lines (this script enables it itself).
## t = wall-clock ms since tour start; abs = wall-clock ticks (same clock as the SFX log t=); vt = ms of game time (= video time under Movie Maker).

const GAP := 1.5

var _t0 := 0
var _vt := 0.0
var _gs: Node
var _farm: Node
var _plot: Node
var _car: Node
var _dog: Node
var _player: Node3D


func _initialize() -> void:
	root.add_child(load("res://scenes/main.tscn").instantiate())
	_run.call_deferred()


func _process(delta: float) -> bool:
	_vt += delta
	return false


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _step(label: String) -> void:
	print("TOUR %s t=%d vt=%d abs=%d" % [label, Time.get_ticks_msec() - _t0, int(_vt * 1000.0), Time.get_ticks_msec()])


func _run() -> void:
	var sfx := root.get_node("Sfx")
	sfx.log_enabled = true
	_gs = root.get_node("GameState")
	await _wait(2.0)
	# ---- silent setup (SFX bus muted so the tour starts clean)
	sfx.silenced = true
	_gs.reset_game()
	_gs.add_coins(5000, "tour")
	_farm = get_first_node_in_group("farm")
	_player = _gs.get_player()
	var dogf := get_first_node_in_group("dog_feature")
	if dogf != null:
		dogf.buy_item("puppy")
	_car = get_first_node_in_group("car_feature")
	if _car != null:
		_car.on_shop_select("buy")
		for n in range(2, 6):
			_car.on_shop_select("up%d" % n)
	root.get_node("UI").close_panels()
	root.get_node("UI").close_panels()
	await _wait(2.0)
	root.get_node("UI").close_panels()
	await _wait(5.0)  # let the "Süper Araba" banner and coin effects finish before recording
	_dog = dogf.get("dog") if dogf != null else null
	_plot = _farm.plots[0] if _farm != null and _farm.plots.size() > 0 else null
	sfx.silenced = false
	_t0 = Time.get_ticks_msec()
	_vt = 0.0
	_gs.add_coins(0)

	_step("ui_click")
	var b: Button = root.get_node("UI").make_button("Tamam")
	root.get_node("UI").add_child(b)
	b.button_down.emit()
	b.queue_free()
	await _wait(GAP)

	_step("panel_open (seed shop)")
	_farm.open_seed_shop()
	await _wait(GAP)
	_step("buy_seeds")
	_farm.buy_seed("carrot", 3)
	await _wait(GAP)
	_step("panel_close")
	root.get_node("UI").close_panels()
	await _wait(GAP)

	_step("plant")
	if _plot != null:
		_plot.plant("carrot")
	await _wait(GAP)
	_step("water")
	if _plot != null:
		_plot.water()
	await _wait(GAP)
	_step("harvest")
	if _plot != null:
		var info: Dictionary = load("res://scripts/features/farm/crop_data.gd").CROPS["carrot"]
		_plot.data = {"crop": "carrot", "w": int(info["waters"]), "t": _gs.now() - 99999.0}
		_plot.harvest()
	await _wait(GAP)
	_step("sell (market)")
	_farm.sell_crop("carrot", true)
	await _wait(GAP)
	_step("coin gain")
	_gs.add_coins(25, "gift")
	await _wait(GAP)
	_step("coin spend")
	sfx.play("coin_spend")
	await _wait(GAP)
	_step("not enough money (error)")
	_gs.spend_coins(99999999, "tour")
	await _wait(GAP)
	_step("quest complete")
	_gs.emit_event("quest_complete", {"id": "tour"})
	await _wait(GAP)
	_step("celebrate banner")
	root.get_node("UI").celebrate("Görev Tamamlandı!", "Harika iş!")
	await _wait(2.5)

	_step("jump + land")
	Input.action_press("jump")
	await _wait(0.12)
	Input.action_release("jump")
	await _wait(1.4)
	_step("footsteps (walk 3 s)")
	Input.action_press("move_forward")
	await _wait(3.0)
	Input.action_release("move_forward")
	await _wait(GAP)

	_step("enter car")
	if _car != null:
		_car.enter_car()
	await _wait(GAP)
	_step("drive (engine 4 s)")
	var veh: CharacterBody3D = _car.vehicle
	veh.place(Vector3(79.0, _gs.ground_y(79.0, 60.0) + 0.3, 60.0), 0.0)
	Input.action_press("move_forward")
	await _wait(2.0)
	Input.action_release("move_forward")
	print("TOURPOS drive end ", veh.global_position)
	await _wait(2.0)
	_step("horn")
	veh.honk()
	await _wait(GAP)
	_step("ramp jump + landing thud")
	veh.place(Vector3(79.0, _gs.ground_y(79.0, 26.0) + 0.3, 26.0), 0.0)
	Input.action_press("move_forward")
	await _wait(4.0)
	print("TOURPOS ramp end ", veh.global_position)
	Input.action_release("move_forward")
	await _wait(1.0)
	_step("exit car")
	_car.exit_car()
	await _wait(GAP)

	_step("dog call (whistle + bark)")
	if dogf != null:
		dogf.call_dog()
	await _wait(GAP)
	_step("dog bark")
	if _dog != null and is_instance_valid(_dog):
		_dog.model.bark()
	await _wait(GAP)
	_step("crop unlock jingle")
	_gs.emit_event("crop_unlocked", {"crop": "pumpkin"})
	await _wait(3.0)
	_step("done")
	quit(0)
