extends Node3D
## Story feature (HIKAYE 1, 5.1): Deniz Nine's letters carried by Pırpır the seagull, map pieces, the three
## lighthouses and the map board in front of the player's house (Ada 1). Group "story".
## Save key "story" (story_data.gd). Listens: map_piece {n}, boathouse_build, boat_launch(ed), lighthouse_lit,
## lighthouse3_lit, travel. Emits: letter_read {n}, reach {place} (player enters a story place), story_light {map}.
## Public: open_map_panel(), show_letter(n), queue_letter(n), pieces(), letters_read(), lights(), deliver_pending_now().

const SD := preload("res://scripts/features/story/story_data.gd")
const Pirpir := preload("res://scripts/features/story/pirpir_model.gd")
const MapView := preload("res://scripts/features/story/story_map_view.gd")
const SignBuilder := preload("res://scripts/core/sign_builder.gd")

const FLY_TIME := 1.6
const POLL := 0.5

var map_id: String = "island"
var _st: Dictionary = {}
var _poll: float = 0.0
var _t: float = 0.0
var _inside: Dictionary = {}           # place id -> bool (reach fires on entering)
# Pırpır delivery: phase "" (idle) | "in" | "wait" | "out"
var _phase: String = ""
var _phase_t: float = 0.0
var _letter_n: int = 0
var _bird: Dictionary = {}
var _from: Vector3 = Vector3.ZERO
var _board: Node3D = null
var _voice := AudioStreamPlayer.new()
var _pending_clip := ""
var _last_clip := ""
var _stationary := 0.0
var _hint_given := false
var _perched := false
var _mail_delay := 0.0
var _last_pos := Vector3.INF
var _hint_cooldown := 0.0
var _escort := 0.0
var _ready_to_speak := false


func _ready() -> void:
	add_to_group("story")
	_voice.name = "PirpirVoice"
	_voice.bus = &"SFX"
	add_child(_voice)
	get_parent().loading_finished.connect(_begin_voice, CONNECT_ONE_SHOT)
	map_id = str(GameState.get_data("current_map", "island"))
	_load()
	_bird = Pirpir.build(self)
	(_bird["root"] as Node3D).top_level = true
	(_bird["root"] as Node3D).visible = false
	(_bird["root"] as Node3D).scale = Vector3.ONE * 1.3
	if map_id == "island":
		_build_board()
	GameState.game_event.connect(_on_event)
	if SD.MAP_LETTER.has(map_id):
		queue_letter(int(SD.MAP_LETTER[map_id]))


# ================================================================ state
func _load() -> void:
	var raw: Variant = GameState.get_data("story", null)
	var fresh := typeof(raw) != TYPE_DICTIONARY
	_st = raw if not fresh else {}
	for k in ["letters", "pending", "pieces"]:
		if typeof(_st.get(k)) != TYPE_ARRAY:
			_st[k] = []
	if typeof(_st.get("lights")) != TYPE_DICTIONARY:
		_st["lights"] = {}
	if fresh:
		_migrate()
	# JSON numbers can reload as floats. Normalize before membership tests and erase().
	for key in ["letters", "pending", "pieces"]:
		var clean: Array = []
		for raw_id in _st[key]:
			if typeof(raw_id) not in [TYPE_INT, TYPE_FLOAT, TYPE_STRING] or not str(raw_id).is_valid_float():
				continue
			var n := int(float(raw_id))
			if n < 1 or (n > 3 if key == "pieces" else not SD.LETTERS.has(n)):
				continue
			if not clean.has(n) and (key != "pending" or not _st["letters"].has(n)):
				clean.append(n)
		_st[key] = clean
	_save()


## Old saves (made before the story): count what the player already did, never re-send early letters.
func _migrate() -> void:
	var maps: Variant = GameState.get_data("unlocked_maps", [])
	var unlocked: Array = maps if typeof(maps) == TYPE_ARRAY else []
	var b: Variant = GameState.get_data("boat", {})
	var boat: Dictionary = b if typeof(b) == TYPE_DICTIONARY else {}
	var q: Variant = GameState.get_data("quests", {})
	var qd: Dictionary = q if typeof(q) == TYPE_DICTIONARY else {}
	var started := int(qd.get("main_index", 0)) > 0 or GameState.get_flag("tutorial_done")
	if unlocked.has("autumn") or map_id != "island" or bool(boat.get("launched", false)) or GameState.get_flag("boat_launched"):
		_st["pieces"] = [1]
		_st["letters"] = [1, 2]
		_st["lights"]["island"] = true
	elif bool(boat.get("boathouse", false)):
		_st["pieces"] = [1]
		_st["letters"] = [1, 2]
	elif started:
		_st["letters"] = []
		_st["pending"] = [1]
	else:
		_st["pending"] = [1]
	if GameState.get_flag("lighthouse_lit"):
		_add_piece(2, false)
		_st["lights"]["autumn"] = true
		(_st["letters"] as Array).append_array([3, 4])
	if unlocked.has("winter") and map_id != "winter":
		(_st["letters"] as Array).append(5)


func _save() -> void:
	GameState.set_data("story", _st)


func pieces() -> Array:
	return _st["pieces"]


func letters_read() -> Array:
	return _st["letters"]


func pending() -> Array:
	return _st["pending"]


func lights() -> Dictionary:
	return _st["lights"]


func is_delivering() -> bool:
	return _phase != ""


# ================================================================ events
func _on_event(ev: String, p: Dictionary) -> void:
	match ev:
		"voice_setting":
			if not p.get("on", true):
				_pending_clip = ""
				_voice.stop()
			else:
				_say("hello")
		"lesson_step":
			_say(str(p["clip"]))
		"tutorial_done":
			if p.get("skipped", false):
				_pending_clip = ""
				_voice.stop()
			elif not p.get("replay", false):
				_say("sell")
		"reach":
			if p.get("place") == "lighthouse3" and not GameState.get_flag("north_key") and not _voice.playing:
				_say("nine")
		"lawn_ready":
			_say("garden")
		"dog_buy":
			_say("dog")
		"map_piece":
			_add_piece(int(p.get("n", 0)), true)
		"boathouse_build":
			_add_piece(1, true)    # the old chest in the boathouse holds piece 1 (boat package may also emit map_piece)
		"boat_launch", "boat_launched":
			if not _st["lights"].get("island", false):
				_say("boat")
			_light("island")
		"lighthouse_lit":
			_light("autumn")
			_add_piece(2, true)
		"lighthouse3_lit":
			_light("winter")
			_add_piece(3, true)
			get_tree().create_timer(1.2).timeout.connect(func() -> void:
				UI.celebrate("Fener Festivali!", "Üç fener de yandı, Işık Yolu açıldı!", "trophy"))


func _add_piece(n: int, with_letter: bool) -> void:
	if n < 1 or n > 3:
		return
	var pc: Array = _st["pieces"]
	if pc.has(n):
		return
	pc.append(n)
	pc.sort()
	_save()
	if with_letter:
		UI.toast_icon("star", "Harita parçası %d bulundu!" % n, Color(1.0, 0.9, 0.4))
		if SD.PIECE_LETTER.has(n):
			queue_letter(int(SD.PIECE_LETTER[n]))


func _light(m: String) -> void:
	var l: Dictionary = _st["lights"]
	if bool(l.get(m, false)):
		return
	l[m] = true
	_save()
	GameState.emit_event("story_light", {"map": m})
	UI.toast_icon("star", "%s yandı!" % str(SD.LIGHT_NAMES.get(m, "Fener")), Color(1.0, 0.92, 0.5))


func _begin_voice() -> void:
	_ready_to_speak = true


func _say(clip: String) -> void:
	if GameState.get_flag("pirpir_muted"):
		return
	if clip in ["win", "ripe", "water", "grow", "north", "friend"] and not _last_clip.begins_with("letter"):
		_voice.stop()
	_pending_clip = clip
	_stationary = 0.0


func _speak_next() -> void:
	if not _ready_to_speak or _pending_clip == "" or _voice.playing:
		return
	var clip := _pending_clip
	_pending_clip = ""
	var path := "res://assets/audio/pirpir/%s.ogg" % clip
	if not ResourceLoader.exists(path):
		push_warning("Pırpır: " + path)
		return
	_voice.stream = load(path)
	_voice.play()
	_last_clip = clip
	_escort = _voice.stream.get_length() + 1.0


func on_villager_talk(v: Node) -> bool:
	if map_id != "winter" or GameState.get_flag("lighthouse3_lit"):
		return false
	match str(v.get("data").get("id", "")):
		"findik":
			if GameState.get_flag("north_directions"):
				return false
			GameState.set_flag("north_directions", true)
			_say("friend")
			UI.open_dialog("Fındık Teyze", "Deniz Nine kuzeyde, fenerin yanında. Ona selamımı götür!", [{"id":"ok", "text":"Yola çık"}], Callable(), null, "heart")
		"nine":
			if GameState.get_flag("north_key"):
				return false
			GameState.set_flag("north_key", true)
			_say("north")
			UI.open_dialog("Deniz Nine", "Hoş geldin kuzum! İşte anahtar, birlikte Kuzey Feneri’ni yakalım.", [{"id":"ok","text":"Anahtarı al"}], Callable(), null, "star")
		_:
			return false
	GameState.emit_event("winter_story", {})
	GameState.save_game()
	return true


# ================================================================ letters
func queue_letter(n: int) -> void:
	if SD.letter(n).is_empty():
		return
	if (_st["letters"] as Array).has(n) or (_st["pending"] as Array).has(n):
		return
	(_st["pending"] as Array).append(n)
	_save()


## Tests / debugging: deliver the next pending letter without waiting for Pırpır's flight.
func deliver_pending_now() -> int:
	var pd: Array = _st["pending"]
	if pd.is_empty():
		return 0
	var n := int(pd[0])
	_phase = ""
	show_letter(n)
	return n


func _busy() -> bool:
	var rm := get_tree().get_first_node_in_group("request_manager")
	var pl := GameState.get_player()
	return (rm != null and rm.call("tracked_id") != "") or (pl != null and not pl.visual.visible)


func _can_deliver() -> bool:
	if _busy() or _mail_delay > 0.0:
		return false
	if UI.is_panel_open() or _phase != "" or _voice.playing or _pending_clip != "" or not _ready_to_speak:
		return false
	# headless test runs: letters only when a test asks (Engine meta "story_auto"), so they never pop over other tests
	if DisplayServer.get_name() == "headless" and not Engine.has_meta("story_auto"):
		return false
	var tut := get_tree().get_first_node_in_group("tutorial")
	if tut == null or not get_parent().loaded:
		return false
	if tut != null and tut.has_method("is_active") and bool(tut.call("is_active")):
		return false
	return GameState.get_player() != null


func _start_delivery() -> void:
	var pl := GameState.get_player()
	if pl == null:
		return
	_letter_n = int((_st["pending"] as Array)[0])
	_phase = "in"
	_phase_t = 0.0
	_from = pl.global_position + Vector3(9.0, 11.0, -7.0)
	var r := _bird["root"] as Node3D
	r.global_position = _from
	r.visible = true
	Sfx.play("whistle")
	UI.toast_icon("heart", str(SD.PIRPIR_LINES[_letter_n % SD.PIRPIR_LINES.size()]), Color(0.85, 0.95, 1.0))


## Big picture card with ≤ 2 short sentences. Marks the letter read.
func show_letter(n: int) -> void:
	var L := SD.letter(n)
	if L.is_empty():
		return
	while (_st["pending"] as Array).has(n):
		(_st["pending"] as Array).erase(n)
	if not (_st["letters"] as Array).has(n):
		(_st["letters"] as Array).append(n)
	_save()
	var opts := [{"id": "ok", "text": "Tamam", "icon": "check", "color": UI.COL_GREEN}]
	if str(L.get("pic", "")) == "map":
		opts.push_front({"id": "map", "text": "Harita", "icon": "star", "color": UI.COL_BLUE})
	UI.open_dialog(str(L["title"]), str(L["text"]), opts, Callable(self, "_on_letter_dialog"), _letter_picture(L), str(L["icon"]))
	_say("letter%d" % n)
	GameState.emit_event("letter_read", {"n": n})


func _on_letter_dialog(id: String) -> void:
	if id == "map":
		open_map_panel.call_deferred()


func _letter_picture(L: Dictionary) -> Control:
	var pic := str(L.get("pic", ""))
	if pic == "map":
		var mv := MapView.new()
		mv.custom_minimum_size = Vector2(420, 230)
		mv.setup(_st["pieces"], _st["lights"])
		return mv
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 18)
	hb.add_child(UI.make_icon("gift", 96))
	hb.add_child(UI.make_icon(str(L.get("icon", "star")), 120))
	hb.add_child(UI.make_icon("heart", 96))
	return hb


# ================================================================ map board + panel
func _build_board() -> void:
	var p := SD.BOARD_POS
	_board = SignBuilder.make_post_sign("Harita", 1.9, 0.62, 1.25, {"icon": "star", "icon_bg": Color(0.3, 0.55, 0.9)})
	_board.name = "MapBoard"
	_board.position = Vector3(p.x, GameState.ground_y(p.x, p.y), p.y)
	_board.rotation.y = 0.0    # same side as the mailbox sign
	add_child(_board)
	var ia := Interactable.new()
	ia.prompt = "Haritaya bak"
	ia.radius = 1.6
	ia.position = Vector3(0, 1.0, 0)
	ia.interacted.connect(func(_pl: Node) -> void: open_map_panel())
	_board.add_child(ia)


func open_map_panel() -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	var mv := MapView.new()
	mv.custom_minimum_size = Vector2(640, 340)
	mv.setup(_st["pieces"], _st["lights"])
	vb.add_child(mv)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	row.add_child(UI.make_chip("star", "%d / 3" % (_st["pieces"] as Array).size(), UI.COL_ORANGE, 26, 36.0))
	var lit := 0
	for k in (_st["lights"] as Dictionary):
		if bool(_st["lights"][k]):
			lit += 1
	row.add_child(UI.make_chip("trophy", "Fener %d / 3" % lit, UI.COL_BLUE, 26, 36.0))
	vb.add_child(row)
	var read: Array = (_st["letters"] as Array).duplicate()
	read.append_array(_st["pending"])
	read.sort()
	if not read.is_empty():
		var lr := HFlowContainer.new()
		lr.add_theme_constant_override("h_separation", 10)
		for n in read:
			var L := SD.letter(int(n))
			if L.is_empty():
				continue
			var unread: bool = _st["pending"].has(n)
			var b := UI.make_button(("Yeni %d" if unread else "Mektup %d") % int(n), UI.COL_ORANGE if unread else UI.COL_BLUE, Vector2(190, 60))
			UI.set_button_icon(b, str(L["icon"]), 44.0)
			var nn := int(n)
			b.pressed.connect(func() -> void:
				UI.close_panels()
				show_letter.call_deferred(nn))
			lr.add_child(b)
		vb.add_child(lr)
	UI.open_custom("Deniz Nine'nin Haritası", vb, "star")


# ================================================================ frame
func _process(delta: float) -> void:
	_t += delta
	_mail_delay = maxf(0, _mail_delay - delta)
	_speak_next()
	_escort = maxf(0.0, _escort - delta)
	_hint_cooldown = maxf(0.0, _hint_cooldown - delta)
	if not (_bird.is_empty()):
		_tick_bird(delta)
	_poll += delta
	if _poll < POLL:
		return
	_poll = 0.0
	_check_places()
	if _phase == "" and not (_st["pending"] as Array).is_empty() and _can_deliver():
		# On Kartopu, keep the player moving. All letters remain accessible from the map.
		if map_id == "winter" or _st["pending"][0] in [5, 6]:
			if not bool(_st.get("winter_notice", false)):
				_st["winter_notice"] = true
				_save()
				UI.toast_icon("star", "Yeni mektubun Görevler → Harita bölümünde.", Color.WHITE)
			return
		_start_delivery()


func _tick_bird(delta: float) -> void:
	var r := _bird["root"] as Node3D
	if _phase == "":
		_guide_flight(r, delta)
		return
	_phase_t += delta
	var pl := GameState.get_player()
	if pl == null:
		_phase = ""
		r.visible = false
		return
	var perch := pl.global_position + Vector3(0.9, 2.1, 0.3)
	match _phase:
		"in":
			var k := clampf(_phase_t / FLY_TIME, 0.0, 1.0)
			var e := 1.0 - pow(1.0 - k, 3.0)
			var pos := _from.lerp(perch, e) + Vector3(0, sin(k * PI) * 1.5, 0)
			_face(r, pos - r.global_position)
			r.global_position = pos
			Pirpir.flap(_bird, _t, 1.0)
			if k >= 1.0:
				_phase = "wait"
				_phase_t = 0.0
				if _busy() or not _st["pending"].has(_letter_n):
					_phase = "out"
					return
				if not UI.is_panel_open():
					_mail_delay = 90.0
					show_letter(_letter_n)
		"wait":
			r.global_position = perch + Vector3(0, sin(_t * 2.0) * 0.05, 0)
			Pirpir.flap(_bird, _t, 0.25)
			if _phase_t > 0.6 and not UI.is_panel_open():
				if not _busy() and (_st["pending"] as Array).has(_letter_n):
					_mail_delay = 90.0
					show_letter(_letter_n)
					return
				_phase = "out"
				_phase_t = 0.0
				_from = r.global_position
		"out":
			var k2 := clampf(_phase_t / FLY_TIME, 0.0, 1.0)
			var tgt := _from + Vector3(-10.0, 12.0, 8.0)
			var pos2 := _from.lerp(tgt, k2 * k2)
			_face(r, pos2 - r.global_position)
			r.global_position = pos2
			Pirpir.flap(_bird, _t, 1.0)
			if k2 >= 1.0:
				_phase = ""
				r.visible = false


func _face(r: Node3D, dir: Vector3) -> void:
	var d := Vector2(dir.x, dir.z)
	if d.length() > 0.001:
		r.rotation.y = atan2(-d.x, -d.y)


## reach {place}: fired when the player walks into a story place (HIKAYE 3.7 / 4.6).
func _check_places() -> void:
	var places: Dictionary = SD.PLACES.get(map_id, {})
	if places.is_empty():
		return
	var pl := GameState.get_player()
	if pl == null:
		return
	var pp := Vector2(pl.global_position.x, pl.global_position.z)
	for id in places:
		var c: Vector2 = places[id][0]
		var inside := pp.distance_to(c) <= float(places[id][1])
		if inside and not bool(_inside.get(id, false)):
			GameState.emit_event("reach", {"place": str(id)})
		_inside[id] = inside

# A companion stays beside the child, then scouts a few steps ahead when they pause.
func _guide_flight(r: Node3D, delta: float) -> void:
	var pl := GameState.get_player()
	if pl == null or not _ready_to_speak:
		r.hide()
		return
	var tut := get_tree().get_first_node_in_group("tutorial")
	var teaching: bool = tut != null and tut.call("is_active")
	var g := get_tree().get_first_node_in_group("guide")
	var guiding: bool = g != null and g.call("is_on") and g.call("has_target")
	var pos := pl.global_position
	if pos.distance_to(_last_pos) > 0.6:
		_hint_given = false
	if UI.is_panel_open() or not guiding or pos.distance_to(_last_pos) > 0.6:
		_stationary = 0.0
		_last_pos = pos
	else:
		_stationary += delta
	var aim: Vector3 = g.call("get_target_pos") - pos if guiding else Vector3.ZERO
	aim.y = 0.0
	if _stationary > 22.0 and not _hint_given and not _busy() and _pending_clip == "" and _hint_cooldown <= 0 and not _voice.playing and aim.length() > 5.0:
		_hint_given = true
		_hint_cooldown = 120.0
		_escort = 5.0
		_last_clip = "hint"
		_say("hint")
	if teaching and _last_clip == "hello" and not _voice.playing and _pending_clip == "" and tut.call("current_step_id") == "walk":
		_say("walk")
	_perched = not teaching and _stationary > 5.0 and _stationary < 17.0 and _escort <= 0.0 and not UI.is_panel_open() and not _busy()
	if _perched:
		var rest := pos + Vector3(1.15, 0, -0.5)
		rest.y = GameState.ground_y(rest.x, rest.z) + 0.36
		r.global_position = rest
		r.show()
		_face(r, pos - rest)
		r.rotation.y += sin(_t * 2.0) * 0.28
		Pirpir.flap(_bird, _t, 0.09)
		return
	if not teaching and _escort <= 0.0:
		r.hide()
		return
	var offset := Vector3(1.3, 1.9, 0.2)
	if guiding and aim.length() > 3.0 and (teaching or _last_clip == "hint"):
		offset = aim.normalized() * minf(3.4, aim.length() * 0.55) + Vector3.UP * 1.65
	var target := pos + offset + Vector3.UP * (sin(_t * 3.4) * 0.18)
	if not r.visible or r.global_position.distance_to(target) > 14:
		r.global_position = target + Vector3(2, 2, 0)
	r.show()
	_face(r, target - r.global_position)
	r.global_position = r.global_position.lerp(target, 1.0 - exp(-5.0 * delta))
	Pirpir.flap(_bird, _t, 0.8)


func _unhandled_input(event: InputEvent) -> void:
	if not _perched or _phase != "" or UI.is_panel_open():
		return
	if not ((event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)):
		return
	var cam := get_viewport().get_camera_3d()
	var bird: Node3D = _bird["root"]
	if cam == null or cam.is_position_behind(bird.global_position) or cam.unproject_position(bird.global_position).distance_to(event.position) > 60:
		return
	var quests := get_tree().get_first_node_in_group("quest_manager")
	if quests != null:
		var task: Dictionary = quests.call("get_tracker")
		UI.toast_icon("star", str(task.get("desc", "")) if not task.get("done", false) else "Adaları birlikte keşfedelim!", Color.WHITE)
		_hint_given = true
		_say("hint")
		get_viewport().set_input_as_handled()
