extends "res://scripts/features/store/cat_model.gd"
## Low-poly pony "Bulut": cream coat, lavender mane + tail, dark hooves, white star on the forehead.
## Built with cat-like proportions and scaled up (SCALE) so the shared walk/sit/sleep animation works unchanged.

const COAT := Color(0.98, 0.93, 0.86)
const MANE := Color(0.72, 0.52, 0.92)
const HOOF := Color(0.3, 0.24, 0.3)
const SCALE := 1.75


func build() -> void:
	for c in get_children():
		c.queue_free()
	_tail.clear()
	_legs.clear()
	_eyes.clear()
	scale = Vector3.ONE * SCALE
	position.y = 0.12   # legs are long: lift the model so the hooves touch the ground
	_body = _piv(self, Vector3(0, 0.3, 0))
	_sph(_body, 0.2, COAT, Vector3(0, 0.02, 0), Vector3(0.8, 0.85, 1.55))
	# neck + head
	var neck := _sph(_body, 0.1, COAT, Vector3(0, 0.15, 0.27), Vector3(0.9, 1.6, 0.9))
	neck.rotation_degrees = Vector3(28, 0, 0)
	_sph(_body, 0.06, MANE, Vector3(0, 0.2, 0.2), Vector3(0.7, 2.0, 0.7)).rotation_degrees = Vector3(28, 0, 0)   # mane
	_head = _piv(_body, Vector3(0, 0.3, 0.36))
	_sph(_head, 0.1, COAT, Vector3(0, 0, 0.02), Vector3(0.95, 1.0, 1.1))
	_sph(_head, 0.075, COAT, Vector3(0, -0.07, 0.11), Vector3(0.9, 1.05, 1.35))   # muzzle
	_sph(_head, 0.02, Color(1.0, 0.7, 0.75), Vector3(0.03, -0.1, 0.2))
	_sph(_head, 0.02, Color(1.0, 0.7, 0.75), Vector3(-0.03, -0.1, 0.2))
	_sph(_head, 0.07, MANE, Vector3(0, 0.1, -0.03), Vector3(0.8, 0.6, 1.2))   # forelock
	_sph(_head, 0.025, Color(1, 1, 1), Vector3(0, 0.03, 0.095), Vector3(0.8, 1.2, 0.4))   # star
	for sx in [-1.0, 1.0]:
		var ear := PrismMesh.new()
		ear.size = Vector3(0.05, 0.1, 0.03)
		Props.add_mesh(_head, ear, Props.mat(COAT, "", 0.85), Vector3(0.055 * sx, 0.13, -0.02), Vector3(0, 0, -8.0 * sx))
		_eyes.append(_sph(_head, 0.022, DARK, Vector3(0.075 * sx, 0.02, 0.07), Vector3(0.8, 1.3, 0.6)))
	# legs (hooves)
	for p in [Vector3(-0.09, -0.05, 0.22), Vector3(0.09, -0.05, 0.22), Vector3(-0.09, -0.05, -0.22), Vector3(0.09, -0.05, -0.22)]:
		var lp := _piv(_body, p)
		_sph(lp, 0.045, COAT, Vector3(0, -0.15, 0.0), Vector3(1.0, 3.4, 1.0))
		_sph(lp, 0.05, HOOF, Vector3(0, -0.3, 0.0), Vector3(1.0, 0.5, 1.15))
		_legs.append(lp)
	# tail: 2 lavender segments
	var parent := _body
	var pos := Vector3(0, 0.1, -0.3)
	for i in 2:
		var seg := _piv(parent, pos)
		_sph(seg, 0.07 - 0.015 * i, MANE, Vector3(0, -0.05, -0.02), Vector3(0.8, 1.9, 0.8))
		_tail.append(seg)
		parent = seg
		pos = Vector3(0, -0.1, -0.02)
	_zzz = _label("Zzz", Color(0.7, 0.85, 1.0), 0.0035)
	_zzz.visible = false
	_hearts = _label("<3", Color(1.0, 0.4, 0.55), 0.005)
	_hearts.visible = false
