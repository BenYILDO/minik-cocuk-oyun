extends "res://scripts/features/store/cat_model.gd"
## Low-poly rabbit "Fıstık": warm tan fur, cream belly + fluffy tail, long ears with pink insides, big dark eyes.
## Same interface as the cat model (anim / speed / show_hearts), so companions.gd treats both alike.

const TAN := Color(0.80, 0.62, 0.44)
const CREAM := Color(0.99, 0.94, 0.86)
const EAR_IN := Color(1.0, 0.7, 0.75)


func build() -> void:
	for c in get_children():
		c.queue_free()
	_tail.clear()
	_legs.clear()
	_eyes.clear()
	_body = _piv(self, Vector3(0, 0.3, 0))
	_sph(_body, 0.2, TAN, Vector3(0, 0, 0), Vector3(0.9, 0.9, 1.2))
	_sph(_body, 0.14, CREAM, Vector3(0, -0.07, 0.05), Vector3(0.95, 0.7, 1.1))   # belly
	_head = _piv(_body, Vector3(0, 0.16, 0.26))
	_sph(_head, 0.15, TAN, Vector3.ZERO, Vector3(1.05, 0.95, 1.0))
	_sph(_head, 0.08, CREAM, Vector3(0, -0.06, 0.09), Vector3(1.3, 0.8, 0.9))   # muzzle
	for sx in [-1.0, 1.0]:
		var ear := _sph(_head, 0.06, TAN, Vector3(0.07 * sx, 0.27, -0.02), Vector3(0.55, 2.6, 0.5))
		ear.rotation_degrees = Vector3(-8.0, 0.0, -10.0 * sx)
		var ein := _sph(_head, 0.04, EAR_IN, Vector3(0.07 * sx, 0.27, 0.0), Vector3(0.4, 2.3, 0.3))
		ein.rotation_degrees = Vector3(-8.0, 0.0, -10.0 * sx)
		_eyes.append(_sph(_head, 0.034, DARK, Vector3(0.08 * sx, 0.04, 0.12), Vector3(1.0, 1.3, 0.6)))
		_sph(_head, 0.01, Color.WHITE, Vector3(0.085 * sx, 0.055, 0.14))
		_sph(_head, 0.04, Color(1.0, 0.7, 0.75), Vector3(0.11 * sx, -0.05, 0.08), Vector3(1.0, 0.7, 0.4))   # cheeks
	_sph(_head, 0.02, EAR_IN, Vector3(0, -0.02, 0.15), Vector3(1.2, 0.8, 0.8))
	# legs: short front legs, chunky back haunches
	for p in [Vector3(-0.08, -0.05, 0.16), Vector3(0.08, -0.05, 0.16), Vector3(-0.1, -0.03, -0.16), Vector3(0.1, -0.03, -0.16)]:
		var lp := _piv(_body, p)
		_sph(lp, 0.055, TAN, Vector3(0, -0.1, 0.0), Vector3(1.0, 1.8, 1.0))
		_sph(lp, 0.06, CREAM, Vector3(0, -0.2, 0.03), Vector3(1.0, 0.6, 1.4))
		_legs.append(lp)
	# fluffy puff tail
	var seg := _piv(_body, Vector3(0, 0.04, -0.25))
	_sph(seg, 0.075, CREAM, Vector3(0, 0.03, -0.04))
	_tail.append(seg)
	_zzz = _label("Zzz", Color(0.7, 0.85, 1.0), 0.0045)
	_zzz.visible = false
	_hearts = _label("<3", Color(1.0, 0.4, 0.55), 0.006)
	_hearts.visible = false
