extends Node3D
## One farm plot: tilled soil + crop visual + Interactable. State lives in `data`
## ({} = empty, else {crop, w (waters given), t (unix time of last water)}).

const CropData := preload("res://scripts/features/farm/crop_data.gd")
const CropVisual := preload("res://scripts/features/farm/crop_visual.gd")
const Props := preload("res://scripts/world/props.gd")
const SignBuilder := preload("res://scripts/core/sign_builder.gd")
const PlotTimer := preload("res://scripts/features/farm/plot_timer.gd")
const StoreData := preload("res://scripts/features/store/store_data.gd")
const WaterCan := preload("res://scripts/features/farm/water_can.gd")

const SOIL_DRY := Color(0.48, 0.32, 0.18)
const SOIL_WET := Color(0.26, 0.16, 0.09)
const SOIL_LOCKED := Color(0.52, 0.47, 0.42)
const WOOD := Color(0.6, 0.4, 0.2)
const SIZE := 2.2
const TIMER_NEAR := 9.0     # full size inside this distance
const TIMER_FAR := 14.0     # hidden beyond this distance
const TIMER_SCALE := 1.25

static var _dash_cache: ArrayMesh = null
static var _dash_mat_cache: StandardMaterial3D = null

var farm: Node = null
var index: int = 0
var locked: bool = false
var field2: bool = false   # belongs to the purchasable 2nd field (locked as a whole; farm shows one sign)
var unlock_price: int = 0
var data: Dictionary = {}

var interactable: Interactable
var _soil: MeshInstance3D
var _crop: Node3D = null
var _fruit: Node3D = null
var _crop_id: String = ""
var _stage: int = -1
var _state: String = ""
var _tw: Tween = null
var _sign: Node3D = null
var _sign_next: Node3D
var _sign_later: Node3D
var _outline: MeshInstance3D
var _timer: Node3D
var _timer_scale: float = -1.0
var _spark: Node3D
var _can: Node3D = null
var _particles: CPUParticles3D = null
var _t: float = 0.0


func setup(p_farm: Node, p_index: int, p_locked: bool, p_price: int, p_data: Dictionary, p_field2: bool = false) -> void:
	field2 = p_field2
	farm = p_farm
	index = p_index
	locked = p_locked
	unlock_price = p_price
	data = p_data


func _ready() -> void:
	add_to_group("farm_plot2" if field2 else "farm_plot")
	_build_base()
	interactable = Interactable.new()
	interactable.radius = 1.5
	interactable.position = Vector3(0, 0.5, 0)
	interactable.interacted.connect(_on_interacted)
	add_child(interactable)
	set_process(false)
	refresh()


func _build_base() -> void:
	_soil = Props.add_box(self, Vector3(SIZE, 0.4, SIZE), Props.mat(SOIL_DRY), Vector3(0, -0.05, 0))
	var wm := Props.mat(WOOD)
	var h := SIZE * 0.5 + 0.06
	Props.add_box(self, Vector3(SIZE + 0.24, 0.26, 0.12), wm, Vector3(0, 0.1, h))
	Props.add_box(self, Vector3(SIZE + 0.24, 0.26, 0.12), wm, Vector3(0, 0.1, -h))
	Props.add_box(self, Vector3(0.12, 0.26, SIZE), wm, Vector3(h, 0.1, 0))
	Props.add_box(self, Vector3(0.12, 0.26, SIZE), wm, Vector3(-h, 0.1, 0))
	# ground-level dashed outline (locked plots only)
	_outline = MeshInstance3D.new()
	_outline.mesh = _dash_mesh()
	_outline.material_override = _dash_mat()
	_outline.position = Vector3(0, 0.17, 0)
	add_child(_outline)
	_outline.visible = false
	# growth timer / water / ripe billboard
	_timer = PlotTimer.new()
	_timer.position = Vector3(0, 2.0, 0)
	add_child(_timer)
	# sparkle indicator (ripe): orbits around the timer ring
	_spark = Node3D.new()
	_spark.position = Vector3(0, 0, 0.03)
	var sm := Props.mat_emissive(Color(1.0, 0.9, 0.2), 2.0)
	for i in 3:
		var a := deg_to_rad(35.0 + i * 55.0)
		Props.add_box(_spark, Vector3(0.1, 0.1, 0.1), sm, Vector3(cos(a) * 0.58, sin(a) * 0.58, 0), Vector3(45, 45, 0))
	_timer.add_child(_spark)
	_spark.visible = false


static func _dash_mesh() -> ArrayMesh:
	if _dash_cache != null:
		return _dash_cache
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var half := 0.95
	var n := 8
	var seg := (half * 2.0) / float(n)
	var wd := 0.07
	for side in 4:
		for i in n:
			var c0 := -half + seg * (float(i) + 0.2)
			var c1 := -half + seg * (float(i) + 0.8)
			var q: Array[Vector3] = []
			match side:
				0: q = [Vector3(c0, 0, -half - wd), Vector3(c1, 0, -half - wd), Vector3(c1, 0, -half + wd), Vector3(c0, 0, -half + wd)]
				1: q = [Vector3(c0, 0, half - wd), Vector3(c1, 0, half - wd), Vector3(c1, 0, half + wd), Vector3(c0, 0, half + wd)]
				2: q = [Vector3(-half - wd, 0, c0), Vector3(-half + wd, 0, c0), Vector3(-half + wd, 0, c1), Vector3(-half - wd, 0, c1)]
				_: q = [Vector3(half - wd, 0, c0), Vector3(half + wd, 0, c0), Vector3(half + wd, 0, c1), Vector3(half - wd, 0, c1)]
			# make sure the winding faces up
			var nrm := (q[1] - q[0]).cross(q[2] - q[0])
			if nrm.y < 0.0:
				q.reverse()
			for k in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(q[k])
	_dash_cache = st.commit()
	return _dash_cache


static func _dash_mat() -> StandardMaterial3D:
	if _dash_mat_cache == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.97, 0.85, 0.85)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_dash_mat_cache = m
	return _dash_mat_cache


func _build_locked_sign() -> void:
	if _sign != null:
		return
	_sign = Node3D.new()
	_sign.position = Vector3(0, 0, 0)
	add_child(_sign)
	var wood := Props.mat(WOOD)
	Props.add_box(_sign, Vector3(0.1, 1.2, 0.1), wood, Vector3(0, 0.6, 0))
	var num := index + 1
	_sign_next = Node3D.new()
	_sign.add_child(_sign_next)
	var top := SignBuilder.make_board("PARSEL %d" % num, 2.3, 0.78, {"icon": "lock", "icon_bg": Color(1, 1, 1),
		"board": Color(0.9, 0.5, 0.1), "border": Color(0.35, 0.18, 0.07), "text": Color(1, 1, 1)})
	top.position = Vector3(0, 1.65, 0)
	_sign_next.add_child(top)
	var bot := SignBuilder.make_board(str(unlock_price), 1.3, 0.62, {"icon": "coin",
		"board": Color(0.12, 0.5, 0.25), "border": Color(0.06, 0.25, 0.12), "text": Color(1, 1, 1)})
	bot.position = Vector3(0, 1.0, 0.04)
	_sign_next.add_child(bot)
	_sign_later = Node3D.new()
	_sign.add_child(_sign_later)
	var top2 := SignBuilder.make_board("PARSEL %d" % num, 2.3, 0.78, {"icon": "lock",
		"board": Color(0.5, 0.53, 0.6), "border": Color(0.25, 0.27, 0.32), "text": Color(0.95, 0.95, 1.0)})
	top2.position = Vector3(0, 1.65, 0)
	_sign_later.add_child(top2)
	var bot2 := SignBuilder.make_board("Önce %d" % index, 1.5, 0.55, {
		"board": Color(0.4, 0.42, 0.48), "border": Color(0.22, 0.24, 0.28), "text": Color(1, 1, 1)})
	bot2.position = Vector3(0, 1.02, 0.04)
	_sign_later.add_child(bot2)
	_update_sign()


func _update_sign() -> void:
	if _sign == null:
		return
	var is_next := farm == null or int(farm.get("unlocked")) == index
	_sign_next.visible = is_next
	_sign_later.visible = not is_next


# ---------------------------------------------------------------- state
func get_crop() -> String:
	return str(data.get("crop", ""))


func get_state() -> String:
	if locked:
		return "locked"
	var c := get_crop()
	if c == "" or not CropData.CROPS.has(c):
		return "empty"
	var info: Dictionary = CropData.CROPS[c]
	var w := int(data.get("w", 0))
	if w <= 0:
		return "dry"
	var phase := float(info["grow"]) / float(info["waters"])
	if GameState.now() - float(data.get("t", 0.0)) >= phase:
		return "ripe" if w >= int(info["waters"]) else "needs_water"
	return "growing"


## Seconds of growing still needed until ripe (0 when empty / locked / ripe). Growth pauses while
## the plot waits for water, so this does not count down in "dry" / "needs_water".
func get_time_left() -> float:
	var c := get_crop()
	if locked or c == "" or not CropData.CROPS.has(c) or get_state() == "ripe":
		return 0.0
	return maxf(0.0, float(CropData.CROPS[c]["grow"]) - get_progress())


## Total grown seconds (0..grow).
func get_progress() -> float:
	var c := get_crop()
	if c == "" or not CropData.CROPS.has(c):
		return 0.0
	var info: Dictionary = CropData.CROPS[c]
	var w := int(data.get("w", 0))
	if w <= 0:
		return 0.0
	var phase := float(info["grow"]) / float(info["waters"])
	return (w - 1) * phase + minf(GameState.now() - float(data.get("t", 0.0)), phase)


func get_stage() -> int:
	var c := get_crop()
	if c == "":
		return -1
	if get_state() == "ripe":
		return 3
	var p := get_progress() / float(CropData.CROPS[c]["grow"])
	if p < 0.25:
		return 0
	if p < 0.5:
		return 1
	return 2


## Pretend `sec` seconds have passed (sleep / tests). Growth stops while water is needed, so the
## skip never goes past the end of the current watering phase.
func fast_forward(sec: float) -> void:
	var c := get_crop()
	if c == "" or not CropData.CROPS.has(c) or int(data.get("w", 0)) <= 0:
		return
	var phase := float(CropData.CROPS[c]["grow"]) / float(CropData.CROPS[c]["waters"])
	var elapsed := GameState.now() - float(data.get("t", 0.0))
	if elapsed < phase:
		data["t"] = float(data.get("t", 0.0)) - minf(sec, phase - elapsed)
	refresh()


# ---------------------------------------------------------------- actions
func plant(crop: String, feedback := true) -> bool:
	if get_state() != "empty" or not CropData.CROPS.has(crop):
		return false
	if not GameState.remove_item("seed_" + crop, 1):
		return false
	data = {"crop": crop, "w": 0, "t": GameState.now()}
	GameState.emit_event("plant", {"crop": crop})
	if feedback:
		Haptics.play("light")
		UI.toast("%s ekildi! Şimdi sula." % CropData.crop_name(crop), Color(0.6, 1.0, 0.6))
	_changed()
	return true


## One watering action = ONE can charge. Empty can: no water, friendly hint (the guide / tutorial point at the pump).
## Golden can: the same single charge also waters the 3x3 block around the plot. Every plot that actually gets
## water emits its own "water" event ({"count": 1}), so a "water N plots" quest counts plots watered.
func water() -> bool:
	var st := get_state()
	if st != "dry" and st != "needs_water":
		return false
	if WaterCan.is_empty():
		Haptics.play("light")
		UI.toast("Kabın boş! Sudan doldur.", Color(0.5, 0.8, 1.0))
		return false
	if not _water_one(true):
		return false
	var n := 1
	if StoreData.has_perk("golden_can") and farm != null and farm.has_method("all_plots"):
		for o in farm.call("all_plots"):
			var nb := o as Node3D
			if nb != null and nb != self and nb.global_position.distance_to(global_position) <= SIZE * 1.9:
				if bool(nb.call("_water_one", false)):
					n += 1
	WaterCan.use()
	if n > 1:
		UI.toast("Sulandı! %d parsel" % n, Color(0.5, 0.8, 1.0))
	return true


## Waters this plot once (no can bookkeeping). Golden can: the phase also runs 20 % faster
## (t is set back by phase - phase / 1.2, i.e. about a 16.7 % head start; balance unchanged).
func _water_one(feedback: bool, rain := false) -> bool:
	var st0 := get_state()
	if st0 != "dry" and st0 != "needs_water":
		return false
	data["w"] = int(data.get("w", 0)) + 1
	data["t"] = GameState.now()
	if StoreData.has_perk("golden_can") and CropData.CROPS.has(get_crop()):
		var info: Dictionary = CropData.CROPS[get_crop()]
		var phase := float(info["grow"]) / float(info["waters"])
		data["t"] = GameState.now() - (phase - phase / (1.0 + StoreData.GOLDEN_CAN_BONUS))
	var lesson := get_tree().get_first_node_in_group("tutorial")
	if get_crop() == "carrot" and lesson != null and lesson.call("is_active") and not GameState.get_flag("quick_carrot"):
		GameState.set_flag("quick_carrot", true)
		data["t"] = GameState.now() - maxf(0.0, float(CropData.CROPS["carrot"]["grow"]) - 12.0)
		data["starter"] = true
	GameState.emit_event("water", {"count": 1, "rain": rain})
	_play_water_anim()
	if feedback:
		Haptics.play("light")
		UI.toast("Sulandı!", Color(0.5, 0.8, 1.0))
	_changed()
	return true


func harvest(feedback := true) -> int:
	if get_state() != "ripe":
		return 0
	var c := get_crop()
	var n := 3 if data.get("starter", false) else 2 + (1 if randf() < 0.3 else 0)
	GameState.add_item("crop_" + c, n)
	GameState.emit_event("harvest", {"crop": c, "count": n})
	if feedback:
		Haptics.play("medium")
		UI.toast("+%d %s" % [n, CropData.crop_name(c)], Color(1.0, 0.9, 0.4))
	data = {}
	_changed()
	return n


func _changed() -> void:
	refresh()
	if farm != null and farm.has_method("save_data"):
		farm.call("save_data")


func _on_interacted(_player: Node) -> void:
	match get_state():
		"locked":
			farm.call("request_unlock", self)
		"empty":
			var lesson := get_tree().get_first_node_in_group("tutorial")
			if lesson != null and lesson.call("current_step_id") == "plant" and GameState.get_count("seed_carrot") > 0:
				plant("carrot")
			else:
				farm.call("open_plant_menu", self)
		"dry", "needs_water":
			water()
		"ripe":
			harvest()


# ---------------------------------------------------------------- visuals
func set_locked(on: bool) -> void:
	locked = on
	_state = ""
	refresh()


func refresh() -> void:
	if _soil == null:
		return
	var st := get_state()
	if st != _state:
		_state = st
		var col := SOIL_DRY
		match st:
			"locked": col = SOIL_LOCKED
			"growing": col = SOIL_WET
			"empty", "dry", "needs_water": col = SOIL_DRY
			"ripe": col = Color(0.36, 0.23, 0.13)
		if st == "needs_water":
			col = SOIL_DRY.lerp(SOIL_WET, 0.35)
		_soil.material_override = Props.mat(col)
		_outline.visible = st == "locked"
		if st == "locked" and not field2:
			_build_locked_sign()
		elif _sign != null:
			_sign.queue_free()
			_sign = null
		_spark.visible = st == "ripe"
		set_process(_spark.visible)
		match st:
			"locked":
				interactable.enabled = not field2   # field 2 is bought through the farm's single "Satılık Tarla" interactable
				interactable.set_prompt("Parseli aç (%d)" % unlock_price)
			"empty":
				interactable.enabled = true
				interactable.set_prompt("Ek")
			"dry", "needs_water":
				interactable.enabled = true
				interactable.set_prompt("Sula")
			"growing":
				interactable.enabled = false
				interactable.set_prompt("Büyüyor...")
			"ripe":
				interactable.enabled = true
				interactable.set_prompt("Hasat et")
	_update_crop()
	_update_timer(st)
	_update_sign()


func _update_timer(st: String) -> void:
	_timer_scale = -1.0
	match st:
		"growing":
			var c := get_crop()
			var frac := get_progress() / float(CropData.CROPS[c]["grow"])
			_timer.call("set_info", PlotTimer.Mode.GROWING, frac, PlotTimer.format_time(get_time_left()))
		"dry", "needs_water":
			var c2 := get_crop()
			var frac2 := get_progress() / float(CropData.CROPS[c2]["grow"])
			_timer.call("set_info", PlotTimer.Mode.WATER, frac2, "Sula!")
		"ripe":
			_timer.call("set_info", PlotTimer.Mode.RIPE, 1.0, "Hazır!")
		_:
			_timer.call("set_info", PlotTimer.Mode.NONE, 0.0, "")


## Called every frame by the farm: scales the timer with distance and turns signs / timer to the camera.
func update_view(ppos: Vector3, cpos: Vector3, has_cam: bool) -> void:
	var gp := global_position
	var node: Node3D = null
	if _state == "locked":
		node = _sign   # null for field 2 plots
	elif int(_timer.get("mode")) != PlotTimer.Mode.NONE:
		var d := Vector2(gp.x - ppos.x, gp.z - ppos.z).length()
		var k := clampf((TIMER_FAR - d) / (TIMER_FAR - TIMER_NEAR), 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		if absf(k - _timer_scale) > 0.01:
			_timer_scale = k
			_timer.visible = k > 0.03
			_timer.scale = Vector3.ONE * maxf(k, 0.001) * TIMER_SCALE
		if k > 0.03:
			node = _timer
	if node != null and has_cam:
		node.rotation.y = atan2(cpos.x - gp.x, cpos.z - gp.z) - rotation.y


func _update_crop() -> void:
	var c := get_crop() if (_state != "locked") else ""
	if c != _crop_id:
		if _crop != null:
			_crop.queue_free()
			_crop = null
			_fruit = null
		_crop_id = c
		_stage = -1
		if c != "":
			var built := CropVisual.build(c)
			_crop = built["root"] as Node3D
			_fruit = built["fruit"] as Node3D
			_crop.position = Vector3(0, 0.15, 0)
			add_child(_crop)
	if _crop == null:
		return
	var s := get_stage()
	if s == _stage:
		return
	var first := _stage < 0
	_stage = s
	_fruit.visible = s >= 2
	var target := Vector3.ONE * float(CropVisual.STAGE_SCALE[s])
	if _tw != null:
		_tw.kill()
	if first or not is_inside_tree():
		_crop.scale = target
	else:
		_tw = create_tween()
		_tw.tween_property(_crop, "scale", target, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	if _spark.visible:
		var i := 0
		for ch in _spark.get_children():
			(ch as Node3D).scale = Vector3.ONE * (0.75 + 0.35 * sin(_t * 5.0 + i * 2.0))
			i += 1


func _play_water_anim() -> void:
	if not is_inside_tree():
		return
	if _can == null:
		_can = Node3D.new()
		var bm := Props.mat(Color(0.3, 0.55, 0.85))
		Props.add_box(_can, Vector3(0.4, 0.3, 0.28), bm, Vector3.ZERO)
		Props.add_box(_can, Vector3(0.4, 0.05, 0.05), bm, Vector3(-0.35, 0.1, 0), Vector3(0, 0, -35))
		Props.add_box(_can, Vector3(0.05, 0.3, 0.1), Props.mat(Color(0.2, 0.35, 0.6)), Vector3(0.22, 0.12, 0))
		_particles = CPUParticles3D.new()
		_particles.amount = 28
		_particles.lifetime = 0.5
		_particles.emitting = false
		_particles.one_shot = false
		_particles.position = Vector3(-0.55, 0.0, 0)
		_particles.direction = Vector3(-0.3, -1, 0)
		_particles.spread = 15.0
		_particles.initial_velocity_min = 0.6
		_particles.initial_velocity_max = 1.2
		_particles.gravity = Vector3(0, -6, 0)
		var pm := SphereMesh.new()
		pm.radius = 0.04
		pm.height = 0.08
		pm.radial_segments = 4
		pm.rings = 2
		_particles.mesh = pm
		_particles.material_override = Props.mat_unshaded(Color(0.4, 0.7, 1.0))
		_can.add_child(_particles)
		add_child(_can)
	_can.visible = true
	_can.position = Vector3(0.9, 1.7, 0)
	_can.rotation = Vector3.ZERO
	_particles.emitting = false
	var tw := create_tween()
	tw.tween_property(_can, "position", Vector3(0.7, 1.3, 0), 0.2)
	tw.parallel().tween_property(_can, "rotation:z", deg_to_rad(30.0), 0.25)
	tw.tween_callback(func() -> void: _particles.emitting = true)
	tw.tween_interval(0.35)
	tw.tween_callback(func() -> void: _particles.emitting = false)
	tw.tween_property(_can, "rotation:z", 0.0, 0.2)
	tw.tween_callback(func() -> void: _can.visible = false)
