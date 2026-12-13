extends RefCounted
## Procedural fish pictures (no PNG assets, so nothing to import). Icons.tex("fish_<id>") and Icons.tex("fishsil_<id>")
## (dark silhouette for undiscovered fish) call texture() here. Textures are cached.
## const FishArt := preload("res://scripts/features/harbor/fish_art.gd")

const HarborData := preload("res://scripts/features/harbor/harbor_data.gd")
const SIZE := 96

static var _cache: Dictionary = {}


static func texture(fish: String, silhouette: bool = false) -> Texture2D:
	var key := ("sil_" if silhouette else "") + fish
	if _cache.has(key):
		return _cache[key]
	if not HarborData.FISH.has(fish):
		_cache[key] = null
		return null
	var f: Dictionary = HarborData.FISH[fish]
	var img := _draw(str(f["kind"]), f["c1"], f["c2"], silhouette)
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t


static func _ell(u: float, v: float, cx: float, cy: float, rx: float, ry: float) -> bool:
	var a := (u - cx) / rx
	var b := (v - cy) / ry
	return a * a + b * b <= 1.0


static func _tri(px: float, py: float, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1 := (px - b.x) * (a.y - b.y) - (a.x - b.x) * (py - b.y)
	var d2 := (px - c.x) * (b.y - c.y) - (b.x - c.x) * (py - c.y)
	var d3 := (px - a.x) * (c.y - a.y) - (c.x - a.x) * (py - a.y)
	var neg := d1 < 0.0 or d2 < 0.0 or d3 < 0.0
	var pos := d1 > 0.0 or d2 > 0.0 or d3 > 0.0
	return not (neg and pos)


## Color at (u, v) in 0..1 (y down, fish faces right); alpha 0 = outside.
static func _sample(kind: String, u: float, v: float, c1: Color, c2: Color) -> Color:
	var dark := c1.darkened(0.25)
	var none := Color(0, 0, 0, 0)
	var eye_w := Color(1, 1, 1)
	var eye_p := Color(0.1, 0.1, 0.15)
	match kind:
		"fish", "flat", "sword":
			var cx := 0.5
			var rx := 0.3
			var ry := 0.19
			var ex := 0.67
			var ey := 0.45
			if kind == "flat":
				rx = 0.32
				ry = 0.28
				ey = 0.38
			elif kind == "sword":
				cx = 0.42
				rx = 0.27
				ry = 0.13
				ex = 0.55
			var tail_x := cx - rx + 0.06
			# eye
			if _ell(u, v, ex, ey, 0.05, 0.05):
				return eye_p if _ell(u, v, ex + 0.012, ey, 0.026, 0.026) else eye_w
			if kind == "sword" and u > cx + rx - 0.04 and u < 0.97 and absf(v - 0.5) < 0.03 * (1.0 - (u - 0.65) / 0.4) + 0.006:
				return Color(0.8, 0.85, 0.95)
			if _ell(u, v, cx, 0.5, rx, ry):
				if kind == "flat" and (_ell(u, v, 0.45, 0.55, 0.04, 0.04) or _ell(u, v, 0.58, 0.62, 0.035, 0.035) or _ell(u, v, 0.36, 0.45, 0.03, 0.03)):
					return c2
				if v > 0.5 + ry * 0.25 and kind != "flat":
					return c2
				if kind == "fish" and absf(u - (cx + 0.02)) < 0.012 and v < 0.5:
					return dark
				return c1
			if _tri(u, v, Vector2(tail_x, 0.5), Vector2(tail_x - 0.17, 0.5 - ry * 1.05), Vector2(tail_x - 0.17, 0.5 + ry * 1.05)):
				return dark
			if kind != "flat" and _tri(u, v, Vector2(cx - 0.1, 0.5 - ry + 0.03), Vector2(cx + 0.1, 0.5 - ry + 0.03), Vector2(cx - 0.02, 0.5 - ry - 0.13)):
				return dark
			if kind != "flat" and _tri(u, v, Vector2(cx - 0.02, 0.5 + ry - 0.03), Vector2(cx + 0.08, 0.5 + ry - 0.03), Vector2(cx - 0.04, 0.5 + ry + 0.1)):
				return c2
		"octopus":
			if _ell(u, v, 0.42, 0.37, 0.06, 0.06):
				return eye_p if _ell(u, v, 0.43, 0.39, 0.03, 0.03) else eye_w
			if _ell(u, v, 0.58, 0.37, 0.06, 0.06):
				return eye_p if _ell(u, v, 0.59, 0.39, 0.03, 0.03) else eye_w
			if _ell(u, v, 0.5, 0.36, 0.25, 0.26):
				return c1
			for i in 4:
				var tx := 0.28 + 0.147 * i
				var wob := 0.04 * sin(v * 18.0 + i)
				if _ell(u - wob, v, tx, 0.72, 0.075, 0.2):
					return c2 if v > 0.78 and fmod(v * 20.0, 2.0) < 1.0 else c1
		"crab":
			if _ell(u, v, 0.42, 0.34, 0.035, 0.07) or _ell(u, v, 0.58, 0.34, 0.035, 0.07):
				return eye_w
			for sxi in 2:
				var sx: float = -1.0 if sxi == 0 else 1.0
				var cxc: float = 0.5 + sx * 0.3
				if _ell(u, v, cxc, 0.33, 0.1, 0.1) and not (absf(u - cxc) < 0.025 and v < 0.28):
					return c1
				if _ell(u, v, 0.5 + sx * 0.2, 0.5, 0.1, 0.05):
					return dark
				for k in 3:
					if _ell(u, v, 0.5 + sx * (0.24 + 0.05 * k), 0.68 + 0.05 * k, 0.07, 0.025):
						return dark
			if _ell(u, v, 0.5, 0.58, 0.26, 0.17):
				return c2 if v > 0.62 else c1
		"star":
			var du := u - 0.5
			var dv := v - 0.52
			var r := sqrt(du * du + dv * dv)
			var ang := atan2(dv, du) + PI * 0.5
			var big := 0.16 + 0.28 * pow(absf(cos(2.5 * ang)), 2.5)
			if r <= big:
				if _ell(u, v, 0.43, 0.5, 0.035, 0.035) or _ell(u, v, 0.57, 0.5, 0.035, 0.035):
					return eye_p
				return c2 if r < 0.1 or fmod(r * 30.0, 2.0) < 0.5 else c1
		"boot":
			if u > 0.3 and u < 0.52 and v > 0.12 and v < 0.7:
				return c2 if v < 0.24 else c1
			if _ell(u, v, 0.55, 0.7, 0.3, 0.14) and v > 0.56:
				return dark if v > 0.78 else c1
			if u > 0.3 and u < 0.6 and v >= 0.56 and v <= 0.82:
				return dark if v > 0.78 else c1
	return none


static func _draw(kind: String, c1: Color, c2: Color, silhouette: bool) -> Image:
	var n := SIZE
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var px: Array = []
	px.resize(n * n)
	var inv := 1.0 / float(n)
	var sil := Color(0.16, 0.22, 0.34, 0.92)
	for y in n:
		for x in n:
			var c := _sample(kind, (x + 0.5) * inv, (y + 0.5) * inv, c1, c2)
			if silhouette and c.a > 0.0:
				c = sil
			px[y * n + x] = c
	var edge := sil if silhouette else c1.darkened(0.6)
	var offs: Array = [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]
	for y in n:
		for x in n:
			var c: Color = px[y * n + x]
			if c.a > 0.0:
				img.set_pixel(x, y, c)
				continue
			for o in offs:
				var xx: int = x + o.x
				var yy: int = y + o.y
				if xx >= 0 and yy >= 0 and xx < n and yy < n and (px[yy * n + xx] as Color).a > 0.0:
					img.set_pixel(x, y, edge)
					break
	img.generate_mipmaps()
	return img
