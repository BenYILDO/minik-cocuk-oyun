extends Node3D
## Üçüncü şahıs kamera: sağ fare / dokunma ile döndür, tekerlek + iki parmak (pinch) zoom,
## yumuşak takip, tek sphere cast ile çarpışma (duvar/arazi içine girmez), ev içi ve araç modu
## (araçta daha uzak, yüksek ve geniş açı; hızla açılır).
## Public: target, distance, yaw, get_yaw_basis(), set_indoor(), is_user_rotating(), zoom_by().

@export var target: Node3D
@export var follow_speed: float = 9.0
@export var target_offset: Vector3 = Vector3(0, 1.2, 0)
@export var mouse_sensitivity: float = 0.005
@export var touch_sensitivity: float = 0.006
@export var min_distance: float = 3.0
@export var max_distance: float = 10.0

const MIN_PITCH := deg_to_rad(-60.0)
const MAX_PITCH := deg_to_rad(-5.0)
const DEFAULT_PITCH := deg_to_rad(-22.0)
const INDOOR_PITCH := deg_to_rad(-16.0)

const FOV_WALK := 65.0
const FOV_RUN := 72.0
const FOV_INDOOR := 78.0
const FOV_VEHICLE := 69.0        # araçta durağan; hızla FOV_VEHICLE_FAST'e açılır
const FOV_VEHICLE_FAST := 82.0
const VEH_EXTRA_DIST := 2.2      # araç modunda ek uzaklık (+ hızla 1.6 m daha)
const VEH_EXTRA_H := 0.8         # araç modunda hedef yüksekliği
const VEH_PITCH := deg_to_rad(-26.0)
const FOLLOW_SPEED_VEHICLE := 14.0
const NEAR := 0.1
const FAR := 400.0
const ZOOM_STEP := 0.6

const ARM_RADIUS := 0.3
const MARGIN_OUT := 0.2
const MARGIN_IN := 0.5
const INDOOR_DIST := 3.0
const TERRAIN_CLEARANCE := 0.4

const MANUAL_PAUSE := 1.5        # seconds auto-follow waits after a manual rotation
const FOLLOW_RATE := 2.6         # yaw exponential rate (~1 s settle)
const FOLLOW_RATE_VEHICLE := 2.6
const FOLLOW_MAX_SPEED := 2.4    # rad/s cap, so it never whips around
const FOLLOW_MIN_SPEED := 0.8    # m/s needed to follow
const DEAD_ZONE := deg_to_rad(4.0)
const BACKPEDAL_START := deg_to_rad(110.0)   # beyond this the pull fades out ...
const BACKPEDAL_END := deg_to_rad(150.0)     # ... and is zero (walking toward the camera)
const PITCH_RETURN_RATE := 1.2
const VEH_YAW_RATE := 5.0        # araç kamerası arka konuma yumuşak kilit
const VEH_RETURN_RATE := 1.6     # elle çevirdikten sonra arkaya dönüş hızı

@onready var yaw_pivot: Node3D = $YawPivot
@onready var pitch_pivot: Node3D = $YawPivot/PitchPivot
@onready var arm: Node3D = $YawPivot/PitchPivot/Arm
@onready var camera: Camera3D = $YawPivot/PitchPivot/Arm/Camera3D

var yaw: float = 0.0
var pitch: float = DEFAULT_PITCH
var distance: float = 6.0

var _cam_len: float = 6.0
var _arm_len: float = 6.0          # yumuşatılmış hedef kol uzunluğu
var _arm_margin: float = MARGIN_OUT
var _cast_q: PhysicsShapeQueryParameters3D
var _frame_i: int = 0
var _veh_blend: float = 0.0
var _rmb_down: bool = false
var _cam_touch: int = -1
var _touches: Dictionary = {}      # index -> son konum (kamera bölgesinde başlayan parmaklar)
var _pinching: bool = false
var _pinch_d0: float = 1.0
var _pinch_dist0: float = 6.0
var _manual_t: float = 0.0
var _extra_goal: float = 0.0
var _pitch_extra: float = 0.0     # extra downward tilt (<= 0) used when the arm is blocked
var _indoor: bool = false
var _indoor_blend: float = 0.0
var _visual: Node3D = null
var _visual_owner: Node3D = null
var _veh_yaw: float = 0.0          # araç modu: aracın yumuşatılmış yönü (kamera hep arkasında)
var _veh_off: float = 0.0          # araç modu: oyuncunun verdiği ek açı; bırakınca 0'a döner
var _was_veh: bool = false


func _ready() -> void:
	add_to_group("camera_rig")
	var sph := SphereShape3D.new()
	sph.radius = ARM_RADIUS
	_cast_q = PhysicsShapeQueryParameters3D.new()
	_cast_q.shape = sph
	_cast_q.collision_mask = 1         # sadece dünya: arazi, bina, gövde
	_cast_q.margin = 0.0
	_arm_len = distance
	camera.near = NEAR                 # tüm kalitelerde 0.1 (z-fighting azalsın)
	camera.far = FAR
	_cam_len = distance
	_apply_rotation()
	if target != null:
		global_position = target.global_position + target_offset


func get_yaw_basis() -> Basis:
	return Basis(Vector3.UP, yaw)


## True while the user drags the camera and for MANUAL_PAUSE seconds afterwards.
func is_user_rotating() -> bool:
	return _rmb_down or _cam_touch != -1 or _pinching or _manual_t > 0.0


## Closer, lower, wider camera for inside the player's house.
func set_indoor(on: bool) -> void:
	if on == _indoor:
		return
	_indoor = on
	if on:
		pitch = clampf(INDOOR_PITCH, MIN_PITCH, MAX_PITCH)
		_apply_rotation()


## Dokunuş/fare UI'ın altındaysa kamerayı döndürmesin.
func _ui_blocks(pos: Vector2, touch: bool) -> bool:
	if UI.is_panel_open():
		return true
	if touch:
		return UI.blocks_touch(pos)
	var hc := get_viewport().gui_get_hovered_control()
	return hc != null and hc.mouse_filter != Control.MOUSE_FILTER_IGNORE


## Dokunma/fare durumunu sıfırla (uygulama arka plana gidince çağrılır).
func reset_touch_state() -> void:
	_rmb_down = false
	_cam_touch = -1
	_touches.clear()
	_pinching = false
	_manual_t = 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT \
			or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		reset_touch_state()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed and _ui_blocks(mb.position, false):
				return
			_rmb_down = mb.pressed
			if mb.pressed:
				_manual_t = MANUAL_PAUSE
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			if not _ui_blocks(mb.position, false):
				zoom_by(-ZOOM_STEP)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if not _ui_blocks(mb.position, false):
				zoom_by(ZOOM_STEP)
	elif event is InputEventMouseMotion:
		if _rmb_down:
			var mm := event as InputEventMouseMotion
			_rotate_by(mm.relative, mouse_sensitivity)
	elif event is InputEventScreenTouch:
		_touch_event(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_drag_event(event as InputEventScreenDrag)


## Uzaklığı sınırlı aralıkta değiştir (tekerlek / pinch).
func zoom_by(d: float) -> void:
	distance = clampf(distance + d, min_distance, max_distance)


func _touch_event(st: InputEventScreenTouch) -> void:
	if st.pressed:
		var half_w: float = get_viewport().get_visible_rect().size.x * 0.5
		if st.position.x <= half_w or _ui_blocks(st.position, true):
			return
		_touches[st.index] = st.position
		if _touches.size() == 1:
			_cam_touch = st.index
		elif _touches.size() == 2:
			_cam_touch = -1          # iki parmak: döndürme değil, yakınlaştırma
			_pinching = true
			_pinch_d0 = maxf(_pinch_span(), 1.0)
			_pinch_dist0 = distance
	elif _touches.has(st.index):
		_touches.erase(st.index)
		if _touches.size() < 2:
			_pinching = false
		if st.index == _cam_touch or _touches.is_empty():
			_cam_touch = -1
			_manual_t = MANUAL_PAUSE
		if _touches.size() == 1 and _cam_touch == -1:
			_cam_touch = int(_touches.keys()[0])
	elif st.index == _cam_touch:
		_cam_touch = -1
		_manual_t = MANUAL_PAUSE


func _drag_event(sd: InputEventScreenDrag) -> void:
	if _touches.has(sd.index):
		_touches[sd.index] = sd.position
	if _pinching and _touches.size() >= 2:
		var span := maxf(_pinch_span(), 1.0)
		# parmaklar açılınca yakınlaş (mesafe azalır), kapanınca uzaklaş
		distance = clampf(_pinch_dist0 * _pinch_d0 / span, min_distance, max_distance)
		_manual_t = MANUAL_PAUSE
	elif sd.index == _cam_touch:
		_rotate_by(sd.relative, touch_sensitivity)


func _pinch_span() -> float:
	var ks := _touches.keys()
	if ks.size() < 2:
		return 1.0
	return (_touches[ks[0]] as Vector2).distance_to(_touches[ks[1]] as Vector2)


func _rotate_by(rel: Vector2, sens: float) -> void:
	if _is_vehicle():
		_veh_off = wrapf(_veh_off - rel.x * sens, -PI, PI)
		yaw = wrapf(_veh_yaw + _veh_off, -PI, PI)
	else:
		yaw = wrapf(yaw - rel.x * sens, -PI, PI)
	pitch = clampf(pitch - rel.y * sens, MIN_PITCH, MAX_PITCH)
	_manual_t = MANUAL_PAUSE
	_apply_rotation()


func _apply_rotation() -> void:
	yaw_pivot.rotation.y = yaw
	pitch_pivot.rotation.x = pitch


## Heading of the target as a ground direction plus whether it is travelling "forward".
## Returns Vector3.ZERO when there is nothing to follow.
func _target_heading() -> Vector4:
	# x,z = heading dir, y = speed (m/s), w = 1 for vehicles
	if not (target is CharacterBody3D):
		return Vector4(0, 0, 0, 0)
	var body := target as CharacterBody3D
	var v := Vector3(body.velocity.x, 0.0, body.velocity.z)
	var spd := v.length()
	if spd < FOLLOW_MIN_SPEED:
		return Vector4(0, 0, 0, 0)
	if _visual_owner != body:
		_visual_owner = body
		_visual = body.get_node_or_null("Visual") as Node3D
	if _visual != null and is_instance_valid(_visual):
		# Player: model faces +Z at rotation.y == 0 (smoothed, so the camera stays calm).
		var vy := _visual.rotation.y
		return Vector4(sin(vy), spd, cos(vy), 0)
	# Vehicle: forward is -Z of its basis; only follow while driving forward.
	var fwd := -body.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		return Vector4(0, 0, 0, 0)
	fwd = fwd.normalized()
	if v.dot(fwd) < FOLLOW_MIN_SPEED:
		return Vector4(0, 0, 0, 0)
	return Vector4(fwd.x, spd, fwd.z, 1)


func _auto_follow(delta: float) -> void:
	if _manual_t > 0.0:
		_manual_t = maxf(0.0, _manual_t - delta)
	if is_user_rotating() or target == null or not is_instance_valid(target):
		return
	if _is_vehicle():
		return                      # araç modu: _update_vehicle_yaw() sabit arkadan takip eder
	var h := _target_heading()
	if h.y <= 0.0:
		return
	var vehicle := h.w > 0.5
	var want := atan2(-h.x, -h.z)          # camera yaw that looks along the heading
	var diff := angle_difference(yaw, want)
	var ad := absf(diff)
	if ad < DEAD_ZONE:
		return
	# Fade the pull out as the target walks toward the camera (backpedal): no spinning.
	var gain := 1.0
	if not vehicle:
		gain = 1.0 - smoothstep(BACKPEDAL_START, BACKPEDAL_END, ad)
	if gain <= 0.0:
		return
	var rate := FOLLOW_RATE_VEHICLE if vehicle else FOLLOW_RATE
	var step := diff * (1.0 - exp(-rate * gain * delta))
	var cap := FOLLOW_MAX_SPEED * delta * (1.6 if vehicle else 1.0)
	yaw = wrapf(yaw + clampf(step, -cap, cap), -PI, PI)
	# Pitch drifts back to the default view while moving.
	var dp := INDOOR_PITCH if _indoor else DEFAULT_PITCH
	pitch = lerpf(pitch, dp, 1.0 - exp(-PITCH_RETURN_RATE * delta))
	_apply_rotation()


## Free arm length from the pivot along the camera's back direction (sphere cast on layer 1).
func _cast_arm(length: float, margin: float, extra: float = 0.0) -> float:
	var space := get_world_3d().direct_space_state
	var origin := pitch_pivot.global_position
	var p := clampf(pitch + extra, -deg_to_rad(80.0), MAX_PITCH)
	var back := Basis(Vector3.UP, yaw) * Vector3(0.0, -sin(p), cos(p))
	_cast_q.transform = Transform3D(Basis.IDENTITY, origin)
	_cast_q.motion = back * length
	var r := space.cast_motion(_cast_q)
	if r.size() < 2:
		return length
	return maxf(0.0, length * float(r[0]) - margin)


## Araç modu: kamera aracın yönüne kilitli (hız/geri vites fark etmez), yumuşak. Oyuncu çevirirse
## _veh_off kadar kayar; bıraktıktan MANUAL_PAUSE sonra yavaşça arkaya döner.
func _update_vehicle_yaw(delta: float) -> void:
	var heading := target.global_rotation.y
	if not _was_veh:
		_was_veh = true
		_veh_yaw = yaw                     # biniş: mevcut açıdan yumuşak geçiş
		_veh_off = 0.0
	_veh_yaw = wrapf(_veh_yaw + angle_difference(_veh_yaw, heading) * (1.0 - exp(-VEH_YAW_RATE * delta)), -PI, PI)
	var dragging := _rmb_down or _cam_touch != -1 or _pinching
	if _manual_t <= 0.0 and not dragging:
		_veh_off = wrapf(_veh_off * exp(-VEH_RETURN_RATE * delta), -PI, PI)
		if absf(_veh_off) < 0.002:
			_veh_off = 0.0
	yaw = wrapf(_veh_yaw + _veh_off, -PI, PI)
	_apply_rotation()


func _is_vehicle() -> bool:
	return target != null and is_instance_valid(target) and target.has_method("top_speed")


func _process(delta: float) -> void:
	_frame_i += 1
	_auto_follow(delta)
	if _is_vehicle():
		_update_vehicle_yaw(delta)
	elif _was_veh:
		_was_veh = false
		_veh_off = 0.0
	_indoor_blend = move_toward(_indoor_blend, 1.0 if _indoor else 0.0, delta * 2.5)
	var ib := smoothstep(0.0, 1.0, _indoor_blend)

	# Araç modu: yumuşak geçiş (biniş/iniş ani kesilmesin).
	var veh := _is_vehicle()
	_veh_blend = move_toward(_veh_blend, 1.0 if veh else 0.0, delta * 1.6)
	var vb := smoothstep(0.0, 1.0, _veh_blend)
	var sp_ratio := 0.0
	if veh:
		var sv: Variant = target.get("speed")
		var spd := absf(float(sv)) if sv != null else 0.0
		sp_ratio = clampf(spd / maxf(float(target.call("top_speed")), 0.1), 0.0, 1.3)

	if target != null and is_instance_valid(target):
		var goal := target.global_position + target_offset + Vector3(0.0, VEH_EXTRA_H * vb, 0.0)
		var fs := lerpf(follow_speed, FOLLOW_SPEED_VEHICLE, vb)
		global_position = global_position.lerp(goal, 1.0 - exp(-fs * delta))
	if veh and _manual_t <= 0.0 and not _rmb_down and _cam_touch == -1:
		pitch = lerpf(pitch, VEH_PITCH, 1.0 - exp(-1.0 * delta))

	var veh_extra := vb * (VEH_EXTRA_DIST + 1.6 * minf(sp_ratio, 1.0))
	var want_dist := lerpf(distance + veh_extra, minf(distance, INDOOR_DIST), ib)
	_arm_len = lerpf(_arm_len, want_dist, 1.0 - exp(-8.0 * delta))
	_arm_margin = lerpf(MARGIN_OUT, MARGIN_IN, ib)

	# Tek sphere cast / kare. Pitch kademeli arama (arkada engel varsa kamerayı yukarı al) her 4 karede bir.
	var alen := _arm_len
	var amar := _arm_margin
	if _frame_i % 4 == 0:
		var need := minf(alen, 2.6) * 0.8
		var tgt_extra := 0.0
		var hit0 := _cast_arm(alen, amar)
		if hit0 < need:
			var best := hit0
			for e in [-0.2, -0.4, -0.6, -0.8, -1.0]:
				var h2 := _cast_arm(alen, amar, e as float)
				if h2 > best:
					best = h2
					tgt_extra = e as float
				if h2 >= need:
					break
		_extra_goal = tgt_extra
	_pitch_extra = minf(_extra_goal, lerpf(_pitch_extra, _extra_goal, 1.0 - exp(-2.0 * delta)))
	pitch_pivot.rotation.x = clampf(pitch + _pitch_extra, -deg_to_rad(80.0), MAX_PITCH)
	var hit := _cast_arm(alen, amar, _pitch_extra)
	# Engel: yumuşak yaklaş ama duvarın en fazla 0.3 m içine kadar (marj var); boşalınca yavaş açıl.
	_cam_len = minf(_cam_len, hit + 0.3)
	if hit < _cam_len:
		_cam_len = lerpf(_cam_len, hit, 1.0 - exp(-18.0 * delta))
	else:
		_cam_len = lerpf(_cam_len, hit, 1.0 - exp(-2.5 * delta))
	camera.position = Vector3(0.0, 0.0, _cam_len)

	# Terrain safety: never below the ground (hill slopes between arm samples).
	var cp := camera.global_position
	var floor_y := GameState.ground_y(cp.x, cp.z) + TERRAIN_CLEARANCE
	if cp.y < floor_y:
		camera.global_position = Vector3(cp.x, floor_y, cp.z)

	# FOV: koşunca açılır, içeride geniş, araçta hızla açılır.
	var running := false
	if target != null and is_instance_valid(target) and target.has_method("is_running"):
		running = bool(target.call("is_running"))
	var base_fov := lerpf(FOV_WALK, FOV_INDOOR, ib)
	var fov_goal := FOV_RUN if running else base_fov
	if vb > 0.01:
		fov_goal = lerpf(fov_goal, lerpf(FOV_VEHICLE, FOV_VEHICLE_FAST, minf(sp_ratio, 1.0)), vb)
	camera.fov = lerpf(camera.fov, fov_goal, 1.0 - exp(-5.0 * delta))
