extends CanvasLayer
## Animated loading screen (layer 90) shown right after the boot splash while main.gd builds the world in stages.
## Cute looping scene (a seed drops, sprouts and pops into a crop; in "boat" mode a boat rocks on waves), a
## progress bar driven by build stages and rotating Turkish tips with a soft fade (tap = next tip).
## Everything is drawn from the elapsed time `_t`, so it keeps animating smoothly between build stages.

signal finished

const Icons := preload("res://scripts/core/icons.gd")

const TIPS: Array[String] = [
	"Ekinlerini sulamayı unutma! Susayan bitki büyümeyi bırakır.",
	"Olgunlaşan ekini hasat et, sonra Pazar'da sat.",
	"Su pompasından kovanı doldurabilirsin.",
	"Tohum Dükkanı'ndan yeni tohumlar alabilirsin.",
	"Büyümesi uzun süren ekinler daha çok altın kazandırır.",
	"Yeni parsel açarak tarlanı büyüt.",
	"Köpeğinin mama ve su kabını doldurmayı unutma!",
	"Köpeğine top oyuncak alırsan seninle oynar.",
	"Köylülerle konuşursan bazen sana altın ya da tohum hediye ederler.",
	"Evini geliştirmek için Evi geliştir tabelasına git.",
	"Evinin içine mobilya yerleştirebilirsin.",
	"Evdeki piyanoyu çalmayı dene!",
	"Yatağında uyursan ekinlerin büyür.",
	"Kayığın yelkenli olunca iskeleden yeni bir adaya yelken açabilirsin.",
	"Oto Galeri'den araba alabilirsin.",
	"Arabana binince daha hızlı gidersin. Arabanı geliştirmeyi unutma!",
	"Yolunu şaşırırsan Yol göster düğmesine bas.",
	"Görevleri tamamla, altın ve ödüller kazan!",
	"Her gün oyuna gel, günlük ödül seni bekliyor!",
	"Suya girersen yüzebilirsin.",
	"Zıpla düğmesiyle engellerin üstünden atlayabilirsin.",
	"Oyun parkında toplarla ve tahterevalliyle eğlenebilirsin.",
	"Ekinlerin üstündeki sayaç, ne zaman büyüyeceklerini gösterir.",
	"Köylülerin başındaki ! işareti yeni bir istek demek. Git ve yardım et!",
	"Köpeğini çağırmak için Çağır düğmesine bas.",
	"Köpeğine yaklaş, menüden Top at'ı seç, topu getirsin!",
	"Gece olunca sokak lambaları yanar.",
	"Ayarlar düğmesinden sesi ve grafiği değiştirebilirsin.",
	"Kartopu Adası'nda kızak tepesinden aşağı kayabilirsin!",
	"Kartopu Adası'nın donmuş gölünde penguenler yaşıyor.",
]
const TIP_SECS := 4.0
const MIN_SHOW := 1.6
const FADE_OUT := 0.55
const CROPS: Array[String] = ["carrot", "tomato", "strawberry", "corn", "pumpkin", "watermelon"]
const CYCLE := 3.2

const SKY_SHADER := """
shader_type canvas_item;
void fragment() {
	float y = UV.y;
	vec3 top = vec3(0.431, 0.776, 1.0);
	vec3 bot = vec3(0.80, 0.94, 1.0);
	COLOR = vec4(mix(top, bot, pow(y, 1.3)), 1.0);
}
"""

## "plant" (default) or "boat" (island travel); `title` replaces "Minik Dünya" in boat mode.
var mode: String = "plant"
var title_text: String = "Minik Dünya"
var progress: float = 0.0
var status: String = ""

var tips: Array[String] = []
var tip_index: int = 0
var done_requested: bool = false
var _finished: bool = false
var _t: float = 0.0
var _shown: float = 0.0
var _tip_t: float = 0.0
var _out_t: float = -1.0
var _tip_a: float = 1.0
var _k: float = 1.0
var _root: Control
var _fx: Control
var _title: Label
var _tip_label: Label
var _tip_head: Label
var _card: PanelContainer
var _icon: TextureRect
var _sprout_icon: Texture2D
var _app_icon: Texture2D
var _rng := RandomNumberGenerator.new()
var _clouds: Array = []


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = Time.get_ticks_usec()
	tips = TIPS.duplicate()
	# shuffle (Fisher-Yates) so every launch starts with another tip
	for i in range(tips.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := tips[i]
		tips[i] = tips[j]
		tips[j] = tmp
	_build()
	UI.push_overlay("loading", self)   # input gate until the fade-out starts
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
	var m := ShaderMaterial.new()
	m.shader = sh
	sky.material = m
	_root.add_child(sky)
	for i in 5:
		_clouds.append([_rng.randf(), _rng.randf_range(0.08, 0.5), _rng.randf_range(0.6, 1.3), _rng.randf_range(0.01, 0.03)])
	_fx = Control.new()
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	_root.add_child(_fx)
	_sprout_icon = Icons.tex("sprout")
	if ResourceLoader.exists("res://icon.svg"):
		_app_icon = load("res://icon.svg") as Texture2D
	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.size = Vector2(190, 190) * _k
	_icon.pivot_offset = _icon.size * 0.5
	_root.add_child(_icon)
	_title = Label.new()
	_title.text = title_text
	_title.add_theme_font_size_override("font_size", int(84 * _k))
	_title.add_theme_color_override("font_color", Color(1.0, 0.98, 0.8))
	_title.add_theme_color_override("font_outline_color", Color(0.2, 0.42, 0.85))
	_title.add_theme_constant_override("outline_size", int(16 * _k))
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title)
	_card = UI.make_card(Color(1.0, 0.98, 0.9), Color(1.0, 0.8, 0.3))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", int(6 * _k))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(v)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(UI.make_icon("star", 34.0 * _k))
	_tip_head = UI.make_label("Biliyor muydun?", int(24 * _k), UI.COL_ORANGE, true)
	row.add_child(_tip_head)
	v.add_child(row)
	_tip_label = UI.make_label("", int(28 * _k), UI.COL_INK)
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.custom_minimum_size = Vector2(minf(vs.x * 0.78, 760.0 * _k), 0.0)
	_tip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_tip_label)
	_root.add_child(_card)
	_set_tip(0)
	_root.gui_input.connect(_on_gui_input)


func _on_gui_input(event: InputEvent) -> void:
	var tap := (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) \
		or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)
	if tap:
		next_tip()


func next_tip() -> void:
	_tip_t = 0.0
	_set_tip((tip_index + 1) % tips.size())


func _set_tip(i: int) -> void:
	tip_index = i
	_tip_label.text = tips[i]
	_tip_a = 0.0


## Called by main.gd as stages complete.
func set_progress(p: float, p_status: String = "") -> void:
	progress = clampf(p, 0.0, 1.0)
	status = p_status


## Loading is done: hold a moment, then fade out and free. Safe to call once.
func finish() -> void:
	progress = 1.0
	done_requested = true


func is_done() -> bool:
	return _finished


func _process(delta: float) -> void:
	if _finished:
		return
	_t += delta
	_tip_t += delta
	if _tip_t >= TIP_SECS:
		next_tip()
	_tip_a = minf(_tip_a + delta / 0.45, 1.0)
	_shown = move_toward(_shown, progress, delta * 0.9)
	if done_requested and _out_t < 0.0 and _shown >= 0.999 and _t >= MIN_SHOW:
		_out_t = 0.0
		UI.pop_overlay("loading")
	if _out_t >= 0.0:
		_out_t += delta
		if _out_t >= FADE_OUT:
			_finished = true
			finished.emit()
			queue_free()
			return
	_update()


func _update() -> void:
	var vs := _root.size
	if vs.x < 10.0:
		vs = get_viewport().get_visible_rect().size
	var out := 0.0
	if _out_t >= 0.0:
		out = smoothstep(0.0, FADE_OUT, _out_t)
	_root.modulate.a = 1.0 - out
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE if out > 0.0 else Control.MOUSE_FILTER_STOP
	# title
	var ts := _title.get_minimum_size()
	_title.size = ts
	_title.pivot_offset = ts * 0.5
	var pop := 1.0 + 0.03 * sin(_t * 2.0)
	_title.scale = Vector2(pop, pop)
	_title.position = Vector2(vs.x * 0.5 - ts.x * 0.5, vs.y * 0.05)
	# tip card
	_tip_label.modulate.a = smoothstep(0.0, 1.0, _tip_a)
	var cs := _card.get_combined_minimum_size()
	_card.size = cs
	_card.pivot_offset = cs * 0.5
	_card.position = Vector2(vs.x * 0.5 - cs.x * 0.5, vs.y * 0.80 - cs.y * 0.5)
	# hero icon (seed -> sprout -> crop) placed on the mound
	_update_hero(vs)
	_fx.queue_redraw()


func _hill_y(x: float, sz: Vector2) -> float:
	return sz.y * (0.66 + 0.035 * sin(x / sz.x * 5.0 + 0.6))


func _mound_c(sz: Vector2) -> Vector2:
	return Vector2(sz.x * 0.5, sz.y * 0.585)


## Position / scale / texture of the hero icon as a pure function of time.
func _update_hero(vs: Vector2) -> void:
	var c := _mound_c(vs)
	var cyc := fmod(_t, CYCLE)
	var n := int(_t / CYCLE)
	var tex: Texture2D = _sprout_icon
	var sc := 0.0
	var off := Vector2.ZERO
	var rot := 0.0
	if mode == "boat":
		tex = Icons.tex("boat")
		sc = 1.0
		off = Vector2(0, -vs.y * 0.045 + sin(_t * 2.0) * 8.0 * _k)
		rot = sin(_t * 1.6) * 0.09
		c = Vector2(vs.x * 0.5, vs.y * 0.58)
	else:
		if cyc < 1.0:
			sc = 0.0                                   # seed phase is drawn in _draw_fx
		elif cyc < 1.7:
			var p := (cyc - 1.0) / 0.7
			sc = (1.0 - pow(1.0 - p, 3.0)) * 0.8
			off.y = (1.0 - p) * 30.0 * _k
		elif cyc < 2.1:
			var q := (cyc - 1.7) / 0.4
			tex = Icons.tex(CROPS[n % CROPS.size()])
			sc = 0.8 + 0.4 * sin(q * PI) + 0.2 * q
		elif cyc < 3.0:
			tex = Icons.tex(CROPS[n % CROPS.size()])
			var w := (cyc - 2.1)
			sc = 1.0 + 0.04 * sin(w * 9.0)
			rot = sin(w * 6.0) * 0.08 * (1.0 - w / 0.9)
		else:
			tex = Icons.tex(CROPS[n % CROPS.size()])
			var r := (cyc - 3.0) / 0.2
			sc = 1.0 - r
			off.y = r * 40.0 * _k
	_icon.texture = tex
	_icon.visible = sc > 0.01 and tex != null
	var s := _icon.size
	_icon.pivot_offset = Vector2(s.x * 0.5, s.y)
	_icon.scale = Vector2(sc, sc)
	_icon.rotation = rot
	_icon.position = c + off - Vector2(s.x * 0.5, s.y * 0.92)
	if mode == "boat":
		_icon.pivot_offset = s * 0.5
		_icon.position = c + off - s * 0.5


func _cloud(p: Vector2, r: float, a: float) -> void:
	for o in [[-1.0, 0.1, 0.7], [0.0, -0.25, 1.0], [1.0, 0.1, 0.75], [0.45, 0.2, 0.7], [-0.5, 0.2, 0.7]]:
		_fx.draw_circle(p + Vector2(float(o[0]), float(o[1])) * r * 0.9, r * float(o[2]), Color(1, 1, 1, a))


func _draw_fx() -> void:
	var sz := _fx.size
	if sz.x < 10.0:
		return
	# sun with a happy face and rotating rays
	var sr := sz.y * 0.075
	var sc := Vector2(sz.x * 0.88, sz.y * 0.16)
	for k in 3:
		_fx.draw_circle(sc, sr * (2.2 - k * 0.45), Color(1.0, 0.95, 0.5, 0.09 * float(k + 1)))
	for r in 12:
		var a := float(r) * TAU / 12.0 + _t * 0.4
		var d := Vector2(cos(a), sin(a))
		var nrm := Vector2(-d.y, d.x)
		_fx.draw_colored_polygon(PackedVector2Array([sc + d * sr * 1.15 + nrm * sr * 0.12, sc + d * sr * 1.6, sc + d * sr * 1.15 - nrm * sr * 0.12]), Color(1.0, 0.85, 0.25))
	_fx.draw_circle(sc, sr, Color(1.0, 0.88, 0.2))
	for ex in [-0.33, 0.33]:
		_fx.draw_circle(sc + Vector2(ex, -0.12) * sr, sr * 0.09, Color(0.4, 0.25, 0.1))
	_fx.draw_arc(sc + Vector2(0, 0.05) * sr, sr * 0.45, 0.2 * PI, 0.8 * PI, 12, Color(0.85, 0.35, 0.25), 4.0 * _k)
	# drifting clouds
	for c in _clouds:
		var x := fposmod(float(c[0]) + _t * float(c[3]), 1.3) - 0.15
		_cloud(Vector2(x * sz.x, float(c[1]) * sz.y), sz.y * 0.045 * float(c[2]), 0.9)
	if mode == "boat":
		_draw_sea(sz)
	else:
		_draw_hills(sz)
		_draw_seed_and_fx(sz)
	_draw_bar(sz)


func _draw_hills(sz: Vector2) -> void:
	var back := PackedVector2Array()
	for i in 25:
		var x := sz.x * float(i) / 24.0
		back.append(Vector2(x, sz.y * (0.6 + 0.04 * sin(float(i) * 0.55 + 1.0))))
	back.append(Vector2(sz.x, sz.y))
	back.append(Vector2(0, sz.y))
	_fx.draw_colored_polygon(back, Color(0.55, 0.84, 0.5))
	var front := PackedVector2Array()
	for i in 25:
		var x := sz.x * float(i) / 24.0
		front.append(Vector2(x, _hill_y(x, sz)))
	front.append(Vector2(sz.x, sz.y))
	front.append(Vector2(0, sz.y))
	_fx.draw_colored_polygon(front, Color(0.42, 0.78, 0.4))
	# soil mound
	var c := _mound_c(sz)
	var mw := sz.y * 0.13
	var soil := PackedVector2Array()
	for i in 21:
		var a := PI * float(i) / 20.0
		soil.append(Vector2(c.x - cos(a) * mw, c.y + sz.y * 0.085 - sin(a) * mw * 0.42))
	_fx.draw_colored_polygon(soil, Color(0.62, 0.42, 0.26))
	for i in 21:
		var a := PI * float(i) / 20.0
		soil[i] = Vector2(c.x - cos(a) * mw * 0.9, c.y + sz.y * 0.085 - sin(a) * mw * 0.34 - 3.0)
	_fx.draw_colored_polygon(soil, Color(0.72, 0.5, 0.31))


func _draw_seed_and_fx(sz: Vector2) -> void:
	var c := _mound_c(sz)
	var cyc := fmod(_t, CYCLE)
	var land := c + Vector2(0, sz.y * 0.0)
	# falling, bouncing seed
	if cyc < 1.0:
		var p := cyc / 0.55
		var pos := land
		var sq := 1.0
		if p < 1.0:
			pos = land + Vector2(0, -(1.0 - p * p) * sz.y * 0.32)
		else:
			var b := (cyc - 0.55) / 0.45
			pos = land + Vector2(0, -sin(b * PI) * sz.y * 0.05 * (1.0 - b))
			sq = 1.0 + 0.2 * (1.0 - b)
		var sw := 12.0 * _k * sq
		var sh := 18.0 * _k / sq
		_draw_ellipse(pos, sw, sh, Color(0.55, 0.36, 0.2))
		_draw_ellipse(pos + Vector2(-sw * 0.25, -sh * 0.3), sw * 0.3, sh * 0.3, Color(0.8, 0.6, 0.4))
	# little dust puff when the seed lands
	if cyc > 0.5 and cyc < 1.1:
		var q := (cyc - 0.5) / 0.6
		for s in [-1.0, 1.0]:
			_fx.draw_circle(land + Vector2(s * (14.0 + q * 38.0) * _k, -4.0 * _k - q * 10.0 * _k), (7.0 - q * 4.0) * _k, Color(0.95, 0.9, 0.8, 1.0 - q))
	# sparkle stars when the crop pops
	if cyc > 1.7 and cyc < 2.8:
		var q := (cyc - 1.7) / 1.1
		for i in 6:
			var a := float(i) * TAU / 6.0 + 0.3
			var p := land + Vector2(cos(a), sin(a) * 0.8) * (60.0 + q * 70.0) * _k + Vector2(0, -90.0 * _k)
			_star(p, (14.0 - q * 8.0) * _k, Color(1.0, 0.92, 0.4, 1.0 - q))


func _draw_ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := float(i) * TAU / 16.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	_fx.draw_colored_polygon(pts, col)


func _star(p: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := float(i) * PI / 4.0 - PI * 0.5
		var rr := r if i % 2 == 0 else r * 0.38
		pts.append(p + Vector2(cos(a), sin(a)) * rr)
	_fx.draw_colored_polygon(pts, col)


func _draw_sea(sz: Vector2) -> void:
	for layer_i in 3:
		var pts := PackedVector2Array()
		var base := sz.y * (0.62 + 0.06 * layer_i)
		for i in 41:
			var x := sz.x * float(i) / 40.0
			pts.append(Vector2(x, base + sin(x * 0.012 + _t * (1.6 + layer_i * 0.4) + layer_i) * 10.0 * _k))
		pts.append(Vector2(sz.x, sz.y))
		pts.append(Vector2(0, sz.y))
		_fx.draw_colored_polygon(pts, [Color(0.35, 0.65, 0.95), Color(0.28, 0.55, 0.9), Color(0.2, 0.45, 0.82)][layer_i])


func _draw_bar(sz: Vector2) -> void:
	var w := minf(sz.x * 0.6, 620.0 * _k)
	var h := 22.0 * _k
	var x := sz.x * 0.5 - w * 0.5
	var y := sz.y * 0.93
	var r := h * 0.5
	_draw_pill(Rect2(x - 4.0, y - 4.0, w + 8.0, h + 8.0), Color(1, 1, 1, 0.85))
	var fw := maxf(h, w * clampf(_shown, 0.0, 1.0))
	_draw_pill(Rect2(x, y, fw, h), Color(0.2, 0.72, 0.36))
	_draw_pill(Rect2(x + r * 0.6, y + h * 0.16, maxf(fw - r * 1.2, 2.0), h * 0.28), Color(1, 1, 1, 0.35))
	# little shine that slides along the bar
	var sx := x + fmod(_t * 220.0 * _k, w + 80.0) - 40.0
	if sx > x + r and sx < x + fw - r:
		_fx.draw_circle(Vector2(sx, y + h * 0.5), h * 0.28, Color(1, 1, 1, 0.5))
	if status != "":
		var f := ThemeDB.fallback_font
		var fs := int(20 * _k)
		var ss := f.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		_fx.draw_string_outline(f, Vector2(sz.x * 0.5 - ss.x * 0.5, y - 10.0 * _k), status, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0.2, 0.42, 0.85))
		_fx.draw_string(f, Vector2(sz.x * 0.5 - ss.x * 0.5, y - 10.0 * _k), status, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1))


func _draw_pill(rc: Rect2, col: Color) -> void:
	var r := rc.size.y * 0.5
	if rc.size.x <= rc.size.y:
		_fx.draw_circle(rc.position + rc.size * 0.5, r, col)
		return
	_fx.draw_rect(Rect2(rc.position.x + r, rc.position.y, rc.size.x - rc.size.y, rc.size.y), col)
	_fx.draw_circle(Vector2(rc.position.x + r, rc.position.y + r), r, col)
	_fx.draw_circle(Vector2(rc.end.x - r, rc.position.y + r), r, col)
