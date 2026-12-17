extends Node
## Day/night cycle shared by every map. Added by main.gd after the world exists.
##
## - In-game clock `hour` (0..24) persisted in GameState data key "time_of_day".
## - Drives the world's sun light, a dim moon light, a custom sky shader (gradient, sun disc,
##   moon, stars), ambient light, fog, glow, drifting clouds (one MultiMesh) and street lamps.
## - Lamps: warm OmniLight3D (no shadows, distance faded) + emissive bulb + additive ground pool
##   + billboard halo. Only the LAMP_LIGHTS_MAX nearest lamps keep a real light (mobile renderer
##   limits lights per mesh; the terrain is one big mesh). The rest still show bulb + pool.
## - Sleeping (house "wake" event) sets the clock to WAKE_HOUR.

const Props = preload("res://scripts/world/props.gd")

const SAVE_KEY := "time_of_day"

# ---- cycle timing (real seconds). Clock hours covered by each phase are fixed:
# sunrise 5-7 h, day 7-19 h, sunset 19-21 h, night 21-5 h. The clock speed changes per phase
# so the real-time length of each phase is exactly these constants. Full day = sum (960 s).
const DAY_S := 600.0
const SUNSET_S := 90.0
const NIGHT_S := 180.0
const SUNRISE_S := 90.0
const START_HOUR := 10.0
const WAKE_HOUR := 7.0
const LAMPS_ON_HOUR := 19.5
const LAMPS_OFF_HOUR := 6.5
## Sun is above the horizon between these hours (arc), moon takes over after.
const SUNRISE_AT := 6.0
const SUNSET_AT := 20.0

const UPDATE_DT := 0.05
const SELECT_DT := 0.25
const SAVE_DT := 4.0

# ---- lamps
const LAMP_LIGHTS_MAX := 6            # real OmniLights alive at once (nearest to player)
const LAMP_RANGE := 8.5
const LAMP_ENERGY := 2.4
const LAMP_COLOR := Color(1.0, 0.76, 0.42)
const LAMP_FADE_S := 1.4              # on/off fade time of one lamp
const LAMP_STAGGER_S := 0.45          # delay between consecutive lamps
const LAMP_BULB_ENERGY := 4.5
const LAMP_HALO_ALPHA := 0.85         # additive billboard halo around the bulb
const LAMP_HALO_SIZE := 5.2
const LAMP_POOL_ALPHA := 0.7          # additive ground light pool
const LAMP_FADE_BEGIN := 36.0
const LAMP_FADE_LEN := 12.0

# ---- clouds
const CLOUD_COUNT := 16
const CLOUD_WIND := 1.6               # m/s
const CLOUD_WRAP := 300.0             # half-extent (x) before a cloud wraps around

# ---- keyframes (hour, then per-keyframe tables). Last hour entry (29) wraps to index 0.
const KF_H: Array[float] = [5.0, 6.5, 8.0, 12.5, 17.0, 19.0, 20.5, 22.0, 29.0]
const KF_TOP: Array[Color] = [
	Color(0.10, 0.14, 0.34), Color(0.35, 0.42, 0.75), Color(0.25, 0.52, 0.92), Color(0.22, 0.50, 0.92),
	Color(0.26, 0.50, 0.90), Color(0.33, 0.32, 0.65), Color(0.18, 0.20, 0.48), Color(0.08, 0.11, 0.30)]
const KF_HOR: Array[Color] = [
	Color(0.26, 0.30, 0.54), Color(1.00, 0.66, 0.45), Color(0.80, 0.90, 1.00), Color(0.72, 0.88, 1.00),
	Color(0.85, 0.88, 0.92), Color(1.00, 0.55, 0.28), Color(0.62, 0.38, 0.50), Color(0.20, 0.26, 0.50)]
const KF_GND: Array[Color] = [
	Color(0.12, 0.15, 0.28), Color(0.55, 0.42, 0.45), Color(0.55, 0.72, 0.90), Color(0.45, 0.70, 0.90),
	Color(0.50, 0.65, 0.80), Color(0.50, 0.35, 0.42), Color(0.22, 0.22, 0.38), Color(0.10, 0.13, 0.26)]
const KF_SUN: Array[Color] = [
	Color(1.0, 0.60, 0.40), Color(1.0, 0.65, 0.40), Color(1.0, 0.93, 0.80), Color(1.0, 0.96, 0.88),
	Color(1.0, 0.88, 0.70), Color(1.0, 0.55, 0.30), Color(1.0, 0.50, 0.30), Color(1.0, 0.50, 0.30)]
const KF_SUN_E: Array[float] = [0.0, 0.55, 0.8, 0.85, 0.8, 0.6, 0.0, 0.0]
const KF_AMB: Array[Color] = [
	Color(0.36, 0.43, 0.72), Color(0.78, 0.68, 0.78), Color(0.65, 0.78, 0.95), Color(0.62, 0.77, 0.96),
	Color(0.65, 0.77, 0.94), Color(0.78, 0.60, 0.70), Color(0.50, 0.50, 0.80), Color(0.34, 0.42, 0.72)]
const KF_AMB_E: Array[float] = [0.55, 0.42, 0.42, 0.42, 0.42, 0.40, 0.5, 0.55]
const KF_CLOUD: Array[Color] = [
	Color(0.30, 0.35, 0.58), Color(1.00, 0.75, 0.65), Color(1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0),
	Color(1.0, 0.98, 0.95), Color(1.00, 0.60, 0.42), Color(0.50, 0.40, 0.58), Color(0.24, 0.30, 0.50)]

const MOON_COLOR := Color(0.62, 0.72, 1.0)
const MOON_ENERGY := 0.4
const AUTUMN_TOP := Color(0.38, 0.52, 0.85)
const AUTUMN_HOR := Color(1.0, 0.84, 0.62)
const AUTUMN_SUN := Color(1.0, 0.86, 0.68)
## Ada 3 "winter": cool pale-blue daylight
const WINTER_TOP := Color(0.42, 0.62, 0.92)
const WINTER_HOR := Color(0.86, 0.93, 1.0)
const WINTER_SUN := Color(1.0, 0.95, 0.9)

const SKY_SHADER := """
shader_type sky;
uniform vec3 top_col : source_color = vec3(0.2, 0.5, 0.9);
uniform vec3 hor_col : source_color = vec3(0.7, 0.88, 1.0);
uniform vec3 gnd_col : source_color = vec3(0.4, 0.6, 0.8);
uniform vec3 sun_col : source_color = vec3(1.0, 0.9, 0.6);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform float glow = 0.0;
uniform float star_vis = 0.0;
uniform float sun_r = 0.075;
uniform float moon_r = 0.06;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float disc(vec3 d, vec3 c, float r) {
	float a = acos(clamp(dot(d, c), -1.0, 1.0));
	return 1.0 - smoothstep(r * 0.9, r, a);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 col = mix(hor_col, top_col, pow(clamp(h, 0.0, 1.0), 0.5));
	col = mix(col, gnd_col, smoothstep(0.0, 0.3, -h));
	float sd = max(dot(d, sun_dir), 0.0);
	// warm glow around the sun near the horizon
	col = mix(col, sun_col, clamp(pow(sd, 6.0) * glow * (1.0 - clamp(h * 1.4, 0.0, 1.0)), 0.0, 0.85));
	// stars
	if (star_vis > 0.01 && h > 0.0) {
		vec3 p = d * 90.0;
		vec3 id = floor(p);
		float r = hash13(id);
		if (r > 0.993) {
			vec3 f = fract(p) - 0.5;
			vec3 off = (vec3(hash13(id + 7.3), hash13(id + 3.1), hash13(id + 1.7)) - 0.5) * 0.4;
			float s = smoothstep(0.32, 0.0, length(f - off));
			float tw = 0.75 + 0.25 * sin(TIME * 2.5 + r * 400.0);
			col += vec3(0.85, 0.9, 1.0) * s * tw * star_vis * smoothstep(0.0, 0.12, h) * 1.4;
		}
	}
	// sun disc + halo
	float above_s = smoothstep(-0.04, 0.03, sun_dir.y);
	col += sun_col * (pow(sd, 48.0) * 0.45 + pow(sd, 400.0) * 0.6) * above_s;
	col = mix(col, vec3(1.0, 0.97, 0.8) * 1.6, disc(d, sun_dir, sun_r) * above_s);
	// moon
	float above_m = smoothstep(-0.04, 0.03, moon_dir.y);
	float md = max(dot(d, moon_dir), 0.0);
	col += vec3(0.5, 0.6, 0.9) * pow(md, 120.0) * 0.35 * above_m;
	vec3 perp = normalize(cross(moon_dir, vec3(0.0, 1.0, 0.0)));
	float m1 = disc(d, moon_dir, moon_r);
	float m2 = disc(d, normalize(moon_dir + perp * moon_r * 0.6 + vec3(0.0, moon_r * 0.2, 0.0)), moon_r * 0.95);
	vec3 moon_c = vec3(0.95, 0.96, 0.85) * (1.0 - 0.32 * m2) * 1.25;
	col = mix(col, moon_c, m1 * above_m);
	col += (fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 160.0;   // anti-banding
	COLOR = col;
}
"""

const CLOUD_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;
uniform vec3 tint : source_color = vec3(1.0);
uniform float wind = 1.6;
uniform float wrap_half = 300.0;
varying float up;
void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	float x = mod(center.x + TIME * wind + wrap_half, 2.0 * wrap_half) - wrap_half;
	VERTEX.x += (x - center.x) / MODEL_MATRIX[0].x;
	up = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
}
void fragment() {
	ALBEDO = tint * COLOR.rgb * (0.86 + 0.14 * up);
}
"""

var hour: float = START_HOUR
## Multiplier for tests / debugging (1 = normal speed).
var time_scale: float = 1.0
var map_id: String = "island"
var sun_light: DirectionalLight3D
var moon_light: DirectionalLight3D
var env: Environment

var _world: Node
var _sky_mat: ShaderMaterial
var _cloud_mat: ShaderMaterial
var _clouds: MultiMeshInstance3D
var _window_mat: StandardMaterial3D

## Compatibility (OpenGL) renderer shades a bit brighter / hotter than Mobile: scale to match the tuned look.
var _compat: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility"
var _sun_k: float = 0.6 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0
var _sun_dir := Vector3.UP
var _night_f: float = 0.0
var _sun_shadow_on: bool = true
var _glow_on: bool = false

# lamp arrays (parallel)
var _lamp_nodes: Array[Node3D] = []
var _lamp_light: Array[OmniLight3D] = []
var _lamp_bulb: Array[StandardMaterial3D] = []
var _lamp_pool: Array[StandardMaterial3D] = []
var _lamp_halo: Array[StandardMaterial3D] = []
var _lamp_level := PackedFloat32Array()
var _lamp_target := PackedByteArray()      # 0/1 current commanded state
var _lamp_delay := PackedFloat32Array()    # seconds until lamp follows the want-state
var _lamp_sel := PackedFloat32Array()      # smoothed "has a real light" weight
var _lamp_selwant := PackedByteArray()
var _lamp_dist := PackedFloat32Array()
var _lamps_want: bool = false

var _t_update: float = 0.0
var _t_select: float = 0.0
var _t_save: float = 0.0
var _player: Node3D


func _enter_tree() -> void:
	add_to_group("day_night")


func _ready() -> void:
	process_priority = 50
	hour = fposmod(float(GameState.get_data(SAVE_KEY, START_HOUR)), 24.0)
	if not GameState.game_event.is_connected(_on_game_event):
		GameState.game_event.connect(_on_game_event)


## Call once after adding the node. `world` = the map root (holds WorldEnvironment / Sun Light).
func setup(world: Node, p_map_id: String = "island") -> void:
	_world = world
	map_id = p_map_id
	_find_or_make_env_and_lights()
	_setup_sky()
	_replace_old_sky_props()
	_build_clouds()
	_window_mat = Props.window_material()
	_setup_lamps()
	Quality.apply_vis_ranges(get_parent())
	_lamps_want = _lamps_should_be_on(hour)
	_apply(true)


func _exit_tree() -> void:
	store()


## Re-read the Quality tunables (called after the player changes the graphics setting live).
func apply_quality() -> void:
	if sun_light == null or env == null:
		return
	sun_light.shadow_enabled = sun_light.visible and Quality.sun_shadows
	sun_light.directional_shadow_max_distance = Quality.shadow_distance
	env.fog_enabled = Quality.fog_on
	if _clouds != null and is_instance_valid(_clouds):
		_clouds.queue_free()
	_build_clouds()
	_apply(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		store()
		GameState.save_game()


# ---------------------------------------------------------------- public API

func set_hour(h: float, snap: bool = true) -> void:
	hour = fposmod(h, 24.0)
	_lamps_want = _lamps_should_be_on(hour)
	_apply(snap)


func store() -> void:
	GameState.set_data(SAVE_KEY, snappedf(hour, 0.001))


func is_night() -> bool:
	return _lamps_should_be_on(hour)


func night_factor() -> float:
	return _night_f


func lamp_count() -> int:
	return _lamp_nodes.size()


func lamp_level(i: int) -> float:
	return _lamp_level[i]


func lamps_lit_count() -> int:
	var n := 0
	for i in _lamp_level.size():
		if _lamp_level[i] > 0.99:
			n += 1
	return n


## Number of lamp OmniLights currently enabled.
func active_light_count() -> int:
	var n := 0
	for l in _lamp_light:
		if l.visible:
			n += 1
	return n


## Total directional light energy (sun + moon).
func total_directional_energy() -> float:
	var e := 0.0
	if sun_light != null and sun_light.visible:
		e += sun_light.light_energy
	if moon_light != null and moon_light.visible:
		e += moon_light.light_energy
	return e


func ambient_energy() -> float:
	return env.ambient_light_energy if env != null else 0.0


## Seconds of real time for one full day.
static func day_length_s() -> float:
	return DAY_S + SUNSET_S + NIGHT_S + SUNRISE_S


# ---------------------------------------------------------------- clock

static func hours_per_second(h: float) -> float:
	if h >= 7.0 and h < 19.0:
		return 12.0 / DAY_S
	if h >= 19.0 and h < 21.0:
		return 2.0 / SUNSET_S
	if h >= 5.0 and h < 7.0:
		return 2.0 / SUNRISE_S
	return 8.0 / NIGHT_S


func _lamps_should_be_on(h: float) -> bool:
	return h >= LAMPS_ON_HOUR or h < LAMPS_OFF_HOUR


func _process(delta: float) -> void:
	hour += hours_per_second(hour) * delta * time_scale
	if hour >= 24.0:
		hour -= 24.0
	_t_save += delta
	if _t_save >= SAVE_DT:
		_t_save = 0.0
		store()
	var want := _lamps_should_be_on(hour)
	if want != _lamps_want:
		_lamps_want = want
		for i in _lamp_delay.size():
			_lamp_delay[i] = i * LAMP_STAGGER_S
	_update_lamps(delta)
	_t_update += delta
	if _t_update >= UPDATE_DT:
		_t_update = 0.0
		_apply(false)


func _on_game_event(event_name: String, _payload: Dictionary) -> void:
	if event_name == "wake":
		set_hour(WAKE_HOUR, true)
		store()


# ---------------------------------------------------------------- environment lookup

func _find_or_make_env_and_lights() -> void:
	var host: Node = _world if _world != null else get_parent()
	var we: WorldEnvironment = null
	if host != null:
		we = host.find_child("WorldEnvironment", true, false) as WorldEnvironment
		if we == null and get_parent() != null:
			we = get_parent().find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we == null:
		we = WorldEnvironment.new()
		we.name = "WorldEnvironment"
		we.environment = Environment.new()
		add_child(we)
	if we.environment == null:
		we.environment = Environment.new()
	env = we.environment
	var root: Node = get_parent() if get_parent() != null else host
	if root != null:
		for n in root.find_children("*", "DirectionalLight3D", true, false):
			if n != moon_light:
				sun_light = n as DirectionalLight3D
				break
	if sun_light == null:
		sun_light = DirectionalLight3D.new()
		sun_light.name = "Sun Light"
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun_light.directional_shadow_max_distance = 60.0
		add_child(sun_light)
	sun_light.shadow_enabled = Quality.sun_shadows
	sun_light.directional_shadow_max_distance = minf(sun_light.directional_shadow_max_distance, Quality.shadow_distance)
	sun_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun_light.shadow_blur = 1.45
	sun_light.shadow_opacity = 0.84
	sun_light.shadow_normal_bias = 0.72
	moon_light = DirectionalLight3D.new()
	moon_light.name = "Moon Light"
	moon_light.light_color = MOON_COLOR
	moon_light.light_energy = MOON_ENERGY
	moon_light.shadow_enabled = false
	moon_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	moon_light.light_specular = 0.0
	add_child(moon_light)


func _setup_sky() -> void:
	var sh := Shader.new()
	sh.code = SKY_SHADER
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = sh
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.94
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.01
	env.adjustment_contrast = 1.035
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	if not Quality.sky_on:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.5, 0.72, 1.0)
	# ambient from a plain colour: no per-frame sky radiance re-render
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = Quality.fog_on
	env.fog_sky_affect = 0.0
	env.glow_enabled = false
	# Compatibility (4.7) supports glow, but without HDR buffers only a low threshold catches the bulbs.
	env.glow_intensity = 0.55 if _compat else 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.95 if _compat else 1.6
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_normalized = false
	_glow_on = false


## Old per-world cute sun mesh and cloud MultiMesh are replaced by the sky shader / our clouds.
func _replace_old_sky_props() -> void:
	if _world == null:
		return
	var old_sun := _world.get_node_or_null("Sun")
	if old_sun != null:
		old_sun.queue_free()
	var old_clouds: Variant = _world.get("clouds_root")
	if old_clouds != null and is_instance_valid(old_clouds):
		(old_clouds as Node).queue_free()
		_world.set("clouds_root", null)


# ---------------------------------------------------------------- clouds

func _build_clouds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var puffs: Array[Transform3D] = []
	var cols: Array[Color] = []
	for i in Quality.cloud_count:
		var a := rng.randf() * TAU
		var r := rng.randf_range(40.0, 250.0)
		var cx := clampf(cos(a) * r, -CLOUD_WRAP * 0.9, CLOUD_WRAP * 0.9)
		var before := puffs.size()
		Props.make_cloud_puffs(rng, Vector3(cx, rng.randf_range(55.0, 95.0), sin(a) * r), puffs)
		var shade := rng.randf_range(0.92, 1.0)
		for k in range(before, puffs.size()):
			cols.append(Color(shade, shade, shade))
	var sph := SphereMesh.new()
	sph.radius = 1.0
	sph.height = 2.0
	sph.radial_segments = 10
	sph.rings = 5
	var sh := Shader.new()
	sh.code = CLOUD_SHADER
	_cloud_mat = ShaderMaterial.new()
	_cloud_mat.shader = sh
	_cloud_mat.set_shader_parameter(&"wind", CLOUD_WIND)
	_cloud_mat.set_shader_parameter(&"wrap_half", CLOUD_WRAP)
	_clouds = Props.make_multimesh(sph, _cloud_mat, puffs, cols)
	_clouds.name = "Clouds"
	_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clouds.custom_aabb = AABB(Vector3(-CLOUD_WRAP - 40.0, 0.0, -320.0), Vector3(2.0 * CLOUD_WRAP + 80.0, 160.0, 640.0))
	add_child(_clouds)


# ---------------------------------------------------------------- lamps

func _setup_lamps() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.3, 0.65, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	var pool_mesh := PlaneMesh.new()
	pool_mesh.size = Vector2(LAMP_RANGE * 1.25, LAMP_RANGE * 1.25)
	var halo_mesh := QuadMesh.new()
	halo_mesh.size = Vector2(LAMP_HALO_SIZE, LAMP_HALO_SIZE)
	var tree := get_tree()
	if tree == null:
		return
	for n in tree.get_nodes_in_group("street_lamp"):
		var lamp := n as Node3D
		if lamp == null or (_world != null and not _world.is_ancestor_of(lamp)):
			continue
		var idx := _lamp_nodes.size()
		_lamp_nodes.append(lamp)
		# bulb: own emissive material so lamps fade independently
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color(0.9, 0.86, 0.7)
		bm.emission_enabled = true
		bm.emission = Color(1.0, 0.84, 0.48)
		bm.emission_energy_multiplier = 0.0
		var bulb := lamp.get_node_or_null("Bulb") as MeshInstance3D
		var bulb_y := 3.6
		if bulb != null:
			bulb.material_override = bm
			bulb_y = bulb.position.y
		_lamp_bulb.append(bm)
		# real light
		var l := OmniLight3D.new()
		l.name = "LampLight"
		l.position = Vector3(0, bulb_y - 0.1, 0)
		l.light_color = LAMP_COLOR
		l.light_energy = 0.0
		l.omni_range = LAMP_RANGE
		l.omni_attenuation = 1.3
		l.light_specular = 0.25
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = LAMP_FADE_BEGIN
		l.distance_fade_length = LAMP_FADE_LEN
		l.visible = false
		lamp.add_child(l)
		_lamp_light.append(l)
		# ground light pool (fake bounce, additive, unshaded)
		var pm := _glow_material(tex)
		var pool := MeshInstance3D.new()
		pool.name = "LampPool"
		pool.mesh = pool_mesh
		pool.material_override = pm
		pool.position = Vector3(0, 0.09, 0)
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.add_child(pool)
		_lamp_pool.append(pm)
		# halo around the bulb
		var hm := _glow_material(tex)
		hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		var halo := MeshInstance3D.new()
		halo.name = "LampHalo"
		halo.mesh = halo_mesh
		halo.material_override = hm
		halo.position = Vector3(0, bulb_y, 0)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.add_child(halo)
		_lamp_halo.append(hm)
	var n_l := _lamp_nodes.size()
	_lamp_level.resize(n_l)
	_lamp_target.resize(n_l)
	_lamp_delay.resize(n_l)
	_lamp_sel.resize(n_l)
	_lamp_selwant.resize(n_l)
	_lamp_dist.resize(n_l)


func _glow_material(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = tex
	m.albedo_color = Color(1.0, 0.72, 0.38, 0.0)
	m.disable_fog = true
	m.disable_receive_shadows = true
	return m


func _select_lamps() -> void:
	var n := _lamp_nodes.size()
	if n == 0:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	var ref := Vector3.ZERO
	if _player != null:
		ref = _player.global_position
	else:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			ref = cam.global_position
	for i in n:
		_lamp_dist[i] = _lamp_nodes[i].global_position.distance_squared_to(ref)
		_lamp_selwant[i] = 0
	for _k in mini(mini(LAMP_LIGHTS_MAX, Quality.max_lamp_lights), n):
		var best := -1
		var bd := INF
		for i in n:
			if _lamp_selwant[i] == 0 and _lamp_dist[i] < bd:
				bd = _lamp_dist[i]
				best = i
		if best >= 0:
			_lamp_selwant[best] = 1


func _update_lamps(delta: float) -> void:
	var n := _lamp_nodes.size()
	if n == 0:
		return
	_t_select += delta
	if _t_select >= SELECT_DT:
		_t_select = 0.0
		_select_lamps()
	var want: int = 1 if _lamps_want else 0
	var step := delta / LAMP_FADE_S
	for i in n:
		if _lamp_target[i] != want:
			_lamp_delay[i] -= delta
			if _lamp_delay[i] <= 0.0:
				_lamp_target[i] = want
		var lv: float = move_toward(_lamp_level[i], float(_lamp_target[i]), step)
		var sl: float = move_toward(_lamp_sel[i], float(_lamp_selwant[i]), delta * 2.5)
		if lv != _lamp_level[i] or sl != _lamp_sel[i]:
			_lamp_level[i] = lv
			_lamp_sel[i] = sl
			_write_lamp(i)


func _write_lamp(i: int) -> void:
	var lv := _lamp_level[i]
	var sm := lv * lv * (3.0 - 2.0 * lv)
	_lamp_bulb[i].emission_energy_multiplier = sm * LAMP_BULB_ENERGY
	var lamp := _lamp_nodes[i]
	var on := sm > 0.01
	for nm in ["LampPool", "LampHalo"]:
		var q := lamp.get_node_or_null(nm) as Node3D
		if q != null and q.visible != on:
			q.visible = on
	var pc := _lamp_pool[i].albedo_color
	pc.a = sm * LAMP_POOL_ALPHA
	_lamp_pool[i].albedo_color = pc
	var hc := _lamp_halo[i].albedo_color
	hc.a = sm * LAMP_HALO_ALPHA
	_lamp_halo[i].albedo_color = hc
	var e := sm * _lamp_sel[i] * LAMP_ENERGY
	var l := _lamp_light[i]
	l.light_energy = e
	l.visible = e > 0.01


# ---------------------------------------------------------------- per-update lighting

func _keyframe_seg(h: float) -> Vector2:
	# returns (index, t)
	var hh := h
	if hh < KF_H[0]:
		hh += 24.0
	var i := 0
	while i < KF_H.size() - 2 and hh >= KF_H[i + 1]:
		i += 1
	var t := clampf((hh - KF_H[i]) / (KF_H[i + 1] - KF_H[i]), 0.0, 1.0)
	return Vector2(float(i), t * t * (3.0 - 2.0 * t))


func _sun_direction(h: float) -> Vector3:
	var hh := h
	if hh < SUNRISE_AT:
		hh += 24.0
	var a: float
	if hh < SUNSET_AT:
		a = (hh - SUNRISE_AT) / (SUNSET_AT - SUNRISE_AT) * PI
	else:
		a = PI + (hh - SUNSET_AT) / (SUNRISE_AT + 24.0 - SUNSET_AT) * PI
	var s := sin(a)
	var d := Vector3(cos(a), s, 0.6 * s).normalized()
	return d.rotated(Vector3.UP, deg_to_rad(-35.0))


func _apply(snap: bool) -> void:
	if env == null or sun_light == null:
		return
	var seg := _keyframe_seg(hour)
	var i0 := int(seg.x)
	var i1 := (i0 + 1) % KF_TOP.size()
	var t := seg.y
	var top := KF_TOP[i0].lerp(KF_TOP[i1], t)
	var hor := KF_HOR[i0].lerp(KF_HOR[i1], t)
	var gnd := KF_GND[i0].lerp(KF_GND[i1], t)
	var sun_c := KF_SUN[i0].lerp(KF_SUN[i1], t)
	var sun_e := lerpf(KF_SUN_E[i0], KF_SUN_E[i1], t)
	var amb_c := KF_AMB[i0].lerp(KF_AMB[i1], t)
	var amb_e := lerpf(KF_AMB_E[i0], KF_AMB_E[i1], t)
	var cloud_c := KF_CLOUD[i0].lerp(KF_CLOUD[i1], t)

	var sd := _sun_direction(hour)
	_sun_dir = sd
	var day_f := smoothstep(-0.02, 0.35, sd.y)
	_night_f = 1.0 - smoothstep(-0.18, 0.08, sd.y)
	if map_id == "autumn":
		# keep the warm autumn look in daylight
		top = top.lerp(AUTUMN_TOP, day_f * 0.7)
		hor = hor.lerp(AUTUMN_HOR, day_f * 0.7)
		sun_c = sun_c.lerp(AUTUMN_SUN, day_f * 0.6)
	elif map_id == "winter":
		top = top.lerp(WINTER_TOP, day_f * 0.7)
		hor = hor.lerp(WINTER_HOR, day_f * 0.75)
		sun_c = sun_c.lerp(WINTER_SUN, day_f * 0.6)

	# sun
	var elev := smoothstep(-0.02, 0.12, sd.y)
	var se := sun_e * elev
	sun_light.light_color = sun_c.lerp(Color(1.0, 0.92, 0.81), 0.22 * day_f)
	sun_light.light_energy = se * _sun_k
	var vis := se > 0.02
	sun_light.visible = vis
	if vis != _sun_shadow_on:
		_sun_shadow_on = vis
		sun_light.shadow_enabled = vis and Quality.sun_shadows
	if vis:
		sun_light.basis = Basis.looking_at(-sd, Vector3.UP)
	# moon (opposite the sun)
	var md := -sd
	var me := MOON_ENERGY * smoothstep(-0.05, 0.3, md.y) * _night_f
	moon_light.light_energy = me
	moon_light.visible = me > 0.01
	if moon_light.visible:
		moon_light.basis = Basis.looking_at(-md, Vector3.UP)

	# ambient + fog
	env.ambient_light_color = amb_c
	env.ambient_light_energy = amb_e * (0.8 if _compat else 1.0) * (1.0 - 0.12 * day_f)
	env.fog_light_color = hor.lerp(amb_c, 0.15)
	var want_glow := _night_f > 0.05 and Quality.tier == Quality.Tier.HIGH   # full-screen glow pass: HIGH only
	if want_glow != _glow_on:
		_glow_on = want_glow
		env.glow_enabled = want_glow

	# sky shader
	_sky_mat.set_shader_parameter(&"top_col", top)
	_sky_mat.set_shader_parameter(&"hor_col", hor)
	_sky_mat.set_shader_parameter(&"gnd_col", gnd)
	_sky_mat.set_shader_parameter(&"sun_col", sun_c)
	_sky_mat.set_shader_parameter(&"sun_dir", sd)
	_sky_mat.set_shader_parameter(&"moon_dir", md)
	_sky_mat.set_shader_parameter(&"glow", clampf(1.0 - absf(sd.y) * 4.0, 0.0, 1.0))
	_sky_mat.set_shader_parameter(&"star_vis", smoothstep(0.04, -0.14, sd.y))
	_cloud_mat.set_shader_parameter(&"tint", cloud_c)

	# village windows glow warm at night
	if _window_mat != null:
		_window_mat.emission_energy_multiplier = _night_f * 0.7
	# the player's house (glass is see-through by day, warm and more opaque at night)
	var hg := Props.house_glass_material()
	hg.emission_energy_multiplier = _night_f * 1.1
	hg.albedo_color.a = lerpf(0.5, 0.8, _night_f)

	if snap:
		var want: int = 1 if _lamps_want else 0
		for k in _lamp_nodes.size():
			_lamp_target[k] = want
			_lamp_level[k] = float(want)
			_lamp_delay[k] = 0.0
		_select_lamps()
		for k in _lamp_nodes.size():
			_lamp_sel[k] = float(_lamp_selwant[k])
			_write_lamp(k)
