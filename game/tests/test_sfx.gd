extends SceneTree
## Sound system test: godot --headless --path . --script res://tests/test_sfx.gd   (expect RESULT ALL OK)

var f := 0
var fails := 0
var gs: Node
var sfx: Node
var seen: Array[String] = []


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _on_played(n: String) -> void:
	seen.append(n)


func _process(_d: float) -> bool:
	f += 1
	if f == 1:
		gs = root.get_node("GameState")
		sfx = root.get_node_or_null("Sfx")
		_check(sfx != null, "Sfx autoload present")
		if sfx == null:
			print("RESULT FAIL")
			quit(1)
			return true
		sfx.log_enabled = true
		sfx.played.connect(_on_played)
		for b in ["Master", "Music", "SFX", "Ambient"]:
			_check(AudioServer.get_bus_index(b) != -1, "bus " + b)
		for n in sfx.sound_names():
			var st: AudioStream = sfx.get_stream(n)
			_check(st != null and st.get_length() > 0.0, "stream loads: " + n)
		var loop_ok := true
		for n in ["engine", "wind"]:
			var w := sfx.get_stream(n) as AudioStreamWAV
			if w != null and w.loop_mode != AudioStreamWAV.LOOP_FORWARD:
				loop_ok = false
		_check(loop_ok, "loops configured")
		for n in sfx.sound_names():
			if n in ["engine", "wind"]:
				continue
			sfx._last_play.clear()
			sfx._last_group.clear()
			_check(sfx.play(n), "play " + n)
			sfx._last_play.clear()
			sfx._last_group.clear()
			_check(sfx.play(n, Vector3(1, 0, 2)), "play 3D " + n)
		_check(not sfx.play("nonexistent"), "unknown name returns false")
		sfx._last_play.clear()
		sfx.play("coin")
		_check(not sfx.play("coin"), "cooldown blocks immediate repeat")
		sfx.set_engine(true, 0.5)
		_check(sfx.is_engine_on(), "engine on")
		sfx.set_engine(true, 1.2)
		sfx.set_engine(false)
		_check(not sfx.is_engine_on(), "engine off")
		sfx.set_ambient(true)
		sfx.set_ambient(false)
		sfx.set_bus_volume("SFX", 0.5)
		_check(absf(sfx.get_bus_volume("SFX") - 0.5) < 0.01, "bus volume api")
		sfx.set_bus_volume("SFX", 1.0)
		sfx.set_muted(true)
		_check(sfx.is_muted(), "mute")
		sfx.set_muted(false)
		_check(not sfx.is_muted(), "unmute")
		# gameplay events -> sounds
		seen.clear()
		sfx._last_play.clear()
		sfx._last_group.clear()
		gs.emit_event("plant", {"crop": "carrot"})
		gs.emit_event("harvest", {"crop": "carrot", "count": 1})
		gs.emit_event("buy", {"item": "x", "price": 1})
		gs.emit_event("jump", {})
		gs.reset_game()
		gs.spend_coins(999999, "test")
		for n in ["plant", "harvest", "buy", "jump", "error"]:
			_check(seen.has(n), "event -> SFX " + n)
		root.add_child(load("res://scenes/main.tscn").instantiate())
		return false
	if f == 20:
		print("RESULT ALL OK" if fails == 0 else "RESULT FAIL (%d)" % fails)
		quit(0 if fails == 0 else 1)
		return true
	return false
