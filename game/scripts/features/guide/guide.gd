extends Node3D
## Quest guide: shows the way to whatever the active quest needs.
##  - bouncing 3D arrow above the player (or the car) pointing toward the target
##  - dotted glowing trail on the ground (anchored in the world, fades with distance)
##  - pulsing beacon (light column + ring + quest icon) at the target, hidden within 3 m
##  - edge-of-screen indicator when the target is off-screen
##  - data for the HUD quest card: get_distance(), get_bearing(), is_on()
## Created by hud.gd (added to the main scene). Group "guide". Setting persisted in GameState "guide_on".

const Layout := preload("res://scripts/core/layout.gd")
const QD := preload("res://scripts/features/quests/quest_data.gd")
const Icons := preload("res://scripts/core/icons.gd")
const GuideDraw := preload("res://scripts/features/guide/guide_draw.gd")
const SD := preload("res://scripts/features/story/story_data.gd")
const RD := preload("res://scripts/features/requests/request_data.gd")
const Harbor := preload("res://scripts/features/harbor/harbor_data.gd")
const WaterCan := preload("res://scripts/features/farm/water_can.gd")
## Story-chain targets per map: event -> world spot (HIKAYE 3.1, 4.7). Island boat spots: near the house / pier.
const STORY_SPOTS := {
	"island": {"boathouse_build": Vector2(58.0, 18.0), "boat_built": Vector2(58.0, 18.0), "boat_hitch": Vector2(58.0, 18.0),
		"boat_launch": Vector2(-70.0, 68.0), "boat_launched": Vector2(-70.0, 68.0), "boat_row": Vector2(-70.0, 68.0),
		"boat_upgrade": Vector2(-70.0, 68.0), "boat_upgraded": Vector2(-70.0, 68.0)},
	"autumn": {"lighthouse_lit": Vector2(-46.0, 40.0), "smoke_done": Vector2(-26.0, -4.0), "bait_use": Vector2(-38.0, 62.0),
		"deep_fish": Vector2(-38.0, 62.0), "album_new": Vector2(-38.0, 62.0), "harbor_level": Vector2(-27.0, 47.5),
		"ship_done": Vector2(-27.0, 47.5), "boat_upgrade": Vector2(-44.0, -40.0), "boat_upgraded": Vector2(-44.0, -40.0),
		"travel": Vector2(54.0, -34.0)},
	"winter": {"cook": Vector2(-8.0, 15.0), "cafe_serve": Vector2(-8.0, 15.0), "cafe_upgrade": Vector2(-8.0, 15.0),
		"greenhouse_build": Vector2(-26.0, 22.0), "sled_run": Vector2(0.0, -28.0), "snowman_build": Vector2(24.0, 22.0),
		"wood_deliver": Vector2(-26.0, -10.0), "lighthouse3_lit": Vector2(-39.0, -37.4), "travel": Vector2(0.0, 44.0)},
}

signal changed

const NEAR := 3.0            ## hide arrow/trail/beacon closer than this (m)
const TICK := 0.25           ## target recompute interval (s)
const TRAIL_MAX := 12
const TRAIL_STEP := 1.5
const ARROW_H := 2.7

var step_hint := ""
var _near := NEAR
var _t_acc: float = 0.0
var _time: float = 0.0
var _on: bool = true
var _debug_quest: Dictionary = {}
## Tutorial override: while on, the guide points at _ov_pos instead of the quest target.
var _ov_on: bool = false
var _ov_pos: Vector3 = Vector3.ZERO
var _ov_icon: String = "quest"
var _ov_ok: bool = true
var _quest: Dictionary = {}
var _quest_key: String = ""
var _has_target: bool = false
var _target: Vector3 = Vector3.ZERO
var _icon: String = "quest"
var _origin: Vector3 = Vector3.ZERO
var _dist: float = 0.0
var _bearing: float = 0.0
var _shown: bool = false

var _arrow: Node3D
var _trail: MultiMeshInstance3D
var _beacon: Node3D
var _beacon_ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _beacon_icon: Sprite3D
var _beacon_back: Sprite3D
var _edge_layer: CanvasLayer
var _edge: Control
var _edge_arrow: Control
var _edge_icon: TextureRect
var _edge_icon_name: String = ""


func _ready() -> void:
	add_to_group("guide")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_on = bool(GameState.get_data("guide_on", true))
	_build_arrow()
	_build_trail()
	_build_beacon()
	_build_edge()
	_set_3d_visible(false)
	UI.panel_opened.connect(_apply_visibility)
	UI.panel_closed.connect(_apply_visibility)
	GameState.data_changed.connect(_on_data_changed)
	refresh_now.call_deferred()


# ================================================================ public API
func is_on() -> bool:
	return _on


func set_on(on: bool) -> void:
	_on = on
	GameState.set_data("guide_on", on)
	refresh_now()
	changed.emit()


func toggle() -> void:
	set_on(not _on)


func has_target() -> bool:
	return _has_target


func get_target_pos() -> Vector3:
	return _target


func get_target_icon() -> String:
	return _icon


func near_distance() -> float:
	return _near


func get_distance() -> float:
	return _dist


## Angle of the target relative to where the camera looks (0 = straight ahead, + = to the right).
func get_bearing() -> float:
	return _bearing


func get_origin_pos() -> Vector3:
	return _origin


## Tutorial hook: point the guide at `pos` (ok=false = show nothing) instead of the quest target.
func set_override(pos: Vector3, icon: String = "quest", ok: bool = true) -> void:
	var changed_now := not _ov_on or _ov_ok != ok or _ov_icon != icon
	_ov_on = true
	_ov_pos = pos
	_ov_icon = icon
	_ov_ok = ok
	if changed_now:
		refresh_now()
	else:
		_target = pos


func clear_override() -> void:
	if not _ov_on:
		return
	_ov_on = false
	refresh_now()


## Tests / debugging: force a quest dict (QD format) as the guided quest ({} = back to the real one).
func set_debug_quest(q: Dictionary) -> void:
	_debug_quest = q
	refresh_now()


## Where would this quest send the player? -> {"pos": Vector3, "kind": String, "ok": bool}
func compute_target(q: Dictionary, from: Vector3) -> Dictionary:
	var ev := str(q.get("event", ""))
	var f: Dictionary = q.get("filter", {})
	var map := str(GameState.get_data("current_map", "island"))
	if map in ["autumn", "winter"] and ev in ["walk", "jump"]:
		var place := "village2" if map == "autumn" else "square3"
		var target := _res(_g(SD.PLACES[map][place][0]), "place")
		target.hint = "Yürü" if ev == "walk" else "Zıpla"
		return target
	if map != "island" and ev in ["dog_feed", "dog_pet", "drive", "push_prop"]:
		return _return_pier("island")
	if q.has("map") and q.map != map:
		return _return_pier()
	if ev == "boat_part_earned" and f.get("part") == "sail_cloth" and GameState.get_count("crop_pumpkin") < 3:
		return _farm_step("harvest", "pumpkin", from)
	if ev in ["barn_build", "animal_collect", "animal_feed"]:
		return _barn_step(ev)
	if ev in ["fish_catch", "fish_sell", "album_new", "rod_upgrade", "ship_done", "smoke_done", "deep_fish", "harbor_level", "lighthouse_lit"]:
		return _harbor_step(ev, f)
	var st := _story_target(ev, f, from)
	if not st.is_empty():
		return st
	var kind := ""
	var pos := Vector3.ZERO
	var ok := true
	match ev:
		"request_target", "request_done":
			var rm := get_tree().get_first_node_in_group("request_manager")
			if rm != null:
				var tp := Vector3.ZERO
				var found := false
				if ev == "request_target" and rm.has_method("villager_pos"):
					var step := _request_step(q.get("request", {}), from, rm)
					if not step.is_empty():
						return step
					tp = rm.call("villager_pos", str(q.get("villager", "")))
					found = tp != Vector3.ZERO
				elif rm.has_method("nearest_request_pos"):
					var nr: Dictionary = rm.call("nearest_request_pos", from)
					tp = nr["pos"]
					found = bool(nr["ok"])
				if found:
					return _res(tp, "villager")
			kind = "square"
		"buy":
			var item := str(f.get("item", ""))
			if item.find("dog") >= 0:
				kind = "petshop"
			else:
				kind = "seedshop"
		"plant", "water", "harvest", "sell", "coins_earned":
			return _farm_step(ev, str(f.get("crop", "")), from)
		"coins_spent":
			kind = "seedshop"
		"house_upgrade":
			kind = "mailbox"
		"dog_buy":
			kind = "petshop"
		"dog_feed", "dog_pet", "dog_trick", "dog_water", "dog_sleep":
			var dg := _dog_node()
			if dg == null:
				kind = "petshop"
			elif ev == "dog_feed" and GameState.get_count("dog_food") == 0:
				kind = "petshop"
			elif ev == "dog_feed" and float(GameState.get_data("dog", {}).get("hunger", 0)) >= 95.0:
				var df := get_tree().get_first_node_in_group("dog_feature")
				if df != null:
					return _res(df.bowl_pos("food"), "bowls")
				kind = "bowls"
			elif ev == "dog_water" or ev == "dog_sleep":
				kind = "bowls"
			else:
				return _res(dg.global_position, "dog")
		"doghouse_upgrade":
			kind = "petshop"
		"car_buy", "car_upgrade":
			kind = "dealer"
		"car_enter", "car_exit", "drive":
			var cv := _car_node()
			if cv != null:
				return _res(cv.global_position, "car")
			kind = "dealer"
		"travel", "map_unlocked":
			kind = "boat"
		"plot_unlock":
			kind = "farm"
		"field_buy":
			kind = "farm2"
		"walk", "jump", "push_prop":
			kind = "playground"
		_:
			kind = "square"
	pos = _layout_pos(kind)
	if str(GameState.get_data("current_map", "island")) != "island" and not kind in ["farm"]:
		ok = false
	return _res(pos, kind, ok)


## Story chain targets (villagers by id, story places, boat / harbor / winter spots). {} = not a story event.
func _story_target(ev: String, f: Dictionary, from: Vector3) -> Dictionary:
	var m := str(GameState.get_data("current_map", "island"))
	match ev:
		"talk":
			var vm := get_tree().get_first_node_in_group("villager_manager")
			if vm != null:
				for v in vm.get("villagers"):
					var d: Dictionary = v.get("data")
					if str(d.get("id", "")) == str(f.get("who", "")):
						return _res((v as Node3D).global_position, "villager")
			return {}
		"reach":
			var places: Dictionary = SD.PLACES.get(m, {})
			if places.has(str(f.get("place", ""))):
				return _res(_g(places[str(f["place"])][0]), "place")
			return {}
		"boat_part_earned", "boat_part":
			var rm := get_tree().get_first_node_in_group("request_manager")
			var part := str(f.get("part", ""))
			if rm != null and part != "" and RD.STORY.has(part) and rm.has_method("villager_pos"):
				var vp: Vector3 = rm.call("villager_pos", str(RD.STORY[part]["villager"]))
				if vp != Vector3.ZERO:
					return _res(vp, "villager")
			# no specific part: the boat feature (boathouse board) first, then the nearest villager request
			var bf := get_tree().get_first_node_in_group("boat_feature")
			if part == "" and bf != null and bf.has_method("guide_pos") and bf.call("guide_pos", ev) is Vector3:
				return _res(bf.call("guide_pos", ev), "boat")
			if rm != null and rm.has_method("nearest_request_pos"):
				var nr: Dictionary = rm.call("nearest_request_pos", from)
				if bool(nr.get("ok", false)):
					return _res(nr["pos"], "villager")
			return {}
	var boat := get_tree().get_first_node_in_group("boat_feature")
	if boat != null and boat.has_method("guide_pos"):
		var bp: Variant = boat.call("guide_pos", ev)
		if bp is Vector3:
			return _res(bp, "boat")
	if ev == "travel":
		return _return_pier(str(f.get("map", "")))
	var spots: Dictionary = STORY_SPOTS.get(m, {})
	if spots.has(ev) and not (m == "island" and ev == "travel"):
		return _res(_g(spots[ev]), "boat" if ev.begins_with("boat") or ev == "travel" else "place")
	return {}


func refresh_now() -> void:
	_t_acc = 0.0
	_tick()


# ================================================================ target helpers
func _res(pos: Vector3, kind: String, ok: bool = true) -> Dictionary:
	return {"pos": pos, "kind": kind, "ok": ok}


func _g(v2: Vector2) -> Vector3:
	return Vector3(v2.x, GameState.ground_y(v2.x, v2.y), v2.y)


func _layout_pos(kind: String) -> Vector3:
	match kind:
		"seedshop":
			return _g(Layout.SEED_SHOP)
		"market":
			return _g(Layout.MARKET)
		"petshop":
			return _g(Layout.PET_SHOP)
		"dealer":
			return _g(Layout.DEALER)
		"mailbox":
			return _g(Layout.MAILBOX)
		"kennel":
			return _g(Layout.KENNEL)
		"bowls":
			return _g(Layout.BOWLS)
		"playground":
			return _g(Layout.PLAYGROUND)
		"farm":
			return _g(Layout.FARM_CENTER)
		"farm2":
			return _g(Layout.FIELD2_CENTER)
		"boat":
			return Layout.PIER_BOAT
		_:
			return _g(Layout.SPAWN)


func _have_seed(seed_id: String) -> bool:
	if seed_id != "":
		return GameState.get_count(seed_id) > 0
	for k in GameState.inventory.keys():
		if str(k).begins_with("seed_") and GameState.get_count(str(k)) > 0:
			return true
	return false


func _nearest_plot(states: Array, from: Vector3, crop: String = "") -> Node3D:
	var best: Node3D = null
	var bd := INF
	var all_plots: Array = get_tree().get_nodes_in_group("farm_plot")
	all_plots.append_array(get_tree().get_nodes_in_group("farm_plot2"))
	for n in all_plots:
		var p := n as Node3D
		if p == null or not p.is_inside_tree() or not p.has_method("get_state"):
			continue
		if crop != "" and p.call("get_crop") != crop:
			continue
		if not states.has(str(p.call("get_state"))):
			continue
		var d := Vector2(p.global_position.x - from.x, p.global_position.z - from.z).length_squared()
		if d < bd:
			bd = d
			best = p
	return best


func _dog_node() -> Node3D:
	var df := get_tree().get_first_node_in_group("dog_feature")
	if df != null and df.has_method("owned") and bool(df.call("owned")):
		var d: Variant = df.get("dog")
		if d is Node3D and is_instance_valid(d):
			return d as Node3D
	var d2 := get_tree().get_first_node_in_group("dog") as Node3D
	if d2 != null and df != null and df.has_method("owned") and bool(df.call("owned")):
		return d2
	return null


func _car_node() -> Node3D:
	var cf := get_tree().get_first_node_in_group("car_feature")
	if cf == null:
		return null
	if cf.has_method("is_owned") and not bool(cf.call("is_owned")):
		return null
	var v: Variant = cf.get("vehicle")
	if v is Node3D and is_instance_valid(v):
		return v as Node3D
	return null


## The thing the arrow floats above: the car while driving, else the player.
func _origin_node() -> Node3D:
	var cf := get_tree().get_first_node_in_group("car_feature")
	if cf != null and bool(cf.get("driving")):
		var v: Variant = cf.get("vehicle")
		if v is Node3D and is_instance_valid(v):
			return v as Node3D
	return get_tree().get_first_node_in_group("player") as Node3D


func _current_quest() -> Dictionary:
	if not _debug_quest.is_empty():
		return _debug_quest
	var rm := get_tree().get_first_node_in_group("request_manager")
	if rm != null and rm.has_method("get_guide_quest"):
		var rq: Dictionary = rm.call("get_guide_quest")
		if not rq.is_empty():
			return rq
	var m := get_tree().get_first_node_in_group("quest_manager")
	if m != null and m.has_method("get_guide_quest"):
		return m.call("get_guide_quest")
	return {}


# ================================================================ update
func _on_data_changed(key: String, _v: Variant) -> void:
	if key == "quests" or key.begins_with("requests"):
		refresh_now()


func _process(delta: float) -> void:
	_time += delta
	_t_acc += delta
	if _t_acc >= TICK:
		_t_acc = 0.0
		_tick()
	if _shown:
		_animate(delta)
	_update_edge()


func _tick() -> void:
	var o := _origin_node()
	var mine := get_tree().get_first_node_in_group("mine")
	if o == null or (mine != null and mine.inside):
		_has_target = false
		_apply_visibility()
		return
	_origin = o.global_position
	_quest = {"_ov": true} if _ov_on else _current_quest()
	if _quest.is_empty() or not _on:
		_has_target = false
		if _quest_key != "":
			_quest_key = ""
		_apply_visibility()
		changed.emit()
		return
	var r := {"pos": _ov_pos, "kind": "override", "ok": _ov_ok} if _ov_on else compute_target(_quest, _origin)
	_has_target = bool(r["ok"])
	_target = r["pos"]
	step_hint = str(r.get("hint", ""))
	if step_hint == "":
		step_hint = str(STEP_NAMES.get(r.kind, ""))
	_near = 0.85 if r["kind"] in ["gate", "mower", "grass"] else NEAR
	var ic := _ov_icon if _ov_on else Icons.resolve_quest(_quest)
	if _ov_on:
		pass
	elif r.kind in ["pump", "plot_dry"]:
		ic = "water"
	elif r.kind in ["plot_growing", "plot_empty"]:
		ic = "sprout"
	elif r.kind == "plot_ripe":
		ic = "basket"
	elif str(r["kind"]) == "dog":
		ic = "dog"
	elif str(r["kind"]) == "petshop":
		ic = "dog"
	elif str(r["kind"]) == "seedshop":
		ic = "seed_bag"
	elif str(r["kind"]) == "mailbox":
		ic = "house"
	elif str(r["kind"]) == "market":
		ic = "coin"
	elif str(r["kind"]) in ["dealer", "car"]:
		ic = "car"
	elif str(r["kind"]) == "boat":
		ic = "boat"
	if ic != _icon:
		_icon = ic
		_apply_icon()
	_dist = Vector2(_target.x - _origin.x, _target.z - _origin.z).length()
	_update_bearing()
	_place_trail()
	_beacon.global_position = _target
	_apply_visibility()
	changed.emit()


func _update_bearing() -> void:
	var cam := get_viewport().get_camera_3d()
	var dir := Vector2(_target.x - _origin.x, _target.z - _origin.z)
	if cam == null or dir.length() < 0.01:
		_bearing = 0.0
		return
	var fwd := Vector2(-cam.global_basis.z.x, -cam.global_basis.z.z)
	var right := Vector2(cam.global_basis.x.x, cam.global_basis.x.z)
	if fwd.length() < 0.01:
		fwd = Vector2(-cam.global_basis.y.x, -cam.global_basis.y.z)
	fwd = fwd.normalized()
	right = right.normalized()
	dir = dir.normalized()
	_bearing = atan2(dir.dot(right), dir.dot(fwd))


func _apply_visibility() -> void:
	var want := _on and _has_target and not UI.is_panel_open()
	_shown = want and _dist >= _near
	_set_3d_visible(_shown)
	if _beacon != null:
		_beacon.visible = want and _dist >= _near
	if not _shown and _edge != null:
		_edge.visible = false


func _set_3d_visible(on: bool) -> void:
	if _arrow != null:
		_arrow.visible = on
	if _trail != null:
		_trail.visible = on
	if _beacon != null:
		_beacon.visible = on


# ================================================================ per-frame animation
func _animate(delta: float) -> void:
	var o := _origin_node()
	if o == null:
		return
	var op := o.global_position
	_origin = op
	var dx := _target.x - op.x
	var dz := _target.z - op.z
	_dist = sqrt(dx * dx + dz * dz)
	if _dist >= 0.05:
		var want_yaw := atan2(-dx, -dz)
		_arrow.rotation.y = lerp_angle(_arrow.rotation.y, want_yaw, 1.0 - exp(-12.0 * delta))
	var bob := sin(_time * 4.0) * 0.16
	var pulse := 1.0 + sin(_time * 4.0) * 0.05
	if _player_indoors():
		# indoor camera is close and low: small arrow at waist height, ahead of the player
		var fwd := Vector3(dx, 0.0, dz).normalized() if _dist >= 0.05 else Vector3.ZERO
		_arrow.global_position = op + fwd * 0.9 + Vector3(0, 0.9 + bob * 0.4, 0)
		_arrow.scale = Vector3.ONE * pulse * 0.32
	else:
		_arrow.global_position = op + Vector3(0, ARROW_H + bob, 0)
		_arrow.scale = Vector3.ONE * pulse * 0.85
	# beacon pulse
	var ph := fposmod(_time * 0.9, 1.0)
	_beacon_ring.scale = Vector3(1.0 + ph * 0.9, 1.0, 1.0 + ph * 0.9)
	_ring_mat.albedo_color.a = (1.0 - ph) * 0.65
	var bb := sin(_time * 3.0) * 0.18
	_beacon_back.position.y = 3.6 + bb
	_beacon_icon.position.y = 3.6 + bb
	var bs := 1.0 + sin(_time * 5.0) * 0.06
	_beacon_back.scale = Vector3.ONE * bs
	_update_bearing()
	if _dist < _near:
		_apply_visibility()
	elif not _arrow.visible:
		_apply_visibility()


# ================================================================ 3D builders
func _unshaded(col: Color, alpha: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _build_arrow() -> void:
	_arrow = Node3D.new()
	_arrow.name = "GuideArrow"
	add_child(_arrow)
	_arrow.top_level = true
	var fill := _unshaded(Color(1.0, 0.62, 0.1))
	var line := _unshaded(Color(0.32, 0.16, 0.02))
	line.cull_mode = BaseMaterial3D.CULL_FRONT
	# local -Z is forward
	for pass_i in 2:
		var mat := fill if pass_i == 0 else line
		var grow := 0.0 if pass_i == 0 else 0.05
		var sm := MeshInstance3D.new()
		var sc := CylinderMesh.new()          # shaft along Z
		sc.top_radius = 0.14 + grow
		sc.bottom_radius = 0.14 + grow
		sc.height = 0.7 + grow * 2.0
		sc.radial_segments = 10
		sc.rings = 1
		sm.mesh = sc
		sm.material_override = mat
		sm.rotation = Vector3(PI * 0.5, 0, 0)
		sm.position = Vector3(0, 0, 0.35)
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_arrow.add_child(sm)
		var hm := MeshInstance3D.new()
		var hc := CylinderMesh.new()          # cone head, apex toward -Z
		hc.top_radius = 0.0
		hc.bottom_radius = 0.4 + grow
		hc.height = 0.65 + grow * 2.0
		hc.radial_segments = 10
		hc.rings = 1
		hm.mesh = hc
		hm.material_override = mat
		hm.rotation = Vector3(-PI * 0.5, 0, 0)
		hm.position = Vector3(0, 0, -0.3)
		hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_arrow.add_child(hm)


func _build_trail() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var disc := CylinderMesh.new()
	disc.top_radius = 0.26
	disc.bottom_radius = 0.26
	disc.height = 0.04
	disc.radial_segments = 14
	disc.rings = 1
	mm.mesh = disc
	mm.instance_count = TRAIL_MAX
	mm.visible_instance_count = 0
	_trail = MultiMeshInstance3D.new()
	_trail.name = "GuideTrail"
	_trail.multimesh = mm
	var m := _unshaded(Color.WHITE, true)
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = false
	m.render_priority = 1
	_trail.material_override = m
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)
	_trail.top_level = true


func _build_beacon() -> void:
	_beacon = Node3D.new()
	_beacon.name = "GuideBeacon"
	add_child(_beacon)
	_beacon.top_level = true
	var col := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 0.7
	cyl.height = 14.0
	cyl.radial_segments = 16
	cyl.rings = 1
	col.mesh = cyl
	var cm := _unshaded(Color(1.0, 0.85, 0.3, 0.16), true)
	cm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	col.material_override = cm
	col.position.y = 7.0
	col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.add_child(col)
	_beacon_ring = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.05
	tor.outer_radius = 1.3
	tor.rings = 24
	tor.ring_segments = 6
	_beacon_ring.mesh = tor
	_ring_mat = _unshaded(Color(1.0, 0.85, 0.3, 0.6), true)
	_beacon_ring.material_override = _ring_mat
	_beacon_ring.position.y = 0.12
	_beacon_ring.scale = Vector3(1, 0.15, 1)
	_beacon_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.add_child(_beacon_ring)
	# billboard icon on a soft round backing
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.8, 0.25, 0.95))
	grad.set_color(1, Color(1.0, 0.7, 0.15, 0.0))
	grad.add_point(0.7, Color(1.0, 0.78, 0.2, 0.9))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	_beacon_back = Sprite3D.new()
	_beacon_back.texture = gt
	_beacon_back.pixel_size = 2.6 / 128.0
	_beacon_back.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_beacon_back.shaded = false
	_beacon_back.no_depth_test = true
	_beacon_back.render_priority = 10
	_beacon_back.position.y = 3.6
	_beacon.add_child(_beacon_back)
	_beacon_icon = Sprite3D.new()
	_beacon_icon.pixel_size = 1.5 / 256.0
	_beacon_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_beacon_icon.shaded = false
	_beacon_icon.no_depth_test = true
	_beacon_icon.render_priority = 11
	_beacon_icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_beacon_icon.position.y = 3.6
	_beacon.add_child(_beacon_icon)
	_apply_icon()


func _apply_icon() -> void:
	var t := Icons.tex(_icon)
	if _beacon_icon != null:
		_beacon_icon.texture = t
	if _edge_icon != null and _edge_icon_name != _icon:
		_edge_icon_name = _icon
		_edge_icon.texture = t


func _place_trail() -> void:
	var mm := _trail.multimesh
	var dx := _target.x - _origin.x
	var dz := _target.z - _origin.z
	var d := sqrt(dx * dx + dz * dz)
	if d < _near + 1.0:
		mm.visible_instance_count = 0
		return
	var dir := Vector2(dx, dz) / d
	# dots anchored to the target (multiples of TRAIL_STEP) so they stay put while the player walks
	var first_k := int(ceil((d - (2.2 + TRAIL_STEP * (TRAIL_MAX - 1))) / TRAIL_STEP))
	first_k = maxi(first_k, 1)
	var n := 0
	var k := first_k
	while n < TRAIL_MAX:
		var dist_t := float(k) * TRAIL_STEP            # distance from the target
		var dist_p := d - dist_t                        # distance from the player
		k += 1
		if dist_p > 2.2 + TRAIL_STEP * TRAIL_MAX:
			continue
		if dist_t < _near - 0.5:
			break
		if dist_p < 2.2:
			break
		var x := _target.x - dir.x * dist_t
		var z := _target.z - dir.y * dist_t
		var y := GameState.ground_y(x, z) + 0.07
		var s := 0.8 + 0.2 * (1.0 - clampf(dist_p / 20.0, 0.0, 1.0))
		mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(s, 1, s)), Vector3(x, y, z)))
		var a := clampf(1.0 - (dist_p - 2.2) / (TRAIL_STEP * TRAIL_MAX), 0.12, 1.0) * 0.8
		mm.set_instance_color(n, Color(1.0, 0.72, 0.1, a))
		n += 1
	mm.visible_instance_count = n


# ================================================================ edge-of-screen indicator
func _build_edge() -> void:
	_edge_layer = CanvasLayer.new()
	_edge_layer.layer = 4
	add_child(_edge_layer)
	_edge = Control.new()
	_edge.name = "EdgeIndicator"
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.custom_minimum_size = Vector2(84, 84)
	_edge.size = Vector2(84, 84)
	_edge.pivot_offset = Vector2(42, 42)
	_edge.visible = false
	_edge_layer.add_child(_edge)
	var disc := GuideDraw.new()
	disc.kind = "disc"
	disc.color = Color(1.0, 0.93, 0.7)
	disc.outline = Color(1.0, 0.6, 0.15)
	disc.size = Vector2(84, 84)
	_edge.add_child(disc)
	_edge_icon = TextureRect.new()
	_edge_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_edge_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_edge_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_edge_icon.position = Vector2(14, 14)
	_edge_icon.size = Vector2(56, 56)
	_edge.add_child(_edge_icon)
	_edge_arrow = GuideDraw.new()
	_edge_arrow.set("kind", "edge_arrow")
	_edge_arrow.size = Vector2(84, 84)
	_edge_arrow.pivot_offset = Vector2(42, 42)
	_edge.add_child(_edge_arrow)
	_edge_icon.texture = Icons.tex(_icon)


func _update_edge() -> void:
	if _edge == null:
		return
	var want := _on and _has_target and not UI.is_panel_open() and _dist >= _near
	if not want:
		_edge.visible = false
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		_edge.visible = false
		return
	var vs := get_viewport().get_visible_rect().size
	var tp := _target + Vector3(0, 3.0, 0)
	var behind := cam.is_position_behind(tp)
	var sp := cam.unproject_position(tp)
	var rect := Rect2(Vector2(60, 150), vs - Vector2(120, 330))
	if not behind and Rect2(Vector2(20, 20), vs - Vector2(40, 40)).has_point(sp):
		_edge.visible = false
		return
	var ang := _bearing
	var d2 := Vector2(sin(ang), -cos(ang))
	if not behind:
		var dd := sp - vs * 0.5
		if dd.length() > 1.0:
			d2 = dd.normalized()
	var half := rect.size * 0.5
	var rc := rect.position + half
	var t := minf(half.x / maxf(absf(d2.x), 0.0001), half.y / maxf(absf(d2.y), 0.0001))
	var p := rc + d2 * t
	_edge.position = p - Vector2(42, 42)
	_edge_arrow.rotation = d2.angle()
	_edge.scale = Vector2.ONE * (1.0 + sin(_time * 5.0) * 0.05)
	_edge.visible = true


func _player_indoors() -> bool:
	var h := get_tree().get_first_node_in_group("house")
	return h != null and h.has_method("is_player_inside") and bool(h.call("is_player_inside"))


func _request_step(r: Dictionary, from: Vector3, rm: Node) -> Dictionary:
	if r.get("state") != "active":
		return {}
	match r["kind"]:
		"mow":
			var lawn: Node3D = rm.call("lawn_for", r["villager"])
			if lawn == null:
				return {}
			if r.get("returning", false):
				var local := lawn.to_local(from)
				var host := lawn.to_local(rm.call("villager_pos", r["villager"]))
				if local.z < 3.2 and local.x > -4.55 and host.z > 4.0:
					if local.x > -3.5 and local.z < 1.7:
						return _res(lawn.to_global(Vector3(-3.8, 0, 2.9)), "gate")
					return _res(lawn.to_global(Vector3(-5.5, 0, 3.8)), "gate")
				if local.z < 10.0 and local.x < -3.5 and host.x > -3.5 and host.z > 8.0:
					return _res(lawn.to_global(Vector3(-4.8, 0, 11)), "gate")
				return {}
			if lawn.call("is_mowing"):
				return _res(lawn.call("next_patch", from), "grass")
			# Enter by the open side of the yard rather than pointing through the house.
			var p := lawn.to_local(from)
			if p.z > 3.8 and p.x > -4.25:
				return _res(lawn.to_global(Vector3(-5.2, 0, clampf(p.z, 4.2, 10.6))), "gate")
			return _res(lawn.call("gate"), "mower")
		"park_slide":
			return _res(_g(Layout.PLAYGROUND + Vector2(6, -6)), "slide")
		"park_tramp":
			return _res(_g(Layout.PLAYGROUND + Vector2(-4, 4)), "trampoline")
		"dog_trick", "dog_ball":
			var host: Vector3 = rm.call("villager_pos", r["villager"])
			var dog := _dog_node()
			if dog != null and from.distance_to(host) < 15.0 and dog.global_position.distance_to(host) < 18.0:
				return _res(dog.global_position, "dog")
		"deliver":
			var key := RD.need_key(r)
			if GameState.get_count(key) >= int(r["n"]):
				return {}
			if key.begins_with("crop_"):
				var crop := key.trim_prefix("crop_")
				for states in [["ripe"], ["dry", "needs_water"], ["growing"]]:
					var plot := _nearest_plot(states, from, crop)
					if plot != null:
						if "dry" in states and WaterCan.is_empty():
							var pump := WaterCan.nearest_source(get_tree(), from)
							if pump != null:
								return _res(pump.global_position, "pump")
						return _res(plot.global_position, "crop")
				return compute_target({"event": "plant", "filter": {"crop": crop}}, from)
			if key == "firewood":
				var piles: Array = preload("res://scripts/world3/winter_layout.gd").WOOD_PILES
				var a := _g(piles[0])
				var b := _g(piles[1])
				return _res(a if from.distance_to(a) < from.distance_to(b) else b, "wood")
			if key.begins_with("fish_"):
				return _res(_g(STORY_SPOTS["autumn"]["bait_use"]), "fish")
			if key == "smoked_fish":
				return _res(_g(STORY_SPOTS["autumn"]["smoke_done"]), "fish")
			if key.begins_with("prod_"):
				return _res(_g(Vector2(39, 5)), "barn")
	return {}

const STEP_NAMES := {
	"market":"Pazarda sat", "seedshop":"Tohum al", "plot_empty":"Tohum ek",
	"plot_dry":"Sula", "pump":"Su doldur", "plot_ripe":"Hasat et",
	"plot_growing":"Büyüyor", "fish":"Balık tut", "fish_market":"Balık Pazarı",
	"barn":"Ahıra git", "trough":"Yem al", "animal":"Hayvana git"
}


func _farm_step(ev: String, crop: String, from: Vector3) -> Dictionary:
	var farm := get_tree().get_first_node_in_group("farm")
	if farm == null:
		return _return_pier()
	var selling := ev in ["sell", "coins_earned"]
	if selling:
		# sell_items already deducts all deliveries reserved for villagers.
		for row in farm.sell_items():
			if int(row.n) > 0:
				return _res(farm._market_ia.global_position, "market")
	var empty := _nearest_plot(["empty"], from)
	var seed := "seed_" + crop if crop != "" else ""
	if ev == "plant" and empty != null:
		return _plant_step(farm, empty, seed)
	var ripe := _nearest_plot(["ripe"], from, crop)
	if ripe != null and ev != "water":
		return _res(ripe.global_position, "plot_ripe")
	var dry := _nearest_plot(["dry", "needs_water"], from, crop)
	if dry != null:
		if WaterCan.is_empty():
			var pump := WaterCan.nearest_source(get_tree(), from)
			if pump != null:
				return _res(pump.global_position, "pump")
		return _res(dry.global_position, "plot_dry")
	var growing := _nearest_plot(["growing"], from, crop)
	if growing != null and ev != "water":
		return _res(growing.global_position, "plot_growing")
	if empty != null:
		return _plant_step(farm, empty, seed)
	if ripe != null:
		return _res(ripe.global_position, "plot_ripe")
	if growing != null:
		return _res(growing.global_position, "plot_growing")
	# Free a slot for a required crop if every plot has another crop in it.
	if crop != "":
		return _farm_step("harvest", "", from)
	return _res(_layout_pos("farm"), "farm", false)


func _plant_step(farm: Node, empty: Node3D, seed: String) -> Dictionary:
	if _have_seed(seed):
		return _res(empty.global_position, "plot_empty")
	for item in farm.seed_items():
		if (seed == "" or item.id == seed) and not item.disabled:
			return _res(farm._shop_ia.global_position, "seedshop")
	# A player who spent their last coin can earn seed money from a villager.
	for row in farm.sell_items():
		if int(row.n) > 0:
			return _res(farm._market_ia.global_position, "market")
	var rm := get_tree().get_first_node_in_group("request_manager")
	if rm != null:
		var req: Dictionary = rm.nearest_request_pos(_origin)
		if req.ok:
			var result := _res(req.pos, "villager")
			result.hint = "Komşuya yardım et"
			return result
	return _res(farm._shop_ia.global_position, "seedshop")


func _return_pier(dest: String = "") -> Dictionary:
	var travel := get_tree().get_first_node_in_group("travel")
	if travel != null and not travel._berths.is_empty():
		var berth: Dictionary = travel._berths.back() if dest == "winter" else travel._berths.front()
		return _res(berth.root.global_position, "boat")
	var map := str(GameState.get_data("current_map", "island"))
	if map == "island":
		return _res(Layout.PIER_BOAT, "boat")
	return _res(_g(STORY_SPOTS[map]["travel"]), "boat")


func _barn_step(ev: String) -> Dictionary:
	const Animals := preload("res://scripts/features/animals/animal_data.gd")
	var barn := get_tree().get_first_node_in_group("animals_feature")
	if barn == null or not barn.active:
		return _return_pier("autumn")
	if barn.barn_level() < 1:
		return _res(barn._site_ia.global_position, "barn")
	var target: Node3D = null
	for a in barn.animals:
		if ev == "animal_collect" and a.data.type != "chicken":
			continue
		if target == null or (a.state() == "ready" if ev == "animal_collect" else a.state() == "hungry"):
			target = a
	if target == null:
		return _res(barn._board_ia.global_position, "barn")
	if target.state() == "hungry" and GameState.get_count(Animals.FEED_ITEM) < int(Animals.TYPES[target.data.type].feed):
		return _res(barn._trough_ia.global_position, "trough")
	return _res(target.global_position, "animal")


func _harbor_step(ev: String, filter: Dictionary) -> Dictionary:
	var h := get_tree().get_first_node_in_group("harbor_feature")
	if h == null or GameState.get_data("current_map", "island") != "autumn":
		return _return_pier("autumn")
	var market := _res(_g(h.hall_pos + Vector2(0, 2.5)), "fish_market")
	var pier := _res(_g(Harbor.SPOTS[0].pos), "fish")
	match ev:
		"fish_sell":
			for fish in Harbor.FISH_ORDER:
				if GameState.get_count(Harbor.item_id(fish)) > 0:
					return market
		"rod_upgrade":
			return market
		"fish_catch":
			if filter.get("bait") == "shrimp":
				if h.bait_count("shrimp") < 1:
					market.hint = "Karides al"
					return market
				pier.hint = "Karidesle tut"
		"deep_fish":
			return _res(h._deep_ia.global_position, "boat")
		"album_new":
			for zone in ["pier", "rock", "deep"]:
				for fish in Harbor.FISH_ORDER:
					if not h.save.album.has(fish) and Harbor.zone_weight(fish, zone) > 0:
						if zone == "deep":
							return _res(h._deep_ia.global_position, "boat")
						return _res(_g(Harbor.SPOTS[3 if zone == "rock" else 0].pos), "fish")
		"lighthouse_lit", "smoke_done":
			if ev == "lighthouse_lit":
				if not h.save.lamp.glass:
					market.hint = "Fener camı al"
					return market
				if h.save.lamp.oil:
					return _res(_g(Harbor.LIGHTHOUSE_POS + Vector2(-1.8, 2.2)), "place")
			var oil_ready := ev == "lighthouse_lit" and GameState.get_count(Harbor.SMOKE_ITEM) >= Harbor.LAMP_OIL_SMOKED
			if oil_ready or not h.save.smoke.is_empty() or h.smoke_fish_have() >= Harbor.SMOKE_NEED:
				return _res(_g(h.smoke_pos + Vector2(0, 2.6)), "place")
		"ship_done", "harbor_level":
			for ship in h.ship_nodes.values():
				if is_instance_valid(ship):
					return _res(ship.global_position, "boat")
			return _res(_g(Harbor.BOARD_POS + Vector2(0.9, 3.4)), "place")
	return pier
