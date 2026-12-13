extends Node
## First-launch tutorial (new save only). 5 icon-first steps:
##   1 walk a few metres  2 talk to a villager  3 plant a seed  4 water it  5 celebration.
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
var _advancing: bool = false
var _near_target: bool = false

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
	steps = [
		{"id": "walk", "icon": "tap", "keys": "" if touch else "wasd", "demo": "joystick",
			"text": "Yürümek için joystick'i sürükle!" if touch else "Yürümek için W A S D tuşlarına bas!"},
		{"id": "talk", "icon": "heart", "keys": "" if touch else "e", "demo": "interact",
			"text": "Köylüye git ve Etkileşim düğmesine dokun!" if touch else "Köylüye git ve E tuşuna bas!"},
		{"id": "plant", "icon": "seed_bag", "keys": "", "demo": "",
			"text": "Tarlaya git ve bir tohum ek!"},
		{"id": "water", "icon": "water", "keys": "", "demo": "",
			"text": "Şimdi ekinine su ver!"},
		{"id": "done", "icon": "star", "keys": "", "demo": "",
			"text": "Harika! Şimdi kendi dünyanı keşfet!"},
	]
	if should_auto_skip() or GameState.get_flag(FLAG):
		return
	# a veteran save (progress made before the tutorial existed) never sees it: count it as done
	if GameState.has_progress():
		GameState.set_flag(FLAG, true)
		return
	GameState.game_event.connect(_on_event)
	get_tree().create_timer(1.2).timeout.connect(func() -> void:
		if not active and not GameState.get_flag(FLAG):
			start(int(GameState.get_data(STEP_KEY, 0)), false))


# ================================================================ public API
func is_active() -> bool:
	return active


func current_step_id() -> String:
	if step < 0 or step >= steps.size():
		return ""
	return str(steps[step]["id"])


## Begin (or resume) at `from_step`. force=true also clears the done flag (replay).
func start(from_step: int = 0, force: bool = false) -> void:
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
	_advancing = false
	_walked = 0.0
	_have_last = false
	_go(clampi(from_step, 0, 3))


func skip() -> void:
	if not active:
		return
	_finish(true)


# ================================================================ steps
func _go(i: int) -> void:
	step = i
	_advancing = false
	GameState.set_data(STEP_KEY, i)
	var s: Dictionary = steps[i]
	if s["id"] == "plant" and not _has_any_seed():
		GameState.add_item("seed_carrot", 2)
	_view.show_step(i, steps.size(), str(s["text"]), str(s["icon"]), str(s["keys"]), str(s["demo"]))
	_update_target()


func _has_any_seed() -> bool:
	for k in GameState.inventory.keys():
		if str(k).begins_with("seed_") and GameState.get_count(str(k)) > 0:
			return true
	return false


func _on_event(ev: String, _p: Dictionary) -> void:
	if not active or _advancing:
		return
	match current_step_id():
		"talk":
			if ev == "villager_talk":
				_complete_step()
		"plant":
			if ev == "plant":
				_complete_step()
		"water":
			if ev == "water":
				_complete_step()


func _complete_step() -> void:
	if _advancing:
		return
	_advancing = true
	get_tree().create_timer(0.7).timeout.connect(func() -> void:
		if not active:
			return
		if step + 1 >= steps.size() - 1:
			_celebrate()
		else:
			_go(step + 1))


func _celebrate() -> void:
	step = steps.size() - 1
	GameState.set_data(STEP_KEY, step)
	var s: Dictionary = steps[step]
	_view.show_step(step, steps.size(), str(s["text"]), str(s["icon"]), "", "")
	_clear_guide()
	UI.celebrate("Harika!", "Şimdi kendi dünyanı keşfet")
	get_tree().create_timer(4.0).timeout.connect(func() -> void:
		if active:
			_finish(false))


func _finish(skipped: bool) -> void:
	active = false
	_hide_notifier(false)
	_clear_guide()
	GameState.set_flag(FLAG, true)
	GameState.set_data(STEP_KEY, 0)
	GameState.save_game()
	if _view != null and is_instance_valid(_view):
		_view.queue_free()
	_view = null
	GameState.emit_event("tutorial_done", {"skipped": skipped})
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
		if _walked >= WALK_GOAL and not _advancing:
			_complete_step()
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
		"talk":
			var v := _nearest_villager(from)
			if v != null:
				return {"pos": v.global_position, "icon": "heart", "ok": true}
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
	if _view != null and current_step_id() == "talk":
		var pl := get_tree().get_first_node_in_group("player") as Node3D
		var near: bool = pl != null and bool(t["ok"]) and Vector2(pl.global_position.x - t["pos"].x, pl.global_position.z - t["pos"].z).length() < 7.0
		_view.set("demo_enabled", near)
	elif _view != null:
		_view.set("demo_enabled", true)


func _clear_guide() -> void:
	var g := get_tree().get_first_node_in_group("guide")
	if g != null and g.has_method("clear_override"):
		g.call("clear_override")


func _nearest_villager(from: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := INF
	for n in get_tree().get_nodes_in_group("villagers"):
		var v := n as Node3D
		if v == null or not v.is_inside_tree() or bool(v.get("inside")):
			continue
		if _has_request(v):
			continue
		var d := Vector2(v.global_position.x - from.x, v.global_position.z - from.z).length_squared()
		if d < bd:
			bd = d
			best = v
	return best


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


func _has_request(v: Node) -> bool:
	var rm := get_tree().get_first_node_in_group("request_manager")
	if rm == null or not rm.has_method("request_for"):
		return false
	var r: Variant = rm.call("request_for", str(v.get("vname")))
	return typeof(r) == TYPE_DICTIONARY and not (r as Dictionary).is_empty()


## Notifier cards (top left) are hidden while the tutorial bubble is up.
func _hide_notifier(on: bool) -> void:
	var st := Notifier.get_node_or_null("Gate/Stack") as Control
	if st != null:
		st.visible = not on
