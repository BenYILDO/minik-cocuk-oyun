extends CharacterBody3D
## The puppy: CharacterBody3D (layer 6, mask 1|3|5) with a small AI state machine.
## Owner (dog_feature.gd) is `feature`; it holds data/bowls/kennel and the persistent dict `feature.d`.

const Props := preload("res://scripts/world/props.gd")
const DogModel := preload("res://scripts/features/dog/dog_model.gd")

enum S { FOLLOW, WANDER, REST, TO_BOWL, EAT, TO_HOUSE, SLEEP, LEAVE_HOUSE, TRICK, PET, FETCH_OUT, FETCH_BACK, ROAM }
const STATE_NAMES := ["follow", "wander", "rest", "to_bowl", "eat", "to_house", "sleep",
		"leave_house", "trick", "pet", "fetch_out", "fetch_back", "roam"]

const FOLLOW_DIST := 2.5
const WALK_SPEED := 2.4
const RUN_SPEED := 7.4
const ACCEL := 16.0
const TELEPORT_DIST := 40.0
const SLEEP_EVERY := 180.0   # seconds of play before a nap
const SLEEP_TIME := 20.0
const CALL_TIME := 25.0      # seconds the dog sticks to the player after "Çağır"
const ROAM_LEASH := 13.0     # roaming dog catches up when farther than this from the player
const ROAM_MIN_DIST := 1.6   # polite distance: never stands on the player / interaction spot

var feature: Node3D
var model: Node3D
var state: int = S.ROAM
var in_car: bool = false

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity") as float
var _t_state: float = 0.0
var _wps: Array[Vector3] = []
var _wander_pt: Vector3 = Vector3.ZERO
var _wander_wait: float = 0.0
var _moving: bool = false
var _player_idle: float = 0.0
var _play_t: float = 0.0
var _bowl_cd: float = 15.0
var _bowl_kind: String = "food"
var _trick: String = ""
var _jump_cd: float = 0.0
var _stuck_t: float = 0.0
var _bark_cd: float = 20.0
var _hungry_toast_cd: float = 0.0
var _ball: RigidBody3D
var _fetch_delay: float = 0.0
var _spin: float = 0.0
var _sleep_pending: bool = false
var _last_player_pos: Vector3 = Vector3.ZERO
var _call_t: float = 0.0          # >0: called, follows the player closely
var _roam_pt: Vector3 = Vector3.ZERO
var _roam_has_pt: bool = false
var _roam_wait: float = 0.0
var _roam_anim: String = "idle"
var _roam_move_t: float = 0.0
# HUD
var _hud: Node3D
var _hud_name: Label3D
var _hud_hearts: Label3D
var _hud_fills: Array[MeshInstance3D] = []
var _hud_alpha: float = 0.0
var _hud_t: float = 0.0
var _hud_mats: Array[StandardMaterial3D] = []
var _interact: Interactable


func _ready() -> void:
	collision_layer = 32
	collision_mask = 21
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.24
	cap.height = 0.62
	cs.shape = cap
	cs.position = Vector3(0, 0.31, 0)
	add_child(cs)
	model = DogModel.new()
	add_child(model)
	_interact = Interactable.new()
	_interact.radius = 1.9
	_interact.prompt = "Köpekle ilgilen"
	_interact.interact_priority = -100   # lowest: never steals E from NPCs, signs, shops, car...
	_interact.interacted.connect(_on_interact)
	add_child(_interact)
	_interact.position = Vector3(0, 0.4, 0)
	_build_hud()
	add_to_group("dog")
	apply_look()


func get_state_name() -> String:
	return STATE_NAMES[state]


func apply_look() -> void:
	if feature == null:
		return
	model.build(str(feature.d.get("color", "brown")))
	model.hat_on = feature.bond_level() >= 5
	_hud_name.text = str(feature.d.get("name", "Köpek"))
	_interact.prompt = "%s ile ilgilen" % _hud_name.text
	model.carrying_ball = _ball_carried


var _ball_carried: bool = false


# ---------------------------------------------------------------- HUD (name + need bars)
func _build_hud() -> void:
	_hud = Node3D.new()
	_hud.position = Vector3(0, 1.12, 0)
	add_child(_hud)
	_hud_name = Label3D.new()
	_hud_name.font_size = 56
	_hud_name.pixel_size = 0.0045
	_hud_name.outline_size = 14
	_hud_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hud_name.modulate = Color(1, 1, 1)
	_hud_name.outline_modulate = Color(0.15, 0.12, 0.25)
	_hud_name.position = Vector3(0, 0.2, 0)
	_hud_name.no_depth_test = true
	_hud_name.render_priority = 6
	_hud.add_child(_hud_name)
	_hud_hearts = Label3D.new()
	_hud_hearts.font_size = 40
	_hud_hearts.pixel_size = 0.0045
	_hud_hearts.outline_size = 10
	_hud_hearts.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hud_hearts.modulate = Color(1.0, 0.4, 0.55)
	_hud_hearts.outline_modulate = Color(0.15, 0.12, 0.25)
	_hud_hearts.position = Vector3(0, 0.07, 0)
	_hud_hearts.no_depth_test = true
	_hud_hearts.render_priority = 6
	_hud.add_child(_hud_hearts)
	var cols := [Color(1.0, 0.62, 0.15), Color(0.25, 0.65, 1.0), Color(1.0, 0.4, 0.6)]
	for i in 3:
		var y := -0.04 - float(i) * 0.065
		var back := _bar_quad(Color(0.12, 0.1, 0.2, 0.75), 0)
		back.position = Vector3(-0.3, y, 0)
		_hud.add_child(back)
		var fill := _bar_quad(cols[i], 1)
		fill.position = Vector3(-0.3, y, 0)
		_hud.add_child(fill)
		_hud_fills.append(fill)
	_hud.visible = false


func _bar_quad(c: Color, prio: int) -> MeshInstance3D:
	var qm := QuadMesh.new()
	qm.size = Vector2(0.6, 0.045)
	qm.center_offset = Vector3(0.3, 0, 0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.render_priority = prio
	m.no_depth_test = true
	m.disable_fog = true
	_hud_mats.append(m)
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _update_hud(dt: float, dist_to_player: float) -> void:
	var want := 1.0 if (dist_to_player < 8.0 and not in_car) else 0.0
	_hud_alpha = move_toward(_hud_alpha, want, dt * 4.0)
	_hud.visible = _hud_alpha > 0.02
	if not _hud.visible:
		return
	_hud_t -= dt
	if _hud_t <= 0.0:
		_hud_t = 0.25
		var lv: int = feature.bond_level()
		_hud_hearts.text = "♥".repeat(lv) + "♡".repeat(5 - lv)
		var vals := [float(feature.d.get("hunger", 100.0)), float(feature.d.get("thirst", 100.0)),
				float(feature.d.get("happiness", 100.0))]
		for i in 3:
			_hud_fills[i].scale.x = maxf(0.001, clampf(vals[i] / 100.0, 0.0, 1.0))
	_hud_name.modulate.a = _hud_alpha
	_hud_hearts.modulate.a = _hud_alpha
	for m in _hud_mats:
		var c := m.albedo_color
		c.a = _hud_alpha * (0.75 if c.r < 0.2 and c.g < 0.2 else 1.0)
		m.albedo_color = c


# ---------------------------------------------------------------- helpers
func _player() -> CharacterBody3D:
	return GameState.get_player()


func _player_forward(p: Node3D) -> Vector3:
	var v := p.get_node_or_null("Visual") as Node3D
	if v != null:
		var f := v.global_transform.basis.z
		f.y = 0.0
		if f.length() > 0.01:
			return f.normalized()
	return Vector3(0, 0, 1)


func teleport_behind_player() -> void:
	var p := _player()
	if p == null:
		return
	var f := _player_forward(p)
	var pos := p.global_position - f * FOLLOW_DIST
	pos.y = maxf(GameState.ground_y(pos.x, pos.z), p.global_position.y - 1.0) + 0.4
	global_position = pos
	velocity = Vector3.ZERO
	_wps.clear()


func _set_state(s: int) -> void:
	if s == S.FOLLOW and _call_t <= 0.0:
		s = S.ROAM   # "follow" only while called; otherwise the dog roams freely
	state = s
	_t_state = 0.0
	_stuck_t = 0.0


## Move toward target on xz. Returns true when within stop distance.
func _steer(target: Vector3, max_speed: float, stop: float, dt: float) -> bool:
	var to := target - global_position
	to.y = 0.0
	var d := to.length()
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	if d <= stop:
		hv = hv.move_toward(Vector3.ZERO, ACCEL * 1.5 * dt)
		velocity.x = hv.x
		velocity.z = hv.z
		return true
	var dir := to / d
	var spd := minf(max_speed, maxf(1.0, (d - stop) * 2.4 + 0.8))
	hv = hv.move_toward(dir * spd, ACCEL * dt)
	velocity.x = hv.x
	velocity.z = hv.z
	_face(dir, dt)
	# hop over small obstacles
	if is_on_floor() and is_on_wall() and _jump_cd <= 0.0 and spd > 1.0:
		velocity.y = 4.8
		_jump_cd = 0.8
	return false


func _face(dir: Vector3, dt: float, rate: float = 9.0) -> void:
	if dir.length() < 0.01:
		return
	var ty := atan2(dir.x, dir.z)
	model.rotation.y = lerp_angle(model.rotation.y, ty, 1.0 - exp(-rate * dt))


func _hspeed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func _stop(dt: float) -> void:
	var hv := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, ACCEL * 2.0 * dt)
	velocity.x = hv.x
	velocity.z = hv.z


func _walk_wps(max_speed: float, stop: float, dt: float) -> bool:
	if _wps.is_empty():
		return true
	var is_last := _wps.size() == 1
	if _steer(_wps[0], max_speed, stop if is_last else 0.25, dt):
		_wps.remove_at(0)
		return _wps.is_empty()
	return false


func _anim_for_motion(default_anim: String = "idle") -> String:
	var h := _hspeed()
	if h > 4.0:
		return "run"
	if h > 0.35:
		return "walk"
	return default_anim


func _toast(t: String) -> void:
	UI.toast(t, Color(1.0, 0.95, 0.8))


# ---------------------------------------------------------------- main loop
func _physics_process(dt: float) -> void:
	if feature == null:
		return
	_jump_cd -= dt
	if _call_t > 0.0:
		_call_t -= dt
		if _call_t <= 0.0:
			end_call(true)
	_bowl_cd -= dt
	_bark_cd -= dt
	_hungry_toast_cd -= dt
	if not is_on_floor():
		velocity.y -= _gravity * dt
	elif velocity.y < 0.0:
		velocity.y = 0.0

	var p := _player()
	if p == null:
		move_and_slide()
		return

	# player in a car (body hidden) -> the dog waits inside the scene, hidden, and re-appears on exit
	var pv := p.get_node_or_null("Visual") as Node3D
	var car := not p.visible or (pv != null and not pv.visible)
	if car != in_car:
		in_car = car
		visible = not car
		if not car:
			teleport_behind_player()
			_set_state(S.FOLLOW)
	if in_car:
		global_position = p.global_position
		return

	var dist := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
	var pspeed := Vector2(p.velocity.x, p.velocity.z).length()
	if pspeed < 0.4:
		_player_idle += dt
	else:
		_player_idle = 0.0
	_play_t += dt
	_t_state += dt

	if global_position.y < -20.0:
		teleport_behind_player()

	var anim := "idle"
	var in_house := state in [S.SLEEP, S.TO_HOUSE, S.LEAVE_HOUSE]
	if dist > TELEPORT_DIST and not in_house and state != S.TO_BOWL:
		teleport_behind_player()
		dist = FOLLOW_DIST
		_set_state(S.FOLLOW)
	elif dist > 90.0:
		teleport_behind_player()
		_set_state(S.FOLLOW)

	match state:
		S.FOLLOW:
			anim = _st_follow(p, dist, dt)
		S.WANDER:
			anim = _st_wander(p, dist, dt)
		S.REST:
			anim = _st_rest(p, dist, dt)
		S.TO_BOWL:
			anim = _st_to_bowl(dt)
		S.EAT:
			anim = _st_eat(dt)
		S.TO_HOUSE:
			anim = _st_to_house(dt)
		S.SLEEP:
			anim = _st_sleep(p, dt)
		S.LEAVE_HOUSE:
			anim = _st_leave_house(dt)
		S.TRICK:
			anim = _st_trick(p, dt)
		S.PET:
			anim = _st_pet(p, dt)
		S.FETCH_OUT:
			anim = _st_fetch_out(dt)
		S.FETCH_BACK:
			anim = _st_fetch_back(p, dt)
		S.ROAM:
			anim = _st_roam(p, dist, dt)

	move_and_slide()
	model.anim = anim
	model.speed = _hspeed()
	_update_hud(dt, dist)


# -- FOLLOW
func _st_follow(p: Node3D, dist: float, dt: float) -> String:
	if _consider_interrupts(p, dt):
		return "idle"
	if dist > 3.3:
		_moving = true
	elif dist < FOLLOW_DIST:
		_moving = false
	if _moving:
		var to_p := (p.global_position - global_position)
		to_p.y = 0.0
		var tgt := p.global_position - to_p.normalized() * (FOLLOW_DIST - 0.3)
		var vmax := RUN_SPEED if dist > 9.0 else (4.8 if dist > 5.5 else 3.2)
		if _call_t > 0.0 and dist > 4.0:
			vmax = RUN_SPEED
		_steer(tgt, vmax, 0.2, dt)
	else:
		_stop(dt)
		var to := p.global_position - global_position
		to.y = 0.0
		if _hspeed() < 0.5:
			_face(to, dt, 4.0)
	# occasional happy bark
	if _bark_cd <= 0.0:
		_bark_cd = randf_range(35.0, 70.0)
		if float(feature.d.get("happiness", 100.0)) > 60.0 and dist < 8.0:
			model.bark()
	return _anim_for_motion("idle")


func _consider_interrupts(p: Node3D, _dt: float, allow_wander: bool = true) -> bool:
	var hunger := float(feature.d.get("hunger", 100.0))
	var thirst := float(feature.d.get("thirst", 100.0))
	var happy := float(feature.d.get("happiness", 100.0))
	# bowls
	if _bowl_cd <= 0.0:
		var pd_bowl: float = p.global_position.distance_to(feature.bowl_pos("food"))
		var near_home: bool = pd_bowl < 35.0
		if hunger < 50.0 and float(feature.d.get("bowl_food", 0.0)) > 0.0 and (near_home or hunger < 25.0):
			_start_bowl("food")
			return true
		if thirst < 50.0 and float(feature.d.get("bowl_water", 0.0)) > 0.0 and (near_home or thirst < 25.0):
			_start_bowl("water")
			return true
		if (hunger < 40.0 or thirst < 40.0) and _hungry_toast_cd <= 0.0:
			_hungry_toast_cd = 90.0
			# the hungry/thirsty card itself comes from the Notifier autoload (no double notice)
			model.bark()
	# nap
	var tired: bool = _play_t > SLEEP_EVERY and happy >= 30.0 and hunger > 25.0 and thirst > 25.0
	var near_house: bool = feature.kennel_level() > 0 and p.global_position.distance_to(feature.kennel_pos()) < 9.0 \
			and _player_idle > 6.0
	if tired or near_house or _sleep_pending:
		_sleep_pending = false
		start_sleep()
		return true
	if allow_wander and _player_idle > 6.0 and happy > 20.0:
		_set_state(S.WANDER)
		_wander_wait = 0.0
		_wander_pt = global_position
		return true
	return false


# -- ROAM: default free mode. Wanders on its own near the player, keeps a polite distance.
func _st_roam(p: Node3D, dist: float, dt: float) -> String:
	if _consider_interrupts(p, dt, false):
		return "idle"
	var from_p := global_position - p.global_position
	from_p.y = 0.0
	var away := from_p.normalized() if from_p.length() > 0.05 else Vector3(1, 0, 0)
	if dist > ROAM_LEASH:
		# too far: catch up and settle at the edge of the roaming area
		_roam_has_pt = false
		_roam_wait = 0.0
		_steer(p.global_position + away * 6.0, RUN_SPEED * 0.75, 0.5, dt)
		return _anim_for_motion("idle")
	if dist < ROAM_MIN_DIST:
		# step out of the player's way / interaction spot
		_roam_has_pt = false
		_roam_wait = 0.0
		_steer(p.global_position + away * (ROAM_MIN_DIST + 1.2), 3.2, 0.2, dt)
		return _anim_for_motion("idle")
	if _roam_wait > 0.0:
		_roam_wait -= dt
		_stop(dt)
		if _roam_wait <= 0.0:
			_pick_roam_point(p)
		return _roam_anim
	if not _roam_has_pt:
		_pick_roam_point(p)
	_roam_move_t += dt
	var before := global_position
	if _steer(_roam_pt, WALK_SPEED, 0.3, dt) or _roam_move_t > 10.0:
		_roam_has_pt = false
		_roam_wait = randf_range(2.5, 7.0)
		_roam_anim = ["sniff", "sniff", "sit", "idle"][randi() % 4]
		return _roam_anim
	if (global_position - before).length() < 0.002:
		_stuck_t += dt
		if _stuck_t > 1.5:
			_stuck_t = 0.0
			_roam_has_pt = false
	else:
		_stuck_t = 0.0
	if _bark_cd <= 0.0:
		_bark_cd = randf_range(35.0, 70.0)
		if float(feature.d.get("happiness", 100.0)) > 60.0 and dist < 8.0:
			model.bark()
	return _anim_for_motion("idle")


func _pick_roam_point(p: Node3D) -> void:
	var pp := p.global_position
	for i in 8:
		var a := randf() * TAU
		var r := randf_range(2.5, 6.0)
		var pt := global_position + Vector3(sin(a), 0, cos(a)) * r
		var dp := Vector2(pt.x - pp.x, pt.z - pp.z).length()
		if dp >= ROAM_MIN_DIST + 0.8 and dp <= ROAM_LEASH - 3.0:
			_roam_pt = pt
			_roam_has_pt = true
			_roam_move_t = 0.0
			return
	var a2 := randf() * TAU
	_roam_pt = pp + Vector3(sin(a2), 0, cos(a2)) * randf_range(3.0, 7.0)
	_roam_has_pt = true
	_roam_move_t = 0.0


# ---------------------------------------------------------------- call ("Çağır")
func is_called() -> bool:
	return _call_t > 0.0


## Toggle: first press -> runs to the player and follows ~CALL_TIME s; press again -> goes back to roaming.
## Returns true if the dog is now following.
func call_to_player() -> bool:
	if in_car:
		return false
	if _call_t > 0.0:
		end_call(false)
		return false
	_call_t = CALL_TIME
	match state:
		S.SLEEP, S.TO_HOUSE:
			if feature.kennel_level() > 0 and feature.is_inside_kennel(global_position):
				_wps = [feature.kennel_door_in(), feature.kennel_door_out()]
				_set_state(S.LEAVE_HOUSE)
			else:
				_set_state(S.FOLLOW)
		S.ROAM, S.WANDER, S.REST, S.TO_BOWL, S.EAT, S.FOLLOW:
			_wps.clear()
			_set_state(S.FOLLOW)
	_moving = true
	get_tree().create_timer(0.6).timeout.connect(func() -> void:
		if is_instance_valid(model):
			model.bark())
	return true


func end_call(expired: bool) -> void:
	_call_t = 0.0
	if state in [S.FOLLOW, S.WANDER, S.REST]:
		_set_state(S.ROAM)
	_roam_has_pt = false
	_roam_wait = randf_range(1.0, 2.5)
	_roam_anim = "sit"
	if feature != null:
		var nm := str(feature.d.get("name", "Köpek"))
		UI.toast(("%s kendi başına oynamaya gitti." % nm) if expired else "Tamam, git oyna!", Color(1.0, 0.95, 0.8))


# -- WANDER / sniff around while the player is idle
func _st_wander(p: Node3D, dist: float, dt: float) -> String:
	if _player_idle < 0.3:
		_set_state(S.FOLLOW)
		return "idle"
	if _player_idle > 22.0:
		_set_state(S.REST)
		return "idle"
	if _wander_wait > 0.0:
		_wander_wait -= dt
		_stop(dt)
		if _wander_wait <= 0.0:
			var a := randf() * TAU
			var r := randf_range(1.8, 3.6)
			_wander_pt = p.global_position + Vector3(sin(a), 0, cos(a)) * r
		return "sniff"
	if _wander_pt.distance_to(global_position) < 0.6 or _t_state < 0.01:
		_wander_wait = randf_range(1.6, 2.8)
		return "sniff"
	_steer(_wander_pt, 1.8, 0.3, dt)
	return _anim_for_motion("idle")


# -- REST: sit, then lie down when player stays idle
func _st_rest(p: Node3D, dist: float, dt: float) -> String:
	_stop(dt)
	if _player_idle < 0.4 and not (Vector2(p.velocity.x, p.velocity.z).length() < 0.4):
		_set_state(S.FOLLOW)
	if _player_idle < 0.2:
		_set_state(S.FOLLOW)
		return "idle"
	var to := p.global_position - global_position
	to.y = 0.0
	if dist > 6.0:
		_set_state(S.FOLLOW)
	if _player_idle > 55.0 and feature.kennel_level() > 0 and p.global_position.distance_to(feature.kennel_pos()) < 14.0:
		start_sleep()
		return "idle"
	return "lie" if _player_idle > 40.0 else "sit"


# -- bowls
func _start_bowl(kind: String) -> void:
	_bowl_kind = kind
	var bp: Vector3 = feature.bowl_pos(kind)
	_wps = [bp + Vector3(0, 0, 0.75)]
	_set_state(S.TO_BOWL)


func _st_to_bowl(dt: float) -> String:
	var key := "bowl_food" if _bowl_kind == "food" else "bowl_water"
	if float(feature.d.get(key, 0.0)) <= 0.0 or _t_state > 40.0:
		_bowl_cd = 25.0
		_set_state(S.FOLLOW)
		return "idle"
	var before := global_position
	if _walk_wps(RUN_SPEED * 0.8, 0.15, dt):
		_set_state(S.EAT)
		return "idle"
	if (global_position - before).length() < 0.002:
		_stuck_t += dt
		if _stuck_t > 6.0 and not _wps.is_empty():
			global_position = _wps[0]
			_stuck_t = 0.0
	return _anim_for_motion("idle")


func _st_eat(dt: float) -> String:
	_stop(dt)
	var bp: Vector3 = feature.bowl_pos(_bowl_kind)
	_face(bp - global_position, dt, 10.0)
	var key := "bowl_food" if _bowl_kind == "food" else "bowl_water"
	if _t_state > 3.2:
		var have := float(feature.d.get(key, 0.0))
		if have > 0.0:
			feature.consume_bowl(_bowl_kind)
		_bowl_cd = 20.0
		_set_state(S.FOLLOW)
		return "idle"
	return "eat"


# -- sleeping
func start_sleep() -> void:
	_play_t = 0.0
	if feature.kennel_level() > 0:
		_wps = [feature.kennel_door_out(), feature.kennel_door_in(), feature.kennel_inside()]
		_set_state(S.TO_HOUSE)
	else:
		_set_state(S.SLEEP)
		GameState.emit_event("dog_sleep", {})


func _st_to_house(dt: float) -> String:
	var before := global_position
	if _walk_wps(4.0, 0.12, dt):
		_enter_sleep_pose()
		return "lie"
	if (global_position - before).length() < 0.002:
		_stuck_t += dt
	else:
		_stuck_t = 0.0
	if _stuck_t > 5.0 or _t_state > 45.0:
		global_position = feature.kennel_inside()
		velocity = Vector3.ZERO
		_enter_sleep_pose()
	return _anim_for_motion("idle")


func _enter_sleep_pose() -> void:
	_wps.clear()
	velocity = Vector3.ZERO
	_set_state(S.SLEEP)
	model.rotation.y = feature.kennel_yaw()
	GameState.emit_event("dog_sleep", {})


func _st_sleep(p: Node3D, dt: float) -> String:
	_stop(dt)
	if _t_state > SLEEP_TIME or p.global_position.distance_to(global_position) > 30.0 \
			or (_player_idle < 0.2 and p.global_position.distance_to(global_position) > 14.0):
		_feel("happiness", 6.0)
		_toast("%s uyandı!" % str(feature.d.get("name", "Köpek")))
		if feature.kennel_level() > 0 and feature.is_inside_kennel(global_position):
			_wps = [feature.kennel_door_in(), feature.kennel_door_out()]
			_set_state(S.LEAVE_HOUSE)
		else:
			_set_state(S.FOLLOW)
		return "idle"
	return "sleep" if _t_state > 1.0 else "lie"


func _st_leave_house(dt: float) -> String:
	if _walk_wps(3.0, 0.3, dt) or _t_state > 12.0:
		_set_state(S.FOLLOW)
		return "idle"
	return _anim_for_motion("idle")


func _feel(key: String, amount: float) -> void:
	feature.add_stat(key, amount)


# -- tricks
func do_trick(trick: String) -> void:
	_trick = trick
	_spin = 0.0
	_set_state(S.TRICK)
	match trick:
		"sit":
			pass
		"jump":
			velocity.y = 6.0
			model.bark()
		"dance", "spin":
			pass


func _st_trick(p: Node3D, dt: float) -> String:
	_stop(dt)
	var to := p.global_position - global_position
	to.y = 0.0
	match _trick:
		"sit":
			if _t_state < 0.4:
				_face(to, dt)
			if _t_state > 4.0:
				_end_trick()
			return "sit"
		"jump":
			if _t_state < 0.3:
				_face(to, dt)
			if is_on_floor() and _t_state > 0.35 and _t_state < 1.1:
				velocity.y = 5.8
				model.bark()
			if _t_state > 1.4:
				_end_trick()
			return "jump" if not is_on_floor() else "happy"
		"spin":
			model.spin_speed = 9.0
			if _t_state > 1.4:
				_end_trick()
			return "happy"
		"dance":
			model.spin_speed = 3.5
			if _t_state > 4.5:
				_end_trick()
			return "dance"
	_end_trick()
	return "idle"


func _end_trick() -> void:
	model.spin_speed = 0.0
	model.reset_spin()
	_set_state(S.FOLLOW)


# -- petting
func start_pet() -> void:
	if state in [S.FETCH_OUT, S.FETCH_BACK, S.TRICK, S.SLEEP]:
		if state == S.SLEEP:
			return
		return
	_set_state(S.PET)


func _st_pet(p: Node3D, dt: float) -> String:
	_stop(dt)
	var to := p.global_position - global_position
	to.y = 0.0
	_face(to, dt)
	if _t_state > 2.2:
		_set_state(S.FOLLOW)
	return "happy"


## Called by the feature after feeding/watering from the menu.
func start_eat_menu() -> void:
	if state in [S.SLEEP, S.TO_HOUSE]:
		return
	_wps.clear()
	_bowl_kind = "menu"
	_set_state(S.PET)


# -- fetch
func start_fetch(ball: RigidBody3D) -> void:
	if state == S.SLEEP:
		_set_state(S.FOLLOW)
	_ball = ball
	_fetch_delay = 0.35
	_ball_carried = false
	model.carrying_ball = false
	_set_state(S.FETCH_OUT)
	model.bark()


func _st_fetch_out(dt: float) -> String:
	if _ball == null or not is_instance_valid(_ball) or _t_state > 22.0:
		_set_state(S.FOLLOW)
		return "idle"
	if _t_state < _fetch_delay:
		_stop(dt)
		return "happy"
	if Vector2(_ball.global_position.x - global_position.x, _ball.global_position.z - global_position.z).length() < 0.8:
		_ball.queue_free()
		_ball = null
		_ball_carried = true
		model.carrying_ball = true
		_set_state(S.FETCH_BACK)
		return "idle"
	_steer(_ball.global_position, RUN_SPEED, 0.05, dt)
	return _anim_for_motion("idle")


func _st_fetch_back(p: Node3D, dt: float) -> String:
	var dist := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
	if dist < 1.7 or _t_state > 22.0:
		_ball_carried = false
		model.carrying_ball = false
		feature.on_fetch_done()
		_set_state(S.PET)
		return "happy"
	_steer(p.global_position, RUN_SPEED, 1.3, dt)
	return _anim_for_motion("idle")


# ---------------------------------------------------------------- interaction
func _on_interact(_player_node: Node) -> void:
	feature.open_dog_menu()
