extends Node3D
## Procedural low-poly puppy: mesh parts on pivots + procedural animation.
## Faces +Z, feet at y = 0. Set `anim`, `speed` (m/s) from the owner; everything else is automatic.
## anim: idle walk run sit lie sleep eat sniff jump happy dance

const Props := preload("res://scripts/world/props.gd")

## id -> [main, dark (ears/tail tip), light (snout/chest)]
const FUR := {
	"brown": [Color(0.80, 0.54, 0.28), Color(0.52, 0.30, 0.14), Color(0.97, 0.86, 0.68)],
	"cream": [Color(0.97, 0.85, 0.60), Color(0.82, 0.62, 0.36), Color(1.0, 0.96, 0.86)],
	"black": [Color(0.24, 0.22, 0.25), Color(0.11, 0.10, 0.12), Color(0.70, 0.62, 0.52)],
	"white": [Color(0.97, 0.97, 0.95), Color(0.74, 0.70, 0.66), Color(1.0, 1.0, 1.0)],
}
const COL_NOSE := Color(0.10, 0.08, 0.09)
const COL_COLLAR := Color(0.08, 0.72, 0.95)
const COL_TAG := Color(1.0, 0.82, 0.2)
const COL_TONGUE := Color(1.0, 0.45, 0.55)
const BODY_Y := 0.27

var anim: String = "idle"
var speed: float = 0.0
var spin_speed: float = 0.0
var hat_on: bool = false:
	set(v):
		hat_on = v
		if _hat != null:
			_hat.visible = v
var carrying_ball: bool = false:
	set(v):
		carrying_ball = v
		if _ball != null:
			_ball.visible = v
var color_id: String = "brown"

var _rig: Node3D
var _body: Node3D
var _head: Node3D
var _tail: Node3D
var _ear_l: Node3D
var _ear_r: Node3D
var _legs: Array[Node3D] = []   # FL, FR, BL, BR
var _eyes: Array[MeshInstance3D] = []
var _tongue: MeshInstance3D
var _hat: Node3D
var _ball: MeshInstance3D
var _zzz: Label3D
var _bark: Label3D

var _t: float = 0.0
var _phase: float = 0.0
var _blink: float = 3.0
var _blink_t: float = 0.0
var _bark_t: float = -1.0
# smoothed pose values
var _by: float = BODY_Y
var _bp: float = 0.0
var _lg: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _hp: float = 0.0
var _hpos: Vector3 = Vector3(0, 0.2, 0.34)
var _ht: float = 0.0
var _tx: float = -0.7
var _tw_amp: float = 0.5
var _tw_spd: float = 7.0
var _tongue_v: float = 0.0
var _eye_v: float = 1.0
var _ear_flop: float = 0.35
var _ear_back: float = 0.0
var _breath: float = 0.02
var _breath_spd: float = 2.0


func _ready() -> void:
	if _rig == null:
		build(color_id)


func _m(c: Color) -> StandardMaterial3D:
	return Props.mat(c, "", 0.95)


func _sph(parent: Node3D, r: float, c: Color, pos: Vector3, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 14
	sm.rings = 8
	var mi := Props.add_mesh(parent, sm, _m(c), pos)
	mi.scale = sc
	return mi


func _cap(parent: Node3D, r: float, h: float, c: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = h
	cm.radial_segments = 10
	cm.rings = 3
	return Props.add_mesh(parent, cm, _m(c), pos, rot)


func _piv(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func build(id: String) -> void:
	color_id = id if FUR.has(id) else "brown"
	if _rig != null:
		_rig.queue_free()
	_legs.clear()
	_eyes.clear()
	var cols: Array = FUR[color_id]
	var main: Color = cols[0]
	var dark: Color = cols[1]
	var light: Color = cols[2]
	_rig = _piv(self, Vector3.ZERO)
	_body = _piv(_rig, Vector3(0, BODY_Y, 0))
	# torso + chest + belly patch
	_sph(_body, 0.24, main, Vector3(0, 0.08, -0.02), Vector3(1.0, 0.92, 1.4))
	_sph(_body, 0.17, light, Vector3(0, 0.02, 0.2), Vector3(1.0, 0.9, 0.9))
	# legs: pivot at hip, paws at the bottom
	var lp := [Vector3(-0.12, 0.05, 0.2), Vector3(0.12, 0.05, 0.2), Vector3(-0.12, 0.05, -0.2), Vector3(0.12, 0.05, -0.2)]
	for i in 4:
		var leg := _piv(_body, lp[i])
		_cap(leg, 0.058, 0.3, main, Vector3(0, -0.14, 0))
		_sph(leg, 0.068, light, Vector3(0, -0.3, 0.02), Vector3(1.0, 0.7, 1.25))
		_legs.append(leg)
	# tail
	_tail = _piv(_body, Vector3(0, 0.15, -0.32))
	_cap(_tail, 0.04, 0.24, main, Vector3(0, 0.1, 0))
	_sph(_tail, 0.045, dark, Vector3(0, 0.22, 0))
	# collar (bright) + tag
	var tm := TorusMesh.new()
	tm.inner_radius = 0.145
	tm.outer_radius = 0.19
	tm.rings = 14
	tm.ring_segments = 6
	var collar := Props.add_mesh(_body, tm, _m(COL_COLLAR), Vector3(0, 0.2, 0.27), Vector3(20, 0, 0))
	collar.scale = Vector3(1.0, 1.3, 1.0)
	var tagm := CylinderMesh.new()
	tagm.top_radius = 0.04
	tagm.bottom_radius = 0.04
	tagm.height = 0.015
	tagm.radial_segments = 12
	var tag := Props.add_mesh(_body, tagm, _m(COL_TAG), Vector3(0, 0.1, 0.45), Vector3(80, 0, 0))
	tag.name = "Tag"
	# head
	_head = _piv(_body, Vector3(0, 0.2, 0.34))
	_sph(_head, 0.225, main, Vector3.ZERO)
	_sph(_head, 0.105, light, Vector3(0, -0.07, 0.19), Vector3(1.0, 0.85, 1.1))
	_sph(_head, 0.042, COL_NOSE, Vector3(0, -0.035, 0.3), Vector3(1.2, 0.9, 1.0))
	_sph(_head, 0.045, Color(1.0, 0.65, 0.65), Vector3(-0.15, -0.04, 0.14), Vector3(1, 0.7, 0.5))
	_sph(_head, 0.045, Color(1.0, 0.65, 0.65), Vector3(0.15, -0.04, 0.14), Vector3(1, 0.7, 0.5))
	for sx in [-1.0, 1.0]:
		var e := _sph(_head, 0.05, COL_NOSE, Vector3(sx * 0.09, 0.06, 0.19), Vector3(1.0, 1.15, 0.6))
		_eyes.append(e)
		_sph(e, 0.016, Color.WHITE, Vector3(sx * -0.015, 0.025, 0.04))
	# brown eyebrow dots (cute)
	for sx2 in [-1.0, 1.0]:
		_sph(_head, 0.022, dark, Vector3(sx2 * 0.09, 0.15, 0.18), Vector3(1.4, 0.7, 0.8))
	# ears (floppy)
	_ear_l = _piv(_head, Vector3(-0.15, 0.15, -0.02))
	_ear_r = _piv(_head, Vector3(0.15, 0.15, -0.02))
	for ear in [_ear_l, _ear_r]:
		var sgn := -1.0 if ear == _ear_l else 1.0
		_cap(ear as Node3D, 0.065, 0.26, dark, Vector3(sgn * 0.02, -0.1, 0))
	# tongue
	var tb := BoxMesh.new()
	tb.size = Vector3(0.05, 0.012, 0.075)
	_tongue = Props.add_mesh(_head, tb, _m(COL_TONGUE), Vector3(0, -0.125, 0.25))
	_tongue.visible = false
	# party hat (bond 5)
	_hat = _piv(_head, Vector3(0.03, 0.22, -0.02))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.085
	cone.height = 0.22
	cone.radial_segments = 10
	var hc := Props.add_mesh(_hat, cone, _m(Color(0.95, 0.3, 0.7)), Vector3(0, 0.1, 0), Vector3(0, 0, -8))
	hc.name = "Cone"
	_sph(_hat, 0.03, Color(1.0, 0.9, 0.2), Vector3(0.015, 0.22, 0))
	var band := TorusMesh.new()
	band.inner_radius = 0.055
	band.outer_radius = 0.08
	band.rings = 10
	band.ring_segments = 5
	Props.add_mesh(_hat, band, _m(Color(1.0, 0.9, 0.2)), Vector3(0, 0.03, 0), Vector3(0, 0, -8))
	_hat.visible = hat_on
	# toy ball in mouth
	_ball = _sph(_head, 0.09, Color(0.95, 0.25, 0.2), Vector3(0, -0.11, 0.3))
	_ball.visible = carrying_ball
	# labels
	_zzz = _label("Zzz", Color(0.85, 0.92, 1.0), 0.005)
	_zzz.position = Vector3(0.0, 0.95, 0.0)
	_zzz.visible = false
	_rig.add_child(_zzz)
	_bark = _label("Hav!", Color(1.0, 0.95, 0.4), 0.009)
	_bark.position = Vector3(0.0, 1.0, 0.0)
	_bark.visible = false
	_rig.add_child(_bark)


func _label(text: String, col: Color, px: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.pixel_size = px
	l.font_size = 64
	l.outline_size = 8
	l.modulate = col
	l.outline_modulate = Color(0.15, 0.12, 0.25)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 5
	return l


func bark() -> void:
	_bark_t = 0.0
	if is_inside_tree():
		Sfx.play("bark", global_position)


func reset_spin() -> void:
	if _rig != null:
		_rig.rotation.y = 0.0


func _process(delta: float) -> void:
	if _rig == null:
		return
	_t += delta
	var moving := speed > 0.3
	var t_by := BODY_Y
	var t_bp := 0.0
	var t_lg: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var t_hp := 0.0
	var t_hpos := Vector3(0, 0.2, 0.34)
	var t_ht := sin(_t * 0.8) * 0.12
	var t_tx := -0.7
	var t_amp := 0.5
	var t_spd := 7.0
	var t_tongue := 0.0
	var t_eye := 1.0
	var t_flop := 0.35
	var t_back := 0.0
	var t_breath := 0.02
	var t_bspd := 2.0
	var bob := 0.0
	var zzz := false

	if moving and anim in ["walk", "run"]:
		_phase += delta * speed * (3.4 if anim == "walk" else 2.5)

	match anim:
		"walk":
			var amp := clampf(speed / 2.5, 0.3, 1.2) * 0.55
			var s := sin(_phase) * amp
			t_lg = [s, -s, -s, s]
			bob = absf(sin(_phase)) * 0.015
			t_hp = sin(_phase * 2.0) * 0.04
			t_ht = 0.0
			t_spd = 9.0
			t_amp = 0.45
			t_flop = 0.4 + sin(_phase * 2.0) * 0.1
		"run":
			var a2 := 1.0
			var s2 := sin(_phase) * a2
			var s3 := sin(_phase + 1.3) * a2
			t_lg = [s2, s2 * 0.9, s3, s3 * 0.9]
			t_bp = sin(_phase) * 0.1
			bob = (sin(_phase) * 0.5 + 0.5) * 0.07
			t_hp = -0.1 + sin(_phase) * 0.05
			t_ht = 0.0
			t_tx = -0.2
			t_amp = 0.25
			t_spd = 14.0
			t_tongue = 1.0
			t_back = 0.7
			t_flop = 0.5 + sin(_phase * 2.0) * 0.2
		"sit":
			t_by = 0.28
			t_bp = -0.7
			t_lg = [0.7, 0.7, -0.75, -0.75]
			t_hp = 0.7
			t_hpos = Vector3(0, 0.22, 0.32)
			t_tx = -1.1
			t_amp = 0.5
			t_tongue = 0.6
		"lie":
			t_by = 0.15
			t_lg = [-1.5, -1.5, -1.15, -1.15]
			t_hp = 0.3
			t_hpos = Vector3(0, 0.1, 0.38)
			t_tx = -1.35
			t_amp = 0.25
			t_spd = 3.0
			t_bspd = 1.6
		"sleep":
			t_by = 0.15
			t_lg = [-1.5, -1.5, -1.15, -1.15]
			t_hp = 0.55
			t_ht = 0.35
			t_hpos = Vector3(0, 0.06, 0.38)
			t_tx = -1.4
			t_amp = 0.0
			t_eye = 0.08
			t_breath = 0.045
			t_bspd = 1.4
			t_flop = 0.45
			zzz = true
		"eat":
			t_bp = 0.12
			t_lg = [-0.1, -0.1, 0.0, 0.0]
			t_hp = 0.95 + sin(_t * 11.0) * 0.12
			t_ht = 0.0
			t_hpos = Vector3(0, 0.02, 0.46)
			t_amp = 0.6
			t_spd = 10.0
			t_flop = 0.7
		"sniff":
			t_bp = 0.06
			t_hp = 0.7 + sin(_t * 9.0) * 0.08
			t_ht = 0.0
			t_hpos = Vector3(0, 0.08, 0.44)
			if moving:
				_phase += delta * speed * 3.4
				var s4 := sin(_phase) * 0.4
				t_lg = [s4, -s4, -s4, s4]
			t_amp = 0.35
		"jump":
			t_bp = -0.25
			t_lg = [-0.9, -0.9, 0.8, 0.8]
			t_hp = -0.15
			t_tx = -0.3
			t_tongue = 1.0
			t_back = 0.8
			t_amp = 0.2
		"happy":
			t_bp = sin(_t * 12.0) * 0.05
			t_lg = [sin(_t * 14.0) * 0.4, -sin(_t * 14.0) * 0.4, 0.0, 0.0]
			t_tx = -0.4
			t_amp = 0.9
			t_spd = 16.0
			t_tongue = 1.0
			t_ht = 0.0
			t_flop = 0.6 + sin(_t * 9.0) * 0.15
			bob = absf(sin(_t * 8.0)) * 0.03
		"dance":
			t_by = 0.4
			t_bp = -1.0
			t_lg = [-2.1 + sin(_t * 9.0) * 0.5, -2.1 - sin(_t * 9.0) * 0.5, 1.0, 1.0]
			t_hp = 1.0 + sin(_t * 6.0) * 0.1
			t_ht = sin(_t * 6.0) * 0.3
			t_hpos = Vector3(0, 0.22, 0.3)
			t_tx = -0.4
			t_amp = 0.8
			t_spd = 14.0
			t_tongue = 1.0
			bob = absf(sin(_t * 6.0)) * 0.06
			t_flop = 0.7
		_:
			# idle: breathing, tail wag, head tilt, occasional ear flick
			t_hp = sin(_t * 0.5) * 0.04
			t_tongue = 0.0

	var k := 1.0 - exp(-12.0 * delta)
	_by = lerpf(_by, t_by, k)
	_bp = lerpf(_bp, t_bp, k)
	for i in 4:
		_lg[i] = lerpf(_lg[i], t_lg[i], k)
	_hp = lerpf(_hp, t_hp, k)
	_hpos = _hpos.lerp(t_hpos, k)
	_ht = lerpf(_ht, t_ht, k)
	_tx = lerpf(_tx, t_tx, k)
	_tw_amp = lerpf(_tw_amp, t_amp, k)
	_tw_spd = lerpf(_tw_spd, t_spd, k)
	_tongue_v = lerpf(_tongue_v, t_tongue, k)
	_eye_v = lerpf(_eye_v, t_eye, k)
	_ear_flop = lerpf(_ear_flop, t_flop, k)
	_ear_back = lerpf(_ear_back, t_back, k)
	_breath = lerpf(_breath, t_breath, k)
	_breath_spd = lerpf(_breath_spd, t_bspd, k)

	_body.position.y = _by + bob
	_body.rotation.x = _bp
	var br := 1.0 + sin(_t * _breath_spd) * _breath
	_body.scale = Vector3(1.0, br, 1.0)
	for i in 4:
		# keep front legs from being squashed by the body breathing scale
		_legs[i].rotation.x = _lg[i]
	_head.position = _hpos
	_head.rotation = Vector3(_hp - _bp * 0.6, 0.0, _ht)
	_tail.rotation = Vector3(_tx, 0.0, sin(_t * _tw_spd) * _tw_amp)
	_ear_l.rotation = Vector3(_ear_back, 0.0, -(_ear_flop + sin(_t * 1.3) * 0.03))
	_ear_r.rotation = Vector3(_ear_back, 0.0, (_ear_flop + sin(_t * 1.1 + 1.0) * 0.03))
	_tongue.visible = _tongue_v > 0.5
	if _tongue.visible:
		_tongue.scale.z = 1.0 + sin(_t * 12.0) * 0.15

	# blink
	_blink -= delta
	if _blink <= 0.0 and _blink_t <= 0.0:
		_blink_t = 0.12
		_blink = randf_range(2.0, 5.0)
	var ey := _eye_v
	if _blink_t > 0.0:
		_blink_t -= delta
		ey = 0.1
	for e in _eyes:
		e.scale.y = 1.15 * ey

	if spin_speed != 0.0:
		_rig.rotation.y += spin_speed * delta

	# Zzz
	_zzz.visible = zzz
	if zzz:
		var zp := fmod(_t, 2.4) / 2.4
		_zzz.position = Vector3(0.12 + zp * 0.15, 0.7 + zp * 0.35, 0.0)
		_zzz.modulate.a = 1.0 - zp
	# bark pop
	if _bark_t >= 0.0:
		_bark_t += delta
		var bp := _bark_t / 0.9
		if bp >= 1.0:
			_bark_t = -1.0
			_bark.visible = false
		else:
			_bark.visible = true
			var pop := 1.0 + sin(clampf(bp * 3.0, 0.0, 1.0) * PI) * 0.35
			_bark.scale = Vector3.ONE * pop
			_bark.position = Vector3(0.0, 0.95 + bp * 0.2, 0.0)
			_bark.modulate.a = 1.0 - clampf((bp - 0.6) / 0.4, 0.0, 1.0)
			# little head bob while barking
			_head.rotation.x -= sin(bp * PI * 3.0) * 0.25
