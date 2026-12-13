extends RefCounted
## Procedural 128 px icons for boat parts ("bp_<id>" in Icons.tex): wood, rope, nails, oar, paint, sail, bow, lamp.
## Simple flat shapes with a dark outline, matching the sticker-style PNG icons.

const S := 128
const OUT := Color(0.25, 0.17, 0.12)


static func texture(id: String) -> Texture2D:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match id:
		"wood":
			for k in 3:
				var y := 30 + k * 26
				_rect(img, 14 + k * 6, y, 100 - k * 6, 22, Color(0.85, 0.6, 0.34) if k % 2 == 0 else Color(0.74, 0.5, 0.28))
				_rect(img, 22 + k * 6, y + 9, 50, 3, Color(0.6, 0.4, 0.22), false)
		"rope":
			_ring(img, 64, 64, 48, 30, Color(0.93, 0.82, 0.5))
			_ring(img, 64, 64, 36, 30, Color(0.82, 0.68, 0.38), false)
			_ring(img, 64, 64, 22, 14, Color(0.93, 0.82, 0.5), false)
		"nails":
			_rect(img, 22, 50, 84, 52, Color(0.88, 0.3, 0.25))
			_rect(img, 30, 58, 68, 10, Color(0.98, 0.85, 0.3), false)
			for k in 4:
				_rect(img, 34 + k * 18, 16, 6, 40, Color(0.7, 0.72, 0.76))
				_rect(img, 28 + k * 18, 12, 18, 7, Color(0.62, 0.64, 0.68))
		"oar":
			_line(img, Vector2(24, 104), Vector2(86, 30), 8, Color(0.98, 0.8, 0.2))
			_disc(img, 92, 24, 18, Color(0.98, 0.8, 0.2))
			_line(img, Vector2(104, 104), Vector2(42, 30), 8, Color(0.9, 0.62, 0.15))
			_disc(img, 36, 24, 18, Color(0.9, 0.62, 0.15))
		"paint":
			_rect(img, 30, 44, 68, 66, Color(0.72, 0.74, 0.78))
			_rect(img, 26, 36, 76, 14, Color(0.2, 0.5, 0.95))
			_rect(img, 54, 50, 14, 30, Color(0.2, 0.5, 0.95), false)
			_ring(img, 64, 40, 40, 4, Color(0.4, 0.4, 0.45), false)
		"sail":
			_tri(img, Vector2(40, 14), Vector2(40, 100), Vector2(108, 100), Color(0.98, 0.97, 0.94))
			_rect(img, 34, 10, 7, 100, Color(0.55, 0.36, 0.2))
			_rect(img, 18, 104, 96, 12, Color(0.78, 0.55, 0.32))
		"bow":
			_tri(img, Vector2(16, 30), Vector2(16, 98), Vector2(112, 64), Color(0.62, 0.64, 0.7))
			_rect(img, 30, 58, 50, 10, Color(0.45, 0.47, 0.52), false)
		"lamp":
			_rect(img, 40, 36, 48, 64, Color(1.0, 0.86, 0.4))
			_rect(img, 34, 28, 60, 10, Color(0.22, 0.22, 0.26))
			_rect(img, 34, 98, 60, 10, Color(0.22, 0.22, 0.26))
			_ring(img, 64, 20, 12, 4, Color(0.22, 0.22, 0.26), false)
		_:
			_disc(img, 64, 64, 44, Color(0.6, 0.8, 1.0))
	return ImageTexture.create_from_image(img)


static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color, outline: bool = true) -> void:
	if outline:
		img.fill_rect(Rect2i(x - 3, y - 3, w + 6, h + 6), OUT)
	img.fill_rect(Rect2i(x, y, w, h), c)


static func _disc(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(cy - r - 3, cy + r + 4):
		for x in range(cx - r - 3, cx + r + 4):
			if x < 0 or y < 0 or x >= S or y >= S:
				continue
			var d := Vector2(x - cx, y - cy).length()
			if d <= r:
				img.set_pixel(x, y, c)
			elif d <= r + 3:
				img.set_pixel(x, y, OUT)


static func _ring(img: Image, cx: int, cy: int, r: int, w: int, c: Color, outline: bool = true) -> void:
	for y in range(cy - r - 3, cy + r + 4):
		for x in range(cx - r - 3, cx + r + 4):
			if x < 0 or y < 0 or x >= S or y >= S:
				continue
			var d := Vector2(x - cx, y - cy).length()
			if d <= r and d >= r - w:
				img.set_pixel(x, y, c)
			elif outline and (d <= r + 3 and d > r or d < r - w and d >= r - w - 3):
				img.set_pixel(x, y, OUT)


static func _line(img: Image, a: Vector2, b: Vector2, w: float, c: Color) -> void:
	for pass_i in 2:
		var ww := w + (3.0 if pass_i == 0 else 0.0)
		var col := OUT if pass_i == 0 else c
		var n := int(a.distance_to(b))
		for i in n + 1:
			var p := a.lerp(b, float(i) / maxf(1.0, n))
			for y in range(int(p.y - ww), int(p.y + ww) + 1):
				for x in range(int(p.x - ww), int(p.x + ww) + 1):
					if x >= 0 and y >= 0 and x < S and y < S and Vector2(x, y).distance_to(p) <= ww:
						img.set_pixel(x, y, col)


static func _tri(img: Image, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	var lo := Vector2(minf(a.x, minf(b.x, c.x)), minf(a.y, minf(b.y, c.y)))
	var hi := Vector2(maxf(a.x, maxf(b.x, c.x)), maxf(a.y, maxf(b.y, c.y)))
	for y in range(int(lo.y) - 3, int(hi.y) + 4):
		for x in range(int(lo.x) - 3, int(hi.x) + 4):
			if x < 0 or y < 0 or x >= S or y >= S:
				continue
			var p := Vector2(x, y)
			if Geometry2D.point_is_inside_triangle(p, a, b, c):
				img.set_pixel(x, y, col)
			elif _near_tri(p, a, b, c):
				img.set_pixel(x, y, OUT)


static func _near_tri(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	for e in [[a, b], [b, c], [c, a]]:
		if Geometry2D.get_closest_point_to_segment(p, e[0], e[1]).distance_to(p) <= 3.0:
			return true
	return false
