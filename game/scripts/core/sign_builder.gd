extends RefCounted
## Readable 3D signboards (static helpers). Use: const SignBuilder := preload("res://scripts/core/sign_builder.gd")
##   SignBuilder.make_board("TOHUM", 2.7, 0.9, {"icon": "seed_bag", "board": Color(...)})  -> Node3D
##   SignBuilder.make_post_sign("PARSEL 7", 1.6, 0.5, 1.0, {...})                         -> Node3D (post + board)
## Boards are centered on their origin, front faces local +Z, and are readable from the back too
## (a mirrored second label / icon on the back face). Text is bold, outlined, unshaded, alpha-cut.

const Props := preload("res://scripts/world/props.gd")
const Icons := preload("res://scripts/core/icons.gd")

const DARK := Color(0.16, 0.08, 0.04)

static var _font: Font = null
static var _mesh_cache: Dictionary = {}


static func font() -> Font:
	if _font == null:
		var fv := FontVariation.new()
		fv.base_font = ThemeDB.fallback_font
		fv.variation_embolden = 0.9
		_font = fv
	return _font


# ---------------------------------------------------------------- meshes
## Rounded rectangle prism centered on the origin (w x h, corner radius r, thickness depth along Z).
static func rounded_mesh(w: float, h: float, r: float, depth: float) -> ArrayMesh:
	var key := "%.3f|%.3f|%.3f|%.3f" % [w, h, r, depth]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	r = clampf(r, 0.001, minf(w, h) * 0.5)
	var pts: Array[Vector2] = []
	var seg := 6
	var corners := [Vector2(w * 0.5 - r, h * 0.5 - r), Vector2(-w * 0.5 + r, h * 0.5 - r),
		Vector2(-w * 0.5 + r, -h * 0.5 + r), Vector2(w * 0.5 - r, -h * 0.5 + r)]
	for ci in 4:
		var c: Vector2 = corners[ci]
		for k in seg + 1:
			var a := (float(ci) + float(k) / float(seg)) * PI * 0.5
			pts.append(c + Vector2(cos(a), sin(a)) * r)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zf := depth * 0.5
	var zb := -depth * 0.5
	var n := pts.size()
	for i in n:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		# Godot front faces are clockwise
		st.set_normal(Vector3(0, 0, 1))
		st.add_vertex(Vector3(0, 0, zf))
		st.add_vertex(Vector3(b.x, b.y, zf))
		st.add_vertex(Vector3(a.x, a.y, zf))
		st.set_normal(Vector3(0, 0, -1))
		st.add_vertex(Vector3(0, 0, zb))
		st.add_vertex(Vector3(a.x, a.y, zb))
		st.add_vertex(Vector3(b.x, b.y, zb))
		var nm := Vector3((b.y - a.y), (a.x - b.x), 0).normalized()
		st.set_normal(nm)
		st.add_vertex(Vector3(a.x, a.y, zf))
		st.add_vertex(Vector3(b.x, b.y, zb))
		st.add_vertex(Vector3(a.x, a.y, zb))
		st.add_vertex(Vector3(a.x, a.y, zf))
		st.add_vertex(Vector3(b.x, b.y, zf))
		st.add_vertex(Vector3(b.x, b.y, zb))
	var m := st.commit()
	_mesh_cache[key] = m
	return m


# ---------------------------------------------------------------- label / icon
## Bold outlined Label3D. `height` = line height in meters; shrinks to fit `max_w` (0 = no limit).
## Returns the front label; a mirrored copy for the back is added when `back` is true.
static func add_label(parent: Node3D, text: String, pos: Vector3, height: float, color: Color,
		max_w: float = 0.0, outline_col: Color = DARK, back: bool = true, font_size: int = 112,
		outline: int = 14) -> Label3D:
	var f := font()
	var ps := height / maxf(1.0, f.get_height(font_size))
	if max_w > 0.0:
		var wpx := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + outline * 2.0
		if wpx * ps > max_w:
			ps = max_w / wpx
	var front := _mk_label(text, color, outline_col, ps, font_size, outline)
	front.position = pos
	parent.add_child(front)
	if back:
		var bk := _mk_label(text, color, outline_col, ps, font_size, outline)
		bk.position = Vector3(pos.x, pos.y, -pos.z)
		bk.rotation.y = PI
		parent.add_child(bk)
	return front


static func _mk_label(text: String, color: Color, outline_col: Color, ps: float, font_size: int, outline: int) -> Label3D:
	var l := Label3D.new()
	l.font = font()
	l.text = text
	l.font_size = font_size
	l.pixel_size = ps
	l.modulate = color
	l.outline_modulate = outline_col
	l.outline_size = outline
	l.shaded = false
	l.double_sided = false
	l.no_depth_test = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return l


## Icon sprite (unshaded, alpha-cut). `size` = icon width in meters. Back copy added when `back`.
static func add_icon(parent: Node3D, icon_name: String, pos: Vector3, size: float, back: bool = true) -> Sprite3D:
	var t := Icons.tex(icon_name)
	if t == null:
		return null
	var front := _mk_icon(t, size)
	front.position = pos
	parent.add_child(front)
	if back:
		var bk := _mk_icon(t, size)
		bk.position = Vector3(pos.x, pos.y, -pos.z)
		bk.rotation.y = PI
		parent.add_child(bk)
	return front


static func _mk_icon(t: Texture2D, size: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = t
	s.pixel_size = size / maxf(1.0, float(t.get_width()))
	s.shaded = false
	s.double_sided = false
	s.no_depth_test = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return s


# ---------------------------------------------------------------- boards
## opts: board, border, text (colors), outline (color), icon (name), icon_bg (color), depth, border_w,
##       radius, font_size, back (bool, default true).
static func make_board(text: String, w: float, h: float, opts: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	root.name = "Sign"
	var board_c: Color = opts.get("board", Color(1.0, 0.93, 0.72))
	var border_c: Color = opts.get("border", Color(0.3, 0.16, 0.08))
	var text_c: Color = opts.get("text", Color(0.35, 0.1, 0.05))
	var outline_c: Color = opts.get("outline", Color(1, 1, 1, 0))
	var depth: float = float(opts.get("depth", 0.14))
	var bw: float = float(opts.get("border_w", minf(w, h) * 0.09))
	var rad: float = float(opts.get("radius", h * 0.22))
	var back: bool = bool(opts.get("back", true))
	var icon_name: String = str(opts.get("icon", ""))
	Props.add_mesh(root, rounded_mesh(w, h, rad, depth), Props.mat_unshaded(border_c), Vector3.ZERO)
	Props.add_mesh(root, rounded_mesh(w - bw * 2.0, h - bw * 2.0, maxf(0.02, rad - bw), depth + 0.04), Props.mat_unshaded(board_c), Vector3.ZERO)
	var zt := depth * 0.5 + 0.03
	var pad := h * 0.12
	var left := -w * 0.5 + bw + pad
	var right := w * 0.5 - bw - pad
	if icon_name != "":
		var d := (h - bw * 2.0) * 0.86
		var cx := left + d * 0.5
		if opts.has("icon_bg"):
			var disc := Props.mat_unshaded(opts["icon_bg"] as Color)
			Props.add_mesh(root, rounded_mesh(d, d, d * 0.5, depth + 0.06), disc, Vector3(cx, 0, 0))
		add_icon(root, icon_name, Vector3(cx, 0, zt + 0.035), d * 0.78, back)
		left += d + pad
	var avail := right - left
	var th := (h - bw * 2.0) * 0.8
	if outline_c.a < 0.01:
		outline_c = DARK if text_c.get_luminance() > 0.6 else Color(1, 1, 1, 0.0)
	var olsize := 14 if outline_c.a > 0.01 else 0
	add_label(root, text, Vector3((left + right) * 0.5, 0, zt + 0.01), th, text_c, avail, outline_c, back,
		int(opts.get("font_size", 112)), olsize)
	return root


## Small sign on a post: origin at the post's foot, board centered `post_h` above ground.
static func make_post_sign(text: String, w: float, h: float, post_h: float, opts: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	root.name = "PostSign"
	var wood := Props.mat(Color(0.5, 0.32, 0.16))
	Props.add_box(root, Vector3(0.1, post_h, 0.1), wood, Vector3(0, post_h * 0.5, 0))
	var b := make_board(text, w, h, opts)
	b.position = Vector3(0, post_h + h * 0.5 - 0.05, 0.02)
	root.add_child(b)
	return root
