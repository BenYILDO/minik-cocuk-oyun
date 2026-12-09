extends Node3D
## Small clean billboard above a plot: progress ring + hourglass (growing), water drop (needs water)
## or basket (ripe), and a compact pill with the time left. Nodes are built once and reused.

const Props := preload("res://scripts/world/props.gd")
const SignBuilder := preload("res://scripts/core/sign_builder.gd")

enum Mode { NONE, GROWING, WATER, RIPE }

const SHADER_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float progress = 0.0;
uniform float hourglass = 1.0;
uniform vec4 fg : source_color = vec4(0.45, 0.85, 0.4, 1.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = fwidth(r) * 1.5 + 0.004;
	float disk = 1.0 - smoothstep(0.98 - aa, 0.98, r);
	float band = smoothstep(0.70 - aa, 0.70, r) * (1.0 - smoothstep(0.94 - aa, 0.94, r));
	float a = atan(p.x, -p.y) / 6.2831853;
	if (a < 0.0) a += 1.0;
	float filled = progress >= 0.999 ? 1.0 : 1.0 - smoothstep(progress - 0.004, progress + 0.004, a);
	vec3 col = vec3(0.07, 0.09, 0.17);
	col = mix(col, vec3(0.17, 0.2, 0.3), band * (1.0 - filled));
	col = mix(col, fg.rgb, band * filled);
	if (hourglass > 0.5) {
		vec2 q = vec2(p.x, -p.y) / 0.46;
		float body = step(abs(q.x), abs(q.y)) * step(abs(q.y), 1.0);
		float cap = step(1.0, abs(q.y)) * step(abs(q.y), 1.2) * step(abs(q.x), 1.05);
		float sand_top = step(0.0, q.y) * step(q.y, 1.0 - progress);
		float sand_bot = step(q.y, 0.0) * step(1.0 - progress, -q.y);
		float sand = body * max(sand_top, sand_bot);
		vec3 glass = vec3(0.86, 0.92, 1.0);
		col = mix(col, glass, max(body * 0.85, cap));
		col = mix(col, vec3(1.0, 0.78, 0.22), sand);
	}
	ALBEDO = col;
	ALPHA = disk * 0.9;
}
"""

static var _shader: Shader = null
static var _pill_mesh: ArrayMesh = null

var mode: int = Mode.NONE
var _ring_mat: ShaderMaterial
var _pill: MeshInstance3D
var _label: Label3D
var _water: Node3D
var _basket: Node3D
var _text: String = ""
var _progress: float = -1.0
var _t: float = 0.0


func _ready() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = _shader
	var ring := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.74, 0.74)
	ring.mesh = qm
	ring.material_override = _ring_mat
	ring.position = Vector3(0, 0.0, 0)
	add_child(ring)
	_water = Node3D.new()
	_basket = Node3D.new()
	add_child(_water)
	add_child(_basket)
	SignBuilder.add_icon(_water, "water", Vector3(0, 0, 0.02), 0.4, false)
	SignBuilder.add_icon(_basket, "basket", Vector3(0, 0, 0.02), 0.44, false)
	# pill
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_color = Color(0.07, 0.09, 0.17, 0.85)
	pm.disable_fog = true
	if _pill_mesh == null:
		_pill_mesh = SignBuilder.rounded_mesh(0.86, 0.3, 0.15, 0.01)
	_pill = MeshInstance3D.new()
	_pill.mesh = _pill_mesh
	_pill.material_override = pm
	_pill.position = Vector3(0, -0.5, 0)
	add_child(_pill)
	_label = SignBuilder.add_label(self, "Hazır!", Vector3(0, -0.5, 0.012), 0.19, Color.WHITE, 0.76,
		Color(0.05, 0.05, 0.12), false, 72, 6)
	visible = false
	set_process(false)


## mode: Mode enum; progress 0..1; text shown in the pill.
func set_info(p_mode: int, progress: float, text: String) -> void:
	if p_mode != mode:
		mode = p_mode
		visible = mode != Mode.NONE
		_water.visible = mode == Mode.WATER
		_basket.visible = mode == Mode.RIPE
		_ring_mat.set_shader_parameter("hourglass", 1.0 if mode == Mode.GROWING else 0.0)
		var col := Color(0.45, 0.85, 0.4)
		var tcol := Color.WHITE
		if mode == Mode.WATER:
			col = Color(0.35, 0.7, 1.0)
			tcol = Color(0.65, 0.88, 1.0)
		elif mode == Mode.RIPE:
			col = Color(1.0, 0.82, 0.2)
			tcol = Color(1.0, 0.92, 0.45)
		_ring_mat.set_shader_parameter("fg", col)
		_label.modulate = tcol
		_progress = -1.0
		set_process(mode == Mode.WATER or mode == Mode.RIPE)
	if mode == Mode.RIPE:
		progress = 1.0
	if absf(progress - _progress) > 0.002:
		_progress = progress
		_ring_mat.set_shader_parameter("progress", progress)
	if text != _text:
		_text = text
		_label.text = text


func _process(delta: float) -> void:
	_t += delta
	var b := sin(_t * 4.0) * 0.03
	_water.position.y = b
	_basket.position.y = b


static func format_time(sec: float) -> String:
	var s := int(ceil(maxf(sec, 0.0)))
	return "%d:%02d" % [s / 60, s % 60]
