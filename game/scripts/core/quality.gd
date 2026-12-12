extends Node
## Autoload "Quality": automatic graphics tier (LOW / MEDIUM / HIGH).
##
## - Detected from platform + GPU name (see _detect). Override: user://settings.cfg
##   [graphics] quality = "auto"|"low"|"medium"|"high", or env MINIK_QUALITY (tests / debugging).
## - Applies viewport settings (3D render scale, MSAA, FXAA), frame cap, physics rate, camera far,
##   shadow atlas. Other systems read the tunables below (lamps, clouds, decor density, sun shadows).
## - In debug builds prints "PERF fps=.. draw_calls=.. objects=.. quality=.." every 5 s (logcat tag godot).

enum Tier { LOW, MEDIUM, HIGH }

const SETTINGS_PATH := "user://settings.cfg"
const TIER_NAMES := ["low", "medium", "high"]
const PERF_INTERVAL := 5.0

var tier: int = Tier.HIGH
var tier_name: String = "high"
var adapter: String = ""

# ---- tunables (set by _apply_tier)
var render_scale: float = 1.0
var max_lamp_lights: int = 6
var cloud_count: int = 16
## Fraction (0..1] of purely decorative multimesh instances (flowers, bushes) that are drawn.
var density: float = 1.0
var sun_shadows: bool = true
var shadow_distance: float = 60.0
var camera_far: float = 1000.0
var fps_cap: int = 0
var physics_ticks: int = 60
var fog_on: bool = true
## Villagers farther than this (m) from the player only tick slowly and are not animated.
var villager_far: float = 60.0
## 0 = untouched, 1 = specular off, 2 = specular off + per-vertex lighting (cheapest fragment cost).
var mat_lite: int = 0
var _lite_done := {}
var sky_on: bool = true
var _off_nodes: PackedStringArray = []
var _off_t: float = 0.0
## Non-multimesh decor farther than this (m) is not rendered (0 = off).
var vis_range: float = 0.0

signal tier_changed(tier_name: String)

var _perf_t: float = 0.0
var _blob_tex: Texture2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	adapter = RenderingServer.get_video_adapter_name()
	tier = _detect()
	tier_name = TIER_NAMES[tier]
	_apply_tier()
	get_tree().node_added.connect(_on_node_added)
	print("QUALITY tier=%s adapter=\"%s\" renderer=%s scale=%.2f lamps=%d clouds=%d density=%.2f shadows=%s far=%.0f fps_cap=%d phys=%d" % [
		tier_name, adapter, RenderingServer.get_current_rendering_method(), render_scale, max_lamp_lights,
		cloud_count, density, str(sun_shadows), camera_far, fps_cap, physics_ticks])


func _process(delta: float) -> void:
	if not OS.is_debug_build():
		return
	if _off_t >= 0.0:
		_off_t += delta
		if _off_t > 5.0:
			_off_t = -1.0
			var sc := get_tree().current_scene
			if sc != null:
				var names := []
				for c in sc.get_children():
					names.append(str(c.name))
					if _off_nodes.has(str(c.name)):
						c.process_mode = Node.PROCESS_MODE_DISABLED
						if "visible" in c:
							c.set("visible", false)
				for e in _off_nodes:
					if e.begins_with("class:"):
						for hn in sc.find_children("*", e.substr(6), true, false):
							hn.set("visible", false)
					elif "/" in e:
						var tn := sc.get_node_or_null(e)
						if tn != null and "visible" in tn:
							tn.set("visible", false)
				var wn := []
				var wo := sc.get_node_or_null("World")
				if wo != null:
					for c in wo.get_children():
						wn.append("%s:%s" % [c.name, c.get_class()])
				print("QUALITY world children: ", wn)
				print("QUALITY scene children: ", names, " disabled: ", _off_nodes)
	_perf_t += delta
	if _perf_t < PERF_INTERVAL:
		return
	_perf_t = 0.0
	print("PERF fps=%d draw_calls=%d objects=%d quality=%s prims=%d proc_ms=%.1f phys_ms=%.1f" % [
		int(Performance.get_monitor(Performance.TIME_FPS)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		tier_name,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])


## Persist a manual choice ("auto", "low", "medium", "high"). Does NOT re-apply; see apply_choice().
func set_override(name: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("graphics", "quality", name)
	cfg.save(SETTINGS_PATH)


## The saved choice: "auto" (default) or "low" / "medium" / "high".
func get_override() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return "auto"
	var v := str(cfg.get_value("graphics", "quality", "auto")).to_lower()
	return v if TIER_NAMES.has(v) else "auto"


## Tier suggested by the hardware (ignores the saved choice and MINIK_QUALITY).
func recommended_tier() -> int:
	return _detect_hw()


## Settings screen: persist the choice and apply it to the running game ("auto" = recommended tier).
func apply_choice(name: String) -> void:
	name = name.to_lower()
	set_override(name)
	var idx := TIER_NAMES.find(name)
	tier = idx if idx >= 0 else _detect_hw()
	tier_name = TIER_NAMES[tier]
	_apply_tier(true)
	_refresh_live()
	print("QUALITY live tier=%s (choice=%s) scale=%.2f lamps=%d clouds=%d density=%.2f shadows=%s far=%.0f fps_cap=%d" % [
		tier_name, name, render_scale, max_lamp_lights, cloud_count, density, str(sun_shadows), camera_far, fps_cap])
	tier_changed.emit(tier_name)


# ---------------------------------------------------------------- detection

func _detect() -> int:
	var forced := OS.get_environment("MINIK_QUALITY").strip_edges().to_lower()
	if forced.is_empty():
		var cfg := ConfigFile.new()
		if cfg.load(SETTINGS_PATH) == OK:
			forced = str(cfg.get_value("graphics", "quality", "auto")).to_lower()
	var idx := TIER_NAMES.find(forced)
	if idx >= 0:
		return idx
	return _detect_hw()


func _detect_hw() -> int:
	var gpu := adapter.to_lower()
	var mobile := OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web")
	if _matches(gpu, "adreno.*\\b[2345]\\d\\d\\b|mali-?4\\d\\d|mali-?t\\d+|mali-?g(3|5)\\d\\b|powervr|sgx|vivante|videocore|llvmpipe|swiftshader"):
		return Tier.LOW
	if mobile:
		if _matches(gpu, "adreno.*\\b[6-9]\\d\\d\\b|mali-?g(7|8|9)\\d|apple|xclipse"):
			return Tier.MEDIUM
		return Tier.LOW
	return Tier.HIGH


static func _matches(text: String, pattern: String) -> bool:
	var re := RegEx.new()
	if re.compile(pattern) != OK:
		return false
	return re.search(text) != null


# ---------------------------------------------------------------- apply

func _apply_tier(live: bool = false) -> void:
	var vp := get_viewport()
	match tier:
		Tier.LOW:
			render_scale = 0.6
			max_lamp_lights = 2
			cloud_count = 6
			density = 0.4
			sun_shadows = false
			shadow_distance = 30.0
			camera_far = 220.0
			vis_range = 50.0
			mat_lite = 2
			villager_far = 38.0
			fps_cap = 30
			physics_ticks = 60   # car suspension / ramp tests fail at 30 Hz; keep 60
		Tier.MEDIUM:
			vis_range = 0.0
			mat_lite = 0
			villager_far = 60.0
			render_scale = 0.85
			max_lamp_lights = 3
			cloud_count = 10
			density = 0.7
			sun_shadows = true
			shadow_distance = 40.0
			camera_far = 500.0
			fps_cap = 60
			physics_ticks = 60
		_:
			vis_range = 0.0
			mat_lite = 0
			villager_far = 60.0
			render_scale = 1.0
			max_lamp_lights = 6
			cloud_count = 16
			density = 1.0
			sun_shadows = true
			shadow_distance = 60.0
			camera_far = 1000.0
			fps_cap = 0
			physics_ticks = 60
	if not live:
		_debug_tune()
	vp.msaa_3d = Viewport.MSAA_2X if tier == Tier.HIGH and not OS.has_feature("android") else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	if render_scale < 0.999:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = render_scale
	else:
		vp.scaling_3d_scale = 1.0
	# only touch these when the tier needs it (tests / tools set their own caps)
	if fps_cap > 0 or live:
		Engine.max_fps = fps_cap
	if physics_ticks != 60:
		Engine.physics_ticks_per_second = physics_ticks
	RenderingServer.directional_shadow_atlas_set_size(1024 if tier == Tier.LOW else (2048 if tier == Tier.MEDIUM else 4096), true)


func _on_node_added(n: Node) -> void:
	if n is Camera3D:
		var cam := n as Camera3D
		if not cam.has_meta("far0"):
			cam.set_meta("far0", cam.far)
		cam.far = minf(cam.far, camera_far)
		if mat_lite > 0:
			_raise_near.call_deferred(cam)
	elif n is DirectionalLight3D:
		var dl := n as DirectionalLight3D
		dl.directional_shadow_max_distance = minf(dl.directional_shadow_max_distance, shadow_distance)
		if not sun_shadows:
			dl.shadow_enabled = false
	elif mat_lite > 0 and (n is MeshInstance3D or n is MultiMeshInstance3D):
		_lite_materials.call_deferred(n as GeometryInstance3D)
	elif not sun_shadows and n is CharacterBody3D and n.is_in_group("player"):
		_add_blob_shadow(n as Node3D, 0.55)


## 24-bit (or worse) depth on phones: near=0.05 makes thin paving/decals z-fight with the terrain.
func _raise_near(cam: Camera3D) -> void:
	if is_instance_valid(cam) and cam.near < 0.1:
		cam.near = 0.1


## Cheap fake shadow (soft dark disc on the ground) used when real sun shadows are off.
func _add_blob_shadow(parent: Node3D, radius: float) -> void:
	if _blob_tex == null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		grad.colors = PackedColorArray([Color(0, 0, 0, 0.5), Color(0, 0, 0, 0.3), Color(0, 0, 0, 0)])
		var gt := GradientTexture2D.new()
		gt.gradient = grad
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		_blob_tex = gt
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _blob_tex
	m.disable_fog = true
	var q := PlaneMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	var mi := MeshInstance3D.new()
	mi.name = "BlobShadow"
	mi.mesh = q
	mi.material_override = m
	mi.position = Vector3(0, 0.05, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child.call_deferred(mi)


## Debug builds only: user://settings.cfg [tune] keys override tier values (perf experiments over adb run-as).
func _debug_tune() -> void:
	if not OS.is_debug_build():
		return
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK or not cfg.has_section("tune"):
		return
	render_scale = float(cfg.get_value("tune", "scale", render_scale))
	max_lamp_lights = int(cfg.get_value("tune", "lamps", max_lamp_lights))
	cloud_count = int(cfg.get_value("tune", "clouds", cloud_count))
	density = float(cfg.get_value("tune", "density", density))
	sun_shadows = bool(cfg.get_value("tune", "shadows", sun_shadows))
	camera_far = float(cfg.get_value("tune", "far", camera_far))
	fps_cap = int(cfg.get_value("tune", "fps", fps_cap))
	fog_on = bool(cfg.get_value("tune", "fog", fog_on))
	sky_on = bool(cfg.get_value("tune", "sky", sky_on))
	mat_lite = int(cfg.get_value("tune", "mat", mat_lite))
	vis_range = float(cfg.get_value("tune", "vis", vis_range))
	_off_nodes = str(cfg.get_value("tune", "off", "")).split(",", false)
	print("QUALITY tune overrides applied")


## Call once after the world is built: small non-multimesh decor beyond vis_range is not drawn (LOW tier).
func apply_vis_ranges(root: Node) -> int:
	if mat_lite > 0:
		for m in root.find_children("*", "GeometryInstance3D", true, false):
			_lite_materials(m as GeometryInstance3D)
	var n := 0
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.has_meta("qvis"):            # set by an earlier pass: follow the current tier
			if vis_range > 0.0:
				mi.visibility_range_end = vis_range
				n += 1
			else:
				mi.visibility_range_end = 0.0
				mi.remove_meta("qvis")
			continue
		if vis_range <= 0.0 or mi.mesh == null or mi.visibility_range_end > 0.0 or mi.top_level or mi.has_meta("qvis_skip"):
			continue
		var sz := mi.mesh.get_aabb().size
		if maxf(sz.x, maxf(sz.y, sz.z)) > 40.0:
			continue
		mi.visibility_range_end = vis_range
		mi.set_meta("qvis", true)
		n += 1
	print("QUALITY vis_range=%.0f applied to %d meshes" % [vis_range, n])
	return n


## Cheaper shading for LOW: no specular, optionally per-vertex lighting (low-poly flat faces look the same).
func _lite_materials(gi: GeometryInstance3D) -> void:
	if not is_instance_valid(gi):
		return
	_lite_one(gi.material_override)
	if gi is MeshInstance3D:
		var mi := gi as MeshInstance3D
		if mi.mesh == null:
			return
		for i in mi.mesh.get_surface_count():
			_lite_one(mi.get_surface_override_material(i))
			_lite_one(mi.mesh.surface_get_material(i))
	elif gi is MultiMeshInstance3D:
		var mm := (gi as MultiMeshInstance3D).multimesh
		if mm != null and mm.mesh != null:
			for i in mm.mesh.get_surface_count():
				_lite_one(mm.mesh.surface_get_material(i))


func _lite_one(m: Material) -> void:
	var sm := m as StandardMaterial3D
	if sm == null or _lite_done.has(sm):
		return
	if sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		_lite_done[sm] = null
		return
	_lite_done[sm] = [sm.specular_mode, sm.metallic_specular, sm.shading_mode]   # originals (restored live)
	_lite_set(sm)


func _lite_set(sm: StandardMaterial3D) -> void:
	var o: Variant = _lite_done.get(sm)
	if o == null:
		return
	if mat_lite >= 1:
		sm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		sm.metallic_specular = 0.0
	else:
		sm.specular_mode = o[0]
		sm.metallic_specular = o[1]
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX if mat_lite >= 2 else o[2]


## Re-run the tier-dependent parts on the live scene (graphics setting changed in the Settings screen).
func _refresh_live() -> void:
	var tree := get_tree()
	var scene := tree.current_scene
	for cam in _all(scene, "Camera3D"):
		var c := cam as Camera3D
		if not c.has_meta("far0"):
			c.set_meta("far0", c.far)
		c.far = minf(float(c.get_meta("far0")), camera_far)
	for k in _lite_done.keys():
		_lite_set(k as StandardMaterial3D)
	if scene != null:
		apply_vis_ranges(scene)
		for mmi in _all(scene, "MultiMeshInstance3D"):
			var mm := (mmi as MultiMeshInstance3D)
			if mm.has_meta("qvis_mm"):
				mm.visibility_range_end = vis_range * 1.6 if vis_range > 0.0 else 0.0
			if mm.has_meta("thin_total") and mm.multimesh != null:
				var total := int(mm.get_meta("thin_total"))
				mm.multimesh.visible_instance_count = int(ceil(total * density)) if density < 0.999 else -1
	for p in tree.get_nodes_in_group("player"):
		var blob := p.get_node_or_null("BlobShadow")
		if sun_shadows and blob != null:
			blob.queue_free()
		elif not sun_shadows and blob == null and p is Node3D:
			_add_blob_shadow(p as Node3D, 0.55)
	var dn := tree.get_first_node_in_group("day_night")
	if dn != null and dn.has_method("apply_quality"):
		dn.call("apply_quality")


func _all(root: Node, cls: String) -> Array:
	return root.find_children("*", cls, true, false) if root != null else []
