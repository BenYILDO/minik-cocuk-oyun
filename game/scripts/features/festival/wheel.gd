extends Control

const C := preload("res://scripts/features/festival/catalog.gd")
const PALETTE := ["187b83","68439c","c64365","2c5a9d","198265","93468c","c45a2c","39316f"]
const ARC := TAU / 8
var angle := 0.0
var last_tick := 0

func _ready() -> void:
	custom_minimum_size = Vector2(310,310)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func spin(index: int, finish: Callable) -> void:
	var tween := create_tween()
	tween.tween_method(_rotate, angle, TAU * 5 - index * ARC, 3.7).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_callback(finish)

func _rotate(value: float) -> void:
	angle = value
	var tick := roundi(angle / ARC)
	if tick != last_tick:
		last_tick = tick
		Sfx.play("ui_click",null,-6,0.18)
	queue_redraw()

func _draw() -> void:
	var center := size / 2
	var gold := Color("ffce65")
	var ink := Color("302250")
	draw_circle(center + Vector2.DOWN * 5,148,ink,true,-1,true)
	draw_circle(center,147,gold,true,-1,true)
	draw_circle(center,141,ink,true,-1,true)
	var font := get_theme_default_font()
	for i in 8:
		var a := angle + ARC * i
		var points := PackedVector2Array([center])
		for j in 21:
			points.append(center + Vector2.UP.rotated(a + ARC * (j / 20.0 - 0.5)) * 136)
		draw_colored_polygon(points,Color(PALETTE[i]))
		draw_line(center,points[1],gold,2,true)
		draw_circle(center + Vector2.UP.rotated(a) * 142,3,Color.WHITE)
		var prize: Array = C.PRIZES[i]
		var id: String = prize[0]
		draw_set_transform(center + Vector2.UP.rotated(a) * 94)
		var tex := preload("res://scripts/core/icons.gd").tex(id.trim_prefix("seed_")) if id != "gem" else null
		if tex != null:
			draw_texture_rect(tex,Rect2(-18,-32,36,36),false)
		else:
			var gem := PackedVector2Array([Vector2(-18,-16),Vector2(-10,-27),Vector2(10,-27),Vector2(18,-16),Vector2(0,1)])
			draw_colored_polygon(gem,Color("50eafa"))
			draw_colored_polygon(PackedVector2Array([gem[1],gem[2],gem[4]]),Color("a7faff"))
			draw_line(gem[0],gem[3],Color.WHITE,1.5,true)
			gem.append(gem[0])
			draw_polyline(gem,Color.WHITE,2,true)
		var title := str(prize[1]) + (" tohum" if id.begins_with("seed") else "")
		draw_string(font,Vector2(-34,22),title,HORIZONTAL_ALIGNMENT_CENTER,68,14 if id.begins_with("seed") else 22,Color.WHITE)
		draw_set_transform(Vector2.ZERO)
	draw_circle(center,38,gold,true,-1,true)
	draw_circle(center,33,ink,true,-1,true)
	var star := PackedVector2Array()
	for i in 10:
		star.append(center + Vector2.UP.rotated(i * PI / 5) * (24 if i % 2 == 0 else 12))
	draw_colored_polygon(star,gold)
	var pin := PackedVector2Array([center+Vector2(-17,-152),center+Vector2(17,-152),center+Vector2(0,-120)])
	draw_colored_polygon(pin,Color("fff1b5"))
	pin.append(pin[0])
	draw_polyline(pin,ink,3,true)
