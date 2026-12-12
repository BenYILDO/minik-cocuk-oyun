extends Node3D
## One farm animal: low-poly body (3 merged meshes), wandering inside the pasture, cute idle animations
## and a floating bubble (feed / product). `data` is the persistent dict owned by animals.gd:
##   {id, type, name, state: "hungry"|"producing"|"ready", ready_at: unix seconds, love: int}
## Game rules live in animals.gd; this node only shows the state and exposes an Interactable.

const AnimalData := preload("res://scripts/features/animals/animal_data.gd")
const AnimalModel := preload("res://scripts/features/animals/animal_model.gd")
const Props := preload("res://scripts/world/props.gd")

const FAR_SLOW := 40.0     # m: beyond this only a cheap 4 Hz movement tick, no animation
const FAR_HIDE := 75.0     # m: beyond this the animal is hidden

var feature: Node
var data: Dictionary = {}
var type: String = "chicken"
var info: Dictionary = {}
var ia: Interactable
var notified: bool = false
var pet_cd: float = 0.0
var bounds_min := Vector2(31.0, 7.0)
var bounds_max := Vector2(47.0, 21.0)
var avoid: Array = []          # [Vector3(x, z, radius)]

var _vis: Node3D
var _body: MeshInstance3D
var _head: MeshInstance3D
var _tail: MeshInstance3D
var _legs: Array[MeshInstance3D] = []
var _bubble: MeshInstance3D
var _bubble_state: String = ""
var _model: Dictionary = {}
var _speed: float = 0.8
var _target := Vector2.ZERO
var _walking: bool = false
var _idle_t: float = 1.0
var _t: float = 0.0
var _peck_t: float = 0.0       # >0 while a peck / graze animation runs
var _peck_len: float = 0.4
var _next_peck: float = 2.0
var _hop_t: float = 0.0
var _dist_t: float = 0.0
var _far: bool = false
var _near: bool = false
var _far_acc: float = 0.0
var _rng := RandomNumberGenerator.new()
var _step_freq: float = 9.0
var _bob: float = 0.04
var _player_pos := Vector3.ZERO


func setup(feat: Node, d: Dictionary, start: Vector2) -> void:
	feature = feat
	data = d
	type = str(d["type"])
	info = AnimalData.TYPES[type]
	_rng.seed = int(d.get("id", 1)) * 7919 + 13
	_model = AnimalModel.get_model(type)
	match type:
		"chicken":
			_speed = 0.95
			_step_freq = 11.0
			_bob = 0.035
		"sheep":
			_speed = 0.7
			_step_freq = 7.0
			_bob = 0.03
		_:
			_speed = 0.55
			_step_freq = 5.0
			_bob = 0.02
	position = Vector3(start.x, GameState.ground_y(start.x, start.y), start.y)
	rotation.y = _rng.randf() * TAU
	_target = start
	_idle_t = _rng.randf_range(0.3, 2.5)
	_next_peck = _rng.randf_range(1.0, 3.0)
	_t = _rng.randf() * 10.0
	_build()


func _build() -> void:
	var m := Props.mat(Color.WHITE, "", 0.9, true)
	_vis = Node3D.new()
	_vis.name = "Visual"
	add_child(_vis)
	_body = _mi(_model["body"], m)
	_vis.add_child(_body)
	_head = _mi(_model["head"], m)
	_head.position = _model["head_pos"]
	_vis.add_child(_head)
	_tail = _mi(_model["tail"], m)
	_tail.position = _model["tail_pos"]
	_vis.add_child(_tail)
	# 4 (tavukta 2) bacak: ortak mesh, kalça ekseninde sallanır
	var lp: Array = _model.get("legs", [])
	for i in lp.size():
		var leg := _mi(_model["leg_mesh"], m)
		leg.position = lp[i]
		_vis.add_child(leg)
		_legs.append(leg)
	_bubble = MeshInstance3D.new()
	_bubble.material_override = m
	_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bubble.position = Vector3(0, float(_model["bubble_y"]), 0)
	_bubble.visible = false
	add_child(_bubble)
	ia = Interactable.new()
	ia.radius = 1.5 if type == "chicken" else 2.0
	ia.interact_priority = 1
	ia.position = Vector3(0, 0.6, 0)
	add_child(ia)
	ia.interacted.connect(func(_p: Node) -> void: feature.call("on_animal_interact", self))
	refresh_view()


func _mi(mesh: Mesh, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	return mi


func state() -> String:
	return str(data.get("state", "hungry"))


# ---------------------------------------------------------------- state view
## Updates the bubble + interaction prompt from `data` (call after any state change).
func refresh_view() -> void:
	var st := state()
	if st != _bubble_state:
		_bubble_state = st
		match st:
			"ready":
				_bubble.mesh = AnimalModel.product_mesh(str(info["product"]))
				_bubble.visible = true
			"hungry":
				_bubble.mesh = AnimalModel.feed_mesh()
				_bubble.visible = true
			_:
				_bubble.visible = false
	if ia == null:
		return
	var nm := str(data.get("name", info["name"]))
	match st:
		"ready":
			ia.set_prompt("%s topla" % info["pacc"])
		"hungry":
			ia.set_prompt("%s besle (yem: %d)" % [info["acc"], int(info["feed"])])
		_:
			ia.set_prompt("%s sev  (%s)" % [info["acc"], nm])


func hop() -> void:
	_hop_t = 0.55


func face_toward(p: Vector3) -> void:
	var d := p - global_position
	if absf(d.x) + absf(d.z) > 0.01:
		rotation.y = atan2(d.x, d.z)


# ---------------------------------------------------------------- per-frame
func _process(delta: float) -> void:
	_dist_t -= delta
	if _dist_t <= 0.0:
		_dist_t = 0.5 + _rng.randf() * 0.2
		_update_distance()
	if pet_cd > 0.0:
		pet_cd -= delta
	if _far:
		_far_acc += delta
		if _far_acc < 0.25:
			return
		delta = _far_acc
		_far_acc = 0.0
		_move(delta)
		return
	_t += delta
	_move(delta)
	_animate(delta)


func _update_distance() -> void:
	var pl := GameState.get_player()
	if pl == null:
		_far = false
		_near = false
		return
	var d2 := global_position.distance_squared_to(pl.global_position)
	_player_pos = pl.global_position
	_far = d2 > FAR_SLOW * FAR_SLOW
	_near = d2 < 3.2 * 3.2
	var hide := d2 > FAR_HIDE * FAR_HIDE
	if _vis.visible == hide:
		_vis.visible = not hide
		if _bubble_state != "" and _bubble_state != "producing":
			_bubble.visible = not hide


func _pick_target() -> void:
	for tries in 8:
		var p := Vector2(_rng.randf_range(bounds_min.x, bounds_max.x), _rng.randf_range(bounds_min.y, bounds_max.y))
		var ok := true
		for a in avoid:
			var v: Vector3 = a
			if p.distance_to(Vector2(v.x, v.y)) < v.z:
				ok = false
		if ok and p.distance_to(Vector2(position.x, position.z)) > 2.0:
			_target = p
			_walking = true
			return
	_idle_t = 1.0


func _move(delta: float) -> void:
	if _hop_t > 0.0:
		_hop_t -= delta
	if _walking:
		var cur := Vector2(position.x, position.z)
		var d := _target - cur
		var dist := d.length()
		if _near or dist < 0.15:
			_walking = false
			_idle_t = _rng.randf_range(1.5, 4.5)
			return
		var want := atan2(d.x, d.y)
		rotation.y = lerp_angle(rotation.y, want, clampf(delta * 4.0, 0.0, 1.0))
		var step := minf(_speed * delta, dist)
		var nxt := cur + d / dist * step
		position.x = nxt.x
		position.z = nxt.y
		position.y = GameState.ground_y(nxt.x, nxt.y)
	else:
		_idle_t -= delta
		if _idle_t <= 0.0 and not _near:
			_pick_target()
		elif _idle_t <= 0.0:
			_idle_t = 1.5


func _animate(delta: float) -> void:
	var t := _t
	var st := state()
	var walk := 1.0 if _walking else 0.0
	# body bob / waddle
	var bob := absf(sin(t * _step_freq)) * _bob * walk
	var breathe := 1.0 + 0.012 * sin(t * 2.2)
	_vis.position.y = bob
	_vis.scale = Vector3(1.0, breathe, 1.0)
	_vis.rotation.z = sin(t * _step_freq * 0.5) * 0.06 * walk
	if _hop_t > 0.0:
		var k := 1.0 - _hop_t / 0.55
		_vis.position.y += sin(k * PI) * 0.22
	# head
	var hx := 0.0
	var hz := 0.0
	if type == "chicken":
		if _peck_t > 0.0:
			_peck_t -= delta
			hx = sin(clampf(1.0 - _peck_t / _peck_len, 0.0, 1.0) * PI) * 1.0
		elif not _walking:
			_next_peck -= delta
			if _next_peck <= 0.0:
				_peck_t = 0.28
				_peck_len = 0.28
				_next_peck = _rng.randf_range(0.5, 1.2) if _rng.randf() < 0.5 else _rng.randf_range(1.8, 3.6)
		hz = sin(t * _step_freq) * 0.03 * walk
	else:
		if _peck_t > 0.0:
			_peck_t -= delta
			hx = sin(clampf(1.0 - _peck_t / _peck_len, 0.0, 1.0) * PI) * 0.65
		elif not _walking:
			_next_peck -= delta
			if _next_peck <= 0.0:
				_peck_len = _rng.randf_range(2.0, 3.5)
				_peck_t = _peck_len
				_next_peck = _rng.randf_range(3.0, 7.0)
		hx = hx + sin(t * _step_freq * 0.5) * 0.04 * walk
	if _hop_t > 0.0:
		hx = -0.25
	_head.rotation.x = lerpf(_head.rotation.x, hx, clampf(delta * 14.0, 0.0, 1.0))
	_head.position.z = float((_model["head_pos"] as Vector3).z) + hz
	# bacaklar: çapraz çiftler ters yönde sallanır, dururken yavaşça düzelir
	var swing := float(_model.get("leg_swing", 0.5)) * walk
	for i in _legs.size():
		var ph := 0.0 if (i == 0 or i == 3) else PI
		var want_x := sin(t * _step_freq + ph) * swing
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, want_x, clampf(delta * 16.0, 0.0, 1.0))
	# tail
	var happy := 1.0 if (st == "ready" or _hop_t > 0.0) else 0.45
	match type:
		"chicken":
			_tail.rotation.y = sin(t * 9.0) * 0.28 * happy
		"sheep":
			_tail.rotation.y = sin(t * 7.0) * 0.5 * happy
		_:
			_tail.rotation.z = sin(t * 2.6) * 0.3 * happy
	# bubble
	if _bubble.visible:
		_bubble.position.y = float(_model["bubble_y"]) + 0.08 * sin(t * 3.0)
		_bubble.rotation.y = t * 1.4
