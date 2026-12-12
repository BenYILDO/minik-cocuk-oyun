extends Node3D
## Low-poly cat "Pamuk": white body, gray patch + gray ears/tail tip, pink nose, blue eyes, red collar with a bell.
## Faces +Z, feet at y = 0. Set `anim` ("idle" "walk" "run" "sit" "sleep" "happy") and `speed` from the owner.
## Few meshes (about 22 nodes), shared materials; a "pamuk" look taken from docs/img/karakterler_ref_gemini.jpeg.

const Props := preload("res://scripts/world/props.gd")

const FUR := Color(0.98, 0.97, 0.95)
const GRAY := Color(0.62, 0.63, 0.70)
const PINK := Color(1.0, 0.65, 0.72)
const EYE := Color(0.2, 0.55, 0.9)
const DARK := Color(0.16, 0.12, 0.3)
const COLLAR := Color(0.92, 0.2, 0.25)
const BELL := Color(1.0, 0.82, 0.2)

var anim: String = "idle"
var speed: float = 0.0

var _body: Node3D
var _head: Node3D
var _tail: Array[Node3D] = []
var _legs: Array[Node3D] = []   # FL FR BL BR
var _eyes: Array[MeshInstance3D] = []
var _zzz: Label3D
var _hearts: Label3D
var _t: float = 0.0
var _phase: float = 0.0
var _blink: float = 3.0
var _blink_t: float = 0.0
var _heart_t: float = -1.0


func _ready() -> void:
	if _body == null:
		build()


func _sph(parent: Node3D, r: float, c: Color, pos: Vector3, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 10
	m.rings = 6
	var mi := Props.add_mesh(parent, m, Props.mat(c, "", 0.85), pos)
	mi.scale = sc
	return mi


func _piv(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func build() -> void:
	for c in get_children():
		c.queue_free()
	_tail.clear()
	_legs.clear()
	_eyes.clear()
	_body = _piv(self, Vector3(0, 0.3, 0))
	_sph(_body, 0.2, FUR, Vector3(0, 0, 0), Vector3(0.85, 0.8, 1.35))
	_sph(_body, 0.12, GRAY, Vector3(0.0, 0.1, -0.12), Vector3(1.0, 0.5, 1.2))   # gray saddle patch
	# collar + bell (around the neck, in front of the body)
	var neck := _piv(_body, Vector3(0, 0.05, 0.24))
	var collar := TorusMesh.new()
	collar.inner_radius = 0.1
	collar.outer_radius = 0.14
	collar.rings = 12
	collar.ring_segments = 5
	var cm := Props.add_mesh(neck, collar, Props.mat(COLLAR, "", 0.6), Vector3(0, 0, 0.02), Vector3(80, 0, 0))
	cm.scale = Vector3(1.0, 1.0, 1.0)
	_sph(neck, 0.035, BELL, Vector3(0, -0.12, 0.07))
	# head
	_head = _piv(_body, Vector3(0, 0.14, 0.3))
	_sph(_head, 0.17, FUR, Vector3.ZERO, Vector3(1.1, 0.95, 1.0))
	_sph(_head, 0.1, GRAY, Vector3(0, 0.1, -0.03), Vector3(1.1, 0.6, 0.9))
	for sx in [-1.0, 1.0]:
		var ear := PrismMesh.new()
		ear.size = Vector3(0.11, 0.14, 0.05)
		Props.add_mesh(_head, ear, Props.mat(GRAY, "", 0.85), Vector3(0.1 * sx, 0.2, -0.01), Vector3(0, 0, -12.0 * sx))
		var inner := PrismMesh.new()
		inner.size = Vector3(0.06, 0.08, 0.03)
		Props.add_mesh(_head, inner, Props.mat(PINK, "", 0.85), Vector3(0.1 * sx, 0.19, 0.02), Vector3(0, 0, -12.0 * sx))
		var eye := _sph(_head, 0.035, EYE, Vector3(0.07 * sx, 0.02, 0.15), Vector3(1.0, 1.25, 0.6))
		_eyes.append(eye)
		_sph(_head, 0.016, DARK, Vector3(0.07 * sx, 0.02, 0.172), Vector3(1.0, 1.3, 0.5))
		_sph(_head, 0.045, Color(1.0, 0.7, 0.75), Vector3(0.12 * sx, -0.05, 0.12), Vector3(1.0, 0.7, 0.4))   # cheeks
	_sph(_head, 0.022, PINK, Vector3(0, -0.02, 0.17), Vector3(1.2, 0.8, 0.8))   # nose
	# legs (pivot at the top)
	for p in [Vector3(-0.09, -0.05, 0.2), Vector3(0.09, -0.05, 0.2), Vector3(-0.09, -0.05, -0.2), Vector3(0.09, -0.05, -0.2)]:
		var lp := _piv(_body, p)
		_sph(lp, 0.055, FUR, Vector3(0, -0.1, 0.0), Vector3(1.0, 1.9, 1.0))
		_sph(lp, 0.06, FUR, Vector3(0, -0.2, 0.02), Vector3(1.0, 0.6, 1.3))
		_legs.append(lp)
	# tail: 3 linked blobs curling up (gray tip)
	var parent := _body
	var pos := Vector3(0, 0.05, -0.27)
	for i in 3:
		var seg := _piv(parent, pos)
		_sph(seg, 0.05 - 0.005 * i, GRAY if i == 2 else FUR, Vector3(0, 0.05, -0.04), Vector3(1.0, 1.0, 1.5))
		_tail.append(seg)
		parent = seg
		pos = Vector3(0, 0.1, -0.08)
	_zzz = _label("Zzz", Color(0.7, 0.85, 1.0), 0.0045)
	_zzz.visible = false
	_hearts = _label("<3", Color(1.0, 0.4, 0.55), 0.006)
	_hearts.visible = false


func _label(text: String, col: Color, px: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 56
	l.pixel_size = px
	l.outline_size = 12
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = col
	l.outline_modulate = Color(0.15, 0.12, 0.25)
	l.no_depth_test = true
	l.position = Vector3(0, 0.85, 0)
	add_child(l)
	return l


## Hearts pop up for ~1.2 s (when stroked).
func show_hearts() -> void:
	_heart_t = 0.0
	if _hearts != null:
		_hearts.visible = true
		_hearts.text = "<3  <3"


func _process(delta: float) -> void:
	if _body == null:
		return
	_t += delta
	var moving := anim == "walk" or anim == "run"
	var sp := clampf(speed, 0.0, 8.0)
	if moving:
		_phase += delta * (6.0 + sp * 1.4)
	var swing := 0.0
	if moving:
		swing = 0.7 if anim == "run" else 0.45
	for i in 4:
		var ph := _phase + (PI if (i == 1 or i == 2) else 0.0)
		(_legs[i] as Node3D).rotation.x = sin(ph) * swing
	# posture
	var tgt_y := 0.3
	var tgt_pitch := 0.0
	match anim:
		"sit":
			tgt_y = 0.22
			tgt_pitch = -0.5
		"sleep":
			tgt_y = 0.12
		"happy":
			tgt_y = 0.3 + absf(sin(_t * 9.0)) * 0.12
	_body.position.y = lerpf(_body.position.y, tgt_y + (absf(sin(_phase * 2.0)) * 0.03 if moving else 0.0), minf(1.0, delta * 10.0))
	_body.rotation.x = lerpf(_body.rotation.x, tgt_pitch, minf(1.0, delta * 8.0))
	var legs_vis := anim != "sleep"
	for l in _legs:
		(l as Node3D).visible = legs_vis
	_head.rotation.x = lerpf(_head.rotation.x, (0.5 if anim == "sleep" else (0.5 if anim == "sit" else 0.0)), minf(1.0, delta * 6.0))
	# tail wag / curl
	var wag := sin(_t * (9.0 if anim == "happy" else 2.2)) * (0.5 if anim == "happy" else 0.18)
	for i in _tail.size():
		var s := _tail[i] as Node3D
		s.rotation.x = -0.55 if anim != "sleep" else 0.2
		s.rotation.y = wag * (1.0 + 0.4 * i)
	# blink
	_blink -= delta
	if _blink <= 0.0:
		_blink = randf_range(2.5, 5.0)
		_blink_t = 0.12
	var closed: bool = anim == "sleep" or _blink_t > 0.0
	_blink_t = maxf(0.0, _blink_t - delta)
	for e in _eyes:
		e.scale.y = 0.15 if closed else 1.25
	_zzz.visible = anim == "sleep"
	if _zzz.visible:
		_zzz.position.y = 0.55 + sin(_t * 2.0) * 0.06
	if _heart_t >= 0.0:
		_heart_t += delta
		_hearts.position.y = 0.75 + _heart_t * 0.35
		_hearts.modulate.a = clampf(1.0 - (_heart_t - 0.7) / 0.5, 0.0, 1.0)
		if _heart_t > 1.2:
			_heart_t = -1.0
			_hearts.visible = false
