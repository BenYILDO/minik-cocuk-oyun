extends CharacterBody3D
## One villager: routine state machine + waypoint navigation + procedural animation.
## Public: vname, activity, inside, home, steps, step_i, first_goal_reached, travelled, talk(player),
##         is_visible_on_map() ... The manager (villagers.gd) owns the nav graph and spawns these.

const Model := preload("res://scripts/features/villagers/villager_model.gd")
const VData := preload("res://scripts/features/villagers/villager_data.gd")
const HIP_Y := 0.38
const FAR_DIST_SQ := 3600.0           # 60 m
const FAR_TICK := 0.25
const TAG_DIST := 8.0
const BUBBLE_TIME := 4.5

enum Phase { NONE, PATH, SPOT, DO, DOOR_WALK, ENTERING, INSIDE, EXITING }

var vname: String = ""
var role: String = ""
var home: int = 0
var move_speed: float = 1.6
var body_scale: float = 1.0
var stoop: float = 0.0
var steps: Array = []
var step_i: int = -1
var activity: String = "idle"
var inside: bool = false
var first_goal_reached: bool = false
var first_goal_time: float = -1.0
var travelled: float = 0.0
var steps_done: int = 0
var has_basket: bool = false
var cur_node: int = -1
var line_i: int = 0
var data: Dictionary = {}
var mgr: Node = null
var seated: bool = false
## True while a mini game (tag) moves this villager from outside; the routine is paused.
var external_control: bool = false

var _phase: int = Phase.NONE
var _path: PackedVector3Array = PackedVector3Array()
var _path_i: int = 0
var _goal_node: int = -1
var _spot: Vector2 = Vector2.ZERO
var _has_spot: bool = false
var _do_yaw: float = 0.0
var _do_action: String = ""
var _do_t: float = 0.0
var _do_d: float = 10.0
var _inside_t: float = 0.0
var _enter_k: float = 0.0
var _door_pos: Vector2 = Vector2.ZERO
var _door_fwd: Vector2 = Vector2.ZERO
var _act: String = "idle"
var _cur_speed: float = 0.0
var _wait_t: float = 0.0
var _talk_t: float = 0.0
var _wave_t: float = 0.0
var _bubble_t: float = 0.0
var _acc: float = 0.0
var _far: bool = false
var _sold: bool = false
var _tag_t: float = 0.0
var _stuck_t: float = 0.0
var _time: float = 0.0
var _phase_anim: float = 0.0
var _sit_off: float = 0.0
var _seat_pos: Vector2 = Vector2.ZERO
var _sit_fwd: Vector2 = Vector2.ZERO

var visual: Node3D
var _parts: Dictionary = {}
var _tag: Label3D
var _bubble: Label3D
var _ia: Interactable
var _blink_timer: float = 3.0
var _blink_t: float = 0.0
# animation smoothing state
var _a_l: float = 0.0
var _a_r: float = 0.0
var _z_l: float = 0.08
var _z_r: float = 0.08
var _l_l: float = 0.0
var _l_r: float = 0.0
var _lean: float = 0.0
var _bob: float = 0.0
var _hip: float = 0.0
var _h_x: float = 0.0
var _h_y: float = 0.0
var _twist: float = 0.0
var _tool_x: float = 0.0


func setup(manager: Node, def: Dictionary, idx: int) -> void:
	mgr = manager
	vname = def["name"]
	role = def["role"]
	home = def["house"]
	move_speed = def["speed"]
	body_scale = def["scale"]
	stoop = float(def.get("stoop", 0.0))
	steps = def["steps"]
	data = def
	name = vname.replace(" ", "_")
	add_to_group("villagers")
	collision_layer = 32          # layer 6
	collision_mask = 1 | 4        # layers 1 and 3
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28 * maxf(body_scale, 0.8)
	cap.height = 1.3 * body_scale
	cs.shape = cap
	cs.position = Vector3(0, cap.height * 0.5, 0)
	add_child(cs)
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	_parts = Model.build(visual, def["spec"])
	visual.scale = Vector3.ONE * body_scale
	(_parts["cane"] as Node3D).visible = str(def.get("tool", "")) == "cane"
	var top := 1.38 * body_scale + (0.14 if def["spec"].has("hat") else 0.0) + (0.12 if def["spec"].get("kid", false) else 0.0)
	_tag = Label3D.new()
	_tag.text = vname
	_tag.font_size = 48
	_tag.pixel_size = 0.0045
	_tag.outline_size = 14
	_tag.outline_modulate = Color(0.12, 0.1, 0.25, 0.9)
	_tag.modulate = Color(1, 1, 1)
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.position = Vector3(0, top + 0.25, 0)
	_tag.visible = false
	_tag.render_priority = 5
	add_child(_tag)
	_bubble = Label3D.new()
	_bubble.font_size = 44
	_bubble.pixel_size = 0.005
	_bubble.width = 560.0
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.outline_size = 22
	_bubble.outline_modulate = Color(1, 1, 1, 0.97)
	_bubble.modulate = Color(0.15, 0.12, 0.35)
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.no_depth_test = true
	_bubble.render_priority = 6
	_bubble.position = Vector3(0, top + 0.75, 0)
	_bubble.visible = false
	add_child(_bubble)
	_ia = Interactable.new()
	_ia.prompt = "%s ile konuş" % vname
	_ia.radius = 1.5
	_ia.position = Vector3(0, 0.9, 0)
	_ia.interacted.connect(_on_interact)
	add_child(_ia)
	_time = float(idx) * 1.7
	_blink_timer = 1.0 + float(idx) * 0.4


# ------------------------------------------------------------------ routine
func start_routine(start_pos_node: String) -> void:
	cur_node = mgr.node_id(start_pos_node)
	var p: Vector2 = mgr.node_pos(start_pos_node)
	_place(p)
	step_i = -1
	_next_step()


func _place(p: Vector2) -> void:
	global_position = Vector3(p.x, mgr.ground(p.x, p.y), p.y)


func _next_step() -> void:
	steps_done += 1
	step_i = (step_i + 1) % steps.size()
	_begin_step()


func _begin_step() -> void:
	var st: Dictionary = steps[step_i]
	var t: String = st["t"]
	_has_spot = false
	_sold = false
	_do_t = 0.0
	match t:
		"basket":
			has_basket = bool(st["on"])
			_next_step()
		"go":
			_start_path(str(st["n"]))
			_do_action = ""
			_do_d = 0.0
		"do":
			_do_action = str(st["a"])
			_do_d = float(st["d"])
			_do_yaw = float(st.get("yaw", 0.0))
			var nname := str(st["n"])
			if _do_action == "sit":
				var b: Dictionary = mgr.bench_info(int(nname.substr(5)))
				_seat_pos = b["pos"]
				_sit_fwd = b["fwd"]
				_spot = _seat_pos - _sit_fwd * 0.05
				_has_spot = true
				_do_yaw = atan2(_sit_fwd.x, _sit_fwd.y)
			elif st.has("s"):
				_spot = st["s"]
				_has_spot = true
			_start_path(nname)
		"home":
			_do_action = "home"
			_do_d = float(st["d"])
			_door_fwd = mgr.house_fwd(home)
			_door_pos = mgr.house_pos(home) + _door_fwd * 3.65
			_spot = _door_pos
			_has_spot = true
			_start_path("door%d" % home)


func _start_path(node_name: String) -> void:
	_goal_node = mgr.node_id(node_name)
	_path = mgr.route(cur_node, _goal_node)
	_path_i = 0
	_phase = Phase.PATH
	_act = "walking"


func _arrive_node() -> void:
	cur_node = _goal_node
	if _has_spot:
		_phase = Phase.SPOT
		return
	_finish_goal()


func _finish_goal() -> void:
	if not first_goal_reached:
		first_goal_reached = true
		first_goal_time = mgr.sim_time
	if _do_action == "" or _do_d <= 0.0:
		_next_step()
		return
	_phase = Phase.DO
	_do_t = 0.0
	match _do_action:
		"farm": _act = "farming"
		"water": _act = "watering"
		"sell": _act = "selling"
		"sit":
			_act = "sitting"
			seated = true
		"play": _act = "playing"
		"gaze": _act = "gazing"
		"talk": _act = "chatting"
		"home":
			_start_enter()
			return
		_: _act = "idle"


func _start_enter() -> void:
	_phase = Phase.ENTERING
	_enter_k = 0.0
	_act = "entering"


func _end_do() -> void:
	if seated:
		seated = false
	_next_step()


# ------------------------------------------------------------------ simulation tick
var _thanked := false


func _physics_process(delta: float) -> void:
	_time += delta
	var pl: Node3D = mgr.player
	var d2 := INF
	if pl != null and is_instance_valid(pl):
		d2 = Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z).length_squared()
	if not _thanked and not inside and d2 < 12.25 and has_meta("thanks_line") and _bubble_t <= 0 and not UI.is_panel_open():
		_thanked = true
		cheer()
		_bubble.text = str(get_meta("thanks_line"))
		_bubble.visible = true
		_bubble_t = BUBBLE_TIME
	_far = d2 > Quality.villager_far * Quality.villager_far
	var dt := delta
	if _far:
		_acc += delta
		if _acc < FAR_TICK:
			return
		dt = _acc
		_acc = 0.0
	if _tag != null:
		_tag_t -= dt
		if _tag_t <= 0.0:
			_tag_t = 0.25
			_tag.visible = (d2 < TAG_DIST * TAG_DIST) and not inside and _bubble_t <= 0.0
	if _bubble_t > 0.0:
		_bubble_t -= dt
		if _bubble_t <= 0.0:
			_bubble.visible = false
	if _wave_t > 0.0:
		_wave_t -= dt
	if external_control:
		activity = "playing"
		return
	if _talk_t > 0.0:
		_talk_t -= dt
		activity = "talking"
		if pl != null and not seated:
			_face(Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z), dt, 8.0)
		_cur_speed = 0.0
		return
	_sim(dt, pl)
	activity = _act


func _sim(dt: float, pl: Node3D) -> void:
	match _phase:
		Phase.PATH:
			if _path_i >= _path.size():
				_arrive_node()
				return
			var tp := _path[_path_i]
			var last := _path_i == _path.size() - 1
			var rem := _walk_to(Vector2(tp.x, tp.z), dt, pl, 0.18 if last else 0.45)
			if rem < (0.12 if last else 0.45):
				_path_i += 1
				if _path_i >= _path.size():
					_arrive_node()
		Phase.SPOT:
			var rem2 := _walk_to(_spot, dt, pl, 0.1)
			if rem2 < 0.1:
				_finish_goal()
		Phase.DO:
			_cur_speed = move_toward(_cur_speed, 0.0, 8.0 * dt)
			_do_t += dt
			var yaw_t := _do_yaw
			if _do_action == "play":
				yaw_t = _do_yaw + sin(_time * 0.6) * 1.6
			visual.rotation.y = lerp_angle(visual.rotation.y, yaw_t, 1.0 - exp(-6.0 * dt))
			if _do_action == "sell" and not _sold and _do_t > 1.6:
				_sold = true
				mgr.sparkle(mgr.market_counter_pos())
				if role != "seller":
					has_basket = false
			if _do_action == "sell" and role == "seller" and fmod(_do_t, 13.0) < dt:
				mgr.sparkle(mgr.market_counter_pos())
			if _do_t >= _do_d:
				_end_do()
		Phase.ENTERING:
			_enter_k += dt / 1.6
			var k := clampf(_enter_k, 0.0, 1.0)
			# walk through the (swung open) door, shrink away
			var tgt: Vector2 = mgr.house_pos(home) + _door_fwd * lerpf(3.65, 2.55, clampf(k * 1.1, 0.0, 1.0))
			if k > 0.15:
				global_position = Vector3(tgt.x, mgr.ground(tgt.x, tgt.y), tgt.y)
			visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-_door_fwd.x, -_door_fwd.y), 1.0 - exp(-10.0 * dt))
			_cur_speed = move_speed * 0.6 * (1.0 if k > 0.15 else 0.0)
			var sc := body_scale * clampf(1.0 - maxf(k - 0.6, 0.0) / 0.4, 0.02, 1.0)
			visual.scale = Vector3.ONE * sc
			if _enter_k >= 1.0:
				_go_inside()
		Phase.INSIDE:
			_inside_t -= dt
			if _inside_t <= 0.0:
				_start_exit()
		Phase.EXITING:
			_enter_k += dt / 1.6
			var k2 := clampf(_enter_k, 0.0, 1.0)
			var tgt2: Vector2 = mgr.house_pos(home) + _door_fwd * lerpf(2.55, 3.8, k2)
			global_position = Vector3(tgt2.x, mgr.ground(tgt2.x, tgt2.y), tgt2.y)
			visual.rotation.y = lerp_angle(visual.rotation.y, atan2(_door_fwd.x, _door_fwd.y), 1.0 - exp(-10.0 * dt))
			_cur_speed = move_speed * 0.6
			visual.scale = Vector3.ONE * body_scale * clampf(k2 / 0.4, 0.02, 1.0)
			if _enter_k >= 0.9 and not _sold:
				_sold = true
				mgr.door_request(home, -1)
			if _enter_k >= 1.0:
				visual.scale = Vector3.ONE * body_scale
				cur_node = mgr.node_id("door%d" % home)
				_do_action = ""
				_sold = false
				_next_step()


func _go_inside() -> void:
	inside = true
	_phase = Phase.INSIDE
	_inside_t = _do_d
	_act = "inside"
	visible = false
	_ia.enabled = false
	_tag.visible = false
	mgr.door_request(home, -1)


func _start_exit() -> void:
	inside = false
	visible = true
	_ia.enabled = true
	_phase = Phase.EXITING
	_enter_k = 0.0
	_sold = false
	_act = "walking"
	has_basket = false
	mgr.door_request(home, 1)
	global_position = Vector3(_door_pos.x - _door_fwd.x * 1.1, mgr.ground(_door_pos.x, _door_pos.y), _door_pos.y - _door_fwd.y * 1.1)


## Walk straight toward a 2D target with player/villager avoidance. Returns the remaining distance.
func _walk_to(target: Vector2, dt: float, pl: Node3D, _tol: float) -> float:
	var p := global_position
	var to := Vector2(target.x - p.x, target.y - p.z)
	var dist := to.length()
	if dist < 0.001:
		_cur_speed = 0.0
		return 0.0
	var dir := to / dist
	# open the door when approaching it
	if _phase == Phase.SPOT and _do_action == "home":
		if not _sold and dist < 2.0:
			_sold = true
			mgr.door_request(home, 1)
	# wait for the player standing in the way
	var wait := false
	if pl != null and is_instance_valid(pl):
		var pv := Vector2(pl.global_position.x - p.x, pl.global_position.z - p.z)
		var pd := pv.length()
		if pd < 1.15 and pd > 0.001 and pv.dot(dir) > 0.55 * pd and dist > pd:
			wait = true
	if wait and _wait_t < 2.5:
		_wait_t += dt
		_cur_speed = move_toward(_cur_speed, 0.0, 10.0 * dt)
		_face(dir, dt, 6.0)
		return dist
	if not wait:
		_wait_t = maxf(0.0, _wait_t - dt * 2.0)
	var steer := dir
	if dist > 0.6:
		steer = (dir + mgr.repulsion(self, p) * 1.6).normalized()
	var spd := move_speed
	if has_basket:
		spd *= 0.9
	_cur_speed = move_toward(_cur_speed, spd, 5.0 * dt)
	var step := minf(_cur_speed * dt, dist)
	var np := Vector2(p.x, p.z) + steer * step
	global_position = Vector3(np.x, mgr.ground(np.x, np.y), np.y)
	travelled += step
	_face(steer, dt, 10.0)
	return (target - np).length()


func _face(dir: Vector2, dt: float, rate: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	visual.rotation.y = lerp_angle(visual.rotation.y, atan2(dir.x, dir.y), 1.0 - exp(-rate * dt))


## Leave external control (tag game): pick the routine up again from the current step.
func resume_routine() -> void:
	external_control = false
	visual.scale = Vector3.ONE * body_scale
	seated = false
	_begin_step()


## Happy little wave (activity progress feedback).
func cheer() -> void:
	_wave_t = 1.6


# ------------------------------------------------------------------ interaction
func _on_interact(player: Node) -> void:
	if inside:
		return
	talk(player)


func talk(player: Node) -> void:
	_talk_t = BUBBLE_TIME
	_wave_t = 1.4
	_bubble_t = BUBBLE_TIME
	var line := _next_line()
	_bubble.text = line
	_bubble.visible = true
	_tag.visible = false
	activity = "talking"
	if player is Node3D and not seated:
		var pp := (player as Node3D).global_position
		_face(Vector2(pp.x - global_position.x, pp.z - global_position.z), 1.0, 100.0)
	GameState.emit_event("villager_talk", {"name": vname})
	GameState.emit_event("talk", {"who": str(data.get("id", vname)), "name": vname})
	# story hook (Pırpır / letters): a villager may have a story line first
	var stn := get_tree().get_first_node_in_group("story")
	if stn != null and stn.has_method("on_villager_talk") and bool(stn.call("on_villager_talk", self)):
		_bubble.visible = false
		_bubble_t = 0.0
		return
	# villager requests (Köylü İstekleri) take over the conversation when this villager has one
	var rm := get_tree().get_first_node_in_group("request_manager")
	if rm != null and rm.has_method("on_villager_talk") and bool(rm.call("on_villager_talk", self, player)):
		_bubble.visible = false
		_bubble_t = 0.0
		return
	UI.toast("%s: %s" % [vname, line], Color(1.0, 0.92, 0.7))
	_maybe_gift()


func _next_line() -> String:
	var personal: Array = data.get("personal", [])
	var tips: Array = VData.tips_for(str(mgr.get("map_id")) if mgr != null and mgr.get("map_id") != null else "island")
	var act_lines: Array = VData.ACTIVITY.get(_act, VData.ACTIVITY["idle"])
	var seq := 6
	var i := line_i % seq
	line_i += 1
	match i:
		0: return VData.GREET[randi() % VData.GREET.size()] + " Ben " + vname + "."
		1: return act_lines[randi() % act_lines.size()]
		2: return tips[randi() % tips.size()]
		3: return personal[0] if personal.size() > 0 else tips[0]
		4: return tips[randi() % tips.size()]
		_: return personal[personal.size() - 1] if personal.size() > 0 else tips[1]


func _maybe_gift() -> void:
	var today := GameState.today_key()
	var vd: Dictionary = GameState.get_data("villagers", {})
	if str(vd.get(vname, "")) == today:
		return
	if randf() > mgr.gift_chance:
		return
	vd[vname] = today
	GameState.set_data("villagers", vd)
	if randf() < 0.65:
		var n := GameState.island_earn(randi_range(5, 15))
		GameState.add_coins(n, "villager_gift")
		UI.toast("%s sana %d altın hediye etti!" % [vname, n], Color(1.0, 0.85, 0.2))
	else:
		var crop: String = ["carrot", "tomato"][randi() % 2]
		GameState.add_item("seed_" + crop, 1)
		UI.toast("%s sana bir %s tohumu verdi!" % [vname, "havuç" if crop == "carrot" else "domates"], Color(0.6, 0.9, 0.5))


# ------------------------------------------------------------------ animation
func _process(delta: float) -> void:
	if inside or _far:
		return
	_animate(delta)


func _pose() -> String:
	if _wave_t > 0.0:
		return "wave"
	if _talk_t > 0.0:
		return "talk"
	if _cur_speed > 0.3:
		return "walk"
	if _phase == Phase.DO:
		match _do_action:
			"farm":
				if _do_t / maxf(_do_d, 0.1) > 0.72:
					return "pick"
				return "hoe"
			"water":
				if _do_t / maxf(_do_d, 0.1) > 0.72:
					return "pick"
				return "water"
			"sell": return "sell"
			"sit": return "sit"
			"play": return "play"
			"gaze": return "gaze"
			"talk": return "talk"
	return "idle"


func _animate(delta: float) -> void:
	var pose := _pose()
	var s := body_scale
	if _cur_speed > 0.3:
		_phase_anim += delta * _cur_speed * 5.2 / maxf(s, 0.6)
	var t_al := 0.0
	var t_ar := 0.0
	var t_zl := 0.08
	var t_zr := 0.08
	var t_ll := 0.0
	var t_lr := 0.0
	var t_lean := 0.0
	var t_bob := 0.0
	var t_hip := 0.0
	var t_hx := 0.0
	var t_hy := 0.0
	var t_tw := 0.0
	var t_tool := 0.0
	var hoe_vis := false
	var can_vis := false
	var tm := _time
	match pose:
		"idle":
			var br := sin(tm * 2.0)
			t_al = br * 0.05
			t_ar = br * 0.05
			t_lean = stoop * 0.6
			t_hy = sin(tm * 0.5) * 0.25
		"walk":
			var amp := clampf(_cur_speed / 1.6, 0.5, 1.4) * 0.55
			var sw := sin(_phase_anim) * amp
			t_al = sw
			t_ar = -sw
			t_ll = -sw
			t_lr = sw
			t_lean = 0.05 + stoop
			t_bob = absf(sin(_phase_anim)) * 0.03 * s
			if _cur_speed > 1.9:
				t_lean += 0.08
				t_bob *= 1.6
		"hoe":
			var w := sin(tm * 2.6)
			var up := maxf(w, 0.0)
			t_lean = 0.62 - 0.12 * up
			t_al = -1.55 - 1.15 * up
			t_ar = t_al
			t_zl = 0.14
			t_zr = 0.14
			t_ll = -0.25
			t_lr = 0.3
			t_hx = -0.5
			t_hy = 0.0
			hoe_vis = true
		"water":
			var w2 := sin(tm * 1.4)
			t_lean = 0.3
			t_ar = -1.35
			t_al = -0.25
			t_zr = 0.05
			t_tw = w2 * 0.35
			t_tool = maxf(w2, 0.0) * 0.8 + 0.1
			t_ll = -0.1
			t_lr = 0.12
			t_hx = -0.25
			can_vis = true
		"pick":
			var w3 := sin(tm * 3.0)
			t_lean = 1.0
			t_al = -1.2 + w3 * 0.35
			t_ar = -1.2 - w3 * 0.35
			t_ll = -0.45
			t_lr = 0.4
			t_hip = -0.1 * s
			t_hx = -0.8
		"sell":
			t_lean = 0.04
			t_ar = -0.95 + sin(tm * 2.4) * 0.4
			t_al = -0.35 + sin(tm * 1.7 + 1.0) * 0.2
			t_zr = 0.2
			t_hy = sin(tm * 0.9) * 0.35
			t_hx = sin(tm * 2.0) * 0.06
		"sit":
			t_hip = 0.59 - HIP_Y * s
			t_ll = -1.5
			t_lr = -1.5
			t_al = -0.55
			t_ar = -0.55
			t_lean = -0.04
			t_hy = sin(tm * 0.4) * 0.5
			t_hx = 0.05
		"play":
			var pt := tm * 6.0
			t_bob = absf(sin(pt)) * 0.18
			t_al = -2.5 + sin(pt) * 0.5
			t_ar = -2.5 - sin(pt) * 0.5
			t_zl = 0.35
			t_zr = 0.35
			t_ll = sin(pt) * 0.4
			t_lr = -sin(pt) * 0.4
			t_hx = -0.1
		"gaze":
			t_ar = -2.35
			t_zr = 0.0
			t_al = 0.05
			t_lean = stoop
			t_hx = -0.3
			t_hy = sin(tm * 0.5) * 0.2
		"talk":
			t_lean = stoop * 0.5
			t_hx = sin(tm * 9.0) * 0.1 - 0.02
			t_hy = sin(tm * 1.3) * 0.15
			t_ar = -0.75 + sin(tm * 3.1) * 0.4
			t_al = -0.3 + sin(tm * 2.3 + 1.0) * 0.25
			t_zr = 0.15
		"wave":
			t_ar = -2.65 + sin(tm * 11.0) * 0.3
			t_zr = 0.35
			t_al = 0.05
			t_hx = -0.1
			t_lean = stoop * 0.5
	# carrying a basket in front (not while farming)
	var carry := has_basket and pose != "hoe" and pose != "water" and pose != "pick" and pose != "wave"
	if carry:
		t_al = -1.15
		t_ar = -1.15
		t_zl = 0.15
		t_zr = 0.15
	(_parts["basket"] as Node3D).visible = has_basket and pose != "hoe" and pose != "water"
	(_parts["hoe"] as Node3D).visible = hoe_vis
	(_parts["can"] as Node3D).visible = can_vis
	var cane := _parts["cane"] as Node3D
	cane.visible = str(data.get("tool", "")) == "cane" and pose != "sit" and pose != "wave" and not carry
	var k := 1.0 - exp(-14.0 * delta)
	if pose == "hoe":
		k = 1.0 - exp(-22.0 * delta)
	_a_l = lerpf(_a_l, t_al, k)
	_a_r = lerpf(_a_r, t_ar, k)
	_z_l = lerpf(_z_l, t_zl, k)
	_z_r = lerpf(_z_r, t_zr, k)
	_l_l = lerpf(_l_l, t_ll, k)
	_l_r = lerpf(_l_r, t_lr, k)
	_lean = lerpf(_lean, t_lean, k)
	_bob = lerpf(_bob, t_bob, k)
	_hip = lerpf(_hip, t_hip, k)
	_h_x = lerpf(_h_x, t_hx, k)
	_h_y = lerpf(_h_y, t_hy, k)
	_twist = lerpf(_twist, t_tw, k)
	_tool_x = lerpf(_tool_x, t_tool, k)
	(_parts["arm_l"] as Node3D).rotation = Vector3(_a_l, 0.0, -_z_l)
	(_parts["arm_r"] as Node3D).rotation = Vector3(_a_r, 0.0, _z_r)
	(_parts["leg_l"] as Node3D).rotation.x = _l_l
	(_parts["leg_r"] as Node3D).rotation.x = _l_r
	var torso := _parts["torso"] as Node3D
	torso.rotation = Vector3(_lean, _twist, 0.0)
	torso.scale = Vector3(1.0, 1.0 + sin(tm * 2.0) * 0.012, 1.0)
	(_parts["head"] as Node3D).rotation = Vector3(_h_x, _h_y, 0.0)
	(_parts["can"] as Node3D).rotation.x = _tool_x
	if _phase != Phase.ENTERING and _phase != Phase.EXITING:
		visual.scale = visual.scale.lerp(Vector3.ONE * body_scale, k)
	visual.position.y = _hip + _bob
	# blink
	_blink_timer -= delta
	if _blink_timer <= 0.0 and _blink_t <= 0.0:
		_blink_t = 0.12
		_blink_timer = randf_range(2.0, 5.0)
	var ey := 1.0
	if _blink_t > 0.0:
		_blink_t -= delta
		ey = 0.1
	(_parts["eye_l"] as Node3D).scale.y = ey
	(_parts["eye_r"] as Node3D).scale.y = ey
