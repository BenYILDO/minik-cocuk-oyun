extends CanvasLayer
## Reusable full-screen transition in the style of the sleep -> morning screen (layer 100, above all UI):
## a soft sky gradient "iris" closes over the game, an icon + outlined caption pop in; later it opens again.
## It lives under the SceneTree root so it survives reload_current_scene().
##
##   const Transition := preload("res://scripts/ui/transition.gd")
##   var tr := Transition.cover(get_tree(), "Sonbahar Adası'na gidiliyor…", "boat")
##   await tr.covered          # screen fully hidden -> swap scene / teleport now
##   tr.reveal()               # iris opens again (frees itself)
## or in one go:  await Transition.blink(get_tree(), "Işınlanıyor…", "star", Callable(self, "_do_teleport"))
## Tests / headless can set Transition.instant = true to skip the animations.

signal covered
signal revealed

const Icons := preload("res://scripts/core/icons.gd")
const NAME := "KidTransition"

## When true cover()/reveal() complete on the next frame without animating (tests).
static var instant: bool = false

const SHADER := """
shader_type canvas_item;
uniform float open : hint_range(0.0, 1.0) = 0.0;   // 0 = fully covered, 1 = fully open
uniform vec2 res = vec2(1280.0, 720.0);
uniform float time = 0.0;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * res;
	float maxr = length(res) * 0.5;
	float r = open * open * maxr * 1.05;
	float d = length(p);
	float edge = 0.04 * maxr + 6.0;
	float cover = smoothstep(r - edge, r, d);
	float y = UV.y;
	vec3 top = vec3(0.43, 0.78, 1.0);
	vec3 bot = vec3(0.78, 0.93, 1.0);
	vec3 c = mix(top, bot, pow(y, 1.4));
	// soft drifting glow blobs
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		vec2 q = vec2(fract(0.2 + fi * 0.37 + time * (0.012 + 0.006 * fi)), 0.25 + fi * 0.22);
		float g = smoothstep(0.22, 0.0, length((UV - q) * vec2(res.x / res.y, 1.0)));
		c = mix(c, vec3(1.0), g * 0.45);
	}
	// golden ring on the iris edge
	float ring = smoothstep(r - edge * 1.6, r - edge, d) * (1.0 - smoothstep(r - edge, r, d));
	c = mix(c, vec3(1.0, 0.85, 0.35), ring * 0.8);
	COLOR = vec4(c, cover);
}
"""

var _root: Control
var _bg: ColorRect
var _mat: ShaderMaterial
var _icon: TextureRect
var _label: Label
var _open: float = 1.0
var _text_a: float = 0.0
var _t: float = 0.0
var _k: float = 1.0
var _tween: Tween
var _freeing: bool = false


## Starts (or reuses) the transition and closes the iris. Returns the node; `await tr.covered`.
static func cover(tree: SceneTree, caption: String = "", icon_name: String = "", dur: float = 0.6) -> Node:
	var tr: Node = tree.root.get_node_or_null(NAME)
	if tr == null:
		tr = (load("res://scripts/ui/transition.gd") as GDScript).new()
		tr.name = NAME
		tree.root.add_child(tr)
	tr.call("_cover", caption, icon_name, dur)
	return tr


## The running transition (or null).
static func current(tree: SceneTree) -> Node:
	return tree.root.get_node_or_null(NAME)


## Cover, run `mid` while hidden, reveal. Awaitable.
static func blink(tree: SceneTree, caption: String, icon_name: String, mid: Callable, hold: float = 0.35) -> void:
	var tr := cover(tree, caption, icon_name)
	await tr.covered
	if mid.is_valid():
		mid.call()
	if hold > 0.0 and not instant:
		await tree.create_timer(hold).timeout
	tr.call("reveal")
	await tr.revealed


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_k = clampf(get_viewport().get_visible_rect().size.y / 720.0, 0.6, 1.6)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_bg.material = _mat
	_root.add_child(_bg)
	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.size = Vector2(150, 150) * _k
	_icon.pivot_offset = _icon.size * 0.5
	_root.add_child(_icon)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", int(54 * _k))
	_label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.8))
	_label.add_theme_color_override("font_outline_color", Color(0.2, 0.4, 0.8))
	_label.add_theme_constant_override("outline_size", int(14 * _k))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_label)
	_apply()


func _cover(caption: String, icon_name: String, dur: float) -> void:
	_freeing = false
	UI.push_overlay("transition", self)   # input gate: touch controls hide, player waits
	_label.text = caption
	_icon.texture = Icons.tex(icon_name)
	_icon.visible = _icon.texture != null
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	if _tween != null:
		_tween.kill()
	if instant:
		_open = 0.0
		_text_a = 1.0
		_apply()
		covered.emit.call_deferred()
		return
	_tween = create_tween()
	_tween.tween_method(_set_open, _open, 0.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_set_text, _text_a, 1.0, 0.3)
	_tween.tween_callback(func(): covered.emit())


func reveal(dur: float = 0.6) -> void:
	if _freeing:
		return
	_freeing = true
	UI.pop_overlay("transition")   # the iris opens: play may continue
	if _tween != null:
		_tween.kill()
	if instant:
		_finish_reveal.call_deferred()
		return
	_tween = create_tween()
	_tween.tween_method(_set_text, _text_a, 0.0, 0.25)
	_tween.tween_method(_set_open, _open, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(_finish_reveal)


func _finish_reveal() -> void:
	revealed.emit()
	queue_free()


func _set_open(v: float) -> void:
	_open = v
	_apply()


func _set_text(v: float) -> void:
	_text_a = v
	_apply()


func _process(delta: float) -> void:
	_t += delta
	_apply()


func _apply() -> void:
	if _mat == null:
		return
	var vs := _root.size
	if vs.x < 10.0:
		vs = get_viewport().get_visible_rect().size
	_mat.set_shader_parameter("open", _open)
	_mat.set_shader_parameter("res", vs)
	_mat.set_shader_parameter("time", _t)
	_bg.visible = _open < 0.999
	_root.mouse_filter = Control.MOUSE_FILTER_STOP if _open < 0.999 else Control.MOUSE_FILTER_IGNORE
	var a := _text_a
	var pop := 0.7 + 0.3 * a
	if a > 0.0 and a < 1.0:
		pop = 0.7 + 0.38 * sin(a * PI * 0.5) - 0.08 * a * a
	var ms := _label.get_minimum_size()
	_label.size = ms
	_label.pivot_offset = ms * 0.5
	_label.scale = Vector2(pop, pop)
	_label.modulate.a = a
	var cy := vs.y * 0.5
	_label.position = Vector2(vs.x * 0.5 - ms.x * 0.5, cy + 30.0 * _k - ms.y * 0.5 + (1.0 - a) * 20.0)
	_icon.pivot_offset = _icon.size * 0.5
	var bob := sin(_t * 3.2) * 8.0 * _k
	_icon.rotation = sin(_t * 2.4) * 0.08
	_icon.scale = Vector2(pop, pop)
	_icon.modulate.a = a
	_icon.position = Vector2(vs.x * 0.5 - _icon.size.x * 0.5, cy - 90.0 * _k - _icon.size.y * 0.5 + bob)
