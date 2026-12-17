extends Node3D
## Overgrown lawn patch (ONE MultiMesh of grass tufts) + a push mower the player carries.
## Walk over the grass with the mower on: tufts in reach shrink to a stub and puff clippings.
## Signals: progress_changed(frac), finished (once, at DONE_AT or more). Position the node at the lawn
## center (global), rotation.y = yaw. Public: setup(), start_mowing(player), stop_mowing(), progress(),
## cut_indices(), restore(), cut_around(world_xz), finish_all().

signal progress_changed(frac: float)
signal finished

const TUFTS := 640
const CUT_R := 0.9
const STUB := 0.085
const SHRINK_T := 0.25
const DONE_AT := 0.9

var size: Vector2 = Vector2(7.0, 4.0)
var _mm: MultiMesh
var _mmi: MultiMeshInstance3D
var _pos := PackedVector3Array()      # local positions
var _yaw := PackedFloat32Array()
var _h := PackedFloat32Array()        # full height scale
var _cut := PackedByteArray()
var _cut_n: int = 0
var _anim: Dictionary = {}            # tuft index -> shrink time
var _done: bool = false
var _player: Node3D = null
var _mower: Node3D = null
var _blade: Node3D = null
var _puff: CPUParticles3D = null
var _puff_cd: float = 0.0
var _phase: float = 0.0
var _grip: MeshInstance3D
var _rails: Array[MeshInstance3D] = []
var _last_frac: float = -1.0


func setup(center: Vector2, yaw: float, p_size: Vector2, seed_val: int) -> void:
	size = p_size
	rotation.y = yaw
	position = Vector3(center.x, GameState.ground_y(center.x, center.y), center.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var cols := int(ceil(sqrt(float(TUFTS) * size.x / size.y)))
	var rows := int(ceil(float(TUFTS) / float(cols)))
	var cw := size.x / float(cols)
	var rh := size.y / float(rows)
	var base_y := position.y
	for r in rows:
		for c in cols:
			if _pos.size() >= TUFTS:
				break
			var lx := -size.x * 0.5 + (float(c) + rng.randf()) * cw
			var lz := -size.y * 0.5 + (float(r) + rng.randf()) * rh
			var wp := to_global(Vector3(lx, 0.0, lz))
			_pos.append(Vector3(lx, GameState.ground_y(wp.x, wp.z) - base_y, lz))
			_yaw.append(rng.randf() * TAU)
			_h.append(rng.randf_range(0.8, 1.35))
	_cut.resize(_pos.size())
	_cut.fill(0)
	_build_mesh(rng)
	_build_puff()


func _build_mesh(rng: RandomNumberGenerator) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := Color(0.16, 0.48, 0.14)
	var light := Color(0.55, 0.88, 0.28)
	for b in 4:
		var a := float(b) * PI / 4.0 * 1.0 + 0.3
		var dir := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-dir.z, 0.0, dir.x) * 0.07
		var lean := dir * 0.12 * (1.0 if b % 2 == 0 else -1.0)
		var ox := dir * 0.05 * float(b % 3 - 1)
		st.set_normal(Vector3.UP)
		st.set_color(dark)
		st.add_vertex(ox - side)
		st.set_color(dark)
		st.add_vertex(ox + side)
		st.set_color(light)
		st.add_vertex(ox + lean + Vector3(0, 0.62 + 0.08 * float(b), 0))
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	mesh.surface_set_material(0, mat)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = mesh
	_mm.instance_count = _pos.size()
	for i in _pos.size():
		_set_tuft(i, 1.0)
		var g := rng.randf_range(0.78, 1.12)
		_mm.set_instance_color(i, Color(g, g * rng.randf_range(0.95, 1.08), g * 0.92))
	_mmi = MultiMeshInstance3D.new()
	_mmi.name = "Tufts"
	_mmi.multimesh = _mm
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mmi)


func _set_tuft(i: int, k: float) -> void:
	var h := lerpf(STUB, _h[i], k)
	var w := lerpf(0.9, 1.25, k)
	var bs := Basis(Vector3.UP, _yaw[i]) * Basis.from_scale(Vector3(w, h, w))
	_mm.set_instance_transform(i, Transform3D(bs, _pos[i]))


func _build_puff() -> void:
	_puff = CPUParticles3D.new()
	_puff.amount = 14
	_puff.lifetime = 0.7
	_puff.one_shot = true
	_puff.explosiveness = 1.0
	_puff.emitting = false
	_puff.local_coords = false
	_puff.direction = Vector3.UP
	_puff.spread = 60.0
	_puff.gravity = Vector3(0, -5.0, 0)
	_puff.initial_velocity_min = 1.2
	_puff.initial_velocity_max = 2.6
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.05, 0.05)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.45, 0.85, 0.3)
	bm.material = m
	_puff.mesh = bm
	_puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_puff)


# ------------------------------------------------------------------ state
func total() -> int:
	return _pos.size()


func cut_count() -> int:
	return _cut_n


func progress() -> float:
	return float(_cut_n) / float(maxi(1, _pos.size()))


func is_done() -> bool:
	return _done


func cut_indices() -> Array:
	var out: Array = []
	for i in _cut.size():
		if _cut[i] == 1:
			out.append(i)
	return out


## Re-apply saved progress (no animation, no signals).
func restore(indices: Array) -> void:
	for v in indices:
		var i := int(v)
		if i >= 0 and i < _cut.size() and _cut[i] == 0:
			_cut[i] = 1
			_cut_n += 1
			_mm.set_instance_color(i, Color(0.85, 1.15, 0.66))
			_set_tuft(i, 0.0)
	_done = progress() >= DONE_AT


func _cut_one(i: int) -> void:
	_cut[i] = 1
	_cut_n += 1
	_mm.set_instance_color(i, Color(0.85, 1.15, 0.66))
	_anim[i] = 0.0


## Cut every tuft within CUT_R of the world point. Returns how many were cut.
func cut_around(world_xz: Vector2) -> int:
	var lp := to_local(Vector3(world_xz.x, global_position.y, world_xz.y))
	var n := 0
	var r2 := CUT_R * CUT_R
	for i in _pos.size():
		if _cut[i] == 1:
			continue
		var dx := _pos[i].x - lp.x
		var dz := _pos[i].z - lp.z
		if dx * dx + dz * dz < r2:
			_cut_one(i)
			n += 1
	if n > 0:
		_emit_progress()
	return n


## Cut everything that is left (the rest of the lawn shrinks away when the job is done).
func finish_all() -> void:
	for i in _pos.size():
		if _cut[i] == 0:
			_cut_one(i)
	_emit_progress()


func _emit_progress() -> void:
	var f := progress()
	if absf(f - _last_frac) > 0.0001:
		_last_frac = f
		progress_changed.emit(f)
	if not _done and f >= DONE_AT:
		_done = true
		finished.emit()


# ------------------------------------------------------------------ mower
func start_mowing(player: Node3D) -> void:
	_player = player
	_player.set("pushing_mower", true)
	if _mower == null:
		_mower = _build_mower()
		add_child(_mower)
	_mower.visible = true
	_place_mower()


func stop_mowing() -> void:
	if is_instance_valid(_player):
		_player.set("pushing_mower", false)
	_player = null
	if _mower != null:
		_mower.visible = false


func is_mowing() -> bool:
	return _player != null and is_instance_valid(_player)


func mower_node() -> Node3D:
	return _mower


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.6
	return m


func _box(parent: Node3D, sz: Vector3, pos: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = _mat(c)
	mi.position = pos
	parent.add_child(mi)
	return mi


func _build_mower() -> Node3D:
	var root := Node3D.new()
	root.name = "Mower"
	root.top_level = true
	_box(root, Vector3(0.5, 0.22, 0.62), Vector3(0, 0.3, 0), Color(0.9, 0.2, 0.2))
	_box(root, Vector3(0.42, 0.1, 0.5), Vector3(0, 0.46, -0.04), Color(0.98, 0.85, 0.25))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var w := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.1
			cm.bottom_radius = 0.1
			cm.height = 0.07
			cm.radial_segments = 10
			w.mesh = cm
			w.material_override = _mat(Color(0.15, 0.15, 0.18))
			w.rotation.z = PI * 0.5
			w.position = Vector3(0.28 * (sx as float), 0.12, 0.22 * (sz as float))
			root.add_child(w)
	# handle: two bars back and up + a grip
	for sx2 in [-1.0, 1.0]:
		var bar := _box(root, Vector3(0.04, 0.04, 0.75), Vector3(0.2 * (sx2 as float), 0.75, -0.55), Color(0.25, 0.25, 0.3))
		_rails.append(bar)
		bar.rotation.x = 0.57
	_grip = _box(root, Vector3(0.58, 0.055, 0.055), Vector3(0, 0.65, -0.8), Color(0.15, 0.15, 0.2))
	_blade = Node3D.new()
	_blade.position = Vector3(0, 0.16, 0)
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.3
	dm.bottom_radius = 0.3
	dm.height = 0.02
	dm.radial_segments = 12
	disc.mesh = dm
	disc.material_override = _mat(Color(0.75, 0.78, 0.85))
	_blade.add_child(disc)
	_box(_blade, Vector3(0.62, 0.02, 0.07), Vector3.ZERO, Color(0.55, 0.58, 0.65))
	root.add_child(_blade)
	return root


func mower_world_pos() -> Vector2:
	if _player == null or not is_instance_valid(_player):
		return Vector2.ZERO
	var yaw := _player_yaw()
	var f := Vector2(sin(yaw), cos(yaw))
	return Vector2(_player.global_position.x, _player.global_position.z) + f * 1.06


func _player_yaw() -> float:
	var vis: Variant = _player.get("visual")
	if vis is Node3D:
		return (vis as Node3D).rotation.y
	return _player.rotation.y


func _place_mower() -> void:
	if _mower == null or _player == null or not is_instance_valid(_player):
		return
	var mp := mower_world_pos()
	_mower.global_position = Vector3(mp.x, GameState.ground_y(mp.x, mp.y), mp.y)
	_mower.global_rotation = Vector3(0.0, _player_yaw(), 0.0)
	if _player.has_method("mower_grip"):
		_set_grip(_mower.to_local(_player.call("mower_grip")))


func _set_grip(at: Vector3) -> void:
	_grip.position = at
	for rail in _rails:
		var base := Vector3(rail.position.x, 0.34, -0.22)
		var end := Vector3(base.x, at.y, at.z)
		rail.position = (base + end) * 0.5
		rail.rotation.x = atan2(end.y - base.y, base.z - end.z)
		rail.scale.z = base.distance_to(end) / 0.75


func gate() -> Vector3:
	return to_global(Vector3(-3.65, 0, 1.98))


func park() -> void:
	if _mower != null and _mower.visible:
		return
	if _mower == null:
		_mower = _build_mower()
		add_child(_mower)
	_mower.visible = true
	_mower.global_position = gate()
	_mower.global_rotation = Vector3(0, global_rotation.y + PI / 2, 0)
	_set_grip(Vector3(0, 0.65, -0.8))


func next_patch(from: Vector3) -> Vector3:
	var point := to_local(from)
	var best := INF
	var target := Vector3.ZERO
	for i in _pos.size():
		if _cut[i] == 0:
			var dist := point.distance_squared_to(_pos[i])
			if dist < best:
				best = dist
				target = _pos[i]
	return to_global(target)


func _exit_tree() -> void:
	stop_mowing()


func _process(delta: float) -> void:
	# shrink animation of freshly cut tufts
	if not _anim.is_empty():
		var gone: Array = []
		for k in _anim.keys():
			var t := float(_anim[k]) + delta
			_anim[k] = t
			var f := clampf(1.0 - t / SHRINK_T, 0.0, 1.0)
			_set_tuft(int(k), f)
			if t >= SHRINK_T:
				gone.append(k)
		for k in gone:
			_anim.erase(k)
	_puff_cd = maxf(0.0, _puff_cd - delta)
	if is_mowing():
		_place_mower()
		_phase += delta * 40.0
		if _blade != null:
			_blade.rotation.y = _phase
		var mp := mower_world_pos()
		var n := cut_around(mp)
		if n > 0 and _puff_cd <= 0.0:
			_puff_cd = 0.12
			_puff.global_position = Vector3(mp.x, GameState.ground_y(mp.x, mp.y) + 0.25, mp.y)
			_puff.restart()
			_puff.emitting = true


func regrow(fraction: float) -> void:
	for i in _pos.size():
		_set_tuft(i, fraction)
