extends CanvasLayer
## Full-screen sleep sequence (layer 20, above all UI): night sky with moon + twinkling stars + floating
## "Z z z", a dream bubble where crops grow, "İyi geceler!", then sunrise, "Günaydın!" and a summary card.
## Everything is a pure function of the elapsed time `t`, so tapping to skip just jumps `t` forward.
## Total ~7 s. Emits `finished` once.

signal finished

const Icons := preload("res://scripts/core/icons.gd")
const Audio := preload("res://scripts/features/house/house_audio.gd")

const T_DAWN0 := 3.4
const T_DAWN1 := 4.3
const T_CARD := 4.3
const T_END := 6.9
const FADE_OUT := 0.45

const SKY_SHADER := """
shader_type canvas_item;
uniform float dawn : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	float y = UV.y;
	vec3 n = mix(vec3(0.03, 0.04, 0.17), vec3(0.14, 0.11, 0.38), y);
	vec3 d = mix(vec3(0.38, 0.62, 1.0), vec3(1.0, 0.78, 0.5), pow(y, 1.6));
	d = mix(d, vec3(1.0, 0.6, 0.55), smoothstep(0.75, 1.0, y) * 0.5);
	COLOR = vec4(mix(n, d, dawn), 1.0);
}
"""

var speed: float = 1.0
var t: float = 0.0
var minutes: int = 5
var grew: bool = true
var bonus: int = 0

var _done: bool = false
var _k: float = 1.0
var _root: Control
var _sky_mat: ShaderMaterial
var _fx: Control
var _zs: Array[Label] = []
var _bubble_icons: Array[TextureRect] = []
var _title: Label
var _morning: Label
var _card: PanelContainer
var _player: AudioStreamPlayer
var _stars: Array = []
var _dawn: float = 0.0
var _bubble_a: float = 0.0
var _bubble_c: Vector2 = Vector2.ZERO
var _bubble_r: float = 100.0


static func _ss(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)


func start(p_minutes: int, p_grew: bool, p_bonus: int) -> void:
	minutes = p_minutes
	grew = p_grew
	bonus = p_bonus
	layer = 20
	UI.push_overlay("sleep", self)   # input gate until the sequence frees itself
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_player = AudioStreamPlayer.new()
	_player.stream = Audio.lullaby()
	_player.volume_db = -5.0
	add_child(_player)
	_player.play()
	_update()


func _build() -> void:
	var vs := get_viewport().get_visible_rect().size
	_k = clampf(vs.y / 720.0, 0.6, 1.6)
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var sky := ColorRect.new()
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SKY_SHADER
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = sh
	sky.material = _sky_mat
	_root.add_child(sky)
	_fx = Control.new()
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	_root.add_child(_fx)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 46:
		_stars.append([rng.randf(), rng.randf() * 0.85, rng.randf_range(3.0, 9.0), rng.randf() * TAU])
	# dream bubble icons (sprout -> crop)
	for i in 3:
		var tr := TextureRect.new()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.size = Vector2(96, 96) * _k
		tr.pivot_offset = tr.size * 0.5
		tr.texture = Icons.tex("sprout")
		_root.add_child(tr)
		_bubble_icons.append(tr)
	# Z z z
	for i in 3:
		var z := Label.new()
		z.text = "Z" if i == 0 else "z"
		z.add_theme_font_size_override("font_size", int((46 + i * 18) * _k))
		z.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
		z.add_theme_color_override("font_outline_color", Color(0.2, 0.25, 0.6))
		z.add_theme_constant_override("outline_size", 8)
		z.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(z)
		_zs.append(z)
	_title = _big_label("İyi geceler!", Color(1.0, 0.95, 0.7), Color(0.25, 0.2, 0.6))
	_morning = _big_label("Günaydın!", Color(1.0, 0.98, 0.8), Color(0.9, 0.45, 0.15))
	_build_card()


func _big_label(text: String, col: Color, outline: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", int(88 * _k))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", outline)
	l.add_theme_constant_override("outline_size", int(16 * _k))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(l)
	return l


func _build_card() -> void:
	_card = UI.make_card(Color(1.0, 0.98, 0.9), Color(1.0, 0.8, 0.3))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", int(12 * _k))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(v)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(UI.make_icon("sprout" if grew else "heart", 76.0 * _k))
	var msg := "Tarlaların büyüdü!" if grew else "Çok güzel uyudun!"
	var l := UI.make_label(msg, int(42 * _k), UI.COL_INK, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	v.add_child(row)
	var chips := HBoxContainer.new()
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("separation", 14)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if minutes > 0:
		chips.add_child(UI.make_chip("calendar", "+%d dk" % minutes, UI.COL_BLUE, int(36 * _k), 48.0 * _k))
	if bonus > 0:
		chips.add_child(UI.make_chip("coin", "+%d altın" % bonus, UI.COL_ORANGE, int(36 * _k), 48.0 * _k))
	v.add_child(chips)
	if bonus <= 0:
		var m := UI.make_label("Bugünkü uyku ödülünü aldın.", int(22 * _k), UI.COL_MUTED)
		m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(m)
	var b := UI.make_button("Tamam", UI.COL_GREEN, Vector2(230, 82) * _k, int(34 * _k), "check")
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(_finish)
	v.add_child(b)
	_card.modulate.a = 0.0
	_root.add_child(_card)


func _process(delta: float) -> void:
	if _done:
		return
	t += delta * speed
	_update()
	if t >= T_END + FADE_OUT:
		_finish()


func _input(event: InputEvent) -> void:
	if _done or t < 0.35:
		return
	var tap := false
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		tap = true
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		tap = true
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		tap = true
	if not tap:
		return
	if t < T_CARD:
		t = T_CARD
		get_viewport().set_input_as_handled()
	elif t > T_CARD + 0.5:
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	if _player != null:
		_player.stop()
	finished.emit()
	queue_free()


## Skips straight to the end (used by tests).
func skip_to_end() -> void:
	t = T_END + FADE_OUT


func _update() -> void:
	var vs := _root.size
	if vs.x < 10.0:
		vs = get_viewport().get_visible_rect().size
	_dawn = _ss(T_DAWN0, T_DAWN1, t)
	_sky_mat.set_shader_parameter("dawn", _dawn)
	_root.modulate.a = _ss(0.0, 0.7, t) * (1.0 - _ss(T_END, T_END + FADE_OUT, t))
	var night := (1.0 - _dawn) * _ss(0.8, 1.4, t)
	# titles
	var ta := _ss(0.7, 1.3, t) * (1.0 - _ss(2.9, 3.4, t))
	_place_center(_title, Vector2(vs.x * 0.5, vs.y * 0.17 + (1.0 - ta) * 20.0), ta, 0.85 + 0.15 * ta)
	var ma := _ss(3.9, 4.4, t)
	_place_center(_morning, Vector2(vs.x * 0.5, vs.y * 0.13 + (1.0 - ma) * 20.0), ma, 0.85 + 0.15 * ma)
	# Z z z
	for i in _zs.size():
		var ph := fmod(t * 0.42 + float(i) * 0.33, 1.0)
		var p := Vector2(vs.x * 0.14 + ph * vs.x * 0.14 + sin(t * 2.2 + i) * 14.0 * _k, vs.y * 0.7 - ph * vs.y * 0.38)
		_zs[i].position = p
		_zs[i].modulate.a = sin(ph * PI) * night * (1.0 - _ss(T_DAWN0 - 0.6, T_DAWN0, t))
		_zs[i].rotation = sin(t * 1.7 + i) * 0.2
	# dream bubble
	_bubble_a = _ss(1.2, 1.7, t) * (1.0 - _ss(3.3, 3.8, t))
	_bubble_r = vs.y * 0.2
	_bubble_c = Vector2(vs.x * 0.66, vs.y * 0.5)
	var crops: Array[String] = ["carrot", "tomato", "strawberry"]
	var offs: Array[Vector2] = [Vector2(-0.52, 0.2), Vector2(0.0, -0.22), Vector2(0.52, 0.2)]
	for i in _bubble_icons.size():
		var tr := _bubble_icons[i]
		var pr := _ss(1.7 + i * 0.45, 2.6 + i * 0.45, t)
		var want := Icons.tex(crops[i]) if pr > 0.55 else Icons.tex("sprout")
		if tr.texture != want:
			tr.texture = want
		var sc := (0.35 + 0.65 * pr) * (0.6 + 0.4 * _bubble_a)
		if pr > 0.55 and pr < 0.75:
			sc *= 1.0 + 0.25 * sin((pr - 0.55) / 0.2 * PI)
		tr.scale = Vector2(sc, sc)
		tr.position = _bubble_c + offs[i] * _bubble_r * 0.95 - tr.size * 0.5 + Vector2(0, sin(t * 2.0 + i) * 4.0)
		tr.modulate.a = _bubble_a
	# summary card
	var ca := _ss(T_CARD, T_CARD + 0.35, t)
	_card.modulate.a = ca
	var cs := _card.get_combined_minimum_size()
	_card.size = cs
	_card.pivot_offset = cs * 0.5
	_card.position = Vector2(vs.x * 0.5 - cs.x * 0.5, vs.y * 0.56 - cs.y * 0.5)
	var pop := 0.7 + 0.3 * ca
	if ca > 0.0 and ca < 1.0:
		pop = 0.7 + 0.38 * sin(ca * PI * 0.5) - 0.08 * ca * ca
	_card.scale = Vector2(pop, pop)
	_fx.queue_redraw()


func _place_center(l: Label, c: Vector2, a: float, sc: float) -> void:
	var ms := l.get_minimum_size()
	l.size = ms
	l.pivot_offset = ms * 0.5
	l.position = c - ms * 0.5
	l.scale = Vector2(sc, sc)
	l.modulate.a = a


func _star(p: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := float(i) * PI / 4.0 - PI * 0.5
		var rr := r if i % 2 == 0 else r * 0.32
		pts.append(p + Vector2(cos(a), sin(a)) * rr)
	_fx.draw_colored_polygon(pts, col)


func _draw_fx() -> void:
	var sz := _fx.size
	if sz.x < 10.0:
		return
	var night := (1.0 - _dawn) * _ss(0.4, 1.1, t)
	for s in _stars:
		var p := Vector2(float(s[0]) * sz.x, float(s[1]) * sz.y)
		var tw := 0.5 + 0.5 * sin(t * 3.2 + float(s[3]))
		var a := night * (0.35 + 0.65 * tw)
		_star(p, float(s[2]) * _k * (0.7 + 0.5 * tw), Color(1.0, 0.97, 0.75, a))
	# moon (sleepy face)
	if night > 0.01:
		var mr := sz.y * 0.11
		var mc := Vector2(sz.x * 0.84, sz.y * 0.2 + _dawn * sz.y * 0.2 + sin(t * 1.4) * 5.0)
		for k in 3:
			_fx.draw_circle(mc, mr * (1.9 - k * 0.3), Color(1.0, 0.95, 0.7, night * 0.07 * float(k + 1)))
		_fx.draw_circle(mc, mr, Color(1.0, 0.96, 0.72, night))
		for cr in [[-0.4, -0.45, 0.17], [0.45, 0.35, 0.22], [0.15, -0.6, 0.1]]:
			_fx.draw_circle(mc + Vector2(float(cr[0]), float(cr[1])) * mr, mr * float(cr[2]), Color(0.92, 0.86, 0.6, night))
		for ex in [-0.35, 0.35]:
			_fx.draw_arc(mc + Vector2(ex, 0.0) * mr, mr * 0.16, 0.15 * PI, 0.85 * PI, 10, Color(0.45, 0.35, 0.3, night), 4.0 * _k)
		_fx.draw_arc(mc + Vector2(0, 0.28) * mr, mr * 0.2, 0.2 * PI, 0.8 * PI, 10, Color(0.8, 0.4, 0.4, night), 4.0 * _k)
	# dream bubble
	if _bubble_a > 0.01:
		var wob := 1.0 + 0.02 * sin(t * 3.0)
		var bc := _bubble_c
		var br := _bubble_r * (0.6 + 0.4 * _bubble_a) * wob
		_fx.draw_circle(bc, br * 1.06, Color(0.75, 0.85, 1.0, 0.55 * _bubble_a))
		_fx.draw_circle(bc, br, Color(1.0, 1.0, 1.0, 0.86 * _bubble_a))
		_fx.draw_circle(bc + Vector2(-br * 0.55, -br * 0.55), br * 0.07, Color(0.8, 0.88, 1.0, 0.8 * _bubble_a))
		for i in 3:
			var pc := bc + Vector2(-br * (1.15 + i * 0.28), br * (0.9 + i * 0.2))
			var pr2 := br * (0.16 - i * 0.04)
			_fx.draw_circle(pc, pr2 * 1.1, Color(0.75, 0.85, 1.0, 0.55 * _bubble_a))
			_fx.draw_circle(pc, pr2, Color(1, 1, 1, 0.86 * _bubble_a))
	# sun
	if _dawn > 0.01:
		var rise := _ss(T_DAWN0, T_DAWN1 + 0.6, t)
		var sr := sz.y * 0.12
		var sc := Vector2(sz.x * 0.2, sz.y * (1.05 - 0.78 * rise))
		for k in 3:
			_fx.draw_circle(sc, sr * (2.2 - k * 0.45), Color(1.0, 0.9, 0.4, _dawn * 0.09 * float(k + 1)))
		for r in 12:
			var a := float(r) * TAU / 12.0 + t * 0.5
			var d := Vector2(cos(a), sin(a))
			var n := Vector2(-d.y, d.x)
			var pts := PackedVector2Array([sc + d * sr * 1.15 + n * sr * 0.12, sc + d * sr * 1.6, sc + d * sr * 1.15 - n * sr * 0.12])
			_fx.draw_colored_polygon(pts, Color(1.0, 0.85, 0.25, _dawn))
		_fx.draw_circle(sc, sr, Color(1.0, 0.88, 0.2, _dawn))
		for ex in [-0.33, 0.33]:
			_fx.draw_circle(sc + Vector2(ex, -0.12) * sr, sr * 0.09, Color(0.4, 0.25, 0.1, _dawn))
		_fx.draw_arc(sc + Vector2(0, 0.05) * sr, sr * 0.45, 0.2 * PI, 0.8 * PI, 12, Color(0.85, 0.35, 0.25, _dawn), 5.0 * _k)
		_fx.draw_circle(sc + Vector2(-0.55, 0.2) * sr, sr * 0.12, Color(1.0, 0.55, 0.45, _dawn * 0.6))
		_fx.draw_circle(sc + Vector2(0.55, 0.2) * sr, sr * 0.12, Color(1.0, 0.55, 0.45, _dawn * 0.6))
		# rolling hills
		var h1 := PackedVector2Array()
		for i in 21:
			var x := sz.x * float(i) / 20.0
			h1.append(Vector2(x, sz.y * (0.9 + 0.03 * sin(float(i) * 0.7))))
		h1.append(Vector2(sz.x, sz.y))
		h1.append(Vector2(0, sz.y))
		_fx.draw_colored_polygon(h1, Color(0.45, 0.8, 0.4, _dawn))
