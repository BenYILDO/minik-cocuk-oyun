extends Control
## Little vector pictures for the store (drawn with _draw, no PNG files): gem, hats, cars, sail, cat, packs, film.
##   StoreArt.make("gem", 52)            -> Control (square)
##   StoreArt.tile("cat", 140, col)  -> rounded soft tile with the picture inside
## Reading-free: every card shows a picture first.

const SELF_PATH := "res://scripts/features/store/store_art.gd"

const RAINBOW: Array[Color] = [Color(0.95, 0.2, 0.22), Color(1.0, 0.55, 0.12), Color(1.0, 0.85, 0.15),
	Color(0.3, 0.8, 0.35), Color(0.25, 0.55, 0.95), Color(0.65, 0.4, 0.95)]
const OUT := Color(0.16, 0.12, 0.3)

var kind: String = "gem"


static func make(art_kind: String, s: float = 64.0) -> Control:
	var c: Control = (load(SELF_PATH) as GDScript).new()
	c.kind = art_kind
	c.custom_minimum_size = Vector2(s, s)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


static func tile(art_kind: String, s: float, col: Color) -> PanelContainer:
	var t := PanelContainer.new()
	t.add_theme_stylebox_override("panel", UI.make_style(col.lerp(Color.WHITE, 0.62), int(s * 0.18), col.lerp(Color.WHITE, 0.2), 3, 0, 0))
	t.custom_minimum_size = Vector2(s, s)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var m := MarginContainer.new()
	var pad := int(s * 0.06)
	for k in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		m.add_theme_constant_override(k, pad)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var a := make(art_kind, s - pad * 2.0)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.add_child(a)
	t.add_child(m)
	return t


func _draw() -> void:
	var s := minf(size.x, size.y)
	if s <= 1.0:
		return
	var o := (size - Vector2(s, s)) * 0.5
	var f := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	match kind:
		"gem":
			_gem(f, 0.5, 0.5, 1.0)
		"gems_1":
			_gem(f, 0.5, 0.52, 0.95)
		"gems_2":
			_gem(f, 0.32, 0.6, 0.62)
			_gem(f, 0.66, 0.46, 0.8)
		"gems_3":
			_gem(f, 0.3, 0.66, 0.55)
			_gem(f, 0.7, 0.66, 0.55)
			_gem(f, 0.5, 0.4, 0.78)
		"hat_captain":
			_hat_captain(f, s)
		"hat_crown":
			_hat_crown(f, s)
		"car_rainbow":
			_car(f, s, false)
		"car_legend":
			_car(f, s, true)
		"sail_rainbow":
			_sail(f, s)
		"cat":
			_cat(f, s)
		"rabbit":
			_rabbit(f, s)
		"pony":
			_pony(f, s)
		"golden_can":
			_golden_can(f, s)
		"golden_rod":
			_golden_rod(f, s)
		"golden_bucket":
			_golden_bucket(f, s)
		"plots":
			_plots(f, s)
		"barn":
			_barn(f, s)
		"fountain":
			_fountain(f, s)
		"family":
			_family(f, s)
		"film":
			_film(f, s)
		"hanger":
			_hanger(f, s)
		_:
			_gem(f, 0.5, 0.5, 1.0)


# ---------------------------------------------------------------- helpers
func _pts(f: Callable, arr: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in arr:
		out.append(f.call(float(p[0]), float(p[1])))
	return out


func _poly(f: Callable, arr: Array, col: Color, s: float, outline: bool = true) -> void:
	var pts := _pts(f, arr)
	draw_colored_polygon(pts, col)
	if outline:
		var l := pts.duplicate()
		l.append(pts[0])
		draw_polyline(l, OUT, maxf(2.0, s * 0.025), true)


func _circle(f: Callable, x: float, y: float, r: float, col: Color, s: float, outline: bool = false) -> void:
	var c: Vector2 = f.call(x, y)
	draw_circle(c, r * s, col)
	if outline:
		draw_arc(c, r * s, 0.0, TAU, 24, OUT, maxf(2.0, s * 0.025), true)


func _gem(f: Callable, cx: float, cy: float, k: float) -> void:
	var g := func(x: float, y: float) -> Vector2: return f.call(cx + (x - 0.5) * k, cy + (y - 0.5) * k)
	var s := minf(size.x, size.y) * k
	_poly(g, [[0.27, 0.2], [0.73, 0.2], [0.62, 0.42], [0.38, 0.42]], Color(0.78, 0.97, 1.0), s)
	_poly(g, [[0.27, 0.2], [0.38, 0.42], [0.06, 0.42]], Color(0.45, 0.85, 1.0), s)
	_poly(g, [[0.73, 0.2], [0.94, 0.42], [0.62, 0.42]], Color(0.3, 0.7, 1.0), s)
	_poly(g, [[0.06, 0.42], [0.38, 0.42], [0.5, 0.93]], Color(0.18, 0.55, 0.95), s)
	_poly(g, [[0.38, 0.42], [0.62, 0.42], [0.5, 0.93]], Color(0.3, 0.72, 1.0), s)
	_poly(g, [[0.62, 0.42], [0.94, 0.42], [0.5, 0.93]], Color(0.12, 0.42, 0.85), s)
	var sp: Vector2 = g.call(0.3, 0.3)
	draw_circle(sp, s * 0.03, Color(1, 1, 1, 0.95))


func _star_pts(f: Callable, cx: float, cy: float, r: float) -> Array:
	var a: Array = []
	for i in 10:
		var ang := -PI * 0.5 + float(i) * PI / 5.0
		var rr := r if i % 2 == 0 else r * 0.45
		a.append([cx + cos(ang) * rr, cy + sin(ang) * rr])
	return a


func _hat_captain(f: Callable, s: float) -> void:
	var navy := Color(0.12, 0.2, 0.5)
	_poly(f, [[0.24, 0.6], [0.76, 0.6], [0.7, 0.24], [0.3, 0.24]], navy, s)
	var top := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		top.append(f.call(0.5 + cos(a) * 0.2, 0.24 + sin(a) * 0.06))
	draw_colored_polygon(top, Color(0.2, 0.32, 0.7))
	_poly(f, [[0.24, 0.5], [0.76, 0.5], [0.76, 0.6], [0.24, 0.6]], Color.WHITE, s)
	_poly(f, [[0.14, 0.6], [0.86, 0.6], [0.8, 0.72], [0.2, 0.72]], Color(0.08, 0.12, 0.3), s)
	_circle(f, 0.5, 0.38, 0.07, Color(1.0, 0.82, 0.2), s, true)
	_poly(f, [[0.495, 0.43], [0.505, 0.43], [0.505, 0.47], [0.495, 0.47]], Color(1.0, 0.82, 0.2), s, false)


func _hat_crown(f: Callable, s: float) -> void:
	var gold := Color(1.0, 0.8, 0.15)
	_poly(f, [[0.14, 0.72], [0.14, 0.3], [0.32, 0.5], [0.5, 0.2], [0.68, 0.5], [0.86, 0.3], [0.86, 0.72]], gold, s)
	_poly(f, [[0.14, 0.62], [0.86, 0.62], [0.86, 0.72], [0.14, 0.72]], Color(1.0, 0.65, 0.1), s)
	_circle(f, 0.14, 0.3, 0.05, Color(0.95, 0.2, 0.25), s, true)
	_circle(f, 0.5, 0.2, 0.055, Color(0.25, 0.55, 0.95), s, true)
	_circle(f, 0.86, 0.3, 0.05, Color(0.3, 0.8, 0.35), s, true)
	_circle(f, 0.32, 0.67, 0.035, Color(0.95, 0.2, 0.25), s)
	_circle(f, 0.5, 0.67, 0.035, Color(0.25, 0.55, 0.95), s)
	_circle(f, 0.68, 0.67, 0.035, Color(0.3, 0.8, 0.35), s)


func _car(f: Callable, s: float, legend: bool) -> void:
	# wing (legend only)
	if legend:
		_poly(f, [[0.8, 0.3], [0.97, 0.3], [0.97, 0.36], [0.8, 0.36]], Color(1.0, 0.8, 0.15), s)
		_poly(f, [[0.85, 0.36], [0.88, 0.36], [0.88, 0.5], [0.85, 0.5]], Color(0.3, 0.3, 0.35), s, false)
	# cabin
	_poly(f, [[0.28, 0.48], [0.38, 0.26], [0.66, 0.26], [0.76, 0.48]], Color(0.6, 0.85, 1.0), s)
	# body
	if legend:
		_poly(f, [[0.06, 0.74], [0.06, 0.5], [0.94, 0.5], [0.94, 0.74]], Color(0.45, 0.25, 0.9), s)
		_poly(f, [[0.06, 0.6], [0.94, 0.6], [0.94, 0.65], [0.06, 0.65]], Color(1.0, 0.8, 0.15), s, false)
		_poly(f, _star_pts(f, 0.5, 0.6, 0.12), Color(1.0, 0.85, 0.2), s)
	else:
		var y0 := 0.5
		var hh := 0.24 / 6.0
		for i in 6:
			var y: float = y0 + hh * float(i)
			draw_colored_polygon(_pts(f, [[0.06, y], [0.94, y], [0.94, y + hh + 0.002], [0.06, y + hh + 0.002]]), RAINBOW[i])
		var l := _pts(f, [[0.06, 0.5], [0.94, 0.5], [0.94, 0.74], [0.06, 0.74], [0.06, 0.5]])
		draw_polyline(l, OUT, maxf(2.0, s * 0.025), true)
	_circle(f, 0.26, 0.76, 0.12, Color(0.15, 0.15, 0.2), s, true)
	_circle(f, 0.74, 0.76, 0.12, Color(0.15, 0.15, 0.2), s, true)
	_circle(f, 0.26, 0.76, 0.05, Color(0.8, 0.8, 0.85), s)
	_circle(f, 0.74, 0.76, 0.05, Color(0.8, 0.8, 0.85), s)
	if legend:
		# sparkles
		_poly(f, _star_pts(f, 0.16, 0.22, 0.07), Color(1.0, 0.9, 0.4), s, false)
		_poly(f, _star_pts(f, 0.62, 0.12, 0.05), Color(1.0, 0.9, 0.4), s, false)


func _sail(f: Callable, s: float) -> void:
	# hull
	_poly(f, [[0.1, 0.7], [0.9, 0.7], [0.76, 0.9], [0.26, 0.9]], Color(0.92, 0.3, 0.3), s)
	_poly(f, [[0.1, 0.7], [0.9, 0.7], [0.88, 0.75], [0.12, 0.75]], Color.WHITE, s, false)
	# rainbow sail: horizontal bands clipped to the triangle (0.54,0.14)-(0.54,0.66)-(0.9,0.66)
	var y_top := 0.14
	var y_bot := 0.66
	var hh := (y_bot - y_top) / 6.0
	for i in 6:
		var ya: float = y_top + hh * float(i)
		var yb: float = ya + hh
		var xa: float = 0.54 + (ya - y_top) / (y_bot - y_top) * 0.36
		var xb: float = 0.54 + (yb - y_top) / (y_bot - y_top) * 0.36
		draw_colored_polygon(_pts(f, [[0.54, ya], [xa, ya], [xb, yb + 0.002], [0.54, yb + 0.002]]), RAINBOW[i])
	var tri := _pts(f, [[0.54, 0.14], [0.9, 0.66], [0.54, 0.66], [0.54, 0.14]])
	draw_polyline(tri, OUT, maxf(2.0, s * 0.025), true)
	# small left jib
	_poly(f, [[0.46, 0.26], [0.46, 0.66], [0.2, 0.66]], Color(1.0, 0.95, 0.8), s)
	draw_line(f.call(0.5, 0.1), f.call(0.5, 0.7), Color(0.55, 0.35, 0.2), maxf(3.0, s * 0.035), true)
	_poly(f, [[0.5, 0.06], [0.64, 0.1], [0.5, 0.14]], Color(1.0, 0.8, 0.2), s, false)


func _cat(f: Callable, s: float) -> void:
	var fur := Color(0.98, 0.97, 0.95)
	var gray := Color(0.62, 0.63, 0.7)
	var pink := Color(1.0, 0.65, 0.72)
	_poly(f, [[0.2, 0.42], [0.24, 0.1], [0.46, 0.28]], gray, s)
	_poly(f, [[0.8, 0.42], [0.76, 0.1], [0.54, 0.28]], gray, s)
	_poly(f, [[0.26, 0.36], [0.28, 0.18], [0.4, 0.29]], pink, s, false)
	_poly(f, [[0.74, 0.36], [0.72, 0.18], [0.6, 0.29]], pink, s, false)
	_circle(f, 0.5, 0.56, 0.31, fur, s, true)
	# gray forehead patch
	var patch := PackedVector2Array()
	for i in 16:
		var a := PI + PI * float(i) / 15.0
		patch.append(f.call(0.5 + cos(a) * 0.16, 0.37 + sin(a) * 0.11))
	draw_colored_polygon(patch, gray)
	_circle(f, 0.37, 0.54, 0.055, Color(0.2, 0.55, 0.9), s)
	_circle(f, 0.63, 0.54, 0.055, Color(0.2, 0.55, 0.9), s)
	_circle(f, 0.37, 0.54, 0.028, OUT, s)
	_circle(f, 0.63, 0.54, 0.028, OUT, s)
	_circle(f, 0.385, 0.525, 0.014, Color.WHITE, s)
	_circle(f, 0.645, 0.525, 0.014, Color.WHITE, s)
	_poly(f, [[0.46, 0.62], [0.54, 0.62], [0.5, 0.67]], pink, s, false)
	var lw := maxf(2.0, s * 0.02)
	draw_line(f.call(0.5, 0.67), f.call(0.44, 0.72), OUT, lw, true)
	draw_line(f.call(0.5, 0.67), f.call(0.56, 0.72), OUT, lw, true)
	for sy in [0.6, 0.66]:
		draw_line(f.call(0.3, sy), f.call(0.12, sy - 0.03 + (sy - 0.6)), OUT, lw * 0.7, true)
		draw_line(f.call(0.7, sy), f.call(0.88, sy - 0.03 + (sy - 0.6)), OUT, lw * 0.7, true)
	_circle(f, 0.28, 0.65, 0.05, Color(1.0, 0.7, 0.75, 0.7), s)
	_circle(f, 0.72, 0.65, 0.05, Color(1.0, 0.7, 0.75, 0.7), s)
	# red collar with a bell
	_poly(f, [[0.27, 0.8], [0.73, 0.8], [0.7, 0.87], [0.3, 0.87]], Color(0.92, 0.2, 0.25), s)
	_circle(f, 0.5, 0.9, 0.05, Color(1.0, 0.82, 0.2), s, true)


func _family(f: Callable, s: float) -> void:
	var red := Color(0.95, 0.28, 0.4)
	_circle(f, 0.36, 0.36, 0.19, red, s)
	_circle(f, 0.64, 0.36, 0.19, red, s)
	_poly(f, [[0.18, 0.44], [0.82, 0.44], [0.5, 0.86]], red, s, false)
	_circle(f, 0.36, 0.3, 0.04, Color(1, 1, 1, 0.7), s)
	_poly(f, _star_pts(f, 0.8, 0.2, 0.15), Color(1.0, 0.85, 0.2), s)


func _film(f: Callable, s: float) -> void:
	_poly(f, [[0.1, 0.24], [0.9, 0.24], [0.9, 0.76], [0.1, 0.76]], Color(0.2, 0.22, 0.4), s)
	for i in 4:
		var x := 0.16 + 0.2 * float(i)
		draw_rect(Rect2(f.call(x, 0.28), Vector2(0.09, 0.07) * s), Color(0.9, 0.9, 1.0))
		draw_rect(Rect2(f.call(x, 0.65), Vector2(0.09, 0.07) * s), Color(0.9, 0.9, 1.0))
	_poly(f, [[0.42, 0.4], [0.42, 0.6], [0.62, 0.5]], Color.WHITE, s, false)


func _hanger(f: Callable, s: float) -> void:
	var lw := maxf(3.0, s * 0.06)
	# hook: a small arc over the neck, then the two slanted arms and the bar
	var hook := PackedVector2Array()
	for i in 14:
		var a := PI * 1.15 + PI * 1.45 * float(i) / 13.0
		hook.append(f.call(0.5 + cos(a) * 0.1, 0.24 + sin(a) * 0.1))
	draw_polyline(hook, Color(0.95, 0.95, 1.0), lw, true)
	draw_line(f.call(0.5, 0.34), f.call(0.5, 0.46), Color(0.95, 0.95, 1.0), lw, true)
	draw_line(f.call(0.5, 0.46), f.call(0.1, 0.78), Color(0.95, 0.95, 1.0), lw, true)
	draw_line(f.call(0.5, 0.46), f.call(0.9, 0.78), Color(0.95, 0.95, 1.0), lw, true)
	draw_line(f.call(0.1, 0.78), f.call(0.9, 0.78), Color(0.95, 0.95, 1.0), lw, true)


const GOLD := Color(1.0, 0.8, 0.15)
const GOLD_D := Color(0.85, 0.6, 0.08)


func _rabbit(f: Callable, s: float) -> void:
	var tan := Color(0.8, 0.62, 0.44)
	var cream := Color(0.99, 0.94, 0.86)
	var pink := Color(1.0, 0.7, 0.75)
	_poly(f, [[0.3, 0.46], [0.27, 0.06], [0.45, 0.1], [0.47, 0.42]], tan, s)
	_poly(f, [[0.7, 0.46], [0.73, 0.06], [0.55, 0.1], [0.53, 0.42]], tan, s)
	_poly(f, [[0.33, 0.4], [0.31, 0.14], [0.42, 0.16], [0.43, 0.38]], pink, s, false)
	_poly(f, [[0.67, 0.4], [0.69, 0.14], [0.58, 0.16], [0.57, 0.38]], pink, s, false)
	_circle(f, 0.5, 0.62, 0.3, tan, s, true)
	_circle(f, 0.5, 0.74, 0.15, cream, s)
	_circle(f, 0.36, 0.58, 0.05, OUT, s)
	_circle(f, 0.64, 0.58, 0.05, OUT, s)
	_circle(f, 0.375, 0.565, 0.015, Color.WHITE, s)
	_circle(f, 0.655, 0.565, 0.015, Color.WHITE, s)
	_poly(f, [[0.46, 0.68], [0.54, 0.68], [0.5, 0.73]], pink, s, false)
	var lw := maxf(2.0, s * 0.02)
	draw_line(f.call(0.5, 0.73), f.call(0.45, 0.78), OUT, lw, true)
	draw_line(f.call(0.5, 0.73), f.call(0.55, 0.78), OUT, lw, true)
	_circle(f, 0.27, 0.7, 0.045, Color(1.0, 0.7, 0.75, 0.7), s)
	_circle(f, 0.73, 0.7, 0.045, Color(1.0, 0.7, 0.75, 0.7), s)


func _pony(f: Callable, s: float) -> void:
	var coat := Color(0.98, 0.93, 0.86)
	var mane := Color(0.72, 0.52, 0.92)
	var pink := Color(1.0, 0.7, 0.75)
	# mane behind the head, ears, face with a long muzzle, forelock and a star
	_poly(f, [[0.16, 0.3], [0.2, 0.82], [0.5, 0.96], [0.8, 0.82], [0.84, 0.3], [0.5, 0.08]], mane, s)
	_poly(f, [[0.26, 0.34], [0.26, 0.06], [0.42, 0.24]], coat, s)
	_poly(f, [[0.74, 0.34], [0.74, 0.06], [0.58, 0.24]], coat, s)
	_poly(f, [[0.3, 0.3], [0.3, 0.14], [0.38, 0.25]], pink, s, false)
	_poly(f, [[0.7, 0.3], [0.7, 0.14], [0.62, 0.25]], pink, s, false)
	_poly(f, [[0.28, 0.3], [0.72, 0.3], [0.7, 0.62], [0.62, 0.9], [0.38, 0.9], [0.3, 0.62]], coat, s)
	_circle(f, 0.5, 0.78, 0.14, Color(1.0, 0.88, 0.85), s)
	_circle(f, 0.43, 0.8, 0.025, Color(0.6, 0.35, 0.4), s)
	_circle(f, 0.57, 0.8, 0.025, Color(0.6, 0.35, 0.4), s)
	_poly(f, [[0.3, 0.3], [0.7, 0.3], [0.62, 0.4], [0.5, 0.34], [0.38, 0.4]], mane, s)
	_circle(f, 0.38, 0.52, 0.05, OUT, s)
	_circle(f, 0.62, 0.52, 0.05, OUT, s)
	_circle(f, 0.395, 0.5, 0.014, Color.WHITE, s)
	_circle(f, 0.635, 0.5, 0.014, Color.WHITE, s)
	_poly(f, _star_pts(f, 0.5, 0.58, 0.05), Color(1, 1, 1), s, false)


func _golden_can(f: Callable, s: float) -> void:
	# spout + body + handle + sparkles
	_poly(f, [[0.2, 0.34], [0.34, 0.5], [0.3, 0.56], [0.14, 0.38]], GOLD_D, s)
	_poly(f, [[0.1, 0.2], [0.24, 0.3], [0.2, 0.36], [0.06, 0.26]], GOLD, s)
	_poly(f, [[0.3, 0.4], [0.76, 0.4], [0.8, 0.86], [0.26, 0.86]], GOLD, s)
	_poly(f, [[0.3, 0.4], [0.4, 0.4], [0.38, 0.86], [0.26, 0.86]], Color(1.0, 0.92, 0.5), s, false)
	draw_arc(f.call(0.78, 0.52), 0.14 * s, -PI * 0.5, PI * 0.5, 14, OUT, maxf(3.0, s * 0.05), true)
	draw_arc(f.call(0.78, 0.52), 0.14 * s, -PI * 0.5, PI * 0.5, 14, GOLD_D, maxf(2.0, s * 0.03), true)
	for dx in [0.0, 0.07, 0.14]:
		_circle(f, 0.08 + dx, 0.34 + dx * 0.9, 0.02, Color(0.4, 0.75, 1.0), s)
	_poly(f, _star_pts(f, 0.62, 0.2, 0.1), Color(1.0, 0.95, 0.5), s)


func _golden_rod(f: Callable, s: float) -> void:
	var lw := maxf(3.0, s * 0.05)
	draw_line(f.call(0.18, 0.88), f.call(0.78, 0.14), OUT, lw + 3.0, true)
	draw_line(f.call(0.18, 0.88), f.call(0.78, 0.14), GOLD, lw, true)
	draw_line(f.call(0.78, 0.14), f.call(0.88, 0.4), Color(0.9, 0.9, 1.0), maxf(2.0, s * 0.02), true)
	_circle(f, 0.28, 0.76, 0.07, GOLD_D, s, true)
	# fish on the hook
	_poly(f, [[0.78, 0.5], [0.9, 0.44], [0.98, 0.56], [0.9, 0.68], [0.78, 0.62]], Color(1.0, 0.55, 0.25), s)
	_poly(f, [[0.98, 0.56], [1.0, 0.46], [1.0, 0.66]], Color(1.0, 0.55, 0.25), s, false)
	_circle(f, 0.84, 0.54, 0.02, OUT, s)
	_poly(f, _star_pts(f, 0.32, 0.22, 0.1), Color(1.0, 0.95, 0.5), s)


func _golden_bucket(f: Callable, s: float) -> void:
	draw_arc(f.call(0.5, 0.36), 0.3 * s, PI, TAU, 18, OUT, maxf(3.0, s * 0.05), true)
	_poly(f, [[0.2, 0.36], [0.8, 0.36], [0.7, 0.9], [0.3, 0.9]], GOLD, s)
	_poly(f, [[0.2, 0.36], [0.8, 0.36], [0.79, 0.44], [0.21, 0.44]], GOLD_D, s)
	_poly(f, [[0.26, 0.46], [0.36, 0.46], [0.4, 0.88], [0.33, 0.88]], Color(1.0, 0.92, 0.5), s, false)
	# milk + egg inside
	_circle(f, 0.4, 0.34, 0.07, Color(1.0, 0.95, 0.85), s, true)
	_circle(f, 0.58, 0.33, 0.07, Color(0.95, 0.95, 1.0), s, true)
	_poly(f, _star_pts(f, 0.78, 0.18, 0.09), Color(1.0, 0.95, 0.5), s)


func _plots(f: Callable, s: float) -> void:
	var soil := Color(0.5, 0.33, 0.18)
	_poly(f, [[0.08, 0.5], [0.46, 0.5], [0.46, 0.86], [0.08, 0.86]], soil, s)
	_poly(f, [[0.54, 0.5], [0.92, 0.5], [0.92, 0.86], [0.54, 0.86]], soil, s)
	for x in [0.27, 0.73]:
		draw_line(f.call(x, 0.7), f.call(x, 0.52), Color(0.3, 0.7, 0.3), maxf(3.0, s * 0.04), true)
		_circle(f, x - 0.06, 0.52, 0.06, Color(0.4, 0.8, 0.35), s)
		_circle(f, x + 0.06, 0.52, 0.06, Color(0.4, 0.8, 0.35), s)
	draw_line(f.call(0.5, 0.18), f.call(0.5, 0.42), Color(0.2, 0.7, 0.3), maxf(4.0, s * 0.07), true)
	draw_line(f.call(0.38, 0.3), f.call(0.62, 0.3), Color(0.2, 0.7, 0.3), maxf(4.0, s * 0.07), true)


func _barn(f: Callable, s: float) -> void:
	var red := Color(0.85, 0.25, 0.22)
	_poly(f, [[0.12, 0.88], [0.12, 0.42], [0.5, 0.16], [0.88, 0.42], [0.88, 0.88]], red, s)
	_poly(f, [[0.38, 0.88], [0.38, 0.58], [0.62, 0.58], [0.62, 0.88]], Color(0.95, 0.92, 0.85), s)
	draw_line(f.call(0.38, 0.58), f.call(0.62, 0.88), red, maxf(2.0, s * 0.02), true)
	draw_line(f.call(0.62, 0.58), f.call(0.38, 0.88), red, maxf(2.0, s * 0.02), true)
	_circle(f, 0.5, 0.38, 0.06, Color(0.95, 0.92, 0.85), s, true)
	_poly(f, [[0.8, 0.08], [0.82, 0.18], [0.92, 0.18], [0.84, 0.24], [0.87, 0.34], [0.8, 0.28], [0.73, 0.34], [0.76, 0.24], [0.68, 0.18], [0.78, 0.18]], GOLD, s, false)


func _fountain(f: Callable, s: float) -> void:
	var stone := Color(0.82, 0.82, 0.86)
	var water := Color(0.35, 0.7, 0.98)
	_poly(f, [[0.1, 0.68], [0.9, 0.68], [0.8, 0.9], [0.2, 0.9]], stone, s)
	_poly(f, [[0.14, 0.66], [0.86, 0.66], [0.8, 0.74], [0.2, 0.74]], water, s, false)
	_poly(f, [[0.46, 0.68], [0.54, 0.68], [0.52, 0.4], [0.48, 0.4]], stone, s)
	_poly(f, [[0.3, 0.42], [0.7, 0.42], [0.62, 0.5], [0.38, 0.5]], stone, s)
	draw_line(f.call(0.5, 0.4), f.call(0.5, 0.2), water, maxf(3.0, s * 0.05), true)
	for dx in [-0.18, 0.18]:
		_circle(f, 0.5 + dx, 0.3 + absf(dx) * 0.2, 0.03, water, s)
	# flower arch hint
	_circle(f, 0.16, 0.5, 0.05, Color(0.95, 0.3, 0.4), s)
	_circle(f, 0.84, 0.5, 0.05, Color(1.0, 0.6, 0.75), s)
