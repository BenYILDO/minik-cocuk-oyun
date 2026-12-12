extends Control
## Deniz Nine's map (story panel): sea, three islands; an island is coloured once its map piece is found,
## grey with "?" otherwise; a lit lighthouse shines as a star; the Işık Yolu (dotted line) joins lit islands.
## With all three pieces a fourth island silhouette appears ("Yakında").

var pieces: Array = []
var lights: Dictionary = {}

const ISLANDS := [
	{"key": "island", "piece": 1, "pos": Vector2(0.2, 0.72), "r": 0.13, "col": Color(0.45, 0.78, 0.35)},
	{"key": "autumn", "piece": 2, "pos": Vector2(0.5, 0.45), "r": 0.11, "col": Color(0.95, 0.62, 0.22)},
	{"key": "winter", "piece": 3, "pos": Vector2(0.78, 0.2), "r": 0.1, "col": Color(0.92, 0.96, 1.0)},
]


func _init() -> void:
	custom_minimum_size = Vector2(620, 340)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(p: Array, l: Dictionary) -> void:
	pieces = p
	lights = l
	queue_redraw()


func _blob(c: Vector2, r: float, col: Color, seed_i: int) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		var a := TAU * float(i) / 14.0
		var k := 1.0 + 0.16 * sin(a * 3.0 + float(seed_i)) + 0.08 * cos(a * 5.0 + float(seed_i) * 2.0)
		pts.append(c + Vector2(cos(a), sin(a) * 0.75) * r * k)
	draw_colored_polygon(pts, col)
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, col.darkened(0.35), 3.0, true)


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + TAU * float(i) / 10.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)


func _draw() -> void:
	var s := size
	var paper := Rect2(Vector2.ZERO, s)
	draw_rect(paper, Color(0.97, 0.9, 0.72))
	draw_rect(paper.grow(-10), Color(0.55, 0.8, 0.92))
	draw_rect(paper.grow(-10), Color(0.45, 0.3, 0.18), false, 4.0)
	var u := minf(s.x, s.y * 1.8)
	var lit_pts: Array = []
	for isl in ISLANDS:
		var c: Vector2 = Vector2(isl["pos"].x * s.x, isl["pos"].y * s.y)
		var lit := bool(lights.get(isl["key"], false))
		if lit:
			lit_pts.append(c)
	# Işık Yolu: dotted golden line between lit islands
	for i in range(lit_pts.size() - 1):
		var a: Vector2 = lit_pts[i]
		var b: Vector2 = lit_pts[i + 1]
		var n := int(a.distance_to(b) / 18.0)
		for k in n:
			draw_circle(a.lerp(b, (float(k) + 0.5) / float(n)), 4.0, Color(1.0, 0.85, 0.2))
	for isl in ISLANDS:
		var c2: Vector2 = Vector2(isl["pos"].x * s.x, isl["pos"].y * s.y)
		var have := pieces.has(int(isl["piece"]))
		var col: Color = isl["col"] if have else Color(0.72, 0.72, 0.72)
		_blob(c2, float(isl["r"]) * u, col, int(isl["piece"]))
		if not have:
			draw_string(get_theme_default_font(), c2 + Vector2(-12, 14), "?", HORIZONTAL_ALIGNMENT_CENTER, -1, 44,
				Color(0.35, 0.35, 0.4))
		var lc := c2 + Vector2(float(isl["r"]) * u * 0.55, -float(isl["r"]) * u * 0.35)
		draw_rect(Rect2(lc + Vector2(-5, -6), Vector2(10, 24)), Color(0.95, 0.95, 0.95) if have else Color(0.6, 0.6, 0.6))
		draw_rect(Rect2(lc + Vector2(-5, 2), Vector2(10, 5)), Color(0.9, 0.25, 0.2) if have else Color(0.5, 0.5, 0.5))
		if bool(lights.get(isl["key"], false)):
			draw_circle(lc + Vector2(0, -12), 16.0, Color(1.0, 0.9, 0.3, 0.35))
			_star(lc + Vector2(0, -12), 12.0, Color(1.0, 0.85, 0.15))
	if pieces.has(1) and pieces.has(2) and pieces.has(3):
		var c4 := Vector2(0.9 * s.x, 0.7 * s.y)
		_blob(c4, 0.07 * u, Color(0.3, 0.45, 0.55, 0.55), 7)
		draw_string(get_theme_default_font(), c4 + Vector2(-48, 52), "Yakında", HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
			Color(0.2, 0.3, 0.4))
