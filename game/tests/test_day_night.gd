extends SceneTree
## Headless: --headless --path . --script res://tests/test_day_night.gd -- --profile=test

var _fails := 0


func _check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		print("PASS ", name, " ", extra)
	else:
		_fails += 1
		print("FAIL ", name, " ", extra)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gs := root.get_node("/root/GameState")
	gs.reset_game()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	var dn := get_first_node_in_group("day_night")
	_check("day_night node exists", dn != null)
	if dn == null:
		print("RESULT: FAIL")
		quit(1)
		return

	# clock advances
	dn.set_hour(10.0, true)
	var h0: float = dn.hour
	await create_timer(1.0).timeout
	_check("clock advances", dn.hour > h0, "%.4f -> %.4f" % [h0, dn.hour])
	var cycle: float = dn.day_length_s()
	_check("full day ~16 min", absf(cycle - 960.0) < 1.0, "%.0f s" % cycle)

	# lamps
	_check("lamps found", dn.lamp_count() >= 10, "n=%d" % dn.lamp_count())
	dn.set_hour(21.0, true)
	_check("lamps on at 21:00", dn.lamps_lit_count() == dn.lamp_count(), "%d/%d" % [dn.lamps_lit_count(), dn.lamp_count()])
	_check("lamp lights bounded", dn.active_light_count() <= dn.LAMP_LIGHTS_MAX and dn.active_light_count() > 0, "active=%d" % dn.active_light_count())
	dn.set_hour(12.0, true)
	_check("lamps off at 12:00", dn.lamps_lit_count() == 0 and dn.active_light_count() == 0)

	# staggered fade: flip to night in real time
	dn.set_hour(19.4, true)
	dn.time_scale = 60.0
	await create_timer(0.5).timeout
	dn.time_scale = 1.0
	var mid_lit: int = dn.lamps_lit_count()
	var started: bool = dn.lamp_level(0) > 0.0
	await create_timer(6.0).timeout
	_check("lamps fade on staggered", started and dn.lamps_lit_count() == dn.lamp_count(), "mid=%d final=%d" % [mid_lit, dn.lamps_lit_count()])

	# light never black at night
	for h in [21.0, 23.0, 2.0, 4.5]:
		dn.set_hour(h, true)
		var dir_e: float = dn.total_directional_energy()
		var amb: float = dn.ambient_energy()
		var amb_c: Color = dn.env.ambient_light_color
		_check("night %.1f not black" % h, dir_e + amb > 0.4 and amb_c.get_luminance() > 0.2, "dir=%.2f amb=%.2f lum=%.2f" % [dir_e, amb, amb_c.get_luminance()])
	dn.set_hour(12.0, true)
	_check("noon sun bright", dn.sun_light.light_energy > 0.4 and dn.sun_light.visible)
	dn.set_hour(23.0, true)
	_check("night: sun off, moon on", not dn.sun_light.visible and dn.moon_light.visible and not dn.moon_light.shadow_enabled)

	# persistence
	dn.set_hour(15.25, true)
	dn.store()
	gs.save_game()
	gs.data = {}
	gs.load_game()
	_check("hour persisted in save", absf(float(gs.get_data("time_of_day", -1.0)) - 15.25) < 0.01, str(gs.get_data("time_of_day", -1.0)))

	# sleep -> morning
	dn.set_hour(22.5, true)
	gs.emit_event("wake", {})
	_check("sleep sets morning 07:00", absf(dn.hour - 7.0) < 0.05 and dn.lamps_lit_count() == 0, "hour=%.2f" % dn.hour)

	# autumn map shares the clock
	gs.set_data("current_map", "autumn")
	main.queue_free()
	await create_timer(0.3).timeout
	gs.set_data("time_of_day", 21.0)   # after the old DayNight stored its own value on exit
	var main2: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main2)
	await create_timer(0.5).timeout
	var dn2 := get_first_node_in_group("day_night")
	_check("autumn: day_night present, clock restored", dn2 != null and absf(dn2.hour - 21.0) < 0.2, "hour=%.2f" % (dn2.hour if dn2 else -1.0))
	_check("autumn: lamps lit at night", dn2 != null and dn2.lamp_count() >= 2 and dn2.lamps_lit_count() == dn2.lamp_count(), "n=%d" % (dn2.lamp_count() if dn2 else -1))

	gs.set_data("current_map", "island")
	gs.reset_game()
	print("RESULT: ", "PASS" if _fails == 0 else "FAIL (%d)" % _fails)
	quit(0 if _fails == 0 else 1)
