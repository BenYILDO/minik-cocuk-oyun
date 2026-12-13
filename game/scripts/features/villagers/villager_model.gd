extends RefCounted
## Builds the primitive-mesh villager body (same style as the player, varied by a spec Dictionary).
## Returns the parts the animation code drives. Face is +Z. Feet at y = 0 (before spec scale).

const HIP_Y := 0.38
static var _mats: Dictionary = {}


static func mat(c: Color) -> StandardMaterial3D:
	var k := c.to_html()
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	m.emission_enabled = true          # lifts the shaded side so faces never turn grey-blue
	m.emission = c * 0.28
	_mats[k] = m
	return m


static func _add(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(c)
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _capsule(r: float, h: float) -> CapsuleMesh:
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = h
	cm.radial_segments = 10
	cm.rings = 3
	return cm


static func _sphere(r: float) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	return sm


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func _cyl(top: float, bottom: float, h: float, seg: int = 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


## spec keys: skin, hair, hair_style (short|long|bun|braids|tufts|curly|spiky|bald), shirt, pants, shoe,
## hat (none|straw|cap|scarf|beanie|flat), hat_col, apron (Color), mustache (bool), beard (bool), dress (bool),
## bw (body width), head (head scale), brow (Color, optional white eyebrows)
static func build(visual: Node3D, spec: Dictionary) -> Dictionary:
	var skin: Color = spec.get("skin", Color(1.0, 0.8, 0.62))
	var hair: Color = spec.get("hair", Color(0.3, 0.2, 0.1))
	var shirt: Color = spec.get("shirt", Color(0.9, 0.4, 0.3))
	var pants: Color = spec.get("pants", Color(0.3, 0.4, 0.6))
	var shoe: Color = spec.get("shoe", Color(0.35, 0.25, 0.2))
	var bw: float = spec.get("bw", 1.0)
	var hs: float = spec.get("head", 1.0)
	var dress: bool = spec.get("dress", false)
	var kid: bool = spec.get("kid", false)
	var off := Vector3(0, -HIP_Y, 0)
	var parts := {}
	var torso := _pivot(visual, Vector3(0, HIP_Y, 0))
	parts["torso"] = torso
	_add(torso, _capsule(0.17 * bw, 0.46), shirt, Vector3(0, 0.58, 0) + off)
	# neck + collar
	_add(torso, _cyl(0.07, 0.08, 0.1, 8), skin, Vector3(0, 0.82, 0) + off)
	if spec.has("apron"):
		var ap: Color = spec["apron"]
		_add(torso, _box(0.3 * bw, 0.4, 0.04), ap, Vector3(0, 0.5, 0.17 * bw) + off)
		_add(torso, _box(0.05, 0.2, 0.04), ap, Vector3(-0.07 * bw, 0.78, 0.13 * bw) + off).rotation.z = -0.25
		_add(torso, _box(0.05, 0.2, 0.04), ap, Vector3(0.07 * bw, 0.78, 0.13 * bw) + off).rotation.z = 0.25
	if spec.has("overall"):
		var ov: Color = spec["overall"]
		_add(torso, _box(0.26 * bw, 0.26, 0.04), ov, Vector3(0, 0.5, 0.17 * bw) + off)
	# --- head (pivot at the neck so it can nod / look around)
	var head := _pivot(torso, Vector3(0, 0.84, 0) + off)
	parts["head"] = head
	head.scale = Vector3.ONE * hs
	_add(head, _sphere(0.24), skin, Vector3(0, 0.12, 0))
	for sx in [-1.0, 1.0]:
		_add(head, _sphere(0.045), skin, Vector3(sx * 0.235, 0.1, 0.0))
	_add(head, _sphere(0.04), skin.darkened(0.06), Vector3(0, 0.065, 0.235))
	var eye_col := Color(0.1, 0.1, 0.15)
	parts["eye_l"] = _add(head, _sphere(0.042), eye_col, Vector3(-0.09, 0.115, 0.2))
	parts["eye_r"] = _add(head, _sphere(0.042), eye_col, Vector3(0.09, 0.115, 0.2))
	var cheek := Color(1.0, 0.6, 0.55)
	for sx in [-1.0, 1.0]:
		var ch := _add(head, _sphere(0.04), cheek, Vector3(sx * 0.14, 0.03, 0.19))
		ch.scale = Vector3(1, 0.6, 0.4)
	_add(head, _box(0.08, 0.016, 0.02), Color(0.8, 0.2, 0.25), Vector3(0, 0.0, 0.225))
	var brow_col: Color = spec.get("brow", hair.darkened(0.1))
	for sx in [-1.0, 1.0]:
		var br := _add(head, _box(0.07, 0.016, 0.02), brow_col, Vector3(sx * 0.09, 0.185, 0.215))
		br.rotation.z = sx * 0.12
	if spec.get("mustache", false):
		var mc: Color = spec.get("mustache_col", hair)
		_add(head, _box(0.15, 0.03, 0.04), mc, Vector3(0, 0.035, 0.225))
	if spec.get("beard", false):
		var bc: Color = spec.get("mustache_col", hair)
		var bd := _add(head, _sphere(0.15), bc, Vector3(0, -0.03, 0.12))
		bd.scale = Vector3(1.0, 0.55, 0.8)
	if spec.get("glasses", false):   # round glasses (Deniz Nine): two thin rings + bridge
		var gc := Color(0.45, 0.3, 0.18)
		for sx in [-1.0, 1.0]:
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.05
			tm.outer_radius = 0.064
			tm.rings = 10
			tm.ring_segments = 4
			ring.mesh = tm
			ring.material_override = mat(gc)
			ring.rotation.x = PI * 0.5
			ring.position = Vector3(sx * 0.09, 0.115, 0.228)
			head.add_child(ring)
		_add(head, _box(0.06, 0.012, 0.012), gc, Vector3(0, 0.12, 0.235))
	_build_hair(head, spec.get("hair_style", "short"), hair)
	_build_hat(head, spec.get("hat", "none"), spec.get("hat_col", Color(0.9, 0.8, 0.4)), hair)
	# --- arms
	var arm_l := _pivot(torso, Vector3(-0.23 * bw - 0.0, 0.74, 0) + off)
	var arm_r := _pivot(torso, Vector3(0.23 * bw + 0.0, 0.74, 0) + off)
	parts["arm_l"] = arm_l
	parts["arm_r"] = arm_r
	var sleeve: Color = shirt.lightened(0.12)
	for arm in [arm_l, arm_r]:
		_add(arm as Node3D, _capsule(0.06, 0.34), sleeve, Vector3(0, -0.14, 0))
		_add(arm as Node3D, _sphere(0.055), skin, Vector3(0, -0.3, 0))
	# --- legs
	var leg_l := _pivot(visual, Vector3(-0.09, HIP_Y, 0))
	var leg_r := _pivot(visual, Vector3(0.09, HIP_Y, 0))
	parts["leg_l"] = leg_l
	parts["leg_r"] = leg_r
	var leg_col: Color = skin if (kid or dress) else pants
	for leg in [leg_l, leg_r]:
		var lg := leg as Node3D
		_add(lg, _capsule(0.075, 0.4), leg_col, Vector3(0, -0.19, 0))
		if kid and not dress:
			_add(lg, _box(0.18, 0.17, 0.19), pants, Vector3(0, -0.07, 0))
		_add(lg, _box(0.14, 0.08, 0.23), shoe, Vector3(0, -0.34, 0.04))
	if dress:
		var skirt_col: Color = spec.get("skirt", pants)
		var sk := _add(visual, _cyl(0.17 * bw, 0.3 * bw, 0.34, 12), skirt_col, Vector3(0, HIP_Y - 0.06, 0))
		sk.name = "Skirt"
	# --- held tools / baskets (toggled by the animation code)
	var hoe := _pivot(arm_r, Vector3(0, -0.3, 0))
	_add(hoe, _box(0.05, 0.8, 0.05), Color(0.6, 0.42, 0.24), Vector3(0, -0.22, 0))
	var blade := _add(hoe, _box(0.22, 0.07, 0.14), Color(0.6, 0.62, 0.68), Vector3(0, -0.62, 0.06))
	blade.rotation.x = 0.5
	hoe.visible = false
	parts["hoe"] = hoe
	var can := _pivot(arm_r, Vector3(0, -0.32, 0.04))
	_add(can, _cyl(0.1, 0.1, 0.16, 10), Color(0.25, 0.55, 0.85), Vector3(0, 0, 0.05))
	var spout := _add(can, _box(0.035, 0.035, 0.24), Color(0.25, 0.55, 0.85), Vector3(0, 0.03, 0.22))
	spout.rotation.x = -0.4
	_add(can, _box(0.03, 0.2, 0.03), Color(0.2, 0.45, 0.75), Vector3(0, 0.08, -0.07))
	can.visible = false
	parts["can"] = can
	var cane := _pivot(arm_r, Vector3(0, -0.3, 0))
	_add(cane, _box(0.03, 0.82, 0.03), Color(0.5, 0.33, 0.18), Vector3(0, -0.28, 0))
	_add(cane, _box(0.03, 0.03, 0.12), Color(0.5, 0.33, 0.18), Vector3(0, 0.13, 0.04))
	cane.visible = false
	parts["cane"] = cane
	var basket := _pivot(torso, Vector3(0, 0.52, 0.34 * bw) + off)
	var wicker := Color(0.82, 0.6, 0.3)
	_add(basket, _box(0.34, 0.16, 0.24), wicker, Vector3(0, 0, 0))
	_add(basket, _box(0.36, 0.03, 0.26), wicker.darkened(0.15), Vector3(0, 0.08, 0))
	var produce: Array[Color] = [Color(0.95, 0.5, 0.12), Color(0.9, 0.2, 0.15), Color(0.45, 0.78, 0.3), Color(0.98, 0.82, 0.2)]
	for i in 5:
		_add(basket, _sphere(0.065), produce[i % 4], Vector3(-0.1 + 0.05 * i, 0.13, (-0.04 if i % 2 == 0 else 0.05)))
	var handle := _add(basket, _box(0.32, 0.03, 0.03), wicker.darkened(0.2), Vector3(0, 0.22, 0))
	handle.name = "Handle"
	basket.visible = false
	parts["basket"] = basket
	parts["height"] = 1.22 + (0.0 if not spec.has("hat") else 0.1)
	return parts


static func _build_hair(head: Node3D, style: String, hair: Color) -> void:
	if style == "bald":
		return
	if style == "tufts":
		for sx in [-1.0, 1.0]:
			var t := _add(head, _sphere(0.1), hair, Vector3(sx * 0.2, 0.1, -0.04))
			t.scale = Vector3(0.7, 1.0, 1.0)
		var back := _add(head, _sphere(0.2), hair, Vector3(0, 0.1, -0.1))
		back.scale = Vector3(1.0, 0.7, 0.7)
		return
	var cap := _add(head, _sphere(0.255), hair, Vector3(0, 0.2, -0.03))
	cap.scale = Vector3(1.0, 0.78, 1.0)
	var fr := _add(head, _box(0.34, 0.06, 0.1), hair, Vector3(0, 0.27, 0.17))
	fr.rotation.x = 0.3
	match style:
		"long":
			var back := _add(head, _capsule(0.13, 0.56), hair, Vector3(0, -0.12, -0.17))
			back.scale = Vector3(1.4, 1.0, 0.7)
		"bun":
			_add(head, _sphere(0.11), hair, Vector3(0, 0.42, -0.08))
		"braids":
			for sx in [-1.0, 1.0]:
				var b := _add(head, _capsule(0.05, 0.34), hair, Vector3(sx * 0.24, -0.02, -0.05))
				b.rotation.z = sx * 0.12
				_add(head, _sphere(0.065), Color(0.95, 0.3, 0.45), Vector3(sx * 0.255, -0.18, -0.05))
		"curly":
			for i in 7:
				var a := float(i) / 7.0 * TAU
				_add(head, _sphere(0.09), hair, Vector3(cos(a) * 0.2, 0.22 + sin(a * 2.0) * 0.03, sin(a) * 0.2 - 0.03))
		"spiky":
			for sp in [Vector3(0.0, 0.46, 0.02), Vector3(0.08, 0.44, 0.06), Vector3(-0.09, 0.43, 0.0)]:
				var s := _add(head, _capsule(0.03, 0.12), hair, sp)
				s.rotation = Vector3(0.4, 0.0, sp.x * 4.0)
		_:
			pass


static func _build_hat(head: Node3D, hat: String, col: Color, hair: Color) -> void:
	match hat:
		"straw":
			var brim := _add(head, _cyl(0.4, 0.4, 0.025, 14), col, Vector3(0, 0.33, 0))
			brim.rotation.x = 0.05
			_add(head, _cyl(0.17, 0.2, 0.15, 12), col, Vector3(0, 0.4, 0))
			_add(head, _cyl(0.205, 0.205, 0.04, 12), Color(0.85, 0.25, 0.25), Vector3(0, 0.35, 0))
		"cap":
			var c := _add(head, _sphere(0.26), col, Vector3(0, 0.22, -0.01))
			c.scale = Vector3(1.0, 0.7, 1.0)
			var vis := _add(head, _box(0.26, 0.025, 0.16), col.darkened(0.15), Vector3(0, 0.3, 0.26))
			vis.rotation.x = 0.15
		"flat":
			_add(head, _cyl(0.27, 0.27, 0.07, 14), col, Vector3(0, 0.32, 0))
			var vis2 := _add(head, _box(0.28, 0.025, 0.14), col.darkened(0.15), Vector3(0, 0.3, 0.26))
			vis2.rotation.x = 0.15
		"scarf":
			var s := _add(head, _sphere(0.265), col, Vector3(0, 0.17, -0.055))
			s.scale = Vector3(1.0, 0.95, 1.05)
			_add(head, _sphere(0.07), col.darkened(0.12), Vector3(0, -0.03, -0.24))
		"beanie":
			var b := _add(head, _sphere(0.26), col, Vector3(0, 0.22, -0.02))
			b.scale = Vector3(1.0, 0.68, 1.0)
			_add(head, _sphere(0.06), Color(1, 1, 1), Vector3(0, 0.45, -0.02))
		_:
			pass
