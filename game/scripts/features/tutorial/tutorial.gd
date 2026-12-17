extends Node
## First-launch tutorial (new save only). 5 icon-first steps:
##   1 walk  2 plant  3 water  4 harvest  5 celebration.
## Each step shows a bubble (tutorial_view.gd) and points the guide (arrow/trail/beacon) at the target
## through guide.set_override(). A "Geç" button skips everything.
## Only for genuinely new players: GameState.has_progress() (coins changed, crops planted, house level...)
## counts as done. Persistence: GameState flag "tutorial_done" (+ data "tutorial_step" to resume after a reload).
## Group "tutorial". GameState event "tutorial_done{skipped}" when it ends (daily reward waits for it).
## Replay from anywhere (e.g. the settings panel):
##   const Tutorial := preload("res://scripts/features/tutorial/tutorial.gd")
##   Tutorial.restart()
## Skipping in tests: the tutorial does NOT start when MINIK_SKIP_TUTORIAL=1, nor when the game is run
## through `--script` (all headless test scripts) unless MINIK_TUTORIAL=1 forces it on (test_tutorial.gd).

const View := preload("res://scripts/features/tutorial/tutorial_view.gd")
const WaterCan := preload("res://scripts/features/farm/water_can.gd")

const WALK_GOAL := 6.0
const FLAG := "tutorial_done"
const STEP_KEY := "tutorial_step"

var active: bool = false
var step: int = -1

var _view: CanvasLayer
var _walked: float = 0.0
var _last_pos: Vector3 = Vector3.ZERO
var _have_last: bool = false
var _t_acc: float = 0.0
var _ripe := false
var _replay := false
var _pump := false
var _seed_hint := false

var steps: Array = []


static func restart() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var n := tree.get_first_node_in_group("tutorial")
	if n != null and n.has_method("start"):
		n.call("start", 0, true)


static func should_auto_skip() -> bool:
	if OS.get_environment("MINIK_TUTORIAL") == "1":
		return false
	if OS.get_environment("MINIK_SKIP_TUTORIAL") == "1":
		return true
	var args := OS.get_cmdline_args()
	return args.has("--script") or args.has("-s")


func _ready() -> void:
	add_to_group("tutorial")
	process_mode = Node.PROCESS_MODE_ALWAYS
	var touch := DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.get_environment("MINIK_TOUCH") == "1"
	var key := "" if touch else "e"
	steps = [
		{"id":"walk", "icon":"tap", "keys":"" if touch else "wasd", "demo":"joystick",
			"text":"Parmağını kaydır, yürüyelim!" if touch else "W A S D ile yürüyelim!"},
		{"id":"plant", "icon":"carrot", "keys":key, "demo":"interact", "text":"Sarı yolu izle. Havuç ekelim!"},
		{"id":"water", "icon":"watering_can", "keys":key, "demo":"interact", "text":"Havuca su verelim!"},
		{"id":"harvest", "icon":"sprout", "keys":"", "demo":"", "text":"Havucumuz büyüyor…"},
		{"id":"done", "icon":"star", "keys":"", "demo":"", "text":"İlk hasadın hazır!"},
	]
	if should_auto_skip() or GameState.get_flag(FLAG):
		return
	# a veteran save (progress made before the tutorial existed) never sees it: count it as done
	if GameState.has_progress():
		GameState.set_flag(FLAG, true)
		return
	GameState.game_event.connect(_on_event)
	if GameState.get_data("current_map", "island") == "island":
		start(int(GameState.get_data(STEP_KEY, 0)), false)


# ================================================================ public API
func is_active() -> bool:
	return active


func current_step_id() -> String:
	if step < 0 or step >= steps.size():
		return ""
	return str(steps[step]["id"])


## Begin (or resume) at `from_step`. force=true also clears the done flag (replay).
func start(from_step: int = 0, force: bool = false) -> void:
	if GameState.get_data("current_map", "island") != "island":
		UI.toast("Tarlayı birlikte gezmek için Ana Ada’ya dön.")
		return
	_replay = force
	if force:
		GameState.set_flag(FLAG, false)
	elif GameState.get_flag(FLAG):
		return
	if not GameState.game_event.is_connected(_on_event):
		GameState.game_event.connect(_on_event)
	if _view == null or not is_instance_valid(_view):
		_view = View.new()
		add_child(_view)
		_view.skip_pressed.connect(skip)
	active = true
	_hide_notifier(true)
	_walked = 0.0
	_have_last = false
	if from_step == 4:
		_finish(false)
		return
	var i := clampi(from_step, 0, 3)
	if i > 0:
		if _nearest_plot(["ripe", "growing"], Vector3.ZERO) != null:
			i = 3
		elif _nearest_plot(["dry", "needs_water"], Vector3.ZERO) != null:
			i = 2
		else:
			i = 1
	_go(i)


func skip() -> void:
	if not active:
		return
	_finish(true)


# ================================================================ steps
func _go(i: int) -> void:
	step = i
	GameState.set_data(STEP_KEY, i)
	var s: Dictionary = steps[i]
	if i == 1 and GameState.get_count("seed_carrot") == 0 and not GameState.get_flag("lesson_seeds"):
		GameState.add_item("seed_carrot", 2)
		GameState.set_flag("lesson_seeds", true)
	_ripe = false
	_focus(i)
	if i == 2:
		get_tree().call_group("play_hud", "teach_water")
	_view.show_step(i, steps.size(), str(s["text"]), str(s["icon"]), str(s["keys"]), str(s["demo"]))
	_update_target()
	GameState.emit_event("lesson_step", {"clip": ["hello", "plant", "water", "grow", "win"][i]})


func _focus(i: int) -> void:
	get_tree().call_group("play_hud", "focus_lesson", i >= 0)
	var controls := get_tree().get_first_node_in_group("touch_controls")
	if controls == null:
		return
	controls.get("hint_label").visible = i < 0 and not controls.get("is_touch")
	controls.get("interact_button").visible = i != 0
	for button in ["jump_button", "run_button"]:
		controls.get(button).visible = i != 0 and controls.get("joystick").visible


func _on_event(ev: String, _p: Dictionary) -> void:
	if not active:
		return
	if ev == "plant" and step <= 1:
		_go(2)
	elif ev == "water" and step == 2:
		_go(3)
	elif ev == "harvest" and step == 3:
		_go(4)
		_clear_guide()
		get_tree().create_timer(3.6).timeout.connect(_end_celebration)


func _end_celebration() -> void:
	if active and step == 4:
		_finish(false)


func _finish(skipped: bool) -> void:
	active = false
	step = -1
	_focus(-1)
	_hide_notifier(false)
	_clear_guide()
	GameState.set_flag(FLAG, true)
	GameState.set_data(STEP_KEY, 0)
	if _view != null and is_instance_valid(_view):
		_view.queue_free()
	_view = null
	GameState.emit_event("tutorial_done", {"skipped": skipped, "replay": _replay})
	if not skipped:
		get_tree().call_group("play_hud", "teach_menu")
	GameState.save_game()
	var g := get_tree().get_first_node_in_group("guide")
	if g != null and g.has_method("refresh_now"):
		g.call("refresh_now")


# ================================================================ per frame
func _process(delta: float) -> void:
	if not active:
		return
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null:
		return
	if current_step_id() == "walk":
		if _have_last:
			var d := Vector2(pl.global_position.x - _last_pos.x, pl.global_position.z - _last_pos.z).length()
			if d < 3.0:     # ignore teleports
				_walked += d
		_last_pos = pl.global_position
		_have_last = true
		if _walked >= WALK_GOAL and step == 0:
			_go(1)
	_t_acc += delta
	if _t_acc >= 0.25:
		_t_acc = 0.0
		_update_target()


func get_walked() -> float:
	return _walked


## Where the guide / interact hint should point for the current step.
func get_target() -> Dictionary:
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	var from := pl.global_position if pl != null else Vector3.ZERO
	match current_step_id():
		"harvest":
			var crop := _nearest_plot(["ripe"], from)
			if crop == null:
				crop = _nearest_plot(["growing"], from)
			if crop != null:
				return {"pos": crop.global_position, "icon": "carrot", "ok": true}
		"plant":
			var p := _nearest_plot(["empty"], from)
			if p != null:
				return {"pos": p.global_position, "icon": "sprout", "ok": true}
		"water":
			if WaterCan.is_empty():   # (the can starts full; just in case) never strand the child: point at the pump
				var src := WaterCan.nearest_source(get_tree(), from)
				if src != null:
					return {"pos": src.global_position, "icon": "water", "ok": true}
			var p2 := _nearest_plot(["dry", "needs_water"], from)
			if p2 == null:
				p2 = _nearest_plot(["growing", "empty"], from)
			if p2 != null:
				return {"pos": p2.global_position, "icon": "water", "ok": true}
	return {"pos": from, "icon": "quest", "ok": false}


func _update_target() -> void:
	var g := get_tree().get_first_node_in_group("guide")
	if g == null or not g.has_method("set_override"):
		return
	var t := get_target()
	g.call("set_override", t["pos"], str(t["icon"]), bool(t["ok"]))
	if _view == null:
		return
	var pl := GameState.get_player()
	if pl == null:
		return
	if step == 2 and _pump != WaterCan.is_empty():
		_pump = WaterCan.is_empty()
		_view.show_step(step, steps.size(), "Çeşmeden su dolduralım!" if _pump else "Havuca su verelim!", "water", steps[2]["keys"], "interact")
		GameState.emit_event("lesson_step", {"clip": "pump" if _pump else "water"})
	if step == 3 and not _ripe:
		if _nearest_plot(["ripe"], pl.global_position) != null:
			_ripe = true
			_view.show_step(step, steps.size(), "Havucu toplayalım!", "carrot", steps[2]["keys"], "interact")
			GameState.emit_event("lesson_step", {"clip": "ripe"})
		elif not t["ok"]:
			_go(2 if _nearest_plot(["dry", "needs_water"], pl.global_position) != null else 1)
			return
	var near: bool = t["ok"] and pl.global_position.distance_to(t["pos"]) < 2.8
	if step == 1 and near and not _seed_hint and GameState.get_count("seed_carrot") > 0:
		_seed_hint = true
		GameState.emit_event("lesson_step", {"clip": "seed"})
	_view.set("demo_enabled", step == 0 or near)


func _clear_guide() -> void:
	var g := get_tree().get_first_node_in_group("guide")
	if g != null and g.has_method("clear_override"):
		g.call("clear_override")


func _nearest_plot(states: Array, from: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := INF
	for n in get_tree().get_nodes_in_group("farm_plot"):
		var p := n as Node3D
		if p == null or not p.is_inside_tree() or not p.has_method("get_state"):
			continue
		if not states.has(str(p.call("get_state"))):
			continue
		var d := Vector2(p.global_position.x - from.x, p.global_position.z - from.z).length_squared()
		if d < bd:
			bd = d
			best = p
	return best


## Notifier cards (top left) are hidden while the tutorial bubble is up.
func _hide_notifier(on: bool) -> void:
	var st := Notifier.get_node_or_null("Gate/Stack") as Control
	if st != null:
		st.visible = not on
