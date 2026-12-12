extends Node3D
## Companions: everything bought with diamonds that travels to every island. Loaded on every map (main.gd).
##   - cat "Pamuk" (follows the player, sits/sleeps when idle, can be stroked -> hearts)
##   - hat on the player's head (scene tree; player.gd untouched)
##   - car skins (rainbow / Yıldız Turbo overlay on the car model; refreshed after car upgrades)
## Group "companions". Persistent: GameState data "companions" {pet_name, pets}.

const CatModel := preload("res://scripts/features/store/cat_model.gd")
const Cosmetics := preload("res://scripts/features/store/cosmetics.gd")
const StoreData := preload("res://scripts/features/store/store_data.gd")

const FOLLOW_NEAR := 2.0
const FOLLOW_FAR := 3.6
const WALK_SPEED := 2.6
const RUN_SPEED := 6.5
const TELEPORT_DIST := 28.0
const SIT_AFTER := 6.0
const SLEEP_AFTER := 20.0

var cat: Node3D = null
var cat_model: Node3D = null
var cat_state: String = "idle"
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
	_refresh_cat()
	Cosmetics.apply_hat(_get_player())
	Cosmetics.refresh_cars(get_tree())


func has_cat() -> bool:
	return cat != null and is_instance_valid(cat)


func _refresh_cat() -> void:
	var want := StoreData.equipped("pet") == "pet_cat" and StoreData.owned("pet_cat")
	if want and not has_cat():
		_spawn_cat()
	elif not want and has_cat():
		cat.queue_free()
		cat = null
		cat_model = null
		_interact = null


func _spawn_cat() -> void:
	var pl := _get_player()
	var pos := Vector3(2.0, 0.0, 2.0)
	if pl != null:
		var back := pl.global_transform.basis.z   # behind the player is +Z of the model facing -Z; good enough
		pos = pl.global_position + back * 2.0 + Vector3(1.0, 0.0, 0.0)
	cat = Node3D.new()
	cat.name = "Cat"
	add_child(cat)
	cat_model = CatModel.new()
	cat.add_child(cat_model)
	cat_model.call("build")
	_interact = Interactable.new()
	_interact.radius = 1.7
	_interact.prompt = "%s'ı sev" % str(StoreData.companions().get("pet_name", "Pamuk"))
	_interact.interact_priority = -50
	_interact.interacted.connect(_on_stroke)
	_interact.position = Vector3(0, 0.4, 0)
	cat.add_child(_interact)
	cat.global_position = Vector3(pos.x, GameState.ground_y(pos.x, pos.z), pos.z)
	_idle_t = 0.0
	GameState.emit_event("pet_spawned", {"pet": "cat"})


func _on_stroke(_who: Node = null) -> void:
	if not has_cat():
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
	if has_cat():
		_update_cat(delta)


func _update_cat(delta: float) -> void:
	var pl := _get_player()
	if pl == null:
		return
	var p := cat.global_position
	var pp := pl.global_position
	var flat := Vector3(pp.x - p.x, 0.0, pp.z - p.z)
	var dist := flat.length()
	# the player moved far (boat trip, teleport, car): arrive next to them
	if dist > TELEPORT_DIST:
		var np := pp + Vector3(1.5, 0.0, 1.5)
		cat.global_position = Vector3(np.x, GameState.ground_y(np.x, np.z), np.z)
		cat_state = "idle"
		return
	_happy_t = maxf(0.0, _happy_t - delta)
	var moved := pp.distance_to(_last_player_pos) > 0.02
	_last_player_pos = pp
	var target_speed := 0.0
	var go := dist > (FOLLOW_NEAR if cat_state == "walk" or cat_state == "run" else FOLLOW_FAR)
	if go:
		target_speed = RUN_SPEED if dist > 9.0 else WALK_SPEED
		var dir := flat / maxf(dist, 0.001)
		var step := dir * target_speed * delta
		var np := p + step
		var gy := GameState.ground_y(np.x, np.z)
		if gy > -0.25:   # never walks into the water
			cat.global_position = Vector3(np.x, lerpf(p.y, gy, minf(1.0, delta * 14.0)), np.z)
			var yaw := atan2(dir.x, dir.z)
			cat.rotation.y = lerp_angle(cat.rotation.y, yaw, minf(1.0, delta * 10.0))
		else:
			target_speed = 0.0
		_idle_t = 0.0
	else:
		_idle_t += delta
		# face the player when waiting
		if dist > 0.2:
			cat.rotation.y = lerp_angle(cat.rotation.y, atan2(flat.x, flat.z), minf(1.0, delta * 4.0))
		cat.global_position.y = lerpf(p.y, GameState.ground_y(p.x, p.z), minf(1.0, delta * 14.0))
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
	_interact.enabled = true
