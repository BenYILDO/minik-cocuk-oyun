extends Node3D
## Companions: everything bought with diamonds that travels to every island. Loaded on every map (main.gd).
##   - one companion at a time (StoreData slot "pet"): cat "Pamuk" (collects ripe things nearby), rabbit "Fıstık"
##     (nearby plots grow 10 % faster), pony "Bulut" (+15 % walk speed, see player.gd). Follows the player, sits/sleeps
##     when idle, can be stroked -> hearts
##   - home decor pack (fountain + flower arch) at the house / spawn
##   - hat on the player's head (scene tree; player.gd untouched)
##   - car skins (rainbow / Yıldız Turbo overlay on the car model; refreshed after car upgrades)
## Group "companions". Persistent: GameState data "companions" {pet_name, pets}.

const CatModel := preload("res://scripts/features/store/cat_model.gd")
const RabbitModel := preload("res://scripts/features/store/rabbit_model.gd")
const PonyModel := preload("res://scripts/features/store/pony_model.gd")
const HomeDecor := preload("res://scripts/features/store/home_decor.gd")
const Cosmetics := preload("res://scripts/features/store/cosmetics.gd")
const StoreData := preload("res://scripts/features/store/store_data.gd")

const FOLLOW_NEAR := 2.0
const FOLLOW_FAR := 3.6
const WALK_SPEED := 2.6
const RUN_SPEED := 6.5
const TELEPORT_DIST := 28.0
const SIT_AFTER := 6.0
const SLEEP_AFTER := 20.0

const PET_NAMES := {"cat": "Pamuk", "rabbit": "Fıstık", "pony": "Bulut"}
const CAT_COLLECT_EVERY := 10.0
const CAT_COLLECT_RADIUS := 6.0
const CAT_COLLECT_MAX := 2
const RABBIT_TICK := 1.0

var pet: Node3D = null
var pet_kind: String = ""
var cat: Node3D:   # the active companion when it is the cat (kept for older tests / shot scripts)
	get:
		return pet if pet_kind == "cat" and has_pet() else null
var cat_model: Node3D = null
var cat_state: String = "idle"
var _roam_goal := Vector3.ZERO
var _roam_left := 0.0
var _called := 0.0
var _blocked := 0.0
var _collect_t: float = 0.0
var _rabbit_t: float = 0.0
var _save_t: float = 0.0
var _decor: Node3D = null
var _interact: Interactable = null
var _idle_t: float = 0.0
var _happy_t: float = 0.0
var _refresh_t: float = 0.0
var _player: Node3D = null
var _last_player_pos: Vector3 = Vector3.ZERO


func _ready() -> void:
	add_to_group("companions")
	GameState.game_event.connect(_on_event)
	_refresh_all()


func _on_event(ev: String, _p: Dictionary) -> void:
	if ev == "store_equip" or ev == "store_grant" or ev == "map_loaded" or ev == "car_upgrade" or ev == "car_buy":
		_refresh_t = 0.0   # next frame


func _get_player() -> Node3D:
	if _player == null or not is_instance_valid(_player):
		_player = GameState.get_player()
	return _player


## Re-applies pet, hat and car skins to the equipped state. Cheap; also run once a second.
func _refresh_all() -> void:
	Engine.set_meta("store_walk_mult", StoreData.walk_speed_mult())   # read by player.gd
	_refresh_cat()
	_refresh_decor()
	Cosmetics.apply_hat(_get_player())
	Cosmetics.refresh_cars(get_tree())


func has_pet() -> bool:
	return pet != null and is_instance_valid(pet)


func has_cat() -> bool:
	return has_pet() and pet_kind == "cat"


func _refresh_cat() -> void:
	var id := StoreData.active_pet()
	var want := id.substr(4) if id != "" else ""
	if has_pet() and want != pet_kind:
		remove_child(pet)   # out of the tree first so the new pet keeps a clean name (no "@Cat@2")
		pet.queue_free()
		pet = null
		cat_model = null
		_interact = null
		pet_kind = ""
	if want != "" and not has_pet():
		_spawn_cat(want)


func _spawn_cat(kind: String = "cat") -> void:
	pet_kind = kind
	var pl := _get_player()
	var pos := Vector3(2.0, 0.0, 2.0)
	if pl != null:
		var back := pl.global_transform.basis.z   # behind the player is +Z of the model facing -Z; good enough
		pos = pl.global_position + back * 2.0 + Vector3(1.0, 0.0, 0.0)
	pet = Node3D.new()
	pet.name = kind.capitalize()
	add_child(pet)
	match kind:
		"rabbit":
			cat_model = RabbitModel.new()
		"pony":
			cat_model = PonyModel.new()
		_:
			cat_model = CatModel.new()
	pet.add_child(cat_model)
	cat_model.call("build")
	_interact = Interactable.new()
	_interact.radius = 1.7 if kind != "pony" else 2.2
	_called = 0.0
	_roam_left = 0.0
	_blocked = 0.0
	_interact.prompt = "%s'ı sev" % str(PET_NAMES.get(kind, "Pamuk"))
	_interact.interact_priority = -50
	_interact.interacted.connect(_on_stroke)
	_interact.position = Vector3(0, 0.4 if kind != "pony" else 0.7, 0)
	pet.add_child(_interact)
	pet.global_position = Vector3(pos.x, GameState.ground_y(pos.x, pos.z), pos.z)
	_idle_t = 0.0
	_collect_t = 0.0
	GameState.emit_event("pet_spawned", {"pet": kind})


func _on_stroke(_who: Node = null) -> void:
	if not has_pet():
		return
	var c := StoreData.companions()
	c["pets"] = int(c["pets"]) + 1
	GameState.set_data("companions", c)
	cat_model.call("show_hearts")
	_happy_t = 1.4
	_idle_t = 0.0
	Sfx.play("pop")
	GameState.emit_event("pet_cat", {"count": int(c["pets"])})


func _process(delta: float) -> void:
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = 1.0
		_refresh_all()
	if has_pet():
		var mine := get_tree().get_first_node_in_group("mine")
		pet.visible = mine == null or not mine.inside
		if not pet.visible:
			return
		_update_cat(delta)
		if pet_kind == "cat":
			_collect_t += delta
			if _collect_t >= CAT_COLLECT_EVERY:
				_collect_t = 0.0
				cat_collect()
		elif pet_kind == "rabbit":
			_rabbit_t += delta
			if _rabbit_t >= RABBIT_TICK:
				rabbit_boost(_rabbit_t)
				_rabbit_t = 0.0


func call_cat() -> void:
	if not has_cat():
		return
	_called = 18.0
	_roam_left = 0.0
	_blocked = 0.0
	_idle_t = 0.0
	Sfx.play("pop")
	UI.toast("Pamuk geliyor!",UI.COL_PURPLE)


func _wander(center: Vector3, delta: float) -> Vector3:
	_roam_left -= delta
	if _roam_left <= 0.0 or _roam_goal.distance_to(center) > 12.0:
		_roam_left = randf_range(6.0,12.0)
		_roam_goal = pet.global_position
		for i in 10:
			var angle := randf() * TAU
			var candidate := center + Vector3(cos(angle),0,sin(angle)) * randf_range(4.0,6.0)
			candidate.y = GameState.ground_y(candidate.x,candidate.z)
			if candidate.y > -0.25 and absf(candidate.y-center.y) < 1.6:
				_roam_goal = candidate
				break
	return _roam_goal


func _update_cat(delta: float) -> void:
	var pl := _get_player()
	if pl == null:
		return
	var p := pet.global_position
	var pp := pl.global_position
	var flat := Vector3(pp.x - p.x, 0.0, pp.z - p.z)
	var dist := flat.length()
	_called = maxf(0.0,_called-delta)
	var roaming := pet_kind == "cat" and _called <= 0
	# Stay within the local area, without occupying the interaction spot.
	if roaming:
		var goal := _wander(pp,delta)
		if dist > TELEPORT_DIST:
			pet.global_position = goal
			return
		flat = goal - p
		flat.y = 0
		dist = flat.length()
	if not roaming and (dist > TELEPORT_DIST or _blocked > 1.5):
		_blocked = 0.0
		var np := pp + Vector3(1.5, 0.0, 1.5)
		if GameState.ground_y(np.x,np.z) < -0.25:
			np = pp
		pet.global_position = Vector3(np.x, GameState.ground_y(np.x, np.z), np.z)
		cat_state = "idle"
		return
	_happy_t = maxf(0.0, _happy_t - delta)
	var moved := pp.distance_to(_last_player_pos) > 0.02
	_last_player_pos = pp
	var target_speed := 0.0
	var go := dist > (FOLLOW_NEAR if cat_state == "walk" or cat_state == "run" else FOLLOW_FAR)
	if pet_kind == "cat":
		go = dist > (0.25 if roaming else 1.25)
	if go:
		target_speed = RUN_SPEED if dist > 9.0 or _called > 0.0 else WALK_SPEED
		var dir := flat / maxf(dist, 0.001)
		var step := dir * target_speed * delta
		var np := p + step
		var gy := GameState.ground_y(np.x, np.z)
		if gy > -0.25:
			_blocked = 0.0   # never walks into the water
			pet.global_position = Vector3(np.x, lerpf(p.y, gy, minf(1.0, delta * 14.0)), np.z)
			var yaw := atan2(dir.x, dir.z)
			pet.rotation.y = lerp_angle(pet.rotation.y, yaw, minf(1.0, delta * 10.0))
		else:
			if roaming:
				_roam_left = 0.0
			elif _called > 0.0:
				_blocked += delta
			target_speed = 0.0
		_idle_t = 0.0
	else:
		_idle_t += delta
		# face the player when waiting
		if dist > 0.2:
			pet.rotation.y = lerp_angle(pet.rotation.y, atan2(flat.x, flat.z), minf(1.0, delta * 4.0))
		pet.global_position.y = lerpf(p.y, GameState.ground_y(p.x, p.z), minf(1.0, delta * 14.0))
		if moved:
			_idle_t = minf(_idle_t, SIT_AFTER - 1.0)
	if _happy_t > 0.0:
		cat_state = "happy"
	elif target_speed > 0.0:
		cat_state = "run" if target_speed >= RUN_SPEED else "walk"
	elif _idle_t > SLEEP_AFTER:
		cat_state = "sleep"
	elif _idle_t > SIT_AFTER:
		cat_state = "sit"
	else:
		cat_state = "idle"
	cat_model.set("anim", cat_state)
	cat_model.set("speed", target_speed)
	_interact.enabled = not roaming or pet.global_position.distance_to(pp) < 1.1


# ---------------------------------------------------------------- companion perks
## Cat: every 10 s collects up to 2 ready things (ripe plots, ready animal products) within 6 m. Returns how many.
func cat_collect() -> int:
	if not has_pet() or pet_kind != "cat":
		return 0
	var n := 0
	var cp := pet.global_position
	for g in ["farm_plot", "farm_plot2"]:
		for p in get_tree().get_nodes_in_group(g):
			if n >= CAT_COLLECT_MAX:
				break
			var pn := p as Node3D
			if pn != null and pn.global_position.distance_to(cp) <= CAT_COLLECT_RADIUS and str(pn.call("get_state")) == "ripe":
				if int(pn.call("harvest")) > 0:
					n += 1
	for a in get_tree().get_nodes_in_group("farm_animal"):
		if n >= CAT_COLLECT_MAX:
			break
		var an := a as Node3D
		if an != null and an.global_position.distance_to(cp) <= CAT_COLLECT_RADIUS:
			var af := get_tree().get_first_node_in_group("animals_feature")
			if af != null and af.has_method("refresh_one"):
				af.call("refresh_one", an)
			if str(an.call("state")) == "ready" and af != null and bool(af.call("collect_animal", an)):
				n += 1
	if n > 0:
		cat_model.call("show_hearts")
		GameState.emit_event("pet_collect", {"count": n})
	return n


## Rabbit: plots within 8 m grow 10 % faster (adds 10 % of the elapsed time to the growth clock). Returns plots helped.
func rabbit_boost(dt: float) -> int:
	if not has_pet() or pet_kind != "rabbit":
		return 0
	var n := 0
	var cp := pet.global_position
	for g in ["farm_plot", "farm_plot2"]:
		for p in get_tree().get_nodes_in_group(g):
			var pn := p as Node3D
			if pn != null and pn.global_position.distance_to(cp) <= StoreData.PET_RABBIT_RADIUS and str(pn.call("get_state")) == "growing":
				pn.call("fast_forward", dt * StoreData.PET_RABBIT_BONUS)
				n += 1
	_save_t += dt
	if n > 0 and _save_t >= 10.0:
		_save_t = 0.0
		var f := get_tree().get_first_node_in_group("farm")
		if f != null:
			f.call("save_data")
	return n


# ---------------------------------------------------------------- home decor pack
func _refresh_decor() -> void:
	var want := StoreData.owned("decor_home")
	if want and _decor == null:
		_decor = HomeDecor.build_for(get_tree())
		if _decor != null:
			add_child(_decor)
	elif not want and _decor != null:
		_decor.queue_free()
		_decor = null
