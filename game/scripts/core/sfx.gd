extends Node
## Autoload "Sfx": all sound effects, ambience and volume settings.
##
##   Sfx.play("coin")                            # UI / non-positional
##   Sfx.play("bark", global_position)           # positional (AudioStreamPlayer3D)
##   Sfx.play("land", null, -3.0, 0.1)           # volume_db, pitch_var
##   Sfx.set_engine(true, speed_ratio)           # looping car engine (pitch + volume follow ratio 0..1.5)
##   Sfx.set_ambient(true)                       # soft wind bed + random bird calls
##   Sfx.set_bus_volume("SFX", 0.5) / Sfx.set_muted(true)
##
## Files: Kenney CC0 files dropped in assets/audio/sfx/<file>.ogg win over the procedural
## fallbacks in assets/audio/sfx/gen/<file>.wav (see assets/audio/CREDITS.md).
## Debug log: env SFX_LOG=1 or `Sfx.log_enabled = true` prints "SFX <name> t=<msec>" for every play.

signal played(sound_name: String)

const SFX_DIR := "res://assets/audio/sfx/"
const GEN_DIR := "res://assets/audio/sfx/gen/"
const JINGLE_DIR := "res://assets/audio/jingles/"
const BUSES := ["Music", "SFX", "Ambient"]
const SETTINGS_PATH := "user://audio_settings.cfg"
const POOL_2D := 8
const POOL_3D := 8

## name -> {file, db (base volume), cd (cooldown seconds), loop, group}
const SOUNDS := {
	"ui_click": {"file": "ui_click", "db": -6.0, "cd": 0.04},
	"ui_open": {"file": "ui_open", "db": -7.0, "cd": 0.1},
	"ui_close": {"file": "ui_close", "db": -8.0, "cd": 0.1},
	"coin": {"file": "coin", "db": -6.0, "cd": 0.12},
	"coin_spend": {"file": "coin_spend", "db": -7.0, "cd": 0.12},
	"buy": {"file": "buy", "db": -5.0, "cd": 0.15},
	"sell": {"file": "sell", "db": -5.0, "cd": 0.2},
	"error": {"file": "error", "db": -6.0, "cd": 0.35},
	"plant": {"file": "plant", "db": -3.0, "cd": 0.1},
	"water": {"file": "water", "db": -5.0, "cd": 0.15},
	"harvest": {"file": "harvest", "db": -3.0, "cd": 0.08},
	"unlock": {"file": "unlock", "db": -4.0, "cd": 0.4, "group": "fanfare"},
	"level_up": {"file": "level_up", "db": -4.0, "cd": 0.4, "group": "fanfare"},
	"quest": {"file": "quest", "db": -4.0, "cd": 0.4, "group": "fanfare"},
	"celebrate": {"file": "celebrate", "db": -4.0, "cd": 0.4, "group": "fanfare"},
	"jump": {"file": "jump", "db": -8.0, "cd": 0.15},
	"land": {"file": "land", "db": -7.0, "cd": 0.15},
	"step_1": {"file": "step_grass_1", "db": -12.0, "cd": 0.0},
	"step_2": {"file": "step_grass_2", "db": -12.0, "cd": 0.0},
	"step_3": {"file": "step_grass_3", "db": -12.0, "cd": 0.0},
	"step_4": {"file": "step_grass_4", "db": -12.0, "cd": 0.0},
	"door": {"file": "door", "db": -4.0, "cd": 0.3},
	"horn": {"file": "horn", "db": -5.0, "cd": 0.3},
	"car_land": {"file": "car_land", "db": -4.0, "cd": 0.2},
	"bark": {"file": "bark_1", "db": -4.0, "cd": 0.3, "variants": ["bark_1", "bark_2", "bark_3"]},
	"whistle": {"file": "whistle", "db": -8.0, "cd": 0.6},
	"pop": {"file": "pop", "db": -8.0, "cd": 0.08},
	"thud": {"file": "thud", "db": -8.0, "cd": 0.12},
	"splash": {"file": "splash", "db": -6.0, "cd": 0.3},
	"engine": {"file": "engine_loop", "db": -10.0, "cd": 0.0, "loop": true},
	"wind": {"file": "wind_loop", "db": -24.0, "cd": 0.0, "loop": true},
	"bird": {"file": "bird_1", "db": -17.0, "cd": 0.0,
		"variants": ["bird_1", "bird_2", "bird_3", "bird_4", "bird_5", "bird_6"]},
}

var log_enabled: bool = false
## When true play() does nothing (silent setup in demos / tests).
var silenced: bool = false
## Last played sound names (newest last) - handy for tests.
var history: Array[String] = []

var _streams: Dictionary = {}
var _last_play: Dictionary = {}        # name -> msec
var _last_group: Dictionary = {}       # group -> msec
var _pool2d: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _engine: AudioStreamPlayer
var _birds: AudioStreamPlayer     # soft wind/leaf bed
var _ambient_on: bool = false
var _bird_timer: float = 5.0
var _eng_pitch: float = 0.65
var _eng_db: float = -80.0
var _eng_pitch_t: float = 0.65
var _eng_db_t: float = -80.0
var _engine_on: bool = false
var _muted: bool = false
var _step_i: int = 0
var _step_dist: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	log_enabled = OS.get_environment("SFX_LOG") == "1"
	_ensure_buses()
	_load_settings()
	for i in POOL_2D:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_pool2d.append(p)
	for i in POOL_3D:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = &"SFX"
		p3.unit_size = 10.0
		p3.max_distance = 70.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p3)
		_pool3d.append(p3)
	_engine = AudioStreamPlayer.new()
	_engine.bus = &"SFX"
	_engine.stream = get_stream("engine")
	_engine.volume_db = -80.0
	add_child(_engine)
	_birds = AudioStreamPlayer.new()
	_birds.bus = &"Ambient"
	_birds.stream = get_stream("wind")
	_birds.volume_db = float(SOUNDS["wind"]["db"])
	add_child(_birds)
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("game_event"):
		gs.connect("game_event", _on_game_event)


# ---------------------------------------------------------------- loading
func has_sound(sound_name: String) -> bool:
	return SOUNDS.has(sound_name)


func sound_names() -> Array:
	return SOUNDS.keys()


## Returns the (cached) stream for a registered name, or null when the file is missing.
func get_stream(sound_name: String) -> AudioStream:
	if _streams.has(sound_name):
		return _streams[sound_name]
	var info: Dictionary = SOUNDS.get(sound_name, {})
	if info.is_empty():
		return null
	return _load_file(sound_name, str(info["file"]), info)


func _load_file(key: String, f: String, info: Dictionary) -> AudioStream:
	if _streams.has(key):
		return _streams[key]
	var st: AudioStream = null
	for path in [SFX_DIR + f + ".ogg", JINGLE_DIR + f + ".ogg", SFX_DIR + f + ".wav", GEN_DIR + f + ".wav"]:
		if ResourceLoader.exists(path):
			st = load(path) as AudioStream
			if st != null:
				break
	if st != null and bool(info.get("loop", false)):
		st = st.duplicate()
		if st is AudioStreamWAV:
			var w := st as AudioStreamWAV
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = w.data.size() / 2
		elif st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
	_streams[key] = st
	return st


# ---------------------------------------------------------------- playing
## Plays a registered sound. `pos` (Vector3) makes it positional; null = plain UI/2D.
## Returns true if it actually started (false: unknown, on cooldown or file missing).
func play(sound_name: String, pos: Variant = null, volume_db: float = 0.0, pitch_var: float = 0.08) -> bool:
	var info: Dictionary = SOUNDS.get(sound_name, {})
	if info.is_empty() or silenced:
		return false
	var now := Time.get_ticks_msec()
	var cd := float(info.get("cd", 0.0))
	if cd > 0.0 and now - int(_last_play.get(sound_name, -100000)) < int(cd * 1000.0):
		return false
	var grp := str(info.get("group", ""))
	if grp != "" and now - int(_last_group.get(grp, -100000)) < 600:
		return false
	var st: AudioStream
	var variants: Array = info.get("variants", [])
	if variants.is_empty():
		st = get_stream(sound_name)
	else:
		var vf := str(variants[randi() % variants.size()])
		st = _load_file(vf, vf, info)
	if st == null:
		return false
	_last_play[sound_name] = now
	if grp != "":
		_last_group[grp] = now
	var db := float(info["db"]) + volume_db
	var pitch := 1.0 + randf_range(-pitch_var, pitch_var)
	if pos is Vector3 and _pool3d.size() > 0 and is_inside_tree():
		var p3 := _free_3d()
		p3.stream = st
		p3.volume_db = db
		p3.pitch_scale = pitch
		p3.global_position = pos
		p3.play()
	elif _pool2d.size() > 0:
		var p := _free_2d()
		p.stream = st
		p.volume_db = db
		p.pitch_scale = pitch
		p.play()
	history.append(sound_name)
	if history.size() > 64:
		history.pop_front()
	if log_enabled:
		print("SFX %s t=%d" % [sound_name, now])
	played.emit(sound_name)
	return true


func _free_2d() -> AudioStreamPlayer:
	for p in _pool2d:
		if not p.playing:
			return p
	return _pool2d[0]


func _free_3d() -> AudioStreamPlayer3D:
	for p in _pool3d:
		if not p.playing:
			return p
	return _pool3d[0]


## Footsteps: call every physics frame with the distance walked; plays a step each `stride` metres.
func step_distance(dist: float, stride: float = 1.7, volume_db: float = 0.0) -> void:
	_step_dist += dist
	if _step_dist >= stride:
		_step_dist = fmod(_step_dist, stride)
		_step_i = (_step_i + 1 + randi() % 3) % 4
		play("step_%d" % (_step_i + 1), null, volume_db, 0.12)


# ---------------------------------------------------------------- loops
## Car engine loop. `ratio` = |speed| / top_speed (0..1.5). Pitch and volume follow it.
func set_engine(on: bool, ratio: float = 0.0) -> void:
	if _engine == null:
		return
	if not on:
		if _engine_on:
			_engine_on = false
			_engine.stop()
			_engine.volume_db = -80.0
		return
	var r := clampf(ratio, 0.0, 1.6)
	_eng_pitch_t = lerpf(0.65, 1.9, r / 1.6)
	_eng_db_t = float(SOUNDS["engine"]["db"]) + lerpf(-5.0, 2.0, minf(r, 1.0))
	if not _engine_on:
		_engine_on = true
		_eng_pitch = _eng_pitch_t
		_eng_db = _eng_db_t - 6.0
		if _engine.stream != null:
			_engine.play()
		if log_enabled:
			print("SFX engine t=%d" % Time.get_ticks_msec())
		history.append("engine")
		played.emit("engine")


func is_engine_on() -> bool:
	return _engine_on


## Sparse random bird calls only (no fixed rhythm). The continuous wind bed was removed:
## players found a constant background hiss annoying.
func set_ambient(on: bool) -> void:
	if on and not _ambient_on:
		_bird_timer = randf_range(3.0, 6.0)
	_ambient_on = on
	if _birds != null:
		_birds.stop()


func _process(delta: float) -> void:
	if _engine_on and _engine != null:
		var k := 1.0 - exp(-9.0 * delta)
		_eng_pitch = lerpf(_eng_pitch, _eng_pitch_t, k)
		_eng_db = lerpf(_eng_db, _eng_db_t, k)
		_engine.pitch_scale = _eng_pitch
		_engine.volume_db = _eng_db
	if _ambient_on:
		_bird_timer -= delta
		if _bird_timer <= 0.0:
			_bird_timer = randf_range(4.0, 10.0)
			var pos: Variant = null
			var gs := get_node_or_null("/root/GameState")
			var pl: Node3D = gs.call("get_player") as Node3D if gs != null and gs.has_method("get_player") else null
			if pl != null and is_instance_valid(pl) and pl.is_inside_tree():
				var a := randf() * TAU
				pos = pl.global_position + Vector3(cos(a), 0.0, sin(a)) * randf_range(8.0, 22.0) + Vector3(0, randf_range(3.0, 8.0), 0)
			play("bird", pos, randf_range(-3.0, 1.0), 0.18)


# ---------------------------------------------------------------- buses / settings
func _ensure_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, b)
			AudioServer.set_bus_send(idx, &"Master")


## Linear 0..1 per bus ("Master", "Music", "SFX", "Ambient").
func set_bus_volume(bus: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx == -1:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(linear, 0.0, 1.0)) if linear > 0.001 else -80.0)
	_save_settings()


func get_bus_volume(bus: String) -> float:
	var idx := AudioServer.get_bus_index(bus)
	if idx == -1:
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(idx))


func set_bus_muted(bus: String, muted: bool) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx != -1:
		AudioServer.set_bus_mute(idx, muted)
		_save_settings()


func is_bus_muted(bus: String) -> bool:
	var idx := AudioServer.get_bus_index(bus)
	return idx != -1 and AudioServer.is_bus_mute(idx)


## Mutes / unmutes everything (Master bus).
func set_muted(muted: bool) -> void:
	_muted = muted
	set_bus_muted("Master", muted)


func is_muted() -> bool:
	return is_bus_muted("Master")


func _save_settings() -> void:
	var cf := ConfigFile.new()
	for b in ["Master"] + BUSES:
		var idx := AudioServer.get_bus_index(b)
		if idx != -1:
			cf.set_value("audio", b + "_vol", AudioServer.get_bus_volume_db(idx))
			cf.set_value("audio", b + "_mute", AudioServer.is_bus_mute(idx))
	cf.save(SETTINGS_PATH)


func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) != OK:
		return
	for b in ["Master"] + BUSES:
		var idx := AudioServer.get_bus_index(b)
		if idx != -1:
			AudioServer.set_bus_volume_db(idx, float(cf.get_value("audio", b + "_vol", AudioServer.get_bus_volume_db(idx))))
			AudioServer.set_bus_mute(idx, bool(cf.get_value("audio", b + "_mute", false)))


# ---------------------------------------------------------------- gameplay events
func _on_game_event(ev: String, data: Dictionary) -> void:
	match ev:
		"plant": play("plant")
		"water": play("water")
		"harvest": play("harvest")
		"sell": play("sell")
		"buy": play("buy")
		"not_enough_coins": play("error")
		"coins_earned":
			var reason := str(data.get("reason", ""))
			if not (reason in ["sell", "quest", "daily"]):
				play("coin")
		"field_buy", "plot_unlock", "crop_unlocked", "map_unlocked": play("unlock")
		"house_upgrade", "car_upgrade", "doghouse_upgrade": play("level_up")
		"quest_complete", "daily_reward": play("quest")
		"jump": play("jump")
		"car_enter", "car_exit": play("door")
		"carry_pick": play("pop")
		"carry_drop": play("thud")
		"carry_throw": play("jump", null, -2.0)
		"dog_feed", "dog_water": play("pop")
		"travel": play("splash")
