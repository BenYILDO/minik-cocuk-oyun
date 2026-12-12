extends Node
## "Ebelemece" (tag): one kid villager flees from the player with simple steering (away from the
## player + a pull back to the arena center + side juke + obstacle probing) and gets tired over time.
## The player catches the kid by getting within CATCH_R before time runs out.
## Signals: tick(time_left), finished(caught). Public: start(kid, player, time), stop(), running.

signal tick(time_left: float)
signal finished(caught: bool)

const Layout := preload("res://scripts/core/layout.gd")

const CATCH_R := 1.25
const ARENA_R := 11.0
const SPEED_FAR := 2.9
const SPEED_NEAR := 3.4
const TIRED := 0.38                  # speed loss at the end of the time limit

var running: bool = false
var time_left: float = 0.0
var time_total: float = 40.0
var kid: Node3D = null
var player: Node3D = null

var _center: Vector2 = Vector2.ZERO
var _dir: Vector2 = Vector2(1, 0)
var _juke: float = 1.0
var _juke_t: float = 1.0
var _obstacles: Array = []           # [Vector2 center, float radius]


func start(p_kid: Node3D, p_player: Node3D, time: float = 40.0) -> void:
	kid = p_kid
	player = p_player
	time_total = time
	time_left = time
	running = true
	_center = Vector2(kid.global_position.x, kid.global_position.z)
	_dir = (_center - Vector2(player.global_position.x, player.global_position.z)).normalized()
	if _dir.length() < 0.1:
		_dir = Vector2(1, 0)
	_build_obstacles()
	kid.set("external_control", true)
	tick.emit(time_left)


func stop() -> void:
	if not running:
		return
	running = false
	if kid != null and is_instance_valid(kid):
		kid.set("external_control", false)
		if kid.has_method("resume_routine"):
			kid.call("resume_routine")


func _build_obstacles() -> void:
	_obstacles.clear()
	var pg: Vector2 = Layout.PLAYGROUND
	_obstacles.append([Layout.FOUNTAIN, 3.4])
	_obstacles.append([Layout.MARKET, 4.8])
	_obstacles.append([Layout.SEED_SHOP, 4.8])
	_obstacles.append([Layout.PET_SHOP, 4.8])
	_obstacles.append([Layout.DEALER, 5.2])
	_obstacles.append([Layout.PLAYER_LOT, 7.5])
	_obstacles.append([pg + Vector2(6.0, -6.0), 3.2])    # slide
	_obstacles.append([pg + Vector2(-4.0, 4.0), 2.2])    # trampoline
	_obstacles.append([pg + Vector2(1.0, -5.0), 2.8])    # seesaw
	_obstacles.append([pg + Vector2(-6.5, 3.0), 3.6])    # crates
	_obstacles.append([pg + Vector2(4.0, 5.0), 2.6])     # ramps
	_obstacles.append([pg + Vector2(-7.5, -4.0), 2.6])
	for b in Layout.BENCHES:
		_obstacles.append([b[0], 0.9])


func _ok(p: Vector2) -> bool:
	if GameState.ground_y(p.x, p.y) < -0.05:
		return false
	for h in Layout.HOUSES:
		var hp: Vector2 = h[0]
		if absf(p.x - hp.x) < 4.6 and absf(p.y - hp.y) < 4.2:
			return false
	for o in _obstacles:
		if p.distance_to(o[0]) < float(o[1]):
			return false
	return true


func _physics_process(delta: float) -> void:
	if not running:
		return
	if kid == null or not is_instance_valid(kid) or player == null or not is_instance_valid(player):
		stop()
		finished.emit(false)
		return
	if UI.is_panel_open():
		return
	var kp := Vector2(kid.global_position.x, kid.global_position.z)
	var pp := Vector2(player.global_position.x, player.global_position.z)
	var d := kp.distance_to(pp)
	if d < CATCH_R:
		running = false
		_release()
		finished.emit(true)
		return
	time_left -= delta
	tick.emit(maxf(time_left, 0.0))
	if time_left <= 0.0:
		running = false
		_release()
		finished.emit(false)
		return
	_flee(kp, pp, d, delta)


func _release() -> void:
	if kid != null and is_instance_valid(kid):
		kid.set("external_control", false)
		if kid.has_method("resume_routine"):
			kid.call("resume_routine")


func _flee(kp: Vector2, pp: Vector2, d: float, delta: float) -> void:
	var away := (kp - pp)
	away = away.normalized() if away.length() > 0.01 else _dir
	var to_c := _center - kp
	var dc := to_c.length()
	var edge := clampf((dc - ARENA_R * 0.5) / (ARENA_R * 0.5), 0.0, 1.0)
	var want := away
	if dc > 0.01:
		want += to_c / dc * edge * 1.7
	_juke_t -= delta
	if _juke_t <= 0.0:
		_juke_t = randf_range(0.8, 1.6)
		_juke = -_juke
	want += Vector2(-away.y, away.x) * _juke * 0.8 * clampf((7.0 - d) / 7.0, 0.0, 1.0)
	want = want.normalized()
	var frac := 1.0 - clampf(time_left / time_total, 0.0, 1.0)
	var spd := (SPEED_NEAR if d < 6.0 else SPEED_FAR) * (1.0 - TIRED * frac)
	# obstacle probing: first free direction among a fan around the wanted one
	var chosen := _dir
	var found := false
	for a in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, 2.6, -2.6]:
		var cand := want.rotated(float(a))
		if _ok(kp + cand * (spd * 0.35 + 0.6)):
			chosen = cand
			found = true
			break
	if not found:
		spd = 0.0
	_dir = _dir.lerp(chosen, 1.0 - exp(-9.0 * delta)).normalized()
	var np := kp + _dir * spd * delta
	if _ok(np):
		kid.global_position = Vector3(np.x, GameState.ground_y(np.x, np.y), np.y)
	else:
		spd = 0.0
	kid.set("_cur_speed", spd)
	var vis: Variant = kid.get("visual")
	if vis is Node3D:
		(vis as Node3D).rotation.y = lerp_angle((vis as Node3D).rotation.y, atan2(_dir.x, _dir.y), 1.0 - exp(-12.0 * delta))
