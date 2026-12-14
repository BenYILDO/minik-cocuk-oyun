extends Node3D
## One batch per season. Only a small patch around the player is animated.
const Layout := preload("res://scripts/core/layout.gd")
var _ducks: Array[Node3D] = []
var _batch := MultiMesh.new()
var _clock := 0.0
var _kind := ""
var _count := 0
var _map := ""
var _day: Node
var _poll := 0.0
var _homes: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_map = GameState.get_data("current_map", "island")
	_day = get_tree().get_first_node_in_group("day_night")
	_rng.seed = 2841
	if _map == "island":
		_build_ducks()
	_count = [5, 10, 16][Quality.tier]
	_batch.transform_format = MultiMesh.TRANSFORM_3D
	_batch.use_colors = true
	var view := MultiMeshInstance3D.new()
	view.multimesh = _batch
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	for i in _count:
		_homes.append(Vector3.INF)


func _season(kind: String) -> void:
	_kind = kind
	var body := SphereMesh.new()
	body.radial_segments = 7
	body.rings = 3
	body.radius = 0.5
	body.height = 1.0
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	body.material = m
	_batch.mesh = body
	_batch.instance_count = _count * (5 if kind == "wings" else 1)


func _piece(i: int, pos: Vector3, frame: Basis, dims: Vector3, color: Color) -> void:
	_batch.set_instance_transform(i, Transform3D(frame * Basis.from_scale(dims), pos))
	_batch.set_instance_color(i, color)


func _process(delta: float) -> void:
	_poll += delta
	if _poll < 0.033:
		return
	_clock += _poll
	_poll = 0.0
	var pl := GameState.get_player()
	if pl == null:
		return
	if not _ducks.is_empty():
		_swim(pl.global_position)
	var night: bool = _day != null and _day.call("is_night")
	var next := "lights" if night else ("leaves" if _map == "autumn" else "wings")
	if next != _kind:
		_season(next)
	for i in _count:
		var h := _homes[i]
		if h == Vector3.INF or pl.global_position.distance_squared_to(h) > 22.0 * 22.0:
			var angle := TAU * i / _count + _rng.randf_range(-0.2, 0.2)
			var center := pl.global_position + Vector3(cos(angle), 0, sin(angle)) * _rng.randf_range(4.0, 15.0)
			if _map == "island" and pl.global_position.length() < 12 and i < 2:
				center = Vector3(-4.3 if i == 0 else 4.3, 0, 2.0)
			center.y = GameState.ground_y(center.x, center.z)
			_homes[i] = center
			h = center
		var t := _clock * (0.72 + 0.09 * (i % 4)) + 3.7 * i
		var p := h + Vector3(sin(t) * 1.4, 1.1 + 0.39 * sin(2.6 * t), cos(t * 0.8))
		if _kind == "lights":
			var size := 0.035 + 0.085 * pow(0.5 + 0.5 * sin(t * 2.1), 2)
			_piece(i, p, Basis.IDENTITY, Vector3.ONE * size, Color("fff77a"))
		elif _kind == "leaves":
			p.y = h.y + 5.8 - fposmod(t, 5.8)
			var fall := Basis(Vector3.UP, t) * Basis(Vector3.RIGHT, sin(t * 4.0))
			_piece(i, p, fall, Vector3(0.17, 0.025, 0.34), [Color("ed7445"), Color("ffbd38"), Color("da4925")][i % 3])
		else:
			var heading := Basis(Vector3.UP, atan2(1.4 * cos(t), -0.8 * sin(0.8 * t)))
			var tint: Color = [Color("ff7995"), Color("ffa52d"), Color("9577ed"), Color("21b9ea")][i % 4]
			_piece(i * 5, p, heading, Vector3(0.055, 0.06, 0.29), Color("493257"))
			for j in 2:
				var side := 1.0 if j == 0 else -1.0
				var wing := heading * Basis(Vector3.BACK, side * (0.48 + 0.87 * sin(24 * t)))
				_piece(i*5+1+j*2, p + wing * Vector3(side*0.145, 0, 0.065), wing, Vector3(0.30, 0.035, 0.24), tint)
				_piece(i*5+2+j*2, p + wing * Vector3(side*0.105, 0, -0.09), wing, Vector3(0.22, 0.03, 0.17), tint.lightened(0.34))

func _build_ducks() -> void:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 9
	sphere.rings = 5
	var props := preload("res://scripts/world/props.gd")
	for i in 3:
		var duck := Node3D.new()
		add_child(duck)
		_ducks.append(duck)
		var feathers := props.mat(Color("fff9df") if i == 0 else Color("ffda51"))
		var body := props.add_mesh(duck, sphere, feathers, Vector3(0, 0.13, 0))
		body.scale = Vector3(0.54, 0.42, 0.77)
		var head := props.add_mesh(duck, sphere, feathers, Vector3(0, 0.40, 0.24))
		head.scale = Vector3.ONE * 0.40
		props.add_box(duck, Vector3(0.23, 0.07, 0.18), props.mat(Color("ff8527")), Vector3(0, 0.36, 0.47))
		for side in [-1, 1]:
			var eye := props.add_mesh(duck, sphere, props.mat(Color("252039")), Vector3(side * 0.13, 0.44, 0.38))
			eye.scale = Vector3.ONE * 0.061
		if i > 0:
			duck.scale = Vector3.ONE * 0.64


func _swim(player: Vector3) -> void:
	var nearby := Vector2(player.x, player.z).distance_squared_to(Layout.POND) < 38.0 * 38.0
	for i in _ducks.size():
		var duck := _ducks[i]
		duck.visible = nearby
		if nearby:
			var t := _clock * 0.23 - i * 0.36
			duck.position = Vector3(Layout.POND.x + 4.7 * sin(t), -0.22 + sin(t * 13) * 0.028, Layout.POND.y + 3.6 * cos(t))
			duck.rotation.y = atan2(4.7 * cos(t), -3.6 * sin(t))
