extends RefCounted
## Furniture catalog + primitive builders for the player house interior.
## Every builder returns a Node3D whose origin is on the floor and whose FRONT faces local +Z.
## Slots are house-local (x, z, yaw_deg). The interior floor is x,z in [-3.2, 3.2], door in the
## west wall (x=-3.35, z in [-0.8, 0.8]); at house level 5 a staircase occupies the south side
## (x in [-1.0, 3.2], z in [2.25, 3.2]) whose foot is approached from the west, so no slot is placed
## in x in [-3.2, 3.2] x z in [1.9, 3.2] (except the east piano end).

const Props := preload("res://scripts/world/props.gd")

## Order = shop order. level = minimum house level. price 0 = starter item.
const ITEMS: Array = [
	{"id": "bed", "name": "Yatak", "desc": "Rahat küçük yatağın. Uyumak için gerekli.", "price": 0, "level": 1, "icon": "house", "color": Color(0.45, 0.65, 0.95)},
	{"id": "bed_big", "name": "Büyük yatak", "desc": "Daha büyük, daha yumuşak yatak.", "price": 150, "level": 2, "icon": "heart", "color": Color(0.9, 0.55, 0.8)},
	{"id": "table", "name": "Masa ve sandalye", "desc": "Yemek yemek ve oyun oynamak için.", "price": 60, "level": 1, "icon": "basket", "color": Color(0.85, 0.65, 0.4)},
	{"id": "rug", "name": "Halı", "desc": "Rengarenk yumuşak bir halı.", "price": 40, "level": 1, "icon": "gift", "color": Color(0.95, 0.5, 0.55)},
	{"id": "plant", "name": "Saksı çiçek", "desc": "Evi güzelleştiren yeşil bir çiçek.", "price": 25, "level": 1, "icon": "sprout", "color": Color(0.4, 0.8, 0.45)},
	{"id": "picture", "name": "Resim", "desc": "Duvara asılan güzel bir tablo.", "price": 35, "level": 2, "icon": "star", "color": Color(1.0, 0.8, 0.3)},
	{"id": "shelf", "name": "Kitaplık", "desc": "Kitap oku, yeni şeyler öğren.", "price": 90, "level": 2, "icon": "quest", "color": Color(0.75, 0.55, 0.35)},
	{"id": "toybox", "name": "Oyuncak kutusu", "desc": "İçinden her dakika bir top çıkar!", "price": 70, "level": 2, "icon": "toy_ball", "color": Color(0.3, 0.6, 0.95)},
	{"id": "fridge", "name": "Buzdolabı", "desc": "Atıştırmalık için lezzetli yiyecekler.", "price": 150, "level": 3, "icon": "tomato", "color": Color(0.6, 0.9, 0.85)},
	{"id": "tv", "name": "TV ve kanepe", "desc": "Kanepede oturup çizgi film izle.", "price": 200, "level": 3, "icon": "star", "color": Color(0.5, 0.5, 0.8)},
	{"id": "piano", "name": "Piyano", "desc": "Rengarenk notalarla müzik yap.", "price": 300, "level": 4, "icon": "star", "color": Color(0.35, 0.3, 0.5)},
]

## id -> [x, z, yaw_deg]  (house-local). Same slots for every level (they all clear the level-5 stairs).
const SLOTS := {
	"bed": [2.3, -2.0, 0.0],
	"bed_big": [2.1, -1.95, 0.0],
	"table": [0.9, 0.9, 0.0],
	"rug": [-0.3, 0.1, 0.0],
	"plant": [2.9, -0.1, 0.0],
	"picture": [1.9, -3.17, 0.0],
	"shelf": [-1.55, -2.95, 0.0],
	"toybox": [0.2, -2.85, 0.0],
	"fridge": [-2.75, -2.8, 0.0],
	"tv": [-2.95, -1.7, 90.0],
	"piano": [2.8, 1.3, -90.0],
}
const CATALOG_SLOT := [-2.8, 1.5, 90.0]
const FLOOR_Y := 0.3   # BASE of the house parts

const KEY_COLORS: Array[Color] = [
	Color(0.95, 0.3, 0.3), Color(1.0, 0.6, 0.2), Color(1.0, 0.85, 0.2), Color(0.35, 0.8, 0.4),
	Color(0.25, 0.7, 0.95), Color(0.45, 0.45, 0.95), Color(0.75, 0.4, 0.9),
]

const TV_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float power = 0.0;
float circ(vec2 p, vec2 c, float r) { return smoothstep(r, r * 0.9, length(p - c)); }
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	vec2 p = vec2(uv.x * 1.77, uv.y);
	vec3 col = vec3(0.04, 0.05, 0.08) + vec3(0.06) * (1.0 - uv.y) * 0.5;
	if (power > 0.5) {
		col = mix(vec3(0.5, 0.82, 1.0), vec3(0.88, 0.97, 1.0), uv.y);
		float s = circ(p, vec2(1.45, 0.78), 0.13 + 0.012 * sin(TIME * 5.0));
		col = mix(col, vec3(1.0, 0.9, 0.2), s);
		float cx = mod(TIME * 0.3, 2.8) - 0.5;
		float cl = max(circ(p, vec2(cx, 0.7), 0.1), max(circ(p, vec2(cx + 0.13, 0.67), 0.075), circ(p, vec2(cx - 0.13, 0.67), 0.075)));
		col = mix(col, vec3(1.0), cl);
		float h1 = 0.3 + 0.06 * sin(p.x * 4.0 + TIME * 0.8);
		col = mix(col, vec3(0.38, 0.82, 0.42), step(uv.y, h1));
		float h2 = 0.17 + 0.05 * sin(p.x * 6.0 - TIME * 1.3 + 1.0);
		col = mix(col, vec3(0.2, 0.66, 0.3), step(uv.y, h2));
		float bt = TIME * 1.7;
		vec2 bc = vec2(0.89 + 0.55 * sin(bt * 0.55), 0.24 + 0.34 * abs(sin(bt * 1.6)));
		float b = circ(p, bc, 0.09);
		col = mix(col, vec3(0.96, 0.22, 0.28), b);
		col = mix(col, vec3(1.0), circ(p, bc + vec2(-0.03, 0.035), 0.022) * b);
		for (int i = 0; i < 5; i++) {
			float fx = 0.25 + float(i) * 0.33;
			float fy = 0.07 + 0.03 * sin(TIME * 2.0 + float(i));
			vec3 fc = vec3(1.0, 0.45 + 0.1 * float(i), 0.6);
			col = mix(col, fc, circ(p, vec2(fx, fy), 0.035));
		}
		col *= 0.94 + 0.06 * sin(uv.y * 240.0 + TIME * 4.0);
	}
	ALBEDO = col;
}
"""


# ------------------------------------------------------------------ catalog access

static func get_def(id: String) -> Dictionary:
	for d in ITEMS:
		if d["id"] == id:
			return d
	return {}


static func is_known(id: String) -> bool:
	return not get_def(id).is_empty()


## Returns Transform3D (house-local, on the floor) for a furniture slot.
static func slot_transform(id: String) -> Transform3D:
	var s: Array = SLOTS.get(id, [0.0, 0.0, 0.0])
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(s[2]))), Vector3(float(s[0]), FLOOR_Y, float(s[1])))


static func catalog_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(CATALOG_SLOT[2]))), Vector3(float(CATALOG_SLOT[0]), FLOOR_Y, float(CATALOG_SLOT[1])))


# ------------------------------------------------------------------ small helpers

static func _b(parent: Node3D, size: Vector3, col: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return Props.add_box(parent, size, Props.mat(col), pos, rot)


static func _cyl(parent: Node3D, rt: float, rb: float, h: float, col: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, seg: int = 12) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return Props.add_mesh(parent, c, Props.mat(col), pos, rot)


static func _sph(parent: Node3D, r: float, col: Color, pos: Vector3, squash: float = 1.0) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0 * squash
	s.radial_segments = 10
	s.rings = 5
	return Props.add_mesh(parent, s, Props.mat(col), pos)


static func _solid(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	Props.add_box_collider(parent, size, pos)


static func _legs4(parent: Node3D, hx: float, hz: float, h: float, t: float, col: Color) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_b(parent, Vector3(t, h, t), col, Vector3(sx * hx, h * 0.5, sz * hz))


# ------------------------------------------------------------------ builders

static func build(id: String) -> Node3D:
	var n: Node3D
	match id:
		"bed": n = _bed(false)
		"bed_big": n = _bed(true)
		"table": n = _table()
		"rug": n = _rug()
		"plant": n = _plant()
		"picture": n = _picture()
		"shelf": n = _shelf()
		"toybox": n = _toybox()
		"fridge": n = _fridge()
		"tv": n = _tv()
		"piano": n = _piano()
		_: n = Node3D.new()
	n.name = "F_" + id
	return n


static func _bed(big: bool) -> Node3D:
	var r := Node3D.new()
	var w := 2.0 if big else 1.6
	var l := 2.5 if big else 2.3
	var wood := Color(0.55, 0.36, 0.22) if not big else Color(0.95, 0.9, 0.82)
	var mat_col := Color(0.55, 0.75, 0.95) if not big else Color(1.0, 0.97, 0.92)
	var blanket := Color(0.35, 0.6, 0.95) if not big else Color(0.85, 0.5, 0.8)
	_b(r, Vector3(w, 0.3, l), wood, Vector3(0, 0.3, 0))
	_b(r, Vector3(w + 0.1, 0.9 if not big else 1.15, 0.1), wood, Vector3(0, 0.75 if not big else 0.87, -l * 0.5 + 0.05))
	if big:
		_cyl(r, 0.08, 0.08, w + 0.1, wood.darkened(0.05), Vector3(0, 1.45, -l * 0.5 + 0.05), Vector3(0, 0, 90))
		_b(r, Vector3(w + 0.1, 0.5, 0.1), wood, Vector3(0, 0.55, l * 0.5 - 0.05))
	_b(r, Vector3(w - 0.15, 0.22, l - 0.3), mat_col, Vector3(0, 0.56, 0.05))
	_b(r, Vector3(w * 0.55, 0.16, 0.45), Color(1.0, 0.82, 0.88), Vector3(-w * 0.2 if big else 0.0, 0.74, -l * 0.5 + 0.5))
	if big:
		_b(r, Vector3(w * 0.4, 0.16, 0.45), Color(0.8, 0.9, 1.0), Vector3(w * 0.25, 0.74, -l * 0.5 + 0.5))
	var bl := _b(r, Vector3(w - 0.15, 0.1, l * 0.5), blanket, Vector3(0, 0.71, l * 0.5 - 1.0 + 0.45))
	bl.name = "Blanket"
	# blanket stripe
	_b(r, Vector3(w - 0.12, 0.11, 0.12), blanket.lightened(0.3), Vector3(0, 0.715, l * 0.5 - 1.0 + 0.1))
	_solid(r, Vector3(w, 0.6, l), Vector3(0, 0.3, 0))
	return r


## Kid figure facing local +Z. pose: "sit" | "lie" | "stand".
static func make_kid(pose: String) -> Node3D:
	var root := Node3D.new()
	var shirt := Color(1.0, 0.55, 0.15)
	var skin := Color(1.0, 0.8, 0.62)
	var hair := Color(0.45, 0.27, 0.12)
	var pants := Color(0.25, 0.5, 0.8)
	var fig := Node3D.new()
	fig.name = "Fig"
	root.add_child(fig)
	_b(fig, Vector3(0.36, 0.46, 0.22), shirt, Vector3(0, 0.72, 0))
	_b(fig, Vector3(0.1, 0.38, 0.1), shirt, Vector3(-0.24, 0.72, 0))
	_b(fig, Vector3(0.1, 0.38, 0.1), shirt, Vector3(0.24, 0.72, 0))
	_sph(fig, 0.18, skin, Vector3(0, 1.08, 0))
	_b(fig, Vector3(0.36, 0.1, 0.34), hair, Vector3(0, 1.22, -0.02))
	_sph(fig, 0.04, Color(0.1, 0.1, 0.15), Vector3(-0.07, 1.1, 0.16))
	_sph(fig, 0.04, Color(0.1, 0.1, 0.15), Vector3(0.07, 1.1, 0.16))
	_b(fig, Vector3(0.09, 0.02, 0.02), Color(0.8, 0.2, 0.25), Vector3(0, 1.03, 0.18))
	for sx in [-0.09, 0.09]:
		if pose == "sit":
			_b(fig, Vector3(0.14, 0.14, 0.42), pants, Vector3(sx, 0.53, 0.2))
			_b(fig, Vector3(0.14, 0.45, 0.14), pants, Vector3(sx, 0.25, 0.42))
			_b(fig, Vector3(0.15, 0.07, 0.22), Color(0.95, 0.95, 0.95), Vector3(sx, 0.04, 0.48))
		else:
			_b(fig, Vector3(0.14, 0.45, 0.14), pants, Vector3(sx, 0.23, 0))
			_b(fig, Vector3(0.15, 0.07, 0.22), Color(0.95, 0.95, 0.95), Vector3(sx, 0.04, 0.04))
	if pose == "lie":
		fig.rotation_degrees.x = -90.0
	return root


## Lying kid + blanket in bed-local coordinates (mattress top = 0.67 above the floor).
static func make_sleeper(big: bool) -> Node3D:
	var r := Node3D.new()
	var kid := make_kid("lie")
	kid.position = Vector3(0.0, 0.67 + 0.1, 0.6 if big else 0.4)
	r.add_child(kid)
	var w := 2.0 if big else 1.6
	var bl := _b(r, Vector3(w - 0.25, 0.18, 1.0), Color(0.85, 0.5, 0.8) if big else Color(0.35, 0.6, 0.95), Vector3(0, 0.67 + 0.17, 0.75 if big else 0.55))
	bl.name = "SleepBlanket"
	return r


static func _table() -> Node3D:
	var r := Node3D.new()
	var wood := Color(0.85, 0.65, 0.4)
	_b(r, Vector3(1.1, 0.06, 0.8), wood, Vector3(0, 0.72, 0))
	_legs4(r, 0.48, 0.33, 0.72, 0.08, wood.darkened(0.2))
	_solid(r, Vector3(1.1, 0.75, 0.8), Vector3(0, 0.375, 0))
	# fruit bowl
	_cyl(r, 0.2, 0.1, 0.1, Color(0.95, 0.95, 0.98), Vector3(0, 0.78, 0))
	for k in [[0.0, 0.0, Color(0.95, 0.25, 0.25)], [0.08, 0.05, Color(1.0, 0.45, 0.55)], [-0.07, 0.04, Color(1.0, 0.7, 0.2)]]:
		_sph(r, 0.075, k[2], Vector3(float(k[0]), 0.87, float(k[1])))
	for s in [-1.0, 1.0]:
		var c := _chair()
		c.position = Vector3(0, 0, s * 0.75)
		c.rotation_degrees.y = 0.0 if s < 0.0 else 180.0
		r.add_child(c)
		_solid(r, Vector3(0.42, 0.9, 0.42), Vector3(0, 0.45, s * 0.75))
	return r


static func _chair() -> Node3D:
	var c := Node3D.new()
	var col := Color(0.9, 0.45, 0.4)
	_b(c, Vector3(0.42, 0.06, 0.42), col, Vector3(0, 0.42, 0))
	_b(c, Vector3(0.42, 0.45, 0.05), col, Vector3(0, 0.7, -0.19))
	_legs4(c, 0.17, 0.17, 0.42, 0.05, col.darkened(0.25))
	return c


static func _rug() -> Node3D:
	var r := Node3D.new()
	var cols: Array[Color] = [Color(0.95, 0.45, 0.5), Color(1.0, 0.85, 0.35), Color(0.4, 0.75, 0.95), Color(1.0, 0.95, 0.9), Color(0.55, 0.8, 0.5)]
	var rads: Array[float] = [1.55, 1.3, 1.05, 0.8, 0.5]
	for i in 5:
		var c := _cyl(r, rads[i], rads[i], 0.02, cols[i], Vector3(0, 0.045 + i * 0.004, 0), Vector3.ZERO, 24)
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return r


static func _plant() -> Node3D:
	var r := Node3D.new()
	_cyl(r, 0.24, 0.17, 0.4, Color(0.85, 0.45, 0.3), Vector3(0, 0.2, 0))
	_cyl(r, 0.24, 0.24, 0.05, Color(0.5, 0.33, 0.22), Vector3(0, 0.4, 0))
	var stems: Array = [[0.0, 0.0, 0.85], [0.12, 0.05, 0.7], [-0.1, -0.05, 0.75], [0.03, -0.12, 0.65]]
	var fcols: Array[Color] = [Color(1.0, 0.5, 0.7), Color(1.0, 0.9, 0.3), Color(1.0, 1.0, 1.0), Color(0.75, 0.5, 1.0)]
	var i := 0
	for st in stems:
		var x: float = st[0]
		var z: float = st[1]
		var h: float = st[2]
		_b(r, Vector3(0.03, h - 0.4, 0.03), Color(0.3, 0.65, 0.3), Vector3(x, 0.4 + (h - 0.4) * 0.5, z))
		_sph(r, 0.1, fcols[i % 4], Vector3(x, h + 0.04, z))
		_sph(r, 0.14, Color(0.35, 0.75, 0.35), Vector3(x * 1.8, 0.55, z * 1.8), 0.6)
		i += 1
	Props.add_cylinder_collider(r, 0.25, 0.9, Vector3(0, 0.45, 0))
	return r


static func _picture() -> Node3D:
	var r := Node3D.new()
	_b(r, Vector3(0.95, 0.75, 0.05), Color(0.6, 0.4, 0.25), Vector3(0, 1.7, 0))
	_b(r, Vector3(0.82, 0.62, 0.03), Color(0.62, 0.85, 1.0), Vector3(0, 1.7, 0.02))
	var sun := _cyl(r, 0.09, 0.09, 0.02, Color(1.0, 0.88, 0.2), Vector3(0.22, 1.85, 0.04), Vector3(90, 0, 0))
	sun.name = "Sun"
	_b(r, Vector3(0.82, 0.16, 0.03), Color(0.4, 0.78, 0.4), Vector3(0, 1.47, 0.04))
	_b(r, Vector3(0.2, 0.16, 0.03), Color(0.95, 0.45, 0.4), Vector3(-0.18, 1.6, 0.045))
	var pm := PrismMesh.new()
	pm.size = Vector3(0.26, 0.12, 0.03)
	Props.add_mesh(r, pm, Props.mat(Color(0.8, 0.25, 0.25)), Vector3(-0.18, 1.74, 0.045))
	return r


static func _shelf() -> Node3D:
	var r := Node3D.new()
	var wood := Color(0.75, 0.55, 0.35)
	var w := 1.2
	var h := 1.9
	var d := 0.4
	_b(r, Vector3(w, h, 0.04), wood.darkened(0.15), Vector3(0, h * 0.5, -d * 0.5 + 0.02))
	for s in [-1.0, 1.0]:
		_b(r, Vector3(0.05, h, d), wood, Vector3(s * (w * 0.5 - 0.025), h * 0.5, 0))
	for y in [0.03, 0.5, 0.95, 1.4, h - 0.03]:
		_b(r, Vector3(w, 0.05, d), wood, Vector3(0, y, 0))
	var palette: Array[Color] = [Color(0.9, 0.3, 0.3), Color(0.3, 0.6, 0.95), Color(1.0, 0.8, 0.25), Color(0.4, 0.8, 0.45), Color(0.75, 0.45, 0.9), Color(1.0, 0.55, 0.2)]
	var idx := 0
	for row in 3:
		var y0 := 0.055 + row * 0.45 if row > 0 else 0.055
		if row == 1:
			y0 = 0.525
		elif row == 2:
			y0 = 0.975
		var x := -w * 0.5 + 0.09
		while x < w * 0.5 - 0.15:
			var bw := 0.07 + float((idx * 7) % 4) * 0.015
			var bh := 0.28 + float((idx * 5) % 5) * 0.03
			_b(r, Vector3(bw, bh, 0.26), palette[idx % palette.size()], Vector3(x + bw * 0.5, y0 + bh * 0.5, 0.0), Vector3(0, 0, 0))
			x += bw + 0.01
			idx += 1
	# toys on the top rows
	_sph(r, 0.09, Color(0.95, 0.4, 0.45), Vector3(-0.3, 1.5, 0.0))
	_b(r, Vector3(0.16, 0.16, 0.16), Color(0.4, 0.7, 0.95), Vector3(0.0, 1.5, 0.0), Vector3(0, 30, 0))
	_sph(r, 0.1, Color(1.0, 0.85, 0.3), Vector3(0.3, 1.5, 0.0))
	_solid(r, Vector3(w, h, d), Vector3(0, h * 0.5, 0))
	return r


static func _toybox() -> Node3D:
	var r := Node3D.new()
	var blue := Color(0.3, 0.6, 0.95)
	_b(r, Vector3(1.0, 0.5, 0.6), blue, Vector3(0, 0.25, 0))
	_b(r, Vector3(1.02, 0.08, 0.62), Color(1.0, 0.8, 0.25), Vector3(0, 0.5, 0))
	for x in [-0.33, 0.0, 0.33]:
		_b(r, Vector3(0.12, 0.4, 0.02), [Color(1.0, 0.8, 0.25), Color(0.95, 0.4, 0.4), Color(0.45, 0.8, 0.45)][roundi(x * 3.0 + 1.0)], Vector3(x, 0.25, 0.31))
	_sph(r, 0.14, Color(0.95, 0.3, 0.35), Vector3(-0.2, 0.62, 0.0))
	_b(r, Vector3(0.22, 0.22, 0.22), Color(0.5, 0.85, 0.5), Vector3(0.15, 0.62, 0.05), Vector3(0, 25, 10))
	_cyl(r, 0.0, 0.14, 0.26, Color(0.8, 0.45, 0.9), Vector3(0.35, 0.65, -0.05))
	_solid(r, Vector3(1.0, 0.55, 0.6), Vector3(0, 0.275, 0))
	return r


static func _fridge() -> Node3D:
	var r := Node3D.new()
	var body := Color(0.78, 0.95, 0.92)
	var w := 0.8
	var h := 1.7
	var d := 0.75
	_b(r, Vector3(w, h, 0.05), body.darkened(0.1), Vector3(0, h * 0.5, -d * 0.5 + 0.025))
	for s in [-1.0, 1.0]:
		_b(r, Vector3(0.05, h, d), body, Vector3(s * (w * 0.5 - 0.025), h * 0.5, 0))
	_b(r, Vector3(w, 0.05, d), body, Vector3(0, h - 0.025, 0))
	_b(r, Vector3(w, 0.05, d), body, Vector3(0, 0.025, 0))
	var reds: Array[Color] = [Color(0.95, 0.25, 0.25), Color(1.0, 0.4, 0.5), Color(1.0, 0.7, 0.2), Color(0.5, 0.8, 0.35)]
	var k := 0
	for y in [0.55, 0.95, 1.3]:
		_b(r, Vector3(0.7, 0.03, 0.62), Color(0.9, 0.95, 1.0, 1.0), Vector3(0, y, 0.0))
		for i in 3:
			_sph(r, 0.08, reds[k % 4], Vector3(-0.2 + i * 0.2, y + 0.1, 0.0 + (i % 2) * 0.1))
			k += 1
	var hinge := Node3D.new()
	hinge.name = "Door"
	hinge.position = Vector3(-w * 0.5, 0.0, d * 0.5)
	r.add_child(hinge)
	_b(hinge, Vector3(w, h - 0.05, 0.05), Color(0.7, 0.92, 0.88), Vector3(w * 0.5, h * 0.5, 0.025))
	_b(hinge, Vector3(w, 0.03, 0.06), Color(0.55, 0.78, 0.75), Vector3(w * 0.5, h * 0.62, 0.03))
	_b(hinge, Vector3(0.05, 0.4, 0.06), Color(0.85, 0.85, 0.9), Vector3(w - 0.08, h * 0.45, 0.08))
	_b(hinge, Vector3(0.05, 0.25, 0.06), Color(0.85, 0.85, 0.9), Vector3(w - 0.08, h * 0.78, 0.08))
	_solid(r, Vector3(w, h, d), Vector3(0, h * 0.5, 0))
	return r


static func _tv() -> Node3D:
	var r := Node3D.new()
	var dark := Color(0.2, 0.2, 0.25)
	# stand
	_b(r, Vector3(1.3, 0.45, 0.5), Color(0.8, 0.6, 0.4), Vector3(0, 0.225, 0))
	_b(r, Vector3(0.6, 0.3, 0.02), Color(0.65, 0.45, 0.3), Vector3(-0.32, 0.22, 0.26))
	_b(r, Vector3(0.6, 0.3, 0.02), Color(0.65, 0.45, 0.3), Vector3(0.32, 0.22, 0.26))
	_b(r, Vector3(0.3, 0.12, 0.2), dark, Vector3(0.0, 0.51, 0.0))
	_b(r, Vector3(1.15, 0.7, 0.08), dark, Vector3(0, 0.92, 0.0))
	var qm := QuadMesh.new()
	qm.size = Vector2(1.05, 0.59)
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = TV_SHADER
	sm.shader = sh
	var scr := MeshInstance3D.new()
	scr.name = "Screen"
	scr.mesh = qm
	scr.material_override = sm
	scr.position = Vector3(0, 0.92, 0.045)
	r.add_child(scr)
	_solid(r, Vector3(1.3, 0.5, 0.5), Vector3(0, 0.25, 0))
	# sofa in front of the TV (seat faces -Z toward the screen)
	var sofa := Node3D.new()
	sofa.name = "Sofa"
	sofa.position = Vector3(0, 0, 1.7)
	sofa.rotation_degrees.y = 180.0
	r.add_child(sofa)
	var col := Color(0.9, 0.4, 0.5)
	_b(sofa, Vector3(1.8, 0.3, 0.8), col.darkened(0.1), Vector3(0, 0.15, 0))
	_b(sofa, Vector3(1.4, 0.18, 0.62), col.lightened(0.15), Vector3(0, 0.39, 0.08))
	_b(sofa, Vector3(1.8, 0.55, 0.2), col, Vector3(0, 0.6, -0.3))
	for s in [-1.0, 1.0]:
		_b(sofa, Vector3(0.2, 0.55, 0.8), col, Vector3(s * 0.8, 0.43, 0))
	_b(sofa, Vector3(0.4, 0.4, 0.1), Color(1.0, 0.85, 0.3), Vector3(-0.45, 0.7, -0.13), Vector3(-15, 20, 0))
	_solid(sofa, Vector3(1.8, 0.8, 0.8), Vector3(0, 0.4, 0))
	return r


static func _piano() -> Node3D:
	var r := Node3D.new()
	var body := Color(0.35, 0.25, 0.45)
	_b(r, Vector3(1.5, 1.1, 0.5), body, Vector3(0, 0.55, -0.1))
	_b(r, Vector3(1.56, 0.07, 0.6), body.lightened(0.15), Vector3(0, 1.13, -0.08))
	_b(r, Vector3(1.5, 0.06, 0.3), body.darkened(0.15), Vector3(0, 0.74, 0.2))
	_b(r, Vector3(1.38, 0.05, 0.26), Color(0.98, 0.98, 0.95), Vector3(0, 0.79, 0.21))
	for i in 8:
		_b(r, Vector3(0.012, 0.052, 0.26), Color(0.4, 0.4, 0.45), Vector3(-0.69 + i * 0.197, 0.79, 0.21))
	for bi in [1, 2, 4, 5, 6]:
		_b(r, Vector3(0.1, 0.07, 0.16), Color(0.12, 0.1, 0.15), Vector3(-0.69 + bi * 0.197, 0.83, 0.15))
	_b(r, Vector3(1.0, 0.35, 0.03), body.lightened(0.1), Vector3(0, 1.0, 0.05), Vector3(-12, 0, 0))
	for s in [-1.0, 1.0]:
		_b(r, Vector3(0.12, 0.7, 0.12), body.darkened(0.2), Vector3(s * 0.7, 0.35, 0.28))
	_b(r, Vector3(1.0, 0.1, 0.36), Color(0.5, 0.35, 0.25), Vector3(0, 0.45, 0.75))
	_legs4_at(r, Vector3(0, 0, 0.75), 0.42, 0.14, 0.45, 0.06, Color(0.35, 0.25, 0.2))
	# colored note stickers on the keys (kid-friendly)
	for i in 7:
		_b(r, Vector3(0.1, 0.01, 0.07), KEY_COLORS[i], Vector3(-0.69 + (i + 0.5) * 0.197, 0.82, 0.3))
	_solid(r, Vector3(1.5, 1.2, 0.7), Vector3(0, 0.6, -0.0))
	return r


static func _legs4_at(parent: Node3D, c: Vector3, hx: float, hz: float, h: float, t: float, col: Color) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_b(parent, Vector3(t, h, t), col, c + Vector3(sx * hx, h * 0.5 - c.y, sz * hz))


## Small table with an open catalog book and a floating "Mobilya" label.
static func make_catalog() -> Node3D:
	var r := Node3D.new()
	r.name = "Catalog"
	var wood := Color(0.8, 0.6, 0.4)
	_b(r, Vector3(0.7, 0.05, 0.55), wood, Vector3(0, 0.72, 0))
	_legs4(r, 0.3, 0.22, 0.72, 0.06, wood.darkened(0.2))
	_b(r, Vector3(0.28, 0.02, 0.36), Color(1.0, 0.97, 0.9), Vector3(-0.14, 0.76, 0.0), Vector3(0, 0, 6))
	_b(r, Vector3(0.28, 0.02, 0.36), Color(1.0, 0.97, 0.9), Vector3(0.14, 0.76, 0.0), Vector3(0, 0, -6))
	_b(r, Vector3(0.2, 0.025, 0.08), Color(0.95, 0.4, 0.4), Vector3(-0.14, 0.775, -0.08), Vector3(0, 0, 6))
	_b(r, Vector3(0.2, 0.025, 0.08), Color(0.3, 0.65, 0.95), Vector3(0.14, 0.775, 0.05), Vector3(0, 0, -6))
	_solid(r, Vector3(0.7, 0.75, 0.55), Vector3(0, 0.375, 0))
	var lab := Label3D.new()
	lab.text = "Mobilya"
	lab.font_size = 64
	lab.pixel_size = 0.0045
	lab.modulate = Color(1.0, 0.85, 0.25)
	lab.outline_modulate = Color(0.3, 0.15, 0.05)
	lab.outline_size = 12
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.position = Vector3(0, 1.25, 0)
	lab.name = "Label"
	r.add_child(lab)
	return r


## Colored round "music note" (sphere + stem) used for the floating piano notes.
static func make_note(col: Color) -> Node3D:
	var n := Node3D.new()
	var m := Props.mat_unshaded(col)
	var s := SphereMesh.new()
	s.radius = 0.1
	s.height = 0.16
	s.radial_segments = 8
	s.rings = 4
	Props.add_mesh(n, s, m, Vector3.ZERO)
	Props.add_box(n, Vector3(0.035, 0.34, 0.035), m, Vector3(0.09, 0.17, 0))
	Props.add_box(n, Vector3(0.14, 0.06, 0.035), m, Vector3(0.15, 0.33, 0), Vector3(0, 0, -30))
	return n
